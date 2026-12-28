(in-package #:clautolisp.cador)

;;;; Dynamic blocks -- model foundation + a minimal parameter/action round-trip.
;;;;
;;;; First landing for deferred-cadgui-dynamic-blocks (greenfield). A dynamic block
;;;; is a block that carries a DESCRIPTOR -- a plist (:parameters P :actions A
;;;; :effective-name E). The descriptor lives in the document-session dynamic-blocks
;;;; table (model.lisp), keyed by block name.
;;;;
;;;; A block with a descriptor is a dynamic block: vlax IsDynamicBlock (vlax-api.lisp)
;;;; reports it. Instantiating a dynamic block with a set of property values produces
;;;; an anonymous *U representation block whose geometry has the actions applied; that
;;;; representation's descriptor :effective-name is the dynamic parent, so an INSERT of
;;;; it reports EffectiveName = the parent (vlax EffectiveName).
;;;;
;;;; The modelled parameter/action shapes (each exercised by a round-trip test):
;;;;   parameter (:name N :type :linear :base B :value V :direction (DX DY))
;;;;   action    (:type :move :parameter N :selection (member-index ...))
;;;; -- the :move action translates the selected base members by (V - B) * direction.
;;;;   parameter (:name N :type :visibility :states ("S1" "S2" ...) :value "S1")
;;;;   action    (:type :visibility :parameter N :hidden (("S2" . (member-index ...)) ...))
;;;; -- members are visible by default; in the current state the :hidden members of that
;;;;    state are dropped from the representation (AutoCAD's visibility-state model).
;;;;   parameter (:name N :type :rotation :base B :value V :location (BX BY))
;;;;   action    (:type :rotate :parameter N :selection (member-index ...))
;;;; -- the :rotate action rotates the selected base members about the parameter's
;;;;    :location by (V - B) degrees (point groups 10/11/13/14/15 rotated; angle groups
;;;;    50/51 gain the rotation).
;;;;   parameter (:name N :type :flip :base 0 :value 0
;;;;              :axis-point (AX AY) :axis-direction (DX DY))
;;;;   action    (:type :flip :parameter N :selection (member-index ...))
;;;; -- when the flip state (value) differs from its base, the :flip action mirrors the
;;;;    selected members about the parameter's reflection line (points reflected; angle
;;;;    groups 50/51 become 2*theta - angle; an ARC also swaps start / end).
;;;;   parameter (:name N :type :linear-scale :base B :value V :location (CX CY))
;;;;   action    (:type :scale :parameter N :selection (member-index ...))
;;;; -- the :scale action scales the selected members about the parameter's :location by
;;;;    V / B (point groups moved toward / away from the centre; size group 40 multiplied).
;;;;   parameter (:name N :type :linear :base B :value V :direction (DX DY))  [reused]
;;;;   action    (:type :array :parameter N :selection (member-index ...) :spacing S)
;;;; -- the :array action adds floor((V - B) / S) copies of the selected members, each at
;;;;    k * S along the parameter's unit direction (k = 1..count); the copies are new
;;;;    members in the representation, not transforms of the base indices.
;;;;   parameter (:name N :type :lookup :value KEY
;;;;              :table ((KEY (other-param . value) ...) ...))
;;;; -- the lookup table drives the OTHER parameters: the lookup value selects a row, and
;;;;    the row's (param . value) entries become their property values (unless explicitly
;;;;    supplied). Resolved before the actions run, so every action sees them.
;;;;   parameter (:name N :type :linear :base B :value V :direction (DX DY))  [reused]
;;;;   action    (:type :stretch :parameter N :selection (member-index ...)
;;;;              :frame (XMIN YMIN XMAX YMAX))
;;;; -- the :stretch action translates only the point groups of the selected members that
;;;;    lie within :frame by (V - B) * direction; points outside the frame stay (so a line
;;;;    with one end in the frame is stretched, not moved).
;;;;   parameter (:name N :type :point :base (BX BY) :value (VX VY))
;;;;   action    (:type :move :parameter N :selection (member-index ...))  [reused]
;;;; -- a point parameter drives a :move (or :stretch) action by the 2D displacement
;;;;    (value - base); unlike :linear the grip is free in both X and Y.
;;;;   parameter (:name N :type :polar :base-distance D0 :base-angle A0 :value (D1 A1))
;;;;   action    (:type :move :parameter N :selection (member-index ...))  [reused]
;;;; -- a polar parameter's grip is a point given by (distance angle), angle in DEGREES;
;;;;    it drives a :move (or :stretch) action by polar(D1,A1) - polar(D0,A0).
;;;;   parameter (:name N :type :alignment :base (BX BY) :base-angle A0 :value A1
;;;;              [:grip-radius R])
;;;; -- an alignment parameter rotates the WHOLE block (every member, no :selection) about
;;;;    its :base by (value - base-angle) DEGREES: the outermost orientation, applied after
;;;;    the per-selection actions. Its grip is a handle at :grip-radius and the :value angle
;;;;    about :base; dragging it points the block's alignment direction at the destination.
;;;;    (The vendor's insertion-time auto-align to the geometry under the cursor is a GUI
;;;;    gesture; the whole-block rotation it produces is this transform.)
;;;;
;;;; Deferred (see the issue): the DWG AcDbEvalGraph read/write (vendor-native dynamic-block
;;;; persistence), and the GUI authoring surface (BPARAMETER / BACTION in the block editor).
;;;; Authoring here is the programmatic model API below, exercised by tests; the
;;;; user-facing authoring is the (deferred) editor.

;;; Block-member accessors. The epic shared these with its block editor; master's
;;; block editor is a different implementation that does not define them, so they
;;; are kept here (the only remaining user), over master's drawing primitives.

(defun %block-member-entities (host name)
  "The live (non-deleted) member entities of block NAME in HOST's active drawing."
  (remove-if #'entity-handle-deleted-p
             (clautolisp.drawing:block-entities (cador-active-drawing host) name)))

