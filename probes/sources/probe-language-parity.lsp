;;;; probes/sources/probe-language-parity.lsp
;;;;
;;;; The vendor half of the language-parity P2 issues:
;;;;
;;;;   - rem-real-operands: REM with zero / one operand, a real 0.0 or an
;;;;     integer 0 divisor, mixed and negative operands, more than two
;;;;     operands (clautolisp: variadic, reals accepted, sign of the
;;;;     dividend, folded left).
;;;;   - equal-list-fuzz: EQUAL's FUZZ applied inside lists, points and
;;;;     dotted pairs; the boundary (|a-b| = fuzz); a zero, negative,
;;;;     integer, or non-numeric fuzz.
;;;;   - reader-printer-vendor-divergences: READ ".5" is an error on both
;;;;     products -- is LOAD of a file holding (setq v .5) one too?  And
;;;;     "42.", "+.5", "a.b", the "\0" / "\u" string escapes, seen through
;;;;     LOAD rather than READ.  Is the astral (chr 128512) truncated to 16
;;;;     bits by CHR itself (Windows), or only when printed?
;;;;
;;;; Pure ASCII source.  Each case is a STRING (eval (read ...))'d under
;;;; VL-CATCH-ALL-APPLY (probes/README.org), so a refusal fails that case
;;;; only.  The case name is the exact expression.

(defun cad-probe--lp (cad-probe--lp-case)
  (cad-probe-capture "language-parity" cad-probe--lp-case
    (function (lambda () (vl-prin1-to-string (eval (read cad-probe--lp-case)))))))

(defun cad-probe--lp-typed (cad-probe--lp-v)
  ;; (VALUE TYPE): a real printed as an integer is still told apart.
  (list cad-probe--lp-v (type cad-probe--lp-v)))

