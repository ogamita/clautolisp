;;;; The cadgui host: the GRAPHICAL UI-tree host, the Qt6 peer of cadtui on the
;;;; cador core (cadgui-2-qt6-gui-host.issue). This package is the CL side of the
;;;; cadgui host -- the protocol the embedded-ECL Qt6 shell calls: the display
;;;; list to paint, the view extents, interactive input, and command evaluation.
;;;; The C++ shell owns the window + per-frame paint; CL owns the model, and the
;;;; boundary is crossed only on regen and on input (never per frame).

(defpackage #:clautolisp.cadgui
  (:use #:common-lisp)
  (:export
   ;; Session
   #:cadgui-session
   #:cadgui-session-host
   #:*cadgui-session*
   #:cadgui-start
   #:cadgui-session-or-start
   ;; Scene (slices B/C/F) -- what the shell pulls to paint
   #:cadgui-display-list
   #:cadgui-extents
   ;; Model builders (so a demo / the shell can populate the model via the real
   ;; cador engine; the full AutoLISP command eval is slice E)
   #:cadgui-add-line
   #:cadgui-add-circle
   #:cadgui-entity-count
   #:cadgui-entity-kinds
   #:cadgui-entity-z-values
   #:cadgui-entity-hatch-patterns
   #:cadgui-regen-serial
   #:cadgui-selection
   #:cadgui-selection-geometry
   #:cadgui-grip-points
   #:cadgui-dynamic-grip-points
   #:cadgui-dynamic-discrete-grips
   #:cadgui-preview
   #:cadgui-hover-infer
   #:cadgui-doc-hover-infer
   #:cadgui-infer-dim-type
   #:cadgui-doc-infer-dim-type
   ;; System-variable write side (the sysvar-set surface; get-state already
   ;; reports them via cadgui-workspace-sysvars).
   #:cadgui-get-sysvar
   #:cadgui-set-sysvar
   ;; Interactive input bridge (slice D) -- a GUI-backed cador prompt stream so
   ;; getpoint/entsel/ssget drive from the canvas. The shell sets the hook to its
   ;; nested-event-loop await; it returns the next input line (e.g. a point "x,y").
   #:cadgui-input-stream
   #:*cadgui-input-hook*
   #:*cadgui-pending-input*
   #:cadgui-point-line
   #:cadgui-install-input
   ;; Command evaluation (slice E)
   #:cadgui-eval-command
   #:cadgui-eval-command*
   ;; Command-line input translation (cadgui-interactive-ux-pass1 A1)
   #:cadgui-translate-input-line
   #:cadgui-report-unknown-command
   #:*cadgui-command-actions*
   ;; Command-line REPL transcript (cadgui-interactive-ux-pass1 A3)
   #:*cadgui-console-hook*
   #:cadgui-console-emit
   #:cadgui-result-string
   #:cadgui-repl-transcript
   #:cadgui-run-command-line
   ;; Action layer (cadgui-action-layer slice 1) -- one registry + dispatch +
   ;; introspection; the surface the GUI, CLI, scripts and an AI driver share.
   #:*cadgui-actions*
   #:cadgui-register-action
   #:cadgui-register-builtin-actions
   #:cadgui-invoke-action
   #:cadgui-list-actions
   #:cadgui-describe-action
   #:cadgui-unknown-action
   #:cadgui-unknown-action-id
   #:cadgui-action-not-feedable
   #:cadgui-action-not-feedable-id
   ;; Dialogs (design point 1): typed parameter forms that submit one action.
   #:*cadgui-dialogs*
   #:cadgui-register-dialog
   #:cadgui-register-builtin-dialogs
   #:cadgui-list-dialogs
   #:cadgui-describe-dialog
   #:cadgui-submit-dialog
   #:cadgui-unknown-dialog
   #:cadgui-unknown-dialog-id
   ;; Driveability guard (slice D): the CHECKED invariant that every action is
   ;; registered + reachable only via invoke-action + headlessly driven.
   #:*cadgui-gui-bindings*
   #:cadgui-register-gui-binding
   #:cadgui-gui-bindings
   #:cadgui-register-action-sample-args
   #:*cadgui-dialog-sample-values*
   #:cadgui-register-dialog-sample-values
   #:cadgui-register-builtin-driveability
   #:cadgui-drive-all-actions
   #:cadgui-drive-all-actions-through-workspace
   #:cadgui-drive-all-dialogs
   #:cadgui-driveability-violations
   #:cadgui-run-driveability-check
   #:cadgui-driveability-report
   #:*cadgui-action-coverage*
   ;; MENULOAD / CUILOAD -> menu model + action routing (app-shell item 4):
   ;; the :menu-bar / :band customisation forms become a menu model whose every
   ;; entry routes through cadgui-invoke-action.
   #:cadgui-menu-entry
   #:cadgui-menu-entry-p
   #:menu-entry-kind
   #:menu-entry-path
   #:menu-entry-label
   #:menu-entry-command
   #:menu-entry-action
   #:menu-entry-signal
   #:*cadgui-menu-model*
   #:cadgui-command-action
   #:cadgui-build-menu-model
   #:cadgui-install-menu-forms
   #:cadgui-invoke-menu-entry
   #:cadgui-menu-ui-hook
   #:cadgui-install-menu-ui-hook
   ;; Record / replay (slice E): a session as a transcript of invoke-action calls.
   #:*cadgui-transcript*
   #:cadgui-recording-transcript
   #:cadgui-replay-transcript
   #:cadgui-transcript-actions
   ;; Multi-document workspace (cooperative-scheduler integration slice 1) --
   ;; N documents interleaving through the single-runner scheduler, each with
   ;; its own cador host + input channel.
   #:cadgui-make-workspace
   #:cadgui-workspace-docs
   #:cadgui-workspace-scheduler
   #:cadgui-open-document
   #:cadgui-doc-key
   #:cadgui-doc-host
   #:cadgui-doc-supply
   #:cadgui-doc-supply-point
   #:cadgui-workspace-start
   #:cadgui-workspace-serve
   #:cadgui-workspace-run
   #:cadgui-doc-feed
   #:cadgui-doc-feed-point
   #:cadgui-doc-set-pick-tolerance
   #:cadgui-workspace-invoke-action
   #:cadgui-workspace-submit-dialog
   #:cadgui-workspace-launch
   #:cadgui-workspace-drive-step
   #:cadgui-document-run-command
   #:cadgui-document-command-loop
   #:cadgui-doc-display-list
   #:cadgui-doc-extents
   #:cadgui-doc-selection-geometry
   #:cadgui-doc-grip-points
   #:cadgui-doc-grip-at-point
   #:cadgui-doc-pick-at-point
   #:cadgui-doc-snap-points
   #:cadgui-doc-dynmode
   #:cadgui-doc-preview
   #:cadgui-workspace-all-finished-p
   #:cadgui-close-document
   #:cadgui-workspace-document-keys
   #:cadgui-workspace-active-document
   #:cadgui-workspace-idle-p
   #:cadgui-document-state
   #:cadgui-workspace-state
   #:cadgui-workspace-events
   #:cadgui-workspace-pending-requests
   #:cadgui-workspace-selection
   #:cadgui-workspace-sysvars
   #:cadgui-workspace-shutdown))
