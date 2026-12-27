(in-package #:clautolisp.alv)

(defun uri-path (path)
  (with-output-to-string (s)
    (when (uiop:string-prefix-p "/" path) (write-string "file://" s))
    (loop for b across (babel:string-to-octets path :encoding :utf-8)
          do (if (or (<= 65 b 90) (<= 97 b 122) (<= 48 b 57) (find (code-char b) "-._~/"))
                 (write-char (code-char b) s) (format s "%~2,'0X" b)))))

(defun sarif-result (f)
  (let* ((span (finding-span f))
         (location (list :artifact-location (list :uri (uri-path (diagnostic-path f))))))
    (when span
      (setf (getf location :region)
            (list :start-line (clautolisp.autolisp-reader:source-span-start-line span)
                  :start-column (clautolisp.autolisp-reader:source-span-start-column span))))
    (append (list :rule-id (finding-id f)
                  :level (case (finding-severity f) (:error "error") (:warning "warning") (t "note"))
                  :message (list :text (finding-message f))
                  :locations (list (list :physical-location location))
                  :baseline-state (or (finding-baseline f) "new"))
            (when (finding-fingerprint f)
              (list :partial-fingerprints (list :alv (finding-fingerprint f))))
            (when (finding-waivers f)
              (list :suppressions
                    (loop for w in (finding-waivers f)
                          collect (list :kind (if (getf w :inline) "inSource" "external")
                                        :justification (getf w :reason))))))))

(defun write-sarif (analysis profile stream)
  (write-json (list :version "2.1.0"
                    :runs (list (list :tool '(:driver (:name "alv"))
                                      :column-kind "unicodeCodePoints"
                                      :properties (list :exit (exit-status analysis :profile profile)
                                                        :gaps (coverage-reasons analysis))
                                      :results (mapcar #'sarif-result (ordered-report-findings analysis)))))
              stream)
  (terpri stream))
