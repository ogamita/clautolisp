(in-package #:clautolisp.autolisp-builtins-core.tests)

(in-suite autolisp-builtins-core-suite)

;;;; -OVERKILL as AutoCAD 2022 does it: the expected values are its answers in probes/sunset/probe-overkill.lsp,
;;;; probe-overkill-2.lsp and overkill-options.lsp.

(defparameter +overkill-prelude+ "(setvar \"CMDECHO\" 0) (setvar \"OSMODE\" 0)
  (defun rn (x) (cond ((= 'REAL (type x)) (/ (fix (+ (* 1000.0 x) (if (< x 0) -0.5 0.5))) 1000.0)) ((and x (listp x)) (cons (rn (car x)) (rn (cdr x)))) (T x)))
  (defun li (x0 y0 x1 y1 more) (append (list '(0 . \"LINE\")) more (list (list 10 x0 y0 0.0) (list 11 x1 y1 0.0))))
  (defun ar (r a b) (list '(0 . \"ARC\") '(10 0.0 0.0 0.0) (cons 40 r) (cons 50 a) (cons 51 b)))
  (defun ci (r) (list '(0 . \"CIRCLE\") '(10 0.0 0.0 0.0) (cons 40 r)))
  (defun pl (closed pts) (append (list '(0 . \"LWPOLYLINE\") '(100 . \"AcDbEntity\") '(100 . \"AcDbPolyline\") (cons 90 (length pts)) (cons 70 closed))
    (apply (function append) (mapcar (function (lambda (p) (list (list 10 (car p) (cadr p)) (cons 42 (if (caddr p) (caddr p) 0.0))))) pts))))
  (defun sh (e / k) (setq k (cdr (assoc 0 (entget e))))
    (cons (substr k 1 2) (apply (function append) (mapcar (function (lambda (g) (cond ((member (car g) '(10 11)) (list (rn (list (cadr g) (caddr g))))) ((and (= (car g) 42) (/= 0.0 (cdr g))) (list (rn (cdr g))))
      ((or (and (= k \"LWPOLYLINE\") (= 70 (car g))) (and (member k '(\"ARC\" \"CIRCLE\")) (member (car g) '(40 50 51)))) (list (rn (cdr g))))))) (entget e)))))
  (defun ok (objects options / made set n mark r e)
    (setq set (ssadd) n 0)
    (foreach l objects (setq n (1+ n)) (entmake l) (setq made (cons (cons n (entlast)) made)) (ssadd (entlast) set))
    (entmake '((0 . \"POINT\") (8 . \"MARK\") (10 -500.0 -500.0 0.0))) (setq mark (entlast) e mark)
    (command \"_.-OVERKILL\" set \"\") (if options (apply (function command) options)) (if (/= 0 (logand 3 (getvar \"CMDACTIVE\"))) (command \"\"))
    (foreach m made (if (entget (cdr m)) (progn (setq r (cons (cons (car m) (sh (cdr m))) r)) (entdel (cdr m)))))
    (setq n nil)
    (while (setq e (entnext e)) (setq n (cons (cons 'new (sh e)) n)) (entdel e)) (entdel mark)
    (append r (reverse n)))")

(defun %overkill-print (dialect source)
  (%activex-print dialect (format nil "(progn ~A ~A)" +overkill-prelude+ source)))

(defmacro %overkills (&rest rows)
  "Each row: the objects, the options or NIL, and what AutoCAD leaves: the number of each object and its shape."
  `(progn ,@(loop for (objects options expected) in rows
                  collect `(is (equal ,expected (%overkill-print :autocad-2022 ,(format nil "(ok (list ~A) ~A)" objects (or options "nil"))))))))

(test overkill-of-lines-and-arcs
  (%overkills
   ("(li 0.0 0.0 20.0 0.0 nil) (li 0.0 0.0 20.0 0.0 nil) (li 20.0 0.0 0.0 0.0 nil)" nil "((1 \"LI\" (0.0 0.0) (20.0 0.0)))")
   ;; other properties
   ("(li 0.0 0.0 20.0 0.0 '((62 . 1))) (li 0.0 0.0 20.0 0.0 '((62 . 256))) (li 0.0 0.0 20.0 0.0 nil)" nil
    "((1 \"LI\" (0.0 0.0) (20.0 0.0)) (2 \"LI\" (0.0 0.0) (20.0 0.0)))")
   ;; the one that begins first stays, in its own direction
   ("(li 5.0 0.0 10.0 0.0 nil) (li 0.0 0.0 20.0 0.0 nil)" nil "((2 \"LI\" (0.0 0.0) (20.0 0.0)))")
   ("(li 10.0 0.0 0.0 0.0 nil) (li 5.0 0.0 20.0 0.0 nil)" nil "((1 \"LI\" (20.0 0.0) (0.0 0.0)))")
   ("(li 0.0 20.0 0.0 5.0 nil) (li 0.0 10.0 0.0 0.0 nil)" nil "((2 \"LI\" (0.0 20.0) (0.0 0.0)))")
   ("(li 10.0 0.0 20.0 0.0 nil) (li 0.0 0.0 10.0 0.0 nil) (li 20.0 0.0 30.0 0.0 nil)" nil "((2 \"LI\" (0.0 0.0) (30.0 0.0)))")
   ("(li 0.0 0.0 10.0 0.0 nil) (li 10.001 0.0 20.0 0.0 nil)" nil "((1 \"LI\" (0.0 0.0) (10.0 0.0)) (2 \"LI\" (10.001 0.0) (20.0 0.0)))")
   ("(li 5.0 0.0 5.0 0.0 nil) (li 0.0 0.0 20.0 0.0 nil)" nil "((1 \"LI\" (5.0 0.0) (5.0 0.0)) (2 \"LI\" (0.0 0.0) (20.0 0.0)))")
   ("(ar 10.0 0.0 1.0) (ar 10.0 6.0 0.5)" nil "((2 \"AR\" (0.0 0.0) 10.0 6.0 1.0))")
   ("(ar 10.0 2.0 3.0) (ar 10.0 1.0 2.0) (ar 10.0 0.0 1.0)" nil "((3 \"AR\" (0.0 0.0) 10.0 0.0 3.0))")
   ("(ar 10.0 0.0 3.5) (ar 10.0 3.0 0.5)" nil "((NEW \"CI\" (0.0 0.0) 10.0))")
   ("(ar 10.0 0.0 1.0) (ci 10.0) (ci 10.0) (ci 5.0)" nil "((2 \"CI\" (0.0 0.0) 10.0) (4 \"CI\" (0.0 0.0) 5.0))")))

(test overkill-of-polylines
  (%overkills
   ("(pl 0 '((0.0 0.0) (5.0 0.0) (5.0 0.0) (10.0 0.0) (10.0 10.0) (10.0 10.0)))" nil "((1 \"LW\" 0 (0.0 0.0) (10.0 0.0) (10.0 10.0)))")
   ("(pl 0 '((0.0 0.0) (10.0 0.0) (5.0 0.0) (5.0 5.0)))" nil "((1 \"LW\" 0 (5.0 0.0) (5.0 5.0)) (NEW \"LW\" 0 (0.0 0.0) (10.0 0.0)))")
   ("(pl 1 '((5.0 0.0) (10.0 0.0) (10.0 10.0) (0.0 10.0) (0.0 0.0)))" nil
    "((1 \"LW\" 0 (10.0 0.0) (10.0 10.0) (0.0 10.0) (0.0 0.0) (10.0 0.0)))")
   ("(pl 0 '((0.0 0.0) (10.0 0.0) (10.0 10.0))) (li 2.0 0.0 6.0 0.0 nil) (li 5.0 0.0 20.0 0.0 nil) (li 10.0 10.0 10.0 20.0 nil)" nil
    "((1 \"LW\" 0 (10.0 0.0) (10.0 20.0)) (NEW \"LI\" (0.0 0.0) (20.0 0.0)))")
   ;; a polyline before an equal line
   ("(li 0.0 0.0 10.0 0.0 nil) (pl 1 '((0.0 0.0) (10.0 0.0) (10.0 10.0) (0.0 10.0)))" nil
    "((2 \"LW\" 1 (0.0 0.0) (10.0 0.0) (10.0 10.0) (0.0 10.0)))")
   ;; the end of a closed one goes on over its first vertex
   ("(pl 1 '((0.0 0.0) (10.0 0.0) (10.0 10.0) (0.0 10.0))) (li 10.0 -5.0 10.0 20.0 nil)" nil
    "((1 \"LW\" 0 (10.0 10.0) (0.0 10.0) (0.0 0.0) (10.0 0.0)) (2 \"LI\" (10.0 -5.0) (10.0 20.0)))")
   ("(pl 1 '((0.0 0.0) (10.0 0.0) (10.0 10.0) (0.0 10.0))) (pl 1 '((10.0 0.0) (20.0 0.0) (20.0 10.0) (10.0 10.0)))" nil
    "((1 \"LW\" 0 (20.0 10.0) (0.0 10.0) (0.0 0.0)) (2 \"LW\" 0 (20.0 0.0) (20.0 10.0)) (NEW \"LW\" 0 (10.0 0.0) (10.0 10.0)) (NEW \"LI\" (0.0 0.0) (20.0 0.0)))")
   ("(pl 0 '((0.0 5.0) (0.0 0.0) (10.0 0.0) (10.0 5.0))) (li -5.0 0.0 20.0 0.0 nil)" nil
    "((1 \"LW\" 0 (10.0 0.0) (10.0 5.0)) (2 \"LI\" (-5.0 0.0) (20.0 0.0)) (NEW \"LW\" 0 (0.0 5.0) (0.0 0.0)))")
   ;; arcs of one circle
   ("(pl 0 '((10.0 0.0 0.198912367379658) (7.0710678118654755 7.0710678118654755 0.198912367379658) (0.0 10.0) (-10.0 10.0)))" nil
    "((1 \"LW\" 0 (10.0 0.0) 0.414 (0.0 10.0) (-10.0 10.0)))")
   ("(pl 0 '((10.0 0.0 0.41421356237309503) (0.0 10.0) (-10.0 10.0))) (ar 10.0 0.5 1.0)" nil
    "((1 \"LW\" 0 (10.0 0.0) 0.414 (0.0 10.0) (-10.0 10.0)))")
   ("(pl 1 '((10.0 0.0 1.0) (-10.0 0.0 1.0))) (ci 10.0)" nil "((2 \"CI\" (0.0 0.0) 10.0))")
   ;; AutoCAD opens the donut, of which half is lost
   ("(pl 1 '((10.0 0.0 1.0) (-10.0 0.0 1.0))) (ar 10.0 0.5 1.0)" nil "((1 \"LW\" 1 (10.0 0.0) 1.0 (-10.0 0.0) 1.0))")))

(test overkill-options
  (let ((lines "(li 0.0 0.0 10.0 0.0 nil) (li 5.0 0.0 20.0 0.0 nil) (li 6.0 0.0 8.0 0.0 nil) (li 20.0 0.0 30.0 0.0 nil)")
        (square "(pl 1 '((0.0 0.0) (10.0 0.0) (10.0 10.0) (0.0 10.0)))"))
    (flet ((left (objects options) (%overkill-print :autocad-2022 (format nil "(ok (list ~A) '(~A))" objects options))))
      (is (equal "((1 \"LI\" (0.0 0.0) (10.0 0.0)) (2 \"LI\" (5.0 0.0) (20.0 0.0)) (3 \"LI\" (6.0 0.0) (8.0 0.0)) (4 \"LI\" (20.0 0.0) (30.0 0.0)))"
                 (left lines "\"_T\" \"_N\" \"\"")))
      (is (equal "((1 \"LI\" (0.0 0.0) (20.0 0.0)) (4 \"LI\" (20.0 0.0) (30.0 0.0)))" (left lines "\"_E\" \"_N\" \"\"")))
      (is (equal "((1 \"LI\" (0.0 0.0) (30.0 0.0)))" (left lines "\"_D\"")))
      (is (equal "((1 \"LW\" 1 (0.0 0.0) (10.0 0.0) (10.0 10.0) (0.0 10.0)) (2 \"LI\" (-5.0 0.0) (20.0 0.0)))"
                 (left (concatenate 'string square "(li -5.0 0.0 20.0 0.0 nil)") "\"_P\" \"_B\" \"_N\" \"\" \"\"")))
      (is (equal "((1 \"LW\" 1 (0.0 0.0) (10.0 0.0) (10.0 10.0) (0.0 10.0)))"
                 (left (concatenate 'string square "(li 2.0 0.0 6.0 0.0 nil)") "\"_P\" \"_B\" \"_N\" \"\" \"\"")))
      (is (equal "((1 \"LW\" 0 (0.0 0.0) (5.0 0.0) (10.0 0.0)) (2 \"LI\" (2.0 0.0) (6.0 0.0)))"
                 (left "(pl 0 '((0.0 0.0) (5.0 0.0) (10.0 0.0))) (li 2.0 0.0 6.0 0.0 nil)" "\"_P\" \"_N\" \"\"")))
      (is (equal "((1 \"AR\" (0.0 0.0) 100.0 0.0 2.0))" (left "(ar 100.0 0.0 1.0) (ar 100.0 1.0005 2.0)" "\"_O\" 0.001 \"\"")))
      ;; one property, or all
      (let ((colours "(li 0.0 0.0 20.0 0.0 '((62 . 1))) (li 0.0 0.0 20.0 0.0 '((62 . 2))) (li 0.0 0.0 20.0 0.0 '((370 . 50)))"))
        (is (equal "((1 \"LI\" (0.0 0.0) (20.0 0.0)) (3 \"LI\" (0.0 0.0) (20.0 0.0)))" (left colours "\"_I\" \"_C\" \"\"")))
        (is (equal "((1 \"LI\" (0.0 0.0) (20.0 0.0)))" (left colours "\"_I\" \"_A\" \"\""))))))
  ;; they are kept for the next time
  (is (equal "(1 1 2)" (%overkill-print :autocad-2022
                                        "(progn (setq l (list (li 0.0 0.0 20.0 0.0 '((62 . 1))) (li 0.0 0.0 20.0 0.0 nil)))
                                           (mapcar 'length (list (ok l '(\"_I\" \"_C\" \"\")) (ok l nil) (ok l '(\"_I\" \"_N\" \"\")))))"))))

(test overkill-keeps-what-others-hold
  (flet ((left (objects hold)
           (%overkill-print :autocad-2022
                            (format nil "(progn (setvar \"DIMASSOC\" 2) (setq es nil s (ssadd)) (foreach l (list ~A) (entmake l) (setq es (append es (list (entlast)))) (ssadd (entlast) s))
                                          (defun dm (e x) (command \"_.DIMLINEAR\" \"\" (list e (list x 0.0 0.0)) '(10.0 5.0 0.0)))
                                          ~A (command \"_.-OVERKILL\" s \"\" \"\") (mapcar '(lambda (e) (if (entget e) (sh e))) es))" objects hold))))
    (let ((equal "(li 0.0 0.0 20.0 0.0 nil) (li 0.0 0.0 20.0 0.0 nil)") (overlap "(li 0.0 0.0 10.0 0.0 nil) (li 5.0 0.0 20.0 0.0 nil)"))
      (is (equal "(nil (\"LI\" (0.0 0.0) (20.0 0.0)))" (left equal "(dm (cadr es) 5.0)")))
      (is (equal "(nil (\"LI\" (0.0 0.0) (20.0 0.0)))" (left equal "(command \"_.-GROUP\" \"_C\" \"OKG\" \"\" (cadr es) \"\")")))
      ;; it is not lengthened, and not taken away
      (is (equal "((\"LI\" (0.0 0.0) (10.0 0.0)) (\"LI\" (5.0 0.0) (20.0 0.0)))" (left overlap "(dm (car es) 2.0)")))
      (is (equal "((\"LI\" (0.0 0.0) (20.0 0.0)) (\"LI\" (5.0 0.0) (20.0 0.0)))" (left overlap "(dm (cadr es) 15.0)"))))))

(test overkill-in-bricscad
  ;; BricsCAD V25 and V27, the same probes
  (loop for (objects expected) in
        '(;; a point on a line
          ("(li 5.0 0.0 5.0 0.0 nil) (li 0.0 0.0 20.0 0.0 nil) (li 50.0 0.0 50.0 0.0 nil)"
           "((2 \"LI\" (0.0 0.0) (20.0 0.0)) (3 \"LI\" (50.0 0.0) (50.0 0.0)))")
          ;; the first made stays
          ("(li 0.0 0.0 10.0 0.0 nil) (li 0.0 0.0 20.0 0.0 nil)" "((1 \"LI\" (0.0 0.0) (20.0 0.0)))")
          ("(li 0.0 0.0 10.0 0.0 nil) (pl 1 '((0.0 0.0) (10.0 0.0) (10.0 10.0) (0.0 10.0)))"
           "((1 \"LI\" (0.0 0.0) (10.0 0.0)) (2 \"LW\" 0 (10.0 0.0) (10.0 10.0) (0.0 10.0) (0.0 0.0)))")
          ;; a side stays in its polyline, or becomes one
          ("(pl 0 '((0.0 0.0) (10.0 0.0) (10.0 10.0))) (li 2.0 0.0 6.0 0.0 nil) (li 5.0 0.0 20.0 0.0 nil) (li 10.0 10.0 10.0 20.0 nil)"
           "((1 \"LW\" 0 (10.0 0.0) (10.0 20.0)) (NEW \"LW\" 0 (0.0 0.0) (20.0 0.0)))")
          ("(pl 1 '((0.0 0.0) (10.0 0.0) (10.0 10.0) (0.0 10.0))) (pl 1 '((10.0 0.0) (20.0 0.0) (20.0 10.0) (10.0 10.0)))"
           "((1 \"LW\" 0 (20.0 10.0) (0.0 10.0) (0.0 0.0) (20.0 0.0)) (2 \"LW\" 0 (20.0 0.0) (20.0 10.0)) (NEW \"LW\" 0 (10.0 0.0) (10.0 10.0)))")
          ;; equal outlines
          ("(pl 1 '((0.0 0.0) (10.0 0.0) (10.0 10.0) (0.0 10.0))) (pl 1 '((10.0 0.0) (10.0 10.0) (0.0 10.0) (0.0 0.0)))"
           "((1 \"LW\" 1 (0.0 0.0) (10.0 0.0) (10.0 10.0) (0.0 10.0)))")
          ("(pl 1 '((0.0 0.0) (10.0 0.0) (10.0 10.0) (0.0 10.0))) (pl 1 '((0.0 10.0) (10.0 10.0) (10.0 0.0) (0.0 0.0)))"
           "((1 \"LW\" 1 (0.0 0.0) (10.0 0.0) (10.0 10.0) (0.0 10.0)))")
          ;; circles
          ("(pl 1 '((10.0 0.0 1.0) (-10.0 0.0 1.0)))" "((NEW \"CI\" (0.0 0.0) 10.0))")
          ("(pl 0 '((10.0 0.0 1.0) (-10.0 0.0))) (ar 10.0 3.0 0.5)" "((NEW \"CI\" (0.0 0.0) 10.0))"))
        do (is (equal expected (%overkill-print :bricscad-v27 (format nil "(ok (list ~A) nil)" objects)))))
  ;; what a dimension holds is not lengthened, and not taken
  (is (equal "((\"LI\" (0.0 0.0) (10.0 0.0)) (\"LI\" (5.0 0.0) (20.0 0.0)))"
             (%overkill-print :bricscad-v27
                              "(progn (setvar \"DIMASSOC\" 2) (setq es nil s (ssadd))
                                 (foreach l (list (li 0.0 0.0 10.0 0.0 nil) (li 5.0 0.0 20.0 0.0 nil)) (entmake l) (setq es (append es (list (entlast)))) (ssadd (entlast) s))
                                 (command \"_.DIMLINEAR\" \"\" (list (cadr es) '(15.0 0.0 0.0)) '(10.0 5.0 0.0))
                                 (command \"_.-OVERKILL\" s \"\" \"\") (mapcar '(lambda (e) (if (entget e) (sh e))) es))"))))
