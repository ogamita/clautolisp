(in-package #:clautolisp.alv)

(defun resolve-reader-dialect (name)
  (or (clautolisp.autolisp-reader:find-autolisp-dialect name)
      (error "Unknown reader dialect: ~A" name)))

(defun reader-options (analysis path)
  (clautolisp.autolisp-reader:reader-options-from-dialect
   (analysis-dialect analysis) :source-name path))

(defun reader-finding (analysis diagnostic path)
  (let* ((code (clautolisp.autolisp-reader:diagnostic-code diagnostic))
         (id (case code
               (:unexpected-eof
                (if (search "inside list" (clautolisp.autolisp-reader:diagnostic-message diagnostic))
                    "ALV-READ-003" "ALV-READ-107"))
               (:unexpected-token "ALV-READ-002")
               (:integer-overflow-read-as-real "ALV-READ-004")
               ((:invalid-unicode-escape :invalid-unicode-codepoint :dangling-string-escape)
                "ALV-READ-103")
               (:unterminated-block-comment "ALV-READ-108")
               (:unterminated-string "ALV-READ-104")
               (:unexpected-right-paren "ALV-READ-105")
               ((:misplaced-dot :dotted-tail-extra) "ALV-READ-106")
               (otherwise "ALV-READER")))
         (severity (clautolisp.autolisp-reader:diagnostic-severity diagnostic)))
    (add-finding analysis id
                 (clautolisp.autolisp-reader:diagnostic-message diagnostic)
                 :span (clautolisp.autolisp-reader:diagnostic-span diagnostic)
                 :path path :severity severity :reader-code code)))

(defun read-source (analysis path thunk)
  ;; Reader conditions must not drop already parsed forms or execute them.
  (handler-case
      (let ((result (funcall thunk)))
        (dolist (diagnostic (clautolisp.autolisp-reader:read-result-diagnostics result))
          (reader-finding analysis diagnostic path))
        (clautolisp.autolisp-reader:read-result-objects result))
    (clautolisp.autolisp-reader:syntax-error (condition)
      ;; Reader's documented condition format argument holds the diagnostic.
      (let ((diagnostic (first (simple-condition-format-arguments condition))))
        (if (typep diagnostic 'clautolisp.autolisp-reader:diagnostic)
            (reader-finding analysis diagnostic path)
            (add-finding analysis "ALV-READER" "Malformed source" :path path)))
      (clautolisp.autolisp-reader:syntax-error-objects-before condition))
    (clautolisp.autolisp-reader:source-decoding-error (condition)
      (setf (analysis-incomplete-p analysis) t)
      (add-finding analysis "ALV-READ-001"
                   (format nil "Cannot decode source as ~A~@[ at byte offset ~D~]"
                           (clautolisp.autolisp-reader:source-decoding-error-encoding condition)
                           (clautolisp.autolisp-reader:source-decoding-error-offset condition))
                   :path path)
      nil)
    (stream-error ()
      (setf (analysis-incomplete-p analysis) t)
      (add-finding analysis "ALV-INPUT" "Cannot read input source" :path path)
      nil)
    (clautolisp.autolisp-reader:protected-lisp-source ()
      (setf (analysis-incomplete-p analysis) t)
      (add-finding analysis "ALV-READ-005" "Protected or binary source is not analyzable"
                   :severity :warning :path path)
      nil)
    (file-error ()
      (setf (analysis-incomplete-p analysis) t)
      (add-finding analysis "ALV-INPUT" "Cannot open input source" :path path)
      nil)))

(defun parse-source (analysis path text)
  (let ((dialect (analysis-dialect analysis)))
    (let ((result (cached-read analysis path text
                   (lambda () (clautolisp.autolisp-reader:read-forms-from-string
     text :source-name path :options (reader-options analysis path)
     :token-mode (clautolisp.autolisp-reader:autolisp-dialect-token-mode dialect)
     :warn-on-integer-overflow-p (clautolisp.autolisp-reader:autolisp-dialect-warn-on-integer-overflow-p dialect)
     :extended-string-escapes-p (clautolisp.autolisp-reader:autolisp-dialect-extended-string-escapes-p dialect))))))
      (when (search "alv-" text :test #'char-equal)
        (push (list path text (clautolisp.autolisp-reader:read-result-objects result))
              (analysis-comments analysis)))
      result)))

(defun parse-file (analysis path requested)
  (when (uiop:directory-exists-p path) (error 'file-error :pathname path))
  (let ((kind (clautolisp.autolisp-reader.internal::protected-lisp-file-kind path)))
    (when kind
      (error 'clautolisp.autolisp-reader:protected-lisp-source :pathname path :kind kind)))
  (let ((bytes (clautolisp.autolisp-reader.internal::%read-file-octets path)))
    (multiple-value-bind (bom start) (source-bom bytes)
      (let* ((explicit (canonical-encoding requested))
             (encoding (or bom explicit :utf-8)))
        (when (and bom explicit (not (eq explicit bom))
                   (not (and (eq explicit :utf-16) (member bom '(:utf-16le :utf-16be)))))
          (add-finding analysis "ALV-READ-101"
                       (format nil "~A BOM conflicts with declared ~A" bom explicit) :path path))
        (let ((text (decode-source bytes encoding start path)))
          (unless text
            ;; Retain host-only codecs for which no portable byte map exists.
            (return-from parse-file
              (clautolisp.autolisp-reader:read-forms-from-file
               path :external-format encoding :options (reader-options analysis path))))
          (setf (gethash path (analysis-byte-maps analysis)) (byte-map text encoding start))
          (parse-source analysis path text))))))

(defun analyze-string (text &key (path "<string>") (dialect "strict") (check-calls t) globals require-declarations advanced migration cache)
  (let ((analysis (make-analysis :migration migration :cache cache :advanced advanced :globals (mapcar #'string-upcase globals)
                                 :require-declarations require-declarations
                                 :dialect (resolve-reader-dialect dialect)
                                 :units (list path))))
    (index-forms analysis (read-source analysis path (lambda () (parse-source analysis path text))))
    (complete-index analysis check-calls)))

(defun static-load-path (caller name)
  ;; A source expression may only discover files below its own directory.
  ;; Check containment again after resolving symlinks. No CAD search path.
  (ignore-errors
    (let* ((dir (uiop:pathname-directory-pathname (truename caller)))
           (relative (uiop:parse-native-namestring (substitute #\/ #\\ name))))
      (when (and (string-equal "lsp" (pathname-type relative))
                 (not (find #\: name))
                 (not (wild-pathname-p relative))
                 (not (uiop:absolute-pathname-p relative))
                 (not (member :up (pathname-directory relative))))
        (let ((file (truename (merge-pathnames relative dir))))
          (when (and (uiop:subpathp file dir) (string-equal "lsp" (pathname-type file))
                     (uiop:file-exists-p file))
            (namestring file)))))))

(defun make-load-reader (analysis external-format)
  (let ((seen (make-hash-table :test 'equal)))
    (loop for path in (analysis-units analysis)
          for forms in (reverse (analysis-unit-forms analysis))
          do (setf (gethash (namestring (truename path)) seen) forms))
    (lambda (path)
      (multiple-value-bind (forms present) (gethash path seen)
        (if present forms
            (let* ((old (analysis-diagnostics analysis))
                   (unit (read-source analysis path (lambda () (parse-file analysis path external-format)))))
              (setf (analysis-units analysis) (append (analysis-units analysis) (list path)))
              (index-forms analysis unit)
              ;; Index once, but never schedule a runtime source as a
              ;; startup unit. Each LOAD interprets it in its own frame.
              (push (pop (analysis-unit-forms analysis)) (analysis-load-forms analysis))
              (setf (gethash path seen)
                    (unless (or (analysis-incomplete-p analysis)
                                (loop for tail on (analysis-diagnostics analysis)
                                      until (eq tail old)
                                      thereis (eq :error (finding-severity (car tail)))))
                      unit))))))))

(defun analyze-loose-files (paths &key load-files (dialect "strict") external-format encodings (check-calls t) globals require-declarations advanced migration cache)
  (let* ((paths (mapcar (lambda (path) (etypecase path
                                         (string path)
                                         (pathname (namestring path)))) paths))
         (analysis (make-analysis :migration migration :cache cache :advanced advanced :globals (mapcar #'string-upcase globals)
                                 :require-declarations require-declarations
                                 :dialect (resolve-reader-dialect dialect)
                                  :units (copy-list paths))))
    (unless paths (setf (analysis-incomplete-p analysis) t))
    (dolist (path paths)
      (index-forms analysis (read-source analysis path (lambda () (parse-file analysis path (or external-format (cdr (assoc path encodings :test #'equal))))))))
    (attach-byte-spans
     (complete-index analysis check-calls
                     (unless (analysis-incomplete-p analysis) (make-load-reader analysis external-format))
                     (remove-duplicates (mapcar (lambda (p) (namestring (truename p))) load-files)
                                        :test #'equal)))))
