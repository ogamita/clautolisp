;;;; linetype-files.lisp -- files of linetypes (.lin): Linetypes.Load, -LINETYPE, and the usual linetypes without a file.
;;;; Measured on 2027-01-01 in AutoCAD 2022 and BricsCAD V25: probes/sunset/probe-linetype-files.lsp, -2, -3 and -4.
;;;;
;;;; A linetype is two lines, "*NAME,description" and "A,dash,-gap,0 ...". Lines that begin with a semicolon are comments. A pattern that
;;;; ends with a comma goes on in the next line. ["TEXT",STYLE,S=scale,R=turn,X=x,Y=y] after a dash puts a text there, [SHAPE,file.shx,...]
;;;; a shape; A= is a turn in the world, U= one that keeps the text upright.

(in-package #:clautolisp.cador)

(defstruct (linetype-definition (:conc-name ltdef-)) name text pattern)

(defparameter *usual-linetypes*
  '((("BORDER" "BORDURE") 0.5 -0.25 0.5 -0.25 0 -0.25) (("CENTER" "AXES") 1.25 -0.25 0.25 -0.25) (("DASHDOT" "TIRETPT") 0.5 -0.25 0 -0.25)
    (("DASHED" "INTERROMPU") 0.5 -0.25) (("DIVIDE" "DIVISE") 0.5 -0.25 0 -0.25 0 -0.25) (("DOT" "POINTILLE") 0 -0.25)
    (("HIDDEN" "CACHE") 0.25 -0.125) (("PHANTOM" "FANTOME") 1.25 -0.25 0.25 -0.25 0.25 -0.25))
  "The names of the usual linetypes, those of the French AutoCAD too, and their dashes in inches. The ones with a 2 after the name are half as
long, those with X2 are twice.")

(defparameter *iso-linetypes*
  '((2 12 -3) (3 12 -18) (4 24 -3 0 -3) (5 24 -3 0 -3 0 -3) (6 24 -3 0 -3 0 -3 0 -3) (7 0 -3) (8 24 -3 6 -3) (9 24 -3 6 -3 6 -3) (10 12 -3 0 -3)
    (11 12 -3 12 -3 0 -3) (12 12 -3 0 -3 0 -3) (13 12 -3 12 -3 0 -3 0 -3) (14 12 -3 0 -3 0 -3 0 -3) (15 12 -3 12 -3 0 -3 0 -3 0 -3))
  "The numbers of the linetypes ACAD_ISO02W100 to ACAD_ISO15W100, and their dashes. A dot is 0.5 long on BricsCAD.")

(defparameter *shapes-for-linetypes* '(("TRACK1" . 130) ("ZIG" . 131) ("BOX" . 132) ("CIRC1" . 133) ("BAT" . 134) ("AMZIGZAG" . 135))
  "The numbers of the shapes in ltypeshp.shx, for when there is no such file.")

