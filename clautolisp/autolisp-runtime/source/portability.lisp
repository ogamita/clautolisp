;;;; -*- mode:lisp; coding:utf-8 -*-
;;;;
;;;; The dialect-portability knowledge base.
;;;;
;;;; autolisp-spec chapter 25 ("Normative Rules: Dialect Portability
;;;; Warnings") requires ONE knowledge base behind every portability
;;;; diagnostic, so that the run-time emitter and any future static
;;;; linter answer from the same table rather than from scattered
;;;; `case' forms. This file is that table; the emitters live in
;;;; api.lisp because they need the runtime's error signalling and the
;;;; once-per-occurrence dedup, and they consult this catalogue for
;;;; every decision that is knowledge rather than mechanism.
;;;;
;;;; Deliberately dependency-free: pure data plus lookup. It is loaded
;;;; before api.lisp and knows nothing about evaluation, which is what
;;;; lets a static analyser use it without starting a runtime.
;;;;
;;;; POPULATION POLICY. Entries are added as cross-vendor hazards are
;;;; CONFIRMED, not speculatively -- this is the policy the governing
;;;; issue (clautolisp-dialect-portability-warnings) sets, and it is
;;;; why this table is short while chapter 24 of the spec lists 473
;;;; BricsCAD-only names. Of those, 215 are implemented by clautolisp
;;;; today and are therefore genuine SILENT hazards: they run here and
;;;; on BricsCAD and fail on AutoCAD. That backlog is enumerated by
;;;; clautolisp/tools/portability-catalogue/extract-bricscad-only.sh
;;;; (regenerate rather than hand-transcribe) and is tracked in the
;;;; issue. Each entry needs its supporting-host set confirmed before
;;;; it lands here.

(in-package #:clautolisp.autolisp-runtime)

;;; ==================================================================
;;; PART 1 — the register of dialect warnings, keyed by TAG
;;; ==================================================================
;;;
;;; pjb's ruling of 2026-08-14 on clautolisp-dialect-portability-warnings,
;;; which is what settled the long-open "canonical message format"
;;; question:
;;;
;;;   1. "It's nice to have a unique tag identifying the warning. This
;;;      let us write a reference documentation for these warning giving
;;;      more detailed explanations and references than we may in a
;;;      warning message while executing the program."
;;;   2. Report the source file, the line, and the name of the function
;;;      concerned -- we warn once per occurrence, so we can afford to
;;;      spend a little time finding them.
;;;   3. The warning text itself is as clear and concise as it can be,
;;;      ideally standing on a single line.
;;;   4. The exact message is NOT formally specified anywhere.
;;;   5. Keep a register of these warnings, keyed by the [tag], holding
;;;      the message template, the detail of how the dialects diverge,
;;;      and the URLs to the diverging reference material. It becomes an
;;;      annex to the user manual.
;;;
;;; So the tag is the STABLE part of the contract -- it is what tests
;;; match, what a user greps for, and what the annex is indexed by --
;;; while the prose is free to improve. Everything a reader needs beyond
;;; one line lives here rather than in the message.
;;;
;;; This register is the ONE source: the emitters format from
;;; DIALECT-WARNING-MESSAGE and the manual annex is GENERATED from these
;;; entries (see RENDER-DIALECT-WARNINGS-ANNEX). Do not restate an
;;; entry's prose in the annex file by hand -- it would drift.

(defstruct (dialect-warning
            (:constructor %make-dialect-warning)
            (:conc-name %dialect-warning-))
  "One catalogued dialect warning: the register entry behind one [tag].

TAG         the bracketed identifier, e.g. \"path-dotdot\". STABLE: it is
            the warning's name in tests, in user greps, and in the annex.
TITLE       a short noun phrase naming the hazard.
KIND        which family the tag belongs to. They share the bracketed
            shape but not their mechanism, and flattening them would
            make the annex lie about how they behave:
            :portability       -- a construct one engine has and another
                                  does not. One templated message,
                                  emitted through %PORTABILITY-DIAGNOSTIC,
                                  gated by the construct catalogue.
            :extension-notice  -- a clautolisp extension used outside
                                  --dialect clautolisp. One message.
            :vendor-divergence -- the products answer the same form
                                  differently; the note says how.
            :encoding          -- a code from *ENC-DIAGNOSTIC-CODES*.
                                  Message VARIES by call site; suppressed
                                  per-code by CLAL-SUPPRESS-ENC-DIAGNOSTIC.
            :trust             -- a code from *SECURELOAD-DIAGNOSTIC-CODES*,
                                  the warn-and-proceed path of SECURELOAD.
MESSAGE     the one-line message, as a FORMAT control string. It is the
            whole runtime text after the tag and the location. EMPTY for
            the code families, whose text is written at each call site.
ARGUMENTS   what MESSAGE's format arguments are, in order -- for the
            maintainer, since a control string does not say.
EXAMPLE     one real diagnostic line, so the annex shows what the reader
            will actually see rather than a control string full of
            tildes. Kept beside MESSAGE so the two are revised together.
DIALECTS    how the construct varies across dialects: who provides it,
            who rejects it, who stays silent and why.
RATIONALE   why it is not portable -- the part that does not fit on the
            warning line and is the reason the annex exists.
OWNERS      who provides the construct, hence is silent about it: a list of
            :AUTOCAD, :BRICSCAD, :CLAUTOLISP. Empty for a divergence, which
            every dialect but lax reports; an emitter whose owner varies
            (an operator) passes it instead.
STRICT      what the mode :ERROR, the default of --strict, makes of the tag:
            :ERROR for what is wrong with the program's FORM (an operator, an
            argument shape the products do not share), :WARN for its data or
            its environment. NIL: by kind, :WARN for :encoding and :trust.
SILENCEABLE whether *AUTOLISP-WARN-OUT-OF-DIALECT* nil silences it. :DEFAULT:
            by kind, all but :encoding and :trust.
UNDER-LAX   true for a tag --lax reports too: it is not about a dialect.
REFERENCES  list of (LABEL . LOCATION): vendor documentation URLs, and
            in-repo documents/issues carrying the evidence. Empty vendor
            documentation is itself a finding for an undocumented
            extension, and is stated as such rather than left blank."
  (tag "" :type string)
  (title "" :type string)
  (kind :portability :type keyword)
  (message "" :type string)
  (arguments "" :type string)
  (example "" :type string)
  (dialects "" :type string)
  (rationale "" :type string)
  (owners '() :type list)
  (strict nil :type (member nil :error :warn))
  (silenceable :default :type (member :default t nil))
  (under-lax nil :type boolean)
  (references '() :type list))

(defun dialect-warning-tag (entry) (%dialect-warning-tag entry))
(defun dialect-warning-title (entry) (%dialect-warning-title entry))
(defun dialect-warning-kind (entry) (%dialect-warning-kind entry))
(defun dialect-warning-message (entry) (%dialect-warning-message entry))
(defun dialect-warning-arguments (entry) (%dialect-warning-arguments entry))
(defun dialect-warning-example (entry) (%dialect-warning-example entry))
(defun dialect-warning-dialects (entry) (%dialect-warning-dialects entry))
(defun dialect-warning-rationale (entry) (%dialect-warning-rationale entry))
(defun dialect-warning-references (entry) (%dialect-warning-references entry))
(defun dialect-warning-owners (entry) (%dialect-warning-owners entry))
(defun dialect-warning-under-lax-p (entry) (%dialect-warning-under-lax entry))

(defun dialect-warning-severity (entry)
  "What the portability warning mode :ERROR makes of the tag of ENTRY: :ERROR
(the line, then the error :NON-PORTABLE-CONSTRUCT) or :WARN (the line)."
  (or (%dialect-warning-strict entry)
      (case (%dialect-warning-kind entry)
        ((:encoding :trust) :warn)
        (t :error))))

(defun dialect-warning-silenceable-p (entry)
  "True when *AUTOLISP-WARN-OUT-OF-DIALECT* = nil silences the tag of ENTRY."
  (let ((value (%dialect-warning-silenceable entry)))
    (if (eq value :default)
        (not (member (%dialect-warning-kind entry) '(:encoding :trust)))
        value)))

(defvar *dialect-warnings* (make-hash-table :test #'equal)
  "TAG (a string) -> DIALECT-WARNING. The register.")

(defvar *dialect-warning-order* '()
  "Tags in registration order, so the annex and any listing come out in a
stable order rather than a hash-table's.")

(defun register-dialect-warning (&rest initargs &key tag &allow-other-keys)
  "Add or replace the register entry for TAG. Returns the entry."
  (let ((entry (apply #'%make-dialect-warning initargs)))
    (unless (gethash tag *dialect-warnings*)
      (setf *dialect-warning-order*
            (append *dialect-warning-order* (list tag))))
    (setf (gethash tag *dialect-warnings*) entry)))

(defun find-dialect-warning (tag)
  "The register entry for TAG (a string), or NIL."
  (and (stringp tag) (gethash tag *dialect-warnings*)))

(defun dialect-warning-tags ()
  "Every registered tag, in registration order."
  (copy-list *dialect-warning-order*))

(defun map-dialect-warnings (function)
  "Call FUNCTION on each register entry, in registration order. For the
annex generator and for any `--list-dialect-warnings' style report."
  (dolist (tag *dialect-warning-order*)
    (let ((entry (gethash tag *dialect-warnings*)))
      (when entry (funcall function entry)))))

;;; ------------------------------------------------------------------
;;; The register's entries
;;; ------------------------------------------------------------------
;;;
;;; MESSAGE keeps to one line and says only what this occurrence is: the
;;; construct, and the dialect it is not portable to. It deliberately no
;;; longer carries "use --dialect X to silence" -- that is advice, it is
;;; the same for every occurrence, and it belongs to the annex (pjb's
;;; points 1 and 3). The tag is what leads a reader there.

(register-dialect-warning
 :tag "lambda-list-extension"
 :title "Rest parameter in a lambda list"
 :message "~A `~A': rest parameter not portable to ~(~A~)"
 :arguments "WHO (\"DEFUN\" / \"LAMBDA\"), the token as written, the dialect name"
 :example ": [lambda-list-extension] drawing.lsp:12 in COMPUTE-AREA: DEFUN `&REST': rest parameter not portable to strict"
 :dialects
 "Portable AutoLISP has NO rest parameter: a defun/lambda lambda list is
`required* [/ locals*]' and nothing else.

`&REST' is a real, undocumented BricsCAD extension (V25 and V26) --
confirmed by harvest, EXTPROBE REST-BINDS=(2 3 4) -- and clautolisp
provides it. Silent under every BricsCAD dialect (bricscad-v25 ... v27),
clautolisp and lax; the AutoCAD dialects warn, --strict signals.

A bare `&' is NOT a rest separator: it is an ordinary symbol, and in a
lambda list an ordinary parameter name. It was clautolisp's own early
proposal; BricsCAD has `&REST' and rejects `&' (\"too few / too many
arguments\"), and AutoCAD wants neither (pjb, 2026-10-23)."
 :rationale
 "A function written with a rest parameter will not load on AutoCAD at
all. The warning fires when the defun/lambda is EVALUATED, so a guarded
branch that is never reached never warns."
 :references
 '(("clautolisp: the governing issue" . "issues/closed/clautolisp-dialect-portability-warnings.issue")
   ("clautolisp: harvest evidence" . "autolisp-spec/documentation/bricscad-undocumented-extensions.org")
   ("clautolisp: normative rules" . "autolisp-spec chapter 25, \"Normative Rules: Dialect Portability Warnings\"")))

(register-dialect-warning
 :tag "ext-bricscad-undocumented"
 :title "Undocumented BricsCAD Common-Lisp construct"
 :message "~A: BricsCAD extension, not portable to ~(~A~)"
 :arguments "the construct as written (\"LET\"), the dialect name"
 :example ": [ext-bricscad-undocumented] drawing.lsp:31 in DRAW-BLOCK: LET: BricsCAD extension, not portable to autocad-2026"
 :dialects
 "BricsCAD's AutoLISP quietly implements a few Common-Lisp constructs
that portable AutoLISP does not have, and that Bricsys does not
document. What the 2026-08-07 harvest against a real BricsCAD V26
established, construct by construct:

- LET exists and binds in PARALLEL, CL-style (EXTPROBE LET-SUM=3,
  LET-PARALLEL=(1 10): the inner Y saw the OUTER X). clautolisp
  implements it, so it is silent here and under --dialect bricscad.
- LET* does NOT exist on BricsCAD either (\"no function definition
  <LET*>\"), refuting what the issue had assumed. It is not a vendor
  extension at all, so clautolisp declines it.
- SETF exists but is BROKEN: it returns a constant sentinel 2 for every
  value written and does not assign at all (SETF-THEN-FOO=nil).
  clautolisp declines to imitate it.

Silent under every BricsCAD dialect (native),
--dialect clautolisp (implemented as a blessed extension) and --lax.
Warns under the AutoCAD dialects. Under --strict LET is absent: TYPE gives nil,
and using it prints this line, then the undefined-function error."
 :rationale
 "These constructs run on BricsCAD and on clautolisp and fail on
AutoCAD -- the most dangerous shape of non-portability, because nothing
in your development loop reveals it. The declined ones (SETF, LET*) are
a different case: calling them is already an `undefined function'
error, and the note exists to explain that the omission is deliberate."
 :references
 '(("clautolisp: harvest + per-construct evidence" . "autolisp-spec/documentation/bricscad-undocumented-extensions.org")
   ("clautolisp: the vendor issue" . "issues/open/bricscad-undocumented-clisms.issue")
   ("Bricsys documentation" . "NONE -- these constructs are undocumented by the vendor, which is precisely why this tag exists. Behaviour here is established by probing a real BricsCAD V26, not by reading a manual.")))

(register-dialect-warning
 :tag "path-dotdot"
 :title "`..' component in a path"
 :message "~A ~S: `..' resolves differently on POSIX and Windows"
 :arguments "WHO (the builtin name, e.g. \"OPEN\"), the path as written"
 :example ": [path-dotdot] drawing.lsp:42 in LOAD-BLOCK: OPEN \"../lib/a.dwg\": `..' resolves differently on POSIX and Windows"
 :dialects
 "This one does not vary by DIALECT so much as by the target's
OPERATING SYSTEM, which is why it warns almost everywhere:

- POSIX hosts -- clautolisp on every platform, and BricsCAD on macOS --
  resolve `..' PHYSICALLY (UP): the walk goes through the real
  directory, so a `..' through a missing directory FAILS, and a `..'
  after a symbolic link lands in the link TARGET's parent.
- Windows CADs -- AutoCAD and BricsCAD -- collapse `..' TEXTUALLY
  (BACK): it succeeds through a missing directory and ignores symbolic
  links entirely.

Even when both resolve, the two disagree the moment a symbolic link
precedes the `..'."
 :rationale
 "clautolisp chose UP everywhere (1.7.5) rather than following the host,
so that one program behaves the same on every platform. The warning is
what keeps that choice honest: it tells you the path is one whose
meaning changes when the program moves."
 :strict :warn
 :references
 '(("clautolisp: the probed matrix" . "issues/closed/cad-path-dotdot-resolution.issue")
   ("Autodesk: open (AutoLISP), 2024 ENU" . "https://help.autodesk.com/cloudhelp/2024/ENU/AutoCAD-AutoLISP-Reference/files/GUID-089A323F-21FF-4337-99A9-375758E23BA4.htm")))

(register-dialect-warning
 :tag "lone-cr-in-string"
 :title "Lone carriage return inside a string literal"
 :message "a carriage return alone inside a string literal is ~A here; AutoCAD keeps it, BricsCAD reads it as a line feed"
 :arguments "what this dialect makes of it (\"kept as CR (code 13)\" or \"read as LF (code 10)\")"
 :example ": [lone-cr-in-string] menu.lsp:12: a carriage return alone inside a string literal is kept as CR (code 13) here; AutoCAD keeps it, BricsCAD reads it as a line feed"
 :dialects
 "Only LOAD is concerned: a source file holding a CR (code 13) that is
not followed by an LF, written literally between the double quotes of a
string. A CR LF pair is read as one LF by every engine and is not
reported, nor is a `\\r' escape.

- AutoCAD (2022, Windows) keeps the CR: the string holds code 13.
- BricsCAD (V25 Windows, V26 macOS) reads it as a line feed: code 10.

No vendor document covers it, so the specification adopts neither
(an unresolved divergence): --dialect autocad keeps the CR,
--dialect bricscad turns it into an LF, and --dialect clautolisp and
--strict keep it, as READ does in every engine; so does --lax.

READ on a string holding a lone CR is NOT reported: every engine keeps
the CR there."
 :rationale
 "A lone CR in a source file is almost always an accident -- an editor
or a transfer that half-converted the line endings -- and the two
engines then build different strings from the same file, with nothing
visible in the source to say so. Write `\\r' or `\\n' to say which
one you mean."
 :references
 '(("clautolisp: the probed matrix" . "issues/closed/lone-cr-in-string-literal.issue")
   ("clautolisp: the probe" . "probes/sources/probe-multiline-string.lsp")
   ("Vendor documentation" . "NONE -- neither the Autodesk nor the Bricsys reference says whether a string literal may span lines; behaviour established by probing.")))

(register-dialect-warning
 :tag "path-slash-ellipsis"
 :title "Forward-slash `/...' subfolder-recursion wildcard"
 :message "~A ~S: `/...' needs the back-slash spelling on AutoCAD-Windows"
 :arguments "WHO (the builtin name, e.g. \"FINDFILE\"), the path as written"
 :example ": [path-slash-ellipsis] setup.lsp:7 in INIT: FINDFILE \"support/.../tools.lsp\": `/...' needs the back-slash spelling on AutoCAD-Windows"
 :dialects
 "AutoCAD's support/trusted-path syntax has a `...' wildcard meaning
\"this directory and all of its subfolders\". The SEPARATOR introducing
it is what is not portable:

- AutoCAD on Windows accepts only the back-slash spelling `\\...'; a
  forward-slash `/...' silently fails to expand -- no error, just no
  match, which is the worst failure mode.
- clautolisp and AutoCAD on macOS accept `/...'.

The difference is between the platforms of one product, so every dialect
but --lax reports it."
 :rationale
 "Silent non-expansion means the program does not fail where the mistake
is -- it fails later, looking like a missing file. Spelling it `\\...'
works on every target."
 :strict :warn
 :references
 '(("clautolisp: the platform axis" . "issues/open/dialect-platform-version-axis.issue")
   ("clautolisp: pathname mapping spec" . "clautolisp/documentation/clautolisp-windows-pathname-mapping-spec.org")))

(register-dialect-warning
 :tag "path-case"
 :title "Path found only by folding case"
 :message "~A ~S: found as ~S -- the case differs, and only a case-insensitive filesystem forgives it"
 :arguments "WHO (the builtin name, e.g. \"LOAD\"), the path as written, the real name"
 :example ": [path-case] sigfic.lsp:12 in LOAD-DIAL: LOAD \"dial/sigfic.lsp\": found as \"DIAL/SIGFIC.LSP\" -- the case differs, and only a case-insensitive filesystem forgives it"
 :dialects
 "This one is about the FILESYSTEM, not the dialect, so it warns
wherever the fold actually happened, --lax included. It is emitted only when
CLAUTOLISPCASEINSENSITIVEPATHS is 1 and a path was located under a name
that differs from the one written -- never on an exact match, which is
the common case and costs nothing.

Windows and macOS filesystems are case-insensitive by default, so a
program developed there never learns that its path spellings disagree
with the disk. Linux tells it, by failing. The sysvar exists so such a
corpus can run unmodified; the warning exists so that running it is not
the same as pretending the problem is gone."
 :rationale
 "A strict engine is the only one that VALIDATES the case of a path.
Silently folding would trade one lost signal for another: the program
would work here and keep the latent defect for the next strict system.
Warning keeps both -- the run proceeds, and the developer learns which
spelling is wrong and what the real name is. Without it the sysvar would
merely sweep the problem under the carpet."
 :strict :warn
 :under-lax t
 :references
 '(("clautolisp: the request and its incident" . "issues/closed/case-insensitive-pathname-resolution.issue")
   ("clautolisp: the `..' warning this is modelled on" . "issues/closed/cad-path-dotdot-resolution.issue")))

;;; ------------------------------------------------------------------
;;; :extension-notice — a clautolisp extension used out of dialect
;;; ------------------------------------------------------------------

