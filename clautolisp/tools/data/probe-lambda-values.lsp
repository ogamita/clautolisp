;; probe-lambda-values.lsp -- a lambda value made six ways and called four ways,
;; in LOADED code (deferred-autocad-function-lambda-variable-call). Run on
;; AutoCAD 2022 accoreconsole and BricsCAD V25.2, 2026-12-18; results in the issue.
;; okw-result-file names the output file.
;; A lambda value called through a variable, in LOADED code
;; (deferred-autocad-function-lambda-variable-call).
(setq sr-f (open okw-result-file "w"))
(defun sr-out (s) (write-line s sr-f))
(defun sr (label thunk / r)
  (setq r (vl-catch-all-apply thunk nil))
  (sr-out (strcat label " => "
                  (if (vl-catch-all-error-p r)
                    (strcat "ERROR " (vl-catch-all-error-message r))
                    (vl-prin1-to-string r)))))
(sr "version" (function (lambda () (list (getvar "ACADVER") (getvar "LISPSYS")))))
;; the values, made five ways
(setq fl-function (function (lambda (x) (* x 10))))
(setq fl-quote '(lambda (x) (* x 10)))
(setq fl-bare (lambda (x) (* x 10)))
(setq fl-eval-function (eval (read "(function (lambda (x) (* x 10)))")))
(setq fl-eval-bare (eval (read "(lambda (x) (* x 10))")))
(defun fl-maker () (function (lambda (x) (* x 10))))
(setq fl-made (fl-maker))
(defun fl-call (g) (g 2))
(foreach name '(fl-function fl-quote fl-bare fl-eval-function fl-eval-bare fl-made)
  (setq fl-name (vl-symbol-name name))
  (setq fl-value (eval name))
  (sr (strcat "TYPE " fl-name) (function (lambda () (type fl-value))))
  (sr (strcat "PRINT " fl-name) (function (lambda () fl-value)))
  (sr (strcat "CALL-VAR " fl-name) (function (lambda () (fl-value 2))))
  (sr (strcat "APPLY " fl-name) (function (lambda () (apply fl-value '(2)))))
  (sr (strcat "MAPCAR " fl-name) (function (lambda () (mapcar fl-value '(1 2)))))
  (sr (strcat "PASSED " fl-name) (function (lambda () (fl-call fl-value)))))
;; inline forms, as written in source
(sr "INLINE mapcar function" (function (lambda () (mapcar (function (lambda (x) (* x 10))) '(1 2)))))
(sr "INLINE mapcar quote" (function (lambda () (mapcar '(lambda (x) (* x 10)) '(1 2)))))
(sr "INLINE apply function" (function (lambda () (apply (function (lambda (x) (* x 10))) '(2)))))
(sr "INLINE call ((lambda ...) 2)" (function (lambda () ((lambda (x) (* x 10)) 2))))
(sr-out "FL-DONE")
(close sr-f)
