;;;; Tests for the cadgui action layer (actions.lisp). cadgui-action-layer.issue
;;;; slice 1: the registry, uniform dispatch (invoke-action) and introspection
;;;; (list-actions / describe-action). The layer a test drives and an AI driver
;;;; drives are the same layer -- these tests ARE the driveability check for the
;;;; registered actions.

(in-package #:clautolisp.cadgui.tests)

(in-suite cadgui-suite)

(test cadgui-action-registry-lists-the-builtins
  (let ((actions (cadgui-list-actions)))
    (is (member :add-line actions))
    (is (member :add-circle actions))
    (is (member :eval-command actions))
    (is (member :entity-count actions))
    (is (member :selection actions)))
  ;; category filtering
  (is (member :add-line (cadgui-list-actions :draw)))
  (is (not (member :eval-command (cadgui-list-actions :draw)))))

(test cadgui-describe-action-is-structured-self-description
  (let ((d (cadgui-describe-action :add-line)))
    (is (not (null d)))
    (is (eq :add-line (getf d :id)))
    (is (eq :draw (getf d :category)))
    (is (stringp (getf d :doc)))
    (is (plusp (length (getf d :doc))))
    (is (= 6 (length (getf d :params))))        ; x1 y1 x2 y2 layer color
    ;; each param is (NAME TYPE DOC)
    (is (every (lambda (p) (= 3 (length p))) (getf d :params))))
  (is (null (cadgui-describe-action :no-such-action))))

(test cadgui-invoke-action-draws-through-the-single-entry-point
  (let ((*cadgui-session* nil))
    (cadgui-start)
    (is (zerop (cadgui-invoke-action :entity-count)))
    (cadgui-invoke-action :add-line 0 0 10 10 :color 1)
    (cadgui-invoke-action :add-circle 5 5 3)
    (is (= 2 (cadgui-invoke-action :entity-count)))
    ;; the script action runs AutoLISP through the same dispatch
    (cadgui-invoke-action :eval-command
                          "(entmake (list (cons 0 \"LINE\") (cons 10 (list 0.0 0.0 0.0)) (cons 11 (list 1.0 1.0 0.0))))")
    (is (= 3 (cadgui-invoke-action :entity-count)))))

(test cadgui-invoke-unknown-action-signals
  (signals cadgui-unknown-action (cadgui-invoke-action :no-such-action)))

(test cadgui-register-action-replaces-and-dispatches
  (cadgui-register-action :test-echo :category :query
                          :doc "echo" :params '((x t "anything"))
                          :fn (lambda (x) (list :echoed x)))
  (is (equal '(:echoed 42) (cadgui-invoke-action :test-echo 42)))
  (is (member :test-echo (cadgui-list-actions))))

(test cadgui-cador-commands-are-registered-as-actions
  ;; The *cador-commands* adapter: every cador command is a cadgui action in the
  ;; :command category, reachable + introspectable through the single entry point.
  (let ((actions (cadgui-list-actions)))
    (is (member :cmd-line actions))
    (is (member :cmd-circle actions))
    (is (member :cmd-line (cadgui-list-actions :command)))
    ;; a non-command builtin is not miscategorised as :command
    (is (not (member :add-line (cadgui-list-actions :command)))))
  ;; each adapted action is documented + typed -- what the driveability guard (a)
  ;; requires, so adapting the whole table keeps the guard green.
  (let ((d (cadgui-describe-action :cmd-line)))
    (is (plusp (length (getf d :doc))))
    (is (= 1 (length (getf d :params))))
    (is (every (lambda (p) (= 3 (length p))) (getf d :params))))
  ;; invoking a command action through the single entry point actually runs the
  ;; command: (command "LINE" "0,0" "10,0" "") draws one line.
  (cadgui-start)
  (let ((before (cadgui-invoke-action :entity-count)))
    (cadgui-invoke-action :cmd-line "\"0,0\" \"10,0\" \"\"")
    (is (= (1+ before) (cadgui-invoke-action :entity-count)))))

(test cadgui-menu-actions-are-registered-and-bound
  ;; The live shell's menu bar dispatches NAMED, registered actions through the
  ;; single entry point -- no direct-eval back-door. Each menu item is a real
  ;; action (File/New, Draw/Line, Draw/Circle), documented + typed, in the right
  ;; category, and the GUI binding table declares each signal -> that action id.
  (dolist (id '(:new-drawing :draw-line :draw-circle))
    (let ((d (cadgui-describe-action id)))
      (is (not (null d)) "menu action ~S must be registered" id)
      (is (plusp (length (getf d :doc))) "menu action ~S must be documented" id)))
  (is (member :new-drawing (cadgui-list-actions :file)))
  (is (member :draw-line (cadgui-list-actions :draw)))
  (is (member :draw-circle (cadgui-list-actions :draw)))
  ;; the menu bindings resolve to those registered actions (guard check (b)).
  (let ((bindings (cadgui-gui-bindings)))
    (is (eq :new-drawing (cdr (assoc "menu/File/New" bindings :test #'string=))))
    (is (eq :draw-line   (cdr (assoc "menu/Draw/Line" bindings :test #'string=))))
    (is (eq :draw-circle (cdr (assoc "menu/Draw/Circle" bindings :test #'string=)))))
  ;; invoking File/New through the entry point resets to a fresh, empty drawing.
  (cadgui-start)
  (cadgui-invoke-action :add-line 0 0 10 10)
  (is (plusp (cadgui-invoke-action :entity-count)))
  (is (zerop (cadgui-invoke-action :new-drawing)))
  (is (zerop (cadgui-invoke-action :entity-count))))

(test cadgui-ribbon-and-dialog-bindings-resolve
  ;; The ribbon + dialog surfaces are other GUI surfaces over the SAME registered
  ;; actions -- each signal binding names a registered action (guard check (b)).
  (let ((bindings (cadgui-gui-bindings)))
    (is (eq :new-drawing (cdr (assoc "ribbon/File/New" bindings :test #'string=))))
    (is (eq :draw-line   (cdr (assoc "ribbon/Draw/Line" bindings :test #'string=))))
    (is (eq :draw-circle (cdr (assoc "ribbon/Draw/Circle" bindings :test #'string=))))
    (is (eq :add-circle  (cdr (assoc "dialog/add-circle" bindings :test #'string=))))))

(test cadgui-dialog-is-a-typed-form-over-an-action
  ;; A dialog is the GUI-shaped way to supply an action's args: its fields are
  ;; typed (NAME TYPE DOC) triples and it names the action it submits.
  (is (member :add-circle-dialog (cadgui-list-dialogs)))
  (let ((d (cadgui-describe-dialog :add-circle-dialog)))
    (is (not (null d)))
    (is (eq :add-circle-dialog (getf d :id)))
    (is (stringp (getf d :title)))
    (is (eq :add-circle (getf d :action)))
    (is (= 3 (length (getf d :fields))))
    (is (every (lambda (f) (= 3 (length f))) (getf d :fields))))
  (is (null (cadgui-describe-dialog :no-such-dialog))))

(test cadgui-submit-dialog-invokes-the-action-through-the-entry-point
  ;; The OK button's route: cadgui-submit-dialog applies the dialog's action to
  ;; the collected field values through the single entry point. Submitting
  ;; add-circle with (centre radius) draws one circle.
  (let ((*cadgui-session* nil))
    (cadgui-start)
    (is (zerop (cadgui-invoke-action :entity-count)))
    (cadgui-submit-dialog :add-circle-dialog '(5 5 3))
    (is (= 1 (cadgui-invoke-action :entity-count))))
  (signals cadgui-unknown-dialog (cadgui-submit-dialog :no-such-dialog '())))

(test cadgui-set-sysvar-action-sets-a-system-variable
  ;; The sysvar-set surface (design point 1): :set-sysvar WRITES a system variable
  ;; through the one action layer; get-state's read side (cadgui-get-sysvar) sees
  ;; the new value. An integer sysvar (USERI1) straight through the action, and a
  ;; string sysvar (USERS1) through the Set-Sysvar dialog -- which submits the same
  ;; :set-sysvar action through cadgui-invoke-action.
  (let ((*cadgui-session* nil))
    (cadgui-start)
    (cadgui-invoke-action :set-sysvar "USERI1" 42)
    (is (= 42 (cadgui-get-sysvar "USERI1")))
    (cadgui-submit-dialog :set-sysvar-dialog '("USERS1" "cadgui"))
    (is (string= "cadgui" (cadgui-get-sysvar "USERS1")))))

(test cadgui-move-action-translates-the-selected-entity
  ;; The first EDITING action: MOVE opens the SELECTION surface. (command "MOVE"
  ;; (entsel) "" (getpoint) (getpoint)) picks the entity under the first scripted
  ;; click, ends the selection, then reads a base point and a destination and
  ;; translates the entity by their displacement -- all through the one action
  ;; layer, driven by scripted canvas clicks (the slice-D input bridge).
  (let ((*cadgui-session* nil))
    (cadgui-start)
    (cadgui-add-line 0 0 10 0)                       ; a line along y = 0
    (let* ((clicks (list (cadgui-point-line 5 0)     ; entsel: pick the line
                         (cadgui-point-line 0 0)     ; base point
                         (cadgui-point-line 20 20))) ; destination -> move by (20,20)
           (*cadgui-input-hook* (lambda () (pop clicks))))
      (cadgui-invoke-action :move))
    ;; the line moved: (0,0)-(10,0) + (20,20) = (20,20)-(30,20)
    (is (equal '(20d0 20d0 30d0 20d0)
               (sixth (first (cadgui-display-list)))))))

(test cadgui-erase-action-deletes-the-selected-entity
  ;; ERASE: entsel picks the entity under the scripted click and deletes it --
  ;; (command "ERASE" (entsel) ""). One interactive read (the pick).
  (let ((*cadgui-session* nil))
    (cadgui-start)
    (cadgui-add-line 0 0 10 0)
    (is (= 1 (length (cadgui-display-list))))
    (let* ((clicks (list (cadgui-point-line 5 0)))   ; entsel: pick the line
           (*cadgui-input-hook* (lambda () (pop clicks))))
      (cadgui-invoke-action :erase))
    (is (zerop (length (cadgui-display-list))))))     ; gone

(test cadgui-copy-action-clones-the-selected-entity
  ;; COPY is MOVE that clones: entsel picks the entity, then base + destination
  ;; place a COPY displaced by their difference, leaving the original.
  (let ((*cadgui-session* nil))
    (cadgui-start)
    (cadgui-add-line 0 0 10 0)                         ; original along y = 0
    (let* ((clicks (list (cadgui-point-line 5 0)       ; entsel: pick the line
                         (cadgui-point-line 0 0)       ; base point
                         (cadgui-point-line 20 20)))   ; destination -> copy by (20,20)
           (*cadgui-input-hook* (lambda () (pop clicks))))
      (cadgui-invoke-action :copy))
    ;; two entities now: the original and the displaced copy
    (let ((pts (mapcar #'sixth (cadgui-display-list))))
      (is (= 2 (length pts)))
      (is (member '(0d0 0d0 10d0 0d0) pts :test #'equal))      ; original kept
      (is (member '(20d0 20d0 30d0 20d0) pts :test #'equal))))) ; copy displaced

(test cadgui-rotate-action-turns-the-selected-entity
  ;; ROTATE: entsel picks the entity, then a base point and an angle in decimal
  ;; DEGREES (getreal) turn it about the base. Rotating (0,0)-(10,0) by 90 degrees
  ;; about (0,0) gives (0,0)-(0,10). Trig is inexact (cos 90 ~ 6e-17), so compare
  ;; the four coordinates with a tolerance.
  (let ((*cadgui-session* nil))
    (cadgui-start)
    (cadgui-add-line 0 0 10 0)
    (let* ((clicks (list (cadgui-point-line 5 0)     ; entsel: pick the line
                         (cadgui-point-line 0 0)     ; base point
                         "90"))                      ; angle: 90 degrees
           (*cadgui-input-hook* (lambda () (pop clicks))))
      (cadgui-invoke-action :rotate))
    (let ((pts (sixth (first (cadgui-display-list)))))
      (is (= 4 (length pts)))
      (loop for got in pts
            for want in '(0d0 0d0 0d0 10d0)
            do (is (< (abs (- got want)) 1d-6))))))

(test cadgui-scale-action-scales-the-selected-entity
  ;; SCALE: entsel picks the entity, then a base point and a scale FACTOR (getreal)
  ;; scale it about the base. Scaling (0,0)-(10,0) by 2 about (0,0) gives
  ;; (0,0)-(20,0) -- exact.
  (let ((*cadgui-session* nil))
    (cadgui-start)
    (cadgui-add-line 0 0 10 0)
    (let* ((clicks (list (cadgui-point-line 5 0)     ; entsel: pick the line
                         (cadgui-point-line 0 0)     ; base point
                         "2"))                       ; scale factor
           (*cadgui-input-hook* (lambda () (pop clicks))))
      (cadgui-invoke-action :scale))
    (is (equal '(0d0 0d0 20d0 0d0)
               (sixth (first (cadgui-display-list)))))))

(test cadgui-mirror-action-reflects-the-selected-entity
  ;; MIRROR: entsel picks the entity, then the two points of the mirror line place
  ;; a reflected clone, keeping the original (the fixed _N answer). Mirroring the
  ;; line (1,0)-(1,5) across the Y axis (points (0,0),(0,1)) gives (-1,0)-(-1,5) --
  ;; exact. Two entities result: the original and the reflection.
  (let ((*cadgui-session* nil))
    (cadgui-start)
    (cadgui-add-line 1 0 1 5)                          ; a line at x = 1
    (let* ((clicks (list (cadgui-point-line 1 2)       ; entsel: pick the line
                         (cadgui-point-line 0 0)       ; mirror-line point 1
                         (cadgui-point-line 0 1)))     ; mirror-line point 2 (Y axis)
           (*cadgui-input-hook* (lambda () (pop clicks))))
      (cadgui-invoke-action :mirror))
    (let ((pts (mapcar #'sixth (cadgui-display-list))))
      (is (= 2 (length pts)))
      (is (member '(1d0 0d0 1d0 5d0) pts :test #'equal))        ; original kept
      (is (member '(-1d0 0d0 -1d0 5d0) pts :test #'equal)))))   ; reflection
