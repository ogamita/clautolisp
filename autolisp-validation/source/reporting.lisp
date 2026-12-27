(in-package #:clautolisp.alv)

(defun printable (value)
  (with-output-to-string (out)
    (loop for ch across value
          do (if (or (< (char-code ch) 32) (<= 127 (char-code ch) 159)
                     (member (char-code ch) (list #x2028 #x2029)))
                 (format out "\\u~4,'0X" (char-code ch))
                 (write-char ch out)))))

(defun write-unix-report (analysis &optional (stream *error-output*))
  (dolist (finding (analysis-diagnostics analysis))
    (let* ((span (finding-span finding))
           (path (or (and span (clautolisp.autolisp-reader:source-span-source-name span))
                     (finding-path finding) "alv")))
      (format stream "~A:" (printable path))
      (when span
        (format stream "~D:~D:"
                (clautolisp.autolisp-reader:source-span-start-line span)
                (clautolisp.autolisp-reader:source-span-start-column span)))
      (format stream " ~A: ~A [~A]~%"
              (string-downcase (symbol-name (finding-severity finding)))
              (printable (finding-message finding)) (finding-id finding))))
  analysis)

(defun exit-status (analysis &key (profile "correctness"))
  ;; The default full profile cannot silently pass in this preview.
  (cond ((or (analysis-incomplete-p analysis)
             (not (string= profile "syntax-preview"))) 2)
        ((some (lambda (finding) (eq :error (finding-severity finding)))
               (analysis-diagnostics analysis)) 1)
        (t 0)))
