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

(defun %twists-give (&rest cases)
  "Each case: the solid, the two points of the axis and the options of DMTWIST before the angle of 60 degrees; its volume, its centroid, and the largest corner of its box."
  (loop for (solid axis options . expected) in cases
        do (let* ((*read-default-float-format* 'double-float)
                  (text (%dialect-print
                         :bricscad-v25
                         (format nil "(vl-load-com) (setvar \"DIMZIN\" 0)
 (defun box (x0 y0 x1 y1 h) (command \"_.BOX\" (list x0 y0 0.0) (list x1 y1 h)) (entlast))
 (setq e ~A) (apply 'command (append (list \"_.DMTWIST\" e \"\") '~A (list '(10.0 0.0 0.0)) '~A (list 60.0)))
 (setq o (vlax-ename->vla-object (entlast))) (vla-getboundingbox o 'p 'q)
 (mapcar '(lambda (x) (rtos x 2 6)) (append (if (= \"3DSOLID\" (cdr (assoc 0 (entget (entlast))))) (cons (vla-get-volume o) (vlax-get o 'Centroid))) (vlax-safearray->list q)))"
                                 solid axis options)))
                  (got (mapcar #'read-from-string (read-from-string text))))
             (is (and (= (length got) (length expected)) (every (lambda (one other) (< (abs (- one other)) 6d-4)) got expected)) "~A ~A ~A: ~A" solid axis options text))))

(test solids-that-are-twisted
  ;; probe-dmtwist.lsp and -2.lsp, BricsCAD V25
  (%twists-give
   '("(box 2.0 -0.5 4.0 0.5 6.0)" "((0.0 0.0 0.0) (0.0 0.0 6.0))" "nil" 12d0 2.481d0 1.4324d0 3d0 4.0311d0 3.7141d0 6d0)
   '("(box 2.0 -0.5 4.0 0.5 6.0)" "((0.0 0.0 6.0) (0.0 0.0 0.0))" "nil" 12d0 2.481d0 -1.4324d0 3d0 4.0311d0 0.5d0 6d0)
   '("(box 2.0 -0.5 4.0 0.5 6.0)" "((0.0 0.0 2.0) (0.0 0.0 4.0))" "nil" 12d0 2.327d0 1.3435d0 3d0 4.0311d0 3.7141d0 6d0)
   '("(box 2.0 -0.5 4.0 0.5 6.0)" "((0.0 0.0 1.0) (0.0 0.0 5.0))" "(\"_C\" \"_G0\")" 12d0 2.404d0 1.3879d0 3d0 4.0311d0 3.7141d0 6d0)
   '("(box 2.0 -0.5 4.0 0.5 6.0)" "((0.0 0.0 1.0) (0.0 0.0 5.0))" "(\"_C\" \"_G1\")" 12d0 2.3687d0 1.3676d0 3d0 4.0311d0 3.7141d0 6d0)
   '("(box 2.0 -0.5 4.0 0.5 6.0)" "((0.0 0.0 1.0) (0.0 0.0 5.0))" "(\"_C\" \"_G2\")" 12d0 2.3499d0 1.3567d0 3d0 4.0311d0 3.7141d0 6d0)
   '("(box 2.0 -0.5 4.0 0.5 6.0)" "((0.0 0.0 0.0) (3.0 0.0 0.0))" "nil" 12d0 3d0 -2.4423d0 1.7093d0 4d0 0.383d0 4.9177d0)
   '("(progn (command \"_.CONE\" '(3.0 0.0 0.0) 1.0 6.0) (entlast))" "((0.0 0.0 0.0) (0.0 0.0 6.0))" "nil" 6.2832d0 2.8398d0 0.7572d0 1.5d0 4d0 2.5981d0 6d0)
   '("(progn (setq a (box 2.0 -1.0 4.0 1.0 6.0) b (box 2.5 -3.0 3.5 3.0 2.0)) (command \"_.MOVE\" b \"\" '(0.0 0.0 0.0) '(0.0 0.0 2.0)) (command \"_.SUBTRACT\" a \"\" b \"\") a)"
     "((0.0 0.0 0.0) (0.0 0.0 6.0))" "nil" 20d0 2.4602d0 1.4204d0 3d0 4.1231d0 3.9641d0 6d0)
   ;; a surface
   '("(progn (command \"_.EXTRUDE\" \"_MO\" \"_SU\" (entmakex '((0 . \"LINE\") (10 2.0 0.0 0.0) (11 4.0 0.0 0.0))) \"\" 6.0) (entlast))" "((0.0 0.0 0.0) (0.0 0.0 6.0))" "nil"
     4d0 3.4641d0 6d0)
   ;; not done: V25 turns a ball too, to (2.5902 1.4954 3.0)
   '("(progn (command \"_.SPHERE\" '(3.0 0.0 3.0) 1.0) (entlast))" "((0.0 0.0 0.0) (0.0 0.0 6.0))" "nil" 4.1888d0 3d0 0d0 3d0 4d0 1d0 4d0)))

