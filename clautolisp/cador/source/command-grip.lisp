;;;; cador grip editing -- the CLAL-GRIPEDIT clautolisp extension command and
;;;; the entity grip-point model behind it (cadgui-action-layer.issue, design
;;;; point 1 "grips").
;;;;
;;;; Vendors edit grips interactively and expose no grip command; clautolisp
;;;; models grips explicitly so the cadgui grip gesture can route a grip stretch
;;;; through the one action layer, exactly like every other state mutation. A
;;;; grip has a ROLE that says how dragging it edits the entity:
;;;;
;;;;   :vertex  relocate the defining point under the grip (a line/polyline
;;;;            endpoint or vertex, a POINT) to the destination.
;;;;   :move    translate the whole entity by (destination - grip) -- the line
;;;;            midpoint grip, a circle/arc centre, a text/insert insertion.
;;;;   :radius  reset a circle/arc radius to the distance centre->destination
;;;;            (the quadrant grips).
;;;;
;;;; CLAL-GRIPEDIT <entity> <destination>: the entity comes from an ENTSEL whose
;;;; pick point also chooses the grip (the grip nearest the click); the
;;;; destination is where that grip is dragged. The cadgui :grip-stretch action
;;;; is simply (command "CLAL-GRIPEDIT" (entsel) (getpoint)), so the grip gesture
;;;; reuses the ordinary entsel + getpoint picks with no new canvas machinery.

