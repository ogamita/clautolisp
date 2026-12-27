;;;; entity-fits.lisp -- the Type of a polyline (curves fitted to its vertices) and the offset
;;;; of an ellipse or a spline (activex-emulation).
;;;; Measured in AutoCAD 2022, BricsCAD V25.2 and V27.1: probes/sunset/probe-activex-step4a.lsp
;;;; and -step4b.lsp, probe-pedit-curves.lsp, -2.lsp and -3.lsp.

(in-package #:clautolisp.cador)

;;; --- B-splines ------------------------------------------------------------------------------

(defun %uniform-spline-points (controls degree closed steps)
  "STEPS points for each span of the uniform B-spline of the points CONTROLS; an open one
begins and ends at the first and the last of them; the first point is not repeated in a
closed one."
  ;; a cubic of three points: the middle one twice
  (when (and (not closed) (= degree 3) (= 3 (length controls)))
    (setf controls (list (first controls) (second controls) (second controls) (third controls))))
  (let* ((n (length controls)) (spans (if closed n (- n degree)))
         (vector (coerce (if closed (append controls (subseq controls 0 degree)) controls) 'vector))
         (knots (make-array (+ (length vector) degree 1))))
    (dotimes (i (length knots))
      (setf (aref knots i) (if closed (- i degree) (max 0 (min spans (- i degree))))))
    (append (loop for span below spans
                  append (loop for step below steps
                               collect (clautolisp.autolisp-host:de-boor (+ span (/ step steps)) (+ span degree) degree
                                                 knots vector)))
            (unless closed (last controls)))))

;;; --- Arcs through points -------------------------------------------------------------------------
;;;
;;; Two arcs between two points. The tangent at a point is between the directions of the two
;;; segments that meet there, each weighted by the length of the other one, and by the sine of
;;; the turn at its other end. At the ends of an open polyline it is that of the circle
;;; through the three first or last points.

(defun %signed-angle (from to)
  "The angle from the vector FROM to TO, in ]-pi, pi]."
  (atan (%plane-cross from to) (%dot-product from to)))

(defun %mirrored-direction (direction axis)
  (%v- (%v* (* 2 (%dot-product direction axis)) axis) direction))

(defun %fit-tangents (points closed)
  "The unit tangents at POINTS, no two of which that follow each other are the same; NIL for
one that has none."
  (let* ((n (length points)) (points (coerce points 'vector)) (count (if closed n (1- n)))
         (directions (make-array count)) (lengths (make-array count)))
    (dotimes (i count)
      (let ((v (%v- (aref points (mod (1+ i) n)) (aref points i))))
        (setf (aref lengths i) (%vlen v) (aref directions i) (%vunit v))))
    (flet ((turn (i)
             ;; the sine of the turn at the point I, 1 at an end
             (if (and (not closed) (or (<= i 0) (>= i (1- n))))
                 1
                 (abs (%plane-cross (aref directions (mod (1- i) n)) (aref directions (mod i n))))))
           (between (i before after)
             (let ((v (%v+ (%v* (* before (aref lengths (mod i n))) (aref directions (mod (1- i) n)))
                           (%v* (* after (aref lengths (mod (1- i) n))) (aref directions (mod i n))))))
               (and (> (%vlen v) (* 1d-12 (+ (aref lengths (mod i n)) (aref lengths (mod (1- i) n)))))
                    (%vunit v)))))
      (loop for i below n
            collect (cond ((or closed (< 0 i (1- n)))
                           ;; none, back on its steps
                           (or (between i (turn (1+ i)) (turn (1- i))) (between i 1 1)))
                          ((= count 1) (aref directions 0))
                          (t (let ((inner (if (= i 0) 1 (- n 2))) (chord (if (= i 0) 0 (1- count))))
                               (%mirrored-direction (or (between inner 1 1) (aref directions chord))
                                                    (aref directions chord)))))))))

(defun %arc-pair (p q from to)
  "(BULGE MIDDLE BULGE) of the two arcs from P to Q with the tangents FROM and TO, that of the
straight line when there is none; NIL for a straight line."
  (let* ((chord (%v- q p)) (a (%signed-angle chord (or from chord)))
         (b (%signed-angle chord (or to chord))))
    (unless (and (< (abs a) 1d-10) (< (abs b) 1d-10))
      (let* ((join (if (plusp (* a b))
                       ;; an S
                       (* -2 (signum a) (atan (sqrt (* (tan (/ (abs a) 2)) (tan (/ (abs b) 2))))))
                       0.0d0))
             (first (/ (+ a join) 2)) (second (/ (+ join b) 2)) (opening (sin (- second first)))
             (along (if (< (abs opening) 1d-12) 1/2 (/ (sin second) opening))))
        (list (tan (/ (- join a) 4))
              (%v+ p (%rotate (%v* along chord) first))
              (tan (/ (- b join) 4)))))))

(defun %plain-arcs (points closed)
  "What %FIT-ARCS gives for POINTS none of which is there twice."
  (if (rest points)
      (let ((tangents (%fit-tangents points closed)))
        (loop for (p . more) on points for (from . others) on tangents
              for q = (or (first more) (and closed (first points)))
              collect (and q (%arc-pair p q from (first (or others tangents))))))
      (list nil)))

(defun %fit-arcs (points closed)
  "For each of POINTS, what %ARC-PAIR gives for the segment after it. A point that is there
twice is an end for both sides."
  (let* ((points (mapcar #'%flat points))
         (twice (loop for (p q) on (if closed (append points (list (first points))) points)
                      for i from 1 while q
                      when (%same-point-p p q) return i)))
    (cond ((null twice) (%plain-arcs points (and closed (rest (rest points)))))
          ((not closed) (append (%plain-arcs (subseq points 0 twice) nil)
                                (%fit-arcs (nthcdr twice points) nil)))
          ;; an open one that begins after the point
          (t (let ((arcs (%fit-arcs (append (nthcdr twice points) (subseq points 0 twice)) nil))
                   (before (- (length points) twice)))
               (append (nthcdr before arcs) (subseq arcs 0 before)))))))

;;; --- The vertices of a fitted polyline -----------------------------------------------------------

(defun %set-polyline-run (host entity vertices)
  "Make VERTICES those of the POLYLINE ENTITY: each a vertex it has, or the groups of a new one.
They are found in the order they were made: after the first new one, all are made again, and
follow the old ones there, before what was made since."
  (let* ((parts (%entity-parts host entity)) (drawing (cador-active-drawing host))
         (stay (loop for vertex in vertices while (entity-handle-p vertex) collect vertex))
         (made (nthcdr (length stay) vertices)))
    (flet ((groups (vertex) (if (entity-handle-p vertex) (entity-handle-data vertex) vertex)))
      (dolist (part parts)
        (unless (or (member part stay) (and (null made) (not (eq :vertex (entity-handle-kind part)))))
          (setf (entity-handle-deleted-p part) t)))
      (when made
        (let ((before (drawing-creation-order drawing))
              (last (entity-handle-id (or (first (last parts)) entity))))
          (dolist (new (append made (remove :vertex parts :key #'entity-handle-kind)))
            (clautolisp.drawing:add-entity drawing (%drop-groups (copy-tree (groups new)) -1 5)
                                           :block (entity-handle-block entity)))
          ;; the newest is the first of the order
          (let* ((new (ldiff (drawing-creation-order drawing) before))
                 (old (member last before :test #'string=)))
            (when old
              (setf (drawing-creation-order drawing) (append (ldiff before old) new old)))))))))

(defun %vertex-with (groups flags &rest codes-and-values)
  "The GROUPS of a vertex with FLAGS and the values; one of 0 only where there is one already."
  (setf groups (%put-group groups 70 flags))
  (loop for (code value) on codes-and-values by #'cddr
        when (or (consp value) (/= 0 value) (%group groups code))
          do (setf groups (%put-group groups code value)))
  groups)

(defun %running-widths (points from to)
  "For each of POINTS its (START END) widths, which go from FROM to TO along the line; the way
back to the first of a closed one is as wide as its end."
  (let* ((lengths (loop for (p q) on points collect (if q (%vlen (%v- q p)) 0.0d0)))
         (total (reduce #'+ lengths)) (done 0.0d0))
    (flet ((width () (if (zerop total) from (+ from (* (- to from) (/ done total))))))
      (loop for length in lengths
            collect (list (width) (progn (incf done length) (width)))))))

(defun %arc-length (from to bulge)
  (let ((chord (%vlen (%v- to from))) (bulge (abs bulge)))
    (if (< bulge 1d-9) chord (/ (* chord (1+ (* bulge bulge)) (atan bulge)) bulge))))

(defun %fitted-run (own closed again)
  "The vertices of the polyline of the vertices OWN with arcs fitted to them; AGAIN: it had some."
  (loop with points = (loop for vertex in own collect (%flat (%3d (%entity-group-value vertex 10)))) for (vertex . more) on own
        for groups = (entity-handle-data vertex)
        for (start middle end) in (%fit-arcs (mapcar (lambda (vertex)
                                                       (%3d (%entity-group-value vertex 10)))
                                                     own)
                                             closed)
        for from = (%num (%group groups 40 0.0d0))
        for to = (%num (%group groups 41 0.0d0))
        for point in points
        for next in (append (rest points) points)
        ;; the width changes along the two arcs
        for half = (if middle
                       (let ((first (%arc-length point middle start)) (second (%arc-length middle next end)))
                         (+ from (* (- to from) (/ first (+ first second)))))
                       to)
        ;; AutoCAD leaves the bulge of the last vertex of an open one
        for bulge = (if (or more closed again (%bricscad-p)) (or start 0.0d0) (%num (%group groups 42 0.0d0)))
        do (setf (entity-handle-data vertex)
                 (%vertex-with groups (logandc2 (%group groups 70 0) 25) 41 half 42 bulge))
        collect vertex
        when middle
          collect (%vertex-with groups 1 10 (append middle (cddr (%3d (%group groups 10))))
                                40 half 41 to 42 end)))

(defun %splined-run (host own closed degree three-d)
  "The first of the vertices OWN, those of its B-spline, then the others of OWN."
  (let* ((steps (%sysvar-value host "SPLINESEGS" 8)) (steps (if (integerp steps) steps 8))
         (points (%uniform-spline-points
                  (mapcar (lambda (vertex) (%3d (%entity-group-value vertex 10))) own)
                  degree closed (max 1 (abs steps))))
         (base (if three-d 32 0)) (template (entity-handle-data (first own)))
         ;; a negative SPLINESEGS: arcs
         (arcs (if (and (minusp steps) (not three-d))
                   (%fit-arcs points closed)
                   (mapcar (constantly nil) points)))
         (all (loop for point in points for (start middle end) in arcs
                    collect (list point (+ base 8) (or start 0.0d0))
                    when middle collect (list (append middle (cddr point)) (+ base 1) end)))
         (widths (%running-widths (mapcar #'first all) (%num (%group template 40 0.0d0))
                                  (%num (or (%entity-group-value (car (last own)) 41) 0.0d0)))))
    (dolist (vertex own)
      (setf (entity-handle-data vertex)
            (apply #'%vertex-with (entity-handle-data vertex) (+ base 16)
                   ;; BricsCAD forgets the bulges
                   (and (%bricscad-p) (list 42 0.0d0)))))
    (append (list (first own))
            (loop for (point flags bulge) in all for (from to) in widths
                  collect (%vertex-with template flags 10 point 40 from 41 to 42 bulge))
            (rest own))))

(defun %forget-curve-widths (host entity type)
  "Give the vertices of the POLYLINE the end widths they have without its curve, for a new TYPE."
  (let ((flags (%entity-group-value entity 70)) (vertices (%polyline-vertices host entity)))
    (flet ((flagged-p (vertex bit) (logtest bit (%group (entity-handle-data vertex) 70 0)))
           (end-width (vertex from)
             (let ((width (%group (entity-handle-data from) 41)))
               (when width
                 (setf (entity-handle-data vertex)
                       (%vertex-with (entity-handle-data vertex) (%group (entity-handle-data vertex) 70 0)
                                     41 width))))))
      (cond ((logtest 2 (or flags 0))
             ;; BricsCAD: not for a spline
             (unless (and (integerp type) (%bricscad-p))
               (loop for (vertex next) on vertices
                     when (and next (flagged-p next 1) (not (flagged-p vertex 1)))
                       do (end-width vertex next))))
            ;; BricsCAD: the first vertex ends as wide as the curve
            ((and (logtest 4 (or flags 0)) (%bricscad-p) (not (integerp type)))
             (let ((first (find-if-not (lambda (vertex) (flagged-p vertex 9)) vertices))
                   (last (find-if (lambda (vertex) (flagged-p vertex 8)) vertices :from-end t)))
               (when (and first last) (end-width first last))))))))

(defun %fit-polyline (host entity type)
  "Give the POLYLINE the curve TYPE: NIL, :FIT, or the degree of a B-spline. Its new groups, or NIL."
  (let* ((data (entity-handle-data entity)) (flags (%group data 70 0))
         (three-d (logtest 8 flags)) (closed (logtest 1 flags))
         (own (%own-vertices host entity)))
    (if (and (integerp type) (null (rest (rest own))))
        (%refuse-unless-bricscad "Type" type)
        (progn
          (%forget-curve-widths host entity type)
          (%set-polyline-run
           host entity
           (case type
             ((nil) (dolist (vertex own own)
                      (setf (entity-handle-data vertex)
                            (%vertex-with (entity-handle-data vertex) (if three-d 32 0)))))
             (:fit (%fitted-run own closed (logtest 2 flags)))
             (t (%splined-run host own closed type three-d))))
          (let ((surface (case type (2 5) (3 6) ;; BricsCAD keeps that of the last spline
                         (t (if (and (%bricscad-p) (not three-d))
                                (%group data 75 0)
                                0)))))
            (setf data (%put-group data 70 (logior (logandc2 flags 6)
                                                   (case type ((nil) 0) (:fit 2) (t 4)))))
            (if (eql surface (%group data 75 0)) data (%put-group data 75 surface)))))))

(defun %polyline-curve (data)
  "The curve of the POLYLINE of the groups DATA, as %FIT-POLYLINE takes it."
  (let ((flags (%group data 70 0)))
    (cond ((logtest (+ 16 64) flags) nil)
          ((logtest 4 flags) (if (eql 6 (%group data 75)) 3 2))
          ((logtest 2 flags) :fit))))

(defun %fitted-again (host entity)
  "The groups of the POLYLINE ENTITY, whose curve follows the vertices it has now."
  (let ((curve (%polyline-curve (entity-handle-data entity))))
    (or (and curve (%fit-polyline host entity curve))
        (copy-list (entity-handle-data entity)))))

(defun %put-polyline-type (host entity value name types)
  (%fit-polyline host entity (nth (%integer-value value name 0 (1- (length types))) types)))

(define-entity-property "Type" (:polyline-2d)
  :get (position (%polyline-curve data) '(nil :fit 2 3))
  :put (%put-polyline-type host entity value name '(nil :fit 2 3)))
(define-entity-property "Type" (:polyline-3d)
  :get (position (%polyline-curve data) '(nil 2 3))
  :put (%put-polyline-type host entity value name '(nil 2 3)))

(define-entity-property "Closed" (:polyline-2d :polyline-3d)
  :get (%flag-value data 70 1)
  :put (progn (setf (entity-handle-data entity) (%put-flag data 70 1 value))
              (%fitted-again host entity)))

;;; --- The offset of an ellipse or a spline ----------------------------------------------------------
;;;
;;; Both products give a cubic spline near the true offset, each with knots of its own. Here it
;;; is made of pieces, with the points and the derivatives of the true one at their ends.

(defparameter *offset-tolerance* 1d-5
  "How far from the true offset the spline may be, for a curve of size 1.")

(defun %offset-pieces (curve pieces normal distance)
  "The pieces (FROM TO P P' Q Q') of the offset of CURVE by DISTANCE to its right, or NIL when
the offset turns back somewhere."
  (labels ((at (u span)
             (multiple-value-bind (point first second) (funcall curve u span)
               (let ((speed (%vlen first)))
                 (when (< speed 1d-12) (return-from %offset-pieces nil))
                 (let ((factor (+ 1 (* distance (/ (%dot-product (%cross-product first second) normal)
                                                   (expt speed 3))))))
                   (when (<= factor 1d-9) (return-from %offset-pieces nil))
                   (values (%v+ point (%v* (/ distance speed) (%cross-product first normal)))
                           (%v* factor first))))))
           (between (h s p p1 q q1)
             (let ((r (- 1 s)))
               (%v+ (%v+ (%v* (* r r (+ 1 (* 2 s))) p) (%v* (* h s r r) p1))
                    (%v- (%v* (* s s (+ 1 (* 2 r))) q) (%v* (* h s s r) q1)))))
           (cut (from to span size depth)
             (multiple-value-bind (p p1) (at from span)
               (multiple-value-bind (q q1) (at to span)
                 (if (or (zerop depth)
                         (loop for s in '(1/4 1/2 3/4)
                               always (< (%vlen (%v- (between (- to from) s p p1 q q1)
                                                     (values (at (+ from (* s (- to from))) span))))
                                         (* size *offset-tolerance*))))
                     (list (list from to p p1 q q1))
                     (let ((middle (/ (+ from to) 2)))
                       (append (cut from middle span size (1- depth))
                               (cut middle to span size (1- depth)))))))))
    (let ((size (loop for (from to span) in pieces
                      sum (%vlen (%v- (values (funcall curve to span))
                                      (values (funcall curve from span)))))))
      (loop for (from to span) in pieces append (cut from to span size 10)))))

(defun %joined-pieces (pieces)
  "(values KNOTS CONTROLS) of the cubic spline of PIECES, or NIL when they do not meet."
  (let* ((from (first (first pieces))) (knots (make-list 4 :initial-element from))
         (controls (list (third (first pieces)))))
    (loop for ((a b p p1 q q1) next) on pieces
          for h = (/ (- b a) 3)
          do (push (%v+ p (%v* h p1)) controls)
             (push (%v- q (%v* h q1)) controls)
             (cond ((null next) (push q controls) (setf knots (append (make-list 4 :initial-element b) knots)))
                   ((> (%vlen (%v- q (third next))) 1d-7) (return-from %joined-pieces nil))
                   ;; the same derivative on both sides: the point is not a control point
                   ((< (%vlen (%v- q1 (fourth next))) (* 1d-7 (%vlen q1))) (setf knots (list* b b knots)))
                   (t (push q controls) (setf knots (list* b b b knots)))))
    (values (nreverse knots) (nreverse controls))))

;;; Where the offset turns back or meets itself, both products cut it at the crossings and leave out what is
;;; nearer to the curve than the distance; an arc fills the gap at a corner. A round ellipse stays an ellipse.
;;; (probes/sunset/probe-curves-offset.lsp, -2.lsp: AutoCAD 2022, BricsCAD V25.2 and V27.1.)

(defstruct (offset-place (:conc-name op-))
  "The place of parameter U in piece PIECE, whose SPAN is that of the curve: the point AT of the offset, that of
the SOURCE, both in the plane of the curve, the direction WAY of the offset and the FACTOR of its speed, which is
negative where it goes back."
  u piece at source way factor)

(defun %offset-place (curve axes distance piece index u)
  (multiple-value-bind (point first second) (funcall curve u (third piece))
    (let ((speed (%vlen first)))
      (when (>= speed 1d-12)
        (let ((factor (+ 1 (* distance (/ (%dot-product (%cross-product first second) (third axes)) (expt speed 3))))))
          (flet ((flat (v) (%flat (%world->plane axes v))))
            (make-offset-place
             :u u :piece index :source (flat point) :way (flat (%v* factor first)) :factor factor
             :at (flat (%v+ point (%v* (/ distance speed) (%cross-product first (third axes))))))))))))

(defparameter *offset-steps* 48 "The places looked at in each piece of a curve.")

(defun %offset-places (curve axes distance pieces)
  "The places along the offset, in order; NIL when the curve stands still somewhere."
  (loop for piece in pieces
        for index from 0
        for (from to) = piece
        append (loop for i to *offset-steps*
                     collect (or (%offset-place curve axes distance piece index
                                                (+ from (* (/ i *offset-steps*) (- to from))))
                                 (return-from %offset-places nil)))))

(defun %same-offset-place-p (a b) (< (%vlen (%v- a b)) 1d-7))

(defun %offset-crossing (curve axes distance pieces a b s c d r)
  "The parameters, near the part S of the places A to B and the part R of C to D, where the offset meets itself."
  (let ((pa (nth (op-piece a) pieces)) (pc (nth (op-piece c) pieces))
        (u (+ (op-u a) (* s (- (op-u b) (op-u a))))) (v (+ (op-u c) (* r (- (op-u d) (op-u c))))))
    (loop repeat 20
          for p = (%offset-place curve axes distance pa (op-piece a) u)
          for q = (%offset-place curve axes distance pc (op-piece c) v)
          for (x y) = (if (and p q) (%v- (op-at q) (op-at p)) (return nil))
          do (when (< (abs x) 1d-10) (when (< (abs y) 1d-10) (return (and (> (abs (- v u)) 1d-7) (list u v)))))
             (destructuring-bind ((a1 a2) (b1 b2)) (list (op-way p) (op-way q))
               (let ((det (- (* a2 b1) (* a1 b2))))
                 (when (< (abs det) 1d-14) (return nil))
                 (setf u (max (first pa) (min (second pa) (+ u (/ (- (* b1 y) (* b2 x)) det))))
                       v (max (first pc) (min (second pc) (+ v (/ (- (* a1 y) (* a2 x)) det))))))))))

(defun %offset-crossings (curve axes distance pieces places)
  "The parameters, in order, where the offset meets itself."
  (let ((cuts '()) (steps (coerce (loop for (a b) on places
                                        while b when (= (op-piece a) (op-piece b)) collect (list a b))
                                  'vector)))
    (flet ((apart-p (a b c d index)
             (loop for (p q m n) = (list (nth index (op-at a)) (nth index (op-at b)) (nth index (op-at c)) (nth index (op-at d)))
                   return (or (< (max p q) (- (min m n) 1d-9)) (< (max m n) (- (min p q) 1d-9))))))
      (loop for i below (length steps)
            for (a b) = (aref steps i)
            do (loop for j from (+ i 2) below (length steps)
                     for (c d) = (aref steps j)
                     unless (or (apart-p a b c d 0) (apart-p a b c d 1))
                       do (destructuring-bind ((x1 y1) (x2 y2) (x y))
                              (list (%v- (op-at b) (op-at a)) (%v- (op-at d) (op-at c)) (%v- (op-at c) (op-at a)))
                            (let ((det (- (* x1 y2) (* y1 x2))))
                              (unless (< (abs det) 1d-300)
                                (let ((s (/ (- (* x y2) (* y x2)) det)) (r (/ (- (* x y1) (* y x1)) det)))
                                  (when (and (<= -0.05d0 s 1.05d0) (<= -0.05d0 r 1.05d0))
                                    (setf cuts (append (%offset-crossing curve axes distance pieces a b s c d r)
                                                       cuts))))))))))
    (sort cuts #'<)))

(defun %distance-to-steps (point places)
  "The distance of POINT from the curve of the PLACES."
  (loop for (a b) on places
        while b
        minimize (let* ((p (op-source a)) (way (%v- (op-source b) p)) (size (%dot-product way way))
                        (s (if (< size 1d-300) 0 (max 0 (min 1 (/ (%dot-product (%v- point p) way) size))))))
                   (%vlen (%v- point (%v+ p (%v* s way)))))))

(defun %offset-runs (curve axes distance pieces places closed &optional stops)
  "The parts (FROM TO) of the offset that stay, in order; (FROM TO SHIFT) for one that goes on from the end of the
curve to its start; and between two of them that a corner separates, the corner (:CORNER P Q SOURCE). A part does not
go over a parameter in STOPS."
  (let* ((start (first (first pieces))) (end (second (first (last pieces))))
         (corners (loop for (a b) on places
                        while b
                        unless (or (= (op-piece a) (op-piece b)) (%same-offset-place-p (op-at a) (op-at b)))
                          collect (list (op-u a) (op-at a) (op-at b) (op-source a))))
         (seam (let ((a (first (last places))) (b (first places)))
                 (and closed (not (%same-offset-place-p (op-at a) (op-at b)))
                      (list (op-at a) (op-at b) (op-source a)))))
         (cuts (remove-duplicates
                (sort (append (list start end) (copy-list stops) (mapcar #'first corners)
                              (%offset-crossings curve axes distance pieces places))
                      #'<)
                :test (lambda (a b) (< (abs (- a b)) (* 1d-7 (- end start))))))
         (runs '()))
    (labels ((place (u)
               (let ((index (or (position-if (lambda (piece) (<= (first piece) u (second piece))) pieces) 0)))
                 (%offset-place curve axes distance (nth index pieces) index u)))
             (stays-p (from to)
               (and (loop for place in places
                          never (and (< from (op-u place) to) (<= (op-factor place) 1d-9)))
                    (loop for s in '(1/4 1/2 3/4)
                          for place = (place (+ from (* s (- to from))))
                          always (and place (> (op-factor place) 1d-9)
                                      (>= (%distance-to-steps (op-at place) places) (* (abs distance) 0.999d0)))))))
      (loop for (from to) on cuts
            while to
            when (stays-p from to)
              do (let ((last (first runs)) (corner (assoc from corners :test (lambda (a b) (< (abs (- a b)) 1d-9)))))
                   (cond ((not (and last (numberp (second last)) (= (second last) from))) (push (list from to) runs))
                         (corner (push (cons :corner (rest corner)) runs) (push (list from to) runs))
                         ((member from stops) (push (list from to) runs))
                         (t (setf (second last) to)))))
      (setf runs (nreverse runs))
      (let* ((first (first runs)) (last (first (last runs)))
             (over (and closed first (= start (first first)) (< (abs (- end (second last))) 1d-9))))
        (cond ((and over seam) (append runs (list (cons :corner seam))))
              ((and over (rest runs) (null stops))
               ;; the seam is not a place to stop at
               (append (butlast (rest runs)) (list (list (first last) (second first) (- end start)))))
              (t runs))))))

(defun %offset-run-pieces (pieces run)
  "The PIECES of the curve in RUN, (FROM TO) or (FROM TO SHIFT)."
  (destructuring-bind (from to &optional shift) run
    (flet ((between (from to)
             (loop for (a b span) in pieces
                   for low = (max a from) and high = (min b to)
                   when (> high (+ low 1d-12)) collect (list low high span))))
      (if shift
          (values (between from (second (first (last pieces)))) (between (first (first pieces)) to))
          (between from to)))))

(defun %offset-common-groups (data)
  (loop for code in (cons 8 *property-codes*)
        for value = (%group data code)
        when value collect (cons code value)))

(defun %offset-arc (data axes height corner)
  "The groups of the arc around a CORNER, (P Q SOURCE), of an offset."
  (destructuring-bind (p q center) corner
    (let* ((from (%v- p center)) (to (%v- q center)) (left (- (* (first from) (second to)) (* (second from) (first to)))))
      (when (minusp left) (rotatef from to))
      (append (list (cons 0 "ARC") (cons 100 "AcDbEntity")) (%offset-common-groups data)
              (list (cons 100 "AcDbCircle") (cons 10 (append center (list height)))
                    (cons 40 (%vlen from)) (cons 210 (third axes)) (cons 100 "AcDbArc")
                    (cons 50 (mod (%angle-of from) (* 2 pi))) (cons 51 (mod (%angle-of to) (* 2 pi))))))))

(defun %straight-points-p (points)
  (let* ((a (first points)) (way (%vunit (%v- (first (last points)) a))))
    (and (plusp (%vlen way))
         (loop for p in points always (< (%vlen (%cross-product way (%v- p a))) (* 1d-9 (+ 1 (%vlen p))))))))

(defun %offset-spline (data curve normal distance pieces whole-p)
  "The groups of the spline along PIECES, a list of lists of pieces, each after the end of the one before."
  (let* ((shift 0)
         (parts (loop for (some . more) on pieces
                      append (loop for (from to . rest) in (or (%offset-pieces curve some normal distance)
                                                               (return-from %offset-spline nil))
                                   collect (list* (+ from shift) (+ to shift) rest))
                      when more do (incf shift (- (second (first (last some))) (first (first (first more))))))))
    (multiple-value-bind (knots controls) (%joined-pieces parts)
      (when knots
        (let ((closed (%same-point-p (first controls) (car (last controls)))))
          (append (list (cons 0 "SPLINE") (cons 100 "AcDbEntity")) (%offset-common-groups data)
                  (list (cons 100 "AcDbSpline") (cons 210 normal)
                        (cons 70 (cond ((%straight-points-p controls) 24) ((not closed) 8)
                                       ((or (%bricscad-p) (not whole-p)) 9) (t 11)))
                        (cons 71 3) (cons 72 (length knots)) (cons 73 (length controls))
                        (cons 74 0) (cons 42 1d-9) (cons 43 1d-10))
                  (mapcar (lambda (knot) (cons 40 knot)) knots)
                  (mapcar (lambda (point) (cons 10 point)) controls)))))))

(defun %offset-round-ellipse (data distance)
  "The groups of the offset of an ELLIPSE that is a circle, or NIL when nothing is left."
  (let* ((major (%3d (%group data 11))) (radius (+ (%vlen major) distance)))
    (when (> radius 1d-9)
      (%put-group (remove-if (lambda (pair) (member (car pair) '(-1 5 330 102 360))) data)
                  11 (%v* radius (%vunit major))))))

(defun %full-knots (data)
  "The parameters inside a SPLINE where its two sides are curves of their own."
  (let ((knots (mapcar #'%num (%group-values data 40))) (degree (%group data 71 3)))
    (when knots
      (loop for knot in (remove-duplicates knots)
            when (and (< (first knots) knot (first (last knots))) (>= (count knot knots) degree)) collect knot))))

(defun %turns-left-p (places)
  "True when the closed curve of the PLACES goes round its inside counterclockwise."
  (plusp (loop for (a b) on places
               while b
               sum (- (* (first (op-source a)) (second (op-source b))) (* (second (op-source a)) (first (op-source b)))))))

(defun %offset-curve (host entity distance &optional side)
  "The groups of each of the objects at DISTANCE on the right of the ellipse or the spline ENTITY, or NIL.
With SIDE the distance is always one to the right; without it BricsCAD goes out of a closed spline with a positive one."
  (declare (ignore host))
  (let ((data (entity-handle-data entity)) (ellipse (eq :ellipse (entity-handle-kind entity))))
    (if (and ellipse (< (abs (- 1 (%num (%group data 40 1.0d0)))) 1d-9))
        (let ((groups (%offset-round-ellipse data distance))) (and groups (list groups)))
        (multiple-value-bind (curve breaks normal closed)
            (if ellipse (clautolisp.autolisp-host:ellipse-curve data) (clautolisp.autolisp-host:spline-curve data))
          (let* ((pieces (and normal (clautolisp.autolisp-host:curve-pieces breaks)))
                 (axes (and normal (%plane-axes normal)))
                 (places (and pieces (%offset-places curve axes distance pieces))))
            (when places
              (let* ((closed (or closed (%same-offset-place-p (op-source (first places)) (op-source (first (last places))))))
                     (stops (and (not ellipse) (%bricscad-p) (%full-knots data)))
                     (height (third (%world->plane axes (funcall curve (first (first pieces)) (third (first pieces))))))
                     (runs (%offset-runs curve axes distance pieces places closed stops))
                     (whole (and (null (rest runs)) runs (= (first (first runs)) (first (first pieces)))
                                 (= (second (first runs)) (second (first (last pieces))))))
                     (made (loop for run in runs
                                 for groups = (if (eq :corner (first run))
                                                  (%offset-arc data axes height (rest run))
                                                  (%offset-spline data curve normal distance
                                                                  (remove nil (multiple-value-list (%offset-run-pieces pieces run)))
                                                                  whole))
                                 when groups collect groups)))
                (when (and closed (not ellipse) (not side) (not (%turns-left-p places)))
                  (clautolisp.autolisp-runtime:report-vendor-divergence
                   "edit-option" "OFFSET" "a closed spline that goes clockwise and a positive distance"
                   "the offset is inside" "the offset is outside")
                  (when (%bricscad-p) (return-from %offset-curve (%offset-curve host entity (- distance) t))))
                ;; AutoCAD begins with the last part of a closed curve
                (if (and closed (not (%bricscad-p)) (notany (lambda (run) (eq :corner (first run))) runs))
                    (nreverse made)
                    made))))))))