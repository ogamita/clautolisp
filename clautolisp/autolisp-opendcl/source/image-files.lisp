(in-package #:clautolisp.autolisp-opendcl)

;;;; image-files.lisp -- the files a program gives to a project as pictures, and the
;;;; icons it takes out of it.
;;;;
;;;; As in OpenDCL, bitmaps, GIF, JPEG and metafiles are kept as they are, a PNG
;;;; becomes a bitmap, where the transparent parts are light grey, which OpenDCL does
;;;; not show; and an icon becomes an image list.

(define-condition image-file-error (error)
  ((text :initarg :text :reader image-file-error-text))
  (:report (lambda (condition stream)
             (write-string (image-file-error-text condition) stream))))

(defun image-error (control &rest arguments)
  (error 'image-file-error :text (apply #'format nil control arguments)))

(defun octets-field (octets position size &optional big-endian)
  "The number of SIZE octets at POSITION."
  (when (> (+ position size) (length octets))
    (image-error "the file is cut short."))
  (loop for i below size
        sum (ash (aref octets (+ position i))
                 (* 8 (if big-endian (- size i 1) i)))))

(defun signed-field (octets position size)
  (let ((value (octets-field octets position size)))
    (if (logbitp (1- (* 8 size)) value) (- value (ash 1 (* 8 size))) value)))

