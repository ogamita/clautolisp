;;; probe-getucs.lsp -- vle-vector-getucs on a spread of normals, and how a
;;; negative zero prints (vle-extension-vendor-divergences, the getucs
;;; baseline). Optional: set PG-FILE to an open write stream before loading.

(if (not (boundp 'pg-file)) (setq pg-file nil))

(defun pg-emit (line)
  (princ line) (terpri)
  (if pg-file (write-line line pg-file))
  nil)

(defun pg-case (text / r)
  (setq r (vl-catch-all-apply 'eval (list (read text))))
  (pg-emit (strcat "PROBE-GETUCS " text " => "
                   (if (vl-catch-all-error-p r)
                       (strcat "ERROR: " (vl-catch-all-error-message r))
                       (vl-prin1-to-string r)))))

(pg-emit (strcat "PROBE-GETUCS ACADVER " (getvar "ACADVER")))
(foreach text '("(- 0.0)" "(* -1.0 0.0)" "(list (- 0.0) 1.0)"
                "(= (- 0.0) 0.0)" "(minusp (- 0.0))"
                "(vle-vector-getucs (list 0.0 0.0 1.0))"
                "(vle-vector-getucs (list 0.0 0.0 -1.0))"
                "(vle-vector-getucs (list 0.01 0.0 1.0))"
                "(vle-vector-getucs (list 0.0 0.01 1.0))"
                "(vle-vector-getucs (list 0.01 0.0 -1.0))"
                "(vle-vector-getucs (list 1.0 0.0 0.0))"
                "(vle-vector-getucs (list -1.0 0.0 0.0))"
                "(vle-vector-getucs (list 0.0 1.0 0.0))"
                "(vle-vector-getucs (list 0.0 -1.0 0.0))"
                "(vle-vector-getucs (list 1.0 1.0 1.0))"
                "(vle-vector-getucs (list 0.0 0.0 5.0))"
                "(vle-vector-getucs (list 3.0 4.0 0.0))"
                "(vle-vector-getucs (list 0.015 0.0 1.0))"
                "(vle-vector-getucs (list 0.0 0.0 0.0))"
                "(mapcar 'minusp (cadr (vle-vector-getucs (list 0.01 0.0 1.0))))")
  (pg-case text))
(pg-emit "PROBE-GETUCS END")
(princ)
