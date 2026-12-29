;;;; names-and-patterns-tests.lisp -- the order of tables, what -PURGE takes of anonymous blocks, and the patterns of names in filters
;;;; and commands (probe-table-order.lsp and -2, probe-purge-anonymous.lsp, probe-wildcards-in-filters.lsp and -2: AutoCAD 2022 and
;;;; BricsCAD V25, 2026-12-29).

(in-package #:clautolisp.autolisp-builtins-core.tests)

(in-suite autolisp-builtins-core-suite)

(defparameter +records-and-blocks+
  "(vl-load-com) (setvar \"CMDECHO\" 0) (setvar \"OSMODE\" 0) (setq doc (vla-get-activedocument (vlax-get-acad-object)))
(defun recs (tb / b l) (setq b (tblnext tb T)) (while b (setq l (cons (cdr (assoc 2 b)) l) b (tblnext tb))) (reverse l))
(defun coll (c / l) (vlax-for o c (setq l (cons (vla-get-name o) l))) (reverse l))
(defun lay (n) (entmake (list '(0 . \"LAYER\") '(100 . \"AcDbSymbolTableRecord\") '(100 . \"AcDbLayerTableRecord\") (cons 2 n) '(70 . 0))))
(defun blk (n) (entmake (list '(0 . \"BLOCK\") (cons 2 n) (cons 70 (if (= n \"*U\") 1 0)) '(10 0.0 0.0 0.0))) (entmake '((0 . \"LINE\") (10 0.0 0.0 0.0) (11 4.0 0.0 0.0))) (entmake '((0 . \"ENDBLK\"))))
(defun in (n) (entmake (list '(0 . \"INSERT\") (cons 2 n) '(10 0.0 0.0 0.0))))
(defun got (f g / s i l) (setq s (ssget \"_X\" f) i 0) (if s (repeat (sslength s) (setq l (cons (cdr (assoc g (entget (ssname s i)))) l) i (1+ i)))) (if l (vl-sort l '<)))
")

(defun %records-give (dialects cases)
  (loop for (source value) in cases
        do (loop for dialect in dialects
                 for result = (%dialect-print dialect (concatenate 'string "(progn " +records-and-blocks+ source ")"))
                 do (is (string-equal value result) "~A under ~A: ~A, not ~A" source dialect result value))))

(test tables-are-in-the-order-in-which-they-were-made
  (%records-give
   '(:autocad-2022 :bricscad-v25)
   '(("(foreach n '(\"ZETA\" \"alpha\" \"MU\" \"Beta\") (lay n) (blk n)) (list (recs \"LAYER\") (coll (vla-get-layers doc)) (recs \"BLOCK\"))"
      "((\"0\" \"ZETA\" \"alpha\" \"MU\" \"Beta\") (\"0\" \"ZETA\" \"alpha\" \"MU\" \"Beta\") (\"ZETA\" \"alpha\" \"MU\" \"Beta\"))")
     ;; a new name keeps the place, a record that is made again goes to the end
     ("(foreach n '(\"ZETA\" \"alpha\" \"MU\" \"Beta\") (lay n)) (vla-delete (vla-item (vla-get-layers doc) \"MU\")) (vla-put-name (vla-item (vla-get-layers doc) \"alpha\") \"X\") (lay \"MU\") (list (recs \"LAYER\") (vla-get-name (vla-item (vla-get-layers doc) 2)))"
      "((\"0\" \"ZETA\" \"X\" \"Beta\" \"MU\") \"X\")")
     ("(list (recs \"LTYPE\") (coll (vla-get-linetypes doc)) (cdr (assoc 2 (tblsearch \"LTYPE\" \"BYLAYER\"))))"
      "((\"Continuous\") (\"ByBlock\" \"ByLayer\" \"Continuous\") \"ByLayer\")")
     ("(list (recs \"VPORT\") (cdr (assoc 2 (tblsearch \"VPORT\" \"*Active\"))))" "(nil \"*Active\")"))))

(test unused-anonymous-blocks-are-purged
  (let ((setup "(blk \"*U\") (blk \"*U\") (blk \"CLP\") (entmake '((0 . \"BLOCK\") (2 . \"*U\") (70 . 1) (10 0.0 0.0 0.0))) (in \"CLP\") (setq u (entmake '((0 . \"ENDBLK\")))) (in \"*U1\")"))
    (%records-give
     '(:autocad-2022 :bricscad-v25)
     (loop for (source value) in '(("(command \"_.-PURGE\" \"_B\" \"*\" \"_N\")" "(\"*U1\")")
                                   ("(command \"_.-PURGE\" \"_A\" \"*\" \"_N\")" "(\"*U1\")")
                                   ("(command \"_.-PURGE\" \"_B\" \"CLP*\" \"_N\")" "(\"*U0\" \"*U1\" \"CLP\" \"*U2\")")
                                   ("(command \"_.-PURGE\" \"_B\" \"`*U*\" \"_N\")" "(\"*U1\" \"CLP\")")
                                   ;; once through: CLP was in use until then
                                   ("(vla-purgeall doc)" "(\"*U1\" \"CLP\")")
                                   ("(vla-purgeall doc) (vla-purgeall doc)" "(\"*U1\")"))
           collect (list (format nil "~A ~A (recs \"BLOCK\")" setup source) value)))
    (%records-give '(:autocad-2022) `((,(format nil "~A (command \"_.-PURGE\" \"_B\" \"*\" \"_Y\" \"_Y\" \"_Y\") (recs \"BLOCK\")" setup) "(\"*U1\" \"CLP\")"))))
  ;; the block of an arrow is in use
  (%records-give '(:autocad-2022)
                 '(("(blk \"ARR\") (setvar \"DIMBLK\" \"ARR\") (command \"_.-DIMSTYLE\" \"_S\" \"DS\") (repeat 2 (vla-purgeall doc)) (recs \"BLOCK\")" "(\"ARR\")"))))

(test filters-take-names-in-any-case
  (let ((setup "(foreach n '(\"A1\" \"a2\" \"ABC\" \"A-B\" \"B1\") (entmake (list '(0 . \"CIRCLE\") (cons 8 n) '(10 0.0 0.0 0.0) '(40 . 1.0)))) (foreach n '(\"A1\" \"a2\" \"A,B\" \"A#\" \"A`B\") (entmake (list '(0 . \"TEXT\") '(8 . \"0\") '(10 0.0 0.0 0.0) '(40 . 1.0) (cons 1 n)))) (blk \"*U\") (blk \"UB\") (in \"*U0\") (in \"UB\") (defun l (p) (got (list '(0 . \"circle\") (cons 8 p)) 8)) (defun x (p) (got (list '(0 . \"TEXT\") (cons 1 p)) 1)) (defun b (p) (got (list '(0 . \"INSERT\") (cons 2 p)) 2))"))
    (flet ((give (dialects cases) (%records-give dialects (loop for (source value) in cases collect (list (concatenate 'string setup source) value)))))
      (give '(:autocad-2022 :bricscad-v25)
            '(("(mapcar 'l '(\"a1\" \"A#\" \"A.@\" \"~a*\" \"A[~1]\" \"A1,~A*\" \"@#\" \"`A1\"))"
               "((\"A1\") (\"A1\" \"a2\") (\"A-B\") (\"B1\") (\"a2\") (\"A1\" \"B1\") (\"A1\" \"B1\" \"a2\") (\"A1\"))")
              ;; the text itself is taken too
              ("(list (x \"A,B\") (x \"A`,B\") (x \"A`#\") (x \"A``B\") (x \"A[`,]B\"))" "((\"A,B\") (\"A,B\") (\"A#\") (\"A`B\") (\"A,B\" \"A`B\"))")
              ("(mapcar 'b '(\"`*U*\" \"UB,`*u*\" \"u*\"))" "((\"*U0\") (\"*U0\" \"UB\") (\"UB\"))")
              ;; no text is taken by an operator, a layer is frozen by a pattern
              ("(list (got '((0 . \"TEXT\") (-4 . \"/=\") (1 . \"Z*\")) 1) (got '((0 . \"TEXT\") (-4 . \"=\") (1 . \"A1\")) 1) (got '((5 . \"*\")) 5))" "(nil nil nil)")
              ("(command \"_.-LAYER\" \"_F\" \"a#,~A*,`0\" \"\") (vl-remove-if-not '(lambda (n) (= 1 (logand 1 (cdr (assoc 70 (tblsearch \"LAYER\" n)))))) (recs \"LAYER\"))"
               "(\"A1\" \"a2\" \"B1\")")
              ("(regapp \"Apx\") (entmake '((0 . \"POINT\") (10 0.0 0.0 0.0) (-3 (\"Apx\" (1070 . 1))))) (mapcar '(lambda (p) (length (got (list (list -3 (list p))) 0))) '(\"apx\" \"A@@\" \"X,`Apx\"))" "(1 1 1)")))
      (give '(:autocad-2022)
            '(("(list (x \"a*\") (x \"a1\") (x \"A#\") (b \"*\") (b \"~UB\") (b \"*U0\"))" "((\"a2\") nil (\"A#\" \"A1\") (\"UB\") nil nil)")
              ("(length (got '((100 . \"AcDbText\")) 0))" "12")))
      (give '(:bricscad-v25)
            '(("(list (x \"a*\") (x \"a1\") (x \"A#\") (b \"*\") (b \"~UB\") (b \"*U0\"))"
               "((\"A#\" \"A,B\" \"A1\" \"A`B\" \"a2\") (\"A1\") (\"A#\" \"A1\" \"a2\") (\"*U0\" \"UB\") (\"*U0\") (\"*U0\"))")
              ("(length (got '((100 . \"acdbtext\")) 0))" "5"))))))

(test wcmatch-as-both-products
  (let ((source "(mapcar '(lambda (l) (wcmatch (car l) (cadr l))) '((\"A,B\" \"A`,B\") (\"A,B\" \"A,B\") (\"A-B\" \"*[~A-Z]*\") (\"A,B\" \"A[`,]B\") (\"A]B\" \"A[]]B\") (\"A1\" \"A[1\") (\"A\" \"[\") (\"-\" \"[A-C]\") (\"-\" \"[-C]\") (\"\" \"~*\")))"))
    (is (string-equal "(T nil T T T nil nil nil T nil)" (%dialect-print :autocad-2022 source)))
    (is (string-equal "(T nil T T nil T nil nil T nil)" (%dialect-print :bricscad-v25 source)))))
