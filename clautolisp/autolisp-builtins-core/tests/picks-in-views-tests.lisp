(in-package #:clautolisp.autolisp-builtins-core.tests)

;;;; What points, windows, fences and object snaps find in a view from a side and in a turned one.
;;;; Measured on AutoCAD 2022, BricsCAD V25 and V27: probes/sunset/probe-picks-in-views.lsp.

(in-suite autolisp-builtins-core-suite)

(defparameter +picks-in-views+
  "(entmake '((0 . \"LINE\") (10 0.0 0.0 0.0) (11 0.0 0.0 6.0)))
(entmake '((0 . \"LINE\") (10 -8.0 -4.0 0.0) (11 -2.0 -4.0 0.0)))
(entmake '((0 . \"LINE\") (10 -8.0 4.0 5.0) (11 -2.0 4.0 5.0)))
(entmake '((0 . \"CIRCLE\") (10 6.0 0.0 0.0) (40 . 2.0)))
(entmake '((0 . \"CIRCLE\") (10 6.0 7.0 5.0) (40 . 2.0)))
(entmake '((0 . \"LWPOLYLINE\") (100 . \"AcDbEntity\") (100 . \"AcDbPolyline\") (90 . 3) (70 . 0) (38 . 3.0) (10 3.0 -8.0) (10 8.0 -8.0) (10 8.0 -5.0)))
(entmake '((0 . \"POINT\") (10 -5.0 0.0 4.0)))
(entmake '((0 . \"TEXT\") (10 -8.0 8.0 0.0) (40 . 1.0) (1 . \"HHHH\")))
(entmake '((0 . \"LINE\") (39 . 3.0) (10 -8.0 -8.0 0.0) (11 -4.0 -8.0 0.0)))
(entmake '((0 . \"CIRCLE\") (10 0.0 5.0 -10.0) (40 . 2.0) (210 0.0 -1.0 0.0)))
(defun all (/ e l) (setq e (entnext)) (while e (setq l (cons e l) e (entnext e))) (reverse l))
(setq made (all))
(defun num (s / i l) (setq i 0) (if s (repeat (sslength s) (setq l (cons (vl-position (ssname s i) made) l) i (1+ i)))) (vl-sort l '<))
(defun z () (command \"_.ZOOM\" \"_C\" '(0.0 0.0 0.0) 30.0))
(defun side () (command \"_.VPOINT\" '(1.0 -1.0 1.0)) (z))
(defun turned () (command \"_.DVIEW\" \"\" \"_TW\" 30.0 \"\") (z))
(defun up () (command \"_.UCS\" \"_X\" 90.0) (command \"_.PLAN\" \"_C\") (z))
(defun os (p how) (ro (osnap p how)))
"
  "NUM: the numbers of the objects of a selection, in the order in which they were made. UP: the plan of a UCS that stands.")

(defun %picks-in-views-give (cases dialects)
  (%direct-gives (loop for (source value) in cases collect (list (concatenate 'string +picks-in-views+ source) value)) dialects))

(test points-pick-what-the-view-shows
  (%picks-in-views-give
   '(("(side) (mapcar '(lambda (p) (length (num (ssget p)))) '((0.0 0.0 3.0) (-5.0 4.0 5.0) (-5.0 4.0 0.0) (8.0 7.0 5.0) (8.0 7.0 0.0) (5.0 -8.0 3.0) (5.0 -8.0 0.0) (-5.0 0.0 4.0) (-5.0 0.0 0.0) (-7.0 8.5 0.0) (-6.0 -8.0 3.0) (-4.0 -8.0 1.5)))"
      "(1 1 0 1 0 1 0 1 0 1 1 1)")
     ;; a command: the line above is not under the point
     ("(side) (command \"_.ERASE\" '(-5.0 4.0 0.0) '(-5.0 -4.0 0.0) \"\") (mapcar '(lambda (n) (if (entget (nth n made)) 1 0)) '(1 2))" "(0 1)")
     ("(up) (list (num (ssget '(0.0 5.0 8.0))) (num (ssget '(2.0 5.0 10.0))) (num (ssget '(-5.0 0.0 4.0))) (num (ssget '(3.0 3.0 3.0))))" "((0) (9) (8) (5))"))
   +cads+))

(test windows-are-rectangles-of-the-screen
  (%picks-in-views-give
   '(("(num (ssget \"_C\" '(-9.0 -9.0 0.0) '(9.0 9.0 0.0)))" "(0 1 2 3 4 5 6 7 8)")
     ;; the arc of a polyline, below the line between its ends
     ("(entmake '((0 . \"LWPOLYLINE\") (100 . \"AcDbEntity\") (100 . \"AcDbPolyline\") (90 . 2) (70 . 0) (10 0.0 -10.0) (42 . 1.0) (10 4.0 -10.0))) (setq made (all)) (list (num (ssget \"_C\" '(1.9 -12.5) '(2.1 -11.5))) (length (num (ssget \"_W\" '(-1.0 -11.0) '(5.0 -9.0)))))"
      "((10) 0)")
     ("(side) (list (num (ssget \"_C\" '(-1.0 -1.0 0.0) '(1.0 1.0 0.0))) (num (ssget \"_C\" '(-9.0 -9.0 0.0) '(9.0 9.0 0.0))) (num (ssget \"_W\" '(-9.0 3.0 5.0) '(-1.0 5.0 5.0))) (num (ssget \"_C\" '(-9.0 3.0 5.0) '(-1.0 5.0 5.0))))"
      "((0) (0 1 8) (2) (2 7))")
     ("(side) (list (num (ssget \"_W\" '(0.0 0.0 -20.0) '(9.0 9.0 20.0))) (num (ssget \"_C\" '(0.0 0.0 -20.0) '(9.0 9.0 20.0))))"
      "((0 3 4 7 9) (0 2 3 4 5 7 9))")
     ("(side) (null (ssget \"_W\" '(-9.0 -9.0 0.0) '(9.0 9.0 0.0)))" "T")
     ("(turned) (list (num (ssget \"_C\" '(-9.0 -9.0 0.0) '(0.0 0.0 0.0))) (num (ssget \"_W\" '(-9.0 -9.0 0.0) '(9.0 9.0 0.0))))" "((0 1 8) (0 8))")
     ("(up) (list (num (ssget \"_W\" '(-9.0 -9.0 0.0) '(0.0 0.0 0.0))) (num (ssget \"_C\" '(-9.0 3.0 5.0) '(-1.0 5.0 5.0))))" "((1 7) (2 6 8 9))")
     ;; a command
     ("(side) (command \"_.ERASE\" \"_C\" '(-9.0 -9.0 0.0) '(9.0 9.0 0.0) \"\") (length (all))" "7"))
   +cads+))

(test fences-and-polygons-lie-on-the-screen
  (%picks-in-views-give
   '(;; the circle 4 and the text 7 touch the polygon
     ("(num (ssget \"_WP\" '((-9.0 -9.0 0.0) (9.0 -9.0 0.0) (9.0 9.0 0.0) (-9.0 9.0 0.0))))" "(0 1 2 3 4 5 6 8)")
     ("(side) (list (num (ssget \"_F\" '((-9.0 -9.0 0.0) (9.0 9.0 0.0)))) (num (ssget \"_F\" '((-9.0 4.0 0.0) (9.0 4.0 0.0)))))" "((0 1 8) (0 6))")
     ("(side) (list (num (ssget \"_CP\" '((-9.0 -9.0 0.0) (0.0 -9.0 0.0) (0.0 0.0 0.0)))) (num (ssget \"_WP\" '((-9.0 -9.0 0.0) (9.0 -9.0 0.0) (9.0 9.0 0.0) (-9.0 9.0 0.0)))))"
      "((0 1 5 8) (0 1 3 5))"))
   +cads+))

(test object-snaps-look-along-the-view
  (%picks-in-views-give
   '(("(side) (list (null (os '(-5.0 4.0 0.0) \"_end\")) (null (os '(-5.0 0.0 0.0) \"_nod\")) (os '(-5.0 4.0 5.0) \"_mid\") (os '(8.0 -5.0 3.0) \"_cen\") (os '(-4.0 -8.0 3.0) \"_end\") (os '(-4.0 -8.0 3.0) \"_mid\") (os '(-5.0 0.0 4.0) \"_nea\"))"
      "(T T (-5.0 4.0 5.0) (6.0 0.0 0.0) (-4.0 -8.0 3.0) (-4.0 -8.0 1.5) (-5.0 0.0 4.0))")
     ("(up) (list (os '(0.0 5.0 12.0) \"_end\") (os '(0.0 5.0 12.0) \"_mid\") (os '(0.0 5.0 12.0) \"_nea\") (os '(-5.0 4.0 5.0) \"_nod\") (os '(-2.0 4.0 5.0) \"_cen\"))"
      "((0.0 6.0 0.0) (0.0 3.0 0.0) (0.0 5.0 0.0) (-5.0 4.0 0.0) (0.0 5.0 -10.0))"))
   +cads+))

(test a-viewport-that-looks-from-the-front-plots-what-stands
  ;; a line up of 6 and a circle around it: on the sheet, a line up and one across; not measured, the geometry tells
  (%direct-gives
   '(("(setq f (vl-filename-mktemp \"plt\" nil \".pdf\"))
(defun lines (p / h l r) (if (setq h (open f \"r\")) (progn (while (setq l (read-line h)) (if (wcmatch l p) (setq r (cons l r)))) (close h) (vl-file-delete f))) (reverse r))
(defun active () (/= 0 (logand 3 (getvar \"CMDACTIVE\"))))
(defun give (l) (command (car l)) (while (and (setq l (cdr l)) (active)) (command (car l))) (if (active) (command)))
(defun plot (l) (foreach d (list \"DWG To PDF.pc3\" \"Print As PDF.pc3\") (if (not (findfile f)) (give (subst d 'd l)))))
(entmake '((0 . \"LINE\") (10 0.0 0.0 0.0) (11 0.0 0.0 6.0)))
(setvar \"CTAB\" \"Layout1\") (command \"_.PSPACE\") (command \"_.MVIEW\" '(10.0 10.0) '(110.0 110.0)) (setq v (entget (entlast)))
(foreach g '((16 0.0 -1.0 0.0) (17 0.0 0.0 0.0) (12 0.0 0.0) (45 . 20.0)) (setq v (subst g (assoc (car g) v) v))) (entmod v)
(plot (list \"_.-PLOT\" \"_N\" \"Layout1\" \"\" 'd f \"_N\" \"_Y\"))
(defun at (s) (read (strcat \"(\" s \")\")))
;; the lines of two points, and all steps: one of them is a side of the viewport
(setq l (lines \"* [ml]\") all nil short nil)
(while (cdr l)
  (if (wcmatch (cadr l) \"* l\") (progn (setq d (distance (list (car (at (car l))) (cadr (at (car l)))) (list (car (at (cadr l))) (cadr (at (cadr l)))))) (setq all (cons d all))
    (if (and (wcmatch (car l) \"* m\") (or (null (caddr l)) (wcmatch (caddr l) \"* m\"))) (setq short (cons d short)))))
  (setq l (cdr l)))
(setq n (length (vl-remove-if-not '(lambda (d) (equal (* 0.3 d) (apply 'max short) 0.01)) all))) (<= 3 n)" "T"))
   '(:autocad-2022)))

(test the-view-of-mirror3d-is-that-of-the-screen-in-a-ucs-too
  ;; the world seen from above, in a UCS that stands: the plane of the view is that of the world; not measured
  (%direct-gives
   '(("(setq e (entmakex '((0 . \"LINE\") (10 0.0 0.0 1.0) (11 5.0 0.0 1.0)))) (command \"_.UCS\" \"_X\" 90.0) (command \"_.MIRROR3D\" e \"\" \"_V\" '(0.0 0.0 0.0) \"_Y\") (command \"_.UCS\" \"_W\") (ln)"
      "((0.0 0.0 -1.0) (5.0 0.0 -1.0))"))
   +cads+))

(test stretch-moves-the-points-that-are-seen-in-the-window
  ;; the window is before the end of the line above, along the view; not measured
  (%picks-in-views-give
   '(("(side) (command \"_.STRETCH\" \"_C\" '(0.7 0.7 7.7) '(1.3 1.3 8.3) \"\" '(0.0 0.0 0.0) '(1.0 0.0 0.0)) (mapcar '(lambda (k) (ro (cdr (assoc k (entget (nth 2 made)))))) '(10 11))"
      "((-8.0 4.0 5.0) (-1.0 4.0 5.0))"))
   +cads+))
