(in-package #:clautolisp.autolisp-compiler)

;;;; The AutoLISP -> Common Lisp transpiler (compiler.issue, Tier 2).
;;;;
;;;; THE ONE DESIGN DECISION THAT MAKES THIS SAFE TO GROW.
;;;;
;;;; Anything this file does not know how to translate compiles to a call
;;;; back into the interpreter on the SAME form:
;;;;
;;;;     (autolisp-eval '<form> context)
;;;;
;;;; So the compiler is correct from its first line and gets faster as its
;;;; coverage grows, instead of being wrong until it is complete. A form
;;;; that falls back costs an interpreter dispatch — exactly what it cost
;;;; before there was a compiler — and nothing else changes: the fallback
;;;; runs in the same context, on the same symbol table, with the same
;;;; dynamic bindings, because it IS the interpreter.
;;;;
;;;; That is also what makes the thing testable: every AutoLISP program is
;;;; a legitimate input from day one, and the test asserts that compiled
;;;; and interpreted evaluation agree — not that some subset compiles.
;;;;
;;;; WHAT THIS SLICE DELIBERATELY DOES NOT DO.
;;;;
;;;; The probe recorded in compiler.issue (2026-07-23) measured the ceiling
;;;; and warned where the margin goes: a codegen that FULL-CALLS the closed
;;;; runtime builtins — argument-list consing and checks per operation —
;;;; erodes the conservative variant's 4-6x lead over LispEx down to bare
;;;; parity. Hot core operators have to be open-coded as inline CL carrying
;;;; AutoLISP semantics.
;;;;
;;;; This slice full-calls them anyway, on purpose. Open-coding + - * / car
;;;; cdr … means REIMPLEMENTING their AutoLISP semantics (type coercion,
;;;; error signalling, the string/symbol wrappers) in a second place, and a
;;;; second implementation that disagrees with the first is a worse defect
;;;; than a slow one. The order is: agree with the interpreter, measure,
;;;; then open-code operator by operator with the equivalence test as the
;;;; guard. Anything else is optimising before there is anything to
;;;; protect.
;;;;
;;;; VALUES. AutoLISP values are mostly CL values here — nil is nil, truth
;;;; is anything else, numbers are CL numbers, lists are CL lists — while
;;;; strings and symbols are wrapper objects. The transpiler emits code
;;;; over the SAME representation the interpreter uses, so compiled and
;;;; interpreted code call each other with no marshalling.
;;;;
;;;; VARIABLES. Every variable reference goes through LOOKUP-VARIABLE and
;;;; SET-VARIABLE, i.e. the interpreter's own dynamic-frame + namespace
;;;; machinery. That is the faithful choice and the only one that lets
;;;; compiled and interpreted code share state. The probe's "locals as CL
;;;; specials" variant is a later optimisation, and its own measurement
;;;; says dynamic scoping is NOT the bottleneck — SBCL special access is
;;;; cheap — so there is no hurry.

(defvar *transpiler-fallbacks* nil
  "Names of the operators the last TRANSPILE-FORM fell back on, newest
first. Not a diagnostic for users: it is how the coverage test reports
what is still interpreted, so growth in coverage is measurable rather
than asserted.")

(defun %symbol-name-of (object)
  (and (typep object 'autolisp-symbol) (autolisp-symbol-name object)))

(defun %operator-name (form)
  "The operator name of FORM as an upper-case string, or NIL when FORM is
not a call with a symbol in operator position.

Upper-cased because that is what SPECIAL-OPERATOR-NAME does. The reader
interns names upper-case, so this changes nothing for source that was
read; but a symbol interned directly need not be, and dispatching on the
raw name would then disagree with the interpreter about what is a special
operator. Harmless while everything fell back; not harmless now that
calls compile."
  (and (consp form)
       (let ((name (%symbol-name-of (first form))))
         (and name (string-upcase name)))))

(defun %note-fallback (name)
  (push (or name "<not-a-symbol-call>") *transpiler-fallbacks*)
  nil)

;;; --- the LEXICAL fork (lexical-locals-escape-analysis) -------------------
;;;
;;; When *LEXICAL-LOCALS* is non-NIL the transpiler is building a function's
;;; lexical fork: its formals and /-locals live in Common Lisp variables, and
;;; no dynamic frame holds them. That is only sound if nothing can SEE them,
;;; and in AutoLISP everything a function calls can: dynamic scope lets any
;;; callee read or write a caller's local by name, and so do SET, BOUNDP,
;;; VL-SYMBOL-VALUE, EVAL and the interpreter itself -- without re-entering
;;; AutoLISP at all.
;;;
;;; So the rule is not `prove nothing escapes' but `never let anything look
;;; without a frame to look at'. Every place where code outside this body
;;; could run -- a call, SET, an interpreter fallback -- either calls a
;;; builtin AUDITED as unable to look (LEXICALLY-SAFE-CALLEE-P, asked of the
;;; function the name resolves to AT RUN TIME, so a redefinition is caught),
;;; or runs with the locals MATERIALISED: pushed into a real frame with
;;; their current values, and copied back afterwards. Either way the callee
;;; sees exactly what the dynamic fork would have shown it. Correctness does
;;; not depend on the eligibility analysis; the analysis only decides whether
;;; the fork is worth having (*LEXICAL-UNSAFE-SITES*).
;;;
;;; What cannot be materialised is REFUSED (*LEXICAL-REFUSAL*): a local in
;;; operator position (function lookup walks the frames), a FOREACH / LET /
;;; VLAX-FOR rebinding a local's name. Those functions keep the dynamic fork.

(defvar *lexical-locals* nil
  "While transpiling a lexical fork: an alist (AUTOLISP-SYMBOL . CL-VARIABLE)
of the function's formals and /-locals. NIL otherwise.")

(defvar *lexical-refusal* nil
  "Set to a string saying why, when the body uses a local in a way the lexical
fork cannot honour.")

(defvar *lexical-unsafe-sites* 0
  "How many sites of the body would run with the locals materialised. The fork
is built only when there are none: a materialising site is correct, but it
costs more than the frame the fork saves.")

(defun %lexical-variable (symbol)
  (and *lexical-locals* (cdr (assoc symbol *lexical-locals*))))

(defun %lexical-refuse (reason)
  (unless *lexical-refusal* (setf *lexical-refusal* reason))
  nil)

(defun %lexical-materialize (inner context-var)
  "INNER, run with the lexical locals pushed into a real dynamic frame holding
their current values, and each copied back from that frame after INNER returns
-- a callee that SETQs a caller's local must be seen to have done so. On a
non-local exit the frame is popped and nothing is copied: the lexical fork is
being unwound too, and its variables with it.

INNER must not evaluate anything that reads the lexical variables: the frame
is a snapshot, so the caller evaluates arguments FIRST, into temporaries."
  (incf *lexical-unsafe-sites*)
  `(let ((%lexical-materialized nil))
     (unwind-protect
          (progn
            (push-dynamic-frame ,context-var)
            ,@(loop for (symbol . variable) in *lexical-locals*
                    collect `(bind-dynamic-variable ',symbol ,variable ,context-var))
            (setf %lexical-materialized ,inner)
            ,@(loop for (symbol . variable) in *lexical-locals*
                    collect `(setf ,variable (lookup-variable ',symbol ,context-var))))
       (pop-dynamic-frame ,context-var))
     %lexical-materialized))

(defun %lexical-guarded-call (operator function-var context-var argument-vars)
  "The call of FUNCTION-VAR (what OPERATOR resolved to) on ARGUMENT-VARS in a
lexical fork: direct when that function is audited lexically safe, with the
locals materialised otherwise. The test is at RUN TIME -- a DEFUN of `+' after
the fork was built is caught here. Counted as an unsafe site only when OPERATOR
is not safe NOW: the materialising branch of a guard that is expected never to
take it costs nothing."
  (unless (%lexically-safe-now-p operator)
    (incf *lexical-unsafe-sites*))
  `(if (lexically-safe-callee-p ,function-var)
       (call-autolisp-function-in-context ,function-var ,context-var ,@argument-vars)
       ,(let ((*lexical-unsafe-sites* 0))
          (%lexical-materialize
           `(call-autolisp-function-in-context ,function-var ,context-var ,@argument-vars)
           context-var))))

(defun %lexically-safe-now-p (operator)
  "Whether OPERATOR resolves, as the fork is being built, to an audited
lexically safe builtin -- the guess that decides whether the fork is worth
building. Never a correctness decision: the run-time guard is."
  (ignore-errors
   (lexically-safe-callee-p (lookup-function operator (current-evaluation-context)))))

(defun %fallback (form context-var)
  "Compile FORM by handing it back to the interpreter -- with the lexical
locals materialised when building a lexical fork, since the interpreter reads
variables by name."
  (%note-fallback (%operator-name form))
  (if *lexical-locals*
      (%lexical-materialize `(autolisp-eval ',form ,context-var) context-var)
      `(autolisp-eval ',form ,context-var)))

(defun transpile-body (forms context-var)
  "Translate FORMS as an implicit PROGN, yielding the last value — nil for
an empty body, which is what AUTOLISP-EVAL-PROGN yields.

ALWAYS RETURNS A COMPOUND FORM: `(PROGN)' for the empty body, not NIL.
(PROGN) evaluates to NIL, so nothing about the VALUE changes; what changes
is that the result can be spliced into a STATEMENT position -- a LOOP's DO
-- where NIL is not a legal form. WHILE did splice it there, and
`(while (setq i (cdr i)))' with no body compiled into a function that
signalled a Common Lisp error when CALLED
(issues/closed/compiled-loop-with-empty-body.issue).

pjb's fix (2026-08-30), and the better one: the alternative was wrapping
the result at every site that uses a body as a statement, which is a rule
every future loop would have to remember. This way there is nothing to
remember -- a transpiled body is a form."
  (if (null forms)
      '(progn)
      `(progn ,@(mapcar (lambda (form) (transpile-form form context-var)) forms))))

;;; --- open-coded operators -------------------------------------------
;;;
;;; Calling `+' through the full protocol costs an argument list, a
;;; call-stack entry, two HANDLER-CASEs and two APPLYs -- to add two
;;; integers. Measured on this engine: the protocol is about 43 ns a call,
;;; while everything the arithmetic builtins actually DO is about a tenth
;;; of a call-heavy profile. So the win from open-coding is mostly the
;;; CALL, not the operation.
;;;
;;; WHAT MAKES THIS SAFE, and it is the whole design:
;;;
;;;  1. The inline code is a FAST PATH, not a second implementation. It
;;;     covers one narrow case, stated exactly against the builtin it
;;;     shortcuts, and EVERY other case -- other types, out-of-range
;;;     results, wrong arity, and therefore every error and every message
;;;     -- falls through to a normal call of that same builtin. There is
;;;     one implementation of `+'; there is also a shortcut for adding two
;;;     small integers.
;;;
;;;  2. The call site checks, at run time, that the name still resolves to
;;;     the exact builtin whose semantics were open-coded. `+' can be
;;;     redefined with DEFUN, assigned with SETQ, or shadowed by a
;;;     `/'-local; all three work in AutoLISP and all three were checked
;;;     against the engine. In each case the resolved object carries no
;;;     tag, the guard fails, and the ordinary call happens.
;;;
;;;  3. The function is resolved ONCE, exactly as the ordinary call branch
;;;     resolves it, and before the arguments are evaluated -- so an
;;;     undefined function is still signalled before any argument side
;;;     effect, which is the interpreter's order.
;;;
;;; The narrowness is deliberate. AutoLISP `+' is not CL `+': it signals
;;; INTEGER-OVERFLOW outside the 32-bit range, and the relational
;;; operators fold a NON-NUMERIC argument to nil instead of signalling,
;;; which loop idioms depend on. An inline path that quietly got either
;;; wrong would be worse than a slow one, so the guard tests the ARGUMENTS
;;; and, for arithmetic, the RESULT.

(defparameter *open-coded-operators*
  '(;; (NAME TAG . ARITIES-THE-FAST-PATH-IS-WRITTEN-FOR)
    ("+"    :add          1 2 3)
    ("-"    :subtract     1 2 3)
    ("*"    :multiply     1 2 3)
    ("1+"   :add1         1)
    ("1-"   :sub1         1)
    ("<"    :less         2 3)
    (">"    :greater      2 3)
    ("<="   :not-greater  2 3)
    (">="   :not-less     2 3)
    ("CAR"  :car          1)
    ("CDR"  :cdr          1)
    ("NULL" :null         1)
    ("NOT"  :not          1)
    ("ATOM" :atom         1)
    ("LISTP" :listp       1)
    ("ZEROP" :zerop       1)
    ("EQ"   :eq           2)
    ("CONS" :cons         2)
    ("LIST" :list         1 2 3)
    ("="    :numeric-equal    2)
    ("/="   :numeric-distinct 2))
  "Operator name -> the tag its open-codable builtin carries, and the
arities an inline fast path exists for. Any other arity of the same
operator is an ordinary call: the fast paths are written per arity because
the SEMANTICS are per arity -- (- 5) negates and (- 9 4) subtracts.

The other half of this table is *OPEN-CODED-CORE-BUILTINS* in the
builtins, which is what actually stamps the tag onto a subr; the two are
joined by the tag, so neither side can open-code something the other did
not agree to.")

(defun %open-coded-operator (name arity)
  "The open-coding tag for NAME called with ARITY arguments, or NIL."
  (let ((entry (assoc name *open-coded-operators* :test #'string=)))
    (and entry
         (member arity (cddr entry))
         (second entry))))

(defun %open-coded-fast-path (tag arguments block-name)
  "The inline form for TAG over the argument VARIABLES, returning from
BLOCK-NAME when the narrow case it covers applies and falling off its own
end otherwise -- which is how it says `not mine' without having to encode
that in a value. A bare value could not say it: nil and 0 are both
perfectly good AutoLISP results, so no return value is free to mean `no
answer'. Returning from the block also means the fast path allocates
nothing at all, which is most of the point.

Each clause states, against the builtin it shortcuts, exactly which case
it is taking."
  (let ((first-argument (first arguments))
        (second-argument (second arguments)))
    (ecase tag
      ;; ARITHMETIC. BUILTIN-+ is (require-number each) then
      ;; ARITHMETIC-RESULT, and ARITHMETIC-RESULT signals INTEGER-OVERFLOW
      ;; for an integer outside (SIGNED-BYTE 32). So the fast path needs
      ;; both arguments in range AND the result in range; anything else --
      ;; a float, a string, an overflow -- is the builtin's business, and
      ;; goes to the builtin.
      ;; N-ary in the builtin, so N-ary here: (+ a b c) is one fast path
      ;; over three variables, not two nested ones. (+ x) is x, (* x) is
      ;; x, and both still have to pass the range check because the
      ;; builtin's ARITHMETIC-RESULT does.
      ((:add :multiply)
       (%integer-arithmetic-path (ecase tag (:add '+) (:multiply '*))
                                 arguments block-name))
      (:subtract
       ;; (- x) NEGATES; (- x y ...) subtracts the rest from the first.
       ;; Same builtin, two meanings, and CL's - agrees with both -- and
       ;; (- -2147483648) overflows, which the result check catches like
       ;; any other.
       (%integer-arithmetic-path '- arguments block-name))
      (:add1 (%integer-arithmetic-path '1+ (list first-argument) block-name))
      (:sub1 (%integer-arithmetic-path '1- (list first-argument) block-name))
      ;; RELATIONAL. NUMERIC-ORDER-P folds a NON-NUMERIC argument to nil
      ;; rather than signalling -- deliberately: loop guards like
      ;; (while (<= 48 (car chars) 57) ...) depend on it -- and yields the
      ;; interned T symbol, not CL T. Two integers is the narrow case;
      ;; anything else goes to the builtin, which is the only thing that
      ;; knows the rest of that rule.
      ((:less :greater :not-greater :not-less)
       ;; NUMERIC-ORDER-P compares PAIRWISE ALONG the arguments -- (< a b c)
       ;; is (and (< a b) (< b c)) -- which is what CL's n-ary < does too,
       ;; so the whole chain is one form.
       (let ((operator (ecase tag
                         (:less '<) (:greater '>)
                         (:not-greater '<=) (:not-less '>=))))
         `(when (and ,@(mapcar (lambda (argument)
                                 `(typep ,argument '(signed-byte 32)))
                               arguments))
            (return-from ,block-name
              (if (,operator ,@arguments)
                  (autolisp-true-symbol)
                  nil)))))
      ;; = and /= are NOT numeric-only: COMPARISON-EQUAL-P is EQL, then
      ;; number= for two numbers, then STRING= for two strings. Two
      ;; integers is the narrow case where all three agree; a float
      ;; against an integer, or anything with a string in it, goes to the
      ;; builtin, which owns the rest of that rule.
      (:numeric-equal
       `(when (and (typep ,first-argument '(signed-byte 32))
                   (typep ,second-argument '(signed-byte 32)))
          (return-from ,block-name
            (if (= ,first-argument ,second-argument) (autolisp-true-symbol) nil))))
      (:numeric-distinct
       `(when (and (typep ,first-argument '(signed-byte 32))
                   (typep ,second-argument '(signed-byte 32)))
          (return-from ,block-name
            (if (= ,first-argument ,second-argument) nil (autolisp-true-symbol)))))
      ;; CONS and LIST are TOTAL -- BUILTIN-CONS is (cons a b) and
      ;; BUILTIN-LIST returns its &rest list -- so there is no narrow case
      ;; and no guard: the fast path is the whole function. What it saves
      ;; is the call, which for these is most of the cost.
      (:cons
       `(return-from ,block-name (cons ,first-argument ,second-argument)))
      (:list
       `(return-from ,block-name (list ,@arguments)))
      ;; CAR / CDR. The builtin is nil -> nil, cons -> the part, anything
      ;; else -> an error. LISTP is exactly `nil or cons', and CL's CAR
      ;; of NIL is NIL, so the whole non-error domain is one line. A
      ;; string or a number still reaches the builtin and still signals.
      ((:car :cdr)
       (let ((operator (ecase tag (:car 'car) (:cdr 'cdr))))
         `(when (listp ,first-argument)
            (return-from ,block-name (,operator ,first-argument)))))
      ;; TOTAL PREDICATES. AUTOLISP-NULL / -NOT / -ATOM / -LISTP accept
      ;; ANY object and cannot signal, so there is no narrow case to
      ;; guard: the fast path is the whole function.
      ((:null :not)
       `(return-from ,block-name
          (if (null ,first-argument) (autolisp-true-symbol) nil)))
      (:atom
       `(return-from ,block-name
          (if (atom ,first-argument) (autolisp-true-symbol) nil)))
      (:listp
       `(return-from ,block-name
          (if (listp ,first-argument) (autolisp-true-symbol) nil)))
      ;; ZEROP requires a number and signals otherwise, so unlike the
      ;; predicates above it needs its guard.
      (:zerop
       `(when (typep ,first-argument '(signed-byte 32))
          (return-from ,block-name
            (if (zerop ,first-argument) (autolisp-true-symbol) nil))))
      ;; EQ is EQL for a list, a symbol or nil, and for two integers.
      ;; Numbers go by value, strings by their characters, entity names
      ;; by their entity: the builtin owns those rules.
      (:eq
       `(when (or (listp ,first-argument) (listp ,second-argument)
                  (typep ,first-argument 'autolisp-symbol)
                  (typep ,second-argument 'autolisp-symbol)
                  (and (typep ,first-argument '(signed-byte 32))
                       (typep ,second-argument '(signed-byte 32))))
          (return-from ,block-name
            (if (eql ,first-argument ,second-argument)
                (autolisp-true-symbol)
                nil)))))))

(defun %integer-arithmetic-path (operator arguments block-name)
  "The shared shape of the arithmetic fast paths: every argument a 32-bit
integer, the result checked to be one too, and the builtin left to signal
INTEGER-OVERFLOW when it is not."
  `(when (and ,@(mapcar (lambda (argument)
                          `(typep ,argument '(signed-byte 32)))
                        arguments))
     (let ((%open-coded-result (,operator ,@arguments)))
       (when (typep %open-coded-result '(signed-byte 32))
         (return-from ,block-name %open-coded-result)))))

(defun transpile-open-coded-call (form tag arguments context-var)
  "A call to an open-codable operator at an arity it has a fast path for:
the guarded fast path, falling through to an ordinary call of the very
same function.

Note the order. The function is resolved FIRST and the arguments after,
which is what the ordinary call branch does and what the interpreter does
-- an undefined function is signalled before any argument's side effect.
And it is resolved ONCE: the fast path and the fallback both use that one
resolution, so there is no window in which the guard inspects one
definition and the call reaches another.

INTERNED names, not GENSYMs, and this is a hard constraint on everything
this file emits rather than a style choice: a .lap is produced by PRINTING
the transpiled code as source and COMPILE-FILEing it, and the writer
prints with *PRINT-CIRCLE* NIL. An uninterned symbol printed that way
comes out as `#:FN364' at every occurrence, and each of those READS BACK
AS A DIFFERENT SYMBOL -- so the binding and its references come apart and
the artefact does not compile. The existing %VALUE / %TEST / %COND are
interned for the same reason.

Capture is not a risk even so: transpiled user code appears only in the
INIT FORMS, which are outside the scope of these bindings and outside the
block, so a nested open-coded call binds and returns from its own."
  (let* ((function-var '%open-coded-function)
         (block-name '%open-coded)
         (variables (subseq '(%open-coded-arg-1 %open-coded-arg-2 %open-coded-arg-3)
                            0 (length arguments))))
    `(let ((,function-var (resolve-call-operator-function
                           ',(first form) ,context-var))
           ,@(mapcar (lambda (variable argument)
                       (list variable (transpile-form argument context-var)))
                     variables arguments))
       (block ,block-name
         (when (eq (autolisp-open-code-tag ,function-var) ,tag)
           ,(%open-coded-fast-path tag variables block-name))
         ,(if *lexical-locals*
              (%lexical-guarded-call (first form) function-var context-var variables)
              `(call-autolisp-function-in-context
                ,function-var ,context-var ,@variables))))))

(defun %parse-let-bindings-or-nil (binding-list arguments)
  "Parse BINDING-LIST into a list of (SYMBOL INIT-FORM), returning
(values BINDINGS T) when every binding parses and the LET is otherwise
well formed, and (values NIL NIL) when it does not.

The rules are the INTERPRETER'S: PARSE-LET-BINDING is called, inside a
handler, rather than having its accepted shapes -- a bare symbol, a
one- or two-element list -- copied into this file where they could
drift. A NIL second value means `let the interpreter say what is wrong
with this', which it will do in its own words at run time."
  (if (not (and arguments
                (listp binding-list)
                ;; proper, not dotted: LAST of (a . b) is (a . b) itself
                (null (cdr (last binding-list)))))
      (values nil nil)
      (handler-case
          (values (mapcar (lambda (binding)
                            (multiple-value-bind (symbol init)
                                (parse-let-binding binding)
                              (list symbol init)))
                          binding-list)
                  t)
        (error () (values nil nil)))))

(defun transpile-form (form context-var)
  "Translate the AutoLISP FORM into a Common Lisp form evaluating it in
the evaluation context held by the variable CONTEXT-VAR.

Never fails: an unhandled form becomes an interpreter call on itself."
  (cond
    ;; SELF-EVALUATING-RUNTIME-VALUE-P is the interpreter's own answer,
    ;; asked rather than restated here: the compiler must not carry a
    ;; second opinion about which values evaluate to themselves. The
    ;; local predicate this replaces was a SUPERSET -- it called every
    ;; non-cons non-symbol object self-evaluating, where the interpreter
    ;; signals :invalid-form -- so compiled code returned a value where
    ;; interpreted code raised an error.
    ((self-evaluating-runtime-value-p form) `',form)

    ;; T evaluates to ITSELF, whatever it is bound to. Not a special case
    ;; worth arguing with: without it (cond (T ...)) falls through to nil
    ;; in every dialect whose unbound-variable mode is :silent-nil, which
    ;; is every product profile, and silently -- the failure this branch
    ;; exists to prevent (transpiler-t-is-not-self-evaluating.issue).
    ((and (typep form 'autolisp-symbol)
          (string= "T" (autolisp-symbol-name form)))
     `',form)

    ;; A bare symbol is a variable reference. LOOKUP-VARIABLE returns the
    ;; value as its primary value; the interpreter's own unbound-variable
    ;; diagnostic lives behind it, so referencing an unbound name behaves
    ;; identically compiled or interpreted.
    ((typep form 'autolisp-symbol)
     (or (%lexical-variable form)
         `(lookup-variable ',form ,context-var)))

    ;; Neither self-evaluating, nor a symbol, nor a call: the interpreter
    ;; signals :invalid-form here. Hand the form to it rather than invent
    ;; a second diagnostic -- or, worse, quietly return the object.
    ((not (consp form)) (%fallback form context-var))

    (t
     (let ((name (%operator-name form))
           (arguments (rest form)))
       ;; A local in OPERATOR position is looked up as a function through the
       ;; dynamic frames -- (setq g foo) (g 1) calls through the local -- and
       ;; a lexical local is in none. Refused, not materialised.
       (when (%lexical-variable (first form))
         (%lexical-refuse "a local is used in operator position"))
       (cond
         ((null name) (%fallback form context-var))

         ((string= name "QUOTE") `',(first arguments))

         ((string= name "PROGN") (transpile-body arguments context-var))

         ((string= name "IF")
          ;; AutoLISP IF: no else branch yields nil.
          `(if (autolisp-true-p ,(transpile-form (first arguments) context-var))
               ,(transpile-form (second arguments) context-var)
               ,(if (third arguments)
                    (transpile-form (third arguments) context-var)
                    nil)))

         ((string= name "SETQ")
          ;; Pairs, left to right, yielding the LAST value assigned.
          ;; No or an odd argument count is the interpreter's error to signal,
          ;; not ours -- fall back rather than invent a second diagnostic.
          (if (or (null arguments)
                  (oddp (length arguments))
                  (loop for (place) on arguments by #'cddr
                        thereis (or (not (typep place 'autolisp-symbol))
                                    (string= "T" (clautolisp.autolisp-runtime:autolisp-symbol-name place)))))
              (%fallback form context-var)
              `(let ((%value nil))
                 (declare (ignorable %value))
                 ,@(loop with doc = (gethash form *preceding-docs*)
                         for (symbol value-form) on arguments by #'cddr
                         for first-pair-p = t then nil
                         for variable = (%lexical-variable symbol)
                         collect (if variable
                                     `(setf %value
                                            (setf ,variable
                                                  ,(transpile-form value-form context-var)))
                                     `(setf %value
                                            (set-variable ',symbol
                                                          ,(transpile-form value-form context-var)
                                                          ,context-var)))
                         ;; A ;|...|; block before the SETQ documents its
                         ;; FIRST name, as EVAL-SETQ-FORM does -- so a
                         ;; documented top-level SETQ keeps its doc in a .lap.
                         when (and doc first-pair-p (not variable))
                           collect `(set-binding-doc ',symbol '(:variable ,doc)
                                                     ,context-var))
                 %value)))

         ;; AND / OR yield the T SYMBOL or nil -- not the last value, which
         ;; is what a Lisp reflex would write. Matching EVAL-AND-FORM /
         ;; EVAL-OR-FORM exactly.
         ;; The no-argument cases are emitted directly rather than as an
         ;; `if' over a constant: (and) is always true and (or) always
         ;; false, so the general shape would leave a dead branch -- which
         ;; SBCL duly notes, filling the test log with "deleting
         ;; unreachable code". Better codegen is a better answer than
         ;; muffling the note.
         ((string= name "AND")
          (if (null arguments)
              `(intern-autolisp-symbol "T")
              `(if (and ,@(mapcar (lambda (a)
                                    `(autolisp-true-p ,(transpile-form a context-var)))
                                  arguments))
                   (intern-autolisp-symbol "T")
                   nil)))

         ((string= name "OR")
          (if (null arguments)
              nil
              `(if (or ,@(mapcar (lambda (a)
                                   `(autolisp-true-p ,(transpile-form a context-var)))
                                 arguments))
                   (intern-autolisp-symbol "T")
                   nil)))

         ;; WHILE yields the last body value of the last iteration, nil when
         ;; the body never runs -- as EVAL-WHILE-FORM does: the compiler's
         ;; job is to agree with the interpreter. (Both yielded nil until
         ;; while-repeat-return-nil.)
         ((string= name "WHILE")
          (if (null arguments)
              (%fallback form context-var)
              ;; DO takes a COMPOUND form, which TRANSPILE-BODY always
              ;; returns. `(while (setq i (cdr i)))' with no body at all is
              ;; an AutoLISP idiom, not a degenerate case, and it used to
              ;; compile to (LOOP WHILE X DO NIL). See
              ;; issues/closed/compiled-loop-with-empty-body.issue.
              (let ((result (gensym "WHILE-RESULT")))
                `(let ((,result nil))
                   (loop while (autolisp-true-p
                                ,(transpile-form (first arguments) context-var))
                         do (setf ,result ,(transpile-body (rest arguments) context-var)))
                   ,result))))

         ;; REPEAT and FOREACH. Until these two, a compiled function
         ;; containing either ran the WHOLE loop -- body included --
         ;; through the interpreter, because a fallback hands over the
         ;; entire subform. They are the two commonest loops in AutoLISP,
         ;; so that was the largest hole left in what "compiled" meant.
         ;;
         ;; What is emitted is the SHAPE only. Every decision -- the count
         ;; check and its diagnostic, the sequence check, and FOREACH's
         ;; rule for giving the variable its value -- is a call to the
         ;; runtime function the INTERPRETER calls for the same thing. The
         ;; alternative was restating them here, and a second statement of
         ;; a rule is a second thing that can be wrong.
         ((string= name "REPEAT")
          ;; (repeat COUNT body...) yields the final body value, nil when
          ;; the body never runs -- as EVAL-REPEAT-FORM does.
          (if (null arguments)
              (%fallback form context-var)
              (let ((result (gensym "REPEAT-RESULT")))
                `(let ((,result nil))
                   (loop repeat (check-repeat-count
                                 ,(transpile-form (first arguments) context-var))
                         do (setf ,result ,(transpile-body (rest arguments) context-var)))
                   ,result))))

         ((string= name "FOREACH")
          ;; (foreach NAME LIST body...) yields the LAST BODY VALUE -- or,
          ;; for an EMPTY BODY, the dialect-resolved value that
          ;; FOREACH-EMPTY-BODY-RESULT returns (nil per the spec/AutoCAD,
          ;; the list under --dialect bricscad;
          ;; foreach-empty-body-return-diverges.issue) -- the same function
          ;; the interpreter calls, so the two forks cannot drift. The
          ;; arity and the binding name are checked HERE because both are
          ;; literal: a malformed FOREACH falls back and the interpreter
          ;; signals, rather than this file growing a second copy of that
          ;; error.
          (when (%lexical-variable (first arguments))
            (%lexical-refuse "FOREACH rebinds a local"))
          (cond
            ((not (and (>= (length arguments) 2)
                       (typep (first arguments) 'autolisp-symbol)
                       (string/= "T" (clautolisp.autolisp-runtime:autolisp-symbol-name (first arguments)))))
             (%fallback form context-var))
            ((cddr arguments)
             ;; The list form is evaluated outside the loop's frame, as the
             ;; interpreter does.
             `(let* ((%foreach-sequence
                      ,(transpile-form (second arguments) context-var))
                     (%foreach-result (foreach-initial-result %foreach-sequence)))
                (unwind-protect
                     (progn
                       (push-dynamic-frame ,context-var)
                       (do-foreach-elements (%foreach-element %foreach-sequence)
                         (bind-foreach-variable ',(first arguments)
                                                %foreach-element
                                                ,context-var)
                         (setf %foreach-result
                               ,(transpile-body (cddr arguments) context-var))))
                  (pop-dynamic-frame ,context-var))
                %foreach-result))
            (t
             ;; No body: run the loop for its (discarded) bindings, then
             ;; return the dialect-resolved body-less value.
             `(let ((%foreach-sequence
                     ,(transpile-form (second arguments) context-var)))
                (foreach-initial-result %foreach-sequence)
                (unwind-protect
                     (progn
                       (push-dynamic-frame ,context-var)
                       (do-foreach-elements (%foreach-element %foreach-sequence)
                         (bind-foreach-variable ',(first arguments)
                                                %foreach-element
                                                ,context-var)))
                  (pop-dynamic-frame ,context-var))
                (foreach-empty-body-result %foreach-sequence ,context-var)))))

         ((string= name "LET")
          ;; BricsCAD V26's undocumented CL-style LET, vendor-confirmed.
          ;; Worth open-coding for the same reason FOREACH was, and it is
          ;; not the speed: a fallback hands the interpreter the WHOLE
          ;; SUBFORM, so a LET falling back took ITS ENTIRE BODY with it.
          ;; A compiled function whose work sat inside a LET was running
          ;; that work interpreted.
          ;;
          ;; PARALLEL BINDING, which is the rule that makes the shape:
          ;; every init-form is evaluated in the ENCLOSING scope BEFORE
          ;; any of the names is bound -- (setq x 10) (let ((x 1) (y x))
          ;; (list x y)) gives (1 10), not (1 1). Hence the values are
          ;; collected into a list first and the frame is pushed only
          ;; afterwards; binding as we went would quietly make it LET*,
          ;; which BricsCAD does NOT have.
          ;;
          ;; The dialect WARNING is emitted at run time, not here. Which
          ;; dialect is in force can change during a run (*AUTOLISP-DIALECT*
          ;; is a variable), so a warning decided at transpile time would
          ;; be the wrong warning for a later call -- and would differ
          ;; between the compiled and interpreted paths, which is the one
          ;; thing this compiler may not do.
          ;;
          ;; Malformed binding lists go to the interpreter untouched:
          ;; PARSE-LET-BINDING is ASKED whether each binding parses, in a
          ;; handler, rather than having its rules restated here.
          (let ((binding-list (first arguments)))
            (multiple-value-bind (bindings well-formed)
                (%parse-let-bindings-or-nil binding-list arguments)
              (when (some (lambda (b) (%lexical-variable (first b))) bindings)
                (%lexical-refuse "LET rebinds a local"))
              (if (not well-formed)
                  (%fallback form context-var)
                  `(progn
                     ;; after the shape checks, before any init runs --
                     ;; the interpreter's order, kept
                     (check-let-available ',binding-list)
                     (let ((%let-values
                             (list ,@(mapcar (lambda (b)
                                               (transpile-form (second b) context-var))
                                             bindings))))
                       (unwind-protect
                            (progn
                              (push-dynamic-frame ,context-var)
                              ,@(loop for b in bindings
                                      for i from 0
                                      collect `(bind-dynamic-variable
                                                ',(first b)
                                                (nth ,i %let-values)
                                                ,context-var))
                              ,(transpile-body (rest arguments) context-var))
                         (pop-dynamic-frame ,context-var))))))))

         ((string= name "FUNCTION")
          ;; FUNCTION is the interpreter's EVAL-FUNCTION-FORM, called at
          ;; run time. What it yields depends on the dialect ACTIVE THEN,
          ;; which *AUTOLISP-DIALECT* can change after this is compiled:
          ;; the designator itself (late resolution: a symbol is resolved
          ;; against the dynamic chain when APPLY finally runs) under
          ;; every dialect but BricsCAD's, where (function f) is f's
          ;; function, resolved now, and (function (lambda ...)) the
          ;; function the LAMBDA makes (type-of-defun-subr-or-usubr).
          ;; So it is not folded into a constant here, and this file
          ;; gets no second opinion about a valid designator or the
          ;; error text.
          `(eval-function-form ',arguments ,context-var))

         ((string= name "LAMBDA")
          ;; The closure is built by the interpreter's own
          ;; EVAL-LAMBDA-FORM: it captures CONTEXT as the environment,
          ;; checks the arity and warns about a `/' where AutoLISP wants
          ;; none, and every one of those is behaviour rather than
          ;; mechanism. Calling it is the whole translation -- what is
          ;; saved is the dispatch, not the work.
          ;;
          ;; WHAT THIS DOES NOT DO, since the number here is small and
          ;; someone will wonder: it does not compile the lambda's BODY.
          ;; It does not need to. EVAL-LAMBDA-FORM returns an ordinary
          ;; USUBR, with the CALL-COUNT and COMPILED-BODY slots every
          ;; other function has, so a hot lambda body crosses the
          ;; threshold and is compiled exactly like a DEFUN's.
          ;;
          ;; The case that stays interpreted is a LAMBDA EVALUATED IN A
          ;; LOOP: each iteration builds a NEW usubr whose call count
          ;; starts at zero, so it never reaches the threshold however
          ;; hot the loop is. That is worth its own item rather than a
          ;; silent half-fix here -- see lambda-in-a-loop-never-compiles
          ;; in the issues.
          ;; ONE SITE PER LAMBDA FORM IN THE CODE, via LOAD-TIME-VALUE,
          ;; so every closure this form builds shares one compilation
          ;; decision. Without it a LAMBDA IN A LOOP mints a fresh
          ;; closure per iteration and the decision is retaken on each:
          ;; never compiled at the default threshold, and recompiled
          ;; once per iteration at threshold 1 -- 440x slower than
          ;; interpreting the same loop, measured.
          ;;
          ;; LOAD-TIME-VALUE and not a transpile-time literal, because a
          ;; .lap is transpiled code PRINTED AS SOURCE and compiled
          ;; again: a struct baked in as a literal would have to print
          ;; and read back, and this way the site is simply made once
          ;; when the compiled code is loaded, however it got there.
          ;;
          ;; The site is the one the RUNTIME keys on this form's source
          ;; (LAMBDA-SOURCE-SITE), so the closures a DEFUN built while it
          ;; was still INTERPRETED and those its compiled body builds are
          ;; one decision, not two (function-lambda-designator-
          ;; recompiled-per-call). Compiled in memory, ',ARGUMENTS is the
          ;; very cons the interpreter saw; read back from a .lap it is a
          ;; copy, which only means a site of its own -- held by this
          ;; LOAD-TIME-VALUE, so the weak table losing the copy loses
          ;; nothing. MAKE-USUBR-SITE stays as the fallback for a Lisp
          ;; without weak tables.
          `(eval-lambda-form ',arguments ,context-var
                             (load-time-value
                              (or (lambda-source-site ',arguments)
                                  (make-usubr-site))
                              t)))

         ((string= name "SET")
          ;; (set PLACE VALUE) -- SETQ with the place form EVALUATED,
          ;; which is the whole difference and the reason it cannot be
          ;; folded to a SETQ: the name is not known until run time.
          ;;
          ;; The two forms are emitted as ARGUMENTS, so Common Lisp's
          ;; left-to-right argument order gives the interpreter's order
          ;; for free -- place first, then value -- and the symbol check
          ;; happens after both, inside SET-AUTOLISP-PLACE, exactly
          ;; where the interpreter does it. Getting that order from the
          ;; host rather than restating it is the point.
          (cond
            ((/= 2 (length arguments)) (%fallback form context-var))
            ;; In a lexical fork the place is a name known only at run time
            ;; -- (set 'x 5) may well name a local -- so the assignment runs
            ;; against materialised locals, after both operands are evaluated.
            (*lexical-locals*
             `(let ((%set-place ,(transpile-form (first arguments) context-var))
                    (%set-value ,(transpile-form (second arguments) context-var)))
                ,(%lexical-materialize
                  `(set-autolisp-place %set-place %set-value ,context-var)
                  context-var)))
            (t
             `(set-autolisp-place
               ,(transpile-form (first arguments) context-var)
               ,(transpile-form (second arguments) context-var)
               ,context-var))))

         ((string= name "VLAX-FOR")
          ;; (vlax-for NAME COLLECTION body...) over an ActiveX
          ;; collection. THE LAST FORM THAT TOOK A BODY WITH IT when it
          ;; fell back, and the one where that hurt most in practice:
          ;; Visual LISP automation is written as a vlax-for over a
          ;; collection with the real work inside, so a compiled
          ;; function doing COM work was running all of it interpreted.
          ;;
          ;; The MEMBERS come from the interpreter's own path -- the
          ;; collection is evaluated and handed to
          ;; VLAX-COLLECTION-ITEMS, which consults the hook the builtins
          ;; layer installs, because the runtime cannot reach the host
          ;; COM protocol and the compiler certainly cannot. The
          ;; unavailable-COM diagnostic stays there too.
          ;;
          ;; The binding is BIND-FOREACH-VARIABLE, the same function
          ;; FOREACH calls -- one rule, one place. It is asserted by
          ;; analogy rather than by a vendor probe; see
          ;; issues/closed/vlax-for-binding-rule-unprobed.issue.
          ;; The collection hook reaches the host's COM layer, which this
          ;; file cannot audit: no lexical fork around a VLAX-FOR.
          (when *lexical-locals*
            (%lexical-refuse "VLAX-FOR"))
          (if (and (>= (length arguments) 3)
                   (typep (first arguments) 'autolisp-symbol))
              `(let* ((%vlax-result nil)
                      ;; the support check FIRST, then the
                      ;; collection form -- the interpreter's
                      ;; order, and PROGN is what keeps it
                      (%vlax-collection (progn
                                          (check-vlax-collection-support)
                                          ,(transpile-form (second arguments) context-var)))
                      (%vlax-items (vlax-collection-items %vlax-collection)))
                 (if (eq :none %vlax-items)
                     %vlax-collection
                     (unwind-protect
                          (progn
                            (push-dynamic-frame ,context-var)
                            (dolist (%vlax-element %vlax-items %vlax-result)
                              (bind-foreach-variable ',(first arguments)
                                                     %vlax-element
                                                     ,context-var)
                              (setf %vlax-result
                                    ,(transpile-body (cddr arguments) context-var))))
                       (pop-dynamic-frame ,context-var))))
              (%fallback form context-var)))

         ((string= name "COND")
          ;; A clause with only a test yields the test's value; otherwise
          ;; the clause body's last value. No clause taken yields nil.
          ;; A clause that is no proper list is the interpreter's.
          (if (not (clautolisp.autolisp-runtime:cond-clauses-proper-p arguments))
              (%fallback form context-var)
          `(block %cond
             ,@(mapcar
                (lambda (clause)
                  (if (consp clause)
                      `(let ((%test ,(transpile-form (first clause) context-var)))
                         (when (autolisp-true-p %test)
                           (return-from %cond
                             ,(if (rest clause)
                                  (transpile-body (rest clause) context-var)
                                  '%test))))
                      `(progn ,(%fallback clause context-var))))
                arguments)
             nil)))

         ;; A form whose operator names a special operator has UNEVALUATED
         ;; operands -- (defun f (x) ...) -- so it must never reach the
         ;; call branch below, where those operands would be evaluated as
         ;; arguments. KNOWN-SPECIAL-OPERATOR-P is the runtime's own
         ;; answer, and it is the same question the debugger's
         ;; instrumenter asks (spec 5.3); asking it beats keeping a list
         ;; here that would drift the first time an operator is added.
         ;;
         ;; The table IS extensible at run time -- REGISTER-SPECIAL-OPERATOR
         ;; is how the debugger installs its poll point -- so this reads
         ;; the table as it stands at transpile time. Registration happens
         ;; when a system loads, long before user code is compiled, so
         ;; that is sound; an operator registered AFTER a form was
         ;; compiled would not be seen by that form.
         ;; %CLAL-POLL -- the node the debugger weaves around every
         ;; instrumentable form. THE seam between the two transpiler
         ;; variants pjb asked for, and the reason there can be two.
         ;;
         ;; It is a registered special operator, so without this branch
         ;; it falls to the one below and hands the interpreter the whole
         ;; form -- and since the OUTERMOST node of an instrumented body
         ;; wraps the entire body, compiling an instrumented function
         ;; would produce a single call to AUTOLISP-EVAL and gain
         ;; precisely nothing. Compiling instrumented code means
         ;; open-coding this node; there is no other way in.
         ;;
         ;; What is emitted is NOT a reimplementation of the poll
         ;; protocol. The shadow stack, the :BEFORE/:AFTER poll points,
         ;; form-level jumps and the CLAL-POLL-RETURN restart stay in the
         ;; debugger, in the one function EVAL-POLL-FORM also calls; all
         ;; that changes is how the value inside it is produced --
         ;; interpreted there, compiled here. A second copy of that
         ;; protocol would be a debugger that steps differently depending
         ;; on whether a function happened to be hot.
         ;;
         ;; The shape is checked rather than assumed: FID and FORM-ID are
         ;; host integers written by WRAP-POLL, so anything else is not a
         ;; woven node and belongs to the interpreter.
         ((and (string= name +poll-operator-name+)
               (= 3 (length arguments))
               (integerp (first arguments))
               (integerp (second arguments)))
          `(call-with-compiled-poll-point
            ,(first arguments) ,(second arguments) ,context-var
            (lambda () ,(transpile-form (third arguments) context-var))))

         ((known-special-operator-p name) (%fallback form context-var))

         ;; An operator with an inline fast path, called with the arity
         ;; that path is written for. Anything else about it -- a
         ;; different arity, a shadowed name, a redefinition -- goes
         ;; through the ordinary call below or through the guard.
         ((%open-coded-operator name (length arguments))
          (transpile-open-coded-call form
                                     (%open-coded-operator name (length arguments))
                                     arguments context-var))

         (t
          ;; THE CALL.
          ;;
          ;; Order: the interpreter resolves the function FIRST and
          ;; evaluates the arguments AFTER (LOOKUP-FUNCTION, then a MAPCAR
          ;; over the arguments), so an undefined function is signalled
          ;; before any argument's side effects happen. Common Lisp's
          ;; left-to-right argument evaluation reproduces that order
          ;; exactly -- provided the resolution stays in the first
          ;; argument position, which is why it is written inline here
          ;; rather than hoisted into a LET.
          ;;
          ;; Entry point: CALL-AUTOLISP-FUNCTION-IN-CONTEXT, not FUNCALL.
          ;; It is the interpreter's own, so TRACE, the :subr/:usubr call
          ;; stack frames, the debugger's two-bodies dispatch and the
          ;; host-error wrapping all keep working through compiled code
          ;; with no second implementation of any of them. What compiled
          ;; code drops is the per-form (:eval . form) frame AUTOLISP-EVAL
          ;; pushes -- that cons per evaluated form is precisely the cost
          ;; being removed -- so backtraces through compiled code show
          ;; function frames but not intermediate form frames. Restoring
          ;; them is the instrumented variant's job, not this one's.
          (if *lexical-locals*
              ;; In a lexical fork the call is GUARDED: resolved first and
              ;; the arguments after (the same order as below), into
              ;; variables, so that a materialising call snapshots the locals
              ;; AFTER its arguments ran -- (foo (setq x 1)) must show foo the
              ;; new x. The init forms are evaluated outside these bindings
              ;; (LET, not LET*), so a nested call's own temporaries cannot
              ;; be confused with these.
              (let ((argument-vars
                      (loop for i from 1 to (length arguments)
                            collect (intern (format nil "%LEXICAL-ARG-~D" i)
                                            :clautolisp.autolisp-compiler))))
                `(let ((%lexical-function
                         (resolve-call-operator-function ',(first form) ,context-var))
                       ,@(mapcar (lambda (variable argument)
                                   (list variable (transpile-form argument context-var)))
                                 argument-vars arguments))
                   ,(%lexical-guarded-call (first form) '%lexical-function
                                           context-var argument-vars)))
              `(call-autolisp-function-in-context
                (resolve-call-operator-function ',(first form) ,context-var)
                ,context-var
                ,@(mapcar (lambda (argument) (transpile-form argument context-var))
                          arguments)))))))))

(defun compile-autolisp-form (form)
  "Compile FORM into a function of one argument (the evaluation context)
that evaluates it. The counterpart of (autolisp-eval FORM context), and
the thing the equivalence test compares against."
  (let ((*transpiler-fallbacks* nil))
    (values (with-muffled-host-compiler
              (compile nil `(lambda (%context)
                              (declare (ignorable %context))
                              ,(transpile-form form '%context))))
            *transpiler-fallbacks*)))

(defun transpiler-coverage (form)
  "The operator names FORM would fall back on, newest first. For the
coverage test and for deciding what the next slice should handle."
  (let ((*transpiler-fallbacks* nil))
    (transpile-form form '%context)
    *transpiler-fallbacks*))
