;;;; common-lisp-of-bricscad-tests.lisp -- UNTIL, DO and the functions of Common Lisp that BricsCAD has.
;;;; (probe-common-lisp-of-bricscad and -2 on BricsCAD V25, V26 and V27, 2026-12-27)

(in-package #:clautolisp.autolisp-builtins-core.tests)

(in-suite autolisp-builtins-core-suite)

(defun %bricscad-gives (cases)
  (loop for (value source) in cases
        for result = (%dialect-print :bricscad-v27 source)
        do (is (equal value result) "~A gives ~A, not ~A" source result value)))

(test until-and-do-of-bricscad
  (%bricscad-gives '(("T" "(progn (setq n 0) (until (> n 3) (setq n (1+ n))))") ("4" "(progn (setq n 0) (until (> n 3) (setq n (1+ n))) n)")
                     ("0" "(progn (setq n 0) (until T (setq n 9)) n)")
                     ("6" "(do ((i 0 (1+ i)) (s 0 (+ s i))) ((= i 4) s))") ("nil" "(do ((i 0 (1+ i))) ((= i 2)))")
                     ;; all the steps first, then the values; and the variables are those of the loop
                     ("(3 2)" "(do ((i 0 (1+ i)) (j 5 i)) ((> i 2) (list i j)))") ("(1 7)" "(progn (setq k 7) (do ((k 1) (m k)) (T (list k m))))")
                     ("77" "(progn (setq i 77) (do ((i 0 (1+ i))) ((> i 2))) i)") ("(NIL NIL)" "(do (a (b)) (T (list a b)))")
                     ("1" "(do ((5 0)) (T 1))"))))

(test a-program-may-define-until-and-do
  (dolist (dialect '(:bricscad-v27 :autocad-2022 :clautolisp))
    (dolist (name '("until" "do"))
      (is (equal "(MINE 1 2)" (%dialect-print dialect (format nil "(progn (defun ~A (a b) (list 'mine a b)) (~:*~A 1 (+ 1 1)))" name)))))))

(test until-and-do-in-a-function-called-often
  ;; often enough to be compiled
  (dolist (body '("(progn (until (> i 2) (setq i (1+ i) s (+ s i))) (list i s))" "(do ((k 0 (1+ k))) ((= k 3) (list i s)) (setq i (1+ i) s (+ s i)))"))
    (is (equal "(3 6)" (%dialect-print :bricscad-v27 (format nil "(progn (defun f (/ i s) (setq i 0 s 0) ~A) (repeat 300 (setq r (f))) r)" body))))))

(test names-of-bricscad-forms-elsewhere
  (dolist (name '("until" "do" "let"))
    (is (equal "(nil nil)" (%dialect-print :autocad-2022 (format nil "(list (type ~A) (boundp '~:*~A))" name))) "~A" name)
    (is (equal "(SUBR T)" (%dialect-print :bricscad-v27 (format nil "(list (type ~A) (boundp '~:*~A))" name))) "~A" name)
    (is (null (values (%rules-run :strict (format nil "(type ~A)" name)))) "~A" name)))

(test position-and-remove-of-bricscad-want-the-same-object
  (%bricscad-gives '(("(1 3)" "(remove 2 '(1 2 3 2))") ("((1) 2)" "(remove '(1) '((1) 2))") ("(2)" "(progn (setq e '(1)) (remove e (list e 2)))")
                     ("(\"a\")" "(remove \"a\" '(\"a\"))") ("(1.0 2)" "(remove 1 '(1 1.0 2))") ("(2 . 3)" "(remove 1 '(1 2 . 3))") ("(1)" "(remove nil '(nil 1))")
                     ("2" "(position 1 '(2 1.0 1))") ("nil" "(position '(1) '((1)))") ("nil" "(position 1.0 '(1))") ("1" "(position nil '(1 nil))")
                     ("(2)" "(vl-remove '(1) '((1) 2))") ("0" "(vl-position '(1) '((1)))"))))

(test common-lisp-functions-of-bricscad
  (%bricscad-gives '(("((A . 1) (B . 2))" "(acons 'a 1 '((b . 2)))") ("((A . 1) . B)" "(acons 'a 1 'b)")
                     ("T" "(equal (atan2 -1.0 -1.0) (atan -1.0 -1.0))") ("0.0" "(atan2 0 0)")
                     ("(T T NIL NIL)" "(mapcar 'consp '((1) (1 . 2) nil 5))") ("(T T T NIL NIL)" "(mapcar 'symbolp '(a nil T 5 \"a\"))")
                     ("((1 2 3) (1 2 3))" "(progn (setq f (list 1 2)) (list (nconc f (list 3)) f))") ("nil" "(nconc)") ("(1 2)" "(nconc (list 1) nil (list 2))")
                     ("(1 . 2)" "(nconc (list 1) 2)") ("(2)" "(nconc 1 (list 2))") ("(1)" "(nconc (list 1) nil)")
                     ("(\"ABC\" \"NIL\")" "(list (symbol-name 'abc) (symbol-name nil))")
                     ("3" "(apply (symbol-function '+) '(1 2))") ("ERR" "(symbol-function 'no-such)") ("ERR" "(symbol-function \"car\")")
                     ("(SYM NIL NIL)" "(progn (setq g (gensym)) (list (type g) (eq g (gensym)) (eq g (read (vl-symbol-name g)))))")
                     ("-2" "(mod 7 -3)") ("ERR" "(mod 7.5 2)") ("ERR" "(floor 7 2)") ("ERR" "(ceiling 7 2)") ("-3" "(round -2.5)")))
  (is (null (values (%rules-run :strict "(type consp)")))))

(test nconc-leaves-the-drawing-alone
  (is (equal "T" (%dialect-print :bricscad-v27 "(progn (setq e (entmakex '((0 . \"POINT\") (10 1.0 2.0 3.0))) d (entget e) n (length d)) (nconc d (list '(1 . 2))) (nconc (assoc 10 d) (list 5)) (and (= n (length (entget e))) (equal '(10 1.0 2.0 3.0) (assoc 10 (entget e)))))"))))

(test operators-of-one-product-are-named-so
  (is (search "UNTIL is a BricsCAD-only operator" (%version-notice :autocad-2022 "(until T)")))
  (is (search "CONSP is a BricsCAD-only operator" (%version-notice :autocad-2022 "(consp 1)")))
  (is (search "GC is an AutoCAD-only operator" (%version-notice :bricscad-v27 "(gc)")))
  (is (not (search "only operator" (%version-notice :bricscad-v27 "(progn (until T) (do () (T)) (consp 1))")))))
