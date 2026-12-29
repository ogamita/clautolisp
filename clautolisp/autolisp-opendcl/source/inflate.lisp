(in-package #:clautolisp.autolisp-opendcl)

;;;; inflate.lisp -- the decompression an .odcl file needs: a zlib stream
;;;; (RFC 1950) of deflate blocks (RFC 1951).  A project is at most a few
;;;; hundred kilobytes, so this decodes the Huffman codes bit by bit: small
;;;; and plain rather than fast.  Written here so that reading a project adds
;;;; no library to clautolisp's builds.

(deftype octet () '(unsigned-byte 8))
(deftype octets () '(simple-array (unsigned-byte 8) (*)))

(define-condition opendcl-project-error (error)
  ((code :initarg :code :reader opendcl-project-error-code
         :documentation "A keyword: :not-a-project, :truncated, :corrupt,
:unsupported-format or :unsupported-version.")
   (message :initarg :message :reader opendcl-project-error-message)
   (position :initarg :position :initform nil
             :reader opendcl-project-error-position
             :documentation "The octet where the reader stopped, in the file
for the envelope, in the unpacked project after that; or NIL."))
  (:documentation "An .odcl file that cannot be read.")
  (:report (lambda (condition stream)
             (format stream "~A~@[ (at octet ~D)~]"
                     (opendcl-project-error-message condition)
                     (opendcl-project-error-position condition)))))

(defun project-error (code position control &rest arguments)
  (error 'opendcl-project-error
         :code code :position position
         :message (apply #'format nil control arguments)))

(defun adler32 (octets &key (start 0) (end (length octets)) (initial 1))
  "The Adler-32 checksum (RFC 1950) of OCTETS from START to END."
  (declare (type octets octets) (type fixnum start end))
  (let ((a (ldb (byte 16 0) initial))
        (b (ldb (byte 16 16) initial)))
    (declare (type (unsigned-byte 32) a b))
    (loop for i of-type fixnum from start below end
          do (setf a (mod (+ a (aref octets i)) 65521)
                   b (mod (+ b a) 65521)))
    (logior (ash b 16) a)))

;;; A Huffman code: how many codes there are of each length, and the symbols
;;; in the order of their codes.

(defstruct (huffman (:constructor %make-huffman (counts symbols)))
  counts symbols)

(defun make-huffman (lengths)
  "The canonical Huffman code whose symbol I has a code of (elt LENGTHS I)
bits, 0 for none; NIL when no code can have such lengths."
  (let ((counts (make-array 16 :initial-element 0))
        (offsets (make-array 16 :initial-element 0))
        (symbols (make-array (length lengths) :initial-element 0))
        (left 1))
    (loop for length across lengths do (incf (aref counts length)))
    (setf (aref counts 0) 0)
    (loop for length from 1 to 15
          do (setf left (- (* 2 left) (aref counts length)))
             (when (minusp left)
               (return-from make-huffman nil)))
    (loop for length from 1 below 15
          do (setf (aref offsets (1+ length))
                   (+ (aref offsets length) (aref counts length))))
    (loop for symbol from 0
          for length across lengths
          unless (zerop length)
            do (setf (aref symbols (aref offsets length)) symbol)
               (incf (aref offsets length)))
    (%make-huffman counts symbols)))

(defparameter *fixed-literal-code*
  (let ((lengths (make-array 288)))
    (fill lengths 8 :end 144)
    (fill lengths 9 :start 144 :end 256)
    (fill lengths 7 :start 256 :end 280)
    (fill lengths 8 :start 280)
    (make-huffman lengths)))

(defparameter *fixed-distance-code*
  (make-huffman (make-array 30 :initial-element 5)))

(defparameter *length-bases*
  #(3 4 5 6 7 8 9 10 11 13 15 17 19 23 27 31 35 43 51 59 67 83 99 115 131
    163 195 227 258))
(defparameter *length-extra-bits*
  #(0 0 0 0 0 0 0 0 1 1 1 1 2 2 2 2 3 3 3 3 4 4 4 4 5 5 5 5 0))
(defparameter *distance-bases*
  #(1 2 3 4 5 7 9 13 17 25 33 49 65 97 129 193 257 385 513 769 1025 1537 2049
    3073 4097 6145 8193 12289 16385 24577))
(defparameter *distance-extra-bits*
  #(0 0 0 0 1 1 2 2 3 3 4 4 5 5 6 6 7 7 8 8 9 9 10 10 11 11 12 12 13 13))
(defparameter *code-length-order*
  #(16 17 18 0 8 7 9 6 10 5 11 4 12 3 13 2 14 1 15))

(defun zlib-uncompress (octets start size &optional up-to)
  "The SIZE octets, or with UP-TO at most as many, of the zlib stream that
starts at START in OCTETS.
Signals an OPENDCL-PROJECT-ERROR when the stream is cut or damaged, or does
not hold SIZE octets exactly: nothing beyond SIZE is ever produced."
  (declare (type octets octets) (type fixnum start))
  (let ((position start)
        (bit-buffer 0)
        (bit-count 0)
        (output (make-array (min size 65536) :element-type 'octet))
        (fill 0))
    (declare (type fixnum position bit-count fill)
             (type (unsigned-byte 32) bit-buffer)
             (type octets output))
    (labels ((corrupt (control &rest arguments)
               (project-error :corrupt position "Damaged .odcl file: ~?"
                              control arguments))
             (next-octet ()
               (when (>= position (length octets))
                 (project-error :truncated position
                                "The .odcl file is cut short."))
               (prog1 (aref octets position) (incf position)))
             (bits (count)
               (loop while (< bit-count count)
                     do (setf bit-buffer (logior bit-buffer
                                                 (ash (next-octet) bit-count)))
                        (incf bit-count 8))
               (prog1 (ldb (byte count 0) bit-buffer)
                 (setf bit-buffer (ash bit-buffer (- count)))
                 (decf bit-count count)))
             (emit (octet)
               (when (>= fill size)
                 (corrupt "it holds more than the ~D octets it announces."
                          size))
               (when (>= fill (length output))
                 (let ((larger (make-array (min size (* 2 (length output)))
                                           :element-type 'octet)))
                   (replace larger output)
                   (setf output larger)))
               (setf (aref output fill) octet)
               (incf fill))
             (decode (huffman)
               (let ((code 0) (first 0) (index 0)
                     (counts (huffman-counts huffman)))
                 (loop for length from 1 to 15
                       for count = (aref counts length)
                       do (setf code (logior code (bits 1)))
                          (when (< (- code count) first)
                            (return-from decode
                              (aref (huffman-symbols huffman)
                                    (+ index (- code first)))))
                          (incf index count)
                          (setf first (* 2 (+ first count))
                                code (* 2 code)))
                 (corrupt "a code that stands for nothing.")))
             (stored-block ()
               (setf bit-buffer 0 bit-count 0)
               (let ((length (logior (next-octet) (ash (next-octet) 8)))
                     (check (logior (next-octet) (ash (next-octet) 8))))
                 (unless (= length (logxor check #xFFFF))
                   (corrupt "a block whose length is wrong."))
                 (loop repeat length do (emit (next-octet)))))
             (compressed-block (literals distances)
               (loop
                 (let ((symbol (decode literals)))
                   (cond
                     ((< symbol 256) (emit symbol))
                     ((= symbol 256) (return))
                     ((> symbol 285) (corrupt "a length that does not exist."))
                     (t
                      (let* ((i (- symbol 257))
                             (length (+ (aref *length-bases* i)
                                        (bits (aref *length-extra-bits* i))))
                             (j (decode distances))
                             (distance (if (< j 30)
                                           (+ (aref *distance-bases* j)
                                              (bits (aref *distance-extra-bits*
                                                          j)))
                                           (corrupt "a distance that does not ~
                                                     exist."))))
                        (when (> distance fill)
                          (corrupt "a copy from before its beginning."))
                        (loop repeat length
                              do (emit (aref output (- fill distance))))))))))
             (dynamic-codes ()
               (let* ((literal-count (+ 257 (bits 5)))
                      (distance-count (+ 1 (bits 5)))
                      (length-count (+ 4 (bits 4)))
                      (total (+ literal-count distance-count))
                      (lengths (make-array 19 :initial-element 0))
                      (all (make-array total :initial-element 0))
                      (index 0))
                 (loop for i below length-count
                       do (setf (aref lengths (aref *code-length-order* i))
                                (bits 3)))
                 (let ((length-code (code lengths)))
                   (flet ((again (value count)
                            (when (> (+ index count) total)
                              (corrupt "too many code lengths."))
                            (fill all value :start index :end (+ index count))
                            (incf index count)))
                     (loop while (< index total)
                           for symbol = (decode length-code)
                           do (case symbol
                                (16 (when (zerop index)
                                      (corrupt "a repeated length without a ~
                                                first one."))
                                 (again (aref all (1- index)) (+ 3 (bits 2))))
                                (17 (again 0 (+ 3 (bits 3))))
                                (18 (again 0 (+ 11 (bits 7))))
                                (t (again symbol 1))))))
                 (values (code (subseq all 0 literal-count))
                         (code (subseq all literal-count)))))
             (code (lengths)
               (or (make-huffman lengths)
                   (corrupt "code lengths that no code can have."))))
      (let ((method (next-octet))
            (flags (next-octet)))
        (unless (and (= (ldb (byte 4 0) method) 8)
                     (zerop (mod (+ (* 256 method) flags) 31))
                     (not (logbitp 5 flags)))
          (corrupt "its contents are not a zlib stream.")))
      (loop for last = (bits 1)
            do (ecase (bits 2)
                 (0 (stored-block))
                 (1 (compressed-block *fixed-literal-code*
                                      *fixed-distance-code*))
                 (2 (multiple-value-bind (literals distances) (dynamic-codes)
                      (compressed-block literals distances)))
                 (3 (corrupt "a block of an unknown kind.")))
            until (= last 1))
      (unless (or up-to (= fill size))
        (corrupt "it holds ~D octets and announces ~D." fill size))
      (let ((checksum 0))
        (loop repeat 4
              do (setf checksum (logior (ash checksum 8) (next-octet))))
        (let ((result (if (= fill (length output))
                          output
                          (subseq output 0 fill))))
          (unless (= checksum (adler32 result))
            (corrupt "its checksum is wrong."))
          result)))))
