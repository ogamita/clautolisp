;;;; solid-stretch-tests.lisp -- DMSTRETCH, TCONNECT and the commands that select solids by a side of one.
;;;; Measured in BricsCAD V25 and V27: probes/sunset/probe-more-commands-40.lsp and -41.lsp.

(in-package #:clautolisp.autolisp-builtins-core.tests)

(in-suite autolisp-builtins-core-suite)

(defparameter +stretch+
  "(defun ds (e toks) (command \"_.DMSTRETCH\" e \"\") (foreach k toks (command k)) (list (logand 3 (getvar \"CMDACTIVE\")) (vb)))
(defun wal (x y z a b c) (command \"_.BOX\" (list x y z) (list a b c)) (entlast))
(defun vo (e) (entupd e) (ro (vla-get-volume (vlax-ename->vla-object e))))
(defun vw (p) (command \"_.VPOINT\" p) (command \"_.ZOOM\" \"_W\" '(-12.0 -12.0 0.0) '(12.0 12.0 0.0)))
(defun solids () (setq all (list (wal 0.0 0.0 0.0 4.0 3.0 2.0) (wal 4.0 0.0 0.0 6.0 3.0 2.0) (wal 8.0 0.0 0.0 10.0 3.0 2.0) (wal 0.0 6.0 0.0 4.0 8.0 3.0) (wal 0.0 0.0 2.0 2.0 2.0 5.0))))
(defun sel (how / s i l) (if (setq s (ssget how)) (progn (setq i 0) (repeat (sslength s) (setq l (cons (length (member (ssname s i) (reverse all))) l) i (1+ i))))) (reverse l))
(defun pick (name p) (solids) (command name p) (list (sel \"_P\") (sel \"_I\")))
(defun tc (toks) (setvar \"SELECTIONMODES\" 2) (setq a (wal 0.0 0.0 0.0 4.0 1.0 2.0) b (wal 6.0 -2.0 0.0 7.0 5.0 2.0)) (vw '(1.0 -1.0 1.0)) (command \"_.TCONNECT\" '(4.5 0.0 1.5) \"\") (foreach k toks (command k)) (setvar \"SELECTIONMODES\" 0) (list (vo a) (vo b)))
"
  "DS: the command is over, and the volume and the box after DMSTRETCH. PICK: the numbers of the selected solids. TC: two volumes after TCONNECT.")

(defun %stretch-gives (cases)
  (%direct-gives (loop for (source value) in cases collect (list (concatenate 'string +stretch+ source) value)) '(:bricscad-v27)))

(test dmstretch-gives-a-part-another-length
  (%stretch-gives
   '(("(ds (bx) (list '(1.0 0.0 0.0) '(2.0 0.0 0.0) 4.0))" "(0 (42.0 (0.0 0.0 0.0) (7.0 3.0 2.0)))")
     ("(ds (bx) (list '(1.0 0.0 0.0) '(3.0 0.0 0.0) 2.0))" "(0 (24.0 (0.0 0.0 0.0) (4.0 3.0 2.0)))")
     ("(ds (bx) (list '(1.0 0.0 0.0) '(3.0 0.0 0.0) -1.0))" "(0 (18.0 (0.0 0.0 0.0) (3.0 3.0 2.0)))")
     ("(ds (bx) (list '(1.0 0.0 0.0) '(3.0 0.0 0.0) '(5.0 0.0 0.0)))" "(0 (36.0 (0.0 0.0 0.0) (6.0 3.0 2.0)))")
     ("(ds (bx) (list '(1.0 0.0 0.0) '(2.0 0.0 0.0) 0.0))" "(0 (24.0 (0.0 0.0 0.0) (4.0 3.0 2.0)))")
     ("(ds (bx) (list '(1.0 0.0 0.0) '(2.0 0.0 0.0) \"\"))" "(0 (24.0 (0.0 0.0 0.0) (4.0 3.0 2.0)))")
     ("(ds (bx) (list '(5.0 0.0 0.0) '(6.0 0.0 0.0) 3.0))" "(0 (24.0 (0.0 0.0 0.0) (4.0 3.0 2.0)))")
     ;; the other side stays
     ("(ds (bx) (list '(1.0 0.0 0.0) '(2.0 0.0 0.0) \"_S\" 4.0))" "(0 (42.0 (-3.0 0.0 0.0) (4.0 3.0 2.0)))")
     ("(ds (bx) (list '(2.0 0.0 0.0) '(1.0 0.0 0.0) 4.0))" "(0 (42.0 (-3.0 0.0 0.0) (4.0 3.0 2.0)))")
     ("(ds (bx) (list '(1.0 0.0 0.0) '(2.0 0.0 0.0) \"_C\" \"_G1\" 4.0))" "(0 (42.0 (0.0 0.0 0.0) (7.0 3.0 2.0)))")
     ;; across no side
     ("(ds (bx) (list '(0.0 0.0 0.0) '(4.0 3.0 0.0) 2.0))" "(0 (9.6 (-0.86 -1.15 0.0) (2.46 2.35 2.0)))")
     ("(ds (bx) (list '(1.0 0.0 0.0) '(2.0 1.0 0.0) 3.0))" "(0 (32.97 (0.0 0.0 0.0) (5.12 4.12 2.0)))")
     ;; a slope gets an edge
     ("(ds (wd) (list '(1.0 0.0 0.0) '(3.0 0.0 0.0) 5.0))" "(0 (21.0 (0.0 0.0 0.0) (7.0 3.0 2.0)))")
     ("(ds (wd) (list '(1.0 0.0 0.0) '(3.0 0.0 0.0) \"_S\" 5.0))" "(0 (21.0 (-3.0 0.0 0.0) (4.0 3.0 2.0)))")
     ;; along a cylinder and across it
     ("(command \"_.CYLINDER\" o 2.0 3.0) (car (cadr (ds (entlast) (list '(0.0 0.0 1.0) '(0.0 0.0 2.0) 4.0))))" "75.4")
     ("(command \"_.CYLINDER\" o 2.0 3.0) (ds (entlast) (list '(-1.0 0.0 0.0) '(1.0 0.0 0.0) 3.0))" "(0 (49.18 (-2.0 -2.0 0.0) (3.0 2.0 3.0)))"))))

(test solids-selected-by-a-side
  (%stretch-gives
   '(("(pick \"_.SELECTALIGNEDSOLIDS\" '(3.0 2.5 2.0))" "((2 3 5 1) (2 3 5 1))")
     ("(pick \"_.SELECTALIGNEDFACES\" '(9.0 1.0 2.0))" "((1 2 5 3) (1 2 5 3))")
     ("(pick \"_.SELECTCONNECTEDSOLIDS\" '(3.0 2.5 2.0))" "((5 1) (5 1))")
     ("(length (car (pick \"_.SELECTCONNECTEDFACES\" '(9.0 1.0 2.0))))" "0")
     ("(vw '(-1.0 -1.0 1.0)) (pick \"_.SELECTALIGNEDSOLIDS\" '(5.0 -0.5 1.5))" "((1 3 5 2) (1 3 5 2))")
     ("(vw '(1.0 -1.0 1.0)) (setvar \"SELECTIONMODES\" 2) (solids) (command \"_.DMSELECTEDGES\" '(3.5 -0.5 1.5) \"\") (setvar \"SELECTIONMODES\" 0) (list (sel \"_P\") (logand 3 (getvar \"CMDACTIVE\")))" "((1) 0)"))))

(test tconnect-brings-a-side-to-another-one
  (%stretch-gives
   '(("(tc '(\"\"))" "(12.0 14.0)")
     ("(tc '(\"_C\"))" "(12.0 14.0)")
     ;; the side behind: what both have goes from the other solid
     ("(tc '((7.5 0.0 1.5)))" "(14.0 12.0)")
     ("(setvar \"KEEPCONNECTIONS\" 0) (tc '((7.5 0.0 1.5)))" "(14.0 14.0)")
     ("(setq a (wal 0.0 0.0 0.0 4.0 1.0 2.0) b (wal 6.0 -2.0 0.0 7.0 5.0 2.0)) (command \"_.TCONNECT\" a \"\") (list (logand 3 (getvar \"CMDACTIVE\")) (vo a) (vo b))" "(0 8.0 14.0)"))))
