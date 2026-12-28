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
  ;; the option Guides, and no guide (probe-loft-without-guides.lsp): BricsCAD goes on
  (loop for (dialect value) in '((:autocad-2022 "(\"CIRCLE\" \"CIRCLE\")") (:bricscad-v25 "((2566 0 0 21))"))
        do (is (equal value (%dialect-print dialect (format nil "~A (lo (list (ci 0.0 0.0 0.0 5.0) (ci 5.0 0.0 0.0 3.0) \"\" \"_G\" \"\"))" +loft+))) "~A" dialect)))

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

;;; LOFT through three sections and more, and with LOFTNORMALS over 1: probes/sunset/probe-smooth-lofts.lsp and probe-smooth-lofts-2.lsp. The
;;; numbers are those of the console of AutoCAD 2022 (2026-12-28), and BricsCAD V25's volumes where they are said to be.

(defparameter *smooth-loft-prelude*
  "(defun cz (x y z r) (entmakex (list '(0 . \"CIRCLE\") (list 10 x y z) (cons 40 r))))
   (defun az (x y z r a b) (entmakex (list '(0 . \"ARC\") (list 10 x y z) (cons 40 r) (cons 50 a) (cons 51 b))))
   (defun ring (l z / n i k) (setq l (append l (list (car l) (cadr l) (caddr l))) n (length l) i (float n) k nil)
     (repeat (+ n 4) (setq k (cons i k) i (- i 1.0)))
     (entmakex (append (list '(0 . \"SPLINE\") '(100 . \"AcDbEntity\") '(100 . \"AcDbSpline\") '(210 0.0 0.0 1.0) '(70 . 11) '(71 . 3) (cons 72 (+ n 4)) (cons 73 n) '(74 . 0))
       (mapcar '(lambda (x) (cons 40 x)) k) (mapcar '(lambda (p) (list 10 (car p) (cadr p) z)) l))))
   (defun rounded (x y x2 y2 r z) (entmakex (append (list '(0 . \"LWPOLYLINE\") '(100 . \"AcDbEntity\") '(100 . \"AcDbPolyline\") '(90 . 8) '(70 . 1) (cons 38 z))
     (apply 'append (mapcar '(lambda (p b) (list (cons 10 p) (cons 42 b))) (list (list (+ x r) y) (list (- x2 r) y) (list x2 (+ y r)) (list x2 (- y2 r)) (list (- x2 r) y2) (list (+ x r) y2) (list x (- y2 r)) (list x (+ y r)))
       '(0.0 0.414213562373095 0.0 0.414213562373095 0.0 0.414213562373095 0.0 0.414213562373095))))))
   (defun smooth (mode normals l) (setvar \"LOFTNORMALS\" normals) (setvar \"DELOBJ\" 0) (run (append (list \"_.LOFT\" \"_MO\" mode) l (list \"\" \"\"))) (setvar \"LOFTNORMALS\" 1) (entlast)) ")

(defun %smooth-lofts-give (dialects &rest cases)
  (apply #'%lofted-sheets-give dialects (loop for (source expected) in cases collect (list (concatenate 'string *smooth-loft-prelude* source) expected))))

(test surfaces-through-several-sections
  (%smooth-lofts-give '(:autocad-2022 :bricscad-v25)
   '("(smooth \"_SU\" 1 (list (ln '(0.0 0.0 0.0) '(4.0 0.0 0.0)) (ln '(0.0 2.0 2.0) '(4.0 3.0 2.5)) (ln '(0.0 0.0 5.0) '(5.0 0.0 5.5)))) (solids)" (("LOFTEDSURFACE" 32.5964d0 24.3951d0)))
   '("(smooth \"_SU\" 1 (list (ln '(0.0 0.0 0.0) '(4.0 0.0 0.0)) (ln '(0.0 2.0 2.0) '(4.0 2.0 2.0)) (ln '(0.0 0.0 5.0) '(4.0 0.0 5.0)) (ln '(0.0 3.0 6.0) '(4.0 3.0 6.0)) (ln '(0.0 1.0 9.0) '(4.0 1.0 9.0)))) (solids)" (("LOFTEDSURFACE" 54.8082d0 35.4041d0)))
   '("(smooth \"_SU\" 1 (list (ln '(0.0 0.0 0.0) '(4.0 0.0 0.0)) (ln '(0.0 2.0 2.0) '(4.0 3.0 2.5)) (ln '(0.0 0.0 5.0) '(5.0 0.0 5.5)) (ln '(0.0 3.0 6.0) '(4.0 9.0 9.0)))) (solids)" (("LOFTEDSURFACE" 67.8041d0 40.9651d0)))
   '("(smooth \"_SU\" 1 (list (az 0.0 0.0 0.0 3.0 0.0 2.0) (az 1.0 0.0 2.0 2.0 0.0 2.0) (az 0.0 1.0 6.0 4.0 0.5 2.0))) (solids)" (("LOFTEDSURFACE" 31.97d0 27.5163d0)))
   '("(smooth \"_SU\" 1 (list (pz '((0.0 0.0) (4.0 0.0) (4.0 3.0)) 0.0 0) (pz '((0.0 1.0) (2.0 0.0) (3.0 3.0)) 2.0 0) (pz '((0.0 0.0) (4.0 0.0) (5.0 2.0)) 6.0 0))) (solids)" (("LOFTEDSURFACE" 37.7221d0 34.4439d0)))
   '("(smooth \"_SU\" 1 (list (small 1.0 0.0) (small 0.5 3.0) (small 0.8 8.0))) (solids)" (("LOFTEDSURFACE" 98.1079d0 48.5157d0)))
   '("(smooth \"_SU\" 1 (list (ln '(0.0 0.0 0.0) '(10.0 0.0 0.0)) (az 5.0 0.0 3.0 4.0 0.0 3.0) (small 0.8 8.0))) (solids)" (("LOFTEDSURFACE" 109.1367d0 39.3035d0)))
   '("(smooth \"_SU\" 1 (list (ln '(0.0 0.0 0.0) '(4.0 0.0 0.0)) (ln '(4.0 2.0 2.0) '(0.0 2.0 2.0)) (ln '(0.0 0.0 5.0) '(4.0 0.0 5.0)))) (solids)" (("LOFTEDSURFACE" 26.8691d0 21.4346d0))))
  (%smooth-lofts-give '(:autocad-2022)
   '("(smooth \"_SU\" 1 (list (ln '(0.0 0.0 0.0) '(4.0 0.0 0.0)) (ln '(0.0 2.0 2.0) '(4.0 3.0 2.5)) (ln '(0.0 0.0 5.0) '(5.0 0.0 5.5)) (ln '(0.0 3.0 6.0) '(4.0 9.0 9.0)))) (slice (entlast) \"_XY\" '(50.0 50.0 1.0)) (solids)" (("SURFACE" 60.0914d0 37.0005d0) ("SURFACE" 7.7127d0 11.8057d0)))
   '("(smooth \"_SU\" 1 (list (pz '((0.0 0.0) (4.0 0.0) (4.0 3.0)) 0.0 0) (pz '((0.0 1.0) (2.0 0.0) (3.0 3.0)) 2.0 0) (pz '((0.0 0.0) (4.0 0.0) (5.0 2.0)) 6.0 0))) (slice (entlast) \"_XY\" '(50.0 50.0 1.0)) (solids)" (("SURFACE" 29.8577d0 29.2579d0) ("SURFACE" 7.8644d0 16.9536d0)))
   '("(smooth \"_SU\" 1 (list (small 1.0 0.0) (small 0.5 3.0) (small 0.8 8.0))) (slice (entlast) \"_XY\" '(50.0 50.0 1.0)) (solids)" (("SURFACE" 73.5258d0 40.3363d0) ("SURFACE" 24.5821d0 31.0403d0)))))

(test solids-through-several-sections
  (%smooth-lofts-give '(:autocad-2022 :bricscad-v25)
   '("(smooth \"_SO\" 1 (list (cz 0.0 0.0 0.0 5.0) (cz 1.0 0.5 3.0 3.0) (cz 0.0 1.0 10.0 4.0))) (solids)" (("3DSOLID" 341.0238d0 357.9096d0)))
   '("(smooth \"_SO\" 1 (list (cz 0.0 0.0 0.0 5.0) (cz 1.0 0.5 3.0 3.0) (cz 0.0 1.0 10.0 4.0) (cz 0.0 0.0 12.0 2.0))) (solids)" (("3DSOLID" 491.6238d0 401.7018d0)))
   '("(smooth \"_SO\" 1 (list (pz '((0.0 0.0) (10.0 0.0) (10.0 6.0) (0.0 6.0)) 0.0 1) (pz '((2.0 1.0) (7.0 1.0) (7.0 4.0) (2.0 4.0)) 4.0 1) (pz '((1.0 0.0) (9.0 0.0) (9.0 6.0) (1.0 6.0)) 10.0 1) (pz '((0.0 0.0) (4.0 0.0) (4.0 3.0) (0.0 3.0)) 12.0 1))) (solids)" (("3DSOLID" 367.0523d0 384.4693d0)))
   '("(smooth \"_SO\" 1 (list (cz 0.0 0.0 0.0 5.0) (pz '((-2.0 -2.0) (2.0 -2.0) (2.0 2.0) (-2.0 2.0)) 4.0 1) (cz 0.0 0.0 10.0 3.0))) (solids)" (("3DSOLID" 246.2914d0 310.5827d0)))
   '("(smooth \"_SO\" 1 (list (pz '((0.0 0.0) (10.0 0.0) (10.0 6.0) (0.0 6.0)) 0.0 1) (pz '((7.0 1.0) (2.0 1.0) (2.0 4.0) (7.0 4.0)) 4.0 1) (pz '((1.0 0.0) (9.0 0.0) (9.0 6.0) (1.0 6.0)) 10.0 1))) (solids)" (("3DSOLID" 254.3048d0 330.7706d0)))
   '("(smooth \"_SO\" 1 (list (cz 0.0 0.0 0.0 5.0) (cz 0.0 0.0 5.0 3.0) (cz 0.0 0.0 10.0 5.0))) (solids)" (("3DSOLID" 433.5398d0 413.2764d0)))
   '("(smooth \"_SO\" 1 (list (cz 0.0 0.0 0.0 3.0) (ring '((3.0 0.0) (2.0 2.0) (0.0 2.5) (-2.0 1.5) (-3.0 -0.5) (-1.0 -2.5) (1.5 -2.0)) 4.0) (cz 0.0 0.0 9.0 2.0))) (solids)" (("3DSOLID" 161.6174d0 176.6161d0)))
   '("(smooth \"_SO\" 1 (list (ring '((3.0 0.0) (2.0 2.0) (0.0 2.5) (-2.0 1.5) (-3.0 -0.5) (-1.0 -2.5) (1.5 -2.0)) 0.0) (cz 0.0 1.0 4.0 2.0) (ring '((-2.0 1.5) (-3.0 -0.5) (-1.0 -2.5) (1.5 -2.0) (3.0 0.0) (2.0 2.0) (0.0 2.5)) 9.0))) (solids)" (("3DSOLID" 127.3301d0 157.8598d0)))))

(test lofts-between-outlines-with-other-numbers-of-corners
  (%smooth-lofts-give '(:autocad-2022)
   '("(smooth \"_SO\" 1 (list (pz '((0.0 0.0) (6.0 0.0) (3.0 5.0)) 0.0 1) (pz '((0.0 0.0) (6.0 0.0) (6.0 4.0) (0.0 4.0)) 5.0 1))) (solids)" (("3DSOLID" 95.5d0 132.1984d0)))
   '("(smooth \"_SO\" 1 (list (pz '((0.0 0.0) (10.0 0.0) (0.0 8.0)) 0.0 1) (pz '((1.0 1.0) (6.0 1.0) (6.0 4.0) (1.0 4.0)) 5.0 1))) (solids)" (("3DSOLID" 134.8958d0 173.4696d0)))
   '("(smooth \"_SO\" 1 (list (pz '((0.0 0.0) (6.0 0.0) (8.0 4.0) (3.0 7.0) (-1.0 4.0)) 0.0 1) (pz '((1.0 1.0) (6.0 1.0) (6.0 4.0) (1.0 4.0)) 5.0 1))) (solids)" (("3DSOLID" 139.1667d0 165.0698d0)))
   '("(smooth \"_SO\" 1 (list (pz '((0.0 0.0) (10.0 0.0) (0.0 8.0)) 0.0 1) (pz '((0.0 0.0) (6.0 0.0) (8.0 4.0) (3.0 7.0) (-1.0 4.0)) 5.0 1))) (solids)" (("3DSOLID" 211.2d0 222.2828d0)))
   '("(smooth \"_SO\" 1 (list (pz '((0.0 0.0) (10.0 0.0) (0.0 8.0)) 0.0 1) (pz '((1.0 0.0) (4.0 0.0) (6.0 3.0) (4.0 6.0) (1.0 6.0) (-1.0 3.0)) 5.0 1))) (solids)" (("3DSOLID" 178.7847d0 197.4052d0)))
   '("(smooth \"_SO\" 1 (list (pz '((1.0 1.0) (6.0 1.0) (6.0 4.0) (1.0 4.0)) 0.0 1) (pz '((1.0 0.0) (4.0 0.0) (6.0 3.0) (4.0 6.0) (1.0 6.0) (-1.0 3.0)) 5.0 1))) (solids)" (("3DSOLID" 112.5d0 137.8125d0)))
   '("(smooth \"_SO\" 1 (list (pz '((0.0 0.0) (10.0 0.0) (0.0 8.0)) 0.0 1) (pz '((1.0 1.0) (6.0 1.0) (6.0 4.0) (1.0 4.0)) 5.0 1) (pz '((0.0 0.0) (10.0 0.0) (0.0 8.0)) 9.0 1))) (solids)" (("3DSOLID" 205.1702d0 275.0572d0)))
   '("(smooth \"_SO\" 1 (list (pz '((0.0 0.0) (10.0 0.0) (0.0 8.0)) 0.0 1) (pz '((1.0 1.0) (6.0 1.0) (6.0 4.0) (1.0 4.0)) 5.0 1) (pz '((0.0 0.0) (6.0 0.0) (8.0 4.0) (3.0 7.0) (-1.0 4.0)) 9.0 1))) (solids)" (("3DSOLID" 206.4409d0 276.2614d0)))
   '("(smooth \"_SU\" 1 (list (pz '((0.0 0.0) (4.0 0.0) (4.0 3.0)) 0.0 0) (ln '(0.0 0.0 5.0) '(5.0 5.0 5.0)) (pz '((0.0 0.0) (4.0 0.0) (4.0 3.0)) 9.0 0))) (solids)" (("LOFTEDSURFACE" 65.0531d0 44.6749d0)))
   '("(smooth \"_SU\" 1 (list (pz '((0.0 0.0) (4.0 0.0) (4.0 3.0) (6.0 3.0)) 0.0 0) (pz '((0.0 0.0) (4.0 0.0) (4.0 3.0)) 5.0 0))) (solids)" (("LOFTEDSURFACE" 38.6459d0 36.5271d0)))
   '("(smooth \"_SU\" 1 (list (pz '((0.0 0.0) (4.0 0.0) (4.0 3.0)) 0.0 0) (small 1.0 5.0))) (solids)" (("LOFTEDSURFACE" 59.7795d0 43.5969d0)))))

