;;;; surface-commands-tests.lisp -- PLANESURF, CONVTOSURFACE, CONVTOSOLID and THICKEN (probe-surfaces-and-solids to -4, 2026-12-27).

(in-package #:clautolisp.autolisp-builtins-core.tests)

(in-suite autolisp-builtins-core-suite)

(defparameter +surface-commands+
  "(vl-load-com) (setvar \"OSMODE\" 0) (setvar \"CMDECHO\" 0) (setvar \"DELOBJ\" 1)
(defun rd (x) (cond ((= 'real (type x)) (/ (fix (+ (* 100.0 x) (if (< x 0) -0.5 0.5))) 100.0)) ((and (listp x) (vl-list-length x)) (mapcar 'rd x)) ((listp x) (cons (rd (car x)) (rd (cdr x)))) (T x)))
(defun run (l) (foreach x l (command x)) (repeat 5 (if (/= 0 (logand 3 (getvar \"CMDACTIVE\"))) (command))))
(defun prop (o n / v) (if (vlax-property-available-p o n) (progn (setq v (vlax-get-property o n)) (list n (rd (if (= 'variant (type v)) (vlax-safearray->list (vlax-variant-value v)) v))))))
(defun told (/ e o a b l) (setq e (entnext)) (while e (setq o (vlax-ename->vla-object e)) (vl-catch-all-apply 'vla-getboundingbox (list o 'a 'b))
  (setq l (cons (append (list (cdr (assoc 0 (entget e))) (cdr (assoc 8 (entget e)))) (if (= \"3DSOLID\" (cdr (assoc 0 (entget e)))) (cdr (prop o \"Volume\"))) (if a (rd (append (vlax-safearray->list a) (vlax-safearray->list b))))) l) e (entnext e))) (reverse l))
(defun groups (codes / l) (foreach p (entget (entlast)) (if (member (car p) codes) (setq l (cons (rd p) l)))) (reverse l))
(defun lay (n) (run (list \"_.-LAYER\" \"_M\" n \"\")))
(defun pl (c l) (entmakex (append (list '(0 . \"LWPOLYLINE\") '(100 . \"AcDbEntity\") '(100 . \"AcDbPolyline\") (cons 90 (length l)) (cons 70 c)) (mapcar '(lambda (p) (cons 10 p)) l))))
(defun put (l / d) (setq d (entget (entlast))) (foreach p l (setq d (if (assoc (car p) d) (subst p (assoc (car p) d) d) (append d (list p))))) (entmod d))
(defun sq (z) (pl 1 '((0.0 0.0) (10.0 0.0) (10.0 10.0) (0.0 10.0))) (put (list (cons 39 z))) (entlast))
(defun corner () (pl 0 '((0.0 0.0) (10.0 0.0) (10.0 10.0))) (put '((39 . 4.0))) (entlast))
(defun arcs () (run (list \"_.PLINE\" '(0.0 0.0) '(10.0 0.0) \"_A\" '(10.0 6.0) \"_L\" '(0.0 6.0) \"_C\")) (entlast))
(defun line () (entmakex '((0 . \"LINE\") (10 0.0 0.0 0.0) (11 10.0 0.0 0.0) (39 . 4.0))))
(defun face (h) (entmakex (list '(0 . \"3DFACE\") '(10 0.0 0.0 0.0) '(11 10.0 0.0 0.0) (list 12 10.0 10.0 h) '(13 0.0 10.0 0.0))))
(defun box () (run (list \"_.BOX\" '(0.0 0.0 0.0) '(20.0 10.0 5.0))) (entlast))
(defun cyl () (run (list \"_.CYLINDER\" '(0.0 0.0 0.0) \"3.0\" \"5.0\")) (entlast))
(defun surf (e) (run (list \"_.CONVTOSURFACE\" e \"\")) (entlast))
(defun solid (e) (run (list \"_.CONVTOSOLID\" e \"\")) (entlast))
(defun thick (e by) (run (list \"_.THICKEN\" e \"\" by)) (entlast))
"
  "TOLD gives the type, the layer, the volume of a solid and the box of each entity; the others draw one, or run a command.")

(defun %surface-commands-give (cases)
  "Each case: a source, the value on AutoCAD, and that on BricsCAD where it is another one; :OTHER: that product is not followed or lacks it."
  (loop for (source autocad bricscad) in cases
        do (loop for (dialect value) in `((:autocad-2022 ,autocad) (:bricscad-v27 ,(or bricscad autocad)))
                 for result = (unless (eq :other value) (%dialect-print dialect (concatenate 'string +surface-commands+ "(progn " source ")")))
                 unless (eq :other value) do (is (equal value result) "~A under ~A: ~A, not ~A" source dialect result value))))

(test objects-become-surfaces
  ;; a curve with a thickness stands, a flat closed one is a plane, a solid gives its faces
  (%surface-commands-give
   '(("(surf (line)) (told)"
      "((\"EXTRUDEDSURFACE\" \"0\" 0.0 0.0 0.0 10.0 0.0 4.0))")
     ("(surf (entmakex '((0 . \"ARC\") (10 5.0 5.0 0.0) (40 . 3.0) (50 . 0.0) (51 . 3.0) (39 . 4.0)))) (told)"
      "((\"EXTRUDEDSURFACE\" \"0\" 2.03 5.0 0.0 8.0 8.0 4.0))")
     ("(surf (entmakex '((0 . \"CIRCLE\") (10 5.0 5.0 0.0) (40 . 3.0) (39 . 4.0)))) (told)"
      "((\"EXTRUDEDSURFACE\" \"0\" 2.0 2.0 0.0 8.0 8.0 4.0))")
     ("(surf (corner)) (told)"
      "((\"EXTRUDEDSURFACE\" \"0\" 0.0 0.0 0.0 10.0 10.0 4.0))")
     ("(surf (sq 4.0)) (told)"
      "((\"EXTRUDEDSURFACE\" \"0\" 0.0 0.0 0.0 10.0 10.0 4.0))")
     ("(surf (sq 0.0)) (told)"
      "((\"PLANESURFACE\" \"0\" 0.0 0.0 0.0 10.0 10.0 0.0))")
     ("(surf (progn (arcs) (put (quote ((39 . 4.0)))) (entlast))) (told)"
      "((\"EXTRUDEDSURFACE\" \"0\" 0.0 0.0 0.0 13.0 6.0 4.0))")
     ("(surf (progn (corner) (put (quote ((43 . 1.0)))) (entlast))) (told)"
      "((\"EXTRUDEDSURFACE\" \"0\" 0.0 -0.5 0.0 10.5 10.0 4.0))")
     ("(surf (face 0.0)) (told)"
      "((\"PLANESURFACE\" \"0\" 0.0 0.0 0.0 10.0 10.0 0.0))")
     ("(surf (box)) (told)"
      "((\"SURFACE\" \"0\" 0.0 0.0 0.0 20.0 10.0 5.0))")
     ("(surf (cyl)) (told)"
      "((\"SURFACE\" \"0\" -3.0 -3.0 0.0 3.0 3.0 5.0))")
     ("(surf (entmakex '((0 . \"SOLID\") (10 0.0 0.0 0.0) (11 10.0 0.0 0.0) (12 0.0 10.0 0.0) (13 10.0 10.0 0.0) (39 . 4.0)))) (told)"
      "((\"EXTRUDEDSURFACE\" \"0\" 0.0 0.0 0.0 10.0 10.0 4.0))"
      "((\"PLANESURFACE\" \"0\" 0.0 0.0 0.0 10.0 10.0 0.0))")
     ("(surf (entmakex '((0 . \"LINE\") (10 0.0 0.0 0.0) (11 10.0 0.0 0.0)))) (told)"
      "((\"LINE\" \"0\" 0.0 0.0 0.0 10.0 0.0 0.0))")
     ("(sq 0.0) (run (list \"_.REGION\" (entlast) \"\")) (lay \"B\") (surf (entlast)) (told)"
      "((\"PLANESURFACE\" \"0\" 0.0 0.0 0.0 10.0 10.0 0.0))"))))

(test the-groups-of-a-standing-surface
  ;; the profile, its matrix and the options of the extrusion
  (%surface-commands-give
   '(("(surf (line)) (groups '(40 10 42 43 44 45 46 48 49 90 290 292 293 294 295 71 72))"
      "((290 . 1) (71 . 6) (72 . 6) (90 . 19) (90 . 88) (10 0.0 0.0 4.0) (40 . 1.0) (40 . 0.0) (40 . 0.0) (40 . 0.0) (40 . 0.0) (40 . 1.0) (40 . 0.0) (40 . 0.0) (40 . 0.0) (40 . 0.0) (40 . 1.0) (40 . 0.0) (40 . 0.0) (40 . 0.0) (40 . 0.0) (40 . 1.0) (42 . 0.0) (43 . 0.0) (44 . 0.0) (45 . 0.0) (48 . 1.0) (49 . 0.0) (46 . 1.0) (46 . 0.0) (46 . 0.0) (46 . 5.0) (46 . 0.0) (46 . 1.0) (46 . 0.0) (46 . 0.0) (46 . 0.0) (46 . 0.0) (46 . 1.0) (46 . 0.0) (46 . 0.0) (46 . 0.0) (46 . 0.0) (46 . 1.0) (290 . 0) (71 . 2) (292 . 1) (293 . 0) (294 . 0) (295 . 1))"
      "((290 . 1) (71 . 6) (72 . 6) (90 . 19) (90 . 96) (10 0.0 0.0 4.0) (40 . 1.0) (40 . 0.0) (40 . 0.0) (40 . 0.0) (40 . 0.0) (40 . 1.0) (40 . 0.0) (40 . 0.0) (40 . 0.0) (40 . 0.0) (40 . 1.0) (40 . 0.0) (40 . 0.0) (40 . 0.0) (40 . 0.0) (40 . 1.0) (42 . 0.0) (43 . 0.0) (44 . 0.0) (45 . 0.0) (49 . 0.0) (46 . 1.0) (46 . 0.0) (46 . 0.0) (46 . 5.0) (46 . 0.0) (46 . 1.0) (46 . 0.0) (46 . 0.0) (46 . 0.0) (46 . 0.0) (46 . 1.0) (46 . 0.0) (46 . 0.0) (46 . 0.0) (46 . 0.0) (46 . 1.0) (290 . 0) (71 . 1) (292 . 1) (293 . 0) (294 . 0) (295 . 1))")
     ("(surf (corner)) (groups '(40 10 42 43 44 45 46 48 49 90 290 292 293 294 295 71 72))"
      "((290 . 1) (71 . 6) (72 . 6) (90 . 77) (90 . 400) (10 0.0 0.0 4.0) (40 . 1.0) (40 . 0.0) (40 . 0.0) (40 . 0.0) (40 . 0.0) (40 . 1.0) (40 . 0.0) (40 . 0.0) (40 . 0.0) (40 . 0.0) (40 . 1.0) (40 . 0.0) (40 . 0.0) (40 . 0.0) (40 . 0.0) (40 . 1.0) (42 . 0.0) (43 . 0.0) (44 . 0.0) (45 . 0.0) (48 . 1.0) (49 . 0.0) (46 . 1.0) (46 . 0.0) (46 . 0.0) (46 . 10.0) (46 . 0.0) (46 . 1.0) (46 . 0.0) (46 . 0.0) (46 . 0.0) (46 . 0.0) (46 . 1.0) (46 . 0.0) (46 . 0.0) (46 . 0.0) (46 . 0.0) (46 . 1.0) (290 . 0) (71 . 2) (292 . 1) (293 . 0) (294 . 0) (295 . 1))"
      "((290 . 1) (71 . 6) (72 . 6) (90 . 77) (90 . 480) (10 0.0 0.0 4.0) (40 . 1.0) (40 . 0.0) (40 . 0.0) (40 . 0.0) (40 . 0.0) (40 . 1.0) (40 . 0.0) (40 . 0.0) (40 . 0.0) (40 . 0.0) (40 . 1.0) (40 . 0.0) (40 . 0.0) (40 . 0.0) (40 . 0.0) (40 . 1.0) (42 . 0.0) (43 . 0.0) (44 . 0.0) (45 . 0.0) (49 . 0.0) (46 . 1.0) (46 . 0.0) (46 . 0.0) (46 . 10.0) (46 . 0.0) (46 . 1.0) (46 . 0.0) (46 . 0.0) (46 . 0.0) (46 . 0.0) (46 . 1.0) (46 . 0.0) (46 . 0.0) (46 . 0.0) (46 . 0.0) (46 . 1.0) (290 . 0) (71 . 1) (292 . 1) (293 . 0) (294 . 0) (295 . 1))")
     ("(surf (entmakex '((0 . \"CIRCLE\") (10 5.0 5.0 0.0) (40 . 3.0) (39 . 4.0)))) (groups '(40 10 42 43 44 45 46 48 49 90 290 292 293 294 295 71 72))"
      "((290 . 1) (71 . 6) (72 . 6) (90 . 18) (90 . 208) (10 0.0 0.0 4.0) (40 . 1.0) (40 . 0.0) (40 . 0.0) (40 . 0.0) (40 . 0.0) (40 . 1.0) (40 . 0.0) (40 . 0.0) (40 . 0.0) (40 . 0.0) (40 . 1.0) (40 . 0.0) (40 . 0.0) (40 . 0.0) (40 . 0.0) (40 . 1.0) (42 . 0.0) (43 . 0.0) (44 . 0.0) (45 . 0.0) (48 . 1.0) (49 . 0.0) (46 . 1.0) (46 . 0.0) (46 . 0.0) (46 . 5.0) (46 . 0.0) (46 . 1.0) (46 . 0.0) (46 . 5.0) (46 . 0.0) (46 . 0.0) (46 . 1.0) (46 . 0.0) (46 . 0.0) (46 . 0.0) (46 . 0.0) (46 . 1.0) (290 . 0) (71 . 2) (292 . 1) (293 . 0) (294 . 0) (295 . 1))"
      "((290 . 1) (71 . 6) (72 . 6) (90 . 18) (90 . 208) (10 0.0 0.0 4.0) (40 . 1.0) (40 . 0.0) (40 . 0.0) (40 . 0.0) (40 . 0.0) (40 . 1.0) (40 . 0.0) (40 . 0.0) (40 . 0.0) (40 . 0.0) (40 . 1.0) (40 . 0.0) (40 . 0.0) (40 . 0.0) (40 . 0.0) (40 . 1.0) (42 . 0.0) (43 . 0.0) (44 . 0.0) (45 . 0.0) (49 . 0.0) (46 . 1.0) (46 . 0.0) (46 . 0.0) (46 . 0.0) (46 . 0.0) (46 . 1.0) (46 . 0.0) (46 . 0.0) (46 . 0.0) (46 . 0.0) (46 . 1.0) (46 . 0.0) (46 . 0.0) (46 . 0.0) (46 . 0.0) (46 . 1.0) (290 . 0) (71 . 1) (292 . 1) (293 . 0) (294 . 0) (295 . 0))")
     ("(surf (entmakex '((0 . \"ARC\") (10 5.0 5.0 0.0) (40 . 3.0) (50 . 0.0) (51 . 3.0) (39 . 4.0)))) (groups '(40 10 42 43 44 45 46 48 49 90 290 292 293 294 295 71 72))"
      "((290 . 1) (71 . 6) (72 . 6) (90 . 17) (90 . 280) (10 0.0 0.0 4.0) (40 . 1.0) (40 . 0.0) (40 . 0.0) (40 . 0.0) (40 . 0.0) (40 . 1.0) (40 . 0.0) (40 . 0.0) (40 . 0.0) (40 . 0.0) (40 . 1.0) (40 . 0.0) (40 . 0.0) (40 . 0.0) (40 . 0.0) (40 . 1.0) (42 . 0.0) (43 . 0.0) (44 . 0.0) (45 . 0.0) (48 . 1.0) (49 . 0.0) (46 . 1.0) (46 . 0.0) (46 . 0.0) (46 . 5.21) (46 . 0.0) (46 . 1.0) (46 . 0.0) (46 . 7.99) (46 . 0.0) (46 . 0.0) (46 . 1.0) (46 . 0.0) (46 . 0.0) (46 . 0.0) (46 . 0.0) (46 . 1.0) (290 . 0) (71 . 2) (292 . 1) (293 . 0) (294 . 0) (295 . 1))"
      "((290 . 1) (71 . 6) (72 . 6) (90 . 17) (90 . 288) (10 0.0 0.0 4.0) (40 . 1.0) (40 . 0.0) (40 . 0.0) (40 . 0.0) (40 . 0.0) (40 . 1.0) (40 . 0.0) (40 . 0.0) (40 . 0.0) (40 . 0.0) (40 . 1.0) (40 . 0.0) (40 . 0.0) (40 . 0.0) (40 . 0.0) (40 . 1.0) (42 . 0.0) (43 . 0.0) (44 . 0.0) (45 . 0.0) (49 . 0.0) (46 . 1.0) (46 . 0.0) (46 . 0.0) (46 . 5.21) (46 . 0.0) (46 . 1.0) (46 . 0.0) (46 . 7.99) (46 . 0.0) (46 . 0.0) (46 . 1.0) (46 . 0.0) (46 . 0.0) (46 . 0.0) (46 . 0.0) (46 . 1.0) (290 . 0) (71 . 1) (292 . 1) (293 . 0) (294 . 0) (295 . 1))")
     ("(surf (line)) (run (list \"_.MOVE\" (entlast) \"\" '(0.0 0.0 0.0) '(1.0 2.0 3.0))) (groups '(40 10 42 43 44 45 46 48 49 90 290 292 293 294 295 71 72))"
      "((290 . 1) (71 . 6) (72 . 6) (90 . 19) (90 . 344) (10 0.0 0.0 4.0) (40 . 1.0) (40 . 0.0) (40 . 0.0) (40 . 1.0) (40 . 0.0) (40 . 1.0) (40 . 0.0) (40 . 2.0) (40 . 0.0) (40 . 0.0) (40 . 1.0) (40 . 3.0) (40 . 0.0) (40 . 0.0) (40 . 0.0) (40 . 1.0) (42 . 0.0) (43 . 0.0) (44 . 0.0) (45 . 0.0) (48 . 1.0) (49 . 0.0) (46 . 1.0) (46 . 0.0) (46 . 0.0) (46 . 6.0) (46 . 0.0) (46 . 1.0) (46 . 0.0) (46 . 2.0) (46 . 0.0) (46 . 0.0) (46 . 1.0) (46 . 3.0) (46 . 0.0) (46 . 0.0) (46 . 0.0) (46 . 1.0) (290 . 0) (71 . 2) (292 . 1) (293 . 0) (294 . 0) (295 . 1))"
      "((290 . 1) (71 . 6) (72 . 6) (90 . 19) (90 . 352) (10 0.0 0.0 4.0) (40 . 1.0) (40 . 0.0) (40 . 0.0) (40 . 1.0) (40 . 0.0) (40 . 1.0) (40 . 0.0) (40 . 2.0) (40 . 0.0) (40 . 0.0) (40 . 1.0) (40 . 3.0) (40 . 0.0) (40 . 0.0) (40 . 0.0) (40 . 1.0) (42 . 0.0) (43 . 0.0) (44 . 0.0) (45 . 0.0) (49 . 0.0) (46 . 1.0) (46 . 0.0) (46 . 0.0) (46 . 5.0) (46 . 0.0) (46 . 1.0) (46 . 0.0) (46 . 0.0) (46 . 0.0) (46 . 0.0) (46 . 1.0) (46 . 0.0) (46 . 0.0) (46 . 0.0) (46 . 0.0) (46 . 1.0) (290 . 0) (71 . 1) (292 . 1) (293 . 0) (294 . 0) (295 . 1))")
     ("(surf (line)) (run (list \"_.SCALE\" (entlast) \"\" '(0.0 0.0 0.0) \"2.0\")) (groups '(40 10 42 43 44 45 46 48 49 90 290 292 293 294 295 71 72))"
      "((290 . 1) (71 . 6) (72 . 6) (90 . 19) (90 . 88) (10 0.0 0.0 8.0) (40 . 2.0) (40 . 0.0) (40 . 0.0) (40 . 0.0) (40 . 0.0) (40 . 2.0) (40 . 0.0) (40 . 0.0) (40 . 0.0) (40 . 0.0) (40 . 2.0) (40 . 0.0) (40 . 0.0) (40 . 0.0) (40 . 0.0) (40 . 1.0) (42 . 0.0) (43 . 0.0) (44 . 0.0) (45 . 0.0) (48 . 1.0) (49 . 0.0) (46 . 2.0) (46 . 0.0) (46 . 0.0) (46 . 10.0) (46 . 0.0) (46 . 2.0) (46 . 0.0) (46 . 0.0) (46 . 0.0) (46 . 0.0) (46 . 2.0) (46 . 0.0) (46 . 0.0) (46 . 0.0) (46 . 0.0) (46 . 1.0) (290 . 0) (71 . 2) (292 . 1) (293 . 0) (294 . 0) (295 . 1))"
      "((290 . 1) (71 . 6) (72 . 6) (90 . 19) (90 . 96) (10 0.0 0.0 8.0) (40 . 2.0) (40 . 0.0) (40 . 0.0) (40 . 0.0) (40 . 0.0) (40 . 2.0) (40 . 0.0) (40 . 0.0) (40 . 0.0) (40 . 0.0) (40 . 2.0) (40 . 0.0) (40 . 0.0) (40 . 0.0) (40 . 0.0) (40 . 1.0) (42 . 0.0) (43 . 0.0) (44 . 0.0) (45 . 0.0) (49 . 0.0) (46 . 1.0) (46 . 0.0) (46 . 0.0) (46 . 5.0) (46 . 0.0) (46 . 1.0) (46 . 0.0) (46 . 0.0) (46 . 0.0) (46 . 0.0) (46 . 1.0) (46 . 0.0) (46 . 0.0) (46 . 0.0) (46 . 0.0) (46 . 1.0) (290 . 0) (71 . 1) (292 . 1) (293 . 0) (294 . 0) (295 . 1))")
     ("(surf (corner)) (length (vl-remove-if-not (function (lambda (p) (= 310 (car p)))) (entget (entlast))))"
      "1"))))

(test objects-become-solids
  ;; a closed curve with a thickness, a wide one, and a surface that is closed
  (%surface-commands-give
   '(("(solid (sq 4.0)) (told)"
      "((\"3DSOLID\" \"0\" 400.0 0.0 0.0 0.0 10.0 10.0 4.0))")
     ("(solid (sq -4.0)) (told)"
      "((\"3DSOLID\" \"0\" 400.0 0.0 0.0 -4.0 10.0 10.0 0.0))")
     ("(solid (sq 0.0)) (told)"
      "((\"LWPOLYLINE\" \"0\" 0.0 0.0 0.0 10.0 10.0 0.0))")
     ("(solid (corner)) (told)"
      "((\"LWPOLYLINE\" \"0\" 0.0 0.0 0.0 10.0 10.0 4.0))")
     ("(solid (line)) (told)"
      "((\"LINE\" \"0\" 0.0 0.0 0.0 10.0 0.0 4.0))")
     ("(solid (entmakex '((0 . \"CIRCLE\") (10 5.0 5.0 0.0) (40 . 3.0) (39 . 4.0)))) (told)"
      "((\"3DSOLID\" \"0\" 113.1 2.0 2.0 0.0 8.0 8.0 4.0))")
     ("(solid (progn (corner) (put (quote ((43 . 1.0)))) (entlast))) (told)"
      "((\"3DSOLID\" \"0\" 80.0 0.0 -0.5 0.0 10.5 10.0 4.0))")
     ("(solid (progn (arcs) (put (quote ((39 . 4.0)))) (entlast))) (told)"
      "((\"3DSOLID\" \"0\" 296.55 0.0 0.0 0.0 13.0 6.0 4.0))")
     ("(solid (surf (box))) (told)"
      "((\"3DSOLID\" \"0\" 1000.0 0.0 0.0 0.0 20.0 10.0 5.0))")
     ("(solid (surf (cyl))) (told)"
      "((\"3DSOLID\" \"0\" 141.37 -3.0 -3.0 0.0 3.0 3.0 5.0))")
     ("(solid (surf (sq 4.0))) (told)"
      "((\"EXTRUDEDSURFACE\" \"0\" 0.0 0.0 0.0 10.0 10.0 4.0))")
     ("(solid (surf (sq 0.0))) (told)"
      "((\"PLANESURFACE\" \"0\" 0.0 0.0 0.0 10.0 10.0 0.0))")
     ("(setvar \"DELOBJ\" 0) (solid (sq 4.0)) (told)"
      "((\"LWPOLYLINE\" \"0\" 0.0 0.0 0.0 10.0 10.0 4.0) (\"3DSOLID\" \"0\" 400.0 0.0 0.0 0.0 10.0 10.0 4.0))")
     ("(lay \"A\") (sq 4.0) (lay \"B\") (solid (entlast)) (told)"
      "((\"3DSOLID\" \"A\" 400.0 0.0 0.0 0.0 10.0 10.0 4.0))"))))

(test planes-of-planesurf
  ;; two corners, or objects that close; in the plane of the UCS
  (%surface-commands-give
   '(("(run (list \"_.PLANESURF\" '(10.0 5.0 0.0) '(0.0 0.0 0.0))) (told)"
      "((\"PLANESURFACE\" \"0\" 0.0 0.0 0.0 10.0 5.0 0.0))" :other)
     ("(run (list \"_.PLANESURF\" '(0.0 0.0 0.0) '(10.0 5.0 3.0))) (told)"
      "((\"PLANESURFACE\" \"0\" 0.0 0.0 0.0 10.0 5.0 0.0))" :other)
     ("(run (list \"_.UCS\" \"_X\" \"90\")) (run (list \"_.PLANESURF\" '(0.0 0.0 0.0) '(10.0 5.0 0.0))) (told)"
      "((\"PLANESURFACE\" \"0\" 0.0 0.0 0.0 10.0 0.0 5.0))" :other)
     ("(sq 0.0) (run (list \"_.PLANESURF\" \"_O\" (entlast) \"\")) (told)"
      "((\"LWPOLYLINE\" \"0\" 0.0 0.0 0.0 10.0 10.0 0.0) (\"PLANESURFACE\" \"0\" 0.0 0.0 0.0 10.0 10.0 0.0))" :other)
     ("(corner) (run (list \"_.PLANESURF\" \"_O\" (entlast) \"\")) (told)"
      "((\"LWPOLYLINE\" \"0\" 0.0 0.0 0.0 10.0 10.0 4.0))" :other)
     ("(run (list \"_.PLANESURF\" '(0.0 0.0 0.0) '(10.0 5.0 0.0))) (length (told))"
      :other
      "0"))))

(test surfaces-made-thick
  ;; to the front, or to the back with a negative thickness
  (%surface-commands-give
   '(("(thick (surf (sq 0.0)) \"2.0\") (told)"
      "((\"3DSOLID\" \"0\" 200.0 0.0 0.0 0.0 10.0 10.0 2.0))" :other)
     ("(thick (surf (sq 0.0)) \"-2.0\") (told)"
      "((\"3DSOLID\" \"0\" 200.0 0.0 0.0 -2.0 10.0 10.0 0.0))" :other)
     ("(thick (surf (line)) \"1.0\") (told)"
      "((\"3DSOLID\" \"0\" 40.0 0.0 -1.0 0.0 10.0 0.0 4.0))" :other)
     ("(thick (surf (corner)) \"1.0\") (told)"
      "((\"3DSOLID\" \"0\" 84.0 0.0 -1.0 0.0 11.0 10.0 4.0))" :other)
     ("(thick (surf (corner)) \"-1.0\") (told)"
      "((\"3DSOLID\" \"0\" 76.0 0.0 0.0 0.0 10.0 10.0 4.0))" :other)
     ("(thick (surf (sq 4.0)) \"1.0\") (told)"
      "((\"3DSOLID\" \"0\" 176.0 -1.0 -1.0 0.0 11.0 11.0 4.0))" :other)
     ("(thick (surf (sq 4.0)) \"-1.0\") (told)"
      "((\"3DSOLID\" \"0\" 144.0 0.0 0.0 0.0 10.0 10.0 4.0))" :other)
     ("(thick (surf (box)) \"1.0\") (told)"
      "((\"3DSOLID\" \"0\" 848.0 -1.0 -1.0 -1.0 21.0 11.0 6.0))" :other)
     ("(thick (surf (box)) \"-1.0\") (told)"
      "((\"3DSOLID\" \"0\" 568.0 0.0 0.0 0.0 20.0 10.0 5.0))" :other)
     ("(thick (surf (cyl)) \"1.0\") (told)"
      "((\"3DSOLID\" \"0\" 210.49 -4.0 -4.0 -1.0 4.0 4.0 6.0))" :other)
     ("(thick (surf (cyl)) \"-1.0\") (told)"
      "((\"3DSOLID\" \"0\" 103.67 -3.0 -3.0 0.0 3.0 3.0 5.0))" :other)
     ("(thick (surf (entmakex '((0 . \"ARC\") (10 5.0 5.0 0.0) (40 . 3.0) (50 . 0.0) (51 . 3.0) (39 . 4.0)))) \"1.0\") (told)"
      "((\"3DSOLID\" \"0\" 42.0 1.04 5.0 0.0 9.0 9.0 4.0))" :other)
     ("(thick (surf (entmakex '((0 . \"ARC\") (10 5.0 5.0 0.0) (40 . 3.0) (50 . 0.0) (51 . 3.0) (39 . 4.0)))) \"-4.0\") (told)"
      "((\"3DSOLID\" \"0\" 54.0 2.03 5.0 0.0 8.0 8.0 4.0))" :other)
     ("(thick (surf (sq 0.0)) \"0.0\") (told)"
      "((\"PLANESURFACE\" \"0\" 0.0 0.0 0.0 10.0 10.0 0.0))" :other)
     ("(sq 0.0) (thick (entlast) \"2.0\") (told)"
      "((\"LWPOLYLINE\" \"0\" 0.0 0.0 0.0 10.0 10.0 0.0))" :other))))

(test what-is-done-to-surfaces
  ;; moved, turned, taken apart; and what the program says of them
  (%surface-commands-give
   '(("(surf (line)) (run (list \"_.ROTATE\" (entlast) \"\" '(0.0 0.0 0.0) \"90.0\")) (told)"
      "((\"EXTRUDEDSURFACE\" \"0\" 0.0 0.0 0.0 0.0 10.0 4.0))")
     ("(surf (line)) (run (list \"_.MIRROR\" (entlast) \"\" '(0.0 0.0 0.0) '(0.0 10.0 0.0) \"_Y\")) (told)"
      "((\"EXTRUDEDSURFACE\" \"0\" -10.0 0.0 0.0 0.0 0.0 4.0))")
     ("(surf (line)) (run (list \"_.EXPLODE\" (entlast))) (told)"
      "((\"LINE\" \"0\" 0.0 0.0 0.0 10.0 0.0 0.0) (\"LINE\" \"0\" 10.0 0.0 0.0 10.0 0.0 4.0) (\"LINE\" \"0\" 0.0 0.0 4.0 10.0 0.0 4.0) (\"LINE\" \"0\" 0.0 0.0 0.0 0.0 0.0 4.0))")
     ("(surf (corner)) (run (list \"_.EXPLODE\" (entlast))) (told)"
      "((\"REGION\" \"0\" 10.0 0.0 0.0 10.0 10.0 4.0) (\"REGION\" \"0\" 0.0 0.0 0.0 10.0 0.0 4.0))")
     ("(surf (corner)) (length (progn (run (list \"_.XEDGES\" (entlast) \"\")) (told)))"
      "8")
     ("(surf (corner)) (setq o (vlax-ename->vla-object (entlast))) (cons (vla-get-objectname o) (mapcar (function (lambda (n) (prop o n))) (quote (\"SurfaceType\" \"UIsolineDensity\" \"VIsolineDensity\" \"Height\" \"TaperAngle\"))))"
      "(\"AcDbExtrudedSurface\" (\"SurfaceType\" \"Extrusion\") (\"UIsolineDensity\" 6) (\"VIsolineDensity\" 6) (\"Height\" 4.0) (\"TaperAngle\" 0.0))")
     ("(surf (sq 0.0)) (vla-get-objectname (vlax-ename->vla-object (entlast)))"
      "\"AcDbPlaneSurface\""))))
