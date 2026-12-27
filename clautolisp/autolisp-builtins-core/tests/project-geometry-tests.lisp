;;;; project-geometry-tests.lisp -- PROJECTGEOMETRY and CONVTOMESH (probe-project-geometry.lsp, 2026-12-27).

(in-package #:clautolisp.autolisp-builtins-core.tests)

(in-suite autolisp-builtins-core-suite)

(defparameter +project+
  "(defun ln (a b) (entmakex (list '(0 . \"LINE\") (cons 10 a) (cons 11 b))))
(defun cz (x y z r) (entmakex (list '(0 . \"CIRCLE\") (list 10 x y z) (cons 40 r))))
(defun pz (pts closed z) (entmakex (append (list '(0 . \"LWPOLYLINE\") '(100 . \"AcDbEntity\") '(100 . \"AcDbPolyline\") (cons 90 (length pts)) (cons 70 closed) (cons 38 z)) (mapcar '(lambda (p) (cons 10 p)) pts))))
(defun kinds (e / r) (while (setq e (entnext e)) (setq r (cons (cdr (assoc 0 (entget e))) r))) (mapcar '(lambda (k / n) (setq n 0) (foreach x r (if (= x k) (setq n (1+ n)))) n) '(\"LINE\" \"ARC\" \"CIRCLE\" \"ELLIPSE\" \"POINT\")))
;; the length of all that comes after E
(defun sum (e / s o) (setq s 0.0) (while (setq e (entnext e)) (if (/= \"POINT\" (cdr (assoc 0 (entget e)))) (setq s (+ s (vlax-curve-getdistatparam e (vlax-curve-getendparam e)))))) (ro s))
(defun pg (b l w) (command \"_.PROJECTGEOMETRY\" l \"\" b) (foreach x w (command x)) (list (kinds l) (sum l)))
(defun solid (x) (foreach k x (command k)) (entlast))
"
  "PG: how many lines, arcs, circles, ellipses and points there are after the curve, the last one made, and how long they are.")

(defun %project-gives (cases dialects)
  (%direct-gives (loop for (source value) in cases collect (list (concatenate 'string +project+ source) value)) dialects))

(test projectgeometry-on-solids
  (%project-gives
   '(("(pg (bx) (ln '(1.0 1.0 5.0) '(3.0 1.0 5.0)) '(\"_U\"))" "((2 0 0 0 0) 4.0)")
     ("(pg (bx) (ln '(-1.0 1.5 5.0) '(6.0 1.5 5.0)) '(\"\"))" "((4 0 0 0 0) 12.0)")
     ("(pg (bx) (ln '(1.0 0.0 5.0) '(3.0 0.0 5.0)) '(\"_U\"))" "((4 0 0 0 0) 8.0)")
     ("(pg (bx) (ln '(1.0 5.0 5.0) '(3.0 5.0 5.0)) '(\"_U\"))" "((0 0 0 0 0) 0.0)")
     ("(pg (bx) (ln '(1.0 1.0 4.0) '(1.0 1.0 6.0)) '(\"_U\"))" "((0 0 0 0 0) 0.0)")
     ("(pg (bx) (ln '(1.0 1.0 5.0) '(2.0 1.0 5.0)) '(\"_P\" (0.0 0.0 0.0) (1.0 0.0 -2.0)))" "((3 0 0 0 0) 2.5)")
     ("(pg (bx) (cz 2.0 1.5 5.0 1.0) '(\"_U\"))" "((0 0 2 0 0) 12.57)")
     ("(pg (bx) (cz 4.0 1.5 5.0 1.0) '(\"_U\"))" "((2 2 0 0 0) 10.28)")
     ("(pg (bx) (cz 4.0 3.0 5.0 1.0) '(\"_U\"))" "((2 2 0 0 0) 7.14)")
     ("(pg (bx) (cz 6.0 1.5 1.0 0.5) '(\"_P\" (0.0 0.0 0.0) (1.0 0.0 0.0)))" "((0 0 0 0 0) 0.0)")
     ("(pg (bx) (pz '((1.0 1.0) (3.0 1.0) (3.0 2.0) (1.0 2.0)) 1 5.0) '(\"_U\"))" "((8 0 0 0 0) 12.0)")
     ("(pg (bx) (pz '((1.0 1.0) (6.0 1.0) (6.0 2.0) (1.0 2.0)) 1 5.0) '(\"_U\"))" "((8 0 0 0 0) 18.0)")
     ("(pg (bx) (entmakex '((0 . \"POINT\") (10 1.0 1.0 5.0))) '(\"_U\"))" "((0 0 0 0 2) 0.0)")
     ("(pg (bx) (entmakex '((0 . \"POINT\") (10 4.0 1.0 5.0))) '(\"_U\"))" "((1 0 0 0 0) 2.0)")
     ("(pg (wd) (cz 2.0 1.5 5.0 1.0) '(\"_U\"))" "((0 0 1 1 0) 12.94)")
     ("(pg (rg) (ln '(-1.0 1.5 5.0) '(6.0 1.5 5.0)) '(\"_U\"))" "((1 0 0 0 0) 4.0)")
     ;; round sides
     ("(pg (solid '(\"_.CYLINDER\" (0.0 0.0 0.0) 2.0 3.0)) (ln '(-5.0 0.0 5.0) '(5.0 0.0 5.0)) '(\"_U\"))" "((4 0 0 0 0) 14.0)")
     ("(pg (solid '(\"_.CYLINDER\" (0.0 0.0 0.0) 2.0 3.0)) (ln '(5.0 -1.0 1.0) '(5.0 1.0 1.0)) '(\"_P\" (0.0 0.0 0.0) (1.0 0.0 0.0)))" "((0 2 0 0 0) 4.19)")
     ("(pg (solid '(\"_.CYLINDER\" (0.0 0.0 0.0) 2.0 3.0)) (ln '(5.0 -1.0 1.0) '(5.0 1.0 2.0)) '(\"_P\" (0.0 0.0 0.0) (1.0 0.0 0.0)))" "((0 0 0 2 0) 4.64)")
     ("(pg (solid '(\"_.SPHERE\" (0.0 0.0 0.0) 2.0)) (cz 0.0 0.0 5.0 1.0) '(\"_U\"))" "((0 0 2 0 0) 12.57)")
     ("(pg (solid '(\"_.SPHERE\" (0.0 0.0 0.0) 2.0)) (ln '(-5.0 1.0 5.0) '(5.0 1.0 5.0)) '(\"_U\"))" "((0 0 1 0 0) 10.88)")
     ("(pg (solid '(\"_.CONE\" (0.0 0.0 0.0) 2.0 3.0)) (ln '(-5.0 0.0 5.0) '(5.0 0.0 5.0)) '(\"_U\"))" "((3 0 0 0 0) 11.21)")
     ("(pg (solid '(\"_.CONE\" (0.0 0.0 0.0) 2.0 3.0)) (cz 0.0 0.0 5.0 1.0) '(\"_U\"))" "((0 0 2 0 0) 12.57)")
     ;; the target is asked for again
     ("(setq b (bx)) (pg (cz 9.0 9.0 0.0 1.0) (ln '(1.0 1.0 5.0) '(3.0 1.0 5.0)) (list b \"_U\"))" "((2 0 0 0 0) 4.0)")
     ;; far away
     ("(pg (solid '(\"_.BOX\" (0.0 0.0 0.0) (40.0 30.0 20.0))) (cz 40.0 15.0 500.0 1.0) '(\"_U\"))" "((2 2 0 0 0) 46.28)"))
   '(:autocad-2022 :bricscad-v25 :bricscad-v27))
  ;; one that is on the solid already
  (%project-gives '(("(pg (bx) (ln '(-1.0 1.0 2.0) '(3.0 1.0 2.0)) '(\"_U\"))" "((3 0 0 0 0) 8.0)")) '(:autocad-2022))
  (%project-gives '(("(pg (bx) (ln '(-1.0 1.0 2.0) '(3.0 1.0 2.0)) '(\"_U\"))" "((1 0 0 0 0) 3.0)")) '(:bricscad-v25 :bricscad-v27)))

(test convtomesh-keeps-the-sides
  (flet ((counts (solid) (format nil "(setq b ~A) (command \"_.CONVTOMESH\" b \"\") (setq d (entget (entlast))) (list (if (entget b) 1 0) (length (vl-remove-if-not '(lambda (p) (= 10 (car p))) d)) (cdr (assoc 93 d)) (cdr (assoc 94 d)))" solid)))
    (%project-gives (list (list (counts "(bx)") "(0 8 30 12)") (list (counts "(wd)") "(0 6 23 9)") (list (counts "(rg)") "(0 4 5 4)"))
                    '(:bricscad-v25 :bricscad-v27))))
