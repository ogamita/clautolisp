;;;; hatches-in-a-ucs-tests.lisp -- -HATCH while a user coordinate system is current (probe-hatches-in-a-ucs, 2026-12-27).

(in-package #:clautolisp.autolisp-builtins-core.tests)

(in-suite autolisp-builtins-core-suite)

(defparameter +hatches-in-a-ucs+
  "(setvar \"OSMODE\" 0) (setvar \"CMDECHO\" 0)
(defun rd (x) (cond ((= 'real (type x)) (/ (fix (+ (* 100.0 x) (if (< x 0) -0.5 0.5))) 100.0)) ((listp x) (mapcar 'rd x)) (T x)))
(defun run (l) (foreach x l (command x)) (repeat 5 (if (/= 0 (logand 3 (getvar \"CMDACTIVE\"))) (command))))
(defun told (e / l) (foreach p (entget e) (if (member (car p) '(0 10 11 210 40 43 44 52 53)) (setq l (cons (rd (cdr p)) l)))) (reverse l))
(defun ucs (w) (cond ((= w \"turned\") (run (list \"_.UCS\" \"_3\" '(5.0 5.0 0.0) '(5.0 6.0 0.0) '(4.0 5.0 0.0)))) ((= w \"raised\") (run (list \"_.UCS\" \"_3\" '(3.0 2.0 4.0) '(4.0 2.0 4.0) '(3.0 3.0 4.0)))) ((= w \"tilted\") (run (list \"_.UCS\" \"_X\" \"90\"))) ((= w \"over\") (run (list \"_.UCS\" \"_X\" \"180\")))))
(defun sq () (run (list \"_.PLINE\" '(0.0 0.0) '(10.0 0.0) '(10.0 8.0) \"_C\")) (entlast))
(defun world () (entmakex '((0 . \"LWPOLYLINE\") (100 . \"AcDbEntity\") (100 . \"AcDbPolyline\") (90 . 3) (70 . 1) (10 0.0 0.0) (10 10.0 0.0) (10 10.0 8.0))))
(defun ha (e) (run (list \"_.-HATCH\" \"_P\" \"ANSI31\" \"1.0\" \"20.0\" \"_A\" \"_A\" \"_N\" \"\" \"_S\" e \"\" \"\")) (entlast))
(defun at (p) (run (list \"_.ZOOM\" \"_W\" '(-50.0 -50.0) '(50.0 50.0))) (run (list \"_.-HATCH\" \"_P\" \"ANSI31\" \"1.0\" \"0.0\" \"_A\" \"_A\" \"_N\" \"\" p \"\")) (entlast))
"
  "TOLD gives some groups of an entity; UCS sets one, SQ draws a triangle in it, HA hatches an object, AT an area.")

(defun %hatches-in-a-ucs-give (cases)
  "Each case: a source, the value on AutoCAD, and that on BricsCAD where it is another one; :OTHER: that product is not followed or lacks it."
  (loop for (source autocad bricscad) in cases
        do (loop for (dialect value) in `((:autocad-2022 ,autocad) (:bricscad-v27 ,(or bricscad autocad)))
                 for result = (unless (eq :other value) (%dialect-print dialect (concatenate 'string +hatches-in-a-ucs+ "(progn " source ")")))
                 unless (eq :other value) do (is (equal value result) "~A under ~A: ~A, not ~A" source dialect result value))))

(test hatches-in-a-ucs
  ;; the pattern begins at the origin of the UCS and turns with it; the angle 52 is the one given
  (%hatches-in-a-ucs-give
   '(("(ucs \"turned\") (told (ha (sq)))"
      "(\"HATCH\" (0.0 0.0 0.0) (0.0 0.0 1.0) (5.0 5.0 0.0) (5.0 15.0 0.0) (5.0 15.0 0.0) (-3.0 15.0 0.0) (-3.0 15.0 0.0) (5.0 5.0 0.0) 0.35 2.71 5.0 5.0 (5.0 5.0 0.0))"
      "(\"HATCH\" (0.0 0.0 0.0) (0.0 0.0 1.0) (5.0 5.0 0.0) (5.0 15.0 0.0) (-3.0 15.0 0.0) 0.35 -3.58 5.0 5.0)")
     ("(ucs \"raised\") (told (ha (sq)))"
      "(\"HATCH\" (0.0 0.0 4.0) (0.0 0.0 1.0) (3.0 2.0 0.0) (13.0 2.0 0.0) (13.0 2.0 0.0) (13.0 10.0 0.0) (13.0 10.0 0.0) (3.0 2.0 0.0) 0.35 1.13 3.0 2.0 (3.0 2.0 0.0))"
      "(\"HATCH\" (0.0 0.0 4.0) (0.0 0.0 1.0) (3.0 2.0 0.0) (13.0 2.0 0.0) (13.0 10.0 0.0) 0.35 1.13 3.0 2.0)")
     ("(ucs \"over\") (told (ha (sq)))"
      "(\"HATCH\" (0.0 0.0 0.0) (0.0 0.0 -1.0) (0.0 0.0 0.0) (-10.0 0.0 0.0) (-10.0 0.0 0.0) (-10.0 -8.0 0.0) (-10.0 -8.0 0.0) (0.0 0.0 0.0) 0.35 4.28 0.0 0.0 (0.0 0.0 0.0))"
      "(\"HATCH\" (0.0 0.0 0.0) (0.0 0.0 -1.0) (0.0 0.0 0.0) (-10.0 0.0 0.0) (-10.0 -8.0 0.0) 0.35 -2.01 0.0 0.0)")
     ("(ucs \"tilted\") (told (ha (sq)))"
      "(\"HATCH\" (0.0 0.0 0.0) (0.0 -1.0 0.0) (0.0 0.0 0.0) (10.0 0.0 0.0) (10.0 0.0 0.0) (10.0 8.0 0.0) (10.0 8.0 0.0) (0.0 0.0 0.0) 0.35 1.13 0.0 0.0 (0.0 0.0 0.0))"
      "(\"HATCH\" (0.0 0.0 0.0) (0.0 -1.0 0.0) (0.0 0.0 0.0) (10.0 0.0 0.0) (10.0 8.0 0.0) 0.35 1.13 0.0 0.0)")
     ("(ucs \"turned\") (sq) (told (at '(8.0 3.0 0.0)))"
      "(\"HATCH\" (0.0 0.0 0.0) (0.0 0.0 1.0) (-3.0 15.0 0.0) (5.0 5.0 0.0) (5.0 15.0 0.0) 0.0 2.36 5.0 5.0 (2.0 13.0 0.0))"
      "(\"HATCH\" (0.0 0.0 0.0) (0.0 0.0 1.0) (5.0 5.0 0.0) (5.0 15.0 0.0) (-3.0 15.0 0.0) 0.0 -3.93 5.0 5.0 (2.0 13.0 0.0))")
     ("(ucs \"raised\") (sq) (told (at '(8.0 3.0 0.0)))"
      "(\"HATCH\" (0.0 0.0 4.0) (0.0 0.0 1.0) (13.0 10.0 0.0) (3.0 2.0 0.0) (13.0 2.0 0.0) 0.0 0.79 3.0 2.0 (11.0 5.0 0.0))"
      "(\"HATCH\" (0.0 0.0 4.0) (0.0 0.0 1.0) (3.0 2.0 0.0) (13.0 2.0 0.0) (13.0 10.0 0.0) 0.0 0.79 3.0 2.0 (11.0 5.0 0.0))")
     ("(ucs \"over\") (sq) (told (at '(8.0 3.0 0.0)))"
      "(\"HATCH\" (0.0 0.0 0.0) (0.0 0.0 -1.0) (-10.0 -8.0 0.0) (0.0 0.0 0.0) (-10.0 0.0 0.0) 0.0 3.93 0.0 0.0 (-8.0 -3.0 0.0))"
      "(\"HATCH\" (0.0 0.0 0.0) (0.0 0.0 -1.0) (0.0 0.0 0.0) (-10.0 0.0 0.0) (-10.0 -8.0 0.0) 0.0 -2.36 0.0 0.0 (-8.0 -3.0 0.0))")
     ("(ucs \"tilted\") (sq) (told (at '(8.0 3.0 0.0)))"
      "(\"HATCH\" (0.0 0.0 0.0) (0.0 -1.0 0.0) (10.0 8.0 0.0) (0.0 0.0 0.0) (10.0 0.0 0.0) 0.0 0.79 0.0 0.0 (8.0 3.0 0.0))"
      "(\"HATCH\" (0.0 0.0 0.0) (0.0 -1.0 0.0) (0.0 0.0 0.0) (10.0 0.0 0.0) (10.0 8.0 0.0) 0.0 0.79 0.0 0.0 (8.0 3.0 0.0))")
     ("(ucs \"turned\") (told (ha (world)))"
      "(\"HATCH\" (0.0 0.0 0.0) (0.0 0.0 1.0) (0.0 0.0 0.0) (10.0 0.0 0.0) (10.0 0.0 0.0) (10.0 8.0 0.0) (10.0 8.0 0.0) (0.0 0.0 0.0) 0.35 2.71 5.0 5.0 (5.0 5.0 0.0))"
      "(\"HATCH\" (0.0 0.0 0.0) (0.0 0.0 1.0) (0.0 0.0 0.0) (10.0 0.0 0.0) (10.0 8.0 0.0) 0.35 -3.58 5.0 5.0)")
     ("(ucs \"over\") (told (ha (world)))"
      "(\"HATCH\" (0.0 0.0 0.0) (0.0 0.0 -1.0) (0.0 0.0 0.0) (-10.0 0.0 0.0) (-10.0 0.0 0.0) (-10.0 8.0 0.0) (-10.0 8.0 0.0) (0.0 0.0 0.0) 0.35 4.28 0.0 0.0 (0.0 0.0 0.0))"
      "(\"HATCH\" (0.0 0.0 0.0) (0.0 0.0 -1.0) (-10.0 0.0 0.0) (0.0 0.0 0.0) (-10.0 8.0 0.0) 0.35 -2.01 0.0 0.0)")
     ("(ucs \"over\") (sq) (setq e (entlast)) (run (list \"_.UCS\" \"_W\")) (told (ha e))"
      "(\"HATCH\" (0.0 0.0 0.0) (0.0 0.0 1.0) (0.0 0.0 0.0) (10.0 0.0 0.0) (10.0 0.0 0.0) (10.0 -8.0 0.0) (10.0 -8.0 0.0) (0.0 0.0 0.0) 0.35 1.13 0.0 0.0 (0.0 0.0 0.0))"
      "(\"HATCH\" (0.0 0.0 0.0) (0.0 0.0 1.0) (10.0 0.0 0.0) (0.0 0.0 0.0) (10.0 -8.0 0.0) 0.35 1.13 0.0 0.0)")
     ("(ucs \"turned\") (run (list \"_.CIRCLE\" '(1.0 2.0 0.0) \"3.0\")) (told (ha (entlast)))"
      "(\"HATCH\" (0.0 0.0 0.0) (0.0 0.0 1.0) (3.0 6.0 0.0) 3.0 0.35 2.71 5.0 5.0 (5.0 5.0 0.0))"
      "(\"HATCH\" (0.0 0.0 0.0) (0.0 0.0 1.0) (3.0 9.0 0.0) (3.0 3.0 0.0) 0.35 -3.58 5.0 5.0)")
     ("(ucs \"turned\") (setq h (ha (sq))) (run (list \"_.HATCHSETORIGIN\" h \"\" '(1.0 2.0 0.0))) (told h)"
      "(\"HATCH\" (0.0 0.0 0.0) (0.0 0.0 1.0) (5.0 5.0 0.0) (5.0 15.0 0.0) (5.0 15.0 0.0) (-3.0 15.0 0.0) (-3.0 15.0 0.0) (5.0 5.0 0.0) 0.35 2.71 -1.0 8.0 (5.0 5.0 0.0))" :other))))

(test origins-of-hatches-in-a-ucs
  ;; Origin of BricsCAD takes a point of the UCS, and keeps it so
  (%hatches-in-a-ucs-give
   '(("(ucs \"turned\") (setq e (sq)) (run (list \"_.-HATCH\" \"_P\" \"ANSI31\" \"1.0\" \"0.0\" \"_A\" \"_A\" \"_N\" \"\" \"_O\" '(1.0 2.0 0.0) \"_S\" e \"\" \"\")) (list (told (entlast)) (rd (getvar \"HPORIGIN\")) (rd (cdr (assoc 1010 (cdadr (assoc -3 (entget (entlast) '(\"ACAD\"))))))))"
      :other
      "((\"HATCH\" (0.0 0.0 0.0) (0.0 0.0 1.0) (5.0 5.0 0.0) (5.0 15.0 0.0) (-3.0 15.0 0.0) 0.0 -3.93 3.0 6.0) (1.0 2.0) (1.0 2.0 0.0))"))))
