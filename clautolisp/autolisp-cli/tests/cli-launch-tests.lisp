(in-package #:clautolisp.autolisp-cli.tests)

(in-suite autolisp-cli-suite)

;;;; CLI-launch unit tests (autolisp-cli-tests-missing.issue).
;;;;
;;;; The autolisp-cli system installs the launch-time *AUTOLISP-…*
;;;; transmit bindings and stamps a handful of host sysvars from them
;;;; (engine identity, TEMPPREFIX, launch codepage). Before this suite
;;;; existed those helpers were only exercised end-to-end by binary
;;;; runs. Here we drive them directly against a fresh cador.

;;; --- Engine identity stamping -----------------------------------
;;;
;;; The mock host's sysvar catalogue is generated from BricsCAD data,
;;; so PROGRAM / VENDORNAME / PLATFORM / ACADVER would masquerade as
;;; Bricsys unless APPLY-CLAUTOLISP-HOST-IDENTITY overwrites them.

(test identity-stamping-overwrites-program-vendor-platform
  (let ((context (setup-mock-evaluation-context)))
    (clautolisp.autolisp-cli::apply-clautolisp-host-identity
     context "1.7.13" "CLAUTOLISP")
    ;; frontend name is downcased for PROGRAM.
    (is (string= "clautolisp" (mock-getvar context "PROGRAM")))
    (is (string= "clautolisp" (mock-getvar context "PRODUCT")))
    (is (string= "clautolisp" (mock-getvar context "VENDORNAME")))
    (is (string= "clautolisp" (mock-getvar context "PLATFORM")))
    (is (string= "1.7.13" (mock-getvar context "ACADVER")))))

(test cad-dialects-report-the-vendor-identity
  "Under --dialect autocad-* / bricscad-* the identity sysvars take the
product's measured values (host-identity-sysvars-under-cad-dialects, pjb
decision 2026-12-09); strict / clautolisp / lax keep clautolisp's."
  (flet ((identity-after (dialect)
           (let ((context (setup-mock-evaluation-context)))
             (clautolisp.autolisp-cli::apply-clautolisp-host-identity
              context "2.4.42" "CLAUTOLISP")
             (clautolisp.autolisp-cli::apply-dialect-sysvar-defaults context dialect)
             (mapcar (lambda (name) (mock-getvar context name))
                     '("PLATFORM" "ACADVER" "PROGRAM" "PRODUCT"
                       "SYSCODEPAGE" "DWGCODEPAGE")))))
    (is (equal '("Mac OS X Version 26.5 (x86_64)" "27.0 BricsCAD" "BRICSCAD" "BricsCAD"
                 "MAC_ROMAN" "ANSI_1252")
               (identity-after :bricscad-mac)))
    (is (equal '("Microsoft Windows NT Version 10.0 (x64)" "25.0 BricsCAD" "BRICSCAD"
                 "BricsCAD" "ANSI_1252" "ANSI_1252")
               (identity-after :bricscad-v25)))
    (is (equal '("Microsoft Windows NT Version 10.0 (x64)" "24.1s (LMS Tech)" "acad"
                 "AutoCAD" "ANSI_1252" "ANSI_1252")
               (identity-after :autocad-2022)))
    (is (equal "acad" (third (identity-after :autocad-mac-2026))))
    (is (equal '("clautolisp" "2.4.42" "clautolisp" "clautolisp")
               (subseq (identity-after :clautolisp) 0 4)))
    (is (equal "clautolisp" (first (identity-after :strict))))))

(test dialect-controller-resync-keeps-the-dialect-platform
  "The sysvar dialect controller re-applies the overlays with the
product's template (:bricscad-v26, :autocad-2026); the identity must still
follow the dialect itself, or --dialect bricscad-mac / autocad-mac-2026
report Windows (found end to end on the 2.4.42 binary)."
  (flet ((platform-after-resync (dialect template)
           (let* ((context (setup-mock-evaluation-context))
                  (host (clautolisp.autolisp-runtime:current-evaluation-host context)))
             (unwind-protect
                  (progn
                    (clautolisp.autolisp-cli::apply-clautolisp-host-identity
                     context "2.4.42" "CLAUTOLISP")
                    (clautolisp.autolisp-cli::install-runtime-dialect-sysvar-tracking
                     context dialect)
                    (clautolisp.autolisp-cli::apply-dialect-sysvar-defaults context dialect)
                    ;; What every GETVAR does: re-sync to (template, dialect).
                    (clautolisp.autolisp-builtins-core:ensure-sysvar-table-matches-dialect
                     host template dialect)
                    (list (mock-getvar context "PLATFORM")
                          (mock-getvar context "SYSCODEPAGE")))
               (clautolisp.autolisp-builtins-core:forget-sysvar-dialect-controller)))))
    (is (equal '("Mac OS X Version 26.5 (x86_64)" "MAC_ROMAN")
               (platform-after-resync :bricscad-mac :bricscad-v26)))
    (is (equal '("Mac OS X Version 26.5 (x86_64)" "MAC_ROMAN")
               (platform-after-resync :autocad-mac-2026 :autocad-2026)))
    (is (equal '("Microsoft Windows NT Version 10.0 (x64)" "ANSI_1252")
               (platform-after-resync :bricscad-v25 :bricscad-v26)))))

