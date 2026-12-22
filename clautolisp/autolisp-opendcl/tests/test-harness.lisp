(in-package #:clautolisp.autolisp-opendcl.tests)

(def-suite autolisp-opendcl-suite
  :description "Tests for the clautolisp OpenDCL subsystem.")

(in-suite autolisp-opendcl-suite)

(defun run-all-tests ()
  (let ((result (run 'autolisp-opendcl-suite)))
    (fiveam:explain! result)
    (unless (fiveam:results-status result)
      (error "autolisp-opendcl tests failed."))
    result))
