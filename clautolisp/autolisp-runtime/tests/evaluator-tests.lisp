(in-package #:clautolisp.autolisp-runtime.tests)

(in-suite autolisp-runtime-suite)

;;; Phase 6: end-to-end smoke tests for the standalone evaluator entry
;;; points (run-autolisp-string / run-autolisp-file). The legacy
;;; autolisp-load-file path is tested elsewhere; here we only exercise
;;; the dialect-aware wrappers that the `clautolisp` CLI consumes.

(test run-autolisp-string-evaluates-strict-forms
  "run-autolisp-string evaluates a sequence of forms in a fresh session
and returns the value of the last form."
  (reset-autolisp-symbol-table)
  (let ((result (run-autolisp-string "(setq x 7) (setq y 5) (if 1 x y)")))
    (is (eql 7 result))))

(test run-autolisp-string-defaults-to-strict-dialect
  "When no dialect is given, run-autolisp-string installs the strict
profile in the active session."
  (reset-autolisp-symbol-table)
  (run-autolisp-string "(setq x 1)")
  (let* ((session (evaluation-context-session (default-evaluation-context)))
         (dialect (runtime-session-dialect session)))
    (is (eq :strict
            (clautolisp.autolisp-reader:autolisp-dialect-name dialect)))))

(test run-autolisp-string-honours-bricscad-dialect
  "Passing :dialect propagates the descriptor to the new session."
  (reset-autolisp-symbol-table)
  (let ((result (run-autolisp-string
                 "(setq x 1)"
                 :dialect (clautolisp.autolisp-reader:autolisp-dialect-bricscad-v26))))
    (is (eql 1 result))
    (let* ((session (evaluation-context-session (default-evaluation-context)))
           (dialect (runtime-session-dialect session)))
      (is (eq :bricscad-v26
              (clautolisp.autolisp-reader:autolisp-dialect-name dialect))))))

(test current-evaluation-dialect-falls-back-to-strict
  "current-evaluation-dialect returns the strict descriptor when no
session has been installed."
  (reset-autolisp-symbol-table)
  (let ((dialect (current-evaluation-dialect)))
    (is (eq :strict
            (clautolisp.autolisp-reader:autolisp-dialect-name dialect)))))

(test read-current-source-honours-the-live-dialect-variable
  "READ-CURRENT-SOURCE (the one interactive reader entry,
interactor-design-revision.issue D2) consults the dialect in force at each
call: after (setq *AUTOLISP-DIALECT* 'bricscad-v26) in a STRICT session, the
BricsCAD =\\U+XXXX= string escape reads as the code point."
  (reset-autolisp-symbol-table)
  (run-autolisp-string "(setq x 1)")          ; installs a strict session
  (let ((context (default-evaluation-context)))
    (flet ((first-string (text)
             (clautolisp.autolisp-runtime:autolisp-string-value
              (first (clautolisp.autolisp-runtime:read-current-source
                      text :context context))))
           (eval-in-context (text)
             (clautolisp.autolisp-runtime:autolisp-eval-progn
              (clautolisp.autolisp-runtime:read-runtime-from-string text)
              context)))
      ;; strict: \U+0041 is no escape — the backslash sequence stays verbatim
      (is (not (string= "A" (first-string "\"\\U+0041\""))))
      ;; switch the dialect LIVE, through the runtime variable
      (eval-in-context "(setq *AUTOLISP-DIALECT* 'bricscad-v26)")
      (is (string= "A" (first-string "\"\\U+0041\"")))
      ;; and back
      (eval-in-context "(setq *AUTOLISP-DIALECT* 'strict)")
      (is (not (string= "A" (first-string "\"\\U+0041\"")))))))

(test run-autolisp-file-loads-and-evaluates-from-disk
  "run-autolisp-file reads a file, evaluates each form, and returns the
value of the last expression."
  (reset-autolisp-symbol-table)
  (uiop:with-temporary-file (:stream stream :pathname path :type "lsp"
                             :direction :output)
    (write-string "(setq a 11) (setq b 4) (if 1 (setq c 3) nil)" stream)
    :close-stream
    (let ((result (run-autolisp-file path)))
      (is (eql 3 result)))))

;;; --- Lisp-1 / single-cell binding semantics ------------------------
;;;
;;; AutoLISP is Lisp-1 (autolisp-spec, chapter 7): SETQ and DEFUN
;;; share one per-symbol binding cell; the most recent assignment
;;; wins. These tests pin the contract so a future Lisp-2 regression
;;; would fail loudly.

(test lisp1-defun-overwrites-prior-setq-value
  "After (setq foo 42) (defun foo (x) ...), evaluating the bare symbol
foo returns the function object, not 42."
  (reset-autolisp-symbol-table)
  (run-autolisp-string "(setq foo 42) (defun foo (x) (+ 1 x))")
  (let* ((symbol (intern-autolisp-symbol "FOO"))
         (value (autolisp-symbol-value symbol)))
    (is (typep value 'clautolisp.autolisp-runtime:autolisp-usubr))))

(test lisp1-defun-then-call-after-setq-overwrite
  "After (defun bar ...) (setq bar 42), calling (bar 5) signals
:undefined-function — the function value was overwritten."
  (reset-autolisp-symbol-table)
  (let ((signalled-code nil))
    (handler-case
        (run-autolisp-string
         "(defun bar (x) (+ 1 x)) (setq bar 42) (bar 5)")
      (autolisp-runtime-error (condition)
        (setf signalled-code (autolisp-runtime-error-code condition))))
    (is (eq :undefined-function signalled-code))))

;;; --- Unbound-variable dialect contract ----------------------------
;;;
;;; Silent-NIL on bare reference to an unset symbol is strict across
;;; every named dialect (autolisp-spec ch. 3, "Unbound-Variable
;;; Reference"). The host language has no portable way to distinguish
;;; bound-to-nil from never-bound — `boundp` itself binds the tested
;;; symbol to nil — so any compliant dialect must silently NIL.
;;; clautolisp's :strict-error mode is a non-conforming diagnostic
;;; extension intended for static-analysis / unit-test harnesses; we
;;; pin both behaviours below.

(test unbound-variable-strict-dialect-returns-nil
  "Strict dialect: bare reference to an unset symbol returns nil."
  (reset-autolisp-symbol-table)
  (let ((result (run-autolisp-string "totally-unset-symbol-strict")))
    (is (null result))))

(test unbound-variable-bricscad-returns-nil
  "BricsCAD V26 dialect: bare reference to an unset symbol returns nil."
  (reset-autolisp-symbol-table)
  (let ((result
         (run-autolisp-string
          "totally-unset-symbol-lax"
          :dialect (clautolisp.autolisp-reader:autolisp-dialect-bricscad-v26))))
    (is (null result))))

(test unbound-variable-autocad-returns-nil
  "AutoCAD 2026 dialect: bare reference to an unset symbol returns nil."
  (reset-autolisp-symbol-table)
  (let ((result
         (run-autolisp-string
          "totally-unset-symbol-acad"
          :dialect (clautolisp.autolisp-reader:autolisp-dialect-autocad-2026))))
    (is (null result))))

(test unbound-variable-diagnostic-mode-signals
  "Custom dialect with :unbound-variable-mode :strict-error signals
:unbound-variable. Diagnostic-only mode; non-conforming."
  (reset-autolisp-symbol-table)
  (let* ((diagnostic-dialect
          (clautolisp.autolisp-reader:make-autolisp-dialect
           :name :strict
           :unbound-variable-mode :strict-error))
         (signalled-code nil))
    (handler-case
        (run-autolisp-string
         "totally-unset-symbol-diag"
         :dialect diagnostic-dialect)
      (autolisp-runtime-error (condition)
        (setf signalled-code (autolisp-runtime-error-code condition))))
    (is (eq :unbound-variable signalled-code))))

(test lisp1-variable-holding-subr-is-callable
  "(setq myfunc <some-subr>) followed by (myfunc ...) calls the stored
subroutine — single-cell rule (BricsCAD defect SR44723)."
  (reset-autolisp-symbol-table)
  (let ((result
         (run-autolisp-string
          "(setq myfunc add2) (myfunc 3 4)"
          :setup-fn
          (lambda (context)
            (declare (ignore context))
            (let ((adder (clautolisp.autolisp-runtime:make-autolisp-subr
                          "ADD2"
                          (lambda (a b) (+ a b)))))
              (clautolisp.autolisp-runtime:set-autolisp-symbol-function
               (intern-autolisp-symbol "ADD2") adder))))))
    (is (eql 7 result))))

(test t-symbol-self-evaluates
  "Bare T at the top level self-evaluates to T regardless of dialect.
Without this, (cond (... ) (T fallback)) would silently fall
through in any dialect whose unbound-variable mode is :silent-nil.
Discovered via greet.lsp's GUI flow on 2026-04-26."
  (reset-autolisp-symbol-table)
  (let ((result (run-autolisp-string "T")))
    (is (typep result 'clautolisp.autolisp-runtime:autolisp-symbol))
    (is (string= "T" (clautolisp.autolisp-runtime:autolisp-symbol-name result)))))

(defun install-list-subr-for-test (context)
  "Test helper: register a LIST subr in the bare runtime (which
doesn't load autolisp-builtins-core) so test snippets can use
`(list 'a 'b)' without hitting :undefined-function."
  (declare (ignore context))
  (let ((list-subr (clautolisp.autolisp-runtime:make-autolisp-subr
                    "LIST"
                    (lambda (&rest args) args))))
    (clautolisp.autolisp-runtime:set-autolisp-symbol-function
     (intern-autolisp-symbol "LIST") list-subr)))

(test function-of-lambda-via-parameter-resolves-to-lambda
  "Regression for issues/closed/function-value.issue. A parameter
bound to `(function (lambda …))' — i.e. an unevaluated lambda-form
list, per the spec's FUNCTION ≡ QUOTE equivalence — must be
callable in operator position. Before the fix, lookup-function
rejected any value that wasn't a SUBR or USUBR; the parameter's
binding was therefore invisible to call dispatch and a same-named
global function was invoked instead. (funny-fun 42 (function
(lambda (x) (list 'expected x)))) returned (GOOD-NAME 42) instead
of (EXPECTED 42)."
  (reset-autolisp-symbol-table)
  (let ((result
          (run-autolisp-string
           "(defun good-name (object) (list 'good-name object))
            (defun funny-fun (object good-name) (good-name object))
            (funny-fun 42 (function (lambda (object) (list 'expected object))))"
           :setup-fn #'install-list-subr-for-test)))
    (is (consp result))
    (is (eq (intern-autolisp-symbol "EXPECTED") (first result)))
    (is (= 42 (second result)))))

(test function-of-lambda-via-parameter-respects-inner-defun-shadow
  "Same regression, second half: when an inner DEFUN inside
`(/ object good-name)' locals shadows the global GOOD-NAME and a
parameter then carries a `(function (lambda …))', the lambda must
still win in operator position. Before the fix, the inner DEFUN's
GOOD-NAME was invoked instead, returning (IN-OBJECT …) rather
than (EXPECTED …)."
  (reset-autolisp-symbol-table)
  (let ((result
          (run-autolisp-string
           "(defun good-name (object) (list 'good-name object))
            (defun funny-fun (object good-name) (good-name object))
            (defun doit-in-object (/ object good-name)
              (setq object 33)
              (defun good-name (object) (list 'in-object object))
              (funny-fun object
                         (function (lambda (object) (list 'expected object)))))
            (doit-in-object)"
           :setup-fn #'install-list-subr-for-test)))
    (is (consp result))
    (is (eq (intern-autolisp-symbol "EXPECTED") (first result)))
    (is (= 33 (second result)))))

;;;; ----- M1 special operators: SET, TRACE, UNTRACE -----

;;; --- Variadic functions via `&REST' (issues/closed/variadic-functions.issue) ---
;;;
;;; The separator was first the bare `&REST'; since pjb's 2026-10-23 ruling it is
;;; `&REST' only, and `&REST' is an ordinary parameter name (tests below).

(defun %run-rest (source)
  "Run SOURCE under :clautolisp, where `&REST' is a native, silent extension, so the
&REST MECHANICS below can be exercised on their own. Since the section-7 rework
(clautolisp 2.5.324) --strict (the default run-autolisp-string dialect) defaults its
portability-warning mode to :error, so `&REST' under --strict now SIGNALS
:non-portable-construct rather than warning-and-running; the mechanics tests therefore
run under the dialect that owns the extension. The strict error itself is asserted by
`variadic-warning-strict-errors-for-rest'."
  (run-autolisp-string
   source :dialect (clautolisp.autolisp-reader:find-autolisp-dialect :clautolisp)))

(test defun-ampersand-rest-binds-list-of-extra-args
  "(defun foo (a &rest rest) ...) binds REST to the list of arguments
beyond the required formals. The test uses bare references (no
CONS / LIST builtins — autolisp-runtime tests run without
builtins-core loaded) and checks the value REST takes on at the
call site."
  (reset-autolisp-symbol-table)
  ;; REST captures (2 3 4) when there is one required formal.
  (is (equal '(2 3 4)
             (%run-rest
              "(defun foo (a &rest rest) rest) (foo 1 2 3 4)")))
  (reset-autolisp-symbol-table)
  ;; Zero-required case: REST collects everything.
  (is (equal '(10 20 30 40)
             (%run-rest
              "(defun zero (&rest args) args) (zero 10 20 30 40)"))))

(test defun-ampersand-rest-exact-arity-rest-is-nil
  "When the caller supplies EXACTLY the number of required arguments,
REST binds to NIL (the empty list) — mirrors the (princ) /
(princ x) shape the extension was designed to support."
  (reset-autolisp-symbol-table)
  (is (null (%run-rest
             "(defun bar (a &rest rest) rest) (bar 1)"))))

(test defun-ampersand-rest-combined-with-slash-locals
  "(/ locals*) still apply after the `&REST'-rest slot; locals are
initialised to NIL just like in a plain defun. The body sets the
local then returns REST so we can verify both slots survived
binding."
  (reset-autolisp-symbol-table)
  (is (equal '(3 4 5)
             (%run-rest
              "(defun bar (a b &rest rest / x) (setq x rest) x) (bar 1 2 3 4 5)"))))

(test defun-ampersand-arity-shortfall-signals
  "Fewer arguments than REQUIRED still signals :wrong-number-of-arguments
when `&REST' is present. The diagnostic detail (the `at least N' phrasing)
isn't inspected here — only the error code is part of the contract."
  (reset-autolisp-symbol-table)
  (let (signalled-code)
    (handler-case
        (%run-rest "(defun foo (a b &rest rest) a) (foo 1)")
      (autolisp-runtime-error (condition)
        (setf signalled-code (autolisp-runtime-error-code condition))))
    (is (eq :wrong-number-of-arguments signalled-code))))

(test defun-ampersand-zero-rest-symbols-signals
  "(defun foo (a &rest ) …) is malformed: nothing names the rest-parameter.
The diagnostic surfaces the first time FOO is called."
  (reset-autolisp-symbol-table)
  (let (signalled-code)
    (handler-case
        (%run-rest "(defun foo (a &rest ) a) (foo 1)")
      (autolisp-runtime-error (condition)
        (setf signalled-code (autolisp-runtime-error-code condition))))
    (is (eq :invalid-rest-parameter signalled-code))))

(test defun-ampersand-multiple-rest-symbols-signals
  "(defun foo (a &rest x y) …) — more than one symbol after `&REST' is
malformed (CL's `&body' / `&optional' are NOT mimicked here; the
extension is deliberately a single-symbol slot)."
  (reset-autolisp-symbol-table)
  (let (signalled-code)
    (handler-case
        (%run-rest "(defun foo (a &rest x y) a) (foo 1 2 3)")
      (autolisp-runtime-error (condition)
        (setf signalled-code (autolisp-runtime-error-code condition))))
    (is (eq :invalid-rest-parameter signalled-code))))

(test defun-ampersand-after-slash-signals
  "(defun foo (a / locals &rest x) …) — `&REST' must precede `/' (otherwise
it would be naming a local). The check fires when FOO is called."
  (reset-autolisp-symbol-table)
  (let (signalled-code)
    (handler-case
        (%run-rest "(defun foo (a / locals &rest x) a) (foo 1)")
      (autolisp-runtime-error (condition)
        (setf signalled-code (autolisp-runtime-error-code condition))))
    (is (eq :invalid-rest-parameter signalled-code))))

(test lambda-ampersand-rest-binds-list-of-extra-args
  "The same `&REST'-rest extension fires in anonymous LAMBDAs, mirroring
the defun path through the shared usubr machinery."
  (reset-autolisp-symbol-table)
  (is (equal '(2 3 4)
             (%run-rest
              "((lambda (a &rest rest) rest) 1 2 3 4)"))))

(test defun-and-rest-spelling-is-case-insensitive
  "BricsCAD V26 uses `&REST' (the Common Lisp spelling); clautolisp
recognises it in any case."
  (reset-autolisp-symbol-table)
  (is (equal '(2 3 4)
             (%run-rest
              "(defun foo (a &rest args) args) (foo 1 2 3 4)")))
  (reset-autolisp-symbol-table)
  ;; Case-insensitive: `&REST', `&Rest', `&rest' all match. We use
  ;; integers in the trailing args because EQUAL of AutoLISP-symbol
  ;; objects against CL-symbol literals returns NIL even when the
  ;; printed names line up — integers compare numerically and let
  ;; this test stay focused on the lambda-list-parser behavior.
  (is (equal '(10 20 30)
             (%run-rest
              "(defun foo (a &Rest tail) tail) (foo 7 10 20 30)"))))

;;; --- A bare `&' is an ordinary symbol (pjb, 2026-10-23) ---

(test bare-ampersand-is-an-ordinary-parameter-name
  "`&' was clautolisp's own proposal for the rest separator; BricsCAD has
`&REST' and rejects `&', AutoCAD wants neither. So `&' is no separator:
in a lambda list it is an ordinary parameter, bound positionally."
  (reset-autolisp-symbol-table)
  (is (eql 2 (run-autolisp-string "(defun f (a & r) &) (f 1 2 3)")))
  (reset-autolisp-symbol-table)
  (is (eql 3 (run-autolisp-string "((lambda (a & r) r) 1 2 3)")))
  ;; and therefore a call with more arguments than parameters is an error
  (reset-autolisp-symbol-table)
  (let (signalled-code)
    (handler-case
        (run-autolisp-string "(defun f (a & r) r) (f 1 2 3 4)")
      (autolisp-runtime-error (condition)
        (setf signalled-code (autolisp-runtime-error-code condition))))
    (is (eq :wrong-number-of-arguments signalled-code))))

(test bare-ampersand-draws-no-dialect-warning
  "An ordinary parameter is portable: no [lambda-list-extension] for `&'
under any dialect."
  (dolist (dialect '(:strict :autocad-2026 :bricscad-v26 :clautolisp :lax))
    (reset-autolisp-symbol-table)
    (multiple-value-bind (result diag)
        (%run-under-dialect dialect "(defun f (a & r) r) (f 1 2 3)")
      (declare (ignore result))
      (is (null (search "lambda-list-extension" diag))
          "`&' warned under ~S: ~S" dialect diag))))

;;; --- Dialect-aware warning for the variadic separator ---

(defun %run-under-dialect (dialect-name source)
  "Run SOURCE under the dialect named DIALECT-NAME, capturing
*error-output*. Returns (values RESULT DIAGNOSTIC-STRING).
RUN-AUTOLISP-STRING ignores the default context and builds a
fresh session from its `:dialect' keyword, so we pass the
descriptor through that path rather than mutating an existing
session."
  (let ((*error-output* (make-string-output-stream))
        (dialect (clautolisp.autolisp-reader:find-autolisp-dialect
                  dialect-name)))
    (values (run-autolisp-string source :dialect dialect)
            (get-output-stream-string *error-output*))))

(test variadic-warning-silent-under-clautolisp-dialect
  "Under --dialect clautolisp, `&REST' is accepted silently: it is the
spec extension clautolisp provides."
  (reset-autolisp-symbol-table)
  (multiple-value-bind (result diag)
      (%run-under-dialect :clautolisp
                          "(defun g (a &rest r) r)
                           (g 1 2 3)")
    (declare (ignore result))
    (is (null (search "lambda-list-extension" diag))
        "Expected no warning under :clautolisp; got: ~S" diag)))

(test variadic-warning-bricscad-silent-for-rest
  "Under --dialect bricscad-v26: `&REST' is silent (BricsCAD's native
undocumented spelling)."
  (reset-autolisp-symbol-table)
  (multiple-value-bind (result diag)
      (%run-under-dialect :bricscad-v26
                          "(defun g (a &rest r) r) (g 1 2 3)")
    (declare (ignore result))
    (is (null (search "lambda-list-extension" diag))
        "&REST should be silent under :bricscad-v26; got: ~S" diag)))

(test variadic-warning-strict-errors-for-rest
  "Under --dialect strict, `&REST' is now an ERROR, not a warning: portable AutoLISP
has no rest parameter, and --strict's default portability-warning mode is :error since
the section-7 rework (pjb 2026-12-26) -- a divergent/foreign construct signals
:non-portable-construct and does not run, so code that runs clean under --strict is
portable. (The warning rendering is covered by the --autocad sibling below.)"
  (reset-autolisp-symbol-table)
  (let ((signalled-code nil)
        (*error-output* (make-string-output-stream)))
    (handler-case
        (run-autolisp-string "(defun g (a &rest r) r)"
                             :dialect (clautolisp.autolisp-reader:find-autolisp-dialect
                                       :strict))
      (autolisp-runtime-error (condition)
        (setf signalled-code (autolisp-runtime-error-code condition))))
    (is (eq :non-portable-construct signalled-code)
        "Expected :non-portable-construct under --strict; got: ~S" signalled-code)))

(test variadic-warning-silent-under-lax-dialect
  "Under --dialect lax, NOTHING warns — `--lax' is the catch-all
`accept every vendor's extensions without complaining' mode, by
spec parallel with how the encoding-diagnostic gate already
silences itself under :lax (`%enc-dialect-is-lax-p'). `&REST' is
accepted silently."
  (reset-autolisp-symbol-table)
  (multiple-value-bind (result diag)
      (%run-under-dialect :lax
                          "(defun g (a &rest r) r)
                           (g 1 2 3)")
    (declare (ignore result))
    (is (null (search "lambda-list-extension" diag))
        "Expected no warning under :lax; got: ~S" diag)))

(test variadic-warning-autocad-warns-for-both-spellings
  "Under --dialect autocad-2026, same behavior as strict: both
spellings warn, because neither is part of the Autodesk public
AutoLISP reference."
  (reset-autolisp-symbol-table)
  (multiple-value-bind (result diag)
      (%run-under-dialect :autocad-2026
                          "(defun g (a &rest r) r)")
    (declare (ignore result))
    (is (search "`&REST'" diag)
        "&REST should warn under :autocad-2026; got: ~S" diag)))

;;; --- Dialect portability warnings: dedup + escalation (ch.25) ---
;;;
;;; The &rest lambda-list extension is the first concrete consumer of
;;; the autolisp-spec ch.25 "Dialect Portability Warnings" mechanism.
;;; These tests pin the three properties that the ch.25 model adds on
;;; top of the plain dialect-gated emit: once-per-occurrence dedup,
;;; evaluation-tied firing (guarded code stays silent), and the
;;; optional warning->error escalation knob.

(defun %count-substrings (needle haystack)
  "Number of non-overlapping occurrences of NEEDLE in HAYSTACK."
  (loop with n = 0 with start = 0
        for pos = (search needle haystack :start2 start)
        while pos
        do (incf n) (setf start (+ pos (length needle)))
        finally (return n)))

(test portability-warning-loop-warns-once-per-occurrence
  "autolisp-spec ch.25 once-per-occurrence: the SAME defun re-evaluated
in a loop warns exactly once, not once per iteration — the dedup key is
the source occurrence (the lambda-list cons identity). Run under :autocad
(a :warn dialect where &rest is a foreign extension that warns-and-runs):
--strict now defaults to :error (section-7 rework) and would signal on the
first occurrence, which the dedup test cannot observe."
  (reset-autolisp-symbol-table)
  (multiple-value-bind (result diag)
      (%run-under-dialect :autocad
                          "(repeat 3 (defun loopf (a &rest r) r))")
    (declare (ignore result))
    (is (= 1 (%count-substrings "[lambda-list-extension]" diag))
        "Expected exactly one warning across 3 iterations; got: ~S" diag)))

(test portability-warning-distinct-occurrences-warn-separately
  "autolisp-spec ch.25: two DIFFERENT defuns each using &rest warn
independently — the dedup key is the occurrence, not the construct class.
Under :autocad (a :warn dialect); see the loop test for why not :strict."
  (reset-autolisp-symbol-table)
  (multiple-value-bind (result diag)
      (%run-under-dialect :autocad
                          "(defun occa (a &rest r) r)
                           (defun occb (a &rest r) r)")
    (declare (ignore result))
    (is (= 2 (%count-substrings "[lambda-list-extension]" diag))
        "Expected two independent warnings; got: ~S" diag)))

(test portability-warning-guarded-occurrence-is-silent
  "autolisp-spec ch.25 evaluation-tied: a defun guarded behind a false
branch is never evaluated and therefore never warns."
  (reset-autolisp-symbol-table)
  (multiple-value-bind (result diag)
      (%run-under-dialect :strict
                          "(if nil (defun guardedf (a &rest r) r))")
    (declare (ignore result))
    (is (null (search "lambda-list-extension" diag))
        "A never-evaluated defun must not warn; got: ~S" diag)))

(test portability-warning-escalation-signals-error
  "autolisp-spec ch.25 escalation knob: with :portability-warning-mode
:error the advisory becomes an AutoLISP runtime error
(:non-portable-construct), changing program outcome. Off by default."
  (reset-autolisp-symbol-table)
  (let* ((escalating
          (clautolisp.autolisp-reader:make-autolisp-dialect
           :name :strict
           :portability-warning-mode :error))
         (signalled-code nil)
         (*error-output* (make-string-output-stream)))
    (handler-case
        (run-autolisp-string "(defun escf (a &rest r) r)"
                             :dialect escalating)
      (autolisp-runtime-error (condition)
        (setf signalled-code (autolisp-runtime-error-code condition))))
    (is (eq :non-portable-construct signalled-code)
        "Expected :non-portable-construct under escalation; got: ~S"
        signalled-code)))

(test portability-warning-default-mode-does-not-error
  "A dialect whose default portability-warning mode is :warn (every dialect but
--strict since the section-7 rework) keeps &rest advisory — the defun still defines
and the program runs (no error signalled), only a warning is printed. --autocad is
such a dialect; --strict now defaults to :error (see
`variadic-warning-strict-errors-for-rest')."
  (reset-autolisp-symbol-table)
  (let ((*error-output* (make-string-output-stream)))
    (is (equal '(2 3)
               (run-autolisp-string
                "(defun okf (a &rest r) r) (okf 1 2 3)"
                :dialect (clautolisp.autolisp-reader:find-autolisp-dialect
                          :autocad))))))

(test portability-warning-mode-override-via-autolisp-variable
  "section 7 / pjb 2026-12-26: the AutoLISP variable
*AUTOLISP-PORTABILITY-WARNING-MODE* OVERRIDES the dialect's own mode slot, so a
program can turn the advisory into an error dynamically, over any dialect default.
Here strict still defaults to :warn (the error-default flip is a later slice), so the
override is what escalates &rest to an error."
  (reset-autolisp-symbol-table)
  ;; with no override the resolver returns the dialect's own slot (:warn for autocad)
  (is (eq :warn (clautolisp.autolisp-runtime::current-portability-warning-mode
                 (clautolisp.autolisp-reader:find-autolisp-dialect :autocad))))
  (let ((signalled-code nil)
        (*error-output* (make-string-output-stream)))
    (handler-case
        (run-autolisp-string
         "(setq *AUTOLISP-PORTABILITY-WARNING-MODE* \"error\")
          (defun ovf (a &rest r) r)"
         :dialect (clautolisp.autolisp-reader:find-autolisp-dialect :strict))
      (autolisp-runtime-error (condition)
        (setf signalled-code (autolisp-runtime-error-code condition))))
    (is (eq :non-portable-construct signalled-code)
        "Expected the override to escalate &rest to an error; got: ~S"
        signalled-code)))

(test portability-warning-mode-override-bound-nil-is-disable
  "section-7 slice 3b / pjb 2026-12-26: a BOUND nil value of
*AUTOLISP-PORTABILITY-WARNING-MODE* means :disable -- it turns the portability
diagnostics off, the replacement for the retired *AUTOLISP-WARN-OUT-OF-DIALECT*. So
under --strict (whose default mode is :error) a bound nil keeps &rest from escalating
AND from warning: the program runs and nothing is printed."
  (reset-autolisp-symbol-table)
  (let ((*error-output* (make-string-output-stream)))
    (let ((result (run-autolisp-string
                   "(setq *AUTOLISP-PORTABILITY-WARNING-MODE* nil)
                    (defun okov (a &rest r) r) (okov 1 2 3)"
                   :dialect (clautolisp.autolisp-reader:find-autolisp-dialect
                             :strict)))
          (printed (get-output-stream-string *error-output*)))
      (is (equal '(2 3) result))
      (is (not (search "lambda-list-extension" printed))
          "bound nil (:disable) must silence the notice; got: ~S" printed))))

(test portability-warning-mode-override-disable-value-silences-under-strict
  "The explicit \"disable\" value does the same as a bound nil: under --strict the
&rest extension neither errors nor warns."
  (reset-autolisp-symbol-table)
  ;; unset baseline: no override, so strict's own slot (:error) stands
  (is (eq :error (clautolisp.autolisp-runtime::current-portability-warning-mode
                  (clautolisp.autolisp-reader:find-autolisp-dialect :strict))))
  (let ((*error-output* (make-string-output-stream)))
    (let ((result (run-autolisp-string
                   "(setq *AUTOLISP-PORTABILITY-WARNING-MODE* \"disable\")
                    (defun okov2 (a &rest r) r) (okov2 1 2 3)"
                   :dialect (clautolisp.autolisp-reader:find-autolisp-dialect
                             :strict)))
          (printed (get-output-stream-string *error-output*)))
      (is (equal '(2 3) result))
      (is (not (search "lambda-list-extension" printed))
          "\"disable\" must silence the notice; got: ~S" printed))))

(test eval-set-form-with-quoted-symbol
  "(set 'foo 99) binds FOO to 99 and returns 99 — the canonical
SET shape (Autodesk reference)."
  (reset-autolisp-symbol-table)
  (let ((result (run-autolisp-string "(set 'foo 99) foo")))
    (is (eql 99 result))))

(test eval-set-form-evaluates-place
  "(setq name 'target) (set name 42) binds the runtime symbol
named by NAME's value — the distinguishing feature vs SETQ,
which never evaluates its place."
  (reset-autolisp-symbol-table)
  (let ((result (run-autolisp-string "(setq name 'target) (set name 42) target")))
    (is (eql 42 result))))

(test eval-set-form-wrong-arg-count-signals
  "(set 'foo) with one argument raises :wrong-number-of-arguments."
  (reset-autolisp-symbol-table)
  (let (signalled-code)
    (handler-case
        (run-autolisp-string "(set 'foo)")
      (autolisp-runtime-error (condition)
        (setf signalled-code (autolisp-runtime-error-code condition))))
    (is (eq :wrong-number-of-arguments signalled-code))))

(test eval-set-form-place-must-evaluate-to-symbol
  "(set 5 99) — place evaluates to an integer, not a symbol —
raises :invalid-set-place."
  (reset-autolisp-symbol-table)
  (let (signalled-code)
    (handler-case
        (run-autolisp-string "(set 5 99)")
      (autolisp-runtime-error (condition)
        (setf signalled-code (autolisp-runtime-error-code condition))))
    (is (eq :invalid-set-place signalled-code))))

(test eval-trace-form-adds-name-to-set
  "(trace foo) inserts FOO into *autolisp-traced-symbols* and
returns the FOO symbol (the SETQ current-value idiom)."
  (reset-autolisp-symbol-table)
  (let ((clautolisp.autolisp-runtime:*autolisp-traced-symbols*
          (make-hash-table :test 'equal)))
    (let ((result (run-autolisp-string "(defun foo () 1) (trace foo)")))
      (is (typep result 'clautolisp.autolisp-runtime:autolisp-symbol))
      (is (string= "FOO" (autolisp-symbol-name result)))
      (is (gethash "FOO"
                   clautolisp.autolisp-runtime:*autolisp-traced-symbols*)))))

(test eval-untrace-form-removes-one-name
  "(untrace foo) removes FOO from *autolisp-traced-symbols* and
leaves other entries alone."
  (reset-autolisp-symbol-table)
  (let ((clautolisp.autolisp-runtime:*autolisp-traced-symbols*
          (make-hash-table :test 'equal)))
    (setf (gethash "FOO" clautolisp.autolisp-runtime:*autolisp-traced-symbols*) t)
    (setf (gethash "BAR" clautolisp.autolisp-runtime:*autolisp-traced-symbols*) t)
    (run-autolisp-string "(defun foo () 1) (defun bar () 2) (untrace foo)")
    (is (not (gethash "FOO" clautolisp.autolisp-runtime:*autolisp-traced-symbols*)))
    (is (gethash "BAR" clautolisp.autolisp-runtime:*autolisp-traced-symbols*))))

(test eval-untrace-no-args-clears-all
  "(untrace) with no arguments is the clautolisp clear-all
extension — empties the entire trace set."
  (reset-autolisp-symbol-table)
  (let ((clautolisp.autolisp-runtime:*autolisp-traced-symbols*
          (make-hash-table :test 'equal)))
    (setf (gethash "FOO" clautolisp.autolisp-runtime:*autolisp-traced-symbols*) t)
    (setf (gethash "BAR" clautolisp.autolisp-runtime:*autolisp-traced-symbols*) t)
    (run-autolisp-string "(untrace)")
    (is (zerop (hash-table-count
                clautolisp.autolisp-runtime:*autolisp-traced-symbols*)))))

(test trace-emits-enter-exit-lines-on-traced-call
  "After (trace id), calling (id 5) emits two trace lines on the
trace stream — `-> (ID 5)` and `<- ID => 5` — driven by the
per-symbol filter without touching *autolisp-trace-p*. Uses the
identity function so no core builtins are required (the
autolisp-runtime test image doesn't load autolisp-builtins-core)."
  (reset-autolisp-symbol-table)
  (let* ((captured (make-string-output-stream))
         (clautolisp.autolisp-runtime:*autolisp-trace-p* nil)
         (clautolisp.autolisp-runtime:*autolisp-trace-stream* captured)
         (clautolisp.autolisp-runtime:*autolisp-traced-symbols*
           (make-hash-table :test 'equal)))
    (run-autolisp-string "(defun id (x) x) (trace id) (id 5)")
    (let ((text (get-output-stream-string captured)))
      (is (search "-> (ID 5)" text))
      (is (search "<- ID => 5" text)))))

(test untrace-stops-emitting-trace-lines
  "After (trace id) then (untrace id), a subsequent (id 7) must
NOT add new lines to the trace stream. Single run-autolisp-string
call so the defun + the post-untrace use share one session (each
run-autolisp-string spins up a fresh session by design). Marker
text after the second call lets us split before/after the untrace
without two separate captures."
  (reset-autolisp-symbol-table)
  (let* ((captured (make-string-output-stream))
         (clautolisp.autolisp-runtime:*autolisp-trace-p* nil)
         (clautolisp.autolisp-runtime:*autolisp-trace-stream* captured)
         (clautolisp.autolisp-runtime:*autolisp-traced-symbols*
           (make-hash-table :test 'equal)))
    (run-autolisp-string
     "(defun id (x) x) (trace id) (id 5) (untrace id) (id 7)")
    (let* ((text (get-output-stream-string captured)))
      (is (search "(ID 5)" text))
      (is (not (search "(ID 7)" text))))))

;;; --- source-aware-defun-documentation: doc-update rules -----------

(defun %doc (name)
  "Helper for the doc-rule tests: look up the doc tag attached to
the innermost binding of NAME (uppercased string). Returns nil,
(:function \"S\"), or (:variable \"S\")."
  (lookup-documentation (intern-autolisp-symbol name)))

(test doc-rule-defun-with-block-installs-function-doc
  (reset-autolisp-symbol-table)
  (run-autolisp-string ";| hello |;
(defun foo () 1)")
  (is (equal '(:function " hello ") (%doc "FOO"))))

(test doc-rule-defun-without-block-clears-existing-doc
  ;; DEFUN is an authoritative redeclaration: absent block → nil.
  (reset-autolisp-symbol-table)
  (run-autolisp-string ";| first |;
(defun foo () 1)
(defun foo () 2)")
  (is (null (%doc "FOO"))))

(test doc-rule-setq-with-block-installs-variable-doc
  (reset-autolisp-symbol-table)
  (run-autolisp-string ";| counter |;
(setq counter 0)")
  (is (equal '(:variable " counter ") (%doc "COUNTER"))))

(test doc-rule-bare-setq-preserves-variable-doc
  ;; A bare (setq x ...) after a documented (setq x ...) leaves the
  ;; doc alone — plain mutation does not erase a variable's doc.
  (reset-autolisp-symbol-table)
  (run-autolisp-string ";| counter |;
(setq counter 0)
(setq counter 1)
(setq counter 2)")
  (is (equal '(:variable " counter ") (%doc "COUNTER"))))

(test doc-rule-bare-setq-clears-function-doc
  ;; A bare (setq x ...) after a documented (defun x ...) clears
  ;; the function-doc — it no longer describes what is bound.
  (reset-autolisp-symbol-table)
  (run-autolisp-string ";| handler |;
(defun handler () nil)
(setq handler 42)")
  (is (null (%doc "HANDLER"))))

(test doc-rule-multi-pair-setq-only-first-pair-sees-block
  ;; The parse-tree's preceding-doc belongs to the form, not to
  ;; each pair: only the first name receives the doc; subsequent
  ;; pairs apply the no-block rule independently.
  (reset-autolisp-symbol-table)
  (run-autolisp-string ";| pair |;
(setq a 1 b 2 c 3)")
  (is (equal '(:variable " pair ") (%doc "A")))
  (is (null (%doc "B")))
  (is (null (%doc "C"))))

(test doc-rule-locally-rebound-name-shadows-outer-doc
  ;; The shadowing example from the issue: an inner (defun foo …)
  ;; inside (defun foo (/ foo) …) writes its doc to the LOCAL
  ;; binding cell, not the global one; the global doc survives
  ;; the call. The "inner doc visible inside the body" half of
  ;; the contract is exercised end-to-end via the
  ;; CLAUTOLISP-DOCUMENTATION builtin in autolisp-test; here at
  ;; the runtime layer the meaningful invariant is the after-call
  ;; state — the global cell is untouched.
  (reset-autolisp-symbol-table)
  (run-autolisp-string ";| global doc |;
(defun foo (/ foo)
  ;| inner doc |;
  (defun foo () 1)
  (foo))
(foo)")
  (is (equal '(:function " global doc ") (%doc "FOO"))))

(test doc-rule-second-block-clobbers-first-at-read-time
  ;; Two ;|…|; blocks before one defun: the second wins (the
  ;; parser's pending-doc slot is overwritten by each block).
  (reset-autolisp-symbol-table)
  (run-autolisp-string ";| first |;
;| second |;
(defun foo () 1)")
  (is (equal '(:function " second ") (%doc "FOO"))))

;;;; ----- COMMAND / COMMAND-S special forms -------------------------
;;;; (deferred-command-special-form issue). The runtime evaluates the
;;;; arguments, normalizes each value to a command-line token string,
;;;; and routes the sequence through *HOST-COMMAND-FUNCTION*. These
;;;; tests replace that hook with a recorder — no host system needed.

(defun call-with-command-recorder (thunk)
  "Run THUNK with the COMMAND routing hook replaced by a recorder and
a non-nil dummy default host. Returns (values result routed-calls)
where ROUTED-CALLS is the list of token lists, oldest first."
  (let ((calls '()))
    (let ((clautolisp.autolisp-runtime:*host-command-function*
            (lambda (host tokens)
              (declare (ignore host))
              (push tokens calls)
              nil))
          (clautolisp.autolisp-runtime:*default-runtime-host*
            :fake-command-host))
      (values (funcall thunk) (reverse calls)))))

(test command-routes-normalized-tokens-and-returns-nil
  "(command \"._LINE\" pt1 pt2 \"\") evaluates its arguments, formats
points as comma-separated coordinates, keeps strings verbatim
(including the \"\" RETURN token), and returns nil."
  (reset-autolisp-symbol-table)
  (multiple-value-bind (result calls)
      (call-with-command-recorder
       (lambda ()
         (run-autolisp-string
          "(setq p1 '(0.0 0.0 0.0))
           (command \"._LINE\" p1 '(10.0 10.0 0.0) \"\")")))
    (is (null result))
    (is (equal '(("._LINE" "0.0,0.0,0.0" "10.0,10.0,0.0" ""))
               calls))))

(test command-formats-integers-reals-2d-points-and-pause
  "Integer tokens print in decimal, reals in AutoLISP princ spelling,
2D points as X,Y; the one-backslash PAUSE string passes through."
  (reset-autolisp-symbol-table)
  (multiple-value-bind (result calls)
      (call-with-command-recorder
       (lambda ()
         (run-autolisp-string
          "(command \"._CIRCLE\" '(1 2) 5.5 42 \"\\\\\")")))
    (is (null result))
    (is (equal '(("._CIRCLE" "1,2" "5.5" "42" "\\"))
               calls))))

(test command-with-no-arguments-routes-empty-sequence
  "(command) — the vendor-documented cancel — routes an empty token
sequence to the host."
  (reset-autolisp-symbol-table)
  (multiple-value-bind (result calls)
      (call-with-command-recorder
       (lambda () (run-autolisp-string "(command)")))
    (is (null result))
    (is (equal '(()) calls))))

(test command-s-shares-routing-and-returns-nil
  "(command-s ...) shares COMMAND's token routing (the in-process
engine is already synchronous) and returns nil."
  (reset-autolisp-symbol-table)
  (multiple-value-bind (result calls)
      (call-with-command-recorder
       (lambda () (run-autolisp-string "(command-s \"._REGEN\")")))
    (is (null result))
    (is (equal '(("._REGEN")) calls))))

(test command-rejects-values-without-command-input-reading
  "A non-point nested list has no command-line spelling —
:invalid-command-argument. (A NIL argument is NOT rejected: since the
2026-12-14 re-measurement it is the \"\" RETURN token — see
COMMAND-TRAILING-NIL-ARGUMENT-IS-THE-RETURN-TOKEN below.)"
  (reset-autolisp-symbol-table)
  (dolist (source '("(command '(\"a\" \"b\"))"))
    (let ((signalled-code nil))
      (handler-case
          (call-with-command-recorder
           (lambda () (run-autolisp-string source)))
        (autolisp-runtime-error (condition)
          (setf signalled-code (autolisp-runtime-error-code condition))))
      (is (eq :invalid-command-argument signalled-code)
          "~A should signal :invalid-command-argument, got ~S"
          source signalled-code))))

(test command-trailing-nil-argument-is-the-return-token
  "A NIL COMMAND argument normalizes to the empty-string RETURN token,
not an error. Re-measured on BricsCAD V25.2.05 and AutoCAD 2022 en_US
(pjb, 2026-12-14): (command \"._LINE\" p1 p2 nil) behaves exactly like
(command \"._LINE\" p1 p2 \"\") — a plain Enter — uniform across dialects
(see COMMAND-TOKEN-FROM-VALUE)."
  (reset-autolisp-symbol-table)
  (multiple-value-bind (result calls)
      (call-with-command-recorder
       (lambda ()
         (run-autolisp-string
          "(command \"._LINE\" '(0.0 0.0 0.0) '(10.0 10.0 0.0) nil)")))
    (is (null result))
    (is (equal '(("._LINE" "0.0,0.0,0.0" "10.0,10.0,0.0" ""))
               calls))))

(test command-without-host-signals-host-not-supported
  "With no HAL backend attached (and no routing hook installed),
COMMAND fails loudly with :host-not-supported."
  (reset-autolisp-symbol-table)
  (let ((clautolisp.autolisp-runtime:*host-command-function* nil)
        (clautolisp.autolisp-runtime:*default-runtime-host* nil)
        (signalled-code nil))
    (handler-case
        (run-autolisp-string "(command \"._LINE\")")
      (autolisp-runtime-error (condition)
        (setf signalled-code (autolisp-runtime-error-code condition))))
    (is (eq :host-not-supported signalled-code))))

;;; --- LET: the BricsCAD V26 undocumented extension ------------------
;;;
;;; issues/open/bricscad-undocumented-clisms.issue, "Harvest RESULTS
;;; (2026-08-07, real BricsCAD V26 / macOS runner)". LET is the one
;;; genuine, implementable BricsCAD extension the harvest confirmed:
;;; CL-style PARALLEL binding, with an implicit-progn body. LET* was
;;; refuted ("no function definition <LET*>") and is intentionally NOT
;;; provided. These tests pin the semantics + the
;;; [ext-bricscad-undocumented] dialect-warning gate.

(defun install-list-and-plus-subrs-for-test (context)
  "Test helper: register LIST and `+' subrs in the bare runtime (which
does not load autolisp-builtins-core) so LET snippets can mirror the
harvest transcript — (list x y) and (+ x y) — without hitting
:undefined-function."
  (declare (ignore context))
  (flet ((reg (name fn)
           (clautolisp.autolisp-runtime:set-autolisp-symbol-function
            (intern-autolisp-symbol name)
            (clautolisp.autolisp-runtime:make-autolisp-subr name fn))))
    (reg "LIST" (lambda (&rest args) args))
    (reg "+" (lambda (&rest args) (apply #'+ args)))))

(defun %run-let-silently (source)
  "Run SOURCE under the :clautolisp dialect (LET silent there) with the
LIST/`+' subrs installed, swallowing *error-output*. Returns the value
of the last form."
  (let ((*error-output* (make-string-output-stream)))
    (run-autolisp-string
     source
     :dialect (clautolisp.autolisp-reader:find-autolisp-dialect :clautolisp)
     :setup-fn #'install-list-and-plus-subrs-for-test)))

(test let-parallel-binding-matches-bricscad-harvest
  "The exact 2026-08-07 harvest case: (setq x 10)(let ((x 1)(y x))
(list x y)) => (1 10). PARALLEL binding — the y init-form sees the
OUTER x (=10), NOT the let's x (=1); had binding been sequential (a
let*) y would be 1 and the result (1 1)."
  (reset-autolisp-symbol-table)
  (is (equal '(1 10)
             (%run-let-silently
              "(setq x 10) (let ((x 1) (y x)) (list x y))"))))

(test let-sum-matches-bricscad-harvest
  "The harvest LET-SUM=3: (let ((x 1)(y 2)) (+ x y)) => 3."
  (reset-autolisp-symbol-table)
  (is (eql 3 (%run-let-silently "(let ((x 1) (y 2)) (+ x y))"))))

(test let-body-is-implicit-progn-returning-last
  "The LET body is an implicit progn: every form runs in order and the
value of the LAST is returned. No builtins needed — SETQ is a special
form and the bare variable reference returns the binding."
  (reset-autolisp-symbol-table)
  (is (eql 3 (%run-let-silently "(let ((x 1)) (setq x 2) (setq x 3) x)"))))

(test let-empty-body-returns-nil
  "A LET with no body forms returns nil (the implicit-progn of nothing)."
  (reset-autolisp-symbol-table)
  (is (null (%run-let-silently "(let ((x 1)))"))))

(test let-bare-symbol-binding-defaults-to-nil
  "A bare-symbol binding (no init-form) binds the variable to nil, like
Common Lisp's (let (x) ...)."
  (reset-autolisp-symbol-table)
  (is (null (%run-let-silently "(let (x) x)")))
  (reset-autolisp-symbol-table)
  (is (eql 5 (%run-let-silently "(let ((x 5)) x)"))))

(test let-shadow-is-torn-down-after-body
  "A LET binding shadows the surrounding binding only for the extent of
the body: mutating the LET-bound X inside does not leak out. After the
LET, X resolves to its outer value 99."
  (reset-autolisp-symbol-table)
  (is (eql 99 (%run-let-silently "(setq x 99) (let ((x 1)) (setq x 2)) x"))))

(test let-shadow-interacts-with-slash-locals
  "LET nested inside a defun's `/'-locals: the LET shadows the local Y
for its body, and the shadow is torn down on exit so the enclosing
local's value (5) is what the function returns."
  (reset-autolisp-symbol-table)
  (is (eql 5 (%run-let-silently
              "(defun f (/ y) (setq y 5) (let ((y 1)) (setq y 2)) y) (f)"))))

(test let-malformed-binding-signals
  "A binding that is neither a symbol nor a (symbol init-form) list is
rejected with :invalid-let-binding."
  (reset-autolisp-symbol-table)
  (let ((signalled-code nil)
        (*error-output* (make-string-output-stream)))
    (handler-case
        (run-autolisp-string
         "(let ((5 1)) 5)"
         :dialect (clautolisp.autolisp-reader:find-autolisp-dialect :clautolisp))
      (autolisp-runtime-error (condition)
        (setf signalled-code (autolisp-runtime-error-code condition))))
    (is (eq :invalid-let-binding signalled-code))))

;;; --- LET dialect-warning gate [ext-bricscad-undocumented] ----------

(test let-warning-silent-under-bricscad-dialect
  "Under --dialect bricscad-v26, LET is native — no warning."
  (reset-autolisp-symbol-table)
  (multiple-value-bind (result diag)
      (%run-under-dialect :bricscad-v26 "(let ((x 1)) x)")
    (declare (ignore result))
    (is (null (search "ext-bricscad-undocumented" diag))
        "LET must be silent under :bricscad-v26; got: ~S" diag)))

(test let-warning-silent-under-clautolisp-dialect
  "Under --dialect clautolisp, LET is a blessed extension — no warning."
  (reset-autolisp-symbol-table)
  (multiple-value-bind (result diag)
      (%run-under-dialect :clautolisp "(let ((x 1)) x)")
    (declare (ignore result))
    (is (null (search "ext-bricscad-undocumented" diag))
        "LET must be silent under :clautolisp; got: ~S" diag)))

(test let-warning-silent-under-lax-dialect
  "Under --dialect lax (accept every vendor extension quietly), LET is
silent."
  (reset-autolisp-symbol-table)
  (multiple-value-bind (result diag)
      (%run-under-dialect :lax "(let ((x 1)) x)")
    (declare (ignore result))
    (is (null (search "ext-bricscad-undocumented" diag))
        "LET must be silent under :lax; got: ~S" diag)))

(test let-errors-under-strict-dialect
  "Under --dialect strict, LET is now an ERROR, not a warning -- portable AutoLISP has
no LET, and --strict's default portability-warning mode is :error since the section-7
rework (pjb 2026-12-26): a foreign extension signals :non-portable-construct and does
not run. (The warning rendering under a :warn dialect is covered by
`let-warning-fires-under-autocad-dialect'.)"
  (reset-autolisp-symbol-table)
  (let ((signalled-code nil)
        (*error-output* (make-string-output-stream)))
    (handler-case
        (run-autolisp-string "(let ((x 1)) x)"
                             :dialect (clautolisp.autolisp-reader:find-autolisp-dialect
                                       :strict))
      (autolisp-runtime-error (condition)
        (setf signalled-code (autolisp-runtime-error-code condition))))
    (is (eq :non-portable-construct signalled-code)
        "Expected :non-portable-construct under --strict; got: ~S" signalled-code)))

(test let-warning-fires-under-autocad-dialect
  "Under --dialect autocad-2026, LET warns the same way — AutoCAD has
no LET."
  (reset-autolisp-symbol-table)
  (multiple-value-bind (result diag)
      (%run-under-dialect :autocad-2026 "(let ((x 1)) x)")
    (declare (ignore result))
    (is (search "[ext-bricscad-undocumented]" diag)
        "LET should warn under :autocad-2026; got: ~S" diag)))

(test let-warning-silent-under-bricscad-v25
  "Under --dialect bricscad-v25, LET is native too, so it is silent.

Regression guard: the gate used to be an inline `case' naming only
:bricscad-v26, so v25 warned about a construct its own host provides.
Routing the decision through the catalogue fixed that."
  (reset-autolisp-symbol-table)
  (multiple-value-bind (result diag)
      (%run-under-dialect :bricscad-v25 "(let ((x 1)) x)")
    (is (eql 1 result) "LET still evaluates under :bricscad-v25; got: ~S" result)
    (is (null (search "ext-bricscad-undocumented" diag))
        "LET must be silent under :bricscad-v25; got: ~S" diag)))

;;; --- The portability knowledge base (autolisp-spec ch.25) ----------
;;;
;;; The catalogue is the single source the emitters consult. These
;;; tests pin the query surface itself, so a future static linter can
;;; rely on it without starting a runtime.

(test portability-catalogue-lookup-is-case-insensitive
  "Constructs are looked up by label, case-insensitively — AutoLISP
symbols are case-insensitive, so `let' and `LET' must find one entry."
  (let ((upper (find-portability-construct "LET"))
        (lower (find-portability-construct "let")))
    (is (not (null upper)) "LET must be catalogued")
    (is (eq upper lower) "LET and let must resolve to the same entry")))

(test portability-catalogue-unknown-construct-is-not-silent-business
  "An uncatalogued name has no entry, and is therefore never reported
as silent — the catalogue only speaks about what it knows."
  (is (null (find-portability-construct "CAR")))
  (is (null (portability-construct-silent-p nil :strict))))

(test portability-catalogue-native-and-silent-sets
  "The support decision is data: LET is native to both BricsCAD
versions, silent in the two permissive dialects, and reportable under
strict and AutoCAD."
  (let ((let-entry (find-portability-construct "LET")))
    (is (portability-construct-supported-p let-entry :bricscad-v25))
    (is (portability-construct-supported-p let-entry :bricscad-v26))
    ;; Every BricsCAD spelling shares the template (bricscad-v27 regression).
    (is (portability-construct-supported-p let-entry :bricscad-v27))
    (is (portability-construct-supported-p let-entry :bricscad-mac))
    (is (not (portability-construct-supported-p let-entry :autocad-2026)))
    (is (not (portability-construct-supported-p let-entry :autocad-2022)))
    (is (portability-construct-silent-p let-entry :clautolisp))
    (is (portability-construct-silent-p let-entry :lax))
    (is (not (portability-construct-silent-p let-entry :strict)))
    (is (not (portability-construct-silent-p let-entry :autocad-2026)))))

(test portability-catalogue-has-no-bare-ampersand
  "The bare `&' is no rest separator (pjb, 2026-10-23), hence no
construct of the catalogue; `&REST' is, silent under BricsCAD (native),
clautolisp and lax, warned under strict and AutoCAD."
  (is (null (find-portability-construct "&")))
  (let ((rest (find-portability-construct "&REST")))
    (is (not (null rest)))
    (is (portability-construct-silent-p rest :bricscad-v26))
    (is (portability-construct-silent-p rest :bricscad-v27))
    (is (portability-construct-silent-p rest :clautolisp))
    (is (portability-construct-silent-p rest :lax))
    (is (not (portability-construct-silent-p rest :strict)))
    (is (not (portability-construct-silent-p rest :autocad-2026)))))

(test portability-catalogue-is-enumerable
  "MAP-PORTABILITY-CONSTRUCTS visits every entry — the enumeration a
linter or a report consumes."
  (let ((labels '()))
    (map-portability-constructs
     (lambda (entry) (push (portability-construct-label entry) labels)))
    (dolist (expected '("LET" "SETF" "LET*" "&REST"))
      (is (member expected labels :test #'string=)
          "~A must be enumerated; got ~S" expected labels))))

;;; --- Declined constructs: recognise, explain, still don't define ---

(test declined-setf-explains-itself-and-stays-undefined
  "SETF is catalogued as declined: calling it still raises
:undefined-function, but a note first explains that the omission is
deliberate — BricsCAD's SETF returns a sentinel and does not assign."
  (reset-autolisp-symbol-table)
  (let ((signalled-code nil)
        (captured nil)
        (*error-output* (make-string-output-stream)))
    (handler-case
        (run-autolisp-string
         "(setf foo 42)"
         :dialect (clautolisp.autolisp-reader:find-autolisp-dialect :clautolisp))
      (autolisp-runtime-error (condition)
        (setf signalled-code (autolisp-runtime-error-code condition))))
    (setf captured (get-output-stream-string *error-output*))
    (is (eq :undefined-function signalled-code)
        "SETF must remain undefined; got ~S" signalled-code)
    (is (search "[ext-bricscad-undocumented]" captured)
        "SETF should explain itself; got: ~S" captured)
    (is (search "does NOT assign" captured)
        "the note should say why clautolisp declines it; got: ~S" captured)))

(test declined-let-star-explains-itself-and-stays-undefined
  "LET* likewise — and the note records that BricsCAD has no LET*
either, so it is not a vendor extension anyone is missing."
  (reset-autolisp-symbol-table)
  (let ((signalled-code nil)
        (captured nil)
        (*error-output* (make-string-output-stream)))
    (handler-case
        (run-autolisp-string
         "(let* ((x 1)) x)"
         :dialect (clautolisp.autolisp-reader:find-autolisp-dialect :clautolisp))
      (autolisp-runtime-error (condition)
        (setf signalled-code (autolisp-runtime-error-code condition))))
    (setf captured (get-output-stream-string *error-output*))
    (is (eq :undefined-function signalled-code))
    (is (search "[ext-bricscad-undocumented]" captured)
        "LET* should explain itself; got: ~S" captured)
    (is (search "does not exist on BricsCAD" captured)
        "the note should cite the harvest refutation; got: ~S" captured)))

(test declined-note-is-emitted-under-every-dialect
  "Unlike the advisory warnings, the declined-construct note is NOT
dialect-gated: the error fires everywhere, so the explanation is
useful everywhere. A --dialect bricscad user is the most likely to be
surprised, because on the real engine SETF does exist."
  (dolist (dialect-name '(:strict :autocad-2026 :bricscad-v26 :clautolisp :lax))
    (reset-autolisp-symbol-table)
    (let ((captured nil)
          (*error-output* (make-string-output-stream)))
      (ignore-errors
       (run-autolisp-string
        "(setf foo 42)"
        :dialect (clautolisp.autolisp-reader:find-autolisp-dialect dialect-name)))
      (setf captured (get-output-stream-string *error-output*))
      (is (search "[ext-bricscad-undocumented]" captured)
          "SETF note must appear under ~S; got: ~S" dialect-name captured))))

(test ordinary-undefined-function-gets-no-declined-note
  "The hook must stay off the path of ordinary undefined-function
errors: a name the catalogue does not know produces the error alone."
  (reset-autolisp-symbol-table)
  (let ((signalled-code nil)
        (captured nil)
        (*error-output* (make-string-output-stream)))
    (handler-case
        (run-autolisp-string
         "(no-such-function-anywhere 1)"
         :dialect (clautolisp.autolisp-reader:find-autolisp-dialect :clautolisp))
      (autolisp-runtime-error (condition)
        (setf signalled-code (autolisp-runtime-error-code condition))))
    (setf captured (get-output-stream-string *error-output*))
    (is (eq :undefined-function signalled-code))
    (is (null (search "ext-bricscad-undocumented" captured))
        "an unknown name must not get a portability note; got: ~S" captured)))

(test let-warning-once-per-occurrence
  "autolisp-spec ch.25 once-per-occurrence: the SAME LET re-evaluated in
a loop warns exactly once (dedup key is the binding-list cons identity).
Under :autocad-2026 (a :warn dialect where LET warns-and-runs); --strict now
defaults to :error and would signal on the first occurrence."
  (reset-autolisp-symbol-table)
  (multiple-value-bind (result diag)
      (%run-under-dialect :autocad-2026 "(repeat 3 (let ((x 1)) x))")
    (declare (ignore result))
    (is (= 1 (%count-substrings "[ext-bricscad-undocumented]" diag))
        "Expected exactly one LET warning across 3 iterations; got: ~S" diag)))

(test let-warning-escalation-signals-error
  "autolisp-spec ch.25 escalation knob: with :portability-warning-mode
:error a strict-dialect LET becomes a :non-portable-construct runtime
error instead of an advisory."
  (reset-autolisp-symbol-table)
  (let ((escalating
          (clautolisp.autolisp-reader:make-autolisp-dialect
           :name :strict
           :portability-warning-mode :error))
        (signalled-code nil)
        (*error-output* (make-string-output-stream)))
    (handler-case
        (run-autolisp-string "(let ((x 1)) x)" :dialect escalating)
      (autolisp-runtime-error (condition)
        (setf signalled-code (autolisp-runtime-error-code condition))))
    (is (eq :non-portable-construct signalled-code)
        "Expected :non-portable-construct under escalation; got: ~S"
        signalled-code)))

(test let-star-is-not-a-bricscad-extension
  "The harvest refuted LET* on BricsCAD V26 (\"no function definition
<LET*>\"). clautolisp must NOT provide LET* as a special operator: a
(let* ...) call falls through to ordinary function dispatch and, with
no such function defined, is an undefined-function error — never a
silently-accepted sequential-binding form."
  (reset-autolisp-symbol-table)
  (let ((signalled-code nil)
        (*error-output* (make-string-output-stream)))
    (handler-case
        (run-autolisp-string
         "(let* ((x 1) (y (+ x 1))) y)"
         :dialect (clautolisp.autolisp-reader:find-autolisp-dialect :bricscad-v26))
      (autolisp-runtime-error (condition)
        (setf signalled-code (autolisp-runtime-error-code condition))))
    (is (eq :undefined-function signalled-code)
        "LET* must be undefined, not a special operator; got: ~S"
        signalled-code)))

;;; --- the register of dialect warnings, keyed by [tag] --------------
;;;
;;; pjb's 2026-08-14 ruling: the tag is the stable identifier, the
;;; message is free prose, and a register keyed by tag carries the
;;; detail and the references. These tests guard the two properties
;;; that make the register worth having: it is COMPLETE (every tag a
;;; user can meet is in it) and it is REACHABLE (the emitters format
;;; from it, so the annex cannot drift from what is printed).

(test dialect-warning-register-covers-every-catalogued-construct
  "Every construct in the portability catalogue names a tag that the
register documents. Otherwise a user meets a bracketed identifier that
leads nowhere."
  (is (null (unregistered-construct-tags))
      "Catalogued constructs whose tag is undocumented: ~S"
      (unregistered-construct-tags)))

(test dialect-warning-register-covers-every-closed-code-set
  "The encoding and secureload diagnostics build their bracket from a
code keyword at emission time, so their tags appear NOWHERE as literals
in the sources — grepping cannot enumerate them, and a grep of `[...]'
also picks up struct names and UI decorations that are not tags at all.
This is the exact check instead: add a code without documenting it and
this fails."
  (is (null (unregistered-diagnostic-codes *enc-diagnostic-codes*))
      "Encoding codes with no register entry: ~S"
      (unregistered-diagnostic-codes *enc-diagnostic-codes*))
  (is (null (unregistered-diagnostic-codes *secureload-diagnostic-codes*))
      "Secureload codes with no register entry: ~S"
      (unregistered-diagnostic-codes *secureload-diagnostic-codes*)))

(test dialect-warning-entries-are-complete
  "Every register entry carries what the annex needs. An entry with an
empty explanation is worse than no entry: it looks documented."
  (map-dialect-warnings
   (lambda (entry)
     (let ((tag (dialect-warning-tag entry)))
       (is (plusp (length (dialect-warning-title entry)))
           "~A has no title" tag)
       (is (plusp (length (dialect-warning-example entry)))
           "~A has no example line" tag)
       (is (plusp (length (dialect-warning-dialects entry)))
           "~A does not say how the dialects diverge" tag)
       (is (plusp (length (dialect-warning-rationale entry)))
           "~A does not say why it matters" tag)
       (is (consp (dialect-warning-references entry))
           "~A has no references" tag)
       ;; The example must actually show the tag it documents — an
       ;; example copied from a neighbouring entry is a real mistake
       ;; and an easy one.
       (is (search (format nil "[~A]" tag) (dialect-warning-example entry))
           "~A's example line does not show its own tag: ~S"
           tag (dialect-warning-example entry))))))

(test dialect-warning-message-comes-from-the-register
  "The emitted line is formatted from the register entry, so improving
the wording in one place changes both the diagnostic and the annex.
Checked on the real emission path rather than on the formatter."
  (reset-autolisp-symbol-table)
  ;; Under :autocad (a :warn dialect where &rest warns-and-runs); --strict now
  ;; defaults to :error and would signal before the diagnostic can be read back.
  (multiple-value-bind (result diag)
      (%run-under-dialect :autocad "(defun compute-area (a &rest r) r)")
    (declare (ignore result))
    ;; the tag, the function concerned, and the register's own wording
    (is (search "[lambda-list-extension]" diag)
        "Expected the tag; got: ~S" diag)
    (is (search "in COMPUTE-AREA" diag)
        "Expected the function name (pjb's point 2); got: ~S" diag)
    (is (search "rest parameter not portable to autocad" diag)
        "Expected the register's wording; got: ~S" diag)
    ;; one line, per pjb's point 3
    (is (zerop (count #\Newline (string-trim '(#\Newline #\Space) diag)))
        "The diagnostic must stand on a single line; got: ~S" diag)))

(test dialect-warning-reports-the-defined-function-not-the-caller
  "DEFUN's warning names the function being DEFINED. It cannot come off
the call stack — the body is not running yet — so the definer passes it
explicitly. Guard against a refactor that drops the argument and
silently falls back to the enclosing frame."
  (reset-autolisp-symbol-table)
  ;; A nested DEFUN, so there IS an enclosing frame to be confused with:
  ;; OUTER is on the call stack when INNER's lambda list is checked.
  ;; DEFUN is a special operator, so this needs no builtins.
  ;; Under :autocad (a :warn dialect); --strict now defaults to :error.
  (multiple-value-bind (result diag)
      (%run-under-dialect :autocad
                          "(defun outer () (defun inner (a &rest r) r))
                           (outer)")
    (declare (ignore result))
    (is (search "in INNER" diag)
        "Expected the defined function INNER, not the caller OUTER; got: ~S"
        diag)
    (is (null (search "in OUTER" diag))
        "The enclosing frame must not win over the defined name; got: ~S"
        diag)))

(test dialect-warning-annex-renders-every-entry
  "The manual annex is GENERATED from the register, so the generator
must survive every entry — including the code families, whose MESSAGE
is deliberately empty because their text varies by call site."
  (let ((annex (with-output-to-string (out)
                 (render-dialect-warnings-annex out))))
    (is (plusp (length annex)) "The annex came out empty")
    (dolist (tag (dialect-warning-tags))
      (is (search (format nil "=[~A]=" tag) annex)
          "~A is missing from the generated annex" tag))))


;;;; Dynamic frames: bindings live in an ALIST until a frame outgrows it,
;;;; then the frame promotes itself to a hash table. It used to be a hash
;;;; table always -- one allocated per function call, to hold typically a
;;;; single parameter. These tests pin the BEHAVIOUR the representation
;;;; must preserve, so that the representation stays free to change.
;;;;
;;;; They deliberately use only special operators (DEFUN, SETQ, PROGN):
;;;; this suite runs without the core builtins installed, so `+' and
;;;; `list' are not available to write them with.

(test a-frame-keeps-every-local-across-the-alist-to-table-promotion
  "A function with more locals than a frame keeps in an alist must still
bind every one of them -- including the FIRST, which was bound while the
frame was still an alist and had to survive being copied into the table.
Dropping the early entries is the way this optimisation would fail, and
it would fail silently: the local would simply read as nil."
  (reset-autolisp-symbol-table)
  ;; 16 locals, against an alist limit of 12, so the promotion happens
  ;; part-way through and the first locals predate it.
  (let ((source "(defun f (/ a b c d e g h i j k l m n o p q)
                    (setq a 1) (setq b 2) (setq c 3) (setq d 4)
                    (setq e 5) (setq g 6) (setq h 7) (setq i 8)
                    (setq j 9) (setq k 10) (setq l 11) (setq m 12)
                    (setq n 13) (setq o 14) (setq p 15) (setq q 16)
                    ~A)"))
    ;; the first local, bound long before the promotion
    (is (eql 1 (%run-under-dialect :clautolisp
                                   (format nil "~A (f)" (format nil source "a")))))
    ;; one bound exactly around the boundary
    (is (eql 12 (%run-under-dialect :clautolisp
                                    (format nil "~A (f)" (format nil source "m")))))
    ;; and the last, bound when the frame was already a table
    (is (eql 16 (%run-under-dialect :clautolisp
                                    (format nil "~A (f)" (format nil source "q")))))))

(test a-local-shadows-a-global-and-restores-it
  "The whole point of a frame: `/'-locals shadow, and the shadow is gone
when the call returns. Pinned across the representation change because a
frame that lost or leaked a binding would break exactly here."
  (reset-autolisp-symbol-table)
  (is (eql 1 (%run-under-dialect :clautolisp
                                 "(setq x 99) (defun f (/ x) (setq x 1) x) (f)")))
  (is (eql 99 (%run-under-dialect :clautolisp
                                  "(setq x 99) (defun f (/ x) (setq x 1) x) (f) x"))))

(test nested-frames-shadow-independently
  "Two frames binding the same name must not share storage: the inner
call's shadow must not survive into the outer one. A frame that appended
to a shared list instead of owning its own bindings would pass the single
-call test above and fail this one."
  (reset-autolisp-symbol-table)
  (is (eql 2 (%run-under-dialect
              :clautolisp
              "(defun inner (/ x) (setq x 3) x)
               (defun outer (/ x) (setq x 2) (inner) x)
               (outer)"))))

(test rebinding-a-name-in-one-frame-does-not-duplicate-it
  "A frame holds at most one binding per symbol. Setting a local twice
must replace, not accumulate -- otherwise the frame grows on every
assignment and promotes itself for no reason."
  (reset-autolisp-symbol-table)
  (is (eql 7 (%run-under-dialect
              :clautolisp
              "(defun f (/ a) (setq a 1) (setq a 2) (setq a 7) a) (f)"))))


;;;; The per-symbol binding-cell cache. A symbol remembers the last
;;;; (namespace . cell) it resolved to, so that a variable read, an
;;;; assignment or a call costs a slot read and an EQ test instead of a
;;;; TYPECASE plus a hash lookup. These tests pin the two properties that
;;;; make that sound, both of which fail SILENTLY if broken: a wrong
;;;; namespace would hand back another document's binding, and a cached
;;;; DEFINITION would make redefinition stop working.

(test the-binding-cache-is-per-namespace-not-per-symbol
  "The same symbol in two namespaces must resolve to two different cells.
A cache that ignored the namespace would return whichever was looked up
first — one drawing reading another drawing's variables, silently."
  (reset-autolisp-symbol-table)
  (let* ((symbol (intern-autolisp-symbol "SHARED-NAME"))
         (one (make-document-namespace :name "ONE"))
         (two (make-document-namespace :name "TWO"))
         (cell-one (namespace-binding-cell one symbol))
         (cell-two (namespace-binding-cell two symbol)))
    (is (not (eq cell-one cell-two))
        "the same cell was handed out for two namespaces")
    ;; and going back must return the FIRST cell, not re-create one
    (is (eq cell-one (namespace-binding-cell one symbol)))
    (is (eq cell-two (namespace-binding-cell two symbol)))
    ;; the cells hold independent values
    ;; Writing a cell has no public SETF — these tests deliberately reach
    ;; into the internal accessor, because what they test IS the internal
    ;; cache in front of it.
    (setf (clautolisp.autolisp-runtime.internal::binding-cell-value cell-one) 1
          (clautolisp.autolisp-runtime.internal::binding-cell-value cell-two) 2)
    (is (eql 1 (binding-cell-value (namespace-binding-cell one symbol))))
    (is (eql 2 (binding-cell-value (namespace-binding-cell two symbol))))))

(test the-binding-cache-survives-alternating-namespaces
  "The cache holds ONE entry, so alternating namespaces misses on every
lookup. Missing must be merely slower, never wrong."
  (reset-autolisp-symbol-table)
  (let* ((symbol (intern-autolisp-symbol "ALTERNATING"))
         (one (make-document-namespace :name "ONE"))
         (two (make-document-namespace :name "TWO")))
    (setf (clautolisp.autolisp-runtime.internal::binding-cell-value
           (namespace-binding-cell one symbol)) 10
          (clautolisp.autolisp-runtime.internal::binding-cell-value
           (namespace-binding-cell two symbol)) 20)
    (dotimes (i 5)
      (is (eql 10 (binding-cell-value (namespace-binding-cell one symbol))))
      (is (eql 20 (binding-cell-value (namespace-binding-cell two symbol)))))))

(test a-createp-nil-miss-is-not-remembered-as-an-answer
  "Asking with :CREATEP NIL for a symbol that has no cell must not record
`no cell\' in the cache — the next :CREATEP T call has to create one.
Caching the miss would make the binding permanently unwritable."
  (reset-autolisp-symbol-table)
  (let* ((symbol (intern-autolisp-symbol "NOT-YET-BOUND"))
         (namespace (make-document-namespace :name "NS")))
    (is (null (namespace-binding-cell namespace symbol :createp nil)))
    (let ((cell (namespace-binding-cell namespace symbol)))
      (is (not (null cell)) "no cell was created after a :CREATEP NIL miss")
      (setf (clautolisp.autolisp-runtime.internal::binding-cell-value cell) 42)
      (is (eql 42 (binding-cell-value
                   (namespace-binding-cell namespace symbol :createp nil)))))))

(test redefinition-is-visible-through-the-cache
  "The cache remembers where a binding LIVES, never what it holds. A
function redefined after its first call must run the new definition —
the failure this would cause is a program that silently keeps running
the code you just replaced."
  (reset-autolisp-symbol-table)
  (is (eql 2 (%run-under-dialect
              :clautolisp
              "(defun f () 1) (f) (defun f () 2) (f)")))
  (reset-autolisp-symbol-table)
  (is (eql 7 (%run-under-dialect
              :clautolisp
              "(setq a 1) a (setq a 7) a"))))

;;;; The special-operator cache.
;;;;
;;;; SPECIAL-OPERATOR-FUNCTION memoises its answer on the symbol,
;;;; stamped with a generation counter that every mutation of the
;;;; dispatch table bumps. Unlike the binding cache, this answer CAN go
;;;; stale — the debugger installs %CLAL-POLL into the table at runtime
;;;; — so the invalidation is the part worth pinning. Every failure
;;;; below is silent: a stale cache does not signal, it just keeps
;;;; dispatching yesterday's handler.

(test a-symbol-that-is-not-a-special-operator-stays-that-way
  "NIL is a real answer here, not a missing one: the cache must record
`this is an ordinary function name\' rather than re-scanning the table.
Pinned because storing NIL as `not asked yet\' would silently disable
the cache for exactly the common case it exists to serve."
  (reset-autolisp-symbol-table)
  (let ((symbol (intern-autolisp-symbol "AN-ORDINARY-NAME")))
    (dotimes (i 3)
      (is (null (clautolisp.autolisp-runtime::special-operator-function symbol))))
    ;; and a genuine operator still resolves
    (is (not (null (clautolisp.autolisp-runtime::special-operator-function
                    (intern-autolisp-symbol "IF")))))))

(test registering-an-operator-invalidates-what-symbols-already-cached
  "A symbol asked about BEFORE an operator of that name is registered
must see the new handler afterwards. Without the generation bump the
debugger could install %CLAL-POLL and have it ignored in exactly the
code that had already run once — which is all the code a debugger is
ever attached to."
  (reset-autolisp-symbol-table)
  (let ((symbol (intern-autolisp-symbol "LATE-OPERATOR"))
        (handler (lambda (arguments context)
                   (declare (ignore arguments context))
                   :from-the-late-operator)))
    (is (null (clautolisp.autolisp-runtime::special-operator-function symbol)))
    (unwind-protect
         (progn
           (register-special-operator "LATE-OPERATOR" handler)
           (is (eq handler (clautolisp.autolisp-runtime::special-operator-function
                            symbol))))
      (unregister-special-operator "LATE-OPERATOR"))
    ;; and unregistering must be visible through the cache too
    (is (null (clautolisp.autolisp-runtime::special-operator-function symbol)))))

(test re-registering-a-name-replaces-the-cached-handler
  "Re-registering is the documented way to replace a handler. A cache
that kept the first one would run the old code with no diagnostic."
  (reset-autolisp-symbol-table)
  (let ((symbol (intern-autolisp-symbol "REPLACED-OPERATOR"))
        (first (lambda (arguments context)
                 (declare (ignore arguments context)) :first))
        (second (lambda (arguments context)
                  (declare (ignore arguments context)) :second)))
    (unwind-protect
         (progn
           (register-special-operator "REPLACED-OPERATOR" first)
           (is (eq first (clautolisp.autolisp-runtime::special-operator-function
                          symbol)))
           (register-special-operator "REPLACED-OPERATOR" second)
           (is (eq second (clautolisp.autolisp-runtime::special-operator-function
                           symbol))))
      (unregister-special-operator "REPLACED-OPERATOR"))))

(test a-registered-operator-is-dispatched-by-the-evaluator
  "The end of the chain: a runtime-registered operator receives its
arguments UNEVALUATED, like every other special operator. This is what
the debugger's poll operator depends on."
  (reset-autolisp-symbol-table)
  (let ((seen nil))
    (unwind-protect
         (progn
           (register-special-operator
            "CAPTURE-RAW"
            (lambda (arguments context)
              (declare (ignore context))
              (setf seen arguments)
              :captured))
           (let ((result (%run-under-dialect
                          :clautolisp "(capture-raw undefined-variable)")))
             (is (eq :captured result))
             (is (= 1 (length seen)))
             (is (string= "UNDEFINED-VARIABLE"
                          (autolisp-symbol-name (first seen))))))
      (unregister-special-operator "CAPTURE-RAW"))))

(test a-lambda-form-operator-is-never-a-special-operator
  "The operator of ((lambda ...) args) is a CONS, not a symbol. It must
answer NIL without consulting the table at all — and, more to the point,
without being handed to STRING= as a string designator."
  (reset-autolisp-symbol-table)
  (is (null (clautolisp.autolisp-runtime::special-operator-function
             (list (intern-autolisp-symbol "LAMBDA") nil))))
  (is (eql 3 (%run-under-dialect :clautolisp "((lambda (x) x) 3)"))))

;;;; The dynamic-binding count, and why name resolution stopped being
;;;; O(call-stack depth).
;;;;
;;;; LOOKUP-FUNCTION and FIND-DYNAMIC-BINDING walked the WHOLE
;;;; dynamic-frame chain before falling back to the namespace. For a
;;;; function name -- which is essentially never dynamically bound -- that
;;;; walk failed in every frame, on every call. So a call cost O(depth),
;;;; and a program got slower the deeper it ran: the identical loop
;;;; measured 3.7x slower forty frames down.
;;;;
;;;; The walk is now skipped when the symbol's DYNAMIC-BINDING-COUNT is
;;;; zero. These tests are about the thing that LICENSES the skip -- that
;;;; the count is exact -- rather than about the timing it buys, because a
;;;; count is checkable and a stopwatch on a shared machine is not.

(defun %binding-count (name)
  "The live dynamic-binding count of the symbol named NAME."
  (clautolisp.autolisp-runtime.internal::autolisp-symbol-dynamic-binding-count
   (intern-autolisp-symbol name)))

(test a-function-name-is-never-dynamically-bound-so-the-walk-is-skipped
  "The case that matters: after running a program, the names it CALLED have
a count of zero, which is what lets their resolution skip the frame chain
entirely. Only names bound as parameters or `/'-locals are ever counted.

Written with user functions because this suite runs the runtime WITHOUT
the builtins -- there is no `+' here to ask about. The property is the
same one: a name in operator position is not a name in a frame."
  (reset-autolisp-symbol-table)
  (%run-under-dialect
   :clautolisp
   "(defun leaf (n) n)
    (defun middle (n) (leaf n))
    (defun top (n) (middle n))
    (top 1)")
  (is (zerop (%binding-count "TOP")))
  (is (zerop (%binding-count "MIDDLE")))
  (is (zerop (%binding-count "LEAF"))))

(test the-count-follows-the-frames-and-returns-to-zero
  "A parameter is counted once per live frame that binds it, and the count
is back to zero once the calls have returned. Both halves matter: the
first is what makes a non-zero count mean `a frame really does bind this',
the second is what stops the count drifting upward until every symbol
walks again."
  (reset-autolisp-symbol-table)
  (%run-under-dialect :clautolisp "(defun f (n) n) (f 1) (f 2) (f 3)")
  (is (zerop (%binding-count "N")))
  ;; And with several frames alive at once: the deepest call sees one
  ;; count per frame on the stack. Three functions rather than a recursive
  ;; one because this suite has no arithmetic to count down with.
  (reset-autolisp-symbol-table)
  (let ((depths '()))
    (register-special-operator
     "NOTE-DEPTH"
     (lambda (arguments context)
       (declare (ignore arguments context))
       (push (%binding-count "N") depths)
       nil))
    (unwind-protect
         (progn
           (%run-under-dialect
            :clautolisp
            "(defun d1 (n) (note-depth))
             (defun d2 (n) (d1 n))
             (defun d3 (n) (d2 n))
             (d3 1)")
           ;; Three frames are live at the bottom, one per call, each
           ;; binding N.
           (is (equal '(3) depths)))
      (unregister-special-operator "NOTE-DEPTH")))
  (is (zerop (%binding-count "N"))))

(test the-count-is-released-when-a-call-unwinds-on-an-error
  "PUSH-DYNAMIC-FRAME is paired with POP under UNWIND-PROTECT, so an error
that unwinds out of a call must still release the frame's counts. If it
did not, one error would leave that symbol's count permanently non-zero
and it would walk the chain for the rest of the session -- slow, not
wrong, which is the kind of leak nothing else would ever report."
  (reset-autolisp-symbol-table)
  (ignore-errors
   (%run-under-dialect
    :clautolisp
    "(defun boom (zzz) (no-such-function-anywhere)) (boom 1)"))
  (is (zerop (%binding-count "ZZZ"))))

(test a-shadowed-function-name-still-resolves-to-the-shadow
  "The skip must not break what the walk is FOR. A `/'-local holding a
function value shadows the global of the same name in operator position,
and that is only visible by walking -- so the count for that name must be
non-zero while the frame is live, and the walk must run."
  (reset-autolisp-symbol-table)
  (is (eql 42 (%run-under-dialect
               :clautolisp
               "(defun global-one () 1)
                (defun outer (/ global-one)
                  (setq global-one (lambda () 42))
                  (global-one))
                (outer)")))
  ;; ... and the global is back once the frame is gone.
  (is (eql 1 (%run-under-dialect
              :clautolisp
              "(defun global-one () 1)
               (defun outer (/ global-one)
                 (setq global-one (lambda () 42))
                 (global-one))
               (outer)
               (global-one)"))))

(test a-non-callable-shadow-stays-transparent-in-function-position
  "The documented lisp-1 rule LOOKUP-FUNCTION's walk implements: a
parameter bound to nil does NOT hide a global function of the same name.
The skip is only allowed to remove walks that would have failed, so this
must still behave exactly as before."
  (reset-autolisp-symbol-table)
  (is (eql 7 (%run-under-dialect
              :clautolisp
              "(defun helper () 7)
               (defun outer (/ helper) (helper))
               (outer)"))))

(test a-symbol-bound-twice-in-one-frame-is-counted-once
  "A frame holds at most one binding per symbol, so re-binding a name
already bound in the same frame must not add to the count -- the frame
still binds it exactly once, and one POP will release it once."
  (reset-autolisp-symbol-table)
  (%run-under-dialect
   :clautolisp
   "(defun f (a / a) (setq a 2) a) (f 1)")
  (is (zerop (%binding-count "A"))))

;;;; FOREACH BINDS its loop variable — measured against AutoCAD.
;;;;
;;;; This engine used to ASSIGN when the name already had a dynamic
;;;; binding anywhere in the chain, so a foreach clobbered a `/'-local of
;;;; the function running it and — AutoLISP being dynamically scoped — of
;;;; its CALLER too. Nobody had asked an engine whether that was right.
;;;; pjb asked (2026-08-30); probes/sources/probe-foreach-scope.lsp went
;;;; to AutoCAD; AutoCAD BINDS, which is also what the specification
;;;; always said.
;;;;
;;;; BRICSCAD HAS SINCE ANSWERED TOO (2026-08-31, macOS and Windows) and
;;;; agrees with AutoCAD on every case here. It could not answer before
;;;; that: it refused to LOAD the probe file, silently, for reasons that
;;;; had nothing to do with the question -- see
;;;; issues/closed/bricscad-refuses-to-load-what-it-will-run.issue. So the
;;;; rule below is now measured against BOTH vendors, not one.
;;;;
;;;; These tests exist because the change passed all 31 suites in both
;;;; directions: the equivalence corpus asserts that compiled and
;;;; interpreted evaluation AGREE, which they did before and after, and
;;;; nothing asserted WHAT they agreed on. So nothing would have noticed
;;;; a silent revert. Now something does.

(test foreach-binds-its-variable-and-restores-the-previous-value
  "The case AutoCAD answers BEFORE. A `/'-local of the function running
the loop must still hold its pre-loop value afterwards."
  (reset-autolisp-symbol-table)
  (is (string= "BEFORE"
               (autolisp-symbol-name
                (%run-under-dialect
                 :clautolisp
                 "(progn (defun f (l / e) (setq e 'before) (foreach e l nil) e)
                         (f '(1 2 3)))")))))

(test foreach-does-not-clobber-the-callers-local
  "The sharper case, and the one dynamic scoping makes possible: a
foreach inside a CALLEE must not write a `/'-local of its CALLER.
AutoCAD answers BEFORE here too."
  (reset-autolisp-symbol-table)
  (is (string= "BEFORE"
               (autolisp-symbol-name
                (%run-under-dialect
                 :clautolisp
                 "(progn (defun inner (l) (foreach e l nil))
                         (defun outer (l / e) (setq e 'before) (inner l) e)
                         (outer '(1 2 3)))")))))

(test foreach-with-no-body-yields-nil-as-autocad-does
  "A FOREACH with NO BODY. THE ONE CASE WHERE THE VENDORS DISAGREE, and
therefore the one that must be pinned rather than left to whichever
answer the implementation happens to fall into:

    (foreach e (list 1 2 3))     AutoCAD 2026      nil
                                 BricsCAD V25/V26  (1 2 3)
                                 clautolisp        nil

FOREACH is specified to yield its last body value; with no body there
is no such value, so nil follows the words and AutoCAD follows the
spec. BricsCAD appears to leave the LIST in the accumulator its loop
never wrote -- consistent on both platforms, and plausibly an
implementation accident rather than a designed answer.

clautolisp follows AutoCAD and the specification. Adopting one vendor's
undocumented quirk as the default of a dialect-neutral implementation
would be backwards; if it should hold under --dialect bricscad, that is
a decision and it has a ticket:
issues/closed/foreach-empty-body-return-diverges.issue.

An empty loop body is NOT exotic here -- `(while (setq i (cdr i)))' is
how AutoLISP drains a list, and the same shape broke this compiler once
already (issues/closed/compiled-loop-with-empty-body.issue)."
  (reset-autolisp-symbol-table)
  (is (null (%run-under-dialect :clautolisp "(foreach e '(1 2 3))")))
  ;; and the list is genuinely non-empty, so the nil above means the
  ;; RETURN is nil -- not that the loop never ran. Written without
  ;; builtins, because this suite installs none.
  (reset-autolisp-symbol-table)
  (is (eql 3 (%run-under-dialect
              :clautolisp
              "(progn (setq n nil) (foreach e '(1 2 3) (setq n e)) n)"))))

(test foreach-empty-body-is-dialect-discriminated
  "The body-less FOREACH return is now DISCRIMINATED BY DIALECT, following
every other :vendor-divergence: the spec value nil under autocad,
clautolisp and strict; BricsCAD's list under --dialect bricscad and --lax.
strict and bricscad WARN -- the two answers are not portable, which is
what the warning says. An EMPTY list is nil for every engine (they agree
there), so it neither diverges nor warns.
(foreach-empty-body-return-diverges.issue)"
  (flet ((val (dialect)
           (reset-autolisp-symbol-table)
           (%run-under-dialect dialect "(foreach e '(1 2 3))"))
         (warned (dialect source)
           (reset-autolisp-symbol-table)
           (multiple-value-bind (r d) (%run-under-dialect dialect source)
             (declare (ignore r))
             (and (search "[foreach-empty-body]" d) t))))
    ;; The spec value, nil, silent, under the normative dialects.
    (is (null (val :autocad-2022)))
    (is (null (val :autocad-2026)))
    (is (null (val :clautolisp)))
    (is (not (warned :clautolisp   "(foreach e '(1 2 3))")))
    (is (not (warned :autocad-2026 "(foreach e '(1 2 3))")))
    ;; BricsCAD's list, and a portability warning, under the vendor dialect.
    (is (equal '(1 2 3) (val :bricscad-v26)))
    (is (equal '(1 2 3) (val :bricscad-v25)))
    (is (warned :bricscad-v26 "(foreach e '(1 2 3))"))
    ;; lax: the list too, but silent.
    (is (equal '(1 2 3) (val :lax)))
    (is (not (warned :lax "(foreach e '(1 2 3))")))
    ;; strict: the spec value nil, but WARNED (any divergence is unsafe).
    (is (null (val :strict)))
    (is (warned :strict "(foreach e '(1 2 3))"))
    ;; An empty list: nil everywhere, no divergence, no warning.
    (reset-autolisp-symbol-table)
    (is (null (%run-under-dialect :bricscad-v26 "(foreach e '())")))
    (is (not (warned :bricscad-v26 "(foreach e '())")))))

(test foreach-leaves-a-global-of-the-same-name-alone
  "A global is not a dynamic binding, and both engines agree it survives.
Kept because this case used to pass for the WRONG reason -- the old
assignment path missed it only because FIND-DYNAMIC-BINDING does not look
in the namespace, an accident rather than a rule."
  (reset-autolisp-symbol-table)
  (is (string= "OUTER"
               (autolisp-symbol-name
                (%run-under-dialect
                 :clautolisp
                 "(progn (setq g 'outer) (defun f (l) (foreach g l nil)) (f '(1 2)) g)")))))

(test foreach-does-not-leak-a-name-that-was-not-bound-before
  "And the loop variable itself does not survive when nothing bound it."
  (reset-autolisp-symbol-table)
  (is (null (%run-under-dialect
             :clautolisp
             "(progn (defun f (l) (foreach fresh-name l nil)) (f '(1 2)) fresh-name)"))))

;;; --- Host compiler diagnostics muffling ---------------------------
;;; (host-compiler-diagnostics-leak.issue) The runtime compiles hot
;;; AutoLISP bodies with the host CL compiler; its style warnings /
;;; notes must not reach the terminal unless the user asked for them.

(test with-muffled-host-compiler-suppresses-warnings-by-default
  ;; A WARNING signalled inside the body is muffled — no output —
  ;; when *emit-host-compiler-diagnostics* is NIL (the default).
  (let ((output (make-string-output-stream)))
    (let ((*error-output* output)
          (clautolisp.autolisp-runtime:*emit-host-compiler-diagnostics* nil))
      (clautolisp.autolisp-runtime:with-muffled-host-compiler
        (warn "muffled boom")))
    (let ((captured (get-output-stream-string output)))
      (is (string= "" captured)))))

(test with-muffled-host-compiler-emits-warnings-under-the-flag
  ;; With the flag set (--verbose / --debug), the same warning reaches
  ;; *error-output*.
  (let ((output (make-string-output-stream)))
    (let ((*error-output* output)
          (clautolisp.autolisp-runtime:*emit-host-compiler-diagnostics* t))
      (clautolisp.autolisp-runtime:with-muffled-host-compiler
        (warn "loud boom")))
    (let ((captured (get-output-stream-string output)))
      (is (search "loud boom" captured)))))

(test with-muffled-host-compiler-passes-values-through
  ;; The macro is transparent to the body's return values.
  (is (eql 42
           (clautolisp.autolisp-runtime:with-muffled-host-compiler
             (+ 40 2)))))

(test with-muffled-host-compiler-does-not-swallow-errors
  ;; Only diagnostics are muffled; a genuine error still propagates so
  ;; the caller's handler (compile-usubr stores :FAILED) can see it.
  (let ((clautolisp.autolisp-runtime:*emit-host-compiler-diagnostics* nil))
    (is (eq :caught
            (handler-case
                (clautolisp.autolisp-runtime:with-muffled-host-compiler
                  (error "real error"))
              (error () :caught))))))

#+sbcl
(test with-muffled-host-compiler-suppresses-host-compile-notes
  ;; The host compiler's own style warning for a compiled lambda (SBCL
  ;; warns that X is unused) is suppressed by default and shown under
  ;; the flag — the actual leak this fixes.
  (let ((quiet (make-string-output-stream))
        (loud  (make-string-output-stream)))
    (let ((*error-output* quiet)
          (clautolisp.autolisp-runtime:*emit-host-compiler-diagnostics* nil))
      (clautolisp.autolisp-runtime:with-muffled-host-compiler
        (compile nil '(lambda (x) 1))))
    (let ((*error-output* loud)
          (clautolisp.autolisp-runtime:*emit-host-compiler-diagnostics* t))
      (clautolisp.autolisp-runtime:with-muffled-host-compiler
        (compile nil '(lambda (x) 1))))
    (let ((quiet-text (get-output-stream-string quiet))
          (loud-text  (get-output-stream-string loud)))
      (is (string= "" quiet-text))
      (is (plusp (length loud-text))))))

(test portability-warning-form-dedup-is-unified-and-per-session
  "section-7 slice 2c: every portability diagnostic deduplicates through the one
helper %portability-warning-form-seen-p, once per source form per LAUNCH (session),
not per process. The key is (TAG EXTRA) without an occurrence -- a nil EXTRA means
once-per-launch-per-tag -- and distinct tags / extras are independent."
  (reset-autolisp-symbol-table)
  (let ((seen #'clautolisp.autolisp-runtime::%portability-warning-form-seen-p))
    ;; once per launch per tag (no occurrence, no extra)
    (is (not (funcall seen "t2c-a")) "first hit of a tag is not seen")
    (is (funcall seen "t2c-a")       "second hit of the same tag is seen")
    ;; a distinct tag is independent
    (is (not (funcall seen "t2c-b")))
    ;; distinct EXTRA values under one tag are independent, and dedup each
    (is (not (funcall seen "t2c-c" :extra "x")))
    (is (not (funcall seen "t2c-c" :extra "y")))
    (is (funcall seen "t2c-c" :extra "x"))
    (is (funcall seen "t2c-c" :extra "y"))
    ;; a fresh session resets the dedup -- per launch, not per process
    (reset-autolisp-symbol-table)
    (is (not (funcall seen "t2c-a")) "a fresh session warns again")))

(test portability-warning-form-dedup-occurrence-identity
  "With an OCCURRENCE but no tracked source position, dedup is by the occurrence's
object identity (EQ): the same cons re-evaluated warns once, a distinct cons of
equal structure warns on its own."
  (reset-autolisp-symbol-table)
  (let ((seen #'clautolisp.autolisp-runtime::%portability-warning-form-seen-p)
        (occ-1 (list 'a 'b))
        (occ-2 (list 'a 'b)))            ; EQUAL to occ-1 but not EQ
    (is (not (funcall seen "t2c-occ" :occurrence occ-1)))
    (is (funcall seen "t2c-occ" :occurrence occ-1) "same cons: seen")
    (is (not (funcall seen "t2c-occ" :occurrence occ-2))
        "a different cons of equal structure warns on its own (EQ identity)")))
