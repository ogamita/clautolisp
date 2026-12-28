(in-package #:clautolisp.autolisp-builtins-core.tests)

;;;; TRIM, EXTEND, BREAK, LENGTHEN, OFFSET, FILLET and CHAMFER of objects that stand or lean, in their UCS and in that of the world.
;;;; Measured on AutoCAD 2022, BricsCAD V25 and V27: probes/sunset/probe-edits-in-planes.lsp and -2.lsp.

(in-suite autolisp-builtins-core-suite)

(defparameter +edits-in-planes+
  "(if (getvar \"TRIMEXTENDMODE\") (setvar \"TRIMEXTENDMODE\" 0))
(defun ro (x) (cond ((= 'real (type x)) (/ (fix (+ (* 100.0 x) (if (< x 0) -0.5 0.5))) 100.0)) ((listp x) (mapcar 'ro x)) (T x)))
(defun done () (while (/= 0 (logand 3 (getvar \"CMDACTIVE\"))) (command)))
(defun pn (k) (command \"_.PLAN\" k) (command \"_.ZOOM\" \"_C\" '(0.0 0.0 0.0) 30.0))
(defun ux (a) (command \"_.UCS\" \"_X\" a) (pn \"_C\")) (defun uy (a) (command \"_.UCS\" \"_Y\" a) (pn \"_C\"))
(defun w () (command \"_.UCS\" \"_W\") (pn \"_W\"))
(defun ln (a b) (command \"_.LINE\" a b \"\")) (defun cc (r) (command \"_.CIRCLE\" '(0.0 0.0) r))
(defun two () (ln '(-8.0 0.0) '(8.0 0.0)) (ln '(0.0 -8.0) '(0.0 8.0)))
(defun ring () (cc 5.0) (ln '(1.0 -8.0) '(1.0 8.0)))
(defun pl () (command \"_.PLINE\" '(0.0 0.0) '(8.0 0.0) '(8.0 6.0) '(0.0 6.0) \"_C\"))
(defun radius () (command \"_.FILLET\" \"_R\" 1.0) (done)) (defun cut () (command \"_.CHAMFER\" \"_D\" 1.0 2.0) (done))
(defun all (/ e l) (setq e (entnext)) (while e (setq l (cons e l) e (entnext e))) (reverse l))
(defun plain (x) (mapcar '(lambda (y) (if (listp y) (plain y) (if (equal y 0.0) 0.0 y))) (ro x)))
(defun g (n keys / d) (setq d (entget (nth n (all)))) (plain (mapcar '(lambda (k) (cdr (assoc k d))) keys)))
(defun ls (n) (g n '(10 11)))
"
  "UX, UY: the UCS turned on X or Y, W: that of the world, each seen in its plan. LS: the ends of the line N.")

(defun %edits-in-planes-give (cases &optional (dialects +cads+))
  (%direct-gives (loop for (source value) in cases collect (list (concatenate 'string +edits-in-planes+ source) value)) dialects))

(test edits-in-a-ucs-that-stands-or-leans
  (%edits-in-planes-give
   '(("(ux 90.0) (two) (command \"_.TRIM\" '(0.0 5.0) \"\" '(-5.0 0.0) \"\") (done) (list (ls 0) (ls 1))"
      "(((0.0 0.0 0.0) (8.0 0.0 0.0)) ((0.0 0.0 -8.0) (0.0 0.0 8.0)))")
     ("(uy 90.0) (ln '(-8.0 0.0) '(-2.0 0.0)) (ln '(0.0 -8.0) '(0.0 8.0)) (command \"_.EXTEND\" '(0.0 5.0) \"\" '(-3.0 0.0) \"\") (done) (ls 0)"
      "((0.0 0.0 8.0) (0.0 0.0 0.0))")
     ("(ux 90.0) (two) (command \"_.OFFSET\" 1.0 '(-5.0 0.0) '(-5.0 3.0) \"\") (done) (ls 2)" "((-8.0 0.0 1.0) (8.0 0.0 1.0))")
     ("(uy 90.0) (two) (radius) (command \"_.FILLET\" '(-5.0 0.0) '(0.0 5.0)) (done) (list (ls 0) (ls 1) (g 2 '(10 40 210 50 51)))"
      "(((0.0 0.0 8.0) (0.0 0.0 1.0)) ((0.0 1.0 0.0) (0.0 8.0 0.0)) ((1.0 1.0 0.0) 1.0 (1.0 0.0 0.0) 3.14 4.71))")
     ("(ux 30.0) (two) (cut) (command \"_.CHAMFER\" '(-5.0 0.0) '(0.0 5.0)) (done) (list (ls 0) (ls 1) (ls 2))"
      "(((-8.0 0.0 0.0) (-1.0 0.0 0.0)) ((0.0 1.73 1.0) (0.0 6.93 4.0)) ((-1.0 0.0 0.0) (0.0 1.73 1.0)))")
     ("(ux 90.0) (ring) (command \"_.TRIM\" '(1.0 7.0) \"\" '(5.0 0.0) \"\") (done) (g 0 '(10 40 210 50 51))"
      "((0.0 0.0 0.0) 5.0 (0.0 -1.0 0.0) 1.37 4.91)")
     ("(uy 90.0) (ring) (command \"_.BREAK\" '(5.0 0.0) '(0.0 5.0)) (done) (g 0 '(10 40 210 50 51))"
      "((0.0 0.0 0.0) 5.0 (1.0 0.0 0.0) 0.0 4.71)")
     ("(ux 30.0) (pl) (ln '(4.0 -3.0) '(4.0 9.0)) (ln '(6.0 -3.0) '(6.0 9.0)) (command \"_.TRIM\" '(4.0 8.0) '(6.0 8.0) \"\" '(5.0 0.0) \"\") (done)
(list (g 0 '(90 10 210)) (ls 1))"
      "((6 (6.0 0.0) (0.0 -0.5 0.87)) ((4.0 -2.6 -1.5) (4.0 7.79 4.5)))")
     ("(ux 90.0) (pl) (radius) (command \"_.FILLET\" '(5.0 0.0) '(8.0 3.0)) (done) (g 0 '(90 10 210))" "(5 (0.0 0.0) (0.0 -1.0 0.0))")
     ;; the point that @ goes from, and LASTPOINT, are in the UCS
     ("(ux 90.0) (two) (command \"_.BREAK\" '(-5.0 0.0) \"@3,0\") (done) (list (ls 0) (ls 2))"
      "(((-8.0 0.0 0.0) (-5.0 0.0 0.0)) ((-2.0 0.0 0.0) (8.0 0.0 0.0)))"))))

(test edits-in-the-world-of-what-stands-or-leans
  (%edits-in-planes-give
   '(;; the edge is seen as a point
     ("(ux 90.0) (two) (w) (command \"_.TRIM\" '(0.0 0.0 5.0) \"\" '(-5.0 0.0 0.0) \"\") (done) (ls 0)" "((0.0 0.0 0.0) (8.0 0.0 0.0))")
     ("(uy 90.0) (two) (w) (command \"_.LENGTHEN\" \"_DE\" 2.0 '(0.0 -5.0 0.0) \"\") (done) (ls 1)" "((0.0 -10.0 0.0) (0.0 8.0 0.0))")
     ("(ux 30.0) (ln '(0.0 0.0) '(0.0 8.0)) (w) (command \"_.LENGTHEN\" \"_DE\" 2.0 '(0.0 6.0 3.46) \"\") (done) (ls 0)" "((0.0 0.0 0.0) (0.0 8.66 5.0))")
     ("(ux 30.0) (ring) (w) (command \"_.TRIM\" (list 1.0 (* 7.0 (cos (/ pi 6))) 3.5) \"\" '(5.0 0.0 0.0) \"\") (done) (g 0 '(10 40 210 50 51))"
      "((0.0 0.0 0.0) 5.0 (0.0 -0.5 0.87) 1.37 4.91)")
     ("(ux 30.0) (ring) (w) (command \"_.TRIM\" '(-5.0 0.0 0.0) \"\" '(1.0 0.0 0.0) \"\") (done) (list (ls 1) (ls 2))"
      "(((1.0 -6.93 -4.0) (1.0 -4.24 -2.45)) ((1.0 4.24 2.45) (1.0 6.93 4.0)))")
     ("(ux 90.0) (ring) (w) (command \"_.VPOINT\" '(1.0 -1.0 1.0)) (command \"_.ZOOM\" \"_C\" '(0.0 0.0 0.0) 30.0)
(command \"_.OFFSET\" 1.0 '(-5.0 0.0 0.0) '(-3.0 0.0 0.0) \"\") (done) (g 2 '(10 40 210))"
      "((0.0 0.0 0.0) 4.0 (0.0 -1.0 0.0))")
     ("(ux 30.0) (cc 3.0) (ln '(5.0 -8.0) '(5.0 8.0)) (w) (command \"_.FILLET\" \"_R\" 1.5) (done)
(command \"_.FILLET\" '(3.0 0.0 0.0) (list 5.0 (* 2.0 (cos (/ pi 6))) 1.0)) (done) (list (ls 1) (g 2 '(10 40 210 50 51)))"
      "(((5.0 2.45 1.41) (5.0 6.93 4.0)) ((3.5 2.83 0.0) 1.5 (0.0 -0.5 0.87) 3.82 0.0))")
     ;; nothing beside a circle that is seen as a line, nor beside a line that stands on the plan
     ("(ux 90.0) (ring) (w) (command \"_.OFFSET\" 1.0 '(5.0 0.0 0.0) '(3.0 0.0 0.0) \"\") (done) (length (all))" "2")
     ("(uy 90.0) (two) (w) (command \"_.VPOINT\" '(1.0 -1.0 1.0)) (command \"_.ZOOM\" \"_C\" '(0.0 0.0 0.0) 30.0)
(command \"_.OFFSET\" 1.0 '(0.0 0.0 5.0) '(0.0 3.0 5.0) \"\") (done) (length (all))" "2")))
  ;; a circle that is seen as a line
  (let ((source "(ux 90.0) (ring) (w) (command \"_.BREAK\" '(5.0 0.0 0.0) '(0.0 0.0 5.0)) (done) (cdr (assoc 0 (entget (car (all)))))"))
    (%edits-in-planes-give (list (list source "\"CIRCLE\"")) '("autocad-2022"))
    (%edits-in-planes-give (list (list source "\"ARC\"")) '("bricscad-v25" "bricscad-v27")))
  ;; the line of CHAMFER has the normal of the plane on AutoCAD, none on BricsCAD
  (let ((source "(ux 90.0) (two) (cut) (command \"_.CHAMFER\" '(-5.0 0.0) '(0.0 5.0)) (done) (g 2 '(210))"))
    (%edits-in-planes-give (list (list source "((0.0 -1.0 0.0))")) '("autocad-2022"))
    (%edits-in-planes-give (list (list source "((0.0 0.0 1.0))")) '("bricscad-v25" "bricscad-v27")))
  ;; the side that the normal of the new arc is on
  (let ((source "(ux 90.0) (two) (w) (radius) (command \"_.FILLET\" '(-5.0 0.0 0.0) '(0.0 0.0 5.0)) (done) (list (ls 0) (ls 1) (g 2 '(10 40 210 50 51)))"))
    (%edits-in-planes-give (list (list source "(((-8.0 0.0 0.0) (-1.0 0.0 0.0)) ((0.0 0.0 1.0) (0.0 0.0 8.0)) ((1.0 1.0 0.0) 1.0 (0.0 1.0 0.0) 3.14 4.71))"))
                           '("autocad-2022"))
    (%edits-in-planes-give (list (list source "(((-8.0 0.0 0.0) (-1.0 0.0 0.0)) ((0.0 0.0 1.0) (0.0 0.0 8.0)) ((-1.0 1.0 0.0) 1.0 (0.0 -1.0 0.0) 4.71 0.0))"))
                           '("bricscad-v25" "bricscad-v27"))))
