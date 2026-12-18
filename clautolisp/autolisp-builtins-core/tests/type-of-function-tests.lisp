(in-package #:clautolisp.autolisp-builtins-core.tests)

(in-suite autolisp-builtins-core-suite)

;;;; type-of-defun-subr-or-usubr: TYPE of a user function, and what
;;;; (function f) yields, per product.
;;;;
;;;; Measured: AutoCAD 2022, BricsCAD V25 and V26 (probe-pending-divergences,
;;;; 2026-11-16) and BricsCAD V25 / V27 fr_FR on MS-Windows (2026-12-13):
;;;; a user function -- DEFUN'd, LOADed or an evaluated LAMBDA -- is a SUBR on
;;;; every vendor. (function f) is the symbol on AutoCAD (TYPE gives SYM); on
;;;; BricsCAD it is f's function, resolved when FUNCTION runs ((eq (function
;;;; f) f) is T, a later DEFUN of f does not change what it calls, an
;;;; undefined name is "bad argument type <F> ; expected <FUNCTION> at
;;;; [function]"), and (function (lambda ...)) is the function the LAMBDA
;;;; makes. strict, clautolisp and lax model no product and keep USUBR and
;;;; the late-resolved designator.

(defun %typefn-run (dialect-name source)
  "SOURCE's value under DIALECT-NAME, with the core builtins."
  (reset-autolisp-symbol-table)
  (let ((*error-output* (make-broadcast-stream)))
    (run-autolisp-string
     source
     :setup-fn #'install-core-into
     :dialect (clautolisp.autolisp-reader:find-autolisp-dialect dialect-name))))

