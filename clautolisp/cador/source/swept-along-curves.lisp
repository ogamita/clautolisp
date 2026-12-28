;;;; swept-along-curves.lisp -- the sides that SWEEP and EXTRUDE make along a spline, a helix or an ellipse, and with Scale or Twist.
;;;;
;;;; Measured on 2026-12-28 on AutoCAD 2022, whose files say it all (probes/sunset/probe-sweep-along-curves.lsp). The section stays as it was at
;;;; the beginning, seen from the way of the path and a direction across it: along a path in a plane that is the normal of the plane, along a
;;;; helix the one that is square to its axis, and along any other curve the one that turns the least about the path. Scale and Twist grow
;;;; evenly with the parameter of the path, not with its length.

(in-package #:clautolisp.cador)

(defvar *sweep-scale* 1.0d0 "How much the section has grown at the end of the path.")
(defvar *sweep-twist* 0.0d0 "The angle that the section has turned by at the end of the path.")
(defvar *path-axis* nil "The axis of the helix that is the path, or NIL.")

(defun %changes-on-the-way-p () (not (and (< (abs (- *sweep-scale* 1)) 1d-12) (< (abs *sweep-twist*) 1d-12))))

(defun %along-a-curve-p (edges)
  "Whether the path EDGES is one that the straight and round sides do not follow."
  (or (%changes-on-the-way-p)
      (some (lambda (edge) (or (redge-curve edge) (and (redge-centre edge) (< 1d-9 (abs (- 1 (redge-ratio edge))))))) edges)))

(defun %plane-of-path (edge)
  "The normal of a plane that the path EDGE is in, or NIL."
  (cond ((redge-centre edge) (redge-axis edge))
        ((redge-curve edge)
         (let* ((from (redge-from edge)) (points (loop for i from 1 to 32 collect (%v- (%redge-at edge (/ i 32)) from))) (size (loop for point in points maximize (%vlen point)))
                (long (find-if (lambda (point) (< (* 1/2 size) (%vlen point))) points)) (normal nil) (wide 0))
           (dolist (point points)
             (let ((across (%cross-product long point))) (when (< wide (%vlen across)) (setf wide (%vlen across) normal across))))
           (cond ((< wide (* 1d-9 size size)) (%plane-u (%vunit long)))
                 ((every (lambda (point) (< (abs (%dot-product (%vunit normal) point)) (* 1d-9 size))) points) (%vunit normal)))))
        (t (%plane-u (%redge-direction edge 0)))))

(defun %least-turned (edge across)
  "A function from a part of the path EDGE to the direction that ACROSS, one square to its beginning, has there when it turns the least about the path."
  (let* ((count 2048) (known (make-array (1+ count))))
    (flet ((next (direction from to)
             ;; twice reflected
             (let* ((step (%v- (%redge-at edge to) (%redge-at edge from))) (square (%dot-product step step)))
               (if (< square 1d-300)
                   direction
                   (flet ((reflected (v by size) (if (< size 1d-30) v (%v- v (%v* (/ (* 2 (%dot-product v by)) size) by)))))
                     (let* ((way (reflected (%redge-direction edge from) step square)) (rest (%v- (%redge-direction edge to) way)))
                       (reflected (reflected direction step square) rest (%dot-product rest rest))))))))
      (setf (svref known 0) across)
      (loop for i from 1 to count do (setf (svref known i) (next (svref known (1- i)) (/ (1- i) (float count 1.0d0)) (/ i (float count 1.0d0)))))
      (lambda (part)
        (let ((i (min count (floor (* part count))))) (next (svref known i) (/ i (float count 1.0d0)) (float part 1.0d0)))))))

(defun %path-motion (edge &key (low 0.0d0) (high 1.0d0) normal ahead)
  "A function from a part of the path EDGE to (values POINT WAY TURNED TURNING): where the path is and how fast it goes there; TURNED gives where a
vector from the beginning of the path to a point of the section has gone, seen from that place, and TURNING how fast that changes. EDGE goes from
LOW to HIGH of a path of more edges, which has NORMAL as that of its plane and began AHEAD. BricsCAD only turns the section about the axis of a
helix, and does not tilt it where that gets steeper."
  (let* ((scale *sweep-scale*) (twist *sweep-twist*) (axis *path-axis*) (t0 (%redge-direction edge 0)) (h 1d-5)
         (flat (or normal (and (null axis) (%plane-of-path edge))))
         (climb (and axis (%command-bricscad-p) (%dot-product t0 axis)))
         (least (unless (or axis flat) (%least-turned edge (%plane-u t0)))))
    (labels ((bend (part)
               ;; the derivative of the way
               (flet ((way (part) (%redge-way edge part)))
                 (cond ((< part h) (%v* (/ 1/2 h) (%v- (%v- (%v* 4 (way (+ part h))) (%v* 3 (way part))) (way (+ part (* 2 h))))))
                       ((< (- 1 part) h) (%v* (/ -1/2 h) (%v- (%v- (%v* 4 (way (- part h))) (%v* 3 (way part))) (way (- part (* 2 h))))))
                       (t (%v* (/ 1/2 h) (%v- (way (+ part h)) (way (- part h))))))))
             (without (vector unit) (%v- vector (%v* (%dot-product vector unit) unit)))
             (frame (part)
               ;; the way, the direction across, and how fast they change
               (let* ((way (%redge-way edge part)) (bend (bend part)) (on (if climb (without way axis) way)) (speed (%vlen on)) (ahead (%v* (/ speed) on))
                      (turn (%v* (/ speed) (without (if climb (without bend axis) bend) ahead))))
                 (when climb
                   ;; as steep as at the beginning
                   (let ((level (sqrt (- 1 (* climb climb))))) (setf ahead (%v+ (%v* level ahead) (%v* climb axis)) turn (%v* level turn))))
                 (cond (axis (let* ((out (%cross-product ahead axis)) (size (%vlen out)) (out (%v* (/ size) out)))
                               (values way ahead turn out (%v* (/ size) (without (%cross-product turn axis) out)))))
                       (flat (values way ahead turn flat '(0.0d0 0.0d0 0.0d0)))
                       (t (let ((out (funcall least part))) (values way ahead turn out (%v* (- (%dot-product out turn)) ahead))))))))
      (multiple-value-bind (way0 ahead0 turn0 out0) (frame 0.0d0)
        (declare (ignore way0 turn0))
        (let* ((ahead0 (or ahead ahead0)) (side0 (%cross-product ahead0 out0)) (share (- high low)) (twisting (* twist share)) (growth (* share (- scale 1))))
          (lambda (part)
            (multiple-value-bind (way ahead turn out out-turn) (frame part)
              (let* ((side (%cross-product ahead out)) (side-turn (%v+ (%cross-product turn out) (%cross-product ahead out-turn)))
                     (angle (* twist (+ low (* share part)))) (c (cos angle)) (s (sin angle)) (size (+ 1 (* (- scale 1) (+ low (* share part)))))
                     (x (%v+ (%v* c out) (%v* s side))) (y (%v- (%v* c side) (%v* s out)))
                     (x-turn (%v+ (%v* twisting y) (%v+ (%v* c out-turn) (%v* s side-turn)))) (y-turn (%v- (%v- (%v* c side-turn) (%v* s out-turn)) (%v* twisting x)))
                     (x-turn (%v+ (%v* growth x) (%v* size x-turn))) (y-turn (%v+ (%v* growth y) (%v* size y-turn))) (x (%v* size x)) (y (%v* size y)))
                (flet ((seen (a b c) (lambda (v) (%v+ (%v+ (%v* (%dot-product v out0) a) (%v* (%dot-product v side0) b)) (%v* (%dot-product v ahead0) c)))))
                  (values (%redge-at edge part) way (seen x y ahead) (seen x-turn y-turn turn)))))))))))

(defun %places-between (knots node near)
  "KNOTS, the first of them 0 or where the way begins, with as many places between them as it takes for cubics to be as NEAR to it. NODE gives for a place
the (POINT WAY) of each of the points that are looked at."
  (labels ((node (part) (cons part (funcall node part)))
           (near-p (low high middle)
             (let ((step (- (first high) (first low))))
               (loop for (p v) in (rest low) for (q w) in (rest high) for (true) in (rest middle)
                     always (< (%vlen (%v- (%v+ (%v* 1/2 (%v+ p q)) (%v* (/ step 8) (%v- v w))) true)) near))))
           (between (low high depth)
             ;; without LOW
             (let ((middle (node (/ (+ (first low) (first high)) 2))))
               (if (or (zerop depth) (near-p low high middle)) (list (first high)) (append (between low middle (1- depth)) (between middle high (1- depth)))))))
    (let ((nodes (mapcar #'node knots)))
      (cons (first knots) (loop for (low high) on nodes while high append (between low high 8))))))

(defun %places-on-path (edge motion vectors)
  "The parts of the path EDGE between which cubics are near to where MOTION takes each of VECTORS."
  (let* ((size (loop for i to 16 maximize (%vlen (%v- (%redge-at edge (/ i 16)) (redge-from edge)))))
         (curve (redge-curve edge)) (knots (if curve (map 'list (lambda (place) (float (/ place (%scurve-total curve)) 1.0d0)) (scurve-places curve)) (loop for i to 8 collect (/ i 8.0d0)))))
    (%places-between
     ;; a curve that was not a cubic has many
     (if (< 64 (length knots)) (loop for i to 32 collect (/ i 32.0d0)) knots)
     (lambda (part)
       (multiple-value-bind (point way turned turning) (funcall motion part)
         (loop for vector in vectors collect (list (%v+ point (funcall turned vector)) (%v+ way (funcall turning vector))))))
     (* 4d-6 (+ size (loop for vector in vectors maximize (%vlen vector)))))))

(defun %rail (motion places vector &key closed speeds)
  "The curve that the end of VECTOR goes along with MOTION, through PLACES; SPEEDS: that of the vector itself, how the rails beside it change."
  (%scurve-of-nodes (loop for place in places
                          collect (multiple-value-bind (point way turned turning) (funcall motion place)
                                    (if speeds
                                        (list place (funcall turned vector) (funcall turning vector))
                                        (list place (%v+ point (funcall turned vector)) (%v+ way (funcall turning vector))))))
                    :closed closed))

(defun %side-along-curve (edge start motion places normal closed)
  "The side that EDGE of the section makes with MOTION from START on, through PLACES. NORMAL is that of the plane of the path when the section only goes along it."
  (flet ((rail (point) (let ((curve (%rail motion places (%v- point start) :closed closed))) (if closed (%curve-redge curve) (%straightened curve))))
         (moved (part) (multiple-value-bind (point way turned) (funcall motion part)
                         (declare (ignore way))
                         (%mapped-redge edge (lambda (p) (%v+ point (funcall turned (%v- p start)))) turned))))
    (let* ((whole (%whole-redge-p edge)) (one (unless whole (rail (redge-from edge)))) (two (unless whole (rail (redge-to edge))))
           (along (and normal (%straight-p edge) (%redge-direction edge 0))) (rise (and along (%dot-product along normal)))
           (surface (cond ((and (zerop *sweep-twist*) (not closed) (%straight-p edge) (%straight-p one) (%straight-p two))
                           ;; what grows along a line has flat sides
                           (%plane-face (redge-from one) (%vunit (%cross-product (%redge-direction (moved 0.0d0) 0) (%redge-direction one 0))) '()))
                          ((and rise (< (- 1 (abs rise)) 1d-12))
                           (make-solid-face :kind :swept :centre (redge-from one) :axis (%v* -1 along) :major (%plane-u (%v* -1 along)) :profile (redge-curve one) :front 1))
                          ((and rise (< (abs rise) 1d-12)) (%plane-face (redge-from one) (%v* (signum (%dot-product normal (%cross-product along (%redge-direction one 0)))) normal) '()))
                          (closed
                           ;; laid along the path, which it goes all around
                           (let* ((curve (funcall '%curve-of-edge edge)) (total (%scurve-total curve)))
                             (%lofted-face (map 'list (lambda (place) (float (/ place total) 1.0d0)) (scurve-places curve))
                                           (map 'list (lambda (point) (%rail motion places (%v- point start) :closed t)) (scurve-points curve))
                                           (map 'list (lambda (way) (%rail motion places (%v* total way) :closed t :speeds t)) (scurve-ways curve))
                                           -1)))
                          (t (let ((curve (funcall '%curve-of-edge edge)) (curves '()) (ways '()))
                               (dolist (place places)
                                 (multiple-value-bind (point way turned turning) (funcall motion place)
                                   (push (%scurve-mapped curve (lambda (p) (%v+ point (funcall turned (%v- p start)))) turned) curves)
                                   (push (%scurve-mapped curve (lambda (p) (%v+ way (funcall turning (%v- p start)))) turning) ways)))
                               (%lofted-face places (nreverse curves) (nreverse ways) 1))))))
      (cond (closed (setf (sface-loops surface) (list (list two) (list (%reversed-redge one)))) surface)
            (t (%swept-side (moved 0.0d0) (moved 1.0d0) one two surface))))))

;;; Measured: along a polyline whose joints are smooth, Scale and Twist go evenly with the length.
(defun %path-pieces (edges closed)
  "The motions along each of EDGES, or NIL and why not."
  (if (null (rest edges))
      (list (%path-motion (first edges)))
      (let* ((ahead (%redge-direction (first edges) 0)) (lengths (mapcar #'%redge-length edges)) (total (float (reduce #'+ lengths) 1.0d0)) (gone 0.0d0)
             (round (find-if #'redge-centre edges)) (normal (and round (redge-axis round))))
        (cond ((or (null normal) (some #'redge-curve edges)
                   (notevery (lambda (edge) (< (abs (%dot-product normal (%redge-direction edge 0))) 1d-9)) edges))
               (values nil :changing))
              ((loop for (one two) on edges
                     thereis (and (or two closed) (< 1d-6 (%vlen (%v- (%redge-direction one 1) (%redge-direction (or two (first edges)) 0))))))
               (values nil :unsmooth))
              (t (loop for edge in edges for length in lengths
                       collect (%path-motion edge :low (/ gone total) :high (/ (incf gone length) total) :normal normal :ahead ahead)))))))

(defun %faces-along-curve (face edges closed)
  "What %FACES-ALONG gives for a path that is a curve, or on which the section grows or turns."
  (when (and (rest edges) (not (%changes-on-the-way-p))) (return-from %faces-along-curve (values nil :corner)))
  (let* ((edge (first edges)) (start (redge-from edge)) (way (%redge-direction edge 0)) (single (null (rest edges))) (closed (or closed (%whole-redge-p edge)))
         (front (if (plusp (%dot-product way (rface-normal face))) (rface-normal face) (%v* -1 (rface-normal face)))) (final (first (last edges)))
         (loops (if (eq front (rface-normal face)) (rface-loops face) (mapcar #'%reversed-loop (rface-loops face)))))
    (when (< (abs (%dot-product way front)) 1d-9) (return-from %faces-along-curve (values nil :flat)))
    (multiple-value-bind (motions why) (%path-pieces edges closed)
      (unless motions (return-from %faces-along-curve (values nil why)))
      (when closed
        ;; the section must come back as it began, and the path go on smoothly
        (unless (and (< (%vlen (%v- way (%redge-direction final 1))) 1d-6)
                     (let ((turned (nth-value 2 (funcall (first (last motions)) 1.0d0))))
                       (loop for loop in loops always (loop for edge in loop for out = (%v- (redge-from edge) start) always (< (%vlen (%v- (funcall turned out) out)) 1d-6)))))
          (return-from %faces-along-curve (values nil :twisted)))
        (setf loops (loop for loop in loops
                          collect (if (%whole-redge-p (first loop)) (list (%redge-part (first loop) 0.0d0 0.5d0) (%redge-part (first loop) 0.5d0 1.0d0)) loop))))
      (let* ((vectors (loop for loop in loops append (loop for edge in loop append (loop for i below 4 collect (%v- (%redge-at edge (/ i 4)) start)))))
             (normal (and (null *path-axis*) (not (%changes-on-the-way-p)) (%plane-of-path edge)))
             (sides (let ((*nearness-of-nodes* 1d-6))
                      (loop for edge in edges for motion in motions for places = (%places-on-path edge motion vectors)
                            append (loop for loop in loops
                                         append (loop for one in loop collect (%side-along-curve one start motion places normal (and closed single))))))))
        (if closed
            sides
            (multiple-value-bind (point way turned) (funcall (first (last motions)) 1.0d0)
              (declare (ignore way))
              (append sides
                      (list (%plane-face start (%v* -1 front) (mapcar #'%reversed-loop loops))
                            (%plane-face point (%vunit (funcall turned front))
                                         (loop for loop in loops
                                               collect (loop for one in loop
                                                             collect (%mapped-redge one (lambda (p) (%v+ point (funcall turned (%v- p start)))) turned))))))))))))
