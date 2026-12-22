(defpackage #:clautolisp.autolisp-opendcl.tests
  (:use #:cl)
  (:import-from #:fiveam #:def-suite #:in-suite #:test #:is #:run)
  (:import-from #:clautolisp.autolisp-opendcl
                #:read-opendcl-project
                #:parse-opendcl-project
                #:opendcl-property-name
                #:opendcl-project-error
                #:opendcl-project-error-code
                #:opendcl-project-error-message
                #:opendcl-project-error-position)
  (:export #:autolisp-opendcl-suite
           #:run-all-tests))
