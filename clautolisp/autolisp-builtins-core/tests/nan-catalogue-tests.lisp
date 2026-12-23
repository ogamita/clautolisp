;;;; -*- mode:lisp; coding:utf-8 -*-
(in-package #:clautolisp.autolisp-builtins-core.tests)

(in-suite autolisp-builtins-core-suite)

;;;; deferred-error-catalogue-strings-numbers, NaN: what BricsCAD V25.2.05
;;;; fr_FR and V27.1.07 en_US answer (identical, 2026-12-13), under every
;;;; dialect but where noted. N is inf - inf, the negative quiet NaN.
;;;; Uses %EDGE-RUN / %EDGE-STRING (numeric-edge-catalogue-tests.lisp) and
;;;; %EDGE-ERROR-MESSAGE (list-edge-catalogue-tests.lisp).

(defparameter +nan-setup+
  "(setq i (exp 1000) n (- i i) n2 (* i 0)) ")

(defun %nan-printed (dialect expression)
  "EXPRESSION's value under DIALECT as vl-prin1-to-string writes it."
  (%edge-string dialect (format nil "(progn ~A (vl-prin1-to-string ~A))"
                                +nan-setup+ expression)))

(test nan-arises-from-infinities-and-prints-as-on-windows
  (dolist (dialect +list-edge-dialects+)
    (dolist (case '(("(- i i)" . "-nan(ind).0")
                    ("(* i 0)" . "-nan(ind).0")
                    ("(* i 0.0)" . "-nan(ind).0")
                    ("(/ i i)" . "-nan(ind).0")
                    ("(+ i (- i))" . "-nan(ind).0")
                    ("(+ n 1)" . "-nan(ind).0")
                    ("(- n)" . "-nan(ind).0")
                    ("(/ 1 n)" . "-nan(ind).0")
                    ("(abs n)" . "nan.0")
                    ("(sin n)" . "-nan(ind).0")
                    ("(atan n)" . "-nan(ind).0")
                    ("(exp n)" . "-nan(ind).0")
                    ("(expt n 2)" . "-nan(ind).0")
                    ("(float n)" . "-nan(ind).0")
                    ("(list n)" . "(-nan(ind).0)")
                    ("(polar '(0 0) n 1)" . "(-nan(ind).0 -nan(ind).0)")
                    ("(distance (list n 0) '(0 0))" . "-nan(ind).0")
                    ("(atof \"nan\")" . "nan.0")
                    ("(atof \"-nan(ind)\")" . "-nan(ind).0")
                    ("(atof \"inf\")" . "inf.0")))
      (is (equal (cdr case) (%nan-printed dialect (car case)))
          "~S ~A: ~S" dialect (car case) (%nan-printed dialect (car case))))))

(test nan-of-a-processor-that-does-not-trap-is-negative
  "arm64 traps no invalid operation: it returns a positive NaN, where the
products' is negative. An operand that is a NaN keeps its own sign."
  (let ((positive (clautolisp.autolisp-reader:autolisp-nan t)))
    (is (clautolisp.autolisp-reader:autolisp-nan-negative-p
         (clautolisp.autolisp-builtins-core::%overflow-to-infinity
          (lambda () positive) #'- '(1d0 1d0))))
    (is (eq positive
            (clautolisp.autolisp-builtins-core::%overflow-to-infinity
             (lambda () (error "not called")) #'+ (list 1d0 positive))))))

(test nan-compares-false-and-is-equal-only-to-itself
  (dolist (dialect +list-edge-dialects+)
    (dolist (case '(("(= n n)" . "nil") ("(/= n n)" . "T") ("(= n 1)" . "nil")
                    ("(< n 1)" . "nil") ("(> n 1)" . "nil") ("(<= n n)" . "nil")
                    ("(>= n n)" . "nil") ("(< 1 n)" . "nil")
                    ("(minusp n)" . "nil") ("(zerop n)" . "nil")
                    ("(numberp n)" . "T") ("(vl-infp n)" . "nil")
                    ("(eq n n)" . "T") ("(equal n n)" . "T") ("(equal n n 1e-6)" . "T")
                    ("(equal n n2)" . "nil")
                    ("(vl-position n (list 1 n))" . "1")
                    ("(max n 1)" . "1") ("(max 1 n)" . "-nan(ind).0")
                    ("(min n 1)" . "1") ("(min 1 n)" . "-nan(ind).0")
                    ("(rem n 2)" . "0.0")
                    ("(rtos n 2 2)" . "\"NaN\"") ("(rtos n 1 2)" . "\"-NaN\"")
                    ("(angtos n 0 2)" . "\"0\"")))
      (let ((printed (%nan-printed dialect (car case))))
        (is (string-equal (cdr case) printed)
            "~S ~A: ~S" dialect (car case) printed)))))

(test nan-is-refused-by-sqrt-and-log
  (dolist (dialect +list-edge-dialects+)
    (dolist (source '("(sqrt n)" "(log n)"))
      (is (%edge-error-message dialect (concatenate 'string "(progn " +nan-setup+ source ")"))
          "~S ~A" dialect source))))

(test nan-per-product-fix-and-negative-base-expt
  ;; (fix nan) is INT64_MIN under BricsCAD (64-bit integers), the NaN where
  ;; FIX of an out-of-range real is a real; (expt -8.0 1/3.) is the NaN on
  ;; BricsCAD, an error on AutoCAD 2022 (catalogue case 14).
  (dolist (dialect '(:bricscad-v25 :bricscad-v27))
    (is (equal "-9223372036854775808" (%nan-printed dialect "(fix n)")) "~S fix" dialect)
    (is (equal "-nan(ind).0" (%nan-printed dialect "(expt -8.0 (/ 1.0 3))")) "~S expt" dialect))
  (dolist (dialect '(:strict :autocad-2022))
    (is (equal "-nan(ind).0" (%nan-printed dialect "(fix n)")) "~S fix" dialect)
    (is (%edge-error-message dialect "(expt -8.0 (/ 1.0 3))") "~S expt" dialect)))
