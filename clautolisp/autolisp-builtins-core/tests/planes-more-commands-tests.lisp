(in-package #:clautolisp.autolisp-builtins-core.tests)

;;;; JOIN, PEDIT, -BOUNDARY, DIVIDE, MEASURE, ALIGN, ROTATE Reference, CIRCLE Ttr, REGION, AREA and dimensions, of objects that stand
;;;; or lean, in their UCS and in that of the world.
;;;; Measured on AutoCAD 2022, BricsCAD V25 and V27: probes/sunset/probe-planes-more-commands.lsp, -2 and -3.

(in-suite autolisp-builtins-core-suite)

(defparameter +planes+
  (concatenate 'string +edits-in-planes+
               "(defun vs (n / l) (foreach x (entget (nth n (all))) (if (= 10 (car x)) (setq l (cons (plain (cdr x)) l)))) (reverse l))
(defun po () (command \"_.PLINE\" '(0.0 0.0) '(8.0 0.0) '(8.0 6.0) \"\"))
(defun sd () (w) (command \"_.VPOINT\" '(1.0 -1.0 1.0)) (command \"_.ZOOM\" \"_C\" '(0.0 0.0 0.0) 30.0))
(defun c5 () (command \"_.CIRCLE\" '(1.0 1.0) 5.0)) (defun types () (mapcar '(lambda (e) (cdr (assoc 0 (entget e)))) (all)))
(defun p3 (x y) (list x (* y (cos (/ pi 6))) (* y 0.5)))
")
  "VS: the vertices of the polyline N, SD: the UCS of the world, seen from a side, P3: the point x, y of the plane that leans by 30.")

(defun %planes-give (&rest rows)
  "Each row: a source, the value on AutoCAD, that on BricsCAD when it is another one."
  (loop for (source autocad bricscad) in rows
        for whole = (concatenate 'string +planes+ source)
        do (%direct-gives (list (list whole autocad)) '("autocad-2022"))
           (%direct-gives (list (list whole (or bricscad autocad))) '("bricscad-v25" "bricscad-v27"))))

(test more-commands-in-a-ucs-that-stands-or-leans
  (%planes-give
   '("(ux 30.0) (po) (ln '(8.0 6.0) '(2.0 8.0)) (command \"_.JOIN\" '(4.0 0.0) '(5.0 7.0) \"\") (done) (list (length (all)) (vs 0) (g 0 '(210)))"
     "(1 ((0.0 0.0) (8.0 0.0) (8.0 6.0) (2.0 8.0)) ((0.0 -0.5 0.87)))")
   '("(ux 90.0) (ln '(0.0 0.0) '(8.0 0.0)) (ln '(8.0 0.0) '(8.0 6.0)) (command \"_.PEDIT\" '(4.0 0.0) \"_Y\" \"_J\" '(8.0 3.0) \"\" \"\") (done)
(list (length (all)) (vs 0) (g 0 '(210)))"
     "(1 ((0.0 0.0) (8.0 0.0) (8.0 6.0)) ((0.0 -1.0 0.0)))")
   '("(ux 90.0) (pl) (command \"_.-BOUNDARY\" '(4.0 3.0) \"\") (done) (g 1 '(90 210))" "(4 (0.0 -1.0 0.0))")
   ;; a POINT of AutoCAD has the normal of the object, one of BricsCAD that of the world; the start comes first or last
   '("(uy 90.0) (c5) (command \"_.DIVIDE\" '(6.0 1.0) 3) (done) (g 1 '(10 210 50))" "((0.0 6.0 -1.0) (1.0 0.0 0.0) -4.71)"
     "((0.0 -1.5 3.33) (0.0 0.0 1.0) 0.0)")
   '("(ux 30.0) (ln '(0.0 1.0) '(8.0 1.0)) (command \"_.MEASURE\" '(1.0 1.0) 3.0) (done) (g 1 '(10 210))"
     "((3.0 0.87 0.5) (0.0 -0.5 0.87))" "((3.0 0.87 0.5) (0.0 0.0 1.0))")
   '("(ux 30.0) (pl) (command \"_.ALIGN\" '(4.0 0.0) \"\" '(0.0 0.0) '(1.0 1.0) '(8.0 0.0) '(1.0 5.0) \"\" \"_N\") (done) (vs 0)"
     "((1.0 1.0) (1.0 9.0) (-5.0 9.0) (-5.0 1.0))")
   '("(ux 30.0) (ln '(0.0 0.0) '(8.0 0.0)) (ln '(0.0 0.0) '(0.0 8.0)) (command \"_.CIRCLE\" \"_T\" '(5.0 0.0) '(0.0 5.0) 2.0) (done) (g 2 '(10 40 210))"
     "((2.0 2.0 0.0) 2.0 (0.0 -0.5 0.87))")
   '("(ux 90.0) (pl) (command \"_.REGION\" '(4.0 0.0) \"\") (done) (command \"_.EXPLODE\" (entlast)) (done) (g 0 '(0 210))"
     "(\"LINE\" (0.0 -1.0 0.0))" "(\"LINE\" (0.0 0.0 1.0))")
   '("(ux 30.0) (command \"_.AREA\" '(0.0 0.0) '(4.0 0.0) '(4.0 3.0) \"\") (done) (plain (list (getvar \"AREA\") (getvar \"PERIMETER\")))" "(6.0 12.0)")
   '("(uy 90.0) (c5) (command \"_.DIMRADIUS\" '(6.0 1.0) '(8.0 3.0)) (done) (g 1 '(10 42 51 210))"
     "((0.0 1.0 -1.0) 5.0 1.57 (1.0 0.0 0.0))")
   '("(uy 90.0) (ln '(0.0 1.0) '(8.0 1.0)) (command \"_.DIMLINEAR\" \"\" '(2.0 1.0) '(4.0 4.0)) (done) (g 1 '(10 50 51 210))"
     "((0.0 4.0 -8.0) 4.71 1.57 (1.0 0.0 0.0))")
   ;; the place of the angle is in the plane on AutoCAD
   '("(uy 90.0) (ln '(0.0 0.0) '(8.0 0.0)) (ln '(0.0 0.0) '(0.0 8.0)) (command \"_.DIMANGULAR\" '(5.0 0.0) '(0.0 5.0) '(4.0 4.0)) (done) (g 2 '(16 51))"
     "((2.83 -4.9 0.0) 1.57)" "((0.0 2.83 -4.9) 1.57)")
   '("(uy 90.0) (c5) (command \"_.CENTERMARK\" '(6.0 1.0) \"\") (done) (g 1 '(10 50 210))"
     "((1.0 -1.0 0.0) 4.71 (1.0 0.0 0.0))" "((1.0 -1.0 0.0) 0.0 (1.0 0.0 0.0))")
   '("(ux 30.0) (pl) (command \"_.ROTATE\" '(4.0 0.0) \"\" '(0.0 0.0) \"_R\" '(0.0 0.0) '(8.0 6.0) 90.0) (done) (vs 0)"
     "((0.0 0.0) (4.8 6.4) (0.0 10.0) (-4.8 3.6))")))

