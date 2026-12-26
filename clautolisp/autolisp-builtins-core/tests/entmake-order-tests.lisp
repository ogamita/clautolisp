(in-package #:clautolisp.autolisp-builtins-core.tests)

(in-suite autolisp-builtins-core-suite)

;;;; entmake-subclass-group-order: a group an ancestor subclass requires,
;;;; put after the family's own subclass marker while the ancestor's marker
;;;; came first, makes ENTMAKE / ENTMAKEX fail. BricsCAD V27 fr_FR
;;;; (2026-12-13) and AutoCAD 2022 / BricsCAD V25 / V26 (2026-11-16):
;;;; ARC refused under BricsCAD only, ATTDEF / ATTRIB under every dialect.
;;;; Runs on the cador mock host (%INSTALL-CADOR-AND-CORE, builtin-tests.lisp).

(defun %entmake-order (dialect data-source)
  "CREATED or REJECTED for the ENTMAKEX of DATA-SOURCE (a quoted list) under
DIALECT, with the ERRNO it left: (STATUS ERRNO)."
  (reset-autolisp-symbol-table)
  ;; A value+ERRNO catalogue of ENTMAKEX across dialects; the ERRNO-setvar notice
  ;; stays advisory so --strict (whose default mode is :error since the section-7
  ;; rework, clautolisp 2.5.324) yields the outcome rather than escalating here.
  (let ((value (let ((*error-output* (make-broadcast-stream))
                     (clautolisp.autolisp-runtime:*portability-advisory-only* t))
                 (run-autolisp-string
                  (format nil "(setvar \"ERRNO\" 0) (setq e (entmakex '~A)) (list (if (= (type e) 'ENAME) 1 0) (getvar \"ERRNO\"))"
                          data-source)
                  :setup-fn #'%install-cador-and-core
                  :dialect (clautolisp.autolisp-reader:find-autolisp-dialect dialect)))))
    (if (and (consp value) (integerp (first value)))
        (list (if (eql 1 (first value)) :created :rejected) (second value))
        (list :error value))))

(defparameter +entmake-order-cases+
  ;; (NAME DATA AUTOCAD BRICSCAD) -- :created / :rejected, as measured
  '(("arc ordered"
     "((0 . \"ARC\") (100 . \"AcDbEntity\") (100 . \"AcDbCircle\") (10 4.0 3.0 0.0) (40 . 2.0) (100 . \"AcDbArc\") (50 . 0.0) (51 . 1.5))"
     :created :created)
    ("arc markers first"
     "((0 . \"ARC\") (100 . \"AcDbEntity\") (100 . \"AcDbCircle\") (100 . \"AcDbArc\") (10 4.0 3.0 0.0) (40 . 2.0) (50 . 0.0) (51 . 1.5))"
     :created :rejected)
    ("arc 40 after AcDbArc"
     "((0 . \"ARC\") (100 . \"AcDbEntity\") (100 . \"AcDbCircle\") (10 4.0 3.0 0.0) (100 . \"AcDbArc\") (40 . 2.0) (50 . 0.0) (51 . 1.5))"
     nil :rejected)
    ("arc no markers"
     "((0 . \"ARC\") (10 4.0 3.0 0.0) (40 . 2.0) (50 . 0.0) (51 . 1.5))"
     :created :created)
    ("arc groups before any marker"
     "((0 . \"ARC\") (10 4.0 3.0 0.0) (40 . 2.0) (50 . 0.0) (51 . 1.5) (100 . \"AcDbEntity\") (100 . \"AcDbCircle\") (100 . \"AcDbArc\"))"
     :created :created)
    ("arc 50 51 early, AcDbArc last"
     "((0 . \"ARC\") (100 . \"AcDbEntity\") (100 . \"AcDbCircle\") (10 4.0 3.0 0.0) (40 . 2.0) (50 . 0.0) (51 . 1.5) (100 . \"AcDbArc\"))"
     :created :created)
    ("arc optional 39 210 8 after AcDbArc"
     "((0 . \"ARC\") (100 . \"AcDbEntity\") (100 . \"AcDbCircle\") (10 4.0 3.0 0.0) (40 . 2.0) (100 . \"AcDbArc\") (50 . 0.0) (51 . 1.5) (39 . 1.0) (210 0.0 0.0 1.0) (8 . \"0\"))"
     nil :created)
    ("arc only the AcDbArc marker"
     "((0 . \"ARC\") (100 . \"AcDbEntity\") (100 . \"AcDbArc\") (10 4.0 3.0 0.0) (40 . 2.0) (50 . 0.0) (51 . 1.5))"
     nil :created)
    ("arc AcDbArc before AcDbCircle"
     "((0 . \"ARC\") (100 . \"AcDbEntity\") (100 . \"AcDbArc\") (50 . 0.0) (51 . 1.5) (100 . \"AcDbCircle\") (10 4.0 3.0 0.0) (40 . 2.0))"
     nil :created)
    ("arc Circle, Arc, Circle again, then groups"
     "((0 . \"ARC\") (100 . \"AcDbEntity\") (100 . \"AcDbCircle\") (100 . \"AcDbArc\") (100 . \"AcDbCircle\") (10 4.0 3.0 0.0) (40 . 2.0) (50 . 0.0) (51 . 1.5))"
     nil :rejected)
    ("attdef ordered"
     "((0 . \"ATTDEF\") (100 . \"AcDbEntity\") (100 . \"AcDbText\") (10 1.0 1.0 0.0) (40 . 0.2) (1 . \"V\") (100 . \"AcDbAttributeDefinition\") (3 . \"prompt\") (2 . \"TAG\") (70 . 0))"
     :created :created)
    ("attdef markers first"
     "((0 . \"ATTDEF\") (100 . \"AcDbEntity\") (100 . \"AcDbText\") (100 . \"AcDbAttributeDefinition\") (10 1.0 1.0 0.0) (40 . 0.2) (1 . \"V\") (3 . \"prompt\") (2 . \"TAG\") (70 . 0))"
     :rejected :rejected)
    ("attdef 1 after AcDbAttributeDefinition"
     "((0 . \"ATTDEF\") (100 . \"AcDbEntity\") (100 . \"AcDbText\") (10 1.0 1.0 0.0) (40 . 0.2) (100 . \"AcDbAttributeDefinition\") (1 . \"V\") (3 . \"prompt\") (2 . \"TAG\") (70 . 0))"
     nil :rejected)
    ("attdef optional 7 41 72 after AcDbAttributeDefinition"
     "((0 . \"ATTDEF\") (100 . \"AcDbEntity\") (100 . \"AcDbText\") (10 1.0 1.0 0.0) (40 . 0.2) (1 . \"V\") (100 . \"AcDbAttributeDefinition\") (3 . \"prompt\") (2 . \"TAG\") (70 . 0) (7 . \"Standard\") (41 . 1.0) (72 . 0))"
     nil :created)
    ("attdef 3 2 70 early"
     "((0 . \"ATTDEF\") (100 . \"AcDbEntity\") (100 . \"AcDbText\") (10 1.0 1.0 0.0) (40 . 0.2) (1 . \"V\") (3 . \"prompt\") (2 . \"TAG\") (70 . 0) (100 . \"AcDbAttributeDefinition\"))"
     nil :created)
    ("line 62 after AcDbLine"
     "((0 . \"LINE\") (100 . \"AcDbEntity\") (100 . \"AcDbLine\") (10 0.0 0.0 0.0) (11 1.0 0.0 0.0) (62 . 1))"
     :created :created)))

(test entmake-refuses-ancestor-groups-after-the-family-marker
  (dolist (case +entmake-order-cases+)
    (destructuring-bind (name data autocad bricscad) case
      (dolist (dialect '(:bricscad-v25 :bricscad-v27))
        (let ((got (%entmake-order dialect data)))
          (is (eq bricscad (first got)) "~S ~A: ~S" dialect name got)
          ;; BricsCAD leaves ERRNO alone on a refused ENTMAKE
          (when (eq :rejected (first got))
            (is (eql 0 (second got)) "~S ~A ERRNO ~S" dialect name got))))
      (when autocad
        (dolist (dialect '(:autocad-2022 :strict))
          (let ((got (%entmake-order dialect data)))
            (is (eq autocad (first got)) "~S ~A: ~S" dialect name got)))))))
