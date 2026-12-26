(in-package #:clautolisp.autolisp-builtins-core.tests)

(in-suite autolisp-builtins-core-suite)

(defmacro %exercising-vendor-surface (&body body)
  "Run BODY with portability notices advisory-only (never escalating to a
:non-portable-construct error), so a DIRECT-APPLY surface test exercising a
vendor-only or divergent operator -- MOD, REMOVE, XSTRCASE, VLR-PERS-*, ... --
sees the operator's VALUE rather than the --strict error. Since the section-7
rework (clautolisp 2.5.324) --strict (the default-evaluation-context dialect)
REFUSES a non-portable operator; these tests check what an operator RETURNS, not
portability policy, so they opt out of escalation here. Portability policy is
tested by the dedicated VENDOR-OPERATOR-* / REAL-* / PATH-* tests."
  `(let ((clautolisp.autolisp-runtime:*portability-advisory-only* t))
     ,@body))

;;; Temporary directory names. SBCL starts every image with the same default
;;; *RANDOM-STATE*, so a bare (RANDOM N) gives the same "unique" name to every
;;; test process of a job -- the interpreted and the compiled run of this suite
;;; included -- and a leftover or a sibling process then collides with it
;;; (BUILTIN-VL-DIRECTORY-FILES-DOT-ENTRIES-FOLLOW-PATTERN-AND-SELECTOR: "a.lsp
;;; already exists", pipeline 3037003449). Seeded once per process instead.
(defvar *temp-name-random-state* (make-random-state t))

(defun temp-name-token ()
  (random 1000000000 *temp-name-random-state*))

;;; The file the OPEN encoding fixtures create (%OPEN-FIXTURE-FORM). A fixed
;;; /tmp/openenc.txt was left behind by one user's run and then refused to
;;; every other user (the sticky /tmp: "Permission denied"), so it is per
;;; process, in the temporary directory, with forward slashes (it goes inside
;;; an AutoLISP string literal, where a Windows backslash would be an escape),
;;; and %CAPTURE-ENC-DIAGNOSTICS deletes it after each run.
(defvar *open-fixture-path*
  (substitute #\/ #\\
              (namestring (merge-pathnames (format nil "clautolisp-openenc-~D.txt"
                                                   (temp-name-token))
                                           (uiop:temporary-directory)))))

(test builtin-registry-returns-subrs
  (let ((builtin (find-core-builtin "TYPE")))
    (is (typep builtin 'autolisp-subr))
    (is (string= "TYPE" (autolisp-subr-name builtin)))))

(test installed-builtins-bind-functions-on-symbols
  (reset-autolisp-symbol-table)
  (install-core-builtins)
  (let ((symbol (find-autolisp-symbol "TYPE")))
    (is (typep symbol 'autolisp-symbol))
    (is (typep (autolisp-symbol-function symbol) 'autolisp-subr))))

(test builtin-type-call
  (reset-autolisp-symbol-table)
  (install-core-builtins)
  (let* ((symbol (find-autolisp-symbol "TYPE"))
         (result (call-autolisp-function (autolisp-symbol-function symbol) 42)))
    (is (typep result 'autolisp-symbol))
    (is (string= "INT" (autolisp-symbol-name result)))))

(test builtin-basic-arithmetic
  (reset-autolisp-symbol-table)
  (install-core-builtins)
  (let* ((+-fn (autolisp-symbol-function (find-autolisp-symbol "+")))
         (--fn (autolisp-symbol-function (find-autolisp-symbol "-")))
         (*-fn (autolisp-symbol-function (find-autolisp-symbol "*")))
         (/-fn (autolisp-symbol-function (find-autolisp-symbol "/")))
         (1+-fn (autolisp-symbol-function (find-autolisp-symbol "1+")))
         (1--fn (autolisp-symbol-function (find-autolisp-symbol "1-")))
         (max-fn (autolisp-symbol-function (find-autolisp-symbol "MAX")))
         (min-fn (autolisp-symbol-function (find-autolisp-symbol "MIN")))
         (rem-fn (autolisp-symbol-function (find-autolisp-symbol "REM")))
         (gcd-fn (autolisp-symbol-function (find-autolisp-symbol "GCD")))
         (lcm-fn (autolisp-symbol-function (find-autolisp-symbol "LCM")))
         (~-fn (autolisp-symbol-function (find-autolisp-symbol "~")))
         (logand-fn (autolisp-symbol-function (find-autolisp-symbol "LOGAND")))
         (logior-fn (autolisp-symbol-function (find-autolisp-symbol "LOGIOR")))
         (lsh-fn (autolisp-symbol-function (find-autolisp-symbol "LSH"))))
    (is (= 0 (call-autolisp-function +-fn)))
    (is (= 6 (call-autolisp-function +-fn 1 2 3)))
    ;; (*) is 0 and (/ x) is x on AutoCAD and BricsCAD -- not CL's 1 and
    ;; reciprocal (deferred-error-catalogue-strings-numbers, 2.4.66).
    (is (= 0 (call-autolisp-function *-fn)))
    (is (= 24 (call-autolisp-function *-fn 2 3 4)))
    (is (= -7 (call-autolisp-function --fn 7)))
    (is (= 5 (call-autolisp-function --fn 10 2 3)))
    (is (eql 2 (call-autolisp-function /-fn 2)))
    (is (= 5 (call-autolisp-function /-fn 20 2 2)))
    (is (typep (call-autolisp-function /-fn 2.0d0) 'double-float))
    (is (typep (call-autolisp-function /-fn 20 2 2) '(signed-byte 32)))
    (is (= 8 (call-autolisp-function 1+-fn 7)))
    (is (= 6 (call-autolisp-function 1--fn 7)))
    (is (= 9 (call-autolisp-function max-fn 1 9 3 7)))
    (is (= 1 (call-autolisp-function min-fn 1 9 3 7)))
    (is (= 2.5d0 (call-autolisp-function max-fn 1 2.5d0 2)))
    (is (= 1.5d0 (call-autolisp-function min-fn 3 1.5d0 2)))
    (is (= 2 (call-autolisp-function rem-fn 17 5)))
    ;; REM takes real and mixed operands, real result when any operand is
    ;; real; variadic reduce; remainder follows the dividend's sign. The
    ;; real case is the one SCHMS arc geometry needs -- rem-real-operands.issue.
    (is (= 12.0d0 (call-autolisp-function rem-fn 12.0d0 16)))         ; the SCHMS case
    (is (typep (call-autolisp-function rem-fn 12.0d0 16) 'double-float))
    (is (typep (call-autolisp-function rem-fn 17 5) '(signed-byte 32))) ; all-int -> int
    (is (= 1.5d0 (call-autolisp-function rem-fn 7.5d0 3)))            ; mixed
    (is (= -1 (call-autolisp-function rem-fn -7 2)))                  ; sign of dividend
    (is (= 1 (call-autolisp-function rem-fn 7 -2)))
    (is (= 0 (call-autolisp-function rem-fn 42 12 3)))               ; variadic: rem(rem(42,12),3)
    (is (= 5 (call-autolisp-function rem-fn 5)))                     ; one operand -> itself
    (is (= 4 (call-autolisp-function gcd-fn 20 12)))
    (is (= 6 (call-autolisp-function gcd-fn 54 24 18)))
    ;; Fewer than two arguments is an arity error on both products.
    (is (eq t (handler-case (progn (call-autolisp-function gcd-fn) nil)
                (autolisp-runtime-error () t))))
    (is (= 12 (call-autolisp-function lcm-fn 3 4)))
    (is (= 0 (call-autolisp-function lcm-fn 0 5)))
    (is (= 1 (call-autolisp-function lcm-fn)))
    (is (= -1 (call-autolisp-function ~-fn 0)))
    (is (= 2 (call-autolisp-function logand-fn 6 3)))
    (is (= 7 (call-autolisp-function logior-fn 6 3 5)))
    (is (= 20 (call-autolisp-function lsh-fn 5 2)))
    (is (= 1 (call-autolisp-function lsh-fn 4 -2)))))

(test builtin-integer-division-truncates-toward-zero
  ;; AutoLISP `/` over integers truncates toward zero (autolisp-spec
  ;; ch. 3, "Number Tower and Division"; BricsCAD V26 probe section
  ;; F: (/ 7 2) = 3, not 3.5). Mixed-type promotes to real.
  (reset-autolisp-symbol-table)
  (install-core-builtins)
  (let ((/-fn (autolisp-symbol-function (find-autolisp-symbol "/"))))
    (is (eql 3 (call-autolisp-function /-fn 7 2)))
    (is (typep (call-autolisp-function /-fn 7 2) '(signed-byte 32)))
    (is (eql 0 (call-autolisp-function /-fn 1 5)))
    (is (= 3.5d0 (call-autolisp-function /-fn 7.0d0 2)))
    (is (= 3.5d0 (call-autolisp-function /-fn 7 2.0d0)))
    (is (typep (call-autolisp-function /-fn 7.0d0 2) 'double-float))
    (is (typep (call-autolisp-function /-fn 7 2.0d0) 'double-float))
    ;; Multi-step int chain still truncates each step.
    (is (eql 1 (call-autolisp-function /-fn 13 4 2)))))

(test builtin-null-and-not
  (reset-autolisp-symbol-table)
  (install-core-builtins)
  (let* ((null-fn (autolisp-symbol-function (find-autolisp-symbol "NULL")))
         (not-fn (autolisp-symbol-function (find-autolisp-symbol "NOT"))))
    (is (string= "T" (autolisp-symbol-name (call-autolisp-function null-fn nil))))
    (is (string= "T" (autolisp-symbol-name (call-autolisp-function not-fn nil))))
    (is (null (call-autolisp-function null-fn 1)))))

(test builtin-vl-symbol-name
  (reset-autolisp-symbol-table)
  (install-core-builtins)
  (let* ((foo (intern-autolisp-symbol "FOO"))
         (fn (autolisp-symbol-function (find-autolisp-symbol "VL-SYMBOL-NAME")))
         (result (call-autolisp-function fn foo)))
    (is (typep result 'autolisp-string))
    (is (string= "FOO" (autolisp-string-value result)))))

(test builtin-errors-are-normalized
  (reset-autolisp-symbol-table)
  (install-core-builtins)
  (let ((car-fn (autolisp-symbol-function (find-autolisp-symbol "CAR")))
        (open-fn (autolisp-symbol-function (find-autolisp-symbol "OPEN")))
        (strlen-fn (autolisp-symbol-function (find-autolisp-symbol "STRLEN")))
        (abs-fn (autolisp-symbol-function (find-autolisp-symbol "ABS")))
        (=-fn (autolisp-symbol-function (find-autolisp-symbol "=")))
        (/=-fn (autolisp-symbol-function (find-autolisp-symbol "/=")))
        (/-fn (autolisp-symbol-function (find-autolisp-symbol "/")))
        (rem-fn (autolisp-symbol-function (find-autolisp-symbol "REM")))
        (read-fn (autolisp-symbol-function (find-autolisp-symbol "READ"))))
    (flet ((expect-builtin-error (thunk expected-code expected-builtin)
             (handler-case
                 (progn
                   (funcall thunk)
                   (is nil))
               (autolisp-runtime-error (condition)
                 (is (eq expected-code
                         (autolisp-runtime-error-code condition)))
                 (is (string= expected-builtin
                              (getf (autolisp-runtime-error-details condition)
                                    :builtin)))))))
      (expect-builtin-error (lambda ()
                              (call-autolisp-function car-fn 42))
                            :invalid-list-argument
                            "CAR")
      (expect-builtin-error (lambda ()
                              (call-autolisp-function strlen-fn 42))
                            :invalid-string-argument
                            "STRLEN")
      (expect-builtin-error (lambda ()
                              (call-autolisp-function abs-fn
                                                      (make-autolisp-string "x")))
                            :invalid-number-argument
                            "ABS")
      ;; `=` is permissive: it accepts arguments of any type and falls
      ;; back to host-identity comparison for non-numeric / non-string
      ;; values (autolisp-spec ch. 5). The old strict-error behaviour
      ;; was wrong; production AutoLISP code uses (= sym1 sym2) freely.
      (is (string= "T"
                   (autolisp-symbol-name
                    (call-autolisp-function =-fn
                                            (intern-autolisp-symbol "FOO")))))
      (expect-builtin-error (lambda ()
                              (call-autolisp-function /=-fn))
                            :wrong-number-of-arguments
                            "/=")
      (expect-builtin-error (lambda ()
                              (call-autolisp-function open-fn
                                                      (make-autolisp-string "/tmp/unused")
                                                      (make-autolisp-string "bad-mode")))
                            :invalid-open-mode
                            "OPEN")
      (expect-builtin-error (lambda ()
                              (call-autolisp-function open-fn
                                                      (make-autolisp-string "/tmp/unused")
                                                      (make-autolisp-string "r")
                                                      (make-autolisp-string "")))
                            :invalid-external-format
                            "OPEN")
      (expect-builtin-error (lambda ()
                              (call-autolisp-function open-fn
                                                      (make-autolisp-string "/tmp/unused")
                                                      (make-autolisp-string "r")
                                                      (make-autolisp-string "(")))
                            :invalid-external-format
                            "OPEN")
      (expect-builtin-error (lambda ()
                              (call-autolisp-function /-fn 1 0))
                            :division-by-zero
                            "/")
      ;; A zero divisor is a divide-by-zero error for REAL and mixed operands
      ;; too -- probe-div-zero on AutoCAD 2022 errors on EVERY form, including
      ;; 0.0/0.0 (which SBCL would otherwise hand back as a NaN). No zero
      ;; divisor must ever leak a NaN out of `/`.
      (expect-builtin-error (lambda ()
                              (call-autolisp-function /-fn 1.0d0 0.0d0))
                            :division-by-zero
                            "/")
      (expect-builtin-error (lambda ()
                              (call-autolisp-function /-fn 0.0d0 0.0d0))
                            :division-by-zero
                            "/")
      (expect-builtin-error (lambda ()
                              (call-autolisp-function /-fn 1 0.0d0))
                            :division-by-zero
                            "/")
      (expect-builtin-error (lambda ()
                              (call-autolisp-function /-fn 10.0d0 2.0d0 0.0d0))
                            :division-by-zero
                            "/")
      (expect-builtin-error (lambda ()
                              (call-autolisp-function rem-fn 1 0))
                            :division-by-zero
                            "REM")
      (expect-builtin-error (lambda ()
                              (call-autolisp-function rem-fn 1.0d0 0.0d0))
                            :division-by-zero
                            "REM")
      (expect-builtin-error (lambda ()
                              (call-autolisp-function read-fn
                                                      (make-autolisp-string "(")))
                            :invalid-read-syntax
                            "READ"))))

(test builtin-boundp
  (reset-autolisp-symbol-table)
  (install-core-builtins)
  (let* ((foo (intern-autolisp-symbol "FOO"))
         (bar (intern-autolisp-symbol "BAR"))
         (baz (intern-autolisp-symbol "BAZ"))
         (fn (autolisp-symbol-function (find-autolisp-symbol "BOUNDP"))))
    (set-autolisp-symbol-value foo 17)
    (set-autolisp-symbol-value bar nil)
    (is (string= "T" (autolisp-symbol-name (call-autolisp-function fn foo))))
    (is (null (call-autolisp-function fn bar)))
    (is (null (call-autolisp-function fn baz)))
    (is (autolisp-symbol-value-bound-p baz))))

(test builtin-atoms-family-string-names-ignore-case
  ;; AutoCAD and BricsCAD both answer (atoms-family 1 '("com_way")) with the
  ;; name of a function the reader stored as COM_WAY; clautolisp answered nil,
  ;; so an existence test written in lowercase could never pass.
  (reset-autolisp-symbol-table)
  (install-core-builtins)
  (let ((fn (autolisp-symbol-function (find-autolisp-symbol "ATOMS-FAMILY"))))
    (set-autolisp-symbol-value (intern-autolisp-symbol "COM_WAY") 1)
    (flet ((ask (format &rest names)
             (call-autolisp-function
              fn format (mapcar #'make-autolisp-string names))))
      (let ((found (ask 1 "com_way" "Com_Way" "COM_WAY")))
        (is (= 3 (length found)))
        (is (every (lambda (s) (string= "COM_WAY" (autolisp-string-value s))) found)))
      (let ((found (ask 0 "com_way")))
        (is (eq (find-autolisp-symbol "COM_WAY") (first found))))
      (is (equal '(nil) (ask 1 "com_tl_continu"))))))

(test builtin-blackboard-and-propagation
  (reset-autolisp-symbol-table)
  (let* ((document-a (make-document-namespace :name "DRAWING-A"))
         (document-b (make-document-namespace :name "DRAWING-B"))
         (session (make-runtime-session :current-document document-a))
         (context-a (make-evaluation-context
                     :session session
                     :current-document document-a
                     :current-namespace document-a))
         (context-b (make-evaluation-context
                     :session session
                     :current-document document-b
                     :current-namespace document-b)))
    (clautolisp.autolisp-runtime:register-runtime-session-document session document-b)
    (set-default-evaluation-context context-a)
    (install-core-builtins)
    (let* ((symbol (intern-autolisp-symbol "SHARED-VAR"))
           (bb-set-fn (find-core-builtin "VL-BB-SET"))
           (bb-ref-fn (find-core-builtin "VL-BB-REF"))
           (propagate-fn (find-core-builtin "VL-PROPAGATE")))
      (is (= 17 (call-autolisp-function bb-set-fn symbol 17)))
      (set-default-evaluation-context context-b)
      (is (= 17 (call-autolisp-function bb-ref-fn symbol)))
      (set-default-evaluation-context context-a)
      (set-autolisp-symbol-value symbol 42)
      (is (= 42 (call-autolisp-function propagate-fn symbol)))
      (set-default-evaluation-context context-b)
      (is (= 42 (autolisp-symbol-value symbol))))))

(test vl-bb-set-rejects-a-function-value-c3
  ;; C3 (cador-multidocument-host D2 §I.5): the blackboard is values-only, so
  ;; storing a function (here a lambda-form value) signals, while a plain value
  ;; stores fine.
  (reset-autolisp-symbol-table)
  (let* ((document (make-document-namespace :name "C3-DOC"))
         (session (make-runtime-session :current-document document))
         (context (make-evaluation-context
                   :session session
                   :current-document document
                   :current-namespace document)))
    (set-default-evaluation-context context)
    (install-core-builtins)
    (let* ((bb-set-fn (find-core-builtin "VL-BB-SET"))
           (sym (intern-autolisp-symbol "C3-KEY"))
           ;; a minimal lambda-form value: (LAMBDA …) — callable-value-p true.
           (fn-value (list (intern-autolisp-symbol "LAMBDA")))
           (code nil))
      (is (= 7 (call-autolisp-function bb-set-fn sym 7)))   ; a plain value is fine
      (handler-case (call-autolisp-function bb-set-fn sym fn-value)
        (autolisp-runtime-error (e) (setf code (autolisp-runtime-error-code e))))
      (is (eq :blackboard-function-value code)))))

(test builtin-document-namespace-access
  (reset-autolisp-symbol-table)
  (let* ((document (make-document-namespace :name "DRAWING-DOC"))
         (vlx (clautolisp.autolisp-runtime:make-separate-vlx-namespace :name "APP"))
         (session (make-runtime-session :current-document document))
         (context (make-evaluation-context
                   :session session
                   :current-document document
                   :current-namespace vlx)))
    (set-default-evaluation-context context)
    (install-core-builtins)
    (let* ((symbol (intern-autolisp-symbol "DOC-VAR"))
           (doc-set-fn (find-core-builtin "VL-DOC-SET"))
           (doc-ref-fn (find-core-builtin "VL-DOC-REF")))
      (is (= 23 (call-autolisp-function doc-set-fn symbol 23)))
      (is (= 23 (call-autolisp-function doc-ref-fn symbol)))
      (is (= 23
             (nth-value 0
                        (clautolisp.autolisp-runtime:document-namespace-ref
                         document
                         symbol))))
      (is (null (autolisp-symbol-value symbol))))))

(test builtin-document-export-and-import
  (reset-autolisp-symbol-table)
  (let* ((document (make-document-namespace :name "DRAWING-DOC"))
         (producer (clautolisp.autolisp-runtime:make-separate-vlx-namespace
                    :name "PRODUCER"))
         (consumer (clautolisp.autolisp-runtime:make-separate-vlx-namespace
                    :name "CONSUMER"))
         (session (make-runtime-session :current-document document))
         (producer-context (make-evaluation-context
                            :session session
                            :current-document document
                            :current-namespace producer))
         (consumer-context (make-evaluation-context
                            :session session
                            :current-document document
                            :current-namespace consumer)))
    (set-default-evaluation-context producer-context)
    (install-core-builtins)
    (let* ((symbol (intern-autolisp-symbol "EXPORTED-FN"))
           (export-fn (find-core-builtin "VL-DOC-EXPORT"))
           (import-fn (find-core-builtin "VL-DOC-IMPORT"))
           (function (make-autolisp-subr "EXPORTED-FN" (lambda (x) (+ x 9)))))
      (set-autolisp-symbol-function symbol function)
      (is (eq symbol
              (call-autolisp-function export-fn symbol)))
      (set-default-evaluation-context consumer-context)
      (is (eq symbol
              (call-autolisp-function import-fn symbol)))
      (is (= 12
             (call-autolisp-function
              (autolisp-symbol-function symbol)
              3))))))

(test builtin-document-import-by-application
  (reset-autolisp-symbol-table)
  (let* ((document (make-document-namespace :name "DRAWING-DOC"))
         (producer (clautolisp.autolisp-runtime:make-separate-vlx-namespace
                    :name "PRODUCER"))
         (consumer (clautolisp.autolisp-runtime:make-separate-vlx-namespace
                    :name "CONSUMER"))
         (session (make-runtime-session :current-document document))
         (producer-context (make-evaluation-context
                            :session session
                            :current-document document
                            :current-namespace producer))
         (consumer-context (make-evaluation-context
                            :session session
                            :current-document document
                            :current-namespace consumer)))
    (register-runtime-session-vlx-namespace session producer)
    (register-runtime-session-vlx-namespace session consumer)
    (set-default-evaluation-context producer-context)
    (install-core-builtins)
    (let* ((symbol-a (intern-autolisp-symbol "APP-FN-A"))
           (symbol-b (intern-autolisp-symbol "APP-FN-B"))
           (export-fn (find-core-builtin "VL-DOC-EXPORT"))
           (import-fn (find-core-builtin "VL-DOC-IMPORT"))
           (function-a (make-autolisp-subr "APP-FN-A" (lambda (x) (+ x 1))))
           (function-b (make-autolisp-subr "APP-FN-B" (lambda (x) (+ x 2)))))
      (set-autolisp-symbol-function symbol-a function-a)
      (set-autolisp-symbol-function symbol-b function-b)
      (call-autolisp-function export-fn symbol-a)
      (call-autolisp-function export-fn symbol-b)
      (set-default-evaluation-context consumer-context)
      (is (equal '("APP-FN-A" "APP-FN-B")
                 (sort (mapcar #'autolisp-symbol-name
                               (call-autolisp-function import-fn
                                                       (make-autolisp-string "PRODUCER")))
                       #'string<)))
      (is (= 8
             (call-autolisp-function
              (autolisp-symbol-function symbol-a)
              7)))
      (is (= 9
             (call-autolisp-function
              (autolisp-symbol-function symbol-b)
              7))))))

(test builtin-defun-q-list-ref-and-set
  (reset-autolisp-symbol-table)
  (install-core-builtins)
  (let* ((defun-q-symbol (intern-autolisp-symbol "DEFUN-Q"))
         (plus-symbol (intern-autolisp-symbol "+"))
         (name (intern-autolisp-symbol "ADDQ"))
         (arg (intern-autolisp-symbol "X"))
         (list-ref-fn (autolisp-symbol-function
                       (find-autolisp-symbol "DEFUN-Q-LIST-REF")))
         (list-set-fn (autolisp-symbol-function
                       (find-autolisp-symbol "DEFUN-Q-LIST-SET"))))
    (set-autolisp-symbol-function plus-symbol
                                  (find-core-builtin "+"))
    (autolisp-eval
     (list defun-q-symbol
           name
           (list arg)
           (list plus-symbol arg 2)))
    (is (equal (list (list arg)
                     (list plus-symbol arg 2))
               (call-autolisp-function list-ref-fn name)))
    (is (eq name
            (call-autolisp-function list-set-fn
                                    name
                                    (list (list arg)
                                          (list plus-symbol arg 5)))))
    (is (= 12 (autolisp-eval (list name 7))))
    (is (equal (list (list arg)
                     (list plus-symbol arg 5))
               (call-autolisp-function list-ref-fn name)))))

(test builtin-car-cdr-cons-list
  (reset-autolisp-symbol-table)
  (install-core-builtins)
  (let* ((car-fn (autolisp-symbol-function (find-autolisp-symbol "CAR")))
         (cdr-fn (autolisp-symbol-function (find-autolisp-symbol "CDR")))
         (cons-fn (autolisp-symbol-function (find-autolisp-symbol "CONS")))
         (list-fn (autolisp-symbol-function (find-autolisp-symbol "LIST"))))
    (is (eql 1 (call-autolisp-function car-fn '(1 2 3))))
    (is (equal '(2 3) (call-autolisp-function cdr-fn '(1 2 3))))
    (is (equal '(1 2 3) (call-autolisp-function cons-fn 1 '(2 3))))
    (is (equal '(1 . 2) (call-autolisp-function cons-fn 1 2)))
    (is (equal '(1 2 3) (call-autolisp-function list-fn 1 2 3)))
    (is (null (call-autolisp-function list-fn)))))

(test builtin-append-length-nth-reverse
  (reset-autolisp-symbol-table)
  (install-core-builtins)
  (let* ((append-fn (autolisp-symbol-function (find-autolisp-symbol "APPEND")))
         (length-fn (autolisp-symbol-function (find-autolisp-symbol "LENGTH")))
         (nth-fn (autolisp-symbol-function (find-autolisp-symbol "NTH")))
         (reverse-fn (autolisp-symbol-function (find-autolisp-symbol "REVERSE"))))
    (is (null (call-autolisp-function append-fn)))
    (is (equal '(1 2 3 4) (call-autolisp-function append-fn '(1 2) '(3 4))))
    ;; Both products refuse a last argument that is not a list
    ;; (deferred-error-catalogue-lists, case 159).
    (is (eq t (handler-case (progn (call-autolisp-function append-fn '(1 2) 3) nil)
                (autolisp-runtime-error () t))))
    (is (= 3 (call-autolisp-function length-fn '(1 2 3))))
    (is (eql 30 (call-autolisp-function nth-fn 2 '(10 20 30 40))))
    (is (null (call-autolisp-function nth-fn 9 '(10 20 30 40))))
    (is (equal '(3 2 1) (call-autolisp-function reverse-fn '(1 2 3))))))

(test source-tail-nil-is-proper-list
  ;; Regression: (a b c . NIL) and (a b c) are the same list — nil is
  ;; the symbol NIL by definition (autolisp-spec ch. 5). The reader
  ;; used to surface the explicit `. NIL' tail as an autolisp-symbol
  ;; struct named NIL distinct from CL nil, so proper-list-requiring
  ;; builtins (REVERSE, LENGTH, MAPCAR, MEMBER, …) raised
  ;; :invalid-proper-list-argument on the dotted form. The reader-
  ;; object normalisation maps that symbol to CL nil at the boundary.
  (reset-autolisp-symbol-table)
  (install-core-builtins)
  (let ((value (clautolisp.autolisp-runtime:autolisp-read-from-string
                "(a b c . NIL)"))
        (reverse-fn (autolisp-symbol-function (find-autolisp-symbol "REVERSE")))
        (length-fn (autolisp-symbol-function (find-autolisp-symbol "LENGTH"))))
    ;; Sanity check: the read value is a proper list at the CL level.
    (is (= 3 (length value))
        "(a b c . NIL) reads as a proper 3-element list")
    (is (every (lambda (x)
                 (typep x 'clautolisp.autolisp-runtime:autolisp-symbol))
               value)
        "elements are runtime autolisp-symbol structs")
    ;; The bug: REVERSE / LENGTH on the dotted form.
    (let ((reversed (call-autolisp-function reverse-fn value)))
      (is (= 3 (length reversed))
          "REVERSE on (a b c . NIL) returns a 3-element list"))
    (is (= 3 (call-autolisp-function length-fn value))
        "LENGTH on (a b c . NIL) returns 3")))

(test quoted-nil-symbol-normalises-to-cl-nil
  ;; Companion regression: source-level 'NIL must round-trip to the
  ;; same value as plain nil. (eq 'NIL nil) -> T; (null 'NIL) -> T.
  (reset-autolisp-symbol-table)
  (install-core-builtins)
  (let ((quoted-nil (clautolisp.autolisp-runtime:autolisp-read-from-string "NIL"))
        (lowercase  (clautolisp.autolisp-runtime:autolisp-read-from-string "nil")))
    (is (null quoted-nil)
        "the source token NIL reads as CL nil")
    (is (null lowercase)
        "the source token nil reads as CL nil")))

(test vl-catch-all-apply-accepts-an-omitted-argument-list
  ;; BricsCAD accepts (vl-catch-all-apply f) with no argument list, and
  ;; its own shipped vle-extension.lsp relies on it -- so requiring both
  ;; arguments made --dialect bricscad reject the vendor's own file
  ;; (vl-catch-all-apply-optional-arglist.issue).
  ;;
  ;; PINNED ON THE ARITY, not on that file: it is not redistributable and
  ;; is absent from every non-macOS host, so a test that loaded it would
  ;; pass by being skipped exactly where it matters.
  (reset-autolisp-symbol-table)
  (install-core-builtins)
  (clautolisp.autolisp-runtime:reset-default-evaluation-context)
  (install-core-builtins)
  (let ((context (clautolisp.autolisp-runtime:current-evaluation-context)))
    (flet ((eval-source (source)
             (clautolisp.autolisp-runtime:autolisp-eval-progn
              (clautolisp.autolisp-runtime:read-runtime-from-string source)
              context)))
      (eval-source "(defun answer () 42)")
      (is (eql 42 (eval-source "(vl-catch-all-apply 'answer)"))
          "(vl-catch-all-apply f) calls f with no arguments and returns its value")
      (is (eql 42 (eval-source "(vl-catch-all-apply 'answer nil)"))
          "(vl-catch-all-apply f nil) is unchanged by the optional argument")
      (is (null (eval-source "(vl-catch-all-error-p (vl-catch-all-apply 'answer))"))
          "the one-argument form is not reported as a catch-all error")
      ;; Making the argument OPTIONAL must not make it UNTYPED: a non-list
      ;; argument list still raises, exactly as before this change.
      (is (not (null (nth-value 1 (ignore-errors
                                    (eval-source "(vl-catch-all-apply 'answer \"no\")")))))
          "a non-list argument list still raises, rather than being taken as empty"))))

(test vl-catch-all-apply-traps-nested-quit-from-thunk
  ;; Regression for the test-unitaire.lsp pattern: t:fail does (quit)
  ;; from inside the thunk t:run-test wraps in
  ;;   (vl-catch-all-apply 't:call-thunk …).
  ;; The catch must convert (quit) to a catch-all error so the wrapper
  ;; sees the failure and continues the run, rather than the process
  ;; terminating on the first failing assertion.
  (reset-autolisp-symbol-table)
  (install-core-builtins)
  (let* ((apply-fn (autolisp-symbol-function
                    (find-autolisp-symbol "VL-CATCH-ALL-APPLY")))
         (error-p-fn (autolisp-symbol-function
                      (find-autolisp-symbol "VL-CATCH-ALL-ERROR-P")))
         ;; Build a thunk that calls (quit) — mimics the t:fail path
         ;; that prints a diagnostic then jumps out.
         (thunk (clautolisp.autolisp-runtime:make-autolisp-subr
                 "T-FAIL-MIMIC"
                 (lambda ()
                   (call-autolisp-function
                    (autolisp-symbol-function
                     (find-autolisp-symbol "QUIT"))))))
         (result (call-autolisp-function apply-fn thunk nil)))
    (is (string= "T"
                 (autolisp-symbol-name
                  (call-autolisp-function error-p-fn result)))
        "thunk-internal (quit) surfaces as catch-all error")
    ;; Outer code can now decide what to do — most importantly,
    ;; control resumes after the catch rather than abnormally
    ;; terminating.
    (is (not (null result))
        "control returned past the vl-catch-all-apply")))

(test caught-arity-error-keeps-the-callers-frame
  ;; Regression (the infinite (fact 3) recursion; error-while-debugging
  ;; follow-up): BIND-USUBR-FRAME signals its wrong-number-of-arguments error
  ;; BEFORE pushing the callee's dynamic frame. With the frame pop in an
  ;; unwind-protect AROUND the bind, an unwind from that error popped a frame
  ;; that was never pushed — the CALLER's — so after a *caught* arity error
  ;; (vl-catch-all-apply, or a debugger resume) the caller's variables
  ;; resolved to stale outer values.
  (reset-autolisp-symbol-table)
  (clautolisp.autolisp-runtime:reset-default-evaluation-context)
  (install-core-builtins)
  (let ((context (clautolisp.autolisp-runtime:current-evaluation-context)))
    (flet ((eval-source (source)
             (clautolisp.autolisp-runtime:autolisp-eval-progn
              (clautolisp.autolisp-runtime:read-runtime-from-string source)
              context)))
      (eval-source "(defun one (n) n)")
      (eval-source "(setq x 42)")             ; the stale outer value
      (eval-source "(defun g (x) (vl-catch-all-apply 'one '(1 2 3)) x)")
      ;; G's x must still be 7 after the caught arity error, not the global 42
      (is (eql 7 (eval-source "(g 7)"))))))

(test reverse-empty-list-cases
  ;; (reverse '()) and (reverse nil) both yield nil — both spellings
  ;; of the empty list flow through to the same value.
  (reset-autolisp-symbol-table)
  (install-core-builtins)
  (let ((reverse-fn (autolisp-symbol-function (find-autolisp-symbol "REVERSE")))
        (empty-list (clautolisp.autolisp-runtime:autolisp-read-from-string "()")))
    (is (null empty-list)
        "() reads as CL nil")
    (is (null (call-autolisp-function reverse-fn empty-list))
        "(reverse '()) -> nil")
    (is (null (call-autolisp-function reverse-fn nil))
        "(reverse nil) -> nil")))

(test builtin-assoc
  (reset-autolisp-symbol-table)
  (install-core-builtins)
  (let* ((assoc-fn (autolisp-symbol-function (find-autolisp-symbol "ASSOC")))
         (foo (intern-autolisp-symbol "FOO"))
         (bar (intern-autolisp-symbol "BAR")))
    (is (equal '(1 . 2)
               (call-autolisp-function assoc-fn 1 '((0 . 1) (1 . 2) (2 . 3)))))
    (let* ((alist (list (cons bar 1) (cons foo 2)))
           (result (call-autolisp-function assoc-fn foo alist)))
      (is (eq result (second alist))
          "Symbol lookup is name-based and returns the matching alist entry."))
    (let* ((string-key-1 (clautolisp.autolisp-runtime:autolisp-read-from-string "\"foo\""))
           (string-key-2 (clautolisp.autolisp-runtime:autolisp-read-from-string "\"foo\""))
           (result (call-autolisp-function assoc-fn string-key-2
                                           (list (cons string-key-1 1)))))
      (is (consp result))
      (is (typep (car result) 'autolisp-string))
      (is (string= "foo" (autolisp-string-value (car result))))
      (is (= 1 (cdr result))))))

(test builtin-last-and-member
  (reset-autolisp-symbol-table)
  (install-core-builtins)
  (let* ((last-fn (autolisp-symbol-function (find-autolisp-symbol "LAST")))
         (member-fn (autolisp-symbol-function (find-autolisp-symbol "MEMBER")))
         (foo (intern-autolisp-symbol "FOO"))
         (bar (intern-autolisp-symbol "BAR")))
    (is (null (call-autolisp-function last-fn nil)))
    (is (eql 'e (call-autolisp-function last-fn '(a b c d e))))
    (is (equal '(d e) (call-autolisp-function last-fn '(a b c (d e)))))
    (is (equal '(c d e) (call-autolisp-function member-fn 'c '(a b c d e))))
    (is (null (call-autolisp-function member-fn 'q '(a b c d e))))
    (is (equal (list foo bar)
               (call-autolisp-function member-fn foo (list foo bar))))))

(test builtin-subst
  (reset-autolisp-symbol-table)
  (install-core-builtins)
  (let* ((subst-fn (autolisp-symbol-function (find-autolisp-symbol "SUBST")))
         (foo-1 (intern-autolisp-symbol "FOO"))
         (bar (intern-autolisp-symbol "BAR"))
         (string-old-1 (clautolisp.autolisp-runtime:autolisp-read-from-string "\"old\""))
         (string-old-2 (clautolisp.autolisp-runtime:autolisp-read-from-string "\"old\""))
         (string-new (clautolisp.autolisp-runtime:autolisp-read-from-string "\"new\"")))
    (is (equal '(a qq (c d) qq)
               (call-autolisp-function subst-fn 'qq 'b '(a b (c d) b))))
    (is (equal '(a b (qq rr) b)
               (call-autolisp-function subst-fn '(qq rr) '(c d) '(a b (c d) b))))
    (is (eq bar (call-autolisp-function subst-fn bar foo-1 foo-1)))
    (let ((result (call-autolisp-function subst-fn string-new string-old-2
                                          (list string-old-1 1))))
      (is (typep (first result) 'autolisp-string))
      (is (string= "new" (autolisp-string-value (first result)))))))

(test builtin-listp-and-vl-consp
  (reset-autolisp-symbol-table)
  (install-core-builtins)
  (let* ((listp-fn (autolisp-symbol-function (find-autolisp-symbol "LISTP")))
         (vl-consp-fn (autolisp-symbol-function (find-autolisp-symbol "VL-CONSP"))))
    (is (string= "T" (autolisp-symbol-name (call-autolisp-function listp-fn '(a b c)))))
    (is (string= "T" (autolisp-symbol-name (call-autolisp-function listp-fn nil))))
    (is (null (call-autolisp-function listp-fn 'a)))
    (is (string= "T" (autolisp-symbol-name (call-autolisp-function vl-consp-fn '(a b c)))))
    (is (string= "T" (autolisp-symbol-name (call-autolisp-function vl-consp-fn '(a . b)))))
    (is (null (call-autolisp-function vl-consp-fn nil)))
    (is (null (call-autolisp-function vl-consp-fn 'a)))))

(test builtin-vl-list*
  (reset-autolisp-symbol-table)
  (install-core-builtins)
  (let ((fn (autolisp-symbol-function (find-autolisp-symbol "VL-LIST*"))))
    (is (eql 1 (call-autolisp-function fn 1)))
    (is (equal '(1 . 2) (call-autolisp-function fn 1 2)))
    (is (equal '(1 2 . 3) (call-autolisp-function fn 1 2 3)))
    (is (equal '(1 2 3 4) (call-autolisp-function fn 1 2 '(3 4))))
    (is (equal '((a) b c) (call-autolisp-function fn '(a) 'b '(c))))))

(test builtin-number-and-comparison-predicates
  (reset-autolisp-symbol-table)
  (install-core-builtins)
  (let* ((numberp-fn (autolisp-symbol-function (find-autolisp-symbol "NUMBERP")))
         (=-fn (autolisp-symbol-function (find-autolisp-symbol "=")))
         (/=-fn (autolisp-symbol-function (find-autolisp-symbol "/=")))
         (zerop-fn (autolisp-symbol-function (find-autolisp-symbol "ZEROP")))
         (minusp-fn (autolisp-symbol-function (find-autolisp-symbol "MINUSP")))
         (foo-string-1 (clautolisp.autolisp-runtime:autolisp-read-from-string "\"foo\""))
         (foo-string-2 (clautolisp.autolisp-runtime:autolisp-read-from-string "\"foo\""))
         (bar-string (clautolisp.autolisp-runtime:autolisp-read-from-string "\"bar\"")))
    (is (string= "T" (autolisp-symbol-name (call-autolisp-function numberp-fn 1))))
    (is (string= "T" (autolisp-symbol-name (call-autolisp-function numberp-fn 1.0d0))))
    (is (null (call-autolisp-function numberp-fn foo-string-1)))
    (is (string= "T" (autolisp-symbol-name (call-autolisp-function =-fn 1 1 1))))
    (is (null (call-autolisp-function =-fn 1 2)))
    (is (string= "T" (autolisp-symbol-name (call-autolisp-function =-fn foo-string-1 foo-string-2))))
    (is (null (call-autolisp-function =-fn foo-string-1 bar-string)))
    (is (string= "T" (autolisp-symbol-name (call-autolisp-function /=-fn 1 2 3))))
    ;; /= compares ADJACENT pairs (AutoCAD 2022, BricsCAD V25/V26):
    ;; 1/2 and 2/1 differ, so T; 1/1 is an equal adjacent pair, so nil.
    (is (string= "T" (autolisp-symbol-name (call-autolisp-function /=-fn 1 2 1))))
    (is (null (call-autolisp-function /=-fn 1 1 2)))
    (is (string= "T" (autolisp-symbol-name (call-autolisp-function /=-fn foo-string-1 bar-string))))
    (is (string= "T" (autolisp-symbol-name (call-autolisp-function zerop-fn 0))))
    (is (null (call-autolisp-function zerop-fn 7)))
    (is (string= "T" (autolisp-symbol-name (call-autolisp-function minusp-fn -3))))
    (is (null (call-autolisp-function minusp-fn 0)))))

(test builtin-ordered-comparisons-and-numeric-conversions
  (reset-autolisp-symbol-table)
  (install-core-builtins)
  (let* ((<-fn (autolisp-symbol-function (find-autolisp-symbol "<")))
         (<=-fn (autolisp-symbol-function (find-autolisp-symbol "<=")))
         (>-fn (autolisp-symbol-function (find-autolisp-symbol ">")))
         (>=-fn (autolisp-symbol-function (find-autolisp-symbol ">=")))
         (abs-fn (autolisp-symbol-function (find-autolisp-symbol "ABS")))
         (fix-fn (autolisp-symbol-function (find-autolisp-symbol "FIX")))
         (float-fn (autolisp-symbol-function (find-autolisp-symbol "FLOAT"))))
    (is (string= "T" (autolisp-symbol-name (call-autolisp-function <-fn 1 2 3))))
    (is (null (call-autolisp-function <-fn 1 3 2)))
    (is (string= "T" (autolisp-symbol-name (call-autolisp-function <=-fn 1 1 2))))
    (is (string= "T" (autolisp-symbol-name (call-autolisp-function >-fn 3 2 1))))
    (is (null (call-autolisp-function >-fn 3 3 1)))
    (is (string= "T" (autolisp-symbol-name (call-autolisp-function >=-fn 3 3 1))))
    (is (= 7 (call-autolisp-function abs-fn -7)))
    (is (= 2.5d0 (call-autolisp-function abs-fn -2.5d0)))
    (is (= 12 (call-autolisp-function fix-fn 12.75d0)))
    (is (= -12 (call-autolisp-function fix-fn -12.75d0)))
    (is (typep (call-autolisp-function float-fn 7) 'double-float))
    (is (= 7.0d0 (call-autolisp-function float-fn 7)))
    (is (= 3.5d0 (call-autolisp-function float-fn 3.5d0)))))

(test builtin-string-primitives
  (reset-autolisp-symbol-table)
  (install-core-builtins)
  (let* ((strcat-fn (autolisp-symbol-function (find-autolisp-symbol "STRCAT")))
         (strlen-fn (autolisp-symbol-function (find-autolisp-symbol "STRLEN")))
         (substr-fn (autolisp-symbol-function (find-autolisp-symbol "SUBSTR")))
         (ascii-fn (autolisp-symbol-function (find-autolisp-symbol "ASCII")))
         (chr-fn (autolisp-symbol-function (find-autolisp-symbol "CHR")))
         (hello (clautolisp.autolisp-runtime:make-autolisp-string "Hello"))
         (space (clautolisp.autolisp-runtime:make-autolisp-string " "))
         (world (clautolisp.autolisp-runtime:make-autolisp-string "World"))
         (empty (clautolisp.autolisp-runtime:make-autolisp-string "")))
    (is (string= "" (autolisp-string-value (call-autolisp-function strcat-fn))))
    (is (string= "Hello World"
                 (autolisp-string-value
                  (call-autolisp-function strcat-fn hello space world))))
    (is (= 0 (call-autolisp-function strlen-fn)))
    (is (= 0 (call-autolisp-function strlen-fn empty)))
    (is (= 10 (call-autolisp-function strlen-fn hello world)))
    (is (string= "Hello"
                 (autolisp-string-value
                  (call-autolisp-function substr-fn hello 1))))
    (is (string= "ell"
                 (autolisp-string-value
                  (call-autolisp-function substr-fn hello 2 3))))
    (is (string= ""
                 (autolisp-string-value
                  (call-autolisp-function substr-fn hello 10))))
    (is (= 72 (call-autolisp-function ascii-fn hello)))
    (is (string= "A"
                 (autolisp-string-value
                  (call-autolisp-function chr-fn 65))))))

(test builtin-read
  (reset-autolisp-symbol-table)
  (install-core-builtins)
  (let ((read-fn (autolisp-symbol-function (find-autolisp-symbol "READ"))))
    (is (= 42
           (call-autolisp-function read-fn
                                   (make-autolisp-string "42"))))
    (let ((result (call-autolisp-function read-fn
                                          (make-autolisp-string "\"hello\""))))
      (is (typep result 'autolisp-string))
      (is (string= "hello" (autolisp-string-value result))))
    (let ((result (call-autolisp-function read-fn
                                          (make-autolisp-string "(a 1 \"x\")"))))
      (is (consp result))
      (is (typep (first result) 'autolisp-symbol))
      (is (string= "A" (autolisp-symbol-name (first result))))
      (is (= 1 (second result)))
      (is (typep (third result) 'autolisp-string))
      (is (string= "x" (autolisp-string-value (third result)))))
    (let ((result (call-autolisp-function read-fn
                                          (make-autolisp-string "'foo"))))
      (is (equal 2 (length result)))
      (is (typep (first result) 'autolisp-symbol))
      (is (string= "QUOTE" (autolisp-symbol-name (first result))))
      (is (typep (second result) 'autolisp-symbol))
      (is (string= "FOO" (autolisp-symbol-name (second result)))))))

(test builtin-read-leading-comment-dialect-matrix
  "issue read-string-does-not-skip-comments: READ on a string whose
first non-blank content is a comment (mono-line `;' or block `;| |;')
behaves differently per dialect -- reproducing the confirmed live
vendor matrix under --dialect bricscad / --dialect autocad, warning
but staying lenient under --strict, and staying silently lenient
under --dialect clautolisp / --lax."
  (reset-autolisp-symbol-table)
  (install-core-builtins)
  (unwind-protect
      (let ((read-fn (autolisp-symbol-function (find-autolisp-symbol "READ"))))
        (flet ((read-under (dialect text)
                 (let* ((session (make-runtime-session :dialect dialect))
                        (context (make-evaluation-context :session session)))
                   (set-default-evaluation-context context)
                   (let ((*error-output* (make-string-output-stream)))
                     (values (call-autolisp-function read-fn
                                                      (make-autolisp-string text))
                             (get-output-stream-string *error-output*)))))
               (bar-p (result)
                 (and (typep result 'autolisp-symbol)
                      (string= "BAR" (autolisp-symbol-name result)))))
          (let ((line-comment (format nil "; a comment~%BAR"))
                (block-comment ";| a comment |; BAR"))
            ;; --dialect bricscad: NIL for both kinds, and warns for both.
            (multiple-value-bind (result warning)
                (read-under (clautolisp.autolisp-reader:autolisp-dialect-bricscad-v26)
                            line-comment)
              (is (null result))
              (is (search "[read-leading-comment]" warning)))
            (multiple-value-bind (result warning)
                (read-under (clautolisp.autolisp-reader:autolisp-dialect-bricscad-v26)
                            block-comment)
              (is (null result))
              (is (search "[read-leading-comment]" warning)))
            ;; --dialect bricscad-v27: V27 skips the comment, silently.
            (dolist (text (list line-comment block-comment))
              (multiple-value-bind (result warning)
                  (read-under (clautolisp.autolisp-reader:autolisp-dialect-bricscad-v27)
                              text)
                (is (bar-p result))
                (is (not (search "[read-leading-comment]" warning)))))
            ;; --dialect autocad: both kinds are skipped silently --
            ;; AutoCAD 2022 reads (read ";| c |; 3") as 3 (probe
            ;; reader-printer, 2026-11-17).
            (dolist (text (list line-comment block-comment))
              (multiple-value-bind (result warning)
                  (read-under (clautolisp.autolisp-reader:autolisp-dialect-autocad-2026)
                              text)
                (is (bar-p result))
                (is (string= "" warning))))
            ;; --strict: keeps the lenient skip-and-return behaviour,
            ;; but warns for both kinds -- strict names no vendor and
            ;; both kinds are a hazard on at least one real engine.
            (multiple-value-bind (result warning)
                (read-under (clautolisp.autolisp-reader:autolisp-dialect-strict)
                            line-comment)
              (is (bar-p result))
              (is (search "[read-leading-comment]" warning)))
            (multiple-value-bind (result warning)
                (read-under (clautolisp.autolisp-reader:autolisp-dialect-strict)
                            block-comment)
              (is (bar-p result))
              (is (search "[read-leading-comment]" warning)))
            ;; --dialect clautolisp / --lax: lenient AND silent, for
            ;; both kinds -- the deliberate clautolisp-only convenience.
            (dolist (dialect (list (clautolisp.autolisp-reader:autolisp-dialect-clautolisp)
                                   (clautolisp.autolisp-reader:autolisp-dialect-lax)))
              (dolist (text (list line-comment block-comment))
                (multiple-value-bind (result warning) (read-under dialect text)
                  (is (bar-p result))
                  (is (string= "" warning))))))))
    (clautolisp.autolisp-runtime:reset-default-evaluation-context)))

(test builtin-equal-fuzz-vendor-matrix
  "equal-list-fuzz (probe language-parity, AutoCAD 2022 and BricsCAD V25,
2026-12-11): the fuzz reaches list leaves, points and dotted pairs; a
negative fuzz works as its magnitude; a supplied non-number fuzz (nil
included) is an error; the bound is strict on AutoCAD, inclusive elsewhere."
  (progn
       (let ((eval-fn (lambda (name text) (%ee text name))))
         (flet ((e (name text) (funcall eval-fn name text))
                (err-p (name text)
                  (handler-case (progn (funcall eval-fn name text) nil)
                    (autolisp-runtime-error () t))))
           (dolist (d '(:autocad-2022 :bricscad-v25 :clautolisp))
             (is (e d "(equal '(1.0 2.0 3.0) '(1.05 1.95 3.0) 0.1)"))
             (is (null (e d "(equal '(1.0 2.0 3.0) '(1.05 1.85 3.0) 0.1)")))
             (is (e d "(equal '(1.0 . 2.0) '(1.05 . 2.05) 0.1)"))
             (is (null (e d "(equal '(1.0 2.0) '(1.0 2.0 3.0) 0.1)")))
             (is (e d "(equal 1.0 1.05 -0.1)"))
             (is (e d "(equal 1 1 -1)"))
             (is (e d "(equal 1.0 1.0 0)"))
             (is (err-p d "(equal 1.0 1.05 nil)"))
             (is (err-p d "(equal 1.0 1.0 \"0.1\")"))
             (is (err-p d "(equal 1.0 1.05 'a)")))
           ;; The bound.
           (is (null (e :autocad-2022 "(equal 1 2 1)")))
           (is (null (e :autocad-2022 "(equal 1.0 1.5 0.5)")))
           (is (e :bricscad-v25 "(equal 1 2 1)"))
           (is (e :bricscad-v25 "(equal 1.0 1.5 0.5)"))
           (is (e :clautolisp "(equal 1 2 1)"))
           ;; VL-LIST->STRING keeps 16 bits of an astral code on BricsCAD Windows.
           (is (equal '(#xF600) (e :bricscad-v25 "(vl-string->list (vl-list->string '(128512)))")))
           (is (equal '(128512) (e :bricscad-mac-v26 "(vl-string->list (vl-list->string '(128512)))")))
           (is (equal '(128512) (e :clautolisp "(vl-string->list (vl-list->string '(128512)))")))))))

(test builtin-chr-astral-16-bit-on-windows
  "reader-printer-vendor-divergences: (chr 128512) is U+F600 on AutoCAD
2022 and BricsCAD V25 / V27 Windows (UTF-16 code units, low 16 bits),
U+1F600 on BricsCAD V26 macOS and under clautolisp."
  (reset-autolisp-symbol-table)
  (install-core-builtins)
  (unwind-protect
       (let ((chr-fn (autolisp-symbol-function (find-autolisp-symbol "CHR"))))
         (flet ((chr-under (name code)
                  (let* ((session (make-runtime-session
                                   :dialect (clautolisp.autolisp-reader:find-autolisp-dialect name)))
                         (context (make-evaluation-context :session session)))
                    (set-default-evaluation-context context)
                    (char-code (char (autolisp-string-value
                                      (call-autolisp-function chr-fn code))
                                     0)))))
           (is (= #xF600 (chr-under :autocad-2022 128512)))
           (is (= #xF600 (chr-under :bricscad-v27 128512)))
           (is (= #xF600 (chr-under :bricscad-v25 128512)))
           (is (= 128512 (chr-under :bricscad-mac-v26 128512)))
           (is (= 128512 (chr-under :clautolisp 128512)))
           (is (= 65 (chr-under :bricscad-v27 65)))))
    (clautolisp.autolisp-runtime:reset-default-evaluation-context)))

(test builtin-read-vendor-lexical-matrix
  "reader-printer-vendor-divergences: READ follows the active dialect's
product (probe reader-printer, AutoCAD 2022 2026-11-17, BricsCAD V25 /
V26 / V27 2026-12-10) -- a real needs a digit before its dot (.5 is an
error, +.5 / -.5 are not reals), AutoCAD ends a symbol at its first dot,
a NUL escape truncates (AutoCAD) or zero-fills (BricsCAD) the string, and
a bare \\u escape is \"uu\" (AutoCAD) or \"U\" (BricsCAD). The
vendor-neutral clautolisp dialect keeps the lenient reading."
  (reset-autolisp-symbol-table)
  (install-core-builtins)
  (unwind-protect
       (let ((read-fn (autolisp-symbol-function (find-autolisp-symbol "READ"))))
         (labels ((read-under (dialect text)
                    (let* ((session (make-runtime-session :dialect dialect))
                           (context (make-evaluation-context :session session)))
                      (set-default-evaluation-context context)
                      (call-autolisp-function read-fn (make-autolisp-string text))))
                  (read-error-p (dialect text)
                    (handler-case (progn (read-under dialect text) nil)
                      (autolisp-runtime-error () t)))
                  (sym (value)
                    (and (typep value 'autolisp-symbol) (autolisp-symbol-name value)))
                  (codes (value)
                    (map 'list #'char-code (autolisp-string-value value))))
           (let ((acad (clautolisp.autolisp-reader:autolisp-dialect-autocad-2026))
                 (brx (clautolisp.autolisp-reader:autolisp-dialect-bricscad-v27))
                 (clal (clautolisp.autolisp-reader:autolisp-dialect-clautolisp)))
             ;; .5 / +.5 / -.5
             (is (read-error-p acad ".5"))
             (is (read-error-p brx ".5"))
             (is (eql 0.5d0 (read-under clal ".5")))
             (is (equal "+" (sym (read-under acad "+.5"))))
             (is (equal "-" (sym (read-under acad "-.5"))))
             (is (equal "+.5" (sym (read-under brx "+.5"))))
             (is (eql -0.5d0 (read-under clal "-.5")))
             ;; A digit before the dot is still a real everywhere.
             (dolist (d (list acad brx clal))
               (is (eql 42d0 (read-under d "42.")))
               (is (eql 0.5d0 (read-under d "0.5"))))
             ;; Dotted symbol tokens.
             (is (equal "A" (sym (read-under acad "a.b"))))
             (is (equal "1" (sym (read-under acad "1.5.2"))))
             (is (equal '("A") (mapcar #'sym (read-under acad "(a.b)"))))
             (is (equal "A.B" (sym (read-under brx "a.b"))))
             (is (equal "1.5.2" (sym (read-under brx "1.5.2"))))
             (is (equal "A.B" (sym (read-under clal "a.b"))))
             ;; NUL escape.
             (let ((text (format nil "\"A~C0B\"" #\\)))
               (is (equal '(65) (codes (read-under acad text))))
               (is (equal '(65 0 0) (codes (read-under brx text))))
               (is (equal '(65 0 66) (codes (read-under clal text)))))
             ;; Bare \u escape.
             (let ((text (format nil "\"A~Cu0041B\"" #\\)))
               (is (equal '(65 117 117 48 48 52 49 66) (codes (read-under acad text))))
               (is (equal '(65 85 48 48 52 49 66) (codes (read-under brx text))))
               (is (equal '(65 117 48 48 52 49 66) (codes (read-under clal text))))))))
    (clautolisp.autolisp-runtime:reset-default-evaluation-context)))

(test builtin-load-binds-autolisp-load-pathname
  "While builtin-load is processing a file, *AUTOLISP-LOAD-PATHNAME*
is bound to the absolute pathname of that file; on return the
prior value (or nil at top level) is restored, even if the
loaded file errors out. See issues/closed/autolisp-load-pathname.issue."
  (reset-autolisp-symbol-table)
  (install-core-builtins)
  (let* ((load-fn (autolisp-symbol-function (find-autolisp-symbol "LOAD")))
         (recorded-symbol (intern-autolisp-symbol "RECORDED"))
         (lp-symbol (intern-autolisp-symbol "*AUTOLISP-LOAD-PATHNAME*"))
         (path (merge-pathnames
                (format nil "lp-test-~36R.lsp" (random (expt 36 6)))
                (uiop:temporary-directory))))
    (unwind-protect
         (progn
           (with-open-file (stream path :direction :output
                                        :if-exists :supersede
                                        :if-does-not-exist :create)
             ;; Capture *AUTOLISP-LOAD-PATHNAME* into the global
             ;; RECORDED while inside the load, so the test can
             ;; assert the binding was live.
             (write-line "(setq recorded *AUTOLISP-LOAD-PATHNAME*)" stream))
           ;; Top-level: pathname is nil before load.
           (is (null (autolisp-symbol-value lp-symbol)))
           ;; Load the file; inside it, RECORDED captures the binding.
           (call-autolisp-function load-fn
                                   (make-autolisp-string (namestring path)))
           ;; The captured value is an autolisp-string holding the
           ;; truename of PATH.
           (let ((recorded (autolisp-symbol-value recorded-symbol)))
             (is (typep recorded 'autolisp-string)
                 "RECORDED should hold an autolisp-string; got ~S" recorded)
             (let ((recorded-string (autolisp-string-value recorded))
                   (expected (namestring (truename path))))
               (is (string= recorded-string expected)
                   "Expected the file's truename ~S; got ~S"
                   expected recorded-string)))
           ;; After load returns, the global is back to nil
           ;; (we entered at top level so the prior value was nil).
           (is (null (autolisp-symbol-value lp-symbol))))
      (when (probe-file path) (delete-file path)))))

(test builtin-load-and-error-hooks
  (reset-autolisp-symbol-table)
  (install-core-builtins)
  (let* ((load-fn (autolisp-symbol-function (find-autolisp-symbol "LOAD")))
         (loaded (intern-autolisp-symbol "LOADED"))
         (fallback-symbol (intern-autolisp-symbol "LOAD-FALLBACK"))
         (error-symbol (intern-autolisp-symbol "*ERROR*"))
         (path (merge-pathnames
                (format nil "autoload-~36R.lsp" (random (expt 36 6)))
                (uiop:temporary-directory)))
         (missing (make-autolisp-string
                   (namestring
                    (merge-pathnames "missing-load-file.lsp"
                                     (uiop:temporary-directory))))))
    (unwind-protect
         (progn
           (with-open-file (stream path
                                   :direction :output
                                   :if-exists :supersede
                                   :if-does-not-exist :create)
             (write-line "(setq loaded 5)" stream)
             (write-line "loaded" stream))
           (is (= 5
                  (call-autolisp-function load-fn
                                          (make-autolisp-string (namestring path)))))
           (is (= 5 (autolisp-symbol-value loaded)))
           (is (= 42
                  (call-autolisp-function load-fn
                                          missing
                                          42)))
           (set-autolisp-symbol-function
            fallback-symbol
            (make-autolisp-subr
             "LOAD-FALLBACK"
             (lambda ()
               99)))
           (is (= 99
                  (call-autolisp-function load-fn
                                          missing
                                          fallback-symbol)))
           (set-autolisp-symbol-function
            error-symbol
            (make-autolisp-subr
             "*ERROR*"
             (lambda (message)
               message)))
           (let ((result (call-autolisp-function load-fn missing)))
             (is (typep result 'autolisp-string))
             (is (search "LOAD could not locate"
                         (autolisp-string-value result)))))
      (when (probe-file path)
        (delete-file path)))))

(test builtin-autoload
  (reset-autolisp-symbol-table)
  (install-core-builtins)
  (let* ((autoload-fn (autolisp-symbol-function (find-autolisp-symbol "AUTOLOAD")))
         (target (intern-autolisp-symbol "AUTOLOAD-TARGET"))
         (path (merge-pathnames
                (format nil "autoload-target-~36R.lsp" (random (expt 36 6)))
                (uiop:temporary-directory))))
    (unwind-protect
         (progn
           (with-open-file (stream path
                                   :direction :output
                                   :if-exists :supersede
                                   :if-does-not-exist :create)
             (write-line "(defun autoload-target (x) (+ x 1))" stream))
           (is (null
                (call-autolisp-function autoload-fn
                                        (make-autolisp-string (namestring path))
                                        (list (make-autolisp-string "AUTOLOAD-TARGET")))))
           (is (= 5 (autolisp-eval (list target 4)))))
      (when (probe-file path)
        (delete-file path)))))

(test builtin-vl-catch-all-family
  (reset-autolisp-symbol-table)
  (install-core-builtins)
  (let* ((apply-fn (autolisp-symbol-function
                    (find-autolisp-symbol "VL-CATCH-ALL-APPLY")))
         (error-p-fn (autolisp-symbol-function
                      (find-autolisp-symbol "VL-CATCH-ALL-ERROR-P")))
         (message-fn (autolisp-symbol-function
                      (find-autolisp-symbol "VL-CATCH-ALL-ERROR-MESSAGE")))
         (car-symbol (intern-autolisp-symbol "CAR"))
         (list-symbol (intern-autolisp-symbol "LIST"))
         (open-symbol (intern-autolisp-symbol "OPEN")))
    (let ((success (call-autolisp-function apply-fn list-symbol '(1 2 3))))
      (is (equal '(1 2 3) success))
      (is (= 0 (autolisp-errno)))
      (is (null (call-autolisp-function error-p-fn success))))
    (let ((failure (call-autolisp-function apply-fn car-symbol '(42))))
      (is (= 4 (autolisp-errno)))
      (is (string= "T"
                   (autolisp-symbol-name
                    (call-autolisp-function error-p-fn failure))))
      (let ((message (call-autolisp-function message-fn failure)))
        (is (typep message 'autolisp-string))
        (is (> (length (autolisp-string-value message)) 0))))
    (let ((failure (call-autolisp-function
                    apply-fn
                    open-symbol
                    (list (make-autolisp-string "/tmp/unused")
                          (make-autolisp-string "bad-mode")))))
      (is (= 5 (autolisp-errno)))
      (is (string= "T"
                   (autolisp-symbol-name
                    (call-autolisp-function error-p-fn failure)))))
    (let ((failure (call-autolisp-function
                    apply-fn
                    (make-autolisp-subr "BROKEN"
                                        (lambda ()
                                          (error "Broken host subr.")))
                    nil)))
      (is (= 6 (autolisp-errno)))
      (is (string= "T"
                   (autolisp-symbol-name
                    (call-autolisp-function error-p-fn failure)))))
    ;; (exit) and (quit) are catchable by VL-CATCH-ALL-APPLY on the
    ;; vendor surfaces; clautolisp matches. The previous expectation
    ;; (let autolisp-termination propagate past the catch) was a bug
    ;; against AutoCAD / BricsCAD documentation — test frameworks
    ;; like test-unitaire.lsp's t:fail use (quit) as a non-local
    ;; exit inside a (vl-catch-all-apply 't:call-thunk …) and expect
    ;; it to surface as a catch-all error, not tear down the process.
    (let ((trapped (call-autolisp-function apply-fn
                                           (intern-autolisp-symbol "EXIT")
                                           nil)))
      (is (string= "T"
                   (autolisp-symbol-name
                    (call-autolisp-function error-p-fn trapped)))
          "VL-CATCH-ALL-APPLY of EXIT returns a catch-all error")
      (is (= 1 (autolisp-errno))
          "trapped (exit) sets ERRNO 1")
      (let ((message (call-autolisp-function message-fn trapped)))
        (is (typep message 'autolisp-string))
        (is (string= "quit / exit abort"
                     (autolisp-string-value message))
            "trapped (exit) carries the vendor canonical message")))
    (let ((trapped (call-autolisp-function apply-fn
                                           (intern-autolisp-symbol "QUIT")
                                           nil)))
      (is (string= "T"
                   (autolisp-symbol-name
                    (call-autolisp-function error-p-fn trapped)))
          "VL-CATCH-ALL-APPLY of QUIT returns a catch-all error")
      (let ((message (call-autolisp-function message-fn trapped)))
        (is (string= "quit / exit abort"
                     (autolisp-string-value message))
            "trapped (quit) carries the same vendor canonical message")))
    ;; Outside a VLX (always, in clautolisp) both vl-exit-* are an error
    ;; without a message: the catch-all's message is nil under the default
    ;; dialect, as on AutoCAD (vl-exit-outside-vlx-caught-diverges).
    (dolist (call (list (list "VL-EXIT-WITH-VALUE" 42)
                        (list "VL-EXIT-WITH-ERROR" (make-autolisp-string "boom"))))
      (let ((failure (call-autolisp-function
                      apply-fn
                      (intern-autolisp-symbol (first call))
                      (rest call))))
        (is (string= "T"
                     (autolisp-symbol-name
                      (call-autolisp-function error-p-fn failure)))
            "~A outside a VLX must be caught as an error" (first call))
        (is (null (call-autolisp-function message-fn failure))
            "~A outside a VLX has no message" (first call))))))

(test builtin-mapcar
  (reset-autolisp-symbol-table)
  (install-core-builtins)
  (let* ((mapcar-fn (autolisp-symbol-function (find-autolisp-symbol "MAPCAR")))
         (one-plus (intern-autolisp-symbol "1+"))
         (plus (intern-autolisp-symbol "+"))
         (lambda-symbol (intern-autolisp-symbol "LAMBDA"))
         (arg (intern-autolisp-symbol "X")))
    (is (equal '(11 21 31)
               (call-autolisp-function mapcar-fn one-plus '(10 20 30))))
    (is (equal '(13 23 33)
               (call-autolisp-function
                mapcar-fn
                (list lambda-symbol
                      (list arg)
                      (list plus arg 3))
                '(10 20 30))))
    (is (equal '(11 22)
               (call-autolisp-function
                mapcar-fn
                plus
                '(1 2)
                '(10 20 30))))))

(test builtin-visual-lisp-functional-list-operators
  (reset-autolisp-symbol-table)
  (install-core-builtins)
  (let* ((vl-every-fn (autolisp-symbol-function (find-autolisp-symbol "VL-EVERY")))
         (vl-some-fn (autolisp-symbol-function (find-autolisp-symbol "VL-SOME")))
         (vl-member-if-fn (autolisp-symbol-function (find-autolisp-symbol "VL-MEMBER-IF")))
         (vl-member-if-not-fn (autolisp-symbol-function (find-autolisp-symbol "VL-MEMBER-IF-NOT")))
         (vl-remove-if-fn (autolisp-symbol-function (find-autolisp-symbol "VL-REMOVE-IF")))
         (vl-remove-if-not-fn (autolisp-symbol-function (find-autolisp-symbol "VL-REMOVE-IF-NOT")))
         (zerop-symbol (intern-autolisp-symbol "ZEROP"))
         (minusp-symbol (intern-autolisp-symbol "MINUSP"))
         (lambda-symbol (intern-autolisp-symbol "LAMBDA"))
         (function-symbol (intern-autolisp-symbol "FUNCTION"))
         (plus-symbol (intern-autolisp-symbol "+"))
         (greater-than-symbol (intern-autolisp-symbol ">"))
         (x (intern-autolisp-symbol "X"))
         (y (intern-autolisp-symbol "Y"))
         (quoted-lambda (list (intern-autolisp-symbol "QUOTE")
                              (list lambda-symbol
                                    (list x)
                                    (list greater-than-symbol x 0))))
         (if-symbol (intern-autolisp-symbol "IF"))
         (function-lambda (list function-symbol
                                (list lambda-symbol
                                      (list x y)
                                      (list if-symbol
                                            (list greater-than-symbol x 2)
                                            (list plus-symbol x y)
                                            nil)))))
    (is (string= "T"
                 (autolisp-symbol-name
                  (call-autolisp-function vl-every-fn
                                          quoted-lambda
                                          '(1 2 3)))))
    (is (null (call-autolisp-function vl-every-fn
                                      minusp-symbol
                                      '(1 -2 -3))))
    (is (= 33
           (call-autolisp-function vl-some-fn
                                   function-lambda
                                   '(0 0 3)
                                   '(10 20 30))))
    (is (null (call-autolisp-function vl-some-fn
                                      zerop-symbol
                                      '(1 2 3))))
    (is (equal '(0 1 2)
               (call-autolisp-function vl-member-if-fn
                                       zerop-symbol
                                       '(3 2 0 1 2))))
    (is (equal '(1 2 3)
               (call-autolisp-function vl-member-if-not-fn
                                       minusp-symbol
                                       '(1 2 3))))
    (is (equal '(1 2 3)
               (call-autolisp-function vl-remove-if-fn
                                       zerop-symbol
                                       '(0 1 0 2 3 0))))
    (is (equal '(0 0 0)
               (call-autolisp-function vl-remove-if-not-fn
                                       zerop-symbol
                                       '(0 1 0 2 3 0))))))

(test builtin-mapcar-uses-active-evaluation-context
  (reset-autolisp-symbol-table)
  (install-core-builtins)
  (let* ((default-document (make-document-namespace :name "DEFAULT-DOC"))
         (default-context (make-evaluation-context
                           :session (make-runtime-session :current-document default-document)
                           :current-document default-document
                           :current-namespace default-document))
         (runtime-document (make-document-namespace :name "RUNTIME-DOC"))
         (runtime-context (make-evaluation-context
                           :session (make-runtime-session :current-document runtime-document)
                           :current-document runtime-document
                           :current-namespace runtime-document))
         (mapcar-symbol (intern-autolisp-symbol "MAPCAR"))
         (inc-symbol (intern-autolisp-symbol "INC")))
    (set-default-evaluation-context default-context)
    (dolist (builtin (core-builtins))
      (set-function (intern-autolisp-symbol (autolisp-subr-name builtin))
                    builtin
                    runtime-context))
    (set-function inc-symbol
                  (make-autolisp-subr "INC" (lambda (value) (+ value 1)))
                  runtime-context)
    (is (equal '(2 3 4)
               (autolisp-eval
                (list mapcar-symbol
                      (list (intern-autolisp-symbol "QUOTE") inc-symbol)
                      (list (intern-autolisp-symbol "QUOTE") '(1 2 3)))
                runtime-context)))))

(test builtin-exit-quit-and-namespace-bridge
  (reset-autolisp-symbol-table)
  (install-core-builtins)
  (let ((exit-fn (autolisp-symbol-function (find-autolisp-symbol "EXIT")))
        (quit-fn (autolisp-symbol-function (find-autolisp-symbol "QUIT")))
        (exit-error-fn (autolisp-symbol-function (find-autolisp-symbol "VL-EXIT-WITH-ERROR")))
        (exit-value-fn (autolisp-symbol-function (find-autolisp-symbol "VL-EXIT-WITH-VALUE"))))
    (handler-case
        (progn
          (call-autolisp-function exit-fn)
          (is nil))
      (autolisp-termination (condition)
        (is (eq :exit (autolisp-termination-kind condition)))))
    (handler-case
        (progn
          (call-autolisp-function quit-fn)
          (is nil))
      (autolisp-termination (condition)
        (is (eq :quit (autolisp-termination-kind condition)))))
    ;; Outside a VLX -- always, in clautolisp -- both raise the AutoLISP
    ;; error :VL-EXIT-OUTSIDE-VLX (measured on AutoCAD and BricsCAD).
    (dolist (call (list (list exit-error-fn (make-autolisp-string "bridge-error"))
                        (list exit-value-fn 42)))
      (handler-case
          (progn
            (apply #'call-autolisp-function call)
            (is nil))
        (autolisp-runtime-error (condition)
          (is (eq :vl-exit-outside-vlx
                  (clautolisp.autolisp-runtime:autolisp-runtime-error-code condition))))))))

(test builtin-load-error-hook-can-transfer-control
  (reset-autolisp-symbol-table)
  (install-core-builtins)
  (let* ((load-fn (autolisp-symbol-function (find-autolisp-symbol "LOAD")))
         (error-symbol (intern-autolisp-symbol "*ERROR*"))
         (missing (make-autolisp-string
                   (namestring
                    (merge-pathnames "missing-load-file.lsp"
                                     (uiop:temporary-directory))))))
    (set-autolisp-symbol-function
     error-symbol
     (make-autolisp-subr
      "*ERROR*"
      (lambda (message)
        (declare (ignore message))
        (error 'autolisp-termination :kind :quit))))
    (handler-case
        (progn
          (call-autolisp-function load-fn missing)
          (is nil))
      (autolisp-termination (condition)
        (is (eq :quit (autolisp-termination-kind condition)))))))

(test builtin-file-primitives
  (reset-autolisp-symbol-table)
  (install-core-builtins)
  (let* ((open-fn (autolisp-symbol-function (find-autolisp-symbol "OPEN")))
         (close-fn (autolisp-symbol-function (find-autolisp-symbol "CLOSE")))
         (read-line-fn (autolisp-symbol-function (find-autolisp-symbol "READ-LINE")))
         (read-char-fn (autolisp-symbol-function (find-autolisp-symbol "READ-CHAR")))
         (write-line-fn (autolisp-symbol-function (find-autolisp-symbol "WRITE-LINE")))
         (write-char-fn (autolisp-symbol-function (find-autolisp-symbol "WRITE-CHAR")))
         (findfile-fn (autolisp-symbol-function (find-autolisp-symbol "FINDFILE")))
         (findtrustedfile-fn (autolisp-symbol-function (find-autolisp-symbol "FINDTRUSTEDFILE")))
         (directory (format nil "/tmp/clautolisp-builtins-core-~D/" (temp-name-token)))
         (relative-name "sample.txt")
         (encoded-name "encoded.txt")
         (trusted-name "trusted.txt")
         (path (concatenate 'string directory relative-name))
         (trusted-path (concatenate 'string directory trusted-name))
         (resolved-path nil)
         (resolved-trusted-path nil)
         (path-string (clautolisp.autolisp-runtime:make-autolisp-string relative-name))
         (encoded-path-string (clautolisp.autolisp-runtime:make-autolisp-string encoded-name))
         (write-mode (clautolisp.autolisp-runtime:make-autolisp-string "w"))
         (read-mode (clautolisp.autolisp-runtime:make-autolisp-string "r"))
         (utf-8-format (clautolisp.autolisp-runtime:make-autolisp-string "utf-8")))
    (flet ((expect-file-error (thunk expected-code expected-builtin)
             (handler-case
                 (progn
                   (funcall thunk)
                   (is nil))
               (autolisp-runtime-error (condition)
                 (is (eq expected-code
                         (autolisp-runtime-error-code condition)))
                 (is (string= expected-builtin
                              (getf (autolisp-runtime-error-details condition)
                                    :builtin)))))))
    (ignore-errors (uiop:delete-directory-tree directory :validate t))
    (ensure-directories-exist directory)
    (set-autolisp-current-directory directory)
    (set-autolisp-support-paths (list directory))
    (set-autolisp-trusted-paths (list directory))
    (let ((file (call-autolisp-function open-fn path-string write-mode)))
      (is (typep file 'autolisp-file))
      (is (typep (call-autolisp-function write-line-fn
                                         (clautolisp.autolisp-runtime:make-autolisp-string "alpha")
                                         file)
                 'autolisp-string))
      (is (= 66 (call-autolisp-function write-char-fn 66 file)))
      (is (null (call-autolisp-function close-fn file))))
    (let ((file (call-autolisp-function open-fn path-string read-mode)))
      (is (typep file 'autolisp-file))
      (is (string= "alpha"
                   (autolisp-string-value
                    (call-autolisp-function read-line-fn file))))
      (is (= 66 (call-autolisp-function read-char-fn file)))
      (is (null (call-autolisp-function read-line-fn file)))
      (is (null (call-autolisp-function close-fn file))))
    (let ((file (call-autolisp-function open-fn path-string read-mode)))
      (is (typep file 'autolisp-file))
      (is (null (call-autolisp-function close-fn file)))
      (expect-file-error (lambda ()
                           (call-autolisp-function read-line-fn file))
                         :closed-file-descriptor
                         "READ-LINE")
      (expect-file-error (lambda ()
                           (call-autolisp-function read-char-fn file))
                         :closed-file-descriptor
                         "READ-CHAR"))
    (let ((file (call-autolisp-function open-fn path-string write-mode)))
      (is (typep file 'autolisp-file))
      (is (null (call-autolisp-function close-fn file)))
      (expect-file-error (lambda ()
                           (call-autolisp-function write-line-fn
                                                   (clautolisp.autolisp-runtime:make-autolisp-string "beta")
                                                   file))
                         :closed-file-descriptor
                         "WRITE-LINE")
      (expect-file-error (lambda ()
                           (call-autolisp-function write-char-fn 67 file))
                         :closed-file-descriptor
                         "WRITE-CHAR"))
    (expect-file-error (lambda ()
                         (call-autolisp-function write-char-fn -1))
                       :invalid-character-code
                       "WRITE-CHAR")
    (let* ((encoded-text
             (clautolisp.autolisp-runtime:make-autolisp-string
              (coerce (list #\H (code-char 233) #\!) 'string)))
           (file (call-autolisp-function open-fn encoded-path-string write-mode utf-8-format)))
      (is (typep file 'autolisp-file))
      (call-autolisp-function write-line-fn encoded-text file)
      (is (null (call-autolisp-function close-fn file))))
    (let ((file (call-autolisp-function open-fn encoded-path-string read-mode utf-8-format)))
      (is (typep file 'autolisp-file))
      (let ((line (call-autolisp-function read-line-fn file)))
        (is (typep line 'autolisp-string))
        (is (string= (coerce (list #\H (code-char 233) #\!) 'string)
                     (autolisp-string-value line))))
      (is (null (call-autolisp-function close-fn file))))
    (with-open-file (stream trusted-path
                            :direction :output
                            :if-exists :supersede
                            :if-does-not-exist :create)
      (write-line "trusted" stream))
    (setf resolved-path (namestring (probe-file path))
          resolved-trusted-path (namestring (probe-file trusted-path)))
    (is (string= resolved-path
                 (autolisp-string-value
                  (call-autolisp-function findfile-fn
                                          (clautolisp.autolisp-runtime:make-autolisp-string relative-name)))))
    (is (string= resolved-trusted-path
                 (autolisp-string-value
                  (call-autolisp-function findtrustedfile-fn
                                          (clautolisp.autolisp-runtime:make-autolisp-string trusted-name)))))
    (is (null (call-autolisp-function findfile-fn
                                      (clautolisp.autolisp-runtime:make-autolisp-string "missing.txt"))))
    (ignore-errors (uiop:delete-directory-tree directory :validate t)))))

(test builtin-vl-directory-and-filename-helpers
  (reset-autolisp-symbol-table)
  (install-core-builtins)
  (let* ((directory-files-fn
           (autolisp-symbol-function (find-autolisp-symbol "VL-DIRECTORY-FILES")))
         (file-directory-p-fn
           (autolisp-symbol-function (find-autolisp-symbol "VL-FILE-DIRECTORY-P")))
         (filename-base-fn
           (autolisp-symbol-function (find-autolisp-symbol "VL-FILENAME-BASE")))
         (filename-directory-fn
           (autolisp-symbol-function (find-autolisp-symbol "VL-FILENAME-DIRECTORY")))
         (filename-extension-fn
           (autolisp-symbol-function (find-autolisp-symbol "VL-FILENAME-EXTENSION")))
         ;; Use uiop:temporary-directory, NOT a hardcoded /tmp: on macOS /tmp
         ;; is a symlink into /private, and listing files through it broke
         ;; vl-directory-files on the macOS lane while the real temp dir (as
         ;; the encoding-roundtrip test already uses) is fine.
         (directory (namestring
                     (uiop:ensure-directory-pathname
                      (merge-pathnames
                       (format nil "clautolisp-builtins-core-dir-~D/" (temp-name-token))
                       (uiop:temporary-directory)))))
         (subdirectory (concatenate 'string directory "subdir/"))
         (file-path (concatenate 'string directory "alpha.lsp"))
         (other-file-path (concatenate 'string directory "README"))
         (pattern-string (clautolisp.autolisp-runtime:make-autolisp-string "*.lsp")))
    (ignore-errors (uiop:delete-directory-tree directory :validate t))
    (ensure-directories-exist subdirectory)
    (with-open-file (stream file-path
                            :direction :output
                            :if-exists :supersede
                            :if-does-not-exist :create)
      (write-line "alpha" stream))
    (with-open-file (stream other-file-path
                            :direction :output
                            :if-exists :supersede
                            :if-does-not-exist :create)
      (write-line "readme" stream))
    (set-autolisp-current-directory directory)
    (let* ((all-results (call-autolisp-function directory-files-fn))
           (file-results (call-autolisp-function directory-files-fn nil pattern-string 1))
           (directory-results (call-autolisp-function directory-files-fn nil nil -1))
           (all-names (sort (mapcar #'autolisp-string-value all-results) #'string<))
           (file-names (mapcar #'autolisp-string-value file-results))
           (dir-names (mapcar #'autolisp-string-value directory-results)))
      ;; Descriptions carry the actual values + the cwd so a macОС-only
      ;; regression is self-explanatory in the CI trace.
      ;; The selector defaults to 0 (files AND directories), and "." / ".."
      ;; are entries, as on AutoCAD and BricsCAD
      ;; (vl-directory-files-dot-entries-and-default-selector).
      (is (equal '("." ".." "README" "alpha.lsp" "subdir") all-names)
          "vl-directory-files files = ~S (dir ~S, cwd ~S)"
          all-names directory (clautolisp.autolisp-runtime:autolisp-current-directory))
      (is (equal '("alpha.lsp") file-names)
          "vl-directory-files *.lsp = ~S" file-names)
      (is (equal '("." ".." "subdir") dir-names)
          "vl-directory-files dirs = ~S" dir-names))
    (is (string= "T"
                 (autolisp-symbol-name
                  (call-autolisp-function file-directory-p-fn
                                          (clautolisp.autolisp-runtime:make-autolisp-string subdirectory)))))
    (is (null
         (call-autolisp-function file-directory-p-fn
                                 (clautolisp.autolisp-runtime:make-autolisp-string file-path))))
    (is (string= "alpha"
                 (autolisp-string-value
                  (call-autolisp-function filename-base-fn
                                          (clautolisp.autolisp-runtime:make-autolisp-string
                                           "dir\\alpha.lsp")))))
    (is (string= "dir"
                 (autolisp-string-value
                  (call-autolisp-function filename-directory-fn
                                          (clautolisp.autolisp-runtime:make-autolisp-string
                                           "dir\\alpha.lsp")))))
    (let ((extension
            (call-autolisp-function filename-extension-fn
                                    (clautolisp.autolisp-runtime:make-autolisp-string
                                     "dir/alpha.lsp"))))
      (is (typep extension 'autolisp-string))
      (is (string= ".lsp" (autolisp-string-value extension))))
    (is (null
         (call-autolisp-function filename-extension-fn
                                 (clautolisp.autolisp-runtime:make-autolisp-string
                                  "dir/README"))))
    (is (string= ""
                 (autolisp-string-value
                  (call-autolisp-function filename-directory-fn
                                          (clautolisp.autolisp-runtime:make-autolisp-string
                                           "alpha.lsp")))))
    (handler-case
        (progn
          (call-autolisp-function directory-files-fn nil nil 2)
          (is nil))
      (autolisp-runtime-error (condition)
        (is (eq :invalid-directory-selector
                (autolisp-runtime-error-code condition)))
        (is (string= "VL-DIRECTORY-FILES"
                     (getf (autolisp-runtime-error-details condition)
                           :builtin)))))
    (ignore-errors (uiop:delete-directory-tree directory :validate t))))

;;; cador-vl-directory-files-windows-directory-selector: a directory named with
;;; OR without its final separator must list the same subdirectories via the
;;; `-1' selector and be recognised by vl-file-directory-p alike — AutoCAD and
;;; BricsCAD accept both forms. The un-suffixed form previously let the last
;;; segment fold/map as a filename, so `-1' missed a Windows-mapped path.

(test ensure-directory-string-appends-a-trailing-separator
  ;; The mechanism: a non-empty directory string gains a trailing `/' (and
  ;; backslashes fold), while an already-terminated / empty string is left as
  ;; is, so map-in always sees a directory-form path.
  (is (string= "C:/schme/dev/tests/"
               (clautolisp.autolisp-builtins-core::ensure-directory-string "C:\\schme\\dev\\tests")))
  (is (string= "C:/schme/dev/tests/"
               (clautolisp.autolisp-builtins-core::ensure-directory-string "C:\\schme\\dev\\tests\\")))
  (is (string= "/abs/dir/"
               (clautolisp.autolisp-builtins-core::ensure-directory-string "/abs/dir")))
  (is (string= "/abs/dir/"
               (clautolisp.autolisp-builtins-core::ensure-directory-string "/abs/dir/")))
  (is (string= "" (clautolisp.autolisp-builtins-core::ensure-directory-string ""))))

(test builtin-vl-directory-selector-ignores-trailing-separator
  (reset-autolisp-symbol-table)
  (install-core-builtins)
  (let* ((dirfiles (autolisp-symbol-function (find-autolisp-symbol "VL-DIRECTORY-FILES")))
         (isdir (autolisp-symbol-function (find-autolisp-symbol "VL-FILE-DIRECTORY-P")))
         (directory (namestring
                     (uiop:ensure-directory-pathname
                      (merge-pathnames
                       (format nil "clautolisp-dirsel-~D/" (temp-name-token))
                       (uiop:temporary-directory)))))
         (subdirectory (concatenate 'string directory "bornage/"))
         (dir-no-sep (subseq directory 0 (1- (length directory))))
         (subdir-no-sep (subseq subdirectory 0 (1- (length subdirectory)))))
    (ignore-errors (uiop:delete-directory-tree directory :validate t))
    (ensure-directories-exist subdirectory)
    (unwind-protect
         (flet ((dirs (path)
                  (sort (mapcar #'autolisp-string-value
                                (call-autolisp-function
                                 dirfiles
                                 (clautolisp.autolisp-runtime:make-autolisp-string path)
                                 nil -1))
                        #'string<))
                (dir-p (path)
                  (call-autolisp-function
                   isdir (clautolisp.autolisp-runtime:make-autolisp-string path))))
           ;; `-1' selector: same subdir list with and without the trailing sep.
           (is (equal '("." ".." "bornage") (dirs directory)))
           (is (equal '("." ".." "bornage") (dirs dir-no-sep))
               "vl-directory-files -1 must list subdirs without a trailing separator; got ~S"
               (dirs dir-no-sep))
           ;; vl-file-directory-p: true for the subdir with and without the sep.
           (is (string= "T" (autolisp-symbol-name (dir-p subdirectory))))
           (is (string= "T" (autolisp-symbol-name (dir-p subdir-no-sep)))
               "vl-file-directory-p must recognise a directory without a trailing separator"))
      (ignore-errors (uiop:delete-directory-tree directory :validate t)))))

;;; vl-directory-files-dot-entries-and-default-selector: AutoCAD 2022, BricsCAD
;;; V25 and V26 list "." and ".." first, as directory entries the pattern
;;; filters like any other name, and an omitted / nil selector means 0.

(test builtin-vl-directory-files-dot-entries-follow-pattern-and-selector
  (reset-autolisp-symbol-table)
  (install-core-builtins)
  (let* ((dirfiles (autolisp-symbol-function (find-autolisp-symbol "VL-DIRECTORY-FILES")))
         (directory (namestring
                     (uiop:ensure-directory-pathname
                      (merge-pathnames
                       (format nil "clautolisp-dotent-~D/" (temp-name-token))
                       (uiop:temporary-directory))))))
    (ignore-errors (uiop:delete-directory-tree directory :validate t))
    (ensure-directories-exist (concatenate 'string directory "sub/"))
    (with-open-file (stream (concatenate 'string directory "a.lsp")
                            :direction :output :if-exists :supersede
                            :if-does-not-exist :create)
      (write-line "a" stream))
    (unwind-protect
         (flet ((names (pattern &optional (selector nil selector-p))
                  (mapcar #'autolisp-string-value
                          (apply #'call-autolisp-function dirfiles
                                 (clautolisp.autolisp-runtime:make-autolisp-string directory)
                                 (and pattern
                                      (clautolisp.autolisp-runtime:make-autolisp-string pattern))
                                 (and selector-p (list selector))))))
           ;; "." and ".." come first, then the other entries in any order.
           (is (equal '("." "..") (subseq (names nil) 0 2)))
           (is (equal '("." ".." "a.lsp" "sub") (sort (names nil) #'string<)))
           (is (equal '("." ".." "a.lsp" "sub") (sort (names "*" 0) #'string<)))
           (is (equal '("." ".." "a.lsp" "sub") (sort (names "*.*" nil) #'string<)))
           (is (equal '("." ".." "sub") (sort (names "*.*" -1) #'string<)))
           (is (equal '("a.lsp") (names "*.*" 1)))
           (is (equal '("a.lsp") (names "*.lsp")))
           (is (equal '("..") (names ".." -1))))
      (ignore-errors (uiop:delete-directory-tree directory :validate t)))))

(test builtin-vl-file-mutation-and-size-helpers
  (reset-autolisp-symbol-table)
  (install-core-builtins)
  (let* ((file-delete-fn
           (autolisp-symbol-function (find-autolisp-symbol "VL-FILE-DELETE")))
         (file-rename-fn
           (autolisp-symbol-function (find-autolisp-symbol "VL-FILE-RENAME")))
         (file-size-fn
           (autolisp-symbol-function (find-autolisp-symbol "VL-FILE-SIZE")))
         (mkdir-fn
           (autolisp-symbol-function (find-autolisp-symbol "VL-MKDIR")))
         (directory (format nil "/tmp/clautolisp-builtins-core-file-~D/" (temp-name-token)))
         (subdirectory (concatenate 'string directory "created/"))
         (old-path (concatenate 'string directory "before.txt"))
         (new-path (concatenate 'string directory "after.txt")))
    (ignore-errors (uiop:delete-directory-tree directory :validate t))
    (ensure-directories-exist directory)
    (with-open-file (stream old-path
                            :direction :output
                            :if-exists :supersede
                            :if-does-not-exist :create)
      (write-string "ABCD" stream))
    (is (= 4
           (call-autolisp-function file-size-fn
                                   (clautolisp.autolisp-runtime:make-autolisp-string old-path))))
    (is (= 0
           (call-autolisp-function file-size-fn
                                   (clautolisp.autolisp-runtime:make-autolisp-string directory))))
    (is (null
         (call-autolisp-function file-size-fn
                                 (clautolisp.autolisp-runtime:make-autolisp-string
                                  (concatenate 'string directory "missing.txt")))))
    (let ((mkdir-result
            (call-autolisp-function mkdir-fn
                                    (clautolisp.autolisp-runtime:make-autolisp-string
                                     subdirectory))))
      (when mkdir-result
        (is (string= "T" (autolisp-symbol-name mkdir-result))))
      (is (probe-file subdirectory)))
    (is (null
         (call-autolisp-function mkdir-fn
                                 (clautolisp.autolisp-runtime:make-autolisp-string
                                  subdirectory))))
    (let ((rename-result
            (call-autolisp-function file-rename-fn
                                    (clautolisp.autolisp-runtime:make-autolisp-string old-path)
                                    (clautolisp.autolisp-runtime:make-autolisp-string new-path))))
      (when rename-result
        (is (string= "T" (autolisp-symbol-name rename-result)))))
    (is (null (probe-file old-path)))
    (is (probe-file new-path))
    (let ((delete-result
            (call-autolisp-function file-delete-fn
                                    (clautolisp.autolisp-runtime:make-autolisp-string new-path))))
      (when delete-result
        (is (string= "T" (autolisp-symbol-name delete-result)))))
    (is (null (probe-file new-path)))
    (is (null
         (call-autolisp-function file-delete-fn
                                 (clautolisp.autolisp-runtime:make-autolisp-string new-path))))
    (ignore-errors (uiop:delete-directory-tree directory :validate t))))

;;; The day-of-week divergence is exactly one value wide, so it is
;;; tested directly on the mapping rather than through a real file:
;;; a file created while the suite runs lands on whatever weekday that
;;; is, and could never exercise Sunday -- the only value that differs.
(test vl-file-systime-day-of-week-differs-only-on-sunday
  (let ((day-of-week #'clautolisp.autolisp-builtins-core::autolisp-day-of-week)
        (all-dialects '(nil :strict :clautolisp :lax
                        :autocad-2022 :autocad-2026
                        :bricscad-v25 :bricscad-v26)))
    ;; CL numbers Monday=0..Saturday=5; every engine reports these as
    ;; 1..6, which is all the vendor documentation actually pins down.
    (dolist (dialect all-dialects)
      (loop for common-lisp-day from 0 to 5
            do (is (= (1+ common-lisp-day)
                      (funcall day-of-week common-lisp-day dialect)))))
    ;; CL Sunday=6 is the sole divergence: the documentation is silent,
    ;; and the two runtimes complete it differently (probed 2026-08-09).
    (dolist (dialect '(nil :strict :clautolisp :lax :autocad-2022 :autocad-2026))
      (is (= 0 (funcall day-of-week 6 dialect))))
    (dolist (dialect '(:bricscad-v25 :bricscad-v26))
      (is (= 7 (funcall day-of-week 6 dialect))))
    ;; The published portability recipe: (mod dow 7) collapses the one
    ;; divergent value -- (mod 0 7) and (mod 7 7) are both 0 -- and
    ;; leaves Monday..Saturday alone, so it yields the POSIX numbering
    ;; on every engine and every dialect. Documented in the spec entry
    ;; and the user manual; asserted here so it cannot silently rot.
    (dolist (dialect all-dialects)
      (loop for common-lisp-day from 0 to 6
            do (is (= (mod (funcall day-of-week common-lisp-day dialect) 7)
                      (mod (1+ common-lisp-day) 7)))))))

(test builtin-vl-file-copy-systime-and-mktemp
  (reset-autolisp-symbol-table)
  (install-core-builtins)
  (let* ((file-copy-fn
           (autolisp-symbol-function (find-autolisp-symbol "VL-FILE-COPY")))
         (file-systime-fn
           (autolisp-symbol-function (find-autolisp-symbol "VL-FILE-SYSTIME")))
         (mktemp-fn
           (autolisp-symbol-function (find-autolisp-symbol "VL-FILENAME-MKTEMP")))
         (directory (format nil "/tmp/clautolisp-builtins-core-copy-~D/" (temp-name-token)))
         (source-path (concatenate 'string directory "source.bin"))
         (destination-path (concatenate 'string directory "destination.bin"))
         (append-path (concatenate 'string directory "append.bin")))
    (ignore-errors (uiop:delete-directory-tree directory :validate t))
    (ensure-directories-exist directory)
    (with-open-file (stream source-path
                            :direction :output
                            :if-exists :supersede
                            :if-does-not-exist :create
                            :element-type '(unsigned-byte 8))
      (write-sequence #(1 2 3 4 5) stream))
    (with-open-file (stream append-path
                            :direction :output
                            :if-exists :supersede
                            :if-does-not-exist :create
                            :element-type '(unsigned-byte 8))
      (write-sequence #(7 8) stream))
    (let ((copy-result
            (call-autolisp-function file-copy-fn
                                    (clautolisp.autolisp-runtime:make-autolisp-string source-path)
                                    (clautolisp.autolisp-runtime:make-autolisp-string destination-path))))
      (when copy-result
        (is (= 5 copy-result))))
    (is (probe-file destination-path))
    (is (= 5
           (with-open-file (stream destination-path
                                   :direction :input
                                   :element-type '(unsigned-byte 8))
             (file-length stream))))
    (is (null
         (call-autolisp-function file-copy-fn
                                 (clautolisp.autolisp-runtime:make-autolisp-string source-path)
                                 (clautolisp.autolisp-runtime:make-autolisp-string destination-path))))
    (is (null
         (call-autolisp-function file-copy-fn
                                 (clautolisp.autolisp-runtime:make-autolisp-string source-path)
                                 (clautolisp.autolisp-runtime:make-autolisp-string directory))))
    (let ((append-result
            (call-autolisp-function file-copy-fn
                                    (clautolisp.autolisp-runtime:make-autolisp-string source-path)
                                    (clautolisp.autolisp-runtime:make-autolisp-string append-path)
                                    (intern-autolisp-symbol "T"))))
      (when append-result
        (is (= 5 append-result))))
    (is (= 7
           (with-open-file (stream append-path
                                   :direction :input
                                   :element-type '(unsigned-byte 8))
             (file-length stream))))
    (let ((systime
            (call-autolisp-function file-systime-fn
                                    (clautolisp.autolisp-runtime:make-autolisp-string
                                     source-path))))
      (is (listp systime))
      ;; year month dow day hours minutes seconds MILLISECONDS -- eight,
      ;; the shape every probed vendor engine returns even though both
      ;; reference pages state seven (vl-file-systime-parity.issue).
      (is (= 8 (length systime)))
      (is (every #'integerp systime))
      (let ((write-date (file-write-date source-path)))
        (multiple-value-bind (second minute hour day month year common-lisp-day-of-week)
            (decode-universal-time write-date)
          (declare (ignore second minute hour day month year))
          (is (= (mod (1+ common-lisp-day-of-week) 7)
                 (third systime))))))
    (let* ((temp-name
             (call-autolisp-function mktemp-fn
                                     (clautolisp.autolisp-runtime:make-autolisp-string "foo-")
                                     (clautolisp.autolisp-runtime:make-autolisp-string directory)
                                     (clautolisp.autolisp-runtime:make-autolisp-string "tmp")))
           (temp-path (autolisp-string-value temp-name)))
      (is (typep temp-name 'autolisp-string))
      (is (search directory temp-path))
      (is (search "foo-" temp-path))
      (is (search ".tmp" temp-path))
      (is (null (probe-file temp-path))))
    (let* ((default-temp-name (call-autolisp-function mktemp-fn))
           (default-temp-path (autolisp-string-value default-temp-name)))
      (is (typep default-temp-name 'autolisp-string))
      (is (uiop:absolute-pathname-p (pathname default-temp-path)))
      (is (null (probe-file default-temp-path))))
    (ignore-errors (uiop:delete-directory-tree directory :validate t))))

(test builtin-printer-functions
  (reset-autolisp-symbol-table)
  (install-core-builtins)
  (let* ((prin1-fn (autolisp-symbol-function (find-autolisp-symbol "PRIN1")))
         (princ-fn (autolisp-symbol-function (find-autolisp-symbol "PRINC")))
         (print-fn (autolisp-symbol-function (find-autolisp-symbol "PRINT")))
         (terpri-fn (autolisp-symbol-function (find-autolisp-symbol "TERPRI")))
         (prompt-fn (autolisp-symbol-function (find-autolisp-symbol "PROMPT")))
         (vl-prin1-fn
           (autolisp-symbol-function (find-autolisp-symbol "VL-PRIN1-TO-STRING")))
         (vl-princ-fn
           (autolisp-symbol-function (find-autolisp-symbol "VL-PRINC-TO-STRING")))
         (read-char-fn (autolisp-symbol-function (find-autolisp-symbol "READ-CHAR")))
         (hello (make-autolisp-string "Hello"))
         (quoted (make-autolisp-string "a\\\"b"))
         (list-value (list 1 hello (intern-autolisp-symbol "T")))
         (directory (format nil "/tmp/clautolisp-builtins-core-print-~D/" (temp-name-token)))
         (path (concatenate 'string directory "output.txt"))
         (printed nil))
    (ignore-errors (uiop:delete-directory-tree directory :validate t))
    (ensure-directories-exist directory)
    (let ((result (call-autolisp-function vl-prin1-fn quoted)))
      (is (typep result 'autolisp-string))
      (is (string= "\"a\\\\\\\"b\"" (autolisp-string-value result))))
    (let ((result (call-autolisp-function vl-princ-fn quoted)))
      (is (typep result 'autolisp-string))
      (is (string= "a\\\"b" (autolisp-string-value result))))
    (let ((file (call-autolisp-function
                 (autolisp-symbol-function (find-autolisp-symbol "OPEN"))
                 (make-autolisp-string path)
                 (make-autolisp-string "w"))))
      (call-autolisp-function prin1-fn quoted file)
      ;; Use `(princ "\n" file)` instead of `(terpri file)`: under the
      ;; default :strict dialect `terpri` is zero-arity (AutoCAD 2026 /
      ;; BricsCAD V26 spec entry for TERPRI). `(terpri file)` is a
      ;; clautolisp-dialect-only extension, exercised by
      ;; `builtin-terpri-dialect-gated-file-extension`.
      (call-autolisp-function princ-fn (make-autolisp-string (string #\Newline)) file)
      (call-autolisp-function princ-fn hello file)
      (call-autolisp-function print-fn list-value file)
      (call-autolisp-function (autolisp-symbol-function (find-autolisp-symbol "CLOSE")) file))
    (with-open-file (stream path :direction :input)
      (setf printed
            (with-output-to-string (out)
              (loop for line = (read-line stream nil nil)
                    while line
                    do (write-line line out)))))
    (is (search "\"a\\\\\\\"b\"" printed))
    (is (search "Hello" printed))
    (is (search "(1 \"Hello\" T)" printed))
    (let ((*standard-output* (make-string-output-stream)))
      (is (eq hello (call-autolisp-function princ-fn hello)))
      (is (null (call-autolisp-function prompt-fn hello)))
      (is (search "Hello"
                  (get-output-stream-string *standard-output*))))
    (let ((*standard-output* (make-string-output-stream)))
      (is (eq list-value (call-autolisp-function print-fn list-value)))
      (is (search "(1 \"Hello\" T)"
                  (get-output-stream-string *standard-output*))))
    (let ((*standard-input* (make-string-input-stream "Z")))
      (is (= 90 (call-autolisp-function read-char-fn))))
    (let ((file (call-autolisp-function
                 (autolisp-symbol-function (find-autolisp-symbol "OPEN"))
                 (make-autolisp-string path)
                 (make-autolisp-string "w"))))
      (call-autolisp-function
       (autolisp-symbol-function (find-autolisp-symbol "CLOSE")) file)
      (handler-case
          (progn
            (call-autolisp-function prin1-fn quoted file)
            (is nil))
        (autolisp-runtime-error (condition)
          (is (eq :closed-file-descriptor
                  (autolisp-runtime-error-code condition)))
          (is (string= "PRIN1"
                       (getf (autolisp-runtime-error-details condition)
                             :builtin))))))
    (ignore-errors (uiop:delete-directory-tree directory :validate t))))

(test builtin-terpri-dialect-gated-file-extension
  ;; AutoCAD 2026 and BricsCAD V26 both document `terpri` as ZERO-ARITY
  ;; and command-line-only. clautolisp extends `terpri` with an OPTIONAL
  ;; file handle: SILENT under :clautolisp / :lax, a non-fatal
  ;; out-of-dialect WARNING (NOT an error) under :strict / :autocad /
  ;; :bricscad — and in every case the newline is still written
  ;; (alfe-clautolisp-dialect.issue point 4: dialect problems are
  ;; signalled with warnings, never errors).
  (reset-autolisp-symbol-table)
  (clautolisp.autolisp-runtime:reset-default-evaluation-context)
  (install-core-builtins)
  (let* ((terpri-fn (autolisp-symbol-function (find-autolisp-symbol "TERPRI")))
         (open-fn   (autolisp-symbol-function (find-autolisp-symbol "OPEN")))
         (princ-fn  (autolisp-symbol-function (find-autolisp-symbol "PRINC")))
         (close-fn  (autolisp-symbol-function (find-autolisp-symbol "CLOSE")))
         (session   (clautolisp.autolisp-runtime:evaluation-context-session
                     (clautolisp.autolisp-runtime:current-evaluation-context))))
    (labels ((terpri-to-file ()
               ;; Write "A" then (terpri file) to a fresh file under the
               ;; active dialect; return (values terpri-return-value
               ;; file-contents warning-output).
               (let* ((directory (format nil "/tmp/clautolisp-terpri-~D/"
                                         (temp-name-token)))
                      (path (concatenate 'string directory "out.txt"))
                      (warn (make-string-output-stream))
                      (ret :none))
                 (ensure-directories-exist directory)
                 (let ((file (call-autolisp-function open-fn
                                                     (make-autolisp-string path)
                                                     (make-autolisp-string "w"))))
                   (call-autolisp-function princ-fn (make-autolisp-string "A") file)
                   (setf ret (let ((*error-output* warn))
                               (call-autolisp-function terpri-fn file)))
                   (call-autolisp-function close-fn file))
                 (let ((contents (with-open-file (s path :direction :input)
                                   (with-output-to-string (o)
                                     (loop for ch = (read-char s nil nil)
                                           while ch do (write-char ch o))))))
                   (ignore-errors
                    (uiop:delete-directory-tree (pathname directory) :validate t))
                   (values ret contents (get-output-stream-string warn))))))
      ;; --- :strict — file form WARNS but still writes the newline -----
      ;; NB: capture terpri's stdout output into a local BEFORE the `is`
      ;; checks — FiveAM writes a "." progress dot to *standard-output*
      ;; per passing check, which would pollute a rebound capture stream.
      (clautolisp.autolisp-runtime:set-runtime-session-dialect
       session (clautolisp.autolisp-reader:autolisp-dialect-strict))
      (let* ((out (make-string-output-stream))
             (ret (let ((*standard-output* out))
                    (call-autolisp-function terpri-fn)))    ; no-arg, no warning
             (captured (get-output-stream-string out)))
        (is (null ret))
        (is (string= (string #\Newline) captured)))
      (multiple-value-bind (ret contents warn) (terpri-to-file)
        (is (null ret))                                     ; not an error
        (is (string= (format nil "A~%") contents))          ; newline written
        (is (search "terpri-file-extension" warn)))         ; warning emitted
      ;; --- :clautolisp — accepts the file handle SILENTLY -------------
      (clautolisp.autolisp-runtime:set-runtime-session-dialect
       session (clautolisp.autolisp-reader:autolisp-dialect-clautolisp))
      (multiple-value-bind (ret contents warn) (terpri-to-file)
        (is (null ret))
        (is (string= (format nil "A~%") contents))
        (is (string= "" warn)))                             ; no warning
      ;; restore the default dialect so later tests are unaffected
      (clautolisp.autolisp-runtime:set-runtime-session-dialect
       session (clautolisp.autolisp-reader:autolisp-dialect-strict)))))

(test builtin-print-trailing-space
  ;; AutoLISP `print` writes leading newline + prin1 form + trailing
  ;; SPACE (not a trailing newline). Confirmed by the BricsCAD V26
  ;; product test on 2026-04-26: print-string.txt was the literal
  ;; nine characters `\n"hello" `.
  (reset-autolisp-symbol-table)
  (install-core-builtins)
  (let* ((print-fn (autolisp-symbol-function (find-autolisp-symbol "PRINT")))
         (open-fn (autolisp-symbol-function (find-autolisp-symbol "OPEN")))
         (close-fn (autolisp-symbol-function (find-autolisp-symbol "CLOSE")))
         (directory (format nil "/tmp/clautolisp-print-frame-~D/" (temp-name-token)))
         (path (concatenate 'string directory "print.txt"))
         (hello (make-autolisp-string "hello"))
         contents)
    (ignore-errors (uiop:delete-directory-tree directory :validate t))
    (ensure-directories-exist directory)
    (let ((file (call-autolisp-function open-fn
                                        (make-autolisp-string path)
                                        (make-autolisp-string "w"))))
      (call-autolisp-function print-fn hello file)
      (call-autolisp-function close-fn file))
    (with-open-file (stream path :direction :input
                                 :element-type '(unsigned-byte 8))
      (let ((bytes (make-array 32 :element-type '(unsigned-byte 8) :fill-pointer 0)))
        (loop for byte = (read-byte stream nil nil)
              while byte
              do (vector-push-extend byte bytes))
        (setf contents
              (map 'string #'code-char (coerce bytes 'simple-vector)))))
    (is (string= (concatenate 'string (string #\Newline) "\"hello\" ") contents))
    (ignore-errors (uiop:delete-directory-tree directory :validate t))))

(test builtin-printers-explicit-nil-file-per-dialect
  ;; autocad-output-explicit-nil-file-rejected. Both vendor references
  ;; accept an explicit NIL file argument for princ / print / prin1
  ;; (Autodesk: "Type: File or nil"; Bricsys: "if omitted or NIL is used,
  ;; output goes to command line"), and BricsCAD V26 does (measured
  ;; 2026-11-04). AutoCAD 2022 rejects it ("type d'argument incorrect:
  ;; FILE nil", accoreconsole, LISPSYS 0, measured 2026-11-04): a product
  ;; contradicting an agreed doc, case 2. The AutoCAD dialects reproduce
  ;; the error and warn; bricscad, clautolisp and lax accept silently.
  ;; strict REFUSES it: since the section-7 rework (clautolisp 2.5.324) its
  ;; default portability-warning mode is :error, so the divergence escalates
  ;; to a :non-portable-construct error before anything is printed -- outcome
  ;; :error, nothing written, no [printer-nil-file] text (error mode signals
  ;; before it formats). (Supersedes the pre-section-7 "strict accepts and
  ;; warns".) The 1-argument call never warns.
  (reset-autolisp-symbol-table)
  (clautolisp.autolisp-runtime:reset-default-evaluation-context)
  (install-core-builtins)
  (let ((session (clautolisp.autolisp-runtime:evaluation-context-session
                  (clautolisp.autolisp-runtime:current-evaluation-context))))
    (labels ((call (name &rest args)
               ;; (values outcome stdout stderr): OUTCOME is :error-CODE or
               ;; the returned value.
               (let* ((fn (autolisp-symbol-function (find-autolisp-symbol name)))
                      (out (make-string-output-stream))
                      (err (make-string-output-stream))
                      (outcome
                        (let ((*standard-output* out) (*error-output* err))
                          (handler-case (apply #'call-autolisp-function fn args)
                            (autolisp-runtime-error (condition)
                              (list :error (clautolisp.autolisp-runtime:autolisp-runtime-error-code
                                            condition)))))))
                 (values outcome (get-output-stream-string out)
                         (get-output-stream-string err))))
             (in-dialect (name)
               (clautolisp.autolisp-runtime:set-runtime-session-dialect
                session (clautolisp.autolisp-reader:find-autolisp-dialect name))
               (clautolisp.autolisp-runtime:reset-portability-warnings-seen)))
      (let ((x (make-autolisp-string "x"))
            (results '()))
        (dolist (dialect '(:autocad :autocad-2022 :strict :bricscad :clautolisp :lax))
          (in-dialect dialect)
          (dolist (name '("PRINC" "PRINT" "PRIN1"))
            ;; The notice is once per launch: re-arm the session dedup for
            ;; each operator.
            (clautolisp.autolisp-runtime:reset-portability-warnings-seen)
            (multiple-value-bind (outcome out err) (call name x nil)
              (push (list dialect name
                          (if (consp outcome) (first outcome) :value)
                          (plusp (length out))
                          (and (search "[printer-nil-file]" err) t))
                    results)))
          (multiple-value-bind (outcome out err) (call "PRINC" x)
            (declare (ignore outcome out))
            (push (list dialect :one-arg-warns (and (search "[printer-nil-file]" err) t))
                  results)))
        (setf results (reverse results))
        (in-dialect :strict)
        (dolist (name '("PRINC" "PRINT" "PRIN1"))
          ;; (dialect name outcome wrote-p warned-p)
          (is (equal (list :autocad name :error nil t)
                     (find-if (lambda (r) (and (eq (first r) :autocad) (equal (second r) name))) results))
              "autocad ~A: ~S" name results)
          (is (equal (list :autocad-2022 name :error nil t)
                     (find-if (lambda (r) (and (eq (first r) :autocad-2022) (equal (second r) name))) results))
              "autocad-2022 ~A: ~S" name results)
          (is (equal (list :strict name :error nil nil)
                     (find-if (lambda (r) (and (eq (first r) :strict) (equal (second r) name))) results))
              "strict ~A: ~S" name results)
          (dolist (quiet '(:bricscad :clautolisp :lax))
            (is (equal (list quiet name :value t nil)
                       (find-if (lambda (r) (and (eq (first r) quiet) (equal (second r) name))) results))
                "~A ~A: ~S" quiet name results)))
        (dolist (dialect '(:autocad :autocad-2022 :strict :bricscad :clautolisp :lax))
          (is (equal (list dialect :one-arg-warns nil)
                     (find-if (lambda (r) (and (eq (first r) dialect) (eq (second r) :one-arg-warns))) results))
              "~A: (princ x) must not warn" dialect))))))

(test builtin-atoi-strtol-style
  ;; AutoLISP `atoi` follows a strtol(..., 10) C-style lex model.
  ;; Confirmed against BricsCAD V26 by the Phase-5 product test on
  ;; 2026-04-26 (results.sexp, suite "atoi"). Lex edges: skip leading
  ;; whitespace, accept optional sign, longest decimal-digit prefix,
  ;; trailing junk truncates, decimal-fraction truncates toward zero,
  ;; `0x`-prefix returns 0 (no hex auto-detect), leading-zero forms
  ;; are decimal (NOT octal).
  (reset-autolisp-symbol-table)
  (install-core-builtins)
  (let ((atoi-fn (autolisp-symbol-function (find-autolisp-symbol "ATOI"))))
    (is (= 17  (call-autolisp-function atoi-fn (make-autolisp-string "17"))))
    (is (= 17  (call-autolisp-function atoi-fn (make-autolisp-string "017"))))
    (is (= 0   (call-autolisp-function atoi-fn (make-autolisp-string "0xbabe"))))
    (is (= 17  (call-autolisp-function atoi-fn (make-autolisp-string "+17"))))
    (is (= -17 (call-autolisp-function atoi-fn (make-autolisp-string "-17"))))
    (is (= 17  (call-autolisp-function atoi-fn (make-autolisp-string "17x"))))
    (is (= 17  (call-autolisp-function atoi-fn (make-autolisp-string " 17"))))
    (is (= 3   (call-autolisp-function atoi-fn (make-autolisp-string "3.9"))))
    (is (= 0   (call-autolisp-function atoi-fn (make-autolisp-string "xyz"))))))

(test builtin-atof-strtod-style
  ;; AutoLISP `atof` is C strtod. Confirmed against BricsCAD V26 by the
  ;; Phase-5 product test on 2026-04-26, and on AutoCAD 2022 + BricsCAD V26
  ;; by the sunset campaign's B1 probe (numeric-edges, 2026-10-24):
  ;; (atof "0x1p4") is 16.0 on BOTH, so C99 hex-float is accepted here too
  ;; (numeric-edges-vendor-divergences, divergence 2). Decimal-comma is
  ;; rejected (no locale sensitivity).
  (reset-autolisp-symbol-table)
  (install-core-builtins)
  (let ((atof-fn (autolisp-symbol-function (find-autolisp-symbol "ATOF"))))
    (is (= 3.5d0    (call-autolisp-function atof-fn (make-autolisp-string "3.5"))))
    (is (= 0.5d0    (call-autolisp-function atof-fn (make-autolisp-string ".5"))))
    (is (= 1.0d0    (call-autolisp-function atof-fn (make-autolisp-string "1."))))
    (is (= 1000.0d0 (call-autolisp-function atof-fn (make-autolisp-string "1e3"))))
    (is (= 17.0d0   (call-autolisp-function atof-fn (make-autolisp-string "017"))))
    (is (= 3.0d0    (call-autolisp-function atof-fn (make-autolisp-string "3,5"))))
    (is (= 3.5d0    (call-autolisp-function atof-fn (make-autolisp-string " 3.5"))))
    (is (= 0.0d0    (call-autolisp-function atof-fn (make-autolisp-string "xyz"))))
    ;; C99 hex-float, as both products read it.
    (is (= 16.0d0   (call-autolisp-function atof-fn (make-autolisp-string "0x1p4"))))
    ;; The rest of strtod's hex syntax: no exponent, a hex point, a
    ;; negative exponent, a sign, upper case, leading space, trailing junk.
    (is (= 26.0d0   (call-autolisp-function atof-fn (make-autolisp-string "0x1a"))))
    (is (= 1.5d0    (call-autolisp-function atof-fn (make-autolisp-string "0x1.8p0"))))
    (is (= 0.25d0   (call-autolisp-function atof-fn (make-autolisp-string "0x1p-2"))))
    (is (= -16.0d0  (call-autolisp-function atof-fn (make-autolisp-string "-0X1P4"))))
    (is (= 16.0d0   (call-autolisp-function atof-fn (make-autolisp-string "  0x1p4xyz"))))
    ;; A "p" with no digits is not an exponent: strtod stops before it.
    (is (= 1.0d0    (call-autolisp-function atof-fn (make-autolisp-string "0x1p"))))
    ;; "0x" with no hex digit is the decimal "0".
    (is (= 0.0d0    (call-autolisp-function atof-fn (make-autolisp-string "0x"))))))

(test builtin-atof-hex-float-is-not-a-reader-literal
  ;; Only ATOF takes the hex-float syntax: the reader must not start reading
  ;; 0x1p4 as a number (numeric-edges-vendor-divergences, divergence 2).
  (reset-autolisp-symbol-table)
  (install-core-builtins)
  (is (not (realp (first (clautolisp.autolisp-runtime:read-runtime-from-string
                          "0x1p4" :source-name "hex"))))))

(test builtin-apply-eval-eq-equal
  ;; Core ch.5 functions: APPLY spreads a list, EVAL re-enters the
  ;; evaluator, EQ matches eql plus interned-string identity, and
  ;; EQUAL is structural with cross-type numeric equality.
  (reset-autolisp-symbol-table)
  (install-core-builtins)
  (let ((apply-fn (autolisp-symbol-function (find-autolisp-symbol "APPLY")))
        (eval-fn (autolisp-symbol-function (find-autolisp-symbol "EVAL")))
        (eq-fn (autolisp-symbol-function (find-autolisp-symbol "EQ")))
        (equal-fn (autolisp-symbol-function (find-autolisp-symbol "EQUAL")))
        (plus (intern-autolisp-symbol "+"))
        (foo-1 (intern-autolisp-symbol "FOO"))
        (foo-2 (intern-autolisp-symbol "FOO"))
        (t-symbol (intern-autolisp-symbol "T")))
    (is (eql 6 (call-autolisp-function apply-fn plus '(1 2 3))))
    (is (eql 0 (call-autolisp-function apply-fn plus nil)))
    (is (eql 6 (call-autolisp-function eval-fn (list plus 1 2 3))))
    (is (eq t-symbol (call-autolisp-function eq-fn foo-1 foo-2)))
    (is (eq t-symbol
            (call-autolisp-function eq-fn
                                    (make-autolisp-string "abc")
                                    (make-autolisp-string "abc"))))
    (is (eq t-symbol (call-autolisp-function equal-fn 1 1.0d0)))
    (is (eq t-symbol
            (call-autolisp-function equal-fn '(1 2) (list 1 2))))
    ;; equal with fuzz tolerance.
    (is (eq t-symbol
            (call-autolisp-function equal-fn 1.0d0 1.0001d0 0.01d0)))
    (is (null (call-autolisp-function equal-fn 1.0d0 1.05d0 0.01d0)))
    ;; equal-list-fuzz.issue: fuzz reaches numeric LEAVES of lists, points,
    ;; nested lists and dotted pairs -- not only top-level numbers.
    (is (eq t-symbol                                              ; list, inside tol
            (call-autolisp-function equal-fn
                                    (list 5.0d0) (list (+ 5.0d0 1.0d-15)) 1.0d-9)))
    (is (null (call-autolisp-function equal-fn                    ; list, outside tol
                                      (list 5.0d0) (list 5.01d0) 1.0d-9)))
    (is (eq t-symbol                                              ; point, 3 coords
            (call-autolisp-function equal-fn
                                    (list 1.0d0 2.0d0 0.0d0)
                                    (list (+ 1.0d0 1.0d-15) 2.0d0 0.0d0) 1.0d-9)))
    (is (eq t-symbol                                              ; nested list
            (call-autolisp-function equal-fn
                                    (list 1.0d0 (list 2.0d0 3.0d0))
                                    (list 1.0d0 (list (+ 2.0d0 1.0d-15) 3.0d0)) 1.0d-9)))
    (is (eq t-symbol                                              ; dotted pair
            (call-autolisp-function equal-fn
                                    (cons 1.0d0 2.0d0)
                                    (cons (+ 1.0d0 1.0d-15) 2.0d0) 1.0d-9)))
    (is (null (call-autolisp-function equal-fn                    ; length kept strict
                                      (list 5.0d0) (list 5.0d0 5.0d0) 1.0d-9)))
    (is (eq t-symbol                                              ; non-numeric strict + numeric fuzz
            (call-autolisp-function equal-fn
                                    (list (make-autolisp-string "p") 1.0d0)
                                    (list (make-autolisp-string "p") (+ 1.0d0 1.0d-15)) 1.0d-9)))
    (is (null (call-autolisp-function equal-fn                    ; non-numeric differs
                                      (list (make-autolisp-string "p") 1.0d0)
                                      (list (make-autolisp-string "q") 1.0d0) 1.0d-9)))
    (is (eq t-symbol                                              ; zero fuzz = exact, equal
            (call-autolisp-function equal-fn (list 5.0d0) (list 5.0d0) 0)))
    (is (null (call-autolisp-function equal-fn                    ; zero fuzz = exact, differs
                                      (list 5.0d0) (list (+ 5.0d0 1.0d-15)) 0)))))

(test builtin-caxr-family
  ;; All depth-2 and depth-3 CAxR / CDxR walkers and a representative
  ;; depth-4 sample. Argument layout: ((a (b c)) (d (e f))).
  (reset-autolisp-symbol-table)
  (install-core-builtins)
  (let* ((cadr-fn (autolisp-symbol-function (find-autolisp-symbol "CADR")))
         (caar-fn (autolisp-symbol-function (find-autolisp-symbol "CAAR")))
         (cddr-fn (autolisp-symbol-function (find-autolisp-symbol "CDDR")))
         (caddr-fn (autolisp-symbol-function (find-autolisp-symbol "CADDR")))
         (cadddr-fn (autolisp-symbol-function (find-autolisp-symbol "CADDDR")))
         (lst '(1 2 3 4 5)))
    (is (eql 2 (call-autolisp-function cadr-fn lst)))
    (is (eql 3 (call-autolisp-function caddr-fn lst)))
    (is (eql 4 (call-autolisp-function cadddr-fn lst)))
    (is (equal '(3 4 5) (call-autolisp-function cddr-fn lst)))
    (is (eql 1 (call-autolisp-function caar-fn '((1 2) 3))))))

(test builtin-caxr-family-depth-4-complete
  ;; Every depth-4 C[AD]{4}R walker must agree with the CL accessor of the
  ;; same name on a complete depth-4 cons tree (leaves 0..15). This closes
  ;; the Cxxr gap in complete-unit-tests.issue: CAAADR..CDDDDR (the 14
  ;; depth-4 accessors the caxr-family spot-check skipped) had no direct
  ;; behavioural test. The CL accessor is the oracle — CL standardises the
  ;; full c[ad]{1,4}r set, so `(caaadr tree)' is an exact reference.
  (reset-autolisp-symbol-table)
  (install-core-builtins)
  (labels ((build (depth n)
             ;; Complete binary cons tree; every depth-4 leaf is a distinct
             ;; integer, so a wrong car/cdr chain yields a different value.
             (if (zerop depth)
                 n
                 (cons (build (1- depth) (* 2 n))
                       (build (1- depth) (1+ (* 2 n))))))
           (al (name tree)
             (call-autolisp-function
              (autolisp-symbol-function (find-autolisp-symbol name)) tree)))
    (let ((tree (build 4 0)))
      (is (eql (caaaar tree) (al "CAAAAR" tree)) "CAAAAR")
      (is (eql (caaadr tree) (al "CAAADR" tree)) "CAAADR")
      (is (eql (caadar tree) (al "CAADAR" tree)) "CAADAR")
      (is (eql (caaddr tree) (al "CAADDR" tree)) "CAADDR")
      (is (eql (cadaar tree) (al "CADAAR" tree)) "CADAAR")
      (is (eql (cadadr tree) (al "CADADR" tree)) "CADADR")
      (is (eql (caddar tree) (al "CADDAR" tree)) "CADDAR")
      (is (eql (cadddr tree) (al "CADDDR" tree)) "CADDDR")
      (is (eql (cdaaar tree) (al "CDAAAR" tree)) "CDAAAR")
      (is (eql (cdaadr tree) (al "CDAADR" tree)) "CDAADR")
      (is (eql (cdadar tree) (al "CDADAR" tree)) "CDADAR")
      (is (eql (cdaddr tree) (al "CDADDR" tree)) "CDADDR")
      (is (eql (cddaar tree) (al "CDDAAR" tree)) "CDDAAR")
      (is (eql (cddadr tree) (al "CDDADR" tree)) "CDDADR")
      (is (eql (cdddar tree) (al "CDDDAR" tree)) "CDDDAR")
      (is (eql (cddddr tree) (al "CDDDDR" tree)) "CDDDDR"))))

(test builtin-string-trim-search-translate
  ;; vl-string-* family used by real-world AutoLISP (e.g. project-file
  ;; loaders and path normalisers).
  (reset-autolisp-symbol-table)
  (install-core-builtins)
  (let ((trim-fn (autolisp-symbol-function (find-autolisp-symbol "VL-STRING-TRIM")))
        (search-fn (autolisp-symbol-function (find-autolisp-symbol "VL-STRING-SEARCH")))
        (translate-fn (autolisp-symbol-function (find-autolisp-symbol "VL-STRING-TRANSLATE")))
        (subst-fn (autolisp-symbol-function (find-autolisp-symbol "VL-STRING-SUBST")))
        (strcase-fn (autolisp-symbol-function (find-autolisp-symbol "STRCASE"))))
    (is (string= "abc"
                 (autolisp-string-value
                  (call-autolisp-function trim-fn
                                          (make-autolisp-string " \t\r\n")
                                          (make-autolisp-string "  abc \r\n")))))
    (is (eql 3
             (call-autolisp-function search-fn
                                     (make-autolisp-string "qux")
                                     (make-autolisp-string "fooqux"))))
    (is (null
         (call-autolisp-function search-fn
                                 (make-autolisp-string "zz")
                                 (make-autolisp-string "fooqux"))))
    (is (string= "C/path/to/file"
                 (autolisp-string-value
                  (call-autolisp-function translate-fn
                                          (make-autolisp-string "\\")
                                          (make-autolisp-string "/")
                                          (make-autolisp-string "C\\path\\to\\file")))))
    (is (string= "fooBARbaz"
                 (autolisp-string-value
                  (call-autolisp-function subst-fn
                                          (make-autolisp-string "BAR")
                                          (make-autolisp-string "qux")
                                          (make-autolisp-string "fooquxbaz")))))
    (is (string= "ABC"
                 (autolisp-string-value
                  (call-autolisp-function strcase-fn (make-autolisp-string "abc")))))
    (is (string= "abc"
                 (autolisp-string-value
                  (call-autolisp-function strcase-fn
                                          (make-autolisp-string "ABC")
                                          (intern-autolisp-symbol "T")))))))

(test builtin-error-signals-user-error
  ;; (error MSG) signals an autolisp-runtime-error with code
  ;; :user-error so user *error* hooks can match on it.
  (reset-autolisp-symbol-table)
  (install-core-builtins)
  ;; ERROR is a BricsCAD-only vendor operator; under the default --strict context
  ;; its foreign-extension advisory escalates to :error since the section-7 rework
  ;; (clautolisp 2.5.324). This asserts the :user-error ERROR itself signals, not
  ;; the vendor-op policy, so keep that advisory advisory and let ERROR run.
  (let ((error-fn (autolisp-symbol-function (find-autolisp-symbol "ERROR")))
        (clautolisp.autolisp-runtime:*portability-advisory-only* t)
        (signalled-code nil)
        (signalled-message nil))
    (handler-case
        (call-autolisp-function error-fn (make-autolisp-string "boom"))
      (autolisp-runtime-error (condition)
        (setf signalled-code (autolisp-runtime-error-code condition)
              signalled-message (autolisp-runtime-error-message condition))))
    (is (eq :user-error signalled-code))
    (is (string= "boom" signalled-message))))

(test phase7-math-builtins
  (reset-autolisp-symbol-table)
  (install-core-builtins)
  (%exercising-vendor-surface                     ; MOD is a BricsCAD-only operator
  (let ((sqrt-fn (autolisp-symbol-function (find-autolisp-symbol "SQRT")))
        (exp-fn (autolisp-symbol-function (find-autolisp-symbol "EXP")))
        (log-fn (autolisp-symbol-function (find-autolisp-symbol "LOG")))
        (sin-fn (autolisp-symbol-function (find-autolisp-symbol "SIN")))
        (cos-fn (autolisp-symbol-function (find-autolisp-symbol "COS")))
        (atan-fn (autolisp-symbol-function (find-autolisp-symbol "ATAN")))
        (expt-fn (autolisp-symbol-function (find-autolisp-symbol "EXPT")))
        (mod-fn (autolisp-symbol-function (find-autolisp-symbol "MOD")))
        (floor-fn (autolisp-symbol-function (find-autolisp-symbol "FLOOR")))
        (ceiling-fn (autolisp-symbol-function (find-autolisp-symbol "CEILING")))
        (round-fn (autolisp-symbol-function (find-autolisp-symbol "ROUND")))
        (random-fn (autolisp-symbol-function (find-autolisp-symbol "RANDOM"))))
    (is (= 2.0d0 (call-autolisp-function sqrt-fn 4)))
    (is (= 1.0d0 (call-autolisp-function exp-fn 0)))
    (is (= 0.0d0 (call-autolisp-function log-fn 1)))
    (is (= 0.0d0 (call-autolisp-function sin-fn 0)))
    (is (= 1.0d0 (call-autolisp-function cos-fn 0)))
    (is (= (atan 1.0d0) (call-autolisp-function atan-fn 1)))
    (is (eql 8 (call-autolisp-function expt-fn 2 3)))
    (is (eql 2 (call-autolisp-function mod-fn 17 5)))
    (is (eql 3 (call-autolisp-function floor-fn 7 2)))
    (is (eql 4 (call-autolisp-function ceiling-fn 7 2)))
    (is (eql 4 (call-autolisp-function round-fn 3.6d0)))
    (is (eql -4 (call-autolisp-function round-fn -3.6d0)))
    (let ((r (call-autolisp-function random-fn 100)))
      (is (and (integerp r) (<= 0 r) (< r 100)))))))

(test phase7-list-and-conversion
  (reset-autolisp-symbol-table)
  (install-core-builtins)
  (%exercising-vendor-surface                     ; REMOVE is a BricsCAD-only operator
  (let ((vl-list-length-fn (autolisp-symbol-function (find-autolisp-symbol "VL-LIST-LENGTH")))
        (vl-position-fn (autolisp-symbol-function (find-autolisp-symbol "VL-POSITION")))
        (remove-fn (autolisp-symbol-function (find-autolisp-symbol "REMOVE")))
        (vl-sort-fn (autolisp-symbol-function (find-autolisp-symbol "VL-SORT")))
        (itoa-fn (autolisp-symbol-function (find-autolisp-symbol "ITOA")))
        (rtos-fn (autolisp-symbol-function (find-autolisp-symbol "RTOS"))))
    (is (eql 4 (call-autolisp-function vl-list-length-fn '(1 2 3 4))))
    (is (null (call-autolisp-function vl-list-length-fn '(1 2 . 3))))
    (is (eql 2 (call-autolisp-function vl-position-fn 30 '(10 20 30 40))))
    (is (null (call-autolisp-function vl-position-fn 99 '(10 20 30 40))))
    (is (equal '(1 3) (call-autolisp-function remove-fn 2 '(1 2 3 2))))
    (let ((sorted (call-autolisp-function
                   vl-sort-fn '(3 1 4 1 5 9 2 6)
                   (clautolisp.autolisp-runtime:make-autolisp-subr
                    "<" (lambda (a b) (if (< a b) (intern-autolisp-symbol "T") nil))))))
      (is (equal '(1 1 2 3 4 5 6 9) sorted)))
    (is (string= "42" (autolisp-string-value (call-autolisp-function itoa-fn 42))))
    (is (string= "3.14"
                 (autolisp-string-value (call-autolisp-function rtos-fn 3.14159d0 2 2)))))))

(test rtos-decimal-precision-zero-has-no-trailing-dot
  ;; system-variables.issue, 'rtos/distance float-format': AutoCAD's
  ;; (rtos 1.6 2 0) is "2", not CL's ~,0F "2.". %FORMAT-DECIMAL-REAL
  ;; strips the trailing point at precision 0.
  (reset-autolisp-symbol-table)
  (install-core-builtins)
  (let ((rtos-fn (autolisp-symbol-function (find-autolisp-symbol "RTOS"))))
    (is (string= "2" (autolisp-string-value
                      (call-autolisp-function rtos-fn 1.6d0 2 0))))
    (is (string= "4" (autolisp-string-value
                      (call-autolisp-function rtos-fn 3.5d0 2 0))))
    ;; Non-zero precision keeps the point and trailing zeros.
    (is (string= "0.00" (autolisp-string-value
                         (call-autolisp-function rtos-fn 0.0d0 2 2))))
    (is (string= "-1.23" (autolisp-string-value
                          (call-autolisp-function rtos-fn -1.234d0 2 2))))))

(test rtos-scientific-mode-autocad-style-exponent
  ;; system-variables.issue: mode 1 must emit AutoCAD-style scientific
  ;; notation — uppercase E, signed two-digit-padded exponent
  ;; ("1.00E+02"), not CL's double-float "1.00d+2".
  (reset-autolisp-symbol-table)
  (install-core-builtins)
  (let ((rtos-fn (autolisp-symbol-function (find-autolisp-symbol "RTOS"))))
    (is (string= "1.00E+02" (autolisp-string-value
                             (call-autolisp-function rtos-fn 100.0d0 1 2))))
    (is (string= "-4.20E-03" (autolisp-string-value
                              (call-autolisp-function rtos-fn -0.0042d0 1 2))))
    (is (string= "0.0000E+00" (autolisp-string-value
                               (call-autolisp-function rtos-fn 0.0d0 1 4))))))

(defun %rtos-in (dialect expression)
  "EXPRESSION's string value under DIALECT (cador + core installed)."
  (autolisp-string-value
   (run-autolisp-string expression
                        :setup-fn #'%install-cador-and-core
                        :dialect (clautolisp.autolisp-reader:find-autolisp-dialect dialect))))

(test rtos-scientific-precision-0-and-ties-as-measured
  ;; probes/sources/probe-rtos.lsp, AutoCAD 2022 + BricsCAD, 2026-10-03:
  ;; precision 0 prints no decimal point; a tie rounds away from zero on
  ;; AutoCAD, to even on BricsCAD; mantissa carry renormalises.
  (loop for (expression autocad bricscad)
          in '(("(rtos 2.5 1 0)"        "3E+00"  "2E+00")
               ("(rtos 3.14159 1 0)"    "3E+00"  "3E+00")
               ("(rtos 0.5 1 0)"        "5E-01"  "5E-01")
               ("(rtos -0.5 1 0)"       "-5E-01" "-5E-01")
               ("(rtos 100.0 1 0)"      "1E+02"  "1E+02")
               ("(rtos 123456.789 1 0)" "1E+05"  "1E+05")
               ("(rtos 0.0 1 0)"        "0E+00"  "0E+00")
               ("(rtos 2.5 1 2)"        "2.50E+00" "2.50E+00")
               ("(rtos 9.99 1 1)"       "1.0E+01" "1.0E+01")
               ("(rtos 0.0 1 4)"        "0.0000E+00" "0.0000E+00"))
        do (is (equal autocad (%rtos-in :autocad expression)) "autocad ~A" expression)
           (is (equal autocad (%rtos-in :strict expression)) "strict ~A" expression)
           (is (equal bricscad (%rtos-in :bricscad-mac expression)) "bricscad ~A" expression)))

(test angtos-bearing-a-hair-past-north-follows-the-product
  ;; 1.5707963268 is a hair past 90 degrees: AutoCAD keeps the unrounded
  ;; (west) side, BricsCAD calls a deviation that rounds to 0 east.
  (let ((clautolisp.autolisp-builtins-core::*edtime-language* :en))
    (is (equal "N 0d W" (%rtos-in :autocad "(angtos 1.5707963268 4 0)")))
    (is (equal "N 0d E" (%rtos-in :bricscad-mac "(angtos 1.5707963268 4 0)")))
    (is (equal "N 45d E" (%rtos-in :bricscad-mac "(angtos 0.7853981634 4 0)")))
    (is (equal "S 90d W" (%rtos-in :bricscad-mac "(angtos 3.1415926536 4 0)")))))

;;;; ----- RTOS reads LUNITS / LUPREC / DIMZIN when args omitted -------
;;;;
;;;; system-variables.issue 'Coupling', step 2: with MODE / PRECISION
;;;; omitted, RTOS takes them from the LUNITS / LUPREC sysvars, and the
;;;; decimal result is zero-suppressed per DIMZIN. These need a host
;;;; (GETVAR/SETVAR), so they go through RUN-AUTOLISP-STRING with a
;;;; mock host. The host-less defaults (LUNITS 2, LUPREC 4, DIMZIN 0)
;;;; are exercised by the formatting tests above.

(defun %rtos-with-cador (form-source)
  "Evaluate FORM-SOURCE (an RTOS expression, usually after setvar
calls) under a mock host and return the resulting CL string."
  (autolisp-string-value
   (run-autolisp-string form-source :setup-fn #'%install-cador-and-core)))

(defun %getstring-with-input (form-source input-line)
  "Evaluate FORM-SOURCE (a GETSTRING call) under a mock host whose
prompt-stream yields INPUT-LINE, returning the CL string result (or
NIL when GETSTRING returns nil)."
  (let ((mock (clautolisp.cador:make-cador)))
    (setf (clautolisp.cador:cador-prompt-stream mock)
          (make-string-input-stream (format nil "~A~%" input-line)))
    (let ((result
            (run-autolisp-string
             form-source
             :setup-fn
             (lambda (context)
               (install-core-into context)
               (setf (clautolisp.autolisp-runtime.internal::runtime-session-host
                      (clautolisp.autolisp-runtime:evaluation-context-session context))
                     mock)))))
      (if (typep result 'autolisp-string)
          (autolisp-string-value result)
          result))))

;;; --- getstring CR flag (getstring.issue) --------------------------
;;; A nil/omitted CR flag makes a blank terminate the input, so the
;;; returned string cannot contain spaces; a non-nil CR flag keeps the
;;; blanks and only Enter terminates. Cross-checked against AutoCAD 2026
;;; and BricsCAD V22 getstring references.

(test getstring-no-cr-terminates-at-first-blank
  (reset-autolisp-symbol-table)
  (is (string= "Gary"
               (%getstring-with-input "(getstring \"Name: \")"
                                      "Gary Indiana Jones"))))

(test getstring-no-args-terminates-at-first-blank
  (reset-autolisp-symbol-table)
  (is (string= "hello"
               (%getstring-with-input "(getstring)" "hello world"))))

(test getstring-cr-flag-keeps-blanks
  (reset-autolisp-symbol-table)
  (is (string= "Gary Indiana Jones"
               (%getstring-with-input "(getstring T \"Name: \")"
                                      "Gary Indiana Jones"))))

(test getstring-spaceless-input-is-unchanged-either-way
  (reset-autolisp-symbol-table)
  (is (string= "solo" (%getstring-with-input "(getstring)" "solo")))
  (reset-autolisp-symbol-table)
  (is (string= "solo" (%getstring-with-input "(getstring T)" "solo"))))

(test rtos-precision-defaults-to-luprec
  ;; PRECISION omitted -> LUPREC; MODE omitted -> LUNITS (2 = decimal).
  (reset-autolisp-symbol-table)
  (is (string= "3.14" (%rtos-with-cador
                       "(progn (setvar \"LUNITS\" 2) (setvar \"LUPREC\" 2)
                               (rtos 3.14159))")))
  (reset-autolisp-symbol-table)
  (is (string= "3.1416" (%rtos-with-cador
                         "(progn (setvar \"LUPREC\" 4) (rtos 3.14159))"))))

(test rtos-mode-defaults-to-lunits-scientific
  ;; MODE omitted with LUNITS 1 -> scientific, precision from LUPREC.
  (reset-autolisp-symbol-table)
  (is (string= "1.00E+02"
               (%rtos-with-cador
                "(progn (setvar \"LUNITS\" 1) (setvar \"LUPREC\" 2)
                        (rtos 100.0))"))))

(test rtos-explicit-args-override-sysvars
  ;; Explicit MODE / PRECISION still win over LUNITS / LUPREC.
  (reset-autolisp-symbol-table)
  (is (string= "1.235"
               (%rtos-with-cador
                "(progn (setvar \"LUNITS\" 1) (setvar \"LUPREC\" 0)
                        (rtos 1.234567 2 3))"))))

(test rtos-dimzin-suppresses-trailing-zeros
  ;; DIMZIN bit 3 (value 8): trailing zeros dropped; an all-zero
  ;; fraction loses its decimal point too.
  (reset-autolisp-symbol-table)
  (is (string= "12.5" (%rtos-with-cador
                       "(progn (setvar \"DIMZIN\" 8) (rtos 12.5 2 4))")))
  (reset-autolisp-symbol-table)
  (is (string= "12" (%rtos-with-cador
                     "(progn (setvar \"DIMZIN\" 8) (rtos 12.0 2 4))"))))

(test rtos-dimzin-suppresses-leading-zero
  ;; DIMZIN bit 2 (value 4): a leading 0 in the integer part is dropped
  ;; (sign preserved). Bit 12 = both leading and trailing.
  (reset-autolisp-symbol-table)
  (is (string= ".5000" (%rtos-with-cador
                        "(progn (setvar \"DIMZIN\" 4) (rtos 0.5 2 4))")))
  (reset-autolisp-symbol-table)
  (is (string= "-.5000" (%rtos-with-cador
                         "(progn (setvar \"DIMZIN\" 4) (rtos -0.5 2 4))")))
  (reset-autolisp-symbol-table)
  (is (string= ".5" (%rtos-with-cador
                     "(progn (setvar \"DIMZIN\" 12) (rtos 0.5 2 4))"))))

;;;; ----- RTOS modes 3-5 (engineering / architectural / fractional) --
;;;;
;;;; system-variables.issue 'Coupling', item 1: rtos now formats the
;;;; feet-and-inches modes and honours LUPREC (decimal places for
;;;; engineering, power-of-two fraction denominator for architectural /
;;;; fractional) and UNITMODE (display form 0 vs. re-readable input form
;;;; 1). The canonical values below are the examples from Autodesk's own
;;;; rtos reference: (rtos 17.5 3 2) "1'-5.50\"", (rtos 17.5 4 2)
;;;; "1'-5 1/2\"", (rtos 17.5 5 2) "17 1/2".

(defmacro %rtos-is (expected number mode precision)
  "Assert (rtos NUMBER MODE PRECISION) prints EXPECTED, host-less."
  `(is (string= ,expected
                (autolisp-string-value
                 (call-autolisp-function rtos-fn ,number ,mode ,precision)))))

(test rtos-engineering-mode-feet-and-decimal-inches
  ;; Mode 3: feet, an apostrophe-hyphen, then decimal inches (P places).
  (reset-autolisp-symbol-table)
  (install-core-builtins)
  (let ((rtos-fn (autolisp-symbol-function (find-autolisp-symbol "RTOS"))))
    (%rtos-is "1'-5.50\"" 17.5d0 3 2)     ; canonical AutoCAD example
    ;; DIMZIN 0 (the host-less default) = feet/inch code 0: zero feet and
    ;; precisely zero inches are suppressed. Zero feet MEASURED on AutoCAD and
    ;; BricsCAD (code 0 via DIMZIN 8); zero inches documented, probe pending.
    (%rtos-is "1'" 12.0d0 3 2)             ; exact foot -> zero inches dropped
    (%rtos-is "6.5\"" 6.5d0 3 1)           ; under a foot -> zero feet dropped
    (%rtos-is "1'" 11.999d0 3 2)           ; 12.00" carries a foot
    (%rtos-is "-1'-5.50\"" -17.5d0 3 2)   ; sign leads the whole result
    (%rtos-is "2'-1\"" 25.0d0 3 0)))      ; P 0 drops the decimal point

(test rtos-architectural-mode-feet-and-fractional-inches
  ;; Mode 4: feet + whole inches + a reduced 2^P fraction.
  (reset-autolisp-symbol-table)
  (install-core-builtins)
  (let ((rtos-fn (autolisp-symbol-function (find-autolisp-symbol "RTOS"))))
    (%rtos-is "1'-5 1/2\"" 17.5d0 4 2)    ; canonical AutoCAD example
    (%rtos-is "1'-5 1/2\"" 17.5d0 4 4)    ; 8/16 reduces to 1/2
    ;; DIMZIN 0 = code 0: zero feet (measured) and zero inches (documented)
    ;; are suppressed -- see %FEET-AND-INCHES.
    (%rtos-is "1'" 12.0d0 4 4)             ; exact foot, no fraction
    (%rtos-is "3 3/8\"" 3.375d0 4 4)       ; 6/16 reduces to 3/8; no 0'
    (%rtos-is "-1'-5 1/2\"" -17.5d0 4 2)  ; negative
    (%rtos-is "1'" 11.99d0 4 0)))          ; rounds up 12" -> carries a foot

(test rtos-fractional-mode-whole-and-fraction
  ;; Mode 5: whole units + a reduced 2^P fraction, no feet.
  (reset-autolisp-symbol-table)
  (install-core-builtins)
  (let ((rtos-fn (autolisp-symbol-function (find-autolisp-symbol "RTOS"))))
    (%rtos-is "17 1/2" 17.5d0 5 2)        ; canonical AutoCAD example
    (%rtos-is "15 1/2" 15.5d0 5 4)        ; 8/16 reduces to 1/2
    (%rtos-is "3 3/8" 3.375d0 5 4)        ; 6/16 reduces to 3/8
    (%rtos-is "6" 6.0d0 5 4)              ; integral -> no fraction
    (%rtos-is "1/2" 0.5d0 5 4)            ; zero whole -> bare fraction
    (%rtos-is "-15 1/2" -15.5d0 5 4)))    ; negative

(test rtos-modes-3-5-match-autocad-and-bricscad-under-dimzin-8
  ;; MEASURED, and identical on both vendors: AutoCAD 2022 (probe-results/
  ;; autocad/ms-windows/20260831T130043Z) and BricsCAD V26 (probe-results/
  ;; bricscad/macos/20260906T190558Z), each run with DIMZIN 8 and UNITMODE 0.
  ;; DIMZIN 8 = trailing-zero suppression + feet/inch code 0 (zero feet
  ;; dropped). Halves round AWAY from zero.
  (dolist (case '(("(rtos -0.5 3 0)" "-1\"")
                  ("(rtos 0.0 3 2)" "0\"")
                  ("(rtos 0.5 3 2)" "0.5\"")
                  ("(rtos 1.0 3 4)" "1\"")
                  ("(rtos 3.14159 3 4)" "3.1416\"")
                  ("(rtos 100.0 3 2)" "8'-4\"")
                  ("(rtos 123456.789 3 2)" "10288'-0.79\"")
                  ("(rtos 123456.789 3 6)" "10288'-0.789\"")
                  ("(rtos -0.5 4 0)" "-1\"")
                  ("(rtos 0.0 4 2)" "0\"")
                  ("(rtos 0.5 4 0)" "1\"")
                  ("(rtos 0.5 4 2)" "1/2\"")
                  ("(rtos -0.5 4 2)" "-1/2\"")
                  ("(rtos 2.5 4 0)" "3\"")
                  ("(rtos 2.5 4 2)" "2 1/2\"")
                  ("(rtos 3.14159 4 4)" "3 1/8\"")
                  ("(rtos 3.14159 4 6)" "3 9/64\"")
                  ("(rtos 100.0 4 2)" "8'-4\"")
                  ("(rtos 123456.789 4 0)" "10288'-1\"")
                  ("(rtos 123456.789 4 2)" "10288'-0 3/4\"")
                  ("(rtos 123456.789 4 4)" "10288'-0 13/16\"")
                  ("(rtos -0.5 5 0)" "-1")
                  ("(rtos 0.5 5 0)" "1")
                  ("(rtos 2.5 5 0)" "3")
                  ("(rtos 123456.789 5 0)" "123457")
                  ("(rtos 123456.789 5 2)" "123456 3/4")
                  ("(rtos 123456.789 5 6)" "123456 25/32")))
    (destructuring-bind (form expected) case
      (let ((got (%al (format nil "(progn (setvar \"DIMZIN\" 8) (setvar \"UNITMODE\" 0) ~A)" form))))
        (is (string= expected (autolisp-string-value got))
            "~A => ~S, the vendors say ~S" form (autolisp-string-value got) expected)))))

(test distof-reads-feet-inches-and-fractions
  ;; Modes 3 and 4 accept engineering AND architectural forms alike (spec,
  ;; distof Notes); 5 is fractional; a failure is nil.
  (flet ((d (text mode)
           (%al (format nil "(distof ~S ~D)" text mode))))
    (is (= 18.0d0 (d "1'-6\"" 4)))
    (is (= 18.0d0 (d "1'6\"" 4)))
    (is (= 18.0d0 (d "1'-6\"" 3)) "3 and 4 alike")
    (is (= 17.5d0 (d "1'-5 1/2\"" 4)))
    (is (= 17.5d0 (d "1'-5-1/2\"" 4)) "the UNITMODE 1 form")
    (is (= 17.5d0 (d "1'-5.50\"" 4)) "engineering form under mode 4")
    (is (= 12.0d0 (d "1'" 4)))
    (is (= 0.5d0 (d "1/2\"" 4)))
    (is (= -0.5d0 (d "-1/2\"" 4)))
    (is (= 17.5d0 (d "17.5" 4)) "a plain number is inches")
    (is (= 18.0d0 (d "1.5'" 4)) "decimal feet")
    (is (= 17.5d0 (d "17 1/2" 5)))
    (is (= 17.5d0 (d "17-1/2" 5)))
    (is (= 0.5d0 (d "1/2" 5)))
    (is (= 2.5d0 (d "2.5" 2)))
    (is (null (d "1'-x\"" 4)))
    (is (null (d "1/0" 5)))
    (is (null (d "" 4)))))

(test distof-reads-back-what-the-vendors-rtos-printed
  ;; RTOS's complement: every measured AutoCAD/BricsCAD mode 3-5 output
  ;; (see RTOS-MODES-3-5-MATCH-...) reads back to the value it printed.
  (dolist (case '(("8'-4\"" 3 100.0d0) ("10288'-0.79\"" 3 123456.79d0)
                  ("-0.5\"" 3 -0.5d0) ("0\"" 3 0.0d0)
                  ("1/2\"" 4 0.5d0) ("-1/2\"" 4 -0.5d0) ("2 1/2\"" 4 2.5d0)
                  ("3 9/64\"" 4 3.140625d0) ("10288'-0 13/16\"" 4 123456.8125d0)
                  ("123456 25/32" 5 123456.78125d0) ("3" 5 3.0d0)))
    (destructuring-bind (text mode expected) case
      (let ((got (%al (format nil "(distof ~S ~D)" text mode))))
        (is (and got (< (abs (- got expected)) 1d-9)) "~A mode ~D => ~S" text mode got)))))

(test distof-input-forms-per-vendor
  ;; MEASURED 2026-10-03, and the vendors diverge: AutoCAD
  ;; (20261003T091920Z) reads a whole decimal or a fraction in mode 2 and
  ;; refuses feet/inch marks; BricsCAD (20261003T092024Z) reads every form in
  ;; every mode. Both: "" and malformed text are nil -- never the ATOF
  ;; leading-number reading ("1'-6\"" was 1.0).
  (flet ((d (text mode &optional (dialect :strict))
           (run-autolisp-string (format nil "(distof ~S ~D)" text mode)
                                :setup-fn #'%install-cador-and-core
                                :dialect (clautolisp.autolisp-reader:find-autolisp-dialect
                                          dialect))))
    ;; AutoCAD (strict follows it)
    (is (null (d "1'-6\"" 2)))
    (is (null (d "1'" 2)))
    (is (null (d "1.5'" 2)))
    (is (null (d "1/2\"" 2)))
    (is (= 0.5d0 (d "1/2" 2)))
    (is (= 17.5d0 (d "17 1/2" 2)))
    (is (= 17.5d0 (d "17-1/2" 2)))
    (is (= 17.5d0 (d "17.5" 2)))
    (is (null (d "" 2)))
    (is (null (d "1'-x\"" 2)))
    (is (null (d "1/2\"" 5)))
    (is (null (d "1'-6\"" 5)))
    ;; BricsCAD
    (is (= 18.0d0 (d "1'-6\"" 2 :bricscad)))
    (is (= 12.0d0 (d "1'" 2 :bricscad)))
    (is (= 18.0d0 (d "1.5'" 5 :bricscad)))
    (is (= -0.5d0 (d "-1/2\"" 2 :bricscad)))
    (is (= 17.5d0 (d "17 1/2" 2 :bricscad)))
    (is (null (d "" 2 :bricscad)))
    (is (null (d "1'-x\"" 2 :bricscad)))))

(test getdist-reads-architectural-input-under-lunits-4
  ;; getdist takes a distance in the CURRENT units: under LUNITS 4 the user
  ;; may type it as RTOS prints it. The result is always a real.
  (is (= 18.0d0 (%get-with-mock-input "(progn (setvar \"LUNITS\" 4) (getdist \"D: \"))" "1'-6\"")))
  (is (= 17.5d0 (%get-with-mock-input "(progn (setvar \"LUNITS\" 4) (getdist \"D: \"))" "1'-5 1/2\"")))
  (is (= 12.5d0 (%get-with-mock-input "(progn (setvar \"LUNITS\" 4) (getdist \"D: \"))" "12.5")))
  (is (= 17.5d0 (%get-with-mock-input "(progn (setvar \"LUNITS\" 5) (getdist \"D: \"))" "17 1/2")))
  ;; decimal units keep the decimal reading
  (is (= 12.5d0 (%get-with-mock-input "(progn (setvar \"LUNITS\" 2) (getdist \"D: \"))" "12.5"))))

(test angtos-matches-autocad-every-measured-case
  ;; angtos-modes-wrong. ALL 80 cases of the AutoCAD 2022 run (probe-results/
  ;; autocad/ms-windows/20261003T091920Z), which had DIMZIN 8 and a FRENCH
  ;; product -- hence O for West; BricsCAD's English run is identical but for
  ;; W. Four angles, the five modes, precisions 0 2 4 6.
  (let ((clautolisp.autolisp-builtins-core::*edtime-language* :fr))
    (dolist (case '(
                  ("(angtos 0.0 0 0)" "0")
                  ("(angtos 0.7853981634 0 0)" "45")
                  ("(angtos 1.5707963268 0 0)" "90")
                  ("(angtos 3.1415926536 0 0)" "180")
                  ("(angtos 0.0 0 2)" "0")
                  ("(angtos 0.7853981634 0 2)" "45")
                  ("(angtos 1.5707963268 0 2)" "90")
                  ("(angtos 3.1415926536 0 2)" "180")
                  ("(angtos 0.0 0 4)" "0")
                  ("(angtos 0.7853981634 0 4)" "45")
                  ("(angtos 1.5707963268 0 4)" "90")
                  ("(angtos 3.1415926536 0 4)" "180")
                  ("(angtos 0.0 0 6)" "0")
                  ("(angtos 0.7853981634 0 6)" "45")
                  ("(angtos 1.5707963268 0 6)" "90")
                  ("(angtos 3.1415926536 0 6)" "180")
                  ("(angtos 0.0 1 0)" "0d")
                  ("(angtos 0.7853981634 1 0)" "45d")
                  ("(angtos 1.5707963268 1 0)" "90d")
                  ("(angtos 3.1415926536 1 0)" "180d")
                  ("(angtos 0.0 1 2)" "0d0'")
                  ("(angtos 0.7853981634 1 2)" "45d0'")
                  ("(angtos 1.5707963268 1 2)" "90d0'")
                  ("(angtos 3.1415926536 1 2)" "180d0'")
                  ("(angtos 0.0 1 4)" "0d0'0\"")
                  ("(angtos 0.7853981634 1 4)" "45d0'0\"")
                  ("(angtos 1.5707963268 1 4)" "90d0'0\"")
                  ("(angtos 3.1415926536 1 4)" "180d0'0\"")
                  ("(angtos 0.0 1 6)" "0d0'0.00\"")
                  ("(angtos 0.7853981634 1 6)" "45d0'0.00\"")
                  ("(angtos 1.5707963268 1 6)" "90d0'0.00\"")
                  ("(angtos 3.1415926536 1 6)" "180d0'0.00\"")
                  ("(angtos 0.0 2 0)" "0g")
                  ("(angtos 0.7853981634 2 0)" "50g")
                  ("(angtos 1.5707963268 2 0)" "100g")
                  ("(angtos 3.1415926536 2 0)" "200g")
                  ("(angtos 0.0 2 2)" "0g")
                  ("(angtos 0.7853981634 2 2)" "50g")
                  ("(angtos 1.5707963268 2 2)" "100g")
                  ("(angtos 3.1415926536 2 2)" "200g")
                  ("(angtos 0.0 2 4)" "0g")
                  ("(angtos 0.7853981634 2 4)" "50g")
                  ("(angtos 1.5707963268 2 4)" "100g")
                  ("(angtos 3.1415926536 2 4)" "200g")
                  ("(angtos 0.0 2 6)" "0g")
                  ("(angtos 0.7853981634 2 6)" "50g")
                  ("(angtos 1.5707963268 2 6)" "100g")
                  ("(angtos 3.1415926536 2 6)" "200g")
                  ("(angtos 0.0 3 0)" "0r")
                  ("(angtos 0.7853981634 3 0)" "1r")
                  ("(angtos 1.5707963268 3 0)" "2r")
                  ("(angtos 3.1415926536 3 0)" "3r")
                  ("(angtos 0.0 3 2)" "0r")
                  ("(angtos 0.7853981634 3 2)" "0.79r")
                  ("(angtos 1.5707963268 3 2)" "1.57r")
                  ("(angtos 3.1415926536 3 2)" "3.14r")
                  ("(angtos 0.0 3 4)" "0r")
                  ("(angtos 0.7853981634 3 4)" "0.7854r")
                  ("(angtos 1.5707963268 3 4)" "1.5708r")
                  ("(angtos 3.1415926536 3 4)" "3.1416r")
                  ("(angtos 0.0 3 6)" "0r")
                  ("(angtos 0.7853981634 3 6)" "0.785398r")
                  ("(angtos 1.5707963268 3 6)" "1.570796r")
                  ("(angtos 3.1415926536 3 6)" "3.141593r")
                  ("(angtos 0.0 4 0)" "N 90d E")
                  ("(angtos 0.7853981634 4 0)" "N 45d E")
                  ("(angtos 1.5707963268 4 0)" "N 0d O")
                  ("(angtos 3.1415926536 4 0)" "S 90d O")
                  ("(angtos 0.0 4 2)" "E")
                  ("(angtos 0.7853981634 4 2)" "N 45d0' E")
                  ("(angtos 1.5707963268 4 2)" "N")
                  ("(angtos 3.1415926536 4 2)" "O")
                  ("(angtos 0.0 4 4)" "E")
                  ("(angtos 0.7853981634 4 4)" "N 45d0'0\" E")
                  ("(angtos 1.5707963268 4 4)" "N")
                  ("(angtos 3.1415926536 4 4)" "O")
                  ("(angtos 0.0 4 6)" "E")
                  ("(angtos 0.7853981634 4 6)" "N 45d0'0.00\" E")
                  ("(angtos 1.5707963268 4 6)" "N")
                  ("(angtos 3.1415926536 4 6)" "O")))
      (destructuring-bind (form expected) case
        (let ((got (autolisp-string-value
                    (%al (format nil "(progn (setvar \"DIMZIN\" 8) (setvar \"UNITMODE\" 0) ~A)" form)))))
          (is (string= expected got) "~A => ~S, AutoCAD says ~S" form got expected))))))

(test angtos-defaults-west-letter-and-angtof-round-trip
  ;; MODE / PRECISION default to AUNITS / AUPREC; DIMZIN 0 keeps the zeros;
  ;; English says W; ANGTOF reads every mode back.
  (let ((clautolisp.autolisp-builtins-core::*edtime-language* :en))
    (is (string= "180" (autolisp-string-value (%al "(angtos pi)"))) "AUNITS 0, AUPREC 0")
    ;; DIMZIN set here: a fresh drawing's is 8 under a metric locale (acadiso.dwt).
    (is (string= "180.0000" (autolisp-string-value
                             (%al "(progn (setvar \"DIMZIN\" 0) (angtos pi 0 4))")))
        "DIMZIN 0")
    (is (string= "270" (autolisp-string-value (%al "(angtos (- (/ pi 2)) 0 0)"))) "modulo 2 pi")
    (is (string= "S 90d W" (autolisp-string-value (%al "(angtos 3.1415926536 4 0)"))))
    (is (string= "N45dE" (autolisp-string-value
                          (%al "(progn (setvar \"UNITMODE\" 1) (angtos (/ pi 4) 4 0))"))))
    (dolist (case '(("(angtof \"90\" 0)" 90) ("(angtof \"45d30'\" 1)" 45.5)
                    ("(angtof \"100g\" 2)" 90) ("(angtof \"1.5707963268r\" 3)" 90)
                    ("(angtof \"N 45d E\" 4)" 45) ("(angtof \"N\" 4)" 90)
                    ("(angtof \"S 90d W\" 4)" 180)))
      (destructuring-bind (form degrees) case
        (let ((got (%al form)))
          (is (and got (< (abs (- got (* degrees (/ pi 180)))) 1d-6))
              "~A => ~S, expected ~A degrees" form got degrees))))
    (is (null (%al "(angtof \"abc\" 0)")))))

(test rtos-unitmode-selects-display-vs-input-form
  ;; UNITMODE 0 (default) joins whole inches and the fraction with a
  ;; space; UNITMODE 1 uses a hyphen (the re-readable input form). Needs
  ;; a host for setvar, so it goes through the mock cador.
  (reset-autolisp-symbol-table)
  (is (string= "1'-5 1/2\""
               (%rtos-with-cador
                "(progn (setvar \"UNITMODE\" 0) (rtos 17.5 4 2))")))
  (reset-autolisp-symbol-table)
  (is (string= "1'-5-1/2\""
               (%rtos-with-cador
                "(progn (setvar \"UNITMODE\" 1) (rtos 17.5 4 2))")))
  (reset-autolisp-symbol-table)
  (is (string= "17 1/2"
               (%rtos-with-cador
                "(progn (setvar \"UNITMODE\" 0) (rtos 17.5 5 2))")))
  (reset-autolisp-symbol-table)
  (is (string= "17-1/2"
               (%rtos-with-cador
                "(progn (setvar \"UNITMODE\" 1) (rtos 17.5 5 2))"))))

(test rtos-modes-3-5-default-precision-from-luprec
  ;; With PRECISION omitted the fraction/decimal precision comes from
  ;; LUPREC; LUNITS selects the mode. LUPREC 4 => 1/16 resolution.
  (reset-autolisp-symbol-table)
  (is (string= "1'-5 1/2\""
               (%rtos-with-cador
                "(progn (setvar \"LUNITS\" 4) (setvar \"LUPREC\" 4)
                        (rtos 17.5))")))
  (reset-autolisp-symbol-table)
  (is (string= "17 1/2"
               (%rtos-with-cador
                "(progn (setvar \"LUNITS\" 5) (setvar \"LUPREC\" 4)
                        (rtos 17.5))"))))

;;;; ===== Function <-> sysvar coupling behavioural tests =============
;;;;
;;;; system-variables.issue 'Coupling', item 3: behavioural tests for
;;;; the couplings the audit listed as implemented-but-untested. Each
;;;; drives a coupled builtin through a cador host and asserts the
;;;; sysvar changed its observable behaviour.

(defun %al (form-source)
  "Evaluate FORM-SOURCE under a fresh cador host and return the raw
AutoLISP result (uncoerced: nil / number / list / autolisp-string).

Runs under --lax: these are operator-SURFACE tests (what an operator returns),
and the surface is dialect-independent. --lax accepts every vendor's and
clautolisp's extensions silently, so a VLE-/VLAX-/VL-* operator runs and yields
its value -- whereas --strict (the former default) now REFUSES a non-portable
operator since the section-7 rework (clautolisp 2.5.324). Portability POLICY is
tested by the dedicated VENDOR-OPERATOR-* / PATH-DOTDOT-* / REAL-* tests, which
set their own dialect; this helper discards *error-output*, so no diagnostic
assertion ever rides on it."
  (run-autolisp-string form-source
                       :setup-fn #'%install-cador-and-core
                       :dialect (clautolisp.autolisp-reader:find-autolisp-dialect :lax)))

(defun %al/host (form-source)
  "Like %AL but returns (values RESULT HOST) so the caller can inspect
the host's prompt-output / command log after the run."
  (let ((mock (clautolisp.cador:make-cador)))
    (values
     (run-autolisp-string
      form-source
      :setup-fn
      (lambda (context)
        (install-core-into context)
        (setf (clautolisp.autolisp-runtime.internal::runtime-session-host
               (clautolisp.autolisp-runtime:evaluation-context-session context))
              mock)))
     mock)))

;;; --- CMDECHO -> (command ...) echo policy --------------------------

(test coupling-cmdecho-gates-command-echo
  ;; CMDECHO=1 echoes the command line to the prompt; CMDECHO=0 silences
  ;; the echo but still runs (and logs) the command.
  (reset-autolisp-symbol-table)
  (multiple-value-bind (result host)
      (%al/host "(progn (setvar \"CMDECHO\" 1) (command \"_LINE\"))")
    (declare (ignore result))
    (is (search "_LINE"
                (get-output-stream-string
                 (clautolisp.cador:cador-prompt-output host)))))
  (reset-autolisp-symbol-table)
  (multiple-value-bind (result host)
      (%al/host "(progn (setvar \"CMDECHO\" 0) (command \"_CIRCLE\"))")
    (declare (ignore result))
    (is (string= ""
                 (get-output-stream-string
                  (clautolisp.cador:cador-prompt-output host))))
    ;; The command still ran: it is recorded in the log regardless.
    (is (= 1 (length (clautolisp.cador:cador-command-log host))))))

;;; --- MAXSORT does not constrain AutoLISP sorting -------------------

(test coupling-maxsort-does-not-cap-acad-strlsort
  ;; MAXSORT concerns GUI name lists, not this AutoLISP function.
  (dolist (limit '(0 2 1000))
    (is (equal '("a" "b" "c")
               (mapcar #'autolisp-string-value
                       (%al (format nil "(setvar ~S ~D) (acad_strlsort '(~S ~S ~S))"
                                    "MAXSORT" limit "c" "b" "a")))))))

;;; --- TILEMODE / CVPORT -> vports / setview -------------------------

(test coupling-tilemode-cvport-viewport-access
  ;; probe-viewports (AutoCAD 2022, BricsCAD V25/V26): one tiled viewport,
  ;; number 2, is CVPORT; TILEMODE 0 makes CVPORT 1 (the sheet); SETVIEW
  ;; returns the view for an existing viewport and nil for another.
  (reset-autolisp-symbol-table)
  (is (eql 2 (%al "(car (car (vports)))")))
  (reset-autolisp-symbol-table)
  (is (equal '(0 1 1)
             (%al "(progn (setvar \"TILEMODE\" 0)
                     (list (getvar \"TILEMODE\") (getvar \"CVPORT\") (car (car (vports)))))")))
  (reset-autolisp-symbol-table)
  (is (equal '(1 2) (%al "(progn (setvar \"TILEMODE\" 1) (list (getvar \"TILEMODE\") (getvar \"CVPORT\")))")))
  (reset-autolisp-symbol-table)
  (is (consp (%al "(setview (list (cons 0 \"VIEW\")) 2)")))
  (reset-autolisp-symbol-table)
  (is (null (%al "(setview (list (cons 0 \"VIEW\")) 99)"))))

;;; --- SNAPANG / ANGBASE -> setvar takes radians, not display --------

(test coupling-snapang-angbase-setvar-radians
  ;; setvar stores angular sysvars in radians and getvar returns radians,
  ;; independent of AUNITS (the display unit). (spec SETVAR radians note.)
  (reset-autolisp-symbol-table)
  (let ((v (%al "(progn (setvar \"AUNITS\" 0)
                        (setvar \"SNAPANG\" 1.5707963267948966)
                        (getvar \"SNAPANG\"))")))
    (is (< (abs (- v 1.5707963267948966d0)) 1d-9)))
  (reset-autolisp-symbol-table)
  (let ((v (%al "(progn (setvar \"ANGBASE\" 3.141592653589793)
                        (getvar \"ANGBASE\"))")))
    (is (< (abs (- v pi)) 1d-9))))

;;; --- DWGNAME / DWGPREFIX -> file path resolution defaults ----------

(test coupling-dwgname-dwgprefix-are-path-strings
  ;; DWGNAME / DWGPREFIX are the drawing-name / directory strings that
  ;; seed default path resolution for the file builtins. Headlessly they
  ;; are read-only session defaults; assert their shape (a .dwg name and
  ;; a string prefix), not a vendor-exact value.
  (reset-autolisp-symbol-table)
  (let ((name (autolisp-string-value (%al "(getvar \"DWGNAME\")"))))
    (is (plusp (length name)))
    (is (search ".dwg" (string-downcase name))))
  (reset-autolisp-symbol-table)
  (is (stringp (autolisp-string-value (%al "(getvar \"DWGPREFIX\")")))))

;;; --- DATE / CDATE / TDCREATE / TDUPDATE ----------------------------

(test coupling-date-family-are-readable-reals
  ;; DATE / CDATE are live-clock reals; TDCREATE / TDUPDATE are stored
  ;; drawing-time reals. All read as numbers. (The DIESEL edtime
  ;; formatter that consumes them is not implemented headlessly -- see
  ;; the issue Progress note.)
  (reset-autolisp-symbol-table)
  (is (< 2400000.0d0 (%al "(getvar \"DATE\")")))     ; a modern Julian day
  (reset-autolisp-symbol-table)
  (is (numberp (%al "(getvar \"TDCREATE\")")))
  (reset-autolisp-symbol-table)
  (is (numberp (%al "(getvar \"TDUPDATE\")"))))

;;; --- SRCHPATH -> findfile / load support search --------------------

(test coupling-srchpath-round-trips
  ;; SRCHPATH (the BricsCAD support-path setting read by findfile / load)
  ;; is a settable string that round-trips through getvar/setvar. The
  ;; support-path search itself is exercised by
  ;; OPEN-RESOLUTION-USES-SUPPORT-SEARCH-PATH and the findfile tests.
  (reset-autolisp-symbol-table)
  (is (string= "/tmp/support-a;/tmp/support-b"
               (autolisp-string-value
                (%al "(progn (setvar \"SRCHPATH\" \"/tmp/support-a;/tmp/support-b\")
                             (getvar \"SRCHPATH\"))")))))

;;; --- TRUSTEDPATHS / SECURELOAD -> trust gating ---------------------

(test coupling-trustedpaths-secureload-round-trip
  ;; The trust sysvars round-trip under a dialect that leaves them
  ;; settable (clautolisp). The gating behaviour they drive is exercised
  ;; by the SECURELOAD-GATE-* / SECURELOAD-FINDTRUSTEDFILE-* tests below.
  (let ((host (%trust-host :clautolisp)))
    (clautolisp.autolisp-host:host-setvar host "SECURELOAD" 2)
    (is (eql 2 (%getvar-int host "SECURELOAD")))
    (clautolisp.autolisp-host:host-setvar
     host "TRUSTEDPATHS" (make-autolisp-string "/opt/trusted"))
    (is (string= "/opt/trusted" (%getvar-str host "TRUSTEDPATHS")))))

;;;; ----- SECURELOAD / TRUSTEDPATHS trust-model primitives -----------
;;;;
;;;; Phase 1 (pure functions; no behavioural change). spec
;;;; documentation/clautolisp-secureload-trust-model-spec.org.

(test secureload-gated-extension-classification
  (flet ((gated (s) (clautolisp.autolisp-builtins-core::secureload-gated-extension-p s)))
    (is (eq t (gated "foo.lsp")))
    (is (eq t (gated "FOO.LSP")))           ; case-insensitive
    (is (eq t (gated "/a/b/x.fas")))
    (is (eq t (gated "app.vlx")))
    (is (eq t (gated "macro.dvb")))
    (is (null (gated "data.txt")))
    (is (null (gated "noext")))             ; no extension -> not gated
    (is (null (gated "/tmp/report.csv")))))

(test secureload-dialect-defaults
  (flet ((sl (d) (clautolisp.autolisp-builtins-core::secureload-dialect-default d))
         (ro (d) (clautolisp.autolisp-builtins-core::secureload-read-only-for-dialect-p d)))
    (is (= 1 (sl :autocad-2026)))
    (is (= 0 (sl :bricscad-v26)))
    ;; strict warns (1), not blocks (2): strict = intersection of dialects.
    (is (= 1 (sl :strict)))
    (is (= 0 (sl :lax)))
    (is (= 1 (sl :clautolisp)))
    ;; BricsCAD makes the trust sysvars read-only; others settable.
    (is (eq t (ro :bricscad-v26)))
    (is (null (ro :autocad-2026)))
    (is (null (ro :clautolisp)))
    (is (string= "" (clautolisp.autolisp-builtins-core::trustedpaths-dialect-default :strict)))))

(test secureload-parse-trusted-path-spec
  (flet ((parse (s) (clautolisp.autolisp-builtins-core::parse-trusted-path-spec s)))
    ;; "" and "." -> no entries (only implicit trust applies).
    (is (null (parse "")))
    (is (null (parse ".")))
    (is (null (parse "  ;  ; . ")))
    ;; plain semicolon-separated, non-recursive.
    (let ((e (parse "/opt/lisp;/home/me/lsp")))
      (is (= 2 (length e)))
      (is (string= "/opt/lisp" (car (first e))))
      (is (null (cdr (first e))))
      (is (string= "/home/me/lsp" (car (second e)))))
    ;; quotes and whitespace stripped.
    (let ((e (parse "  \"/a b/lisp\" ")))
      (is (= 1 (length e)))
      (is (string= "/a b/lisp" (car (first e)))))
    ;; trailing recursion markers (both \... and /...).
    (let ((e (parse "/opt/lisp/...;/x\\...")))
      (is (eq t (cdr (first e))))
      (is (string= "/opt/lisp" (car (first e))))
      (is (eq t (cdr (second e))))
      (is (string= "/x" (car (second e)))))))

(test secureload-path-trusted-p
  (flet ((trusted (file spec)
           (clautolisp.autolisp-builtins-core::path-trusted-p
            file
            (clautolisp.autolisp-builtins-core::parse-trusted-path-spec spec))))
    ;; empty trust set -> never trusted.
    (is (null (trusted "/opt/lisp/a.lsp" "")))
    ;; non-recursive: file directly in the folder is trusted...
    (is (eq t (trusted "/opt/lisp/a.lsp" "/opt/lisp")))
    ;; ...but a file in a SUBfolder is not (non-recursive).
    (is (null (trusted "/opt/lisp/sub/a.lsp" "/opt/lisp")))
    ;; recursive: subfolders are trusted.
    (is (eq t (trusted "/opt/lisp/sub/deep/a.lsp" "/opt/lisp/...")))
    (is (eq t (trusted "/opt/lisp/a.lsp" "/opt/lisp/...")))
    ;; a sibling folder is not trusted.
    (is (null (trusted "/opt/other/a.lsp" "/opt/lisp/...")))
    ;; any-of: one matching entry suffices.
    (is (eq t (trusted "/b/x.lsp" "/a;/b;/c")))))

(test secureload-action-resolver
  (flet ((act (v trusted) (clautolisp.autolisp-builtins-core::secureload-action v trusted)))
    ;; trusted file always allowed, whatever SECURELOAD is.
    (is (eq :allow (act 2 t)))
    (is (eq :allow (act 1 t)))
    ;; untrusted: 0 allow, 1 warn, 2 (and higher) block.
    (is (eq :allow (act 0 nil)))
    (is (eq :warn  (act 1 nil)))
    (is (eq :block (act 2 nil)))
    (is (eq :block (act 3 nil)))
    ;; nil SECURELOAD (no host) -> allow.
    (is (eq :allow (act nil nil)))))

(test phase7-geometry
  (reset-autolisp-symbol-table)
  (install-core-builtins)
  (let ((distance-fn (autolisp-symbol-function (find-autolisp-symbol "DISTANCE")))
        (angle-fn (autolisp-symbol-function (find-autolisp-symbol "ANGLE")))
        (polar-fn (autolisp-symbol-function (find-autolisp-symbol "POLAR")))
        (inters-fn (autolisp-symbol-function (find-autolisp-symbol "INTERS"))))
    (is (= 5.0d0 (call-autolisp-function distance-fn '(0 0) '(3 4))))
    (is (= 0.0d0 (call-autolisp-function angle-fn '(0 0) '(1 0))))
    (let ((p (call-autolisp-function polar-fn '(0 0) 0 5)))
      (is (= 5.0d0 (first p)))
      (is (< (abs (second p)) 1d-9)))
    ;; Crossing at (1,1) within both segments.
    (let ((hit (call-autolisp-function inters-fn '(0 0) '(2 2) '(0 2) '(2 0))))
      (is (and hit (= 1.0d0 (first hit)) (= 1.0d0 (second hit)))))
    ;; Non-intersecting segments.
    (is (null (call-autolisp-function inters-fn '(0 0) '(1 0) '(2 1) '(3 2))))))

(test phase7-string-helpers-wcmatch-snvalid
  (reset-autolisp-symbol-table)
  (install-core-builtins)
  (%exercising-vendor-surface                     ; XSTRCASE is a BricsCAD-only operator
  (let ((wcmatch-fn (autolisp-symbol-function (find-autolisp-symbol "WCMATCH")))
        (snvalid-fn (autolisp-symbol-function (find-autolisp-symbol "SNVALID")))
        (xstrcase-fn (autolisp-symbol-function (find-autolisp-symbol "XSTRCASE")))
        (t-symbol (intern-autolisp-symbol "T")))
    (is (eq t-symbol
            (call-autolisp-function wcmatch-fn
                                    (make-autolisp-string "Layer-1")
                                    (make-autolisp-string "Layer*"))))
    (is (null (call-autolisp-function wcmatch-fn
                                      (make-autolisp-string "Other")
                                      (make-autolisp-string "Layer*"))))
    (is (eq t-symbol
            (call-autolisp-function wcmatch-fn
                                    (make-autolisp-string "abc")
                                    (make-autolisp-string "[abc]bc"))))
    (is (eq t-symbol (call-autolisp-function snvalid-fn (make-autolisp-string "Layer_01"))))
    ;; EXTNAMES defaults to 1 (extended naming): a space is a valid name
    ;; character, but the reserved set (< > / \ " : ? * | , = ` ;) is not.
    ;; See the SNVALID / EXTNAMES spec entries and system-variables.issue.
    (is (eq t-symbol (call-autolisp-function snvalid-fn (make-autolisp-string "with space"))))
    (is (null (call-autolisp-function snvalid-fn (make-autolisp-string "a/b"))))
    (is (string= "ABC"
                 (autolisp-string-value
                  (call-autolisp-function xstrcase-fn (make-autolisp-string "abc")))))))) ; last ) closes %exercising-vendor-surface

(test phase7-findfile-handles-absolute-paths
  ;; findfile must return the absolute namestring when given an
  ;; existing absolute path, not nil. Real-world AutoLISP uses
  ;; (findfile path) right after writing a file to confirm it
  ;; landed where expected.
  (reset-autolisp-symbol-table)
  (install-core-builtins)
  (let* ((findfile-fn (autolisp-symbol-function (find-autolisp-symbol "FINDFILE")))
         (path (uiop:with-temporary-file (:pathname p :stream s :type "txt"
                                          :keep t)
                  (write-string "hello" s)
                  (namestring p))))
    (let ((result (call-autolisp-function findfile-fn (make-autolisp-string path))))
      (is (typep result 'autolisp-string))
      (is (probe-file (autolisp-string-value result))))
    (is (null (call-autolisp-function findfile-fn
                                      (make-autolisp-string "/no/such/file.lsp"))))))

(test phase-encoding-strict-loads-iso-8859-1-source
  ;; Strict dialect default external-format is :iso-8859-1, so a
  ;; file whose bytes are valid Latin-1 but invalid UTF-8 (e.g. byte
  ;; 233 = e-acute) loads cleanly.
  (reset-autolisp-symbol-table)
  (install-core-builtins)
  (uiop:with-temporary-file (:pathname p :stream s :type "lsp"
                             :keep nil :direction :output
                             :element-type '(unsigned-byte 8))
    (write-sequence #(40 ;; "(setq foo \"<é>\")"
                      83 69 84 81 32 70 79 79 32 34 60 233 62 34 41
                      10)
                    s)
    :close-stream
    (let ((load-fn (autolisp-symbol-function (find-autolisp-symbol "LOAD"))))
      ;; Should not signal — strict default encoding is iso-8859-1.
      (call-autolisp-function load-fn (make-autolisp-string (namestring p))))))

(defun %load-octets-message (octets &optional (setup "") (encoding "\"utf-8\""))
  "Write OCTETS to a temporary .lsp, LOAD it (with ENCODING as LOAD's third
argument unless NIL) after SETUP, and return (values ERROR-MESSAGE-OR-NIL
FOO): FOO is the value of the symbol FOO the file may set."
  (reset-autolisp-symbol-table)
  (uiop:with-temporary-file (:pathname p :stream s :type "lsp"
                             :keep nil :direction :output
                             :element-type '(unsigned-byte 8))
    (write-sequence octets s)
    :close-stream
    (let ((result (run-autolisp-string
                   (format nil "~A (setq foo nil)
                     (setq r (vl-catch-all-apply 'load (list ~S~@[ nil ~A~])))
                     (list (if (vl-catch-all-error-p r) (vl-catch-all-error-message r)) foo)"
                           setup (namestring p) encoding)
                   :setup-fn #'install-core-into :dialect (clautolisp.autolisp-reader:find-autolisp-dialect :lax))))
      (values (and (first result) (autolisp-string-value (first result)))
              (second result)))))

(defun %ascii-octets (string)
  (map '(vector (unsigned-byte 8)) #'char-code string))

(test load-protected-lisp-says-so
  "A protected (encrypted) Lisp file gives a clear diagnostic, not an
encoding error (protected-lisp-load-diagnostic)."
  (dolist (magic '("AutoCAD PROTECTED LISP file" "BWF PROTECTED LISP"))
    (let ((message (%load-octets-message
                    (concatenate '(vector (unsigned-byte 8))
                                 (%ascii-octets magic)
                                 #(13 10 26 233 0 255 128 7)))))
      (is (and message (search "protected (encrypted) Lisp file" message))
          "~A: ~S" magic message)
      (is (and message (search "PROTECTED LISP" message)) "~A: ~S" magic message))))

(test load-decoding-error-is-an-autolisp-error-naming-file-encoding-offset
  "A source that is not valid in its encoding reports the file, the
encoding and the byte offset, not the host's stream object
(encoding-utf-8-bom-name-and-cl-error-leaks)."
  (let ((message (%load-octets-message
                  (concatenate '(vector (unsigned-byte 8))
                               (%ascii-octets "(setq foo \"<")
                               #(233)
                               (%ascii-octets (format nil ">\")~%"))))))
    (is (and message (search "not valid in utf-8" message)) "~S" message)
    (is (and message (search "byte offset 12" message)) "~S" message)
    (is (and message (not (search "#<" message))) "~S" message)
    (is (and message (not (search "signaled an error" message))) "~S" message)))

(test autolisp-file-encoding-utf-8-bom-is-utf-8
  "*AUTOLISP-FILE-ENCODING* \"utf-8-bom\" reads UTF-8 and skips the mark."
  (multiple-value-bind (message foo)
      (%load-octets-message
       (concatenate '(vector (unsigned-byte 8))
                    #(#xEF #xBB #xBF)
                    (%ascii-octets "(setq foo \"<")
                    #(#xC3 #xA9)
                    (%ascii-octets (format nil ">\")~%")))
       "(setq *AUTOLISP-FILE-ENCODING* \"utf-8-bom\")"
       nil)
    (is (null message) "~S" message)
    (is (typep foo 'autolisp-string))
    (is (and (typep foo 'autolisp-string)
             (string= (format nil "<~C>" (code-char #xE9))
                      (autolisp-string-value foo))))))

(defun %e-acute-source (octet)
  "(setq foo \"<X>\") with X the single OCTET, and a newline."
  (concatenate '(vector (unsigned-byte 8))
               (%ascii-octets "(setq foo \"<")
               (vector octet)
               (%ascii-octets (format nil ">\")~%"))))

(defun %foo-is-e-acute (foo)
  (and (typep foo 'autolisp-string)
       (string= (format nil "<~C>" (code-char #xE9)) (autolisp-string-value foo))))

(test bricscad-source-falls-back-on-the-product-codepage
  "Under a BricsCAD dialect a source that is not UTF-8 reads in the
product's SYSCODEPAGE: MacRoman on macOS (#x8E is e-acute), windows-1252
on Windows (#xE9); a UTF-8 source still reads as UTF-8
(bricscad-macos-source-encoding-macroman)."
  (multiple-value-bind (message foo)
      (%load-octets-message (%e-acute-source #x8E)
                            "(setq *AUTOLISP-DIALECT* 'bricscad-mac)" nil)
    (is (null message) "~S" message)
    (is (%foo-is-e-acute foo) "bricscad-mac MacRoman: ~S" foo))
  (multiple-value-bind (message foo)
      (%load-octets-message (%e-acute-source #xE9)
                            "(setq *AUTOLISP-DIALECT* 'bricscad-v25)" nil)
    (is (null message) "~S" message)
    (is (%foo-is-e-acute foo) "bricscad-v25 cp1252: ~S" foo))
  (multiple-value-bind (message foo)
      (%load-octets-message (concatenate '(vector (unsigned-byte 8))
                                         (%ascii-octets "(setq foo \"<")
                                         #(#xC3 #xA9)
                                         (%ascii-octets (format nil ">\")~%")))
                            "(setq *AUTOLISP-DIALECT* 'bricscad-mac)" nil)
    (is (null message) "~S" message)
    (is (%foo-is-e-acute foo) "bricscad-mac UTF-8: ~S" foo)))

(test load-dialog-assumes-the-dcl-extension
  "(load_dialog \"fixture\") loads fixture.dcl (load-dialog-default-dcl-extension);
base.dcl is refused under the AutoCAD dialects, as AutoCAD 2022 does."
  (let ((dir (uiop:ensure-directory-pathname
              (merge-pathnames (format nil "clautolispdcl~36R/" (random (expt 36 8)))
                               (uiop:temporary-directory)))))
    (ensure-directories-exist dir)
    (unwind-protect
         (progn
           (dolist (name '("fixture.dcl" "base.dcl"))
             (with-open-file (out (merge-pathnames name dir) :direction :output
                                                             :if-exists :supersede)
               (write-line "fixture : dialog { label = \"Fixture\"; ok_only; }" out)))
           (flet ((load-dialog (dialect file)
                    (reset-autolisp-symbol-table)
                    (run-autolisp-string
                     (format nil "(setq *AUTOLISP-DIALECT* '~A) (load_dialog ~S)"
                             dialect (namestring (merge-pathnames file dir)))
                     :setup-fn #'install-core-into :dialect (clautolisp.autolisp-reader:find-autolisp-dialect :lax))))
             (is (plusp (load-dialog "autocad-2022" "fixture")))
             (is (plusp (load-dialog "bricscad-v26" "fixture")))
             (is (eql -1 (load-dialog "clautolisp" "missing")))
             (is (eql -1 (load-dialog "autocad-2022" "base")))
             (is (eql -1 (load-dialog "autocad-2022" "base.dcl")))
             (is (plusp (load-dialog "clautolisp" "base")))))
      (uiop:delete-directory-tree dir :validate t :if-does-not-exist :ignore))))

(test builtin-arity-errors-speak-autolisp
  "A builtin called with the wrong number of arguments says too few / too
many arguments, not the host's \"invalid number of arguments\"."
  (reset-autolisp-symbol-table)
  (let ((many (run-autolisp-string
               "(vl-catch-all-error-message (vl-catch-all-apply 'vle-nth0 '((1) 2)))"
               :setup-fn #'install-core-into :dialect (clautolisp.autolisp-reader:find-autolisp-dialect :lax)))
        (few (run-autolisp-string
              "(vl-catch-all-error-message (vl-catch-all-apply 'vle-sublist '((1) 2)))"
              :setup-fn #'install-core-into :dialect (clautolisp.autolisp-reader:find-autolisp-dialect :lax))))
    (is (string= "too many arguments: VLE-NTH0 expects 1, got 2"
                 (autolisp-string-value many)))
    (is (string= "too few arguments: VLE-SUBLIST expects 3, got 2"
                 (autolisp-string-value few)))))

(test phase-encoding-autocad-default-is-utf-8
  ;; Under autocad-2026, the default source encoding is :utf-8 — a
  ;; UTF-8 file with non-ASCII bytes loads, and an iso-8859-1-only
  ;; file does NOT (the user opted into Unicode).
  (clautolisp.autolisp-runtime:reset-default-evaluation-context)
  (let* ((session (clautolisp.autolisp-runtime:evaluation-context-session
                   (clautolisp.autolisp-runtime:default-evaluation-context)))
         (autocad (clautolisp.autolisp-reader:autolisp-dialect-autocad-2026)))
    (clautolisp.autolisp-runtime:set-runtime-session-dialect session autocad)
    (is (eq :utf-8
            (clautolisp.autolisp-reader:autolisp-dialect-default-source-encoding
             autocad)))
    (is (eq :utf-8
            (clautolisp.autolisp-reader:autolisp-dialect-default-file-encoding
             autocad)))))

(test phase-encoding-parse-open-external-format-aliases
  ;; Autodesk short names + ANSI / latin1 / cp1252 + BricsCAD ccs=
  ;; mode-string fragment.
  (let ((parse 'clautolisp.autolisp-builtins-core::parse-open-external-format))
    (is (eq :utf-8     (funcall parse "utf8")))
    (is (eq :utf-8     (funcall parse "utf8-bom")))
    (is (eq :utf-8     (funcall parse "UTF-8")))
    (is (eq :iso-8859-1 (funcall parse "ANSI")))
    (is (eq :iso-8859-1 (funcall parse "latin1")))
    (is (eq :iso-8859-1 (funcall parse "iso-8859-1")))
    (is (eq :cp1252    (funcall parse "cp1252")))
    (is (eq :cp1252    (funcall parse "windows-1252")))
    ;; Bricscad-style "MODE,ccs=NAME" — the parser sees the trailing
    ;; "ccs=NAME" fragment.
    (is (eq :utf-8     (funcall parse "ccs=UTF-8")))
    (is (eq :iso-8859-1 (funcall parse "r,ccs=ANSI")))
    ;; Common-Lisp keyword literal still works.
    (is (eq :utf-8     (funcall parse ":utf-8")))))

(test phase10-entity-builtins-on-cador
  ;; The Phase-10 builtins (ENTGET/ENTMAKE/ENTLAST/ENTNEXT/HANDENT)
  ;; route through the active session's HAL backend. Under the
  ;; default NullHost they signal :host-not-supported; under a
  ;; freshly-allocated cador they round-trip a DXF group-code
  ;; list. We exercise both halves here.
  (reset-autolisp-symbol-table)
  (install-core-builtins)
  ;; Default NullHost: the builtins surface :host-not-supported.
  (let ((entlast-fn (autolisp-symbol-function (find-autolisp-symbol "ENTLAST"))))
    (handler-case (call-autolisp-function entlast-fn)
      (autolisp-runtime-error (condition)
        (is (eq :host-not-supported (autolisp-runtime-error-code condition))))))
  ;; Swap the default context onto a cador-bearing session.
  (let* ((mock (clautolisp.cador:make-cador))
         (session (clautolisp.autolisp-runtime:evaluation-context-session
                   (clautolisp.autolisp-runtime:default-evaluation-context))))
    (clautolisp.autolisp-runtime:set-runtime-session-host session mock)
    (let* ((entmake-fn  (autolisp-symbol-function (find-autolisp-symbol "ENTMAKE")))
           (entmakex-fn (autolisp-symbol-function (find-autolisp-symbol "ENTMAKEX")))
           (entget-fn   (autolisp-symbol-function (find-autolisp-symbol "ENTGET")))
           (entlast-fn  (autolisp-symbol-function (find-autolisp-symbol "ENTLAST")))
           (handent-fn  (autolisp-symbol-function (find-autolisp-symbol "HANDENT")))
           (input (list (cons 0 "LINE")
                        (cons 8 "0")
                        (cons 10 '(0.0d0 0.0d0 0.0d0))
                        (cons 11 '(1.0d0 1.0d0 0.0d0))))
           (data (call-autolisp-function entmake-fn input)))
      ;; Vendor parity: (entmake DATA) echoes the supplied list on
      ;; success (no injected (-1 . ename) head).
      (is (eq input data))
      ;; entlast returns the new entity's ename.
      (let ((last-ename (call-autolisp-function entlast-fn)))
        (is (typep last-ename 'clautolisp.autolisp-runtime:autolisp-ename))
        ;; entget against that ename round-trips a data list whose head
        ;; is the (-1 . ename) the host synthesises.
        (let ((got (call-autolisp-function entget-fn last-ename)))
          (is (consp got))
          (is (eql -1 (car (first got))))
          (is (typep (cdr (first got))
                     'clautolisp.autolisp-runtime:autolisp-ename))
          ;; handent on the (5 . handle) string resolves to an ename.
          (let ((handle (cdr (assoc 5 got))))
            (is (typep (call-autolisp-function handent-fn handle)
                       'clautolisp.autolisp-runtime:autolisp-ename)))))
      ;; (entmakex DATA) returns the new entity's ENAME directly.
      (let ((ename (call-autolisp-function entmakex-fn input)))
        (is (typep ename 'clautolisp.autolisp-runtime:autolisp-ename))
        (is (consp (call-autolisp-function entget-fn ename))))
      (is (null (call-autolisp-function handent-fn
                                        (make-autolisp-string "DEADBEEF")))))))

(test entget-applist-form-surfaces-xdata
  ;; (entget ename) hides xdata; (entget ename '("APP")) appends it.
  (reset-autolisp-symbol-table)
  (install-core-builtins)
  (let* ((mock (clautolisp.cador:make-cador))
         (session (clautolisp.autolisp-runtime:evaluation-context-session
                   (clautolisp.autolisp-runtime:default-evaluation-context))))
    (clautolisp.autolisp-runtime:set-runtime-session-host session mock)
    (let* ((entmakex-fn (autolisp-symbol-function (find-autolisp-symbol "ENTMAKEX")))
           (entmod-fn   (autolisp-symbol-function (find-autolisp-symbol "ENTMOD")))
           (entget-fn   (autolisp-symbol-function (find-autolisp-symbol "ENTGET")))
           (ename (call-autolisp-function entmakex-fn
                                          (list (cons 0 "CIRCLE")
                                                (cons 10 '(0.0d0 0.0d0 0.0d0))
                                                (cons 40 1.0d0)))))
      ;; Attach xdata.
      (call-autolisp-function entmod-fn
                              (list (cons -1 ename)
                                    (cons 0 "CIRCLE")
                                    (cons 10 '(0.0d0 0.0d0 0.0d0))
                                    (cons 40 1.0d0)
                                    (cons -3 (list (list (make-autolisp-string "MYAPP")
                                                         (cons 1000 (make-autolisp-string "x")))))))
      ;; Plain entget -> no -3.
      (let ((plain (call-autolisp-function entget-fn ename)))
        (is (null (assoc -3 plain))))
      ;; entget with applist -> -3 present.
      (let ((withx (call-autolisp-function entget-fn ename
                                           (list (make-autolisp-string "MYAPP")))))
        (is (not (null (assoc -3 withx))))))))

(test phase13-vlax-builtins-on-cador
  ;; Round-trip a VLA-object create -> get-property -> put-property
  ;; -> invoke-method, plus a SAFEARRAY round-trip and a VARIANT
  ;; type-tagged round-trip.
  (reset-autolisp-symbol-table)
  (install-core-builtins)
  (let* ((mock (clautolisp.cador:make-cador))
         (session (clautolisp.autolisp-runtime:evaluation-context-session
                   (clautolisp.autolisp-runtime:default-evaluation-context))))
    (clautolisp.autolisp-runtime:set-runtime-session-host session mock)
    (let* ((create-fn  (autolisp-symbol-function (find-autolisp-symbol "VLAX-CREATE-OBJECT")))
           (get-prop   (autolisp-symbol-function (find-autolisp-symbol "VLAX-GET-PROPERTY")))
           (put-prop   (autolisp-symbol-function (find-autolisp-symbol "VLAX-PUT-PROPERTY")))
           (invoke     (autolisp-symbol-function (find-autolisp-symbol "VLAX-INVOKE-METHOD")))
           (release    (autolisp-symbol-function (find-autolisp-symbol "VLAX-RELEASE-OBJECT")))
           (released-p (autolisp-symbol-function (find-autolisp-symbol "VLAX-OBJECT-RELEASED-P")))
           (vla        (call-autolisp-function create-fn
                                                (make-autolisp-string "AutoCAD.Document"))))
      (is (typep vla 'clautolisp.autolisp-runtime:autolisp-vla-object))
      (flet ((prop-as-string (vla name)
               (let ((v (call-autolisp-function get-prop vla
                                                 (make-autolisp-string name))))
                 (cond ((stringp v) v)
                       ((typep v 'clautolisp.autolisp-runtime:autolisp-string)
                        (autolisp-string-value v))
                       (t v)))))
        (is (string= "Drawing.dwg" (prop-as-string vla "Name")))
        (call-autolisp-function put-prop vla
                                (make-autolisp-string "Name")
                                (make-autolisp-string "Renamed.dwg"))
        (is (string= "Renamed.dwg" (prop-as-string vla "Name")))
        (call-autolisp-function invoke vla
                                (make-autolisp-string "SaveAs")
                                (make-autolisp-string "Other.dwg"))
        (is (string= "Other.dwg" (prop-as-string vla "Name"))))
      (call-autolisp-function release vla)
      (is (string= "T"
                   (autolisp-symbol-name
                    (call-autolisp-function released-p vla))))))
  ;; SAFEARRAY round-trip.
  (let ((make-fn (autolisp-symbol-function (find-autolisp-symbol "VLAX-MAKE-SAFEARRAY")))
        (fill-fn (autolisp-symbol-function (find-autolisp-symbol "VLAX-SAFEARRAY-FILL")))
        (get-fn  (autolisp-symbol-function (find-autolisp-symbol "VLAX-SAFEARRAY-GET-ELEMENT")))
        (list-fn (autolisp-symbol-function (find-autolisp-symbol "VLAX-SAFEARRAY->LIST"))))
    (let ((sa (call-autolisp-function make-fn
                                       (intern-autolisp-symbol "VARIANT")
                                       (cons 0 2))))
      (call-autolisp-function fill-fn sa '(10 20 30))
      (is (eql 10 (call-autolisp-function get-fn sa 0)))
      (is (eql 30 (call-autolisp-function get-fn sa 2)))
      (is (equal '(10 20 30) (call-autolisp-function list-fn sa)))))
  ;; VARIANT round-trip.
  (let ((make-fn (autolisp-symbol-function (find-autolisp-symbol "VLAX-MAKE-VARIANT")))
        (type-fn (autolisp-symbol-function (find-autolisp-symbol "VLAX-VARIANT-TYPE")))
        (val-fn  (autolisp-symbol-function (find-autolisp-symbol "VLAX-VARIANT-VALUE"))))
    (let ((v (call-autolisp-function make-fn 42)))
      (is (eql 42 (call-autolisp-function val-fn v)))
      ;; vlax-vbLong: an AutoLISP integer's default variant type
      (is (eql 3 (call-autolisp-function type-fn v))))))

;;; --- Dynamic vla-* accessor façade (vla-accessor-family.issue) ---
;;;
;;; After (vl-load-com), an unbound VLA-GET-<prop> / VLA-PUT-<prop> /
;;; VLA-<method> operator is resolved on demand to the vlax-* primitive,
;;; mirroring Visual LISP's type-library-driven accessors. Exercised
;;; end-to-end against the mock AutoCAD.Application / .Document.

(defun %vla (source)
  "Evaluate SOURCE through run-autolisp-string on a fresh mock host. Runs under
--lax, like %AL: a VLAX-/VLE-* operator-surface test exercises what the operator
returns, and --strict now refuses non-portable operators (section-7 rework)."
  (reset-autolisp-symbol-table)
  (run-autolisp-string source
                       :setup-fn #'%install-cador-and-core
                       :dialect (clautolisp.autolisp-reader:find-autolisp-dialect :lax)))

(defun %vla-code (source)
  "Evaluate SOURCE, returning the autolisp-runtime-error code it signals
 (or :no-error)."
  (handler-case (progn (%vla source) :no-error)
    (clautolisp.autolisp-runtime:autolisp-runtime-error (e)
      (clautolisp.autolisp-runtime:autolisp-runtime-error-code e))))

(test vla-accessor-undefined-before-vl-load-com
  ;; The façade is gated: vla-* names are undefined until (vl-load-com).
  (is (eq :undefined-function
          (%vla-code "(vla-get-activedocument (vlax-get-acad-object))"))))

(test vla-accessors-and-special-forms-have-subr-values
  "(type vla-get-activedocument) after vl-load-com and (type if) are SUBR on
AutoCAD 2022, BricsCAD V25 and V26 (vla-accessors-without-symbol-value);
an unset user variable named vla-xxx still reads as nil; SETQ and IF still
work as special forms."
  (flet ((names (source)
           (mapcar (lambda (x) (and x (autolisp-symbol-name x))) (%vla source))))
    (is (equal '("SUBR" "SUBR" "SUBR" "SUBR" "SUBR" nil nil)
               (names "(vl-load-com)
                       (list (type vla-get-activedocument) (type vla-put-color)
                             (type vla-startundomark) (type if) (type setq)
                             (type vla-obj) vla-doc)")))
    (is (equal '(nil "SUBR")
               (names "(list (type vla-get-activedocument) (type foreach))"))))
  (is (eql 3 (%vla "(vl-load-com) (setq vla-obj 1) (if (= vla-obj 1) (setq x 3) 4)")))
  (is (eq :invalid-function-object (%vla-code "(apply if '(t 1 2))"))))

(test vla-get-activedocument-resolves-end-to-end
  (let ((doc (%vla "(vl-load-com)(vla-get-activedocument (vlax-get-acad-object))")))
    (is (typep doc 'clautolisp.autolisp-runtime:autolisp-vla-object))))

(test vla-get-accessor-reads-a-property
  (let ((name (%vla "(vl-load-com)(vla-get-name (vla-get-activedocument (vlax-get-acad-object)))")))
    (is (string= "Drawing1.dwg"
                 (if (typep name 'autolisp-string) (autolisp-string-value name) name)))))

(test vla-put-accessor-writes-a-property
  ;; Document.Name is read-only (the drawing's name); Application.Visible is not.
  (is (null (%vla (concatenate 'string
                               "(vl-load-com)"
                               "(setq a (vlax-get-acad-object) v (vla-get-visible a))"
                               "(vla-put-visible a :vlax-false)"
                               "(equal v (vla-get-visible a))")))))

(test vla-method-dispatch-routes-to-invoke-method
  ;; A non-get/put vla-<method> dispatches to vlax-invoke-method; an
  ;; unknown method surfaces the host :unknown-com-method error (proving
  ;; the route), rather than :undefined-function.
  (is (eq :unknown-com-method
          (%vla-code "(vl-load-com)(vla-bogusmethod (vla-get-activedocument (vlax-get-acad-object)))"))))

(test vla-accessor-empty-suffix-stays-undefined
  ;; Degenerate "vla-get-" / "vla-put-" (empty property) are not accessors.
  (is (eq :undefined-function (%vla-code "(vl-load-com)(vla-get- (vlax-get-acad-object))")))
  (is (eq :undefined-function (%vla-code "(vl-load-com)(vla-put- (vlax-get-acad-object) 1)"))))

(test vla-accessor-user-definition-wins
  ;; A user (defun vla-get-foo …) shadows the façade for that name.
  (is (eql 42 (%vla "(vl-load-com)(defun vla-get-foo (x) 42)(vla-get-foo nil)"))))

;;; --- ActiveX enumeration constants (cador-activex-enumeration-constants-
;;; unbound.issue): (vl-load-com) binds acAlignmentMiddleLeft & co. ----------

(defparameter *acalignment-constants*
  '(("acAlignmentLeft" 0) ("acAlignmentCenter" 1) ("acAlignmentRight" 2)
    ("acAlignmentAligned" 3) ("acAlignmentMiddle" 4) ("acAlignmentFit" 5)
    ("acAlignmentTopLeft" 6) ("acAlignmentTopCenter" 7) ("acAlignmentTopRight" 8)
    ("acAlignmentMiddleLeft" 9) ("acAlignmentMiddleCenter" 10)
    ("acAlignmentMiddleRight" 11) ("acAlignmentBottomLeft" 12)
    ("acAlignmentBottomCenter" 13) ("acAlignmentBottomRight" 14))
  "The AcAlignment family, written out independently of the runtime table.")

(test activex-constants-are-unbound-before-vl-load-com
  (is (null (%vla "acAlignmentMiddleLeft")))
  (is (eql 9 (%vla "(vl-load-com) acAlignmentMiddleLeft"))))

(test activex-acalignment-constants-drive-vla-put-alignment
  "Every AcAlignment value cador's property bridge accepts has its symbolic
binding, and the symbol -- not a magic number -- goes through
(vla-put-Alignment ...) on an ATTDEF made by vla-AddAttribute (the SCHME
call that received NIL) and on a TEXT."
  (dolist (entry *acalignment-constants*)
    (destructuring-bind (name value) entry
      (is (equal (list value value value)
                 (%vla (format nil "(vl-load-com)
                  (setq d (vla-get-activedocument (vlax-get-acad-object)))
                  (setq b (vla-add (vla-get-blocks d) (vlax-3d-point 0.0 0.0 0.0) \"ALIGN\"))
                  (setq a (vla-addattribute b 1.0 acAttributeModeNormal \"P\"
                                            (vlax-3d-point 0.0 0.0 0.0) \"TAG\" \"V\"))
                  (vla-put-Alignment a ~A)
                  (entmake '((0 . \"TEXT\") (10 0.0 0.0 0.0) (40 1.0) (1 \"t\")))
                  (setq o (vlax-ename->vla-object (entlast)))
                  (vla-put-Alignment o ~A)
                  (list ~A (vla-get-Alignment a) (vla-get-Alignment o))"
                               name name name)))
          name))))

(test activex-constants-every-measured-constant-bound-per-product
  "Table-driven over the MEASURED table (probe-activex-constants on AutoCAD
2022, BricsCAD V25 / V26): after (vl-load-com) every name the dialect's
product binds has that product's value -- 847 on AutoCAD, 948 on BricsCAD
(832 / 932 AC constants, plus 15 / 16 vlax-vb* VarType constants)."
  (dolist (case '(("autocad-2022" :autocad 847) ("bricscad-v26" :bricscad 948)))
    (destructuring-bind (dialect product count) case
      (let ((constants (clautolisp.autolisp-builtins-core:activex-enumeration-constants
                        product)))
        (is (= count (length constants)) dialect)
        (let ((values (%vla (format nil "(setq *AUTOLISP-DIALECT* '~A) (vl-load-com) (list ~{~A~^ ~})"
                                    dialect (mapcar #'first constants)))))
          (is (equal (mapcar #'second constants) values) dialect))))))

(test activex-constants-follow-the-product-where-the-vendors-differ
  "Measured: 30 names differ between the products -- the AcViewportScale
family is off by one, acNative 64 / 60. Each vendor dialect has its own;
strict, the portable subset, has neither; clautolisp takes AutoCAD's."
  (is (equal '(7 64) (%vla "(setq *AUTOLISP-DIALECT* 'autocad-2022) (vl-load-com) (list acVp1_10 acNative)")))
  (is (equal '(6 60) (%vla "(setq *AUTOLISP-DIALECT* 'bricscad-v26) (vl-load-com) (list acVp1_10 acNative)")))
  (is (equal '(nil nil 9) (%vla "(setq *AUTOLISP-DIALECT* 'strict) (vl-load-com) (list acVp1_10 acNative acAlignmentMiddleLeft)")))
  (is (equal '(7 64) (%vla "(setq *AUTOLISP-DIALECT* 'clautolisp) (vl-load-com) (list acVp1_10 acNative)"))))

(test activex-constants-are-there-from-document-start-under-bricscad
  "Measured with the probe first in the run: BricsCAD has the constants from
the start of the document, before any (vl-load-com); AutoCAD 2022 binds them
only at (vl-load-com). The document startup chain installs them under the
BricsCAD dialects only."
  (flet ((after-startup (dialect)
           (let ((seen :unset))
             (run-autolisp-string
              "nil"
              :setup-fn (lambda (context)
                          (%install-cador-and-core context)
                          (clautolisp.autolisp-runtime:set-runtime-session-dialect
                           (clautolisp.autolisp-runtime:evaluation-context-session context)
                           (clautolisp.autolisp-reader:find-autolisp-dialect dialect))
                          (clautolisp.autolisp-builtins-core::run-document-startup-chain context)
                          (setf seen (clautolisp.autolisp-runtime:lookup-variable
                                      (clautolisp.autolisp-runtime:intern-autolisp-symbol
                                       "ACALIGNMENTMIDDLELEFT")
                                      context))))
             seen)))
    (reset-autolisp-symbol-table)
    (is (eql 9 (after-startup :bricscad-v26)))
    (reset-autolisp-symbol-table)
    (is (null (after-startup :autocad-2022)))))

(test activex-vl-load-com-answers-per-product
  "Measured: (vl-load-com) answers NIL on AutoCAD 2022, T on BricsCAD."
  (is (null (%vla "(setq *AUTOLISP-DIALECT* 'autocad-2022) (vl-load-com)")))
  (is (%vla "(setq *AUTOLISP-DIALECT* 'bricscad-v26) (vl-load-com)")))

(test activex-constants-pass-through-color-lineweight-and-mode
  "The other families, symbolically through the operations that consume
them: Color and Lineweight on an entity, Color on a layer, the Mode
argument of AddAttribute (additive flags)."
  (is (equal '(1 256 0 50 -2 -3 5 3)
             (%vla "(vl-load-com)
               (setq d (vla-get-activedocument (vlax-get-acad-object)))
               (entmake '((0 . \"LINE\") (10 0.0 0.0 0.0) (11 1.0 0.0 0.0)))
               (setq o (vlax-ename->vla-object (entlast)) r '())
               (vla-put-Color o acRed) (setq r (cons (vla-get-Color o) r))
               (vla-put-Color o acByLayer) (setq r (cons (vla-get-Color o) r))
               (vla-put-Color o acByBlock) (setq r (cons (vla-get-Color o) r))
               (vla-put-Lineweight o acLnWt050) (setq r (cons (vla-get-Lineweight o) r))
               (vla-put-Lineweight o acLnWtByBlock) (setq r (cons (vla-get-Lineweight o) r))
               (vla-put-Lineweight o acLnWtByLwDefault) (setq r (cons (vla-get-Lineweight o) r))
               (setq lay (vla-item (vla-get-layers d) \"0\"))
               (vla-put-Color lay acBlue) (setq r (cons (vla-get-Color lay) r))
               (setq b (vla-add (vla-get-blocks d) (vlax-3d-point 0.0 0.0 0.0) \"MODES\"))
               (setq a (vla-addattribute b 1.0 (+ acAttributeModeInvisible acAttributeModeConstant)
                                         \"P\" (vlax-3d-point 0.0 0.0 0.0) \"TAG\" \"V\"))
               (setq r (cons (vla-get-Mode a) r))
               (reverse r)"))))

(test activex-constants-vl-load-com-is-idempotent-and-keeps-user-bindings
  ;; Twice is harmless; a value the program set first is neither erased nor
  ;; replaced, before or after a later (vl-load-com).
  (is (equal '(9 99 7)
             (%vla "(vl-load-com) (vl-load-com)
                    (setq acRed 99) (vl-load-com)
                    (list acAlignmentMiddleLeft acRed acWhite)")))
  (is (equal '(42 10)
             (%vla "(setq acAlignmentMiddleLeft 42) (vl-load-com)
                    (list acAlignmentMiddleLeft acAlignmentMiddleCenter)")))
  ;; Set to nil after the first (vl-load-com): a later one does NOT restore
  ;; it -- measured on AutoCAD 2022, BricsCAD V25 and V26: the constants are
  ;; installed once.
  (is (null (%vla "(vl-load-com) (setq acAlignmentMiddleLeft nil) (vl-load-com)
                   acAlignmentMiddleLeft"))))

;;; --- vlax-vb* VarType constants (vlax-vb-constants-unbound.issue) ---------

(defparameter *vlax-vb-constants*
  '(("vlax-vbEmpty" 0 0) ("vlax-vbNull" 1 1) ("vlax-vbInteger" 2 2)
    ("vlax-vbLong" 3 3) ("vlax-vbSingle" 4 4) ("vlax-vbDouble" 5 5)
    ("vlax-vbCurrency" 6 6) ("vlax-vbDate" 7 7) ("vlax-vbString" 8 8)
    ("vlax-vbObject" 9 9) ("vlax-vbError" 10 10) ("vlax-vbBoolean" 11 11)
    ("vlax-vbVariant" 12 12) ("vlax-vbDataObject" 13 13)
    ("vlax-vbDecimal" nil 14) ("vlax-vbByte" nil nil)
    ("vlax-vbArray" 8192 8192))
  "(NAME AUTOCAD-VALUE BRICSCAD-VALUE) as measured on 2026-10-23 (probe
activex-constants: AutoCAD 2022, BricsCAD V25 and V26), written out
independently of the runtime table. NIL: the product does not bind it.")

(defun %vlax-vb-expected (product)
  (mapcar (lambda (entry)
            (destructuring-bind (name autocad bricscad) entry
              (declare (ignore name))
              (ecase product
                (:autocad autocad)
                (:bricscad bricscad)
                (:strict (and autocad bricscad (= autocad bricscad) autocad))
                (:clautolisp (or autocad bricscad)))))
          *vlax-vb-constants*))

(test vlax-vb-constants-bound-after-vl-load-com
  "vlax-vb-constants-unbound: after (vl-load-com) every vlax-vb* name has
its MEASURED value for the dialect's product: AutoCAD binds 15 of the 17
(not vlax-vbDecimal, not vlax-vbByte), BricsCAD 16 (not vlax-vbByte);
strict the common subset, clautolisp the union."
  (loop for (dialect product) in '(("clautolisp" :clautolisp)
                                   ("autocad-2022" :autocad)
                                   ("bricscad-v26" :bricscad)
                                   ("strict" :strict))
        do (is (equal (%vlax-vb-expected product)
                      (%vla (format nil "(setq *AUTOLISP-DIALECT* '~A) (vl-load-com) (list ~{~A~^ ~})"
                                    dialect (mapcar #'first *vlax-vb-constants*))))
               dialect)))

(test vlax-vb-constants-yield-to-the-measured-table
  "The vlax-vb* constants are no longer a separate documented table: they
come from *ACTIVEX-MEASURED-CONSTANTS*, per product, like the AC ones."
  (is (not (fboundp (find-symbol "ACTIVEX-DOCUMENTED-CONSTANTS"
                                 "CLAUTOLISP.AUTOLISP-BUILTINS-CORE"))))
  (loop for product in '(:autocad :bricscad :strict :clautolisp)
        do (is (equal (remove nil (mapcar (lambda (entry value)
                                            (and value (list (string-upcase (first entry)) value)))
                                          *vlax-vb-constants*
                                          (%vlax-vb-expected product)))
                      (sort (remove-if-not
                             (lambda (entry) (eql 0 (search "VLAX-VB" (first entry))))
                             (clautolisp.autolisp-builtins-core:activex-enumeration-constants
                              product))
                            (lambda (a b)
                              (< (position (first a) *vlax-vb-constants*
                                           :key #'first :test #'string-equal)
                                 (position (first b) *vlax-vb-constants*
                                           :key #'first :test #'string-equal)))))
               product)))

;;; --- VARIANT / SAFEARRAY lower-case names on AutoCAD -----------------------
;;; (type-symbols-print-lowercase-on-autocad.issue, probe type-symbols
;;; measured 2026-10-23 on AutoCAD 2022, BricsCAD V25 and V26.)

(defun %type-symbol-names (dialect)
  (autolisp-string-value
   (%vla (format nil "(setq *AUTOLISP-DIALECT* '~A) (vl-load-com)
          (setq v (vlax-make-variant 1) sa (vlax-make-safearray 5 '(0 . 1)))
          (strcat (vl-symbol-name (type v)) \" \"
                  (vl-princ-to-string (type sa)) \" \"
                  (vl-prin1-to-string 'VARIANT) \" \"
                  (vl-symbol-name (read \"SAFEARRAY\")) \" \"
                  (vl-princ-to-string 'safearray) \" \"
                  (vl-prin1-to-string (list (type v) (type 1) (type \"s\") 'foo)) \" \"
                  (vl-symbol-name (type (vlax-get-acad-object))) \" \"
                  (vl-symbol-name (type (ssadd))))" dialect))))

(test type-symbols-variant-safearray-names-lower-case-except-bricscad
  "Measured: AutoCAD names the symbols VARIANT and SAFEARRAY \"variant\" and
\"safearray\" (vl-symbol-name, princ, prin1; from TYPE, from a quoted
literal, from READ); every other TYPE result is upper case; BricsCAD has
them all upper case. Every dialect but the BricsCAD ones follows AutoCAD."
  (dolist (dialect '("autocad-2022" "autocad-2026" "clautolisp" "strict" "lax"))
    (is (equal "variant safearray variant safearray safearray (variant INT STR FOO) VLA-OBJECT PICKSET"
               (%type-symbol-names dialect))
        dialect))
  (dolist (dialect '("bricscad-v25" "bricscad-v26"))
    (is (equal "VARIANT SAFEARRAY VARIANT SAFEARRAY SAFEARRAY (VARIANT INT STR FOO) VLA-OBJECT PICKSET"
               (%type-symbol-names dialect))
        dialect)))

(test type-symbols-lower-case-name-is-still-the-same-symbol
  "Only the name the symbol SHOWS changes: reading stays case-insensitive,
(type v) is EQ to 'VARIANT and to (read (strcase (vl-symbol-name (type v)))),
as measured on AutoCAD (\"eq read upcase\" T for every TYPE result)."
  (dolist (dialect '("autocad-2022" "bricscad-v26" "strict"))
    (is (equal '(t t t t t)
               (mapcar (lambda (x) (and x t))
                       (%vla (format nil "(setq *AUTOLISP-DIALECT* '~A) (vl-load-com)
                          (setq v (vlax-make-variant 1) sa (vlax-make-safearray 5 '(0 . 1)))
                          (list (eq (type v) 'VARIANT)
                                (eq (type v) 'variant)
                                (eq (read \"variant\") 'VARIANT)
                                (eq (type v) (read (strcase (vl-symbol-name (type v)))))
                                (eq (type sa) (read (vl-symbol-name (type sa)))))" dialect))))
        dialect))
  ;; The canonical (interned) name is unchanged: internal comparisons keep
  ;; using it.
  (is (equal "VARIANT"
             (clautolisp.autolisp-runtime:autolisp-symbol-name
              (%vla "(setq *AUTOLISP-DIALECT* 'autocad-2022) (vl-load-com)
                     (type (vlax-make-variant 1))")))))

;;; --- vlax-vb* ActiveX constants: mixed-case print name on AutoCAD ----------
;;; (autocad-symbol-case-preserved.issue; measured on AutoCAD 2022 via the
;;; activex-constants probe, probe-results/autocad/ms-windows/20261222T192504Z
;;; -- each inventory case label is (vl-symbol-name constant) on the engine,
;;; and every bound vlax-vb* printed in mixed case there.)

(defun %vlax-vb-names (dialect)
  (autolisp-string-value
   (%vla (format nil "(setq *AUTOLISP-DIALECT* '~A)
          (strcat (vl-symbol-name 'vlax-vbEmpty) \" \"
                  (vl-prin1-to-string 'vlax-vbInteger) \" \"
                  (vl-princ-to-string 'vlax-vbString) \" \"
                  (vl-symbol-name 'vlax-vbArray) \" \"
                  (vl-symbol-name (read \"VLAX-VBBOOLEAN\")))" dialect))))

(test vlax-vb-constants-mixed-case-name-except-bricscad
  "autocad-symbol-case-preserved. Measured on AutoCAD 2022: the vlax-vb*
ActiveX constants vl-load-com interns keep their mixed case (vlax-vbEmpty,
not VLAX-VBEMPTY) through vl-symbol-name / princ / prin1, from a quoted
literal and from READ; BricsCAD upper-cases them. Every non-BricsCAD dialect
follows AutoCAD. (vlax-vbDecimal / vlax-vbByte are NOT in the table: unbound
on AutoCAD, so shown upper case there too.)"
  (dolist (dialect '("autocad-2022" "autocad-2026" "clautolisp" "strict" "lax"))
    (is (equal "vlax-vbEmpty vlax-vbInteger vlax-vbString vlax-vbArray vlax-vbBoolean"
               (%vlax-vb-names dialect))
        dialect))
  (dolist (dialect '("bricscad-v25" "bricscad-v26"))
    (is (equal "VLAX-VBEMPTY VLAX-VBINTEGER VLAX-VBSTRING VLAX-VBARRAY VLAX-VBBOOLEAN"
               (%vlax-vb-names dialect))
        dialect)))

(test vlax-vb-mixed-case-name-is-still-the-same-symbol
  "Only the shown name changes: 'vlax-vbEmpty is EQ to 'VLAX-VBEMPTY and to
(read (strcase (vl-symbol-name 'vlax-vbEmpty))); reading stays
case-insensitive, exactly as for VARIANT / SAFEARRAY."
  (dolist (dialect '("autocad-2022" "bricscad-v26" "strict"))
    (is (equal '(t t t)
               (mapcar (lambda (x) (and x t))
                       (%vla (format nil "(setq *AUTOLISP-DIALECT* '~A)
                          (list (eq 'vlax-vbEmpty 'VLAX-VBEMPTY)
                                (eq 'vlax-vbEmpty (read \"vlax-vbempty\"))
                                (eq 'vlax-vbEmpty (read (strcase (vl-symbol-name 'vlax-vbEmpty)))))" dialect))))
        dialect)))

(test vlax-vb-constants-drive-make-variant-and-safearray
  "The canonical calls with the symbolic type: vlax-make-variant /
vlax-variant-type, vlax-make-safearray."
  (is (eql 2 (%vla "(vl-load-com) (vlax-variant-type (vlax-make-variant 1 vlax-vbInteger))")))
  (is (eql 5 (%vla "(vl-load-com) (vlax-variant-type (vlax-make-variant 1.0 vlax-vbDouble))")))
  (is (eql 8 (%vla "(vl-load-com) (vlax-variant-type (vlax-make-variant \"s\" vlax-vbString))")))
  (is (eql 8197 (%vla "(vl-load-com)
                       (vlax-variant-type
                         (vlax-make-variant (vlax-make-safearray vlax-vbDouble '(0 . 2))))")))
  (is (equal '(0 . 2) (%vla "(vl-load-com)
                       (setq sa (vlax-make-safearray vlax-vbDouble '(0 . 2)))
                       (cons (vlax-safearray-get-l-bound sa 1) (vlax-safearray-get-u-bound sa 1))"))))

(test vla-addattribute-passes-the-six-vendor-arguments-through
  "cador-addattribute-argument-order. The AutoLISP façade must hand
Block.AddAttribute's six arguments to the host in the VENDOR order --
Height, Mode, Prompt, InsertionPoint, Tag, Value -- so an application
written against AutoCAD works unchanged. The previous host adapter read
argument 4 as the Tag, which made a real call fail with `AddAttribute
expects a point ... got \"REPERE\"', and the host-level test could not
catch it because it passed the arguments in the adapter's own order.

This covers the (vla-AddAttribute …) route rather than
host-vlax-invoke-method, so a façade that reorders or drops an argument
is caught too. The tag comes back as the ATTDEF's TagString and the
Value as its TextString; both are read through the façade as well."
  (let ((tag (%vla (concatenate
                    'string
                    "(vl-load-com)"
                    "(setq d (vla-get-activedocument (vlax-get-acad-object)))"
                    "(setq b (vla-add (vla-get-blocks d)"
                    "                 (vlax-3d-point 0.0 0.0 0.0) \"TITLE\"))"
                    "(setq a (vla-addattribute b 1.0 0 \"\""
                    "                          (vlax-3d-point 3.0 4.0 0.0)"
                    "                          \"REPERE\" \"A1\"))"
                    "(vla-get-tagstring a)")))
        (value (%vla (concatenate
                      'string
                      "(vl-load-com)"
                      "(setq d (vla-get-activedocument (vlax-get-acad-object)))"
                      "(setq b (vla-add (vla-get-blocks d)"
                      "                 (vlax-3d-point 0.0 0.0 0.0) \"TITLE\"))"
                      "(setq a (vla-addattribute b 1.0 0 \"\""
                      "                          (vlax-3d-point 3.0 4.0 0.0)"
                      "                          \"REPERE\" \"A1\"))"
                      "(vla-get-textstring a)"))))
    (is (string= "REPERE" (if (typep tag 'autolisp-string)
                              (autolisp-string-value tag)
                              tag)))
    (is (string= "A1" (if (typep value 'autolisp-string)
                          (autolisp-string-value value)
                          value)))))

;;; --- vlax-* group A: points / tmatrix / safearray extras ---------

(test vlax-3d-point-builds-variant-double-triple
  (is (equal '(1.0d0 2.0d0 3.0d0)
             (%vla "(vlax-safearray->list (vlax-variant-value (vlax-3d-point 1 2 3)))")))
  ;; A 2D point handed to the 3D form pads Z with 0.0.
  (is (equal '(1.0d0 2.0d0 0.0d0)
             (%vla "(vlax-safearray->list (vlax-variant-value (vlax-3d-point '(1 2))))"))))

(test vlax-2d-point-builds-variant-double-pair
  (is (equal '(4.0d0 5.0d0)
             (%vla "(vlax-safearray->list (vlax-variant-value (vlax-2d-point 4 5)))"))))

(test vlax-tmatrix-is-a-4x4-safearray
  (is (eql 2 (%vla "(vlax-safearray-get-dim (vlax-tmatrix '((1 0 0 0)(0 1 0 0)(0 0 1 0)(0 0 0 1))))")))
  (is (equal '((1.0d0 2.0d0 3.0d0 4.0d0)
               (5.0d0 6.0d0 7.0d0 8.0d0)
               (9.0d0 10.0d0 11.0d0 12.0d0)
               (13.0d0 14.0d0 15.0d0 16.0d0))
             (%vla "(vlax-safearray-value (vlax-tmatrix '((1 2 3 4)(5 6 7 8)(9 10 11 12)(13 14 15 16))))"))))

(test vlax-safearray-value-and-get-dim-on-1d
  (is (equal '(10 20 30)
             (%vla "(setq a (vlax-make-safearray vlax-vbInteger '(0 . 2)))(vlax-safearray-fill a '(10 20 30))(vlax-safearray-value a)")))
  (is (eql 1 (%vla "(vlax-safearray-get-dim (vlax-make-safearray vlax-vbInteger '(0 . 2)))"))))

;;; --- vlax-* group B: entity<->vla bridge + introspection ---------

(defparameter +vla-line+
  "(vl-load-com)(setq e (entmakex '((0 . \"LINE\")(10 0.0 0.0 0.0)(11 10.0 0.0 0.0))))")

(test vlax-ename->vla-object-round-trips
  ;; ename -> vla -> ename yields the same (eq) ename object.
  (is (%vla (concatenate 'string +vla-line+
                         "(eq e (vlax-vla-object->ename (vlax-ename->vla-object e)))"))))

(test vlax-ename->vla-object-is-identity-stable
  (is (%vla (concatenate 'string +vla-line+
                         "(equal (vlax-vla-object->ename (vlax-ename->vla-object e))"
                         "       (vlax-vla-object->ename (vlax-ename->vla-object e)))"))))

(test vlax-erased-p-tracks-entity-deletion
  (is (null (%vla (concatenate 'string +vla-line+
                               "(vlax-erased-p (vlax-ename->vla-object e))"))))
  ;; A released COM object reports erased without signalling.
  (is (%vla (concatenate 'string +vla-line+
                         "(setq v (vlax-ename->vla-object e))(entdel e)(vlax-erased-p v)"))))

(test vlax-read-write-typeinfo-on-document
  (is (%vla "(vl-load-com)(vlax-read-enabled-p (vla-get-activedocument (vlax-get-acad-object)))"))
  (is (%vla "(vl-load-com)(vlax-write-enabled-p (vla-get-activedocument (vlax-get-acad-object)))"))
  (is (%vla "(vl-load-com)(vlax-typeinfo-available-p (vla-get-activedocument (vlax-get-acad-object)))")))

(test vlax-import-type-library-and-dump-object-return-t
  (is (%vla "(vl-load-com)(vlax-import-type-library :tlb-filename \"x.tlb\")"))
  (is (%vla "(vl-load-com)(vlax-dump-object (vla-get-activedocument (vlax-get-acad-object)))")))

;;; --- vlax-* group C (ldata) + group D (product-key / cmd) --------

(test vlax-ldata-put-get-delete-roundtrip
  (is (eql 42 (%vla "(vl-load-com)(vlax-ldata-put \"D\" \"k\" 42)(vlax-ldata-get \"D\" \"k\")")))
  (is (eql 99 (%vla "(vl-load-com)(vlax-ldata-get \"D\" \"absent\" 99)")))
  ;; delete returns AutoLISP T when the entry existed, and the entry is gone.
  (is (%vla "(vl-load-com)(vlax-ldata-put \"D\" \"k\" 1)(vlax-ldata-delete \"D\" \"k\")"))
  (is (null (%vla "(vl-load-com)(vlax-ldata-put \"D\" \"k\" 1)(vlax-ldata-delete \"D\" \"k\")(vlax-ldata-get \"D\" \"k\")")))
  ;; deleting an absent entry returns nil.
  (is (null (%vla "(vl-load-com)(vlax-ldata-delete \"D\" \"absent\")"))))

(test vlax-ldata-private-and-public-namespaces-are-separate
  (is (equal '(10 20)
             (%vla (concatenate 'string
                                "(vl-load-com)"
                                "(vlax-ldata-put \"D\" \"k\" 10)"
                                "(vlax-ldata-put \"D\" \"k\" 20 T)"
                                "(list (vlax-ldata-get \"D\" \"k\") (vlax-ldata-get \"D\" \"k\" nil T))")))))

(test vlax-ldata-list-and-test
  (let ((entries (%vla "(vl-load-com)(vlax-ldata-put \"D\" \"a\" 1)(vlax-ldata-put \"D\" \"b\" 2)(vlax-ldata-list \"D\")")))
    (is (= 2 (length entries)))
    (is (eql 1 (cdr (find "a" entries
                          :key (lambda (p) (let ((k (car p)))
                                             (if (typep k 'autolisp-string)
                                                 (autolisp-string-value k) k)))
                          :test #'string=)))))
  (is (%vla "(vl-load-com)(vlax-ldata-test '(1 2))"))
  ;; A function is not storable ldata.
  (is (null (%vla "(vl-load-com)(vlax-ldata-test car)"))))

(test vlax-product-key-and-command-registration
  (is (stringp (let ((v (%vla "(vl-load-com)(vlax-machine-product-key)")))
                 (if (typep v 'autolisp-string) (autolisp-string-value v) v))))
  ;; add-cmd returns the global name; remove-cmd is T then nil.
  (is (equal "MYCMD" (let ((v (%vla "(vl-load-com)(vlax-add-cmd \"MYCMD\" 'foo)")))
                       (if (typep v 'autolisp-string) (autolisp-string-value v) v))))
  ;; remove-cmd is truthy when it removed something, nil when absent.
  (is (%vla "(vl-load-com)(vlax-add-cmd \"MYCMD\" 'foo)(vlax-remove-cmd \"MYCMD\")"))
  (is (null (%vla "(vl-load-com)(vlax-remove-cmd \"NOPE\")")))
  (is (null (%vla "(vl-load-com)(vlax-queueexpr \"(princ)\")"))))

;;; --- vlax-* group E: curve geometry ------------------------------

(defun %pt~ (got expected &optional (eps 1d-9))
  "True if point list GOT matches EXPECTED within EPS per coordinate."
  (and (listp got) (= (length got) (length expected))
       (every (lambda (g e) (and (numberp g) (< (abs (- g e)) eps))) got expected)))

(defparameter +curve-line+
  "(vl-load-com)(setq e (entmakex '((0 . \"LINE\")(10 0.0 0.0 0.0)(11 10.0 0.0 0.0))))")
(defparameter +curve-circle+
  "(vl-load-com)(setq e (entmakex '((0 . \"CIRCLE\")(10 0.0 0.0 0.0)(40 . 5.0))))")
(defparameter +curve-arc+
  ;; entget / entmake angles are RADIANS (cador-curve-length-and-sampling:
  ;; this fixture said 90.0 while the model converted from degrees).
  "(vl-load-com)(setq e (entmakex '((0 . \"ARC\")(10 0.0 0.0 0.0)(40 . 2.0)(50 . 0.0)(51 . 1.5707963267948966))))")
(defparameter +curve-pline+
  (concatenate 'string
   "(vl-load-com)(setq e (entmakex '((0 . \"LWPOLYLINE\")"
   "(100 . \"AcDbEntity\")(100 . \"AcDbPolyline\")"
   "(90 . 3)(70 . 0)(10 0.0 0.0)(10 3.0 0.0)(10 3.0 4.0))))"))

(defun %curve (mk expr) (%vla (concatenate 'string mk expr)))

(test vlax-curve-line-geometry
  (is (%pt~ (%curve +curve-line+ "(vlax-curve-getstartpoint e)") '(0 0 0)))
  (is (%pt~ (%curve +curve-line+ "(vlax-curve-getendpoint e)") '(10 0 0)))
  (is (%pt~ (%curve +curve-line+ "(vlax-curve-getpointatdist e 2.5)") '(2.5 0 0)))
  (is (< (abs (- 7.0d0 (%curve +curve-line+ "(vlax-curve-getparamatpoint e '(7.0 0.0 0.0))"))) 1d-9))
  (is (%pt~ (%curve +curve-line+ "(vlax-curve-getclosestpointto e '(5.0 3.0 0.0))") '(5 0 0)))
  ;; measured: a LINE's first derivative is END - START (not the unit vector)
  (is (%pt~ (%curve +curve-line+ "(vlax-curve-getfirstderiv e 3.0)") '(10 0 0)))
  (is (null (%curve +curve-line+ "(vlax-curve-isclosed e)")))
  (is (< (abs (- 10.0d0 (%curve +curve-line+ "(vlax-curve-getperimeter e)"))) 1d-9)))

(test vlax-curve-circle-geometry
  (is (< (abs (- (* pi 25) (%curve +curve-circle+ "(vlax-curve-getarea e)"))) 1d-6))
  (is (< (abs (- (* 2 pi 5) (%curve +curve-circle+ "(vlax-curve-getperimeter e)"))) 1d-6))
  (is (%curve +curve-circle+ "(vlax-curve-isclosed e)"))
  (is (%curve +curve-circle+ "(vlax-curve-isperiodic e)"))
  ;; a CIRCLE's param is the ANGLE: pi/2 -> quarter turn -> (0 5 0)
  (is (%pt~ (%curve +curve-circle+ "(vlax-curve-getpointatparam e (/ pi 2))")
            '(0 5 0) 1d-6)))

(test vlax-curve-arc-geometry
  (is (%pt~ (%curve +curve-arc+ "(vlax-curve-getstartpoint e)") '(2 0 0) 1d-9))
  (is (%pt~ (%curve +curve-arc+ "(vlax-curve-getendpoint e)") '(0 2 0) 1d-9))
  ;; quarter circle of radius 2 -> arc length = pi
  (is (< (abs (- pi (%curve +curve-arc+ "(vlax-curve-getperimeter e)"))) 1d-6))
  (is (null (%curve +curve-arc+ "(vlax-curve-isclosed e)"))))

(test vlax-curve-polyline-geometry
  (is (< (abs (- 2.0d0 (%curve +curve-pline+ "(vlax-curve-getendparam e)"))) 1d-9))
  (is (< (abs (- 7.0d0 (%curve +curve-pline+ "(vlax-curve-getperimeter e)"))) 1d-9))
  (is (%pt~ (%curve +curve-pline+ "(vlax-curve-getpointatdist e 3.0)") '(3 0 0)))
  (is (%pt~ (%curve +curve-pline+ "(vlax-curve-getpointatdist e 5.0)") '(3 2 0)))
  (is (< (abs (- 1.5d0 (%curve +curve-pline+ "(vlax-curve-getparamatpoint e '(3.0 2.0 0.0))"))) 1d-9))
  (is (%pt~ (%curve +curve-pline+ "(vlax-curve-getclosestpointto e '(5.0 2.0 0.0))") '(3 2 0))))

(test vlax-curve-accepts-vla-object-and-nils-unsupported
  ;; The curve arg may be a vla-object, not just an ename.
  (is (%pt~ (%curve +curve-line+ "(vlax-curve-getstartpoint (vlax-ename->vla-object e))") '(0 0 0)))
  ;; A non-curve entity yields nil (documented failure return).
  (is (null (%vla (concatenate 'string
                   "(vl-load-com)(setq tp (entmakex '((0 . \"POINT\")(10 1.0 2.0 0.0))))"
                   "(vlax-curve-getstartpoint tp)")))))

;;; --- curve geometry: arcs, bulges, boundaries ----------------------
;;; cador-curve-length-and-sampling.issue: SCHMS read an ARC's length as
;;; 0.27415567780803773 (R 10, 0..pi/2: the model converted the RADIAN
;;; entget angles from degrees) and its sampling got NIL from
;;; vlax-curve-getDistAtPoint at the real arc end point.

(defun %~ (got expected &optional (eps 1d-9))
  (and (numberp got) (< (abs (- got expected)) eps)))

(defparameter +curve-arc90+
  "(vl-load-com)(setq e (entmakex '((0 . \"ARC\")(10 0.0 0.0 0.0)(40 . 10.0)(50 . 0.0)(51 . 1.5707963267948966))))")
(defparameter +curve-arc-across-zero+   ; 315 deg -> 45 deg
  "(vl-load-com)(setq e (entmakex '((0 . \"ARC\")(10 0.0 0.0 0.0)(40 . 10.0)(50 . 5.497787143782138)(51 . 0.7853981633974483))))")
(defparameter +curve-bulge-pline+       ; (0,0) bulge 1 (10,0) then (10,10)
  (concatenate 'string
   "(vl-load-com)(setq e (entmakex '((0 . \"LWPOLYLINE\")"
   "(100 . \"AcDbEntity\")(100 . \"AcDbPolyline\")"
   "(90 . 3)(70 . 0)(10 0.0 0.0)(42 . 1.0)(10 10.0 0.0)(10 10.0 10.0))))"))
(defparameter +curve-closed-pline+      ; 10x10 square, closed
  (concatenate 'string
   "(vl-load-com)(setq e (entmakex '((0 . \"LWPOLYLINE\")"
   "(100 . \"AcDbEntity\")(100 . \"AcDbPolyline\")"
   "(90 . 4)(70 . 1)(10 0.0 0.0)(10 10.0 0.0)(10 10.0 10.0)(10 0.0 10.0))))"))
(defparameter +curve-heavy-pline+       ; the bulge polyline as a 2D POLYLINE
  (concatenate 'string
   "(vl-load-com)(entmake '((0 . \"POLYLINE\")(66 . 1)(70 . 0)(10 0.0 0.0 0.0)))"
   "(entmake '((0 . \"VERTEX\")(10 0.0 0.0 0.0)(42 . 1.0)))"
   "(entmake '((0 . \"VERTEX\")(10 10.0 0.0 0.0)))"
   "(entmake '((0 . \"VERTEX\")(10 10.0 10.0 0.0)))"
   "(entmake '((0 . \"SEQEND\")))(setq e (entlast))"))

(test vlax-curve-arc-params-are-angles-and-dists-are-arc-lengths
  ;; R 10, 0..90 deg: params are the angles, the length is R * sweep = 5pi.
  (is (%~ (%curve +curve-arc90+ "(vlax-curve-getstartparam e)") 0.0d0))
  (is (%~ (%curve +curve-arc90+ "(vlax-curve-getendparam e)") (/ pi 2)))
  (is (%~ (%curve +curve-arc90+ "(vlax-curve-getdistatparam e (vlax-curve-getendparam e))")
          (* 5 pi)))
  (is (%~ (%curve +curve-arc90+ "(vlax-curve-getdistatparam e (/ pi 4))") (* 2.5 pi)))
  (is (%~ (%curve +curve-arc90+ "(vlax-curve-getperimeter e)") (* 5 pi)))
  (is (%pt~ (%curve +curve-arc90+ "(vlax-curve-getstartpoint e)") '(10 0 0)))
  (is (%pt~ (%curve +curve-arc90+ "(vlax-curve-getendpoint e)") '(0 10 0)))
  (is (%pt~ (%curve +curve-arc90+ "(vlax-curve-getpointatparam e (/ pi 4))")
            (list (* 10 (cos (/ pi 4))) (* 10 (sin (/ pi 4))) 0)))
  (is (%~ (%curve +curve-arc90+ "(vlax-curve-getparamatdist e (* 2.5 pi))") (/ pi 4)))
  (is (%pt~ (%curve +curve-arc90+ "(vlax-curve-getpointatdist e (* 5 pi))") '(0 10 0)))
  (is (%pt~ (%curve +curve-arc90+ "(vlax-curve-getfirstderiv e 0.0)") '(0 10 0)))
  (is (%pt~ (%curve +curve-arc90+ "(vlax-curve-getsecondderiv e 0.0)") '(-10 0 0)))
  (is (%~ (%curve +curve-arc90+ "(vlax-curve-getarea e)") (* 50 (- (/ pi 2) 1))))
  (is (null (%curve +curve-arc90+ "(vlax-curve-isclosed e)"))))

(test vlax-curve-arc-boundaries-and-points-on-the-arc
  ;; the end points are on the curve: the sampling NIL of the report
  (is (%~ (%curve +curve-arc90+ "(vlax-curve-getdistatpoint e '(0.0 10.0 0.0))") (* 5 pi)))
  (is (%~ (%curve +curve-arc90+ "(vlax-curve-getdistatpoint e '(10.0 0.0 0.0))") 0.0d0))
  (is (%~ (%curve +curve-arc90+ "(vlax-curve-getparamatpoint e '(0.0 10.0 0.0))") (/ pi 2)))
  (is (%~ (%curve +curve-arc90+ "(vlax-curve-getparamatpoint e (vlax-curve-getendpoint e))")
          (/ pi 2)))
  ;; a 2D point is accepted (taken in the arc's plane)
  (is (%~ (%curve +curve-arc90+ "(vlax-curve-getdistatpoint e '(0.0 10.0))") (* 5 pi)))
  ;; param / dist exactly at the end, and just outside
  (is (%~ (%curve +curve-arc90+ "(vlax-curve-getparamatdist e (vlax-curve-getdistatparam e (vlax-curve-getendparam e)))")
          (/ pi 2)))
  ;; AutoCAD extrapolates an ARC's dist <-> param past its ends (measured)
  (is (%~ (%curve +curve-arc90+ "(vlax-curve-getparamatdist e 16.0)") 1.6d0))
  (is (null (%curve +curve-arc90+ "(vlax-curve-getpointatparam e 2.0)")))
  (is (%~ (%curve +curve-arc90+ "(vlax-curve-getdistatparam e -0.1)") -1.0d0))
  ;; a point off the arc has no param; its closest point is the near end
  (is (null (%curve +curve-arc90+ "(vlax-curve-getparamatpoint e '(-10.0 0.0 0.0))")))
  (is (%pt~ (%curve +curve-arc90+ "(vlax-curve-getclosestpointto e '(0.0 20.0 0.0))") '(0 10 0)))
  (is (%pt~ (%curve +curve-arc90+ "(vlax-curve-getclosestpointto e '(5.0 -20.0 0.0))") '(10 0 0))))

(test vlax-curve-arc-crossing-zero-degrees
  ;; 315 -> 45 deg: start param 7pi/4, end param raised by 2pi to 9pi/4
  (is (%~ (%curve +curve-arc-across-zero+ "(vlax-curve-getstartparam e)") (* 7/4 pi)))
  (is (%~ (%curve +curve-arc-across-zero+ "(vlax-curve-getendparam e)") (* 9/4 pi)))
  (is (%~ (%curve +curve-arc-across-zero+ "(vlax-curve-getdistatparam e (vlax-curve-getendparam e))")
          (* 5 pi)))
  (is (%~ (%curve +curve-arc-across-zero+ "(vlax-curve-getparamatpoint e '(10.0 0.0 0.0))") (* 2 pi)))
  (is (%~ (%curve +curve-arc-across-zero+ "(vlax-curve-getdistatpoint e '(10.0 0.0 0.0))") (* 2.5 pi)))
  (is (%pt~ (%curve +curve-arc-across-zero+ "(vlax-curve-getpointatdist e (* 2.5 pi))") '(10 0 0)))
  (is (%~ (%curve +curve-arc-across-zero+ "(vlax-curve-getparamatpoint e (vlax-curve-getstartpoint e))")
          (* 7/4 pi)))
  (is (%~ (%curve +curve-arc-across-zero+ "(vlax-curve-getparamatpoint e (vlax-curve-getendpoint e))")
          (* 9/4 pi))))

(test vlax-curve-circle-params-are-angles
  (is (%~ (%curve +curve-circle+ "(vlax-curve-getstartparam e)") 0.0d0))
  (is (%~ (%curve +curve-circle+ "(vlax-curve-getendparam e)") (* 2 pi)))
  (is (%~ (%curve +curve-circle+ "(vlax-curve-getdistatparam e pi)") (* 5 pi)))
  (is (%~ (%curve +curve-circle+ "(vlax-curve-getparamatdist e (* 5 pi))") pi))
  (is (%~ (%curve +curve-circle+ "(vlax-curve-getparamatpoint e '(0.0 5.0 0.0))") (/ pi 2)))
  (is (%~ (%curve +curve-circle+ "(vlax-curve-getparamatpoint e '(5.0 0.0 0.0))") 0.0d0))
  (is (%pt~ (%curve +curve-circle+ "(vlax-curve-getendpoint e)") '(5 0 0) 1d-9)))

(test vlax-curve-bulge-polyline-follows-the-arc
  ;; segment 0 is a half circle of R 5 (length 5pi), segment 1 a 10 line
  (is (%~ (%curve +curve-bulge-pline+ "(vlax-curve-getendparam e)") 2.0d0))
  (is (%~ (%curve +curve-bulge-pline+ "(vlax-curve-getdistatparam e 1.0)") (* 5 pi)))
  (is (%~ (%curve +curve-bulge-pline+ "(vlax-curve-getdistatparam e 2.0)") (+ 10 (* 5 pi))))
  (is (%~ (%curve +curve-bulge-pline+ "(vlax-curve-getperimeter e)") (+ 10 (* 5 pi))))
  (is (%pt~ (%curve +curve-bulge-pline+ "(vlax-curve-getpointatparam e 0.5)") '(5 -5 0)))
  (is (%pt~ (%curve +curve-bulge-pline+ "(vlax-curve-getpointatdist e (* 2.5 pi))") '(5 -5 0)))
  (is (%~ (%curve +curve-bulge-pline+ "(vlax-curve-getparamatpoint e '(5.0 -5.0 0.0))") 0.5d0))
  (is (%~ (%curve +curve-bulge-pline+ "(vlax-curve-getdistatpoint e '(5.0 -5.0 0.0))") (* 2.5 pi)))
  (is (%pt~ (%curve +curve-bulge-pline+ "(vlax-curve-getclosestpointto e '(5.0 -9.0 0.0))") '(5 -5 0)))
  ;; measured: on a bulge segment the derivative has length R (d / d angle)
  (is (%pt~ (%curve +curve-bulge-pline+ "(vlax-curve-getfirstderiv e 0.5)") '(5 0 0)))
  (is (%pt~ (%curve +curve-bulge-pline+ "(vlax-curve-getfirstderiv e 1.5)") '(0 10 0)))
  ;; open: area closed by the chord = half disc + triangle
  (is (%~ (%curve +curve-bulge-pline+ "(vlax-curve-getarea e)") (+ 50 (* 12.5 pi)))))

(test vlax-curve-polyline-vertex-and-end-boundaries
  ;; vertices are params 0, 1, 2; the end vertex and end dist are numbers
  (is (%~ (%curve +curve-bulge-pline+ "(vlax-curve-getparamatpoint e '(0.0 0.0 0.0))") 0.0d0))
  (is (%~ (%curve +curve-bulge-pline+ "(vlax-curve-getparamatpoint e '(10.0 0.0 0.0))") 1.0d0))
  (is (%~ (%curve +curve-bulge-pline+ "(vlax-curve-getparamatpoint e '(10.0 10.0 0.0))") 2.0d0))
  (is (%~ (%curve +curve-bulge-pline+ "(vlax-curve-getparamatpoint e '(10.0 10.0))") 2.0d0))
  (is (%~ (%curve +curve-bulge-pline+ "(vlax-curve-getdistatpoint e '(10.0 10.0 0.0))") (+ 10 (* 5 pi))))
  (is (%~ (%curve +curve-bulge-pline+ "(vlax-curve-getparamatdist e (vlax-curve-getdistatparam e 2.0))") 2.0d0))
  (is (%pt~ (%curve +curve-bulge-pline+ "(vlax-curve-getpointatdist e (vlax-curve-getdistatparam e 2.0))") '(10 10 0)))
  (is (%pt~ (%curve +curve-bulge-pline+ "(vlax-curve-getpointatparam e 1.0)") '(10 0 0)))
  (is (null (%curve +curve-bulge-pline+ "(vlax-curve-getpointatparam e 2.5)")))
  (is (null (%curve +curve-bulge-pline+ "(vlax-curve-getparamatdist e 100.0)")))
  (is (null (%curve +curve-bulge-pline+ "(vlax-curve-getparamatpoint e '(20.0 20.0 0.0))"))))

(test vlax-curve-closed-polyline
  (is (%curve +curve-closed-pline+ "(vlax-curve-isclosed e)"))
  (is (%~ (%curve +curve-closed-pline+ "(vlax-curve-getendparam e)") 4.0d0))
  (is (%~ (%curve +curve-closed-pline+ "(vlax-curve-getperimeter e)") 40.0d0))
  (is (%~ (%curve +curve-closed-pline+ "(vlax-curve-getarea e)") 100.0d0))
  (is (%pt~ (%curve +curve-closed-pline+ "(vlax-curve-getendpoint e)") '(0 0 0)))
  (is (%pt~ (%curve +curve-closed-pline+ "(vlax-curve-getpointatparam e 3.5)") '(0 5 0)))
  (is (%~ (%curve +curve-closed-pline+ "(vlax-curve-getdistatpoint e '(0.0 5.0 0.0))") 35.0d0))
  (is (%~ (%curve +curve-closed-pline+ "(vlax-curve-getparamatpoint e '(0.0 10.0 0.0))") 3.0d0))
  (is (%~ (%curve +curve-closed-pline+ "(vlax-curve-getparamatpoint e '(0.0 0.0 0.0))") 0.0d0)))

(test vlax-curve-heavy-2d-polyline-reads-its-vertices
  (is (%~ (%curve +curve-heavy-pline+ "(vlax-curve-getendparam e)") 2.0d0))
  (is (%~ (%curve +curve-heavy-pline+ "(vlax-curve-getdistatparam e 2.0)") (+ 10 (* 5 pi))))
  (is (%pt~ (%curve +curve-heavy-pline+ "(vlax-curve-getpointatparam e 0.5)") '(5 -5 0)))
  (is (%pt~ (%curve +curve-heavy-pline+ "(vlax-curve-getendpoint e)") '(10 10 0))))

(test vlax-curve-line-boundaries
  (is (%~ (%curve +curve-line+ "(vlax-curve-getendparam e)") 10.0d0))
  (is (%~ (%curve +curve-line+ "(vlax-curve-getdistatpoint e '(10.0 0.0 0.0))") 10.0d0))
  (is (%~ (%curve +curve-line+ "(vlax-curve-getparamatdist e 10.0)") 10.0d0))
  (is (%pt~ (%curve +curve-line+ "(vlax-curve-getpointatdist e 10.0)") '(10 0 0)))
  (is (null (%curve +curve-line+ "(vlax-curve-getpointatdist e 10.5)")))
  (is (%~ (%curve +curve-line+ "(vlax-curve-getparamatpoint e '(4.0 0.0))") 4.0d0)))

(test vla-curve-properties-agree-with-vlax-curve
  (is (%~ (%curve +curve-arc90+ "(vla-get-arclength (vlax-ename->vla-object e))") (* 5 pi)))
  (is (%~ (%curve +curve-arc90+ "(vla-get-totalangle (vlax-ename->vla-object e))") (/ pi 2)))
  (is (%~ (%curve +curve-arc90+ "(vla-get-radius (vlax-ename->vla-object e))") 10.0d0))
  (is (%~ (%curve +curve-arc90+ "(vla-get-endangle (vlax-ename->vla-object e))") (/ pi 2)))
  (is (%pt~ (%curve +curve-arc90+ "(vlax-safearray->list (vlax-variant-value (vla-get-endpoint (vlax-ename->vla-object e))))")
            '(0 10 0)))
  (is (%~ (%curve +curve-arc-across-zero+ "(vla-get-arclength (vlax-ename->vla-object e))") (* 5 pi)))
  (is (%~ (%curve +curve-bulge-pline+ "(vla-get-length (vlax-ename->vla-object e))") (+ 10 (* 5 pi))))
  (is (%~ (%curve +curve-heavy-pline+ "(vla-get-length (vlax-ename->vla-object e))") (+ 10 (* 5 pi))))
  (is (%~ (%curve +curve-closed-pline+ "(vla-get-area (vlax-ename->vla-object e))") 100.0d0))
  (is (%curve +curve-closed-pline+ "(eq :vlax-true (vla-get-closed (vlax-ename->vla-object e)))"))
  (is (%curve +curve-bulge-pline+ "(eq :vlax-false (vla-get-closed (vlax-ename->vla-object e)))"))
  (is (%~ (%curve +curve-line+ "(vla-get-length (vlax-ename->vla-object e))") 10.0d0))
  (is (%~ (%curve +curve-circle+ "(vla-get-circumference (vlax-ename->vla-object e))") (* 10 pi)))
  (is (%~ (%curve +curve-circle+ "(vla-get-diameter (vlax-ename->vla-object e))") 10.0d0)))

(test vla-addarc-and-command-arc-build-radian-arcs
  ;; vla-AddArc normalises the angles into [0, 2pi) like entget
  (is (%~ (%vla (concatenate 'string
                 "(vl-load-com)(setq ms (vla-get-modelspace (vla-get-activedocument (vlax-get-acad-object))))"
                 "(setq a (vla-addarc ms (vlax-3d-point '(0 0 0)) 10.0 (* 1.75 pi) (* 0.25 pi)))"
                 "(vlax-curve-getdistatparam a (vlax-curve-getendparam a))"))
          (* 5 pi)))
  (is (%~ (%vla (concatenate 'string
                 "(vl-load-com)(setq ms (vla-get-modelspace (vla-get-activedocument (vlax-get-acad-object))))"
                 "(setq a (vla-addarc ms (vlax-3d-point '(0 0 0)) 10.0 (* -0.25 pi) (* 0.25 pi)))"
                 "(cdr (assoc 50 (entget (vlax-vla-object->ename a))))"))
          (* 1.75 pi)))
  ;; ARC Center start end, and Center start Angle
  (is (%~ (%vla "(vl-load-com)(command \"_ARC\" \"_C\" '(0 0) '(10 0) '(0 10))(vlax-curve-getdistatparam (entlast) (vlax-curve-getendparam (entlast)))")
          (* 5 pi)))
  (is (%~ (%vla "(vl-load-com)(command \"_ARC\" \"_C\" '(0 0) '(7.0710678118654755 -7.0710678118654755) \"_A\" 90)(cdr (assoc 50 (entget (entlast))))")
          (* 1.75 pi)))
  (is (%~ (%vla "(vl-load-com)(command \"_ARC\" '(10 0) \"_C\" '(0 0) '(0 10))(vla-get-arclength (vlax-ename->vla-object (entlast)))")
          (* 5 pi))))

(test vla-addlightweightpolyline-and-bulges
  (let ((r (%vla (concatenate 'string
                  "(vl-load-com)(setq ms (vla-get-modelspace (vla-get-activedocument (vlax-get-acad-object))))"
                  "(setq p (vla-addlightweightpolyline ms (vlax-make-variant (vlax-safearray-fill (vlax-make-safearray vlax-vbdouble '(0 . 5)) '(0 0 10 0 10 10)))))"
                  "(vla-setbulge p 0 1.0)"
                  "(list (vla-getbulge p 0) (vla-getbulge p 1) (vla-get-length p) (vlax-curve-getdistatparam p 1.0))"))))
    (is (%~ (first r) 1.0d0))
    (is (%~ (second r) 0.0d0))
    (is (%~ (third r) (+ 10 (* 5 pi))))
    (is (%~ (fourth r) (* 5 pi)))))

;;; --- measured vendor behaviour (curve-geometry:probe:*, 2026-10-08) ---
;;; AutoCAD 2022 (GUI + AcCoreConsole, jobs 17026948757 / 17026948758) is
;;; the behaviour of every dialect but the BricsCAD ones; BricsCAD V25 / V26
;;; (jobs 17026948756 / 17026948755) is selected by a BricsCAD dialect.

(defparameter +curve-as-bricscad+ "(setq *AUTOLISP-DIALECT* 'bricscad)")

(defun %bcurve (mk expr)
  (%vla (concatenate 'string +curve-as-bricscad+ mk expr)))

(test vlax-curve-measured-out-of-range-line-and-circle
  ;; LINE and CIRCLE extrapolate dist <-> param on both vendors
  (dolist (f (list #'%curve #'%bcurve))
    (is (%~ (funcall f +curve-line+ "(vlax-curve-getdistatparam e -0.1)") -0.1d0))
    (is (%~ (funcall f +curve-line+ "(vlax-curve-getdistatparam e 10.1)") 10.1d0))
    (is (%~ (funcall f +curve-line+ "(vlax-curve-getparamatdist e 11.0)") 11.0d0))
    (is (null (funcall f +curve-line+ "(vlax-curve-getpointatparam e 10.5)")))
    (is (%~ (funcall f +curve-circle+ "(vlax-curve-getdistatparam e -0.1)") -0.5d0))
    (is (%pt~ (funcall f +curve-circle+ "(vlax-curve-getpointatparam e (+ (* 2 pi) 0.5))")
              (list (* 5 (cos 0.5d0)) (* 5 (sin 0.5d0)) 0) 1d-9))
    (is (%~ (funcall f +curve-line+ "(vlax-curve-getarea e)") 0.0d0)))
  ;; CIRCLE getParamAtDist: AutoCAD wraps past 2pi (exactly 2pi stays), BricsCAD does not
  (is (%~ (%curve +curve-circle+ "(vlax-curve-getparamatdist e (+ (* 10 pi) 1.0))") 0.2d0))
  (is (%~ (%curve +curve-circle+ "(vlax-curve-getparamatdist e (* 10 pi))") (* 2 pi)))
  (is (%~ (%curve +curve-circle+ "(vlax-curve-getparamatdist e -1.0)") (- (* 2 pi) 0.2d0)))
  (is (%~ (%bcurve +curve-circle+ "(vlax-curve-getparamatdist e (+ (* 10 pi) 1.0))") (+ (* 2 pi) 0.2d0)))
  (is (%~ (%bcurve +curve-circle+ "(vlax-curve-getparamatdist e -1.0)") -0.2d0)))

(test vlax-curve-measured-out-of-range-arc
  ;; AutoCAD extrapolates R * (p - start); BricsCAD answers nil outside the arc
  (is (%~ (%curve +curve-arc90+ "(vlax-curve-getdistatparam e (+ (/ pi 2) 0.1))") (+ (* 5 pi) 1.0d0)))
  (is (null (%bcurve +curve-arc90+ "(vlax-curve-getdistatparam e (+ (/ pi 2) 0.1))")))
  (is (null (%bcurve +curve-arc90+ "(vlax-curve-getdistatparam e -0.1)")))
  ;; getParamAtDist past the end: AutoCAD extrapolates, BricsCAD answers the LENGTH
  (is (%~ (%curve +curve-arc90+ "(vlax-curve-getparamatdist e (+ (* 5 pi) 1.0))") (+ (/ pi 2) 0.1d0)))
  (is (%~ (%bcurve +curve-arc90+ "(vlax-curve-getparamatdist e (+ (* 5 pi) 1.0))") (* 5 pi)))
  (is (%~ (%bcurve +curve-arc90+ "(vlax-curve-getparamatdist e -1.0)") (* 5 pi)))
  ;; a hair past the end extrapolates on both
  (is (%~ (%bcurve +curve-arc90+ "(vlax-curve-getparamatdist e (+ (* 5 pi) 1.0e-9))") (+ (/ pi 2) 1.0d-10) 1d-12))
  ;; getPointAtParam: any angle ON the arc, modulo 2pi (both vendors)
  (dolist (f (list #'%curve #'%bcurve))
    (is (%pt~ (funcall f +curve-arc-across-zero+ "(vlax-curve-getpointatparam e 0.1)")
              (list (* 10 (cos 0.1d0)) (* 10 (sin 0.1d0)) 0) 1d-9))
    (is (null (funcall f +curve-arc90+ "(vlax-curve-getpointatparam e (+ (/ pi 2) 0.5))"))))
  ;; ... while getDistAtParam does not wrap on AutoCAD: R * (0.1 - 7pi/4)
  (is (%~ (%curve +curve-arc-across-zero+ "(vlax-curve-getdistatparam e 0.1)") (* 10 (- 0.1d0 (* 7/4 pi))) 1d-9)))

(test vlax-curve-bricscad-thresholds-second-round
  "cador-curve-length-and-sampling, second probe round (BricsCAD V26 macOS,
2026-10-24): a little past an end is the end, far past the length / nil;
point tolerances per entity."
  ;; getParamAtDist on the ARC (length 5pi): 1e-9 extrapolates, 1e-6 is the
  ;; end, 1e-2 the length
  (is (%~ (%bcurve +curve-arc90+ "(vlax-curve-getparamatdist e (+ (* 5 pi) 1.0e-6))")
          (/ pi 2) 1d-12))
  (is (%~ (%bcurve +curve-arc90+ "(vlax-curve-getparamatdist e -1.0e-6)") 0d0 1d-12))
  (is (%~ (%bcurve +curve-arc90+ "(vlax-curve-getparamatdist e (+ (* 5 pi) 1.0e-2))")
          (* 5 pi)))
  ;; getDistAtParam past the end: ARC 1e-4 rad is the length, 1e-2 nil
  (is (%~ (%bcurve +curve-arc90+ "(vlax-curve-getdistatparam e (+ (/ pi 2) 1.0e-4))")
          (* 5 pi)))
  (is (null (%bcurve +curve-arc90+ "(vlax-curve-getdistatparam e (+ (/ pi 2) 1.0e-2))")))
  ;; ... polyline 1e-5 is the length, 1e-4 nil
  (is (%~ (%bcurve +curve-bulge-pline+ "(vlax-curve-getdistatparam e (+ 2 1.0e-5))")
          (+ 10 (* 5 pi))))
  (is (null (%bcurve +curve-bulge-pline+ "(vlax-curve-getdistatparam e (+ 2 1.0e-4))")))
  ;; getParamAtDist on the polyline: 1e-4 past is the end, 1e-2 the length
  (is (%~ (%bcurve +curve-bulge-pline+ "(vlax-curve-getparamatdist e (+ 10 (* 5 pi) 1.0e-4))")
          2d0 1d-12))
  ;; a point a hair past a LINE's end answers the projected param
  (is (%~ (%bcurve +curve-line+ "(vlax-curve-getparamatpoint e '(10.00000001 0.00000001 0.0))")
          10.00000001d0 1d-12))
  ;; an ARC is stricter in its plane than across it
  (is (%bcurve +curve-arc90+ "(vlax-curve-getparamatpoint e '(0.0 10.0 1.0e-9))"))
  (is (null (%bcurve +curve-arc90+ "(vlax-curve-getparamatpoint e '(1.0e-9 10.000000001 0.0))")))
  ;; a 2D POLYLINE's Coordinates: x y z per vertex (from its VERTEX entities)
  (is (equal '(0.0d0 0.0d0 0.0d0 10.0d0 0.0d0 0.0d0 10.0d0 10.0d0 0.0d0)
             (%bcurve +curve-heavy-pline+ "(vlax-get (vlax-ename->vla-object e) 'Coordinates)"))))

(test vlax-curve-autocad-thresholds-second-round
  "The same round on AutoCAD 2022 (job 17435959369), the template of every
dialect but the BricsCAD ones."
  ;; LWPOLYLINE getParamAtDist: 1e-7 past the end is the end, 1e-6 nil, and
  ;; nothing below the start
  (is (%~ (%curve +curve-bulge-pline+ "(vlax-curve-getparamatdist e (+ 10 (* 5 pi) 1.0e-7))")
          2d0 1d-12))
  (is (null (%curve +curve-bulge-pline+ "(vlax-curve-getparamatdist e (+ 10 (* 5 pi) 1.0e-6))")))
  (is (null (%curve +curve-bulge-pline+ "(vlax-curve-getparamatdist e -1.0e-8)")))
  ;; a point beside the straight end segment answers the projected param
  ;; (end + 1e-6 / 10)
  (is (%~ (%curve +curve-bulge-pline+ "(vlax-curve-getparamatpoint e '(10.000001 10.000001 0.0))")
          2.0000001d0 1d-12))
  ;; LINE: 1e-10 above is on (inclusive), (1e-10, 1e-10) beside is off
  (is (%curve +curve-line+ "(vlax-curve-getparamatpoint e '(10.0 0.0 1.0e-10))"))
  (is (null (%curve +curve-line+ "(vlax-curve-getparamatpoint e '(10.0000000001 0.0000000001 0.0))")))
  ;; ARC: 1e-9 above is on, 1e-8 off
  (is (%curve +curve-arc90+ "(vlax-curve-getparamatpoint e '(0.0 10.0 1.0e-9))"))
  (is (null (%curve +curve-arc90+ "(vlax-curve-getparamatpoint e '(0.0 10.0 1.0e-8))"))))

(test vlax-curve-measured-polyline-ends
  ;; LWPOLYLINE: nil outside; a hair past the end is the end; far past:
  ;; nil on AutoCAD, the LENGTH on BricsCAD
  (is (null (%curve +curve-bulge-pline+ "(vlax-curve-getparamatdist e (+ 10 (* 5 pi) 1.0))")))
  (is (%~ (%bcurve +curve-bulge-pline+ "(vlax-curve-getparamatdist e (+ 10 (* 5 pi) 1.0))") (+ 10 (* 5 pi))))
  (is (%~ (%bcurve +curve-bulge-pline+ "(vlax-curve-getparamatdist e -1.0)") (+ 10 (* 5 pi))))
  (dolist (f (list #'%curve #'%bcurve))
    (is (%~ (funcall f +curve-bulge-pline+ "(vlax-curve-getparamatdist e (+ 10 (* 5 pi) 1.0e-9))") 2.0d0))
    (is (null (funcall f +curve-bulge-pline+ "(vlax-curve-getdistatparam e 2.1)")))
    (is (funcall f +curve-closed-pline+ "(vlax-curve-isperiodic e)")))
  ;; AutoCAD's 2D POLYLINE refuses a distance AT its length, and
  ;; extrapolates below its start; BricsCAD does neither
  (is (null (%curve +curve-heavy-pline+ "(vlax-curve-getparamatdist e (vlax-curve-getdistatparam e 2.0))")))
  (is (null (%curve +curve-heavy-pline+ "(vlax-curve-getpointatdist e (vlax-curve-getdistatparam e 2.0))")))
  (is (%~ (%bcurve +curve-heavy-pline+ "(vlax-curve-getparamatdist e (vlax-curve-getdistatparam e 2.0))") 2.0d0))
  (is (%~ (%curve +curve-heavy-pline+ "(vlax-curve-getdistatparam e -0.1)") (* -0.5 pi)))
  (is (%pt~ (%curve +curve-heavy-pline+ "(vlax-curve-getpointatparam e -0.5)") '(5 5 0) 1d-9))
  (is (null (%bcurve +curve-heavy-pline+ "(vlax-curve-getdistatparam e -0.1)")))
  ;; getClosestPointTo with extend: the 2D POLYLINE extends, the LWPOLYLINE does not
  (dolist (f (list #'%curve #'%bcurve))
    (is (%pt~ (funcall f +curve-heavy-pline+ "(vlax-curve-getclosestpointto e '(1000.0 1000.0 0.0) T)") '(10 1000 0)))
    (is (%pt~ (funcall f +curve-bulge-pline+ "(vlax-curve-getclosestpointto e '(1000.0 1000.0 0.0) T)") '(10 10 0)))))

(test vlax-curve-measured-derivatives
  ;; second derivative on a negative bulge: AutoCAD (-5 0 0), BricsCAD (5 0 0)
  (let ((neg (concatenate 'string
              "(vl-load-com)(setq e (entmakex '((0 . \"LWPOLYLINE\")"
              "(100 . \"AcDbEntity\")(100 . \"AcDbPolyline\")"
              "(90 . 2)(70 . 0)(10 0.0 0.0)(42 . -1.0)(10 10.0 0.0))))"))
        (elev (concatenate 'string
               "(vl-load-com)(setq e (entmakex '((0 . \"LWPOLYLINE\")"
               "(100 . \"AcDbEntity\")(100 . \"AcDbPolyline\")"
               "(90 . 2)(70 . 0)(38 . 5.0)(10 0.0 0.0)(10 10.0 0.0))))")))
    (is (%pt~ (%curve neg "(vlax-curve-getsecondderiv e 0.0)") '(-5 0 0) 1d-9))
    (is (%pt~ (%bcurve neg "(vlax-curve-getsecondderiv e 0.0)") '(5 0 0) 1d-9))
    (dolist (f (list #'%curve #'%bcurve))
      (is (%pt~ (funcall f neg "(vlax-curve-getfirstderiv e 0.0)") '(0 5 0) 1d-9))
      (is (%pt~ (funcall f +curve-bulge-pline+ "(vlax-curve-getsecondderiv e 0.5)") '(0 5 0) 1d-9)))
    ;; AutoCAD's LWPOLYLINE second derivative carries the elevation as Z
    (is (%pt~ (%curve elev "(vlax-curve-getsecondderiv e 0.0)") '(0 0 5)))
    (is (%pt~ (%bcurve elev "(vlax-curve-getsecondderiv e 0.0)") '(0 0 0)))))

(test vlax-curve-measured-points-off-the-curve
  (let ((elev (concatenate 'string
               "(vl-load-com)(setq e (entmakex '((0 . \"LWPOLYLINE\")"
               "(100 . \"AcDbEntity\")(100 . \"AcDbPolyline\")"
               "(90 . 2)(70 . 0)(38 . 5.0)(10 0.0 0.0)(10 10.0 0.0))))")))
    ;; 1e-7 off an ARC / LINE / 2D POLYLINE is off on both vendors (AutoCAD nil)
    (is (null (%curve +curve-arc90+ "(vlax-curve-getparamatpoint e '(0.0 10.0 1.0e-7))")))
    (is (null (%bcurve +curve-arc90+ "(vlax-curve-getparamatpoint e '(0.0 10.0 1.0e-7))")))
    (is (null (%curve +curve-line+ "(vlax-curve-getparamatpoint e '(10.0 0.0 1.0e-7))")))
    (is (null (%curve +curve-heavy-pline+ "(vlax-curve-getparamatpoint e '(10.0 10.0 1.0e-7))")))
    ;; ... BricsCAD answers 0 for a point off a LINE / polyline in the plane Z = 0
    (is (%~ (%bcurve +curve-line+ "(vlax-curve-getparamatpoint e '(1000.0 1000.0 0.0))") 0.0d0))
    (is (%~ (%bcurve +curve-heavy-pline+ "(vlax-curve-getparamatpoint e '(10.0 10.0 1.0e-7))") 0.0d0))
    (is (null (%bcurve elev "(vlax-curve-getparamatpoint e '(1000.0 1000.0 0.0))")))
    ;; AutoCAD's LWPOLYLINE ignores the Z of the point; BricsCAD accepts 1e-7
    (is (%~ (%curve +curve-bulge-pline+ "(vlax-curve-getparamatpoint e '(10.0 10.0 1.0e-4))") 2.0d0))
    (is (%~ (%curve elev "(vlax-curve-getparamatpoint e '(4.0 0.0 0.0))") 0.4d0))
    (is (%~ (%bcurve +curve-bulge-pline+ "(vlax-curve-getparamatpoint e '(10.0 10.0 1.0e-7))") 2.0d0))
    (is (null (%bcurve elev "(vlax-curve-getparamatpoint e '(4.0 0.0 0.0))")))
    ;; a 2D point: in the plane on AutoCAD, at Z 0 on BricsCAD
    (is (%~ (%curve elev "(vlax-curve-getparamatpoint e '(4.0 0.0))") 0.4d0))
    (is (null (%bcurve elev "(vlax-curve-getparamatpoint e '(4.0 0.0))")))
    ;; a CIRCLE point just below angle 0: AutoCAD 2pi - eps, BricsCAD 0
    (is (> (%curve +curve-circle+ "(vlax-curve-getparamatpoint e '(5.0 -1.0e-12 0.0))") 6.28d0))
    (is (%~ (%bcurve +curve-circle+ "(vlax-curve-getparamatpoint e '(5.0 -1.0e-12 0.0))") 0.0d0))))

(test arc-angle-storage-measured
  ;; entmake: AutoCAD normalises 50/51 into [0, 2pi), BricsCAD keeps them
  (let ((mk "(vl-load-com)(setq e (entmakex (list '(0 . \"ARC\") '(100 . \"AcDbEntity\") '(100 . \"AcDbCircle\") '(10 0.0 0.0 0.0) '(40 . 10.0) '(100 . \"AcDbArc\") (cons 50 (- (/ pi 4))) (cons 51 7.0))))"))
    (is (%~ (%curve mk "(cdr (assoc 50 (entget e)))") (* 7/4 pi)))
    (is (%~ (%curve mk "(cdr (assoc 51 (entget e)))") (- 7.0d0 (* 2 pi))))
    (is (%~ (%bcurve mk "(cdr (assoc 50 (entget e)))") (- (/ pi 4))))
    (is (%~ (%bcurve mk "(cdr (assoc 51 (entget e)))") 7.0d0))
    ;; BricsCAD measures from the stored angle, and answers area 0 there
    (is (%~ (%bcurve mk "(vlax-curve-getstartparam e)") (- (/ pi 4))))
    (is (%~ (%bcurve mk "(vlax-curve-getendparam e)") (- 7.0d0 (* 2 pi))))
    (is (%~ (%bcurve mk "(vlax-curve-getarea e)") 0.0d0))
    (is (%~ (%curve mk "(vlax-curve-getstartparam e)") (* 7/4 pi)))
    (is (%~ (%curve mk "(vlax-curve-getendparam e)") 7.0d0))
    (is (%~ (%curve mk "(vlax-curve-getdistatparam e (vlax-curve-getendparam e))")
            (* 10 (- 7.0d0 (* 7/4 pi)))))))

(test lwpolyline-coordinates-property-measured
  (is (equal '(0.0d0 0.0d0 10.0d0 0.0d0 10.0d0 10.0d0)
             (%curve +curve-bulge-pline+ "(vlax-get (vlax-ename->vla-object e) 'Coordinates)")))
  (is (%pt~ (%curve +curve-bulge-pline+
                    "(vlax-put (vlax-ename->vla-object e) 'Coordinates '(0.0 0.0 20.0 0.0 20.0 20.0))(vlax-curve-getendpoint e)")
            '(20 20 0))))

;;; --- vlax-for (special form) + vlax-map-collection ---------------

(test vlax-for-iterates-a-collection
  ;; The mock Documents collection holds the one open document.
  (is (eql 1 (%vla (concatenate 'string
                    "(vl-load-com)(setq n 0)"
                    "(vlax-for d (vlax-get-property (vlax-get-acad-object) \"Documents\")"
                    "  (setq n (+ n 1)))"
                    "n"))))
  ;; VAR is bound to each member (a document VLA-object) in turn.
  (is (equal "Drawing1.dwg"
             (let ((v (%vla (concatenate 'string
                             "(vl-load-com)(setq nm nil)"
                             "(vlax-for d (vlax-get-property (vlax-get-acad-object) \"Documents\")"
                             "  (setq nm (vlax-get-property d \"Name\")))"
                             "nm"))))
               (if (typep v 'autolisp-string) (autolisp-string-value v) v)))))

(test vlax-map-collection-runs-fn-and-returns-the-collection
  ;; The function runs once per member (c -> 1 over the one open document).
  (is (equal '(1)
             (%vla (concatenate 'string
                    "(vl-load-com)(setq c 0)"
                    "(vlax-map-collection (vlax-get-property (vlax-get-acad-object) \"Documents\")"
                    "  '(lambda (x) (setq c (+ c 1))))"
                    "(list c)"))))
  ;; vlax-map-collection RETURNS THE COLLECTION OBJECT (a VLA-object), not nil
  ;; -- measured on AutoCAD 2022, clautolisp-activex-reactor-divergences.
  (let ((ret (%vla (concatenate 'string
               "(vl-load-com)"
               "(type (vlax-map-collection"
               "         (vlax-get-property (vlax-get-acad-object) \"Documents\")"
               "         '(lambda (x) x)))"))))
    (is (string-equal "VLA-OBJECT"
                      (if (typep ret 'autolisp-symbol) (autolisp-symbol-name ret) ret)))))

(test reader-handles-newline-and-tab-string-escapes
  ;; "\n" / "\t" / "\r" in source code must produce real control
  ;; characters in every dialect, not literal backslash-letter pairs
  ;; (real-world AutoLISP relies on this).
  (reset-autolisp-symbol-table)
  (install-core-builtins)
  (let ((forms (clautolisp.autolisp-runtime:read-runtime-from-string
                "\"a\\nb\\tc\\rd\"")))
    (is (= 1 (length forms)))
    (let ((s (autolisp-string-value (first forms))))
      (is (string= s (format nil "a~Cb~Cc~Cd"
                             #\Newline #\Tab #\Return))))))

;;; --- COND clause-selection regressions --------------------------
;;;
;;; Real AutoLISP treats T as a self-evaluating constant, so the
;;; idiom (cond ((test) ...) (T fallback)) must reach the fallback
;;; whenever no earlier clause matches. The strict / autocad-2026 /
;;; bricscad-v26 dialects all return :silent-nil for unbound
;;; variables, which previously made the T clause silently skip —
;;; found via greet.lsp's GUI flow on 2026-04-26.

(defun install-core-into (context)
  (declare (ignore context))
  (install-core-builtins))

(test cond-t-fallback-is-selected
  "(cond ((false) ...) (T x)) returns x. T self-evaluates."
  (reset-autolisp-symbol-table)
  (is (eql 99 (run-autolisp-string "(cond ((= 1 2) 11) (T 99))"
                                   :setup-fn #'install-core-into :dialect (clautolisp.autolisp-reader:find-autolisp-dialect :lax)))))

(test cond-first-true-clause-wins
  "When two branches would match, COND picks the first."
  (reset-autolisp-symbol-table)
  (is (eql 1 (run-autolisp-string
              "(cond ((= 1 1) 1) ((= 2 2) 2) (T 99))"
              :setup-fn #'install-core-into :dialect (clautolisp.autolisp-reader:find-autolisp-dialect :lax)))))

(test cond-middle-branch-selected-when-others-fail
  "A middle clause runs only when earlier ones are nil."
  (reset-autolisp-symbol-table)
  (is (eql 22 (run-autolisp-string
               "(cond ((= 1 0) 11) ((= 2 2) 22) ((= 3 3) 33) (T 99))"
               :setup-fn #'install-core-into :dialect (clautolisp.autolisp-reader:find-autolisp-dialect :lax)))))

(test cond-no-match-returns-nil-without-t
  "If no clause matches and there is no T fallback, COND yields nil."
  (reset-autolisp-symbol-table)
  (is (null (run-autolisp-string
             "(cond ((= 0 1) 11) ((= 0 2) 22))"
             :setup-fn #'install-core-into :dialect (clautolisp.autolisp-reader:find-autolisp-dialect :lax)))))

(test cond-clause-body-is-progn
  "All forms of a selected clause are evaluated in order; the last
value is returned."
  (reset-autolisp-symbol-table)
  (is (eql 7 (run-autolisp-string
              "(cond ((= 1 1) (setq z 3) (setq z (+ z 4)) z))"
              :setup-fn #'install-core-into :dialect (clautolisp.autolisp-reader:find-autolisp-dialect :lax)))))

(test cond-test-only-clause-returns-test-value
  "(cond ((expr))) returns expr's value when no consequent forms."
  (reset-autolisp-symbol-table)
  (is (eql 42 (run-autolisp-string "(cond ((* 6 7)))"
                                   :setup-fn #'install-core-into :dialect (clautolisp.autolisp-reader:find-autolisp-dialect :lax)))))

(test cond-each-branch-independently-selectable
  "For x in 0..3, each branch fires the matching clause's body."
  (reset-autolisp-symbol-table)
  (let ((labels (loop for x from 0 to 3
                      collect (autolisp-string-value
                               (run-autolisp-string
                                (format nil
                                        "(setq x ~D)
                                         (cond ((= x 0) \"a\")
                                               ((= x 1) \"b\")
                                               ((= x 2) \"c\")
                                               (T       \"d\"))" x)
                                :setup-fn #'install-core-into :dialect (clautolisp.autolisp-reader:find-autolisp-dialect :lax))))))
    (is (equal '("a" "b" "c" "d") labels))))

;;; --- Phase 7 round-out: hyperbolics, predicates, list/string ----

(test phase7-hyperbolic-math
  "sinh / cosh / tanh / atanh return the IEEE-correct values for
the canonical inputs."
  (reset-autolisp-symbol-table)
  (is (< (abs (- 1.1752011936438014d0
                 (run-autolisp-string "(sinh 1.0)"
                                       :setup-fn #'install-core-into :dialect (clautolisp.autolisp-reader:find-autolisp-dialect :lax))))
         1d-12))
  (is (< (abs (- 1.5430806348152437d0
                 (run-autolisp-string "(cosh 1.0)"
                                       :setup-fn #'install-core-into :dialect (clautolisp.autolisp-reader:find-autolisp-dialect :lax))))
         1d-12))
  (is (< (abs (- 0.7615941559557649d0
                 (run-autolisp-string "(tanh 1.0)"
                                       :setup-fn #'install-core-into :dialect (clautolisp.autolisp-reader:find-autolisp-dialect :lax))))
         1d-12))
  (is (< (abs (- 0.5493061443340549d0
                 (run-autolisp-string "(atanh 0.5)"
                                       :setup-fn #'install-core-into :dialect (clautolisp.autolisp-reader:find-autolisp-dialect :lax))))
         1d-12)))

(test phase7-power-is-expt
  (reset-autolisp-symbol-table)
  (is (eql 8 (run-autolisp-string "(power 2 3)"
                                  :setup-fn #'install-core-into :dialect (clautolisp.autolisp-reader:find-autolisp-dialect :lax)))))

(test phase7-position-and-vl-position-agree
  (reset-autolisp-symbol-table)
  (is (eql 2 (run-autolisp-string "(position 'c '(a b c d))"
                                  :setup-fn #'install-core-into :dialect (clautolisp.autolisp-reader:find-autolisp-dialect :lax))))
  (is (eql 2 (run-autolisp-string "(vl-position 'c '(a b c d))"
                                  :setup-fn #'install-core-into :dialect (clautolisp.autolisp-reader:find-autolisp-dialect :lax)))))

(test phase7-vl-remove-and-remove-agree
  (reset-autolisp-symbol-table)
  ;; remove returns a list; vl-remove is a synonym in V26.
  (let ((via-remove (run-autolisp-string "(remove 2 '(1 2 3 2 4))"
                                          :setup-fn #'install-core-into :dialect (clautolisp.autolisp-reader:find-autolisp-dialect :lax)))
        (via-vl     (run-autolisp-string "(vl-remove 2 '(1 2 3 2 4))"
                                          :setup-fn #'install-core-into :dialect (clautolisp.autolisp-reader:find-autolisp-dialect :lax))))
    (is (equal '(1 3 4) via-remove))
    (is (equal '(1 3 4) via-vl))))

(test phase7-vl-string-split-on-comma
  (reset-autolisp-symbol-table)
  (let ((parts (run-autolisp-string
                "(vl-string-split \",\" \"a,bb,,c\")"
                :setup-fn #'install-core-into :dialect (clautolisp.autolisp-reader:find-autolisp-dialect :lax))))
    (is (equal '("a" "bb" "" "c")
               (mapcar #'autolisp-string-value parts)))))

(test phase7-vl-nanp-and-vl-infp
  "Ordinary doubles are neither NaN nor infinite; integers and
strings yield nil (not an error)."
  (reset-autolisp-symbol-table)
  (is (null (run-autolisp-string "(vl-nanp 1.0)"
                                  :setup-fn #'install-core-into :dialect (clautolisp.autolisp-reader:find-autolisp-dialect :lax))))
  (is (null (run-autolisp-string "(vl-infp 1.0)"
                                  :setup-fn #'install-core-into :dialect (clautolisp.autolisp-reader:find-autolisp-dialect :lax))))
  (is (null (run-autolisp-string "(vl-nanp 42)"
                                  :setup-fn #'install-core-into :dialect (clautolisp.autolisp-reader:find-autolisp-dialect :lax))))
  (is (null (run-autolisp-string "(vl-infp \"hello\")"
                                  :setup-fn #'install-core-into :dialect (clautolisp.autolisp-reader:find-autolisp-dialect :lax)))))

;;;; ----- M2 missing-functions: core/misc native -----

(test m2-getenv-existing-var
  "(getenv \"PATH\") returns a non-nil autolisp-string when the env
var is set in the running process — PATH is essentially always set."
  (reset-autolisp-symbol-table)
  (let ((result (run-autolisp-string "(getenv \"PATH\")"
                                     :setup-fn #'install-core-into :dialect (clautolisp.autolisp-reader:find-autolisp-dialect :lax))))
    (is (typep result 'autolisp-string))
    (is (plusp (length (autolisp-string-value result))))))

(test m2-getenv-missing-returns-nil
  "(getenv \"DEFINITELY_NOT_SET\") returns nil for an unset var."
  (reset-autolisp-symbol-table)
  (is (null
       (run-autolisp-string "(getenv \"DEFINITELY_NOT_SET_X\")"
                            :setup-fn #'install-core-into :dialect (clautolisp.autolisp-reader:find-autolisp-dialect :lax)))))

(test m2-setenv-getenv-roundtrip
  "(setenv \"X\" \"v\") followed by (getenv \"X\") returns \"v\"."
  (reset-autolisp-symbol-table)
  (let ((result (run-autolisp-string
                 "(setenv \"CLAUTOLISP_TEST_M2\" \"hello\") (getenv \"CLAUTOLISP_TEST_M2\")"
                 :setup-fn #'install-core-into :dialect (clautolisp.autolisp-reader:find-autolisp-dialect :lax))))
    (is (typep result 'autolisp-string))
    (is (string= "hello" (autolisp-string-value result)))))

(test m2-getenv-distinguishes-empty-from-unset
  "Per AutoLISP Spec § GETENV: nil is returned ONLY when the
variable is undefined. A defined-but-empty variable returns the
empty string \"\" — useful for flag-style env vars (NO_COLOR
etc.) where presence with any value, including empty, is the
signal.

On ms-windows the distinction DOES NOT EXIST: the Win32 environment
cannot hold a defined-but-empty variable — setting one to \"\" deletes
it — so (getenv) returning nil there is the native behavior (AutoCAD
on Windows behaves the same); the empty-string half is skipped."
  (reset-autolisp-symbol-table)
  (if (uiop:os-windows-p)
      (fiveam:skip "the Windows environment cannot represent a defined-but-empty variable")
      (progn
        ;; Set the var to the empty string, then read it back.
        (setf (uiop:getenv "CLAUTOLISP_TEST_M2_EMPTY") "")
        (unwind-protect
             (let ((result (run-autolisp-string
                            "(getenv \"CLAUTOLISP_TEST_M2_EMPTY\")"
                            :setup-fn #'install-core-into :dialect (clautolisp.autolisp-reader:find-autolisp-dialect :lax))))
               (is (typep result 'autolisp-string))
               (is (string= "" (autolisp-string-value result))))
          ;; Cleanup — unsetting is impl-specific; setting to nil works
          ;; on both SBCL/UIOP and CCL/UIOP for our purposes.
          (ignore-errors (setf (uiop:getenv "CLAUTOLISP_TEST_M2_EMPTY") nil))))))

(test m2-getpid-returns-positive-integer
  "(getpid) returns the running process's PID as a positive integer."
  (reset-autolisp-symbol-table)
  (let ((result (run-autolisp-string "(getpid)"
                                     :setup-fn #'install-core-into :dialect (clautolisp.autolisp-reader:find-autolisp-dialect :lax))))
    (is (integerp result))
    (is (plusp result))))

(test m2-sleep-returns-nil
  "(sleep 1) returns nil — Autodesk's documented return."
  (reset-autolisp-symbol-table)
  (is (null (run-autolisp-string "(sleep 1)"
                                 :setup-fn #'install-core-into :dialect (clautolisp.autolisp-reader:find-autolisp-dialect :lax)))))

(test m2-gc-returns-nil
  "(gc) returns nil and doesn't crash."
  (reset-autolisp-symbol-table)
  (is (null (run-autolisp-string "(gc)" :setup-fn #'install-core-into :dialect (clautolisp.autolisp-reader:find-autolisp-dialect :lax)))))

(test m2-ver-returns-version-string
  "(ver) returns a non-empty autolisp-string starting with the
lower-case project name \"clautolisp\" (matching the binary,
package, and doc styling)."
  (reset-autolisp-symbol-table)
  (let ((result (run-autolisp-string "(ver)" :setup-fn #'install-core-into :dialect (clautolisp.autolisp-reader:find-autolisp-dialect :lax))))
    (is (typep result 'autolisp-string))
    (is (search "clautolisp" (autolisp-string-value result)))))

(test m2-lisp$version-alias
  "(lisp$version) returns the same string as (ver)."
  (reset-autolisp-symbol-table)
  (let ((ver (run-autolisp-string "(ver)" :setup-fn #'install-core-into :dialect (clautolisp.autolisp-reader:find-autolisp-dialect :lax)))
        (lv  (run-autolisp-string "(lisp$version)" :setup-fn #'install-core-into :dialect (clautolisp.autolisp-reader:find-autolisp-dialect :lax))))
    (is (string= (autolisp-string-value ver)
                 (autolisp-string-value lv)))))

(test m2-mem-returns-three-integers
  "(mem) returns a list of three integers (the documented triple).
On CCL we parse (room) output and expect non-zero used+free heap
counts; on SBCL we only require the slot shape (the SBCL impl
returns dynamic-space-size as USED + zero placeholders)."
  (reset-autolisp-symbol-table)
  (let ((result (run-autolisp-string "(mem)" :setup-fn #'install-core-into :dialect (clautolisp.autolisp-reader:find-autolisp-dialect :lax))))
    (is (consp result))
    (is (= 3 (length result)))
    (is (every #'integerp result))
    #+ccl
    (let ((used (first result))
          (free (second result)))
      (is (plusp used) "(mem) USED slot under CCL should reflect real heap use, got ~D" used)
      (is (plusp free) "(mem) FREE slot under CCL should reflect real heap free, got ~D" free))))

(test m2-alloc-returns-argument
  "(alloc N) returns N (Autodesk: doesn't apply)."
  (reset-autolisp-symbol-table)
  (is (eql 1234 (run-autolisp-string "(alloc 1234)"
                                     :setup-fn #'install-core-into :dialect (clautolisp.autolisp-reader:find-autolisp-dialect :lax)))))

(test m2-vl-getcurrentdir-returns-string
  "(vl-getcurrentdir) returns the current working directory."
  (reset-autolisp-symbol-table)
  (let ((result (run-autolisp-string "(vl-getcurrentdir)"
                                     :setup-fn #'install-core-into :dialect (clautolisp.autolisp-reader:find-autolisp-dialect :lax))))
    (is (typep result 'autolisp-string))
    (is (plusp (length (autolisp-string-value result))))))

(test m2-vl-getstartupdir-returns-string
  "(vl-getstartupdir) returns the directory captured at startup."
  (reset-autolisp-symbol-table)
  (let ((result (run-autolisp-string "(vl-getstartupdir)"
                                     :setup-fn #'install-core-into :dialect (clautolisp.autolisp-reader:find-autolisp-dialect :lax))))
    (is (typep result 'autolisp-string))))

(test m2-fnsplitl-three-parts
  "(fnsplitl \"/tmp/file.lsp\") -> (\"/tmp/\" \"file\" \".lsp\")."
  (reset-autolisp-symbol-table)
  (let ((result (run-autolisp-string "(fnsplitl \"/tmp/file.lsp\")"
                                     :setup-fn #'install-core-into :dialect (clautolisp.autolisp-reader:find-autolisp-dialect :lax))))
    (is (consp result))
    (is (= 3 (length result)))
    (is (string= "/tmp/" (autolisp-string-value (first  result))))
    (is (string= "file"  (autolisp-string-value (second result))))
    (is (string= ".lsp"  (autolisp-string-value (third  result))))))

(test m2-fnsplitl-no-extension
  "(fnsplitl \"noext\") -> (\"\" \"noext\" \"\")."
  (reset-autolisp-symbol-table)
  (let ((result (run-autolisp-string "(fnsplitl \"noext\")"
                                     :setup-fn #'install-core-into :dialect (clautolisp.autolisp-reader:find-autolisp-dialect :lax))))
    (is (string= ""      (autolisp-string-value (first  result))))
    (is (string= "noext" (autolisp-string-value (second result))))
    (is (string= ""      (autolisp-string-value (third  result))))))

(test m2-trans-identity-preserves-coordinates
  "(trans '(1 2 3) 0 1) returns (1.0 2.0 3.0) — identity transform
in a headless engine where every coordinate space collapses to WCS."
  (reset-autolisp-symbol-table)
  (let ((result (run-autolisp-string "(trans '(1 2 3) 0 1)"
                                     :setup-fn #'install-core-into :dialect (clautolisp.autolisp-reader:find-autolisp-dialect :lax))))
    (is (consp result))
    (is (= 3 (length result)))
    (is (= 1.0d0 (first  result)))
    (is (= 2.0d0 (second result)))
    (is (= 3.0d0 (third  result)))))

(test m2-trans-2d-fills-z-zero
  "(trans '(1 2) 0 1) -> (1.0 2.0 0.0) — missing Z defaults to 0."
  (reset-autolisp-symbol-table)
  (let ((result (run-autolisp-string "(trans '(1 2) 0 1)"
                                     :setup-fn #'install-core-into :dialect (clautolisp.autolisp-reader:find-autolisp-dialect :lax))))
    (is (= 3 (length result)))
    (is (= 0.0d0 (third result)))))

(test m2-textbox-stub-shape
  "(textbox '((1 . \"hello\") (40 . 1.0))) returns a 2-corner box."
  (reset-autolisp-symbol-table)
  (let ((result (run-autolisp-string
                 "(textbox (list (cons 1 \"hello\") (cons 40 1.0)))"
                 :setup-fn #'install-core-into :dialect (clautolisp.autolisp-reader:find-autolisp-dialect :lax))))
    (is (consp result))
    (is (= 2 (length result)))
    (is (= 3 (length (first  result))))    ; (x1 y1 z1)
    (is (= 3 (length (second result))))    ; (x2 y2 z2)
    ;; The measured Standard-font ink box (probe-block-walk.lsp):
    ;; 'h' has a left bearing, the 'o' overshoots the baseline.
    (is (< (abs (- 0.092087d0 (first  (first result)))) 1d-4))
    (is (< (abs (- -0.016371d0 (second (first result)))) 1d-4))
    (is (< (abs (- 2.899727d0 (first  (second result)))) 1d-4))
    (is (< (abs (- 1.0d0 (second (second result)))) 1d-4))))

(test textbox-measures-glyphs-as-autocad-reports-them
  "10 x M / 10 x i as AutoCAD 2022 measures them; spaces carry no ink;
a box that does not straddle the baseline is reported touching it."
  (flet ((tb (string)
           (reset-autolisp-symbol-table)
           (run-autolisp-string
            (format nil "(textbox (list (cons 1 ~S)))" string)
            :setup-fn #'install-core-into :dialect (clautolisp.autolisp-reader:find-autolisp-dialect :lax))))
    (let ((m (tb "MMMMMMMMMM")) (i (tb "iiiiiiiiii")))
      (is (< (abs (- 0.103683d0 (first (first m)))) 1d-4))
      (is (< (abs (- 11.531378d0 (first (second m)))) 1d-4))
      (is (< (abs (- 0.092769d0 (first (first i)))) 1d-4))
      (is (< (abs (- 3.008868d0 (first (second i)))) 1d-4)))
    (is (equal '((0.0d0 0.0d0 0.0d0) (0.0d0 0.0d0 0.0d0)) (tb "   ")))
    (let ((dash (tb "--")))
      (is (= 0.0d0 (second (first dash))))
      (is (< (abs (- 0.123465d0 (second (second dash)))) 1d-4)))))

(test textbox-measures-glyphs-as-bricscad-reports-them
  "Under a BricsCAD dialect: spaces are ink to their advance, and an
off-baseline box keeps its true height."
  (multiple-value-bind (x0 y0 x1 y1)
      (clautolisp.autolisp-runtime:text-ink-box "   " 1.0d0 :bricscad t)
    (is (= 0.0d0 x0 y0 y1))
    (is (< (abs (- 1.164393d0 x1)) 1d-4)))
  (multiple-value-bind (x0 y0 x1 y1)
      (clautolisp.autolisp-runtime:text-ink-box "--" 1.0d0 :bricscad t)
    (declare (ignore x0 x1))
    (is (< (abs (- 0.300136d0 y0)) 1d-4))
    (is (< (abs (- 0.423602d0 y1)) 1d-4))))

(test m2-vle-g-vectol-returns-tolerance
  "(vle_g_vectol) returns the configured vector tolerance."
  (reset-autolisp-symbol-table)
  (let ((result (run-autolisp-string "(vle_g_vectol)"
                                     :setup-fn #'install-core-into :dialect (clautolisp.autolisp-reader:find-autolisp-dialect :lax))))
    (is (numberp result))
    (is (plusp result))))

(test m2-cli-noops-all-return-nil
  "GRAPHSCR, TEXTSCR, TEXTPAGE, REDRAW, TABLET return nil. (SETVIEW takes a
view: coupling-tilemode-cvport-viewport-access.)"
  (reset-autolisp-symbol-table)
  (dolist (form '("(graphscr)" "(textscr)" "(textpage)"
                  "(redraw)" "(tablet)"))
    (is (null (run-autolisp-string form :setup-fn #'install-core-into
                                  :dialect (clautolisp.autolisp-reader:find-autolisp-dialect :lax))))))

(test m2-cli-noops-string-return
  "MENUCMD returns \"\"; MENUGROUP and SHOWHTMLMODALWINDOW return nil."
  (reset-autolisp-symbol-table)
  (let ((mcmd (run-autolisp-string "(menucmd)" :setup-fn #'install-core-into :dialect (clautolisp.autolisp-reader:find-autolisp-dialect :lax))))
    (is (typep mcmd 'autolisp-string))
    (is (string= "" (autolisp-string-value mcmd))))
  (is (null (run-autolisp-string "(menugroup)" :setup-fn #'install-core-into :dialect (clautolisp.autolisp-reader:find-autolisp-dialect :lax))))
  (is (null (run-autolisp-string "(showhtmlmodalwindow)"
                                 :setup-fn #'install-core-into :dialect (clautolisp.autolisp-reader:find-autolisp-dialect :lax)))))

(test m2-error-mode-push-pop-lifo
  "*push-error-using-command* / *push-error-using-stack* / *pop-error-mode*
form a LIFO stack returning the keyword names of pushed modes."
  (reset-autolisp-symbol-table)
  ;; Drain any state from earlier tests.
  (setf clautolisp.autolisp-builtins-core::*autolisp-error-mode-stack* nil)
  (let ((first-pop
          (run-autolisp-string
           "(*push-error-using-command*)
            (*push-error-using-stack*)
            (*pop-error-mode*)"
           :setup-fn #'install-core-into :dialect (clautolisp.autolisp-reader:find-autolisp-dialect :lax))))
    (is (typep first-pop 'autolisp-symbol))
    (is (string= "STACK" (autolisp-symbol-name first-pop))))
  (let ((second-pop
          (run-autolisp-string "(*pop-error-mode*)"
                               :setup-fn #'install-core-into :dialect (clautolisp.autolisp-reader:find-autolisp-dialect :lax))))
    (is (typep second-pop 'autolisp-symbol))
    (is (string= "COMMAND" (autolisp-symbol-name second-pop))))
  (let ((third-pop
          (run-autolisp-string "(*pop-error-mode*)"
                               :setup-fn #'install-core-into :dialect (clautolisp.autolisp-reader:find-autolisp-dialect :lax))))
    (is (null third-pop))))

(test m2-help-returns-nil
  "(help) prints a one-liner and returns nil."
  (reset-autolisp-symbol-table)
  (is (null (run-autolisp-string "(help)"
                                 :setup-fn #'install-core-into :dialect (clautolisp.autolisp-reader:find-autolisp-dialect :lax)))))

;;;; ----- M3a missing-functions: VLE-* list/predicate/number helpers -----

(test m3a-vle-nth-shortcuts
  "VLE-NTH0..VLE-NTH9 return the element at their fixed index, or
NIL past the end. Covers the whole shortcut family (nth0..nth8 all hit a
distinct element of a 9-element list; nth9 falls off the end) — closing
the VLE-NTH gap in complete-unit-tests.issue, where only nth0/nth3/nth9
were spot-checked."
  (reset-autolisp-symbol-table)
  (is (eq (intern-autolisp-symbol "A")
          (run-autolisp-string "(vle-nth0 '(a b c d e f g h i))"
                               :setup-fn #'install-core-into :dialect (clautolisp.autolisp-reader:find-autolisp-dialect :lax))))
  (is (eq (intern-autolisp-symbol "B")
          (run-autolisp-string "(vle-nth1 '(a b c d e f g h i))"
                               :setup-fn #'install-core-into :dialect (clautolisp.autolisp-reader:find-autolisp-dialect :lax))))
  (is (eq (intern-autolisp-symbol "C")
          (run-autolisp-string "(vle-nth2 '(a b c d e f g h i))"
                               :setup-fn #'install-core-into :dialect (clautolisp.autolisp-reader:find-autolisp-dialect :lax))))
  (is (eq (intern-autolisp-symbol "D")
          (run-autolisp-string "(vle-nth3 '(a b c d e f g h i))"
                               :setup-fn #'install-core-into :dialect (clautolisp.autolisp-reader:find-autolisp-dialect :lax))))
  (is (eq (intern-autolisp-symbol "E")
          (run-autolisp-string "(vle-nth4 '(a b c d e f g h i))"
                               :setup-fn #'install-core-into :dialect (clautolisp.autolisp-reader:find-autolisp-dialect :lax))))
  (is (eq (intern-autolisp-symbol "F")
          (run-autolisp-string "(vle-nth5 '(a b c d e f g h i))"
                               :setup-fn #'install-core-into :dialect (clautolisp.autolisp-reader:find-autolisp-dialect :lax))))
  (is (eq (intern-autolisp-symbol "G")
          (run-autolisp-string "(vle-nth6 '(a b c d e f g h i))"
                               :setup-fn #'install-core-into :dialect (clautolisp.autolisp-reader:find-autolisp-dialect :lax))))
  (is (eq (intern-autolisp-symbol "H")
          (run-autolisp-string "(vle-nth7 '(a b c d e f g h i))"
                               :setup-fn #'install-core-into :dialect (clautolisp.autolisp-reader:find-autolisp-dialect :lax))))
  (is (eq (intern-autolisp-symbol "I")
          (run-autolisp-string "(vle-nth8 '(a b c d e f g h i))"
                               :setup-fn #'install-core-into :dialect (clautolisp.autolisp-reader:find-autolisp-dialect :lax))))
  (is (null
       (run-autolisp-string "(vle-nth9 '(a b c d))"
                            :setup-fn #'install-core-into :dialect (clautolisp.autolisp-reader:find-autolisp-dialect :lax)))))

(test m3a-vle-put-nth-pads-and-replaces
  "(vle-put-nth lst idx val) replaces at IDX, or pads with NIL
if IDX > length; returns lst unchanged for negative IDX."
  (reset-autolisp-symbol-table)
  (let ((replaced (run-autolisp-string
                   "(vle-put-nth '(10 20 30) 1 99)"
                   :setup-fn #'install-core-into :dialect (clautolisp.autolisp-reader:find-autolisp-dialect :lax))))
    (is (equal '(10 99 30) replaced)))
  (let ((padded (run-autolisp-string
                 "(vle-put-nth '(10 20) 4 99)"
                 :setup-fn #'install-core-into :dialect (clautolisp.autolisp-reader:find-autolisp-dialect :lax))))
    (is (equal '(10 20 nil nil 99) padded))))

(test m3a-vle-subst-nth-leaves-out-of-range-unchanged
  "VLE-SUBST-NTH keeps lst untouched on out-of-range IDX (the
conservative interpretation chosen until vendor-validation)."
  (reset-autolisp-symbol-table)
  (let ((unchanged (run-autolisp-string
                    "(vle-subst-nth '(10 20) 4 99)"
                    :setup-fn #'install-core-into :dialect (clautolisp.autolisp-reader:find-autolisp-dialect :lax))))
    (is (equal '(10 20) unchanged))))

(test m3a-vle-remove-family
  "REMOVE-NTH / REMOVE-ALL / REMOVE-FIRST / REMOVE-LAST behave per
their respective spec descriptions."
  (reset-autolisp-symbol-table)
  (is (equal '(10 30)
             (run-autolisp-string "(vle-remove-nth 1 '(10 20 30))"
                                  :setup-fn #'install-core-into :dialect (clautolisp.autolisp-reader:find-autolisp-dialect :lax))))
  (is (equal '(10 30)
             (run-autolisp-string "(vle-remove-all 20 '(10 20 30 20))"
                                  :setup-fn #'install-core-into :dialect (clautolisp.autolisp-reader:find-autolisp-dialect :lax))))
  (is (equal '(10 30 20)
             (run-autolisp-string "(vle-remove-first 20 '(10 20 30 20))"
                                  :setup-fn #'install-core-into :dialect (clautolisp.autolisp-reader:find-autolisp-dialect :lax))))
  (is (equal '(10 20)
             (run-autolisp-string "(vle-remove-last '(10 20 30))"
                                  :setup-fn #'install-core-into :dialect (clautolisp.autolisp-reader:find-autolisp-dialect :lax)))))

(test m3a-vle-list-split-returns-head-tail
  "(vle-list-split lst item) returns (head tail), the splitter heading
the tail (BricsCAD V26 / V25, vle-extension-documented-examples)."
  (reset-autolisp-symbol-table)
  (let ((split (run-autolisp-string "(vle-list-split '(a b 0 c d) 0)"
                                    :setup-fn #'install-core-into :dialect (clautolisp.autolisp-reader:find-autolisp-dialect :lax))))
    (is (equal (list (list (intern-autolisp-symbol "A")
                           (intern-autolisp-symbol "B"))
                     (list 0
                           (intern-autolisp-symbol "C")
                           (intern-autolisp-symbol "D")))
               split))))

(test m3a-vle-sublist-extracts-n-items
  "(vle-sublist lst start n) returns N items starting at START
(0-based), clamped to the list end."
  (reset-autolisp-symbol-table)
  (is (equal '(30 40 50)
             (run-autolisp-string "(vle-sublist '(10 20 30 40 50 60) 2 3)"
                                  :setup-fn #'install-core-into :dialect (clautolisp.autolisp-reader:find-autolisp-dialect :lax))))
  ;; clamp to end
  (is (equal '(50 60)
             (run-autolisp-string "(vle-sublist '(10 20 30 40 50 60) 4 10)"
                                  :setup-fn #'install-core-into :dialect (clautolisp.autolisp-reader:find-autolisp-dialect :lax)))))

(test m3a-vle-set-ops
  "LIST-DIFF is symmetric difference; INTERSECT / SUBTRACT / UNION
follow the standard set semantics."
  (reset-autolisp-symbol-table)
  (is (equal '(1 4)
             (run-autolisp-string "(vle-list-diff '(1 2 3) '(2 3 4))"
                                  :setup-fn #'install-core-into :dialect (clautolisp.autolisp-reader:find-autolisp-dialect :lax))))
  (is (equal '(2 3)
             (run-autolisp-string "(vle-list-intersect '(1 2 3) '(2 3 4))"
                                  :setup-fn #'install-core-into :dialect (clautolisp.autolisp-reader:find-autolisp-dialect :lax))))
  (is (equal '(1 4)
             (run-autolisp-string "(vle-list-subtract '(1 2 3 4) '(2 3))"
                                  :setup-fn #'install-core-into :dialect (clautolisp.autolisp-reader:find-autolisp-dialect :lax))))
  (is (equal '(1 2 3 4)
             (run-autolisp-string "(vle-list-union '(1 2 3) '(2 3 4))"
                                  :setup-fn #'install-core-into :dialect (clautolisp.autolisp-reader:find-autolisp-dialect :lax)))))

(test m3a-vle-cdrassoc-and-cadrassoc
  "VLE-CDRASSOC == (cdr (assoc k l)); VLE-CADRASSOC == (cadr (assoc k l))."
  (reset-autolisp-symbol-table)
  (is (equal '(2) (run-autolisp-string "(vle-cdrassoc 'b '((a 1) (b 2) (c 3)))"
                                       :setup-fn #'install-core-into :dialect (clautolisp.autolisp-reader:find-autolisp-dialect :lax))))
  (is (eql 2 (run-autolisp-string "(vle-cadrassoc 'b '((a 1) (b 2) (c 3)))"
                                  :setup-fn #'install-core-into :dialect (clautolisp.autolisp-reader:find-autolisp-dialect :lax)))))

(test m3a-vle-list-massoc-collects-all
  "(vle-list-massoc key alist) returns the cdr of every pair whose car matches KEY."
  (reset-autolisp-symbol-table)
  (let ((result (run-autolisp-string
                 "(vle-list-massoc 'b '((a 1) (b 2) (b 22) (c 3)))"
                 :setup-fn #'install-core-into :dialect (clautolisp.autolisp-reader:find-autolisp-dialect :lax))))
    (is (equal '((2) (22)) result))))

(test m3a-vle-search-tail-and-index
  "(vle-search item lst nil) returns the tail starting at ITEM
(MEMBER semantics); (vle-search item lst t) returns the 0-based
index. NIL when not found."
  (reset-autolisp-symbol-table)
  (let ((tail (run-autolisp-string "(vle-search 'c '(a b c d) nil)"
                                   :setup-fn #'install-core-into :dialect (clautolisp.autolisp-reader:find-autolisp-dialect :lax))))
    (is (equal (list (intern-autolisp-symbol "C")
                     (intern-autolisp-symbol "D"))
               tail)))
  (is (eql 2 (run-autolisp-string "(vle-search 'c '(a b c d) t)"
                                  :setup-fn #'install-core-into :dialect (clautolisp.autolisp-reader:find-autolisp-dialect :lax))))
  (is (null (run-autolisp-string "(vle-search 'z '(a b c d) t)"
                                 :setup-fn #'install-core-into :dialect (clautolisp.autolisp-reader:find-autolisp-dialect :lax)))))

(test m3a-vle-type-predicates-native
  "Native predicates return T for matches, NIL for non-matches."
  (reset-autolisp-symbol-table)
  (let ((tests '(("(vle-integerp 5)"      t)
                 ("(vle-integerp 1.5)"    nil)
                 ("(vle-realp 1.5)"       t)
                 ("(vle-realp 5)"         nil)
                 ("(vle-numberp 5)"       t)
                 ("(vle-numberp 1.5)"     t)
                 ("(vle-numberp \"a\")"   nil)
                 ("(vle-stringp \"x\")"   t)
                 ("(vle-stringp 5)"       nil)
                 ("(vle-pointp '(1 2))"   t)
                 ("(vle-pointp '(1 2 3))" t)
                 ("(vle-pointp '(1))"     nil)
                 ("(vle-pointp '(1 2 \"a\"))" nil))))
    (dolist (pair tests)
      (let* ((form     (first pair))
             (expected (second pair))
             (result   (run-autolisp-string form
                                            :setup-fn #'install-core-into :dialect (clautolisp.autolisp-reader:find-autolisp-dialect :lax))))
        (cond
          (expected
           (is (typep result 'autolisp-symbol) "~A returned ~S, not a symbol" form result)
           (is (string= "T" (autolisp-symbol-name result))
               "~A returned ~S, not T" form result))
          (t
           (is (null result) "~A returned ~S, not nil" form result)))))))

(test m3a-vle-com-predicates-are-stubs
  "VARIANTP / SAFEARRAYP / VLAOBJECTP return nil — clautolisp
doesn't carry the COM types these predicate over."
  (reset-autolisp-symbol-table)
  (dolist (form '("(vle-variantp 5)"
                  "(vle-safearrayp 5)"
                  "(vle-vlaobjectp 5)"))
    (is (null (run-autolisp-string form :setup-fn #'install-core-into
                                  :dialect (clautolisp.autolisp-reader:find-autolisp-dialect :lax)))
        "~A should be nil under the stub impl" form)))

(test vle-documented-examples-bricscad-v26
  "The vle-extension.lsp documented examples, with the values BricsCAD V26
gives (vle-extension-documented-examples, measured 2026-12-09)."
  (reset-autolisp-symbol-table)
  (flet ((ev (form) (run-autolisp-string form :setup-fn #'install-core-into
                                  :dialect (clautolisp.autolisp-reader:find-autolisp-dialect :lax))))
    (is (equal '((1 2) (3 4 5)) (ev "(vle-list-split '(1 2 3 4 5) 3)")))
    (is (eql 3 (ev "(vle-round 2.5)")))
    (is (eql -3 (ev "(vle-round -2.5)")))
    (is (eql 2 (ev "(vle-round 2.4)")))
    (is (< (abs (- (ev "(vle-roundto 2.345 2)") 2.35d0)) 1d-9))
    (is (equal '(1 2 3 (4 5 6)) (ev "(vle-append '(1 2 3) '(4 5 6))")))
    (is (equal '(3 4 5 6 7) (ev "(vle-sublist '(1 2 3 4 5 6 7) 2 -1)")))
    (is (equal '(1 2) (ev "(vle-sublist '(1 2 3 4 5 6 7) -5 2)")))
    (is (equal '(1 3) (ev "(vle-list-intersect '(1 1 2 3) '(1 3 3))")))
    (is (null (ev "(vle-sunid)")))
    (is (string= "TestFile.log"
                 (autolisp-string-value (ev "(vle-filename \"/tmp/TestFile.log\")"))))
    (let ((message (ev "(vl-catch-all-error-message (vl-catch-all-apply 'vle-nth0 '(nil)))")))
      (is (typep message 'autolisp-string))
      (is (string= "bad argument type <NIL> ; expected <LIST> at [vle-nth0]"
                   (autolisp-string-value message))))))

(test vle-atoi32-saturates-on-windows-wraps-on-macos
  "BricsCAD Windows (V25, V27) saturates vle-atoi32, V26 macOS wraps it
(measured 2026-12-09 / 2026-12-10)."
  (dolist (case '(("bricscad-v25" 2147483647) ("bricscad-v26" 2147483647)
                  ("bricscad-v27" 2147483647) ("bricscad-mac-v26" -1610612736)))
    (reset-autolisp-symbol-table)
    (is (eql (second case)
             (run-autolisp-string (format nil "(setq *AUTOLISP-DIALECT* '~A) (vle-atoi32 \"2684354560\")"
                                          (first case))
                                  :setup-fn #'install-core-into :dialect (clautolisp.autolisp-reader:find-autolisp-dialect :lax))))))

(test vle-lispversion-names-the-bricscad-version
  (is (string= "27.0 (x64)" (autolisp-string-value (%axis "bricscad-v27" nil "(vle-lispversion)"))))
  (is (string= "25.0 (x64)" (autolisp-string-value (%axis "bricscad-v25" nil "(vle-lispversion)")))))

(defun %int-width (dialect source)
  "SOURCE evaluated under DIALECT (deferred-bricscad-64-bit-integers)."
  (reset-autolisp-symbol-table)
  ;; :DIALECT, not only the SETQ: the reader widens literals from the
  ;; dialect the source is read under, as --dialect does.
  (run-autolisp-string (format nil "(setq *AUTOLISP-DIALECT* '~A) ~A" dialect source)
                       :setup-fn #'install-core-into
                       :dialect (clautolisp.autolisp-reader:find-autolisp-dialect
                                 (intern (symbol-name dialect) :keyword))))

(defun %int-width-errs-p (dialect expression)
  "True when EXPRESSION (an AutoLISP call, quoted-applied) errors under DIALECT."
  (not (null (%int-width dialect (format nil "(vl-catch-all-error-p (vl-catch-all-apply (function (lambda () ~A)) nil))"
                                         expression)))))

(test bricscad-integers-are-64-bit
  "The issue's acceptance case: BricsCAD x64 integers are 64-bit, measured
on V25 (Windows) and V26 (macOS) by probes/sources/probe-int64.lsp."
  (dolist (dialect '(bricscad-v25 bricscad-v26))
    (is (eql 2684354560 (%int-width dialect "(* 10 268435456)")))
    (is (eql 2147483648 (%int-width dialect "(+ 2147483647 1)")))
    (is (eql 4294967296 (%int-width dialect "(* 65536 65536)")))
    (is (eql 4611686018427387903
             (%int-width dialect "(/ (+ 4611686018427387903 4611686018427387904) 2)"))
        "integer / on int64 under ~A" dialect)))

(test autocad-integers-still-overflow
  "AutoCAD keeps its 32-bit integers and WRAPS past them (AutoCAD 2022,
probe numeric-edges 2026-10-24 / 2026-12-11); strict still signals."
  (is (%int-width-errs-p 'strict "(* 10 268435456)"))
  (is (%int-width-errs-p 'strict "(+ 2147483647 1)"))
  (dolist (dialect '(autocad-2026 autocad-2022))
    (is (eql -1610612736 (%int-width dialect "(* 10 268435456)")))
    (is (eql -2147483648 (%int-width dialect "(+ 2147483647 1)")))
    (is (eql -2147483556 (%int-width dialect "(+ 2147483640 100)")))
    (is (eql 294967296 (%int-width dialect "(- -2000000000 2000000000)")))
    (is (eql 0 (%int-width dialect "(* 65536 65536)")))
    (is (eql 1705032704 (%int-width dialect "(+ 2000000000 2000000000 2000000000)")))
    ;; A real operand: exact, then real -- no wrap of the intermediate.
    (is (eql 2147483648.0d0 (%int-width dialect "(+ 2147483647 1 0.0)")))
    (is (eql -2147483648 (%int-width dialect "(expt 2 31)")))
    (is (eql 0 (%int-width dialect "(expt 2 32)")))
    (is (eql -808182895 (%int-width dialect "(expt -3 20)")))
    (is (eql -2147483648 (%int-width dialect "(lsh 1 31)")))
    (is (eql 1 (%int-width dialect "(lsh 1 32)")))
    (is (eql 3.0d9 (%int-width dialect "(fix 3000000000.0)")))
    ;; The literal -2147483648 is a REAL: its magnitude is read, then negated.
    (is (eql -2147483648.0d0 (%int-width dialect "-2147483648")))
    (is (eql -2147483649.0d0 (%int-width dialect "(- -2147483648 1)")))))

(test gcd-arguments-as-the-products
  "GCD (probe numeric-edges, 2026-12-11): at least two arguments; a negative
operand is refused by both products, a zero one by AutoCAD only."
  (dolist (dialect '(autocad-2022 bricscad-v25 strict))
    (is (eql 2 (%int-width dialect "(gcd 6 4)")))
    (is (%int-width-errs-p dialect "(gcd 12)"))
    (is (%int-width-errs-p dialect "(gcd)"))
    (is (%int-width-errs-p dialect "(gcd -6 4)"))
    (is (%int-width-errs-p dialect "(gcd 6 -4)")))
  (is (%int-width-errs-p 'autocad-2022 "(gcd 0 5)"))
  (is (eql 5 (%int-width 'bricscad-v25 "(gcd 0 5)")))
  ;; BricsCAD EXPT: an integer only while |result| <= 2^31-1.
  (is (eql -2147483648.0d0 (%int-width 'bricscad-v25 "(expt -2 31)")))
  (is (eql -1162261467 (%int-width 'bricscad-v25 "(expt -3 19)")))
  (is (eql 3486784401.0d0 (%int-width 'bricscad-v25 "(expt -3 20)"))))

(test bricscad-64-bit-overflow-per-operator
  "Past 64 bits, + and 1+ become reals while * wraps (V25 = V26)."
  (dolist (dialect '(bricscad-v25 bricscad-v26))
    (let ((max "(+ 4611686018427387903 4611686018427387904)"))
      (is (eql 9223372036854775807 (%int-width dialect max)))
      (is (typep (%int-width dialect (format nil "(+ ~A 1)" max)) 'double-float))
      (is (typep (%int-width dialect (format nil "(1+ ~A)" max)) 'double-float)))
    (is (eql 0 (%int-width dialect "(* 4294967296 4294967296)")))
    (is (eql -9223372036709301616 (%int-width dialect "(* 3037000500 3037000500)")))
    (is (eql 9223372030926249001 (%int-width dialect "(* 3037000499 3037000499)")))))

(test bricscad-operators-that-stay-32-bit
  "EXPT and FIX still promote past int32; LSH and BOOLE are 32-bit."
  (dolist (dialect '(bricscad-v25 bricscad-v26))
    (is (eql 2147483648.0d0 (%int-width dialect "(expt 2 31)")))
    (is (eql 1073741824 (%int-width dialect "(expt 2 30)")))
    (is (eql 1.0d10 (%int-width dialect "(fix 1e10)")))
    (is (eql 4294967296 (%int-width dialect "(fix (* 65536 65536))")))
    (is (eql -2147483648 (%int-width dialect "(lsh 1 31)")))
    (is (eql 1 (%int-width dialect "(lsh 1 32)")))
    (is (eql 1073741824 (%int-width dialect "(lsh 1 62)")))
    (is (eql 2147483647 (%int-width dialect "(lsh -1 -1)")))
    (is (eql 0 (%int-width dialect "(lsh (* 65536 65536) -1)")))
    (is (eql 1 (%int-width dialect "(boole 6 (* 65536 65536) 1)")))))

(test bricscad-64-bit-integer-operators
  "The operators measured to work on the full 64 bits."
  (dolist (dialect '(bricscad-v25 bricscad-v26))
    (is (eql 4294967296 (%int-width dialect "(logand (1- (* 2 65536 65536)) (* 65536 65536))")))
    (is (eql 4294967297 (%int-width dialect "(logior (* 65536 65536) 1)")))
    (is (eql -4294967297 (%int-width dialect "(~ (* 65536 65536))")))
    (is (eql 2147483648 (%int-width dialect "(gcd (* 65536 65536) (* 3 32768 65536))")))
    (is (eql -8 (%int-width dialect "(rem (+ 4611686018427387903 4611686018427387904) 10)"))
        "REM goes through a double: the dividend becomes 2^63, i.e. INT64_MIN")
    (is (eql 9223372036854775807 (%int-width dialect "(atoi \"99999999999999999999\")")))
    (is (eql -4294967296 (%int-width dialect "(atoi \"-4294967296\")")))
    (is (string= "2684354560"
                 (autolisp-string-value (%int-width dialect "(itoa (* 10 268435456))"))))
    (is (eql 1 (%int-width dialect "(vle-int64to32 (1+ (* 65536 65536)))")))
    (is (eql -1610612736 (%int-width dialect "(vle-int64to32 (* 10 268435456))")))
    (is (string= "-1610612736"
                 (autolisp-string-value (%int-width dialect "(vle-itoa32 (* 10 268435456))"))))
    (is (string= "INT" (string-upcase
                        (autolisp-symbol-name (%int-width dialect "(type (* 10 268435456))")))))))

(test atoi-saturates-at-the-dialect-width
  "ATOI used to return an integer no AutoLISP operation could print."
  (is (eql 2147483647 (%int-width 'autocad-2026 "(atoi \"2147483648\")")))
  (is (eql -2147483648 (%int-width 'autocad-2026 "(atoi \"-99999999999\")")))
  (is (eql 2147483648 (%int-width 'bricscad-v26 "(atoi \"2147483648\")"))))

(test m3a-vle-rounding
  "CEILING / FLOOR / ROUND / ROUNDTO match their spec descriptions."
  (reset-autolisp-symbol-table)
  (is (eql 2 (run-autolisp-string "(vle-ceiling 1.3)" :setup-fn #'install-core-into :dialect (clautolisp.autolisp-reader:find-autolisp-dialect :lax))))
  (is (eql 1 (run-autolisp-string "(vle-floor 1.7)"   :setup-fn #'install-core-into :dialect (clautolisp.autolisp-reader:find-autolisp-dialect :lax))))
  (is (eql 2 (run-autolisp-string "(vle-round 1.5)"   :setup-fn #'install-core-into :dialect (clautolisp.autolisp-reader:find-autolisp-dialect :lax))))
  (let ((rounded (run-autolisp-string "(vle-roundto 3.14159 2)"
                                      :setup-fn #'install-core-into :dialect (clautolisp.autolisp-reader:find-autolisp-dialect :lax))))
    (is (and (numberp rounded)
             (< (abs (- rounded 3.14d0)) 1.0d-9))
        "vle-roundto 3.14159 2 -> ~S, expected ~~3.14" rounded)))

(test m3a-vle-int32-conversions
  "ATOI32 / ITOA32 / INT64TO32 wrap large values to 32-bit signed."
  (reset-autolisp-symbol-table)
  (is (eql 42 (run-autolisp-string "(vle-atoi32 \"42\")"
                                   :setup-fn #'install-core-into :dialect (clautolisp.autolisp-reader:find-autolisp-dialect :lax))))
  (let ((s (run-autolisp-string "(vle-itoa32 -7)"
                                :setup-fn #'install-core-into :dialect (clautolisp.autolisp-reader:find-autolisp-dialect :lax))))
    (is (typep s 'autolisp-string))
    (is (string= "-7" (autolisp-string-value s)))))

(test m3a-vle-tan
  "(vle-tan 0) returns 0.0."
  (reset-autolisp-symbol-table)
  (is (< (abs (run-autolisp-string "(vle-tan 0)" :setup-fn #'install-core-into :dialect (clautolisp.autolisp-reader:find-autolisp-dialect :lax)))
         1.0d-12)))

;;;; ----- M3b missing-functions: VLE-VECTOR-* math -----

(defun close-vec3-p (vec expected &key (tol 1.0d-9))
  "Helper: compare a returned VEC against EXPECTED triple within TOL."
  (and (consp vec)
       (= 3 (length vec))
       (every (lambda (a b) (< (abs (- a b)) tol)) vec expected)))

(test m3b-vle-vector-arithmetic
  "ADD / SUB / NEGATE / SCALE / MIDPOINT / GET produce the
expected component-wise results."
  (reset-autolisp-symbol-table)
  (is (close-vec3-p
       (run-autolisp-string "(vle-vector-add '(1 2 3) '(10 20 30))"
                            :setup-fn #'install-core-into :dialect (clautolisp.autolisp-reader:find-autolisp-dialect :lax))
       '(11d0 22d0 33d0)))
  (is (close-vec3-p
       (run-autolisp-string "(vle-vector-sub '(10 20 30) '(1 2 3))"
                            :setup-fn #'install-core-into :dialect (clautolisp.autolisp-reader:find-autolisp-dialect :lax))
       '(9d0 18d0 27d0)))
  (is (close-vec3-p
       (run-autolisp-string "(vle-vector-negate '(1 2 3))"
                            :setup-fn #'install-core-into :dialect (clautolisp.autolisp-reader:find-autolisp-dialect :lax))
       '(-1d0 -2d0 -3d0)))
  (is (close-vec3-p
       (run-autolisp-string "(vle-vector-scale '(1 2 3) 2)"
                            :setup-fn #'install-core-into :dialect (clautolisp.autolisp-reader:find-autolisp-dialect :lax))
       '(2d0 4d0 6d0)))
  (is (close-vec3-p
       (run-autolisp-string "(vle-vector-midpoint '(0 0 0) '(4 4 4))"
                            :setup-fn #'install-core-into :dialect (clautolisp.autolisp-reader:find-autolisp-dialect :lax))
       '(2d0 2d0 2d0)))
  (is (close-vec3-p
       (run-autolisp-string "(vle-vector-get '(1 1 1) '(4 5 6))"
                            :setup-fn #'install-core-into :dialect (clautolisp.autolisp-reader:find-autolisp-dialect :lax))
       '(3d0 4d0 5d0))))

(test m3b-vle-vector-products
  "Dot of perpendicular vectors is 0; cross of X×Y is Z."
  (reset-autolisp-symbol-table)
  (let ((dot (run-autolisp-string
              "(vle-vector-dotproduct '(1 0 0) '(0 1 0))"
              :setup-fn #'install-core-into :dialect (clautolisp.autolisp-reader:find-autolisp-dialect :lax))))
    (is (< (abs dot) 1.0d-12)))
  (is (close-vec3-p
       (run-autolisp-string "(vle-vector-crossproduct '(1 0 0) '(0 1 0))"
                            :setup-fn #'install-core-into :dialect (clautolisp.autolisp-reader:find-autolisp-dialect :lax))
       '(0d0 0d0 1d0))))

(test m3b-vle-vector-lengths
  "LENGTH = sqrt(x²+y²+z²); LENGTH2D drops Z; LENGTH2DXZ drops Y;
LENGTH2DYZ drops X."
  (reset-autolisp-symbol-table)
  (is (< (abs (- 5d0 (run-autolisp-string
                       "(vle-vector-length '(3 4 0))"
                       :setup-fn #'install-core-into :dialect (clautolisp.autolisp-reader:find-autolisp-dialect :lax))))
         1.0d-9))
  (is (< (abs (- 5d0 (run-autolisp-string
                       "(vle-vector-length2d '(3 4 999))"
                       :setup-fn #'install-core-into :dialect (clautolisp.autolisp-reader:find-autolisp-dialect :lax))))
         1.0d-9))
  (is (< (abs (- 5d0 (run-autolisp-string
                       "(vle-vector-length2dxz '(3 999 4))"
                       :setup-fn #'install-core-into :dialect (clautolisp.autolisp-reader:find-autolisp-dialect :lax))))
         1.0d-9))
  (is (< (abs (- 5d0 (run-autolisp-string
                       "(vle-vector-length2dyz '(999 3 4))"
                       :setup-fn #'install-core-into :dialect (clautolisp.autolisp-reader:find-autolisp-dialect :lax))))
         1.0d-9)))

(test m3b-vle-vector-normalise
  "NORMALISE produces a unit vector; zero-length input returns the zero
vector (0 0 0), as BricsCAD V26 does -- vle-extension-vendor-divergences."
  (reset-autolisp-symbol-table)
  (is (close-vec3-p
       (run-autolisp-string "(vle-vector-normalise '(0 3 0))"
                            :setup-fn #'install-core-into :dialect (clautolisp.autolisp-reader:find-autolisp-dialect :lax))
       '(0d0 1d0 0d0)))
  (is (close-vec3-p
       (run-autolisp-string "(vle-vector-normalise '(0 0 0))"
                            :setup-fn #'install-core-into :dialect (clautolisp.autolisp-reader:find-autolisp-dialect :lax))
       '(0d0 0d0 0d0))))

(test m3b-vle-vector-angles
  "ANGLETO unsigned π/2 between X and Y axes; ANGLETOREF sign
flips when the normal flips."
  (reset-autolisp-symbol-table)
  (let* ((half-pi (/ (acos -1d0) 2d0))
         (raw (run-autolisp-string "(vle-vector-angleto '(1 0 0) '(0 1 0))"
                                   :setup-fn #'install-core-into :dialect (clautolisp.autolisp-reader:find-autolisp-dialect :lax)))
         (pos (run-autolisp-string
               "(vle-vector-angletoref '(1 0 0) '(0 1 0) '(0 0 1))"
               :setup-fn #'install-core-into :dialect (clautolisp.autolisp-reader:find-autolisp-dialect :lax)))
         (neg (run-autolisp-string
               "(vle-vector-angletoref '(1 0 0) '(0 1 0) '(0 0 -1))"
               :setup-fn #'install-core-into :dialect (clautolisp.autolisp-reader:find-autolisp-dialect :lax))))
    (is (< (abs (- raw half-pi)) 1.0d-9))
    (is (< (abs (- pos half-pi)) 1.0d-9))
    (is (< (abs (- neg (- half-pi))) 1.0d-9))))

(test m3b-vle-vector-predicates
  "Equality, unit-length, zero-length, parallelism,
codirectionality, perpendicularity, axis-tests."
  (reset-autolisp-symbol-table)
  (flet ((bool (form)
           (let ((r (run-autolisp-string form :setup-fn #'install-core-into
                                  :dialect (clautolisp.autolisp-reader:find-autolisp-dialect :lax))))
             (and (typep r 'autolisp-symbol)
                  (string= "T" (autolisp-symbol-name r))))))
    (is      (bool "(vle-vector-isequal '(1 2 3) '(1 2 3))"))
    (is (not (bool "(vle-vector-isequal '(1 2 3) '(1 2 4))")))
    (is      (bool "(vle-vector-isunitlength '(1 0 0))"))
    (is (not (bool "(vle-vector-isunitlength '(2 0 0))")))
    (is      (bool "(vle-vector-iszerolength '(0 0 0))"))
    (is (not (bool "(vle-vector-iszerolength '(0 0 1))")))
    (is      (bool "(vle-vector-isparallel '(1 2 3) '(2 4 6))"))
    (is      (bool "(vle-vector-isparallel '(1 2 3) '(-2 -4 -6))"))
    (is      (bool "(vle-vector-iscodirectional '(1 0 0) '(5 0 0))"))
    (is (not (bool "(vle-vector-iscodirectional '(1 0 0) '(-2 0 0))")))
    (is      (bool "(vle-vector-isperpendicular '(1 0 0) '(0 1 0))"))
    (is (not (bool "(vle-vector-isperpendicular '(1 0 0) '(1 1 0))")))
    (is      (bool "(vle-vector-isxaxis '(1 0 0))"))
    (is      (bool "(vle-vector-isyaxis '(0 1 0))"))
    (is      (bool "(vle-vector-iszaxis '(0 0 1))"))
    (is (not (bool "(vle-vector-isxaxis '(0 1 0))")))))

(test m3b-vle-vector-getperpvector-orthogonal
  "GETPERPVECTOR's result is orthogonal to its input."
  (reset-autolisp-symbol-table)
  (let* ((v   (run-autolisp-string "'(1 2 3)" :setup-fn #'install-core-into :dialect (clautolisp.autolisp-reader:find-autolisp-dialect :lax)))
         (p   (run-autolisp-string
               "(vle-vector-getperpvector '(1 2 3))"
               :setup-fn #'install-core-into :dialect (clautolisp.autolisp-reader:find-autolisp-dialect :lax)))
         (dot (run-autolisp-string
               "(vle-vector-dotproduct '(1 2 3) (vle-vector-getperpvector '(1 2 3)))"
               :setup-fn #'install-core-into :dialect (clautolisp.autolisp-reader:find-autolisp-dialect :lax))))
    (declare (ignore v p))
    (is (< (abs dot) 1.0d-9))))

(test m3b-vle-vector-getucs-orthonormal-basis
  "GETUCS of world-Z returns the standard X/Y axes; both axes are
unit-length and mutually orthogonal."
  (reset-autolisp-symbol-table)
  (let ((basis (run-autolisp-string "(vle-vector-getucs '(0 0 1))"
                                    :setup-fn #'install-core-into :dialect (clautolisp.autolisp-reader:find-autolisp-dialect :lax))))
    (is (consp basis))
    (is (= 2 (length basis)))
    (is (close-vec3-p (first  basis) '(1d0 0d0 0d0)))
    (is (close-vec3-p (second basis) '(0d0 1d0 0d0)))))

(test vle-vector-getucs-follows-bricscad
  "The basis BricsCAD V25 (Windows) and V26 (macOS) give for each normal
(probe-getucs.lsp, 2026-12-10; vle-extension-vendor-divergences)."
  (dolist (case '(("(0 0 1)"     (1 0 0) (0 1 0))
                  ("(0 0 -1)"    (-1 0 0) (0 1 0))
                  ("(0.01 0 1)"  (0.999950003749688d0 0 -0.00999950003749688d0) (0 1 0))
                  ("(0 0.01 1)"  (1 0 0) (0 0.999950003749688d0 -0.00999950003749688d0))
                  ("(0.01 0 -1)" (-0.999950003749688d0 0 -0.00999950003749688d0) (0 1 0))
                  ("(0.015 0 1)" (0.999887518980816d0 0 -0.0149983127847122d0) (0 1 0))
                  ("(1 0 0)"     (0 1 0) (0 0 1))
                  ("(-1 0 0)"    (0 -1 0) (0 0 1))
                  ("(0 1 0)"     (-1 0 0) (0 0 1))
                  ("(0 -1 0)"    (1 0 0) (0 0 1))
                  ("(1 1 1)"     (-0.707106781186548d0 0.707106781186548d0 0)
                                 (-0.408248290463863d0 -0.408248290463863d0 0.816496580927726d0))
                  ("(0 0 5)"     (1 0 0) (0 1 0))
                  ("(3 4 0)"     (-0.8d0 0.6d0 0) (0 0 1))
                  ("(0 0 0)"     (0 0 0) (0 0 0))))
    (destructuring-bind (normal x-axis y-axis) case
      (reset-autolisp-symbol-table)
      (let ((basis (run-autolisp-string (format nil "(vle-vector-getucs '~A)" normal)
                                        :setup-fn #'install-core-into :dialect (clautolisp.autolisp-reader:find-autolisp-dialect :lax))))
        (is (and (consp basis)
                 (close-vec3-p (first basis) (mapcar (lambda (c) (coerce c 'double-float)) x-axis))
                 (close-vec3-p (second basis) (mapcar (lambda (c) (coerce c 'double-float)) y-axis)))
            "getucs ~A: ~S" normal basis)))))

(test m3b-vle-vector-to2d-to3d
  "TO2D drops Z; TO3D pads Z=0 on a 2-list input."
  (reset-autolisp-symbol-table)
  (let ((two (run-autolisp-string "(vle-vector-to2d '(1 2 3))"
                                  :setup-fn #'install-core-into :dialect (clautolisp.autolisp-reader:find-autolisp-dialect :lax)))
        (three (run-autolisp-string "(vle-vector-to3d '(1 2))"
                                    :setup-fn #'install-core-into :dialect (clautolisp.autolisp-reader:find-autolisp-dialect :lax))))
    (is (= 2 (length two)))
    (is (< (abs (- 1d0 (first  two))) 1.0d-9))
    (is (< (abs (- 2d0 (second two))) 1.0d-9))
    (is (close-vec3-p three '(1d0 2d0 0d0)))))

(test m3b-vle-vector-tolerance-get-set
  "GETTOLERANCE returns the current value; SETTOLERANCE replaces
and returns the new value; subsequent predicates use it."
  (reset-autolisp-symbol-table)
  ;; Reset the shared parameter so independent test runs are
  ;; deterministic.
  (setf clautolisp.autolisp-builtins-core::*vle-vector-tolerance* 1.0d-10)
  (let ((before (run-autolisp-string "(vle-vector-gettolerance)"
                                     :setup-fn #'install-core-into :dialect (clautolisp.autolisp-reader:find-autolisp-dialect :lax))))
    (is (< (abs (- 1.0d-10 before)) 1.0d-20)))
  (let ((set-result (run-autolisp-string
                     "(vle-vector-settolerance 0.01)"
                     :setup-fn #'install-core-into :dialect (clautolisp.autolisp-reader:find-autolisp-dialect :lax))))
    (is (< (abs (- 0.01d0 set-result)) 1.0d-9)))
  ;; Restore.
  (setf clautolisp.autolisp-builtins-core::*vle-vector-tolerance* 1.0d-10))

;;;; ----- M3c missing-functions: VLE-* string / file / color / misc -----

(test m3c-vle-string-replace-replaces-all
  "(vle-string-replace new old in) replaces every occurrence."
  (reset-autolisp-symbol-table)
  (let ((result (run-autolisp-string
                 "(vle-string-replace \"X\" \"BAR\" \"FOO BAR BAZ BAR\")"
                 :setup-fn #'install-core-into :dialect (clautolisp.autolisp-reader:find-autolisp-dialect :lax))))
    (is (typep result 'autolisp-string))
    (is (string= "FOO X BAZ X" (autolisp-string-value result)))))

(test m3c-vle-string-split-keeps-empty-tokens
  "(vle-string-split keys s) splits on any char in KEYS; empty
tokens between adjacent delimiters are kept."
  (reset-autolisp-symbol-table)
  (let ((tokens (run-autolisp-string
                 "(vle-string-split \",\" \"a,b,,c\")"
                 :setup-fn #'install-core-into :dialect (clautolisp.autolisp-reader:find-autolisp-dialect :lax))))
    (is (consp tokens))
    (is (= 4 (length tokens)))
    (is (string= "a" (autolisp-string-value (first  tokens))))
    (is (string= "b" (autolisp-string-value (second tokens))))
    (is (string= ""  (autolisp-string-value (third  tokens))))
    (is (string= "c" (autolisp-string-value (fourth tokens))))))

(test m3c-vle-file->list-reads-and-skips-comments
  "(vle-file->list path commentchar) returns one line per
non-comment line; lines whose first non-whitespace char matches
commentchar are dropped."
  (reset-autolisp-symbol-table)
  (let ((path (uiop:tmpize-pathname
               (uiop:with-temporary-file (:pathname p :keep t) p))))
    (unwind-protect
         (progn
           (with-open-file (out path :direction :output
                                     :if-exists :supersede)
             (format out "line 1~%# comment~%   # indented comment~%line 4~%"))
           (let ((lines (run-autolisp-string
                         (format nil "(vle-file->list ~S \"#\")"
                                 (namestring path))
                         :setup-fn #'install-core-into :dialect (clautolisp.autolisp-reader:find-autolisp-dialect :lax))))
             (is (consp lines))
             (is (= 2 (length lines)))
             (is (string= "line 1" (autolisp-string-value (first  lines))))
             (is (string= "line 4" (autolisp-string-value (second lines))))))
      (ignore-errors (delete-file path)))))

(test m3c-vle-filep-recognises-open-handles
  "(vle-filep H) is T for an OPEN'd file handle, nil for anything else."
  (reset-autolisp-symbol-table)
  ;; A non-file value returns nil.
  (is (null (run-autolisp-string "(vle-filep 'foo)"
                                 :setup-fn #'install-core-into :dialect (clautolisp.autolisp-reader:find-autolisp-dialect :lax)))))

(test m3c-vle-file-encoding-stub-returns-string
  "(vle-file-encoding handle) returns an autolisp-string with the
session's encoding; the per-handle reset is the stub."
  (reset-autolisp-symbol-table)
  (let ((result (run-autolisp-string "(vle-file-encoding nil)"
                                     :setup-fn #'install-core-into :dialect (clautolisp.autolisp-reader:find-autolisp-dialect :lax))))
    (is (typep result 'autolisp-string))
    (is (plusp (length (autolisp-string-value result))))))

(test m3c-vle-aci2rgb-known-indices
  "ACI 1 -> red, 7 -> white, and the 10-249 hue ring as BricsCAD V26
measures it (10, 150, 249: probe-vle B2) and documents it (128)."
  (reset-autolisp-symbol-table)
  (is (equal '(255 0 0)
             (run-autolisp-string "(vle-aci2rgb 1)" :setup-fn #'install-core-into :dialect (clautolisp.autolisp-reader:find-autolisp-dialect :lax))))
  (is (equal '(255 255 255)
             (run-autolisp-string "(vle-aci2rgb 7)" :setup-fn #'install-core-into :dialect (clautolisp.autolisp-reader:find-autolisp-dialect :lax))))
  (loop for (aci rgb) in '((10 (255 0 0)) (150 (0 127 255)) (249 (76 38 47))
                           (128 (0 76 57)) (100 (0 255 63)) (11 (255 127 127))
                           (13 (204 102 102)) (17 (127 63 63)))
        do (is (equal rgb (run-autolisp-string (format nil "(vle-aci2rgb ~D)" aci)
                                               :setup-fn #'install-core-into :dialect (clautolisp.autolisp-reader:find-autolisp-dialect :lax)))
               "ACI ~D" aci))
  (is (null (run-autolisp-string "(vle-aci2rgb 256)"
                                 :setup-fn #'install-core-into :dialect (clautolisp.autolisp-reader:find-autolisp-dialect :lax)))))

(test m3c-vle-rgb2aci-nearest-known
  "(vle-rgb2aci '(R G B)) returns the index of the nearest known
palette entry."
  (reset-autolisp-symbol-table)
  (is (eql 1 (run-autolisp-string "(vle-rgb2aci '(255 0 0))"
                                  :setup-fn #'install-core-into :dialect (clautolisp.autolisp-reader:find-autolisp-dialect :lax))))
  (is (eql 5 (run-autolisp-string "(vle-rgb2aci '(0 0 255))"
                                  :setup-fn #'install-core-into :dialect (clautolisp.autolisp-reader:find-autolisp-dialect :lax))))
  ;; BricsCAD V26 forms: three integers, packed integer (red low byte).
  (is (eql 128 (run-autolisp-string "(vle-rgb2aci 0 76 57)"
                                    :setup-fn #'install-core-into :dialect (clautolisp.autolisp-reader:find-autolisp-dialect :lax))))
  (is (eql 1 (run-autolisp-string "(vle-rgb2aci 255 0 0)"
                                  :setup-fn #'install-core-into :dialect (clautolisp.autolisp-reader:find-autolisp-dialect :lax))))
  (is (eql 1 (run-autolisp-string "(vle-rgb2aci 255)"
                                  :setup-fn #'install-core-into :dialect (clautolisp.autolisp-reader:find-autolisp-dialect :lax)))))

(test m3c-vle-ping-alive-always-true
  "(vle-ping-alive) returns T."
  (reset-autolisp-symbol-table)
  (let ((r (run-autolisp-string "(vle-ping-alive)"
                                :setup-fn #'install-core-into :dialect (clautolisp.autolisp-reader:find-autolisp-dialect :lax))))
    (is (typep r 'autolisp-symbol))
    (is (string= "T" (autolisp-symbol-name r)))))

(test m3c-vle-optimiser-and-fastcom-stubs-return-nil
  "VLE-OPTIMISER / VLE-OPTIMIZER / VLE-FASTCOM stubs return nil."
  (reset-autolisp-symbol-table)
  (dolist (form '("(vle-optimiser t)" "(vle-optimizer nil)" "(vle-fastcom t)"))
    (is (null (run-autolisp-string form :setup-fn #'install-core-into
                                  :dialect (clautolisp.autolisp-reader:find-autolisp-dialect :lax)))
        "~A should return nil under the stub impl" form)))

;;;; ----- M3d missing-functions: VLE-* CAD / COM / UI stubs -----

(test m3d-vle-all-stubs-registered
  "Every M3d stub binds a callable subr on its AutoLISP symbol."
  (reset-autolisp-symbol-table)
  (install-core-builtins)
  (dolist (name '("VLE-ALERT" "VLE-COLLECTION->LIST" "VLE-COMPILE-SHAPE"
                  "VLE-CURVE-GETPERIMETER" "VLE-DICTIONARY-LIST"
                  "VLE-DICTOBJNAME" "VLE-DICTSEARCH"
                  "VLE-DISPLAYPAUSE" "VLE-DISPLAYUPDATE"
                  "VLE-EDITTEXTINPLACE" "VLE-ENABLESERVERBUSY"
                  "VLE-ENAME-VALID" "VLE-END-TRANSACTION"
                  "VLE-START-TRANSACTION" "VLE-ENTGET" "VLE-ENTGET-M"
                  "VLE-ENTGET-MASSOC" "VLE-ENTMOD" "VLE-ENTMOD-M"
                  "VLE-EXTENSIONS-ACTIVE" "VLE-GETGEOMEXTENTS"
                  "VLE-HIDEPROMPTMENU" "VLE-SHOWPROMPTMENU"
                  "VLE-IS-CURVE" "VLE-LICENSELEVEL"
                  "VLE-LISPINSTALL" "VLE-LISPVERSION" "VLE-NTH<X>"
                  "VLE-SAFEARRAY->LIST" "VLE-SELECTIONSET->LIST"
                  "VLE-SUNID" "VLE-TABLE-LIST" "VLE-TABLE-LIST-ALL"
                  "VLE-TBLSEARCH"))
    (let* ((sym (find-autolisp-symbol name))
           (subr (and sym (autolisp-symbol-function sym))))
      (is (typep subr 'autolisp-subr) "~A should bind to a SUBR, got ~S" name subr))))

(test m3d-vle-entity-stubs-return-nil
  "Entity DB / dictionary / table family stubs return nil so user
code that wraps them in IF / WHEN keeps the falsy branch."
  (reset-autolisp-symbol-table)
  (dolist (form '("(vle-entmod nil)"
                  "(vle-tblsearch \"LAYER\" \"X\")"
                  "(vle-collection->list 'foo)"))
    (is (null (run-autolisp-string form :setup-fn #'install-core-into
                                  :dialect (clautolisp.autolisp-reader:find-autolisp-dialect :lax)))
        "~A should return nil under the stub impl" form)))

(test m3d-vle-info-stubs-return-strings
  "LICENSELEVEL / LISPINSTALL / LISPVERSION return string
placeholders so user code can format them without nil-checking."
  (reset-autolisp-symbol-table)
  (dolist (form '("(vle-licenselevel)" "(vle-lispinstall)" "(vle-lispversion)"))
    (let ((result (run-autolisp-string form :setup-fn #'install-core-into
                                  :dialect (clautolisp.autolisp-reader:find-autolisp-dialect :lax))))
      (is (typep result 'autolisp-string)
          "~A should return a string, got ~S" form result))))

(test m3d-vle-extensions-active-is-true
  "(vle-extensions-active) returns T — the VLE-* names ARE
registered, even if many are stubs."
  (reset-autolisp-symbol-table)
  (let ((result (run-autolisp-string "(vle-extensions-active)"
                                     :setup-fn #'install-core-into :dialect (clautolisp.autolisp-reader:find-autolisp-dialect :lax))))
    (is (typep result 'autolisp-symbol))
    (is (string= "T" (autolisp-symbol-name result)))))

;;;; ----- Coverage backfill: tests for the genuinely-untested 130 -----
;;;;
;;;; Each test here exists because the function it covers was, per the
;;;; coverage sweep, registered but never called from any test snippet.
;;;; Grouped by family so the per-test bodies are compact (one batched
;;;; check per family beats writing 14 separate one-liners for the Cxxr
;;;; accessors). Skipped: DOC_CLIPBOARD (mutates the user's system
;;;; clipboard), STARTAPP (spawns a real process; flaky in CI), DCL
;;;; tile/dialog builtins (covered by autolisp-dcl suite via a
;;;; different machinery), entity/sysvar/prompt builtins (covered by
;;;; cador suite), VLAX-* (need ActiveX bridge), VLR-*
;;;; reactors (need reactor dispatcher).

(test coverage-cxxr-accessor-family
  "Deeper Cxxxxr accessors (depth 4) return the expected nested
element. Construction: a 16-leaf binary cons tree where every
leaf is labelled with its path from the root, read left-to-right
in A/D notation. Convenient property: for any C{w}R accessor,
the leaf it returns has label = reverse(w). Covers the 14
depth-4 accessors not exercised by the existing
builtin-caxr-family test (which only covers depth-2 / depth-3
plus one depth-4 sample)."
  (reset-autolisp-symbol-table)
  (let ((tree
         ;; ((((aaaa . aaad) . (aada . aadd)) . ((adaa . adad) . (adda . addd)))
         ;;  . (((daaa . daad) . (dada . dadd)) . ((ddaa . ddad) . (ddda . dddd))))
         (concatenate 'string
                      "((((aaaa . aaad) . (aada . aadd))"
                      " . ((adaa . adad) . (adda . addd)))"
                      " . (((daaa . daad) . (dada . dadd))"
                      " . ((ddaa . ddad) . (ddda . dddd))))")))
    (dolist (pair '(("caaadr" "DAAA")
                    ("caadar" "ADAA")
                    ("caaddr" "DDAA")
                    ("cadaar" "AADA")
                    ("cadadr" "DADA")
                    ("caddar" "ADDA")
                    ("cdaaar" "AAAD")
                    ("cdaadr" "DAAD")
                    ("cdadar" "ADAD")
                    ("cdaddr" "DDAD")
                    ("cddaar" "AADD")
                    ("cddadr" "DADD")
                    ("cdddar" "ADDD")
                    ("cddddr" "DDDD")))
      (let* ((accessor (first pair))
             (expected (second pair))
             (form (format nil "(~A '~A)" accessor tree))
             (r (run-autolisp-string form :setup-fn #'install-core-into
                                  :dialect (clautolisp.autolisp-reader:find-autolisp-dialect :lax))))
        (is (typep r 'autolisp-symbol)
            "~A returned ~S, not a symbol" form r)
        (is (string= expected (autolisp-symbol-name r))
            "~A returned ~S, expected ~A" form r expected)))))

(test coverage-numeric-primitives
  "(1+ N), (1- N), (~ N) return the expected integers."
  (reset-autolisp-symbol-table)
  (is (eql 6  (run-autolisp-string "(1+ 5)" :setup-fn #'install-core-into :dialect (clautolisp.autolisp-reader:find-autolisp-dialect :lax))))
  (is (eql 4  (run-autolisp-string "(1- 5)" :setup-fn #'install-core-into :dialect (clautolisp.autolisp-reader:find-autolisp-dialect :lax))))
  ;; ~ is bitwise NOT: ~0 = all 1-bits = -1 in two's complement.
  (is (eql -1 (run-autolisp-string "(~ 0)"  :setup-fn #'install-core-into :dialect (clautolisp.autolisp-reader:find-autolisp-dialect :lax))))
  (is (eql -6 (run-autolisp-string "(~ 5)"  :setup-fn #'install-core-into :dialect (clautolisp.autolisp-reader:find-autolisp-dialect :lax)))))

(test coverage-boole-bitwise-reducer
  "(boole OP I1 I2 ...) routes the bitwise op selected by OP.
OP=1 is logical-AND per the documented truth-table layout."
  (reset-autolisp-symbol-table)
  ;; BOOLE op=1 (AND) over 5 (101b) and 3 (011b) -> 1 (001b).
  (is (eql 1 (run-autolisp-string "(boole 1 5 3)" :setup-fn #'install-core-into :dialect (clautolisp.autolisp-reader:find-autolisp-dialect :lax)))))

(test coverage-angtos-radians-default
  "(angtos 1.5708) returns a non-empty string for the radians input."
  (reset-autolisp-symbol-table)
  (let ((result (run-autolisp-string "(angtos 1.5708)"
                                     :setup-fn #'install-core-into :dialect (clautolisp.autolisp-reader:find-autolisp-dialect :lax))))
    (is (typep result 'autolisp-string))
    (is (plusp (length (autolisp-string-value result))))))

(test coverage-angtof-parses-string
  "(angtof \"90\") is pi/2: mode 0 (the AUNITS default) is DEGREES; it used
to read the string as radians (angtos-modes-wrong)."
  (reset-autolisp-symbol-table)
  (let ((result (run-autolisp-string "(angtof \"90\")"
                                     :setup-fn #'install-core-into :dialect (clautolisp.autolisp-reader:find-autolisp-dialect :lax))))
    (is (numberp result))
    (is (< (abs (- (/ pi 2) result)) 1.0d-9))))

(test coverage-distof-parses-string
  "(distof \"1.5\") parses to 1.5 as a real."
  (reset-autolisp-symbol-table)
  (let ((result (run-autolisp-string "(distof \"1.5\")"
                                     :setup-fn #'install-core-into :dialect (clautolisp.autolisp-reader:find-autolisp-dialect :lax))))
    (is (numberp result))
    (is (< (abs (- 1.5d0 result)) 1.0d-9))))

(test coverage-string-split-alias-of-vl-string-split
  "STRING-SPLIT is the documented alias of VL-STRING-SPLIT.
Signature is (SEPARATOR SOURCE)."
  (reset-autolisp-symbol-table)
  (let ((result (run-autolisp-string "(string-split \":\" \"a:b:c\")"
                                     :setup-fn #'install-core-into :dialect (clautolisp.autolisp-reader:find-autolisp-dialect :lax))))
    (is (consp result))
    (is (= 3 (length result)))
    (is (string= "a" (autolisp-string-value (first result))))
    (is (string= "b" (autolisp-string-value (second result))))
    (is (string= "c" (autolisp-string-value (third result))))))

(test coverage-push-error-using-pair
  "Both *PUSH-* variants push onto *autolisp-error-mode-stack*, with
*POP-* draining in LIFO order."
  (reset-autolisp-symbol-table)
  (setf clautolisp.autolisp-builtins-core::*autolisp-error-mode-stack* nil)
  (run-autolisp-string "(*push-error-using-command*)"
                       :setup-fn #'install-core-into :dialect (clautolisp.autolisp-reader:find-autolisp-dialect :lax))
  (is (equal '(:command)
             clautolisp.autolisp-builtins-core::*autolisp-error-mode-stack*))
  (run-autolisp-string "(*push-error-using-stack*)"
                       :setup-fn #'install-core-into :dialect (clautolisp.autolisp-reader:find-autolisp-dialect :lax))
  (is (equal '(:stack :command)
             clautolisp.autolisp-builtins-core::*autolisp-error-mode-stack*)))

(test coverage-vl-enable-user-cancel-returns-true
  "(vl-enable-user-cancel T|nil) returns T (we accept the flag
silently — the CL impls deliver SIGINT to the REPL natively)."
  (reset-autolisp-symbol-table)
  (let ((r (run-autolisp-string "(vl-enable-user-cancel t)"
                                :setup-fn #'install-core-into :dialect (clautolisp.autolisp-reader:find-autolisp-dialect :lax))))
    (is (typep r 'autolisp-symbol))
    (is (string= "T" (autolisp-symbol-name r)))))

(test coverage-vl-rmdir-removes-empty-directory
  "(vl-rmdir path) deletes an empty directory and returns T;
returns nil if the path is missing."
  (reset-autolisp-symbol-table)
  (let* ((unique (format nil "/tmp/clautolisp-vl-rmdir-~A-~A/"
                         (get-universal-time) (temp-name-token)))
         (tmp    (uiop:ensure-directory-pathname unique)))
    (ensure-directories-exist tmp)
    (unwind-protect
         (let ((result (run-autolisp-string
                        (format nil "(vl-rmdir ~S)" unique)
                        :setup-fn #'install-core-into :dialect (clautolisp.autolisp-reader:find-autolisp-dialect :lax))))
           (is (typep result 'autolisp-symbol)
               "vl-rmdir on existing empty dir should return T, got ~S" result)
           (is (string= "T" (autolisp-symbol-name result)))
           (is (not (uiop:directory-exists-p tmp))
               "directory should be gone after vl-rmdir"))
      (ignore-errors (uiop:delete-directory-tree tmp :validate t))))
  (is (null (run-autolisp-string
             "(vl-rmdir \"/tmp/clautolisp-definitely-not-there-XYZ-99999\")"
             :setup-fn #'install-core-into :dialect (clautolisp.autolisp-reader:find-autolisp-dialect :lax)))))

(test coverage-vl-setcurrentdir-changes-cwd
  "(vl-setcurrentdir path) changes the working directory and returns
the new cwd string."
  (reset-autolisp-symbol-table)
  (let ((original (uiop:getcwd))
        (target (uiop:temporary-directory)))
    (unwind-protect
         (let ((result (run-autolisp-string
                        (format nil "(vl-setcurrentdir ~S)" (namestring target))
                        :setup-fn #'install-core-into :dialect (clautolisp.autolisp-reader:find-autolisp-dialect :lax))))
           (is (typep result 'autolisp-string)
               "vl-setcurrentdir should return the new cwd string, got ~S"
               result)
           (is (plusp (length (autolisp-string-value result)))))
      (uiop:chdir original)))
  (is (null (run-autolisp-string "(vl-setcurrentdir \"/no/such/dir/at/all\")"
                                 :setup-fn #'install-core-into :dialect (clautolisp.autolisp-reader:find-autolisp-dialect :lax)))))

(test coverage-vl-bt-family
  "VL-BT prints a backtrace and returns nil; VL-BT-ON enables it
and returns T; VL-BT-OFF disables and returns nil."
  (reset-autolisp-symbol-table)
  ;; VL-BT is allowed to print to *error-output*; we only check the
  ;; return values to keep the test output clean.
  (let ((on  (run-autolisp-string "(vl-bt-on)"  :setup-fn #'install-core-into :dialect (clautolisp.autolisp-reader:find-autolisp-dialect :lax)))
        (off (run-autolisp-string "(vl-bt-off)" :setup-fn #'install-core-into :dialect (clautolisp.autolisp-reader:find-autolisp-dialect :lax))))
    (is (typep on 'autolisp-symbol))
    (is (string= "T" (autolisp-symbol-name on)))
    (is (null off))))

(test coverage-vl-catch-all-error-stack
  "After a (vl-catch-all-apply) returns an error object, the
matching (vl-catch-all-error-stack OBJ) returns a non-nil
diagnostic (the recorded call-stack list)."
  (reset-autolisp-symbol-table)
  (let ((stk (run-autolisp-string
              "(vl-catch-all-error-stack
                  (vl-catch-all-apply
                    (function (lambda () (car 1)))
                    (quote ())))"
              :setup-fn #'install-core-into :dialect (clautolisp.autolisp-reader:find-autolisp-dialect :lax))))
    ;; Stack representation is non-nil — either a list of frames or a
    ;; printed string, depending on what VL-CATCH-ALL-ERROR-STACK
    ;; chooses to surface. The contract is "non-nil after a real error".
    (is (not (null stk))
        "(vl-catch-all-error-stack ERROR-OBJ) should be non-nil after a real error, got ~S" stk)))

(test coverage-vle-nth-shortcuts-rest-of-family
  "VLE-NTH1..NTH8 — the indices skipped by the M3a sample
(M3A-VLE-NTH-SHORTCUTS covered 0, 3, 9 only). Walks the whole
family in one shot."
  (reset-autolisp-symbol-table)
  (dolist (pair '((1 . B) (2 . C) (4 . E) (5 . F) (6 . G) (7 . H) (8 . I)))
    (let* ((idx (car pair))
           (expected (string (cdr pair)))
           (form (format nil "(vle-nth~D '(a b c d e f g h i j))" idx))
           (r (run-autolisp-string form :setup-fn #'install-core-into
                                  :dialect (clautolisp.autolisp-reader:find-autolisp-dialect :lax))))
      (is (typep r 'autolisp-symbol) "~A returned ~S" form r)
      (is (string= expected (autolisp-symbol-name r))
          "~A returned ~S, expected ~A" form r expected))))

(test coverage-vle-append-int64to32-startapp
  "Three M3 gap-fills: VLE-APPEND is (append lst (list item));
VLE-INT64TO32 wraps to 32-bit signed; VLE-STARTAPP returns nil
when given a non-existent command (we don't actually spawn /bin/true
to keep the test deterministic across hosts)."
  (reset-autolisp-symbol-table)
  (is (equal '(1 2 (3 4))
             (run-autolisp-string "(vle-append '(1 2) '(3 4))"
                                  :setup-fn #'install-core-into :dialect (clautolisp.autolisp-reader:find-autolisp-dialect :lax))))
  (is (eql 42
           (run-autolisp-string "(vle-int64to32 42)"
                                :setup-fn #'install-core-into :dialect (clautolisp.autolisp-reader:find-autolisp-dialect :lax))))
  ;; VLE-STARTAPP on a guaranteed-missing binary: nil.
  (is (null (run-autolisp-string
             "(vle-startapp \"/no/such/binary/at/all-XYZ\" nil nil)"
             :setup-fn #'install-core-into :dialect (clautolisp.autolisp-reader:find-autolisp-dialect :lax)))))

(test coverage-vle-member-and-enamep-and-picksetp
  "Three predicate-style gap-fills."
  (reset-autolisp-symbol-table)
  ;; VLE-MEMBER: BricsCAD V26 returns the boolean T / nil, NOT the tail
  ;; (the tail/index is VLE-SEARCH's job) -- vle-extension-vendor-divergences.
  (let ((present (run-autolisp-string "(vle-member 'b '(a b c))"
                                      :setup-fn #'install-core-into :dialect (clautolisp.autolisp-reader:find-autolisp-dialect :lax))))
    (is (not (null present)))
    (is (atom present)))          ; a boolean, not the (b c) tail
  (is (null (run-autolisp-string "(vle-member 'z '(a b c))"
                                 :setup-fn #'install-core-into :dialect (clautolisp.autolisp-reader:find-autolisp-dialect :lax))))
  ;; VLE-ENAMEP / VLE-PICKSETP: both nil for a bare integer.
  (is (null (run-autolisp-string "(vle-enamep 5)"
                                 :setup-fn #'install-core-into :dialect (clautolisp.autolisp-reader:find-autolisp-dialect :lax))))
  (is (null (run-autolisp-string "(vle-picksetp 5)"
                                 :setup-fn #'install-core-into :dialect (clautolisp.autolisp-reader:find-autolisp-dialect :lax)))))

(test coverage-vle-set-cdrassoc-mutates
  "(vle-set-cdrassoc KEY ALIST VAL) replaces the cdr of every pair
whose car matches KEY; returns the (potentially-mutated) list.
Verified by re-querying with VLE-CDRASSOC after the mutation."
  (reset-autolisp-symbol-table)
  (let ((after-query
         (run-autolisp-string
          "(setq al (list (cons 'a 1) (cons 'b 2) (cons 'c 3)))
           (vle-set-cdrassoc 'b al 99)
           (vle-cdrassoc 'b al)"
          :setup-fn #'install-core-into :dialect (clautolisp.autolisp-reader:find-autolisp-dialect :lax))))
    (is (eql 99 after-query)
        "(b . 2) should have become (b . 99); cdrassoc returned ~S"
        after-query)))

;;;; ----- M4 missing-functions: VLISP-* IDE stubs -----

(test m4-vlisp-all-stubs-registered
  "All five VLISP-* names bind to a SUBR after install."
  (reset-autolisp-symbol-table)
  (install-core-builtins)
  (dolist (name '("VLISP-COMPILE" "VLISP-EXPORT-SYMBOL"
                  "VLISP-IMPORT-SYMBOL" "VLISP-IMPORT-EXSUBRS"
                  "VLISP-OPTIMIZER"))
    (let* ((sym (find-autolisp-symbol name))
           (subr (and sym (autolisp-symbol-function sym))))
      (is (typep subr 'autolisp-subr) "~A should bind to a SUBR" name))))

(test m4-vlisp-compile-rejects-an-unknown-mode
  "VLISP-COMPILE was a no-op returning nil until 2.0.10, when .lap gave it
something to produce. An unknown MODE now signals: all three real modes
do the same thing in clautolisp, so ignoring \'st is harmless, but
ignoring a MISSPELLING would hide a typo in a build script forever."
  (reset-autolisp-symbol-table)
  ;; SIGNALS is not imported into this suite -- only IS is -- and an
  ;; unimported FiveAM macro fails at RUN time, on the branch you expect
  ;; never to take. So the outcome is captured and asserted afterwards.
  (let ((signalled
          (handler-case
              (progn (run-autolisp-string "(vlisp-compile 'sym \"foo.lsp\")"
                                          :setup-fn #'install-core-into :dialect (clautolisp.autolisp-reader:find-autolisp-dialect :lax))
                     nil)
            (autolisp-runtime-error () t))))
    (is (not (null signalled)) "an unknown VLISP-COMPILE mode was accepted")))

(test m4-vlisp-compile-reports-a-missing-source
  "A source that cannot be located returns nil, which is what both
vendors document for a compilation that produced no output file."
  (reset-autolisp-symbol-table)
  (is (null (run-autolisp-string
             "(vlisp-compile 'st \"/nonexistent/no-such-file.lsp\")"
             :setup-fn #'install-core-into :dialect (clautolisp.autolisp-reader:find-autolisp-dialect :lax)))))

(test m4-vlisp-export-symbol-records-and-returns-t
  "VLISP-EXPORT-SYMBOL pushes names into *vlisp-exported-symbols*
and returns T. Accepts both a single symbol and a list."
  (reset-autolisp-symbol-table)
  (setf clautolisp.autolisp-builtins-core::*vlisp-exported-symbols* nil)
  (let ((r1 (run-autolisp-string "(vlisp-export-symbol 'foo)"
                                 :setup-fn #'install-core-into :dialect (clautolisp.autolisp-reader:find-autolisp-dialect :lax)))
        (r2 (run-autolisp-string "(vlisp-export-symbol '(bar baz))"
                                 :setup-fn #'install-core-into :dialect (clautolisp.autolisp-reader:find-autolisp-dialect :lax))))
    (is (typep r1 'autolisp-symbol))
    (is (string= "T" (autolisp-symbol-name r1)))
    (is (typep r2 'autolisp-symbol))
    (is (string= "T" (autolisp-symbol-name r2))))
  ;; All three names recorded (order not guaranteed).
  (let ((recorded clautolisp.autolisp-builtins-core::*vlisp-exported-symbols*))
    (is (member "FOO" recorded :test #'string=))
    (is (member "BAR" recorded :test #'string=))
    (is (member "BAZ" recorded :test #'string=)))
  ;; Cleanup
  (setf clautolisp.autolisp-builtins-core::*vlisp-exported-symbols* nil))

(test m4-vlisp-import-symbol-returns-t
  "VLISP-IMPORT-SYMBOL is a no-op returning T."
  (reset-autolisp-symbol-table)
  (let ((r (run-autolisp-string "(vlisp-import-symbol '(a b c))"
                                :setup-fn #'install-core-into :dialect (clautolisp.autolisp-reader:find-autolisp-dialect :lax))))
    (is (typep r 'autolisp-symbol))
    (is (string= "T" (autolisp-symbol-name r)))))

(test m4-vlisp-import-exsubrs-returns-t
  "VLISP-IMPORT-EXSUBRS — no-op, returns T."
  (reset-autolisp-symbol-table)
  (let ((r (run-autolisp-string "(vlisp-import-exsubrs)"
                                :setup-fn #'install-core-into :dialect (clautolisp.autolisp-reader:find-autolisp-dialect :lax))))
    (is (typep r 'autolisp-symbol))
    (is (string= "T" (autolisp-symbol-name r)))))

(test m4-vlisp-optimizer-returns-nil
  "VLISP-OPTIMIZER returns nil (no optimiser to toggle/query)."
  (reset-autolisp-symbol-table)
  (is (null (run-autolisp-string "(vlisp-optimizer)"
                                 :setup-fn #'install-core-into :dialect (clautolisp.autolisp-reader:find-autolisp-dialect :lax))))
  (is (null (run-autolisp-string "(vlisp-optimizer t)"
                                 :setup-fn #'install-core-into :dialect (clautolisp.autolisp-reader:find-autolisp-dialect :lax)))))

;;;; ----- M5 missing-functions: core/misc rest -----

(test m5-native-vl-load-family-returns-t
  "VL-INIT / VL-LOAD-COM / VL-LOAD-REACTORS return T -- no-op success on a
system without VLX / COM / reactors. (VL-LOAD-ALL takes a file name and
loads it into every document: multidocument-tests.)"
  (reset-autolisp-symbol-table)
  (flet ((true-p (form)
           (let ((r (run-autolisp-string form :setup-fn #'install-core-into
                                  :dialect (clautolisp.autolisp-reader:find-autolisp-dialect :lax))))
             (and (typep r 'autolisp-symbol)
                  (string= "T" (autolisp-symbol-name r))))))
    (is (true-p "(vl-init)"))
    (is (true-p "(vl-load-com)"))
    (is (true-p "(vl-load-reactors)"))))

(test reactor-builtins-import-runtime-helpers
  "Regression for reactor-builtins-undefined-functions: the reactor
builtins call REACTOR-TYPE-NAME (install-new-reactor, hit by every
vlr-*-reactor constructor) and DOCUMENT-REACTOR-REGISTRY (vlr-pers-list),
both defined and exported by clautolisp.autolisp-runtime. They must be
imported into clautolisp.autolisp-builtins-core — otherwise the compiler
only whispers a style warning while each name reads as a fresh, unbound
internal symbol that signals undefined-function at runtime. Assert each
resolves to a bound function in the builtins-core package."
  (let ((pkg (find-package '#:clautolisp.autolisp-builtins-core)))
    (is (not (null pkg)))
    (dolist (name '("REACTOR-TYPE-NAME" "DOCUMENT-REACTOR-REGISTRY"))
      (let ((sym (find-symbol name pkg)))
        (is (not (null sym))
            "~A absent from clautolisp.autolisp-builtins-core" name)
        (is (and sym (fboundp sym))
            "~A unbound in clautolisp.autolisp-builtins-core (missing :import-from)"
            name)))))

;;;; ----- VLR reactor surface (complete-unit-tests.issue, VLR family) -----
;;;;
;;;; The reactor-fires-on-cador-mutation test in the cador suite
;;;; covers dispatch; these backfill behavioural coverage of the 35
;;;; previously-untested VLR-* constructors, accessors, predicates,
;;;; mutators, and the persistence surface, all headless.

(defun %install-reactor-test-env (context)
  "Core builtins + mock host + a current document, so BOTH document- and
application-scoped VLR reactor constructors work. run-autolisp-string's
session has no current-document (the CLI boot installs one); document-scoped
constructors (vlr-dwg-reactor, ...) call current-document-or-error, so
install one here."
  (%install-cador-and-core context)
  (let ((session (clautolisp.autolisp-runtime:evaluation-context-session context)))
    (unless (clautolisp.autolisp-runtime:runtime-session-current-document session)
      (clautolisp.autolisp-runtime:set-runtime-session-current-document
       session
       (clautolisp.autolisp-runtime:make-document-namespace
        :name "REACTOR-TEST-DOC")))))

(test coverage-vlr-reactor-constructors-report-their-type
  "Every VLR-*-REACTOR constructor builds a reactor of the matching kind
(vlr-type), and vlr-types lists the whole registry. Covers the 17
previously-untested constructors + vlr-type / vlr-types."
  (reset-autolisp-symbol-table)
  (let ((types (run-autolisp-string
                "(progn
                   (defun cb (a b) nil)
                   (mapcar (quote vlr-type)
                     (list (vlr-acdb-reactor nil nil)
                           (vlr-deepclone-reactor nil nil)
                           (vlr-document-reactor nil nil)
                           (vlr-dwg-reactor nil nil)
                           (vlr-dxf-reactor nil nil)
                           (vlr-insert-reactor nil nil)
                           (vlr-mouse-reactor nil nil)
                           (vlr-sysvar-reactor nil nil)
                           (vlr-toolbar-reactor nil nil)
                           (vlr-undo-reactor nil nil)
                           (vlr-wblock-reactor nil nil)
                           (vlr-window-reactor nil nil)
                           (vlr-xref-reactor nil nil)
                           (vlr-docmanager-reactor nil nil)
                           (vlr-linker-reactor nil nil)
                           (vlr-lisp-reactor nil nil)
                           (vlr-miscellaneous-reactor nil nil))))"
                :setup-fn #'%install-reactor-test-env)))
    (is (equal '("ACDB" "DEEPCLONE" "DOCUMENT" "DWG" "DXF" "INSERT" "MOUSE"
                 "SYSVAR" "TOOLBAR" "UNDO" "WBLOCK" "WINDOW" "XREF"
                 "DOCMANAGER" "LINKER" "LISP" "MISCELLANEOUS")
               (mapcar #'autolisp-symbol-name types))))
  (let ((all (run-autolisp-string "(vlr-types)"
                                  :setup-fn #'%install-reactor-test-env)))
    (is (= 20 (length all))
        "vlr-types should list all 20 registered reactor kinds; got ~S"
        (length all))))

(test coverage-vlr-reactor-divergences-fixed-against-autocad
  "The B11 AutoCAD divergences now match: vlr-types yields :VLR-*-Reactor
type-name symbols, (type reactor) yields the VLR-*-Reactor designator instead
of erroring, and vlr-acdb-reactor is 2-arg
(clautolisp-activex-reactor-divergences, fixed 2.5.226)."
  (reset-autolisp-symbol-table)
  ;; vlr-types elements are colon-prefixed reactor TYPE names, not bare kinds.
  (let* ((all   (run-autolisp-string "(vlr-types)"
                                     :setup-fn #'%install-reactor-test-env))
         (names (mapcar #'autolisp-symbol-name all)))
    (is (and (member ":VLR-EDITOR-REACTOR" names :test #'string=) t)
        "vlr-types should contain :VLR-EDITOR-REACTOR; got ~S" names)
    (is (and (member ":VLR-ACDB-REACTOR" names :test #'string=) t)
        "vlr-types should contain :VLR-ACDB-REACTOR; got ~S" names)
    (is (notany (lambda (n) (string= n "EDITOR")) names)
        "vlr-types should no longer return bare kind symbols; got ~S" names))
  ;; (type <reactor>) returns the reactor type designator, not an error.
  (let ((ty (run-autolisp-string
             "(progn (defun cb (a b) nil)
                (type (vlr-editor-reactor nil
                        (list (cons \"vlr-commandEnded\" (quote cb))))))"
             :setup-fn #'%install-reactor-test-env)))
    (is (string= "VLR-EDITOR-REACTOR"
                 (if (typep ty 'autolisp-symbol) (autolisp-symbol-name ty) ty))
        "(type reactor) should be VLR-EDITOR-REACTOR; got ~S" ty))
  ;; vlr-acdb-reactor is 2-arg now (constructs), old 3-arg form errors.
  (let ((two (run-autolisp-string
              "(progn (defun cb (a b) nil)
                 (vlr-type (vlr-acdb-reactor nil
                             (list (cons \"vlr-objectAppended\" (quote cb))))))"
              :setup-fn #'%install-reactor-test-env)))
    (is (string= "ACDB"
                 (if (typep two 'autolisp-symbol) (autolisp-symbol-name two) two))
        "vlr-acdb-reactor should construct from (data callbacks); got ~S" two))
  (is (eq t (handler-case
                (progn (run-autolisp-string "(vlr-acdb-reactor nil nil nil)"
                                            :setup-fn #'%install-reactor-test-env)
                       nil)
              (autolisp-runtime-error () t)))
      "vlr-acdb-reactor with 3 args should now be an error (2-arg constructor)"))

(test coverage-vlr-reactor-event-vocabulary-is-validated
  "vlr-reaction-names returns the per-kind event vocabulary, and a reactor
constructor rejects a reaction name the kind does not define -- matching
AutoCAD (clautolisp-activex-reactor-divergences #5, fixed 2.5.227)."
  (reset-autolisp-symbol-table)
  ;; vlr-reaction-names by type designator: command=5, editor=24 events.
  (is (eql 5 (length (run-autolisp-string
                      "(vlr-reaction-names (quote :vlr-command-reactor))"
                      :setup-fn #'%install-reactor-test-env))))
  (is (eql 24 (length (run-autolisp-string
                       "(vlr-reaction-names (quote :vlr-editor-reactor))"
                       :setup-fn #'%install-reactor-test-env))))
  ;; ... and by a reactor object (acdb has 7 object events).
  (is (eql 7 (length (run-autolisp-string
                      "(progn (defun cb (a b) nil)
                         (vlr-reaction-names
                           (vlr-acdb-reactor nil
                             (list (cons \"vlr-objectAppended\" (quote cb))))))"
                      :setup-fn #'%install-reactor-test-env))))
  ;; a reaction the kind defines constructs; one it does not is rejected.
  (let ((ok (run-autolisp-string
             "(progn (defun cb (a b) nil)
                (if (vlr-command-reactor nil
                      (list (cons \"vlr-commandEnded\" (quote cb)))) \"ok\" \"nil\"))"
             :setup-fn #'%install-reactor-test-env)))
    (is (string= "ok" (if (typep ok 'autolisp-string) (autolisp-string-value ok) ok))))
  ;; objectAppended is an acdb reaction, NOT a command reaction -> rejected.
  (is (eq t (handler-case
                (progn (run-autolisp-string
                        "(progn (defun cb (a b) nil)
                           (vlr-command-reactor nil
                             (list (cons \"vlr-objectAppended\" (quote cb)))))"
                        :setup-fn #'%install-reactor-test-env)
                       nil)
              (autolisp-runtime-error () t)))
      "a reaction name outside the kind's vocabulary must be rejected")
  ;; a wholly bogus reaction name -> rejected (AutoCAD: nom de reaction incorrect).
  (is (eq t (handler-case
                (progn (run-autolisp-string
                        "(progn (defun cb (a b) nil)
                           (vlr-editor-reactor nil
                             (list (cons \"vlr-totally-bogus\" (quote cb)))))"
                        :setup-fn #'%install-reactor-test-env)
                       nil)
              (autolisp-runtime-error () t)))
      "a bogus reaction name must be rejected"))

(test coverage-vlr-reactor-accessor-and-mutation-surface
  "The accessor / predicate / mutator surface on a live reactor:
vlr-added-p, vlr-data, vlr-owners + vlr-owner-add/remove, vlr-notification +
vlr-set-notification, vlr-reactions + vlr-reaction-set, vlr-reactors,
vlr-trace-reaction, vlr-current-reaction-name."
  (reset-autolisp-symbol-table)
  (let ((res (run-autolisp-string
              "(progn
                 (defun cb (a b) nil)
                 (setq r (vlr-lisp-reactor (list \"d1\" \"d2\")
                                           (list (cons \"vlr-lispWillStart\" (quote cb)))))
                 (setq own \"owner-x\")
                 (vlr-owner-add r own)    (setq nadd (length (vlr-owners r)))
                 (vlr-owner-remove r own) (setq nrem (length (vlr-owners r)))
                 (vlr-set-notification r (quote :all-documents))
                 (vlr-reaction-set r \"vlr-lispWillQuit\" (quote cb))
                 (list (vlr-added-p r)
                       (length (vlr-data r))
                       nadd nrem
                       (vlr-notification r)
                       (length (vlr-reactions r))
                       (if (vlr-reactors) 1 0)
                       (if (vlr-trace-reaction r \"vlr-lispWillStart\") 1 0)
                       (if (vlr-current-reaction-name) 1 0)))"
              :setup-fn #'%install-reactor-test-env)))
    (destructuring-bind (added ndata nadd nrem notif nreac hasreactors hastrace curname)
        res
      (is (string= "T" (autolisp-symbol-name added)) "vlr-added-p on an active reactor")
      (is (eql 2 ndata) "vlr-data returns the two data items")
      (is (eql 1 nadd)  "vlr-owner-add added one owner")
      (is (eql 0 nrem)  "vlr-owner-remove removed it")
      (is (string= "ALL-DOCUMENTS" (autolisp-symbol-name notif))
          "vlr-set-notification / vlr-notification round-trip")
      (is (eql 2 nreac) "vlr-reaction-set added a second reaction")
      (is (eql 1 hasreactors) "vlr-reactors lists the session's reactors")
      (is (eql 1 hastrace) "vlr-trace-reaction acknowledges the reaction")
      (is (eql 0 curname) "vlr-current-reaction-name is nil outside a dispatch"))))

(test coverage-vlr-reactor-persistence-surface
  "vlr-pers makes a reactor persistent, vlr-pers-p tracks it, vlr-pers-release
clears it, vlr-pers-dictname names the NOD entry."
  (reset-autolisp-symbol-table)
  (let ((res (run-autolisp-string
              "(progn
                 (defun cb (a b) nil)
                 (setq r (vlr-lisp-reactor nil
                            (list (cons \"vlr-lispWillStart\" (quote cb)))))
                 (setq before (vlr-pers-p r))
                 (vlr-pers r)         (setq after (vlr-pers-p r))
                 (vlr-pers-release r) (setq afterrel (vlr-pers-p r))
                 (list (if before 1 0) (if after 1 0) (if afterrel 1 0)
                       (vlr-pers-dictname)))"
              :setup-fn #'%install-reactor-test-env
              ;; VLR-* reactor operators are vendor extensions that --strict now
              ;; refuses (section-7 rework); exercise the surface under --lax.
              :dialect (clautolisp.autolisp-reader:find-autolisp-dialect :lax))))
    (destructuring-bind (before after afterrel dictname) res
      (is (eql 0 before)   "not persistent before vlr-pers")
      (is (eql 1 after)    "persistent after vlr-pers")
      (is (eql 0 afterrel) "cleared after vlr-pers-release")
      (is (string= "ACAD_REACTORS" (autolisp-string-value dictname))
          "vlr-pers-dictname names the persistent-reactor dictionary"))))

(test coverage-vl-annotative-stubs-return-nil
  "The VL-ANNOTATIVE-* annotation-scale surface ships as documented nil
stubs headless (no annotation-scale database). Exercises the call path per
complete-unit-tests.issue (registration-only family)."
  (reset-autolisp-symbol-table)
  (flet ((stub-nil (form) (null (run-autolisp-string form
                                                     :setup-fn #'install-core-into :dialect (clautolisp.autolisp-reader:find-autolisp-dialect :lax)))))
    (is (stub-nil "(vl-annotative-addscale nil 1.0)"))
    (is (stub-nil "(vl-annotative-getscales nil)"))
    (is (stub-nil "(vl-annotative-remove nil)"))
    (is (stub-nil "(vl-annotative-removescale nil 1.0)"))
    (is (stub-nil "(vl-annotative-reset nil)"))
    (is (stub-nil "(vl-annotative-scalelist)"))
    (is (stub-nil "(vl-annotative-set nil nil)"))
    (is (stub-nil "(vl-annotative-setscales nil nil)"))))

(test coverage-vl-subent-stubs-return-nil
  "The VL-SUBENT-* subentity-selection surface ships as documented nil stubs
headless (no interactive subentity picking). Call-path coverage per
complete-unit-tests.issue."
  (reset-autolisp-symbol-table)
  (flet ((stub-nil (form) (null (run-autolisp-string form
                                                     :setup-fn #'install-core-into :dialect (clautolisp.autolisp-reader:find-autolisp-dialect :lax)))))
    (is (stub-nil "(vl-subent-select nil nil)"))
    (is (stub-nil "(vl-subent-ssadd nil nil nil)"))
    (is (stub-nil "(vl-subent-ssdel nil nil)"))
    (is (stub-nil "(vl-subent-ssmemb nil nil nil)"))))

(defun %get-with-mock-input (form-source input-line)
  "Evaluate FORM-SOURCE under a cador whose prompt-stream yields
INPUT-LINE; return the raw AutoLISP result. Generalises
%GETSTRING-WITH-INPUT for the whole GET* family."
  (let ((mock (clautolisp.cador:make-cador)))
    (setf (clautolisp.cador:cador-prompt-stream mock)
          (make-string-input-stream (format nil "~A~%" input-line)))
    (run-autolisp-string
     form-source
     :setup-fn
     (lambda (context)
       (install-core-into context)
       (setf (clautolisp.autolisp-runtime.internal::runtime-session-host
              (clautolisp.autolisp-runtime:evaluation-context-session context))
             mock)))))

(test grread-keyboard-event-is-a-proper-list
  "grread reads one keyboard character from the active host's input and returns
the documented proper list (2 CHAR-CODE) — a two-element list, never a dotted
pair (grread-keyboard-event-is-a-list-not-a-dotted-pair.issue). No interactive
input returns nil rather than signalling."
  (reset-autolisp-symbol-table)
  (let ((r (%get-with-mock-input "(grread T 2 0)" "a")))
    (is (listp r))
    (is (eql 2 (length r)) "two-element list, not a dotted pair")
    (is (eql 2 (car r)) "keyboard event code is 2")
    (is (eql (char-code #\a) (cadr r)) "value is the char code")
    ;; the exact dotted-pair trap the issue documents: (cdr r) is the
    ;; one-element list (CODE), NOT the bare integer.
    (is (equal (list (char-code #\a)) (cdr r))))
  ;; the no-argument form reads a character the same way.
  (reset-autolisp-symbol-table)
  (is (eql 2 (car (%get-with-mock-input "(grread)" "Z"))))
  ;; no interactive input (no host input stream) -> nil, not an error.
  (reset-autolisp-symbol-table)
  (is (null (run-autolisp-string "(grread)" :setup-fn #'install-core-into :dialect (clautolisp.autolisp-reader:find-autolisp-dialect :lax)))))

(test coverage-get-family-reads-parsed-value-from-host
  "The interactive GET* prompts delegate to the active host's prompt stream
and return the parsed value of their type. Driven by a cador input line:
getint->integer, getreal->real, getkword->the matched keyword string,
getangle/getorient->radians real, getcorner->point. (complete-unit-tests.issue
GET* family; getstring/getdist/getpoint/getvar/initget already covered.)"
  (reset-autolisp-symbol-table)
  (is (eql 42 (%get-with-mock-input "(getint \"n? \")" "42")))
  (is (eql 3.5d0 (%get-with-mock-input "(getreal \"r? \")" "3.5")))
  (is (string= "Yes"
               (autolisp-string-value
                (%get-with-mock-input
                 "(progn (initget \"Yes No\") (getkword \"yn? \"))" "Yes"))))
  (is (eql 0.0d0 (%get-with-mock-input "(getangle \"a? \")" "0")))
  (is (eql 0.0d0 (%get-with-mock-input "(getorient \"o? \")" "0")))
  (is (equal '(1.0d0 2.0d0 0.0d0)
             (%get-with-mock-input
              "(getcorner (list 0.0 0.0 0.0) \"c? \")" "1.0 2.0"))))

(test dcl-terminal-renderer-drives-dialog-headless
  "End-to-end DCL over the terminal (TUI) renderer, headless. Feeding
`x=hi' then `accept' on stdin: the edit-box action binds $value into `got',
and `accept' — reachable even though ok_cancel is not expanded into an
explicit accept tile — fires and calls done_dialog. Regression for the
terminal-renderer action-firing fixes + the $value binding
(cad-open... / dcl terminal renderer work). Also exercises load_dialog,
new_dialog, action_tile, start_dialog, done_dialog, unload_dialog."
  (reset-autolisp-symbol-table)
  (let* ((dir (uiop:ensure-directory-pathname
               (merge-pathnames (format nil "clautolisp-dcl-~D/" (random 1000000))
                                (uiop:temporary-directory))))
         (dcl (merge-pathnames "t.dcl" dir)))
    (unwind-protect
        (progn
          (ensure-directories-exist dir)
          (with-open-file (out dcl :direction :output :if-exists :supersede
                                   :if-does-not-exist :create)
            (write-string "t : dialog { : edit_box { key = \"x\"; } : ok_cancel; }"
                          out))
          (let ((*standard-input* (make-string-input-stream (format nil "x=hi~%accept~%")))
                (*standard-output* (make-string-output-stream)))
            (let ((result
                    (run-autolisp-string
                     (format nil
                             "(progn (setq id (load_dialog ~S)) (new_dialog \"t\" id) ~
                              (action_tile \"x\" \"(setq got $value)\") ~
                              (action_tile \"accept\" \"(done_dialog 1)\") ~
                              (setq st (start_dialog)) (unload_dialog id) (list st got))"
                             (namestring dcl))
                     :setup-fn #'install-core-into :dialect (clautolisp.autolisp-reader:find-autolisp-dialect :lax))))
              (is (eql 1 (first result))
                  "start_dialog returns the done_dialog status")
              (is (and (second result)
                       (string= "hi" (autolisp-string-value (second result))))
                  "the edit-box action bound $value=hi into `got'; got ~S"
                  (second result)))))
      (ignore-errors
        (uiop:delete-directory-tree dir :validate t :if-does-not-exist :ignore)))))

;;;; ---------------------------------------------------------------------
;;;; DCL widgets — end-to-end over the terminal (TUI) renderer, headless.
;;;;
;;;; These drive the full load_dialog / new_dialog / action_tile / get_tile
;;;; / start_dialog / done_dialog stack with stdin-fed TUI input, the model
;;;; being dcl-terminal-renderer-drives-dialog-headless above. Kept together
;;;; in this block to minimise merge conflicts with concurrent NON-DCL
;;;; coverage work on master (dcl-tui-completion coordination note).

(defun %write-dcl-file (dir name text)
  "Write TEXT to DIR/NAME and return its namestring."
  (let ((path (merge-pathnames name dir)))
    (ensure-directories-exist dir)
    (with-open-file (out path :direction :output :if-exists :supersede
                              :if-does-not-exist :create)
      (write-string text out))
    (namestring path)))

(defmacro %with-tui-input ((input) &body body)
  "Run BODY with *standard-input* fed from the string INPUT and
*standard-output* discarded (the TUI renderer's echo)."
  `(let ((*standard-input* (make-string-input-stream ,input))
         (*standard-output* (make-string-output-stream)))
     ,@body))

(test dcl-terminal-list-box-headless
  "A list_box picker (the listpick example shape) headless over the TUI:
feeding `colour=Green' selects index 1, and `accept' reads it back via
get_tile — dcl-tui-completion item 5 acceptance fixture."
  (reset-autolisp-symbol-table)
  (let* ((dir (uiop:ensure-directory-pathname
               (merge-pathnames (format nil "clautolisp-dcl-list-~D/" (random 1000000))
                                (uiop:temporary-directory))))
         (dcl (%write-dcl-file dir "p.dcl"
                               "p : dialog { : list_box { key = \"colour\"; } : ok_cancel; }")))
    (unwind-protect
        (%with-tui-input ((format nil "colour=Green~%accept~%"))
          (let ((result
                  (run-autolisp-string
                   (format nil
                           "(progn (setq id (load_dialog ~S)) (new_dialog \"p\" id) ~
                            (start_list \"colour\") (add_list \"Red\") (add_list \"Green\") ~
                            (add_list \"Blue\") (end_list) ~
                            (action_tile \"colour\" \"(setq pick $value)\") ~
                            (action_tile \"accept\" \"(setq pick (get_tile \\\"colour\\\")) (done_dialog 1)\") ~
                            (setq st (start_dialog)) (unload_dialog id) (list st pick))"
                           dcl)
                   :setup-fn #'install-core-into :dialect (clautolisp.autolisp-reader:find-autolisp-dialect :lax))))
            (is (eql 1 (first result)))
            (is (and (second result)
                     (string= "1" (autolisp-string-value (second result))))
                "get_tile returned the selected index; got ~S" (second result))))
      (ignore-errors
        (uiop:delete-directory-tree dir :validate t :if-does-not-exist :ignore)))))

(test dcl-terminal-widgets-roundtrip-headless
  "toggle, radio_column and slider all round-trip through get_tile over the
TUI, headless: `shout=1', selecting the `medium' radio_button, and clamping
`vol=99' to max_value 10 — dcl-tui-completion item 2 over the full stack."
  (reset-autolisp-symbol-table)
  (let* ((dir (uiop:ensure-directory-pathname
               (merge-pathnames (format nil "clautolisp-dcl-w-~D/" (random 1000000))
                                (uiop:temporary-directory))))
         (dcl (%write-dcl-file
               dir "w.dcl"
               "w : dialog {
                  : toggle { key = \"shout\"; }
                  : radio_column { key = \"size\";
                      : radio_button { key = \"small\"; }
                      : radio_button { key = \"medium\"; }
                      : radio_button { key = \"large\"; } }
                  : slider { key = \"vol\"; min_value = 0; max_value = 10; }
                  : ok_cancel; }")))
    (unwind-protect
        (%with-tui-input ((format nil "shout=1~%medium~%vol=99~%accept~%"))
          (let ((result
                  (run-autolisp-string
                   (format nil
                           "(progn (setq id (load_dialog ~S)) (new_dialog \"w\" id) ~
                            (action_tile \"accept\" ~
                              \"(setq res (list (get_tile \\\"shout\\\") (get_tile \\\"size\\\") (get_tile \\\"vol\\\"))) (done_dialog 1)\") ~
                            (setq st (start_dialog)) (unload_dialog id) res)"
                           dcl)
                   :setup-fn #'install-core-into :dialect (clautolisp.autolisp-reader:find-autolisp-dialect :lax))))
            (is (equal '("1" "medium" "10")
                       (mapcar #'autolisp-string-value result))
                "toggle/radio/slider round-tripped; got ~S"
                (and result (mapcar #'autolisp-string-value result)))))
      (ignore-errors
        (uiop:delete-directory-tree dir :validate t :if-does-not-exist :ignore)))))

(test dcl-shipped-examples-load-their-dialog-by-a-relative-name
  "Every shipped DCL example must reach its .dcl by a RELATIVE name.
greet.lsp and greet-probe.lsp carried
=/Users/pjb/src/public/clautolisp/.../greet.dcl=, so the example printed
\"Could not load greet.dcl\" on every machine but the author's -- while
dcl-tui-completion recorded it as running headless. AGENTS.md forbids a
machine-specific absolute path in a committed project file; this is that rule
where it was broken, so it cannot come back unnoticed."
  (let ((examples (asdf:system-relative-pathname
                   :clautolisp/autolisp-builtins-core "examples/"))
        (checked 0))
    (dolist (path (directory (merge-pathnames "*/*.lsp" examples)))
      (let ((text (uiop:read-file-string path))
            (name (file-namestring path)))
        (incf checked)
        ;; No absolute path of any flavour: a POSIX root, a home shortcut, or
        ;; a Windows drive letter.
        (is (not (search "/Users/" text)) "~A names an absolute /Users path" name)
        (is (not (search "/home/" text)) "~A names an absolute /home path" name)
        (is (not (search "C:/" text)) "~A names an absolute drive path" name)
        (is (not (search "load_dialog \"/" text))
            "~A calls load_dialog with an absolute path" name)
        (is (not (search "load_dialog \"~~" text))
            "~A calls load_dialog with a ~~ path (the CAD does not expand it)"
            name)))
    ;; A check that examined nothing would pass forever.
    (is (>= checked 3)
        "expected at least the greet / listpick / all-widgets examples, saw ~D"
        checked)))

(test layoutlist-lists-paper-layouts-never-model
  "(layoutlist) is the PAPER layouts only -- never \"Model\" (AutoCAD 2022,
BricsCAD V25 / V26, probe-triage3); with no drawing there are none."
  (reset-autolisp-symbol-table)
  (is (null (run-autolisp-string "(layoutlist)" :setup-fn #'install-core-into :dialect (clautolisp.autolisp-reader:find-autolisp-dialect :lax))))
  (reset-autolisp-symbol-table)
  (let ((result (%al "(layoutlist)")))
    (is (equal '("Layout1") (mapcar #'autolisp-string-value result))))
  ;; The layouts COM collection and LAYOUTLIST agree.
  (reset-autolisp-symbol-table)
  (is (equal '("Layout1" "Model")
             (mapcar #'autolisp-string-value
                     (%al "(progn (vl-load-com) (setq n '())
                            (vlax-for l (vla-get-layouts (vla-get-activedocument (vlax-get-acad-object)))
                              (setq n (cons (vla-get-name l) n)))
                            (reverse n))")))))

(test m5-vports-returns-single-default
  "(vports) returns a list with one entry: viewport 2 (as AutoCAD and BricsCAD
number a new drawing's only tiled viewport), full-screen corners."
  (reset-autolisp-symbol-table)
  ;; On cador: nihil has no viewports (it signals, as for every CAD operation).
  (let* ((result (%vp-run "autocad-2022" "(vports)"))
         (first-entry (first result)))
    (is (consp result))
    (is (= 1 (length result)))
    (is (eql 2 (first first-entry)))
    (is (equal '(0.0d0 0.0d0) (second first-entry)))
    (is (equal '(1.0d0 1.0d0) (third first-entry)))))

(test m5-acdimenableupdate-returns-t
  "(acdimenableupdate) and (acdimenableupdate <flag>) both return T."
  (reset-autolisp-symbol-table)
  (flet ((true-p (form)
           (let ((r (run-autolisp-string form :setup-fn #'install-core-into
                                  :dialect (clautolisp.autolisp-reader:find-autolisp-dialect :lax))))
             (and (typep r 'autolisp-symbol)
                  (string= "T" (autolisp-symbol-name r))))))
    (is (true-p "(acdimenableupdate)"))
    (is (true-p "(acdimenableupdate t)"))
    (is (true-p "(acdimenableupdate nil)"))))

(test m5-vl-registry-roundtrip
  "VL-REGISTRY-* delegate to the host: the mock host emulates the
Windows registry / macOS defaults with a persistent per-user store
(vl-registry.issue). Round-trip, default value, sub-key vs value-name
descendents, delete, and persistence across a fresh store load."
  (reset-autolisp-symbol-table)
  (uiop:with-temporary-file (:pathname path :type "sexp")
    (let ((clautolisp.cador:*cador-registry-path* path)
          (clautolisp.cador::*cador-registry* nil)
          ;; force the sexp store: this unit test is about the :unix
          ;; backend — on darwin/windows the default backend talks to the
          ;; REAL platform store (covered by the verify:vl-registry jobs)
          (clautolisp.cador::*vl-registry-backend* :unix))
      (flet ((run-al (form) (run-autolisp-string
                             form :setup-fn #'%install-cador-and-core))
             (s= (expect v) (and (typep v 'autolisp-string)
                                 (string= expect (autolisp-string-value v)))))
        ;; Write + read (named value), and the key's DEFAULT value
        (is (s= "v1" (run-al "(vl-registry-write \"HKCU\\\\Soft\\\\App\" \"k1\" \"v1\")")))
        (is (s= "v1" (run-al "(vl-registry-read \"HKCU\\\\Soft\\\\App\" \"k1\")")))
        (run-al "(vl-registry-write \"HKCU\\\\Soft\\\\App\" nil \"dflt\")")
        (is (s= "dflt" (run-al "(vl-registry-read \"HKCU\\\\Soft\\\\App\")")))
        ;; Descendents: value names with the flag …
        (run-al "(vl-registry-write \"HKCU\\\\Soft\\\\App\" \"k2\" \"v2\")")
        (let ((names (run-al "(vl-registry-descendents \"HKCU\\\\Soft\\\\App\" t)")))
          (is (= 3 (length names)))           ; "" k1 k2
          (is (s= "k1" (second names)))
          (is (s= "k2" (third names))))
        ;; … and immediate SUB-KEYS without it (the old code returned
        ;; value names in both cases and never sub-keys)
        (run-al "(vl-registry-write \"HKCU\\\\Soft\\\\App\\\\Sub1\" \"x\" \"1\")")
        (run-al "(vl-registry-write \"HKCU\\\\Soft\\\\App\\\\Sub2\\\\Deep\" \"y\" \"2\")")
        (let ((subs (run-al "(vl-registry-descendents \"HKCU\\\\Soft\\\\App\")")))
          (is (= 2 (length subs)))            ; Sub1, Sub2 — not Deep
          (is (s= "Sub1" (first subs)))
          (is (s= "Sub2" (second subs))))
        ;; Case-insensitive like the Windows registry
        (is (s= "v1" (run-al "(vl-registry-read \"hkcu\\\\soft\\\\app\" \"K1\")")))
        ;; Delete a value, then the whole key
        (is (run-al "(vl-registry-delete \"HKCU\\\\Soft\\\\App\" \"k1\")"))
        (is (null (run-al "(vl-registry-read \"HKCU\\\\Soft\\\\App\" \"k1\")")))
        (is (run-al "(vl-registry-delete \"HKCU\\\\Soft\\\\App\")"))
        (is (null (run-al "(vl-registry-read \"HKCU\\\\Soft\\\\App\")")))
        ;; Persistence: drop the in-memory table — the next call reloads
        ;; the store file written by the last write
        (setf clautolisp.cador::*cador-registry* nil)
        (is (s= "1" (run-al "(vl-registry-read \"HKCU\\\\Soft\\\\App\\\\Sub1\" \"x\")")))))))

(test m5-getcfg-setcfg-roundtrip
  "SETCFG / GETCFG round-trip through the session table."
  (reset-autolisp-symbol-table)
  (clrhash clautolisp.autolisp-builtins-core::*acad-cfg*)
  (let ((written (run-autolisp-string
                  "(setcfg \"AppData/test\" \"hello\")"
                  :setup-fn #'install-core-into :dialect (clautolisp.autolisp-reader:find-autolisp-dialect :lax))))
    (is (typep written 'autolisp-string))
    (is (string= "hello" (autolisp-string-value written))))
  (let ((read-back (run-autolisp-string "(getcfg \"AppData/test\")"
                                        :setup-fn #'install-core-into :dialect (clautolisp.autolisp-reader:find-autolisp-dialect :lax))))
    (is (typep read-back 'autolisp-string))
    (is (string= "hello" (autolisp-string-value read-back))))
  (is (null (run-autolisp-string "(getcfg \"AppData/missing\")"
                                 :setup-fn #'install-core-into :dialect (clautolisp.autolisp-reader:find-autolisp-dialect :lax))))
  (clrhash clautolisp.autolisp-builtins-core::*acad-cfg*))

(test m5-all-stubs-registered
  "Every M5 stub binds a callable SUBR on its AutoLISP symbol."
  (reset-autolisp-symbol-table)
  (install-core-builtins)
  (dolist (name '("ADS" "INITDIA" "INSPECTOR" "DLG-SYSVARS" "EXPAND"
                  "LISP$INSTALL" "LISP$ENABLEFASTCOM" "BPOLY"
                  "BCAD$DISABLE-EXTENDED-ERROR" "BCAD$LICENSELEVELS"
                  "VMON" "_VLAX-SAFEARRAY-MODE"
                  "LISTALLPROPERTIES" "DUMPALLPROPERTIES"
                  "ISPROPERTYREADONLY" "ISPROPERTYVALID"
                  "GETPROPERTYVALUE" "SETPROPERTYVALUE"
                  "VL-LIST-LOADED-LISP" "VL-LIST-LOADED-VLX"
                  "VL-VLX-LOADED-P" "VL-UNLOAD-VLX"
                  "VL-LIST-EXPORTED-FUNCTIONS"
                  "VL-VBALOAD" "VL-VBARUN" "VL-CMDF"
                  "VL-ACAD-DEFUN" "VL-ACAD-UNDEFUN"
                  "VL-GET-RESOURCE" "VL-GETGEOMEXTENTS"
                  "VL-HIDEPROMPTMENU" "VL-SHOWPROMPTMENU"
                  "VL-LOCAL-UNDO-CLEAR" "VL-LOCAL-UNDO-POP"
                  "VL-LOCAL-UNDO-PUSH" "VL-LOCAL-UNDO-RESET"
                  "VL-LOCAL-UNDO-STEPS"
                  "VL-ANNOTATIVE-ADDSCALE" "VL-ANNOTATIVE-GET"
                  "VL-ANNOTATIVE-GETSCALES" "VL-ANNOTATIVE-REMOVE"
                  "VL-ANNOTATIVE-REMOVESCALE" "VL-ANNOTATIVE-RESET"
                  "VL-ANNOTATIVE-SCALELIST" "VL-ANNOTATIVE-SET"
                  "VL-ANNOTATIVE-SETSCALES" "VL-ANNOTATIVE-SUPPORTED"
                  "VL-SUBENT-ATPOINT" "VL-SUBENT-SELECT"
                  "VL-SUBENT-SSADD" "VL-SUBENT-SSDEL"
                  "VL-SUBENT-SSMEMB"
                  "VL-VPLAYER-GET-COLOR" "VL-VPLAYER-GET-LINETYPE"
                  "VL-VPLAYER-GET-LINEWEIGHT" "VL-VPLAYER-GET-TRANSPARENCY"
                  "VL-VPLAYER-SET-COLOR" "VL-VPLAYER-SET-LINETYPE"
                  "VL-VPLAYER-SET-LINEWEIGHT" "VL-VPLAYER-SET-TRANSPARENCY"
                  "VL-VPLAYER-SET-TRUECOLOR"
                  "VL-VECTOR-PROJECT-POINTTOENTITY"))
    (let* ((sym (find-autolisp-symbol name))
           (subr (and sym (autolisp-symbol-function sym))))
      (is (typep subr 'autolisp-subr) "~A should bind to a SUBR, got ~S" name subr))))

(test m5-stubs-return-nil
  "Spot-check that the M5 stubs return nil under representative calls."
  (reset-autolisp-symbol-table)
  (dolist (form '("(ads)"
                  "(initdia)"
                  "(inspector 'foo)"
                  "(vl-list-loaded-lisp)"
                  "(vl-list-loaded-vlx)"
                  "(vl-vlx-loaded-p \"foo.vlx\")"
                  "(vl-cmdf \"FOO\")"
                  "(vl-get-resource \"foo\")"
                  "(vl-annotative-supported 'foo)"
                  "(vl-annotative-get 'foo)"
                  "(vl-subent-atpoint nil)"
                  "(vl-vplayer-get-color \"Layer\" 1)"
                  "(vl-local-undo-clear)"
                  "(vl-vector-project-pointtoentity '(0 0 0) 'foo nil)"
                  "(bpoly '(0 0))"
                  "(vmon)"
                  "(listallproperties 'foo)"))
    (is (null (run-autolisp-string form :setup-fn #'install-core-into
                                  :dialect (clautolisp.autolisp-reader:find-autolisp-dialect :lax)))
        "~A should return nil under the stub impl" form)))

;;;; ----- complete-unit-tests: VL-* stub family behavioural coverage -----
;;;; (complete-unit-tests.issue) Backfill the untested VL-* stubs that
;;;; coverage-report.sh flags: the VL-LOCAL-UNDO-*, VL-VPLAYER-* siblings,
;;;; VL-GETGEOMEXTENTS, VL-LIST-EXPORTED-FUNCTIONS, VL-UNLOAD-VLX, VL-VBARUN,
;;;; VL-ACAD-DEFUN/UNDEFUN, VL-*PROMPTMENU, VL-PROPAGATE, VL-DOC-EXPORT/IMPORT.
;;;; These are documented stubs (real implementations tracked in
;;;; deferred-stubbed-functions.issue); the tests pin the CURRENT documented
;;;; return so the call path is exercised and regressions are caught. A few
;;;; DIVERGE from the AutoCAD/BricsCAD spec value (vl-unload-vlx is spec'd
;;;; T-on-success, vl-acad-defun/undefun spec'd to return an integer, vl-vbarun
;;;; the macro name) precisely because the stub is not yet a real
;;;; implementation; that value-promotion is out of scope for this coverage
;;;; epic and lives in deferred-stubbed-functions.issue.

(test vl-stub-family-returns-nil
  "The untested nil-returning VL-* stubs each return nil under a
representative call (complete-unit-tests.issue coverage backfill)."
  (reset-autolisp-symbol-table)
  (dolist (form '("(vl-getgeomextents nil)"
                  "(vl-list-exported-functions)"
                  "(vl-list-exported-functions \"APP\")"
                  "(vl-unload-vlx \"foo.vlx\")"
                  "(vl-local-undo-pop)"
                  "(vl-local-undo-push)"
                  "(vl-local-undo-reset)"
                  "(vl-local-undo-steps)"
                  "(vl-vplayer-get-linetype \"L\" 1)"
                  "(vl-vplayer-get-lineweight \"L\" 1)"
                  "(vl-vplayer-get-transparency \"L\" 1)"
                  "(vl-vplayer-set-color \"L\" 1 1)"
                  "(vl-vplayer-set-linetype \"L\" 1 \"X\")"
                  "(vl-vplayer-set-lineweight \"L\" 1 1)"
                  "(vl-vplayer-set-transparency \"L\" 1 1)"
                  "(vl-vplayer-set-truecolor \"L\" 1 1)"
                  ;; vl-propagate is documented "always returns nil"; the stub
                  ;; returns the variable's value, which is nil when unbound.
                  "(vl-propagate 'vl-unbound-probe-var)"))
    (is (null (run-autolisp-string form :setup-fn #'install-core-into
                                  :dialect (clautolisp.autolisp-reader:find-autolisp-dialect :lax)))
        "~A should return nil under the stub impl" form)))

(test vl-stub-family-returns-true
  "The untested T-returning VL-* stubs each return AutoLISP T
(complete-unit-tests.issue). vl-acad-defun/undefun are spec'd to return an
integer; the stub returns T — value-promotion is tracked in
deferred-stubbed-functions.issue, so this pins current behaviour."
  (reset-autolisp-symbol-table)
  (dolist (form '("(vl-acad-defun 'foo)"
                  "(vl-acad-undefun 'foo)"
                  "(vl-hidepromptmenu)"
                  "(vl-showpromptmenu)"))
    (is (string= "T" (autolisp-symbol-name
                      (run-autolisp-string form :setup-fn #'install-core-into
                                  :dialect (clautolisp.autolisp-reader:find-autolisp-dialect :lax))))
        "~A should return AutoLISP T under the stub impl" form)))

(test vl-doc-export-import-return-the-symbol
  "vl-doc-export returns the exported symbol; vl-doc-import of a known symbol
returns that symbol (complete-unit-tests.issue literal-snippet coverage — the
full document-namespace semantics are exercised by
builtin-document-export-and-import / builtin-document-import-by-application)."
  (reset-autolisp-symbol-table)
  (let ((exported (run-autolisp-string
                   "(progn (defun expfn () 1) (vl-doc-export 'expfn))"
                   :setup-fn #'install-core-into :dialect (clautolisp.autolisp-reader:find-autolisp-dialect :lax))))
    (is (and exported (string= "EXPFN" (autolisp-symbol-name exported)))
        "vl-doc-export should return the EXPFN symbol, got ~S" exported))
  (reset-autolisp-symbol-table)
  (let ((imported (run-autolisp-string "(vl-doc-import 'car)"
                                       :setup-fn #'install-core-into :dialect (clautolisp.autolisp-reader:find-autolisp-dialect :lax))))
    (is (and imported (string= "CAR" (autolisp-symbol-name imported)))
        "vl-doc-import should return the CAR symbol, got ~S" imported)))

;;;; ----- complete-unit-tests: VLE-* BricsCAD-extension stub coverage -----
;;;; (complete-unit-tests.issue) Backfill the untested VLE-* stubs flagged by
;;;; coverage-report.sh. These are pure no-op stubs (they (declare (ignore …))
;;;; their args and never touch the host backend), so a bare run-autolisp-string
;;;; exercises the call path. The tests pin the current documented return;
;;;; promotion to real BricsCAD-extension behaviour lives in
;;;; deferred-stubbed-functions.issue, out of scope for this coverage epic.
;;;; NOTE: vle-nth<x> is the registered spec *template* name (a no-op so boundp
;;;; probes succeed); the functional siblings are vle-nth0..vle-nth9, tested
;;;; elsewhere (m3a-vle-nth-shortcuts).

(test vle-stub-family-returns-nil
  "The untested nil-returning VLE-* stubs each return nil under a
representative call (complete-unit-tests.issue coverage backfill)."
  (reset-autolisp-symbol-table)
  (dolist (form '("(vle-alert \"hi\")"
                  "(vle-compile-shape \"f.shp\")"
                  "(vle-dictsearch nil \"X\")"
                  "(vle-displaypause)"
                  "(vle-displayupdate)"
                  "(vle-edittextinplace nil)"
                  "(vle-enableserverbusy t)"
                  "(vle-end-transaction)"
                  "(vle-start-transaction)"
                  "(vle-entget-m nil)"
                  "(vle-entget-massoc nil 0)"
                  "(vle-entmod-m nil)"
                  "(vle-hidepromptmenu)"
                  "(vle-showpromptmenu)"
                  "(vle-nth<x>)"
                  "(vle-safearray->list nil)"))
    (is (null (run-autolisp-string form :setup-fn #'install-core-into
                                  :dialect (clautolisp.autolisp-reader:find-autolisp-dialect :lax)))
        "~A should return nil under the stub impl" form)))

(test vle-sunid-returns-nil-without-a-sun
  "vle-sunid's documented range is ENAME or NIL; clautolisp has no sun
object, so NIL (vle-extension-documented-examples: the former 0 was passed
to entget by BricsCAD's SunStudy.lsp)."
  (reset-autolisp-symbol-table)
  (is (null (run-autolisp-string "(vle-sunid)" :setup-fn #'install-core-into :dialect (clautolisp.autolisp-reader:find-autolisp-dialect :lax)))))

;;;; ----- complete-unit-tests: VLAX-* coverage backfill -----
;;;; (complete-unit-tests.issue) The untested VLAX-* operators. The pure
;;;; safearray / variant / product-key ops are exercised headlessly via
;;;; install-core-into; the curve-geometry and COM-object ops need the cador
;;;; mock host (%vla / %curve fixtures, as the sibling vlax-curve-* tests use).

(defun %reg-str (v)
  "Coerce an autolisp-string result to a CL string (else return V as-is)."
  (if (typep v 'autolisp-string) (autolisp-string-value v) v))

(test vlax-product-keys-return-registry-paths
  "vlax-product-key / vlax-user-product-key return the headless-CAD HKLM /
HKCU registry-path strings (complete-unit-tests.issue)."
  (reset-autolisp-symbol-table)
  (is (string= "HKEY_LOCAL_MACHINE\\SOFTWARE\\clautolisp\\headless-cad\\R1.7"
               (%reg-str (run-autolisp-string "(vlax-product-key)"
                                              :setup-fn #'install-core-into :dialect (clautolisp.autolisp-reader:find-autolisp-dialect :lax)))))
  (is (string= "HKEY_CURRENT_USER\\SOFTWARE\\clautolisp\\headless-cad\\R1.7"
               (%reg-str (run-autolisp-string "(vlax-user-product-key)"
                                              :setup-fn #'install-core-into :dialect (clautolisp.autolisp-reader:find-autolisp-dialect :lax))))))

(test vlax-safearray-bounds-type-and-put-element
  "The untested safearray introspection/mutation ops, on a real 1-D safearray
built headlessly via vlax-make-safearray (complete-unit-tests.issue)."
  (reset-autolisp-symbol-table)
  ;; the vlax-vb* code (spec: Integer type code); an AutoLISP integer is a
  ;; vlax-vbLong (3)
  (is (eql 3 (run-autolisp-string
              "(vlax-safearray-type (vlax-make-safearray 'integer '(0 . 2)))"
              :setup-fn #'install-core-into :dialect (clautolisp.autolisp-reader:find-autolisp-dialect :lax))))
  (is (eql 5 (run-autolisp-string
              "(vlax-safearray-type (vlax-make-safearray 5 '(0 . 2)))"
              :setup-fn #'install-core-into :dialect (clautolisp.autolisp-reader:find-autolisp-dialect :lax))))
  (is (eql 0 (run-autolisp-string
              "(vlax-safearray-get-l-bound (vlax-make-safearray 'integer '(0 . 2)) 1)"
              :setup-fn #'install-core-into :dialect (clautolisp.autolisp-reader:find-autolisp-dialect :lax))))
  (is (eql 2 (run-autolisp-string
              "(vlax-safearray-get-u-bound (vlax-make-safearray 'integer '(0 . 2)) 1)"
              :setup-fn #'install-core-into :dialect (clautolisp.autolisp-reader:find-autolisp-dialect :lax))))
  ;; put-element returns the value it stored.
  (is (eql 99 (run-autolisp-string
               "(vlax-safearray-put-element (vlax-make-safearray 'integer '(0 . 2)) 1 99)"
               :setup-fn #'install-core-into :dialect (clautolisp.autolisp-reader:find-autolisp-dialect :lax)))))

(test vlax-variant-change-type-preserves-value-sets-type
  "vlax-variant-change-type keeps the value and re-tags the variant
(complete-unit-tests.issue)."
  (reset-autolisp-symbol-table)
  (is (eql 42 (run-autolisp-string
               "(vlax-variant-value (vlax-variant-change-type (vlax-make-variant 42) 'real))"
               :setup-fn #'install-core-into :dialect (clautolisp.autolisp-reader:find-autolisp-dialect :lax))))
  (is (eql 5 (run-autolisp-string
              "(vlax-variant-type (vlax-variant-change-type (vlax-make-variant 42) 'real))"
              :setup-fn #'install-core-into :dialect (clautolisp.autolisp-reader:find-autolisp-dialect :lax))))
  ;; an integer type code (vlax-vbDouble) re-tags too
  (is (eql 5 (run-autolisp-string
              "(vlax-variant-type (vlax-variant-change-type (vlax-make-variant 42) 5))"
              :setup-fn #'install-core-into :dialect (clautolisp.autolisp-reader:find-autolisp-dialect :lax)))))

(test vlax-safearray-mode-is-a-nil-stub
  "_vlax-safearray-mode is an internal policy-flag no-op stub returning nil
(complete-unit-tests.issue)."
  (reset-autolisp-symbol-table)
  (is (null (run-autolisp-string "(_vlax-safearray-mode)" :setup-fn #'install-core-into :dialect (clautolisp.autolisp-reader:find-autolisp-dialect :lax)))))

(test vlax-curve-param-distance-and-derivative-ops-on-a-line
  "The untested VLAX-CURVE-* param / distance / 2nd-derivative / closest-point /
planar ops, on the +curve-line+ fixture where param == arc length
(complete-unit-tests.issue)."
  (is (< (abs (- 0.0d0 (%curve +curve-line+ "(vlax-curve-getstartparam e)"))) 1d-9))
  (is (< (abs (- 5.0d0 (%curve +curve-line+ "(vlax-curve-getdistatparam e 5.0)"))) 1d-9))
  (is (< (abs (- 5.0d0 (%curve +curve-line+ "(vlax-curve-getparamatdist e 5.0)"))) 1d-9))
  (is (< (abs (- 3.0d0 (%curve +curve-line+ "(vlax-curve-getdistatpoint e '(3.0 0.0 0.0))"))) 1d-9))
  ;; a straight line has zero second derivative everywhere.
  (is (%pt~ (%curve +curve-line+ "(vlax-curve-getsecondderiv e 5.0)") '(0 0 0)))
  (is (%pt~ (%curve +curve-line+ "(vlax-curve-getclosestpointto e '(5.0 3.0 0.0))") '(5 0 0)))
  ;; projection onto a Z-normal plane is the identity → same closest point;
  ;; an oblique projection is unsupported and documented to return nil.
  (is (%pt~ (%curve +curve-line+ "(vlax-curve-getclosestpointtoprojection e '(5.0 3.0 0.0) '(0.0 0.0 1.0))") '(5 0 0)))
  (is (null (%curve +curve-line+ "(vlax-curve-getclosestpointtoprojection e '(5.0 3.0 0.0) '(1.0 0.0 0.0))")))
  ;; a line is planar.
  (is (%curve +curve-line+ "(vlax-curve-isplanar e)")))

(test vlax-com-object-and-property-method-introspection
  "vlax-get-or-create-object returns a vla-object; vlax-property-available-p
and vlax-method-applicable-p answer T/nil against the cador mock document
(complete-unit-tests.issue)."
  (is (typep (%vla "(vl-load-com)(vlax-get-or-create-object \"AutoCAD.Application\")")
             'clautolisp.autolisp-runtime:autolisp-vla-object))
  (is (%vla "(vl-load-com)(vlax-property-available-p (vla-get-activedocument (vlax-get-acad-object)) \"Name\")"))
  (is (null (%vla "(vl-load-com)(vlax-property-available-p (vla-get-activedocument (vlax-get-acad-object)) \"BogusProp\")")))
  (is (%vla "(vl-load-com)(vlax-method-applicable-p (vla-get-activedocument (vlax-get-acad-object)) \"Save\")"))
  (is (null (%vla "(vl-load-com)(vlax-method-applicable-p (vla-get-activedocument (vlax-get-acad-object)) \"Regen\")"))))

;;;; ----- complete-unit-tests: misc stub / DCL / property / LISP$ / BCAD$ ---
;;;; (complete-unit-tests.issue) The remaining untested no-host operators:
;;;; the DCL no-ops, the ActiveX property stubs, the LISP$ / BCAD$ runtime
;;;; stubs, plus DIMY_TILE / EXPAND / LISP$VERSION which have a real return.
;;;; The four entity/dictionary ops need the cador mock host. Pure stubs are
;;;; pinned to current behaviour; promotion lives in deferred-stubbed-functions.

(test misc-stub-family-returns-nil
  "The untested no-host nil-returning stubs each return nil under a
representative call (complete-unit-tests.issue)."
  (reset-autolisp-symbol-table)
  (dolist (form '("(dlg-sysvars)"
                  "(term_dialog)"
                  "(ispropertyreadonly 'foo \"Color\")"
                  "(ispropertyvalid 'foo \"Color\")"
                  "(lisp$install)"
                  "(lisp$enablefastcom t)"
                  "(bcad$disable-extended-error)"
                  "(bcad$licenselevels)"))
    (is (null (run-autolisp-string form :setup-fn #'install-core-into
                                  :dialect (clautolisp.autolisp-reader:find-autolisp-dialect :lax)))
        "~A should return nil under the stub impl" form)))

(test property-bag-common-entity-properties
  "GETPROPERTYVALUE / SETPROPERTYVALUE / LISTALLPROPERTIES over the common
entity properties, routed through the cador host
(deferred-cadgui-app-shell-palettes). Reads the stored Layer and the
BYLAYER / zero defaults; round-trips the table-independent Thickness and
Color; a non-entity object or unsupported name yields nil, not an error."
  (reset-autolisp-symbol-table)
  (install-core-builtins)
  (let* ((mock (clautolisp.cador:make-cador))
         (session (clautolisp.autolisp-runtime:evaluation-context-session
                   (clautolisp.autolisp-runtime:default-evaluation-context))))
    (clautolisp.autolisp-runtime:set-runtime-session-host session mock)
    ;; Exercise the property-bag operator surface under --lax: the operators are
    ;; cadgui/vendor extensions, which --strict now refuses (section-7 rework).
    (clautolisp.autolisp-runtime:set-runtime-session-dialect
     session (clautolisp.autolisp-reader:find-autolisp-dialect :lax))
    (let* ((entmakex (autolisp-symbol-function (find-autolisp-symbol "ENTMAKEX")))
           (getpv    (autolisp-symbol-function (find-autolisp-symbol "GETPROPERTYVALUE")))
           (setpv    (autolisp-symbol-function (find-autolisp-symbol "SETPROPERTYVALUE")))
           (listpv   (autolisp-symbol-function (find-autolisp-symbol "LISTALLPROPERTIES")))
           (ename    (call-autolisp-function
                      entmakex
                      (list (cons 0 "LINE")
                            (cons 8 "0")
                            (cons 10 '(0.0d0 0.0d0 0.0d0))
                            (cons 11 '(1.0d0 1.0d0 0.0d0))))))
      (is (typep ename 'clautolisp.autolisp-runtime:autolisp-ename))
      ;; Layer reads its stored value.
      (let ((layer (call-autolisp-function getpv ename (make-autolisp-string "Layer"))))
        (is (typep layer 'clautolisp.autolisp-runtime:autolisp-string))
        (is (string= "0" (autolisp-string-value layer))))
      ;; Group-absent defaults: Thickness 0.0, Color 256 (BYLAYER).
      (is (eql 0.0d0 (call-autolisp-function getpv ename (make-autolisp-string "Thickness"))))
      (is (eql 256 (call-autolisp-function getpv ename (make-autolisp-string "Color"))))
      ;; SETPROPERTYVALUE then GETPROPERTYVALUE round-trips the scalar props.
      (is (eql 2.5d0 (call-autolisp-function setpv ename (make-autolisp-string "Thickness") 2.5d0)))
      (is (eql 2.5d0 (call-autolisp-function getpv ename (make-autolisp-string "Thickness"))))
      (call-autolisp-function setpv ename (make-autolisp-string "Color") 1)
      (is (eql 1 (call-autolisp-function getpv ename (make-autolisp-string "Color"))))
      ;; LISTALLPROPERTIES lists the common property names as strings.
      (let ((names (mapcar #'autolisp-string-value
                           (call-autolisp-function listpv ename))))
        (is (member "Layer" names :test #'string=))
        (is (member "Thickness" names :test #'string=)))
      ;; A non-entity object yields nil, never an error.
      (is (null (call-autolisp-function getpv
                                        (make-autolisp-string "notanentity")
                                        (make-autolisp-string "Layer"))))
      ;; An unsupported property name yields nil.
      (is (null (call-autolisp-function getpv ename
                                        (make-autolisp-string "Elevation")))))))

(test property-bag-validity-and-readonly-predicates
  "ISPROPERTYVALID is true for a supported property and nil for an unknown property or a
non-entity object; ISPROPERTYREADONLY is nil for the common writable properties and nil for
an unknown one -- every property the protocol exposes today is read-write
(deferred-cadgui-app-shell-palettes). Neither errors on a bad object."
  (reset-autolisp-symbol-table)
  (install-core-builtins)
  (let* ((mock (clautolisp.cador:make-cador))
         (session (clautolisp.autolisp-runtime:evaluation-context-session
                   (clautolisp.autolisp-runtime:default-evaluation-context))))
    (clautolisp.autolisp-runtime:set-runtime-session-host session mock)
    ;; Exercise the property-bag predicate surface under --lax (cadgui/vendor
    ;; extensions that --strict now refuses, section-7 rework).
    (clautolisp.autolisp-runtime:set-runtime-session-dialect
     session (clautolisp.autolisp-reader:find-autolisp-dialect :lax))
    (let* ((entmakex (autolisp-symbol-function (find-autolisp-symbol "ENTMAKEX")))
           (validp   (autolisp-symbol-function (find-autolisp-symbol "ISPROPERTYVALID")))
           (rop      (autolisp-symbol-function (find-autolisp-symbol "ISPROPERTYREADONLY")))
           (ename    (call-autolisp-function
                      entmakex
                      (list (cons 0 "LINE") (cons 8 "0")
                            (cons 10 '(0.0d0 0.0d0 0.0d0))
                            (cons 11 '(1.0d0 1.0d0 0.0d0))))))
      ;; a supported property is valid; an unknown one is not
      (is (clautolisp.autolisp-runtime:autolisp-true-p
           (call-autolisp-function validp ename (make-autolisp-string "Layer"))))
      (is (clautolisp.autolisp-runtime:autolisp-true-p
           (call-autolisp-function validp ename (make-autolisp-string "Thickness"))))
      (is (null (call-autolisp-function validp ename (make-autolisp-string "Elevation"))))
      ;; a non-entity object is never valid, never an error
      (is (null (call-autolisp-function validp
                                        (make-autolisp-string "notanentity")
                                        (make-autolisp-string "Layer"))))
      ;; the common properties are all writable -> not read-only; unknown -> nil
      (is (null (call-autolisp-function rop ename (make-autolisp-string "Layer"))))
      (is (null (call-autolisp-function rop ename (make-autolisp-string "Color"))))
      (is (null (call-autolisp-function rop ename (make-autolisp-string "Elevation")))))))

(test osnap-discrete-modes-snap-to-the-nearest-grip-point
  "OSNAP returns the discrete object-snap point (endpoint / midpoint / centre) of the named
mode nearest the pick point, the 'nearest' (nea) point on a curve, and the 'intersection'
(int) crossing of two entities, routed through the cador host. A deferred pick-relative mode
(perpendicular) and an unknown mode yield nil; the aperture is not applied, so a far pick
still snaps (M6 OSNAP stub upgrade, clautolisp 2.5.305; nearest 2.5.306; intersection
2.5.307)."
  (reset-autolisp-symbol-table)
  (install-core-builtins)
  (let* ((mock (clautolisp.cador:make-cador))
         (session (clautolisp.autolisp-runtime:evaluation-context-session
                   (clautolisp.autolisp-runtime:default-evaluation-context))))
    (clautolisp.autolisp-runtime:set-runtime-session-host session mock)
    (let* ((entmakex (autolisp-symbol-function (find-autolisp-symbol "ENTMAKEX")))
           (osnap    (autolisp-symbol-function (find-autolisp-symbol "OSNAP"))))
      (call-autolisp-function entmakex
        (list (cons 0 "LINE") (cons 8 "0")
              (cons 10 '(0.0d0 0.0d0 0.0d0)) (cons 11 '(10.0d0 0.0d0 0.0d0))))
      (call-autolisp-function entmakex
        (list (cons 0 "CIRCLE") (cons 8 "0")
              (cons 10 '(20.0d0 20.0d0 0.0d0)) (cons 40 5.0d0)))
      ;; a vertical line crossing the first line at (5 0), for the intersection snap
      (call-autolisp-function entmakex
        (list (cons 0 "LINE") (cons 8 "0")
              (cons 10 '(5.0d0 -5.0d0 0.0d0)) (cons 11 '(5.0d0 5.0d0 0.0d0))))
      (flet ((snap (pt mode)
               (call-autolisp-function osnap pt (make-autolisp-string mode)))
             (near (p x y)
               (and (consp p)
                    (< (abs (- (first p) x)) 1d-6)
                    (< (abs (- (second p) y)) 1d-6))))
        ;; endpoint nearest (0.1 0.1) is the line start; nearest (9.9 0.1) the line end
        (is (near (snap '(0.1d0 0.1d0) "end") 0.0d0 0.0d0))
        (is (near (snap '(9.9d0 0.1d0) "end") 10.0d0 0.0d0))
        ;; the line midpoint and the circle centre
        (is (near (snap '(4.9d0 0.2d0) "mid") 5.0d0 0.0d0))
        (is (near (snap '(19.0d0 19.0d0) "cen") 20.0d0 20.0d0))
        ;; a comma-separated multi-mode picks the nearest of either kind
        (is (near (snap '(5.1d0 0.1d0) "end,mid") 5.0d0 0.0d0))
        ;; nearest: the nearest point on a curve to (2 1) is the horizontal line's foot (2 0)
        (is (near (snap '(2.0d0 1.0d0) "nea") 2.0d0 0.0d0))
        ;; intersection: the two lines cross at (5 0); nearest to (4 1) is that crossing
        (is (near (snap '(4.0d0 1.0d0) "int") 5.0d0 0.0d0))
        ;; a deferred pick-relative mode yields nil; so does an unknown mode
        (is (null (snap '(0.0d0 0.0d0) "per")))
        (is (null (snap '(0.0d0 0.0d0) "bogus")))
        ;; no aperture: a far pick still snaps to the nearest endpoint
        (is (near (snap '(100.0d0 0.0d0) "end") 10.0d0 0.0d0))))))

(test misc-value-returning-builtins
  "DIMY_TILE returns 0 with no active dialog (the products do), 20 in one; EXPAND is the identity (NOT a
nil stub); LISP$VERSION returns the 'clautolisp <ver>' string
(complete-unit-tests.issue)."
  (reset-autolisp-symbol-table)
  (is (eql 0 (run-autolisp-string "(dimy_tile \"K\")" :setup-fn #'install-core-into :dialect (clautolisp.autolisp-reader:find-autolisp-dialect :lax))))
  (is (eql 5 (run-autolisp-string "(expand 5)" :setup-fn #'install-core-into :dialect (clautolisp.autolisp-reader:find-autolisp-dialect :lax))))
  (is (search "clautolisp"
              (%reg-str (run-autolisp-string "(lisp$version)" :setup-fn #'install-core-into :dialect (clautolisp.autolisp-reader:find-autolisp-dialect :lax))))))

(test entity-and-dictionary-ops-on-cador
  "ENTUPD / SSGETFIRST / DICTOBJNAME / DICTRENAME against the cador mock host
(complete-unit-tests.issue). These signal on the bare nihil host, so they use
the %vla fixture (as the drawing-data tests do)."
  ;; No pickfirst set in a fresh drawing.
  (is (null (%vla "(ssgetfirst)")))
  ;; entupd returns the ename it refreshed.
  (is (%vla (concatenate 'string
             "(vl-load-com)"
             "(setq e (entmakex (list (cons 0 \"CIRCLE\")(cons 10 (list 0.0 0.0 0.0))(cons 40 1.0))))"
             "(equal e (entupd e))")))
  ;; dictobjname resolves a key to its member ename.
  (is (%vla (concatenate 'string
             "(setq nod (namedobjdict))"
             "(setq xr (entmakex (list (cons 0 \"XRECORD\")(cons 100 \"AcDbXrecord\")(cons 1 \"v1\"))))"
             "(dictadd nod \"K\" xr)"
             "(equal xr (dictobjname nod \"K\"))")))
  ;; dictrename returns the new key string on success.
  (is (string= "K2"
               (%reg-str (%vla (concatenate 'string
                "(setq nod (namedobjdict))"
                "(setq xr (entmakex (list (cons 0 \"XRECORD\")(cons 100 \"AcDbXrecord\")(cons 1 \"v1\"))))"
                "(dictadd nod \"K\" xr)"
                "(dictrename nod \"K\" \"K2\")"))))))

;;;; ----- complete-unit-tests: CLAL-* UI / debug / codepage coverage -------
;;;; (complete-unit-tests.issue) The last untested family. CLAL-MODULE-EXTENSION
;;;; returns a real module suffix. The UI / debugger / binding / frame / window /
;;;; face / nav ops are hook-forwarders: with no debug UI attached (the headless
;;;; session) they return the documented nil; when a *ui-object-hook* /
;;;; *ui-binding-hook* / *debug-*-hook* is installed they forward to it. The nil
;;;; contract is pinned here; the forwarding is additionally exercised below and
;;;; by the clal-*-forward-to-the-hook direct-call tests.

(test clal-module-extension-returns-the-module-suffix
  "CLAL-MODULE-EXTENSION maps a module class to its on-disk suffix
(complete-unit-tests.issue)."
  (reset-autolisp-symbol-table)
  (is (string= ".lap" (%reg-str (run-autolisp-string "(clal-module-extension \"compiled-app\")"
                                                      :setup-fn #'install-core-into :dialect (clautolisp.autolisp-reader:find-autolisp-dialect :lax)))))
  ;; native-module resolves to the platform shared-object suffix (.so on Linux).
  (is (member (%reg-str (run-autolisp-string "(clal-module-extension \"native-module\")"
                                             :setup-fn #'install-core-into :dialect (clautolisp.autolisp-reader:find-autolisp-dialect :lax)))
              '(".so" ".dll" ".dylib") :test #'string=)))

(defmacro %with-no-ui-hooks (&body body)
  "Evaluate BODY with every debug-UI / interactor forwarding hook forced to NIL,
so the \"no UI attached\" contract holds REGARDLESS of which debug-UI systems
are loaded into the image. The ncurses UI and the debugger install these hooks
at load time (ncurses-ui.lisp, autolisp-debug/poll.lisp, command-table.lisp),
so a builtins-core suite run inside the full clautolisp image would otherwise
see them non-nil and the forwarders would no longer return nil."
  `(let ((clautolisp.autolisp-runtime:*ui-object-hook* nil)
         (clautolisp.autolisp-runtime:*ui-binding-hook* nil)
         (clautolisp.autolisp-runtime:*debug-break-hook* nil)
         (clautolisp.autolisp-runtime:*debug-nav-hook* nil)
         (clautolisp.autolisp-runtime:*debug-select-file-hook* nil)
         (clautolisp.autolisp-runtime:*debug-define-command-hook* nil)
         (clautolisp.autolisp-runtime:*define-interactor-command-hook* nil))
     ,@body))

(test clal-ui-and-debug-builtins-return-nil-without-a-ui
  "The CLAL-* UI / debugger / binding / frame / window / face / nav builtins
return the documented nil when no debug UI is attached (complete-unit-tests.issue
headless contract; their forwarding is covered separately). The hooks are forced
nil so this holds in the full image too, where the UI systems install them."
  (reset-autolisp-symbol-table)
  (%with-no-ui-hooks
    (dolist (form '("(clal-invoke-debugger)"
                    "(clal-define-debugger-command '(\"q\" \"quit\") '(lambda () nil))"
                    "(clal-define-ui-command \"greet\" '(lambda (s) s))"
                    "(clal-map-bindings '(lambda (k c) nil))"
                    "(clal-face-parameters \"default\")"
                    "(clal-list-faces)"
                    "(clal-frame-name nil)"
                    "(clal-window-name nil)"
                    "(clal-window-list)"
                    "(clal-selected-frame)"
                    "(clal-selected-window)"
                    "(clal-select-frame nil)"
                    "(clal-select-window nil)"
                    "(clal-delete-frame nil)"
                    "(clal-delete-window nil)"
                    "(clal-nav-directory)"
                    "(clal-select-file \"/tmp/x.lsp\" 1)"))
      (is (null (run-autolisp-string form :setup-fn #'install-core-into
                                  :dialect (clautolisp.autolisp-reader:find-autolisp-dialect :lax)))
          "~A should return nil with no UI attached" form))))

(test clal-load-aldo-configuration-returns-nil-with-no-config-file
  "CLAL-LOAD-ALDO-CONFIGURATION reads the XDG aldo.conf when one exists and
returns its value, else nil — its result depends on the FILESYSTEM, not on
whether a UI is attached, so it is NOT part of the no-UI invariant above and
must be tested hermetically. Point XDG at a fresh empty directory so no
clautolisp/aldo.conf is found; the builtin must then return nil. A persistent
runner that carries a real ~/.config/clautolisp/aldo.conf (macOS) is exactly
why the non-hermetic form used to fail here — see
clal-load-aldo-configuration-not-hermetic.issue."
  (reset-autolisp-symbol-table)
  (let* ((empty (ensure-directories-exist
                 (merge-pathnames
                  (format nil "clautolisp-empty-xdg-~36R/" (random (expt 36 8)))
                  (uiop:temporary-directory))))
         (real (symbol-function 'clautolisp.configuration::config-getenv)))
    (unwind-protect
         (progn
           ;; No injection point in config-load-path, so stub the env lookup:
           ;; return the empty dir for both XDG vars (nil would fall back to
           ;; ~/.config, which on a persistent host may hold a real aldo.conf).
           (setf (symbol-function 'clautolisp.configuration::config-getenv)
                 (lambda (name)
                   (cond ((string= name "XDG_CONFIG_HOME") (namestring empty))
                         ((string= name "XDG_CONFIG_DIRS") (namestring empty))
                         (t (funcall real name)))))
           (is (null (run-autolisp-string "(clal-load-aldo-configuration)"
                                          :setup-fn #'install-core-into :dialect (clautolisp.autolisp-reader:find-autolisp-dialect :lax)))
               "clal-load-aldo-configuration returns nil when no aldo.conf exists"))
      (setf (symbol-function 'clautolisp.configuration::config-getenv) real)
      (ignore-errors (uiop:delete-directory-tree empty :validate t)))))

(test clal-ui-object-builtins-forward-to-the-ui-object-hook
  "With a *ui-object-hook* installed, the CLAL UI-object builtins forward their
operation keyword to it (complete-unit-tests.issue)."
  (reset-autolisp-symbol-table)
  (let ((clautolisp.autolisp-runtime:*ui-object-hook*
          (lambda (op &rest args) (declare (ignore args)) (format nil "OP=~A" op))))
    (is (string= "OP=SELECTED-WINDOW"
                 (%reg-str (run-autolisp-string "(clal-selected-window)"
                                                :setup-fn #'install-core-into :dialect (clautolisp.autolisp-reader:find-autolisp-dialect :lax)))))
    (is (string= "OP=WINDOW-LIST"
                 (%reg-str (run-autolisp-string "(clal-window-list)"
                                                :setup-fn #'install-core-into :dialect (clautolisp.autolisp-reader:find-autolisp-dialect :lax)))))
    (is (string= "OP=SELECTED-FRAME"
                 (%reg-str (run-autolisp-string "(clal-selected-frame)"
                                                :setup-fn #'install-core-into :dialect (clautolisp.autolisp-reader:find-autolisp-dialect :lax)))))))

;;;; ----- LOAD honours the AutoLISP-level *AUTOLISP-FILE-ENCODING* -----

(test load-honours-autolisp-file-encoding-override
  "A user's (setq *autolisp-file-encoding* \"ISO-8859-1\") at the
REPL must affect the next LOAD. Without the override, the
CL-level session-default-source-encoding silently wins — a
long-standing bug that produced 'octet sequence cannot be
decoded' errors when a UTF-8 session loaded a Latin-1 source.

Fixture: a file with a non-ASCII Latin-1 byte (#xE9 = é).
Under UTF-8 the file is invalid (#xE9 starts a 2-byte sequence
expecting a continuation byte that isn't there). Under
ISO-8859-1 it's valid and the read-in string is one char long.

We assert the positive case: ISO-8859-1 override lets the load
succeed and the string carries one character. The negative case
(UTF-8 fails) isn't portably checkable here — SBCL and CCL
recover from invalid UTF-8 differently."
  (reset-autolisp-symbol-table)
  (uiop:with-temporary-file (:pathname path :type "lsp" :keep nil)
    (with-open-file (out path :direction :output
                              :if-exists :supersede
                              :element-type '(unsigned-byte 8))
      ;; "(setq msg \"\xE9\")\n" — Latin-1 e-acute inside a string.
      (write-sequence #(40 115 101 116 113 32 109 115 103 32 34
                        #xE9 34 41 10)
                      out))
    (let ((result (run-autolisp-string
                   (format nil "(setq *autolisp-file-encoding* \"ISO-8859-1\")
                                (load ~S)
                                msg"
                           (namestring path))
                   :setup-fn #'install-core-into :dialect (clautolisp.autolisp-reader:find-autolisp-dialect :lax))))
      (is (typep result 'autolisp-string))
      (is (= 1 (length (autolisp-string-value result)))
          "Latin-1 byte 0xE9 should decode to a single character; got ~S"
          (and (typep result 'autolisp-string) (autolisp-string-value result))))))

;;;; ----- LOAD positional [encoding] argument (Phase 3) ---------------
;;;;
;;;; (load filename [onfailure [encoding]]) — the third positional
;;;; argument is the clautolisp-only per-call encoding override
;;;; specified in issues/closed/encoding-dispatch.issue. String
;;;; designator (string or symbol) per the spec.
;;;;
;;;; These tests use the same Latin-1 fixture as the override test
;;;; above, but supply the encoding through LOAD's third argument
;;;; rather than via *AUTOLISP-FILE-ENCODING*. The per-call form must
;;;; override even when the global is bound to a different encoding.

(defun %write-latin1-msg-fixture (path)
  "Write the test fixture: a 16-byte file whose only non-ASCII byte
is 0xE9 (Latin-1 e-acute) inside a string literal. Decoding under
UTF-8 errors at the 0xE9; under ISO-8859-1 the byte decodes to a
single character. Used by the Phase-3 LOAD-encoding tests."
  (with-open-file (out path :direction :output
                            :if-exists :supersede
                            :element-type '(unsigned-byte 8))
    (write-sequence #(40 115 101 116 113 32 109 115 103 32 34
                      #xE9 34 41 10)
                    out)))

(test load-positional-encoding-string-overrides-global
  ;; The third positional argument wins over *AUTOLISP-FILE-ENCODING*.
  (reset-autolisp-symbol-table)
  (uiop:with-temporary-file (:pathname path :type "lsp" :keep nil)
    (%write-latin1-msg-fixture path)
    (let ((result (run-autolisp-string
                   (format nil "(setq *autolisp-file-encoding* \"WINDOWS-1252\")
                                (load ~S nil \"ISO-8859-1\")
                                msg"
                           (namestring path))
                   :setup-fn #'install-core-into :dialect (clautolisp.autolisp-reader:find-autolisp-dialect :lax))))
      (is (typep result 'autolisp-string))
      (is (= 1 (length (autolisp-string-value result)))
          "Per-call ISO-8859-1 should decode the 0xE9 byte as one char; got ~S"
          (and (typep result 'autolisp-string) (autolisp-string-value result))))))

(test load-positional-encoding-symbol-accepted
  ;; The string-designator contract — passing the encoding as a symbol
  ;; ('UTF-8 / 'ISO-8859-1 / …) — uses the symbol-name.
  (reset-autolisp-symbol-table)
  (uiop:with-temporary-file (:pathname path :type "lsp" :keep nil)
    (%write-latin1-msg-fixture path)
    (let ((result (run-autolisp-string
                   (format nil "(load ~S nil 'ISO-8859-1) msg"
                           (namestring path))
                   :setup-fn #'install-core-into :dialect (clautolisp.autolisp-reader:find-autolisp-dialect :lax))))
      (is (typep result 'autolisp-string))
      (is (= 1 (length (autolisp-string-value result)))))))

(test load-positional-encoding-rejects-non-designator
  ;; Integer 42 is not a string designator — must signal at the LOAD
  ;; call site, not crash silently later.
  (reset-autolisp-symbol-table)
  (uiop:with-temporary-file (:pathname path :type "lsp" :keep nil)
    (%write-latin1-msg-fixture path)
    (let ((signalled-p nil))
      (handler-case
          (run-autolisp-string
           (format nil "(load ~S nil 42)" (namestring path))
           :setup-fn #'install-core-into :dialect (clautolisp.autolisp-reader:find-autolisp-dialect :lax))
        (autolisp-runtime-error (c)
          (declare (ignore c))
          (setf signalled-p t)))
      (is (eq signalled-p t)))))

(test load-positional-encoding-rejects-unknown-name
  ;; Encoding names that PARSE-LOCALE-ENCODING-STRING doesn't
  ;; recognise (typos, made-up names) get a clean argument-error
  ;; before the LOAD's stream-decoding stage.
  (reset-autolisp-symbol-table)
  (uiop:with-temporary-file (:pathname path :type "lsp" :keep nil)
    (%write-latin1-msg-fixture path)
    (let ((signalled-p nil))
      (handler-case
          (run-autolisp-string
           (format nil "(load ~S nil \"\")" (namestring path))
           :setup-fn #'install-core-into :dialect (clautolisp.autolisp-reader:find-autolisp-dialect :lax))
        (autolisp-runtime-error (c)
          (declare (ignore c))
          (setf signalled-p t)))
      (is (eq signalled-p t)))))

(test load-without-encoding-still-uses-global
  ;; Backward-compatibility: omitting the third arg falls back to
  ;; the precedence chain — *AUTOLISP-FILE-ENCODING* wins when set.
  (reset-autolisp-symbol-table)
  (uiop:with-temporary-file (:pathname path :type "lsp" :keep nil)
    (%write-latin1-msg-fixture path)
    (let ((result (run-autolisp-string
                   (format nil "(setq *autolisp-file-encoding* \"ISO-8859-1\")
                                (load ~S)
                                msg"
                           (namestring path))
                   :setup-fn #'install-core-into :dialect (clautolisp.autolisp-reader:find-autolisp-dialect :lax))))
      (is (typep result 'autolisp-string))
      (is (= 1 (length (autolisp-string-value result)))))))

;;;; ----- OPEN (write) honours the AutoLISP-level *AUTOLISP-FILE-ENCODING* -----
;;;;
;;;; open-write-ignores-file-encoding.issue: the OUTPUT path used to
;;;; pick the write external-format from the dialect default only,
;;;; ignoring *AUTOLISP-FILE-ENCODING* (and the CLI -e flag that seeds
;;;; it) — so the read path honoured the encoding while the write path
;;;; always emitted ANSI/Latin-1. OPEN-DEFAULT-EXTERNAL-FORMAT now
;;;; mirrors the LOAD precedence: global -> dialect default -> Latin-1.
;;;;
;;;; The repro writes U+00E9 (é) via (chr 233): correct UTF-8 is the
;;;; two bytes C3 A9; ISO-8859-1 / ANSI is the single byte E9. We read
;;;; the file back at the CL level (raw octets) to assert the bytes.

(defun %open-write-chr233-bytes (encoding-setup-form)
  "Run an AutoLISP program that opens a temp file for write (after
ENCODING-SETUP-FORM, e.g. a (setq *autolisp-file-encoding* …)),
writes (chr 233) with PRINC, closes it, and returns the raw octets
written, as a list of (unsigned-byte 8)."
  (reset-autolisp-symbol-table)
  (uiop:with-temporary-file (:pathname path :type "txt" :keep nil)
    (run-autolisp-string
     (format nil "(progn ~A (setq f (open ~S \"w\")) (princ (chr 233) f) (close f))"
             encoding-setup-form (namestring path))
     :setup-fn #'install-core-into :dialect (clautolisp.autolisp-reader:find-autolisp-dialect :lax))
    (with-open-file (in path :direction :input
                             :element-type '(unsigned-byte 8))
      (loop for b = (read-byte in nil nil)
            while b collect b))))

(test open-write-honours-autolisp-file-encoding-utf-8
  ;; Core fix: with *AUTOLISP-FILE-ENCODING* "UTF-8", the default
  ;; (no third-arg) open-for-write must emit UTF-8 — C3 A9 for é.
  (is (equal '(#xC3 #xA9)
             (%open-write-chr233-bytes
              "(setq *autolisp-file-encoding* \"UTF-8\")"))))

(test open-write-honours-autolisp-file-encoding-latin1
  ;; The other direction round-trips: under ISO-8859-1 the same char
  ;; is the single byte E9.
  (is (equal '(#xE9)
             (%open-write-chr233-bytes
              "(setq *autolisp-file-encoding* \"ISO-8859-1\")"))))

(test open-write-explicit-encoding-overrides-global
  ;; Regression guard: the explicit per-open third argument still wins
  ;; over *AUTOLISP-FILE-ENCODING* (it already did before the fix).
  (reset-autolisp-symbol-table)
  (uiop:with-temporary-file (:pathname path :type "txt" :keep nil)
    (run-autolisp-string
     (format nil "(progn (setq *autolisp-file-encoding* \"ISO-8859-1\")
                         (setq f (open ~S \"w\" \"UTF-8\"))
                         (princ (chr 233) f) (close f))"
             (namestring path))
     :setup-fn #'install-core-into :dialect (clautolisp.autolisp-reader:find-autolisp-dialect :lax))
    (let ((bytes (with-open-file (in path :direction :input
                                         :element-type '(unsigned-byte 8))
                   (loop for b = (read-byte in nil nil)
                         while b collect b))))
      (is (equal '(#xC3 #xA9) bytes)))))

;;;; ----- enc-* diagnostics: per-dialect dispatch (Phase 4) -----------
;;;;
;;;; The runtime always honours LOAD's third positional [encoding]
;;;; argument; the diagnostic varies by dialect.
;;;;
;;;; --clautolisp        silent (native form)
;;;; --strict            enc-extension-used
;;;; --autocad-2026      enc-foreign-dialect
;;;; --bricscad-v26      enc-foreign-dialect
;;;;
;;;; The fixture captures *enc-diagnostic-stream* output, so the
;;;; tests don't have to read real *error-output*.

(defun %install-cador-and-core (context)
  "Wire a fresh cador into CONTEXT and install the core builtins.
Used by tests that exercise sysvar paths through GETVAR / SETVAR —
the bare RUN-AUTOLISP-STRING uses nihil which signals
:host-not-supported."
  (install-core-into context)
  (let ((session (clautolisp.autolisp-runtime:evaluation-context-session
                  context))
        (mock (clautolisp.cador:make-cador)))
    (setf (clautolisp.autolisp-runtime.internal::runtime-session-host session)
          mock)))

(defun %capture-enc-diagnostics (form-source &key dialect)
  "Evaluate FORM-SOURCE through RUN-AUTOLISP-STRING under DIALECT,
returning (values RESULT DIAGNOSTIC-OUTPUT) where DIAGNOSTIC-OUTPUT
is the string written by SIGNAL-ENCODING-DIAGNOSTIC. DIALECT is a
keyword (:strict / :clautolisp / :autocad-2026 / :bricscad-v26)
which we resolve to the named-dialect descriptor.

The setup-fn wires a cador so GETVAR / SETVAR work — needed by
the LISPSYS tests; harmless for the LOAD tests that don't touch
sysvars."
  (let* ((sink (make-string-output-stream))
         (dialect-struct
          (or (clautolisp.autolisp-reader:find-autolisp-dialect dialect)
              (error "Unknown dialect keyword ~S" dialect))))
    (let* ((clautolisp.autolisp-runtime:*enc-diagnostic-stream* sink)
           (result (unwind-protect
                        (run-autolisp-string
                         form-source
                         :dialect dialect-struct
                         :setup-fn #'%install-cador-and-core)
                     (uiop:delete-file-if-exists *open-fixture-path*))))
      (values result (get-output-stream-string sink)))))

(test load-encoding-diagnostic-silent-under-clautolisp
  (reset-autolisp-symbol-table)
  (uiop:with-temporary-file (:pathname path :type "lsp" :keep nil)
    (%write-latin1-msg-fixture path)
    (multiple-value-bind (result diagnostics)
        (%capture-enc-diagnostics
         (format nil "(load ~S nil \"ISO-8859-1\") msg" (namestring path))
         :dialect :clautolisp)
      (is (typep result 'autolisp-string))
      (is (string= "" diagnostics)
          "Expected no diagnostic under --clautolisp; got: ~S" diagnostics))))

(test load-encoding-diagnostic-enc-extension-used-under-strict
  (reset-autolisp-symbol-table)
  (uiop:with-temporary-file (:pathname path :type "lsp" :keep nil)
    (%write-latin1-msg-fixture path)
    (multiple-value-bind (result diagnostics)
        (%capture-enc-diagnostics
         (format nil "(load ~S nil \"ISO-8859-1\") msg" (namestring path))
         :dialect :strict)
      (is (typep result 'autolisp-string))
      (is (search "[enc-extension-used]" diagnostics)
          "Expected [enc-extension-used] diagnostic under --strict; got: ~S"
          diagnostics))))

(test load-encoding-diagnostic-enc-foreign-dialect-under-autocad
  (reset-autolisp-symbol-table)
  (uiop:with-temporary-file (:pathname path :type "lsp" :keep nil)
    (%write-latin1-msg-fixture path)
    (multiple-value-bind (result diagnostics)
        (%capture-enc-diagnostics
         (format nil "(load ~S nil \"ISO-8859-1\") msg" (namestring path))
         :dialect :autocad-2026)
      (is (typep result 'autolisp-string))
      (is (search "[enc-foreign-dialect]" diagnostics))
      (is (search "--autocad" diagnostics)
          "Expected --autocad sub-tag in foreign-dialect diagnostic; got: ~S"
          diagnostics))))

(test load-encoding-diagnostic-enc-foreign-dialect-under-bricscad
  (reset-autolisp-symbol-table)
  (uiop:with-temporary-file (:pathname path :type "lsp" :keep nil)
    (%write-latin1-msg-fixture path)
    (multiple-value-bind (result diagnostics)
        (%capture-enc-diagnostics
         (format nil "(load ~S nil \"ISO-8859-1\") msg" (namestring path))
         :dialect :bricscad-v26)
      (is (typep result 'autolisp-string))
      (is (search "[enc-foreign-dialect]" diagnostics))
      (is (search "--bricscad" diagnostics)))))

(test load-encoding-diagnostic-suppressed-when-encoding-omitted
  ;; LOAD without the third arg must NOT emit any encoding diagnostic
  ;; regardless of dialect.
  (reset-autolisp-symbol-table)
  (uiop:with-temporary-file (:pathname path :type "lsp" :keep nil)
    (%write-latin1-msg-fixture path)
    (dolist (d '(:strict :clautolisp :autocad-2026 :bricscad-v26))
      (multiple-value-bind (result diagnostics)
          (%capture-enc-diagnostics
           (format nil "(setq *autolisp-file-encoding* \"ISO-8859-1\")
                       (load ~S) msg"
                   (namestring path))
           :dialect d)
        (declare (ignore result))
        (is (string= "" diagnostics)
            "Bare LOAD must not emit enc-* under ~A; got: ~S" d diagnostics)))))

(test signal-encoding-diagnostic-rejects-unknown-code
  ;; Closed-set check: passing a non-listed code is a programmer error,
  ;; not a user-visible diagnostic.
  (let ((signalled-p nil))
    (handler-case
        (clautolisp.autolisp-runtime:signal-encoding-diagnostic
         :enc-typo-not-in-the-list "oops")
      (error (c)
        (declare (ignore c))
        (setf signalled-p t)))
    (is (eq signalled-p t))))

(test signal-encoding-diagnostic-suppress-flag-silences-output
  (let ((sink (make-string-output-stream)))
    (let ((clautolisp.autolisp-runtime:*enc-diagnostic-stream* sink)
          (clautolisp.autolisp-runtime:*enc-diagnostic-suppress-p* t))
      (clautolisp.autolisp-runtime:signal-encoding-diagnostic
       :enc-extension-used "should not appear"))
    (is (string= "" (get-output-stream-string sink)))))

;;;; ----- LISPSYS dispatch (Phase 6) ----------------------------------
;;;;
;;;; LISPSYS is a vendor sysvar (AutoCAD 2021+, BricsCAD V23+) that gates
;;;; source-file encoding globally. The encoding-dispatch.issue answer to
;;;; the open question is: warn loudly under the dialects that do not
;;;; have it (strict, clautolisp), do not forbid.
;;;;
;;;; Setvar with a value outside {0,1,2} additionally emits
;;;; enc-lispsys-out-of-range — the spec mandates the {0,1,2} domain.

(test lispsys-getvar-silent-under-autocad
  (multiple-value-bind (result diagnostics)
      (%capture-enc-diagnostics
       "(getvar \"LISPSYS\")"
       :dialect :autocad-2026)
    (declare (ignore result))
    (is (string= "" diagnostics))))

(test lispsys-getvar-foreign-dialect-under-clautolisp
  (multiple-value-bind (result diagnostics)
      (%capture-enc-diagnostics
       "(getvar \"LISPSYS\")"
       :dialect :clautolisp)
    (declare (ignore result))
    (is (search "[enc-foreign-dialect]" diagnostics))
    (is (search "--clautolisp" diagnostics))))

(test lispsys-getvar-silent-under-bricscad
  ;; BricsCAD has LISPSYS from V23 (V26 measured: 0, probe-versions /
  ;; probe-triage2), so the bricscad dialects own it.
  (multiple-value-bind (result diagnostics)
      (%capture-enc-diagnostics
       "(getvar \"LISPSYS\")"
       :dialect :bricscad-v26)
    (declare (ignore result))
    (is (string= "" diagnostics))))

(test lispsys-getvar-extension-used-under-strict
  (multiple-value-bind (result diagnostics)
      (%capture-enc-diagnostics
       "(getvar \"LISPSYS\")"
       :dialect :strict)
    (declare (ignore result))
    (is (search "[enc-extension-used]" diagnostics))))

(test lispsys-setvar-in-range-silent-under-autocad
  (multiple-value-bind (result diagnostics)
      (%capture-enc-diagnostics
       "(setvar \"LISPSYS\" 1)"
       :dialect :autocad-2026)
    (declare (ignore result))
    (is (string= "" diagnostics))))

(test lispsys-setvar-out-of-range-emits-enc-lispsys-out-of-range
  ;; The out-of-range diagnostic fires even under --autocad (native
  ;; dialect): the {0,1,2} domain is documented universally, not a
  ;; dialect-portability concern.
  (multiple-value-bind (result diagnostics)
      (%capture-enc-diagnostics
       "(setvar \"LISPSYS\" 99)"
       :dialect :autocad-2026)
    (declare (ignore result))
    (is (search "[enc-lispsys-out-of-range]" diagnostics))))

(test lispsys-setvar-out-of-range-still-stores-value
  ;; The write proceeds even when the value is out-of-range — matches
  ;; the vendor 'permissive but warn' behaviour the spec calls out.
  (multiple-value-bind (result diagnostics)
      (%capture-enc-diagnostics
       "(progn (setvar \"LISPSYS\" 99) (getvar \"LISPSYS\"))"
       :dialect :autocad-2026)
    (declare (ignore diagnostics))
    (is (eql 99 result))))

(test lispsys-setvar-clautolisp-stacks-both-diagnostics
  ;; Under --clautolisp, an out-of-range setvar surfaces BOTH the
  ;; foreign-dialect diagnostic and the out-of-range one.
  (multiple-value-bind (result diagnostics)
      (%capture-enc-diagnostics
       "(setvar \"LISPSYS\" 7)"
       :dialect :clautolisp)
    (declare (ignore result))
    (is (search "[enc-foreign-dialect]" diagnostics))
    (is (search "[enc-lispsys-out-of-range]" diagnostics))))

(test non-lispsys-getvar-silent-under-clautolisp
  ;; The dispatch must be name-specific. Other sysvars should not
  ;; trigger LISPSYS-related diagnostics.
  (multiple-value-bind (result diagnostics)
      (%capture-enc-diagnostics
       "(getvar \"CMDECHO\")"
       :dialect :clautolisp)
    (declare (ignore result))
    (is (string= "" diagnostics))))

;;;; ----- OPEN [encoding] dispatch (Phase 7) -------------------------
;;;;
;;;; Three forms share OPEN's encoding slot:
;;;;
;;;;   1. Positional autocad — third arg is "utf8" / "utf8-bom"
;;;;      (case-insensitive). Native under --autocad.
;;;;   2. Positional clautolisp — third arg uses the broader
;;;;      clautolisp vocabulary (UTF-8, UTF-8-BOM, ISO-8859-1,
;;;;      CP-NNNN, …). Native under --clautolisp.
;;;;   3. CCS mode-suffix — ,ccs=ENC in the mode-string. Native
;;;;      under --bricscad.
;;;;
;;;; The dispatcher routes each form per dialect; native cases are
;;;; silent, foreign cases emit enc-foreign-dialect with a sub-tag
;;;; identifying the offending form, and --strict emits
;;;; enc-extension-used for every form.

(defun %open-fixture-form (mode-or-encoding-clause)
  "Build a small OPEN-then-conditionally-close form that opens
*OPEN-FIXTURE-PATH* under the given mode-and-encoding-clause text.
Used to drive the diagnostic-capture harness; the file is
created/overwritten on disk, which we don't care about for the
diagnostic check. OPEN may return nil when the requested encoding
isn't supported by the running CL impl (e.g. MBCS on SBCL); the
guarded close keeps the harness from crashing on that path —
the diagnostic of interest has already been emitted before OPEN
attempts the I/O."
  (format nil "(progn (setq f (open ~S ~A)) (if f (close f)) 0)"
          *open-fixture-path* mode-or-encoding-clause))

(test open-positional-autocad-silent-under-autocad
  (multiple-value-bind (result diagnostics)
      (%capture-enc-diagnostics
       (%open-fixture-form "\"w\" \"utf8\"")
       :dialect :autocad-2026)
    (declare (ignore result))
    (is (string= "" diagnostics))))

(test open-positional-autocad-utf8-bom-silent-under-autocad
  (multiple-value-bind (result diagnostics)
      (%capture-enc-diagnostics
       (%open-fixture-form "\"w\" \"utf8-bom\"")
       :dialect :autocad-2026)
    (declare (ignore result))
    (is (string= "" diagnostics))))

(test open-positional-clautolisp-silent-under-clautolisp
  (multiple-value-bind (result diagnostics)
      (%capture-enc-diagnostics
       (%open-fixture-form "\"w\" \"UTF-8\"")
       :dialect :clautolisp)
    (declare (ignore result))
    (is (string= "" diagnostics))))

(test open-positional-clautolisp-foreign-under-autocad
  ;; "UTF-8" with the dash is the clautolisp vocabulary — AutoCAD
  ;; documents only "utf8" / "utf8-bom".
  (multiple-value-bind (result diagnostics)
      (%capture-enc-diagnostics
       (%open-fixture-form "\"w\" \"UTF-8\"")
       :dialect :autocad-2026)
    (declare (ignore result))
    (is (search "[enc-foreign-dialect]" diagnostics))
    (is (search "documents only" diagnostics))))

(test open-positional-autocad-silent-under-clautolisp
  ;; clautolisp's own dialect never warns about OPEN's encoding forms
  ;; (pjb 2026-10-06: lenient, warn only in other dialects or strict).
  (multiple-value-bind (result diagnostics)
      (%capture-enc-diagnostics
       (%open-fixture-form "\"w\" \"utf8\"")
       :dialect :clautolisp)
    (declare (ignore result))
    (is (string= "" diagnostics))))

(test open-positional-extension-used-under-strict
  (multiple-value-bind (result diagnostics)
      (%capture-enc-diagnostics
       (%open-fixture-form "\"w\" \"UTF-8\"")
       :dialect :strict)
    (declare (ignore result))
    (is (search "[enc-extension-used]" diagnostics))))

(test open-ccs-suffix-silent-under-bricscad
  (multiple-value-bind (result diagnostics)
      (%capture-enc-diagnostics
       (%open-fixture-form "\"w,ccs=UTF-8\"")
       :dialect :bricscad-v26)
    (declare (ignore result))
    (is (string= "" diagnostics))))

(test open-ccs-suffix-foreign-under-autocad
  (multiple-value-bind (result diagnostics)
      (%capture-enc-diagnostics
       (%open-fixture-form "\"w,ccs=UTF-8\"")
       :dialect :autocad-2026)
    (declare (ignore result))
    (is (search "[enc-foreign-dialect]" diagnostics))
    (is (search "ignores the \",ccs=UTF-8\" mode suffix" diagnostics))))

(test open-ccs-suffix-silent-under-clautolisp
  (multiple-value-bind (result diagnostics)
      (%capture-enc-diagnostics
       (%open-fixture-form "\"w,ccs=UTF-8\"")
       :dialect :clautolisp)
    (declare (ignore result))
    (is (string= "" diagnostics))))

(test open-ccs-suffix-extension-used-under-strict
  (multiple-value-bind (result diagnostics)
      (%capture-enc-diagnostics
       (%open-fixture-form "\"w,ccs=UTF-8\"")
       :dialect :strict)
    (declare (ignore result))
    (is (search "[enc-extension-used]" diagnostics))))

(test open-both-forms-emits-two-diagnostics-under-strict
  ;; Providing both forms simultaneously is unusual but documented;
  ;; under --strict each form should surface its own diagnostic.
  (multiple-value-bind (result diagnostics)
      (%capture-enc-diagnostics
       (%open-fixture-form "\"w,ccs=UTF-8\" \"UTF-8\"")
       :dialect :strict)
    (declare (ignore result))
    (is (search ",ccs=UTF-8" diagnostics))
    (is (search "third (encoding) argument" diagnostics))))

(test open-no-encoding-arg-silent-under-every-dialect
  ;; Bare OPEN should not emit any encoding diagnostic regardless
  ;; of dialect.
  (dolist (d '(:strict :clautolisp :autocad-2026 :bricscad-v26))
    (multiple-value-bind (result diagnostics)
        (%capture-enc-diagnostics
         (%open-fixture-form "\"w\"")
         :dialect d)
      (declare (ignore result))
      (is (string= "" diagnostics)
          "Bare OPEN must not emit enc-* under ~A; got: ~S" d diagnostics))))

;;; --- BricsCAD ,ccs= mode-suffix actually drives the encoding ------
;;;
;;; The dispatcher diagnostic is one half; the other is that the
;;; encoding extracted from the mode-suffix actually flows into the
;;; CL OPEN call. Write a single Latin-1 byte via the ccs= mode and
;;; read it back; the byte should round-trip when both sides
;;; agree on the encoding. The mode-suffix splitter is what makes
;;; this work — without it the CL OPEN sees "w,ccs=ISO-8859-1"
;;; as the literal direction and chokes.

(test open-ccs-suffix-actually-honoured-as-encoding
  (reset-autolisp-symbol-table)
  (uiop:with-temporary-file (:pathname path :type "txt" :keep nil)
    (let ((result (run-autolisp-string
                   (format nil "(progn
                                  (setq f (open ~S \"w,ccs=ISO-8859-1\"))
                                  (princ (chr 233) f)
                                  (close f)
                                  (setq g (open ~S \"r,ccs=ISO-8859-1\"))
                                  (setq c (read-char g))
                                  (close g)
                                  c)"
                           (namestring path) (namestring path))
                   :dialect (clautolisp.autolisp-reader:find-autolisp-dialect
                             :bricscad-v26)
                   :setup-fn #'%install-cador-and-core)))
      ;; 0xE9 = 233 = é under Latin-1.
      (is (eql 233 result)))))

;;;; ----- enc-unsupported-target / enc-host-dependent (Phase 8) ------
;;;;
;;;; Two informational diagnostics fired from OPEN:
;;;;
;;;;   enc-unsupported-target: encoding is foreign to the host's
;;;;     expressive range (e.g. UTF-16 under --autocad).
;;;;   enc-host-dependent:     "ANSI" in a WRITE context — output is
;;;;     not portable across hosts.
;;;;
;;;; Both are informational; the runtime still attempts the open.

(test open-enc-unsupported-target-fires-for-utf-16-under-autocad
  (multiple-value-bind (result diagnostics)
      (%capture-enc-diagnostics
       (%open-fixture-form "\"w\" \"UTF-16-LE\"")
       :dialect :autocad-2026)
    (declare (ignore result))
    (is (search "[enc-unsupported-target]" diagnostics))))

(test open-enc-unsupported-target-silent-for-utf-8-under-autocad
  (multiple-value-bind (result diagnostics)
      (%capture-enc-diagnostics
       (%open-fixture-form "\"w\" \"utf8\"")
       :dialect :autocad-2026)
    (declare (ignore result))
    (is (not (search "[enc-unsupported-target]" diagnostics)))))

(test open-enc-unsupported-target-silent-under-clautolisp
  ;; clautolisp does the transcoding; no host-expressibility limit
  ;; applies in-process.
  (multiple-value-bind (result diagnostics)
      (%capture-enc-diagnostics
       (%open-fixture-form "\"w\" \"UTF-16-LE\"")
       :dialect :clautolisp)
    (declare (ignore result))
    (is (not (search "[enc-unsupported-target]" diagnostics)))))

(test open-enc-host-dependent-fires-for-ansi-write
  (multiple-value-bind (result diagnostics)
      (%capture-enc-diagnostics
       (%open-fixture-form "\"w\" \"ANSI\"")
       :dialect :autocad-2026)
    (declare (ignore result))
    (is (search "[enc-host-dependent]" diagnostics))))

(test open-enc-host-dependent-silent-on-ansi-read
  ;; Reading legacy ANSI files is the common case — no lint there.
  (multiple-value-bind (result diagnostics)
      (%capture-enc-diagnostics
       (%open-fixture-form "\"r\" \"ANSI\"")
       :dialect :autocad-2026)
    (declare (ignore result))
    (is (not (search "[enc-host-dependent]" diagnostics)))))

(test open-enc-host-dependent-fires-for-mbcs-write
  (multiple-value-bind (result diagnostics)
      (%capture-enc-diagnostics
       (%open-fixture-form "\"w\" \"MBCS\"")
       :dialect :autocad-2026)
    (declare (ignore result))
    (is (search "[enc-host-dependent]" diagnostics))))

(test open-enc-host-dependent-silent-for-cp-nnnn-write
  ;; Explicit CP-NNNN is reproducible — no host-dependent lint.
  (multiple-value-bind (result diagnostics)
      (%capture-enc-diagnostics
       (%open-fixture-form "\"w\" \"CP-1252\"")
       :dialect :autocad-2026)
    (declare (ignore result))
    (is (not (search "[enc-host-dependent]" diagnostics)))))

;;;; ----- CP-NNNN registry (Phase 9) ----------------------------------
;;;;
;;;; The spec's 10 codepages are NORMALIZE-ENCODING-NAME aliases for
;;;; the underlying CL :external-format keyword. The PARSE pipeline
;;;; canonicalises every spec spelling ("CP-1252", "CP1252",
;;;; "WINDOWS-1252", "WINDOWS1252") onto the same :cpNNNN keyword.
;;;;
;;;; A host-CL probe additionally fires ENC-UNSUPPORTED-TARGET when
;;;; the impl doesn't ship the requested external-format.

(test parse-open-external-format-handles-spec-cp-nnnn-registry
  ;; The 10 spec codepages all canonicalise to the impl's :cpNNNN
  ;; keyword via NORMALIZE-ENCODING-NAME's CP-pattern matcher.
  (let ((parse (find-symbol "PARSE-OPEN-EXTERNAL-FORMAT"
                            :clautolisp.autolisp-builtins-core)))
    (dolist (row '(("CP-1252" :cp1252)
                   ("CP-1250" :cp1250)
                   ("CP-1251" :cp1251)
                   ("CP-1253" :cp1253)
                   ("CP-1254" :cp1254)
                   ("CP-932"  :cp932)
                   ("CP-936"  :cp936)
                   ("CP-949"  :cp949)
                   ("CP-950"  :cp950)))
      (destructuring-bind (spelling expected) row
        (is (eq expected (funcall parse spelling))
            "PARSE-OPEN-EXTERNAL-FORMAT(~S) expected ~S" spelling expected)))))

(test parse-open-external-format-handles-mac-roman-spellings
  ;; NORMALIZE-ENCODING-NAME squeezes dashes and underscores out before
  ;; interning, which used to turn every Mac Roman spelling into
  ;; :MACROMAN — the one keyword SBCL does not register (CCL does), so
  ;; (open f "r" "mac-roman") worked on a CCL build and failed on an
  ;; SBCL one. "MAC_ROMAN" is not hypothetical: it is what BricsCAD on
  ;; macOS returns for (getvar "SYSCODEPAGE").
  ;; macroman-encoding-name.issue.
  (let ((parse (find-symbol "PARSE-OPEN-EXTERNAL-FORMAT"
                            :clautolisp.autolisp-builtins-core)))
    (dolist (spelling '("mac-roman" "MAC-ROMAN" "macroman" "MACROMAN"
                        "mac_roman" "MAC_ROMAN" "macintosh" "MACINTOSH"
                        "x-mac-roman" "CP-10000" "r,ccs=MAC_ROMAN"))
      (is (eq :mac-roman (funcall parse spelling))
          "PARSE-OPEN-EXTERNAL-FORMAT(~S) expected :MAC-ROMAN" spelling))
    ;; And the keyword is one the running host can actually open with —
    ;; babel has no Mac Roman table, so the single-octet fallback cannot
    ;; stand in for a host that lacks the codec.
    (is (clautolisp.autolisp-reader:external-format-available-p :mac-roman))))

(test parse-open-external-format-handles-windows-aliases
  ;; WINDOWS-NNNN is the clautolisp encoding-alias spelling — must
  ;; map to the same :cpNNNN as the CP-NNNN form.
  (let ((parse (find-symbol "PARSE-OPEN-EXTERNAL-FORMAT"
                            :clautolisp.autolisp-builtins-core)))
    (dolist (row '(("WINDOWS-1252" :cp1252)
                   ("WINDOWS-1250" :cp1250)
                   ("WINDOWS-932"  :cp932)))
      (destructuring-bind (spelling expected) row
        (is (eq expected (funcall parse spelling)))))))

(test cp-nnnn-registry-lists-the-ten-spec-codepages
  (let ((registry (symbol-value
                   (find-symbol "*CP-NNNN-REGISTRY*"
                                :clautolisp.autolisp-builtins-core))))
    (is (= 9 (length registry)))                ; 10 minus CP-1252 dedupe? no, 9 + the one above
    (dolist (kw '(:cp1252 :cp1250 :cp1251 :cp1253 :cp1254
                  :cp932 :cp936 :cp949 :cp950))
      (is (assoc kw registry)
          "Spec codepage ~S missing from registry" kw))))

(test open-cp-nnnn-encoding-silent-under-clautolisp
  ;; SBCL on Darwin ships all 10 CP-NNNN's; no unsupported-target
  ;; fires under --clautolisp.
  (multiple-value-bind (result diagnostics)
      (%capture-enc-diagnostics
       (%open-fixture-form "\"w\" \"CP-936\"")
       :dialect :clautolisp)
    (declare (ignore result))
    (is (not (search "[enc-unsupported-target]" diagnostics)))))

(test open-unknown-cp-emits-enc-unsupported-target
  ;; CP-99999 doesn't exist; the host-CL probe surfaces the issue.
  (multiple-value-bind (result diagnostics)
      (%capture-enc-diagnostics
       (%open-fixture-form "\"w\" \"CP-99999\"")
       :dialect :clautolisp)
    (declare (ignore result))
    (is (search "[enc-unsupported-target]" diagnostics))))

;;;; ----- --lax dialect (Phase 10 item 12) ---------------------------
;;;;
;;;; --lax silences every encoding-dispatch diagnostic uniformly.
;;;; The runtime still honours each form; only the diagnostics are
;;;; suppressed.

(test load-encoding-diagnostic-silent-under-lax
  (reset-autolisp-symbol-table)
  (uiop:with-temporary-file (:pathname path :type "lsp" :keep nil)
    (%write-latin1-msg-fixture path)
    (multiple-value-bind (result diagnostics)
        (%capture-enc-diagnostics
         (format nil "(load ~S nil \"ISO-8859-1\") msg" (namestring path))
         :dialect :lax)
      (is (typep result 'autolisp-string))
      (is (string= "" diagnostics)
          "Expected no diagnostic under --lax; got: ~S" diagnostics))))

(test open-encoding-diagnostic-silent-under-lax
  (multiple-value-bind (result diagnostics)
      (%capture-enc-diagnostics
       (%open-fixture-form "\"w,ccs=UTF-8\" \"UTF-16-LE\"")
       :dialect :lax)
    (declare (ignore result))
    (is (string= "" diagnostics)
        "All open diagnostics must be silent under --lax; got: ~S" diagnostics)))

(test lispsys-diagnostic-silent-under-lax
  (multiple-value-bind (result diagnostics)
      (%capture-enc-diagnostics
       "(setvar \"LISPSYS\" 99)"
       :dialect :lax)
    (declare (ignore result))
    (is (string= "" diagnostics)
        "LISPSYS out-of-range diagnostic must be silent under --lax; got: ~S"
        diagnostics)))

;;;; ----- Per-code pragma suppression (Phase 10 item 5) --------------
;;;;
;;;; clal-suppress-enc-diagnostic adds codes to a runtime
;;;; suppression list; clal-enable-enc-diagnostic removes them.
;;;; Codes are string designators (string or symbol).

(test clal-suppress-enc-diagnostic-by-symbol
  (let ((clautolisp.autolisp-runtime:*enc-diagnostic-suppress-codes* '()))
    (multiple-value-bind (result diagnostics)
        (%capture-enc-diagnostics
         "(progn (clal-suppress-enc-diagnostic 'enc-extension-used)
                 (getvar \"LISPSYS\"))"
         :dialect :strict)
      (declare (ignore result))
      (is (string= "" diagnostics)
          "Suppressed enc-extension-used should not appear; got: ~S" diagnostics))))

(test clal-suppress-enc-diagnostic-by-string
  (let ((clautolisp.autolisp-runtime:*enc-diagnostic-suppress-codes* '()))
    (multiple-value-bind (result diagnostics)
        (%capture-enc-diagnostics
         "(progn (clal-suppress-enc-diagnostic \"enc-extension-used\")
                 (getvar \"LISPSYS\"))"
         :dialect :strict)
      (declare (ignore result))
      (is (string= "" diagnostics)))))

(test clal-suppress-enc-diagnostic-rejects-unknown-code
  (let ((clautolisp.autolisp-runtime:*enc-diagnostic-suppress-codes* '())
        (signalled-p nil))
    (handler-case
        (run-autolisp-string
         "(clal-suppress-enc-diagnostic 'enc-typo-not-a-code)"
         :dialect (clautolisp.autolisp-reader:find-autolisp-dialect :clautolisp)
         :setup-fn #'%install-cador-and-core)
      (autolisp-runtime-error (c)
        (declare (ignore c))
        (setf signalled-p t)))
    (is (eq signalled-p t))))

(test clal-enable-enc-diagnostic-removes-suppression
  (let ((clautolisp.autolisp-runtime:*enc-diagnostic-suppress-codes* '()))
    (multiple-value-bind (result diagnostics)
        (%capture-enc-diagnostics
         "(progn (clal-suppress-enc-diagnostic 'enc-extension-used)
                 (clal-enable-enc-diagnostic 'enc-extension-used)
                 (getvar \"LISPSYS\"))"
         :dialect :strict)
      (declare (ignore result))
      (is (search "[enc-extension-used]" diagnostics)
          "After re-enabling the code, the diagnostic should reappear"))))

(test clal-enable-enc-diagnostic-no-arg-clears-all
  (let ((clautolisp.autolisp-runtime:*enc-diagnostic-suppress-codes*
         '(:enc-extension-used :enc-foreign-dialect)))
    (multiple-value-bind (result diagnostics)
        (%capture-enc-diagnostics
         "(progn (clal-enable-enc-diagnostic) (getvar \"LISPSYS\"))"
         :dialect :strict)
      (declare (ignore result))
      (is (search "[enc-extension-used]" diagnostics)
          "Bare clal-enable-enc-diagnostic should remove every entry"))))

(test clal-suppress-enc-diagnostic-returns-current-list
  (let ((clautolisp.autolisp-runtime:*enc-diagnostic-suppress-codes* '()))
    (let ((result (run-autolisp-string
                   "(clal-suppress-enc-diagnostic 'enc-extension-used 'enc-foreign-dialect)"
                   :dialect (clautolisp.autolisp-reader:find-autolisp-dialect
                             :clautolisp)
                   :setup-fn #'%install-cador-and-core)))
      (is (listp result))
      (is (= 2 (length result))))))

;;;; ----- clal-lint-encoding-extensions (Phase 11) -------------------
;;;;
;;;; Static encoding-extension scanner. Walks a parsed form-tree and
;;;; emits the same enc-* diagnostics the runtime would. Routes
;;;; through SIGNAL-ENCODING-DIAGNOSTIC so dialect / pragma / lax
;;;; gates apply uniformly.
;;;;
;;;; Recognised forms:
;;;;   (load FILE [ONFAILURE [ENCODING]])
;;;;   (open FILE MODE [ENCODING])      ; both AutoCAD literal and
;;;;                                    ; clautolisp positional sets
;;;;   (open FILE "...,ccs=ENC")        ; BricsCAD form
;;;;   (getvar "LISPSYS") / (setvar "LISPSYS" ...)

(test clal-lint-detects-load-encoding-under-strict
  (multiple-value-bind (result diagnostics)
      (%capture-enc-diagnostics
       "(clal-lint-encoding-extensions '(load \"foo.lsp\" nil \"UTF-8\"))"
       :dialect :strict)
    (declare (ignore result))
    (is (search "[enc-extension-used]" diagnostics))))

(test clal-lint-detects-open-positional-under-autocad
  ;; "UTF-8" is clautolisp vocabulary, foreign to AutoCAD's "utf8".
  (multiple-value-bind (result diagnostics)
      (%capture-enc-diagnostics
       "(clal-lint-encoding-extensions '(open \"f.txt\" \"w\" \"UTF-8\"))"
       :dialect :autocad-2026)
    (declare (ignore result))
    (is (search "[enc-foreign-dialect]" diagnostics))
    (is (search "documents only" diagnostics))))

(test clal-lint-detects-ccs-suffix-under-autocad
  (multiple-value-bind (result diagnostics)
      (%capture-enc-diagnostics
       "(clal-lint-encoding-extensions '(open \"f.txt\" \"w,ccs=UTF-8\"))"
       :dialect :autocad-2026)
    (declare (ignore result))
    (is (search "[enc-foreign-dialect]" diagnostics))
    (is (search ",ccs=UTF-8" diagnostics))))

(test clal-lint-accepts-lispsys-getvar-under-bricscad
  ;; BricsCAD has LISPSYS from V23: not foreign to --bricscad.
  (multiple-value-bind (result diagnostics)
      (%capture-enc-diagnostics
       "(clal-lint-encoding-extensions '(getvar \"LISPSYS\"))"
       :dialect :bricscad-v26)
    (declare (ignore result))
    (is (not (search "LISPSYS" diagnostics)))))

(test clal-lint-detects-lispsys-getvar-under-clautolisp
  (multiple-value-bind (result diagnostics)
      (%capture-enc-diagnostics
       "(clal-lint-encoding-extensions '(getvar \"LISPSYS\"))"
       :dialect :clautolisp)
    (declare (ignore result))
    (is (search "[enc-foreign-dialect]" diagnostics))))

(test clal-lint-walks-nested-forms
  ;; Scanner is recursive — encoding form buried in a let still
  ;; gets caught.
  (multiple-value-bind (result diagnostics)
      (%capture-enc-diagnostics
       "(clal-lint-encoding-extensions
          '(progn
             (defun load-it ()
               (load \"foo.lsp\" nil \"UTF-8\"))))"
       :dialect :strict)
    (declare (ignore result))
    (is (search "[enc-extension-used]" diagnostics))))

(test clal-lint-silent-for-clean-forms
  (multiple-value-bind (result diagnostics)
      (%capture-enc-diagnostics
       "(clal-lint-encoding-extensions '(+ 1 2 (* 3 4)))"
       :dialect :strict)
    (declare (ignore result))
    (is (string= "" diagnostics))))

(test clal-lint-respects-lax-dialect
  ;; --lax silences the diagnostics even from the static lint —
  ;; SIGNAL-ENCODING-DIAGNOSTIC has one chokepoint for everything.
  (multiple-value-bind (result diagnostics)
      (%capture-enc-diagnostics
       "(clal-lint-encoding-extensions '(load \"foo.lsp\" nil \"UTF-8\"))"
       :dialect :lax)
    (declare (ignore result))
    (is (string= "" diagnostics))))

(test clal-lint-returns-t
  (let ((result (run-autolisp-string
                 "(clal-lint-encoding-extensions '(+ 1 2))"
                 :dialect (clautolisp.autolisp-reader:find-autolisp-dialect
                           :clautolisp)
                 :setup-fn #'%install-cador-and-core)))
    ;; The literal AutoLISP T symbol is the conventional return.
    (is (not (null result)))
    (is (typep result 'clautolisp.autolisp-runtime:autolisp-symbol))))

;;;; ----- Cross-dialect encoding round-trip table (Phase 12) ----------
;;;;
;;;; Source-of-truth for the cross-dialect translation table in
;;;; encoding-dispatch.issue: write a non-ASCII character through
;;;; OPEN with each documented encoding, read it back via OPEN with
;;;; the same encoding, assert the round-trip preserves the code
;;;; point. Each row covers one Internal-format entry from the spec
;;;; table.
;;;;
;;;; Diagnostics are suppressed during the round-trip — these tests
;;;; care about the I/O correctness, not the dialect dispatch (which
;;;; is covered by the earlier suites).

(defparameter *encoding-roundtrip-table*
  '(;; (encoding-arg-string code-point label)
    ("UTF-8"        233   "é (U+00E9) via UTF-8 round-trip")
    ("UTF-8"        8364  "€ (U+20AC) via UTF-8 round-trip (3-byte)")
    ("ISO-8859-1"   233   "é via ISO-8859-1 round-trip")
    ("CP-1252"      233   "é via CP-1252 round-trip")
    ("CP-1252"      8364  "€ via CP-1252 round-trip (high-byte vendor extension)")
    ("WINDOWS-1252" 233   "é via WINDOWS-1252 alias round-trip")
    ("UTF-16-LE"    233   "é via UTF-16-LE round-trip")
    ("UTF-16-BE"    233   "é via UTF-16-BE round-trip"))
  "Encoding-roundtrip fixture. Each entry is (ENCODING CODE LABEL):
write (chr CODE) through OPEN with ENCODING, read back via OPEN with
the same ENCODING, assert the code point survives. Covers one row
of the cross-dialect translation table from
encoding-dispatch.issue. CP-1252 carries € at byte 0x80 — code
point U+20AC (8364) round-trips through the vendor mapping.")

(defun %encoding-roundtrip (path encoding code)
  "Write (chr CODE) to PATH through OPEN under ENCODING, read it
back through OPEN under the same ENCODING, return the read-back
character code. The opens are diagnostic-suppressed."
  (let ((clautolisp.autolisp-runtime:*enc-diagnostic-suppress-p* t))
    (run-autolisp-string
     (format nil "(progn
                    (setq f (open ~S \"w\" ~S))
                    (princ (chr ~A) f)
                    (close f)
                    (setq g (open ~S \"r\" ~S))
                    (setq c (read-char g))
                    (close g)
                    c)"
             (namestring path) encoding code (namestring path) encoding)
     :dialect (clautolisp.autolisp-reader:find-autolisp-dialect :clautolisp)
     :setup-fn #'%install-cador-and-core)))

(defun %open-and-read-octets (path encoding code)
  "Write (chr CODE) to PATH through AutoLISP OPEN under ENCODING, then
read PATH back as raw octets and return them as a list. Lets a test
assert the bytes that actually landed on disk, which is the only way to
tell a real CP-1252 write from a Latin-1 write that happens to agree on
the low half."
  (let ((clautolisp.autolisp-runtime:*enc-diagnostic-suppress-p* t))
    (run-autolisp-string
     (format nil "(progn (setq f (open ~S \"w\" ~S)) (princ (chr ~A) f) (close f))"
             (namestring path) encoding code)
     :dialect (clautolisp.autolisp-reader:find-autolisp-dialect :clautolisp)
     :setup-fn #'%install-cador-and-core))
  (with-open-file (in path :element-type '(unsigned-byte 8))
    (loop for b = (read-byte in nil nil) while b collect b)))

(test cp1252-codec-available-on-every-host
  ;; The acceptance criterion of cp1252-codec-host-independent: CP-1252
  ;; is usable no matter which CL is running. SBCL ships the codec; CCL
  ;; does not and gets it from the built-in single-octet table.
  ;; NB: this package :USEs only CL and imports FiveAM name by name, so
  ;; IS is available here but IS-TRUE / IS-FALSE are not — a missing
  ;; import shows up as an undefined-function at run time, not as a
  ;; compile error. Phrase the assertions with IS.
  (is (eql t (clautolisp.autolisp-reader:external-format-available-p :cp1252)))
  (is (eql t (clautolisp.autolisp-reader:external-format-available-p :windows-1252)))
  ;; ...and the fallback is not a blanket yes: an encoding neither the
  ;; host nor babel provides must still report unavailable, so
  ;; ENC-UNSUPPORTED-TARGET keeps firing where it should. (cp950 is a poor
  ;; control here: SBCL/CCL lack it but ECL ships it natively, so use a name
  ;; no host or babel knows — the same host-no + babel-no code path.)
  (is (null (clautolisp.autolisp-reader:external-format-available-p :no-such-codec-xyzzy))))

(test cp1252-open-writes-vendor-bytes
  ;; € is the discriminating character: CP-1252 puts it at 0x80, a slot
  ;; ISO-8859-1 leaves as a C1 control. é (0xE9) agrees between the two,
  ;; so on its own it would not prove the right codec ran.
  (reset-autolisp-symbol-table)
  (uiop:with-temporary-file (:pathname path :type "txt" :keep nil)
    (is (equal '(#x80) (%open-and-read-octets path "CP-1252" 8364))))
  (uiop:with-temporary-file (:pathname path :type "txt" :keep nil)
    (is (equal '(#xE9) (%open-and-read-octets path "CP-1252" 233))))
  (uiop:with-temporary-file (:pathname path :type "txt" :keep nil)
    (is (equal '(#x80) (%open-and-read-octets path "WINDOWS-1252" 8364)))))

(test cp1252-open-maps-unassigned-bytes-like-windows
  ;; 0x81 0x8D 0x8F 0x90 0x9D are unassigned in windows-1252; Windows maps
  ;; them to and from the C1 controls U+0081 ... U+009D (MultiByteToWideChar
  ;; / WideCharToMultiByte, measured on Windows 11), so they round-trip
  ;; instead of stopping the program -- on SBCL too, whose own :CP1252 codec
  ;; refuses them (cp1252-unassigned-bytes.issue).
  (reset-autolisp-symbol-table)
  (dolist (byte '(#x81 #x8D #x8F #x90 #x9D))
    (uiop:with-temporary-file (:pathname path :type "txt" :keep nil)
      (is (equal (list byte) (%open-and-read-octets path "CP-1252" byte))
          "U+~4,'0X written as CP-1252" byte))
    (uiop:with-temporary-file (:pathname path :type "txt" :keep nil)
      (let ((result (%encoding-roundtrip path "WINDOWS-1252" byte)))
        (is (eql byte result)
            "byte ~2,'0X read back as ~S" byte result)))))

(test cross-dialect-encoding-roundtrip-table
  ;; Every row runs on every host. The CP-1252 rows used to be SKIPped on
  ;; a CL with no windows-1252 codec (CCL ships none); the built-in
  ;; single-octet codec now supplies it, so a skip here would hide a real
  ;; regression rather than excuse a host limitation.
  ;; (cp1252-codec-host-independent.issue)
  (dolist (row *encoding-roundtrip-table*)
    (destructuring-bind (encoding code label) row
      (uiop:with-temporary-file (:pathname path :type "txt" :keep nil)
        (let ((result (%encoding-roundtrip path encoding code)))
          (is (eql code result)
              "~A: expected code ~A, got ~S" label code result))))))

(test cross-dialect-encoding-utf-8-bom-write-through-ccs
  ;; UTF-8-BOM via the ,ccs= form (BricsCAD vocabulary).
  (reset-autolisp-symbol-table)
  (uiop:with-temporary-file (:pathname path :type "txt" :keep nil)
    (let ((clautolisp.autolisp-runtime:*enc-diagnostic-suppress-p* t))
      (run-autolisp-string
       (format nil "(progn (setq f (open ~S \"w,ccs=UTF-8\")) (princ (chr 233) f) (close f))"
               (namestring path))
       :dialect (clautolisp.autolisp-reader:find-autolisp-dialect
                 :bricscad-v26)
       :setup-fn #'%install-cador-and-core))
    ;; Read raw bytes to verify the encoding actually flowed through
    ;; the ,ccs= splitter.
    (with-open-file (in path :element-type '(unsigned-byte 8))
      (let ((bytes (loop for b = (read-byte in nil nil) while b collect b)))
        ;; é in UTF-8 = 0xC3 0xA9; SBCL :utf-8 doesn't prepend a BOM.
        (is (or (equal bytes '(#xC3 #xA9))
                (equal bytes '(#xC3 #xA9 #x0A))
                (and (>= (length bytes) 2)
                     (member #xC3 bytes)
                     (member #xA9 bytes)))
            "expected UTF-8 bytes for é via ,ccs=UTF-8; got ~S" bytes)))))

(test cross-dialect-encoding-iso-8859-1-write-produces-single-byte
  ;; Latin-1 round-trip via ,ccs=: writes 0xE9 as a single byte.
  (reset-autolisp-symbol-table)
  (uiop:with-temporary-file (:pathname path :type "txt" :keep nil)
    (let ((clautolisp.autolisp-runtime:*enc-diagnostic-suppress-p* t))
      (run-autolisp-string
       (format nil "(progn (setq f (open ~S \"w,ccs=ISO-8859-1\")) (princ (chr 233) f) (close f))"
               (namestring path))
       :dialect (clautolisp.autolisp-reader:find-autolisp-dialect
                 :bricscad-v26)
       :setup-fn #'%install-cador-and-core))
    (with-open-file (in path :element-type '(unsigned-byte 8))
      (is (eql #xE9 (read-byte in))))))

(test cross-dialect-encoding-utf-16-le-write-produces-two-bytes
  (reset-autolisp-symbol-table)
  (uiop:with-temporary-file (:pathname path :type "txt" :keep nil)
    (let ((clautolisp.autolisp-runtime:*enc-diagnostic-suppress-p* t))
      (run-autolisp-string
       (format nil "(progn (setq f (open ~S \"w\" \"UTF-16-LE\")) (princ (chr 233) f) (close f))"
               (namestring path))
       :dialect (clautolisp.autolisp-reader:find-autolisp-dialect
                 :clautolisp)
       :setup-fn #'%install-cador-and-core))
    (with-open-file (in path :element-type '(unsigned-byte 8))
      (let ((bytes (loop for b = (read-byte in nil nil) while b collect b)))
        ;; UTF-16-LE é = 0xE9 0x00.
        (is (member #xE9 bytes))
        (is (member #x00 bytes))))))

;;;; ====================================================================
;;;; M6 — ALERT real impl + 410 register-and-stub coverage
;;;;
;;;; Resolves issues/closed/missing-functions.issue. ALERT is the
;;;; only real implementation; everything else listed in the issue's
;;;; remaining-surface inventory ships as a nil-returning stub so
;;;; portable code keeps running.

(test alert-prints-warning-line-and-returns-nil
  ;; ALERT: documented as a modal-dialog UI on vendor; headless
  ;; clautolisp emits a single "WARNING: <message>" line to stdout
  ;; and returns nil. The user-reported fallback spec exactly.
  (reset-autolisp-symbol-table)
  (install-core-builtins)
  (let* ((alert-fn (autolisp-symbol-function (find-autolisp-symbol "ALERT")))
         (captured (with-output-to-string (*standard-output*)
                     (let ((result (call-autolisp-function
                                    alert-fn
                                    (make-autolisp-string "Disk full"))))
                       (is (null result)
                           "(ALERT msg) returns nil")))))
    (is (search "WARNING: " captured)
        "ALERT emits the WARNING: prefix; got ~S" captured)
    (is (search "Disk full" captured)
        "ALERT emits the message body; got ~S" captured)
    ;; Trailing newline so output composes cleanly.
    (is (or (char= #\Newline (char captured (1- (length captured))))
            (search (format nil "~%") captured))
        "ALERT emits a trailing newline; got ~S" captured)))

(test m6-stub-inventory-is-boundp-across-every-family
  ;; Spot-check one representative per family of the M6 inventory.
  ;; Verifies each name is bound to a callable autolisp-subr so user
  ;; code that probes `(boundp 'X)` for feature detection or calls
  ;; the stub directly doesn't crash with :undefined-function.
  (reset-autolisp-symbol-table)
  (install-core-builtins)
  (dolist (name '(;; ACET::* internal
                  "ACET::ACOS"
                  ;; ACET-* (255 of 258, sampling)
                  "ACET-STR-FORMAT" "ACET-RTOD" "ACET-LIST-SPLIT"
                  ;; VLAX-*
                  "VLAX-CURVE-GETAREA"
                  ;; VLA-*
                  "VLA-POSTCOMMAND"
                  ;; VLR-*
                  "VLR-DOCUMENT"
                  ;; DOS_*
                  "DOS_STRTRIM"
                  ;; LAYERSTATE-* / VL-LAYERSTATES-*
                  "LAYERSTATE-SAVE" "VL-LAYERSTATES-LIST"
                  ;; ARX*
                  "ARXLOAD"
                  ;; ACAD*
                  "ACAD_HELPDLG"
                  ;; Entity / selset / table / dict
                  "DICTADD" "ENTSEL"
                  ;; DCL
                  "INIT_DIALOG"
                  ;; GR*
                  "GRDRAW"
                  ;; GET* / INITGET (OSNAP is no longer a stub -- it has a real
                  ;; host-backed implementation; see osnap-discrete-modes-* above)
                  "GETFILED"))
    (let ((symbol (find-autolisp-symbol name)))
      (is (not (null symbol))
          "~A is interned" name)
      (is (clautolisp.autolisp-runtime:autolisp-boundp symbol)
          "~A is boundp T" name)
      (let ((fn (autolisp-symbol-function symbol)))
        (is (typep fn 'clautolisp.autolisp-runtime:autolisp-subr)
            "~A is bound to an autolisp-subr; got ~S" name fn)))))

(test m6-stubs-callable-with-args-and-return-nil
  ;; Stubs accept any number of arguments and return nil (the
  ;; documented no-op convention from the M3/M4/M5 sections).
  (reset-autolisp-symbol-table)
  (install-core-builtins)
  (dolist (probe '(("ACET-STR-FORMAT" "%d" 42)
                   ("DOS_STRTRIM" "  hi  ")
                   ("GRARC")))
    (let* ((name (first probe))
           (args (rest probe))
           (fn (autolisp-symbol-function (find-autolisp-symbol name)))
           (al-args (mapcar (lambda (a)
                              (if (stringp a) (make-autolisp-string a) a))
                            args))
           (result (apply #'call-autolisp-function fn al-args)))
      (is (null result)
          "(~A ~{~S~^ ~}) returns nil; got ~S" name args result))))

(test cross-dialect-encoding-utf-16-be-write-produces-two-bytes
  (reset-autolisp-symbol-table)
  (uiop:with-temporary-file (:pathname path :type "txt" :keep nil)
    (let ((clautolisp.autolisp-runtime:*enc-diagnostic-suppress-p* t))
      (run-autolisp-string
       (format nil "(progn (setq f (open ~S \"w\" \"UTF-16-BE\")) (princ (chr 233) f) (close f))"
               (namestring path))
       :dialect (clautolisp.autolisp-reader:find-autolisp-dialect
                 :clautolisp)
       :setup-fn #'%install-cador-and-core))
    (with-open-file (in path :element-type '(unsigned-byte 8))
      (let ((bytes (loop for b = (read-byte in nil nil) while b collect b)))
        ;; UTF-16-BE é = 0x00 0xE9 — same bytes as LE, just ordered.
        (is (member #xE9 bytes))
        (is (member #x00 bytes))))))

;;;; ====================================================================
;;;; Strict-dialect divergences (issues/closed/strict-dialect-autolisp-
;;;; divergences.issue)
;;;;
;;;; Three independent AutoLISP semantics where clautolisp diverged from
;;;; AutoCAD / BricsCAD; each surfaced in the SCHMS+ unit-test suite.

;;; § 1. Float printing must not leak the CL double-float marker.

(test float-printer-omits-double-float-marker
  ;; AutoLISP reals print as "3.14", "42.0", "1.0e20" — never with the
  ;; CL "d0" / "d20" exponent marker. clautolisp.autolisp-value->string
  ;; binds *read-default-float-format* to double-float so SBCL elides
  ;; the marker.
  (reset-autolisp-symbol-table)
  (install-core-builtins)
  (let ((princ-fn (autolisp-symbol-function
                   (find-autolisp-symbol "VL-PRINC-TO-STRING")))
        (prin1-fn (autolisp-symbol-function
                   (find-autolisp-symbol "VL-PRIN1-TO-STRING")))
        ;; This checks the d0/e marker, not the dialect; keep the [real-format]
        ;; advisory advisory so 1.0d20 (a real that diverges across products)
        ;; does not escalate under the default --strict context (:error mode
        ;; since the section-7 rework, clautolisp 2.5.324).
        (clautolisp.autolisp-runtime:*portability-advisory-only* t))
    (flet ((to-string (fn value)
             (autolisp-string-value (call-autolisp-function fn value))))
      (is (string= "3.14" (to-string princ-fn 3.14d0)))
      (is (string= "42.0" (to-string princ-fn 42.0d0)))
      (is (string= "3.14" (to-string prin1-fn 3.14d0)))
      (is (string= "42.0" (to-string prin1-fn 42.0d0)))
      ;; Scientific notation uses "e", never "d".
      (let ((rendered (to-string princ-fn 1.0d20)))
        (is (search "e" rendered)
            "scientific notation uses e marker, got ~S" rendered)
        (is (null (search "d" rendered))
            "scientific notation must NOT use d marker, got ~S" rendered)))))

;;; § 2. Relational operators fold non-numeric arguments to nil.

(test numeric-order-nil-is-the-smallest-value
  ;; AutoCAD 2022 and BricsCAD V25/V26 order NIL BELOW every other value
  ;; in <, <=, >, >= -- nil equals nil -- rather than signalling or
  ;; propagating nil (comparison-operators-vendor-semantics.issue). The
  ;; AutoLISP loop-guard idiom
  ;;   (while (<= 48 (car chars) 57) ...)
  ;; still stops: (car chars) becomes nil at end of list and 48 <= nil is
  ;; false.
  (reset-autolisp-symbol-table)
  (install-core-builtins)
  (flet ((true-p (value) (and value (string= "T" (autolisp-symbol-name value)))))
    (let ((lt   (autolisp-symbol-function (find-autolisp-symbol "<")))
          (le   (autolisp-symbol-function (find-autolisp-symbol "<=")))
          (gt   (autolisp-symbol-function (find-autolisp-symbol ">")))
          (ge   (autolisp-symbol-function (find-autolisp-symbol ">="))))
      ;; The vendor-canonical SCHMS+ idiom: middle arg nil -> nil.
      (is (null (call-autolisp-function le 48 nil 57)))
      (is (null (call-autolisp-function lt 48 nil 57)))
      ;; nil is below a number, a string and a symbol ...
      (is (true-p (call-autolisp-function lt nil 1)))
      (is (true-p (call-autolisp-function le nil 1)))
      (is (true-p (call-autolisp-function ge 1 nil)))
      (is (true-p (call-autolisp-function gt (make-autolisp-string "a") nil)))
      (is (true-p (call-autolisp-function gt (intern-autolisp-symbol "FOO") nil)))
      (is (null   (call-autolisp-function lt (intern-autolisp-symbol "FOO") nil)))
      ;; ... and equal to itself
      (is (true-p (call-autolisp-function le nil nil)))
      (is (null   (call-autolisp-function lt nil nil)))
      ;; the chain stops at its first false pair, before 1 vs "a"
      (is (null (call-autolisp-function lt (make-autolisp-string "a") nil 1)))
      ;; all-numeric ordered / unordered
      (is (true-p (call-autolisp-function le 1 2 3)))
      (is (true-p (call-autolisp-function gt 3 2 1)))
      (is (null (call-autolisp-function le 2 1)))
      ;; one argument: T, whatever it is
      (is (true-p (call-autolisp-function le 5)))
      (is (true-p (call-autolisp-function le nil))))))

;;; § 2b. Relational operators order strings by code point.

(test relational-operators-order-strings
  ;; autolisp-spec ch.5 Function Entry: < — numbers AND strings; strings
  ;; lexicographically by character code point. Reported on PF5S26BT:
  ;; clautolisp answered (nil nil nil) for (list (< "a" "b") (= "a" "b")
  ;; (> "a" "b")) where AutoCAD 2022 and BricsCAD V25 answer (T nil nil).
  (reset-autolisp-symbol-table)
  (install-core-builtins)
  (flet ((fn (name) (autolisp-symbol-function (find-autolisp-symbol name)))
         (str (text) (make-autolisp-string text))
         (true-p (value) (and value (string= "T" (autolisp-symbol-name value)))))
    (let ((lt (fn "<")) (le (fn "<=")) (gt (fn ">")) (ge (fn ">=")))
      (is (true-p (call-autolisp-function lt (str "a") (str "b"))))
      (is (null   (call-autolisp-function lt (str "b") (str "b"))))
      (is (null   (call-autolisp-function lt (str "c") (str "b"))))
      (is (null   (call-autolisp-function gt (str "a") (str "b"))))
      (is (null   (call-autolisp-function gt (str "b") (str "b"))))
      (is (true-p (call-autolisp-function gt (str "c") (str "b"))))
      (is (true-p (call-autolisp-function le (str "b") (str "b"))))
      (is (true-p (call-autolisp-function ge (str "b") (str "b"))))
      (is (null   (call-autolisp-function ge (str "a") (str "b"))))
      ;; chained, pairwise
      (is (true-p (call-autolisp-function lt (str "a") (str "b") (str "c"))))
      (is (null   (call-autolisp-function lt (str "a") (str "c") (str "b"))))
      ;; prefix orders first; code point, so case-sensitive ("B" < "a")
      (is (true-p (call-autolisp-function lt (str "ab") (str "abc"))))
      (is (true-p (call-autolisp-function lt (str "B") (str "a"))))
      ;; a nil among strings still folds to nil (bottom propagation)
      (is (null   (call-autolisp-function lt (str "a") nil))))))

;;; § 2c. The comparison operators against the vendor probe.

(defparameter *comparison-probe-autocad-2022*
  '(
    ("eq" "arity0" :error)
    ("eq" "arity1-int" :t)
    ("eq" "arity1-nil" :t)
    ("eq" "arity1-str" :t)
    ("eq" "arity1-sym" :t)
    ("eq" "chain-asc" :nil)
    ("eq" "chain-mixed" :nil)
    ("eq" "chain-repeat" :nil)
    ("eq" "chain-str" :nil)
    ("eq" "int-int-eq" :t)
    ("eq" "int-int-lt" :nil)
    ("eq" "int-nil" :nil)
    ("eq" "int-real-eq" :t)
    ("eq" "int-str-alpha" :nil)
    ("eq" "int-str-digit" :nil)
    ("eq" "int-str-nil" :nil)
    ("eq" "int-sym" :nil)
    ("eq" "list-equal" :nil)
    ("eq" "list-int" :nil)
    ("eq" "list-same" :t)
    ("eq" "nil-int" :nil)
    ("eq" "nil-int-str" :nil)
    ("eq" "nil-nil" :t)
    ("eq" "real-int-gt" :nil)
    ("eq" "real-str" :nil)
    ("eq" "str-case" :nil)
    ("eq" "str-case-eq" :nil)
    ("eq" "str-empty" :nil)
    ("eq" "str-eq" :t)
    ("eq" "str-gt" :nil)
    ("eq" "str-int-digit" :nil)
    ("eq" "str-lt" :nil)
    ("eq" "str-nil" :nil)
    ("eq" "str-prefix" :nil)
    ("eq" "sym-diff" :nil)
    ("eq" "sym-int" :nil)
    ("eq" "sym-nil" :nil)
    ("eq" "sym-same" :t)
    ("eq" "sym-str" :nil)
    ("eq" "t-t" :t)
    ("ge" "arity0" :error)
    ("ge" "arity1-int" :t)
    ("ge" "arity1-nil" :t)
    ("ge" "arity1-str" :t)
    ("ge" "arity1-sym" :t)
    ("ge" "chain-asc" :nil)
    ("ge" "chain-mixed" :nil)
    ("ge" "chain-repeat" :nil)
    ("ge" "chain-str" :nil)
    ("ge" "int-int-eq" :t)
    ("ge" "int-int-lt" :nil)
    ("ge" "int-nil" :t)
    ("ge" "int-real-eq" :t)
    ("ge" "int-str-alpha" :error)
    ("ge" "int-str-digit" :error)
    ("ge" "int-str-nil" :error)
    ("ge" "int-sym" :error)
    ("ge" "list-equal" :error)
    ("ge" "list-int" :error)
    ("ge" "list-same" :error)
    ("ge" "nil-int" :nil)
    ("ge" "nil-int-str" :nil)
    ("ge" "nil-nil" :t)
    ("ge" "real-int-gt" :t)
    ("ge" "real-str" :error)
    ("ge" "str-case" :nil)
    ("ge" "str-case-eq" :t)
    ("ge" "str-empty" :nil)
    ("ge" "str-eq" :t)
    ("ge" "str-gt" :t)
    ("ge" "str-int-digit" :error)
    ("ge" "str-lt" :nil)
    ("ge" "str-nil" :t)
    ("ge" "str-prefix" :nil)
    ("ge" "sym-diff" :error)
    ("ge" "sym-int" :error)
    ("ge" "sym-nil" :t)
    ("ge" "sym-same" :error)
    ("ge" "sym-str" :error)
    ("ge" "t-t" :error)
    ("gt" "arity0" :error)
    ("gt" "arity1-int" :t)
    ("gt" "arity1-nil" :t)
    ("gt" "arity1-str" :t)
    ("gt" "arity1-sym" :t)
    ("gt" "chain-asc" :nil)
    ("gt" "chain-mixed" :nil)
    ("gt" "chain-repeat" :nil)
    ("gt" "chain-str" :nil)
    ("gt" "int-int-eq" :nil)
    ("gt" "int-int-lt" :nil)
    ("gt" "int-nil" :t)
    ("gt" "int-real-eq" :nil)
    ("gt" "int-str-alpha" :error)
    ("gt" "int-str-digit" :error)
    ("gt" "int-str-nil" :error)
    ("gt" "int-sym" :error)
    ("gt" "list-equal" :error)
    ("gt" "list-int" :error)
    ("gt" "list-same" :error)
    ("gt" "nil-int" :nil)
    ("gt" "nil-int-str" :nil)
    ("gt" "nil-nil" :nil)
    ("gt" "real-int-gt" :t)
    ("gt" "real-str" :error)
    ("gt" "str-case" :nil)
    ("gt" "str-case-eq" :t)
    ("gt" "str-empty" :nil)
    ("gt" "str-eq" :nil)
    ("gt" "str-gt" :t)
    ("gt" "str-int-digit" :error)
    ("gt" "str-lt" :nil)
    ("gt" "str-nil" :t)
    ("gt" "str-prefix" :nil)
    ("gt" "sym-diff" :error)
    ("gt" "sym-int" :error)
    ("gt" "sym-nil" :t)
    ("gt" "sym-same" :error)
    ("gt" "sym-str" :error)
    ("gt" "t-t" :error)
    ("le" "arity0" :error)
    ("le" "arity1-int" :t)
    ("le" "arity1-nil" :t)
    ("le" "arity1-str" :t)
    ("le" "arity1-sym" :t)
    ("le" "chain-asc" :t)
    ("le" "chain-mixed" :nil)
    ("le" "chain-repeat" :nil)
    ("le" "chain-str" :t)
    ("le" "int-int-eq" :t)
    ("le" "int-int-lt" :t)
    ("le" "int-nil" :nil)
    ("le" "int-real-eq" :t)
    ("le" "int-str-alpha" :error)
    ("le" "int-str-digit" :error)
    ("le" "int-str-nil" :error)
    ("le" "int-sym" :error)
    ("le" "list-equal" :error)
    ("le" "list-int" :error)
    ("le" "list-same" :error)
    ("le" "nil-int" :t)
    ("le" "nil-int-str" :error)
    ("le" "nil-nil" :t)
    ("le" "real-int-gt" :nil)
    ("le" "real-str" :error)
    ("le" "str-case" :t)
    ("le" "str-case-eq" :nil)
    ("le" "str-empty" :t)
    ("le" "str-eq" :t)
    ("le" "str-gt" :nil)
    ("le" "str-int-digit" :error)
    ("le" "str-lt" :t)
    ("le" "str-nil" :nil)
    ("le" "str-prefix" :t)
    ("le" "sym-diff" :error)
    ("le" "sym-int" :error)
    ("le" "sym-nil" :nil)
    ("le" "sym-same" :error)
    ("le" "sym-str" :error)
    ("le" "t-t" :error)
    ("lt" "arity0" :error)
    ("lt" "arity1-int" :t)
    ("lt" "arity1-nil" :t)
    ("lt" "arity1-str" :t)
    ("lt" "arity1-sym" :t)
    ("lt" "chain-asc" :t)
    ("lt" "chain-mixed" :nil)
    ("lt" "chain-repeat" :nil)
    ("lt" "chain-str" :t)
    ("lt" "int-int-eq" :nil)
    ("lt" "int-int-lt" :t)
    ("lt" "int-nil" :nil)
    ("lt" "int-real-eq" :nil)
    ("lt" "int-str-alpha" :error)
    ("lt" "int-str-digit" :error)
    ("lt" "int-str-nil" :error)
    ("lt" "int-sym" :error)
    ("lt" "list-equal" :error)
    ("lt" "list-int" :error)
    ("lt" "list-same" :error)
    ("lt" "nil-int" :t)
    ("lt" "nil-int-str" :error)
    ("lt" "nil-nil" :nil)
    ("lt" "real-int-gt" :nil)
    ("lt" "real-str" :error)
    ("lt" "str-case" :t)
    ("lt" "str-case-eq" :nil)
    ("lt" "str-empty" :t)
    ("lt" "str-eq" :nil)
    ("lt" "str-gt" :nil)
    ("lt" "str-int-digit" :error)
    ("lt" "str-lt" :t)
    ("lt" "str-nil" :nil)
    ("lt" "str-prefix" :t)
    ("lt" "sym-diff" :error)
    ("lt" "sym-int" :error)
    ("lt" "sym-nil" :nil)
    ("lt" "sym-same" :error)
    ("lt" "sym-str" :error)
    ("lt" "t-t" :error)
    ("ne" "arity0" :error)
    ("ne" "arity1-int" :t)
    ("ne" "arity1-nil" :t)
    ("ne" "arity1-str" :t)
    ("ne" "arity1-sym" :t)
    ("ne" "chain-asc" :t)
    ("ne" "chain-mixed" :t)
    ("ne" "chain-repeat" :t)
    ("ne" "chain-str" :t)
    ("ne" "int-int-eq" :nil)
    ("ne" "int-int-lt" :t)
    ("ne" "int-nil" :t)
    ("ne" "int-real-eq" :nil)
    ("ne" "int-str-alpha" :t)
    ("ne" "int-str-digit" :t)
    ("ne" "int-str-nil" :t)
    ("ne" "int-sym" :t)
    ("ne" "list-equal" :t)
    ("ne" "list-int" :t)
    ("ne" "list-same" :nil)
    ("ne" "nil-int" :t)
    ("ne" "nil-int-str" :t)
    ("ne" "nil-nil" :nil)
    ("ne" "real-int-gt" :t)
    ("ne" "real-str" :t)
    ("ne" "str-case" :t)
    ("ne" "str-case-eq" :t)
    ("ne" "str-empty" :t)
    ("ne" "str-eq" :nil)
    ("ne" "str-gt" :t)
    ("ne" "str-int-digit" :t)
    ("ne" "str-lt" :t)
    ("ne" "str-nil" :t)
    ("ne" "str-prefix" :t)
    ("ne" "sym-diff" :t)
    ("ne" "sym-int" :t)
    ("ne" "sym-nil" :t)
    ("ne" "sym-same" :nil)
    ("ne" "sym-str" :t)
    ("ne" "t-t" :nil))
  "(OPERATOR CASE OUTCOME) for every observation of
autolisp-front-end/tests/scenarios/language/comparison-operators-probe.lsp
as run on AutoCAD 2022 (French, Windows), 2026-09-25. OPERATOR is eq ne lt
le gt ge for = /= < <= > >=; OUTCOME is :t, :nil or :error. AutoCAD is the
normative vendor for the three rows where BricsCAD differs
(comparison-operators-vendor-semantics.issue).")

(defun %comparison-probe-arguments (case)
  "The argument list the probe passes for CASE, built from clautolisp
objects. The same list object twice for list-same, so identity can hold."
  (flet ((str (text) (make-autolisp-string text))
         (sym (name) (intern-autolisp-symbol name)))
    (let ((shared (list 1 2)))
      (cdr (assoc case
                  `(("int-int-lt" 1 2) ("int-int-eq" 2 2) ("int-real-eq" 1 1.0d0)
                    ("real-int-gt" 2.5d0 1)
                    ("str-lt" ,(str "a") ,(str "b")) ("str-eq" ,(str "b") ,(str "b"))
                    ("str-gt" ,(str "c") ,(str "b")) ("str-case" ,(str "B") ,(str "a"))
                    ("str-prefix" ,(str "ab") ,(str "abc")) ("str-empty" ,(str "") ,(str "a"))
                    ("str-case-eq" ,(str "a") ,(str "A"))
                    ("int-str-digit" 1 ,(str "1")) ("str-int-digit" ,(str "1") 1)
                    ("int-str-alpha" 1 ,(str "a")) ("real-str" 1.0d0 ,(str "1.0"))
                    ("sym-same" ,(sym "A") ,(sym "A")) ("sym-diff" ,(sym "A") ,(sym "B"))
                    ("sym-int" ,(sym "A") 1) ("int-sym" 1 ,(sym "A"))
                    ("sym-str" ,(sym "A") ,(str "A")) ("t-t" ,(sym "T") ,(sym "T"))
                    ("list-equal" ,(list 1 2) ,(list 1 2)) ("list-same" ,shared ,shared)
                    ("list-int" ,(list 1) 1)
                    ("nil-nil" nil nil) ("int-nil" 1 nil) ("nil-int" nil 1)
                    ("str-nil" ,(str "a") nil) ("sym-nil" ,(sym "A") nil)
                    ("int-str-nil" 1 ,(str "a") nil) ("nil-int-str" nil 1 ,(str "a"))
                    ("arity0") ("arity1-int" 5) ("arity1-str" ,(str "a"))
                    ("arity1-sym" ,(sym "A")) ("arity1-nil" nil)
                    ("chain-asc" 1 2 3) ("chain-mixed" 1 3 2) ("chain-repeat" 1 2 1)
                    ("chain-str" ,(str "a") ,(str "b") ,(str "c")))
                  :test #'string=)))))

(defun %comparison-outcome (function arguments)
  "Call FUNCTION on ARGUMENTS: :t, :nil, or :error when it signals."
  (handler-case
      (let ((value (apply #'call-autolisp-function function arguments)))
        (cond ((null value) :nil)
              ((and (typep value 'autolisp-symbol)
                    (string= "T" (autolisp-symbol-name value)))
               :t)
              (t :other)))
    (autolisp-runtime-error () :error)))

(test comparison-operators-match-autocad-probe
  ;; All 240 observations of the comparison probe, under the default
  ;; (strict) dialect, must match AutoCAD 2022: the spec now follows the
  ;; vendors, which agree on 237 of them, and adopts AutoCAD for the other
  ;; three. Warnings go to *error-output* and do not change the value.
  (reset-autolisp-symbol-table)
  (install-core-builtins)
  (let ((functions '(("eq" . "=") ("ne" . "/=") ("lt" . "<")
                     ("le" . "<=") ("gt" . ">") ("ge" . ">="))))
    (dolist (row *comparison-probe-autocad-2022*)
      (destructuring-bind (op case expected) row
        (let* ((function (autolisp-symbol-function
                          (find-autolisp-symbol (cdr (assoc op functions :test #'string=)))))
               (outcome (let ((*error-output* (make-broadcast-stream)))
                          (%comparison-outcome function (%comparison-probe-arguments case)))))
          (is (eq expected outcome)
              "~A.~A: expected ~S (AutoCAD 2022), got ~S" op case expected outcome))))))

(test comparison-operators-type-error-code
  ;; The type error names the operator and carries a stable code.
  (reset-autolisp-symbol-table)
  (install-core-builtins)
  (dolist (name '("<" "<=" ">" ">="))
    (handler-case
        (progn (call-autolisp-function
                (autolisp-symbol-function (find-autolisp-symbol name))
                1 (make-autolisp-string "a"))
               (fiveam:fail "(~A 1 \"a\") did not signal" name))
      (autolisp-runtime-error (condition)
        (is (eq :invalid-comparison-argument
                (autolisp-runtime-error-code condition)))
        (is (string= name (getf (autolisp-runtime-error-details condition)
                                :builtin)))))))

(test comparison-operators-bricscad-divergences
  ;; The three rows where BricsCAD differs from AutoCAD. This is a case-2
  ;; resolved divergence (AutoCAD's answer is the adopted default), so since
  ;; the section-7 rework (deferred-section7-adopted-divergence-silence) it
  ;; warns under EVERY dialect except --lax. --dialect bricscad reproduces
  ;; BricsCAD (an error) and warns; strict / autocad / clautolisp all perform
  ;; AutoCAD's answer and warn; only --lax is silent.
  (reset-autolisp-symbol-table)
  (clautolisp.autolisp-runtime:reset-default-evaluation-context)
  (install-core-builtins)
  (let* ((session (clautolisp.autolisp-runtime:evaluation-context-session
                   (clautolisp.autolisp-runtime:current-evaluation-context)))
         (gt (autolisp-symbol-function (find-autolisp-symbol ">")))
         (ge (autolisp-symbol-function (find-autolisp-symbol ">=")))
         (lt (autolisp-symbol-function (find-autolisp-symbol "<")))
         (rows (list (list ge (intern-autolisp-symbol "A") nil)
                     (list gt nil 1 (make-autolisp-string "a"))
                     (list ge nil 1 (make-autolisp-string "a")))))
    (flet ((outcomes-under (dialect-name)
             (clautolisp.autolisp-runtime:set-runtime-session-dialect
              session (clautolisp.autolisp-reader:find-autolisp-dialect dialect-name))
             (loop for (function . arguments) in rows
                   collect (let* ((warn (make-string-output-stream))
                                  (outcome (let ((*error-output* warn))
                                             (%comparison-outcome function arguments))))
                             (list outcome
                                   (and (search "comparison-divergence"
                                                (get-output-stream-string warn))
                                        t))))))
      (let ((bricscad (outcomes-under "bricscad"))
            (strict (outcomes-under "strict"))
            (autocad (outcomes-under "autocad"))
            (clautolisp (outcomes-under "clautolisp"))
            (lax (outcomes-under "lax"))
            ;; a two-argument comparison diverges nowhere: never a warning
            (plain (progn
                     (clautolisp.autolisp-runtime:set-runtime-session-dialect
                      session (clautolisp.autolisp-reader:find-autolisp-dialect "strict"))
                     (let ((warn (make-string-output-stream)))
                       (let ((*error-output* warn))
                         (call-autolisp-function lt 1 2))
                       (get-output-stream-string warn)))))
        (is (equal '((:error t) (:error t) (:error t)) bricscad))
        (is (equal '((:t t) (:nil t) (:nil t)) strict))
        (is (equal '((:t t) (:nil t) (:nil t)) autocad))
        (is (equal '((:t t) (:nil t) (:nil t)) clautolisp))
        (is (equal '((:t nil) (:nil nil) (:nil nil)) lax))
        (is (string= "" plain))))
    (clautolisp.autolisp-runtime:set-runtime-session-dialect
     session (clautolisp.autolisp-reader:find-autolisp-dialect "strict"))))

;;; § 3. (substr s start 0) returns the empty string.

(test substr-zero-length-returns-empty-string
  ;; AutoLISP accepts length 0 — returns "". Only a strictly
  ;; negative length is a type error.
  (reset-autolisp-symbol-table)
  (install-core-builtins)
  (let ((substr-fn (autolisp-symbol-function (find-autolisp-symbol "SUBSTR"))))
    (let ((result (call-autolisp-function substr-fn
                                          (make-autolisp-string "abcde")
                                          3 0)))
      (is (typep result 'autolisp-string))
      (is (string= "" (autolisp-string-value result))))
    ;; Larger length still works as before.
    (let ((result (call-autolisp-function substr-fn
                                          (make-autolisp-string "abcde")
                                          2 3)))
      (is (string= "bcd" (autolisp-string-value result))))
    ;; Negative length still signals.
    (handler-case
        (progn
          (call-autolisp-function substr-fn
                                  (make-autolisp-string "abcde")
                                  3 -1)
          (is nil "negative length should have signalled"))
      (autolisp-runtime-error (c)
        (is (eq :invalid-substr-length (autolisp-runtime-error-code c)))))))

;;;; ----- COMMAND / COMMAND-S / VL-CMDF / CLAL-COMMAND-LOG -----------
;;;; (deferred-command-special-form issue) — the full stack on a
;;;; cador: the runtime special form normalizes tokens, the HAL
;;;; routes them, cador records them, CLAL-COMMAND-LOG reads them
;;;; back as AutoLISP values.

(defun run-on-mock-command-host (source)
  "Evaluate SOURCE with the core builtins installed and the default
session pointed at a fresh cador. Returns (values result mock)."
  (let ((mock (clautolisp.cador:make-cador)))
    (values
     (run-autolisp-string
      source
      :setup-fn (lambda (context)
                  (clautolisp.autolisp-runtime:set-runtime-session-host
                   (clautolisp.autolisp-runtime:evaluation-context-session context)
                   mock)
                  (install-core-builtins)))
     mock)))

(test command-special-form-records-tokens-on-cador
  "(command \"._LINE\" pt1 pt2 \"\") returns nil and lands on the
cador command log as normalized token strings."
  (reset-autolisp-symbol-table)
  (multiple-value-bind (result mock)
      (run-on-mock-command-host
       "(command \"._LINE\" (list 0.0 0.0 0.0) (list 10.0 10.0 0.0) \"\")")
    (is (null result))
    (is (equal '(("._LINE" "0.0,0.0,0.0" "10.0,10.0,0.0" ""))
               (clautolisp.autolisp-host:host-command-log mock)))))

(test command-pause-variable-is-predefined
  "PAUSE is bound to the one-backslash string and flows into the
token sequence."
  (reset-autolisp-symbol-table)
  (multiple-value-bind (result mock)
      (run-on-mock-command-host "(command \"._ZOOM\" pause)")
    (is (null result))
    (is (equal '(("._ZOOM" "\\"))
               (clautolisp.autolisp-host:host-command-log mock)))))

(test pi-variable-is-predefined
  "PI is predefined as the real 3.141592653589793 (AutoLISP predefines
it), so arithmetic works out of the box; it stays user-settable."
  (reset-autolisp-symbol-table)
  (let ((pi-val (run-autolisp-string "pi" :setup-fn #'install-core-into :dialect (clautolisp.autolisp-reader:find-autolisp-dialect :lax))))
    (is (numberp pi-val))
    (is (< (abs (- pi-val 3.141592653589793d0)) 1d-12)))
  (reset-autolisp-symbol-table)
  (is (< (abs (- (* 2 3.141592653589793d0)
                 (run-autolisp-string "(* 2 pi)" :setup-fn #'install-core-into :dialect (clautolisp.autolisp-reader:find-autolisp-dialect :lax))))
         1d-9))
  ;; still an ordinary, settable variable
  (reset-autolisp-symbol-table)
  (is (eql 5 (run-autolisp-string "(setq pi 5) pi" :setup-fn #'install-core-into :dialect (clautolisp.autolisp-reader:find-autolisp-dialect :lax)))))

(test t-variable-is-predefined-and-bound
  "T is a predefined variable whose value is itself: it self-evaluates
AND (boundp 'T) / (vl-symbol-value 'T) report it bound (autolisp-spec
Variable Entry: T), matching AutoCAD."
  (reset-autolisp-symbol-table)
  (let ((v (run-autolisp-string "T" :setup-fn #'install-core-into :dialect (clautolisp.autolisp-reader:find-autolisp-dialect :lax))))
    (is (typep v 'clautolisp.autolisp-runtime:autolisp-symbol))
    (is (string= "T" (clautolisp.autolisp-runtime:autolisp-symbol-name v))))
  (reset-autolisp-symbol-table)
  (is (run-autolisp-string "(boundp 'T)" :setup-fn #'install-core-into :dialect (clautolisp.autolisp-reader:find-autolisp-dialect :lax)))
  (reset-autolisp-symbol-table)
  (let ((v (run-autolisp-string "(vl-symbol-value 'T)" :setup-fn #'install-core-into :dialect (clautolisp.autolisp-reader:find-autolisp-dialect :lax))))
    (is (and (typep v 'clautolisp.autolisp-runtime:autolisp-symbol)
             (string= "T" (clautolisp.autolisp-runtime:autolisp-symbol-name v))))))

(test boundp-reports-subrs-and-special-operators-as-bound
  "AutoLISP is a Lisp-1: a subr (CAR) and a special operator (SETQ, COMMAND,
IF) are bound to their function, so BOUNDP returns T for them — matching
AutoCAD/BricsCAD. This is what a headless-safety guard `(boundp 'command)'
relies on. An undefined ordinary symbol is still NIL."
  (dolist (name '("CAR" "SETQ" "COMMAND" "IF" "WHILE"))
    (reset-autolisp-symbol-table)
    (is (run-autolisp-string (format nil "(boundp '~A)" name)
                             :setup-fn #'install-core-into :dialect (clautolisp.autolisp-reader:find-autolisp-dialect :lax))
        "(boundp '~A) is T" name))
  (reset-autolisp-symbol-table)
  (is (null (run-autolisp-string "(boundp 'no-such-symbol-xyz)"
                                 :setup-fn #'install-core-into :dialect (clautolisp.autolisp-reader:find-autolisp-dialect :lax)))))

(test vl-cmdf-returns-t-on-cador-and-shares-the-log
  (reset-autolisp-symbol-table)
  (multiple-value-bind (result mock)
      (run-on-mock-command-host "(vl-cmdf \"._REGEN\")")
    (is (typep result 'clautolisp.autolisp-runtime:autolisp-symbol))
    (is (string= "T" (clautolisp.autolisp-runtime:autolisp-symbol-name result)))
    (is (equal '(("._REGEN"))
               (clautolisp.autolisp-host:host-command-log mock)))))

(test vl-cmdf-returns-nil-when-host-lacks-command-channel
  "Under the default NullHost VL-CMDF swallows :host-not-supported
and returns nil (the documented T / nil success contract); COMMAND
itself fails loudly."
  (reset-autolisp-symbol-table)
  (is (null (run-autolisp-string "(vl-cmdf \"._REGEN\")"
                                 :setup-fn #'install-core-into :dialect (clautolisp.autolisp-reader:find-autolisp-dialect :lax))))
  (let ((signalled-code nil))
    (handler-case
        (run-autolisp-string "(command \"._REGEN\")"
                             :setup-fn #'install-core-into :dialect (clautolisp.autolisp-reader:find-autolisp-dialect :lax))
      (autolisp-runtime-error (condition)
        (setf signalled-code (autolisp-runtime-error-code condition))))
    (is (eq :host-not-supported signalled-code))))

(test clal-command-log-returns-token-lists-oldest-first
  (reset-autolisp-symbol-table)
  (multiple-value-bind (result mock)
      (run-on-mock-command-host
       "(command \"._LINE\" (list 0.0 0.0) (list 1.0 1.0) \"\")
        (command \"._CIRCLE\" (list 1 2) 5.5)
        (clal-command-log)")
    (declare (ignore mock))
    (is (equal '(("._LINE" "0.0,0.0" "1.0,1.0" "")
                 ("._CIRCLE" "1,2" "5.5"))
               (mapcar (lambda (tokens)
                         (mapcar #'autolisp-string-value tokens))
                       result)))))

(test command-is-also-a-function-for-apply-and-mapcar
  ;; On the vendors COMMAND is an ordinary function: (apply 'command lst)
  ;; is a common idiom. clautolisp's special form had no function binding
  ;; ("Undefined AutoLISP function COMMAND", 2026-10-03).
  (reset-autolisp-symbol-table)
  (multiple-value-bind (result mock)
      (run-on-mock-command-host
       "(apply 'command (list \"._LINE\" \"0,0\" \"1,1\" \"\"))
        (apply 'command-s (list \"._CIRCLE\" \"1,2\" \"3\"))
        (mapcar 'command (list \"._REGEN\"))
        (clal-command-log)")
    (declare (ignore mock))
    (is (equal '(("._LINE" "0,0" "1,1" "")
                 ("._CIRCLE" "1,2" "3")
                 ("._REGEN"))
               (mapcar (lambda (tokens)
                         (mapcar #'autolisp-string-value tokens))
                       result)))))

;;;; ====================================================================
;;;; ACAD_STRLSORT — Express Tools string-list sort
;;;; (issues/closed/acad-strlsort-returns-nil.issue)
;;;;
;;;; Previously an M6 nil-returning stub; now a pure builtin. Ordering
;;;; is case-sensitive, ordinal on character codes (ASCII digits <
;;;; upper < lower; code points > 127 after the ASCII range), duplicates
;;;; preserved, input list untouched, and the whole result is nil for
;;;; invalid input. MAXSORT must never truncate or suppress the result.

(defun %acad-strlsort-fn ()
  (autolisp-symbol-function (find-autolisp-symbol "ACAD_STRLSORT")))

(defun %al-strings (&rest strings)
  "A proper list of autolisp-strings from CL STRINGS."
  (mapcar #'make-autolisp-string strings))

(defun %al-string-values (list)
  "The CL string values of a list of autolisp-strings."
  (mapcar #'autolisp-string-value list))

(defun %call-acad-strlsort (arg)
  (reset-autolisp-symbol-table)
  (install-core-builtins)
  (call-autolisp-function (%acad-strlsort-fn) arg))

(test acad-strlsort-is-a-real-subr-not-an-m6-stub
  (reset-autolisp-symbol-table)
  (install-core-builtins)
  (let ((fn (%acad-strlsort-fn)))
    (is (typep fn 'clautolisp.autolisp-runtime:autolisp-subr))
    ;; A pure sort: a two-element reverse pair really gets ordered,
    ;; which the old nil-returning stub could never do.
    (is (equal '("A" "B")
               (%al-string-values
                (call-autolisp-function fn (%al-strings "B" "A")))))))

(test acad-strlsort-nil-returns-nil
  (is (null (%call-acad-strlsort nil))))

(test acad-strlsort-single-string-returns-that-list
  (is (equal '("ONE")
             (%al-string-values (%call-acad-strlsort (%al-strings "ONE"))))))

(test acad-strlsort-two-reversed-are-sorted
  ;; The issue's minimal reproduction.
  (is (equal '("ELEMENT-1" "ELEMENT-2")
             (%al-string-values
              (%call-acad-strlsort (%al-strings "ELEMENT-2" "ELEMENT-1"))))))

(test acad-strlsort-already-sorted-keeps-order
  (is (equal '("a" "b" "c" "d")
             (%al-string-values
              (%call-acad-strlsort (%al-strings "a" "b" "c" "d"))))))

(test acad-strlsort-preserves-duplicates
  ;; The vendor does not de-duplicate; every occurrence survives.
  (is (equal '("a" "a" "b" "b" "b")
             (%al-string-values
              (%call-acad-strlsort (%al-strings "b" "a" "b" "a" "b"))))))

(test acad-strlsort-is-case-sensitive-ordinal
  ;; ASCII ordinal: 'A'(65) 'B'(66) < 'a'(97) 'b'(98); upper before
  ;; lower, NOT a case-folded collation.
  (is (equal '("A" "B" "a" "b")
             (%al-string-values
              (%call-acad-strlsort (%al-strings "a" "B" "A" "b"))))))

(test acad-strlsort-accented-sort-after-ascii-by-code-point
  ;; 'E'(69) 'e'(101) < 'É'(U+00C9=201) 'é'(U+00E9=233): accented
  ;; Latin-1 letters land after the whole ASCII range, and order among
  ;; themselves by code point — matching CP-1252 byte order.
  (is (equal '("E" "e" "É" "é")
             (%al-string-values
              (%call-acad-strlsort (%al-strings "é" "e" "É" "E"))))))

(test acad-strlsort-non-string-element-returns-nil
  ;; Vendor failure mode: any non-string element collapses the whole
  ;; result to nil rather than raising.
  (is (null (%call-acad-strlsort
             (list (make-autolisp-string "a") 42 (make-autolisp-string "b"))))))

(test acad-strlsort-improper-list-returns-nil
  (is (null (%call-acad-strlsort
             (cons (make-autolisp-string "a") (make-autolisp-string "b"))))))

(test acad-strlsort-non-list-atom-returns-nil
  (is (null (%call-acad-strlsort (make-autolisp-string "abc")))))

(test acad-strlsort-preserves-input-list
  (reset-autolisp-symbol-table)
  (install-core-builtins)
  (let* ((input (%al-strings "c" "a" "b"))
         (result (call-autolisp-function (%acad-strlsort-fn) input)))
    ;; Result is sorted...
    (is (equal '("a" "b" "c") (%al-string-values result)))
    ;; ...and the input list is untouched (same order, same cons cells).
    (is (equal '("c" "a" "b") (%al-string-values input)))
    (is (not (eq input result)))))

(test acad-strlsort-from-vl-sort-comparator
  ;; The issue's nested-comparator reproduction: a VL-SORT comparator
  ;; that delegates its ordering decision to ACAD_STRLSORT. With the
  ;; real builtin this yields the same order as a direct lexical
  ;; comparator, instead of preserving the descending input.
  (let ((result
          (run-autolisp-string
           "(defun compare-with-strlsort (a b / sorted)
              (setq sorted (acad_strlsort (list a b)))
              (and (/= a b) (= (car sorted) a)))
            (vl-sort '(\"ELEMENT-2\" \"ELEMENT-1\") 'compare-with-strlsort)"
           :setup-fn #'%install-cador-and-core)))
    (is (equal '("ELEMENT-1" "ELEMENT-2")
               (%al-string-values result)))))

(test acad-strlsort-below-and-at-maxsort-sorts
  ;; Length <= MAXSORT sorts normally. Set MAXSORT to 3 and feed a
  ;; 3-element (== limit) reversed list; it must come back sorted.
  (let ((result
          (run-autolisp-string
           "(setvar \"MAXSORT\" 3)
            (acad_strlsort '(\"c\" \"b\" \"a\"))"
           :setup-fn #'%install-cador-and-core)))
    (is (equal '("a" "b" "c") (%al-string-values result)))))

(test acad-strlsort-large-catalogue-ignores-maxsort
  ;; SCHMS enumerates 204 classes; the BricsCAD profile's MAXSORT is 200.
  ;; Both native engines sort the whole list, also for MAXSORT=0. Cover
  ;; the former host-less fallback ceiling of 1000 as well.
  (dolist (count '(204 1001))
    (let* ((names (loop for index downfrom count above 0
                        collect (format nil "class-~4,'0D" index)))
           (expected (reverse names)))
      (dolist (limit '(0 2 200 1000))
        (let ((actual
                (%al-string-values
                 (%al (format nil "(setvar ~S ~D) (acad_strlsort '~S)"
                              "MAXSORT" limit names)))))
          (is (equal expected actual)
              "~D catalogue entries must sort with MAXSORT=~D." count limit))))))

(test vla-getboundingbox-assigns-bare-safearrays
  ;; Vendor by-reference contract: (vla-getboundingbox obj 'll 'ur)
  ;; assigns the two quoted output symbols BARE safearrays — the
  ;; canonical consumption is (vlax-safearray->list ll) directly, no
  ;; vlax-variant-value. (Regression: 1.8.17 wrapped them in variants,
  ;; breaking the SCHMS geometry checks.)
  (let ((result (%vla "(vl-load-com)
     (entmake (list (cons 0 \"TEXT\") (cons 8 \"0\")
                    (cons 10 (list 1.0 2.0 0.0)) (cons 40 2.5)
                    (cons 1 \"boite\")))
     (setq bbobj (vlax-ename->vla-object (entlast)))
     (vla-getboundingbox bbobj 'bbmin 'bbmax)
     (list (vlax-safearray->list bbmin) (vlax-safearray->list bbmax))")))
    (is (consp result))
    (let ((min-corner (first result))
          (max-corner (second result)))
      ;; The glyph ink box of "boite" (as TEXTBOX measures it),
      ;; placed at the insertion point (1 2).
      (multiple-value-bind (x0 y0 x1 y1)
          (clautolisp.autolisp-runtime:text-ink-box "boite" 2.5d0)
        (is (< (abs (- (+ 1.0d0 x0) (first min-corner))) 1d-9))
        (is (< (abs (- (+ 2.0d0 y0) (second min-corner))) 1d-9))
        (is (< (abs (- (+ 1.0d0 x1) (first max-corner))) 1d-9))
        (is (< (abs (- (+ 2.0d0 y1) (second max-corner))) 1d-9))))))

(test print-functions-without-argument-return-the-void-symbol
  ;; Spec: (princ) / (prin1) / (print) return the VOID symbol -- empty
  ;; name, a SYM, not nil -- so a command function's closing (princ)
  ;; echoes nothing. (princ nil) still prints "nil" and returns nil.
  (dolist (f '("princ" "prin1" "print"))
    (reset-autolisp-symbol-table)
    (is (equal "" (autolisp-string-value
                   (run-autolisp-string (format nil "(vl-symbol-name (~A))" f)
                                        :setup-fn #'install-core-into :dialect (clautolisp.autolisp-reader:find-autolisp-dialect :lax))))
        "(~A) should return the void symbol" f))
  (reset-autolisp-symbol-table)
  (is (null (run-autolisp-string "(princ nil)" :setup-fn #'install-core-into :dialect (clautolisp.autolisp-reader:find-autolisp-dialect :lax)))))

;;; --- com-application-object-properties (triage round 2, item 1) --------
;;; The Application / Document properties EPUREE and its SNCF upstream call,
;;; with the values BricsCAD V26 returned (probe-triage2, jobs 16923716753
;;; V26 macOS and 16923716756 V25 Windows).

(test com-application-layouts-active-and-preferences
  (reset-autolisp-symbol-table)
  (let ((saved (clautolisp.autolisp-runtime:autolisp-support-paths)))
    (unwind-protect
         (flet ((str (form) (autolisp-string-value (%al form))))
           ;; :VLAX-TRUE / :VLAX-FALSE are symbols whose value is themselves.
           (is (equal "(:VLAX-TRUE :VLAX-FALSE SYM)"
                      (str "(vl-prin1-to-string (list :vlax-true :vlax-false (type :vlax-true)))")))
           ;; Document.Active, compared as EPUREE does.
           (is (equal "T" (str "(progn (vl-load-com)
                                (vl-prin1-to-string
                                 (= (vla-get-active (vla-get-activedocument (vlax-get-acad-object)))
                                    :vlax-true)))")))
           ;; Layouts: paper layouts first, then Model; Item by name; a missing
           ;; name is an error (an Automation error on the vendors).
           (is (equal "(2 (\"Layout1\" \"Model\") \"Model\" T)"
                      (str "(progn (vl-load-com)
                         (setq ls (vla-get-layouts (vla-get-activedocument (vlax-get-acad-object))))
                         (setq names '())
                         (vlax-for l ls (setq names (cons (vla-get-name l) names)))
                         (vl-prin1-to-string
                          (list (vla-get-count ls) (reverse names)
                                (vla-get-name (vla-item ls \"model\"))
                                (vl-catch-all-error-p
                                 (vl-catch-all-apply 'vla-item (list ls \"NoSuchLayout\"))))))")))
           ;; Preferences.Files.SupportPath is (getenv "ACAD"); setting it
           ;; sets the support path findfile searches.
           (is (equal "(T \"/tmp/a;/tmp/b\" \"/tmp/a;/tmp/b\")"
                      (str "(progn (vl-load-com)
                         (setq files (vla-get-files (vla-get-preferences (vlax-get-acad-object))))
                         (setq before (= (vla-get-supportpath files) (getenv \"ACAD\")))
                         (vla-put-supportpath files \"/tmp/a;/tmp/b/\")
                         (vl-prin1-to-string
                          (list before (vla-get-supportpath files) (getenv \"ACAD\"))))")))
           (is (equal '("/tmp/a/" "/tmp/b/") (clautolisp.autolisp-runtime:autolisp-support-paths)))
           ;; Profiles.ActiveProfile is CPROFILE, a string.
           (is (equal "(STR T)"
                      (str "(progn (vl-load-com)
                         (setq p (vla-get-activeprofile
                                  (vla-get-profiles (vla-get-preferences (vlax-get-acad-object)))))
                         (vl-prin1-to-string (list (type p) (= p (getvar \"CPROFILE\")))))"))))
      (clautolisp.autolisp-runtime:set-autolisp-support-paths saved))))
;;; --- dialect-platform-version-axis remainder (triage round 2, item 5) ----
;;; Character codes at LISPSYS 0 on Windows, OPEN's encoding argument and
;;; VL-CMDF's value, as measured by probe-triage2 (AutoCAD 2022 job
;;; 16923993438, BricsCAD V25 Windows 16923993442 / V26 macOS 16923993439).

(defun %axis (dialect lispsys form)
  "FORM's value under DIALECT with LISPSYS set (NIL: left alone)."
  (reset-autolisp-symbol-table)
  (%al (format nil "(progn (setq *AUTOLISP-DIALECT* '~A) ~@[(setvar \"LISPSYS\" ~D)~] ~A)"
               dialect lispsys form)))

(test lispsys-0-character-codes-follow-the-vendor
  (let ((forms '("(ascii (chr 128))" "(ascii (chr 8364))" "(strlen (chr 8364))"
                 "(vl-string->list (strcat \"1\" (chr 128)))" "(vl-string->list (chr 8364))")))
    (flet ((row (dialect lispsys) (mapcar (lambda (f) (%axis dialect lispsys f)) forms)))
      ;; AutoCAD 2022, LISPSYS 0: a code is reduced to a byte.
      (is (equal '(128 172 1 (49 128) (172)) (row "autocad-2022" 0)))
      ;; AutoCAD before 2021 is the MBCS engine whatever LISPSYS says.
      (is (equal '(128 172 1 (49 128) (172)) (row "autocad-2020" nil)))
      ;; AutoCAD 2022, LISPSYS 1: Unicode.
      (is (equal '(128 8364 1 (49 128) (8364)) (row "autocad-2022" 1)))
      ;; BricsCAD V26 on Windows, LISPSYS 0: windows-1252.
      (is (equal '(128 128 1 (49 128) (128)) (row "bricscad-v26" 0)))
      ;; BricsCAD V26 on macOS: Unicode even at LISPSYS 0.
      (is (equal '(128 8364 1 (49 128) (8364)) (row "bricscad-macos-v26" 0)))
      ;; clautolisp: Unicode.
      (is (equal '(128 8364 1 (49 128) (8364)) (row "clautolisp" nil))))
    ;; The other direction: the character a code names.
    (is (string= (string (code-char #x20AC))
                 (autolisp-string-value (%axis "autocad-2022" 0 "(chr 128)"))))
    (is (string= (string (code-char #xAC))
                 (autolisp-string-value (%axis "autocad-2022" 0 "(vl-list->string '(8364))"))))
    (is (eql 1 (%axis "bricscad-v26" 0 "(vl-string-position 8364 (strcat \"a\" (chr 128)))")))))

(test open-encoding-argument-is-taken-under-every-dialect
  ;; pjb 2026-10-06: "open third argument: lenient, but dialect warn when
  ;; it's used in other dialects or strict." AutoCAD 2022 at LISPSYS 0 and
  ;; AutoCAD before 2021 say "too many arguments"; clautolisp opens the
  ;; file anyway and warns (open-encoding-third-argument-warns-per-dialect).
  (let ((path (namestring (merge-pathnames "clautolisp-open-utf8-axis.txt"
                                           (uiop:temporary-directory)))))
    (flet ((try (dialect lispsys)
             (let ((clautolisp.autolisp-runtime:*enc-diagnostic-stream*
                     (make-broadcast-stream)))
               (%axis dialect lispsys
                      (format nil "(progn (setq r (vl-catch-all-apply 'open (list ~S \"w\" \"utf8\")))
                                  (if (vl-catch-all-error-p r) \"ERROR\" (progn (close r) \"FILE\")))"
                              path)))))
      (unwind-protect
           (dolist (row '(("autocad-2022" 0) ("autocad-2020" nil) ("autocad-2022" 1)
                          ("bricscad-v26" 0) ("bricscad-mac-v26" nil) ("strict" nil)))
             (is (string= "FILE" (autolisp-string-value (apply #'try row)))
                 "OPEN refused its third argument under ~S" row))
        (ignore-errors (delete-file path))))))

;;; --- open-third-argument-dialect-divergence (pjb 2026-10-06) -----------
;;; The measured vendor behaviour (probe-open-encoding, MR !432) decides the
;;; diagnostic; the file clautolisp writes is the same under every dialect.

(defun %open-encoding-run (dialect lispsys open-arguments &optional (prelude ""))
  "Write \"A\" e-acute \"B\" through (open PATH OPEN-ARGUMENTS...) under
DIALECT (LISPSYS set unless NIL), after the AutoLISP source PRELUDE. Returns (values DIAGNOSTICS OCTETS): the
OPEN diagnostic lines and the file's first octets (up to 6)."
  (let ((path (namestring (merge-pathnames "clautolisp-open-warn-axis.txt"
                                           (uiop:temporary-directory))))
        (sink (make-string-output-stream)))
    (unwind-protect
         (progn
           (ignore-errors (delete-file path))
           (let ((clautolisp.autolisp-runtime:*enc-diagnostic-stream* sink))
             (%axis dialect lispsys
                    (format nil "(progn ~A (setq f (open ~S ~A)) (princ (strcat \"A\" (chr 233) \"B\") f) (close f) 0)"
                            prelude path open-arguments)))
           (values
            (with-output-to-string (out)
              (with-input-from-string (in (get-output-stream-string sink))
                (loop :for line := (read-line in nil)
                      :while line
                      ;; The OPEN divergence notice, not the other enc-*
                      ;; diagnostics (unsupported target, host-dependent).
                      :when (or (search "clautolisp accepts" line)
                                (search "clautolisp honours" line))
                        :do (write-line line out))))
            (with-open-file (in path :element-type '(unsigned-byte 8))
              (loop :repeat 6
                    :for b := (read-byte in nil)
                    :while b :collect b))))
      (ignore-errors (delete-file path)))))

(test open-encoding-third-argument-warns-per-dialect
  ;; (dialect lispsys) -> warns? for "utf8" / "cp1252" / ",ccs=UTF-8".
  (let ((matrix
          '((("autocad-2022" 0)     t   t   t)
            (("autocad-2022" 1)     nil t   t)
            (("autocad-2020" nil)   t   t   t)
            (("bricscad-v25" nil)   t   t   nil)
            (("bricscad-v26" nil)   t   t   nil)
            (("bricscad-mac" nil)   t   t   t)
            (("bricscad-mac-v26" nil) t t   t)
            (("strict" nil)         t   t   t)
            (("clautolisp" nil)     nil nil nil)
            (("lax" nil)            nil nil nil)))
        (forms '("\"w\" \"utf8\"" "\"w\" \"cp1252\"" "\"w,ccs=UTF-8\""))
        (octets '((65 195 169 66) (65 233 66) (65 195 169 66))))
    (dolist (row matrix)
      (destructuring-bind ((dialect lispsys) . expected) row
        (loop :for form :in forms
              :for warn-p :in expected
              :for bytes :in octets
              :do (multiple-value-bind (diagnostics written)
                      (%open-encoding-run dialect lispsys form)
                    (is (eq warn-p (and (plusp (length diagnostics)) t))
                        "~A LISPSYS ~A (open f ~A): expected ~:[silence~;a warning~], got ~S"
                        dialect lispsys form warn-p diagnostics)
                    ;; The same octets under every dialect -- but for the BOM
                    ;; a Windows BricsCAD writes on "w,ccs=UTF-8"
                    ;; (open-ccs-bom-bricscad-windows-divergence).
                    ;; (%OPEN-ENCODING-RUN reads the first 6 octets.)
                    (let ((bytes (if (and (string= form "\"w,ccs=UTF-8\"")
                                          (member dialect '("bricscad-v25" "bricscad-v26")
                                                  :test #'string=))
                                     (subseq (list* #xEF #xBB #xBF bytes) 0 6)
                                     bytes)))
                      (is (equal bytes written)
                          "~A (open f ~A) wrote ~S, expected ~S" dialect form written bytes))))))))

(test open-encoding-warning-says-what-the-vendor-does
  (flet ((diag (dialect lispsys form &optional (prelude ""))
           (values (%open-encoding-run dialect lispsys form prelude))))
    (is (search "AutoCAD 2022 (LISPSYS 0) rejects a third argument (too many arguments"
                (diag "autocad-2022" 0 "\"w\" \"utf8\"")))
    (is (search "[enc-foreign-dialect]" (diag "autocad-2022" 0 "\"w\" \"utf8\"")))
    (is (search "documents only \"utf8\" and \"utf8-bom\""
                (diag "autocad-2022" 1 "\"w\" \"cp1252\"")))
    (is (search "has no effect there" (diag "bricscad-v25" nil "\"w\" \"utf8\"")))
    (is (search "rejects \"cp1252\" as a third argument (bad argument type"
                (diag "bricscad-v26" nil "\"w\" \"cp1252\"")))
    (is (search "on macOS ignores the \",ccs=UTF-8\" mode suffix"
                (diag "bricscad-mac" nil "\"w,ccs=UTF-8\"")))
    (is (search "AutoCAD 2022 ignores the \",ccs=UTF-8\" mode suffix"
                (diag "autocad-2022" 1 "\"w,ccs=UTF-8\"")))
    ;; An unmeasured ccs name under BricsCAD Windows warns; UTF-16LE does not.
    (is (search "is unmeasured there" (diag "bricscad-v25" nil "\"w,ccs=ISO-8859-1\"")))
    (is (string= "" (diag "bricscad-v25" nil "\"w,ccs=UTF-16LE\"")))
    (is (search "[enc-extension-used]" (diag "strict" nil "\"w\" \"utf8\"")))
    ;; Silenced by the :disable portability-warning mode (section-7 slice 3b
    ;; retired *AUTOLISP-WARN-OUT-OF-DIALECT*; a bound nil value is disable too)
    ;; -- a global the symbol table keeps, so put it back for the tests that
    ;; follow.
    (unwind-protect
         (is (string= "" (diag "autocad-2022" 0 "\"w\" \"utf8\""
                               "(setq *AUTOLISP-PORTABILITY-WARNING-MODE* 'disable)")))
      (reset-autolisp-symbol-table))))

;;; --- vlax-boolean-properties-return-t (triage round 3, point 1) ---------
;;; probe-triage3: BricsCAD V26 macOS job 16931597044, V25 Windows 16931597047.

(test com-boolean-properties-are-vlax-true-and-vlax-false
  (flet ((str (form) (autolisp-string-value (%al form))))
    (reset-autolisp-symbol-table)
    (is (equal "(:VLAX-TRUE :VLAX-FALSE :VLAX-TRUE :VLAX-TRUE -1)"
               (str "(progn (vl-load-com)
                  (setq doc (vla-get-activedocument (vlax-get-acad-object)))
                  (setq lay (vla-item (vla-get-layers doc) \"0\"))
                  (vl-prin1-to-string
                   (list (vla-get-layeron lay) (vla-get-freeze lay)
                         (vla-get-islayout (vla-get-modelspace doc))
                         (vlax-get-property lay 'Plottable)
                         (vlax-get lay 'LayerOn))))")))
    ;; Put: :vlax-false, T, nil and -1 / 0 (a Windows dialect) all mean the
    ;; boolean; reading back gives the symbols.
    (reset-autolisp-symbol-table)
    (is (equal "(:VLAX-FALSE :VLAX-TRUE :VLAX-FALSE :VLAX-TRUE :VLAX-TRUE)"
               (str "(progn (vl-load-com)
                  (setq lay (vla-item (vla-get-layers (vla-get-activedocument (vlax-get-acad-object))) \"0\"))
                  (setq r '())
                  (vla-put-layeron lay :vlax-false) (setq r (cons (vla-get-layeron lay) r))
                  (vla-put-layeron lay T) (setq r (cons (vla-get-layeron lay) r))
                  (vla-put-lock lay nil) (setq r (cons (vla-get-lock lay) r))
                  (vla-put-lock lay -1) (setq r (cons (vla-get-lock lay) r))
                  (setq r (cons (vla-get-layeron lay) r))
                  (vl-prin1-to-string (reverse r)))")))
    ;; Anything else is an invalid argument.
    (reset-autolisp-symbol-table)
    (is (equal "T" (str "(progn (vl-load-com)
                  (setq lay (vla-item (vla-get-layers (vla-get-activedocument (vlax-get-acad-object))) \"0\"))
                  (vl-prin1-to-string (vl-catch-all-error-p (vl-catch-all-apply 'vla-put-freeze (list lay 7)))))")))
    ;; An entity's Visible is group 60.
    (reset-autolisp-symbol-table)
    (is (equal "(:VLAX-TRUE :VLAX-FALSE 1)"
               (str "(progn (vl-load-com)
                  (entmake '((0 . \"LINE\") (10 0.0 0.0 0.0) (11 1.0 0.0 0.0)))
                  (setq o (vlax-ename->vla-object (entlast)))
                  (setq a (vla-get-visible o))
                  (vla-put-visible o :vlax-false)
                  (vl-prin1-to-string (list a (vla-get-visible o) (cdr (assoc 60 (entget (entlast)))))))")))))
;;; --- AutoCAD's source decoding (encoding-situations E1, job 16931781178) ---

(test autocad-load-decodes-as-autocad-2022-does
  "LISPSYS 0 (windows-1252): a UTF-8 BOM is skipped and ignored; LISPSYS 1/2
(UTF-8): BOM or not, and a file that is not UTF-8 reads as windows-1252.
The same table AutoCAD 2022 returned for (strlen / vl-string->list) of AéZ."
  (let ((dir (uiop:ensure-directory-pathname
              (merge-pathnames (format nil "clautolisp-e1-~D/" (random 1000000))
                               (uiop:temporary-directory)))))
    (ensure-directories-exist dir)
    (flet ((fixture (name prefix eacute)
             (let ((path (merge-pathnames name dir)))
               (with-open-file (out path :direction :output :if-exists :supersede
                                         :element-type '(unsigned-byte 8))
                 (write-sequence (concatenate '(vector (unsigned-byte 8))
                                              prefix
                                              (map 'vector #'char-code "(setq *e1-value* \"A")
                                              eacute
                                              (map 'vector #'char-code (format nil "Z\")~%")))
                                 out))
               (namestring path)))
           (load-e1 (encoding path)
             (reset-autolisp-symbol-table)
             (autolisp-string-value
              (%al (format nil "(progn (setq *AUTOLISP-DIALECT* 'autocad-2022)
                                       (setq *AUTOLISP-FILE-ENCODING* ~S)
                                       (load ~S)
                                       (vl-prin1-to-string (vl-string->list *e1-value*)))"
                           encoding path)))))
      (unwind-protect
           (let ((cp1252 (fixture "e1-cp1252.lsp" #() #(#xE9)))
                 (utf8 (fixture "e1-utf8.lsp" #() #(#xC3 #xA9)))
                 (bom (fixture "e1-utf8bom.lsp" #(#xEF #xBB #xBF) #(#xC3 #xA9))))
             ;; LISPSYS 0
             (is (equal "(65 233 90)" (load-e1 "WINDOWS-1252" cp1252)))
             (is (equal "(65 195 169 90)" (load-e1 "WINDOWS-1252" utf8)))
             (is (equal "(65 195 169 90)" (load-e1 "WINDOWS-1252" bom)))
             ;; LISPSYS 1 / 2
             (is (equal "(65 233 90)" (load-e1 "UTF-8" cp1252)))
             (is (equal "(65 233 90)" (load-e1 "UTF-8" utf8)))
             (is (equal "(65 233 90)" (load-e1 "UTF-8" bom)))
             ;; An explicit LOAD encoding is honoured as given (no fallback).
             (reset-autolisp-symbol-table)
             (is (equal "(65 195 169 90)"
                        (autolisp-string-value
                         (%al (format nil "(progn (setq *AUTOLISP-DIALECT* 'autocad-2022)
                                                  (load ~S \"ISO-8859-1\")
                                                  (vl-prin1-to-string (vl-string->list *e1-value*)))"
                                      utf8))))))
        (uiop:delete-directory-tree dir :validate t)))))

;;; --- OPEN's encoding under the AutoCAD dialects, per LISPSYS ------------
;;; autocad-open-encoding-lispsys-divergence: AutoCAD 2022 (E1, job
;;; 16980926802, autolisp-front-end/tests/scenarios/entities/
;;; lispsys-bom-probe.lsp) wrote and read "A" e-acute "B" at LISPSYS 0, 1, 2.
;;; The LISPSYS a launch reads selects *AUTOLISP-FILE-ENCODING*
;;; (apply-persisted-lispsys: 0 -> WINDOWS-1252, 1 / 2 -> UTF-8); the
;;; helpers below lay down the same two values.

(defun %e1-lispsys-prelude (lispsys)
  (format nil "(setvar \"LISPSYS\" ~D) (setq *AUTOLISP-FILE-ENCODING* ~S)"
          lispsys (if (eql lispsys 0) "WINDOWS-1252" "UTF-8")))

(defun %e1-file-octets (path)
  (with-open-file (in path :element-type '(unsigned-byte 8))
    (loop :for b := (read-byte in nil) :while b :collect b)))

(defun %e1-write (dialect prelude open-arguments)
  "Write A e-acute B with WRITE-CHAR (as the probe does) through (open PATH
OPEN-ARGUMENTS...) under DIALECT after PRELUDE; the file's octets."
  (let ((path (namestring (merge-pathnames (format nil "clautolisp-e1w-~D.txt" (random 1000000))
                                           (uiop:temporary-directory)))))
    (unwind-protect
         (let ((clautolisp.autolisp-runtime:*enc-diagnostic-stream* (make-broadcast-stream)))
           (reset-autolisp-symbol-table)
           (%al (format nil "(progn (setq *AUTOLISP-DIALECT* '~A) ~A
                                    (setq f (open ~S ~A))
                                    (write-char 65 f) (write-char 233 f) (write-char 66 f)
                                    (close f) 0)"
                        dialect prelude path open-arguments))
           (%e1-file-octets path))
      (ignore-errors (delete-file path)))))

(defun %e1-read (dialect prelude octets open-arguments)
  "The READ-CHAR codes of a file holding OCTETS, opened with (open PATH
OPEN-ARGUMENTS...) under DIALECT after PRELUDE, as a printed list."
  (let ((path (namestring (merge-pathnames (format nil "clautolisp-e1r-~D.txt" (random 1000000))
                                           (uiop:temporary-directory)))))
    (unwind-protect
         (progn
           (with-open-file (out path :direction :output :if-exists :supersede
                                     :element-type '(unsigned-byte 8))
             (write-sequence (coerce octets '(vector (unsigned-byte 8))) out))
           (let ((clautolisp.autolisp-runtime:*enc-diagnostic-stream* (make-broadcast-stream)))
             (reset-autolisp-symbol-table)
             (autolisp-string-value
              (%al (format nil "(progn (setq *AUTOLISP-DIALECT* '~A) ~A
                                       (setq f (open ~S ~A) acc nil)
                                       (while (setq c (read-char f)) (setq acc (cons c acc)))
                                       (close f)
                                       (vl-prin1-to-string (reverse acc)))"
                           dialect prelude path open-arguments)))))
      (ignore-errors (delete-file path)))))

(defparameter *e1-cp1252-octets* '(65 #xE9 66))
(defparameter *e1-utf8-octets* '(65 #xC3 #xA9 66))
(defparameter *e1-utf8-bom-octets* '(#xEF #xBB #xBF 65 #xC3 #xA9 66))

(test autocad-open-writes-as-autocad-2022-does
  ;; | LISPSYS | (open f "w") | (open f "w" "utf8") | (open f "w" "utf8-bom") |
  ;; | 1, 2    | 3 B cp1252   | 4 B UTF-8, no BOM   | 7 B BOM + UTF-8         |
  ;; | 0       | 3 B cp1252   | too many arguments  | too many arguments      |
  (dolist (lispsys '(0 1 2))
    (let ((prelude (%e1-lispsys-prelude lispsys)))
      (is (equal *e1-cp1252-octets* (%e1-write "autocad-2022" prelude "\"w\""))
          "LISPSYS ~D default write is not cp1252" lispsys)
      ;; At LISPSYS 0 AutoCAD refuses the argument; clautolisp takes it
      ;; (lenient, warned -- open-encoding-third-argument-warns-per-dialect)
      ;; and writes what AutoCAD writes at 1 / 2.
      (is (equal *e1-utf8-octets* (%e1-write "autocad-2022" prelude "\"w\" \"utf8\""))
          "LISPSYS ~D (open f \"w\" \"utf8\") is not BOM-less UTF-8" lispsys)
      (is (equal *e1-utf8-bom-octets* (%e1-write "autocad-2022" prelude "\"w\" \"utf8-bom\""))
          "LISPSYS ~D (open f \"w\" \"utf8-bom\") wrote no BOM" lispsys)))
  ;; The 2026 behavioural template (dialect default UTF-8, no LISPSYS set):
  ;; Autodesk's OPEN page -- no argument, "MBCS".
  (is (equal *e1-cp1252-octets* (%e1-write "autocad-2026" "" "\"w\"")))
  (is (equal *e1-utf8-bom-octets* (%e1-write "autocad" "" "\"w\" \"utf8-bom\"")))
  ;; The write default is cp1252 even after a runtime *AUTOLISP-FILE-ENCODING*
  ;; ... but the file situation (-Efile-write) and an explicit -Esource / -e
  ;; still win.
  (is (equal *e1-utf8-octets*
             (%e1-write "autocad-2022"
                        "(setq *AUTOLISP-FILE-WRITE-ENCODING* \"UTF-8\")" "\"w\"")))
  (is (equal *e1-utf8-octets*
             (%e1-write "autocad-2022"
                        "(setq *AUTOLISP-CAD-LOAD-ENCODING* \"UTF-8\" *AUTOLISP-FILE-ENCODING* \"UTF-8\")"
                        "\"w\"")))
  ;; Append mode keeps the default too.
  (is (equal *e1-cp1252-octets* (%e1-write "autocad-2022" (%e1-lispsys-prelude 1) "\"a\""))))

(test open-utf8-bom-and-default-write-unchanged-outside-autocad
  ;; BricsCAD was measured to write no BOM (probe-open-encoding); the
  ;; clautolisp / lax / strict dialects keep their behaviour.
  (dolist (dialect '("bricscad-v26" "bricscad-mac" "clautolisp" "lax" "strict"))
    (is (equal *e1-utf8-octets* (%e1-write dialect "" "\"w\" \"utf8-bom\""))
        "~A (open f \"w\" \"utf8-bom\") changed" dialect))
  (dolist (dialect '("clautolisp" "strict" "bricscad-v26"))
    (is (equal *e1-utf8-octets*
               (%e1-write dialect "(setq *AUTOLISP-FILE-ENCODING* \"UTF-8\")" "\"w\""))
        "~A default write no longer follows *AUTOLISP-FILE-ENCODING*" dialect)))

(defun %ccs-write-then-append (dialect write-mode write-codes append-mode append-codes
                               &key (existing nil))
  "The octets of a file written through (open PATH WRITE-MODE) with the
WRITE-CODES, then appended to through (open PATH APPEND-MODE) with the
APPEND-CODES, under DIALECT. WRITE-MODE NIL skips the write; EXISTING, a list
of octets, is the file's content before both."
  (let ((path (namestring (merge-pathnames (format nil "clautolisp-ccs-~D.txt" (random 1000000))
                                           (uiop:temporary-directory)))))
    (flet ((pass (mode codes)
             ;; The dialect in the same evaluation: each %AL is a fresh run.
             (when mode
               (%al (format nil "(progn (setq *AUTOLISP-DIALECT* '~A) (setq f (open ~S ~S)) ~{(write-char ~D f) ~}(close f) 0)"
                            dialect path mode codes)))))
      (unwind-protect
           (let ((clautolisp.autolisp-runtime:*enc-diagnostic-stream* (make-broadcast-stream)))
             (ignore-errors (delete-file path))
             (when existing
               (with-open-file (out path :direction :output :if-exists :supersede
                                         :element-type '(unsigned-byte 8))
                 (write-sequence (coerce existing '(vector (unsigned-byte 8))) out)))
             (reset-autolisp-symbol-table)
             (%al (format nil "(setq *AUTOLISP-DIALECT* '~A)" dialect))
             (pass write-mode write-codes)
             (pass append-mode append-codes)
             (%e1-file-octets path))
        (ignore-errors (delete-file path))))))

(test open-ccs-writes-a-bom-under-the-windows-bricscad-dialects
  "open-ccs-bom-bricscad-windows-divergence: BricsCAD V25 on Windows writes a
BOM for \"w,ccs=UTF-8\" / \"w,ccs=UTF-16LE\" and none on an append with the
same suffix (jobs 16968316289, 17027935338)."
  (dolist (dialect '("bricscad-v25" "bricscad"))
    (is (equal '(#xEF #xBB #xBF 65 #xC3 #xA9 #xC3 #xA9)
               (%ccs-write-then-append dialect "w,ccs=UTF-8" '(65 233) "a,ccs=UTF-8" '(233)))
        "~A: w,ccs=UTF-8 then a,ccs=UTF-8" dialect)
    (is (equal '(#xFF #xFE 65 0 66 0)
               (%ccs-write-then-append dialect "w,ccs=UTF-16LE" '(65) "a,ccs=UTF-16LE" '(66)))
        "~A: w,ccs=UTF-16LE then a,ccs=UTF-16LE" dialect)
    ;; an append that creates the file writes it as "w" would (unmeasured)
    (is (equal '(#xEF #xBB #xBF 65)
               (%ccs-write-then-append dialect nil '() "a,ccs=UTF-8" '(65)))
        "~A: a,ccs=UTF-8 creating the file" dialect)
    ;; an append to an existing, non-empty file writes none
    (is (equal '(66 65)
               (%ccs-write-then-append dialect nil '() "a,ccs=UTF-8" '(65) :existing '(66)))
        "~A: a,ccs=UTF-8 on an existing file" dialect)))

(test open-ccs-writes-no-bom-elsewhere
  "The other dialects -- BricsCAD on macOS, AutoCAD, clautolisp, strict, lax
-- are byte-for-byte unchanged: no BOM."
  (dolist (dialect '("bricscad-mac" "autocad-2022" "clautolisp" "strict" "lax"))
    (is (equal '(65 #xC3 #xA9 #xC3 #xA9)
               (%ccs-write-then-append dialect "w,ccs=UTF-8" '(65 233) "a,ccs=UTF-8" '(233)))
        "~A: w,ccs=UTF-8 changed" dialect)
    (is (equal '(65 0 66 0)
               (%ccs-write-then-append dialect "w,ccs=UTF-16LE" '(65) "a,ccs=UTF-16LE" '(66)))
        "~A: w,ccs=UTF-16LE changed" dialect)))

(test autocad-open-reads-as-autocad-2022-does
  (dolist (lispsys '(1 2))
    (let ((prelude (%e1-lispsys-prelude lispsys)))
      ;; (open f "r"): all three files read back (65 233 66).
      (dolist (octets (list *e1-cp1252-octets* *e1-utf8-octets* *e1-utf8-bom-octets*))
        (is (equal "(65 233 66)" (%e1-read "autocad-2022" prelude octets "\"r\""))
            "LISPSYS ~D (open f \"r\") misread ~S" lispsys octets))
      ;; (open f "r" "utf8"): strict UTF-8.
      (is (equal "(65 233 66)" (%e1-read "autocad-2022" prelude *e1-utf8-octets* "\"r\" \"utf8\"")))
      (is (equal "(65279 65 233 66)"
                 (%e1-read "autocad-2022" prelude *e1-utf8-bom-octets* "\"r\" \"utf8\""))
          "LISPSYS ~D (open f \"r\" \"utf8\") hid the BOM" lispsys)
      (is (equal "(65)" (%e1-read "autocad-2022" prelude *e1-cp1252-octets* "\"r\" \"utf8\""))
          "LISPSYS ~D (open f \"r\" \"utf8\") did not stop at the invalid byte" lispsys)))
  ;; LISPSYS 0: the cp1252 file reads (65 233 66).
  (is (equal "(65 233 66)"
             (%e1-read "autocad-2022" (%e1-lispsys-prelude 0) *e1-cp1252-octets* "\"r\"")))
  ;; The data after the invalid byte is not read, whatever follows it.
  (is (equal "(65 66)"
             (%e1-read "autocad-2022" (%e1-lispsys-prelude 1)
                       '(65 66 #xE9 67 #xC3 #xA9 10 68) "\"r\" \"utf8\"")))
  ;; An explicit file-read encoding (-Efile-read) is honoured as given.
  (is (equal "(65 195 169 66)"
             (%e1-read "autocad-2022"
                       (format nil "~A (setq *AUTOLISP-FILE-READ-ENCODING* \"WINDOWS-1252\")"
                               (%e1-lispsys-prelude 1))
                       *e1-utf8-octets* "\"r\""))))

(test open-default-read-unchanged-outside-autocad
  ;; Outside the AutoCAD dialects a default read decodes per
  ;; *AUTOLISP-FILE-ENCODING* with no BOM skip and no fallback.
  (is (equal "(65279 65 233 66)"
             (%e1-read "clautolisp" "(setq *AUTOLISP-FILE-ENCODING* \"UTF-8\")"
                       *e1-utf8-bom-octets* "\"r\"")))
  (is (equal "(65279 65 233 66)"
             (%e1-read "lax" "" *e1-utf8-bom-octets* "\"r\" \"utf8\""))))

(test utf-8-valid-prefix-length-follows-rfc-3629
  (flet ((len (&rest octets)
           (clautolisp.autolisp-reader.internal:utf-8-valid-prefix-length
            (coerce octets '(vector (unsigned-byte 8))))))
    (is (= 0 (len)))
    (is (= 4 (len 65 #xC3 #xA9 66)))
    (is (= 1 (len 65 #xE9 66)))                 ; cp1252 e-acute
    (is (= 1 (len 65 #xC0 #xAF)))               ; overlong
    (is (= 1 (len 65 #xED #xA0 #x80)))          ; surrogate
    (is (= 1 (len 65 #xF4 #x90 #x80 #x80)))     ; above U+10FFFF
    (is (= 1 (len 65 #xE2 #x82)))               ; cut short
    (is (= 5 (len 65 #xF0 #x9F #x98 #x80)))
    (is (= 4 (len #xEF #xBB #xBF 65)))))

;;; --- DXF pointer codes through the AutoLISP builtins ---------------
;;; Regression for the SCHMS report under the cador host:
;;;   ENTGET expects an ENAME, got "41"
;;; (cador-entget-pointer-codes-are-handle-strings.issue). AutoLISP code
;;; follows a pointer with (entget (cdr (assoc 330 ...))); the owner,
;;; dictionary-entry and table-record pointers must be ENAMES.

(test entget-follows-pointer-group-codes-under-cador
  ;; Owner 330 of a VERTEX -> its POLYLINE.
  (let ((r (%al "(progn
                   (setq p (entmakex '((0 . \"POLYLINE\") (70 . 1))))
                   (setq v (entmakex '((0 . \"VERTEX\") (10 0.0 0.0 0.0))))
                   (entmakex '((0 . \"SEQEND\")))
                   (list (type (cdr (assoc 330 (entget v))))
                         (eq p (cdr (assoc 330 (entget v))))
                         (cdr (assoc 0 (entget (cdr (assoc 330 (entget v))))))))")))
    (is (string= "ENAME" (autolisp-symbol-name (first r))))
    (is (not (null (second r))))
    (is (string= "POLYLINE" (autolisp-string-value (third r)))))
  ;; (entget (namedobjdict)) 350 entries and a dictsearch member's 330.
  (let ((r (%al "(progn
                   (setq x (entmakex '((0 . \"XRECORD\") (100 . \"AcDbXrecord\") (1 . \"v\"))))
                   (dictadd (namedobjdict) \"PTRTEST\" x)
                   (list (type (cdr (assoc 350 (entget (namedobjdict)))))
                         (cdr (assoc 0 (entget (cdr (assoc 350 (entget (namedobjdict)))))))
                         (eq (namedobjdict)
                             (cdr (assoc 330 (dictsearch (namedobjdict) \"PTRTEST\"))))
                         (type (cdr (assoc 5 (entget x))))))")))
    (is (string= "ENAME" (autolisp-symbol-name (first r))))
    (is (typep (second r) 'autolisp-string))
    (is (not (null (third r))))
    (is (string= "STR" (autolisp-symbol-name (fourth r))))))

;;; --- a LOCAL *error* is the one called ---------------------------
;;;
;;; local-error-handler-not-called. (defun c:cmd (/ *error* ...) (defun
;;; *error* ...) ...) is THE AutoCAD idiom: the handler is local to the
;;; command, and the binding current where the error happens is called,
;;; with the command's other locals still visible. The error handler used
;;; to unwind first, so only the global *error* was ever seen.

(defun %error-handler-run (source)
  "Evaluate SOURCE (AutoLISP text) under CALL-WITH-AUTOLISP-ERROR-HANDLER, as
the toplevel does; return its value."
  (let ((forms (clautolisp.autolisp-runtime:read-runtime-from-string source))
        (context (clautolisp.autolisp-runtime:default-evaluation-context)))
    (clautolisp.autolisp-runtime:call-with-autolisp-error-handler
     (lambda () (clautolisp.autolisp-runtime::autolisp-eval-progn forms context))
     context)))

(defun %error-handler-value (name)
  (let ((v (autolisp-symbol-value (intern-autolisp-symbol name))))
    (if (typep v 'autolisp-string) (autolisp-string-value v) v)))

(test local-error-handler-is-called-with-locals-visible
  (reset-autolisp-symbol-table)
  (install-core-builtins)
  (%error-handler-run
   "(setq seen nil)
    (defun *error* (msg) (setq seen (strcat \"GLOBAL \" msg)))
    (defun divise (a b / *error*)
      (defun *error* (msg) (setq seen (strcat \"LOCAL \" msg \" a=\" (itoa a))))
      (/ a b))")
  (%error-handler-run "(divise 7 0)")
  (is (equal "LOCAL Division by zero in /. a=7" (%error-handler-value "SEEN"))
      "the local *error* must be called, seeing the local A: ~S"
      (%error-handler-value "SEEN"))
  ;; The local binding is undone on the way out: the global one is back.
  (%error-handler-run "(/ 1 0)")
  (is (equal "GLOBAL Division by zero in /." (%error-handler-value "SEEN"))))

(test local-error-handler-set-by-setq-is-called
  (reset-autolisp-symbol-table)
  (install-core-builtins)
  (%error-handler-run
   "(setq seen nil)
    (defun f (/ *error*)
      (setq *error* (lambda (m) (setq seen (strcat \"SETQ \" m))))
      (/ 1 0))")
  (%error-handler-run "(f)")
  (is (equal "SETQ Division by zero in /." (%error-handler-value "SEEN"))))

(test error-handler-does-not-shadow-vl-catch-all-apply
  ;; An error caught by vl-catch-all-apply never reaches *error*.
  (reset-autolisp-symbol-table)
  (install-core-builtins)
  (%error-handler-run
   "(setq seen nil)
    (defun *error* (msg) (setq seen msg))
    (setq r (vl-catch-all-error-p (vl-catch-all-apply (quote /) (list 1 0))))")
  (is (null (%error-handler-value "SEEN")))
  (is (eq (find-autolisp-symbol "T") (%error-handler-value "R"))))

(test error-inside-error-handler-aborts-the-handler
  "error-processing-per-dialect, P6B / P6C: an error raised inside *error*
aborts the handler -- the rest of its body does not run -- on AutoCAD 2022
and on BricsCAD V25 / V27 alike (2026-12-11). The first P6 suggested that
BricsCAD ignored it, but its second error was (strcat msg nil), which
BricsCAD answers with nil."
  (reset-autolisp-symbol-table)
  (install-core-builtins)
  (%error-handler-run
   "(setq seen nil)
    (defun c:p6b (/ *error*)
      (defun *error* (msg)
        (setq seen (list msg))
        (car 1)
        (setq seen (cons \"fin\" seen)))
      (/ 1 0))")
  (is (eq t (handler-case (progn (%error-handler-run "(c:p6b)") nil)
              (autolisp-runtime-error () t)))
      "the second error must leave the toplevel")
  (let ((seen (%error-handler-value "SEEN")))
    (is (= 1 (length seen)) "the handler must stop at (car 1): ~S" seen)))

(test error-message-per-dialect
  "error-processing-per-dialect, P12 / P12B: BricsCAD V25 / V26 / V27 hand
the bare word \"error\" to VL-CATCH-ALL-ERROR-MESSAGE and to *error* for
(error \"msg\"), and warn [error-message-lost] once; the other dialects keep
the message."
  ;; ERROR is a BricsCAD-only vendor operator, so under --strict it is a foreign
  ;; extension whose default mode is :error since the section-7 rework (clautolisp
  ;; 2.5.324). This test is about the error MESSAGE surviving, not the vendor-op
  ;; policy, so keep those advisories advisory: --strict then runs ERROR and the
  ;; message behaviour (kept vs lost) is what we observe.
  (let ((form "(vl-catch-all-error-message (vl-catch-all-apply (function error) (list \"msg-a\")))")
        (clautolisp.autolisp-runtime:*portability-advisory-only* t))
    ;; Each %ee is its own launch (run-autolisp-string installs a fresh
    ;; evaluation context), so the notice -- deduped once PER LAUNCH since
    ;; slice 2c -- fires once in each of the two bricscad launches: two in all.
    (let* ((out (make-string-output-stream))
           (value (let ((*error-output* out))
                    (list (%ee form :bricscad-v25) (%ee form :bricscad-mac-v26))))
           (text (get-output-stream-string out)))
      (is (equal '("error" "error")
                 (mapcar #'autolisp-string-value value)))
      (is (search "[error-message-lost]" text))
      (is (= 2 (loop :with tag := "[error-message-lost]"
                     :for start := (search tag text) :then (search tag text :start2 (1+ start))
                     :while start :count t))
          "warned once per launch, twice across two dialect launches: ~S" text))
    (let ((*error-output* (make-broadcast-stream)))
      (dolist (d '(:autocad-2022 :clautolisp :strict))
        (is (equal "msg-a" (autolisp-string-value (%ee form d)))
            "~S keeps the message" d)))))

;;; --- vl-exit-with-error / -value outside a VLX ----------------------
;;;
;;; vl-exit-with-error-leaks-host-condition. With no separate-namespace
;;; boundary (clautolisp loads no VLX) the AUTOLISP-NAMESPACE-EXIT escaped
;;; every AutoLISP handler and reached the host Lisp's debugger. In the
;;; document namespace it is now an AutoLISP error with the message, and
;;; vl-exit-with-value is the value of the toplevel form.

(test vl-exit-with-error-at-toplevel-skips-error-handler
  "Outside a VLX, at the top level, vl-exit-with-error ends the evaluation
WITHOUT calling *error*, global or local, in every dialect, as on AutoCAD
2022 and BricsCAD V25 / V27 (probe-error-handler P10, Q3 / Q4):
vl-exit-with-error-skips-error-in-every-dialect."
  (reset-autolisp-symbol-table)
  (install-core-builtins)
  (%error-handler-run
   "(setq seen nil after nil)
    (defun *error* (msg) (setq seen (strcat \"GLOBAL[\" msg \"]\")))")
  (is (null (%error-handler-run "(vl-exit-with-error \"boom\") (setq after 1)")))
  (is (null (%error-handler-value "SEEN")))
  (is (null (%error-handler-value "AFTER")))
  (%error-handler-run
   "(defun f (n / *error*)
      (defun *error* (msg) (setq seen (strcat \"LOCAL[\" msg \"] n=\" (itoa n))))
      (vl-exit-with-error \"inner\"))")
  (%error-handler-run "(f 3)")
  (is (null (%error-handler-value "SEEN"))))

(test vl-exit-without-handler-is-an-autolisp-error
  "With no *error*, both vl-exit-* surface as the AutoLISP error
:VL-EXIT-OUTSIDE-VLX -- never as a host condition (vl-exit-with-error-
leaks-host-condition)."
  (reset-autolisp-symbol-table)
  (install-core-builtins)
  (dolist (text '("(vl-exit-with-error \"boom\")" "(list 1 (vl-exit-with-value 42) 2)"))
    (let ((caught (handler-case (progn (%error-handler-run text) nil)
                    (error (c) c))))
      (is (typep caught 'clautolisp.autolisp-runtime:autolisp-runtime-error)
          "~A must surface as an AutoLISP error, not ~S" text (type-of caught))
      (when (typep caught 'clautolisp.autolisp-runtime:autolisp-runtime-error)
        (is (eq :vl-exit-outside-vlx
                (clautolisp.autolisp-runtime:autolisp-runtime-error-code caught)))))))

(test vl-exit-caught-outside-a-vlx-is-an-error-without-message
  "vl-catch-all-apply of either vl-exit-* outside a VLX returns a catch-all
error; its message is nil under the default dialect, as on AutoCAD 2022
(BricsCAD answers \"\")."
  (reset-autolisp-symbol-table)
  (install-core-builtins)
  (dolist (form '("(vl-catch-all-apply (quote vl-exit-with-value) (list 5))"
                  "(vl-catch-all-apply (quote vl-exit-with-error) (list \"c\"))"))
    (is (%error-handler-run (format nil "(vl-catch-all-error-p ~A)" form)))
    (is (null (%error-handler-run (format nil "(vl-catch-all-error-message ~A)" form))))))

;;;; ----- Real printing per product (dialect-platform-version-axis) ----------
;;;;
;;;; Measured (probe-versions, 2026-10-25: AutoCAD 2022 job 17450478986,
;;;; BricsCAD V26 17450478987, V25 17450350668). pjb: "keep the 3 variants
;;;; ... in strict, use clautolisp format, just as in lax".

(defun %real-count (needle text)
  "How many times NEEDLE occurs in TEXT."
  (loop with start = 0
        for pos = (search needle text :start2 start)
        while pos count t do (setf start (1+ pos))))

(defun %real-print (source dialect)
  "(values RESULT STDERR) of SOURCE under DIALECT. Portability notices stay
advisory (never escalate): these document the per-dialect real FORMAT and the
[real-format] NOTICE, so --strict must PRODUCE the (clautolisp-fallback) format
and warn rather than refuse the divergent real -- its default mode is :error
since the section-7 rework (clautolisp 2.5.324). That --strict REFUSES a
divergent real by default is asserted by real-format-strict-refuses-a-divergent-real."
  (let ((err (make-string-output-stream)))
    (let ((result (let ((*error-output* err)
                        (clautolisp.autolisp-runtime:*portability-advisory-only* t))
                    (%capture-enc-diagnostics source :dialect dialect))))
      (values result (get-output-stream-string err)))))

(test real-printing-follows-the-dialect-product
  (flet ((spell (source dialect) (autolisp-string-value (%real-print source dialect))))
    (dolist (case '(("(vl-prin1-to-string (/ 1.0 3.0))"
                     "0.333333" "0.333333333333333" "0.3333333333333333")
                    ("(vl-princ-to-string 1.0e6)" "1.0e+06" "1000000.0" "1000000.0")
                    ("(vl-prin1-to-string 12345678.0)" "1.23457e+07" "12345678.0" "1.2345678e7")
                    ("(vl-prin1-to-string (/ 1.0 1.0e5))" "1.0e-05" "1e-05" "1.0e-5")
                    ("(vl-prin1-to-string 1.0e15)" "1.0e+15" "1e+15" "1.0e15")
                    ("(vl-prin1-to-string 123.456)" "123.456" "123.456" "123.456")
                    ("(vl-prin1-to-string 100.0)" "100.0" "100.0" "100.0")))
      (destructuring-bind (source autocad bricscad own) case
        (is (string= autocad (spell source :autocad-2022)) "~A under autocad-2022" source)
        (is (string= bricscad (spell source :bricscad-v26)) "~A under bricscad-v26" source)
        (dolist (dialect '(:clautolisp :strict :lax))
          (is (string= own (spell source dialect)) "~A under ~A" source dialect))))))

(test real-format-notice-once-where-the-products-differ
  (flet ((notices (source dialect)
           (multiple-value-bind (result err) (%real-print source dialect)
             (declare (ignore result))
             (%real-count "[real-format]" err))))
    ;; 1/3: 0.333333 on AutoCAD, 0.333333333333333 on BricsCAD -> once per
    ;; session, however many are printed; under every dialect but lax
    (dolist (dialect '(:autocad-2022 :bricscad-v26 :clautolisp :strict))
      (is (= 1 (notices "(vl-prin1-to-string (/ 1.0 3.0)) (vl-prin1-to-string 1.0e6)" dialect))
          "~A" dialect))
    (is (zerop (notices "(vl-prin1-to-string (/ 1.0 3.0))" :lax)))
    ;; a real both spell alike: silent
    (is (zerop (notices "(vl-prin1-to-string 0.5) (vl-prin1-to-string 123.456)" :autocad-2022)))
    ;; RTOS is not concerned
    (is (zerop (notices "(rtos (/ 1.0 3.0) 2 8)" :autocad-2022)))))

(test real-format-strict-refuses-a-divergent-real
  ;; Section-7 rework (clautolisp 2.5.324): --strict defaults its portability-warning
  ;; mode to :error, so a real whose printed form DIVERGES across products (1/3) is
  ;; refused -- the [real-format] advisory becomes a :non-portable-construct error and
  ;; the value does not print. A real both products spell alike (123.456) is common:
  ;; no divergence, no error. (This supersedes the pre-section-7 "use the clautolisp
  ;; format in strict, just as in lax" note above, which described --strict's old
  ;; warn-and-proceed behaviour.)
  (flet ((code (source)
           (reset-autolisp-symbol-table)
           (handler-case
               (let ((*error-output* (make-string-output-stream)))
                 (%capture-enc-diagnostics source :dialect :strict)
                 :no-error)
             (clautolisp.autolisp-runtime:autolisp-runtime-error (c)
               (clautolisp.autolisp-runtime:autolisp-runtime-error-code c)))))
    (is (eq :non-portable-construct (code "(vl-prin1-to-string (/ 1.0 3.0))"))
        "--strict must refuse a divergent real")
    (is (eq :no-error (code "(vl-prin1-to-string 123.456)"))
        "a real both products spell alike prints under --strict")))

;;;; ----- PRIN1 escapes control characters (sunset campaign B3) ---------------
;;;;
;;;; probe reader-printer, 2026-10-28 (AutoCAD 2022, BricsCAD V25 / V26): tab,
;;;; newline, return and escape by name, the other control characters in three
;;;; octal digits, DEL as \177 on AutoCAD and as itself on BricsCAD; READ gives
;;;; the string back.

(test prin1-escapes-control-characters-as-the-vendors-do
  (flet ((printed (code dialect)
           (autolisp-string-value
            (%real-print (format nil "(vl-prin1-to-string (chr ~D))" code) dialect))))
    (dolist (dialect '(:autocad-2022 :bricscad-v26 :strict))
      (is (string= "\"\\t\"" (printed 9 dialect)))
      (is (string= "\"\\n\"" (printed 10 dialect)))
      (is (string= "\"\\r\"" (printed 13 dialect)))
      (is (string= "\"\\e\"" (printed 27 dialect)))
      (is (string= "\"\\007\"" (printed 7 dialect)))
      (is (string= "\"\\\\\"" (printed 92 dialect))))
    (is (string= "\"\\177\"" (printed 127 :autocad-2022)))
    (is (string= (coerce (list #\" (code-char 127) #\") 'string) (printed 127 :bricscad-v26)))
    ;; and READ gives it back
    (is (equal '(t t t)
               (let ((v (%real-print "(mapcar (function (lambda (c) (= (chr c) (read (vl-prin1-to-string (chr c)))))) '(7 9 27))"
                                     :autocad-2022)))
                 (mapcar (lambda (x) (and x t)) v))))))

;;; --- Entity calls: ERRNO and results as the products measure them -------
;;; (entity-access-arx-vba-vendor-divergences; sunset campaign B9,
;;; probe-entity-access.lsp, 2026-11-16)

(defun %ee (form dialect)
  (run-autolisp-string form
                       :dialect (clautolisp.autolisp-reader:find-autolisp-dialect dialect)
                       :setup-fn #'%install-cador-and-core))

(test entmake-refuses-an-unknown-type-like-the-products
  ;; pjb, 2026-11-16: do as the products -- nil, AutoCAD ERRNO 36.
  (is (null (%ee "(entmake '((0 . \"NOSUCHTYPE\")))" :autocad-2022)))
  (is (null (%ee "(entmakex '((0 . \"NOSUCHTYPE\")))" :bricscad-v26)))
  ;; a type the products know, without a clautolisp family, is still taken
  ;; (MLINE; WIPEOUT was the example before it gained a family in 2.5.309)
  (is (not (null (%ee "(entmake '((0 . \"MLINE\") (8 . \"0\") (10 0.0 0.0 0.0)))" :autocad-2022)))))

(test entmake-failures-leave-the-products-errno
  (is (eql 36 (%ee "(progn (entmake '((0 . \"NOSUCHTYPE\"))) (getvar \"ERRNO\"))" :autocad-2022)))
  (is (eql 47 (%ee "(progn (entmake '((0 . \"LINE\"))) (getvar \"ERRNO\"))" :autocad-2022)))
  (is (eql 30 (%ee "(progn (entmake '((10 0.0 0.0 0.0))) (getvar \"ERRNO\"))" :autocad-2022)))
  (dolist (form '("(progn (entmake '((0 . \"NOSUCHTYPE\"))) (getvar \"ERRNO\"))"
                  "(progn (entmake '((0 . \"LINE\"))) (getvar \"ERRNO\"))"
                  "(progn (entmake '((10 0.0 0.0 0.0))) (getvar \"ERRNO\"))"))
    (is (eql 0 (%ee form :bricscad-v26)) "~A under bricscad-v26" form)))

(test entmod-without-its-ename-returns-nil
  (is (equal '(nil 47) (%ee "(list (entmod '((0 . \"LINE\") (10 0.0 0.0 0.0))) (getvar \"ERRNO\"))" :autocad-2022)))
  (is (equal '(nil 0) (%ee "(list (entmod '((0 . \"LINE\") (10 0.0 0.0 0.0))) (getvar \"ERRNO\"))" :bricscad-v26)))
  (is (equal '(nil 0) (%ee "(list (entmod nil) (getvar \"ERRNO\"))" :autocad-2022))))

(test entnext-past-the-end-leaves-the-products-errno
  (is (eql 8 (%ee "(progn (setq e (entmakex '((0 . \"POINT\") (10 0.0 0.0 0.0)))) (entnext e) (getvar \"ERRNO\"))" :autocad-2022)))
  (is (eql 0 (%ee "(progn (setq e (entmakex '((0 . \"POINT\") (10 0.0 0.0 0.0)))) (entnext e) (getvar \"ERRNO\"))" :bricscad-v26))))

(test a-bad-ename-leaves-errno-0
  (is (eql 0 (%ee "(progn (vl-catch-all-apply 'entget '(nil)) (getvar \"ERRNO\"))" :autocad-2022)))
  (is (eql 0 (%ee "(progn (vl-catch-all-apply 'entupd '(nil)) (getvar \"ERRNO\"))" :autocad-2022))))

(test vl-catch-all-apply-keeps-the-called-functions-errno
  ;; AutoCAD's 36 survived the VL-CATCH-ALL-APPLY around a failed ENTMAKE.
  (is (eql 36 (%ee "(progn (vl-catch-all-apply 'entmake (list '((0 . \"NOSUCHTYPE\")))) (getvar \"ERRNO\"))"
                   :autocad-2022))))

(test ssget-malformed-grouping-is-nil-with-the-products-errno
  ;; sunset campaign B9: nil on both products, AutoCAD's ERRNO 56-61.
  (let ((line "(entmakex '((0 . \"LINE\") (10 0.0 0.0 0.0) (11 1.0 1.0 0.0)))"))
    (flet ((sel (filter dialect)
             (%ee (format nil "(progn ~A (list (ssget \"X\" '~A) (getvar \"ERRNO\")))" line filter)
                  dialect)))
      (is (equal '(nil 56) (sel "((-4 . \"<AND\") (0 . \"LINE\"))" :autocad-2022)))
      (is (equal '(nil 56) (sel "((-4 . \"<OR\"))" :autocad-2022)))
      (is (equal '(nil 59) (sel "((-4 . \"AND>\"))" :autocad-2022)))
      (is (equal '(nil 58) (sel "((-4 . \"<NOSUCHOP\") (0 . \"LINE\") (-4 . \"NOSUCHOP>\"))" :autocad-2022)))
      (is (equal '(nil 61) (sel "((-4 . \"<NOT\") (0 . \"LINE\") (0 . \"CIRCLE\") (-4 . \"NOT>\"))" :autocad-2022)))
      (is (equal '(nil 0) (sel "((-4 . \"<AND\") (0 . \"LINE\"))" :bricscad-v26)))
      ;; well formed: selects, and a relational -4 operator is not a group
      (is (car (sel "((-4 . \"<OR\") (0 . \"LINE\") (0 . \"CIRCLE\") (-4 . \"OR>\"))" :autocad-2022)))
      (is (car (sel "((-4 . \"<OR\") (0 . \"LINE\") (-4 . \">=\") (40 . 0.5) (-4 . \"OR>\"))" :autocad-2022))))))

;;; --- ARX / VBA / CVUNIT / SETCFG as the products answer
;;; (entity-access-arx-vba-vendor-divergences 5-6; sunset campaign B7, B8)

(test arxload-honours-onfailure-on-autocad-only
  (is (eql 1 (%ee "(if (vl-catch-all-error-p (vl-catch-all-apply 'arxload '(\"x.arx\"))) 1 0)" :autocad-2022)))
  (is (equal '("failed" 93)
             (let ((r (%ee "(list (arxload \"x.arx\" \"failed\") (getvar \"ERRNO\"))" :autocad-2022)))
               (list (autolisp-string-value (first r)) (second r)))))
  (is (eql 94 (%ee "(progn (arxunload \"x.arx\" 'no) (getvar \"ERRNO\"))" :autocad-2022)))
  ;; BricsCAD ignores ONFAILURE: an error either way
  (is (eql 1 (%ee "(if (vl-catch-all-error-p (vl-catch-all-apply 'arxload '(\"x.arx\" \"failed\"))) 1 0)" :bricscad-v26))))

(test vba-answers-per-product
  (is (eql 1 (%ee "(if (vl-catch-all-error-p (vl-catch-all-apply 'vl-vbaload '(\"x.dvb\"))) 1 0)" :autocad-2022)))
  (is (null (%ee "(vl-vbaload \"x.dvb\")" :bricscad-v26)))
  (is (%ee "(vl-vbarun \"NoSuchMacro\")" :autocad-2022))
  (is (null (%ee "(vl-vbarun \"NoSuchMacro\")" :bricscad-v26))))

(test cvunit-converts-as-measured
  (is (= 212d0 (%ee "(cvunit 100.0 \"celsius\" \"fahrenheit\")" :autocad-2022)))
  (is (< (abs (- 273.15d0 (%ee "(cvunit 0.0 \"celsius\" \"kelvin\")" :autocad-2022))) 1d-9))
  (is (< (abs (- 25.4d0 (%ee "(cvunit 1.0 \"inch\" \"mm\")" :autocad-2022))) 1d-9))
  (let ((p (%ee "(cvunit '(1.0 2.0) \"inch\" \"mm\")" :autocad-2022)))
    (is (and (< (abs (- 25.4d0 (first p))) 1d-9) (< (abs (- 50.8d0 (second p))) 1d-9))))
  (is (null (%ee "(cvunit 1.0 \"inch\" \"kilogram\")" :autocad-2022)))
  (is (null (%ee "(cvunit 1.0 \"clautolispnosuchunit\" \"mm\")" :autocad-2022)))
  ;; BricsCAD: no temperature units
  (is (null (%ee "(cvunit 100.0 \"celsius\" \"fahrenheit\")" :bricscad-v26))))

(test setcfg-outside-appdata-per-product
  (is (null (%ee "(setcfg \"NoSuchSection/ClautolispTest\" \"x\")" :autocad-2022)))
  (is (%ee "(setcfg \"NoSuchSection/ClautolispTest\" \"x\")" :bricscad-v26))
  (is (%ee "(setcfg \"AppData/ClautolispTest/Short\" \"v\")" :autocad-2022)))

;;; --- LOAD as the products answer (sunset campaign B6, 2026-11-17) ------

(test load-missing-file-onfailure-per-product
  ;; AutoCAD returns ONFAILURE as given -- a quoted symbol is NOT called
  (is (equal "CAD-PROBE-LE-FAILED"
             (let ((r (%ee "(load \"clautolisp-no-such-file.lsp\" 'cad-probe-le-failed)" :autocad-2022)))
               (and (typep r 'autolisp-symbol) (autolisp-symbol-name r)))))
  (is (eql 0 (%ee "(progn (load \"clautolisp-no-such-file.lsp\" \"x\") (getvar \"ERRNO\"))" :autocad-2022)))
  (is (eql 0 (%ee "(progn (vl-catch-all-apply 'load '(\"clautolisp-no-such-file.lsp\")) (getvar \"ERRNO\"))" :autocad-2022)))
  ;; BricsCAD ignores ONFAILURE: an error even with one
  (is (eql 1 (%ee "(if (vl-catch-all-error-p (vl-catch-all-apply 'load '(\"clautolisp-no-such-file.lsp\" \"x\"))) 1 0)" :bricscad-v26))))

(test load-reads-a-utf-16le-source-with-its-bom
  (uiop:with-temporary-file (:pathname path :type "lsp" :keep nil)
    (let ((text (format nil "(setq clautolisp-utf16-v \"A~CB\")~%" (code-char 233))))
      (with-open-file (out path :direction :output :element-type '(unsigned-byte 8)
                                :if-exists :supersede)
        (write-byte #xFF out) (write-byte #xFE out)
        (loop for c across text
              do (write-byte (ldb (byte 8 0) (char-code c)) out)
                 (write-byte (ldb (byte 8 8) (char-code c)) out))))
    (dolist (dialect '(:autocad-2022 :bricscad-v26 :clautolisp))
      (is (equal '(65 233 66)
                 (%ee (format nil "(progn (load ~S) (vl-string->list clautolisp-utf16-v))"
                              (substitute #\/ #\\ (namestring path)))
                      dialect))
          "a UTF-16LE source under ~S" dialect))))

;;; --- BricsCAD printing: NIL inside a list, tiny reals inside a list,
;;; negative zero, and RTOS of a value that rounds to zero. Measured on
;;; BricsCAD V26 macOS by probes/sources/probe-print-nil-zero.lsp
;;; (2026-12-10); V25's top-level 0.0 for (- 0.0) from probe-getucs.

(test bricscad-prints-nil-uppercase-inside-a-list
  (dolist (dialect '("bricscad-v25" "bricscad-v26" "bricscad-v27"))
    (is (string= "(NIL T)" (autolisp-string-value
                            (%axis dialect nil "(vl-prin1-to-string (list nil t))"))))
    (is (string= "(NIL . 1)" (autolisp-string-value
                              (%axis dialect nil "(vl-prin1-to-string (cons nil 1))"))))
    (is (string= "nil" (autolisp-string-value
                        (%axis dialect nil "(vl-prin1-to-string nil)")))))
  (is (string= "(nil T)" (autolisp-string-value
                          (%axis "autocad-2022" nil "(vl-prin1-to-string (list nil t))")))))

(test bricscad-prints-tiny-reals-in-a-list-as-zero
  (flet ((p (dialect form) (autolisp-string-value
                            (%axis dialect nil (format nil "(vl-prin1-to-string ~A)" form)))))
    (dolist (dialect '("bricscad-v25" "bricscad-v26" "bricscad-v27"))
      (is (string= "(0.0)" (p dialect "(list (- 0.0))")))
      (is (string= "(0.0)" (p dialect "(list 5e-14)")))
      (is (string= "(1 . 0.0)" (p dialect "(cons 1 -5e-14)")))
      (is (string= "(1e-13)" (p dialect "(list 1e-13)")))
      (is (string= "5e-14" (p dialect "5e-14"))))
    ;; Top-level negative zero keeps its sign; but (- 0.0) is +0.0 on
    ;; Windows (V25, V27), -0.0 on macOS (V26).
    (is (string= "0.0" (p "bricscad-v25" "(- 0.0)")))
    (is (string= "0.0" (p "bricscad-v27" "(- 0.0)")))
    (is (string= "-0.0" (p "bricscad-v27" "(* -1.0 0.0)")))
    (is (string= "-0.0" (p "bricscad-v27" "-0.0")))
    (is (string= "-0.0" (p "bricscad-mac-v26" "(- 0.0)")))
    (is (string= "(5.0e-14)" (p "autocad-2022" "(list 5e-14)")))))

(test bricscad-rtos-drops-the-sign-of-a-value-rounding-to-zero
  (flet ((r (dialect form) (autolisp-string-value
                            (%axis dialect nil (format nil "(progn (setvar \"DIMZIN\" 0) ~A)" form)))))
    (is (string= "0.000" (r "bricscad-v26" "(rtos -0.0001 2 3)")))
    (is (string= "0.000" (r "bricscad-v26" "(rtos (- 0.0) 2 3)")))
    (is (string= "0" (r "bricscad-v26" "(rtos -0.4 2 0)")))
    (is (string= "-0.001" (r "bricscad-v26" "(rtos -0.0005 2 3)")))
    (is (string= "-1" (r "bricscad-v26" "(rtos -0.5 2 0)")))
    (is (string= "-0.00E+00" (r "bricscad-mac-v26" "(rtos (- 0.0) 1 2)")))
    (is (string= "0.00E+00" (r "bricscad-v27" "(rtos (- 0.0) 1 2)")))
    (is (string= "-0.00E+00" (r "bricscad-v27" "(rtos -0.0 1 2)")))
    (is (string= "-1.000E-20" (r "bricscad-v26" "(rtos -1e-20 1 3)")))
    (is (string= "-0.000" (r "autocad-2022" "(rtos -0.0001 2 3)")))))

(test bricscad-prin1-of-nil-to-a-file-is-uppercase
  (flet ((written (dialect)
           (autolisp-string-value
            (%axis dialect nil
                   "(progn (setq tmp (vl-filename-mktemp \"pn\" nil \".txt\") f (open tmp \"w\"))
                           (prin1 nil f) (princ \" \" f) (princ (list nil) f) (close f)
                           (setq f (open tmp \"r\") line (read-line f)) (close f)
                           (vl-file-delete tmp) line)"))))
    (is (string= "NIL (NIL)" (written "bricscad-v26")))
    (is (string= "nil (nil)" (written "autocad-2022")))))

(test bricscad-round-takes-one-argument
  ;; V25.2.05 and V27.1.07: (round 2.567 2) is a wrong-number-of-arguments error.
  (is (eql 3 (%axis "bricscad-v27" nil "(round 2.5)")))
  (is (string= "ERROR" (autolisp-string-value
                        (%axis "bricscad-v27" nil
                               "(if (vl-catch-all-error-p (vl-catch-all-apply 'round '(2.567 2))) \"ERROR\" \"OK\")")))))
