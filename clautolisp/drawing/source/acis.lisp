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

(defun %unfinished-acis-line-p (line)
  "Whether LINE is full and has no end of record: what follows it in a group 3 goes on with it."
  (and (<= 250 (length line)) (not (find (char (string-right-trim " " line) (1- (length (string-right-trim " " line)))) "#|"))))

(defun acis-lines (data)
  "The lines of the groups 1 and 3 of DATA. A line of more than 255 characters is in groups 3 with its end in a group 1, as
AutoCAD writes it; a group 3 after a full group 1, as the DXF reference has it, goes on with that one."
  ;; the pieces of each line, the last one first, are put together at the end: a line can have thousands
  (let ((lines '()) (begun '()) (last nil))
    (loop for pair in data
          when (and (consp pair) (stringp (cdr pair)))
            do (case (car pair)
                 (1 (push (cons (cdr pair) begun) lines)
                  (setf last (cdr pair) begun '()))
                 (3 (cond ((and (null begun) last (plusp (length (string-trim " " last))) (%unfinished-acis-line-p last))
                           (push (cdr pair) (first lines))
                           (setf last (cdr pair)))
                          (t (push (cdr pair) begun))))))
    (when begun (push begun lines))
    (nreverse (mapcar #'%joined-pieces lines))))

(defun %joined-pieces (pieces)
  "The strings PIECES, the last one first, as one."
  (if (null (rest pieces))
      (first pieces)
      (let* ((whole (make-string (loop for piece in pieces sum (length piece)))) (end (length whole)))
        (dolist (piece pieces whole)
          (decf end (length piece))
          (replace whole piece :start1 end)))))

(defun acis-groups (lines)
  "The groups 1 of LINES; what is before the last 255 characters of a longer one is in groups 3 before it, as AutoCAD writes it."
  (loop for line in lines
        append (loop for start from 0 below (max 1 (length line)) by 255
                     for end = (min (length line) (+ start 255))
                     collect (cons (if (= end (length line)) 1 3) (subseq line start end)))))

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
    ("transform" :vector :vector :vector :vector :double :word :word :word)
    ("face" :ref :ref :ref :ref :ref :word :sides) ("loop" :ref :ref :ref)
    ("plane-surface" :point :vector :vector :word :range :range :range :range)
    ("cone-surface" :point :vector :vector :double :range :range :double :double :double :word :range :range :range :range)
    ("sphere-surface" :point :double :vector :vector :word :range :range :range :range)
    ("torus-surface" :point :vector :double :double :vector :word :range :range :range :range)
    ("spline-surface" :word :sheet :range :range :range :range)
    ("coedge" :ref :ref :ref :ref :word :ref :new-integer :ref)
    ("edge" :ref :double :ref :double :ref :ref :word :string)
    ("vertex" :ref :new-integer :ref)
    ("straight-curve" :point :vector :range :range)
    ("ellipse-curve" :point :vector :vector :double :range :range)
    ("intcurve-curve" :word :spline :range :range)
    ("point" :point))
  "What is in a record after its first fields, a reference, an integer and, but for a header or a transform, a reference. A
:NEW-INTEGER is not in the lines of version 7, nor that of a coedge in those of 215, but in those of 218; a :RANGE is I, or F and
a number; :SIDES is single, or double and another word; :SPLINE is what %SPLINE-OF-TOKENS reads, :SHEET what %SHEET-OF-TOKENS reads.")

(defparameter *acis-words*
  '(("forward" . nil) ("reversed" . t) ("forward_v" . nil) ("reverse_v" . t) ("double" . t) ("single" . nil) ("out" . nil)
    ("in" . t) ("I" . nil) ("F" . t) ("no_rotate" . nil) ("rotate" . t) ("no_reflect" . nil) ("reflect" . t) ("no_shear" . nil)
    ("shear" . t))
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
          ;; BricsCAD writes no space after a brace
          (let ((end (if (find (char text at) "{}") (1+ at) (or (position #\Space text :start at) (length text))))) (push (subseq text at end) tokens) (setf at end))))))

(defun %acis-reference (token)
  (and (stringp token) (plusp (length token)) (char= #\$ (char token 0)) (parse-integer token :start 1 :junk-allowed t)))

(defun %typed-record (tokens version)
  "The record of TOKENS, the name first, as (NAME (TYPE . VALUE) ...), or NIL when it is not known. Before version 7 a record
began with its attribute only, and an edge had no parameters, which are NIL here."
  (let* ((name (first tokens)) (layout (rest (assoc name *acis-records* :test #'equal))) (rest (rest tokens)) (fields '()))
    (labels ((next () (if rest (pop rest) (return-from %typed-record nil)))
             (ref () (cons :ref (or (%acis-reference (next)) (return-from %typed-record nil))))
             (int () (let ((token (next))) (cons :integer (or (and (stringp token) (parse-integer token :junk-allowed t))
                                                              (return-from %typed-record nil)))))
             (double () (let ((token (next))) (cons :double (or (and (stringp token) (acis-text-number token))
                                                                (return-from %typed-record nil)))))
             (triple () (list (cdr (double)) (cdr (double)) (cdr (double)))))
      (unless layout (return-from %typed-record nil))
      (push (ref) fields) (push (if (< version 700) (cons :integer -1) (int)) fields)
      (unless (member name '("asmheader" "transform") :test #'equal) (push (if (< version 700) (cons :ref -1) (ref)) fields))
      (dolist (type layout (cons name (nreverse fields)))
        (ecase type
          (:ref (push (ref) fields))
          (:double (push (if (and (< version 700) (equal name "edge")) (cons :double nil) (double)) fields))
          ;; what a file has there when the lines do not say it
          (:new-integer (push (cond ((equal name "vertex") (if (< version 21200) (cons :integer 2) (int)))
                                     ((%acis-reference (first rest)) (cons :integer 0))
                                     (t (int)))
                               fields))
          (:string (let ((token (if (< version 700) '(:string "unknown") (next)))) (push (cons :string (if (consp token) (second token) "")) fields)))
          (:word (push (cons :word (next)) fields))
          (:sides (let ((word (next)))
                    (push (cons :word word) fields)
                    (when (equal word "double") (push (cons :word (next)) fields))))
          (:spline (push (cons :spline (or (%spline-of-tokens (lambda () (and rest (pop rest)))) (return-from %typed-record nil))) fields))
          (:sheet (push (cons :sheet (or (%sheet-of-tokens (lambda () (and rest (pop rest)))) (return-from %typed-record nil))) fields))
          (:point (push (cons :point (triple)) fields))
          (:vector (push (cons :vector (triple)) fields))
          (:range (let ((word (next)))
                    (push (cons :word word) fields)
                    (when (equal word "F") (push (double) fields)))))))))

(defun %attribute-record-p (record)
  "Whether RECORD, a list of tokens, is an attribute of a program, one of the settings that only such attributes point to, or a pcurve: an
edge in the coordinates of a spline surface, which the CADs find again when it is not there."
  (or (search "-attrib" (first record)) (member (first record) '("eye_refinement" "vertex_template" "pcurve") :test #'equal)))

(defun %without-refs (records)
  "The token lists RECORDS with, for each { ref N }, what is in the Nth braces that open in the text, the first being 0."
  (if (notany (lambda (record) (loop for (one two) on record thereis (and (equal one "{") (equal two "ref")))) records)
      records
      (let ((parts (make-array 16 :adjustable t :fill-pointer 0)))
        (dolist (record records)
          (loop for tail on record
                when (and (equal (first tail) "{") (not (equal (second tail) "ref")))
                  do (vector-push-extend (loop with depth = 0 for token in tail
                                               do (cond ((equal token "{") (incf depth)) ((equal token "}") (decf depth)))
                                               collect token until (zerop depth))
                                         parts)))
        (labels ((whole (tokens depth)
                   (loop while tokens
                         append (let ((number (and (equal (first tokens) "{") (equal (second tokens) "ref") (stringp (third tokens)) (parse-integer (third tokens) :junk-allowed t))))
                                  (if (and number (< -1 number (length parts)) (< depth 8))
                                      (progn (setf tokens (nthcdr 4 tokens)) (whole (aref parts number) (1+ depth)))
                                      (list (pop tokens)))))))
          (mapcar (lambda (record) (whole record 0)) records)))))

(defun %without-tolerance (record)
  "RECORD, a list of tokens, as one that is exact when it is a tedge-edge, a tcoedge-coedge or a tvertex-vertex: AutoCAD writes these where
the curves of a LOFT are not quite on both faces, with how far they are off at the end. (probes/sunset/probe-spline-ruled.lsp.)"
  (flet ((as (name count) (cons name (subseq (rest record) 0 (min count (length (rest record)))))))
    (cond ((equal (first record) "tedge-edge") (as "edge" (or (position-if #'consp record) (length record))))
          ;; the integer that newer versions have more
          ((equal (first record) "tvertex-vertex") (as "vertex" (if (%acis-reference (nth 5 record)) 5 6)))
          ((equal (first record) "tcoedge-coedge") (as "coedge" (if (%acis-reference (nth 10 record)) 10 11)))
          (t record))))

(defun %without-attributes (records)
  "The token lists RECORDS without the attributes of a program, and with the numbers of those that stay."
  (if (notany #'%attribute-record-p records)
      records
      (let* ((next -1) (numbers (mapcar (lambda (record) (if (%attribute-record-p record) -1 (incf next))) records)))
        (loop for record in records
              unless (%attribute-record-p record)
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

;;; The curve of an edge that is a spline: { exactcur full nubs 3 open 2 0 3 1 3 and the points. In bytes the word is another one, and
;;; full, open, closed and periodic are numbers. In version 4 there is no full. (probes/sunset/probe-solid-curves-in-bytes.lsp and
;;; probe-solid-curves-in-old-text.lsp.)

(defparameter *acis-closures* '("open" "closed" "periodic"))

(defun %spline-of-tokens (next)
  "The spline of the tokens that the function NEXT gives, up to its closing brace: (EXACT DEGREE CLOSURE KNOTS CONTROLS WEIGHTS FIT), with
KNOTS ((PLACE COUNT) ...), where the ends count DEGREE times; NIL when it is not known. EXACT: nothing is lost when only this is
kept, since the curve has no surfaces of its own, or only the one that it lies on."
  (labels ((next () (funcall next))
           (whole (token) (or (and (stringp token) (ignore-errors (parse-integer token))) (return-from %spline-of-tokens nil)))
           (number () (let ((token (next))) (or (and (stringp token) (acis-text-number token)) (return-from %spline-of-tokens nil)))))
    (unless (equal "{" (next)) (return-from %spline-of-tokens nil))
    (let ((exact (member (next) '("exactcur" "exact_int_cur" "parcur" "par_int_cur") :test #'equal)) (word (next)))
      (cond ((equal word "full") (setf word (next)))
            ((and (stringp word) (every #'digit-char-p word)) (unless (member (next) '("0" "full") :test #'equal) (return-from %spline-of-tokens nil)) (setf word (next))))
      (unless (member word '("nubs" "nurbs") :test #'equal) (return-from %spline-of-tokens nil))
      (let* ((degree (whole (next))) (closure (let ((word (next))) (or (position word *acis-closures* :test #'equal) (whole word)))) (count (whole (next)))
             (knots (loop repeat count collect (list (number) (whole (next)))))
             (controls '()) (weights '()))
        (loop repeat (- (reduce #'+ knots :key #'second) degree -1)
              do (push (list (number) (number) (number)) controls)
                 (when (equal word "nurbs") (push (number) weights)))
        (let ((fit (number)) (depth 1))
          (loop until (zerop depth)
                do (let ((token (next))) (cond ((null token) (return-from %spline-of-tokens nil)) ((equal token "{") (incf depth)) ((equal token "}") (decf depth)))))
          (list (and exact t) degree closure knots (nreverse controls) (nreverse weights) fit))))))

(defun %spline-tokens (spline version &optional (digits 19) (exponent-digits 2))
  "The tokens of SPLINE in the text of VERSION."
  (destructuring-bind (exact degree closure knots controls weights fit) spline
    (declare (ignore exact))
    (flet ((text (number) (acis-number-text number digits exponent-digits)))
      (append (list "{" (if (<= 21200 version) "exact_int_cur" "exactcur")) (when (<= 21500 version) (list "22601")) (when (<= 700 version) (list "full"))
              (list (if weights "nurbs" "nubs") (format nil "~D" degree) (nth closure *acis-closures*) (format nil "~D" (length knots)))
              (loop for (place count) in knots collect (text place) collect (format nil "~D" count))
              (loop for point in controls for at from 0 append (mapcar #'text point) when weights collect (text (nth at weights)))
              (list (text fit) "null_surface" "null_surface" "nullbs" "nullbs" "I" "I" "0" "0" "0")
              (when (<= 21200 version) (list "0"))
              (list "F" "1" "F" "0")
              (when (<= 21500 version) (list "UNEXTENDED" "UNEXTENDED"))
              (list "}")))))

;;; The surface that a spline makes when it is moved along a line or turned around an axis: { sumsur, cylsur, cyl_spl_sur, rotsur or
;;; rot_spl_sur, the spline, and the way and how far. Before version 208 that is all; since then the whole surface follows as a spline
;;; in two directions, but not in the text of BricsCAD, version 7. (probes/sunset/probe-spline-solids-files.lsp and probe-spline-solids-text.lsp.)

(defun %ruled-sheet-of-tokens (next)
  "The spline in two directions of the tokens that NEXT gives, up to the closing brace, when it is made of lines or of degree 3 both
ways: as %SHEET-OF-TOKENS, or NIL."
  (labels ((bad () (return-from %ruled-sheet-of-tokens nil))
           (next () (or (funcall next) (bad)))
           (whole (&optional (token (next))) (or (and (stringp token) (ignore-errors (parse-integer token))) (bad)))
           (number () (let ((token (next))) (or (and (stringp token) (acis-text-number token)) (bad))))
           (closure () (let ((word (next))) (or (position word *acis-closures* :test #'equal) (whole word)))))
    (progn
      (unless (equal "nubs" (next)) (bad))
      (let* ((degree (whole)) (across (whole)) (closure (closure)))
        (unless (zerop (closure)) (bad))
        (next) (next)
        (let* ((count (whole)) (count-across (whole))
               (knots (loop repeat count collect (list (number) (whole)))) (knots-across (loop repeat count-across collect (list (number) (whole))))
               (width (- (reduce #'+ knots :key #'second) degree -1)) (height (1+ across))
               (tall (- (reduce #'+ knots-across :key #'second) across -1))
               (rows (loop repeat (if (= 2 count-across) height (if (and (= 3 across) (= 3 degree)) tall (bad)))
                           collect (loop repeat width collect (list (number) (number) (number)))))
               (first (first rows)) (last (first (last rows))) (fit (number)))
          ;; AutoCAD keeps a surface that is as near as that to the lines
          (loop with depth = 1 until (zerop depth)
                do (let ((token (next))) (cond ((equal token "{") (incf depth)) ((equal token "}") (decf depth)))))
          (unless (and (= 2 count-across)
                       (loop for row in rows for i from 0 for part = (/ i across)
                             always (loop for a in first for b in last for c in row
                                          always (every (lambda (a b c) (< (abs (- c (+ a (* part (- b a))))) 1d-3)) a b c))))
            (unless (and (= 3 across) (= 3 degree)) (bad))
            (return-from %ruled-sheet-of-tokens
              (list :lofted nil (list t degree closure knots first '() fit) knots-across (rest rows) (first (first knots-across)) (first (first (last knots-across))))))
          (list :ruled nil (list t degree closure knots first '() fit) nil last (first (first knots-across)) (first (second knots-across))))))))

(defun %whole-sheet-of-tokens (next)
  "The rest of any other surface of the tokens that NEXT gives, up to its closing brace. An exactsur has the whole surface as a spline in two
directions and nothing else; a sweepsur, sweep_sur, skinsur or loft_spl_sur of an EXTRUDE with a taper or a LOFT has it after what the surface was made
of. Known when it is made of lines: as %SHEET-OF-TOKENS, or NIL."
  (let* ((tokens (loop with depth = 1 for token = (or (funcall next) (return-from %whole-sheet-of-tokens nil))
                       do (cond ((equal token "{") (incf depth)) ((equal token "}") (decf depth)))
                       collect token until (zerop depth))))
    (flet ((whole-p (token) (and (stringp token) (plusp (length token)) (every #'digit-char-p token))))
      (loop with depth = 1 for tail on tokens for (word one two) = tail
            do (cond ((equal word "{") (incf depth)) ((equal word "}") (decf depth))
                     ;; two degrees, where a curve has one
                     ((and (= depth 1) (equal word "nubs") (whole-p one) (whole-p two))
                      (return (let ((rest tail)) (%ruled-sheet-of-tokens (lambda () (and rest (pop rest))))))))))))

(defun %sheet-of-tokens (next)
  "The surface of the tokens that the function NEXT gives, up to its closing brace: (KIND REVERSED SPLINE PLACE WAY LOW HIGH), KIND being
:SWEPT, along WAY, or :TURNED, around the axis WAY through PLACE; the other parameter goes from LOW to HIGH. A surface given by its points
alone is known when it is made of lines between two splines with the same knots: it is :RULED, and WAY has the controls of the other one. Any
other one of degree 3 both ways is :LOFTED: SPLINE is its first row, PLACE has the knots across and WAY the other rows of controls.
NIL when it is not known."
  (labels ((bad () (return-from %sheet-of-tokens nil))
           (next () (or (funcall next) (bad)))
           (whole () (let ((token (next))) (or (and (stringp token) (ignore-errors (parse-integer token))) (bad))))
           (number () (let ((token (next))) (or (and (stringp token) (acis-text-number token)) (bad))))
           (triple () (let* ((x (number)) (y (number)) (z (number))) (list x y z)))
           (range () (if (equal "I" (next)) nil (number)))
           (end () (loop with depth = 1 until (zerop depth)
                         do (let ((token (next))) (cond ((equal token "{") (incf depth)) ((equal token "}") (decf depth)))))))
    (unless (equal "{" (next)) (bad))
    (let* ((name (next)) (kind (cond ((member name '("sumsur" "sum_spl_sur" "cylsur" "cyl_spl_sur") :test #'equal) :swept)
                                     ((member name '("rotsur" "rot_spl_sur") :test #'equal) :turned)
                                     (t (return-from %sheet-of-tokens (%whole-sheet-of-tokens next)))))
           (word (next)) (word (if (every #'digit-char-p word) (next) word)) (reversed nil) (spline nil) (place '(0.0d0 0.0d0 0.0d0)) (way nil) (low nil) (high nil))
      (unless (equal "intcurve" word) (bad))
      (setf reversed (and (member (next) '("reversed" "F") :test #'equal) t) spline (or (%spline-of-tokens next) (bad)))
      (range) (range)
      (cond ((eql 0 (search "sum" name))
             (unless (equal "straight" (next)) (bad))
             (setf place (triple) way (triple))
             (range) (range)
             ;; the line begins at PLACE less a point
             (setf place (mapcar #'- place (triple))))
            ((eq kind :swept) (setf way (triple)) (triple))
            (t (setf place (triple) way (triple))))
      (let ((word (next)))
        (when (equal word "none") (setf word (next)))
        (cond ((member word '("F" "I") :test #'equal)
               (unless (equal word "F") (bad))
               (number) (range)
               (setf low (range) high (range)))
              ((member word '("full" "0") :test #'equal)
               (let ((rational (equal "nurbs" (next))))
                 (whole) (whole) (when rational (next))
                 (loop repeat 4 do (next))
                 (let ((across (whole)) (along (whole)))
                   (loop repeat across do (number) (whole))
                   (loop for i from 1 to along do (let ((place (number))) (whole) (when (= i 1) (setf low place)) (setf high place))))))
              (t (bad))))
      (unless (and low high (< low high)) (bad))
      (end)
      (when (and (eq kind :swept) (notevery #'zerop place))
        (setf spline (copy-list spline) (nth 4 spline) (mapcar (lambda (point) (mapcar #'+ point place)) (nth 4 spline)) place '(0.0d0 0.0d0 0.0d0)))
      (list kind reversed spline place way low high))))

(defun %sheet-net (sheet)
  "The whole surface of SHEET as a spline in two directions: (KNOTS KNOTS-ACROSS CONTROLS POLES), each control (X Y Z WEIGHT); across it is of
degree 1 when it is :SWEPT or :RULED, else 2. POLES: which ends of the spline are on the axis, 1 the first, 2 the other, 3 both."
  (destructuring-bind (kind reversed spline place way low high) sheet
    (destructuring-bind (degree closure knots controls weights fit) (rest spline)
      (declare (ignore degree closure fit))
      (let* ((rows (loop for point in controls for at from 0 collect (append point (list (if weights (nth at weights) 1.0d0)))))
             (rows (if reversed (reverse rows) rows))
             (knots (if reversed (reverse (loop for (at count) in knots collect (list (- at) count))) knots)))
        (case kind
          (:lofted (list knots place (append rows (loop for row in way append (loop for point in row collect (append point (list 1.0d0))))) 0))
          (:ruled (list knots (list (list low 1) (list high 1)) (append rows (loop for point in way collect (append point (list 1.0d0)))) 0))
          (:swept
            (list knots (list (list low 1) (list high 1))
                  (loop for by in (list low high)
                        append (loop for (x y z w) in rows collect (append (mapcar (lambda (a b) (+ a (* by b))) (list x y z) way) (list w))))
                  0))
          (t
            (let* ((size (sqrt (reduce #'+ (mapcar #'* way way)))) (axis (mapcar (lambda (a) (/ a size)) way))
                   (count (max 1 (ceiling (- (/ (- high low) (/ pi 2)) 1d-9)))) (step (/ (- high low) count)) (narrow (cos (/ step 2))))
              (labels ((dot (a b) (reduce #'+ (mapcar #'* a b)))
                       (parts (point)
                         ;; (values FOOT OUT ACROSS)
                         (let* ((from (mapcar #'- point place)) (rise (dot from axis)) (foot (mapcar (lambda (p a) (+ p (* rise a))) place axis)) (out (mapcar #'- point foot)))
                           (destructuring-bind ((ax ay az) (ox oy oz)) (list axis out)
                             (values foot out (list (- (* ay oz) (* az oy)) (- (* az ox) (* ax oz)) (- (* ax oy) (* ay ox)))))))
                       (pole-p (row) (< (sqrt (let ((out (nth-value 1 (parts (subseq row 0 3))))) (dot out out))) 1d-7)))
                (list knots
                      (loop for i to count collect (list (+ low (* i step)) 2))
                      (loop for i to (* 2 count)
                            append (let* ((angle (+ low (* i step 1/2))) (weight (if (oddp i) narrow 1.0d0)) (c (/ (cos angle) weight)) (s (/ (sin angle) weight)))
                                     (loop for (x y z w) in rows
                                           collect (multiple-value-bind (foot out across) (parts (list x y z))
                                                     (append (mapcar (lambda (f o a) (+ f (* c o) (* s a))) foot out across) (list (* w weight)))))))
                      (+ (if (pole-p (first rows)) 1 0) (if (pole-p (first (last rows))) 2 0)))))))))))

(defparameter *acis-poles* '("none" "low" "high" "both"))

(defun acis-sheet-tokens (sheet version &optional (digits 19) (exponent-digits 2))
  "The tokens of SHEET in the text of VERSION, its numbers with so many digits."
  (when (member (first sheet) '(:ruled :lofted)) (return-from acis-sheet-tokens (%ruled-sheet-tokens sheet version digits exponent-digits)))
  (destructuring-bind (kind reversed spline place way low high) sheet
    (let* ((swept (eq kind :swept)) (net (%sheet-net sheet)) (knots (first net)) (closure (third spline)) (rational (nth 5 spline)))
      (labels ((text (number) (acis-number-text (if (< (abs number) 1d-15) 0.0d0 number) digits exponent-digits)) (texts (numbers) (mapcar #'text numbers))
               (range (from to) (list "F" (text from) "F" (text to)))
               (knots (knots) (loop for (at count) in knots collect (text at) collect (format nil "~D" count)))
               (ends (from to) (list (first (first knots)) (first (first (last knots))) from to)))
        (append (list "{" (cond (swept (cond ((<= 21200 version) "cyl_spl_sur") ((<= 20800 version) "cylsur") (t "sumsur"))) ((<= 21200 version) "rot_spl_sur") (t "rotsur")))
                (when (<= 21200 version) (list "22601"))
                (list "intcurve" (if reversed "reversed" "forward"))
                (%spline-tokens spline version digits exponent-digits)
                (if (and swept (< closure 2) (not (= version 700))) (destructuring-bind (from to &rest more) (ends 0 0) (declare (ignore more)) (range from to)) (list "I" "I"))
                (cond ((not swept) (append (texts place) (texts way)))
                      ((< version 20800) (append (list "straight") (texts place) (texts way) (list "I" "I") (texts place)))
                      (t (append (texts way) (texts (%middle-of-controls (nth 4 spline))))))
                (if (< version 20800)
                    (destructuring-bind (a b c d) (ends low high)
                      (append (when (<= 700 version) (list "none")) (range a b) (range c d)
                              (when (<= 700 version)
                                (list (nth closure '("OPEN" "CLOSED" "PERIODIC")) (if (and (not swept) (< (- (* 2 pi) 1d-9) (- high low))) "PERIODIC" "OPEN")
                                      (nth (fourth net) '("NON_SINGULAR" "SINGULAR_LOW" "SINGULAR_HIGH" "SINGULAR_BOTH")) "NON_SINGULAR"))))
                    (destructuring-bind (across controls poles) (rest net)
                      (append (list "full" (if (or rational (not swept)) "nurbs" "nubs") (format nil "~D" (second spline)) (if swept "1" "2"))
                              (when (or rational (not swept)) (list (cond (swept "u") (rational "both") (t "v"))))
                              (list (nth closure *acis-closures*) (if (and (not swept) (< (- (* 2 pi) 1d-9) (- high low))) "periodic" "open"))
                              (list (nth poles *acis-poles*) "none" (format nil "~D" (length knots)) (format nil "~D" (length across)))
                              (knots knots) (knots across)
                              (loop for (x y z w) in controls append (texts (list x y z)) when (or rational (not swept)) collect (text w))
                              (list "0"))))
                (list "0" "0" "0" "0" "0" "0")
                (when (<= 21500 version) (list "F"))
                (list "}"))))))

(defun %ruled-sheet-tokens (sheet version digits exponent-digits)
  (destructuring-bind (knots across controls poles) (%sheet-net sheet)
    (declare (ignore poles))
    (let ((spline (third sheet)))
      (flet ((text (number) (acis-number-text (if (< (abs number) 1d-15) 0.0d0 number) digits exponent-digits)) (whole (number) (format nil "~D" number)))
        (append (list "{" (if (<= 21200 version) "exact_spl_sur" "exactsur"))
                (when (<= 21200 version) (list "20900"))
                (when (<= 700 version) (list "full"))
                (list "nubs" (whole (second spline)) (if (eq :lofted (first sheet)) "3" "1") (nth (third spline) *acis-closures*) "open" "none" "none" (whole (length knots)) (whole (length across)))
                (loop for (at count) in (append knots across) collect (text at) collect (whole count))
                (loop for point in controls append (mapcar #'text (subseq point 0 3)))
                (list "0")
                (list "0" "0" "0" "0" "0" "0")
                (when (<= 21500 version) (list "F"))
                (list "F" "1" "F" "0" "F" "1" "F" "0")
                (when (<= 21200 version) (list "UNEXTENDED"))
                (list "}"))))))

(defun %middle-of-controls (controls)
  (mapcar (lambda (sum) (/ sum (length controls))) (reduce (lambda (a b) (mapcar #'+ a b)) controls)))

;; A body read again has thousands of nodes, and each of its sides is asked for its places many times: hence the floats side by side
;; and the search by halves.
(defun acis-spline-function (degree knots controls weights)
  "A function of a parameter with the values POINT and DERIVATIVE of the spline of DEGREE, KNOTS as in %SPLINE-OF-TOKENS, CONTROLS and
WEIGHTS or NIL; NIL when their numbers do not fit."
  (declare (type (integer 0 100) degree))
  (let* ((count (length controls)) (last (length knots)) (all (loop for (nil count) in knots for i from 1 sum (if (< 1 i last) count (1+ degree))))
         (steps (make-array all :element-type 'double-float)) (rows (make-array (* 4 count) :element-type 'double-float)))
    (declare (type fixnum count last all))
    (when (= all (+ count degree 1))
      (loop with at of-type fixnum = 0
            for (place times) in knots for i from 1
            do (loop repeat (if (< 1 i last) times (1+ degree)) do (setf (aref steps at) (float place 1.0d0)) (incf at)))
      (loop for control in controls for at of-type fixnum from 0 by 4 for more = weights then (rest more)
            do (let ((weight (if weights (float (first more) 1.0d0) 1.0d0)))
                 (loop for x in control for k of-type fixnum below 3 do (setf (aref rows (+ at k)) (* weight (float x 1.0d0))))
                 (setf (aref rows (+ at 3)) weight)))
      (lambda (at)
        (let ((at (float at 1.0d0)) (row (make-array (* 4 (1+ degree)) :element-type 'double-float)) (slope (make-array 4 :element-type 'double-float :initial-element 0.0d0))
              (low degree) (high (1- count)))
          (declare (type double-float at) (type fixnum low high))
          ;; the first span that ends after AT, or the last one
          (loop while (< low high) do (let ((middle (floor (+ low high) 2))) (if (< at (aref steps (1+ middle))) (setf high middle) (setf low (1+ middle)))))
          (let* ((span low) (first (- span degree)))
            (declare (type fixnum span first))
            (replace row rows :start2 (* 4 first) :end2 (* 4 (1+ span)))
            (loop for r of-type fixnum from 1 to degree
                  do (when (= r degree)
                       (let ((size (- (aref steps (1+ span)) (aref steps span))))
                         (dotimes (k 4) (setf (aref slope k) (* degree (/ (- (aref row (+ 4 k)) (aref row k)) size))))))
                     (loop for j of-type fixnum from 0 to (- degree r) for i of-type fixnum from (+ first r)
                           do (let* ((from (aref steps i)) (part (/ (- at from) (- (aref steps (+ i (- degree r) 1)) from))) (rest (- 1.0d0 part)))
                                (declare (type double-float from part rest))
                                (loop for k of-type fixnum from (* 4 j) repeat 4 do (setf (aref row k) (+ (* rest (aref row k)) (* part (aref row (+ k 4)))))))))
            (let* ((weight (aref row 3)) (x (/ (aref row 0) weight)) (y (/ (aref row 1) weight)) (z (/ (aref row 2) weight)) (grown (aref slope 3)))
              (values (list x y z)
                      (list (/ (- (aref slope 0) (* x grown)) weight) (/ (- (aref slope 1) (* y grown)) weight) (/ (- (aref slope 2) (* z grown)) weight))))))))))

(defun %place-on-spline (spline point)
  "The parameter where SPLINE is nearest to POINT."
  (destructuring-bind (degree closure knots controls weights fit) (rest spline)
    (declare (ignore closure fit))
    (let ((function (acis-spline-function degree knots controls weights)) (from (first (first knots))) (to (first (first (last knots)))))
      (when function
        (flet ((far (at) (reduce #'+ (mapcar (lambda (a b) (expt (- a b) 2)) (funcall function at) point))))
          (let* ((count (* 8 (length knots))) (size (/ (- to from) count)) (best (loop with best = 0 with least = nil for i to count
                                                                                      do (let ((far (far (+ from (* i size))))) (when (or (null least) (< far least)) (setf best i least far)))
                                                                                      finally (return best)))
                 (low (max from (+ from (* (1- best) size)))) (high (min to (+ from (* (1+ best) size)))))
            (loop repeat 80
                  do (let ((a (+ low (/ (- high low) 3))) (b (- high (/ (- high low) 3)))) (if (< (far a) (far b)) (setf high b) (setf low a))))
            (let ((at (/ (+ low high) 2))) (cond ((<= (far from) (far at)) from) ((<= (far to) (far at)) to) (t at)))))))))

(defun %inexact-spline-p (records)
  "Whether one of the typed RECORDS has a spline that needs its surfaces: it can be read, and not be written."
  (loop for (nil . fields) in records thereis (loop for (type . value) in fields thereis (or (and (eq type :spline) (not (first value))) (and (eq type :sheet) (not (first (third value))))))))

;;; The parameters of the ends of an edge: along a line from its point, or the angle on an ellipse from its major axis; of an edge
;;; that goes against its curve, the opposite numbers.

(defun %curve-parameter (curve point)
  "Where POINT is on the typed record CURVE, a line, an ellipse or a spline; NIL on another curve."
  (when (equal "intcurve-curve" (first curve))
    (let ((at (%place-on-spline (cdr (nth 5 curve)) point)))
      (return-from %curve-parameter (and at (if (equal "reversed" (cdr (nth 4 curve))) (- at) at)))))
  (flet ((dot (u v) (reduce #'+ (mapcar #'* u v))))
    (let* ((values (mapcar #'cdr (nthcdr 4 curve))) (from (mapcar #'- point (first values))))
      (cond ((equal "straight-curve" (first curve)) (/ (dot from (second values)) (dot (second values) (second values))))
            ((equal "ellipse-curve" (first curve))
             (destructuring-bind ((nx ny nz) (mx my mz) ratio &rest range) (rest values)
               (declare (ignore range))
               (let ((minor (list (- (* ny mz) (* nz my)) (- (* nz mx) (* nx mz)) (- (* nx my) (* ny mx)))))
                 (atan (/ (dot from minor) ratio) (dot from (list mx my mz))))))))))

(defun %with-edge-parameters (records)
  "The typed RECORDS of a version before 7, whose edges have the parameters of their ends now; NIL when one cannot be known."
  (let ((all (coerce records 'vector)) (turn (* 2 pi)))
    (labels ((record (field name)
               (let ((number (cdr field)))
                 (when (< -1 number (length all)) (let ((found (aref all number))) (and (equal name (first found)) found)))))
             (place (vertex)
               (let ((point (and vertex (record (nth 6 vertex) "point")))) (and point (cdr (nth 4 point))))))
      (loop for edge in records
            collect (if (not (equal "edge" (first edge)))
                        edge
                        (destructuring-bind (name attribute number other start at-start end at-end coedge curve sense string) edge
                          (declare (ignore at-start at-end))
                          (let* ((against (equal "reversed" (cdr sense)))
                                 (known (and (<= 0 (cdr curve)) (< (cdr curve) (length all)) (aref all (cdr curve))))
                                 (first (place (record start "vertex"))) (last (place (record end "vertex")))
                                 (from (and known first (%curve-parameter known first))) (to (and known last (%curve-parameter known last))))
                            (cond ((minusp (cdr curve)) (setf from 0.0d0 to 1.0d0)) ; a point, like that of a cone
                                  ((not (and from to)) (return nil))
                                  (t (when against (setf from (- from) to (- to)))
                                     (when (<= to (+ from 1d-10))
                                       (cond ((equal "ellipse-curve" (first known)) (incf to turn))
                                             ((equal "intcurve-curve" (first known))
                                              (let ((knots (fourth (cdr (nth 5 known))))) (incf to (- (first (first (last knots))) (first (first knots))))))))))
                            (list name attribute number other start (cons :double (float from 1d0)) end (cons :double (float to 1d0))
                                  coedge curve sense string))))))))

(defun acis-typed-records (lines)
  "The typed records of LINES as a file has them, with a header; NIL when one is not known."
  (let* ((lines (acis-plain-lines lines)) (version (%acis-version lines)) (records (mapcar #'%without-tolerance (%without-attributes (%without-refs (acis-body-records lines)))))
         (typed (mapcar (lambda (record) (%typed-record record version)) records)))
    (when (and (< version 700) (notany #'null typed)) (setf typed (%with-edge-parameters typed)))
    (cond ((or (null typed) (member nil typed)) nil)
          ((equal "asmheader" (first (first typed))) typed)
          (t (cons '("asmheader" (:ref . -1) (:integer . -1) (:string . "208.0.4.7009"))
                   (loop for (name . fields) in typed
                         collect (cons name (loop for (type . value) in fields
                                                  collect (cons type (if (and (eq type :ref) (<= 0 value)) (1+ value) value))))))))))

;;; --- edges in the coordinates of a spline surface -----------------------------------------------------------------
;;;
;;; An edge of a face whose surface is made of a spline has besides its curve in space one in the two parameters of the surface, the
;;; record pcurve of its coedge. AutoCAD 2022 opens and audits a body without them, but AREA fails on it. They are not kept when a body is
;;; read, and are made when it is written.

(defun %record-field (record number) (cdr (nth number (rest record))))

(defun %cubic-in-span (steps span controls at)
  "(values POINT DERIVATIVE) at AT of the cubic spline of the knots STEPS, a vector, in its span SPAN, where the four CONTROLS are what counts."
  (let ((row (coerce controls 'simple-vector)) (slope nil) (at (float at 1.0d0)) (first (- span 3)))
    (flet ((between (part a b) (declare (type double-float part)) (mapcar (lambda (x y) (+ (* (- 1.0d0 part) x) (* part y))) a b)))
      (loop for r from 1 to 3
            do (when (= r 3)
                 (let ((rate (/ 3 (- (svref steps (1+ span)) (svref steps span))))) (setf slope (mapcar (lambda (a b) (* rate (- b a))) (svref row 0) (svref row 1)))))
               (loop for j from 0 to (- 3 r) for i from (+ first r)
                     do (let ((from (svref steps i)))
                          (setf (svref row j) (between (/ (- at from) (- (svref steps (+ i 4 (- r))) from)) (svref row j) (svref row (1+ j))))))))
    (values (svref row 0) slope)))

(defun %sheet-places (sheet)
  "A function of a point near the surface SHEET and the place (U V) of a point beside, or NIL, that gives (values U V POLE), and one of a
place that gives (values ACROSS-U ACROSS-V), the directions in which the parameters grow. U is the parameter on the spline, V the way along
or the angle. POLE: the point is on the axis, where V is as before."
  (destructuring-bind (kind reversed spline place way low high) sheet
    (destructuring-bind (degree closure knots controls weights fit) (rest spline)
      (declare (ignore fit))
      (let* ((function (acis-spline-function degree knots controls weights)) (from (first (first knots))) (to (first (first (last knots)))) (period (- to from))
             (sign (if reversed -1 1)) (turn (* 2 pi)))
        (unless function (return-from %sheet-places nil))
        (labels ((minus (a b) (mapcar #'- a b)) (plus (a b) (mapcar #'+ a b)) (times (k a) (mapcar (lambda (x) (* k x)) a))
                 (dot (a b) (reduce #'+ (mapcar #'* a b))) (size (a) (sqrt (dot a a)))
                 (cross (a b) (destructuring-bind ((x y z) (u v w)) (list a b) (list (- (* y w) (* z v)) (- (* z u) (* x w)) (- (* x v) (* y u)))))
                 (inside (at) (cond ((<= from at to) at) ((plusp closure) (+ from (mod (- at from) period))) (t (max from (min to at)))))
                 (nearest (point guess)
                   ;; the way of Newton from GUESS, or from the nearest of many places
                   (flet ((go-on (at)
                            (loop repeat 30
                                  do (multiple-value-bind (there slope) (funcall function at)
                                       (let* ((steep (dot slope slope)) (step (if (zerop steep) 0 (/ (dot (minus point there) slope) steep))) (next (inside (+ at step))))
                                         (when (< (abs step) (* 1d-14 period)) (return))
                                         (setf at next))))
                            at))
                     (let ((at (and guess (go-on (inside guess)))))
                       (if (and at (< (size (minus point (funcall function at))) 1d-5) (or (zerop closure) (< (abs (- at (inside guess))) (/ period 4))))
                           at
                           (let* ((start (%place-on-spline spline point)) (better (go-on start)))
                             (if (<= (size (minus point (funcall function better))) (+ 1d-12 (size (minus point (funcall function start))))) better start))))))
                 (guess (beside) (and beside (* sign (first beside)))))
          (when (member kind '(:ruled :lofted))
            (let ((other (when (eq kind :ruled) (acis-spline-function degree knots way nil))) (size (- high low))
                  (rows (when (eq kind :lofted) (map 'simple-vector #'identity (cons function (mapcar (lambda (row) (acis-spline-function degree knots row nil)) way)))))
                  (steps (when (eq kind :lofted)
                           (coerce (loop for (at times) in place for i from 1 append (make-list (if (< 1 i (length place)) times 4) :initial-element (float at 1.0d0))) 'simple-vector)))
                  (known nil))
              (labels ((on (u v)
                         (if rows (on-rows u v) (on-lines u v)))
                       (on-rows (u v)
                         ;; only four of the rows count there
                         (let* ((beyond (cond ((< v 0) v) ((< 1 v) (- v 1)) (t 0))) (at (+ low (* size (- v beyond)))) (points '()) (ways '()) (from 3) (to (1- (length rows))))
                           (loop while (< from to) do (let ((middle (floor (+ from to) 2))) (if (< at (svref steps (1+ middle))) (setf to middle) (setf from (1+ middle)))))
                           (loop for i from from downto (- from 3)
                                 do (multiple-value-bind (point slope) (funcall (svref rows i) u) (push point points) (push slope ways)))
                           (multiple-value-bind (point up) (%cubic-in-span steps from points at)
                             (values (plus point (times (* beyond size) up)) (%cubic-in-span steps from ways at) (times size up)))))
                       (on-lines (u v)
                         ;; the point, and the directions of the two parameters
                         (multiple-value-bind (a along-a) (funcall function u)
                           (multiple-value-bind (b along-b) (funcall other u)
                             (values (plus a (times v (minus b a))) (plus along-a (times v (minus along-b along-a))) (minus b a)))))
                       (improved (point u v)
                         ;; (values U V FAR) by the way of Newton
                         (loop repeat 40
                               do (multiple-value-bind (there across up) (on u v)
                                    (let* ((off (minus point there)) (aa (dot across across)) (ab (dot across up)) (bb (dot up up)) (aw (dot across off)) (bw (dot up off))
                                           (whole (- (* aa bb) (* ab ab))))
                                      (when (<= whole (* 1d-14 aa bb)) (return))
                                      (let ((du (/ (- (* aw bb) (* bw ab)) whole)) (dv (/ (- (* bw aa) (* aw ab)) whole)))
                                        (setf u (inside (+ u (max (* -1/8 period) (min (* 1/8 period) du)))) v (max -0.5d0 (min 1.5d0 (+ v dv))))
                                        (when (and (< (abs du) (* 1d-14 period)) (< (abs dv) 1d-14)) (return))))))
                         (values u v (size (minus point (on u v)))))
                       (searched (point)
                         (let ((best nil))
                           (when rows
                             (unless known
                               (setf known
                                     (loop with high = (max 12 (length place)) with count = (* (if (< 32 high) 1 4) (length knots))
                                           for i from 0 to count for u = (+ from (* period (/ i count)))
                                           nconc (loop for j to high for v = (/ j (float high 1.0d0)) collect (list (values (on u v)) u v)))))
                             ;; the six that are nearest
                             (loop with worst = nil
                                   for (there u v) in known
                                   do (let ((far (size (minus point there))))
                                        (when (or (null (nthcdr 5 best)) (< far worst))
                                          (setf best (merge 'list (list (list far u v)) best #'< :key #'first))
                                          (when (nthcdr 6 best) (setf best (subseq best 0 6)))
                                          (setf worst (first (first (last best))))))))
                           (loop with count = (if rows -1 (* 4 (length knots))) for i from 0 to count for u = (+ from (* period (/ i count)))
                                 do (multiple-value-bind (there across up) (on u 0.0d0)
                                      (declare (ignore across))
                                      (let* ((v (max 0.0d0 (min 1.0d0 (/ (dot up (minus point there)) (max 1d-30 (dot up up)))))) (far (size (minus point (on u v)))))
                                        (push (list far u v) best))))
                           (loop with least = nil for (nil u v) in (loop repeat 6 for start in (sort best #'< :key #'first) collect start)
                                 do (destructuring-bind (u v far) (multiple-value-list (improved point u v))
                                      (when (or (null least) (< far (third least))) (setf least (list u v far))))
                                 when (< (third least) 1d-9) do (loop-finish)
                                 finally (return least)))))
                (return-from %sheet-places
                  (values (lambda (point beside)
                            (destructuring-bind (u v)
                                (or (and beside
                                         (destructuring-bind (u v far) (multiple-value-list (improved point (inside (first beside)) (/ (- (second beside) low) size)))
                                           (and (< far 1d-5) (< (abs (- u (inside (first beside)))) (/ period 4)) (list u v))))
                                    (subseq (searched point) 0 2))
                              (values u (+ low (* v size)) nil)))
                          (lambda (u v)
                            (multiple-value-bind (there across up) (on (inside u) (/ (- v low) size))
                              (declare (ignore there))
                              (values across (times (/ size) up)))))))))
          (if (eq kind :swept)
              (let* ((normal (loop with best = '(0.0d0 0.0d0 0.0d0) with first = (first controls)
                                   for (a b) on (rest controls) while b
                                   do (let ((across (cross (minus a first) (minus b first)))) (when (< (size best) (size across)) (setf best across)))
                                   finally (return best)))
                     (normal (if (< (abs (dot normal way)) (* 1d-9 (size way))) way normal)) (rise (dot normal way)))
                (values (lambda (point beside)
                          (let ((v (/ (dot (minus point (first controls)) normal) rise)))
                            (values (* sign (nearest (minus point (times v way)) (guess beside))) v nil)))
                        (lambda (u v) (declare (ignore v)) (values (times sign (nth-value 1 (funcall function (* sign u)))) way))))
              (let* ((axis (times (/ (size way)) way)))
                (flet ((parts (point) (let* ((from (minus point place)) (rise (dot from axis))) (values rise (minus from (times rise axis))))))
                  (let* ((out (loop with best = '(0.0d0 0.0d0 0.0d0)
                                    for point in controls do (let ((out (nth-value 1 (parts point)))) (when (< (size best) (size out)) (setf best out)))
                                    finally (return best)))
                         (out (times (/ (max 1d-30 (size out))) out)) (across (cross axis out)))
                    (flet ((turned (vector angle)
                             (plus (times (dot vector axis) axis)
                                   (plus (times (- (* (cos angle) (dot vector out)) (* (sin angle) (dot vector across))) out)
                                         (times (+ (* (sin angle) (dot vector out)) (* (cos angle) (dot vector across))) across)))))
                      (values (lambda (point beside)
                                (multiple-value-bind (rise away) (parts point)
                                  (let* ((far (size away)) (pole (< far 1d-7))
                                         (angle (if pole (if beside (second beside) low) (+ low (mod (+ 1d-9 (- (atan (dot away across) (dot away out)) low)) turn) -1d-9))))
                                    (values (* sign (nearest (plus place (plus (times rise axis) (times far out))) (guess beside))) angle pole))))
                              (lambda (u v)
                                (multiple-value-bind (there slope) (funcall function (* sign u))
                                  (values (turned (times sign slope) v) (cross axis (turned (minus there place) v))))))))))))))))

(defun %curve-places (curve reversed from to)
  "(values FUNCTION PLACES) of an edge from FROM to TO on the typed record CURVE, a function of its parameter that gives the point and the
direction, and the parameters between which it is smooth; NIL when it is not known."
  (flet ((turned (function) (if reversed (lambda (at) (multiple-value-bind (point way) (funcall function (- at)) (values point (mapcar #'- way)))) function))
         (even (count) (loop for i to count collect (+ from (* (- to from) (/ i count))))))
    (cond ((equal (first curve) "straight-curve")
           (let* ((point (%record-field curve 3)) (way (%record-field curve 4)) (size (sqrt (reduce #'+ (mapcar #'* way way)))) (way (mapcar (lambda (x) (/ x size)) way)))
             (values (turned (lambda (at) (values (mapcar (lambda (p w) (+ p (* at w))) point way) way))) (even 16))))
          ((equal (first curve) "ellipse-curve")
           (destructuring-bind (centre (nx ny nz) (mx my mz) ratio) (loop for i from 3 to 6 collect (%record-field curve i))
             (let ((major (list mx my mz)) (minor (mapcar (lambda (x) (* ratio x)) (list (- (* ny mz) (* nz my)) (- (* nz mx) (* nx mz)) (- (* nx my) (* ny mx))))))
               (values (turned (lambda (at)
                                 (values (mapcar (lambda (c a b) (+ c (* (cos at) a) (* (sin at) b))) centre major minor)
                                         (mapcar (lambda (a b) (- (* (cos at) b) (* (sin at) a))) major minor))))
                       (even 24)))))
          ((equal (first curve) "intcurve-curve")
           (destructuring-bind (degree closure knots controls weights fit) (rest (%record-field curve 4))
             (declare (ignore closure fit))
             (let ((function (acis-spline-function degree knots controls weights)) (against (not (eq (and reversed t) (equal "reversed" (%record-field curve 3))))))
               (when function
                 (setf reversed against)
                 (let* ((stops (sort (loop for (at) in knots collect (if reversed (- at) at)) #'<))
                        (stops (append (list from) (remove-if-not (lambda (at) (< (+ from 1d-9) at (- to 1d-9))) stops) (list to))))
                   (values (turned function)
                           (append (loop for (a b) on stops while b collect a collect (/ (+ a b) 2)) (list to)))))))))))

(defun %pcurve-of-edge (sheet places ways edge curve against front closed)
  "The spline in the parameters of SHEET, (DEGREE CLOSURE KNOTS CONTROLS), of the coedge of the typed records EDGE and CURVE that goes AGAINST
the edge or along it, on a face at the FRONT of the surface; NIL when it cannot be made."
  (destructuring-bind (kind reversed spline place way low high) sheet
    (declare (ignore place way))
    (let* ((from (%record-field edge 4)) (to (%record-field edge 6)) (knots (fourth spline)) (u0 (first (first knots))) (u1 (first (first (last knots)))) (around (- u1 u0)))
      (when reversed (psetf u0 (- u1) u1 (- u0)))
      (unless (and from to (< from to)) (return-from %pcurve-of-edge nil))
      (multiple-value-bind (function stops) (%curve-places curve (equal "reversed" (%record-field edge 9)) from to)
        (unless function (return-from %pcurve-of-edge nil))
        (let* ((count (length stops)) (middle (floor count 2)) (stops (coerce stops 'vector)) (found (make-array count)) (wraps (plusp (third spline))))
          (labels ((find-place (i beside)
                     (multiple-value-bind (u v pole) (funcall places (funcall function (aref stops i)) beside)
                       (when beside
                         (when wraps (incf u (* around (round (- (first beside) u) around))))
                         (when (eq kind :turned) (incf v (* 2 pi (round (- (second beside) v) (* 2 pi))))))
                       (setf (aref found i) (list u v pole)))))
            (find-place middle nil)
            (loop for i from (1+ middle) below count do (find-place i (aref found (1- i))))
            (loop for i from (1- middle) downto 0 do (find-place i (aref found (1+ i))))
            ;; along the line where the surface begins and ends, the face is to the left, seen from its outside
            (destructuring-bind ((ua va) (ub vb)) (list (butlast (aref found 0)) (butlast (aref found (1- count))))
              (let ((up (if (eq (and against t) (and front t)) -1 1)) (size (max 1d-9 (- high low))))
                (when (and wraps (every (lambda (p) (< (min (abs (- (first p) u0)) (abs (- (first p) u1))) (* 1d-6 around))) found))
                  (let ((u (if (plusp (* up (- vb va))) u1 u0))) (loop for p across found do (setf (first p) u))))
                (when (and (eq kind :turned) (< (- (* 2 pi) 1d-6) size)
                           (every (lambda (p) (< (min (abs (- (second p) low)) (abs (- (second p) high))) 1d-6)) found))
                  (let ((v (if (plusp (* up (- ub ua))) low high))) (loop for p across found do (setf (second p) v))))))
            (let* ((first (aref found 0)) (last (aref found (1- count)))
                   (even (loop for p across found for at across stops
                               always (let ((part (/ (- at from) (- to from))))
                                        (and (< (abs (- (first p) (first first) (* part (- (first last) (first first))))) 1d-7)
                                             (< (abs (- (second p) (second first) (* part (- (second last) (second first))))) 1d-7)))))
                   (knots nil) (controls nil))
              (if even
                  (setf knots (list (list from 1) (list to 1)) controls (list (subseq first 0 2) (subseq last 0 2)))
                  (flet ((slope (i)
                           ;; (dU dV) with dU times the one direction plus dV times the other that of the curve
                           (destructuring-bind (u v pole) (aref found i)
                             (multiple-value-bind (a b) (funcall ways u v)
                               (let* ((way (nth-value 1 (funcall function (aref stops i)))))
                                 (flet ((dot (a b) (reduce #'+ (mapcar #'* a b))))
                                   (let* ((aa (dot a a)) (ab (dot a b)) (bb (dot b b)) (aw (dot a way)) (bw (dot b way)) (whole (- (* aa bb) (* ab ab))))
                                     (if (or pole (<= whole (* 1d-12 aa (max bb 1d-12))))
                                         (let* ((other (if (zerop i) 1 (1- i))) (step (- (aref stops other) (aref stops i))))
                                           (list (/ (- (first (aref found other)) u) step) (/ (- (second (aref found other)) v) step)))
                                         (list (/ (- (* aw bb) (* bw ab)) whole) (/ (- (* bw aa) (* aw ab)) whole))))))))))
                    (setf knots (loop for at across stops for i from 0 collect (list at 3))
                          controls (cons (subseq first 0 2)
                                         (loop for i from 0 below (1- count)
                                               append (let ((third (/ (- (aref stops (1+ i)) (aref stops i)) 3)) (a (aref found i)) (b (aref found (1+ i))))
                                                        (list (mapcar (lambda (x s) (+ x (* third s))) (subseq a 0 2) (slope i))
                                                              (mapcar (lambda (x s) (- x (* third s))) (subseq b 0 2) (slope (1+ i)))
                                                              (subseq b 0 2))))))))
              (when against
                (setf knots (reverse (loop for (at count) in knots collect (list (- at) count))) controls (reverse controls)))
              (list (if even 1 3) closed knots controls))))))))

(defun %with-pcurves (records)
  "The typed RECORDS of a body with a pcurve for each coedge on a surface that is made of a spline."
  (if (notany (lambda (record) (equal "spline-surface" (first record))) records)
      records
      (let* ((all (coerce records 'vector)) (count (length all)) (new '()) (next count) (braces 0) (numbers (make-hash-table)))
        (labels ((at (number) (and number (< -1 number count) (aref all number)))
                 (named (number name) (let ((record (at number))) (and (equal name (first record)) record))))
          (loop for record across all for i from 0
                do (cond ((equal "spline-surface" (first record)) (setf (gethash i numbers) braces)
                        ;; its own, and those of the spline that it is made of
                        (incf braces (if (member (first (%record-field record 4)) '(:ruled :lofted)) 1 2)))
                         ((equal "intcurve-curve" (first record)) (incf braces))))
          (setf all (copy-seq all))
          (loop for face in records
                for surface = (and (equal "face" (first face)) (named (%record-field face 7) "spline-surface"))
                when surface
                  do (let* ((sheet (%record-field surface 4)) (number (gethash (%record-field face 7) numbers))
                            ;; the surface may be written the other way around, and the face too
                            (front (eq (equal "forward" (%record-field surface 3)) (equal "forward" (%record-field face 8)))))
                       (multiple-value-bind (places ways) (%sheet-places sheet)
                         (when places
                           (loop with seen = '() for loop = (named (%record-field face 4) "loop") then (named (%record-field loop 3) "loop")
                                 while (and loop (not (member loop seen :test #'eq)))
                                 do (push loop seen)
                                    (loop with first = (%record-field loop 4) with number-of-loop = 0
                                          for at = first then (%record-field coedge 3) for coedge = (named at "coedge")
                                          while (and coedge (< (incf number-of-loop) 10000))
                                          do (let* ((edge (named (%record-field coedge 6) "edge")) (curve (and edge (at (%record-field edge 8))))
                                                    (made (and curve (ignore-errors
                                                                      (%pcurve-of-edge sheet places ways edge curve (equal "reversed" (%record-field coedge 7)) front
                                                                                       (cond ((not (eql (%record-field edge 3) (%record-field edge 5))) 0)
                                                                                             ((equal "intcurve-curve" (first curve)) (third (%record-field curve 4)))
                                                                                             (t 2)))))))
                                               (when made
                                                 (setf (aref all at) (append (butlast coedge) (list (cons :ref next))))
                                                 (incf next)
                                                 (push (list "pcurve" '(:ref . -1) '(:integer . -1) '(:ref . -1) '(:integer . 0) '(:word . "forward") (cons :pcurve (append made (list number)))) new)))
                                             (when (eql (%record-field coedge 3) first) (loop-finish))))))))
          (append (coerce all 'list) (nreverse new))))))

(defun %pcurve-tokens (pcurve version)
  (destructuring-bind (degree closed knots controls number) pcurve
    (flet ((text (number) (acis-number-text number 19)))
      (append (list "{" (if (<= 21200 version) "exp_par_cur" "exppc") "nubs" (format nil "~D" degree) (nth closed *acis-closures*) (format nil "~D" (length knots)))
              (loop for (at count) in knots collect (text at) collect (format nil "~D" count))
              (loop for (u v) in controls collect (text u) collect (text v))
              (list "0" "spline" "forward" "{" "ref" (format nil "~D" number) "}" "I" "I" "I" "I" "}" "0" "0")))))

;;; --- bytes --------------------------------------------------------------------------------------------------------

(defparameter *acis-of-formats*
  '(("AC1024" 21500 "2 24") ("AC1021" 21200 "2 26") ("AC1018" 20800 "2 0") ("AC1014" 400 "1 0"))
  "The version of the text, and the end of its first line, in the DXF files of each format of AutoCAD, the newest first.")

(defparameter +acis-bytes-mark+ "ASM BinaryFile4")
(defparameter +old-acis-bytes-mark+ "ACIS BinaryFile" "Before 2013.")

(defun %acis-bytes-mark (bytes)
  "The mark at the beginning of BYTES, or NIL."
  (find-if (lambda (mark)
             (and (< (length mark) (length bytes)) (every (lambda (char byte) (= (char-code char) byte)) mark bytes)))
           (list +acis-bytes-mark+ +old-acis-bytes-mark+)))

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
    (when (and records (not (%inexact-spline-p records)))
      (setf records (%with-pcurves records))
      (labels ((put (byte) (vector-push-extend byte bytes))
               (uint (value count) (dotimes (i count) (put (ldb (byte 8 (* 8 i)) value))))
               (int (value) (put 4) (uint value 4))
               (double (value) (uint (double->bits value) 8))
               (text (tag string)
                 (let ((string (subseq string 0 (min 255 (length string)))))
                   (put tag) (put (length string)) (loop for char across string do (put (logand 255 (char-code char))))))
               (real (value) (put 6) (double value))
               (choice (value) (put #x15) (uint value 4))
               (name (string) (text #x0d string))
               (triple (tag point) (put tag) (mapc #'double point))
               (knots (knots) (loop for (place count) in knots do (real place) (int count)))
               (spline (value)
                 (destructuring-bind (exact degree closure knots controls weights fit) value
                   (declare (ignore exact))
                   (put #x0f) (name "exact_int_cur") (int 22601) (choice 0) (name (if weights "nurbs" "nubs")) (int degree) (choice closure) (int (length knots))
                   (knots knots)
                   (loop for point in controls for at from 0 do (mapc #'real point) (when weights (real (nth at weights))))
                   (real fit) (name "null_surface") (name "null_surface") (name "nullbs") (name "nullbs") (put #x0b) (put #x0b)
                   (loop repeat 4 do (int 0))
                   (put #x0a) (real 1.0d0) (put #x0a) (real 0.0d0) (choice 0) (choice 0) (put #x10)))
               (pcurve (value)
                 (destructuring-bind (degree closed knots controls number) value
                   (put #x0f) (name "exp_par_cur") (name "nubs") (int degree) (choice closed) (int (length knots)) (knots knots)
                   (loop for (u v) in controls do (real u) (real v))
                   (real 0.0d0) (name "spline") (put #x0b) (put #x0f) (name "ref") (int number) (put #x10) (loop repeat 4 do (put #x0b))
                   (put #x10) (real 0.0d0) (real 0.0d0)))
               (ruled (value)
                 (destructuring-bind (knots across controls poles) (%sheet-net value)
                   (declare (ignore poles))
                   (let ((spline (third value)))
                     (put #x0f) (name "exact_spl_sur") (int 20900) (choice 0) (name "nubs") (int (second spline)) (int (if (eq :lofted (first value)) 3 1))
                     (choice (third spline)) (choice 0) (choice 0) (choice 0) (int (length knots)) (int (length across)) (knots knots) (knots across)
                     (loop for point in controls do (mapc #'real (subseq point 0 3)))
                     (real 0.0d0) (loop repeat 6 do (int 0)) (put #x0b)
                     (loop repeat 2 do (put #x0a) (real 1.0d0) (put #x0a) (real 0.0d0))
                     (choice 0) (put #x10))))
               (sheet (value)
                 (destructuring-bind (kind reversed spline place way low high) value
                   (destructuring-bind (knots across controls poles) (%sheet-net value)
                     (let* ((swept (eq kind :swept)) (closure (third spline)) (rational (nth 5 spline)) (weights (or rational (not swept))))
                       (put #x0f) (name (if swept "cyl_spl_sur" "rot_spl_sur")) (int 22601) (name "intcurve") (put (if reversed #x0a #x0b)) (spline spline)
                       (if (and swept (< closure 2))
                           (progn (put #x0a) (real (first (first knots))) (put #x0a) (real (first (first (last knots)))))
                           (progn (put #x0b) (put #x0b)))
                       (if swept
                           (progn (triple #x14 way) (triple #x13 (%middle-of-controls (nth 4 spline))))
                           (progn (triple #x13 place) (triple #x14 way)))
                       (choice 0) (name (if weights "nurbs" "nubs")) (int (second spline)) (int (if swept 1 2))
                       (when weights (name (cond (swept "u") (rational "both") (t "v"))))
                       (choice closure) (choice (if (and (not swept) (< (- (* 2 pi) 1d-9) (- high low))) 2 0)) (choice poles) (choice 0)
                       (int (length knots)) (int (length across)) (knots knots) (knots across)
                       (loop for (x y z w) in controls do (real x) (real y) (real z) (when weights (real w)))
                       (real 0.0d0) (loop repeat 6 do (int 0)) (put #x0b) (put #x10))))))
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
                            ((:point :vector) (put (if (eq type :point) #x13 #x14)) (mapc #'double value))
                            (:spline (spline value))
                            (:sheet (if (member (first value) '(:ruled :lofted)) (ruled value) (sheet value)))
                            (:pcurve (pcurve value))))
                 (put #x11))
        (text #x0e "End") (text #x0e "of") (text #x0e "ASM") (text #x0d "data"))
      bytes)))

(defun %words-of-booleans (name values)
  "The words of the booleans VALUES of a record NAME, in their order."
  (let ((pairs (cond ((equal name "face") '(("forward" "reversed") ("single" "double") ("out" "in")))
                     ((search "plane-surface" name) '(("forward_v" "reverse_v")))
                     ((equal name "cone-surface") '(("I" "F") ("I" "F") ("forward" "reversed")))
                     ((equal name "transform") '(("no_rotate" "rotate") ("no_reflect" "reflect") ("no_shear" "shear")))
                     ((member name '("intcurve-curve" "spline-surface") :test #'equal) '(("forward" "reversed")))
                     ((search "surface" name) '(("forward_v" "reverse_v")))
                     ((member name '("coedge" "edge" "tcoedge-coedge" "tedge-edge") :test #'equal) '(("forward" "reversed"))))))
    (loop for value in values for pair = (or (pop pairs) '("I" "F")) collect (if value (second pair) (first pair)))))

(defun acis-lines-of-bytes (bytes)
  "The lines, as AutoCAD writes them, of the BYTES of a file, or NIL when they are none."
  (let ((at (length (%acis-bytes-mark bytes))) (records '()) (fields '()) (name '()) (header '()))
    (labels ((next () (if (< at (length bytes)) (prog1 (aref bytes at) (incf at)) (return-from acis-lines-of-bytes nil)))
             (uint (count) (loop for i below count sum (ash (next) (* 8 i))))
             (int () (let ((value (uint 4))) (if (logbitp 31 value) (- value (ash 1 32)) value)))
             (double () (acis-number-text (bits->double (uint 8)) 19))
             (text (length) (let ((string (make-string length))) (dotimes (i length string) (setf (char string i) (code-char (next)))))))
      (unless (plusp at)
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
                                          ;; within a record it is a word of a spline or of a surface of one
                                          (if fields (push whole fields) (setf fields (list whole)))
                                          (setf name '())))))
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
                       ;; the numbers and words of a transform as BricsCAD has them
                       (#x12 (push (string-trim " " (text (uint 4))) fields))
                       (#x0f (push "{" fields))
                       (#x10 (push "}" fields))
                       ((#x13 #x14) (push (format nil "~A ~A ~A" (double) (double) (double)) fields))
                       (#x15 (push (format nil "~D" (int)) fields))
                       (#x16 (push (format nil "~A ~A" (double) (double)) fields))
                       (t (return-from acis-lines-of-bytes nil)))))
          (append (list (format nil "~D ~D ~A          " version (length records)
                                (or (third (find version *acis-of-formats* :key #'second)) "2 4"))
                        (format nil "~{~D ~A ~}" (loop for string in header collect (length string) collect string))
                        (format nil "~{~A ~}" numbers))
                  (nreverse records)))))))

(defvar *acis-bytes* #+sbcl (make-hash-table :test #'equal :synchronized t) #-sbcl (make-hash-table :test #'equal)
  "From the lines of a body that came with a file to its bytes: the same wherever the entity goes.")

(defun %acis-key (lines) (format nil "~{~A~%~}" lines))

;;; --- moving a body ------------------------------------------------------------------------------------------------------
;;;
;;; What its transform says is changed and nothing else, so this does for a body with records that nobody here knows.

(defun %acis-record-lines (lines)
  "(values HEAD RECORDS TAIL) of LINES, each record in one line."
  (let* ((lines (acis-plain-lines lines)) (end (member-if (lambda (line) (eql 0 (search "End-of-" line))) (nthcdr 3 lines)))
         (records (ldiff (nthcdr 3 lines) end)))
    (unless (every (lambda (line) (eql #\# (let ((at (position #\Space line :from-end t :test-not #'char=))) (and at (char line at)))))
                   records)
      (setf records (loop for record in (acis-body-records lines)
                          collect (format nil "~{~A ~}#" (loop for field in record
                                                              collect (if (consp field)
                                                                          (format nil "@~D ~A" (length (second field)) (second field))
                                                                          field))))))
    (values (subseq lines 0 (min 3 (length lines))) records end)))

(defun %movable-acis-lines (lines)
  "LINES, in the newest version when they are of one before 7, whose records are shorter."
  (if (< 0 (%acis-version (acis-plain-lines lines)) 700) (acis-lines-as-now lines) lines))

(defun acis-transform (lines)
  "(values ROWS PLACE SCALE) of the first body of LINES: the point P goes to SCALE times P of the axes ROWS, plus PLACE; and
the numbers of the record of the body and of its transform, or NIL. No value when there is no body."
  (let* ((records (nth-value 1 (%acis-record-lines (%movable-acis-lines lines))))
         (body (position-if (lambda (line) (eql 0 (search "body " line))) records))
         (number (and body (%acis-reference (nth 6 (acis-tokens (nth body records))))))
         (tokens (and number (<= 0 number) (nth number records) (acis-tokens (nth number records))))
         (numbers (and (equal "transform" (first tokens)) (<= 16 (length tokens))
                       (mapcar (lambda (token) (and (stringp token) (acis-text-number token))) (subseq tokens 3 16)))))
    ;; in old text that could not be made new the record is shorter
    (cond ((or (null body) (/= 8 (length (acis-tokens (nth body records))))) (values))
          ((and numbers (notany #'null numbers))
           (values (list (subseq numbers 0 3) (subseq numbers 3 6) (subseq numbers 6 9)) (subseq numbers 9 12) (nth 12 numbers)
                   body number))
          (tokens (values))
          (t (values '((1.0d0 0.0d0 0.0d0) (0.0d0 1.0d0 0.0d0) (0.0d0 0.0d0 1.0d0)) '(0.0d0 0.0d0 0.0d0) 1.0d0 body nil)))))

(defun %transform-words (rows)
  (let ((same (loop for row in rows for at from 0 always (loop for x in row for i from 0 always (= x (if (= i at) 1 0)))))
        (volume (destructuring-bind ((a b c) (d e f) (g h i)) rows
                  (+ (* a (- (* e i) (* f h))) (* b (- (* f g) (* d i))) (* c (- (* d h) (* e g)))))))
    (list (if same "no_rotate" "rotate") (if (minusp volume) "reflect" "no_reflect") "no_shear")))

(defun %bytes-with-transform (bytes body number rows place scale)
  "BYTES with another transform: that of the record NUMBER, or a new one at the end for the record BODY."
  (let ((at (+ 16 (length +acis-bytes-mark+))) (starts '()) (start nil) (total (length bytes)))
    (flet ((uint (from count) (loop for i below count sum (ash (aref bytes (+ from i)) (* 8 i)))))
      ;; the header: three strings and three numbers
      (dotimes (i 3) (incf at (+ 2 (aref bytes (1+ at)))))
      (incf at 27)
      (setf start at)
      (loop while (< at total)
            do (let ((tag (aref bytes at)))
                 (incf at (case tag
                            ((7 #x0d #x0e) (+ 2 (aref bytes (1+ at)))) (8 (+ 3 (uint (1+ at) 2)))
                            ((9 #x12) (+ 5 (uint (1+ at) 4))) ((4 #x0c #x15) 5) (6 9) (#x16 17) ((#x13 #x14) 25) (t 1)))
                 (when (= tag #x11) (push start starts) (setf start at)))))
    (let* ((starts (nreverse starts))
           (new (let* ((lines (list "22300 0 2 4" "" "" "asmheader $-1 -1 @1 0 #"
                                    (format nil "transform $-1 -1 ~{~A ~}~{~A ~}#"
                                            (mapcar (lambda (number) (acis-number-text number 19)) (append (reduce #'append rows) place (list scale)))
                                            (%transform-words rows))))
                       (whole (acis-bytes lines)) (mark (map 'vector #'char-code "transform"))
                       (from (- (search mark whole) 2)))
                  ;; its name, a reference, an integer, four vectors, a number, three words and the end
                  (subseq whole from (+ from 11 5 5 100 9 3 1))))
           (from (if number (nth number starts) start)) (to (if number (nth (1+ number) (append starts (list start))) start))
           (made (concatenate '(vector (unsigned-byte 8)) (subseq bytes 0 from) new (subseq bytes to))))
      (unless number
        ;; after the name, two references and an integer between them, and two references more
        (let ((field (+ (nth body starts) 6 25 1)))
          (dotimes (i 4) (setf (aref made (+ field i)) (ldb (byte 8 (* 8 i)) (length starts))))))
      made)))

(defun acis-with-transform (lines rows place scale)
  "LINES, whose first body has another transform, or NIL when it cannot be."
  (multiple-value-bind (known old-place old-scale body number) (acis-transform (setf lines (%movable-acis-lines lines)))
    (declare (ignore old-place old-scale))
    (when known
      (multiple-value-bind (head records tail) (%acis-record-lines lines)
        (let* ((bricscad (eql 0 (search "700 " (first lines))))
               (text (format nil "transform $-1 -1 ~{~A ~}~{~A ~}#"
                             (mapcar (lambda (number) (if bricscad (acis-number-text number 17 3) (acis-number-text number 19)))
                                     (append (reduce #'append rows) place (list scale)))
                             (%transform-words rows)))
               (records (copy-list records)))
          (if number
              (setf (nth number records) text)
              (let ((tokens (acis-tokens (nth body records))))
                (setf (nth 6 tokens) (format nil "$~D" (length records))
                      (nth body records) (format nil "~{~A~^ ~}" tokens)
                      records (append records (list text)))
                ;; AutoCAD's first line has the number of the records
                (let ((counts (acis-tokens (first head))))
                  (unless (or bricscad (equal "0" (second counts)))
                    (setf head (cons (format nil "~A ~D ~{~A ~}         " (first counts) (length records) (cddr counts)) (rest head)))))))
          (let* ((new (append head records tail)) (raw (gethash (%acis-key lines) *acis-bytes*)))
            (when (and raw (null (acis-typed-records new)))
              (setf (gethash (%acis-key new) *acis-bytes*) (%bytes-with-transform raw body number rows place scale)))
            new))))))

;;; --- the lines in an older file -----------------------------------------------------------------------------------

(defun acis-lines-for-format (lines format)
  "LINES as AutoCAD writes them in a file of FORMAT, a string like AC1018, that has them as text; LINES themselves when a record is
not known, or when they are of a version that is old enough."
  (destructuring-bind (version end)
      (rest (or (find-if (lambda (entry) (string<= (first entry) format)) *acis-of-formats*) (first (last *acis-of-formats*))))
    (let ((lines (acis-plain-lines lines)))
      (or (cond ((< version (%acis-version lines)) (%acis-lines-of-version lines version end (< version 700)))
                ;; AutoCAD refuses the text of BricsCAD, version 7, when it has a spline surface, and BricsCAD reads that of AutoCAD
                ((and (= 700 (%acis-version lines)) (find-if (lambda (line) (eql 0 (search "spline-surface" line))) lines))
                 (%acis-lines-of-version lines version end nil)))
          lines))))

(defun %acis-lines-of-version (lines version end headless)
  "LINES in VERSION, with END at the end of the first one, or NIL when a record is not known. Before version 20800 there was no header
record: HEADLESS leaves it out; before version 7 a record began with its attribute only."
  (let* ((lines (acis-plain-lines lines)) (records (acis-typed-records lines)))
    (when (and records (not (%inexact-spline-p records)))
      (let* ((records (%with-pcurves records)) (records (if headless (rest records) records)))
        (list* (format nil "~D ~D ~A          " version (length records) end)
               ;; BricsCAD has an @ before each of the strings
               (if (or headless (= 700 (%acis-version lines)))
                   (multiple-value-bind (strings) (%header-of-lines lines)
                     (format nil "~{~D ~A ~}" (loop for string in strings collect (length string) collect string)))
                   (second lines))
               (third lines)
               (loop for (name . fields) in records
                     collect (format nil "~A ~{~A ~}#" name
                                     (loop for (type . value) in (%fields-of-version name fields version)
                                           append (ecase type
                                                    (:ref (list (format nil "$~D" (if (and headless (plusp value)) (1- value) value))))
                                                    (:integer (list value))
                                                    (:double (list (acis-number-text value 19)))
                                                    (:string (list (format nil "@~D ~A" (length value) value)))
                                                    (:word (list value))
                                                    (:spline (%spline-tokens value version))
                                                    (:sheet (acis-sheet-tokens value version))
                                                    (:pcurve (%pcurve-tokens value version))
                                                    ((:point :vector) (mapcar (lambda (number) (acis-number-text number 19)) value)))))))))))

(defun %fields-of-version (name fields version)
  "The FIELDS of a record NAME of the newest version without those that VERSION did not have."
  (let* ((layout (rest (assoc name *acis-records* :test #'equal)))
         ;; the three first are the attribute, an integer and a reference; a header and a transform have no reference
         (head (if (member name '("asmheader" "transform") :test #'equal) 2 3))
         (new (let ((at (position :new-integer layout))) (and at (< version (if (equal name "coedge") 21800 21200)) (+ head at)))))
    (loop for field in fields for at from 0
          unless (or (eql at new)
                     (and (< version 700)
                          (or (< 0 at head)
                              ;; an edge had neither the parameters of its ends nor a word for how sure they are
                              (and (equal name "edge") (member (car field) '(:double :string))))))
            collect field)))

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
                            ;; the bytes of an older file are made anew, unless a record is not known
                            (when (and bytes (or (equal +acis-bytes-mark+ (%acis-bytes-mark bytes)) (null (acis-typed-records lines))))
                              (setf (gethash (%acis-key lines) *acis-bytes*) bytes))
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

(defun %with-solid-history (data end)
  "END, the groups of the 3DSOLID of DATA after its lines, with the pointer 350 to its history, which AutoCAD wants there from the
format of 2007 on, and not before; BricsCAD writes it too though its ENTGET doesn't show it."
  (let ((class (member '(100 . "AcDb3dSolid") end :test #'equal)))
    (cond ((null class) end)
          ;; an older file has neither the class nor the pointer
          ((string< (%dxf-acadver-string *dxf-output-version*) "AC1021")
           (append (ldiff end class) (remove 350 (rest class) :key (lambda (pair) (and (consp pair) (car pair))))))
          ((assoc 350 class) end)
          (t (append (ldiff end (rest class)) (list (cons 350 "0")) (rest class))))))

(defun %acis-for-file (data)
  "The entity DATA as the file has it: a name for its bytes in the section, or its lines enciphered."
  (if (not (and (acis-entity-p data) (acis-lines data)))
      data
      (let* ((body (member '(100 . "AcDbModelerGeometry") data :test #'equal))
             (end (or (member-if-not (lambda (pair) (member (car pair) '(70 1 3 290 2))) (rest body)) nil))
             (own (ldiff (rest body) end))
             (end (%with-solid-history data end)))
        (append (ldiff data (rest body))
                (if (and (%acis-in-section-p) (%acis-file-bytes data))
                    (list (or (assoc 290 own) (cons 290 1))
                          (or (assoc 2 own)
                              (cons 2 (format nil "{00000000-0000-4000-8000-~12,'0X}"
                                              (or (ignore-errors (parse-integer (cdr (assoc 5 data)) :radix 16)) 0)))))
                    (cons (or (assoc 70 own) (cons 70 1))
                          (acis-groups (mapcar (lambda (line) (%with-carets (acis-turned-line line)))
                                               (acis-lines-for-format
                                                (acis-lines data)
                                                ;; the text in a DWG file of any format is of ACIS 4
                                                (if *dxf-defaults-written* "AC1014" (%dxf-acadver-string *dxf-output-version*)))))))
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

;;; --- SAT files ----------------------------------------------------------------------------------------------------
;;;
;;; Measured 2026-12-26: ACISOUT of AutoCAD 2022 (probes/sunset/solid-files-1.scr). The text is of version 7: first the records of
;;; the bodies, then all the others; there is no line for the end.

(defun %record-text (record)
  (format nil "~{~A ~}#" (loop for field in record
                               collect (if (consp field) (format nil "@~D ~A" (length (second field)) (second field)) field))))

(defun %renumbered-record (record numbers)
  "RECORD, a list of tokens, with the references that the function NUMBERS gives for its own."
  (mapcar (lambda (token) (let ((to (and (stringp token) (%acis-reference token)))) (if (and to (<= 0 to)) (format nil "$~D" (funcall numbers to)) token)))
          record))

(defun acis-file-lines (bodies unit product date)
  "The lines of a SAT file with the bodies of BODIES, each the lines of an entity, or NIL when one can't be read. UNIT is the size of a
unit of the drawing in millimetres."
  (let ((heads '()) (rests '()) (count (length bodies)) (next (length bodies)))
    (loop for body in bodies for at from 0
          do (let* ((records (nthcdr 3 (or (%acis-lines-of-version body 700 "1 0" t) (return-from acis-file-lines nil))))
                    (records (acis-body-records (list* "" "" "" records)))
                    (main (or (position "body" records :key #'first :test #'equal) (return-from acis-file-lines nil)))
                    (start next))
               (flet ((number (to) (cond ((= to main) at) ((< to main) (+ start to)) (t (+ start to -1)))))
                 (loop for record in records for i from 0
                       for text = (%record-text (%renumbered-record record #'number))
                       do (if (= i main) (push text heads) (push text rests))))
               (incf next (1- (length records)))))
    (append (list (format nil "700 ~D ~D 0         " next count)
                  (format nil "~{~D ~A ~}" (loop for string in (list product "ASM 227.7.10.65535 NT" date)
                                                 collect (length string) collect string))
                  (format nil "~A 9.999999999999999547e-07 1.000000000000000036e-10 " (acis-number-text (float unit 1d0) 19)))
            (reverse heads) (reverse rests))))

(defun acis-bodies-of-file (lines)
  "The bodies of the LINES of a SAT file, each as the lines of an entity, or NIL when it is no such file."
  (when (and (third lines) (plusp (%acis-version lines)))
    (let* ((records (coerce (acis-body-records lines) 'vector)) (head (acis-tokens (first lines))))
      (loop for record across records for at from 0
            when (equal "body" (first record))
              collect (let ((seen (make-hash-table)) (kept '()))
                        ;; what hangs on this body, in the order of the file
                        (let ((next (list at)))
                          (setf (gethash at seen) t)
                          (loop while next
                                do (dolist (token (aref records (pop next)))
                                     (let ((to (and (stringp token) (%acis-reference token))))
                                       (when (and to (< -1 to (length records)) (not (gethash to seen)))
                                         (setf (gethash to seen) t)
                                         (push to next))))))
                        (setf kept (sort (loop for number being the hash-keys of seen collect number) #'<))
                        (let ((numbers (make-hash-table)))
                          (loop for number in kept for new from 0 do (setf (gethash number numbers) new))
                          (append (list (format nil "~A ~D 1 ~A          " (first head) (length kept) (or (fourth head) 0)) (second lines) (third lines))
                                  (loop for number in kept
                                        collect (%record-text (%renumbered-record (aref records number) (lambda (to) (gethash to numbers -1)))))
                                  (list "End-of-ACIS-data "))))))))

(defun acis-lines-as-now (lines)
  "LINES in the newest version, or as they are when a record is not known."
  (or (ignore-errors (and (acis-typed-records lines) (acis-lines-of-bytes (acis-bytes lines)))) lines))
