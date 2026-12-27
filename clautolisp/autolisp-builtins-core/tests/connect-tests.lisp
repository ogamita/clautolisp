;;;; connect-tests.lisp -- CONNECT and LCONNECT of BricsCAD, ISODRAFT, CVADD and CVREMOVE of AutoCAD (probe-more-commands-38.lsp and
;;;; -39.lsp, 2026-12-28).

(in-package #:clautolisp.autolisp-builtins-core.tests)

(in-suite autolisp-builtins-core-suite)

(defparameter +connect+
  "(vl-load-com) (setvar \"CMDECHO\" 0) (setvar \"OSMODE\" 0)
(defun ro (x) (cond ((= 'real (type x)) (/ (fix (+ (* 100.0 x) (if (< x 0) -0.5 0.5))) 100.0)) ((and (listp x) (vl-list-length x)) (mapcar 'ro x)) ((listp x) (cons (car x) (ro (cdr x)))) (T x)))
(defun li (a b c d) (entmakex (list '(0 . \"LINE\") (list 10 a b 0.0) (list 11 c d 0.0))))
(defun ar (x y r a b) (entmakex (list '(0 . \"ARC\") (list 10 x y 0.0) (cons 40 r) (cons 50 a) (cons 51 b))))
(defun pl (pts closed) (entmakex (append (list '(0 . \"LWPOLYLINE\") '(100 . \"AcDbEntity\") '(100 . \"AcDbPolyline\") (cons 90 (length pts)) (cons 70 closed)) (mapcar '(lambda (p) (cons 10 p)) pts))))
(defun col (e c) (entmod (append (entget e) (list (cons 62 c)))) e)
(defun all (/ e l) (setq e (entnext)) (while e (setq l (cons e l) e (entnext e))) (reverse l))
(defun sh (e / d r) (setq d (entget e) r nil)
  (foreach p d (cond ((member (car p) '(10 11)) (setq r (cons (ro (list (cadr p) (caddr p))) r))) ((and (= 42 (car p)) (/= 0.0 (cdr p))) (setq r (cons (ro (cdr p)) r)))
                     ((member (car p) '(50 51)) (setq r (cons (ro (cdr p)) r))) ((= 62 (car p)) (setq r (cons (cdr p) r)))))
  (append (list (substr (cdr (assoc 0 d)) 1 3)) (if (= \"LWPOLYLINE\" (cdr (assoc 0 d))) (list (logand 1 (cdr (assoc 70 d))))) (reverse r)))
(defun co (es) (command \"_.CONNECT\") (foreach e es (command e)) (command \"\") (mapcar 'sh (all)))
(defun wa (x y u v) (command \"_.BOX\" (list x y 0.0) (list u v 2.0)) (entlast))
(defun vb (e / o a b) (setq o (vlax-ename->vla-object e)) (vla-getboundingbox o 'a 'b) (list (ro (vla-get-volume o)) (ro (vlax-safearray->list a)) (ro (vlax-safearray->list b))))
(defun kn (n deg / l i) (setq i 0) (repeat (+ n deg 1) (setq l (cons (cons 40 (cond ((<= i deg) 0.0) ((>= i n) (float (- n deg))) (T (float (- i deg))))) l) i (1+ i))) (reverse l))
(defun sp (deg pts) (entmakex (append (list '(0 . \"SPLINE\") '(100 . \"AcDbEntity\") '(100 . \"AcDbSpline\") '(70 . 8) (cons 71 deg) (cons 72 (+ (length pts) deg 1)) (cons 73 (length pts)) '(74 . 0)) (kn (length pts) deg) (mapcar '(lambda (p) (list 10 (car p) (cadr p) 0.0)) pts))))
(defun cv (/ d) (setq d (entget (entlast))) (list (cdr (assoc 71 d)) (mapcar '(lambda (p) (ro (cdr p))) (vl-remove-if-not '(lambda (p) (= 40 (car p))) d)) (mapcar '(lambda (p) (ro (list (cadr p) (caddr p)))) (vl-remove-if-not '(lambda (p) (= 10 (car p))) d))))
(setq six '((0.0 0.0) (2.0 4.0) (5.0 4.0) (8.0 0.0) (11.0 -3.0) (14.0 0.0)))
"
  "CO: what there is after CONNECT of the entities. VB: the volume and the box of a solid. CV: the degree, the knots and the control points.")

(defun %connect-gives (cases dialects)
  (loop for (source value) in cases
        do (loop for dialect in dialects
                 for result = (%dialect-print dialect (concatenate 'string +connect+ source))
                 do (is (string-equal value result) "~A under ~A: ~A, not ~A" source dialect result value))))

(test connect-joins-the-nearest-ends
  (%connect-gives
   '(;; a gap, too long, far, touching, beside the middle, across
     ("(co (list (li 0.0 0.0 5.0 0.0) (li 6.0 1.0 6.0 5.0)))" "((\"LWP\" 0 (0.0 0.0) (6.0 0.0) (6.0 5.0)))")
     ("(co (list (li 0.0 0.0 6.5 0.0) (li 6.0 -0.5 6.0 5.0)))" "((\"LWP\" 0 (0.0 0.0) (6.0 0.0) (6.0 5.0)))")
     ("(co (list (li 0.0 0.0 5.0 0.0) (li 50.0 10.0 50.0 60.0)))" "((\"LWP\" 0 (0.0 0.0) (50.0 0.0) (50.0 60.0)))")
     ("(co (list (li 0.0 0.0 5.0 0.0) (li 5.0 0.0 5.0 5.0)))" "((\"LWP\" 0 (0.0 0.0) (5.0 0.0) (5.0 5.0)))")
     ("(co (list (li 0.0 0.0 10.0 0.0) (li 5.0 1.0 5.0 6.0)))" "((\"LWP\" 0 (0.0 0.0) (5.0 0.0) (5.0 6.0)))")
     ("(co (list (li 0.0 0.0 10.0 0.0) (li 3.0 -2.0 3.0 6.0)))" "((\"LWP\" 0 (3.0 6.0) (3.0 0.0) (10.0 0.0)))")
     ("(co (list (li 0.0 0.0 5.0 0.0) (li 6.0 3.0 9.0 4.0)))" "((\"LWP\" 0 (9.0 4.0) (-3.0 0.0) (5.0 0.0)))")
     ;; the first piece gives the colour
     ("(co (list (col (li 6.0 1.0 6.0 5.0) 2) (col (li 0.0 0.0 5.0 0.0) 1)))" "((\"LWP\" 0 1 (0.0 0.0) (6.0 0.0) (6.0 5.0)))")
     ;; lines on one line; beside each other
     ("(co (list (li 0.0 0.0 5.0 0.0) (li 6.0 0.0 9.0 0.0)))" "((\"LIN\" (0.0 0.0) (9.0 0.0)))")
     ("(co (list (li 0.0 0.0 5.0 0.0) (li 3.0 0.0 9.0 0.0)))" "((\"LIN\" (0.0 0.0) (9.0 0.0)))")
     ("(length (co (list (li 0.0 0.0 5.0 0.0) (li 0.0 1.0 5.0 1.0))))" "2")
     ("(length (co (list (li 0.0 0.0 5.0 0.0) (li 6.0 0.5 9.0 0.5))))" "2")
     ;; more than two
     ("(co (list (li 0.0 5.0 0.0 1.0) (li 1.0 0.0 8.0 0.0) (li 10.0 1.0 10.0 5.0)))" "((\"LWP\" 0 (0.0 5.0) (0.0 0.0) (10.0 0.0) (10.0 5.0)))")
     ("(co (list (li 0.0 0.0 4.0 0.0) (li 5.0 1.0 5.0 6.0) (li 6.0 7.0 12.0 7.0) (li 12.0 8.0 12.0 12.0)))" "((\"LWP\" 0 (0.0 0.0) (5.0 0.0) (5.0 7.0) (12.0 7.0) (12.0 12.0)))")
     ("(co (list (li 0.0 0.0 10.0 0.0) (li 2.0 1.0 2.0 6.0) (li 5.0 1.0 5.0 6.0) (li 8.0 1.0 8.0 6.0)))"
      "((\"LIN\" (5.0 1.0) (5.0 6.0)) (\"LWP\" 0 (8.0 6.0) (8.0 0.0) (2.0 0.0) (2.0 6.0)))")
     ("(co (list (li 1.0 0.0 9.0 0.0) (li 10.0 1.0 10.0 9.0) (li 9.0 10.0 1.0 10.0) (li 0.0 9.0 0.0 1.0)))" "((\"LWP\" 1 (0.0 10.0) (0.0 0.0) (10.0 0.0) (10.0 10.0)))")
     ;; polylines and arcs
     ("(co (list (pl '((0.0 0.0) (3.0 0.0) (3.0 3.0)) 0) (pl '((4.0 4.0) (8.0 4.0)) 0)))" "((\"LWP\" 0 (0.0 0.0) (3.0 0.0) (3.0 4.0) (8.0 4.0)))")
     ("(co (list (li 0.0 0.0 5.0 0.0) (pl '((6.0 1.0) (6.0 5.0) (-1.0 5.0) (-1.0 1.0)) 0)))" "((\"LWP\" 1 (6.0 0.0) (6.0 5.0) (-1.0 5.0) (-1.0 0.0)))")
     ("(length (co (list (pl '((0.0 0.0) (4.0 0.0) (4.0 3.0)) 1) (li 5.0 1.0 9.0 1.0))))" "2")
     ("(co (list (li 0.0 0.0 4.0 0.0) (ar 5.0 2.0 2.0 -1.5 1.5)))" "((\"LWP\" 0 (0.0 0.0) (5.0 0.0) 0.97 (5.14 3.99)))")
     ("(co (list (ar 0.0 0.0 3.0 0.0 1.5707963) (ar 5.0 0.0 3.0 1.5707963 3.0)))" "((\"LWP\" 0 (5.0 3.0) 0.25 (2.5 1.66) 0.25 (0.0 3.0)))")
     ("(li 0.0 0.0 5.0 0.0) (li 6.0 1.0 6.0 5.0) (command \"_.CONNECT\" \"_E\") (list (logand 3 (getvar \"CMDACTIVE\")) (mapcar 'sh (all)))" "(0 ((\"LWP\" 0 (0.0 0.0) (6.0 0.0) (6.0 5.0))))"))
   '(:bricscad-v25 :bricscad-v27))
  ;; arcs of one circle
  (%connect-gives '(("(co (list (ar 0.0 0.0 3.0 0.0 1.5) (ar 0.0 0.0 3.0 1.7 3.0)))" "((\"ARC\" (0.0 0.0) 0.0 3.0))")) '(:bricscad-v27))
  (%connect-gives '(("(length (co (list (ar 0.0 0.0 3.0 0.0 1.5) (ar 0.0 0.0 3.0 1.7 3.0))))" "2")) '(:bricscad-v25)))

(test lconnect-makes-corners-of-walls
  (%connect-gives
   '(("(setq a (wa 0.0 0.0 5.0 1.0) b (wa 6.0 2.0 7.0 9.0)) (command \"_.LCONNECT\" a b \"\") (list (vb a) (vb b))" "((13.0 (0.0 0.0 0.0) (7.0 1.0 2.0)) (17.0 (6.0 0.0 0.0) (7.0 9.0 2.0)))")
     ("(setq a (wa 0.0 0.0 5.0 1.0) b (wa 6.0 2.0 7.0 9.0)) (command \"_.LCONNECT\" a b \"_S\" \"\") (list (vb a) (vb b))" "((12.0 (0.0 0.0 0.0) (6.0 1.0 2.0)) (18.0 (6.0 0.0 0.0) (7.0 9.0 2.0)))")
     ("(setq a (wa 0.0 0.0 5.0 1.0) b (wa 6.0 2.0 7.0 9.0)) (command \"_.LCONNECT\" a b \"_S\" \"_S\" \"\") (list (vb a) (vb b))" "((14.0 (0.0 0.0 0.0) (7.0 1.0 2.0)) (16.0 (6.0 1.0 0.0) (7.0 9.0 2.0)))")
     ("(setq a (wa 0.0 0.0 5.0 1.0) b (wa 6.0 2.0 7.0 9.0)) (command \"_.LCONNECT\" a b \"_S\" \"_S\" \"_S\" \"\") (list (vb a) (vb b))" "((12.0 (0.0 0.0 0.0) (6.0 1.0 2.0)) (16.0 (6.0 1.0 0.0) (7.0 9.0 2.0)))")
     ("(setq a (wa 0.0 0.0 9.0 1.0) b (wa 4.0 2.0 5.0 9.0)) (command \"_.LCONNECT\" a b \"\") (list (vb a) (vb b))" "((9.0 (4.0 0.0 0.0) (9.0 1.0 2.0)) (17.0 (4.0 0.0 0.0) (5.0 9.0 2.0)))")
     ("(setq a (wa 0.0 0.0 4.0 1.0) b (wa 6.0 0.0 9.0 1.0)) (command \"_.LCONNECT\" a b \"\") (list (vb a) (vb b))" "((8.0 (0.0 0.0 0.0) (4.0 1.0 2.0)) (6.0 (6.0 0.0 0.0) (9.0 1.0 2.0)))"))
   '(:bricscad-v27)))

(test isodraft
  (%connect-gives
   '(("(mapcar '(lambda (k) (command \"_.ISODRAFT\" k) (list (getvar \"SNAPSTYL\") (getvar \"SNAPISOPAIR\"))) '(\"_L\" \"_T\" \"_R\" \"\" \"_O\"))" "((1 0) (1 1) (1 2) (1 2) (0 2))"))
   '(:autocad-2022)))

(test cvadd-and-cvremove
  (%connect-gives
   '(("(sp 3 '((0.0 0.0) (2.0 4.0) (6.0 4.0) (8.0 0.0))) (command \"_.CVADD\" (entlast) '(4.0 3.0 0.0)) (cv)"
      "(3 (0.0 0.0 0.0 0.0 0.5 1.0 1.0 1.0 1.0) ((0.0 0.0) (2.0 4.0) (4.0 4.0) (6.0 4.0) (8.0 0.0)))")
     ("(sp 3 six) (command \"_.CVADD\" (entlast) '(1.0 1.0 0.0)) (cv)"
      "(3 (0.0 0.0 0.0 0.0 0.11 1.0 2.0 3.0 3.0 3.0 3.0) ((0.0 0.0) (0.68 1.35) (2.0 4.0) (5.0 4.0) (8.0 0.0) (11.0 -3.0) (14.0 0.0)))")
     ("(sp 3 six) (command \"_.CVADD\" (entlast) '(6.5 2.0 0.0)) (cv)"
      "(3 (0.0 0.0 0.0 0.0 1.0 1.49 2.0 3.0 3.0 3.0 3.0) ((0.0 0.0) (2.0 4.0) (5.0 4.0) (6.46 2.06) (8.0 0.0) (11.0 -3.0) (14.0 0.0)))")
     ;; the knot alone
     ("(sp 3 six) (command \"_.CVADD\" (entlast) \"_E\" '(3.5 3.4 0.0)) (cv)"
      "(3 (0.0 0.0 0.0 0.0 0.68 1.0 2.0 3.0 3.0 3.0 3.0) ((0.0 0.0) (1.37 2.74) (3.03 4.0) (5.68 3.09) (8.0 0.0) (11.0 -3.0) (14.0 0.0)))")
     ("(sp 2 '((0.0 0.0) (2.0 4.0) (5.0 4.0) (8.0 0.0))) (command \"_.CVADD\" (entlast) '(3.5 4.0 0.0)) (cv)"
      "(2 (0.0 0.0 0.0 1.0 1.0 2.0 2.0 2.0) ((0.0 0.0) (2.0 4.0) (3.5 4.0) (5.0 4.0) (8.0 0.0)))")
     ;; an end, a middle one
     ("(sp 3 six) (command \"_.CVREMOVE\" (entlast) '(0.0 0.0 0.0)) (cv)" "(3 (0.0 0.0 0.0 0.0 2.0 3.0 3.0 3.0 3.0) ((2.0 4.0) (5.0 4.0) (8.0 0.0) (11.0 -3.0) (14.0 0.0)))")
     ("(sp 3 six) (command \"_.CVREMOVE\" (entlast) '(4.6 3.0 0.0)) (cv)" "(3 (0.0 0.0 0.0 0.0 2.0 3.0 3.0 3.0 3.0) ((0.0 0.0) (2.0 4.0) (8.0 0.0) (11.0 -3.0) (14.0 0.0)))")
     ("(sp 3 six) (command \"_.CVREMOVE\" (entlast) '(8.0 0.0 0.0)) (cv)" "(3 (0.0 0.0 0.0 0.0 1.0 3.0 3.0 3.0 3.0) ((0.0 0.0) (2.0 4.0) (5.0 4.0) (11.0 -3.0) (14.0 0.0)))")
     ;; without an inner knot the degree gets lower
     ("(sp 3 '((0.0 0.0) (2.0 4.0) (6.0 4.0) (8.0 0.0))) (command \"_.CVREMOVE\" (entlast) '(2.0 4.0 0.0)) (cv)" "(2 (0.0 0.0 0.0 1.0 1.0 1.0) ((0.0 0.0) (6.0 4.0) (8.0 0.0)))")
     ("(sp 2 '((0.0 0.0) (2.0 4.0) (5.0 4.0))) (command \"_.CVREMOVE\" (entlast) '(2.0 4.0 0.0)) (list (cv) (cdr (assoc 70 (entget (entlast)))))" "((1 (0.0 0.0 1.0 1.0) ((0.0 0.0) (5.0 4.0))) 24)")
     ;; a line is asked for again
     ("(li 0.0 0.0 1.0 0.0) (command \"_.CVADD\" (entlast)) (logand 3 (getvar \"CMDACTIVE\"))" "1"))
   '(:autocad-2022)))
