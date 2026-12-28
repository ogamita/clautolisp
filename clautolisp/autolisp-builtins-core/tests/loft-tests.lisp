;;;; loft-tests.lisp -- LOFT (probe-loft.lsp, 2026-12-27), and entities whose handle is the name of a command.

(in-package #:clautolisp.autolisp-builtins-core.tests)

(in-suite autolisp-builtins-core-suite)

(defparameter +loft+
  "(vl-load-com) (setvar \"CMDECHO\" 0) (setvar \"LOFTNORMALS\" 1)
(defun pl (z pts) (entmakex (append (list '(0 . \"LWPOLYLINE\") '(100 . \"AcDbEntity\") '(100 . \"AcDbPolyline\") (cons 90 (length pts)) '(70 . 1) (cons 38 z)) (mapcar '(lambda (p) (cons 10 p)) pts))))
(defun re (z a b w h) (pl z (list (list a b) (list (+ a w) b) (list (+ a w) (+ b h)) (list a (+ b h)))))
(defun ci (z a b r) (entmakex (list '(0 . \"CIRCLE\") (list 10 a b z) (cons 40 r))))
(defun li (z a b c d) (entmakex (list '(0 . \"LINE\") (list 10 a b z) (list 11 c d z))))
(defun all (/ e l) (setq e (entnext)) (while e (setq l (cons e l) e (entnext e))) (reverse l))
(defun lo (l) (apply 'command (cons \"_.LOFT\" l)) (while (/= 0 (logand 3 (getvar \"CMDACTIVE\"))) (command))
  (mapcar '(lambda (e / o) (setq o (vlax-ename->vla-object e)) (if (= \"3DSOLID\" (cdr (assoc 0 (entget e)))) (mapcar '(lambda (x) (fix (+ 0.5 (* 10 x)))) (cons (vla-get-volume o) (vlax-safearray->list (vlax-variant-value (vla-get-centroid o))))) (cdr (assoc 0 (entget e))))) (all)))"
  "LO runs LOFT and gives ten times the volume and the centroid of each solid, and the type of what else there is.")

(defun %loft-gives (cases)
  (loop for (source value) in cases
        do (loop for dialect in '(:autocad-2022 :bricscad-v25 :bricscad-v27)
                 for result = (%dialect-print dialect (format nil "~A (lo (list ~A))" +loft+ source))
                 do (is (equal value result) "~A under ~A: ~A, not ~A" source dialect result value))))

(test loft-through-outlines-with-flat-sides
  (%loft-gives
   '(("(re 0.0 0.0 0.0 10.0 6.0) (re 8.0 0.0 0.0 10.0 6.0) \"\" \"\"" "((4800 50 30 40))")
     ("(re 0.0 0.0 0.0 10.0 6.0) (re 8.0 2.0 1.0 5.0 3.0) \"\" \"_C\"" "((2800 48 28 31))")
     ("(re 8.0 2.0 1.0 5.0 3.0) (re 0.0 0.0 0.0 10.0 6.0) \"\" \"\"" "((2800 48 28 31))")
     ("(re 0.0 0.0 0.0 10.0 6.0) (re 8.0 2.0 1.0 4.0 5.0) \"\" \"\"" "((3120 46 32 33))")
     ;; wherever the outline begins, and whichever way it goes
     ("(re 0.0 0.0 0.0 10.0 6.0) (pl 8.0 '((10.0 0.0) (10.0 6.0) (0.0 6.0) (0.0 0.0))) \"\" \"\"" "((4800 50 30 40))")
     ("(re 0.0 0.0 0.0 10.0 6.0) (pl 8.0 '((0.0 0.0) (0.0 6.0) (10.0 6.0) (10.0 0.0))) \"\" \"\"" "((4800 50 30 40))")
     ("\"_MO\" \"_SO\" (pl 0.0 '((0.0 0.0) (10.0 0.0) (0.0 8.0))) (pl 5.0 '((1.0 1.0) (6.0 1.0) (1.0 5.0))) \"\" \"\"" "((1167 31 25 20))"))))

(test loft-through-circles
  (%loft-gives
   '(("(ci 0.0 0.0 0.0 5.0) (ci 8.0 0.0 0.0 5.0) \"\" \"\"" "((6283 0 0 40))")
     ("(ci 0.0 0.0 0.0 5.0) (ci 8.0 0.0 0.0 2.0) \"\" \"\"" "((3267 0 0 29))")
     ;; one beside the other
     ("(ci 0.0 0.0 0.0 5.0) (ci 8.0 3.0 0.0 5.0) \"\" \"\"" "((6283 15 0 40))")
     ("(ci 0.0 0.0 0.0 5.0) (ci 8.0 3.0 0.0 2.0) \"\" \"\"" "((3267 11 0 29))")
     ("(ci 0.0 0.0 0.0 5.0) (ci 5.0 0.0 0.0 5.0) (ci 10.0 0.0 0.0 5.0) \"\" \"\"" "((7854 0 0 50))"))))

(test loft-from-section-to-section
  (%loft-gives
   '(("(progn (setvar \"LOFTNORMALS\" 0) (re 0.0 0.0 0.0 10.0 6.0)) (re 5.0 2.0 1.0 5.0 3.0) (re 10.0 0.0 0.0 10.0 6.0) \"\" \"\"" "((3500 48 28 50))")
     ("(progn (setvar \"LOFTNORMALS\" 0) (ci 0.0 0.0 0.0 5.0)) (ci 5.0 0.0 0.0 3.0) (ci 10.0 0.0 0.0 5.0) \"\" \"\"" "((5131 0 0 50))")
     ;; one outline, or an open one with a closed one
     ("(re 0.0 0.0 0.0 10.0 6.0) \"\" \"\"" "(\"LWPOLYLINE\")")
     ("(re 0.0 0.0 0.0 10.0 6.0) (li 5.0 0.0 2.0 10.0 2.0) \"\" \"\"" "(\"LWPOLYLINE\" \"LINE\")"))))

(test loft-along-a-line
  (loop for dialect in '(:autocad-2022 :bricscad-v27)
        do (is (equal "(\"LINE\" (6283 0 0 40))"
                      (%dialect-print dialect (format nil "~A (setvar \"DELOBJ\" 1) (setq p (entmakex '((0 . \"LINE\") (10 0.0 0.0 0.0) (11 0.0 0.0 8.0)))) (lo (list (ci 0.0 0.0 0.0 5.0) (ci 8.0 0.0 0.0 5.0) \"\" \"_P\" p))" +loft+))))))

(test what-loft-does-not-make-stays-as-it-is
  (%loft-gives
   '(("(ci 0.0 0.0 0.0 5.0) (ci 5.0 0.0 0.0 3.0) (ci 10.0 0.0 0.0 5.0) \"\" \"\"" "(\"CIRCLE\" \"CIRCLE\" \"CIRCLE\")"))))

(test loft-from-a-rectangle-to-a-circle
  (%loft-gives '(("(re 0.0 -5.0 -5.0 10.0 10.0) (ci 8.0 0.0 0.0 3.0) \"\" \"\"" "((4861 0 0 32))"))))

(test an-entity-whose-handle-is-the-name-of-a-command
  "The handle 3D was taken for the command 3D when the entity came in a COMMAND of its own."
  (loop for dialect in '(:autocad-2022 :bricscad-v27)
        do (is (equal "(\"3D\" 1.0)"
                      (%dialect-print dialect "(setvar \"CMDECHO\" 0) (setq h \"\") (while (/= h \"3D\") (setq e (entmakex '((0 . \"POINT\") (10 0.0 0.0 0.0))) h (cdr (assoc 5 (entget e)))))
(command \"_.MOVE\") (command e) (command \"\") (command '(0.0 0.0 0.0)) (command '(1.0 0.0 0.0)) (list h (cadr (assoc 10 (entget e))))"))
               "~A" dialect)))

;;; --- surfaces -------------------------------------------------------------------------------------------------------------

(defparameter *lofted-sheet-prelude*
  "(defun ar (z r a b) (entmakex (list '(0 . \"ARC\") (list 10 0.0 0.0 z) (cons 40 r) (cons 50 a) (cons 51 b))))
   (defun cr (z r) (entmakex (list '(0 . \"CIRCLE\") (list 10 0.0 0.0 z) (cons 40 r))))
   (defun pz (l z c) (entmakex (append (list '(0 . \"LWPOLYLINE\") '(100 . \"AcDbEntity\") '(100 . \"AcDbPolyline\") (cons 90 (length l)) (cons 70 c) (cons 38 z)) (mapcar '(lambda (p) (cons 10 p)) l))))
   (defun low () (ln '(0.0 0.0 0.0) '(4.0 0.0 0.0))) (defun low-back () (ln '(4.0 0.0 0.0) '(0.0 0.0 0.0)))
   (defun high () (ln '(0.0 0.0 5.0) '(4.0 0.0 5.0))) (defun high-back () (ln '(4.0 0.0 5.0) '(0.0 0.0 5.0)))
   (defun lean () (ln '(3.0 0.0 5.0) '(-1.0 3.0 5.0)))
   (setq l1 '((0.0 0.0) (4.0 0.0) (4.0 3.0)) l2 '((0.0 0.0) (2.0 0.0) (2.0 1.5)) r1 '((0.0 0.0) (4.0 0.0) (4.0 3.0) (0.0 3.0)) r2 '((1.0 1.0) (3.0 1.0) (3.0 2.0) (1.0 2.0)))
   (defun small (k z) (sp (mapcar '(lambda (p) (list (* k (car p)) (* k (cadr p)) z)) hill) nil))
   (defun sheet (a b) (surf (list \"_.LOFT\" a b \"\" \"\")))
   (defun thick (a b) (run (list \"_.THICKEN\" (sheet a b) \"\" 0.5)))
   (defun vol () (list (list \"3DSOLID\" (rtos (vla-get-volume (vlax-ename->vla-object (entlast))) 2 4) 1.0))) ")

(defun %lofted-sheets-give (dialects &rest cases)
  (apply #'%spline-solids-give dialects (loop for (source expected) in cases collect (list (concatenate 'string *lofted-sheet-prelude* source) expected))))

(test surfaces-between-two-sections
  "Areas and lengths of edges as AREA of AutoCAD 2022 has them (probe-lofted-surfaces, console, 2026-12-28)."
  (%lofted-sheets-give '(:autocad-2022 :bricscad-v25)
   '("(sheet (low) (high)) (solids)" (("LOFTEDSURFACE" 20d0 18d0)))
   '("(sheet (low) (high-back)) (solids)" (("LOFTEDSURFACE" 20d0 18d0)))
   '("(sheet (ar 0.0 3.0 0.0 2.0) (ar 5.0 3.0 0.0 2.0)) (solids)" (("LOFTEDSURFACE" 30d0 22d0)))
   '("(sheet (ar 0.0 3.0 0.0 2.0) (ar 5.0 1.5 0.0 2.0)) (solids)" (("LOFTEDSURFACE" 23.4907d0 19.4403d0)))
   '("(sheet (ar 0.0 3.0 0.0 2.0) (ar 5.0 3.0 0.0 3.0)) (solids)" (("LOFTEDSURFACE" 36.6217d0 25.7684d0)))
   '("(sheet (ar 0.0 3.0 0.0 2.0) (lean)) (solids)" (("LOFTEDSURFACE" 27.1279d0 21.0136d0)))
   '("(sheet (small 1.0 0.0) (small 0.5 5.0)) (solids)" (("LOFTEDSURFACE" 68.6683d0 35.63d0)))
   '("(sheet (small 1.0 0.0) (ln '(0.0 0.0 5.0) '(10.0 0.0 5.0))) (solids)" (("LOFTEDSURFACE" 74.4173d0 35.7059d0)))
   '("(sheet (pz l1 0.0 0) (pz l2 5.0 0)) (solids)" (("LOFTEDSURFACE" 27.1166d0 26.4753d0)))
   ;; a line is cut where the corner of the other one is
   '("(sheet (pz l1 0.0 0) (ln '(0.0 0.0 5.0) '(4.0 3.0 5.0))) (solids)" (("LOFTEDSURFACE" 29.3831d0 27.5568d0)))
   '("(sheet (pz r1 0.0 1) (pz r2 5.0 1)) (solids)" (("LOFTEDSURFACE" 50.9902d0 40.7846d0)))
   '("(sheet (cr 0.0 3.0) (cr 5.0 1.5)) (solids)" (("LOFTEDSURFACE" 73.7982d0 28.2743d0)))
   '("(sheet (pz r1 0.0 1) (cr 5.0 1.5)) (solids)" (("LOFTEDSURFACE" 61.1322d0 46.1033d0)))))

(test the-front-of-a-surface-between-sections
  "Volumes of what THICKEN makes on the front, AutoCAD 2022."
  (%lofted-sheets-give '(:autocad-2022)
   '("(thick (ar 0.0 3.0 0.0 2.0) (ar 5.0 3.0 0.0 2.0)) (vol)" (("3DSOLID" 16.25d0 1d0)))
   '("(thick (ar 5.0 3.0 0.0 2.0) (ar 0.0 3.0 0.0 2.0)) (vol)" (("3DSOLID" 13.75d0 1d0)))
   '("(thick (cr 0.0 3.0) (cr 5.0 1.5)) (vol)" (("3DSOLID" 40.8261d0 1d0)))))

(test what-becomes-of-the-sections-of-a-surface
  (loop for (dialect kinds) in '((:autocad-2022 "(\"LINE\" \"LINE\" \"LOFTEDSURFACE\")") (:bricscad-v25 "(\"LOFTEDSURFACE\")"))
        do (is (equal kinds (%dialect-print dialect (format nil "(vl-load-com) (setvar \"CMDECHO\" 0) (setvar \"DELOBJ\" 1)
(setq a (entmakex '((0 . \"LINE\") (10 0.0 0.0 0.0) (11 4.0 0.0 0.0))) b (entmakex '((0 . \"LINE\") (10 0.0 0.0 5.0) (11 4.0 0.0 5.0))))
(command \"_.LOFT\" a b \"\" \"\") (setq e (entnext) l nil) (while e (setq l (cons (cdr (assoc 0 (entget e))) l) e (entnext e))) (reverse l)")))
               "~A" dialect)))

(test what-a-surface-of-loft-is-made-of
  "The groups, the properties and the moves of the surface between two lines, as BricsCAD V25 and AutoCAD 2022 have them."
  (loop for (dialect sections more) in '((:bricscad-v25 ("A80000000000001040AA4000" "0000000000003C2FD000000000000051000000000000001C4040000000000001440A4000") nil)
                                         (:autocad-2022 ("A80000000000001040AA4CCC" "0000000000003C2FD000000000000051000000000000001C4040000000000001440A4CCC") t))
        for text = (%activex-print dialect "(vl-load-com) (setvar \"CMDECHO\" 0) (setvar \"DIMZIN\" 0)
(defun mk () (command \"_.LOFT\" \"_MO\" \"_SU\" (entmakex '((0 . \"LINE\") (10 0.0 0.0 0.0) (11 4.0 0.0 0.0))) (entmakex '((0 . \"LINE\") (10 -1.0 1.0 5.0) (11 7.0 1.0 5.0))) \"\" \"\") (entlast))
(defun box (e / a b) (vla-getboundingbox (vlax-ename->vla-object e) 'a 'b) (mapcar '(lambda (x) (rtos x 2 2)) (append (vlax-safearray->list a) (vlax-safearray->list b))))
(defun of (c e) (mapcar 'cdr (vl-remove-if-not '(lambda (p) (= c (car p))) (entget e))))
(setq e (mk) v (vlax-ename->vla-object e) one (list (vla-get-objectname v) (vlax-get-property v 'NumCrossSections) (vlax-get-property v 'SurfaceNormals) (of 310 e) (box e)))
(vlax-put-property v 'UIsolineDensity 3) (vlax-put-property v 'SurfaceNormals 0) (vlax-put-property v 'StartDraftMagnitude 1.0)
(setq one (append one (list (list (of 71 e) (of 296 e) (of 43 e) (vlax-property-available-p v 'Periodic)))))
(command \"_.MIRROR\" e \"\" '(0.0 0.0 0.0) '(0.0 1.0 0.0) \"_N\")
(append one (list (box (entlast)) (length (of 310 (entlast))) (mapcar 'fix (of 40 (entlast)))))")
        for got = (let ((*read-eval* nil)) (read-from-string text))
        do (is (equal (list "AcDbLoftedSurface" 2 1 sections '("-1.00" "0.00" "0.00" "7.00" "1.00" "5.00") (list '(3) '(1) '(1.0) (and more 'clautolisp.autolisp-builtins-core.tests::t))
                            '("-7.00" "0.00" "0.00" "1.00" "1.00" "5.00") 2 '(-1 0 0 0 0 1 0 0 0 0 1 0 0 0 0 1))
                      got)
               "~A: ~A" dialect text)))

(test surfaces-of-loft-in-pieces-and-in-files
  (let ((again "(setq f (strcat (vl-filename-mktemp \"lofted\") \".dxf\")) (command \"_.DXFOUT\" f \"_V\" \"2010\" 16) (foreach e (all) (entdel e)) (command \"_.DXFIN\" f) (vl-file-delete f) (solids)"))
    (%lofted-sheets-give '(:autocad-2022 :bricscad-v25)
     '("(sheet (pz l1 0.0 0) (pz l2 5.0 0)) (apart)" (("REGION" 15d0 16.3852d0) ("REGION" 12.1166d0 15.4753d0)))
     (list (concatenate 'string "(sheet (small 1.0 0.0) (small 0.5 5.0)) " again) '(("LOFTEDSURFACE" 68.6683d0 35.63d0)))
     (list (concatenate 'string "(sheet (ar 0.0 3.0 0.0 2.0) (ar 5.0 3.0 0.0 3.0)) " again) '(("LOFTEDSURFACE" 36.6217d0 25.7684d0))))))

(test a-surface-of-loft-through-three-lines
  "With LOFTNORMALS 0 it goes straight from each to the next: two flat sides of 4 by the root of 8 and by the root of 13. The edge where they meet
counts once in the length, as AutoCAD has it for the sides of a polyline."
  (%lofted-sheets-give '(:autocad-2022 :bricscad-v25)
   '("(setvar \"LOFTNORMALS\" 0) (surf (list \"_.LOFT\" (low) (ln '(0.0 2.0 2.0) '(4.0 2.0 2.0)) (high) \"\" \"\")) (setvar \"LOFTNORMALS\" 1) (solids)" (("LOFTEDSURFACE" 25.7359d0 24.868d0)))))

(test surfaces-of-loft-cut-by-a-plane
  "The parts above and below 1, AutoCAD 2022 (console, 2026-12-28)."
  (flet ((cut (sheet above below) (list (concatenate 'string sheet " (slice (entlast) \"_XY\" '(50.0 50.0 1.0)) (solids)") (list (cons "SURFACE" above) (cons "SURFACE" below)))))
    (%lofted-sheets-give '(:autocad-2022)
     (cut "(sheet (ar 0.0 3.0 0.0 2.0) (lean))" '(21.2188d0 18.6749d0) '(5.9091d0 13.6668d0))
     (cut "(sheet (small 1.0 0.0) (small 0.5 5.0))" '(51.2724d0 31.6453d0) '(17.396d0 32.2556d0))
     (cut "(sheet (pz l1 0.0 0) (pz l2 5.0 0))" '(20.2471d0 22.5803d0) '(6.8695d0 16.4951d0))
     (cut "(sheet (cr 0.0 3.0) (cr 5.0 1.5))" '(55.1026d0 26.3894d0) '(18.6955d0 35.8142d0))
     (cut "(sheet (pz r1 0.0 1) (cr 5.0 1.5))" '(46.8542d0 40.4751d0) '(14.278d0 31.4432d0)))))