(test identity-stamping-blank-version-leaves-acadver-untouched
  ;; An empty version string must not clobber ACADVER with "".
  (let* ((context (setup-mock-evaluation-context))
         (before (mock-getvar context "ACADVER")))
    (clautolisp.autolisp-cli::apply-clautolisp-host-identity
     context "" "CLAUTOLISP")
    (is (equal before (mock-getvar context "ACADVER")))
    ;; …the rest of the identity is still stamped.
    (is (string= "clautolisp" (mock-getvar context "PROGRAM")))))

;;; --- TEMPPREFIX resolution --------------------------------------
;;;
;;; Resolution order at launch: vl-registry -> TMPDIR/TEMP/TMP env ->
;;; platform default. A value already stored in the registry wins over
;;; the environment; the resolved value is normalised to a forward-slash
;;; directory ending in a slash. The registry store is pointed at a
;;; throwaway temp file so the test never touches the user's real store.

(defmacro with-hermetic-registry (() &body body)
  "Run BODY with the mock vl-registry backed by a fresh, empty temp
sexp file (UNIX backend), so registry reads/writes stay hermetic."
  (let ((path (gensym "REGPATH")))
    `(let* ((,path (uiop:merge-pathnames*
                    (format nil "clautolisp-cli-test-registry-~36R.sexp"
                            (random (expt 36 8)))
                    (uiop:temporary-directory)))
            (clautolisp.cador::*vl-registry-backend* :unix)
            (clautolisp.cador::*cador-registry-path* ,path)
            (clautolisp.cador::*cador-registry* nil)
            (clautolisp.cador::*cador-registry-loaded-from* nil))
       (unwind-protect (progn ,@body)
         (ignore-errors (delete-file ,path))))))

(test tempprefix-registry-value-wins-and-is-normalised
  (with-hermetic-registry ()
    (let* ((context (setup-mock-evaluation-context))
           (host (clautolisp.autolisp-runtime:current-evaluation-host context)))
      ;; Pre-seed the registry with a stored preference (no trailing slash).
      (clautolisp.autolisp-host:host-registry-write
       host
       clautolisp.autolisp-cli::+tempprefix-registry-key+
       clautolisp.autolisp-cli::+tempprefix-registry-value+
       "/my/scratch")
      (clautolisp.autolisp-cli::apply-tempprefix-default context)
      ;; Normalised: trailing slash appended.
      (is (string= "/my/scratch/" (mock-getvar context "TEMPPREFIX"))))))

(test tempprefix-resolves-non-empty-when-registry-empty
  (with-hermetic-registry ()
    (let ((context (setup-mock-evaluation-context)))
      ;; No stored value -> falls through to TMPDIR/TEMP/TMP or the
      ;; platform default; either way TEMPPREFIX must end up non-empty
      ;; and slash-terminated (never the catalogue's "" placeholder).
      (clautolisp.autolisp-cli::apply-tempprefix-default context)
      (let ((value (mock-getvar context "TEMPPREFIX")))
        (is (stringp value))
        (is (plusp (length value)))
        (is (char= #\/ (char value (1- (length value)))))))))

(test tempprefix-normalise-appends-slash-and-forward-slashes
  ;; %NORMALIZE-TEMP-PREFIX: backslashes -> forward slashes, and a
  ;; trailing slash is guaranteed.
  (is (string= "/foo/"
               (clautolisp.autolisp-cli::%normalize-temp-prefix "/foo")))
  (is (string= "/foo/"
               (clautolisp.autolisp-cli::%normalize-temp-prefix "/foo/")))
  (is (string= "C:/Temp/"
               (clautolisp.autolisp-cli::%normalize-temp-prefix "C:\\Temp\\"))))

;;; --- Option value parsers ---------------------------------------

(test parse-host-accepts-cador-cadtui-cadgui-nihil-and-aliases
  (is (eql :cador (parse-host "cador" "--host")))
  (is (eql :cadtui (parse-host "cadtui" "--host")))
  (is (eql :cadgui (parse-host "cadgui" "--host")))  ; the fourth host (release-3.0)
  (is (eql :nihil (parse-host "nihil" "--host")))
  ;; deprecated aliases: mock->cador, null/none->nihil
  (is (eql :cador (parse-host "mock" "--host")))
  (is (eql :nihil (parse-host "null" "--host")))
  (is (eql :nihil (parse-host "none" "--host"))))

;;; cli-options-host-default-is-deprecated-mock: with no --host the slot was
;;; the deprecated alias :MOCK, so *AUTOLISP-HOST* read MOCK -- a name no
;;; --host spelling produces (--host mock gives CADOR) -- and the aliases
;;; null / none gave NULL where nihil gives NIHIL.
(test default-host-is-cador
  (is (eql :cador (clautolisp.autolisp-cli:cli-options-host (clautolisp.autolisp-cli:make-cli-options))))
  (is (eq (clautolisp.autolisp-runtime:intern-autolisp-symbol "CADOR")
          (clautolisp.autolisp-cli::host-name-symbol-keyword
           (clautolisp.autolisp-cli:cli-options-host (clautolisp.autolisp-cli:make-cli-options))))))

(test host-aliases-name-the-host-they-stand-for
  (dolist (spelling '("null" "none" "nihil"))
    (is (eq (clautolisp.autolisp-runtime:intern-autolisp-symbol "NIHIL")
            (clautolisp.autolisp-cli::host-name-symbol-keyword
             (parse-host spelling "--host")))
        "--host ~A" spelling)))

(test parse-host-rejects-unknown
  (signals cli-usage-error (parse-host "bogus" "--host")))

(test print-hosts-lists-the-backends
  (let ((text (with-output-to-string (s)
                (clautolisp.autolisp-cli:print-hosts :stream s))))
    (is (search "cador" text))
    (is (search "cadtui" text))
    (is (search "cadgui" text))
    (is (search "nihil" text))
    ;; the deprecated aliases are noted, not silently dropped.
    (is (search "mock" text))))

(test parse-dialect-accepts-known-and-keywordises
  (is (eql :strict (parse-dialect "strict" "--dialect")))
  (is (eql :clautolisp (parse-dialect "clautolisp" "--dialect")))
  ;; legacy enumerated vendor keywords still parse
  (is (eql :autocad-2026 (parse-dialect "autocad-2026" "--dialect")))
  (is (eql :bricscad-v26 (parse-dialect "bricscad-v26" "--dialect")))
  (is (eql :autocad (parse-dialect "autocad" "--dialect"))))

(test parse-dialect-accepts-platform-version-spellings
  ;; dialect-platform-version-axis: platform + version facets keywordise
  ;; verbatim (resolved to a descriptor downstream by find-autolisp-dialect).
  (is (eql :autocad-mac      (parse-dialect "autocad-mac" "--dialect")))
  (is (eql :autocad-2022     (parse-dialect "autocad-2022" "--dialect")))
  (is (eql :autocad-mac-2027 (parse-dialect "autocad-mac-2027" "--dialect")))
  (is (eql :bricscad-mac     (parse-dialect "bricscad-mac" "--dialect")))
  (is (eql :bricscad-linux   (parse-dialect "bricscad-linux" "--dialect")))
  (is (eql :autocad-2027     (parse-dialect "autocad-2027" "--dialect"))))

(test parse-dialect-rejects-unknown
  (signals cli-usage-error (parse-dialect "klingon" "--dialect"))
  ;; a product with an unparseable suffix is still rejected
  (signals cli-usage-error (parse-dialect "autocad-nonsense" "--dialect")))

(test parse-portability-warning-mode-accepts-warn-error-disable-only
  ;; section-7 slice 2b + 3b: --portability-warning-mode warn|error|disable.
  (is (eq :warn  (clautolisp.autolisp-cli:parse-portability-warning-mode
                  "warn" "--portability-warning-mode")))
  (is (eq :error (clautolisp.autolisp-cli:parse-portability-warning-mode
                  "error" "--portability-warning-mode")))
  (is (eq :disable (clautolisp.autolisp-cli:parse-portability-warning-mode
                    "disable" "--portability-warning-mode")))
  ;; case-insensitive, like the other event-policy parsers
  (is (eq :error (clautolisp.autolisp-cli:parse-portability-warning-mode
                  "ERROR" "--portability-warning-mode")))
  (signals cli-usage-error
    (clautolisp.autolisp-cli:parse-portability-warning-mode
     "loud" "--portability-warning-mode"))
  ;; default: the slot is unset so the dialect's own default stands.
  (is (null (clautolisp.autolisp-cli:cli-options-portability-warning-mode
             (clautolisp.autolisp-cli:make-cli-options)))))

(test portability-warning-mode-transmits-as-the-autolisp-global
  "The parsed mode reaches the engine as the lowercase *AUTOLISP-PORTABILITY-WARNING-MODE*
string the runtime's %parse-portability-warning-mode reads; unset => nil (no override,
dialect default stands)."
  (flet ((mode-binding (opts)
           (second (assoc "*AUTOLISP-PORTABILITY-WARNING-MODE*"
                          (clautolisp.autolisp-cli:cli-options->transmit-bindings opts)
                          :test #'string=))))
    (let ((opts (clautolisp.autolisp-cli:make-cli-options)))
      (setf (clautolisp.autolisp-cli:cli-options-portability-warning-mode opts) :error)
      (is (string= "error" (clautolisp.autolisp-runtime:autolisp-string-value
                            (mode-binding opts)))))
    (let ((opts (clautolisp.autolisp-cli:make-cli-options)))
      (setf (clautolisp.autolisp-cli:cli-options-portability-warning-mode opts) :warn)
      (is (string= "warn" (clautolisp.autolisp-runtime:autolisp-string-value
                           (mode-binding opts)))))
    ;; unset => nil binding (the override reader then defers to the dialect)
    (is (null (mode-binding (clautolisp.autolisp-cli:make-cli-options))))))

(test parse-timeout-positive-integer-only
  (is (= 30 (parse-timeout "30" "--timeout")))
  (signals cli-usage-error (parse-timeout "0" "--timeout"))
  (signals cli-usage-error (parse-timeout "-5" "--timeout"))
  (signals cli-usage-error (parse-timeout "abc" "--timeout")))

;;; --- encoding-name resolution -----------------------------------

(test resolve-encoding-name-accepts-every-mac-roman-spelling
  ;; -e / -E must accept the same spellings the language accepts on
  ;; (open … "macroman") and (load … "macroman"), and must hand the
  ;; implementation the keyword it registers — SBCL knows :MAC-ROMAN
  ;; but not :MACROMAN, CCL knows both. Before macroman-encoding-name
  ;; `-e macroman' was a usage error on SBCL and fine on CCL.
  (dolist (spelling '("mac-roman" "MACROMAN" "mac_roman" "MAC_ROMAN"
                      "macintosh" "cp10000"))
    (multiple-value-bind (canonical keyword)
        (clautolisp.autolisp-cli:resolve-encoding-name spelling "-e")
      (is (string= "MAC-ROMAN" canonical)
          "RESOLVE-ENCODING-NAME(~S) canonical name" spelling)
      (is (eq :mac-roman keyword)
          "RESOLVE-ENCODING-NAME(~S) keyword" spelling)))
  ;; The line-terminator suffix still composes with it.
  (multiple-value-bind (canonical keyword)
      (clautolisp.autolisp-cli:resolve-encoding-name "macroman-mac" "-e")
    (is (string= "MAC-ROMAN-mac" canonical))
    (is (equal '(:mac-roman :newline :cr) keyword)))
  ;; …and a genuine typo is still a usage error.
  (signals cli-usage-error
    (clautolisp.autolisp-cli:resolve-encoding-name "mac-romain" "-e")))

(test parse-dcl-mode-accepts-ncurses
  "--dcl ncurses (and the `curses' spelling) select the full-screen renderer,
alongside tui/gui/auto; a typo is a usage error (dcl-ncurses-renderer.issue)."
  (is (eq :ncurses (clautolisp.autolisp-cli:parse-dcl-mode "ncurses" "--dcl")))
  (is (eq :ncurses (clautolisp.autolisp-cli:parse-dcl-mode "curses" "--dcl")))
  (is (eq :tui (clautolisp.autolisp-cli:parse-dcl-mode "tui" "--dcl")))
  (is (eq :gui (clautolisp.autolisp-cli:parse-dcl-mode "gui" "--dcl")))
  (is (eq :auto (clautolisp.autolisp-cli:parse-dcl-mode "auto" "--dcl")))
  (signals cli-usage-error
    (clautolisp.autolisp-cli:parse-dcl-mode "nope" "--dcl")))

;;; --- front-end bindings (alfe-clautolisp-backend-semantic-parity) ---
;;;
;;; alfe --backend subprocess hands the child engine the *AUTOLISP-...*
;;; bindings it resolved, through --front-end-bindings FILE, so user code sees
;;; the same values as under the in-process engine. The file must carry every
;;; value kind a binding can hold back unchanged: strings (non-ASCII, quotes,
;;; backslashes, newlines -- *AUTOLISP-HELP* has them all), symbols, integers,
;;; NIL and nested lists (*AUTOLISP-ACTIONS*).

(test front-end-bindings-file-round-trips-every-value-kind
  (let* ((text (format nil "caf~C \"quoted\" back\\slash~%second line"
                       (code-char 233)))
         (bindings
           (list (list "*AUTOLISP-VERSION*" (clautolisp.autolisp-runtime:make-autolisp-string "9.9.9"))
                 (list "*AUTOLISP-FRONTEND*" (clautolisp.autolisp-runtime:intern-autolisp-symbol "ALFE"))
                 (list "*AUTOLISP-TIMEOUT*" 42)
                 (list "*AUTOLISP-MAIN*" nil)
                 (list "*AUTOLISP-HELP*" (clautolisp.autolisp-runtime:make-autolisp-string text))
                 (list "*AUTOLISP-ACTIONS*"
                       (list (list (clautolisp.autolisp-runtime:intern-autolisp-symbol "EVAL")
                                   (clautolisp.autolisp-runtime:make-autolisp-string "(+ 1 2)"))))
                 (list "*AUTOLISP-PAIR*"
                       (cons 1 (clautolisp.autolisp-runtime:intern-autolisp-symbol "T")))))
         (path (uiop:tmpize-pathname
                (merge-pathnames "front-end-bindings-test.sexp"
                                 (uiop:temporary-directory)))))
    (unwind-protect
         (progn
           (clautolisp.autolisp-cli:write-transmit-bindings-file path bindings)
           (let ((back (clautolisp.autolisp-cli:read-transmit-bindings-file path)))
             (is (equal (mapcar #'first bindings) (mapcar #'first back)))
             (flet ((value (name) (second (assoc name back :test #'string=))))
               (is (string= "9.9.9" (clautolisp.autolisp-runtime:autolisp-string-value
                                     (value "*AUTOLISP-VERSION*"))))
               (is (eq (clautolisp.autolisp-runtime:intern-autolisp-symbol "ALFE")
                       (value "*AUTOLISP-FRONTEND*")))
               (is (eql 42 (value "*AUTOLISP-TIMEOUT*")))
               (is (null (value "*AUTOLISP-MAIN*")))
               (is (string= text (clautolisp.autolisp-runtime:autolisp-string-value
                                  (value "*AUTOLISP-HELP*"))))
               (let ((action (first (value "*AUTOLISP-ACTIONS*"))))
                 (is (eq (clautolisp.autolisp-runtime:intern-autolisp-symbol "EVAL")
                         (first action)))
                 (is (string= "(+ 1 2)" (clautolisp.autolisp-runtime:autolisp-string-value
                                         (second action)))))
               (is (eql 1 (car (value "*AUTOLISP-PAIR*"))))
               (is (eq (clautolisp.autolisp-runtime:intern-autolisp-symbol "T")
                       (cdr (value "*AUTOLISP-PAIR*")))))))
      (ignore-errors (delete-file path)))))

(test front-end-bindings-file-unreadable-is-a-noinput-cli-error
  ;; The file is the option's input: missing is EX_NOINPUT, malformed
  ;; EX_DATAERR (sysexits-exit-statuses.issue).
  (is (eql clautolisp.sysexits:+ex-noinput+
           (handler-case
               (progn (clautolisp.autolisp-cli:read-transmit-bindings-file
                       "/nonexistent/front-end-bindings.sexp")
                      :no-error)
             (clautolisp.autolisp-cli:cli-error (c)
               (clautolisp.autolisp-cli:cli-error-status c)))))
  (let ((path (uiop:tmpize-pathname
               (merge-pathnames "front-end-bindings-bad.sexp"
                                (uiop:temporary-directory)))))
    (unwind-protect
         (progn
           (with-open-file (out path :direction :output :if-exists :supersede)
             (write-line "(:not-the-bindings 1 ())" out))
           (is (eql clautolisp.sysexits:+ex-dataerr+
                    (handler-case
                        (progn (clautolisp.autolisp-cli:read-transmit-bindings-file path)
                               :no-error)
                      (clautolisp.autolisp-cli:cli-error (c)
                        (clautolisp.autolisp-cli:cli-error-status c))))))
      (ignore-errors (delete-file path)))))

;;; --- action boundaries (alfe-clautolisp-backend-semantic-parity) -------
;;;
;;; --front-end-action-boundaries DIR: the child engine publishes a marker
;;; before and after each action and waits for the front end's reply, so
;;; alfe's per-action plug-in hooks run between two actions of ONE run.

(defun %fresh-boundary-directory ()
  (let ((directory (merge-pathnames
                    (format nil "action-boundaries-test-~36R/"
                            (random (expt 36 10) (make-random-state t)))
                    (uiop:temporary-directory))))
    (ensure-directories-exist directory)
    directory))

(test action-boundary-marker-round-trips
  (let ((directory (%fresh-boundary-directory)))
    (unwind-protect
         (let ((marker (clautolisp.autolisp-cli:write-action-boundary
                        directory 3 :post :kind :expression
                        ;; a base-string, which *PRINT-READABLY* would write
                        ;; in SBCL's own #A syntax
                        :value (coerce "\"caf\"" 'base-string)
                        :status 5)))
           (is (equal (namestring marker)
                      (namestring (clautolisp.autolisp-cli:action-boundary-pathname
                                   directory 3 :post))))
           (is (string= "0003-post" (pathname-name marker)))
           (is (equal '(:index 3 :phase :post :kind :expression :value "\"caf\"" :status 5)
                      (clautolisp.autolisp-cli:read-action-boundary marker)))
           (is (not (search "#A" (uiop:read-file-string marker)))))
      (uiop:delete-directory-tree directory :validate t :if-does-not-exist :ignore))))

(test action-boundary-report-waits-for-the-reply
  (let ((directory (%fresh-boundary-directory)))
    (unwind-protect
         (progn
           ;; The reply is already there: the child goes on at once.
           (clautolisp.autolisp-cli:acknowledge-action-boundary directory 1 :pre)
           (is (eq t (clautolisp.autolisp-cli:report-action-boundary
                      directory 1 :pre :kind :file)))
           (is (probe-file (clautolisp.autolisp-cli:action-boundary-pathname
                            directory 1 :pre))))
      (uiop:delete-directory-tree directory :validate t :if-does-not-exist :ignore))
    ;; The front end is gone (its directory with it): the child stops waiting.
    (is (null (clautolisp.autolisp-cli:wait-for-action-boundary-reply
               (merge-pathnames "gone/" directory) 1 :pre)))))

(test action-boundaries-off-run-the-action-plain
  (is (eql 42 (clautolisp.autolisp-cli:call-at-action-boundaries
               nil 1 :expression nil (lambda () 42)))))

;;; --- the encoding replacement options (encoding-replacement-character-option) ---

(defun %parse-common (&rest argv)
  (clautolisp.autolisp-cli::parse-arguments-with-spec
   clautolisp.autolisp-cli::*common-option-specs* argv))

(test encoding-replacement-options-parse
  (let ((opts (%parse-common "-Ereplacement-out" "?")))
    (is (equal "?" (clautolisp.autolisp-cli:cli-encoding-replacement opts)))
    (is (equal "?" (clautolisp.autolisp-cli:cli-encoding-replacement opts "file/write"))))
  (let ((opts (%parse-common "--encoding-replacement-out" "ESCAPE")))
    (is (equal "escape" (clautolisp.autolisp-cli:cli-encoding-replacement opts))))
  ;; the specific option wins over the bare one, whatever the order
  (let ((opts (%parse-common "-Efile-write-replacement" "error" "-Ereplacement-out" "#")))
    (is (equal "error" (clautolisp.autolisp-cli:cli-encoding-replacement opts "file/write")))
    (is (equal "#" (clautolisp.autolisp-cli:cli-encoding-replacement opts "terminal/out"))))
  (let ((opts (%parse-common "--terminal-output-encoding-replacement" "low-byte")))
    (is (equal "low-byte" (clautolisp.autolisp-cli:cli-encoding-replacement opts "terminal/out")))
    (is (null (clautolisp.autolisp-cli:cli-encoding-replacement opts "file/write")))
    (is (equal '("-Eterminal-out-replacement" "low-byte")
               (clautolisp.autolisp-cli:encoding-replacement-option-arguments opts))))
  (signals clautolisp.autolisp-cli:cli-usage-error (%parse-common "-Ereplacement-out" "question"))
  (signals clautolisp.autolisp-cli:cli-usage-error (%parse-common "-Ereplacement-out" "")))

(test encoding-replacement-in-option-parse
  ;; -Ereplacement-in is the input policy: one character, error or low-byte;
  ;; it neither inherits -Ereplacement-out nor gives it its value.
  (let ((opts (%parse-common "-Ereplacement-in" "?")))
    (is (equal "?" (clautolisp.autolisp-cli:cli-encoding-replacement opts "in")))
    (is (null (clautolisp.autolisp-cli:cli-encoding-replacement opts)))
    (is (equal '("-Ereplacement-in" "?")
               (clautolisp.autolisp-cli:encoding-replacement-option-arguments opts))))
  (let ((opts (%parse-common "--encoding-replacement-in" "LOW-BYTE" "-Ereplacement-out" "#")))
    (is (equal "low-byte" (clautolisp.autolisp-cli:cli-encoding-replacement opts "in")))
    (is (equal "#" (clautolisp.autolisp-cli:cli-encoding-replacement opts "file/write")))
    (is (equal '("-Ereplacement-out" "#" "-Ereplacement-in" "low-byte")
               (clautolisp.autolisp-cli:encoding-replacement-option-arguments opts))))
  (let ((opts (%parse-common "-Ereplacement-out" "#")))
    (is (null (clautolisp.autolisp-cli:cli-encoding-replacement opts "in")))
    (is (null (clautolisp.autolisp-cli:cli-encoding-replacement-explicit opts "in"))))
  ;; best-fit and escape are output policies only.
  (signals clautolisp.autolisp-cli:cli-usage-error (%parse-common "-Ereplacement-in" "escape"))
  (signals clautolisp.autolisp-cli:cli-usage-error (%parse-common "-Ereplacement-in" "best-fit"))
  (signals clautolisp.autolisp-cli:cli-usage-error (%parse-common "-Ereplacement-in" "")))

(test encoding-replacement-old-spelling-is-gone
  ;; Renamed -Ereplacement-out / --encoding-replacement-out (2.4.38): the old
  ;; spellings are usage errors, not silent synonyms.
  (signals clautolisp.autolisp-cli:cli-usage-error (%parse-common "-Ereplacement" "?"))
  (signals clautolisp.autolisp-cli:cli-usage-error (%parse-common "--encoding-replacement" "?")))

(test encoding-replacement-options-transmitted
  ;; -Ereplacement-out seeds *AUTOLISP-ENCODING-REPLACEMENT-OUT*; the others stay nil.
  (let* ((opts (%parse-common "-Ereplacement-out" "?" "-Efile-write-replacement" "best-fit"))
         (bindings (clautolisp.autolisp-cli::cli-options->transmit-bindings opts)))
    (flet ((value (name)
             (let ((v (second (assoc name bindings :test #'string=))))
               (and v (clautolisp.autolisp-runtime:autolisp-string-value v)))))
      (is (equal "?" (value "*AUTOLISP-ENCODING-REPLACEMENT-OUT*")))
      (is (equal "best-fit" (value "*AUTOLISP-FILE-WRITE-ENCODING-REPLACEMENT*")))
      (is (null (value "*AUTOLISP-TERMINAL-ENCODING-REPLACEMENT*")))
      (is (null (value "*AUTOLISP-ENCODING-REPLACEMENT-IN*")))))
  (let* ((opts (%parse-common "-Ereplacement-in" "low-byte"))
         (bindings (clautolisp.autolisp-cli::cli-options->transmit-bindings opts)))
    (is (equal "low-byte"
               (clautolisp.autolisp-runtime:autolisp-string-value
                (second (assoc "*AUTOLISP-ENCODING-REPLACEMENT-IN*" bindings
                               :test #'string=)))))))