(test more-commands-in-the-world-on-what-stands-or-leans
  (%planes-give
   '("(ux 30.0) (po) (ln '(8.0 6.0) '(2.0 8.0)) (sd) (command \"_.JOIN\" (p3 4.0 0.0) (p3 5.0 7.0) \"\") (done) (list (length (all)) (g 0 '(90)))"
     "(2 (3))" "(1 (4))")
   ;; the line becomes a polyline of the plane it was drawn in, which BricsCAD may look at from the other side
   '("(ux 30.0) (ln '(0.0 0.0) '(8.0 0.0)) (ln '(8.0 0.0) '(8.0 6.0)) (sd) (command \"_.PEDIT\" (p3 4.0 0.0) \"_Y\" \"_J\" (p3 8.0 3.0) \"\" \"\") (done)
(list (length (all)) (vs 0) (g 0 '(210)))"
     "(1 ((0.0 0.0) (8.0 0.0) (8.0 6.0)) ((0.0 -0.5 0.87)))" "(1 ((0.0 0.0) (-8.0 0.0) (-8.0 6.0)) ((0.0 0.5 -0.87)))")
   '("(ux 30.0) (pl) (sd) (command \"_.-BOUNDARY\" (p3 4.0 3.0) \"\") (done) (if (cdr (all)) (list (vs 1) (g 1 '(210))))"
     "nil" "(((0.0 0.0) (8.0 0.0) (8.0 5.2) (0.0 5.2)) ((0.0 0.0 1.0)))")
   '("(ux 90.0) (c5) (sd) (command \"_.DIVIDE\" '(6.0 0.0 1.0) 3) (done) (list (g 1 '(10 210 50)) (g 3 '(10)))"
     "(((6.0 0.0 1.0) (0.0 -1.0 0.0) 0.0) ((-1.5 0.0 -3.33)))" "(((-1.5 0.0 5.33) (0.0 0.0 1.0) 0.0) ((6.0 0.0 1.0)))")
   '("(ux 90.0) (pl) (sd) (command \"_.ALIGN\" '(4.0 0.0 0.0) \"\" '(0.0 0.0 0.0) '(1.0 0.0 1.0) '(8.0 0.0 0.0) '(1.0 0.0 5.0) \"\" \"_N\") (done)
(list (vs 0) (g 0 '(210)))"
     "(((1.0 1.0) (1.0 9.0) (-5.0 9.0) (-5.0 1.0)) ((0.0 -1.0 0.0)))")
   ;; nothing touches lines that do not lie flat
   '("(ux 30.0) (ln '(0.0 0.0) '(8.0 0.0)) (ln '(0.0 0.0) '(0.0 8.0)) (sd) (command \"_.CIRCLE\" \"_T\" (p3 5.0 0.0) (p3 0.0 5.0) 2.0) (done) (length (all))"
     "2")))
