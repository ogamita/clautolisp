;;;; section-commands-tests.lisp -- SECTIONPLANE, SECTIONPLANEJOG, LIVESECTION (probe-section-commands and -2, 2026-12-27).

(in-package #:clautolisp.autolisp-builtins-core.tests)

(in-suite autolisp-builtins-core-suite)

(defparameter +section-commands+
  "(setvar \"OSMODE\" 0) (setvar \"CMDECHO\" 0) (setvar \"LIMMIN\" '(0.0 0.0)) (setvar \"LIMMAX\" '(420.0 297.0))
(defun rd (x) (cond ((= 'real (type x)) (/ (fix (+ (* 100.0 x) (if (< x 0) -0.5 0.5))) 100.0)) ((listp x) (mapcar 'rd x)) (T x)))
(defun run (l) (foreach x l (command x)) (repeat 5 (if (/= 0 (logand 3 (getvar \"CMDACTIVE\"))) (command))))
(defun box (a b) (run (list \"_.BOX\" a b)) (entlast))
(defun cut (l) (run (cons \"_.SECTIONPLANE\" l)) (told (entlast)))
(defun told (e / l) (foreach p (entget e) (if (member (car p) '(90 91 40 41 11 12)) (setq l (cons (rd (cdr p)) l)))) (reverse l))
(defun line () (cut '((0.0 5.0 0.0) (20.0 5.0 0.0))) (entlast))
"
  "CUT makes a section and gives its type, flags, heights and points; LINE makes a plain one, BOX a solid.")

(defun %section-commands-give (cases)
  "Each case: a source, the value on AutoCAD, and that on BricsCAD where it is another one; :OTHER: BricsCAD is not followed or lacks it."
  (loop for (source autocad bricscad) in cases
        do (loop for (dialect value) in `((:autocad-2022 ,autocad) (:bricscad-v27 ,(or bricscad autocad)))
                 for result = (unless (eq :other value) (%dialect-print dialect (concatenate 'string +section-commands+ "(progn " source ")")))
                 unless (eq :other value) do (is (equal value result) "~A under ~A: ~A, not ~A" source dialect result value))))

(test sections-by-two-points
  ;; the solids give the heights; the part away from them is 5 on BricsCAD
  (%section-commands-give
   '(("(cut (list '(0.0 5.0 0.0) '(20.0 5.0 0.0)))"
      "(1 5 5.0 5.0 (0.0 5.0 0.0) (20.0 5.0 0.0))"
      "(1 4 5.0 5.0 (0.0 5.0 0.0) (20.0 5.0 0.0))")
     ("(cut (list '(0.0 0.0 3.0) '(10.0 10.0 8.0)))"
      "(1 5 5.0 5.0 (0.0 0.0 3.0) (10.0 10.0 8.0))"
      "(1 4 5.0 5.0 (0.0 0.0 3.0) (10.0 10.0 8.0))")
     ("(box '(0.0 0.0 0.0) '(20.0 10.0 5.0)) (cut (list '(-5.0 15.0 0.0) '(25.0 15.0 0.0)))"
      "(1 5 5.75 0.75 (-5.0 15.0 0.0) (25.0 15.0 0.0))"
      "(1 4 5.75 0.75 (-5.0 15.0 0.0) (25.0 15.0 0.0))")
     ("(box '(2.0 3.0 -2.0) '(12.0 9.0 6.0)) (cut (list '(0.0 50.0 1.0) '(30.0 50.0 1.0)))"
      "(1 5 6.2 4.2 (0.0 50.0 1.0) (30.0 50.0 1.0))"
      "(1 4 6.2 4.2 (0.0 50.0 1.0) (30.0 50.0 1.0))")
     ("(box '(2.0 3.0 4.0) '(12.0 9.0 6.0)) (cut (list '(0.0 50.0 1.0) '(30.0 50.0 1.0)))"
      "(1 5 5.3 0.3 (0.0 50.0 1.0) (30.0 50.0 1.0))"
      "(1 4 5.3 5.0 (0.0 50.0 1.0) (30.0 50.0 1.0))")
     ("(cut (list '(0.0 5.0 0.0) '(20.0 5.0 0.0))) (cut (list '(0.0 9.0 0.0) '(20.0 9.0 0.0))) (list (rem (cdr (assoc 91 (entget (entnext)))) 2) (rem (cdr (assoc 91 (entget (entlast)))) 2) (/= (cdr (assoc 1 (entget (entnext)))) (cdr (assoc 1 (entget (entlast))))))"
      "(0 1 T)"
      "(0 0 T)")
     ("(run (list \"_.UCS\" \"_3\" '(5.0 5.0 2.0) '(5.0 6.0 2.0) '(4.0 5.0 2.0))) (cut (list '(0.0 0.0 0.0) '(10.0 0.0 0.0)))"
      "(1 5 5.0 5.0 (5.0 5.0 2.0) (5.0 15.0 2.0))"
      "(1 4 5.0 5.0 (5.0 5.0 2.0) (5.0 15.0 2.0))"))))

(test sections-that-are-drawn
  ;; the last point is the side it is seen from
  (%section-commands-give
   '(("(cut (list \"_D\" '(0.0 0.0 0.0) '(10.0 0.0 0.0) \"\" '(5.0 5.0 0.0)))"
      "(1 5 5.0 5.0 (0.0 0.0 0.0) (10.0 0.0 0.0))"
      "(1 4 5.0 5.0 (0.0 0.0 0.0) (10.0 0.0 0.0))")
     ("(cut (list \"_D\" '(0.0 0.0 0.0) '(10.0 0.0 0.0) '(10.0 5.0 0.0) '(20.0 5.0 0.0) \"\" '(5.0 -5.0 0.0)))"
      "(1 1 5.0 5.0 (0.0 0.0 0.0) (10.0 0.0 0.0) (10.0 5.0 0.0) (20.0 5.0 0.0))"
      "(1 0 5.0 5.0 (0.0 0.0 0.0) (10.0 0.0 0.0) (10.0 5.0 0.0) (20.0 5.0 0.0))")
     ("(cut (list \"_D\" '(0.0 0.0 0.0) '(10.0 0.0 0.0) '(20.0 0.0 0.0) \"\" '(5.0 5.0 0.0)))"
      "(1 5 5.0 5.0 (0.0 0.0 0.0) (20.0 0.0 0.0))"
      "(1 4 5.0 5.0 (0.0 0.0 0.0) (20.0 0.0 0.0))")
     ("(cut (list \"_D\" '(0.0 0.0 0.0) '(10.0 0.0 0.0) '(10.0 5.0 0.0) '(20.0 5.0 0.0) \"\" '(30.0 3.0 0.0)))"
      "(1 1 5.0 5.0 (0.0 0.0 0.0) (10.0 0.0 0.0) (10.0 5.0 0.0) (20.0 5.0 0.0))"
      "(1 4 5.0 5.0 (0.0 0.0 0.0) (10.0 0.0 0.0) (10.0 5.0 0.0) (20.0 5.0 0.0))"))))

(test orthographic-sections
  ;; through the middle of the solids, or of the limits
  (%section-commands-give
   '(("(box '(0.0 0.0 0.0) '(20.0 10.0 5.0)) (cut (list \"_O\" \"_F\"))"
      "(1 5 3.25 3.25 (-2.0 5.0 2.5) (22.0 5.0 2.5))"
      "(1 4 3.25 3.25 (0.0 5.0 2.5) (20.0 5.0 2.5))")
     ("(box '(0.0 0.0 0.0) '(20.0 10.0 5.0)) (cut (list \"_O\" \"_A\"))"
      "(1 1 3.25 3.25 (-2.0 5.0 2.5) (22.0 5.0 2.5))"
      "(1 0 3.25 3.25 (0.0 5.0 2.5) (20.0 5.0 2.5))")
     ("(box '(0.0 0.0 0.0) '(20.0 10.0 5.0)) (cut (list \"_O\" \"_T\"))"
      "(1 5 6.5 6.5 (-2.0 5.0 2.5) (22.0 5.0 2.5))"
      "(1 4 6.5 6.5 (0.0 5.0 2.5) (20.0 5.0 2.5))")
     ("(box '(0.0 0.0 0.0) '(20.0 10.0 5.0)) (cut (list \"_O\" \"_B\"))"
      "(1 1 6.5 6.5 (-2.0 5.0 2.5) (22.0 5.0 2.5))"
      "(1 0 6.5 6.5 (0.0 5.0 2.5) (20.0 5.0 2.5))")
     ("(box '(0.0 0.0 0.0) '(20.0 10.0 5.0)) (cut (list \"_O\" \"_L\"))"
      "(1 1 3.25 3.25 (10.0 -1.0 2.5) (10.0 11.0 2.5))"
      "(1 0 3.25 3.25 (10.0 0.0 2.5) (10.0 10.0 2.5))")
     ("(box '(0.0 0.0 0.0) '(20.0 10.0 5.0)) (cut (list \"_O\" \"_R\"))"
      "(1 5 3.25 3.25 (10.0 -1.0 2.5) (10.0 11.0 2.5))"
      "(1 4 3.25 3.25 (10.0 0.0 2.5) (10.0 10.0 2.5))")
     ("(cut (list \"_O\" \"_F\"))"
      "(1 5 252.0 252.0 (-42.0 148.5 210.0) (462.0 148.5 210.0))"
      "(1 4 252.0 252.0 (-42.0 148.5 210.0) (462.0 148.5 210.0))")
     ("(run (list \"_.UCS\" \"_3\" '(5.0 5.0 2.0) '(5.0 6.0 2.0) '(4.0 5.0 2.0))) (box '(0.0 0.0 0.0) '(20.0 10.0 5.0)) (cut (list \"_O\" \"_F\"))"
      "(1 5 3.25 3.25 (0.0 9.0 4.5) (0.0 21.0 4.5))"
      "(1 4 3.25 3.25 (0.0 5.0 4.5) (0.0 25.0 4.5))"))))

(test types-of-sections
  ;; AutoCAD goes on with the type
  (%section-commands-give
   '(("(box '(0.0 0.0 0.0) '(20.0 10.0 5.0)) (cut (list \"_T\" \"_S\" '(0.0 5.0 0.0) '(20.0 5.0 0.0)))"
      "(2 5 5.75 0.75 (0.0 5.0 0.0) (20.0 5.0 0.0) (20.0 5.4 0.0) (0.0 5.4 0.0))"
      "(2 4 5.75 0.75 (0.0 5.0 0.0) (20.0 5.0 0.0) (20.0 5.4 0.0) (0.0 5.4 0.0))")
     ("(cut (list \"_T\" \"_S\" '(0.0 5.0 0.0) '(20.0 5.0 0.0))) (cut (list '(0.0 5.0 0.0) '(10.0 5.0 0.0)))"
      "(2 5 5.0 5.0 (0.0 5.0 0.0) (10.0 5.0 0.0) (10.0 5.4 0.0) (0.0 5.4 0.0))"
      "(1 4 5.0 5.0 (0.0 5.0 0.0) (10.0 5.0 0.0))")
     ("(cut (list \"_T\" \"_B\" '(0.0 5.0 0.0) '(10.0 5.0 0.0)))"
      "(2 5 5.0 5.0 (0.0 5.0 0.0) (10.0 5.0 0.0) (10.0 15.0 0.0) (0.0 15.0 0.0))" :other)
     ("(cut (list \"_T\" \"_V\" \"_D\" '(0.0 0.0 0.0) '(10.0 0.0 0.0) '(10.0 5.0 0.0) '(20.0 5.0 0.0) \"\" '(5.0 8.0 0.0)))"
      "(4 5 5.0 5.0 (0.0 0.0 0.0) (10.0 0.0 0.0) (10.0 5.0 0.0) (20.0 5.0 0.0) (20.0 20.0 0.0) (0.0 20.0 0.0))" :other))))

(test live-sections-and-jogs
  ;; SECTIONPLANEJOG is a command of AutoCAD
  (%section-commands-give
   '(("(line) (run (list \"_.LIVESECTION\" (entlast))) (setq a (cadr (told (entlast)))) (run (list \"_.LIVESECTION\" (entlast))) (list a (cadr (told (entlast))))"
      "(4 5)"
      "(5 4)")
     ("(line) (run (list \"_.SECTIONPLANEJOG\" (entlast) '(5.0 5.0 0.0))) (told (entlast))"
      "(1 5 5.0 5.0 (0.0 5.0 0.0) (5.0 5.0 0.0) (5.0 10.0 0.0) (20.0 10.0 0.0))" :other))))
