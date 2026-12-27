(in-package #:clautolisp.autolisp-builtins-core.tests)

(in-suite autolisp-builtins-core-suite)

;;;; COPYBASE, COPYCLIP, CUTCLIP, PASTECLIP, PASTEORIG, PASTEBLOCK (cador/source/command-clipboard.lisp), from the documentation

(defparameter +clipboard-prelude+
  "(progn (setvar \"CMDECHO\" 0) (setvar \"OSMODE\" 0) (setvar \"INSUNITS\" 4)
 (defun sm (e / d) (setq d (entget e)) (vl-remove nil (mapcar '(lambda (c) (cdr (assoc c d))) '(0 8 10 11 40))))
 (defun al (/ s i r) (if (setq s (ssget \"_X\")) (progn (setq i 0) (repeat (sslength s) (setq r (cons (sm (ssname s i)) r) i (1+ i))))) r)
 (defun ly (n c) (entmake (list '(0 . \"LAYER\") '(100 . \"AcDbSymbolTableRecord\") '(100 . \"AcDbLayerTableRecord\") (cons 2 n) '(70 . 0) (cons 62 c) '(6 . \"Continuous\")))))
")

(defun %clipboard-print (context source)
  (autolisp-string-value (%md-turn context (format nil "(vl-prin1-to-string (progn ~A))" source))))

(defun %clipboard-context ()
  (let ((context (%md-context)))
    (%md-turn context +clipboard-prelude+)
    (%md-turn context "(progn (ly \"LA\" 1)
 (setq l1 (entmakex '((0 . \"LINE\") (8 . \"LA\") (10 1.0 2.0 0.0) (11 5.0 6.0 0.0))) c1 (entmakex '((0 . \"CIRCLE\") (10 20.0 20.0 0.0) (40 . 3.0)))))")
    context))

(test copyclip-and-pasteclip-copy-by-the-lower-left-corner
  (let ((context (%clipboard-context)))
    (flet ((gives (expected source) (let ((got (%clipboard-print context source))) (is (equal expected got) "~A gives ~A" source got))))
      ;; nothing there yet
      (gives "2" "(command \"_.PASTECLIP\" \"0,0\") (length (al))")
      (gives "(\"LINE\" \"LA\" (101.0 102.0 0.0) (105.0 106.0 0.0))" "(command \"_.COPYCLIP\" l1 \"\") (command \"_.PASTECLIP\" \"101,102\") (sm (entlast))")
      (gives "(\"LINE\" \"LA\" (1.0 2.0 0.0) (5.0 6.0 0.0))" "(sm l1)")
      (gives "(\"CIRCLE\" \"0\" (0.0 0.0 0.0) 3.0)" "(command \"_.COPYBASE\" \"20,20\" c1 \"\") (command \"_.PASTECLIP\" \"0,0\") (sm (entlast))")
      ;; the same again, and one step of UNDO
      (gives "(5 4)" "(command \"_.PASTECLIP\" \"9,9\") (list (length (al)) (progn (command \"_.UNDO\" \"1\") (length (al))))")
      ;; it comes from this drawing
      (gives "4" "(command \"_.PASTEORIG\") (length (al))")
      ;; an unfinished selection changes nothing
      (gives "(\"CIRCLE\" \"0\" (7.0 7.0 0.0) 3.0)" "(command \"_.COPYCLIP\" l1) (command) (command \"_.PASTECLIP\" \"7,7\") (sm (entlast))"))))

(test cutclip-erases-what-it-takes
  (let ((context (%clipboard-context)))
    (flet ((gives (expected source) (let ((got (%clipboard-print context source))) (is (equal expected got) "~A gives ~A" source got))))
      (gives "1" "(command \"_.CUTCLIP\" c1 \"\") (length (al))")
      (gives "(\"CIRCLE\" \"0\" (3.0 3.0 0.0) 3.0)" "(command \"_.PASTECLIP\" \"0,0\") (sm (entlast))")
      (gives "3" "(command \"_.OOPS\") (length (al))"))))

(test pasteblock-makes-a-block
  (let ((context (%clipboard-context)))
    (is (equal "((\"INSERT\" \"0\" (50.0 50.0 0.0)) T (0.0 0.0 0.0) (\"CIRCLE\" \"0\" (3.0 3.0 0.0) 3.0) 1)"
               (%clipboard-print context "(command \"_.COPYCLIP\" c1 \"\") (command \"_.PASTEBLOCK\" \"50,50\")
 (setq i (entlast) n (cdr (assoc 2 (entget i))) b (tblsearch \"BLOCK\" n))
 (list (sm i) (wcmatch n \"A$C*\") (cdr (assoc 10 b)) (sm (cdr (assoc -2 b))) (if (entnext (cdr (assoc -2 b))) 2 1))")))))

(test pasted-dimensions-have-a-block-of-their-own
  (let ((context (%clipboard-context)))
    (is (equal "(nil (10.0 5.0 0.0) (10.0 105.0 0.0) T)"
               (%clipboard-print context "(command \"_.DIMLINEAR\" \"0,0\" \"10,0\" \"5,5\")
 (defun f (e) (sm (cdr (assoc -2 (tblsearch \"BLOCK\" (cdr (assoc 2 (entget e))))))))
 (setq d (entlast) before (f d))
 (command \"_.COPYBASE\" \"0,0\" d \"\") (command \"_.PASTECLIP\" \"0,100\") (setq e (entlast))
 (list (= (cdr (assoc 2 (entget d))) (cdr (assoc 2 (entget e)))) (cdr (assoc 10 (entget d))) (cdr (assoc 10 (entget e))) (equal before (f d)))")))))

(test the-clipboard-keeps-the-axes-of-the-ucs
  (let ((context (%clipboard-context)))
    (is (equal "((\"LINE\" \"LA\" (2.0 -1.0 0.0) (6.0 -5.0 0.0)) (\"LINE\" \"LA\" (1.0 2.0 0.0) (5.0 6.0 0.0)))"
               (%clipboard-print context "(command \"_.UCS\" \"_Z\" \"90\") (command \"_.COPYBASE\" \"0,0\" l1 \"\")
 (command \"_.UCS\" \"_W\") (command \"_.PASTECLIP\" \"0,0\") (setq a (sm (entlast)))
 (command \"_.UCS\" \"_Z\" \"90\") (command \"_.PASTECLIP\" \"0,0\") (list a (sm (entlast)))")))))

(test the-clipboard-goes-from-drawing-to-drawing
  (let ((context (%clipboard-context)))
    (%md-turn context "(command \"_.COPYBASE\" \"1,2\" l1 c1 \"\")")
    (%md-turn context "(command \"_.NEW\" \"\")")
    (%md-turn context +clipboard-prelude+)
    (flet ((gives (expected source) (let ((got (%clipboard-print context source))) (is (equal expected got) "~A gives ~A" source got))))
      (gives "(nil nil)" "(list (al) (tblsearch \"LAYER\" \"LA\"))")
      ;; where they were, with the layer
      (gives "(((\"LINE\" \"LA\" (1.0 2.0 0.0) (5.0 6.0 0.0)) (\"CIRCLE\" \"0\" (20.0 20.0 0.0) 3.0)) 1)"
             "(command \"_.PASTEORIG\") (list (al) (cdr (assoc 62 (tblsearch \"LAYER\" \"LA\"))))")
      (gives "(\"CIRCLE\" \"0\" (19.0 18.0 0.0) 3.0)" "(command \"_.PASTECLIP\" \"0,0\") (sm (entlast))")
      ;; millimetres in a drawing in metres
      (gives "T" "(setvar \"INSUNITS\" 6) (command \"_.PASTECLIP\" \"0,0\") (equal (sm (entlast)) '(\"CIRCLE\" \"0\" (0.019 0.018 0.0) 0.003) 1e-9)")
      (gives "(\"INSERT\" 0.001 0.001)" "(command \"_.PASTEBLOCK\" \"0,0\") (mapcar '(lambda (c) (cdr (assoc c (entget (entlast))))) '(0 41 42))"))))
