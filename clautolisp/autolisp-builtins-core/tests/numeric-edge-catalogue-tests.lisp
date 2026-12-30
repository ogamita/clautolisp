(in-package #:clautolisp.autolisp-builtins-core.tests)

(in-suite autolisp-builtins-core-suite)

;;;; deferred-error-catalogue-strings-numbers, item 1: the rows where AutoCAD
;;;; 2022 and BricsCAD V25 / V26 agree (error-processing catalogue,
;;;; 2026-11-03) and clautolisp differed -- fixed under every dialect.
;;;; Edges measured again on BricsCAD V27 fr_FR (2026-12-13).

(defparameter +numeric-edge-dialects+ '(:strict :autocad-2022 :bricscad-v25 :bricscad-v27))

(defvar *edge-log* nil
  "The stream of the diagnostics of the sources run by these tests, or NIL to
drop them.")

(defun %edge-run (dialect-name source)
  "SOURCE's value under DIALECT-NAME; an AutoLISP error comes back as the
list (:ERROR message)."
  (reset-autolisp-symbol-table)
  (let ((*error-output* (or *edge-log* (make-broadcast-stream))))
    (let ((value (run-autolisp-string
                  (format nil "(setq r (vl-catch-all-apply (function (lambda () ~A)) nil))
                               (if (vl-catch-all-error-p r) (list 'error (vl-catch-all-error-message r)) r)"
                          source)
                  :setup-fn #'install-core-into
                  :dialect (%test-dialect dialect-name))))
      (if (and (consp value)
               (typep (first value) 'clautolisp.autolisp-runtime:autolisp-symbol)
               (string= "ERROR" (clautolisp.autolisp-runtime:autolisp-symbol-name (first value))))
          (list :error (clautolisp.autolisp-runtime:autolisp-string-value (second value)))
          value))))

(defun %edge-string (dialect-name source)
  (let ((value (%edge-run dialect-name source)))
    (if (typep value 'clautolisp.autolisp-runtime:autolisp-string)
        (clautolisp.autolisp-runtime:autolisp-string-value value)
        value)))

(test arithmetic-with-no-argument-is-zero
  ;; cases 30, 31, 46, 47; (*) is 0 too (Autodesk; BricsCAD V27).
  (dolist (dialect +numeric-edge-dialects+)
    (dolist (form '("(max)" "(min)" "(-)" "(/)" "(+)" "(*)"))
      (is (eql 0 (%edge-run dialect form)) "~S ~A" dialect form))))

(test unary-division-is-the-number-itself
  ;; cases 48, 49: (/ 5) is 5 and (/ 0) is 0 -- not a reciprocal.
  (dolist (dialect +numeric-edge-dialects+)
    (is (eql 5 (%edge-run dialect "(/ 5)")) "~S (/ 5)" dialect)
    (is (eql 0 (%edge-run dialect "(/ 0)")) "~S (/ 0)" dialect)
    (is (eql -3 (%edge-run dialect "(/ -3)")) "~S (/ -3)" dialect)
    (is (eql 5d0 (%edge-run dialect "(/ 5.0)")) "~S (/ 5.0)" dialect)
    (is (eql 0d0 (%edge-run dialect "(/ 0.0)")) "~S (/ 0.0)" dialect)
    (is (eql 2 (%edge-run dialect "(/ 7 3)")) "~S binary unchanged" dialect)
    (is (eql :error (first (%edge-run dialect "(/ 1 0)"))) "~S division by zero still signals" dialect)
    (is (eql -5 (%edge-run dialect "(- 5)")) "~S unary minus unchanged" dialect)
    (is (eql 3 (%edge-run dialect "(max 3)")) "~S (max 3)" dialect)
    (is (eql :error (first (%edge-run dialect "(max nil 1)"))) "~S (max nil 1) still signals" dialect)))

(test ascii-of-the-empty-string-is-zero
  ;; case 99
  (dolist (dialect +numeric-edge-dialects+)
    (is (eql 0 (%edge-run dialect "(ascii \"\")")) "~S" dialect)
    (is (eql 65 (%edge-run dialect "(ascii \"A\")")) "~S" dialect)))

(test distance-is-2d-when-either-point-is-2d
  ;; case 266, and the V27 edges.
  (dolist (dialect +numeric-edge-dialects+)
    (is (< (abs (- (sqrt 2d0) (%edge-run dialect "(distance '(0 0) '(1 1 1))"))) 1d-12)
        "~S 2D-3D" dialect)
    (is (< (abs (- (sqrt 2d0) (%edge-run dialect "(distance '(0 0 0) '(1 1))"))) 1d-12)
        "~S 3D-2D" dialect)
    (is (< (abs (- (sqrt 3d0) (%edge-run dialect "(distance '(0 0 0) '(1 1 1))"))) 1d-12)
        "~S 3D-3D" dialect)
    (is (eql 5d0 (%edge-run dialect "(distance '(0 0) '(3.0 4.0))")) "~S 2D-2D" dialect)))

(test distance-refuses-a-point-without-2-or-3-coordinates
  ;; case 265, and the V27 edges: 1D, 4D, nil, a dotted pair.
  (dolist (dialect +numeric-edge-dialects+)
    (loop for (form expected) in
          '(("(distance '(0 0) '(1))" "bad argument type <(1)> ; expected <LIST> at [distance]")
            ("(distance '(1) '(0 0))" "bad argument type <(1)> ; expected <LIST> at [distance]")
            ("(distance '(0 0) '(1 1 1 1))" "bad argument type <(1 1 1 1)> ; expected <LIST> at [distance]")
            ("(distance '(0 0) nil)" "bad argument type <NIL> ; expected <LIST> at [distance]")
            ("(distance '(0 0) '(1 . 1))" "bad argument type <(1 . 1)> ; expected <LIST> at [distance]"))
          do (let ((result (%edge-run dialect form)))
               (is (and (consp result) (eq :error (first result))
                        (search expected (second result)))
                   "~S ~A: ~S" dialect form result)))))

(test rtos-and-angtos-refuse-a-mode-above-their-last
  (with-strict-warnings
  ;; cases 62, 70, and the V27 edges: rtos 6 / 9, angtos 5 / 9 signal. AutoCAD
  ;; 2022 names the mode, and refuses 0 and negative modes too (2026-12-22).
  (dolist (dialect +numeric-edge-dialects+)
    (let ((autocad (eq :autocad (clautolisp.autolisp-reader:autolisp-dialect-product
                                 (%test-dialect dialect)))))
      (loop for (function mode) in '(("rtos" 6) ("rtos" 9) ("angtos" 5) ("angtos" 9))
            for form = (format nil "(~A 1.0 ~D)" function mode)
            for expected = (if autocad
                               (format nil "bad argument value: ~A mode: ~D" function mode)
                               (format nil "bad argument type <~D> ; expected <INTEGER> at [~A]"
                                       mode function))
            do (let ((result (%edge-run dialect form)))
                 (is (and (consp result) (eq :error (first result))
                          (search expected (second result)))
                     "~S ~A: ~S" dialect form result)))
      ;; the documented modes still answer
      (is (stringp (%edge-string dialect "(rtos 1.0 5)")) "~S rtos 5" dialect)
      (is (stringp (%edge-string dialect "(angtos 1.0 4)")) "~S angtos 4" dialect)
      ;; 0 and negative ones, elsewhere than on AutoCAD
      (dolist (form '("(rtos 1.0 0)" "(angtos 1.0 -1)"))
        (if autocad
            (let ((result (%edge-run dialect form)))
              (is (and (consp result) (eq :error (first result))) "~S ~A: ~S" dialect form result))
            (is (stringp (%edge-string dialect form)) "~S ~A" dialect form)))))))

;;;; Lot B: IEEE infinities. A real that overflows is inf.0 / -inf.0 on AutoCAD
;;;; 2022 and BricsCAD V25 / V26 / V27 (catalogue cases 17, 60, 133; the rest
;;;; measured on BricsCAD V27 fr_FR, 2026-12-13), not an error.

(test ieee-infinities-are-values
  (with-strict-warnings
  (dolist (dialect +numeric-edge-dialects+)
    (flet ((printed (source)
             (%edge-string dialect (format nil "(vl-prin1-to-string ~A)" source))))
      (dolist (case `(("(exp 1000)" "inf.0") ("(- (exp 1000))" "-inf.0")
                      ("(atof \"1e999\")" "inf.0") ("(atof \"-1e999\")" "-inf.0")
                      ("(read \"1e999\")" "inf.0") ("(read \"-1e999\")" "-inf.0")
                      ("(read \"1e-999\")" "0.0")
                      ("(* 1e300 1e300)" "inf.0") ("(* -1e300 1e300)" "-inf.0")
                      ("(+ 1.7e308 1.7e308)" "inf.0") ("(- -1.7e308 1.7e308)" "-inf.0")
                      ("(/ 1e300 1e-300)" "inf.0")
                      ("(expt 10.0 400)" "inf.0") ("(expt -10.0 401)" "-inf.0")
                      ("(fix (exp 1000))" "inf.0")
                      ("(* 2 (exp 1000))" "inf.0")
                      ("(/ 1 (exp 1000))" "0.0") ("(exp -1000)" "0.0")
                      ;; probe-order-of-sorting.lsp, 2026-12-29
                      ,@(if (member dialect '(:autocad-2022 :autocad-2026))
                            '(("(rtos (exp 1000) 2 2)" "\"0.00E+99\"") ("(rtos (- (exp 1000)) 2 2)" "\"0.00E+99\""))
                            '(("(rtos (exp 1000) 2 2)" "\"Infinity\"") ("(rtos (- (exp 1000)) 2 2)" "\"-Infinity\"")))
                      ("(list (exp 1000))" "(inf.0)")))
        (destructuring-bind (source expected) case
          (is (equal expected (printed source)) "~S ~A: ~S" dialect source (printed source))))
      (is (equal "yes" (%edge-string dialect "(if (= (exp 1000) (exp 999)) \"yes\" \"no\")")) "~S =" dialect)
      (is (equal "yes" (%edge-string dialect "(if (> (exp 1000) 1e308) \"yes\" \"no\")")) "~S >" dialect)
      (is (equal "yes" (%edge-string dialect "(if (vl-infp (atof \"1e999\")) \"yes\" \"no\")")) "~S vl-infp" dialect)
      ;; the symbol INF.0 is not a number
      (is (equal "yes" (%edge-string dialect "(if (= (type (read \"inf.0\")) 'SYM) \"yes\" \"no\")")) "~S inf.0 symbol" dialect)
      ;; a negative base to a non-integer power: an AutoLISP error (case 14),
      ;; as on AutoCAD 2022; the NaN under BricsCAD (nan-catalogue-tests).
      (unless (member dialect '(:bricscad-v25 :bricscad-v27))
        (let ((result (%edge-run dialect "(expt -8.0 (/ 1.0 3))")))
          (is (and (consp result) (eq :error (first result))
                   (search "EXPT result is undefined for -8.0^" (second result)))
              "~S expt: ~S" dialect result)))))))

;;; probes/sunset/probe-catalogue-gaps-5.lsp (2026-12-23), AutoCAD 2022 and
;;; BricsCAD V25 / V27; %EDGE-ROWS is in list-edge-catalogue-tests.lisp.

(test reals-where-an-integer-is-due
  (%edge-rows
   '(("(ascii (chr 65.9))"                 :error :error 65)
     ("(strlen (chr -0.5))"                :error :error 0)
     ("(= \"abc\" (substr \"abc\" 1.5))"     :error :error t)
     ("(= \"b\" (substr \"abc\" 2 1.5))"     :error :error t)
     ("(boole 1 3.7 1)"                    :error :error 1)
     ("(boole 1.5 3 1)"                    :error :error 1)
     ("(boole 1 -1.5 7)"                   :error :error 7)
     ("(lsh 1.5 1)"                        :error :error 2)
     ("(lsh 1 1.5)"                        :error :error 2)
     ("(lsh -1.5 1)"                       :error :error -2)
     ("(= \"axc\" (vl-string-subst \"x\" \"b\" \"abc\" 1.5))" :error :error t)
     ("(vl-string-position 98 \"abc\" 1.5)" :error :error 1)
     ("(substr \"abc\" 0.5)"               :error :error :error)
     ("(vl-string-elt \"abc\" 1.5)"        :error :error 98)
     ("(vl-string-search \"b\" \"abc\" 1.5)" :error :error 1)
     ("(distof \"1\" 2.5)"                 :error :error 1d0)
     ("(numberp (angtof \"1\" 0.5))"       :error :error t)
     ("(= \"1\" (rtos 1.0 2.5 0))"         :error :error t)
     ("(= \"57\" (angtos 1.0 0.5 0.5))"    :error :error t)
     ;; these refuse a real on both products
     ("(itoa 1.5)"                         :error :error :error)
     ("(logand 3.5 1)"                     :error :error :error)
     ("(~ 1.5)"                            :error :error :error)
     ("(gcd 4.5 2)"                        :error :error :error)
     ("(vl-list->string '(65.5))"          :error :error :error)
     ("(vl-string-position 98.5 \"abc\")"  :error :error :error))))

(test boole-has-sixteen-operators
  (loop for expected in '(0 1 2 3 4 5 6 7 -8 -7 -6 -5 -4 -3 -2 -1)
        for operator from 0
        do (%edge-rows (list (list (format nil "(boole ~D 3 5)" operator)
                                   expected expected expected))))
  (%edge-rows '(("(boole 6 1 2 4)"         7 7 7)
                ("(boole 8 1 2 4)"         3 3 3)
                ("(boole 2 7 2 1)"         4 4 4)
                ("(boole 4 1 3 7)"         5 5 5)
                ("(boole 8 5)"             5 5 5)
                ("(boole 0 5)"             5 5 0)
                ("(boole 1)"               :error :error :error)
                ("(boole -1 3 5)"          :error :error :error)
                ("(boole 16 1 1)"          :error :error :error)
                ("(boole 99 1 1)"          :error :error :error))))

(test string-searches-from-beyond-the-end
  (%edge-rows
   '(("(vl-string-search \"a\" \"abc\" 3)"          nil nil nil)
     ("(vl-string-search \"a\" \"abc\" 4)"          nil :error nil)
     ("(vl-string-search \"\" \"abc\" 3)"           3 3 3)
     ("(vl-string-search \"\" \"abc\" 4)"           3 :error 4)
     ("(vl-string-search \"a\" \"abc\" -1)"         :error :error :error)
     ("(vl-string-position 97 \"abc\" 3)"           nil nil nil)
     ("(vl-string-position 97 \"abc\" 4)"           nil :error nil)
     ("(= \"abc\" (vl-string-subst \"x\" \"a\" \"abc\" 3))"  t t t)
     ("(= \"abc\" (vl-string-subst \"x\" \"a\" \"abc\" 99))" t :error t)
     ("(vl-string-subst \"x\" \"a\" \"abc\" -1)"    :error :error :error))))

(test string-functions-given-something-else
  (%edge-rows
   '(("(= \"b\" (vl-string-subst nil \"a\" \"b\"))"   :error :error t)
     ("(= \"abc\" (vl-string-subst 1 \"x\" \"abc\"))" :error :error t)
     ("(vl-string-subst nil \"a\" \"abc\")"           :error :error :error)
     ("(vl-string-subst \"x\" nil \"abc\")"           :error :error :error)
     ("(= \"Xbc\" (vl-string-subst 'x \"a\" \"abc\"))" :error t :error)
     ("(vl-string-search 'b \"ABC\")"                 :error 1 :error)
     ("(vl-string-search \"a\" 'abc)"                 :error nil :error))))

(test unit-modes-out-of-range
  (%edge-rows
   '(("(distof \"1\" 5)"   1d0 1d0 1d0)
     ("(distof \"1\" 0)"   1d0 :error 1d0)
     ("(distof \"1\" -1)"  1d0 :error 1d0)
     ("(distof \"1\" 9)"   1d0 :error 1d0)
     ("(distof \"x\" 9)"   nil :error :error)
     ("(distof \"x\" 0)"   nil :error :error)
     ("(distof \"x\" 2)"   nil nil nil)
     ("(angtof \"1\" 5)"   :error :error :error)
     ("(angtof \"1\" -1)"  :error :error :error)
     ("(equal (angtof \"1\" 4) (angtof \"1\" 0))" t t t))))

(test polar-keeps-the-dimension-of-its-point
  (%edge-rows
   '(("(polar '(0 0) 0 1)"        (1d0 0d0) (1d0 0d0) (1d0 0d0))
     ("(polar '(0 0 5) 0 1)"      (1d0 0d0 5d0) (1d0 0d0 5d0) (1d0 0d0 5d0))
     ("(polar '(0 0 5 6) 0 1)"    :error :error :error)
     ("(polar '(0) 0 1)"          :error :error :error)
     ("(polar nil 0 1)"           :error :error :error)
     ("(polar '(0 0 \"a\") 0 1)"  :error :error :error)
     ("(polar '(0 0) \"a\" 1)"    :error :error :error))))

(test an-only-argument-is-not-checked-by-bricscad
  (dolist (operator '("max" "min" "+" "*" "/"))
    (%edge-rows (list (list (format nil "(~A nil)" operator) :error :error nil)
                      (list (format nil "(~A '(1))" operator) :error :error '(1))
                      (list (format nil "(~A nil 1)" operator) :error :error :error)
                      (list (format nil "(~A 5)" operator) 5 5 5))))
  (%edge-rows '(("(- nil)" :error :error :error))))

;;; deferred-error-catalogue-system: cases 213, 214, 216, 217, 260, 335, 488.

(test symbols-and-variables-given-something-else
  (%edge-rows
   '(("(boundp 1)"                         nil nil nil)
     ("(boundp nil)"                       nil nil nil)
     ("(boundp \"car\")"                   nil nil nil)
     ("(boundp 'car)"                      t t t)
     ("(vl-symbol-value nil)"              :error :error nil)
     ("(vl-symbol-value 1)"                :error :error :error)
     ("(getvar nil)"                       :error :error nil)
     ("(getvar 1)"                         :error :error :error)
     ("(startapp nil)"                     :error :error nil)
     ("(= 'str (type (car (atoms-family 2))))" t t t)
     ("(= \"CAR\" (car (atoms-family 2 '(\"car\"))))" t t t))))

(test vl-bt-returns-the-stack-under-bricscad
  (with-strict-warnings
  (dolist (dialect +list-edge-dialects+)
    (let ((value (let ((*standard-output* (make-broadcast-stream)))
                   (%edge-run dialect "(progn (defun bt-in () (vl-bt)) (defun bt-out ( / r) (setq r (bt-in)) r) (bt-out))"))))
      (if (member dialect '(:bricscad-v25 :bricscad-v27))
          (let ((lines (mapcar #'clautolisp.autolisp-runtime:autolisp-string-value value)))
            (is (string= (format nil "~%; ----- LISP : Call Stack -----") (first lines)))
            (is (equal '("BT-OUT" "BT-IN <<--")
                       (mapcar (lambda (line) (subseq line (1+ (position #\. line :from-end t))))
                               (last (butlast lines) 2)))
                "~S: ~S" dialect lines)
            (is (string= "error : <unknown>" (car (last lines)))))
          (is (null value) "~S: ~S" dialect value))))))