(test how-far-a-smooth-twist-goes
  ;; the middle of a section tells the angle: probe-dmtwist.lsp
  (loop for (word . angles) in '(("_G1" 0.0d0 2.5781d0 30.0d0 57.4219d0) ("_G2" 0.0d0 0.9631d0 30.0d0 59.0369d0))
        do (let* ((*read-default-float-format* 'double-float)
                  (text (%dialect-print
                         :bricscad-v25
                         (format nil "(vl-load-com) (setvar \"DIMZIN\" 0) (command \"_.BOX\" '(2.0 -0.5 0.0) '(4.0 0.5 6.0)) (setq e (entlast))
 (command \"_.DMTWIST\" e \"\" '(0.0 0.0 1.0) '(0.0 0.0 5.0) '(10.0 0.0 0.0) \"_C\" ~S 60.0)
 (mapcar '(lambda (z / c) (command \"_.SECTION\" e \"\" \"_XY\" (list 30.0 30.0 z)) (setq c (vlax-get (vlax-ename->vla-object (entlast)) 'Centroid)) (rtos (/ (* 180.0 (atan (cadr c) (car c))) pi) 2 6))
         '(0.5 1.5 3.0 4.5))" word))))
             (is (every (lambda (one other) (< (abs (- (read-from-string one) other)) 2d-3)) (read-from-string text) angles) "~A ~A" word text))))

(test which-way-the-base-of-a-pyramid-is
  ;; probe-pyramid-turned.lsp and -2.lsp: the volume, and the largest corner of the box
  (loop for (dialect . cases) in '((:autocad-2022
                                    ("(list \"_S\" \"5\" c 2.0 3.0)" 14.5309d0 5.0d0 3.3511d0 3d0)
                                    ("(list c \"_I\" 2.0 3.0)" 9.5106d0 5d0 2.9021d0 3d0)
                                    ("(list c 2.0 3.0)" 9.5106d0 5d0 2.9021d0 3d0)
                                    ("(list c \"_I\" 2.0 -3.0)" 9.5106d0 5d0 2.9021d0 0d0)
                                    ("(list \"_S\" \"4\" c \"_I\" 2.0 3.0)" 8d0 5d0 3d0 3d0))
                                   (:bricscad-v25
                                    ("(list \"_S\" \"5\" '(5.0 5.0 2.0) 2.0 3.0)" 8.8061d0 6.9008d0 6.9008d0 5d0)
                                    ("(list c 2.0 3.0)" 9.5106d0 4.9067d0 2.6269d0 3d0)
                                    ("(list c \"_C\" 2.0 \"_T\" 1.0 3.0)" 27.5987d0 5.3453d0 3.4721d0 3d0)
                                    ("(list c 2.0 -3.0)" 9.5106d0 4.9067d0 2.6269d0 0d0)
                                    ("(list \"_S\" \"4\" c \"_C\" 2.0 3.0)" 16d0 5.5298d0 3.5298d0 3d0)))
        do (let* ((*read-default-float-format* 'double-float)
                  (text (%dialect-print dialect (format nil "(vl-load-com) (setvar \"DIMZIN\" 0) (setq c '(3.0 1.0 0.0))
 (defun py (toks) (apply 'command (cons \"_.PYRAMID\" toks)) (setq o (vlax-ename->vla-object (entlast))) (vla-getboundingbox o 'p 'q)
   (mapcar '(lambda (x) (rtos x 2 6)) (cons (vla-get-volume o) (vlax-safearray->list q))))
 (list ~{(py ~A)~})" (mapcar #'first cases)))))
             (loop for got in (read-from-string text) for (source . expected) in cases
                   do (is (every (lambda (one other) (< (abs (- (read-from-string one) other)) 2d-4)) got expected) "~A ~A: ~A" dialect source got)))))

(defun %bent-solids-give (dialect prelude &rest cases)
  "Each case (SOURCE VOLUME X Y Z . BOX): what makes a solid, its volume, its centroid and the largest corner of its box."
  (let* ((*read-default-float-format* 'double-float)
         (text (%dialect-print dialect (format nil "(vl-load-com) (setvar \"DIMZIN\" 0) (setvar \"DELOBJ\" 1) (setq pi2 (* 2.0 pi) y0 '(0.0 0.0 0.0) y1 '(0.0 5.0 0.0)) ~A
 (defun now ( / o r) (setq o (vlax-ename->vla-object (entlast)) r (list 0.0)) (if (= \"3DSOLID\" (cdr (assoc 0 (entget (entlast)))))
   (progn (vla-getboundingbox o 'p 'q) (setq r (append (list (vla-get-volume o)) (vlax-get o 'Centroid) (vlax-safearray->list q))))) (mapcar '(lambda (x) (rtos x 2 6)) r))
 (list ~{(progn ~A (now))~})" prelude (mapcar #'first cases)))))
    (loop for got in (read-from-string text) for (source . expected) in cases
          do (is (and (= (length got) (length expected)) (every (lambda (one other) (< (abs (- (read-from-string one) other)) (* 1d-4 (max 1 (abs other))))) got expected))
                 "~A: ~A" source got))))

(defparameter *ellipse-prelude*
  "(defun ell (c m r from to) (entmakex (list '(0 . \"ELLIPSE\") '(100 . \"AcDbEntity\") '(100 . \"AcDbEllipse\") (cons 10 c) (cons 11 m) '(210 0.0 0.0 1.0) (cons 40 r) (cons 41 from) (cons 42 to))))
 (defun lin (a b) (entmakex (list '(0 . \"LINE\") (cons 10 a) (cons 11 b))))
 (defun part (from to / e) (setq e (ell '(3.0 0.0 0.0) '(0.0 2.0 0.0) 0.5 from to)) (command \"_.REGION\" e (lin (vlax-curve-getstartpoint e) (vlax-curve-getendpoint e)) \"\") (entlast))
 (defun go (e cmd toks) (apply 'command (append (list cmd \"_MO\" \"_SO\" e \"\") toks))) (defun e1 () (ell '(3.0 0.0 0.0) '(0.0 2.0 0.0) 0.5 0.0 pi2))")

(test solids-of-ellipses
  ;; probe-solids-of-ellipses.lsp, AutoCAD 2022
  (%bent-solids-give
   :autocad-2022 *ellipse-prelude*
   '("(go (e1) \"_.REVOLVE\" (list y0 y1 360.0))" 118.435d0 0d0 0d0 0d0 4d0 2d0 4d0)
   '("(go (e1) \"_.REVOLVE\" (list y0 y1 90.0))" 29.6088d0 1.9629d0 0d0 -1.9629d0 4d0 2d0 0d0)
   '("(go (ell '(3.0 0.0 0.0) '(1.0 1.0 0.0) 0.5 0.0 pi2) \"_.REVOLVE\" (list y0 y1 360.0))" 59.2176d0 0d0 0.0625d0 0d0 4.118d0 1.118d0 4.118d0)
   '("(go (part 0.5 2.0) \"_.REVOLVE\" (list y0 y1 200.0))" 3.8634d0 -0.2164d0 0.5548d0 -1.2274d0 2.5206d0 1.7552d0 0.8621d0)
   '("(go (part 0.0 pi) \"_.REVOLVE\" (list '(3.0 0.0 0.0) '(3.0 5.0 0.0) 360.0))" 8.3776d0 3d0 0d0 0d0 4d0 2d0 1d0)
   '("(go (e1) \"_.EXTRUDE\" (list \"_D\" '(0.0 0.0 0.0) '(2.0 1.0 4.0)))" 25.1327d0 4d0 0.5d0 2d0 6d0 3d0 4d0)
   '("(go (part 0.5 2.0) \"_.EXTRUDE\" (list \"_D\" '(0.0 0.0 0.0) '(2.0 1.0 4.0)))" 2.01d0 3.2025d0 1.03d0 2d0 4.5206d0 2.7552d0 4d0)
   '("(go (e1) \"_.EXTRUDE\" (list \"_T\" 5.0 4.0))" 18.8647d0 3d0 0d0 1.7876d0 4d0 2d0 4d0)))

(test dmstretch-of-solids-with-bent-sides
  ;; probe-dmstretch-bent.lsp to -5.lsp, BricsCAD V25; the ball upward, which V25 leaves, is 7/4 of itself
  (%bent-solids-give
   :bricscad-v25 "(defun ds (a b l) (command \"_.DMSTRETCH\" (entlast) \"\" a b l \"\")) (defun cone () (command \"_.CONE\" '(3.0 1.0 0.0) 1.0 \"_T\" 0.5 4.0))"
   '("(command \"_.SPLINE\" '(2.0 0.0 0.0) '(4.0 -1.0 0.0) '(6.0 1.0 0.0) '(4.0 3.0 0.0) \"_C\") (command \"_.EXTRUDE\" \"_MO\" \"_SO\" (entlast) \"\" 4.0) (ds '(0.0 0.0 1.5) '(0.0 0.0 2.5) 3.0)"
     75.143d0 3.948d0 0.929d0 3d0 6.0004d0 3.0009d0 6d0)
   ;; the planes touch the smaller circle
   '("(cone) (ds '(2.5 -9.0 0.0) '(3.5 -9.0 0.0) 3.0)" 18.303d0 4d0 1d0 1.6665d0 6d0 2d0 4d0)
   '("(command \"_.SPHERE\" '(3.0 1.0 2.0) 1.5) (ds '(2.5 -9.0 0.0) '(3.5 -9.0 0.0) 3.0)" 27.7507d0 4d0 1d0 2d0 6.5d0 2.5d0 3.5d0)
   '("(command \"_.SPHERE\" '(3.0 1.0 2.0) 1.5) (ds '(0.0 0.0 0.0) '(0.0 0.0 4.0) 7.0)" 24.7401d0 3d0 1d0 3.5d0 4.5d0 2.5d0 6.125d0)
   ;; the parts by integration
   '("(cone) (command \"_.SLICE\" (entlast) \"\" \"_YZ\" '(2.5 0.0 0.0) '(0.0 0.0 0.0))" 0.9221117d0 2.3518871d0 1d0 1.0996906d0 2.5d0 1.8660254d0 4d0)))
