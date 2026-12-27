;;;; command-dview.lisp -- DVIEW, and what is seen through a viewport: its direction, twist, target and centre.
;;;; Measured in AutoCAD 2022, BricsCAD V25 and V27: probes/sunset/probe-dview.lsp and -2.lsp (2026-12-27).
;;;;
;;;; The centre of a view, group 12, is a point of the screen: its place across and up from the target. VIEWCTR is the
;;;; point of the drawing seen there. They differ as soon as there is a target or a twist, or the view is no plan view.

(in-package #:clautolisp.cador)

(defun %screen-axes (direction twist)
  "The axes across and up of a view from DIRECTION with TWIST, in the world."
  (destructuring-bind (x y normal) (%plane-axes (%vunit (%3d direction)))
    (declare (ignore normal))
    (let ((c (cos twist)) (s (sin twist)))
      (list (%v- (%v* c x) (%v* s y)) (%v+ (%v* s x) (%v* c y))))))

(defun %on-screen (point target direction twist)
  "The place (X Y) of POINT on the screen."
  (mapcar (lambda (axis) (%dot-product axis (%v- (%3d point) (%3d target)))) (%screen-axes direction twist)))

(defun %from-screen (place target direction twist)
  "The point in the plane of TARGET that is seen at PLACE of the screen."
  (destructuring-bind (across up) (%screen-axes direction twist)
    (%v+ (%3d target) (%v+ (%v* (%num (first place)) across) (%v* (%num (second place)) up)))))

(defun %along-view (point direction height)
  "The point of the line of sight through POINT that is at HEIGHT over the XY plane; POINT for a view from the side."
  (let ((rise (%num (third direction))))
    (if (< (abs rise) 1d-9)
        point
        (%v+ point (%v* (/ (- height (third point)) rise) (%3d direction))))))

;;; --- The variables of a layout's viewport ----------------------------------------------------------------

(defparameter *viewport-view-groups*
  '(("VIEWDIR" . 16) ("TARGET" . 17) ("VIEWTWIST" . 51) ("LENSLENGTH" . 42) ("FRONTZ" . 43) ("BACKZ" . 44))
  "The system variables that a viewport of a layout has for itself, and its groups.")

(defun %viewport-look (viewport)
  "Target, direction and twist of VIEWPORT."
  (flet ((group (code default) (or (%entity-group-value viewport code) default)))
    (values (%3d (group 17 '(0 0 0))) (%3d (group 16 '(0 0 1))) (%num (group 51 0)))))

(defun %viewport-centre (viewport)
  "VIEWCTR of VIEWPORT."
  (multiple-value-bind (target direction twist) (%viewport-look viewport)
    (let ((centre (%from-screen (or (%entity-group-value viewport 12) '(0 0)) target direction twist)))
      (if (%bricscad-p) centre (%along-view centre direction 0d0)))))

(defun %viewport-variable (viewport name)
  "The value of the system variable NAME of VIEWPORT, or NIL when it has none of its own."
  (cond ((string-equal name "VIEWMODE") (logand 31 (or (%entity-group-value viewport 90) 0)))
        (t (let ((code (cdr (assoc name *viewport-view-groups* :test #'string-equal))))
             (and code
                  (let ((value (%entity-group-value viewport code)))
                    (if (consp value) (%3d value) (and value (%num value)))))))))

(defun %put-view-variable (host name value)
  "Give VALUE to NAME, one of the variables of the view: that of the current viewport in a layout."
  (let ((viewport (and (eql 0 (cador-tilemode host)) (first (%shown-viewports host)))))
    (cond ((null viewport)
           (cador-vport-before-setvar host name value)
           (host-set-derived-sysvar host name value))
          ((string-equal name "VIEWMODE")
           (%entity-set-group viewport 90 (logior value (logandc2 (or (%entity-group-value viewport 90) 0) 31))))
          (t (%entity-set-group viewport (cdr (assoc name *viewport-view-groups* :test #'string-equal))
                                (if (consp value) (%3d value) (%num value)))))
    value))

(defun %centre-of-active-view (host point)
  "Group 12 of the record *Active when VIEWCTR is POINT."
  (%on-screen point (%sysvar-value host "TARGET" '(0 0 0)) (%sysvar-value host "VIEWDIR" '(0 0 1))
              (%num (%sysvar-value host "VIEWTWIST" 0))))

(defun %point-of-active-view (host centre)
  "VIEWCTR of the model when group 12 of the record *Active is CENTRE."
  (let ((direction (%3d (%sysvar-value host "VIEWDIR" '(0 0 1)))))
    (%along-view (%from-screen centre (%sysvar-value host "TARGET" '(0 0 0)) direction (%num (%sysvar-value host "VIEWTWIST" 0)))
                 direction 0d0)))

(defun %look-of-new-viewport (host centre)
  "Target, direction and twist of a new viewport on the sheet that shows CENTRE in the middle: those of the model's view. The
target of BricsCAD is where a line of sight through the origin meets the plane of CENTRE."
  (let ((direction (%3d (%sysvar-value host "VIEWDIR" '(0 0 1)))))
    (list (if (%bricscad-p)
              (let ((unit (%vunit direction))) (%v* (%dot-product unit (%3d centre)) unit))
              (%3d (%sysvar-value host "TARGET" '(0 0 0))))
          direction
          (%num (%sysvar-value host "VIEWTWIST" 0)))))

(defmethod host-sheet-view ((host cador))
  (let* ((shown (and (eql 0 (cador-tilemode host)) (remove-if #'%sheet-p (%shown-viewports host))))
         (viewport (or (and (%bricscad-p) (find (doc-session-newest-viewport (cador-document-session host)) shown))
                       (first shown))))
    (when viewport
      (multiple-value-bind (target direction twist) (%viewport-look viewport)
        (list target direction twist (%3d (%entity-group-value viewport 12)) (%3d (%entity-group-value viewport 10))
              (/ (%num (%entity-group-value viewport 41)) (%num (%entity-group-value viewport 45))))))))

;;; --- DVIEW -------------------------------------------------------------------------------------------------

(defstruct (view-state (:conc-name view-))
  "The view that DVIEW changes: the POINT in the middle of the screen and its PLACE from the target on BricsCAD."
  point place target direction twist height mode lens front back)

(defun %seen-view (host)
  (multiple-value-bind (centre height) (%view host)
    (let* ((viewport (%current-view-viewport host))
           (direction (%3d (host-getvar host "VIEWDIR"))) (target (%3d (host-getvar host "TARGET")))
           (twist (%num (host-getvar host "VIEWTWIST")))
           (point (if viewport
                      (%from-screen (%entity-group-value viewport 12) target direction twist)
                      (%3d centre))))
      (unless (%command-bricscad-p)
        ;; the target goes to the middle of the screen, as high as the middle of the drawing
        (let ((extents (%extents-corners host)))
          (setf point (if (< (%vlen (%v- (%from-screen (%on-screen point target direction twist) target direction twist)
                                         target))
                             1d-9)
                          target
                          (%along-view point direction
                                       (if extents
                                           (/ (+ (%num (or (third (first extents)) 0)) (%num (or (third (second extents)) 0))) 2)
                                           0d0))))))
      (make-view-state :point point :place (%on-screen point target direction twist) :target target
                       :direction direction :twist twist :height height :mode (host-getvar host "VIEWMODE")
                       :lens (%num (host-getvar host "LENSLENGTH"))
                       :front (%num (host-getvar host "FRONTZ")) :back (%num (host-getvar host "BACKZ"))))))

(defun %show-view (host view)
  "Make VIEW what is seen."
  (let* ((viewport (%current-view-viewport host)) (point (view-point view)) (direction (view-direction view))
         (perspective (logtest 1 (view-mode view)))
         (target (cond ((or perspective (not (%command-bricscad-p))) point)
                       ;; BricsCAD: where a line of sight through the origin meets the plane of the view
                       (viewport (let ((unit (%vunit direction))) (%v* (%dot-product unit point) unit)))
                       (t (destructuring-bind (across up) (%screen-axes direction (view-twist view))
                            (%v- point (%v+ (%v* (first (view-place view)) across) (%v* (second (view-place view)) up))))))))
    (loop for (name value) in `(("VIEWDIR" ,direction) ("TARGET" ,target) ("VIEWTWIST" ,(view-twist view))
                                ("LENSLENGTH" ,(view-lens view)) ("FRONTZ" ,(view-front view)) ("BACKZ" ,(view-back view))
                                ("VIEWMODE" ,(view-mode view)))
          do (%put-view-variable host name value))
    (%set-view host (if (%command-bricscad-p) point (%along-view point direction 0d0)) (view-height view))))

(defun %height-in-perspective (host distance lens)
  "The height of what a camera with LENS sees at DISTANCE: the film is 42 mm from corner to corner."
  (let ((aspect (%window-aspect host)))
    (/ (* 42d0 (/ distance lens)) (sqrt (+ 1 (* aspect aspect))))))

(defun %turn-view (view direction)
  "Look from DIRECTION. The place of the middle on BricsCAD moves by it."
  (setf (view-direction view) direction
        (view-place view) (mapcar #'+ (view-place view) direction)))

(defun %dview-option (host view option tokens)
  "Change VIEW as OPTION of DVIEW says, with the answers in TOKENS. The rest of TOKENS, and whether OPTION is one."
  (labels ((is (&rest spellings) (apply #'%command-option-p option spellings))
           (number () (let ((token (first tokens))) (unless (%note-input-end token) (pop tokens) (%command-token-number token))))
           (point () (let ((token (first tokens))) (unless (%note-input-end token) (pop tokens) (%command-token-point token))))
           (from-angles ()
             ;; from the XY plane, and in it from the X axis
             (let* ((rise (number)) (turn (and rise (number))))
               (when turn
                 (let ((rise (* rise (/ pi 180))) (turn (* turn (/ pi 180))))
                   (list (* (cos rise) (cos turn)) (* (cos rise) (sin turn)) (sin rise))))))
           (clip (bit reader)
             (let ((token (first tokens)))
               (cond ((%command-option-p token "on") (pop tokens) (setf (view-mode view) (logior bit (view-mode view))))
                     ((%command-option-p token "off") (pop tokens) (setf (view-mode view) (logandc2 (view-mode view) bit)))
                     (t (let ((distance (number)))
                          (when distance
                            (funcall reader distance)
                            (setf (view-mode view) (logior bit (view-mode view))))))))))
    (let ((known t))
      (cond ((is "ca" "camera") (let ((from (from-angles))) (when from (%turn-view view from))))
            ((is "ta" "target")
             ;; the camera stays
             (let ((from (from-angles)))
               (when from
                 (let ((to (%v* -1d0 from)))
                   (unless (%command-bricscad-p)
                     (setf (view-point view) (%v+ (view-point view) (%v- (%vunit (view-direction view)) to))))
                   (%turn-view view to)))))
            ((is "d" "distance")
             (let ((distance (number)))
               (when (and distance (plusp distance))
                 (setf (view-direction view) (%v* distance (%vunit (view-direction view)))
                       (view-mode view) (logior 1 (view-mode view))
                       (view-height view) (%height-in-perspective host distance (view-lens view))))))
            ((is "po" "points")
             (let* ((target (point)) (camera (and target (point))))
               (when (and camera (plusp (%vlen (%v- camera target))))
                 (setf (view-point view) (%3d target) (view-twist view) 0d0
                       (view-direction view) (%v- (%3d camera) (%3d target))))))
            ((is "pa" "pan")
             (let* ((from (point)) (to (and from (point))))
               (when to
                 (destructuring-bind (x y &rest z) (%v- (%3d from) (%3d to))
                   (declare (ignore z))
                   (destructuring-bind (across up) (%screen-axes (view-direction view) (view-twist view))
                     (setf (view-point view) (%v+ (view-point view) (%v+ (%v* x across) (%v* y up)))
                           (view-place view) (list (+ x (first (view-place view))) (+ y (second (view-place view))))))))))
            ((is "z" "zoom")
             (let ((number (number)))
               (cond ((or (null number) (not (plusp number))))
                     ((not (logtest 1 (view-mode view))) (setf (view-height view) (/ (view-height view) number)))
                     ;; the length of the lens; AutoCAD kept its own
                     ((%command-bricscad-p)
                      (setf (view-lens view) number
                            (view-height view) (%height-in-perspective host (%vlen (view-direction view)) number))))))
            ((is "tw" "twist")
             (let ((angle (number))) (when angle (setf (view-twist view) (mod (* angle (/ pi 180)) (* 2 pi))))))
            ((is "cl" "clip")
             (let ((which (if (%note-input-end (first tokens)) nil (pop tokens))))
               (cond ((%command-option-p which "f" "front")
                      ;; 16: not at the camera, which AutoCAD notes
                      (clip (if (%command-bricscad-p) 2 18) (lambda (distance) (setf (view-front view) distance))))
                     ((%command-option-p which "b" "back") (clip 4 (lambda (distance) (setf (view-back view) distance))))
                     ((%command-option-p which "o" "off") (setf (view-mode view) (logandc2 (view-mode view) 22))))))
            ((is "o" "off")
             (when (logtest 1 (view-mode view))
               (setf (view-mode view) (logandc2 (view-mode view) 1)
                     (view-place view) (%on-screen (view-point view) '(0 0 0) (view-direction view) (view-twist view)))))
            ;; nothing is drawn here
            ((is "h" "hide"))
            (t (setf known nil)))
      (values tokens known))))

(defun %cmd-dview (host tokens)
  "DVIEW: the objects to show while the view changes, which matter not here, then options until RETURN or eXit. Its points are
in the world, unless WORLDVIEW is 0. The sheet and a locked viewport keep their view."
  (setf tokens (nth-value 1 (%command-selection host tokens)))
  (let* ((viewport (%current-view-viewport host))
         (fixed (if viewport
                    (logtest #x4000 (or (%entity-group-value viewport 90) 0))
                    (eql 0 (cador-tilemode host))))
         (view (%seen-view host)) (before '())
         (*command-ucs* (if (eql 0 (%sysvar-value host "WORLDVIEW" 1)) *command-ucs* nil)))
    (when fixed (%note-refused-input "DVIEW in the sheet or in a locked viewport"))
    (loop
      (let ((option (first tokens)))
        (when (or (null tokens) (%note-input-end option)) (return))
        (pop tokens)
        (cond ((or (equal option "") (%command-option-p option "x" "exit")) (return))
              ((%command-option-p option "u" "undo") (when before (setf view (pop before))))
              (t (let ((old (copy-view-state view)))
                   (multiple-value-bind (rest known) (%dview-option host view option tokens)
                     (setf tokens rest)
                     (if known (push old before) (%note-refused-input "~A, no option of DVIEW" option))))))))
    (unless fixed (%show-view host view))
    tokens))

(define-cador-command "DVIEW" '%cmd-dview)
