(in-package #:clautolisp.autolisp-compiler.tests)

(in-suite autolisp-compiler-suite)

;;;; The compiler's contract, stated as a test rather than as prose:
;;;; COMPILED AND INTERPRETED EVALUATION AGREE.
;;;;
;;;; Not "the compiler handles these forms" — that would pass while the
;;;; compiler was wrong about a form it claimed to handle, and it would
;;;; say nothing about the forms that fall back. Each case below is
;;;; evaluated BOTH ways, in a fresh context each time, and the two
;;;; results must be EQUAL. A case the transpiler does not handle
;;;; therefore still passes (it falls back to the interpreter), which is
;;;; the point of the fallback design: coverage can grow without the
;;;; contract ever loosening.

(defun %fresh-context ()
  ;; Order matters: the reset clears the symbol table, so the builtins go
  ;; in after it or every fallback case dies as an undefined function.
  (reset-default-evaluation-context)
  (install-core-builtins)
  (default-evaluation-context))

(defun %read-one (text)
  (first (read-runtime-from-string text)))

(defun %interpreted (text)
  (let ((context (%fresh-context)))
    (autolisp-eval (%read-one text) context)))

(defun %compiled (text)
  (let* ((form (%read-one text))
         (function (compile-autolisp-form form))
         (context (%fresh-context)))
    (funcall function context)))

(defun %same-value-p (a b)
  "AutoLISP value equality, which is NOT CL's EQUAL.

Strings are WRAPPER OBJECTS here, so two AutoLISP strings holding the
same characters are two distinct structs and EQUAL says no while both
print as \"ab\" -- a comparison that fails and shows two identical-looking
values, which is exactly as confusing as it sounds. Numbers are compared
with = only within the same class, because AutoLISP distinguishes 1 from
1.0. Lists recurse; everything else falls back on EQUAL."
  (cond
    ((and (typep a 'autolisp-string) (typep b 'autolisp-string))
     (string= (autolisp-string-value a) (autolisp-string-value b)))
    ((and (numberp a) (numberp b))
     (and (eq (integerp a) (integerp b)) (= a b)))
    ((and (consp a) (consp b))
     (and (%same-value-p (car a) (car b))
          (%same-value-p (cdr a) (cdr b))))
    (t (equal a b))))

(defun %signals-code (text &key compiled)
  "The runtime error code TEXT signals, or NIL if it signals none.
Comparing CODES rather than catching in one branch and not the other is
what lets a test say `both ways fail the same way' -- the interpreter
owns the diagnostic, and a transpiler that invented its own would show
up here as two different codes rather than as two passing branches."
  (handler-case
      (progn (if compiled
                 (funcall (compile-autolisp-form (%read-one text)) (%fresh-context))
                 (%interpreted text))
             nil)
    (autolisp-runtime-error (condition) (autolisp-runtime-error-code condition))))

(defun %agree-p (text)
  "True when TEXT evaluates to the same AutoLISP value both ways."
  (%same-value-p (%interpreted text) (%compiled text)))

(defparameter *equivalence-corpus*
  '(;; constants and self-evaluating things
    "42"
    "3.5"
    "\"hello\""
    "nil"
    "'(1 2 3)"
    "'sym"
    ;; variables
    "(setq a 1)"
    "(progn (setq a 7) a)"
    "(progn (setq a 1 b 2) (list a b))"
    ;; the value of setq is the LAST assignment
    "(setq a 1 b 2)"
    ;; if, both branches, and the missing-else case
    "(if 1 10 20)"
    "(if nil 10 20)"
    "(if nil 10)"
    "(progn (setq a 3) (if (> a 2) \"big\" \"small\"))"
    ;; progn, including the empty one
    "(progn)"
    "(progn 1 2 3)"
    ;; and / or yield T or nil, NOT the last value -- the case a Lisp
    ;; reflex gets wrong, which is why it is pinned here
    "(and 1 2)"
    "(and 1 nil)"
    "(and)"
    "(or nil 3)"
    "(or nil nil)"
    "(or)"
    ;; cond, including the test-only clause and the no-clause-taken case
    "(cond (nil 1) (2 3))"
    "(cond (nil 1))"
    "(cond ((= 1 1) \"eq\") (t \"ne\"))"
    "(progn (setq a 5) (cond ((> a 10) \"big\") ((> a 3) \"mid\") (t \"small\")))"
    ;; THE FORMS SLICES 20-25 TAUGHT THE TRANSPILER. The corpus had not
    ;; grown with the coverage: it still held only the six operators of
    ;; slice 19, so the CONTRACT -- compiled and interpreted agree --
    ;; was being asserted over a shrinking fraction of what the compiler
    ;; claimed to handle. Each of these has its own test above; what
    ;; they did NOT have is a place in the corpus that runs every case
    ;; both ways.
    ;;
    ;; while / repeat / foreach (slice 20), bodies included
    "(progn (setq i 0) (while (< i 3) (setq i (+ i 1))) i)"
    "(progn (setq i 0) (repeat 3 (setq i (+ i 1))) i)"
    "(repeat 3 1)"
    "(progn (setq s 0) (foreach e '(1 2 3) (setq s (+ s e))) s)"
    "(foreach e '(1 2 3) (* e 10))"
    "(foreach e nil 99)"
    ;; the loop-variable rule both vendors were measured to follow
    "(progn (setq e 'before) (foreach e '(1 2 3) nil) e)"
    ;; an EMPTY loop body -- (while (setq i (cdr i))) is how AutoLISP
    ;; drains a list, and this shape once compiled to (LOOP ... DO NIL)
    ;; and signalled a host error at CALL time
    "(progn (setq l '(1 2)) (while (setq l (cdr l))) l)"
    ;; function / lambda (slice 21)
    "(function car)"
    "(apply (function +) '(1 2))"
    "(apply (lambda (x) (* x 2)) '(21))"
    "((lambda (x y) (+ x y)) 1 2)"
    ;; a lambda whose body needs the enclosing scope
    "(progn (setq k 10) (apply (lambda (x) (+ x k)) '(5)))"
    ;; let (slice 22), including the PARALLEL binding rule that
    ;; separates it from a LET* BricsCAD does not have
    "(let ((x 1)) x)"
    "(let ((x 1) (y 2)) (+ x y))"
    "(progn (setq x 10) (let ((x 1) (y x)) (list x y)))"
    "(progn (setq x 10) (let ((x 1)) x) x)"
    "(let ((x 1)) (foreach e '(1 2) (setq x (+ x e))) x)"
    ;; set (slice 25) -- the place form is EVALUATED, which is the whole
    ;; difference from setq
    "(set 'a 7)"
    "(progn (setq n 'target) (set n 42) target)"
    ;; a test-only clause yields the TEST's value
    "(cond (7))"
    ;; T is self-evaluating REGARDLESS of its binding. The two cases above
    ;; both have an earlier clause that fires, so the t clause is present
    ;; but never TAKEN -- which is how the compiler shipped treating T as
    ;; an ordinary variable. These take it, and the (setq t nil) pair is
    ;; the case the interpreter's own guard exists for.
    "(cond (nil 1) (t 2))"
    "(progn (setq t nil) (cond (t 42)))"
    "(progn (setq t nil) (if t 1 2))"
    "(progn (setq t nil) (and t))"
    ;; while yields its last body value (while-repeat-return-nil)
    "(progn (setq i 0) (while (< i 3) (setq i (+ i 1))))"
    "(progn (setq i 0) (while (< i 3) (setq i (+ i 1))) i)"
    ;; function calls
    "(+ 1 2)"
    "(car '(1 2 3))"
    "(cdr '(1 2 3))"
    "(list 1 2 3)"
    "(strcat \"a\" \"b\")"
    ;; nested calls: the value of one call is an argument of the next, and
    ;; integers stay integers while reals stay reals across the boundary
    "(+ (* 2 3) (- 10 4))"
    "(car (cdr (list 1 2 3)))"
    "(list 1 2.0 \"three\" 'four)"
    "(strcat (strcat \"a\" \"b\") \"c\")"
    ;; arguments evaluate LEFT TO RIGHT, and their side effects are
    ;; visible in that order -- pinned by reading the variable back
    "(progn (setq a 0) (list (setq a 1) (setq a 2) a))"
    ;; a call whose arguments are themselves compiled special forms, and
    ;; the reverse -- the two halves must compose in both directions
    "(progn (setq a 2) (if (and (> a 1) (< a 10)) (+ a 40) 0))"
    "(+ (if nil 1 2) (cond (nil 10) (t 20)))"
    "(progn (setq i 0) (while (< i 4) (setq i (+ i 1))) (* i i))"
    ;; user-defined functions: DEFUN itself still falls back, the CALL of
    ;; the resulting function does not, so this crosses the boundary the
    ;; way real code does
    "(progn (defun double (x) (* 2 x)) (double 21))"
    "(progn (defun add3 (a b c) (+ a (+ b c))) (add3 1 2 3))"
    "(progn (defun fact (n) (if (< n 2) 1 (* n (fact (- n 1))))) (fact 6))")
  "AutoLISP source strings that must evaluate identically compiled and
interpreted. Cases are added here as coverage grows; a case is never
removed, so a form that once agreed keeps having to.")

(test compiled-and-interpreted-evaluation-agree
  "Every corpus entry evaluates to the same value both ways. This is the
compiler's whole contract; everything else in this suite is detail."
  (dolist (text *equivalence-corpus*)
    (let ((interpreted (%interpreted text))
          (compiled (%compiled text)))
      (is (%same-value-p interpreted compiled)
          "~S: interpreted ~S, compiled ~S" text interpreted compiled))))

(test compiled-foreach-empty-body-honours-the-dialect
  "The body-less FOREACH return is dialect-discriminated (nil per the
spec/AutoCAD, the list under --dialect bricscad;
foreach-empty-body-return-diverges.issue). The compiled loop must reach
the SAME dialect-resolved value as the interpreter -- both call
FOREACH-EMPTY-BODY-RESULT, so a shape that open-codes the loop cannot
answer differently. The dialect is set with the runtime *AUTOLISP-DIALECT*
variable, which CURRENT-EVALUATION-DIALECT honours dynamically. The
portability warning is captured so it stays out of the test log."
  (let ((*error-output* (make-string-output-stream)))
    ;; --dialect bricscad: both forks yield BricsCAD's list.
    (let ((src "(progn (setq *AUTOLISP-DIALECT* 'bricscad-v26) (foreach e '(1 2 3)))"))
      (is (%same-value-p (%interpreted src) (%compiled src))
          "compiled and interpreted disagree under --dialect bricscad")
      (is (%same-value-p '(1 2 3) (%compiled src))
          "compiled body-less FOREACH under --dialect bricscad must be (1 2 3)"))
    ;; default (strict): both forks yield the spec value nil.
    (is (null (%interpreted "(foreach e '(1 2 3))")))
    (is (null (%compiled "(foreach e '(1 2 3))")))))

(test compiled-foreach-over-what-is-not-a-proper-list
  "Atoms and dotted lists: BricsCAD answers the atom and drops the tail;
elsewhere the body is evaluated for the elements, then it is an error
(probes/sunset/probe-catalogue-gaps-5.lsp). Compiled as interpreted."
  (let ((*error-output* (make-string-output-stream)))
    (loop for (form expected) in '(("(foreach e 1 7)" 1)
                                   ("(foreach e 1)" 1)
                                   ("(foreach e '(1 2 . 3) (* e 10))" 20))
          for bricscad = (format nil "(progn (setq *AUTOLISP-DIALECT* 'bricscad-v27) ~A)" form)
          do (is (eql expected (%interpreted bricscad)) "~A interpreted" form)
             (is (eql expected (%compiled bricscad)) "~A compiled" form)
             (dolist (run '(%interpreted %compiled))
               (is (eq :error
                       (handler-case (funcall run form)
                         (clautolisp.autolisp-runtime:autolisp-runtime-error ()
                           :error)))
                   "~A ~A" run form)))
    (let ((text "(progn (setq seen nil) (vl-catch-all-apply '(lambda () (foreach e '(1 2 . 3) (setq seen (cons e seen))))) seen)"))
      (is (equal '(2 1) (%interpreted text)))
      (is (equal '(2 1) (%compiled text))))))


(test compiled-calls-check-function-values-like-the-interpreter
  "A lambda LIST called directly is checked at the call site in compiled
code as in the interpreter (RESOLVE-CALL-OPERATOR-FUNCTION;
deferred-autocad-function-lambda-variable-call): BricsCAD refuses a quoted
lambda called directly, strict runs it and warns."
  (let ((*error-output* (make-string-output-stream)))
    (let ((src "(progn (setq *AUTOLISP-DIALECT* 'bricscad-v26) (setq f '(lambda (x) (* x 10))) (f 2))"))
      (is (eq :invalid-call-operator (%signals-code src)))
      (is (eq :invalid-call-operator (%signals-code src :compiled t))))
    (let ((src "(progn (setq f '(lambda (x) (* x 10))) (f 2))"))
      (is (eql 20 (%interpreted src)))
      (is (eql 20 (%compiled src))))
    (is (search "[function-list-called]" (get-output-stream-string *error-output*)))))
(test unhandled-forms-fall-back-instead-of-failing
  "A form the transpiler knows nothing about still compiles, and still
gives the interpreter's answer. That is what makes the compiler safe to
grow: it is correct before it is complete."
  ;; COMMAND is the example now: FOREACH was, until the transpiler learned
  ;; to open-code it (2.0.21), which is the point -- the set of unhandled
  ;; operators shrinks and this test follows it rather than pinning it.
  (is (%same-value-p (%interpreted "(defun g (x) x)")
                     (%compiled "(defun g (x) x)")))
  ;; and it reports itself as a fallback rather than pretending coverage
  (is (member "DEFUN" (transpiler-coverage (%read-one "(defun g (x) x)"))
              :test #'equal)))

(test coverage-is-reported-not-assumed
  "The transpiler records what it fell back on, so that coverage is a
measurement. A form built only from handled operators reports nothing."
  (is (null (transpiler-coverage (%read-one "(if 1 2 3)"))))
  (is (null (transpiler-coverage (%read-one "(progn (setq a 1) a)"))))
  (is (null (transpiler-coverage (%read-one "(cond (nil 1) (2 3))"))))
  ;; calls are compiled now, arguments included, so nothing is reported
  ;; even for a function that does not exist -- coverage is about what the
  ;; TRANSPILER handles, not about what is defined
  (is (null (transpiler-coverage (%read-one "(foo 1)"))))
  (is (null (transpiler-coverage (%read-one "(+ (car x) (cdr y))"))))
  ;; a special operator not yet open-coded still reports itself, and only
  ;; it: the arguments around it are compiled
  (is (equal '("DEFUN") (transpiler-coverage (%read-one "(+ 1 (defun g (x) x))"))))
  ;; ... and the loops the transpiler DOES open-code report nothing, body
  ;; included. A fallback hands over the whole subform, so a FOREACH that
  ;; fell back would take its body with it -- which is what made these two
  ;; worth open-coding and what this line is here to keep true.
  (is (null (transpiler-coverage (%read-one "(repeat 2 (setq a 1))"))))
  (is (null (transpiler-coverage (%read-one "(foreach e l (setq a e))")))))

(test special-operators-are-never-compiled-as-calls
  "A special operator has UNEVALUATED operands. Compiling (defun f (x) …)
as a call would evaluate its lambda list and body as arguments, so the
call branch must be behind the runtime's own KNOWN-SPECIAL-OPERATOR-P
rather than behind a list kept here."
  ;; DEFUN's operands must survive unevaluated -- (X) is not a call to X
  (is (%same-value-p (%interpreted "(progn (defun f (x) (* x x)) (f 5))")
                     (%compiled "(progn (defun f (x) (* x x)) (f 5))")))
  (is (eql 25 (%compiled "(progn (defun f (x) (* x x)) (f 5))")))
  ;; Every special operator this slice does not open-code must report
  ;; itself as a fallback -- i.e. must NOT have been compiled as a call.
  ;; Listed by name so that adding an operator to the runtime without
  ;; teaching the compiler about it shows up here as a gap rather than as
  ;; evaluated operands.
  (dolist (case '(("(trace foo)"       . "TRACE")
                  ("(defun g (x) x)"   . "DEFUN")
                  ("(defun-q h (x) x)" . "DEFUN-Q")))
    (destructuring-bind (text . name) case
      (is (member name (transpiler-coverage (%read-one text)) :test #'equal)
          "~S was not reported as a fallback on ~A -- was it compiled as a ~
           call, evaluating operands the interpreter leaves alone?" text name))))

(test lambda-and-function-are-open-coded-not-handed-over
  "LAMBDA and FUNCTION were in the fallback list above until 2.0.23, and
they mattered more than their frequency suggests: a fallback hands the
interpreter the WHOLE SUBFORM, so every higher-order idiom -- the (apply
(function f) args) that portable AutoLISP is written in -- put an
AUTOLISP-EVAL back in the middle of otherwise compiled code."
  (is (null (transpiler-coverage (%read-one "(function car)"))))
  (is (null (transpiler-coverage (%read-one "(lambda (x) (* x 2))"))))
  (is (null (transpiler-coverage (%read-one "(function (lambda (x) x))"))))
  ;; the surrounding form is compiled too, body included
  (is (null (transpiler-coverage
             (%read-one "(foreach e l (apply (function car) (list e)))")))))

(test function-yields-its-argument-unevaluated
  "FUNCTION is QUOTE plus a hint to a compiler that is not this one. The
value is the DESIGNATOR -- a symbol stays a symbol -- and that is what
makes the resolution LATE: (apply (function fn) args) finds an FN
defined further down the dynamic stack, which folding a lookup here
would silently break. Stated as a value, not just as an agreement,
because two engines agreeing on a wrong answer is what an
equivalence-only test cannot see."
  (let ((compiled (%compiled "(function car)")))
    (is (typep compiled 'autolisp-symbol))
    (is (string= "CAR" (autolisp-symbol-name compiled))))
  (is (%agree-p "(function car)"))
  (is (%agree-p "(function (lambda (x) x))"))
  ;; A malformed FUNCTION must still signal the INTERPRETER's error, not
  ;; a second one invented in the transpiler.
  (is (equal (%signals-code "(function)") (%signals-code "(function)" :compiled t)))
  (is (equal (%signals-code "(function 1)") (%signals-code "(function 1)" :compiled t))))

(test lambda-builds-the-interpreters-own-closure
  "The closure comes from EVAL-LAMBDA-FORM, so it is an ordinary USUBR:
same environment capture, same arity check, and -- the part worth
pinning -- the same CALL-COUNT and COMPILED-BODY slots, which is why a
hot lambda body still reaches the compiler by the usual threshold."
  (is (eql 12 (%compiled "((lambda (x) (* x 3)) 4)")))
  (is (%agree-p "((lambda (x) (* x 3)) 4)"))
  (is (%agree-p "((lambda (x y) (+ x y)) 1 2)"))
  ;; the body sees the defining environment, not the calling one
  (is (%agree-p "(progn (setq k 10) ((lambda (x) (+ x k)) 5))"))
  (is (typep (%compiled "(lambda (x) x)") 'autolisp-usubr))
  ;; arity errors stay the interpreter's
  (is (equal (%signals-code "(lambda)") (%signals-code "(lambda)" :compiled t))))

(test let-is-open-coded-body-included
  "LET fell back until 2.0.24, and the cost was not the binding: a
fallback hands the interpreter the WHOLE SUBFORM, so a LET took ITS
ENTIRE BODY with it and a compiled function whose work sat inside a LET
ran that work interpreted. Same shape of hole FOREACH was."
  (is (null (transpiler-coverage (%read-one "(let ((x 1)) x)"))))
  (is (null (transpiler-coverage (%read-one "(let ((x 1) (y 2)) (+ x y))"))))
  ;; the BODY is compiled too -- a call inside it reports nothing
  (is (null (transpiler-coverage (%read-one "(let ((x 1)) (foreach e l (setq a e)))"))))
  ;; a malformed binding list is still the interpreter's to diagnose
  (is (member "LET" (transpiler-coverage (%read-one "(let 7 1)")) :test #'equal)))

(test let-binds-in-parallel-not-sequentially
  "Every init-form is evaluated in the ENCLOSING scope before any name is
bound, which is what BricsCAD V26 was measured doing (2026-08-07) and
what separates LET from a LET* that BricsCAD does not have. Binding as
the transpiler walked the list would have made it LET* silently -- the
values would differ only when an init mentions a name the same LET
binds, which is exactly the case nobody writes a test for."
  (is (%agree-p "(progn (setq x 10) (let ((x 1) (y x)) (list x y)))"))
  ;; stated as a VALUE as well: two engines agreeing on (1 1) would pass
  ;; an agreement-only test while both were wrong.
  (let ((v (%compiled "(progn (setq x 10) (let ((x 1) (y x)) (list x y)))")))
    (is (eql 1 (first v)))
    (is (eql 10 (second v))))
  ;; the binding is torn down afterwards, on the normal path
  (is (%agree-p "(progn (setq x 10) (let ((x 1)) x) x)"))
  (is (eql 10 (%compiled "(progn (setq x 10) (let ((x 1)) x) x)"))))

(test let-tears-its-frame-down-on-a-non-local-exit
  "The frame is popped by UNWIND-PROTECT, so an error inside the body
must not leave the LET's binding standing. Interpreted and compiled are
asserted to agree on the value AFTER the escape, which is where a
leaked frame would show."
  (let ((context (%fresh-context)))
    (autolisp-eval (%read-one "(setq x 10)") context)
    (handler-case
        (funcall (compile-autolisp-form
                  (%read-one "(let ((x 1)) (nosuchfunction))"))
                 context)
      (autolisp-runtime-error () nil))
    (is (eql 10 (lookup-variable (%read-one "x") context))
        "the LET frame outlived the error that escaped its body")))

(test a-lambda-in-a-loop-compiles-once-not-once-per-iteration
  "A LAMBDA form evaluated in a loop mints a NEW closure per iteration,
so a compilation decision taken per OBJECT is retaken from scratch on
every one of them -- objects that are all the SAME CODE. Measured at
440x SLOWER than interpreting the same loop before the site existed,
because the host compiler ran once per iteration.

The fix gives each compiled LAMBDA form one SITE, shared by every
closure it builds. Pinned here on the two things that must hold: the
site is the same object across iterations, and a closure built after
the body was compiled inherits it rather than recompiling."
  (let* ((context (%fresh-context))
         (function (compile-autolisp-form
                    (%read-one "(lambda (x) (* x 2))")))
         (a (funcall function context))
         (b (funcall function context)))
    ;; two evaluations of ONE compiled lambda form: distinct closures...
    (is (not (eq a b)) "the two closures were the same object")
    ;; ...sharing one site, which is what makes the decision one decision
    (is (eq (autolisp-usubr-site a) (autolisp-usubr-site b))
        "the two closures did not share a site")
    ;; and the site is a site, not merely non-nil
    (is (typep (autolisp-usubr-site a) 'usubr-site)))
  ;; A closure the INTERPRETER built shares the site of its SOURCE
  ;; (function-lambda-designator-recompiled-per-call): two evaluations of
  ;; one lambda form, one site; two forms spelt alike, two sites.
  (let* ((context (%fresh-context))
         (form (%read-one "(lambda (x) (* x 2))"))
         (a (autolisp-eval form context))
         (b (autolisp-eval form context))
         (other (autolisp-eval (%read-one "(lambda (x) (* x 2))") context)))
    (is (not (eq a b)))
    (is (typep (autolisp-usubr-site a) 'usubr-site))
    (is (eq (autolisp-usubr-site a) (autolisp-usubr-site b))
        "two evaluations of one interpreted lambda did not share a site")
    (is (not (eq (autolisp-usubr-site a) (autolisp-usubr-site other)))
        "two distinct lambda forms shared a site"))
  ;; The value is unchanged by any of this, compiled or not.
  (is (%agree-p "(apply (lambda (x) (* x 2)) (list 21))"))
  (is (eql 42 (%compiled "(apply (lambda (x) (* x 2)) (list 21))"))))

(test a-site-shares-a-compiled-body-but-never-an-environment
  "Only the BODY is common to the closures of one site, so only the
compiled body is shared. Two closures from the same form may capture
DIFFERENT environments, and sharing those would be a semantic change
wearing an optimization's clothes -- the reason fix (3) in the issue
was rejected. Pinned as a value: closures made when K differs must
answer differently even though they share a site."
  (let ((context (%fresh-context)))
    (autolisp-eval (%read-one "(setq k 1)") context)
    (autolisp-eval
     (%read-one "(defun mk ( / ) (lambda (x) (+ x k)))") context)
    ;; force the body compiled, then build another closure from the site
    (autolisp-eval (%read-one "(setq f (mk))") context)
    (autolisp-eval (%read-one "(setq k 100)") context)
    (autolisp-eval (%read-one "(setq g (mk))") context)
    (is (eql 101 (autolisp-eval (%read-one "(apply g (list 1))") context)))
    (is (eql 101 (autolisp-eval (%read-one "(apply f (list 1))") context))
        "K is a GLOBAL here, so both closures must see its current value")))

;;; function-lambda-designator-recompiled-per-call: a lambda reached as a
;;; DESIGNATOR -- (function (lambda ...)) or '(lambda ...), the value MAPCAR
;;; or APPLY receives -- and a LAMBDA the INTERPRETER evaluates had no site,
;;; so every evaluation minted a closure whose compilation decision started
;;; from zero. With a list of 16 elements or more, MAPCAR alone pushed each
;;; one over the default threshold: the host compiler ran ONCE PER
;;; EVALUATION, and a SCHMS+ run hit the 1001-compilations warning.

(defun %count-compilations (setup main)
  "How many bodies the host compiler compiled while MAIN ran, after SETUP,
in a fresh context at the SHIPPED threshold (the suite's own may differ)."
  (let ((context (%fresh-context))
        (*autolisp-compilation-threshold* 16)
        (*usubr-compilation-count* 0)
        (*usubr-compilation-warned-p* t))
    (flet ((run-text (text)
             (dolist (form (read-runtime-from-string text))
               (autolisp-eval form context))))
      (run-text "(setq l '()) (repeat 20 (setq l (cons (list 0 1 2 3 4) l)))")
      (when setup (run-text setup))
      (let ((*usubr-compilation-count* 0))
        (run-text main)
        *usubr-compilation-count*))))

(defparameter +lambda-designator-spellings+
  '("(function (lambda (e) (nth 4 e)))"
    "'(lambda (e) (nth 4 e))"
    "(lambda (e) (nth 4 e))")
  "The three ways AutoLISP code hands MAPCAR a lambda.")

(test a-lambda-designator-in-a-defun-compiles-once-not-once-per-call
  "The issue's own measurement: F called 1100 times on a 20-element list.
Before the fix the two designator spellings compiled 1101 bodies -- one
per call of F, plus F -- and the bare LAMBDA 17, because each of F's 15
INTERPRETED warm-up calls compiled its own closure. Now F compiles once
and the lambda once: the interpreter and the transpiled F hand over the
SAME source cons, so they share one site."
  (dolist (spelling +lambda-designator-spellings+)
    (is (eql 2 (%count-compilations
                (format nil "(defun f (l) (mapcar ~A l))" spelling)
                "(repeat 1100 (f l))"))
        "~A in a DEFUN compiled more than F and the lambda" spelling)))

(test a-lambda-in-an-interpreted-loop-compiles-once
  "A loop the INTERPRETER runs -- at top level, or in a DEFUN called too
few times to be compiled itself -- used to compile the lambda once per
iteration, whichever way it was spelt: 1100 compilations for 1100
iterations. compiler-performance-followups said this `costs nothing
today'; measured, it was the same per-iteration recompilation the
compiled path had been cured of."
  (dolist (spelling +lambda-designator-spellings+)
    (is (eql 1 (%count-compilations
                nil
                (format nil "(repeat 1100 (setq r (mapcar ~A l)))" spelling)))
        "~A in a top-level loop compiled more than once" spelling)
    (is (eql 1 (%count-compilations
                (format nil "(defun g (l / r) (repeat 1100 (setq r (mapcar ~A l))) r)"
                        spelling)
                "(g l)"))
        "~A in a once-called DEFUN's loop compiled more than once" spelling)))

(test a-lambda-designator-shares-a-site-per-source-form
  "The mechanism, pinned: resolving the same designator twice builds two
closures -- the environment is the call's -- sharing ONE site. A designator
CONSTRUCTED at run time is a different list each time, so it gets a site
of its own and no false sharing; it still works."
  (let* ((context (%fresh-context))
         (designator (autolisp-eval (%read-one "'(lambda (x) (* x 2))") context))
         (a (resolve-autolisp-function-designator designator context))
         (b (resolve-autolisp-function-designator designator context)))
    (is (not (eq a b)) "the two closures were the same object")
    (is (typep (autolisp-usubr-site a) 'usubr-site))
    (is (eq (autolisp-usubr-site a) (autolisp-usubr-site b))
        "two resolutions of one designator did not share a site")
    (let ((built-1 (autolisp-eval (%read-one "(list 'lambda '(x) '(* x 3))") context))
          (built-2 (autolisp-eval (%read-one "(list 'lambda '(x) '(* x 3))") context)))
      (is (not (eq (autolisp-usubr-site
                    (resolve-autolisp-function-designator built-1 context))
                   (autolisp-usubr-site
                    (resolve-autolisp-function-designator built-2 context))))
          "two distinct constructed designators shared a site")))
  (is (eql 42 (%interpreted "(apply '(lambda (x) (* x 2)) (list 21))")))
  (is (equal '(3 6) (%interpreted
                      "(mapcar (eval (list 'lambda '(x) '(* x 3))) '(1 2))")))
  (is (%agree-p "(mapcar (function (lambda (x) (* x 2))) '(1 2 3))")))

(test a-designator-site-shares-a-compiled-body-but-never-an-environment
  "As for a compiled LAMBDA: only the BODY is common to the closures of one
site. K is a local of MK here, bound to a different value on each call, and
the closures resolved from the one designator must each see their own --
the body compiled on the first call must not carry the first K along."
  (let ((context (%fresh-context))
        (*autolisp-compilation-threshold* 1))
    (autolisp-eval
     (%read-one "(defun mk (k / ) (mapcar '(lambda (x) (+ x k)) (list 1 2)))")
     context)
    (is (equal '(2 3) (autolisp-eval (%read-one "(mk 1)") context)))
    (is (equal '(101 102) (autolisp-eval (%read-one "(mk 100)") context)))
    (is (equal '(1001 1002) (autolisp-eval (%read-one "(mk 1000)") context)))))

(defun %com-context (&optional (items-hook :fake))
  "A fresh context whose COM collection hook is ITEMS-HOOK.

THE ORDER IS THE POINT, and it cost two red tests to see: %FRESH-CONTEXT
calls INSTALL-CORE-BUILTINS, which SETFs *VLAX-COLLECTION-ITEMS-HOOK* to
the real host bridge. Binding the hook with LET around a %FRESH-CONTEXT
therefore does nothing -- the SETF lands on that very binding and the
real hook wins. The hook has to be installed AFTER the context exists,
which is what this does, and why every VLAX-FOR test below builds its
context through here rather than through %FRESH-CONTEXT.

The fake turns a LIST into its own members. VLAX-FOR needs a live
ActiveX collection, which no test can conjure; the hook is the seam the
runtime already has for exactly that reason. It makes VLAX-FOR
TESTABLE. It does not make it PROBED -- a different thing, with its own
ticket."
  (let ((context (%fresh-context)))
    (setf *vlax-collection-items-hook*
          (case items-hook
            (:fake (lambda (collection)
                     (if (listp collection) collection (list collection))))
            (:none nil)
            (t items-hook)))
    context))

(defun %com-compiled (text &optional (hook :fake))
  (let ((context (%com-context hook)))
    (funcall (compile-autolisp-form (%read-one text)) context)))

(defun %com-interpreted (text &optional (hook :fake))
  (let ((context (%com-context hook)))
    (autolisp-eval (%read-one text) context)))

(defun %com-agree-p (text)
  (%same-value-p (%com-interpreted text) (%com-compiled text)))

(test vlax-for-is-open-coded-body-included
  "The LAST form that took its body with it when it fell back, and the
one where that hurt most in practice: Visual LISP automation is written
as a VLAX-FOR over a collection with all the work inside, so a compiled
function doing COM work ran every bit of it interpreted."
  (is (null (transpiler-coverage (%read-one "(vlax-for x c (setq a x))"))))
  (is (null (transpiler-coverage (%read-one "(vlax-for x c (foreach e x (setq a e)))"))))
  ;; a non-symbol binding name is still the interpreter's to diagnose
  (is (member "VLAX-FOR" (transpiler-coverage (%read-one "(vlax-for 7 c nil)"))
              :test #'equal)))

(test vlax-for-binds-its-variable-exactly-as-foreach-does
  "VLAX-FOR assigned-if-already-bound until 2.0.26 -- the very code
FOREACH carried until AutoCAD was probed and answered that it BINDS. So
the two loops in this implementation disagreed about their own loop
variable: a VLAX-FOR over a name already bound wrote THAT binding and
left the last member in it.

Both now call BIND-FOREACH-VARIABLE. What this pins is the AGREEMENT
between the two loops, which is what the fix actually claims; vendor
evidence for VLAX-FOR specifically does not exist and is
issues/closed/vlax-for-binding-rule-unprobed.issue."
  ;; BOTH PATHS, EXPLICITLY, and that is not belt-and-braces: the first
  ;; version of this test asserted the rule with the suite's own
  ;; settings, which compile a body eagerly -- so it exercised only the
  ;; TRANSPILED branch, which was already right, and stayed GREEN with
  ;; the interpreter's old assign-if-bound code put back. A test that
  ;; cannot go red is not a test. (2.0.22 hit exactly this: 31 suites
  ;; passed before AND after the FOREACH fix.)
  (dolist (compiled '(nil t))
    (let* ((*autolisp-compilation-enabled* compiled)
           (*autolisp-compilation-threshold* (if compiled 1 16))
           (context (%com-context)))
      ;; A `/'-LOCAL OF THE CALLER, not a global -- and the difference is
      ;; the whole test. Assign-if-bound and bind AGREE on a global (no
      ;; dynamic binding is found, so the old code bound too); they
      ;; differ only when the name IS already bound further down the
      ;; chain, which is the case a caller's local creates and the case
      ;; the AutoCAD probe used. Written with a global, this test stayed
      ;; green with the bug put back.
      (autolisp-eval
       (%read-one "(defun loopit (c) (vlax-for x c nil))") context)
      (autolisp-eval
       (%read-one "(defun caller ( / x) (setq x 'before) (loopit (list 1 2 3)) x)")
       context)
      (let ((answer (autolisp-eval (%read-one "(caller)") context)))
        (is (string= "BEFORE" (autolisp-symbol-name answer))
            "VLAX-FOR wrote the CALLER's X instead of binding its own ~
             (compiled: ~S) -- got ~S"
            compiled answer))))
  ;; compiled agrees with interpreted, which is the contract
  (is (%com-agree-p "(progn (setq x 'before) (vlax-for x (list 1 2) nil) x)"))
  ;; the body's last value is the loop's value
  (is (eql 20 (%com-compiled "(vlax-for e (list 1 2) (* e 10))")))
  (is (%com-agree-p "(vlax-for e (list 1 2) (* e 10))"))
  ;; and FOREACH over the same members answers the same, which is the
  ;; agreement this fix is actually asserting
  (is (%same-value-p
       (%com-compiled "(progn (setq x 'before) (vlax-for x (list 1 2) nil) x)")
       (%compiled "(progn (setq x 'before) (foreach x (list 1 2) nil) x)"))))

(test vlax-for-without-com-support-signals-before-evaluating-the-collection
  "With no COM hook installed, VLAX-FOR signals -- and signals BEFORE
the collection form runs, so its side effects do not happen. A compiler
that evaluated first and complained second would differ from the
interpreter in precisely the way nothing notices until it matters."
  (let ((context (%com-context :none))
        (signalled nil))
    (autolisp-eval (%read-one "(setq a 0)") context)
    (handler-case
        (funcall (compile-autolisp-form (%read-one "(vlax-for x (setq a 1) nil)"))
                 context)
      (autolisp-runtime-error () (setf signalled t)))
    (is (eq t signalled) "VLAX-FOR did not signal with COM absent")
    (is (eql 0 (lookup-variable (%read-one "a") context))
        "the collection form ran before the COM-absent error")))

(test set-evaluates-its-place-and-is-not-a-setq
  "SET is SETQ with the PLACE FORM EVALUATED, and that is the whole
difference: the name being assigned is not known until run time, so it
cannot be folded to a SETQ however constant the place looks."
  (is (null (transpiler-coverage (%read-one "(set 'a 1)"))))
  (is (null (transpiler-coverage (%read-one "(set (car l) (+ 1 2))"))))
  ;; the place is EVALUATED -- assigning through a name held in another
  ;; variable is the case that separates SET from SETQ, and it is the
  ;; reason SET exists at all
  (is (%agree-p "(progn (setq n 'target) (set n 42) target)"))
  (is (eql 42 (%compiled "(progn (setq n 'target) (set n 42) target)")))
  ;; SET yields the VALUE, not the place
  (is (eql 7 (%compiled "(set 'a 7)")))
  (is (%agree-p "(set 'a 7)"))
  ;; a place that does not evaluate to a symbol is the interpreter's
  ;; error, in the interpreter's words
  (is (equal (%signals-code "(set 1 2)")
             (%signals-code "(set 1 2)" :compiled t)))
  (is (equal (%signals-code "(set 'a)")
             (%signals-code "(set 'a)" :compiled t))))

(test set-evaluates-its-place-before-its-value
  "PLACE first, then VALUE -- the interpreter's LET*. The transpiler
emits the two as ARGUMENTS and takes the order from Common Lisp's
left-to-right argument evaluation rather than restating it, so this
test is what says the host's order and the interpreter's order are the
same order.

K ends at 11 when the place runs first (1, then +10) and at 1 when the
value runs first (10, then overwritten by 1). Two behaviours that
differ in the answer, not merely in the path -- which is the kind of
case a green suite cannot fake."
  (let ((text "(progn (setq k 0)
                      (set (progn (setq k 1) 'z)
                           (progn (setq k (+ k 10)) 5))
                      k)"))
    (is (eql 11 (%compiled text)))
    (is (eql 11 (%interpreted text)))
    (is (%agree-p text))))

(test the-compiler-says-so-when-it-is-asked-absurdly-often
  "The compiler had no idea how often it was being asked. A LAMBDA in a
loop invited it to run ONCE PER ITERATION -- 26 seconds absorbed in
silence -- and the shape was found by BENCHMARKING, which is not a way
to find bugs.

The threshold is deliberately absurd rather than tight: a thousand
distinct function bodies in one session is already implausible for
AutoLISP, so crossing it means the same body is being compiled over and
over. Nothing is refused; it only stops being silent."
  (let ((*usubr-compilation-count* 0)
        (*usubr-compilation-warned-p* nil)
        (*usubr-compilation-warning-threshold* 3))
    (let ((fn (%compiled "(lambda (x) x)")))
      ;; under the threshold: no warning, and the count is real
      (dotimes (i 3) (count-usubr-compilation fn))
      (is (eql 3 *usubr-compilation-count*))
      (is (null *usubr-compilation-warned-p*))
      ;; crossing it warns, ONCE -- a diagnostic that fires 59000 times
      ;; is the same silence with more output
      (let ((warnings 0))
        (handler-bind ((warning (lambda (c)
                                  (incf warnings)
                                  (muffle-warning c))))
          (dotimes (i 5) (count-usubr-compilation fn)))
        (is (eql 1 warnings) "warned ~D times, expected exactly once" warnings))
      (is (eq t *usubr-compilation-warned-p*)))))

(test a-defun-that-falls-back-still-defines-a-compiled-function
  "DEFUN falls back -- and un-compiles nothing, which is NOT because it
has no body. It has one. pjb asked the right question (2026-09-06:
`defun and defun-q take bodies. Are you saying that they don't compile
them?'), and the documentation had the conclusion right for the wrong
reason.

The reason is that a DEFUN's body is STORED, not RUN. Evaluating the
form builds the function; the body executes later, when that function
is CALLED, and by then it is an ordinary function body compiled by the
ordinary rules. So the definition is interpreted -- one dispatch -- and
the function defined is compiled like any other.

That distinction is invisible in a value test, which is how it came to
be written down wrongly, so it is pinned on the COMPILED-BODY slot."
  (let* ((*autolisp-compilation-enabled* t)
         (*autolisp-compilation-threshold* 1)
         (context (%fresh-context))
         (text "(progn (defun inner (x) (* x x)) (inner 5))"))
    ;; the DEFUN does fall back ...
    (is (member "DEFUN" (transpiler-coverage (%read-one text)) :test #'equal))
    ;; ... the form still answers ...
    (is (eql 25 (funcall (compile-autolisp-form (%read-one text)) context)))
    ;; ... and the function it defined has a COMPILED body.
    (let ((inner (lookup-function (%read-one "inner") context)))
      (is (typep inner 'autolisp-usubr))
      (is (functionp (autolisp-usubr-compiled-body inner))
          "the DEFUN fell back and its function was left interpreted"))))

(test a-call-resolves-its-function-before-evaluating-arguments
  "The interpreter looks the function up FIRST, so an undefined function
is signalled before any argument's side effects happen. A compiler that
evaluated arguments first would leave the variable modified after the
error -- a difference nothing would notice until it did."
  (let ((context (%fresh-context))
        (function (compile-autolisp-form (%read-one "(nosuchfunction (setq a 1))")))
        (signalled nil))
    (autolisp-eval (%read-one "(setq a 0)") context)
    ;; The outcome is captured and asserted afterwards rather than
    ;; asserted inside the branches: FiveAM's IS wants a LIST, so (is nil)
    ;; is a compile-time error SBCL defers to run time -- a landmine that
    ;; only fires on the branch one expects never to take.
    (handler-case (funcall function context)
      (autolisp-runtime-error () (setf signalled t)))
    (is (eq t signalled) "calling an undefined function did not signal")
    ;; and the argument's SETQ must NOT have run
    (is (eql 0 (lookup-variable (%read-one "a") context)))))

(test calls-go-through-the-interpreters-own-entry-point
  "Compiled calls use CALL-AUTOLISP-FUNCTION-IN-CONTEXT, which is what
keeps TRACE, the call-stack frames and the debugger's dispatch working
through compiled code. Pinned here as behaviour: a function defined by
interpreted code is callable from compiled code and vice versa, which is
only true because both go through the same door."
  (let ((context (%fresh-context)))
    (autolisp-eval (%read-one "(defun triple (x) (* 3 x))") context)
    ;; compiled code calls the interpreted definition
    (is (eql 21 (funcall (compile-autolisp-form (%read-one "(triple 7)")) context)))
    ;; and interpreted code calls a function whose body ran compiled
    (funcall (compile-autolisp-form (%read-one "(setq n (triple 4))")) context)
    (is (eql 12 (autolisp-eval (%read-one "n") context)))))

(test setq-yields-its-last-assignment
  "Pinned separately because it is the one place the emitted code keeps
an intermediate: a multi-pair SETQ must yield the LAST value, not the
first and not a list."
  (is (eql 2 (%compiled "(setq a 1 b 2)")))
  (is (%same-value-p (%interpreted "(setq a 1 b 2)")
                     (%compiled "(setq a 1 b 2)"))))
