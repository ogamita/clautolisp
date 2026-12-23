;;;; entity-fits.lisp -- the Type of a polyline (curves fitted to its vertices) and the offset
;;;; of an ellipse or a spline (activex-emulation).
;;;; Measured in AutoCAD 2022, BricsCAD V25.2 and V27.1: probes/sunset/probe-activex-step4a.lsp
;;;; and -step4b.lsp.

(in-package #:clautolisp.cador)

;;; --- B-splines ------------------------------------------------------------------------------

(defun %de-boor (u span degree knots controls)
  "The point at U, in the knots SPAN and SPAN + 1, of the B-spline of the CONTROLS, a vector."
  (let ((d (make-array (1+ degree))))
    (dotimes (j (1+ degree)) (setf (aref d j) (aref controls (+ j (- span degree)))))
    (loop for r from 1 to degree
          do (loop for j from degree downto r
                   for low = (aref knots (+ j (- span degree)))
                   for high = (aref knots (+ j 1 (- span r)))
                   for a = (/ (- u low) (- high low))
                   do (setf (aref d j) (%v+ (%v* (- 1 a) (aref d (1- j))) (%v* a (aref d j))))))
    (aref d degree)))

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
                               collect (%de-boor (+ span (/ step steps)) (+ span degree) degree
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

(defun %running-widths (points closed from to)
  "For each of POINTS its (START END) widths, which go from FROM to TO along the line."
  (let* ((lengths (loop for (p . more) on points
                        for q = (or (first more) (and closed (first points)))
                        collect (if q (%vlen (%v- q p)) 0.0d0)))
         (total (reduce #'+ lengths)) (done 0.0d0))
    (flet ((width () (if (zerop total) from (+ from (* (- to from) (/ done total))))))
      (loop for length in lengths
            collect (list (width) (progn (incf done length) (width)))))))

(defun %fitted-run (own closed)
  "The vertices of the polyline of the vertices OWN with arcs fitted to them."
  (loop for (vertex . more) on own
        for groups = (entity-handle-data vertex)
        for (start middle end) in (%fit-arcs (mapcar (lambda (vertex)
                                                       (%3d (%entity-group-value vertex 10)))
                                                     own)
                                             closed)
        for from = (%num (%group groups 40 0.0d0))
        for to = (%num (%group groups 41 0.0d0))
        for half = (if middle (/ (+ from to) 2) to)
        do (setf (entity-handle-data vertex)
                 (%vertex-with groups (logandc2 (%group groups 70 0) 25) 41 half 42 (or start 0.0d0)))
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
         (widths (%running-widths (mapcar #'first all) closed (%num (%group template 40 0.0d0))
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

(defun %fit-polyline (host entity type)
  "Give the POLYLINE the curve TYPE: NIL, :FIT, or the degree of a B-spline. Its new groups, or NIL."
  (let* ((data (entity-handle-data entity)) (flags (%group data 70 0))
         (three-d (logtest 8 flags)) (closed (logtest 1 flags))
         (own (%own-vertices host entity)))
    (if (and (integerp type) (null (rest (rest own))))
        (%refuse-unless-bricscad "Type" type)
        (progn
          (%set-polyline-run
           host entity
           (case type
             ((nil) (dolist (vertex own own)
                      (setf (entity-handle-data vertex)
                            (%vertex-with (entity-handle-data vertex) (if three-d 32 0)))))
             (:fit (%fitted-run own closed))
             (t (%splined-run host own closed type three-d))))
          (let ((surface (case type (2 5) (3 6) (t (if (and (null type) (%bricscad-p))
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

(defun %ellipse-curve (data)
  "(values FUNCTION BREAKS NORMAL CLOSED-P): FUNCTION gives, at a parameter of a piece, the
point and the two first derivatives."
  (let* ((center (%3d (%group data 10))) (major (%3d (%group data 11)))
         (minor (%ellipse-minor-axis data)) (from (%num (%group data 41 0.0d0)))
         (to (%num (%group data 42 (* 2 pi)))))
    (when (<= to from) (incf to (* 2 pi)))
    (flet ((mix (a b) (%v+ (%v* a major) (%v* b minor))))
      (values (lambda (u piece)
                (declare (ignore piece))
                (let ((c (cos u)) (s (sin u)))
                  (values (%v+ center (mix c s)) (mix (- s) c) (mix (- c) (- s)))))
              (loop for i to 4 collect (+ from (* i 1/4 (- to from))))
              (%vunit (%3d (%group data 210 '(0 0 1))))
              (>= (- to from) (- (* 2 pi) 1d-9))))))

(defun %spline-derivative (controls knots degree)
  "(values CONTROLS KNOTS) of the derivative."
  (values (coerce (loop for i below (1- (length controls))
                        for width = (- (aref knots (+ i degree 1)) (aref knots (1+ i)))
                        collect (if (zerop width)
                                    (%v* 0 (aref controls i))
                                    (%v* (/ degree width) (%v- (aref controls (1+ i)) (aref controls i)))))
                  'vector)
          (subseq knots 1 (1- (length knots)))))

(defun %plane-of-points (points normal)
  "NORMAL when POINTS are in a plane it is the normal of, the normal of theirs, or NIL."
  (flet ((flat-p (n) (every (lambda (p) (< (abs (%dot-product n (%v- p (first points))))
                                           (* 1d-9 (+ 1 (%vlen p)))))
                            points)))
    (if (flat-p normal)
        normal
        (let ((sum (list 0.0d0 0.0d0 0.0d0)))
          (loop for (p q) on (rest points) while q
                do (setf sum (%v+ sum (%cross-product (%v- p (first points)) (%v- q (first points))))))
          (and (plusp (%vlen sum)) (flat-p (%vunit sum)) (%vunit sum))))))

(defun %spline-curve (data)
  "As %ELLIPSE-CURVE; the normal is NIL when the spline is not in a plane."
  (let* ((degree (%group data 71 3)) (points (%group-points data 10))
         (weights (or (mapcar #'%num (%group-values data 41)) (mapcar (constantly 1.0d0) points)))
         (controls (coerce (loop for p in points for w in weights
                                 collect (append (%v* w p) (list w)))
                           'vector))
         (knots (coerce (mapcar #'%num (%group-values data 40)) 'vector))
         (last (- (length knots) degree 1)))
    (multiple-value-bind (controls1 knots1) (%spline-derivative controls knots degree)
      (multiple-value-bind (controls2 knots2)
          (if (> degree 1) (%spline-derivative controls1 knots1 (1- degree)) (values nil nil))
        (values
         (lambda (u span)
           (destructuring-bind (p p1 p2)
               (list (%de-boor u span degree knots controls)
                     (%de-boor u (1- span) (1- degree) knots1 controls1)
                     (if controls2
                         (%de-boor u (- span 2) (- degree 2) knots2 controls2)
                         (list 0.0d0 0.0d0 0.0d0 0.0d0)))
             (flet ((part (v) (subseq v 0 3)))
               (let* ((w (fourth p)) (c (%v* (/ w) (part p)))
                      (c1 (%v* (/ w) (%v- (part p1) (%v* (fourth p1) c))))
                      (c2 (%v* (/ w) (%v- (part p2) (%v+ (%v* (* 2 (fourth p1)) c1)
                                                         (%v* (fourth p2) c))))))
                 (values c c1 c2)))))
         (loop for span from degree below last
               for a = (aref knots span) for b = (aref knots (1+ span))
               when (< a b) collect (list a b span))
         (%plane-of-points points (%vunit (%3d (%group data 210 '(0 0 1)))))
         (%flag-value data 70 1))))))

(defun %curve-pieces (breaks)
  "The pieces (FROM TO SPAN) of the BREAKS, which may be parameters."
  (if (consp (first breaks)) breaks (loop for (a b) on breaks while b collect (list a b nil))))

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

(defun %offset-curve (host entity distance)
  "The groups of the spline at DISTANCE on the right of the ellipse or the spline ENTITY, or NIL."
  (let ((data (entity-handle-data entity)))
    (multiple-value-bind (curve breaks normal closed)
        (if (eq :ellipse (entity-handle-kind entity)) (%ellipse-curve data) (%spline-curve data))
      (let ((pieces (and normal (%offset-pieces curve (%curve-pieces breaks) normal distance))))
        (multiple-value-bind (knots controls) (and pieces (%joined-pieces pieces))
          (when knots
            (let ((closed (and closed (%same-point-p (first controls) (car (last controls))))))
              (append (list (cons 0 "SPLINE") (cons 100 "AcDbEntity"))
                      (loop for code in (cons 8 *property-codes*)
                            for value = (%group data code)
                            when value collect (cons code value))
                      (list (cons 100 "AcDbSpline") (cons 210 normal)
                            (cons 70 (cond ((not closed) 8) ((%bricscad-p) 9) (t 11)))
                            (cons 71 3) (cons 72 (length knots)) (cons 73 (length controls))
                            (cons 74 0) (cons 42 1d-9) (cons 43 1d-10))
                      (mapcar (lambda (knot) (cons 40 knot)) knots)
                      (mapcar (lambda (point) (cons 10 point)) controls)))))))))
