(in-package #:clautolisp.alv)

(defun usage (stream)
  (format stream "Usage: alva [OPTIONS] [--] FILE ...~%~
                  alva --generate-config [FILE]   Write a new policy or print it to stdout (also --output FILE). Existing files are preserved (exit 2).~%~
                  Supply ordered sources or one .prj, .prv or .alpm descriptor.~%~
                  --profile NAME[,NAME...] | all   Union of checks, default correctness.~%~
                  Profiles: correctness assurance security portability refactoring architecture syntax-preview calls-preview~%~
                  ALV-BIND-008 checks global function replacements under architecture with :redefinition-policy \"forbid\".~%~
                  ALV-CMD-025 checks SAVE with :edition and :save-intent in the portability profile.~%~
                  ALV-CMD-022 checks AutoCAD 2026 INSERT under portability with :insert-interface in :command-facts.~%~
                  ALV-CMD-003 checks native versus redefined dispatch using :command-identity-contract with :name, :locale and :commands in --config.~%~
                  Native UNDEFINE and REDEFINE update command availability in source order.~%~
                  ALV-CMD-002 checks option prompts and measured shortcuts using :option-locale in --config (default fr_FR).~%~
                  ALV-CMD-001 checks localized command names against GETCNAME tables.~%~
                  ALV-CMD-015 requires a target-specific :migration contract in --config.~%~
                  --load-file FILE   Possible dynamic LOAD source, repeat for alternatives.~%~
                  --dialect NAME   --encoding NAME   --global NAME   --require-declarations~%~
                  --profile security and assurance check BIMPYTHON script approvals (ALV-CMD-169).~%~
                  --profile assurance checks ALV-CMD-013 (Report unresolved command inputs).~%~
                  --advanced checks ALV-CMD-004 through 012 and 014. Use --profile assurance for ALV-CMD-013.~%~
                  --advanced and portability use :command-facts in --config. ALV-CMD-031 checks PDF-only PLOT targets.~%~
                  --advanced   --infer-dependencies   --config FILE   --exceptions FILE~%~
                  --format unix|json|sexp|junit|sarif   --output FILE   --junit FILE~%~
                  -h, --help   --version~%~
                  Exit 0 for no active errors, 1 for errors, 2 for failure or incomplete coverage.~%~
                  Ctrl+C exits silently by default (130).~%~
                  --debug   Print a Lisp backtrace on internal errors or Ctrl+C to stderr.~%"))

(defun profile-migration (profile policy)
  (flet ((enabled (id)
           (not (eq :off (getf (cdr (assoc id (getf policy :rules) :test #'equal)) :level)))))
    (let* ((names (parse-profile-selection profile))
           (refactor (intersection names '("refactoring" "architecture") :test #'equal)))
      (append (when (and (member "architecture" names :test #'equal)
                         (enabled "ALV-BIND-008")
                         (equal "forbid" (getf policy :redefinition-policy)))
                (list :forbid-redefinition t))
              (when (or refactor (member "portability" names :test #'equal))
                (list :portability t :skip-names (not (enabled "ALV-CMD-001"))
                      :command-facts (getf policy :command-facts)
                      :save-switch (and (enabled "ALV-CMD-025")
                                        (equal "full" (getf (getf policy :command-facts) :edition))
                                        (equal "switch" (getf (getf policy :command-facts) :save-intent)))
                      :insert-interface (when (enabled "ALV-CMD-022")
                                          (getf (getf policy :command-facts) :insert-interface))
                      :command-identity-contract (when (enabled "ALV-CMD-003")
                                                   (getf policy :command-identity-contract))
                      :option-locale (when (enabled "ALV-CMD-002")
                                       (getf policy :option-locale "fr_FR"))))
              (when (and refactor (enabled "ALV-CMD-015"))
                (list :migration (getf policy :migration)))))))

(defvar *debug-backtraces* nil)

(defun debug-backtrace (reason)
  ;; Called before the stack unwinds. Keep diagnostic failures from
  ;; masking the original condition, including a second interrupt.
  (when *debug-backtraces*
    (let ((*debug-backtraces* nil) (*print-level* 3) (*print-length* 5)
          (*print-circle* t))
      (ignore-errors
        (format *error-output* "~&alva: ~A~%Backtrace:~%" reason)
        #+sbcl (sb-debug:print-backtrace :stream *error-output* :count 64)
        #+ccl (ccl:print-call-history :stream *error-output* :count 64 :detailed-p nil)
        #-(or sbcl ccl) (uiop:print-backtrace :stream *error-output*)
        (finish-output *error-output*)))))

(defun trace-internal-error (condition)
  (unless (or (typep condition 'file-error) (typep condition 'stream-error))
    (debug-backtrace "internal error")))

(defun main (&optional (arguments (uiop:command-line-arguments)))
  (handler-case
      (let ((*debug-backtraces* nil) (generate nil) (original arguments)
            (advanced nil) (infer nil) (dialect nil) (profile nil) (profiles nil) (policy nil) (encoding nil)
            (format "unix") (output nil) (junit nil) (config nil) (exceptions nil)
            (load-files nil) (globals nil) (require-declarations nil) (paths nil) (options-p t))
        (loop while arguments
              do (let ((argument (pop arguments)))
                   (cond
                   ((and options-p (equal argument "--debug"))
                    (setf *debug-backtraces* t))
                   ((and options-p (equal argument "--generate-config"))
                    (setf generate t))
                   ((and generate (equal argument "-")) (push argument paths))
                   ((and options-p (equal argument "--version"))
                    (format t "alva ~A~%" *version*) (return-from main 0))
                   ((and options-p (member argument '("-h" "--help") :test #'string=))
                    (usage *standard-output*) (return-from main 0))
                   ((and options-p (string= argument "--")) (setf options-p nil))
                   ((and options-p (string= argument "--infer-dependencies"))
                    (setf advanced t infer t))
                   ((and options-p (string= argument "--advanced")) (setf advanced t))
                   ((and options-p (string= argument "--require-declarations"))
                    (setf require-declarations t))
                   ((and options-p (string= argument "--exceptions"))
                    (unless arguments (error "Expected --exceptions FILE"))
                    (push (pop arguments) exceptions))
                   ((and options-p (string= argument "--config"))
                    (unless (and arguments (null config)) (error "Expected one --config FILE"))
                    (setf config (pop arguments)))
                   ((and options-p (string= argument "--load-file"))
                    (unless arguments (error "Expected --load-file FILE"))
                    (push (pop arguments) load-files))
                   ((and options-p (string= argument "--global"))
                    (unless (and arguments (plusp (length (first arguments))))
                      (error "Missing global name"))
                    (push (pop arguments) globals))
                   ((and options-p (member argument '("--dialect" "--profile" "--encoding" "--format" "--output" "--junit") :test #'string=))
                    (unless arguments (error "Missing argument for ~A" argument))
                    (let ((value (pop arguments)))
                      (cond ((string= argument "--dialect") (setf dialect value))
                            ((string= argument "--profile") (setf profile value))
                            ((string= argument "--format") (setf format value))
                            ((string= argument "--output")
                             (when output (error "Duplicate --output"))
                             (setf output value))
                            ((string= argument "--junit")
                             (when junit (error "Duplicate --junit"))
                             (setf junit value))
                            (t (setf encoding (intern (string-upcase value) "KEYWORD"))))))
                   ((and options-p (plusp (length argument)) (char= (char argument 0) #\-))
                    (error "Unknown option: ~A" argument))
                   (t (push argument paths)))))
        (when generate
          (when *debug-backtraces*
            ;; Preserve option values such as --output --debug.
            (setf original
                  (loop with rest = original while rest
                        for arg = (pop rest)
                        unless (equal arg "--debug") collect arg
                        when (equal arg "--output") collect (pop rest))))
          (unless (or (equal original '("--generate-config"))
                      (and (= (length paths) 1) (equal original (list "--generate-config" (first paths))))
                      (and output (or (equal original (list "--generate-config" "--output" output))
                                      (equal original (list "--output" output "--generate-config")))))
            (error "Use --generate-config [FILE] without analysis options"))
          (write-default-config (or output (first paths)))
          (return-from main 0))
        (check-destinations (append exceptions (if config (cons config paths) paths)) output junit format)
        (when config
          (handler-case
              (setf policy (load-policy config))
            (error (condition)
              (when (or junit (equal format "junit"))
                (let ((failure (make-analysis :incomplete-p t :units (list config))))
                  (add-finding failure "ALV-CONFIG" (princ-to-string condition) :path config)
                  (emit-report failure "unconfigured" "junit" (or junit output))))
              (error condition))))
        (setf dialect (or dialect (first (getf policy :targets)) "strict")
              profile (or profile (format nil "~{~A~^,~}" (getf policy :profiles '("correctness"))))
              profiles (parse-profile-selection profile)
              globals (append globals (getf policy :globals))
              require-declarations (or require-declarations (getf policy :require-declarations)))
        (unless paths (error "No input files supplied"))
        (unless profiles (error "Unsupported profile: ~A" profile))
        (unless (equal profile "all")
          (setf profile (format nil "~{~A~^,~}" profiles)))
        (unless (or (null encoding) (member (canonical-encoding encoding) '(:utf-16le :utf-16be :cp1252))
                    (clautolisp.autolisp-reader:external-format-available-p encoding))
          (error "Unsupported encoding: ~A" encoding))
        (when (intersection profiles '("architecture" "assurance" "security") :test #'equal) (setf advanced t))
        (when (and (not advanced) (or (getf policy :checks) (getf policy :entry-points)
                                      (getf policy :preserved-functions)
                                      (getf policy :load-sites) (getf policy :external-functions)))
          (error "Project checks and runtime assumptions require --advanced"))
        (when (and advanced (preview-only-p profiles))
          (error "--advanced requires correctness or another non-preview profile"))
        (setf paths (nreverse paths))
        (handler-bind ((error #'trace-internal-error))
          (let ((analysis (analyze-files paths :dialect dialect
                                         :migration (profile-migration profile policy)
                                         :advanced (when advanced (list* :assurance (not (null (member "assurance" profiles :test #'equal)))
                                                                         :security (not (null (member "security" profiles :test #'equal)))
                                                                         :infer-dependencies infer policy))
                                         :globals globals :require-declarations require-declarations
                                         :check-calls (not (string= profile "syntax-preview"))
                                         :load-files (reverse load-files) :external-format encoding)))
            (check-destinations (append load-files (getf policy :policy-files) (analysis-units analysis)
                                        (analysis-runtime-inputs analysis)
                                        (getf (analysis-project analysis) :descriptors))
                                output junit format)
            (apply-policy analysis policy)
            (apply-exceptions analysis policy (reverse exceptions)
                              (if (descriptor-p (first paths))
                                  (uiop:pathname-directory-pathname (truename (first paths)))
                                  (truename (uiop:getcwd))))
            (emit-report analysis profile format output)
            (when junit (emit-report analysis profile "junit" junit))
            (if (not (preview-only-p profiles))
                (if (= 2 (exit-status analysis))
                    (format *error-output* "alva: error: required correctness coverage incomplete: ~{~A~^, ~}~%"
                            (mapcar #'printable (coverage-reasons analysis)))
                    (format *error-output* "alva: phase ~D ~A, ~D selected rules~%" (if advanced 3 2) profile
                            (length (selected-rules analysis profile))))
                (format *error-output* "alva: note: ~A only; full correctness not evaluated~%" profile))
            (exit-status analysis :profile profile))))
    (error (condition)
      (format *error-output* "alva: error: ~A~%" (printable (princ-to-string condition)))
      2)))
