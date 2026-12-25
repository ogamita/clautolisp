;;;; area-around.lisp -- the area around a point that the curves of the drawing bound, one or several of them:
;;;; -BOUNDARY, the internal points of -HATCH, BPOLY. Measured in AutoCAD 2022, BricsCAD V25.2 and V27:
;;;; probes/sunset/probe-boundaries.lsp.
;;;;
;;;; The curves become spans, are split where they meet, and what ends loosely goes away (command-trim-hatch.lisp). The
;;;; smallest cycle around the point is the outer loop; the outline of each group of curves in it is an island, and so
;;;; is that of a group in an island.
;;;;
;;;; SPEC-UNCERTAIN: AutoCAD also closes a gap of 0.1 between two ends in a view 90 high, although HPGAPTOL is 0;
;;;; BricsCAD and cador do not.

(in-package #:clautolisp.cador)

(defstruct (area-edge (:conc-name area-edge-))
  "One edge of a loop: a line, an arc, or the part of ELLIPSE between two parameters. INDEX is that of the entity, FROM
and TO are points, PART says how far on in the entity it is, WHOLE is true of a full ellipse and of the halves of a full circle, FORWARD of an ellipse that goes its own way."
  index part from to bulge ellipse whole forward)

(defstruct (area-loop (:conc-name area-loop-))
  "EDGES in their order; DEPTH is 0 for the outer loop and 1 for an island in it. TEXT is the entity of the loop around
a text."
  edges depth sources text)

(defvar *area-entities* nil "The entities that %AREA-LOOPS looks at, or NIL for all.")

;;; --- the curves ---------------------------------------------------------------------------------------------------

(defun %boundary-curves (host)
  "((CURVE . ENTITY) ...), a vector, the oldest entity first: CURVE is ENTITY or a part of it."
  (coerce (loop for entity in (or *area-entities* (reverse (%selectable-entities host)))
                unless (member (entity-handle-kind entity) '(:text :mtext :attdef :solid :trace))
                  append (loop for curve in (%edge-curves host entity) collect (cons curve entity)))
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

(defun %without-twins (pieces)
  "Numbered PIECES without those that lie on an earlier one."
  (let ((seen (make-hash-table :test #'equal)))
    (remove-if (lambda (piece)
                 (let* ((from (piece-from-node piece)) (to (piece-to-node piece)) (turned (< to from))
                        (key (list (min from to) (max from to)
                                   (round (if turned (- (piece-bulge piece)) (piece-bulge piece)) 1d-6))))
                   (or (gethash key seen) (progn (setf (gethash key seen) t) nil))))
               pieces)))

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

(defun %one-edge-p (piece next curve)
  "Whether NEXT goes on with the edge of PIECE, both of CURVE."
  (and (eql (%piece-index piece) (%piece-index next))
       (or (eq :ellipse (entity-handle-kind curve))
           (destructuring-bind ((part half) (next-part next-half))
               (list (third (piece-source piece)) (third (piece-source next)))
             (and (eql part next-part)
                  (or (eql half next-half)
                      ;; AutoCAD keeps the vertex between the halves of an arc, BricsCAD that of a circle at angle 0
                      (and (%command-bricscad-p) (/= 0 (piece-bulge piece))
                           (not (and (eq :circle (entity-handle-kind curve)) (%at-angle-0-p piece))))))))))

(defun %run-edge (run curve)
  "The edge of the pieces RUN of CURVE."
  (let* ((first (first run)) (last (first (last run)))
         (edge (make-area-edge :index (%piece-index first) :part (first (third (piece-source first)))
                               :from (piece-from first) :to (piece-to last)
                               :bulge (if (zerop (piece-bulge first))
                                          0.0d0
                                          (tan (loop for piece in run sum (atan (piece-bulge piece))))))))
    (when (eq :ellipse (entity-handle-kind curve))
      (let* ((data (entity-handle-data curve))
             (way (- (%ellipse-parameter-at data (piece-to first)) (%ellipse-parameter-at data (piece-from first)))))
        (setf (area-edge-ellipse edge) curve
              (area-edge-whole edge) (eql (piece-from-node first) (piece-to-node last))
              ;; a chord is a small part of a turn
              (area-edge-forward edge) (< (mod way (* 2 pi)) pi))))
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
  (flet ((curve (piece) (car (aref curves (%piece-index piece)))))
    (let ((first (first cycle)))
      (if (and (eq :circle (entity-handle-kind (curve first)))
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

;;; --- where a loop starts ------------------------------------------------------------------------------------------

(defun %edge-right-of (edge point)
  "How far a ray from POINT to the right goes until it meets EDGE, or NIL."
  (let ((ray (list nil point (list (+ (first point) 1d6) (second point)) 0.0d0))
        (span (list nil (area-edge-from edge) (area-edge-to edge) (area-edge-bulge edge))))
    (let ((places (if (area-edge-ellipse edge)
                      (loop for piece on (%ellipse-edge-points edge) while (rest piece)
                            append (%spans-meet ray (list nil (first piece) (second piece) 0.0d0)))
                      (%spans-meet ray span))))
      (and places (- (reduce #'min places :key #'first) (first point))))))

(defun %ellipse-edge-points (edge)
  (let* ((data (entity-handle-data (area-edge-ellipse edge))))
    (multiple-value-bind (from sweep) (%ellipse-edge-range edge)
      (loop for u in (%samples from (+ from sweep) 128) collect (%xy (%ellipse-point data u))))))

(defun %ellipse-edge-range (edge)
  "(values FROM SWEEP), the parameters of an ellipse EDGE."
  (let* ((data (entity-handle-data (area-edge-ellipse edge))) (turn (* 2 pi)))
    (if (area-edge-whole edge)
        (values 0.0d0 (if (area-edge-forward edge) turn (- turn)))
        (let* ((from (%ellipse-parameter-at data (area-edge-from edge))) (to (%ellipse-parameter-at data (area-edge-to edge)))
               (sweep (mod (- to from) turn)))
          (values from (if (area-edge-forward edge) sweep (- sweep turn)))))))

(defun %started-edges (edges depth point)
  "EDGES from the one on that the product begins with."
  (flet ((from (edge) (let ((at (position edge edges))) (append (nthcdr at edges) (subseq edges 0 at))))
         (least (edges key) (let ((best nil) (least nil))
                              (dolist (edge edges best)
                                (let ((value (funcall key edge)))
                                  (when (and value (or (null least) (< value least))) (setf best edge least value)))))))
    (cond ((%command-bricscad-p)
           (let ((arcs (remove-if (lambda (edge) (and (zerop (area-edge-bulge edge)) (null (area-edge-ellipse edge)))) edges)))
             (cond ((and arcs (area-edge-whole (first arcs)))
                    ;; a whole circle begins at angle 0
                    (from (least edges (lambda (edge) (- (first (area-edge-from edge)))))))
                   (arcs (from (least arcs (lambda (edge)
                                             (if (area-edge-ellipse edge)
                                                 (nth-value 0 (%ellipse-edge-range edge))
                                                 (%arc-start-angle (area-edge-from edge) (area-edge-to edge)
                                                                   (area-edge-bulge edge)))))))
                   (t (let ((entity (reduce #'min edges :key #'area-edge-index)))
                        (from (least (remove entity edges :key #'area-edge-index :test-not #'eql) #'area-edge-part)))))))
          ((plusp depth)
           ;; the leftmost vertex, the upper one of two
           (from (let ((left (reduce #'min edges :key (lambda (edge) (first (area-edge-from edge))))))
                   (least (remove-if (lambda (edge) (< (+ left 1d-7) (first (area-edge-from edge)))) edges)
                          (lambda (edge) (- (second (area-edge-from edge))))))))
          (t (let* ((hit (or (least edges (lambda (edge) (%edge-right-of edge point))) (first edges))) (edges (from hit)))
               ;; a polyline begins where the edge ends that a ray to the right meets, edges with that one
               (if (some #'area-edge-ellipse edges) edges (append (rest edges) (list (first edges)))))))))

;;; --- all together -------------------------------------------------------------------------------------------------

(defun %area-loops (host point)
  "The loops of the area around POINT, the outer one first, or NIL."
  (let* ((curves (%boundary-curves host))
         (pieces (%split-spans (%boundary-spans curves))))
    (%number-the-ends pieces)
    (setf pieces (%without-loose-ends (%without-twins (remove-if (lambda (piece) (eql (piece-from-node piece) (piece-to-node piece)))
                                                                 pieces))))
    (let ((cycles (%area-cycles pieces point)))
      (loop for (depth . cycle) in cycles
            for edges = (%started-edges (%cycle-edges cycle curves) depth point)
            collect (make-area-loop :edges edges :depth depth
                                    :sources (remove-duplicates
                                              (loop for index in (sort (mapcar #'area-edge-index edges) #'<)
                                                    collect (cdr (aref curves index)))))))))

(defun %text-loops (host loops)
  "The loops that a hatch of LOOPS leaves free around the texts in it."
  (when loops
    (let ((spans (loop for loop in loops
                       collect (loop for edge in (area-loop-edges loop)
                                     append (if (area-edge-ellipse edge)
                                                (loop for (from to) on (%ellipse-edge-points edge) while to
                                                      collect (list nil from to 0.0d0))
                                                (list (list nil (area-edge-from edge) (area-edge-to edge) (area-edge-bulge edge))))))))
      (loop for entity in (reverse (%selectable-entities host))
            when (member (entity-handle-kind entity) '(:text :mtext :attdef))
              append (let ((loop (%text-loop entity)))
                       (when (and loop (%inside-loops-p spans (%v* 1/4 (reduce #'%v+ (mapcar #'area-edge-from
                                                                                              (area-loop-edges loop))))))
                         (list loop)))))))

(defun %text-loop (entity)
  "The loop around the text ENTITY, or NIL."
  (let ((corners (%text-box-corners entity)))
    (and corners
         (make-area-loop :depth 1 :text t :sources (list entity)
                         :edges (loop for (from to) on (append corners (list (first corners))) while to
                                      collect (make-area-edge :from from :to to :bulge 0.0d0))))))

(defun %text-box-corners (entity &optional (margin 1/4))
  "The corners of the box that a hatch leaves free, MARGIN, a part of the height, around the text; counter-clockwise."
  (let* ((bricscad (%command-bricscad-p)) (kind (entity-handle-kind entity))
         (corners (if (eq :mtext kind)
                      (%mtext-corners entity :margin margin :as-ink bricscad)
                      (%text-corners entity :bricscad bricscad :margin margin))))
    (when corners
      (destructuring-bind (a b d c)
          (if (eq :mtext kind)
              corners
              (let ((axes (%plane-axes (%3d (or (%entity-group-value entity 210) '(0 0 1))))))
                (mapcar (lambda (corner) (%plane->world axes corner)) corners)))
        (mapcar #'%xy (list a b c d))))))

(defun %area-loop-polyline-p (loop) (notany #'area-edge-ellipse (area-loop-edges loop)))

(defun %area-loop-pairs (loop)
  "((X Y) . BULGE) of the vertices of LOOP."
  (loop for edge in (area-loop-edges loop) collect (cons (area-edge-from edge) (area-edge-bulge edge))))

(defun %ellipse-edge-groups (edge)
  (let ((data (entity-handle-data (area-edge-ellipse edge))) (turn (* 2 pi)))
    (multiple-value-bind (from sweep) (%ellipse-edge-range edge)
      (let ((start (if (minusp sweep) (mod (- from) turn) from)))
        (list (cons 72 3) (cons 10 (%xyz (%group data 10))) (cons 11 (%xyz (%group data 11)))
              (cons 40 (%num (%group data 40))) (cons 50 (%num start)) (cons 51 (%num (+ start (abs sweep))))
              (cons 73 (if (minusp sweep) 0 1)))))))

(defun %area-loop-groups (loop)
  "The groups of LOOP in a hatch: a polyline, or edges when it has an ellipse. AutoCAD writes the box of a text as edges."
  (let* ((polyline (and (%area-loop-polyline-p loop) (or (null (area-loop-text loop)) (%command-bricscad-p))))
         ;; 1 external, 2 polyline, 4 derived, 8 the box of a text, 16 the outermost
         (flags (+ (if polyline 2 0)
                   (cond ((area-loop-text loop) 24) (t (+ 4 (case (area-loop-depth loop) (0 1) (1 16) (t 0)))))))
         (edges (area-loop-edges loop)))
    (if polyline
        (let ((bulged (some (lambda (edge) (/= 0 (area-edge-bulge edge))) edges)))
          (list* (cons 92 flags) (cons 72 (if bulged 1 0)) (cons 73 1) (cons 93 (length edges))
                 (loop for (point . bulge) in (%area-loop-pairs loop)
                       collect (cons 10 (%xyz point)) when bulged collect (cons 42 (%num bulge)))))
        (list* (cons 92 flags) (cons 93 (length edges))
               (loop for edge in edges
                     append (if (area-edge-ellipse edge)
                                (%ellipse-edge-groups edge)
                                (%span-edge (area-edge-from edge) (area-edge-to edge) (area-edge-bulge edge))))))))
