;;;; direct-modelling-tests.lisp -- DMMOVE, DMROTATE, DMTHICKEN, DMPUSHPULL... and the snap commands of BricsCAD; 3DMOVE, 3DSCALE and
;;;; 3DROTATE of AutoCAD (probe-direct-modelling.lsp and -2.lsp, 2026-12-27).

(in-package #:clautolisp.autolisp-builtins-core.tests)

(in-suite autolisp-builtins-core-suite)

(defparameter +direct+
  "(vl-load-com) (setvar \"CMDECHO\" 0) (setvar \"OSMODE\" 0)
(defun ro (x) (cond ((= 'real (type x)) (/ (fix (+ (* 100.0 x) (if (< x 0) -0.5 0.5))) 100.0)) ((listp x) (mapcar 'ro x)) (T x)))
(defun li (a b c d) (entmakex (list '(0 . \"LINE\") (list 10 a b 0.0) (list 11 c d 0.0))))
(defun ci (r) (entmakex (list '(0 . \"CIRCLE\") '(10 0.0 0.0 0.0) (cons 40 r))))
(defun sq () (entmakex '((0 . \"LWPOLYLINE\") (100 . \"AcDbEntity\") (100 . \"AcDbPolyline\") (90 . 4) (70 . 1) (10 0.0 0.0) (10 4.0 0.0) (10 4.0 3.0) (10 0.0 3.0))))
(defun bx () (command \"_.BOX\" '(0.0 0.0 0.0) '(4.0 3.0 2.0)) (entlast))
(defun wd () (command \"_.WEDGE\" '(0.0 0.0 0.0) '(4.0 3.0 2.0)) (entlast))
(defun rg () (command \"_.REGION\" (sq) \"\") (entlast))
(defun vb (/ o a b) (setq o (vlax-ename->vla-object (entlast))) (vla-getboundingbox o 'a 'b) (ro (list (vla-get-volume o) (vlax-safearray->list a) (vlax-safearray->list b))))
(defun ln () (mapcar '(lambda (k) (ro (cdr (assoc k (entget (entlast)))))) '(10 11)))
(setq o '(0.0 0.0 0.0))
"
  "VB: the volume and the box of the last entity. LN: the ends of the last line.")

(defun %direct-gives (cases dialects)
  (loop for (source value) in cases
        do (loop for dialect in dialects
                 for result = (%dialect-print dialect (concatenate 'string +direct+ source))
                 do (is (equal value result) "~A under ~A: ~A, not ~A" source dialect result value))))

(test direct-modelling-of-solids
  (%direct-gives
   '(("(command \"_.DMEXTRUDE\" (sq) \"\" 5.0) (vb)" "(60.0 (0.0 0.0 0.0) (4.0 3.0 5.0))")
     ("(command \"_.DMMOVE\" (bx) \"\" o '(10.0 1.0 2.0)) (vb)" "(24.0 (10.0 1.0 2.0) (14.0 4.0 4.0))")
     ("(command \"_.DMMOVE\" (li 1.0 0.0 2.0 0.0) \"\" \"\" '(0.0 0.0 3.0)) (ln)" "((1.0 0.0 3.0) (2.0 0.0 3.0))")
     ;; solids and circles, no lines
     ("(setq a (bx) b (ci 1.0) c (li 0.0 0.0 1.0 1.0)) (command \"_.DMDELETE\" a b c \"\") (length (vl-remove nil (mapcar 'entget (list a b c))))" "1")
     ;; the side that is seen from above; the others go on
     ("(bx) (command \"_.DMPUSHPULL\" '(2.0 1.0 2.0) \"\" 3.0) (vb)" "(60.0 (0.0 0.0 0.0) (4.0 3.0 5.0))")
     ("(bx) (command \"_.DMPUSHPULL\" '(2.0 1.0 2.0) \"\" \"_E\" -1.0) (vb)" "(12.0 (0.0 0.0 0.0) (4.0 3.0 1.0))")
     ("(wd) (command \"_.DMPUSHPULL\" '(1.0 1.0 0.0) \"\" 1.0) (vb)" "(29.17 (0.0 0.0 0.0) (6.24 3.0 3.12))")
     ("(bx) (command \"_.DMPUSHPULL\" '(2.0 1.0 2.0) \"\" \"\") (list (logand 3 (getvar \"CMDACTIVE\")) (car (vb)))" "(0 24.0)")
     ("(bx) (command \"_.DMFILLET\" '(2.0 0.0 2.0) \"\" 0.5) (vb)" "(23.79 (0.0 0.0 0.0) (4.0 3.0 2.0))")
     ("(bx) (command \"_.DMFILLET\" '(2.0 0.0 2.0) '(4.0 1.0 2.0) \"\" 0.5) (car (vb))" "23.64")
     ("(bx) (command \"_.DMCHAMFER\" '(2.0 0.0 2.0) \"\" 0.5) (car (vb))" "23.5")
     ("(bx) (command \"_.DMCHAMFER\" '(2.0 0.0 2.0) '(4.0 1.0 2.0) \"\" 0.5) (car (vb))" "23.17")
     ("(bx) (command \"_.DRAG\" '(2.0 1.0 2.0) \"\" 3.0) (vb)" "(24.0 (0.0 0.0 3.0) (4.0 3.0 5.0))")
     ("(wd) (command \"_.DRAG\" '(2.0 1.0 1.0) \"\" 1.0) (vb)" "(12.0 (0.45 0.0 0.89) (4.45 3.0 2.89))"))
   '(:bricscad-v25 :bricscad-v27)))

(test dmthicken-thickens-faces-and-curves
  (%direct-gives
   '(("(command \"_.DMTHICKEN\" (rg) \"\" 2.0) (vb)" "(24.0 (0.0 0.0 0.0) (4.0 3.0 2.0))")
     ("(command \"_.DMTHICKEN\" (rg) \"\" -2.0) (vb)" "(24.0 (0.0 0.0 -2.0) (4.0 3.0 0.0))")
     ("(command \"_.DMTHICKEN\" (rg) \"\" \"_B\" 2.0) (vb)" "(24.0 (0.0 0.0 -1.0) (4.0 3.0 1.0))")
     ;; pipes
     ("(command \"_.DMTHICKEN\" (li 0.0 0.0 4.0 0.0) \"\" 2.0) (vb)" "(50.27 (0.0 -2.0 -2.0) (4.0 2.0 2.0))")
     ("(command \"_.DMTHICKEN\" (ci 2.0) \"\" 0.5) (vb)" "(9.87 (-2.5 -2.5 -0.5) (2.5 2.5 0.5))")
     ("(command \"_.DMTHICKEN\" (sq) \"\" 0.5) (vb)" "(11.0 (-0.5 -0.5 -0.5) (4.5 3.5 0.5))")
     ("(command \"_.DMTHICKEN\" (bx) \"\") (list (logand 3 (getvar \"CMDACTIVE\")) (car (vb)))" "(0 24.0)"))
   '(:bricscad-v25 :bricscad-v27)))

(test dmrotate-turns-about-an-axis
  (%direct-gives
   '(("(command \"_.DMROTATE\" (bx) \"\" \"_X\" '(0.0 1.0 0.0) 90.0) (cdr (vb))" "((0.0 -2.0 0.0) (4.0 0.0 3.0))")
     ("(command \"_.DMROTATE\" (bx) \"\" \"_Y\" '(1.0 0.0 0.0) 30.0) (cdr (vb))" "((0.0 0.0 -2.0) (4.46 3.0 1.73))")
     ;; a point on the axis is refused
     ("(command \"_.DMROTATE\" (bx) \"\" \"_Z\" o '(1.0 0.0 0.0) 90.0) (cdr (vb))" "((-3.0 0.0 0.0) (0.0 4.0 2.0))")
     ("(command \"_.DMROTATE\" (bx) \"\" \"_Z\" '(1.0 0.0 0.0) '(0.0 5.0 0.0)) (cdr (vb))" "((-3.0 0.0 0.0) (0.0 4.0 2.0))")
     ("(command \"_.DMROTATE\" (bx) \"\" \"_2\" '(4.0 0.0 0.0) '(4.0 0.0 5.0) o 90.0) (cdr (vb))" "((1.0 -4.0 0.0) (4.0 0.0 2.0))")
     ("(command \"_.DMROTATE\" (bx) \"\" \"_Z\" '(1.0 0.0 0.0) \"_B\" 10.0 90.0) (cdr (vb))" "((-2.95 0.0 0.0) (0.69 4.46 2.0))")
     ("(setq a (li 1.0 0.0 2.0 0.0)) (command \"_.DMROTATE\" a \"\" \"_Z\" '(1.0 0.0 0.0) \"_R\" 90.0 180.0 \"\") (list (ro (cdr (assoc 10 (entget a)))) (ro (cdr (assoc 10 (entget (entnext a))))) (car (ln)))"
      "((1.0 0.0 0.0) (0.0 1.0 0.0) (-1.0 0.0 0.0))"))
   '(:bricscad-v27)))

(test snap-commands-switch-object-snaps
  (%direct-gives
   '(("(mapcar '(lambda (n) (setvar \"OSMODE\" 32767) (command (strcat \"_.\" n)) (getvar \"OSMODE\")) '(\"ENDPOINT\" \"CENTER\" \"3DINTERSECTION\" \"APPARENT\" \"PARALLEL\" \"NONE\"))"
      "(16382 16379 16351 14335 8191 0)")
     ("(setvar \"OSMODE\" 16384) (command \"_.MIDPOINT\") (command \"_.NODE\") (getvar \"OSMODE\")" "10"))
   '(:bricscad-v25 :bricscad-v27)))

(test moves-of-3d-in-autocad
  (%direct-gives
   '(("(command \"_.3DMOVE\" (li 0.0 0.0 1.0 1.0) \"\" o '(10.0 0.0 5.0)) (ln)" "((10.0 0.0 5.0) (11.0 1.0 5.0))")
     ("(command \"_.3DMOVE\" (li 1.0 0.0 2.0 0.0) \"\" \"\" '(1.0 1.0 0.0)) (ln)" "((2.0 1.0 0.0) (3.0 1.0 0.0))")
     ("(command \"_.3DSCALE\" (li 1.0 0.0 2.0 0.0) \"\" o \"_R\" 2.0 4.0) (ln)" "((2.0 0.0 0.0) (4.0 0.0 0.0))")
     ("(command \"_.3DROTATE\" (li 1.0 0.0 2.0 0.0) \"\" o 90.0) (ln)" "((0.0 1.0 0.0) (0.0 2.0 0.0))")
     ("(command \"_.3DROTATE\" (li 1.0 0.0 2.0 0.0) \"\" o \"_R\" 10.0 40.0) (ln)" "((0.87 0.5 0.0) (1.73 1.0 0.0))"))
   '(:autocad-2022))
  (%direct-gives '(("(command \"_.3DROTATE\" (li 1.0 0.0 2.0 0.0) \"\" \"_Y\" o 90.0) (ln)" "((0.0 0.0 -1.0) (0.0 0.0 -2.0))")) '(:bricscad-v25 :bricscad-v27)))

(test move-and-copy-remember-the-displacement
  ;; probe-displacement.lsp
  (%direct-gives
   '(("(command \"_.MOVE\" (li 1.0 0.0 2.0 0.0) \"\" \"\" \"\") (ln)" "((1.0 0.0 0.0) (2.0 0.0 0.0))")
     ("(command \"_.MOVE\" (li 1.0 0.0 2.0 0.0) \"\" \"\" '(1.0 2.0 3.0)) (command \"_.MOVE\" (li 1.0 0.0 2.0 0.0) \"\" \"_D\" \"\") (ln)" "((2.0 2.0 3.0) (3.0 2.0 3.0))")
     ("(command \"_.MOVE\" (li 1.0 0.0 2.0 0.0) \"\" \"\" \"1,1\") (command \"_.MOVE\" (li 1.0 0.0 2.0 0.0) \"\" \"\" \"\") (ln)" "((2.0 1.0 0.0) (3.0 1.0 0.0))")
     ("(command \"_.COPY\" (li 1.0 0.0 2.0 0.0) \"\" \"\" '(1.0 2.0 3.0)) (list (ln) (getvar \"CMDACTIVE\"))" "(((2.0 2.0 3.0) (3.0 2.0 3.0)) 0)")
     ("(command \"_.COPY\" (li 1.0 0.0 2.0 0.0) \"\" \"_D\" '(1.0 2.0 3.0)) (command \"_.COPY\" (li 5.0 0.0 6.0 0.0) \"\" \"\" \"\") (ln)" "((6.0 2.0 3.0) (7.0 2.0 3.0))"))
   '(:autocad-2022 :bricscad-v25 :bricscad-v27)))

(test scale-by-a-point-goes-by-the-size
  ;; the distance over half the longest side of what is scaled: probe-displacement.lsp, probe-edit-options-2.lsp
  (%direct-gives
   '(("(command \"_.SCALE\" (li 0.0 0.0 20.0 0.0) \"\" o '(0.0 3.0 0.0)) (ln)" "((0.0 0.0 0.0) (6.0 0.0 0.0))")
     ("(command \"_.SCALE\" (li 0.0 0.0 6.0 8.0) \"\" o '(0.0 3.0 0.0)) (ln)" "((0.0 0.0 0.0) (4.5 6.0 0.0))")
     ("(command \"_.SCALE\" (ci 4.0) \"\" o '(0.0 3.0 0.0)) (ro (cdr (assoc 40 (entget (entlast)))))" "3.0")
     ("(command \"_.SCALE\" (li 0.0 0.0 0.0 30.0) (li 0.0 0.0 10.0 0.0) \"\" o '(0.0 3.0 0.0)) (ln)" "((0.0 0.0 0.0) (2.0 0.0 0.0))")
     ("(command \"_.SCALE\" (li 1.0 0.0 2.0 0.0) \"\" o '(0.0 0.0 2.0)) (ln)" "((4.0 0.0 0.0) (8.0 0.0 0.0))"))
   '(:autocad-2022 :bricscad-v27))
  ;; RETURN: the last factor, in BricsCAD the last distance
  (let ((source "(command \"_.SCALE\" (li 0.0 0.0 10.0 0.0) \"\" o '(0.0 3.0 0.0)) (command \"_.SCALE\" (li 0.0 0.0 10.0 0.0) \"\" o \"\") (cadr (ln))"))
    (%direct-gives `((,source "(6.0 0.0 0.0)")) '(:autocad-2022))
    (%direct-gives `((,source "(30.0 0.0 0.0)")) '(:bricscad-v27))))

(test words-of-snaps-are-no-commands
  ;; an open LINE that gets its input one by one
  (%direct-gives
   '(("(command \"_.LINE\") (command \"_none\") (command '(1.0 1.0 0.0)) (command \"_none\") (command '(2.0 2.0 0.0)) (command \"\") (ln)" "((1.0 1.0 0.0) (2.0 2.0 0.0))"))
   '(:autocad-2022 :bricscad-v27)))