(defun %block-member-snapshot (host name)
  "A snapshot of block NAME's current members as DXF data lists, with the owner
(330), handle (5) and ename (-1) groups stripped so they can be re-added fresh."
  (mapcar (lambda (e)
            (remove-if (lambda (pair)
                         (and (consp pair) (member (car pair) '(330 5 -1))))
                       (clautolisp.drawing:entity-handle-data e)))
          (%block-member-entities host name)))

(defun %dynamic-move-vector (parameter property-values)
  "The 2D translation vector PARAMETER contributes for PROPERTY-VALUES (an alist
(name . value)), dispatched on the parameter :type:

  :linear -- (value - base) along the parameter's :direction; value and base are scalars
             (the 1D grip distance). The result keeps the direction's arity.
  :point  -- the current point minus the :base point, component-wise; value and :base are
             2D points (X Y). The grip is free in X and Y, so both change.
  :polar  -- the current polar point minus the base polar point. A polar point is
             (distance angle) with the angle in DEGREES, resolved to the vector
             distance*(cos angle, sin angle); value defaults to (:base-distance
             :base-angle).

Returns a list of double-floats (2 elements for :point / :polar; the :direction's arity
for :linear). An unhandled type contributes no displacement -- (0 0)."
  (let* ((name (getf parameter :name))
         (cell (assoc name property-values :test #'string-equal)))
    (case (getf parameter :type)
      (:point
       (let* ((base (or (getf parameter :base) '(0.0d0 0.0d0)))
              (value (if cell (cdr cell) (or (getf parameter :value) base))))
         (list (coerce (- (first value) (first base)) 'double-float)
               (coerce (- (second value) (second base)) 'double-float))))
      (:polar
       (let* ((bd (or (getf parameter :base-distance) 0.0d0))
              (ba (or (getf parameter :base-angle) 0.0d0))
              (value (if cell (cdr cell) (or (getf parameter :value) (list bd ba))))
              (d (first value)) (a (second value))
              (rad (/ pi 180.0d0)))
         (list (coerce (- (* d (cos (* a rad))) (* bd (cos (* ba rad)))) 'double-float)
               (coerce (- (* d (sin (* a rad))) (* bd (sin (* ba rad)))) 'double-float))))
      (:linear
       (let* ((base (or (getf parameter :base) 0.0d0))
              (value (if cell (cdr cell) (or (getf parameter :value) base)))
              (dir (or (getf parameter :direction) '(1.0d0 0.0d0)))
              (k (- value base)))
         (mapcar (lambda (c) (coerce (* k c) 'double-float)) dir)))
      (t (list 0.0d0 0.0d0)))))

(defun %translate-member-data (data vec)
  "DATA (a member's DXF alist) with its point groups (10/11/13/14/15) translated by the
2D vector VEC. Points keep their own arity (a Z stays put)."
  (mapcar (lambda (pair)
            (if (and (consp pair) (member (car pair) '(10 11 13 14 15))
                     (consp (cdr pair)) (every #'realp (cdr pair)))
                (cons (car pair)
                      (loop for i from 0 for c in (cdr pair)
                            collect (+ c (if (< i (length vec)) (nth i vec) 0))))
                pair))
          data))

(defun %dynamic-rotation-angle (parameter property-values)
  "The rotation ANGLE (radians) a :rotation PARAMETER contributes for PROPERTY-VALUES:
(value - base), where base and value are angles in DEGREES. PROPERTY-VALUES is an alist
(name . value)."
  (let* ((name (getf parameter :name))
         (base (or (getf parameter :base) 0.0d0))
         (cell (assoc name property-values :test #'string-equal))
         (value (if cell (cdr cell) (or (getf parameter :value) base))))
    (* (- value base) (/ pi 180.0d0))))

(defun %dynamic-alignment-angle (parameter property-values)
  "The rotation ANGLE (radians) an :alignment PARAMETER contributes for PROPERTY-VALUES:
(value - base-angle), where base-angle and value are angles in DEGREES. An alignment
parameter rotates the WHOLE block to its alignment angle about :base. PROPERTY-VALUES is an
alist (name . value)."
  (let* ((name (getf parameter :name))
         (base (%num (or (getf parameter :base-angle) 0.0d0)))
         (cell (assoc name property-values :test #'string-equal))
         (value (%num (if cell (cdr cell) (or (getf parameter :value) base)))))
    (* (- value base) (/ pi 180.0d0))))

(defun %rotate-member-data (data angle center)
  "DATA (a member's DXF alist) rotated by ANGLE radians about the 2D CENTER. Point groups
(10/11/13/14/15) are rotated about CENTER; angle groups (50/51, in degrees -- TEXT / INSERT
rotation, ARC start / end) gain the rotation. Points keep their own arity (a Z stays put)."
  (let ((cos (cos angle)) (sin (sin angle))
        (deg (* angle (/ 180.0d0 pi)))
        (cx (coerce (first center) 'double-float))
        (cy (coerce (second center) 'double-float)))
    (mapcar
     (lambda (pair)
       (cond
         ((and (consp pair) (member (car pair) '(10 11 13 14 15))
               (consp (cdr pair)) (>= (length (cdr pair)) 2) (every #'realp (cdr pair)))
          (destructuring-bind (x y &rest rest) (cdr pair)
            (let ((dx (- x cx)) (dy (- y cy)))
              (cons (car pair)
                    (list* (coerce (+ cx (- (* dx cos) (* dy sin))) 'double-float)
                           (coerce (+ cy (+ (* dx sin) (* dy cos))) 'double-float)
                           rest)))))
         ((and (consp pair) (member (car pair) '(50 51)) (realp (cdr pair)))
          (cons (car pair) (coerce (mod (+ (cdr pair) deg) 360.0d0) 'double-float)))
         (t pair)))
     data)))

(defun %dynamic-scale-factor (parameter property-values)
  "The scale factor a :linear-scale PARAMETER contributes for PROPERTY-VALUES: value / base
(base defaults to 1). 1.0 when base is (near) zero, so the member is left unscaled."
  (let* ((name (getf parameter :name))
         (base (or (getf parameter :base) 1.0d0))
         (cell (assoc name property-values :test #'string-equal))
         (value (if cell (cdr cell) (or (getf parameter :value) base))))
    (if (< (abs base) 1d-12) 1.0d0 (/ value base))))

(defun %scale-member-data (data factor center)
  "DATA (a member's DXF alist) scaled by FACTOR about the 2D CENTER: point groups
(10/11/13/14/15) move to center + factor*(p - center), and the size group 40 (CIRCLE /
ARC radius, TEXT height) is multiplied by FACTOR. Points keep their own arity."
  (let ((cx (coerce (first center) 'double-float))
        (cy (coerce (second center) 'double-float))
        (f (coerce factor 'double-float)))
    (mapcar
     (lambda (pair)
       (cond
         ((and (consp pair) (member (car pair) '(10 11 13 14 15))
               (consp (cdr pair)) (>= (length (cdr pair)) 2) (every #'realp (cdr pair)))
          (destructuring-bind (x y &rest rest) (cdr pair)
            (cons (car pair)
                  (list* (coerce (+ cx (* f (- x cx))) 'double-float)
                         (coerce (+ cy (* f (- y cy))) 'double-float)
                         rest))))
         ((and (consp pair) (eql (car pair) 40) (realp (cdr pair)))
          (cons 40 (coerce (* f (cdr pair)) 'double-float)))
         (t pair)))
     data)))

(defun %point-in-frame-p (x y frame)
  "True when the 2D point (X Y) lies within the stretch FRAME (XMIN YMIN XMAX YMAX),
either corner order accepted (inclusive)."
  (destructuring-bind (xmin ymin xmax ymax) frame
    (and (<= (min xmin xmax) x (max xmin xmax))
         (<= (min ymin ymax) y (max ymin ymax)))))

(defun %stretch-member-data (data vec frame)
  "DATA (a member's DXF alist) with the point groups (10/11/13/14/15) that lie within the
stretch FRAME translated by the 2D VEC; points outside the frame stay put -- the stretch
action's within-frame move (so a line with one endpoint in the frame is stretched, not
moved). Points keep their own arity (a Z stays put)."
  (mapcar (lambda (pair)
            (if (and (consp pair) (member (car pair) '(10 11 13 14 15))
                     (consp (cdr pair)) (>= (length (cdr pair)) 2) (every #'realp (cdr pair))
                     (%point-in-frame-p (first (cdr pair)) (second (cdr pair)) frame))
                (cons (car pair)
                      (loop for i from 0 for c in (cdr pair)
                            collect (+ c (if (< i (length vec)) (nth i vec) 0))))
                pair))
          data))

(defun %dynamic-flipped-p (parameter property-values)
  "True when a :flip PARAMETER is in its flipped state for PROPERTY-VALUES: its value
differs from its base flip state (base defaults to 0). PROPERTY-VALUES is an alist
(name . value)."
  (let* ((name (getf parameter :name))
         (base (or (getf parameter :base) 0))
         (cell (assoc name property-values :test #'string-equal))
         (value (if cell (cdr cell) (or (getf parameter :value) base))))
    (not (eql value base))))

(defun %mirror-member-data (data axis-point axis-dir)
  "DATA (a member's DXF alist) mirrored about the line through the 2D AXIS-POINT along
AXIS-DIR. Point groups (10/11/13/14/15) are reflected; angle groups (50/51, in degrees)
become 2*theta - angle (theta the axis angle); an ARC also swaps its reflected start / end
angles, since a mirror reverses its sweep. Points keep their own arity (a Z stays put)."
  (let* ((ax (coerce (first axis-point) 'double-float))
         (ay (coerce (second axis-point) 'double-float))
         (dx (coerce (first axis-dir) 'double-float))
         (dy (coerce (second axis-dir) 'double-float)))
    (if (< (+ (* dx dx) (* dy dy)) 1d-18)
        data                            ; degenerate axis: no reflection
        (let* ((theta (atan dy dx))
               (c (cos (* 2 theta))) (s (sin (* 2 theta)))
               (two-theta-deg (* 2 theta (/ 180.0d0 pi)))
               (arc-p (let ((kind (cdr (assoc 0 data :test #'eql))))
                        (and (stringp kind) (string-equal kind "ARC"))))
               (out (mapcar
                     (lambda (pair)
                       (cond
                         ((and (consp pair) (member (car pair) '(10 11 13 14 15))
                               (consp (cdr pair)) (>= (length (cdr pair)) 2)
                               (every #'realp (cdr pair)))
                          (destructuring-bind (x y &rest rest) (cdr pair)
                            (let ((px (- x ax)) (py (- y ay)))
                              (cons (car pair)
                                    (list* (coerce (+ ax (* px c) (* py s)) 'double-float)
                                           (coerce (+ ay (* px s) (- (* py c))) 'double-float)
                                           rest)))))
                         ((and (consp pair) (member (car pair) '(50 51)) (realp (cdr pair)))
                          (cons (car pair)
                                (coerce (mod (- two-theta-deg (cdr pair)) 360.0d0)
                                        'double-float)))
                         (t pair)))
                     data)))
          (if arc-p
              ;; swap the (reflected) start / end angles of the arc
              (let ((p50 (assoc 50 out :test #'eql))
                    (p51 (assoc 51 out :test #'eql)))
                (if (and p50 p51)
                    (let ((v50 (cdr p50)) (v51 (cdr p51)))
                      (mapcar (lambda (pair)
                                (cond ((eql (car pair) 50) (cons 50 v51))
                                      ((eql (car pair) 51) (cons 51 v50))
                                      (t pair)))
                              out))
                    out))
              out)))))

(defun %dynamic-visibility-state (parameter property-values)
  "The current visibility state (a string) of a :visibility PARAMETER for PROPERTY-VALUES:
the matching property value, else the parameter's :value, else the first of its :states."
  (let* ((name (getf parameter :name))
         (cell (assoc name property-values :test #'string-equal)))
    (or (and cell (cdr cell))
        (getf parameter :value)
        (first (getf parameter :states)))))

(defun %dynamic-hidden-members (actions parameters property-values)
  "The list of member indices hidden by the :visibility actions in the current state. A
member is visible by default; a state's :hidden list names the members dropped in that
state (AutoCAD's visibility-state model)."
  (let ((hidden '()))
    (dolist (action actions hidden)
      (when (eq (getf action :type) :visibility)
        (let* ((pname (getf action :parameter))
               (param (find pname parameters
                            :key (lambda (p) (getf p :name)) :test #'string-equal))
               (state (and param (%dynamic-visibility-state param property-values)))
               (cell (and state (assoc state (getf action :hidden) :test #'string-equal))))
          (when cell (setf hidden (union hidden (cdr cell) :test #'eql))))))))

(defun %define-dynamic-block (host name &key parameters actions)
  "Mark block NAME a dynamic block with PARAMETERS and ACTIONS (see the file header for
the shapes). Creates an empty block when NAME is new. Returns NAME."
  ;; master's block-editor helper (command-block-editor.lisp) -- creates an empty
  ;; block record when NAME is new; the epic's own %ensure-block-record was dropped
  ;; by the 2.7.0 merge along with the epic block-editor.
  (%ensure-edited-block host name)
  (setf (gethash name (cador-dynamic-blocks host))
        (list :parameters parameters :actions actions :effective-name nil))
  name)

(defun %apply-property-values (parameters property-values)
  "PARAMETERS with each :value replaced by the matching entry in the PROPERTY-VALUES
alist, so the representation records the values it was instantiated with."
  (mapcar (lambda (p)
            (let ((cell (assoc (getf p :name) property-values :test #'string-equal)))
              (if cell
                  (let ((copy (copy-list p))) (setf (getf copy :value) (cdr cell)) copy)
                  p)))
          parameters))

(defun %dynamic-lookup-value (parameter property-values)
  "The current value of a :lookup PARAMETER for PROPERTY-VALUES: the matching property
value, else the parameter's :value."
  (let* ((name (getf parameter :name))
         (cell (assoc name property-values :test #'string-equal)))
    (or (and cell (cdr cell)) (getf parameter :value))))

(defun %apply-lookup-tables (parameters property-values)
  "Augment PROPERTY-VALUES from the :lookup parameters' tables. A :lookup parameter carries
a :table, an alist (KEY (name . value) ...): its current value selects the row whose KEY
matches (string-equal for string keys, eql otherwise), and the row's (name . value) entries
are added for the OTHER parameters, unless an explicit property value for that name was
already supplied. Returns the augmented alist (the lookup drives the other parameters)."
  (let ((pv property-values))
    (dolist (p parameters pv)
      (when (eq (getf p :type) :lookup)
        (let* ((val (%dynamic-lookup-value p property-values))
               (row (and val (assoc val (getf p :table)
                                    :test (lambda (a b)
                                            (if (and (stringp a) (stringp b))
                                                (string-equal a b)
                                                (eql a b)))))))
          (when row
            (dolist (pair (rest row))
              (unless (assoc (car pair) pv :test #'string-equal)
                (setf pv (acons (car pair) (cdr pair) pv))))))))))

(defun %dynamic-array-extra-members (actions parameters property-values members)
  "The extra member data the :array actions add to the representation: each selected member
copied at k * spacing along the driving parameter's (unit) direction, for k = 1 .. count,
where count = floor of the parameter's (value - base) over the action's :spacing. MEMBERS
is the (already move/rotate/flip/scale-transformed) member vector; the copies are made from
those transformed members. Returns a list of member-data alists (empty when no :array
action contributes)."
  (let ((extra '()))
    (dolist (action actions (nreverse extra))
      (when (eq (getf action :type) :array)
        (let* ((pname (getf action :parameter))
               (param (find pname parameters
                            :key (lambda (p) (getf p :name)) :test #'string-equal))
               (spacing (getf action :spacing)))
          (when (and param (realp spacing) (> (abs spacing) 1d-12))
            (let* ((base (or (getf param :base) 0.0d0))
                   (cell (assoc pname property-values :test #'string-equal))
                   (value (if cell (cdr cell) (or (getf param :value) base)))
                   (dist (- value base))
                   (dir (or (getf param :direction) '(1.0d0 0.0d0)))
                   (len (sqrt (+ (* (first dir) (first dir)) (* (second dir) (second dir)))))
                   (count (if (> len 1d-12) (floor (/ dist spacing)) 0)))
              (when (plusp count)
                (let ((ux (/ (first dir) len)) (uy (/ (second dir) len)))
                  (dolist (i (getf action :selection))
                    (when (and (integerp i) (< -1 i (length members)))
                      (loop for k from 1 to count do
                        (push (%translate-member-data
                               (aref members i)
                               (list (* k spacing ux) (* k spacing uy)))
                              extra)))))))))))))

(defun %instantiate-dynamic-block (host name property-values)
  "Instantiate dynamic block NAME for PROPERTY-VALUES (an alist (param-name . value)):
build an anonymous *U representation block whose base members have the block's :move
actions applied, record its :effective-name as NAME, and return the representation
block name. Returns NIL when NAME is not a dynamic block."
  (let ((descriptor (%dynamic-block-descriptor host name)))
    (when descriptor
      (let* ((parameters (getf descriptor :parameters))
             (actions (getf descriptor :actions))
             ;; A :lookup parameter's value selects a table row that drives the other
             ;; parameters, so resolve the lookup tables first and let every action below
             ;; see the augmented property values.
             (property-values (%apply-lookup-tables parameters property-values))
             (members (coerce (%block-member-snapshot host name) 'vector))
             (anon (%allocate-anonymous-block-name host)))
        (dolist (action actions)
          (when (eq (getf action :type) :move)
            (let* ((pname (getf action :parameter))
                   (param (find pname parameters
                                :key (lambda (p) (getf p :name)) :test #'string-equal))
                   (vec (and param (%dynamic-move-vector param property-values))))
              (when (and param vec)
                (dolist (i (getf action :selection))
                  (when (and (integerp i) (< -1 i (length members)))
                    (setf (aref members i)
                          (%translate-member-data (aref members i) vec))))))))
        (dolist (action actions)
          (when (eq (getf action :type) :rotate)
            (let* ((pname (getf action :parameter))
                   (param (find pname parameters
                                :key (lambda (p) (getf p :name)) :test #'string-equal))
                   (angle (and param (%dynamic-rotation-angle param property-values)))
                   (center (or (and param (getf param :location)) '(0.0d0 0.0d0))))
              (when (and param angle (not (zerop angle)))
                (dolist (i (getf action :selection))
                  (when (and (integerp i) (< -1 i (length members)))
                    (setf (aref members i)
                          (%rotate-member-data (aref members i) angle center))))))))
        (dolist (action actions)
          (when (eq (getf action :type) :flip)
            (let* ((pname (getf action :parameter))
                   (param (find pname parameters
                                :key (lambda (p) (getf p :name)) :test #'string-equal)))
              (when (and param (%dynamic-flipped-p param property-values))
                (let ((axis-point (or (getf param :axis-point) '(0.0d0 0.0d0)))
                      (axis-dir (or (getf param :axis-direction) '(1.0d0 0.0d0))))
                  (dolist (i (getf action :selection))
                    (when (and (integerp i) (< -1 i (length members)))
                      (setf (aref members i)
                            (%mirror-member-data (aref members i) axis-point axis-dir)))))))))
        (dolist (action actions)
          (when (eq (getf action :type) :scale)
            (let* ((pname (getf action :parameter))
                   (param (find pname parameters
                                :key (lambda (p) (getf p :name)) :test #'string-equal))
                   (factor (and param (%dynamic-scale-factor param property-values)))
                   (center (or (and param (getf param :location)) '(0.0d0 0.0d0))))
              (when (and param factor (/= factor 1.0d0))
                (dolist (i (getf action :selection))
                  (when (and (integerp i) (< -1 i (length members)))
                    (setf (aref members i)
                          (%scale-member-data (aref members i) factor center))))))))
        (dolist (action actions)
          (when (eq (getf action :type) :stretch)
            (let* ((pname (getf action :parameter))
                   (param (find pname parameters
                                :key (lambda (p) (getf p :name)) :test #'string-equal))
                   (vec (and param (%dynamic-move-vector param property-values)))
                   (frame (getf action :frame)))
              (when (and param vec frame (= (length frame) 4))
                (dolist (i (getf action :selection))
                  (when (and (integerp i) (< -1 i (length members)))
                    (setf (aref members i)
                          (%stretch-member-data (aref members i) vec frame))))))))
        ;; Alignment: an :alignment parameter rotates the WHOLE block (every member, no
        ;; :selection and no action) about its :base by (value - base-angle). It is the
        ;; outermost orientation, applied after the per-selection actions above.
        (dolist (param parameters)
          (when (eq (getf param :type) :alignment)
            (let ((angle (%dynamic-alignment-angle param property-values))
                  (center (or (getf param :base) '(0.0d0 0.0d0))))
              (when (and angle (not (zerop angle)))
                (dotimes (i (length members))
                  (setf (aref members i)
                        (%rotate-member-data (aref members i) angle center)))))))
        (let ((header (list (cons 0 "BLOCK") (cons 2 anon)
                            (cons 70 1)   ; bit 0 = anonymous block
                            (cons 10 (list 0.0d0 0.0d0 0.0d0)))))
          (cador-add-table-record host (make-symbol-table-record
                                        :kind :block-record :name anon :data header))
          (clautolisp.drawing:add-block (cador-active-drawing host) anon header))
        ;; Visibility: members hidden in the current state are dropped from the
        ;; representation (indices are into the pre-exclusion MEMBERS vector, so the
        ;; :move SELECTION indices above stay valid).
        (let ((hidden (%dynamic-hidden-members actions parameters property-values)))
          (loop for data across members
                for i from 0
                unless (member i hidden :test #'eql)
                  do (clautolisp.drawing:add-entity
                      (cador-active-drawing host) data :block anon)))
        ;; Array: the :array actions add copies of their selected members along the
        ;; parameter direction (new entities, not transforms of the base indices).
        (dolist (data (%dynamic-array-extra-members actions parameters property-values members))
          (clautolisp.drawing:add-entity (cador-active-drawing host) data :block anon))
        (setf (gethash anon (cador-dynamic-blocks host))
              (list :parameters (%apply-property-values parameters property-values)
                    :actions actions :effective-name name))
        anon))))

(defun %dynamic-block-properties (host name)
  "The dynamic-block property list of NAME as an alist (param-name . value), using the
stored value (or the base). NIL when NAME is not a dynamic block. The model behind vlax
GetDynamicBlockProperties."
  (let ((descriptor (%dynamic-block-descriptor host name)))
    (when descriptor
      (mapcar (lambda (p)
                (cons (getf p :name) (or (getf p :value) (getf p :base) 0.0d0)))
              (getf descriptor :parameters)))))

;;;; User-facing authoring path (deferred-cadgui-dynamic-blocks). CLAL-DYNBLOCK /
;;;; CLAL-DYNINSERT let a user author and instantiate a dynamic block from
;;;; (command ...) by passing the descriptor plists / property alist as string
;;;; arguments, so the model above is reachable without the (deferred) block editor.

(defun %dynblock-read-descriptor (token)
  "Read descriptor TOKEN (a string) into a Lisp object with a RESTRICTED reader --
*read-eval* nil, the keyword package, double floats -- so a dynamic-block descriptor
(plists / alists of keywords, strings, numbers and lists; see the file header) reads with
no evaluation. Returns the object, or :error on a read failure."
  (handler-case
      (let ((*read-eval* nil)
            (*package* (find-package :keyword))
            (*read-default-float-format* 'double-float))
        (values (read-from-string token)))
    (error () :error)))

(defun %cmd-dynblock (host tokens)
  "CLAL-DYNBLOCK <blockname> <parameters> <actions>: mark block <blockname> a dynamic block
from two descriptor strings read as the :parameters and :actions plists documented in this
file's header (identity-mapped into the model via %define-dynamic-block). The block's
geometry is defined separately (BEDIT / BLOCK / entmake); this attaches the parameters and
actions. Best driven from (command \"CLAL-DYNBLOCK\" name params actions) with pre-formed
string arguments. A malformed descriptor is a no-op. Returns the unconsumed tokens."
  (let ((name (first tokens)))
    (when (and (stringp name) (plusp (length name)))
      (pop tokens)
      (let ((params (%dynblock-read-descriptor (or (first tokens) ""))))
        (when (first tokens) (pop tokens))
        (let ((actions (%dynblock-read-descriptor (or (first tokens) ""))))
          (when (first tokens) (pop tokens))
          (when (and (listp params) (not (eq params :error))
                     (listp actions) (not (eq actions :error)))
            (%define-dynamic-block host name :parameters params :actions actions))))))
  tokens)

(define-cador-command "CLAL-DYNBLOCK" '%cmd-dynblock)

(defun %cmd-dyninsert (host tokens)
  "CLAL-DYNINSERT <blockname> <property-values> [<x> <y>]: instantiate dynamic block
<blockname> with the <property-values> alist ((name . value) ...) read as a Lisp list,
producing its anonymous *U representation, and INSERT that at (X Y) (default 0,0). A
non-dynamic block or a malformed alist is a no-op. Returns the unconsumed tokens."
  (let ((name (first tokens)))
    (when (and (stringp name) (plusp (length name)))
      (pop tokens)
      (let ((props (%dynblock-read-descriptor (or (first tokens) ""))))
        (when (first tokens) (pop tokens))
        (when (and (listp props) (not (eq props :error)))
          (let ((x 0d0) (y 0d0))
            (let ((px (%command-token-number (first tokens))))
              (when px
                (setf x (%num px)) (pop tokens)
                (let ((py (%command-token-number (first tokens))))
                  (when py (setf y (%num py)) (pop tokens)))))
            (let ((rep (%instantiate-dynamic-block host name props)))
              (when rep
                (%command-entity
                 host
                 (list (cons 0 "INSERT") (cons 100 "AcDbEntity")
                       (cons 8 (%current-layer-name host))
                       (cons 100 "AcDbBlockReference") (cons 2 rep)
                       (cons 10 (list x y 0d0)))))))))))
  tokens)

(define-cador-command "CLAL-DYNINSERT" '%cmd-dyninsert)

;;;; Persistence (deferred-cadgui-dynamic-blocks-residual-cases). The descriptor lives
;;;; in the in-memory dynamic-blocks table; it is flushed into the drawing on save and
;;;; rebuilt on open, as an XRECORD under the block's BLOCK_RECORD extension dictionary
;;;; -- the layer-states.lisp seam (a per-document structure persisted as objects, which
;;;; the OBJECTS section round-trips losslessly). This is clautolisp's OWN round-trip
;;;; (cador to cador, DXF and -- through the same OBJECTS seam -- DWG): AutoCAD's native
;;;; AcDbEvalGraph / AcDbBlockRepresentation binary form is NOT written, so a vendor does
;;;; not read this back as a dynamic block. The *U representation blocks carry a
;;;; descriptor too (:effective-name), so their EffectiveName survives the round-trip.

(defparameter +dynamic-block-dictionary-key+ "CLAL_DYNAMIC_BLOCK"
  "The key, under a block record's extension dictionary, of the XRECORD that stores the
block's dynamic-block descriptor.")

(defun %dynblock-persist-print (descriptor)
  "Serialize DESCRIPTOR (a dynamic-block plist) to a string. Printed in a CL-using
package (not the keyword package of %dynblock-read-descriptor, which would read a bare
NIL back as the keyword :NIL and corrupt :effective-name), so keywords print with their
colon and NIL / numbers / strings / lists round-trip faithfully through
%dynblock-persist-read."
  (let ((*package* (find-package '#:clautolisp.cador))
        (*read-default-float-format* 'double-float)
        (*print-readably* nil) (*print-escape* t) (*print-circle* nil)
        (*print-pretty* nil) (*print-length* nil) (*print-level* nil)
        (*print-gensym* nil))
    (prin1-to-string descriptor)))

(defun %dynblock-persist-read (string)
  "Read back a descriptor serialized by %dynblock-persist-print: *read-eval* nil, a
CL-using package so NIL / T read as themselves, double floats. A list, or :error."
  (handler-case
      (let ((*read-eval* nil)
            (*package* (find-package '#:clautolisp.cador))
            (*read-default-float-format* 'double-float))
        (let ((object (read-from-string string)))
          (if (listp object) object :error)))
    (error () :error)))

(defun %dynblock-string-chunks (string)
  "STRING split into <=255-character pieces, in order (DXF string groups are safest at or
below 255 characters, so a long descriptor is stored as several code-1 groups)."
  (if (zerop (length string))
      (list "")
      (loop for start from 0 below (length string) by 255
            collect (subseq string start (min (length string) (+ start 255))))))

(defun %persist-one-dynamic-block (host name descriptor)
  "Write DESCRIPTOR for block NAME into its BLOCK_RECORD extension dictionary as the
XRECORD +dynamic-block-dictionary-key+ (chunked code-1 strings). No-op when NAME has no
block record. The cador extension-dictionary cache is live during a save, so
%ensure-extension-dictionary is used here (the load path reads the record pointer
directly, as a freshly-read block record's xdict is not cached)."
  (let ((owner (%extension-dictionary-owner-handle host (list :block-record name))))
    (when owner
      (let ((xdict (%ensure-extension-dictionary host owner)))
        (when xdict
          (%add-dictionary-object host xdict +dynamic-block-dictionary-key+ (%xrecord-dxf))
          (let ((xrecord (safe-find-entity
                          (cador-active-drawing host)
                          (%dictionary-entry host xdict +dynamic-block-dictionary-key+))))
            (when xrecord
              (setf (entity-handle-data xrecord)
                    (append (ldiff (entity-handle-data xrecord) (%xrecord-pairs xrecord))
                            (mapcar (lambda (chunk) (cons 1 chunk))
                                    (%dynblock-string-chunks
                                     (%dynblock-persist-print descriptor))))))))))))

(defun %persist-dynamic-blocks (host drawing)
  "Flush every descriptor of DRAWING's document-session dynamic-blocks table into the
drawing (called at save with DRAWING active). A no-op when there are none."
  (declare (ignore drawing))
  (maphash (lambda (name descriptor) (%persist-one-dynamic-block host name descriptor))
           (cador-dynamic-blocks host)))

(defun %block-xdict-handle-of-record (host name)
  "Block NAME's extension dictionary handle, read straight from its record's
{ACAD_XDICTIONARY (360 . handle) group (NOT the cador cache, so it works for a freshly
read drawing), or NIL."
  (let ((record (cador-find-table-record host :block-record name)))
    (when record
      (loop for tail on (symbol-table-record-data record)
            for pair = (car tail)
            when (and (consp pair) (eql 102 (car pair))
                      (equal (cdr pair) "{ACAD_XDICTIONARY"))
              return (cdr (assoc 360 (cdr tail)))))))

(defun %load-one-dynamic-block (host name)
  "Read block NAME's stored descriptor from its extension dictionary, or NIL."
  (let ((xdict (%block-xdict-handle-of-record host name)))
    (when (and xdict (%live-handle-p host xdict))
      (let* ((entry (cdr (assoc +dynamic-block-dictionary-key+
                                (%dictionary-entries host xdict) :test #'string-equal)))
             (xrecord (and entry (safe-find-entity (cador-active-drawing host) entry))))
        (when xrecord
          (let* ((string (apply #'concatenate 'string
                                (loop for pair in (%xrecord-pairs xrecord)
                                      when (eql 1 (car pair)) collect (cdr pair))))
                 (descriptor (%dynblock-persist-read string)))
            (and (listp descriptor) (not (eq descriptor :error)) descriptor)))))))

(defun %load-dynamic-blocks (host drawing)
  "Rebuild the document-session dynamic-blocks table from DRAWING's block-record
extension dictionaries (called at open with DRAWING active)."
  (declare (ignore drawing))
  (let ((table (cador-dynamic-blocks host)) (names '()))
    (clautolisp.drawing:map-blocks (lambda (name header) (declare (ignore header))
                                     (push name names))
                                   (cador-active-drawing host))
    (dolist (name names)
      (let ((descriptor (%load-one-dynamic-block host name)))
        (when descriptor (setf (gethash name table) descriptor))))))

;;;; Parameter grips (deferred-cadgui-dynamic-blocks-residual-cases). A dynamic-block
;;;; reference exposes one grip per continuous-drag parameter -- POINT, LINEAR, ROTATION or
;;;; POLAR; dragging a grip sets that parameter's value and re-instantiates the reference -- a
;;;; new *U representation, with the insert's block swapped to it. The grip geometry (where the
;;;; handle sits) is %parameter-grip-offset and the drag-to-value inverse is
;;;; %dynamic-grip-new-value, each dispatched on the parameter :type: a POINT grip is its value
;;;; point; a LINEAR grip is :grip-base + :direction * :value (value = the drag projected onto
;;;; :direction); a ROTATION grip is a handle at :grip-radius and the :value angle about
;;;; :location (value = the angle to the destination); a POLAR grip is :grip-base + :value
;;;; resolved (value = the destination's distance and angle). The DISCRETE-state grips (flip,
;;;; visibility, lookup) are a click-to-cycle interaction, not a drag to a point, and stay
;;;; deferred. Headless: the grip geometry and the drag are driven by scripted points in tests
;;;; (CLAL-DYNGRIP); the GUI read side is cadgui-dynamic-grip-points.

(defun %dynamic-reference-descriptor (host entity)
  "For an INSERT ENTITY whose block is a dynamic block or its *U representation,
(values PARENT PARAMETERS BLOCK BASE): the dynamic parent name, the parameters with their
current values, the inserted block name, and the insert base point (X Y). NIL when ENTITY
is not such an insert."
  (when (and entity (eq (entity-handle-kind entity) :insert))
    (let* ((block (%entity-group-value entity 2))
           (descriptor (and (stringp block) (%dynamic-block-descriptor host block))))
      (when descriptor
        (let ((base (%entity-group-value entity 10)))
          (values (or (getf descriptor :effective-name) block)
                  (getf descriptor :parameters)
                  block
                  (if (consp base)
                      (list (%num (first base)) (%num (second base)))
                      (list 0.0d0 0.0d0))))))))

(defun %point-parameter-value (parameter)
  "The current 2D value point (X Y) of a :point PARAMETER (its :value, else :base), or NIL
when PARAMETER is not a point parameter with a point value."
  (when (eq (getf parameter :type) :point)
    (let ((v (or (getf parameter :value) (getf parameter :base))))
      (when (consp v) (list (%num (first v)) (%num (second v)))))))

(defun %linear-parameter-grip-offset (parameter)
  "The block-coordinate grip offset (DX DY) of a :linear PARAMETER from the insert base: its
:grip-base (default (0 0)) plus :direction (default (1 0)) scaled by the current scalar
:value (default :base, default 0) -- the moving end of the linear distance. NIL when
PARAMETER is not a linear parameter."
  (when (eq (getf parameter :type) :linear)
    (let* ((gb (or (getf parameter :grip-base) '(0.0d0 0.0d0)))
           (dir (or (getf parameter :direction) '(1.0d0 0.0d0)))
           (base (or (getf parameter :base) 0.0d0))
           (value (or (getf parameter :value) base)))
      (list (+ (%num (first gb)) (* (%num value) (%num (first dir))))
            (+ (%num (second gb)) (* (%num value) (%num (second dir))))))))

(defun %rotation-parameter-grip-offset (parameter)
  "The block-coordinate grip offset (DX DY) of a :rotation PARAMETER from the insert base: its
:location (the rotation centre, default (0 0)) plus a handle at radius :grip-radius (default
1) and the current :value angle (degrees, default :base). NIL when PARAMETER is not a rotation
parameter."
  (when (eq (getf parameter :type) :rotation)
    (let* ((loc (or (getf parameter :location) '(0.0d0 0.0d0)))
           (r (%num (or (getf parameter :grip-radius) 1.0d0)))
           (base (or (getf parameter :base) 0.0d0))
           (value (%num (or (getf parameter :value) base)))
           (rad (* value (/ pi 180.0d0))))
      (list (+ (%num (first loc)) (* r (cos rad)))
            (+ (%num (second loc)) (* r (sin rad)))))))

(defun %polar-parameter-grip-offset (parameter)
  "The block-coordinate grip offset (DX DY) of a :polar PARAMETER from the insert base: its
:grip-base (default (0 0)) plus the current :value (distance angle-degrees, default
(:base-distance :base-angle)) resolved to a vector. NIL when PARAMETER is not a polar
parameter."
  (when (eq (getf parameter :type) :polar)
    (let* ((gb (or (getf parameter :grip-base) '(0.0d0 0.0d0)))
           (value (or (getf parameter :value)
                      (list (or (getf parameter :base-distance) 0.0d0)
                            (or (getf parameter :base-angle) 0.0d0))))
           (d (%num (first value))) (a (%num (second value)))
           (rad (* a (/ pi 180.0d0))))
      (list (+ (%num (first gb)) (* d (cos rad)))
            (+ (%num (second gb)) (* d (sin rad)))))))

(defun %alignment-parameter-grip-offset (parameter)
  "The block-coordinate grip offset (DX DY) of an :alignment PARAMETER from the insert base:
its :base (the alignment point, default (0 0)) plus a handle at radius :grip-radius (default
1) and the current alignment :value angle (degrees, default :base-angle). NIL when PARAMETER
is not an alignment parameter."
  (when (eq (getf parameter :type) :alignment)
    (let* ((base (or (getf parameter :base) '(0.0d0 0.0d0)))
           (r (%num (or (getf parameter :grip-radius) 1.0d0)))
           (base-angle (%num (or (getf parameter :base-angle) 0.0d0)))
           (value (%num (or (getf parameter :value) base-angle)))
           (rad (* value (/ pi 180.0d0))))
      (list (+ (%num (first base)) (* r (cos rad)))
            (+ (%num (second base)) (* r (sin rad)))))))

(defun %parameter-grip-offset (parameter)
  "The block-coordinate grip offset (DX DY) of PARAMETER from the insert base, or NIL when
PARAMETER carries no draggable grip. A :point parameter's grip is its value point; a :linear
parameter's grip is :grip-base + :direction * :value; a :rotation parameter's grip is a handle
at :grip-radius and the :value angle about :location; a :polar parameter's grip is :grip-base
plus the :value (distance, angle) resolved to a vector; an :alignment parameter's grip is a
handle at :grip-radius and the :value angle about :base."
  (case (getf parameter :type)
    (:point (%point-parameter-value parameter))
    (:linear (%linear-parameter-grip-offset parameter))
    (:rotation (%rotation-parameter-grip-offset parameter))
    (:polar (%polar-parameter-grip-offset parameter))
    (:alignment (%alignment-parameter-grip-offset parameter))
    (t nil)))

(defun %dynamic-grip-new-value (parameter base dx dy)
  "The new :value PARAMETER takes when its grip is dragged to the world point (DX DY), given
the insert BASE (X Y):
  :point    -- the destination in insert coordinates (a 2D point).
  :linear   -- the signed distance of the destination from :grip-base along :direction
               (a scalar, the drag projected onto the direction).
  :rotation -- the angle (degrees, 0..360) from :location to the destination: the grip
               points its handle at the destination.
  :polar    -- the (distance angle-degrees) of the destination relative to :grip-base.
  :alignment -- the angle (degrees, 0..360) from :base to the destination: the grip points
               the block's alignment direction at the destination."
  (case (getf parameter :type)
    (:point (list (- dx (first base)) (- dy (second base))))
    (:linear
     (let* ((gb (or (getf parameter :grip-base) '(0.0d0 0.0d0)))
            (dir (or (getf parameter :direction) '(1.0d0 0.0d0)))
            (dxx (%num (first dir))) (dyy (%num (second dir)))
            (len2 (+ (* dxx dxx) (* dyy dyy)))
            (rx (- dx (first base) (%num (first gb))))
            (ry (- dy (second base) (%num (second gb)))))
       (if (zerop len2) 0.0d0 (/ (+ (* rx dxx) (* ry dyy)) len2))))
    (:rotation
     (let* ((loc (or (getf parameter :location) '(0.0d0 0.0d0)))
            (rx (- dx (first base) (%num (first loc))))
            (ry (- dy (second base) (%num (second loc)))))
       (if (and (zerop rx) (zerop ry))
           (%num (or (getf parameter :value) (getf parameter :base) 0.0d0))
           (mod (* (atan ry rx) (/ 180.0d0 pi)) 360.0d0))))
    (:polar
     (let* ((gb (or (getf parameter :grip-base) '(0.0d0 0.0d0)))
            (rx (- dx (first base) (%num (first gb))))
            (ry (- dy (second base) (%num (second gb))))
            (d (sqrt (+ (* rx rx) (* ry ry))))
            (a (if (and (zerop rx) (zerop ry)) 0.0d0
                   (mod (* (atan ry rx) (/ 180.0d0 pi)) 360.0d0))))
       (list d a)))
    (:alignment
     (let* ((al (or (getf parameter :base) '(0.0d0 0.0d0)))
            (rx (- dx (first base) (%num (first al))))
            (ry (- dy (second base) (%num (second al)))))
       (if (and (zerop rx) (zerop ry))
           (%num (or (getf parameter :value) (getf parameter :base-angle) 0.0d0))
           (mod (* (atan ry rx) (/ 180.0d0 pi)) 360.0d0))))
    (t (or (getf parameter :value) (getf parameter :base)))))

(defun cador-dynamic-parameter-grips (host entity)
  "The parameter grips of the dynamic-block reference ENTITY as (PARAM-NAME X Y) in world
coordinates: one per POINT, LINEAR, ROTATION, POLAR or ALIGNMENT parameter, at the insert base
plus the parameter's grip offset (see %parameter-grip-offset). NIL when ENTITY is not a
dynamic-block reference."
  (multiple-value-bind (parent parameters block base)
      (%dynamic-reference-descriptor host entity)
    (declare (ignore parent block))
    (when parameters
      (loop for p in parameters
            for off = (%parameter-grip-offset p)
            when off
              collect (list (getf p :name)
                            (+ (first base) (first off))
                            (+ (second base) (second off)))))))

(defun %nearest-dynamic-grip (grips px py)
  "The (PARAM-NAME X Y) grip of GRIPS nearest the point (PX PY), or NIL."
  (let ((best nil) (bestd nil))
    (dolist (g grips best)
      (let ((d (+ (expt (- (second g) px) 2) (expt (- (third g) py) 2))))
        (when (or (null bestd) (< d bestd)) (setf best g bestd d))))))

(defun %lookup-governed-parameter-names (parameters property-values)
  "The names of parameters driven by a :lookup table in PARAMETERS, given PROPERTY-VALUES (so
each lookup's selected row is known). Such a parameter is omitted from an explicit
property-value list so the lookup can set it (%apply-lookup-tables skips a target already
supplied)."
  (let ((names '()))
    (dolist (p parameters names)
      (when (eq (getf p :type) :lookup)
        (let* ((val (%dynamic-lookup-value p property-values))
               (row (and val (assoc val (getf p :table)
                                    :test (lambda (a b)
                                            (if (and (stringp a) (stringp b))
                                                (string-equal a b) (eql a b)))))))
          (dolist (entry (rest row))
            (pushnew (car entry) names :test #'string-equal)))))))

(defun %reinstantiate-reference-with (host entity param-name new-value)
  "Re-instantiate the dynamic-block reference ENTITY with PARAM-NAME set to NEW-VALUE (every
other parameter keeping its current value) and swap ENTITY's block (group 2) to the new *U
representation. Returns the new representation name, or NIL when ENTITY is not a dynamic
reference. The shared commit step behind both the parameter-grip drag and the discrete-state
set. A parameter driven by a lookup table (for the lookup's current/new row) is NOT passed
explicitly -- unless it is itself the changed parameter -- so the lookup drives it."
  (multiple-value-bind (parent parameters block base)
      (%dynamic-reference-descriptor host entity)
    (declare (ignore block base))
    (when (and parent parameters)
      (let* ((current (loop for p in parameters
                            collect (cons (getf p :name)
                                          (if (string-equal (getf p :name) param-name)
                                              new-value
                                              (or (getf p :value) (getf p :base))))))
             (governed (%lookup-governed-parameter-names parameters current))
             (property-values
               (remove-if (lambda (cell)
                            (and (member (car cell) governed :test #'string-equal)
                                 (not (string-equal (car cell) param-name))))
                          current))
             (rep (%instantiate-dynamic-block host parent property-values)))
        (when rep
          (%entity-set-group entity 2 rep)
          (%note-entity-modified entity)
          rep)))))

(defun %drag-dynamic-grip (host entity pick dest)
  "Set the parameter whose grip is nearest PICK to the value DEST implies for it (see
%dynamic-grip-new-value), then re-instantiate the reference and swap ENTITY's block to the
new *U representation. Returns the new representation name, or NIL when there is no grip to
drag."
  (multiple-value-bind (parent parameters block base)
      (%dynamic-reference-descriptor host entity)
    (declare (ignore block))
    (when (and parent parameters (consp pick))
      (let* ((grips (cador-dynamic-parameter-grips host entity))
             (grip (%nearest-dynamic-grip grips (%num (first pick)) (%num (second pick)))))
        (when grip
          (let* ((dp (%3d dest)) (dx (%num (first dp))) (dy (%num (second dp)))
                 (dragged (find (first grip) parameters
                                :key (lambda (p) (getf p :name)) :test #'string-equal))
                 (new-value (%dynamic-grip-new-value dragged base dx dy)))
            (%reinstantiate-reference-with host entity (first grip) new-value)))))))

(defun %cmd-dyngrip (host tokens)
  "CLAL-DYNGRIP <reference> <destination>: drag the dynamic-block parameter grip nearest
the pick on <reference> to <destination>, setting that parameter's value from the destination
(point, linear, rotation or polar -- see %dynamic-grip-new-value) and re-instantiating the
reference. A clautolisp extension -- the parameter-grip edit the GUI drives as
(command \"CLAL-DYNGRIP\" (entsel) (getpoint)). A non-dynamic reference, or one with no
draggable parameter grip, is a no-op. Returns the unconsumed tokens."
  (multiple-value-bind (entity pick)
      (if (%entsel-token-p (first tokens))
          (%entsel-entity host (first tokens))
          (let ((p (%command-token-point (first tokens))))
            (values (and p (%pick-entity host p)) p)))
    (when (and entity pick)
      (pop tokens)
      (let ((dest (%command-token-point (first tokens))))
        (when dest
          (pop tokens)
          (%drag-dynamic-grip host entity pick dest))))
    tokens))

(define-cador-command "CLAL-DYNGRIP" '%cmd-dyngrip)

;;;; Discrete-state grips (deferred-cadgui-dynamic-blocks-residual-cases). Flip, visibility
;;;; and lookup parameters are not dragged to a point: they pick a value from a fixed set (a
;;;; flip toggles 0/1, a visibility parameter selects one of its :states, a lookup parameter
;;;; selects one of its :table keys -- which in turn drives other parameters). The read side
;;;; cador-dynamic-discrete-grips lists them with their current value, their choices and a
;;;; grip position, so the GUI can draw a flip arrow or a state dropdown; the write side is the
;;;; CLAL-DYNSTATE command, which sets a named discrete parameter's value and re-instantiates
;;;; (%reinstantiate-reference-with, shared with the parameter-grip drag). The GUI read side
;;;; is cadgui-dynamic-discrete-grips.

(defun %discrete-parameter-p (parameter)
  "True when PARAMETER is a discrete-state parameter -- :flip, :visibility or :lookup."
  (member (getf parameter :type) '(:flip :visibility :lookup)))

(defun %discrete-parameter-choices (parameter)
  "The list of values a discrete PARAMETER can take: a :flip parameter its two states (its
:base and the other of 0/1), a :visibility parameter its :states, a :lookup parameter its
:table keys. NIL when PARAMETER is not discrete."
  (case (getf parameter :type)
    (:flip (let ((base (or (getf parameter :base) 0)))
             (list base (if (eql base 0) 1 0))))
    (:visibility (copy-list (getf parameter :states)))
    (:lookup (mapcar #'first (getf parameter :table)))
    (t nil)))

(defun %discrete-parameter-current-value (parameter)
  "The current value of a discrete PARAMETER (what a grip would show as selected)."
  (case (getf parameter :type)
    (:flip (or (getf parameter :value) (getf parameter :base) 0))
    (:visibility (%dynamic-visibility-state parameter nil))
    (:lookup (or (getf parameter :value) (first (%discrete-parameter-choices parameter))))
    (t nil)))

(defun %discrete-parameter-grip-offset (parameter)
  "The block-coordinate grip offset (DX DY) of a discrete PARAMETER from the insert base: a
:flip parameter's :axis-point (the reflection-line point, default (0 0)); a :visibility or
:lookup parameter's :grip-base (default (0 0))."
  (let ((p (case (getf parameter :type)
             (:flip (or (getf parameter :axis-point) '(0.0d0 0.0d0)))
             ((:visibility :lookup) (or (getf parameter :grip-base) '(0.0d0 0.0d0)))
             (t nil))))
    (when p (list (%num (first p)) (%num (second p))))))

(defun cador-dynamic-discrete-grips (host entity)
  "The discrete-state grips of the dynamic-block reference ENTITY as
(PARAM-NAME TYPE CURRENT-VALUE CHOICES X Y): one per flip / visibility / lookup parameter,
with its current value, the list of values it may take, and the grip position in world
coordinates. The GUI draws a flip arrow or a state dropdown from these; CLAL-DYNSTATE is the
write side. NIL when ENTITY is not a dynamic-block reference."
  (multiple-value-bind (parent parameters block base)
      (%dynamic-reference-descriptor host entity)
    (declare (ignore parent block))
    (when parameters
      (loop for p in parameters
            when (%discrete-parameter-p p)
              collect (let ((off (%discrete-parameter-grip-offset p)))
                        (list (getf p :name)
                              (getf p :type)
                              (%discrete-parameter-current-value p)
                              (%discrete-parameter-choices p)
                              (+ (first base) (first off))
                              (+ (second base) (second off))))))))

(defun %coerce-discrete-value (parameter raw)
  "RAW (a command token string) interpreted as a value of the discrete PARAMETER: an INTEGER
for :flip (the flip states are integers 0/1 -- %command-token-number yields a double-float,
so round it, else EQL against the integer choices would fail), the string itself for
:visibility / :lookup. NIL when PARAMETER is not discrete or RAW is not a flip number."
  (case (getf parameter :type)
    (:flip (let ((n (%command-token-number raw))) (and n (round n))))
    ((:visibility :lookup) raw)
    (t nil)))

(defun %set-dynamic-parameter (host entity param-name value)
  "Set the discrete parameter PARAM-NAME of the dynamic-block reference ENTITY to VALUE and
re-instantiate the reference. VALUE must be one of the parameter's choices (string-equal for
a visibility/lookup state, eql for a flip value). Returns the new representation name, or NIL
when PARAM-NAME is not a discrete parameter of ENTITY or VALUE is not one of its choices."
  (multiple-value-bind (parent parameters block base)
      (%dynamic-reference-descriptor host entity)
    (declare (ignore parent block base))
    (when parameters
      (let ((param (find param-name parameters
                         :key (lambda (p) (getf p :name)) :test #'string-equal)))
        (when (and param (%discrete-parameter-p param))
          (let ((choices (%discrete-parameter-choices param)))
            (when (member value choices
                          :test (if (eq (getf param :type) :flip) #'eql #'equal))
              (%reinstantiate-reference-with host entity param-name value))))))))

(defun %cmd-dynstate (host tokens)
  "CLAL-DYNSTATE <reference> <parameter> <value>: set the discrete-state parameter <parameter>
of <reference> to <value> (a flip 0/1, a visibility state, or a lookup key) and re-instantiate
the reference, swapping its block to the new *U representation. A clautolisp extension -- the
discrete-grip edit the GUI drives from a flip arrow or a state dropdown. A non-dynamic
reference, an unknown or non-discrete parameter, or a value outside the parameter's choices is
a no-op. Returns the unconsumed tokens."
  (multiple-value-bind (entity pick)
      (if (%entsel-token-p (first tokens))
          (%entsel-entity host (first tokens))
          (let ((p (%command-token-point (first tokens))))
            (values (and p (%pick-entity host p)) p)))
    (declare (ignore pick))
    (when entity
      (pop tokens)
      (let ((param-name (first tokens)))
        (when (and (stringp param-name) (plusp (length param-name)))
          (pop tokens)
          (let ((raw (first tokens)))
            (when raw
              (pop tokens)
              (multiple-value-bind (parent parameters) (%dynamic-reference-descriptor host entity)
                (declare (ignore parent))
                (let ((param (and parameters
                                  (find param-name parameters
                                        :key (lambda (p) (getf p :name)) :test #'string-equal))))
                  (when param
                    (%set-dynamic-parameter host entity param-name
                                            (%coerce-discrete-value param raw)))))))))))
  tokens)

(define-cador-command "CLAL-DYNSTATE" '%cmd-dynstate)
