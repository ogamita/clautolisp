(in-package #:clautolisp.autolisp-runtime)

(deftype autolisp-symbol ()
  'clautolisp.autolisp-runtime.internal::autolisp-symbol)

(deftype binding-cell ()
  'clautolisp.autolisp-runtime.internal::binding-cell)

;; Backwards-compatible alias types — AutoLISP is Lisp-1 (chapter 7
;; of autolisp-spec), so a "value cell" and a "function cell" are the
;; same single per-symbol cell. Old call sites that still distinguish
;; the roles continue to compile.
(deftype value-cell () 'binding-cell)
(deftype function-cell () 'binding-cell)

(deftype document-namespace ()
  'clautolisp.autolisp-runtime.internal::document-namespace)

(deftype blackboard-namespace ()
  'clautolisp.autolisp-runtime.internal::blackboard-namespace)

(deftype separate-vlx-namespace ()
  'clautolisp.autolisp-runtime.internal::separate-vlx-namespace)

(deftype dynamic-frame ()
  'clautolisp.autolisp-runtime.internal::dynamic-frame)

(deftype evaluation-context ()
  'clautolisp.autolisp-runtime.internal::evaluation-context)

(deftype runtime-session ()
  'clautolisp.autolisp-runtime.internal::runtime-session)

(deftype autolisp-string ()
  'clautolisp.autolisp-runtime.internal::autolisp-string)

(deftype autolisp-file ()
  'clautolisp.autolisp-runtime.internal::autolisp-file)

(deftype autolisp-ename ()
  'clautolisp.autolisp-runtime.internal::autolisp-ename)

(deftype autolisp-pickset ()
  'clautolisp.autolisp-runtime.internal::autolisp-pickset)

(deftype autolisp-subr ()
  'clautolisp.autolisp-runtime.internal::autolisp-subr)

(deftype autolisp-usubr ()
  'clautolisp.autolisp-runtime.internal::autolisp-usubr)

(deftype usubr-site ()
  'clautolisp.autolisp-runtime.internal::usubr-site)

(deftype autolisp-catch-all-error ()
  'clautolisp.autolisp-runtime.internal::autolisp-catch-all-error)

(deftype autolisp-variant ()
  'clautolisp.autolisp-runtime.internal::autolisp-variant)

(deftype autolisp-safearray ()
  'clautolisp.autolisp-runtime.internal::autolisp-safearray)

(deftype autolisp-vla-object ()
  'clautolisp.autolisp-runtime.internal::autolisp-vla-object)

(deftype autolisp-lisp-object ()
  'clautolisp.autolisp-runtime.internal::autolisp-lisp-object)

;;; --- AutoLISP call-stack tracking ---------------------------------
;;;
;;; *autolisp-call-stack* records the chain of forms currently being
;;; evaluated. Each frame is a cons (KIND . FORM) where KIND is
;;;   :eval        - autolisp-eval is evaluating a form
;;;   :special-op  - eval-special-operator is dispatching a special form
;;;   :subr        - call-autolisp-function-in-context is calling a SUBR
;;;   :usubr       - call-autolisp-function-in-context is calling a USUBR
;;; The most recent frame is at the head of the list. Captured by
;;; signal-autolisp-runtime-error and exposed to AutoLISP code through
;;; vl-bt and through the catch-all error object.

(defparameter *autolisp-call-stack* nil
  "Current AutoLISP evaluator call stack. Each frame is a cons
(KIND . FORM). The list is built and torn down by the evaluator
through unwind-protect, so it is safe to consult during error
handling.")

(defun current-autolisp-call-stack ()
  "Return a copy of the current evaluator stack so consumers can
keep a snapshot beyond the dynamic extent of the active frame."
  (copy-list *autolisp-call-stack*))

;;; --- source-aware-defun-documentation: read-time → eval-time bridge

(defparameter *preceding-docs* (make-hash-table :test 'eq)
  "Side-table populated by REGISTER-PRECEDING-DOC during the
reader→runtime conversion: maps the freshly-allocated CL cons
representing a parsed cons-object to the text of the ;|…|; block
comment that preceded it in the source. Looked up by
EVAL-DEFUN-FORM / EVAL-SETQ-FORM via *current-form*. EQ-keyed
because we want pointer-identity on the cons; the table grows
once per file load and is not pruned (entries become unreachable
when the form cons is GCed; SBCL/CCL handle that for us via the
weak-reference semantics of an EQ hash with no other references).")

(defparameter *current-form* nil
  "Bound by AUTOLISP-EVAL's cons-dispatch to the form being
dispatched, so EVAL-DEFUN-FORM and EVAL-SETQ-FORM can recover
the parse-tree's preceding-doc via (gethash *current-form*
*preceding-docs*). nil during evaluation of self-evaluating
values, symbol lookups, and programmatically-constructed forms
that were never registered.")

(defun register-preceding-doc (cl-cons doc-text)
  "Record DOC-TEXT (a string) as the preceding-doc of CL-CONS.
Called from REGISTER-PRECEDING-DOC during the reader→runtime
conversion when a cons-object carried a non-nil preceding-doc."
  (when (and (consp cl-cons) doc-text)
    (setf (gethash cl-cons *preceding-docs*) doc-text)))

(defun current-form-preceding-doc ()
  "Return the doc string registered for the form currently being
dispatched by AUTOLISP-EVAL, or nil. Called by EVAL-DEFUN-FORM
and EVAL-SETQ-FORM (and only by them) at the moment they update
the binding-cell doc slot."
  (and *current-form* (gethash *current-form* *preceding-docs*)))

(defparameter *debug-error-snapshot-hook* nil
  "When non-nil (installed by the aldo debugger while a session is active), a
function of no arguments called from the AUTOLISP-RUNTIME-ERROR DEBUG-SNAPSHOT
slot's :INITFORM as each such condition is CREATED — at the error point, before
any unwinding — returning an opaque debugger snapshot of the live call stack
there. Lets the debugger show the real backtrace even when an inner HANDLER-CASE
(a builtin wrapper, LOAD's *error* handler, …) unwinds the shadow stack before
the session handler runs. NIL (the default) ⇒ no capture, no cost — the
dependency-inversion pattern of *INSTRUMENT-USUBR-HOOK* / *DEBUG-BREAK-HOOK*.")

(define-condition autolisp-runtime-error (error)
  ((code
    :initarg :code
    :reader autolisp-runtime-error-code)
   (message
    :initarg :message
    :reader autolisp-runtime-error-message)
   (details
    :initarg :details
    :initform nil
    :reader autolisp-runtime-error-details)
   ;; The ERRNO the error leaves, when it is the product's rather than the
   ;; code's (SETVAR: AutoCAD 22 / 87 / 20, BricsCAD 0 / 20 --
   ;; setvar-validation-as-measured). NIL: AUTOLISP-RUNTIME-ERROR-ERRNO
   ;; derives it from the code.
   (explicit-errno
    :initarg :errno
    :initform nil
    :reader autolisp-runtime-error-explicit-errno)
   (call-stack
    :initarg :call-stack
    :initform nil
    :reader autolisp-runtime-error-call-stack)
   ;; Debugger snapshot captured at SIGNAL time (the deepest, error point),
   ;; before any handler-case between the error and the debugger's session
   ;; handler unwinds the poll-point shadow stack. The slot's :INITFORM calls
   ;; *DEBUG-ERROR-SNAPSHOT-HOOK* — evaluated by MAKE-CONDITION at creation, in
   ;; the erroring dynamic context (an INITIALIZE-INSTANCE method on a condition
   ;; is undefined and SBCL does not run it, so the initform is the portable
   ;; capture point). NIL when no debug session installed the hook, so ordinary
   ;; runs and tests carry no cost. The debugger prefers this over the
   ;; live-but-unwound stack, so a function reached through APPLY / MAPCAR / LOAD /
   ;; vl-catch-all still shows a full backtrace
   ;; (aldo-no-frames-through-higher-order-builtins).
   (debug-snapshot
    :initarg :debug-snapshot
    :initform (and *debug-error-snapshot-hook*
                   (ignore-errors (funcall *debug-error-snapshot-hook*)))
    :accessor autolisp-runtime-error-debug-snapshot))
  (:report (lambda (condition stream)
             (format stream "~A" (autolisp-runtime-error-message condition)))))

(define-condition autolisp-termination (serious-condition)
  ((kind
    :initarg :kind
    :reader autolisp-termination-kind)
   ;; The process exit status carried by (quit [status]) / (exit
   ;; [status]). Defaults to 0 so the historical 0-arg (quit)/(exit)
   ;; keep exiting with success; a script sets it explicitly, or lets
   ;; it fall through to the session's stored autolisp-status.
   (status
    :initarg :status
    :initform 0
    :reader autolisp-termination-status))
  (:report (lambda (condition stream)
             (format stream "AutoLISP termination requested: ~A"
                     (autolisp-termination-kind condition)))))

(define-condition autolisp-namespace-exit (serious-condition)
  ((kind
    :initarg :kind
    :reader autolisp-namespace-exit-kind)
   (value
    :initarg :value
    :reader autolisp-namespace-exit-value))
  (:report (lambda (condition stream)
             (format stream "AutoLISP namespace exit ~A: ~S"
                     (autolisp-namespace-exit-kind condition)
                     (autolisp-namespace-exit-value condition)))))

;;; --- The host condition taxonomy (D1 §15; pjb, 2026-09-28) --------------
;;;
;;; ONE superclass, FOUR subclasses, so a handler can catch every host failure
;;; (HOST-ERROR) or one reason for it. Each subclass keeps the CODE keyword the
;;; runtime error already carries: every existing handler that tests
;;; (autolisp-runtime-error-code c) against :host-not-supported keeps working.
;;; The class is chosen FROM the code, in AUTOLISP-RUNTIME-ERROR-CLASS-FOR-CODE,
;;; so every raiser that already passes one of these codes -- and there are well
;;; over a hundred -- signals the right class without being touched.

(define-condition host-error (autolisp-runtime-error) ()
  (:documentation "Any failure of a host operation. Never signalled itself:
only its four subclasses are. Catch it to handle every host failure at once."))

(define-condition operation-not-supported-by-this-host (host-error) ()
  (:documentation "Code :HOST-NOT-SUPPORTED. The host implements nothing of
the kind -- a DESIGN BOUNDARY (nihil asked for an entity)."))

(define-condition unavailable-in-headless-context (host-error) ()
  (:documentation "Code :HOST-UNAVAILABLE-HEADLESS. The host has the
subsystem, but the operation needs a display or a pointer this configuration
lacks -- a DESIGN BOUNDARY (cador asked for an interactive pick)."))

(define-condition operation-not-yet-implemented (host-error) ()
  (:documentation "Code :HOST-NOT-YET-IMPLEMENTED. A real GAP the host
intends to fill; a probe marks it pending, not failing."))

(define-condition backend-error (host-error) ()
  (:documentation "Code :HOST-BACKEND-ERROR. The backend was asked correctly
and refused or failed -- the remote CAD said no, a DWG failed to parse."))

(defun autolisp-runtime-error-class-for-code (code)
  "The condition class a runtime error with CODE is signalled as."
  (case code
    (:host-not-supported        'operation-not-supported-by-this-host)
    (:host-unavailable-headless 'unavailable-in-headless-context)
    (:host-not-yet-implemented  'operation-not-yet-implemented)
    (:host-backend-error        'backend-error)
    (t                          'autolisp-runtime-error)))

(defun signal-autolisp-runtime-error (code control-string &rest arguments)
  (error (autolisp-runtime-error-class-for-code code)
         :code code
         :message (apply #'format nil control-string arguments)
         :details arguments
         :call-stack (current-autolisp-call-stack)))

(defvar *entmake-failure-reason* nil
  "Why the host's last ENTMAKE / ENTMAKEX refused its data -- :NO-TYPE,
:UNKNOWN-TYPE, :MISSING-GROUP, or NIL for another reason -- so the builtin
leaves the product's ERRNO (AutoCAD 30 / 36 / 47, BricsCAD 0; sunset campaign
B9). Set by the host before it returns NIL.")

(defun signal-autolisp-runtime-error-errno (errno code control-string &rest arguments)
  "SIGNAL-AUTOLISP-RUNTIME-ERROR, the error leaving ERRNO (an integer) rather
than the one its CODE maps to."
  (error (autolisp-runtime-error-class-for-code code)
         :code code
         :errno errno
         :message (apply #'format nil control-string arguments)
         :details arguments
         :call-stack (current-autolisp-call-stack)))

(defvar *autolisp-true-symbol* nil
  "The interned T symbol, remembered.

AutoLISP truth is a SYMBOL, so every predicate, every relational operator
and every AND / OR has to produce it -- and producing it meant hashing the
string \"T\" in the symbol table, on every one of those. It showed up in a
profile of compiled arithmetic as FIND-AUTOLISP-SYMBOL plus STRING=*,
about 4%, for a value that never changes.

It CAN change, exactly once and in exactly one way: RESET-AUTOLISP-SYMBOL-
TABLE clears the table, after which the old T is no longer the table\'s T
and anything comparing with EQ would quietly stop matching. That function
clears this too, which is the whole invalidation story -- nothing else
removes an entry from the symbol table, interning only ever adds.")

(declaim (inline autolisp-true-symbol))
(defun autolisp-true-symbol ()
  "The interned T symbol: AutoLISP truth. Cached; see *AUTOLISP-TRUE-SYMBOL*."
  (or *autolisp-true-symbol*
      ;; The one place that must NOT go through this function.
      (setf *autolisp-true-symbol* (intern-autolisp-symbol "T"))))

(defun reset-autolisp-symbol-table ()
  (clrhash clautolisp.autolisp-runtime.internal::*autolisp-symbol-table*)
  ;; The cached T belonged to the table just cleared. Keeping it would
  ;; hand out a symbol that is no longer the one INTERN-AUTOLISP-SYMBOL
  ;; returns, and every EQ against truth would start failing -- in tests
  ;; only, which is the worst place for it to be subtle.
  (setf *autolisp-true-symbol* nil)
  (reset-default-evaluation-context))

(defun default-evaluation-context ()
  clautolisp.autolisp-runtime.internal::*default-evaluation-context*)

(defun current-evaluation-context ()
  (or clautolisp.autolisp-runtime.internal::*active-evaluation-context*
      (default-evaluation-context)))

(defun set-default-evaluation-context (context)
  (setf clautolisp.autolisp-runtime.internal::*default-evaluation-context* context))

(defun reset-default-evaluation-context ()
  (let* ((document (clautolisp.autolisp-runtime.internal::make-document-namespace
                    :name "DEFAULT"))
         (session (clautolisp.autolisp-runtime.internal::make-runtime-session
                   :current-document document))
         (context (clautolisp.autolisp-runtime.internal::make-evaluation-context
                   :session session
                   :current-document document
                   :current-namespace document
                   :dynamic-frame nil)))
    (setf clautolisp.autolisp-runtime.internal::*default-document-namespace* document
          clautolisp.autolisp-runtime.internal::*default-runtime-session* session
          clautolisp.autolisp-runtime.internal::*default-evaluation-context* context)
    context))

(defun normalize-directory-path (path)
  (namestring (uiop:ensure-directory-pathname (pathname path))))

(defun autolisp-current-directory ()
  clautolisp.autolisp-runtime.internal::*autolisp-current-directory*)

(defun set-autolisp-current-directory (path)
  (setf clautolisp.autolisp-runtime.internal::*autolisp-current-directory*
        (normalize-directory-path path)))

(defun autolisp-support-paths ()
  (copy-list clautolisp.autolisp-runtime.internal::*autolisp-support-paths*))

(defun set-autolisp-support-paths (paths)
  (setf clautolisp.autolisp-runtime.internal::*autolisp-support-paths*
        (mapcar #'normalize-directory-path paths)))

(defun autolisp-support-path-string ()
  "The support path as the vendors show it -- Preferences.Files.SupportPath
and (getenv \"ACAD\") -- the directories joined with \";\", without their
trailing separator."
  (format nil "~{~A~^;~}"
          (mapcar (lambda (directory)
                    (let ((end (length directory)))
                      (if (and (> end 1) (find (char directory (1- end)) "/\\"))
                          (subseq directory 0 (1- end))
                          directory)))
                  (autolisp-support-paths))))

(defun set-autolisp-support-path-string (string)
  "Set the support path from the vendors' \";\"-separated STRING (empty
entries ignored)."
  (set-autolisp-support-paths
   (loop for start = 0 then (1+ end)
         for end = (or (position #\; string :start start) (length string))
         for entry = (string-trim " " (subseq string start end))
         unless (string= entry "") collect entry
         while (< end (length string)))))

(defun autolisp-trusted-paths ()
  (copy-list clautolisp.autolisp-runtime.internal::*autolisp-trusted-paths*))

(defun set-autolisp-trusted-paths (paths)
  (setf clautolisp.autolisp-runtime.internal::*autolisp-trusted-paths*
        (mapcar #'normalize-directory-path paths)))

(defun autolisp-trusted-init-files ()
  "The list of absolute init-file namestrings trusted by exact path
(see *AUTOLISP-TRUSTED-INIT-FILES*)."
  (copy-list clautolisp.autolisp-runtime.internal::*autolisp-trusted-init-files*))

(defun set-autolisp-trusted-init-files (paths)
  "Register PATHS (pathnames or namestrings) as the trusted init files.
Stored as namestrings; nil / blank entries are dropped. Called by the
launch wiring after resolving the user init files (empty under
--no-init)."
  (setf clautolisp.autolisp-runtime.internal::*autolisp-trusted-init-files*
        (loop for p in paths
              for s = (and p (namestring p))
              when (and s (plusp (length s))) collect s)))

(defun find-autolisp-symbol (name)
  (gethash name clautolisp.autolisp-runtime.internal::*autolisp-symbol-table*))

(defun intern-autolisp-symbol (name &key original-name)
  (or (find-autolisp-symbol name)
      (setf (gethash name clautolisp.autolisp-runtime.internal::*autolisp-symbol-table*)
            (clautolisp.autolisp-runtime.internal::make-autolisp-symbol
             :name name
             :original-name original-name))))

(defun make-document-namespace (&key (name "DOCUMENT"))
  (clautolisp.autolisp-runtime.internal::make-document-namespace :name name))

(defun document-namespace-name (namespace)
  (clautolisp.autolisp-runtime.internal::document-namespace-name namespace))

(defun make-blackboard-namespace (&key (name "BLACKBOARD"))
  (clautolisp.autolisp-runtime.internal::make-blackboard-namespace :name name))

(defun blackboard-namespace-name (namespace)
  (clautolisp.autolisp-runtime.internal::blackboard-namespace-name namespace))

(defun make-separate-vlx-namespace (&key (name "VLX"))
  (clautolisp.autolisp-runtime.internal::make-separate-vlx-namespace :name name))

(defun separate-vlx-namespace-name (namespace)
  (clautolisp.autolisp-runtime.internal::separate-vlx-namespace-name namespace))

(defparameter *default-runtime-host* nil
  "Process-wide fallback host backend for fresh runtime sessions.
The autolisp-host module installs the NullHost singleton here when
loaded; downstream callers (the CLI, cador-aware tests, etc.)
may rebind it to switch the default backend. Sessions whose `:host`
keyword argument is not supplied inherit this value.")

(defun make-runtime-session (&key current-document dialect host)
  (let* ((document (or current-document
                       (make-document-namespace :name "DOCUMENT")))
         (chosen-dialect
          (or dialect
              (clautolisp.autolisp-reader:autolisp-dialect-strict)))
         (chosen-host (or host *default-runtime-host*)))
    (let ((session (clautolisp.autolisp-runtime.internal::make-runtime-session
                    :current-document document
                    :dialect chosen-dialect
                    :host chosen-host)))
      (setf (gethash (document-namespace-name document)
                     (clautolisp.autolisp-runtime.internal::runtime-session-document-namespaces
                      session))
            document)
      ;; Phase 14a back-pointer for event-channel resolution.
      (setf (clautolisp.autolisp-runtime.internal::document-namespace-session
             document)
            session)
      session)))

(defun runtime-session-host (session)
  "Return the HAL backend SESSION was instantiated with, or
*default-runtime-host* if the session's slot is nil."
  (or (clautolisp.autolisp-runtime.internal::runtime-session-host session)
      *default-runtime-host*))

(defun set-runtime-session-host (session host)
  "Replace SESSION's HAL backend. Used by tools that swap the
backend mid-session (e.g. switching from cador to LiveHost
within a single run)."
  (setf (clautolisp.autolisp-runtime.internal::runtime-session-host session)
        host))

(defun current-evaluation-host (&optional (context (current-evaluation-context)))
  "Return the active HAL backend for CONTEXT, falling back to
*default-runtime-host* when no session is in scope."
  (or (and context
           (clautolisp.autolisp-runtime.internal::evaluation-context-session context)
           (runtime-session-host
            (clautolisp.autolisp-runtime.internal::evaluation-context-session context)))
      *default-runtime-host*))

(defun runtime-session-default-source-encoding (session)
  "Return SESSION's user-configured source-file encoding override
(a keyword such as :UTF-8 / :ISO-8859-1 / :WINDOWS-1252), or NIL
when no override was set. Honoured by AUTOLISP-LOAD-FILE-IN-CONTEXT
for loads without an explicit :external-format. Set by the CLI's
`-e ENC' flag."
  (clautolisp.autolisp-runtime.internal::runtime-session-default-source-encoding
   session))

(defun set-runtime-session-default-source-encoding (session encoding)
  "Install ENCODING (a keyword or NIL) as SESSION's source-file
encoding override. See RUNTIME-SESSION-DEFAULT-SOURCE-ENCODING for
how it's consumed."
  (setf (clautolisp.autolisp-runtime.internal::runtime-session-default-source-encoding
         session)
        encoding))

(defun set-default-source-encoding (context encoding)
  "Convenience setter for callers holding an EVALUATION-CONTEXT
(the shape the runtime exposes outside its session struct). Installs
ENCODING on the context's underlying session."
  (let ((session (clautolisp.autolisp-runtime.internal::evaluation-context-session
                  context)))
    (when session
      (set-runtime-session-default-source-encoding session encoding))))

;;; --- POSIX locale probe --------------------------------------------
;;;
;;; The CLI's `-e ENC' is one way to set the session's source-file
;;; encoding override. The other — implicit and very common — is the
;;; POSIX locale: a host with LC_CTYPE=en_US.UTF-8 (or LC_ALL, or
;;; LANG) is telling every program "treat byte streams as UTF-8 by
;;; default." We honour the same convention so the user doesn't have
;;; to spell `-e utf-8' explicitly on a UTF-8 host.
;;;
;;; Precedence (POSIX, see also issues/open/lc-environment.txt):
;;;   LC_ALL  →  LC_CTYPE  →  LANG  →  C
;;;
;;; The OTHER LC_* categories (LC_COLLATE, LC_TIME, LC_NUMERIC, …)
;;; are intentionally NOT consulted for source-file encoding: they
;;; govern strings comparison, dates, decimal separators, etc., not
;;; byte-stream interpretation. Using them for file encoding would be
;;; misuse of the standard. If the runtime ever localises error
;;; messages or honours decimal separators via locale, *those*
;;; features will consult their own LC_MESSAGES / LC_NUMERIC.

;;; --- host-divergent encoding spellings ------------------------------
;;;
;;; An encoding whose two hosts register it under different names is a
;;; host artefact leaking into the language, exactly like the missing
;;; CP-1252 codec that motivated the reader's single-octet fallback —
;;; except that this one cannot be fixed by supplying a codec, because
;;; the name never reaches a codec at all.
;;;
;;; Mac Roman is the case in point (macroman-encoding-name.issue):
;;;
;;;   spelling      SBCL 2.6   CCL 1.13   babel
;;;   MAC-ROMAN       yes        yes        NO
;;;   MACINTOSH       yes        yes        NO
;;;   MACROMAN        NO         yes        NO
;;;
;;; and babel ships no Mac Roman table at all, so the single-octet
;;; fallback in autolisp-reader has nothing to build from — the only
;;; repair available is to hand the host a spelling it knows. Both
;;; hosts know MAC-ROMAN, so that is the keyword every spelling
;;; resolves to.
;;;
;;; This matters beyond typo tolerance: BricsCAD/macOS reports
;;; (getvar "SYSCODEPAGE") as "MAC_ROMAN", so `(setq
;;; *AUTOLISP-FILE-ENCODING* (getvar "SYSCODEPAGE"))' — the obvious
;;; thing for user code to write — used to resolve to :MACROMAN and
;;; fail on an SBCL build while working on a CCL one.

(defparameter *encoding-spelling-aliases*
  '(("MAC-ROMAN" :mac-roman "MACROMAN" "MACINTOSH" "XMACROMAN" "CP10000"))
  "Encodings whose spelling differs across the hosts clautolisp supports.

Each row is (CANONICAL-NAME KEYWORD SQUEEZED-SPELLING …): CANONICAL-NAME
is what the CLI publishes in *AUTOLISP-{FILE,TERMINAL}-ENCODING*, KEYWORD
is the external-format designator both SBCL and CCL accept, and the
trailing strings are the accepted spellings in SQUEEZE-ENCODING-NAME form
\(upper-cased, with dashes / underscores / spaces removed), so
\"mac_roman\", \"Mac-Roman\" and \"MACROMAN\" all match one entry.

This table is deliberately NOT the general encoding-alias registry — the
mandatory four live in CLAUTOLISP.AUTOLISP-CLI:*ENCODING-ALIASES*. It
holds only the names where the hosts disagree with each other, and it is
consulted by every path that turns a user-supplied encoding name into a
keyword: LOAD's positional argument, OPEN's third argument, and the
CLI's -e / -E options.")

(defun squeeze-encoding-name (name)
  "Fold NAME to the comparison form used by *ENCODING-SPELLING-ALIASES*:
upper case, with dashes, underscores and spaces removed."
  (remove-if (lambda (character)
               (member character '(#\- #\_ #\Space) :test #'char=))
             (string-upcase name)))

(defun resolve-encoding-spelling-alias (name)
  "When NAME is one of the host-divergent spellings, return (values
CANONICAL-NAME KEYWORD); otherwise (values NIL NIL). NAME is matched
case-insensitively and independently of dashes / underscores / spaces."
  (when (and name (plusp (length name)))
    (let ((squeezed (squeeze-encoding-name name)))
      (loop for (canonical keyword . spellings) in *encoding-spelling-aliases*
            when (member squeezed spellings :test #'string=)
              return (values canonical keyword)
            finally (return (values nil nil))))))

(defparameter +line-ending-suffixes+
  '(("-unix" . :lf) ("-lf" . :lf)
    ("-dos" . :crlf) ("-crlf" . :crlf)
    ("-mac" . :cr) ("-cr" . :cr))
  "The suffixes that force a line-ending convention onto an encoding name
\(\"UTF-8-dos\"), and the :NEWLINE convention each names
\(deferred-windows-text-files-crlf).")

(defun split-line-ending-suffix (name)
  "(values BASE NEWLINE) when the encoding name NAME ends with a line-ending
suffix (-unix -lf -dos -crlf -mac -cr, any case): NAME without it, and the
convention (:LF :CRLF :CR). Otherwise (values NAME NIL)."
  (loop for (suffix . newline) in +line-ending-suffixes+
        for start = (- (length name) (length suffix))
        when (and (plusp start) (string-equal suffix name :start2 start))
          do (return-from split-line-ending-suffix
               (values (subseq name 0 start) newline)))
  (values name nil))

(defun parse-locale-encoding-string (s)
  "Map an encoding suffix (\"UTF-8\", \"utf8\", \"ISO-8859-1\",
\"latin1\", \"cp1252\", …) to a Lisp external-format keyword, or
return NIL when nothing recognisable comes through. Used by
LOCALE-DEFAULT-SOURCE-ENCODING.

A line-ending suffix (\"UTF-8-dos\", SPLIT-LINE-ENDING-SUFFIX) makes it the
compound designator (BASE :NEWLINE CONVENTION)."
  (multiple-value-bind (base newline) (if (stringp s) (split-line-ending-suffix s) s)
    (when newline
      (let ((format (parse-locale-encoding-string base)))
        (return-from parse-locale-encoding-string
          (and format (list format :newline newline))))))
  (cond
    ((null s) nil)
    ((zerop (length s)) nil)
    ((or (string-equal s "utf-8") (string-equal s "utf8"))      :utf-8)
    ;; "UTF-8-BOM" (OPEN's and VLE-FILE-ENCODING's spelling) is UTF-8:
    ;; the reader skips the mark (encoding-utf-8-bom-name-and-cl-error-leaks;
    ;; it was "Undefined external-format: :UTF-8-BOM" on LOAD).
    ((string= (squeeze-encoding-name s) "UTF8BOM")              :utf-8)
    ((or (string-equal s "iso-8859-1") (string-equal s "iso88591")
         (string-equal s "latin-1")    (string-equal s "latin1"))
                                                                :iso-8859-1)
    ((or (string-equal s "windows-1252") (string-equal s "cp1252"))
                                                                :windows-1252)
    ((or (string-equal s "ascii") (string-equal s "us-ascii"))  :ascii)
    (t
     ;; A name the hosts spell differently resolves to the spelling
     ;; they both accept; anything else passes through as an
     ;; upper-cased keyword — the underlying Lisp's OPEN will surface
     ;; a clear error if it can't honour it.
     (or (nth-value 1 (resolve-encoding-spelling-alias s))
         (intern (string-upcase s) :keyword)))))

(defun parse-posix-locale (value)
  "Extract the encoding suffix of a POSIX locale string such as
\"en_US.UTF-8\", \"fr_FR.ISO-8859-1@euro\", or just \"C\".
Returns the parsed external-format keyword (via
PARSE-LOCALE-ENCODING-STRING) or NIL when no encoding portion is
present. Strips a trailing `@modifier' segment."
  (when (and value (plusp (length value)))
    (let ((dot (position #\. value)))
      (when dot
        (let* ((tail (subseq value (1+ dot)))
               (at   (position #\@ tail))
               (raw  (if at (subseq tail 0 at) tail)))
          (parse-locale-encoding-string raw))))))

(defun locale-default-source-encoding ()
  "Resolve the host's default source-file encoding from the POSIX
locale environment.

Probes (encoding.issue order — LANG before LC_CTYPE):
  1. LC_ALL    — global override.
  2. LANG      — user-visible language + encoding selector.
  3. LC_CTYPE  — character classification category, last-resort
                 because users rarely set it explicitly while LANG
                 is the conventional knob shells expose.

The user-facing order intentionally deviates from POSIX's
LC_ALL > LC_CTYPE > LANG. Most distributions set LANG and leave
LC_CTYPE unset, so probing LANG first gives the user-observable
encoding the higher priority.

Returns a keyword (e.g. :UTF-8) or NIL when nothing is set or
the resolved locale carries no encoding suffix (the `C' / `POSIX'
case)."
  (or (parse-posix-locale (uiop:getenv "LC_ALL"))
      (parse-posix-locale (uiop:getenv "LANG"))
      (parse-posix-locale (uiop:getenv "LC_CTYPE"))))

(defun runtime-session-dialect (session)
  "Return the dialect descriptor SESSION was instantiated with."
  (clautolisp.autolisp-runtime.internal::runtime-session-dialect session))

(defun set-runtime-session-dialect (session dialect)
  "Replace SESSION's dialect descriptor. Useful for tools that switch
profiles between subordinate evaluations within a single session."
  (setf (clautolisp.autolisp-runtime.internal::runtime-session-dialect session)
        dialect))

(defun %autolisp-dialect-from-variable (context)
  "If the AutoLISP variable *AUTOLISP-DIALECT* is bound in CONTEXT to a
symbol (or string) naming a known dialect, return that dialect
descriptor; otherwise NIL. This lets `(setq *AUTOLISP-DIALECT* 'lax)`
change the active dialect dynamically at runtime
(alfe-clautolisp-dialect.issue point 5). Heavily guarded: any failure
(symbol table not ready, odd value, unknown name) yields NIL so the
caller falls back to the session dialect."
  (ignore-errors
   (let ((sym (find-autolisp-symbol "*AUTOLISP-DIALECT*")))
     (when sym
       (multiple-value-bind (value boundp) (lookup-variable sym context)
         (when (and boundp value)
           (let ((name (typecase value
                         (string value)
                         (t (ignore-errors (autolisp-symbol-name value))))))
             (when (and name (or (stringp name) (symbolp name)))
               (clautolisp.autolisp-reader:find-autolisp-dialect name)))))))))

(defun current-evaluation-dialect (&optional (context (current-evaluation-context)))
  "Return the active dialect. Precedence: the runtime *AUTOLISP-DIALECT*
variable (when it names a known dialect) over CONTEXT's session
dialect over the strict default. The variable override makes
`(setq *AUTOLISP-DIALECT* 'lax)` take effect immediately for every
subsequent dialect-sensitive operation."
  (or (and context (%autolisp-dialect-from-variable context))
      (and context
           (clautolisp.autolisp-runtime.internal::evaluation-context-session context)
           (clautolisp.autolisp-runtime.internal::runtime-session-dialect
            (clautolisp.autolisp-runtime.internal::evaluation-context-session context)))
      (clautolisp.autolisp-reader:autolisp-dialect-strict)))

(defun current-integer-bits (&optional (context (current-evaluation-context)))
  "The integer width of the active dialect: 64 under BricsCAD (x64), 32
otherwise (deferred-bricscad-64-bit-integers). The runtime REPRESENTS any
(signed-byte 64) as an INT under every dialect; this width only decides what
the reader and the arithmetic PRODUCE, so a 32-bit dialect never makes one."
  (let ((dialect (ignore-errors (current-evaluation-dialect context))))
    (if dialect
        (clautolisp.autolisp-reader:autolisp-dialect-integer-bits dialect)
        32)))

;;; Every read whose options leave INTEGER-BITS unset -- READ, LOAD, the
;;; CLI's entry file -- reads integer literals at the active dialect's width.
(clautolisp.autolisp-reader:install-reader-integer-bits-resolver
 (lambda () (current-integer-bits)))

;;; ... and reads string literals the way the active dialect's product does
;;; (a NUL made by an escape, a bare \u escape).
(clautolisp.autolisp-reader:install-reader-dialect-resolver
 (lambda () (ignore-errors (current-evaluation-dialect))))

(defun current-evaluation-dialect-name (&optional (context (current-evaluation-context)))
  "The keyword name of the active dialect (:strict, :autocad-2026,
:bricscad-v26, :clautolisp, :lax, ...), or NIL when it cannot be
resolved. A thin convenience over CURRENT-EVALUATION-DIALECT +
CLAUTOLISP.AUTOLISP-READER:AUTOLISP-DIALECT-NAME, so callers that only
depend on the runtime (e.g. the mock host's ENTMAKE adapter, for the
divergence-D1 R13+ marker policy) need not reach into the reader."
  (let ((dialect (ignore-errors (current-evaluation-dialect context))))
    (and dialect (clautolisp.autolisp-reader:autolisp-dialect-name dialect))))

(defun runtime-session-current-document (session)
  (clautolisp.autolisp-runtime.internal::runtime-session-current-document session))

(defun runtime-session-blackboard-namespace (session)
  (clautolisp.autolisp-runtime.internal::runtime-session-blackboard-namespace session))

(defun runtime-session-errno (session)
  (clautolisp.autolisp-runtime.internal::runtime-session-errno session))

(defun runtime-session-exit-status (session)
  (clautolisp.autolisp-runtime.internal::runtime-session-exit-status session))

(defun find-runtime-session-document (session name)
  (gethash name
           (clautolisp.autolisp-runtime.internal::runtime-session-document-namespaces
            session)))

(defun find-runtime-session-vlx-namespace (session name)
  (gethash name
           (clautolisp.autolisp-runtime.internal::runtime-session-separate-vlx-namespaces
            session)))

(defun copy-value-cell-between-namespaces (source target symbol)
  (let ((source-cell (namespace-binding-cell source symbol :createp nil)))
    (when (and source-cell (binding-cell-bound-p source-cell))
      (let ((target-cell (namespace-binding-cell target symbol)))
        (setf (clautolisp.autolisp-runtime.internal::binding-cell-value target-cell)
              (binding-cell-value source-cell)
              (clautolisp.autolisp-runtime.internal::binding-cell-bound-p target-cell)
              t)))))

(defun register-runtime-session-document (session document &key (copy-propagated-p t))
  (unless (typep document 'document-namespace)
    (signal-autolisp-runtime-error
     :invalid-document
     "Expected a document namespace, got ~S."
     document))
  (setf (gethash (document-namespace-name document)
                 (clautolisp.autolisp-runtime.internal::runtime-session-document-namespaces
                  session))
        document)
  (when copy-propagated-p
    (maphash (lambda (symbol marker)
               (declare (ignore marker))
               (copy-value-cell-between-namespaces
                (runtime-session-current-document session)
                document
                symbol))
             (clautolisp.autolisp-runtime.internal::runtime-session-propagated-symbols
              session)))
  document)

(defun register-runtime-session-vlx-namespace (session namespace)
  (unless (typep namespace 'separate-vlx-namespace)
    (signal-autolisp-runtime-error
     :invalid-namespace
     "Expected a separate VLX namespace, got ~S."
     namespace))
  (setf (gethash (separate-vlx-namespace-name namespace)
                 (clautolisp.autolisp-runtime.internal::runtime-session-separate-vlx-namespaces
                  session))
        namespace)
  namespace)

(defparameter *document-activation-hook* nil
  "NIL, or a function (SESSION DOCUMENT) called by
SET-RUNTIME-SESSION-CURRENT-DOCUMENT after it flips the runtime's current
document, so a host layer can activate the matching host document in
lock-step (cador-2). Dependency inversion — the runtime must not name
clautolisp.cador — mirroring *DEFAULT-RUNTIME-HOST* / the debug hooks: the
cador/driver layer installs it. NIL (the default) is a no-op, so
single-document and host-less sessions are unaffected. Called through
IGNORE-ERRORS so a host that refuses activation cannot break the runtime
document switch (current == active in cador; the host follows, it does not
veto).")

(defun set-runtime-session-current-document (session document)
  (unless (typep document 'document-namespace)
    (signal-autolisp-runtime-error
     :invalid-document
     "Expected a document namespace, got ~S."
     document))
  (register-runtime-session-document session document :copy-propagated-p t)
  (setf (clautolisp.autolisp-runtime.internal::runtime-session-current-document session)
        document)
  (when *document-activation-hook*
    (ignore-errors (funcall *document-activation-hook* session document)))
  document)

(defun runtime-session-document-for-host-key (session key)
  "SESSION's document namespace linked to host document KEY -- one per open
host document, as each AutoCAD drawing has its own LISP namespace -- created
(and registered, the vl-propagate'd values copied in) on first need."
  (or (loop for namespace being the hash-values
              of (clautolisp.autolisp-runtime.internal::runtime-session-document-namespaces
                  session)
            when (equal key (clautolisp.autolisp-runtime.internal::document-namespace-host-document-key
                             namespace))
              return namespace)
      (let ((namespace (make-document-namespace :name key)))
        (setf (clautolisp.autolisp-runtime.internal::document-namespace-host-document-key
               namespace)
              key)
        (%seed-document-namespace session namespace)
        (register-runtime-session-document session namespace :copy-propagated-p t)
        (values namespace t))))

(defparameter *document-namespace-created-hook* nil
  "NIL, or a function (CONTEXT) called when APPLY-PENDING-DOCUMENT-SWITCH has
just switched CONTEXT into a NEW document namespace: the builtins install the
per-document startup chain here (acaddoc.lsp / on_doc_load.lsp, the
VL-LOAD-ALL files, S::STARTUP), as AutoCAD runs it for each drawing opened.")

(defun runtime-session-pending-loads (session)
  (clautolisp.autolisp-runtime.internal::runtime-session-pending-loads session))

(defun add-runtime-session-pending-load (session path)
  (setf (clautolisp.autolisp-runtime.internal::runtime-session-pending-loads session)
        (append (clautolisp.autolisp-runtime.internal::runtime-session-pending-loads session)
                (list path))))

(defun %application-setting-symbol-p (symbol)
  (let ((name (ignore-errors (autolisp-symbol-name symbol))))
    (and (stringp name)
         (or (and (> (length name) 10) (string-equal "*AUTOLISP-" name :end2 10))
             (and (> (length name) 12) (string-equal "*CLAUTOLISP-" name :end2 12))))))

(defun %seed-document-namespace (session namespace)
  "Give a new document NAMESPACE what every drawing starts with: the
session's system symbols' bindings (builtins and predefined variables),
copied from the current document; or, with no snapshot taken, every
builtin (SUBR) binding of the current document."
  (let* ((source (runtime-session-current-document session))
         (table (and source (namespace-bindings-table source)))
         (system (clautolisp.autolisp-runtime.internal::runtime-session-system-symbols session)))
    (when table
      (maphash (lambda (symbol cell)
                 (when (and (binding-cell-bound-p cell)
                            (or (if system
                                    (gethash symbol system)
                                    (typep (binding-cell-value cell)
                                           'clautolisp.autolisp-runtime.internal::autolisp-subr))
                                ;; clautolisp's own application settings --
                                ;; *AUTOLISP-DIALECT*, the encodings ... --
                                ;; whatever their current value.
                                (%application-setting-symbol-p symbol)))
                   (copy-value-cell-between-namespaces source namespace symbol)))
               table))))

(defun link-runtime-session-current-document (session key)
  "Link SESSION's current document namespace to host document KEY (the
startup drawing), unless it is already linked to a document."
  (let ((namespace (runtime-session-current-document session)))
    (when (and namespace
               (null (clautolisp.autolisp-runtime.internal::document-namespace-host-document-key
                      namespace)))
      (setf (clautolisp.autolisp-runtime.internal::document-namespace-host-document-key
             namespace)
            key)
      ;; Registered, so RUNTIME-SESSION-DOCUMENT-FOR-HOST-KEY finds it again
      ;; when the session comes back to the startup drawing.
      (register-runtime-session-document session namespace :copy-propagated-p nil)
      ;; Linking happens at setup, before user code: what is bound now is
      ;; the system's, which every later document starts with.
      (unless (clautolisp.autolisp-runtime.internal::runtime-session-system-symbols session)
        (let ((system (make-hash-table :test #'eq)))
          (maphash (lambda (symbol cell)
                     (when (binding-cell-bound-p cell)
                       (setf (gethash symbol system) t)))
                   (namespace-bindings-table namespace))
          (setf (clautolisp.autolisp-runtime.internal::runtime-session-system-symbols session)
                system))))
    namespace))

(defun forget-runtime-session-document-for-host-key (session key)
  "Drop SESSION's namespace of the closed host document KEY (its variables and
functions go with it). Returns T when one was dropped."
  (let ((table (clautolisp.autolisp-runtime.internal::runtime-session-document-namespaces
                session)))
    (loop for name being the hash-keys of table using (hash-value namespace)
          when (equal key (clautolisp.autolisp-runtime.internal::document-namespace-host-document-key
                           namespace))
            do (remhash name table)
               (return t))))

(defun request-runtime-document-switch (session key)
  "Ask SESSION to make host document KEY current at the next top-level read
(APPLY-PENDING-DOCUMENT-SWITCH): the form running now completes in its own
document, as in AutoCAD."
  (setf (clautolisp.autolisp-runtime.internal::runtime-session-pending-document-key session)
        key))

(defun runtime-session-pending-document-key (session)
  (clautolisp.autolisp-runtime.internal::runtime-session-pending-document-key session))

(defun apply-pending-document-switch (&optional (context (current-evaluation-context)))
  "At a top-level read: if a document switch is pending, make that document
the session's current document (the host's active drawing follows through
*DOCUMENT-ACTIVATION-HOOK*) and CONTEXT's namespace. Returns the namespace
switched to, or NIL."
  (let* ((session (and context (evaluation-context-session context)))
         (key (and session (runtime-session-pending-document-key session))))
    (when key
      (setf (clautolisp.autolisp-runtime.internal::runtime-session-pending-document-key session)
            nil)
      (multiple-value-bind (namespace new-p) (runtime-session-document-for-host-key session key)
        (set-runtime-session-current-document session namespace)
        (setf (clautolisp.autolisp-runtime.internal::evaluation-context-current-document context)
              namespace
              (clautolisp.autolisp-runtime.internal::evaluation-context-current-namespace context)
              namespace)
        (when (and new-p *document-namespace-created-hook*)
          (funcall *document-namespace-created-hook* context))
        namespace))))

(defun autolisp-errno (&optional (context (current-evaluation-context)))
  (runtime-session-errno (evaluation-context-session context)))

(defun set-autolisp-errno (value &optional (context (current-evaluation-context)))
  (setf (clautolisp.autolisp-runtime.internal::runtime-session-errno
         (evaluation-context-session context))
        value))

(defun set-autolisp-errno-for-error (value &optional (context (current-evaluation-context)))
  "Set ERRNO to VALUE for an AutoLISP error that is being caught or handled,
unless the dialect's product is BricsCAD, which leaves ERRNO as it was: on
V25.2 and V27.1 Windows ERRNO stayed 0 after every error VL-CATCH-ALL-APPLY
caught -- argument types, (/ 1 0), (exit), (error \"x\"), an undefined
function (errno-eol-probe.lsp section G, 2026-12-14)."
  (unless (eq :bricscad
              (ignore-errors
               (clautolisp.autolisp-reader:autolisp-dialect-product
                (current-evaluation-dialect context))))
    (set-autolisp-errno value context)))

(defun autolisp-exit-status (&optional (context (current-evaluation-context)))
  "Read the pending clautolisp exit status (the value last stored by
(autolisp-set-status …); 0 when never set)."
  (runtime-session-exit-status (evaluation-context-session context)))

(defun set-autolisp-exit-status (value &optional (context (current-evaluation-context)))
  "Store VALUE (an integer) as the pending clautolisp exit status on
CONTEXT's session. Returns VALUE."
  (setf (clautolisp.autolisp-runtime.internal::runtime-session-exit-status
         (evaluation-context-session context))
        value))

(defun autolisp-runtime-error-errno (condition)
  (let ((code (autolisp-runtime-error-code condition)))
    (cond
      ((autolisp-runtime-error-explicit-errno condition))
      ((eq code :unbound-variable)
       2)
      ((eq code :undefined-function)
       3)
      ((or (eq code :builtin-file-error)
           (eq code :load-file-not-found)
           (eq code :unsupported-load-file-type)
           (eq code :load-untrusted-file)
           (eq code :open-untrusted-file)
           (eq code :autoload-definition-missing)
           (eq code :invalid-open-mode)
           (eq code :invalid-external-format)
           (eq code :invalid-file-argument)
           (eq code :invalid-directory-argument)
           (eq code :invalid-directory-selector)
           (eq code :closed-file-descriptor))
       5)
      ((or (eq code :host-error)
           (eq code :subr-call-host-error)
           (eq code :builtin-error))
       6)
      ;; XDSIZE's documented failures (Error Codes Reference 48-50).
      ((eq code :xdata-unrecognized-type)
       48)
      ((eq code :xdata-improper-nesting)
       49)
      ((eq code :xdata-improper-appid)
       50)
      ((or (eq code :wrong-number-of-arguments)
           (eq code :unsupported-special-operator)
           (eq code :invalid-form)
           (eq code :invalid-call-operator)
           (eq code :invalid-function-designator)
           (eq code :invalid-function-object)
           (eq code :invalid-setq-arguments)
           (eq code :invalid-setq-place)
           (eq code :invalid-cond-clause)
           (eq code :invalid-repeat-count)
           (eq code :invalid-foreach-binding)
           (eq code :invalid-foreach-sequence)
           (eq code :invalid-lambda-list)
           (eq code :invalid-defun-name)
           (eq code :invalid-defun-q-definition)
           (eq code :invalid-document)
           (eq code :invalid-namespace)
           (eq code :type-error)
           (let ((name (string code)))
             (and (<= 8 (length name))
                  (string= "INVALID-" name :end2 8))))
       4)
      (t
       1))))

(defun make-evaluation-context (&key session current-document current-namespace dynamic-frame)
  (let* ((session (or session
                      (make-runtime-session :current-document current-document)))
         (current-document (or current-document
                               (runtime-session-current-document session)))
         (current-namespace (or current-namespace current-document))
         (dynamic-frame (or dynamic-frame nil)))
    (unless (typep current-document 'document-namespace)
      (signal-autolisp-runtime-error
       :invalid-document
       "Evaluation context current document must be a document namespace, got ~S."
       current-document))
    (unless (or (typep current-namespace 'document-namespace)
                (typep current-namespace 'separate-vlx-namespace))
      (signal-autolisp-runtime-error
       :invalid-namespace
       "Evaluation context current namespace must be a document or separate VLX namespace, got ~S."
       current-namespace))
    (clautolisp.autolisp-runtime.internal::make-evaluation-context
     :session session
     :current-document current-document
     :current-namespace current-namespace
     :dynamic-frame dynamic-frame)))

(defun evaluation-context-session (context)
  (clautolisp.autolisp-runtime.internal::evaluation-context-session context))

(defun evaluation-context-current-document (context)
  (clautolisp.autolisp-runtime.internal::evaluation-context-current-document context))

;;; INLINE, all of them. Every one below is either a one-line re-export of
;;; a struct accessor -- it exists so the internal slot reader has a public
;;; name -- or a two-line predicate. Out of line, each is a full function
;;; call on the hottest paths there are: every variable read, every
;;; function resolution, every call. They showed up in a profile of
;;; compiled arithmetic at 3-6% EACH, which is call overhead and nothing
;;; else. Inlining changes no behaviour: an accessor is the slot, and these
;;; are not functions anyone redefines.
(declaim (inline evaluation-context-current-namespace))
(defun evaluation-context-current-namespace (context)
  (clautolisp.autolisp-runtime.internal::evaluation-context-current-namespace context))

(declaim (inline evaluation-context-dynamic-frame))
(defun evaluation-context-dynamic-frame (context)
  (clautolisp.autolisp-runtime.internal::evaluation-context-dynamic-frame context))

(defun enter-document-context (session document &key namespace)
  (set-runtime-session-current-document session document)
  (make-evaluation-context
   :session session
   :current-document document
   :current-namespace (or namespace document)
   :dynamic-frame nil))

(declaim (inline binding-cell-value))
(defun binding-cell-value (cell)
  (clautolisp.autolisp-runtime.internal::binding-cell-value cell))

(declaim (inline binding-cell-bound-p))
(defun binding-cell-bound-p (cell)
  (clautolisp.autolisp-runtime.internal::binding-cell-bound-p cell))

(defun binding-cell-compatibility-definition (cell)
  (clautolisp.autolisp-runtime.internal::binding-cell-compatibility-definition cell))

(defun binding-cell-doc (cell)
  (clautolisp.autolisp-runtime.internal::binding-cell-doc cell))

;; Lisp-1 single-cell rule (autolisp-spec, chapter 7): the legacy
;; "value cell" and "function cell" accessors are facades over the
;; same per-symbol binding cell. Existing callers compile unchanged;
;; new code should prefer `binding-cell-*`.
(defun value-cell-value (cell) (binding-cell-value cell))
(defun value-cell-bound-p (cell) (binding-cell-bound-p cell))
(defun function-cell-function (cell) (binding-cell-value cell))
(defun function-cell-bound-p (cell) (binding-cell-bound-p cell))
(defun function-cell-compatibility-definition (cell)
  (binding-cell-compatibility-definition cell))

(defun namespace-bindings-table (namespace)
  (typecase namespace
    (document-namespace
     (clautolisp.autolisp-runtime.internal::document-namespace-bindings namespace))
    (blackboard-namespace
     (clautolisp.autolisp-runtime.internal::blackboard-namespace-bindings namespace))
    (separate-vlx-namespace
     (clautolisp.autolisp-runtime.internal::separate-vlx-namespace-bindings namespace))
    (t
     (signal-autolisp-runtime-error
      :invalid-namespace
      "Namespace ~S does not support symbol bindings."
      namespace))))

;; Backwards-compat aliases — both used to point at separate tables
;; under the Lisp-2 model; under the unified Lisp-1 model they all
;; route to the single binding table.
(defun namespace-value-table (namespace) (namespace-bindings-table namespace))
(defun namespace-function-table (namespace) (namespace-bindings-table namespace))

(defun namespace-binding-cell (namespace symbol &key (createp t))
  ;; The one-entry cache on the symbol (see AUTOLISP-SYMBOL's
  ;; BINDING-CACHE slot) turns the common case into a slot read and an
  ;; EQ test, in place of a TYPECASE on the namespace plus an EQ hash
  ;; lookup. It is sound because a binding cell, once created, is never
  ;; removed from its namespace, and no namespace's bindings table is
  ;; ever cleared or replaced — so the symbol-to-cell mapping only ever
  ;; grows. A redefinition changes the cell's VALUE, which is read
  ;; through the cell in both paths, so nothing here caches a definition.
  (let ((cache (and (typep symbol 'autolisp-symbol)
                    (clautolisp.autolisp-runtime.internal::autolisp-symbol-binding-cache
                     symbol))))
    (if (eq namespace (car cache))
        (cdr cache)
        (let ((cell (or (gethash symbol (namespace-bindings-table namespace))
                        (when createp
                          (setf (gethash symbol (namespace-bindings-table namespace))
                                (clautolisp.autolisp-runtime.internal::make-binding-cell))))))
          ;; Only a cell that exists is remembered: a :CREATEP NIL miss
          ;; must stay a miss, or the next :CREATEP T call would be
          ;; answered with NIL from the cache instead of creating a cell.
          (when (and cell (typep symbol 'autolisp-symbol))
            (setf (clautolisp.autolisp-runtime.internal::autolisp-symbol-binding-cache
                   symbol)
                  (cons namespace cell)))
          cell))))

(defun namespace-value-cell (namespace symbol &key (createp t))
  (namespace-binding-cell namespace symbol :createp createp))

(defun namespace-function-cell (namespace symbol &key (createp t))
  (namespace-binding-cell namespace symbol :createp createp))

(defun document-namespace-ref (namespace symbol)
  (unless (typep namespace 'document-namespace)
    (signal-autolisp-runtime-error
     :invalid-document
     "Expected a document namespace, got ~S."
     namespace))
  (let ((cell (namespace-binding-cell namespace symbol :createp nil)))
    (values (and cell (binding-cell-bound-p cell) (binding-cell-value cell))
            (and cell (binding-cell-bound-p cell)))))

(defun document-namespace-set (namespace symbol value)
  (unless (typep namespace 'document-namespace)
    (signal-autolisp-runtime-error
     :invalid-document
     "Expected a document namespace, got ~S."
     namespace))
  (let ((cell (namespace-binding-cell namespace symbol)))
    (setf (clautolisp.autolisp-runtime.internal::binding-cell-value cell) value
          (clautolisp.autolisp-runtime.internal::binding-cell-bound-p cell) t
          (clautolisp.autolisp-runtime.internal::binding-cell-compatibility-definition
           cell)
          nil)
    value))

(defun document-namespace-function-ref (namespace symbol)
  (unless (typep namespace 'document-namespace)
    (signal-autolisp-runtime-error
     :invalid-document
     "Expected a document namespace, got ~S."
     namespace))
  ;; Single-cell rule: same lookup as document-namespace-ref, but the
  ;; caller is asking specifically for a callable. We surface the
  ;; binding only when its value is a callable subr / usubr.
  (let* ((cell (namespace-binding-cell namespace symbol :createp nil))
         (boundp (and cell (binding-cell-bound-p cell)))
         (value (and boundp (binding-cell-value cell)))
         (callablep (and boundp (or (typep value 'autolisp-subr)
                                    (typep value 'autolisp-usubr)))))
    (values (and callablep value)
            callablep
            :document)))

(defun document-namespace-function-set (namespace symbol function)
  (unless (typep namespace 'document-namespace)
    (signal-autolisp-runtime-error
     :invalid-document
     "Expected a document namespace, got ~S."
     namespace))
  (let ((cell (namespace-binding-cell namespace symbol)))
    (setf (clautolisp.autolisp-runtime.internal::binding-cell-value cell) function
          (clautolisp.autolisp-runtime.internal::binding-cell-bound-p cell) t
          (clautolisp.autolisp-runtime.internal::binding-cell-compatibility-definition
           cell)
          nil)
    function))

(defun current-document-namespace-ref (symbol
                                       &optional (context (current-evaluation-context)))
  (document-namespace-ref (evaluation-context-current-document context) symbol))

(defun current-document-namespace-set (symbol value
                                       &optional (context (current-evaluation-context)))
  (document-namespace-set (evaluation-context-current-document context) symbol value))

(defun export-function-to-current-document (symbol
                                           &optional (context (current-evaluation-context)))
  (multiple-value-bind (function boundp)
      (lookup-function symbol context)
    (unless boundp
      (signal-autolisp-runtime-error
       :undefined-function
       "No function named ~A is defined in the current namespace."
       (autolisp-symbol-name symbol)))
    (let ((namespace (evaluation-context-current-namespace context))
          (session (evaluation-context-session context)))
      (when (typep namespace 'separate-vlx-namespace)
        (register-runtime-session-vlx-namespace session namespace)
        (let* ((application-name (separate-vlx-namespace-name namespace))
               (application-table
                 (or (gethash application-name
                              (clautolisp.autolisp-runtime.internal::runtime-session-exported-functions
                               session))
                     (setf (gethash application-name
                                    (clautolisp.autolisp-runtime.internal::runtime-session-exported-functions
                                     session))
                           (make-hash-table :test #'eq)))))
          (setf (gethash symbol application-table) function))))
    (document-namespace-function-set
     (evaluation-context-current-document context)
     symbol
     function)
    symbol))

(defun import-function-from-current-document (symbol
                                             &optional (context (current-evaluation-context)))
  (multiple-value-bind (function boundp)
      (document-namespace-function-ref (evaluation-context-current-document context)
                                       symbol)
    (unless boundp
      (signal-autolisp-runtime-error
       :undefined-function
       "No exported document function named ~A is available."
       (autolisp-symbol-name symbol)))
    (set-function symbol function context)
    symbol))

(defun import-functions-from-application (application
                                         &optional (context (current-evaluation-context)))
  (let* ((session (evaluation-context-session context))
         (application-name
           (etypecase application
             (string application)
             (autolisp-string (autolisp-string-value application))
             (autolisp-symbol (autolisp-symbol-name application))))
         (application-table
           (gethash application-name
                    (clautolisp.autolisp-runtime.internal::runtime-session-exported-functions
                     session))))
    (unless application-table
      (signal-autolisp-runtime-error
       :undefined-application
       "No exported VLX application named ~A is available in the current session."
       application-name))
    (let ((imported '()))
      (maphash (lambda (symbol function)
                 (set-function symbol function context)
                 (push symbol imported))
               application-table)
      ;; Return in a deterministic name-sorted order. The source is a
      ;; hash-table whose MAPHASH order is implementation-dependent — SBCL
      ;; and CCL enumerate it differently — and callers/tests compare the
      ;; returned list, so a stable order makes the contract host-independent
      ;; (ccl-suite-failures.issue). All functions are imported regardless of
      ;; order; only the reported list is sorted.
      (sort imported #'string< :key #'autolisp-symbol-name))))

(defun blackboard-ref (symbol &optional (context (current-evaluation-context)))
  (let* ((namespace (runtime-session-blackboard-namespace
                     (evaluation-context-session context)))
         (cell (namespace-binding-cell namespace symbol :createp nil)))
    (values (and cell (binding-cell-bound-p cell) (binding-cell-value cell))
            (and cell (binding-cell-bound-p cell)))))

(defun blackboard-set (symbol value &optional (context (current-evaluation-context)))
  ;; E2, measured (probe-conformance, AutoCAD 2022 job 16959485595, BricsCAD
  ;; V25 16959485805, V26 16942576104): the blackboard stores a COPY of a list
  ;; -- (eq l (vl-bb-ref 'x)) is nil, equal is T -- on both products. D2
  ;; assumption A2 (share) was wrong; its stated remedy is this copy-tree.
  (let* ((namespace (runtime-session-blackboard-namespace
                     (evaluation-context-session context)))
         (cell (namespace-binding-cell namespace symbol)))
    (setf (clautolisp.autolisp-runtime.internal::binding-cell-value cell) (copy-tree value)
          (clautolisp.autolisp-runtime.internal::binding-cell-bound-p cell) t
          (clautolisp.autolisp-runtime.internal::binding-cell-compatibility-definition
           cell)
          nil)
    value))

(defun propagate-variable (symbol &optional (context (current-evaluation-context)))
  (multiple-value-bind (value boundp)
      (document-namespace-ref (evaluation-context-current-document context) symbol)
    (when boundp
      (let ((session (evaluation-context-session context))
            (source (evaluation-context-current-document context)))
        (setf (gethash symbol
                       (clautolisp.autolisp-runtime.internal::runtime-session-propagated-symbols
                        session))
              t)
        (maphash (lambda (name document)
                   (declare (ignore name))
                   (unless (eq document source)
                     (document-namespace-set document symbol value)))
                 (clautolisp.autolisp-runtime.internal::runtime-session-document-namespaces
                  session))))
    value))

(defun make-dynamic-frame (&key parent)
  (clautolisp.autolisp-runtime.internal::make-dynamic-frame :parent parent))

(defun push-dynamic-frame (&optional (context (current-evaluation-context)))
  (let ((frame (make-dynamic-frame :parent (evaluation-context-dynamic-frame context))))
    (setf (clautolisp.autolisp-runtime.internal::evaluation-context-dynamic-frame context)
          frame)
    frame))

(defun %release-frame-binding-counts (frame)
  "Decrement DYNAMIC-BINDING-COUNT for every symbol FRAME binds.

Deliberately does NOT go through FRAME-BOUND-SYMBOLS, which MAPCARs a
fresh list of the keys: this runs on every function return, and a list
per return is exactly the kind of garbage the frames themselves were
changed from hash tables to alists to avoid."
  (let ((bindings (clautolisp.autolisp-runtime.internal::dynamic-frame-bindings frame)))
    (if (hash-table-p bindings)
        (maphash (lambda (symbol binding)
                   (declare (ignore binding))
                   (when (typep symbol 'autolisp-symbol)
                     (decf (clautolisp.autolisp-runtime.internal::autolisp-symbol-dynamic-binding-count
                            symbol))))
                 bindings)
        (loop for binding = bindings
                then (clautolisp.autolisp-runtime.internal::dynamic-binding-next binding)
              while binding
              do (let ((symbol (clautolisp.autolisp-runtime.internal::dynamic-binding-symbol
                                binding)))
                   (when (typep symbol 'autolisp-symbol)
                     (decf (clautolisp.autolisp-runtime.internal::autolisp-symbol-dynamic-binding-count
                            symbol))))))))

(defun pop-dynamic-frame (&optional (context (current-evaluation-context)))
  (let ((frame (evaluation-context-dynamic-frame context)))
    (when frame
      ;; The other of the two places DYNAMIC-BINDING-COUNT moves. Popping
      ;; is the ONLY way a frame stops being live -- nothing else writes
      ;; the context's frame slot, and every PUSH-DYNAMIC-FRAME is paired
      ;; with a POP under UNWIND-PROTECT -- so this is where the bindings
      ;; it held stop counting.
      (%release-frame-binding-counts frame)
      (setf (clautolisp.autolisp-runtime.internal::evaluation-context-dynamic-frame context)
            (clautolisp.autolisp-runtime.internal::dynamic-frame-parent frame)))
    frame))

(defparameter *dynamic-frame-alist-limit* 12
  "How many bindings a dynamic frame keeps in an alist before switching to
a hash table.

A frame holds one function call's parameters and `/'-locals, which is a
handful — searching a short alist with EQ is cheaper than hashing, and
costs no allocation at all, where a hash table costs one per call. The
limit exists only so a pathological function with a hundred locals does
not degrade lookup along the whole frame chain: past it, the frame
promotes itself and behaves as before.")

;;; The three operations every reader of a frame's bindings needs. They
;;; exist so that the alist/hash-table duality is decided in ONE place:
;;; before them, six call sites did GETHASH on the slot directly, and
;;; changing the representation would have meant changing all six
;;; identically — which is how two representations start disagreeing.

(declaim (inline frame-binding))
(defun frame-binding (frame symbol)
  "SYMBOL's binding in FRAME itself, or NIL."
  (let ((bindings (clautolisp.autolisp-runtime.internal::dynamic-frame-bindings frame)))
    (if (hash-table-p bindings)
        (gethash symbol bindings)
        (loop for binding = bindings
                then (clautolisp.autolisp-runtime.internal::dynamic-binding-next binding)
              while binding
              when (eq (clautolisp.autolisp-runtime.internal::dynamic-binding-symbol binding)
                       symbol)
                do (return binding)))))

(defun (setf frame-binding) (binding frame symbol)
  "Install BINDING for SYMBOL in FRAME, replacing any binding FRAME
already had for it — a frame holds at most one binding per symbol, which
is what makes DYNAMIC-FRAME-SYMBOLS a set.

One of the two places a symbol's DYNAMIC-BINDING-COUNT moves. A NEW entry
increments it; REPLACING the binding of a symbol this frame already binds
does not, because the frame still binds that symbol exactly once. Getting
that distinction wrong in the generous direction only costs the walk this
count exists to skip; getting it wrong the other way would skip a walk
that was needed."
  (let ((bindings (clautolisp.autolisp-runtime.internal::dynamic-frame-bindings frame))
        (newp t))
    (if (hash-table-p bindings)
        (progn
          (setf newp (not (nth-value 1 (gethash symbol bindings))))
          (setf (gethash symbol bindings) binding))
        ;; The chain. One walk finds the existing entry (with its
        ;; predecessor, so it can be spliced out) and counts the entries
        ;; for the promotion test -- the count is only used when no
        ;; existing entry was found, which is exactly when the walk ran to
        ;; the end.
        (let ((previous nil)
              (existing nil)
              (count 0))
          (loop for current = bindings
                  then (clautolisp.autolisp-runtime.internal::dynamic-binding-next current)
                while current
                do (when (eq (clautolisp.autolisp-runtime.internal::dynamic-binding-symbol
                              current)
                             symbol)
                     (setf existing current)
                     (return))
                   (incf count)
                   (setf previous current))
          (cond
            (existing
             ;; Replace: splice the new binding in where the old one was,
             ;; leaving the old one orphaned -- which is what replacing the
             ;; CDR of an alist entry did. NEXT is cleared on the way out so
             ;; a discarded binding does not hold the rest of the chain
             ;; alive.
             (setf newp nil)
             (setf (clautolisp.autolisp-runtime.internal::dynamic-binding-next binding)
                   (clautolisp.autolisp-runtime.internal::dynamic-binding-next existing))
             (setf (clautolisp.autolisp-runtime.internal::dynamic-binding-next existing) nil)
             (if previous
                 (setf (clautolisp.autolisp-runtime.internal::dynamic-binding-next previous)
                       binding)
                 (setf (clautolisp.autolisp-runtime.internal::dynamic-frame-bindings frame)
                       binding)))
            ((< count *dynamic-frame-alist-limit*)
             (setf (clautolisp.autolisp-runtime.internal::dynamic-binding-next binding)
                   bindings)
             (setf (clautolisp.autolisp-runtime.internal::dynamic-frame-bindings frame)
                   binding))
            (t
             ;; Promote: this frame has outgrown a linear search.
             (let ((table (make-hash-table :test #'eq
                                           :size (* 2 *dynamic-frame-alist-limit*))))
               (loop for current = bindings
                       then (clautolisp.autolisp-runtime.internal::dynamic-binding-next current)
                     while current
                     do (setf (gethash
                               (clautolisp.autolisp-runtime.internal::dynamic-binding-symbol
                                current)
                               table)
                              current))
               (setf (gethash symbol table) binding)
               (setf (clautolisp.autolisp-runtime.internal::dynamic-frame-bindings frame)
                     table))))))
    (when (and newp (typep symbol 'autolisp-symbol))
      (incf (clautolisp.autolisp-runtime.internal::autolisp-symbol-dynamic-binding-count
             symbol)))
    binding))

(defun frame-bound-symbols (frame)
  "The symbols FRAME binds directly, in no particular order."
  (let ((bindings (clautolisp.autolisp-runtime.internal::dynamic-frame-bindings frame)))
    (if (hash-table-p bindings)
        (loop for symbol being the hash-keys of bindings collect symbol)
        (loop for binding = bindings
                then (clautolisp.autolisp-runtime.internal::dynamic-binding-next binding)
              while binding
              collect (clautolisp.autolisp-runtime.internal::dynamic-binding-symbol
                       binding)))))

(defun bind-dynamic-variable (symbol value &optional (context (current-evaluation-context)))
  (let ((frame (or (evaluation-context-dynamic-frame context)
                   (push-dynamic-frame context))))
    (setf (frame-binding frame symbol)
          (clautolisp.autolisp-runtime.internal::make-dynamic-binding
           :symbol symbol
           :value value
           :bound-p t))
    value))

(declaim (inline symbol-has-no-dynamic-binding-p))
(defun symbol-has-no-dynamic-binding-p (symbol)
  "True when NO live dynamic frame binds SYMBOL, so a walk of the frame
chain looking for one is guaranteed to fail.

The count is exact and moves only in (SETF FRAME-BINDING) and
POP-DYNAMIC-FRAME. A non-AUTOLISP-SYMBOL has nowhere to keep a count, so
it answers NIL and walks -- the old behaviour, which is always correct."
  (and (typep symbol 'autolisp-symbol)
       (zerop (clautolisp.autolisp-runtime.internal::autolisp-symbol-dynamic-binding-count
               symbol))))

(defun find-dynamic-binding (symbol frame)
  ;; The early exit is the whole point: without it this walks the entire
  ;; frame chain and fails in every frame, on every global read and every
  ;; assignment to a global, making both O(call-stack depth).
  (if (symbol-has-no-dynamic-binding-p symbol)
      nil
      (loop for current = frame then (clautolisp.autolisp-runtime.internal::dynamic-frame-parent current)
            while current
            for binding = (frame-binding current symbol)
            when binding
              do (return binding))))

;;; --- Dynamic-frame introspection for the debugger (spec §9) --------
;;
;; The debugger walks the dynamic-frame chain to build the binding stack
;; (§9.4) and reads/writes individual frames' bindings — including a
;; currently-shadowed one — without going through ordinary lookup. These
;; thin accessors expose just what it needs, keeping it off the runtime's
;; internal package.

(defun dynamic-frame-parent (frame)
  "The frame FRAME shadows, or NIL."
  (clautolisp.autolisp-runtime.internal::dynamic-frame-parent frame))

(defun dynamic-frame-symbols (frame)
  "List of AutoLISP symbols bound *directly* in FRAME (not its parents),
i.e. the shadowings this frame introduced."
  (frame-bound-symbols frame))

(defun dynamic-frame-binding-value (frame symbol)
  "Read SYMBOL's binding in FRAME only. Returns (values value bound-p);
bound-p is NIL when FRAME has no binding for SYMBOL."
  (let ((binding (frame-binding frame symbol)))
    (if binding
        (values (clautolisp.autolisp-runtime.internal::dynamic-binding-value binding)
                (clautolisp.autolisp-runtime.internal::dynamic-binding-bound-p binding))
        (values nil nil))))

(defun set-dynamic-frame-binding-value (frame symbol value)
  "Write SYMBOL's binding in FRAME only (the debugger's shadowed-binding
write, §9.4). Signals if FRAME has no binding for SYMBOL — the debugger
must not create a new frame-local binding mid-execution (§16.1)."
  (let ((binding (frame-binding frame symbol)))
    (unless binding
      (signal-autolisp-runtime-error
       :no-such-frame-binding
       "Frame has no binding for ~A to write." symbol))
    (setf (clautolisp.autolisp-runtime.internal::dynamic-binding-value binding) value
          (clautolisp.autolisp-runtime.internal::dynamic-binding-bound-p binding) t)
    value))

;;; --- Lisp-1 binding lookup and update ------------------------------
;;
;; AutoLISP is Lisp-1 (autolisp-spec, chapter 7): the same per-symbol
;; binding cell is consulted in both value position and call position.
;; `lookup-variable` and `lookup-function` therefore walk the *same*
;; scope chain — first the dynamic-frame stack, then the current
;; namespace's bindings table. The function-position variant
;; additionally requires the value to be callable; an integer or
;; string in the binding produces an :undefined-function diagnostic
;; in the call dispatch path, matching BricsCAD's runtime.

(defun lookup-variable (symbol &optional (context (current-evaluation-context)))
  (let ((binding (find-dynamic-binding symbol (evaluation-context-dynamic-frame context))))
    (cond
      (binding
       (values (clautolisp.autolisp-runtime.internal::dynamic-binding-value binding) t :dynamic))
      (t
       (let* ((cell (namespace-binding-cell (evaluation-context-current-namespace context)
                                            symbol
                                            :createp nil))
              (boundp (and cell (binding-cell-bound-p cell))))
         (if boundp
             (values (binding-cell-value cell) t :namespace)
             (resolve-unbound-variable-value symbol context)))))))

(defvar *special-operator-subrs* (make-hash-table :test #'equal)
  "Special operator name -> the SUBR object that is its value (see
RESOLVE-UNBOUND-VARIABLE-VALUE).")

(defun special-operator-subr (name)
  "The SUBR that is the value of special operator NAME: AutoCAD 2022,
BricsCAD V25 and V26 all give (type if) = SUBR
(vla-accessors-without-symbol-value, measured 2026-12-09). Applying it
is an error: a special form cannot be called as a function."
  (or (gethash name *special-operator-subrs*)
      (setf (gethash name *special-operator-subrs*)
            (make-autolisp-subr
             name
             (lambda (&rest arguments)
               (declare (ignore arguments))
               (signal-autolisp-runtime-error
                :invalid-function-object
                "~A is a special form; it cannot be applied as a function."
                name))))))

(defparameter *resolve-unbound-variable-hook* nil
  "When non-nil, a function (SYMBOL CONTEXT) called when SYMBOL, read as a
variable, has no value: it returns the callable that is SYMBOL's value
\(a Visual LISP vla-* accessor after vl-load-com), or NIL. Narrower than
*RESOLVE-UNBOUND-FUNCTION-HOOK*: an unset user variable named vla-xxx must
still read as nil. Set by the builtins layer (RESOLVE-VLA-ACCESSOR-VALUE).")

(defun resolve-unbound-variable-value (symbol context)
  "(values VALUE BOUNDP ORIGIN) for SYMBOL, which has no value: a special
operator's value is its SUBR (the cell is left alone, so SETQ still works
and the form still dispatches as a special form); a Visual LISP vla-*
accessor, after (vl-load-com), is built
by *RESOLVE-UNBOUND-VARIABLE-HOOK* and stored, as AutoCAD binds it
\(type vla-get-activedocument) = SUBR;
anything else is unbound."
  (cond
    ((and (special-operator-function symbol)
          ;; LET is a BricsCAD extension: no value under AutoCAD.
          (not (and (string= "LET" (autolisp-symbol-name symbol))
                    (eq :autocad (ignore-errors
                                  (clautolisp.autolisp-reader:autolisp-dialect-product
                                   (current-evaluation-dialect context)))))))
     (values (special-operator-subr (autolisp-symbol-name symbol)) t :special))
    ((and *resolve-unbound-variable-hook*
          (let ((accessor (funcall *resolve-unbound-variable-hook* symbol context)))
            (when accessor
              (set-variable symbol accessor context)
              (return-from resolve-unbound-variable-value
                (values accessor t :namespace))))))
    (t (values nil nil :namespace))))

(defun set-variable (symbol value &optional (context (current-evaluation-context)))
  (let ((binding (find-dynamic-binding symbol (evaluation-context-dynamic-frame context))))
    (if binding
        (setf (clautolisp.autolisp-runtime.internal::dynamic-binding-value binding) value
              (clautolisp.autolisp-runtime.internal::dynamic-binding-bound-p binding) t)
        (let ((cell (namespace-binding-cell (evaluation-context-current-namespace context)
                                            symbol)))
          (setf (clautolisp.autolisp-runtime.internal::binding-cell-value cell) value
                (clautolisp.autolisp-runtime.internal::binding-cell-bound-p cell) t
                (clautolisp.autolisp-runtime.internal::binding-cell-compatibility-definition
                 cell)
                nil)))
    value))

(defun lookup-documentation (symbol &optional (context (current-evaluation-context)))
  "Walk the dynamic frame chain like LOOKUP-VARIABLE; return the
`doc' slot of the innermost binding for SYMBOL. Returns nil for
an unbound symbol or for a binding with no recorded doc.

The returned value is a tagged list:
  nil                — no documentation.
  (function \"STR\")   — last installed by DEFUN with a preceding ;|…|;.
  (variable \"STR\")   — last installed by SETQ with a preceding ;|…|;.

The bare doc-string is extracted by CLAUTOLISP-DOCUMENTATION via
cadr; the head symbol is read by CLAUTOLISP-DOCUMENTATION-KIND
via car. See source-aware-defun-documentation.issue for the
update-rule table."
  (let ((binding (find-dynamic-binding symbol (evaluation-context-dynamic-frame context))))
    (cond
      (binding
       (clautolisp.autolisp-runtime.internal::dynamic-binding-doc binding))
      (t
       (let ((cell (namespace-binding-cell (evaluation-context-current-namespace context)
                                           symbol
                                           :createp nil)))
         (and cell (binding-cell-doc cell)))))))

(defun set-binding-doc (symbol new-doc &optional (context (current-evaluation-context)))
  "Install NEW-DOC (nil or a (function|variable \"STR\") tag) on
the doc slot of the innermost binding cell for SYMBOL. The
binding is expected to exist — callers are SET-VARIABLE /
SET-FUNCTION wrappers, which have just created or updated it.
Silently no-ops when no cell exists (defensive; should not
happen in the documented call sites)."
  (let ((binding (find-dynamic-binding symbol (evaluation-context-dynamic-frame context))))
    (cond
      (binding
       (setf (clautolisp.autolisp-runtime.internal::dynamic-binding-doc binding) new-doc))
      (t
       (let ((cell (namespace-binding-cell (evaluation-context-current-namespace context)
                                           symbol
                                           :createp nil)))
         (when cell
           (setf (clautolisp.autolisp-runtime.internal::binding-cell-doc cell) new-doc))))))
  new-doc)

(declaim (inline callable-value-p))
(defun callable-value-p (value)
  "True iff VALUE is something AutoLISP can call in operator
position: a built-in SUBR, a user-defined USUBR, or a literal
LAMBDA-form list (e.g. `(LAMBDA (X) (PRINC X))`) passed through
a parameter via `(function (lambda …))'. Function-call dispatch
unwraps the lambda-form lazily into a USUBR via EVAL-LAMBDA-FORM
when it actually invokes the binding."
  (or (typep value 'autolisp-subr)
      (typep value 'autolisp-usubr)
      (lambda-form-p value)))

(defun list-function-p (value)
  "True iff VALUE is a LIST FUNCTION: a proper list whose car is a lambda
list -- a list of symbols, possibly NIL -- and whose cdr is the body, as
DEFUN-Q and DEFUN-Q-LIST-SET make (defun-q-function-is-a-list). AutoLISP
calls such a list: BricsCAD V25 / V27 measured 2026-12-13, (setq f '((x)
\(* x 3))) (f 4) => 12, through APPLY and MAPCAR too; Autodesk documents
DEFUN-Q as defining \"a function as a list\". A LAMBDA form is not one (its
car is the symbol LAMBDA)."
  (and (consp value)
       (listp (car value))
       (loop for tail on (car value)
             always (and (typep (car tail) 'autolisp-symbol)
                         (listp (cdr tail))))
       ;; proper: LIST-LENGTH is NIL on a circular list, an error on a dotted one
       (ignore-errors (list-length value))
       t))

(defun lookup-function (symbol &optional (context (current-evaluation-context)))
  ;; Walk the dynamic-frame chain looking for a *callable* binding,
  ;; falling back to the namespace cell. Non-callable shadows are
  ;; transparent in function position: in a lisp-1 with `/`-locals,
  ;; entering `(defun foo (/ helper) ...)` shadows HELPER to nil — yet
  ;; a later `(setq helper (function bar))` followed by
  ;; `(apply helper (list 1))` MUST be able to look past the nil
  ;; shadow that the parameter list installed and resolve HELPER to
  ;; the function it now holds. Equally, when a function value is
  ;; passed through a parameter — the portable HOF idiom documented in
  ;; autolisp-spec ch.3 (FUNCTION / APPLY) — the parameter binds the
  ;; *symbol*, which is itself not callable; APPLY must then resolve
  ;; the symbol against the surrounding scope, not stop at the
  ;; parameter shadow. This rule yields the same result as BricsCAD's
  ;; documented behaviour for symbol-via-parameter resolution.
  ;;
  ;; Lambda-form bindings — values shaped (LAMBDA ARGS BODY...) —
  ;; are also accepted as callables here. `(function (lambda …))'
  ;; returns the unevaluated list per the spec (FUNCTION ≡ QUOTE),
  ;; so a parameter receiving such a value carries a *list*, not a
  ;; pre-cooked USUBR. Issue function-value.issue demonstrates the
  ;; failure mode when this path is omitted: the parameter shadow
  ;; is invisible in operator position and the call falls through
  ;; to a same-named global. The actual lambda-form -> usubr
  ;; coercion happens lazily in CALL-AUTOLISP-FUNCTION-IN-CONTEXT
  ;; so the dynamic context at the call site is the one EVAL-LAMBDA-
  ;; FORM captures (matching the late-resolution rule above).
  ;;
  ;; The walk below is skipped entirely when no live frame binds SYMBOL,
  ;; which for a function name is the overwhelming case -- `+' is not a
  ;; parameter of anything. Without the skip, resolving the operator of
  ;; every call walked the whole frame chain and failed in every frame,
  ;; so a call cost O(call-stack depth): the same loop measured 3.7x
  ;; slower forty frames down than at the top level. The shadowing rules
  ;; documented above are unchanged -- when a frame DOES bind the name,
  ;; the count is non-zero and the walk runs exactly as before.
  (unless (symbol-has-no-dynamic-binding-p symbol)
    (loop for frame = (evaluation-context-dynamic-frame context)
                  then (clautolisp.autolisp-runtime.internal::dynamic-frame-parent frame)
          while frame
          for binding = (frame-binding frame symbol)
          when (and binding
                    (clautolisp.autolisp-runtime.internal::dynamic-binding-bound-p binding)
                    (let ((value (clautolisp.autolisp-runtime.internal::dynamic-binding-value
                                  binding)))
                      (or (callable-value-p value) (list-function-p value))))
            do (return-from lookup-function
                 (values (clautolisp.autolisp-runtime.internal::dynamic-binding-value binding)
                         t
                         :dynamic))))
  (let* ((cell (namespace-binding-cell (evaluation-context-current-namespace context)
                                       symbol
                                       :createp nil))
         (boundp (and cell (binding-cell-bound-p cell)))
         (value  (and boundp (binding-cell-value cell))))
    (if (and boundp (or (callable-value-p value) (list-function-p value)))
        (values value t :namespace)
        (values nil nil :namespace))))

(defun set-function (symbol function &optional (context (current-evaluation-context)))
  ;; Mirror SET-VARIABLE: if a dynamic shadow for SYMBOL already
  ;; exists (typically installed by a `/`-locals declaration), update
  ;; the shadow; otherwise write through to the namespace cell. This
  ;; keeps `defun` aligned with `setq` in a lisp-1: an inner
  ;; `(defun helper ...)` inside `(defun outer (/ helper) ...)` should
  ;; rebind the local, not stomp the surrounding/global definition.
  (let ((binding (find-dynamic-binding
                  symbol
                  (evaluation-context-dynamic-frame context))))
    (if binding
        (setf (clautolisp.autolisp-runtime.internal::dynamic-binding-value binding) function
              (clautolisp.autolisp-runtime.internal::dynamic-binding-bound-p binding) t)
        (let ((cell (namespace-binding-cell
                     (evaluation-context-current-namespace context) symbol)))
          (setf (clautolisp.autolisp-runtime.internal::binding-cell-value cell) function
                (clautolisp.autolisp-runtime.internal::binding-cell-bound-p cell) t
                (clautolisp.autolisp-runtime.internal::binding-cell-compatibility-definition cell)
                nil))))
  function)

(defun set-autolisp-symbol-value (symbol value)
  (set-variable symbol value))

(defun set-autolisp-symbol-function (symbol function)
  (set-function symbol function))

(defun autolisp-makunbound (symbol &optional (context (current-evaluation-context)))
  "Clear SYMBOL's binding in the current namespace (Lisp-1: the single
value/function cell), returning SYMBOL. Dynamic-frame shadows are left
untouched — this is a top-level operation, the inverse of
SET-AUTOLISP-SYMBOL-FUNCTION / -VALUE for a symbol that had no prior
binding. A no-op when SYMBOL has no namespace cell yet."
  (let ((cell (namespace-binding-cell
               (evaluation-context-current-namespace context) symbol :createp nil)))
    (when cell
      (setf (clautolisp.autolisp-runtime.internal::binding-cell-value cell) nil
            (clautolisp.autolisp-runtime.internal::binding-cell-bound-p cell) nil
            (clautolisp.autolisp-runtime.internal::binding-cell-compatibility-definition
             cell) nil)))
  symbol)

(defun runtime-value-p (object)
  (or (null object)
      (typep object '(signed-byte 64))
      (typep object 'double-float)
      (consp object)
      (typep object 'clautolisp.autolisp-runtime.internal::autolisp-symbol)
      (typep object 'clautolisp.autolisp-runtime.internal::autolisp-string)
      (typep object 'clautolisp.autolisp-runtime.internal::autolisp-file)
      (typep object 'clautolisp.autolisp-runtime.internal::autolisp-ename)
      (typep object 'clautolisp.autolisp-runtime.internal::autolisp-pickset)
      (typep object 'clautolisp.autolisp-runtime.internal::autolisp-subr)
      (typep object 'clautolisp.autolisp-runtime.internal::autolisp-usubr)
      (typep object 'clautolisp.autolisp-runtime.internal::autolisp-catch-all-error)
      (typep object 'clautolisp.autolisp-runtime.internal::autolisp-variant)
      (typep object 'clautolisp.autolisp-runtime.internal::autolisp-safearray)
      (typep object 'clautolisp.autolisp-runtime.internal::autolisp-vla-object)))

(defun autolisp-string-value (object)
  (clautolisp.autolisp-runtime.internal::autolisp-string-value object))

(defun make-autolisp-string (value)
  (clautolisp.autolisp-runtime.internal::make-autolisp-string
   :value value))

(defun autolisp-symbol-name (object)
  (clautolisp.autolisp-runtime.internal::autolisp-symbol-name object))

(defun autolisp-symbol-original-name (object)
  (clautolisp.autolisp-runtime.internal::autolisp-symbol-original-name object))

(defun autolisp-symbol-value (object)
  (nth-value 0 (lookup-variable object)))

(defun autolisp-symbol-value-bound-p (object)
  (nth-value 1 (lookup-variable object)))

(defun autolisp-symbol-function (object)
  (nth-value 0 (lookup-function object)))

(defun autolisp-symbol-function-bound-p (object)
  (nth-value 1 (lookup-function object)))

(defun autolisp-function-list-definition (object &optional (context (current-evaluation-context)))
  "The list function OBJECT holds -- what DEFUN-Q-LIST-REF answers: OBJECT's
value when that is a list function (DEFUN-Q and DEFUN-Q-LIST-SET store the
list itself as the value, so the answer is EQ to it, as BricsCAD V25 / V27
measured), else NIL -- a DEFUN'd function, a built-in, an unbound symbol."
  (multiple-value-bind (value boundp) (lookup-variable object context)
    (or (and boundp (list-function-p value) value)
        (let ((cell (namespace-binding-cell (evaluation-context-current-namespace context)
                                            object
                                            :createp nil)))
          (and cell
               (binding-cell-compatibility-definition cell))))))

(defun set-autolisp-function-list-definition (symbol definition
                                              &optional (context (current-evaluation-context)))
  (let ((cell (namespace-binding-cell (evaluation-context-current-namespace context) symbol)))
    (setf (clautolisp.autolisp-runtime.internal::binding-cell-compatibility-definition cell)
          definition)
    definition))

(defun autolisp-file-stream (object)
  (clautolisp.autolisp-runtime.internal::autolisp-file-stream object))

(defun make-autolisp-file (stream path mode &optional external-format)
  (clautolisp.autolisp-runtime.internal::make-autolisp-file
   :stream stream
   :path path
   :mode mode
   :external-format external-format))

(defun autolisp-file-external-format (object)
  "The external format OPEN opened OBJECT's stream with, or NIL."
  (clautolisp.autolisp-runtime.internal::autolisp-file-external-format object))

(defun autolisp-file-path (object)
  (clautolisp.autolisp-runtime.internal::autolisp-file-path object))

(defun autolisp-file-mode (object)
  (clautolisp.autolisp-runtime.internal::autolisp-file-mode object))

(defun close-autolisp-file (object)
  (let ((stream (autolisp-file-stream object)))
    (when stream
      (close stream))
    (setf (clautolisp.autolisp-runtime.internal::autolisp-file-stream object) nil)
    nil))

(defun autolisp-ename-value (object)
  (clautolisp.autolisp-runtime.internal::autolisp-ename-value object))

(defun make-autolisp-ename (&key value document)
  (clautolisp.autolisp-runtime.internal::make-autolisp-ename :value value :document document))

(defun autolisp-ename-document (ename)
  (clautolisp.autolisp-runtime.internal::autolisp-ename-document ename))

(defun autolisp-pickset-value (object)
  (clautolisp.autolisp-runtime.internal::autolisp-pickset-value object))

(defun make-autolisp-pickset (&key value)
  (clautolisp.autolisp-runtime.internal::make-autolisp-pickset :value value))

(defun autolisp-subr-name (object)
  (clautolisp.autolisp-runtime.internal::autolisp-subr-name object))

(defun make-autolisp-subr (name function)
  (clautolisp.autolisp-runtime.internal::make-autolisp-subr
   :name name
   :function function))

(declaim (inline autolisp-subr-function))
(defun autolisp-subr-function (object)
  (clautolisp.autolisp-runtime.internal::autolisp-subr-function object))

(declaim (inline autolisp-open-code-tag))
(defun autolisp-open-code-tag (object)
  "The open-coding tag of OBJECT, or NIL when OBJECT is not a tagged
builtin subr.

The one question a compiled call site asks before taking an inline fast
path: `is the thing this name resolves to RIGHT NOW still the exact
builtin whose semantics I open-coded?'. Everything that is not that --
a user DEFUN, a SETQ of a lambda, a `/'-local shadow, a host override, a
usubr, a lambda form, NIL -- answers NIL here and gets an ordinary call.

Written as a function taking ANY object, rather than a slot reader, so
the call site never has to know what it is holding before it asks."
  (and (typep object 'autolisp-subr)
       (clautolisp.autolisp-runtime.internal::autolisp-subr-open-code object)))

(defun (setf autolisp-open-code-tag) (tag object)
  (setf (clautolisp.autolisp-runtime.internal::autolisp-subr-open-code object) tag))

(declaim (inline lexically-safe-callee-p))
(defun lexically-safe-callee-p (object)
  "True when OBJECT is a builtin audited LEXICALLY SAFE: it cannot call back
into AutoLISP and cannot read or write a variable by name, so a lexical fork
may call it without materialising its locals (lexical-locals-escape-analysis).

The question every call site of a lexical fork asks about the function its
operator resolved to RIGHT NOW. A user DEFUN, a SETQ of a lambda, a shadow, an
unaudited builtin -- all answer NIL and are called with the locals in a real
frame, where they can see them exactly as they would in the dynamic fork."
  (and (typep object 'autolisp-subr)
       (clautolisp.autolisp-runtime.internal::autolisp-subr-lexically-safe object)))

(defun (setf autolisp-subr-lexically-safe) (value object)
  (setf (clautolisp.autolisp-runtime.internal::autolisp-subr-lexically-safe object)
        value))

(declaim (inline autolisp-subr-owner))
(defun autolisp-subr-owner (object)
  "The vendor that alone provides this builtin's operator -- :AUTOCAD or
:BRICSCAD -- or NIL for a portable one."
  (clautolisp.autolisp-runtime.internal::autolisp-subr-owner object))

(defun (setf autolisp-subr-owner) (value object)
  (setf (clautolisp.autolisp-runtime.internal::autolisp-subr-owner object) value))

(declaim (inline autolisp-subr-version-gate))
(defun autolisp-subr-version-gate (object)
  "The (PRODUCT SINCE UNTIL) gates of a version-gated operator, or NIL."
  (clautolisp.autolisp-runtime.internal::autolisp-subr-version-gate object))

(defun (setf autolisp-subr-version-gate) (value object)
  (setf (clautolisp.autolisp-runtime.internal::autolisp-subr-version-gate object) value))

(defvar *vendor-only-operator-table*
  (let ((table (make-hash-table :test 'equalp)))
    (loop for (name . owner) in *vendor-only-operators*
          do (setf (gethash name table) owner))
    table)
  "*VENDOR-ONLY-OPERATORS* (operator-availability.lisp, generated from the
spec) as a case-insensitive table: operator name -> :AUTOCAD / :BRICSCAD.")

(defun vendor-only-operator-owner (name)
  "The vendor that alone provides the operator NAME, per the spec's
Availability: :AUTOCAD, :BRICSCAD, or NIL for a portable operator (or one
the spec does not describe)."
  (values (gethash name *vendor-only-operator-table*)))

;;; Vendor-only operators clautolisp ADOPTS as its own extension as well: they
;;; keep their vendor owner (from the spec, operator-availability.lisp) and
;;; warn wherever neither that vendor nor clautolisp provides them, but are
;;; silent under --clautolisp too. ERROR: undocumented by both vendors,
;;; present in BricsCAD (pjb, V26 macOS, 2026-10-15), absent from AutoCAD
;;; 2022; clautolisp signals with it and alfe's CAD runtime raises with it
;;; (issues/closed/clautolisp-error-silent-under-autocad.issue).
(defparameter *clautolisp-adopted-operators* '("ERROR")
  "Vendor-only operators that clautolisp also provides as its own extension:
silent under --clautolisp as well as under the owner's dialects.")

(defun clautolisp-adopted-operator-p (name)
  "True when NAME is in *CLAUTOLISP-ADOPTED-OPERATORS*."
  (and (member name *clautolisp-adopted-operators* :test #'string-equal) t))

(defun autolisp-usubr-lexical-body (object)
  (clautolisp.autolisp-runtime.internal::autolisp-usubr-lexical-body object))

(defun (setf autolisp-usubr-lexical-body) (value object)
  (setf (clautolisp.autolisp-runtime.internal::autolisp-usubr-lexical-body object)
        value))

(defun autolisp-usubr-name (object)
  (clautolisp.autolisp-runtime.internal::autolisp-usubr-name object))

(defun make-autolisp-usubr (name lambda-list body environment &optional site)
  (clautolisp.autolisp-runtime.internal::make-autolisp-usubr
   :name name
   :lambda-list lambda-list
   :body body
   :environment environment
   :site site))

(defun autolisp-usubr-site (object)
  (clautolisp.autolisp-runtime.internal::autolisp-usubr-site object))

(defun make-usubr-site ()
  "A fresh sharing point for the closures one LAMBDA form will build.

Called once per compiled LAMBDA site, from a LOAD-TIME-VALUE the
transpiler emits, so the identity is the CODE rather than any one
closure -- which is the whole point (see the SITE slot's comment)."
  (clautolisp.autolisp-runtime.internal::make-usubr-site))

(defun usubr-site-call-count (site)
  (clautolisp.autolisp-runtime.internal::usubr-site-call-count site))

(defun (setf usubr-site-call-count) (value site)
  (setf (clautolisp.autolisp-runtime.internal::usubr-site-call-count site) value))

(defun usubr-site-compiled-body (site)
  (clautolisp.autolisp-runtime.internal::usubr-site-compiled-body site))

(defun usubr-site-instrumented-body (site)
  (clautolisp.autolisp-runtime.internal::usubr-site-instrumented-body site))

(defun (setf usubr-site-instrumented-body) (value site)
  (setf (clautolisp.autolisp-runtime.internal::usubr-site-instrumented-body site) value))

(defun usubr-site-debug-metadata (site)
  (clautolisp.autolisp-runtime.internal::usubr-site-debug-metadata site))

(defun (setf usubr-site-debug-metadata) (value site)
  (setf (clautolisp.autolisp-runtime.internal::usubr-site-debug-metadata site) value))

(defun usubr-site-compiled-instrumented-body (site)
  (clautolisp.autolisp-runtime.internal::usubr-site-compiled-instrumented-body site))

(defun (setf usubr-site-compiled-instrumented-body) (value site)
  (setf (clautolisp.autolisp-runtime.internal::usubr-site-compiled-instrumented-body site)
        value))

(defun (setf usubr-site-compiled-body) (value site)
  (setf (clautolisp.autolisp-runtime.internal::usubr-site-compiled-body site) value))

(defun autolisp-usubr-lambda-list (object)
  (clautolisp.autolisp-runtime.internal::autolisp-usubr-lambda-list object))

(defun autolisp-usubr-body (object)
  (clautolisp.autolisp-runtime.internal::autolisp-usubr-body object))

(defun autolisp-usubr-environment (object)
  (clautolisp.autolisp-runtime.internal::autolisp-usubr-environment object))

(defun autolisp-usubr-instrumented-body (object)
  (clautolisp.autolisp-runtime.internal::autolisp-usubr-instrumented-body object))

(defun (setf autolisp-usubr-instrumented-body) (value object)
  (setf (clautolisp.autolisp-runtime.internal::autolisp-usubr-instrumented-body object)
        value))

(defun autolisp-usubr-compiled-body (object)
  (clautolisp.autolisp-runtime.internal::autolisp-usubr-compiled-body object))

(defun (setf autolisp-usubr-compiled-body) (value object)
  (setf (clautolisp.autolisp-runtime.internal::autolisp-usubr-compiled-body object)
        value))

(defun autolisp-usubr-compiled-instrumented-body (object)
  (clautolisp.autolisp-runtime.internal::autolisp-usubr-compiled-instrumented-body
   object))

(defun (setf autolisp-usubr-compiled-instrumented-body) (value object)
  (setf (clautolisp.autolisp-runtime.internal::autolisp-usubr-compiled-instrumented-body
         object)
        value))

(defun autolisp-usubr-call-count (object)
  (clautolisp.autolisp-runtime.internal::autolisp-usubr-call-count object))

(defun (setf autolisp-usubr-call-count) (value object)
  (setf (clautolisp.autolisp-runtime.internal::autolisp-usubr-call-count object)
        value))

(defun autolisp-usubr-debug-metadata (object)
  (clautolisp.autolisp-runtime.internal::autolisp-usubr-debug-metadata object))

(defun (setf autolisp-usubr-debug-metadata) (value object)
  (setf (clautolisp.autolisp-runtime.internal::autolisp-usubr-debug-metadata object)
        value))

(defun autolisp-usubr-instrumentation-failed (object)
  (clautolisp.autolisp-runtime.internal::autolisp-usubr-instrumentation-failed object))

(defun (setf autolisp-usubr-instrumentation-failed) (value object)
  (setf (clautolisp.autolisp-runtime.internal::autolisp-usubr-instrumentation-failed object)
        value))

(defun make-autolisp-catch-all-error (message condition)
  (clautolisp.autolisp-runtime.internal::make-autolisp-catch-all-error
   :message message
   :condition condition))

(defun autolisp-catch-all-error-message (object)
  (clautolisp.autolisp-runtime.internal::autolisp-catch-all-error-message object))

(defun autolisp-catch-all-error-condition (object)
  (clautolisp.autolisp-runtime.internal::autolisp-catch-all-error-condition object))

(defun autolisp-catch-all-error-call-stack (object)
  "Return the AutoLISP call-stack snapshot captured at the time the
underlying autolisp-runtime-error was raised, or NIL if the catch-all
error wraps a non-autolisp-runtime condition."
  (let ((condition (autolisp-catch-all-error-condition object)))
    (if (typep condition 'autolisp-runtime-error)
        (autolisp-runtime-error-call-stack condition)
        nil)))

(defun autolisp-variant-value (object)
  (clautolisp.autolisp-runtime.internal::autolisp-variant-value object))

(defun autolisp-safearray-value (object)
  (clautolisp.autolisp-runtime.internal::autolisp-safearray-value object))

(defun autolisp-vla-object-value (object)
  (clautolisp.autolisp-runtime.internal::autolisp-vla-object-value object))

(defun make-autolisp-vla-object (&key value)
  (clautolisp.autolisp-runtime.internal::make-autolisp-vla-object :value value))

;;; --- opaque AutoLISP handles onto Common Lisp objects ------------------
;;; Frames / windows / faces and the like cross into AutoLISP as opaque,
;;; type-safe handles rather than integer indices: (type (clal-make-window …))
;;; -> WINDOW, and they print as #<WINDOW "name" address>. Wrappers are interned
;;; per CL object so the same object is EQ-stable across AutoLISP calls.

(defun autolisp-lisp-object-value (object)
  (clautolisp.autolisp-runtime.internal::autolisp-lisp-object-value object))

(defun autolisp-lisp-object-type-name (object)
  (clautolisp.autolisp-runtime.internal::autolisp-lisp-object-type-name object))

(defvar *lisp-object-wrappers*
  (make-hash-table :test 'eq)
  "CL object -> its interned AUTOLISP-LISP-OBJECT wrapper (EQ-stable identity).")

(defun wrap-lisp-object (value type-name &optional labeler)
  "Wrap the CL VALUE as an opaque AutoLISP object reporting TYPE-NAME (a string,
e.g. \"WINDOW\") to (type …); LABELER is an optional thunk returning a fresh
short label for printing. The same VALUE always yields the same (EQ) wrapper."
  (or (gethash value *lisp-object-wrappers*)
      (setf (gethash value *lisp-object-wrappers*)
            (clautolisp.autolisp-runtime.internal::make-autolisp-lisp-object
             :value value :type-name type-name :labeler labeler))))

(defun lisp-object-p (object &optional type-name)
  "True when OBJECT is an opaque AutoLISP lisp-object (of TYPE-NAME, if given)."
  (and (typep object 'autolisp-lisp-object)
       (or (null type-name)
           (string-equal type-name (autolisp-lisp-object-type-name object)))))

(defun unwrap-lisp-object (object &optional type-name who)
  "The CL object inside an opaque AUTOLISP-LISP-OBJECT; a runtime error if OBJECT
is not a lisp-object, or (when TYPE-NAME is given) not of that type. WHO names
the caller for the error message."
  (unless (typep object 'autolisp-lisp-object)
    (signal-autolisp-runtime-error
     :bad-argument "~@[~A: ~]expected an opaque lisp-object, got ~S."
     who object))
  (when (and type-name
             (not (string-equal type-name (autolisp-lisp-object-type-name object))))
    (signal-autolisp-runtime-error
     :bad-argument "~@[~A: ~]expected a ~A handle, got a ~A."
     who type-name (autolisp-lisp-object-type-name object)))
  (autolisp-lisp-object-value object))

(defun reset-lisp-object-wrappers ()
  "Drop the interned lisp-object wrappers (a fresh session / tests)."
  (clrhash *lisp-object-wrappers*))

(defun make-autolisp-safearray (&key value)
  (clautolisp.autolisp-runtime.internal::make-autolisp-safearray :value value))

(defun make-autolisp-variant (&key value)
  (clautolisp.autolisp-runtime.internal::make-autolisp-variant :value value))

(defparameter *clal-on-error* :quit
  "The error policy when an uncaught AutoLISP error escapes to the top level
(debugger command reference §10): one of :QUIT (report and exit non-zero — the
default and the historical clautolisp behavior), :DEBUG (break into the aldo
debugger), or :IGNORE (let the AutoLISP *error* / default handler run, no
debugger). Set by the clautolisp CLI's --on-error option; user code and init
files may rebind it (e.g. (let ((*clal-on-error* :debug)) …)) to shadow it
around a suspect region.")

(defparameter *clal-on-interrupt* :debug
  "The interrupt policy when the process receives SIGINT (Control-C)
(debugger-public-interface-and-on-error.issue Part B): one of :DEBUG (break
into the aldo debugger at the interrupt point — the default), :IGNORE (the
interrupt is ignored and execution resumes), or :QUIT (the process quits,
exit status 130). Set by the clautolisp CLI's --on-interrupt option; the
AutoLISP variable *CLAL-ON-INTERRUPT* mirrors it and is consulted LIVE at
each interrupt, so user code may change the policy at runtime.")

(defparameter *clal-on-quit* :quit
  "The QUIT-event policy when (quit) / (exit) is called
(debugger-public-interface-and-on-error.issue Part B): :QUIT (the process
quits — the default) or :DEBUG (the aldo debugger is entered from QUIT
before the stack unwinds; continuing resumes the quit, aborting cancels
it). The QUIT event cannot be ignored. Set by the clautolisp CLI's
--on-quit option; the AutoLISP variable *CLAL-ON-QUIT* mirrors it and is
consulted LIVE at each (quit) / (exit) call.")

(defparameter *clal-debugger-ui* :dumb
  "The debugger user-interface selection (debugger command reference §10). The
canonical values are the symbols =DUMB= (the line/terminal UI), =NCURSES=, and
=ALDB= (the Emacs front-end); =TERMINAL= and =TUI= are accepted aliases of
=DUMB=, and =EMACS= of =ALDB=, matched case-insensitively. Set by the
clautolisp CLI's --debugger-ui option, defaulting to the persisted
default-user-interface aldo setting. Mirrored to the AutoLISP variable
*CLAL-DEBUGGER-UI*, which the debugger reads live at each stop; if it is set to
an unrecognised value the debugger warns and uses the DUMB UI.")

(defparameter *clal-aldb-listen* nil
  "The aldb (Emacs UI) transport requested on the CLI
(debugger-public-interface-and-on-error.issue Part C/D): an \"ADDRESS:PORT\"
string (--aldb-listen), :STDIO (--aldb-stdio), or NIL — no explicit request;
the default-aldb-listening-address / -port aldo settings apply. Mirrored to
the AutoLISP variable *CLAL-ALDB-LISTEN*.")

(defparameter *debugging* nil
  "Non-nil iff a debug session is active on the executing thread. It is
set once by the debugger's session entry and is NOT rebound per call.
While it is set, a USUBR call runs the function's INSTRUMENTED-BODY (the
woven %CLAL-POLL form tree) if the function HAS one, otherwise its plain
BODY (clautolisp-debugger plan §3a, revised by design note DN-2). Body
choice is therefore per function, not propagated along the call path: an
instrumented function is debugged wherever it is called from — including
through an uninstrumented library function, a higher-order function, or a
builtin — while an uninstrumented function always runs plain. NIL by
default: with no session active every call runs the plain body at full
speed.")

;;; --- vl-catch-all-apply integration for the debugger (spec §10.2) ---
;;
;; A frame describing an active vl-catch-all-apply, recorded on
;; *autolisp-catch-stack* while the applied function runs so the debugger
;; snapshot can show the catch context (§9.2 catch-stack). The
;; vl-catch-all-apply builtin maintains the stack; the debugger reads it.

(defstruct catch-frame
  function
  (arguments '() :type list))

(defparameter *autolisp-catch-stack* '()
  "Active vl-catch-all-apply frames on the current thread, innermost
first (spec §10.2). Bound/pushed by the vl-catch-all-apply builtin; read
by the debugger's snapshot. NIL when no catch is active.")

(defparameter *autolisp-caught-error-hook* nil
  "When non-nil, a function the vl-catch-all-apply builtin calls with the
caught autolisp-runtime-error BEFORE returning the AutoLISP error object
(spec §10.2 'break on caught error'). The debugger installs this only when
break-on-caught is enabled; NIL by default (off).")

(defparameter *resolve-unbound-function-hook* nil
  "When non-nil, a function (SYMBOL CONTEXT) the evaluator calls just
before signalling :undefined-function for an unbound operator. It returns
a callable (autolisp-subr / autolisp-usubr) to use as the function, or NIL
to let the normal :undefined-function error fire. This is how the builtins
layer wires the dynamic Visual-LISP `vla-*' accessor façade without the
runtime having to depend on the builtins system (a layer above it). See
RESOLVE-VLA-ACCESSOR in autolisp-builtins-core.")

(defparameter *vlax-collection-items-hook* nil
  "When non-nil, a function (COLLECTION-VLA) returning a CL list of an
ActiveX collection's member values; used by the VLAX-FOR special form.
Set by the builtins layer (which owns the host COM protocol), so the
runtime need not depend on the host/builtins layers above it.")

(defparameter *com-point-wrap-hook* nil
  "When non-nil, a function (DOUBLES-LIST) returning the ActiveX
VARIANT-wrapped double SAFEARRAY the vendor COM surface hands back for a
point-valued property (InsertionPoint, TextAlignmentPoint, …). Set by
the builtins layer, which owns the safearray representation; a host
returning point properties calls it so the runtime/host layers need not
depend on the builtins layer above them. When nil (builtins not loaded,
e.g. bare host unit tests) points pass through as plain lists.")

(defparameter *com-point-unwrap-hook* nil
  "When non-nil, a function (VALUE) returning the CL list of doubles
inside a VARIANT / SAFEARRAY point value, or NIL when VALUE is neither.
The write-side companion of *COM-POINT-WRAP-HOOK*: lets a host accept
vlax-3d-point results for point-valued property writes.")

(defparameter *com-objects-wrap-hook* nil
  "When non-nil, a function (VALUES-LIST) returning the ActiveX
VARIANT-wrapped SAFEARRAY of the given values (VLA-objects, typically)
that object-array-valued COM methods hand back — GetAttributes et al.
Set by the builtins layer alongside *COM-POINT-WRAP-HOOK*; when nil the
values pass through as a plain list.")

(defmacro without-builtin-layer-hooks (&body body)
  "Run BODY in the bare-runtime hook state: every hook a layer above the
runtime installs here (INSTALL-CORE-BUILTINS sets them all, process-wide)
bound to NIL for BODY's dynamic extent, and restored afterwards.

The hooks are global because the builtins layer, once installed, is the
whole program's; but a caller that exercises the layers BELOW the builtins
(the cador host suite: COM points as plain lists, no vla-* facade) has to
establish that state itself rather than rely on nobody having installed
the builtins earlier in the same process -- otherwise its results depend on
what ran before it (install-core-builtins-leaks-com-hooks-across-suites).
This is the one list of those hooks: a new one gets added here too."
  `(let ((*resolve-unbound-function-hook* nil)
         (*resolve-unbound-variable-hook* nil)
         (*vlax-collection-items-hook* nil)
         (*com-point-wrap-hook* nil)
         (*com-point-unwrap-hook* nil)
         (*com-objects-wrap-hook* nil))
     ,@body))

(defparameter *debug-define-command-hook* nil
  "When non-nil, a function (NAMES FUNCTION DOC) the CLAL-DEFINE-DEBUGGER-COMMAND
builtin calls to register an AutoLISP-defined debugger command (command
reference §8). NAMES is a CL list (KEY WORD…) of strings, FUNCTION the AutoLISP
command body, DOC a string or NIL. The aldo debugger UI installs it; NIL (a
no-op) when the debug-ui layer is absent. CLAL-DEFINE-DEBUGGER-COMMAND is the
deprecated equivalent of (CLAL-DEFINE-COMMAND \"ALDO\" …), which goes through
*DEFINE-INTERACTOR-COMMAND-HOOK*.")

(defparameter *define-interactor-command-hook* nil
  "When non-nil, a function (INTERACTOR-NAME NAMES FUNCTION DOC) the
CLAL-DEFINE-COMMAND builtin calls to register an AutoLISP-defined user
command of the NAMED interactor (interactor-design-revision.issue D7).
INTERACTOR-NAME and the NAMES list (KEY WORD…) are CL strings, FUNCTION the
AutoLISP command body, DOC a string or NIL. The debugger UI installs it; NIL
(a no-op) when that layer is absent.")

(defparameter *list-interactor-names-hook* nil
  "When non-nil, a thunk returning the CL list of registered interactor name
strings, for the CLAL-LIST-INTERACTOR-NAMES builtin. The debugger UI
installs it; NIL (an empty list) when that layer is absent.")

(defparameter *ui-binding-hook* nil
  "When non-nil, a function (OP &rest ARGS) the CLAL-BINDING family of builtins
call to manage the debugger UI's user key bindings (ncurses-key-bindings.issue).
OP is a keyword: :BIND (KEY-STRING COMMAND) — COMMAND a CL string (a command
name/line) or an AutoLISP function designator / form; :UNBIND (KEY-STRING);
:LOOKUP (KEY-STRING); :MAP (AUTOLISP-FUNCTION) — called with (KEY-STRING COMMAND)
per binding; :DEFINE-COMMAND (NAME-STRING AUTOLISP-FUNCTION). The debugger UI
installs it; NIL (a no-op) when that layer is absent.")

(defparameter *ui-object-hook* nil
  "When non-nil, a function (OP &rest ARGS) the CLAL frame / window / face
builtins call to reach the debugger UI's tui-core objects (TUI module spec). OP
is a keyword (:MAKE-FRAME :FRAME-LIST :SELECT-FRAME :MAKE-WINDOW :WINDOW-LIST
:DEFINE-FACE :FACE-PARAMETERS …); the hook marshals AutoLISP values <-> tui-core
objects (returning opaque lisp-object handles via WRAP-LISP-OBJECT). The debugger
UI installs it; NIL (a no-op) when that layer is absent.")

(defparameter *inspect-hook* nil
  "When non-nil, a function (VALUE) the CLAL-INSPECT builtin calls to open the
interactive object inspector on VALUE; it returns when the user leaves the
inspector. The line-mode debugger UI installs it; NIL (a no-op) when that layer
is absent.")

(defparameter *debug-break-hook* nil
  "When non-nil, a function of one optional MESSAGE argument that the
CLAL-BREAK / CLAL-INVOKE-DEBUGGER builtins call to drop into the aldo debugger
at the current poll point — the programmatic debugger entry (debugger command
reference §1). The aldo debugger installs it when its system is loaded; it is a
no-op (returns without stopping) unless a debug session is active on the
thread. NIL when the debug system is absent, making CLAL-BREAK a no-op.")

(defparameter *debug-nav-hook* nil
  "When non-nil, a function (REQUEST) the CLAL-NAV-FUNCTION / CLAL-NAV-FILE /
CLAL-NAV-DIRECTORY builtins call to enter the aldo debugger in a navigation mode
(pre-debug navigation, aldo-pre-debug.issue). REQUEST is a CL list: (:function
NAME) navigates a function's source; (:file PATH LINE) a file's top-level forms
(LINE may be NIL); (:directory PATH) a directory listing (PATH may be NIL for the
current directory). The aldo debugger UI installs it; NIL (a no-op) when the
debug-ui layer is absent or no debug session is active.")

(defparameter *debug-select-file-hook* nil
  "When non-nil, a function (FILE LINE) the CLAL-SELECT-FILE builtin calls to make
the debugger's `ls' list-source command show FILE at LINE (aldo-pre-debug.issue).
The aldo debugger installs it; NIL (a no-op) when the debug system is absent.")

(defparameter *debug-command-hook* nil
  "When non-nil, a function (COMMAND-STRING) that runs one aldo debugger command
in the active debug session and returns its resume directive (or NIL). CLAL-SEDIT
calls it for the editor's `debug'/`aldo' prefix, so debugger commands (e.g.
`aldo help') work from within sedit. The tool installs it, bound to the running
session's UI, while a debug session is attached; NIL (a no-op) otherwise.")

(defparameter *dribble-hook* nil
  "When non-nil, a function (PATH INTERACTORS) the CLAL-DRIBBLE builtin calls
to toggle/redirect the REPL dribble (dribble.issue). PATH is a CL string or
NIL (NIL toggles: start on the default path when off, stop when on);
INTERACTORS is :ALL, a CL list of interactor name strings, or NIL (NIL means
consult the AutoLISP variable *CLAL-DRIBBLE-INTERACTORS* — the hook
implementation reads it from the current evaluation context). Returns the
absolute namestring of the dribble file it opened, or NIL when it stopped
dribbling. The clautolisp tool installs it; NIL (a no-op) when no
dribble-capable front-end is attached.")

(defparameter *instrument-usubr-hook* nil
  "When non-nil, a function (USUBR) that weaves USUBR's instrumented fork and
debug-metadata in place (clautolisp.debug:instrument-usubr). The aldo debugger
installs it when its system loads; NIL when the debug system is absent. Lets the
runtime instrument functions for stepping/breakpoints — lazily, on a function's
first call under a debug session — without the runtime depending on the debugger
layer (the same dependency-inversion as *debug-break-hook*).")

(defparameter +poll-operator-name+ "%CLAL-POLL"
  "Name of the special operator the debugger weaves around every
instrumentable form of a function it instruments.

It lives HERE, in the runtime, rather than in the debugger that weaves it,
because it names a protocol with THREE participants, not two: the debugger
emits the node, the interpreter dispatches it (through
REGISTER-SPECIAL-OPERATOR), and the compiler has to recognise it in order to
translate an instrumented body instead of handing it straight back to the
interpreter. A name each of them spelled separately would be three chances
to disagree.")

(defparameter *compiled-poll-hook* nil
  "When non-nil, a function (FID FORM-ID CONTEXT THUNK) running THUNK under
the debugger's poll protocol: the shadow stack, the :BEFORE / :AFTER poll
points, form-level jumps and the CLAL-POLL-RETURN restart. The debug system
installs it (clautolisp.debug:call-with-poll-point) when it loads; NIL when
the debugger is absent.

The same dependency-inversion as *INSTRUMENT-USUBR-HOOK*, and it exists for
one reason: compiled instrumented code must reach the poll protocol as the
INTERPRETER'S OWN, not through a second copy of it. EVAL-POLL-FORM supplies
the inner form as (lambda () (autolisp-eval inner context)); compiled code
supplies it as the transpiled inner form. Same protocol, two ways of
producing the value inside it.")

(declaim (inline call-with-compiled-poll-point))
(defun call-with-compiled-poll-point (fid form-id context thunk)
  "Run THUNK as the body of poll point FORM-ID of function FID.

What compiled instrumented code emits for a %CLAL-POLL node. With no
debugger loaded there is no protocol to run, so THUNK is simply called --
which is also what EVAL-POLL-FORM does on a thread that is not being
debugged.

INLINE because compiled instrumented code calls it once per instrumented
form, and out of line it is a whole call to read one special variable and
funcall through it."
  (if *compiled-poll-hook*
      (funcall *compiled-poll-hook* fid form-id context thunk)
      (funcall thunk)))

(defparameter *debug-instrumentation-enabled* t
  "Whether the runtime weaves instrumented forks while debugging. Reflects the
CLAL-OPTIMIZATION DEBUG level (CLAL-OPTIMIZE sets it: T when DEBUG>0, NIL under
SPACE / DEBUG 0). When NIL, debugged code runs its plain body — no poll points,
no stepping — trading debuggability for speed/size (the fork matrix's DEBUG-0
rows). T by default, so a debug session instruments what it runs.")

(defparameter *before-load-file-hook* nil
  "When non-nil, a function called with the resolved namestring of a file about
to be loaded (AUTOLISP-LOAD-FILE-IN-CONTEXT), before its forms are evaluated. The
aldo debugger installs it to open a new load generation for that file's FILE:LINE
breakpoints, so a reload re-resolves them (aldo-command-from-repl.issue). NIL when
the debug system is absent.")

(defparameter *after-load-file-hook* nil
  "When non-nil, a function called with the resolved namestring of a file just
loaded, after its forms are evaluated (on normal completion). The aldo debugger
installs it to warn when a reload moved any FILE:LINE breakpoint. NIL when the
debug system is absent.")

(defun instrument-usubr-if-possible (function)
  "Weave FUNCTION's instrumented fork via *INSTRUMENT-USUBR-HOOK*, SURFACING a
failure instead of silently swallowing it: if the weave raises (a construct the
instrumenter cannot yet handle), emit ONE warning naming the function and the
cause, remember the failure on the usubr so we neither re-warn nor re-attempt on
every call, and fall back to the plain body. Returns the instrumented body (now
non-nil), or NIL when the debugger layer is absent or the weave failed — the
caller then runs the plain body (no poll points ⇒ that function shows no stack
frames, which is exactly what the warning now makes visible instead of a silent
empty backtrace). Idempotent: an already-instrumented function is left as is."
  (when (and *instrument-usubr-hook*
             (not (autolisp-usubr-instrumented-body function))
             (not (autolisp-usubr-instrumentation-failed function)))
    (handler-case (funcall *instrument-usubr-hook* function)
      (error (condition)
        (setf (autolisp-usubr-instrumentation-failed function) t)
        (warn "clautolisp: cannot instrument ~A for debugging (~A); it will run ~
without breakpoints or stack frames — the debugger will show no frames for it. ~
Please report the function's source as an instrumenter gap."
              (let ((name (autolisp-usubr-name function)))
                (if (and name (plusp (length name))) name "<lambda>"))
              condition))))
  (autolisp-usubr-instrumented-body function))
(defparameter *compile-usubr-hook* nil
  "When non-nil, a function (USUBR) that transpiles USUBR's body to Common Lisp
and stores the result in its COMPILED-BODY slot
(clautolisp.autolisp-compiler:compile-usubr). The compiler installs it when its
system loads; NIL when the compiler is absent. Same dependency-inversion as
*INSTRUMENT-USUBR-HOOK* and for the same reason: the runtime must be able to run
compiled function bodies without depending on the compiler layer.")

(defparameter *emit-host-compiler-diagnostics* nil
  "Whether the host Common Lisp compiler's diagnostics reach the terminal.

The runtime compiles AutoLISP function bodies to Common Lisp and hands them to
the host compiler — lazily, when a function crosses the compilation threshold,
and eagerly at SPEED 3 and when CLAL-COMPILE-FILE writes an artefact. SBCL and
CCL narrate that compilation on *error-output*: style warnings for the shape of
the generated code, notes about optimizations not taken, redefinition warnings.
None of it is actionable by an AutoLISP author — it names generated Common Lisp
they never wrote — so by default (NIL) it is muffled by WITH-MUFFLED-HOST-COMPILER
around every host compile call. The clautolisp CLI raises this to T under
--verbose / --debug, for someone debugging the compiler itself; bound only there
and by tests.")

(defun call-with-muffled-host-compiler (thunk)
  "Run THUNK with the host compiler's diagnostics suppressed, unless
*EMIT-HOST-COMPILER-DIAGNOSTICS* asks for them. Muffles warnings, style
warnings and (on SBCL) compiler notes, and silences the *COMPILE-VERBOSE* /
*COMPILE-PRINT* progress chatter. Errors are NOT muffled — a genuine
compilation failure still signals, so the caller's handler sees it."
  (if *emit-host-compiler-diagnostics*
      (funcall thunk)
      (flet ((muffle (condition)
               (let ((restart (find-restart 'muffle-warning condition)))
                 (when restart (invoke-restart restart)))))
        (declare (dynamic-extent #'muffle))
        (let ((*compile-verbose* nil)
              (*compile-print* nil))
          (handler-bind ((warning #'muffle)
                         #+sbcl (sb-ext:compiler-note #'muffle))
            (funcall thunk))))))

(defmacro with-muffled-host-compiler (&body body)
  "Evaluate BODY with the host Common Lisp compiler's diagnostics suppressed
unless *EMIT-HOST-COMPILER-DIAGNOSTICS* is set. Wrap every host COMPILE /
COMPILE-FILE / WITH-COMPILATION-UNIT the AutoLISP layers drive."
  `(call-with-muffled-host-compiler (lambda () ,@body)))

(defparameter *autolisp-compilation-enabled* t
  "Whether the runtime weaves compiled forks for AutoLISP functions. T by
default, but that is only half the switch — with no compiler loaded
*COMPILE-USUBR-HOOK* is NIL and nothing is compiled, so an image built without
the compiler behaves exactly as it did before it existed. Bind this to NIL to
force everything through the interpreter, which is the first thing to try when
compiled and interpreted results are suspected of disagreeing.")

(defparameter *autolisp-speed-level* 2
  "The SPEED optimization quality, 0..3, as the runtime sees it.

THE ALGEBRA (debugger-public-interface issue, Part A). The optimization
qualities do not each own a switch; what matters is their level, and for the
instrumented fork their level RELATIVE to one another:

  non-instrumented fork   always present; compiled iff SPEED >= 1
  instrumented fork       present iff DEBUG >= SPACE; compiled iff SPEED >= 2

So the two forks compile at different levels ON PURPOSE. SPEED 1 says `make
my code fast'; SPEED 2 says `and make it fast while I am debugging it too',
which is a further step because a compiled instrumented fork is worth less
(the poll protocol, not interpretation, is what makes debugging slow) and
costs a second compilation of the same function.

SPEED 3 says compile EAGERLY, at definition, rather than once a function is
hot. That is not merely sooner: compiling a whole file in one unit is what
makes file-wide optimizations possible at all, where compiling one function
at a time on the call that made it hot can only ever optimize that function.

Set by CLAL-OPTIMIZE. Bound directly only by tests.")

(defparameter *autolisp-lexical-locals-enabled* nil
  "When true, compiling a function's plain fork also tries to build its
LEXICAL fork (lexical-locals-escape-analysis): formals and /-locals as Common
Lisp variables, no dynamic frame per call. Set by CLAL-OPTIMIZE at
(SPEED 3) (DEBUG 0) only -- `make it as fast as possible, I will not debug
it' -- and read when a function is compiled, not when it is called.

It does not change what a program computes: every callee that could see the
locals is called with them materialised into a real frame, and the fork never
runs under a debug session. So it is a SPEED quality, not the unsound named
quality the issue warns against.")

(defun autolisp-compile-plain-fork-p ()
  "Whether a function's non-instrumented fork should be compiled."
  (and *autolisp-compilation-enabled* (>= *autolisp-speed-level* 1)))

(defun autolisp-compile-instrumented-fork-p ()
  "Whether a function's instrumented fork should be compiled."
  (and *autolisp-compilation-enabled* (>= *autolisp-speed-level* 2)))

(defun autolisp-compile-eagerly-p ()
  "Whether functions are compiled at definition rather than once hot."
  (and *autolisp-compilation-enabled* (>= *autolisp-speed-level* 3)))

(defparameter *autolisp-compilation-threshold* 16
  "How many times a function must be called before its body is compiled.

Not a tuning knob so much as a statement about what compilation costs: weaving
a fork runs the host Common Lisp compiler, which is expensive next to
interpreting a short body once. Most functions in a freshly loaded file are
called once or never, and compiling those would make loading slower for no
return. A function that has been called sixteen times is doing work, and pays
the compilation back quickly. 1 means compile on first call — what the test
suite uses, so that every function it exercises runs compiled.

Consulted at SPEED 1 and 2 only. SPEED 3 compiles at definition and never
reaches the threshold; SPEED 0 never compiles at all.")

(defparameter *usubr-compilation-count* 0
  "How many function bodies have been handed to the host compiler.

Kept because the compiler had no idea how often it was being asked. A
LAMBDA in a loop invited it to run ONCE PER ITERATION -- 60000 times in
the measured case, 26 seconds absorbed in silence -- and nothing
anywhere said so; the shape was found by benchmarking, which is not a
way to find bugs. See lambda-in-a-loop-never-compiles.issue.")

(defparameter *usubr-compilation-warning-threshold* 1000
  "Compilations in one image after which COUNT-USUBR-COMPILATION warns, once.

Not a limit and not tunable policy: nothing is refused, and the number
is deliberately ABSURD rather than tight. A thousand distinct function
bodies in one session is already implausible for AutoLISP, so crossing
it means the same code is being compiled over and over -- which is a
bug in whatever decides, not in the program being compiled. A tight
threshold would have to be RIGHT; this one only has to be unreachable
by honest work.

MEASURED, so that `unreachable' is not a guess: the whole compiler test
suite -- every equivalence case, every open-coding case, the
instrumented and whole-corpus runs -- compiles 56 bodies. The margin is
eighteenfold. The shape this exists to catch overshot it by SIXTY.")

(defvar *usubr-compilation-warned-p* nil
  "True once the threshold warning has been emitted, so it is emitted ONCE.
A diagnostic that fires 59000 times is the same silence with more
output.")

(defun count-usubr-compilation (function)
  "Record that FUNCTION's body was compiled, and warn once if the count
has become absurd. Called from both compilation paths."
  (incf *usubr-compilation-count*)
  (when (and (not *usubr-compilation-warned-p*)
             (> *usubr-compilation-count* *usubr-compilation-warning-threshold*))
    (setf *usubr-compilation-warned-p* t)
    (warn "clautolisp: the host compiler has now run ~D times in this ~
           image (most recently for ~A). That is far more distinct ~
           function bodies than a program has, so the same body is ~
           probably being compiled repeatedly -- which is a bug in what ~
           DECIDES to compile, not in the code being compiled."
          *usubr-compilation-count*
          (autolisp-usubr-name function))))

(defun maybe-compile-usubr (function)
  "Weave FUNCTION's compiled fork when it has earned one, and return it.

Returns the compiled body (a function) or NIL, in which case the caller runs the
plain body. A compilation that errors stores :FAILED rather than NIL, so it is
attempted once and never retried: NIL means `not tried yet', and a body that
cannot be compiled must not run the compiler again on every call."
  (let ((compiled (autolisp-usubr-compiled-body function)))
    (cond
      ((functionp compiled) compiled)
      ((eq :failed compiled) nil)
      ((not (and (autolisp-compile-plain-fork-p) *compile-usubr-hook*)) nil)
      ;; COUNT ON THE SITE WHEN THERE IS ONE. A lambda in a loop mints a
      ;; new closure per iteration, so counting on the closure asks "is
      ;; THIS object hot?" -- always no -- where the question is "is this
      ;; CODE hot?". See lambda-in-a-loop-never-compiles.issue.
      ((< (if (autolisp-usubr-site function)
              (incf (usubr-site-call-count (autolisp-usubr-site function)))
              (incf (autolisp-usubr-call-count function)))
          *autolisp-compilation-threshold*)
       nil)
      (t
       (handler-case (funcall *compile-usubr-hook* function)
         (error () (setf (autolisp-usubr-compiled-body function) :failed)))
       (count-usubr-compilation function)
       (let ((result (autolisp-usubr-compiled-body function)))
         ;; Publish to the site so the NEXT closure from this lambda form
         ;; starts compiled instead of recompiling the same body. :FAILED
         ;; is deliberately not published: it is stored on the closure,
         ;; and a site that failed once will fail again and be asked
         ;; again -- rare enough to leave alone, and cheaper than
         ;; teaching the site a third state.
         (when (and (functionp result) (autolisp-usubr-site function))
           (setf (usubr-site-compiled-body (autolisp-usubr-site function)) result))
         (and (functionp result) result))))))

(defparameter +lap-file-type+ "lap"
  "Pathname type of a compiled AutoLISP application.

A .lap is a native host FASL, renamed -- the analogue of AutoCAD .vlx and
BricsCAD .des. It lives here rather than in the compiler because LOAD has
to recognise the type whether or not the compiler is present in the
image: a clautolisp built without the compiler must say `I cannot load
this\' rather than try to read it as source.")

(defparameter *compile-files-to-artefact-hook* nil
  "When non-nil, a function (SOURCE-PATHNAMES OUTPUT-PATHNAME) that
compiles the AutoLISP sources into one .lap and returns its truename, or
NIL on failure (clautolisp.autolisp-compiler:compile-autolisp-files-to-lap).

Installed by the compiler when it loads; NIL when it is absent. The same
dependency inversion as *COMPILE-USUBR-HOOK*, and needed for the same
reason twice over: the runtime must not depend on the compiler, and
neither must the builtins layer, which is where CLAL-COMPILE-FILE lives
and which sits below the compiler in the system graph.")

(defun default-lap-pathname (source-pathname)
  "SOURCE.lsp -> SOURCE.lap, beside the source."
  (make-pathname :type +lap-file-type+ :defaults source-pathname))

(defun lap-pathname-p (pathname)
  "True when PATHNAME names a compiled AutoLISP application."
  (string-equal +lap-file-type+ (or (pathname-type pathname) "")))

(defun compile-usubr-if-eager (function)
  "Compile FUNCTION now, if SPEED asks for eager compilation.

At SPEED 3 a function is compiled when it is DEFINED rather than when it turns
out to be hot. Called from DEFUN, so it never affects a function that is only
being interpreted at a lower level.

Only the PLAIN fork. An instrumented fork does not exist yet at definition
time -- the debugger weaves one on a function's first call under a session,
deliberately, so that code defined before the session is debuggable without a
separate instrument-on-defun pass. Eagerly instrumenting every DEFUN to have
something to compile would make loading a file pay for a debug session that
may never start.

Errors are swallowed the same way MAYBE-COMPILE-USUBR swallows them, into
:FAILED: a function whose body the compiler chokes on must still be DEFINED,
and must still run interpreted. A DEFUN that signalled because compilation
failed would make SPEED 3 a correctness setting, which it is not."
  (when (and (autolisp-compile-eagerly-p) *compile-usubr-hook*)
    (handler-case (funcall *compile-usubr-hook* function)
      (error () (setf (autolisp-usubr-compiled-body function) :failed)))
    (count-usubr-compilation function))
  function)

(defparameter *compile-instrumented-usubr-hook* nil
  "When non-nil, a function (USUBR) that transpiles USUBR's INSTRUMENTED
body and stores the result in COMPILED-INSTRUMENTED-BODY
(clautolisp.autolisp-compiler:compile-instrumented-usubr). NIL when the
compiler is absent, in which case debugged code runs interpreted exactly as
it did before the compiler existed.")

(defun maybe-compile-instrumented-usubr (function)
  "Weave FUNCTION's COMPILED INSTRUMENTED fork when it has earned one.

The instrumented body must already exist: this compiles what the
instrumenter produced, it does not instrument. Returns the compiled function
or NIL, in which case the caller interprets the instrumented body.

Shares CALL-COUNT and the threshold with the plain compiled fork, because
they are answering the same question -- is this function hot enough to be
worth compiling. A function that was already hot before the debugger
attached therefore compiles its instrumented fork at once, which is the case
that matters: running to a breakpoint deep inside a loop."
  (let ((compiled (autolisp-usubr-compiled-instrumented-body function)))
    (cond
      ((functionp compiled) compiled)
      ((eq :failed compiled) nil)
      ((not (and (autolisp-compile-instrumented-fork-p)
                 *compile-instrumented-usubr-hook*))
       nil)
      ((null (autolisp-usubr-instrumented-body function)) nil)
      ;; COUNT ON THE SITE when the closure shares the site's debug record
      ;; (debug-lambda-in-a-loop-reinstrumented): a lambda in a loop is a new
      ;; closure per iteration, and only its CODE can get hot.
      ((< (if (%shares-site-debug-record-p function)
              (incf (clautolisp.autolisp-runtime.internal::usubr-site-debug-call-count
                     (autolisp-usubr-site function)))
              (incf (autolisp-usubr-call-count function)))
          *autolisp-compilation-threshold*)
       nil)
      (t
       (handler-case (funcall *compile-instrumented-usubr-hook* function)
         (error () (setf (autolisp-usubr-compiled-instrumented-body function)
                         :failed)))
       (let ((result (autolisp-usubr-compiled-instrumented-body function)))
         ;; Publish to the site, so the next closure starts compiled.
         (when (and (functionp result) (%shares-site-debug-record-p function))
           (setf (usubr-site-compiled-instrumented-body (autolisp-usubr-site function))
                 result))
         (and (functionp result) result))))))

(defun %shares-site-debug-record-p (function)
  "True when FUNCTION's instrumented body is its site's: the debug record
the closures of one lambda form share."
  (let ((site (autolisp-usubr-site function)))
    (and site
         (autolisp-usubr-instrumented-body function)
         (eq (autolisp-usubr-instrumented-body function)
             (usubr-site-instrumented-body site)))))

(defun maybe-instrument-usubr (function)
  "Lazily weave FUNCTION's instrumented fork on its first call under a debug
session, when instrumentation is enabled (the CLAL-OPTIMIZATION DEBUG level, via
*DEBUG-INSTRUMENTATION-ENABLED*) and the debugger layer is loaded. Returns the
instrumented body (now non-nil), or NIL if instrumentation is disabled / the
debugger is absent / the weave failed, so the caller falls back to the plain
body. A weave failure is surfaced once (see INSTRUMENT-USUBR-IF-POSSIBLE)."
  (when *debug-instrumentation-enabled*
    (instrument-usubr-if-possible function)))

(defun instrument-defun-if-debugging (function)
  "Weave FUNCTION eagerly at DEFUN/load time when a debug session is active and
instrumentation is enabled (CLAL-OPTIMIZATION DEBUG>0) — the documented \"the
loader instruments the interpreted code\" behavior. So code loaded under
--on-error debug / a debugger UI is debuggable immediately (breakpoints before
first call; a weave failure surfaces at load, naming the function) instead of
only lazily on first call. Outside a session (*DEBUGGING* NIL) this is a no-op,
so ordinary non-debug runs keep defining plain, allocation-free bodies."
  (when *debugging*
    (maybe-instrument-usubr function)))

(defun append-proper-and-tail (elements tail)
  (if (null elements)
      tail
      (cons (first elements)
            (append-proper-and-tail (rest elements) tail))))

(defun reader-object->runtime-value (object)
  ;; CAUTION (DEBUGGER): every branch below intentionally drops the
  ;; reader-object's source span. The runtime-value type is positional-
  ;; info-free: strings carry only their value, integers/reals only
  ;; their value, symbol-objects only their canonical name, cons-
  ;; objects only their element/tail structure, and quote-objects only
  ;; the quoted form.
  ;;
  ;; The debugger work (clautolisp-debugger) took exactly the side-table
  ;; route this caution predicted: source positions are NOT threaded
  ;; into the runtime values here. Instead, when
  ;; clautolisp.source:*track-source-positions* is set (a debug load),
  ;; the COMPOUND-form branches below record each freshly-consed runtime
  ;; cons against the reader span it came from, in the EQ-keyed parallel
  ;; side-table clautolisp.source:*source-position-table* (see the
  ;; CONS-OBJECT and QUOTE-OBJECT branches). clautolisp.source:position-of
  ;; then maps an executing compound form back to (file line column).
  ;; Atoms stay bare (a fixnum / interned symbol cannot be EQ-keyed
  ;; uniquely), so the debugger resolves an atom's position through its
  ;; enclosing form's per-function form-id table, not through this
  ;; function. The NORMALISATION below is the right place; the SPAN
  ;; capture is a side effect layered on top, never a different lowering.
  ;;
  ;; The NIL normalisation in the SYMBOL-OBJECT branch is consistent
  ;; with that side-table direction: CL nil is a singleton with no
  ;; meaningful source position (it appears from a hundred call sites
  ;; — literal `nil`, literal `()`, function returns, default arg
  ;; values, …), so it is never span-keyed; only compound conses are.
  (typecase object
    (symbol-object
     ;; AutoLISP defines nil as the symbol named NIL — by definition
     ;; (a b c . nil) is identical to (a b c). Normalising the
     ;; reader-time symbol NIL to CL nil here means downstream
     ;; proper-list predicates, REVERSE / LENGTH / MAPCAR / etc.
     ;; see the canonical empty-list terminator instead of an
     ;; autolisp-symbol struct that happens to print as "nil".
     ;;
     ;; T is intentionally NOT normalised the same way: (a b c . T)
     ;; is a legitimate improper list (T is just a symbol, not a
     ;; list terminator), so collapsing source-level 'T to CL t
     ;; would change observable list shape, not just print form.
     (let ((name (symbol-object-canonical-name object)))
       (cond
         ((string-equal name "NIL")
          nil)
         (t
          (intern-autolisp-symbol name :original-name name)))))
    (string-object
     (clautolisp.autolisp-runtime.internal::make-autolisp-string
      :value (string-object-value object)))
    (integer-object
     (integer-object-value object))
    (real-object
     (real-object-value object))
    (cons-object
     (let* ((elements (mapcar #'reader-object->runtime-value
                              (cons-object-elements object)))
            (result (if (cons-object-dotted-p object)
                        (append-proper-and-tail
                         elements
                         (reader-object->runtime-value (cons-object-tail object)))
                        elements))
            (doc (cons-object-preceding-doc object)))
       (when (and clautolisp.source:*track-source-positions* (consp result))
         (clautolisp.source:note-position result (cons-object-span object))
         ;; …and each ATOM element's position, keyed by this list and the
         ;; element's index: an atom is no key of its own (the same symbol or
         ;; fixnum appears everywhere), its occurrence is. Read by the
         ;; instrumenter when it weaves poll points around atoms
         ;; (instrumenter-no-pollpoints-on-atoms).
         (clautolisp.source:note-element-positions
          result
          (mapcar (lambda (element)
                    (clautolisp.source:source-position-from-span
                     (typecase element
                       (symbol-object (symbol-object-span element))
                       (string-object (string-object-span element))
                       (integer-object (integer-object-span element))
                       (real-object (real-object-span element))
                       (t nil))))
                  (cons-object-elements object))))
       ;; Source-aware-defun-documentation: if the parsed cons-object
       ;; carried a ;|…|; block-comment doc, register that text against
       ;; the fresh CL cons we are returning. eval-defun-form /
       ;; eval-setq-form consult *preceding-docs* via *current-form*.
       (when (and doc (consp result))
         (register-preceding-doc result doc))
       result))
    (quote-object
     (let ((result (list (intern-autolisp-symbol "QUOTE")
                         (reader-object->runtime-value (quote-object-object object)))))
       (when clautolisp.source:*track-source-positions*
         (clautolisp.source:note-position result (quote-object-span object)))
       result))
    (t
     (signal-autolisp-runtime-error
      :reader-handoff-error
      "Cannot map reader object ~S to a runtime value."
      object))))

(defun reader-objects->runtime-values (objects)
  (mapcar #'reader-object->runtime-value objects))

(defun autolisp-false-p (object)
  (null object))

(defun autolisp-true-p (object)
  (not (autolisp-false-p object)))

(defun autolisp-boundp (object &optional (context (current-evaluation-context)))
  (unless (typep object 'autolisp-symbol)
    (signal-autolisp-runtime-error
     :type-error
     "Expected an AutoLISP symbol, got ~S."
     object))
  (multiple-value-bind (value boundp origin)
      (lookup-variable object context)
    (declare (ignore origin))
    (cond
      ;; A non-NIL variable value is bound. (AutoLISP reads a NIL value as
      ;; unbound, so a value of NIL falls through to the clauses below.)
      ((and boundp value) (autolisp-true-symbol))
      ;; AutoLISP is a Lisp-1: a subr or special operator is bound to its
      ;; function even with no value cell, so (boundp 'car), (boundp 'setq)
      ;; and (boundp 'command) are all T in real AutoCAD/BricsCAD. Report
      ;; those as bound, and do NOT manufacture a NIL variable for them.
      ((or (autolisp-symbol-function-bound-p object)
           (known-special-operator-p (autolisp-symbol-name object)))
       (autolisp-true-symbol))
      ;; Otherwise an ordinary symbol with no (non-NIL) value. Autodesk
      ;; documents that testing an undefined symbol with BOUNDP creates the
      ;; symbol and assigns it NIL, while still returning NIL.
      (t (unless boundp (set-variable object nil context))
         nil))))

(defun autolisp-null (object)
  (if (null object)
      (autolisp-true-symbol)
      nil))

(defun autolisp-not (object)
  (autolisp-null object))

(defun autolisp-listp (object)
  (if (listp object)
      (autolisp-true-symbol)
      nil))

(defun autolisp-atom (object)
  (if (atom object)
      (autolisp-true-symbol)
      nil))

(defun autolisp-vl-symbolp (object)
  (if (typep object 'autolisp-symbol)
      (autolisp-true-symbol)
      nil))

;;; AutoCAD's lower-case symbol names (type-symbols-print-lowercase-on-
;;; autocad.issue). Measured 2026-10-23 with probes/sources/probe-type-
;;; symbols.lsp: on AutoCAD 2022 the symbols VARIANT and SAFEARRAY have the
;;; NAMES "variant" and "safearray" -- vl-symbol-name, princ and prin1 give
;;; them in lower case, whether the symbol comes from (type v), from 'VARIANT
;;; quoted in source or from (read "VARIANT") -- while reading stays case
;;; insensitive (every spelling is the same symbol, EQ to 'VARIANT). Every
;;; other TYPE result (VLA-OBJECT, ENAME, PICKSET, FILE, SUBR, USUBR,
;;; EXRXSUBR, INT, REAL, STR, SYM, LIST) is upper case there, and BricsCAD V25
;;; / V26 give all of them in upper case. So the symbol stays the same
;;; (interned under its canonical upper-case name, which every internal name
;;; comparison keeps using); only the name it SHOWS -- what vl-symbol-name
;;; returns and the printer writes -- is lower case, under every dialect but
;;; the BricsCAD ones.

;;;
;;; Beyond them, AutoCAD shows most of its predefined symbols in the case they
;;; were defined with -- vla-get-Name, vlax-3d-point, vlax-vbEmpty, acTopLeft,
;;; :VLR-modified, defun-q-list-set: 3240 of its 3682 atoms after
;;; (vl-load-com) -- however they are read ((read "vlax-vbempty") and (read
;;; "VLAX-VBEMPTY") are EQ and print "vlax-vbEmpty"), while ATOMS-FAMILY lists
;;; them in upper case, which is why the 2026-11-16 batched probe, through
;;; ATOMS-FAMILY, saw none. AutoCAD 2022 accoreconsole, 2026-12-17
;;; (autocad-symbol-case-preserved; the table, *AUTOCAD-SHOWN-SYMBOL-NAMES*,
;;; is generated: autocad-symbol-names.lisp). BricsCAD V25.2 upper-cases all
;;; of them. The table applies under the AutoCAD dialects only.
(defparameter *autocad-lower-case-symbol-names*
  '(("VARIANT" . "variant") ("SAFEARRAY" . "safearray"))
  "Canonical name -> the name AutoCAD shows for it (measured, see above).")

(defun autolisp-symbol-print-name (symbol)
  "The name SYMBOL shows to the program -- vl-symbol-name, princ, prin1 --
under the current dialect: its canonical name, except the few symbols
AutoCAD names in lower case (*AUTOCAD-LOWER-CASE-SYMBOL-NAMES*) under
every dialect whose product is not BricsCAD."
  (let* ((name (autolisp-symbol-name symbol))
         (lower (cdr (assoc name *autocad-lower-case-symbol-names* :test #'string=)))
         (product (ignore-errors
                   (clautolisp.autolisp-reader:autolisp-dialect-product
                    (current-evaluation-dialect)))))
    (cond ((and lower (not (eq product :bricscad))) lower)
          ((and (eq product :autocad) (gethash name *autocad-shown-symbol-names*)))
          (t name))))

(defun autolisp-vl-symbol-name (object)
  (unless (typep object 'autolisp-symbol)
    (signal-autolisp-runtime-error
     :type-error
     "Expected an AutoLISP symbol, got ~S."
     object))
  (clautolisp.autolisp-runtime.internal::make-autolisp-string
   :value (autolisp-symbol-print-name object)))

(defun autolisp-vl-symbol-value (object)
  (unless (typep object 'autolisp-symbol)
    (signal-autolisp-runtime-error
     :type-error
     "Expected an AutoLISP symbol, got ~S."
     object))
  (autolisp-symbol-value object))

(defun call-autolisp-function (function &rest arguments)
  (apply #'call-autolisp-function-in-context
         function
         (current-evaluation-context)
         arguments))

(defun resolve-unbound-function-or-signal (symbol context)
  "SYMBOL has no function binding. Give *RESOLVE-UNBOUND-FUNCTION-HOOK* a
chance to synthesize one (the vla-* accessor façade); otherwise signal
:undefined-function. Never returns NIL — either a callable or a throw.

Recognise-but-don't-define: before signalling, a name the portability
catalogue lists as `:declined' (BricsCAD's `SETF', `LET*') gets a note
saying the omission is deliberate and why. The error itself is
unchanged — the note only precedes it — so nothing downstream that
matches on :undefined-function is affected."
  (or (and *resolve-unbound-function-hook*
           (funcall *resolve-unbound-function-hook* symbol context))
      (progn
        (emit-declined-construct-note (autolisp-symbol-name symbol))
        (signal-autolisp-runtime-error
         :undefined-function
         "Undefined AutoLISP function ~A."
         (autolisp-symbol-name symbol)))))

(defun resolve-autolisp-function-designator (designator
                                            &optional
                                              (context (current-evaluation-context)))
  (cond
    ((or (typep designator 'autolisp-subr)
         (typep designator 'autolisp-usubr))
     designator)
    ((typep designator 'autolisp-symbol)
     (multiple-value-bind (binding boundp origin)
         (lookup-function designator context)
       (declare (ignore origin))
       (if boundp
           (%named-list-function binding designator context)
           (resolve-unbound-function-or-signal designator context))))
    ((and (consp designator)
          (= (length designator) 2)
          (typep (first designator) 'autolisp-symbol)
          (string= "QUOTE" (autolisp-symbol-name (first designator)))
          (lambda-form-p (second designator)))
     (resolve-autolisp-function-designator (second designator) context))
    ((and (consp designator)
          (= (length designator) 2)
          (typep (first designator) 'autolisp-symbol)
          (string= "FUNCTION" (autolisp-symbol-name (first designator))))
     (resolve-autolisp-function-designator (second designator) context))
    ((lambda-form-p designator)
     (eval-lambda-form (rest designator) context))
    ;; (apply '((x) (* x 10)) '(2)) => 20 on BricsCAD V27 (measured)
    ((list-function-p designator)
     (eval-lambda-form designator context))
    (t
     (signal-autolisp-runtime-error
      :invalid-function-designator
      "Expected an AutoLISP function designator, got ~S."
      designator))))

(defun resolve-call-operator-function (symbol
                                       &optional (context (current-evaluation-context)))
  "The function the call (SYMBOL ...) calls: its binding, checked as a
direct call (CHECK-DIRECT-CALL-VALUE). The transpiler's call sites use it;
the interpreter does the same in AUTOLISP-EVAL."
  (check-direct-call-value (resolve-autolisp-function-designator symbol context)
                           (autolisp-symbol-name symbol) context))

(defun resolve-autolisp-error-handler (context)
  (let ((symbol (intern-autolisp-symbol "*ERROR*")))
    (handler-case
        (resolve-autolisp-function-designator symbol context)
      (autolisp-runtime-error (condition)
        (if (eq :undefined-function (autolisp-runtime-error-code condition))
            nil
            (error condition))))))

;;; *error* is looked up and called AT SIGNAL TIME, before the stack
;;; unwinds: the standard idiom (defun c:cmd (/ *error* ...) (defun *error*
;;; (msg) ...) ...) declares the handler LOCAL to the command, and AutoCAD
;;; calls the binding current where the error happened, with the command's
;;; other locals still visible to it. A HANDLER-CASE here unwound first, so
;;; the local binding was already undone and only the global *error* was
;;; ever seen (local-error-handler-not-called). With HANDLER-BIND, inner
;;; handlers (vl-catch-all-apply, the debugger) still run first, an error
;;; raised by *error* itself still propagates outwards, and with no *error*
;;; the condition is declined -- the callers above see it as before.
;;;
;;; VL-EXIT-WITH-VALUE leaves a separate-namespace VLX with a value.
;;; clautolisp loads no VLX, so outside VL-CATCH-ALL-APPLY nothing stopped
;;; the AUTOLISP-NAMESPACE-EXIT it signals and it reached the host Lisp's
;;; debugger (vl-exit-with-error-leaks-host-condition). Here, the document
;;; namespace's toplevel, it is the value of the form. (VL-EXIT-WITH-ERROR
;;; raises its AutoLISP error itself when no boundary takes the exit.)
(defun %vl-exit-ends-silently-p (condition context)
  "True when CONDITION is VL-EXIT-WITH-ERROR / VL-EXIT-WITH-VALUE called
outside a VLX: it ends the top-level evaluation without calling *ERROR*, in
every dialect. Measured on AutoCAD 2022 and BricsCAD V25 / V27
(probe-error-handler P10, error-processing-per-dialect) and again on
BricsCAD V27.1.07 en_US (2026-12-13, Q3 / Q4: a local or the global
*ERROR*): the handler is not called and the command stops there. The two
products agree, so the clautolisp and lax dialects follow them (pjb,
2026-12-13). Under VL-CATCH-ALL-APPLY it is still an error (message nil on
AutoCAD, empty on BricsCAD)."
  (declare (ignore context))
  (eq :vl-exit-outside-vlx (autolisp-runtime-error-code condition)))

(defvar *autolisp-in-error-handler* nil
  "True while the *ERROR* handler of a top-level error runs (and what it calls).
Under the BricsCAD dialects the builtins make some of their errors soft there:
bricscad-error-handler-soft-errors.")

(defun call-with-autolisp-error-handler (thunk &optional (context (current-evaluation-context)))
  (block handled
    (handler-bind
        ((autolisp-runtime-error
           (lambda (condition)
             ;; Only when there IS an *error* (what was measured): with none,
             ;; the error is reported as any other.
             (when (and (%vl-exit-ends-silently-p condition context)
                        (resolve-autolisp-error-handler context))
               (return-from handled nil))
             (set-autolisp-errno-for-error (autolisp-runtime-error-errno condition) context)
             (let ((handler (resolve-autolisp-error-handler context)))
               (when handler
                 (return-from handled
                   (let ((*autolisp-in-error-handler* t))
                     (call-autolisp-function-in-context
                      handler
                      context
                      (make-autolisp-string
                       (autolisp-runtime-error-message condition)))))))))
         (autolisp-namespace-exit
           (lambda (condition)
             (when (eq :value (autolisp-namespace-exit-kind condition))
               (set-autolisp-errno 0 context)
               (return-from handled (autolisp-namespace-exit-value condition))))))
      (let ((result (funcall thunk)))
        (set-autolisp-errno 0 context)
        result))))

(defun autolisp-slash-symbol-p (symbol)
  (and (typep symbol 'autolisp-symbol)
       (string= "/" (autolisp-symbol-name symbol))))

(defun autolisp-ampersand-symbol-p (symbol)
  "T iff SYMBOL is the AutoLISP rest-parameter separator `&REST' -- the
spelling BricsCAD V25 / V26 implement (undocumented, confirmed by the
2026-08-07 harvest) and clautolisp provides. Match is case-insensitive
on the symbol name only; we do NOT implement a full Common Lisp
lambda-list parser — `&body', `&optional', `&key' remain unsupported.

The bare `&' is NOT a separator (pjb, 2026-10-23): it was clautolisp's
own proposal (issues/closed/variadic-functions.issue), BricsCAD does not
need it since it has `&REST', and AutoCAD wants neither spelling. So `&'
is an ordinary symbol, and in a lambda list an ordinary parameter name."
  (and (typep symbol 'autolisp-symbol)
       (string= "&REST" (string-upcase (autolisp-symbol-name symbol)))))

(defun autolisp-ampersand-spelling (symbol)
  "Return :and-rest if SYMBOL is `&REST' (any case), NIL otherwise. Used
by the dialect-warning path to name the separator in the diagnostic."
  (when (autolisp-ampersand-symbol-p symbol)
    :and-rest))

(defun %portability-warning-occurrence-seen-p (occurrence)
  "T iff this OCCURRENCE (a source object identity — the lambda-list
cons of the offending defun/lambda) has already produced a dialect
portability warning in the current run. Records it as seen when it
had not been. Keyed by EQ object identity in the active session's
`portability-warnings-seen' table, so the dedup is once-per-source-
occurrence and resets with a fresh session. When OCCURRENCE is NIL
or no session is reachable, dedup is skipped (always emit)."
  (let* ((context (ignore-errors (current-evaluation-context)))
         (session (and context
                       (clautolisp.autolisp-runtime.internal::evaluation-context-session
                        context)))
         (table   (and session
                       (clautolisp.autolisp-runtime.internal::runtime-session-portability-warnings-seen
                        session))))
    (cond
      ((or (null occurrence) (null table)) nil)
      ((gethash occurrence table) t)
      (t (setf (gethash occurrence table) t) nil))))

;;; --- the shared shape of every dialect portability diagnostic ------
;;;
;;; pjb's 2026-08-14 ruling (see the register at the top of
;;; portability.lisp) settles what these lines look like:
;;;
;;;   [TAG] FILE:LINE in FUNCTION: one short line
;;;
;;; The TAG is the stable identifier and the key into the manual's
;;; annex; the location is reported because we warn only once per
;;; occurrence and can afford to look it up; the message is short
;;; because everything longer belongs in the annex.

(defun %portability-warning-function-name ()
  "The name of the innermost AutoLISP function being executed, or NIL at
top level. Read from the live evaluator stack, whose :USUBR frames are
 (:USUBR NAME . ARGUMENTS) — the same stack `vl-bt' prints."
  (loop :for frame :in *autolisp-call-stack*
        :when (and (consp frame)
                   (eq :usubr (car frame))
                   (consp (cdr frame))
                   (stringp (cadr frame)))
          :return (cadr frame)))

(defun %portability-warning-location (occurrence &optional function-name)
  "\"FILE:LINE in FUNCTION\" for this occurrence, with whichever parts are
known; NIL when none are.

The position comes from the debugger's source map, which records a span
for every compound form — but only while `clautolisp.source:*track-source-
positions*' is set (a debug load). In a plain production run the table is
empty by design, so the file and line are simply absent and the warning
degrades to \"in FUNCTION\", or to no location at all. Reporting the parts
we have beats either fabricating a position or suppressing the warning.

FUNCTION-NAME is passed by callers that know the name directly — DEFUN
knows the function it is defining, which is the one the user cares about
and which no stack walk could supply, since the body is not running yet."
  (let* ((position (and occurrence
                        (ignore-errors (clautolisp.source:position-of occurrence))))
         (file (and position (clautolisp.source:source-position-file position)))
         (line (and position (clautolisp.source:source-position-start-line position)))
         (name (or function-name (%portability-warning-function-name))))
    (cond ((and file line name) (format nil "~A:~D in ~A" file line name))
          ((and file line)      (format nil "~A:~D" file line))
          (name                 (format nil "in ~A" name))
          (t nil))))

(defun %portability-diagnostic (tag location &rest arguments)
  "The complete one-line diagnostic for TAG: \"[TAG] LOCATION: MESSAGE\".

MESSAGE is formatted from the register entry's control string with
ARGUMENTS, so the wording lives in exactly one place and the manual annex
is generated from that same entry. An unregistered TAG cannot produce a
sensible line and is a programming error caught by a test
 (`UNREGISTERED-CONSTRUCT-TAGS'); it degrades here to the raw arguments
rather than signalling, because a diagnostic must never be the thing that
breaks the run it is diagnosing."
  (let* ((entry (find-dialect-warning tag))
         (control (if entry
                      (dialect-warning-message entry)
                      "~{~A~^ ~}"))
         (body (if entry
                   (apply #'format nil control arguments)
                   (format nil control (list arguments)))))
    (format nil "[~A]~@[ ~A~]: ~A" tag location body)))

(defun emit-lambda-list-extension-warning (spelling who &optional occurrence
                                                          function-name)
  "When a defun/lambda lambda-list uses a rest-parameter separator,
emit a `[lambda-list-extension]' dialect portability warning
(autolisp-spec ch.25) unless the current dialect explicitly accepts
that spelling.

Per `issues/open/bricscad-undocumented-clisms.issue' and the user's
2026-06-07 ruling:

  - :clautolisp dialect — silent (`&REST' is its blessed extension).
  - :bricscad-v25 / :bricscad-v26 — silent (BricsCAD's native,
    undocumented form).
  - :lax dialect — silent for everything. `--lax' is the catch-all
    `accept every vendor's extensions without complaining' mode;
    extending that contract to lambda-list extensions matches the
    same dialect's behavior on encoding diagnostics
    (see `%enc-dialect-is-lax-p').
  - :strict, :autocad-* — warn: AutoCAD has no rest parameter.

The bare `&' is no separator at all (pjb, 2026-10-23), so it never
reaches this function: it is an ordinary parameter name.

Once-per-occurrence (autolisp-spec ch.25): a warning fires at most
once per run for each distinct source OCCURRENCE (the lambda-list
cons identity). Re-evaluating the SAME defun/lambda — e.g. inside a
loop — is silent after the first hit; a DIFFERENT defun warns on its
own first evaluation. A never-reached (guarded) occurrence never
warns because this function only runs when evaluation reaches it.

Escalation knob (autolisp-spec ch.25): when the active dialect's
`portability-warning-mode' is `:error' (default `:warn'), a
non-silent occurrence signals an AutoLISP runtime error instead of
printing — the opt-in `warning->error' knob mirroring
`:unbound-variable-mode :strict-error'. It is non-conforming (it
changes whether the program runs) and is never a dialect default.

The advisory warning is informational only — the function is defined
as usual and runs normally. WHO is a short string identifying the
caller (e.g. \"DEFUN\" or \"LAMBDA\") for the diagnostic prefix.
Warnings go to *ERROR-OUTPUT*, which a normal `clautolisp' / `alfe'
run surfaces (stderr is not swallowed by the quiet/verbosity knobs)."
  (let* ((dialect (ignore-errors (current-evaluation-dialect)))
         (name (and dialect
                    (clautolisp.autolisp-reader:autolisp-dialect-name dialect)))
         (mode (or (and dialect
                        (ignore-errors
                         (clautolisp.autolisp-reader:autolisp-dialect-portability-warning-mode
                          dialect)))
                   :warn))
         (token (case spelling
                  (:and-rest "&REST")
                  (t "<rest-separator>")))
         ;; The support decision comes from the ONE knowledge base
         ;; (autolisp-spec ch.25); this used to be an inline `case'.
         ;; The message text now comes from the register, so the
         ;; wording, the annex and this line cannot drift apart.
         (silent-p (portability-construct-silent-p
                    (find-portability-construct token) name))
         (message (and (not silent-p)
                       (%portability-diagnostic
                        "lambda-list-extension"
                        (%portability-warning-location occurrence function-name)
                        who token (or name "default")))))
    (unless silent-p
      (when (eq mode :error)
        ;; Escalation: turn the advisory into a hard error. This runs
        ;; before dedup — the first reached occurrence aborts the run.
        ;; "~A" and not MESSAGE as a control: a path or a token could
        ;; contain a tilde and would then be re-processed as FORMAT
        ;; directives.
        (signal-autolisp-runtime-error :non-portable-construct "~A" message))
      (unless (%portability-warning-occurrence-seen-p occurrence)
        (format *error-output* "~&~A~%" message)))))

(defun emit-bricscad-undocumented-warning (construct &optional occurrence)
  "Emit an `[ext-bricscad-undocumented]' dialect portability warning
when CONSTRUCT (a short string such as \"LET\") — a BricsCAD V26
undocumented Common-Lisp construct catalogued in
`autolisp-spec/documentation/bricscad-undocumented-extensions.org' —
is evaluated under a dialect whose target host does NOT provide it.

Vendor-confirmed on 2026-08-07 (the vendor:probes:bricscad:macos
harvest against real BricsCAD V26; see the issue
`bricscad-undocumented-clisms.issue'): LET is a genuine BricsCAD
extension (CL-style PARALLEL binding), while AutoCAD and the strict
portable profile have no LET. So:

  - :bricscad-v26 — silent (native; this is where LET lives).
  - :clautolisp   — silent (clautolisp implements LET as a blessed
                    extension of its own).
  - :lax          — silent (the catch-all `accept every vendor's
                    extension without complaining' mode, matching the
                    encoding-diagnostic and lambda-list-extension gates).
  - :strict, :autocad-2026 (and any other target host that lacks the
                    construct) — warn, because the construct is not
                    portable: portable AutoLISP has no LET.

Once-per-source-occurrence via `%portability-warning-occurrence-seen-p'
(keyed on OCCURRENCE — the binding-list cons identity — so a LET
re-evaluated in a loop warns only once, and a DIFFERENT LET warns on
its own first evaluation). Honours the active dialect's
`portability-warning-mode': when it is `:error', a non-silent hit
signals an AutoLISP runtime error instead of printing — the same
warning->error escalation as `emit-lambda-list-extension-warning'.
Advisory otherwise: the construct still evaluates normally. Warnings
go to *ERROR-OUTPUT*."
  (let* ((dialect (ignore-errors (current-evaluation-dialect)))
         (name (and dialect
                    (clautolisp.autolisp-reader:autolisp-dialect-name dialect)))
         (mode (or (and dialect
                        (ignore-errors
                         (clautolisp.autolisp-reader:autolisp-dialect-portability-warning-mode
                          dialect)))
                   :warn))
         ;; Support decision from the ONE knowledge base (ch.25). An
         ;; uncatalogued CONSTRUCT is not silent — a caller that asked
         ;; for a diagnostic gets one — but a catalogued construct is
         ;; gated by its own native-in / silent-in sets, which is how
         ;; :bricscad-v25 now behaves like :bricscad-v26 (the old
         ;; inline `case' listed only v26).
         (silent-p (portability-construct-silent-p
                    (find-portability-construct construct) name))
         (message (and (not silent-p)
                       (%portability-diagnostic
                        "ext-bricscad-undocumented"
                        (%portability-warning-location occurrence)
                        construct (or name "default")))))
    (unless silent-p
      (when (eq mode :error)
        ;; Escalation: turn the advisory into a hard error. Runs before
        ;; dedup — the first reached occurrence aborts the run.
        (signal-autolisp-runtime-error :non-portable-construct "~A" message))
      (unless (%portability-warning-occurrence-seen-p occurrence)
        (format *error-output* "~&~A~%" message)))))

(defun emit-declined-construct-note (label)
  "Explain a construct clautolisp DELIBERATELY does not implement.

For catalogue entries of kind `:declined' — today BricsCAD's `SETF'
and `LET*' (see `portability.lisp' for the harvest evidence). Calling
one is an `:undefined-function' error, which is correct but tells the
user nothing about WHY: `SETF' looks like an obvious omission when it
is in fact a considered refusal to imitate an operator that returns a
constant sentinel 2 and does not assign, and `LET*' looks like an
oversight when BricsCAD has no `LET*' either.

So this prints a note and RETURNS — the caller still signals the
error. Three deliberate differences from the advisory emitters:

  - Not dialect-gated. The error fires under every dialect, so the
    explanation is useful under every dialect; a `--dialect bricscad'
    user is in fact the most likely to be surprised, because on the
    real engine the construct does exist.
  - No escalation knob. The outcome is already an error; there is
    nothing to escalate.
  - Deduped per label rather than per source occurrence, since an
    undefined-function error normally aborts the run anyway and the
    note is about the construct, not the call site.

Silent for anything not catalogued as `:declined', which is what keeps
this off the path of ordinary undefined-function errors. Goes to
*ERROR-OUTPUT* like every other portability diagnostic."
  (let ((entry (find-portability-construct label)))
    (when (and entry (eq (portability-construct-kind entry) :declined))
      (unless (%portability-warning-occurrence-seen-p
               (portability-construct-label entry))
        (format *error-output*
                "~&[~A] ~A is not implemented by clautolisp, deliberately: ~A ~
Evidence: ~A. It stays undefined rather than silently doing something ~
different from the vendor.~%"
                (portability-construct-tag entry)
                (portability-construct-label entry)
                (portability-construct-summary entry)
                (portability-construct-evidence entry)))
      t)))

(defun autolisp-path-has-dotdot-component-p (path)
  "T iff the string PATH contains a `..' PATH COMPONENT — a `..' segment
delimited by `/' or `\\' or a string end. So `../x', `a/../b', `x/..'
and `..' all count, but `a..b', `..foo' and `foo..' (no separator) do
NOT. Both separators are checked so a Windows-style path is caught too."
  (and (stringp path)
       (loop with len = (length path)
             for start = 0 then (1+ pos)
             for pos = (position-if (lambda (c) (or (char= c #\/) (char= c #\\)))
                                    path :start start)
             for seg = (subseq path start (or pos len))
             when (string= seg "..") return t
             while pos
             finally (return nil))))

(defun %dotdot-path-warning-seen-p (path)
  "T iff a `..'-path portability warning has already fired for the string
PATH in this run; records it as seen otherwise. Keyed by the path string
 (EQUAL) in the session's DOTDOT-PATH-WARNINGS-SEEN table, so dedup is
once-per-distinct-path and resets with a fresh session. When no session
is reachable, dedup is skipped (always emit)."
  (let* ((context (ignore-errors (current-evaluation-context)))
         (session (and context
                       (clautolisp.autolisp-runtime.internal::evaluation-context-session
                        context)))
         (table   (and session
                       (clautolisp.autolisp-runtime.internal::runtime-session-dotdot-path-warnings-seen
                        session))))
    (cond
      ((null table) nil)
      ((gethash path table) t)
      (t (setf (gethash path table) t) nil))))

(defun emit-dotdot-path-portability-warning (path who)
  "When PATH contains a `..' component, emit a `[path-dotdot]' dialect
portability warning — because `..' resolution is NOT portable: POSIX
hosts (clautolisp everywhere, BricsCAD on macOS) walk the tree
physically (UP: a `..' through a missing directory FAILS, and a `..'
after a symbolic link lands wherever the link's target's parent is),
while Windows CADs (BricsCAD, AutoCAD) collapse `..' textually (BACK: it
succeeds through a missing directory and ignores symlinks). Even when
both resolve, they disagree the moment a symlink precedes the `..'. See
cad-path-dotdot-resolution.issue for the probed matrix.

Silent ONLY in the --lax dialect (the catch-all `accept anything without
complaining' mode). Every other dialect — --strict, the vendor dialects
 (--autocad / --bricscad) and --clautolisp — warns, because the construct
is non-portable regardless of which engine's semantics you prefer. WHO
is the builtin name for the diagnostic prefix (e.g. \"OPEN\").

Deduped once per distinct PATH per run (%dotdot-path-warning-seen-p).
Honours the active dialect's PORTABILITY-WARNING-MODE: when it is
`:error', a non-silent hit signals a runtime error instead of printing
 (the same warning->error escalation as the lambda-list extension
warning). Advisory otherwise — the operation proceeds normally. Warnings
go to *ERROR-OUTPUT*."
  (when (autolisp-path-has-dotdot-component-p path)
    (let* ((dialect (ignore-errors (current-evaluation-dialect)))
           (name (and dialect
                      (clautolisp.autolisp-reader:autolisp-dialect-name dialect)))
           (mode (or (and dialect
                          (ignore-errors
                           (clautolisp.autolisp-reader:autolisp-dialect-portability-warning-mode
                            dialect)))
                     :warn)))
      (unless (eq name :lax)
        (let ((message (%portability-diagnostic
                        "path-dotdot"
                        (%portability-warning-location nil)
                        who path)))
          (when (eq mode :error)
            (signal-autolisp-runtime-error :non-portable-construct "~A" message))
          (unless (%dotdot-path-warning-seen-p path)
            (format *error-output* "~&~A~%" message)))))))

(defun %load-lone-cr-in-string (dialect)
  "What LOAD under DIALECT makes of a lone CR inside a string literal:
:NEWLINE for BricsCAD, which reads it as a line feed, :KEEP everywhere
else -- AutoCAD keeps it, and so does READ in every engine.
issues/closed/lone-cr-in-string-literal.issue."
  (if (eq :bricscad (ignore-errors
                     (clautolisp.autolisp-reader:autolisp-dialect-product dialect)))
      :newline
      :keep))

(defun emit-lone-cr-in-string-warning (condition dialect behaviour)
  "The `[lone-cr-in-string]' warning for one lone CR met by LOAD inside a
string literal (CONDITION, a LONE-CR-IN-STRING-LITERAL). BEHAVIOUR is what
the reader did with it (:KEEP or :NEWLINE).

An unresolved divergence (autolisp-spec ch.25, case 3): AutoCAD keeps the
CR, BricsCAD reads it as LF, so every dialect but --lax warns. Reported
once per occurrence: each CR in the file is its own occurrence, and a file
loaded twice is read twice. Honours PORTABILITY-WARNING-MODE like the
other dialect notices: `:error' signals instead of printing."
  (let ((name (and dialect
                   (ignore-errors
                    (clautolisp.autolisp-reader:autolisp-dialect-name dialect))))
        (mode (or (and dialect
                       (ignore-errors
                        (clautolisp.autolisp-reader:autolisp-dialect-portability-warning-mode
                         dialect)))
                  :warn)))
    (unless (eq name :lax)
      (let* ((file (clautolisp.autolisp-reader:lone-cr-in-string-literal-source-name
                    condition))
             (line (clautolisp.autolisp-reader:lone-cr-in-string-literal-line
                    condition))
             (message (%portability-diagnostic
                       "lone-cr-in-string"
                       (if file (format nil "~A:~D" file line) (format nil "line ~D" line))
                       (if (eq behaviour :newline)
                           "read as LF (code 10)"
                           "kept as CR (code 13)"))))
        (when (eq mode :error)
          (signal-autolisp-runtime-error :non-portable-construct "~A" message))
        (format *error-output* "~&~A~%" message)))))

(defvar *errno-setvar-warned* nil
  "True once EMIT-ERRNO-SETVAR-WARNING has printed in this run: the
`[errno-setvar]' notice is once per run, not once per setvar.")

(defun emit-errno-setvar-warning (value)
  "Emit the `[errno-setvar]' notice for (setvar \"ERRNO\" VALUE): both vendors
document ERRNO as read-only and both accept the write
(errno-setvar-accepted-by-vendors). Under the vendor dialects and --strict,
once per run; silent under --clautolisp and --lax. Honours the dialect's
PORTABILITY-WARNING-MODE: `:error' signals instead of printing."
  (let* ((dialect (ignore-errors (current-evaluation-dialect)))
         (dialect-name (and dialect
                            (clautolisp.autolisp-reader:autolisp-dialect-name dialect)))
         (mode (or (and dialect
                        (ignore-errors
                         (clautolisp.autolisp-reader:autolisp-dialect-portability-warning-mode
                          dialect)))
                   :warn)))
    (unless (member dialect-name '(:clautolisp :lax))
      (let ((message (%portability-diagnostic
                      "errno-setvar" (%portability-warning-location nil) value)))
        (when (eq mode :error)
          (signal-autolisp-runtime-error :non-portable-construct "~A" message))
        (unless *errno-setvar-warned*
          (setf *errno-setvar-warned* t)
          (format *error-output* "~&~A~%" message))))))

(defvar *error-message-lost-warned* nil
  "True once EMIT-ERROR-MESSAGE-LOST-WARNING has printed in this run.")

(defun emit-error-message-lost-warning (message)
  "Emit `[error-message-lost]' for (error MESSAGE) under a dialect where ERROR
drops its message (BricsCAD): once per run. Honours the dialect's
PORTABILITY-WARNING-MODE: `:error' signals instead of printing. Silenced by
*AUTOLISP-WARN-OUT-OF-DIALECT* = NIL (alfe's portable raise binds it)."
  (unless (%warn-out-of-dialect-p (ignore-errors (current-evaluation-context)))
    (return-from emit-error-message-lost-warning nil))
  (let* ((dialect (ignore-errors (current-evaluation-dialect)))
         (mode (or (and dialect
                        (ignore-errors
                         (clautolisp.autolisp-reader:autolisp-dialect-portability-warning-mode
                          dialect)))
                   :warn))
         (text (%portability-diagnostic
                "error-message-lost" (%portability-warning-location nil) message)))
    (when (eq mode :error)
      (signal-autolisp-runtime-error :non-portable-construct "~A" text))
    (unless *error-message-lost-warned*
      (setf *error-message-lost-warned* t)
      (format *error-output* "~&~A~%" text))))

(defun emit-setvar-readback-warning (name given stored bits)
  "Emit `[setvar-readback-differs]': BricsCAD accepted (setvar NAME GIVEN)
but the variable, BITS wide, holds STORED. Each time; honours the dialect's
PORTABILITY-WARNING-MODE (`:error' signals instead of printing)."
  (let* ((dialect (ignore-errors (current-evaluation-dialect)))
         (mode (or (and dialect
                        (ignore-errors
                         (clautolisp.autolisp-reader:autolisp-dialect-portability-warning-mode
                          dialect)))
                   :warn))
         (message (%portability-diagnostic
                   "setvar-readback-differs" (%portability-warning-location nil)
                   name given stored name bits)))
    (when (eq mode :error)
      (signal-autolisp-runtime-error :non-portable-construct "~A" message))
    (format *error-output* "~&~A~%" message)))

;;; --- the encoding replacement (encoding-replacement-character-option) ---
;;;
;;; What a write does with a character the target encoding cannot hold. No
;;; vendor signals (catalogue cases 535-545, 2026-11-03): AutoCAD keeps the low
;;; byte, BricsCAD best-fits on Windows and writes \U+XXXX on macOS. The policy
;;; comes from, in order: the per-situation global
;;; (*AUTOLISP-FILE-WRITE-ENCODING-REPLACEMENT* /
;;; *AUTOLISP-TERMINAL-ENCODING-REPLACEMENT*), the general
;;; *AUTOLISP-ENCODING-REPLACEMENT-OUT*, then the dialect's default. The CLI's
;;; -Ereplacement-out family seeds the globals; user code may SETQ them.

(defparameter *encoding-replacement-policy-names*
  '(("error" . :error) ("low-byte" . :low-byte)
    ("best-fit" . :best-fit) ("escape" . :escape))
  "The named policies a replacement value may give instead of a character.")

(defun parse-encoding-replacement (text)
  "The policy TEXT (a CL string) names: a CHARACTER when TEXT is one
character, :ERROR / :LOW-BYTE / :BEST-FIT / :ESCAPE for those words (any
case), NIL for an empty TEXT, :INVALID for anything else."
  (cond
    ((zerop (length text)) nil)
    ((= 1 (length text)) (char text 0))
    (t (or (cdr (assoc text *encoding-replacement-policy-names* :test #'string-equal))
           :invalid))))

(defun encoding-replacement-policy-name (policy)
  "POLICY spelt as the option and the global take it back."
  (if (characterp policy)
      (string policy)
      (car (rassoc policy *encoding-replacement-policy-names*))))

;;; SPEC-UNCERTAIN: the BricsCAD best-fit / escape split is the version's on
;;; Windows (V25.2 best-fits, V27.1 escapes, 2026-12-14; V26 Windows and
;;; Linux unmeasured),
;;; and AutoCAD's low byte was measured at an unrecorded LISPSYS --
;;; issues/open/deferred-spec-research.issue, "Encoding replacement".
(defun dialect-encoding-replacement-default (dialect)
  "The policy DIALECT applies when nothing was asked. pjb's rule
(error-processing-per-dialect.issue, section 7): a vendor dialect does what
its vendor was measured to do (DIALECT-FEATURE :ENCODING-REPLACEMENT);
--dialect clautolisp does what BricsCAD V26 on macOS does, the \\U+XXXX
escape -- it loses nothing and reads back unambiguously -- and --strict and
--lax do as --dialect clautolisp."
  (let ((product (and dialect
                      (ignore-errors (clautolisp.autolisp-reader:autolisp-dialect-product dialect)))))
    (if (member product '(:autocad :bricscad))
        (or (ignore-errors
             (clautolisp.autolisp-reader:dialect-feature-for dialect :encoding-replacement))
            :escape)
        :escape)))

(defun %encoding-replacement-variable (name context)
  "The policy the AutoLISP global NAME gives, or NIL when it is unbound or
nil. A string or a symbol is read by PARSE-ENCODING-REPLACEMENT; anything else
-- and a word that names no policy -- is an AutoLISP error naming the
variable, raised where the write needs it."
  (multiple-value-bind (value boundp)
      (ignore-errors (lookup-variable (intern-autolisp-symbol name) context))
    (when (and boundp value)
      (let ((policy (cond ((typep value 'autolisp-string)
                           (parse-encoding-replacement (autolisp-string-value value)))
                          ((typep value 'autolisp-symbol)
                           (parse-encoding-replacement (autolisp-symbol-name value)))
                          (t :invalid))))
        (when (eq policy :invalid)
          (signal-autolisp-runtime-error
           :invalid-encoding-replacement
           "~A is ~A: expected a one-character string, or \"error\", \"low-byte\", ~
\"best-fit\" or \"escape\" (nil for the dialect's default)."
           name (autolisp-princ-to-string-for-message value)))
        policy))))

(defun autolisp-princ-to-string-for-message (value)
  (cond ((typep value 'autolisp-string) (format nil "~S" (autolisp-string-value value)))
        ((typep value 'autolisp-symbol) (autolisp-symbol-name value))
        (t (princ-to-string value))))

(defparameter +encoding-replacement-sysvar+ "CLAUTOLISPENCODINGREPLACEMENTOUT"
  "The clautolisp system variable -- and the environment variable that seeds
it -- giving the replacement policy when no AutoLISP global does.")

(defun resolve-encoding-replacement (situation
                                     &key (context (current-evaluation-context))
                                          sysvar-value)
  "The replacement policy for SITUATION (:FILE, a stream OPEN made, or
:TERMINAL), as (values POLICY SOURCE): a CHARACTER, :LOW-BYTE, :BEST-FIT,
:ESCAPE, or :ERROR to signal. In order: the per-situation global, the
general *AUTOLISP-ENCODING-REPLACEMENT-OUT* (both seeded by the -Ereplacement-out
options), SYSVAR-VALUE -- the CLAUTOLISPENCODINGREPLACEMENTOUT system variable,
read by the caller from the host, seeded from the environment variable of the
same name -- and the dialect's default. SOURCE is :GLOBAL, :SYSVAR or
:DIALECT."
  (let ((policy (or (%encoding-replacement-variable
                     (ecase situation
                       (:file "*AUTOLISP-FILE-WRITE-ENCODING-REPLACEMENT*")
                       (:terminal "*AUTOLISP-TERMINAL-ENCODING-REPLACEMENT*"))
                     context)
                    (%encoding-replacement-variable "*AUTOLISP-ENCODING-REPLACEMENT-OUT*"
                                                    context))))
    (cond
      (policy (values policy :global))
      ((and (stringp sysvar-value)
            (plusp (length (string-trim " " sysvar-value))))
       (let ((from-sysvar (parse-encoding-replacement (string-trim " " sysvar-value))))
         (when (eq from-sysvar :invalid)
           (signal-autolisp-runtime-error
            :invalid-encoding-replacement
            "~A is ~S: expected one character, or \"error\", \"low-byte\", ~
\"best-fit\" or \"escape\" (\"\" for the dialect's default)."
            +encoding-replacement-sysvar+ sysvar-value))
         (values from-sysvar :sysvar)))
      (t
       (values (dialect-encoding-replacement-default
                (ignore-errors (current-evaluation-dialect)))
               :dialect)))))


;;; --- the input replacement (-Ereplacement-in) ---------------------------
;;;
;;; What a read does with bytes its encoding cannot decode: an AutoLISP error
;;; (the default, and what clautolisp always did), one character in their
;;; place, or LOW-BYTE -- each such byte read as the code point of the same
;;; value, U+0000 ... U+00FF. A policy applies only where the read would
;;; otherwise signal: the AutoCAD dialects' measured decodings (a source that
;;; is not UTF-8 reread as windows-1252; (open f "r" "utf8") ending at the
;;; first bad byte) are left alone, and so is an explicit
;;; (open f "r" "(:utf-8 :replacement #\?)") designator. In order: the
;;; *AUTOLISP-ENCODING-REPLACEMENT-IN* global (seeded by -Ereplacement-in),
;;; the CLAUTOLISPENCODINGREPLACEMENTIN system variable (seeded from the
;;; environment variable of the same name), then :ERROR.

(defparameter *encoding-replacement-in-policy-names*
  '(("error" . :error) ("low-byte" . :low-byte))
  "The named policies an input replacement value may give instead of a
character.")

(defun parse-encoding-replacement-in (text)
  "The input policy TEXT (a CL string) names: a CHARACTER when TEXT is one
character, :ERROR / :LOW-BYTE for those words (any case), NIL for an empty
TEXT, :INVALID for anything else."
  (cond
    ((zerop (length text)) nil)
    ((= 1 (length text)) (char text 0))
    (t (or (cdr (assoc text *encoding-replacement-in-policy-names* :test #'string-equal))
           :invalid))))

(defun encoding-replacement-in-policy-name (policy)
  "POLICY spelt as -Ereplacement-in and the global take it back."
  (if (characterp policy)
      (string policy)
      (car (rassoc policy *encoding-replacement-in-policy-names*))))

(defparameter +encoding-replacement-in-sysvar+ "CLAUTOLISPENCODINGREPLACEMENTIN"
  "The clautolisp system variable -- and the environment variable that seeds
it -- giving the input replacement policy when no AutoLISP global does.")

(defvar *encoding-replacement-in-sysvar-reader* nil
  "A function of no argument returning the host's
CLAUTOLISPENCODINGREPLACEMENTIN (a string) or NIL; NIL when no host protocol
is loaded. The runtime does not depend on the host protocol, so the builtins
install it.")

(defun %encoding-replacement-in-sysvar-value ()
  "The host's CLAUTOLISPENCODINGREPLACEMENTIN (a string), or NIL when the
host has none (--host nihil)."
  (and *encoding-replacement-in-sysvar-reader*
       (ignore-errors (funcall *encoding-replacement-in-sysvar-reader*))))

(defun resolve-encoding-replacement-in (&key (context (current-evaluation-context))
                                             (sysvar-value
                                              (%encoding-replacement-in-sysvar-value)))
  "The input replacement policy, as (values POLICY SOURCE): a CHARACTER,
:LOW-BYTE, or :ERROR to signal. In order: the
*AUTOLISP-ENCODING-REPLACEMENT-IN* global, SYSVAR-VALUE (the
CLAUTOLISPENCODINGREPLACEMENTIN system variable), then :ERROR. SOURCE is
:GLOBAL, :SYSVAR or :DEFAULT. A value that names no policy is an AutoLISP
error naming where it came from."
  (multiple-value-bind (value boundp)
      (ignore-errors (lookup-variable
                      (intern-autolisp-symbol "*AUTOLISP-ENCODING-REPLACEMENT-IN*")
                      context))
    (let ((from-global
            (when (and boundp value)
              (let ((policy (cond ((typep value 'autolisp-string)
                                   (parse-encoding-replacement-in (autolisp-string-value value)))
                                  ((typep value 'autolisp-symbol)
                                   (parse-encoding-replacement-in (autolisp-symbol-name value)))
                                  (t :invalid))))
                (when (eq policy :invalid)
                  (signal-autolisp-runtime-error
                   :invalid-encoding-replacement
                   "*AUTOLISP-ENCODING-REPLACEMENT-IN* is ~A: expected a one-character ~
string, \"error\" or \"low-byte\" (nil for the default, error)."
                   (autolisp-princ-to-string-for-message value)))
                policy))))
      (cond
        (from-global (values from-global :global))
        ((and (stringp sysvar-value)
              (plusp (length (string-trim " " sysvar-value))))
         (let ((policy (parse-encoding-replacement-in (string-trim " " sysvar-value))))
           (when (eq policy :invalid)
             (signal-autolisp-runtime-error
              :invalid-encoding-replacement
              "~A is ~S: expected one character, \"error\" or \"low-byte\" ~
(\"\" for the default, error)."
              +encoding-replacement-in-sysvar+ sysvar-value))
           (values policy :sysvar)))
        (t (values :error :default))))))

(defun input-replacement-argument (policy)
  "POLICY as the reader's :INPUT-REPLACEMENT argument: NIL for :ERROR (the
read keeps its native decoding and signals), else the policy."
  (if (eq policy :error) nil policy))

(defvar *encoding-replacement-in-warnings-seen* (make-hash-table :test 'equal)
  "(WHO . FILE) pairs already reported by EMIT-ENCODING-REPLACEMENT-IN-WARNING
in this run: the notice is once per builtin and file.")

(defun emit-encoding-replacement-in-warning (who path count encoding replacement)
  "The `[encoding-replacement-in]' notice: WHO (\"LOAD\" or \"OPEN\") read
COUNT bytes of PATH that ENCODING cannot decode as REPLACEMENT (a character or
:LOW-BYTE). Once per builtin and file; not under --lax. Honours
PORTABILITY-WARNING-MODE: `:error' signals instead of printing."
  (let* ((dialect (ignore-errors (current-evaluation-dialect)))
         (dialect-name (and dialect
                            (ignore-errors
                             (clautolisp.autolisp-reader:autolisp-dialect-name dialect))))
         (mode (or (and dialect
                        (ignore-errors
                         (clautolisp.autolisp-reader:autolisp-dialect-portability-warning-mode
                          dialect)))
                   :warn)))
    (unless (eq dialect-name :lax)
      (let ((message (%portability-diagnostic
                      "encoding-replacement-in" (%portability-warning-location nil)
                      who count (namestring path)
                      (string-upcase (princ-to-string encoding))
                      (if (characterp replacement)
                          (format nil "~S" (string replacement))
                          "their own code points (low-byte)")))
            (key (cons who (namestring path))))
        (when (eq mode :error)
          (signal-autolisp-runtime-error :non-portable-construct "~A" message))
        (unless (gethash key *encoding-replacement-in-warnings-seen*)
          (setf (gethash key *encoding-replacement-in-warnings-seen*) t)
          (format *error-output* "~&~A~%" message))))))

(defvar *encoding-replacement-warnings-seen* (make-hash-table :test 'equal)
  "(CALLER . WHO) pairs already reported by EMIT-ENCODING-REPLACEMENT-WARNING
in this run: the notice is once per calling function and builtin, the first
time that caller makes that builtin substitute -- not once per character.")

(defun emit-encoding-replacement-warning (who character encoding replacement)
  "The `[encoding-replacement]' notice: WHO (a builtin name) wrote
REPLACEMENT (a string) in place of CHARACTER, which ENCODING cannot hold.

pjb's rule (error-processing-per-dialect.issue, section 7): each dialect
behaves as its product does, and an argument in the dialect-specific set is
reported the first time the CALLER calls the function with it, so the user
can wrap the call portably. Every dialect warns but --lax, --dialect
clautolisp and --strict included: the vendors substitute three different ways.
Honours PORTABILITY-WARNING-MODE: `:error' signals instead of printing."
  (let* ((dialect (ignore-errors (current-evaluation-dialect)))
         (dialect-name (and dialect
                            (ignore-errors
                             (clautolisp.autolisp-reader:autolisp-dialect-name dialect))))
         (mode (or (and dialect
                        (ignore-errors
                         (clautolisp.autolisp-reader:autolisp-dialect-portability-warning-mode
                          dialect)))
                   :warn)))
    (unless (eq dialect-name :lax)
      (let ((message (%portability-diagnostic
                      "encoding-replacement" (%portability-warning-location nil)
                      who (char-code character)
                      (string-upcase (princ-to-string encoding))
                      replacement))
            (key (cons (ignore-errors (%portability-warning-function-name)) who)))
        (when (eq mode :error)
          (signal-autolisp-runtime-error :non-portable-construct "~A" message))
        (unless (gethash key *encoding-replacement-warnings-seen*)
          (setf (gethash key *encoding-replacement-warnings-seen*) t)
          (format *error-output* "~&~A~%" message))))))


(defvar *printer-nil-file-warned* nil
  "True once EMIT-PRINTER-NIL-FILE-WARNING has printed in this run: the
`[printer-nil-file]' notice is once per run, not once per call.")

(defun %resolved-printer-nil-file-policy (dialect-name)
  "Classify DIALECT-NAME for (princ X nil) / (print X nil) / (prin1 X nil),
which both references document (output to the command line) and AutoCAD
2022 rejects (autocad-output-explicit-nil-file-rejected). Returns (values
ACTION WARN-P): ACTION is :normative (print to the command line, as
documented) or :deviant (signal AutoCAD's bad-argument error). autocad ->
deviant + warn; strict -> normative + warn; bricscad / clautolisp / lax /
unknown -> normative, silent."
  ;; SPEC-UNCERTAIN: only AutoCAD 2022 at LISPSYS 0 was measured; AutoCAD
  ;; 2026 and LISPSYS 1 / 2 are assumed to behave the same
  ;; (issues/open/deferred-spec-research.issue, PRINC / PRINT / PRIN1).
  (case (clautolisp.autolisp-reader:autolisp-dialect-template-name dialect-name)
    ((:autocad-2026) (values :deviant   t))
    ((:strict)       (values :normative t))
    (t               (values :normative nil))))

(defun emit-printer-nil-file-warning (operator action)
  "Emit the `[printer-nil-file]' notice for OPERATOR (\"PRINC\", \"PRINT\" or
\"PRIN1\") called with an explicit NIL file, ACTION being what the dialect
does (:normative or :deviant, see %RESOLVED-PRINTER-NIL-FILE-POLICY). Once
per run. Honours the dialect's PORTABILITY-WARNING-MODE: `:error' signals
instead of printing."
  (let* ((dialect (ignore-errors (current-evaluation-dialect)))
         (mode (or (and dialect
                        (ignore-errors
                         (clautolisp.autolisp-reader:autolisp-dialect-portability-warning-mode
                          dialect)))
                   :warn))
         (message (%portability-diagnostic
                   "printer-nil-file" (%portability-warning-location nil)
                   operator
                   (if (eq action :deviant)
                       "clautolisp rejects it, as AutoCAD does"
                       "clautolisp prints to the command line, as documented"))))
    (when (eq mode :error)
      (signal-autolisp-runtime-error :non-portable-construct "~A" message))
    (unless *printer-nil-file-warned*
      (setf *printer-nil-file-warned* t)
      (format *error-output* "~&~A~%" message))))

(defun printer-explicit-nil-file-action (operator)
  "What OPERATOR (\"PRINC\" / \"PRINT\" / \"PRIN1\") does with an explicit NIL
file under the active dialect: warns when the dialect asks for it, and
returns :normative (print to the command line) or :deviant (reject, as
AutoCAD 2022 does)."
  (let ((dialect-name (ignore-errors
                       (clautolisp.autolisp-reader:autolisp-dialect-name
                        (current-evaluation-dialect)))))
    (multiple-value-bind (action warn-p)
        (%resolved-printer-nil-file-policy dialect-name)
      (when warn-p
        (emit-printer-nil-file-warning operator action))
      action)))

(defvar *clautolisp-sysvar-warnings-seen* (make-hash-table :test 'equal)
  "Names of the clautolisp system variables already reported by
EMIT-CLAUTOLISP-SYSVAR-WARNING in this run: the notice is once per variable,
not once per read.")

(defvar *internal-sysvar-read* nil
  "True while clautolisp itself reads one of its own system variables (the
write builtins reading CLAUTOLISPENCODINGREPLACEMENTOUT): the program did not
use it, so the `[clautolisp-sysvar]' notice is not due.")

(defun emit-clautolisp-sysvar-warning (name &optional vendor-note)
  "Emit the `[clautolisp-sysvar]' extension notice: the clautolisp system
variable NAME is being used under a dialect it is not portable to. VENDOR-NOTE,
when given, says what the vendor uses instead (\"BricsCAD's own is BASEFILE\").

Silent under --dialect clautolisp and --lax. Once per NAME per run
 (*CLAUTOLISP-SYSVAR-WARNINGS-SEEN*). Honours the dialect's
PORTABILITY-WARNING-MODE: `:error' signals instead of printing, as the other
dialect notices do. Warnings go to *ERROR-OUTPUT*; the operation proceeds."
  (let* ((dialect (ignore-errors (current-evaluation-dialect)))
         (dialect-name (and dialect
                            (clautolisp.autolisp-reader:autolisp-dialect-name dialect)))
         (mode (or (and dialect
                        (ignore-errors
                         (clautolisp.autolisp-reader:autolisp-dialect-portability-warning-mode
                          dialect)))
                   :warn)))
    (unless (or *internal-sysvar-read*
                (member dialect-name '(:clautolisp :lax)))
      (let ((message (%portability-diagnostic
                      "clautolisp-sysvar"
                      (%portability-warning-location nil)
                      name (or dialect-name "default") vendor-note)))
        (when (eq mode :error)
          (signal-autolisp-runtime-error :non-portable-construct "~A" message))
        (unless (gethash name *clautolisp-sysvar-warnings-seen*)
          (setf (gethash name *clautolisp-sysvar-warnings-seen*) t)
          (format *error-output* "~&~A~%" message))))))

;;; --- vendor-only operators out of their dialect --------------------------
;;; deferred-clautolisp-out-of-dialect-warnings; the register entry
;;; "vendor-operator" (portability.lisp) is the specification of this notice.

(defun %warn-out-of-dialect-p (context)
  "False only when the AutoLISP variable *AUTOLISP-WARN-OUT-OF-DIALECT* is
BOUND to NIL -- (setq *AUTOLISP-WARN-OUT-OF-DIALECT* nil). Unbound means the
default, on: an AutoLISP variable nobody set reads as NIL, so an unset one
cannot be what silences. Re-read at each decision, like
*AUTOLISP-FILE-ENCODING*, so setting it takes effect at once."
  (let ((symbol (ignore-errors (find-autolisp-symbol "*AUTOLISP-WARN-OUT-OF-DIALECT*"))))
    (if (null symbol)
        t
        (multiple-value-bind (value boundp)
            (ignore-errors (lookup-variable symbol context))
          (or (not boundp) value)))))

(defun %vendor-operator-silent-p (owner dialect &optional name)
  "True when a call to an operator OWNER alone provides is silent under
DIALECT: under --lax, and under any dialect of the owner's PRODUCT (matched on
the product, so bricscad-mac and bricscad-v25 are BricsCAD too), and under
--clautolisp when NAME is an operator clautolisp adopts
(*CLAUTOLISP-ADOPTED-OPERATORS*). Strict and clautolisp otherwise warn: strict
is the portable subset, clautolisp is strict plus clautolisp's own extensions,
not the vendors' (spec ch.25 case 1)."
  (or (null dialect)
      (eq :lax (clautolisp.autolisp-reader:autolisp-dialect-name dialect))
      (eq owner (clautolisp.autolisp-reader:autolisp-dialect-product dialect))
      (and name
           (clautolisp-adopted-operator-p name)
           (eq :clautolisp (clautolisp.autolisp-reader:autolisp-dialect-name dialect)))))

(defun %vendor-operator-warning-seen-p (name)
  "T when the `vendor-operator' notice already fired for NAME in this
session; records it otherwise. Kept in the session's
DOTDOT-PATH-WARNINGS-SEEN table under an `op:' key, the table-sharing
convention of the `fse:' / `case:' notices. No session reachable: never
seen (always emit)."
  (let* ((context (ignore-errors (current-evaluation-context)))
         (session (and context
                       (clautolisp.autolisp-runtime.internal::evaluation-context-session
                        context)))
         (table (and session
                     (clautolisp.autolisp-runtime.internal::runtime-session-dotdot-path-warnings-seen
                      session)))
         (key (concatenate 'string "op:" name)))
    (cond
      ((null table) nil)
      ((gethash key table) t)
      (t (setf (gethash key table) t) nil))))

(defun emit-vendor-operator-warning (subr owner)
  "The `[vendor-operator]' notice for a call of SUBR, whose operator only
OWNER (:AUTOCAD / :BRICSCAD) provides, when the active dialect is not the
owner's. Once per operator per session on *ERROR-OUTPUT*; the call proceeds.
Under PORTABILITY-WARNING-MODE :error it signals :non-portable-construct
instead, at every call. Silenced by *AUTOLISP-WARN-OUT-OF-DIALECT* = NIL."
  (let ((dialect (ignore-errors (current-evaluation-dialect))))
    (unless (%vendor-operator-silent-p owner dialect (autolisp-subr-name subr))
      (let ((context (ignore-errors (current-evaluation-context))))
        (when (%warn-out-of-dialect-p context)
          (let* ((name (autolisp-subr-name subr))
                 (mode (or (ignore-errors
                            (clautolisp.autolisp-reader:autolisp-dialect-portability-warning-mode
                             dialect))
                           :warn))
                 (message (%portability-diagnostic
                           "vendor-operator"
                           (%portability-warning-location nil)
                           name
                           (ecase owner (:autocad "AutoCAD") (:bricscad "BricsCAD"))
                           (clautolisp.autolisp-reader:autolisp-dialect-name dialect))))
            (when (eq mode :error)
              (signal-autolisp-runtime-error :non-portable-construct "~A" message))
            (unless (%vendor-operator-warning-seen-p name)
              (format *error-output* "~&~A~%" message))))))))

(defun emit-version-operator-warning (subr gates)
  "The `[version-operator]' notice for a call of SUBR when the active
dialect's product version lacks it (GATES from operator-versions.lisp).
Once per operator per session; :error mode signals :non-portable-construct.
Silenced by *AUTOLISP-WARN-OUT-OF-DIALECT* = NIL."
  (let* ((dialect (ignore-errors (current-evaluation-dialect)))
         (product (and dialect (ignore-errors
                                (clautolisp.autolisp-reader:autolisp-dialect-product dialect))))
         (version (and dialect (ignore-errors
                                (clautolisp.autolisp-reader:autolisp-dialect-version dialect))))
         (gate (%version-gate-violation gates product version)))
    (when gate
      (let ((context (ignore-errors (current-evaluation-context))))
        (when (%warn-out-of-dialect-p context)
          (destructuring-bind (gate-product since until) gate
            (let* ((name (autolisp-subr-name subr))
                   (vendor (ecase gate-product (:autocad "AutoCAD") (:bricscad "BricsCAD")))
                   (when-text (if (and since (< version since))
                                  (format nil "added in ~A ~A~D" vendor
                                          (if (eq gate-product :bricscad) "V" "") since)
                                  (format nil "removed in ~A ~A~D" vendor
                                          (if (eq gate-product :bricscad) "V" "") until)))
                   (mode (or (ignore-errors
                              (clautolisp.autolisp-reader:autolisp-dialect-portability-warning-mode
                               dialect))
                             :warn))
                   (message (%portability-diagnostic
                             "version-operator"
                             (%portability-warning-location nil)
                             name
                             (clautolisp.autolisp-reader:autolisp-dialect-name dialect)
                             when-text)))
              (when (eq mode :error)
                (signal-autolisp-runtime-error :non-portable-construct "~A" message))
              (unless (%vendor-operator-warning-seen-p (concatenate 'string "v:" name))
                (format *error-output* "~&~A~%" message)))))))))

;;; --- feet / inch / fraction distance input (DISTOF, GETDIST) -------------
;;; system-variables.issue: DISTOF ignored its MODE and GETDIST read only
;;; decimals. Autodesk documents DISTOF as RTOS's complement, taking the
;;; LUNITS modes, with modes 3 and 4 PARSED EQUIVALENTLY -- engineering and
;;; architectural forms accepted for either (autolisp-spec, distof Notes).

(defun %parse-unsigned-decimal (text)
  "TEXT as a non-negative rational when it is digits with at most one `.'
and at least one digit (\"18\", \"5.50\", \".5\", \"5.\"), else NIL."
  (let ((dot (position #\. text)))
    (when (and (plusp (length text))
               (every (lambda (c) (or (digit-char-p c) (char= c #\.))) text)
               (<= (count #\. text) 1)
               (some #'digit-char-p text))
      (let ((int (subseq text 0 (or dot (length text))))
            (frac (if dot (subseq text (1+ dot)) "")))
        (+ (if (plusp (length int)) (parse-integer int) 0)
           (if (plusp (length frac))
               (/ (parse-integer frac) (expt 10 (length frac)))
               0))))))

(defun %parse-mixed-number (text)
  "TEXT as a non-negative rational in the forms RTOS modes 3-5 print and a
user types: a decimal (\"5.5\"), a fraction (\"1/2\"), or a whole number and a
fraction joined by a space or a hyphen (\"5 1/2\", \"5-1/2\" -- the UNITMODE 0
and 1 forms). NIL for anything else."
  (let* ((text (string-trim " " text))
         (slash (position #\/ text)))
    (if (null slash)
        (%parse-unsigned-decimal text)
        (let* ((joint (position-if (lambda (c) (member c '(#\Space #\-))) text
                                   :end slash :from-end t))
               (whole-text (if joint (string-trim " " (subseq text 0 joint)) ""))
               (numer-text (subseq text (if joint (1+ joint) 0) slash))
               (denom-text (subseq text (1+ slash))))
          (when (and (every #'digit-char-p numer-text) (plusp (length numer-text))
                     (every #'digit-char-p denom-text) (plusp (length denom-text))
                     (every #'digit-char-p whole-text))
            (let ((denom (parse-integer denom-text)))
              (unless (zerop denom)
                (+ (if (plusp (length whole-text)) (parse-integer whole-text) 0)
                   (/ (parse-integer numer-text) denom)))))))))

(defun parse-autolisp-distance (text mode)
  "Parse the distance TEXT the way DISTOF does for LUNITS MODE 3, 4
(engineering / architectural, accepted alike) or 5 (fractional); a double
in drawing units (inches for 3/4), or NIL when TEXT is not in that form.
Modes 1 and 2 (decimal, scientific) are the caller's own decimal parser.

  3, 4:  [-] [FEET'] [-] [INCHES] [\"]   e.g. 1'-5 1/2\" 1'-5.50\" 1'6\" 8'
         -1/2\" 17.5   FEET may be decimal; INCHES as %PARSE-MIXED-NUMBER
  5:     [-] WHOLE [ N/D ] | N/D | decimal   e.g. 17 1/2  17-1/2  1/2"
  (let* ((text (string-trim '(#\Space #\Tab) (or text "")))
         (negative (and (plusp (length text)) (char= (char text 0) #\-)))
         (body (string-trim '(#\Space) (if negative (subseq text 1) text)))
         (value
           (case mode
             ((3 4)
              (let* ((tick (position #\' body))
                     (feet (if tick (%parse-unsigned-decimal
                                     (string-trim " " (subseq body 0 tick)))
                               0))
                     (rest (string-trim " " (if tick (subseq body (1+ tick)) body))))
                (when (and (plusp (length rest)) (char= (char rest 0) #\-) tick)
                  (setf rest (string-trim " " (subseq rest 1))))
                (when (and (plusp (length rest))
                           (char= (char rest (1- (length rest))) #\"))
                  (setf rest (string-trim " " (subseq rest 0 (1- (length rest))))))
                (let ((inches (if (zerop (length rest))
                                  (and tick 0)
                                  (%parse-mixed-number rest))))
                  (when (and feet inches (plusp (length body)))
                    (+ (* 12 feet) inches)))))
             (5 (%parse-mixed-number body)))))
    (when value
      (coerce (if negative (- value) value) 'double-float))))

;;; --- text extents: TEXTBOX and the TEXT bounding box --------------------
;;; Measured, not approximated: *STANDARD-GLYPH-METRICS* (text-metrics.lisp,
;;; generated from TEXTBOX on AutoCAD 2022 and BricsCAD). It replaces one 0.6
;;; width ratio for every character -- 10 x M and 10 x i measured alike, 6.0;
;;; the vendors say 11.43 and 2.92.

(defun %glyph-metrics (char)
  "#(LEFT-BEARING INK-RIGHT ADVANCE INK-BOTTOM INK-TOP) of CHAR at height 1.
A character outside printable ASCII takes `n''s metrics: the font is not
known for it, and a lowercase letter's is the least surprising guess."
  (let ((code (char-code char)))
    (or (and (< 31 code 127) (aref *standard-glyph-metrics* code))
        (aref *standard-glyph-metrics* (char-code #\n)))))

(defun text-ink-box (string height &key (width-factor 1.0d0) bricscad)
  "The TEXTBOX of STRING at HEIGHT and WIDTH-FACTOR, as (values X0 Y0 X1 Y1
ADVANCE): the ink of its glyphs laid out by their advances, no kerning (the
vendors apply none -- six pairs measured). ADVANCE is the pen's travel, what
justification aligns.

Two reporting rules differ between the vendors, both measured:
- a box that does not straddle the baseline: BricsCAD reports the ink;
  AutoCAD reports it TOUCHING the baseline -- \" is (0, 0.354), not
  (0.646, 1.0); _ is (-0.278, 0), not (-0.278, -0.189);
- spaces: AutoCAD gives them no ink (a string of spaces is a zero box),
  BricsCAD ink up to their advance on the baseline.
BRICSCAD selects the BricsCAD rules."
  (let ((pen 0d0) (x0 nil) (y0 0d0) (x1 0d0) (y1 0d0))
    (loop for char across string
          for m = (%glyph-metrics char)
          for space-p = (char= char #\Space)
          do (when (or (not space-p) bricscad)
               (let ((left (+ pen (aref m 0)))
                     (right (+ pen (aref m 1))))
                 (if (null x0)
                     (setf x0 left x1 right y0 (aref m 3) y1 (aref m 4))
                     (setf x0 (min x0 left) x1 (max x1 right)
                           y0 (min y0 (aref m 3)) y1 (max y1 (aref m 4))))))
             (incf pen (aref m 2)))
    (unless x0
      (setf x0 0d0 x1 0d0 y0 0d0 y1 0d0))
    (unless bricscad
      (cond ((plusp y0) (setf y1 (- y1 y0) y0 0d0))
            ((minusp y1) (setf y1 0d0))))
    (let ((h (coerce height 'double-float))
          (w (coerce width-factor 'double-float)))
      (values (* x0 h w) (* y0 h) (* x1 h w) (* y1 h) (* pen h w)))))

(defun autolisp-path-has-forward-slash-ellipsis-p (path)
  "T iff PATH contains a `...' subfolder-recursion component (AutoCAD's
support/trusted-path `...' wildcard — a directory and all of its
subfolders) introduced by a FORWARD slash: a `/...' where the `...' is a
whole component (immediately followed by `/', `\\' or the string end).

The `...' wildcard is spelled with a BACK slash (`\\...') on
AutoCAD-Windows; the forward-slash spelling `/...' is accepted by
clautolisp and by AutoCAD on macOS but is NOT accepted on
AutoCAD-Windows — hence the platform-gated warning
 (dialect-platform-version-axis.issue). `.../' at the very start
 (`/...') and embedded (`a/.../b') both count; a backslash-introduced
`\\...' does not."
  (and (stringp path)
       (loop with len = (length path)
             for pos = (search "/..." path) then (search "/..." path :start2 (1+ pos))
             while pos
             for after = (+ pos 4)
             when (or (= after len)
                      (let ((c (char path after)))
                        (or (char= c #\/) (char= c #\\))))
               return t
             finally (return nil))))

(defun %forward-slash-ellipsis-warning-seen-p (path)
  "Dedup for the `/...' portability warning, keyed by the path STRING in
the session's DOTDOT-PATH-WARNINGS-SEEN table under a distinct `fse:'
namespace (so it never collides with the `..'-path dedup that shares the
table). Once-per-distinct-path per run; skipped (always emit) when no
session is reachable."
  (let* ((context (ignore-errors (current-evaluation-context)))
         (session (and context
                       (clautolisp.autolisp-runtime.internal::evaluation-context-session
                        context)))
         (table   (and session
                       (clautolisp.autolisp-runtime.internal::runtime-session-dotdot-path-warnings-seen
                        session)))
         (key     (concatenate 'string "fse:" path)))
    (cond
      ((null table) nil)
      ((gethash key table) t)
      (t (setf (gethash key table) t) nil))))

(defun emit-forward-slash-ellipsis-portability-warning (path who)
  "When PATH carries a `/...' subfolder-recursion component, emit a
`[path-slash-ellipsis]' portability warning — but ONLY when the active
dialect targets a WINDOWS platform. AutoCAD-Windows (and BricsCAD on
Windows) accept the `...' subfolder wildcard only with a back slash
 (`\\...'); the forward-slash spelling `/...' silently fails to expand
there, though it works under clautolisp and AutoCAD-mac.

Gated on the dialect's PLATFORM facet
 (dialect-platform-version-axis.issue): warns when PLATFORM is
:windows (the vendor dialects `--autocad' / `--bricscad'), silent on
:macos / :linux (`--dialect autocad-mac') and on the platform-neutral
profiles (`--strict', `--clautolisp', `--lax', whose PLATFORM is NIL).
This is the first concrete consumer of the platform axis. WHO is the
builtin name for the diagnostic prefix (e.g. \"FINDFILE\").

Deduped once per distinct PATH per run. Honours the active dialect's
PORTABILITY-WARNING-MODE: `:error' escalates a fired warning to a runtime
error (the same warning->error knob as the `..'-path warning). Advisory
otherwise; warnings go to *ERROR-OUTPUT*."
  (when (autolisp-path-has-forward-slash-ellipsis-p path)
    (let* ((dialect (ignore-errors (current-evaluation-dialect)))
           (platform (and dialect
                          (ignore-errors
                           (clautolisp.autolisp-reader:autolisp-dialect-platform dialect))))
           (mode (or (and dialect
                          (ignore-errors
                           (clautolisp.autolisp-reader:autolisp-dialect-portability-warning-mode
                            dialect)))
                     :warn)))
      (when (eq platform :windows)
        (let ((message (%portability-diagnostic
                        "path-slash-ellipsis"
                        (%portability-warning-location nil)
                        who path)))
          (when (eq mode :error)
            (signal-autolisp-runtime-error :non-portable-construct "~A" message))
          (unless (%forward-slash-ellipsis-warning-seen-p path)
            (format *error-output* "~&~A~%" message)))))))

(defun %path-case-warning-seen-p (path)
  "Dedup for the `[path-case]' warning, keyed by the path STRING in the
session's DOTDOT-PATH-WARNINGS-SEEN table under a distinct `case:'
namespace (the same table-sharing convention the `fse:' dedup uses).
Once-per-distinct-path per run; skipped (always emit) when no session is
reachable."
  (let* ((context (ignore-errors (current-evaluation-context)))
         (session (and context
                       (clautolisp.autolisp-runtime.internal::evaluation-context-session
                        context)))
         (table   (and session
                       (clautolisp.autolisp-runtime.internal::runtime-session-dotdot-path-warnings-seen
                        session)))
         (key     (concatenate 'string "case:" path)))
    (cond
      ((null table) nil)
      ((gethash key table) t)
      (t (setf (gethash key table) t) nil))))

(defun emit-path-case-portability-warning (path real who)
  "Emit a `[path-case]' warning: PATH was located only because the case
was folded, and its real name on disk is REAL. WHO is the builtin name
for the diagnostic prefix (e.g. \"LOAD\").

Called ONLY from the case-folding resolver, and only when a fold
actually happened — an exact match never warns, which is both the common
case and the one that costs nothing to check. The caller decides that;
this function does not re-examine the filesystem.

Unlike the `..' and `/...' warnings, this one does not vary by dialect:
the mismatch is between the program and the DISK, and it is equally
wrong under every dialect. It fires wherever CLAUTOLISPCASEINSENSITIVEPATHS
is 1 and a fold occurred, including under --lax, because the sysvar is
already an explicit opt-in and silencing the diagnostic too would leave
the user with no way to learn what the real names are.

This is the whole point of the feature not being a carpet to sweep
under: the run proceeds AND the developer is told which spelling would
fail on a strict filesystem. Deduped once per distinct PATH per run.
Honours the dialect's PORTABILITY-WARNING-MODE: `:error' escalates to a
runtime error. Warnings go to *ERROR-OUTPUT*."
  (let* ((dialect (ignore-errors (current-evaluation-dialect)))
         (mode (or (and dialect
                        (ignore-errors
                         (clautolisp.autolisp-reader:autolisp-dialect-portability-warning-mode
                          dialect)))
                   :warn))
         (message (%portability-diagnostic
                   "path-case"
                   (%portability-warning-location nil)
                   who path real)))
    (when (eq mode :error)
      (signal-autolisp-runtime-error :non-portable-construct "~A" message))
    (unless (%path-case-warning-seen-p path)
      (format *error-output* "~&~A~%" message))))

(defun split-usubr-lambda-list (lambda-list)
  "Walk LAMBDA-LIST and split it into the three positional groups
clautolisp's `defun' / `lambda' recognises:

  required* [`&REST' rest-param] [`/' locals*]

Return three values: REQUIRED (list of symbols), REST-PARAM (the
single symbol after `&REST', or NIL when there is none), LOCALS
(list of symbols after `/'). A bare `&' is an ordinary parameter
name, not a separator (pjb, 2026-10-23).

Errors signalled:
  :invalid-lambda-list  — LAMBDA-LIST is not a proper list.
  :invalid-rest-parameter — `&REST' is present but the following slot
    is missing, is not a single symbol, or there is more than one
    symbol between `&REST' and `/'.

The `/'-locals slot stays exactly as before for back-compat with
every existing AutoLISP defun."
  (unless (listp lambda-list)
    (signal-autolisp-runtime-error
     :invalid-lambda-list
     "AutoLISP function lambda list must be a proper list, got ~S."
     lambda-list))
  (let* ((amp-pos   (position-if #'autolisp-ampersand-symbol-p lambda-list))
         (slash-pos (position-if #'autolisp-slash-symbol-p lambda-list)))
    (when (and amp-pos slash-pos (>= amp-pos slash-pos))
      ;; `&REST' appearing AFTER `/' is meaningless: it would name a
      ;; local. Refuse it explicitly so users hit a clean error
      ;; rather than a silent mis-bind.
      (signal-autolisp-runtime-error
       :invalid-rest-parameter
       "AutoLISP lambda list: `&REST' must precede `/', got ~S."
       lambda-list))
    (let* ((required (subseq lambda-list 0 (or amp-pos slash-pos
                                               (length lambda-list))))
           (rest-end (or slash-pos (length lambda-list)))
           (rest-slice (when amp-pos
                         (subseq lambda-list (1+ amp-pos) rest-end)))
           (locals (if slash-pos
                       (subseq lambda-list (1+ slash-pos))
                       '())))
      (when amp-pos
        (unless (= 1 (length rest-slice))
          (signal-autolisp-runtime-error
           :invalid-rest-parameter
           "AutoLISP lambda list: `&REST' must be followed by exactly one symbol, got ~S."
           rest-slice))
        (unless (typep (first rest-slice) 'autolisp-symbol)
          (signal-autolisp-runtime-error
           :invalid-rest-parameter
           "AutoLISP lambda list: rest-parameter after `&REST' must be a symbol, got ~S."
           (first rest-slice))))
      (values required
              (when amp-pos (first rest-slice))
              locals))))

(defun usubr-lambda-list-split (function)
  "SPLIT-USUBR-LAMBDA-LIST for FUNCTION, computed once and remembered.

Returns the same three values as SPLIT-USUBR-LAMBDA-LIST. A lambda list
does not change after the function object exists, so re-walking it on
every call — two POSITION-IFs, up to three SUBSEQs and the validation —
was work repeated to reach an answer already known. It showed up as
POSITION-IF at 7% of a call-dominated profile.

Only successful splits are remembered. A malformed lambda list keeps
signalling on every call, exactly as before: memoising the failure, or
computing this eagerly in the constructor, would move the diagnostic from
the call to the definition, which is a behaviour change."
  (let ((split (clautolisp.autolisp-runtime.internal::autolisp-usubr-lambda-list-split
                function)))
    (if split
        (values (first split) (second split) (third split))
        (multiple-value-bind (required rest-param locals)
            (split-usubr-lambda-list (autolisp-usubr-lambda-list function))
          (setf (clautolisp.autolisp-runtime.internal::autolisp-usubr-lambda-list-split
                 function)
                (list required rest-param locals))
          (values required rest-param locals)))))

(defun check-usubr-arity (name req-count rest-p arguments)
  "Signal :WRONG-NUMBER-OF-ARGUMENTS when ARGUMENTS does not fit a function
named NAME with REQ-COUNT required formals (and a rest parameter when REST-P).
One statement of the rule and its messages, shared by BIND-USUBR-FRAME and the
lexical fork, which binds no frame but must refuse the same calls in the same
words."
  (let ((arg-count (length arguments)))
    (cond
      (rest-p
       ;; Variadic: at least REQ-COUNT arguments are needed, no
       ;; upper bound. Excess arguments gather into REST-PARAM as
       ;; a proper list (NIL when there are exactly REQ-COUNT
       ;; arguments, matching `(princ)' / `(princ x)' / `(princ x
       ;; fh)' behavior the extension was designed to emulate).
       (when (< arg-count req-count)
         (signal-autolisp-runtime-error
          :wrong-number-of-arguments
          "AutoLISP function ~A expects at least ~D arguments, got ~D."
          name
          req-count
          arg-count)))
      (t
       (unless (= req-count arg-count)
         (signal-autolisp-runtime-error
          :wrong-number-of-arguments
          "AutoLISP function ~A expects ~D arguments, got ~D."
          name
          req-count
          arg-count))))))

(defun bind-usubr-frame (function arguments context)
  (multiple-value-bind (required rest-param locals)
      (usubr-lambda-list-split function)
    (check-usubr-arity (autolisp-usubr-name function)
                       (length required)
                       rest-param
                       arguments)
    (push-dynamic-frame context)
    (loop for symbol in required
          for value in arguments
          do (bind-dynamic-variable symbol value context))
    (when rest-param
      (bind-dynamic-variable rest-param
                             (subseq arguments (length required))
                             context))
    (dolist (symbol locals)
      (bind-dynamic-variable symbol nil context))))

(defparameter *autolisp-trace-p* nil
  "When non-nil, every call into call-autolisp-function-in-context
emits an indented trace line on entry and exit. Toggle via the
clautolisp CLI's --trace flag, or set directly from user code.
For per-symbol filtering instead of session-wide instrumentation
see `*autolisp-traced-symbols*' and the TRACE / UNTRACE special
operators.")

(defparameter *autolisp-trace-depth* 0
  "Indentation level for the trace printer. Incremented on entry,
decremented on exit; visible as leading spaces in trace output.")

(defparameter *autolisp-trace-stream* nil
  "Stream the tracer writes to. nil means *trace-output*.")

(defparameter *autolisp-traced-symbols* (make-hash-table :test 'equal)
  "Upcased AutoLISP function-name strings whose invocations are
traced even when *autolisp-trace-p* is nil. Populated by the
TRACE special operator and emptied by UNTRACE called with no
arguments. Anonymous functions (lambdas without DEFUN) can't be
selected this way — they fall back to the session-wide
*autolisp-trace-p* flag.")

(defun autolisp-trace-stream ()
  (or *autolisp-trace-stream* *trace-output*))

(defun autolisp-function-name-for-trace (function)
  (cond
    ((typep function 'autolisp-subr)  (autolisp-subr-name function))
    ((typep function 'autolisp-usubr) (or (autolisp-usubr-name function) "<lambda>"))
    (t (format nil "~S" function))))

(declaim (inline autolisp-function-trace-p))
(defun autolisp-function-trace-p (function)
  "T iff FUNCTION's invocation should be traced — either the
session-wide *autolisp-trace-p* flag is on, or the function has
a name that's been registered via the TRACE special operator.
Anonymous lambdas (no name) fall through to the session-wide
flag only."
  (or *autolisp-trace-p*
      ;; The empty-table test comes FIRST and is the point of it. Nothing
      ;; is traced in the overwhelmingly common case, yet this ran an
      ;; EQUAL hash — i.e. hashed a name STRING — on every single call to
      ;; learn that. HASH-TABLE-COUNT is a slot read, and an empty table
      ;; can only answer NIL, so the two are equivalent.
      (and (plusp (hash-table-count *autolisp-traced-symbols*))
           (let ((name (cond ((typep function 'autolisp-subr)
                              (autolisp-subr-name function))
                             ((typep function 'autolisp-usubr)
                              (autolisp-usubr-name function)))))
             (and name (gethash name *autolisp-traced-symbols*))))))

(defun autolisp-format-trace-value (value)
  ;; Compact one-line printer for trace-value display. Strings keep
  ;; their quotes; other values get princ'd via existing helpers
  ;; where available, falling back to ~S so even unfamiliar carriers
  ;; render readably.
  (cond
    ((null value) "nil")
    ((eq value t) "T")
    ((typep value 'autolisp-string)
     (format nil "~S" (autolisp-string-value value)))
    ((typep value 'autolisp-symbol)
     (autolisp-symbol-name value))
    ((numberp value) (format nil "~A" value))
    ((consp value)
     (let ((items (loop for cell on value
                        collect (autolisp-format-trace-value (car cell))
                        until (atom (cdr cell)))))
       (format nil "(~{~A~^ ~})" items)))
    (t (format nil "~S" value))))

(defun autolisp-trace-prefix ()
  (make-string (* 2 *autolisp-trace-depth*) :initial-element #\Space))

(defun autolisp-trace-enter (function arguments)
  (let ((stream (autolisp-trace-stream)))
    (format stream "~&~A-> (~A~{ ~A~})~%"
            (autolisp-trace-prefix)
            (autolisp-function-name-for-trace function)
            (mapcar #'autolisp-format-trace-value arguments))
    (force-output stream)))

(defun autolisp-trace-exit (function result)
  (let ((stream (autolisp-trace-stream)))
    (format stream "~&~A<- ~A => ~A~%"
            (autolisp-trace-prefix)
            (autolisp-function-name-for-trace function)
            (autolisp-format-trace-value result))
    (force-output stream)))

(defun call-autolisp-function-in-context (function context &rest arguments)
  ;; Lambda-form coercion: when FUNCTION is a literal
  ;; (LAMBDA ARGS BODY...) list — typically the value of a
  ;; parameter that received `(function (lambda …))' — wrap it
  ;; into a USUBR right here, so the dynamic context at the call
  ;; site (and not the original FUNCTION form's site) is what
  ;; gets captured. This makes the lisp-1 parameter-shadowing
  ;; path (issue function-value.issue) work without changing the
  ;; surface semantics of FUNCTION ≡ QUOTE.
  (cond ((lambda-form-p function)
         (setf function (eval-lambda-form (rest function) context)))
        ;; A list function (DEFUN-Q's value): (LAMBDA-LIST . BODY) is what
        ;; EVAL-LAMBDA-FORM takes. Its source site is the list itself, so
        ;; repeated calls share one compile decision.
        ((list-function-p function)
         (setf function (eval-lambda-form function context))))
  (let ((clautolisp.autolisp-runtime.internal::*active-evaluation-context* context)
        ;; Capture the trace decision ONCE on entry. Per-symbol
        ;; trace state can change mid-call (e.g. the traced
        ;; function itself runs UNTRACE on its own name) but the
        ;; enter/exit lines must agree on whether this call is
        ;; instrumented or the depth counter will skew.
        (trace-this-call (autolisp-function-trace-p function)))
    (when trace-this-call
      (autolisp-trace-enter function arguments)
      (incf *autolisp-trace-depth*))
    (let ((result
            (cond
              ((typep function 'autolisp-subr)
               (let ((*autolisp-call-stack*
                      (cons (cons :subr
                                  (cons (autolisp-subr-name function) arguments))
                            *autolisp-call-stack*)))
                 ;; A vendor-only operator out of its dialect: one slot test
                 ;; for every portable call (the slot is NIL), the notice at
                 ;; the first call of a vendor's. Interpreted and compiled
                 ;; calls both come through here.
                 (let ((owner (autolisp-subr-owner function)))
                   (when owner
                     (emit-vendor-operator-warning function owner)))
                 ;; An operator the dialect's product VERSION lacks.
                 (let ((gate (autolisp-subr-version-gate function)))
                   (when gate
                     (emit-version-operator-warning function gate)))
                 (handler-case
                     (apply (autolisp-subr-function function) arguments)
                   (autolisp-runtime-error (condition)
                     (when trace-this-call
                       (decf *autolisp-trace-depth*)
                       (autolisp-trace-exit function (format nil "<error: ~A>" condition)))
                     (error condition))
                   (error (condition)
                     (when trace-this-call
                       (decf *autolisp-trace-depth*)
                       (autolisp-trace-exit function (format nil "<host-error: ~A>" condition)))
                     (error 'autolisp-runtime-error
                            :code :subr-call-host-error
                            :message (format nil
                                             "Common Lisp error while calling AutoLISP subr ~A: ~A"
                                             (autolisp-subr-name function)
                                             condition)
                            :details (list :subr (autolisp-subr-name function)
                                           :condition condition)
                            :call-stack (current-autolisp-call-stack))))))
              ;; The LEXICAL fork (lexical-locals-escape-analysis): no frame
              ;; is pushed, because its formals and /-locals are Common Lisp
              ;; variables; it checks its own arity with the same rule and
              ;; words as BIND-USUBR-FRAME. Never under a debug session --
              ;; the debugger reads and writes frame bindings at a stop, and
              ;; this fork has none to show it.
              ((and (not *debugging*)
                    (typep function 'autolisp-usubr)
                    (functionp (autolisp-usubr-lexical-body function)))
               (let ((*autolisp-call-stack*
                      (cons (cons :usubr
                                  (cons (or (autolisp-usubr-name function) "<lambda>")
                                        arguments))
                            *autolisp-call-stack*)))
                 (funcall (autolisp-usubr-lexical-body function) context arguments)))
              ((typep function 'autolisp-usubr)
               ;; Two-bodies dispatch (clautolisp-debugger plan §3a,
               ;; revised by design note DN-2): while a debug session is
               ;; active on this thread (*DEBUGGING*), a function that HAS
               ;; an instrumented body runs it; otherwise it runs its
               ;; plain body. Selection is PER FUNCTION, not propagated
               ;; along the call path: *DEBUGGING* is NOT rebound here, so
               ;; an instrumented function is debugged wherever it is
               ;; called from — including through an uninstrumented
               ;; library function, a higher-order function, or a builtin
               ;; — and an uninstrumented function always runs plain. With
               ;; no session active *DEBUGGING* is NIL and this reduces to
               ;; the original plain-body path at no cost.
               (let* (;; Which of the four bodies runs.
                      ;;
                      ;; Debuggability still wins over speed where the
                      ;; two compete -- an instrumented body must run
                      ;; under a debug session or stepping and
                      ;; breakpoints would stop working on any function
                      ;; hot enough to have been compiled. What changed
                      ;; is that this is no longer a choice between
                      ;; debuggable and compiled: the transpiler can
                      ;; compile an INSTRUMENTED body too, so a debug
                      ;; session gets both. The order is therefore
                      ;; instrumented-and-compiled, then instrumented,
                      ;; then compiled, then plain.
                      (instrumented-body
                       (and *debugging*
                            (or (autolisp-usubr-instrumented-body function)
                                (maybe-instrument-usubr function))))
                      (compiled-body
                       (if instrumented-body
                           (maybe-compile-instrumented-usubr function)
                           (and (not *debugging*)
                                (maybe-compile-usubr function))))
                      (selected-body
                       (if *debugging*
                           (or instrumented-body
                               ;; The instrumented fork is woven lazily on
                               ;; this function's first call under a debug
                               ;; session (compiled-eval model), just above:
                               ;; stepping/breakpoints ride on it, and code
                               ;; defined before the session becomes
                               ;; debuggable without a separate
                               ;; instrument-on-defun pass. No cost when not
                               ;; debugging (*DEBUGGING* NIL short-circuits).
                               (autolisp-usubr-body function))
                           (autolisp-usubr-body function))))
                 (let ((*autolisp-call-stack*
                        (cons (cons :usubr
                                    (cons (or (autolisp-usubr-name function) "<lambda>")
                                          arguments))
                              *autolisp-call-stack*)))
                   ;; BIND-USUBR-FRAME signals its wrong-number-of-arguments
                   ;; error BEFORE pushing the frame, so it must stay OUTSIDE
                   ;; the unwind-protect: with it inside, an unwind from that
                   ;; error popped a frame that was never pushed — the
                   ;; CALLER's — silently dropping the caller's bindings, so
                   ;; after a *caught* arity error (vl-catch-all-apply, or a
                   ;; debugger resume) the caller's variables resolved to
                   ;; stale outer values (the infinite fact recursion,
                   ;; error-while-debugging follow-up). Once it returns, the
                   ;; frame provably exists and the pop pairs with it.
                   (bind-usubr-frame function arguments context)
                   (unwind-protect
                        ;; The compiled fork runs HERE and nowhere else:
                        ;; inside the frame BIND-USUBR-FRAME just pushed
                        ;; and inside the same unwind-protect, so it sees
                        ;; the parameters bound exactly as the plain body
                        ;; does and unwinds the same way. Compiling the
                        ;; body changes how the body is evaluated, not
                        ;; what it is evaluated in.
                        (if compiled-body
                            (funcall compiled-body context)
                            (autolisp-eval-progn selected-body context))
                     (pop-dynamic-frame context)))))
              (t
               (signal-autolisp-runtime-error
                :invalid-function-object
                "Expected an AutoLISP function object, got ~S."
                function)))))
      (when trace-this-call
        (decf *autolisp-trace-depth*)
        (autolisp-trace-exit function result))
      result)))

(defun synchronize-process-environment ()
  "Anchor the engine to the LIVE process: its cwd, and its path frame.

TWO HALVES, AND THEY MUST NOT BE SEPARATED -- which is exactly what
went wrong (windows-msys-paths-in-autolisp-load-alfe.issue).

  1. THE CWD. *AUTOLISP-CURRENT-DIRECTORY* and the support paths are
     captured from (truename \".\") at image-DUMP time, so a saved
     executable would resolve relative LOAD / OPEN / FINDFILE against
     the BUILD directory rather than where the user launched it.
     Common Lisp's *DEFAULT-PATHNAME-DEFAULTS* is kept in agreement so
     bare CL merges match.

  2. THE RUN FRAME. The mapping layer distinguishes the frame the Lisp
     was BUILT in from the one it RUNS in. *RUN-ENVIRONMENT* defaults
     to the build frame, and on a mingw-SBCL-under-MSYS2 host the build
     frame carries the native drive-style override -- so until the run
     frame is detected, an MSYS2 path like \"/c/Users/...\" maps to
     nothing and LOAD reports it missing.

WHY THIS IS ONE FUNCTION AND NOT TWO. Both halves used to live in the
clautolisp TOOL's startup, where an embedder could not call them. alfe
mirrored the first half into its own backend -- comment and issue
reference included -- and not the second, so `alfe --clautolisp' could
not open a /c/... path that `clautolisp' opened fine. pjb, 2026-09-16:
\"In general we should get strictly the same semantics, unless an
exception is specified and documented.\" Duplicated startup is how the
semantics drifted; one function that every entry point calls is the
repair. Adding a third entry point should mean calling this, not
copying it.

Safe and idempotent on every host: on macOS and Linux the run frame is
the identity environment and the mapping layer short-circuits."
  (let ((cwd (ignore-errors (uiop:getcwd))))
    (when cwd
      (setf *default-pathname-defaults* cwd)
      (set-autolisp-current-directory cwd)
      (set-autolisp-support-paths (list (namestring cwd)))))
  (ignore-errors (clautolisp.pathname-mapping:initialize-run-environment))
  (values))

(defun self-evaluating-runtime-value-p (object)
  (or (null object)
      (typep object '(signed-byte 64))
      (typep object 'double-float)
      (typep object 'autolisp-string)
      (typep object 'autolisp-file)
      (typep object 'autolisp-ename)
      (typep object 'autolisp-pickset)
      (typep object 'autolisp-subr)
      (typep object 'autolisp-usubr)
      (typep object 'autolisp-catch-all-error)
      (typep object 'autolisp-variant)
      (typep object 'autolisp-safearray)
      (typep object 'autolisp-vla-object)))

(defun special-operator-name (operator)
  (and (typep operator 'autolisp-symbol)
       (string-upcase (autolisp-symbol-name operator))))

(defun autolisp-eval-progn (forms &optional (context (current-evaluation-context)))
  (let ((result nil))
    (dolist (form forms result)
      (setf result (autolisp-eval form context)))))

(defun autolisp-compiled-eval (form &optional (context (current-evaluation-context)))
  "Evaluate a TOP-LEVEL FORM through the compiled-eval model
(debugger-public-interface issue): (eval expr) == (funcall (clal-compile nil
`(lambda () ,expr))). Under an active debug session with instrumentation enabled,
FORM is wrapped in a nullary usubr which the apply boundary instruments, so the
poll points inside FORM fire — a top-level (/ 0) or (setq x (buggy)) stops at a
real frame and can be stepped. With no session (all normal runs and tests) this
is plain AUTOLISP-EVAL at full speed — the wrap is never built."
  (if (and *debugging* *debug-instrumentation-enabled*)
      (let ((usubr (make-autolisp-usubr "<toplevel>" '() (list form) context)))
        (call-autolisp-function-in-context usubr context))
      (autolisp-eval form context)))

(defun autolisp-eval-toplevel-progn (forms &optional (context (current-evaluation-context)))
  "Evaluate FORMS as a sequence of TOP-LEVEL forms through AUTOLISP-COMPILED-EVAL
(so LOAD and the REPL get instrumentable top-level forms under a debug session),
returning the last form's value. Outside a session this is AUTOLISP-EVAL-PROGN."
  (let ((result nil))
    (dolist (form forms result)
      (setf result (autolisp-compiled-eval form context)))))

(defun eval-quote-form (arguments context)
  (declare (ignore context))
  (unless (= (length arguments) 1)
    (signal-autolisp-runtime-error
     :wrong-number-of-arguments
     "QUOTE expects exactly one argument, got ~D."
     (length arguments)))
  (first arguments))

(defun eval-setq-form (arguments context)
  ;; (setq) is an error on both products, as an odd count is (case 230).
  (unless (and arguments (evenp (length arguments)))
    (signal-autolisp-runtime-error
     :invalid-setq-arguments
     "SETQ expects pairs of a symbol and a value, got ~D argument~:P."
     (length arguments)))
  (let ((result nil)
        ;; Source-aware-defun-documentation: the parser's preceding-doc
        ;; (if any) belongs to the *first* name in a multi-pair setq.
        ;; The remaining pairs apply the no-block rule independently.
        (preceding-text (current-form-preceding-doc))
        (first-pair-p t))
    (loop for (symbol-form value-form) on arguments by #'cddr
          do (unless (typep symbol-form 'autolisp-symbol)
               (signal-autolisp-runtime-error
                :invalid-setq-place
                "SETQ place must be an AutoLISP symbol, got ~S."
                symbol-form))
             (setf result (autolisp-eval value-form context))
             (set-variable symbol-form result context)
             ;; Apply the setq update rule from
             ;; source-aware-defun-documentation:
             ;;   preceding ;|…|; → install (:variable "TEXT")
             ;;   no preceding block, current doc is (:function _)
             ;;                    → clear (function-doc no longer applies)
             ;;   no preceding block, current doc is nil
             ;;                    → leave nil
             ;;   no preceding block, current doc is (:variable _)
             ;;                    → leave it (plain mutation does not
             ;;                      erase a documented variable)
             ;; Only the FIRST pair sees the parse-tree's preceding-doc;
             ;; subsequent pairs in a multi-pair setq behave as if no
             ;; block preceded them.
             (let ((block-text (and first-pair-p preceding-text)))
               (cond
                 (block-text
                  (set-binding-doc symbol-form
                                   (list :variable block-text)
                                   context))
                 (t
                  (let ((current (lookup-documentation symbol-form context)))
                    (when (and (consp current) (eq (car current) :function))
                      (set-binding-doc symbol-form nil context))))))
             (setf first-pair-p nil))
    result))

(defun eval-set-form (arguments context)
  ;; (set 'foo VALUE)  — like SETQ but the place form is evaluated.
  ;; AutoLISP's SET takes exactly two arguments (one symbol-producing
  ;; form + one value form); the pair-iteration shape of SETQ is
  ;; not a feature of SET in any documented dialect.
  (unless (= 2 (length arguments))
    (signal-autolisp-runtime-error
     :wrong-number-of-arguments
     "SET expects two arguments, got ~D."
     (length arguments)))
  (let* ((place-result (autolisp-eval (first arguments) context))
         (value-result (autolisp-eval (second arguments) context)))
    (set-autolisp-place place-result value-result context)))

(defun set-autolisp-place (place value context)
  "Assign VALUE to the variable PLACE names, and return VALUE.

PLACE and VALUE are already EVALUATED -- SET evaluates its place form,
which is the whole difference from SETQ. Extracted so the compiler
calls this rule instead of restating it: the check that a place is a
symbol, its diagnostic, and the SET's value are three decisions, and
three decisions restated are three things that can drift."
  (unless (typep place 'autolisp-symbol)
    (signal-autolisp-runtime-error
     :invalid-set-place
     "SET place must evaluate to an AutoLISP symbol, got ~S."
     place))
  (set-variable place value context)
  value)

(defun eval-trace-form (arguments context)
  ;; (trace foo bar)  — symbol-name arguments are taken bare (not
  ;; evaluated), upcased, and added to *autolisp-traced-symbols*.
  ;; Returns the last symbol traced (the SETQ "current value"
  ;; idiom). Autodesk's reference page documents single-symbol
  ;; calls; clautolisp accepts a variadic form for ergonomic
  ;; (trace a b c) at the REPL.
  (declare (ignore context))
  (let ((last-symbol nil))
    (dolist (arg arguments)
      (unless (typep arg 'autolisp-symbol)
        (signal-autolisp-runtime-error
         :invalid-trace-argument
         "TRACE argument must be a bare symbol, got ~S." arg))
      (setf (gethash (autolisp-symbol-name arg) *autolisp-traced-symbols*) t)
      (setf last-symbol arg))
    last-symbol))

(defun eval-untrace-form (arguments context)
  ;; (untrace foo bar)  — remove each named symbol from the trace
  ;; set. (untrace) with no arguments clears the whole set — a
  ;; common extension over Autodesk's single-symbol form, useful
  ;; at the REPL to wipe out a noisy trace session.
  (declare (ignore context))
  (cond
    ((null arguments)
     (clrhash *autolisp-traced-symbols*)
     nil)
    (t
     (let ((last-symbol nil))
       (dolist (arg arguments)
         (unless (typep arg 'autolisp-symbol)
           (signal-autolisp-runtime-error
            :invalid-untrace-argument
            "UNTRACE argument must be a bare symbol, got ~S." arg))
         (remhash (autolisp-symbol-name arg) *autolisp-traced-symbols*)
         (setf last-symbol arg))
       last-symbol))))

;;; --- COMMAND / COMMAND-S (deferred-command-special-form issue) ------
;;;
;;; Autodesk classifies COMMAND as a special form (autolisp-spec ch.3,
;;; "Special Form Entry: COMMAND"): it is the canonical channel from
;;; AutoLISP into the host CAD's command engine. clautolisp evaluates
;;; every argument, normalizes each value to a command-line *token
;;; string* per the spec's input rules, and routes the whole token
;;; sequence through the active HAL backend's HOST-COMMAND method.
;;;
;;; Token normalization ("as a user types it at the CAD prompt"):
;;;   string   -> itself, verbatim. "" is the RETURN token and the
;;;               one-backslash string "\\" is the PAUSE token — both
;;;               pass through unchanged; the backend interprets them.
;;;   integer  -> its decimal spelling ("42").
;;;   real     -> its AutoLISP princ spelling ("3.14", no CL marker).
;;;   point    -> a proper list of 2 or 3 numbers, formatted as the
;;;               comma-separated coordinates a user would type
;;;               ("1.0,2.0" / "1.0,2.0,3.0").
;;;   ename    -> the entity handle text (entity-selection input).
;;;   pickset  -> the live selection-set value itself, un-normalized —
;;;               vendor COMMAND accepts a selection set wherever a
;;;               command prompts for object selection (the classic
;;;               (command "._erase" ss "") idiom); it has no textual
;;;               spelling, so the backend receives the object.
;;;   others   -> :invalid-command-argument (nil included: vendor
;;;               AutoLISP rejects nil command input too).
;;;
;;; The runtime cannot name the HOST-COMMAND generic directly — the
;;; autolisp-host system depends on autolisp-runtime, not the other
;;; way around — so routing goes through *HOST-COMMAND-FUNCTION*, a
;;; funcallable of (host token-list) the autolisp-host module installs
;;; at load time (same pattern as *default-runtime-host*).

(defparameter *host-command-function* nil
  "Funcallable of (HOST TOKEN-LIST) that delivers a normalized
COMMAND token sequence to the HAL backend HOST. The autolisp-host
module installs #'HOST-COMMAND here when loaded; tests may rebind
it to capture routed tokens without a host system.")

(defvar *command-synchronous-p* nil
  "True while the tokens of a COMMAND-S are delivered to the host. AutoCAD
refuses an unknown command name there with an error, where COMMAND returns
nil (deferred-error-catalogue-command, case 389).")

(defun autolisp-format-real (value)
  "The host-independent AutoLISP spelling of a real VALUE: the double-float
PRINC form with the CL float-type marker elided and any exponent normalised
to a lowercase `e', an unsigned `+', and no leading zeros. This is the single
source of truth for princ/prin1/rtos-decimal/command-token real formatting.

Without the normalisation the spelling is host-dependent: for 1e20 SBCL
prints `1.0e20' while CCL prints `1.0E+20', and for 1e-8 SBCL `1.0e-8' vs
CCL `1.0E-8'. Binding *READ-DEFAULT-FLOAT-FORMAT* only elides the type
marker; it does not unify the exponent case/sign/padding. We post-process so
both hosts agree on the SBCL-canonical form (float-printer-omits-double-float
-marker; ccl-suite-failures.issue). An infinity is inf.0 / -inf.0, as AutoCAD
2022 and BricsCAD print it."
  (when (clautolisp.autolisp-reader:autolisp-infinity-p value)
    (return-from autolisp-format-real (if (minusp value) "-inf.0" "inf.0")))
  (when (clautolisp.autolisp-reader:autolisp-nan-p value)
    (return-from autolisp-format-real (%format-nan value)))
  (let* ((d (coerce value 'double-float))
         (s (let ((*read-default-float-format* 'double-float))
              (princ-to-string d)))
         (pos (position-if (lambda (c)
                             (member c '(#\e #\E #\d #\D #\s #\S #\f #\F #\l #\L)))
                           s)))
    (if (null pos)
        s
        (let* ((mantissa (subseq s 0 pos))
               (exp      (subseq s (1+ pos)))
               (neg      (and (plusp (length exp)) (char= (char exp 0) #\-)))
               (digits   (string-left-trim "0" (string-left-trim "+-" exp))))
          (when (zerop (length digits)) (setf digits "0"))
          (concatenate 'string mantissa "e" (if neg "-" "") digits)))))

;;; --- Real printing per product (dialect-platform-version-axis) -------------
;;;
;;; Measured (probe-versions, 2026-10-25; probe:suite AutoCAD 2022 job
;;; 17450478986, BricsCAD V26 macOS 17450478987, V25 Windows 17450350668):
;;;   AutoCAD   C %.6g, with ".0" added to a mantissa that has no point:
;;;             0.333333  1.0e+06  1.23457e+07  1.0e-05  100.0
;;;   BricsCAD  C %.15g, with ".0" added only when there is neither a point
;;;             nor an exponent: 0.333333333333333  1000000.0  1e+15  1e-05
;;; and clautolisp's own spelling (AUTOLISP-FORMAT-REAL) for clautolisp,
;;; strict and lax (pjb, 2026-10-25: "keep the 3 variants ... in strict, use
;;; clautolisp format, just as in lax"). BricsCAD V18.1's "tiny doubles print
;;; 0.0" is not what either prints today.

(defun %c-g-format (value precision)
  "VALUE as C's printf %.<PRECISION>g writes it: PRECISION significant digits
of the double's exact value, fixed notation when the decimal exponent X is in
[-4, PRECISION), else scientific; trailing zeros (and a trailing point)
removed; the exponent signed, with at least two digits."
  (let ((d (coerce value 'double-float)))
    (if (zerop d)
        (if (minusp (float-sign d)) "-0" "0")
        (let* ((r (abs (rational d)))
               (x (floor (log (coerce r 'double-float) 10d0))))
          ;; exact: 10^x <= r < 10^(x+1)
          (loop while (< r (expt 10 x)) do (decf x))
          (loop while (>= r (expt 10 (1+ x))) do (incf x))
          (let ((n (round (* r (expt 10 (- (1- precision) x))))))
            ;; rounding up to 10^precision moves the exponent
            (when (>= n (expt 10 precision))
              (setf n (round n 10))
              (incf x))
            (let* ((digits (format nil "~D" n))      ; PRECISION digits
                   (sign (if (minusp d) "-" "")))
              (flet ((trim (text)
                       (if (find #\. text)
                           (string-right-trim "." (string-right-trim "0" text))
                           text)))
                (if (and (<= -4 x) (< x precision))
                    (concatenate 'string sign
                                 (trim (if (minusp x)
                                           (concatenate 'string "0."
                                                        (make-string (- -1 x) :initial-element #\0)
                                                        digits)
                                           (concatenate 'string (subseq digits 0 (1+ x)) "."
                                                        (subseq digits (1+ x))))))
                    (format nil "~A~Ae~A~2,'0D" sign
                            (trim (concatenate 'string (subseq digits 0 1) "." (subseq digits 1)))
                            (if (minusp x) "-" "+")
                            (abs x))))))))))

(defun %format-nan (value)
  "A NaN as the products print it: -nan(ind).0 (sign bit set) or nan.0 where
the C runtime is Microsoft's (Windows), nan.0 elsewhere (macOS) --
deferred-error-catalogue-strings-numbers, BricsCAD V25 / V27 Windows and V26
macOS. Without a dialect, Windows' spelling."
  (let ((dialect (ignore-errors (current-evaluation-dialect))))
    (if (and (clautolisp.autolisp-reader:autolisp-nan-negative-p value)
             (or (null dialect)
                 (ignore-errors
                  (clautolisp.autolisp-reader:dialect-feature-for dialect :nan-prints-msvc))))
        "-nan(ind).0"
        "nan.0")))

(defun autolisp-format-real-as (value product)
  "The spelling PRODUCT's printer gives the real VALUE: :AUTOCAD, :BRICSCAD,
or NIL for clautolisp's own (AUTOLISP-FORMAT-REAL)."
  (when (or (clautolisp.autolisp-reader:autolisp-infinity-p value)
            (clautolisp.autolisp-reader:autolisp-nan-p value))
    (return-from autolisp-format-real-as (autolisp-format-real value)))
  (case product
    (:autocad
     (let* ((s (%c-g-format value 6))
            (e (position #\e s))
            (mantissa (subseq s 0 (or e (length s)))))
       (if (find #\. mantissa)
           s
           (concatenate 'string mantissa ".0" (if e (subseq s e) "")))))
    (:bricscad
     (let ((s (%c-g-format value 15)))
       (if (or (find #\. s) (find #\e s)) s (concatenate 'string s ".0"))))
    (t (autolisp-format-real value))))

(defun %real-format-product ()
  "The product whose real spelling the active dialect prints with, or NIL."
  (let ((dialect (ignore-errors (current-evaluation-dialect))))
    (and dialect (ignore-errors (clautolisp.autolisp-reader:autolisp-dialect-product dialect)))))

(defun autolisp-print-real (value)
  "The real VALUE as the active dialect's printer spells it (PRIN1 / PRINC /
VL-PRIN1-TO-STRING ...), after the `[real-format]' notice when AutoCAD and
BricsCAD would spell it differently. COMMAND tokens and RTOS do not come
here: they keep AUTOLISP-FORMAT-REAL's full precision."
  (emit-real-format-warning value)
  (autolisp-format-real-as value (%real-format-product)))

(defun emit-real-format-warning (value)
  "The `[real-format]' notice: printing VALUE, which AutoCAD and BricsCAD
spell differently (0.333333 / 0.333333333333333, 1.0e+06 / 1000000.0 ...).
Once per session; silent under lax; :error mode signals
:non-portable-construct; *AUTOLISP-WARN-OUT-OF-DIALECT* = NIL silences it."
  (let ((autocad (autolisp-format-real-as value :autocad))
        (bricscad (autolisp-format-real-as value :bricscad)))
    (unless (string= autocad bricscad)
      (let* ((dialect (ignore-errors (current-evaluation-dialect)))
             (name (and dialect (ignore-errors
                                 (clautolisp.autolisp-reader:autolisp-dialect-template-name
                                  (clautolisp.autolisp-reader:autolisp-dialect-name dialect)))))
             (context (ignore-errors (current-evaluation-context))))
        (when (and dialect (not (eq name :lax)) (%warn-out-of-dialect-p context))
          (let ((mode (or (ignore-errors
                           (clautolisp.autolisp-reader:autolisp-dialect-portability-warning-mode
                            dialect))
                          :warn))
                (message (%portability-diagnostic
                          "real-format"
                          (%portability-warning-location nil)
                          autocad bricscad
                          (autolisp-format-real-as value nil))))
            (when (eq mode :error)
              (signal-autolisp-runtime-error :non-portable-construct "~A" message))
            (unless (%vendor-operator-warning-seen-p "real-format")
              (format *error-output* "~&~A~%" message))))))))

(defun format-command-number (value)
  "Format the number VALUE as a CAD command-line token: integers in
decimal, reals in their AutoLISP princ spelling (no CL float marker)."
  (if (integerp value)
      (format nil "~D" value)
      (autolisp-format-real value)))

(defun command-point-p (value)
  "True iff VALUE is an AutoLISP point usable as command input: a
proper list of 2 or 3 CL reals (the runtime representation of
AutoLISP 2D/3D points)."
  (and (consp value)
       (let ((length (list-length value)))     ; nil on dotted/circular
         (and length (<= 2 length 3)))
       (every (lambda (element)
                (or (typep element '(signed-byte 64))
                    (typep element 'double-float)))
              value)))

(defun command-token-from-value (value)
  "Normalize the evaluated COMMAND argument VALUE to its command-line
token string. Signals :invalid-command-argument for values that have
no command-input reading (nil, symbols, nested lists, functions, …)."
  (cond
    ((typep value 'autolisp-string)
     (autolisp-string-value value))
    ((or (typep value '(signed-byte 64))
         (typep value 'double-float))
     (format-command-number value))
    ((command-point-p value)
     (format nil "~{~A~^,~}" (mapcar #'format-command-number value)))
    ((typep value 'autolisp-ename)
     (format nil "~A" (autolisp-ename-value value)))
    ((typep value 'autolisp-pickset)
     ;; A selection set has no command-line spelling: it passes to the
     ;; backend live (vendor COMMAND accepts one wherever a command
     ;; prompts for object selection).
     value)
    ((and (consp value)
          (typep (first value) 'autolisp-ename)
          (consp (rest value))
          (command-point-p (second value)))
     ;; The ENTSEL form (ename point) -- what a single-object pick answers
     ;; (LENGTHEN, TRIM, DIVIDE ...). Passed live too: the point matters
     ;; (which end LENGTHEN extends). Rejected here before 2026-10-03.
     value)
    (t
     (signal-autolisp-runtime-error
      :invalid-command-argument
      "COMMAND argument must be a string, number, point list, entity name, or selection set, got ~S."
      value))))

(defun dispatch-autolisp-command (values &optional (context (current-evaluation-context))
                                            synchronous-p)
  "Normalize the evaluated argument VALUES to command tokens and route
them through the active host's command channel in a single call.
Returns the host's result. Signals :host-not-supported when no HAL
backend (or no host module) is attached. Shared by the COMMAND /
COMMAND-S special forms and the VL-CMDF builtin. SYNCHRONOUS-P is true for
COMMAND-S (*COMMAND-SYNCHRONOUS-P*)."
  (let ((tokens (mapcar #'command-token-from-value values))
        (host   (current-evaluation-host context))
        (router *host-command-function*))
    (unless (and host router)
      (signal-autolisp-runtime-error
       :host-not-supported
       "No host backend is attached; COMMAND requires a CAD host."))
    (let ((*command-synchronous-p* synchronous-p))
      (funcall router host tokens))))

(defun %command-nil-argument-cancels-p (values context)
  "True when a NIL among the evaluated COMMAND arguments VALUES cancels the
command instead of being an error: under a BricsCAD dialect. Measured on
BricsCAD V27.1.07 en_US (deferred-error-catalogue-command, case 395):
(command-s \"_LINE\" '(0 0) '(5 5) nil) and (command \"_LINE\" '(0 0) nil)
return nil and create nothing; AutoCAD 2022 signals an error."
  (and (member nil values)
       (eq :bricscad
           (ignore-errors
            (clautolisp.autolisp-reader:autolisp-dialect-product
             (current-evaluation-dialect context))))))

(defun %command-symbol-argument-position (values context)
  "Under a BricsCAD dialect, the position of the first symbol (T or another,
not NIL) among the evaluated COMMAND arguments VALUES, else NIL. Measured on
BricsCAD V27.1.07 en_US (deferred-error-catalogue-command):
(command \"_LINE\" '(0 0) T) and (command \"_LINE\" '(0 0) 'FOO) return nil,
leave the command pending (CMDACTIVE 5) and ERRNO 0, and draw nothing; the
other dialects signal :invalid-command-argument."
  (and (eq :bricscad
           (ignore-errors
            (clautolisp.autolisp-reader:autolisp-dialect-product
             (current-evaluation-dialect context))))
       (position-if (lambda (value) (typep value 'autolisp-symbol)) values)))

(defun eval-command-form (arguments context &optional synchronous-p)
  ;; (command "._LINE" pt1 pt2 "") — evaluate every argument, then
  ;; send the normalized token sequence to the host command engine.
  ;; Returns nil (the documented COMMAND return-value rule).
  ;; (command) with no arguments sends the empty sequence — the
  ;; vendor-documented "cancel the current command" call.
  ;; Under BricsCAD a NIL argument sends none of the tokens and cancels
  ;; the pending command; COMMAND then leaves ERRNO -3, COMMAND-S leaves
  ;; it unchanged (%command-nil-argument-cancels-p). A symbol argument
  ;; (T, 'FOO) ends the sequence there, the tokens before it sent
  ;; (%command-symbol-argument-position).
  (let* ((values (mapcar (lambda (argument) (autolisp-eval argument context))
                         arguments))
         (symbol-position (%command-symbol-argument-position values context)))
    (cond
      ((%command-nil-argument-cancels-p
        (if symbol-position (subseq values 0 symbol-position) values) context)
       (dispatch-autolisp-command '() context synchronous-p)
       (unless synchronous-p
         (set-autolisp-errno -3 context)))
      (symbol-position
       (dispatch-autolisp-command (subseq values 0 symbol-position) context synchronous-p))
      (t
       (dispatch-autolisp-command values context synchronous-p))))
  nil)

(defun eval-command-s-form (arguments context)
  ;; (command-s ...) — the synchronous variant. In the in-process
  ;; clautolisp engine every HOST-COMMAND call already completes
  ;; before returning, so COMMAND-S shares COMMAND's routing
  ;; unchanged; it exists so vendor code calling it runs. Returns
  ;; nil on success per Autodesk's page; failures surface as
  ;; runtime errors (the *error* channel).
  (eval-command-form arguments context t))

(defun %script-line-tokens (line)
  "LINE split at spaces and tabs, as a CAD script reads a command line (a
space is Enter)."
  (let ((tokens '()) (start nil))
    (loop for i from 0 to (length line)
          for c = (if (< i (length line)) (char line i) #\Space)
          do (if (member c '(#\Space #\Tab))
                 (when start
                   (push (subseq line start i) tokens)
                   (setf start nil))
                 (unless start (setf start i))))
    (nreverse tokens)))

(defun run-autolisp-script-line (line &optional (context (current-evaluation-context)))
  "Run LINE as a CAD command script runs one of its lines, at the TOP LEVEL:
an uncaught error inside it calls *ERROR* (CALL-WITH-AUTOLISP-ERROR-HANDLER),
as on the CAD's command line, and is not caught by any caller's
VL-CATCH-ALL-APPLY. LINE is either
- an AutoLISP expression (it starts with an open parenthesis), evaluated;
- the name of a LISP command, NAME for a defined C:NAME (a leading _ or .
  ignored), called with no argument; the command takes no further token on
  the line (its prompts would wait for the terminal);
- otherwise a command line for the host: its space-separated tokens go to the
  host command channel, as COMMAND sends them.
A blank line does nothing. An error *ERROR* does not consume -- none is
defined, or *ERROR* itself fails -- is reported as the CAD's default handler
does (; error: MESSAGE on the command line), and the script goes on with
its next line. Returns the value of the expression or command, or NIL.
alfe's and clautolisp's --script-line (deferred-error-handler-probe-suite)."
  (handler-case (%run-autolisp-script-line line context)
    (autolisp-runtime-error (condition)
      (format *standard-output* "~&; error: ~A~%"
              (autolisp-runtime-error-message condition))
      (finish-output *standard-output*)
      nil)))

(defun %call-at-script-top-level (thunk context)
  "THUNK under the top-level error handling of a command-script line: an
AutoLISP error calls *ERROR* (CALL-WITH-AUTOLISP-ERROR-HANDLER), and so does
an (EXIT) or (QUIT), with the message the CADs give it, quit / exit abort --
on a CAD's command line they end the command, not the application."
  (block handled
    (handler-bind
        ((autolisp-termination
           (lambda (condition)
             (declare (ignore condition))
             (set-autolisp-errno 0 context)
             (let ((handler (resolve-autolisp-error-handler context)))
               (return-from handled
                 (if handler
                     (let ((*autolisp-in-error-handler* t))
                       (call-autolisp-function-in-context
                        handler context (make-autolisp-string "quit / exit abort")))
                     (progn
                       (format *standard-output* "~&; error: quit / exit abort~%")
                       nil)))))))
      (call-with-autolisp-error-handler thunk context))))

(defun %run-autolisp-script-line (line context)
  (let ((text (string-trim '(#\Space #\Tab #\Return #\Newline) line)))
    (cond
      ((zerop (length text)) nil)
      ((char= (char text 0) #\()
       (let* ((dialect (current-evaluation-dialect context))
              (options (derive-reader-options-for-dialect
                        dialect :source-name "<script-line>"))
              (forms (read-runtime-from-string text :options options)))
         (%call-at-script-top-level
          (lambda () (autolisp-eval-progn forms context))
          context)))
      (t
       (let* ((tokens (%script-line-tokens text))
              (name (string-left-trim "_." (first tokens)))
              (symbol (and (plusp (length name))
                           (find-autolisp-symbol (concatenate 'string "C:" (string-upcase name)))))
              (function (and symbol
                             (multiple-value-bind (value bound-p) (lookup-function symbol context)
                               (and bound-p value)))))
         (cond
           (function
            (%call-at-script-top-level
             (lambda ()
               (when (rest tokens)
                 (signal-autolisp-runtime-error
                  :invalid-argument
                  "Script line ~S: the LISP command ~A takes no further input on its line."
                  text name))
               (call-autolisp-function-in-context function context))
             context))
           (t
            (%call-at-script-top-level
             (lambda ()
               (dispatch-autolisp-command
                (mapcar #'make-autolisp-string tokens) context)
               nil)
             context))))))))

(defun eval-progn-form (arguments context)
  (autolisp-eval-progn arguments context))

(defun eval-if-form (arguments context)
  (unless (<= 2 (length arguments) 3)
    (signal-autolisp-runtime-error
     :wrong-number-of-arguments
     "IF expects two or three arguments, got ~D."
     (length arguments)))
  (if (autolisp-true-p (autolisp-eval (first arguments) context))
      (autolisp-eval (second arguments) context)
      (if (third arguments)
          (autolisp-eval (third arguments) context)
          nil)))

(defun eval-cond-form (arguments context)
  (dolist (clause arguments nil)
    (unless (consp clause)
      (signal-autolisp-runtime-error
       :invalid-cond-clause
       "COND clause must be a non-empty list, got ~S."
       clause))
    (let ((test-value (autolisp-eval (first clause) context)))
      (when (autolisp-true-p test-value)
        (return
          (if (rest clause)
              (autolisp-eval-progn (rest clause) context)
              test-value))))))

;; AutoLISP `and` / `or` are *boolean*: they return T / nil only,
;; not the first non-nil expression value (Common Lisp). This matches
;; Bricsys's per-symbol pages — confirmed for BricsCAD V26 against the
;; Phase-5 product test on 2026-04-26 (see autolisp-spec entry for
;; OR / AND, plus vendor-inventory-2026.org §10 item 11). Short-circuit
;; evaluation is preserved; only the return shape changes.
(defun eval-and-form (arguments context)
  (let ((t-symbol (autolisp-true-symbol)))
    (dolist (argument arguments t-symbol)
      (when (autolisp-false-p (autolisp-eval argument context))
        (return nil)))))

(defun eval-or-form (arguments context)
  (let ((t-symbol (autolisp-true-symbol)))
    (dolist (argument arguments nil)
      (when (autolisp-true-p (autolisp-eval argument context))
        (return t-symbol)))))

(defun eval-while-form (arguments context)
  (unless (>= (length arguments) 1)
    (signal-autolisp-runtime-error
     :wrong-number-of-arguments
     "WHILE expects at least one argument."))
  ;; The value of the last body expression of the last iteration, nil when
  ;; the body never runs (spec, WHILE Return Values; AutoCAD's while page).
  ;; It used to be nil always (while-repeat-return-nil).
  (let ((result nil))
    (loop while (autolisp-true-p (autolisp-eval (first arguments) context))
          do (setf result (autolisp-eval-progn (rest arguments) context)))
    result))

;;; The pieces of REPEAT and FOREACH that DECIDE something, factored out
;;; so the compiler can emit the loop without restating any of it.
;;;
;;; The transpiler open-codes both loops -- until 2.0.21 a FOREACH inside
;;; a compiled function meant the whole loop, body included, ran
;;; interpreted -- and the rule it must not break is the one that governs
;;; this whole compiler: no second implementation of anything that can
;;; disagree. So what compiled code supplies is the SHAPE (the loop, and
;;; the body as compiled code); every check, every error and the binding
;;; rule come from here, which is what the interpreter calls too.

(defun check-repeat-count (count)
  "Signal unless COUNT is a valid REPEAT count; return the number of
iterations. The count check and its diagnostic in one place, for the
interpreter and for compiled code."
  (unless (typep count '(signed-byte 64))
    (signal-autolisp-runtime-error
     :invalid-repeat-count
     "REPEAT count must evaluate to an integer, got ~S."
     count))
  (max 0 count))

;;; What FOREACH does with something that is not a proper list, measured on
;;; AutoCAD 2022 and BricsCAD V25 / V27 (probe-catalogue-gaps-5.lsp,
;;; 2026-12-23; catalogue cases 195, 196). A dotted list: both evaluate the
;;; body for every cons, then AutoCAD signals on the tail and BricsCAD drops
;;; it. An atom: AutoCAD signals; BricsCAD evaluates no body and answers the
;;; atom. The other dialects do as AutoCAD.

(defun signal-foreach-sequence-error (sequence)
  (signal-autolisp-runtime-error
   :invalid-foreach-sequence
   "FOREACH list argument must evaluate to a proper list, got ~S."
   sequence))

(defun foreach-initial-result (sequence)
  "The value of a FOREACH over SEQUENCE whose body never ran: NIL for a list;
for another atom, the atom itself under BricsCAD and an error elsewhere."
  (cond ((listp sequence) nil)
        ((eq :bricscad (%current-dialect-product)) sequence)
        (t (signal-foreach-sequence-error sequence))))

(defun check-foreach-tail (tail sequence)
  "Called with the TAIL left after the conses of SEQUENCE were walked: signal
when it is not NIL, but under BricsCAD."
  (when (and tail
             (consp sequence)
             (not (eq :bricscad (%current-dialect-product))))
    (signal-foreach-sequence-error sequence)))

(defmacro do-foreach-elements ((element sequence) &body body)
  "Evaluate BODY with ELEMENT bound to each element of SEQUENCE (a variable),
as FOREACH walks it. The interpreter and the compiled code share it."
  (let ((tail (gensym "TAIL")))
    `(let ((,tail ,sequence))
       (loop while (consp ,tail)
             do (let ((,element (car ,tail)))
                  ,@body)
                (setf ,tail (cdr ,tail)))
       (check-foreach-tail ,tail ,sequence))))

(defun bind-foreach-variable (name element context)
  "Give NAME the value ELEMENT for one FOREACH iteration: a BINDING in the
frame FOREACH pushed, so whatever NAME held before the loop is restored
when the loop ends.

It used to ASSIGN when a dynamic binding for NAME already existed
anywhere in the chain, and so clobbered a `/'-local -- of the function
running the loop, and, because AutoLISP is dynamically scoped, of its
CALLER too. Nobody had ever asked an engine whether that was right. pjb
asked (2026-08-30), the probe went to AutoCAD, and AutoCAD BINDS:

    case                            AutoCAD   clautolisp was
    /-local of the same function    BEFORE    the last element
    /-local of the CALLER           BEFORE    the last element

which is also what the specification always said -- `bind it to name',
`rebinding name for each iteration', `restored when the rebinding frame
is popped'. The implementation matched neither.

The compiler needs no change for this: it open-codes FOREACH by CALLING
this function rather than restating the rule, so both forks moved
together the moment this line did. See
issues/closed/foreach-binding-vs-assignment.issue."
  (bind-dynamic-variable name element context))

;;; FOREACH with NO BODY: the RETURN VALUE is the one case where the
;;; vendors disagree (foreach-empty-body-return-diverges.issue). The spec
;;; -- "the final body value, or nil if no body exists" -- and AutoCAD
;;; (2022, 2026) return nil; BricsCAD (V25 Windows, V26 macOS) returns the
;;; LIST its loop left in the accumulator. clautolisp follows the spec by
;;; default and reproduces BricsCAD's answer only under --dialect bricscad
;;; (and --lax), classifying the dialect exactly as every other
;;; :vendor-divergence does (cf. %RESOLVED-DIVERGENCE-POLICY in cador).
;;; The interpreter and the compiler BOTH call FOREACH-EMPTY-BODY-RESULT
;;; for the body-less case, so the two forks cannot drift (see the note
;;; above CHECK-REPEAT-COUNT).

(defun %resolved-foreach-empty-body-policy (dialect-name)
  "Classify DIALECT-NAME for the body-less FOREACH return divergence.
Returns (values ACTION WARN-P): ACTION is :normative (nil, per the spec
and AutoCAD) or :deviant (the list, per BricsCAD); WARN-P is true iff a
portability warning is due.  lax -> deviant, silent; bricscad -> deviant
+ warn; strict -> normative + warn; autocad / clautolisp / unknown ->
normative, silent."
  (case (clautolisp.autolisp-reader:autolisp-dialect-template-name dialect-name)
    ((:lax)                            (values :deviant   nil))
    ((:bricscad :bricscad-v25 :bricscad-v26 :bricscad-mac :bricscad-linux)
     (values :deviant   t))
    ((:strict)                         (values :normative t))
    (t                                 (values :normative nil))))

(defun emit-foreach-empty-body-divergence-warning (dialect-name action)
  "Advisory to *ERROR-OUTPUT*: a body-less FOREACH's return value is not
portable.  Emitted under --dialect bricscad (where clautolisp returns the
list to match) and --strict (where it returns nil, per the spec)."
  (format *error-output*
          "~&[foreach-empty-body] a FOREACH with no body returns nil under ~
the specification and AutoCAD, but BricsCAD returns the list left in its ~
accumulator. clautolisp returns ~A under --dialect ~A; the two answers ~
are not portable.~%"
          (if (eq action :deviant) "the list" "nil")
          (or dialect-name "the active dialect")))

(defun foreach-empty-body-result (sequence context)
  "The value a body-less FOREACH yields, resolved by the active dialect.
nil for an empty SEQUENCE -- the vendors agree there, so nothing diverges
and nothing warns.  For a non-empty SEQUENCE the answer follows
%RESOLVED-FOREACH-EMPTY-BODY-POLICY: the list under bricscad / lax, nil
everywhere else, warning under bricscad and strict."
  (if (null sequence)
      nil
      (let ((dialect-name (ignore-errors (current-evaluation-dialect-name context))))
        (multiple-value-bind (action warn-p)
            (%resolved-foreach-empty-body-policy dialect-name)
          (when warn-p
            (emit-foreach-empty-body-divergence-warning dialect-name action))
          (if (eq action :deviant) sequence nil)))))

(defun eval-repeat-form (arguments context)
  (unless (>= (length arguments) 1)
    (signal-autolisp-runtime-error
     :wrong-number-of-arguments
     "REPEAT expects at least one argument."))
  (let ((count (check-repeat-count (autolisp-eval (first arguments) context))))
    ;; The final body value, nil when the body never runs (spec, REPEAT
    ;; Return Values). It used to be nil always (while-repeat-return-nil).
    (let ((result nil))
      (loop repeat count
            do (setf result (autolisp-eval-progn (rest arguments) context)))
      result)))

(defun eval-foreach-form (arguments context)
  (unless (>= (length arguments) 2)
    (signal-autolisp-runtime-error
     :wrong-number-of-arguments
     "FOREACH expects at least a binding name and a list argument, got ~D arguments."
     (length arguments)))
  (let ((name (first arguments))
        (body (cddr arguments)))
    (unless (typep name 'autolisp-symbol)
      (signal-autolisp-runtime-error
       :invalid-foreach-binding
       "FOREACH binding name must be an AutoLISP symbol, got ~S."
       name))
    (let* ((sequence (autolisp-eval (second arguments) context))
           (result (foreach-initial-result sequence)))
      (unwind-protect
           (progn
             (push-dynamic-frame context)
             (do-foreach-elements (element sequence)
               (bind-foreach-variable name element context)
               (when body
                 (setf result (autolisp-eval-progn body context)))))
        (pop-dynamic-frame context))
      ;; With a body, the last body value; with none, the dialect-resolved
      ;; body-less value (nil per the spec/AutoCAD, the list under bricscad).
      (if body
          result
          (foreach-empty-body-result sequence context)))))

(defun check-vlax-collection-support ()
  "Signal unless COM collection support is installed.

Separate from VLAX-COLLECTION-ITEMS, and called BEFORE the collection
form is evaluated, because that is the interpreter's order: with COM
absent, (vlax-for x (some-form-with-side-effects) ...) signals without
running the side effect. A compiler that evaluated first and complained
second would differ from the interpreter in exactly the way nothing
notices until it matters."
  (unless *vlax-collection-items-hook*
    (signal-autolisp-runtime-error
     :unsupported-special-operator
     "VLAX-FOR is unavailable: no COM collection support is installed.")))

(defun vlax-collection-items (collection)
  "The members of COLLECTION, through the hook the builtins layer
installs. The runtime cannot reach the host COM protocol, and the
compiler cannot either -- both ask this."
  (funcall *vlax-collection-items-hook* collection))

(defun eval-vlax-for-form (arguments context)
  "(vlax-for VAR COLLECTION BODY...) — iterate over an ActiveX
collection, binding VAR to each member (Visual LISP special form, spec
1568). The member list comes from *vlax-collection-items-hook*, which the
builtins layer installs (the runtime cannot reach the host COM protocol)."
  (unless (>= (length arguments) 2)
    (signal-autolisp-runtime-error
     :wrong-number-of-arguments
     "VLAX-FOR expects at least a binding name and a collection, got ~D arguments."
     (length arguments)))
  (let ((name (first arguments))
        (body (cddr arguments))
        (result nil))
    (unless (typep name 'autolisp-symbol)
      (signal-autolisp-runtime-error
       :invalid-foreach-binding
       "VLAX-FOR binding name must be an AutoLISP symbol, got ~S." name))
    (check-vlax-collection-support)
    (let ((items (vlax-collection-items
                  (autolisp-eval (second arguments) context))))
      (unwind-protect
           (progn
             (push-dynamic-frame context)
             (dolist (element items result)
               ;; The SAME rule FOREACH uses, from the same function.
               ;;
               ;; This read ASSIGN-IF-ALREADY-BOUND until 2.0.26 -- the
               ;; exact code FOREACH carried until AutoCAD was probed
               ;; (2.0.22) and answered that it BINDS. VLAX-FOR was left
               ;; behind by that fix, so the two loops in this
               ;; implementation disagreed about their loop variable:
               ;; (vlax-for x coll ...) wrote a caller's local named X
               ;; and left the last member in it, while (foreach x l ...)
               ;; did not.
               ;;
               ;; No vendor probe covers VLAX-FOR specifically -- it
               ;; needs a live COM collection, which the probe harness
               ;; cannot conjure. What is asserted here is the ANALOGY:
               ;; the spec describes both in the same words, the
               ;; behaviour FOREACH was proved to have is the one the
               ;; spec always described, and two loops differing on
               ;; their binding rule is far likelier to be an oversight
               ;; than a vendor quirk nobody documented. See
               ;; issues/closed/vlax-for-binding-rule-unprobed.issue.
               (bind-foreach-variable name element context)
               (setf result (if body (autolisp-eval-progn body context) nil))))
        (pop-dynamic-frame context)))))

(defun parse-let-binding (binding)
  "Parse one LET binding, returning (values SYMBOL INIT-FORM). A binding
is either a bare symbol (bound to NIL, so INIT-FORM is NIL) or a
two-element list (SYMBOL INIT-FORM). Anything else signals
:invalid-let-binding. Mirrors Common Lisp's LET binding shapes; the
one-element list (SYMBOL) is also accepted as a NIL initialiser."
  (cond
    ((typep binding 'autolisp-symbol)
     (values binding nil))
    ((and (consp binding)
          (typep (first binding) 'autolisp-symbol)
          (null (cddr binding)))
     (values (first binding) (second binding)))
    (t
     (signal-autolisp-runtime-error
      :invalid-let-binding
      "LET binding must be a symbol or a (symbol init-form) list, got ~S."
      binding))))

(defun eval-let-form (arguments context)
  ;; (let ((x 1) (y 2)) body...) — the BricsCAD V26 undocumented
  ;; Common-Lisp extension (see
  ;; autolisp-spec/documentation/bricscad-undocumented-extensions.org).
  ;; Semantics vendor-confirmed on 2026-08-07 against real BricsCAD V26:
  ;; CL-style PARALLEL binding — every init-form is evaluated in the
  ;; ENCLOSING scope first, then the variables are bound simultaneously
  ;; in a fresh dynamic frame (so in (let ((x 1) (y x)) ...) the y init
  ;; sees the OUTER x, not the let's x=1; the harvest gave (1 10) for
  ;; (setq x 10)(let ((x 1)(y x))(list x y))). The body is an implicit
  ;; progn returning its last form's value; an empty body returns nil.
  ;;
  ;; The binding frame is a dynamic-frame like defun's `/'-locals, so a
  ;; LET-bound name shadows the surrounding binding for the extent of the
  ;; body and is torn down on both normal and non-local exit — matching
  ;; the FOREACH / usubr-frame discipline.
  ;;
  ;; Availability is dialect-controlled: under a dialect whose target
  ;; host lacks LET (strict / autocad) EVAL-LET-FORM still evaluates the
  ;; form but emits an [ext-bricscad-undocumented] warning (or errors
  ;; when --portability-warning-mode error); under bricscad / clautolisp
  ;; / lax it is silent. LET* is deliberately NOT provided — the harvest
  ;; proved BricsCAD V26 has no LET* ("no function definition <LET*>").
  (unless (>= (length arguments) 1)
    (signal-autolisp-runtime-error
     :wrong-number-of-arguments
     "LET expects a binding list and body forms, got ~D arguments."
     (length arguments)))
  (let ((binding-list (first arguments))
        (body (rest arguments)))
    (unless (listp binding-list)
      (signal-autolisp-runtime-error
       :invalid-let-bindings
       "LET binding list must be a proper list, got ~S."
       binding-list))
    (emit-bricscad-undocumented-warning "LET" binding-list)
    ;; Parallel binding: parse + evaluate EVERY init-form against the
    ;; enclosing scope BEFORE any LET variable is bound.
    (let ((symbols '())
          (values '()))
      (dolist (binding binding-list)
        (multiple-value-bind (symbol init-form) (parse-let-binding binding)
          (push symbol symbols)
          (push (autolisp-eval init-form context) values)))
      (setf symbols (nreverse symbols)
            values (nreverse values))
      (unwind-protect
           (progn
             (push-dynamic-frame context)
             (loop for symbol in symbols
                   for value in values
                   do (bind-dynamic-variable symbol value context))
             (autolisp-eval-progn body context))
        (pop-dynamic-frame context)))))

(defun maybe-warn-about-rest-separator (lambda-list who &optional function-name)
  "Walk LAMBDA-LIST, find the rest-separator if any, and emit a
dialect-aware warning via `emit-lambda-list-extension-warning'.
A no-op when LAMBDA-LIST has no separator or is malformed (the
malformed cases surface at call-time via `bind-usubr-frame').

FUNCTION-NAME is the name being defined, when there is one. The
diagnostic reports the function concerned (pjb's ruling), and here it
cannot be read off the call stack: DEFUN's body is not running yet, so
the innermost frame is whatever called DEFUN. The definer knows the
name; a LAMBDA has none and passes NIL."
  (when (listp lambda-list)
    (dolist (element lambda-list)
      (let ((spelling (autolisp-ampersand-spelling element)))
        (when spelling
          (emit-lambda-list-extension-warning spelling who lambda-list
                                              function-name)
          (return))))))

;;; ONE SITE PER LAMBDA SOURCE, for the closures the transpiler's
;;; LOAD-TIME-VALUE cannot reach (function-lambda-designator-recompiled-per-
;;; call). Two ways of reaching EVAL-LAMBDA-FORM had no site:
;;;
;;;   - a DESIGNATOR -- (function (lambda ...)) or '(lambda ...) -- which
;;;     FUNCTION and QUOTE return as the LIST, and which MAPCAR, APPLY and
;;;     every other caller turn into a closure at the call;
;;;   - a LAMBDA the INTERPRETER evaluates: a top-level loop, or a DEFUN not
;;;     yet called often enough to be compiled itself.
;;;
;;; Each of those minted a closure whose call count started at zero, and
;;; MAPCAR over 16 elements or more is enough to take one over the default
;;; threshold: the host compiler ran once PER EVALUATION -- 1100 times for
;;; 1100 calls, measured, and the 1001-compilations warning in a SCHMS+ run.
;;;
;;; The identity they all have is the SOURCE: the cons after LAMBDA is the
;;; same object on every evaluation of one form, whether the interpreter
;;; reaches it, a compiled function quotes it, or a designator carries it.
;;; Keyed on that, all three share one site -- and with the transpiler's
;;; own LAMBDA, since it registers the same cons.
;;;
;;; WHY A WEAK TABLE, after lambda-in-a-loop-never-compiles avoided one. The
;;; transpiler could give a compiled LAMBDA a site of its own; nothing can
;;; give one to a list that reaches MAPCAR as a VALUE, which may also be
;;; built at run time -- (list 'lambda ...) is a new key on each call, and a
;;; strong table would keep every one of them. Weak keys are what make
;;; keying on the source safe, so the cost that issue declined is paid
;;; here, behind MAKE-WEAK-KEY-EQ-HASH-TABLE. A Lisp it does not know gets
;;; NIL and the old behaviour (a closure deciding alone), never a leak.

(defun make-weak-key-eq-hash-table ()
  "An EQ hash table whose entries go away with their keys, or NIL on a Lisp
this function does not know how to ask -- the caller then does without
rather than retain every key it is shown. Safe to share between threads:
SBCL synchronizes weak tables anyway, CCL's tables are shared by default."
  #+sbcl (make-hash-table :test 'eq :weakness :key :synchronized t)
  #+ccl (make-hash-table :test 'eq :weak :key)
  #+ecl (make-hash-table :test 'eq :weakness :key :synchronized t)
  #+clisp (make-hash-table :test 'eq :weak :key)
  #-(or sbcl ccl ecl clisp) nil)

(defvar *lambda-source-sites* (make-weak-key-eq-hash-table)
  "LAMBDA source (the cons after the LAMBDA symbol) -> its USUBR-SITE. See
LAMBDA-SOURCE-SITE. NIL where weak tables are unavailable.")

(defun lambda-source-site (arguments)
  "The USUBR-SITE every closure of the LAMBDA whose source is ARGUMENTS (the
form minus its LAMBDA) shares, made on first sight. NIL when there is no
weak table on this Lisp.

Only the BODY's compilation is shared through it, never an environment:
see the SITE slot of AUTOLISP-USUBR."
  (let ((table *lambda-source-sites*))
    (when (and table (consp arguments))
      (or (gethash arguments table)
          (setf (gethash arguments table) (make-usubr-site))))))

;;; ------------------------------------------------------------------
;;; Function values and where they may be used
;;; (deferred-autocad-function-lambda-variable-call)
;;; ------------------------------------------------------------------
;;;
;;; Measured 2026-12-18 in LOADED code (probes/sunset/probe-function-values.lsp)
;;; on AutoCAD 2022 accoreconsole (LISPSYS 0) and BricsCAD V25.2 Windows.
;;;
;;; AutoCAD keeps two kinds of function value apart:
;;;   - a FUNCTION OBJECT (SUBR / USUBR): a bare (lambda ...), the value of a
;;;     DEFUN'd name, of a built-in (1+, car, +). Only a DIRECT CALL accepts
;;;     one -- (f x), f a variable. APPLY, MAPCAR, VL-CATCH-ALL-APPLY,
;;;     VL-EVERY, VL-SOME, VL-MEMBER-IF(-NOT), VL-REMOVE-IF(-NOT), VL-SORT,
;;;     VL-SORT-I refuse it, even written inline -- (mapcar (lambda ...) l)
;;;     and (apply + l) are "bad function: #<SUBR ...>".
;;;   - a DESIGNATOR: a symbol, a quoted '(lambda ...) list, and the list
;;;     (function (lambda ...)) returns (it prints (quote #<SUBR ...>)). Only
;;;     those function arguments accept one; called directly it is "bad
;;;     function".
;;;   EVAL of a list whose operator is a function object works.
;;; BricsCAD accepts all of it but a '(lambda ...) list called directly
;;; ("improper DEFUN argument list") and EVAL of a list whose operator is a
;;; function object ("no function definition <...> ; expected FUNCTION at
;;; [eval]"). (function (lambda ...)) is a function object there.
;;;
;;; What both accept: CALL function objects (bare lambda, DEFUN'd and
;;; built-in values); PASS designators ('name, '(lambda ...),
;;; (function (lambda ...))) to the function arguments of the built-ins.
;;;
;;; pjb, 2026-12-18: each product dialect does what its product does; strict
;;; warns, at the USE, for what is outside that intersection, naming the
;;; form the value came from; lax and clautolisp accept everything silently.
;;; The AutoCAD rule was measured on the legacy engine (LISPSYS 0) only; under
;;; the 2021+ engine (LISPSYS 1) the autocad dialects accept and warn, as
;;; strict does.

(defvar *autolisp-value-printer* nil
  "A function of one AutoLISP value returning its PRIN1 text, or NIL. Set by
the built-ins (which own the printer); the runtime falls back on ~A.")

(defvar *autocad-legacy-engine-reader* nil
  "A function of no argument, true when the active AutoCAD dialect runs the
legacy (pre-2021, or LISPSYS 0) engine, or NIL. Set by the built-ins, which
read LISPSYS.")

(defvar *function-form-values* (make-weak-key-eq-hash-table)
  "The lambda lists (FUNCTION (LAMBDA ...)) returned, as keys, so a value
can be reported as made by FUNCTION rather than by QUOTE. NIL where weak
tables are unavailable.")

(defun note-function-form-value (value)
  "Record VALUE, returned by a FUNCTION form, as such. Returns VALUE."
  (when (and *function-form-values* (consp value))
    (setf (gethash value *function-form-values*) t))
  value)

(defun %autolisp-value-text (value)
  (or (and *autolisp-value-printer*
           (ignore-errors (funcall *autolisp-value-printer* value)))
      (format nil "~A" value)))

(defun function-object-p (value)
  "True iff VALUE is a function object: a SUBR or a USUBR."
  (or (typep value 'autolisp-subr) (typep value 'autolisp-usubr)))

(defun function-value-source (value)
  "The text naming the form VALUE came from, for a diagnostic: (lambda ...)
for a bare LAMBDA's closure, (function (lambda ...)) or '(lambda ...) for a
lambda list, the value itself otherwise (a DEFUN'd or built-in function)."
  (cond
    ((and (typep value 'autolisp-usubr)
          (equal "LAMBDA" (autolisp-usubr-name value)))
     (%autolisp-value-text
      (list* (intern-autolisp-symbol "LAMBDA")
             (autolisp-usubr-lambda-list value)
             (autolisp-usubr-body value))))
    ((and (consp value) *function-form-values*
          (gethash value *function-form-values*))
     (format nil "(function ~A)" (%autolisp-value-text value)))
    ((lambda-form-p value)
     (format nil "'~A" (%autolisp-value-text value)))
    (t (%autolisp-value-text value))))

(defun %function-value-occurrence (value)
  "The source identity a warning about VALUE is deduplicated on, and located
by: a lambda list itself, a closure's lambda list (or first body form)."
  (cond
    ((typep value 'autolisp-usubr)
     (let ((lambda-list (autolisp-usubr-lambda-list value))
           (body (autolisp-usubr-body value)))
       (cond ((consp lambda-list) lambda-list)
             ((consp (first body)) (first body))
             (t value))))
    (t value)))

(defun function-value-policy (&optional (context (current-evaluation-context)))
  "How the active dialect treats a function value used where one product
refuses it: :AUTOCAD (signal AutoCAD's error), :BRICSCAD (signal
BricsCAD's), :WARN (accept, warn), or NIL (accept silently)."
  (let* ((dialect (ignore-errors (current-evaluation-dialect context)))
         (product (and dialect
                       (ignore-errors
                        (clautolisp.autolisp-reader:autolisp-dialect-product dialect))))
         (name (ignore-errors (current-evaluation-dialect-name context))))
    (cond
      ((eq product :bricscad) :bricscad)
      ((eq product :autocad)
       (if (and *autocad-legacy-engine-reader*
                (ignore-errors (funcall *autocad-legacy-engine-reader*)))
           :autocad
           :warn))
      ((and name
            (eq :strict (ignore-errors
                         (clautolisp.autolisp-reader:autolisp-dialect-template-name name))))
       :warn)
      (t nil))))

(defun %function-value-warning (tag value &rest arguments)
  "Emit TAG once per source occurrence of VALUE, or signal it when the
dialect escalates portability warnings to errors."
  (let* ((occurrence (%function-value-occurrence value))
         (message (apply #'%portability-diagnostic tag
                         (%portability-warning-location
                          (and (consp occurrence) occurrence))
                         arguments))
         (dialect (ignore-errors (current-evaluation-dialect)))
         (mode (or (and dialect
                        (ignore-errors
                         (clautolisp.autolisp-reader:autolisp-dialect-portability-warning-mode
                          dialect)))
                   :warn)))
    (when (eq mode :error)
      (signal-autolisp-runtime-error :non-portable-construct "~A" message))
    (unless (%portability-warning-occurrence-seen-p
             (%function-value-warning-key tag occurrence))
      (format *error-output* "~&~A~%" message))))

(defvar *function-value-warning-keys* (make-weak-key-eq-hash-table)
  "Source occurrence -> alist (TAG . KEY): one dedup key per tag, so one
value used two non-portable ways warns for each.")

(defun %function-value-warning-key (tag occurrence)
  "The object the once-per-occurrence dedup is keyed on for TAG and
OCCURRENCE: OCCURRENCE's own key for TAG, made on first sight."
  (let ((table *function-value-warning-keys*))
    (if (null table)
        occurrence
        (let ((entry (assoc tag (gethash occurrence table) :test #'string=)))
          (if entry
              (cdr entry)
              (let ((key (list tag)))
                (push (cons tag key) (gethash occurrence table))
                key))))))

(defun check-direct-call-value (value name &optional (context (current-evaluation-context)))
  "VALUE, the value of NAME, is about to be called directly -- (NAME ...).
A lambda LIST (quoted, or from FUNCTION outside BricsCAD) is refused by
AutoCAD, and by BricsCAD when quoted. Returns VALUE."
  (when (lambda-form-p value)
    (case (function-value-policy context)
      (:autocad
       (signal-autolisp-runtime-error
        :invalid-call-operator "bad function: ~A" (%autolisp-value-text value)))
      (:bricscad
       (signal-autolisp-runtime-error
        :invalid-call-operator "improper DEFUN argument list :  <\\\"LAMBDA\\\">"))
      (:warn
       (%function-value-warning "function-list-called" value
                                (or name "the operator")
                                (function-value-source value)))))
  value)

(defun check-function-argument-value (value operator-name
                                      &optional (context (current-evaluation-context)))
  "VALUE is the function argument of the built-in OPERATOR-NAME (APPLY,
MAPCAR, ...). A function object there is refused by AutoCAD, and so is a
LIST FUNCTION given as a value -- (apply dq '(5)), dq a DEFUN-Q function,
or (apply '((x) ...) l): \"bad argument type: numberp: nil\" on AutoCAD
2022 (LISPSYS 0, 2026-12-18), where BricsCAD calls it; through its name,
(apply 'dq ...), both call it. Returns VALUE."
  (cond
    ((function-object-p value)
     (case (function-value-policy context)
       (:autocad
        (signal-autolisp-runtime-error
         :invalid-function-designator "bad function: ~A" (%autolisp-value-text value)))
       (:warn
        (%function-value-warning "function-object-argument" value
                                 operator-name (function-value-source value)))))
    ((and (consp value) (not (lambda-form-p value)) (list-function-p value))
     (case (function-value-policy context)
       (:autocad
        (signal-autolisp-runtime-error
         :invalid-function-designator "bad argument type: numberp: nil"))
       (:warn
        (%function-value-warning "list-function-argument" value
                                 operator-name (%autolisp-value-text value))))))
  value)

(defun check-function-object-operator (value &optional (context (current-evaluation-context)))
  "VALUE, a function object, is the operator of a form being evaluated --
(eval (list f 2)). AutoCAD calls it; BricsCAD refuses. Returns VALUE."
  (case (function-value-policy context)
    (:bricscad
     (signal-autolisp-runtime-error
      :invalid-call-operator
      "no function definition <~A> ; expected FUNCTION at [eval]"
      (%autolisp-value-text value)))
    (:warn
     (%function-value-warning "function-object-operator" value
                              (function-value-source value))))
  value)

(defun eval-lambda-form (arguments context &optional site)
  "Build the closure a LAMBDA form denotes.

SITE, when given, is the sharing point for every closure this same
LAMBDA form builds -- the transpiler passes one per call site. A
closure whose site already has a compiled body starts life with it, so
a lambda in a loop compiles ONCE rather than once per iteration or,
at the default threshold, never at all.

NIL SITE -- the interpreter's LAMBDA, and a lambda DESIGNATOR made into a
function by MAPCAR, APPLY and the like -- takes the site of the SOURCE,
ARGUMENTS itself (LAMBDA-SOURCE-SITE), so those closures share one
decision as well (function-lambda-designator-recompiled-per-call)."
  (unless (>= (length arguments) 2)
    (signal-autolisp-runtime-error
     :wrong-number-of-arguments
     "LAMBDA expects a lambda list and at least one body form, got ~D arguments."
     (length arguments)))
  (maybe-warn-about-rest-separator (first arguments) "LAMBDA")
  (unless site
    (setf site (lambda-source-site arguments)))
  (let ((function (make-autolisp-usubr "LAMBDA"
                                       (first arguments)
                                       (rest arguments)
                                       context
                                       site)))
    ;; Inherit what the site already knows. Only the PLAIN compiled body
    ;; is shared: an instrumented body carries form-ids tied to one
    ;; function's debug metadata, so sharing it would make the debugger
    ;; step through the wrong record.
    (when site
      (let ((compiled (usubr-site-compiled-body site)))
        (when compiled
          (setf (autolisp-usubr-compiled-body function) compiled))))
    function))

(defun compatibility-definition-from-parts (lambda-list body)
  (cons lambda-list body))

(defun compatibility-definition->parts (definition)
  (unless (and (consp definition)
               (listp definition))
    (signal-autolisp-runtime-error
     :invalid-defun-q-definition
     "DEFUN-Q compatibility definition must be a proper list, got ~S."
     definition))
  (values (first definition)
          (rest definition)))

(defun eval-function-form (arguments context)
  ;; Autodesk specifies that `function` is identical to `quote` except
  ;; for a compiler hint to Visual LISP (cf. autolisp-spec ch.3,
  ;; "Special Form Entry: FUNCTION"). Returning the unevaluated
  ;; argument preserves *late* resolution: a symbol arg is resolved
  ;; against the dynamic-scope chain at the point APPLY runs (or
  ;; lookup-function fires), not at the point the FUNCTION form
  ;; itself was reached. That late resolution is what lets the
  ;; portable HOF idiom — `(apply (function fn) (list arg))` — work
  ;; when `fn` is a name defined further down the dynamic stack (e.g.
  ;; via an inner `defun` inside the calling scope's `/`-locals).
  ;;
  ;; BricsCAD resolves early instead (V25 and V27 fr_FR, measured
  ;; 2026-12-13, type-of-defun-subr-or-usubr): (function f) IS f's
  ;; function -- (eq (function f) f) is T, and a later DEFUN of f does not
  ;; change what it calls -- (function (lambda ...)) is the function the
  ;; LAMBDA makes, and a name with no function is "bad argument type <F> ;
  ;; expected <FUNCTION> at [function]". AutoCAD 2022 returns the symbol
  ;; (TYPE gives SYM), as above.
  (unless (= (length arguments) 1)
    (signal-autolisp-runtime-error
     :wrong-number-of-arguments
     "FUNCTION expects exactly one argument, got ~D."
     (length arguments)))
  (let ((designator (first arguments)))
    (when (eq :bricscad (%current-dialect-product context))
      (cond
        ((typep designator 'autolisp-symbol)
         (multiple-value-bind (binding boundp) (lookup-function designator context)
           (return-from eval-function-form
             (cond
               (boundp binding)
               ((and *resolve-unbound-function-hook*
                     (funcall *resolve-unbound-function-hook* designator context)))
               (t
                (signal-autolisp-runtime-error
                 :invalid-function-designator
                 "bad argument type <~A> ; expected <FUNCTION> at [function]"
                 (autolisp-symbol-name designator)))))))
        ((lambda-form-p designator)
         (return-from eval-function-form (autolisp-eval designator context)))))
    (cond
      ((typep designator 'autolisp-symbol) designator)
      ((lambda-form-p designator) (note-function-form-value designator))
      (t
       (signal-autolisp-runtime-error
        :invalid-function-designator
        "FUNCTION expects a function name or lambda form, got ~S."
        designator)))))

(defun eval-defun-q-form (arguments context)
  (unless (>= (length arguments) 2)
    (signal-autolisp-runtime-error
     :wrong-number-of-arguments
     "DEFUN-Q expects at least a name and lambda list, got ~D arguments."
     (length arguments)))
  (let ((name (first arguments))
        (lambda-list (second arguments))
        (body (cddr arguments)))
    (unless (typep name 'autolisp-symbol)
      (signal-autolisp-runtime-error
       :invalid-defun-name
       "DEFUN-Q name must be an AutoLISP symbol, got ~S."
       name))
    (maybe-warn-about-rest-separator lambda-list "DEFUN-Q"
                                     (autolisp-symbol-name name))
    ;; The function IS the list (defun-q-function-is-a-list): BricsCAD V25
    ;; and V27 (en_US, fr_FR) measured 2026-12-13 -- (type dq) => LIST, (car
    ;; dq) => the lambda list, (setq dq (append dq '(...))) changes what (dq)
    ;; runs, DEFUN-Q-LIST-REF answers a list EQ to the value. Autodesk
    ;; documents DEFUN-Q as defining "a function as a list". Calls coerce
    ;; it (LIST-FUNCTION-P).
    (set-function name (compatibility-definition-from-parts lambda-list body) context)
    name))

(defun eval-defun-form (arguments context)
  (unless (>= (length arguments) 2)
    (signal-autolisp-runtime-error
     :wrong-number-of-arguments
     "DEFUN expects at least a name and lambda list, got ~D arguments."
     (length arguments)))
  (let ((name (first arguments))
        (lambda-list (second arguments))
        (body (cddr arguments)))
    (unless (typep name 'autolisp-symbol)
      (signal-autolisp-runtime-error
       :invalid-defun-name
       "DEFUN name must be an AutoLISP symbol, got ~S."
       name))
    (maybe-warn-about-rest-separator lambda-list "DEFUN"
                                     (autolisp-symbol-name name))
    (let ((function (make-autolisp-usubr (autolisp-symbol-name name)
                                         lambda-list
                                         body
                                         context)))
      (set-function name function context)
      ;; SPEED 3: compile now rather than once hot. Deliberately AFTER
      ;; SET-FUNCTION, so a self-recursive function resolves its own name
      ;; while being compiled exactly as it would at run time.
      (compile-usubr-if-eager function)
      ;; Source-aware-defun-documentation: DEFUN always rewrites the
      ;; binding cell's doc slot. With a preceding ;|…|; block the
      ;; new doc is (:function "TEXT"); without one it is nil. Every
      ;; defun is an authoritative redeclaration — the absence of a
      ;; doc means "the author has not documented this revision."
      ;; The keyword head is internal; the CLAUTOLISP-DOCUMENTATION
      ;; / -KIND builtins translate to AutoLISP-visible values.
      (set-binding-doc name
                       (let ((text (current-form-preceding-doc)))
                         (and text (list :function text)))
                       context)
      (instrument-defun-if-debugging function)
      name)))

(defvar *special-operator-generation* 0
  "Bumped by every mutation of *SPECIAL-OPERATOR-DISPATCH*.

Each AUTOLISP-SYMBOL caches the handler it last resolved to, stamped
with this counter; a bump invalidates every cached answer at once
without walking the symbol table. A DEFVAR, not a DEFPARAMETER, so
that reloading this file bumps the counter (see below) instead of
resetting it to a value that stale caches would still match.")

(defparameter *special-operator-dispatch*
  (list (cons "QUOTE" #'eval-quote-form)
        (cons "SETQ" #'eval-setq-form)
        (cons "SET" #'eval-set-form)
        (cons "PROGN" #'eval-progn-form)
        (cons "IF" #'eval-if-form)
        (cons "COND" #'eval-cond-form)
        (cons "AND" #'eval-and-form)
        (cons "OR" #'eval-or-form)
        (cons "WHILE" #'eval-while-form)
        (cons "REPEAT" #'eval-repeat-form)
        (cons "FOREACH" #'eval-foreach-form)
        (cons "VLAX-FOR" #'eval-vlax-for-form)
        ;; LET — BricsCAD V26 undocumented extension (CL-style parallel
        ;; binding), vendor-confirmed 2026-08-07. Available under
        ;; bricscad / clautolisp / lax; warns under strict / autocad via
        ;; EVAL-LET-FORM's [ext-bricscad-undocumented] gate. LET* is NOT
        ;; registered — the same harvest proved BricsCAD V26 has no LET*.
        (cons "LET" #'eval-let-form)
        (cons "LAMBDA" #'eval-lambda-form)
        (cons "FUNCTION" #'eval-function-form)
        (cons "DEFUN-Q" #'eval-defun-q-form)
        (cons "DEFUN" #'eval-defun-form)
        (cons "TRACE" #'eval-trace-form)
        (cons "UNTRACE" #'eval-untrace-form)
        (cons "COMMAND" #'eval-command-form)
        (cons "COMMAND-S" #'eval-command-s-form)))

;;; Reloading this file rebuilds the table above and drops anything
;;; registered into it at runtime; bump the generation so no symbol
;;; keeps pointing at a handler this image no longer dispatches.
(incf *special-operator-generation*)

(defun special-operator-function (operator)
  "The handler for OPERATOR, or NIL if it names no special operator.

Called on the operator of every compound form the interpreter
evaluates, so the answer is memoised on the symbol itself; see the
SPECIAL-OPERATOR-CACHE slot of AUTOLISP-SYMBOL. Only a symbol can name
a special operator, so anything else is NIL without consulting the
table at all."
  (when (typep operator 'autolisp-symbol)
    (let ((cache (clautolisp.autolisp-runtime.internal::autolisp-symbol-special-operator-cache
                  operator)))
      (if (eql (car cache) *special-operator-generation*)
          (cdr cache)
          (let ((handler (cdr (assoc (special-operator-name operator)
                                     *special-operator-dispatch*
                                     :test #'string=))))
            (setf (clautolisp.autolisp-runtime.internal::autolisp-symbol-special-operator-cache
                   operator)
                  (cons *special-operator-generation* handler))
            handler)))))

(defun register-special-operator (name function)
  "Install FUNCTION as the handler for the special operator named NAME
(an upper-case string). The handler receives the operator's unevaluated
ARGUMENTS and the evaluation CONTEXT, exactly like the built-in
eval-*-form handlers. Used by the debugger to register its private
%CLAL-POLL poll-point operator without the runtime depending on the
debug system. Re-registering a name replaces the previous handler."
  (let ((entry (assoc name *special-operator-dispatch* :test #'string=)))
    (if entry
        (setf (cdr entry) function)
        (push (cons name function) *special-operator-dispatch*)))
  (incf *special-operator-generation*)
  name)

(defun unregister-special-operator (name)
  "Remove a special operator previously installed by
register-special-operator. Returns T if an entry was removed."
  (let ((present (assoc name *special-operator-dispatch* :test #'string=)))
    (setf *special-operator-dispatch*
          (remove name *special-operator-dispatch*
                  :key #'car :test #'string=))
    (incf *special-operator-generation*)
    (and present t)))

(defun known-special-operator-p (name)
  "True iff NAME (an upper-case string) names a special operator in the
dispatch table. The debugger's instrumenter uses this to decide which
forms have unevaluated operands it must not instrument (spec §5.3)."
  (and (assoc name *special-operator-dispatch* :test #'string=) t))

(defun eval-special-operator (operator arguments context)
  (let ((function (special-operator-function operator)))
    (unless function
      (signal-autolisp-runtime-error
       :unsupported-special-operator
       "Unsupported special operator ~A."
       (special-operator-name operator)))
    (funcall function arguments context)))

(defun lambda-form-p (form)
  (and (consp form)
       (typep (first form) 'autolisp-symbol)
       (string= "LAMBDA" (autolisp-symbol-name (first form)))))

(defun %named-list-function (binding symbol context)
  "BINDING, SYMBOL's function: a list function becomes its closure named
SYMBOL, so an arity error names it as BricsCAD does (\"too few / too many
arguments at [DQ]\"); anything else is BINDING itself."
  (if (list-function-p binding)
      (let ((function (eval-lambda-form binding context)))
        (setf (clautolisp.autolisp-runtime.internal::autolisp-usubr-name function)
              (autolisp-symbol-name symbol))
        function)
      binding))

(defun %evaluated-call-operator-p (operator context)
  "True when OPERATOR, a list that is not a LAMBDA form, is EVALUATED to get
the function to call -- in every dialect, as both products do. BricsCAD V27
(en_US, fr_FR) measured 2026-12-13 and AutoCAD 2022 (LISPSYS 0) 2026-12-18:
((quote ((x) (* x 2))) 3) => 6; (((x) (* x 2)) 3) evaluates ((x) (* x 2)),
a call of X, an error on both. What the operator evaluates to is then
checked as a direct call (CHECK-DIRECT-CALL-VALUE): a lambda list there is
\"bad function\" on AutoCAD, \"improper DEFUN argument list\" on BricsCAD."
  (declare (ignore context))
  (and (consp operator)
       (not (lambda-form-p operator))))

(defun %call-operator-function (operator context)
  "The function a list OPERATOR denotes: a LAMBDA form's closure, or the
value of an evaluated operator (%EVALUATED-CALL-OPERATOR-P), which must be
callable."
  (if (lambda-form-p operator)
      (autolisp-eval operator context)
      (let ((value (autolisp-eval operator context)))
        (if (or (callable-value-p value) (list-function-p value))
            ;; ('(lambda (x) ...) 3): BricsCAD evaluates the operator, then
            ;; refuses the lambda list like any lambda list called directly.
            (check-direct-call-value value nil context)
            (signal-autolisp-runtime-error
             :invalid-call-operator
             "AutoLISP call operator must be a function name or lambda form, got ~S."
             value)))))

(defun autolisp-eval (form &optional (context (current-evaluation-context)))
  ;; Push a backtrace frame for every form being evaluated. Using
  ;; let-binding around the body via a fresh dynamic binding ensures
  ;; the frame is automatically popped on normal return AND on
  ;; non-local exit (autolisp-runtime-error, autolisp-termination,
  ;; autolisp-namespace-exit) without an explicit unwind-protect.
  (let ((*autolisp-call-stack* (cons (cons :eval form) *autolisp-call-stack*)))
    (cond
      ((self-evaluating-runtime-value-p form)
       form)
      ((and (typep form 'autolisp-symbol)
            (string= "T" (autolisp-symbol-name form)))
       ;; T is the canonical truth constant in AutoLISP and must be
       ;; self-evaluating regardless of dialect or any (setq T ...)
       ;; the user might attempt. Without this, (cond (... ) (T ...))
       ;; would fall through silently in dialects whose unbound-
       ;; variable mode is :silent-nil.
       form)
      ((typep form 'autolisp-symbol)
       (multiple-value-bind (value boundp origin) (lookup-variable form context)
         (declare (ignore origin))
         (cond
           (boundp value)
           ;; Unbound-variable handling is dialect-controlled
           ;; (autolisp-spec ch. 3, "Unbound-Variable Reference"). The
           ;; strict dialect signals; AutoCAD / BricsCAD product
           ;; profiles silently return nil.
           ((eq :silent-nil
                (clautolisp.autolisp-reader:autolisp-dialect-unbound-variable-mode
                 (current-evaluation-dialect context)))
            nil)
           (t
            (signal-autolisp-runtime-error
             :unbound-variable
             "Unbound AutoLISP variable ~A."
             (autolisp-symbol-name form))))))
      ((consp form)
       (let ((operator (first form))
             (arguments (rest form))
             ;; Source-aware-defun-documentation: expose the
             ;; current form to eval-defun-form / eval-setq-form
             ;; so they can pull the parser's preceding-doc out
             ;; of *preceding-docs* and tag the binding cell.
             ;; Other special operators / function calls ignore
             ;; this binding.
             (*current-form* form))
         (cond
           ((special-operator-function operator)
            (eval-special-operator operator arguments context))
           (t
            (unless (or (lambda-form-p operator)
                        (typep operator 'autolisp-symbol)
                        (function-object-p operator)
                        (%evaluated-call-operator-p operator context))
              (signal-autolisp-runtime-error
               :invalid-call-operator
               "AutoLISP call operator must be a function name or lambda form, got ~S."
               operator))
            (let ((function
                    (cond
                      ((consp operator)
                       (%call-operator-function operator context))
                      ;; (eval (list f 2)), f a function object: AutoCAD
                      ;; calls it, BricsCAD refuses (function values).
                      ((function-object-p operator)
                       (check-function-object-operator operator context))
                      (t
                       (multiple-value-bind (binding boundp origin) (lookup-function operator context)
                         (declare (ignore origin))
                         (if boundp
                             (check-direct-call-value
                              (%named-list-function binding operator context)
                              (autolisp-symbol-name operator) context)
                             (resolve-unbound-function-or-signal operator context)))))))
              (apply #'call-autolisp-function-in-context
                     function
                     context
                     (mapcar (lambda (argument)
                               (autolisp-eval argument context))
                             arguments)))))))
      (t
       (signal-autolisp-runtime-error
        :invalid-form
        "Cannot evaluate AutoLISP form ~S."
        form)))))

(defun %current-dialect-product (&optional (context (current-evaluation-context)))
  "The product (:AUTOCAD, :BRICSCAD) the active dialect models, or NIL
(strict, clautolisp, lax)."
  (ignore-errors
   (clautolisp.autolisp-reader:autolisp-dialect-product
    (current-evaluation-dialect context))))

(defun autolisp-type (object)
  (cond
    ((null object) nil)
    ((typep object '(signed-byte 64))
     (intern-autolisp-symbol "INT"))
    ((typep object 'double-float)
     (intern-autolisp-symbol "REAL"))
    ((typep object 'autolisp-string)
     (intern-autolisp-symbol "STR"))
    ((typep object 'autolisp-symbol)
     (intern-autolisp-symbol "SYM"))
    ((consp object)
     (intern-autolisp-symbol "LIST"))
    ((typep object 'autolisp-file)
     (intern-autolisp-symbol "FILE"))
    ((typep object 'autolisp-ename)
     (intern-autolisp-symbol "ENAME"))
    ((typep object 'autolisp-pickset)
     (intern-autolisp-symbol "PICKSET"))
    ((typep object 'autolisp-subr)
     (intern-autolisp-symbol "SUBR"))
    ((typep object 'autolisp-usubr)
     ;; A user function -- DEFUN'd, LOADed or an evaluated LAMBDA -- is a
     ;; SUBR on AutoCAD 2022 and BricsCAD V25/V26/V27 alike
     ;; (type-of-defun-subr-or-usubr); USUBR is kept where no product is
     ;; modelled (strict, clautolisp, lax).
     (intern-autolisp-symbol
      (if (member (%current-dialect-product) '(:autocad :bricscad))
          "SUBR"
          "USUBR")))
    ((typep object 'autolisp-safearray)
     (intern-autolisp-symbol "SAFEARRAY"))
    ((typep object 'autolisp-variant)
     (intern-autolisp-symbol "VARIANT"))
    ((typep object 'autolisp-vla-object)
     (intern-autolisp-symbol "VLA-OBJECT"))
    ;; what vl-catch-all-apply returns on an error (entget-pointers probe,
    ;; section 13); TYPE signalled on it
    ((typep object 'autolisp-catch-all-error)
     (intern-autolisp-symbol "VL-CATCH-ALL-APPLY-ERROR"))
    ((typep object 'autolisp-lisp-object)
     ;; an opaque handle onto a CL object reports its own type designator,
     ;; e.g. (type (clal-make-window …)) -> WINDOW
     (intern-autolisp-symbol (autolisp-lisp-object-type-name object)))
    ;; a reactor: its type name, VLR-Command-Reactor (AutoCAD 2022, measured
    ;; 2026-12-18). The struct is defined later (ontology.lisp).
    ((let ((class (find-class 'reactor nil)))
       (and class (typep object class)))
     (intern-autolisp-symbol
      (string-upcase (reactor-type-name (reactor-kind object)))))
    (t
     (signal-autolisp-runtime-error
      :unknown-runtime-type
      "No AutoLISP runtime type designator is defined for ~S."
      object))))

(defun read-runtime-from-string (text &rest options &key &allow-other-keys)
  (reader-objects->runtime-values
   (read-result-objects
    (apply #'read-forms-from-string text options))))

(defun read-runtime-from-stream (stream &rest options &key &allow-other-keys)
  (reader-objects->runtime-values
   (read-result-objects
    (apply #'read-forms-from-stream stream options))))

(defun read-runtime-from-file (path &rest options &key &allow-other-keys)
  (reader-objects->runtime-values
   (read-result-objects
    (apply #'read-forms-from-file path options))))

(defun autolisp-read-from-string (text &rest options &key &allow-other-keys)
  (first (apply #'read-runtime-from-string text options)))

(defun autolisp-read-from-stream (stream &rest options &key &allow-other-keys)
  (first (apply #'read-runtime-from-stream stream options)))

(defun autolisp-read-from-file (path &rest options &key &allow-other-keys)
  (first (apply #'read-runtime-from-file path options)))

(defun lookup-autolisp-encoding-variable (name &optional (context (current-evaluation-context)))
  "The CL external-format the AutoLISP global NAME (a string naming an
encoding) designates, or NIL when it is unbound, empty or not a string."
  (handler-case
      (multiple-value-bind (value boundp)
          (lookup-variable (intern-autolisp-symbol name) context)
        (and boundp
             (typep value 'autolisp-string)
             (plusp (length (autolisp-string-value value)))
             (parse-locale-encoding-string (autolisp-string-value value))))
    (error () nil)))

(defun lookup-autolisp-file-encoding (&optional (context (current-evaluation-context)))
  "Resolve the AutoLISP-level *AUTOLISP-FILE-ENCODING* global to a
CL external-format keyword, or NIL when the global isn't bound
to a usable string. Lets a user's `(setq *autolisp-file-encoding*
\"ISO-8859-1\")' at the REPL actually take effect on the next
LOAD — without it the CL session slot (set at startup by the
CLI's -e flag) silently wins.

Used by both the input path (LOAD / read / read-line) and the
output path (OPEN for write/append, see OPEN-DEFAULT-EXTERNAL-FORMAT)
so a value written and read back under the same encoding round-trips."
  (handler-case
      (multiple-value-bind (value boundp)
          (lookup-variable (intern-autolisp-symbol "*AUTOLISP-FILE-ENCODING*")
                           context)
        (cond
          ((not boundp) nil)
          ((typep value 'autolisp-string)
           (parse-locale-encoding-string (autolisp-string-value value)))
          (t nil)))
    (error () nil)))

(defun call-in-file-compilation-unit (thunk)
  "Run THUNK -- the loading of one AutoLISP file -- inside a host
compilation unit when SPEED asks for eager compilation.

This is where `SPEED 3 compiles the whole file at once' actually happens,
and it needed no new machinery: at SPEED 3 every DEFUN compiles as it is
evaluated, so putting the LOAD inside one unit puts every one of that
file's compilations inside it too.

:OVERRIDE NIL, deliberately, and this is where the design note in
compiler.issue diverges from pjb's sketch. A nested unit with :OVERRIDE
T starts a FRESH one instead of joining the enclosing one -- which would
make CLAL-COMPILE-SYSTEM's system-wide unit inert, since each file it
loads would open its own. :OVERRIDE NIL is what lets a file's unit be
absorbed into a system's when there is one, and still create its own when
there is not.

WHAT THIS BUYS TODAY, precisely: a compilation unit defers
undefined-function warnings to its end, so a function called before it is
defined -- across files, in a system -- resolves quietly instead of
warning at every forward reference. The wider prize pjb named (coalescing
common literals, linking calls directly instead of through the symbol
binding) belongs to COMPILE-FILE, not to a run of COMPILE calls, and
arrives with the artefact writer."
  (if (autolisp-compile-eagerly-p)
      (with-muffled-host-compiler
        (with-compilation-unit (:override nil) (funcall thunk)))
      (funcall thunk)))

(defun %autocad-source-policy (external-format)
  "The AutoCAD source-decoding policy for EXTERNAL-FORMAT: :UNICODE for
UTF-8, :ANSI for windows-1252, NIL (plain decoding) for anything else."
  (let* ((base (if (consp external-format) (first external-format) external-format))
         (name (and base (string-upcase (string base)))))
    (cond ((member name '("UTF-8" "UTF8") :test #'equal) :unicode)
          ((member name '("WINDOWS-1252" "CP1252" "WINDOWS1252") :test #'equal) :ansi)
          (t nil))))

(defun autolisp-load-file-in-context (path context &rest read-options)
  ;; Source-file encoding precedence, when the caller did NOT pass
  ;; an explicit :external-format:
  ;;   1. AutoLISP-level *AUTOLISP-FILE-ENCODING* global. Lets the
  ;;      user override mid-session: (setq *autolisp-file-encoding*
  ;;      \"ISO-8859-1\") and the next LOAD picks the new encoding.
  ;;   2. CL-level session override (set by the CLI's `-e ENC' flag
  ;;      at startup; carried in the session's
  ;;      default-source-encoding slot).
  ;;   3. Dialect default — strict reads ISO-8859-1 (a 1-1 byte
  ;;      coding that never errors on Latin-1 / Windows-1252
  ;;      source); autocad-2026 / bricscad-v26 / clautolisp read
  ;;      UTF-8 (matches AutoCAD 2025+ / BricsCAD V26 defaults;
  ;;      autolisp-spec ch. 11, "Source-File and File-Stream
  ;;      Encoding").
  (let* ((options-have-external-format
          (loop for tail = read-options then (cddr tail)
                while tail
                thereis (eq (first tail) :external-format)))
         (global-encoding (unless options-have-external-format
                            (lookup-autolisp-file-encoding context)))
         (session (and context
                       (clautolisp.autolisp-runtime.internal::evaluation-context-session
                        context)))
         (session-encoding (and session
                                (runtime-session-default-source-encoding
                                 session)))
         (dialect (current-evaluation-dialect context))
         ;; LOAD must tokenize like the active session, just like the CLI's
         ;; entry file. Preserve explicit caller options (first keyword wins).
         ;; Otherwise vendor literals such as 1e-6 become strict-mode symbols.
         (read-options
          (append read-options
                  (list :token-mode
                        (clautolisp.autolisp-reader:autolisp-dialect-token-mode dialect)
                        :extended-string-escapes-p
                        (clautolisp.autolisp-reader:autolisp-dialect-extended-string-escapes-p dialect)
                        :warn-on-integer-overflow-p
                        (clautolisp.autolisp-reader:autolisp-dialect-warn-on-integer-overflow-p dialect)
                        :lone-cr-in-string
                        (%load-lone-cr-in-string dialect))))
         (effective-encoding
          (cond
            (options-have-external-format nil) ; caller supplied one
            (global-encoding global-encoding)
            (session-encoding session-encoding)
            (t (clautolisp.autolisp-reader:autolisp-dialect-default-source-encoding
                dialect))))
         ;; Under an AutoCAD dialect, the default source decoding is
         ;; AutoCAD's own rule, measured (E1, job 16931781178): at
         ;; windows-1252 (LISPSYS 0) a UTF-8 BOM is skipped; at UTF-8
         ;; (LISPSYS 1 / 2) a file that is not UTF-8 reads as
         ;; windows-1252. An explicit encoding (LOAD's third argument)
         ;; is honoured as given.
         (product (ignore-errors
                   (clautolisp.autolisp-reader:autolisp-dialect-product dialect)))
         (source-policy
          (and effective-encoding
               (case product
                 (:autocad (%autocad-source-policy effective-encoding))
                 ;; BricsCAD: a UTF-8 default falls back on the product's
                 ;; SYSCODEPAGE for a file that is not UTF-8 -- MacRoman on
                 ;; macOS, windows-1252 elsewhere. BricsCAD V26 macOS and
                 ;; V25 Windows both load their own non-UTF-8
                 ;; vle-extension.lsp and report SYSCODEPAGE MAC_ROMAN /
                 ;; ANSI_1252 (bricscad-macos-source-encoding-macroman,
                 ;; measured 2026-12-09).
                 (:bricscad (and (eq :unicode (%autocad-source-policy effective-encoding))
                                 (list :utf-8-or
                                       (if (eq :macos (ignore-errors
                                                       (clautolisp.autolisp-reader:autolisp-dialect-platform
                                                        dialect)))
                                           :mac-roman
                                           :cp1252))))
                 (t nil))))
         (effective-options
          (cond
            (source-policy
             (append read-options (list :source-policy source-policy)))
            (effective-encoding
             (append read-options
                     (list :external-format effective-encoding)))
            (t read-options))))
    (call-with-autolisp-error-handler
     (lambda ()
       ;; A file (re)load opens a new "load generation" for its FILE:LINE
       ;; breakpoints (aldo-command-from-repl.issue): the before-hook lets the
       ;; debugger clear their per-load arming so they re-resolve against the
       ;; new content, the after-hook lets it warn about any that moved. Both
       ;; NIL when the debug system is absent; the resolved namestring is used
       ;; so it matches the metadata source positions.
       (let ((resolved (ignore-errors (namestring (truename path)))))
         (when (and *before-load-file-hook* resolved)
           (funcall *before-load-file-hook* resolved))
         (multiple-value-prog1
             ;; ONE compilation unit for the whole file, INSIDE the load
             ;; generation rather than around it: the debugger's hooks
             ;; bracket the load, and the compiler's unit brackets the
             ;; forms it may compile while that load runs. Nesting them
             ;; the other way would put the after-hook inside the unit
             ;; and defer its warnings past the load it reports on.
             (call-in-file-compilation-unit
              (lambda ()
                ;; Top-level forms go through the compiled-eval model so a
                ;; file loaded under a debug session is instrumentable
                ;; (LOAD -> EVAL -> clal-compile). Outside a session this is
                ;; a plain eval-progn.
                (autolisp-eval-toplevel-progn
                 (handler-bind
                     ((clautolisp.autolisp-reader:lone-cr-in-string-literal
                        (lambda (condition)
                          (emit-lone-cr-in-string-warning
                           condition dialect
                           (getf effective-options :lone-cr-in-string))))
                      ;; -Ereplacement-in replaced undecodable bytes.
                      (clautolisp.autolisp-reader:input-bytes-replaced
                        (lambda (condition)
                          (emit-encoding-replacement-in-warning
                           "LOAD"
                           (clautolisp.autolisp-reader:input-bytes-replaced-pathname condition)
                           (clautolisp.autolisp-reader:input-bytes-replaced-count condition)
                           (clautolisp.autolisp-reader:input-bytes-replaced-external-format
                            condition)
                           (clautolisp.autolisp-reader:input-bytes-replaced-replacement
                            condition)))))
                   (apply #'read-runtime-from-file path
                          ;; The caller's :INPUT-REPLACEMENT, if any, comes
                          ;; first and wins (GETF takes the first).
                          (append effective-options
                                  (list :input-replacement
                                        (input-replacement-argument
                                         (resolve-encoding-replacement-in
                                          :context context))))))
                 context)))
           (when (and *after-load-file-hook* resolved)
             (funcall *after-load-file-hook* resolved)))))
     context)))

(defun autolisp-load-file (path &rest read-options)
  (apply #'autolisp-load-file-in-context
         path
         (default-evaluation-context)
         read-options))

;;; --- Standalone-evaluator entry points (Phase 6) -------------------
;;
;; Phase 6 adds a higher-level `run-autolisp-file` and
;; `run-autolisp-string` that wrap session creation, default-context
;; installation, and load+evaluate into a single call. The standalone
;; `clautolisp` executable consumes these entries.

(defun derive-reader-options-for-dialect (dialect &key source-name)
  "Build a reader-options struct from DIALECT, with SOURCE-NAME wired
through. Used by the standalone evaluator's load path."
  (clautolisp.autolisp-reader:reader-options-from-dialect
   dialect :source-name source-name))

(defun read-current-source (text &key source-name
                                      (context (current-evaluation-context)))
  "THE reader entry for interactively typed AutoLISP source
(interactor-design-revision.issue D2): read TEXT under the dialect in force
NOW — CURRENT-EVALUATION-DIALECT, so a mid-session
=(setq *AUTOLISP-DIALECT* 'lax)= takes effect immediately — and return the
list of runtime forms. Every interactor's sexp path reads through here: the
REPL turn, a `(FORM)' at DBG> / NAV>, the inspector's =e=, sedit's =e=. The
dialect is NOT interactor state; it influences only this read."
  (read-runtime-from-string
   text
   :options (derive-reader-options-for-dialect
             (current-evaluation-dialect context)
             :source-name (or source-name "<interactive>"))))

(defun make-default-runtime-context (&key dialect)
  "Create a fresh runtime session under DIALECT, install it as the
default evaluation context, and return the context. Use this when a
caller (e.g. the standalone evaluator or the REPL) needs to set up
host-level state — such as installing builtin function bindings —
before evaluation begins."
  (let* ((selected-dialect
          (or dialect (clautolisp.autolisp-reader:autolisp-dialect-strict)))
         (session (make-runtime-session :dialect selected-dialect))
         (context (make-evaluation-context :session session)))
    (set-default-evaluation-context context)
    context))

(defun run-autolisp-file (path &key dialect source-name setup-fn)
  "Read PATH under DIALECT, evaluate its forms in a fresh session, and
return the value of the last form. DIALECT defaults to the strict
profile. SOURCE-NAME, if supplied, is used in diagnostic spans;
otherwise the file's namestring is used. SETUP-FN, if supplied, is
called once with the new context after the session is installed but
before any source forms are read — typically used to install builtin
function bindings into the new session's namespace."
  (let* ((selected-dialect
          (or dialect (clautolisp.autolisp-reader:autolisp-dialect-strict)))
         (context (make-default-runtime-context :dialect selected-dialect)))
    (when setup-fn
      (funcall setup-fn context))
    (let* ((effective-source-name (or source-name (namestring path)))
           (options (derive-reader-options-for-dialect
                     selected-dialect :source-name effective-source-name)))
      (autolisp-load-file-in-context path context :options options))))

(defun run-autolisp-string (text &key dialect source-name setup-fn)
  "Read TEXT under DIALECT and evaluate every form sequentially in a
fresh session. Useful for `-x EXPR`-style command-line invocations.
SETUP-FN behaves as for `run-autolisp-file`."
  (let* ((selected-dialect
          (or dialect (clautolisp.autolisp-reader:autolisp-dialect-strict)))
         (context (make-default-runtime-context :dialect selected-dialect)))
    (when setup-fn
      (funcall setup-fn context))
    (let* ((options (derive-reader-options-for-dialect
                     selected-dialect :source-name (or source-name "<string>")))
           (forms (apply #'read-runtime-from-string text :options options
                         (when source-name (list :source-name source-name)))))
      (call-with-autolisp-error-handler
       (lambda () (autolisp-eval-progn forms context))
       context))))

;;; --- Encoding-dispatch diagnostics (Phase 4 of encoding-dispatch.issue) -

(defparameter *enc-diagnostic-stream* nil
  "Stream that encoding-dispatch diagnostics are written to.
NIL means SIGNAL-ENCODING-DIAGNOSTIC falls back to *error-output*
at call time. Tests rebind this to a string stream to assert on
diagnostic output without printing to the real stderr.")

(defparameter *enc-diagnostic-suppress-p* nil
  "When true, SIGNAL-ENCODING-DIAGNOSTIC is a no-op. Used by tests
that exercise the runtime path but don't want the diagnostic to
print, and by the per-file pragma mechanism documented in
encoding-dispatch.issue.")

(defparameter *enc-diagnostic-suppress-codes* '()
  "Per-code suppression set. SIGNAL-ENCODING-DIAGNOSTIC skips
emission when its CODE argument is a member. Updated by the
CLAL-SUPPRESS-ENC-DIAGNOSTIC / CLAL-ENABLE-ENC-DIAGNOSTIC builtins
(encoding-dispatch.issue Phase 10 'per-file pragma' surface) and
by tests that need to silence a specific code while keeping the
rest of the stream observable.")

(defparameter *enc-diagnostic-codes*
  '(:enc-foreign-dialect       ; spelling belongs to a non-selected dialect
    :enc-extension-used        ; --strict only: any encoding extension used
    :enc-unsupported-target    ; selected encoding cannot be expressed on host
    :enc-invalid-value         ; bad encoding name string
    :enc-lispsys-out-of-range  ; (setvar "LISPSYS" n) with n not in {0,1,2}
    :enc-codepage-mismatch     ; DWGCODEPAGE differs from SYSCODEPAGE
    :enc-unknown-codepage      ; SYSCODEPAGE string clautolisp cannot map
    :enc-host-dependent)       ; info-level: "ANSI" used in a write context
  "Closed set of diagnostic codes SIGNAL-ENCODING-DIAGNOSTIC accepts.
See issues/closed/encoding-dispatch.issue under 'Diagnostics' for the
authoritative descriptions.")

(defun %enc-dialect-is-lax-p ()
  "True when the current evaluation context's dialect is :lax.
Consulted by SIGNAL-ENCODING-DIAGNOSTIC to silence every encoding
diagnostic uniformly under --lax (encoding-dispatch.issue 'Dialect
matrix / --lax')."
  (let ((dialect (ignore-errors (current-evaluation-dialect))))
    (and dialect
         (eq :lax
             (clautolisp.autolisp-reader:autolisp-dialect-name dialect)))))

(defun signal-encoding-diagnostic (code format-control &rest format-args)
  "Emit an encoding-dispatch diagnostic with CODE (a keyword from
*ENC-DIAGNOSTIC-CODES*). Writes \"[enc-CODE] message\\n\" to
*ENC-DIAGNOSTIC-STREAM* (default *error-output*).

Three suppression gates, evaluated in order:

  1. *ENC-DIAGNOSTIC-SUPPRESS-P* — global silencer (tests, pragma
     'suppress all').
  2. CODE in *ENC-DIAGNOSTIC-SUPPRESS-CODES* — per-code pragma.
  3. The active dialect is :lax — the spec's catch-all 'accept
     everything quietly' mode.

The diagnostic is NEVER a runtime error — execution continues. The
caller has already decided that the form is honoured (so user code
stays runnable across dialects) and only the diagnosis is being
surfaced. Phase-4 surface; a structured diagnostic registry can
replace the textual stream in a later phase without changing the
call-site signature."
  (unless (member code *enc-diagnostic-codes*)
    (error "Unknown encoding-diagnostic code ~S; expected one of ~S."
           code *enc-diagnostic-codes*))
  (unless (or *enc-diagnostic-suppress-p*
              (member code *enc-diagnostic-suppress-codes*)
              (%enc-dialect-is-lax-p))
    (let ((stream (or *enc-diagnostic-stream* *error-output*))
          (code-name (string-downcase (symbol-name code))))
      (fresh-line stream)
      (format stream "[~A] " code-name)
      (apply #'format stream format-control format-args)
      (terpri stream)
      (force-output stream))))

;;; --- SECURELOAD trust diagnostics ----------------------------------
;;;
;;; Parallel to the encoding diagnostics above: the warn-and-proceed
;;; path of the SECURELOAD trust model (value 1) emits a diagnostic and
;;; continues. Same suppression model so tests / harnesses can silence
;;; it; :lax also silences (no gating under --lax).

(defparameter *secureload-diagnostic-stream* nil
  "Stream SECURELOAD trust diagnostics are written to. NIL falls back
to *error-output* at call time.")

(defparameter *secureload-diagnostic-suppress-p* nil
  "When true, SIGNAL-SECURELOAD-DIAGNOSTIC is a no-op. Bound by tests
and by harnesses that load their own trusted corpus.")

(defparameter *secureload-diagnostic-codes*
  '(:sec-untrusted-load     ; LOAD of a gated file from an untrusted location
    :sec-untrusted-open)    ; OPEN of a gated-extension file, untrusted location
  "Closed set of diagnostic codes SIGNAL-SECURELOAD-DIAGNOSTIC accepts.")

(defun signal-secureload-diagnostic (code format-control &rest format-args)
  "Emit a SECURELOAD trust diagnostic with CODE (a keyword from
*SECURELOAD-DIAGNOSTIC-CODES*) as \"[CODE] message\" to
*SECURELOAD-DIAGNOSTIC-STREAM* (default *error-output*). Suppressed by
*SECURELOAD-DIAGNOSTIC-SUPPRESS-P* or under the :lax dialect. Never a
runtime error — this is the warn-and-proceed path; the caller has
already decided to honour the load."
  (unless (member code *secureload-diagnostic-codes*)
    (error "Unknown secureload-diagnostic code ~S; expected one of ~S."
           code *secureload-diagnostic-codes*))
  (unless (or *secureload-diagnostic-suppress-p*
              (%enc-dialect-is-lax-p))
    (let ((stream (or *secureload-diagnostic-stream* *error-output*))
          (code-name (string-downcase (symbol-name code))))
      (fresh-line stream)
      (format stream "[~A] " code-name)
      (apply #'format stream format-control format-args)
      (terpri stream)
      (force-output stream))))

(defun call-with-suppressed-encoding-diagnostics (thunk)
  "Run THUNK with encoding-dispatch diagnostics suppressed.
Convenience for tests that exercise an encoding-dispatch code path
without printing to *error-output*."
  (let ((*enc-diagnostic-suppress-p* t))
    (funcall thunk)))