(test lofts-that-begin-square-to-their-sections
  "LOFTNORMALS 5, AutoCAD."
  (%smooth-lofts-give '(:autocad-2022)
   '("(smooth \"_SO\" 5 (list (pz '((0.0 0.0) (10.0 0.0) (0.0 8.0)) 0.0 1) (pz '((1.0 1.0) (6.0 1.0) (1.0 5.0)) 5.0 1))) (solids)" (("3DSOLID" 120.5402d0 172.5713d0)))
   '("(smooth \"_SO\" 5 (list (pz '((0.0 0.0) (8.0 0.0) (8.0 2.0) (2.0 2.0) (2.0 6.0) (0.0 6.0)) 0.0 1) (pz '((1.0 0.0) (5.0 0.0) (5.0 1.0) (2.0 1.0) (2.0 3.0) (1.0 3.0)) 5.0 1))) (solids)" (("3DSOLID" 72.3522d0 140.403d0)))
   '("(smooth \"_SO\" 5 (list (ring '((3.0 0.0) (2.0 2.0) (0.0 2.5) (-2.0 1.5) (-3.0 -0.5) (-1.0 -2.5) (1.5 -2.0)) 0.0) (ring '((3.1 0.0) (2.4 1.4) (1.0 1.75) (-0.4 1.05) (-1.1 -0.35) (0.3 -1.75) (2.05 -1.4)) 4.0))) (solids)" (("3DSOLID" 51.8778d0 79.5281d0)))
   '("(smooth \"_SO\" 5 (list (pz '((0.0 0.0) (10.0 0.0) (0.0 8.0)) 0.0 1) (pz '((1.0 1.0) (6.0 1.0) (1.0 5.0)) 5.0 1) (pz '((0.0 0.0) (10.0 0.0) (0.0 8.0)) 9.0 1))) (solids)" (("3DSOLID" 216.5797d0 300.3131d0)))
   '("(smooth \"_SO\" 5 (list (rounded 0.0 0.0 10.0 6.0 1.0 0.0) (rounded 2.0 1.0 7.0 4.0 1.0 4.0) (rounded 1.0 0.0 9.0 6.0 2.0 10.0))) (solids)" (("3DSOLID" 301.4793d0 325.8979d0)))
   '("(smooth \"_SO\" 5 (list (cz 0.0 0.0 0.0 5.0) (pz '((-2.0 -1.0) (2.0 -1.0) (2.0 3.0) (-2.0 3.0)) 4.0 1))) (solids)" (("3DSOLID" 181.1427d0 217.365d0)))
   '("(smooth \"_SO\" 5 (list (pz '((0.0 0.0) (10.0 0.0) (10.0 6.0) (0.0 6.0)) 0.0 1) (pz '((2.0 1.0) (7.0 1.0) (7.0 4.0) (2.0 4.0)) 4.0 1) (pz '((1.0 0.0) (9.0 0.0) (9.0 6.0) (1.0 6.0)) 10.0 1) (pz '((0.0 0.0) (4.0 0.0) (4.0 3.0) (0.0 3.0)) 12.0 1))) (solids)" (("3DSOLID" 368.8521d0 382.7536d0)))
   '("(smooth \"_SO\" 5 (list (cz 0.0 0.0 0.0 5.0) (cz 1.0 0.5 3.0 3.0))) (solids)" (("3DSOLID" 157.0033d0 206.2594d0))))
  ;; the sides of V25 are other ones; it loses nothing at the sections that LOFTNORMALS does not name
  (%smooth-lofts-give '(:bricscad-v25)
   '("(smooth \"_SO\" 2 (list (pz '((0.0 0.0) (10.0 0.0) (10.0 6.0) (0.0 6.0)) 0.0 1) (pz '((2.0 1.0) (7.0 1.0) (7.0 4.0) (2.0 4.0)) 4.0 1) (pz '((1.0 0.0) (9.0 0.0) (9.0 6.0) (1.0 6.0)) 10.0 1))) (vol)" (("3DSOLID" 282.7286d0 1d0)))
   '("(smooth \"_SO\" 3 (list (pz '((0.0 0.0) (10.0 0.0) (10.0 6.0) (0.0 6.0)) 0.0 1) (pz '((2.0 1.0) (7.0 1.0) (7.0 4.0) (2.0 4.0)) 4.0 1) (pz '((1.0 0.0) (9.0 0.0) (9.0 6.0) (1.0 6.0)) 10.0 1))) (vol)" (("3DSOLID" 293.1023d0 1d0)))
   '("(smooth \"_SO\" 4 (list (pz '((0.0 0.0) (10.0 0.0) (10.0 6.0) (0.0 6.0)) 0.0 1) (pz '((2.0 1.0) (7.0 1.0) (7.0 4.0) (2.0 4.0)) 4.0 1) (pz '((1.0 0.0) (9.0 0.0) (9.0 6.0) (1.0 6.0)) 10.0 1))) (vol)" (("3DSOLID" 321.5315d0 1d0)))
   '("(smooth \"_SO\" 5 (list (pz '((0.0 0.0) (10.0 0.0) (10.0 6.0) (0.0 6.0)) 0.0 1) (pz '((2.0 1.0) (7.0 1.0) (7.0 4.0) (2.0 4.0)) 4.0 1) (pz '((1.0 0.0) (9.0 0.0) (9.0 6.0) (1.0 6.0)) 10.0 1))) (vol)" (("3DSOLID" 324.4617d0 1d0)))
   '("(smooth \"_SO\" 2 (list (cz 0.0 0.0 0.0 5.0) (cz 1.0 0.5 3.0 3.0))) (vol)" (("3DSOLID" 168.4021d0 1d0)))
   '("(smooth \"_SO\" 3 (list (cz 0.0 0.0 0.0 5.0) (cz 1.0 0.5 3.0 3.0))) (vol)" (("3DSOLID" 141.5805d0 1d0)))
   '("(smooth \"_SO\" 4 (list (cz 0.0 0.0 0.0 5.0) (cz 1.0 0.5 3.0 3.0))) (vol)" (("3DSOLID" 155.4698d0 1d0)))
   '("(smooth \"_SO\" 5 (list (pz '((0.0 0.0) (8.0 0.0) (8.0 2.0) (2.0 2.0) (2.0 6.0) (0.0 6.0)) 0.0 1) (pz '((1.0 0.0) (5.0 0.0) (5.0 1.0) (2.0 1.0) (2.0 3.0) (1.0 3.0)) 5.0 1))) (vol)" (("3DSOLID" 71.1754d0 1d0)))
   '("(smooth \"_SO\" 5 (list (ring '((3.0 0.0) (2.0 2.0) (0.0 2.5) (-2.0 1.5) (-3.0 -0.5) (-1.0 -2.5) (1.5 -2.0)) 0.0) (ring '((3.1 0.0) (2.4 1.4) (1.0 1.75) (-0.4 1.05) (-1.1 -0.35) (0.3 -1.75) (2.05 -1.4)) 4.0))) (vol)" (("3DSOLID" 51.6274d0 1d0)))
   '("(smooth \"_SO\" 5 (list (cz 0.0 0.0 0.0 5.0) (pz '((-2.0 -1.0) (2.0 -1.0) (2.0 3.0) (-2.0 3.0)) 4.0 1))) (vol)" (("3DSOLID" 177.6063d0 1d0)))
   '("(smooth \"_SO\" 4 (list (pz '((0.0 0.0) (10.0 0.0) (10.0 6.0) (0.0 6.0)) 0.0 1) (pz '((2.0 1.0) (7.0 1.0) (7.0 4.0) (2.0 4.0)) 4.0 1) (pz '((1.0 0.0) (9.0 0.0) (9.0 6.0) (1.0 6.0)) 10.0 1) (pz '((0.0 0.0) (4.0 0.0) (4.0 3.0) (0.0 3.0)) 12.0 1))) (vol)" (("3DSOLID" 378.1724d0 1d0)))
   '("(smooth \"_SO\" 2 (list (pz '((0.0 0.0) (10.0 0.0) (10.0 6.0) (0.0 6.0)) 0.0 1) (pz '((2.0 1.0) (7.0 1.0) (7.0 4.0) (2.0 4.0)) 4.0 1) (pz '((1.0 0.0) (9.0 0.0) (9.0 6.0) (1.0 6.0)) 10.0 1) (pz '((0.0 0.0) (4.0 0.0) (4.0 3.0) (0.0 3.0)) 12.0 1))) (vol)" (("3DSOLID" 395.5029d0 1d0)))
   '("(smooth \"_SO\" 3 (list (pz '((0.0 0.0) (10.0 0.0) (10.0 6.0) (0.0 6.0)) 0.0 1) (pz '((2.0 1.0) (7.0 1.0) (7.0 4.0) (2.0 4.0)) 4.0 1) (pz '((1.0 0.0) (9.0 0.0) (9.0 6.0) (1.0 6.0)) 10.0 1) (pz '((0.0 0.0) (4.0 0.0) (4.0 3.0) (0.0 3.0)) 12.0 1))) (vol)" (("3DSOLID" 349.7156d0 1d0)))))

(test rounded-outlines-in-a-loft
  "An outline without corners is one curve that goes by its length."
  (%smooth-lofts-give '(:autocad-2022)
   '("(smooth \"_SO\" 1 (list (rounded 0.0 0.0 10.0 6.0 1.0 0.0) (rounded 2.0 1.0 7.0 4.0 1.0 4.0) (rounded 1.0 0.0 9.0 6.0 2.0 10.0))) (solids)" (("3DSOLID" 240.6971d0 306.1269d0)))
   '("(smooth \"_SO\" 1 (list (rounded 0.0 0.0 10.0 6.0 1.0 0.0) (pz '((2.0 1.0) (7.0 1.0) (7.0 4.0) (2.0 4.0)) 4.0 1))) (solids)" (("3DSOLID" 138.6259d0 177.4302d0)))
   '("(smooth \"_SO\" 1 (list (rounded 0.0 0.0 10.0 6.0 1.0 0.0) (cz 5.0 3.0 5.0 2.0))) (solids)" (("3DSOLID" 165.7747d0 188.7111d0)))))

