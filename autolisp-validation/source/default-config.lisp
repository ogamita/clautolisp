(in-package #:clautolisp.alv)

(defun default-config-text ()
  ;; Share the numeric limits, fact domains and available IDs with the
  ;; validator. A template must not assert anything about a user's drawing.
  (let ((*print-case* :downcase) (*print-pretty* nil)
        (*print-length* nil) (*print-level* nil) (*print-base* 10) (*print-radix* nil))
    (with-output-to-string (out)
      (format out ";; ALV ~A, registry ~A. Load with --config FILE.~%" *version* (registry-revision))
      (write-string
       "(alv-policy
  :schema 1
  ;; :extends \"base.sexp\"
  :targets (\"strict\")
  ;; Select several names together, or use (\"all\") for every profile.
  :profiles (\"correctness\")
  :globals ()
  ;; :preserved-functions (\"LOAD\")  ;; --advanced
  ;; Include :commands to analyze known zero-argument C: commands.
  ;; :entry-points (\"C:RUN\")  ;; --advanced
  ;; A shared-namespace .prj or .prv may replace the .lsp path.
  ;; For an opaque LOAD, replace the source string with (:writes (\"root\")).
  ;; :load-sites ((\"main.lsp\" 9 5 \"../lib/plugin.lsp\"))  ;; --advanced
  ;; :external-functions ((\"path-of\" 1 :writes (\"root\")))  ;; --advanced
  :require-declarations nil
  :option-locale \"fr_FR\"

  ;; Positive integers. Use --advanced for metrics and analysis budgets.
" out)
      (loop for (key value) on *analysis-limits* by #'cddr
            for id = (getf '(:max-forms "ALV-MET-001" :max-cyclomatic "ALV-MET-002"
                             :max-depth "ALV-MET-003" :max-traversals "ALV-MET-111"
                             :min-clone-forms "ALV-MET-004") key)
            do (format out "  ~S ~D~@[  ;; ~A~]~%" key value id))
      (write-string
       "
  ;; Project-specific examples. Uncomment only facts you have verified.
  ;; :forbidden-edges ((\"ui.lsp\" \"storage.lsp\"))
  ;; :checks ((\"PROJECT-EXAMPLE\" :warning (:call \"ALERT\") \"Review interactive call\"))
  ;; :inline-rules (\"ALV-CMD-001\")
  ;; :baseline (\"fingerprint\")
  ;; :waivers ((\"W1\" \"fingerprint\" \"reason\"))
  ;; :redefinition-policy \"forbid\"  ;; architecture, ALV-BIND-008
  ;; :text-style-height :fixed  ;; or :variable
  ;; :command-identity-contract (:name \"office\" :locale \"fr_FR\" :commands ((\"LINE\" :native :unknown)))
  ;; :migration (:host \"cador\" :version \"2.6.218\" :platform \"macos\"
  ;;             :assume () :live-points () :preferred-apis (\"autolisp\"))

  :command-facts (
" out)
      (dolist (entry *fact-examples*)
        (format out "    ;; ~S ~S~%" (first entry) (second entry)))
      (loop for (key values) on *command-fact-domains* by #'cddr
            do (format out "    ;; ~S ~S  ;; choices ~{~S~^, ~}~%" key (first values) values))
      (write-string "  )

  ;; Override levels with :off, :info, :warning or :error.
  ;; Commented examples preserve each rule's normal severity and profile.
  :rules (
" out)
      (dolist (id (sort (copy-list (configurable-rules)) #'string<))
        (format out "    ;; (~S :level :warning)~%" id))
      (format out "  ))~%"))))

(defun write-default-config (path)
  (let ((text (default-config-text)))
    (parse-policy text)
    (if (or (null path) (equal path "-"))
        (write-string text *standard-output*)
        (with-open-file (out path :direction :output :external-format :utf-8
                                  :if-exists nil :if-does-not-exist :create)
          (unless out (error "File already exists: ~A" path))
          (write-string text out)))))
