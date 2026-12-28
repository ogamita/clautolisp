(asdf:defsystem "autolisp-validation"
  :description "Inert source validation for AutoLISP (ALV)"
  :license "AGPL-3.0"
  :depends-on ("clautolisp/autolisp-reader" "uiop" "babel")
  :serial t
  :components ((:file "source/package")
               (:file "source/model")
               (:file "source/bindings")
               (:file "source/index")
               (:file "source/flow")
               (:file "source/code-values")
               (:file "source/calls")
               (:file "source/summaries")
               (:file "source/abstract")
               (:file "source/input")
               (:file "source/reader")
               (:file "source/project")
               (:file "source/policy")
               (:file "source/reporting")
               (:file "source/review")
               (:file "source/exceptions")
               (:file "source/structured")
               (:file "source/sarif")
               (:file "source/cli"))
  :in-order-to ((asdf:test-op (asdf:test-op "autolisp-validation/tests"))))

(asdf:defsystem "autolisp-validation/tests"
  :depends-on ("autolisp-validation")
  :components ((:file "tests/phase1-tests") (:file "tests/vendor-tests") (:file "tests/phase2-tests") (:file "tests/phase3-tests"))
  :perform (asdf:test-op (op system)
             (declare (ignore op system))
             (uiop:symbol-call :clautolisp.alv.tests :run-tests)
             (uiop:symbol-call :clautolisp.alv :phase-two-tests)
             (uiop:symbol-call :clautolisp.alv :phase-three-tests)))