(register-dialect-warning
 :tag "exit-status-extension"
 :title "Exit-status operator"
 :kind :extension-notice
 :message "`~A' is a clautolisp extension, not portable to ~(~A~)"
 :arguments "the form as written, the dialect name"
 :example ": [exit-status-extension] in MAIN: `(clal-exit 2)' is a clautolisp extension, not portable to strict"
 :dialects
 "Setting a process exit status from AutoLISP is a clautolisp notion: on
the CAD hosts there is no process of your own to give a status to. What
alfe does there instead is record the status through its own injected
=autolisp-set-status=, so the same program can report a result under
both."
 :rationale
 "The operator does not fail on a CAD host -- it simply has nowhere to
put the status, so a script relying on it to signal failure to a shell
would report success. The notice is what makes that visible before the
program is moved."
 :owners '(:clautolisp)
 :references
 '(("clautolisp: emitted by" . "clautolisp/autolisp-builtins-core/source/api.lisp, REQUIRE-EXIT-STATUS")))

(register-dialect-warning
 :tag "terpri-file-extension"
 :title "TERPRI with a file argument"
 :kind :extension-notice
 :message "`(terpri <file>)' is a clautolisp extension, not portable to ~(~A~)"
 :arguments "the dialect name"
 :example ": [terpri-file-extension] in WRITE-REPORT: `(terpri <file>)' is a clautolisp extension, not portable to autocad-2026"
 :dialects
 "AutoCAD 2026 and BricsCAD V26 both have =terpri=, but command-line
only: it takes no argument and writes a newline to the console. Passing
a file descriptor is a clautolisp extension."
 :rationale
 "The portable spelling is =(princ \"\\n\" <file>)=, which writes the same
byte on every engine. Left as-is, the call is a plain wrong-number-of-
arguments error on the vendor engines."
 :owners '(:clautolisp)
 :references
 '(("clautolisp: emitted by" . "clautolisp/autolisp-builtins-core/source/api.lisp, the TERPRI builtin")))

(register-dialect-warning
 :tag "errno-setvar"
 :title "SETVAR on the read-only ERRNO"
 :kind :portability
 :owners '(:clautolisp)
 :message "(setvar \"ERRNO\" ~A) is accepted by AutoCAD and BricsCAD although both document ERRNO as read-only; clautolisp writes the session errno"
 :arguments "the value written"
 :example ": [errno-setvar] in RUN-CASE: (setvar \"ERRNO\" 0) is accepted by AutoCAD and BricsCAD although both document ERRNO as read-only; clautolisp writes the session errno"
 :dialects
 "Both vendors document ERRNO as read-only, and both ACCEPT it: AutoCAD
2022 (accoreconsole), BricsCAD V25 (Windows) and BricsCAD V26 (macOS) ran
the error-processing catalogue, which resets ERRNO with (setvar \"ERRNO\"
0) before each of its cases; a refusal would have stopped it at the first.
The next failing builtin sets ERRNO again, as usual.

So every dialect but strict writes the session errno and SETVAR returns the
value; clautolisp, which has it as its own behaviour, says nothing.
Like [vl-catch-all-apply-arity], this is an UNDOCUMENTED tolerance that
every engine has, and relying on it is reported (pjb, 2026-11-03: \"with
warning\")."
 :rationale
 "A documented read-only variable that the engines happen to accept today
is not a promise for tomorrow's version. The (setvar \"ERRNO\" 0) idiom
before a call that may fail is common and works everywhere measured; the
notice only says that no vendor guarantees it."
 :references
 '(("clautolisp: the ticket" . "issues/closed/errno-setvar-accepted-by-vendors.issue")
   ("clautolisp: the measurement" . "probes/error-processing/probe-error-catalogue.lsp")
   ("Autodesk: ERRNO (System Variable)" . "https://help.autodesk.com/view/ACD/2026/ENU/?guid=GUID-08E19480-F87B-46E9-9C37-64693F95F680")
   ("Bricsys: ERRNO system variable" . "https://help.bricsys.com/en-us/document/system-variable-reference/e/errno-system-variable")))

(register-dialect-warning
 :tag "error-message-lost"
 :title "ERROR's message, lost on BricsCAD"
 :kind :portability
 :message "(error ~S) reports only \"error\" on BricsCAD: VL-CATCH-ALL-ERROR-MESSAGE and *error* never see the message; AutoCAD has no ERROR function"
 :arguments "the message given to ERROR"
 :example ": [error-message-lost] in C:RUN: (error \"no layer\") reports only \"error\" on BricsCAD: VL-CATCH-ALL-ERROR-MESSAGE and *error* never see the message; AutoCAD has no ERROR function"
 :dialects
 "BricsCAD has an undocumented ERROR function, but the message it is
given does not survive: (error \"msg\") reaches VL-CATCH-ALL-ERROR-MESSAGE
and the *error* handler as the bare word \"error\", on BricsCAD V25 and
V27 (Windows) and V26 (macOS), inside a command run from a script
(probe-error-handler.lsp, P12 and P12B). AutoCAD 2022 has no ERROR: the
call is \"no function definition: ERROR\".

Under --dialect bricscad clautolisp signals with the message \"error\",
as BricsCAD does, and reports it. Everywhere else the message is kept; ERROR
itself is reported by [vendor-operator] under --dialect autocad, and is absent
under --strict."
 :rationale
 "A program that reports its failures with ERROR shows the user nothing
on BricsCAD and stops with an undefined-function error on AutoCAD. The
portable spelling is a user function that prints the message and calls
(exit), or VL-EXIT-WITH-ERROR inside a separate-namespace VLX."
 :references
 '(("clautolisp: the ticket" . "issues/closed/error-processing-per-dialect.issue")
   ("clautolisp: the measurement" . "probes/error-processing/probe-error-handler.lsp")
   ("clautolisp: emitted by" . "clautolisp/autolisp-builtins-core/source/api.lisp, the ERROR builtin")))

(register-dialect-warning
 :tag "setvar-readback-differs"
 :title "SETVAR value the system variable cannot hold"
 :kind :portability
 :message "(setvar \"~A\" ~A) is accepted by BricsCAD but reads back ~A: ~A holds ~D-bit integers; AutoCAD refuses the value"
 :arguments "the variable, the value given, the value stored, the variable again, its width in bits"
 :example ": [setvar-readback-differs] in SAVE-COUNTER: (setvar \"USERI1\" 2147483648) is accepted by BricsCAD but reads back 0: USERI1 holds 16-bit integers; AutoCAD refuses the value"
 :dialects
 "BricsCAD's SETVAR returns the value given, but stores only what the
variable can hold: a 16-bit variable (USERI1..5, OSMODE, AUNITS, MAXSORT
...) keeps the low 16 bits, signed -- (setvar \"USERI1\" 2147483648) reads
back 0, 70000 reads back 4464 -- and a 32-bit one (TREEMAX ...) the low 32
bits. A real is first converted to a 32-bit integer, an out-of-range one
becoming -2147483648: (setvar \"USERI1\" 1e10) reads back 0. The range
check comes after the wrap for a 16-bit variable, so (setvar \"AUNITS\"
2147483648) is accepted (0) where 70000 (4464) is refused. For a 32-bit
variable with a range, Windows wraps before the check and macOS checks the
value given: (setvar \"HPOBJWARNING\" 4294967297) is 1 on V25 and V27
Windows, an error on V26 macOS. WARNINGMESSAGES is 64-bit on macOS, 32-bit
on Windows. Measured identically on V25 / V27 (Windows) and V26 (macOS)
otherwise (probe-useri.lsp, 2026-12-10).
AutoCAD refuses a value outside 16 bits for a 16-bit variable. Reported under
the BricsCAD dialects, when a stored value differs from the one given."
 :rationale
 "A program that stores a counter, a handle-derived number or a bit mask in
a USERIn variable reads back a different number with no error: the bug
surfaces far from the SETVAR. BricsCAD's 64-bit integers make the values
that trigger it easy to produce."
 :references
 '(("clautolisp: the measurement" . "probes/sources/probe-useri.lsp")
   ("clautolisp: the ticket" . "issues/closed/bricscad-setvar-integer-readback.issue")
   ("clautolisp: emitted by" . "clautolisp/cador/source/sysvar-api.lisp, VALIDATE-SETVAR-VALUE")))

(register-dialect-warning
 :tag "encoding-replacement"
 :title "Character the target encoding cannot hold"
 :kind :portability
 :message "~A: U+~4,'0X has no representation in ~A; ~S written in its place, and each CAD writes something different"
 :arguments "WHO (the builtin, e.g. \"WRITE-LINE\"), the character's code, the encoding, the text written instead"
 :example ": [encoding-replacement] in LOG-RESULT: WRITE-LINE: U+012C has no representation in CP1252; \",\" written in its place, and each CAD writes something different"
 :dialects
 "A character the target encoding cannot hold -- (chr 300) written through a
windows-1252 file -- is never an error on the vendor engines, and each does
something different with it (error-processing catalogue, cases 535-545,
2026-11-03):

- AutoCAD 2022 keeps the LOW BYTE of the code point: U+012C becomes \",\"
  (44), U+4E2D becomes \"-\" (45). It does so already in CHR, so the file
  only follows.
- BricsCAD V25 on Windows best-fits to the code page, the Windows
  WideCharToMultiByte default: U+012C becomes \"I\", U+4E2D becomes \"?\".
- BricsCAD V27 on Windows does so in PRINC, PRIN1 and PRINT; its WRITE-LINE
  writes the eight characters \\U+012C. WRITE-CHAR writes the low byte on
  V25 and V27 (2026-12-22).
- BricsCAD V26 on macOS writes the eight characters \\U+012C.

The specification adopts none. Each dialect behaves as its product
(pjb's rule, error-processing-per-dialect.issue section 7): --dialect autocad
keeps the low byte; --dialect bricscad best-fits on Windows and escapes on
macOS and Linux; --dialect clautolisp, --strict and --lax write the escape,
as BricsCAD V26 does -- nothing is lost and it reads back unambiguously. The
-Ereplacement-out / --encoding-replacement-out option, the
*AUTOLISP-ENCODING-REPLACEMENT-OUT* global and the CLAUTOLISPENCODINGREPLACEMENTOUT
system / environment variable choose for every dialect, =error= included (an
AutoLISP error vl-catch-all-apply catches, before anything is written).

It is reported even when the user chose the policy: the text will not read
back the same on another engine. Portable code wraps the write, or
writes an explicit Unicode file."
 :rationale
 "Except for the escape, the substitution loses the character. A program that depends on writing
characters outside its file's encoding behaves differently on every engine;
write such files with an explicit Unicode encoding -- (open f \"w\" \"utf8\")
on AutoCAD at LISPSYS 1 or 2, \"w,ccs=UTF-8\" on BricsCAD -- or keep to the
code page's characters."
 :strict :warn
 :references
 '(("clautolisp: the ticket" . "issues/closed/encoding-replacement-character-option.issue")
   ("clautolisp: the measurement" . "probes/error-processing/probe-error-catalogue.lsp")
   ("clautolisp: the user manual" . "clautolisp-user-manual.org, \"Source-file and terminal encoding\"")
   ("Microsoft: WideCharToMultiByte (best-fit)" . "https://learn.microsoft.com/en-us/windows/win32/api/stringapiset/nf-stringapiset-widechartomultibyte")))

(register-dialect-warning
 :tag "encoding-replacement-in"
 :title "Bytes the source or file encoding cannot decode"
 :kind :portability
 :message "~A: ~D byte~:P of ~A that ~A cannot decode read as ~A, as no CAD does"
 :arguments "WHO (\"LOAD\" or \"OPEN\"), the number of bytes, the file, the encoding, what they were read as"
 :example ": [encoding-replacement-in] LOAD: 2 bytes of /tmp/f.lsp that UTF-8 cannot decode read as \"?\", as no CAD does"
 :dialects
 "A read that meets bytes its encoding cannot decode signals by default, under
every dialect. The -Ereplacement-in / --encoding-replacement-in option, the
*AUTOLISP-ENCODING-REPLACEMENT-IN* global and the
CLAUTOLISPENCODINGREPLACEMENTIN system / environment variable choose instead
one character, or low-byte (each byte read as the code point of the same
value). The policy applies only where the read would signal: the AutoCAD
dialects' measured decodings (a source that is not UTF-8 reread as
windows-1252, (open f \"r\" \"utf8\") ending at the first bad byte) are left
as they are.

The vendors do not substitute this way, so the program reads different text on
a CAD."
 :rationale
 "The substitution loses the bytes. Portable code keeps its sources and data
files in the encoding they are read with, or names that encoding."
 :strict :warn
 :references
 '(("clautolisp: the ticket" . "issues/closed/encoding-replacement-in-option.issue")
   ("clautolisp: the user manual" . "clautolisp-user-manual.org, \"Source-file and terminal encoding\"")))

(register-dialect-warning
 :tag "printer-nil-file"
 :title "PRINC / PRINT / PRIN1 with an explicit NIL file"
 :kind :portability
 :message "(~(~A~) X nil): an explicit NIL file argument is documented by AutoCAD and BricsCAD (output to the command line) but rejected by AutoCAD 2022 (\"bad argument type: FILE nil\"); ~A"
 :arguments "the operator, and what clautolisp does under the dialect"
 :example ": [printer-nil-file] in REPORT: (princ X nil): an explicit NIL file argument is documented by AutoCAD and BricsCAD (output to the command line) but rejected by AutoCAD 2022 (\"bad argument type: FILE nil\"); clautolisp rejects it, as AutoCAD does"
 :dialects
 "Both references allow an explicit NIL file: Autodesk types the argument
\"File or nil\", Bricsys says \"if omitted or NIL is used, output goes to
command line\", and BricsCAD V26 (macOS) does so (measured 2026-11-04).
AutoCAD 2022 (accoreconsole, LISPSYS 0) rejects it for all three printers,
\"type d'argument incorrect: FILE nil\" (measured 2026-11-04): the
product contradicts its own reference, so the specification keeps the
documented behaviour as normative.

--dialect autocad (every version) reproduces AutoCAD's error; the other
dialects print to the command line. The one-argument call (princ X) is the
same everywhere and is not reported."
 :rationale
 "Code that passes NIL to mean \"the console\" -- a helper taking an
optional file, called without one -- works on BricsCAD and stops AutoCAD
2022 at the first print. The portable spelling is to omit the argument:
(if f (princ x f) (princ x))."
 :references
 '(("clautolisp: the ticket" . "issues/closed/autocad-output-explicit-nil-file-rejected.issue")
   ("Autodesk: princ (AutoLISP)" . "https://help.autodesk.com/cloudhelp/2026/ENU/AutoCAD-AutoLISP-Reference/files/GUID-7DDA298B-A97C-49C9-94BA-46C77B50AE99.htm")
   ("Bricsys: princ" . "https://developer.bricsys.com/bricscad/help/en_US/V26/DevRef/source/princ.htm")))

(register-dialect-warning
 :tag "clautolisp-sysvar"
 :title "clautolisp-only system variable"
 :kind :extension-notice
 :message "~A is a clautolisp system variable, not portable to ~(~A~)~@[; ~A~]"
 :arguments "the system variable's name, the dialect name, what the vendor uses instead (or NIL)"
 :example ": [clautolisp-sysvar] in MAKE-REPORT: CLAUTOLISPNEWDRAWINGTEMPLATE is a clautolisp system variable, not portable to bricscad-v26; BricsCAD's own is BASEFILE"
 :dialects
 "clautolisp has a few system variables of its own, with no vendor
counterpart of the same name -- CLAUTOLISPNEWDRAWINGTEMPLATE (the drawing
a new document starts from) and CLAUTOLISPDEFAULTDRAWINGFORMAT (the format
a drawing is saved in when nothing else decides). The rule (pjb,
2026-09-28): under a vendor dialect, the VENDOR's own system variable is
used when it has one, and the clautolisp one is the fallback, with this
notice.

- BricsCAD has both: BASEFILE (the default template file for new
  drawings) and SAVEFORMAT (the default save format), documented by
  Bricsys. Under --dialect bricscad-* they decide; the clautolisp
  template is consulted only when BASEFILE is empty, with the notice.
- AutoCAD has neither as a system variable (both are Options /
  profile settings, and neither is in the 2026 system-variable
  reference), so under --dialect autocad-* and --strict the clautolisp
  ones are used, with the notice.

Also emitted when a program reads or sets one of them with
GETVAR / SETVAR out of dialect; here the function of the once-per-caller rule
is the variable."
 :rationale
 "A program that relies on a clautolisp system variable gets a different
drawing, or a different file format, on the vendor's product -- where
the variable does not exist and GETVAR returns nil. The notice says so,
and names the vendor's own variable where there is one."
 :owners '(:clautolisp)
 :references
 '(("Bricsys: BASEFILE" . "https://help.bricsys.com/en-us/document/system-variable-reference/b/basefile-system-variable")
   ("Bricsys: SAVEFORMAT" . "https://help.bricsys.com/en-us/document/system-variable-reference/s/saveformat-system-variable")
   ("clautolisp: the decision" . "issues/closed/clal-drawing-sysvars-silent-out-of-dialect.issue")
   ("clautolisp: emitted by" . "clautolisp/cador/source/sysvars.lisp, sysvar-api.lisp")))

(register-dialect-warning
 :tag "vendor-operator"
 :title "vendor-only operator called out of its dialect"
 :kind :portability
 :message "~A is ~A-only operator, not portable to ~(~A~)"
 :arguments "the operator's name, the product that owns it (an AutoCAD, a BricsCAD or a clautolisp), the dialect name"
 :example ": [vendor-operator] in PARSE-CSV: VLE-STRING-SPLIT is a BricsCAD-only operator, not portable to strict"
 :dialects
 "clautolisp implements operators of BOTH vendors -- BricsCAD's VLE-*
family and its other extensions, AutoCAD's ACAD_* and Express Tools
functions where it can -- and every one of them is callable in every dialect
but --strict.

WHICH operators belong to one vendor only is the specification's call: the
`*** Availability' section of each Function Entry, compiled into
autolisp-runtime/source/operator-availability.lisp (generated; a wrong row
is corrected in the spec, then regenerated). An operator of a vendor warns,
per the spec's chapter 25 case 1 (an extension warns in every dialect
except its owner's and lax):

- under the OTHER vendor's dialects (a BricsCAD operator under
  --dialect autocad-*, and the reverse);
- under --dialect clautolisp (the portable subset plus clautolisp's OWN
  extensions -- not the vendors');
- never under its owner's dialects (any bricscad-* or autocad-*
  spelling, matched on the PRODUCT, so bricscad-mac is BricsCAD), and
  never under --lax.

Under --strict (the portable subset) such an operator is ABSENT: TYPE of its
name gives nil, so code guarded by (= (type vle-nth0) 'SUBR) takes its
portable branch, and a call prints this line, then signals the ordinary
undefined-function error. --portability-warning-mode warn makes it available
again, with the warning.

A few vendor-only operators are ADOPTED by clautolisp as its own extension
as well (*CLAUTOLISP-ADOPTED-OPERATORS*, today only ERROR, which BricsCAD has
and AutoCAD lacks): they keep their vendor owner, and are silent under
--clautolisp too, so they warn only where they are missing -- the other
vendor's dialects -- and are absent under strict.

A few operators that neither product has are clautolisp's own though their
names lack the prefix CLAL- (*CLAUTOLISP-ONLY-OPERATORS*): LCM, LOGXOR,
VL-CATCH-ALL-ERROR-STACK and VLR-DOCUMENT-REACTOR, and two slips of the
vendors' documentation, VLR-REACTION-NAME (for VLR-REACTION-NAMES) and
DOC_CLIPBOARD (for DOS_CLIPBOARD). They warn under the dialects of both
vendors, and are absent under strict.

Reported at the CALL (interpreted or compiled), never at read time."
 :rationale
 "A program that calls VLE-STRING-SPLIT runs on clautolisp and on
BricsCAD, and fails with `no function definition' on AutoCAD. The notice
says so at the first call, where the program still runs, rather than on the
customer's AutoCAD."
 :references
 '(("autolisp-spec: ch.25 Dialect Portability Warnings, case 1 (Extension)" . "autolisp-spec/documentation/autolisp-visual-lisp-specification-draft.org")
   ("clautolisp: the table (generated)" . "clautolisp/autolisp-runtime/source/operator-availability.lisp")
   ("clautolisp: the ticket" . "issues/closed/deferred-clautolisp-out-of-dialect-warnings.issue")
   ("clautolisp: ERROR, adopted from BricsCAD" . "issues/closed/clautolisp-error-silent-under-autocad.issue")))

(register-dialect-warning
 :tag "version-operator"
 :title "operator not in the dialect's version of the product"
 :kind :portability
 :message "~A is not in ~(~A~): ~A"
 :arguments "the operator's name, the dialect name, when the vendor added or removed it"
 :example ": [version-operator] in LOAD-ET: ACET-LOAD-EXPRESSTOOLS is not in autocad-2022: added in AutoCAD 2025"
 :dialects
 "A dialect may name a VERSION of its product (autocad-2022, bricscad-v25;
dialect-platform-version-axis). Some operators appeared, or were removed, in
a given release, per the vendor's documentation -- the table in
autolisp-runtime/source/operator-versions.lisp, each row citing its source
(pjb 2026-10-03: documented version differences are implemented in the
dialect versions even where they cannot be tested yet). A call of such an
operator under a dialect of that product whose version lacks it warns;
dialects without a version (strict, clautolisp, lax) never do."
 :rationale
 "A program that calls ACET-LOAD-EXPRESSTOOLS runs on AutoCAD 2025 and fails
with `no function definition' on AutoCAD 2022. Under --dialect autocad-2022
the notice says so at the first call."
 :references
 '(("Autodesk: What's New or Changed with AutoLISP" . "https://help.autodesk.com/cloudhelp/2024/ENU/AutoCAD-AutoLISP/files/GUID-037BF4D4-755E-4A5C-8136-80E85CCEDF3E.htm")
   ("Bricsys: release notes" . "https://boa.bricscad.octave.com/common/releasenotes.jsp")
   ("clautolisp: the table" . "clautolisp/autolisp-runtime/source/operator-versions.lisp")
   ("clautolisp: the ticket" . "issues/open/dialect-platform-version-axis.issue")))

;;; ------------------------------------------------------------------
;;; :vendor-divergence — clautolisp follows the spec, a vendor does not
;;; ------------------------------------------------------------------

(register-dialect-warning
 :tag "entmake-subclass-marker"
 :title "ENTMAKE data missing an R13+ subclass marker"
 :kind :vendor-divergence
 :message "~A is an R13+ entity; the autolisp-spec (per AutoCAD) requires the ~{(100 . ~S)~^, ~} subclass marker~P in the ENTMAKE / ENTMAKEX data; BricsCAD accepts them omitted. The create ~A."
 :arguments "the entity type, the missing markers, their number (for the plural), what clautolisp does under the dialect"
 :example ": [entmake-subclass-marker] in MAKE-LINE: LINE is an R13+ entity; the autolisp-spec (per AutoCAD) requires the (100 . \"AcDbLine\") subclass marker in the ENTMAKE / ENTMAKEX data; BricsCAD accepts them omitted. The create returns nil."
 :dialects
 "R13 and later entities carry subclass markers -- group-100 entries
naming each level of the class hierarchy -- and the autolisp-spec, which
follows AutoCAD, requires them in the ENTMAKE / ENTMAKEX data.

BricsCAD accepts the data with the markers omitted. That is a
RECOGNISED divergence, and clautolisp does NOT condone it: the create
returns nil under --autocad and --clautolisp, exactly as AutoCAD does."
 :rationale
 "This one bites in the direction people do not expect: code developed
against BricsCAD looks correct, and fails on AutoCAD by returning nil
from ENTMAKE with no other sign. Adding the markers works on both."
 :references
 '(("clautolisp: emitted by" . "clautolisp/cador/source/entity-api.lisp, EMIT-ENTMAKE-MARKER-DIVERGENCE-WARNING")
   ("clautolisp: divergence register" . "issues/closed/vendor-probe-autocad-bricscad-divergences.issue")))

(register-dialect-warning
 :tag "real-format"
 :title "a real AutoCAD and BricsCAD print differently"
 :kind :vendor-divergence
 :message "this real prints as ~A on AutoCAD and as ~A on BricsCAD (~A in clautolisp's own spelling)"
 :arguments "the AutoCAD spelling, the BricsCAD spelling, clautolisp's"
 :example ": [real-format] in SHOW: this real prints as 0.333333 on AutoCAD and as 0.333333333333333 on BricsCAD (0.3333333333333333 in clautolisp's own spelling)"
 :dialects
 "PRIN1, PRINC, PRINT and the VL-PRIN*-TO-STRING functions spell a real
the way the dialect's product does -- measured on AutoCAD 2022 and BricsCAD
V25 / V26 (probe-versions, 2026-10-25): AutoCAD prints six significant
digits (C %.6g, a point always in the mantissa: 0.333333, 1.0e+06,
1.0e-05), BricsCAD fifteen (C %.15g: 0.333333333333333, 1000000.0, 1e-05);
clautolisp, strict and lax keep clautolisp's own spelling (pjb, 2026-10-25:
\"keep the 3 variants\"). Neither vendor's choice follows from a format
specifier, so a program whose output depends on it is not portable.

Reported when a printed real is one the two products spell differently -- more
than six significant digits, or outside the range where both print it plainly.
RTOS and COMMAND tokens are not concerned: they keep the full value."
 :rationale
 "A report or a file written with PRINC shows 0.333333 on AutoCAD and
0.333333333333333 on BricsCAD -- and a program that READs it back gets a
different number on each. RTOS (with an explicit precision) is the portable
way to print a real."
 :strict :warn
 :references
 '(("clautolisp: the printer" . "clautolisp/autolisp-runtime/source/api.lisp, AUTOLISP-PRINT-REAL")
   ("clautolisp: the measurement" . "probes/sources/probe-versions.lsp")
   ("clautolisp: the ticket" . "issues/open/dialect-platform-version-axis.issue")))

(register-dialect-warning
 :tag "vl-catch-all-apply-arity"
 :title "VL-CATCH-ALL-APPLY called without an argument list"
 :kind :portability
 :message "(vl-catch-all-apply f) without an argument list works on AutoCAD and BricsCAD but is documented by neither; --dialect strict asks for the documented subset. Pass nil explicitly."
 :arguments "none"
 :example ": [vl-catch-all-apply-arity] in LOAD-VLE: (vl-catch-all-apply f) without an argument list works on AutoCAD and BricsCAD but is documented by neither; --dialect strict asks for the documented subset. Pass nil explicitly."
 :dialects
 "Autodesk's documentation gives arg-list as REQUIRED, and this
specification followed it. BOTH ENGINES ACCEPT IT OMITTED, and both
treat the missing list as empty -- measured, not inferred:

  BricsCAD V26 -- the vle-extension.lsp shipped inside the application
  and loaded by the engine at startup calls (vl-catch-all-apply
  'vl-load-com). An engine rejecting the form could not load its own
  file.

  AutoCAD 2022 -- probe run 20260817T070448Z on a real accoreconsole:
  (vl-catch-all-apply (lambda () 42)) returned 42, and the same call on
  a function requiring an argument produced the engine's own arity error
  (\"nombre d'arguments insuffisants\"), which is what an EMPTY list
  produces.

So this is NOT a vendor divergence -- there is nothing for one engine to
do differently from the other. It is an UNDOCUMENTED tolerance, and that
is a different hazard: --strict means the documented portable subset, so
it alone reports it; every other dialect is silent, the products agreeing."
 :rationale
 "Two engines agreeing today is not a promise for tomorrow. Nothing in
either vendor's documentation obliges them to keep accepting the
one-argument form, and code that relies on it has no contract to point
at when a future version tightens the check. Passing nil explicitly
costs four characters and means the same thing everywhere.

The warning briefly said the opposite -- that BricsCAD tolerated what
AutoCAD refused -- on the strength of the documentation alone. The probe
that settled it is kept in the tree precisely so the claim rests on a
measurement."
 :references
 '(("clautolisp: emitted by" . "clautolisp/autolisp-builtins-core/source/api.lisp, EMIT-VL-CATCH-ALL-APPLY-ARITY-WARNING")
   ("clautolisp: the probe that measured both engines" . "probes/sources/probe-vl-catch-all-apply.lsp")
   ("clautolisp: issue" . "issues/closed/vl-catch-all-apply-optional-arglist.issue")
   ("BricsCAD: the vendor file that uses it" . "BricsCAD V26.app/Contents/MacOS/vle-extension.lsp")))

(register-dialect-warning
 :tag "entmakex-invalid-insert"
 :title "ENTMAKE / ENTMAKEX of an INSERT referencing an undefined block"
 :kind :portability
 :message "cador accepted an INSERT rejected by AutoCAD and BricsCAD: block ~A is undefined (its group-2 name resolves to no BLOCK_RECORD); the create returns nil under the autocad and bricscad dialects."
 :arguments "the group-2 block name"
 :example ": [entmakex-invalid-insert] cador accepted an INSERT rejected by AutoCAD and BricsCAD: block SCHME_TEST_C1 is undefined (its group-2 name resolves to no BLOCK_RECORD); the create returns nil under the autocad and bricscad dialects."
 :dialects
 "An INSERT whose group-2 block name does not resolve to a BLOCK_RECORD is
rejected by BOTH AutoCAD and BricsCAD: entmake / entmakex return nil and
nothing is added to the database (a block reference must reference a block).
This is NOT a vendor divergence -- the two engines agree. Evidence: SCHME+ C1
made cador pass on an INSERT to the undefined block SCHME_TEST_C1 while both
real-CAD jobs failed (AutoCAD Fabrik job 511433, BricsCAD job 511434).

cador historically kept a permissive construction mode that accepted the
invalid INSERT, which hid invalid DXF fixtures until the suite reached a real
CAD. The per-dialect resolution:

- --dialect autocad-* / bricscad-* -- REJECT (return nil), matching the
  vendor; silent.
- --dialect clautolisp -- keep the permissive mode (return the ename), and
  WARN: the acceptance is a cador leniency, not portable.
- --strict -- signal.
- --lax -- accept, silent."
 :rationale
 "A DXF fixture or production path that entmakes an INSERT to a block it never
defined is broken everywhere except cador's permissive mode; catching it at
create time -- by rejecting under the vendor dialects, warning under
clautolisp and signalling under strict -- stops the error hiding until a real CAD job fails. The
immediately checkable invariant is that the group-2 name resolves to a
BLOCK_RECORD; group 66 announcing an attribute sequence that no ATTRIB/SEQEND
completes is the related, deferred check."
 :references
 '(("clautolisp: emitted by" . "clautolisp/cador/source/entity-api.lisp, EMIT-ENTMAKEX-INVALID-INSERT-WARNING")
   ("clautolisp: issue" . "issues/closed/cador-entmakex-invalid-insert-dialect-warning.issue")
   ("clautolisp: normative rules" . "autolisp-spec chapter 25, \"Normative Rules: Dialect Portability Warnings\"")))

(register-dialect-warning
 :tag "entmake-pointer-value"
 :title "ENTMAKE / ENTMAKEX / ENTMOD with a handle string in a pointer group code"
 :kind :portability
 :message "~A: ~A -- AutoCAD and BricsCAD refuse this group (a pointer code takes an ENAME, AutoCAD's 320-329 a handle string); clautolisp stores it as given, which is not portable."
 :arguments "the operator (ENTMAKE / ENTMAKEX / ENTMOD) and the offending pair"
 :example ": [entmake-pointer-value] ENTMAKEX: (340 . \"2A\") -- AutoCAD and BricsCAD refuse this group (a pointer code takes an ENAME, AutoCAD's 320-329 a handle string); clautolisp stores it as given, which is not portable."
 :dialects
 "MEASURED 2026-10-08 (probes/sources/probe-entget-pointers.lsp; AutoCAD
2022 job 17026569911, BricsCAD V25 job 17026569912, BricsCAD V26 job
17026569913): both vendors SIGNAL AN ERROR when ENTMAKEX or ENTMOD receives
a handle string in a pointer group code (330-369, 390-399, 480-481) --
AutoCAD \"bad DXF group: (340 . \\\"2A2\\\")\", BricsCAD \"bad argument
type <(340 . \\\"95\\\")> ; expected ENTITYNAME at [invalid DXF/XED
data]\". 320-329 differ: AutoCAD wants a string there and refuses an ename;
BricsCAD wants an ename and refuses a string. clautolisp before 2.3.7 stored
the handle string, and entget returned it as a string.

- --dialect autocad-* / bricscad-* -- the vendor's error, worded as the
  vendor words it; silent otherwise.
- --dialect clautolisp -- store the value as given, and WARN.
- --strict -- signal.
- --lax -- store it, silent."
 :rationale
 "A program that builds a pointer from (cdr (assoc 5 ...)) instead of the
ename works on cador and fails on both CADs; the warning names the pair before
a real CAD job does."
 :references
 '(("clautolisp: emitted by" . "clautolisp/cador/source/entity-api.lisp, EMIT-ENTMAKE-POINTER-VALUE-WARNING")
   ("clautolisp: the probe that measured both engines" . "probes/sources/probe-entget-pointers.lsp")
   ("clautolisp: issue" . "issues/closed/cador-entget-pointer-codes-are-handle-strings.issue")))

(register-dialect-warning
 :tag "entmod-nongraphical"
 :title "ENTMOD of an XRECORD that has data"
 :kind :vendor-divergence
 :message "entmod on an XRECORD that has data: AutoCAD adds the data of the list to them, BricsCAD puts them in their place; clautolisp ~A here. Make a new XRECORD in its place."
 :arguments "what clautolisp does under the dialect"
 :example ": [entmod-nongraphical] in UPDATE-XREC: entmod on an XRECORD that has data: AutoCAD adds the data of the list to them, BricsCAD puts them in their place; clautolisp adds them here. Make a new XRECORD in its place."
 :dialects
 "The BricsCAD dialects and lax put the data in the place of those that are there, the others add them, as AutoCAD.
Every dialect but lax warns."
 :rationale
 "On AutoCAD (assoc 1 (entget x)) still finds the old value after such an ENTMOD, which looks as if nothing had
happened, and to write a list back as ENTGET gave it doubles the data. What does the same on both products: entmakex a
new XRECORD, dictremove the old one, dictadd the new one, entdel the old one. ENTMOD of a DICTIONARY, a GROUP, an
MLINESTYLE or a LAYOUT changes it alike on both."
 :references
 '(("clautolisp: emitted by" . "clautolisp/cador/source/entity-api.lisp, %ENTMOD-OBJECT-GROUPS")
   ("probe" . "probes/sunset/probe-entmod-objects.lsp")))

(register-dialect-warning
 :tag "foreach-empty-body"
 :title "FOREACH with no body — return value"
 :kind :vendor-divergence
 :message "a FOREACH with no body returns nil under the specification and AutoCAD, but the list under BricsCAD; clautolisp returns ~A under ~(~A~)"
 :arguments "what clautolisp returns (\"the list\" / \"nil\"), the dialect name"
 :example ": [foreach-empty-body] in DRAIN: a FOREACH with no body returns nil under the specification and AutoCAD, but the list under BricsCAD; clautolisp returns the list under bricscad-v27"
 :dialects
 "The autolisp-spec says FOREACH yields \"the final body value, or nil if
no body exists\"; AutoCAD (2022, 2026) follows it and returns nil for a
body-less FOREACH over a non-empty list. BricsCAD (V25 Windows, V26 macOS)
returns the LIST instead -- the value its loop left in the accumulator,
plausibly an implementation accident.

clautolisp returns nil under --autocad and --clautolisp (the spec value),
and reproduces BricsCAD's list under --dialect bricscad and --lax."
 :rationale
 "An empty loop body is not exotic -- (while (setq i (cdr i))) drains a
list the same way -- so a program can depend on this return without a line
that looks unusual. The warning names the hazard; the dialect switch lets
BricsCAD-targeted code get BricsCAD's answer."
 :references
 '(("clautolisp: emitted by" . "clautolisp/autolisp-runtime/source/api.lisp, FOREACH-EMPTY-BODY-RESULT")
   ("clautolisp: the ticket" . "issues/closed/foreach-empty-body-return-diverges.issue")))

(defparameter +function-values-dialects+
  "Measured 2026-12-18 in loaded code on AutoCAD 2022 accoreconsole
(LISPSYS 0) and BricsCAD V25.2 Windows. AutoCAD keeps FUNCTION OBJECTS
(SUBR / USUBR: a bare (lambda ...), a DEFUN'd or built-in function's value)
apart from DESIGNATORS (a symbol, a '(lambda ...) list, and the list
(function (lambda ...)) returns there). Only a direct call (f x) accepts a
function object; only the function argument of APPLY, MAPCAR,
VL-CATCH-ALL-APPLY, VL-EVERY, VL-SOME, VL-MEMBER-IF(-NOT),
VL-REMOVE-IF(-NOT), VL-SORT and VL-SORT-I accepts a designator -- even
(mapcar (lambda (x) ...) l) and (apply + l) are \"bad function\" there.
EVAL of a list whose operator is a function object works. BricsCAD accepts
all of it except a '(lambda ...) list called directly (\"improper DEFUN
argument list\") and EVAL of a function-object operator (\"no function
definition\"); its (function (lambda ...)) is a function object.

clautolisp follows each product under its dialects (the AutoCAD errors
under the legacy engine: before 2021, or LISPSYS 0 -- the 2021+ engine is
unmeasured, so the autocad dialects accept there); --clautolisp and --lax
accept everything. What is outside the intersection is reported at the use.")

(defparameter +function-values-rationale+
  "The portable intersection is simple to follow: CALL function objects
(a bare lambda, a DEFUN'd or built-in function), PASS designators
('name, '(lambda ...), (function (lambda ...))) to the built-ins that take
a function. Which kind a value is gets decided where it is MADE, but only
matters where it is USED, often far away -- so the warning fires at the use
and names the form the value came from.")

(defparameter +function-values-references+
  '(("clautolisp: emitted by" . "clautolisp/autolisp-runtime/source/api.lisp, CHECK-DIRECT-CALL-VALUE / CHECK-FUNCTION-ARGUMENT-VALUE / CHECK-FUNCTION-OBJECT-OPERATOR")
    ("clautolisp: the probe that measured both engines" . "probes/sunset/probe-function-values.lsp")
    ("clautolisp: issue" . "issues/closed/deferred-autocad-function-lambda-variable-call.issue")))

(register-dialect-warning
 :tag "function-list-called"
 :title "A lambda list called directly"
 :kind :vendor-divergence
 :message "~A is called directly, but its value is the list made by ~A: AutoCAD refuses that (\"bad function\"), and so does BricsCAD for a quoted lambda. Call a function object -- a bare (lambda ...) or a DEFUN'd function."
 :arguments "the name called; the form the value came from"
 :example ": [function-list-called] in C:DEMO: F is called directly, but its value is the list made by '(LAMBDA (X) (* X 10)): AutoCAD refuses that (\"bad function\"), and so does BricsCAD for a quoted lambda. Call a function object -- a bare (lambda ...) or a DEFUN'd function."
 :dialects +function-values-dialects+
 :rationale +function-values-rationale+
 :references +function-values-references+)

(register-dialect-warning
 :tag "function-object-argument"
 :title "A function object given to APPLY, MAPCAR and the like"
 :kind :vendor-divergence
 :message "~A is given ~A, a function object: AutoCAD refuses one there (\"bad function\"); BricsCAD accepts it. Pass a designator -- 'name, '(lambda ...) or (function (lambda ...))."
 :arguments "the built-in; the form the function object came from"
 :example ": [function-object-argument] in C:DEMO: MAPCAR is given (LAMBDA (X) (* X 10)), a function object: AutoCAD refuses one there (\"bad function\"); BricsCAD accepts it. Pass a designator -- 'name, '(lambda ...) or (function (lambda ...))."
 :dialects +function-values-dialects+
 :rationale +function-values-rationale+
 :references +function-values-references+)

(register-dialect-warning
 :tag "function-object-operator"
 :title "EVAL of a form whose operator is a function object"
 :kind :vendor-divergence
 :message "a form is evaluated whose operator is ~A, a function object: AutoCAD calls it, BricsCAD refuses it (\"no function definition\"). Put a symbol in the operator position."
 :arguments "the form the function object came from"
 :example ": [function-object-operator] in C:DEMO: a form is evaluated whose operator is (LAMBDA (X) (* X 10)), a function object: AutoCAD calls it, BricsCAD refuses it (\"no function definition\"). Put a symbol in the operator position."
 :dialects +function-values-dialects+
 :rationale +function-values-rationale+
 :references +function-values-references+)

(register-dialect-warning
 :tag "list-function-argument"
 :title "A DEFUN-Q list function given as a value to APPLY, MAPCAR and the like"
 :kind :vendor-divergence
 :message "~A is given the list function ~A as a value: AutoCAD refuses that (\"bad argument type: numberp: nil\"); BricsCAD calls it. Pass its name -- (apply 'dq ...) -- which both call."
 :arguments "the built-in; the list function"
 :example ": [list-function-argument] in C:DEMO: APPLY is given the list function ((A / B) (SETQ B 1) (+ A B)) as a value: AutoCAD refuses that (\"bad argument type: numberp: nil\"); BricsCAD calls it. Pass its name -- (apply 'dq ...) -- which both call."
 :dialects
 "Measured 2026-12-18 on AutoCAD 2022 accoreconsole (LISPSYS 0) with the
DEFUN-Q part of autolisp-front-end/tests/scenarios/entities/
defunq-alias-optkw-probe.lsp, and 2026-12-13 on BricsCAD V27. A list
function -- a DEFUN-Q function's value, or any list whose car is a lambda
list, '((x) (* x 2)) -- is called by both products when called directly,
(dq 2), and when named, (apply 'dq ...), (mapcar 'dq ...). Given AS A VALUE
to APPLY or MAPCAR, (apply dq '(5)), (apply '((x) ...) l), AutoCAD signals
\"bad argument type: numberp: nil\"; BricsCAD calls it.

clautolisp signals AutoCAD's error under the AutoCAD dialects at LISPSYS 0
(or before 2021); every other dialect calls it."
 :rationale
 "A DEFUN-Q function is a list, so passing it around as a value looks
natural, and BricsCAD lets it work. Its NAME works everywhere."
 :references
 '(("clautolisp: emitted by" . "clautolisp/autolisp-runtime/source/api.lisp, CHECK-FUNCTION-ARGUMENT-VALUE")
   ("clautolisp: issue" . "issues/closed/defun-q-function-is-a-list.issue")))

(register-dialect-warning
 :tag "read-leading-comment"
 :title "READ on a string starting with a comment"
 :kind :vendor-divergence
 :message "(read ...) of a string starting with a ~A comment returns NIL at once on BricsCAD V25 and V26, and the object after the comment on AutoCAD and BricsCAD V27; clautolisp ~A under ~(~A~)"
 :arguments "the comment kind (\"line\" / \"block\"), what this call does, the dialect name"
 :example ": [read-leading-comment] in PARSE: (read ...) of a string starting with a line comment returns NIL at once on BricsCAD V25 and V26, and the object after the comment on AutoCAD and BricsCAD V27; clautolisp returns NIL under bricscad-v26"
 :dialects
 "Neither vendor's `read' reference page documents comment-handling in
its string argument at all (Autodesk's and Bricsys' pages are both
silent on it), and the two real engines do not even agree with EACH
OTHER -- confirmed live against real installs, not inferred:

  (read \"; foo\\nbar\")     -- a leading `;' LINE comment
  (read \";| foo |; bar\")   -- a leading `;| ... |;' BLOCK comment

- BricsCAD (V25 Windows, V26 macOS) returns NIL for BOTH forms: the
  instant the first non-blank content it meets is any comment, before
  any real object, it behaves as if EOF were reached immediately.
  BricsCAD V27 (27.1.05 and 27.1.07, Windows) skips the comment, of
  either kind, and returns the following object, like clautolisp.
- AutoCAD 2022 (Windows) skips a leading comment of either kind and
  returns the following object -- the same as clautolisp's own reader
  (a block comment before 3 reads as 3, probe reader-printer 2026-11-17;
  the block-comment NIL first reported was not reproduced).
- clautolisp's own reader is uniform and lenient: it always skips a
  leading comment, of either kind, and returns the following object.

So `--dialect bricscad-v25' / `bricscad-v26' reproduce BricsCAD's NIL for
both kinds, and every other dialect skips the comment."
 :rationale
 "A caller who wrote or generated a leading comment -- a `;;;;' file
header, or an `;| ... |;' doc block -- and then handed the whole text
to `read' as a STRING (rather than `load'ing it as a file) gets a
silently different answer depending on which real engine runs it: an
object on AutoCAD, NIL on BricsCAD, for the identical string. The
warning surfaces that before it becomes a `nil where NAME was' bug
several calls later."
 :references
 '(("clautolisp: the governing issue" . "issues/closed/read-string-does-not-skip-comments.issue")
   ("clautolisp: emitted by" . "clautolisp/autolisp-builtins-core/source/api.lisp, EMIT-READ-LEADING-COMMENT-WARNING")
   ("Autodesk: read (AutoLISP), 2026 CHS" . "https://help.autodesk.com/cloudhelp/2026/CHS/AutoCAD-MAC-AutoLISP-Reference/files/GUID-5B50BB3E-C244-46E8-85D8-6A2D48B1FE51.htm")
   ("Bricsys: read (DevRef V26)" . "https://developer.bricsys.com/bricscad/help/en_US/V26/DevRef/source/read.htm")))

(register-dialect-warning
 :tag "comparison-divergence"
 :title "< <= > >= on arguments the products order differently"
 :kind :vendor-divergence
 :message "(~A ...) stops at the first false pair on AutoCAD, which also accepts (>= x nil) and (<= nil x) for any x; BricsCAD signals a type error for these arguments. clautolisp ~A under ~(~A~)"
 :arguments "the operator, what clautolisp does (\"signals, as BricsCAD\" / \"follows AutoCAD\"), the dialect name"
 :example ": [comparison-divergence] in IN-RANGE: (< ...) stops at the first false pair on AutoCAD, which also accepts (>= x nil) and (<= nil x) for any x; BricsCAD signals a type error for these arguments. clautolisp follows AutoCAD under clautolisp"
 :dialects
 "AutoCAD compares the pairs from the left and stops at the first false one,
so (< 2 1 'a) is nil there; it accepts nil on the right of >= and on the left
of <= whatever the other argument. BricsCAD checks every pair and signals a
type error for one it cannot compare. The BricsCAD dialects signal; the others
follow AutoCAD. Arguments both products compare, or both refuse, are not
reported."
 :rationale
 "A comparison with an unset variable, (>= x nil), silently answers T on
AutoCAD and stops the program on BricsCAD."
 :references
 '(("clautolisp: emitted by" . "clautolisp/autolisp-builtins-core/source/api.lisp, RELATIONAL-ORDER-P")
   ("clautolisp: the ticket" . "issues/closed/comparison-operators-vendor-semantics.issue")))

;;; --- the divergences of the error catalogue ------------------------------
;;;
;;; One tag by family (pjb, 2026-12-23, deferred-dialect-warning-rules-section-7).
;;; Their emitters go through REPORT-VENDOR-DIVERGENCE (api.lisp), which fills
;;; the same four places. The values were measured on AutoCAD 2022 and BricsCAD
;;; V25 / V26 / V27: probes/error-processing/ and probes/sunset/.

(defparameter +catalogue-divergence-message+ "~A given ~A: ~A on AutoCAD, ~A on BricsCAD"
  "The message of every tag of this family.")

(register-dialect-warning
 :tag "improper-list"
 :title "Dotted lists, and atoms, where a list is due"
 :kind :vendor-divergence
 :message +catalogue-divergence-message+
 :arguments "the function; what it was given; what AutoCAD does; what BricsCAD does"
 :example ": [improper-list] in C:DEMO: APPEND given a dotted list: an error on AutoCAD, its end ignored, but in the last place on BricsCAD"
 :dialects
 "AutoCAD 2022 signals for the end of a dotted list given to LAST, APPEND, APPLY,
MAPCAR, SUBST and VL-LIST->STRING, for the end of the one FOREACH walks (after the body
ran for each element), and for an atom given to SUBST or FOREACH; it refuses a
list of GRVECS that ends before a second point. BricsCAD V25 / V27 ignore the end
(APPEND keeps it in the last place) and answer the atom.
The BricsCAD dialects do as BricsCAD, the AutoCAD ones as AutoCAD; clautolisp and
lax signal, except for a dotted list in the last place of APPEND and for SUBST,
which keep the end or the atom, and for GRVECS."
 :rationale
 "A dotted pair in the place of a list is mostly a mistake (cons for list),
which BricsCAD hides."
 :references
 '(("clautolisp: the ticket" . "issues/closed/deferred-error-catalogue-lists.issue")))

(register-dialect-warning
 :tag "real-for-integer"
 :title "A real where an integer is due"
 :kind :vendor-divergence
 :message +catalogue-divergence-message+
 :arguments "the function; what it was given; what AutoCAD does; what BricsCAD does"
 :example ": [real-for-integer] in C:DEMO: NTH given the real 1.9 for an integer: an error on AutoCAD, the real truncated on BricsCAD"
 :dialects
 "AutoCAD 2022 signals. BricsCAD V25 / V27 truncate the real in CHR, NTH, SUBSTR,
BOOLE, LSH, ALLOC, VL-STRING-ELT, the starts of the VL-STRING- searches, the modes
and precisions of RTOS, ANGTOS, ANGTOF and DISTOF and the coordinate systems of
TRANS, and accept one for an integer group of ENTMAKE. ITOA, LOGAND, ~, GCD and VL-LIST->STRING refuse a real
on both, and are not reported. The BricsCAD dialects truncate, the others signal,
but for TRANS (a real with an integral value) and ENTMAKE, where clautolisp and lax
accept the real."
 :rationale
 "(/ n 2.0) used as an index works on BricsCAD and stops on AutoCAD. Use FIX."
 :references
 '(("clautolisp: the ticket" . "issues/closed/deferred-error-catalogue-strings-numbers.issue")))

(register-dialect-warning
 :tag "only-argument"
 :title "One argument that is not of the right type"
 :kind :vendor-divergence
 :message +catalogue-divergence-message+
 :arguments "the function; what it was given; what AutoCAD does; what BricsCAD does"
 :example ": [only-argument] in C:DEMO: + given one argument that is no number: an error on AutoCAD, the argument itself on BricsCAD"
 :dialects
 "BricsCAD V25 / V27 return the only argument of +, *, /, MAX, MIN and STRCAT without
looking at its type: (+ nil) is nil, (strcat 1) is 1. AutoCAD 2022 signals. (- nil)
is an error on both. (boole 0 5) is 0 on BricsCAD, 5 on AutoCAD, 0 being the operator
whose value is always 0. (logand) is 0 on AutoCAD, -1 on BricsCAD; TEXTBOX of a list
without a text is nil on AutoCAD, an empty box on BricsCAD. The BricsCAD dialects do as BricsCAD, the others as AutoCAD."
 :rationale
 "(apply '+ l) and (apply 'strcat l) with a list of one wrong element do not
stop on BricsCAD; the wrong value goes on."
 :references
 '(("clautolisp: the ticket" . "issues/closed/deferred-error-catalogue-strings-numbers.issue")))

(register-dialect-warning
 :tag "start-beyond-end"
 :title "A search that starts beyond the end of the string"
 :kind :vendor-divergence
 :message +catalogue-divergence-message+
 :arguments "the function; what it was given; what AutoCAD does; what BricsCAD does"
 :example ": [start-beyond-end] in C:DEMO: VL-STRING-SEARCH given a start beyond the end of the string: an error on AutoCAD, nothing found on BricsCAD"
 :dialects
 "VL-STRING-SEARCH, VL-STRING-POSITION and VL-STRING-SUBST with a start greater than
the length of the string: an error on AutoCAD 2022; on BricsCAD V25 / V27 nothing is
found (nil, or the string unchanged). A start equal to the length finds nothing on both.
The AutoCAD dialects signal, the others do as BricsCAD."
 :rationale
 "A loop that searches on from the last hit stops with an error on AutoCAD only."
 :references
 '(("clautolisp: the ticket" . "issues/closed/deferred-error-catalogue-strings-numbers.issue")))

(register-dialect-warning
 :tag "non-string-argument"
 :title "A symbol, or anything else, where a string is due"
 :kind :vendor-divergence
 :message +catalogue-divergence-message+
 :arguments "the function; what it was given; what AutoCAD does; what BricsCAD does"
 :example ": [non-string-argument] in C:DEMO: VL-STRING-SEARCH given a symbol for a string: the name of the symbol on AutoCAD, an error on BricsCAD"
 :dialects
 "AutoCAD 2022 takes a symbol for its name in VL-STRING-SEARCH, VL-STRING-SUBST and
GETVAR; BricsCAD V25 / V27 refuse it. BricsCAD looks at the new text of
VL-STRING-SUBST only when there is something to replace, so (vl-string-subst nil
\"a\" \"b\") is \"b\" there and an error on AutoCAD. Each product's dialects do as it
does; the others signal in both cases."
 :rationale
 "Works on one product, stops the program on the other."
 :references
 '(("clautolisp: the ticket" . "issues/closed/deferred-error-catalogue-strings-numbers.issue")))

(register-dialect-warning
 :tag "repeated-character"
 :title "VL-STRING-TRANSLATE with a character twice in its first string"
 :kind :vendor-divergence
 :message +catalogue-divergence-message+
 :arguments "the function; what it was given; what AutoCAD does; what BricsCAD does"
 :example ": [repeated-character] in C:DEMO: VL-STRING-TRANSLATE given a character twice in its first string: the last one counts on AutoCAD, the first one counts on BricsCAD"
 :dialects
 "(vl-string-translate \"aa\" \"xy\" \"a\") is \"y\" on AutoCAD 2022, \"x\" on BricsCAD V25 /
V27. The AutoCAD dialects take the last, the others the first. Reported when the
result differs."
 :rationale
 "The same call gives two texts."
 :references
 '(("clautolisp: the ticket" . "issues/closed/deferred-error-catalogue-strings-numbers.issue")))

(register-dialect-warning
 :tag "unit-mode"
 :title "RTOS, ANGTOS and DISTOF: modes and texts one product refuses"
 :kind :vendor-divergence
 :message +catalogue-divergence-message+
 :arguments "the function; what it was given; what AutoCAD does; what BricsCAD does"
 :example ": [unit-mode] in C:DEMO: RTOS given a mode below the first one: an error on AutoCAD, the mode of the drawing on BricsCAD"
 :dialects
 "AutoCAD 2022 refuses a mode below the first (1 for RTOS, 0 for ANGTOS) and a negative
precision; BricsCAD V25 / V27 take such a mode, and the precision -1, for the one of the
system variable. ANGTOS refuses a precision above 32 on BricsCAD only. DISTOF
refuses a mode outside 1 to 5 on AutoCAD; BricsCAD reads the text all the same, and
reads feet and inches in every mode, where AutoCAD answers nil but in modes 3 and 4.
Each product's dialects do as it does; clautolisp and lax accept the low modes and
read texts as AutoCAD."
 :rationale
 "A mode computed, or read from a file, that one product refuses."
 :references
 '(("clautolisp: the ticket" . "issues/closed/deferred-error-catalogue-strings-numbers.issue")))

(register-dialect-warning
 :tag "number-text"
 :title "RTOS, ANGTOS, ANGTOF, DISTOF and CVUNIT: a text or a number that is another on the other product"
 :kind :vendor-divergence
 :strict :warn
 :message +catalogue-divergence-message+
 :arguments "the function; what it was given; what AutoCAD does; what BricsCAD does"
 :example ": [number-text] in C:DEMO: ANGTOF given an angle after <: it is read on AutoCAD, nil on BricsCAD"
 :dialects
 "While UNITMODE is 1 AutoCAD 2022's RTOS writes the form that can be typed, 1'3-1/2\"; BricsCAD
V25's still 1'-3 1/2\". AutoCAD writes no exponent beyond 99. ANGTOS on BricsCAD takes the bits 1
and 2 of DIMZIN as it does 4 and 8. ANGTOF on AutoCAD reads an angle after <, a sign before
the minutes, a bearing without marks in the units of the mode, and answers nil from 2147483648
degrees on. DISTOF reads 1/2' on AutoCAD, 1.5 1/2 on BricsCAD. CVUNIT knows the units of
AutoCAD's acad.unt; rad, deg, gradian and revolution are not among them. The dialects of
each product do as it does; the others follow AutoCAD. A value halfway between two texts,
which the products round differently in rare cases, is not reported."
 :rationale
 "A text written to a file on one product and read on the other."
 :references
 '(("probe" . "probes/sunset/probe-numbers-as-texts.lsp")
   ("probe" . "probes/sunset/probe-numbers-as-texts-2.lsp")
   ("probe" . "probes/sunset/probe-cvunit.lsp")))

(register-dialect-warning
 :tag "number-type"
 :title "MAX and MIN of integers and reals"
 :kind :vendor-divergence
 :strict :warn
 :message +catalogue-divergence-message+
 :arguments "the function; what it was given; what AutoCAD does; what BricsCAD does"
 :example ": [number-type] in C:DEMO: MAX given integers and reals: a real on AutoCAD, the number itself on BricsCAD"
 :dialects
 "When one argument of MAX or MIN is a real and the answer an integer, AutoCAD 2022 makes
it a real, as it documents: (max 3 2.0) is 3.0. BricsCAD V25 answers the integer 3. The
dialects of BricsCAD do as it does; the others follow AutoCAD. Not reported when the answer
is one of the reals."
 :rationale
 "(/ (max n 1.0) 2) divides integers on BricsCAD, and ITOA of the answer is an error on
AutoCAD."
 :references
 '(("probe" . "probes/sunset/probe-number-functions.lsp")))

(register-dialect-warning
 :tag "string-place"
 :title "The end of a string, the root of a file name, names of dots"
 :kind :vendor-divergence
 :strict :warn
 :message +catalogue-divergence-message+
 :arguments "the function; what it was given; what AutoCAD does; what BricsCAD does"
 :example ": [string-place] in C:DEMO: VL-FILENAME- given a file in the root: the root with its separator on AutoCAD, without it on BricsCAD"
 :dialects
 "VL-FILENAME-DIRECTORY of \"c:\\\\f\" is \"c:\\\\\" on AutoCAD 2022, \"c:\" on BricsCAD V25, of \"/f\" \"/\"
and \"\"; AutoCAD drops all the separators at the end, BricsCAD one. A name such as \".x\" is a
name without extension on AutoCAD, an extension without name on BricsCAD.
VL-STRING-POSITION finds the code 0 at the end of the string on BricsCAD, nowhere on
AutoCAD. The dialects of BricsCAD do as it does; the others follow AutoCAD."
 :rationale
 "A path put together again with strcat has a separator too many or too few."
 :references
 '(("probe" . "probes/sunset/probe-string-functions.lsp")
   ("probe" . "probes/sunset/probe-letter-case.lsp")))

(register-dialect-warning
 :tag "file-answer"
 :title "OPEN and the functions of files given a folder, a rare mode, nil"
 :kind :vendor-divergence
 :strict :warn
 :message +catalogue-divergence-message+
 :arguments "the function; what it was given; what AutoCAD does; what BricsCAD does"
 :example ": [file-answer] in C:DEMO: VL-FILE-RENAME given a folder: T, it is renamed on AutoCAD, nil on BricsCAD"
 :dialects
 "OPEN: of the mode the first letter counts on AutoCAD 2022, \"write\" is \"w\"; BricsCAD V25 opens
nothing for a mode that the C runtime does not know; an empty mode is nil on AutoCAD, an error
on BricsCAD. VL-FILE-RENAME renames folders on AutoCAD only. VL-FILE-COPY appends a file to
itself on AutoCAD only. FINDFILE of a folder with a separator at the end is nil on AutoCAD, the
folder on BricsCAD. VL-DIRECTORY-FILES takes nil as its third argument on AutoCAD only, a
folder or a pattern that is no text on BricsCAD only. FNSPLITL of a folder, of \"*.dwg\" and of
\".dwg\" is nil on AutoCAD, the parts on BricsCAD. The dialects of BricsCAD do as it does;
the others follow AutoCAD."
 :rationale
 "A program that works on one product finds no file on the other."
 :references
 '(("probe" . "probes/sunset/probe-file-functions.lsp") ("probe" . "probes/sunset/probe-split-file-names.lsp")))

(register-dialect-warning
 :tag "function-definition"
 :title "A function without a body, or with odd local variables"
 :kind :vendor-divergence
 :strict :warn
 :message +catalogue-divergence-message+
 :arguments "the function; what it was given; what AutoCAD does; what BricsCAD does"
 :example ": [function-definition] in C:DEMO: DEFUN given no expression for the body: an error on AutoCAD, a function that gives nil on BricsCAD"
 :dialects
 "(defun f ()) and (lambda ()) are errors on AutoCAD 2022; on BricsCAD V25 the function answers
nil. nil, T, a number or a second / among the local variables is an error on AutoCAD, BricsCAD
takes it. The AutoCAD dialects signal, the others do as BricsCAD."
 :rationale
 "A function left to be written stops the loading of the file on AutoCAD."
 :references
 '(("probe" . "probes/sunset/probe-evaluation.lsp")
   ("probe" . "probes/sunset/probe-evaluation-2.lsp")))

(register-dialect-warning
 :tag "selection-filter"
 :title "a filter of SSGET, or an entity name, that the products take differently"
 :kind :vendor-divergence
 :strict :warn
 :message +catalogue-divergence-message+
 :arguments "the function; what it was given; what AutoCAD does; what BricsCAD does"
 :example ": [selection-filter] in C:DEMO: SSGET given a list for a number: an error on AutoCAD, the pair is passed over on BricsCAD"
 :dialects
 "AutoCAD 2022 refuses a filter with a real for a group code or for the integer of a group, a group
code that does not exist and groups of extended data outside of -3; BricsCAD V25 takes such reals and
passes over the others. A filter with nothing but lists of two or three numbers, such as
((10 1.0 2.0)), is taken for points by BricsCAD, which finds everything: add another group. One
relational operator before a point is for its first coordinate on AutoCAD; BricsCAD compares the whole
point with = and !=, and finds nothing with the others. Before a direction (210) AutoCAD takes = and !=
only. After the operator before a number AutoCAD takes *, BricsCAD nothing. The group 38 is the Z of any
object on AutoCAD; BricsCAD finds it in a LWPOLYLINE only. AutoCAD finds nothing with a handle (5), nor
with data after the name in a group -3. An XOR with more than two operands finds nothing on AutoCAD.
SSNAME with an index beyond 32 bits is an error on AutoCAD, nil
on BricsCAD. REDRAW of a record of a table is nil on AutoCAD, an error on BricsCAD. The dialects of
BricsCAD do as it does; the others follow AutoCAD."
 :rationale
 "A program that works on one product selects other entities on the other."
 :references
 '(("probe" . "probes/sunset/probe-selection-functions.lsp")
   ("probe" . "probes/sunset/probe-selection-filters.lsp")
   ("probe" . "probes/sunset/probe-selection-filters-3.lsp")
   ("probe" . "probes/sunset/probe-selection-filters-4.lsp")
   ("probe" . "probes/sunset/probe-point-functions.lsp")))

(register-dialect-warning
 :tag "linetype-file"
 :title "a file of linetypes that the products take differently"
 :kind :vendor-divergence
 :strict :warn
 :message +catalogue-divergence-message+
 :arguments "the function; what it was given; what AutoCAD does; what BricsCAD does"
 :example ": [linetype-file] in C:DEMO: vlax-invoke-method given a pattern of one dash, in a file of linetypes: the linetype is refused on AutoCAD, it is loaded on BricsCAD"
 :dialects
 "AutoCAD 2022 refuses a pattern in a file of linetypes that has one dash or more than twelve, begins with a gap, has nothing
but dots, or has something that is no number: a blank before a comma, nothing between two commas, a unit after an angle.
BricsCAD V25 takes the number that is in front, or 0, and the first twelve dashes. Of several linetypes that Linetypes.Load
is given AutoCAD loads the ones after one that is there already, BricsCAD does not; both signal an error. The dialects of
BricsCAD do as it does; the others follow AutoCAD."
 :rationale
 "A file of linetypes that loads on one product does not on the other."
 :references
 '(("probe" . "probes/sunset/probe-linetype-files.lsp")
   ("probe" . "probes/sunset/probe-linetype-files-2.lsp")))

(register-dialect-warning
 :tag "curve-answer"
 :title "a function vlax-curve-* that answers otherwise on the other product"
 :kind :vendor-divergence
 :strict :warn
 :message +catalogue-divergence-message+
 :arguments "the function; what it was given; what AutoCAD answers; what BricsCAD answers"
 :example ": [curve-answer] in C:DEMO: VLAX-CURVE-GETPOINTATPARAM given a curve and -1: (0.4 0.2 0) on AutoCAD, nil on BricsCAD"
 :dialects
 "The parameters and distances outside a curve, the direction given to
VLAX-CURVE-GETCLOSESTPOINTTOPROJECTION with a third argument that is not nil (BricsCAD goes on past
the ends, AutoCAD does not), lines without length, polylines of one vertex, and the area of a
ray, a leader or a polyline that crosses itself: AutoCAD 2022 and BricsCAD V25 do not answer
alike. clautolisp computes both answers, gives that of the dialect's product (AutoCAD's under
strict, clautolisp and lax) and warns when they differ. Not for ellipses and splines."
 :rationale
 "A program that takes nil for `not on the curve' on one product gets a point or a number on the other."
 :references
 '(("probe" . "probes/sunset/probe-curve-functions.lsp")
   ("probe" . "probes/sunset/probe-curve-functions-2.lsp")
   ("probe" . "probes/sunset/probe-curve-functions-3.lsp")))

(register-dialect-warning
 :tag "reactor-answer"
 :title "a function of reactors that the products answer in another way"
 :kind :vendor-divergence
 :strict :warn
 :message +catalogue-divergence-message+
 :arguments "the function; what it was given; what AutoCAD does; what BricsCAD does"
 :example ": [reactor-answer] in C:DEMO: VLR-OWNER-REMOVE given an owner: it remains one on AutoCAD, it is one no more on BricsCAD"
 :dialects
 "VLR-OWNER-REMOVE changes nothing on AutoCAD 2022: VLR-OWNERS goes on listing the object, and its
changes go on calling the callbacks; the documentation, BricsCAD V25 and the dialects of no
product take it out. AutoCAD makes a reactor without callbacks, or without any argument; BricsCAD
signals an error. For a reaction that the type does not have, or a callback that is no symbol,
AutoCAD signals an error and BricsCAD gives nil. A callback named by a string is called on AutoCAD
only. VLR-REACTION-SET gives the name of the callback as a string on AutoCAD, the symbol on
BricsCAD. VLR-REACTORS, VLR-REMOVE-ALL and VLR-OWNERS list the latest first on AutoCAD, last on
BricsCAD; what is no type is an error on AutoCAD, and left out on BricsCAD. VLR-PERS-LIST lists all
persistent reactors on AutoCAD, on BricsCAD only those in service, or the one given.
VLR-NOTIFICATION of a removed reactor is an error on AutoCAD. The dialects of BricsCAD do as it
does; the others follow AutoCAD, but for VLR-OWNER-REMOVE and VLR-NOTIFICATION."
 :rationale
 "A program that works on one product hears of other events, or stops with an error, on the other."
 :references
 '(("probe" . "probes/sunset/probe-reactor-functions.lsp")
   ("probe" . "probes/sunset/probe-reactor-functions-2.lsp")))

