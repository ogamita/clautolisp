;;;; sweep-along-curve-tests.lisp -- SWEEP and EXTRUDE along splines, helices and ellipses, Scale and Twist, and where an outline goes on
;;;; the path. The numbers are those of AutoCAD 2022 and BricsCAD V25 (probe-sweep-along-curves, probe-sweep-places).

(in-package #:clautolisp.autolisp-builtins-core.tests)

(in-suite autolisp-builtins-core-suite)

(defparameter *curved-sweep-prelude*
  "(vl-load-com) (setvar \"DELOBJ\" 0) (setvar \"DIMZIN\" 0)
   (defun kind (e) (cdr (assoc 0 (entget e))))
   (defun spz (l c / n k i) (setq n (length l) k '(0.0 0.0 0.0 0.0) i 1) (repeat (- n 4) (setq k (cons (float i) k) i (1+ i))) (repeat 4 (setq k (cons (float i) k)))
     (entmake (append (list '(0 . \"SPLINE\") '(100 . \"AcDbEntity\") '(100 . \"AcDbSpline\") (cons 70 c) '(71 . 3) (cons 72 (+ n 4)) (cons 73 n) '(74 . 0))
       (mapcar '(lambda (x) (cons 40 x)) (reverse k)) (mapcar '(lambda (x) (cons 10 x)) l))) (entlast))
   (defun ln (a b) (entmakex (list '(0 . \"LINE\") (cons 10 a) (cons 11 b))))
   (defun ci () (entmakex (list '(0 . \"CIRCLE\") '(10 0.0 0.0 0.0) '(40 . 0.5))))
   (defun pl (l) (entmakex (append (list '(0 . \"LWPOLYLINE\") '(100 . \"AcDbEntity\") '(100 . \"AcDbPolyline\") (cons 90 (length l)) '(70 . 1)) (mapcar '(lambda (p) (cons 10 p)) l))))
   (defun re () (pl '((-0.5 -0.25) (0.5 -0.25) (0.5 0.25) (-0.5 0.25))))
   (defun tr () (pl '((0.0 0.0) (2.0 0.0) (0.0 1.0))))
   (defun li () (ln '(-0.5 0.0 0.0) '(0.5 0.0 0.0)))
   (setq flat '((0.0 0.0 0.0) (0.0 0.0 3.0) (4.0 0.0 5.0) (8.0 0.0 3.0) (8.0 0.0 8.0)) space '((0.0 0.0 0.0) (0.0 0.0 4.0) (5.0 3.0 6.0) (6.0 8.0 3.0) (10.0 8.0 9.0))
         ring '((4.0 0.0 0.0) (6.0 4.0 0.0) (0.0 8.0 0.0) (-6.0 4.0 0.0) (-4.0 -4.0 0.0) (2.0 -4.0 0.0) (4.0 0.0 0.0)))
   (defun up () (ln '(0.0 0.0 0.0) '(0.0 0.0 6.0)))
   (defun hx (r s) (command \"_.HELIX\" '(0.0 0.0 0.0) r s 6.0) (entlast))
   (defun el (b) (entmakex (list '(0 . \"ELLIPSE\") '(100 . \"AcDbEntity\") '(100 . \"AcDbEllipse\") '(10 0.0 0.0 0.0) '(11 6.0 0.0 0.0) '(210 0.0 0.0 1.0) '(40 . 0.5) '(41 . 0.0) (cons 42 b))))
   (defun joined () (command \"_.PLINE\" '(0.0 0.0 0.0) '(6.0 0.0 0.0) \"_A\" '(8.0 2.0 0.0) \"_L\" '(8.0 8.0 0.0) \"\") (entlast))
   (defun made (name mode a opts b / z e v p q)
     (setq z (entlast)) (apply 'command (append (list name \"_MO\" mode a \"\") opts (list b))) (repeat 6 (if (/= 0 (logand 3 (getvar \"CMDACTIVE\"))) (command)))
     (setq e (entlast))
     (if (equal e z) nil
       (progn (setq v (vlax-ename->vla-object e)) (vla-getboundingbox v 'p 'q)
         (if (= \"_SU\" mode) (command \"_.AREA\" \"_O\" e))
         (mapcar '(lambda (x) (rtos x 2 6)) (append (list (if (= \"_SU\" mode) (getvar \"AREA\") (vla-get-volume v))) (vlax-safearray->list p) (vlax-safearray->list q))))))
")

(defun %curved-sweeps-give (dialects tolerance &rest cases)
  "Each case: a call of MADE, and the volume or the area and the two corners of the box that come of it, or NIL when nothing does."
  (dolist (dialect dialects)
    (loop for (call . expected) in cases
          do (let* ((*read-eval* nil) (*read-default-float-format* 'double-float)
                    (text (%dialect-print dialect (format nil "~A (setq r nil) (setq r ~A) r" *curved-sweep-prelude* call)))
                    (got (let ((read (ignore-errors (read-from-string text)))) (if (listp read) read '()))))
               (is (and (= (length got) (length expected))
                        (every (lambda (one other) (< (abs (- (read-from-string one) other)) (* tolerance (+ 1 (abs other))))) got expected))
                   "~A: ~A~%gives ~A" dialect call text)))))

(test sweeps-along-splines-helices-and-ellipses
  (%curved-sweeps-give
   '(:autocad-2022 :bricscad-v25) 3d-4
   '("(made \"_.SWEEP\" \"_SO\" (ci) nil (spz flat 8))" 10.5793d0 -0.5d0 -0.5d0 0d0 8.5d0 0.5d0 8d0)
   '("(made \"_.SWEEP\" \"_SO\" (re) nil (spz space 0))" 9.1508d0 -0.5d0 -0.25d0 0d0 10.4361d0 8.3027d0 9.2907d0)
   '("(made \"_.SWEEP\" \"_SO\" (ci) nil (hx 3.0 3.0))" 44.6625d0 -3.5d0 -3.5d0 -0.4972d0 3.5d0 3.5d0 6.4972d0)
   '("(made \"_.SWEEP\" \"_SO\" (ci) nil (el (* 2 pi)))" 22.8279d0 -6.5d0 -3.5d0 -0.5d0 6.5d0 3.5d0 0.5d0)
   '("(made \"_.SWEEP\" \"_SO\" (ci) nil (spz ring 9))" 23.9212d0 -5.4193d0 -3.9641d0 -0.5d0 5.1534d0 6.8844d0 0.5d0)
   '("(made \"_.SWEEP\" \"_SU\" (li) nil (hx 3.0 3.0))" 56.869d0 -3.5d0 -3.5d0 0d0 3.5d0 3.5d0 6d0)
   '("(made \"_.EXTRUDE\" \"_SO\" (re) '(\"_P\") (spz flat 8))" 6.7351d0 -0.5d0 -0.25d0 0d0 8.5d0 0.25d0 8d0))
  ;; the middle of a rectangle is not the same on both
  (%curved-sweeps-give '(:autocad-2022) 3d-4 '("(made \"_.SWEEP\" \"_SO\" (re) nil (hx 4.0 2.0))" 28.7038d0 -4.1946d0 -4.028d0 -0.2361d0 4.5267d0 4.3612d0 6.2599d0))
  (%curved-sweeps-give '(:bricscad-v25) 3d-4 '("(made \"_.SWEEP\" \"_SO\" (re) nil (spz ring 9))" 15.2288d0 -5.4193d0 -3.9641d0 -0.25d0 5.1534d0 6.8844d0 0.25d0)))

(test sweeps-that-grow-or-turn
  (%curved-sweeps-give
   '(:autocad-2022 :bricscad-v25) 3d-4
   '("(made \"_.SWEEP\" \"_SO\" (re) '(\"_T\" 90.0) (up))" 3d0 -0.559d0 -0.559d0 0d0 0.559d0 0.559d0 6d0)
   '("(made \"_.SWEEP\" \"_SO\" (re) '(\"_T\" 90.0) (spz space 0))" 9.1506d0 -0.5012d0 -0.2579d0 0d0 10.2518d0 8.5249d0 9.1679d0))
  (%curved-sweeps-give
   '(:autocad-2022) 2d-3
   '("(made \"_.SWEEP\" \"_SO\" (re) '(\"_S\" 0.5) (up))" 1.75d0 -0.5d0 -0.25d0 0d0 0.5d0 0.25d0 6d0)
   '("(made \"_.SWEEP\" \"_SO\" (ci) '(\"_S\" 0.5) (up))" 2.7489d0 -0.5d0 -0.5d0 0d0 0.5d0 0.5d0 6d0)
   '("(made \"_.SWEEP\" \"_SO\" (re) '(\"_S\" 0.5) (spz flat 8))" 3.8293d0 -0.5d0 -0.25d0 0d0 8.2506d0 0.25d0 8d0)
   '("(made \"_.SWEEP\" \"_SO\" (re) '(\"_S\" 0.5 \"_T\" 90.0) (up))" 1.7466d0 -0.5061d0 -0.3979d0 0d0 0.5061d0 0.3979d0 6d0)
   ;; not all around, and not over a corner
   '("(made \"_.SWEEP\" \"_SO\" (re) '(\"_S\" 0.5) (el (* 2 pi)))")
   '("(made \"_.SWEEP\" \"_SO\" (re) '(\"_T\" 90.0) (el (* 2 pi)))")
   '("(made \"_.SWEEP\" \"_SO\" (re) '(\"_T\" 90.0) (progn (command \"_.PLINE\" '(0.0 0.0) '(6.0 0.0) '(6.0 6.0) \"\") (entlast)))"))
  ;; evenly with the length of a polyline
  (is (every (lambda (one other) (< (abs (- one other)) 1d-2))
             (let ((*read-default-float-format* 'double-float))
               (mapcar #'read-from-string
                       (read-from-string
                        (%dialect-print :autocad-2022 (format nil "~A (mapcar 'car (list (made \"_.SWEEP\" \"_SO\" (re) '(\"_S\" 0.5) (joined)) (made \"_.SWEEP\" \"_SO\" (re) '(\"_T\" 90.0) (joined))))"
                                                             *curved-sweep-prelude*)))))
             '(4.4108d0 7.5635d0)))
  ;; BricsCAD has no Scale and goes on to ask for the path
  (%curved-sweeps-give '(:bricscad-v25) 3d-4 '("(made \"_.SWEEP\" \"_SO\" (re) '(\"_SC\" 0.5) (up))" 3d0 -0.5d0 -0.25d0 0d0 0.5d0 0.25d0 6d0)
                       '("(made \"_.SWEEP\" \"_SO\" (re) '(\"_S\" 0.5) (up))")))

(test where-an-outline-goes-on-the-path
  ;; it stays when the path begins in its box and leaves its plane there
  (%curved-sweeps-give
   '(:autocad-2022 :bricscad-v25) 2d-4
   '("(made \"_.SWEEP\" \"_SO\" (tr) nil (ln '(1.5 0.9 0.0) '(1.5 0.9 6.0)))" 6d0 0d0 0d0 0d0 2d0 1d0 6d0)
   '("(made \"_.SWEEP\" \"_SO\" (re) nil (ln '(0.5 0.25 0.0) '(0.5 0.25 6.0)))" 3d0 -0.5d0 -0.25d0 0d0 0.5d0 0.25d0 6d0))
  ;; turned like the others on AutoCAD, as little as it can on BricsCAD
  (%curved-sweeps-give '(:autocad-2022) 2d-4 '("(made \"_.SWEEP\" \"_SO\" (re) nil (ln '(0.2 0.1 0.0) '(2.2 0.1 6.0)))" 3.1623d0 0.0577d0 -0.6d0 -0.1107d0 2.532d0 0.4d0 6.0474d0))
  (%curved-sweeps-give '(:bricscad-v25) 2d-4 '("(made \"_.SWEEP\" \"_SO\" (re) nil (ln '(0.2 0.1 0.0) '(2.2 0.1 6.0)))" 3.1623d0 -0.4641d0 -0.25d0 -0.0949d0 2.4846d0 0.25d0 6.2214d0))
  ;; AutoCAD turns it by where the path goes, begins at the end nearer to the pick, 0,0 without one, and goes the other way along a closed spline
  (%curved-sweeps-give
   '(:autocad-2022) 2d-4
   '("(made \"_.SWEEP\" \"_SO\" (tr) nil (ln '(4.0 0.0 0.0) '(6.0 4.0 0.0)))" 4.4721d0 3.3135d0 -0.5512d0 -0.7082d0 7.1024d0 4.3432d0 0.2918d0)
   '("(made \"_.SWEEP\" \"_SO\" (tr) nil (ln '(4.0 0.0 0.0) '(2.0 -4.0 0.0)))" 4.4721d0 1.3135d0 -4.5512d0 -0.2918d0 5.1024d0 0.3432d0 0.7082d0)
   '("(made \"_.SWEEP\" \"_SO\" (tr) nil (ln '(4.0 0.0 0.0) '(3.0 2.0 3.0)))" 3.7417d0 2.2089d0 -0.8511d0 -0.1744d0 4.9977d0 2.7605d0 3.4232d0)
   '("(made \"_.SWEEP\" \"_SO\" (tr) nil (ln '(-4.0 0.0 0.0) '(-7.0 0.0 1.0)))" 3.1623d0 -7.0923d0 -1.2325d0 -0.2769d0 -3.7761d0 0.7675d0 1.6718d0)
   '("(made \"_.SWEEP\" \"_SO\" (tr) nil (ln '(-4.0 0.0 0.0) '(-7.0 1.0 1.0)))" 3.3166d0 -7.4453d0 -0.7559d0 -0.6752d0 -3.5268d0 2.1414d0 1.2782d0)
   '("(made \"_.SWEEP\" \"_SO\" (tr) nil (spz ring 9))" 29.8241d0 -6.1518d0 -4.6966d0 -0.2918d0 5.8859d0 7.6169d0 0.7082d0))
  (flet ((centre (pick)
           (%dialect-print :autocad-2022 (format nil "~A (setq a (re) b (ln '(4.0 0.0 0.0) '(3.0 0.0 0.0))) (command \"_.SWEEP\" \"_MO\" \"_SO\" a \"\" \"_S\" 0.5 ~A)
                                                      (rtos (car (vlax-get (vlax-ename->vla-object (entlast)) 'Centroid)) 2 4)" *curved-sweep-prelude* pick))))
    (is (search "3.3929" (centre "b")))
    (is (search "3.6071" (centre "(list b '(4.0 0.0 0.0))")))))

(test solids-along-curves-are-closed
  (uiop:with-temporary-file (:pathname file :type "stl")
    (dolist (call '("(made \"_.SWEEP\" \"_SO\" (re) '(\"_T\" 90.0) (spz flat 8))" "(made \"_.SWEEP\" \"_SO\" (re) '(\"_S\" 0.5) (joined))"))
      (%dialect-print :autocad-2022 (format nil "~A ~A (setq e (entlast)) (command \"_.MOVE\" e \"\" '(0.0 0.0 0.0) '(50.0 50.0 50.0)) (command \"_.STLOUT\" e \"\" \"_N\" ~S)"
                                            *curved-sweep-prelude* call (%lisp-path file)))
      (let ((triangles (%stl-triangles file)))
        (is (< 11 (length triangles)) "~A" call)
        (is (zerop (%open-sides triangles)) "~A is open" call)))))

(test the-scale-of-a-swept-surface-is-no-linetype-scale
  (uiop:with-temporary-file (:pathname file :type "dxf")
    (uiop:delete-file-if-exists file)
    (is (string= "((\"0.500\" \"0.524\" \"3.000\") (\"0.500\" \"0.524\" \"5.000\") (\"0.500\" \"0.524\" \"5.000\"))"
                 (%dialect-print :autocad-2022
                                 (format nil "~A (defun look (v) (mapcar '(lambda (x) (rtos (vlax-get v x) 2 3)) '(Scale Twist LinetypeScale)))
   (made \"_.SWEEP\" \"_SU\" (li) '(\"_S\" 0.5 \"_T\" 30.0) (up)) (setq e (entlast) v (vlax-ename->vla-object e)) (vlax-put v 'LinetypeScale 3.0) (setq one (look v))
   (command \"_.CHPROP\" e \"\" \"_S\" 5.0 \"\") (setq two (look v)) (command \"_.DXFOUT\" ~S \"16\") (command \"_.ERASE\" e \"\") (command \"_.DXFIN\" ~S)
   (list one two (look (vlax-ename->vla-object (entlast))))" *curved-sweep-prelude* (%lisp-path file) (%lisp-path file)))))))

(test solids-that-a-method-extrudes-along-curves
  (let ((source (format nil "~A (defun along (p / r) (command \"_.REGION\" (re) \"\") (setq r (vl-catch-all-apply 'vla-addextrudedsolidalongpath
     (list (vla-get-modelspace (vla-get-activedocument (vlax-get-acad-object))) (vlax-ename->vla-object (entlast)) (vlax-ename->vla-object p))))
     (if (vl-catch-all-error-p r) 'no (rtos (vla-get-volume r) 2 3)))
   (list (along (spz flat 8)) (along (hx 4.0 2.0)) (along (spz space 0)))" *curved-sweep-prelude*)))
    ;; AutoCAD takes only a path that is in a plane; BricsCAD does not tilt the outline along a helix
    (is (string= "(\"6.735\" NO NO)" (%dialect-print :autocad-2022 source)))
    (is (string= "(\"6.735\" \"3.000\" \"9.151\")" (%dialect-print :bricscad-v25 source)))))
