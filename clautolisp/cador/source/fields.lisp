;;;; fields.lisp -- fields in texts: %<\AcObjProp Object(%<\_ObjId 42>%).Area \f "%lu2%pr2">%
;;;;
;;;; A string with such codes given to a text is evaluated: the text shows the values, FieldCode gives the codes back.
;;;; The codes are kept in FIELD objects, in the dictionary ACAD_FIELD of the extension dictionary of the text, where
;;;; both products write them. The fields are evaluated again by a regeneration and by UPDATEFIELD.
;;;; What each product answers: probes/sunset/probe-fields.lsp, -2.lsp and -3.lsp, on AutoCAD 2022, BricsCAD V25 and V27
;;;; (2026-12-26). The texts of both are the same for most fields.

(in-package #:clautolisp.cador)

(defun %field-divergence (given autocad bricscad)
  (clautolisp.autolisp-runtime:report-vendor-divergence "field" nil given autocad bricscad))

;;; --- The codes in a string ---------------------------------------------------------------------------------------

(defun %field-end (text start)
  "The place after the >% that ends the field whose code begins at START, or NIL."
  (loop with depth = 1 with place = start
        for mark = (and (< (1+ place) (length text)) (subseq text place (+ 2 place)))
        while mark
        do (cond ((string= mark "%<") (incf depth) (incf place 2))
                 ((string= mark ">%") (decf depth) (incf place 2)
                  (when (zerop depth) (return place)))
                 (t (incf place)))))

(defun %field-pieces (text)
  "TEXT as a list of strings, what stays, and (CODE), the codes of its fields."
  (loop with pieces = '() with from = 0 with search = 0
        for begin = (search "%<" text :start2 search)
        for end = (and begin (%field-end text (+ 2 begin)))
        do (cond ((null begin)
                  (when (< from (length text)) (push (subseq text from) pieces))
                  (return (nreverse pieces)))
                 ;; BricsCAD wants the \ at once
                 ((or (null end) (and (char/= #\\ (char text (+ 2 begin))) (%bricscad-p))) (setf search (+ 2 begin)))
                 (t (when (< from begin) (push (subseq text from begin) pieces))
                    (push (list (subseq text (+ 2 begin) (- end 2))) pieces)
                    (setf from end search end)))))

(defun %has-fields-p (text) (and (stringp text) (some #'consp (%field-pieces text))))

(defun %field-reference (code name)
  "The number N of the CODE \\NAME N, or NIL."
  (let ((head (format nil "\\~A " name)))
    (and (< (length head) (length code)) (string-equal head (subseq code 0 (length head)))
         (ignore-errors (parse-integer code :start (length head))))))

(defun %map-references (code function)
  "CODE with each field in it replaced by what FUNCTION gives of the code of that."
  (format nil "~{~A~}" (loop for piece in (%field-pieces code)
                             collect (if (consp piece) (funcall function (first piece)) piece))))

;;; --- The FIELD objects -------------------------------------------------------------------------------------------

(defun %field-value-groups (kind value format text)
  "The groups of a value in a FIELD."
  (append (list (cons 93 (cond ((eq kind :none) (if (%bricscad-p) 3 1)) ((and (%bricscad-p) (string/= format "")) 0) (t 4))))
          (ecase kind
            (:none (cons (cons 90 0) (and (%bricscad-p) (list (cons 91 0)))))
            (:integer (list (cons 90 1) (cons 91 value)))
            (:real (list (cons 90 2) (cons 140 (float value 1d0))))
            (:string (list (cons 90 4) (cons 1 value)))
            (:point (list (cons 90 (if (third value) 32 16)) (cons 11 (mapcar (lambda (x) (float x 1d0)) value))))
            (:date (list (cons 90 8) (cons 92 16) (cons 310 (%date-in-hexadecimal value)))))
          (list (cons 94 0) (cons 300 format) (cons 302 (if (or (eq kind :none) (and (%bricscad-p) (string/= format ""))) "" text)) (cons 304 "ACVALUE_END"))))

(defun %field-checksum (text)
  "By this number of the text it gave a field knows whether something else changed the text."
  (loop for character across text for place from 1 sum (* place (char-code character))))

(defun %field-data (evaluator code children objects &optional owner)
  "The groups of a FIELD that is not evaluated."
  (append (list (cons 0 "FIELD") (cons 330 (or owner "0")) (cons 100 "AcDbField") (cons 1 evaluator) (cons 2 code)
                (cons 90 (length children)))
          (mapcar (lambda (child) (cons 360 child)) children)
          (list (cons 97 (length objects)))
          (mapcar (lambda (object) (cons 331 object)) objects)
          (list (cons 91 63) (cons 92 0) (cons 94 (if (string= evaluator "_text") 5 37)) (cons 95 1) (cons 96 0)
                (cons 300 "") (cons 93 0) (cons 7 "ACFD_FIELD_VALUE"))
          (if (string= evaluator "_text")
              (append (%put-group (%field-value-groups :none nil "" "") 93 3) (list (cons 301 "") (cons 98 0)))
              (append (%field-value-groups :none nil (nth-value 1 (%code-parts code)) "") (list (cons 301 "####") (cons 98 4))))))

(defun %evaluator-name (code)
  "\"AcVar\" of \"\\AcVar.17.0 ctab\"; \"_text\" is that of a whole text."
  (string-left-trim "\\" (subseq code 0 (position-if (lambda (c) (find c " .")) code))))

(defun %make-field (host owner evaluator code)
  "The handle of a new FIELD for CODE, and of those of the fields in it, owned by OWNER."
  (let* ((drawing (cador-active-drawing host)) (children '()) (objects '())
         (own (%map-references
               code
               (lambda (code)
                 (let ((id (%field-reference code "_ObjId")))
                   (cond (id (setf objects (append objects (list (format nil "~X" id))))
                             (format nil "%<\\_ObjIdx ~D>%" (1- (length objects))))
                         (t (setf children (append children (list code)))
                            (format nil "%<\\_FldIdx ~D>%" (1- (length children)))))))))
         (field (clautolisp.drawing:add-entity drawing (%field-data evaluator own '() objects owner) :object-p t))
         (handle (entity-handle-id field)))
    (let ((made (mapcar (lambda (code) (%make-field host handle (%evaluator-name code) code)) children)))
      (setf (entity-handle-data field)
            (%with-handle-of field (%field-data evaluator own made objects owner))))
    (%register-field host handle)
    handle))

(defun %with-handle-of (entity data)
  "DATA with the group 5 of ENTITY."
  (list* (first data) (cons 5 (entity-handle-id entity)) (rest data)))

(defun %field-children (field) (%group-values (entity-handle-data field) 360))
(defun %field-objects (field) (%group-values (entity-handle-data field) 331))

(defun %field-object (host handle) (and (stringp handle) (safe-find-entity (cador-active-drawing host) handle)))

(defun %field-source (host field)
  "The code FIELD was made from."
  (let ((children (%field-children field)) (objects (%field-objects field)))
    (%map-references (%group (entity-handle-data field) 2 "")
                     (lambda (code)
                       (let* ((object (%field-reference code "_ObjIdx")) (child (%field-reference code "_FldIdx"))
                              (child (and child (%field-object host (nth child children)))))
                         (cond (object (format nil "%<\\_ObjId ~D>%"
                                               (or (ignore-errors (parse-integer (nth object objects) :radix 16)) 0)))
                               (child (format nil "%<~A>%" (%field-source host child)))
                               (t "")))))))

(defun %register-field (host handle)
  "The drawing lists its fields in ACAD_FIELDLIST."
  (let* ((drawing (cador-active-drawing host)) (root (entity-handle-id (%ensure-root-dictionary host)))
         (there (%dictionary-entry host root "ACAD_FIELDLIST"))
         (list (safe-find-entity
                drawing (or there
                            (let ((new (entity-handle-id
                                        (clautolisp.drawing:add-entity
                                         drawing (list (cons 0 "FIELDLIST") (cons 330 root) (cons 100 "AcDbIdSet") (cons 90 0)
                                                       (cons 100 "AcDbFieldList"))
                                         :object-p t))))
                              (clautolisp.drawing:dictionary-add-entry drawing root "ACAD_FIELDLIST" new)
                              new))))
         (data (entity-handle-data list)) (end (member '(100 . "AcDbFieldList") data :test #'equal))
         (from (rest (member 90 data :key #'car)))
         (fields (append (remove-if-not (lambda (pair) (%live-handle-p host (cdr pair))) (ldiff from end)) (list (cons 330 handle)))))
    (setf (entity-handle-data list) (append (%put-group (ldiff data from) 90 (length fields)) fields end))))

(defun %drawing-has-fields-p (host)
  (and (clautolisp.drawing:drawing-root-dictionary-handle (cador-active-drawing host))
       (%named-object-handle host "ACAD_FIELDLIST")))

(defun %erase-field (host handle)
  (let ((field (%field-object host handle)))
    (when field
      (dolist (child (%field-children field)) (%erase-field host child))
      (setf (entity-handle-deleted-p field) t))))

(defun %copy-field (host handle owner)
  "The handle of a copy of the FIELD HANDLE, with the fields in it, for OWNER."
  (let* ((field (%field-object host handle))
         (new (clautolisp.drawing:add-entity (cador-active-drawing host)
                                             (%put-group (remove 5 (copy-tree (entity-handle-data field)) :key #'car) 330 owner)
                                             :object-p t))
         (id (entity-handle-id new)))
    (setf (entity-handle-data new)
          (loop for pair in (entity-handle-data new)
                collect (if (eql 360 (car pair)) (cons 360 (%copy-field host (cdr pair) id)) pair)))
    (%register-field host id)
    id))

;;; --- What the evaluators give ------------------------------------------------------------------------------------

(define-condition field-error (error) ()
  (:documentation "A field that has no value."))

(defun %no-value () (error 'field-error))

(defvar *field-table* nil "The table in whose cell the field is that is evaluated: its formulas read the cells.")

(defun %code-parts (code)
  "(values EXPRESSION FORMAT) of a code \\NAME EXPRESSION \\f \"FORMAT\" \\href \"...\"."
  (let* ((from (or (position #\Space code) (length code))) (rest (subseq code from))
         (end (or (search " \\f " rest) (search " \\href " rest) (length rest)))
         (start (search " \\f \"" rest)) (from (and start (+ 5 start)))
         (to (and from (position #\" rest :start from))))
    (values (string-trim " " (subseq rest 0 end)) (if to (subseq rest from to) ""))))

(defun %words-capitalized (text)
  "%tc4: the first letter of each word is a capital; the others stay."
  (let ((text (copy-seq text)))
    (loop for i from 0 below (length text)
          when (or (zerop i) (char= #\Space (char text (1- i)))) do (setf (char text i) (char-upcase (char text i))))
    text))

(defun %formatted-text (text format)
  (let ((case (cdr (assoc "tc" (%format-parts format) :test #'string=))))
    (cond ((equal case "1") (string-upcase text))
          ((equal case "2") (string-downcase text))
          ((and (equal case "3") (string/= "" text)) (concatenate 'string (string-upcase (subseq text 0 1)) (subseq text 1)))
          ((equal case "4") (%words-capitalized text))
          (t text))))

(defun %formatted-point (host point format)
  "The coordinates of POINT that %pt asks for, with the separator %ls."
  (let* ((parts (%format-parts format)) (mask (or (parse-integer (or (cdr (assoc "pt" parts :test #'string=)) "") :junk-allowed t) 7))
         (mark (%format-character (or (cdr (assoc "ls" parts :test #'string=)) "")))
         (around (or (cdr (assoc "ps" parts :test #'string=)) "")) (comma (position #\, around))
         (bare (%without-format-part format "ps")))
    (format nil "~A~{~A~}~A" (subseq around 0 comma)
            (rest (loop for x in point for bit from 0
                        when (logbitp bit mask)
                          append (list (format nil "~A " (or mark #\,)) (%formatted-number host x bare :field t))))
            (if comma (subseq around (1+ comma)) ""))))

(defun %without-format-part (format name)
  "FORMAT without its part %NAME[...]."
  (let* ((from (search (format nil "%~A[" name) format)) (to (and from (position #\] format :start from))))
    (if to (concatenate 'string (subseq format 0 from) (subseq format (1+ to))) format)))

(defun %value-kind (value)
  (etypecase value (null :none) (integer :integer) (real :real) (string :string) (date-value :date) (cons :point)))

(defun %value-text (host value format)
  "The text a field with the VALUE and the FORMAT shows."
  (cond ((and (string/= format "") (not (find #\% format)) (realp value))
         (%field-divergence (format nil "the format ~S, without a code," format) "the text is the format" "the format has no effect")
         (if (%bricscad-p) (%value-text host value "") format))
        (t (ecase (%value-kind value)
             (:none "----")
             (:string (if (string= "" value) "----" (%formatted-text value format)))
             (:date (%formatted-date value format))
             (:point (%formatted-point host value format))
             (:integer (if (some (lambda (code) (search code format)) '("%lu" "%au" "%ct"))
                           (%formatted-number host value format :field t)
                           (let* ((around (or (cdr (assoc "ps" (%format-parts format) :test #'string=)) "")) (comma (position #\, around)))
                             (format nil "~A~D~A" (subseq around 0 comma) value (if comma (subseq around (1+ comma)) "")))))
             (:real (%formatted-number host value format :field t))))))

;;; Dates.

(defstruct (date-value (:constructor make-date-value (year month weekday day hour minute second)))
  "WEEKDAY: 0 is Sunday." year month weekday day hour minute second)

(defun %date-of (julian)
  "The date of a Julian day number with its fraction, as the variable DATE has it."
  (let* ((seconds (round (* 86400 (rational julian)))) (days (floor seconds 86400)) (second (mod seconds 86400))
         (a (+ days 32044)) (b (floor (+ (* 4 a) 3) 146097)) (c (- a (floor (* 146097 b) 4)))
         (d (floor (+ (* 4 c) 3) 1461)) (e (- c (floor (* 1461 d) 4))) (m (floor (+ (* 5 e) 2) 153)))
    (make-date-value (+ (* 100 b) d -4800 (floor m 10)) (+ m 3 (* -12 (floor m 10))) (mod (1+ days) 7)
                     (1+ (- e (floor (+ (* 153 m) 2) 5)))
                     (floor second 3600) (mod (floor second 60) 60) (mod second 60))))

(defun %date-in-hexadecimal (date)
  "DATE as FIELD objects have it: eight words of 16 bits, the low byte first."
  (format nil "~{~2,'0X~}"
          (loop for word in (list (date-value-year date) (date-value-month date) (date-value-weekday date) (date-value-day date)
                                  (date-value-hour date) (date-value-minute date) (date-value-second date) 0)
                append (list (ldb (byte 8 0) word) (ldb (byte 8 8) word)))))

(defparameter *date-words*
  '(("fr" ("dimanche" "lundi" "mardi" "mercredi" "jeudi" "vendredi" "samedi")
     ("janvier" "février" "mars" "avril" "mai" "juin" "juillet" "août" "septembre" "octobre" "novembre" "décembre")
     ("dim." "lun." "mar." "mer." "jeu." "ven." "sam.")
     ("janv." "févr." "mars" "avr." "mai" "juin" "juil." "août" "sept." "oct." "nov." "déc.")
     "dd/MM/yyyy" "HH:mm:ss" "dddd d MMMM yyyy" ("" ""))
    ("en" ("Sunday" "Monday" "Tuesday" "Wednesday" "Thursday" "Friday" "Saturday")
     ("January" "February" "March" "April" "May" "June" "July" "August" "September" "October" "November" "December")
     ("Sun" "Mon" "Tue" "Wed" "Thu" "Fri" "Sat")
     ("Jan" "Feb" "Mar" "Apr" "May" "Jun" "Jul" "Aug" "Sep" "Oct" "Nov" "Dec")
     "M/d/yyyy" "h:mm:ss tt" "dddd, MMMM d, yyyy" ("AM" "PM")))
  "(LANGUAGE DAYS MONTHS SHORT-DAYS SHORT-MONTHS SHORT-DATE TIME LONG-DATE HALVES). French as measured; Windows gives them.")

(defun %date-language ()
  (let ((locale (or (find-if (lambda (value) (and value (string/= "" value))) (mapcar #'uiop:getenv '("LC_ALL" "LC_TIME" "LANG"))) "")))
    (or (assoc (subseq locale 0 (min 2 (length locale))) *date-words* :test #'string-equal) (assoc "en" *date-words* :test #'string=))))

(defun %formatted-date (date format)
  "The text of DATE in FORMAT, a picture as those of Windows, or one of the codes %c %x %X, with # for the long form."
  (destructuring-bind (days months short-days short-months short time long halves) (rest (%date-language))
    (let* ((format (cond ((string= format "")
                          (%field-divergence "a date without a format" "the short date" "the long date and the time")
                          (if (%bricscad-p) "%#c" "%x"))
                         (t format)))
           (picture (cdr (assoc format (list (cons "%x" short) (cons "%X" time) (cons "%#x" long) (cons "%#X" time)
                                             (cons "%c" (format nil "~A ~A" short time)) (cons "%#c" (format nil "~A ~A" long time)))
                                :test #'string=)))
           (picture (or picture format)) (hour (date-value-hour date)) (place 0))
      (with-output-to-string (out)
        (flet ((run (letter) (- (or (position letter picture :start place :test-not #'char=) (length picture)) place))
               (number (count value) (format out "~V,'0D" (min count 2) value)))
          (loop while (< place (length picture))
                do (let* ((letter (char picture place)) (count (run letter)) (weekday (date-value-weekday date)) (month (date-value-month date)))
                     (case letter
                       (#\d (case count ((1 2) (number count (date-value-day date)))
                              (3 (write-string (nth weekday short-days) out)) (t (write-string (nth weekday days) out))))
                       (#\M (case count ((1 2) (number count month))
                              (3 (write-string (nth (1- month) short-months) out)) (t (write-string (nth (1- month) months) out))))
                       (#\y (if (< count 3) (number count (mod (date-value-year date) 100)) (format out "~4,'0D" (date-value-year date))))
                       (#\H (number count hour))
                       (#\h (number count (1+ (mod (1- hour) 12))))
                       (#\m (number count (date-value-minute date)))
                       (#\s (number count (date-value-second date)))
                       (#\t (let ((half (nth (if (< hour 12) 0 1) halves))) (write-string (subseq half 0 (min count (length half))) out)))
                       (#\' (if (%bricscad-p) (loop repeat count do (write-char letter out)) (let ((end (or (position #\' picture :start (1+ place)) (length picture))))
                              (write-string picture out :start (1+ place) :end end)
                              (setf count (- (min (length picture) (1+ end)) place)))))
                       (t (loop repeat count do (write-char letter out))))
                     (incf place count))))))))

;;; Expressions.

(defun %expression-value (text)
  "The number that the expression TEXT gives. Whole numbers stay whole under + - *."
  (let ((place 0) (bricscad (%bricscad-p)))
    (labels ((peek ()
               (loop while (and (< place (length text)) (char= #\Space (char text place))) do (incf place))
               (and (< place (length text)) (char text place)))
             (take (char) (when (eql char (peek)) (incf place) t))
             (need (char) (or (take char) (%no-value)))
             (whole (number)
               (cond ((or (not (integerp number)) (<= (- (expt 2 31)) number (1- (expt 2 31)))) number)
                     (t (%field-divergence "a whole number beyond 32 bits in an expression" "it has no value" "its last 32 bits count")
                        (if bricscad (- (mod (+ number (expt 2 31)) (expt 2 32)) (expt 2 31)) (%no-value)))))
             (real (number) (if (realp number) (%num number) (%no-value)))
             (sum ()
               (loop with value = (product)
                     do (cond ((take #\+) (setf value (whole (+ value (product)))))
                              ((take #\-) (setf value (whole (- value (product)))))
                              (t (return value)))))
             (product ()
               (loop with value = (power)
                     do (cond ((take #\*) (setf value (whole (* value (power)))))
                              ((take #\/) (let ((by (power))) (if (zerop by) (%no-value) (setf value (/ (real value) by)))))
                              (t (return value)))))
             (power ()
               ;; AutoCAD goes from the left, BricsCAD from the right
               (let ((value (signed)))
                 (loop while (take #\^)
                       do (setf value (real (ignore-errors (expt (real value) (if bricscad (power) (signed)))))))
                 value))
             (signed () (cond ((take #\-) (- (signed))) ((take #\+) (signed)) (t (simple))))
             (word ()
               (let ((end (or (position-if-not (lambda (c) (or (alphanumericp c) (char= c #\_))) text :start place) (length text))))
                 (prog1 (subseq text place end) (setf place end))))
             (simple ()
               (let ((char (peek)))
                 (cond ((null char) (%no-value))
                       ((take #\() (prog1 (sum) (need #\))))
                       ((or (digit-char-p char) (char= #\. char)) (literal))
                       ((alpha-char-p char)
                        (let ((name (word)))
                          (cond ((string-equal name "pi") pi)
                                ((eql #\( (peek)) (incf place) (call name))
                                (t (or (%num-or-zero (%cell-named name)))))))
                       (t (%no-value)))))
             (literal ()
               (let* ((digits (or (position-if-not #'digit-char-p text :start place) (length text)))
                      (end (if (and (< digits (length text)) (char= #\. (char text digits)))
                               (or (position-if-not #'digit-char-p text :start (1+ digits)) (length text))
                               digits))
                      (sign (and (< (1+ end) (length text)) (char-equal #\e (char text end))
                                 (if (find (char text (1+ end)) "+-") (+ 2 end) (1+ end))))
                      (end (if (and sign (< sign (length text)) (digit-char-p (char text sign)))
                               (or (position-if-not #'digit-char-p text :start sign) (length text))
                               end))
                      (word (subseq text place end)))
                 (setf place end)
                 (if (every #'digit-char-p word)
                     (whole (parse-integer word))
                     (%num (or (%parse-real-text word) (%no-value))))))
             (call (name)
               (if (member name '("sum" "average" "count") :test #'string-equal)
                   (let ((numbers (loop append (range) while (take #\,))))
                     (need #\))
                     (cond ((string-equal name "count") (length numbers))
                           ((string-equal name "sum") (reduce #'+ numbers))
                           ((null numbers) (%no-value))
                           (t (/ (real (reduce #'+ numbers)) (length numbers)))))
                   (let ((x (sum))) (need #\)) (%function-value name x))))
             (range ()
               ;; the numbers of the cells A3:B5; what holds none does not count
               (peek)
               (let ((from (word)))
                 (if (take #\:)
                     (progn (peek) (remove nil (%cells-between from (word))))
                     (let ((cell (%cell-named from))) (and cell (list cell)))))))
      (let ((value (sum)))
        (when (peek)
          ;; BricsCAD leaves out what comes after
          (unless (and bricscad (eql #\) (peek))) (%no-value)))
        value))))

(defun %num-or-zero (value) (or value 0))

(defun %function-value (name x)
  "What the function NAME of expressions gives of the number X; angles are in degrees."
  (let ((x (%num x)) (degree (/ pi 180)))
    (flet ((is (word) (string-equal name word)) (real (value) (if (realp value) (%num value) (%no-value))))
      (cond ((is "sin") (sin (* x degree))) ((is "cos") (cos (* x degree))) ((is "tang") (tan (* x degree)))
            ((is "asin") (real (/ (asin x) degree))) ((is "acos") (real (/ (acos x) degree))) ((is "atan") (/ (atan x) degree))
            ((is "ln") (if (plusp x) (log x) (%no-value))) ((is "log") (if (plusp x) (/ (log x) (log 10d0)) (%no-value)))
            ((is "exp") (real (ignore-errors (exp x)))) ((is "sqrt") (real (sqrt x))) ((is "sqr") (* x x)) ((is "abs") (abs x))
            ((is "r2d") (/ x degree)) ((is "d2r") (* x degree))
            ((or (is "round") (is "trunc"))
             (let ((whole (if (is "round") (* (if (minusp x) -1 1) (floor (+ 1/2 (abs (rational x))))) (truncate x))))
               (if (%bricscad-p) (%num whole) whole)))
            (t (%no-value))))))

(defun %cell-place (name)
  "(ROW COLUMN) of the cell \"B3\", or no value."
  (let* ((digits (position-if #'digit-char-p name)) (row (and digits (plusp digits) (ignore-errors (parse-integer name :start digits)))))
    (unless (and row *field-table*) (%no-value))
    (let ((column (1- (reduce (lambda (sum letter) (+ (* 26 sum) (- (char-code (char-upcase letter)) 64))) (subseq name 0 digits) :initial-value 0))))
      (if (and (<= 1 row (length (table-heights *field-table*))) (< -1 column (length (table-widths *field-table*))))
          (list (1- row) column)
          (%no-value)))))

(defun %cell-named (name)
  "The number in the cell NAME, NIL for an empty one. A text is no number."
  (destructuring-bind (row column) (%cell-place name)
    (let ((cell (%nth-cell *field-table* row column)))
      (or (%cell-number cell) (if (string= "" (%cell-text cell)) nil (%no-value))))))

(defun %cells-between (from to)
  (destructuring-bind ((r0 c0) (r1 c1)) (list (%cell-place from) (%cell-place to))
    (loop for r from (min r0 r1) to (max r0 r1)
          append (loop for c from (min c0 c1) to (max c0 c1) collect (%cell-number (%nth-cell *field-table* r c))))))

(defun %number-format-of-expression (text)
  "BricsCAD shows a real that comes from numbers written with a point or an exponent as the units of the drawing say."
  (let ((point (find #\. text))
        (exponent (loop for i = (position #\e text :start (if i (1+ i) 0) :test #'char-equal)
                        while i thereis (and (plusp i) (or (digit-char-p (char text (1- i))) (char= #\. (char text (1- i))))))))
    (cond ((and point exponent) "%lu1") ((or point exponent (search "exp(" text :test #'char-equal)) "%lu2") (t ""))))

(defun %evaluate-expression (host text children)
  "(values VALUE FORMAT) of the expression TEXT, whose fields CHILDREN are evaluated."
  (declare (ignore host))
  (let ((text (%map-references
               text
               (lambda (code)
                 (let ((child (nth (or (%field-reference code "_FldIdx") -1) children)))
                   (unless child (%no-value))
                   (let ((shown (%field-shown child)))
                     (cond ((and (%bricscad-p) (eql 25 (%current-dialect-version))) (%no-value))
                           ((%failed-p child)
                            (%field-divergence "a field without a value in an expression" "it is 0" "the expression has no value either")
                            (if (%bricscad-p) (%no-value) "0"))
                           ;; a text is taken as it is written
                           (t (%number-written child shown)))))))))
    (when (string= "" text) (%no-value))
    (let ((value (%expression-value text)))
      (values value (let ((format (%number-format-of-expression text)))
                      (when (and (floatp value) (string/= format "") (null *field-table*))
                        (%field-divergence "an expression with a real number, without a format" "six decimals" "the units of the drawing"))
                      (if (and (%bricscad-p) (floatp value)) format ""))))))

;;; Objects.

(defparameter *names-of-alignments*
  '("Left" "Center" "Right" "Aligned" "Middle" "Fit" "Top left" "Top center" "Top right" "Middle left" "Middle center"
    "Middle right" "Bottom left" "Bottom center" "Bottom right"))

(defparameter *color-words* '("ByBlock" "Red" "Yellow" "Green" "Cyan" "Blue" "Magenta" "White"))

(defun %color-word (host entity)
  "The name of the colour of ENTITY as fields show it."
  (declare (ignore host))
  (let* ((data (entity-handle-data entity)) (rgb (%group data 420)) (index (%group data 62 256))
         (word (cond (rgb (format nil "~D,~D,~D" (ldb (byte 8 16) rgb) (ldb (byte 8 8) rgb) (ldb (byte 8 0) rgb)))
                     ((eql 256 index) "ByLayer") ((<= 0 index 7) (nth index *color-words*)) (t (princ-to-string index)))))
    (%field-divergence "a colour" "\"BYLAYER\", \"red\"" "\"ByLayer\", \"Red\"")
    (cond ((%bricscad-p) word) ((member index '(0 256)) (string-upcase word)) (t (string-downcase word)))))

(defun %property-in-words (entity name value)
  "VALUE, that the property NAME of ENTITY has, as BricsCAD says it, or no value."
  (let ((is (lambda (&rest names) (member name names :test #'string-equal))))
    (cond ((funcall is "Handle" "Color" "Visible" "ObjectID" "EntityName" "Document" "StyleName" "Coordinates")
           (%field-divergence (format nil "the property ~A in a field" name) "its value" "it has none") (%no-value))
          ((funcall is "Lineweight")
           (%field-divergence "the lineweight in a field" "a number" "in millimetres")
           (case value (-1 "ByLayer") (-2 "ByBlock") (-3 "Default") (t (format nil "~A mm" (%rounded-text (/ value 100) 2)))))
          ((funcall is "Closed") (if (eq value t) "Yes" "No"))
          ((funcall is "LinetypeGeneration") (if (eq value t) "Enabled" "Disabled"))
          ((and (funcall is "Alignment") (eq :text (entity-handle-kind entity)) (integerp value)) (nth value *names-of-alignments*))
          (t value))))

(defun %object-property (host handle name)
  "The value of the property NAME of the object HANDLE."
  (let ((entity (safe-find-entity (cador-active-drawing host) handle)))
    (unless entity (%no-value))
    (if (or (string-equal name "TrueColor") (and (string-equal name "Color") (not (%bricscad-p))))
        (%color-word host entity)
        (let* ((given (handler-case (%com-plain (host-vlax-get-property host (%handle->vla host handle) name))
                        (error () (%no-value))))
               (booleanp (%com-boolean-property-p name))
               (value (if booleanp (and (member (%com-boolean-in given name) '(t :vlax-true)) t) given)))
          (when (and (stringp value) (member value '("ByLayer" "ByBlock") :test #'string-equal))
            (setf value (if (string-equal value "ByLayer") "ByLayer" "ByBlock")))
          (cond ((%bricscad-p) (setf value (%property-in-words entity name value)))
                (booleanp (setf value (if (and value (not (string-equal name "Visible"))) 1 0))))
          (cond ((or (stringp value) (realp value)) value)
                ((and (consp value) (every #'realp value) (<= 2 (length value) 3) (not (string-equal name "Coordinates")))
                 (mapcar #'%num value))
                ((%bricscad-p) (%no-value))
                (t nil))))))

(defun %evaluate-object-property (host text objects)
  "Object(%<\\_ObjIdx 0>%).Name"
  (let* ((end (search ">%)." text)) (id (and end (search "%<" text)))
         (index (and id (string-equal "Object(" (subseq text 0 id)) (%field-reference (subseq text (+ 2 id) end) "_ObjIdx")))
         (name (and end (string-trim " " (subseq text (+ 4 end))))))
    (if (and index (nth index objects) (plusp (length name))) (%object-property host (nth index objects) name) (%no-value))))

;;; Variables.

(defun %lisp-value (host name)
  "The value of the AutoLISP variable NAME."
  (declare (ignore host))
  (let* ((value (clautolisp.autolisp-runtime:lookup-variable (clautolisp.autolisp-runtime:intern-autolisp-symbol (string-upcase name))))
         (plain (%com-plain value)))
    (cond ((or (stringp plain) (realp plain)) plain)
          ((and (consp plain) (ignore-errors (every #'realp plain)) (<= 2 (length plain) 3)) (mapcar #'%num plain))
          (t (%unknown-variable)))))

(defun %unknown-variable ()
  (%field-divergence "a variable that is not there in a field" "\"####\"" "\"----\"")
  (if (%bricscad-p) nil (%no-value)))

(defun %drawing-file-name (host format)
  "What %fn asks for of the name of the drawing: 1 its directory, 2 its name, 4 its extension."
  (let* ((mask (or (parse-integer (or (cdr (assoc "fn" (%format-parts format) :test #'string=)) "") :junk-allowed t) 7))
         (name (or (%com-string (host-getvar host "DWGNAME")) "")) (path (or (%com-string (host-getvar host "DWGPREFIX")) ""))
         (point (or (position #\. name :from-end t) (length name))))
    (when (eql 0 (host-getvar host "DWGTITLED")) (setf path ""))
    (concatenate 'string (if (logtest 1 mask) path "") (if (logtest 2 mask) (subseq name 0 point) "")
                 (if (logtest 4 mask) (subseq name (if (logtest 2 mask) point (min (1+ point) (length name)))) ""))))

(defun %variable-value (host name format)
  "The value of the variable NAME of AcVar."
  (labels ((is (&rest names) (member name names :test #'string-equal))
           (layout (property) (%com-plain (host-vlax-get-property host (com-object->vla (%layout-object host (%current-layout-name host))) property)))
           (begins (head) (and (< (length head) (length name)) (string-equal head (subseq name 0 (length head))) (subseq name (length head)))))
    (cond ((begins "Lisp.") (%lisp-value host (begins "Lisp.")))
          ((begins "CustomDP.")
           (let ((entry (find (begins "CustomDP.") (%custom-info host) :key #'first :test #'string-equal)))
             (if entry (second entry) (%unknown-variable))))
          ((is "Date") (%date-of (host-getvar host "DATE")))
          ((is "CreateDate") (%date-of (host-getvar host "TDCREATE")))
          ((is "SaveDate") (%date-of (host-getvar host "TDUPDATE")))
          ((is "Filename") (%drawing-file-name host format))
          ((and (is "RevisionNumber") (not (%bricscad-p))) (%no-value))
          ((member name *summary-properties* :test #'string-equal)
           (%summary-value host name))
          ((is "DeviceName") (layout "ConfigName")) ((is "PaperSize") (substitute #\Space #\_ (layout "CanonicalMediaName")))
          ((is "PlotStyleTable") (layout "StyleSheet"))
          ((is "PlotOrientation") (if (member (layout "PlotRotation") '(1 3)) "Landscape" "Portrait"))
          ((is "PageSetupName") "")
          ((is "PlotScale")
           (let ((layout (%layout-entity host (%current-layout-name host))))
             (/ (%num (%entity-group-value layout 142)) (%num (%entity-group-value layout 143)))))
          (t (let ((value (handler-case (%com-plain (host-getvar host name)) (error () nil))))
               (cond ((or (stringp value) (realp value)) value)
                     ((and (consp value) (every #'realp value)) (mapcar #'%num value))
                     (t (%unknown-variable))))))))

(defun %evaluate-diesel (text)
  (or (and clautolisp.autolisp-runtime:*diesel-function*
           (funcall clautolisp.autolisp-runtime:*diesel-function* text))
      (%no-value)))

;;; --- The evaluation ----------------------------------------------------------------------------------------------

(defun %failed-p (field) (eql 64 (%group (entity-handle-data field) 95)))

(defun %field-shown (field)
  "The text FIELD shows since its last evaluation, #### before the first."
  (let ((data (entity-handle-data field)))
    (if (eql 1 (%group data 95)) "####" (or (%com-string (%group data 301)) ""))))

(defun %number-written (field shown)
  "What an expression reads of FIELD: a number whole, whatever its format; a text as it is."
  (let* ((data (member '(7 . "ACFD_FIELD_VALUE") (entity-handle-data field) :test #'equal)) (kind (%group data 90)))
    (cond ((and (eql 2 kind) (not (%bricscad-p))) (format nil "(~A)" (%exact-text (%group data 140))))
          ((eql 2 kind) (if (find #\. shown) (format nil "(~A)" (%exact-text (%group data 140))) shown))
          (t shown))))

(defun %exact-text (number)
  (let ((*read-default-float-format* 'double-float)) (substitute #\e #\d (string-downcase (format nil "~F" number)))))

(defun %field-facts (field)
  "What FIELD keeps under names: what it reads."
  (let ((data (entity-handle-data field)) (evaluator (%group (entity-handle-data field) 1 "")))
    (multiple-value-bind (expression) (%code-parts (%group data 2 ""))
      (let* ((name (search ">%)." expression))
             (facts (cond ((and (string-equal "AcObjProp" evaluator) name (%group data 331))
                           (list (list "ObjectPropertyId" 64 (cons 330 (%group data 331)))
                                 (list "ObjectPropertyName" 4 (cons 1 (subseq expression (+ 4 name))))))
                          ((string-equal "AcVar" evaluator) (list (list "Variable" 4 (cons 1 expression))))
                          ((string-equal "AcDiesel" evaluator) (list (list "DieselExpression" 4 (cons 1 expression)))))))
        (cons (cons 93 (length facts))
              (loop for (name kind value) in facts
                    append (list (cons 6 name) (cons 93 2) (cons 90 kind) value (cons 94 0) (cons 300 "") (cons 302 "")
                                 (cons 304 "ACVALUE_END"))))))))

(defun %put-field-value (field value text &key (format "") failed)
  "FIELD has the VALUE and shows TEXT."
  (let* ((data (entity-handle-data field)) (end (member '(7 . "ACFD_FIELD_VALUE") data :test #'equal))
         (head (append (butlast (%without-field-facts (%put-groups (ldiff data end) 94 (if failed 43 59) 95 (if failed 64 2)
                                                                   96 (if (and failed (not (%bricscad-p))) 3 0))))
                       (%field-facts field))))
    (setf (entity-handle-data field)
          (append head (list (first end))
                  (if (and failed (null value))
                      (%field-value-groups :none nil format "")
                      (%field-value-groups (if (eql value :none) :none (%value-kind value)) (if (eql value :none) nil value) format text))
                  (list (cons 301 text) (cons 98 (length text)))))))

(defun %on-demand-p (field)
  "Whether only UPDATEFIELD evaluates FIELD again."
  (and (not (%bricscad-p)) (search "AcVar Date" (%group (entity-handle-data field) 2 ""))
       (progn (%field-divergence "a regeneration, with a field of the date" "the date stays" "the date of now") t)))

(defun %evaluate-field (host field &key demand)
  "Evaluate FIELD and those in it. Return the text it shows."
  (let* ((children (remove nil (mapcar (lambda (handle) (%field-object host handle)) (%field-children field))))
         (data (entity-handle-data field)) (code (%group data 2 "")) (evaluator (%group data 1 "")))
    (dolist (child children)
      (unless (and (not demand) (eql 2 (%group (entity-handle-data child) 95)) (%on-demand-p child))
        (%evaluate-field host child :demand demand)))
    (if (string= evaluator "_text")
        (%text-of-field host field)
        (multiple-value-bind (expression format) (%code-parts code)
          (handler-case
              (let ((value (cond ((and (%bricscad-p) (eql 25 (%current-dialect-version)) (string/= evaluator (string-capitalize evaluator :end 1))) nil)
                                 ((string-equal evaluator "AcObjProp") (%evaluate-object-property host expression (%field-objects field)))
                                 ((string-equal evaluator "AcExpr")
                                  (multiple-value-bind (value natural) (%evaluate-expression host expression children)
                                    (when (string= format "") (setf format natural))
                                    value))
                                 ((string-equal evaluator "AcVar") (%variable-value host expression format))
                                 ((string-equal evaluator "AcDiesel") (%evaluate-diesel expression))
                                 (t (%field-divergence "a field of an unknown kind" "\"####\"" "\"----\"")
                                    (if (%bricscad-p) nil (%no-value))))))
                (let ((text (%value-text host value format)))
                  (%put-field-value field (or value :none) text :format format)
                  text))
            (field-error ()
              (let ((text (if (and (string= evaluator "AcObjProp") (not (%bricscad-p)) (notevery (lambda (h) (%live-handle-p host h)) (%field-objects field)))
                              "#####"
                              "####")))
                (%put-field-value field nil text :failed t :format format)
                text)))))))

(defun %text-of-field (host field)
  "The text of the _text FIELD: its own, with what the fields in it show."
  (let ((children (%field-children field)))
    (%map-references (%group (entity-handle-data field) 2 "")
                     (lambda (code)
                       (let ((child (%field-object host (nth (or (%field-reference code "_FldIdx") -1) children))))
                         (if child (%field-shown child) ""))))))

;;; --- The texts of the drawing ------------------------------------------------------------------------------------

(defun %text-field-dictionary (host entity)
  (let ((dictionary (%entity-extension-dictionary host entity))) (and dictionary (%dictionary-entry host dictionary "ACAD_FIELD"))))

(defun %text-field (host entity)
  "The FIELD of the text of ENTITY, or NIL when it has none or another text since."
  (let* ((field (%field-object host (%dictionary-entry host (%text-field-dictionary host entity) "TEXT")))
         (sum (and field (%group (rest (member '(6 . "ACFD_FIELDTEXT_CHECKSUM") (entity-handle-data field) :test #'equal)) 140))))
    (and field
         (or (null sum) (= sum (%field-checksum (or (%com-string (%entity-group-value entity 1)) ""))))
         field)))

(defun %drop-text-field (host entity)
  "The text of ENTITY is a plain one now; its extension dictionary stays, empty."
  (let ((dictionary (%text-field-dictionary host entity)))
    (when dictionary
      (loop for (nil . handle) in (%dictionary-entries host dictionary) do (%erase-field host handle))
      (clautolisp.drawing:dictionary-remove-entry (cador-active-drawing host) (%entity-extension-dictionary host entity) "ACAD_FIELD")
      (setf (entity-handle-deleted-p (%field-object host dictionary)) t))))

(defun %put-text-value (field text)
  "The _text FIELD gave TEXT."
  (let* ((data (entity-handle-data field)) (end (member '(7 . "ACFD_FIELD_VALUE") data :test #'equal))
         (head (%put-groups (%without-field-facts (ldiff data end)) 94 9 95 2)) (bricscad (%bricscad-p)))
    (setf (entity-handle-data field)
          (append (%put-last-group head 93 1)
                  (list (cons 6 "ACFD_FIELDTEXT_CHECKSUM") (cons 93 2) (cons 90 2) (cons 140 (%num (%field-checksum text)))
                        (cons 94 0) (cons 300 "") (cons 302 "") (cons 304 "ACVALUE_END") (first end))
                  (if bricscad
                      (%put-group (%field-value-groups :string text "" "") 93 0)
                      (%put-group (%field-value-groups :none nil "" "") 93 3))
                  (list (cons 301 (if bricscad text "")) (cons 98 (if bricscad (length text) 0)))))))

(defun %put-field-text (host entity field text)
  "ENTITY shows TEXT, that FIELD gave."
  (%put-text-value field text)
  (let ((new (%put-group (entity-handle-data entity) 1 text)))
    (setf (entity-handle-data entity)
          (case (entity-handle-kind entity)
            (:mtext (%measured-mtext new))
            (:dimension (%drawn-again host new))
            (t (%normalise-text-alignment new))))))

(defun %without-field-facts (head)
  "The groups HEAD of a FIELD without what it keeps under names, 93 and what follows."
  (let ((from (position 93 head :key #'car))) (append (subseq head 0 from) (list (cons 93 0)))))

(defun %field-kind-p (entity) (member (entity-handle-kind entity) '(:text :mtext :attrib :attdef :dimension)))

(defun %update-text-field (host entity &key demand)
  "Evaluate the fields of the text of ENTITY again."
  (let ((field (%text-field host entity)))
    (when field
      (let ((text (%evaluate-field host field :demand demand)))
        (unless (equal text (%com-string (%entity-group-value entity 1)))
          (%put-field-text host entity field text)
          (%note-entity-modified entity))))))

(defun %take-text-fields (host entity how)
  "The text of ENTITY was just given: with fields, or without. HOW is :NEW, :ENTMAKE, :ENTMOD or :PUT."
  (when (%field-kind-p entity)
    (let ((text (or (%com-string (%entity-group-value entity 1)) "")) (kind (entity-handle-kind entity))
          (given-by-list (member how '(:entmake :entmod)))
          (field (%field-object host (%dictionary-entry host (%text-field-dictionary host entity) "TEXT"))))
      ;; the codes it has already change nothing on AutoCAD
      (when (and field (eq how :put) (not (%bricscad-p)) (string= text (%field-source host field)))
        (%put-field-text host entity field (%text-of-field host field))
        (return-from %take-text-fields nil))
      (%drop-text-field host entity)
      (when (%has-fields-p text)
        (when given-by-list
          (%field-divergence (format nil "a text with a field, given to ~A," how)
                             "#### until a regeneration; the code itself in an MTEXT" "it is evaluated at once"))
        (unless (and given-by-list (eq kind :mtext) (not (%bricscad-p)))
          (let* ((drawing (cador-active-drawing host)) (dictionary (%ensure-entity-dictionary host entity))
                 (fields (%new-extension-dictionary host dictionary))
                 (handle (%make-field host fields "_text" text)) (field (%field-object host handle)))
            (clautolisp.drawing:dictionary-add-entry drawing dictionary "ACAD_FIELD" fields)
            (clautolisp.drawing:dictionary-add-entry drawing fields "TEXT" handle)
            (%put-field-text host entity field
                             (if (and (not (%bricscad-p)) (or given-by-list (eq kind :attrib)))
                                 (%text-of-field host field)
                                 (%evaluate-field host field :demand t)))))))))

(defun %take-new-text (host entity operator)
  "ENTITY was just made by OPERATOR."
  (when (and (%field-kind-p entity) (%has-fields-p (%com-string (%entity-group-value entity 1))))
    (%take-text-fields host entity (if (member operator '(entmake entmakex)) :entmake :new))))

(defun %entity-field-code (host entity)
  "FieldCode(): the text with the codes of its fields."
  (let ((field (%text-field host entity)))
    (%al-string (if field (%field-source host field) (or (%com-string (%entity-group-value entity 1)) "")))))

;;; --- The tables --------------------------------------------------------------------------------------------------

(defun %cell-field (cell &optional (host (clautolisp.autolisp-runtime:current-evaluation-host)))
  (let ((handle (%group (cell-value cell) 344))) (and handle (%field-object host handle))))

(defun %cell-field-text (cell)
  "What the field of CELL shows; one more # tells an error on AutoCAD."
  (let* ((host (clautolisp.autolisp-runtime:current-evaluation-host)) (field (%cell-field cell host)))
    (when field
      (let ((text (%text-of-field host field))) (if (and (string= text "####") (not (%bricscad-p))) "######" text)))))

(defun %cell-field-number (cell)
  "The number the only field of CELL gives, or NIL."
  (let* ((host (clautolisp.autolisp-runtime:current-evaluation-host)) (field (%cell-field cell host))
         (child (and field (string= "%<\\_FldIdx 0>%" (%group (entity-handle-data field) 2 "")) (%field-object host (first (%field-children field)))))
         (value (and child (member '(7 . "ACFD_FIELD_VALUE") (entity-handle-data child) :test #'equal))))
    (case (%group value 90) (1 (%group value 91)) (2 (%group value 140)))))

(defun %formula-field (host cell)
  "The field of the formula CELL has, or NIL."
  (let* ((field (and cell (%cell-field cell host)))
         (child (and field (string= "%<\\_FldIdx 0>%" (%group (entity-handle-data field) 2 "")) (%field-object host (first (%field-children field))))))
    (and child (string-equal "AcExpr" (%group (entity-handle-data child) 1 "")) child)))

(defun %put-cell-field (host table cell text)
  "Have CELL show TEXT, that has fields."
  (%cell-shows-field host table cell (%make-field host (entity-handle-id (%ensure-root-dictionary host)) "_text" text)))

(defun %cell-shows-field (host table cell handle)
  "The field HANDLE is what CELL has."
  (let ((field (%field-object host handle)))
    (%drop-cell-block cell)
    (setf (cell-value cell) (cons (cons 344 handle) (if (%bricscad-p) (%value-groups 0 4 (list (cons 1 "")) "") (%value-groups 1 0 nil ""))))
    (%put-cell-place cell 91 (logior (%cell-flags cell) +cell-has-content+))
    (let ((*field-table* table)) (%evaluate-cell-field host cell field t))))

(defun %evaluate-cell-field (host cell field demand)
  (let ((text (%evaluate-field host field :demand demand)))
    ;; the numbers of a table are reals on AutoCAD
    (dolist (handle (%field-children field))
      (let* ((child (%field-object host handle)) (data (and child (entity-handle-data child))))
        (when (and child (not (%bricscad-p)) (equal "AcExpr" (%group data 1)) (eql 1 (%group (member 7 data :key #'car) 90)))
          (let ((value (%num (%group (member 7 data :key #'car) 91))) (format (nth-value 1 (%code-parts (%group data 2 "")))))
            (%put-field-value child value (%value-text host value format) :format format)
            (setf text (%text-of-field host field))))))
    (cond ((%bricscad-p)
           (%put-text-value field text)
           (setf (cell-value cell) (%put-group (cell-value cell) 1 text)))
          (t (setf (entity-handle-data field) (%put-groups (entity-handle-data field) 94 13 95 2))))))

(defun %put-cell-formula (host table cell formula)
  "FORMULA, as \"=A3+A4\", is the content of CELL."
  (let* ((expression (subseq formula 1))
         (code (format nil "\\AcExpr (~A)" expression)))
    (%put-cell-field host table cell (format nil "%<~A>%" code))
    (unless (%bricscad-p)
      ;; the first time as the units of the drawing say
      (let* ((child (%formula-field host cell)) (value (%cell-field-number cell)))
        (when value (%put-field-value child value (%value-text host value "%lu6") :format "%lu6"))))))

(defun %update-table-fields (host table &key demand except)
  "Evaluate the fields in the cells of TABLE again, but those of the cell EXCEPT."
  (let ((*field-table* table))
    (dolist (row (table-rows table))
      (dolist (cell row)
        (let ((field (and (not (eq cell except)) (%cell-field cell host))))
          (when field (%evaluate-cell-field host cell field demand)))))))

(defvar *cell-with-new-field* nil "The cell that just got its field; :ALL when those of the table were just evaluated.")

(defun %refresh-table-fields (host table)
  "TABLE changed: evaluate its fields again."
  (let ((new (shiftf *cell-with-new-field* nil)))
    (unless (eq new :all) (%update-table-fields host table :except new))))

(defun %cell-take-text (host table cell text formulas)
  "Put TEXT in CELL: with fields, or, where FORMULAS says so, a formula."
  (let ((formula (and (< 1 (length text)) (char= #\= (char text 0)))))
    (when (and formula (not (eq formulas :both)))
      (%table-divergence "SetText of \"=...\"" "the cell has the formula" "the cell shows the text"))
    (cond ((and formula (or (eq formulas :both) (not (%bricscad-p)))) (%put-cell-formula host table cell text) (setf *cell-with-new-field* cell))
          ((%has-fields-p text)
           ;; BricsCAD reads the cells only when the table changes the next time
           (%put-cell-field host (if (%bricscad-p) nil table) cell text) (setf *cell-with-new-field* cell))
          (t (%put-cell-content cell text)))))

(defun %table-set-formula (host entity row column content formula)
  "SetFormula(Row, Column, Content, Formula)."
  (declare (ignore content))
  (with-changed-table (table)
    (%cell-take-text host table (%cell-argument table row column "SetFormula") (%string-argument formula) :both)))

(defun %table-get-formula (host entity row column content)
  "GetFormula(Row, Column, Content): the expression, without its =."
  (declare (ignore content))
  (let ((field (%formula-field host (%cell-argument (%entity-table entity) row column "GetFormula"))))
    (%al-string (if field (values (%code-parts (%field-source host field))) ""))))

(defun %table-has-formula (host entity row column content)
  (declare (ignore content))
  (%vlax-boolean (and (%formula-field host (%cell-argument (%entity-table entity) row column "GetHasFormula")) t)))

(defun %table-field-id (host entity row column &optional content)
  "GetFieldId(Row, Column): the number of the FIELD of the cell, 0 without one."
  (declare (ignore content))
  (let ((field (%cell-field (%cell-argument (%entity-table entity) row column "GetFieldId") host)))
    (if field (%object-id-of-handle (entity-handle-id field)) 0)))

(defun %table-set-field-id (host entity row column id)
  "SetFieldId(Row, Column, FieldId): the cell shows the field of that number, which stays that of the other cells; 0 empties it."
  (let* ((id (%com-integer-argument (%com-plain id) "SetFieldId")) (handle (format nil "~X" id))
         (field (and (plusp id) (%field-object host handle))))
    (when (zerop id) (clautolisp.autolisp-runtime:report-vendor-crash "SetFieldId" "the number 0" :autocad "AutoCAD ends"))
    (unless (or (zerop id) (and field (eq :field (entity-handle-kind field)))) (%invalid-argument "SetFieldId" "field"))
    (with-changed-table (table)
      (let ((cell (%cell-argument table row column "SetFieldId")))
        (cond (field (%cell-shows-field host table cell handle) (setf *cell-with-new-field* cell))
              (t (%put-cell-content cell "")))))))

(defun %table-set-field-id-of-content (host entity row column content id option)
  (declare (ignore content option))
  (%table-set-field-id host entity row column id))

(defun %copy-table-fields (host entity)
  "The fields of the cells of ENTITY, a copy, become its own."
  (setf (entity-handle-data entity)
        (loop with owner = (entity-handle-id (%ensure-root-dictionary host))
              for pair in (entity-handle-data entity)
              collect (if (and (consp pair) (eql 344 (car pair)) (%field-object host (cdr pair)))
                          (cons 344 (%copy-field host (cdr pair) owner))
                          pair))))

;;; --- The regenerations -------------------------------------------------------------------------------------------

(defun %update-entity-fields (host entity &key demand)
  (cond ((%field-kind-p entity)
         (if (and (eq :dimension (entity-handle-kind entity)) (not demand) (%text-field host entity)
                  (progn (%field-divergence "a regeneration, with a field in a dimension" "it is evaluated" "it stays") (%bricscad-p)))
             nil
             (%update-text-field host entity :demand demand)))
        ((and (eq :acad_table (entity-handle-kind entity)) (assoc 344 (remove-if-not #'consp (entity-handle-data entity))))
         (let ((table (%table-of (copy-tree (entity-handle-data entity)))))
           (%update-table-fields host table :demand demand)
           (setf *cell-with-new-field* :all)
           (%change-table host entity table)))
        ((and demand (eq :insert (entity-handle-kind entity)))
         (dolist (handle (%entity-subentity-handles host entity))
           (let ((part (cador-find-entity-by-handle host handle)))
             (when (and part (%field-kind-p part)) (%update-text-field host part :demand demand)))))))

(defun %regenerate-fields (host bit)
  "Evaluate the fields of the drawing again when BIT of FIELDEVAL is set: 4 for plots, 16 for regenerations."
  (when (and (logtest bit (%sysvar-value host "FIELDEVAL" 31)) (%drawing-has-fields-p host))
    (let ((entities '()))
      (clautolisp.drawing:do-entities (entity (cador-active-drawing host))
        (when (or (%field-kind-p entity) (eq :acad_table (entity-handle-kind entity))) (push entity entities)))
      (dolist (entity (nreverse entities)) (%update-entity-fields host entity)))))

(defun %cmd-regen (host tokens)
  "REGEN, REGENALL: the fields show what they stand for now."
  (%regenerate-fields host 16)
  tokens)

(defun %cmd-updatefield (host tokens)
  "UPDATEFIELD: evaluates the fields of its selection."
  (multiple-value-bind (entities rest) (%command-selection host tokens)
    (dolist (entity entities) (%update-entity-fields host entity :demand t))
    rest))

(define-cador-command '("REGEN" "REGENALL") '%cmd-regen)
(define-cador-command "UPDATEFIELD" '%cmd-updatefield)
