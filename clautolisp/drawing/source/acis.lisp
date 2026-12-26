;;;; acis.lisp -- the ACIS data of solids and regions: as lines of text, as the groups 1 and 3 have it, and as bytes, as
;;;; the section ACDSDATA of a DXF file of AC1027 (2013) or later has it.
;;;;
;;;; Measured in files written by AutoCAD 2022, BricsCAD V25.2 and V27 (probes/sunset/probe-regions-file.lsp).
;;;;
;;;; An entity of ours keeps the lines, not enciphered. The bytes say of each number whether it is an integer; the lines do
;;;; not. So the lines of a body whose records are not all in *ACIS-RECORDS* can only go to such a file as the bytes that
;;;; they came from, which the drawing keeps.

(in-package #:clautolisp.drawing)

(defparameter *acis-entities*
  '("3DSOLID" "REGION" "BODY" "SURFACE" "PLANESURFACE" "EXTRUDEDSURFACE" "LOFTEDSURFACE" "REVOLVEDSURFACE" "SWEPTSURFACE"
    "NURBSURFACE")
  "The entities that have ACIS data.")

(defun acis-entity-p (data) (and (member (cdr (assoc 0 data)) *acis-entities* :test #'equalp) t))

;;; --- the cipher ---------------------------------------------------------------------------------------------------

(defun acis-turned-line (line)
  "LINE enciphered, or deciphered: it is its own inverse."
  (map 'string (lambda (char) (if (< 32 (char-code char) 127) (code-char (- 159 (char-code char))) char)) line))

(defun acis-plain-p (lines)
  "Whether LINES are not enciphered: the first one is of numbers."
  (every (lambda (char) (or (digit-char-p char) (char= char #\Space))) (or (first lines) "")))

(defun acis-plain-lines (lines) (if (acis-plain-p lines) lines (mapcar #'acis-turned-line lines)))

(defun acis-lines (data)
  "The lines of the groups 1 and 3 of DATA, a 3 going on with the line before."
  (let ((lines '()))
    (loop for pair in data
          when (and (consp pair) (stringp (cdr pair)))
            do (case (car pair)
                 (1 (push (cdr pair) lines))
                 (3 (if lines (setf (first lines) (concatenate 'string (first lines) (cdr pair))) (push (cdr pair) lines)))))
    (nreverse lines)))

(defun acis-groups (lines)
  "The groups 1, and 3 for what is after 255 characters, of LINES."
  (loop for line in lines
        append (loop for start from 0 below (max 1 (length line)) by 255
                     collect (cons (if (zerop start) 1 3) (subseq line start (min (length line) (+ start 255)))))))

(defun with-acis-lines (data lines)
  "DATA with LINES in the place of its groups 1 and 3, or after its group 70 or its class."
  (let* ((lines (acis-groups lines))
         (body (member-if (lambda (pair) (equal pair '(100 . "AcDbModelerGeometry"))) data))
         (at (or (find-if (lambda (pair) (member (car pair) '(1 3))) body)
                 (if (eql 70 (car (second body))) (third body) (second body))))
         (place (if at (member at body :test #'eq) nil)))
    (append (ldiff data place) lines
            (remove-if (lambda (pair) (and (consp pair) (member (car pair) '(1 3)))) place))))

;; Portable IEEE-754 double <-> 64-bit integer (no external deps;
;; exact for finite normal/zero values, which is all DXF carries).

(defun double->bits (x)
  (let ((x (coerce x 'double-float)))
    (if (zerop x)
        (if (minusp (float-sign x)) #x8000000000000000 0)
        (multiple-value-bind (m e s) (integer-decode-float (abs x))
          (declare (ignore s))
          (let ((sign (if (minusp x) 1 0))
                (biased (+ e 1075)))
            (cond
              ((>= biased 2047) (logior (ash sign 63) (ash 2047 52)))
              ((<= biased 0)
               (logior (ash sign 63) (ldb (byte 52 0) (ash m (1- biased)))))
              (t (logior (ash sign 63) (ash biased 52) (ldb (byte 52 0) m)))))))))

(defun bits->double (bits)
  (let ((sign (if (logbitp 63 bits) -1d0 1d0))
        (exp (ldb (byte 11 52) bits))
        (frac (ldb (byte 52 0) bits)))
    (cond
      ((= exp 2047) (if (zerop frac) (* sign most-positive-double-float) 0d0))
      ((zerop exp) (* sign (scale-float (coerce frac 'double-float) -1074)))
      (t (* sign (scale-float (coerce (logior frac (ash 1 52)) 'double-float)
                              (- exp 1075)))))))


;;; --- numbers ------------------------------------------------------------------------------------------------------

(defun acis-number-text (value digits &optional (exponent-digits 2))
  "VALUE as %.{DIGITS}g of C writes it."
  (let ((value (coerce value 'double-float)))
    (if (zerop value)
        (if (minusp (float-sign value)) "-0" "0")
        (let* ((exact (abs (rational value)))
               (exponent (let ((guess (floor (log (abs value) 10d0))))
                           (loop while (<= (expt 10 (1+ guess)) exact) do (incf guess))
                           (loop while (< exact (expt 10 guess)) do (decf guess))
                           guess))
               (whole (round (* exact (expt 10 (- digits 1 exponent))))))
          (when (= whole (expt 10 digits)) (setf whole (/ whole 10)) (incf exponent))
          (let ((text (format nil "~D" whole)) (sign (if (minusp value) "-" "")))
            (flet ((tidy (text) (if (find #\. text) (string-right-trim "." (string-right-trim "0" text)) text)))
              (if (< -5 exponent digits)
                  (concatenate 'string sign
                               (tidy (if (minusp exponent)
                                         (format nil "0.~A~A" (make-string (- -1 exponent) :initial-element #\0) text)
                                         (format nil "~A.~A" (subseq text 0 (1+ exponent)) (subseq text (1+ exponent))))))
                  (format nil "~A~Ae~A~V,'0D" sign (tidy (format nil "~A.~A" (subseq text 0 1) (subseq text 1)))
                          (if (minusp exponent) "-" "+") exponent-digits (abs exponent)))))))))

(defun acis-text-number (text)
  "The number that TEXT, with a point and an exponent or without, is, as a double; NIL for anything else."
  (let* ((at (position-if (lambda (char) (char-equal char #\e)) text)) (body (subseq text 0 at))
         (negative (and (plusp (length body)) (char= #\- (char body 0))))
         (digits (string-left-trim "+-" body)) (point (position #\. digits))
         (exponent (if at (ignore-errors (parse-integer text :start (1+ at))) 0)))
    (when (and exponent (plusp (length digits)) (every (lambda (char) (or (digit-char-p char) (char= char #\.))) digits)
               (<= (count #\. digits) 1) (some #'digit-char-p digits))
      (let* ((whole (parse-integer (remove #\. digits)))
             (value (* whole (expt 10 (- exponent (if point (- (length digits) point 1) 0))))))
        (cond ((zerop value) (if negative -0.0d0 0.0d0))
              ;; COERCE may round twice below the normal numbers
              ((< value (rational least-positive-normalized-double-float)) 0.0d0)
              (t (coerce (if negative (- value) value) 'double-float)))))))

;;; --- the records --------------------------------------------------------------------------------------------------

(defparameter *acis-records*
  '(("asmheader" :string)
    ("body" :ref :ref :ref) ("lump" :ref :ref :ref) ("shell" :ref :ref :ref :ref :ref)
    ("face" :ref :ref :ref :ref :ref :word :word :word) ("loop" :ref :ref :ref)
    ("plane-surface" :point :vector :vector :word :range :range :range :range)
    ("coedge" :ref :ref :ref :ref :word :ref :new-integer :ref)
    ("edge" :ref :double :ref :double :ref :ref :word :string)
    ("vertex" :ref :new-integer :ref)
    ("straight-curve" :point :vector :range :range)
    ("ellipse-curve" :point :vector :vector :double :range :range)
    ("point" :point))
  "What is in a record after its first fields, a reference, an integer and, but for the first one, a reference. A :NEW-INTEGER
is not in the lines of version 7, nor that of a coedge in those of 215; a :RANGE is I, or F and a number.")

(defparameter *acis-words*
  '(("forward" . nil) ("reversed" . t) ("forward_v" . nil) ("reverse_v" . t) ("double" . t) ("single" . nil) ("out" . nil)
    ("in" . t) ("I" . nil) ("F" . t))
  "The words that the bytes have as true or false.")

(defun %acis-version (lines) (or (ignore-errors (parse-integer (first lines) :junk-allowed t)) 0))

(defun %acis-split-string (line start)
  "(values STRING END) of the string @N... at START of LINE."
  (multiple-value-bind (length end) (parse-integer line :start (1+ start) :junk-allowed t)
    (let ((from (min (length line) (1+ end))) (to (min (length line) (+ 1 end (or length 0)))))
      (values (subseq line from (max from to)) (max from to)))))

(defun acis-tokens (text)
  "The fields of TEXT: strings are (:STRING text), the others strings."
  (let ((at 0) (tokens '()))
    (loop
      (setf at (position #\Space text :start (min at (length text)) :test-not #'char=))
      (unless at (return (nreverse tokens)))
      (if (and (char= #\@ (char text at)) (< (1+ at) (length text)) (digit-char-p (char text (1+ at))))
          (multiple-value-bind (string end) (%acis-split-string text at) (push (list :string string) tokens) (setf at end))
          (let ((end (or (position #\Space text :start at) (length text)))) (push (subseq text at end) tokens) (setf at end))))))

(defun %acis-reference (token)
  (and (stringp token) (plusp (length token)) (char= #\$ (char token 0)) (parse-integer token :start 1 :junk-allowed t)))

(defun %typed-record (tokens version)
  "The record of TOKENS, the name first, as (NAME (TYPE . VALUE) ...), or NIL when it is not known."
  (let* ((name (first tokens)) (layout (rest (assoc name *acis-records* :test #'equal))) (rest (rest tokens)) (fields '()))
    (labels ((next () (if rest (pop rest) (return-from %typed-record nil)))
             (ref () (cons :ref (or (%acis-reference (next)) (return-from %typed-record nil))))
             (int () (let ((token (next))) (cons :integer (or (and (stringp token) (parse-integer token :junk-allowed t))
                                                              (return-from %typed-record nil)))))
             (double () (let ((token (next))) (cons :double (or (and (stringp token) (acis-text-number token))
                                                                (return-from %typed-record nil)))))
             (triple () (list (cdr (double)) (cdr (double)) (cdr (double)))))
      (unless layout (return-from %typed-record nil))
      (push (ref) fields) (push (int) fields)
      (unless (equal name "asmheader") (push (ref) fields))
      (dolist (type layout (cons name (nreverse fields)))
        (ecase type
          (:ref (push (ref) fields))
          (:double (push (double) fields))
          ;; what a file has there when the lines do not say it
          (:new-integer (push (cond ((equal name "vertex") (if (< version 21500) (cons :integer 2) (int)))
                                     ((< version 22300) (cons :integer 0))
                                     (t (int)))
                               fields))
          (:string (let ((token (next))) (push (cons :string (if (consp token) (second token) "")) fields)))
          (:word (push (cons :word (next)) fields))
          (:point (push (cons :point (triple)) fields))
          (:vector (push (cons :vector (triple)) fields))
          (:range (let ((word (next)))
                    (push (cons :word word) fields)
                    (when (equal word "F") (push (double) fields)))))))))

(defun %without-attributes (records)
  "The token lists RECORDS without the attributes of a program, and with the numbers of those that stay."
  (if (notany (lambda (record) (search "-attrib" (first record))) records)
      records
      (let* ((next -1) (numbers (mapcar (lambda (record) (if (search "-attrib" (first record)) -1 (incf next))) records)))
        (loop for record in records
              unless (search "-attrib" (first record))
                collect (mapcar (lambda (token)
                                  (let ((to (%acis-reference token)))
                                    (if (and to (<= 0 to)) (format nil "$~D" (or (nth to numbers) -1)) token)))
                                record)))))

(defun acis-body-records (lines)
  "The records of LINES as lists of their fields, the name first."
  (let ((records '()) (record '()))
    (dolist (line (nthcdr 3 lines) (nreverse records))
      (when (eql 0 (search "End-of-" line)) (return (nreverse records)))
      (dolist (token (acis-tokens line))
        (if (equal token "#")
            (progn (when record (push (nreverse record) records)) (setf record '()))
            (push token record))))))

(defun acis-typed-records (lines)
  "The typed records of LINES as a file has them, with a header; NIL when one is not known."
  (let* ((lines (acis-plain-lines lines)) (version (%acis-version lines)) (records (%without-attributes (acis-body-records lines)))
         (typed (mapcar (lambda (record) (%typed-record record version)) records)))
    (cond ((or (null typed) (member nil typed)) nil)
          ((equal "asmheader" (first (first typed))) typed)
          (t (cons '("asmheader" (:ref . -1) (:integer . -1) (:string . "208.0.4.7009"))
                   (loop for (name . fields) in typed
                         collect (cons name (loop for (type . value) in fields
                                                  collect (cons type (if (and (eq type :ref) (<= 0 value)) (1+ value) value))))))))))

;;; --- bytes --------------------------------------------------------------------------------------------------------

(defparameter +acis-bytes-mark+ "ASM BinaryFile4")

(defun %header-of-lines (lines)
  "The strings and the three numbers of the second and third line of LINES."
  (let ((strings '()) (at 0) (line (or (second lines) "")))
    ;; each is its length and its text, with an @ before in the lines of BricsCAD
    (loop repeat 3
          do (let ((start (position-if (lambda (char) (or (digit-char-p char) (char= char #\@))) line :start (min at (length line)))))
               (if start
                   (multiple-value-bind (string end)
                       (%acis-split-string line (if (char= #\@ (char line start)) start (1- start)))
                     (push string strings) (setf at end))
                   (push "" strings))))
    (values (nreverse strings)
            (let ((numbers (mapcar #'acis-text-number (remove-if #'consp (acis-tokens (or (third lines) ""))))))
              (loop for number in (append numbers (nthcdr (length numbers) '(1.0d0 1d-6 1d-10))) repeat 3
                    collect (or number 1.0d0))))))

(defun acis-bytes (lines)
  "LINES as the bytes of a file, a vector, or NIL when a record is not known."
  (let ((records (acis-typed-records lines)) (bytes (make-array 1024 :element-type '(unsigned-byte 8) :adjustable t :fill-pointer 0)))
    (when records
      (labels ((put (byte) (vector-push-extend byte bytes))
               (uint (value count) (dotimes (i count) (put (ldb (byte 8 (* 8 i)) value))))
               (int (value) (put 4) (uint value 4))
               (double (value) (uint (double->bits value) 8))
               (text (tag string)
                 (let ((string (subseq string 0 (min 255 (length string)))))
                   (put tag) (put (length string)) (loop for char across string do (put (logand 255 (char-code char)))))))
        (loop for char across +acis-bytes-mark+ do (put (char-code char)))
        (uint 22300 4) (uint 0 4) (uint 2 4) (uint 4 4)
        (multiple-value-bind (strings numbers) (%header-of-lines (acis-plain-lines lines))
          (dolist (string strings) (text 7 string))
          (dolist (number numbers) (put 6) (double number)))
        (loop for (name . fields) in records
              do (let ((dash (position #\- name)))
                   (when dash (text #x0e (subseq name 0 dash)))
                   (text #x0d (if dash (subseq name (1+ dash)) name)))
                 (loop for (type . value) in fields
                       do (ecase type
                            (:ref (put #x0c) (uint value 4))
                            (:integer (int value))
                            (:double (put 6) (double value))
                            (:string (text 7 value))
                            (:word (put (if (cdr (assoc value *acis-words* :test #'equal)) #x0a #x0b)))
                            ((:point :vector) (put (if (eq type :point) #x13 #x14)) (mapc #'double value))))
                 (put #x11))
        (text #x0e "End") (text #x0e "of") (text #x0e "ASM") (text #x0d "data"))
      bytes)))

(defun %words-of-booleans (name values)
  "The words of the booleans VALUES of a record NAME, in their order."
  (let ((pairs (cond ((equal name "face") '(("forward" "reversed") ("single" "double") ("out" "in")))
                     ((search "plane-surface" name) '(("forward_v" "reverse_v")))
                     ((search "surface" name) '(("forward_v" "reverse_v")))
                     ((member name '("coedge" "edge") :test #'equal) '(("forward" "reversed"))))))
    (loop for value in values for pair = (or (pop pairs) '("I" "F")) collect (if value (second pair) (first pair)))))

(defun acis-lines-of-bytes (bytes)
  "The lines, as AutoCAD writes them, of the BYTES of a file, or NIL when they are none."
  (let ((at (length +acis-bytes-mark+)) (records '()) (fields '()) (name '()) (header '()))
    (labels ((next () (if (< at (length bytes)) (prog1 (aref bytes at) (incf at)) (return-from acis-lines-of-bytes nil)))
             (uint (count) (loop for i below count sum (ash (next) (* 8 i))))
             (int () (let ((value (uint 4))) (if (logbitp 31 value) (- value (ash 1 32)) value)))
             (double () (acis-number-text (bits->double (uint 8)) 19))
             (text (length) (let ((string (make-string length))) (dotimes (i length string) (setf (char string i) (code-char (next)))))))
      (unless (and (< at (length bytes)) (every (lambda (char byte) (= (char-code char) byte)) +acis-bytes-mark+ bytes))
        (return-from acis-lines-of-bytes nil))
      (let ((version (uint 4)))
        (uint 12)
        (setf header (loop repeat 3 do (next) collect (text (next))))
        (let ((numbers (loop repeat 3 do (next) collect (double))))
          (loop while (< at (length bytes))
                do (let ((tag (next)))
                     (case tag
                       ((#x0e #x0d) (let ((word (text (next))))
                                      (if name (push word name) (setf name (list word)))
                                      (when (= tag #x0d)
                                        (let ((whole (format nil "~{~A~^-~}" (reverse name))))
                                          (when (eql 0 (search "End-of-" whole)) (return))
                                          (setf fields (list whole) name '())))))
                       (#x11 (let* ((all (nreverse fields)) (type (first all))
                                    (words (%words-of-booleans type (loop for field in all
                                                                          when (consp field) collect (cdr field)))))
                               (push (format nil "~{~A ~}#" (mapcar (lambda (field) (if (consp field) (pop words) field)) all))
                                     records)
                               (setf fields '())))
                       (4 (push (format nil "~D" (int)) fields))
                       (6 (push (double) fields))
                       (7 (let ((string (text (next)))) (push (format nil "@~D ~A" (length string) string) fields)))
                       (8 (let ((string (text (uint 2)))) (push (format nil "@~D ~A" (length string) string) fields)))
                       (9 (let ((string (text (uint 4)))) (push (format nil "@~D ~A" (length string) string) fields)))
                       (#x0a (push '(:boolean . t) fields))
                       (#x0b (push '(:boolean) fields))
                       (#x0c (push (format nil "$~D" (int)) fields))
                       (#x0f (push "{" fields))
                       (#x10 (push "}" fields))
                       ((#x13 #x14) (push (format nil "~A ~A ~A" (double) (double) (double)) fields))
                       (#x15 (push (format nil "~D" (int)) fields))
                       (#x16 (push (format nil "~A ~A" (double) (double)) fields))
                       (t (return-from acis-lines-of-bytes nil)))))
          (append (list (format nil "~D ~D 2 4          " version (length records))
                        (format nil "~{~D ~A ~}" (loop for string in header collect (length string) collect string))
                        (format nil "~{~A ~}" numbers))
                  (nreverse records)))))))

;;; --- the lines in an older file -----------------------------------------------------------------------------------

(defun acis-lines-for-2010 (lines)
  "LINES as version 215 has them, without what is new in 223; LINES themselves when a record is not known."
  (let ((records (and (<= 22300 (%acis-version (acis-plain-lines lines))) (acis-typed-records lines))))
    (if (null records)
        lines
        (append (list (format nil "21500 ~D 2 4          " (length records)) (second (acis-plain-lines lines))
                      (third (acis-plain-lines lines)))
                (loop for (name . fields) in records
                      for layout = (rest (assoc name *acis-records* :test #'equal))
                      for skipped = (let ((at (position :new-integer layout))) (and at (equal name "coedge") (+ 3 at)))
                      collect (format nil "~A ~{~A ~}#" name
                                      (loop for (type . value) in fields for at from 0
                                            unless (eql at skipped)
                                              append (ecase type
                                                       (:ref (list (format nil "$~D" value)))
                                                       (:integer (list value))
                                                       (:double (list (acis-number-text value 19)))
                                                       (:string (list (format nil "@~D ~A" (length value) value)))
                                                       (:word (list value))
                                                       ((:point :vector)
                                                        (mapcar (lambda (number) (acis-number-text number 19)) value))))))))))

;;; --- the section ACDSDATA -----------------------------------------------------------------------------------------

(defparameter *acds-schemas*
  '((0 . "ACDSSCHEMA") (90 . 0) (1 . "AcDb3DSolid_ASM_Data") (2 . "AcDbDs::ID") (280 . 10) (91 . 8) (2 . "ASM_Data") (280 . 15)
    (91 . 0) (101 . "ACDSRECORD") (95 . 0) (90 . 1) (2 . "AcDbDs::TreatedAsObjectData") (280 . 1) (291 . 1)
    (101 . "ACDSRECORD") (95 . 0) (90 . 2) (2 . "AcDbDs::Legacy") (280 . 1) (291 . 1)
    (101 . "ACDSRECORD") (1 . "AcDbDs::ID") (90 . 3) (2 . "AcDs:Indexable") (280 . 1) (291 . 1)
    (101 . "ACDSRECORD") (1 . "AcDbDs::ID") (90 . 4) (2 . "AcDbDs::HandleAttribute") (280 . 7) (282 . 1)
    (0 . "ACDSSCHEMA") (90 . 1) (1 . "AcDbDs::TreatedAsObjectDataSchema") (2 . "AcDbDs::TreatedAsObjectData") (280 . 1) (91 . 0)
    (0 . "ACDSSCHEMA") (90 . 2) (1 . "AcDbDs::LegacySchema") (2 . "AcDbDs::Legacy") (280 . 1) (91 . 0)
    (0 . "ACDSSCHEMA") (90 . 3) (1 . "AcDbDs::IndexedPropertySchema") (2 . "AcDs:Indexable") (280 . 1) (91 . 0)
    (0 . "ACDSSCHEMA") (90 . 4) (1 . "AcDbDs::HandleAttributeSchema") (2 . "AcDbDs::HandleAttribute") (280 . 7) (91 . 1)
    (284 . 1))
  "How the section says what its records are.")

(defvar *acis-bytes* #+sbcl (make-hash-table :test #'equal :synchronized t) #-sbcl (make-hash-table :test #'equal)
  "From the lines of a body that came with a file to its bytes: the same wherever the entity goes.")

(defun %acis-key (lines) (format nil "~{~A~%~}" lines))

(defun %acis-file-bytes (data)
  "The bytes of the ACIS data of the entity DATA for a file: those it came with, when it was not changed since."
  (let ((lines (acis-lines data)))
    (and lines (or (gethash (%acis-key lines) *acis-bytes*) (acis-bytes lines)))))

(defun %hex-of-bytes (bytes) (with-output-to-string (out) (loop for byte across bytes do (format out "~2,'0X" byte))))

(defun %bytes-of-hex (string)
  (let ((bytes (make-array (floor (length string) 2) :element-type '(unsigned-byte 8))))
    (dotimes (i (length bytes) bytes)
      (setf (aref bytes i) (or (parse-integer string :start (* 2 i) :end (* 2 (1+ i)) :radix 16 :junk-allowed t) 0)))))

(defun acds-records (bodies)
  "The groups of the section for BODIES, ((HANDLE . BYTES) ...)."
  (append (list (cons 70 2) (cons 71 8)) (copy-list *acds-schemas*)
          (loop for (handle . bytes) in bodies
                append (list* (cons 0 "ACDSRECORD") (cons 90 0) (cons 2 "AcDbDs::ID") (cons 280 10) (cons 320 handle)
                              (cons 2 "ASM_Data") (cons 280 15) (cons 94 (length bytes))
                              (loop for start from 0 below (length bytes) by 127
                                    collect (cons 310 (%hex-of-bytes
                                                       (subseq bytes start (min (length bytes) (+ start 127))))))))))

(defun acds-bodies (groups)
  "((HANDLE . BYTES) ...) of the GROUPS of the section."
  (let ((bodies '()) (handle nil) (data '()) (inside nil))
    (flet ((finish ()
             (when (and handle data) (push (cons handle (%bytes-of-hex (format nil "~{~A~}" (reverse data)))) bodies))
             (setf handle nil data '() inside nil)))
      (loop for (code . value) in groups
            do (case code
                 (0 (finish))
                 (320 (setf handle value))
                 (2 (setf inside (equal value "ASM_Data")))
                 (310 (when (and inside (stringp value)) (push value data)))))
      (finish))
    (nreverse bodies)))

;;; --- reading and writing the entities -----------------------------------------------------------------------------

(defun %without-carets (line)
  "LINE of a file of libredwg, where a caret is written with a space after it; the reader did it in the others."
  (if (eq *dxf-carets* :all)
      line
      (with-output-to-string (out)
        (loop for at from 0 below (length line)
              do (write-char (char line at) out)
                 (when (and (char= #\^ (char line at)) (< (1+ at) (length line)) (char= #\Space (char line (1+ at)))) (incf at))))))

(defun %with-carets (line)
  "The contrary, for libredwg."
  (if (eq *dxf-carets* :all)
      line
      (with-output-to-string (out)
        (loop for char across line do (write-char char out) (when (char= char #\^) (write-char #\Space out))))))

(defun %acis-lines-of-file (data)
  "The lines of DATA from a file; the reader took away the spaces at the ends of each part."
  (let ((whole (loop for (pair next) on data
                     when (and (consp pair) (member (car pair) '(1 3)) (stringp (cdr pair)))
                       collect (cons (car pair)
                                     (if (and (consp next) (eql 3 (car next)) (< (length (cdr pair)) 255))
                                         (format nil "~255A" (cdr pair))
                                         (cdr pair))))))
    (acis-plain-lines (mapcar #'%without-carets (acis-lines whole)))))

(defun %load-acis-data (drawing section)
  "Give the entities of DRAWING their ACIS data, from the groups SECTION or, in an old file, deciphered."
  (let ((bodies (make-hash-table :test #'equalp)))
    (loop for (handle . bytes) in (acds-bodies section) do (setf (gethash handle bodies) bytes))
    (map-entities (lambda (entity)
                    (let ((data (entity-handle-data entity)))
                      (when (acis-entity-p data)
                        (let* ((bytes (gethash (entity-handle-id entity) bodies))
                               (lines (if bytes (acis-lines-of-bytes bytes) (%acis-lines-of-file data))))
                          (when lines
                            (when bytes (setf (gethash (%acis-key lines) *acis-bytes*) bytes))
                            (setf (entity-handle-data entity)
                                  (with-acis-lines (if (or (null bytes) (assoc 70 data))
                                                       data
                                                       (let ((at (member '(100 . "AcDbModelerGeometry") data :test #'equal)))
                                                         (append (ldiff data (rest at)) (list (cons 70 1)) (rest at))))
                                    lines)))))))
                  drawing)))

(defun %acis-in-section-p ()
  "Whether the file that is written has the ACIS data in the section ACDSDATA."
  (string<= "AC1027" (%dxf-acadver-string *dxf-output-version*)))

(defun %acis-for-file (data)
  "The entity DATA as the file has it: a name for its bytes in the section, or its lines enciphered."
  (if (not (and (acis-entity-p data) (acis-lines data)))
      data
      (let* ((body (member '(100 . "AcDbModelerGeometry") data :test #'equal))
             (end (or (member-if-not (lambda (pair) (member (car pair) '(70 1 3 290 2))) (rest body)) nil))
             (own (ldiff (rest body) end)))
        (append (ldiff data (rest body))
                (if (and (%acis-in-section-p) (%acis-file-bytes data))
                    (list (or (assoc 290 own) (cons 290 1))
                          (or (assoc 2 own)
                              (cons 2 (format nil "{00000000-0000-4000-8000-~12,'0X}"
                                              (or (ignore-errors (parse-integer (cdr (assoc 5 data)) :radix 16)) 0)))))
                    (cons (or (assoc 70 own) (cons 70 1))
                          (acis-groups (mapcar (lambda (line) (%with-carets (acis-turned-line line)))
                                               (acis-lines-for-2010 (acis-plain-lines (acis-lines data)))))))
                end))))

(defun %acis-bodies-of (drawing)
  "((HANDLE . BYTES) ...) of the entities of DRAWING."
  (let ((bodies '()))
    (map-entities (lambda (entity)
                    (let ((data (entity-handle-data entity)))
                      (when (acis-entity-p data)
                        (let ((bytes (%acis-file-bytes data)))
                          (when bytes (push (cons (entity-handle-id entity) bytes) bodies))))))
                  drawing)
    (nreverse bodies)))
