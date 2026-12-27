;;;; hatch-edges-commands-tests.lisp -- BREAKATPOINT, DIMROTATED, HATCHSETORIGIN, HATCHSETBOUNDARY, -BHATCH, -GRADIENT
;;;; and XEDGES (probe-more-commands-28 and -29, 2026-12-27).

(in-package #:clautolisp.autolisp-builtins-core.tests)

(in-suite autolisp-builtins-core-suite)

(defparameter +hatch-edges-commands+
  "(setvar \"OSMODE\" 0) (setvar \"CMDECHO\" 0)
(defun rd (x) (cond ((= 'real (type x)) (/ (fix (+ (* 100.0 x) (if (< x 0) -0.5 0.5))) 100.0)) ((listp x) (mapcar 'rd x)) (T x)))
(defun run (l) (foreach x l (command x)) (repeat 5 (if (/= 0 (logand 3 (getvar \"CMDACTIVE\"))) (command))))
(defun told (e k / l) (foreach p (entget e) (if (or (= 0 (car p)) (member (car p) k)) (setq l (cons (rd (cdr p)) l)))) (reverse l))
(defun all (k / e l) (setq e (entnext)) (while e (setq l (cons (told e k) l) e (entnext e))) (reverse l))
(defun pl (c l) (entmakex (append (list '(0 . \"LWPOLYLINE\") '(100 . \"AcDbEntity\") '(100 . \"AcDbPolyline\") (cons 90 (length l)) (cons 70 c)) (mapcar '(lambda (p) (cons 10 p)) l))))
(defun sq (x w) (pl 1 (list (list x 0.0) (list (+ x w) 0.0) (list (+ x w) w) (list x w))))
(defun ha (a) (run (list \"_.-HATCH\" \"_P\" \"ANSI31\" \"1.0\" \"0.0\" \"_A\" \"_A\" a \"\" \"_S\" (sq 0.0 10.0) \"\" \"\")) (entlast))
(defun ln () (entmakex '((0 . \"LINE\") (10 0.0 0.0 0.0) (11 10.0 0.0 0.0))))
"
  "TOLD gives some groups of an entity, ALL those of every one; HA makes a hatch, SQ a square, LN a line.")

(defun %hatch-edges-commands-give (cases)
  "Each case: a source, the value on AutoCAD, and that on BricsCAD where it is another one; :OTHER: that product is not followed or lacks it."
  (loop for (source autocad bricscad) in cases
        do (loop for (dialect value) in `((:autocad-2022 ,autocad) (:bricscad-v27 ,(or bricscad autocad)))
                 for result = (unless (eq :other value) (%dialect-print dialect (concatenate 'string +hatch-edges-commands+ "(progn " source ")")))
                 unless (eq :other value) do (is (equal value result) "~A under ~A: ~A, not ~A" source dialect result value))))

(test breaking-at-a-point
  ;; BREAKATPOINT is a command of AutoCAD
  (%hatch-edges-commands-give
   '(("(ln) (run (list \"_.BREAKATPOINT\" (entlast) '(4.0 3.0 0.0))) (all '(10 11 50 51 90 70))"
      "((\"LINE\" (0.0 0.0 0.0) (4.0 0.0 0.0)) (\"LINE\" (4.0 0.0 0.0) (10.0 0.0 0.0)))" :other)
     ("(ln) (run (list \"_.BREAKATPOINT\" (entlast) '(10.0 0.0 0.0))) (all '(10 11 50 51 90 70))"
      "((\"LINE\" (0.0 0.0 0.0) (10.0 0.0 0.0)))" :other)
     ("(pl 0 '((0.0 0.0) (10.0 0.0) (10.0 10.0))) (run (list \"_.BREAKATPOINT\" (entlast) '(10.0 0.0 0.0))) (all '(10 11 50 51 90 70))"
      "((\"LWPOLYLINE\" 2 0 (0.0 0.0) (10.0 0.0)) (\"LWPOLYLINE\" 2 0 (10.0 0.0) (10.0 10.0)))" :other)
     ("(sq 0.0 10.0) (run (list \"_.BREAKATPOINT\" (entlast) '(5.0 0.0 0.0))) (all '(10 11 50 51 90 70))"
      "((\"LWPOLYLINE\" 2 0 (0.0 0.0) (5.0 0.0)) (\"LWPOLYLINE\" 5 0 (5.0 0.0) (10.0 0.0) (10.0 10.0) (0.0 10.0) (0.0 0.0)))" :other)
     ("(sq 0.0 10.0) (run (list \"_.BREAKATPOINT\" (entlast) '(0.0 0.0 0.0))) (all '(10 11 50 51 90 70))"
      "((\"LWPOLYLINE\" 4 1 (0.0 0.0) (10.0 0.0) (10.0 10.0) (0.0 10.0)))" :other)
     ("(entmakex '((0 . \"CIRCLE\") (10 5.0 5.0 0.0) (40 . 3.0))) (run (list \"_.BREAKATPOINT\" (entlast) '(8.0 5.0 0.0))) (all '(10 11 50 51 90 70))"
      "((\"CIRCLE\" (5.0 5.0 0.0)))" :other)
     ("(entmakex '((0 . \"ARC\") (10 5.0 5.0 0.0) (40 . 3.0) (50 . 0.0) (51 . 3.0))) (run (list \"_.BREAKATPOINT\" (entlast) '(5.0 8.0 0.0))) (all '(10 11 50 51 90 70))"
      "((\"ARC\" (5.0 5.0 0.0) 0.0 1.57) (\"ARC\" (5.0 5.0 0.0) 1.57 3.0))" :other)
     ("(ln) (run (list \"_.BREAKATPOINT\" (entlast) \"_F\" '(4.0 0.0 0.0))) (all '(10 11 50 51 90 70))"
      "((\"LINE\" (0.0 0.0 0.0) (4.0 0.0 0.0)) (\"LINE\" (4.0 0.0 0.0) (10.0 0.0 0.0)))" :other))))

(test dimensions-that-are-turned
  ;; the angle first; BricsCAD has DIMLINEAR under that name
  (%hatch-edges-commands-give
   '(("(ln) (run (list \"_.DIMROTATED\" \"30\" '(0.0 0.0 0.0) '(10.0 4.0 0.0) '(5.0 8.0 0.0))) (told (entlast) '(10 13 14 42 50 1))"
      "(\"DIMENSION\" (7.02 9.17 0.0) \"\" 10.66 (0.0 0.0 0.0) (10.0 4.0 0.0) 0.52)" :other)
     ("(ln) (run (list \"_.DIMROTATED\" \"30\" \"\" (list (entlast) '(5.0 0.0 0.0)) '(5.0 8.0 0.0))) (told (entlast) '(10 13 14 42 50 1))"
      "(\"DIMENSION\" (5.29 8.17 0.0) \"\" 8.66 (0.0 0.0 0.0) (10.0 0.0 0.0) 0.52)" :other)
     ("(ln) (run (list \"_.DIMROTATED\" \"30\" '(0.0 0.0 0.0) '(10.0 4.0 0.0) \"_T\" \"abc\" '(5.0 8.0 0.0))) (told (entlast) '(10 13 14 42 50 1))"
      "(\"DIMENSION\" (7.02 9.17 0.0) \"abc\" 10.66 (0.0 0.0 0.0) (10.0 4.0 0.0) 0.52)" :other)
     ("(ln) (run (list \"_.DIMROTATED\" \"\" '(0.0 0.0 0.0) '(10.0 4.0 0.0) '(5.0 8.0 0.0))) (told (entlast) '(10 13 14 42 50 1))"
      "(\"DIMENSION\" (10.0 8.0 0.0) \"\" 10.0 (0.0 0.0 0.0) (10.0 4.0 0.0) 0.0)" :other)
     ("(run (list \"_.DIMROTATED\" '(0.0 0.0 0.0) '(10.0 4.0 0.0) '(5.0 8.0 0.0))) (length (all nil))"
      "0" :other))))

(test the-origin-of-a-hatch
  ;; HATCHSETORIGIN is a command of AutoCAD
  (%hatch-edges-commands-give
   '(("(setq h (ha \"_N\")) (run (list \"_.HATCHSETORIGIN\" h \"\" '(1.0 2.0 0.0))) (told h '(43 44 53))"
      "(\"HATCH\" 0.79 1.0 2.0)" :other)
     ("(setq h (ha \"_N\")) (run (list \"_.HATCHSETORIGIN\" h \"\" \"\")) (told h '(43 44 53))"
      "(\"HATCH\" 0.79 0.0 0.0)" :other)
     ("(setq h (ha \"_N\") g (ha \"_N\")) (run (list \"_.HATCHSETORIGIN\" h g \"\" '(1.0 2.0 0.0))) (list (told h '(43 44)) (told g '(43 44)))"
      "((\"HATCH\" 1.0 2.0) (\"HATCH\" 1.0 2.0))" :other))))

(test the-boundary-of-a-hatch
  ;; HATCHSETBOUNDARY is a command of AutoCAD; nothing changes before the last RETURN
  (%hatch-edges-commands-give
   '(("(setq h (ha \"_Y\")) (run (list \"_.HATCHSETBOUNDARY\" h (sq 20.0 6.0) \"\" \"\")) (told h '(92 97 72 93))"
      "(\"HATCH\" 7 0 4 1)" :other)
     ("(setq h (ha \"_Y\")) (run (list \"_.HATCHSETBOUNDARY\" h (sq 20.0 6.0) \"\")) (told h '(92 97 72 93))"
      "(\"HATCH\" 1 4 1 1 1 1 1)" :other)
     ("(setq h (ha \"_N\")) (run (list \"_.HATCHSETBOUNDARY\" h (sq 20.0 6.0) \"\" \"\")) (told h '(92 97 72 93))"
      "(\"HATCH\" 5 4 1 1 1 1 0)" :other)
     ("(setq h (ha \"_N\")) (run (list \"_.HATCHSETBOUNDARY\" h (sq 20.0 6.0) \"\")) (told h '(92 97 72 93))"
      "(\"HATCH\" 1 4 1 1 1 1 0)" :other)
     ("(setq h (ha \"_N\")) (run (list \"_.HATCHSETBOUNDARY\" h \"\" (sq 20.0 6.0) \"\" \"\")) (told h '(92 97 72 93))"
      "(\"HATCH\" 1 4 1 1 1 1 0)" :other)
     ("(setq h (ha \"_N\")) (run (list \"_.HATCHSETBOUNDARY\" h (ln) \"\" \"\")) (told h '(92 97 72 93))"
      "(\"HATCH\" 1 4 1 1 1 1 0)" :other))))

(test hatches-by-their-old-names
  ;; BHATCH is a dialog on BricsCAD, -GRADIENT a command of BricsCAD
  (%hatch-edges-commands-give
   '(("(sq 0.0 10.0) (run (list \"_.-BHATCH\" \"_P\" \"ANSI31\" \"1.0\" \"0.0\" \"_S\" (entlast) \"\" \"\")) (told (entlast) '(2 70 450 470 460 421))"
      "(\"HATCH\" \"ANSI31\" 0)")
     ("(sq 0.0 10.0) (run (list \"_.BHATCH\" \"_P\" \"ANSI31\" \"1.0\" \"0.0\" \"_S\" (entlast) \"\" \"\")) (told (entlast) '(2 70 450 470 460 421))"
      "(\"HATCH\" \"ANSI31\" 0)" :other)
     ("(sq 0.0 10.0) (run (list \"_.-GRADIENT\" \"_S\" (entlast) \"\" \"\")) (told (entlast) '(2 70 450 470 460 421))"
      :other
      "(\"HATCH\" \"SOLID\" 1 1 0.0 \"LINEAR\")")
     ("(sq 0.0 10.0) (run (list \"_.-GRADIENT\" \"_P\" \"_G\" \"SPHERICAL\" \"30\" \"_Y\" \"_S\" \"1\" \"0.5\" \"_S\" (entlast) \"\" \"\")) (told (entlast) '(2 70 450 470 460 421))"
      :other
      "(\"HATCH\" \"SOLID\" 1 1 0.52 \"SPHERICAL\")"))))

(test curves-on-the-edges
  ;; the same curves as the products, in another order; the top of a cone is a POINT on BricsCAD
  (%hatch-edges-commands-give
   '(("(run (list \"_.BOX\" '(0.0 0.0 0.0) '(20.0 10.0 5.0))) (run (list \"_.XEDGES\" (entlast) \"\")) (cdr (all '(10 11 40 50 51)))"
      "((\"LINE\" (20.0 10.0 0.0) (0.0 10.0 0.0)) (\"LINE\" (20.0 0.0 0.0) (20.0 10.0 0.0)) (\"LINE\" (0.0 0.0 0.0) (20.0 0.0 0.0)) (\"LINE\" (0.0 10.0 0.0) (0.0 0.0 0.0)) (\"LINE\" (20.0 0.0 5.0) (0.0 0.0 5.0)) (\"LINE\" (20.0 10.0 5.0) (20.0 0.0 5.0)) (\"LINE\" (0.0 10.0 5.0) (20.0 10.0 5.0)) (\"LINE\" (0.0 0.0 5.0) (0.0 10.0 5.0)) (\"LINE\" (20.0 0.0 5.0) (20.0 0.0 0.0)) (\"LINE\" (0.0 0.0 0.0) (0.0 0.0 5.0)) (\"LINE\" (20.0 10.0 5.0) (20.0 10.0 0.0)) (\"LINE\" (0.0 10.0 5.0) (0.0 10.0 0.0)))")
     ("(run (list \"_.CYLINDER\" '(0.0 0.0 0.0) \"5.0\" \"4.0\")) (run (list \"_.XEDGES\" (entlast) \"\")) (cdr (all '(10 11 40 50 51)))"
      "((\"CIRCLE\" (0.0 0.0 0.0) 5.0) (\"CIRCLE\" (0.0 0.0 4.0) 5.0))")
     ("(run (list \"_.CONE\" '(0.0 0.0 0.0) \"5.0\" \"4.0\")) (run (list \"_.XEDGES\" (entlast) \"\")) (cdr (all '(10 11 40 50 51)))"
      "((\"CIRCLE\" (0.0 0.0 0.0) 5.0))"
      "((\"CIRCLE\" (0.0 0.0 0.0) 5.0) (\"POINT\" (0.0 0.0 4.0) 0.0))")
     ("(run (list \"_.SPHERE\" '(0.0 0.0 0.0) \"5.0\")) (run (list \"_.XEDGES\" (entlast) \"\")) (length (all '(10 11 40 50 51)))"
      "1")
     ("(sq 0.0 10.0) (run (list \"_.REGION\" (entlast) \"\")) (run (list \"_.XEDGES\" (entlast) \"\")) (cdr (all '(10 11 40 50 51)))"
      "((\"LINE\" (0.0 0.0 0.0) (10.0 0.0 0.0)) (\"LINE\" (10.0 0.0 0.0) (10.0 10.0 0.0)) (\"LINE\" (10.0 10.0 0.0) (0.0 10.0 0.0)) (\"LINE\" (0.0 10.0 0.0) (0.0 0.0 0.0)))")
     ("(ln) (run (list \"_.XEDGES\" (entlast) \"\")) (length (all '(10 11 40 50 51)))"
      "1")
     ("(setq a (ln) b (entmakex '((0 . \"LINE\") (10 0.0 5.0 0.0) (11 10.0 5.0 0.0)))) (setvar \"MESHTYPE\" 1) (setvar \"SURFTAB1\" 2) (run (list \"_.RULESURF\" (list a '(1.0 0.0 0.0)) (list b '(1.0 5.0 0.0)))) (run (list \"_.XEDGES\" (entlast) \"\")) (cdddr (all '(10 70)))"
      "((\"POLYLINE\" (0.0 0.0 0.0) 8) (\"VERTEX\" (0.0 0.0 0.0) 32) (\"VERTEX\" (0.0 5.0 0.0) 32) (\"SEQEND\") (\"POLYLINE\" (0.0 0.0 0.0) 8) (\"VERTEX\" (0.0 5.0 0.0) 32) (\"VERTEX\" (5.0 5.0 0.0) 32) (\"SEQEND\") (\"POLYLINE\" (0.0 0.0 0.0) 8) (\"VERTEX\" (5.0 0.0 0.0) 32) (\"VERTEX\" (5.0 5.0 0.0) 32) (\"SEQEND\") (\"POLYLINE\" (0.0 0.0 0.0) 8) (\"VERTEX\" (0.0 0.0 0.0) 32) (\"VERTEX\" (5.0 0.0 0.0) 32) (\"SEQEND\") (\"POLYLINE\" (0.0 0.0 0.0) 8) (\"VERTEX\" (5.0 5.0 0.0) 32) (\"VERTEX\" (10.0 5.0 0.0) 32) (\"SEQEND\") (\"POLYLINE\" (0.0 0.0 0.0) 8) (\"VERTEX\" (10.0 0.0 0.0) 32) (\"VERTEX\" (10.0 5.0 0.0) 32) (\"SEQEND\") (\"POLYLINE\" (0.0 0.0 0.0) 8) (\"VERTEX\" (5.0 0.0 0.0) 32) (\"VERTEX\" (10.0 0.0 0.0) 32) (\"SEQEND\"))"
      "((\"VERTEX\" (0.0 0.0 0.0) 64) (\"VERTEX\" (5.0 0.0 0.0) 64) (\"VERTEX\" (10.0 0.0 0.0) 64) (\"VERTEX\" (0.0 5.0 0.0) 64) (\"VERTEX\" (5.0 5.0 0.0) 64) (\"VERTEX\" (10.0 5.0 0.0) 64) (\"SEQEND\"))"))))
