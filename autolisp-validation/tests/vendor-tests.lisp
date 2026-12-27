(in-package #:clautolisp.alv)

(defun observation-value (program dialect)
  (let* ((a (analyze-string program :dialect dialect))
         (v (analysis-last-value a)))
    (cond ((some (lambda (f) (member (finding-id f) '("ALV-CALL-002" "ALV-CALL-003")
                                      :test #'equal)) (analysis-diagnostics a)) "error")
          ((or (analysis-incomplete-p a) (analysis-gaps a) (analysis-diagnostics a)) "unknown")
          ((null v) "nil")
          ((or (known-list-p v) (proper-form-p v)) "list")
          ((typep v 'clautolisp.autolisp-reader:integer-object)
           (princ-to-string (clautolisp.autolisp-reader:integer-object-value v)))
          ((name-of v) (name-of v))
          (t "unknown"))))

(defun check-vendor-observations ()
  (let* ((dir (asdf:system-relative-pathname "autolisp-validation" "tests/"))
         (records (uiop:read-file-lines (merge-pathnames "bricscad-v26.txt" dir)))
         (probe (uiop:read-file-string (merge-pathnames "vendor-probe.lsp" dir)))
         (cases (remove-if-not
                 (lambda (form) (and (proper-form-p form)
                                     (named-p (first (form-items form)) "ALV-OBSERVE")))
                 (clautolisp.autolisp-reader:read-result-objects
                  (clautolisp.autolisp-reader:read-forms-from-string probe)))))
    (assert (and (= 8 (length cases)) (= 9 (length records))
                 (equal "OBSERVATIONS 8" (car (last records)))))
    (loop for form in cases for record in records
          for key = (project-text (second (form-items form)))
          for expr = (project-text (third (form-items form)))
          for source = (if (equal key "alv.dynamic")
                           (concatenate 'string (subseq probe (search "(defun alv-dynamic" probe)
                                                        (search "(alv-observe " probe)) expr)
                           expr)
          for token = (observation-value source "bricscad-v26")
          unless (equal record (format nil "OBSERVE ~A ~A" key token))
            do (error "Expected ~A, inferred ~A" record token)))
  ;; Treat vendor logs as inert text. Never pass them to the host Lisp reader.
  (dolist (case '(("autocad-2022" "autocad/ms-windows/20260831T130043Z" "nil")
                  ("bricscad-v26" "bricscad/macos/20260831T140019Z" "list")))
    (destructuring-bind (dialect run expected) case
      (let* ((file (asdf:system-relative-pathname "autolisp-validation"
                                                  (format nil "../probe-results/~A/results.sexp" run)))
             (lines (uiop:read-file-lines file :external-format :latin-1)))
        (dolist (sample '(("foreach with NO BODY" "(foreach i '(1 2 3))" nil)
                          ("loop variable is a global" "(setq e 'outer) (foreach e '(1) e) e" "OUTER")
                          ("empty list -- no iteration" "(setq e 'before) (foreach e nil (setq e nil)) e" "BEFORE")
                          ("loop variable is a /-local of the CALLER"
                           "(defun h () (foreach e '(1) e)) (defun g (/ e) (setq e 'before) (h) e) (g)"
                           "BEFORE")))
          (destructuring-bind (label expr value) sample
            (let* ((want (or value expected))
                   (suffix (cond ((equal want "nil") "(VALUE))")
                                 ((equal want "list") "(VALUE 1 2 3))")
                                 (t (format nil "(VALUE . ~A))" want)))))
              (assert (some (lambda (line) (and (search label line) (search "foreach-scope" line)
                                                (search "\"ok\"" line) (search suffix line))) lines))
              (assert (equal want (observation-value expr dialect)))))))))
  (format t "ALV vendor comparisons passed (8 direct, 8 archived).~%"))
