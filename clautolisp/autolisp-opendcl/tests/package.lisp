(defpackage #:clautolisp.autolisp-opendcl.tests
  (:use #:cl)
  (:import-from #:fiveam #:def-suite #:in-suite #:test #:is #:skip #:run)
  (:import-from #:clautolisp.autolisp-opendcl
                #:read-opendcl-project
                #:parse-opendcl-project
                #:opendcl-property-name
                #:opendcl-project-error
                #:opendcl-project-error-code
                #:opendcl-project-error-message
                #:opendcl-project-error-position
                #:*opendcl-protocol-version*
                #:make-wire-channel
                #:wire-send
                #:wire-request
                #:wire-next-message
                #:wire-greet-renderer
                #:project-to-wire
                #:wire-to-project
                #:opendcl-wire-error
                #:opendcl-wire-error-code
                #:install-opendcl-functions
                #:*opendcl-renderer-function*
                #:make-opendcl-renderer-function
                #:opendcl-handle-pending-messages
                #:opendcl-wait-for-input
                #:disconnect-renderer)
  (:export #:autolisp-opendcl-suite
           #:run-all-tests))
