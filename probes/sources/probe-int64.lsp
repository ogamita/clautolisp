;;;; -*- mode:lisp; coding:utf-8 -*-
;;;; probe-int64.lsp -- integer width of the AutoLISP engine.
;;;;
;;;; deferred-bricscad-64-bit-integers: BricsCAD V25 (Windows) computes
;;;; (* 10 268435456) = 2684354560, where AutoCAD's integers are 32-bit.
;;;; This probe measures the edges: overflow past 32 and 64 bits, the reader
;;;; and ATOI / ITOA on wide values, FIX of large reals, the bit operators,
;;;; the VLE int32/int64 helpers, and the 32-bit sinks (sysvars).
;;;;
;;;; Each case is a STRING, read then evaluated under vl-catch-all-apply, so a
;;;; reader refusal or an overflow error is recorded instead of aborting the
;;;; run. Output: one line per case,
;;;;   PROBE-INT64 <label> | <expression> => <result> [<type>]
;;;; or  ... => ERROR: <message>.
;;;; probe-int64-literals.lsp (loaded last, guarded) checks literals written
;;;; directly in a source file.

(defun pi64-emit (line)
  ;; Command line, and the driver's output file when it opened one
  ;; (pi64-file: a probe run straight in the CAD, without alfe's capture).
  (princ (strcat "\n" line))
  (if pi64-file (write-line line pi64-file))
  (princ))

(defun pi64-show (value / text)
  (if (vl-catch-all-error-p value)
    (strcat "ERROR: " (vl-catch-all-error-message value))
    (progn
      ;; Printing itself can fail on an out-of-range value: record that too.
      (setq text (vl-catch-all-apply
                  '(lambda (v) (strcat (vl-prin1-to-string v) " ["
                                       (vl-prin1-to-string (type v)) "]"))
                  (list value)))
      (if (vl-catch-all-error-p text)
        (strcat "UNPRINTABLE: " (vl-catch-all-error-message text))
        text))))

