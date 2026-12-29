;;;; align-space-tests.lisp -- ALIGNSPACE and MVSETUP. The values are those of BricsCAD V25
;;;; (probe-align-space.lsp, -2, -3 and -4, 2026-12-29).

(in-package #:clautolisp.autolisp-builtins-core.tests)

(in-suite autolisp-builtins-core-suite)

(defparameter +two-viewports+
  "(setvar \"CMDECHO\" 0) (setvar \"OSMODE\" 0)
(entmake '((0 . \"LINE\") (10 0.0 0.0 0.0) (11 100.0 0.0 0.0))) (entmake '((0 . \"CIRCLE\") (10 100.0 50.0 0.0) (40 . 5.0)))
(setvar \"TILEMODE\" 0)
(defun vps (/ q i e r) (if (setq q (ssget \"_X\" '((0 . \"VIEWPORT\") (67 . 1)))) (progn (setq i 0) (repeat (sslength q) (setq e (ssname q i) i (1+ i)) (if (/= 1 (cdr (assoc 69 (entget e)))) (setq r (cons e r)))))) r)
(foreach e (vps) (command \"_.ERASE\" e \"\"))
(command \"_.MVIEW\" '(1.0 1.0) '(5.0 4.0)) (setq v1 (entlast))
(command \"_.MVIEW\" '(6.0 1.0) '(10.0 4.0)) (setq v2 (entlast))
(defun vn (e) (cdr (assoc 69 (entget e))))
(defun in (e) (command \"_.MSPACE\") (setvar \"CVPORT\" (vn e)))
(defun to (e) (setvar \"CVPORT\" (vn e)) nil)
(in v1) (command \"_.ZOOM\" \"_C\" '(50.0 30.0 0.0) 60.0) (in v2) (command \"_.ZOOM\" \"_C\" '(80.0 40.0 0.0) 90.0) (command \"_.PSPACE\")
(defun rd (x) (cond ((= 'REAL (type x)) (/ (fix (+ (* 1000.0 x) (if (< x 0) -0.5 0.5))) 1000.0)) ((listp x) (mapcar 'rd x)) (T x)))
(defun view (e / d) (setq d (entget e)) (rd (list (cadr (assoc 12 d)) (caddr (assoc 12 d)) (cdr (assoc 45 d)) (cdr (assoc 51 d)))))
(defun place (e / d) (setq d (entget e)) (rd (list (cadr (assoc 10 d)) (caddr (assoc 10 d)) (cdr (assoc 40 d)) (cdr (assoc 41 d)))))
(defun fed (n toks / v) (setq st nil) (command n)
  (foreach k toks (if (/= 0 (logand 3 (getvar \"CMDACTIVE\"))) (progn (setq v (if (or (= 'SYM (type k)) (and (listp k) (not (numberp (car k))))) (eval k) k)) (if v (command v)))) (setq st (cons (getvar \"CVPORT\") st)))
  (repeat 6 (if (/= 0 (logand 3 (getvar \"CMDACTIVE\"))) (command))))
(defun al (toks) (fed \"_.ALIGNSPACE\" toks))
(defun mv (toks) (fed \"_.MVSETUP\" toks))"
  "Two viewports, 4 x 3 at (3 2.5) and at (8 2.5), that show (50 30) at a height of 60 and (80 40) at one of 90; the second is the last one that
was current. (al ANSWERS) and (mv ANSWERS) give the commands their answers one at a time; one that is a call only runs between two answers.")

(defun %views-give (cases)
  "CASES are lists (SOURCE EXPECTED)."
  (loop for (source expected) in cases
        for value = (%dialect-print :bricscad-v25 (format nil "(progn ~A ~A)" +two-viewports+ source))
        do (is (string-equal expected value) "~A~%gave ~A, not ~A" source value expected)))

(test alignspace-moves-scales-and-turns-a-view
  (%views-give
   '(("(list (view v1) (view v2))" "((50.0 30.0 60.0 0.0) (80.0 40.0 90.0 0.0))")
     ;; one point: the scale stays
     ("(progn (al '((40 20) \"\" (2 2) \"\")) (list (view v1) (view v2) (getvar \"CVPORT\")))" "((50.0 30.0 60.0 0.0) (220.0 35.0 90.0 0.0) 1)")
     ("(progn (al '((40 20) (60 20) (2 2) (4 2) \"\")) (view v2))" "(100.0 25.0 30.0 0.0)")
     ("(progn (al '((40 20) (60 20) (2 1.5) (2 3.5) \"\")) (view v2))" "(40.0 50.0 30.0 1.571)")
     ;; it ends in the viewport where it began
     ("(progn (in v1) (al '((40 20) (60 30) (2 2) (3 3) \"\")) (list (view v1) (view v2) (= (vn v1) (getvar \"CVPORT\"))))"
      "((47.434 39.528 47.434 0.322) (80.0 40.0 90.0 0.0) T)")
     ;; the same point twice: from the first one again
     ("(progn (al '((40 20) (40 20) (40 20) (60 20) (2 2) (2 2) (2 2) (4 2) \"\")) (view v2))" "(100.0 25.0 30.0 0.0)")
     ;; RETURN: no point of the model is the origin, no point of the sheet nothing
     ("(progn (al '(\"\" (2 2) (4 2) \"\")) (view v2))" "(180.0 15.0 90.0 0.0)")
     ("(progn (al '((40 20) \"\" \"\")) (view v2))" "(80.0 40.0 90.0 0.0)")
     ("(progn (al '((40 20) (60 20) (2 2) \"\")) (list (view v2) (getvar \"CVPORT\")))" "((80.0 40.0 90.0 0.0) 1)")
     ;; also when it is locked
     ("(progn (command \"_.MVIEW\" \"_L\" \"_ON\" v2 \"\") (al '((40 20) \"\" (2 2) \"\")) (view v2))" "(220.0 35.0 90.0 0.0)")
     ;; all at once, and in the UCS of the viewport
     ("(progn (command \"_.ALIGNSPACE\" '(40 20) '(60 20) '(2 2) '(4 2) \"\") (view v2))" "(100.0 25.0 30.0 0.0)")
     ("(progn (in v2) (command \"_.UCS\" \"_Z\" \"90\") (command \"_.PSPACE\") (al '((40 20) \"\" (7 2) \"\")) (view v2))" "(10.0 55.0 90.0 0.0)"))))

(test mvsetup-aligns-and-turns-views
  (%views-give
   '(("(progn (mv '(\"_A\" \"_H\" (60 20) (to v1) (50 40) \"\" \"\")) (list (view v1) (view v2) (getvar \"CVPORT\") (= (vn v2) (nth 4 st)) (= (vn v1) (nth 2 st))))"
      "((50.0 53.333 60.0 0.0) (80.0 40.0 90.0 0.0) 1 T T)")
     ("(progn (mv '(\"_A\" \"_V\" (60 20) (to v1) (50 40) \"\" \"\")) (view v1))" "(-36.667 30.0 60.0 0.0)")
     ("(progn (mv '(\"_A\" \"_A\" (60 20) (to v1) (50 40) \"1.0\" \"45\" \"\" \"\")) (view v1))" "(-37.138 52.862 60.0 0.0)")
     ("(progn (mv '(\"_A\" \"_A\" (60 20) (to v1) (50 40) (60 20) (63 24) (60 30) \"\" \"\")) (view v1))" "(-40.0 53.333 60.0 0.0)")
     ;; a point of the same viewport is refused
     ("(progn (mv '(\"_A\" \"_H\" (3 2) (7 3) \"\" \"\")) (list (view v1) (view v2)))" "((50.0 30.0 60.0 0.0) (80.0 40.0 90.0 0.0))")
     ;; Rotate turns about the middle; the base point counts for an angle by a point
     ("(progn (mv '(\"_A\" \"_R\" (60 20) \"30\" \"\" \"\")) (view v2))" "(49.282 74.641 90.0 0.524)")
     ("(progn (repeat 2 (mv '(\"_A\" \"_R\" (60 20) \"30\" \"\" \"\"))) (view v2))" "(49.282 74.641 90.0 0.524)")
     ("(progn (mv '(\"_A\" \"_R\" (60 20) (70 30) \"\" \"\")) (view v2))" "(28.284 84.853 90.0 0.785)")
     ("(progn (mv '(\"_A\" \"_R\" (60 20) \"\" \"\" \"\")) (view v2))" "(80.0 40.0 90.0 0.0)")
     ("(progn (mv '(\"_A\" \"_R\" (60 20) \"30\" \"_R\" (60 20) \"60\" \"_U\" \"\" \"\")) (view v2))" "(49.282 74.641 90.0 0.524)")
     ("(progn (mv '(\"_A\" \"_R\" (60 20) \"30\" \"_R\" (60 20) \"60\" \"_U\" \"_U\" \"_U\" \"\" \"\")) (view v2))" "(80.0 40.0 90.0 0.0)")
     ("(progn (in v1) (mv '(\"_A\" \"_R\" (60 20) \"30\" \"\" \"\")) (list (view v1) (= (vn v1) (getvar \"CVPORT\"))))" "((28.301 50.981 60.0 0.524) T)")
     ;; cancelled while it waits for a point: back to the sheet
     ("(progn (mv '(\"_A\" \"_R\")) (list (/= 1 (car st)) (getvar \"CVPORT\")))" "(T 1)"))))

(test mvsetup-scales-and-makes-viewports
  (flet ((made (answers) (format nil "(progn (mv (list ~A)) (mapcar 'place (vl-remove v1 (vl-remove v2 (vps)))))" answers)))
    (%views-give
     (list '("(progn (mv '(\"_S\" v1 \"\" \"1\" \"20\" \"\")) (list (view v1) (view v2)))" "((50.0 30.0 60.0 0.0) (80.0 40.0 90.0 0.0))")
           '("(progn (mv '(\"_S\" v1 v2 \"\" \"\" \"2\" \"20\" \"\")) (list (view v1) (view v2)))" "((50.0 30.0 30.0 0.0) (80.0 40.0 30.0 0.0))")
           '("(progn (mv '(\"_S\" v1 v2 \"\" \"_I\" \"1\" \"20\" \"1\" \"10\" \"\")) (list (view v1) (view v2)))" "((50.0 30.0 60.0 0.0) (80.0 40.0 30.0 0.0))")
           '("(progn (mv '(\"_S\" v1 v2 \"\" \"_I\" \"1\" \"10\" \"1\" \"10\" \"_U\" \"\")) (list (view v1) (view v2)))" "((50.0 30.0 60.0 0.0) (80.0 40.0 90.0 0.0))")
           '("(progn (mv '(\"_S\" v1 \"\" \"\" \"\" \"\")) (view v1))" "(50.0 30.0 3.0 0.0)")
           ;; no units of the sheet: the command ends
           '("(progn (mv '(\"_S\" v1 \"\" \"0\" \"5\")) (list (view v1) (getvar \"CMDACTIVE\")))" "((50.0 30.0 60.0 0.0) 0)")
           (list (made "\"_C\" \"_C\" \"7\" \"1\" '(1 5) '(5 8) \"\"") "((3.0 6.5 4.0 3.0))")
           (list (made "\"_C\" \"\" \"1\" '(1 5) '(5 8) \"_U\" \"\"") "nil")
           (list (made "\"_C\" \"\" \"0\" \"\"") "nil")
           ;; rows of them, from the lower left one on
           (list (made "\"_C\" \"\" \"3\" '(1 5) '(5 8) \"2\" \"1\" \"0.5\" \"\" \"\"") "((1.875 6.5 1.75 3.0) (4.125 6.5 1.75 3.0))")
           (list (made "\"_C\" \"\" \"3\" '(1 5) '(5 8) \"0\" \"2\" \"-1\" \"2\" \"0\" \"0\" \"\"")
                 "((2.0 5.75 2.0 1.5) (4.0 5.75 2.0 1.5) (2.0 7.25 2.0 1.5) (4.0 7.25 2.0 1.5))")
           ;; the front, the right side, the top and one from the south-east
           '("(progn (mv '(\"_C\" \"\" \"2\" (1 5) (5 8) \"0.5\" \"0.25\" \"\")) (mapcar '(lambda (e) (append (place e) (view e) (rd (cdr (assoc 16 (entget e)))))) (vl-remove v1 (vl-remove v2 (vps)))))"
             "((1.875 5.688 1.75 1.375 52.5 0.0 84.15 0.0 0.0 -1.0 0.0) (4.125 5.688 1.75 1.375 27.5 0.0 44.079 0.0 1.0 0.0 0.0) (1.875 7.313 1.75 1.375 52.5 27.5 84.15 0.0 0.0 0.0 1.0) (4.125 7.313 1.75 1.375 56.569 -8.839 90.671 0.0 0.612 -0.612 0.5))")
           ;; Delete and Undo
           '("(progn (mv '(\"_C\" \"_D\" v1 \"\" \"\" \"0\" \"\")) (length (vps)))" "1")
           '("(progn (mv '(\"_C\" \"_D\" v1 \"\" \"_U\" \"\" \"0\" \"\")) (length (vps)))" "2")))))

(test mvsetup-in-the-model
  (flet ((sheet (answers) (format nil "(progn (setvar \"TILEMODE\" 1) (mv '~A) (list (cdr (assoc 0 (entget (entlast)))) (mapcar 'cdr (vl-remove-if '(lambda (g) (/= 10 (car g))) (entget (entlast)))) (getvar \"LUNITS\") (getvar \"LIMMAX\") (getvar \"TILEMODE\")))" answers)))
    (%views-give
     (list (list (sheet "(\"_N\" \"_M\" \"50\" \"0\" \"297\" \"210\")")
                 "(\"LWPOLYLINE\" ((0.0 0.0) (14850.0 0.0) (14850.0 10500.0) (0.0 10500.0)) 2 (14850.0 10500.0) 1)")
           (list (sheet "(\"_N\" \"\" \"_A\" \"48\" \"12\" \"8\")") "(\"LWPOLYLINE\" ((0.0 0.0) (576.0 0.0) (576.0 384.0) (0.0 384.0)) 4 (576.0 384.0) 1)")
           '("(progn (setvar \"TILEMODE\" 1) (mv '(\"_Y\" \"_A\" \"_R\" (60 20) \"30\" \"\" \"\")) (list (view v2) (getvar \"TILEMODE\")))" "((49.282 74.641 90.0 0.524) 0)")
           ;; ALIGNSPACE is not for the model, and nothing is aligned on a sheet without viewports
           '("(progn (setvar \"TILEMODE\" 1) (al '((40 20))) (getvar \"CMDACTIVE\"))" "0")
           '("(progn (command \"_.ERASE\" v1 v2 \"\") (mv '(\"_A\" \"_R\")) (getvar \"CMDACTIVE\"))" "0"))))
  ;; AutoCAD has them as programs in LISP, which COMMAND does not know
  (is (string-equal "((80.0 40.0 90.0 0.0) 1)"
                    (%dialect-print :autocad-2022 (format nil "(progn ~A (al '((40 20) \"\" (2 2) \"\")) (list (view v2) (getvar \"CVPORT\")))" +two-viewports+)))))

(test entmod-changes-nothing-of-a-viewport
  ;; probe-entmod-viewport.lsp: not even its layer or its extended data
  (loop with source = "(progn (regapp \"CLAL\") (setvar \"TILEMODE\" 0) (command \"_.MVIEW\" '(1.0 1.0) '(5.0 4.0)) (setq e (entlast) d (entget e))
 (defun em (l) (setvar \"ERRNO\" 0) (list (null (entmod l)) (getvar \"ERRNO\")))
 (list (em d) (em (subst '(45 . 60.0) (assoc 45 d) d)) (em (subst '(8 . \"NEW\") (assoc 8 d) d)) (em (list (cons -1 e) '(-3 (\"CLAL\" (1070 . 5))))) (equal d (entget e '(\"CLAL\"))) (tblsearch \"LAYER\" \"NEW\")
  (progn (setvar \"ERRNO\" 0) (null (entmake '((0 . \"VIEWPORT\") (100 . \"AcDbEntity\") (67 . 1) (100 . \"AcDbViewport\") (10 3.0 3.0 0.0) (40 . 2.0) (41 . 2.0) (68 . 1) (69 . 5))))) (getvar \"ERRNO\")))"
        for (dialect expected) in '((:autocad-2022 "((T 54) (T 54) (T 54) (T 54) T nil T 54)") (:bricscad-v25 "((T 0) (T 0) (T 0) (T 0) T nil nil 0)"))
        do (is (string-equal expected (%dialect-print dialect source)))))
