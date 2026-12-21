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
  (let ((value (let ((*error-output* (make-broadcast-stream)))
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
     :rejected :rejected)
    ("attdef optional 7 41 72 after AcDbAttributeDefinition"
     "((0 . \"ATTDEF\") (100 . \"AcDbEntity\") (100 . \"AcDbText\") (10 1.0 1.0 0.0) (40 . 0.2) (1 . \"V\") (100 . \"AcDbAttributeDefinition\") (3 . \"prompt\") (2 . \"TAG\") (70 . 0) (7 . \"Standard\") (41 . 1.0) (72 . 0))"
     :rejected :created)
    ("attdef 3 2 70 early"
     "((0 . \"ATTDEF\") (100 . \"AcDbEntity\") (100 . \"AcDbText\") (10 1.0 1.0 0.0) (40 . 0.2) (1 . \"V\") (3 . \"prompt\") (2 . \"TAG\") (70 . 0) (100 . \"AcDbAttributeDefinition\"))"
     :rejected :created)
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

;;;; AutoCAD 2022 (accoreconsole, 2026-12-21): the ERRNO of each refused
;;;; ATTDEF / ATTRIB ordering; BricsCAD V27 creates all but the first two.
(defparameter +autocad-attribute-order-errno-cases+
  '(("attdef 10 after AcDbAttributeDefinition"
     "((0 . \"ATTDEF\") (100 . \"AcDbEntity\") (100 . \"AcDbText\") (40 . 0.2) (1 . \"V\") (100 . \"AcDbAttributeDefinition\") (10 1.0 1.0 0.0) (3 . \"p\") (2 . \"TAG\") (70 . 0))"
     1048)
    ("attrib 40 after AcDbAttribute"
     "((0 . \"ATTRIB\") (100 . \"AcDbEntity\") (100 . \"AcDbText\") (10 1.0 1.0 0.0) (1 . \"V\") (100 . \"AcDbAttribute\") (40 . 0.2) (2 . \"TAG\") (70 . 0))"
     1048)
    ("attdef no 40"
     "((0 . \"ATTDEF\") (10 1.0 1.0 0.0) (1 . \"V\") (3 . \"p\") (2 . \"TAG\") (70 . 0))"
     1048)
    ("attdef 50 after AcDbAttributeDefinition"
     "((0 . \"ATTDEF\") (100 . \"AcDbEntity\") (100 . \"AcDbText\") (10 1.0 1.0 0.0) (40 . 0.2) (1 . \"V\") (100 . \"AcDbAttributeDefinition\") (3 . \"p\") (2 . \"TAG\") (70 . 0) (50 . 0.5))"
     1051)
    ("attdef 73 after AcDbAttributeDefinition"
     "((0 . \"ATTDEF\") (100 . \"AcDbEntity\") (100 . \"AcDbText\") (10 1.0 1.0 0.0) (40 . 0.2) (1 . \"V\") (100 . \"AcDbAttributeDefinition\") (3 . \"p\") (2 . \"TAG\") (70 . 0) (73 . 0))"
     nil)
    ("attdef only the AcDbAttributeDefinition marker"
     "((0 . \"ATTDEF\") (100 . \"AcDbEntity\") (100 . \"AcDbAttributeDefinition\") (10 1.0 1.0 0.0) (40 . 0.2) (1 . \"V\") (3 . \"p\") (2 . \"TAG\") (70 . 0))"
     1206)
    ("attdef no markers"
     "((0 . \"ATTDEF\") (10 1.0 1.0 0.0) (40 . 0.2) (1 . \"V\") (3 . \"p\") (2 . \"TAG\") (70 . 0))"
     nil)))

(test entmake-autocad-attribute-order-errno-as-measured
  (dolist (case +autocad-attribute-order-errno-cases+)
    (destructuring-bind (name data errno) case
      (let ((got (%entmake-order :autocad-2022 data)))
        (if errno
            (is (equal (list :rejected errno) got) "autocad-2022 ~A: ~S" name got)
            (is (eq :created (first got)) "autocad-2022 ~A: ~S" name got)))
      (unless (member name '("attdef 10 after AcDbAttributeDefinition"
                             "attrib 40 after AcDbAttribute" "attdef no 40")
                      :test #'string=)
        (is (eq :created (first (%entmake-order :bricscad-v27 data)))
            "bricscad-v27 ~A" name)))))

;;;; AutoCAD 2022 (accoreconsole fr, trm-probe / trm2-probe, 2026-12-21): a
;;;; symbol-table record needs both subclass markers, then its 2 and 70;
;;;; BricsCAD makes every one of these but the BLOCK_RECORD row (tr-probe).
(defparameter +autocad-table-record-errno-cases+
  '(("layer without markers" "((0 . \"LAYER\") (2 . \"TMXA\") (70 . 0))" 1206)
    ("layer with the generic marker only"
     "((0 . \"LAYER\") (100 . \"AcDbSymbolTableRecord\") (2 . \"TMXB\") (70 . 0))" 1206)
    ("layer without its 70"
     "((0 . \"LAYER\") (100 . \"AcDbSymbolTableRecord\") (100 . \"AcDbLayerTableRecord\") (2 . \"TMXC\"))" 1052)
    ("layer named before its markers"
     "((0 . \"LAYER\") (2 . \"TMXD\") (70 . 0) (100 . \"AcDbSymbolTableRecord\") (100 . \"AcDbLayerTableRecord\"))" 1052)
    ("layer of an unknown linetype"
     "((0 . \"LAYER\") (100 . \"AcDbSymbolTableRecord\") (100 . \"AcDbLayerTableRecord\") (2 . \"TMXE\") (70 . 0) (6 . \"NOSUCHLTYPE\"))" 1173)
    ("the layer 0 again"
     "((0 . \"LAYER\") (100 . \"AcDbSymbolTableRecord\") (100 . \"AcDbLayerTableRecord\") (2 . \"0\") (70 . 0))" 1095)
    ("a block record row"
     "((0 . \"BLOCK_RECORD\") (100 . \"AcDbSymbolTableRecord\") (100 . \"AcDbBlockTableRecord\") (2 . \"TMXF\") (70 . 0))" 1047)
    ("a marked layer"
     "((0 . \"LAYER\") (100 . \"AcDbSymbolTableRecord\") (100 . \"AcDbLayerTableRecord\") (2 . \"TMXG\") (70 . 0) (62 . 3) (6 . \"Continuous\"))" nil)))

