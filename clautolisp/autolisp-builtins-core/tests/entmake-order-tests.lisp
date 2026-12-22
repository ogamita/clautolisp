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

;;; --- probe-catalogue-gaps.lsp and -2.lsp, 2026-12-22 -----------------

(defun %gap-value (dialect form)
  "FORM's value in an empty cador drawing, :ERROR when it signals."
  (reset-autolisp-symbol-table)
  (let ((*error-output* (make-broadcast-stream)))
    (handler-case
        (let ((value (run-autolisp-string
                      form :setup-fn #'%install-cador-and-core
                      :dialect (clautolisp.autolisp-reader:find-autolisp-dialect dialect))))
          (if (typep value 'clautolisp.autolisp-runtime:autolisp-string)
              (clautolisp.autolisp-runtime:autolisp-string-value value)
              value))
      (clautolisp.autolisp-runtime:autolisp-runtime-error () :error))))

(defparameter +refused-entity-cases+
  ;; (DATA AUTOCAD-ERRNO BRICSCAD-CREATES-P); NIL ERRNO: AutoCAD creates it
  '(("(0 . \"RAY\") (10 0.0 0.0 0.0) (11 1.0 0.0 0.0)" 1206 t)
    ("(0 . \"XRECORD\") (100 . \"AcDbEntity\") (100 . \"AcDbXrecord\")" 1206 t)
    ("(0 . \"LINE\") (62 . -1) (10 0.0 0.0 0.0) (11 1.0 0.0 0.0)" 27 t)
    ("(0 . \"LINE\") (62 . 257) (10 0.0 0.0 0.0) (11 1.0 0.0 0.0)" 27 t)
    ("(0 . \"LINE\") (62 . 256) (10 0.0 0.0 0.0) (11 1.0 0.0 0.0)" nil t)
    ("(0 . \"LINE\") (8 . \"a<b\") (10 0.0 0.0 0.0) (11 1.0 0.0 0.0)" 25 nil)
    ("(0 . \"LINE\") (8 . \"\") (10 0.0 0.0 0.0) (11 1.0 0.0 0.0)" 25 t)
    ("(0 . \"LINE\") (6 . \"NOSUCHLT\") (10 0.0 0.0 0.0) (11 1.0 0.0 0.0)" 26 t)
    ("(0 . \"LINE\") (6 . \"ByLayer\") (10 0.0 0.0 0.0) (11 1.0 0.0 0.0)" nil t)
    ("(0 . \"TEXT\") (7 . \"NOSUCHSTYLE\") (1 . \"a\") (40 . 1.0) (10 0.0 0.0 0.0)" 0 t)
    ("(0 . \"LEADER\") (100 . \"AcDbEntity\") (100 . \"AcDbLeader\")" 1003 nil)
    ("(0 . \"HATCH\") (100 . \"AcDbEntity\") (100 . \"AcDbHatch\")" 1050 t)
    ("(0 . \"LWPOLYLINE\") (100 . \"AcDbEntity\") (100 . \"AcDbPolyline\") (70 . 0) (10 0.0 0.0) (10 1.0 1.0)"
     nil t)))

(test entmake-refuses-the-values-the-products-refuse
  (loop for (data errno bricscad-p) in +refused-entity-cases+
        for form = (format nil "(entmakex '(~A))" data)
        do (is (eql (null errno) (and (%gap-value :autocad-2022 form) t)) "autocad ~A" data)
           (when errno
             (is (eql errno (%gap-value :autocad-2022
                                        (format nil "(progn (setvar \"ERRNO\" 0) ~A (getvar \"ERRNO\"))" form)))
                 "autocad errno ~A" data))
           (is (eql bricscad-p (and (%gap-value :bricscad-v27 form) t)) "bricscad ~A" data)))

(test entmod-refuses-a-bad-colour-and-an-erased-entity-under-autocad
  (flet ((errno (form)
           (%gap-value :autocad-2022
                       (format nil "(progn (setq e (entmakex '((0 . \"LINE\") (10 0.0 0.0 0.0) (11 1.0 0.0 0.0))) d (entget e)) ~A (getvar \"ERRNO\"))" form))))
    (is (eql 27 (errno "(entmod (append d '((62 . 999))))")))
    (is (eql 1080 (errno "(entdel e) (entmod d)")))))

