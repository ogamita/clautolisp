(in-package #:clautolisp.autolisp-builtins-core.tests)

;;;; What the commands that take an object at a point, and NENTSELP, do in a view from a side.
;;;; Measured on AutoCAD 2022, BricsCAD V25 and V27: probes/sunset/probe-edits-in-views.lsp, -2 and -3.

(in-suite autolisp-builtins-core-suite)

(defparameter +edits-in-views+
  "(if (getvar \"TRIMEXTENDMODE\") (setvar \"TRIMEXTENDMODE\" 0))
(defun line (a b) (entmakex (list '(0 . \"LINE\") (cons 10 a) (cons 11 b))))
(defun z () (command \"_.ZOOM\" \"_C\" '(0.0 0.0 0.0) 30.0))
(defun side () (command \"_.VPOINT\" '(1.0 -1.0 1.0)) (z))
(defun two () (line '(-8.0 0.0 0.0) '(8.0 0.0 0.0)) (line '(0.0 -8.0 0.0) '(0.0 8.0 0.0)))
(defun all (/ e l) (setq e (entnext)) (while e (setq l (cons e l) e (entnext e))) (reverse l))
(defun xs () (mapcar '(lambda (e / d) (setq d (entget e)) (ro (if (assoc 11 d) (list (cadr (assoc 10 d)) (caddr (assoc 10 d)) (cadr (assoc 11 d)) (caddr (assoc 11 d))) (mapcar '(lambda (k) (cdr (assoc k d))) '(40 50 51))))) (all)))
(defun done () (while (/= 0 (logand 3 (getvar \"CMDACTIVE\"))) (command)))
"
  "XS: the ends of the lines, and the radius and the angles of the arcs. The points of the cases are 3 -3 3 away from the objects.")

(defun %edits-in-views-give (cases &optional (dialects +cads+))
  (%direct-gives (loop for (source value) in cases collect (list (concatenate 'string +edits-in-views+ source) value)) dialects))

(test points-of-commands-go-along-the-view-to-the-object
  (%edits-in-views-give
   '(("(two) (side) (command \"_.FILLET\" \"_R\" 1.0) (done) (command \"_.FILLET\" '(-2.0 -3.0 3.0) '(3.0 2.0 3.0)) (done) (xs)"
      "((-8.0 0.0 -1.0 0.0) (0.0 1.0 0.0 8.0) (1.0 4.71 0.0))")
     ("(two) (side) (command \"_.CHAMFER\" \"_D\" 1.0 2.0) (done) (command \"_.CHAMFER\" '(-2.0 -3.0 3.0) '(3.0 2.0 3.0)) (done) (xs)"
      "((-8.0 0.0 -1.0 0.0) (0.0 2.0 0.0 8.0) (-1.0 0.0 0.0 2.0))")
     ("(two) (side) (command \"_.TRIM\" '(3.0 2.0 3.0) \"\" '(-2.0 -3.0 3.0) \"\") (done) (xs)" "((0.0 0.0 8.0 0.0) (0.0 -8.0 0.0 8.0))")
     ("(two) (side) (command \"_.BREAK\" '(-2.0 -3.0 3.0) '(1.0 -3.0 3.0)) (done) (xs)"
      "((-8.0 0.0 -5.0 0.0) (0.0 -8.0 0.0 8.0) (-2.0 0.0 8.0 0.0))")
     ("(two) (side) (command \"_.LENGTHEN\" \"_DE\" 2.0 '(-2.0 -3.0 3.0) \"\") (done) (xs)" "((-10.0 0.0 8.0 0.0) (0.0 -8.0 0.0 8.0))")
     ("(two) (side) (command \"_.OFFSET\" 1.0 '(-2.0 -3.0 3.0) '(-2.0 0.0 3.0) \"\") (done) (xs)"
      "((-8.0 0.0 8.0 0.0) (0.0 -8.0 0.0 8.0) (-8.0 1.0 8.0 1.0))")
     ("(line '(-8.0 0.0 0.0) '(-2.0 0.0 0.0)) (line '(0.0 -8.0 0.0) '(0.0 8.0 0.0)) (side) (command \"_.EXTEND\" '(3.0 2.0 3.0) \"\" '(0.0 -3.0 3.0) \"\") (done) (xs)"
      "((-8.0 0.0 0.0 0.0) (0.0 -8.0 0.0 8.0))")
     ("(ci 5.0) (side) (command \"_.BREAK\" '(8.0 -3.0 3.0) '(3.0 2.0 3.0)) (done) (xs)" "((5.0 1.57 0.0))")
     ("(ci 5.0) (side) (command \"_.OFFSET\" 1.0 '(8.0 -3.0 3.0) '(3.0 -3.0 3.0) \"\") (done) (cdr (assoc 40 (entget (entlast))))" "4.0")
     ;; seen from above, there is nothing at these points
     ("(two) (command \"_.TRIM\" '(3.0 2.0 3.0) \"\" '(-2.0 -3.0 3.0) \"\") (done) (length (all))" "2"))))

(test nentselp-finds-the-part-that-the-view-shows
  (%edits-in-views-give
   '(("(entmake '((0 . \"BLOCK\") (2 . \"EVB\") (70 . 0) (10 0.0 0.0 0.0)))
(entmake '((0 . \"LINE\") (8 . \"0\") (10 0.0 0.0 0.0) (11 6.0 0.0 0.0)))
(entmake '((0 . \"LINE\") (8 . \"0\") (10 0.0 3.0 4.0) (11 6.0 3.0 4.0)))
(entmake '((0 . \"CIRCLE\") (8 . \"0\") (10 3.0 6.0 0.0) (40 . 1.0)))
(entmake '((0 . \"ENDBLK\")))
(entmake '((0 . \"INSERT\") (2 . \"EVB\") (10 1.0 1.0 1.0) (43 . 2.0)))
(defun nes (p / r) (setq r (nentselp p)) (if r (ro (caddr (assoc 10 (entget (car r))))) 0))
(defun ns () (mapcar 'nes '((3.0 1.0 1.0) (3.0 4.0 9.0) (3.0 4.0 0.0) (3.0 4.0 1.0) (5.0 7.0 1.0) (5.0 7.0 0.0) (4.0 0.0 2.0) (-1.0 8.0 5.0))))
(setq a (ns)) (side) (list a (ns) (ro (caddr (nentselp '(4.0 0.0 2.0)))))"
      "((0.0 3.0 3.0 3.0 6.0 6.0 0 0) (0.0 3.0 0 0 6.0 0 0.0 3.0) ((1.0 0.0 0.0 1.0) (0.0 1.0 0.0 1.0) (0.0 0.0 2.0 1.0) (0.0 0.0 0.0 1.0)))")
     ;; the segments of an old polyline, one below the other from above
     ("(command \"_.3DPOLY\" '(0.0 0.0 0.0) '(6.0 0.0 0.0) '(6.0 0.0 6.0) '(0.0 0.0 6.0) \"\") (side)
(mapcar '(lambda (p) (ro (cdr (assoc 10 (entget (car (nentselp p))))))) '((3.0 0.0 0.0) (3.0 0.0 6.0) (9.0 -3.0 6.0)))"
      "((0.0 0.0 0.0) (6.0 0.0 6.0) (6.0 0.0 0.0))"))))

(defparameter +rows+
  "(defun row (y z x) (line (list -8.0 y z) (list x y z)))
(defun ends () (mapcar '(lambda (e) (ro (cadr (assoc 11 (entget e))))) rows))
(line '(0.0 -9.0 0.0) '(0.0 9.0 0.0))
"
  "ENDS: where the rows end; the edge is at X = 0, the last row at the height 4.")

(defun %rows-give (cases x &optional (dialects +cads+))
  (%edits-in-views-give
   (loop for (source value) in cases
         collect (list (format nil "~A(setq rows (list (row 0.0 0.0 ~A) (row 4.0 0.0 ~:*~A) (row -4.0 4.0 ~:*~A))) (side) ~A (done) (ends)" +rows+ x source) value))
   dialects))

(test fences-and-crossings-of-trim-lie-on-the-screen
  (%rows-give
   ;; the last row is seen beside the end of the fence
   '(("(command \"_.TRIM\" '(0.0 7.0 0.0) \"\" \"_F\" '(5.0 -8.0 0.0) '(5.0 6.0 0.0) \"\" \"\")" "(0.0 0.0 8.0)")
     ("(command \"_.TRIM\" '(0.0 7.0 0.0) \"\" \"_F\" '(5.0 -1.0 0.0) '(5.0 1.0 0.0) \"\" \"\")" "(0.0 8.0 8.0)")
     ("(command \"_.TRIM\" '(0.0 7.0 0.0) \"\" \"_F\" '(8.0 -11.0 3.0) '(8.0 3.0 3.0) \"\" \"\")" "(0.0 0.0 8.0)"))
   8.0)
  ;; a window that is seen as a line
  (let ((source "(command \"_.TRIM\" '(0.0 7.0 0.0) \"\" \"_C\" '(4.0 -1.0 0.0) '(6.0 1.0 0.0) \"\")"))
    (%rows-give (list (list source "(8.0 8.0 8.0)")) 8.0 '("autocad-2022"))
    (%rows-give (list (list source "(0.0 8.0 8.0)")) 8.0 '("bricscad-v25" "bricscad-v27")))
  ;; the window meets the first row near its far end, where nothing can be done, and then near the other
  (%rows-give '(("(command \"_.EXTEND\" '(0.0 7.0 0.0) \"\" \"_C\" '(-5.0 -1.0 0.0) '(-3.5 5.0 0.0) \"\")" "(0.0 0.0 -3.0)")) -3.0))

(test projmode-tells-where-the-edges-are
  (%rows-give
   '(("(setvar \"PROJMODE\" 0) (command \"_.TRIM\" '(0.0 7.0 0.0) \"\" '(5.0 0.0 0.0) '(5.0 -4.0 4.0) \"\")" "(0.0 8.0 8.0)")
     ("(setvar \"PROJMODE\" 1) (command \"_.TRIM\" '(0.0 7.0 0.0) \"\" '(5.0 0.0 0.0) '(5.0 -4.0 4.0) \"\")" "(0.0 8.0 0.0)")
     ("(setvar \"PROJMODE\" 2) (command \"_.TRIM\" '(0.0 7.0 0.0) \"\" '(5.0 0.0 0.0) '(5.0 -4.0 4.0) \"\")" "(0.0 8.0 4.0)"))
   8.0)
  (%rows-give
   '(("(setvar \"PROJMODE\" 2) (command \"_.EXTEND\" '(0.0 7.0 0.0) \"\" '(-3.5 0.0 0.0) '(-3.5 -4.0 4.0) \"\")" "(0.0 -3.0 4.0)"))
   -3.0)
  ;; the edge itself is at a height
  (%edits-in-views-give
   '(("(line '(-8.0 0.0 0.0) '(8.0 0.0 0.0)) (line '(0.0 -8.0 3.0) '(0.0 8.0 3.0)) (setvar \"PROJMODE\" 2) (side) (command \"_.TRIM\" '(0.0 5.0 3.0) \"\" '(-5.0 0.0 0.0) \"\") (done) (car (xs))"
      "(-3.0 0.0 8.0 0.0)")
     ("(line '(-8.0 0.0 0.0) '(8.0 0.0 0.0)) (line '(0.0 -8.0 3.0) '(0.0 8.0 3.0)) (setvar \"PROJMODE\" 0) (command \"_.TRIM\" '(0.0 5.0 3.0) \"\" '(-5.0 0.0 0.0) \"\") (done) (car (xs))"
      "(-8.0 0.0 8.0 0.0)"))))

(test fillet-of-two-segments-of-a-polyline-that-points-give
  (let ((source "(sq) (setvar \"FILLETRAD\" 1.0) (command \"_.FILLET\" '(2.0 0.0 0.0) '(4.0 1.5 0.0)) (done) (cdr (assoc 90 (entget (entlast))))"))
    (%edits-in-views-give (list (list source "5"))))
  ;; as (NAME POINT), AutoCAD leaves it
  (let ((source "(setq p (sq)) (setvar \"FILLETRAD\" 1.0) (command \"_.FILLET\" (list p '(2.0 0.0 0.0)) (list p '(4.0 1.5 0.0))) (done) (cdr (assoc 90 (entget (entlast))))"))
    (%edits-in-views-give (list (list source "4")) '("autocad-2022"))
    (%edits-in-views-give (list (list source "5")) '("bricscad-v27"))))
