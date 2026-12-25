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

;;; The SIGN of a NaN from an invalid arithmetic operation is the HARDWARE's,
;;; not the dialect's: x86-64 (every real engine -- pfenny, winservadm, the CI
;;; amd64 lanes) yields the negative "real indefinite" NaN, arm64 (the emulated
;;; native lane, cecil-native-arm64-runner) a positive "default" NaN.
;;; clautolisp renders the NaN it actually holds, in the dialect's spelling
;;; (%format-nan: -nan(ind) when the dialect prints MSVC-style, else nan). So an
;;; expected string is chosen from (this host's NaN sign) x (the dialect),
;;; not hard-coded to the Windows-x86 answer -- which wrongly failed the native
;;; arm64 lane. A NaN whose sign is EXPLICIT survives the arch: (abs n) and
;;; (atof "nan") clear it (:pos), (atof "-nan(ind)") sets it (:neg, atof builds
;;; the bits portably); anything derived from an invalid op carries the host
;;; default (:hw). The runtime is correct on both -- it is the test's fixed
;;; Windows strings that were wrong off x86.

(defun %host-nan-negative-p ()
  "T when an arithmetic NaN (inf - inf) carries a set sign bit on this host
-- x86-64 gives the negative indefinite NaN, arm64 a positive default NaN."
  (clautolisp.autolisp-reader:autolisp-nan-negative-p
   (%edge-run :strict (concatenate 'string "(progn " +nan-setup+ "n)"))))

(defun %nan-spelling (dialect negativep)
  "A NaN of sign NEGATIVEP as DIALECT prints it, mirroring %format-nan:
-nan(ind).0 when negative AND the dialect prints NaN the MSVC way, else nan.0."
  (if (and negativep
           (clautolisp.autolisp-reader:dialect-feature-for
            (clautolisp.autolisp-reader:find-autolisp-dialect dialect)
            :nan-prints-msvc))
      "-nan(ind).0"
      "nan.0"))

(defun %nan-expected (dialect spec neg)
  "Resolve a catalogue expected SPEC under DIALECT with host NaN sign NEG: a
literal string passes through; a keyword selects the sign/dialect spelling."
  (if (stringp spec)
      spec
      (ecase spec
        (:hw      (%nan-spelling dialect neg))
        (:hw-list (format nil "(~A)" (%nan-spelling dialect neg)))
        (:pos     (%nan-spelling dialect nil))
        (:neg     (%nan-spelling dialect t))
        (:inf     "inf.0")
        (:rtos    (if neg "\"-NaN\"" "\"NaN\"")))))

(test nan-arises-from-infinities-and-prints-per-host-and-dialect
  (let ((neg (%host-nan-negative-p)))
    (dolist (dialect +list-edge-dialects+)
      (dolist (case '(("(- i i)" . :hw) ("(* i 0)" . :hw) ("(* i 0.0)" . :hw)
                      ("(/ i i)" . :hw) ("(+ i (- i))" . :hw) ("(+ n 1)" . :hw)
                      ("(- n)" . :hw) ("(/ 1 n)" . :hw) ("(abs n)" . :pos)
                      ("(sin n)" . :hw) ("(atan n)" . :hw) ("(exp n)" . :hw)
                      ("(expt n 2)" . :hw) ("(float n)" . :hw) ("(list n)" . :hw-list)
                      ("(atof \"nan\")" . :pos) ("(atof \"-nan(ind)\")" . :neg)
                      ("(atof \"inf\")" . :inf)))
        (let ((expected (%nan-expected dialect (cdr case) neg))
              (printed (%nan-printed dialect (car case))))
          (is (equal expected printed)
              "~S ~A: expected ~S got ~S" dialect (car case) expected printed))))))

(test nan-compares-false-and-is-equal-only-to-itself
  (let ((neg (%host-nan-negative-p)))
    (dolist (dialect +list-edge-dialects+)
      (dolist (case '(("(= n n)" . "nil") ("(/= n n)" . "T") ("(= n 1)" . "nil")
                      ("(< n 1)" . "nil") ("(> n 1)" . "nil") ("(<= n n)" . "nil")
                      ("(>= n n)" . "nil") ("(< 1 n)" . "nil")
                      ("(minusp n)" . "nil") ("(zerop n)" . "nil")
                      ("(numberp n)" . "T") ("(vl-infp n)" . "nil")
                      ("(eq n n)" . "T") ("(equal n n)" . "T") ("(equal n n 1e-6)" . "T")
                      ("(equal n n2)" . "nil")
                      ("(vl-position n (list 1 n))" . "1")
                      ("(max n 1)" . "1") ("(max 1 n)" . :hw)
                      ("(min n 1)" . "1") ("(min 1 n)" . :hw)
                      ("(rem n 2)" . "0.0")
                      ("(rtos n 2 2)" . "\"NaN\"") ("(rtos n 1 2)" . :rtos)
                      ("(angtos n 0 2)" . "\"0\"")))
        (let ((printed (%nan-printed dialect (car case)))
              (expected (%nan-expected dialect (cdr case) neg)))
          (is (string-equal expected printed)
              "~S ~A: expected ~S got ~S" dialect (car case) expected printed))))))

(test nan-is-refused-by-sqrt-and-log
  (dolist (dialect +list-edge-dialects+)
    (dolist (source '("(sqrt n)" "(log n)"))
      (is (%edge-error-message dialect (concatenate 'string "(progn " +nan-setup+ source ")"))
          "~S ~A" dialect source))))

(test nan-per-product-fix-and-negative-base-expt
  ;; (fix nan) is INT64_MIN under BricsCAD (64-bit integers), the NaN where
  ;; FIX of an out-of-range real is a real; (expt -8.0 1/3.) is the NaN on
  ;; BricsCAD, an error on AutoCAD 2022 (catalogue case 14).
  (let ((neg (%host-nan-negative-p)))
    (dolist (dialect '(:bricscad-v25 :bricscad-v27))
      (is (equal "-9223372036854775808" (%nan-printed dialect "(fix n)")) "~S fix" dialect)
      (is (equal (%nan-spelling dialect neg) (%nan-printed dialect "(expt -8.0 (/ 1.0 3))"))
          "~S expt" dialect))
    (dolist (dialect '(:strict :autocad-2022))
      (is (equal (%nan-spelling dialect neg) (%nan-printed dialect "(fix n)")) "~S fix" dialect)
      (is (%edge-error-message dialect "(expt -8.0 (/ 1.0 3))") "~S expt" dialect))))

(test nan-is-carried-by-polar-and-distance
  ;; POLAR and DISTANCE carry a NaN input into the result instead of trapping
  ;; in SQRT / COS / SIN on the host, as the products answer (NaN "carried by
  ;; ... POLAR, DISTANCE", BricsCAD V25/V27 identical;
  ;; deferred-error-catalogue-strings-numbers). The carried NaN keeps the sign
  ;; of the input NaN, so it prints with this host's NaN spelling (:hw), per
  ;; the component it determines: DISTANCE is wholly the NaN; POLAR's x uses
  ;; the x-coordinate, the angle and the distance, y the y-coordinate, the
  ;; angle and the distance, and z carries on its own.
  (let ((neg (%host-nan-negative-p)))
    (dolist (dialect +list-edge-dialects+)
      (dolist (case '(;; DISTANCE: a NaN coordinate makes the whole distance the NaN.
                      ("(distance (list n 0) '(1 1))" . :hw)
                      ("(distance '(0 0) (list 1 n))" . :hw)
                      ("(distance (list 0 0 n) '(1 1 1))" . :hw)
                      ;; POLAR: a NaN origin coordinate carries into that axis only.
                      ("(car (polar (list n 0) 0 1))" . :hw)
                      ("(cadr (polar (list 0 n) 0 1))" . :hw)
                      ("(caddr (polar (list 0 0 n) 0 1))" . :hw)
                      ;; POLAR: a NaN angle or distance carries into both x and y.
                      ("(car (polar '(0 0) n 1))" . :hw)
                      ("(cadr (polar '(0 0) n 1))" . :hw)
                      ("(car (polar '(0 0) 0 n))" . :hw)
                      ("(cadr (polar '(0 0) 0 n))" . :hw)))
        (let ((expected (%nan-expected dialect (cdr case) neg))
              (printed (%nan-printed dialect (car case))))
          (is (equal expected printed)
              "~S ~A: expected ~S got ~S" dialect (car case) expected printed))))))
