;;;; area-around.lisp -- the area around a point that the curves of the drawing bound, one or several of them:
;;;; -BOUNDARY, the internal points of -HATCH, BPOLY. Measured in AutoCAD 2022, BricsCAD V25.2 and V27:
;;;; probes/sunset/probe-boundaries.lsp.
;;;;
;;;; The curves become spans, are split where they meet, and what ends loosely goes away (command-trim-hatch.lisp). The
;;;; smallest cycle around the point is the outer loop; the outline of each group of curves in it is an island, and so
;;;; is that of a group in an island.
;;;;
;;;; A small gap is closed, although HPGAPTOL is 0: see %GREATEST-GAP (probe-boundaries-2.lsp and -3.lsp).

(in-package #:clautolisp.cador)

(defstruct (area-edge (:conc-name area-edge-))
  "One edge of a loop: a line, an arc, or the part of SMOOTH, an ellipse or a spline, from the parameter START on for
SWEEP. INDEX is that of the entity, FROM and TO are points, PART says how far on in the entity it is, WHOLE is true of a
full ellipse or spline and of the halves of a full circle, FORWARD of an ellipse or a spline that goes its own way."
  index part from to bulge smooth start sweep whole forward)

(defstruct (area-loop (:conc-name area-loop-))
  "EDGES in their order; DEPTH is 0 for the outer loop and 1 for an island in it. TEXT is, for the loop around a text,
where it is: :INSIDE the area, :ACROSS its outer side or in an :ISLAND."
  edges depth sources text)

(defvar *area-entities* nil "The entities that %AREA-LOOPS looks at, or NIL for all.")

(defvar *seen-in-frame* nil
  "What a hatch is made in when that is not the plane of the world: (MOTION . TABLE), the motion from the world and the
copies of the entities after it.")

(defun %seen-entity (host entity)
  "ENTITY where the hatch is made: itself, or a copy in that frame."
  (if (null *seen-in-frame*)
      entity
      (destructuring-bind (motion . table) *seen-in-frame*
        (or (gethash entity table)
            (setf (gethash entity table)
                  ;; an old polyline has its vertices elsewhere
                  (let ((twin (or (and (eq :polyline (entity-handle-kind entity)) (first (%edge-curves host entity))) entity)))
                    (make-entity-handle :id (entity-handle-id entity) :kind (entity-handle-kind twin)
                                        :data (%moved-groups host (copy-tree (entity-handle-data twin)) motion))))))))

;;; --- the curves ---------------------------------------------------------------------------------------------------

(defun %boundary-curves (host)
  "((CURVE . ENTITY) ...), a vector, the oldest entity first: CURVE is ENTITY or a part of it."
  (coerce (loop with *insert-parts* = :curves
                for entity in (or *area-entities* (reverse (%selectable-entities host)))
                unless (member (entity-handle-kind entity) '(:text :mtext :attdef :solid :trace))
                  append (loop for curve in (%edge-curves host (%seen-entity host entity))
                               for seen = (funcall '%as-boundary curve)
                               when seen collect (cons seen entity)))
          'vector))

(defun %boundary-spans (curves)
  "The spans of CURVES: ((:EDGE index (PART HALF)) FROM TO BULGE); the two halves of an arc are of one part."
  (loop for (curve) across curves for index from 0
        append (loop for (part . span) in (%edge-spans curve 1d6 (if (eq :ellipse (entity-handle-kind curve)) 64 8))
                     for half from 0
                     collect (cons (list :edge index (list part half)) span))))

(defun %span-box (span)
  (destructuring-bind (source (x1 y1) (x2 y2) bulge) span
    (declare (ignore source))
    (if (zerop bulge)
        (list (min x1 x2) (min y1 y2) (max x1 x2) (max y1 y2))
        (let* ((from (list x1 y1)) (centre (%span-centre from (list x2 y2) bulge)) (radius (%distance-2d centre from)))
          (list (- (first centre) radius) (- (second centre) radius) (+ (first centre) radius) (+ (second centre) radius))))))

(defun %split-spans (spans)
  "The pieces of SPANS between the places where they meet."
  (let* ((gap 1d-7) (met (make-hash-table :test #'eq)) (active '())
         (boxed (sort (mapcar (lambda (span) (cons (%span-box span) span)) spans) #'< :key #'caar)))
    ;; from left to right, each with those that are not yet passed
    (loop for (box . span) in boxed
          do (destructuring-bind (left low right high) box
               (declare (ignore right))
               (setf active (delete-if (lambda (other) (< (+ gap (third (car other))) left)) active))
               (loop for (other-box . other) in active
                     when (and (<= low (+ gap (fourth other-box))) (<= (second other-box) (+ gap high)))
                       do (let ((points (%spans-meet span other)))
                            (setf (gethash span met) (append points (gethash span met))
                                  (gethash other met) (append points (gethash other met)))))
               (push (cons box span) active)))
    (loop for span in spans append (%split-span span (gethash span met)))))

;;; --- small gaps ---------------------------------------------------------------------------------------------------

(defun %greatest-gap (host)
  "The greatest gap between two curves that is closed: a pixel in AutoCAD, an eighth of one in BricsCAD. Without a screen
it is taken for 800 pixels high. NIL without a view."
  (let ((pixel (or (%pixel-size host)
                   (let ((height (%sysvar-value host "VIEWSIZE" nil))) (and (realp height) (/ (%num height) 800))))))
    (and pixel (plusp pixel) (if (%command-bricscad-p) (/ pixel 8) pixel))))

(defun %bridges (pieces limit)
  "Spans, of no curve, from each loose end of the numbered PIECES to the nearest end or place of another within LIMIT."
  (let ((ends (make-hash-table)) (bridges '()))
    (dolist (piece pieces) (incf (gethash (piece-from-node piece) ends 0)) (incf (gethash (piece-to-node piece) ends 0)))
    (flet ((bridge (node point)
             (when (= 1 (gethash node ends))
               (let ((best nil) (least limit))
                 (flet ((try (place)
                          (let ((far (%distance-2d place point))) (when (< 1d-6 far least) (setf best place least far)))))
                   (dolist (other pieces)
                     (unless (or (eql node (piece-from-node other)) (eql node (piece-to-node other)))
                       (try (piece-from other)) (try (piece-to other))
                       (unless best
                         (let* ((span (%piece-span other)) (part (%span-part span point)))
                           (when (< 0 part 1) (try (%point-of-span span part))))))))
                 (when (and best (notany (lambda (known) (or (equal best (second known)) (equal point (third known)))) bridges))
                   (push (list (list :edge nil (list 0 0)) point best 0.0d0) bridges))))))
      (dolist (piece pieces (nreverse bridges))
        (bridge (piece-from-node piece) (piece-from piece))
        (bridge (piece-to-node piece) (piece-to piece))))))

;;; --- curves on each other ----------------------------------------------------------------------------------------

(defstruct (overlaps (:conc-name overlaps-))
  "What %WITHOUT-TWINS found: LOST, the curves (index) that are no source any more; SEAMS, the pieces after which there is a
vertex although their curve goes on; SHARED, ((PIECE . INDEX) ...), the closed polylines that have a side of another one."
  (lost '()) (seams '()) (shared '()))

(defun %same-piece-key (piece)
  "The same for the pieces that lie on each other."
  (let* ((from (piece-from-node piece)) (to (piece-to-node piece)))
    (list (min from to) (max from to) (round (if (< to from) (- (piece-bulge piece)) (piece-bulge piece)) 1d-6))))

(defun %piece-part (piece) (list (%piece-index piece) (first (third (piece-source piece)))))

(defun %without-twins (pieces curves)
  "Numbered PIECES, one of those that lie on each other, and the OVERLAPS. In AutoCAD the longest curve stays, or the
first one; in BricsCAD the last one, but one that has a former one in it gives way to that. Of two closed polylines the
first one stays in both."
  (let ((places (make-hash-table :test #'equal)) (parts (make-hash-table :test #'equal)) (found (make-overlaps))
        (bricscad (%command-bricscad-p)))
    (dolist (piece pieces)
      (push piece (gethash (%same-piece-key piece) places))
      (push piece (gethash (%piece-part piece) parts)))
    (labels ((curve (piece) (let ((index (%piece-index piece))) (and index (car (aref curves index)))))
             (kind (piece) (and (curve piece) (entity-handle-kind (curve piece))))
             (outline-p (piece) (and (eq :lwpolyline (kind piece))
                                     (logtest 1 (or (%entity-group-value (curve piece) 70) 0))))
             (span-of (piece) (gethash (%piece-part piece) parts))
             (size (piece) (reduce #'+ (mapcar #'%piece-length (span-of piece))))
             (in-p (one other)
               (every (lambda (piece) (find (%piece-part other) (gethash (%same-piece-key piece) places)
                                            :key #'%piece-part :test #'equal))
                      (span-of one)))
             (winner (one later)
               (cond ((and (outline-p one) (outline-p later))
                      (when (or bricscad (and (in-p one later) (in-p later one)))
                        (push (cons one (%piece-index later)) (overlaps-shared found)))
                      one)
                     ((not bricscad) (if (< (+ (size one) 1d-6) (size later)) later one))
                     ((in-p one later)
                      (unless (eql (%piece-index one) (%piece-index later))
                        (pushnew (%piece-index later) (overlaps-lost found)))
                      (seam one later))
                     (t (seam later one))))
             (seam (one other)
               ;; the vertex of a circle at angle 0 stays
               (when (eq :circle (kind other))
                 (dolist (end (list one (%turned-piece one)))
                   (when (%at-angle-0-p end) (push (list (%piece-index one) (piece-to-node end)) (overlaps-seams found)))))
               one))
      (values (loop for piece in pieces
                    for twins = (gethash (%same-piece-key piece) places)
                    when (eq piece (first (last twins)))
                      collect (if (rest twins) (reduce #'winner (reverse twins)) piece))
              found))))

(defun %piece-length (piece)
  (let ((chord (%distance-2d (piece-from piece) (piece-to piece))) (bulge (abs (piece-bulge piece))))
    (if (zerop bulge) chord (* chord (/ (* (atan bulge) (+ 1 (* bulge bulge))) bulge)))))

;;; --- the loops ----------------------------------------------------------------------------------------------------

(defun %groups-of-pieces (pieces)
  "A table from node to a number, the same for the nodes that PIECES join."
  (let ((above (make-hash-table)))
    (labels ((top (node) (let ((up (gethash node above node))) (if (eql up node) node (setf (gethash node above) (top up))))))
      (dolist (piece pieces) (setf (gethash (top (piece-from-node piece)) above) (top (piece-to-node piece))))
      (let ((groups (make-hash-table)))
        (dolist (piece pieces groups)
          (dolist (node (list (piece-from-node piece) (piece-to-node piece))) (setf (gethash node groups) (top node))))))))

(defun %cycle-box (cycle)
  "The least and greatest coordinates of CYCLE, (LEFT LOW RIGHT HIGH)."
  (let ((boxes (mapcar (lambda (piece) (%span-box (%piece-span piece))) cycle)))
    (list (reduce #'min boxes :key #'first) (reduce #'min boxes :key #'second)
          (reduce #'max boxes :key #'third) (reduce #'max boxes :key #'fourth))))

(defun %in-box-p (point box)
  (destructuring-bind (left low right high) box (and (<= left (first point) right) (<= low (second point) high))))

(defun %area-cycles (pieces point)
  "((DEPTH . CYCLE) ...) of the area around POINT, the outer one first, or NIL."
  (let* ((groups (%groups-of-pieces pieces)) (cells '()) (outlines '()) (depths (make-hash-table)))
    (flet ((group (cycle) (gethash (piece-from-node (first cycle)) groups)))
      (dolist (cycle (%cycles pieces))
        (let ((area (%signed-area cycle)))
          (if (plusp area) (push (list* area (%cycle-box cycle) cycle) cells) (push cycle outlines))))
      (setf cells (sort cells #'< :key #'car))
      (flet ((cell-around (point but)
               (loop for (nil box . cycle) in cells
                     when (and (%in-box-p point box) (not (eql but (group cycle))) (%inside-pieces-p cycle point))
                       return cycle)))
        (let ((outer (cell-around point nil)))
          (when outer
            (let ((containers (loop for outline in outlines
                                    collect (cons outline (cell-around (piece-from (first outline)) (group outline))))))
              (labels ((depth (group)
                         ;; how deep in the area the outline of GROUP is, NIL outside of it
                         (multiple-value-bind (depth known) (gethash group depths)
                           (if known
                               depth
                               (let ((cell (cdr (assoc group containers :key #'group))))
                                 (setf (gethash group depths)
                                       (cond ((null cell) nil)
                                             ((eq cell outer) 1)
                                             ((eql (group cell) (group outer)) nil)
                                             (t (let ((above (depth (group cell)))) (and above (1+ above)))))))))))
                (cons (cons 0 outer)
                      (stable-sort (loop for outline in (reverse outlines) for depth = (depth (group outline))
                                         when depth collect (cons depth outline))
                                   #'< :key #'car))))))))))

;;; --- their edges --------------------------------------------------------------------------------------------------

(defun %piece-index (piece) (second (piece-source piece)))

(defun %arc-start-angle (from to bulge)
  "Where the arc begins that goes counter-clockwise, from 0 to less than a turn."
  (let ((angle (mod (%point-angle (%span-centre from to bulge) (if (plusp bulge) from to)) (* 2 pi))))
    (if (< (- (* 2 pi) angle) 1d-9) 0.0d0 angle)))

(defun %full-circle-edges (cycle)
  "The two halves of the circle that CYCLE is, in its direction."
  (let* ((piece (first cycle)) (bulge (float (signum (piece-bulge piece)) 1d0))
         (centre (%span-centre (piece-from piece) (piece-to piece) (piece-bulge piece)))
         (radius (%distance-2d centre (piece-from piece))) (index (%piece-index piece)))
    (destructuring-bind (x y) centre
      (let ((right (list (+ x radius) y)) (left (list (- x radius) y)))
        (list (make-area-edge :index index :from right :to left :bulge bulge :whole t)
              (make-area-edge :index index :from left :to right :bulge bulge :whole t))))))

(defun %at-angle-0-p (piece)
  "Whether the arc PIECE ends at the right of its centre."
  (let ((centre (%span-centre (piece-from piece) (piece-to piece) (piece-bulge piece))) (end (piece-to piece)))
    (and (< (abs (- (second end) (second centre))) 1d-7) (< (first centre) (first end)))))

(defun %smooth-kind-p (entity) (and entity (member (entity-handle-kind entity) '(:ellipse :spline))))

(defvar *overlaps* nil "The OVERLAPS of the area that is looked for.")

(defun %one-edge-p (piece next curve)
  "Whether NEXT goes on with the edge of PIECE, both of CURVE."
  (and (eql (%piece-index piece) (%piece-index next))
       (not (and *overlaps* (member (list (%piece-index piece) (piece-to-node piece)) (overlaps-seams *overlaps*) :test #'equal)))
       (or (eq :ellipse (entity-handle-kind curve))
           (and (eq :spline (entity-handle-kind curve))
                ;; not over the seam of a closed one
                (<= (abs (- (first (third (piece-source piece))) (first (third (piece-source next))))) 1))
           (destructuring-bind ((part half) (next-part next-half))
               (list (third (piece-source piece)) (third (piece-source next)))
             (and (eql part next-part)
                  (or (eql half next-half)
                      ;; AutoCAD keeps the vertex between the halves of a circle, BricsCAD the one at angle 0
                      (and (/= 0 (piece-bulge piece))
                           (cond ((not (eq :circle (entity-handle-kind curve))) t)
                                 ((%command-bricscad-p) (not (%at-angle-0-p piece)))))))))))

(defun %way-in-side (piece curve)
  "How far on in its side of a polyline PIECE is, less than 1."
  (let ((side (and curve (eq :lwpolyline (entity-handle-kind curve))
                   (find (first (third (piece-source piece))) (%edge-spans curve 1d6) :key #'first))))
    (if side
        (/ (min (%distance-2d (second side) (piece-from piece)) (%distance-2d (second side) (piece-to piece)))
           (+ 1 (%distance-2d (second side) (piece-from piece)) (%distance-2d (second side) (piece-to piece))))
        0)))

(defun %run-edge (run curve)
  "The edge of the pieces RUN of CURVE."
  (let* ((first (first run)) (last (first (last run)))
         (edge (make-area-edge :index (%piece-index first) :part (+ (first (third (piece-source first))) (%way-in-side first curve))
                               :from (piece-from first) :to (piece-to last)
                               :bulge (if (zerop (piece-bulge first))
                                          0.0d0
                                          (tan (loop for piece in run sum (atan (piece-bulge piece))))))))
    (when (%smooth-kind-p curve)
      ;; the parts of a spline are numbered along it; else by two places in the first chord, away from the seam of a
      ;; closed curve
      (let* ((from (piece-from first)) (chord (%v- (piece-to first) from))
             (parts (- (first (third (piece-source last))) (first (third (piece-source first)))))
             (way (if (and (eq :spline (entity-handle-kind curve)) (/= 0 parts))
                      parts
                      (- (%smooth-parameter-at curve (%v+ from (%v* 2/3 chord)))
                         (%smooth-parameter-at curve (%v+ from (%v* 1/3 chord))))))
             (whole (eql (piece-from-node first) (piece-to-node last))))
        (setf (area-edge-smooth edge) curve
              (area-edge-whole edge) whole
              (area-edge-forward edge) (cond ((eq :ellipse (entity-handle-kind curve)) (< (mod way (* 2 pi)) pi))
                                             ;; AutoCAD keeps the direction of a whole spline
                                             (t (or (plusp way) (and whole (not (%command-bricscad-p)))))))
        (%set-smooth-range edge)))
    edge))

(defun %ellipse-parameter-at (data point)
  "The parameter of the ellipse of DATA at POINT, from 0 to less than a turn."
  (let* ((way (%v- point (%xy (%group data 10)))) (major (%xy (%group data 11))) (minor (%xy (%ellipse-minor-axis data)))
         (angle (mod (atan (/ (%dot-product way minor) (%dot-product minor minor))
                           (/ (%dot-product way major) (%dot-product major major)))
                     (* 2 pi))))
    (if (< (- (* 2 pi) angle) 1d-9) 0.0d0 angle)))

(defun %cycle-edges (cycle curves)
  "The edges of CYCLE, pieces that go on with each other as one."
  (flet ((curve (piece) (let ((index (%piece-index piece))) (and index (car (aref curves index))))))
    (let ((first (first cycle)))
      (if (and (curve first) (eq :circle (entity-handle-kind (curve first)))
               (every (lambda (piece) (eql (%piece-index piece) (%piece-index first))) cycle))
          (%full-circle-edges cycle)
          (let* ((ends (loop for (piece next) on (append cycle (list first)) for at from 1 while next
                             unless (%one-edge-p piece next (curve piece)) collect at))
                 (cycle (if ends (append (nthcdr (first ends) cycle) (subseq cycle 0 (first ends))) cycle))
                 (run '()) (edges '()))
            (loop for (piece . more) on cycle
                  do (push piece run)
                     (when (or (null more) (not (%one-edge-p piece (first more) (curve piece))))
                       (push (%run-edge (nreverse run) (curve piece)) edges) (setf run '())))
            (nreverse edges))))))

(defun %closed-gaps (edges)
  "EDGES as the product closes the gaps: BricsCAD keeps an edge for each, AutoCAD moves the corner."
  (unless (every #'area-edge-index edges)
    (%report-edit-option "a small gap between the curves around an area"
                         "up to a pixel is closed, and the corner is where the curves would meet"
                         "up to an eighth of a pixel is closed, by an edge"))
  (if (or (%command-bricscad-p) (every #'area-edge-index edges))
      edges
      (loop with around = (cons (first (last edges)) (append edges (list (first edges))))
            for (before edge after) on around while after
            if (area-edge-index edge)
              collect edge
            else
              do ;; where the two curves would meet; an end of the first one when they are parallel
                 (multiple-value-bind (at u du) (%corner-place before t)
                   (multiple-value-bind (other v dv) (%corner-place after nil)
                     (let* ((met (%meet-near at u du other v dv)) (corner (and met (funcall at met))))
                       (unless (and corner (< (%distance-2d corner (area-edge-to before))
                                              (* 2 (%distance-2d (area-edge-from edge) (area-edge-to edge)))))
                         (setf corner (if (< (area-edge-index before) (area-edge-index after))
                                          (area-edge-to before)
                                          (area-edge-from after))))
                       (setf (area-edge-to before) corner (area-edge-from after) corner)))))))

;;; --- where a loop starts ------------------------------------------------------------------------------------------

(defun %edge-right-of (edge point)
  "How far a ray from POINT to the right goes until it meets EDGE, or NIL."
  (let ((ray (list nil point (list (+ (first point) 1d6) (second point)) 0.0d0))
        (span (list nil (area-edge-from edge) (area-edge-to edge) (area-edge-bulge edge))))
    (let ((places (if (area-edge-smooth edge)
                      (loop for piece on (%smooth-edge-points edge) while (rest piece)
                            append (%spans-meet ray (list nil (first piece) (second piece) 0.0d0)))
                      (%spans-meet ray span))))
      (and places (- (reduce #'min places :key #'first) (first point))))))

(defun %smooth-parameter-at (entity point)
  "The parameter of the ellipse or the spline ENTITY at POINT."
  (if (eq :ellipse (entity-handle-kind entity))
      (%ellipse-parameter-at (entity-handle-data entity) point)
      (%spline-place entity point)))

(defun %smooth-place (entity)
  "The function from the parameter to the point of the ellipse or the spline ENTITY."
  (if (eq :ellipse (entity-handle-kind entity))
      (let ((data (entity-handle-data entity))) (lambda (u) (%xy (%ellipse-point data u))))
      (let ((form (%spline-form entity))) (lambda (u) (%xy (%spline-point form u))))))

(defun %set-smooth-range (edge)
  "Say in EDGE, of an ellipse or a spline, where it starts and how far it goes, from its points."
  (let* ((entity (area-edge-smooth edge)) (turn (* 2 pi)) (forward (area-edge-forward edge)))
    (multiple-value-bind (start sweep)
        (if (eq :ellipse (entity-handle-kind entity))
            (if (area-edge-whole edge)
                (values 0.0d0 (if forward turn (- turn)))
                (let* ((from (%smooth-parameter-at entity (area-edge-from edge)))
                       (sweep (mod (- (%smooth-parameter-at entity (area-edge-to edge)) from) turn)))
                  (values from (if forward sweep (- sweep turn)))))
            (multiple-value-bind (low high) (%spline-ends (%spline-form entity))
              (let ((from (%smooth-parameter-at entity (area-edge-from edge)))
                    (to (%smooth-parameter-at entity (area-edge-to edge))) (near (* 1d-9 (- high low))))
                ;; the two ends of a closed spline are at one point
                (cond ((area-edge-whole edge) (setf from (if forward low high) to (if forward high low)))
                      ((and forward (< to (+ from near)))
                       (if (< (abs (- from high)) near) (setf from low) (setf to high)))
                      ((and (not forward) (< from (+ to near)))
                       (if (< (abs (- from low)) near) (setf from high) (setf to low))))
                (values from (- to from)))))
      (setf (area-edge-start edge) start (area-edge-sweep edge) sweep))))

(defun %corner-place (edge at-end)
  "(values FUNCTION PARAMETER STEP): EDGE as a function, and where it is at its beginning or its end."
  (if (area-edge-smooth edge)
      (values (%smooth-place (area-edge-smooth edge))
              (+ (area-edge-start edge) (if at-end (area-edge-sweep edge) 0))
              (* 1d-4 (abs (area-edge-sweep edge))))
      (let* ((from (area-edge-from edge)) (to (area-edge-to edge)) (bulge (area-edge-bulge edge)))
        (if (zerop bulge)
            (values (lambda (u) (%v+ from (%v* u (%v- to from)))) (if at-end 1.0d0 0.0d0) 1d-4)
            (let* ((centre (%span-centre from to bulge)) (radius (%distance-2d centre from)))
              (values (lambda (u) (list (+ (first centre) (* radius (cos u))) (+ (second centre) (* radius (sin u)))))
                      (%point-angle centre (if at-end to from)) 1d-4))))))

(defun %exact-corners (edges)
  "EDGES with the corners where the curves themselves meet, not the chords in their place."
  (loop for (edge next) on (append edges (list (first edges))) while next
        when (and (not (eq edge next)) (area-edge-index edge) (area-edge-index next) (or (area-edge-smooth edge) (area-edge-smooth next)))
          do (multiple-value-bind (at u du) (%corner-place edge t)
               (multiple-value-bind (other v dv) (%corner-place next nil)
                 (let* ((met (%meet-near at u du other v dv)) (corner (and met (funcall at met))))
                   ;; far away it is another one, of curves that only touch
                   (when (and corner (< (%distance-2d corner (area-edge-to edge))
                                        (* 1d-2 (+ (%distance-2d (area-edge-from edge) (area-edge-to edge))
                                                   (%distance-2d (area-edge-from next) (area-edge-to next))))))
                     (setf (area-edge-to edge) corner (area-edge-from next) corner))))))
  (dolist (edge edges edges)
    (when (area-edge-smooth edge) (%set-smooth-range edge))))

(defun %smooth-edge-points (edge)
  (let ((at (%smooth-place (area-edge-smooth edge))) (start (area-edge-start edge)))
    (loop for u in (%samples start (+ start (area-edge-sweep edge)) 128) collect (funcall at u))))

(defun %started-edges (edges depth point)
  "EDGES from the one on that the product begins with."
  (flet ((from (edge) (let ((at (position edge edges))) (append (nthcdr at edges) (subseq edges 0 at))))
         (least (edges key) (let ((best nil) (least nil))
                              (dolist (edge edges best)
                                (let ((value (funcall key edge)))
                                  (when (and value (or (null least) (< value least))) (setf best edge least value)))))))
    (cond ((%command-bricscad-p)
           (let ((arcs (remove-if (lambda (edge)
                                    (or (member (area-edge-index edge) (overlaps-lost *overlaps*))
                                        (and (zerop (area-edge-bulge edge))
                                             (not (and (area-edge-smooth edge)
                                                       (eq :ellipse (entity-handle-kind (area-edge-smooth edge))))))))
                                  edges)))
             (cond ((and arcs (area-edge-whole (first arcs)))
                    ;; a whole circle begins at angle 0
                    (from (least edges (lambda (edge) (- (first (area-edge-from edge)))))))
                   (arcs (from (least arcs (lambda (edge)
                                             (if (area-edge-smooth edge)
                                                 (area-edge-start edge)
                                                 (%arc-start-angle (area-edge-from edge) (area-edge-to edge)
                                                                   (area-edge-bulge edge)))))))
                   (t (let ((entity (reduce #'min (remove nil (mapcar #'area-edge-index edges)))))
                        (from (least (remove entity edges :key #'area-edge-index :test-not #'eql) #'area-edge-part)))))))
          ((plusp depth)
           ;; the leftmost vertex, the upper one of two
           (from (let ((left (reduce #'min edges :key (lambda (edge) (first (area-edge-from edge))))))
                   (least (remove-if (lambda (edge) (< (+ left 1d-7) (first (area-edge-from edge)))) edges)
                          (lambda (edge) (- (second (area-edge-from edge))))))))
          (t (let* ((hit (or (least edges
                                    (lambda (edge)
                                      (let ((far (%edge-right-of edge point)))
                                        ;; at a vertex: the edge that ends there
                                        (and far (if (< (%distance-2d (area-edge-to edge) (list (+ (first point) far) (second point))) 1d-9)
                                                     (- far 1d-6)
                                                     far)))))
                             (first edges)))
                    (edges (from hit)))
               ;; an ellipse or a spline that it meets is the first edge; else it is the one after that, for a polyline
               ;; begins where the edge ends
               (if (area-edge-smooth hit) edges (append (rest edges) (list (first edges)))))))))

;;; --- all together -------------------------------------------------------------------------------------------------

(defun %area-loops (host point)
  "The loops of the area around POINT, the outer one first, or NIL."
  (let* ((curves (%boundary-curves host)) (spans (%boundary-spans curves)) (pieces (%split-spans spans))
         (limit (%greatest-gap host)))
    (%number-the-ends pieces)
    (when limit
      (let ((bridges (%bridges pieces limit)))
        (when bridges
          (setf pieces (%split-spans (append spans bridges)))
          (%number-the-ends pieces))))
    (multiple-value-bind (single overlaps)
        (%without-twins (remove-if (lambda (piece) (eql (piece-from-node piece) (piece-to-node piece))) pieces) curves)
      (let ((*overlaps* overlaps))
        (loop for (depth . cycle) in (%area-cycles (%without-loose-ends single) point)
              for edges = (%started-edges (%exact-corners (%closed-gaps (%cycle-edges cycle curves))) depth point)
              collect (make-area-loop :edges edges :depth depth
                                      :sources (remove-duplicates
                                                (loop for index in (%source-indices cycle edges)
                                                      collect (cdr (aref curves index))))))))))

(defun %source-indices (cycle edges)
  "The indices of the curves that the loop of the pieces CYCLE and of EDGES comes from, in their order."
  (let* ((sharing (loop for (piece . index) in (overlaps-shared *overlaps*)
                        when (find-if (lambda (own) (equal (%same-piece-key own) (%same-piece-key piece))) cycle)
                          collect index))
         ;; not a polyline that is the whole loop itself
         (others (loop for index in (remove-duplicates sharing)
                       unless (= (count index sharing) (length cycle)) collect index))
         (own (loop for edge in edges for index = (area-edge-index edge)
                    when (and index (not (member index (overlaps-lost *overlaps*)))) collect index)))
    (sort (remove-duplicates (append others own)) #'<)))

(defun %loop-spans (loop)
  (loop for edge in (area-loop-edges loop)
        append (if (area-edge-smooth edge)
                   (loop for (from to) on (%smooth-edge-points edge) while to collect (list nil from to 0.0d0))
                   (list (list nil (area-edge-from edge) (area-edge-to edge) (area-edge-bulge edge))))))

(defun %texts-of (host entity)
  "The texts that ENTITY shows: itself, that of a dimension, those of an insert with its attributes."
  (case (entity-handle-kind entity)
    ((:text :mtext :attdef) (list entity))
    (:dimension (loop for part in (%dimension-block-entities host (%entity-group-value entity 2))
                      when (and part (eq :mtext (entity-handle-kind part))) return (list part)))
    (:insert (let ((attributes (loop for handle in (%entity-subentity-handles host entity)
                                     for part = (cador-find-entity-by-handle host handle)
                                     when (and part (eq :attrib (entity-handle-kind part))) collect part))
                   (texts (let ((*insert-parts* :texts)) (%insert-edges host entity))))
               (if (%command-bricscad-p) (append texts attributes) (append attributes (reverse texts)))))))

(defun %text-loops (host loops)
  "The loops that a hatch of LOOPS leaves free around the texts in it, or partly in it. AutoCAD has the last one first."
  (when loops
    (let* ((spans (mapcar (lambda (loop) (cons (area-loop-depth loop) (%loop-spans loop))) loops))
           (outer (cdr (first spans))) (entities (%selectable-entities host)))
      (flet ((place (text)
               ;; in AutoCAD the text itself decides, without what is left free around it
               (let* ((box (%text-loop text text (if (%command-bricscad-p) 1/4 0)))
                      (sides (%loop-spans box)) (corner (area-edge-from (first (area-loop-edges box)))))
                 (cond ((some (lambda (side) (some (lambda (span) (%spans-meet side span)) outer)) sides) :across)
                       ((not (%inside-loops-p (list outer) corner)) nil)
                       ((or (%inside-loops-p (mapcar #'cdr spans) corner)
                            (some (lambda (side)
                                    (loop for (nil . island) in (rest spans)
                                            thereis (some (lambda (span) (%spans-meet side span)) island)))
                                  sides))
                        :inside)
                       (t :island)))))
        (loop for entity in (if (%command-bricscad-p) (reverse entities) entities)
              append (loop for text in (%texts-of host (%seen-entity host entity))
                           for loop = (%text-loop text entity) for place = (and loop (place text))
                           when place do (setf (area-loop-text loop) place) and collect loop))))))

(defun %text-loop (text &optional (source text) (margin 1/4))
  "The loop around the entity TEXT, which SOURCE shows, or NIL."
  (let ((corners (%text-box-corners text margin)))
    (and corners
         (make-area-loop :depth 1 :text :inside :sources (list source)
                         :edges (loop for (from to) on (append corners (list (first corners))) while to
                                      collect (make-area-edge :from from :to to :bulge 0.0d0))))))

(defconstant +ascent-above-capitals+ 0.264667d0
  "What Arial has above its capitals, for a text of height 1.")
(defconstant +descent+ 0.296044d0 "What Arial has below the base line.")

(defun %mtext-cell-sides (entity)
  "What the letters of an MTEXT have around their ink, at the left, right, top and bottom: AutoCAD puts the quarter of
the height around that."
  (let ((height (%text-number entity 40 1.0d0)) (given (%text-number entity 41 0.0d0)))
    (or (handler-case
            (let* ((lines (loop for runs in (%mtext-runs (format nil "~{~A~}" (mapcar #'%com-string
                                                                                      (append (%entity-groups entity 3)
                                                                                              (%entity-groups entity 1))))
                                                         height)
                                append (if (plusp given) (%wrapped-line runs height given) (list runs))))
                   (lines (remove nil lines)) (left 0.0d0) (right 0.0d0) (widest 0.0d0) (below 0.0d0) (over 0.0d0))
              (when lines
                (dolist (runs lines)
                  (destructuring-bind (size string &rest more) (first runs)
                    (declare (ignore more))
                    (setf left (max left (nth-value 3 (%ink string size)))))
                  (multiple-value-bind (width low high size) (%mtext-line-box runs height)
                    (setf over (max over (- high size)))
                    (destructuring-bind (size string &optional mark &rest more) (first (last runs))
                      (declare (ignore more))
                      (multiple-value-bind (ink-width y0 y1 x0 x1 advance) (%ink string size)
                        (declare (ignore ink-width y0 y1 x0))
                        (setf right (max right (+ width (if mark 0 (- advance x1)))))))
                    (setf widest (max widest width) below (- low))))
                (list left (- right widest) (- (* height +ascent-above-capitals+) over) (- (* height +descent+) below))))
          (unknown-mtext-code () nil))
        '(0 0 0 0))))

(defun %text-box-corners (entity &optional (margin 1/4))
  "The corners of the box that a hatch leaves free, MARGIN, a part of the height, around the text; counter-clockwise from
the lower left one."
  (let ((bricscad (%command-bricscad-p)))
    (if (eq :mtext (entity-handle-kind entity))
        (destructuring-bind (d c a b)
            (%mtext-corners entity :margin margin :as-ink t :sides (and (not bricscad) (%mtext-cell-sides entity)))
          (mapcar #'%xy (list a b c d)))
        (let ((corners (%text-corners entity :bricscad bricscad :margin margin)))
          (when corners
            (destructuring-bind (a b d c)
                (let ((axes (%plane-axes (%3d (or (%entity-group-value entity 210) '(0 0 1))))))
                  (mapcar (lambda (corner) (%plane->world axes corner)) corners))
              (mapcar #'%xy (list a b c d))))))))

(defun %from-lower-left (points)
  "The cycle POINTS from the leftmost one, the lower one of two."
  (let ((first (first points)))
    (dolist (point points)
      (let ((right (- (first point) (first first))))
        (when (or (< right -1d-9) (and (< (abs right) 1d-9) (< (second point) (second first)))) (setf first point))))
    (let ((at (position first points))) (append (nthcdr at points) (subseq points 0 at)))))

(defun %mtext-frames (host loops point)
  "The frames of the MTEXTs and of the texts of dimensions in the area of LOOPS around POINT, as polylines of -BOUNDARY,
which AutoCAD makes: as wide as they were given, and without a margin; the other texts have none."
  (loop with outer = (list (%loop-spans (first loops)))
        for entity in (reverse (%selectable-entities host))
        for text = (first (and (member (entity-handle-kind entity) '(:mtext :dimension)) (%texts-of host entity)))
        for (upper-left upper-right lower-left lower-right) = (and text (mapcar #'%xy (%mtext-corners text)))
        for corners = (and text (%from-lower-left (list lower-left upper-left upper-right lower-right)))
        for sides = (loop for (from to) on (append corners (list (first corners))) while to collect (list nil from to 0.0d0))
        when (and corners
                  (%inside-loops-p outer lower-left)
                  (notany (lambda (side) (some (lambda (span) (%spans-meet side span)) (first outer))) sides))
          collect (mapcar (lambda (corner) (cons corner 0.0d0))
                          ;; the other way round for the one that has POINT in it
                          (if (%inside-loops-p (list sides) point) (reverse corners) corners))))

(defun %area-loop-polyline-p (loop) (notany #'area-edge-smooth (area-loop-edges loop)))

(defun %area-loop-pairs (loop)
  "((X Y) . BULGE) of the vertices of LOOP."
  (loop for edge in (area-loop-edges loop) collect (cons (area-edge-from edge) (area-edge-bulge edge))))

(defun %smooth-edge-groups (edge)
  "The groups of EDGE, a part of an ellipse or of a spline, in a hatch."
  (let* ((entity (area-edge-smooth edge)) (data (entity-handle-data entity)) (turn (* 2 pi))
         (from (area-edge-start edge)) (sweep (area-edge-sweep edge)))
    (if (eq :ellipse (entity-handle-kind entity))
        (let ((start (if (minusp sweep) (mod (- from) turn) from)))
          (list (cons 72 3) (cons 10 (%xyz (%group data 10))) (cons 11 (%xyz (%group data 11)))
                (cons 40 (%num (%group data 40))) (cons 50 (%num start)) (cons 51 (%num (+ start (abs sweep))))
                (cons 73 (if (minusp sweep) 0 1))))
        (let* ((form (%spline-form entity)) (low (min from (+ from sweep))) (high (max from (+ from sweep))))
          (multiple-value-bind (knots controls) (%spline-piece form low high)
            (when (minusp sweep)
              (setf knots (mapcar (lambda (knot) (- (+ low high) knot)) (reverse knots)) controls (reverse controls)))
            (append (list (cons 72 4) (cons 94 (sf-degree form)) (cons 73 (if (sf-rational form) 1 0)) (cons 74 0)
                          (cons 95 (length knots)) (cons 96 (length controls)))
                    (loop for knot in knots collect (cons 40 (%num knot)))
                    (loop for (x y nil w) in controls
                          collect (cons 10 (%xyz (list (/ x w) (/ y w)))) when (sf-rational form) collect (cons 42 (%num w)))
                    (list (cons 97 0))))))))

(defun %area-loop-groups (loop)
  "The groups of LOOP in a hatch: a polyline, or edges when it has an ellipse. AutoCAD writes the box of a text as edges."
  (let* ((polyline (and (%area-loop-polyline-p loop) (or (null (area-loop-text loop)) (%command-bricscad-p))))
         ;; 1 external, 2 polyline, 4 derived, 8 the box of a text, 16 the outermost
         (flags (+ (if polyline 2 0)
                   (case (area-loop-text loop)
                     (:across 9)
                     ;; AutoCAD says that the text is in an island
                     (:island (if (%command-bricscad-p) 8 136))
                     (:inside 24)
                     (t (+ 4 (case (area-loop-depth loop) (0 1) (1 16) (t 0)))))))
         (edges (area-loop-edges loop)))
    (if polyline
        (let ((bulged (some (lambda (edge) (/= 0 (area-edge-bulge edge))) edges)))
          (list* (cons 92 flags) (cons 72 (if bulged 1 0)) (cons 73 1) (cons 93 (length edges))
                 (loop for (point . bulge) in (%area-loop-pairs loop)
                       collect (cons 10 (%xyz point)) when bulged collect (cons 42 (%num bulge)))))
        (list* (cons 92 flags) (cons 93 (length edges))
               (loop for edge in edges
                     append (if (area-edge-smooth edge)
                                (%smooth-edge-groups edge)
                                (%span-edge (area-edge-from edge) (area-edge-to edge) (area-edge-bulge edge))))))))
