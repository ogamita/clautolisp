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

;; The editing actions now open the INTERACTIVE object-selection loop: each
;; gesture is a discriminator line then its payload -- "." + a point picks one
;; entity (a click); "W"/"C" + two corner points window/crossing-select many (a
;; rubber-band box); an empty line ends the selection. These single-pick tests
;; feed the "." discriminator, the pick point, then "" to close the selection,
;; followed by the command's own trailing reads (base/destination, angle, ...).
;; (The pick token is "."; "P"/"PREVIOUS" is now the typed Previous keyword. The
;; Add/Remove/Undo sub-modes and Previous are exercised below.)

(test cadgui-move-action-translates-the-selected-entity
  ;; MOVE: pick one entity ("." + point), end selection (""), then a base point
  ;; and a destination translate it -- all through the one action layer, driven by
  ;; scripted canvas gestures (the slice-D input bridge).
  (let ((*cadgui-session* nil))
    (cadgui-start)
    (cadgui-add-line 0 0 10 0)                       ; a line along y = 0
    (let* ((clicks (list "." (cadgui-point-line 5 0) ""  ; pick the line, end selection
                         (cadgui-point-line 0 0)     ; base point
                         (cadgui-point-line 20 20))) ; destination -> move by (20,20)
           (*cadgui-input-hook* (lambda () (pop clicks))))
      (cadgui-invoke-action :move))
    ;; the line moved: (0,0)-(10,0) + (20,20) = (20,20)-(30,20)
    (is (equal '(20d0 20d0 30d0 20d0)
               (sixth (first (cadgui-display-list)))))))

(test cadgui-erase-action-deletes-the-selected-entity
  ;; ERASE: pick one entity ("." + point), end selection (""); it is deleted.
  (let ((*cadgui-session* nil))
    (cadgui-start)
    (cadgui-add-line 0 0 10 0)
    (is (= 1 (length (cadgui-display-list))))
    (let* ((clicks (list "." (cadgui-point-line 5 0) ""))  ; pick, end selection
           (*cadgui-input-hook* (lambda () (pop clicks))))
      (cadgui-invoke-action :erase))
    (is (zerop (length (cadgui-display-list))))))     ; gone

