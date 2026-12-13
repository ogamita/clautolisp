(in-package #:autolisp-front-end.tests)

(in-suite autolisp-front-end-suite)

;;;; FiveAM tests for alfe.cli. We test PARSE-ARGUMENTS directly
;;;; (it's deliberately pure) and RUN end-to-end against the echo
;;;; backend for the --dry-run, --help, --version, and exit-code
;;;; paths.

(defclass capture-backend (alfe.backend:backend) ())

(defparameter *capture-start-engine-args* nil)
(defvar *capture-shutdown-error* nil)
(defvar *capture-cleanup-kept* nil)

(defstruct (capture-session
            (:include alfe.backend:session)
            (:constructor make-capture-session)
            (:copier nil)))

(defun make-capture-backend ()
  (make-instance 'capture-backend
                 :name :capture
                 :display-name "Capture"))

(defmethod alfe.backend:detect ((backend capture-backend) &key)
  backend)

(defmethod alfe.backend:prepare-workdir ((backend capture-backend) workdir-root &key)
  (declare (ignore backend))
  (or workdir-root
      (uiop:ensure-directory-pathname
       (merge-pathnames
        (format nil "alfe-test-capture-~D/" (random 999999))
        (uiop:temporary-directory)))))

(defmethod alfe.backend:start-engine ((backend capture-backend) workdir
                                      &key dialect host mock-input bootstrap-phase
                                           interactive-p load-encoding io-encoding
                                           cli-options version-text mode dwg
                                      &allow-other-keys)
  (declare (ignore backend workdir dialect host mock-input bootstrap-phase
                   interactive-p load-encoding io-encoding
                   cli-options version-text))
  (setf *capture-start-engine-args*
        (list :mode mode :dwg dwg))
  (make-capture-session :backend :capture
                        :workdir workdir
                        :dialect :strict
                        :state :ready))

(defmethod alfe.backend:eval-plan ((session capture-session) plan)
  (declare (ignore session plan))
  (alfe.backend:make-eval-result :status :success
                                 :value nil
                                 :output ""
                                 :error-output ""))

(defmethod alfe.backend:shutdown ((session capture-session) &key reason)
  (declare (ignore reason))
  (when *capture-shutdown-error*
    (error 'alfe.error:backend-protocol-error :backend :capture
           :phase :shutdown :code :cleanup-fixture
           :message "cleanup failed"))
  (alfe.backend:session-state-set session :stopped)
  session)

(defmethod alfe.backend:cleanup-workdir ((backend capture-backend) workdir &key keep-p)
  (declare (ignore backend))
  (setf *capture-cleanup-kept* keep-p)
  (when (and (not keep-p) workdir (probe-file workdir))
    (uiop:delete-directory-tree workdir :validate t
                                        :if-does-not-exist :ignore))
  nil)

;;; --- PARSE-ARGUMENTS: positive cases --------------------------------

(test cli-parses-version-and-help
  "Bare --version / --help flags set the corresponding option slot."
  (is (cli-options-version-p (parse-arguments '("--version"))))
  (is (cli-options-version-p (parse-arguments '("-V"))))
  (is (cli-options-help-p (parse-arguments '("--help"))))
  (is (cli-options-help-p (parse-arguments '("-h")))))

(test cli-parses-backend-selectors
  "Each --bricscad / --autocad / --clautolisp flag pins the backend."
  (is (eq :clautolisp (cli-options-backend (parse-arguments '("--clautolisp")))))
  (is (eq :bricscad   (cli-options-backend (parse-arguments '("--bricscad")))))
  (is (eq :autocad    (cli-options-backend (parse-arguments '("--autocad"))))))

(test cli-conflicting-backends-error
  "Two different backend selectors on the same line trip a usage error."
  (signals cli-usage-error
    (parse-arguments '("--bricscad" "--autocad"))))

(test cli-parses-cad-exit
  "--cad-exit is quit by default, quit or kill when given; anything else is a
usage error."
  (is (eq :quit (alfe.cli:cli-options-cad-exit (parse-arguments '("--bricscad")))))
  (is (eq :quit (alfe.cli:cli-options-cad-exit (parse-arguments '("--cad-exit" "quit")))))
  (is (eq :kill (alfe.cli:cli-options-cad-exit (parse-arguments '("--cad-exit" "KILL")))))
  (signals cli-usage-error
    (parse-arguments '("--cad-exit" "terminate"))))

(test cli-parses-mode-and-variant
  "--mode and --backend accept both space-separated and =-separated values."
  (is (eq :automation (cli-options-mode (parse-arguments '("--mode" "automation")))))
  (is (eq :automation (cli-options-mode (parse-arguments '("--mode=automation")))))
  ;; The slot accessor is named CLI-OPTIONS-BACKEND-VARIANT to mirror
  ;; the rest of the struct; we have to reach for it via the internal
  ;; symbol since it's not exported.
  (is (eq :attach (alfe.cli::cli-options-backend-variant
                   (parse-arguments '("--backend" "attach"))))))

(test cli-parses-probe-gui
  "--probe-gui sets the diagnostic flag; default is off."
  (is (null (cli-options-probe-gui-p (parse-arguments '()))))
  (is (eq t (cli-options-probe-gui-p (parse-arguments '("--probe-gui"))))))

(test gui-availability-verdict-from-override
  "WINDOWS-GUI-STATE maps the override keyword to an availability tri-state,
so the launch-warning path can be exercised without a real Windows session."
  (let ((alfe.backend.cad-common:*host-os-override* :windows))
    (flet ((avail (kw)
             (let ((alfe.backend.cad-common:*gui-availability-override* kw))
               (nth-value 0 (alfe.backend.cad-common:windows-gui-state)))))
      (is (eq t   (avail :available)))
      (is (eq nil (avail :locked)))
      (is (eq nil (avail :disconnected)))
      (is (eq :unknown (avail :unknown))))))

(test gui-availability-not-applicable-off-windows
  "Off Windows, GUI-AVAILABILITY is a no-op that reports :not-applicable and
available T -- automation's GUI requirement is a Windows/COM concept."
  (let ((alfe.backend.cad-common:*host-os-override* :linux))
    (multiple-value-bind (available keyword)
        (alfe.backend.cad-common:gui-availability)
      (is (eq t available))
      (is (eq :not-applicable keyword)))))
;;; alfe-cad-launch-new-by-default: a CAD run LAUNCHES a new instance unless
;;; asked to attach; an attach implies --mode automation.

(defun %policy (&rest argv)
  (alfe.cli::apply-cad-instance-policy (parse-arguments argv)))

(test cli-cad-instance-policy-defaults-to-launch
  "Without --backend, a CAD run neither attaches nor changes --mode, and the
bridges' COM mode is \"launch\" -- whatever --mode says."
  (let ((opts (%policy "--autocad")))
    (is (null (alfe.cli::cli-options-backend-variant opts)))
    (is (eq :auto (cli-options-mode opts))))
  (let ((old (uiop:getenv "AUTOCAD_COM_MODE")))
    (unwind-protect
         (progn
           (setf (uiop:getenv "AUTOCAD_COM_MODE") "")
           (is (string= "launch" (alfe.backend.cad-common:cad-com-mode
                                  (%policy "--autocad") "AUTOCAD_COM_MODE")))
           (is (string= "launch" (alfe.backend.cad-common:cad-com-mode
                                  nil "AUTOCAD_COM_MODE")))
           ;; The environment may still pick a mode when the command line
           ;; does not, and the command line wins over it.
           (setf (uiop:getenv "AUTOCAD_COM_MODE") "auto")
           (is (string= "auto" (alfe.backend.cad-common:cad-com-mode
                                (%policy "--autocad") "AUTOCAD_COM_MODE")))
           (is (string= "launch" (alfe.backend.cad-common:cad-com-mode
                                  (%policy "--autocad" "--backend" "launch")
                                  "AUTOCAD_COM_MODE")))
           (setf (uiop:getenv "AUTOCAD_COM_MODE") "bogus")
           (is (string= "launch" (alfe.backend.cad-common:cad-com-mode
                                  (%policy "--autocad") "AUTOCAD_COM_MODE"))))
      (setf (uiop:getenv "AUTOCAD_COM_MODE") (or old "")))))

(test cli-cad-instance-policy-attach-implies-automation
  "--backend attach and --attach-pid select the attach COM mode and turn
--mode auto into automation, in either option order."
  (let ((opts (%policy "--bricscad" "--backend" "attach")))
    (is (eq :automation (cli-options-mode opts)))
    (is (string= "attach" (alfe.backend.cad-common:cad-com-mode
                           opts "BRICSCAD_COM_MODE"))))
  (dolist (argv '(("--autocad" "--attach-pid" "4242")
                  ("--attach-pid=4242" "--autocad")))
    (let ((opts (apply #'%policy argv)))
      (is (= 4242 (alfe.cli:cli-options-attach-pid opts)))
      (is (eq :attach (alfe.cli::cli-options-backend-variant opts)))
      (is (eq :automation (cli-options-mode opts))))))

(test cli-cad-instance-policy-usage-errors
  "Contradictions are usage errors, not silent launches."
  ;; batch always starts its own CAD process
  (signals cli-usage-error (%policy "--autocad" "--mode" "batch" "--backend" "attach"))
  (signals cli-usage-error (%policy "--bricscad" "--mode" "batch" "--attach-pid" "12"))
  ;; --attach-pid against --backend launch, or without a CAD backend
  (signals cli-usage-error (%policy "--autocad" "--backend" "launch" "--attach-pid" "12"))
  (signals cli-usage-error (%policy "--attach-pid" "12"))
  ;; not a process id
  (signals cli-usage-error (parse-arguments '("--autocad" "--attach-pid" "acad")))
  (signals cli-usage-error (parse-arguments '("--autocad" "--attach-pid" "0"))))

(test cli-builds-action-plan-in-order
  "Actions appear in the plan in the order they're seen on the CLI."
  (let* ((opts (parse-arguments '("-x" "(+ 1 2)" "-l" "/tmp/foo.lsp" "-x" "(bar)")))
         (actions (cli-options-actions opts)))
    (is (= 3 (length actions)))
    (is (eq :eval (action-kind (first actions))))
    (is (string= "(+ 1 2)" (action-payload (first actions))))
    (is (eq :load (action-kind (second actions))))
    (is (string= "/tmp/foo.lsp" (getf (action-payload (second actions)) :path)))
    (is (eq :eval (action-kind (third actions))))))

(test cli-positional-becomes-load
  "A bare positional argument is treated as an implicit -l for that file."
  (let* ((opts (parse-arguments '("/tmp/script.lsp")))
         (actions (cli-options-actions opts)))
    (is (equal '("/tmp/script.lsp") (cli-options-positional opts)))
    (is (= 1 (length actions)))
    (is (eq :load (action-kind (first actions))))))

(test cli-interactive-and-quit-flags
  "--interactive flips the flag and queues an :interactive action;
--quit does the same with :quit."
  (let ((opts-i (parse-arguments '("-i"))))
    (is (cli-options-interactive-p opts-i))
    (is (find :interactive (cli-options-actions opts-i) :key #'action-kind)))
  (let ((opts-q (parse-arguments '("--quit"))))
    (is (cli-options-quit-p opts-q))
    (is (find :quit (cli-options-actions opts-q) :key #'action-kind))))

(test cli-keep-and-write-workdir-flags
  "--keep-workdir flips the flag; --write-workdir-path (space or =) records
the sidecar file so a caller can locate a kept workdir without scraping stdout."
  (is (cli-options-keep-workdir-p (parse-arguments '("--keep-workdir"))))
  (is (string= "/tmp/wd.txt"
               (cli-options-write-workdir-path
                (parse-arguments '("--write-workdir-path" "/tmp/wd.txt")))))
  (is (string= "/tmp/wd.txt"
               (cli-options-write-workdir-path
                (parse-arguments '("--write-workdir-path=/tmp/wd.txt")))))
  (is (null (cli-options-write-workdir-path (parse-arguments '())))))

(test cli-encoding-flags-stick
  "The -E<situation> family (encoding-situations-cli-options.issue) sets
the per-situation encodings; -Esource / -Eterminal mirror the legacy
load-encoding / io-encoding slots so downstream is unchanged, and -l
after -Esource inherits the source encoding. The parser canonicalises the
spelling, so `-Esource cp1252' lands as \"WINDOWS-1252\"."
  (let ((opts (parse-arguments
               '("-Esource" "cp1252" "-l" "/tmp/x.lsp" "-Eterminal" "utf-8"))))
    (is (string= "WINDOWS-1252" (cli-options-load-encoding opts)))   ; source
    (is (string= "UTF-8"        (cli-options-io-encoding opts)))     ; terminal
    (let ((action (first (cli-options-actions opts))))
      (is (eq :load (action-kind action)))
      (is (string= "WINDOWS-1252" (getf (action-payload action) :encoding))))))

(test cli-encoding-per-situation-and-resolver
  "The other situations land in the situation-encodings table; directions
and the bare -E/--encoding resolve by precedence <name>/<dir> > <name> >
all. Long forms --<situation>-encoding / --<situation>-input-encoding
work too."
  (let ((opts (parse-arguments
               '("-Efile-read" "cp1252" "-Econsole" "UTF-16LE"
                 "--cadstdio-output-encoding" "utf-8" "-E" "US-ASCII"))))
    (is (string= "WINDOWS-1252" (cli-situation-encoding opts "file" "read")))
    (is (string= "UTF-16LE"     (cli-situation-encoding opts "console" "in")))  ; -Econsole = both
    (is (string= "UTF-8"        (cli-situation-encoding opts "cadstdio" "out")))
    (is (string= "US-ASCII"     (cli-situation-encoding opts "log")))           ; from bare -E (all)
    (is (string= "UTF-16LE"     (cli-situation-encoding opts "console")))))

(test cli-terminal-encoding-plan
  "G1: -Eterminal[-in|-out] yields the reconfiguration plan for alfe's OWN
standard streams; unset ⇒ NIL (behaviour-preserving). Bare -Eterminal (and
bare -E) set BOTH directions — stdout+stderr for out, stdin for in;
-Eterminal-out drives only stdout+stderr; -Eterminal-in only stdin."
  (flet ((kw (name) (clautolisp.autolisp-cli:encoding-keyword name)))
    ;; sanity: the name→CL-external-format mapping the plan relies on
    (is (eq :utf-8 (kw "UTF-8")))
    ;; unset: no plan, nothing reconfigured
    (is (null (terminal-encoding-plan (parse-arguments '("-x" "(+ 1 2)")))))
    ;; bare -Eterminal: both directions (out = stdout+stderr, in = stdin)
    (is (equal (list (list :output 1 :output (kw "UTF-8"))
                     (list :error  2 :output (kw "UTF-8"))
                     (list :input  0 :input  (kw "UTF-8")))
               (terminal-encoding-plan (parse-arguments '("-Eterminal" "UTF-8")))))
    ;; -Eterminal-out: only the output streams
    (is (equal (list (list :output 1 :output (kw "cp1252"))
                     (list :error  2 :output (kw "cp1252")))
               (terminal-encoding-plan (parse-arguments '("-Eterminal-out" "cp1252")))))
    ;; -Eterminal-in: only stdin
    (is (equal (list (list :input 0 :input (kw "ISO-8859-1")))
               (terminal-encoding-plan (parse-arguments '("-Eterminal-in" "ISO-8859-1")))))
    ;; the bare -E (all situations) also reaches terminal, both directions
    (is (equal (list (list :output 1 :output (kw "UTF-8"))
                     (list :error  2 :output (kw "UTF-8"))
                     (list :input  0 :input  (kw "UTF-8")))
               (terminal-encoding-plan (parse-arguments '("-E" "UTF-8")))))))

(test cli-situation-engine-keywords
  "Section 6 point 1: SITUATION-ENGINE-KEYWORDS gives START-ENGINE one keyword
per situation x direction. The bare -E reaches source / file / log / terminal
but NOT console / cadstdio (product-fixed boundaries); a specific option wins
over the bare -E in any order."
  (flet ((kws (args &rest keys)
           (apply #'alfe.cli:situation-engine-keywords (parse-arguments args) keys)))
    ;; nothing requested: every keyword present, every value NIL
    (let ((plist (kws '("-x" "(+ 1 2)"))))
      (is (= 20 (length plist)))
      (is (every #'null (loop for (nil v) on plist by #'cddr collect v))))
    ;; NIL options: the same all-NIL plist
    (is (every #'null (loop for (nil v) on (alfe.cli:situation-engine-keywords nil)
                            by #'cddr collect v)))
    ;; the bare -E: source, file, log, terminal -- never console / cadstdio
    (let ((plist (kws '("-E" "UTF-8"))))
      (is (equal "UTF-8" (getf plist :source-encoding)))
      (is (equal "UTF-8" (getf plist :file-read-encoding)))
      (is (equal "UTF-8" (getf plist :file-write-encoding)))
      (is (equal "UTF-8" (getf plist :log-encoding)))
      (is (equal "UTF-8" (getf plist :terminal-in-encoding)))
      (is (equal "UTF-8" (getf plist :terminal-out-encoding)))
      (is (null (getf plist :console-in-encoding)))
      (is (null (getf plist :console-out-encoding)))
      (is (null (getf plist :cadstdio-in-encoding)))
      (is (null (getf plist :cadstdio-out-encoding))))
    ;; a specific option wins over the bare -E, whatever the order
    (let ((plist (kws '("-Efile-write" "cp1252" "-E" "UTF-8" "-Ecadstdio-out" "latin-1"))))
      (is (equal "WINDOWS-1252" (getf plist :file-write-encoding)))
      (is (equal "UTF-8" (getf plist :file-read-encoding)))
      (is (equal "ISO-8859-1" (getf plist :cadstdio-out-encoding)))
      (is (null (getf plist :cadstdio-in-encoding))))
    ;; -Econsole: both directions of the console, explicit
    (let ((plist (kws '("--bricscad" "-Econsole" "cp1252"))))
      (is (equal "WINDOWS-1252" (getf plist :console-in-encoding)))
      (is (equal "WINDOWS-1252" (getf plist :console-out-encoding)))
      ;; a CAD backend: the console is the CAD's device, not alfe's terminal
      (is (null (getf plist :terminal-out-encoding))))
    ;; the clautolisp engine: an explicit -Econsole folds into the terminal pair
    (let ((plist (kws '("--clautolisp" "-Econsole-out" "cp1252"))))
      (is (equal "WINDOWS-1252" (getf plist :terminal-out-encoding)))
      (is (null (getf plist :terminal-in-encoding))))
    ;; ... but an explicit -Eterminal wins over it
    (let ((plist (kws '("--clautolisp" "-Econsole" "cp1252" "-Eterminal-in" "utf-8"))))
      (is (equal "UTF-8" (getf plist :terminal-in-encoding)))
      (is (equal "WINDOWS-1252" (getf plist :terminal-out-encoding))))
    ;; the call site's override of the backend test
    (let ((plist (kws '("-Econsole" "cp1252") :console-is-terminal-p nil)))
      (is (null (getf plist :terminal-out-encoding))))))

(test cli-console-folds-into-terminal-plan
  "Under the clautolisp engine (the default backend) the console IS the
terminal: an explicit -Econsole[-in|-out] stands in for a missing
-Eterminal[-in|-out] in the terminal plan; an explicit -Eterminal wins; an
explicit -Econsole wins over the bare -E. Under a CAD backend -Econsole is the
CAD's console device and leaves alfe's terminal alone."
  (flet ((kw (name) (clautolisp.autolisp-cli:encoding-keyword name)))
    (is (alfe.cli:console-is-terminal-p (parse-arguments '("-x" "1"))))
    (is (alfe.cli:console-is-terminal-p (parse-arguments '("--clautolisp"))))
    (is (not (alfe.cli:console-is-terminal-p (parse-arguments '("--bricscad")))))
    (is (not (alfe.cli:console-is-terminal-p (parse-arguments '("--autocad")))))
    ;; -Econsole-out alone -> stdout + stderr in that encoding
    (is (equal (list (list :output 1 :output (kw "cp1252"))
                     (list :error  2 :output (kw "cp1252")))
               (terminal-encoding-plan (parse-arguments '("-Econsole-out" "cp1252")))))
    ;; -Econsole -> both directions
    (is (equal (list (list :output 1 :output (kw "cp1252"))
                     (list :error  2 :output (kw "cp1252"))
                     (list :input  0 :input  (kw "cp1252")))
               (terminal-encoding-plan (parse-arguments '("-Econsole" "cp1252")))))
    ;; an explicit -Eterminal wins over -Econsole, in either order
    (is (equal (list (list :output 1 :output (kw "UTF-8"))
                     (list :error  2 :output (kw "UTF-8"))
                     (list :input  0 :input  (kw "UTF-8")))
               (terminal-encoding-plan
                (parse-arguments '("-Eterminal" "UTF-8" "-Econsole" "cp1252")))))
    ;; an explicit -Econsole wins over the bare -E
    (is (equal (list (list :output 1 :output (kw "cp1252"))
                     (list :error  2 :output (kw "cp1252"))
                     (list :input  0 :input  (kw "cp1252")))
               (terminal-encoding-plan
                (parse-arguments '("-Econsole" "cp1252" "-E" "UTF-8")))))
    ;; a CAD backend: -Econsole does not touch alfe's terminal
    (is (null (terminal-encoding-plan
               (parse-arguments '("--bricscad" "-Econsole" "cp1252")))))))


(test cli-terminal-encoding-windows-console-code-pages
  "-Eterminal on a Windows console sets its code page: the mandatory
encodings (and the DOS code pages) have one, with or without a newline
variant; an encoding without one is NIL (the caller warns)."
  (flet ((cp (name)
           (alfe.cli::windows-console-code-page
            (clautolisp.autolisp-cli:encoding-keyword name))))
    (is (eql 65001 (cp "utf-8")))
    (is (eql 65001 (cp "utf-8-dos")))
    (is (eql 1252 (cp "cp1252")))
    (is (eql 28591 (cp "latin-1")))
    (is (eql 20127 (cp "us-ascii")))
    (is (null (alfe.cli::windows-console-code-page :no-such-code-page)))))

#+sbcl
(test cli-terminal-encoding-applies-without-warning
  "-Eterminal utf-8 reconfigures alfe's own streams on SBCL -- POSIX by
reopening the descriptors, Windows over SBCL's std HANDLEs or the console
code page -- with no 'unavailable' warning
(windows-terminal-encoding-fd-stream.issue: the Windows lane used to fall
back to the warning). The streams are rebound, so the suite's own are
restored."
  (let ((*standard-output* *standard-output*)
        (*error-output* *error-output*)
        (*standard-input* *standard-input*)
        (warnings '()))
    (handler-bind ((warning (lambda (w)
                              (push (princ-to-string w) warnings)
                              (muffle-warning w))))
      (alfe.cli::apply-terminal-encoding (parse-arguments '("-Eterminal-out" "utf-8"))))
    (is (null warnings) "warnings: ~S" warnings)))

(test cli-encoding-typo-rejected
  "A typo'd value signals cli-usage-error at parse time (encoding.issue's
headline rule), and the dropped generic -e/-E are now unknown options."
  (signals cli-usage-error (parse-arguments '("-Esource" "uft-8")))
  (signals cli-usage-error (parse-arguments '("-Esource" "1234not-an-encoding")))
  (signals cli-usage-error (parse-arguments '("-Eterminal" "/etc/passwd")))
  (signals cli-usage-error (parse-arguments '("-e" "UTF-8")))       ; -e dropped
  (signals cli-usage-error (parse-arguments '("-Ebogus" "UTF-8"))))  ; unknown situation

(test cli-encoding-line-terminator-suffix
  "Line-termination.issue: the -mac / -dos / -unix / -lf / -cr / -crlf
suffix is accepted on any situation option, preserved on the slot."
  (dolist (suffix '("-mac" "-dos" "-unix" "-lf" "-cr" "-crlf" "-MAC" "-Dos"))
    (let ((opts (parse-arguments (list "-Esource" (format nil "UTF-8~A" suffix)))))
      (is (search (string-downcase suffix) (cli-options-load-encoding opts))
          "Suffix ~A preserved" suffix)
      (is (search "UTF-8" (cli-options-load-encoding opts))
          "Base UTF-8 preserved alongside ~A" suffix)))
  (let ((opts (parse-arguments '("-Eterminal" "ISO-8859-1-crlf"))))
    (is (string= "ISO-8859-1-crlf" (cli-options-io-encoding opts))))
  (signals cli-usage-error (parse-arguments '("-Esource" "UTF-8-banana")))
  (signals cli-usage-error (parse-arguments '("-Esource" "ftu-8-mac"))))

(test cli-bootstrap-and-host-and-dialect
  "Phase truncation, host, and dialect are routed onto the right slots."
  (let ((opts (parse-arguments '("--bootstrap-phase" "core"
                                 "--host" "nihil"
                                 "--dialect" "autocad-2026"))))
    (is (eq :core (cli-options-bootstrap-phase opts)))
    (is (eq :nihil (cli-options-host opts)))
    (is (eq :autocad-2026 (cli-options-dialect opts)))))

(test cli-host-cador-cadtui-and-nihil
  "alfe --host takes cador, cadtui and nihil, and nothing else: cador is
the default, and the historical spellings are gone."
  (is (eq :cador  (cli-options-host (parse-arguments '()))))
  (is (eq :cador  (cli-options-host (parse-arguments '("--host" "cador")))))
  (is (eq :cadtui (cli-options-host (parse-arguments '("--host" "cadtui")))))
  (is (eq :nihil  (cli-options-host (parse-arguments '("--host" "nihil")))))
  (is (eq :cadtui (cli-options-host (parse-arguments '("--host=CADTUI")))))
  (dolist (retired '("mock" "null" "none" "bogus" ""))
    (handler-case (progn (parse-arguments (list "--host" retired))
                         (fail "--host ~S was accepted" retired))
      (cli-usage-error (condition)
        (is (search "cador, cadtui, nihil"
                    (alfe.error:cli-usage-error-message condition)))
        (is (= clautolisp.sysexits:+ex-usage+ (exit-code-for-condition condition)))))))

(test cli-host-resolves-to-the-right-backend-under-clautolisp
  "resolve-clautolisp-host maps the host keyword to a cador / nihil
instance (cador for cador and the default, nihil for nihil). cadtui is not
the embedded engine's: it asks for the clautolisp executable."
  (flet ((host-class (k) (class-name (class-of (alfe.backend.clautolisp:resolve-clautolisp-host k)))))
    (is (eq 'clautolisp.cador:cador (host-class :cador)))
    (is (eq 'clautolisp.cador:cador (host-class nil)))
    (is (eq 'clautolisp.autolisp-host:nihil (host-class :nihil)))
    (handler-case (progn (host-class :cadtui) (fail "cadtui was served in-process"))
      (alfe.error:backend-bootstrap-error (condition)
        (is (eq :host-needs-subprocess (alfe.error:backend-error-code condition)))
        (is (search "--backend subprocess"
                    (alfe.error:backend-error-message condition)))))
    ;; The retired keywords are not alfe's any more.
    (signals alfe.error:backend-bootstrap-error (host-class :mock))
    (signals alfe.error:backend-bootstrap-error (host-class :null))))

(defun %variant-for (&rest argv)
  "The clautolisp engine variant RESOLVE-BACKEND picks for ARGV, undetected."
  (alfe.backend.clautolisp:clautolisp-backend-variant
   (alfe.cli:resolve-backend (parse-arguments (cons "--clautolisp" argv))
                             :detect-p nil)))

(test cli-cadtui-runs-in-the-clautolisp-executable
  "--host cadtui is transmitted to the clautolisp executable: alfe picks the
subprocess variant for it, on its own. The other hosts stay in-process.
Cadtui with an explicit --backend direct is a contradiction."
  (is (eq :direct (%variant-for "-x" "(+ 1 2)")))
  (is (eq :direct (%variant-for "--host" "cador" "-x" "(+ 1 2)")))
  (is (eq :direct (%variant-for "--host" "nihil" "-x" "(+ 1 2)")))
  (is (eq :subprocess (%variant-for "--host" "cadtui")))
  (is (eq :subprocess (%variant-for "--host" "cadtui" "--backend" "subprocess")))
  (is (eq :subprocess (%variant-for "--host" "cador" "--backend" "subprocess")))
  (handler-case (progn (%variant-for "--host" "cadtui" "--backend" "direct")
                       (fail "cadtui with --backend direct was accepted"))
    (cli-usage-error (condition)
      (is (search "--backend direct" (alfe.error:cli-usage-error-message condition)))
      (is (= clautolisp.sysexits:+ex-usage+ (exit-code-for-condition condition))))))

(test cli-clautolisp-program-runs-go-to-the-clautolisp-executable
  "A run that needs the clautolisp PROGRAM's own machinery -- its REPL (-i, or
no action at all), its recorder (--dribble), its DCL renderers (--dcl gui /
ncurses) -- is the program's: without --backend alfe picks the subprocess
variant, and --backend direct is a usage error naming the reason. A batch run,
or --dcl tui / auto, stays in-process
(alfe-clautolisp-backend-semantic-parity.issue)."
  (is (eq :subprocess (%variant-for)))
  (is (eq :subprocess (%variant-for "-i")))
  (is (eq :subprocess (%variant-for "-x" "(+ 1 2)" "-i")))
  (is (eq :subprocess (%variant-for "--dribble" "-x" "(+ 1 2)")))
  (is (eq :subprocess (%variant-for "--dribble=/tmp/x.log" "-x" "(+ 1 2)")))
  (is (eq :subprocess (%variant-for "--dcl" "gui" "-x" "(+ 1 2)")))
  (is (eq :subprocess (%variant-for "--dcl" "ncurses" "-x" "(+ 1 2)")))
  (is (eq :subprocess (%variant-for "-i" "--backend" "subprocess")))
  (is (eq :direct (%variant-for "--dcl" "tui" "-x" "(+ 1 2)")))
  (is (eq :direct (%variant-for "--dcl" "auto" "-x" "(+ 1 2)")))
  (is (eq :direct (%variant-for "--quit")))
  (is (eq :direct (%variant-for "--dribble-interactors=t" "-x" "(+ 1 2)")))
  (dolist (case '((("-i") "an interactive session")
                  (() "an interactive session")
                  (("--dribble" "-x" "1") "--dribble")
                  (("--dcl" "ncurses" "-x" "1") "--dcl ncurses")))
    (destructuring-bind (argv reason) case
      (let ((message
              (handler-case
                  (progn (apply #'%variant-for "--backend" "direct" argv) nil)
                (cli-usage-error (condition)
                  (is (= clautolisp.sysexits:+ex-usage+ (exit-code-for-condition condition)))
                  (alfe.error:cli-usage-error-message condition)))))
        (is (and message (search reason message))
            "~S with --backend direct: ~S" argv message)
        (is (and message (search "--backend direct" message)))))))

(test cli-host-changes-nothing-for-the-cad-backends
  "Under --bricscad and --autocad the CAD is the host: --host cadtui is
accepted and the backend is still the CAD one."
  (is (eq :bricscad (alfe.backend:backend-name
                     (alfe.cli:resolve-backend
                      (parse-arguments '("--bricscad" "--host" "cadtui"))
                      :detect-p nil))))
  (is (eq :autocad (alfe.backend:backend-name
                    (alfe.cli:resolve-backend
                     (parse-arguments '("--autocad" "--host" "cadtui"))
                     :detect-p nil)))))

(test cli-verbosity-flags-single
  "Each verbosity flag in isolation yields its documented level."
  (is (eq :verbose (cli-options-verbosity (parse-arguments '("-v")))))
  (is (eq :warn    (cli-options-verbosity (parse-arguments '("-q")))))
  (is (eq :debug   (cli-options-verbosity (parse-arguments '("-d"))))))

(test cli-verbosity-flags-additive-and-commutative
  "When more than one verbosity flag is given the most verbose wins,
regardless of CLI argument order — so `--quiet --debug` and
`--debug --quiet` both land on :DEBUG, and `--quiet --verbose` /
`--verbose --quiet` both land on :VERBOSE. This is the new semantics
introduced to replace the original \"last-wins\" behaviour."
  ;; --quiet + --debug, both orders.
  (is (eq :debug   (cli-options-verbosity (parse-arguments '("-q" "-d")))))
  (is (eq :debug   (cli-options-verbosity (parse-arguments '("-d" "-q")))))
  ;; --quiet + --verbose, both orders.
  (is (eq :verbose (cli-options-verbosity (parse-arguments '("-q" "-v")))))
  (is (eq :verbose (cli-options-verbosity (parse-arguments '("-v" "-q")))))
  ;; --verbose + --debug, both orders.
  (is (eq :debug   (cli-options-verbosity (parse-arguments '("-v" "-d")))))
  (is (eq :debug   (cli-options-verbosity (parse-arguments '("-d" "-v")))))
  ;; All three flags — debug still wins regardless of order.
  (is (eq :debug   (cli-options-verbosity (parse-arguments '("-q" "-v" "-d")))))
  (is (eq :debug   (cli-options-verbosity (parse-arguments '("-d" "-v" "-q")))))
  (is (eq :debug   (cli-options-verbosity (parse-arguments '("-v" "-d" "-q"))))))

(test cli-workdir-and-timeout
  "--workdir is verbatim; --timeout parses an integer and rejects junk."
  (let ((opts (parse-arguments '("--workdir" "/tmp/foo" "--timeout" "30"))))
    (is (string= "/tmp/foo" (cli-options-workdir opts)))
    (is (= 30 (cli-options-timeout opts))))
  (signals cli-usage-error
    (parse-arguments '("--timeout" "soon"))))

(test cli-dwg-and-noinit
  "Flag-shaped options flip their slots."
  (let ((opts (parse-arguments '("--dwg" "/tmp/foo.dwg" "--no-init"))))
    (is (string= "/tmp/foo.dwg" (cli-options-dwg opts)))
    (is (cli-options-no-init-p opts))))

;;; --- PARSE-ARGUMENTS: negative cases --------------------------------

(test cli-unknown-long-option-errors
  "An unknown --foo signals CLI-USAGE-ERROR with the offending option."
  (handler-case
      (progn (parse-arguments '("--no-such-option"))
             (is nil "expected CLI-USAGE-ERROR"))
    (cli-usage-error (condition)
      (is (string= "--no-such-option"
                   (alfe.error:cli-usage-error-option condition))))))

(test cli-unknown-short-option-errors
  "An unknown -Z signals CLI-USAGE-ERROR too."
  (signals cli-usage-error
    (parse-arguments '("-Z"))))

(test cli-missing-argument-errors
  "Options that require a value but get none signal CLI-USAGE-ERROR."
  (signals cli-usage-error (parse-arguments '("-l")))
  (signals cli-usage-error (parse-arguments '("-x")))
  (signals cli-usage-error (parse-arguments '("--mode"))))

(test cli-bad-enum-rejected
  "Enum-valued options reject anything outside their vocabulary."
  (signals cli-usage-error (parse-arguments '("--mode" "fast")))
  (signals cli-usage-error (parse-arguments '("--host" "remote")))
  (signals cli-usage-error (parse-arguments '("--dialect" "lisp"))))

;;; --- PLAN-FROM-OPTIONS appends an implicit quit ----------------------

(test cli-plan-appends-quit-when-no-interactive
  "When neither -i nor --quit was given, PLAN-FROM-OPTIONS appends an
implicit :quit so backends see a uniform queue terminator."
  (let* ((opts (parse-arguments '("-x" "(princ 1)")))
         (plan (plan-from-options opts)))
    (is (= 2 (length plan)))
    (is (eq :quit (action-kind (second plan))))))

(test cli-plan-does-not-append-quit-when-interactive
  "Interactive mode opts out of the implicit :quit."
  (let* ((opts (parse-arguments '("-x" "(princ 1)" "-i")))
         (plan (plan-from-options opts)))
    (is (null (find :quit plan :key #'action-kind)))))

;;; --- implicit -i: bare `alfe' drops into the REPL -------------------
;;;
;;; Per command-line-option-ammendment.issue, invoking alfe with no
;;; -l / -x / --main / positional action enters the REPL by default,
;;; matching clautolisp. The init-file loads added by EFFECTIVE-PLAN
;;; do not count — they're machinery, not user intent — so the
;;; pure transformation under test (PLAN-FROM-OPTIONS) sees an empty
;;; CLI-OPTIONS-ACTIONS list and is expected to append :interactive.

(test cli-plan-appends-interactive-when-no-user-action
  "PLAN-FROM-OPTIONS with no user-supplied action appends :interactive
so the backend drops the user into the REPL once any init-file loads
have run."
  (let* ((opts (parse-arguments '()))
         (plan (plan-from-options opts)))
    (is (= 1 (length plan)))
    (is (eq :interactive (action-kind (first plan))))
    (is (null (find :quit plan :key #'action-kind)))))

(test cli-plan-quit-suppresses-implicit-interactive
  "--quit on its own (no content action either) wins over the implicit
-i: the plan ends with :quit so the backend shuts down cleanly."
  (let* ((opts (parse-arguments '("--quit")))
         (plan (plan-from-options opts)))
    (is (= 1 (length plan)))
    (is (eq :quit (action-kind (first plan))))
    (is (null (find :interactive plan :key #'action-kind)))))

(test cli-plan-content-action-still-quits
  "When the user supplies a content action (-l / -x / --main) and
neither -i nor --quit, PLAN-FROM-OPTIONS appends :quit so the backend
runs in batch mode and exits — same as before the implicit-REPL
change."
  (let* ((opts (parse-arguments '("-l" "/dev/null")))
         (plan (plan-from-options opts)))
    (is (= 2 (length plan)))
    (is (eq :load (action-kind (first plan))))
    (is (eq :quit (action-kind (second plan))))))

;;; --- env-var mapping is exhaustive ----------------------------------

(test cli-env-default-table-is-complete
  "Every documented env-var key resolves through ENV-DEFAULT without
error (the actual value may be NIL if the env-var is unset)."
  (dolist (key '(:workdir :timeout :ready-timeout :mode :backend :bootstrap-phase
                 :template :keep-workdir :write-workdir-path :override))
    ;; Just checking ENV-DEFAULT does not signal.
    (is (or (null (env-default key))
            (stringp (env-default key)))
        "Env-default for ~S should be NIL or a string" key)))

(test cli-unknown-env-default-key-errors
  "ENV-DEFAULT on a typoed key signals a regular error (it's a bug,
not a usage failure)."
  (signals error (env-default :no-such-key)))

;;; --- RUN end-to-end -------------------------------------------------

(test cli-run-version-prints-and-exits-zero
  "RUN with --version writes 'alfe <ver>' to stdout and returns 0."
  (let* ((stdout (make-string-output-stream))
         (exit-code
           (let ((*standard-output* stdout))
             (run '("--version") :version "0.0.1"))))
    (is (= 0 exit-code))
    (is (search "alfe 0.0.1" (get-output-stream-string stdout)))))

(test cli-run-help-prints-and-exits-zero
  "RUN with --help writes the usage banner and returns 0."
  (let* ((stdout (make-string-output-stream))
         (exit-code
           (let ((*standard-output* stdout))
             (run '("--help") :version "0.0.1"))))
    (is (= 0 exit-code))
    (is (search "Usage: alfe" (get-output-stream-string stdout)))))

(test cli-run-list-hosts-prints-the-backends-and-exits-zero
  "alfe --list-hosts answers instead of opening a REPL
(alfe-list-hosts-ignored): the shared parser has always accepted the
option and set its slot, but RUN had no branch for it, so with no other
action alfe fell through to `alfe> \'. It prints the three backends with
their summaries, exits 0, and does NOT repeat the shared aliases note --
alfe takes cador, cadtui and nihil and refuses mock / null / none, so
naming them here would advertise spellings it rejects."
  (let* ((stdout (make-string-output-stream))
         (exit-code
           (let ((*standard-output* stdout))
             (run '("--list-hosts") :version "0.0.1"))))
    (is (= 0 exit-code))
    (let ((text (get-output-stream-string stdout)))
      (is (search "Available --host backends:" text))
      (is (search "cador" text))
      (is (search "cadtui" text))
      (is (search "nihil" text))
      ;; The retired spellings must not be advertised by alfe.
      (is (not (search "aliases:" text))
          "alfe must not print the shared aliases note: ~S" text)
      (is (not (search "mock" text)))
      ;; And it is a listing, not a session.
      (is (not (search "alfe>" text))))))

(test cli-list-hosts-sets-its-slot
  "The shared parser sets the slot RUN now consults."
  (is (cli-options-list-hosts-p (parse-arguments '("--list-hosts"))))
  (is (not (cli-options-list-hosts-p (parse-arguments '())))))

(test cli-run-dry-run-against-echo-backend
  "--dry-run resolves to the echo backend (the only one registered in
the test image), prints the resolved plan, and exits 0."
  (let* ((stdout (make-string-output-stream))
         (exit-code
           (let ((*standard-output* stdout)
                 ;; Rebind *backends* to an echo-only registry so the
                 ;; auto-resolver picks our mock and not whatever
                 ;; load-order accident left in place. `let` performs
                 ;; the dynamic save-and-restore for us.
                 (alfe.backend:*backends* (make-hash-table :test #'eql)))
             (alfe.backend:register-backend
              :echo (alfe.backend.echo:make-echo-backend))
             (run '("--dry-run" "-x" "(+ 1 2)") :version "0.0.1"))))
    (is (= 0 exit-code))
    (let ((output (get-output-stream-string stdout)))
      (is (search "alfe --dry-run" output))
      (is (search "eval" output)))))

(test cli-run-unknown-option-exits-usage
  "An unknown CLI option produces exit status EX_USAGE, 64 (CLI-USAGE-ERROR)."
  (let* ((stderr (make-string-output-stream))
         (exit-code
           (let ((*error-output* stderr))
             (run '("--no-such-option") :version "0.0.1"))))
    (is (= clautolisp.sysexits:+ex-usage+ exit-code))
    (is (search "Unknown option" (get-output-stream-string stderr)))))

(test cli-run-no-backend-exits-unavailable
  "When the requested backend isn't registered, RUN returns EX_UNAVAILABLE (69)."
  (let* ((stderr (make-string-output-stream))
         (alfe.backend:*backends* (make-hash-table :test #'eql))
         (exit-code
           (let ((*error-output* stderr))
             (run '("--clautolisp" "-x" "(+ 1 2)") :version "0.0.1"))))
    (is (= clautolisp.sysexits:+ex-unavailable+ exit-code))))

(test cli-run-plan-forwards-mode-and-dwg-to-start-engine
  "Regression: RUN-PLAN must forward CLI --mode / --dwg into the
backend START-ENGINE call. Without this, CAD backends silently fell
back to :AUTO mode and ignored the drawing path even though the CLI
had already parsed them."
  (let ((alfe.backend:*backends* (make-hash-table :test #'eql))
        (*capture-start-engine-args* nil))
    (alfe.backend:register-backend :capture (make-capture-backend))
    (let* ((options (parse-arguments '("--mode" "batch"
                                       "--dwg" "C:/tmp/test.dwg"
                                       "-x" "(+ 1 2)"))))
      (setf (alfe.cli::cli-options-backend options) :capture)
      (is (= 0 (alfe.cli::run-plan options
                                   (alfe.backend:find-backend :capture)
                                   :version-text "0.0.1")))
      (is (equal '(:mode :batch :dwg "C:/tmp/test.dwg")
                 *capture-start-engine-args*)))))

;;; alfe-template-option: --template NAME|PATH starts the session on a
;;; per-run copy of one of the CAD's own templates.

(defun %write-bytes (path bytes)
  (ensure-directories-exist path)
  (with-open-file (out path :direction :output :if-exists :supersede
                            :element-type '(unsigned-byte 8))
    (write-sequence (coerce bytes '(vector (unsigned-byte 8))) out))
  path)

(test cli-template-path-starts-the-session-on-a-copy
  (uiop:with-temporary-file (:pathname template :type "dwt")
    (%write-bytes template '(65 67 49 48 51 50))
    (let ((alfe.backend:*backends* (make-hash-table :test #'eql))
          (*capture-start-engine-args* nil))
      (alfe.backend:register-backend :capture (make-capture-backend))
      (let ((options (parse-arguments (list "--dwg" "C:/tmp/test.dwg"
                                            "--template" (uiop:native-namestring template)
                                            "-x" "(+ 1 2)"))))
        (setf (alfe.cli::cli-options-backend options) :capture)
        (is (= 0 (alfe.cli::run-plan options (alfe.backend:find-backend :capture)
                                     :version-text "0.0.1")))
        (let ((dwg (getf *capture-start-engine-args* :dwg)))
          ;; the copy in the run's workdir, not the template, not --dwg
          (is (string= "template.dwg" (file-namestring dwg)))
          (is (not (equal (uiop:native-namestring template) dwg))))))))

(test a-missing-dwg-fails-under-the-bricscad-backend
  "--dwg naming no file must fail the run (EX_NOINPUT) under the BricsCAD
backend, which used to start on the cached template or a new drawing
instead, silently (deferred-alfe-bricscad-ignores-dwg-option). AutoCAD's drawing
selection is left as it was, per that issue. An existing --dwg -- spaces
in its name included -- is handed over as given."
  (let* ((missing (namestring (merge-pathnames
                               (format nil "alfe-no-such-drawing-~D.dwg" (random 999999))
                               (uiop:temporary-directory))))
         (options (alfe.cli:make-cli-options :dwg missing))
         (condition (handler-case
                        (progn (alfe.cli::%session-dwg
                                options
                                (alfe.backend.bricscad:make-bricscad-backend
                                 :executable-path "/usr/bin/true" :variant :batch)
                                nil)
                               nil)
                      (clautolisp.autolisp-cli:cli-error (c) c))))
    (is (typep condition 'clautolisp.autolisp-cli:cli-error)
        "a missing --dwg must signal a CLI-ERROR under BricsCAD")
    (when condition
      (is (= clautolisp.sysexits:+ex-noinput+
             (clautolisp.autolisp-cli:cli-error-status condition)))
      (is (string= "--dwg" (clautolisp.autolisp-cli:cli-error-option condition))))
    ;; AutoCAD: unchanged -- the path is handed over as given.
    (is (equal missing
               (alfe.cli::%session-dwg
                options
                (alfe.backend.autocad:make-autocad-backend :executable-path "/usr/bin/true")
                nil))))
  ;; An existing drawing, with spaces in its name, passes through.
  (uiop:with-temporary-file (:pathname existing :prefix "alfe dwg test" :type "dwg" :keep nil)
    (let ((options (alfe.cli:make-cli-options :dwg (namestring existing))))
      (is (equal (namestring existing)
                 (alfe.cli::%session-dwg
                  options
                  (alfe.backend.bricscad:make-bricscad-backend
                   :executable-path "/usr/bin/true" :variant :batch)
                  nil))))))

(test template-lookup-searches-only-the-product-folders
  (let* ((root (uiop:ensure-directory-pathname
                (merge-pathnames (format nil "alfe-template-test-~D/" (random 999999))
                                 (uiop:temporary-directory))))
         (saved (uiop:getenv "LOCALAPPDATA")))
    (unwind-protect
         (progn
           (%write-bytes (merge-pathnames "Bricsys/BricsCAD/V25x64/fr_FR/Templates/Default-m.dwt" root) '(1))
           (%write-bytes (merge-pathnames "Autodesk/AutoCAD 2022/R24.1/fra/Template/acad.dwt" root) '(2))
           (%write-bytes (merge-pathnames "Other/deep/Decoy.dwt" root) '(3))
           (setf (uiop:getenv "LOCALAPPDATA") (uiop:native-namestring root))
           (is (search "Bricsys" (namestring (alfe.template:find-template "DEFAULT-M.DWT" :bricscad))))
           (is (null (alfe.template:find-template "Default-m.dwt" :autocad)))
           (is (search "Autodesk" (namestring (alfe.template:find-template "acad.dwt" :autocad))))
           (is (null (alfe.template:find-template "Decoy.dwt" nil)))
           (is (= 2 (count-if (lambda (p) (search (namestring root) (namestring p)))
                              (alfe.template:list-templates nil)))))
      (setf (uiop:getenv "LOCALAPPDATA") (or saved ""))
      (uiop:delete-directory-tree root :validate t :if-does-not-exist :ignore))))

(test cli-run-eval-plus-1-2-against-echo-prints-three
  "End-to-end: -x \"(+ 1 2)\" against the echo backend prints \"3\\n\"
on stdout and exits 0. Mirrors the headline acceptance criterion
from alfe-backend-interface.issue."
  (let* ((stdout (make-string-output-stream))
         (exit-code
           (let ((*standard-output* stdout)
                 ;; Make echo the only registered backend so the
                 ;; default-resolver picks it up.
                 (alfe.backend:*backends* (make-hash-table :test #'eql)))
             (alfe.backend:register-backend :echo (alfe.backend.echo:make-echo-backend))
             (run '("-x" "(+ 1 2)") :version "0.0.1"))))
    (is (= 0 exit-code))
    (is (search (format nil "3~%") (get-output-stream-string stdout)))))

;;; --- --print-command ------------------------------------------------
;;;
;;; The option stages a run for real and prints the CAD command line
;;; instead of spawning it. Parsing + argument quoting live here; the
;;; end-to-end staging path is exercised in backend-cad-tests.lisp,
;;; where the BricsCAD backend symbols are in scope.

(test cli-parse-print-command-flag
  "--print-command sets its own flag and is independent of --dry-run
and --keep-workdir."
  (let ((plain (parse-arguments '("-x" "(princ)")))
        (printed (parse-arguments '("--bricscad" "--print-command" "-x" "(princ)")))
        (kept (parse-arguments '("--bricscad" "--print-command" "--keep-workdir"))))
    (is (null (cli-options-print-command-p plain)))
    (is (cli-options-print-command-p printed))
    ;; --print-command is NOT --dry-run: it must not set the other flag.
    (is (null (cli-options-dry-run-p printed)))
    (is (cli-options-print-command-p kept))
    (is (cli-options-keep-workdir-p kept))))

(test cli-print-command-quotes-posix-arguments
  "The printed line is shell-ready: safe words stay bare, anything with
whitespace or metacharacters is single-quoted, and an embedded single
quote uses the '\\'' escape."
  (is (string= "/opt/bricscad" (shell-quote-argument "/opt/bricscad")))
  (is (string= "-B" (shell-quote-argument "-B")))
  (is (string= "'/tmp/a b/run.scr'" (shell-quote-argument "/tmp/a b/run.scr")))
  (is (string= "'it'\\''s'" (shell-quote-argument "it's")))
  (is (string= "'a;rm -rf /'" (shell-quote-argument "a;rm -rf /")))
  (is (string= "/opt/bricscad -B '/tmp/a b/run.scr'"
               (format-launch-command
                '("/opt/bricscad" "-B" "/tmp/a b/run.scr") :linux))))

(test cli-print-command-quotes-windows-arguments
  "On Windows the same argv is rendered with cmd.exe quoting: double
quotes around anything with a space, switches left bare."
  (is (string= "/Automation" (windows-quote-argument "/Automation")))
  (is (string= "\"C:/Program Files/Bricsys/bricscad.exe\""
               (windows-quote-argument "C:/Program Files/Bricsys/bricscad.exe")))
  (is (string= "\"C:/Program Files/Bricsys/bricscad.exe\" /Automation /b C:/T/run.scr"
               (format-launch-command
                '("C:/Program Files/Bricsys/bricscad.exe" "/Automation"
                  "/b" "C:/T/run.scr")
                :windows))))

(test cli-run-print-command-rejects-non-cad-backend
  "--print-command against a non-CAD backend is a usage error (EX_USAGE, 64),
not a silent empty answer — `cmd=$(alfe --print-command …)` must fail
loudly rather than yield an empty string."
  (let* ((stderr (make-string-output-stream))
         (exit-code
           (let ((*error-output* stderr)
                 (alfe.backend:*backends* (make-hash-table :test #'eql)))
             (alfe.backend:register-backend
              :echo (alfe.backend.echo:make-echo-backend))
             (run '("--print-command" "-x" "(princ)") :version "0.0.1"))))
    (is (= clautolisp.sysexits:+ex-usage+ exit-code))
    (is (search "--print-command" (get-output-stream-string stderr)))))


(test cli-cleanup-failure-is-not-a-successful-test-run
  (let ((alfe.backend:*backends* (make-hash-table :test #'eql))
        (*capture-shutdown-error* t)
        (*capture-cleanup-kept* nil))
    (alfe.backend:register-backend :capture (make-capture-backend))
    (let ((options (parse-arguments '("-x" "(+ 1 2)"))))
      (setf (alfe.cli::cli-options-backend options) :capture)
      (signals alfe.error:backend-protocol-error
        (alfe.cli::run-plan options (alfe.backend:find-backend :capture)
                            :version-text "test"))
      (is (not (null *capture-cleanup-kept*))))))

;;; --- option defaults from the environment ----------------------------
;;;
;;; cli-option-environment-defaults: alfe reads ALFE_<X>, then AUTOLISP_<X>,
;;; for the options it shares with clautolisp, and ALFE_CAD /
;;; ALFE_BACKEND_VARIANT for two of its own. The mechanism has its own tests
;;; in the autolisp-cli suite; these are about alfe's use of it.

(defun %parse-in-environment (environment &rest argv)
  "PARSE-ARGUMENTS of ARGV with ENVIRONMENT (an alist variable -> value) as
the process environment."
  (let ((clautolisp.autolisp-cli:*environment-getenv*
          (lambda (name)
            (let ((value (cdr (assoc name environment :test #'string=))))
              (and value (plusp (length value)) value)))))
    (parse-arguments argv)))

(test cli-alfe-variable-beats-autolisp-variable
  (is (eq :nihil (cli-options-host (%parse-in-environment '(("AUTOLISP_HOST" . "nihil"))))))
  (is (eq :cador (cli-options-host (%parse-in-environment '(("AUTOLISP_HOST" . "nihil")
                                                            ("ALFE_HOST" . "cador"))))))
  ;; CLAUTOLISP_HOST is the clautolisp program's, not alfe's.
  (is (eq :cador (cli-options-host (%parse-in-environment '(("CLAUTOLISP_HOST" . "nihil"))))))
  (is (eq :cadtui (cli-options-host (%parse-in-environment '(("ALFE_HOST" . "nihil"))
                                                           "--host" "cadtui")))))

(test cli-alfe-host-variable-refuses-the-retired-spellings
  "alfe's own --host spec shadows the shared one, for the variable too."
  (signals cli-usage-error (%parse-in-environment '(("AUTOLISP_HOST" . "mock")))))

(test cli-dwg-variable-moved-to-the-shared-table
  (is (equal "a.dwg" (cli-options-dwg (%parse-in-environment '(("AUTOLISP_DWG" . "a.dwg"))))))
  (is (equal "b.dwg" (cli-options-dwg (%parse-in-environment '(("AUTOLISP_DWG" . "a.dwg")
                                                               ("ALFE_DWG" . "b.dwg"))))))
  (is (equal "c.dwg" (cli-options-dwg (%parse-in-environment '(("ALFE_DWG" . "b.dwg"))
                                                             "--dwg" "c.dwg")))))

(test cli-alfe-cad-yields-to-a-backend-selector
  "ALFE_CAD stands for --cad, and a backend selector on the command line is
the same choice: the variable then stays out, rather than conflicting."
  (is (equal "acad-2026"
             (clautolisp.autolisp-cli:cli-options-cad
              (%parse-in-environment '(("ALFE_CAD" . "acad-2026"))))))
  (let ((opts (%parse-in-environment '(("ALFE_CAD" . "acad-2026")) "--bricscad")))
    (is (null (clautolisp.autolisp-cli:cli-options-cad opts)))
    (is (eq :bricscad (clautolisp.autolisp-cli:cli-options-backend opts)))))

(test cli-alfe-backend-variant-variable
  (is (eq :subprocess
          (clautolisp.autolisp-cli:cli-options-backend-variant
           (%parse-in-environment '(("ALFE_BACKEND_VARIANT" . "subprocess"))))))
  ;; --attach-pid is a choice of variant (attach): the variable stays out.
  (is (null (clautolisp.autolisp-cli:cli-options-backend-variant
             (%parse-in-environment '(("ALFE_BACKEND_VARIANT" . "launch"))
                                    "--attach-pid" "42")))))

(test cli-a-program-run-from-a-variable-names-the-variable
  "AUTOLISP_HOST=cadtui makes the run the clautolisp program's, like --host
cadtui; combined with --backend direct, the usage error names what the user
wrote -- the variable, not an option they never typed."
  (let ((env '(("AUTOLISP_HOST" . "cadtui"))))
    (is (eq :subprocess
            (alfe.backend.clautolisp:clautolisp-backend-variant
             (alfe.cli:resolve-backend (%parse-in-environment env "--clautolisp")
                                       :detect-p nil))))
    (handler-case
        (progn (alfe.cli:resolve-backend
                (%parse-in-environment env "--clautolisp" "--backend" "direct")
                :detect-p nil)
               (fail "AUTOLISP_HOST=cadtui with --backend direct was accepted"))
      (cli-usage-error (condition)
        (let ((message (alfe.error:cli-usage-error-message condition)))
          (is (search "AUTOLISP_HOST=cadtui" message) "~A" message)
          (is (search "--backend direct" message) "~A" message))))))

;;; --- $AUTOLISP_BACKEND yields to an explicit selector ----------------
;;;
;;; deferred-alfe-autolisp-backend-yields-to-selector: the variable used to
;;; be copied into the backend slot BEFORE argv was parsed, so --autocad
;;; under AUTOLISP_BACKEND=bricscad read as a second selector and failed.
;;; These variables are read with UIOP:GETENV (alfe's own table, not the
;;; shared *ENVIRONMENT-GETENV*), so the tests set the real environment.

(defun %call-with-process-environment (bindings thunk)
  "Call THUNK with each (VARIABLE . VALUE) of BINDINGS set in the process
environment (\"\" is unset for alfe), then restore the previous values."
  (let ((saved (mapcar (lambda (b) (cons (car b) (or (uiop:getenv (car b)) "")))
                       bindings)))
    (unwind-protect
         (progn (dolist (b bindings) (setf (uiop:getenv (car b)) (cdr b)))
                (funcall thunk))
      (dolist (s saved) (setf (uiop:getenv (car s)) (cdr s))))))

(defun %parse-with-backend-variables (autolisp-backend override &rest argv)
  (%call-with-process-environment
   (list (cons "AUTOLISP_BACKEND" (or autolisp-backend ""))
         (cons "ALFE_BACKEND_OVERRIDE" (or override "")))
   (lambda () (parse-arguments argv))))

(test cli-autolisp-backend-yields-to-an-explicit-selector
  (is (eq :autocad (cli-options-backend
                    (%parse-with-backend-variables "bricscad" nil "--autocad"))))
  (is (eq :clautolisp (cli-options-backend
                       (%parse-with-backend-variables "bricscad" nil "--clautolisp")))))

(test cli-autolisp-backend-alone-still-selects
  (is (eq :bricscad (cli-options-backend
                     (%parse-with-backend-variables "bricscad" nil)))))

(test cli-two-selectors-still-conflict
  (signals cli-usage-error
    (%parse-with-backend-variables nil nil "--autocad" "--bricscad"))
  (signals cli-usage-error
    (%parse-with-backend-variables "bricscad" nil "--autocad" "--bricscad")))

(test cli-autolisp-backend-is-still-checked
  (signals cli-usage-error (%parse-with-backend-variables "nosuchcad" nil)))

(test cli-backend-override-beats-autolisp-backend
  "resolve-backend's documented order: $ALFE_BACKEND_OVERRIDE, then
$AUTOLISP_BACKEND."
  (%call-with-process-environment
   '(("AUTOLISP_BACKEND" . "bricscad") ("ALFE_BACKEND_OVERRIDE" . "autocad"))
   (lambda ()
     (let ((opts (parse-arguments '())))
       (is (null (cli-options-backend opts)))
       (is (eq :autocad (alfe.backend:backend-name
                         (alfe.cli:resolve-backend opts :detect-p nil))))))))

(test cli-autolisp-backend-yields-to-alfe-cad
  "ALFE_CAD stands for --cad, which selects a backend of its own."
  (%call-with-process-environment
   '(("AUTOLISP_BACKEND" . "bricscad") ("ALFE_BACKEND_OVERRIDE" . ""))
   (lambda ()
     (let ((opts (%parse-in-environment '(("ALFE_CAD" . "acad-2026")))))
       (is (null (cli-options-backend opts)))
       (is (equal "acad-2026" (clautolisp.autolisp-cli:cli-options-cad opts)))))))

;;; --- --script-line (deferred-error-handler-probe-suite) ---------------

(test cli-plan-puts-script-lines-after-the-actions
  "--script-line LINE becomes a :SCRIPT-LINE action after the other actions
and before the :QUIT, wherever it was given; alone, it is content (no REPL)."
  (let* ((opts (parse-arguments '("--script-line" "P1" "-l" "a.lsp"
                                  "--script-line" "(princ 2)" "-x" "(princ 1)")))
         (plan (plan-from-options opts)))
    (is (equal '(:load :eval :script-line :script-line :quit)
               (mapcar #'action-kind plan)))
    (is (equal '("P1" "(princ 2)")
               (mapcar #'action-payload
                       (remove :script-line plan :key #'action-kind :test-not #'eq)))))
  (let ((plan (plan-from-options (parse-arguments '("--script-line" "P1")))))
    (is (equal '(:script-line :quit) (mapcar #'action-kind plan))))
  (let ((plan (plan-from-options (parse-arguments '("-x" "1" "--quit" "--script-line" "P1")))))
    (is (equal '(:eval :script-line :quit) (mapcar #'action-kind plan)))))
