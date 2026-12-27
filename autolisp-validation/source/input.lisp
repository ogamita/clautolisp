(in-package #:clautolisp.alv)

(defun source-bom (bytes)
  (cond ((eql 0 (search #(239 187 191) bytes :end2 (min 3 (length bytes)))) (values :utf-8 3))
        ((eql 0 (search #(255 254) bytes :end2 (min 2 (length bytes)))) (values :utf-16le 2))
        ((eql 0 (search #(254 255) bytes :end2 (min 2 (length bytes)))) (values :utf-16be 2))
        (t (values nil 0))))

(defun canonical-encoding (name)
  (case name
    ((:utf8 :utf-8) :utf-8)
    ((:utf16le :utf-16le) :utf-16le)
    ((:utf16be :utf-16be) :utf-16be)
    ((:windows-1252 :cp-1252) :cp1252)
    (otherwise name)))

(defun decode-source (bytes encoding start path)
  (let ((body (subseq bytes start)))
    (flet ((invalid (offset)
             (error 'clautolisp.autolisp-reader:source-decoding-error
                    :pathname path :encoding encoding :offset (and offset (+ start offset)))))
      (when (eq encoding :utf-8)
        (let ((end (clautolisp.autolisp-reader.internal:utf-8-valid-prefix-length body)))
          (when (< end (length body)) (invalid end))))
      (when (and (member encoding '(:utf-16le :utf-16be)) (oddp (length body)))
        (invalid (1- (length body))))
      (handler-case
          (multiple-value-bind (text count)
              (clautolisp.autolisp-reader.internal:decode-octets-with-replacement
               body encoding (code-char #xfffd))
            (when (and count (plusp count)) (invalid nil))
            text)
        (babel-encodings:character-decoding-error (condition)
          (invalid (babel-encodings:character-coding-error-position condition)))))))

(defun character-width (character encoding)
  (let ((code (char-code character)))
    (case encoding
      (:utf-8 (cond ((< code 128) 1) ((< code 2048) 2) ((< code 65536) 3) (t 4)))
      ((:utf-16le :utf-16be) (if (< code 65536) 2 4))
      (otherwise
       (if (clautolisp.autolisp-reader.internal::single-octet-tables encoding)
           1
           (length (babel:string-to-octets (string character) :encoding encoding)))))))

(defun byte-map (text encoding start)
  ;; Lines index the original text so CRLF still consumes two code units.
  (let ((lines (list 0)) (offsets (make-array (1+ (length text)) :element-type 'fixnum))
        (offset start))
    (loop for ch across text for i from 0
          do (setf (aref offsets i) offset)
             (incf offset (character-width ch encoding))
             (when (or (char= ch #\Newline)
                       (and (char= ch #\Return)
                            (or (= (1+ i) (length text))
                                (char/= (char text (1+ i)) #\Newline))))
               (push (1+ i) lines)))
    (setf (aref offsets (length text)) offset)
    (let ((starts (coerce (nreverse lines) 'vector)))
      (lambda (line column)
        (when (<= 1 line (length starts))
          (let ((i (+ (aref starts (1- line)) (1- column))))
            (when (< i (length offsets)) (aref offsets i))))))))

(defun attach-byte-spans (analysis)
  (dolist (finding (analysis-diagnostics analysis))
    (let* ((span (finding-span finding))
           (map (and span (gethash (clautolisp.autolisp-reader:source-span-source-name span)
                                   (analysis-byte-maps analysis)))))
      (when map
        (setf (finding-byte-start finding)
              (funcall map (clautolisp.autolisp-reader:source-span-start-line span)
                           (clautolisp.autolisp-reader:source-span-start-column span))
              (finding-byte-end finding)
              (funcall map (clautolisp.autolisp-reader:source-span-end-line span)
                           (clautolisp.autolisp-reader:source-span-end-column span))))))
  (clrhash (analysis-byte-maps analysis))
  analysis)