(defun %typefn-name (dialect-name source)
  "The name of the symbol SOURCE yields under DIALECT-NAME, or the value when
it is not a symbol (NIL included)."
  (let ((value (%typefn-run dialect-name source)))
    (if (typep value 'clautolisp.autolisp-runtime:autolisp-symbol)
        (clautolisp.autolisp-runtime:autolisp-symbol-name value)
        value)))

(test type-of-a-user-function-is-subr-under-the-products
  (dolist (dialect '(:bricscad-v25 :bricscad-v27 :bricscad-mac :autocad-2022 :autocad))
    (is (equal "SUBR" (%typefn-name dialect "(defun f () 1) (type f)")) "~S defun" dialect)
    (is (equal "SUBR" (%typefn-name dialect "(type (lambda () 1))")) "~S lambda" dialect)
    (is (equal "SUBR" (%typefn-name dialect "(type car)")) "~S builtin" dialect)
    (is (equal "LIST" (%typefn-name dialect "(type '(lambda () 1))")) "~S quoted" dialect)))

(test type-of-a-user-function-stays-usubr-without-a-product
  (dolist (dialect '(:strict :clautolisp :lax))
    (is (equal "USUBR" (%typefn-name dialect "(defun f () 1) (type f)")) "~S defun" dialect)
    (is (equal "USUBR" (%typefn-name dialect "(type (lambda () 1))")) "~S lambda" dialect)
    (is (equal "SUBR" (%typefn-name dialect "(type car)")) "~S builtin" dialect)))

(test function-is-the-function-resolved-early-under-bricscad
  (dolist (dialect '(:bricscad-v25 :bricscad-v27))
    (is (equal "SUBR" (%typefn-name dialect "(defun f () 1) (type (function f))")) "~S" dialect)
    (is (equal "T" (%typefn-name dialect "(defun f () 1) (eq (function f) f)")) "~S eq" dialect)
    (is (equal "SUBR" (%typefn-name dialect "(type (function (lambda () 1)))")) "~S lambda" dialect)
    (is (equal "SUBR" (%typefn-name dialect "(type (function car))")) "~S builtin" dialect)
    ;; early: the function taken before the redefinition is still called
    (is (eql 1 (%typefn-run dialect
                            "(defun a () 1) (setq h (function a)) (defun a () 2) (apply h nil)"))
        "~S early" dialect)
    (is (eql 2 (%typefn-run dialect "(defun a () 1) (setq h 'a) (defun a () 2) (apply h nil)"))
        "~S a quoted symbol stays late" dialect)
    (let ((message (%typefn-run
                    dialect
                    "(vl-catch-all-error-message (vl-catch-all-apply (function (lambda () (function no-such-fn-zz))) nil))")))
      (is (search "bad argument type <NO-SUCH-FN-ZZ> ; expected <FUNCTION> at [function]"
                  (clautolisp.autolisp-runtime:autolisp-string-value message))
          "~S undefined: ~S" dialect message))))

(test function-is-the-late-designator-elsewhere
  (dolist (dialect '(:autocad-2022 :strict :clautolisp))
    (is (equal "SYM" (%typefn-name dialect "(defun f () 1) (type (function f))")) "~S" dialect)
    (is (equal "SYM" (%typefn-name dialect "(type (function no-such-fn-zz))")) "~S undefined" dialect)
    (is (equal "LIST" (%typefn-name dialect "(type (function (lambda () 1)))")) "~S lambda" dialect)
    (is (eql 2 (%typefn-run dialect
                            "(defun a () 1) (setq h (function a)) (defun a () 2) (apply h nil)"))
        "~S late" dialect)))

(test function-follows-a-dialect-switched-at-run-time
  ;; FUNCTION is decided when it runs, not when its body was compiled: the
  ;; dialect variable switches it inside one run.
  (is (equal '("SYM" "SUBR")
             (let ((value (%typefn-run
                           :strict
                           "(defun f () 1)
                            (defun g () (type (function f)))
                            (list (g) (progn (setq *AUTOLISP-DIALECT* 'bricscad-v27) (g)))")))
               (mapcar #'clautolisp.autolisp-runtime:autolisp-symbol-name value)))))

;;;; defun-q-function-is-a-list: a DEFUN-Q function is a LIST, and AutoLISP
;;;; calls a list whose car is a lambda list. Measured on BricsCAD V27.1.07
;;;; en_US and V27.1.05 fr_FR (MS-Windows, 2026-12-13; identical answers);
;;;; Autodesk documents DEFUN-Q as defining "a function as a list".

(test defun-q-function-is-a-list
  (dolist (dialect '(:bricscad-v27 :bricscad-v25 :autocad-2022 :strict))
    (flet ((dq-run (source) (%typefn-run dialect source))
           (dq-name (source) (%typefn-name dialect source)))
      (is (equal "LIST" (dq-name "(defun-q dq (a / b) (setq b 1) (+ a b)) (type dq)")) "~S type" dialect)
      (is (equal "DQ" (dq-name "(defun-q dq (a) a)")) "~S returns the name" dialect)
      (is (equal "((A / B) (SETQ B 1) (+ A B))"
                 (clautolisp.autolisp-runtime:autolisp-string-value
                  (dq-run "(defun-q dq (a / b) (setq b 1) (+ a b)) (vl-prin1-to-string dq)")))
          "~S printed" dialect)
      ;; NIL's case in a printed list is the dialect's (BricsCAD: upper)
      (is (string-equal "(NIL 1)"
                 (clautolisp.autolisp-runtime:autolisp-string-value
                  (dq-run "(defun-q dq0 () 1) (vl-prin1-to-string dq0)")))
          "~S no argument" dialect)
      (is (eql 3 (dq-run "(defun-q dq (a / b) (setq b 1) (+ a b)) (length dq)")) "~S length" dialect)
      (is (eql 3 (dq-run "(defun-q dq (a / b) (setq b 1) (+ a b)) (dq 2)")) "~S called" dialect)
      (is (eql 6 (dq-run "(defun-q dq (a) (+ a 1)) (apply dq '(5))")) "~S apply value" dialect)
      (is (eql 6 (dq-run "(defun-q dq (a) (+ a 1)) (apply 'dq '(5))")) "~S apply symbol" dialect)
      (is (equal '(2 3) (dq-run "(defun-q dq (a) (+ a 1)) (mapcar dq '(1 2))")) "~S mapcar" dialect)
      (is (equal "T" (dq-name "(defun-q dq (a) a) (eq (defun-q-list-ref 'dq) dq)")) "~S list-ref eq" dialect)
      (is (null (dq-run "(defun dn (a) a) (defun-q-list-ref 'dn)")) "~S list-ref of a defun" dialect)
      (is (null (dq-run "(defun-q-list-ref 'car)")) "~S list-ref of a builtin" dialect)
      (is (equal "LIST" (dq-name "(defun-q-list-set 'dq2 '((x) (* x 2))) (type dq2)")) "~S list-set" dialect)
      (is (eql 6 (dq-run "(defun-q-list-set 'dq2 '((x) (* x 2))) (dq2 3)")) "~S list-set call" dialect)
      ;; the value is the function: appending to it changes what it runs
      (is (eql 200 (dq-run "(defun-q dq (a) a) (setq dq (append dq '((* 100 a)))) (dq 2)"))
          "~S append" dialect)
      ;; any list whose car is a lambda list is called
      (is (eql 12 (dq-run "(setq dl '((x) (* x 3))) (dl 4)")) "~S setq'd list" dialect)
      (is (eql 42 (dq-run "(setq dq5 '(nil 42)) (dq5)")) "~S nil lambda list" dialect)
      (is (eql 20 (dq-run "(apply '((x) (* x 10)) '(2))")) "~S apply a quoted list" dialect)
      (is (eql 101 (dq-run "(defun mk () (list '(y) '(+ y 100))) (setq l2 (mk)) (l2 1)")) "~S built list" dialect)
      ;; arity errors name the function
      (is (search "DQ"
                  (clautolisp.autolisp-runtime:autolisp-string-value
                   (dq-run "(defun-q dq (a) a) (vl-catch-all-error-message (vl-catch-all-apply (function (lambda () (dq 1 2))) nil))")))
          "~S arity names it" dialect))))

(test a-list-operator-is-evaluated
  ;; BricsCAD V27 and AutoCAD 2022 (2026-12-18): ((quote ((x) (* x 2))) 3)
  ;; => 6; (((x) (* x 2)) 3) evaluates ((x) (* x 2)), a call of X. Both
  ;; products agree: every dialect evaluates a list operator.
  (dolist (dialect '(:bricscad-v27 :bricscad-v25 :autocad-2022 :strict :clautolisp :lax))
    (is (eql 6 (%typefn-run dialect "((quote ((x) (* x 2))) 3)")) "~S quoted" dialect)
    (is (eql 7 (%typefn-run dialect "(setq g '((x) (+ x 1))) ((eval 'g) 6)")) "~S evaluated" dialect)
    (is (equal "T" (%typefn-name dialect "(vl-catch-all-error-p (vl-catch-all-apply (function (lambda () (((x) (* x 2)) 3))) nil))"))
        "~S operator ((x) ...) is a call of X" dialect))
  ;; a lambda LIST reached so is still a lambda list called directly
  (is (equal "T" (%typefn-name :bricscad-v25 "(vl-catch-all-error-p (vl-catch-all-apply (function (lambda () ('(lambda (x) x) 3))) nil))"))))
