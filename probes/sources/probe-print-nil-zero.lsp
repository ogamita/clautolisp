;;; probe-print-nil-zero.lsp -- how NIL and a negative zero print, at top
;;; level and inside lists, through every printer
;;; (bricscad-print-nil-in-list-uppercase, bricscad-print-negative-zero-in-list).
;;; Each value is printed by vl-prin1-to-string, vl-princ-to-string, and by
;;; prin1 / princ / print into a file read back as text.
;;; Optional: set PN-FILE to an open write stream, PN-TMP to a scratch file
;;; path, before loading.

(if (not (boundp 'pn-file)) (setq pn-file nil))
(if (not (boundp 'pn-tmp)) (setq pn-tmp nil))

(defun pn-emit (line)
  (princ line) (terpri)
  (if pn-file (write-line line pn-file))
  nil)

(defun pn-through (printer value / f line text)
  ;; PRINTER (prin1 / princ / print) writes VALUE to a scratch file; the
  ;; file's lines are joined with | so print's leading newline shows.
  (if pn-tmp
      (progn
        (setq f (open pn-tmp "w"))
        (apply printer (list value f))
        (close f)
        (setq f (open pn-tmp "r") text nil)
        (while (setq line (read-line f))
          (setq text (if text (strcat text "|" line) line)))
        (close f)
        (if text text ""))
      "(no PN-TMP)"))

(defun pn-case (text / v r)
  (setq r (vl-catch-all-apply 'eval (list (read text))))
  (if (vl-catch-all-error-p r)
      (pn-emit (strcat "PROBE-PRINT " text " => ERROR: " (vl-catch-all-error-message r)))
      (progn
        (setq v r)
        (pn-emit (strcat "PROBE-PRINT " text " | prin1-to-string => " (vl-prin1-to-string v)))
        (pn-emit (strcat "PROBE-PRINT " text " | princ-to-string => " (vl-princ-to-string v)))
        (pn-emit (strcat "PROBE-PRINT " text " | prin1 => " (pn-through 'prin1 v)))
        (pn-emit (strcat "PROBE-PRINT " text " | princ => " (pn-through 'princ v)))
        (pn-emit (strcat "PROBE-PRINT " text " | print => " (pn-through 'print v))))))

(pn-emit (strcat "PROBE-PRINT ACADVER " (getvar "ACADVER")))
(foreach text '("nil" "'nil" "(list nil)" "(list nil t)" "(list t nil 1)"
                "(list (list nil) nil)" "(cons nil nil)" "(cons 1 nil)"
                "(cons nil 1)" "(list 1 (cons nil 2))" "'(a nil b)"
                "(list \"x\" nil)" "(list 'nil)"
                "(- 0.0)" "(* -1.0 0.0)" "(list (- 0.0))" "(list (- 0.0) 1.0)"
                "(list 1.0 (- 0.0))" "(list (list (- 0.0)))" "(cons (- 0.0) (- 0.0))"
                "(cons 1 (- 0.0))" "(list -0.0)" "-0.0" "(list (- 0.5 0.5))"
                "(list (* -2.0 0.0) 3)" "(- 1e-320)" "(list (- 1e-320))"
                "(rtos (- 0.0) 2 3)" "(rtos (- 0.0))" "(strcat \"<\" (rtos (- 0.0) 2 1) \">\")")
  (pn-case text))

;; A tiny real inside a list prints 0.0 on BricsCAD V26: where does that
;; start? One line per magnitude, top level vs inside a list.
(foreach text '("1e-5" "1e-10" "9e-11" "5e-11" "2e-11" "1.1e-11" "1e-11" "9.9e-12"
                "5e-12" "2e-12" "1.1e-12" "1.0000001e-12" "1e-12" "9.999999e-13" "9e-13"
                "5e-13" "2e-13" "1.0000001e-13" "1e-13" "9.999999e-14" "9.9e-14" "9e-14" "8e-14" "7e-14" "6e-14" "5.5e-14" "5.0000001e-14" "5e-14" "4.9999999e-14" "-1e-13" "-9.999999e-14" "-5e-14" "-1e-11" "-1e-12" "-9.999999e-13" "1e-14" "1e-15" "1e-16" "1e-20" "1e-50"
                "1e-99" "1e-100" "1e-200" "1e-300" "1e-307" "1e-308" "2.3e-308"
                "2.2e-308" "1e-309" "1e-320" "-1e-5" "-1e-15" "-1e-100" "-1e-300"
                "123456.789e-310" "0.1" "1e20" "1e300")
  (setq pn-v (eval (read text)))
  (pn-emit (strcat "PROBE-PRINT small " text " | top => " (vl-prin1-to-string pn-v)
                   " | list => " (vl-prin1-to-string (list pn-v))
                   " | pair => " (vl-prin1-to-string (cons 1 pn-v)))))
;; RTOS of a negative value that rounds to zero, and of a negative zero,
;; under DIMZIN 0 and 8: is the sign kept?
(setq pn-dimzin (getvar "DIMZIN"))
(foreach d '(0 8)
  (setvar "DIMZIN" d)
  (foreach text '("(rtos (- 0.0) 2 3)" "(rtos (- 0.0) 2 0)" "(rtos (- 0.0) 1 2)"
                  "(rtos (- 0.0) 3 2)" "(rtos (- 0.0) 4 2)" "(rtos (- 0.0) 5 2)"
                  "(rtos -0.0001 2 3)" "(rtos -0.0004 2 3)" "(rtos -0.0005 2 3)"
                  "(rtos -0.0006 2 3)" "(rtos -0.4 2 0)" "(rtos -0.5 2 0)"
                  "(rtos -0.6 2 0)" "(rtos -1e-20 2 3)" "(rtos -1e-20 1 3)"
                  "(rtos 0.0001 2 3)" "(angtos (- 0.0) 0 3)" "(angtos -0.0001 0 2)")
    (setq pn-r (vl-catch-all-apply 'eval (list (read text))))
    (pn-emit (strcat "PROBE-PRINT rtos DIMZIN=" (itoa d) " " text " => "
                     (if (vl-catch-all-error-p pn-r)
                         (strcat "ERROR: " (vl-catch-all-error-message pn-r))
                         (vl-prin1-to-string pn-r))))))
(setvar "DIMZIN" pn-dimzin)
(pn-emit "PROBE-PRINT END")
(princ)
