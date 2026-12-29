;;;; export-tests.lisp -- -EXPORT to PDF files. The values are those of the core console of AutoCAD 2022, 2026-12-29
;;;; (probes/sunset/export-command.scr).

(in-package #:clautolisp.autolisp-builtins-core.tests)

(in-suite autolisp-builtins-core-suite)

(defun %pages-written (path)
  "For each page of a PDF file of -PLOT or -EXPORT: (WIDTH HEIGHT TURN LINE), LINE the first line that is drawn on it, as X0 Y0 X1 Y1
in whole points."
  (let ((page nil) (last nil) (pages '()))
    (flet ((numbers (text) (mapcar (lambda (word) (round (read-from-string word))) (uiop:split-string text :separator " "))))
      (dolist (line (uiop:read-file-lines path :external-format :latin-1) (nreverse pages))
        (let ((media (search "/MediaBox [0 0 " line)))
          (cond (media
                 (let ((end (position #\] line :start media)) (turn (search "/Rotate " line)))
                   (setf page (append (numbers (subseq line (+ media 15) end))
                                      (list (parse-integer line :start (+ turn 8) :junk-allowed t))))
                   (push page pages)))
                ;; after the lines of the clip, which begin before any width of a pen
                ((and page (uiop:string-suffix-p line " d")) (setf last :pen))
                ((and (member last '(:pen)) (uiop:string-suffix-p line " m")) (setf last line))
                ((and (stringp last) (uiop:string-suffix-p line " l"))
                 (flet ((place (text) (numbers (subseq text 0 (- (length text) 2)))))
                   (setf (first pages) (append page (list (append (place last) (place line)))) page nil last nil)))))))))

(defun %exports (source &key (dialect :autocad-2022) (there nil))
  "Values: the pages of the file that SOURCE writes, or :NONE; what SOURCE gives. In SOURCE pdf is the name of the file, line and
circle are drawn already; THERE: an empty file has the name already. The model has the plot settings of AutoCAD's drawing in inches."
  (uiop:with-temporary-file (:pathname path :type "pdf")
    (unless there (delete-file path))
    (let ((value (%dialect-print dialect (format nil "(progn (setvar \"CMDECHO\" 0) (setvar \"OSMODE\" 0) (setq pdf ~S)
  (entmake '((0 . \"LINE\") (10 0.0 0.0 0.0) (11 100.0 50.0 0.0))) (entmake '((0 . \"CIRCLE\") (10 50.0 25.0 0.0) (40 . 20.0)))
  (setvar \"MEASUREMENT\" 0)
  (setq m (dictsearch (cdr (assoc -1 (dictsearch (namedobjdict) \"ACAD_LAYOUT\"))) \"Model\"))
  (foreach g '((2 . \"none_device\") (4 . \"ANSI_A_(8.50_x_11.00_Inches)\") (46 . 0.0) (47 . 0.0) (142 . 1.0) (143 . 2.5849) (72 . 0) (73 . 1) (74 . 0) (75 . 0))
    (setq m (subst g (assoc (car g) m) m)))
  (setq m (cons (car m) (subst '(70 . 11952) (assoc 70 (cdr m)) (cdr m)))) (entmod m)
  (defun vars () (mapcar 'getvar '(\"EXPORTEPLOTFORMAT\" \"EXPORTMODELSPACE\" \"EXPORTPAPERSPACE\" \"EXPORTPAGESETUP\")))
  (defun saved (paper area scale off)
    (command \"_.-PLOT\" \"_Y\" \"Model\" \"DWG To PDF.pc3\" paper \"_M\" \"_P\" \"_N\" area scale off \"_Y\" \"monochrome.ctb\" \"_Y\" \"_A\"
             pdf \"_Y\" \"_N\"))
  ~A)" (%lisp-path path) source))))
      (values (cond ((not (probe-file path)) :none) ((zerop (with-open-file (in path) (file-length in))) :empty) (t (%pages-written path)))
              value))))

(defun %exports-as (cases)
  "CASES are lists (SOURCE PAGES VALUE); every number of PAGES may be off by one."
  (loop for (source pages value) in cases
        do (multiple-value-bind (written gives) (%exports source)
             (is (tree-equal pages written :test (lambda (a b) (or (eql a b) (and (integerp a) (integerp b) (<= (abs (- a b)) 1)))))
                 "~A~%wrote ~S, not ~S" source written pages)
             (when value (is (string= value gives) "~A~%gave ~A, not ~A" source gives value)))))

(test export-writes-the-model
  (%exports-as
   '(("(progn (command \"_.-EXPORT\" \"_P\" \"_E\" \"_N\" pdf) (vars))" ((612 792 270 (14 744 362 48))) "(0 1 0 0)")
     ;; the default of the area is the last one
     ("(progn (setvar \"EXPORTMODELSPACE\" 1) (command \"_.-EXPORT\" \"_P\" \"\" \"\" pdf) (vars))" ((612 792 270 (14 744 362 48))) "(0 1 0 0)")
     ;; the details
     ("(progn (command \"_.-EXPORT\" \"_P\" \"_E\" \"_Y\" \"ISO A4 (210.00 x 297.00 MM)\" \"_M\" \"_P\" \"1=2\" \"_Y\" \"monochrome.ctb\" \"_N\" pdf) (vars))"
      ((595 842 0 (14 48 156 119))) "(0 1 0 1)")
     ;; those of the layout, without questions: its paper too
     ("(progn (saved \"ISO A4 (210.00 x 297.00 MM)\" \"_L\" \"1:2\" \"10,20\") (vl-file-delete pdf) (command \"_.-EXPORT\" \"_P\" \"_E\" \"_N\" pdf) (vars))"
      ((595 842 0 (42 105 184 176))) "(0 1 0 0)")
     ;; whatever is not Yes is No
     ("(progn (command \"_.-EXPORT\" \"_P\" \"_E\" \"FOO\" pdf) (vars))" ((612 792 270 (14 744 362 48))) "(0 1 0 0)")
     ;; the other questions refuse it, and the command ends
     ("(progn (command \"_.-EXPORT\" \"FOO\" \"_P\" \"_E\" \"_N\" pdf) (vars))" :none "(2 0 0 0)")
     ("(progn (command \"_.-EXPORT\" \"_P\" \"_E\" \"_Y\" \"\" \"FOO\" \"\" \"\" \"\" \"\" \"\" pdf) (vars))" :none "(2 0 0 0)")
     ;; dwfX is proposed first, and is not written here
     ("(progn (command \"_.-EXPORT\" \"\" \"_E\" \"_N\" pdf) (vars))" :none "(2 1 0 0)"))))

(test export-asks-before-it-replaces-a-file
  (flet ((written (answer)
           (%exports (format nil "(command \"_.-EXPORT\" \"_P\" \"_E\" \"_N\" pdf ~S)" answer) :there t)))
    (is (eq :empty (written "_N")))
    (is (eq :empty (written "")))
    (is (= 1 (length (written "_Y"))))))

(test export-writes-the-layouts
  (flet ((written (source) (multiple-value-bind (pages value) (%exports source) (list (if (listp pages) (length pages) pages) value))))
    ;; a layout that was never shown is left out
    (is (equal '(1 "(\"Layout1\" (0 0 1 0))")
               (written "(progn (setvar \"CTAB\" \"Layout1\") (command \"_.-EXPORT\" \"_P\" \"_A\" pdf) (list (getvar \"CTAB\") (vars)))")))
    ;; the last one stays the current one
    (is (equal '(2 "(\"Layout2\" (0 0 1 0))")
               (written "(progn (setvar \"CTAB\" \"Layout2\") (setvar \"CTAB\" \"Layout1\") (command \"_.-EXPORT\" \"_P\" \"_A\" pdf)
                           (list (getvar \"CTAB\") (vars)))")))
    ;; RETURN is the current one, even when all are proposed
    (is (equal '(1 "(\"Layout1\" (0 0 0 0))")
               (written "(progn (setvar \"EXPORTPAPERSPACE\" 1) (setvar \"CTAB\" \"Layout2\") (setvar \"CTAB\" \"Layout1\")
                           (command \"_.-EXPORT\" \"_P\" \"\" \"_N\" pdf) (list (getvar \"CTAB\") (vars)))")))))

(test export-is-a-command-of-autocad
  (is (eq :none (%exports "(command \"_.-EXPORT\" \"_P\" \"_E\" \"_N\" pdf)" :dialect :bricscad-v25))))
