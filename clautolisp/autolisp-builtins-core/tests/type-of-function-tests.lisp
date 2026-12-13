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
