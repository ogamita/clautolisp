;;;; record-names-tests.lisp -- a name given in another case is shown as its record has it (probe-names-spelling.lsp and -2,
;;;; probe-attribute-tags.lsp: AutoCAD 2022 and BricsCAD V25, 2026-12-29).

(in-package #:clautolisp.autolisp-builtins-core.tests)

(in-suite autolisp-builtins-core-suite)

(defparameter +records-with-names+
  "(vl-load-com) (setvar \"CMDECHO\" 0) (setvar \"OSMODE\" 0) (setq doc (vla-get-activedocument (vlax-get-acad-object)))
(entmake '((0 . \"LAYER\") (100 . \"AcDbSymbolTableRecord\") (100 . \"AcDbLayerTableRecord\") (2 . \"Lax\") (70 . 0)))
(entmake '((0 . \"LTYPE\") (100 . \"AcDbSymbolTableRecord\") (100 . \"AcDbLinetypeTableRecord\") (2 . \"Ltx\") (70 . 0) (3 . \"\") (72 . 65) (73 . 0) (40 . 0.0)))
(entmake '((0 . \"STYLE\") (100 . \"AcDbSymbolTableRecord\") (100 . \"AcDbTextStyleTableRecord\") (2 . \"Stx\") (70 . 0) (40 . 0.0) (41 . 1.0) (50 . 0.0) (71 . 0) (42 . 2.5) (3 . \"txt\") (4 . \"\")))
(entmake '((0 . \"BLOCK\") (2 . \"Blx\") (70 . 0) (10 0.0 0.0 0.0))) (entmake '((0 . \"LINE\") (8 . \"LAX\") (6 . \"LTX\") (10 0.0 0.0 0.0) (11 4.0 0.0 0.0))) (entmake '((0 . \"ENDBLK\")))
(defun gs (l) (mapcar '(lambda (k) (cdr (assoc k (entget (entlast))))) l))
(defun ln (y t6) (entmake (list '(0 . \"LINE\") (cons 8 y) (cons 6 t6) '(10 0.0 0.0 0.0) '(11 1.0 0.0 0.0))))
(defun rec (tb n g) (cdr (assoc g (tblsearch tb n))))
(defun ob () (vlax-ename->vla-object (entlast)))
")

(defun %names-give (dialects cases)
  (loop for (source value) in cases
        do (loop for dialect in dialects
                 for result = (%dialect-print dialect (concatenate 'string "(progn " +records-with-names+ source ")"))
                 do (is (%same-print-p value result) "~A under ~A: ~A, not ~A" source dialect result value))))

(defun %same-print-p (one other)
  "Like STRING=, but for NIL and T, which BricsCAD prints in capitals."
  (flet ((plain (text) (%with-replaced (%with-replaced text "nil" "NIL") " t " " T ")))
    (string= (plain one) (plain other))))

(defun %with-replaced (text from to)
  (with-output-to-string (out)
    (loop with start = 0
          for place = (search from text :start2 start)
          do (write-string text out :start start :end (or place (length text)))
          while place do (write-string to out) (setf start (+ place (length from))))))

(test names-of-entities-are-those-of-the-records
  (%names-give
   '(:autocad-2022 :bricscad-v25)
   '(("(ln \"lax\" \"LTX\") (gs '(8 6))" "(\"Lax\" \"Ltx\")")
     ("(ln \"lax\" \"byblock\") (gs '(6))" "(\"ByBlock\")")
     ("(ln \"0\" \"CONTINUOUS\") (gs '(6))" "(\"Continuous\")")
     ("(entmake '((0 . \"TEXT\") (8 . \"LAX\") (7 . \"STX\") (10 0.0 0.0 0.0) (40 . 1.0) (1 . \"a\"))) (gs '(8 7 1))" "(\"Lax\" \"Stx\" \"a\")")
     ("(entmake '((0 . \"INSERT\") (8 . \"LAX\") (2 . \"BLX\") (10 0.0 0.0 0.0))) (setq r (gs '(8 2)) d (entget (entlast))) (entmod (subst '(2 . \"blx\") (assoc 2 d) d)) (append r (gs '(2)))"
      "(\"Lax\" \"Blx\" \"Blx\")")
     ("(setq d (entget (cdr (assoc -2 (tblsearch \"BLOCK\" \"BLX\"))))) (list (cdr (assoc 8 d)) (cdr (assoc 6 d)))" "(\"Lax\" \"Ltx\")")
     ("(ln \"0\" \"ByLayer\") (setq d (entget (entlast))) (entmod (append (subst '(8 . \"LAX\") (assoc 8 d) d) '((6 . \"LTX\")))) (gs '(8 6))" "(\"Lax\" \"Ltx\")")
     ("(ln \"0\" \"Continuous\") (vla-put-layer (ob) \"LAX\") (vla-put-linetype (ob) \"LTX\") (list (gs '(8 6)) (vla-get-layer (ob)) (vla-get-linetype (ob)))"
      "((\"Lax\" \"Ltx\") \"Lax\" \"Ltx\")")
     ("(ln \"0\" \"Continuous\") (command \"_.CHPROP\" (entlast) \"\" \"_LA\" \"lax\" \"_LT\" \"ltx\" \"\") (gs '(8 6))" "(\"Lax\" \"Ltx\")")
     ("(command \"_.-INSERT\" \"BLX\" '(0.0 0.0) \"1\" \"1\" \"0\") (gs '(2))" "(\"Blx\")")
     ("(setq s (getvar \"DIMSTYLE\")) (entmake (list '(0 . \"TOLERANCE\") '(100 . \"AcDbEntity\") '(8 . \"LAX\") '(100 . \"AcDbFcf\") (cons 3 (strcase s (= s (strcase s)))) '(10 0.0 0.0 0.0) '(1 . \"a\") '(11 1.0 0.0 0.0))) (list (= s (car (gs '(3)))) (gs '(8)))"
      "(T (\"Lax\"))")
     ;; the applications and the layers of extended data, not its texts
     ("(regapp \"Apx\") (entmake '((0 . \"POINT\") (10 0.0 0.0 0.0) (-3 (\"APX\" (1003 . \"LAX\") (1000 . \"LAX\"))))) (cdr (assoc -3 (entget (entlast) '(\"*\"))))"
      "((\"Apx\" (1003 . \"Lax\") (1000 . \"LAX\")))"))))

(test names-of-records-and-current-ones-are-kept
  (%names-give
   '(:autocad-2022 :bricscad-v25)
   '(("(setvar \"CLAYER\" \"LAX\") (setvar \"CELTYPE\" \"LTX\") (setvar \"TEXTSTYLE\" \"STX\") (command \"_.LINE\" '(0.0 0.0) '(1.0 1.0) \"\") (append (mapcar 'getvar '(\"CLAYER\" \"CELTYPE\" \"TEXTSTYLE\")) (gs '(8 6)))"
      "(\"Lax\" \"Ltx\" \"Stx\" \"Lax\" \"Ltx\")")
     ("(setvar \"CELTYPE\" \"BYBLOCK\") (setq r (getvar \"CELTYPE\")) (setvar \"CELTYPE\" \"bylayer\") (list r (getvar \"CELTYPE\"))" "(\"ByBlock\" \"ByLayer\")")
     ("(command \"_.-LAYER\" \"_S\" \"LAX\" \"\") (getvar \"CLAYER\")" "\"Lax\"")
     ("(command \"_.-LAYER\" \"_M\" \"LAX\" \"\") (list (getvar \"CLAYER\") (rec \"LAYER\" \"lax\" 2))" "(\"Lax\" \"Lax\")")
     ("(entmake '((0 . \"LAYER\") (100 . \"AcDbSymbolTableRecord\") (100 . \"AcDbLayerTableRecord\") (2 . \"Lay2\") (70 . 0) (6 . \"LTX\"))) (setq r (rec \"LAYER\" \"lay2\" 6)) (command \"_.-LAYER\" \"_L\" \"continuous\" \"LAY2\" \"\") (setq r (list r (rec \"LAYER\" \"lay2\" 6))) (vla-put-linetype (vla-item (vla-get-layers doc) \"LAY2\") \"LTX\") (append r (list (rec \"LAYER\" \"lay2\" 6)))"
      "(\"Ltx\" \"Continuous\" \"Ltx\")")
     ;; what has the name follows when only the case changes
     ("(ln \"Lax\" \"Ltx\") (vla-put-name (vla-item (vla-get-layers doc) \"Lax\") \"LAX\") (setq r (list (gs '(8)) (rec \"LAYER\" \"lax\" 2))) (command \"_.-RENAME\" \"_LT\" \"LTX\" \"ltx\") (append r (list (gs '(6)) (rec \"LTYPE\" \"LTX\" 2)))"
      "((\"LAX\") \"LAX\" (\"ltx\") \"ltx\")"))))

(test tags-of-attribute-definitions
  (let ((made "(defun ad (tg) (entmake (list '(0 . \"ATTDEF\") '(10 0.0 0.0 0.0) '(40 . 1.0) '(1 . \"v\") '(3 . \"p\") (cons 2 tg) '(70 . 0)))) "))
    (flet ((give (dialect &rest cases)
             (%names-give (list dialect) (loop for (source value) in cases collect (list (concatenate 'string made source) value)))))
      (give :autocad-2022 '("(ad \"tg\") (gs '(2 1 3))" "(\"TG\" \"v\" \"p\")") '("(ad \"TG\") (setq r (null (ad \"a b\")) d (entget (entlast))) (entmod (subst '(2 . \"new\") (assoc 2 d) d)) (cons r (gs '(2)))" "(T \"new\")"))
      (give :bricscad-v25 '("(ad \"tg\") (gs '(2 1 3))" "(\"tg\" \"v\" \"p\")") '("(ad \"TG\") (setq r (null (ad \"a b\"))) (cons r (gs '(2)))" "(T \"TG\")")))))
