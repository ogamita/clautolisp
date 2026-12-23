(in-package #:clautolisp.autolisp-builtins-core.tests)

(in-suite autolisp-builtins-core-suite)

;;;; The rules of issues/closed/deferred-dialect-warning-rules-section-7.issue:
;;;; strict prints the line and signals, the other dialects but lax print it
;;;; once per (caller, function, tag); --portability-warning-mode chooses
;;;; between the two.

(defun %rules-run (dialect-name source &optional mode)
  "SOURCE under DIALECT-NAME, in the --portability-warning-mode MODE when one
is given: (values RESULT STDERR), RESULT (:ERROR CODE) for an error."
  (reset-autolisp-symbol-table)
  (let ((*error-output* (make-string-output-stream)))
    (values (handler-case
                (run-autolisp-string
                 source
                 :setup-fn (lambda (context)
                             (%install-cador-and-core context)
                             (when mode
                               (clautolisp.autolisp-runtime:set-portability-warning-mode
                                context mode)))
                 :dialect (clautolisp.autolisp-reader:find-autolisp-dialect dialect-name))
              (autolisp-runtime-error (condition)
                (list :error (clautolisp.autolisp-runtime:autolisp-runtime-error-code
                              condition))))
            (get-output-stream-string *error-output*))))

(defparameter +rules-divergence+ "(>= nil 1 \"a\")"
  "A comparison the two products answer differently.")

(test strict-prints-the-line-then-signals
  (multiple-value-bind (result stderr)
      (%rules-run :strict +rules-divergence+)
    (is (equal '(:error :non-portable-construct) result))
    (is (= 1 (%occurrences "[comparison-divergence]" stderr)) "~S" stderr))
  ;; every evaluation, not once
  (multiple-value-bind (result stderr)
      (%rules-run :strict (format nil "(setq n 0)
        (repeat 3 (if (vl-catch-all-error-p (vl-catch-all-apply '(lambda () ~A) nil)) (setq n (1+ n))))
        n" +rules-divergence+))
    (is (eql 3 result))
    (is (= 3 (%occurrences "[comparison-divergence]" stderr)) "~S" stderr)))

(test strict-signals-before-any-side-effect
  ;; the file OPEN was asked for with a non-portable encoding is not made
  (let ((path (namestring (merge-pathnames
                           (format nil "clautolisp-rules-~D.txt" (random 1000000))
                           (uiop:temporary-directory)))))
    (unwind-protect
         (progn
           (is (equal '(:error :non-portable-construct)
                      (%rules-run :strict (format nil "(open ~S \"w\" \"utf8\")" path))))
           (is (not (probe-file path))))
      (ignore-errors (delete-file path)))))

(test the-warn-mode-gives-strict-its-warnings-back
  (multiple-value-bind (result stderr)
      (%rules-run :strict (format nil "(repeat 3 ~A) (list (type vle-nth0) (let ((x 1)) x))"
                                  +rules-divergence+)
                  :warn)
    (is (equal 1 (second result)) "~S" result)
    (is (not (null (first result))))
    (is (= 1 (%occurrences "[comparison-divergence]" stderr)) "~S" stderr)
    (is (= 1 (%occurrences "[ext-bricscad-undocumented]" stderr)) "~S" stderr))
  ;; LISPSYS is back too
  (is (not (null (%rules-run :strict "(getvar \"LISPSYS\")" :warn)))))

(test the-error-mode-works-under-any-dialect-but-lax
  (dolist (dialect '(:autocad-2022 :bricscad-v26 :clautolisp))
    (is (equal '(:error :non-portable-construct)
               (%rules-run dialect +rules-divergence+ :error))
        "~S" dialect)
    ;; the operators of the other vendor stay: only strict is their absence
    (is (equal '(:error :non-portable-construct)
               (if (eq dialect :bricscad-v26)
                   (%rules-run dialect "(acad-push-dbmod)" :error)
                   (%rules-run dialect "(vle-nth0 '(1))" :error)))
        "~S" dialect))
  (multiple-value-bind (result stderr) (%rules-run :lax +rules-divergence+ :error)
    (is (null result))
    (is (string= "" stderr))))

(test the-variable-silences-warnings-never-errors
  (let ((source (format nil "(setq *AUTOLISP-WARN-OUT-OF-DIALECT* nil) ~A"
                        +rules-divergence+)))
    (multiple-value-bind (result stderr) (%rules-run :clautolisp source)
      (is (null result))
      (is (string= "" stderr) "~S" stderr))
    (multiple-value-bind (result stderr) (%rules-run :strict source)
      (is (equal '(:error :non-portable-construct) result))
      (is (search "[comparison-divergence]" stderr) "~S" stderr))))

(test a-warning-is-printed-once-per-caller-function-and-tag
  (flet ((lines (source)
           (%occurrences "[comparison-divergence]"
                         (nth-value 1 (%rules-run :clautolisp source)))))
    ;; the same caller, two places, many turns
    (is (= 1 (lines "(defun f () (>= nil 1 \"a\") (>= nil 2 \"b\")) (repeat 5 (f))")))
    ;; two callers
    (is (= 2 (lines "(defun f () (>= nil 1 \"a\")) (defun g () (>= nil 1 \"a\")) (f) (g) (f) (g)")))
    ;; two functions
    (is (= 2 (lines "(defun f () (>= nil 1 \"a\") (> nil 1 \"a\")) (f) (f)")))
    ;; a LAMBDA is no caller: the DEFUN around it is
    (is (= 1 (lines "(defun f () (mapcar '(lambda (x) (>= nil x \"a\")) '(1 2)) (>= nil 1 \"a\")) (f)")))
    ;; the top level, outside any DEFUN
    (is (= 1 (lines "(>= nil 1 \"a\") (>= nil 1 \"a\")")))))

(test lispsys-does-not-exist-under-strict
  (multiple-value-bind (result stderr) (%rules-run :strict "(getvar \"LISPSYS\")")
    (is (null result))
    (is (string= "" stderr) "~S" stderr))
  (is (eq :error (first (%rules-run :strict "(setvar \"LISPSYS\" 1)"))))
  (is (not (null (%rules-run :clautolisp "(getvar \"LISPSYS\")")))))

(test warnings-about-a-result-never-signal
  ;; [encoding-replacement] reports what is lost, not a non-portable form
  (let ((path (namestring (merge-pathnames
                           (format nil "clautolisp-rules-~D.txt" (random 1000000))
                           (uiop:temporary-directory)))))
    (unwind-protect
         (multiple-value-bind (result stderr)
             (%rules-run :strict
                         (format nil "(setq *AUTOLISP-FILE-WRITE-ENCODING* \"windows-1252\" f (open ~S \"w\"))
                                      (write-line (chr 300) f) (close f) 7" path))
           (is (eql 7 result) "~S" result)
           (is (search "[encoding-replacement]" stderr) "~S" stderr))
      (ignore-errors (delete-file path)))))

(test the-lint-reports-everything-and-never-signals
  (let ((sink (make-string-output-stream)))
    (let ((clautolisp.autolisp-runtime:*enc-diagnostic-stream* sink))
      (is (not (consp (%rules-run :strict "(clal-lint-encoding-extensions
         '(progn (load \"a\" nil \"UTF-8\") (load \"b\" nil \"UTF-8\")))")))))
    (is (= 2 (%occurrences "[enc-extension-used]" (get-output-stream-string sink))))))
