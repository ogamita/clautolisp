(in-package #:clautolisp.alv)

(defun printable (value)
  (with-output-to-string (out)
    (loop for ch across value
          do (if (or (< (char-code ch) 32) (<= 127 (char-code ch) 159)
                     (member (char-code ch) (list #x2028 #x2029)))
                 (format out "\\u~4,'0X" (char-code ch))
                 (write-char ch out)))))

(defun diagnostic-path (finding)
  (or (and (finding-span finding)
           (clautolisp.autolisp-reader:source-span-source-name (finding-span finding)))
      (finding-path finding) "alva"))

(defun diagnostic-key (finding)
  (let ((span (finding-span finding)))
    (list (diagnostic-path finding)
          (if span (clautolisp.autolisp-reader:source-span-start-line span) 0)
          (if span (clautolisp.autolisp-reader:source-span-start-column span) 0)
          (finding-id finding)
          (if span (clautolisp.autolisp-reader:source-span-end-line span) 0)
          (if span (clautolisp.autolisp-reader:source-span-end-column span) 0)
          (symbol-name (finding-severity finding))
          (finding-message finding)
          (if (finding-reader-code finding) (symbol-name (finding-reader-code finding)) ""))))

(defun diagnostic-key< (left right)
  ;; Corresponding fields have the same type. Compare coordinates numerically.
  (loop for a in left for b in right
        unless (equal a b) return (if (numberp a) (< a b) (string< a b))))

(defun ordered-report-findings (analysis)
  (let ((seen (make-hash-table :test 'equal))
        (entries '()))
    (dolist (finding (analysis-diagnostics analysis))
      (let ((key (diagnostic-key finding)))
        (unless (gethash key seen)
          (setf (gethash key seen) t)
          (push (cons key finding) entries))))
    (mapcar #'cdr (sort entries #'diagnostic-key< :key #'car))))

(defun write-unix-finding (finding stream)
    (let ((span (finding-span finding))
          (path (diagnostic-path finding)))
      (format stream "~A:" (printable path))
      (when span
        (format stream "~D:~D:"
                (clautolisp.autolisp-reader:source-span-start-line span)
                (clautolisp.autolisp-reader:source-span-start-column span)))
      (format stream " ~A: ~A [~A]"
              (string-downcase (symbol-name (finding-severity finding)))
              (printable (finding-message finding)) (finding-id finding))
      (dolist (s (finding-suggestions finding))
        (format stream "~%~A:~D:~D: note: ~A: consider ~A under ~A assuming ~{~A~^, ~}"
                (printable path) (getf s :line) (getf s :column)
                (getf s :id) (getf s :expression) (getf s :target) (getf s :assumptions)))
      (dolist (w (finding-waivers finding))
        (format stream " [waived ~A: ~A]" (printable (getf w :id)) (printable (getf w :reason))))))

(defun write-unix-report (analysis &optional (stream *error-output*))
  (dolist (finding (ordered-report-findings analysis))
    (write-unix-finding finding stream)
    (terpri stream))
  analysis)

(defun coverage-reasons (analysis)
  (cond ((analysis-calls-blocked-p analysis) '("Source errors blocked call analysis"))
        ((and (analysis-incomplete-p analysis) (null (analysis-gaps analysis)))
         '("Analysis interrupted"))
        (t (analysis-gaps analysis))))

(defun exit-status (analysis &key (profile "correctness"))
  (let ((failed (some #'active-error-p (analysis-diagnostics analysis))))
    (cond ((analysis-incomplete-p analysis) 2)
          ((not (member profile '("correctness" "assurance" "security" "portability" "refactoring" "architecture" "syntax-preview" "calls-preview")
                        :test #'equal)) 2)
          ;; Syntax errors are definitive. Hiding them cannot make the
          ;; skipped invocation pass successful.
          ((and (not (search "-preview" profile))
                (or (analysis-gaps analysis)
                    (and (analysis-calls-blocked-p analysis) (not failed)))) 2)
          (failed 1)
          (t 0))))