(defun pi64-case (label text / form value)
  (setq form (vl-catch-all-apply 'read (list text)))
  (setq value (if (vl-catch-all-error-p form)
                form
                (vl-catch-all-apply 'eval (list form))))
  (pi64-emit (strcat "PROBE-INT64 " label " | " text " => " (pi64-show value))))

(pi64-emit "PROBE-INT64 BEGIN")
(pi64-emit (strcat "PROBE-INT64 ACADVER | " (vl-prin1-to-string (getvar "ACADVER"))))
(pi64-emit (strcat "PROBE-INT64 PLATFORM | " (vl-prin1-to-string (getvar "PLATFORM"))))
(pi64-emit (strcat "PROBE-INT64 LISPVERSION | "
                   (pi64-show (vl-catch-all-apply 'eval (list (read "(vle-lispversion)"))))))

;; --- 32-bit edge ---------------------------------------------------------
(pi64-case "mul-28bit"      "(* 10 268435456)")
(pi64-case "add-int32-max"  "(+ 2147483647 1)")
(pi64-case "sub-int32-min"  "(- -2147483648 1)")
(pi64-case "1+-int32-max"   "(1+ 2147483647)")
(pi64-case "mul-2^16"       "(* 65536 65536)")
(pi64-case "expt-2-31"      "(expt 2 31)")
(pi64-case "expt-2-40"      "(expt 2 40)")

;; --- 64-bit edge ---------------------------------------------------------
(pi64-case "add-int64-max"  "(+ 9223372036854775807 1)")
(pi64-case "sub-int64-min"  "(- -9223372036854775807 2)")
(pi64-case "1+-int64-max"   "(1+ 9223372036854775807)")
(pi64-case "1--int64-min"   "(1- -9223372036854775808)")
(pi64-case "mul-2^32"       "(* 4294967296 4294967296)")
(pi64-case "mul-over-63"    "(* 3037000500 3037000500)")
(pi64-case "mul-under-63"   "(* 3037000499 3037000499)")
(pi64-case "expt-2-62"      "(expt 2 62)")
(pi64-case "expt-2-63"      "(expt 2 63)")
(pi64-case "expt-2-64"      "(expt 2 64)")
(pi64-case "abs-int64-min"  "(abs -9223372036854775808)")
(pi64-case "neg-int64-min"  "(- -9223372036854775808)")
(pi64-case "div-int64"      "(/ 9223372036854775807 2)")
(pi64-case "rem-int64"      "(rem 9223372036854775807 10)")
(pi64-case "gcd-wide"       "(gcd 4294967296 6442450944)")
(pi64-case "min-wide"       "(min 4294967296 1)")
(pi64-case "max-wide"       "(max 4294967296 1)")
(pi64-case "float-int64"    "(float 9223372036854775807)")
(pi64-case "mul-real"       "(* 1.0 4294967296)")
(pi64-case "add-int-real"   "(+ 4294967296 0.5)")

;; --- reader ----------------------------------------------------------------
(pi64-case "read-2^31"      "(read \"2147483648\")")
(pi64-case "read-2^32"      "(read \"4294967296\")")
(pi64-case "read-int64-max" "(read \"9223372036854775807\")")
(pi64-case "read-2^63"      "(read \"9223372036854775808\")")
(pi64-case "read-int64-min" "(read \"-9223372036854775808\")")
(pi64-case "read-20digits"  "(read \"99999999999999999999\")")
(pi64-case "quote-2^32"     "(quote 4294967296)")

;; --- conversions -----------------------------------------------------------
(pi64-case "atoi-2^31"      "(atoi \"2147483648\")")
(pi64-case "atoi-2^32"      "(atoi \"4294967296\")")
(pi64-case "atoi-int64-max" "(atoi \"9223372036854775807\")")
(pi64-case "atoi-2^63"      "(atoi \"9223372036854775808\")")
(pi64-case "atoi-20digits"  "(atoi \"99999999999999999999\")")
(pi64-case "atoi-neg-wide"  "(atoi \"-4294967296\")")
(pi64-case "itoa-2^32"      "(itoa 4294967296)")
(pi64-case "itoa-int64-max" "(itoa 9223372036854775807)")
(pi64-case "rtos-2^32"      "(rtos 4294967296 2 0)")
(pi64-case "distof-2^32"    "(distof \"4294967296\")")
(pi64-case "princ-2^32"     "(vl-princ-to-string 4294967296)")
(pi64-case "fix-1e10"       "(fix 1e10)")
(pi64-case "fix-neg-1e10"   "(fix -1e10)")
(pi64-case "fix-9e18"       "(fix 9e18)")
(pi64-case "fix-1e19"       "(fix 1e19)")
(pi64-case "fix-neg-1e19"   "(fix -1e19)")
(pi64-case "fix-1e30"       "(fix 1e30)")
(pi64-case "fix-2^31-real"  "(fix 2147483648.0)")

;; --- bit operators ------------------------------------------------------------
(pi64-case "lsh-1-31"       "(lsh 1 31)")
(pi64-case "lsh-1-32"       "(lsh 1 32)")
(pi64-case "lsh-1-62"       "(lsh 1 62)")
(pi64-case "lsh-1-63"       "(lsh 1 63)")
(pi64-case "lsh-1-64"       "(lsh 1 64)")
(pi64-case "lsh-2^32-right" "(lsh 4294967296 -1)")
(pi64-case "lsh-neg-right"  "(lsh -1 -1)")
(pi64-case "logand-wide"    "(logand 8589934591 4294967296)")
(pi64-case "logand-mask32"  "(logand 4294967296 -1)")
(pi64-case "logior-wide"    "(logior 4294967296 1)")
(pi64-case "not-0"          "(~ 0)")
(pi64-case "not-2^32"       "(~ 4294967296)")
(pi64-case "boole-xor-wide" "(boole 6 4294967296 1)")

;; --- predicates / type ---------------------------------------------------------
(pi64-case "type-2^32"      "(type 4294967296)")
(pi64-case "numberp-2^32"   "(numberp 4294967296)")
(pi64-case "minusp-max"     "(minusp 9223372036854775807)")
(pi64-case "eq-2^32"        "(eq 4294967296 4294967296)")
(pi64-case "equal-2^32"     "(equal 4294967296 4294967296)")
(pi64-case "=-int-real"     "(= 4294967296 4294967296.0)")
(pi64-case "<-wide"         "(< 2147483647 2147483648)")
(pi64-case "zerop-wide"     "(zerop (- 4294967296 4294967296))")

;; --- VLE helpers (BricsCAD) -------------------------------------------------------
(pi64-case "vle-int64to32-2^32+1" "(vle-int64to32 4294967297)")
(pi64-case "vle-int64to32-28bit"  "(vle-int64to32 2684354560)")
(pi64-case "vle-atoi32-2^32"      "(vle-atoi32 \"4294967296\")")
(pi64-case "vle-atoi32-2^31"      "(vle-atoi32 \"2147483648\")")
(pi64-case "type-vle-int32to64"   "(type vle-int32to64)")
(pi64-case "type-vle-int64to32"   "(type vle-int64to32)")
(pi64-case "vle-itoa32-28bit"     "(vle-itoa32 2684354560)")

;; --- 32-bit sinks -------------------------------------------------------------
(pi64-case "setvar-useri1-2^31"  "(setvar \"USERI1\" 2147483648)")
(pi64-case "getvar-useri1"       "(getvar \"USERI1\")")
(pi64-case "setvar-useri1-small" "(setvar \"USERI1\" 0)")
(pi64-case "ssget-count-type"    "(type (sslength (ssadd)))")

;; --- literals in a source file ----------------------------------------------
(setq pi64-literals (if pi64-dir
                       (findfile (strcat pi64-dir "probe-int64-literals.lsp"))
                       (findfile "probe-int64-literals.lsp")))
(pi64-emit (strcat "PROBE-INT64 literals-file | "
               (pi64-show (if pi64-literals
                            (vl-catch-all-apply 'load (list pi64-literals))
                            "probe-int64-literals.lsp not found"))))
(pi64-emit "PROBE-INT64 END")
(princ)
