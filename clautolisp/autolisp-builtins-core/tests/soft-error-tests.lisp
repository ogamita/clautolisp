(in-package #:clautolisp.autolisp-builtins-core.tests)

(in-suite autolisp-builtins-core-suite)

;;;; BricsCAD's soft errors (bricscad-error-handler-soft-errors) and STRCAT
;;;; of one argument. Measured on BricsCAD V25.2 fr_FR and V27.1 en_US
;;;; Windows, identical (soft-probe.lsp, soft-lines / soft-lines2 probes,
;;;; 2026-12-14).

(defun %soft-handler-trace (dialect form)
  "Under DIALECT, the trace an *ERROR* handler leaves when it evaluates FORM
\(AutoLISP text) after a (/ 1 0): (START), then (START AFTER VALUE) when the
handler went on past FORM."
  (let ((*error-output* (make-broadcast-stream))
        (*standard-output* (make-broadcast-stream)))
    (reset-autolisp-symbol-table)
    (install-core-builtins)
    (%error-handler-run
     (format nil "(setq *AUTOLISP-DIALECT* '~A trace nil)
                  (defun *error* (m)
                    (setq trace (list 'start))
                    (setq v ~A)
                    (setq trace (list 'start 'after v)))"
             dialect form))
    ;; A fatal error inside the handler leaves it, as at the toplevel.
    (handler-case (%error-handler-run "(/ 1 0)")
      (clautolisp.autolisp-runtime:autolisp-runtime-error () nil))
    (let ((trace (autolisp-symbol-value (intern-autolisp-symbol "TRACE"))))
      (mapcar (lambda (x)
                (cond ((typep x 'autolisp-symbol) (autolisp-symbol-name x))
                      ((typep x 'autolisp-string) (autolisp-string-value x))
                      (t x)))
              trace))))

(test bricscad-argument-errors-are-soft-inside-error
  (dolist (form '("(strcat \"x\" nil)" "(strlen nil)" "(strcase 1)" "(substr \"abc\" nil)"
                  "(atoi nil)" "(itoa \"x\")" "(+ 1 nil)" "(- 1 nil)" "(* 1 nil)" "(/ 1 nil)"
                  "(< 1 nil)" "(abs \"a\")" "(sin nil)" "(fix nil)" "(nth nil '(1))"
                  "(length 1)" "(last 1)" "(assoc 1 2)" "(member 1 2)" "(ascii nil)"
                  "(vl-string-trim \" \" nil)" "(rtos \"a\")" "(open nil \"r\")"
                  "(exit)" "(quit)"))
    (is (equal '("START" "AFTER" nil) (%soft-handler-trace "bricscad-v27" form))
        "bricscad-v27 ~A" form))
  ;; even in a function the handler calls, and under vl-catch-all-apply
  (is (equal '("START" "AFTER" nil)
             (%soft-handler-trace "bricscad-v25"
                                  "(vl-catch-all-error-p (vl-catch-all-apply 'strlen '(nil)))"))))

(test bricscad-fatal-errors-inside-error
  (dolist (form '("(car 1)" "(cadr 1)" "(cdr 1)" "(/ 1 0)" "(sqrt -1)"
                  "(soft-probe-undefined-function)" "(error \"x\")"
                  "(strcat \"x\" (car 1))"))
    (is (equal '("START") (%soft-handler-trace "bricscad-v27" form))
        "bricscad-v27 ~A" form)))

(test other-dialects-keep-every-error-fatal-inside-error
  (dolist (dialect '("clautolisp" "autocad-2026" "strict"))
    (is (equal '("START") (%soft-handler-trace dialect "(strlen nil)"))
        "~A (strlen nil)" dialect)))

(test bricscad-strcat-of-one-argument-returns-it
  (let ((*error-output* (make-broadcast-stream)))
    (reset-autolisp-symbol-table)
    (is (eql 1 (%al "(progn (setq *AUTOLISP-DIALECT* 'bricscad-v27) (strcat 1))")))
    (reset-autolisp-symbol-table)
    (is (null (%al "(progn (setq *AUTOLISP-DIALECT* 'bricscad-v27) (strcat nil))")))
    (reset-autolisp-symbol-table)
    (is (%al "(progn (setq *AUTOLISP-DIALECT* 'bricscad-v27)
                     (vl-catch-all-error-p (vl-catch-all-apply 'strcat (list \"x\" nil))))"))
    (reset-autolisp-symbol-table)
    (is (%al "(progn (setq *AUTOLISP-DIALECT* 'clautolisp)
                     (vl-catch-all-error-p (vl-catch-all-apply 'strcat (list 1))))"))))

(test error-messages-print-reals-as-autolisp-does
  (reset-autolisp-symbol-table)
  (let ((message (%al "(vl-catch-all-error-message (vl-catch-all-apply 'strlen (list 1.5)))")))
    (is (search "1.5" (autolisp-string-value message)))
    (is (null (search "d0" (autolisp-string-value message))))))
