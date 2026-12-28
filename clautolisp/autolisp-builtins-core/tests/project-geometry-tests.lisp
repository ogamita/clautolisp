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

;;; --- splines, and sides that are bent -----------------------------------------------------------------------------------

(defparameter *bent-projection-prelude*
  "(vl-load-com) (setvar \"DELOBJ\" 1) (setvar \"DIMZIN\" 0)
   (defun kind (e) (cdr (assoc 0 (entget e))))
   (defun all (/ e l) (setq e (entnext)) (while e (setq l (cons e l) e (entnext e))) (reverse l))
   (defun run (l) (apply 'command l) (repeat 6 (if (/= 0 (logand 3 (getvar \"CMDACTIVE\"))) (command))) (entlast))
   (defun spz (l z / n k i) (setq n (length l) k '(0.0 0.0 0.0 0.0) i 1) (repeat (- n 4) (setq k (cons (float i) k) i (1+ i))) (repeat 4 (setq k (cons (float i) k)))
     (entmake (append (list '(0 . \"SPLINE\") '(100 . \"AcDbEntity\") '(100 . \"AcDbSpline\") '(210 0.0 0.0 1.0) (cons 70 8) '(71 . 3) (cons 72 (+ n 4)) (cons 73 n) '(74 . 0))
       (mapcar '(lambda (x) (cons 40 x)) (reverse k)) (mapcar '(lambda (x) (list 10 (car x) (cadr x) z)) l))) (entlast))
   (defun wave (z) (spz '((-1.0 0.5) (1.0 3.0) (2.0 1.0) (3.0 0.0) (5.0 2.0)) z))
   (defun small (z) (spz '((1.0 1.0) (1.5 2.5) (2.5 0.5) (3.0 2.0)) z))
   (defun drop (z) (spz '((2.0 0.5) (3.5 0.5) (3.0 2.5) (1.0 2.5) (0.5 0.5) (2.0 0.5)) z))
   (defun ln (a b) (entmakex (list '(0 . \"LINE\") (cons 10 a) (cons 11 b))))
   (defun cz (x y z r) (entmakex (list '(0 . \"CIRCLE\") (list 10 x y z) (cons 40 r))))
   (defun rg (l) (command \"_.REGION\") (foreach x l (command x)) (command \"\") (entlast))
   (setq o '(0.0 0.0 0.0))
   (defun bx () (run (list \"_.BOX\" '(0.0 0.0 0.0) '(4.0 3.0 2.0))))
   (defun wd () (run (list \"_.WEDGE\" '(0.0 0.0 0.0) '(4.0 3.0 2.0))))
   (defun cy () (run (list \"_.CYLINDER\" '(2.0 1.5 0.0) 2.0 3.0)))
   (defun lying () (run (list \"_.CYLINDER\" '(-1.0 1.5 0.0) 1.2 \"_A\" '(6.0 1.5 0.0))))
   (defun sh () (run (list \"_.SPHERE\" '(2.0 1.5 0.0) 2.0)))
   (defun co () (run (list \"_.CONE\" '(2.0 1.5 0.0) 2.0 3.0)))
   (defun dome () (rg (list (spz '((0.0 0.0) (2.0 5.0) (6.0 6.0) (9.0 4.0) (10.0 0.0)) 0.0) (ln o '(10.0 0.0 0.0)))))
   (defun roof (/ e) (setq e (run (list \"_.EXTRUDE\" \"_MO\" \"_SO\" (dome) \"\" 5.0))) (command \"_.ROTATE3D\" e \"\" \"_X\" o 90.0) (command \"_.MOVE\" e \"\" o '(0.0 5.0 0.0)) e)
   (defun ball () (run (list \"_.REVOLVE\" \"_MO\" \"_SO\" (dome) \"\" o '(10.0 0.0 0.0) 360.0)))
   (defun lofted () (run (list \"_.LOFT\" \"_MO\" \"_SO\" (cz 2.0 1.5 0.0 3.0) (cz 2.0 1.5 2.0 2.0) (cz 2.0 1.5 5.0 1.0) \"\" \"\")))
   (defun twisted () (run (list \"_.LOFT\" \"_MO\" \"_SU\" (ln o '(4.0 0.0 0.0)) (ln '(0.0 4.0 0.0) '(4.0 3.0 3.0)) \"\" \"\")))
   (defun drawn (b l way / known)
     (setq known (append (all) (list b l))) (run (append (list \"_.PROJECTGEOMETRY\" l \"\" b) way))
     (mapcar '(lambda (e) (list (kind e) (rtos (vlax-curve-getdistatparam e (vlax-curve-getendparam e)) 2 4))) (vl-remove-if '(lambda (e) (member e known)) (all)))) ")

(defun %bent-projections-give (&rest cases) (%projections-of '(:autocad-2022 :bricscad-v25) 1d-3 cases))

(defun %projections-of (dialects tolerance cases)
  "Each case: a form that makes the solid, one that makes the curve, the answers for the direction, and the ((KIND LENGTH) ...) that come of it,
in any order."
  (dolist (dialect dialects)
    (loop for (solid curve way expected) in cases
          do (let* ((*read-eval* nil) (*read-default-float-format* 'double-float)
                    (text (%dialect-print dialect (format nil "~A (setq b ~A) (drawn b ~A ~A)" *bent-projection-prelude* solid curve way)))
                    (got (let ((read (ignore-errors (read-from-string text)))) (if (listp read) (copy-list read) '()))))
               (is (and (= (length got) (length expected))
                        (loop for (kind length) in expected
                              for found = (find-if (lambda (one) (and (string= kind (first one)) (< (abs (- length (read-from-string (second one)))) tolerance)))
                                                   got)
                              always (and found (progn (setf got (remove found got :count 1 :test #'eq)) t))))
                   "~A: ~A onto ~A~%gives ~A" dialect curve solid text)))))

(test splines-drawn-on-solids
  "Kinds and lengths as AutoCAD 2022 and BricsCAD V25 draw them (probe-project-splines)."
  (%bent-projections-give
   '("(bx)" "(small 5.0)" "'(\"_U\")" (("SPLINE" 2.6508d0) ("SPLINE" 2.6508d0)))
   '("(bx)" "(wave 5.0)" "'(\"_U\")" (("SPLINE" 4.9208d0) ("SPLINE" 4.9208d0) ("SPLINE" 2d0) ("SPLINE" 2d0)))
   '("(bx)" "(drop 5.0)" "'(\"_U\")" (("SPLINE" 6.601d0) ("SPLINE" 6.601d0)))
   '("(wd)" "(wave 5.0)" "'(\"_U\")" (("SPLINE" 5.3219d0) ("SPLINE" 4.9208d0) ("SPLINE" 2d0)))
   '("(cy)" "(wave 5.0)" "'(\"_U\")" (("SPLINE" 3d0) ("SPLINE" 4.8603d0) ("SPLINE" 3d0) ("SPLINE" 4.8603d0)))
   '("(lying)" "(small 5.0)" "'(\"_U\")" (("SPLINE" 2.68d0) ("SPLINE" 2.68d0)))
   '("(co)" "(small 5.0)" "'(\"_U\")" (("SPLINE" 2.1439d0) ("SPLINE" 2.1439d0) ("SPLINE" 2.6508d0)))
   '("(roof)" "(small 9.0)" "'(\"_U\")" (("SPLINE" 3.7012d0) ("SPLINE" 2.6508d0)))
   '("(twisted)" "(small 9.0)" "'(\"_U\")" (("SPLINE" 2.9461d0)))))

(test curves-drawn-on-bent-sides
  (%bent-projections-give
   '("(co)" "(cz 2.5 1.5 5.0 1.0)" "'(\"_U\")" (("SPLINE" 7.0898d0) ("CIRCLE" 6.2832d0)))
   '("(sh)" "(cz 2.5 1.5 5.0 1.0)" "'(\"_U\")" (("SPLINE" 6.4276d0) ("SPLINE" 6.4276d0)))
   '("(lying)" "(cz 2.5 1.5 5.0 0.7)" "'(\"_U\")" (("SPLINE" 4.5093d0) ("SPLINE" 4.5093d0)))
   '("(roof)" "(ln '(1.0 1.0 9.0) '(8.0 4.0 9.0))" "'(\"_U\")" (("SPLINE" 9.162d0) ("LINE" 7.6158d0)))
   '("(roof)" "(cz 4.0 2.5 9.0 1.5)" "'(\"_U\")" (("SPLINE" 9.8636d0) ("CIRCLE" 9.4248d0)))
   '("(ball)" "(ln '(1.0 1.0 9.0) '(8.0 2.0 9.0))" "'(\"_U\")" (("SPLINE" 8.8586d0) ("SPLINE" 8.8586d0)))
   '("(lofted)" "(ln '(0.0 1.0 9.0) '(4.5 2.0 9.0))" "'(\"_U\")" (("LINE" 1.9971d0) ("SPLINE" 4.4594d0) ("SPLINE" 3.3209d0) ("LINE" 4.6098d0)))
   '("(lofted)" "(cz 3.5 1.5 9.0 0.8)" "'(\"_U\")" (("ARC" 1.0625d0) ("SPLINE" 4.3518d0) ("SPLINE" 4.3518d0) ("CIRCLE" 5.0265d0)))
   '("(twisted)" "(ln '(1.0 1.0 9.0) '(3.0 2.0 9.0))" "'(\"_U\")" (("SPLINE" 2.5488d0)))
   '("(twisted)" "(cz 2.0 1.5 9.0 0.8)" "'(\"_U\")" (("SPLINE" 5.4488d0)))))

(test imprints-of-curves-and-bent-sides
  "The areas and the perimeters of the sides of a box, as AutoCAD 2022 and BricsCAD V25 explode it (probe-project-splines)."
  (loop for (object expected)
          in '(("(wave 2.0)" ((5.3071d0 11.6092d0) (6.6929d0 12.2324d0) (12d0 14d0) (8d0 12d0) (6d0 10d0) (8d0 12d0) (6d0 10d0)))
               ("(progn (command \"_.EXTRUDE\" \"_MO\" \"_SO\" (rg (list (drop -1.0))) \"\" 9.0) (entlast))"
                ((3.3689d0 6.6011d0) (3.3689d0 6.6011d0) (8.6311d0 20.6011d0) (8.6311d0 20.6011d0) (8d0 12d0) (6d0 10d0) (8d0 12d0) (6d0 10d0)))
               ("(twisted)" ((3.1034d0 8.4445d0) (0.6032d0 3.5769d0) (4d0 8.8284d0) (11.3968d0 13.3951d0) (12d0 14d0) (8d0 12d0) (6d0 10d0)
                             (4.8966d0 10.6263d0) (2d0 6.8284d0))))
        do (let* ((*read-eval* nil) (*read-default-float-format* 'double-float)
                  (text (%dialect-print :autocad-2022
                                        (format nil "~A (setq b (bx) c ~A) (command \"_.IMPRINT\" b c \"_Y\" \"\") (command \"_.EXPLODE\" b)
 (mapcar '(lambda (e) (setq e (vlax-ename->vla-object e)) (list (rtos (vla-get-area e) 2 4) (rtos (vla-get-perimeter e) 2 4)))
         (vl-remove-if-not '(lambda (e) (= \"REGION\" (kind e))) (all)))" *bent-projection-prelude* object)))
                  (got (let ((read (ignore-errors (read-from-string text)))) (if (listp read) (copy-list read) '()))))
             (is (and (= (length got) (length expected))
                      (loop for one in expected
                            for found = (find-if (lambda (other) (every (lambda (a b) (< (abs (- a (read-from-string b))) 2d-3)) one other)) got)
                            always (and found (progn (setf got (remove found got :count 1 :test #'eq)) t))))
                 "~A~%gives ~A" object text))))

(test drawn-curves-are-cut-at-seams-and-poles
  "Kinds and lengths of probe-project-splines-2, and a helix of the first one."
  (flet ((check (dialects &rest cases) (%projections-of dialects 1d-3 cases)))
    (check '(:autocad-2022 :bricscad-v25)
           '("(lofted)" "(ln '(3.2 0.5 9.0) '(3.6 2.6 9.0))" "'(\"_U\")" (("LINE" 2.1378d0) ("SPLINE" 1.2623d0) ("SPLINE" 1.8757d0)))
           '("(co)" "(ln '(1.0 1.0 5.0) '(3.0 2.0 5.0))" "'(\"_U\")" (("LINE" 2.0156d0) ("LINE" 2.0156d0) ("LINE" 2.2361d0)))
           '("(co)" "(cz 2.5 1.5 5.0 0.5)" "'(\"_U\")" (("SPLINE" 4.4934d0) ("CIRCLE" 3.1416d0))))
    (check '(:autocad-2022)
           '("(sh)" "(ln '(1.0 1.0 5.0) '(3.0 2.0 5.0))" "'(\"_U\")" (("ARC" 1.1864d0) ("ARC" 1.1864d0) ("ARC" 1.1864d0) ("ARC" 1.1864d0)))
           '("(progn (setq e (run (list \"_.EXTRUDE\" \"_MO\" \"_SO\" (rg (list (drop 0.0))) \"\" 5.0))) (command \"_.ROTATE3D\" e \"\" \"_X\" o 90.0) (command \"_.MOVE\" e \"\" o '(0.0 5.0 0.0)) e)"
             "(cz 2.2 3.0 9.0 0.6)" "'(\"_U\")" (("SPLINE" 1.4785d0) ("SPLINE" 2.3188d0) ("SPLINE" 3.9363d0))))
    (check '(:bricscad-v25)
           '("(sh)" "(ln '(1.0 1.0 5.0) '(3.0 2.0 5.0))" "'(\"_U\")" (("ARC" 2.3728d0) ("ARC" 2.3728d0))))
    ;; the spline of a helix is a little off
    (%projections-of '(:autocad-2022) 1d-2
                     '(("(bx)" "(run (list \"_.HELIX\" '(2.0 1.5 5.0) 1.0 0.5 3.0))" "'(\"_U\")" (("SPLINE" 14.1464d0) ("SPLINE" 14.1464d0)))))))

(test curves-that-go-when-a-surface-is-made
  "probe-delobj and probe-delobj-2: the kinds that are left after EXTRUDE, SWEEP and LOFT to a surface."
  (flet ((left (dialect associative delobj)
           (%dialect-print dialect (format nil "~A (defun kinds (l) (foreach e (all) (entdel e)) (run (mapcar 'eval l)) (mapcar 'kind (all)))
 ~:[(setvar \"SURFACEASSOCIATIVITY\" ~D)~;~*~] (setvar \"DELOBJ\" ~D)
 (list (kinds '(\"_.EXTRUDE\" \"_MO\" \"_SU\" (cz 0.0 0.0 0.0 1.0) \"\" 3.0))
       (kinds '(\"_.SWEEP\" \"_MO\" \"_SU\" (cz 0.0 0.0 0.0 1.0) \"\" (ln '(0.0 0.0 0.0) '(0.0 0.0 9.0))))
       (kinds '(\"_.LOFT\" \"_MO\" \"_SU\" (cz 0.0 0.0 0.0 1.0) (cz 0.0 0.0 5.0 2.0) \"\" \"\")))"
                                           *bent-projection-prelude* (null associative) associative delobj))))
    (let ((stay "((\"CIRCLE\" \"EXTRUDEDSURFACE\") (\"CIRCLE\" \"LINE\" \"SWEPTSURFACE\") (\"CIRCLE\" \"CIRCLE\" \"LOFTEDSURFACE\"))")
          (go-1 "((\"EXTRUDEDSURFACE\") (\"LINE\" \"SWEPTSURFACE\") (\"LOFTEDSURFACE\"))")
          (go-2 "((\"EXTRUDEDSURFACE\") (\"SWEPTSURFACE\") (\"LOFTEDSURFACE\"))"))
      (is (string= stay (left :autocad-2022 1 3)))
      (is (string= stay (left :autocad-2022 0 0)))
      (is (string= go-1 (left :autocad-2022 0 1)))
      (is (string= go-2 (left :autocad-2022 0 3)))
      (is (string= stay (left :bricscad-v25 nil 0)))
      (is (string= go-1 (left :bricscad-v25 nil 1)))
      (is (string= go-2 (left :bricscad-v25 nil 2))))))
