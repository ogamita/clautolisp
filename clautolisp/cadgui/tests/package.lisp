(defpackage #:clautolisp.cadgui.tests
  (:use #:cl)
  ;; A couple of tests use a local function named STEP (the single-step of a
  ;; driven command loop). CL:STEP is the debugger stepper, unused here, so
  ;; shadow it and keep the natural name rather than spell it STEP! -- SBCL
  ;; otherwise rejects binding it as a COMMON-LISP package-lock violation.
  (:shadow #:step)
  (:import-from #:fiveam
                #:def-suite #:in-suite #:test #:is #:signals #:skip #:run #:explain! #:results-status)
  (:import-from #:clautolisp.cadgui
                #:cadgui-start #:cadgui-session-host #:*cadgui-session*
                #:cadgui-display-list #:cadgui-extents #:cadgui-entity-count
                #:cadgui-entity-kinds #:cadgui-entity-z-values #:cadgui-entity-hatch-patterns
                #:cadgui-regen-serial #:cadgui-selection #:cadgui-selection-geometry
                #:cadgui-grip-points #:cadgui-dynamic-grip-points
                #:cadgui-dynamic-discrete-grips #:cadgui-preview
                #:cadgui-get-sysvar #:cadgui-set-sysvar
                #:cadgui-invoke-action #:cadgui-list-actions #:cadgui-describe-action
                #:cadgui-unknown-action #:cadgui-register-action #:*cadgui-actions*
                #:cadgui-register-builtin-actions
                #:cadgui-register-gui-binding #:*cadgui-gui-bindings*
                #:cadgui-gui-bindings #:cadgui-register-action-sample-args
                #:cadgui-drive-all-actions #:cadgui-driveability-violations
                #:cadgui-run-driveability-check #:cadgui-driveability-report
                #:cadgui-recording-transcript #:cadgui-replay-transcript
                #:cadgui-transcript-actions
                #:cadgui-register-dialog #:cadgui-list-dialogs #:cadgui-describe-dialog
                #:cadgui-submit-dialog #:cadgui-unknown-dialog #:*cadgui-dialogs*
                #:cadgui-drive-all-actions-through-workspace #:cadgui-drive-all-dialogs
                #:cadgui-make-workspace #:cadgui-workspace-docs #:cadgui-open-document
                #:cadgui-doc-supply-point #:cadgui-doc-host #:cadgui-workspace-start
                #:cadgui-workspace-serve #:cadgui-workspace-run #:cadgui-workspace-shutdown
                #:cadgui-doc-feed #:cadgui-doc-feed-point #:cadgui-workspace-launch
                #:cadgui-workspace-invoke-action #:cadgui-workspace-submit-dialog
                #:cadgui-action-not-feedable
                #:cadgui-workspace-drive-step #:cadgui-document-command-loop
                #:cadgui-document-run-command
                #:cadgui-doc-display-list #:cadgui-workspace-all-finished-p
                #:cadgui-doc-selection-geometry #:cadgui-doc-grip-points
                #:cadgui-doc-preview
                #:cadgui-close-document #:cadgui-workspace-document-keys
                #:cadgui-workspace-active-document #:cadgui-workspace-state
                #:cadgui-document-state
                #:cadgui-workspace-events #:cadgui-workspace-pending-requests
                #:cadgui-add-line #:cadgui-add-circle
                #:cadgui-input-stream #:*cadgui-input-hook* #:*cadgui-pending-input*
                #:cadgui-point-line #:cadgui-install-input
                #:cadgui-eval-command #:cadgui-eval-command*
                #:cadgui-translate-input-line #:cadgui-report-unknown-command
                #:*cadgui-command-actions*
                #:cadgui-command-action #:cadgui-build-menu-model
                #:cadgui-install-menu-forms #:cadgui-invoke-menu-entry
                #:cadgui-menu-ui-hook #:cadgui-install-menu-ui-hook
                #:*cadgui-menu-model*
                #:menu-entry-kind #:menu-entry-path #:menu-entry-label
                #:menu-entry-command #:menu-entry-action #:menu-entry-signal
                #:*cadgui-console-hook* #:cadgui-console-emit #:cadgui-result-string
                #:cadgui-repl-transcript #:cadgui-run-command-line)
  (:import-from #:clautolisp.autolisp-host
                #:host-getpoint #:host-entsel #:host-nentselp)
  (:export #:run-all-tests #:cadgui-suite))

(in-package #:clautolisp.cadgui.tests)

(def-suite cadgui-suite :description "The cadgui host CL protocol.")

(defun run-all-tests ()
  (let ((results (let ((*random-state* (make-random-state t))) (run 'cadgui-suite))))
    (explain! results)
    (unless (results-status results)
      (error "clautolisp.cadgui tests failed."))))
