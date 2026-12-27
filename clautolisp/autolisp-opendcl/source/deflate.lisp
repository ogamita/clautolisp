(in-package #:clautolisp.autolisp-opendcl)

;;;; deflate.lisp -- a buffer of octets, and the compression of the .odcl files
;;;; and of nothing else: one block with the fixed codes, which is simple and takes
;;;; little more room than what OpenDCL writes.

(defun make-octet-buffer (&optional (size 1024))
  (make-array size :element-type 'octet :adjustable t :fill-pointer 0))

(defun put-octet (buffer octet)
  (vector-push-extend octet buffer (max 1024 (length buffer))))

(defun put-octets (buffer octets)
  (let* ((start (fill-pointer buffer))
         (end (+ start (length octets))))
    (when (> end (array-dimension buffer 0))
      (setf buffer (adjust-array buffer (max end (* 2 start)))))
    (setf (fill-pointer buffer) end)
    (replace buffer octets :start1 start)))

(defun put-number (buffer size value)
  "VALUE in SIZE octets, the lowest first; a negative one in two's complement."
  (dotimes (i size buffer)
    (put-octet buffer (ldb (byte 8 (* 8 i)) value))))

(defun buffer-octets (buffer)
  (coerce buffer 'octets))

(defun reversed-bits (value count)
  (loop with result = 0
        repeat count
        do (setf result (logior (ash result 1) (logand value 1))
                 value (ash value -1))
        finally (return result)))

(defun base-index (value bases)
  "The index in BASES of the largest one that is not over VALUE."
  (1- (or (position-if (lambda (base) (> base value)) bases) (length bases))))

(defun zlib-compress (octets)
  "A zlib stream of OCTETS."
  (declare (type octets octets))
  (let ((out (make-octet-buffer (+ 64 (floor (length octets) 2))))
        (bits 0) (count 0)
        (seen (make-hash-table))        ; where three octets were last
        (end (length octets)))
    (declare (type (unsigned-byte 60) bits) (type fixnum count end))
    (labels ((put (value size)
               (setf bits (logior bits (ash value count)))
               (incf count size)
               (loop while (>= count 8)
                     do (put-octet out (logand bits #xFF))
                        (setf bits (ash bits -8))
                        (decf count 8)))
             (put-symbol (symbol)
               (multiple-value-bind (code size)
                   (cond ((< symbol 144) (values (+ #x30 symbol) 8))
                         ((< symbol 256) (values (+ #x190 (- symbol 144)) 9))
                         ((< symbol 280) (values (- symbol 256) 7))
                         (t (values (+ #xC0 (- symbol 280)) 8)))
                 (put (reversed-bits code size) size)))
             (key (i)
               (logior (aref octets i) (ash (aref octets (+ i 1)) 8)
                       (ash (aref octets (+ i 2)) 16)))
             (common (from i)
               (loop for length from 0 below (min 258 (- end i))
                     while (= (aref octets (+ from length)) (aref octets (+ i length)))
                     finally (return length))))
      (put-octets out #(#x78 #x9C))
      (put 1 1)                         ; the last block
      (put 1 2)                         ; with the fixed codes
      (loop with i of-type fixnum = 0
            while (< i end)
            do (let* ((key (and (<= (+ i 3) end) (key i)))
                      (from (and key (gethash key seen)))
                      (length (if (and from (<= (- i from) 32768)) (common from i) 0)))
                 (declare (type fixnum length))
                 (when key (setf (gethash key seen) i))
                 (cond ((>= length 3)
                        (let ((l (base-index length *length-bases*))
                              (d (base-index (- i from) *distance-bases*)))
                          (put-symbol (+ 257 l))
                          (put (- length (aref *length-bases* l))
                               (aref *length-extra-bits* l))
                          (put (reversed-bits d 5) 5)
                          (put (- (- i from) (aref *distance-bases* d))
                               (aref *distance-extra-bits* d)))
                        (loop for j from (1+ i) below (min (+ i length) (- end 2))
                              do (setf (gethash (key j) seen) j))
                        (incf i length))
                       (t (put-symbol (aref octets i))
                          (incf i)))))
      (put-symbol 256)
      (when (plusp count) (put 0 (- 8 count)))
      (let ((checksum (adler32 octets)))
        (loop for shift in '(24 16 8 0)
              do (put-octet out (ldb (byte 8 shift) checksum)))))
    (buffer-octets out)))