(register-dialect-warning
 :tag "namespace-answer"
 :title "a function of namespaces and applications that the products answer in another way"
 :kind :vendor-divergence
 :strict :warn
 :message +catalogue-divergence-message+
 :arguments "the function; what it was given; what AutoCAD does; what BricsCAD does"
 :example ": [namespace-answer] in C:DEMO: VL-BB-SET given a symbol or an error object: it is put there on AutoCAD, nil is on BricsCAD"
 :dialects
 "VL-BB-SET of a function, or of a list with one, is an error on AutoCAD 2022; BricsCAD V25 puts
nil on the blackboard for a function, and for a symbol, a file and an error object, which AutoCAD
puts there but for the file, an error. VL-ACAD-DEFUN gives the number of the function on AutoCAD,
as documented, T on BricsCAD. VL-DOC-IMPORT from a program of the document is nil or an error on
AutoCAD, T on BricsCAD; VL-DOC-EXPORT of what is no name an error, T. VL-UNLOAD-VLX and
VL-LIST-EXPORTED-FUNCTIONS of an application that is not loaded are errors on AutoCAD. The dialects
of BricsCAD do as it does, the others follow AutoCAD, but without these last errors where no
product is followed."
 :rationale
 "What one drawing leaves for another on the blackboard is not there on the other product."
 :references
 '(("probe" . "probes/sunset/probe-namespaces.lsp")
   ("probe" . "probes/sunset/probe-namespaces-2.lsp")))

