(defpackage #:clautolisp.tools.clautolisp
  (:use #:cl)
  (:import-from #:uiop
                #:command-line-arguments
                #:quit)
  (:import-from #:clautolisp.interactor
                #:define-interactor #:define-command
                #:interactor-commands #:interactor-user-commands
                #:dictionary-commands
                #:command-key #:command-words #:command-phrase #:command-docstring
                #:*interactor-stack*
                #:make-input-context #:input-context-stream
                #:*input-wait-function*
                #:comma-command-read #:input-command-p #:find-and-run-command
                #:interactor-prompt #:interactor-reader
                #:interactor-evaluator
                #:make-activation #:activation-state #:*command-activation*
                #:make-interactor
                #:interactor-loop #:interactor-return)
  ;; the *AUTOLISP* REPL interactor + its state now live in the repl library;
  ;; the tool's comma-commands register into it and repl-loop drives it.
  (:import-from #:clautolisp.repl
                #:*autolisp* #:make-repl-state)
  (:import-from #:clautolisp.autolisp-reader
                #:autolisp-dialect
                #:autolisp-dialect-name
                #:find-autolisp-dialect
                #:autolisp-dialect-strict
                #:autolisp-dialect-autocad-2026
                #:autolisp-dialect-bricscad-v26
                #:autolisp-dialect-clautolisp
                #:autolisp-dialect-lax
                #:diagnostic
                #:diagnostic-code
                #:diagnostic-message
                #:diagnostic-severity
                #:diagnostic-span
                #:source-span
                #:source-span-end-column
                #:source-span-end-line
                #:source-span-source-name
                #:source-span-start-column
                #:source-span-start-line)
  (:import-from #:clautolisp.autolisp-runtime
                #:autolisp-eval-progn
                #:run-autolisp-script-line
                #:autolisp-eval-toplevel-progn
                #:autolisp-load-file-in-context
                #:autolisp-runtime-error
                #:autolisp-runtime-error-code
                #:autolisp-runtime-error-message
                #:autolisp-runtime-error-call-stack
                #:autolisp-termination
                #:autolisp-termination-kind
                #:autolisp-termination-status
                #:autolisp-exit-status
                #:call-with-autolisp-error-handler
                #:derive-reader-options-for-dialect
                #:read-current-source
                #:current-evaluation-dialect
                #:intern-autolisp-symbol
                #:lookup-variable
                #:make-autolisp-string
                #:make-default-runtime-context
                #:read-runtime-from-string
                #:run-autolisp-file
                #:run-autolisp-string
                #:set-runtime-session-host
                #:set-variable
                #:set-default-source-encoding
                #:locale-default-source-encoding
                #:current-evaluation-context
                #:evaluation-context-session
                #:*default-runtime-host*)
  (:import-from #:clautolisp.autolisp-host
                #:host-name
                #:nihil
                #:make-nihil
                #:*nihil*)
  (:import-from #:clautolisp.cador
                #:make-cador
                #:cador
                #:cador-prompt-stream)
  (:import-from #:clautolisp.autolisp-builtins-core
                #:autolisp-value->string
                #:install-core-builtins
                #:set-clal-optimization-levels)
  (:import-from #:clautolisp.autolisp-init-files
                #:*default-clautolisp-stems*
                #:find-init-files
                #:no-init-requested-p)
  (:import-from #:clautolisp.autolisp-cli
                #:validate-debugger-options
                #:effective-user-interface)
  (:export #:main
           #:*version*
           ;; The debugger run machinery, shared with alfe's in-process
           ;; engine (debugger-public-interface-and-on-error.issue: alfe
           ;; shares the debugger options, pjb 2026-10-06).
           #:resolve-debugger-settings
           #:debugger-settings-on-error
           #:debugger-settings-debug-ui
           #:with-debugger-settings
           #:sync-debugger-policy-mirrors
           #:call-with-interrupt-handler
           #:call-with-debug-session
           #:continue-past-action-errors-p
           #:run-actions-continuing-past-errors
           #:run-under-session-debugging
           #:repl-eval-turn
           #:install-interrupt-handler
           #:restore-interrupt-handler
           #:handle-interrupt
           ;; The run's dribble streams and CLAL-DRIBBLE, shared with the
           ;; same engine (alfe-clautolisp-backend-semantic-parity.issue).
           #:call-with-engine-dribble))
