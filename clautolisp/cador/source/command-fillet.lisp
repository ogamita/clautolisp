;;;; command-fillet.lisp -- FILLET and CHAMFER with their options.
;;;; Measured in AutoCAD 2022, BricsCAD V25.2 and V27: probes/sunset/probe-edit-options-2.lsp, -4.lsp and -5.lsp.

(in-package #:clautolisp.cador)

(defun %trims-p (host) (not (eql 0 (%sysvar-value host "TRIMMODE" 1))))

(defun %shared-properties (host e1 e2)
  "The common properties of what FILLET and CHAMFER make of the entities E1 and E2, picked in this order: those that both
have, the current ones where they differ. On AutoCAD the scale of the linetype and the weight are those of E2, and the
colour and the linetype are the current ones when the entities are on two layers (probe-bare-objects.lsp and -2.lsp)."
  (let ((autocad (eq (%current-product) :autocad))
        (two-layers (not (equalp (%entity-group-value e1 8) (%entity-group-value e2 8)))))
    (labels ((value (entity code)
               (or (%entity-group-value entity code)
                   (case code (62 256) (6 "ByLayer") (48 1.0d0) (370 -1))))
             (same (code) (equalp (value e1 code) (value e2 code)))
             (of (entity &rest codes)
               (loop for code in codes
                     for group = (cons code (%entity-group-value entity code))
                     when (and (cdr group) (not (%default-common-group-p group))) collect group))
             (current (code name default)
               (let ((value (%sysvar-value host name default)))
                 (remove-if #'%default-common-group-p
                            (list (cons code (if (eql code 6) (%com-string value) value)))))))
      (when (or (and two-layers (or (of e1 62 420 6) (of e2 62 420 6)) (same 62) (same 420) (same 6))
                (not (and (same 48) (same 370))))
        (%report-edit-option "FILLET or CHAMFER of objects with other properties"
                             "the colour and the linetype are the current ones, the scale and the weight those of the second"
                             "what the objects share, the current properties for the rest"))
      (append (if (and (same 62) (same 420) (not (and autocad two-layers))) (of e1 62 420) (%current-color-groups host))
              (if (and (same 6) (not (and autocad two-layers))) (of e1 6) (current 6 "CELTYPE" "ByLayer"))
              (if (or autocad (same 48)) (of e2 48) (current 48 "CELTSCALE" 1.0d0))
              (if (or autocad (same 370)) (of e2 370) (current 370 "CELWEIGHT" -1))
              (and (%entity-group-value e1 440) (same 440) (of e1 440))))))

(defun %shared-layer (host e1 e2)
  "The layer of what FILLET and CHAMFER make: that of the entities E1 and E2, or the current one when they are on two
\(BricsCAD V26, probe-bare-objects.lsp; AutoCAD's documentation)."
  (let ((layer (%entity-group-value e1 8)))
    (if (equalp layer (%entity-group-value e2 8)) layer (%current-layer-name host))))

(defun %whole-turn-is-none (angle) (if (< (- (* 2 pi) angle) 1d-12) 0.0d0 angle))

(defun %fillet-arc (host e1 e2 centre radius from to)
  "The arc from the angle FROM to the angle TO."
  (%command-entity host (list* (cons 0 "ARC")
                               (cons 8 (%shared-layer host e1 e2))
                               (cons 10 (%3d centre))
                               (cons 40 radius)
                               (cons 50 (%whole-turn-is-none (mod from (* 2 pi))))
                               (cons 51 (%whole-turn-is-none (mod to (* 2 pi))))
                               (append (%shared-properties host e1 e2)
                                       ;; the products give it the current one
                                       (unless (or (%entity-group-value e1 440) (%entity-group-value e2 440))
                                         (funcall '%current-transparency-groups host))))))

(defun %fillet-between (host e1 e2 centre radius from to)
  "The arc between the points FROM and TO, the short way round."
  (let ((a1 (%point-angle centre from)) (a2 (%point-angle centre to)))
    (when (> (mod (- a2 a1) (* 2 pi)) pi) (rotatef a1 a2))
    (%fillet-arc host e1 e2 centre radius a1 a2)))

(defun %move-line-end (line end point)
  "Move the end of LINE that is not END to POINT."
  (multiple-value-bind (a b) (%line-ends line)
    (if (equal end a) (%set-line-ends line a point) (%set-line-ends line point b))))

;;; --- two lines ------------------------------------------------------------------------------------------

(defun %line-intersection-point (a b c d)
  (let* ((r (%v- b a)) (s (%v- d c))
         (den (- (* (first r) (second s)) (* (second r) (first s)))))
    (unless (< (abs den) 1d-12)
      (let ((tt (/ (- (* (- (first c) (first a)) (second s))
                      (* (- (second c) (second a)) (first s)))
                   den)))
        (%v+ a (%v* tt r))))))

(defun %corner-geometry (e1 p1 e2 p2)
  "For two picked lines: (values CORNER U1 U2 FAR1 FAR2) -- the corner, the
unit directions from it toward the PICKED sides, and the end of each line
that is kept (the one on the picked side)."
  (multiple-value-bind (a1 b1) (%line-ends e1)
    (multiple-value-bind (a2 b2) (%line-ends e2)
      (let ((x (%line-intersection-point a1 b1 a2 b2)))
        (when x
          (flet ((toward (a b p)
                   (let* ((far (if (> (%vlen (%v- a x)) (%vlen (%v- b x))) a b))
                          (pa (or p far))
                          (u (%vunit (%v- (if (< (%vlen (%v- pa x)) 1d-12) far pa) x))))
                     ;; keep the end on the picked side of the corner
                     (values u (if (> (%dot-product (%v- a x) u) (%dot-product (%v- b x) u)) a b)))))
            (multiple-value-bind (u1 far1) (toward a1 b1 p1)
              (multiple-value-bind (u2 far2) (toward a2 b2 p2)
                (values x u1 u2 far1 far2)))))))))

(defun %cut-corner (host e1 e2 x u1 u2 far1 far2 d1 d2)
  "Cut the lines E1 and E2 at D1 and D2 from their corner X: (values POINT1 POINT2), or NIL when a line is
too short."
  (when (and (< d1 (%dot-product (%v- far1 x) u1)) (< d2 (%dot-product (%v- far2 x) u2)))
    (let ((q1 (%v+ x (%v* d1 u1))) (q2 (%v+ x (%v* d2 u2))))
      ;; without a cut the lines meet, trimmed or not
      (when (or (%trims-p host) (and (zerop d1) (zerop d2)))
        (%move-line-end e1 far1 q1)
        (%move-line-end e2 far2 q2))
      (values q1 q2))))

(defun %fillet-parallel (host e1 p1 e2)
  "A half circle at the picked end of E1; E2 is made as long there. The radius is half of what is between them."
  (multiple-value-bind (a1 b1) (%line-ends e1)
    (multiple-value-bind (a2 b2) (%line-ends e2)
      (let* ((p1 (or p1 b1)) (way (%vunit (%v- b1 a1)))
             (end (if (<= (%distance-2d p1 b1) (%distance-2d p1 a1)) b1 a1))
             (out (if (equal end b1) way (%v* -1 way)))
             (far (if (< (%dot-product a2 out) (%dot-product b2 out)) a2 b2))
             (across (%v+ a2 (%v* (%dot-product (%v- end a2) way) way)))
             (radius (/ (%vlen (%v- across end)) 2)))
        (when (< 1d-12 radius)
          (when (%trims-p host) (%move-line-end e2 far across))
          (let ((angle (atan (second out) (first out))))
            (%fillet-arc host e1 e2 (%v* 1/2 (%v+ end across)) radius (- angle (/ pi 2)) (+ angle (/ pi 2)))))))))

(defun %fillet-lines (host e1 p1 e2 p2 r)
  (multiple-value-bind (x u1 u2 far1 far2) (%corner-geometry e1 p1 e2 p2)
    (if (null x)
        (%fillet-parallel host e1 p1 e2)
        (let* ((half (/ (acos (max -1d0 (min 1d0 (%dot-product u1 u2)))) 2)) (cut (/ r (tan half))))
          (multiple-value-bind (t1 t2) (%cut-corner host e1 e2 x u1 u2 far1 far2 cut cut)
            (when t1
              (or (< r 1d-12)
                  (%fillet-between host e1 e2 (%v+ x (%v* (/ r (sin half)) (%vunit (%v+ u1 u2)))) r t1 t2))))))))

(defun %chamfer-distances (host angle)
  "The two distances of CHAMFER at a corner of ANGLE."
  (if (eql 1 (%sysvar-value host "CHAMMODE" 0))
      (let ((length (%num (%sysvar-value host "CHAMFERC" 0.0d0))) (at (%num (%sysvar-value host "CHAMFERD" 0.0d0))))
        (values length (if (< 0 (+ at angle) pi) (/ (* length (sin at)) (sin (+ at angle))) 0.0d0)))
      (values (%num (%sysvar-value host "CHAMFERA" 0.0d0)) (%num (%sysvar-value host "CHAMFERB" 0.0d0)))))

(defun %chamfer-lines (host e1 p1 e2 p2)
  (multiple-value-bind (x u1 u2 far1 far2) (%corner-geometry e1 p1 e2 p2)
    (when x
      (multiple-value-bind (d1 d2) (%chamfer-distances host (acos (max -1d0 (min 1d0 (%dot-product u1 u2)))))
        (multiple-value-bind (q1 q2) (%cut-corner host e1 e2 x u1 u2 far1 far2 d1 d2)
          (when q1
            (or (and (zerop d1) (zerop d2))
                (%command-entity host (list* (cons 0 "LINE")
                                             (cons 8 (%shared-layer host e1 e2))
                                             (cons 10 (%3d q1))
                                             (cons 11 (%3d q2))
                                             (%shared-properties host e1 e2))))))))))

;;; --- arcs and circles -------------------------------------------------------------------------------------

(defun %round-p (entity) (member (entity-handle-kind entity) '(:arc :circle)))
(defun %round-centre (entity) (%xy (%entity-group-value entity 10)))
(defun %round-radius (entity) (%num (%entity-group-value entity 40)))

(defun %shape-of (entity)
  "The shape a line, an arc or a circle lies on: (:LINE POINT WAY) or (:CIRCLE CENTRE RADIUS)."
  (if (%round-p entity)
      (list :circle (%round-centre entity) (%round-radius entity))
      (multiple-value-bind (a b) (%line-ends entity) (list :line a (%vunit (%v- b a))))))

(defun %parallels (shape r)
  "The shapes at R from SHAPE."
  (destructuring-bind (kind point size) shape
    (if (eq :circle kind)
        (loop for radius in (list (+ size r) (abs (- size r)))
              when (< 1d-12 radius) collect (list :circle point radius))
        (let ((side (list (- (second size)) (first size))))
          (list (list :line (%v+ point (%v* r side)) size) (list :line (%v- point (%v* r side)) size))))))

(defun %meetings (one other)
  "The points where two of %PARALLELS meet."
  (cond
    ((and (eq :line (first other)) (eq :line (first one)))
     (destructuring-bind ((p v) (q w)) (list (rest one) (rest other))
       (let ((across (- (* (first v) (second w)) (* (second v) (first w)))) (gap (%v- q p)))
         (unless (< (abs across) 1d-12)
           (list (%v+ p (%v* (/ (- (* (first gap) (second w)) (* (second gap) (first w))) across) v)))))))
    ((eq :line (first other)) (%meetings other one))
    (t (destructuring-bind (centre radius) (rest other)
         (multiple-value-bind (foot way reach)
             (if (eq :line (first one))
                 (destructuring-bind (point way) (rest one)
                   (let ((foot (%v+ point (%v* (%dot-product (%v- centre point) way) way))))
                     (values foot way (- (expt radius 2) (expt (%vlen (%v- foot centre)) 2)))))
                 (destructuring-bind (from size) (rest one)
                   (let ((gap (%vlen (%v- centre from))))
                     (when (< 1d-12 gap)
                       (let* ((way (%vunit (%v- centre from)))
                              (along (/ (+ (expt gap 2) (- (expt size 2) (expt radius 2))) (* 2 gap))))
                         (values (%v+ from (%v* along way)) (list (- (second way)) (first way))
                                 (- (expt size 2) (expt along 2))))))))
           (when (and foot (<= -1d-9 reach))
             (let ((off (%v* (sqrt (max 0 reach)) way)))
               (list (%v+ foot off) (%v- foot off)))))))))

(defun %touching-point (shape centre r)
  "Where the circle of radius R about CENTRE touches SHAPE."
  (destructuring-bind (kind point size) shape
    (if (eq :circle kind)
        (let* ((arm (%v* size (%vunit (%v- centre point)))) (near (%v+ point arm)) (far (%v- point arm)))
          (if (< (abs (- r (%distance-2d centre near))) (abs (- r (%distance-2d centre far)))) near far))
        (%v+ point (%v* (%dot-product (%v- centre point) size) size)))))

(defun %nearest-touch (one other r p1 p2 &optional (fit (constantly t)))
  "(CENTRE POINT1 POINT2) for the circle of radius R that touches the shapes ONE and OTHER nearest to P1 and
P2, of those FIT is true of, called with the points; or NIL."
  (let ((best nil) (least nil))
    (dolist (first (%parallels one r) best)
      (dolist (second (%parallels other r))
        (dolist (centre (%meetings first second))
          (let* ((t1 (%touching-point one centre r)) (t2 (%touching-point other centre r))
                 (far (+ (%distance-2d p1 t1) (%distance-2d p2 t2))))
            (when (and (or (null least) (< far least)) (funcall fit t1 t2))
              (setf least far best (list centre t1 t2)))))))))

(defun %trim-toward (entity pick point)
  "End ENTITY at POINT, and keep the side of PICK. A circle stays whole."
  (case (entity-handle-kind entity)
    (:line (multiple-value-bind (a b) (%line-ends entity)
             (let ((way (%v- pick point)))
               (%move-line-end entity (if (> (%dot-product (%v- a point) way) (%dot-product (%v- b point) way)) a b) point))))
    (:arc (let* ((centre (%round-centre entity)) (from (%num (%entity-group-value entity 50)))
                 (to (%num (%entity-group-value entity 51))) (at (%point-angle centre point)))
            (flet ((turn (from to) (mod (- to from) (* 2 pi))))
              (%entity-set-group entity
                                 (if (if (<= (turn from at) (turn from to))
                                         (<= (turn from (%point-angle centre pick)) (turn from at))
                                         (< (turn to at) (turn at from)))
                                     51 50)
                                 (mod at (* 2 pi))))))))

(defun %beyond-the-arc (entity centre point other pick)
  "A place on the line ENTITY where the arc about CENTRE from OTHER to POINT, the short way round, goes on without a turn; PICK for
another entity, and when the line has nothing there."
  (if (not (eq :line (entity-handle-kind entity)))
      pick
      (multiple-value-bind (a b) (%line-ends entity)
        (let* ((arm (%v- point centre)) (from (%v- other centre))
               (turn (- (* (first from) (second arm)) (* (second from) (first arm))))
               (way (%v* (if (minusp turn) -1 1) (list (- (second arm)) (first arm))))
               (far (if (< (%dot-product a way) (%dot-product b way)) b a)))
          (if (< 1d-9 (%dot-product (%v- far point) way)) far pick)))))

(defun %fillet-round (host e1 p1 e2 p2 r)
  (let ((best (%nearest-touch (%shape-of e1) (%shape-of e2) r p1 p2)))
    (when best
      (destructuring-bind (centre t1 t2) best
        ;; what goes on from the arc without a turn is kept, wherever the pick was
        (when (%trims-p host)
          (%trim-toward e1 (%beyond-the-arc e1 centre t1 t2 p1) t1) (%trim-toward e2 (%beyond-the-arc e2 centre t2 t1 p2) t2))
        (%fillet-between host e1 e2 centre r t1 t2)))))

(defun %circle-touching (host tokens)
  "CIRCLE Ttr: a point on each of two objects, then the radius."
  (let* ((frame (or *command-ucs* '((0.0d0 0.0d0 0.0d0) (1.0d0 0.0d0 0.0d0) (0.0d0 1.0d0 0.0d0))))
         (motion (%frame-motion frame)) (shapes '()) (picks '()))
    (loop repeat 2
          do (let ((point (%command-token-point (first tokens))))
               (unless point (return-from %circle-touching tokens))
               (pop tokens)
               (let* ((point (%move-point motion point)) (shape (funcall '%shape-near host point)))
                 (unless shape (return-from %circle-touching tokens))
                 (push point picks) (push shape shapes))))
    (let ((radius (or (%command-token-number (first tokens))
                      (and (equal "" (first tokens)) (%num (%sysvar-value host "CIRCLERAD" 0.0d0))))))
      (when radius
        (pop tokens)
        (let ((best (and (plusp radius)
                         (%nearest-touch (second shapes) (first shapes) radius (second picks) (first picks)))))
          (if best
              (%command-entity host (list (cons 0 "CIRCLE") (cons 8 (%current-layer-name host))
                                          (cons 10 (%move-point (%frame-inverse frame) (%3d (first best))))
                                          (cons 40 radius)))
              (%command-notice host "CIRCLE: no circle of this radius touches both objects")))))
    tokens))

;;; --- polylines --------------------------------------------------------------------------------------------

(defun %vertex-at (vertex point bulge)
  "VERTEX moved to POINT, with BULGE."
  (loop for (code . value) in vertex
        collect (case code
                  (10 (cons 10 (append (%xy point) (nthcdr 2 value))))
                  (42 (cons 42 bulge))
                  (t (cons code value)))))

;;; A span is (VERTEX FROM TO BULGE): a segment of a polyline with the groups of its first vertex.

(defun %span-centre (from to bulge)
  (let ((chord (%v- to from)) (offset (/ (- 1 (* bulge bulge)) (* 4 bulge))))
    (list (- (/ (+ (first from) (first to)) 2) (* offset (second chord)))
          (+ (/ (+ (second from) (second to)) 2) (* offset (first chord))))))

(defun %span-way (span point)
  "The direction of SPAN, a unit vector, at its POINT."
  (destructuring-bind (vertex from to bulge) span
    (declare (ignore vertex))
    (if (zerop bulge)
        (%vunit (%v- to from))
        (let ((arm (%vunit (%v- point (%span-centre from to bulge)))))
          (if (plusp bulge) (list (- (second arm)) (first arm)) (list (second arm) (- (first arm))))))))

(defun %span-part (span point)
  "How far POINT is on SPAN: 0 at its start, 1 at its end."
  (destructuring-bind (vertex from to bulge) span
    (declare (ignore vertex))
    (if (zerop bulge)
        (let ((way (%v- to from))) (/ (%dot-product (%v- point from) way) (%dot-product way way)))
        (let* ((centre (%span-centre from to bulge)) (sweep (* 4 (atan bulge)))
               (turn (- (%point-angle centre point) (%point-angle centre from))))
          (/ (if (plusp bulge) (mod turn (* 2 pi)) (- (mod turn (* 2 pi)) (* 2 pi))) sweep)))))

(defun %fillet-spans (before after r)
  "Round the corner of two spans, one or both arcs: (values END START BULGE BULGE1 BULGE2), the ends of the
spans, the bulge between them and their own; or NIL."
  (flet ((shape (span)
           (destructuring-bind (vertex from to bulge) span
             (declare (ignore vertex))
             (if (zerop bulge)
                 (list :line from (%vunit (%v- to from)))
                 (let ((centre (%span-centre from to bulge))) (list :circle centre (%distance-2d centre from))))))
         (on-p (span point) (<= 1d-9 (%span-part span point) (- 1 1d-9)))
         (turn (one other) (%half-turn (- (atan (second other) (first other)) (atan (second one) (first one))))))
    (let ((corner (third before)))
      (when (and (< 1d-12 r) (< 1d-6 (abs (turn (%span-way before corner) (%span-way after corner)))))
        (let ((best (%nearest-touch (shape before) (shape after) r corner corner
                                    (lambda (t1 t2) (and (on-p before t1) (on-p after t2))))))
          (when best
            (destructuring-bind (centre t1 t2) best
              (declare (ignore centre))
              (values t1 t2
                      (tan (/ (turn (%span-way before t1) (%span-way after t2)) 4))
                      (tan (* (atan (fourth before)) (%span-part before t1)))
                      (tan (* (atan (fourth after)) (- 1 (%span-part after t2))))))))))))

(defun %same-radius-bulge (span chord)
  "The bulge of an arc of the radius of SPAN over CHORD."
  (destructuring-bind (vertex from to bulge) span
    (declare (ignore vertex))
    (if (zerop bulge)
        0.0d0
        (let ((radius (/ (* (%distance-2d from to) (+ 1 (* bulge bulge))) (* 4 (abs bulge)))))
          (* (signum bulge) (tan (/ (asin (min 1 (/ chord (* 2 radius)))) 2)))))))

(defun %cut-spans (before after corner)
  "Cut the corner of two spans, an arc by its chord, as %FILLET-SPANS gives it."
  (let* ((at (third before)) (length1 (%distance-2d (second before) at)) (length2 (%distance-2d at (third after))))
    (when (and (plusp length1) (plusp length2))
      (let* ((u1 (%vunit (%v- (second before) at))) (u2 (%vunit (%v- (third after) at)))
             (angle (acos (max -1d0 (min 1d0 (%dot-product u1 u2))))))
        (when (< 1d-9 angle (- pi 1d-9))
          (multiple-value-bind (d1 d2 turn) (funcall corner angle)
            (when (and (or (plusp d1) (plusp d2)) (<= d1 (+ 1d-9 length1)) (<= d2 (+ 1d-9 length2)))
              (values (%v+ at (%v* d1 u1)) (%v+ at (%v* d2 u2))
                      (* (if (plusp (- (* (first u2) (second u1)) (* (second u2) (first u1)))) 1 -1) (tan (/ turn 4)))
                      (%same-radius-bulge before (- length1 d1))
                      (%same-radius-bulge after (- length2 d2))))))))))

(defun %without-arcs (spans closed)
  "SPANS without the arcs between two lines that meet in front of it: BricsCAD makes the corner there."
  (let* ((spans (coerce (mapcar #'copy-list spans) 'vector)) (count (length spans)) (gone '()))
    (loop for i from (if closed 0 1) below (if closed count (1- count))
          for before = (aref spans (mod (1- i) count))
          for after = (aref spans (mod (1+ i) count))
          do (when (and (< 2 count) (not (zerop (fourth (aref spans i)))) (zerop (fourth before)) (zerop (fourth after)))
               (let ((x (%line-intersection-point (second before) (third before) (second after) (third after))))
                 (when (and x (< 1d-9 (%dot-product (%v- x (second before)) (%v- (third before) (second before))))
                            (< 1d-9 (%dot-product (%v- (third after) x) (%v- (third after) (second after))))
                            (<= -1d-9 (%dot-product (%v- x (third before)) (%v- (third before) (second before)))))
                   (setf (third before) x (second after) x)
                   (push i gone)))))
    (loop for span across spans for i from 0 unless (member i gone) collect span)))

(defun %cut-polyline (host entity corner &key only radius)
  "Cut the corners of the light polyline ENTITY, or the one of index ONLY. CORNER gives for the angle of a
corner how much of the segments before and after it goes, and the angle between the new ends; RADIUS is the
one of FILLET. AutoCAD cuts the corners of the arcs too, BricsCAD takes arcs between two lines out. True
when something is done."
  (multiple-value-bind (head vertices tail) (%split-lwpolyline (entity-handle-data entity))
    (let* ((vertices (mapcar (lambda (vertex) (if (assoc 42 vertex) vertex (append vertex (list (cons 42 0.0d0)))))
                             vertices))
           (closed (logtest 1 (%group head 70 0))) (bricscad (%command-bricscad-p)) (done nil)
           (spans (loop for (vertex . more) on vertices
                        for next = (or (first more) (and closed (first vertices)))
                        when next
                          collect (list vertex (%xy (cdr (assoc 10 vertex))) (%xy (cdr (assoc 10 next)))
                                        (%num (cdr (assoc 42 vertex)))))))
      (when (and (not only) (notevery #'zerop (mapcar #'fourth spans)))
        (%report-edit-option "FILLET or CHAMFER of a polyline with arcs" "the corners of the arcs are cut"
                             "an arc between two lines that meet is replaced, the others stay"))
      (when (and bricscad (not only))
        (let ((count (length spans)))
          (setf spans (%without-arcs spans closed))
          (when (< (length spans) count) (setf done t))))
      (let* ((spans (coerce (mapcar #'copy-list spans) 'vector)) (count (length spans))
             (links (make-array count :initial-element nil)))
        (loop for i from (if closed 0 1) below count
              do (when (or (null only) (= i only))
                   (let* ((k (mod (1- i) count)) (before (aref spans k)) (after (aref spans i))
                          (straight (and (zerop (fourth before)) (zerop (fourth after)))))
                     (when (or straight (not bricscad))
                       (multiple-value-bind (end start bulge bulge1 bulge2)
                           (if (and radius (not straight)) (%fillet-spans before after radius) (%cut-spans before after corner))
                         (when end
                           (setf done t (aref links k) bulge
                                 (third before) end (fourth before) bulge1
                                 (second after) start (fourth after) bulge2)))))))
        (when done
          (let* ((last (car (last vertices)))
                 (new (append
                       (loop for span across spans
                             for link across links
                             collect (%vertex-at (first span) (second span) (fourth span))
                             when link collect (%vertex-at (first span) (third span) link))
                       (unless closed
                         (list (%vertex-at last (third (aref spans (1- count))) (cdr (assoc 42 last))))))))
            (setf (entity-handle-data entity)
                  (append (%put-group head 90 (length new)) (apply #'append new) tail))
            (%note-entity-modified entity)
            t))))))

(defun %picked-segment (entity pick)
  "The index of the segment of the light polyline ENTITY that is nearest to PICK, and how many there are."
  (multiple-value-bind (head vertices) (%split-lwpolyline (entity-handle-data entity))
    (let* ((points (mapcar (lambda (vertex) (%xy (cdr (first vertex)))) vertices))
           (closed (logtest 1 (%group head 70 0))) (best nil) (least nil))
      (loop for i from 0
            for (from . more) on points
            for to = (if more (first more) (and closed (first points)))
            when to
              do (let* ((way (%v- to from)) (size (max 1d-300 (%dot-product way way)))
                        (part (max 0 (min 1 (/ (%dot-product (%v- pick from) way) size))))
                        (far (%distance-2d pick (%v+ from (%v* part way)))))
                   (when (or (null least) (< far least)) (setf least far best i))))
      (values best (length points)))))

(defun %join-corner (host line p1 polyline p2 corner line-first)
  "Make the LINE a part of the open light POLYLINE and cut the corner. The pick P2 tells the segment, and the
side that stays: AutoCAD does it at an end only, BricsCAD drops what is on the other side. LINE-FIRST says
the line was picked first, which the first distance is for."
  (multiple-value-bind (segment count) (%picked-segment polyline p2)
    (multiple-value-bind (head vertices tail) (%split-lwpolyline (entity-handle-data polyline))
      (flet ((at (i) (%xy (cdr (assoc 10 (nth i vertices))))))
        (when (and segment (not (logtest 1 (%group head 70 0)))
                   (zerop (%num (or (cdr (assoc 42 (nth segment vertices))) 0))))
          (multiple-value-bind (a1 b1) (%line-ends line)
            (let ((x (%line-intersection-point a1 b1 (at segment) (at (1+ segment)))))
              (when x
                (let* ((way (%v- p1 x)) (old (entity-handle-data polyline))
                       (far (if (> (%dot-product (%v- a1 x) way) (%dot-product (%v- b1 x) way)) a1 b1))
                       (at-start (plusp (%dot-product (%v- p2 x) (%v- (at (1+ segment)) (at segment)))))
                       (new (%vertex-at (first vertices) far 0.0d0))
                       (kept (if at-start
                                 (list* new (%vertex-at (first vertices) x 0.0d0) (nthcdr (1+ segment) vertices))
                                 (append (subseq vertices 0 (1+ segment))
                                         (list (%vertex-at (car (last vertices)) x 0.0d0) new)))))
                  (unless (eql segment (if at-start 0 (- count 2)))
                    (%report-edit-option "FILLET or CHAMFER of a line and a middle segment of a polyline" "nothing"
                                         "the rest of the polyline goes"))
                  (when (or (%command-bricscad-p) (eql segment (if at-start 0 (- count 2))))
                    (setf (entity-handle-data polyline)
                          (append (%put-group head 90 (length kept)) (apply #'append (mapcar #'copy-list kept)) tail))
                    (cond ((%cut-polyline host polyline (if (eq at-start line-first) corner (%turned-corner corner))
                                          :only (if at-start 1 (- (length kept) 2)))
                           (%erase-entity-and-run host line)
                           t)
                          (t (setf (entity-handle-data polyline) old) nil))))))))))))

(defun %turned-corner (corner)
  "CORNER with its distances the other way round."
  (lambda (angle) (multiple-value-bind (d1 d2 turn) (funcall corner angle) (values d2 d1 turn))))

(defun %cut-segments (host entity p1 p2 corner)
  "Cut the corner between the segments of ENTITY at P1 and P2, when they are neighbours."
  (multiple-value-bind (one count) (%picked-segment entity p1)
    (let ((other (%picked-segment entity p2)))
      (cond ((= other (mod (1+ one) count)) (%cut-polyline host entity corner :only other))
            ((= one (mod (1+ other) count))
             ;; the first distance is for the first pick
             (%cut-polyline host entity (%turned-corner corner) :only one))))))

;;; --- the commands -----------------------------------------------------------------------------------------

(defun %cmd-corner (host tokens name sizes corner lines round)
  "FILLET and CHAMFER. SIZES reads the options that set the sizes: the tokens after them, or NIL. LINES cuts
two lines, ROUND, when there is one, a line and an arc or two arcs, and CORNER is for %CUT-POLYLINE.
In a COMMAND, AutoCAD refuses Multiple and mEthod, and ends after the sizes."
  (let ((multiple nil) (start *command-last-point*))
    (flet ((end (tokens)
             (unless (%command-bricscad-p) (setf *command-last-point* start))
             (return-from %cmd-corner tokens)))
      (loop
        (let ((rest (funcall sizes tokens)))
          (cond
            (rest
             (setf tokens (first rest))
             (when (second rest) (end tokens)))
            ((%command-option-p (first tokens) "t" "trim")
             (pop tokens)
             (cond ((%command-option-p (first tokens) "t" "trim") (host-setvar host "TRIMMODE" 1))
                   ((%command-option-p (first tokens) "n" "no" "no trim") (host-setvar host "TRIMMODE" 0))
                   (t (end tokens)))
             (pop tokens))
            ((%command-option-p (first tokens) "m" "multiple")
             (%report-edit-option (concatenate 'string name " Multiple") "the option is refused" "the option is taken")
             (unless (%command-bricscad-p) (end tokens))
             (pop tokens)
             (setf multiple t))
            ((and multiple (equal (first tokens) "")) (end (rest tokens)))
            ((%command-option-p (first tokens) "p" "polyline")
             (multiple-value-bind (entity pick rest) (%take-pick host (rest tokens))
               (declare (ignore pick))
               (unless (and entity (eq :lwpolyline (entity-handle-kind entity))) (end tokens))
               (%cut-polyline host entity corner
                              :radius (and round (%num (%sysvar-value host "FILLETRAD" 0.0d0))))
               (setf tokens rest)
               (unless multiple (end tokens))))
            ((multiple-value-bind (solid-p rest) (funcall (if round '%fillet-solid '%chamfer-solid) host tokens)
               (when solid-p
                 (setf tokens rest)
                 (unless multiple (end tokens))
                 t)))
            (t
             (multiple-value-bind (e1 p1 rest) (%take-pick host tokens)
               (multiple-value-bind (e2 p2 rest) (and e1 (%take-pick host rest))
                 (unless (and e1 e2) (end tokens))
                 (let ((k1 (entity-handle-kind e1)) (k2 (entity-handle-kind e2)))
                   (cond
                     ((and (eq :line k1) (eq :line k2)) (funcall lines e1 p1 e2 p2))
                     ((and round p1 p2 (not (eq e1 e2)) (or (eq :line k1) (%round-p e1)) (or (eq :line k2) (%round-p e2)))
                      (funcall round e1 p1 e2 p2))
                     ((and (eq e1 e2) (eq :lwpolyline k1) p1 p2)
                      (let ((named (or (%entsel-token-p (first tokens)) (%entsel-token-p (second tokens)))))
                        (when named
                          (%report-edit-option (concatenate 'string name " of two segments of a polyline that (NAME POINT) gives")
                                               "nothing" "the corner is cut"))
                        (when (or (not named) (%command-bricscad-p)) (%cut-segments host e1 p1 p2 corner))))
                     ((and p1 p2 (eq :line k1) (eq :lwpolyline k2)) (%join-corner host e1 p1 e2 p2 corner t))
                     ((and p1 p2 (eq :line k2) (eq :lwpolyline k1)) (%join-corner host e2 p2 e1 p1 corner nil))
                     (t (end tokens))))
                 (setf tokens rest)
                 (unless multiple (end tokens)))))))))))

(defun %cmd-fillet (host tokens) (funcall '%call-in-its-plane host "FILLET" tokens '%fillet-objects))

(defun %fillet-objects (host tokens)
  "FILLET: Radius, which ends the command, Trim, Polyline, Multiple; then two lines, arcs or circles."
  (flet ((radius () (%num (%sysvar-value host "FILLETRAD" 0.0d0))))
    (%cmd-corner host tokens "FILLET"
                 (lambda (tokens)
                   (when (%command-option-p (first tokens) "r" "radius")
                     (let ((r (%command-token-number (second tokens))))
                       (when r (ignore-errors (host-setvar host "FILLETRAD" r)))
                       (list (cddr tokens) t))))
                 (lambda (angle) (let ((cut (/ (radius) (tan (/ angle 2))))) (values cut cut (- pi angle))))
                 (lambda (e1 p1 e2 p2) (%fillet-lines host e1 p1 e2 p2 (radius)))
                 (lambda (e1 p1 e2 p2) (%fillet-round host e1 p1 e2 p2 (radius))))))

(defun %cmd-chamfer (host tokens) (funcall '%call-in-its-plane host "CHAMFER" tokens '%chamfer-objects))

(defun %chamfer-objects (host tokens)
  "CHAMFER: Distance, Angle, which end the command on AutoCAD, mEthod, Trim, Polyline, Multiple; then two lines."
  (%cmd-corner host tokens "CHAMFER"
               (lambda (tokens)
                 (flet ((sizes (one two mode unit)
                          (let ((a (%command-token-number (second tokens))) (b (%command-token-number (third tokens))))
                            (when (and a b)
                              (ignore-errors (host-setvar host one a) (host-setvar host two (* b unit))
                                             (host-setvar host "CHAMMODE" mode)))
                            (list (cdddr tokens) (not (%command-bricscad-p))))))
                   (cond
                     ((%command-option-p (first tokens) "d" "distance") (sizes "CHAMFERA" "CHAMFERB" 0 1))
                     ((%command-option-p (first tokens) "a" "angle") (sizes "CHAMFERC" "CHAMFERD" 1 (/ pi 180)))
                     ((%command-option-p (first tokens) "e" "method")
                      (%report-edit-option "CHAMFER mEthod" "the option is refused" "the option is taken")
                      (let ((mode (cond ((%command-option-p (second tokens) "d" "distance") 0)
                                        ((%command-option-p (second tokens) "a" "angle") 1))))
                        (when (and mode (%command-bricscad-p))
                          (host-setvar host "CHAMMODE" mode)
                          (list (cddr tokens) nil)))))))
               (lambda (angle) (multiple-value-bind (d1 d2) (%chamfer-distances host angle) (values d1 d2 0.0d0)))
               (lambda (e1 p1 e2 p2) (%chamfer-lines host e1 p1 e2 p2))
               nil))

(define-cador-command "FILLET"  '%cmd-fillet)
(define-cador-command "CHAMFER" '%cmd-chamfer)
