(in-package #:clautolisp.autolisp-builtins-core.tests)

(in-suite autolisp-builtins-core-suite)

;;;; Values of the wrong type or out of range given with ENTMOD to the parts of polylines and inserts, to multilines, leaders,
;;;; tolerances and xrecords: half of the answers of AutoCAD 2022 and BricsCAD V25, 2026-12-31: probe-odd-values-in-parts.lsp, -2

(test odd-values-in-polylines-and-their-vertices
  (let ((program "(vl-load-com)
(defun og-p (ogp-x / ogp-s) (cond ((null ogp-x) \"nil\") ((= 'REAL (type ogp-x)) (rtos ogp-x 2 6)) ((= 'ENAME (type ogp-x)) \"<ename>\")
  ((= 'LIST (type ogp-x)) (setq ogp-s \"(\") (while (and ogp-x (listp ogp-x)) (setq ogp-s (strcat ogp-s (og-p (car ogp-x)) \" \") ogp-x (cdr ogp-x)))
    (if ogp-x (strcat ogp-s \". \" (og-p ogp-x) \")\") (strcat ogp-s \")\"))) (T (vl-prin1-to-string ogp-x))))
(setvar \"CMDECHO\" 0) (setvar \"OSMODE\" 0) (setvar \"DIMZIN\" 0)
(defun og-read (ogr-e ogr-c / ogr-l) (setq ogr-l (vl-catch-all-apply 'entget (list ogr-e)))
  (if (vl-catch-all-error-p ogr-l) 'unreadable (mapcar 'cdr (vl-remove-if-not '(lambda (ogr-p) (= ogr-c (car ogr-p))) ogr-l))))
(defun og-vals (ogv-c)
 (cond ((member ogv-c '(1 2 3 6 7 8)) '(5 \"\" \"no such\" (1.0 2.0) nil))
       ((member ogv-c '(10 11 12 13 210)) '((1.0 2.0) (7 8 9) (0.0 0.0 0.0) 5.0 \"a\" nil))
       ((< 37 ogv-c 60) '(5 0 -1 \"a\" -1.5 1.0e10 (1.0 2.0) nil))
       ((member ogv-c '(140 141 142 143 144 145 146 147 148 149)) '(5 0 \"a\" -1.5 nil))
       (T '(1.5 -1 1 2 8 64 255 \"a\" (1.0 2.0) nil))))
(entmake '((0 . \"BLOCK\") (2 . \"OP-B\") (70 . 2) (10 0.0 0.0 0.0))) (entmake '((0 . \"CIRCLE\") (8 . \"0\") (10 0.0 0.0 0.0) (40 . 1.0)))
(entmake '((0 . \"ATTDEF\") (8 . \"0\") (10 0.0 1.0 0.0) (40 . 1.0) (1 . \"d1\") (3 . \"p1\") (2 . \"TAG1\") (70 . 0))) (entmake '((0 . \"ENDBLK\") (8 . \"0\")))
(defun op-poly (opp-f opp-v / opp-e) (entmake (list '(0 . \"POLYLINE\") '(8 . \"0\") '(66 . 1) '(10 0.0 0.0 0.0) (cons 70 opp-f)))
  (foreach opp-p '((0.0 0.0 0.0) (4.0 0.0 0.0) (4.0 3.0 0.0)) (entmake (list '(0 . \"VERTEX\") '(8 . \"0\") (cons 10 opp-p) (cons 70 opp-v)))) (entmake '((0 . \"SEQEND\") (8 . \"0\"))) (setq opp-e (entlast)) opp-e)
(defun op-ins (/ opi-e) (entmake '((0 . \"INSERT\") (8 . \"0\") (66 . 1) (2 . \"OP-B\") (10 1.0 1.0 0.0))) (entmake '((0 . \"ATTRIB\") (8 . \"0\") (10 1.0 2.0 0.0) (40 . 1.0) (1 . \"v1\") (2 . \"TAG1\") (70 . 0))) (entmake '((0 . \"SEQEND\") (8 . \"0\"))) (entlast))
(defun op-obj (opo-l) (entmakex opo-l))
(setq op-made '(
 (\"2dpoly\" (op-poly 0 0) (70 40 41 39 210 71 75 8))
 (\"2dvertex\" (entnext (op-poly 0 0)) (10 40 41 42 70 50 8))
 (\"3dpoly\" (op-poly 8 32) (70 75 8))
 (\"3dvertex\" (entnext (op-poly 8 32)) (10 42 70))
))
(defun op-vals (opv-n opv-c)
  (cond ((and (= 70 opv-c) (= opv-n \"3dpoly\")) '(1.5 -1 9 12 \"a\" (1.0 2.0) nil))
        ((and (= 70 opv-c) (= opv-n \"3dvertex\")) '(1.5 33 \"a\" (1.0 2.0) nil))
        ((and (= 70 opv-c) (wcmatch opv-n \"2dpoly,2dvertex\")) '(1.5 -1 1 2 \"a\" (1.0 2.0) nil))
        (T (og-vals opv-c))))
(defun op-one (opn-n opn-f opn-c opn-v / opn-e opn-l opn-d opn-r opn-k)
  (setq opn-e (eval opn-f) opn-l (entget opn-e) opn-k 0)
  (cond ((null (assoc opn-c opn-l)) (if (not (member opn-c op-gone)) (progn (setq op-gone (cons opn-c op-gone)) (og-out (strcat opn-n \" \" (itoa opn-c) \" -> not there\")))))
   (T (setq opn-d (mapcar '(lambda (opn-g) (if (and (= opn-c (car opn-g)) (= 1 (setq opn-k (1+ opn-k)))) (cons opn-c opn-v) opn-g)) opn-l))
    (setvar \"ERRNO\" 0) (setq opn-r (vl-catch-all-apply 'entmod (list opn-d)))
    (og-out (strcat opn-n \" \" (og-p (cons opn-c opn-v)) \" -> \" (cond ((vl-catch-all-error-p opn-r) \"ERROR\") ((null opn-r) \"nil\") (T \"T\")) \" \" (og-p (og-read opn-e opn-c)) \" errno \" (itoa (getvar \"ERRNO\"))))))
  (if (wcmatch opn-n \"*vertex,attrib\") (setq opn-e (cdr (assoc 330 (entget opn-e)))))
  (if opn-e (vl-catch-all-apply 'entdel (list opn-e))))
(foreach op-m op-made (setq op-gone nil)
  (if nil (strcat \"= \" (car op-m) \" \" (og-p (vl-remove-if '(lambda (x) (= 'ENAME (type (cdr x)))) (vl-remove (assoc 5 (setq op-l (entget (setq op-e (eval (cadr op-m)))))) op-l)))))
  (foreach op-c (caddr op-m) (foreach op-v (op-vals (car op-m) op-c) (op-one (car op-m) (cadr op-m) op-c op-v))))"))
    (%more-group-values-give :autocad-2022 program "\"2dpoly (70 . -1) -> nil (0 ) errno 103\" \"2dpoly (70 . 2) -> T (2 ) errno 0\" \"2dpoly (40 . 5) -> T (5.000000 ) errno 0\"
\"2dpoly (40 . -1) -> T (-1.000000 ) errno 0\" \"2dpoly (40 . -1.500000) -> T (-1.500000 ) errno 0\"
\"2dpoly (41 . 0) -> T (0.000000 ) errno 0\" \"2dpoly 39 -> not there\"
\"2dpoly (210 7 8 9 ) -> T ((0.502571 0.574367 0.646162 ) ) errno 0\" \"2dpoly (71 . -1) -> T (0 ) errno 0\"
\"2dpoly (71 . 2) -> T (0 ) errno 0\" \"2dpoly (71 . 64) -> T (0 ) errno 0\" \"2dpoly (75 . -1) -> T (-1 ) errno 0\"
\"2dpoly (75 . 2) -> T (2 ) errno 0\" \"2dpoly (75 . 64) -> T (64 ) errno 0\"
\"2dpoly (8 . \\\"\\\") -> nil (\\\"0\\\" ) errno 25\"
\"2dvertex (10 1.000000 2.000000 ) -> T ((1.000000 2.000000 0.000000 ) ) errno 0\"
\"2dvertex (10 0.000000 0.000000 0.000000 ) -> T ((0.000000 0.000000 0.000000 ) ) errno 0\"
\"2dvertex (40 . 5) -> T (5.000000 ) errno 0\" \"2dvertex (40 . -1) -> T (-1.000000 ) errno 0\"
\"2dvertex (40 . -1.500000) -> T (-1.500000 ) errno 0\" \"2dvertex (41 . 0) -> T (0.000000 ) errno 0\"
\"2dvertex (42 . 5) -> T (5.000000 ) errno 0\" \"2dvertex (42 . -1) -> T (-1.000000 ) errno 0\"
\"2dvertex (42 . -1.500000) -> T (-1.500000 ) errno 0\" \"2dvertex (70 . -1) -> nil (0 ) errno 20\"
\"2dvertex (70 . 2) -> T (2 ) errno 0\" \"2dvertex (50 . 5) -> T (5.000000 ) errno 0\"
\"2dvertex (50 . -1) -> T (5.283185 ) errno 0\" \"2dvertex (50 . -1.500000) -> T (4.783185 ) errno 0\"
\"2dvertex (8 . \\\"\\\") -> nil (\\\"0\\\" ) errno 25\" \"3dpoly (70 . 9) -> T (9 ) errno 0\"
\"3dpoly (75 . -1) -> T (0 ) errno 0\" \"3dpoly (75 . 2) -> T (0 ) errno 0\" \"3dpoly (75 . 64) -> T (0 ) errno 0\"
\"3dpoly (8 . \\\"\\\") -> nil (\\\"0\\\" ) errno 25\"
\"3dvertex (10 1.000000 2.000000 ) -> T ((1.000000 2.000000 0.000000 ) ) errno 0\"
\"3dvertex (10 0.000000 0.000000 0.000000 ) -> T ((0.000000 0.000000 0.000000 ) ) errno 0\"
\"3dvertex (42 . 5) -> T (0.000000 ) errno 0\" \"3dvertex (42 . -1) -> T (0.000000 ) errno 0\"
\"3dvertex (42 . -1.500000) -> T (0.000000 ) errno 0\"")
    (%more-group-values-give :bricscad-v25 program "\"2dpoly (70 . -1) -> T (-1 ) errno 0\" \"2dpoly (70 . 2) -> T (2 ) errno 0\" \"2dpoly (40 . 5) -> T (5.000000 ) errno 0\"
\"2dpoly (40 . -1) -> T (-1.000000 ) errno 0\" \"2dpoly (40 . -1.500000) -> T (-1.500000 ) errno 0\"
\"2dpoly (41 . 0) -> T (0.000000 ) errno 0\" \"2dpoly 39 -> not there\"
\"2dpoly (210 7 8 9 ) -> T ((0.502571 0.574367 0.646162 ) ) errno 0\" \"2dpoly (71 . -1) -> T (0 ) errno 0\"
\"2dpoly (71 . 2) -> T (0 ) errno 0\" \"2dpoly (71 . 64) -> T (0 ) errno 0\" \"2dpoly (75 . -1) -> T (-1 ) errno 0\"
\"2dpoly (75 . 2) -> T (2 ) errno 0\" \"2dpoly (75 . 64) -> T (64 ) errno 0\"
\"2dpoly (8 . \\\"\\\") -> nil (\\\"0\\\" ) errno -1\"
\"2dvertex (10 1.000000 2.000000 ) -> T ((1.000000 2.000000 0.000000 ) ) errno 0\"
\"2dvertex (10 0.000000 0.000000 0.000000 ) -> T ((0.000000 0.000000 0.000000 ) ) errno 0\"
\"2dvertex (40 . 5) -> T (5.000000 ) errno 0\" \"2dvertex (40 . -1) -> T (-1.000000 ) errno 0\"
\"2dvertex (40 . -1.500000) -> T (-1.500000 ) errno 0\" \"2dvertex (41 . 0) -> T (0.000000 ) errno 0\"
\"2dvertex (42 . 5) -> T (5.000000 ) errno 0\" \"2dvertex (42 . -1) -> T (-1.000000 ) errno 0\"
\"2dvertex (42 . -1.500000) -> T (-1.500000 ) errno 0\" \"2dvertex (70 . -1) -> T (255 ) errno 0\"
\"2dvertex (70 . 2) -> T (2 ) errno 0\" \"2dvertex (50 . 5) -> T (5.000000 ) errno 0\"
\"2dvertex (50 . -1) -> T (-1.000000 ) errno 0\" \"2dvertex (50 . -1.500000) -> T (-1.500000 ) errno 0\"
\"2dvertex (8 . \\\"\\\") -> nil (\\\"0\\\" ) errno -1\" \"3dpoly (70 . 1.500000) -> T (9 ) errno 0\"
\"3dpoly (70 . 9) -> T (9 ) errno 0\" \"3dpoly (75 . -1) -> T (-1 ) errno 0\" \"3dpoly (75 . 2) -> T (2 ) errno 0\"
\"3dpoly (75 . 64) -> T (64 ) errno 0\" \"3dpoly (8 . \\\"\\\") -> nil (\\\"0\\\" ) errno -1\"
\"3dvertex (10 1.000000 2.000000 ) -> T ((1.000000 2.000000 0.000000 ) ) errno 0\"
\"3dvertex (10 0.000000 0.000000 0.000000 ) -> T ((0.000000 0.000000 0.000000 ) ) errno 0\"
\"3dvertex (42 . 5) -> T (0.000000 ) errno 0\" \"3dvertex (42 . -1) -> T (0.000000 ) errno 0\"
\"3dvertex (42 . -1.500000) -> T (0.000000 ) errno 0\" \"3dvertex (70 . 33) -> T (33 ) errno 0\"")))

(test odd-values-in-parts-of-inserts-and-others
  (let ((program "(vl-load-com)
(defun og-p (ogp-x / ogp-s) (cond ((null ogp-x) \"nil\") ((= 'REAL (type ogp-x)) (rtos ogp-x 2 6)) ((= 'ENAME (type ogp-x)) \"<ename>\")
  ((= 'LIST (type ogp-x)) (setq ogp-s \"(\") (while (and ogp-x (listp ogp-x)) (setq ogp-s (strcat ogp-s (og-p (car ogp-x)) \" \") ogp-x (cdr ogp-x)))
    (if ogp-x (strcat ogp-s \". \" (og-p ogp-x) \")\") (strcat ogp-s \")\"))) (T (vl-prin1-to-string ogp-x))))
(setvar \"CMDECHO\" 0) (setvar \"OSMODE\" 0) (setvar \"DIMZIN\" 0)
(defun og-read (ogr-e ogr-c / ogr-l) (setq ogr-l (vl-catch-all-apply 'entget (list ogr-e)))
  (if (vl-catch-all-error-p ogr-l) 'unreadable (mapcar 'cdr (vl-remove-if-not '(lambda (ogr-p) (= ogr-c (car ogr-p))) ogr-l))))
(defun og-vals (ogv-c)
 (cond ((member ogv-c '(1 2 3 6 7 8)) '(5 \"\" \"no such\" (1.0 2.0) nil))
       ((member ogv-c '(10 11 12 13 210)) '((1.0 2.0) (7 8 9) (0.0 0.0 0.0) 5.0 \"a\" nil))
       ((< 37 ogv-c 60) '(5 0 -1 \"a\" -1.5 1.0e10 (1.0 2.0) nil))
       ((member ogv-c '(140 141 142 143 144 145 146 147 148 149)) '(5 0 \"a\" -1.5 nil))
       (T '(1.5 -1 1 2 8 64 255 \"a\" (1.0 2.0) nil))))
(entmake '((0 . \"BLOCK\") (2 . \"OP-B\") (70 . 2) (10 0.0 0.0 0.0))) (entmake '((0 . \"CIRCLE\") (8 . \"0\") (10 0.0 0.0 0.0) (40 . 1.0)))
(entmake '((0 . \"ATTDEF\") (8 . \"0\") (10 0.0 1.0 0.0) (40 . 1.0) (1 . \"d1\") (3 . \"p1\") (2 . \"TAG1\") (70 . 0))) (entmake '((0 . \"ENDBLK\") (8 . \"0\")))
(defun op-poly (opp-f opp-v / opp-e) (entmake (list '(0 . \"POLYLINE\") '(8 . \"0\") '(66 . 1) '(10 0.0 0.0 0.0) (cons 70 opp-f)))
  (foreach opp-p '((0.0 0.0 0.0) (4.0 0.0 0.0) (4.0 3.0 0.0)) (entmake (list '(0 . \"VERTEX\") '(8 . \"0\") (cons 10 opp-p) (cons 70 opp-v)))) (entmake '((0 . \"SEQEND\") (8 . \"0\"))) (setq opp-e (entlast)) opp-e)
(defun op-ins (/ opi-e) (entmake '((0 . \"INSERT\") (8 . \"0\") (66 . 1) (2 . \"OP-B\") (10 1.0 1.0 0.0))) (entmake '((0 . \"ATTRIB\") (8 . \"0\") (10 1.0 2.0 0.0) (40 . 1.0) (1 . \"v1\") (2 . \"TAG1\") (70 . 0))) (entmake '((0 . \"SEQEND\") (8 . \"0\"))) (entlast))
(defun op-obj (opo-l) (entmakex opo-l))
(setq op-made '(
 (\"insert\" (op-ins) (2 10 41 42 43 50 66 8 210))
 (\"attrib\" (entnext (op-ins)) (1 2 7 10 40 41 50 51 70 71 72 73 74 11))
 (\"mline\" (progn (command \"_.MLINE\" \"0,0\" \"5,0\" \"5,5\" \"\") (entlast)) (2 40 70 71 10))
 (\"tolerance\" (op-obj '((0 . \"TOLERANCE\") (100 . \"AcDbEntity\") (8 . \"0\") (100 . \"AcDbFcf\") (3 . \"Standard\") (10 1.0 2.0 0.0) (1 . \"abc\") (11 1.0 0.0 0.0))) (1 3 10 11))
 (\"leader\" (op-obj '((0 . \"LEADER\") (100 . \"AcDbEntity\") (8 . \"0\") (100 . \"AcDbLeader\") (3 . \"Standard\") (71 . 1) (72 . 0) (73 . 3) (76 . 3) (10 0.0 0.0 0.0) (10 4.0 0.0 0.0) (10 4.0 3.0 0.0))) (3 71 72 73 74 75 40 41 10 77))
 (\"xrecord\" (op-obj '((0 . \"XRECORD\") (100 . \"AcDbXrecord\") (280 . 1) (1 . \"abc\") (40 . 1.5) (62 . 3) (70 . 1) (90 . 5) (10 1.0 2.0 3.0) (290 . 1))) (280 1 40 62 70 90 10 290))
 (\"attdef\" (op-obj '((0 . \"ATTDEF\") (100 . \"AcDbEntity\") (8 . \"0\") (100 . \"AcDbText\") (10 0.0 1.0 0.0) (40 . 1.0) (1 . \"d1\") (100 . \"AcDbAttributeDefinition\") (3 . \"p1\") (2 . \"TAG1\") (70 . 0))) (1 2 3 7 40 70 73 74))
 (\"3dvertex\" (entnext (op-poly 8 32)) (70))
))
(defun op-vals (opv-n opv-c)
  (cond ((and (= 70 opv-c) (= opv-n \"3dpoly\")) '(1.5 -1 9 12 \"a\" (1.0 2.0) nil))
        ((and (= 70 opv-c) (= opv-n \"3dvertex\")) '(1.5 33 \"a\" (1.0 2.0) nil))
        ((and (= 70 opv-c) (wcmatch opv-n \"2dpoly,2dvertex\")) '(1.5 -1 1 2 \"a\" (1.0 2.0) nil))
        (T (og-vals opv-c))))
(defun op-one (opn-n opn-f opn-c opn-v / opn-e opn-l opn-d opn-r opn-k)
  (setq opn-e (eval opn-f) opn-l (entget opn-e) opn-k 0)
  (cond ((null (assoc opn-c opn-l)) (if (not (member opn-c op-gone)) (progn (setq op-gone (cons opn-c op-gone)) (og-out (strcat opn-n \" \" (itoa opn-c) \" -> not there\")))))
   (T (setq opn-d (mapcar '(lambda (opn-g) (if (and (= opn-c (car opn-g)) (= 1 (setq opn-k (1+ opn-k)))) (cons opn-c opn-v) opn-g)) opn-l))
    (setvar \"ERRNO\" 0) (setq opn-r (vl-catch-all-apply 'entmod (list opn-d)))
    (og-out (strcat opn-n \" \" (og-p (cons opn-c opn-v)) \" -> \" (cond ((vl-catch-all-error-p opn-r) \"ERROR\") ((null opn-r) \"nil\") (T \"T\")) \" \" (og-p (og-read opn-e opn-c)) \" errno \" (itoa (getvar \"ERRNO\"))))))
  (if (wcmatch opn-n \"*vertex,attrib\") (setq opn-e (cdr (assoc 330 (entget opn-e)))))
  (if opn-e (vl-catch-all-apply 'entdel (list opn-e))))
(foreach op-m op-made (setq op-gone nil)
  (if nil (strcat \"= \" (car op-m) \" \" (og-p (vl-remove-if '(lambda (x) (= 'ENAME (type (cdr x)))) (vl-remove (assoc 5 (setq op-l (entget (setq op-e (eval (cadr op-m)))))) op-l)))))
  (foreach op-c (caddr op-m) (foreach op-v (op-vals (car op-m) op-c) (op-one (car op-m) (cadr op-m) op-c op-v))))"))
    (%more-group-values-give :autocad-2022 program "\"insert (2 . \\\"\\\") -> nil (\\\"OP-B\\\" ) errno 1\"
\"insert (10 1.000000 2.000000 ) -> T ((1.000000 2.000000 0.000000 ) ) errno 0\"
\"insert (10 0.000000 0.000000 0.000000 ) -> T ((0.000000 0.000000 0.000000 ) ) errno 0\"
\"insert (41 . 5) -> T (5.000000 ) errno 0\" \"insert (41 . -1) -> T (-1.000000 ) errno 0\"
\"insert (41 . -1.500000) -> T (-1.500000 ) errno 0\" \"insert (42 . 0) -> T (1.000000 ) errno 0\"
\"insert (43 . 5) -> T (5.000000 ) errno 0\" \"insert (43 . -1) -> T (-1.000000 ) errno 0\"
\"insert (43 . -1.500000) -> T (-1.500000 ) errno 0\" \"insert (50 . 0) -> T (0.000000 ) errno 0\"
\"insert (66 . 1) -> T (1 ) errno 0\" \"insert (66 . 8) -> T (1 ) errno 0\" \"insert (66 . 255) -> T (1 ) errno 0\"
\"insert (8 . \\\"no such\\\") -> T (\\\"no such\\\" ) errno 0\"
\"insert (210 7 8 9 ) -> T ((0.502571 0.574367 0.646162 ) ) errno 0\" \"attrib (1 . \\\"\\\") -> T (\\\"\\\" ) errno 0\"
\"attrib (2 . \\\"no such\\\") -> T (\\\"no such\\\" ) errno 0\"
\"attrib (7 . \\\"\\\") -> nil (\\\"Standard\\\" ) errno 1022\"
\"attrib (10 1.000000 2.000000 ) -> T ((1.000000 2.000000 0.000000 ) ) errno 0\"
\"attrib (10 0.000000 0.000000 0.000000 ) -> T ((0.000000 0.000000 0.000000 ) ) errno 0\"
\"attrib (40 . 5) -> T (5.000000 ) errno 0\" \"attrib (40 . -1) -> T (-1.000000 ) errno 0\"
\"attrib (40 . -1.500000) -> T (-1.500000 ) errno 0\" \"attrib (41 . 0) -> T (0.000000 ) errno 0\"
\"attrib (50 . 5) -> T (5.000000 ) errno 0\" \"attrib (50 . -1) -> T (-1.000000 ) errno 0\"
\"attrib (50 . -1.500000) -> T (-1.500000 ) errno 0\" \"attrib (51 . 0) -> T (0.000000 ) errno 0\"
\"attrib (70 . 1) -> T (1 ) errno 0\" \"attrib (70 . 8) -> T (8 ) errno 0\" \"attrib (70 . 255) -> T (255 ) errno 0\"
\"attrib (71 . 1) -> T (1 ) errno 0\" \"attrib (71 . 8) -> T (8 ) errno 0\" \"attrib (71 . 255) -> T (255 ) errno 0\"
\"attrib (72 . 1) -> T (1 ) errno 0\" \"attrib (72 . 8) -> T (8 ) errno 0\" \"attrib (72 . 255) -> T (255 ) errno 0\"
\"attrib (73 . 1) -> T (1 ) errno 0\" \"attrib (73 . 8) -> T (8 ) errno 0\" \"attrib (73 . 255) -> T (255 ) errno 0\"
\"attrib (74 . 1) -> T (1 ) errno 0\" \"attrib (74 . 8) -> T (8 ) errno 0\" \"attrib (74 . 255) -> T (255 ) errno 0\"
\"attrib (11 1.000000 2.000000 ) -> T ((0.000000 0.000000 0.000000 ) ) errno 0\"
\"attrib (11 0.000000 0.000000 0.000000 ) -> T ((0.000000 0.000000 0.000000 ) ) errno 0\"
\"mline (2 . \\\"no such\\\") -> nil (\\\"STANDARD\\\" ) errno 1050\" \"mline (40 . 0) -> T (0.000000 ) errno 0\"
\"mline (40 . -1.500000) -> T (-1.500000 ) errno 0\" \"mline (70 . -1) -> T (-1 ) errno 0\"
\"mline (70 . 2) -> T (2 ) errno 0\" \"mline (70 . 64) -> T (64 ) errno 0\" \"mline (71 . -1) -> T (-1 ) errno 0\"
\"mline (71 . 2) -> T (2 ) errno 0\" \"mline (71 . 64) -> T (64 ) errno 0\"
\"mline (10 7 8 9 ) -> T ((7.000000 8.000000 9.000000 ) ) errno 0\" \"tolerance (1 . \\\"\\\") -> T (\\\"\\\" ) errno 0\"
\"tolerance (10 7 8 9 ) -> T ((7.000000 8.000000 9.000000 ) ) errno 0\"
\"tolerance (11 7 8 9 ) -> T ((1.000000 0.000000 0.000000 ) ) errno 0\" \"leader (71 . 1) -> T (1 ) errno 0\"
\"leader (71 . 8) -> T (1 ) errno 0\" \"leader (71 . 255) -> T (1 ) errno 0\" \"leader (72 . 1) -> T (1 ) errno 0\"
\"leader (72 . 8) -> T (8 ) errno 0\" \"leader (72 . 255) -> T (255 ) errno 0\" \"leader (73 . 1) -> T (1 ) errno 0\"
\"leader (73 . 8) -> T (8 ) errno 0\" \"leader (73 . 255) -> T (255 ) errno 0\" \"leader (74 . 1) -> T (1 ) errno 0\"
\"leader (74 . 8) -> T (1 ) errno 0\" \"leader (74 . 255) -> T (1 ) errno 0\" \"leader (75 . 1) -> T (0 ) errno 0\"
\"leader (75 . 8) -> T (0 ) errno 0\" \"leader (75 . 255) -> T (0 ) errno 0\" \"leader (40 . 5) -> T (0.000000 ) errno 0\"
\"leader (40 . -1) -> T (0.000000 ) errno 0\" \"leader (40 . -1.500000) -> T (0.000000 ) errno 0\"
\"leader (41 . 0) -> T (0.000000 ) errno 0\"
\"leader (10 1.000000 2.000000 ) -> T ((1.000000 2.000000 0.000000 ) (4.000000 0.000000 0.000000 ) (4.000000 3.000000 0.000000 ) ) errno 0\"
\"leader (10 0.000000 0.000000 0.000000 ) -> T ((0.000000 0.000000 0.000000 ) (4.000000 0.000000 0.000000 ) (4.000000 3.000000 0.000000 ) ) errno 0\"
\"leader 77 -> not there\" \"xrecord (280 . -1) -> T (255 ) errno 0\" \"xrecord (280 . 2) -> T (2 ) errno 0\"
\"xrecord (280 . 64) -> T (64 ) errno 0\" \"xrecord (1 . \\\"\\\") -> T (\\\"abc\\\" \\\"\\\" ) errno 0\"
\"xrecord (40 . 5) -> T (1.500000 5.000000 ) errno 0\" \"xrecord (40 . -1) -> T (1.500000 -1.000000 ) errno 0\"
\"xrecord (40 . -1.500000) -> T (1.500000 -1.500000 ) errno 0\" \"xrecord (62 . -1) -> T (3 -1 ) errno 0\"
\"xrecord (62 . 2) -> T (3 2 ) errno 0\" \"xrecord (62 . 64) -> T (3 64 ) errno 0\" \"xrecord (70 . -1) -> T (1 -1 ) errno 0\"
\"xrecord (70 . 2) -> T (1 2 ) errno 0\" \"xrecord (70 . 64) -> T (1 64 ) errno 0\" \"xrecord (90 . -1) -> T (5 -1 ) errno 0\"
\"xrecord (90 . 2) -> T (5 2 ) errno 0\" \"xrecord (90 . 64) -> T (5 64 ) errno 0\"
\"xrecord (10 7 8 9 ) -> T ((1.000000 2.000000 3.000000 ) (7.000000 8.000000 9.000000 ) ) errno 0\"
\"xrecord (290 . -1) -> T (1 255 ) errno 0\" \"xrecord (290 . 2) -> T (1 2 ) errno 0\"
\"xrecord (290 . 64) -> T (1 64 ) errno 0\" \"attdef (1 . \\\"\\\") -> T (\\\"\\\" ) errno 0\"
\"attdef (2 . \\\"no such\\\") -> T (\\\"no such\\\" ) errno 0\" \"attdef (3 . \\\"\\\") -> T (\\\"\\\" ) errno 0\"
\"attdef (7 . \\\"no such\\\") -> nil (\\\"Standard\\\" ) errno 1022\" \"attdef (40 . 0) -> T (0.000000 ) errno 0\"
\"attdef (70 . 1) -> T (1 ) errno 0\" \"attdef (70 . 8) -> T (8 ) errno 0\" \"attdef (70 . 255) -> T (255 ) errno 0\"
\"attdef (73 . 1) -> T (1 ) errno 0\" \"attdef (73 . 8) -> T (8 ) errno 0\" \"attdef (73 . 255) -> T (255 ) errno 0\"
\"attdef (74 . 1) -> T (1 ) errno 0\" \"attdef (74 . 8) -> T (8 ) errno 0\" \"attdef (74 . 255) -> T (255 ) errno 0\"")
    (%more-group-values-give :bricscad-v25 program "\"insert (2 . \\\"\\\") -> nil (\\\"OP-B\\\" ) errno 0\"
\"insert (10 1.000000 2.000000 ) -> T ((1.000000 2.000000 0.000000 ) ) errno 0\"
\"insert (10 0.000000 0.000000 0.000000 ) -> T ((0.000000 0.000000 0.000000 ) ) errno 0\"
\"insert (41 . 5) -> T (5.000000 ) errno 0\" \"insert (41 . -1) -> T (-1.000000 ) errno 0\"
\"insert (41 . -1.500000) -> T (-1.500000 ) errno 0\" \"insert (42 . 0) -> T (1.000000 ) errno 0\"
\"insert (43 . 5) -> T (5.000000 ) errno 0\" \"insert (43 . -1) -> T (-1.000000 ) errno 0\"
\"insert (43 . -1.500000) -> T (-1.500000 ) errno 0\" \"insert (50 . 0) -> T (0.000000 ) errno 0\"
\"insert (66 . 1.500000) -> T (1 ) errno 0\" \"insert (66 . 1) -> T (1 ) errno 0\" \"insert (66 . 8) -> T (1 ) errno 0\"
\"insert (66 . 255) -> T (1 ) errno 0\" \"insert (8 . \\\"no such\\\") -> T (\\\"no such\\\" ) errno 0\"
\"insert (210 7 8 9 ) -> T ((0.502571 0.574367 0.646162 ) ) errno 0\" \"attrib (1 . \\\"\\\") -> T (\\\"\\\" ) errno 0\"
\"attrib (2 . \\\"no such\\\") -> T (\\\"no such\\\" ) errno 0\" \"attrib (7 . \\\"\\\") -> nil (\\\"Standard\\\" ) errno 0\"
\"attrib (10 1.000000 2.000000 ) -> T ((1.000000 2.000000 0.000000 ) ) errno 0\"
\"attrib (10 0.000000 0.000000 0.000000 ) -> T ((0.000000 0.000000 0.000000 ) ) errno 0\"
\"attrib (40 . 5) -> T (5.000000 ) errno 0\" \"attrib (40 . -1) -> nil (1.000000 ) errno 0\"
\"attrib (40 . -1.500000) -> nil (1.000000 ) errno 0\" \"attrib (41 . 0) -> T (0.000000 ) errno 0\"
\"attrib (50 . 5) -> T (5.000000 ) errno 0\" \"attrib (50 . -1) -> T (-1.000000 ) errno 0\"
\"attrib (50 . -1.500000) -> T (-1.500000 ) errno 0\" \"attrib (51 . 0) -> T (0.000000 ) errno 0\"
\"attrib (70 . 1.500000) -> T (1 ) errno 0\" \"attrib (70 . 1) -> T (1 ) errno 0\" \"attrib (70 . 8) -> T (8 ) errno 0\"
\"attrib (70 . 255) -> T (15 ) errno 0\" \"attrib (71 . 1.500000) -> T (0 ) errno 0\" \"attrib (71 . 1) -> T (0 ) errno 0\"
\"attrib (71 . 8) -> T (0 ) errno 0\" \"attrib (71 . 255) -> T (6 ) errno 0\" \"attrib (72 . 1.500000) -> T (1 ) errno 0\"
\"attrib (72 . 1) -> T (1 ) errno 0\" \"attrib (72 . 8) -> T (8 ) errno 0\" \"attrib (72 . 255) -> T (255 ) errno 0\"
\"attrib (73 . 1.500000) -> T (1 ) errno 0\" \"attrib (73 . 1) -> T (1 ) errno 0\" \"attrib (73 . 8) -> T (8 ) errno 0\"
\"attrib (73 . 255) -> T (255 ) errno 0\" \"attrib (74 . 1.500000) -> T (1 ) errno 0\" \"attrib (74 . 1) -> T (1 ) errno 0\"
\"attrib (74 . 8) -> T (8 ) errno 0\" \"attrib (74 . 255) -> T (255 ) errno 0\"
\"attrib (11 1.000000 2.000000 ) -> T ((0.000000 0.000000 0.000000 ) ) errno 0\"
\"attrib (11 0.000000 0.000000 0.000000 ) -> T ((0.000000 0.000000 0.000000 ) ) errno 0\"
\"mline (2 . \\\"no such\\\") -> nil (\\\"Standard\\\" ) errno 0\" \"mline (40 . 0) -> T (0.000000 ) errno 0\"
\"mline (40 . -1.500000) -> T (-1.500000 ) errno 0\" \"mline (70 . -1) -> T (255 ) errno 0\"
\"mline (70 . 2) -> T (2 ) errno 0\" \"mline (70 . 64) -> T (64 ) errno 0\" \"mline (71 . -1) -> T (15 ) errno 0\"
\"mline (71 . 2) -> T (3 ) errno 0\" \"mline (71 . 64) -> T (1 ) errno 0\"
\"mline (10 7 8 9 ) -> T ((0.000000 0.000000 0.000000 ) ) errno 0\" \"tolerance (1 . \\\"\\\") -> T (\\\"\\\" ) errno 0\"
\"tolerance (3 . \\\"\\\") -> T (\\\"\\\" ) errno 0\"
\"tolerance (10 1.000000 2.000000 ) -> T ((1.000000 2.000000 0.000000 ) ) errno 0\"
\"tolerance (10 0.000000 0.000000 0.000000 ) -> T ((0.000000 0.000000 0.000000 ) ) errno 0\"
\"tolerance (11 1.000000 2.000000 ) -> T ((1.000000 2.000000 0.000000 ) ) errno 0\"
\"tolerance (11 0.000000 0.000000 0.000000 ) -> T ((0.000000 0.000000 0.000000 ) ) errno 0\"
\"leader (71 . 1.500000) -> T (1 ) errno 0\" \"leader (71 . 1) -> T (1 ) errno 0\" \"leader (71 . 8) -> T (1 ) errno 0\"
\"leader (71 . 255) -> T (1 ) errno 0\" \"leader (72 . 1.500000) -> T (1 ) errno 0\" \"leader (72 . 1) -> T (1 ) errno 0\"
\"leader (72 . 8) -> T (1 ) errno 0\" \"leader (72 . 255) -> T (1 ) errno 0\" \"leader (73 . 1.500000) -> T (1 ) errno 0\"
\"leader (73 . 1) -> T (1 ) errno 0\" \"leader (73 . 8) -> T (8 ) errno 0\" \"leader (73 . 255) -> T (255 ) errno 0\"
\"leader (74 . 1.500000) -> T (1 ) errno 0\" \"leader (74 . 1) -> T (1 ) errno 0\" \"leader (74 . 8) -> T (1 ) errno 0\"
\"leader (74 . 255) -> T (1 ) errno 0\" \"leader (75 . 1.500000) -> T (0 ) errno 0\" \"leader (75 . 1) -> T (0 ) errno 0\"
\"leader (75 . 8) -> T (0 ) errno 0\" \"leader (75 . 255) -> T (0 ) errno 0\" \"leader (40 . 5) -> T (5.000000 ) errno 0\"
\"leader (40 . -1) -> T (-1.000000 ) errno 0\" \"leader (40 . -1.500000) -> T (-1.500000 ) errno 0\"
\"leader (41 . 0) -> T (0.000000 ) errno 0\"
\"leader (10 1.000000 2.000000 ) -> T ((1.000000 2.000000 0.000000 ) (4.000000 0.000000 0.000000 ) (4.000000 3.000000 0.000000 ) ) errno 0\"
\"leader (10 0.000000 0.000000 0.000000 ) -> T ((0.000000 0.000000 0.000000 ) (4.000000 0.000000 0.000000 ) (4.000000 3.000000 0.000000 ) ) errno 0\"
\"leader 77 -> not there\" \"xrecord (280 . -1) -> T (15 ) errno 0\" \"xrecord (280 . 2) -> T (2 ) errno 0\"
\"xrecord (280 . 64) -> T nil errno 0\" \"xrecord (1 . \\\"\\\") -> T (\\\"\\\" ) errno 0\"
\"xrecord (40 . 5) -> T (5.000000 ) errno 0\" \"xrecord (40 . -1) -> T (-1.000000 ) errno 0\"
\"xrecord (40 . -1.500000) -> T (-1.500000 ) errno 0\" \"xrecord (62 . -1) -> T (-1 ) errno 0\"
\"xrecord (62 . 2) -> T (2 ) errno 0\" \"xrecord (62 . 64) -> T (64 ) errno 0\" \"xrecord (70 . -1) -> T (-1 ) errno 0\"
\"xrecord (70 . 2) -> T (2 ) errno 0\" \"xrecord (70 . 64) -> T (64 ) errno 0\" \"xrecord (90 . -1) -> T (-1 ) errno 0\"
\"xrecord (90 . 2) -> T (2 ) errno 0\" \"xrecord (90 . 64) -> T (64 ) errno 0\"
\"xrecord (10 7 8 9 ) -> T ((7.000000 8.000000 9.000000 ) ) errno 0\" \"xrecord (290 . -1) -> T (1 ) errno 0\"
\"xrecord (290 . 2) -> T (1 ) errno 0\" \"xrecord (290 . 64) -> T (1 ) errno 0\"
\"attdef (1 . \\\"\\\") -> T (\\\"\\\" ) errno 0\" \"attdef (2 . \\\"no such\\\") -> T (\\\"no such\\\" ) errno 0\"
\"attdef (3 . \\\"\\\") -> T (\\\"\\\" ) errno 0\" \"attdef (7 . \\\"no such\\\") -> nil (\\\"Standard\\\" ) errno 0\"
\"attdef (40 . 0) -> nil (1.000000 ) errno 0\" \"attdef (70 . 1.500000) -> T (1 ) errno 0\"
\"attdef (70 . 1) -> T (1 ) errno 0\" \"attdef (70 . 8) -> T (8 ) errno 0\" \"attdef (70 . 255) -> T (15 ) errno 0\"
\"attdef (73 . 1.500000) -> T (1 ) errno 0\" \"attdef (73 . 1) -> T (1 ) errno 0\" \"attdef (73 . 8) -> T (8 ) errno 0\"
\"attdef (73 . 255) -> T (255 ) errno 0\" \"attdef (74 . 1.500000) -> T (1 ) errno 0\" \"attdef (74 . 1) -> T (1 ) errno 0\"
\"attdef (74 . 8) -> T (8 ) errno 0\" \"attdef (74 . 255) -> T (255 ) errno 0\" \"3dvertex (70 . 1.500000) -> T (1 ) errno 0\"")))