(register-dialect-warning
 :tag "diesel-answer"
 :title "an error in a DIESEL string, which the products answer in another way"
 :kind :vendor-divergence
 :strict :warn
 :message +catalogue-divergence-message+
 :arguments "the function; what it was given; what AutoCAD does; what BricsCAD does"
 :example ": [diesel-answer] in C:DEMO: $(STRLEN) given an argument that is an error: the text of the error is the argument on AutoCAD, the call is an error, and ends the whole text on BricsCAD"
 :dialects
 "Of a call within a call that is an error AutoCAD 2022 gives the text, $(+,??), to the outer one,
which goes on; on BricsCAD V25 the outer calls are errors, too, and nothing after them is evaluated.
$(strlen), $(upper), $(getvar) with more arguments than they take pass over them on AutoCAD, and are
errors on BricsCAD. A call that is not closed, or that has more than nine arguments, makes the whole nil on
AutoCAD, $? on BricsCAD. A unit that $(rtos) or $(angtos) does not know gives feet and inches or nothing
on AutoCAD, decimal numbers or degrees on BricsCAD. The dialects of BricsCAD do as it does, the
others follow AutoCAD."
 :rationale
 "A test of the length of such a text, or of its being nil, has another outcome on the other product."
 :references
 '(("probe" . "probes/sunset/probe-diesel-errors.lsp")))

(register-dialect-warning
 :tag "member-value"
 :title "a value given to a property or a method that the products take in another way"
 :kind :vendor-divergence
 :strict :warn
 :message +catalogue-divergence-message+
 :arguments "the function; what it was given; what AutoCAD does; what BricsCAD does"
 :example ": [member-value] in C:DEMO: VLAX-PUT given :vlax-false: true, as every symbol; 0 is false on AutoCAD, false on BricsCAD"
 :dialects
 "Points: AutoCAD 2022 takes only an array of three doubles by VLAX-PUT-PROPERTY,
VLAX-INVOKE-METHOD and the functions VLA-..., and only a list of three reals (no integers) by
VLAX-PUT and VLAX-INVOKE; everything else is an error. BricsCAD V25 takes lists and arrays by all
of them, with integers too, and makes three coordinates of two or four. VLAX-PUT of :vlax-false to
a boolean property makes it true on AutoCAD: give 0. nil for a boolean is an error on AutoCAD,
false on BricsCAD. VLAX-INVOKE with a variant is an error on AutoCAD, and with GetBoundingBox it
leaves the variables as they are. T as a string is \"-1\" on AutoCAD, \"True\" on BricsCAD.
Document.SetVariable of a number given as a string, Delete of an erased object, and VLAX-FOR or
VLAX-MAP-COLLECTION of what is no collection are errors on AutoCAD only. The dialects of AutoCAD
and of BricsCAD do as the product does; those of no product take the values, as BricsCAD does."
 :rationale
 "A program written on BricsCAD stops with an error on AutoCAD, or hides nothing where it should."
 :references
 '(("probe" . "probes/sunset/probe-members-by-name.lsp")
   ("probe" . "probes/sunset/probe-members-by-name-2.lsp")))

