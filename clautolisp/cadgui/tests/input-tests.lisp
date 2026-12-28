;;;; Tests for the cadgui input bridge (input.lisp). cadgui-2-qt6-gui-host.issue
;;;; slice D: getpoint / entsel driven from the canvas through the GUI prompt
;;;; stream, with the mouse "clicks" scripted via *cadgui-input-hook*.

(in-package #:clautolisp.cadgui.tests)

(in-suite cadgui-suite)

(test cadgui-getpoint-reads-a-scripted-canvas-click
  (let ((*cadgui-session* nil))
    (cadgui-start)
    (let* ((host (cadgui-session-host *cadgui-session*))
           (clicks (list (cadgui-point-line 3 4)))
           (*cadgui-input-hook* (lambda () (pop clicks))))
      (let ((pt (host-getpoint host nil)))
        (is (not (null pt)))
        (is (= 3 (first pt)))
        (is (= 4 (second pt)))))))

(test cadgui-entsel-picks-the-entity-at-a-scripted-click
  (let ((*cadgui-session* nil))
    (cadgui-start)
    (let ((host (cadgui-session-host *cadgui-session*)))
      (cadgui-add-line 0 0 10 0)                        ; a line along y = 0
      (let* ((clicks (list (cadgui-point-line 5 0)))    ; click on it
             (*cadgui-input-hook* (lambda () (pop clicks)))
             (res (host-entsel host nil)))
        (is (not (null res)))                           ; (ename point)
        (is (= 2 (length res)))))))

(test cadgui-entsel-on-empty-space-returns-nil
  (let ((*cadgui-session* nil))
    (cadgui-start)
    (let ((host (cadgui-session-host *cadgui-session*)))
      (cadgui-add-line 0 0 10 0)
      (let* ((clicks (list (cadgui-point-line 5 50)))   ; far from the line
             (*cadgui-input-hook* (lambda () (pop clicks))))
        (is (null (host-entsel host nil)))))))

(test cadgui-nentselp-with-a-point-picks-non-interactively
  ;; (nentselp pt): a supplied point picks WITHOUT user input (no *cadgui-input-hook*),
  ;; returning the top-level (ename point) of the entity at pt -- the primitive the general
  ;; DIM command uses to tell an object pick from an empty-space (two-point) pick.
  (let ((*cadgui-session* nil))
    (cadgui-start)
    (let ((host (cadgui-session-host *cadgui-session*)))
      (cadgui-add-line 0 0 10 0)                         ; a line along y = 0
      (let ((res (host-nentselp host nil (list 5.0d0 0.0d0 0.0d0))))
        (is (not (null res)))                            ; found the line
        (is (= 2 (length res)))                          ; (ename point), top-level form
        (is (= 3 (length (second res))))))))             ; the point is (x y z)

(test cadgui-nentselp-with-a-point-in-empty-space-is-nil
  (let ((*cadgui-session* nil))
    (cadgui-start)
    (let ((host (cadgui-session-host *cadgui-session*)))
      (cadgui-add-line 0 0 10 0)
      (is (null (host-nentselp host nil (list 5.0d0 50.0d0 0.0d0)))))))  ; far from the line

(test cadgui-pending-input-is-point-while-a-read-blocks-and-clears-after
  (let ((*cadgui-session* nil))
    (cadgui-start)
    (let* ((host (cadgui-session-host *cadgui-session*))
           (seen :unset)
           (*cadgui-input-hook*
             (lambda () (setf seen *cadgui-pending-input*) (cadgui-point-line 1 1))))
      (host-getpoint host nil)
      (is (eq :point seen))                 ; :point while the read blocked
      (is (null *cadgui-pending-input*)))))  ; cleared afterwards

(test cadgui-point-line-formats-a-coordinate-pair
  (is (string= "2.5,-3.0" (cadgui-point-line 2.5 -3))))

(test cadgui-entsel-sets-the-selection-for-highlight
  (progn
  ;; A canvas entsel records the picked entity as the GUI selection; the shell
  ;; reads cadgui-selection-geometry to overdraw it highlighted.
  (let ((*cadgui-session* nil))
    (cadgui-start)
    (let ((host (cadgui-session-host *cadgui-session*)))
      (cadgui-add-line 0 0 10 0)
      (is (null (cadgui-selection)))                 ; nothing picked yet
      (let* ((clicks (list (cadgui-point-line 5 0))) ; click on the line
             (*cadgui-input-hook* (lambda () (pop clicks))))
        (host-entsel host nil))
      (is (= 1 (length (cadgui-selection))))         ; one entity selected
      (let ((geom (cadgui-selection-geometry)))
        (is (= 1 (length geom)))
        (destructuring-bind (type handle layer aci closed points &rest style) (first geom)
          (declare (ignore handle layer aci closed style))
          (is (eq :polyline type))
          (is (equal '(0d0 0d0 10d0 0d0) points)))))))) ; the line's outline, to highlight

(test cadgui-entsel-on-empty-space-leaves-no-selection
  (let ((*cadgui-session* nil))
    (cadgui-start)
    (let ((host (cadgui-session-host *cadgui-session*)))
      (cadgui-add-line 0 0 10 0)
      (let* ((clicks (list (cadgui-point-line 5 50))) ; far from the line
             (*cadgui-input-hook* (lambda () (pop clicks))))
        (host-entsel host nil))
      (is (null (cadgui-selection))))))

;;; cadgui-interactive-ux-pass1 B3: a selected entity displays its grips. The grips
;;; are computed (cador entity-grip-points) and read back by cadgui-grip-points;
;;; the shell draws a handle at each (square for :vertex/:move, diamond for
;;; :radius). These assert the read side; the render is a display behaviour.

(test cadgui-grip-points-reports-a-selected-lines-grips
  (progn
  ;; A picked LINE shows two :VERTEX grips (its endpoints) and a :MOVE grip (its
  ;; midpoint).
  (let ((*cadgui-session* nil))
    (cadgui-start)
    (let ((host (cadgui-session-host *cadgui-session*)))
      (cadgui-add-line 0 0 10 0)
      (is (null (cadgui-grip-points)))                 ; nothing picked -> no grips
      (let* ((clicks (list (cadgui-point-line 5 0)))
             (*cadgui-input-hook* (lambda () (pop clicks))))
        (host-entsel host nil))
      (let ((grips (cadgui-grip-points)))
        (is (equal '(:vertex :vertex :move) (mapcar #'first grips)))
        (is (equal '(0d0 0d0)  (rest (first grips))))   ; endpoint (0,0)
        (is (equal '(10d0 0d0) (rest (second grips))))  ; endpoint (10,0)
        (is (equal '(5d0 0d0)  (rest (third grips)))))))))  ; midpoint :move grip

(test cadgui-dynamic-grip-points-reports-a-selected-dynamic-reference-grip
  (progn
  ;; A selected dynamic-block reference shows one parameter grip per point parameter,
  ;; read back by cadgui-dynamic-grip-points (the GUI read side of CLAL-DYNGRIP). Author
  ;; DG (a line) with a point parameter P driving a move, instantiate at P=(2,0) and insert
  ;; at (10,10): the grip sits at base (10,10) + value (2,0) = (12,10).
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
      (is (null (cadgui-dynamic-grip-points)))          ; nothing picked -> no grips
      (let* ((clicks (list (cadgui-point-line 12 10)))
             (*cadgui-input-hook* (lambda () (pop clicks))))
        (host-entsel host nil))
      (let ((grips (cadgui-dynamic-grip-points)))
        (is (= 1 (length grips)))
        (is (equal "P" (first (first grips))))
        (is (< (abs (- (second (first grips)) 12d0)) 1d-6))
        (is (< (abs (- (third (first grips)) 10d0)) 1d-6)))))))

(test cadgui-dynamic-discrete-grips-reports-a-selected-dynamic-references-flip-grip
  (progn
  ;; A selected dynamic-block reference with a flip parameter reports a discrete-state grip,
  ;; read back by cadgui-dynamic-discrete-grips (the GUI read side of CLAL-DYNSTATE): the
  ;; parameter name, its :flip type, the current value, the choices, and the grip position.
  (let ((*cadgui-session* nil))
    (cadgui-start)
    (let ((host (cadgui-session-host *cadgui-session*)))
      (clautolisp.autolisp-host:host-command host '("_.-BEDIT" "FG"))
      (clautolisp.autolisp-host:host-command host '("._line" "0,0" "1,0" ""))
      (clautolisp.autolisp-host:host-command host '("_.BCLOSE" "_S"))
      (clautolisp.cador::%define-dynamic-block
       host "FG"
       :parameters (list (list :name "F" :type :flip :base 0 :value 0
                               :axis-point '(10.0d0 10.0d0) :axis-direction '(0.0d0 1.0d0)))
       :actions (list (list :type :flip :parameter "F" :selection '(0))))
      (clautolisp.autolisp-host:host-command
       host (list "._clal-dyninsert" "FG" "((\"F\" . 0))" "10" "10"))
      (is (null (cadgui-dynamic-discrete-grips)))        ; nothing picked -> no grips
      (let* ((clicks (list (cadgui-point-line 11 10)))
             (*cadgui-input-hook* (lambda () (pop clicks))))
        (host-entsel host nil))
      (let ((grips (cadgui-dynamic-discrete-grips)))
        (is (= 1 (length grips)))
        (destructuring-bind (name type current choices x y) (first grips)
          (declare (ignore x y))
          (is (equal "F" name))
          (is (eq :flip type))
          (is (eql 0 current))
          (is (equal '(0 1) choices))))))))

(test cadgui-grip-points-reports-a-selected-circles-grips
  (progn
  ;; A picked CIRCLE shows a :MOVE centre grip and four :RADIUS quadrant grips.
  (let ((*cadgui-session* nil))
    (cadgui-start)
    (let ((host (cadgui-session-host *cadgui-session*)))
      (cadgui-add-circle 0 0 5)
      (let* ((clicks (list (cadgui-point-line 5 0)))   ; on the rim
             (*cadgui-input-hook* (lambda () (pop clicks))))
        (host-entsel host nil))
      (let ((grips (cadgui-grip-points)))
        (is (= 5 (length grips)))
        (is (equal '(:move :radius :radius :radius :radius) (mapcar #'first grips))))))))

(test cadgui-doc-grip-points-and-selection-are-nil-without-a-pick
  ;; The MDI peers cadgui-doc-selection-geometry / cadgui-doc-grip-points are wired
  ;; and return NIL for a fresh document with nothing picked.
  (let* ((ws (cadgui-make-workspace))
         (da (cadgui-open-document ws :a #'cadgui-document-command-loop)))
    (unwind-protect
         (progn
           (is (null (cadgui-doc-selection-geometry da)))
           (is (null (cadgui-doc-grip-points da))))
      (cadgui-workspace-shutdown ws))))

(test cadgui-doc-pick-first-and-grip-hit-test
  ;; The B3c/B3d engine seams through the MDI doc wrappers: cadgui-doc-pick-at-point
  ;; selects the entity under an idle click (so cadgui-doc-grip-points then returns
  ;; its grips), and cadgui-doc-grip-at-point hit-tests a grip within a tolerance
  ;; box (cadgui-interactive-ux-pass1 B3c/B3d).
  (let* ((ws (cadgui-make-workspace))
         (da (cadgui-open-document ws :a #'cadgui-document-command-loop)))
    (unwind-protect
         (let ((host (cadgui-doc-host da)))
           (clautolisp.autolisp-host:host-command host '("._line" "0,0" "10,0" ""))
           ;; nothing picked yet -> no grips, a press hits no grip
           (is (null (cadgui-doc-grip-points da)))
           (is (null (clautolisp.cadgui:cadgui-doc-grip-at-point da 10 0 0.5)))
           ;; an idle click on the line selects it -> its grips appear
           (is (not (null (clautolisp.cadgui:cadgui-doc-pick-at-point da 5 0))))
           (is (= 3 (length (cadgui-doc-grip-points da))))
           ;; a press near the (10,0) endpoint grabs that vertex grip
           (is (equal :vertex (first (clautolisp.cadgui:cadgui-doc-grip-at-point da 10 0 0.5))))
           ;; a press far from every grip grabs none
           (is (null (clautolisp.cadgui:cadgui-doc-grip-at-point da 5 5 0.5)))
           ;; an idle click off the line clears the selection
           (is (null (clautolisp.cadgui:cadgui-doc-pick-at-point da 5 5)))
           (is (null (cadgui-doc-grip-points da))))
      (cadgui-workspace-shutdown ws))))

(test cadgui-sample-c-command-getpoints-then-entsels-end-to-end
  (progn
  ;; cadgui-2-qt6-gui-host acceptance box 4: a SAMPLE user-defined C: command that
  ;; calls getpoint THEN entsel runs end to end, each input satisfied by a scripted
  ;; canvas click through the slice-D GUI input bridge (*cadgui-input-hook*). The
  ;; command is defined AND invoked in one eval (run-autolisp-string gives each
  ;; eval a fresh context): the getpoint drives a new CIRCLE through the real
  ;; engine; the entsel then picks the pre-drawn line, recorded as the GUI
  ;; selection the shell highlights. This is the whole mouse->getpoint/entsel->
  ;; command->draw loop in one headless test.
  (let ((*cadgui-session* nil))
    (cadgui-start)
    (cadgui-add-line 0 0 10 0)                            ; a line for the entsel to pick
    (let* ((clicks (list (cadgui-point-line 2 7)          ; getpoint -> circle centre
                         (cadgui-point-line 5 0)))         ; entsel click -> on the line
           (*cadgui-input-hook* (lambda () (pop clicks))))
      (cadgui-eval-command
       "(progn (defun c:picktag () (command \"CIRCLE\" (getpoint) 1.0) (entsel)) (c:picktag))"))
    (is (= 2 (cadgui-entity-count)))                 ; the getpoint drew the circle (line + circle)
    (is (member :line (cadgui-entity-kinds)))        ; the pre-drawn line
    (is (member :circle (cadgui-entity-kinds)))      ; and the command's circle at the getpoint
    (is (= 1 (length (cadgui-selection)))))))         ; the entsel recorded the picked line

;;;; cadgui-interactive-ux-pass1 A1: bare command names dispatch as commands.

(test cadgui-translate-blank-line-is-empty
  (multiple-value-bind (source kind) (cadgui-translate-input-line "   ")
    (is (null source))
    (is (eq :empty kind))))

(test cadgui-translate-paren-form-is-lisp-unchanged
  (multiple-value-bind (source kind) (cadgui-translate-input-line "(+ 1 2)")
    (is (eq :lisp kind))
    (is (string= "(+ 1 2)" source))))

(test cadgui-translate-quote-form-is-lisp
  (multiple-value-bind (source kind) (cadgui-translate-input-line "'foo")
    (is (eq :lisp kind))
    (is (string= "'foo" source))))

(test cadgui-translate-bang-strips-to-lisp
  ;; !x echoes a lisp value; the bang marks lisp and is stripped.
  (multiple-value-bind (source kind) (cadgui-translate-input-line "!x")
    (is (eq :lisp kind))
    (is (string= "x" source))))

(test cadgui-translate-bare-known-command-dispatches-interactive-form
  ;; LINE RET -> the interactive :draw-lines action form (reads points via
  ;; getpoint), NOT the symbol LINE. The form must be a canvas-reading command.
  (multiple-value-bind (source kind name) (cadgui-translate-input-line "LINE")
    (is (eq :command kind))
    (is (string= "LINE" name))
    (is (stringp source))
    (is (search "getpoint" source))               ; it reads points from the canvas
    (is (search "LINE" source))))

(test cadgui-translate-strips-underscore-prefix
  ;; _LINE (the non-localized spelling) dispatches exactly like LINE.
  (multiple-value-bind (source kind name) (cadgui-translate-input-line "_LINE")
    (is (eq :command kind))
    (is (string= "LINE" name))
    (is (search "getpoint" source))))

(test cadgui-translate-command-with-args-is-scripted
  ;; LINE with supplied tokens becomes a scripted (command "LINE" "0,0" "10,10").
  (multiple-value-bind (source kind name)
      (cadgui-translate-input-line "LINE 0,0 10,10")
    (is (eq :command kind))
    (is (string= "LINE" name))
    (is (string= "(command \"LINE\" \"0,0\" \"10,10\")" source))))

(test cadgui-translate-bare-circle-reads-centre-and-radius
  (multiple-value-bind (source kind) (cadgui-translate-input-line "CIRCLE")
    (is (eq :command kind))
    (is (search "CIRCLE" source))
    (is (search "getdist" source))))               ; centre getpoint + radius getdist

(test cadgui-translate-unknown-command-is-flagged
  (multiple-value-bind (source kind name)
      (cadgui-translate-input-line "NOSUCHCMD")
    (is (eq :unknown kind))
    (is (null source))
    (is (string= "NOSUCHCMD" name))))

(test cadgui-translate-number-token-is-lisp
  ;; A bare data token (a number) is not a command: evaluate it as lisp.
  (multiple-value-bind (source kind) (cadgui-translate-input-line "3.14")
    (is (eq :lisp kind))
    (is (string= "3.14" source))))

(test cadgui-bare-line-command-draws-through-the-action
  ;; End to end: typing LINE at the command line (the :eval-command action) and
  ;; then clicking two points + Enter draws ONE line segment through the real
  ;; engine -- the bare-command dispatch wired to the interactive :draw-lines form.
  (let ((*cadgui-session* nil))
    (cadgui-start)
    (let* ((clicks (list (cadgui-point-line 0 0)         ; first point
                         (cadgui-point-line 5 5)))         ; second point; then nil ends
           (*cadgui-input-hook* (lambda () (pop clicks))))
      (cadgui-invoke-action :eval-command "LINE"))
    (is (= 1 (cadgui-entity-count)))                 ; one segment drawn
    (is (equal '(:line) (cadgui-entity-kinds)))))

(test cadgui-line-chain-close-draws-the-closing-segment
  ;; Slice 5: the LINE chain's Close option. First point, then two more points
  ;; (two segments), then the "Close" keyword -> a THIRD segment back to the
  ;; start point, and the chain ends. Close is wired through cador's getpoint
  ;; honouring the form's (initget "Close"); it appears only after >= 2 points.
  (let ((*cadgui-session* nil))
    (cadgui-start)
    (let* ((inputs (list (cadgui-point-line 0 0)         ; start
                         (cadgui-point-line 10 0)        ; segment 1
                         (cadgui-point-line 10 10)       ; segment 2
                         "Close"))                        ; segment 3 (closing) + end
           (*cadgui-input-hook* (lambda () (pop inputs))))
      (cadgui-invoke-action :eval-command "LINE"))
    (is (= 3 (cadgui-entity-count)))                 ; 2 drawn + 1 closing segment
    (is (equal '(:line :line :line) (cadgui-entity-kinds)))))

(test cadgui-line-chain-undo-removes-the-last-segment
  ;; LINE Undo: start + two more points (two segments), then Undo removes the
  ;; last segment, leaving one; Enter ends. [[deferred-cadgui-line-chain-options]]
  (let ((*cadgui-session* nil))
    (cadgui-start)
    (let* ((inputs (list (cadgui-point-line 0 0)
                         (cadgui-point-line 10 0)       ; segment 1
                         (cadgui-point-line 10 10)      ; segment 2
                         "Undo"                          ; remove segment 2
                         ""))                            ; end
           (*cadgui-input-hook* (lambda () (pop inputs))))
      (cadgui-invoke-action :eval-command "LINE"))
    (is (= 1 (cadgui-entity-count)))                 ; segment 2 undone
    (is (equal '(:line) (cadgui-entity-kinds)))))

(test cadgui-line-chain-length-extends-along-the-last-direction
  ;; LINE Length: one segment east (0,0)->(10,0), then Length 5 continues in the
  ;; same direction to (15,0). Two segments; the new endpoint is (15,0).
  (let ((*cadgui-session* nil))
    (cadgui-start)
    (let* ((inputs (list (cadgui-point-line 0 0)
                         (cadgui-point-line 10 0)       ; segment 1, direction 0 rad
                         "Length" "5"                    ; segment 2 of length 5
                         ""))
           (*cadgui-input-hook* (lambda () (pop inputs))))
      (cadgui-invoke-action :eval-command "LINE"))
    (is (= 2 (cadgui-entity-count)))
    (is (equal '(:line :line) (cadgui-entity-kinds)))
    (let* ((host (cadgui-session-host *cadgui-session*))
           (e (clautolisp.autolisp-host:host-entlast host))
           (data (clautolisp.autolisp-host:host-entget host e))
           (p2 (cdr (assoc 11 data))))                  ; LINE end point
      (is (< (abs (- 15.0d0 (first p2))) 1.0d-6))
      (is (< (abs (- 0.0d0 (second p2))) 1.0d-6)))))

(test cadgui-line-chain-angle-places-a-polar-point
  ;; LINE Angle: at the first point choose Angle 0 (east), Length 5 -> (5,0).
  ;; getangle reads decimal degrees (0 -> 0 rad). One segment.
  (let ((*cadgui-session* nil))
    (cadgui-start)
    (let* ((inputs (list (cadgui-point-line 0 0)
                         "Angle" "0" "5"                 ; angle 0 deg, length 5
                         ""))
           (*cadgui-input-hook* (lambda () (pop inputs))))
      (cadgui-invoke-action :eval-command "LINE"))
    (is (= 1 (cadgui-entity-count)))
    (is (equal '(:line) (cadgui-entity-kinds)))
    (let* ((host (cadgui-session-host *cadgui-session*))
           (e (clautolisp.autolisp-host:host-entlast host))
           (data (clautolisp.autolisp-host:host-entget host e))
           (p2 (cdr (assoc 11 data))))
      (is (< (abs (- 5.0d0 (first p2))) 1.0d-6))
      (is (< (abs (- 0.0d0 (second p2))) 1.0d-6)))))

(test cadgui-circle-2p-builds-from-the-diameter-endpoints
  ;; CIRCLE 2P: two ends of the diameter (0,0)-(10,0) -> centre (5,0), radius 5.
  (let ((*cadgui-session* nil))
    (cadgui-start)
    (let* ((inputs (list "2P" (cadgui-point-line 0 0) (cadgui-point-line 10 0)))
           (*cadgui-input-hook* (lambda () (pop inputs))))
      (cadgui-invoke-action :eval-command "CIRCLE"))
    (is (= 1 (cadgui-entity-count)))
    (is (equal '(:circle) (cadgui-entity-kinds)))
    (let* ((host (cadgui-session-host *cadgui-session*))
           (e (clautolisp.autolisp-host:host-entnext host nil))
           (data (clautolisp.autolisp-host:host-entget host e))
           (centre (cdr (assoc 10 data)))
           (radius (cdr (assoc 40 data))))
      (is (< (abs (- 5.0d0 (first centre))) 1.0d-6))
      (is (< (abs (- 0.0d0 (second centre))) 1.0d-6))
      (is (< (abs (- 5.0d0 radius)) 1.0d-6)))))

(test cadgui-circle-3p-builds-the-circumcircle
  ;; CIRCLE 3P: (0,0),(10,0),(0,10) -> circumcentre (5,5), radius sqrt(50).
  (let ((*cadgui-session* nil))
    (cadgui-start)
    (let* ((inputs (list "3P" (cadgui-point-line 0 0)
                         (cadgui-point-line 10 0) (cadgui-point-line 0 10)))
           (*cadgui-input-hook* (lambda () (pop inputs))))
      (cadgui-invoke-action :eval-command "CIRCLE"))
    (is (= 1 (cadgui-entity-count)))
    (is (equal '(:circle) (cadgui-entity-kinds)))
    (let* ((host (cadgui-session-host *cadgui-session*))
           (e (clautolisp.autolisp-host:host-entnext host nil))
           (data (clautolisp.autolisp-host:host-entget host e))
           (centre (cdr (assoc 10 data)))
           (radius (cdr (assoc 40 data))))
      (is (< (abs (- 5.0d0 (first centre))) 1.0d-6))
      (is (< (abs (- 5.0d0 (second centre))) 1.0d-6))
      (is (< (abs (- (sqrt 50.0d0) radius)) 1.0d-6)))))

(test cadgui-circle-diameter-halves-the-given-distance
  ;; CIRCLE centre + Diameter 10 -> radius 5.
  (let ((*cadgui-session* nil))
    (cadgui-start)
    (let* ((inputs (list (cadgui-point-line 0 0) "Diameter" "10"))
           (*cadgui-input-hook* (lambda () (pop inputs))))
      (cadgui-invoke-action :eval-command "CIRCLE"))
    (is (= 1 (cadgui-entity-count)))
    (is (equal '(:circle) (cadgui-entity-kinds)))
    (let* ((host (cadgui-session-host *cadgui-session*))
           (e (clautolisp.autolisp-host:host-entnext host nil))
           (data (clautolisp.autolisp-host:host-entget host e))
           (radius (cdr (assoc 40 data))))
      (is (< (abs (- 5.0d0 radius)) 1.0d-6)))))

(test cadgui-command-name-table-entries-resolve-to-registered-actions
  ;; Every command-name alias must point at a registered action that carries an
  ;; interactive gui-command form, else the bare command would silently no-op.
  (dolist (entry *cadgui-command-actions*)
    (let ((a (gethash (cdr entry) *cadgui-actions*)))
      (is (not (null a)))                            ; the action id is registered
      (is (not (null (clautolisp.cadgui::action-gui-command a)))))))  ; and has a form

;;;; cadgui-interactive-ux-pass1 A3: the command line is a REPL transcript.

(defun %cadgui-capture-eval (input)
  "Run INPUT through the :eval-command action with the console captured; return
the transcript string."
  (let ((log (make-string-output-stream)))
    (let ((*cadgui-console-hook* (lambda (s) (write-string s log))))
      (cadgui-invoke-action :eval-command input))
    (get-output-stream-string log)))

(test cadgui-repl-echoes-command-and-result
  ;; (+ 1 2) -> command: (+ 1 2) / result: 3, framed with leading+trailing newline.
  (let ((*cadgui-session* nil))
    (cadgui-start)
    (let ((out (%cadgui-capture-eval "(+ 1 2)")))
      (is (search "command: (+ 1 2)" out))
      (is (search "result: 3" out))
      (is (plusp (length out)))
      (is (char= #\Newline (char out 0)))                      ; leading newline frame
      (is (char= #\Newline (char out (1- (length out))))))))   ; trailing newline frame

(test cadgui-repl-shows-printed-output-then-result
  ;; (princ "Hello World!") prints the text, then result: is the prin1 (quoted).
  (let ((*cadgui-session* nil))
    (cadgui-start)
    (let ((out (%cadgui-capture-eval "(princ \"Hello World!\")")))
      (is (search "command: (princ \"Hello World!\")" out))
      (is (search "Hello World!" out))                         ; the princ output
      (is (search "result: \"Hello World!\"" out)))))          ; the quoted result

(test cadgui-repl-nested-progn-prints-and-results
  (let ((*cadgui-session* nil))
    (cadgui-start)
    (let ((out (%cadgui-capture-eval
                "(progn (print 1) (print '+) (princ 2) (print '=) (princ (+ 1 2)))")))
      (is (search "command: (progn" out))
      (is (search "result: 3" out)))))                         ; the progn's value

(test cadgui-repl-unknown-command-reports
  (let ((*cadgui-session* nil))
    (cadgui-start)
    (let ((out (%cadgui-capture-eval "NOSUCHCMD")))
      (is (search "command: NOSUCHCMD" out))
      (is (search "Unknown command \"NOSUCHCMD\"" out)))))

(test cadgui-result-string-is-autolisp-prin1
  ;; result: uses the AutoLISP prin1 form (strings quoted), not CL's printer.
  (let ((*cadgui-session* nil))
    (cadgui-start)
    (is (string= "3" (cadgui-result-string (cadgui-eval-command* "(+ 1 2)"))))
    (is (string= "\"hi\"" (cadgui-result-string (cadgui-eval-command* "\"hi\""))))))

(test cadgui-console-emit-falls-back-to-standard-output
  ;; With no hook, the transcript goes to *standard-output* (terminal / tests).
  (let ((*cadgui-console-hook* nil))
    (is (string= "hello"
                 (with-output-to-string (*standard-output*)
                   (cadgui-console-emit "hello"))))))
