;;;; Tests for the cadgui driveability guard (driveability.lisp) -- slice D of
;;;; cadgui-action-layer. The guard itself is the fixture: a clean registry is
;;;; GREEN, and each kind of back-door (undocumented, mistyped, a GUI binding to
;;;; an unregistered action, an action no headless test drives) turns it RED.

(in-package #:clautolisp.cadgui.tests)

(in-suite cadgui-suite)

(test cadgui-driveability-guard-is-green-for-the-builtins
  ;; The CHECKED invariant: with only the built-in actions the guard finds NO
  ;; violation -- each is documented, typed, reachable only via invoke-action,
  ;; and driven headless by its sample args. Rebind the registry to a clean copy
  ;; so throwaway actions other tests registered globally do not perturb it.
  (let ((*cadgui-actions* (make-hash-table :test 'eq)))
    (cadgui-register-builtin-actions)
    (is (null (cadgui-run-driveability-check)))))

(test cadgui-driveability-flags-an-undocumented-action
  ;; (a) an action with no docstring -> :no-doc.
  (cadgui-register-action :clal-guard-no-doc :doc "" :params '() :fn (lambda () nil))
  (unwind-protect
       (let ((v (cadgui-driveability-violations)))
         (is (find-if (lambda (x) (and (eq :no-doc (getf x :kind))
                                       (eq :clal-guard-no-doc (getf x :id))))
                      v)))
    (remhash :clal-guard-no-doc *cadgui-actions*)))

(test cadgui-driveability-flags-mistyped-params
  ;; (a) a param that is not a (NAME TYPE DOC) triple -> :bad-params.
  (cadgui-register-action :clal-guard-bad-params :doc "demo"
                          :params '((x))      ; missing TYPE and DOC
                          :fn (lambda (&rest _) (declare (ignore _)) nil))
  (unwind-protect
       (let ((v (cadgui-driveability-violations)))
         (is (find-if (lambda (x) (and (eq :bad-params (getf x :kind))
                                       (eq :clal-guard-bad-params (getf x :id))))
                      v)))
    (remhash :clal-guard-bad-params *cadgui-actions*)))

(test cadgui-driveability-flags-a-gui-back-door
  ;; (b) a GUI binding that dispatches an UNREGISTERED action -> the guard's
  ;; model of a widget that mutates state by a route no action covers.
  (cadgui-register-gui-binding "rogue-widget" :clal-guard-nonexistent)
  (unwind-protect
       (let ((v (cadgui-driveability-violations)))
         (is (find-if (lambda (x) (and (eq :binding-unknown-action (getf x :kind))
                                       (eq :clal-guard-nonexistent (getf x :id))))
                      v)))
    (remhash "rogue-widget" *cadgui-gui-bindings*)))

(test cadgui-driveability-flags-an-untested-action
  ;; (c) a well-formed action that NO headless test drives (no sample args, not
  ;; dispatched) -> :untested. Register one, run the full check (with coverage).
  (cadgui-register-action :clal-guard-untested :doc "demo"
                          :params '((n integer "a number"))
                          :fn (lambda (n) n))
  (unwind-protect
       (let ((v (cadgui-run-driveability-check)))
         (is (find-if (lambda (x) (and (eq :untested (getf x :kind))
                                       (eq :clal-guard-untested (getf x :id))))
                      v)))
    (remhash :clal-guard-untested *cadgui-actions*)))

(test cadgui-driveability-report-counts-and-returns-zero-when-green
  ;; The CI runner's entry point: the report prints the count and returns it;
  ;; 0 is the green exit status.
  (let ((*cadgui-actions* (make-hash-table :test 'eq))
        count)
    (cadgui-register-builtin-actions)
    (let ((text (with-output-to-string (s) (setf count (cadgui-driveability-report s)))))
      (is (search "DRIVEABILITY-VIOLATIONS 0" text))
      (is (= 0 count)))))

(test cadgui-driveability-self-drives-the-workspace-and-dialog-routes
  ;; The extended guard (c-ws / c-dlg): the feedable actions dispatch through the
  ;; MDI workspace route and the dialogs submit through cadgui-submit-dialog,
  ;; headless. A feedable built-in (e.g. :draw-line) is covered by the workspace
  ;; drive, and the built-in :add-circle-dialog by the dialog drive.
  (let ((ws-cov (cadgui-drive-all-actions-through-workspace))
        (dlg-cov (cadgui-drive-all-dialogs)))
    (is (gethash :draw-line ws-cov))
    (is (gethash :eval-command ws-cov))
    (is (gethash :add-circle-dialog dlg-cov))))

(test cadgui-driveability-flags-a-feedable-action-the-workspace-route-cannot-drive
  ;; (c-ws) a FEEDABLE action whose gui-command renderer breaks is reachable by
  ;; the single-session fn (so not :untested) but fails the workspace route ->
  ;; :workspace-untested. Its fn works, so only the workspace check flags it.
  (cadgui-register-action :clal-guard-bad-feed :doc "demo" :params '((x integer "n"))
                          :fn (lambda (x) x)
                          :gui-command (lambda (x) (error "renderer boom ~A" x)))
  (cadgui-register-action-sample-args :clal-guard-bad-feed '(1))
  (unwind-protect
       (let ((v (cadgui-run-driveability-check)))
         (is (find-if (lambda (x) (and (eq :workspace-untested (getf x :kind))
                                       (eq :clal-guard-bad-feed (getf x :id))))
                      v)))
    (remhash :clal-guard-bad-feed *cadgui-actions*)))

(test cadgui-driveability-flags-a-dialog-with-no-headless-submit
  ;; (c-dlg) a registered dialog that NO sample values and no test submit ->
  ;; :dialog-untested.
  (cadgui-register-dialog :clal-guard-no-submit :action :add-circle
                          :fields '((cx real "x") (cy real "y") (r real "r")))
  (unwind-protect
       (let ((v (cadgui-run-driveability-check)))
         (is (find-if (lambda (x) (and (eq :dialog-untested (getf x :kind))
                                       (eq :clal-guard-no-submit (getf x :id))))
                      v)))
    (remhash :clal-guard-no-submit *cadgui-dialogs*)))

;;; --- MENULOAD / CUILOAD -> menu model + action routing (app-shell item 4) ---

(defparameter +cadgui-menu-test-forms+
  '((:band "Draw" (:button "Line" :action "LINE"))
    (:menu-bar (:menu "File" (:item "New" :action "NEW"))))
  "The sample customisation forms cador's MENULOAD parses (band + menu-bar).")

(test cadgui-command-action-resolves-draw-else-eval
  ;; A command the draw/dim action map knows -> that interactive action; any
  ;; other command name -> :eval-command (run on the command text).
  (is (eq :draw-lines (cadgui-command-action "LINE")))
  (is (eq :draw-lines (cadgui-command-action "line")))   ; case-insensitive
  (is (eq :eval-command (cadgui-command-action "NEW")))
  (is (eq :eval-command (cadgui-command-action ""))))

(test cadgui-build-menu-model-walks-bands-and-menu-bars
  ;; The flat ordered model: one entry per band button / menu item, each with its
  ;; path, resolved action and GUI-binding signal.
  (let ((entries (cadgui-build-menu-model +cadgui-menu-test-forms+)))
    (is (= 2 (length entries)))
    (let ((line (first entries)) (new (second entries)))
      (is (eq :band (menu-entry-kind line)))
      (is (equal '("Draw" "Line") (menu-entry-path line)))
      (is (string= "Line" (menu-entry-label line)))
      (is (string= "LINE" (menu-entry-command line)))
      (is (eq :draw-lines (menu-entry-action line)))
      (is (string= "band:Draw>Line" (menu-entry-signal line)))
      (is (eq :menu-bar (menu-entry-kind new)))
      (is (equal '("File" "New") (menu-entry-path new)))
      (is (eq :eval-command (menu-entry-action new)))
      (is (string= "menu:File>New" (menu-entry-signal new))))))

(test cadgui-install-menu-forms-registers-a-binding-per-entry
  ;; Installing stores the model and declares a GUI binding (signal -> action)
  ;; for every entry, so each routes through cadgui-invoke-action. Rebind the
  ;; binding table + model so the global registry is not perturbed.
  (let ((*cadgui-gui-bindings* (make-hash-table :test 'equal))
        (*cadgui-menu-model* nil))
    (let ((entries (cadgui-install-menu-forms +cadgui-menu-test-forms+)))
      (is (= 2 (length entries)))
      (is (eq entries *cadgui-menu-model*))
      (let ((bindings (cadgui-gui-bindings)))
        (is (eql :draw-lines (cdr (assoc "band:Draw>Line" bindings :test #'string=))))
        (is (eql :eval-command (cdr (assoc "menu:File>New" bindings :test #'string=))))))))

(test cadgui-menu-ui-hook-populates-on-menu-loaded-only
  ;; The *cador-command-ui-hook* consumer builds the model on :menu-loaded and
  ;; ignores other events.
  (let ((*cadgui-gui-bindings* (make-hash-table :test 'equal))
        (*cadgui-menu-model* nil))
    (cadgui-menu-ui-hook nil :document-opened :doc1)
    (is (null *cadgui-menu-model*))
    (cadgui-menu-ui-hook nil :menu-loaded +cadgui-menu-test-forms+ "test.mnu")
    (is (= 2 (length *cadgui-menu-model*)))))

(test cadgui-invoke-menu-entry-routes-through-invoke-action
  ;; Dispatching a menu entry goes through cadgui-invoke-action (nothing mutates
  ;; by another route): a stub action records its call and its return reaches the
  ;; caller. Uses a private command->action map + registry so no engine runs.
  (let ((*cadgui-actions* (make-hash-table :test 'eq))
        (*cadgui-command-actions* '(("ZAP" . :clal-menu-test-zap)))
        (hits '()))
    (cadgui-register-action :clal-menu-test-zap :doc "test" :params '()
                            :fn (lambda () (push :zap hits) 42))
    (let ((entries (cadgui-build-menu-model '((:band "T" (:button "Zap" :action "ZAP"))))))
      (is (eq :clal-menu-test-zap (menu-entry-action (first entries))))
      (is (eql 42 (cadgui-invoke-menu-entry (first entries))))
      (is (equal '(:zap) hits)))))

(test cadgui-install-menu-ui-hook-chains-a-prior-hook
  ;; Installing the menu hook over an existing hook runs both (prior first).
  (let ((clautolisp.cador:*cador-command-ui-hook* nil)
        (*cadgui-gui-bindings* (make-hash-table :test 'equal))
        (*cadgui-menu-model* nil)
        (prior-calls '()))
    (setf clautolisp.cador:*cador-command-ui-hook*
          (lambda (host event &rest args)
            (declare (ignore host args))
            (push event prior-calls)))
    (cadgui-install-menu-ui-hook)
    (funcall clautolisp.cador:*cador-command-ui-hook*
             nil :menu-loaded +cadgui-menu-test-forms+ "test.mnu")
    (is (equal '(:menu-loaded) prior-calls))       ; the prior hook still ran
    (is (= 2 (length *cadgui-menu-model*)))))       ; and the menu consumer ran