(test cadgui-copy-action-clones-the-selected-entity
  ;; COPY is MOVE that clones: pick one entity, end selection, then base +
  ;; destination place a COPY displaced by their difference, leaving the original.
  (let ((*cadgui-session* nil))
    (cadgui-start)
    (cadgui-add-line 0 0 10 0)                         ; original along y = 0
    (let* ((clicks (list "." (cadgui-point-line 5 0) ""  ; pick, end selection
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
  ;; ROTATE: pick one entity, end selection, then a base point and an angle in
  ;; decimal DEGREES (getreal) turn it about the base. Rotating (0,0)-(10,0) by 90
  ;; degrees about (0,0) gives (0,0)-(0,10). Trig is inexact (cos 90 ~ 6e-17), so
  ;; compare the four coordinates with a tolerance.
  (let ((*cadgui-session* nil))
    (cadgui-start)
    (cadgui-add-line 0 0 10 0)
    (let* ((clicks (list "." (cadgui-point-line 5 0) ""  ; pick, end selection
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
  ;; SCALE: pick one entity, end selection, then a base point and a scale FACTOR
  ;; (getreal) scale it about the base. Scaling (0,0)-(10,0) by 2 about (0,0) gives
  ;; (0,0)-(20,0) -- exact.
  (let ((*cadgui-session* nil))
    (cadgui-start)
    (cadgui-add-line 0 0 10 0)
    (let* ((clicks (list "." (cadgui-point-line 5 0) ""  ; pick, end selection
                         (cadgui-point-line 0 0)     ; base point
                         "2"))                       ; scale factor
           (*cadgui-input-hook* (lambda () (pop clicks))))
      (cadgui-invoke-action :scale))
    (is (equal '(0d0 0d0 20d0 0d0)
               (sixth (first (cadgui-display-list)))))))

(test cadgui-mirror-action-reflects-the-selected-entity
  ;; MIRROR: pick one entity, end selection, then the two points of the mirror line
  ;; place a reflected clone, keeping the original (the fixed _N answer). Mirroring
  ;; the line (1,0)-(1,5) across the Y axis (points (0,0),(0,1)) gives (-1,0)-(-1,5)
  ;; -- exact. Two entities result: the original and the reflection.
  (let ((*cadgui-session* nil))
    (cadgui-start)
    (cadgui-add-line 1 0 1 5)                          ; a line at x = 1
    (let* ((clicks (list "." (cadgui-point-line 1 2) ""  ; pick, end selection
                         (cadgui-point-line 0 0)       ; mirror-line point 1
                         (cadgui-point-line 0 1)))     ; mirror-line point 2 (Y axis)
           (*cadgui-input-hook* (lambda () (pop clicks))))
      (cadgui-invoke-action :mirror))
    (let ((pts (mapcar #'sixth (cadgui-display-list))))
      (is (= 2 (length pts)))
      (is (member '(1d0 0d0 1d0 5d0) pts :test #'equal))        ; original kept
      (is (member '(-1d0 0d0 -1d0 5d0) pts :test #'equal)))))   ; reflection

;; --- window / crossing BOX selection feeding the edit commands ----------------
;; A rubber-band box is a "W"/"C" discriminator then its two corner points. Window
;; ("W") takes entities WHOLLY inside the rectangle; crossing ("C") also takes any
;; that cross its boundary. The direction of the drag chooses W vs C in the shell;
;; here the gesture is scripted directly.

(test cadgui-erase-window-box-selects-entities-wholly-inside
  ;; Two lines: a short one inside a small box near the origin, and a long diagonal
  ;; that leaves it. A WINDOW box (0,0)-(2,2) takes only the one wholly inside.
  (let ((*cadgui-session* nil))
    (cadgui-start)
    (cadgui-add-line 0 0 1 0)      ; wholly inside the box
    (cadgui-add-line 0 0 10 10)    ; leaves the box
    (is (= 2 (length (cadgui-display-list))))
    (let* ((clicks (list "W" (cadgui-point-line -0.5 -0.5) (cadgui-point-line 2 2) ""))
           (*cadgui-input-hook* (lambda () (pop clicks))))
      (cadgui-invoke-action :erase))
    (let ((pts (mapcar #'sixth (cadgui-display-list))))
      (is (= 1 (length pts)))                               ; only the diagonal left
      (is (member '(0d0 0d0 10d0 10d0) pts :test #'equal)))))

(test cadgui-erase-crossing-box-selects-entities-it-touches
  ;; Same two lines; a CROSSING box (0,0)-(2,2) takes the inside one AND the
  ;; diagonal it crosses -- both erased, leaving an empty scene.
  (let ((*cadgui-session* nil))
    (cadgui-start)
    (cadgui-add-line 0 0 1 0)
    (cadgui-add-line 0 0 10 10)
    (let* ((clicks (list "C" (cadgui-point-line -0.5 -0.5) (cadgui-point-line 2 2) ""))
           (*cadgui-input-hook* (lambda () (pop clicks))))
      (cadgui-invoke-action :erase))
    (is (zerop (length (cadgui-display-list))))))

(test cadgui-move-window-box-translates-every-selected-entity
  ;; A window box selects TWO entities; MOVE then translates both by the same
  ;; displacement -- the selection set carries through the command, not just one
  ;; pick. Two short lines inside (0,0)-(3,3), moved by (10,0).
  (let ((*cadgui-session* nil))
    (cadgui-start)
    (cadgui-add-line 0 0 1 0)      ; both wholly inside the window
    (cadgui-add-line 0 2 1 2)
    (let* ((clicks (list "W" (cadgui-point-line -0.5 -0.5) (cadgui-point-line 3 3) ""
                         (cadgui-point-line 0 0)       ; base point
                         (cadgui-point-line 10 0)))    ; destination -> +X by 10
           (*cadgui-input-hook* (lambda () (pop clicks))))
      (cadgui-invoke-action :move))
    (let ((pts (mapcar #'sixth (cadgui-display-list))))
      (is (= 2 (length pts)))
      (is (member '(10d0 0d0 11d0 0d0) pts :test #'equal))      ; first line moved
      (is (member '(10d0 2d0 11d0 2d0) pts :test #'equal)))))   ; second line moved

;; --- fence / polygon LASSO selection feeding the edit commands ----------------
;; A lasso is a "WP"/"CP"/"F" discriminator then a list of vertex points closed
;; by an empty line (the shell sends it for the terminating Enter). Window-polygon
;; ("WP") takes entities wholly inside the polygon; crossing-polygon ("CP") also
;; those it crosses; fence ("F") those the open polyline passes through. The shell
;; collects the clicked vertices; here the gesture is scripted directly.

(test cadgui-erase-window-polygon-lasso-selects-entities-wholly-inside
  ;; A diamond polygon around the origin; the short line inside it is erased, the
  ;; long diagonal leaving it survives -- WP keeps only what lies wholly inside.
  (let ((*cadgui-session* nil))
    (cadgui-start)
    (cadgui-add-line -1 0 1 0)     ; wholly inside the diamond
    (cadgui-add-line 0 0 10 10)    ; leaves it
    (is (= 2 (length (cadgui-display-list))))
    (let* ((clicks (list "WP"
                         (cadgui-point-line 0 -3) (cadgui-point-line 3 0)
                         (cadgui-point-line 0 3)  (cadgui-point-line -3 0)
                         ""         ; end the polygon vertices (getpoint -> nil)
                         ""))       ; end the selection loop (getstring -> "")
           (*cadgui-input-hook* (lambda () (pop clicks))))
      (cadgui-invoke-action :erase))
    (let ((pts (mapcar #'sixth (cadgui-display-list))))
      (is (= 1 (length pts)))                               ; only the diagonal left
      (is (member '(0d0 0d0 10d0 10d0) pts :test #'equal)))))

(test cadgui-erase-crossing-polygon-lasso-selects-entities-it-touches
  ;; Same two lines; a CP diamond takes the inside line AND the diagonal it
  ;; crosses -- both erased, leaving an empty scene.
  (let ((*cadgui-session* nil))
    (cadgui-start)
    (cadgui-add-line -1 0 1 0)
    (cadgui-add-line 0 0 10 10)
    (let* ((clicks (list "CP"
                         (cadgui-point-line 0 -3) (cadgui-point-line 3 0)
                         (cadgui-point-line 0 3)  (cadgui-point-line -3 0)
                         "" ""))
           (*cadgui-input-hook* (lambda () (pop clicks))))
      (cadgui-invoke-action :erase))
    (is (zerop (length (cadgui-display-list))))))

(test cadgui-erase-fence-lasso-selects-entities-its-line-crosses
  ;; A fence is an OPEN polyline; here a two-point fence from (5,-5) to (5,5)
  ;; (a vertical segment at x=5) crosses the diagonal line but misses the short
  ;; line near the origin -- only the diagonal is erased.
  (let ((*cadgui-session* nil))
    (cadgui-start)
    (cadgui-add-line -1 0 1 0)     ; near the origin, x in -1..1: fence misses it
    (cadgui-add-line 0 0 10 10)    ; crosses x=5 at (5,5): fence hits it
    (let* ((clicks (list "F"
                         (cadgui-point-line 5 -5) (cadgui-point-line 5 5)
                         "" ""))
           (*cadgui-input-hook* (lambda () (pop clicks))))
      (cadgui-invoke-action :erase))
    (let ((pts (mapcar #'sixth (cadgui-display-list))))
      (is (= 1 (length pts)))                               ; the diagonal is gone
      (is (member '(-1d0 0d0 1d0 0d0) pts :test #'equal)))))  ; short line remains

(test cadgui-select-loop-with-no-input-selects-nothing
  ;; END-OF-INPUT safety (the driveability self-drive feeds nothing): the selection
  ;; loop's leading getstring hits EOF, the (AND K ...) guard ends the loop, and
  ;; ERASE runs over an empty set -- nothing erased, no error, no hang.
  (let ((*cadgui-session* nil))
    (cadgui-start)
    (cadgui-add-line 0 0 10 0)
    (let* ((clicks '())                                 ; no input at all
           (*cadgui-input-hook* (lambda () (pop clicks))))
      (cadgui-invoke-action :erase))
    (is (= 1 (length (cadgui-display-list))))))          ; untouched

;; --- Previous keyword and the Add / Remove / Undo working-set sub-modes --------
;; The select loop keeps an add-vs-remove MODE (default add) and an undo stack.
;; Typed keywords: "P"/"PREVIOUS" reselects the previous set (ssget "_P");
;; "A"/"ADD" and "R"/"REMOVE" switch the mode; "U"/"UNDO" reverses the last
;; gesture's net change. The single-pick token is "." (not "P").

(test cadgui-previous-keyword-reselects-the-last-selection-set
  ;; "P"/"PREVIOUS" selects the previous selection set (ssget "_P"). First a MOVE
  ;; whose window selects two lines by a zero displacement (they survive and become
  ;; "previous"); then an ERASE whose selection is the typed PREVIOUS keyword
  ;; deletes exactly those two, leaving the third line that was outside the window.
  (let ((*cadgui-session* nil))
    (cadgui-start)
    (cadgui-add-line 0 0 1 0)        ; inside the window
    (cadgui-add-line 0 2 1 2)        ; inside the window
    (cadgui-add-line 20 20 21 20)    ; outside
    (let* ((clicks (list "W" (cadgui-point-line -0.5 -0.5) (cadgui-point-line 3 3) ""
                         (cadgui-point-line 0 0) (cadgui-point-line 0 0)))
           (*cadgui-input-hook* (lambda () (pop clicks))))
      (cadgui-invoke-action :move))
    (is (= 3 (length (cadgui-display-list))))   ; all survive (moved by zero)
    (let* ((clicks (list "PREVIOUS" ""))
           (*cadgui-input-hook* (lambda () (pop clicks))))
      (cadgui-invoke-action :erase))
    (let ((pts (mapcar #'sixth (cadgui-display-list))))
      (is (= 1 (length pts)))
      (is (member '(20d0 20d0 21d0 20d0) pts :test #'equal)))))  ; only the outsider left

(test cadgui-remove-submode-drops-entities-from-the-selection
  ;; ALL selects everything; "R" switches to REMOVE and a pick takes the middle line
  ;; back OUT of the set; ERASE then deletes the rest, so the removed line survives.
  (let ((*cadgui-session* nil))
    (cadgui-start)
    (cadgui-add-line 0 0 1 0)      ; A
    (cadgui-add-line 0 5 1 5)      ; B -- removed from the set, survives ERASE
    (cadgui-add-line 0 9 1 9)      ; C
    (let* ((clicks (list "ALL" "R" "." (cadgui-point-line 0.5 5) ""))
           (*cadgui-input-hook* (lambda () (pop clicks))))
      (cadgui-invoke-action :erase))
    (let ((pts (mapcar #'sixth (cadgui-display-list))))
      (is (= 1 (length pts)))
      (is (member '(0d0 5d0 1d0 5d0) pts :test #'equal)))))  ; B survived

(test cadgui-undo-submode-reverses-the-last-gesture
  ;; ALL selects three lines; REMOVE + a pick drops one; UNDO puts it back; ERASE
  ;; then clears all three -- an empty scene proves UNDO restored the removed entity.
  (let ((*cadgui-session* nil))
    (cadgui-start)
    (cadgui-add-line 0 0 1 0)
    (cadgui-add-line 0 5 1 5)
    (cadgui-add-line 0 9 1 9)
    (let* ((clicks (list "ALL" "R" "." (cadgui-point-line 0.5 5) "U" ""))
           (*cadgui-input-hook* (lambda () (pop clicks))))
      (cadgui-invoke-action :erase))
    (is (zerop (length (cadgui-display-list))))))   ; UNDO restored the removed line

(test cadgui-add-keyword-resumes-adding-after-remove
  ;; Mode toggles both ways: pick two lines in (default add), "R" + pick line1 out,
  ;; "A" + pick line1 back in; ERASE clears both, so the ADD keyword re-enabled
  ;; adding after the REMOVE.
  (let ((*cadgui-session* nil))
    (cadgui-start)
    (cadgui-add-line 0 0 1 0)      ; line1
    (cadgui-add-line 0 5 1 5)      ; line2
    (let* ((clicks (list "." (cadgui-point-line 0.5 0)       ; add line1
                         "." (cadgui-point-line 0.5 5)       ; add line2
                         "R" "." (cadgui-point-line 0.5 0)   ; remove line1
                         "A" "." (cadgui-point-line 0.5 0)   ; add line1 back
                         ""))
           (*cadgui-input-hook* (lambda () (pop clicks))))
      (cadgui-invoke-action :erase))
    (is (zerop (length (cadgui-display-list))))))   ; both erased

;; --- OFFSET and EXPLODE: two more first-class Modify commands ------------------

(test cadgui-offset-action-places-a-parallel-copy-on-the-picked-side
  ;; OFFSET is not selection-based: a distance (getdist), then one object (entsel)
  ;; and a side point (getpoint). Offsetting the line (0,0)-(10,0) by 5 with a side
  ;; point ABOVE (5,5) places a parallel clone (0,5)-(10,5); the original is kept, so
  ;; two lines result.
  (let ((*cadgui-session* nil))
    (cadgui-start)
    (cadgui-add-line 0 0 10 0)
    (let* ((clicks (list "5"                         ; offset distance (getdist)
                         (cadgui-point-line 5 0)     ; pick the line (entsel)
                         (cadgui-point-line 5 5)     ; side point: above
                         ""))                        ; Enter: end the object loop
           (*cadgui-input-hook* (lambda () (pop clicks))))
      (cadgui-invoke-action :offset))
    (let ((pts (mapcar #'sixth (cadgui-display-list))))
      (is (= 2 (length pts)))
      (is (member '(0d0 0d0 10d0 0d0) pts :test #'equal))      ; original kept
      (is (member '(0d0 5d0 10d0 5d0) pts :test #'equal)))))   ; parallel clone above

(test cadgui-draw-arc-action-draws-an-arc-through-three-points
  ;; ARC in its three-point form: a start, a point ON the arc, and an end draw one ARC.
  ;; (0,0), (1,1), (2,0) circumscribe a circle centred (1,0) r 1; the result is a single
  ;; :arc entity (the display list renders it as a polyline, so its KIND is the tell).
  (let ((*cadgui-session* nil))
    (cadgui-start)
    (is (= 0 (cadgui-invoke-action :entity-count)))
    (let* ((clicks (list (cadgui-point-line 0 0)      ; start point
                         (cadgui-point-line 1 1)      ; a point on the arc
                         (cadgui-point-line 2 0)))    ; end point
           (*cadgui-input-hook* (lambda () (pop clicks))))
      (cadgui-invoke-action :draw-arc))
    (is (= 1 (cadgui-invoke-action :entity-count)))      ; one entity drawn
    (is (equal '(:arc) (cadgui-entity-kinds)))))          ; and it is an ARC

(test cadgui-draw-rectangle-action-draws-a-closed-rectangle
  ;; RECTANG from two opposite corners (0,0) and (4,2) draws one closed, axis-aligned
  ;; 4-vertex LWPOLYLINE. The display item's fifth element is the CLOSED flag.
  (let ((*cadgui-session* nil))
    (cadgui-start)
    (is (= 0 (cadgui-invoke-action :entity-count)))
    (let* ((clicks (list (cadgui-point-line 0 0)      ; first corner
                         (cadgui-point-line 4 2)))    ; opposite corner
           (*cadgui-input-hook* (lambda () (pop clicks))))
      (cadgui-invoke-action :draw-rectangle))
    (is (= 1 (cadgui-invoke-action :entity-count)))      ; one entity drawn
    (is (equal '(:lwpolyline) (cadgui-entity-kinds)))     ; a lightweight polyline
    (is (fifth (first (cadgui-display-list))))))          ; and it is CLOSED

(test cadgui-draw-polygon-action-draws-a-closed-regular-polygon
  ;; POLYGON: 4 sides, centre (0,0), Inscribed, radius 5 -> one closed regular polygon
  ;; (an LWPOLYLINE) with four vertices on the circle of radius 5.
  (let ((*cadgui-session* nil))
    (cadgui-start)
    (is (= 0 (cadgui-invoke-action :entity-count)))
    (let* ((clicks (list "4"                           ; number of sides
                         (cadgui-point-line 0 0)       ; centre
                         "5"))                          ; circumradius (Inscribed)
           (*cadgui-input-hook* (lambda () (pop clicks))))
      (cadgui-invoke-action :draw-polygon))
    (is (= 1 (cadgui-invoke-action :entity-count)))      ; one entity drawn
    (is (equal '(:lwpolyline) (cadgui-entity-kinds)))     ; a lightweight polyline
    (is (fifth (first (cadgui-display-list))))))          ; and it is CLOSED

(test cadgui-draw-ellipse-action-draws-an-ellipse
  ;; ELLIPSE from THREE picks: one axis's endpoints (-5,0) and (5,0), then a third point
  ;; (0,3) whose distance from the axis midpoint (0,0) sets the other semi-axis (3) -> one
  ;; :ellipse entity (major axis along X, half-minor 3). Every input is a canvas pick.
  (let ((*cadgui-session* nil))
    (cadgui-start)
    (is (= 0 (cadgui-invoke-action :entity-count)))
    (let* ((clicks (list (cadgui-point-line -5 0)     ; first axis endpoint
                         (cadgui-point-line 5 0)       ; second axis endpoint
                         (cadgui-point-line 0 3)))     ; other-axis end (a PICK, not "3")
           (*cadgui-input-hook* (lambda () (pop clicks))))
      (cadgui-invoke-action :draw-ellipse))
    (is (= 1 (cadgui-invoke-action :entity-count)))      ; one entity drawn
    (is (equal '(:ellipse) (cadgui-entity-kinds)))))      ; and it is an ELLIPSE

(test cadgui-draw-text-action-draws-a-text-entity
  (progn
  ;; TEXT at (0,0), height 2.5, rotation 0, string "HELLO" -> one :text entity.
  (let ((*cadgui-session* nil))
    (cadgui-start)
    (is (= 0 (cadgui-invoke-action :entity-count)))
    (let* ((clicks (list (cadgui-point-line 0 0)      ; insertion point
                         "2.5"                          ; text height
                         "0"                            ; rotation (degrees)
                         "HELLO"))                      ; the string
           (*cadgui-input-hook* (lambda () (pop clicks))))
      (cadgui-invoke-action :draw-text))
    (is (= 1 (cadgui-invoke-action :entity-count)))      ; one entity drawn
    (is (equal '(:text) (cadgui-entity-kinds))))))         ; and it is a TEXT

(test cadgui-draw-mtext-action-draws-an-mtext-entity
  (progn
  ;; MTEXT: two opposite corners (0,0)-(10,3) then one line of text -> one :mtext entity.
  (let ((*cadgui-session* nil))
    (cadgui-start)
    (is (= 0 (cadgui-invoke-action :entity-count)))
    (let* ((clicks (list (cadgui-point-line 0 0)      ; first corner
                         (cadgui-point-line 10 3)      ; opposite corner (sets width)
                         "HELLO"))                      ; one line of text
           (*cadgui-input-hook* (lambda () (pop clicks))))
      (cadgui-invoke-action :draw-mtext))
    (is (= 1 (cadgui-invoke-action :entity-count)))      ; one entity drawn
    (is (equal '(:mtext) (cadgui-entity-kinds))))))        ; and it is an MTEXT

(test cadgui-draw-point-action-places-a-point
  ;; POINT at (3,4) -> one :point entity (the display list renders it as a single
  ;; coordinate pair).
  (let ((*cadgui-session* nil))
    (cadgui-start)
    (is (= 0 (cadgui-invoke-action :entity-count)))
    (let* ((clicks (list (cadgui-point-line 3 4)))    ; the point location
           (*cadgui-input-hook* (lambda () (pop clicks))))
      (cadgui-invoke-action :draw-point))
    (is (= 1 (cadgui-invoke-action :entity-count)))      ; one entity drawn
    (is (equal '(:point) (cadgui-entity-kinds)))))        ; and it is a POINT

(test cadgui-draw-spline-action-draws-a-spline
  ;; SPLINE through three fit points (0,0),(2,3),(5,1) -> one :spline entity.
  (let ((*cadgui-session* nil))
    (cadgui-start)
    (is (= 0 (cadgui-invoke-action :entity-count)))
    (let* ((clicks (list (cadgui-point-line 0 0)      ; fit point 1
                         (cadgui-point-line 2 3)       ; fit point 2
                         (cadgui-point-line 5 1)))     ; fit point 3
           (*cadgui-input-hook* (lambda () (pop clicks))))
      (cadgui-invoke-action :draw-spline))
    (is (= 1 (cadgui-invoke-action :entity-count)))      ; one entity drawn
    (is (equal '(:spline) (cadgui-entity-kinds)))))       ; and it is a SPLINE

(test cadgui-draw-donut-action-draws-a-donut
  ;; DONUT: inside-diameter segment (0,0)-(2,0) = 2, outside-diameter segment (0,0)-(6,0)
  ;; = 6, one centre (4,4) -> one closed :lwpolyline. Every input is a canvas pick.
  (let ((*cadgui-session* nil))
    (cadgui-start)
    (is (= 0 (cadgui-invoke-action :entity-count)))
    (let* ((clicks (list (cadgui-point-line 0 0) (cadgui-point-line 2 0)  ; inside dia segment
                         (cadgui-point-line 0 0) (cadgui-point-line 6 0)  ; outside dia segment
                         (cadgui-point-line 4 4)))                         ; centre point
           (*cadgui-input-hook* (lambda () (pop clicks))))
      (cadgui-invoke-action :draw-donut))
    (is (= 1 (cadgui-invoke-action :entity-count)))      ; one entity drawn
    (is (equal '(:lwpolyline) (cadgui-entity-kinds)))))   ; and it is an LWPOLYLINE

(test cadgui-draw-polyline-action-draws-one-polyline-through-four-vertices
  ;; PLINE through (0,0),(4,0),(4,3),(0,3) -> one open :lwpolyline (not a line chain).
  (let ((*cadgui-session* nil))
    (cadgui-start)
    (is (= 0 (cadgui-invoke-action :entity-count)))
    (let* ((clicks (list (cadgui-point-line 0 0)       ; vertex 1
                         (cadgui-point-line 4 0)        ; vertex 2
                         (cadgui-point-line 4 3)        ; vertex 3
                         (cadgui-point-line 0 3)))      ; vertex 4
           (*cadgui-input-hook* (lambda () (pop clicks))))
      (cadgui-invoke-action :draw-polyline))
    (is (= 1 (cadgui-invoke-action :entity-count)))      ; a SINGLE entity, not four
    (is (equal '(:lwpolyline) (cadgui-entity-kinds)))))   ; and it is one LWPOLYLINE

(test cadgui-draw-solid-action-draws-a-filled-solid
  ;; SOLID over the four staggered corners (0,0),(4,0),(0,3),(4,3) -> one :solid.
  (let ((*cadgui-session* nil))
    (cadgui-start)
    (is (= 0 (cadgui-invoke-action :entity-count)))
    (let* ((clicks (list (cadgui-point-line 0 0)       ; corner 1
                         (cadgui-point-line 4 0)        ; corner 2
                         (cadgui-point-line 0 3)        ; corner 3
                         (cadgui-point-line 4 3)))      ; corner 4
           (*cadgui-input-hook* (lambda () (pop clicks))))
      (cadgui-invoke-action :draw-solid))
    (is (= 1 (cadgui-invoke-action :entity-count)))      ; one entity drawn
    (is (equal '(:solid) (cadgui-entity-kinds)))))        ; and it is a SOLID

;;; cadgui-interactive-ux-pass1 B2: ELLIPSE / POLYGON / DONUT / SOLID are now
;;; click- and segment-drivable (not typed-number-only), matching BricsCAD. The
;;; fixed-input tests above still pass (a typed number satisfies getdist); these
;;; prove the new pick-driven and unbounded behaviours.

(test cadgui-draw-polygon-radius-is-click-drivable
  ;; sides typed "4", centre (0,0) picked, radius a PICKED vertex (5,0) -> distance 5
  ;; from the centre base -> one closed regular polygon.
  (let ((*cadgui-session* nil))
    (cadgui-start)
    (let* ((clicks (list "4"                           ; number of sides (typed)
                         (cadgui-point-line 0 0)       ; centre (pick)
                         (cadgui-point-line 5 0)))     ; a vertex (PICK, not "5")
           (*cadgui-input-hook* (lambda () (pop clicks))))
      (cadgui-invoke-action :draw-polygon))
    (is (= 1 (cadgui-invoke-action :entity-count)))
    (is (equal '(:lwpolyline) (cadgui-entity-kinds)))
    (is (fifth (first (cadgui-display-list))))))          ; CLOSED

(test cadgui-draw-donut-diameters-as-segments-centres-unbounded
  ;; inside diameter a SEGMENT (0,0)-(2,0) = 2, outside a SEGMENT (0,0)-(6,0) = 6,
  ;; then TWO centre picks -> TWO donuts from the one template (unbounded centres).
  (let ((*cadgui-session* nil))
    (cadgui-start)
    (let* ((clicks (list (cadgui-point-line 0 0) (cadgui-point-line 2 0)  ; inside dia segment
                         (cadgui-point-line 0 0) (cadgui-point-line 6 0)  ; outside dia segment
                         (cadgui-point-line 4 4)                           ; centre 1
                         (cadgui-point-line 12 4)))                        ; centre 2
           (*cadgui-input-hook* (lambda () (pop clicks))))
      (cadgui-invoke-action :draw-donut))
    (is (= 2 (cadgui-invoke-action :entity-count)))      ; TWO donuts, unbounded centres
    (is (equal '(:lwpolyline :lwpolyline) (cadgui-entity-kinds)))))

(test cadgui-draw-solid-triangle-from-three-corners
  ;; Only THREE corners (0,0),(4,0),(2,3) then Enter -> one filled triangular SOLID
  ;; (the old form required exactly four corners).
  (let ((*cadgui-session* nil))
    (cadgui-start)
    (let* ((clicks (list (cadgui-point-line 0 0)       ; corner 1
                         (cadgui-point-line 4 0)        ; corner 2
                         (cadgui-point-line 2 3)))      ; corner 3
           (*cadgui-input-hook* (lambda () (pop clicks))))
      (cadgui-invoke-action :draw-solid))
    (is (= 1 (cadgui-invoke-action :entity-count)))
    (is (equal '(:solid) (cadgui-entity-kinds)))))

(test cadgui-draw-mline-action-draws-one-multiline
  ;; MLINE through (0,0),(5,0),(5,4) -> one :mline entity (parallel line elements).
  (let ((*cadgui-session* nil))
    (cadgui-start)
    (is (= 0 (cadgui-invoke-action :entity-count)))
    (let* ((clicks (list (cadgui-point-line 0 0)       ; vertex 1
                         (cadgui-point-line 5 0)        ; vertex 2
                         (cadgui-point-line 5 4)))      ; vertex 3
           (*cadgui-input-hook* (lambda () (pop clicks))))
      (cadgui-invoke-action :draw-mline))
    (is (= 1 (cadgui-invoke-action :entity-count)))      ; a SINGLE multiline entity
    (is (equal '(:mline) (cadgui-entity-kinds)))))        ; and it is an MLINE

;;; cadgui-interactive-ux-pass1 B2: PLINE/SPLINE/MLINE read an UNBOUNDED vertex
;;; run (loop getpoint until nil = Enter/Escape) and build ONE entity -- no longer
;;; the old fixed point counts. The input hook returning nil when exhausted is the
;;; Enter that ends the run.

(test cadgui-draw-polyline-is-unbounded-one-polyline
  ;; SIX vertices (past the old fixed four) -> still ONE open LWPOLYLINE.
  (let ((*cadgui-session* nil))
    (cadgui-start)
    (let* ((clicks (list (cadgui-point-line 0 0) (cadgui-point-line 4 0)
                         (cadgui-point-line 4 3) (cadgui-point-line 8 3)
                         (cadgui-point-line 8 6) (cadgui-point-line 0 6)))
           (*cadgui-input-hook* (lambda () (pop clicks))))
      (cadgui-invoke-action :draw-polyline))
    (is (= 1 (cadgui-invoke-action :entity-count)))      ; ONE polyline, not six lines
    (is (equal '(:lwpolyline) (cadgui-entity-kinds)))))

(test cadgui-draw-spline-is-unbounded-one-spline
  ;; FIVE fit points (past the old fixed three) -> one SPLINE.
  (let ((*cadgui-session* nil))
    (cadgui-start)
    (let* ((clicks (list (cadgui-point-line 0 0) (cadgui-point-line 2 3)
                         (cadgui-point-line 5 1) (cadgui-point-line 7 4)
                         (cadgui-point-line 9 0)))
           (*cadgui-input-hook* (lambda () (pop clicks))))
      (cadgui-invoke-action :draw-spline))
    (is (= 1 (cadgui-invoke-action :entity-count)))
    (is (equal '(:spline) (cadgui-entity-kinds)))))

(test cadgui-draw-mline-is-unbounded-one-mline
  ;; FIVE vertices (past the old fixed three) -> one MLINE.
  (let ((*cadgui-session* nil))
    (cadgui-start)
    (let* ((clicks (list (cadgui-point-line 0 0) (cadgui-point-line 5 0)
                         (cadgui-point-line 5 4) (cadgui-point-line 10 4)
                         (cadgui-point-line 10 8)))
           (*cadgui-input-hook* (lambda () (pop clicks))))
      (cadgui-invoke-action :draw-mline))
    (is (= 1 (cadgui-invoke-action :entity-count)))
    (is (equal '(:mline) (cadgui-entity-kinds)))))

;;; cadgui-interactive-ux-pass1 B1: while a draw command reads its next point, it
;;; publishes the PENDING element to *cadgui-preview* so the shell can draw a ghost
;;; that follows the cursor. These tests sample (cadgui-preview) from inside the
;;; input hook -- the same live dynamic context the shell's await runs in -- at each
;;; getpoint, and assert the published kind + committed points in call order.

(defun %cadgui-preview-trace (action clicks)
  "Invoke ACTION, feeding CLICKS one per getpoint; at each input-hook call record
(cadgui-preview) BEFORE returning the click. Returns the recorded previews in call
order -- the ghost the shell would show before each pick."
  (let ((trace '()) (remaining clicks))
    (let ((*cadgui-input-hook*
            (lambda () (push (cadgui-preview) trace) (pop remaining))))
      (cadgui-invoke-action action))
    (nreverse trace)))

(test cadgui-draw-lines-publishes-a-segment-preview-per-pick
  ;; The LINE chain: no ghost before the first pick, then a SEGMENT anchored at the
  ;; last committed point before every subsequent pick (rubber-band to the cursor).
  (let ((*cadgui-session* nil))
    (cadgui-start)
    (let ((trace (%cadgui-preview-trace
                  :draw-lines
                  (list (cadgui-point-line 0 0) (cadgui-point-line 5 0)
                        (cadgui-point-line 5 5) ""))))   ; "" ends the chain
      (is (equal (list nil
                       (list :segment (list 0.0d0 0.0d0))
                       (list :segment (list 5.0d0 0.0d0))
                       (list :segment (list 5.0d0 5.0d0)))
                 trace)))))

(test cadgui-draw-circle-publishes-a-circle-preview-anchored-at-the-centre
  ;; CIRCLE: no ghost while reading the centre, then a CIRCLE anchored at the centre
  ;; while reading the radius pick (the shell grows the ghost circle to the cursor).
  (let ((*cadgui-session* nil))
    (cadgui-start)
    (let ((trace (%cadgui-preview-trace
                  :draw-circle
                  (list (cadgui-point-line 2 3) (cadgui-point-line 5 3)))))  ; centre, rim
      (is (equal (list nil (list :circle (list 2.0d0 3.0d0))) trace)))
    (is (equal '(:circle) (cadgui-entity-kinds)))))      ; and it drew the circle

(test cadgui-draw-polyline-publishes-a-growing-polyline-preview
  ;; PLINE: the preview is the committed chain so far; empty (no ghost) before the
  ;; first vertex, then one more committed point each pick.
  (let ((*cadgui-session* nil))
    (cadgui-start)
    (let ((trace (%cadgui-preview-trace
                  :draw-polyline
                  (list (cadgui-point-line 0 0) (cadgui-point-line 4 0)
                        (cadgui-point-line 4 3) ""))))
      (is (equal (list nil
                       (list :polyline (list 0.0d0 0.0d0))
                       (list :polyline (list 0.0d0 0.0d0) (list 4.0d0 0.0d0))
                       (list :polyline (list 0.0d0 0.0d0) (list 4.0d0 0.0d0)
                             (list 4.0d0 3.0d0)))
                 trace)))))

(test cadgui-draw-ellipse-publishes-segment-then-ellipse-preview
  ;; ELLIPSE: a SEGMENT ghost of the first axis while reading its far end, then an
  ;; ELLIPSE ghost on the fixed axis while reading the third (other-axis) point.
  (let ((*cadgui-session* nil))
    (cadgui-start)
    (let ((trace (%cadgui-preview-trace
                  :draw-ellipse
                  (list (cadgui-point-line -5 0) (cadgui-point-line 5 0)
                        (cadgui-point-line 0 3)))))
      (is (equal (list nil
                       (list :segment (list -5.0d0 0.0d0))
                       (list :ellipse (list -5.0d0 0.0d0) (list 5.0d0 0.0d0)))
                 trace)))
    (is (equal '(:ellipse) (cadgui-entity-kinds)))))

(test cadgui-preview-is-nil-when-no-command-is-reading
  ;; With no draw command mid-read, the preview channel is clear -- the shell shows
  ;; no ghost.
  (let ((*cadgui-session* nil))
    (cadgui-start)
    (is (null (cadgui-preview)))))

(test cadgui-hatch-action-fills-a-closed-boundary
  ;; HATCH is selection-based. Draw a CLOSED rectangle (0,0)-(10,10) -- one closed
  ;; LWPOLYLINE -- then pick it (a click on its bottom edge) and hatch: the rectangle
  ;; stays and a HATCH entity is added over it, so the count goes 1 -> 2.
  (let ((*cadgui-session* nil))
    (cadgui-start)
    (is (= 0 (cadgui-invoke-action :entity-count)))
    (let* ((clicks (list (cadgui-point-line 0 0)        ; rectangle corner 1
                         (cadgui-point-line 10 10)))     ; rectangle corner 2
           (*cadgui-input-hook* (lambda () (pop clicks))))
      (cadgui-invoke-action :draw-rectangle))
    (is (= 1 (cadgui-invoke-action :entity-count)))      ; the closed boundary
    (is (equal '(:lwpolyline) (cadgui-entity-kinds)))
    (let* ((clicks (list "." (cadgui-point-line 5 0) "")) ; pick the rectangle, end selection
           (*cadgui-input-hook* (lambda () (pop clicks))))
      (cadgui-invoke-action :hatch))
    ;; rectangle + its hatch -- count MODEL entities via entity-kinds, not the prim-based
    ;; entity-count: a patterned hatch (default ANSI31) renders as many pattern-line
    ;; primitives (cadgui draws SHX / hatch patterns as strokes since 2.5.256), so the
    ;; display-list length is no longer one-per-entity. Same convention as the dimension
    ;; tests below, where a multi-stroke dimension still reports a single :dimension.
    (is (= 2 (length (cadgui-entity-kinds))))            ; two model entities
    (is (member :hatch (cadgui-entity-kinds)))            ; a HATCH entity was added
    (is (member :lwpolyline (cadgui-entity-kinds)))))     ; and the boundary remains

(test cadgui-boundary-action-traces-a-polyline-around-a-seed-point
  ;; BOUNDARY is seed-point driven. Draw a closed rectangle (0,0)-(10,10), then a seed
  ;; point inside it (5,5) traces a NEW LWPOLYLINE following that boundary; the source
  ;; rectangle stays, so the count goes 1 -> 2 (two lwpolylines).
  (let ((*cadgui-session* nil))
    (cadgui-start)
    (is (= 0 (cadgui-invoke-action :entity-count)))
    (let* ((clicks (list (cadgui-point-line 0 0)        ; rectangle corner 1
                         (cadgui-point-line 10 10)))     ; rectangle corner 2
           (*cadgui-input-hook* (lambda () (pop clicks))))
      (cadgui-invoke-action :draw-rectangle))
    (is (= 1 (cadgui-invoke-action :entity-count)))      ; the source boundary
    (let* ((clicks (list (cadgui-point-line 5 5)))       ; internal seed point
           (*cadgui-input-hook* (lambda () (pop clicks))))
      (cadgui-invoke-action :boundary))
    (is (= 2 (cadgui-invoke-action :entity-count)))      ; source + traced boundary
    (is (equal '(:lwpolyline :lwpolyline) (cadgui-entity-kinds)))))  ; both polylines

(test cadgui-hatchedit-action-restyles-a-hatch-pattern
  ;; Draw a closed rectangle, HATCH it (default pattern ANSI31), then HATCHEDIT the hatch
  ;; to a new pattern. The entity count is unchanged; only the hatch's pattern changes.
  (let ((*cadgui-session* nil))
    (cadgui-start)
    (let* ((clicks (list (cadgui-point-line 0 0) (cadgui-point-line 10 10)))
           (*cadgui-input-hook* (lambda () (pop clicks))))
      (cadgui-invoke-action :draw-rectangle))                ; the closed boundary
    (let* ((clicks (list "." (cadgui-point-line 5 0) ""))    ; pick it and hatch
           (*cadgui-input-hook* (lambda () (pop clicks))))
      (cadgui-invoke-action :hatch))
    ;; rectangle + hatch -- model-entity count (entity-kinds), not the prim-based
    ;; entity-count: a patterned hatch renders as many pattern-line primitives (2.5.256).
    (is (= 2 (length (cadgui-entity-kinds))))                ; two model entities
    (is (member "ANSI31" (cadgui-entity-hatch-patterns) :test #'equal)) ; default pattern
    ;; restyle: pick the hatch (newest at (5,0)), _P, pattern ANSI37, scale 2, angle 45
    (let* ((clicks (list (cadgui-point-line 5 0) "ANSI37" "2" "45"))
           (*cadgui-input-hook* (lambda () (pop clicks))))
      (cadgui-invoke-action :hatchedit))
    (is (= 2 (length (cadgui-entity-kinds))))                ; count unchanged (edit in place)
    (is (member "ANSI37" (cadgui-entity-hatch-patterns) :test #'equal))   ; new pattern set
    (is (not (member "ANSI31" (cadgui-entity-hatch-patterns) :test #'equal))))) ; old gone

;;; --- the dimension + leader annotate actions --------------------------------
;;; Each drives its cador DIM*/LEADER command through the single entry point with
;;; interactive getpoint/entsel/getstring input, so the whole GUI->action->command
;;; path is exercised. cadgui-entity-kinds is entity-based (one entry per entity),
;;; so a dimension that renders as many strokes still reports a single :dimension.
;;; (The driveability guard separately self-drives every one of these actions at
;;; EOF and checks all four GUI-namespace bindings resolve.)

(test cadgui-dim-linear-action-creates-a-dimension
  ;; DIMLINEAR (0,0)-(10,0), dimension line at (5,3): one associative :dimension.
  (let ((*cadgui-session* nil))
    (cadgui-start)
    (let* ((clicks (list (cadgui-point-line 0 0) (cadgui-point-line 10 0)
                         (cadgui-point-line 5 3)))
           (*cadgui-input-hook* (lambda () (pop clicks))))
      (cadgui-invoke-action :dim-linear))
    (is (equal '(:dimension) (cadgui-entity-kinds)))
    (is (plusp (cadgui-invoke-action :entity-count)))))  ; renders as several strokes

(test cadgui-dim-aligned-action-creates-a-dimension
  (let ((*cadgui-session* nil))
    (cadgui-start)
    (let* ((clicks (list (cadgui-point-line 0 0) (cadgui-point-line 3 4)
                         (cadgui-point-line 4 -3)))
           (*cadgui-input-hook* (lambda () (pop clicks))))
      (cadgui-invoke-action :dim-aligned))
    (is (equal '(:dimension) (cadgui-entity-kinds)))))

(test cadgui-dim-angular-action-creates-a-dimension
  (progn
  ;; DIMANGULAR vertex (0,0), rays to (1,0) and (0,1), arc through (1,1).
  (let ((*cadgui-session* nil))
    (cadgui-start)
    (let* ((clicks (list (cadgui-point-line 0 0) (cadgui-point-line 1 0)
                         (cadgui-point-line 0 1) (cadgui-point-line 1 1)))
           (*cadgui-input-hook* (lambda () (pop clicks))))
      (cadgui-invoke-action :dim-angular))
    (is (equal '(:dimension) (cadgui-entity-kinds))))))

(test cadgui-dim-ordinate-action-creates-a-dimension
  ;; DIMORDINATE feature (3,4), leader straight up to (3,9): one ordinate dimension.
  (let ((*cadgui-session* nil))
    (cadgui-start)
    (let* ((clicks (list (cadgui-point-line 3 4) (cadgui-point-line 3 9)))
           (*cadgui-input-hook* (lambda () (pop clicks))))
      (cadgui-invoke-action :dim-ordinate))
    (is (equal '(:dimension) (cadgui-entity-kinds)))))

(test cadgui-dim-radius-action-dimensions-a-circle
  ;; A circle centre (0,0) r 5, then DIMRADIUS picks it (entsel at (5,0)) and the
  ;; text at (10,0): the circle stays and a radius :dimension is added.
  (let ((*cadgui-session* nil))
    (cadgui-start)
    (cadgui-invoke-action :eval-command "(command \"CIRCLE\" \"0,0\" \"5\")")
    (is (equal '(:circle) (cadgui-entity-kinds)))
    (let* ((clicks (list (cadgui-point-line 5 0) (cadgui-point-line 10 0)))
           (*cadgui-input-hook* (lambda () (pop clicks))))
      (cadgui-invoke-action :dim-radius))
    (is (equal '(:circle :dimension) (cadgui-entity-kinds)))))

(test cadgui-dim-diameter-action-dimensions-a-circle
  (let ((*cadgui-session* nil))
    (cadgui-start)
    (cadgui-invoke-action :eval-command "(command \"CIRCLE\" \"0,0\" \"5\")")
    (let* ((clicks (list (cadgui-point-line 5 0) (cadgui-point-line 10 0)))
           (*cadgui-input-hook* (lambda () (pop clicks))))
      (cadgui-invoke-action :dim-diameter))
    (is (equal '(:circle :dimension) (cadgui-entity-kinds)))))

(test cadgui-dim-center-action-marks-a-circle-centre
  ;; DIMCENTER on a circle draws a center cross (two model-space LINEs), not a
  ;; DIMENSION -- so the kinds become (:circle :line :line).
  (let ((*cadgui-session* nil))
    (cadgui-start)
    (cadgui-invoke-action :eval-command "(command \"CIRCLE\" \"0,0\" \"5\")")
    (let* ((clicks (list (cadgui-point-line 5 0)))
           (*cadgui-input-hook* (lambda () (pop clicks))))
      (cadgui-invoke-action :dim-center))
    (is (equal '(:circle :line :line) (cadgui-entity-kinds)))))

;; The general DIM action (+cadgui-dim-command+) object-inference handoff. These
;; reproduce the shell offscreen self-tests dim / dimoverride / dimjogged through
;; the real command builtin, at the CL level. Regression guard for fix-cadgui-dim-
;; object-inference-handoff: cador's classic word-based DIM does NOT select objects
;; from a raw ename, so the GUI form must dispatch the inferred / overridden type to
;; the matching specific dimension command (DIMLINEAR / DIMALIGNED / DIMRADIUS /
;; DIMDIAMETER / DIMJOGGED) picking at the point, not feed (command "DIM" ename ...).
(test cadgui-dim-action-infers-a-linear-dimension-from-a-line
  ;; LINE (0,0)-(10,0); pick it at (5,0), place the dimension line at (5,5), RETURN.
  ;; The default LINE inference is a linear dimension.
  (let ((*cadgui-session* nil))
    (cadgui-start)
    (cadgui-invoke-action :eval-command "(command \"LINE\" \"0,0\" \"10,0\" \"\")")
    (is (equal '(:line) (cadgui-entity-kinds)))
    (let* ((clicks (list (cadgui-point-line 5 0) (cadgui-point-line 5 5) ""))
           (*cadgui-input-hook* (lambda () (pop clicks))))
      (cadgui-invoke-action :dim))
    (is (equal '(:line :dimension) (cadgui-entity-kinds)))))

(test cadgui-dim-action-aligned-override-on-a-line
  ;; Diagonal LINE (0,0)-(4,3); pick it at the midpoint (2,1.5), type the Aligned
  ;; override, place at (5,5), RETURN. An aligned DIMENSION is built.
  (let ((*cadgui-session* nil))
    (cadgui-start)
    (cadgui-invoke-action :eval-command "(command \"LINE\" \"0,0\" \"4,3\" \"\")")
    (let* ((clicks (list (cadgui-point-line 2 1.5) "Aligned" (cadgui-point-line 5 5) ""))
           (*cadgui-input-hook* (lambda () (pop clicks))))
      (cadgui-invoke-action :dim))
    (is (equal '(:line :dimension) (cadgui-entity-kinds)))))

(test cadgui-dim-action-jogged-override-on-a-circle
  ;; CIRCLE r5; pick it at (5,0), type the Jogged override, then the centre override
  ;; (5,5), the dimension-line location (15,0) and the jog (10,5), RETURN. A jogged
  ;; radial dimension is built, so the scene grows past the one circle.
  (let ((*cadgui-session* nil))
    (cadgui-start)
    (cadgui-invoke-action :eval-command "(command \"CIRCLE\" \"0,0\" \"5\")")
    (let* ((clicks (list (cadgui-point-line 5 0) "Jogged" (cadgui-point-line 5 5)
                         (cadgui-point-line 15 0) (cadgui-point-line 10 5) ""))
           (*cadgui-input-hook* (lambda () (pop clicks))))
      (cadgui-invoke-action :dim))
    (is (= 2 (length (cadgui-entity-kinds))))
    (is (not (equal '(:circle) (cadgui-entity-kinds))))))

(test cadgui-clal-pick-command-selects-then-gripedit-stretches
  ;; The shell's idle pointer path runs (command "CLAL-PICK" "X,Y") to select an
  ;; entity noun-first -- so its grips show -- and (command "CLAL-GRIPEDIT" ...) to
  ;; stretch a grip. This guards both COMMAND registrations end to end, the shell's
  ;; exact path (MdiCanvas::pickFirstAt / applyGripEdit). The function seams are
  ;; covered by cadgui-doc-pick-first-and-grip-hit-test; the CLAL-PICK command
  ;; registration was dropped in the cador reconcile and only the offscreen grip
  ;; self-test caught it (fix-cadgui-selftest-grip-pickfirst).
  (let ((*cadgui-session* nil))
    (cadgui-start)
    (cadgui-invoke-action :eval-command "(command \"LINE\" \"0,0\" \"10,0\" \"\")")
    (is (null (cadgui-grip-points)))                         ; nothing picked yet
    (cadgui-invoke-action :eval-command "(command \"CLAL-PICK\" \"5,0\")")
    (is (= 3 (length (cadgui-grip-points))))                 ; line selected -> 2 vertices + midpoint
    (cadgui-invoke-action :eval-command "(command \"CLAL-GRIPEDIT\" \"10,0\" \"10,5\")")
    (cadgui-invoke-action :eval-command "(command \"CLAL-PICK\" \"5,2.5\")") ; re-pick the moved line
    (is (some (lambda (g) (and (eq (first g) :vertex)
                               (< (abs (- (second g) 10.0d0)) 1d-6)
                               (< (abs (- (third g) 5.0d0)) 1d-6)))
              (cadgui-grip-points)))))                        ; the (10,0) vertex moved to (10,5)

(test cadgui-undo-reverts-a-grip-edit-across-a-pick-first-click
  ;; A pick-first click (CLAL-PICK) changes only the selection, not the drawing,
  ;; so it must NOT sit on the undo stack. Resize a circle (radius 5 -> 8 via
  ;; CLAL-GRIPEDIT), then click to re-select it, then U once: U must undo the
  ;; RESIZE (circle back to radius 5), not the click. Before CLAL-PICK was made
  ;; non-undoable, the click consumed the U and the resize stood
  ;; (deferred-cadgui-undo-selection-noise -- pjb's "_UNDO does nothing").
  (let ((*cadgui-session* nil))
    (cadgui-start)
    (cadgui-invoke-action :eval-command "(command \"CIRCLE\" \"0,0\" \"5\")")
    (cadgui-invoke-action :eval-command "(command \"CLAL-PICK\" \"5,0\")")
    (cadgui-invoke-action :eval-command "(command \"CLAL-GRIPEDIT\" \"5,0\" \"8,0\")")
    (cadgui-invoke-action :eval-command "(command \"CLAL-PICK\" \"8,0\")")   ; re-select the resized circle
    (cadgui-invoke-action :eval-command "(command \"U\")")                    ; undo -- must hit the resize
    (cadgui-invoke-action :eval-command "(command \"CLAL-PICK\" \"5,0\")")    ; the circle is back on radius 5
    (is (some (lambda (g) (and (eq (first g) :radius)
                               (< (abs (- (second g) 5.0d0)) 1d-6)))
              (cadgui-grip-points)))))

(test cadgui-grip-move-drags-a-circle-by-its-centre-grip
  ;; A circle's MOVE grip is its CENTRE, 5 units off the edge. The grip drag
  ;; re-picked the entity at the grab point, and %pick-entity needs the edge, so
  ;; the centre grip found no entity and the circle did not move. CLAL-GRIPEDIT now
  ;; falls back to the document's current pick-first entity, so the centre grip
  ;; translates the whole circle (deferred-cadgui-move-grip-off-geometry -- pjb's
  ;; "circles cannot be moved, dragging their center does nothing").
  (let ((*cadgui-session* nil))
    (cadgui-start)
    (cadgui-invoke-action :eval-command "(command \"CIRCLE\" \"0,0\" \"5\")")
    (cadgui-invoke-action :eval-command "(command \"CLAL-PICK\" \"5,0\")")    ; select via the edge
    (cadgui-invoke-action :eval-command "(command \"CLAL-GRIPEDIT\" \"0,0\" \"3,3\")")  ; drag the centre grip
    (cadgui-invoke-action :eval-command "(command \"CLAL-PICK\" \"8,3\")")    ; the moved circle's edge
    (is (some (lambda (g) (and (eq (first g) :move)
                               (< (abs (- (second g) 3.0d0)) 1d-6)
                               (< (abs (- (third g) 3.0d0)) 1d-6)))
              (cadgui-grip-points)))))                        ; the centre is now (3,3)

(test cadgui-dim-action-makes-an-associative-dimension-that-follows-the-line
  ;; The GUI :dim dimensions the line by OBJECT-SELECT (DIMLINEAR "" <pick>), not
  ;; by its raw endpoint coordinates, so the dimension is ASSOCIATIVE (tied to the
  ;; line) and follows it. Stretch the line's right endpoint 10->15 and the
  ;; measured value re-reads as 15 -- a coordinate-only dimension would stand still
  ;; at 10 (deferred-cadgui-dim-live-rendering: associativity; pjb "moving the line
  ;; doesn't move its DIM").
  (let ((*cadgui-session* nil))
    (cadgui-start)
    (cadgui-invoke-action :eval-command "(command \"LINE\" \"0,0\" \"10,0\" \"\")")
    (let* ((clicks (list (cadgui-point-line 5 0) (cadgui-point-line 5 5) ""))
           (*cadgui-input-hook* (lambda () (pop clicks))))
      (cadgui-invoke-action :dim))                            ; pick the line, place, end
    (is (member :dimension (cadgui-entity-kinds)))
    (let* ((host (cadgui-session-host *cadgui-session*))
           (dim-en (clautolisp.autolisp-host:host-entlast host)))
      ;; stretch the line's right endpoint (10,0) -> (15,0)
      (cadgui-invoke-action :eval-command
        "(command \"STRETCH\" \"_C\" \"9,-2\" \"16,2\" \"\" \"10,0\" \"15,0\")")
      (let ((data (clautolisp.cador::entity-handle-data
                   (clautolisp.cador::cador-find-entity-by-handle
                    host (clautolisp.autolisp-runtime:autolisp-ename-value dim-en)))))
        (is (< (abs (- 15.0d0 (clautolisp.cador::%group data 42))) 1d-6))))))  ; re-measured to 15

(test cadgui-leader-action-creates-a-leader-with-annotation
  (progn
  ;; LEADER (0,0)-(5,2), then the annotation "Note": an MTEXT plus a :leader entity.
  (let ((*cadgui-session* nil))
    (cadgui-start)
    (let* ((clicks (list (cadgui-point-line 0 0) (cadgui-point-line 5 2) "Note"))
           (*cadgui-input-hook* (lambda () (pop clicks))))
      (cadgui-invoke-action :leader))
    (is (member :leader (cadgui-entity-kinds)))
    (is (member :mtext (cadgui-entity-kinds))))))

(test cadgui-qleader-action-creates-a-leader
  (progn
  ;; QLEADER (0,0)-(4,0)-(6,2), then "R5": a :leader with an MTEXT annotation.
  (let ((*cadgui-session* nil))
    (cadgui-start)
    (let* ((clicks (list (cadgui-point-line 0 0) (cadgui-point-line 4 0)
                         (cadgui-point-line 6 2) "R5"))
           (*cadgui-input-hook* (lambda () (pop clicks))))
      (cadgui-invoke-action :qleader))
    (is (member :leader (cadgui-entity-kinds))))))

(test cadgui-mleader-action-creates-a-multileader
  ;; MLEADER arrowhead (0,0), landing (8,5), then the annotation "Note": a single
  ;; :multileader entity (the AcDbMLeader renders as several strokes).
  (let ((*cadgui-session* nil))
    (cadgui-start)
    (let* ((clicks (list (cadgui-point-line 0 0) (cadgui-point-line 8 5) "Note"))
           (*cadgui-input-hook* (lambda () (pop clicks))))
      (cadgui-invoke-action :mleader))
    (is (equal '(:multileader) (cadgui-entity-kinds)))
    (is (plusp (cadgui-invoke-action :entity-count)))))

(test cadgui-annotate-dimension-bindings-resolve-in-all-namespaces
  ;; The 9 dimension/leader actions are bound on both shells (single + MDI) in
  ;; both the menu and ribbon namespaces, and each names a registered :annotate
  ;; action -- guard check (b), stated explicitly for the suite.
  (dolist (id '(:dim-linear :dim-aligned :dim-angular :dim-radius :dim-diameter
                :dim-ordinate :dim-center :leader :qleader :mleader))
    (let ((d (cadgui-describe-action id)))
      (is (not (null d)) "annotate action ~S must be registered" id)
      (is (plusp (length (getf d :doc))) "annotate action ~S must be documented" id)
      (is (member id (cadgui-list-actions :annotate)) "~S must be an :annotate action" id)))
  (let ((bindings (cadgui-gui-bindings)))
    (dolist (ns '("menu" "mdi-menu" "ribbon" "mdi-ribbon"))
      (is (eq :dim-linear (cdr (assoc (format nil "~A/Annotate/Linear" ns)
                                      bindings :test #'string=))))
      (is (eq :leader (cdr (assoc (format nil "~A/Annotate/Leader" ns)
                                  bindings :test #'string=))))
      (is (eq :qleader (cdr (assoc (format nil "~A/Annotate/QLeader" ns)
                                   bindings :test #'string=))))
      (is (eq :mleader (cdr (assoc (format nil "~A/Annotate/MLeader" ns)
                                   bindings :test #'string=)))))))

;; --- grip editing through the action layer ------------------------------------
;; A grip stretch is entsel (pick the entity and, by the pick point, the grip) +
;; getpoint (destination). The grip gesture reuses ordinary picks -- no new canvas
;; machinery -- and routes through the one action layer like every other mutation.

(test cadgui-grip-stretch-action-drags-a-line-endpoint-grip
  (progn
  ;; Pick the endpoint grip at (10,0) of the line (0,0)-(10,0) and drag it to
  ;; (15,5): the endpoint moves, the other end stays -- all through :grip-stretch.
  (let ((*cadgui-session* nil))
    (cadgui-start)
    (cadgui-add-line 0 0 10 0)
    (let* ((clicks (list (cadgui-point-line 10 0)     ; entsel: entity + grip pick
                         (cadgui-point-line 15 5)))   ; getpoint: destination
           (*cadgui-input-hook* (lambda () (pop clicks))))
      (cadgui-invoke-action :grip-stretch))
    (is (equal '(0d0 0d0 15d0 5d0) (sixth (first (cadgui-display-list))))))))

(test cadgui-grip-points-reports-the-selections-grips
  (progn
  ;; The matching introspection: after an entsel picks the line, cadgui-grip-points
  ;; reports its two :VERTEX endpoint grips and one :MOVE midpoint grip.
  (let ((*cadgui-session* nil))
    (cadgui-start)
    (cadgui-add-line 0 0 10 0)
    (let* ((clicks (list (cadgui-point-line 10 0)))
           (*cadgui-input-hook* (lambda () (pop clicks))))
      (cadgui-eval-command "(entsel)"))               ; sets the GUI selection
    (let ((grips (cadgui-grip-points)))
      (is (= 3 (length grips)))
      (is (equal '(:vertex :vertex :move) (mapcar #'first grips)))))))

(test cadgui-grip-points-reports-polyline-vertex-and-edge-grips
  (progn
  ;; cadgui-interactive-ux-pass1 B3b: an open 3-vertex LWPOLYLINE shows a :VERTEX
  ;; grip (a square) on each vertex and an :EDGE grip (a triangle) at each segment
  ;; midpoint.
  (let ((*cadgui-session* nil))
    (cadgui-start)
    (cadgui-invoke-action :eval-command "(command \"PLINE\" \"0,0\" \"4,0\" \"4,3\" \"\")")
    (let* ((clicks (list (cadgui-point-line 2 0)))     ; pick on the first span
           (*cadgui-input-hook* (lambda () (pop clicks))))
      (cadgui-eval-command "(entsel)"))
    (let ((grips (cadgui-grip-points)))
      (is (equal '(:vertex :vertex :vertex :edge :edge) (mapcar #'first grips)))
      (is (equal '(2.0d0 0.0d0) (rest (fourth grips))))   ; midpoint of (0,0)-(4,0)
      (is (equal '(4.0d0 1.5d0) (rest (fifth grips))))))))  ; midpoint of (4,0)-(4,3)

(test cadgui-grip-stretch-drags-a-polyline-edge-grip
  (progn
  ;; B3b: dragging an :EDGE grip translates BOTH incident vertices (the whole
  ;; segment moves). Polyline (0,0)-(10,0)-(10,10): drag the (0,0)-(10,0) edge grip
  ;; at its midpoint (5,0) to (5,-4) -> the first two vertices drop by 4; (10,10)
  ;; stays.
  (let ((*cadgui-session* nil))
    (cadgui-start)
    (cadgui-invoke-action :eval-command "(command \"PLINE\" \"0,0\" \"10,0\" \"10,10\" \"\")")
    (let* ((clicks (list (cadgui-point-line 5 0)       ; entsel: entity + edge grip
                         (cadgui-point-line 5 -4)))    ; getpoint: destination
           (*cadgui-input-hook* (lambda () (pop clicks))))
      (cadgui-invoke-action :grip-stretch))
    (is (equal '(0d0 -4d0 10d0 -4d0 10d0 10d0)
               (sixth (first (cadgui-display-list))))))))

(test cadgui-grip-stretch-binding-resolves-in-all-namespaces
  ;; :grip-stretch is a registered, documented :modify action bound under Modify
  ;; in both shells' menu and ribbon namespaces -- guard check (b).
  (let ((d (cadgui-describe-action :grip-stretch)))
    (is (not (null d)))
    (is (plusp (length (getf d :doc))))
    (is (member :grip-stretch (cadgui-list-actions :modify))))
  (let ((bindings (cadgui-gui-bindings)))
    (dolist (ns '("menu" "mdi-menu" "ribbon" "mdi-ribbon"))
      (is (eq :grip-stretch (cdr (assoc (format nil "~A/Modify/Grip Stretch" ns)
                                        bindings :test #'string=)))))))

(test cadgui-explode-action-breaks-a-polyline-into-its-segments
  ;; EXPLODE is selection-based. An open 3-vertex LWPOLYLINE (0,0)-(5,0)-(5,5) is one
  ;; entity; selecting it (a click on its first span) and exploding replaces it with
  ;; its two LINE spans -- the polyline itself is erased, so the count goes 1 -> 2.
  (let ((*cadgui-session* nil))
    (cadgui-start)
    (cadgui-invoke-action :eval-command "(command \"PLINE\" \"0,0\" \"5,0\" \"5,5\" \"\")")
    (is (= 1 (cadgui-invoke-action :entity-count)))
    (let* ((clicks (list "." (cadgui-point-line 2 0) ""))  ; pick the polyline, end selection
           (*cadgui-input-hook* (lambda () (pop clicks))))
      (cadgui-invoke-action :explode))
    (is (= 2 (cadgui-invoke-action :entity-count)))))        ; two line segments

(test cadgui-break-action-removes-the-span-between-two-points
  ;; BREAK: the object pick (entsel) is the first break point, then a second point
  ;; (getpoint). Breaking the line (0,0)-(10,0) between (3,0) and (7,0) removes the
  ;; middle span, leaving two collinear lines (0,0)-(3,0) and (7,0)-(10,0).
  (let ((*cadgui-session* nil))
    (cadgui-start)
    (cadgui-add-line 0 0 10 0)
    (let* ((clicks (list (cadgui-point-line 3 0)     ; pick -> first break point (3,0)
                         (cadgui-point-line 7 0)))   ; second break point (7,0)
           (*cadgui-input-hook* (lambda () (pop clicks))))
      (cadgui-invoke-action :break))
    (let ((pts (mapcar #'sixth (cadgui-display-list))))
      (is (= 2 (length pts)))
      (is (member '(0d0 0d0 3d0 0d0) pts :test #'equal))      ; left stub
      (is (member '(7d0 0d0 10d0 0d0) pts :test #'equal)))))  ; right stub

(test cadgui-fillet-action-trims-two-lines-to-their-corner-at-zero-radius
  (progn
  ;; FILLET with FILLETRAD 0 (the default): pick two crossing lines; each is
  ;; trimmed/extended to a clean corner at their intersection, keeping the end on the
  ;; picked side. L1 (0,0)-(10,0) and L2 (5,-5)-(5,5) cross at (5,0). Picking L1 near
  ;; (2,0) keeps its (0,0) end; picking L2 near (5,-3) keeps its (5,-5) end. No arc is
  ;; added at radius 0, so two lines remain: (0,0)-(5,0) and (5,0)-(5,-5).
  (let ((*cadgui-session* nil))
    (cadgui-start)
    ;; This test is about ZERO-radius fillet, so pin FILLETRAD 0 rather than
    ;; rely on the ambient default: a template-seeded drawing inherits the
    ;; template's FILLETRAD, and a non-zero radius would add an arc and leave
    ;; three entities. (The bundled template now carries 0.0; this keeps the
    ;; test self-contained if that ever changes or a user template differs.)
    (cadgui-set-sysvar "FILLETRAD" 0.0)
    (cadgui-add-line 0 0 10 0)
    (cadgui-add-line 5 -5 5 5)
    (let* ((clicks (list (cadgui-point-line 2 0)      ; pick L1 (keeps the 0,0 side)
                         (cadgui-point-line 5 -3)))   ; pick L2 (keeps the 5,-5 side)
           (*cadgui-input-hook* (lambda () (pop clicks))))
      (cadgui-invoke-action :fillet))
    (let ((pts (mapcar #'sixth (cadgui-display-list))))
      (is (= 2 (length pts)))
      (is (member '(0d0 0d0 5d0 0d0) pts :test #'equal))       ; L1 trimmed to corner (0,0 end kept)
      (is (member '(5d0 -5d0 5d0 0d0) pts :test #'equal))))))   ; L2 trimmed to corner (5,-5 end kept; point order preserved)

(test cadgui-chamfer-action-trims-two-lines-to-their-corner-at-zero-distance
  (progn
  ;; CHAMFER with CHAMFERA / CHAMFERB 0 (the default) behaves like a zero fillet: pick
  ;; two crossing lines; each is trimmed/extended to the corner, no bevel line added.
  ;; L1 (0,0)-(10,0) and L2 (5,-5)-(5,5) cross at (5,0). Picking L1 near (8,0) keeps
  ;; its (10,0) end; picking L2 near (5,3) keeps its (5,5) end: (10,0)-(5,0) and
  ;; (5,0)-(5,5) remain.
  (let ((*cadgui-session* nil))
    (cadgui-start)
    (cadgui-add-line 0 0 10 0)
    (cadgui-add-line 5 -5 5 5)
    (let* ((clicks (list (cadgui-point-line 8 0)      ; pick L1 (keeps the 10,0 side)
                         (cadgui-point-line 5 3)))    ; pick L2 (keeps the 5,5 side)
           (*cadgui-input-hook* (lambda () (pop clicks))))
      (cadgui-invoke-action :chamfer))
    (let ((pts (mapcar #'sixth (cadgui-display-list))))
      (is (= 2 (length pts)))
      (is (member '(5d0 0d0 10d0 0d0) pts :test #'equal))      ; L1 trimmed to corner (10,0 end kept; point order preserved)
      (is (member '(5d0 0d0 5d0 5d0) pts :test #'equal))))))    ; L2 trimmed to corner (5,5 end kept)

(test cadgui-stretch-action-moves-only-the-endpoint-inside-the-crossing-window
  ;; STRETCH: two points define a crossing window, then base and second points give
  ;; the displacement. The line (0,0)-(4,0) with a crossing window (3,-1)-(5,1) has its
  ;; (4,0) end inside and its (0,0) end outside; stretching base (4,0) -> second (6,1)
  ;; (displacement (2,1)) moves only the inside end, re-angling the line to (0,0)-(6,1).
  (let ((*cadgui-session* nil))
    (cadgui-start)
    (cadgui-add-line 0 0 4 0)
    (let* ((clicks (list (cadgui-point-line 3 -1)    ; crossing window corner 1
                         (cadgui-point-line 5 1)     ; crossing window corner 2
                         (cadgui-point-line 4 0)     ; base point
                         (cadgui-point-line 6 1)))   ; second point -> displacement (2,1)
           (*cadgui-input-hook* (lambda () (pop clicks))))
      (cadgui-invoke-action :stretch))
    (let ((pts (mapcar #'sixth (cadgui-display-list))))
      (is (= 1 (length pts)))
      (is (equal '(0d0 0d0 6d0 1d0) (first pts))))))  ; only the inside end moved

(test cadgui-lengthen-action-grows-the-end-nearest-the-pick
  ;; LENGTHEN (Delta mode): a length delta, then a picked line grows by that amount at
  ;; the end nearest the pick. The line (0,0)-(4,0) lengthened by 1 with the pick near
  ;; (4,0) extends that end along the line to (5,0): the result is (0,0)-(5,0).
  (let ((*cadgui-session* nil))
    (cadgui-start)
    (cadgui-add-line 0 0 4 0)
    (let* ((clicks (list "1"                         ; length delta (getreal)
                         (cadgui-point-line 4 0)))   ; pick near the (4,0) end
           (*cadgui-input-hook* (lambda () (pop clicks))))
      (cadgui-invoke-action :lengthen))
    (let ((pts (mapcar #'sixth (cadgui-display-list))))
      (is (= 1 (length pts)))
      (is (equal '(0d0 0d0 5d0 0d0) (first pts))))))  ; the (4,0) end grew to (5,0)

(test cadgui-matchprop-action-copies-the-source-colour-onto-the-target
  ;; MATCHPROP: pick a source then a target; the target takes the source's properties.
  ;; A red source line (ACI 1) and a ByLayer target line (ACI 256): matching from the
  ;; source onto the target turns the target red. The display item is
  ;; (:POLYLINE HANDLE LAYER ACI CLOSED POINTS), so the fourth element is the colour.
  (let ((*cadgui-session* nil))
    (cadgui-start)
    (cadgui-add-line 0 0 5 0 :color 1)    ; source, red (ACI 1)
    (cadgui-add-line 0 5 5 5)             ; target, ByLayer (ACI 256)
    (flet ((target-item ()
             (find '(0d0 5d0 5d0 5d0) (cadgui-display-list) :key #'sixth :test #'equal)))
      (is (= 256 (fourth (target-item))))               ; target starts ByLayer
      (let* ((clicks (list (cadgui-point-line 2 0)      ; pick the source (red) line
                           (cadgui-point-line 2 5)))    ; pick the target line
             (*cadgui-input-hook* (lambda () (pop clicks))))
        (cadgui-invoke-action :matchprop))
      (is (= 1 (fourth (target-item)))))))               ; target now red (ACI 1)

(test cadgui-trim-action-cuts-the-picked-piece-back-to-the-crossing-edge
  ;; TRIM in quick mode: every other object is a cutting edge. A horizontal line
  ;; (0,0)-(10,0) crossed by a vertical line at x=5 ((5,-5)-(5,5)); picking the LEFT
  ;; half of the horizontal line (near (2,0)) removes that piece, leaving (5,0)-(10,0).
  ;; The vertical cutting line is untouched.
  (let ((*cadgui-session* nil))
    (cadgui-start)
    (cadgui-add-line 0 0 10 0)      ; the line to trim
    (cadgui-add-line 5 -5 5 5)      ; the crossing cutting edge
    (let* ((clicks (list (cadgui-point-line 2 0)))   ; pick the left half to cut away
           (*cadgui-input-hook* (lambda () (pop clicks))))
      (cadgui-invoke-action :trim))
    (let ((pts (mapcar #'sixth (cadgui-display-list))))
      (is (= 2 (length pts)))
      (is (member '(5d0 0d0 10d0 0d0) pts :test #'equal))     ; left piece trimmed off
      (is (member '(5d0 -5d0 5d0 5d0) pts :test #'equal)))))  ; cutting edge untouched

(test cadgui-extend-action-lengthens-the-picked-end-to-the-boundary
  ;; EXTEND in quick mode: every other object is a boundary. A short line (0,0)-(4,0)
  ;; and a vertical boundary at x=6 ((6,-5)-(6,5)); picking near the (4,0) end extends
  ;; that end along the line until it meets the boundary at (6,0): (0,0)-(6,0).
  (let ((*cadgui-session* nil))
    (cadgui-start)
    (cadgui-add-line 0 0 4 0)       ; the short line to extend
    (cadgui-add-line 6 -5 6 5)      ; the boundary
    (let* ((clicks (list (cadgui-point-line 4 0)))   ; pick near the end to extend
           (*cadgui-input-hook* (lambda () (pop clicks))))
      (cadgui-invoke-action :extend))
    (let ((pts (mapcar #'sixth (cadgui-display-list))))
      (is (= 2 (length pts)))
      (is (member '(0d0 0d0 6d0 0d0) pts :test #'equal))      ; extended to the boundary
      (is (member '(6d0 -5d0 6d0 5d0) pts :test #'equal)))))  ; boundary untouched

(test cadgui-array-rect-action-fills-a-grid-of-copies
  ;; Rectangular ARRAY: select the line (0,0)-(2,0), then 2 rows, 3 columns, row
  ;; spacing 5, column spacing 10. The 2x3 grid holds 6 copies (the original at cell
  ;; (0,0)); columns offset along +X by 10, rows along +Y by 5. The result set is the
  ;; same whichever way the cells are ordered, so assert the count and some members.
  (let ((*cadgui-session* nil))
    (cadgui-start)
    (cadgui-add-line 0 0 2 0)
    (let* ((clicks (list "." (cadgui-point-line 1 0) ""  ; pick the line, end selection
                         "2" "3"                          ; rows, columns
                         "5" "10"))                       ; row spacing, column spacing
           (*cadgui-input-hook* (lambda () (pop clicks))))
      (cadgui-invoke-action :array-rect))
    (let ((pts (mapcar #'sixth (cadgui-display-list))))
      (is (= 6 (length pts)))
      (is (member '(0d0 0d0 2d0 0d0) pts :test #'equal))      ; original, cell (0,0)
      (is (member '(10d0 0d0 12d0 0d0) pts :test #'equal))    ; column 1 (+10 X)
      (is (member '(20d0 0d0 22d0 0d0) pts :test #'equal))    ; column 2 (+20 X)
      (is (member '(0d0 5d0 2d0 5d0) pts :test #'equal))      ; row 1 (+5 Y)
      (is (member '(20d0 5d0 22d0 5d0) pts :test #'equal))))) ; row 1, column 2

(test cadgui-array-polar-action-copies-around-a-centre
  ;; Polar ARRAY: select the line (0,0)-(2,0), centre (0,0), 4 items over a 360 fill.
  ;; The original holds the first position and three rotated copies fill the circle,
  ;; so four entities result. (The rotation math itself is covered by the :rotate
  ;; test; here the count and the kept original verify the polar array dispatched.)
  (let ((*cadgui-session* nil))
    (cadgui-start)
    (cadgui-add-line 0 0 2 0)
    (let* ((clicks (list "." (cadgui-point-line 1 0) ""  ; pick the line, end selection
                         (cadgui-point-line 0 0)          ; centre of the array
                         "4"                               ; item count (incl. original)
                         "360"))                           ; fill angle (whole circle)
           (*cadgui-input-hook* (lambda () (pop clicks))))
      (cadgui-invoke-action :array-polar))
    (let ((pts (mapcar #'sixth (cadgui-display-list))))
      (is (= 4 (length pts)))                               ; original + 3 copies
      (is (member '(0d0 0d0 2d0 0d0) pts :test #'equal))))) ; original kept, first position

(test cadgui-array-3d-action-fills-a-3d-grid-of-copies
  ;; 3-D rectangular ARRAY: select the line (0,0)-(2,0), then 2 rows, 2 columns, 2
  ;; levels, row spacing 5 (+Y), column spacing 10 (+X), level spacing 7 (+Z). The
  ;; 2x2x2 grid holds 8 copies (the original at cell (0,0,0)). The display list
  ;; projects to XY (Z dropped), so each of the four XY footprints appears twice --
  ;; once per level -- and the entity count is 8 regardless of cell ordering.
  (let ((*cadgui-session* nil))
    (cadgui-start)
    (cadgui-add-line 0 0 2 0)
    (let* ((clicks (list "." (cadgui-point-line 1 0) ""  ; pick the line, end selection
                         "2" "2" "2"                      ; rows, columns, levels
                         "5" "10" "7"))                   ; row, column, level spacing
           (*cadgui-input-hook* (lambda () (pop clicks))))
      (cadgui-invoke-action :array-3d))
    (let ((pts (mapcar #'sixth (cadgui-display-list))))
      (is (= 8 (length pts)))                                 ; 2 x 2 x 2 copies
      (is (member '(0d0 0d0 2d0 0d0) pts :test #'equal))      ; original, cell (0,0,0)
      (is (member '(10d0 0d0 12d0 0d0) pts :test #'equal))    ; column 1 (+10 X)
      (is (member '(0d0 5d0 2d0 5d0) pts :test #'equal)))))   ; row 1 (+5 Y)

(test cadgui-align-action-moves-and-rotates-onto-point-pairs
  ;; ALIGN: select the line (0,0)-(2,0), then two source/destination point pairs --
  ;; first source (0,0) -> first destination (0,0) (no translation), second source
  ;; (2,0) -> second destination (0,2). The source direction +X is rotated onto the
  ;; destination direction +Y (90 degrees about the origin), so the line ends up
  ;; (0,0)-(0,2). _N answers the scale prompt with No, so length is preserved.
  (let ((*cadgui-session* nil))
    (cadgui-start)
    (cadgui-add-line 0 0 2 0)
    (let* ((clicks (list "." (cadgui-point-line 1 0) ""  ; pick the line, end selection
                         (cadgui-point-line 0 0)          ; first source
                         (cadgui-point-line 0 0)          ; first destination
                         (cadgui-point-line 2 0)          ; second source
                         (cadgui-point-line 0 2)))        ; second destination
           (*cadgui-input-hook* (lambda () (pop clicks))))
      (cadgui-invoke-action :align))
    (let* ((pts (mapcar #'sixth (cadgui-display-list)))
           (p (first pts)))                                  ; (x0 y0 x1 y1)
      (is (= 1 (length pts)))                                ; still one line
      ;; endpoints (0,0) and (0,2) within tolerance (sin 90 leaves fp dust in x1)
      (is (< (abs (- (first p)  0d0)) 1d-9))
      (is (< (abs (- (second p) 0d0)) 1d-9))
      (is (< (abs (- (third p)  0d0)) 1d-9))
      (is (< (abs (- (fourth p) 2d0)) 1d-9)))))

(test cadgui-overkill-action-erases-exact-duplicates
  ;; OVERKILL: two identical lines (0,0)-(2,0) are drawn; a window box selects both,
  ;; and OVERKILL erases the duplicate (same kind, layer and geometry), keeping the
  ;; first-created, so the count goes 2 -> 1.
  (let ((*cadgui-session* nil))
    (cadgui-start)
    (cadgui-add-line 0 0 2 0)
    (cadgui-add-line 0 0 2 0)                              ; exact duplicate
    (is (= 2 (length (cadgui-display-list))))
    (let* ((clicks (list "W" (cadgui-point-line -0.5 -0.5)  ; window encloses both
                             (cadgui-point-line 2.5 0.5) ""))
           (*cadgui-input-hook* (lambda () (pop clicks))))
      (cadgui-invoke-action :overkill))
    (let ((pts (mapcar #'sixth (cadgui-display-list))))
      (is (= 1 (length pts)))                               ; duplicate erased
      (is (member '(0d0 0d0 2d0 0d0) pts :test #'equal))))) ; the kept original

(test cadgui-xplode-action-breaks-a-polyline-into-its-segments
  ;; XPLODE is selection-based like EXPLODE. An open 3-vertex LWPOLYLINE
  ;; (0,0)-(5,0)-(5,5) is one entity; selecting it (a click on its first span) and
  ;; xploding (_E, individual) replaces it with its two LINE spans, so 1 -> 2.
  (let ((*cadgui-session* nil))
    (cadgui-start)
    (cadgui-invoke-action :eval-command "(command \"PLINE\" \"0,0\" \"5,0\" \"5,5\" \"\")")
    (is (= 1 (cadgui-invoke-action :entity-count)))
    (let* ((clicks (list "." (cadgui-point-line 2 0) ""))  ; pick the polyline, end selection
           (*cadgui-input-hook* (lambda () (pop clicks))))
      (cadgui-invoke-action :xplode))
    (is (= 2 (cadgui-invoke-action :entity-count)))))        ; two line segments

(test cadgui-rotate3d-action-turns-about-the-z-axis
  ;; ROTATE3D about the Z axis follows the 2-D ROTATE: the line (0,0)-(2,0), turned 90
  ;; degrees about the Z axis through the origin, ends up (0,0)-(0,2). _Z selects the
  ;; axis, the point gives it an origin, the number is the angle in degrees.
  (let ((*cadgui-session* nil))
    (cadgui-start)
    (cadgui-add-line 0 0 2 0)
    (let* ((clicks (list "." (cadgui-point-line 1 0) ""  ; pick the line, end selection
                         (cadgui-point-line 0 0)          ; a point on the Z axis
                         "90"))                            ; rotation angle (degrees)
           (*cadgui-input-hook* (lambda () (pop clicks))))
      (cadgui-invoke-action :rotate3d))
    (let* ((pts (mapcar #'sixth (cadgui-display-list)))
           (p (first pts)))                                ; (x0 y0 x1 y1)
      (is (= 1 (length pts)))                              ; still one line
      ;; endpoints (0,0) and (0,2) within tolerance (sin 90 leaves fp dust in x1)
      (is (< (abs (- (first p)  0d0)) 1d-9))
      (is (< (abs (- (second p) 0d0)) 1d-9))
      (is (< (abs (- (third p)  0d0)) 1d-9))
      (is (< (abs (- (fourth p) 2d0)) 1d-9)))))

(test cadgui-chprop-action-changes-the-colour
  ;; CHPROP: a ByLayer line (ACI 256); selecting it and answering the colour prompt
  ;; with 1 turns it red (ACI 1). The display item is
  ;; (:POLYLINE HANDLE LAYER ACI CLOSED POINTS), so the fourth element is the colour.
  (let ((*cadgui-session* nil))
    (cadgui-start)
    (cadgui-add-line 0 0 2 0)                              ; ByLayer (ACI 256)
    (flet ((item () (find '(0d0 0d0 2d0 0d0) (cadgui-display-list)
                          :key #'sixth :test #'equal)))
      (is (= 256 (fourth (item))))                         ; starts ByLayer
      (let* ((clicks (list "." (cadgui-point-line 1 0) ""  ; pick the line, end selection
                           "1"))                            ; colour answer: ACI 1 (red)
             (*cadgui-input-hook* (lambda () (pop clicks))))
        (cadgui-invoke-action :chprop))
      (is (= 1 (fourth (item)))))))                         ; now red (ACI 1)

(test cadgui-change-action-moves-the-nearest-endpoint-to-the-change-point
  ;; CHANGE (change-point form): a LINE's endpoint NEAREST the change point moves to it.
  ;; The line (0,0)-(2,0) with change point (3,3): (2,0) is nearer (3,3) than (0,0) is,
  ;; so (2,0) moves there, leaving (0,0)-(3,3).
  (let ((*cadgui-session* nil))
    (cadgui-start)
    (cadgui-add-line 0 0 2 0)
    (let* ((clicks (list "." (cadgui-point-line 1 0) ""  ; pick the line, end selection
                         (cadgui-point-line 3 3)))        ; the change point
           (*cadgui-input-hook* (lambda () (pop clicks))))
      (cadgui-invoke-action :change))
    (let ((pts (mapcar #'sixth (cadgui-display-list))))
      (is (= 1 (length pts)))                               ; still one line
      (is (member '(0d0 0d0 3d0 3d0) pts :test #'equal))))) ; nearest end moved to (3,3)

(test cadgui-flatten-action-projects-every-point-onto-z-zero
  ;; FLATTEN projects every point onto Z = 0. A 3D line (0,0,1)-(2,0,3) keeps its X/Y
  ;; (still (0,0)-(2,0) in the XY display list) but its Z values go (1,3) -> (0,0).
  ;; Z is invisible in the display list, so the change is observed with
  ;; cadgui-entity-z-values -- the Z peer of cadgui-display-list.
  (let ((*cadgui-session* nil))
    (cadgui-start)
    (cadgui-invoke-action :eval-command "(command \"LINE\" \"0,0,1\" \"2,0,3\" \"\")")
    (is (equal '((1.0d0 3.0d0)) (cadgui-entity-z-values)))  ; starts off the Z=0 plane
    (let* ((clicks (list "." (cadgui-point-line 1 0) ""))   ; pick the line, end selection
           (*cadgui-input-hook* (lambda () (pop clicks))))
      (cadgui-invoke-action :flatten))
    (is (equal '((0.0d0 0.0d0)) (cadgui-entity-z-values)))  ; every point now on Z = 0
    ;; X and Y are untouched -- the XY display list is unchanged.
    (is (member '(0d0 0d0 2d0 0d0) (mapcar #'sixth (cadgui-display-list))
                :test #'equal))))

(test cadgui-array-path-action-lays-copies-along-a-path
  ;; ARRAYPATH: a source line (0,5)-(1,5) is arrayed along a path line (0,0)-(10,0),
  ;; Divide method, 3 items. The 3 copies land at path lengths 0, 5, 10 with the
  ;; source's centre (0.5,5) on each; the path is straight so no rotation, and the
  ;; source is erased. The path line stays, so the count goes 2 -> 4.
  (let ((*cadgui-session* nil))
    (cadgui-start)
    (cadgui-add-line 0 0 10 0)                             ; the path
    (cadgui-add-line 0 5 1 5)                              ; the source object
    (is (= 2 (length (cadgui-display-list))))
    (let* ((clicks (list "." (cadgui-point-line 0.5 5) "" ; pick the source, end selection
                         (cadgui-point-line 5 0)          ; entsel the path object
                         "3"))                             ; item count (Divide)
           (*cadgui-input-hook* (lambda () (pop clicks))))
      (cadgui-invoke-action :array-path))
    (let ((pts (mapcar #'sixth (cadgui-display-list))))
      (is (= 4 (length pts)))                               ; path + 3 copies
      (is (member '(0d0 0d0 10d0 0d0) pts :test #'equal))   ; the path, kept
      (is (member '(4.5d0 0d0 5.5d0 0d0) pts :test #'equal))))) ; the middle copy

(test cadgui-join-action-merges-collinear-lines-into-one
  ;; JOIN: two collinear lines (0,0)-(4,0) and (6,0)-(10,0), both on the X axis, merge
  ;; into a single line spanning them all -- (0,0)-(10,0) -- so the count goes 2 -> 1.
  ;; A window box over both selects them regardless of pick order.
  (let ((*cadgui-session* nil))
    (cadgui-start)
    (cadgui-add-line 0 0 4 0)
    (cadgui-add-line 6 0 10 0)
    (is (= 2 (length (cadgui-display-list))))
    (let* ((clicks (list "W" (cadgui-point-line -1 -1) (cadgui-point-line 11 1) ""))  ; window both
           (*cadgui-input-hook* (lambda () (pop clicks))))
      (cadgui-invoke-action :join))
    (let ((pts (mapcar #'sixth (cadgui-display-list))))
      (is (= 1 (length pts)))
      (is (equal '(0d0 0d0 10d0 0d0) (first pts))))))  ; one line spanning both

(test cadgui-divide-action-places-division-point-markers
  ;; DIVIDE: pick the line (0,0)-(4,0) and divide into 4 equal segments; three POINT
  ;; markers land at (1,0), (2,0), (3,0) and the line is unchanged, so the scene goes
  ;; from 1 entity to 4 (the line plus three points). Each POINT renders as a single
  ;; coordinate pair in the display list.
  (let ((*cadgui-session* nil))
    (cadgui-start)
    (cadgui-add-line 0 0 4 0)
    (let* ((clicks (list (cadgui-point-line 2 0)   ; pick the line
                         "4"))                       ; divide into 4 segments
           (*cadgui-input-hook* (lambda () (pop clicks))))
      (cadgui-invoke-action :divide))
    (let ((pts (mapcar #'sixth (cadgui-display-list))))
      (is (= 4 (length pts)))                               ; line + 3 point markers
      (is (member '(0d0 0d0 4d0 0d0) pts :test #'equal))    ; the line, unchanged
      (is (member '(1d0 0d0) pts :test #'equal))            ; division point at 1
      (is (member '(2d0 0d0) pts :test #'equal))            ; division point at 2
      (is (member '(3d0 0d0) pts :test #'equal)))))          ; division point at 3

(test cadgui-measure-action-places-markers-at-fixed-spacing
  ;; MEASURE: pick the line (0,0)-(4,0) and a spacing of 1.5; POINT markers land every
  ;; 1.5 units from the start -- at (1.5,0) and (3,0) (the next would be 4.5, past the
  ;; end) -- so the scene goes from 1 to 3 entities, the line unchanged.
  (let ((*cadgui-session* nil))
    (cadgui-start)
    (cadgui-add-line 0 0 4 0)
    (let* ((clicks (list (cadgui-point-line 2 0)   ; pick the line
                         "1.5"))                     ; spacing
           (*cadgui-input-hook* (lambda () (pop clicks))))
      (cadgui-invoke-action :measure))
    (let ((pts (mapcar #'sixth (cadgui-display-list))))
      (is (= 3 (length pts)))                               ; line + 2 markers
      (is (member '(0d0 0d0 4d0 0d0) pts :test #'equal))    ; the line, unchanged
      (is (member '(1.5d0 0d0) pts :test #'equal))          ; marker at 1.5
      (is (member '(3d0 0d0) pts :test #'equal)))))          ; marker at 3.0

(test cadgui-setbylayer-action-clears-the-colour-override
  ;; SETBYLAYER: a red line (explicit ACI 1); selecting it and running SETBYLAYER
  ;; clears the colour override, so the line reverts to ByLayer (ACI 256). The display
  ;; item's fourth element is the colour.
  (let ((*cadgui-session* nil))
    (cadgui-start)
    (cadgui-add-line 0 0 5 0 :color 1)   ; red (ACI 1)
    (flet ((line-item ()
             (find '(0d0 0d0 5d0 0d0) (cadgui-display-list) :key #'sixth :test #'equal)))
      (is (= 1 (fourth (line-item))))                   ; starts red
      (let* ((clicks (list "W" (cadgui-point-line -1 -1) (cadgui-point-line 6 1) ""))  ; window the line
             (*cadgui-input-hook* (lambda () (pop clicks))))
        (cadgui-invoke-action :setbylayer))
      (is (= 256 (fourth (line-item)))))))               ; now ByLayer

(test cadgui-add-selected-action-clones-the-kind-and-properties
  ;; ADDSELECTED: a red source line (0,0)-(5,0) (ACI 1); pick it, then draw a new line
  ;; from (0,10) to (5,10). A second LINE results, inheriting the source's colour
  ;; (ACI 1), so the scene goes 1 -> 2 and the new line is red too.
  (let ((*cadgui-session* nil))
    (cadgui-start)
    (cadgui-add-line 0 0 5 0 :color 1)   ; red source line
    (let* ((clicks (list (cadgui-point-line 2 0)    ; pick the source line
                         (cadgui-point-line 0 10)   ; new line start
                         (cadgui-point-line 5 10))) ; new line end
           (*cadgui-input-hook* (lambda () (pop clicks))))
      (cadgui-invoke-action :add-selected))
    (let* ((items (cadgui-display-list))
           (new (find '(0d0 10d0 5d0 10d0) items :key #'sixth :test #'equal)))
      (is (= 2 (length items)))                            ; source + new line
      (is (not (null new)))                                ; the new line exists
      (is (= 1 (fourth new))))))                           ; it inherited ACI 1 (red)

(test cadgui-pedit-action-converts-a-line-into-a-polyline
  ;; PEDIT: pick a LINE and answer yes; it becomes a 2-vertex LWPOLYLINE. The geometry
  ;; is unchanged, so the display list still shows one polyline-shaped item -- the KIND
  ;; change is only visible through cadgui-entity-kinds (the kind peer of the display
  ;; list). Before: (:line); after: (:lwpolyline); the coordinates are untouched.
  (let ((*cadgui-session* nil))
    (cadgui-start)
    (cadgui-add-line 0 0 5 0)
    (is (equal '(:line) (cadgui-entity-kinds)))           ; a plain line to start
    (let* ((clicks (list (cadgui-point-line 2 0)))        ; pick the line
           (*cadgui-input-hook* (lambda () (pop clicks))))
      (cadgui-invoke-action :pedit))
    (is (equal '(:lwpolyline) (cadgui-entity-kinds)))     ; now a polyline
    (is (equal '(0d0 0d0 5d0 0d0)                          ; geometry unchanged
               (sixth (first (cadgui-display-list)))))))

(test cadgui-convertpoly-action-converts-lwpolyline-to-heavy-polyline
  ;; CONVERTPOLY _Heavy: an LWPOLYLINE becomes the old-style heavy POLYLINE form. The
  ;; KIND change is the observable: before, the one entity is (:lwpolyline); after,
  ;; a :polyline is present and no :lwpolyline remains (the sub-entities created by the
  ;; heavy form are not asserted on, so the check is robust to them).
  (let ((*cadgui-session* nil))
    (cadgui-start)
    (cadgui-invoke-action :eval-command "(command \"PLINE\" \"0,0\" \"5,0\" \"\")")
    (is (equal '(:lwpolyline) (cadgui-entity-kinds)))     ; a lightweight polyline
    (let* ((clicks (list "." (cadgui-point-line 2 0) ""))  ; pick the polyline
           (*cadgui-input-hook* (lambda () (pop clicks))))
      (cadgui-invoke-action :convertpoly))
    (let ((kinds (cadgui-entity-kinds)))
      (is (member :polyline kinds))                         ; now a heavy polyline
      (is (not (member :lwpolyline kinds))))))              ; the lightweight one is gone

;;; --- commands-first command line + visible unknown command -----------------
;;; cadgui-interactive-ux-pass1 / cadgui-commands-first-quit-and-prompts slice 1:
;;; a line NOT starting with ( ' or ! is dispatched command-first (AutoCAD-style);
;;; a first token that is neither lisp data nor a known command is :unknown and
;;; must be reported visibly, not swallowed.

(test cadgui-translate-input-line-is-commands-first
  (flet ((kind (s) (nth-value 1 (cadgui-translate-input-line s)))
         (name (s) (nth-value 2 (cadgui-translate-input-line s))))
    ;; explicit lisp: paren / quote / bang
    (is (eq :lisp (kind "(command \"LINE\")")))
    (is (eq :lisp (kind "'foo")))
    (is (eq :lisp (kind "!x")))
    ;; data tokens read as lisp, not commands
    (is (eq :lisp (kind "42")))
    (is (eq :lisp (kind "3,4")))
    ;; a known command dispatches command-first (case-insensitive)
    (is (eq :command (kind "LINE")))
    (is (eq :command (kind "line")))
    (is (eq :command (kind "circle")))
    ;; QUIT / EXIT are now real commands (slice 3) -> command-first, not :unknown.
    (is (eq :command (kind "quit")))
    (is (string= "QUIT" (name "quit")))
    (is (eq :command (kind "exit")))
    ;; a command-shaped token that is NOT a known command is :unknown (so it can be
    ;; reported) -- the commands-first gap the live shell showed for typos.
    (is (eq :unknown (kind "zzznosuchcmd")))
    (is (string= "ZZZNOSUCHCMD" (name "zzznosuchcmd")))
    (is (eq :unknown (kind "zzznosuchcmd y")))))  ; first token decides

(test cadgui-translate-input-line-dash-projects-the-command-ui
  ;; A leading "-" on a known command runs that command (not reported unknown)
  ;; and flags PROJECTED (its UI is to be driven at the command prompt). The dash
  ;; is NOT a plain no-op prefix: it must change the 4th return value.
  (flet ((kind (s) (nth-value 1 (cadgui-translate-input-line s)))
         (name (s) (nth-value 2 (cadgui-translate-input-line s)))
         (proj (s) (nth-value 3 (cadgui-translate-input-line s))))
    ;; "-LINE" dispatches as LINE, projected.
    (is (eq :command (kind "-LINE")))
    (is (string= "LINE" (name "-LINE")))
    (is (proj "-LINE"))
    (is (proj "-circle"))                          ; case-insensitive, projected
    ;; the plain command is NOT projected.
    (is (not (proj "LINE")))
    ;; a lone "-" is not a command (no base name) -> not projected, and the bare
    ;; dash token is data/lisp or unknown, never a false projection.
    (is (not (proj "-")))
    ;; an unknown base stays unknown (dash does not invent a command).
    (is (eq :unknown (kind "-zzznosuchcmd")))
    (is (not (proj "-zzznosuchcmd")))))

(test cadgui-report-unknown-command-reaches-the-console-hook
  ;; The unknown-command notice must reach the GUI console (the live --mdi shell
  ;; wires *cadgui-console-hook* to its trace console), not be swallowed.
  (let ((captured '()))
    (let ((*cadgui-console-hook* (lambda (txt) (push txt captured))))
      (cadgui-report-unknown-command "quit" "QUIT"))
    (is (= 1 (length captured)))
    (is (search "Unknown command" (first captured)))
    (is (search "QUIT" (first captured)))))

(test cadgui-dynamic-grip-action-drags-a-parameter-grip-into-clal-dyngrip
  ;; The :dynamic-grip action (GUI chrome of the dynamic-block parameter grips) routes an
  ;; entsel + getpoint gesture into CLAL-DYNGRIP: pick the reference near a parameter grip,
  ;; then a destination, and the parameter grip moves there, re-instantiating the reference.
  (let ((*cadgui-session* nil))
    (cadgui-start)
    (let ((host (cadgui-session-host *cadgui-session*)))
      (clautolisp.autolisp-host:host-command host '("_.-BEDIT" "DG"))
      (clautolisp.autolisp-host:host-command host '("._line" "0,0" "1,0" ""))
      (clautolisp.autolisp-host:host-command host '("_.BCLOSE" "_S"))
      (clautolisp.cador::%define-dynamic-block
       host "DG"
       :parameters (list (list :name "P" :type :point :base '(0.0d0 0.0d0)
                               :value '(2.0d0 0.0d0)))
       :actions (list (list :type :move :parameter "P" :selection '(0))))
      (clautolisp.autolisp-host:host-command
       host (list "._clal-dyninsert" "DG" "((\"P\" 2.0 0.0))" "10" "10"))
      ;; grip starts at (12,10); drive the action to drag it to (10,13)
      (let* ((clicks (list (cadgui-point-line 12 10)     ; entsel: pick near the grip
                           (cadgui-point-line 10 13)))   ; getpoint: destination
             (*cadgui-input-hook* (lambda () (pop clicks))))
        (cadgui-invoke-action :dynamic-grip))
      ;; the grip is now at insert (10,10) + the new value (0,3) = (10,13)
      (let ((grips (cadgui-dynamic-grip-points)))
        (is (= 1 (length grips)))
        (is (equal "P" (first (first grips))))
        (is (< (abs (- (second (first grips)) 10d0)) 1d-6))
        (is (< (abs (- (third (first grips)) 13d0)) 1d-6))))))

(test cadgui-dynamic-state-action-sets-a-discrete-state-through-clal-dynstate
  ;; The :dynamic-state action routes an entsel pick plus a (parameter value) pair into
  ;; CLAL-DYNSTATE: pick the reference, then set the named discrete parameter to the value.
  (let ((*cadgui-session* nil))
    (cadgui-start)
    (let ((host (cadgui-session-host *cadgui-session*)))
      (clautolisp.autolisp-host:host-command host '("_.-BEDIT" "FG"))
      (clautolisp.autolisp-host:host-command host '("._line" "0,0" "1,0" ""))
      (clautolisp.autolisp-host:host-command host '("_.BCLOSE" "_S"))
      (clautolisp.cador::%define-dynamic-block
       host "FG"
       :parameters (list (list :name "F" :type :flip :base 0 :value 0
                               :axis-point '(0.0d0 0.0d0) :axis-direction '(0.0d0 1.0d0)))
       :actions (list (list :type :flip :parameter "F" :selection '(0))))
      (clautolisp.autolisp-host:host-command
       host (list "._clal-dyninsert" "FG" "((\"F\" . 0))" "10" "10"))
      ;; the flip starts at 0; drive the action to set it to 1 (entsel picks the reference)
      (let* ((clicks (list (cadgui-point-line 10 10)))   ; entsel: pick the reference
             (*cadgui-input-hook* (lambda () (pop clicks))))
        (cadgui-invoke-action :dynamic-state "F" "1"))
      ;; the discrete grip now reports the flip at 1
      (let ((grips (cadgui-dynamic-discrete-grips)))
        (is (= 1 (length grips)))
        (destructuring-bind (name type current choices x y) (first grips)
          (declare (ignore type choices x y))
          (is (equal "F" name))
          (is (eql 1 current)))))))
