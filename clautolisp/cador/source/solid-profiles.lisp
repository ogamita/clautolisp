;;;; solid-profiles.lisp -- what a solid looks like from one side: its edges and the outlines of its round sides, cut into what
;;;; can be seen and what is hidden.
;;;;
;;;; Every curve is laid flat on a plane square to the view and cut where the others cross it there. Of the pieces that lie on
;;;; each other the nearest one stays. A piece is hidden when the line from its middle to the viewer meets a side of a solid.

(in-package #:clautolisp.cador)

(defstruct (seen-curve (:conc-name seen-))
  "EDGE in the world and FLAT, the same one in the coordinates of the plane of the view; SOLID is the number of its solid. A short line of a
curve has in RUN the RUN-OF-LINES that it is one of, and in LOW and HIGH which parts of the way of that curve it goes between. BOX: that of FLAT.
MEETING is the SOLID-EDGE that it is of, and CUTS are the parts of its way where outlines touch it."
  edge flat solid run low high box meeting cuts)

(defstruct (run-of-lines (:conc-name run-))
  "The short lines of one CURVE, an edge or the outline of FACE. FLAT is CURVE on the plane of the view and BOX that of it;
STRAIGHT: it is seen as a line there, on which it may go to and fro."
  curve face flat box straight)

;;; --- the outlines of round sides -----------------------------------------------------------------------------------

(defun %clipped-to-face (edges face)
  "What lies in FACE of EDGES, which are on its surface."
  (let ((border (loop for loop in (sface-loops face) unless (%point-loop-p loop) append loop)))
    (if (null border)
        edges
        (loop for edge in edges
              append (loop for piece in (if (redge-curve edge)
                                            (%parts-in-face edge face)
                                            (loop for piece in (%redge-pieces edge (loop for side in border append (%redges-cross edge side)))
                                                  when (%on-face-p face (%redge-at piece 0.4637d0)) collect piece))
                           collect piece)))))

(defun %parts-in-face (edge face)
  "The parts of EDGE, a curve on the surface of FACE, that lie in it."
  (let ((count (max 64 (* 2 (%scurve-count (redge-curve edge))))) (parts '()) (start nil) (whole (%whole-redge-p edge)))
    (flet ((in-p (at) (%on-face-p face (%redge-at edge at)))
           (border (in out) (loop repeat 45 for middle = (/ (+ in out) 2) do (if (%on-face-p face (%redge-at edge middle)) (setf in middle) (setf out middle))) in))
      (loop with last-in = nil
            ;; its ends may lie on an edge
            for i to count for at = (cond ((and (zerop i) (not whole)) 1d-7) ((and (= i count) (not whole)) (- 1 1d-7)) (t (/ i 1.0d0 count))) for in = (in-p at) for last = nil then before for before = at
            do (cond ((and in (not last-in)) (setf start (if last (border at last) 0.0d0)))
                     ((and last-in (not in)) (push (list start (border last at)) parts)))
               (setf last-in in)
            finally (when last-in (push (list start 1.0d0) parts)))
      (setf parts (nreverse parts))
      (let ((first (first parts)) (last (first (last parts))))
        (when (and whole (rest parts) (zerop (first first)) (= 1 (second last)))
          (setf parts (append (rest (butlast parts)) (list (list (first last) (1+ (second first))))))))
      (loop for (from to) in parts
            when (< 1d-6 (- to from)) collect (if (and (zerop from) (= 1 to)) edge (%redge-part edge from to))))))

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
      (:lofted (%clipped-to-face (funcall '%side-outlines face toward) face))
      (:ruled
       (when (funcall '%twisted-p face) (return-from %outlines-of-face (%clipped-to-face (funcall '%side-outlines face toward) face)))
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
  "The curves around a :TURNED FACE: at each place of its profile the normal is square to the sight at two angles, or at none."
  (let* ((rise (%dot-product (sface-axis face) toward)) (a (%dot-product (sface-major face) toward)) (b (%dot-product (%sface-across face) toward))
         (size (sqrt (+ (* a a) (* b b)))) (middle (atan b a)) (count 192) (high (if (%ring-profile-p face) +turn+ +half-turn+)))
    (labels ((cosine (v)
               ;; the normal is HEIGHT-WAY outwards less FAR-WAY along the axis
               (destructuring-bind ((far height none) (far-way height-way zero)) (multiple-value-list (multiple-value-call #'%profile-seen face (%profile-values face v)))
                 (declare (ignore far height none zero))
                 (if (< (abs height-way) 1d-12) 2 (/ (* far-way rise) (* height-way size)))))
             (touched-p (v) (<= (abs (cosine v)) 1))
             (border (in out) (loop repeat 60 for middle = (/ (+ in out) 2) do (if (touched-p middle) (setf in middle) (setf out middle))) in)
             (along (sign from to)
               (loop with parts = 48 for i to parts for v = (+ from (* (- to from) 1/2 (- 1 (cos (/ (* i +half-turn+) parts)))))
                     collect (values (%face-point face (+ middle (* sign (acos (max -1 (min 1 (cosine v)))))) v)))))
      (when (< 1d-9 size)
        (let ((runs '()) (start nil) (at-end nil))
          (loop for i to count for v = (/ (* i high) count) for last = nil then before for before = v
                do (cond ((and (touched-p v) (null start)) (setf start (if last (list (border v last) t) (list v nil))))
                         ((and start (not (touched-p v))) (push (list start (list (border last v) t)) runs) (setf start nil)))
                   (setf at-end v))
          (when start (push (list start (list at-end nil)) runs))
          ;; where the two angles become one, one curve goes on with the other
          (loop for ((from from-turns) (to to-turns)) in (remove-if (lambda (run) (< (- (first (second run)) (first (first run))) 1d-6)) (nreverse runs))
                append (let ((one (along 1 from to)) (other (reverse (along -1 from to))))
                         (flet ((curve (points)
                                  (let ((kept (loop with last = nil for point in points
                                                    unless (and last (< (%vlen (%v- point last)) (* 1d-7 *solid-size*))) collect (setf last point))))
                                    (when (rest kept) (list (%curve-through kept))))))
                           (cond ((and to-turns (< (- 1 1d-6) (abs (cosine to)))) (curve (append one other)))
                                 ((and from-turns (< (- 1 1d-6) (abs (cosine from)))) (curve (append other one)))
                                 (t (append (curve one) (curve other))))))))))))

(defun %torus-outlines (face toward)
  "The two curves around a torus seen from any other side."
  (let ((rise (%dot-product (sface-axis face) toward)) (count 96) (major (%vunit (sface-major face))) (minor (%vunit (%sface-across face))))
    (loop for more in (list 0.0d0 +half-turn+)
          collect (let ((points (loop for i to count
                                     collect (let* ((u (* i (/ +turn+ count)))
                                                    (out (+ (* (cos u) (%dot-product major toward)) (* (sin u) (%dot-product minor toward)))))
                                               (values (%face-point face u (+ more (atan (- out) rise))))))))
                    (%curve-through points)))))

(defun %outline-edge-p (sedge toward)
  "Whether the smooth edge SEDGE is where a side goes out of sight."
  (let ((edge (sedge-edge sedge)))
    (loop for part in '(0.17d0 0.71d0)
          always (< (abs (%dot-product toward (%surface-normal (sedge-one sedge) (%redge-at edge part)))) 1d-9))))

(defun %corner-of-side-p (sedge)
  "Whether SEDGE goes along the corner where the closed profile of a single side begins."
  (let* ((face (sedge-one sedge)) (profile (and (eq face (sedge-two sedge)) (sface-profile face))))
    (when (and profile (scurve-closed profile) (not (%smooth-end-p profile)))
      (loop for part in '(0.2d0 0.7d0)
            always (multiple-value-bind (u v) (%face-place face (%redge-at (sedge-edge sedge) part))
                     (let ((at (if (eq :turned (sface-kind face)) v u))) (< (abs (- at (* +turn+ (round at +turn+)))) 1d-6)))))))

(defun %corners-of-side (face edges)
  "The lines of FACE along the corner where its closed profile begins, unless they are among EDGES, those of its solid."
  (let ((profile (sface-profile face)) (loops (remove-if #'%point-loop-p (sface-loops face))))
    (when (and profile (scurve-closed profile) (not (%smooth-end-p profile))
               (notany (lambda (sedge) (and (eq face (sedge-one sedge)) (%corner-of-side-p sedge))) edges))
      (cond ((member :profile (funcall '%seams-of-face face)) (funcall '%seam-edges face :profile (funcall '%seam-places face :profile loops)))
            ((and (null loops) (eq :turned (sface-kind face))) (list (%place-circle face 0.0d0 0.0d0 +turn+)))))))

(defun %curves-seen (faces toward smooth)
  "The curves that show the solid of FACES along TOWARD, each (EDGE RUN LOW HIGH SOLID-EDGE CUTS); with SMOOTH also the edges where its sides go on smoothly."
  (let* ((outlines (loop for face in faces append (loop for edge in (%outlines-of-face face toward) collect (list face edge))))
         (edges (%edges-of-solid faces))
         (touched (loop for (nil edge) in outlines collect (redge-from edge) collect (redge-to edge))))
    (flet ((seen (edge face &optional sedge)
             (let ((edge (if face edge (%round-edge edge))))
               (if (redge-curve edge)
                   (loop with run = (make-run-of-lines :curve edge :face face)
                         for (line low high) in (%short-lines edge touched) collect (list line run low high sedge))
                   (list (list edge nil 0 1 sedge (%places-touched edge touched)))))))
      (append (loop for sedge in edges
                    when (or smooth (not (%smooth-edge-p sedge)) (%corner-of-side-p sedge) (%outline-edge-p sedge toward)) append (seen (sedge-edge sedge) nil sedge))
              (loop for face in faces append (loop for edge in (%corners-of-side face edges) append (seen edge nil)))
              (loop for (face edge) in outlines append (seen edge face))))))

(defun %round-edge (edge)
  "EDGE, or the arc that it is when it is a curve that goes along one."
  (if (or (null (redge-curve edge)) (< (%redge-length edge) (* 1d-6 *solid-size*)))
      edge
      (let* ((whole (%whole-redge-p edge)) (from (%redge-at edge 0)) (middle (%redge-at edge (if whole 1/3 1/2))) (to (%redge-at edge (if whole 2/3 1)))
             (a (%v- middle from)) (b (%v- to from)) (up (%cross-product a b)) (square (%dot-product up up)))
        (if (< square (* 1d-12 (%dot-product a a) (%dot-product b b)))
            edge
            (let* ((out (%v* (/ (* 2 square)) (%v+ (%v* (%dot-product a a) (%cross-product b up)) (%v* (%dot-product b b) (%cross-product up a)))))
                   (centre (%v+ from out)) (radius (%vlen out)) (axis (%vunit up)))
              (if (loop for i to 24 for spoke = (%v- (%redge-at edge (/ i 24)) centre)
                        always (and (< (abs (- (%vlen spoke) radius)) (* 1d-6 radius)) (< (abs (%dot-product spoke axis)) (* 1d-6 radius))))
                  (let ((major (%v- from centre)))
                    (%conic-redge centre major 1.0d0 axis 0.0d0
                                  (if whole +turn+ (let ((spoke (%v- to centre))) (mod (atan (%dot-product spoke (%cross-product axis major)) (%dot-product spoke major)) +turn+)))))
                  edge))))))

(defun %places-touched (edge touched)
  "The parts of the way of EDGE where those of the points TOUCHED are that are on it."
  (loop for point in touched for at = (%redge-place edge point)
        when (and at (< 1d-6 at (- 1 1d-6)) (< (%vlen (%v- point (%redge-at edge at))) (* 1d-5 *solid-size*))) collect at))

(defun %short-lines (edge touched)
  "EDGE, a curve, as short lines, each (LINE FROM TO), with the parts of its way between which it goes; it is cut at those of the points TOUCHED that are on it."
  (let* ((count (max 16 (ceiling (%scurve-turning (redge-curve edge)) (/ +turn+ 96)))) (near (/ 0.25d0 count))
         (cuts (remove-if-not (lambda (at) (< near at (- 1 near))) (%places-touched edge touched)))
         (places (sort (append (remove-duplicates cuts :test (lambda (a b) (< (abs (- a b)) near)))
                               (loop for i to count for at = (/ i count) unless (some (lambda (cut) (< (abs (- at cut)) near)) cuts) collect at))
                       #'<)))
    (loop for (from to) on places while to collect (list (%line-redge (%redge-at edge from) (%redge-at edge to)) from to))))

;;; --- flat on the plane of the view ---------------------------------------------------------------------------------

(defun %edge-on-p (edge toward)
  (and (redge-centre edge) (< (abs (%dot-product (redge-axis edge) toward)) 1d-9)))

(defun %one-way-pieces (edge toward)
  "The parts of EDGE, an arc seen from its side, that go one way there."
  (let* ((along (%vunit (%cross-product (redge-axis edge) toward))) (turn (atan (%dot-product (%redge-minor edge) along) (%dot-product (redge-major edge) along))))
    (%redge-pieces edge (list (%redge-on edge turn) (%redge-on edge (+ turn +half-turn+))))))

(defun %flat-curve (edge)
  "EDGE, a curve on the plane of the view: a line when it is seen as one."
  (funcall '%straightened (redge-curve edge)))

(defun %flat-redge (edge toward axes)
  "EDGE in the coordinates of AXES, the last of which is TOWARD, with the height 0."
  (flet ((flat (point) (let ((there (%world->plane axes point))) (list (first there) (second there) 0.0d0))))
    (if (or (null (redge-centre edge)) (%edge-on-p edge toward))
        (if (redge-curve edge)
            (%flat-curve (%mapped-redge edge #'flat #'flat))
            (%line-redge (flat (redge-from edge)) (flat (redge-to edge))))
        (%mapped-redge (%redge-onto edge toward '(0.0d0 0.0d0 0.0d0) toward) #'flat #'flat))))

(defun %seen-curves (solids toward axes smooth)
  "The curves of SOLIDS, lists of sides; one that is a point in the view is left out."
  (loop for faces in solids for number from 0
        append (loop for (whole run low high meeting cuts) in (%curves-seen faces toward smooth)
                     append (loop for edge in (if (%edge-on-p whole toward) (%one-way-pieces whole toward) (list whole))
                                  for flat = (%flat-redge edge toward axes)
                                  unless (and (null (redge-centre flat)) (%near-points-p (redge-from flat) (redge-to flat)))
                                    collect (make-seen-curve :edge edge :flat flat :solid number :run run :low low :high high :meeting meeting :cuts (unless (%edge-on-p whole toward) cuts)
                                                             :box (%box-of-points (%redge-box-points flat)))))))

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
         (box (seen-box curve))
         (places
           (append
            (seen-cuts curve)
            (loop for other in curves
                  unless (or (eq other curve)
                             (destructuring-bind ((x1 y1 z1) (x2 y2 z2)) box
                               (declare (ignore z1 z2))
                               (destructuring-bind ((u1 v1 w1) (u2 v2 w2)) (seen-box other)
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

(defun %behind-its-sides-p (curve point toward)
  "Whether the sight from POINT, on the edge CURVE, goes into the solid there: a line of the sight that hardly goes in is not found."
  (let ((meeting (seen-meeting curve)))
    (when (and meeting (sedge-one meeting) (sedge-two meeting) (not (eq (sedge-one meeting) (sedge-two meeting))))
      (let* ((one (%surface-normal (sedge-one meeting) point)) (two (%surface-normal (sedge-two meeting) point)) (edge (seen-edge curve))
             (way (if (redge-centre edge) (%redge-way edge (%redge-place edge point)) (%v- (redge-to edge) (redge-from edge))))
             (away (count-if (lambda (normal) (< (%dot-product toward normal) -1d-6)) (list one two)))
             ;; the side ONE is to the left of the edge: hollow when it rises over the other one
             (hollow (< (* 1d-6 (%vlen way)) (%dot-product (%cross-product one way) two))))
        (if hollow (< 0 away) (= 2 away))))))

(defun %run-seen-flat (run axes)
  "RUN, that of a curve, with what it knows of its curve on the plane of the view."
  (unless (run-flat run)
    (flet ((flat (p) (let ((there (%world->plane axes p))) (list (first there) (second there) 0.0d0))))
      (let* ((edge (%mapped-redge (run-curve run) #'flat #'flat)) (points (loop for i to 32 collect (%redge-at edge (/ i 32)))) (from (first points))
             (far (reduce (lambda (a b) (if (< (%vlen (%v- a from)) (%vlen (%v- b from))) b a)) points)) (size (%vlen (%v- far from))))
        (setf (run-flat run) edge (run-box run) (%box-of-points (%redge-box-points edge))
              (run-straight run) (or (< size 1d-9)
                                     (let ((way (%v* (/ size) (%v- far from))))
                                       (every (lambda (point) (< (%vlen (%cross-product way (%v- point from))) (* 1d-7 *solid-size*))) points)))))))
  run)

(defun %covered-p (curve from to flat kept curves toward axes)
  "Whether the piece between two parts of the way of CURVE, a short line of a curve and FLAT on the plane of the view, lies there on another one that is
nearer to the viewer: on one of the pieces KEPT when it is seen as a line, or else on one of CURVES."
  (let ((run (%run-seen-flat (seen-run curve) axes)) (near (* 1d-6 *solid-size*)))
    (if (run-straight run)
        (let ((middle (%redge-at flat 1/2)) (way (%vunit (%v- (redge-to flat) (redge-from flat)))))
          (loop for piece in kept for other = (fourth piece)
                  thereis (and (%straight-p other)
                               (let* ((along (%v- (redge-to other) (redge-from other))) (size (%vlen along)))
                                 (and (< (%vlen (%cross-product way along)) (* 1d-6 size))
                                      (< (%vlen (%cross-product way (%v- middle (redge-from other)))) near)
                                      (<= 0 (/ (%dot-product (%v- middle (redge-from other)) along) (* size size)) 1))))))
        (let* ((points (loop for at in '(0.1d0 0.5d0 0.9d0)
                             collect (%redge-at (run-curve run) (+ (seen-low curve) (* (+ from (* at (- to from))) (- (seen-high curve) (seen-low curve)))))))
               (places (mapcar (lambda (p) (let ((there (%world->plane axes p))) (list (first there) (second there) 0.0d0))) points)))
          (loop for tail on curves for other = (seen-run (first tail))
                  thereis (and other (run-curve other) (not (eq other run)) (not (and (rest tail) (eq other (seen-run (second tail)))))
                               (not (run-straight (%run-seen-flat other axes)))
                               (destructuring-bind ((x1 y1 z1) (x2 y2 z2)) (run-box other)
                                 (declare (ignore z1 z2))
                                 (every (lambda (place) (and (< (- x1 near) (first place) (+ x2 near)) (< (- y1 near) (second place) (+ y2 near)))) places))
                               (loop for place in places for point in points
                                     always (let ((at (%redge-place (run-flat other) place)))
                                              (and at (< -1d-9 at (+ 1 1d-9)) (< (%vlen (%v- place (%redge-at (run-flat other) at))) near)
                                                   (let ((over (%dot-product toward (%v- (%redge-at (run-curve other) at) point))))
                                                     (or (< near over)
                                                         ;; of two at one place the first one stays
                                                         (and (< (- near) over) (< (position (first tail) curves) (position curve curves))))))))))))))

(defun %place-to-look-from (curve from to)
  "A point of the piece between two parts of the way of CURVE. That of a short line is on its curve, and of an outline a little outside of the side:
the sight touches the side there."
  (let ((run (seen-run curve)) (at (+ from (* 0.4637d0 (- to from)))))
    (if (null run)
        (%redge-at (%redge-part (seen-edge curve) from to) 0.4637d0)
        (let ((point (if (run-curve run)
                         (%redge-at (run-curve run) (+ (seen-low curve) (* at (- (seen-high curve) (seen-low curve)))))
                         (%redge-at (seen-edge curve) at)))
              (face (run-face run)))
          (if (null face)
              point
              (multiple-value-bind (u v) (%face-place face point)
                (let ((on (values (%face-point face u v)))) (%v+ on (%v* (* 1d-5 *solid-size*) (%surface-normal face on))))))))))

(defun %curve-through (points)
  "The edge that is a smooth curve through POINTS, with no more nodes than it needs."
  (let* ((points (coerce points 'vector)) (count (1- (length points))) (size (max 1d-9 (%vlen (apply #'%v- (%box-of-points (coerce points 'list))))))
         (places (coerce (loop with at = 0.0d0 for i to count when (plusp i) do (incf at (%vlen (%v- (aref points i) (aref points (1- i))))) collect at) 'vector))
         (closed (< (%vlen (%v- (aref points 0) (aref points count))) (* 1d-7 size))))
    (flet ((way (i)
             ;; that of the parabola through the point and its neighbours
             (flet ((slope (i) (%v* (/ (- (aref places (1+ i)) (aref places i))) (%v- (aref points (1+ i)) (aref points i))))
                    (size (i) (- (aref places (1+ i)) (aref places i))))
               (flet ((between (a b) (%v* (/ (+ (size a) (size b))) (%v+ (%v* (size b) (slope a)) (%v* (size a) (slope b))))))
                 (cond ((= 1 count) (slope 0))
                       ((< 0 i count) (between (1- i) i))
                       (closed (between (1- count) 0))
                       ((zerop i) (%v- (%v* 2 (slope 0)) (between 0 1)))
                       (t (%v- (%v* 2 (slope (1- count))) (between (- count 2) (1- count)))))))))
      (let ((nodes (coerce (loop for i to count collect (list (aref places i) (aref points i) (way i))) 'vector)))
        (loop for step in '(16 8 4 2 1)
              do (let ((curve (%scurve-of-nodes (loop for i from 0 below count by step collect (aref nodes i) into some finally (return (append some (list (aref nodes count)))))
                                               :closed closed)))
                   (when (or (= 1 step)
                             (loop for (at point) across nodes always (< (%vlen (%v- (%scurve-values curve at) point)) (* 1d-6 size))))
                     (return (funcall '%straightened curve)))))))))

(defun %lines-put-together (pieces)
  "The edges of PIECES, each (CURVE FROM TO EDGE) in their order: those of one run that go on from each other are one."
  (let ((groups '()))
    (dolist (piece pieces)
      (destructuring-bind (curve from to edge) piece
        (declare (ignore from to))
        (let ((last (first groups)))
          (if (and last (seen-run curve) (eq (seen-run curve) (seen-run (first (first last))))
                   (%near-points-p (redge-to (fourth (first last))) (redge-from edge)))
              (push piece (first groups))
              (push (list piece) groups)))))
    (setf groups (mapcar #'reverse (nreverse groups)))
    ;; around a closed curve the last one goes on with the first
    (loop for tail on groups for group = (first tail) for run = (seen-run (first (first group)))
          when (and run (not (and (rest tail) (eq run (seen-run (first (first (second tail))))))))
            do (let ((first (find run groups :key (lambda (group) (seen-run (first (first group)))))))
                 (when (and (not (eq first group)) (or (null (run-curve run)) (%smooth-end-p (redge-curve (run-curve run)))) (%near-points-p (redge-to (fourth (first (last group)))) (redge-from (fourth (first first)))))
                   (setf (first tail) (append group first) groups (remove first groups :count 1)))))
    (loop for group in groups for (curve from to edge) = (first group) for run = (seen-run curve)
          collect (cond ((null run) edge)
                        ((run-curve run)
                         (flet ((part (curve at) (+ (seen-low curve) (* at (- (seen-high curve) (seen-low curve))))))
                           (destructuring-bind (last-curve last-from last-to last-edge) (first (last group))
                             (declare (ignore last-from last-edge))
                             (let ((low (part curve from)) (high (part last-curve last-to)))
                               (when (<= high low) (incf high))
                               (if (< (- 1 1d-9) (- high low)) (run-curve run) (%redge-part (run-curve run) low high))))))
                        ((null (rest group)) (progn to edge))
                        (t (%curve-through (cons (redge-from edge) (mapcar (lambda (piece) (redge-to (fourth piece))) group))))))))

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
        (destructuring-bind (curve from to flat height) piece
          (declare (ignore height))
          (unless (flet ((bent-p (curve) (and (seen-run curve) (run-curve (seen-run curve)))))
                    ;; the short lines of two curves may be on one line where the curves are not
                    (or (and (bent-p curve) (%covered-p curve from to flat kept curves toward axes))
                        (some (lambda (other) (and (not (and (bent-p curve) (bent-p (first other)))) (%same-place-seen-p flat (fourth other)))) kept)))
            (push piece kept))))
      (dolist (curve curves)
        (let ((runs '()) (edge (seen-edge curve)))
          (loop for piece in (sort (remove-if-not (lambda (piece) (eq curve (first piece))) kept) #'< :key #'second)
                do (destructuring-bind (from to) (subseq piece 1 3)
                     (let ((way (if (let ((point (%place-to-look-from curve from to))) (or (%behind-its-sides-p curve point toward) (%hidden-from-p point all toward))) :hidden :seen)) (last (first runs)))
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
                do (if (eq way :seen) (push (list curve from to part) seen) (push (list curve from to part) hidden))))))
    (values (%lines-put-together (nreverse seen)) (%lines-put-together (nreverse hidden)))))