(defun %usual-linetype-definitions (metric)
  "The linetypes that the files of the products have, as far as they have neither texts nor shapes, in millimetres when METRIC."
  (let ((unit (if metric 25.4d0 1)))
    (flet ((definition (name dashes)
             (make-linetype-definition :name name :text (string-capitalize name) :pattern (mapcar #'%num dashes))))
      (append
       (loop for (names . dashes) in *usual-linetypes*
             append (loop for name in names
                          append (loop for (suffix factor) in '(("" 1) ("2" 1/2) ("X2" 2))
                                       ;; the small one of the centers is no half
                                       for real = (if (and (string= suffix "2") (string= "CENTER" (first names))) '(1.5 -0.25 0.25 -0.25) dashes)
                                       collect (definition (concatenate 'string name suffix)
                                                   (loop for dash in real collect (* unit factor (rational dash)))))))
       (loop for (number . dashes) in *iso-linetypes*
             append (loop for head in '("ACAD_ISO" "ISO")
                          for dot = (if (string= head "ISO") 1/2 0)
                          collect (definition (format nil "~A~2,'0DW100" head number)
                                      (loop for dash in dashes collect (if (eql 0 dash) dot dash)))))))))

;;; --- Reading ----------------------------------------------------------------------------------------

(defun %text-of-file (path)
  "(values TEXT FORMAT) of the file PATH, FORMAT being the encoding it was read with."
  (loop for format in '(:utf-8 :latin-1)
        for text = (ignore-errors (uiop:read-file-string path :external-format format))
        when text do (return (values text format))))

(defun %without-comment (line)
  (loop with quoted = nil
        for char across line for i from 0
        ;; a quote begins a text only after a bracket
        do (cond ((and (char= #\" char) (or quoted (and (plusp i) (char= #\[ (char line (1- i)))))) (setf quoted (not quoted)))
                 ((and (char= #\; char) (not quoted)) (return (subseq line 0 i))))
        finally (return line)))

(defun %linetypes-in-text (text bricscad)
  "The definitions of the linetypes that TEXT, that of a file, has, in their order. One without a pattern has NIL for it."
  (let ((lines (mapcar (lambda (line) (string-right-trim '(#\Return) line)) (%split-string-on #\Newline text))) (found '()))
    (flet ((trimmed (line) (string-trim '(#\Space #\Tab) line))
           (begins-p (line char) (and (string/= "" line) (char= char (char line 0)))))
      (loop while lines
            do (let ((line (pop lines)))
                 (when (begins-p line #\*)
                   (let* ((comma (position #\, line)) (pattern nil)
                          (text (if comma (subseq line (1+ comma)) "")) (text (if bricscad text (string-right-trim '(#\Space #\Tab) text))))
                     ;; BricsCAD takes a comment there for the pattern
                     (loop while (and lines (or (string= "" (trimmed (first lines))) (and (not bricscad) (begins-p (trimmed (first lines)) #\;))))
                           do (pop lines))
                     (when (and lines (not (begins-p (trimmed (first lines)) #\*)))
                       (setf pattern (trimmed (%without-comment (pop lines))))
                       (loop while (and (string/= "" pattern) (char= #\, (char pattern (1- (length pattern))))
                                        lines (string/= "" (trimmed (first lines))) (not (begins-p (trimmed (first lines)) #\*)))
                             do (setf pattern (concatenate 'string pattern (trimmed (%without-comment (pop lines)))))))
                     (push (make-linetype-definition :name (subseq line 1 comma) :text (subseq text 0 (min 47 (length text)))
                                                     :pattern (and pattern (string/= "" pattern) pattern))
                           found))))))
    (nreverse found)))

(defun %usual-linetype-file (path)
  "Whether the file PATH is one of the usual files of the products: :METRIC, :IMPERIAL or NIL."
  (let ((base (%file-base path)))
    (cond ((member base '("acadiso.lin" "iso.lin") :test #'string-equal) :metric)
          ((member base '("acad.lin" "default.lin") :test #'string-equal) :imperial))))

(defun %linetypes-of-file (path)
  "(values DEFINITIONS FOUND): what the file PATH has; FOUND is NIL when there is no such file, :USUAL for a usual file that is not there."
  (let* ((path (substitute #\/ #\\ path)) (file (and (string/= "" path) (%find-support-file (list path)))) (usual (%usual-linetype-file path)))
    (cond (file (values (%linetypes-in-text (or (%text-of-file file) "") (%bricscad-p)) t))
          (usual (values (%usual-linetype-definitions (eq :metric usual)) :usual)))))

(defun %files-of-usual-linetypes (host)
  "The names of the usual files for the units of the drawing, that of the product first."
  (let ((files (if (eql 0 (%sysvar-value host "MEASUREMENT" 0)) '("acad.lin" "default.lin") '("acadiso.lin" "iso.lin"))))
    (if (%bricscad-p) (reverse files) files)))

(defun %usual-linetype (host name)
  "The definition of the linetype NAME in the usual file, or NIL."
  (let ((file (or (loop for file in (%files-of-usual-linetypes host) when (%find-support-file (list file)) return file)
                  (first (%files-of-usual-linetypes host)))))
    (or (find name (%linetypes-of-file file) :key #'ltdef-name :test #'string-equal)
        (find name (%usual-linetype-definitions (eq :metric (%usual-linetype-file file))) :key #'ltdef-name :test #'string-equal))))

;;; --- Patterns ---------------------------------------------------------------------------------------

(defun %number-in-front (text)
  "(values NUMBER END): the number that TEXT begins with, after blanks; NIL when there is none."
  (let* ((start (or (position-if-not (lambda (c) (find c '(#\Space #\Tab))) text) (length text))) (i start) (digits 0) (end nil))
    (flet ((digits () (loop while (and (< i (length text)) (digit-char-p (char text i))) do (incf i) (incf digits)))
           (at (chars) (and (< i (length text)) (find (char text i) chars))))
      (when (at "+-") (incf i))
      (digits)
      (when (at ".") (incf i) (digits))
      (when (plusp digits)
        (setf end i)
        (when (at "eE")
          (incf i) (when (at "+-") (incf i))
          (let ((before digits)) (digits) (when (< before digits) (setf end i))))
        (let ((number (%parse-real-text (string-left-trim "+" (subseq text start end)))))
          (and number (values (%num number) end)))))))

(defun %items-of-pattern (text)
  "The parts of TEXT between the commas that are neither in quotes nor in brackets."
  (loop with quoted = nil and depth = 0 and start = 0 and items = '()
        for char across text for i from 0
        do (case char
             (#\" (when (or quoted (plusp depth) (= i start)) (setf quoted (not quoted))))
             (#\[ (unless quoted (incf depth)))
             (#\] (unless quoted (decf depth)))
             (#\, (unless (or quoted (plusp depth)) (push (subseq text start i) items) (setf start (1+ i)))))
        finally (return (nreverse (cons (subseq text start) items)))))

(defun %shape-in-file (file name)
  "The number of the shape NAME in the compiled FILE of shapes, or NIL."
  (let ((path (%find-support-file (if (find #\. file) (list file) (list (concatenate 'string file ".shx"))))))
    (if (null path)
        (and (string-equal "ltypeshp" (subseq (%file-base file) 0 (or (position #\. (%file-base file)) (length (%file-base file)))))
             (cdr (assoc name *shapes-for-linetypes* :test #'string-equal)))
        (ignore-errors
         (with-open-file (in path :element-type '(unsigned-byte 8))
           (let* ((bytes (make-array (file-length in) :element-type '(unsigned-byte 8))) (at 0))
             (read-sequence bytes in)
             (flet ((word () (prog1 (+ (aref bytes at) (* 256 (aref bytes (1+ at)))) (incf at 2))))
               ;; a line of text that ends with a byte 26, the first and the last number, how many, and for each its number and its length
               (setf at (+ 1 (position 26 bytes) 4))
               (let ((shapes (loop repeat (word) collect (let ((number (word))) (cons number (word))))))
                 (loop for (number . length) in shapes
                       for end = (or (position 0 bytes :start at) (+ at length))
                       when (string-equal name (map 'string #'code-char (subseq bytes at (min end (+ at length))))) do (return number)
                       do (incf at length))))))))))

(defun %style-of-shapes (host file)
  "The record of the style, without a name, for the FILE of shapes."
  (let ((file (if (find #\. file) file (concatenate 'string file ".shx"))))
    (or (loop for record being the hash-values of (or (gethash :style (drawing-tables (cador-active-drawing host))) (make-hash-table))
              when (and (equal "" (symbol-table-record-name record))
                        (string-equal file (or (%com-string (cdr (assoc 3 (symbol-table-record-data record)))) "")))
                return record)
        (cador-add-table-record
         host (make-symbol-table-record
               :kind :style :name ""
               :data (list (cons 0 "STYLE") (cons 2 "") (cons 70 1) (cons 40 0.0d0) (cons 41 1.0d0) (cons 50 0.0d0) (cons 71 0)
                           (cons 42 (if (eql 0 (%sysvar-value host "MEASUREMENT" 0)) 0.2d0 2.5d0)) (cons 3 file) (cons 4 "")))))))

(defun %inset-of-pattern (host item bricscad)
  "The groups of the text or the shape ITEM, [...], of a pattern. (values NIL REASON) when it is none."
  (flet ((bad (control &rest arguments) (return-from %inset-of-pattern (values nil (apply #'format nil control arguments)))))
    (let ((end (position #\] item :from-end t)))
      (unless end (bad "the bracket of ~A is not closed" item))
      (destructuring-bind (name &optional (style "") &rest options) (%items-of-pattern (subseq item 1 end))
        (let* ((text (and (< 1 (length name)) (char= #\" (char name 0)) (char= #\" (char name (1- (length name))))
                          (subseq name 1 (1- (length name)))))
               (number (if text 0 (%shape-in-file style name)))
               (record (cond (text (and (string/= "" style) (cador-find-table-record host :style style)))
                             (number (%style-of-shapes host style))))
               (flags (if text 2 4)) (scale 1.0d0) (turn 0.0d0) (x 0.0d0) (y 0.0d0))
          (unless number (bad "the shape ~A of ~A is not there" name style))
          (unless record (bad "the style ~A is not there" style))
          (dolist (option options)
            (let* ((option (string-trim " " option)) (key (and (< 1 (length option)) (char= #\= (char option 1)) (char-upcase (char option 0)))))
              (multiple-value-bind (value end) (and key (%number-in-front (subseq option 2)))
                (unless (and value (or bricscad (= end (length (subseq option 2))))) (bad "~A in a pattern" option))
                (case key
                  (#\S (setf scale value))
                  ((#\R #\A #\U) (setf turn (* value (/ pi 180))) (incf flags (case key (#\A 1) (#\U 8) (t 0))))
                  (#\X (setf x value))
                  (#\Y (setf y value))
                  (t (bad "~A in a pattern" option))))))
          (list* (cons 74 flags) (cons 75 number) (cons 340 (symbol-table-record-id record))
                 (cons 46 scale) (cons 50 turn) (cons 44 x) (cons 45 y)
                 (and text (list (cons 9 text)))))))))

(defun %linetype-pattern (host pattern operator)
  "The groups 73, 40, 49 ... of PATTERN, the numbers or the line of a file. (values NIL REASON) when the product does not take it."
  (let ((dashes '()) (loose '()) (bricscad (%bricscad-p)))         ; DASHES: (LENGTH . GROUPS) ..., the last one first
    (flet ((bad (control &rest arguments) (return-from %linetype-pattern (values nil (apply #'format nil control arguments))))
           (loose (control &rest arguments) (push (apply #'format nil control arguments) loose)))
      (if (listp pattern)
          (setf dashes (reverse (mapcar #'list pattern)))
          (let ((items (%items-of-pattern pattern)))
            (unless (string-equal "A" (string-trim '(#\Space #\Tab) (first items))) (bad "the pattern ~A does not begin with A," pattern))
            (unless (rest items) (bad "the pattern has no dashes"))
            (dolist (item (rest items))
              (let ((item (string-left-trim '(#\Space #\Tab) item)))
                (if (and (string/= "" item) (char= #\[ (char item 0)))
                    (multiple-value-bind (groups why) (%inset-of-pattern host item t)
                      (cond ((null groups) (bad "~A" why))
                            ((or (null dashes) (rest (first dashes))) (bad "a text or a shape without a dash before it"))
                            ((null (%inset-of-pattern host item nil)) (loose "~A" (nth-value 1 (%inset-of-pattern host item nil)))))
                      (setf (rest (first dashes)) groups))
                    (multiple-value-bind (number end) (%number-in-front item)
                      (unless (eql end (length item)) (loose "~S in the pattern is no number" item))
                      (push (list (or number 0.0d0)) dashes)))))))
      (let* ((all (reverse dashes)) (lengths (mapcar #'first all)))
        (cond ((null (rest all)) (loose "a pattern of one dash"))
              ((< 12 (length all)) (loose "a pattern of more than twelve dashes"))
              ((minusp (first lengths)) (loose "a pattern that begins with a gap"))
              ((every #'zerop lengths) (loose "a pattern of dots alone")))
        (when loose
          (clautolisp.autolisp-runtime:report-vendor-divergence
           "linetype-file" operator (format nil "~A, in a file of linetypes" (first (last loose))) "the linetype is refused" "it is loaded")
          (unless bricscad (bad "~A" (first (last loose)))))
        (let ((shown (subseq all 0 (min 12 (length all)))))
          (list* (cons 73 (length shown)) (cons 40 (reduce #'+ lengths :key #'abs :initial-value 0.0d0))
                 (loop for (length . groups) in shown collect (cons 49 length) append (or groups (list (cons 74 0))))))))))

(defun %linetype-groups (host definition operator)
  "The groups of the record of DEFINITION, or (values NIL REASON)."
  (let ((name (ltdef-name definition)))
    (cond ((or (string= "" name) (string/= name (string-trim '(#\Space #\Tab) name)) (funcall '%refused-record-name-p name))
           (values nil (format nil "~S is no name for a linetype" name)))
          ((null (ltdef-pattern definition)) (values nil (format nil "~A has no pattern" name)))
          (t (multiple-value-bind (groups why) (%linetype-pattern host (ltdef-pattern definition) operator)
               (if groups
                   (list* (cons 0 "LTYPE") (cons 2 name) (cons 70 0) (cons 3 (ltdef-text definition)) (cons 72 65) groups)
                   (values nil (format nil "~A: ~A" name why))))))))

(defun %plain-linetype-groups (name)
  "The record of a linetype of which nothing but the NAME is known."
  (list (cons 0 "LTYPE") (cons 2 name) (cons 70 0) (cons 3 "") (cons 72 65) (cons 73 0) (cons 40 0.0d0)))

(defun %put-linetype (host groups)
  "The record of a linetype with GROUPS, in the place of the one of its name. AutoCAD keeps the letters of that name."
  (let* ((old (cador-find-table-record host :ltype (%group groups 2)))
         (name (if (and old (not (%bricscad-p))) (symbol-table-record-name old) (%group groups 2))))
    (if old
        (setf (symbol-table-record-name old) name
              (symbol-table-record-data old)
              (append (%put-groups groups 2 name)
                      (remove-if-not #'xdata-cell-p (symbol-table-record-data old))))
        (cador-add-table-record host (make-symbol-table-record :kind :ltype :name name :data groups)))))

(defun %add-linetype-named (host name)
  "The name of the linetype NAME, which is added when the drawing has none: as in the usual file, or without dashes."
  (let ((record (or (cador-find-table-record host :ltype name)
                    (let ((usual (%usual-linetype host name)))
                      (%put-linetype host (or (and usual (%linetype-groups host usual "COMMAND")) (%plain-linetype-groups name)))))))
    (symbol-table-record-name record)))

(defun %definitions-named (definitions names found)
  "Those of DEFINITIONS that NAMES, with commas between them and with wildcards, take. In a usual file that is not there, FOUND being :USUAL,
a name that is not known is taken without its dashes."
  (let ((names (%split-string-on #\, names)))
    (or (remove-if-not (lambda (definition) (some (lambda (name) (simple-wildcard-match-p (ltdef-name definition) name)) names)) definitions)
        (and (eq found :usual)
             (loop for name in names
                   unless (or (string= "" name) (clautolisp.autolisp-runtime:wildcard-pattern-p name) (funcall '%refused-record-name-p name))
                     collect (make-linetype-definition :name name :text "" :pattern :unknown))))))

(defun %groups-of-definition (host definition operator)
  (if (eq :unknown (ltdef-pattern definition))
      (%plain-linetype-groups (ltdef-name definition))
      (%linetype-groups host definition operator)))

;;; --- Linetypes.Load ---------------------------------------------------------------------------------

(defun %linetypes-load (host args)
  "Linetypes.Load(Name, File): the linetypes of the file that Name takes; it may have wildcards and commas. One that the drawing has already is an
error, after which AutoCAD loads the others; one that cannot be read ends it."
  (destructuring-bind (&optional names file &rest more) (mapcar #'%com-string args)
    (unless (and names file (null more)) (%automation-error "Automation Error. Load: a name and a file of linetypes are needed"))
    (multiple-value-bind (definitions found) (%linetypes-of-file file)
      (unless found (%automation-error "Automation Error. Load: there is no file ~A" file))
      (let ((chosen (%definitions-named definitions names found)) (there nil))
        (unless chosen (%automation-error "Automation Error. Load: ~A has no linetype ~A" file names))
        (loop for (definition . others) on chosen
              do (if (cador-find-table-record host :ltype (ltdef-name definition))
                     (progn (setf there (ltdef-name definition))
                            (when others
                              (clautolisp.autolisp-runtime:report-vendor-divergence
                               "linetype-file" "vlax-invoke-method" (format nil "Linetypes.Load of several, of which ~A is in the drawing" there)
                               "the others are loaded" "the ones after it are not"))
                            (when (%bricscad-p) (return)))
                     (multiple-value-bind (groups why) (%groups-of-definition host definition "vlax-invoke-method")
                       (unless groups (%automation-error "Automation Error. Load: ~A" why))
                       (%put-linetype host groups))))
        (when there (%automation-error "Automation Error. Load: the linetype ~A is there already" there))
        nil))))

;;; --- -LINETYPE --------------------------------------------------------------------------------------

(defun %linetype-file-name (host token)
  "The name of the file that TOKEN is for -LINETYPE: RETURN is the usual one."
  (let ((name (if (string= "" token) (first (%files-of-usual-linetypes host)) token)))
    (if (find #\. (%file-base (substitute #\/ #\\ name))) name (concatenate 'string name ".lin"))))

(defun %answer-linetype-file (host)
  "(values NAME DEFINITIONS FOUND) of the file that is answered."
  (let ((name (%linetype-file-name host (%answer-line host))))
    (multiple-value-bind (definitions found) (%linetypes-of-file name) (values name definitions found))))

(defun %load-linetypes (host)
  "The option Load: names, a file, and whether to take again each one that the drawing has, which RETURN means."
  (let ((names (%answer-line host)))
    (multiple-value-bind (file definitions found) (%answer-linetype-file host)
      (let ((chosen (%definitions-named definitions names found)))
        (cond ((null found) (%command-notice host "there is no file of linetypes ~A" file))
              ((null chosen) (%command-notice host "the linetype ~A is not in ~A" names file)))
        (dolist (definition chosen)
          (let ((there (cador-find-table-record host :ltype (ltdef-name definition))))
            (multiple-value-bind (groups why) (%groups-of-definition host definition "COMMAND")
              (cond ((null groups)
                     (%command-notice host "~A" why)
                     ;; AutoCAD stops there
                     (unless (%command-bricscad-p) (return)))
                    ((or (null there) (<= 3 (%sysvar-value host "EXPERT" 0)) (%answer-yes-p t)) (%put-linetype host groups))))))))))

(defun %set-linetype (host)
  "The option Set: a linetype; RETURN changes nothing. BricsCAD loads one that the drawing has not from the usual file."
  (loop
    (let* ((name (%answer-line host))
           (record (or (cador-find-table-record host :ltype name)
                       (and (%command-bricscad-p) (string/= "" name) (%usual-linetype host name)
                            (cador-find-table-record host :ltype (%add-linetype-named host name))))))
      (cond ((string= "" name) (return))
            ((or record (member name '("BYLAYER" "BYBLOCK") :test #'string-equal))
             (cador-set-sysvar host "CELTYPE" (if record (symbol-table-record-name record) name))
             (return))
            (t (%note-refused-input "the linetype ~A, which is not loaded, for -LINETYPE" name)
               (when (%command-bricscad-p) (return)))))))

(defun %list-linetypes (host)
  (multiple-value-bind (file definitions found) (%answer-linetype-file host)
    (if found
        (dolist (definition definitions) (%command-notice host "~A  ~A" (ltdef-name definition) (ltdef-text definition)))
        (%command-notice host "there is no file of linetypes ~A" file))))

(defun %create-linetype (host)
  "The option Create: (FILE NAME TEXT PATTERN), what is to be written in a file, or NIL. Nothing is loaded."
  (let ((name (%answer-line host)))
    (unless (string= "" name)
      (multiple-value-bind (file definitions found) (%answer-linetype-file host)
        (when (or (not (eq t found)) (not (find name definitions :key #'ltdef-name :test #'string-equal))
                  (<= 3 (%sysvar-value host "EXPERT" 0)) (%answer-yes-p nil))
          (let ((text (%answer-line host)))
            (loop
              (let ((pattern (%answer-line host)))
                (when (string= "" pattern) (return nil))
                (when (and (every (lambda (item) (eql (length item) (nth-value 1 (%number-in-front item)))) (%items-of-pattern pattern))
                           (%linetype-pattern host (concatenate 'string "A," pattern) "COMMAND"))
                  (return (list file name text (concatenate 'string "A," pattern))))
                (%note-refused-input "the pattern ~A, for -LINETYPE" pattern)))))))))

(defun %write-linetype (file name text pattern)
  "Put the linetype NAME in FILE, in the place of one of that name or at the end."
  (let ((path (or (%find-support-file (list (substitute #\/ #\\ file))) (uiop:parse-native-namestring (substitute #\/ #\\ file)))))
    (multiple-value-bind (old format) (and (uiop:file-exists-p path) (%text-of-file path))
      (let* ((return-p (and old (find #\Return old))) (lines (and old (mapcar (lambda (line) (string-right-trim '(#\Return) line)) (%split-string-on #\Newline old))))
             (new (list (format nil "*~A,~A" name text) pattern)) (head (concatenate 'string "*" name))
             (at (position-if (lambda (line) (string-equal head (string-right-trim " " (subseq line 0 (or (position #\, line) (length line)))))) lines)))
        (when (equal "" (first (last lines))) (setf lines (butlast lines)))
        (setf lines (if at
                        (let ((end (or (position-if (lambda (line) (and (string/= "" line) (find (char line 0) "*;"))) lines :start (1+ at)) (length lines))))
                          (append (subseq lines 0 at) new (subseq lines end)))
                        (append lines new)))
        (with-open-file (out path :direction :output :if-exists :supersede :if-does-not-exist :create :external-format (or format :utf-8))
          (dolist (line lines)
            (write-string line out) (when return-p (write-char #\Return out)) (write-char #\Newline out)))))))

(defun %cmd-linetype (host tokens)
  "LINETYPE and -LINETYPE: ?, which lists a file, Create, Load and Set, until RETURN."
  (let ((*answers* tokens) (new '()))
    (catch 'no-more-answers
      (loop
        (case (nth-value 1 (%answer '() '(:list "?") '(:create "c" "create") '(:load "l" "load") '(:set "s" "set")))
          (:list (%list-linetypes host))
          (:create (let ((linetype (%create-linetype host))) (when linetype (push linetype new))))
          (:load (%load-linetypes host))
          (:set (%set-linetype host))
          (t (return)))))
    ;; once, though a command that is given in parts runs again for each
    (unless (%input-ended-early-p)
      (loop for (file . linetype) in (reverse new)
            do (handler-case (apply #'%write-linetype file linetype)
                 (error () (%command-notice host "the file ~A cannot be written" file)))))
    *answers*))

(define-cador-command '("LINETYPE" "-LINETYPE") '%cmd-linetype)
