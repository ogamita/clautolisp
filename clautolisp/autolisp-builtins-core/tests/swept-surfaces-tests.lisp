;;;; swept-surfaces-tests.lisp -- the surfaces that EXTRUDE, REVOLVE and SWEEP make of open curves, and in the mode SUrface of closed
;;;; ones; RETURN for the size of a solid (probe-swept-surfaces.lsp, -2 and -3, 2026-12-27).

(in-package #:clautolisp.autolisp-builtins-core.tests)

(in-suite autolisp-builtins-core-suite)

(defparameter +swept+
  "(defun ln3 (a b) (entmakex (list '(0 . \"LINE\") (cons 10 a) (cons 11 b))))
(defun ar (x y r a b) (entmakex (list '(0 . \"ARC\") (list 10 x y 0.0) (cons 40 r) (cons 50 a) (cons 51 b))))
(defun pw (pts c) (entmakex (append (list '(0 . \"LWPOLYLINE\") '(100 . \"AcDbEntity\") '(100 . \"AcDbPolyline\") (cons 90 (length pts)) (cons 70 c)) (mapcar '(lambda (p) (cons 10 p)) pts))))
(defun bb (e / o a b) (setq o (vlax-ename->vla-object e)) (vla-getboundingbox o 'a 'b) (ro (list (vlax-safearray->list a) (vlax-safearray->list b))))
(defun al (/ e r) (setq e (entnext)) (while e (setq r (cons (substr (cdr (assoc 0 (entget e))) 1 5) r) e (entnext e))) (reverse r))
(defun sb () (cons (substr (cdr (assoc 0 (entget (entlast)))) 1 5) (bb (entlast))))
(defun sw (p path) (command \"_.SWEEP\" p \"\" path) (sb))
"
  "AL: what there is. SB: the kind and the box of the last one. SW: those of a sweep of P.")

(defun %swept-gives (cases dialects)
  (%direct-gives (loop for (source value) in cases collect (list (concatenate 'string +swept+ source) value)) dialects))

(defparameter +cads+ '(:autocad-2022 :bricscad-v25 :bricscad-v27))

(test extrude-and-revolve-make-surfaces-of-open-curves
  (%swept-gives
   '(("(command \"_.EXTRUDE\" (ln3 o '(4.0 0.0 0.0)) \"\" 5.0) (sb)" "(\"EXTRU\" (0.0 0.0 0.0) (4.0 0.0 5.0))")
     ("(command \"_.EXTRUDE\" (ln3 '(4.0 0.0 3.0) o) \"\" 5.0) (sb)" "(\"EXTRU\" (0.0 0.0 0.0) (4.0 5.0 3.0))")
     ("(command \"_.EXTRUDE\" (ln3 o '(4.0 3.0 2.0)) \"\" 5.0) (sb)" "(\"EXTRU\" (-1.49 -1.11 0.0) (4.0 3.0 6.64))")
     ("(command \"_.EXTRUDE\" (ln3 o '(0.0 0.0 3.0)) \"\" 5.0) (sb)" "(\"EXTRU\" (0.0 0.0 0.0) (5.0 0.0 3.0))")
     ("(command \"_.EXTRUDE\" (ln3 o '(4.0 0.0 0.0)) \"\" \"_T\" 10.0 5.0) (sb)" "(\"EXTRU\" (0.0 0.0 0.0) (4.0 0.88 5.0))")
     ("(command \"_.EXTRUDE\" (pw '((0.0 0.0) (4.0 0.0) (4.0 3.0)) 0) \"\" \"_T\" -10.0 5.0) (sb)" "(\"EXTRU\" (0.0 -0.88 0.0) (4.88 3.0 5.0))")
     ("(command \"_.EXTRUDE\" (ln3 o '(4.0 0.0 0.0)) \"\" \"_D\" o '(0.0 1.0 5.0)) (sb)" "(\"EXTRU\" (0.0 0.0 0.0) (4.0 1.0 5.0))")
     ("(command \"_.EXTRUDE\" \"_MO\" \"_SU\" (sq) \"\" 5.0) (sb)" "(\"EXTRU\" (0.0 0.0 0.0) (4.0 3.0 5.0))")
     ("(command \"_.EXTRUDE\" \"_MO\" \"_SU\" (ci 2.0) \"\" 5.0) (sb)" "(\"EXTRU\" (-2.0 -2.0 0.0) (2.0 2.0 5.0))")
     ("(command \"_.REVOLVE\" (ln3 '(2.0 0.0 0.0) '(2.0 3.0 0.0)) \"\" o '(0.0 1.0 0.0) \"\") (sb)" "(\"REVOL\" (-2.0 0.0 -2.0) (2.0 3.0 2.0))")
     ("(command \"_.REVOLVE\" (ln3 '(2.0 0.0 0.0) '(2.0 3.0 0.0)) \"\" o '(0.0 1.0 0.0) 90.0) (sb)" "(\"REVOL\" (0.0 0.0 -2.0) (2.0 3.0 0.0))")
     ("(command \"_.REVOLVE\" (ln3 o '(3.0 0.0 0.0)) \"\" o '(0.0 1.0 0.0) 90.0) (sb)" "(\"REVOL\" (0.0 0.0 -3.0) (3.0 0.0 0.0))"))
   +cads+)
  ;; the curve stays, and the mode; or they go
  (%swept-gives
   '(("(command \"_.EXTRUDE\" (ln3 o '(4.0 0.0 0.0)) \"\" 5.0) (al)" "(\"LINE\" \"EXTRU\")")
     ("(command \"_.EXTRUDE\" \"_MO\" \"_SO\" (ln3 o '(4.0 0.0 0.0)) \"\" 5.0) (al)" "(\"LINE\" \"EXTRU\")")
     ("(command \"_.EXTRUDE\" \"_MO\" \"_SU\" (sq) \"\" 5.0) (command \"_.EXTRUDE\" (sq) \"\" 5.0) (al)" "(\"LWPOL\" \"EXTRU\" \"LWPOL\" \"EXTRU\")")
     ("(command \"_.EXTRUDE\" (ln3 o '(4.0 0.0 0.0)) \"\" \"_D\" o '(1.0 3.0 0.0)) (al)" "(\"LINE\")")
     ("(command \"_.REVOLVE\" (ln3 '(2.0 0.0 0.0) '(2.0 3.0 0.0)) \"\" o '(0.0 1.0 0.0) \"_ST\" 30.0 30.0) (sb)" "(\"REVOL\" (1.0 0.0 -1.73) (1.73 3.0 -1.0))")
     ("(command \"_.REVOLVE\" (ln3 '(2.0 0.0 0.0) '(2.0 3.0 0.0)) \"\" o '(0.0 1.0 0.0) \"_R\" 60.0) (sb)" "(\"REVOL\" (1.0 0.0 0.0) (2.0 3.0 1.73))"))
   '(:autocad-2022))
  (%swept-gives
   '(("(command \"_.EXTRUDE\" (ln3 o '(4.0 0.0 0.0)) \"\" 5.0) (al)" "(\"EXTRU\")")
     ("(setvar \"DELOBJ\" 0) (command \"_.EXTRUDE\" (ln3 o '(4.0 0.0 0.0)) \"\" 5.0) (al)" "(\"LINE\" \"EXTRU\")")
     ("(command \"_.EXTRUDE\" \"_MO\" \"_SO\" (ln3 o '(4.0 0.0 0.0)) \"\" 5.0) (al)" "(\"LINE\")")
     ("(command \"_.EXTRUDE\" \"_MO\" \"_SU\" (sq) \"\" 5.0) (command \"_.EXTRUDE\" (sq) \"\" 5.0) (al)" "(\"EXTRU\" \"3DSOL\")")
     ("(command \"_.EXTRUDE\" (ln3 o '(4.0 0.0 0.0)) \"\" \"_D\" o '(1.0 3.0 0.0)) (sb)" "(\"EXTRU\" (0.0 0.0 0.0) (5.0 3.0 0.0))"))
   '(:bricscad-v25 :bricscad-v27)))

(test sweep-makes-surfaces-of-open-curves
  (%swept-gives
   '(("(sw (ln3 o '(2.0 0.0 0.0)) (ln3 '(10.0 0.0 0.0) '(15.0 0.0 0.0)))" "(\"SWEPT\" (10.0 -1.0 0.0) (15.0 1.0 0.0))")
     ("(sw (ln3 o '(2.0 0.0 0.0)) (ln3 '(10.0 0.0 0.0) '(13.0 4.0 5.0)))" "(\"SWEPT\" (9.2 -0.6 0.0) (13.8 4.6 5.0))")
     ("(sw (ln3 o '(2.0 0.0 0.0)) (ar 10.0 0.0 5.0 0.0 1.5))" "(\"SWEPT\" (10.28 0.0 0.0) (16.0 5.98 0.0))")
     ("(sw (ln3 o '(2.0 0.0 0.0)) (pw '((10.0 0.0) (20.0 0.0) (20.0 10.0)) 0))" "(\"SWEPT\" (10.0 -1.0 0.0) (21.0 10.0 0.0))")
     ;; a path that begins on the curve
     ("(sw (ln3 o '(2.0 0.0 0.0)) (ln3 o '(0.0 3.0 5.0)))" "(\"SWEPT\" (0.0 0.0 0.0) (2.0 3.0 5.0))")
     ("(sw (ln3 o '(0.0 2.0 0.0)) (ln3 o '(5.0 0.0 0.0)))" "(\"SWEPT\" (0.0 0.0 0.0) (5.0 2.0 0.0))")
     ("(sw (ar 0.0 0.0 2.0 0.0 1.5) (ln3 '(2.0 0.0 0.0) '(2.0 0.0 5.0)))" "(\"SWEPT\" (0.14 0.0 0.0) (2.0 1.99 5.0))")
     ("(command \"_.SWEEP\" (ln3 o '(2.0 0.0 0.0)) \"\" \"_A\" \"_N\" (ln3 '(10.0 0.0 0.0) '(10.0 0.0 5.0))) (sb)" "(\"SWEPT\" (9.0 0.0 0.0) (11.0 0.0 5.0))")
     ("(command \"_.EXTRUDE\" (ln3 o '(4.0 0.0 0.0)) \"\" \"_P\" (ln3 '(10.0 0.0 0.0) '(10.0 0.0 5.0))) (sb)" "(\"SWEPT\" (0.0 0.0 0.0) (4.0 0.0 5.0))"))
   +cads+)
  (%swept-gives
   '(("(sw (ln3 o '(2.0 0.0 0.0)) (ln3 o '(0.0 0.0 5.0)))" "(\"SWEPT\" (0.0 0.0 0.0) (2.0 0.0 5.0))")
     ("(sw (ln3 o '(0.0 2.0 0.0)) (ln3 '(10.0 0.0 0.0) '(10.0 0.0 5.0)))" "(\"SWEPT\" (10.0 -1.0 0.0) (10.0 1.0 5.0))")
     ("(sw (pw '((0.0 0.0) (4.0 0.0) (4.0 3.0)) 0) (ln3 '(10.0 0.0 0.0) '(10.0 0.0 5.0)))" "(\"SWEPT\" (6.5 0.0 0.0) (10.5 3.0 5.0))"))
   '(:autocad-2022))
  (%swept-gives
   '(("(sw (ln3 o '(2.0 0.0 0.0)) (ln3 o '(0.0 0.0 5.0)))" "(\"SWEPT\" (-1.0 0.0 0.0) (1.0 0.0 5.0))")
     ("(sw (ln3 o '(0.0 2.0 0.0)) (ln3 '(10.0 0.0 0.0) '(10.0 0.0 5.0)))" "(\"SWEPT\" (9.0 0.0 0.0) (11.0 0.0 5.0))")
     ("(sw (pw '((0.0 0.0) (4.0 0.0) (4.0 3.0)) 0) (ln3 '(10.0 0.0 0.0) '(10.0 0.0 5.0)))" "(\"SWEPT\" (6.0 0.0 0.0) (10.0 3.0 5.0))")
     ("(sw (pw '((0.0 0.0) (4.0 0.0) (4.0 3.0)) 0) (ln3 o '(3.0 0.0 5.0)))" "(\"SWEPT\" (0.0 0.0 -2.06) (6.43 3.0 5.0))"))
   '(:bricscad-v25 :bricscad-v27)))

(test swept-surfaces-move-and-explode
  (%swept-gives
   '(("(command \"_.REVOLVE\" (ln3 '(2.0 0.0 0.0) '(2.0 3.0 0.0)) \"\" o '(0.0 1.0 0.0) 90.0) (command \"_.MOVE\" (entlast) \"\" o '(1.0 2.0 3.0)) (sb)"
      "(\"REVOL\" (1.0 2.0 1.0) (3.0 5.0 3.0))")
     ("(sw (ln3 o '(2.0 0.0 0.0)) (ln3 '(10.0 0.0 0.0) '(15.0 0.0 0.0))) (command \"_.SCALE\" (entlast) \"\" o 2.0) (sb)" "(\"SWEPT\" (20.0 -2.0 0.0) (30.0 2.0 0.0))")
     ("(sw (ln3 o '(2.0 0.0 0.0)) (ln3 '(10.0 0.0 0.0) '(15.0 0.0 0.0))) (ro (vla-get-length (vlax-ename->vla-object (entlast))))" "5.0")
     ("(setvar \"DELOBJ\" 0) (sw (ln3 o '(2.0 0.0 0.0)) (ln3 '(10.0 0.0 0.0) '(15.0 0.0 0.0))) (command \"_.EXPLODE\" (entlast)) (al)"
      "(\"LINE\" \"LINE\" \"LINE\" \"LINE\" \"LINE\" \"LINE\")"))
   +cads+))

(test return-takes-the-last-size-of-a-solid
  (%swept-gives
   '(("(command \"_.EXTRUDE\" (sq) \"\" 7.0) (command \"_.EXTRUDE\" (sq) \"\" \"\") (vb)" "(84.0 (0.0 0.0 0.0) (4.0 3.0 7.0))")
     ("(bx) (command \"_.BOX\" o '(1.0 1.0 0.0) 6.0) (command \"_.BOX\" o '(2.0 2.0 0.0) \"\") (vb)" "(24.0 (0.0 0.0 0.0) (2.0 2.0 6.0))")
     ("(command \"_.CYLINDER\" o 2.0 4.0) (command \"_.CYLINDER\" o \"\" \"\") (cdr (vb))" "((-2.0 -2.0 0.0) (2.0 2.0 4.0))"))
   +cads+)
  (%swept-gives
   '(("(command \"_.EXTRUDE\" (sq) \"\" 7.0) (command \"_.BOX\" o '(1.0 1.0 0.0) \"\") (vb)" "(7.0 (0.0 0.0 0.0) (1.0 1.0 7.0))")
     ("(command \"_.CYLINDER\" o 2.0 4.0) (command \"_.SPHERE\" o \"\") (cdr (vb))" "((-2.0 -2.0 -2.0) (2.0 2.0 2.0))"))
   '(:autocad-2022))
  (%swept-gives
   '(("(command \"_.EXTRUDE\" (sq) \"\" 7.0) (command \"_.BOX\" o '(1.0 1.0 0.0) 3.0) (command \"_.EXTRUDE\" (sq) \"\" \"\") (vb)" "(84.0 (0.0 0.0 0.0) (4.0 3.0 7.0))"))
   '(:bricscad-v25 :bricscad-v27)))