(in-package #:clautolisp.cador)

(defun entity-grip-points (entity)
  "The grips of ENTITY as a list of (ROLE X Y): ROLE is :VERTEX, :MOVE or
:RADIUS (see the file header). NIL when ENTITY has no grips."
  (let ((kind (entity-handle-kind entity)))
    (case kind
      (:line
       (let ((a (%entity-group-value entity 10)) (b (%entity-group-value entity 11)))
         (when (and (consp a) (consp b))
           (let ((ax (%num (first a))) (ay (%num (second a)))
                 (bx (%num (first b))) (by (%num (second b))))
             (list (list :vertex ax ay)
                   (list :vertex bx by)
                   (list :move (* 0.5d0 (+ ax bx)) (* 0.5d0 (+ ay by))))))))
      (:lwpolyline
       ;; A :VERTEX grip on every vertex (a square), plus an :EDGE grip at every
       ;; segment midpoint (a triangle) -- dragging the edge grip translates both
       ;; its incident vertices (see %apply-grip). A CLOSED polyline also gets the
       ;; wrap edge (last vertex -> first).
       (let ((verts (loop for pair in (entity-handle-data entity)
                          when (and (consp pair) (group-code-equal-p (car pair) 10)
                                    (consp (cdr pair)))
                            collect (list (%num (first (cdr pair))) (%num (second (cdr pair))))))
             (closed (logtest 1 (or (%entity-group-value entity 70) 0))))
         (flet ((edge (a b) (list :edge (* 0.5d0 (+ (first a) (first b)))
                                       (* 0.5d0 (+ (second a) (second b))))))
           (append
            (loop for v in verts collect (list :vertex (first v) (second v)))
            (loop for (a b) on verts when b collect (edge a b))
            (when (and closed (>= (length verts) 2))
              (list (edge (car (last verts)) (first verts))))))))
      (:circle
       (let ((c (%entity-group-value entity 10))
             (r (%num (or (%entity-group-value entity 40) 0.0d0))))
         (when (consp c)
           (let ((cx (%num (first c))) (cy (%num (second c))))
             (list (list :move cx cy)
                   (list :radius (+ cx r) cy)
                   (list :radius cx (+ cy r))
                   (list :radius (- cx r) cy)
                   (list :radius cx (- cy r)))))))
      (:arc
       (let ((c (%entity-group-value entity 10))
             (r (%num (or (%entity-group-value entity 40) 0.0d0))))
         (when (consp c)
           (let ((cx (%num (first c))) (cy (%num (second c))))
             (list (list :move cx cy)
                   (list :radius (+ cx r) cy))))))
      (:point
       (let ((p (%entity-group-value entity 10)))
         (when (consp p) (list (list :vertex (%num (first p)) (%num (second p)))))))
      ((:text :mtext :attrib :attdef :insert)
       (let ((p (%entity-group-value entity 10)))
         (when (consp p) (list (list :move (%num (first p)) (%num (second p)))))))
      (t
       (let ((p (%entity-group-value entity 10)))
         (when (consp p) (list (list :move (%num (first p)) (%num (second p))))))))))

(defun %grip-nearest (entity pick)
  "The (ROLE X Y) grip of ENTITY nearest the picked point PICK, or NIL."
  (let ((grips (entity-grip-points entity)))
    (when (and grips (consp pick))
      (let ((px (%num (first pick))) (py (%num (second pick)))
            (best nil) (bestd nil))
        (dolist (g grips best)
          (let ((d (+ (expt (- (second g) px) 2) (expt (- (third g) py) 2))))
            (when (or (null bestd) (< d bestd)) (setf best g bestd d))))))))

(defun grip-at-point (entity px py tolerance)
  "The (ROLE X Y) grip of ENTITY whose handle is within TOLERANCE world units of
the point (PX PY), the nearest such, or NIL when no grip is within TOLERANCE.
The grip hit-test for a pick-box press: unlike %grip-nearest, which always
returns the closest grip however far, this gates on the box so a press that
misses every grip starts a normal pick rather than a grip drag
(cadgui-interactive-ux-pass1 B3d)."
  (let ((grips (entity-grip-points entity))
        (px (%num px)) (py (%num py))
        (tol2 (let ((t* (%num tolerance))) (* t* t*)))
        (best nil) (bestd nil))
    (dolist (g grips best)
      (let ((d (+ (expt (- (second g) px) 2) (expt (- (third g) py) 2))))
        (when (and (<= d tol2) (or (null bestd) (< d bestd)))
          (setf best g bestd d))))))

(defun %apply-grip (entity grip dest)
  "Move GRIP (ROLE X Y) of ENTITY to DEST (a point), by GRIP's role."
  (let ((role (first grip)) (gx (second grip)) (gy (third grip))
        (dx (%num (first dest))) (dy (%num (second dest))))
    (ecase role
      (:move (%entity-translate entity (- dx gx) (- dy gy) 0.0d0))
      (:edge
       ;; An LWPOLYLINE edge-midpoint grip: translate BOTH incident vertices by the
       ;; grip->dest delta, so the whole segment moves (its neighbours' other edges
       ;; follow). The incident vertices are the consecutive 10-group pair whose
       ;; midpoint is the grip (for a closed polyline, also the last->first pair).
       (let* ((ddx (- dx gx)) (ddy (- dy gy))
              (vpairs (loop for pair in (entity-handle-data entity)
                            when (and (consp pair) (group-code-equal-p (car pair) 10)
                                      (consp (cdr pair)))
                              collect pair)))
         (flet ((mid (p q) (list (* 0.5d0 (+ (%num (first (cdr p))) (%num (first (cdr q)))))
                                 (* 0.5d0 (+ (%num (second (cdr p))) (%num (second (cdr q)))))))
                (shift (pair) (let ((v (cdr pair)))
                                (setf (cdr pair)
                                      (if (cddr v)
                                          (list (+ (%num (first v)) ddx) (+ (%num (second v)) ddy)
                                                (%num (third v)))
                                          (list (+ (%num (first v)) ddx) (+ (%num (second v)) ddy)))))))
           (let ((edges (append (loop for (p q) on vpairs while q collect (cons p q))
                                (when (and (logtest 1 (or (%entity-group-value entity 70) 0))
                                           (>= (length vpairs) 2))
                                  (list (cons (car (last vpairs)) (first vpairs)))))))
             (dolist (e edges)
               (let ((m (mid (car e) (cdr e))))
                 (when (and (< (abs (- (first m) gx)) 1d-6) (< (abs (- (second m) gy)) 1d-6))
                   (shift (car e)) (shift (cdr e))
                   (return))))))))
      (:radius
       (let ((c (%entity-group-value entity 10)))
         (when (consp c)
           (%entity-set-group entity 40
                              (%vlen (list (- dx (%num (first c))) (- dy (%num (second c)))))))))
      (:vertex
       ;; Relocate the defining-point group (10/11) whose value is nearest the
       ;; grip -- on a LWPOLYLINE that is the one vertex the grip belongs to.
       (let ((best nil) (bestd nil))
         (dolist (pair (entity-handle-data entity))
           (when (and (consp pair)
                      (member (car pair) '(10 11) :test #'group-code-equal-p)
                      (consp (cdr pair)))
             (let ((d (+ (expt (- (%num (first (cdr pair))) gx) 2)
                         (expt (- (%num (second (cdr pair))) gy) 2))))
               (when (or (null bestd) (< d bestd)) (setf best pair bestd d)))))
         (when best
           (setf (cdr best)
                 (if (cddr (cdr best))
                     (list dx dy (%num (third (cdr best))))
                     (list dx dy)))))))))

(defun %cmd-gripedit (host tokens)
  "CLAL-GRIPEDIT <entity> <destination>: stretch the entity's grip nearest the
ENTSEL pick to the destination (see the file header)."
  (multiple-value-bind (entity pick)
      (if (%entsel-token-p (first tokens))
          (%entsel-entity host (first tokens))
          (let ((p (%command-token-point (first tokens))))
            ;; A coordinate pick: the entity under P, or -- when P hits nothing
            ;; on an entity's outline -- the current pick (cador-last-pick). The
            ;; fallback is what makes the cadgui hot-grip gesture work for a grip
            ;; that does not lie on the outline (a circle or text MOVE grip at the
            ;; centre): the shell feeds the grabbed grip's own coordinates and the
            ;; already-selected entity is used. %grip-nearest then picks the grip
            ;; at P on that entity.
            (values (and p (or (%pick-entity host p) (cador-last-pick host))) p)))
    (when (and entity pick)
      (pop tokens)
      (let ((dest (%command-token-point (first tokens))))
        (when dest
          (pop tokens)
          (let ((grip (%grip-nearest entity pick)))
            (when grip (%apply-grip entity grip dest)))))))
  tokens)

(define-cador-command "CLAL-GRIPEDIT" '%cmd-gripedit)

;;;; Object-snap candidates (cadgui-3 slice 3d). The cadgui canvas snaps the
;;;; cursor to these while a point is being picked. The geometry is the same the
;;;; grip model computes (entity-grip-points), re-labelled with the object-snap
;;;; TYPE each grip role denotes and filtered by the OSMODE bit mask.

(defparameter *osnap-type-bits*
  '((:endpoint . 1) (:midpoint . 2) (:center . 4) (:node . 8)
    (:quadrant . 16) (:insertion . 64))
  "Object-snap TYPE keyword -> its OSMODE bit (AutoCAD's OSMODE encoding:
endpoint 1, midpoint 2, centre 4, node 8, quadrant 16, insertion 64). The
intersection/perpendicular/tangent/nearest/extension snaps are not computed
from the grip model and are deferred.")

(defun %arc-snap-extra-points (entity osmode)
  "The arc object-snap points that are NOT in the grip model (an arc's grips are
only its centre and one radius handle): the two ENDPOINTS at the start / end angle
(OSMODE bit 1) and the MIDPOINT at the mid-sweep angle (bit 2). ENTITY must be an
:arc. Returns (TYPE X Y) points, each only when its OSMODE bit is set."
  (let ((c (%entity-group-value entity 10))
        (r (%entity-group-value entity 40))
        (a0 (%entity-group-value entity 50))
        (a1 (%entity-group-value entity 51)))
    (when (and (consp c) (realp r) (realp a0) (realp a1) (> (%num r) 1d-12))
      ;; codes 50 / 51 are the start / end angle in RADIANS in the AutoLISP entget
      ;; representation (not the DXF-file degrees)
      (let* ((cx (%num (first c))) (cy (%num (second c))) (rr (%num r))
             (twopi (* 2.0d0 pi))
             (s (%num a0)) (e (%num a1))
             (sweep (mod (- e s) twopi))
             (mid (+ s (/ sweep 2.0d0)))
             (pts '()))
        (flet ((pt (type bit ang)
                 (when (logtest bit osmode)
                   (push (list type
                               (coerce (+ cx (* rr (cos ang))) 'double-float)
                               (coerce (+ cy (* rr (sin ang))) 'double-float))
                         pts))))
          (pt :endpoint 1 s)
          (pt :endpoint 1 e)
          (pt :midpoint 2 mid))
        (nreverse pts)))))

(defun %snap-type-for-grip (role kind)
  "The object-snap TYPE a grip ROLE denotes, given the entity KIND. A :VERTEX is
an endpoint (a POINT entity's is a node); a :MOVE grip is a line's midpoint, a
circle/arc centre, or a text/insert insertion; a :RADIUS grip is a quadrant; an
:EDGE grip is a polyline segment midpoint."
  (case role
    (:vertex (if (eq kind :point) :node :endpoint))
    (:edge   :midpoint)
    (:radius :quadrant)
    (:move   (case kind
               (:line :midpoint)
               ((:circle :arc) :center)
               ((:text :mtext :attrib :attdef :insert) :insertion)
               (t :insertion)))
    (t :endpoint)))

(defun cador-entity-snap-points (entity osmode)
  "The object-snap points of ENTITY as (TYPE X Y), each kept only when its TYPE's
OSMODE bit is set in OSMODE. Reuses the grip-point geometry (entity-grip-points),
re-labelling each grip with the snap TYPE it denotes (see %snap-type-for-grip),
plus an arc's endpoints and midpoint, which are not in its grip set
(%arc-snap-extra-points)."
  (let ((kind (entity-handle-kind entity)))
    (nconc
     (loop for (role x y) in (entity-grip-points entity)
           for type = (%snap-type-for-grip role kind)
           for bit = (cdr (assoc type *osnap-type-bits*))
           when (and bit (logtest bit osmode))
             collect (list type x y))
     ;; an arc's grip set is only centre + radius; its endpoints and midpoint
     ;; come from the arc geometry, not a grip
     (when (eq kind :arc) (%arc-snap-extra-points entity osmode)))))

(defun %cmd-pick (host tokens)
  "CLAL-PICK <point>: make the entity at <point> the current pick
\(cador-last-pick) -- the cadgui canvas's noun-first (pick-first) selection, so
a click in the idle drawing selects the entity under it and its grips show. A
point that hits no entity clears the pick (an empty-space click deselects, as
the vendors do). Returns the unconsumed tokens."
  (let ((point (%command-token-point (first tokens))))
    (when point
      (pop tokens)
      (setf (cador-last-pick host) (%pick-entity host point))))
  tokens)

(define-cador-command "CLAL-PICK" '%cmd-pick)