(test lofts-that-the-products-refuse
  "AutoCAD takes LOFTNORMALS above 1 for closed sections only; and clautolisp does not know what it does at sections that 2, 3 and 4 do not name."
  (%smooth-lofts-give '(:autocad-2022)
   '("(smooth \"_SU\" 5 (list (low) (high))) (solids)" ())
   '("(smooth \"_SO\" 2 (list (cz 0.0 0.0 0.0 5.0) (cz 1.0 0.5 3.0 3.0))) (solids)" ()))
  (%smooth-lofts-give '(:bricscad-v25)
   '("(smooth \"_SU\" 5 (list (low) (high))) (solids)" (("LOFTEDSURFACE" 20d0 18d0)))))

(defparameter *three-rectangles*
  "(smooth \"_SO\" 1 (list (pz '((0.0 0.0) (10.0 0.0) (10.0 6.0) (0.0 6.0)) 0.0 1) (pz '((2.0 1.0) (7.0 1.0) (7.0 4.0) (2.0 4.0)) 4.0 1) (pz '((1.0 0.0) (9.0 0.0) (9.0 6.0) (1.0 6.0)) 10.0 1))) "
  "Rectangles at three heights: 254.3048 of volume; below 1 there is 205.7761 of it (AutoCAD 2022).")

(test smooth-lofts-in-other-commands
  (%smooth-lofts-give '(:autocad-2022)
   (list (concatenate 'string *three-rectangles* "(setq a (entlast)) (less a (cube '(-20.0 -20.0 1.0) '(20.0 20.0 20.0))) (vol)") '(("3DSOLID" 48.5284d0 1d0)))
   ;; a hole of 10 by a quarter of a circle of 1
   (list (concatenate 'string *three-rectangles* "(setq a (entlast)) (less a (run (list \"_.CYLINDER\" '(4.5 2.5 -5.0) 0.5 30.0))) (vol)") '(("3DSOLID" 246.4508d0 1d0)))
   (list (concatenate 'string *three-rectangles* "(command \"_.SCALE\" (entlast) \"\" '(3.0 4.0 0.0) 2.0) (command \"_.ROTATE\" (entlast) \"\" '(3.0 4.0 0.0) 30.0) (solids)")
         '(("3DSOLID" 2034.4384d0 1323.0824d0)))
   (list (concatenate 'string *three-rectangles* "(setq f (strcat (vl-filename-mktemp \"smooth\") \".dxf\")) (command \"_.DXFOUT\" f \"_V\" \"2018\" 16) (foreach e (all) (entdel e)) (command \"_.DXFIN\" f) (vl-file-delete f) (solids)")
         '(("3DSOLID" 254.3048d0 330.7706d0)))))

(test triangles-of-sides-between-curves
  "The solid of the triangles is as large as the one of LOFT, and closed."
  (loop for (source volume near) in (list (list *three-rectangles* 254.3048d0 0.8d0)
                                          '("(smooth \"_SO\" 1 (list (cz 0.0 0.0 0.0 5.0) (cz 1.0 0.5 3.0 3.0) (cz 0.0 1.0 10.0 4.0)))" 341.0238d0 1.0d0)
                                          '("(smooth \"_SO\" 1 (list (pz '((0.0 0.0) (6.0 0.0) (3.0 5.0)) 0.0 1) (pz '((0.0 0.0) (6.0 0.0) (6.0 4.0) (0.0 4.0)) 5.0 1)))" 95.5d0 0.2d0))
        do (uiop:with-temporary-file (:pathname file :type "stl")
             (%activex-print :autocad-2022 (format nil "~A~A~A~A~A (command \"_.STLOUT\" (entlast) \"\" \"_N\" ~S)" *spline-region-prelude* *spline-solid-prelude* *lofted-sheet-prelude*
                                                   *smooth-loft-prelude* source (%lisp-path file)))
             (let* ((triangles (%stl-triangles file))
                    (size (loop for corners in triangles
                                sum (destructuring-bind ((a b c) (d e f) (g h i))
                                        (loop for corner in corners collect (with-input-from-string (in corner) (let ((*read-default-float-format* 'double-float)) (loop repeat 3 collect (read in)))))
                                      (/ (+ (* a (- (* e i) (* f h))) (* b (- (* f g) (* d i))) (* c (- (* d h) (* e g)))) 6)))))
               (is (zerop (%open-sides triangles)) "~A is open" source)
               (is (< (abs (- size volume)) near) "~A: ~A, not ~A" source size volume)))))

(test the-sides-that-the-lines-in-parameters-are-on
  "AutoCAD reads no solid whose lines name another side by its number among the braces of the text."
  (let ((numbers (loop for record in (clautolisp.drawing::%with-pcurves
                                      (clautolisp.drawing::acis-typed-records (%last-body-lines (concatenate 'string *lofted-sheet-prelude* *smooth-loft-prelude* *three-rectangles*))))
                       when (equal "pcurve" (first record)) collect (first (last (seventh record))))))
    (is (equal '(0 0 0 0 1 1 1 1 2 2 2 2 3 3 3 3) (sort numbers #'<)) "~A" numbers)))

;;; --- THICKEN and SURFOFFSET ----------------------------------------------------------------------------------------------

(defparameter *thick-loft-prelude*
  "(defun leaf (z k) (sp (mapcar '(lambda (p) (list (* k (car p)) (* k (cadr p)) z)) '((0.0 0.0) (4.0 -2.0) (9.0 0.0) (10.0 5.0) (5.0 8.0) (0.0 5.0) (0.0 0.0))) nil))
   (setq lines '(list (ln '(0.0 0.0 0.0) '(4.0 0.0 0.0)) (ln '(0.0 2.0 2.0) '(4.0 3.0 2.5)) (ln '(0.0 0.0 5.0) '(5.0 0.0 5.5)))
         twisted '(list (ln '(0.0 0.0 0.0) '(6.0 0.0 0.0)) (ln '(0.0 0.0 5.0) '(5.0 3.0 5.0)))
         hills '(list (small 1.0 0.0) (small 0.6 4.0) (small 1.0 9.0))
         arcs '(list (ar 0.0 5.0 0.0 2.0) (ar 4.0 3.0 0.0 2.0) (ar 9.0 5.0 0.5 2.5))
         angles '(list (pz '((0.0 0.0) (6.0 0.0) (6.0 5.0)) 0.0 0) (pz '((0.0 0.0) (5.0 1.0) (5.0 6.0)) 4.0 0) (pz '((0.0 0.0) (6.0 0.0) (6.0 5.0)) 9.0 0))
         boxes '(list (pz '((0.0 0.0) (10.0 0.0) (10.0 6.0) (0.0 6.0)) 0.0 1) (pz '((2.0 1.0) (7.0 1.0) (7.0 4.0) (2.0 4.0)) 4.0 1) (pz '((1.0 0.0) (9.0 0.0) (9.0 6.0) (1.0 6.0)) 10.0 1))
         leaves '(list (leaf 0.0 1.0) (leaf 6.0 0.5)))
   (defun farther (name l by / s) (setq s (smooth \"_SU\" 1 (eval l))) (run (list name s \"\" by)) (entdel s))
   (defun volume (e) (vla-get-volume (vlax-ename->vla-object e)))
   (defun halves (plane p) (slice (entlast) plane p) (setq s (vl-remove-if-not 'is-form (all))) (list (itoa (length s)) (rtos (apply '+ (mapcar 'volume s)) 2 4) 1.0)) ")

(defun %thick-lofts-give (&rest cases)
  (apply #'%smooth-lofts-give '(:autocad-2022) (loop for (source expected) in cases collect (list (concatenate 'string *thick-loft-prelude* source) expected))))

(test thick-lofts
  "Volumes and areas of AutoCAD 2022 (thicken-of-lofts-autocad-2022-console.txt)."
  (%thick-lofts-give
   '("(farther \"_.THICKEN\" lines 0.4) (solids)" (("3DSOLID" 12.309d0 70.9611d0)))
   '("(farther \"_.THICKEN\" lines -0.4) (solids)" (("3DSOLID" 13.7661d0 78.9279d0)))
   '("(farther \"_.THICKEN\" twisted 0.4) (solids)" (("3DSOLID" 12.2567d0 70.369d0)))
   '("(farther \"_.THICKEN\" hills 0.4) (solids)" (("3DSOLID" 47.9725d0 260.7858d0)))
   '("(farther \"_.THICKEN\" arcs 0.4) (solids)" (("3DSOLID" 30.4492d0 168.4787d0)))
   ;; with corners, that open or close
   '("(farther \"_.THICKEN\" angles 0.4) (solids)" (("3DSOLID" 38.9349d0 211.077d0)))
   '("(farther \"_.THICKEN\" angles -0.4) (solids)" (("3DSOLID" 37.4098d0 202.9588d0)))
   '("(farther \"_.THICKEN\" boxes -0.4) (solids)" (("3DSOLID" 84.2534d0 443.7441d0)))
   ;; closed on itself with a corner
   '("(farther \"_.THICKEN\" leaves -0.4) (solids)" (("3DSOLID" 50.8448d0 269.7852d0)))))

(test surfaces-at-a-distance-from-lofts
  (%thick-lofts-give
   '("(farther \"_.SURFOFFSET\" lines 0.4) (solids)" (("SURFACE" 28.9459d0 22.7034d0)))
   '("(farther \"_.SURFOFFSET\" twisted 0.4) (solids)" (("SURFACE" 30.6287d0 22.7627d0)))
   '("(farther \"_.SURFOFFSET\" hills -0.4) (solids)" (("SURFACE" 127.097d0 53.6851d0)))
   '("(farther \"_.SURFOFFSET\" angles 0.4) (solids)" (("SURFACE" 99.1051d0 50.947d0)))
   '("(farther \"_.SURFOFFSET\" boxes -0.4) (solids)" (("SURFACE" 197.9799d0 103.1924d0)))
   ;; none where the corner of a closed one opens
   '("(farther \"_.SURFOFFSET\" leaves 0.4) (solids)" ())))

(test thick-lofts-cut-by-a-plane
  "The two halves are as large as the whole is on AutoCAD."
  (%thick-lofts-give
   '("(farther \"_.THICKEN\" angles 0.4) (list (halves \"_XY\" '(50.0 50.0 3.3)))" (("2" 38.9349d0 1d0)))
   '("(farther \"_.THICKEN\" boxes -0.4) (list (halves \"_XY\" '(50.0 50.0 3.3)))" (("2" 84.2534d0 1d0)))
   '("(farther \"_.THICKEN\" leaves -0.4) (list (halves \"_XY\" '(50.0 50.0 3.3)))" (("2" 50.8448d0 1d0)))))