(defun magic-p (octets &rest magic)
  (and (>= (length octets) (length magic))
       (every #'eql octets magic)))

(defun image-file-kind (octets)
  (cond ((magic-p octets #x42 #x4D) :bmp)
        ((magic-p octets #x47 #x49 #x46 #x38) :gif)
        ((magic-p octets #xFF #xD8) :jpeg)
        ((magic-p octets #x89 #x50 #x4E #x47 13 10 26 10) :png)
        ((or (magic-p octets 0 0 1 0) (magic-p octets 0 0 2 0)) :icon)
        ((magic-p octets #xD7 #xCD #xC6 #x9A) :metafile)
        ((and (magic-p octets 1 0 0 0) (>= (length octets) 44)
              (= (octets-field octets 40 4) #x464D4520))
         :enhanced-metafile)))

(defun jpeg-size (octets)
  (loop with position = 2
        do (let ((marker (octets-field octets (1+ position) 1)))
             (when (and (<= #xC0 marker #xCF) (not (member marker '(#xC4 #xC8 #xCC))))
               (return (list (octets-field octets (+ position 7) 2 t)
                             (octets-field octets (+ position 5) 2 t))))
             (incf position (+ 2 (octets-field octets (+ position 2) 2 t))))))

(defun image-size (octets)
  "The width and the height in pixels of a bitmap, a GIF or a JPEG file, or NIL."
  (handler-case
      (case (image-file-kind octets)
        ;; the height is negative when the first line is that of the top
        (:bmp (list (abs (signed-field octets 18 4)) (abs (signed-field octets 22 4))))
        (:gif (list (octets-field octets 6 2) (octets-field octets 8 2)))
        (:jpeg (jpeg-size octets)))
    (image-file-error () nil)))

;;; Pixels: a vector with four octets for each, blue, green, red and alpha, from
;;; the upper left corner.

(defstruct (pixels (:constructor make-pixels
                       (width height
                        &aux (octets (make-array (* 4 width height)
                                                 :element-type 'octet
                                                 :initial-element 0)))))
  width height octets)

(defun put-pixel (pixels x y blue green red alpha)
  (let ((octets (pixels-octets pixels))
        (position (* 4 (+ x (* y (pixels-width pixels))))))
    (setf (aref octets position) blue
          (aref octets (+ position 1)) green
          (aref octets (+ position 2)) red
          (aref octets (+ position 3)) alpha)))

(defun check-size (width height)
  (unless (and (< 0 width 32768) (< 0 height 32768) (<= (* width height) 67108864))
    (image-error "an image of ~D by ~D pixels." width height)))

(defun packed-value (octets position x depth)
  "The value number X in the row at POSITION, of DEPTH bits, 8 at most."
  (let ((per-octet (floor 8 depth)))
    (multiple-value-bind (octet rest) (floor x per-octet)
      (ldb (byte depth (* depth (- per-octet rest 1)))
           (octets-field octets (+ position octet) 1)))))

(defun dib-pixels (octets header &key (start nil) icon)
  "The pixels of the bitmap whose header is at HEADER in OCTETS, its lines at START.
Second value: whether one of them has an alpha. Third value: where the lines end.
ICON: its height counts those of its mask."
  (let* ((size (octets-field octets header 4))
         (width (signed-field octets (+ header 4) 4))
         (rows (signed-field octets (+ header 8) 4))
         (height (if icon (floor (abs rows) 2) (abs rows)))
         (depth (octets-field octets (+ header 14) 2))
         (stride (* 4 (ceiling (* width depth) 32)))
         (colors (if (<= depth 8)
                     (let ((count (octets-field octets (+ header 32) 4)))
                       (if (zerop count) (ash 1 depth) count))
                     0))
         (palette (+ header size))
         (start (or start (+ palette (* 4 colors))))
         (alphap nil))
    (check-size width height)
    (unless (and (member depth '(1 4 8 16 24 32))
                 (zerop (octets-field octets (+ header 16) 4)))
      (image-error "a bitmap of ~D bits a pixel~@[, packed~]." depth
                   (plusp (octets-field octets (+ header 16) 4))))
    (octets-field octets (+ start (* stride height) -1) 1) ; all of it is there
    (let ((pixels (make-pixels width height)))
      (dotimes (y height)
        (let ((row (+ start (* stride (if (plusp rows) (- height y 1) y)))))
          (dotimes (x width)
            (cond
              ((<= depth 8)
               (let ((color (+ palette (* 4 (packed-value octets row x depth)))))
                 (put-pixel pixels x y (octets-field octets color 1)
                            (octets-field octets (+ color 1) 1)
                            (octets-field octets (+ color 2) 1) 255)))
              ((= depth 16)             ; five bits for each colour
               (let ((value (octets-field octets (+ row (* 2 x)) 2)))
                 (flet ((color (position)
                          (let ((five (ldb (byte 5 position) value)))
                            (+ (ash five 3) (ash five -2)))))
                   (put-pixel pixels x y (color 0) (color 5) (color 10) 255))))
              (t
               (let* ((position (+ row (* x (floor depth 8))))
                      (alpha (if (= depth 32) (aref octets (+ position 3)) 255)))
                 (when (and (= depth 32) (plusp alpha)) (setf alphap t))
                 (put-pixel pixels x y (aref octets position)
                            (aref octets (+ position 1))
                            (aref octets (+ position 2)) alpha)))))))
      (values pixels alphap (+ start (* stride height))))))

(defun apply-mask (pixels octets start)
  "The pixels whose bit is 1 in the lines at START, from the bottom, are not seen;
the others are."
  (let* ((width (pixels-width pixels)) (height (pixels-height pixels))
         (stride (* 4 (ceiling width 32))))
    (dotimes (y height pixels)
      (dotimes (x width)
        (setf (aref (pixels-octets pixels) (+ 3 (* 4 (+ x (* y width)))))
              (if (= 1 (packed-value octets (+ start (* stride (- height y 1))) x 1))
                  0
                  255))))))

(defun bmp-file (width height depth put-row &optional (palette #()))
  "A .bmp file. PUT-ROW is called with a buffer and the number of a row."
  (let* ((buffer (make-octet-buffer))
         (stride (* 4 (ceiling (* width depth) 32)))
         (start (+ 54 (length palette)))
         (size (* stride height)))
    (put-octets buffer #(#x42 #x4D))
    (loop for (field octets) in `((,(+ start size) 4) (0 4) (,start 4)
                                  (40 4) (,width 4) (,height 4) (1 2) (,depth 2) (0 4)
                                  (,size 4) (0 4) (0 4) (0 4) (0 4))
          do (put-number buffer octets field))
    (put-octets buffer palette)
    (loop for y from (1- height) downto 0
          for end = (+ (length buffer) stride)
          do (funcall put-row buffer y)
             (loop while (< (length buffer) end) do (put-octet buffer 0)))
    (buffer-octets buffer)))

(defun bitmap-on-light-grey (pixels)
  "A .bmp file of PIXELS, on the grey that OpenDCL does not show."
  (let ((octets (pixels-octets pixels)) (width (pixels-width pixels)))
    (bmp-file width (pixels-height pixels) 24
              (lambda (buffer y)
                (dotimes (x width)
                  (let* ((position (* 4 (+ x (* y width))))
                         (alpha (aref octets (+ position 3))))
                    (dotimes (i 3)
                      (put-octet buffer
                                 (floor (+ (* alpha (aref octets (+ position i)))
                                           (* (- 255 alpha) #xC0))
                                        255)))))))))

(defun bits-row (buffer width function)
  "Put a row of bits, those FUNCTION gives for the columns, the leftmost the highest."
  (loop for start from 0 below width by 8
        do (put-octet buffer
                      (loop for i below 8
                            for x = (+ start i)
                            sum (if (and (< x width) (funcall function x))
                                    (ash 1 (- 7 i))
                                    0)))))

(defun pixels-image-list (pixels)
  "The image list Windows makes of an icon: there is room for four in a row."
  (let* ((octets (pixels-octets pixels))
         (width (pixels-width pixels)) (height (pixels-height pixels)))
    (list :image-list
          :count 1 :width width :height height
          :image (bmp-file (* 4 width) height 32
                           (lambda (buffer y)
                             (put-octets buffer (subseq octets (* 4 width y)
                                                        (* 4 width (1+ y))))))
          :mask (bmp-file (* 4 width) height 1
                          (lambda (buffer y)
                            (bits-row buffer (* 4 width)
                                      (lambda (x)
                                        (and (< x width)
                                             (zerop (aref octets
                                                          (+ 3 (* 4 (+ x (* y width))))))))))
                          #(0 0 0 0 255 255 255 0)))))

;;; PNG

(defun png-chunks (octets)
  "((TYPE START END)...)"
  (loop with position = 8
        for size = (progn (octets-field octets position 8)
                          (octets-field octets position 4 t))
        for type = (map 'string #'code-char (subseq octets (+ position 4) (+ position 8)))
        for end = (+ position 8 size)
        when (> (+ end 4) (length octets)) do (image-error "the file is cut short.")
        collect (list type (+ position 8) end)
        until (string= type "IEND")
        do (setf position (+ end 4))))

(defun undo-png-filters (octets stride height before)
  "Each row of OCTETS starts with the number of its filter. BEFORE is how far the
pixel to the left is. Return the rows without these numbers."
  (declare (type octets octets) (type fixnum stride height before))
  (let ((rows (make-array (* stride height) :element-type 'octet)))
    (dotimes (y height rows)
      (let* ((from (* y (1+ stride))) (to (* y stride))
             (filter (aref octets from)))
        (dotimes (i stride)
          (let ((left (if (>= i before) (aref rows (- (+ to i) before)) 0))
                (up (if (plusp y) (aref rows (- (+ to i) stride)) 0))
                (corner (if (and (plusp y) (>= i before))
                            (aref rows (- (+ to i) stride before))
                            0)))
            (setf (aref rows (+ to i))
                  (logand #xFF
                          (+ (aref octets (+ from 1 i))
                             (case filter
                               (0 0)
                               (1 left)
                               (2 up)
                               (3 (floor (+ left up) 2))
                               (4 (let* ((guess (- (+ left up) corner))
                                         (a (abs (- guess left)))
                                         (b (abs (- guess up)))
                                         (c (abs (- guess corner))))
                                    (cond ((and (<= a b) (<= a c)) left)
                                          ((<= b c) up)
                                          (t corner))))
                               (t (image-error "a PNG with an unknown filter."))))))))))))

(defun png-passes (width height interlacedp)
  "The images a PNG file is made of, (X Y RIGHT DOWN WIDTH HEIGHT) each: where its first
pixel goes, how far apart the others are, and its size. An interlaced one has up to 7."
  (if interlacedp
      (loop for (x y right down) in '((0 0 8 8) (4 0 8 8) (0 4 4 8) (2 0 4 4)
                                      (0 2 2 4) (1 0 2 2) (0 1 1 2))
            when (and (< x width) (< y height))
              collect (list x y right down
                            (ceiling (- width x) right) (ceiling (- height y) down)))
      (list (list 0 0 1 1 width height))))

(defun png-pixels (octets)
  "The pixels of a PNG file."
  (let* ((chunks (png-chunks octets))
         (header (or (second (assoc "IHDR" chunks :test #'string=))
                     (image-error "a PNG without a header.")))
         (width (octets-field octets header 4 t))
         (height (octets-field octets (+ header 4) 4 t))
         (depth (octets-field octets (+ header 8) 1))
         (kind (octets-field octets (+ header 9) 1))
         (channels (or (cdr (assoc kind '((0 . 1) (2 . 3) (3 . 1) (4 . 2) (6 . 4))))
                       (image-error "a PNG of an unknown kind.")))
         (palette (assoc "PLTE" chunks :test #'string=))
         (alphas (assoc "tRNS" chunks :test #'string=)))
    (check-size width height)
    (unless (member depth (if (member kind '(0 3)) '(1 2 4 8 16) '(8 16)))
      (image-error "a PNG of ~D bits." depth))
    (when (and (= kind 3) (null palette))
      (image-error "a PNG without its colours."))
    (let* ((passes (png-passes width height
                               (plusp (octets-field octets (+ header 12) 1))))
           (packed (make-octet-buffer))
           (pixels (make-pixels width height))
           (top (1- (ash 1 (min depth 8))))
           (stride 0) (rows #()))
      (flet ((stride (width) (ceiling (* width channels depth) 8)))
        (loop for (type start end) in chunks
              when (string= type "IDAT") do (put-octets packed (subseq octets start end)))
        (let ((filtered (handler-case
                            (zlib-uncompress (buffer-octets packed) 0
                                             (loop for (nil nil nil nil width height) in passes
                                                   sum (* height (1+ (stride width)))))
                          (opendcl-project-error () (image-error "a damaged PNG."))))
              (start 0))
        (labels ((value (y x channel)   ; of 16 bits, the higher octet
                   (if (< depth 8)
                       (packed-value rows (* y stride) x depth)
                       (aref rows (+ (* y stride)
                                     (* (floor depth 8) (+ channel (* channels x)))))))
                 (whole (y x channel)
                   (if (= depth 16)
                       (octets-field rows (+ (* y stride)
                                             (* 2 (+ channel (* channels x))))
                                     2 t)
                       (value y x channel)))
                 (seen (y x)            ; one colour can stand for nothing
                   (if (and alphas
                            (loop for channel below channels
                                  always (= (whole y x channel)
                                            (octets-field octets
                                                          (+ (second alphas) (* 2 channel))
                                                          2 t))))
                       0
                       255)))
          (flet ((put (x y column row)  ; the pixel X Y of the rows
              (ecase kind
                ((0 4)
                 (let ((grey (floor (* 255 (value y x 0)) top)))
                   (put-pixel pixels column row grey grey grey
                              (if (= kind 4) (value y x 1) (seen y x)))))
                ((2 6)
                 (put-pixel pixels column row (value y x 2) (value y x 1) (value y x 0)
                            (if (= kind 6) (value y x 3) (seen y x))))
                (3
                 (let* ((index (value y x 0))
                        (color (+ (second palette) (* 3 index)))
                        (alpha (and alphas (+ (second alphas) index))))
                   (unless (<= (+ color 3) (third palette))
                     (image-error "a damaged PNG."))
                   (put-pixel pixels column row
                              (aref octets (+ color 2)) (aref octets (1+ color))
                              (aref octets color)
                              (if (and alpha (< alpha (third alphas)))
                                  (aref octets alpha)
                                  255)))))))
            (loop for (left up right down width height) in passes
                  do (setf stride (stride width))
                     (let ((end (+ start (* height (1+ stride)))))
                       (setf rows (undo-png-filters (subseq filtered start end) stride height
                                                    (max 1 (floor (* channels depth) 8)))
                             start end))
                     (dotimes (y height)
                       (dotimes (x width)
                         (put x y (+ left (* right x)) (+ up (* down y))))))
            pixels)))))))

;;; Icons

(defun icon-pixels (octets)
  "The pixels of the image of an .ico or .cur file that is nearest to 32 by 32, the
one with the most colours."
  (let ((count (octets-field octets 4 2)) (best nil) (best-rank nil))
    (dotimes (i count)
      (let* ((entry (+ 6 (* 16 i)))
             (start (octets-field octets (+ entry 12) 4))
             (width (octets-field octets entry 1))
             (pngp (= (octets-field octets start 4) #x474E5089))
             (rank (list (abs (- 32 (if (zerop width) 256 width)))
                         (- (if pngp 32 (octets-field octets (+ start 14) 2))))))
        (when (or (null best)
                  (< (first rank) (first best-rank))
                  (and (= (first rank) (first best-rank))
                       (< (second rank) (second best-rank))))
          (setf best start best-rank rank))))
    (unless best (image-error "an icon without an image."))
    (if (= (octets-field octets best 4) #x474E5089)
        (png-pixels (subseq octets best))
        (multiple-value-bind (pixels alphap mask) (dib-pixels octets best :icon t)
          (if alphap pixels (apply-mask pixels octets mask))))))

(defun icon-file (image-list)
  "An .ico file of the first image of IMAGE-LIST."
  (destructuring-bind (&key width height image mask &allow-other-keys) (rest image-list)
    (multiple-value-bind (sheet alphap)
        (dib-pixels image 14 :start (octets-field image 10 4))
      (let ((masks (and mask (dib-pixels mask 14 :start (octets-field mask 10 4))))
            (buffer (make-octet-buffer))
            (size (+ 40 (* 4 width height) (* 4 (ceiling width 32) height))))
        (labels ((place (pixels x y) (* 4 (+ x (* y (pixels-width pixels)))))
                 (seen (x y)
                   (cond (alphap (plusp (aref (pixels-octets sheet)
                                              (+ 3 (place sheet x y)))))
                         ;; white is not seen
                         (masks (< (aref (pixels-octets masks) (place masks x y)) 128))
                         (t t))))
          (when (or (> width (pixels-width sheet)) (> height (pixels-height sheet)))
            (image-error "an image list that is damaged."))
          (loop for (field octets) in `((0 2) (1 2) (1 2)
                                        (,(mod width 256) 1) (,(mod height 256) 1)
                                        (0 1) (0 1) (1 2) (32 2) (,size 4) (22 4)
                                        (40 4) (,width 4) (,(* 2 height) 4) (1 2) (32 2)
                                        (0 4) (0 4) (0 4) (0 4) (0 4) (0 4))
                do (put-number buffer octets field))
          (loop for y from (1- height) downto 0
                do (dotimes (x width)
                     (let ((position (place sheet x y)) (octets (pixels-octets sheet)))
                       (dotimes (i 3) (put-octet buffer (aref octets (+ position i))))
                       (put-octet buffer (cond (alphap (aref octets (+ position 3)))
                                               ((seen x y) 255)
                                               (t 0))))))
          (loop for y from (1- height) downto 0
                for end = (+ (length buffer) (* 4 (ceiling width 32)))
                do (bits-row buffer width (lambda (x) (not (seen x y))))
                   (loop while (< (length buffer) end) do (put-octet buffer 0)))
          (buffer-octets buffer))))))

;;; GIF

(defun gif-indices (octets position count)
  "The first COUNT numbers of colours that the blocks at POSITION hold."
  (let* ((least (1+ (octets-field octets position 1)))
         (clear (ash 1 (1- least)))
         (data (make-octet-buffer))
         (result (make-octet-buffer count))
         (bits 0) (room 0) (at 0))
    (unless (<= 3 least 9) (image-error "a damaged GIF."))
    (loop with start = (1+ position)
          for size = (octets-field octets start 1)
          until (zerop size)
          do (octets-field octets start (1+ size)) ; all of it is there
             (put-octets data (subseq octets (1+ start) (+ start 1 size)))
             (incf start (1+ size)))
    (let ((befores (make-array 4096)) (lasts (make-array 4096 :element-type 'octet))
          (width least) (next (+ clear 2)) (previous nil)
          (string (make-octet-buffer 64)))
      (dotimes (i clear) (setf (aref lasts i) i (aref befores i) nil))
      (loop
        (loop while (< room width)
              do (when (>= at (length data)) (image-error "the file is cut short."))
                 (setf bits (logior bits (ash (aref data at) room)))
                 (incf at)
                 (incf room 8))
        (let ((code (ldb (byte width 0) bits)))
          (setf bits (ash bits (- width)))
          (decf room width)
          (cond
            ((= code clear) (setf width least next (+ clear 2) previous nil))
            ((= code (1+ clear)) (image-error "the file is cut short."))
            (t
             (when (or (> code next) (and (= code next) (null previous))
                       (and (null previous) (>= code clear)))
               (image-error "a damaged GIF."))
             ;; the colours of a code, the last one first
             (setf (fill-pointer string) 0)
             (loop for one = (if (= code next) previous code) then (aref befores one)
                   while one do (put-octet string (aref lasts one)))
             (let ((first (aref string (1- (length string)))))
               (loop for i from (1- (length string)) downto 0
                     do (put-octet result (aref string i)))
               (when (= code next) (put-octet result first))
               (when (and previous (< next 4096))
                 (setf (aref befores next) previous
                       (aref lasts next) first)
                 (incf next)
                 (when (and (= next (ash 1 width)) (< width 12)) (incf width))))
             (setf previous code)
             (when (>= (length result) count) (return result)))))))))

(defun gif-pixels (octets)
  "The first image of a GIF file."
  (let* ((width (octets-field octets 6 2)) (height (octets-field octets 8 2))
         (flags (octets-field octets 10 1))
         (palette 13)
         (colors (if (logbitp 7 flags) (ash 2 (ldb (byte 3 0) flags)) 0))
         (position (+ palette (* 3 colors)))
         (hidden nil))
    (check-size width height)
    (loop
      (case (octets-field octets position 1)
        (#x21
         (when (and (= (octets-field octets (1+ position) 1) #xF9)
                    (logbitp 0 (octets-field octets (+ position 3) 1)))
           (setf hidden (octets-field octets (+ position 6) 1)))
         (incf position 2)
         (loop for size = (octets-field octets position 1)
               do (incf position (1+ size))
               until (zerop size)))
        (#x2C (return))
        (t (image-error "a GIF without an image."))))
    (destructuring-bind (left top wide high flags)
        (loop for (offset size) in '((1 2) (3 2) (5 2) (7 2) (9 1))
              collect (octets-field octets (+ position offset) size))
      (check-size wide high)
      (incf position 10)
      (when (logbitp 7 flags)
        (setf palette position
              colors (ash 2 (ldb (byte 3 0) flags)))
        (incf position (* 3 colors)))
      (let ((indices (gif-indices octets position (* wide high)))
            (pixels (make-pixels width height))
            (rows (if (logbitp 6 flags) ; interlaced
                      (loop for (start step) in '((0 8) (4 8) (2 4) (1 2))
                            append (loop for y from start below high by step collect y))
                      (loop for y below high collect y))))
        (loop for y in rows
              for start from 0 by wide
              do (dotimes (x wide)
                   (let ((index (aref indices (+ start x))))
                     (when (and (not (eql index hidden)) (< index colors)
                                (< (+ left x) width) (< (+ top y) height))
                       (flet ((color (i) (octets-field octets (+ palette (* 3 index) i) 1)))
                         (put-pixel pixels (+ left x) (+ top y)
                                    (color 2) (color 1) (color 0) 255))))))
        pixels))))

;;; Files

(defun picture-of-file (id octets)
  "The picture ID of a project, (:picture ...), made of the file that holds OCTETS."
  (flet ((picture (type &rest options)
           (list* :picture :id id :type type options)))
    (let ((kind (image-file-kind octets)))
      (ecase kind
        ((:bmp :gif :jpeg)
         (unless (image-size octets) (image-error "the file is cut short."))
         (picture :bitmap :data octets))
        ((:metafile :enhanced-metafile) (picture kind :data octets))
        (:png (picture :bitmap :data (bitmap-on-light-grey (png-pixels octets))))
        (:icon (picture :icon :image-list (pixels-image-list (icon-pixels octets))))
        ((nil) (image-error "this is no picture."))))))