(register-dialect-warning
 :tag "automation-value"
 :title "a value that a safe array or a variant converts in another way"
 :kind :vendor-divergence
 :strict :warn
 :message +catalogue-divergence-message+
 :arguments "the function; what it was given; what AutoCAD does; what BricsCAD does"
 :example ": [automation-value] in C:DEMO: VLAX-VARIANT-CHANGE-TYPE given a value that is not to be made one of the type: nil on AutoCAD, the variant as it was on BricsCAD"
 :dialects
 "Integers in arrays and variants: AutoCAD 2022 rounds a real, a half to the even integer, and
refuses what is out of the range; BricsCAD V25 drops the fraction and wraps. In an array of
doubles a string is an error on AutoCAD, 0.0 on BricsCAD; in an array of strings a number is its
text on AutoCAD, an error on BricsCAD; in an array of booleans 0 and nil are :vlax-false on
AutoCAD, :vlax-true on BricsCAD. VLAX-MAKE-VARIANT takes nil, -1 and 12 for no type on AutoCAD
only; nil with a type is 0 or an empty string there, an empty variant on BricsCAD.
VLAX-VARIANT-CHANGE-TYPE to a type that the value does not fit is nil on AutoCAD, the variant as
it was on BricsCAD. VLAX-VLA-OBJECT->ENAME of what is no object is an error on AutoCAD, nil on
BricsCAD. The dialects of BricsCAD do as it does; the others follow AutoCAD."
 :rationale
 "A program that works on one product gives a method other values, or an error, on the other."
 :references
 '(("probe" . "probes/sunset/probe-arrays-and-variants.lsp")))

(register-dialect-warning
 :tag "nil-argument"
 :title "nil given to a function that takes a name"
 :kind :vendor-divergence
 :message +catalogue-divergence-message+
 :arguments "the function; what it was given; what AutoCAD does; what BricsCAD does"
 :example ": [nil-argument] in C:DEMO: GETVAR given nil: an error on AutoCAD, nil on BricsCAD"
 :dialects
 "(getvar nil), (vl-symbol-value nil), (vl-bb-ref nil), (vl-doc-ref nil), (startapp nil)
and (setview nil) are nil on BricsCAD V25 / V27 and an error on AutoCAD 2022. The
BricsCAD dialects answer nil, the others signal. The other way round, SSNAMEX with nil for
its index tells of every entity on AutoCAD and is an error on BricsCAD."
 :rationale
 "An unset variable goes unnoticed on BricsCAD."
 :references
 '(("clautolisp: the ticket" . "issues/closed/deferred-error-catalogue-system.issue")))

(register-dialect-warning
 :tag "integer-overflow"
 :title "Integers beyond 32 bits"
 :kind :vendor-divergence
 :message +catalogue-divergence-message+
 :arguments "the function; what it was given; what AutoCAD does; what BricsCAD does"
 :example ": [integer-overflow] in C:DEMO: * given integers whose result needs more than 32 bits: the low 32 bits on AutoCAD, a 64-bit integer, or a real on BricsCAD"
 :dialects
 "AutoCAD 2022 keeps the low 32 bits: (* 65536 65536) is 0. BricsCAD V25 / V26 / V27
compute with 64 bits, + going on with a real and * with the low bits beyond them, and
(expt 2 31) is a real. Each product's dialects do as it does; clautolisp signals
:integer-overflow, and lax too."
 :rationale
 "Neither product signals: AutoCAD's answer is wrong, and BricsCAD's integer has no
equal on AutoCAD. Compute with reals."
 :references
 '(("clautolisp: the ticket" . "issues/closed/numeric-edges-vendor-divergences.issue")))

(register-dialect-warning
 :tag "expt-domain"
 :title "EXPT outside its domain"
 :kind :vendor-divergence
 :message +catalogue-divergence-message+
 :arguments "the function; what it was given; what AutoCAD does; what BricsCAD does"
 :example ": [expt-domain] in C:DEMO: EXPT given 0 and a power that is not positive: an error on AutoCAD, inf.0 on BricsCAD"
 :dialects
 "AutoCAD 2022 signals for 0 to a power that is not positive, and for a negative base
with a power that is no integer; BricsCAD V25 / V27 answer 1, inf.0 and a NaN.
(expt 2 -1) is 0 on AutoCAD, 1 on BricsCAD. Each product's dialects do as it does;
clautolisp and lax answer 1, inf.0 and 0.5, and signal for the NaN."
 :rationale
 "An infinity or a NaN goes on through a program that AutoCAD would have stopped."
 :references
 '(("clautolisp: the ticket" . "issues/closed/deferred-error-catalogue-strings-numbers.issue")))

(register-dialect-warning
 :tag "unknown-mode"
 :title "A string that names no mode, given to SSGET or OSNAP"
 :kind :vendor-divergence
 :message +catalogue-divergence-message+
 :arguments "the function; what it was given; what AutoCAD does; what BricsCAD does"
 :example ": [unknown-mode] in C:DEMO: SSGET given a string that is no mode: an error on AutoCAD, nil on BricsCAD"
 :dialects
 "(ssget \"BOGUS\") is an error on AutoCAD 2022, nil on BricsCAD V25 / V26 / V27; a word
that starts with X, \"XX\", is the mode X on AutoCAD. (osnap p \"_bogus\") is nil on AutoCAD
and the point on BricsCAD. Each product's dialects do as it does, the others as AutoCAD,
but for \"XX\", an error."
 :rationale
 "A misspelled mode is silent on one of the products."
 :references
 '(("clautolisp: the ticket" . "issues/closed/deferred-error-catalogue-geometry-entities.issue")))

(register-dialect-warning
 :tag "command-alias"
 :title "COMMAND given a keyboard alias"
 :kind :vendor-divergence
 :message +catalogue-divergence-message+
 :arguments "the function; what it was given; what AutoCAD does; what BricsCAD does"
 :example ": [command-alias] in C:DEMO: COMMAND given REC, an alias of RECTANG: no command on AutoCAD, the command on BricsCAD"
 :dialects
 "On BricsCAD V27 COMMAND, COMMAND-S and VL-CMDF take a keyboard alias, \"L\", \"_L\" or
\"REC\", for the name of its command. AutoCAD 2022 does not, in its window and with
acad.pgp loaded: COMMAND draws nothing and COMMAND-S is an error. The AutoCAD dialects
know no alias there, the others do as BricsCAD."
 :rationale
 "Aliases are for the keyboard, and each user changes them. Write the name,
\"_.LINE\"."
 :references
 '(("clautolisp: the ticket" . "issues/open/deferred-aliases-more-locales.issue")))

(register-dialect-warning
 :tag "command-refused"
 :title "COMMAND-S of a name that is no command"
 :kind :vendor-divergence
 :message +catalogue-divergence-message+
 :arguments "the function; what it was given; what AutoCAD does; what BricsCAD does"
 :example ": [command-refused] in C:DEMO: COMMAND-S given a name that is no command: an error on AutoCAD, nil on BricsCAD"
 :dialects
 "(command-s \"_NOSUCHCMD\") is an error on AutoCAD 2022 and nil, with ERRNO -2, on
BricsCAD V25 / V26 / V27. The AutoCAD dialects signal, the others answer nil. COMMAND
and VL-CMDF signal on neither. A command that AutoCAD has and cador has not is
reported in another way, by the notice of cador."
 :rationale
 "On BricsCAD the program goes on without the command."
 :references
 '(("clautolisp: the ticket" . "issues/closed/deferred-error-catalogue-command.issue")))

(register-dialect-warning
 :tag "open-command"
 :title "What a program does while a command is open"
 :kind :vendor-divergence
 :message +catalogue-divergence-message+
 :arguments "the function; what it was given; what AutoCAD does; what BricsCAD does"
 :example ": [open-command] in C:DEMO: COMMAND given a current property that is set while PLINE is open: the polyline keeps the former one on AutoCAD, the polyline gets the new one on BricsCAD"
 :dialects
 "The BricsCAD dialects do as BricsCAD, the others as AutoCAD."
 :rationale
 "AutoCAD makes the polyline at the first point of PLINE and changes it with each other point. BricsCAD V25 and V27 make another
one when the command ends, with the current layer, color and so on of that moment; the name that ENTLAST gave before is that of
an erased entity then. Setting them before the command gives the same on both."
 :references
 '(("probe" . "probes/sunset/probe-command-over-calls.lsp") ("probe" . "probes/sunset/probe-command-over-calls-2.lsp")
   ("probe" . "probes/sunset/probe-command-over-calls-3.lsp")))

(register-dialect-warning
 :tag "field"
 :title "Fields in texts"
 :kind :vendor-divergence
 :message +catalogue-divergence-message+
 :arguments "the function; what it was given; what AutoCAD does; what BricsCAD does"
 :example ": [field] in C:DEMO: vla-addtext given a date without a format: the short date on AutoCAD, the long date and the time on BricsCAD"
 :dialects
 "Both products evaluate at once a text with %<...>% given through ActiveX or to a command.
AutoCAD 2022 shows #### for one given to ENTMAKE or ENTMOD, until a regeneration, and in an
MTEXT the code itself; BricsCAD V25 / V27 evaluate it. In an expression AutoCAD computes 2^3^2 from the left,
gives six decimals, and takes a field without a value as 0; BricsCAD computes powers from the
right, shows a real that comes from numbers written with a point in the units of the drawing, and gives
no value. AutoCAD shows the number of a lineweight and small letters for a colour, and has the
handle, the object number and the text style, which BricsCAD has not. A variable that is not
there gives #### on AutoCAD, ---- on BricsCAD. A regeneration leaves a date as it is on AutoCAD, the field
of a dimension on BricsCAD."
 :rationale "Everyone reads the text on the drawing: the value should be the same whichever product evaluates it."
 :references '(("probe-fields.lsp" . "probes/sunset/probe-fields.lsp")))

(register-dialect-warning
 :tag "table"
 :title "A table (ACAD_TABLE) through ActiveX"
 :kind :vendor-divergence
 :message +catalogue-divergence-message+
 :arguments "the function; what it was given; what AutoCAD does; what BricsCAD does"
 :example ": [table] in C:DEMO: vlax-invoke-method given MergeCells of cells with texts: the texts of all but the first go on AutoCAD, they stay, not shown on BricsCAD"
 :dialects
 "AutoCAD 2022 drops the texts of the cells that are merged into another, refuses an
alignment that is none, gives 0 as the type of a cell that is not there, removes the
columns there are when asked for more, tells the truth of a hidden line, keeps
what SetGridColor and the like say without drawing the lines so, and gives the insertion
point as the place of a text while nothing was put in the table. BricsCAD V25 / V27
keep the texts, accept the alignment, signal an error for the cell and for the columns,
call a hidden line visible, draw the lines so, and give the place of the text. A new style
brings its margins on AutoCAD only. The height of the command -TABLE is in lines of text on AutoCAD, a multiple of
the height of a row on BricsCAD; two near corners give a row of data at least on AutoCAD, one row in all on BricsCAD. In a
cell, BricsCAD refuses a number where a text or a block is, shows integers in a format and
reads a format of angles, and does not know GetCellDataType nor SetBlockTableRecordId2;
AutoCAD puts the number, shows the integer as it is and has both functions. Of the methods for one cell and one cell style,
BricsCAD has not implemented FormatValue, ResetCellValue, SetDataType, GetFormat, SetFormat, GetCustomData, SetCustomData,
IsMergeAllEnabled, EnableMergeAll and TemplateId, and refuses the variables of GetDataType and GetDataType2; AutoCAD's
GetGridVisibility2 tells the contrary, its GetGridDoubleLineSpacing the lineweight, its GetGridColor2 the color 0, and its
GetCellStyles is an error. A cell beyond the table has a text of 0.18 in the upper left on AutoCAD, and is an error on BricsCAD, as is a
row or column less than -1; the row -1 gives a whole column its height of text on BricsCAD only. DeleteRows or DeleteColumns
of 0 is an error on AutoCAD, of more than there are one on BricsCAD; SetAlignment of several types of rows is one on AutoCAD.
The BricsCAD dialects do as BricsCAD, the others as AutoCAD."
 :rationale
 "The table has not the same texts, lines or sizes on the two products."
 :references
 '(("clautolisp: the ticket" . "issues/open/deferred-table-leftovers.issue")
   ("probe" . "probes/sunset/probe-table-members.lsp")
   ("probe" . "probes/sunset/probe-table-members-2.lsp")
   ("probe" . "probes/sunset/probe-odd-method-arguments-6.lsp")))

(register-dialect-warning
 :tag "group-command"
 :title "A command that makes or copies groups"
 :kind :vendor-divergence
 :message +catalogue-divergence-message+
 :arguments "the function; what it was given; what AutoCAD does; what BricsCAD does"
 :example ": [group-command] in C:DEMO: COMMAND given a name of group with a space: it is refused on AutoCAD, it is accepted on BricsCAD"
 :dialects
 "AutoCAD 2022 refuses a name of group with a space, writes the new name of a renamed
group in capitals, gives a copy of a group no description, and explodes with UNGROUP
the group of an entity given by its name. BricsCAD V25 / V26 / V27
accept the space, keep the letters as given, copy the description, and find no group
for UNGROUP there. The BricsCAD
dialects do as BricsCAD, the others as AutoCAD."
 :rationale
 "The group has not the same name or description on the two products."
 :references
 '(("clautolisp: the ticket" . "issues/open/deferred-commands-awaiting-models.issue")))

(register-dialect-warning
 :tag "layout"
 :title "A layout that is made, copied, moved or deleted"
 :kind :vendor-divergence
 :message +catalogue-divergence-message+
 :arguments "the function; what it was given; what AutoCAD does; what BricsCAD does"
 :example ": [layout] in C:DEMO: COMMAND given the option New of -LAYOUT: the tab of the new layout is the last one on AutoCAD, it is the first one on BricsCAD"
 :dialects
 "AutoCAD 2022 puts the tab of a new layout last and that of a copy next to the original,
goes to the next tab when the current layout is deleted, and makes a new Layout1 when the
only one is deleted. Its property TabOrder moves the other tabs, and Layouts.Add of a name
that is taken is an error. BricsCAD V27 puts a new tab first and a copy last, goes to the
last tab, keeps the only layout, stores TabOrder as given and gives the layout there is.
A viewport with a boundary (MVIEW Object and Polygonal, VPCLIP) takes only closed curves on
AutoCAD, open ones too on BricsCAD, whose commands work on the boundary with the viewport.
Plot settings through ActiveX: AutoCAD refuses the scales 1:5 and 1000:1, a scale of 0, an unknown
view, CenterPlot for a plot of the layout, and CopyFrom between the model and a layout.
PlotConfigurations.Add of a name that is taken gives the page setup there is on AutoCAD, and
a new one in its place on BricsCAD.
The BricsCAD dialects do as V27, the others as AutoCAD."
 :rationale
 "What is drawn next is in another layout, or a loop over the layouts sees another order."
 :references
 '(("clautolisp: the ticket" . "issues/open/deferred-layout-leftovers.issue")))

(register-dialect-warning
 :tag "last-point"
 :title "LASTPOINT where the products have another one"
 :kind :vendor-divergence
 :message +catalogue-divergence-message+
 :arguments "the function; what it was given; what AutoCAD does; what BricsCAD does"
 :example ": [last-point] in C:DEMO: COMMAND given LASTPOINT after LINE Close: the last point given on AutoCAD, the first point on BricsCAD"
 :dialects
 "The point is that of the product of the dialect. The warning comes when the program uses it: with
@ for the first point of a command, or with GETVAR."
 :rationale
 "BricsCAD takes the points of a selection for last points, and the first point of a LINE that is
closed; AutoCAD does not, but it takes the centre of ZOOM Center. After -PAN, -VIEW Window, an
aligned TEXT and a POLYGON whose radius is a point they differ too. Setting LASTPOINT, or giving
the first point in full, works on both."
 :references
 '(("clautolisp: the ticket" . "issues/open/deferred-ucs-command-leftovers.issue")))

(register-dialect-warning
 :tag "inquiry-command"
 :title "AREA and DIST where the products differ"
 :kind :vendor-divergence
 :message +catalogue-divergence-message+
 :arguments "the function; what it was given; what AutoCAD does; what BricsCAD does"
 :example ": [inquiry-command] in C:DEMO: COMMAND given AREA of the ARC: it has none on AutoCAD, its area and its length on BricsCAD"
 :dialects
 "The BricsCAD dialects do as BricsCAD, the others as AutoCAD."
 :rationale
 "On BricsCAD a LINE and an ARC have an area, a 3D polyline is measured in space, and AREA has no
Undo; points at different heights are refused, and an area of 0 between points leaves the variable
AREA as it was. On AutoCAD a LINE and an ARC are refused and a 3D polyline measures 0."
 :references
 '(("probe" . "probes/sunset/probe-inquiry-commands.lsp")))

(register-dialect-warning
 :tag "drawing-option"
 :title "The options of the drawing commands that the products take otherwise"
 :kind :vendor-divergence
 :message +catalogue-divergence-message+
 :arguments "the function; what it was given; what AutoCAD does; what BricsCAD does"
 :example ": [drawing-option] in C:DEMO: COMMAND given ARC, End and _Center: it is refused: the centre is given alone on AutoCAD, the centre on BricsCAD"
 :dialects
 "The BricsCAD dialects do as BricsCAD, the others as AutoCAD."
 :rationale
 "The rectangle of RECTANG with Fillet or Chamfer looks the same, but its first vertex is another
one; with a cut that is too large AutoCAD has each corner twice. After Undo in PLINE AutoCAD goes
back to lines or arcs as before, BricsCAD stays with what it was asked last.
The sizes and the area given to RECTANG count on AutoCAD only when a program gives them: here they
do in every dialect."
 :references
 '(("probe" . "probes/sunset/probe-drawing-options.lsp")))

(register-dialect-warning
 :tag "external-reference"
 :title "What the products do otherwise with external references"
 :kind :vendor-divergence
 :message +catalogue-divergence-message+
 :arguments "the function; what it was given; what AutoCAD does; what BricsCAD does"
 :example ": [external-reference] in C:DEMO: COMMAND given a reference to a file that is not there: it is refused on AutoCAD, the reference is there, and not loaded on BricsCAD"
 :dialects
 "The BricsCAD dialects do as BricsCAD, the others as AutoCAD."
 :rationale
 "AttachExternalReference loads the reference on AutoCAD; on BricsCAD it is not loaded until Reload. The option Attach of
-XREF with the name of a reference that is there inserts it once more on AutoCAD and is refused on BricsCAD. The records that
a reference brought have the flags 0 once it is bound on AutoCAD, 32 on BricsCAD, and its layers 16 instead of 48 when
it is unloaded on AutoCAD. Unload, Reload, Bind and Detach of a block that is no reference are errors on AutoCAD only."
 :references
 '(("probe" . "probes/sunset/probe-xref-command.lsp")
   ("probe" . "probes/sunset/probe-xref-command-3.lsp")))

(register-dialect-warning
 :tag "document-method"
 :title "What the products do otherwise with methods of the application and of a document"
 :kind :vendor-divergence
 :message +catalogue-divergence-message+
 :arguments "the function; what it was given; what AutoCAD does; what BricsCAD does"
 :example ": [document-method] in C:DEMO: vlax-invoke-method given Wblock and an empty selection set: nil, without a file on AutoCAD, an error on BricsCAD"
 :dialects
 "The BricsCAD dialects do as BricsCAD, the others as AutoCAD."
 :rationale
 "Wblock with an empty selection set, or into a directory that is not there, writes nothing on both, and only BricsCAD says
so, with an error. Import adds a DXF file on BricsCAD; AutoCAD refuses a complete one when the drawing has something.
LoadShapeFile wants the whole path on AutoCAD, and is an error there for a file that is not there or that is a font; BricsCAD
refuses the file that is loaded. LoadArx, UnloadArx and DeleteProfile of what is not there, and GetProjectFilePath of an
unknown project, are errors on AutoCAD only. Used of a layer is false on AutoCAD, and true on BricsCAD, until
GenerateUsageData is called: call it first. A mesh (AcDbSubDMesh) has Smoothness, VertexCount, FaceCount, Coordinates and
Coordinate on AutoCAD only. Of a PDF underlay UnderlayName is the name in the dictionary on AutoCAD and the path on
BricsCAD, and Width and Height are those of the box around it when it is turned on AutoCAD, those of the sheet on BricsCAD,
which also takes a File or an ItemName that is not there. Of a drawing opened through ObjectDBX, Save is an error on
AutoCAD: use SaveAs. CopyObjects of the records of a table into another drawing gives nil there, the copies on BricsCAD:
read them from the collection of the other drawing. GetWeight of a spline without weights is an error on AutoCAD, -1 on
BricsCAD. AddObject of an AcDbXrecord is an error on AutoCAD: use AddXRecord. SetXData converts a value to the type of its group
on AutoCAD, or is an error; BricsCAD stores 0 for a text, cuts off fractions, and a layer that is not there takes away the
data of the application. InsertLoopAt of a hatch does nothing on AutoCAD at a place beyond the loops."
 :references
 '(("probe" . "probes/sunset/probe-odd-method-arguments-4.lsp")
   ("probe" . "probes/sunset/probe-odd-method-arguments-7.lsp") ("probe" . "probes/sunset/probe-odd-method-arguments-9.lsp")
   ("probe" . "probes/sunset/probe-odd-method-arguments-5.lsp")
   ("probe" . "probes/sunset/probe-side-drawings-2.lsp") ("probe" . "probes/sunset/probe-side-drawings-3.lsp")
   ("probe" . "probes/sunset/probe-application-members.lsp")
   ("probe" . "probes/sunset/probe-application-members-2.lsp") ("probe" . "probes/sunset/probe-mesh-members.lsp")
   ("probe" . "probes/sunset/probe-underlays-2.lsp")))

(register-dialect-warning
 :tag "typed-input"
 :title "What the products take otherwise at a prompt of GETPOINT, GETREAL, GETKWORD and the like"
 :kind :vendor-divergence
 :message +catalogue-divergence-message+
 :arguments "INITGET, for the prompts; what was typed; what AutoCAD does; what BricsCAD does"
 :example ": [typed-input] in C:DEMO: INITGET given feet and inches, LUNITS being neither 3 nor 4: refuses them on AutoCAD, takes them on BricsCAD"
 :dialects
 "The BricsCAD dialects do as BricsCAD, the others as AutoCAD."
 :rationale
 "AutoCAD takes feet and inches only when LUNITS has them, reads the number of N45E in the current units of angle, and
takes @*x,y. BricsCAD takes feet and inches always, has that number in degrees, and refuses @*x,y."
 :references
 '(("probe" . "probes/sunset/probe-typed-input.lsp")
   ("probe" . "probes/sunset/probe-typed-input-2.lsp")))

(register-dialect-warning
 :tag "express-function"
 :title "What the functions of the Express Tools (ACET-...) give otherwise on the two products"
 :kind :vendor-divergence
 :message +catalogue-divergence-message+
 :arguments "the function; its arguments; what AutoCAD gives; what BricsCAD gives"
 :example ": [express-function] in C:DEMO: ACET-GEOM-MIDPOINT given (0.0 0.0) (2.0 4.0): gives (1.0 2.0) on AutoCAD, gives (1.0 2.0 0.0) on BricsCAD"
 :dialects
 "The BricsCAD dialects do as BricsCAD, the others as AutoCAD."
 :rationale
 "Both products have the Express Tools, written anew by Bricsys. On AutoCAD points of two coordinates give two, angles are
counted from above, counterclockwise, with a sign for arcs that turn clockwise, the ties of a sort are turned round, and
what is not found in a list or a file name is an empty string, or stands first. The line is printed only when the two answers
to the arguments differ."
 :references
 '(("probe" . "probes/sunset/probe-express-pure.lsp") ("probe" . "probes/sunset/probe-express-pure-2.lsp")
   ("probe" . "probes/sunset/probe-express-measured.lsp")))

(register-dialect-warning
 :tag "setvar-value"
 :title "SETVAR of a value that only BricsCAD takes"
 :kind :vendor-divergence
 :message +catalogue-divergence-message+
 :arguments "the function; the variable and the value; what AutoCAD does; what BricsCAD does"
 :example ": [setvar-value] in C:DEMO: SETVAR given CENTERCROSSSIZE \"abc\": it is an error on AutoCAD, it is taken on BricsCAD"
 :dialects
 "The variables of the center marks. AutoCAD 2022 takes for CENTERCROSSSIZE
and CENTERCROSSGAP a positive decimal number, followed or not by x, and when
both are followed by x, only sizes with which the cross and its gap fit in
the circle; for CENTERLTYPE a linetype that there is. BricsCAD V25 and V27
take every string. (probe-center-marks-2.lsp, 2026-12-26.)"
 :rationale
 "The error comes at SETVAR in one product; in the other the mark has a
cross of the size 0, or no linetype, later."
 :references
 '(("clautolisp: the measurement" . "probes/sunset/probe-center-marks-2.lsp")
   ("clautolisp: emitted by" . "clautolisp/cador/source/center-marks.lisp")))

(register-dialect-warning
 :tag "solid"
 :title "Solids that the products make otherwise"
 :kind :vendor-divergence
 :message +catalogue-divergence-message+
 :arguments "the function; what it was given; what AutoCAD does; what BricsCAD does"
 :example ": [solid] in C:DEMO: COMMAND given the radius of the PYRAMID to a corner: to the middle of a side on AutoCAD, to a corner on BricsCAD"
 :dialects
 "PYRAMID, SWEEP and POLYSOLID do as the product of the dialect. AddBox and the others refuse a size of 0 or less in every dialect."
 :rationale
 "PYRAMID takes a number as the radius of its base along X on AutoCAD, on the way to the origin on BricsCAD; it
measures it to the middle of a side on AutoCAD, at first, and to a corner on BricsCAD unless it is told Inscribed
or Circumscribed. AddBox, AddCylinder and the other methods refuse a size that is not positive on AutoCAD; BricsCAD makes a
solid with nothing in it. SWEEP puts the outline on the path by its centroid on BricsCAD and by the mean of twenty points along it on
AutoCAD, and the two turn it otherwise: the option Base point and an outline that is alike on all sides avoid that. An outline in
whose box the path begins stays there on both. AutoCAD begins at the end of the path that is nearer to the point of the pick (0,0 for
an entity name alone), BricsCAD at its beginning. The option Scale of SWEEP is AutoCAD's; BricsCAD takes S for Subtract. AddExtrudedSolidAlongPath
refuses a path that is in no plane on AutoCAD, and BricsCAD goes along it. POLYSOLID makes
one solid on AutoCAD and one of each side on BricsCAD, which also asks for the height at the end. EXTRUDE, REVOLVE and SWEEP make
surfaces of open curves: AutoCAD keeps the curves while SURFACEASSOCIATIVITY is 1, BricsCAD erases them unless DELOBJ is 0, and makes nothing after MOde SOlid; the
MOde is kept for the next commands on AutoCAD only. A curve drawn upside down in a plane parallel to the current one is extruded by a
height up from it on AutoCAD, and along its own normal on BricsCAD; with a taper an open curve goes to the side that it bends to on
AutoCAD, and always to its left on BricsCAD. RETURN for a size takes that of the last solid of any command on AutoCAD, and that
of the last like command on BricsCAD, which refuses it for a sphere, a torus and a pyramid. SOLPROF puts its blocks on two layers
that AutoCAD freezes in new viewports, and always makes the block of the hidden lines; BricsCAD makes none that is empty and gives
that layer the linetype HIDDEN. Asked for no separate layer, AutoCAD leaves the hidden lines out and BricsCAD draws them with the others. With
LOFTNORMALS above 1 the sides of a LOFT leave a section on AutoCAD by twice the way to the next one, on BricsCAD by the whole way;
AutoCAD refuses open curves then, and BricsCAD makes the surface of LOFTNORMALS 1. LOFT has the option POint on AutoCAD only, and makes
nothing there after the option Guides without a guide, where BricsCAD goes on. Along a
path through more than two sections, along a line beside the middles of two, and with several guides the sides bend otherwise on the two."
 :references '(("probe-solids.lsp" . "probes/sunset/probe-solids.lsp")
               ("probe-swept-surfaces.lsp" . "probes/sunset/probe-swept-surfaces.lsp")
               ("probe-extrude-which-way.lsp" . "probes/sunset/probe-extrude-which-way.lsp")
               ("probe-delobj-2.lsp" . "probes/sunset/probe-delobj-2.lsp")
               ("probe-taper-of-open-curves.lsp" . "probes/sunset/probe-taper-of-open-curves.lsp")
               ("probe-pyramid-turned.lsp" . "probes/sunset/probe-pyramid-turned.lsp")
               ("probe-pyramid-turned-2.lsp" . "probes/sunset/probe-pyramid-turned-2.lsp")
               ("probe-lofted-surfaces.lsp" . "probes/sunset/probe-lofted-surfaces.lsp")
               ("probe-loft-along-and-to-points.lsp" . "probes/sunset/probe-loft-along-and-to-points.lsp")
               ("probe-loft-along-and-to-points-4.lsp" . "probes/sunset/probe-loft-along-and-to-points-4.lsp")
               ("probe-loft-without-guides.lsp" . "probes/sunset/probe-loft-without-guides.lsp")
               ("probe-smooth-lofts.lsp" . "probes/sunset/probe-smooth-lofts.lsp")
               ("probe-smooth-lofts-2.lsp" . "probes/sunset/probe-smooth-lofts-2.lsp")
               ("probe-spline-profiles.lsp" . "probes/sunset/probe-spline-profiles.lsp")
               ("thicken-of-lofts-autocad-2022-console.txt" . "probes/sunset/results/thicken-of-lofts-autocad-2022-console.txt")
               ("probe-solid-profiles.lsp" . "probes/sunset/probe-solid-profiles.lsp")
               ("probe-solids-along-paths-3.lsp" . "probes/sunset/probe-solids-along-paths-3.lsp")
               ("probe-sweep-along-curves.lsp" . "probes/sunset/probe-sweep-along-curves.lsp")
               ("probe-sweep-places.lsp" . "probes/sunset/probe-sweep-places.lsp")
               ("probe-solids-along-splines.lsp" . "probes/sunset/probe-solids-along-splines.lsp")))

(register-dialect-warning
 :tag "command-version"
 :title "A version of the next command that is no integer"
 :kind :vendor-divergence
 :message +catalogue-divergence-message+
 :arguments "the function; what it was given; what AutoCAD does; what BricsCAD does"
 :example ": [command-version] in C:DEMO: INITCOMMANDVERSION given a version that is no integer: T on AutoCAD, an error on BricsCAD"
 :dialects
 "The BricsCAD dialects do as BricsCAD, the others as AutoCAD."
 :rationale
 "INITCOMMANDVERSION takes any argument on AutoCAD; BricsCAD refuses what is no integer. The commands of BricsCAD have one version,
whatever it was told."
 :references '(("probe" . "probes/sunset/probe-array-commands-4.lsp")))

(register-dialect-warning
 :tag "edit-option"
 :title "The options of the editing and the dimension commands that the products take otherwise"
 :kind :vendor-divergence
 :message +catalogue-divergence-message+
 :arguments "the function; what it was given; what AutoCAD does; what BricsCAD does"
 :example ": [edit-option] in C:DEMO: COMMAND given JOIN of a line or an arc and what only meets it: nothing is joined on AutoCAD, a polyline on BricsCAD"
 :dialects
 "The BricsCAD dialects do as BricsCAD, the others as AutoCAD."
 :rationale
 "JOIN makes a polyline of lines and arcs that meet on BricsCAD; on AutoCAD the first one has to be a polyline. TRIM and
EXTEND keep an edge that they have cut themselves as it was on AutoCAD; on BricsCAD V27 it is no edge any more. QDIM puts the dimensions of Baseline and Staggered
away from the entities on AutoCAD, towards them on BricsCAD. In a selection, a point on nothing starts a window on BricsCAD
only. REDO takes a whole UNDO back on AutoCAD, one step after the other on BricsCAD. SCALETEXT, JUSTIFYTEXT, -LAYMRG,
-LAYDEL, -IMAGE and -IMAGEADJUST are commands of AutoCAD only, -IMAGEATTACH is one of BricsCAD. An image without a
resolution is one unit wide on AutoCAD and has 72 pixels per inch on BricsCAD; a boundary can be inverted on AutoCAD only. While MESHTYPE is 1, AutoCAD makes RULESURF, TABSURF, REVSURF and
EDGESURF give MESH objects, BricsCAD polygon meshes. MESH, MESHSMOOTH, MESHSMOOTHMORE, MESHSMOOTHLESS, MESHREFINE
and the commands that edit parts of a mesh, MESHCREASE to MESHUNCREASE, are commands of AutoCAD only; EXPLODE cuts the sides of a MESH in other triangles on each, and CONVTOSOLID makes smooth sides on AutoCAD
while SMOOTHMESHCONVERT is 0 or 1. TXT2MTXT makes one paragraph as wide as the texts on AutoCAD, a line of each on
BricsCAD. -ATTEXT wants the tag of an attribute in its template on AutoCAD. -ATTEDIT, -MLEDIT, BLEND, 3DALIGN and BSAVE are
commands of AutoCAD only. REGION of curves that cross each other makes a region of each area that they bound on BricsCAD, none on
AutoCAD. An associative hatch whose objects do not meet any more, or that is in an area which several of them bound, stops
following on AutoCAD and goes on on BricsCAD; when the object of one of its loops is erased, it stops following on AutoCAD,
and loses that loop on BricsCAD. Small gaps between the curves around an area are closed up to a pixel on AutoCAD, where the
curves would meet, and up to an eighth of a pixel on BricsCAD, by an edge. -BOUNDARY makes a polyline around an MTEXT in the
area on AutoCAD only. The offset of a closed spline that goes clockwise is inside for a positive distance on AutoCAD, outside on
BricsCAD; Undo in OFFSET takes back all the objects of one offset on AutoCAD, the last one on BricsCAD.
What FILLET and CHAMFER make of two entities has the scale and the weight of the second one on AutoCAD, and the current colour and
linetype when they are on two layers; on BricsCAD it has what both share, and the current properties for the rest.
On BricsCAD V25 and V27 MLEADERALIGN moves nothing when a program runs it, and MLEADER with Content first, or a leader added to a
multileader with a block, stops the program: here they do in every dialect what they do on AutoCAD.
TRIM and BREAK leave one spline of a closed one on AutoCAD, over its start, and do nothing to the part that holds the start; on
BricsCAD it is cut at its start too. EXTEND of an old polyline with a spline curve lengthens its frame on AutoCAD, and does nothing
on BricsCAD. An MLINE that is cut has its vertex where the longest line ends on AutoCAD, on the edge on BricsCAD.
In -MTEXT a number for the line spacing is the distance of the lines on AutoCAD, where 2x is a factor; on BricsCAD it is the factor.
A point for the Rotation is refused on BricsCAD, and after Columns None the text comes without the other corner. The sides of the
area of a turned text are turned on AutoCAD only.
-HYPERLINK has the choice of an area or of objects on AutoCAD only, where Insert replaces the link that an object has; BricsCAD asks
first whether to overwrite it. -ARRAY makes its copies row after row on
BricsCAD, column after column on AutoCAD; an array that is not associative keeps the original as its first item on AutoCAD, and has only
new objects on BricsCAD. AutoCAD asks for the options of ARRAYRECT, ARRAYPOLAR, ARRAYPATH and ARRAY in two ways, by
INITCOMMANDVERSION; BricsCAD has the second one.
A section of SECTIONPLANE is live on AutoCAD at once, and the next ones have its Type; on BricsCAD neither. Its Orthographic goes
10 % beyond the solids on AutoCAD, exactly as far on BricsCAD, and the side of a line with corners is that of the nearest part on
AutoCAD, of the first one on BricsCAD. Away from the solids the height is 15 % of theirs on AutoCAD, 5 on BricsCAD. SECTIONPLANEJOG is a
command of AutoCAD only. So are BREAKATPOINT, HATCHSETORIGIN and HATCHSETBOUNDARY, and DIMROTATED asks for its angle first there; on
BricsCAD it is DIMLINEAR. -GRADIENT is a command of BricsCAD.
So are -BLOCKREPLACE, 3D, AI_BOX, AI_WEDGE, AI_PYRAMID, AI_CONE, AI_CYLINDER, AI_SPHERE, AI_DISH, AI_DOME, AI_TORUS, DISH, DOME,
AI_RULESURF, AI_TABSURF, AI_REVSURF and AI_EDGESURF. So are DELEDATA, COPYEDATA and MOVEEDATA.
-PSETUPIN: AutoCAD adds .dwg to a file without extension, BricsCAD does not find it; after No for a page setup that is there the
command ends in AutoCAD, and BricsCAD asks for names again. XEDGES takes meshes on AutoCAD, and makes a point of the top of a cone on
BricsCAD. PLANESURF and THICKEN are commands of AutoCAD only. CONVTOSURFACE makes a surface that stands of a TRACE or a SOLID with a
thickness on AutoCAD, a flat one on BricsCAD, and only on AutoCAD one of a 3DFACE whose corners are not in one plane. FILLETEDGE, CHAMFEREDGE and OFFSETEDGE
are commands of AutoCAD only. A pick of an edge or of a flat face of a solid is a point: a pair of an
entity and a point finds none on AutoCAD, and only an edge as the first pick of FILLET or CHAMFER on
BricsCAD, whose FILLET has no Loop and rounds the neighbours of a bow with it, and whose SOLIDEDIT turns faces
around two points only. A curve that PROJECTGEOMETRY
draws through the pole of a ball is cut there on AutoCAD, and goes on on BricsCAD.
-PDFATTACH asks again on AutoCAD for a file or a page that is not there, and ends on BricsCAD, whose scale is for an inch in the units of
the drawing, may be negative, and has X and Y. PDFCLIP has Select, Invert and Close on AutoCAD only, which keeps a rectangle by its upper
left and lower right corners; BricsCAD keeps the corners as given and ends a polygon with its first point again.
Save of -VISUALSTYLES gives the view the new style on AutoCAD, which also replaces its own styles; Delete asks whether it is meant there."
 :references
 '(("probe" . "probes/sunset/probe-visual-styles-2.lsp") ("probe" . "probes/sunset/probe-mesh-primitives.lsp") ("probe" . "probes/sunset/probe-mesh-smoothing.lsp") ("probe" . "probes/sunset/probe-mesh-editing.lsp") ("probe" . "probes/sunset/probe-underlays.lsp")
   ("probe" . "probes/sunset/probe-mesh-objects-5.lsp")
   ("probe" . "probes/sunset/probe-edit-options.lsp") ("probe" . "probes/sunset/probe-block-to-xref.lsp") ("probe" . "probes/sunset/probe-align-space.lsp") ("probe" . "probes/sunset/probe-array-commands-2.lsp") ("probe" . "probes/sunset/probe-trim-extend.lsp")
   ("probe" . "probes/sunset/probe-dimension-commands-6.lsp")
   ("probe" . "probes/sunset/probe-more-commands.lsp") ("probe" . "probes/sunset/probe-more-commands-2.lsp")
   ("probe" . "probes/sunset/probe-image-and-clip.lsp") ("probe" . "probes/sunset/probe-image-and-clip-2.lsp")
   ("probe" . "probes/sunset/probe-more-commands-7.lsp") ("probe" . "probes/sunset/probe-txt2mtxt-autocad.lsp")
   ("probe" . "probes/sunset/probe-attedit.lsp")
   ("probe" . "probes/sunset/probe-align-and-blend-2.lsp") ("probe" . "probes/sunset/probe-bare-objects-2.lsp")
   ("probe" . "probes/sunset/probe-hatch-follows.lsp") ("probe" . "probes/sunset/probe-hatch-loops.lsp")
   ("probe" . "probes/sunset/probe-boundaries-2.lsp") ("probe" . "probes/sunset/probe-boundaries-3.lsp")
   ("probe" . "probes/sunset/probe-curves-offset.lsp") ("probe" . "probes/sunset/probe-curves-offset-2.lsp")
   ("probe" . "probes/sunset/probe-trim-extend-5.lsp") ("probe" . "probes/sunset/probe-trim-extend-6.lsp")
   ("probe" . "probes/sunset/probe-mtext-command.lsp") ("probe" . "probes/sunset/probe-mtext-command-2.lsp")
   ("probe" . "probes/sunset/probe-hyperlink-command.lsp") ("probe" . "probes/sunset/probe-regions.lsp")
   ("probe" . "probes/sunset/probe-section-commands.lsp") ("probe" . "probes/sunset/probe-section-commands-2.lsp")
   ("probe" . "probes/sunset/probe-more-commands-28.lsp") ("probe" . "probes/sunset/probe-more-commands-29.lsp")
   ("probe" . "probes/sunset/probe-surfaces-and-solids.lsp") ("probe" . "probes/sunset/probe-surfaces-and-solids-2.lsp")
   ("probe" . "probes/sunset/probe-surfaces-and-solids-3.lsp") ("probe" . "probes/sunset/probe-surfaces-and-solids-4.lsp")
   ("probe" . "probes/sunset/probe-solid-edges.lsp")
   ("probe" . "probes/sunset/probe-mesh-objects.lsp") ("probe" . "probes/sunset/probe-mesh-objects-3.lsp")
   ("probe" . "probes/sunset/probe-more-commands-30.lsp") ("probe" . "probes/sunset/probe-more-commands-31.lsp")
   ("probe" . "probes/sunset/probe-solid-edges-2.lsp") ("probe" . "probes/sunset/probe-solid-edges-3.lsp")
   ("probe" . "probes/sunset/probe-solid-edges-4.lsp")))

(register-dialect-warning
 :tag "layer-state"
 :title "The functions of the layer states that the products take otherwise"
 :kind :vendor-divergence
 :message +catalogue-divergence-message+
 :arguments "the function; what it was given; what AutoCAD does; what BricsCAD does"
 :example ": [layer-state] in C:DEMO: LAYERSTATE-REMOVELAYERS given the layers as strings: they are taken out on AutoCAD, it is an error on BricsCAD"
 :dialects
 "The BricsCAD dialects do as BricsCAD, the others as AutoCAD."
 :rationale
 "LAYERSTATE-REMOVELAYERS takes the names of the layers one after the other on AutoCAD, in a list on BricsCAD.
LAYERSTATE-SAVE with nil for the mask saves nothing on AutoCAD, everything on BricsCAD. LAYERSTATE-IMPORT of a file that is not there is nil on AutoCAD, an
error on BricsCAD. What AutoCAD does is from its
documentation, what BricsCAD does was measured on V26."
 :references
 '(("probe" . "probes/sunset/probe-layer-states-2.lsp")))

(register-dialect-warning
 :tag "null-extents"
 :title "GetBoundingBox of what has no box"
 :kind :vendor-divergence
 :message +catalogue-divergence-message+
 :arguments "the function; what it was given; what AutoCAD does; what BricsCAD does"
 :example ": [null-extents] in C:DEMO: GetBoundingBox given a RAY, an XLINE, an empty text or block: it signals an error on AutoCAD, it gives 1e80 for the least and -1e80 for the greatest coordinates on BricsCAD"
 :dialects
 "The BricsCAD dialects do as BricsCAD, the others as AutoCAD."
 :rationale
 "A RAY and an XLINE have no end, and there is nothing in an empty text or block. A block that holds one of the first
has no box on AutoCAD; BricsCAD leaves them out. A program for both products has to catch
the error and to test that the first corner is not greater than the second one."
 :references
 '(("probe" . "probes/sunset/probe-bounding-boxes.lsp")))

(register-dialect-warning
 :tag "zoom-option"
 :title "The options O, In, Out and Right of ZOOM"
 :kind :vendor-divergence
 :message +catalogue-divergence-message+
 :arguments "the function; what it was given; what AutoCAD does; what BricsCAD does"
 :example ": [zoom-option] in C:DEMO: COMMAND given the option O of ZOOM: Object: what is selected fills the view on AutoCAD, Out: the view is twice as high; OB is Object on BricsCAD"
 :dialects
 "ZOOM _O is Object on AutoCAD 2022 and Out on BricsCAD V25 and V27, which leaves the
objects that follow for the next command. In, Out and Right are on BricsCAD only: AutoCAD
refuses them. The BricsCAD dialects do as BricsCAD, the others as AutoCAD."
 :rationale
 "The view is another one, and the selection starts a command that is not there. ZOOM
_Object works on both."
 :references
 '(("clautolisp: the ticket" . "issues/open/deferred-layout-leftovers.issue")))

(register-dialect-warning
 :tag "special-form-function"
 :title "A special form given to APPLY, MAPCAR or a VL- function"
 :kind :vendor-divergence
 :message +catalogue-divergence-message+
 :arguments "the function; what it was given; what AutoCAD does; what BricsCAD does"
 :example ": [special-form-function] in C:DEMO: APPLY given the special form IF: it is called on AutoCAD, an error on BricsCAD"
 :dialects
 "(apply 'if '(nil 2 3)) is 3 and (mapcar 'progn '(1 2)) is (1 2) on AutoCAD 2022,
errors on BricsCAD V25 / V26 / V27; so are 'QUOTE, 'REPEAT, 'WHILE and 'COND. The other way round,
\(vl-every 'or l) and the like of 'AND and 'OR are errors on AutoCAD only. The dialects of a product do
as it does, the others answer. VL-CATCH-ALL-APPLY of 'AND, 'OR or 'COMMAND is an error everywhere."
 :rationale
 "The program stops on one of the products. A lambda works on both."
 :references
 '(("clautolisp: the ticket" . "issues/closed/deferred-special-forms-as-functions.issue")))

(register-dialect-warning
 :tag "catch-all-function"
 :title "VL-CATCH-ALL-APPLY of something that cannot be called"
 :kind :vendor-divergence
 :message +catalogue-divergence-message+
 :arguments "the function; what it was given; what AutoCAD does; what BricsCAD does"
 :example ": [catch-all-function] in C:DEMO: VL-CATCH-ALL-APPLY given VLAX-SLEEP, which it cannot call: the error is not caught on AutoCAD, the error is caught on BricsCAD"
 :dialects
 "The function does not exist, or is a special form such as COMMAND or AND. AutoCAD 2022 looks for it
before it guards the call, so that the error ends the program; BricsCAD V25 / V26 / V27 return the error
object. The AutoCAD dialects do as AutoCAD, the others catch it."
 :rationale
 "The program that tests whether a function is there in this way stops on AutoCAD. Ask ATOMS-FAMILY, or
give a lambda that calls the function."
 :references
 '(("clautolisp: the ticket" . "issues/closed/autocad-runtime-vlax-sleep-and-rest.issue")))

(register-dialect-warning
 :tag "sysvar-word"
 :title "SETVAR of CETRANSPARENCY with a word"
 :kind :vendor-divergence
 :message +catalogue-divergence-message+
 :arguments "the function; what it was given; what AutoCAD does; what BricsCAD does"
 :example ": [sysvar-word] in C:DEMO: SETVAR given the word ByLayer or ByBlock for CETRANSPARENCY: an error, the variable refuses it on AutoCAD, -1 or -2 on BricsCAD"
 :dialects
 "(setvar \"CETRANSPARENCY\" \"ByLayer\") is an error on AutoCAD 2022; on BricsCAD V25 / V26 /
V27 it sets -1, and \"ByBlock\" -2. The AutoCAD dialects signal, the others take the word."
 :rationale
 "The variable keeps its value on AutoCAD. The numbers -1 and -2 are for both."
 :references
 '(("clautolisp: the ticket" . "issues/open/deferred-current-properties-leftovers.issue")))

(register-dialect-warning
 :tag "sysvar-range"
 :title "A number that one product refuses for a system variable"
 :kind :vendor-divergence
 :message +catalogue-divergence-message+
 :arguments "the function; what it was given; what AutoCAD does; what BricsCAD does"
 :example ": [sysvar-range] in C:DEMO: SETVAR given 0.0 for DIMLFAC: an error on AutoCAD, it is taken on BricsCAD"
 :dialects
 "The BricsCAD dialects refuse what BricsCAD refuses, the others what AutoCAD refuses."
 :rationale
 "Most real variables have the same limits on both products: a scale is above 0, a length is not negative. DIMLFAC and DONUTOD take 0,
PSOLHEIGHT any number and TEXTSIZE no negative one on BricsCAD only; AutoCAD keeps a negative TEXTSIZE as a positive one and lets SKETCHINC be
negative. LENSLENGTH is read-only on BricsCAD."
 :references '(("probe-project-splines-2.lsp" . "probes/sunset/probe-project-splines-2.lsp")
               ("probe-real-variables.lsp" . "probes/sunset/probe-real-variables.lsp")
               ("probe-real-variables-2.lsp" . "probes/sunset/probe-real-variables-2.lsp")))

(register-dialect-warning
 :tag "trans-space"
 :title "TRANS to or from what is no coordinate system"
 :kind :vendor-divergence
 :message +catalogue-divergence-message+
 :arguments "the function; what it was given; what AutoCAD does; what BricsCAD does"
 :example ": [trans-space] in C:DEMO: TRANS given the number of no coordinate system: the point on AutoCAD, nil on BricsCAD"
 :dialects
 "(trans p 0 99) is the point on AutoCAD 2022, nil on BricsCAD V25 / V27. For an erased
entity AutoCAD answers nil and BricsCAD the point; for the vector (0 0 0), (0.0 0.0 0.0)
and the point. (trans p 2 3) in the Model tab is nil on AutoCAD, the point on BricsCAD.
On AutoCAD the sheet, 3, can be reached only from 2 and back, through the viewport: 3 is nil
to come from, and like 2 to go to. On BricsCAD it is reached from everywhere.
Each product's dialects do as it does; clautolisp and lax give the point."
 :rationale
 "A wrong coordinate system is silent, and differently, on both."
 :references
 '(("clautolisp: the ticket" . "issues/closed/deferred-error-catalogue-geometry-entities.issue")))

(register-dialect-warning
 :tag "entity-group"
 :title "Entity data that one product refuses or ignores"
 :kind :vendor-divergence
 :message +catalogue-divergence-message+
 :arguments "the function; what it was given; what AutoCAD does; what BricsCAD does"
 :example ": [entity-group] in C:DEMO: ENTMOD given groups of the entity's class without its subclass marker: the groups changed on AutoCAD, the groups ignored on BricsCAD"
 :dialects
 "ENTMAKE and ENTMAKEX: AutoCAD 2022 refuses, with nil, a colour outside 0 to 256, an
unknown linetype, a TEXT of an unknown style, an invalid layer name, a HATCH without 91,
an XRECORD with the marker AcDbEntity, and some orders of the groups of an ATTDEF, which
BricsCAD V25 / V27 accept; BricsCAD refuses an ARC whose centre and radius follow the
marker AcDbArc, and gives an entity made from the list of a member of groups the
reactors of that list. ENTMOD: AutoCAD refuses such a colour, a 40 for a LINE and an
LWPOLYLINE without the marker AcDbEntity; BricsCAD ignores the groups of the class
(10, 11, 40, ...) that no subclass marker precedes, and AutoCAD every group of an
LWPOLYLINE without the marker AcDbPolyline. Each product's dialects do as it does; the
others accept. ENTMAKE of a
SPLINE with weights (41) whose flags (70) lack 4: AutoCAD drops the weights. The text of an MTEXT is in
groups 3 of 250 characters and a last group 1, but when it fills the last part, a group 3 too on BricsCAD;
for a filter of SSGET the group 1 is the last part on AutoCAD, which finds no 3, and the whole text on BricsCAD.
A group of a class before, given again behind the last marker of an ATTDEF or a dimension: AutoCAD refuses the list, BricsCAD ignores
the group. The tag of an ATTDEF is put in capitals by ENTMAKE on AutoCAD. A blank at an end of the
name of the layer: AutoCAD makes nothing, BricsCAD leaves it out. A BLOCK whose name begins with * and lacks the flag 1: AutoCAD makes nothing. A text in a filter of SSGET: in any case on BricsCAD, in the case given on AutoCAD, where an anonymous block is taken only by
a pattern that begins with `*, and a group 100 takes everything. A second 90 behind the points of an LWPOLYLINE: AutoCAD makes a polyline without points, BricsCAD counts them itself, and so
does clautolisp under every dialect."
 :rationale
 "The entity is not made, or not changed, on one of the products, and nothing says it.
Pass the whole list of ENTGET with its markers."
 :references
 '(("clautolisp: the ticket" . "issues/closed/deferred-error-catalogue-geometry-entities.issue")
   ("probe" . "probes/sunset/probe-odd-values-in-parts.lsp") ("probe" . "probes/sunset/probe-odd-values-in-parts-2.lsp")
   ("probe" . "probes/sunset/probe-entmod-group-twice.lsp") ("probe" . "probes/sunset/probe-entmod-group-twice-2.lsp")
   ("probe" . "probes/sunset/probe-wildcards-in-filters.lsp") ("probe" . "probes/sunset/probe-wildcards-in-filters-2.lsp")
   ("probe" . "probes/sunset/probe-attribute-tags.lsp") ("probe" . "probes/sunset/probe-valid-names.lsp") ("probe" . "probes/sunset/probe-valid-names-2.lsp")))

(register-dialect-warning
 :tag "wildcard-class"
 :title "Brackets of a pattern that begin with ] or stay open"
 :kind :vendor-divergence
 :message +catalogue-divergence-message+
 :arguments "the function; what it was given; what AutoCAD does; what BricsCAD does"
 :example ": [wildcard-class] in C:DEMO: WCMATCH given brackets that begin with ] or are not closed: ] is one of the characters, an open class matches nothing on AutoCAD, the first ] closes them, an open class ends with the pattern on BricsCAD"
 :dialects
 "In [] ] a ] that comes first is one of the characters on AutoCAD 2022, and closes the
brackets on BricsCAD V25. Brackets that are not closed match nothing on AutoCAD; on
BricsCAD they end with the pattern. The BricsCAD dialects do as BricsCAD, the others as
AutoCAD. Reported when the two products answer differently."
 :rationale
 "The same pattern finds other names on the other product. Put another character first,
and close the brackets."
 :references
 '(("probe" . "probes/sunset/probe-wildcards-in-filters.lsp") ("probe" . "probes/sunset/probe-wildcards-in-filters-2.lsp")))

(register-dialect-warning
 :tag "vl-exit-message"
 :title "VL-EXIT-WITH-ERROR and VL-EXIT-WITH-VALUE caught outside a VLX"
 :kind :vendor-divergence
 :message +catalogue-divergence-message+
 :arguments "the function; what it was given; what AutoCAD does; what BricsCAD does"
 :example ": [vl-exit-message] in C:DEMO: VL-CATCH-ALL-APPLY given a function that calls VL-EXIT-WITH-ERROR or VL-EXIT-WITH-VALUE outside a VLX: an error whose message is nil on AutoCAD, one whose message is \"\" on BricsCAD"
 :strict :warn
 :dialects
 "Outside a separate-namespace VLX both functions are an error without a message, and
their argument is lost. (vl-catch-all-error-message e) is then nil on AutoCAD 2022, \"\" on
BricsCAD V25 / V26. The BricsCAD dialects give \"\", the others nil. A warning under
--strict too: the message differs, not the form of the program."
 :rationale
 "(strcat \"Error: \" (vl-catch-all-error-message e)) fails on AutoCAD."
 :references
 '(("clautolisp: the ticket" . "issues/closed/vl-exit-outside-vlx-caught-diverges.issue")))

(register-dialect-warning
 :tag "result-order"
 :title "The order of a list the function returns"
 :kind :vendor-divergence
 :message +catalogue-divergence-message+
 :arguments "the function; what it was given; what AutoCAD does; what BricsCAD does"
 :example ": [result-order] in C:DEMO: LAYOUTLIST given nothing: the layouts in the order of their names on AutoCAD, in the order of their tabs on BricsCAD"
 :strict :warn
 :dialects
 "LAYOUTLIST gives the names sorted on AutoCAD 2022, in the order of the tabs on
BricsCAD; (ssget \"_X\") puts the entities of model space first on BricsCAD. The BricsCAD
dialects do as BricsCAD; clautolisp and lax give the layouts in the order of the tabs.
Reported when the two orders differ. A warning under --strict too:
it depends on the data."
 :rationale
 "Code that takes the first or the last element works with another one."
 :references
 '(("clautolisp: the ticket" . "issues/closed/deferred-error-catalogue-system.issue")))

(register-dialect-warning
 :tag "dictionary-entry"
 :title "The entries of dictionaries"
 :kind :vendor-divergence
 :message +catalogue-divergence-message+
 :arguments "the function; what it was given; what AutoCAD does; what BricsCAD does"
 :example ": [dictionary-entry] in C:DEMO: DICTADD given a graphical entity: nil on AutoCAD, the entity, added on BricsCAD"
 :strict :warn
 :dialects
 "Measured on AutoCAD 2022 and BricsCAD V25. DICTADD of a graphical entity, DICTRENAME to
the key that the entry has or to another case of it, DICTREMOVE of ACAD_GROUP, ENTDEL of a
dictionary; VLAX-LDATA-PUT with a symbol as key, with a key or a name that a dictionary may
not have, or with the name of an object that is no dictionary. The BricsCAD dialects do as
BricsCAD, the others as AutoCAD. A warning under --strict too: it depends on the data."
 :rationale
 "A program that keeps data this way finds nothing on the other product."
 :references
 '(("probe" . "probes/sunset/probe-dictionary-functions-2.lsp") ("probe" . "probes/sunset/probe-ldata-objects.lsp")))

(register-dialect-warning
 :tag "unicode-escape"
 :title "\\U+XXXX in a string literal"
 :kind :vendor-divergence
 :message +catalogue-divergence-message+
 :arguments "LOAD or READ; the escape, and its place; what AutoCAD does; what BricsCAD does"
 :example ": [unicode-escape] in C:DEMO: READ given \\U+00E9 in a string: these seven characters on AutoCAD, the character that it means on BricsCAD"
 :strict :warn
 :dialects
 "\\U+XXXX or \\u+XXXX with four hexadecimal digits: AutoCAD 2022 keeps the seven characters,
backslash included, and the texts of a drawing show the character. BricsCAD V25 makes it the
character, in LOAD and in READ. Another \\U is \"UU\" on AutoCAD, \"U\" on BricsCAD. The dialects
of the two products do as they do, the others keep what follows the backslash."
 :rationale
 "STRLEN, SUBSTR and comparisons give other results with the same source file. (chr 233) or
the character itself in an UTF-8 file means the same on both."
 :references
 '(("probe" . "probes/sunset/probe-quote-and-unicode-2.lsp")))

(register-dialect-warning
 :tag "equality"
 :title "Values that are the same on one product"
 :kind :vendor-divergence
 :message +catalogue-divergence-message+
 :arguments "the function; what it was given; what AutoCAD does; what BricsCAD does"
 :example ": [equality] in C:DEMO: VL-REMOVE given 1 and 1.0: not the same on AutoCAD, the same on BricsCAD"
 :strict :warn
 :dialects
 "Measured on AutoCAD 2022 and BricsCAD V25. VL-POSITION and VL-REMOVE do not take 1 for 1.0 on
AutoCAD, SUBST does not on BricsCAD, nor one array or variant for another that is equal. ASSOC on
BricsCAD takes numbers that differ by 1e-10 or less for the same. EQ and = of two references to
one ActiveX object are T on BricsCAD, nil on AutoCAD. The dialects of the two products do as they
do; the others take equal values for the same, but EQ and = of two references are nil."
 :rationale
 "A program that mixes integers and reals, or compares ActiveX objects with EQ, finds a thing on
one product and misses it on the other. EQUAL gives the same on both."
 :references
 '(("probe" . "probes/sunset/probe-equality-of-objects.lsp") ("probe" . "probes/sunset/probe-equality-of-objects-2.lsp")))

(register-dialect-warning
 :tag "character-code"
 :title "Character codes outside 0 to 255"
 :kind :vendor-divergence
 :message +catalogue-divergence-message+
 :arguments "the function; what it was given; what AutoCAD does; what BricsCAD does"
 :example ": [character-code] in C:DEMO: CHR given the code 300 (LISPSYS 0, Windows): a character of code 44 on AutoCAD, a character of code 73 on BricsCAD"
 :strict :warn
 :dialects
 "On Windows at LISPSYS 0, (chr 300) on AutoCAD 2022 is the character of its low byte,
\",\"; VL-LIST->STRING refuses the code. BricsCAD V25 / V27 keep the low 16 bits: the string
holds U+012C, but ASCII and VL-STRING->LIST give the code of its best fit in windows-1252,
73, \"I\", or 300 itself for a character without one. Above 65535 both keep the low bits:
(chr 65601) is \"A\". BricsCAD for macOS and AutoCAD at LISPSYS 1 or 2 use Unicode codes. Each
product's dialects do as it does; clautolisp and lax use Unicode codes. A warning under
--strict too: the code is data."
 :rationale
 "The same code names another character, without an error. For a character outside
windows-1252, write \\U+012C in a string: BricsCAD reads it as the character."
 :references
 '(("clautolisp: the ticket" . "issues/closed/deferred-dialect-warning-rules-section-7.issue")))

(register-dialect-warning
 :tag "vendor-crash"
 :title "Calls that kill the CAD"
 :kind :vendor-divergence
 :message "~A given ~A: ~A"
 :arguments "the function; what it was given; what the product does"
 :example ": [vendor-crash] in C:DEMO: REVERSE given a dotted list: BricsCAD crashes"
 :dialects
 "BricsCAD dies of (reverse '(1 . 2)), V25 and V26, and of a COMMAND whose tokens go on
after a nil, V27; AutoCAD 2022 dies of a COMMAND-S whose command refuses its input: a word
for a point of LINE, a layer that does not exist for LAYER Set, a negative radius for
CIRCLE; and of an ObjectIdToObject given an id that no object has. Under the dialects of the
product that dies, as under strict, the line is printed and an error is signalled; with
--portability-warning-mode warn the program goes on. The other dialects print the line and go
on. Under the BricsCAD dialects a LOAD that ends in a read error prints the line too, and
signals its own error: BricsCAD V26 (macOS) then crashes when a document is opened later."
 :rationale
 "The user loses the session and the drawing; no handler of the program runs."
 :references
 '(("clautolisp: the ticket" . "issues/closed/deferred-vendor-crash-diagnostics.issue")
   ("clautolisp: the catalogue" . "probes/error-processing/results/catalogue-divergences.org")))

(register-dialect-warning
 :tag "host-answer"
 :title "Functions of the program or of the system that answer differently"
 :kind :vendor-divergence
 :message +catalogue-divergence-message+
 :arguments "the function; what it was given; what AutoCAD does; what BricsCAD does"
 :example ": [host-answer] in C:DEMO: SETCFG given a path outside AppData/: nil, nothing stored on AutoCAD, the value, stored on BricsCAD"
 :strict :warn
 :dialects
 "VL-BB-REF of a symbol, SETCFG outside AppData/, CVUNIT of temperatures, the
VL-REGISTRY- functions with a key without a root or a binary value, ARXLOAD and ARXUNLOAD
that fail with a value for that case, VL-VBALOAD, VL-VBARUN, GRTEXT, VL-GET-RESOURCE,
VL-BT, ALLOC of less than 1, SSSETFIRST of what is no selection set,
VLAX-PRODUCT-KEY with an argument, SETFUNHELP of a name without C:, MENUGROUP of \"ACAD\",
VLR-PERS-DICTNAME, and without a dialog GET_TILE of nil, DONE_DIALOG and ADD_LIST of a wrong type, (ssget \"_L\") when the newest entity does not show, and SSNAMEX
of a set taken by a window, a polygon or a fence or as the implied one, and the methods
GetBlockAttributeValue and SetBlockAttributeValue of a multileader, which work here in
every dialect. For the others each product's dialects do as it does; clautolisp and lax
do as AutoCAD, but for the registry and (ssget \"_L\"), where they do as BricsCAD. A warning under --strict too."
 :rationale
 "The program must accept both answers."
 :references
 '(("clautolisp: the ticket" . "issues/closed/deferred-error-catalogue-system.issue")
   ("probe" . "probes/sunset/probe-functions-seldom-used.lsp")))

(register-dialect-warning
 :tag "intersectwith-order"
 :title "The order of the points IntersectWith returns"
 :kind :vendor-divergence
 :message "IntersectWith: AutoCAD and BricsCAD return these ~D points in different orders (measured; the reference does not say); this run follows ~A. Do not rely on the order of the points."
 :arguments "the number of points, the vendor followed"
 :example ": [intersectwith-order] in CROSSINGS: IntersectWith: AutoCAD and BricsCAD return these 2 points in different orders (measured; the reference does not say); this run follows AutoCAD. Do not rely on the order of the points."
 :dialects
 "Both products find the same points and return them in different orders. The
BricsCAD dialects follow BricsCAD's order, the others AutoCAD's."
 :rationale
 "A program that takes the first point takes another one on the other product.
The call itself is portable, only its result differs, so --strict warns and
does not signal."
 :strict :warn
 :references
 '(("clautolisp: emitted by" . "clautolisp/cador/source/vlax-api.lisp, the IntersectWith method")))

(register-dialect-warning
 :tag "intersectwith-empty"
 :title "What IntersectWith returns when there is no point"
 :kind :vendor-divergence
 :message "IntersectWith found no point: AutoCAD returns an empty array of doubles (vlax-variant-type 8197), as the reference says; BricsCAD an empty array of VARIANTs (8204). Test the upper bound, not the type."
 :arguments "none"
 :example ": [intersectwith-empty] in CROSSINGS: IntersectWith found no point: AutoCAD returns an empty array of doubles (vlax-variant-type 8197), as the reference says; BricsCAD an empty array of VARIANTs (8204). Test the upper bound, not the type."
 :dialects
 "The BricsCAD dialects and --lax return BricsCAD's array, the others the
documented one."
 :rationale
 "A program that recognises the empty result by its type recognises it on one
product only. The call itself is portable, only its result differs, so --strict
warns and does not signal."
 :strict :warn
 :references
 '(("clautolisp: emitted by" . "clautolisp/cador/source/vlax-api.lisp, the IntersectWith method")))

;;; ------------------------------------------------------------------
;;; :encoding — the *ENC-DIAGNOSTIC-CODES* family
;;; ------------------------------------------------------------------
;;;
;;; These eight share one emitter (SIGNAL-ENCODING-DIAGNOSTIC) and one
;;; suppression surface, but each call site writes its own text, so
;;; MESSAGE stays empty here and EXAMPLE carries a real line. They are
;;; ALSO uniformly silenced by --lax, like every other dialect
;;; diagnostic. Only enc-extension-used is an error under --strict.
;;;
;;; The authoritative per-code descriptions are in
;;; issues/closed/encoding-dispatch.issue under "Diagnostics"; what is
;;; recorded here is what a user needs to act, not a second spec.

(register-dialect-warning
 :tag "enc-foreign-dialect"
 :title "Encoding control belonging to another dialect"
 :kind :encoding
 :arguments "varies by call site"
 :example ": [enc-foreign-dialect] LOAD's positional [encoding] argument (\"cp1252\") is a clautolisp extension; --autocad has no per-call encoding control on LOAD."
 :dialects
 "Fires when a program uses an encoding control that exists in SOME
dialect but not the selected one -- LOAD's positional encoding argument,
OPEN's encoding options, the LISPSYS sysvar. The message names both the
spelling and the dialect that does not have it. Silent under --lax."
 :rationale
 "Encoding controls are the least portable corner of AutoLISP: each
engine grew its own, and using the wrong one is silent -- the argument
is ignored and the file is decoded with the default. The diagnostic is
the only sign."
 :silenceable t
 :references
 '(("clautolisp: authoritative descriptions" . "issues/closed/encoding-dispatch.issue, section \"Diagnostics\"")
   ("clautolisp: the situation model" . "issues/closed/encoding-situations-cli-options.issue")))

(register-dialect-warning
 :tag "enc-extension-used"
 :title "Any encoding extension, under --strict"
 :kind :encoding
 :arguments "varies by call site"
 :example ": [enc-extension-used] OPEN encoding (\"utf-8\") is a clautolisp extension; --strict reports every encoding extension."
 :dialects
 "The --strict counterpart of enc-foreign-dialect: --strict reports EVERY
encoding extension, whoever's it is, because strict means portable
AutoLISP and portable AutoLISP has no encoding control at all. Only
--strict emits this, and it is an error there: the encoding argument of OPEN,
its ,ccs= suffix, the encoding argument of LOAD. Other dialects emit
enc-foreign-dialect instead when the spelling is foreign to them. LISPSYS is
simply absent under --strict: GETVAR gives nil, without a diagnostic, and SETVAR
fails as for any unknown variable, so that code guarded by (getvar \"LISPSYS\")
takes its portable branch."
 :rationale
 "It is the switch to run before shipping to an unknown engine: it lists
every place the program depends on an encoding facility that portable
AutoLISP does not define."
 :strict :error
 :silenceable t
 :references
 '(("clautolisp: authoritative descriptions" . "issues/closed/encoding-dispatch.issue, section \"Diagnostics\"")))

(register-dialect-warning
 :tag "enc-unsupported-target"
 :title "Encoding not expressible on the target"
 :kind :encoding
 :arguments "varies by call site"
 :example ": [enc-unsupported-target] OPEN: encoding :UTF-16LE has no AutoCAD-native expression (UTF-16 / UTF-32 are not in scope)."
 :dialects
 "Two distinct causes share this code:

- the selected encoding has no expression on the TARGET dialect's engine
  (UTF-16 / UTF-32 are out of scope for AutoCAD's AutoLISP), or
- the encoding is not available on the running Common Lisp
  implementation.

Since 1.8.28 the second cause is much rarer: clautolisp carries its own
single-octet codecs (the CP-125x family, KOI8) built from babel, so the
CP-125x encodings are available on every host regardless of what SBCL or
CCL provides."
 :rationale
 "This is the code that tells you a program cannot be made to work as
written on the target, rather than merely being non-portable -- there is
no spelling that would express the request there."
 :references
 '(("clautolisp: authoritative descriptions" . "issues/closed/encoding-dispatch.issue, section \"Diagnostics\"")
   ("clautolisp: host-independent codecs" . "issues/closed/cp1252-codec-host-independent.issue")))

(register-dialect-warning
 :tag "enc-invalid-value"
 :title "Unparsable encoding name"
 :kind :encoding
 :arguments "varies by call site"
 :example ": [enc-invalid-value] encoding \"utf8!\" is not a recognised encoding name."
 :dialects
 "The encoding name given is not one clautolisp can parse at all -- a
typo rather than a portability question. Listed here because it is part
of the same closed code set and the same suppression surface.

NOTE for anyone auditing the tags by grepping the sources: this code
never appears as a literal =[enc-invalid-value]= anywhere, because
SIGNAL-ENCODING-DIAGNOSTIC builds the bracket from the code keyword. It
is real all the same."
 :rationale
 "Separated from enc-unknown-codepage, which is about a codepage the
drawing or the host names and clautolisp cannot map -- a different
situation with a different remedy."
 :references
 '(("clautolisp: the code set" . "clautolisp/autolisp-runtime/source/api.lisp, *ENC-DIAGNOSTIC-CODES*")))

(register-dialect-warning
 :tag "enc-lispsys-out-of-range"
 :title "LISPSYS set outside {0,1,2}"
 :kind :encoding
 :arguments "varies by call site"
 :example ": [enc-lispsys-out-of-range] (setvar \"LISPSYS\" 3): valid values are 0 (legacy MBCS), 1, or 2 (Unicode)."
 :dialects
 "LISPSYS (AutoCAD 2021+, BricsCAD V23+) is the sysvar selecting how AutoLISP source files
are decoded: 0 is legacy MBCS (the host codepage), 1 and 2 are Unicode.
Any other value is out of range.

Two things about it are worth knowing and are not obvious. It is
RESTART-LEVEL: =(setvar \"LISPSYS\" n)= in a running session does not
change how that session decodes anything -- only a relaunched AutoCAD
sees the new value. And under alfe it is effectively pinned at 0,
because alfe passes accoreconsole's =/isolate=, which prevents sysvar
changes from persisting."
 :rationale
 "A program that sets LISPSYS expecting an immediate effect gets none,
with no error. Two levels of silence stacked on each other."
 :references
 '(("clautolisp: measured behaviour" . "issues/closed/encoding-situations-cli-options.issue, experiment E1")
   ("clautolisp: authoritative descriptions" . "issues/closed/encoding-dispatch.issue, section \"Diagnostics\"")))

(register-dialect-warning
 :tag "enc-codepage-mismatch"
 :title "DWGCODEPAGE differs from SYSCODEPAGE"
 :kind :encoding
 :arguments "varies by call site"
 :example ": [enc-codepage-mismatch] DWGCODEPAGE (\"ansi_1251\") differs from SYSCODEPAGE (\"ansi_1252\"); strings authored under the drawing's codepage may garble."
 :dialects
 "The drawing declares the codepage its strings were authored in
 (DWGCODEPAGE); the host declares the one it interprets strings with
 (SYSCODEPAGE). When they differ, every non-ASCII character in the
drawing is at risk of being read as a different character."
 :rationale
 "The failure is data corruption that looks like a font problem: the
bytes are intact and are being decoded with the wrong table. Knowing
which two codepages disagree is what makes it fixable."
 :references
 '(("clautolisp: authoritative descriptions" . "issues/closed/encoding-dispatch.issue, section \"Diagnostics\"")))

(register-dialect-warning
 :tag "enc-unknown-codepage"
 :title "Codepage clautolisp cannot map"
 :kind :encoding
 :arguments "varies by call site"
 :example ": [enc-unknown-codepage] Codepage \"ansi_1361\" is not recognised by clautolisp; falling back to it as-is."
 :dialects
 "A SYSCODEPAGE or DWGCODEPAGE string that clautolisp has no mapping
for. The value is passed through unchanged rather than replaced by a
guess, so the diagnostic is the only sign that no translation happened."
 :rationale
 "Distinct from enc-invalid-value: here the name is plausible and comes
from the drawing or the host, not from your program. The remedy is to
add the mapping, not to fix a typo."
 :references
 '(("clautolisp: authoritative descriptions" . "issues/closed/encoding-dispatch.issue, section \"Diagnostics\"")))

(register-dialect-warning
 :tag "enc-host-dependent"
 :title "Write resolving to the host's codepage"
 :kind :encoding
 :arguments "varies by call site"
 :example ": [enc-host-dependent] OPEN: writing under \"ANSI\" resolves to the host's SYSCODEPAGE at I/O time; output is not portable across hosts."
 :dialects
 "Info-level. Writing with the encoding named \"ANSI\" does not name a
codepage -- it defers to whatever SYSCODEPAGE the host has at the moment
of the write. The same program run on two machines then produces two
different files."
 :rationale
 "It is the one encoding diagnostic about output rather than input, and
the damage is invisible locally: the file reads back correctly on the
machine that wrote it. Naming a codepage explicitly (e.g. CP-1252)
fixes it."
 :references
 '(("clautolisp: authoritative descriptions" . "issues/closed/encoding-dispatch.issue, section \"Diagnostics\"")))

;;; ------------------------------------------------------------------
;;; :trust — the *SECURELOAD-DIAGNOSTIC-CODES* family
;;; ------------------------------------------------------------------

(register-dialect-warning
 :tag "sec-untrusted-load"
 :title "LOAD of a gated file from an untrusted location"
 :kind :trust
 :arguments "varies by call site"
 :example ": [sec-untrusted-load] loading \"/tmp/x.lsp\" from a location that is not in the trusted paths."
 :dialects
 "The SECURELOAD trust model gates loading executable AutoLISP from
locations outside the trusted paths. At SECURELOAD 1 the load is
honoured and this diagnostic is emitted (warn-and-proceed); at the
stricter setting it is refused instead. Silent under --lax.

Listed in this register because it shares the bracketed-tag shape and
the once-per-caller discipline, and is never an error -- but note it is a TRUST
diagnostic, not a portability one: the same program on the same engine
warns or not depending on where its files sit."
 :rationale
 "A load from an untrusted location is how hostile AutoLISP arrives in a
CAD session. Warn-and-proceed is a deliberate middle setting, and this
line is the whole of its output."
 :references
 '(("clautolisp: the code set" . "clautolisp/autolisp-runtime/source/api.lisp, *SECURELOAD-DIAGNOSTIC-CODES*")
   ("clautolisp: the trust model" . "clautolisp/autolisp-builtins-core/source/secureload.lisp")))

(register-dialect-warning
 :tag "sec-untrusted-open"
 :title "OPEN of a gated-extension file from an untrusted location"
 :kind :trust
 :arguments "varies by call site"
 :example ": [sec-untrusted-open] opening \"/tmp/x.fas\" from a location that is not in the trusted paths."
 :dialects
 "The OPEN counterpart of sec-untrusted-load: the same trust gate,
applied to opening a file whose extension is one of the gated,
executable ones. Same warn-and-proceed semantics, same suppression,
silent under --lax."
 :rationale
 "Opening is how a gated file gets read before it gets run; gating both
closes the obvious way round the LOAD check."
 :references
 '(("clautolisp: the code set" . "clautolisp/autolisp-runtime/source/api.lisp, *SECURELOAD-DIAGNOSTIC-CODES*")
   ("clautolisp: the trust model" . "clautolisp/autolisp-builtins-core/source/secureload.lisp")))

;;; ==================================================================
;;; PART 2 — the construct catalogue, keyed by LABEL
;;; ==================================================================
;;;
;;; The register above answers "what does tag T mean?"; the catalogue
;;; below answers "is construct C supported under dialect D?". They meet
;;; at PORTABILITY-CONSTRUCT-TAG: every catalogued construct names the
;;; register entry that explains it, and several constructs share one
;;; tag (LET, SETF and LET* are all [ext-bricscad-undocumented]).

;;; ------------------------------------------------------------------
;;; The entry
;;; ------------------------------------------------------------------

(defstruct (portability-construct
            (:constructor %make-portability-construct))
  "One catalogued construct and the dialects that support it.

LABEL     the construct as a user writes it (\"LET\", \"SETF\", \"&REST\").
KIND      :provided  -- clautolisp implements it, so a use is silent
                        here and the diagnostic is purely advisory;
          :declined  -- clautolisp deliberately does NOT implement it
                        (the vendor behaviour is not worth imitating),
                        so a use is already an error and the
                        diagnostic explains WHY rather than warning.
TAG       the bracketed diagnostic tag, e.g. \"ext-bricscad-undocumented\".
NATIVE-IN the dialect names whose target host provides the construct.
SILENT-IN dialect names that never warn even though their host lacks
          it -- :lax (accept every vendor's extension quietly) and
          :clautolisp (its own blessed extensions).
SUMMARY   one line on what the construct is, for the linter and for
          the :declined explanation.
EVIDENCE  where the behaviour was established, so a reader can audit
          the entry without digging through issues."
  (label "" :type string)
  (kind :provided :type keyword)
  (tag "" :type string)
  (native-in '() :type list)
  (silent-in '() :type list)
  (summary "" :type string)
  (evidence "" :type string))

(defvar *portability-constructs* (make-hash-table :test #'equal)
  "LABEL (upcased string) -> PORTABILITY-CONSTRUCT.")

(defun register-portability-construct (&rest initargs &key label &allow-other-keys)
  "Add or replace the catalogue entry for LABEL. Returns the entry."
  (let ((entry (apply #'%make-portability-construct initargs)))
    (setf (gethash (string-upcase label) *portability-constructs*) entry)))

(defun find-portability-construct (label)
  "The catalogue entry for LABEL (a string, case-insensitive), or NIL.
This is the only lookup: emitters and analysers both come through here."
  (and (stringp label)
       (gethash (string-upcase label) *portability-constructs*)))

(defun map-portability-constructs (function)
  "Call FUNCTION on each catalogue entry. For consumers that enumerate
rather than look up -- a static linter, a documentation generator, or a
`--list-portability-constructs' style report."
  (maphash (lambda (label entry) (declare (ignore label)) (funcall function entry))
           *portability-constructs*))

(defun %dialect-name-in-p (dialect-name names)
  "T iff DIALECT-NAME, or the template it shares behaviour with, is in
NAMES: every BricsCAD spelling (bricscad-v27, bricscad-mac, ...) folds
onto :bricscad-v26, every AutoCAD one onto :autocad-2026."
  (and dialect-name
       (or (member dialect-name names)
           (member (ignore-errors
                    (clautolisp.autolisp-reader:autolisp-dialect-template-name
                     dialect-name))
                   names))
       t))

(defun portability-construct-supported-p (entry dialect-name)
  "T iff DIALECT-NAME's target host provides ENTRY's construct natively."
  (and entry (%dialect-name-in-p dialect-name (portability-construct-native-in entry))))

(defun portability-construct-silent-p (entry dialect-name)
  "T iff no diagnostic should be emitted for ENTRY under DIALECT-NAME --
either the host provides the construct, or the dialect is one that
accepts extensions quietly. NIL when ENTRY is NIL: an unknown construct
is not the catalogue's business and never warns."
  (and entry
       (or (portability-construct-supported-p entry dialect-name)
           (%dialect-name-in-p dialect-name (portability-construct-silent-in entry)))))

;;; ------------------------------------------------------------------
;;; The catalogue
;;; ------------------------------------------------------------------
;;;
;;; Evidence for the five BricsCAD entries is one harvest run against a
;;; real BricsCAD V26 -- CI job vendor:probes:bricscad:macos on master
;;; @ b97d9fd, 2026-08-07, transcript
;;; dist/vendor-probes/bricscad/bricscad-extensions.log. It is worth
;;; reading the raw EXTPROBE values before changing any entry below:
;;; two of the five refuted what the issue had assumed.

(defparameter +bricscad-harvest-evidence+
  "vendor:probes:bricscad:macos harvest against real BricsCAD V26, 2026-08-07"
  "Shared provenance string for the entries the BricsCAD harvest settled.")

(register-portability-construct
 :label "LET"
 :kind :provided
 :tag "ext-bricscad-undocumented"
 ;; Confirmed a REAL extension: EXTPROBE LET-SUM=3 and
 ;; LET-PARALLEL=(1 10) -- the inner Y saw the OUTER X, so the
 ;; bindings are parallel, CL-style. clautolisp implements it.
 :native-in '(:bricscad-v25 :bricscad-v26)
 :silent-in '(:clautolisp :lax)
 :summary "CL-style LET with parallel bindings; portable AutoLISP has no LET."
 :evidence +bricscad-harvest-evidence+)

(register-portability-construct
 :label "SETF"
 :kind :declined
 :tag "ext-bricscad-undocumented"
 ;; NOT a setq alias, and not worth imitating: the harvest returned a
 ;; constant 2 for every value written (nil/1/2/99/"hello"/'(a b)),
 ;; and SETF-THEN-FOO=nil proved it does not assign at all. So the
 ;; "2" is an internal sentinel. clautolisp leaves SETF undefined
 ;; rather than reproduce a broken operator.
 :native-in '()          ; nothing "supports" it in a usable sense
 :silent-in '()          ; the explanation is useful under every dialect
 :summary "BricsCAD's SETF returns a constant sentinel 2 and does NOT assign; clautolisp declines to imitate it."
 :evidence +bricscad-harvest-evidence+)

(register-portability-construct
 :label "SYMBOL-VALUE"
 :kind :declined
 :tag "ext-bricscad-undocumented"
 ;; nil for every symbol, one that SETQ has given a value and PI included.
 :native-in '()
 :silent-in '()
 :summary "BricsCAD's SYMBOL-VALUE is nil for every symbol, whatever its value; use EVAL or VL-SYMBOL-VALUE."
 :evidence "probe-common-lisp-of-bricscad and -2 on BricsCAD V25, V26 and V27, 2026-12-27")

(register-portability-construct
 :label "LET*"
 :kind :declined
 :tag "ext-bricscad-undocumented"
 ;; The issue assumed LET* was a silent BricsCAD extension; the
 ;; harvest refuted that outright -- "no function definition <LET*>".
 ;; So it is not a vendor extension at all, and adding it would be a
 ;; pure clautolisp invention.
 :native-in '()
 :silent-in '()
 :summary "LET* does not exist on BricsCAD V26 either; it is not a vendor extension."
 :evidence +bricscad-harvest-evidence+)

;;; The rest-parameter separator. It predates the catalogue; since pjb's
;;; 2026-08-14 ruling its message text comes from the register's
;;; "lambda-list-extension" entry like every other, and this entry carries
;;; only the support decision. The bare `&' had an entry too; since pjb's
;;; 2026-10-23 ruling it is no separator but an ordinary symbol.

(register-portability-construct
 :label "&REST"
 :kind :provided
 :tag "lambda-list-extension"
 ;; EXTPROBE REST-BINDS=(2 3 4): the CL spelling works on BricsCAD.
 :native-in '(:bricscad-v25 :bricscad-v26)
 :silent-in '(:clautolisp :lax)
 :summary "Rest parameter in a defun/lambda lambda-list, spelled &REST."
 :evidence +bricscad-harvest-evidence+)

;;; ==================================================================
;;; PART 3 — keeping the two tables in step, and rendering the annex
;;; ==================================================================

(defun unregistered-construct-tags ()
  "Tags named by a catalogued construct that have NO register entry.

The two tables are separate by design (one is keyed by construct, the
other by tag), which means they can drift: a new construct can name a
tag nobody documented, and the user would then get a bracketed
identifier that leads nowhere. This is the check that catches it; a
test calls it and it must stay empty."
  (let ((missing '()))
    (map-portability-constructs
     (lambda (entry)
       (let ((tag (portability-construct-tag entry)))
         (when (and (plusp (length tag))
                    (not (find-dialect-warning tag))
                    (not (member tag missing :test #'string=)))
           (push tag missing)))))
    (nreverse missing)))

(defun unregistered-diagnostic-codes (codes)
  "Those of CODES (a list of diagnostic-code keywords, e.g.
*ENC-DIAGNOSTIC-CODES*) that have no register entry.

The reason this exists: those families build their bracketed tag from
the code keyword at emission time, so the tag appears NOWHERE as a
literal in the sources. Grepping for `[enc-...]' finds only the codes
that happen to be named in a comment, misses the rest, and cannot tell
a real tag from a struct named in brackets. A test calls this with each
closed code set instead, which is exact: add a code without documenting
it and the suite fails."
  (remove-if (lambda (code)
               (find-dialect-warning (string-downcase (symbol-name code))))
             codes))

(defun render-dialect-warnings-annex (&optional (stream *standard-output*))
  "Write the register to STREAM as an org-mode annex for the user manual.

GENERATED, never hand-edited: the register in this file is the single
source, so an entry improved here reaches the manual by re-running the
generator (clautolisp/tools/generate-dialect-warnings-annex.lisp) rather
than by editing prose twice and letting the two drift."
  (format stream "# -*- mode:org; coding:utf-8 -*-~%")
  (format stream "#+TITLE: Annex: dialect portability warnings~%")
  (format stream "#+OPTIONS: toc:2~%~%")
  (format stream "/Generated from the register in~%")
  (format stream "=clautolisp/autolisp-runtime/source/portability.lisp=. Do not edit this~%")
  (format stream "file: edit the register and re-run~%")
  (format stream "=clautolisp/tools/generate-dialect-warnings-annex.lisp=./~%~%")
  (format stream "Every dialect portability warning clautolisp emits carries a~%")
  (format stream "bracketed *tag* identifying it:~%~%")
  (format stream ": [path-dotdot] drawing.lsp:42 in LOAD-BLOCK: OPEN \"../lib/a.dwg\": `..' resolves differently on POSIX and Windows~%~%")
  (format stream "The line is deliberately short. The tag is the stable name of the~%")
  (format stream "warning -- what to grep for, and what to look up here. The location~%")
  (format stream "is =FILE:LINE in FUNCTION=, with whichever parts are known.~%~%")
  (format stream "The dialect decides what is done with it:~%~%")
  (format stream "- =--strict=: what is wrong with the *form* of the program -- an operator~%")
  (format stream "  or an argument shape the dialects do not share -- is an *error*,~%")
  (format stream "  =:non-portable-construct=, signalled after the line is printed, before the~%")
  (format stream "  operation does anything, at every evaluation. What concerns its data or its~%")
  (format stream "  environment is a warning. Each entry says which.~%")
  (format stream "- =--clautolisp= and the vendor dialects *warn* about every divergence, also~%")
  (format stream "  the ones the specification resolves, and stay silent about what they~%")
  (format stream "  provide themselves.~%")
  (format stream "- =--lax= is *silent*.~%~%")
  (format stream "A warning is printed *once per session for each caller, function and tag*;~%")
  (format stream "the caller is the innermost DEFUN, at top level the file being loaded or the~%")
  (format stream "REPL. =--portability-warning-mode warn= turns the errors of =--strict= into~%")
  (format stream "warnings, =--portability-warning-mode error= makes the other dialects signal~%")
  (format stream "them. =(setq *AUTOLISP-WARN-OUT-OF-DIALECT* nil)= silences the warnings, never~%")
  (format stream "an error; the user manual describes it, under \"The *AUTOLISP-WARN-OUT-OF-DIALECT* variable\".~%")
  (format stream "~%The tags fall into five families.~%")
  (dolist (family '((:portability
                     . "Portability warnings --- a construct one engine has and another does not")
                    (:extension-notice
                     . "Extension notices --- a clautolisp extension used outside =--dialect clautolisp=")
                    (:vendor-divergence
                     . "Vendor divergences --- AutoCAD and BricsCAD answer the same form differently")
                    (:encoding
                     . "Encoding diagnostics --- the closed =*ENC-DIAGNOSTIC-CODES*= set")
                    (:trust
                     . "Trust diagnostics --- the SECURELOAD warn-and-proceed path")))
    (let ((entries '()))
      (map-dialect-warnings
       (lambda (entry)
         (when (eq (dialect-warning-kind entry) (car family))
           (push entry entries))))
      (setf entries (nreverse entries))
      (when entries
        (format stream "~%* ~A~%" (cdr family))
        (dolist (entry entries)
          (format stream "~%** =[~A]= --- ~A~%~%" (dialect-warning-tag entry)
                  (dialect-warning-title entry))
          (format stream "*** Message~%~%")
          (format stream "~A~%~%" (dialect-warning-example entry))
          (if (plusp (length (dialect-warning-message entry)))
              (format stream
                      "The part after the location is built from the template~%=~A=, whose arguments are: ~A.~%~%"
                      (dialect-warning-message entry)
                      (dialect-warning-arguments entry))
              (format stream
                      "The wording varies: this code is emitted from several call sites,~%each writing its own message. What is stable is the tag.~%~%"))
          (format stream "*** What is done~%~%")
          (format stream "- Under =--strict=: ~A.~%"
                  (if (eq :error (dialect-warning-severity entry))
                      "an error, after the line"
                      "a warning"))
          (when (dialect-warning-owners entry)
            (format stream "- Silent under: ~{=--dialect ~(~A~)=~^, ~}.~%"
                    (dialect-warning-owners entry)))
          (when (dialect-warning-under-lax-p entry)
            (format stream "- Printed under =--lax= too.~%"))
          (format stream "- =*AUTOLISP-WARN-OUT-OF-DIALECT*= nil ~:[does not silence~;silences~] the warning.~%~%"
                  (dialect-warning-silenceable-p entry))
          (format stream "*** How the dialects diverge~%~%~A~%~%"
                  (dialect-warning-dialects entry))
          (format stream "*** Why it matters~%~%~A~%~%"
                  (dialect-warning-rationale entry))
          (format stream "*** References~%~%")
          (dolist (reference (dialect-warning-references entry))
            (format stream "- ~A: ~A~%" (car reference) (cdr reference)))))))
  (values))
