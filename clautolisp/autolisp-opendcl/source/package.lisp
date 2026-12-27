(defpackage #:clautolisp.autolisp-opendcl
  (:use #:cl)
  (:import-from #:clautolisp.autolisp-dcl
                #:launch-gui-driver
                #:sexp-wire-error
                #:sexp-wire-error-message
                #:read-sexp-message
                #:write-sexp-message)
  (:import-from #:clautolisp.autolisp-runtime
                #:autolisp-string
                #:make-autolisp-string
                #:autolisp-string-value
                #:autolisp-ename
                #:make-autolisp-ename
                #:autolisp-ename-value
                #:autolisp-true-symbol
                #:intern-autolisp-symbol
                #:set-autolisp-symbol-value
                #:set-autolisp-symbol-function
                #:make-autolisp-subr
                #:call-autolisp-function
                #:resolve-autolisp-function-designator
                #:signal-autolisp-runtime-error
                #:autolisp-runtime-error
                #:autolisp-runtime-error-message
                #:current-evaluation-host
                #:current-evaluation-context
                #:dispatch-autolisp-command
                #:read-runtime-from-string
                #:autolisp-eval-progn
                #:autolisp-current-directory)
  (:import-from #:clautolisp.autolisp-builtins-core
                #:resolve-load-pathname
                #:resolve-open-pathname)
  (:export
   ;; Projects (.odcl files)
   #:read-opendcl-project
   #:parse-opendcl-project
   #:opendcl-property-name
   ;; Diagnostics
   #:opendcl-project-error
   #:opendcl-project-error-code
   #:opendcl-project-error-message
   #:opendcl-project-error-position
   ;; The conversation with a renderer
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
   ;; The dcl-* functions
   #:install-opendcl-functions
   #:*opendcl-renderer-function*
   #:make-opendcl-renderer-function
   #:opendcl-handle-pending-messages
   #:opendcl-wait-for-input
   #:disconnect-renderer))