(test entmake-adds-the-layer-of-its-group-8
  (dolist (dialect '(:autocad-2022 :bricscad-v27))
    (is (eql 7 (%gap-value dialect "(progn (entmake '((0 . \"LINE\") (8 . \"NEWLAY\") (10 0.0 0.0 0.0) (11 1.0 0.0 0.0))) (cdr (assoc 62 (tblsearch \"LAYER\" \"NEWLAY\"))))"))
        "~A" dialect)))

(test rtos-angtos-modes-and-precisions-as-measured
  (dolist (form '("(rtos 1.0 0)" "(rtos 1.0 -1)" "(rtos 1.0 2 -1)" "(angtos 1.0 -1)" "(angtos 1.0 0 -1)"))
    (is (eq :error (%gap-value :autocad-2022 form)) "autocad ~A" form))
  (let ((omitted (%gap-value :bricscad-v27 "(rtos 3.14159)")))
    (dolist (form '("(rtos 3.14159 0)" "(rtos 3.14159 -1)" "(rtos 3.14159 2 -1)"))
      (is (equal omitted (%gap-value :bricscad-v27 form)) "bricscad ~A" form)))
  (is (eq :error (%gap-value :bricscad-v27 "(rtos 3.14159 2 -3)"))))

(test registry-root-blackboard-and-grtext-as-measured
  (is (eq :error (%gap-value :autocad-2022 "(vl-registry-read \"NOSUCHROOT\\\\X\" \"x\")")))
  (is (eq :error (%gap-value :autocad-2022 "(vl-registry-descendents \"NOSUCHROOT\\\\X\")")))
  (is (null (%gap-value :bricscad-v27 "(vl-registry-read \"NOSUCHROOT\\\\X\" \"x\")")))
  (is (eq :error (%gap-value :autocad-2022 "(vl-bb-ref nil)")))
  (is (null (%gap-value :bricscad-v27 "(vl-bb-ref nil)")))
  (dolist (dialect '(:autocad-2022 :bricscad-v27))
    (is (eql 5 (%gap-value dialect "(progn (vl-bb-set 'gapbb 5) (vl-bb-ref \"gapbb\"))")))
    (is (equal "x" (%gap-value dialect "(grtext -1 \"x\")"))))
  (is (null (%gap-value :autocad-2022 "(grtext 0 \"x\")")))
  (is (equal "x" (%gap-value :bricscad-v27 "(grtext 0 \"x\")"))))

(test bricscad-collation-orders-accents-from-the-last
  (flet ((sorted (&rest strings)
           (mapcar #'cdr (stable-sort
                          (mapcar (lambda (s) (cons (clautolisp.autolisp-builtins-core::%bricscad-collation-key s) s))
                                  strings)
                          #'clautolisp.autolisp-builtins-core::%bricscad-collation-key<
                          :key #'car))))
    (is (equal '("e" "E" "é" "É" "è" "È" "ê" "ë") (sorted "ë" "È" "é" "E" "ê" "è" "É" "e")))
    (is (equal '("ae" "àe" "aé" "àé") (sorted "àé" "aé" "àe" "ae")))))

(test a-line-feed-completes-the-carriage-return-before-it
  "The octets a Windows text file gets, as measured."
  (let ((path (namestring (merge-pathnames "clautolisp-cr-lf-gaps.txt" (uiop:temporary-directory)))))
    (unwind-protect
         (loop for (autocad bricscad writes)
               in '((2 2 "(princ \"\\r\\n\" f)")
                    (2 3 "(princ \"\\r\" f) (princ \"\\n\" f)")
                    (3 3 "(write-char 13 f) (write-char 10 f)")
                    (3 3 "(princ \"\\n\\r\" f)")
                    (4 4 "(princ \"\\n\\n\" f)")
                    (3 3 "(write-line \"a\\r\" f)")
                    (5 5 "(write-line \"a\\n\" f)")
                    (6 7 "(write-line \"a\\r\\nb\" f)")
                    (4 5 "(princ \"\\r\" f) (print 1 f)"))
               for form = (format nil "(progn (setq f (open ~S \"w\")) ~A (close f) (vl-file-size ~S))"
                                  path writes path)
               do (is (eql autocad (%gap-value :autocad-2022 form)) "autocad ~A" writes)
                  (is (eql bricscad (%gap-value :bricscad-v27 form)) "bricscad ~A" writes))
      (ignore-errors (delete-file path)))))

;;; --- probe-catalogue-gaps-3 / -4, probe-block-definition-errors, 2026-12-22 --

(test rtos-angtos-print-no-more-than-a-double-holds
  (loop for (form text) in
        '(("(progn (setvar \"DIMZIN\" 8) (rtos 12345.678901234567 2 20))" "12345.67890123457")
          ("(progn (setvar \"DIMZIN\" 8) (rtos 0.0001234567890123456 2 20))" "0.0001234567890123456")
          ("(rtos 1234567890123456.7 2 3)" "1234567890123457")
          ("(rtos 1.0e20 2 3)" "1.000E+20")
          ("(rtos 1.0e20 3 13)" "1.0000000000000E+20")
          ("(rtos 3.14159265358979 1 99)" "3.141592653589790E+00")
          ("(rtos 3.14159265358979 3 10)" "3.1415926536\"")
          ("(rtos (/ 2000.0 3.0) 3 15)" "55'-6.666666666666629\"")
          ("(rtos 5.3 4 33)" "5 1/2\"")
          ("(rtos 0.123456789012345 5 99)" "1/8")
          ("(rtos 0.123456789012345 5 20)" "64727/524288")
          ("(angtos 1.0 2 32)" "63.66197723675814g"))
        do (dolist (dialect '(:autocad-2022 :bricscad-v27))
             (is (equal text (%gap-value dialect form)) "~A ~A" dialect form)))
  (is (eq :error (%gap-value :bricscad-v27 "(angtos 1.0 0 33)")))
  (is (stringp (%gap-value :autocad-2022 "(angtos 1.0 0 33)")))
  ;; decimals of a second: 13, and 9 for a bearing, on AutoCAD; 14 on BricsCAD
  (flet ((decimals (dialect form)
           (let ((text (%gap-value dialect form)))
             (- (position #\" text) (position #\. text) 1))))
    (is (= 13 (decimals :autocad-2022 "(angtos 1.0 1 32)")))
    (is (= 9 (decimals :autocad-2022 "(angtos 1.0 4 32)")))
    (is (= 14 (decimals :bricscad-v27 "(angtos 1.0 1 32)")))
    (is (= 14 (decimals :bricscad-v27 "(angtos 1.0 4 32)")))))

(test entmake-table-record-names-as-measured
  (flet ((errno (dialect name)
           (%gap-value dialect
                       (format nil "(progn (setvar \"ERRNO\" 0) (if (entmake '((0 . \"LAYER\") (100 . \"AcDbSymbolTableRecord\") (100 . \"AcDbLayerTableRecord\") (2 . ~S) (70 . 0))) T (getvar \"ERRNO\")))"
                               name))))
    (loop for (name autocad bricscad) in '(("" 1032 1) ("a<b" 1032 1) ("a*b" 1032 1) (" a" 1032 1)
                                           ("a " 1032 1) ("a|b" 1052 1) ("*A9" t 1) ("a.b" t t)
                                           ("a b" t t))
          do (flet ((same (expected value)
                      (if (eq expected t) (and value (not (integerp value))) (eql expected value))))
               (is (same autocad (errno :autocad-2022 name)) "autocad ~S" name)
               (is (same bricscad (errno :bricscad-v27 name)) "bricscad ~S" name)))))

(test entmake-refuses-a-group-of-the-wrong-type
  (dolist (group '("(8 . 5)" "(1 . 5)" "(62 . \"x\")" "(40 . \"x\")" "(10 . 5)" "(70 . \"x\")"))
    (let ((form (format nil "(entmake '((0 . \"TEXT\") (10 0.0 0.0 0.0) (40 . 1.0) (1 . \"a\") ~A))" group)))
      (is (eq :error (%gap-value :autocad-2022 form)) "autocad ~A" group)
      (is (eq :error (%gap-value :bricscad-v27 form)) "bricscad ~A" group)))
  (let ((form "(entmake '((0 . \"LINE\") (62 . 1.5) (10 0.0 0.0 0.0) (11 1.0 0.0 0.0)))"))
    (is (eq :error (%gap-value :autocad-2022 form)))
    (is (consp (%gap-value :bricscad-v27 form)))))

(test entmake-block-definitions-lost-and-kept
  (let ((block "(entmake '((0 . \"BLOCK\") (2 . \"~A\") (70 . 0) (10 0.0 0.0 0.0)))")
        (line "(entmake '((0 . \"LINE\") (10 0.0 0.0 0.0) (11 1.0 0.0 0.0)))")
        (end "(setvar \"ERRNO\" 0) (setq r (entmake '((0 . \"ENDBLK\")))) (if r r (getvar \"ERRNO\"))"))
    (flet ((answer (dialect &rest forms)
             (%gap-value dialect (format nil "(progn ~{~A ~})" forms)))
           (open-block (name) (format nil block name)))
      (dolist (dialect '(:autocad-2022 :bricscad-v27))
        ;; (entmake) does nothing
        (is (equal "KEPT" (answer dialect (open-block "KEPT") line "(entmake)" "(entmakex)" end)))
        (is (null (answer dialect "(entmake)")))
        ;; a BLOCK in a BLOCK, a refused entity: the definition is lost
        (is (eql 46 (answer dialect (open-block "A1") line (open-block "B1") line end)))
        (is (eql 46 (answer dialect (open-block "E1") "(entmake '((0 . \"LINE\") (10 0.0 0.0 0.0)))" end)))
        (is (eql 46 (answer dialect end)))
        (is (eql 1 (answer dialect "(setvar \"ERRNO\" 0)" (open-block "a<b") "(getvar \"ERRNO\")"))))
      (is (eql 0 (answer :autocad-2022 (open-block "A1") (open-block "B1") "(getvar \"ERRNO\")")))
      (is (eql 510 (answer :bricscad-v27 (open-block "A1") (open-block "B1") "(getvar \"ERRNO\")"))))))

(test errno-of-misses-and-caught-errors-as-measured
  "From ERRNO 7: what AutoCAD 2022 and BricsCAD V27 leave."
  (loop for (form autocad bricscad)
        in '(("(handent \"zz\")" 13 7) ("(tblobjname \"NOSUCHTABLE\" \"0\")" 18 7)
             ("(dictsearch (namedobjdict) \"NOSUCH\")" 19 7) ("(regapp \"\")" 1 7)
             ("(vl-catch-all-apply 'setvar '(\"NOSUCHVAR9\" 1))" 7 7)
             ("(vl-catch-all-apply 'setvar '(\"LUPREC\" 99))" 22 7)
             ("(vl-catch-all-apply 'setvar '(\"LUPREC\" \"a\"))" 87 7)
             ("(vl-catch-all-apply 'setvar '(\"DATE\" 1.0))" 20 20)
             ("(vl-catch-all-apply 'tblnext '(\"NOSUCHTABLE\"))" 19 7)
             ("(vl-catch-all-apply 'tblsearch '(\"NOSUCHTABLE\" \"0\"))" 19 7)
             ("(vl-catch-all-apply 'car '(1))" 7 7))
        do (let ((code (format nil "(progn (setvar \"ERRNO\" 7) ~A (getvar \"ERRNO\"))" form)))
             (is (eql autocad (%gap-value :autocad-2022 code)) "autocad ~A" form)
             (is (eql bricscad (%gap-value :bricscad-v27 code)) "bricscad ~A" form))))
