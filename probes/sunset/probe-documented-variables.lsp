;;;; probe-documented-variables.lsp -- names that the documentation of BricsCAD lists among the functions: is each a function, a variable, or nothing? And the variables with a value that ATOMS-FAMILY lists. For AutoCAD and BricsCAD. (2026-12-27)
(vl-load-com)
(close (open okw-result-file "w"))
(defun dv-out (dv-s / dv-f) (setq dv-f (open okw-result-file "a")) (write-line dv-s dv-f) (close dv-f))
(defun dv-try (dv-text / dv-r)
  (setq dv-r (vl-catch-all-apply '(lambda () (eval (read dv-text)))))
  (dv-out (strcat dv-text " -> " (if (vl-catch-all-error-p dv-r) (strcat "error: " (vl-catch-all-error-message dv-r)) (vl-prin1-to-string dv-r)))))
(foreach dv-name '("lcm" "logxor" "vlr-document-reactor" "vlr-docmanager-reactor" "vl-catch-all-error-stack" "vlr-reaction-name" "vlr-reaction-names"
                   "vlr-current-reaction-name" "doc_clipboard" "dos_clipboard" "vle_g_vectol" "vle_g_vecTol" "bcad$disable-extended-error" "vle-nth0")
  (dv-try (strcat "(type " dv-name ")")))
(foreach dv-text '("vle_g_vectol" "(vle-vector-gettolerance)" "(setq vle_g_vectol 0.5)" "(vle-vector-gettolerance)" "(vle-vector-settolerance 0.25)" "vle_g_vectol"
                   "(vle-vector-isparallel '(1.0 0.0 0.0) '(1.0 0.1 0.0))" "(setq vle_g_vectol nil)" "(vle-vector-gettolerance)" "(vle-vector-settolerance 1.0e-10)" "vle_g_vectol" "(vle_g_vectol)"
                   "bcad$disable-extended-error" "(car nil nil)" "(setq bcad$disable-extended-error T)" "(car nil nil)" "(setq bcad$disable-extended-error nil)"
                   "(bcad$disable-extended-error)" "(vlr-document-reactor nil nil)")
  (dv-try dv-text))
(dv-out "variables with a value:")
(setq dv-kinds '())
(foreach dv-n (acad_strlsort (atoms-family 1))
  (if (and (/= (substr dv-n 1 3) "DV-") (/= (substr dv-n 1 3) "OKW"))
    (progn
      (setq dv-v (vl-catch-all-apply '(lambda () (type (vl-symbol-value (read dv-n))))))
      (if (and dv-v (not (vl-catch-all-error-p dv-v)) (not (member dv-v '(SUBR EXRXSUBR USUBR EXSUBR))))
        (dv-out (strcat "  " dv-n " " (vl-prin1-to-string dv-v)))))))
(dv-out "end")
