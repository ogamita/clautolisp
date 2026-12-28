;;;; solid-profiles.lisp -- what a solid looks like from one side: its edges and the outlines of its round sides, cut into what
;;;; can be seen and what is hidden.
;;;;
;;;; Every curve is laid flat on a plane square to the view and cut where the others cross it there. Of the pieces that lie on
;;;; each other the nearest one stays. A piece is hidden when the line from its middle to the viewer meets a side of a solid.

(in-package #:clautolisp.cador)

(defstruct (seen-curve (:conc-name seen-))
  "EDGE in the world and FLAT, the same one in the coordinates of the plane of the view; SOLID is the number of its solid."
  edge flat solid)

;;; --- the outlines of round sides -----------------------------------------------------------------------------------

(defun %clipped-to-face (edges face)
  "What lies in FACE of EDGES, which are on its surface."
  (let ((border (loop for loop in (sface-loops face) unless (%point-loop-p loop) append loop)))
    (if (null border)
        edges
        (loop for edge in edges
              append (loop for piece in (%redge-pieces edge (loop for side in border append (%redges-cross edge side)))
                           when (%on-face-p face (%redge-at piece 0.4637d0)) collect piece)))))

(defun %rulings-of-face (face angles)
  "The straight lines of the cone or cylinder FACE at ANGLES around its axis."
  (loop for angle in angles
        append (loop for (from to) in (%face-spans face angle 0)
                     unless (< (- to from) +region-gap+)
                       collect (%line-redge (values (%face-point face angle from)) (values (%face-point face angle to))))))

(defun %outlines-of-face (face toward)
  "Where the sight along the unit vector TOWARD, to the viewer, touches the round side FACE."
  (let ((rise (%dot-product (sface-axis face) toward)) (major (sface-major face)) (centre (sface-centre face)))
    (ecase (sface-kind face)
      (:plane '())
      (:swept
       (%rulings-of-face face (%profile-roots face (lambda (point way) (declare (ignore point)) (%dot-product toward (%cross-product way (sface-axis face)))))))
      (:lofted (%clipped-to-face (funcall '%lofted-outlines face toward) face))
      (:ruled
       (%rulings-of-face face (%profile-roots face (lambda (at) (multiple-value-bind (point along-u along-v) (%face-point face at 0.5d0)
                                                                  (declare (ignore point))
                                                                  (%dot-product toward (%cross-product along-u along-v))))
                                              t)))
      (:turned (%clipped-to-face (%turned-outlines face toward) face))
      (:cone
       (let* ((minor (%sface-across face)) (a (/ (%dot-product major toward) (%dot-product major major)))
              (b (/ (%dot-product minor toward) (%dot-product minor minor))) (size (sqrt (+ (* a a) (* b b))))
              (level (* (%cone-slope face) rise)))
         ;; the normal is square to the sight
         (when (< (abs level) (* size (- 1 1d-9)))
           (let ((middle (atan b a)) (half (acos (/ level size))))
             (%rulings-of-face face (list (+ middle half) (- middle half)))))))
      (:round
       (let ((radius (abs (sface-radius face))) (ring (sface-ring face)))
         (flet ((circle (centre axis radius) (%circle-of centre (%vunit axis) radius)))
           (%clipped-to-face
            (cond ((zerop ring) (list (circle centre toward radius)))
                  ((< (- 1 (abs rise)) 1d-12)
                   (list (circle centre toward (+ ring radius)) (circle centre toward (- ring radius))))
                  ((< (abs rise) 1d-9)
                   (let ((side (%v* ring (%vunit (%cross-product (sface-axis face) toward)))))
                     (list (circle (%v+ centre side) toward radius) (circle (%v- centre side) toward radius)
                           (circle (%v+ centre (%v* radius (sface-axis face))) (sface-axis face) ring)
                           (circle (%v- centre (%v* radius (sface-axis face))) (sface-axis face) ring))))
                  (t (%torus-outlines face toward)))
            face)))))))

(defun %turned-outlines (face toward)
  "The curves around a :TURNED FACE, as short lines: at each place of its profile the normal is square to the sight at two angles, or at none."
  (let* ((rise (%dot-product (sface-axis face) toward)) (a (%dot-product (sface-major face) toward)) (b (%dot-product (%sface-across face) toward))
         (size (sqrt (+ (* a a) (* b b)))) (middle (atan b a)) (count 96) (high (if (%ring-profile-p face) +turn+ +half-turn+)))
    (when (< 1d-9 size)
      (loop for sign in '(1 -1)
            append (loop with last = nil
                         for i to count
                         for v = (/ (* i high) count)
                         for point = (destructuring-bind ((far height none) (far-way height-way zero))
                                         (multiple-value-list (multiple-value-call #'%profile-seen face (%profile-values face v)))
                                       (declare (ignore far height none zero))
                                       ;; the normal is HEIGHT-WAY outwards less FAR-WAY along the axis
                                       (let ((cosine (if (< (abs height-way) 1d-12) 2 (/ (* far-way rise) (* height-way size)))))
                                         (when (<= (abs cosine) 1) (values (%face-point face (+ middle (* sign (acos cosine))) v)))))
                         when (and last point (< 1d-9 (%vlen (%v- last point)))) collect (%line-redge last point)
                         do (setf last point))))))

(defun %torus-outlines (face toward)
  "The two curves around a torus seen from any other side, as short lines."
  (let ((rise (%dot-product (sface-axis face) toward)) (count 96) (major (%vunit (sface-major face))) (minor (%vunit (%sface-across face))))
    (loop for more in (list 0.0d0 +half-turn+)
          append (let ((points (loop for i to count
                                     collect (let* ((u (* i (/ +turn+ count)))
                                                    (out (+ (* (cos u) (%dot-product major toward)) (* (sin u) (%dot-product minor toward)))))
                                               (values (%face-point face u (+ more (atan (- out) rise))))))))
                   (loop for (from to) on points while to collect (%line-redge from to))))))

(defun %outline-edge-p (sedge toward)
  "Whether the smooth edge SEDGE is where a side goes out of sight."
  (let ((edge (sedge-edge sedge)))
    (loop for part in '(0.17d0 0.71d0)
          always (< (abs (%dot-product toward (%surface-normal (sedge-one sedge) (%redge-at edge part)))) 1d-9))))

(defun %curves-seen (faces toward smooth)
  "The curves that show the solid of FACES along TOWARD; with SMOOTH also the edges where its sides go on smoothly."
  (loop for edge in (append (loop for sedge in (%edges-of-solid faces)
                                  when (or smooth (not (%smooth-edge-p sedge)) (%outline-edge-p sedge toward)) collect (sedge-edge sedge))
                            (loop for face in faces append (%outlines-of-face face toward)))
        append (if (redge-curve edge) (%short-lines edge) (list edge))))

(defun %short-lines (edge)
  "EDGE, a curve, as short lines."
  (let ((count (max 16 (ceiling (%scurve-turning (redge-curve edge)) (/ +turn+ 96)))))
    (loop for i below count collect (%line-redge (%redge-at edge (/ i count)) (%redge-at edge (/ (1+ i) count))))))

;;; --- flat on the plane of the view ---------------------------------------------------------------------------------

(defun %edge-on-p (edge toward)
  (and (redge-centre edge) (< (abs (%dot-product (redge-axis edge) toward)) 1d-9)))

(defun %one-way-pieces (edge toward)
  "The parts of EDGE, an arc seen from its side, that go one way there."
  (let* ((along (%vunit (%cross-product (redge-axis edge) toward))) (turn (atan (%dot-product (%redge-minor edge) along) (%dot-product (redge-major edge) along))))
    (%redge-pieces edge (list (%redge-on edge turn) (%redge-on edge (+ turn +half-turn+))))))

(defun %flat-redge (edge toward axes)
  "EDGE in the coordinates of AXES, the last of which is TOWARD, with the height 0."
  (flet ((flat (point) (let ((there (%world->plane axes point))) (list (first there) (second there) 0.0d0))))
    (if (or (null (redge-centre edge)) (%edge-on-p edge toward))
        (%line-redge (flat (redge-from edge)) (flat (redge-to edge)))
        (%mapped-redge (%redge-onto edge toward '(0.0d0 0.0d0 0.0d0) toward) #'flat #'flat))))

(defun %seen-curves (solids toward axes smooth)
  "The curves of SOLIDS, lists of sides; one that is a point in the view is left out."
  (loop for faces in solids for number from 0
        append (loop for whole in (%curves-seen faces toward smooth)
                     append (loop for edge in (if (%edge-on-p whole toward) (%one-way-pieces whole toward) (list whole))
                                  for flat = (%flat-redge edge toward axes)
                                  unless (and (null (redge-centre flat)) (%near-points-p (redge-from flat) (redge-to flat)))
                                    collect (make-seen-curve :edge edge :flat flat :solid number)))))

(defun %part-under (curve flat toward axes)
  "Which part of the way of the edge of CURVE is seen at the point FLAT of the plane."
  (let ((edge (seen-edge curve)))
    (cond ((null (redge-centre edge)) (%redge-place (seen-flat curve) flat))
          ((%edge-on-p edge toward)
           ;; it goes one way: halve
           (let* ((line (seen-flat curve)) (at (%redge-place line flat)) (low 0.0d0) (high 1.0d0))
             (loop repeat 50 for middle = (/ (+ low high) 2)
                   do (if (< (%redge-place line (%flat-redge-point edge middle axes)) at) (setf low middle) (setf high middle)))
             (/ (+ low high) 2)))
          (t (let* ((point (%plane->world axes flat)) (axis (redge-axis edge)))
               (%redge-place edge (%v+ point (%v* (/ (%dot-product axis (%v- (redge-centre edge) point)) (%dot-product axis toward)) toward))))))))

(defun %flat-redge-point (edge part axes)
  (let ((there (%world->plane axes (%redge-at edge part)))) (list (first there) (second there) 0.0d0)))

;;; --- cut and sorted ------------------------------------------------------------------------------------------------

(defun %places-through-sides (edge faces)
  "The parts of the way of EDGE where it goes through the surfaces of FACES."
  (let ((count 48))
    (loop for face in faces
          append (flet ((above (part) (%surface-distance face (%redge-at edge part))))
                   (loop with last = (above 0.0d0)
                         for i from 1 to count for part = (/ (float i 1d0) count) for new = (above part)
                         ;; one that begins on the surface does not go through it there
                         when (and (/= 0 last) (<= (* last new) 0))
                           collect (let ((low (/ (1- i) (float count 1d0))) (high part))
                                     (loop repeat 50 for middle = (/ (+ low high) 2)
                                           do (if (plusp (* last (above middle))) (setf low middle) (setf high middle)))
                                     (/ (+ low high) 2))
                         do (setf last new))))))

(defun %cut-curve (curve curves solids toward axes)
  "The pieces ((FROM TO) ...) of the way of CURVE between those that cross it in the view, and the sides that it goes through."
  (let* ((edge (seen-edge curve)) (flat (seen-flat curve)) (near (/ (* 100 +region-gap+) (max 1d-300 (%redge-length flat)))) (whole (%whole-redge-p edge))
         (box (%box-of-points (%redge-box-points flat)))
         (places
           (append
            (loop for other in curves
                  unless (or (eq other curve)
                             (destructuring-bind ((x1 y1 z1) (x2 y2 z2)) box
                               (declare (ignore z1 z2))
                               (destructuring-bind ((u1 v1 w1) (u2 v2 w2)) (%box-of-points (%redge-box-points (seen-flat other)))
                                 (declare (ignore w1 w2))
                                 (or (< (+ x2 1d-6) u1) (< (+ u2 1d-6) x1) (< (+ y2 1d-6) v1) (< (+ v2 1d-6) y1)))))
                    append (loop for point in (%redges-meet flat (seen-flat other)) collect (%part-under curve point toward axes)))
            (loop for faces in solids for number from 0
                  unless (eql number (seen-solid curve)) append (%places-through-sides edge faces))))
         (sorted (loop with last = -1 for place in (sort (mapcar (lambda (place) (if whole (mod place 1.0d0) place)) places) #'<)
                       when (and (< near (- place last)) (if whole (< place (- 1 near)) (< near place (- 1 near)))) collect (setf last place))))
    (cond ((null sorted) (list (list 0.0d0 1.0d0)))
          (whole (loop for (from to) on (append sorted (list (1+ (first sorted)))) while to collect (list from to)))
          (t (loop for (from to) on (append (list 0.0d0) sorted (list 1.0d0)) while to collect (list from to))))))

(defun %hidden-from-p (point faces toward)
  "Whether a side of FACES is between POINT and the viewer."
  (loop for face in faces
          thereis (loop for at in (%line-hits face point toward)
                          thereis (and (< (* 1d-5 *solid-size*) at) (%on-face-p face (%v+ point (%v* at toward)))))))

(defun %same-place-seen-p (a b)
  "Whether the flat pieces A and B lie on each other."
  (and (%same-carrier-p a b)
       (or (and (%whole-redge-p a) (%whole-redge-p b))
           (and (not (%whole-redge-p a)) (not (%whole-redge-p b)) (%near-points-p (%redge-at a 1/2) (%redge-at b 1/2))
                (< (abs (- (%redge-length a) (%redge-length b))) 1d-5)))))

(defun %profile-of-solids (solids toward smooth)
  "(values SEEN HIDDEN): the edges of the world that show SOLIDS, lists of sides, to who looks along TOWARD, a unit vector to the
viewer. With SMOOTH also those where the sides go on smoothly."
  (let* ((all (reduce #'append solids)) (*solid-size* (max 1d-6 (%reach-of all '()))) (axes (%plane-axes toward))
         (curves (%seen-curves solids toward axes smooth)) (pieces '()) (seen '()) (hidden '()))
    ;; (CURVE FROM TO FLAT HEIGHT), the nearest first
    (dolist (curve curves)
      (loop for (from to) in (%cut-curve curve curves solids toward axes)
            for edge = (%redge-part (seen-edge curve) from to)
            do (push (list curve from to (%flat-redge edge toward axes) (%dot-product toward (%redge-at edge 1/2))) pieces)))
    (let ((kept '()))
      (dolist (piece (stable-sort (reverse pieces) #'> :key #'fifth))
        (unless (some (lambda (other) (%same-place-seen-p (fourth piece) (fourth other))) kept) (push piece kept)))
      (dolist (curve curves)
        (let ((runs '()) (edge (seen-edge curve)))
          (loop for piece in (sort (remove-if-not (lambda (piece) (eq curve (first piece))) kept) #'< :key #'second)
                do (destructuring-bind (from to) (subseq piece 1 3)
                     (let ((way (if (%hidden-from-p (%redge-at (%redge-part edge from to) 0.4637d0) all toward) :hidden :seen)) (last (first runs)))
                       (if (and last (eq way (first last)) (< (abs (- from (third last))) 1d-9))
                           (setf (third last) to)
                           (push (list way from to) runs)))))
          (setf runs (nreverse runs))
          ;; around a circle the last one goes on with the first
          (when (and (rest runs) (%whole-redge-p edge))
            (let ((last (first (last runs))) (first (first runs)))
              (when (and (eq (first last) (first first)) (< (abs (- (third last) 1 (second first))) 1d-9))
                (setf (second first) (- (second last) 1) runs (butlast runs)))))
          (loop for (way from to) in runs
                for part = (if (< (- 1 1d-9) (- to from)) edge (%redge-part edge from to))
                do (if (eq way :seen) (push part seen) (push part hidden))))))
    (values (nreverse seen) (nreverse hidden))))
