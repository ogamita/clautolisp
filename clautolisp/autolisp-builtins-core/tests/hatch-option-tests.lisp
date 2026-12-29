(in-package #:clautolisp.autolisp-builtins-core.tests)

(in-suite autolisp-builtins-core-suite)

;;;; The options of -HATCH as AutoCAD 2022 has them: the expected values are its answers to probes/sunset/hatch-options.scr.

(defparameter +hatch-option-prelude+ "(setvar \"CMDECHO\" 0) (setvar \"OSMODE\" 0)
  (foreach v '((\"HPNAME\" . \"ANSI31\") (\"HPSCALE\" . 1.0) (\"HPANG\" . 0.0) (\"HPISLANDDETECTION\" . 1) (\"HPDRAWORDER\" . 3)) (setvar (car v) (cdr v)))
  (defun rn (x) (cond ((= 'REAL (type x)) (/ (fix (+ (* 1000.0 x) (if (< x 0) -0.5 0.5))) 1000.0)) ((and x (listp x)) (cons (rn (car x)) (rn (cdr x)))) (T x)))
  (defun box (x) (entmake (list '(0 . \"LWPOLYLINE\") '(100 . \"AcDbEntity\") '(100 . \"AcDbPolyline\") '(90 . 4) '(70 . 1) (list 10 x 0.0) (list 10 (+ x 20.0) 0.0) (list 10 (+ x 20.0) 10.0) (list 10 x 10.0))) (entlast))
  (defun cir (r) (entmake (list '(0 . \"CIRCLE\") '(10 310.0 5.0 0.0) (cons 40 r))) (entlast))
  (defun hatch (toks / e r) (setq e (entlast)) (command \"_.-HATCH\")
    (foreach k toks (command k)) (if (/= 0 (logand 3 (getvar \"CMDACTIVE\"))) (command))
    (while (setq e (entnext e)) (setq r (cons e r))) (reverse r))
  (defun of (e codes) (rn (vl-remove-if-not (function (lambda (g) (member (car g) codes))) (entget e '(\"*\")))))
  (defun order ( / d s k r) (setq d (cdr (assoc 360 (entget (cdr (assoc 330 (reverse (entget b))))))) s (if d (dictsearch d \"ACAD_SORTENTS\")))
    (foreach g s (cond ((= 331 (car g)) (setq k (cdr g))) ((and k (= 5 (car g))) (setq r (cons (cons (cdr g) (cdr (assoc 0 (entget k)))) r) k nil))))
    (mapcar 'cdr (vl-sort r '(lambda (x y) (< (car x) (car y))))))
  (command \"_.ERASE\" \"_ALL\" \"\") (setq p '(301.0 1.0 0.0) b (box 300.0))")

(defun %hatch-print (dialect source)
  (%activex-print dialect (format nil "(progn ~A ~A)" +hatch-option-prelude+ source)))

(defmacro %hatch-answers (&rest rows)
  "Each row: a program and what AutoCAD gives for it."
  `(progn ,@(loop for (source expected) in rows
                  collect `(is (equal ,expected (%hatch-print :autocad-2022 ,source))))))

(test hatch-islands-and-rays
  (%hatch-answers
   ("(cir 4.0) (cir 2.0) (mapcar '(lambda (s) (setq e (car (hatch (list \"_A\" \"_S\" s \"\" p \"\")))) (list (of e '(91 92 75)) (getvar \"HPISLANDDETECTION\"))) '(\"_N\" \"_O\" \"_I\"))"
    "((((91 . 3) (92 . 7) (92 . 22) (92 . 6) (75 . 0)) 0) (((91 . 3) (92 . 7) (92 . 22) (92 . 6) (75 . 1)) 1) (((91 . 3) (92 . 7) (92 . 22) (92 . 6) (75 . 2)) 2))")
   ("(setq c (cir 4.0) d (cir 2.0)) (of (car (hatch (list \"_S\" b c d \"\" \"\"))) '(91 92))" "((91 . 3) (92 . 1) (92 . 16) (92 . 16))")
   ("(setq c (cir 4.0) d (cir 2.0)) (of (car (hatch (list \"_S\" b c d \"\" \"_B\" c \"\" \"\"))) '(91 92 40))"
    "((91 . 2) (92 . 1) (92 . 16) (40 . 2.0))")
   ;; the outline begins where the side met by the ray ends
   ("(cir 4.0) (setq r (mapcar '(lambda (w) (setq e (car (hatch (list \"_A\" \"_I\" \"_N\" w \"\" '(303.0 4.0 0.0) \"\")))) (if e (cadr (of e '(10))))) '(\"+X\" \"-X\" \"+Y\" \"-Y\" \"_N\"))) (list r (getvar \"HPISLANDDETECTIONMODE\"))"
    "((nil (10 300.0 0.0 0.0) (10 300.0 10.0 0.0) (10 320.0 0.0 0.0) (10 300.0 0.0 0.0)) 0)")
   ("(cir 4.0) (of (car (hatch (list \"_A\" \"_I\" \"_N\" \"_A\" 45.0 \"\" '(303.0 4.0 0.0) \"\"))) '(91 92))" "((91 . 1) (92 . 7))")
   ("(setq c (cir 4.0)) (cir 2.0) (mapcar '(lambda (e) (of e '(91))) (append (hatch (list \"_A\" \"_B\" \"_N\" b \"\" \"\" p \"\")) (hatch (list \"_A\" \"_B\" \"_N\" b c \"\" \"\" p \"\")) (hatch (list p \"\"))))"
    "(((91 . 1)) ((91 . 2)) ((91 . 3)))")))

(test hatch-draw-order
  (%hatch-answers
   ("(setq c (box 330.0)) (mapcar '(lambda (w) (setq e (car (hatch (list \"_DR\" w p \"\"))) r (list (order) (getvar \"HPDRAWORDER\"))) (entdel e) r) '(\"_N\" \"_F\" \"_B\" \"_H\" \"_D\"))"
    "((nil 0) (nil 2) ((\"HATCH\" \"LWPOLYLINE\" \"LWPOLYLINE\") 1) ((\"HATCH\" \"LWPOLYLINE\" \"LWPOLYLINE\") 3) ((\"HATCH\" \"LWPOLYLINE\") 4))")))

(test hatch-origins
  (%hatch-answers
   ("(setq r nil) (foreach o (list (list \"_S\" '(303.0 2.0 0.0) \"_N\") (list \"_S\" '(303.0 2.0 0.0) \"_Y\") '(\"_D\" \"_L\" \"_N\") '(\"_D\" \"_I\" \"_N\") '(\"_D\" \"_E\" \"_N\") '(\"_D\" \"_C\" \"_N\") '(\"_D\" \"_R\" \"_Y\") '(\"_U\"))
       (setq e (car (hatch (append '(\"_O\") o (list p \"\")))) r (cons (append (mapcar 'cdr (of e '(43 44))) (rn (getvar \"HPORIGIN\")) (list (getvar \"HPORIGINMODE\"))) r))) (reverse r)"
    "((303.0 2.0 0.0 0.0 0) (303.0 2.0 303.0 2.0 0) (300.0 0.0 303.0 2.0 1) (320.0 10.0 303.0 2.0 3) (300.0 10.0 303.0 2.0 4) (310.0 5.0 303.0 2.0 5) (320.0 0.0 320.0 0.0 0) (320.0 0.0 320.0 0.0 0))")
   ;; one origin for all the hatches of a command, also when they are separate
   ("(setq c (box 330.0)) (mapcar '(lambda (e) (of e '(91 43 44))) (hatch (list \"_O\" \"_D\" \"_L\" \"_N\" \"_A\" \"_H\" \"_Y\" \"\" p '(331.0 1.0 0.0) \"\")))"
    "(((91 . 1) (43 . 300.0) (44 . 0.0)) ((91 . 1) (43 . 300.0) (44 . 0.0)))")))

(test hatch-looks
  (%hatch-answers
   ("(of (car (hatch (list \"_CO\" 3 5 p \"\"))) '(8 62 420 -3))"
    "((8 . \"0\") (62 . 3) (-3 (\"HATCHBACKGROUNDCOLOR\" (1071 . -1023410171) (1000 . \"\") (1000 . \"\")) (\"GradientColor1ACI\" (1070 . 5)) (\"GradientColor2ACI\" (1070 . 2)) (\"ACAD\" (1010 0.0 0.0 0.0))))")
   ("(setq e (car (hatch (list \"_CO\" \"_T\" \"10,20,30\" \"_T\" \"40,50,60\" p \"\"))) f (car (hatch (list p \"\")))) (list (of e '(62 420)) (of f '(62 420)) (cadr (cadr (assoc -3 (entget f '(\"HATCHBACKGROUNDCOLOR\"))))) (getvar \"HPCOLOR\") (of (car (hatch (list \"_CO\" \".\" \".\" p \"\"))) '(62 420)) (getvar \"HPCOLOR\"))"
    "(((62 . 168) (420 . 660510)) ((62 . 168) (420 . 660510)) (1071 . -1037553092) \"RGB:10,20,30\" nil \".\")")
   ("(setvar \"CECOLOR\" \"1\") (setq r (list (of (car (hatch (list \"_CO\" \"_BYLAYER\" \".\" p \"\"))) '(62)) (of (car (hatch (list \"_CO\" \"_BYBLOCK\" \".\" p \"\"))) '(62)) (of (car (hatch (list \"_CO\" \".\" \".\" p \"\"))) '(62)))) (setvar \"CECOLOR\" \"BYLAYER\") r"
    "(nil ((62 . 0)) ((62 . 1)))")
   ("(entmake '((0 . \"LAYER\") (100 . \"AcDbSymbolTableRecord\") (100 . \"AcDbLayerTableRecord\") (2 . \"HHL\") (70 . 0))) (setq e (car (hatch (list \"_T\" 40 \"_LA\" \"HHL\" p \"\")))) (list (of e '(8 440)) (getvar \"HPTRANSPARENCY\") (getvar \"HPLAYER\") (of (car (hatch (list \"_LA\" \".\" \"_T\" \".\" p \"\"))) '(8 440)))"
    "(((8 . \"HHL\") (440 . 33554585)) \"40\" \"HHL\" ((8 . \"0\")))")
   ("(setq e (car (hatch (list \"_AN\" \"_Y\" p \"\")))) (list (caadr (assoc -3 (entget e '(\"AcadAnnotative\")))) (length (of e '(360))) (getvar \"HPANNOTATIVE\"))"
    "(\"AcadAnnotative\" 1 1)")))

(test hatch-patterns-and-gradients
  (%hatch-answers
   ("(setq e (car (hatch (list \"_P\" \"_U\" 30.0 0.5 \"_Y\" p \"\")))) (list (of e '(2 76 52 41 77 78 53 45 46)) (getvar \"HPNAME\") (getvar \"HPSPACE\") (getvar \"HPDOUBLE\") (getvar \"HPSCALE\"))"
    "(((2 . \"_U\") (76 . 0) (52 . 0.524) (41 . 0.5) (77 . 1) (78 . 2) (53 . 0.524) (45 . -0.25) (46 . 0.433) (53 . 2.094) (45 . -0.433) (46 . -0.25)) \"_U\" 0.5 1 1.0)")
   ;; a gradient is for one command, what was said of it stays
   ("(setq e (car (hatch (list \"_P\" \"_G\" \"GR_SPHER\" 30.0 \"_N\" p \"\")))) (list (of e '(2 70 78 450 460 461 452 462 63 421 470)) (getvar \"HPNAME\") (getvar \"GFNAME\") (getvar \"GFSHIFT\") (of (car (hatch (list p \"\"))) '(2)))"
    "(((2 . \"SOLID,_O\") (70 . 1) (450 . 1) (460 . 0.524) (461 . 1.0) (452 . 0) (462 . 1.0) (63 . 5) (421 . 255) (63 . 2) (421 . 16776960) (470 . \"SPHERICAL\")) \"ANSI31\" 4 1 ((2 . \"ANSI31\")))")
   ("(mapcar '(lambda (s) (cddr (mapcar 'cdr (of (car (hatch (append '(\"_P\" \"_G\" \"_S\") s (list p \"\")))) '(452 462 63 421))))) '((3 0.3) (3 \"\") (3 0.5) (3 1.0) (3 0.0) (30 0.7)))"
    "((3 65280 94 39168) (3 65280 94 39168) (3 65280 3 65280) (3 65280 7 16777215) (3 65280 18 0) (30 16744192 31 16757606))")
   ("(of (car (hatch (list \"_P\" \"_G\" \"_T\" \"_T\" \"10,20,30\" 4 p \"\"))) '(452 462 63 421 -3))"
    "((452 . 0) (462 . 1.0) (63 . 168) (421 . 660510) (63 . 4) (421 . 65535) (-3 (\"GradientColor2ACI\" (1070 . 4)) (\"ACAD\" (1010 0.0 0.0 0.0))))")))

(test hatch-boundaries-kept-and-separate
  (%hatch-answers
   ("(cir 4.0) (setq r (hatch (list \"_A\" \"_R\" \"_Y\" \"\" p \"\")) h (last r)) (list (mapcar '(lambda (e) (of e '(0 90))) r) (eq (cdr (assoc 330 (reverse (entget h)))) (car r)) (getvar \"HPBOUNDRETAIN\") (of h '(71 97)))"
    "((((0 . \"LWPOLYLINE\") (90 . 2)) ((0 . \"LWPOLYLINE\") (90 . 4)) ((0 . \"HATCH\"))) T 1 ((71 . 1) (97 . 1) (97 . 1)))")
   ("(setq c (box 330.0)) (list (mapcar '(lambda (e) (of e '(91))) (hatch (list \"_A\" \"_H\" \"_Y\" \"\" \"_S\" b c \"\" \"\"))) (order))"
    "((((91 . 1)) ((91 . 1))) (\"HATCH\" \"HATCH\" \"LWPOLYLINE\" \"LWPOLYLINE\"))")
   ;; an area inside another goes with it
   ("(cir 4.0) (cir 2.0) (mapcar '(lambda (e) (of e '(91 92))) (hatch (list \"_A\" \"_H\" \"_Y\" \"\" p '(310.0 5.0 0.0) \"\")))"
    "(((91 . 4) (92 . 7) (92 . 22) (92 . 6) (92 . 6)))")
   ;; it is associative with a boundary drawn for it when that is kept
   ("(mapcar '(lambda (w) (of (last (hatch (list \"_W\" w '(330.0 0.0 0.0) '(340.0 0.0 0.0) '(340.0 9.0 0.0) \"_C\" \"\" \"\"))) '(71 91))) '(\"_Y\" \"_N\"))"
    "(((71 . 1) (91 . 1)) ((71 . 0) (91 . 1)))")
   ("(hatch (list \"_W\" \"_N\" '(330.0 0.0 0.0) '(340.0 0.0 0.0) '(340.0 9.0 0.0) \"_C\" \"\" \"\")) (getvar \"HPASSOC\")" "0")))

(defun %bricscad-hatch-print (dialect source)
  (%hatch-print dialect (format nil "(setvar \"HPISLANDDETECTION\" 0) (setvar \"HPBACKGROUNDCOLOR\" \"NONE\") (setvar \"GFCLR2\" \"7\") ~A" source)))

(test hatch-options-of-bricscad
  ;; probes/sunset/probe-hatch-options.lsp, -2 and -3
  (loop for (source v27 v25)
          in '(;; the style is kept by V25 only, no islands is the style Ignore
               ("(cir 4.0) (cir 2.0) (mapcar '(lambda (o) (list (of (car (hatch (append '(\"_A\") o (list \"\" p \"\")))) '(91 75)) (getvar \"HPISLANDDETECTION\"))) '((\"_S\" \"_O\") (\"_I\" \"_N\" \"\")))"
                "((((91 . 3) (75 . 1)) 0) (((91 . 3) (75 . 2)) 0))" "((((91 . 3) (75 . 1)) 1) (((91 . 3) (75 . 2)) 2))")
               ;; the origin is a point, V27 does nothing with it afterwards
               ("(mapcar '(lambda (o) (of (car (hatch (append o (list p \"\")))) '(43 44 1010))) '((\"_O\" (303.0 2.0 0.0)) ()))"
                "(((43 . 303.0) (44 . 2.0)) ((43 . 0.0) (44 . 0.0)))" "(((43 . 303.0) (44 . 2.0)) ((43 . 303.0) (44 . 2.0)))")
               ;; V25 has no colours; every hatch says that it has none behind it
               ("(of (car (hatch (list \"_CO\" \"3\" \".\" p \"\"))) '(62 -3))"
                "((62 . 3) (-3 (\"ACAD\" (1010 0.0 0.0 0.0)) (\"HATCHBACKGROUNDCOLOR\" (1071 . -939524096) (1000 . \"\") (1000 . \"\"))))"
                "((-3 (\"HATCHBACKGROUNDCOLOR\" (1071 . -939524096) (1000 . \"\") (1000 . \"\")) (\"ACAD\" (1010 0.0 0.0 0.0))))")
               ("(mapcar '(lambda (o) (of (car (hatch (append o (list p \"\")))) '(440))) '((\"_T\" \"40\") ()))"
                "(((440 . 33554585)) NIL)" "(((440 . 33554585)) ((440 . 33554585)))")
               ("(of (car (hatch (list \"_P\" \"_G\" \"INVCYLINDER\" \"30\" \"_N\" p \"\"))) '(2 450 460 461 452 462 63 421 470))"
                #1="((2 . \"SOLID\") (450 . 1) (460 . 0.524) (461 . 1.0) (452 . 0) (462 . 0.0) (63 . 5) (63 . 7) (470 . \"INVCYLINDER\"))" #1#)
               ("(mapcar '(lambda (s) (list (of (car (hatch (list \"_P\" \"_G\" \"_S\" \"30\" s \"LINEAR\" \"0\" \"_Y\" p \"\"))) '(452 462 63 421)) (getvar \"GFCLR2\"))) '(\"0.7\" \"0.3\"))"
                #2="((((452 . 1) (462 . 0.7) (63 . 30) (63 . 31) (421 . 16757350)) \"RGB:255,178,102\") (((452 . 1) (462 . 0.3) (63 . 30) (63 . 34) (421 . 10046720)) \"RGB:153,77,0\"))" #2#)
               ;; Undo takes a point back, not what was selected
               ("(setq c (box 330.0)) (list (length (of (car (hatch (list p '(331.0 1.0 0.0) \"_U\" \"\"))) '(92))) (length (of (car (hatch (list \"_S\" b \"\" \"_U\" \"_S\" c \"\" \"\"))) '(92))) (hatch (list p \"_U\" \"\")))"
                #3="(1 2 NIL)" #3#)
               ("(setq c (cir 4.0)) (of (car (hatch (list \"_S\" b c \"\" \"_R\" c \"\" \"\"))) '(91))" #4="((91 . 1))" #4#)
               ("(setq c (cir 4.0)) (mapcar '(lambda (e) (cdr (assoc 90 (entget e)))) (hatch (list \"_A\" \"_R\" \"_Y\" \"\" p \"\")))" #5="(4 2 NIL)" #5#))
        do (is (equal v27 (%bricscad-hatch-print :bricscad-v27 source)))
           (is (equal v25 (%bricscad-hatch-print :bricscad-v25 source)))))

(test the-draw-order-in-files-has-no-erased-entities
  (uiop:with-temporary-file (:pathname file :type "dxf")
    (is (equal "(2 0)"
               (%hatch-print :autocad-2022
                (format nil "(setq c (box 330.0) e (car (hatch (list \"_DR\" \"_B\" p \"\"))) h (cdr (assoc 5 (entget c)))) (entdel c) (command \"_.DXFOUT\" ~S \"_Y\" \"16\") (if (/= 0 (logand 3 (getvar \"CMDACTIVE\"))) (command))
                  (setq f (open ~:*~S \"r\") n 0 m 0 k \"\") (while (setq l (read-line f)) (if (= l \"SORTENTSTABLE\") (setq n (1+ n))) (if (and (= n 2) (= l h) (= k \"331\")) (setq m (1+ m))) (setq k (vl-string-trim \" \" l))) (close f) (list n m)"
                        (substitute #\/ #\\ (uiop:native-namestring file))))))))
