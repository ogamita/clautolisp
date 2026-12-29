;;;; valid-names-tests.lisp -- the names that records may have (probe-valid-names.lsp and -2: AutoCAD 2022 and BricsCAD V25, 2026-12-29).

(in-package #:clautolisp.autolisp-builtins-core.tests)

(in-suite autolisp-builtins-core-suite)

(defparameter +names-tried+
  "(vl-load-com) (setvar \"CMDECHO\" 0) (setvar \"OSMODE\" 0) (setq doc (vla-get-activedocument (vlax-get-acad-object)) lys (vla-get-layers doc))
(defun recs (tb / b l) (setq b (tblnext tb T)) (while b (setq l (cons (cdr (assoc 2 b)) l) b (tblnext tb))) (reverse l))
(defun lay (n) (entmake (list '(0 . \"LAYER\") '(100 . \"AcDbSymbolTableRecord\") '(100 . \"AcDbLayerTableRecord\") (cons 2 n) '(70 . 0))))
(defun blk (n fl) (entmake (list '(0 . \"BLOCK\") (cons 2 n) (cons 70 fl) '(10 0.0 0.0 0.0))) (entmake '((0 . \"POINT\") (10 0.0 0.0 0.0))) (entmake '((0 . \"ENDBLK\"))))
(defun ln (y) (entmake (list '(0 . \"LINE\") (cons 8 y) '(10 0.0 0.0 0.0) '(11 1.0 0.0 0.0))))
(defun try (f / r) (setq r (vl-catch-all-apply f)) (if (vl-catch-all-error-p r) 'err r))
(defun adds (c n) (try '(lambda () (vla-get-name (vla-add c n)))))
")

(defun %names-tried-give (dialects &rest cases)
  (loop for (source value) in cases
        do (loop for dialect in dialects
                 for result = (%dialect-print dialect (concatenate 'string "(progn " +names-tried+ source ")"))
                 do (is (string-equal value result) "~A under ~A: ~A, not ~A" source dialect result value))))

(test snvalid-and-regapp-refuse-blanks-at-the-ends
  (%names-tried-give '(:autocad-2022 :bricscad-v25)
    '("(mapcar 'snvalid (list \"\" \" \" \"a \" \" b\" \"a b\" \"a\\tb\" \"a\\nb\" \"a|b\" \"a.b\"))" "(NIL NIL NIL NIL T NIL NIL NIL T)")
    '("(list (snvalid \"a|b\" 1) (snvalid \"a \" 1))" "(T NIL)")
    '("(mapcar 'regapp (list \" \" \"a \" \" b\" \"a\\tb\"))" "(NIL NIL NIL NIL)"))
  (%names-tried-give '(:autocad-2022) '("(regapp \"a|b\")" "NIL"))
  (%names-tried-give '(:bricscad-v25) '("(regapp \"a|b\")" "\"a|b\"")))

(test records-and-layers-of-entities-with-odd-names
  (%names-tried-give '(:autocad-2022 :bricscad-v25)
    '("(list (null (lay \"a\\tb\")) (null (lay \"a \")) (null (lay \"a b\")) (recs \"LAYER\"))" "(T T NIL (\"0\" \"a b\"))")
    '("(list (null (blk \"a\\tb\" 0)) (recs \"BLOCK\"))" "(T NIL)")
    '("(list (null (ln \" \")) (null (ln \"a\\nb\")) (null (ln \"a<b\")) (null (ln \"a|b\")) (recs \"LAYER\"))" "(T T T NIL (\"0\" \"a|b\"))")
    '("(ln \"0\") (setq r (mapcar '(lambda (n) (setq d (entget (entlast))) (null (entmod (subst (cons 8 n) (assoc 8 d) d)))) (list \" e\" \"e \" \"a\\tb\" \"a<b\" \"a|b\"))) (list r (cdr (assoc 8 (entget (entlast)))))"
      "((T T T T NIL) \"a|b\")")
    '("(entmake '((0 . \"STYLE\") (100 . \"AcDbSymbolTableRecord\") (100 . \"AcDbTextStyleTableRecord\") (2 . \"*s\") (70 . 0) (40 . 0.0) (41 . 1.0) (50 . 0.0) (71 . 0) (42 . 2.5) (3 . \"txt\") (4 . \"\")))" "NIL")
    '("(lay \"rem\") (setq d (entget (tblobjname \"LAYER\" \"rem\"))) (list (mapcar '(lambda (n) (null (entmod (subst (cons 2 n) (assoc 2 d) d)))) (list \"a<b\" \" e\" \"e \" \"a\\tb\" \"a|b\")) (recs \"LAYER\"))"
      "((T T T T T) (\"0\" \"rem\"))"))
  (%names-tried-give '(:autocad-2022)
    '("(list (null (ln \" b\")) (null (ln \"b \")) (recs \"LAYER\"))" "(T T (\"0\"))")
    ;; made, but not given with the others
    '("(list (null (lay \"*b\")) (null (tblsearch \"LAYER\" \"*b\")) (null (tblobjname \"LAYER\" \"*b\")) (recs \"LAYER\") (vla-get-count lys) (null (lay \"*b\")) (try '(lambda () (setvar \"CLAYER\" \"*b\"))))"
      "(NIL NIL NIL (\"0\") 1 T ERR)"))
  (%names-tried-give '(:bricscad-v25)
    '("(list (null (ln \" b\")) (null (ln \"c \")) (cdr (assoc 8 (entget (entlast)))) (recs \"LAYER\"))" "(NIL NIL \"c\" (\"0\" \"b\" \"c\"))")
    '("(list (null (lay \"*b\")) (null (tblsearch \"LAYER\" \"*b\")) (null (ln \"*c\")) (recs \"LAYER\"))" "(T T NIL (\"0\" \"*c\"))")))

(test blocks-whose-name-begins-with-a-star-get-a-number
  (%names-tried-give '(:autocad-2022)
    '("(list (blk \"*U\" 0) (blk \"*a\" 0) (blk \"*U7\" 0) (recs \"BLOCK\"))" "(NIL NIL NIL NIL)")
    '("(setq l (list (blk \"*U\" 1) (blk \"*u\" 1) (blk \"*a\" 1) (blk \"*D\" 1) (blk \"*T\" 1))) (list (mapcar '(lambda (n) (substr n 1 2)) l) (equal l (recs \"BLOCK\")))"
      "((\"*U\" \"*U\" \"*U\" \"*U\" \"*U\") T)")
    ;; the name of one that is there: it is defined again
    '("(setq a (blk \"*U\" 1)) (list (= a (blk a 1)) (length (recs \"BLOCK\")))" "(T 1)"))
  (%names-tried-give '(:bricscad-v25)
    '("(setq l (list (blk \"*U\" 0) (blk \"*U\" 1) (blk \"*u\" 0) (blk \"*a\" 1) (blk \"*D\" 0) (blk \"*T\" 1))) (list (mapcar '(lambda (n) (list (substr n 1 2) (/= \"\" (substr n 3)))) l) (equal l (recs \"BLOCK\")))"
      "(((\"*U\" T) (\"*U\" T) (\"*u\" T) (\"*a\" T) (\"*D\" T) (\"*T\" T)) T)")
    '("(setq a (blk \"*U\" 1)) (list (= a (blk a 1)) (length (recs \"BLOCK\")))" "(NIL 2)"))
  (%names-tried-give '(:autocad-2022 :bricscad-v25)
    '("(setq n (vla-get-name (setq b (vla-add (vla-get-blocks doc) (vlax-3d-point 0.0 0.0 0.0) \"*b\")))) (list (substr n 1 2) (/= \"\" (substr n 3)))" "(\"*b\" T)")
    '("(setq b (vla-add (vla-get-blocks doc) (vlax-3d-point 0.0 0.0 0.0) \"BR\")) (vla-put-name b \"*b\") (setq n (vla-get-name b)) (list (substr n 1 2) (/= \"\" (substr n 3)))" "(\"*b\" T)")))

(test collections-refuse-odd-names
  (%names-tried-give '(:autocad-2022 :bricscad-v25)
    '("(mapcar '(lambda (c) (mapcar '(lambda (n) (adds c n)) (list \"a<b\" \" c\" \"c \" \" \" \"a\\tb\" \"a|b\" \"*b\" \"\"))) (list (vla-get-textstyles doc) (vla-get-linetypes doc) (vla-get-dimstyles doc) (vla-get-registeredapplications doc)))"
      "((ERR ERR ERR ERR ERR \"a|b\" ERR ERR) (ERR ERR ERR ERR ERR \"a|b\" ERR ERR) (ERR ERR ERR ERR ERR \"a|b\" ERR ERR) (ERR ERR ERR ERR ERR \"a|b\" ERR ERR))")
    '("(mapcar '(lambda (n) (adds lys n)) (list \"a<b\" \" c\" \"c \" \" \" \"a\\tb\" \"a|b\" \"\"))" "(ERR ERR ERR ERR ERR \"a|b\" ERR)")
    '("(setq y (vla-add lys \"ren\")) (list (mapcar '(lambda (n) (try '(lambda () (vla-put-name y n) (vla-get-name y)))) (list \"a<b\" \" c\" \"a\\tb\" \"a|b\")) (recs \"LAYER\"))"
      "((ERR ERR ERR \"a|b\") (\"0\" \"a|b\"))"))
  (%names-tried-give '(:autocad-2022) '("(setq y (vla-add lys \"ren\")) (try '(lambda () (vla-put-name y \"*b\")))" "ERR"))
  (%names-tried-give '(:bricscad-v25) '("(setq y (vla-add lys \"ren\")) (vla-put-name y \"*b\") (list (adds lys \"*a\") (recs \"LAYER\"))" "(\"*a\" (\"0\" \"*b\" \"*a\"))")))

(test commands-refuse-odd-names
  (%names-tried-give '(:autocad-2022 :bricscad-v25)
    '("(command \"_.-LAYER\" \"_N\" \"p,a<b,a\\tb,a|b,*b,r\" \"_N\" \" s ,t \" \"\") (recs \"LAYER\")" "(\"0\" \"p\" \"r\" \"s\" \"t\")")
    '("(command \"_.-LAYER\" \"_M\" \" e\" \"\") (list (getvar \"CLAYER\") (recs \"LAYER\"))" "(\"e\" (\"0\" \"e\"))")
    '("(foreach n '(\"a<b\" \"a|b\" \"*b\") (entmake '((0 . \"POINT\") (10 0.0 0.0 0.0))) (command \"_.-BLOCK\" n '(0.0 0.0) (entlast) \"\")) (recs \"BLOCK\")" "NIL")
    '("(foreach n '(\"a<b\" \"a|b\" \"*b\") (command \"_.-STYLE\" n \"txt\" \"0\" \"1\" \"0\" \"_N\" \"_N\" \"_N\")) (vl-remove-if-not '(lambda (n) (wcmatch n \"*b\")) (recs \"STYLE\"))" "NIL")
    '("(lay \"ren\") (foreach n '(\"a<b\" \"a\\tb\" \"a|b\" \"*b\") (command \"_.-RENAME\" \"_LA\" \"ren\" n) (command)) (recs \"LAYER\")" "(\"0\" \"ren\")"))
  (%names-tried-give '(:autocad-2022)
    '("(lay \"ren\") (command \"_.-RENAME\" \"_LA\" \"ren\" \" e\") (command) (entmake '((0 . \"POINT\") (10 0.0 0.0 0.0))) (command \"_.-BLOCK\" \" e\" '(0.0 0.0) (entlast) \"\") (list (recs \"LAYER\") (recs \"BLOCK\"))"
      "((\"0\" \"ren\") NIL)"))
  (%names-tried-give '(:bricscad-v25)
    '("(lay \"ren\") (command \"_.-RENAME\" \"_LA\" \"ren\" \" e\") (entmake '((0 . \"POINT\") (10 0.0 0.0 0.0))) (command \"_.-BLOCK\" \" e\" '(0.0 0.0) (entlast) \"\") (list (recs \"LAYER\") (recs \"BLOCK\"))"
      "((\"0\" \"e\") (\"e\"))")))
