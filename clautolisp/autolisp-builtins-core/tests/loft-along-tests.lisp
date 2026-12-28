;;;; loft-along-tests.lisp -- LOFT along a path, with guides and to a point (probe-loft-along-and-to-points.lsp and its -2 to -4, 2026-12-28).

(in-package #:clautolisp.autolisp-builtins-core.tests)

(in-suite autolisp-builtins-core-suite)

(defparameter *loft-along-prelude*
  "(vl-load-com) (setvar \"DELOBJ\" 0) (setvar \"DIMZIN\" 0) (setvar \"LOFTNORMALS\" 1)
   (defun kind (e) (cdr (assoc 0 (entget e))))
   (defun spz (l c / n k i) (setq n (length l) k '(0.0 0.0 0.0 0.0) i 1) (repeat (- n 4) (setq k (cons (float i) k) i (1+ i))) (repeat 4 (setq k (cons (float i) k))) (entmake (append (list '(0 . \"SPLINE\") '(100 . \"AcDbEntity\") '(100 . \"AcDbSpline\") (cons 70 c) '(71 . 3) (cons 72 (+ n 4)) (cons 73 n) '(74 . 0)) (mapcar '(lambda (x) (cons 40 x)) (reverse k)) (mapcar '(lambda (x) (cons 10 x)) l))) (entlast))
   (defun ln (a b) (entmakex (list '(0 . \"LINE\") (cons 10 a) (cons 11 b))))
   (defun arc (c r n s e) (entmakex (list '(0 . \"ARC\") '(100 . \"AcDbEntity\") '(100 . \"AcDbCircle\") (cons 10 (trans c 0 n)) (cons 40 r) (cons 210 n) '(100 . \"AcDbArc\") (cons 50 s) (cons 51 e))))
   (defun cz (z r) (entmakex (list '(0 . \"CIRCLE\") (list 10 0.0 0.0 z) (cons 40 r))))
   (defun cx (x z r) (entmakex (list '(0 . \"CIRCLE\") (cons 10 (trans (list x 0.0 z) 0 '(1.0 0.0 0.0))) (cons 40 r) '(210 1.0 0.0 0.0))))
   (defun qz (z a b / l) (setq l (list (list (- a) (- b)) (list a (- b)) (list a b) (list (- a) b))) (entmakex (append (list '(0 . \"LWPOLYLINE\") '(100 . \"AcDbEntity\") '(100 . \"AcDbPolyline\") '(90 . 4) '(70 . 1) (cons 38 z)) (mapcar '(lambda (p) (cons 10 p)) l))))
   (defun qx (x z a b / l) (setq l (list (list (- a) (- z b)) (list a (- z b)) (list a (+ z b)) (list (- a) (+ z b)))) (entmakex (append (list '(0 . \"LWPOLYLINE\") '(100 . \"AcDbEntity\") '(100 . \"AcDbPolyline\") '(90 . 4) '(70 . 1) (cons 38 x)) (mapcar '(lambda (p) (cons 10 p)) l) (list '(210 1.0 0.0 0.0)))))
   (defun quarter () (arc '(5.0 0.0 0.0) 5.0 '(0.0 -1.0 0.0) (/ pi 2) pi))
   (defun cxy (x z r) (entmakex (list '(0 . \"CIRCLE\") (list 10 x 0.0 z) (cons 40 r))))
   (defun gd (a m b) (spz (list a (list (car m) (cadr m) 2.0) (list (car m) (cadr m) 4.0) b) 8))
   (defun soft () (spz '((0.0 0.0 0.0) (0.0 0.0 2.0) (0.5 0.0 3.0) (0.0 0.0 4.0) (0.0 0.0 6.0)) 8))
   (defun cd (deg r / a n) (setq a (* deg (/ pi 180)) n (list (sin a) 0.0 (cos a))) (entmakex (list '(0 . \"CIRCLE\") (cons 10 (trans (list (- 5.0 (* 5.0 (cos a))) 0.0 (* 5.0 (sin a))) 0 n)) (cons 40 r) (cons 210 n))))
   (defun pl (l) (entmakex (append (list '(0 . \"LWPOLYLINE\") '(100 . \"AcDbEntity\") '(100 . \"AcDbPolyline\") (cons 90 (length l)) '(70 . 1)) (mapcar '(lambda (p) (cons 10 p)) l))))
   (defun gz (a m b z1 z2) (spz (list a (list (car m) (cadr m) z1) (list (car m) (cadr m) z2) b) 8))
   (defun end () (repeat 6 (if (/= 0 (logand 3 (getvar \"CMDACTIVE\"))) (command))))
   (defun value (x) (cond ((atom x) x) ((= 'quote (car x)) (cadr x)) (T (eval x))))
   (defun lo (mode first then / z e v p q)
     (setq first (mapcar 'value first) then (mapcar 'value then) z (entlast))
     (command \"_.LOFT\" \"_MO\" mode)
     (foreach x (append first '(\"\") then) (if (/= 0 (logand 3 (getvar \"CMDACTIVE\"))) (command x))) (end) (setq e (entlast))
     (if (equal e z) nil
       (progn (setq v (vlax-ename->vla-object e)) (vla-getboundingbox v 'p 'q)
         (if (= \"_SU\" mode) (command \"_.AREA\" \"_O\" e))
         (mapcar '(lambda (x) (rtos x 2 6)) (append (list (if (= \"_SU\" mode) (getvar \"AREA\") (vla-get-volume v))) (vlax-safearray->list p) (vlax-safearray->list q))))))"
  "(LO MODE SECTIONS OPTIONS) runs LOFT, and gives the volume or the area of what it makes and the two corners of its box.")

(defun %lofts-along-give (dialect tolerance &rest cases)
  "Each case: a call of LO, and the volume or the area and the two corners of the box that come of it, or nothing."
  (loop for (call . expected) in cases
        do (let* ((*read-eval* nil) (*read-default-float-format* 'double-float)
                  (text (%dialect-print dialect (format nil "~A (setq r nil) (setq r ~A) r" *loft-along-prelude* call)))
                  (got (let ((read (ignore-errors (read-from-string text)))) (if (listp read) read '()))))
             (is (and (= (length got) (length expected))
                      (every (lambda (one other) (< (abs (- (read-from-string one) other)) (* tolerance (+ 1 (abs other))))) got expected))
                 "~A: ~A~%gives ~A" dialect call text))))

(test lofts-along-a-path
  (%lofts-along-give
   :autocad-2022 13d-4
   '("(lo \"_SO\" '((cz 0.0 1.0) (cz 6.0 2.0)) '(\"_P\" (soft)))" 44.8236d0 -2.0d0 -2.0d0 0.0d0 2.0d0 2.0d0 6.0d0)
   '("(lo \"_SO\" '((cz 0.0 1.0) (cd 45.0 2.0) (cx 5.0 5.0 1.0)) '(\"_P\" (quarter)))" 65.2277d0 -1.1821d0 -2.0d0 0.0d0 5.0d0 2.0d0 6.1821d0)
   '("(lo \"_SO\" '((qz 0.0 1.0 0.5) (cd 45.0 1.0) (qx 5.0 5.0 0.5 1.0)) '(\"_P\" (quarter)))" 20.8402d0 -1.0d0 -1.0d0 0.0d0 5.0d0 1.0d0 6.0d0)
   '("(lo \"_SO\" '((cz 0.0 1.0) (cxy 2.0 6.0 2.0)) '(\"_P\" (ln (quote (0.0 0.0 0.0)) (quote (2.0 0.0 6.0)))))" 43.9823d0 -1.0d0 -2.0d0 0.0d0 4.0d0 2.0d0 6.0d0)
   '("(lo \"_SU\" '((ln (quote (0.0 -1.0 0.0)) (quote (0.0 1.0 0.0))) (ln (quote (5.0 -2.0 5.0)) (quote (5.0 2.0 5.0)))) '(\"_P\" (quarter)))" 23.5619d0 0.0d0 -2.0d0 0.0d0 5.0d0 2.0d0 5.0d0)
   '("(lo \"_SO\" '((cz 0.0 1.0) (cx 5.0 5.0 2.0)) '(\"_P\" (quarter)))" 57.5727d0 -1.0334d0 -2.0d0 0.0d0 5.0d0 2.0d0 7.0d0))
  (%lofts-along-give
   :autocad-2022 13d-4
   '("(lo \"_SO\" '((cz 0.0 1.0) (cz 2.0 2.0) (cz 3.0 1.5) (cz 6.0 3.0)) '(\"_P\" (ln (quote (0.0 0.0 0.0)) (quote (0.0 0.0 6.0)))))" 72.8369d0 -3.0d0 -3.0d0 0.0d0 3.0d0 3.0d0 6.0d0)
   '("(lo \"_SO\" '((qz 0.0 1.0 1.0) (qz 3.0 2.0 1.0) (qz 6.0 1.0 1.0)) '(\"_P\" (ln (quote (0.0 0.0 0.0)) (quote (0.0 0.0 6.0)))))" 38.2d0 -2.0d0 -1.0d0 0.0d0 2.0d0 1.0d0 6.0d0))
  (%lofts-along-give
   :bricscad-v25 13d-4
   '("(lo \"_SO\" (quote ((cz 0.0 1.0) (cz 6.0 2.0))) (quote (\"_P\" (ln (quote (0.0 0.0 0.0)) (quote (0.0 0.0 7.0))))))" 43.9819d0 -2.0d0 -2.0d0 0.0d0 2.0d0 2.0d0 6.0d0)
   '("(lo \"_SO\" (quote ((qz 0.0 2.0 1.0) (cz 6.0 1.0))) (quote (\"_P\" (ln (quote (0.0 0.0 0.0)) (quote (0.0 0.0 6.0))))))" 32.6043d0 -2.0d0 -1.0d0 0.0d0 2.0d0 1.0d0 6.0d0)
   '("(lo \"_SO\" (quote ((qz 0.0 2.0 1.0) (cz 3.0 2.0) (qz 6.0 2.0 1.0))) (quote (\"_P\" (ln (quote (0.0 0.0 0.0)) (quote (0.0 0.0 6.0))))))" 65.1874d0 -2.0d0 -2.0d0 0.0d0 2.0d0 2.0d0 6.0d0)
   '("(lo \"_SO\" (quote ((cz 0.0 1.0) (cz 3.0 2.0) (cz 6.0 1.5))) (quote (\"_P\" (ln (quote (0.0 0.0 0.0)) (quote (0.0 0.0 6.0))))))" 57.084d0 -2.0145d0 -2.0145d0 0.0d0 2.0145d0 2.0145d0 6.0d0)))

(test lofts-with-guides
  (%lofts-along-give
   :autocad-2022 13d-4
   '("(lo \"_SO\" '((cz 0.0 1.0) (cz 6.0 1.0)) '(\"_G\" (gd (quote (1.0 0.0 0.0)) (quote (2.0 0.0 0.0)) (quote (1.0 0.0 6.0))) \"\"))" 18.8496d0 -1.0d0 -1.0d0 0.0d0 1.75d0 1.0d0 6.0d0)
   '("(lo \"_SO\" '((cz 0.0 1.0) (cz 6.0 1.0)) '(\"_G\" (gd (quote (1.0 0.0 0.0)) (quote (2.0 0.0 0.0)) (quote (1.0 0.0 6.0))) (gd (quote (-1.0 0.0 0.0)) (quote (-2.0 0.0 0.0)) (quote (-1.0 0.0 6.0))) \"\"))" 28.138d0 -1.75d0 -1.0d0 0.0d0 1.75d0 1.0d0 6.0d0)
   '("(lo \"_SO\" '((qz 0.0 1.0 1.0) (qz 6.0 1.0 1.0)) '(\"_G\" (gd (quote (1.0 1.0 0.0)) (quote (2.0 2.0 0.0)) (quote (1.0 1.0 6.0))) (gd (quote (-1.0 1.0 0.0)) (quote (-2.0 2.0 0.0)) (quote (-1.0 1.0 6.0))) (gd (quote (-1.0 -1.0 0.0)) (quote (-2.0 -2.0 0.0)) (quote (-1.0 -1.0 6.0))) (gd (quote (1.0 -1.0 0.0)) (quote (2.0 -2.0 0.0)) (quote (1.0 -1.0 6.0))) \"\"))" 55.2d0 -1.75d0 -1.75d0 0.0d0 1.75d0 1.75d0 6.0d0)
   '("(lo \"_SU\" '((ln (quote (-1.0 0.0 0.0)) (quote (1.0 0.0 0.0))) (ln (quote (-1.0 0.0 6.0)) (quote (1.0 0.0 6.0)))) '(\"_G\" (gd (quote (-1.0 0.0 0.0)) (quote (-1.0 1.0 0.0)) (quote (-1.0 0.0 6.0))) (gd (quote (1.0 0.0 0.0)) (quote (1.0 1.0 0.0)) (quote (1.0 0.0 6.0))) \"\"))" 12.4827d0 -1.0d0 0.0d0 0.0d0 1.0d0 0.75d0 6.0d0)
   '("(lo \"_SO\" '((cz 0.0 1.0) (cz 3.0 1.75) (cz 6.0 1.0)) '(\"_G\" (gd (quote (1.0 0.0 0.0)) (quote (2.0 0.0 0.0)) (quote (1.0 0.0 6.0))) \"\"))" 37.8406d0 -1.75d0 -1.75d0 0.0d0 1.75d0 1.75d0 6.0d0))
  (%lofts-along-give
   :autocad-2022 13d-4
   '("(lo \"_SO\" '((cz 0.0 1.0) (cz 6.0 2.0)) '(\"_G\" (gz (quote (1.0 0.0 0.0)) (quote (3.0 0.0 0.0)) (quote (2.0 0.0 6.0)) 2.0 4.0) \"\"))" 44.4548d0 -2.0d0 -2.0d0 0.0d0 2.6569d0 2.0d0 6.0d0))
  (%lofts-along-give
   :bricscad-v25 13d-4
   '("(lo \"_SO\" '((cz 0.0 1.0) (cz 6.0 1.0)) '(\"_G\" (gd (quote (1.0 0.0 0.0)) (quote (2.0 0.0 0.0)) (quote (1.0 0.0 6.0))) \"\"))" 18.849d0 -1.0d0 -1.0d0 0.0d0 1.75d0 1.0d0 6.0d0)
   '("(lo \"_SO\" '((qz 0.0 1.0 1.0) (qz 6.0 1.0 1.0)) '(\"_G\" (gd (quote (1.0 1.0 0.0)) (quote (2.0 2.0 0.0)) (quote (1.0 1.0 6.0))) (gd (quote (-1.0 1.0 0.0)) (quote (-2.0 2.0 0.0)) (quote (-1.0 1.0 6.0))) (gd (quote (-1.0 -1.0 0.0)) (quote (-2.0 -2.0 0.0)) (quote (-1.0 -1.0 6.0))) (gd (quote (1.0 -1.0 0.0)) (quote (2.0 -2.0 0.0)) (quote (1.0 -1.0 6.0))) \"\"))" 55.1987d0 -1.75d0 -1.75d0 0.0d0 1.75d0 1.75d0 6.0d0)
   '("(lo \"_SU\" '((ln (quote (-1.0 0.0 0.0)) (quote (1.0 0.0 0.0))) (ln (quote (-1.0 0.0 6.0)) (quote (1.0 0.0 6.0)))) '(\"_G\" (gd (quote (-1.0 0.0 0.0)) (quote (-1.0 1.0 0.0)) (quote (-1.0 0.0 6.0))) (gd (quote (1.0 0.0 0.0)) (quote (1.0 1.0 0.0)) (quote (1.0 0.0 6.0))) \"\"))" 12.4827d0 -1.0d0 0.0d0 0.0d0 1.0d0 0.75d0 6.0d0)))

(test lofts-from-and-to-a-point
  (%lofts-along-give
   :autocad-2022 13d-4
   '("(lo \"_SO\" '(\"_PO\" (quote (0.0 0.0 0.0)) (cz 6.0 2.0)) '(\"\"))" 30.7891d0 -2.0d0 -2.0d0 0.0d0 2.0d0 2.0d0 6.0d0)
   '("(lo \"_SO\" '((qz 0.0 2.0 1.0) \"_PO\" (quote (0.0 0.0 6.0))) '(\"\"))" 24.0d0 -2.0d0 -1.0d0 0.0d0 2.0d0 1.0d0 6.0d0)
   '("(lo \"_SU\" '((qz 0.0 2.0 1.0) \"_PO\" (quote (0.0 0.0 6.0))) '(\"\"))" 48.9126d0 -2.0d0 -1.0d0 0.0d0 2.0d0 1.0d0 6.0d0)
   '("(lo \"_SO\" '((qz 0.0 2.0 1.0) (qz 3.0 2.0 1.0) \"_PO\" (quote (0.0 0.0 6.0))) '(\"\"))" 37.8987d0 -2.1957d0 -1.0978d0 0.0d0 2.1957d0 1.0978d0 6.0d0))
  (%lofts-along-give
   :autocad-2022 13d-4
   '("(lo \"_SO\" '((cz 0.0 2.0) \"_PO\" (quote (3.0 0.0 6.0))) '(\"\"))" 30.7891d0 -2.0d0 -2.0d0 0.0d0 3.125d0 2.0d0 6.0d0)
   '("(lo \"_SO\" '((pl (quote ((0.0 0.0) (3.0 0.0) (0.0 2.0)))) \"_PO\" (quote (0.0 0.0 6.0))) '(\"\"))" 6.0d0 0.0d0 0.0d0 0.0d0 3.0d0 2.0d0 6.0d0)
   '("(lo \"_SO\" '((pl (quote ((1.0 1.0) (4.0 1.0) (4.0 3.0) (1.0 3.0)))) \"_PO\" (quote (0.0 0.0 6.0))) '(\"\"))" 18.0d0 0.0d0 0.0d0 0.0d0 4.0d0 3.0d0 6.0d0)
   '("(lo \"_SO\" '((qz 0.0 2.0 1.0) (qz 2.0 1.0 1.0) \"_PO\" (quote (0.0 0.0 6.0))) '(\"\"))" 18.0407d0 -2.0d0 -1.0443d0 0.0d0 2.0d0 1.0443d0 6.0d0)))

(test bodies-that-go-to-a-point-in-other-commands
  ;; the parts at the point are as the integrals say
  (loop for (sections . parts) in '(("(qz 0.0 2.0 1.0)" 9.9211d0 14.0789d0) ("(pl '((1.0 1.0) (4.0 1.0) (4.0 3.0) (1.0 3.0)))" 0.0008d0 17.9992d0))
        do (let* ((*read-default-float-format* 'double-float)
                  (got (read-from-string
                        (%dialect-print :autocad-2022
                                        (format nil "~A (lo \"_SO\" '(~A \"_PO\" (quote (0.0 0.0 6.0))) '(\"\")) (setq e (entlast)) (command \"_.SLICE\" e \"\" \"_ZX\" '(0.0 0.13 0.0) \"_B\")
 (mapcar '(lambda (x) (rtos (vla-get-volume (vlax-ename->vla-object x)) 2 6)) (list e (entlast)))" *loft-along-prelude* sections)))))
             (is (every (lambda (one other) (< (abs (- one other)) 2d-4)) (sort (mapcar #'read-from-string got) #'<) parts) "~A: ~A" sections got))))

(test what-a-surface-along-curves-is-made-of
  ;; its curves move with it; a group 92 begins the path, 91 each guide, and a point is of type 27
  (flet ((gives (call)
           (%dialect-print :autocad-2022 (format nil "~A (lo \"_SU\" ~A) (setq e (entlast))
 (list (vlax-get (vlax-ename->vla-object e) 'NumCrossSections) (vlax-get (vlax-ename->vla-object e) 'NumGuidePaths)
       (progn (command \"_.ROTATE\" e \"\" '(0.0 0.0 0.0) 90.0) (command \"_.MOVE\" e \"\" '(0.0 0.0 0.0) '(3.0 2.0 1.0)) (vla-getboundingbox (vlax-ename->vla-object e) 'p 'q)
         (mapcar '(lambda (x) (rtos x 2 2)) (append (vlax-safearray->list p) (vlax-safearray->list q))))
       (mapcar 'cdr (vl-remove-if-not '(lambda (p) (member (car p) '(91 92))) (entget e))))" *loft-along-prelude* call))))
    (is (equal "(2 2 (\"2.25\" \"1.00\" \"1.00\" \"3.00\" \"3.00\" \"7.00\") (36 36))"
               (gives "'((ln '(-1.0 0.0 0.0) '(1.0 0.0 0.0)) (ln '(-1.0 0.0 6.0) '(1.0 0.0 6.0))) '(\"_G\" (gd '(-1.0 0.0 0.0) '(-1.0 1.0 0.0) '(-1.0 0.0 6.0)) (gd '(1.0 0.0 0.0) '(1.0 1.0 0.0) '(1.0 0.0 6.0)) \"\")")))
    (is (equal "(2 0 (\"1.00\" \"2.00\" \"1.00\" \"5.00\" \"7.00\" \"6.00\") (17))"
               (gives "'((ln '(0.0 -1.0 0.0) '(0.0 1.0 0.0)) (ln '(5.0 -2.0 5.0) '(5.0 2.0 5.0))) '(\"_P\" (quarter))")))))