(test entmake-autocad-table-record-errno-as-measured
  (dolist (case +autocad-table-record-errno-cases+)
    (destructuring-bind (name data errno) case
      (let ((got (%entmake-order :autocad-2022 data)))
        (if errno
            (is (equal (list :rejected errno) got) "autocad-2022 ~A: ~S" name got)
            ;; ENTMAKEX returns the record's ename, ERRNO 0
            (is (equal '(:created 0) got) "autocad-2022 ~A: ~S" name got))))))

;;;; autocad-errno-cleared-by-successful-calls: what a successful call, or an
;;;; error VL-CATCH-ALL-APPLY catches, does to an ERRNO of 47 (a refused
;;;; ENTMAKE), on AutoCAD 2022 (errkeep / errkeep2 / errkeep3 probes,
;;;; 2026-12-21).
(defun %errno-after (dialect form)
  (reset-autolisp-symbol-table)
  (let ((*error-output* (make-broadcast-stream)))
    (run-autolisp-string
     (format nil "(setvar \"ERRNO\" 0) (entmake '((0 . \"LINE\") (10 0.0 0.0 0.0))) (vl-catch-all-apply (function (lambda () ~A)) nil) (getvar \"ERRNO\")"
             form)
     :setup-fn #'%install-cador-and-core
     :dialect (clautolisp.autolisp-reader:find-autolisp-dialect dialect))))

(defparameter +autocad-errno-after-cases+
  '(("(tblobjname \"LAYER\" \"0\")" 47)
    ("(entget (tblobjname \"LAYER\" \"0\"))" 47)
    ("(handent (cdr (assoc 5 (entget (tblobjname \"LAYER\" \"0\")))))" 47)
    ("(tblsearch \"LAYER\" \"0\")" 0)
    ("(tblsearch \"LAYER\" \"NOSUCHLAYERQQ\")" 0)
    ("(tblnext \"LAYER\" T)" 0)
    ("(regapp \"ERRNOAPPQQ\")" 0)
    ("(car 1)" 47)
    ("(/ 1 0)" 47)
    ("(exit)" 47)
    ("(error \"x\")" 47)
    ("(errno-no-such-function 1)" 47)
    ;; ee4 / ee5 probes, 2026-12-21: an empty drawing's ENTLAST 10 and ENTNEXT
    ;; 8, a file miss keeps ERRNO, a REGAPP of a registered name 83
    ("(entlast)" 10)
    ("(entnext)" 8)
    ("(findfile \"errno-no-such-file-qq.lsp\")" 47)
    ("(open \"/errno-no-such-dir-qq/x.txt\" \"r\")" 47)
    ("(progn (regapp \"ERRNODUPQQ\") (regapp \"ERRNODUPQQ\"))" 83)))

(test caught-errors-and-successes-leave-errno-as-autocad-does
  (dolist (case +autocad-errno-after-cases+)
    (destructuring-bind (form errno) case
      (is (eql errno (%errno-after :autocad-2022 form)) "autocad-2022 ~A" form))))