(defun cad-probe--lp-load (cad-probe--lp-tag cad-probe--lp-line / path f r)
  ;; Write CAD-PROBE--LP-LINE (which assigns CAD-PROBE-LP-V) to a source
  ;; file, LOAD it, and return (LOAD-RESULT TYPE-OF-V V-OR-ITS-CODES).
  (setq path (if (getenv "TEMP")
                 (strcat (getenv "TEMP") "\\clautolisp-lp-" cad-probe--lp-tag ".lsp")
                 (strcat "/tmp/clautolisp-lp-" cad-probe--lp-tag ".lsp")))
  (setq cad-probe-lp-v 'unset)
  (setq f (open path "w"))
  (if (null f)
    'open-returned-nil
    (progn
      (write-line cad-probe--lp-line f)
      (close f)
      (setq r (vl-catch-all-apply 'load (list path)))
      (vl-file-delete path)
      (list (if (vl-catch-all-error-p r)
                (list 'load-error (vl-catch-all-error-message r))
                r)
            (type cad-probe-lp-v)
            (if (= (type cad-probe-lp-v) 'STR)
                (vl-string->list cad-probe-lp-v)
                cad-probe-lp-v)))))

(defun cad-probe-run-language-parity-probes ()
  (cad-probe-note "language-parity" "rem"
    "REM arity, real operands, zero divisors, signs, more than two operands")
  (cad-probe--lp "(cad-probe--lp-typed (rem))")
  (cad-probe--lp "(cad-probe--lp-typed (rem 5))")
  (cad-probe--lp "(cad-probe--lp-typed (rem 5.5))")
  (cad-probe--lp "(cad-probe--lp-typed (rem 12.0 16))")
  (cad-probe--lp "(cad-probe--lp-typed (rem 12 16.0))")
  (cad-probe--lp "(cad-probe--lp-typed (rem 7 2.5))")
  (cad-probe--lp "(cad-probe--lp-typed (rem 7.5 2))")
  (cad-probe--lp "(cad-probe--lp-typed (rem -7.5 2))")
  (cad-probe--lp "(cad-probe--lp-typed (rem 7.5 -2))")
  (cad-probe--lp "(cad-probe--lp-typed (rem -7.5 -2))")
  ;; A zero divisor: NOT on BricsCAD, where real division by zero aborts
  ;; the application (probe-numeric-edges.lsp) and would end the run.
  (if (/= cad-probe-product "bricscad")
    (progn
      (cad-probe--lp "(cad-probe--lp-typed (rem 7 0))")
      (cad-probe--lp "(cad-probe--lp-typed (rem 7 0.0))")
      (cad-probe--lp "(cad-probe--lp-typed (rem 7.0 0))")))
  (cad-probe--lp "(cad-probe--lp-typed (rem 20 7 4))")
  (cad-probe--lp "(cad-probe--lp-typed (rem 20.0 7 4))")
  (cad-probe--lp "(cad-probe--lp-typed (rem 20 7 4.0))")
  (cad-probe--lp "(cad-probe--lp-typed (rem 100 30 7 4))")
  (cad-probe--lp "(cad-probe--lp-typed (rem 0 5))")
  (cad-probe--lp "(cad-probe--lp-typed (rem 0.0 5))")
  (cad-probe--lp "(cad-probe--lp-typed (rem 5 \"2\"))")

  (cad-probe-note "language-parity" "equal-fuzz"
    "EQUAL FUZZ: scalars, lists, points, dotted pairs, boundary, zero/negative/invalid fuzz")
  (cad-probe--lp "(equal 5.0 5.000000000000001 1e-9)")
  (cad-probe--lp "(equal '(5.0) (list 5.000000000000001) 1e-9)")
  (cad-probe--lp "(equal '(5.0) '(5.01) 1e-9)")
  (cad-probe--lp "(equal '(1.0 2.0 3.0) '(1.05 1.95 3.0) 0.1)")
  (cad-probe--lp "(equal '(1.0 2.0 3.0) '(1.05 1.85 3.0) 0.1)")
  (cad-probe--lp "(equal '((1.0 2.0) (3.0 4.0)) '((1.05 2.0) (3.0 4.05)) 0.1)")
  (cad-probe--lp "(equal '(10 1.0 2.0) '(10 1.05 2.0) 0.1)")
  (cad-probe--lp "(equal '(1 . 2.0) '(1 . 2.05) 0.1)")
  (cad-probe--lp "(equal '(1.0 . 2.0) '(1.05 . 2.05) 0.1)")
  (cad-probe--lp "(equal '(1.0 2.0) '(1.0 2.0 3.0) 0.1)")
  (cad-probe--lp "(equal '(\"a\" 1.0) '(\"a\" 1.05) 0.1)")
  (cad-probe--lp "(equal 1 2 1)")
  (cad-probe--lp "(equal 1 3 1)")
  (cad-probe--lp "(equal 1 1.5 0.5)")
  (cad-probe--lp "(equal 1.0 1.5 0.5)")
  (cad-probe--lp "(equal 1.0 1.25 0.25)")
  (cad-probe--lp "(equal 1.0 1.0 0)")
  (cad-probe--lp "(equal 1.0 1.0 0.0)")
  (cad-probe--lp "(equal 1 1.0)")
  (cad-probe--lp "(equal 1 1.0 0)")
  (cad-probe--lp "(equal 1.0 1.05 -0.1)")
  (cad-probe--lp "(equal 1.0 1.0 -0.1)")
  (cad-probe--lp "(equal 1 1 -1)")
  (cad-probe--lp "(equal 'a 'a -1)")
  (cad-probe--lp "(equal '(1.0) '(1.0) -0.1)")
  (cad-probe--lp "(equal 1.0 1.05 \"0.1\")")
  (cad-probe--lp "(equal 1.0 1.0 \"0.1\")")
  (cad-probe--lp "(equal 1.0 1.05 'a)")
  (cad-probe--lp "(equal 1.0 1.05 nil)")
  (cad-probe--lp "(equal \"a\" \"a\" 0.1)")

  (cad-probe-note "language-parity" "load-lexical"
    "(LOAD-RESULT TYPE V-or-codes) of LOAD of a file assigning CAD-PROBE-LP-V")
  ;; NOT on BricsCAD: a LOAD whose reader fails (".5" is a syntax error
  ;; there) corrupts BricsCAD V26 macOS's LispEx -- the next LOADs return
  ;; nil without running, and a later Documents.Add or the calls after
  ;; (command "_.NEW") segfault in olinternalapply, ending the probe run
  ;; (bisected on thalassa 2026-12-21: bricscad-shutdown-after-docs-new-probe).
  ;; Its BricsCAD answer is known: syntax-error <".5"> at [read].
  (if (/= cad-probe-product "bricscad")
    (cad-probe--lp "(cad-probe--lp-load \"dot5\" \"(setq cad-probe-lp-v .5)\")"))
  (cad-probe--lp "(cad-probe--lp-load \"plusdot5\" \"(setq cad-probe-lp-v +.5)\")")
  (cad-probe--lp "(cad-probe--lp-load \"minusdot5\" \"(setq cad-probe-lp-v -.5)\")")
  (cad-probe--lp "(cad-probe--lp-load \"num42dot\" \"(setq cad-probe-lp-v 42.)\")")
  (cad-probe--lp "(cad-probe--lp-load \"num152\" \"(setq cad-probe-lp-v '1.5.2)\")")
  (cad-probe--lp "(cad-probe--lp-load \"adotb\" \"(setq cad-probe-lp-v 'a.b)\")")
  (cad-probe--lp "(cad-probe--lp-load \"listadotb\" \"(setq cad-probe-lp-v '(a.b))\")")
  (cad-probe--lp "(cad-probe--lp-load \"nul\" \"(setq cad-probe-lp-v \\\"A\\\\0B\\\")\")")
  (cad-probe--lp "(cad-probe--lp-load \"u0041\" \"(setq cad-probe-lp-v \\\"A\\\\u0041B\\\")\")")
  (cad-probe--lp "(cad-probe--lp-load \"bcomment\" \";| c |; (setq cad-probe-lp-v 3)\")")

  (cad-probe-note "language-parity" "astral-chr"
    "Is (chr 128512) truncated to 16 bits by CHR itself, or only when printed?")
  (cad-probe--lp "(vl-string->list (chr 128512))")
  (cad-probe--lp "(ascii (chr 128512))")
  (cad-probe--lp "(strlen (chr 128512))")
  (cad-probe--lp "(vl-string->list (chr 65536))")
  (cad-probe--lp "(vl-string->list (chr 65535))")
  (cad-probe--lp "(vl-string->list (vl-list->string '(128512)))")
  (cad-probe--lp "(vl-string->list (strcat \"a\" (chr 128512) \"b\"))"))
