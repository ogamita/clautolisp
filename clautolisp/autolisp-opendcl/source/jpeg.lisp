(in-package #:clautolisp.autolisp-opendcl)

;;;; jpeg.lisp -- the pixels of a JPEG file, for the image lists.
;;;;
;;;; ITU-T T.81: Huffman coding, 8 bits, sequential or progressive, grey or three
;;;; components of any sampling. Not read: arithmetic coding, lossless, 12 bits and
;;;; the four components of CMYK. A first pass reads the coefficients of all the
;;;; scans, a second one makes the samples.

(deftype coefficients () '(simple-array (signed-byte 32) (*)))

(defstruct jpeg-component
  id across down                        ; blocks of it in an MCU
  quantization                          ; the number of its table
  blocks-wide blocks-high               ; with those that fill the last MCU
  used-wide used-high                   ; those of a scan of this component alone
  coefficients
  dc-table ac-table                     ; those of the scan
  (prediction 0))

(defstruct jpeg
  octets
  (tables (make-array 4 :initial-element nil))  ; quantization
  (huffman (make-hash-table))           ; class * 16 + number -> (COUNTS . SYMBOLS)
  (restart 0) (transform nil)
  width height progressivep components)

(defparameter *zigzag*
  #(0 1 8 16 9 2 3 10 17 24 32 25 18 11 4 5 12 19 26 33 40 48 41 34 27 20 13 6 7 14
    21 28 35 42 49 56 57 50 43 36 29 22 15 23 30 37 44 51 58 59 52 45 38 31 39 46 53
    60 61 54 47 55 62 63)
  "Where in a block of 8 by 8 the coefficients come, in the order of the file.")

;;; The bits of a scan

(defstruct (jpeg-bits (:constructor make-jpeg-bits (octets position)))
  octets position (value 0) (left 0))

(defun next-bit (bits)
  (when (zerop (jpeg-bits-left bits))
    (let ((octet (octets-field (jpeg-bits-octets bits) (jpeg-bits-position bits) 1)))
      (incf (jpeg-bits-position bits))
      (when (= octet #xFF)
        ;; a zero follows it, or it is a marker, where the data end
        (unless (zerop (octets-field (jpeg-bits-octets bits) (jpeg-bits-position bits) 1))
          (image-error "the file is damaged."))
        (incf (jpeg-bits-position bits)))
      (setf (jpeg-bits-value bits) octet (jpeg-bits-left bits) 8)))
  (ldb (byte 1 (decf (jpeg-bits-left bits))) (jpeg-bits-value bits)))

(defun next-bits (bits count)
  (let ((value 0))
    (dotimes (i count value)
      (setf value (logior (ash value 1) (next-bit bits))))))

(defun next-number (bits count)
  "A number of COUNT bits; the first bit is 0 when it is negative."
  (let ((value (next-bits bits count)))
    (if (or (zerop count) (logbitp (1- count) value))
        value
        (- value (1- (ash 1 count))))))

(defun next-symbol (bits table)
  (destructuring-bind (counts . symbols) (or table (image-error "the file is damaged."))
    (loop with code = 0 and first = 0 and index = 0
          for count across counts
          do (setf code (logior (ash code 1) (next-bit bits))
                   first (ash first 1))
             (when (< (- code first) count)
               (return (aref symbols (+ index (- code first)))))
             (incf index count)
             (incf first count)
          finally (image-error "the file is damaged."))))

;;; Scans

(defstruct jpeg-scan
  bits components first last high low
  (rest-of-band 0))                     ; the blocks to come that have no more of it

(defun put-coefficient (component start index value)
  (when (> index 63) (image-error "the file is damaged."))
  (setf (aref (the coefficients (jpeg-component-coefficients component))
              (+ start (aref *zigzag* index)))
        ;; a damaged file can give more than there is room for
        (max -1048576 (min 1048575 value))))

(defun read-dc (scan component start)
  (let ((bits (jpeg-scan-bits scan)) (low (jpeg-scan-low scan)))
    (if (plusp (jpeg-scan-high scan))
        (when (plusp (next-bit bits))
          (let ((data (jpeg-component-coefficients component)))
            (setf (aref data start) (logior (aref data start) (ash 1 low)))))
        (let ((size (next-symbol bits (jpeg-component-dc-table component))))
          (when (> size 16) (image-error "the file is damaged."))
          (put-coefficient component start 0
                           (ash (incf (jpeg-component-prediction component)
                                      (next-number bits size))
                                low))))))

(defun read-ac (scan component start)
  (if (plusp (jpeg-scan-rest-of-band scan))
      (decf (jpeg-scan-rest-of-band scan))
      (loop with bits = (jpeg-scan-bits scan)
            with index = (max 1 (jpeg-scan-first scan))
            while (<= index (jpeg-scan-last scan))
            do (multiple-value-bind (run size)
                   (floor (next-symbol bits (jpeg-component-ac-table component)) 16)
                 (cond ((plusp size)
                        (incf index run)
                        (put-coefficient component start index
                                         (ash (next-number bits size)
                                              (jpeg-scan-low scan)))
                        (incf index))
                       ((= run 15) (incf index 16))
                       (t (setf (jpeg-scan-rest-of-band scan)
                                (+ (ash 1 run) (next-bits bits run) -1))
                          (return)))))))

(defun refine-ac (scan component start)
  "One more bit for the coefficients there are, and new ones between them."
  (let ((bits (jpeg-scan-bits scan))
        (data (jpeg-component-coefficients component))
        (unit (ash 1 (jpeg-scan-low scan)))
        (index (max 1 (jpeg-scan-first scan)))
        (last (jpeg-scan-last scan)))
    (declare (type coefficients data))
    (flet ((place () (+ start (aref *zigzag* index)))
           (refine (place)
             (when (plusp (next-bit bits))
               (let ((value (aref data place)))
                 (unless (logtest unit (abs value))
                   (incf (aref data place) (if (plusp value) unit (- unit))))))))
      (when (zerop (jpeg-scan-rest-of-band scan))
        (loop while (<= index last)
              do (multiple-value-bind (run size)
                     (floor (next-symbol bits (jpeg-component-ac-table component)) 16)
                   (when (and (zerop size) (< run 15))
                     (setf (jpeg-scan-rest-of-band scan)
                           (+ (ash 1 run) (next-bits bits run)))
                     (return))
                   (let ((new (cond ((zerop size) 0)
                                    ((plusp (next-bit bits)) unit)
                                    (t (- unit)))))
                     ;; over RUN zeros, and what is not zero between them
                     (loop while (<= index last)
                           do (let ((place (place)))
                                (cond ((/= 0 (aref data place)) (refine place))
                                      ((plusp run) (decf run))
                                      (t (setf (aref data place) new)
                                         (return))))
                              (incf index))
                     (incf index)))))
      (when (plusp (jpeg-scan-rest-of-band scan))
        (loop while (<= index last)
              do (let ((place (place)))
                   (when (/= 0 (aref data place)) (refine place)))
                 (incf index))
        (decf (jpeg-scan-rest-of-band scan))))))

(defun read-block (scan component column row)
  (let ((start (* 64 (+ column (* row (jpeg-component-blocks-wide component))))))
    (when (zerop (jpeg-scan-first scan)) (read-dc scan component start))
    (when (plusp (jpeg-scan-last scan))
      (if (plusp (jpeg-scan-high scan))
          (refine-ac scan component start)
          (read-ac scan component start)))))

(defun pass-restart-marker (scan)
  (let* ((bits (jpeg-scan-bits scan)) (position (jpeg-bits-position bits)))
    (unless (and (= #xFF (octets-field (jpeg-bits-octets bits) position 1))
                 (<= #xD0 (octets-field (jpeg-bits-octets bits) (1+ position) 1) #xD7))
      (image-error "the file is damaged."))
    (setf (jpeg-bits-position bits) (+ position 2)
          (jpeg-bits-left bits) 0
          (jpeg-scan-rest-of-band scan) 0)
    (dolist (component (jpeg-scan-components scan))
      (setf (jpeg-component-prediction component) 0))))

(defun read-scan (jpeg position)
  "Read the scan whose segment is at POSITION; return where its data end."
  (let* ((octets (jpeg-octets jpeg))
         (count (octets-field octets (+ position 2) 1))
         (after (+ position 3 (* 2 count)))
         (components
           (loop for i below count
                 for place = (+ position 3 (* 2 i))
                 for id = (octets-field octets place 1)
                 for tables = (octets-field octets (1+ place) 1)
                 for component = (or (find id (jpeg-components jpeg)
                                           :key #'jpeg-component-id)
                                     (image-error "the file is damaged."))
                 do (setf (jpeg-component-prediction component) 0
                          (jpeg-component-dc-table component)
                          (gethash (ash tables -4) (jpeg-huffman jpeg))
                          (jpeg-component-ac-table component)
                          (gethash (+ 16 (logand tables 15)) (jpeg-huffman jpeg)))
                 collect component))
         (progressivep (jpeg-progressivep jpeg))
         (bands (octets-field octets (+ after 2) 1))
         (scan (make-jpeg-scan
                :bits (make-jpeg-bits octets (+ position (octets-field octets position 2 t)))
                :components components
                :first (if progressivep (octets-field octets after 1) 0)
                :last (if progressivep (octets-field octets (1+ after) 1) 63)
                :high (if progressivep (ash bands -4) 0)
                :low (if progressivep (logand bands 15) 0)))
         (units 0))
    (when (or (null components) (> (jpeg-scan-last scan) 63))
      (image-error "the file is damaged."))
    (flet ((next-unit ()
             (when (and (plusp (jpeg-restart jpeg)) (plusp units)
                        (zerop (mod units (jpeg-restart jpeg))))
               (pass-restart-marker scan))
             (incf units)))
      (if (rest components)
          (let ((one (first components)))
            (dotimes (row (floor (jpeg-component-blocks-high one)
                                 (jpeg-component-down one)))
              (dotimes (column (floor (jpeg-component-blocks-wide one)
                                      (jpeg-component-across one)))
                (next-unit)
                (dolist (component components)
                  (let ((across (jpeg-component-across component))
                        (down (jpeg-component-down component)))
                    (dotimes (y down)
                      (dotimes (x across)
                        (read-block scan component (+ x (* column across))
                                    (+ y (* row down))))))))))
          (let ((component (first components)))
            (dotimes (row (jpeg-component-used-high component))
              (dotimes (column (jpeg-component-used-wide component))
                (next-unit)
                (read-block scan component column row))))))
    (jpeg-bits-position (jpeg-scan-bits scan))))

;;; Segments

(defun read-frame (jpeg position progressivep)
  (let* ((octets (jpeg-octets jpeg))
         (height (octets-field octets (+ position 3) 2 t))
         (width (octets-field octets (+ position 5) 2 t))
         (count (octets-field octets (+ position 7) 1)))
    (unless (and (= 8 (octets-field octets (+ position 2) 1)) (member count '(1 3))
                 (null (jpeg-components jpeg)))
      (image-error "a JPEG file of a kind that clautolisp cannot read."))
    (check-size width height)
    (let* ((samplings (loop for i below count
                            collect (octets-field octets (+ position 9 (* 3 i)) 1)))
           (across (loop for sampling in samplings maximize (ash sampling -4)))
           (down (loop for sampling in samplings maximize (logand sampling 15))))
      (unless (every (lambda (sampling)
                       (and (<= 1 (ash sampling -4) 4) (<= 1 (logand sampling 15) 4)))
                     samplings)
        (image-error "the file is damaged."))
      (setf (jpeg-width jpeg) width
            (jpeg-height jpeg) height
            (jpeg-progressivep jpeg) progressivep
            (jpeg-components jpeg)
            (loop for sampling in samplings
                  for place from (+ position 8) by 3
                  collect
                  (let* ((h (ash sampling -4)) (v (logand sampling 15))
                         (wide (* h (ceiling width (* 8 across))))
                         (high (* v (ceiling height (* 8 down)))))
                    (make-jpeg-component
                     :id (octets-field octets place 1)
                     :across h :down v
                     :quantization (logand 3 (octets-field octets (+ place 2) 1))
                     :blocks-wide wide :blocks-high high
                     :used-wide (ceiling (* width h) (* 8 across))
                     :used-high (ceiling (* height v) (* 8 down))
                     :coefficients (make-array (* 64 wide high)
                                               :element-type '(signed-byte 32)
                                               :initial-element 0))))))))

(defun read-quantization (jpeg position end)
  (let ((octets (jpeg-octets jpeg)))
    (loop while (< position end)
          do (let* ((head (octets-field octets position 1))
                    (size (if (plusp (ash head -4)) 2 1))
                    (table (make-array 64)))
               (dotimes (i 64)
                 (setf (aref table (aref *zigzag* i))
                       (octets-field octets (+ position 1 (* i size)) size t)))
               (setf (aref (jpeg-tables jpeg) (logand head 3)) table)
               (incf position (1+ (* 64 size)))))))

(defun read-huffman (jpeg position end)
  (let ((octets (jpeg-octets jpeg)))
    (loop while (< position end)
          do (let* ((counts (coerce (loop for i from 1 to 16
                                          collect (octets-field octets (+ position i) 1))
                                    'vector))
                    (count (reduce #'+ counts))
                    (symbols (coerce (loop for i below count
                                           collect (octets-field octets (+ position 17 i) 1))
                                     'vector)))
               (setf (gethash (octets-field octets position 1) (jpeg-huffman jpeg))
                     (cons counts symbols))
               (incf position (+ 17 count))))))

(defun read-jpeg (octets)
  "The JPEG of OCTETS, all its scans read."
  (loop with jpeg = (make-jpeg :octets octets)
        with position = 2 and scans = 0
        do (loop until (= #xFF (octets-field octets position 1)) do (incf position))
           (loop while (= #xFF (octets-field octets position 1)) do (incf position))
           (let ((marker (octets-field octets position 1)))
             (incf position)
             (cond
               ((= marker #xD9)
                (when (zerop scans) (image-error "the file is damaged."))
                (return jpeg))
               ((or (<= #xD0 marker #xD8) (<= marker 1)))
               (t
                (let ((end (+ position (octets-field octets position 2 t))))
                  (case marker
                    (#xDB (read-quantization jpeg (+ position 2) end))
                    (#xC4 (read-huffman jpeg (+ position 2) end))
                    ((#xC0 #xC1 #xC2) (read-frame jpeg position (= marker #xC2)))
                    ((#xC3 #xC5 #xC6 #xC7 #xC9 #xCA #xCB #xCD #xCE #xCF)
                     (image-error "a JPEG file of a kind that clautolisp cannot read."))
                    (#xDD (setf (jpeg-restart jpeg) (octets-field octets (+ position 2) 2 t)))
                    ;; what Adobe writes tells whether the colours are red, green, blue
                    (#xEE (when (and (>= (- end position) 14)
                                     (loop for c across "Adobe"
                                           for i from (+ position 2)
                                           always (= (char-code c)
                                                     (octets-field octets i 1))))
                            (setf (jpeg-transform jpeg)
                                  (octets-field octets (+ position 13) 1))))
                    (#xDA (incf scans)
                     (setf end (read-scan jpeg position))))
                  (setf position end)))))))

;;; From the coefficients to the pixels

(defparameter *cosines*
  (let ((table (make-array 64 :element-type 'double-float)))
    (dotimes (x 8 table)
      (dotimes (u 8)
        (setf (aref table (+ u (* 8 x)))
              (* (if (zerop u) (sqrt 0.125d0) 0.5d0)
                 (cos (/ (* (1+ (* 2 x)) u pi) 16)))))))
  "What the coefficient U is worth in the sample X: at U + 8 X.")

(defun component-samples (jpeg component)
  "The samples of COMPONENT, rows of 8 for each of its blocks."
  (let* ((wide (jpeg-component-blocks-wide component))
         (high (jpeg-component-blocks-high component))
         (stride (* 8 wide))
         (data (jpeg-component-coefficients component))
         (table (or (aref (jpeg-tables jpeg) (jpeg-component-quantization component))
                    (image-error "the file is damaged.")))
         (cosines *cosines*)
         (half (make-array 64 :element-type 'double-float))
         (samples (make-array (* 64 wide high) :element-type 'octet)))
    (declare (type coefficients data)
             (type (simple-array double-float (64)) cosines half))
    (dotimes (row high samples)
      (dotimes (column wide)
        (let ((start (* 64 (+ column (* row wide)))))
          (dotimes (v 8)
            (dotimes (x 8)
              (setf (aref half (+ x (* 8 v)))
                    (loop for u below 8
                          for value = (aref data (+ start u (* 8 v)))
                          unless (zerop value)
                            sum (* value (aref table (+ u (* 8 v)))
                                   (aref cosines (+ u (* 8 x))))
                              into total of-type double-float
                          finally (return total)))))
          (dotimes (y 8)
            (dotimes (x 8)
              (let ((total 128d0))
                (declare (type double-float total))
                (dotimes (v 8)
                  (incf total (* (aref half (+ x (* 8 v))) (aref cosines (+ v (* 8 y))))))
                (setf (aref samples (+ x (* 8 column) (* stride (+ y (* 8 row)))))
                      (max 0 (min 255 (round total))))))))))))

(defun jpeg-pixels (octets)
  "The PIXELS of the JPEG file that holds OCTETS."
  (let* ((jpeg (read-jpeg octets))
         (width (jpeg-width jpeg)) (height (jpeg-height jpeg))
         (components (jpeg-components jpeg))
         (across (reduce #'max components :key #'jpeg-component-across))
         (down (reduce #'max components :key #'jpeg-component-down))
         (planes (loop for component in components
                       collect (component-samples jpeg component)))
         (pixels (make-pixels width height))
         (rgbp (or (eql 0 (jpeg-transform jpeg))
                   (and (null (jpeg-transform jpeg))
                        (equal '(82 71 66) (mapcar #'jpeg-component-id components))))))
    (flet ((octet (value) (max 0 (min 255 (round value)))))
      (dotimes (y height pixels)
        (dotimes (x width)
          (destructuring-bind (one &optional two three)
              (loop for component in components
                    for plane in planes
                    collect (aref plane
                                  (+ (floor (* x (jpeg-component-across component)) across)
                                     (* 8 (jpeg-component-blocks-wide component)
                                        (floor (* y (jpeg-component-down component))
                                               down)))))
            (cond ((null two) (put-pixel pixels x y one one one 255))
                  (rgbp (put-pixel pixels x y three two one 255))
                  (t (let ((blue (- two 128)) (red (- three 128)))
                       (put-pixel pixels x y
                                  (octet (+ one (* 1.772d0 blue)))
                                  (octet (- one (* 0.344136d0 blue) (* 0.714136d0 red)))
                                  (octet (+ one (* 1.402d0 red)))
                                  255))))))))))
