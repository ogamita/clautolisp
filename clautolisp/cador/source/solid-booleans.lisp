;;;; solid-booleans.lisp -- solids together, less each other, in common, and cut by a plane.
;;;;
;;;; All edges of the solids and all curves where a surface of the one meets one of the other are cut where they meet each
;;;; other. A piece of them stays when, on a surface it lies on, what is above and below that surface is not the same at
;;;; its left and at its right. So sides in one plane become one side, and nothing depends on the kinds of the surfaces
;;;; but where they meet: lines, circles and ellipses are known, and other curves are followed (solid-meetings.lisp).

(in-package #:clautolisp.cador)

(defvar *solid-size* 1.0d0 "How large the solids are that are put together.")

(defvar *parts-only-touch* nil
  "True where the two solids that are put together have only parts of flat sides in common, so that no other surfaces meet inside them.")

(defvar *follow-meetings* nil "True where edges along other curves (solid-meetings.lisp) are known to what asks for the meeting of two surfaces.")

(defvar *corners* nil
  "(POINTS . TABLE): the ends of all edges that are cut with each other, and which of them each edge goes through. Where two edges go along
each other for a while beside such a point, that is where they meet.")

(define-condition unknown-meeting (error) () (:documentation "Two surfaces meet in a curve that is not known here."))

;;; --- one surface --------------------------------------------------------------------------------------------------

(defun %surface-normal (face point)
  "The normal to the outside of the surface of FACE at POINT on it."
  (ecase (sface-kind face)
    (:plane (sface-axis face))
    ((:swept :turned :ruled :lofted)
     (multiple-value-bind (u v) (%face-place face point)
       (flet ((normal (v) (multiple-value-bind (at along-u along-v) (%face-point face u v)
                            (declare (ignore at))
                            (%v* (sface-front face) (%cross-product along-u along-v)))))
         (let ((normal (normal v)))
           (if (< 1d-12 (%vlen normal))
               (%vunit normal)
               ;; at a pole
               (let ((near (normal (if (< v 1) (+ v 1d-5) (- v 1d-5)))))
                 (%v* (if (minusp (%dot-product near (sface-axis face))) -1 1) (sface-axis face))))))))
    (:cone (multiple-value-bind (u v a b across) (%face-place face point)
             (declare (ignore u v))
             (let* ((major (sface-major face)) (minor (%sface-across face)) (across (max across 1d-300))
                    (away (%v+ (%v* (/ a across (%dot-product major major)) major) (%v* (/ b across (%dot-product minor minor)) minor))))
               (%v* (if (minusp (sface-cosine face)) -1 1) (%vunit (%v- away (%v* (%cone-slope face) (sface-axis face))))))))
    (:round (let* ((out (%v- point (sface-centre face))) (axis (sface-axis face)) (flat (%v- out (%v* (%dot-product out axis) axis)))
                   (ring (if (or (zerop (sface-ring face)) (< (%vlen flat) 1d-12)) '(0.0d0 0.0d0 0.0d0) (%v* (sface-ring face) (%vunit flat)))))
              (%v* (if (minusp (sface-radius face)) -1 1) (%vunit (%v- out ring)))))))

(defun %surface-distance (face point)
  "How far POINT is above the surface of FACE, away from its axis or on the side of a plane's normal; for a cone of an ellipse
only near the surface."
  (ecase (sface-kind face)
    (:plane (%dot-product (sface-axis face) (%v- point (sface-centre face))))
    ((:swept :turned :ruled :lofted) (let* ((near (%on-surface face point)) (out (%v- point near)) (above (%dot-product out (%v* (sface-front face) (%surface-normal face near)))))
                        ;; beside an end or a corner of the profile it is not square to the surface
                        (if (minusp above) (- (%vlen out)) (%vlen out))))
    (:cone (multiple-value-bind (u v a b across height) (%face-place face point)
             (declare (ignore u v a b))
             (* (%vlen (sface-major face)) (min 1 (sface-ratio face)) (abs (sface-cosine face)) (- across (+ 1 (* height (%cone-slope face)))))))
    (:round (let* ((out (%v- point (sface-centre face))) (height (%dot-product out (sface-axis face)))
                   (flat (%vlen (%v- out (%v* height (sface-axis face))))) (wide (- flat (sface-ring face))))
              (- (sqrt (+ (* wide wide) (* height height))) (abs (sface-radius face)))))))

(defun %on-surface (face point)
  "The point of the surface of FACE near to POINT."
  (if (eq :plane (sface-kind face))
      (%v- point (%v* (%surface-distance face point) (sface-axis face)))
      (multiple-value-bind (u v) (%face-place face point) (values (%face-point face u v)))))

(defun %same-surface-p (one other)
  (flet ((near (p q) (< (%vlen (%v- p q)) (* 10 +region-gap+))) (along (a b) (< (%vlen (%cross-product a b)) 1d-9)))
    (and (eq (sface-kind one) (sface-kind other))
         (ecase (sface-kind one)
           (:plane (and (along (sface-axis one) (sface-axis other)) (< (abs (%surface-distance one (sface-centre other))) (* 10 +region-gap+))))
           (:cone (and (along (sface-axis one) (sface-axis other))
                       (loop for i below 8
                             always (loop for v in '(0.0d0 1.0d0)
                                          always (< (abs (%surface-distance one (%face-point other (* i 0.8d0) v))) (* 10 +region-gap+))))))
           ((:ruled :lofted)
                   (loop for i to 8
                         always (loop for v in (if (eq :ruled (sface-kind one)) '(0.0d0 1.0d0) '(0.0d0 0.3d0 0.7d0 1.0d0))
                                      always (let ((point (values (%face-point other (* i 1/8 (if (%ring-profile-p other) +turn+ +half-turn+)) v)))) (near point (%on-surface one point))))))
           ((:swept :turned) (and (along (sface-axis one) (sface-axis other))
                                  (loop for i to 8
                                        always (let ((point (values (%scurve-values (sface-profile other) (* i 1/8 (%scurve-total (sface-profile other)))))))
                                                 (near point (%on-surface one point))))))
           (:round (and (near (sface-centre one) (sface-centre other)) (< (abs (- (abs (sface-radius one)) (abs (sface-radius other)))) (* 10 +region-gap+))
                        (< (abs (- (sface-ring one) (sface-ring other))) (* 10 +region-gap+))
                        (or (zerop (sface-ring one)) (along (sface-axis one) (sface-axis other)))))))))

(defun %other-side (face)
  "The surface of FACE with its normal the other way, without loops."
  (let ((new (copy-solid-face face)))
    (setf (sface-loops new) '())
    (ecase (sface-kind face)
      (:plane (setf (sface-axis new) (%v* -1 (sface-axis face))))
      (:cone (setf (sface-sine new) (- (sface-sine face)) (sface-cosine new) (- (sface-cosine face))))
      (:round (setf (sface-radius new) (- (sface-radius face))))
      ((:swept :turned :ruled :lofted) (setf (sface-front new) (- (sface-front face)))))
    new))

;;; --- where a point is ---------------------------------------------------------------------------------------------

(defun %nearest-part (edge point &optional sight)
  "(values PART DISTANCE): where EDGE comes nearest to POINT, or seems to, seen along the unit vector SIGHT."
  (labels ((seen (v) (if sight (%v- v (%v* (%dot-product v sight) sight)) v))
           (far (part) (%vlen (seen (%v- (%redge-at edge part) point)))))
    (if (%straight-p edge)
        (let* ((way (seen (%v- (redge-to edge) (redge-from edge)))) (square (%dot-product way way))
               (part (if (zerop square) 0 (max 0 (min 1 (/ (%dot-product (%v- point (redge-from edge)) way) square))))))
          (values part (far part)))
        (let* ((curve (let ((curve (redge-curve edge))) (when (and curve (< 7 (%scurve-count curve))) curve)))
               (count (cond (curve (%scurve-count curve)) ((redge-curve edge) 16) (t (max 4 (ceiling (redge-sweep edge) 0.2d0))))) (best 0) (least (far 0)))
          (flet ((part (i) (cond ((<= i 0) 0.0d0) ((<= count i) 1.0d0) (curve (/ (svref (scurve-places curve) i) (%scurve-total curve))) (t (/ i count)))))
            (loop for i from 1 to count for distance = (if (and curve (< i (length (scurve-points curve)))) (%vlen (seen (%v- (svref (scurve-points curve) i) point))) (far (part i)))
                  when (< distance least) do (setf least distance best i))
            (flet ((refined (best least &aux (low (float (part (1- best)) 1.0d0)) (high (float (part (1+ best)) 1.0d0)))
                     ;; the way is square to the line to POINT where it is nearest
                     (flet ((slope (part) (%dot-product (%redge-way edge part) (seen (%v- (%redge-at edge part) point)))))
                       (cond ((plusp (slope low)) (setf high low))
                             ((minusp (slope high)) (setf low high))
                             (t (loop repeat 60 for middle = (/ (+ low high) 2)
                                      while (< 1d-16 (- high low))
                                      do (if (plusp (slope middle)) (setf high middle) (setf low middle))))))
                     (let ((part (/ (+ low high) 2))) (if (< (far part) least) (values part (far part)) (values (part best) least)))))
              (multiple-value-bind (part distance) (refined best least)
                ;; a closed one goes on before its start
                (if (and (zerop best) (%whole-redge-p edge))
                    (multiple-value-bind (last near) (refined count least) (if (< near distance) (values last near) (values part distance)))
                    (values part distance)))))))))

(defun %turned-by (from to normal)
  "The angle from FROM to TO around NORMAL, from 0 to a whole turn."
  (mod (atan (%dot-product normal (%cross-product from to))
             (- (%dot-product from to) (* (%dot-product from normal) (%dot-product to normal))))
       +turn+))

(defun %leaving (edge length)
  "Where EDGE goes in its first LENGTH: not its tangent, since two edges may leave a corner along one."
  (%v- (%redge-at edge (min 1/2 (/ length (max 1d-300 (%redge-length edge))))) (redge-from edge)))

(defun %coming-from (edge length)
  "The way back along the last LENGTH of EDGE."
  (%v- (%redge-at edge (max 1/2 (- 1 (/ length (max 1d-300 (%redge-length edge)))))) (redge-to edge)))

(defun %in-loops-p (loops point normal)
  "(values INSIDE DISTANCE LOOP): whether POINT is in what LOOPS go around on a surface, by the edge that is nearest. NORMAL is the
function that gives the normal to the outside at a point."
  (let ((found '()) (least nil))
    (dolist (loop loops)
      (unless (%point-loop-p loop)
        (loop for edge in loop for at from 0
              do (multiple-value-bind (part distance) (%nearest-part edge point)
                   (cond ((or (null least) (< distance (- least 1d-9))) (setf least distance found (list (list loop at part))))
                         ((< distance (+ least 1d-9)) (push (list loop at part) found)))))))
    (if (null found)
        (values t nil nil)
        ;; of two loops that have an edge in common, the one that POINT is in
        (let ((around
                (loop for (loop at part) in found
                      when (let* ((edge (nth at loop)) (place (%redge-at edge part)) (up (funcall normal place)) (out (%v- point place)))
                             (if (< 1d-9 part (- 1 1d-9))
                                 (plusp (%dot-product out (%cross-product up (%redge-way edge part))))
                                 ;; at a corner: between the edge that leaves it and the one that comes there
                                 (let* ((count (length loop)) (next (if (< part 1/2) edge (nth (mod (1+ at) count) loop)))
                                        (last (if (< part 1/2) (nth (mod (1- at) count) loop) edge))
                                        (length (* 1d-3 (min (%redge-length next) (%redge-length last)))) (away (%leaving next length)))
                                   (< (%turned-by away out up) (%turned-by away (%coming-from last length) up)))))
                        return loop)))
          (values (and around t) least (or around (first (first found))))))))

(defun %in-face-p (face point)
  "(values INSIDE DISTANCE): whether POINT on the surface of FACE is in FACE, and how far its edge is."
  (multiple-value-bind (inside far loop) (%in-loops-p (sface-loops face) point (lambda (place) (%surface-normal face place)))
    ;; the nearest edge can be that of another turn, when the side goes along a helix
    (values (if (and (eq :lofted (sface-kind face)) (funcall '%whole-lofted-p face)) (funcall '%on-lofted-p face point) inside) far loop)))

(defun %quadratic-roots (a b c)
  (if (< (abs a) 1d-14)
      (if (< (abs b) 1d-14) '() (list (- (/ c b))))
      (let ((square (- (* b b) (* 4 a c))))
        (when (plusp square) (list (/ (- (- b) (sqrt square)) 2 a) (/ (+ (- b) (sqrt square)) 2 a))))))

(defun %profile-roots (face function &optional of-places)
  "The places on the profile of FACE, angles, where FUNCTION of a point of it and the way there, or with OF-PLACES of the place, changes its
sign."
  (let* ((curve (sface-profile face)) (scale (%profile-scale face)) (roots '()) (last nil) (value nil) (before nil) (value-before nil))
    (labels ((at (place) (let ((place (if (%ring-profile-p face) place (min place +half-turn+)))) (if of-places (funcall function place) (multiple-value-call function (%profile-values face place)))))
             (root (from to value)
               (loop repeat 60 for middle = (/ (+ from to) 2) do (if (eq (minusp value) (minusp (at middle))) (setf from middle) (setf to middle)))
               (push (/ (+ from to) 2) roots))
             (turning-back (from to value most)
               ;; between FROM and TO, where it is nearest to 0, it may change its sign twice
               (loop with rest = (/ (- (sqrt 5d0) 1) 2) with sign = (if (minusp value) -1 1)
                     with a = (- to (* rest (- to from))) with b = (+ from (* rest (- to from))) with fa = (* sign (at a)) with fb = (* sign (at b)) with low = from with high = to
                     repeat 40
                     do (let ((found (cond ((< fa (* -1d-9 most)) a) ((< fb (* -1d-9 most)) b))))
                          (when found (root from found value) (root found to (- value)) (return)))
                        (if (< fa fb)
                            (setf high b b a fb fa a (- high (* rest (- high low))) fa (* sign (at a)))
                            (setf low a a b fa fb b (+ low (* rest (- high low))) fb (* sign (at b)))))))
      (loop for i below (%scurve-count curve) for low = (svref (scurve-places curve) i) for high = (svref (scurve-places curve) (1+ i))
            do (loop for part from (if (zerop i) 0 1) to 8
                     do (let* ((place (* scale (+ low (* part 1/8 (- high low))))) (new (at place)))
                          (cond ((and value (not (eq (minusp value) (minusp new)))) (root last place value))
                                ((and value-before (eq (minusp value) (minusp value-before)) (< (abs value) (abs value-before)) (<= (abs value) (abs new)))
                                 (turning-back before place value (max (abs value-before) (abs new)))))
                          (setf before last value-before value last place value new))))
      roots)))

(defun %line-hits (face from way)
  "The distances where the line of the unit vector WAY from FROM on meets the surface of FACE."
  (let ((out (%v- from (sface-centre face))) (axis (sface-axis face)))
    (ecase (sface-kind face)
      (:swept
       (let* ((flat (%v- way (%v* (%dot-product way axis) axis))) (square (%dot-product flat flat)))
         (unless (< square 1d-20)
           (let ((across (%cross-product axis flat)))
             (loop for place in (%profile-roots face (lambda (point way) (declare (ignore way)) (%dot-product across (%v- point from))))
                   collect (/ (%dot-product flat (%v- (values (%profile-values face place)) from)) square))))))
      (:lofted (funcall '%lofted-line-hits face from way))
      (:ruled
       ;; where a line of it and the line of WAY meet
       (loop for place in (%profile-roots face (lambda (at) (multiple-value-bind (a a-way b) (%ruled-values face at)
                                                              (declare (ignore a-way))
                                                              (%dot-product (%v- a from) (%cross-product way (%v- b a)))))
                                          t)
             append (multiple-value-bind (a a-way b) (%ruled-values face place)
                      (declare (ignore a-way))
                      (let* ((up (%v- b a)) (across (%cross-product way up)) (square (%dot-product across across)))
                        (unless (< square (* 1d-18 (%dot-product up up))) (list (/ (%dot-product (%cross-product (%v- a from) up) across) square)))))))
      (:turned
       (let* ((rise (%dot-product way axis)) (height (%dot-product out axis)) (flat (%v- way (%v* rise axis))) (away (%v- out (%v* height axis))))
         (flet ((seen (point way) (multiple-value-bind (point) (%profile-seen face point way) (values (first point) (second point)))))
           (if (< (abs rise) 1d-9)
               ;; at one height: where the profile is there, a circle
               (loop for place in (%profile-roots face (lambda (point way) (- (nth-value 1 (seen point way)) height)))
                     append (let ((far (multiple-value-call #'seen (%profile-values face place))))
                              (%quadratic-roots (%dot-product flat flat) (* 2 (%dot-product flat away)) (- (%dot-product away away) (* far far)))))
               (flet ((at (high) (/ (- high height) rise)))
                 (loop for place in (%profile-roots face (lambda (point way)
                                                           (multiple-value-bind (far high) (seen point way)
                                                             (let ((there (%v+ away (%v* (at high) flat)))) (- (%dot-product there there) (* far far))))))
                       collect (at (nth-value 1 (multiple-value-call #'seen (%profile-values face place))))))))))
      (:plane (let ((rise (%dot-product way axis))) (if (< (abs rise) 1d-12) '() (list (/ (- (%dot-product out axis)) rise)))))
      (:cone (let* ((major (sface-major face)) (minor (%sface-across face)) (mm (%dot-product major major)) (nn (%dot-product minor minor)) (slope (%cone-slope face))
                    (a (/ (%dot-product out major) mm)) (da (/ (%dot-product way major) mm)) (b (/ (%dot-product out minor) nn)) (db (/ (%dot-product way minor) nn))
                    (size (+ 1 (* slope (%dot-product out axis)))) (dsize (* slope (%dot-product way axis))))
               (remove-if-not (lambda (at) (plusp (+ size (* at dsize))))
                              (%quadratic-roots (- (+ (* da da) (* db db)) (* dsize dsize)) (* 2 (- (+ (* a da) (* b db)) (* size dsize)))
                                                (- (+ (* a a) (* b b)) (* size size))))))
      (:round
       (if (zerop (sface-ring face))
           (%quadratic-roots 1.0d0 (* 2 (%dot-product out way)) (- (%dot-product out out) (expt (sface-radius face) 2)))
           ;; a torus: where the distance changes its sign
           (let* ((reach (+ (sface-ring face) (abs (sface-radius face)))) (middle (- (%dot-product out way)))
                  (step (/ (abs (sface-radius face)) 16)) (hits '()))
             (flet ((above (at) (%surface-distance face (%v+ from (%v* at way)))))
               (loop with at = (- middle reach step) and value = nil
                     while (< at (+ middle reach step step))
                     do (let ((new (above at)))
                          (when (and value (minusp (* value new)))
                            (let ((low (- at step)) (high at))
                              (loop repeat 60 for between = (/ (+ low high) 2)
                                    do (if (plusp (* value (above between))) (setf low between) (setf high between)))
                              (push (/ (+ low high) 2) hits)))
                          (setf value new) (incf at step)))
               hits)))))))

(defparameter *ray-ways*
  (mapcar (lambda (way) (%v* (/ (sqrt (reduce #'+ (mapcar #'* way way)))) way))
          '((0.5377d0 0.3291d0 0.7763d0) (-0.4127d0 0.8119d0 -0.4135d0) (0.7071d0 -0.6523d0 -0.2719d0) (-0.6113d0 -0.5471d0 0.5719d0)
            (0.1931d0 0.4177d0 -0.8879d0) (-0.8713d0 0.2239d0 0.4367d0) (0.3119d0 -0.9241d0 0.2207d0)))
  "Ways that lie along no side of an ordinary solid.")

(defun %in-solid-p (faces point)
  "Whether POINT, on no face, is in the solid of FACES."
  (let ((yes 0) (no 0))
    (dolist (way *ray-ways* (> yes no))
      (let ((count 0))
        (when (block clear
                (dolist (face faces t)
                (dolist (at (%line-hits face point way))
                  (when (plusp at)
                    (multiple-value-bind (inside distance) (%in-face-p face (%v+ point (%v* at way)))
                      ;; too near to an edge to tell
                      (when (and distance (< distance (* 1d-9 *solid-size*)) (< (* 1d-7 *solid-size*) at)) (return-from clear nil))
                      (when inside (incf count)))))))
          (if (oddp count) (incf yes) (incf no))
          (when (or (= yes 2) (= no 2)) (return (> yes no))))))))

;;; --- where two surfaces meet --------------------------------------------------------------------------------------

(defun %ellipse-of-diameters (centre one two)
  "The whole ellipse around CENTRE with ONE and TWO as halves of conjugate diameters."
  (let* ((angle (/ (atan (* 2 (%dot-product one two)) (- (%dot-product one one) (%dot-product two two))) 2))
         (p (%v+ (%v* (cos angle) one) (%v* (sin angle) two))) (q (%v- (%v* (cos angle) two) (%v* (sin angle) one)))
         (axis (%vunit (%cross-product one two))))
    (when (< (%vlen p) (%vlen q)) (rotatef p q))
    (%conic-redge centre p (/ (%vlen q) (%vlen p)) axis 0.0d0 +turn+)))

(defun %circle-of (centre axis radius) (%conic-redge centre (%v* radius (%plane-u axis)) 1.0d0 axis 0.0d0 +turn+))

(defun %long-line (point way)
  "The line through POINT as long as the solids need."
  (%line-redge (%v- point (%v* (* 4 *solid-size*) way)) (%v+ point (%v* (* 4 *solid-size*) way))))

(defun %circular-p (face) (or (not (eq :cone (sface-kind face))) (< (abs (- 1 (sface-ratio face))) 1d-9)))

(defun %plane-meets-cone (plane cone)
  (let* ((normal (sface-axis plane)) (axis (sface-axis cone)) (major (sface-major cone)) (minor (%sface-across cone)) (slope (%cone-slope cone))
         (rise (%dot-product normal axis)) (down (- (%surface-distance plane (sface-centre cone)))))
    (cond
      ((< (abs slope) 1d-12)
       (if (< (abs rise) 1d-9)
           ;; along the cylinder
           (let* ((p (%dot-product normal major)) (q (%dot-product normal minor)) (size (sqrt (+ (* p p) (* q q)))) (part (/ down size)))
             (cond ((< (- 1 1d-12) (abs part) (+ 1 1d-9)) (list (%long-line (%face-point cone (+ (atan q p) (if (minusp part) +half-turn+ 0)) 0.0d0) axis)))
                   ((< (abs part) 1)
                    (loop for sign in '(1 -1) collect (%long-line (%face-point cone (+ (atan q p) (* sign (acos part))) 0.0d0) axis)))))
           (flet ((leaning (v) (%v- v (%v* (/ (%dot-product normal v) rise) axis))))
             (list (%ellipse-of-diameters (%v+ (sface-centre cone) (%v* (/ down rise) axis)) (leaning major) (leaning minor))))))
      (t
       (let* ((apex (%v- (sface-centre cone) (%v* (/ slope) axis))) (deep (- (%surface-distance plane apex)))
              (way (%v* (/ slope) axis)) (n0 (%dot-product normal way)) (p (%dot-product normal major)) (q (%dot-product normal minor)) (r (sqrt (+ (* p p) (* q q))))
              (phi (if (< r 1d-14) 0.0d0 (atan q p))))
         ;; the points of the cone are APEX + t (WAY + cos u MAJOR + sin u MINOR) for t over 0
         (flet ((ray (u) (%v+ way (%v+ (%v* (cos u) major) (%v* (sin u) minor)))))
           (cond
             ((< (abs deep) +region-gap+)
              (when (and (< 1d-14 r) (< (abs n0) (* r (+ 1 1d-12))))
                (let ((angle (acos (max -1 (min 1 (- (/ n0 r)))))))
                  (loop for sign in (if (< angle 1d-9) '(1) '(1 -1))
                        collect (let ((way (%vunit (ray (+ phi (* sign angle)))))) (%line-redge apex (%v+ apex (%v* (* 6 *solid-size*) way))))))))
             ((< (abs n0) (* r (+ 1 1d-9)))
              ;; a parabola or one branch of a hyperbola
              (let ((edges (%traced-meetings plane cone))) (dolist (edge edges edges) (setf (scurve-conic (redge-curve edge)) t))))
             ((minusp (* deep n0)) '())
             (t (flet ((at (u) (%v+ apex (%v* (/ deep (+ n0 (* r (cos (- u phi))))) (ray u)))))
                  (let* ((one (at phi)) (two (at (+ phi +half-turn+))) (centre (%v* 1/2 (%v+ one two))) (half (%v- one centre))
                         (other (%v- (at (+ phi (/ +half-turn+ 2))) centre)) (turn (%v- (%v* (cos phi) minor) (%v* (sin phi) major)))
                         ;; OTHER is c HALF + s times the other half diameter, which lies along TURN
                         (up (%cross-product half turn)) (c (/ (%dot-product (%cross-product other turn) up) (%dot-product up up)))
                         (rest (%v- other (%v* c half))))
                    (list (%ellipse-of-diameters centre half (%v* (/ (sqrt (max 1d-300 (- 1 (* c c))))) rest)))))))))))))

(defun %plane-meets-round (plane round)
  (let* ((normal (sface-axis plane)) (axis (sface-axis round)) (radius (abs (sface-radius round))) (ring (sface-ring round)) (centre (sface-centre round))
         (up (%surface-distance plane centre)) (along (abs (%dot-product normal axis))))
    (flet ((circle-of (centre up) (let ((square (- (* radius radius) (* up up))))
                                    (when (< (* +region-gap+ radius) square) (list (%circle-of (%v- centre (%v* up normal)) normal (sqrt square)))))))
      (cond ((zerop ring) (circle-of centre up))
            ((< (- 1 along) 1d-12)
             (let ((square (- (* radius radius) (* up up))))
               (cond ((< square (- (* +region-gap+ radius))) '())
                     ((< square (* +region-gap+ radius)) (list (%circle-of (%v- centre (%v* up normal)) normal ring)))
                     (t (loop for sign in '(1 -1) for size = (+ ring (* sign (sqrt square)))
                              when (< +region-gap+ size) collect (%circle-of (%v- centre (%v* up normal)) normal size))))))
            ((and (< along 1d-9) (< (abs up) +region-gap+))
             (let ((out (%vunit (%cross-product axis normal))))
               (loop for sign in '(1 -1) collect (%circle-of (%v+ centre (%v* (* sign ring) out)) normal radius))))
            ;; away from it: the torus reaches as far as this along the normal
            ((< (+ radius (* ring (sqrt (max 0 (- 1 (* along along)))))) (abs up)) '())
            (t (%traced-meetings plane round))))))

(defun %meridian (face axis base)
  "The line (:LINE RADIUS SLOPE) or the circle (:CIRCLE HEIGHT RING RADIUS) whose turning around AXIS from BASE on makes FACE, or NIL."
  (flet ((height (point) (%dot-product axis (%v- point base)))
         (off (point) (%vlen (%cross-product axis (%v- point base)))))
    (when (and (%circular-p face) (< (off (sface-centre face)) +region-gap+))
      (cond ((and (eq :round (sface-kind face)) (zerop (sface-ring face))) (list :circle (height (sface-centre face)) 0.0d0 (abs (sface-radius face))))
            ((< 1d-9 (%vlen (%cross-product axis (sface-axis face)))) nil)
            ((eq :round (sface-kind face)) (list :circle (height (sface-centre face)) (sface-ring face) (abs (sface-radius face))))
            (t (let* ((radius (%vlen (sface-major face))) (slope (* radius (%cone-slope face) (if (plusp (%dot-product axis (sface-axis face))) 1 -1))))
                 (list :line (- radius (* slope (height (sface-centre face)))) slope)))))))

(defun %meridians-meet (one other)
  "((HEIGHT RADIUS) ...) where the meridians ONE and OTHER meet."
  (when (and (eq :circle (first one)) (eq :line (first other))) (rotatef one other))
  (remove-if-not
   (lambda (place) (< +region-gap+ (second place)))
   (cond ((eq :line (first other))
          (destructuring-bind ((r1 s1) (r2 s2)) (list (rest one) (rest other))
            (unless (< (abs (- s1 s2)) 1d-12) (let ((height (/ (- r2 r1) (- s1 s2)))) (list (list height (+ r1 (* s1 height))))))))
         ((eq :line (first one))
          (destructuring-bind ((r s) (height ring radius)) (list (rest one) (rest other))
            ;; (h - HEIGHT)^2 + (r + s h - RING)^2 = RADIUS^2
            (let* ((c (- r ring)) (a (+ 1 (* s s))) (b (* 2 (- (* s c) height))) (d (- (+ (* height height) (* c c)) (* radius radius)))
                   (square (- (* b b) (* 4 a d))))
              (cond ((< (abs square) (* 1d-9 radius radius)) (let ((h (/ (- b) 2 a))) (list (list h (+ r (* s h))))))
                    (t (loop for h in (%quadratic-roots a b d) collect (list h (+ r (* s h)))))))))
         (t (destructuring-bind ((h1 c1 r1) (h2 c2 r2)) (list (rest one) (rest other))
              (loop for (h c) in (%circles-meet h1 c1 r1 h2 c2 r2) collect (list h c)))))))

(defun %circles-meet (x1 y1 r1 x2 y2 r2)
  "The points where two circles of a plane meet; one where they touch."
  (let* ((dx (- x2 x1)) (dy (- y2 y1)) (d (sqrt (+ (* dx dx) (* dy dy)))))
    (unless (< d 1d-12)
      (let* ((a (/ (+ (* d d) (* r1 r1) (- (* r2 r2))) 2 d)) (square (- (* r1 r1) (* a a))) (x (+ x1 (* a (/ dx d)))) (y (+ y1 (* a (/ dy d)))))
        (cond ((< (abs square) (* 1d-7 r1)) (list (list x y)))
              ((plusp square)
               (let ((h (/ (sqrt square) d))) (list (list (- x (* h dy)) (+ y (* h dx))) (list (+ x (* h dy)) (- y (* h dx)))))))))))

(defun %ruled-in-plane (face plane)
  "The edges where the :RULED FACE meets the PLANE: each line of FACE goes through it at one place, or is in it."
  (let* ((ring (%ring-profile-p face)) (high (if ring +turn+ +half-turn+)) (way (sface-axis plane)) (scale (%profile-scale face)) (gap (* 1d-10 *solid-size*)) (found '()))
    (labels ((off (point) (%dot-product way (%v- point (sface-centre plane))))
             (offs (at) (multiple-value-bind (a a-way b) (%ruled-values face at) (declare (ignore a-way)) (values (off a) (off b))))
             (never-p (which) (loop for i to 64 always (< (abs (nth which (multiple-value-list (offs (* i 1/64 high))))) gap)))
             (roots (which)
               (loop for at in (%profile-roots face (lambda (at) (nth which (multiple-value-list (offs at)))) t)
                     collect (list (if (and ring (< (- high at) 1d-7)) (- at high) at) which)))
             (node (at)
               (multiple-value-bind (a a-way b b-way) (%ruled-values face at)
                 (let* ((low (off a)) (top (off b)) (between (- low top)) (v (/ low between)) (faster (/ (- (* low (%dot-product way b-way)) (* top (%dot-product way a-way))) (* between between))))
                   (values (%v+ a (%v* v (%v- b a))) (%v+ (%v+ (%v* (- 1 v) a-way) (%v* v b-way)) (%v* faster (%v- b a)))))))
             (curve (from to closed)
               (let* ((knots (loop for turn in (if ring (list 0 +turn+) '(0))
                                   append (loop for place across (scurve-places (sface-profile face)) for at = (+ turn (* scale place)) when (< (+ from 1d-9) at (- to 1d-9)) collect at)))
                      (places (remove-duplicates (append (list from) knots (list to)) :test (lambda (a b) (< (abs (- a b)) 1d-9)))))
                 (push (%curve-redge (%scurve-of-nodes (%nodes-along #'node places) :closed closed :carrier (list :meeting))) found)))
             (crossed-p (at) (multiple-value-bind (low top) (offs at) (minusp (* low top)))))
      ;; one of its curves is in the plane: an edge that is known
      (unless (or (never-p 0) (never-p 1))
        (let* ((roots (sort (append (roots 0) (roots 1)) #'< :key #'first))
               (stops (cond ((or (not ring) (and roots (not (%smooth-end-p (sface-profile face))))) (append (list (list 0.0d0 nil)) roots (list (list high nil))))
                            (roots (append roots (list (list (+ high (first (first roots))) (second (first roots)))))))))
          (cond (stops (loop for ((from one) (to other)) on stops while to
                             do (cond ((< 1d-7 (- to from)) (when (crossed-p (/ (+ from to) 2)) (curve from to nil)))
                                      ((and one other (/= one other))
                                       (multiple-value-bind (a a-way b) (%ruled-values face (/ (+ from to) 2)) (declare (ignore a-way)) (push (%line-redge a b) found))))))
                ((crossed-p 0.0d0) (curve 0.0d0 high t)))))
      found)))

(defun %profile-meets (face other)
  "Where the surface of FACE, which has a profile, meets that of OTHER, not the same one: straight lines, circles, the profile elsewhere,
or what is found by following it."
  (let* ((axis (sface-axis face)) (way (sface-axis other)) (curve (sface-profile face)) (along (abs (%dot-product axis way))) (plane (eq :plane (sface-kind other)))
         (parallel (< (%vlen (%cross-product axis way)) 1d-9)))
    (labels ((off (point) (%surface-distance other point))
             ;; beyond the ends of an open profile there is no surface
             (there-p (point) (or plane (< (%vlen (%v- point (%on-surface other point))) +region-gap+)))
             (places () (remove-if-not (lambda (place) (there-p (values (%profile-values face place)))) (%profile-roots face (lambda (point way) (declare (ignore way)) (off point)))))
             (curves (&rest curves) (if *follow-meetings* (mapcar #'%curve-redge curves) (error 'unknown-meeting))))
      (cond
        ((and (eq :ruled (sface-kind face)) plane) (if *follow-meetings* (%ruled-in-plane face other) (error 'unknown-meeting)))
        ((and (eq :lofted (sface-kind face)) plane) (if *follow-meetings* (funcall '%lofted-in-plane face other) (error 'unknown-meeting)))
        ((and (eq :swept (sface-kind face)) (if plane (< along 1d-9) (and parallel (or (eq :swept (sface-kind other)) (and (eq :cone (sface-kind other)) (< (abs (%cone-slope other)) 1d-12))))))
         (loop for place in (places) collect (%long-line (%near-size (values (%profile-values face place)) axis (sface-centre other)) axis)))
        ((and (eq :swept (sface-kind face)) plane)
         (let ((rise (%dot-product way axis)))
           (curves (%scurve-mapped curve (lambda (point) (%v- point (%v* (/ (off point) rise) axis))) (lambda (v) (%v- v (%v* (/ (%dot-product way v) rise) axis)))))))
        ((and (eq :turned (sface-kind face))
              (if plane parallel (and (or parallel (and (eq :round (sface-kind other)) (zerop (sface-ring other)))) (%circular-p other)
                                      (< (%vlen (%cross-product axis (%v- (sface-centre other) (sface-centre face)))) +region-gap+))))
         (loop for place in (places) for circle = (%place-circle face place 0.0d0 +turn+) when circle collect circle))
        ((and (eq :turned (sface-kind face)) plane (< along 1d-9) (< (abs (off (sface-centre face))) +region-gap+))
         ;; the profile itself, turned into the plane on both sides
         (let* ((flat (%vunit (%cross-product axis way))) (major (sface-major face)) (minor (%sface-across face)) (centre (sface-centre face)))
           (flet ((turned (sign)
                    (let* ((c (* sign (%dot-product flat major))) (s (* sign (%dot-product flat minor))) (x (%v+ (%v* c major) (%v* s minor))) (y (%v- (%v* c minor) (%v* s major))))
                      (flet ((vector-of (v) (%v+ (%v* (%dot-product v axis) axis) (%v+ (%v* (%dot-product v major) x) (%v* (%dot-product v minor) y)))))
                        (%scurve-mapped curve (lambda (point) (%v+ centre (vector-of (%v- point centre)))) #'vector-of)))))
             (curves (turned 1) (turned -1)))))
        (t (%traced-meetings face other))))))

(defun %surfaces-meet (one other)
  "The whole lines, circles and ellipses where the surfaces of ONE and OTHER, not the same one, meet; UNKNOWN-MEETING otherwise."
  (when (sface-profile one) (return-from %surfaces-meet (%profile-meets one other)))
  (when (sface-profile other) (return-from %surfaces-meet (%profile-meets other one)))
  (when (eq :plane (sface-kind other)) (rotatef one other))
  (let ((axis-1 (sface-axis one)) (axis-2 (sface-axis other)) (centre-1 (sface-centre one)) (centre-2 (sface-centre other)))
    (flet ((cylinder-p (face) (and (eq :cone (sface-kind face)) (< (abs (%cone-slope face)) 1d-12)))
           (sphere-p (face) (and (eq :round (sface-kind face)) (zerop (sface-ring face)))))
      (case (sface-kind one)
        (:plane
         (ecase (sface-kind other)
           (:plane (let ((way (%cross-product axis-1 axis-2)))
                     (unless (< (%vlen way) 1d-9)
                       (let* ((d1 (%dot-product axis-1 centre-1)) (d2 (%dot-product axis-2 centre-2)) (square (%dot-product way way)))
                         (list (%long-line (%near-size (%v* (/ square) (%v+ (%v* d1 (%cross-product axis-2 way)) (%v* d2 (%cross-product way axis-1)))) (%vunit way) centre-1)
                                           (%vunit way)))))))
           (:cone (%plane-meets-cone one other))
           (:round (%plane-meets-round one other))))
        (t
         ;; around one axis: circles
         (let* ((axis (cond ((and (sphere-p one) (sphere-p other))
                             (if (< (%vlen (%v- centre-2 centre-1)) +region-gap+) axis-1 (%vunit (%v- centre-2 centre-1))))
                            ((sphere-p one) axis-2)
                            (t axis-1)))
                (base (if (sphere-p one) (if (sphere-p other) centre-1 centre-2) centre-1))
                (first (%meridian one axis base)) (second (%meridian other axis base)))
           (cond
             ((and first second)
              (loop for (height radius) in (%meridians-meet first second) collect (%circle-of (%v+ base (%v* height axis)) axis radius)))
             ((and (cylinder-p one) (cylinder-p other) (%circular-p one) (%circular-p other))
              (let ((r1 (%vlen (sface-major one))) (r2 (%vlen (sface-major other))) (across (%cross-product axis-1 axis-2)))
                (cond
                  ((< (%vlen across) 1d-9)
                   (let* ((axes (%plane-axes axis-1)) (p (%world->plane axes centre-1)) (q (%world->plane axes centre-2)))
                     (loop for (x y) in (%circles-meet (first p) (second p) r1 (first q) (second q) r2)
                           collect (%long-line (%plane->world axes (list x y (third p))) axis-1))))
                  ((and (< (abs (- r1 r2)) +region-gap+) (< (abs (%dot-product (%vunit across) (%v- centre-2 centre-1))) +region-gap+))
                   ;; two ellipses, in the planes between the axes
                   (let* ((square (%dot-product across across))
                          (at (%v+ centre-1 (%v* (/ (%dot-product (%cross-product (%v- centre-2 centre-1) axis-2) across) square) axis-1))))
                     (loop for way in (list (%v+ axis-1 axis-2) (%v- axis-1 axis-2))
                           append (%plane-meets-cone (%plane-face at (%vunit way) '()) one))))
                  ;; past each other
                  ((< (+ r1 r2) (abs (%dot-product (%vunit across) (%v- centre-2 centre-1)))) '())
                  (t (%traced-meetings one other)))))
             (t (%traced-meetings one other)))))))))

(defun %near-size (point way to)
  "The point of the line through POINT along WAY that is nearest to TO."
  (%v+ point (%v* (%dot-product way (%v- to point)) way)))

(defun %face-box (face)
  "((LOW HIGH) ...) of FACE along the three axes."
  (let ((points (%sface-box-points face)))
    (loop for at below 3
          collect (list (reduce #'min points :key (lambda (p) (nth at p))) (reduce #'max points :key (lambda (p) (nth at p)))))))

(defun %apart-p (one other)
  "Whether the boxes of the faces ONE and OTHER are apart."
  (loop for (low high) in (%face-box one) for (down up) in (%face-box other) thereis (or (< (+ high 1d-6) down) (< (+ up 1d-6) low))))

(defun %really-apart-p (one other)
  "Whether the surfaces of ONE and OTHER surely do not meet where both faces are: ONE, not a plane, is cut into ever smaller parts,
and a part goes when it is farther from the other surface, or from one of the boxes, than it is large. They may touch at their edges."
  (let* ((boxes (list (%face-box one) (%face-box other))) (kind (sface-kind one)) (cone (eq :cone kind)) (budget 20000)
         (around (if (and (sface-profile one) (not (%ring-profile-p one))) +half-turn+ +turn+))
         ;; how fast its profile goes, and how long its lines are
         (fastest (if (sface-profile one)
                      (loop for i to 64 for place = (* i 1/64 around)
                            maximize (max (%vlen (nth-value 1 (%profile-values one place))) (if (eq :ruled kind) (%vlen (nth-value 3 (%ruled-values one place))) 0)))
                      0))
         (lofted (when (eq :lofted kind) (multiple-value-list (funcall '%lofted-speeds one))))
         (lines (if (eq :ruled kind) (loop for i to 64 maximize (%vlen (nth-value 2 (%face-point one (* i 1/64 around) 0.0d0)))) 1))
         (heights (when (or cone (member kind '(:swept :ruled :lofted)))
                    (loop for loop in (sface-loops one) append (loop for edge in loop append (mapcar (lambda (point) (nth-value 1 (%face-place one point))) (%redge-box-points edge))))))
         (low (cond (heights (reduce #'min heights)) ((eq kind :turned) 0.0d0) (t (/ +turn+ -2))))
         (high (cond (heights (reduce #'max heights)) ((eq kind :turned) around) (t (/ +turn+ 2))))
         (from (if (member kind '(:swept :ruled :lofted)) 0.0d0 (/ +turn+ -2))) (to (if (member kind '(:swept :ruled :lofted)) around (/ +turn+ 2)))
         ;; how fast a point goes along the two coordinates at most
         (along-u (case kind
                    (:cone (* (%vlen (sface-major one)) (max 1 (sface-ratio one)) (loop for v in (list low high) maximize (abs (+ 1 (* v (%cone-slope one)))))))
                    (:lofted (first lofted))
                    ((:swept :ruled) (* 1.1d0 fastest))
                    (:turned (loop for point across (scurve-points (sface-profile one)) maximize (* 1.1d0 (abs (%dot-product (sface-major one) (%v- point (sface-centre one)))))))
                    (t (+ (sface-ring one) (abs (sface-radius one))))))
         (along-v (case kind
                    (:cone (+ 1 (abs (* (%cone-slope one) (%vlen (sface-major one))))))
                    (:lofted (second lofted))
                    ((:swept :ruled) lines)
                    (:turned (* 1.1d0 fastest))
                    (t (abs (sface-radius one))))))
    (labels ((far-p (point reach)
               (or (< reach (abs (%surface-distance other point)))
                   (loop for box in boxes thereis (loop for x in point for (a b) in box thereis (or (< (+ x reach) a) (< (+ b reach) x))))))
             (at-edges-p (point)
               ;; they touch where both end, as a rounded edge does at the next side: the edges are known; a curve that goes on from
               ;; there comes to places that are not near them
               (loop for face in (list one other)
                     always (let ((distance (nth-value 1 (%in-face-p face (%on-surface face point))))) (and distance (< distance (* 1d-2 *solid-size*))))))
             (free-p (u v du dv)
               (let ((reach (+ (* du along-u) (* dv along-v))))
                 (cond ((far-p (values (%face-point one u v)) reach) t)
                       ((minusp (decf budget)) nil)
                       ((< reach (* 1d-4 *solid-size*)) (at-edges-p (values (%face-point one u v))))
                       ((> (* du along-u) (* dv along-v))
                        (let ((du (/ du 2))) (and (free-p (- u du) v du dv) (free-p (+ u du) v du dv))))
                       (t (let ((dv (/ dv 2))) (and (free-p u (- v dv) du dv) (free-p u (+ v dv) du dv))))))))
      (free-p (/ (+ from to) 2) (/ (+ low high) 2) (/ (- to from) 2) (/ (- high low) 2)))))

;;; --- where two edges meet -----------------------------------------------------------------------------------------

(defun %redges-cross (a b)
  "The points of space where the edges A and B meet, and the ends of those that lie on each other."
  (when (or (redge-curve a) (redge-curve b))
    (return-from %redges-cross
      (append (loop for end in (list (redge-from a) (redge-to a)) when (%place-on-redge b end) collect end)
              (loop for end in (list (redge-from b) (redge-to b)) when (%place-on-redge a end) collect end)
              (if (redge-curve a) (%bows-cross a b) (%bows-cross b a)))))
  (let ((ends (append (loop for end in (list (redge-from a) (redge-to a)) when (%place-on-redge b end) collect end)
                      (loop for end in (list (redge-from b) (redge-to b)) when (%place-on-redge a end) collect end))))
    (flet ((line-in-plane (line conic)
             ;; where a line goes through the plane of an ellipse
             (let* ((way (%redge-way line 0)) (rise (%dot-product way (redge-axis conic)))
                    (up (%dot-product (redge-axis conic) (%v- (redge-centre conic) (redge-from line)))))
               (if (< (abs rise) (* 1d-9 (%vlen way)))
                   (when (< (abs up) +region-gap+) :in)
                   (list (%v+ (redge-from line) (%v* (/ up rise) way))))))
           (on-both (points) (remove-if-not (lambda (point) (and (%place-on-redge a point) (%place-on-redge b point))) points))
           (in-plane (axis at)
             (let* ((axes (%plane-axes axis)) (height (third (%world->plane axes at))))
               (flet ((flat (edge) (%mapped-redge edge (lambda (point) (%v- (%world->plane axes point) (list 0 0 height))) (lambda (vector) (%world->plane axes vector)))))
                 (mapcar (lambda (point) (%plane->world axes (%v+ (%3d point) (list 0 0 height)))) (%redges-meet (flat a) (flat b)))))))
      (append
       ends
       (cond
         ((and (null (redge-centre a)) (null (redge-centre b)))
          (let* ((p (%redge-way a 0)) (q (%redge-way b 0)) (across (%cross-product p q)) (square (%dot-product across across)))
            (unless (< square (* 1d-18 (%dot-product p p) (%dot-product q q)))
              (on-both (list (%v+ (redge-from a) (%v* (/ (%dot-product (%cross-product (%v- (redge-from b) (redge-from a)) q) across) square) p)))))))
         ((and (redge-centre a) (redge-centre b))
          (let ((across (%cross-product (redge-axis a) (redge-axis b))))
            (if (< (%vlen across) 1d-9)
                (when (< (abs (%dot-product (redge-axis a) (%v- (redge-centre b) (redge-centre a)))) +region-gap+)
                  (in-plane (redge-axis a) (redge-centre a)))
                ;; on the line that their planes have
                (let* ((way (%vunit across)) (d1 (%dot-product (redge-axis a) (redge-centre a))) (d2 (%dot-product (redge-axis b) (redge-centre b)))
                       (point (%near-size (%v* (/ (%dot-product across across)) (%v+ (%v* d1 (%cross-product (redge-axis b) across)) (%v* d2 (%cross-product across (redge-axis a)))))
                                          way (redge-centre a)))
                       (major (redge-major a)) (minor (%redge-minor a)) (out (%v- point (redge-centre a)))
                       (m (/ (%dot-product out major) (%dot-product major major))) (n (/ (%dot-product out minor) (%dot-product minor minor)))
                       (dm (/ (%dot-product way major) (%dot-product major major))) (dn (/ (%dot-product way minor) (%dot-product minor minor)))
                       (qa (+ (* dm dm) (* dn dn))) (qb (* 2 (+ (* m dm) (* n dn)))) (qc (- (+ (* m m) (* n n)) 1)) (middle (/ (- qb) 2 qa)))
                  (on-both (mapcar (lambda (at) (%v+ point (%v* at way)))
                                   (if (< (abs (- (* qb qb) (* 4 qa qc))) (* 1d-9 qa)) (list middle) (%quadratic-roots qa qb qc))))))))
         (t (multiple-value-bind (line conic) (if (redge-centre a) (values b a) (values a b))
              (let ((points (line-in-plane line conic)))
                (if (eq :in points) (in-plane (redge-axis conic) (redge-centre conic)) (on-both points))))))))))

;;; --- the pieces and the faces -------------------------------------------------------------------------------------

(defun %distinct-pieces (pieces)
  "PIECES without those that go where another one does, one way or the other."
  (let ((kept '()))
    (dolist (piece pieces (nreverse kept))
      (let ((middle (%redge-at piece 1/2)))
        (unless (find-if (lambda (other)
                           (and (< (%vlen (%v- middle (%redge-at other 1/2))) (* 10 +region-gap+))
                                (flet ((ends (p q) (and (< (%vlen (%v- p (redge-from piece))) (* 10 +region-gap+)) (< (%vlen (%v- q (redge-to piece))) (* 10 +region-gap+)))))
                                  (or (ends (redge-from other) (redge-to other)) (ends (redge-to other) (redge-from other))
                                      (and (%whole-redge-p piece) (%whole-redge-p other))))
                                (%place-on-redge other (%redge-at piece 1/3))))
                         kept)
          (push piece kept))))))

(defun %chained-on-surface (pieces normal)
  "The loops that PIECES make on a surface, the material at their left; NORMAL as in %IN-LOOPS-P."
  (let ((left (copy-list pieces)) (loops '()))
    (flet ((near (p q) (< (%vlen (%v- p q)) (* 100 +region-gap+))))
      (loop while left
            do (let* ((first (pop left)) (chain (list first)))
                 (loop
                   (let ((end (redge-to (first chain))))
                     (when (near end (redge-from first)) (push (nreverse chain) loops) (return))
                     (let* ((next nil) (least nil) (up (funcall normal end))
                         (length (* 1d-3 (reduce #'min (mapcar #'%redge-length (cons (first chain) (remove-if-not (lambda (piece) (near end (redge-from piece))) left))))))
                         (back (%coming-from (first chain) length)))
                       (dolist (piece left)
                         (when (near end (redge-from piece))
                           ;; the first one from the way back, turning to the right
                           (let ((angle (- +turn+ (%turned-by back (%leaving piece length) up))))
                             ;; the way back itself comes last
                             (when (< angle 1d-9) (setf angle +turn+))
                             (when (or (null least) (< angle least)) (setf next piece least angle)))))
                       (unless next (return-from %chained-on-surface nil))
                       (setf left (remove next left :test #'eq))
                       (push next chain)))))))
    (nreverse loops)))

(defun %faces-on-surface (surface loops)
  "The faces that LOOPS go around on SURFACE: those with a way between them that crosses none belong together."
  (let ((groups (mapcar #'list loops)) (starts '()) (plane (eq :plane (sface-kind surface))))
    (labels ((normal (place) (%surface-normal surface place))
             (group-of (loop) (find-if (lambda (group) (member loop group :test #'eq)) groups))
             (together (a b)
               (let ((one (group-of a)) (two (group-of b)))
                 (unless (eq one two) (setf groups (cons (append one two) (remove one (remove two groups :test #'eq) :test #'eq))))))
             (start (loop)
               (let* ((edge (first loop)) (place (%redge-at edge 1/2)) (left (%vunit (%cross-product (normal place) (%redge-way edge 1/2)))))
                 (loop for step = (/ (%redge-length edge) 16) then (/ step 4) repeat 8
                       for point = (%on-surface surface (%v+ place (%v* step left)))
                       when (multiple-value-bind (inside distance near) (%in-loops-p loops point #'normal) (declare (ignore distance)) (and inside (eq near loop)))
                         do (return point)
                       finally (return point)))))
      (when (rest loops)
        (setf starts (mapcar #'start loops))
        (loop for (from . others) on starts
              do (dolist (to others)
                   (multiple-value-bind (u0 v0) (unless plane (%face-place surface from))
                     (multiple-value-bind (u1 v1) (unless plane (%face-place surface to))
                       (unless plane
                         (setf u1 (%past u1 (- u0 +half-turn+)))
                         (when (%ring-face-p surface) (setf v1 (%past v1 (- v0 +half-turn+)))))
                       ;; the shorter way first, and where it leads across a gap the other ways round
                       (loop for (du dv) in (cond (plane '((0 0)))
                                                  ((%ring-face-p surface) '((0 0) (1 0) (0 1) (1 1)))
                                                  ((and (member (sface-kind surface) '(:swept :ruled :lofted)) (not (%ring-profile-p surface))) '((0 0)))
                                                  (t '((0 0) (1 0))))
                             until (every (lambda (loop) (eq (group-of loop) (group-of (first loops)))) loops)
                             do (let ((u1 (if (zerop du) u1 (if (< u0 u1) (- u1 +turn+) (+ u1 +turn+)))) (v1 (if (zerop dv) v1 (if (< v0 v1) (- v1 +turn+) (+ v1 +turn+)))))
                       (flet ((at (part) (if plane (%v+ from (%v* part (%v- to from)))
                                             (values (%face-point surface (+ u0 (* part (- u1 u0))) (+ v0 (* part (- v1 v0))))))))
                         ;; as far at a time as no edge can be reached; at an edge the way is cut
                         (let ((last nil) (part 0.0d0)
                               (speed (* 72 (loop for i below 64 maximize (%vlen (%v- (at (/ (1+ i) 64.0d0)) (at (/ i 64.0d0))))))))
                           (loop
                             (multiple-value-bind (inside distance near) (%in-loops-p loops (at part) #'normal)
                               (cond ((or (not inside) (< (* 0.9d0 distance) (* 1d-5 speed))) (setf last nil))
                                     (t (when (and last (not (eq last near))) (together last near)) (setf last near)))
                               (when (>= part 1) (return))
                               (setf part (min 1.0d0 (+ part (max 1d-5 (/ (* 0.9d0 distance) (max speed 1d-300)))))))))))))))))
      (loop for group in groups
            collect (let ((face (copy-solid-face surface)) (apex (%cone-apex surface)))
                      (setf (sface-loops face)
                            ;; the holes first, as in what was there
                            (append (remove-if-not (lambda (loop) (member loop group :test #'eq)) loops)
                                    (when (and apex (%in-loops-p group (%v+ apex (%v* (* -1d-6 *solid-size* (signum (%cone-slope surface))) (%v* -1 (sface-axis surface)))) #'normal))
                                      (list (list (%line-redge apex apex))))))
                      face)))))

(defun %cone-apex (surface)
  (when (and (eq :cone (sface-kind surface)) (< 1d-12 (abs (%cone-slope surface))))
    (%v- (sface-centre surface) (%v* (/ (%cone-slope surface)) (sface-axis surface)))))

(defun %first-in-order (points)
  "The one of POINTS with the largest coordinates, X before Y before Z."
  (first (sort (copy-list points)
               (lambda (a b) (loop for x in a for y in b do (cond ((< (+ y 1d-6) x) (return t)) ((< (+ x 1d-6) y) (return nil))))))))

(defun %whole-from-its-place (edge)
  "The whole circle or ellipse EDGE from a point on that depends on where it is alone: the faces on its two sides have the same."
  (when (redge-curve edge)
    ;; a spline goes on starting where it does, as one with a corner there must
    (when (or (scurve-form (redge-curve edge)) (not (%smooth-end-p (redge-curve edge)))) (return-from %whole-from-its-place edge))
    (let* ((curve (redge-curve edge)) (points (butlast (coerce (scurve-points curve) 'list))))
      (return-from %whole-from-its-place (%curve-redge (%scurve-from-node curve (position (%first-in-order points) points :test #'eq))))))
  (let* ((minor (%redge-minor edge)) (major (redge-major edge))
         (point (%v+ (redge-centre edge)
                     (if (< (abs (- 1 (redge-ratio edge))) 1d-9)
                         (let ((u (%v* (%vlen major) (%plane-u (redge-axis edge))))) (%first-in-order (list u (%v* -1 u))))
                         (%first-in-order (list major (%v* -1 major))))))
         (out (%v- point (redge-centre edge)))
         (angle (atan (/ (%dot-product out minor) (%dot-product minor minor)) (/ (%dot-product out major) (%dot-product major major)))))
    (%conic-redge (redge-centre edge) major (redge-ratio edge) (redge-axis edge) angle +turn+)))

(defun %joined-everywhere (faces)
  "FACES with two edges that go on with each other made one where no third edge ends."
  (let ((corners '()))
    (flet ((corner (point) (or (find-if (lambda (corner) (< (%vlen (%v- (first corner) point)) (* 100 +region-gap+))) corners)
                               (first (push (list point 0) corners)))))
      (dolist (face faces)
        (dolist (loop (sface-loops face))
          (unless (%point-loop-p loop)
            (dolist (edge loop) (incf (second (corner (redge-from edge)))) (incf (second (corner (redge-to edge))))))))
      (flet ((through-p (point) (= 4 (second (corner point)))))
        (dolist (face faces faces)
          (setf (sface-loops face)
                (loop for loop in (sface-loops face)
                      collect (let ((edges '()))
                                (dolist (edge loop)
                                  (let ((joined (and edges (through-p (redge-from edge)) (%joined-redges (first edges) edge))))
                                    (if joined (setf (first edges) joined) (push edge edges))))
                                (setf edges (nreverse edges))
                                (loop while (rest edges)
                                      do (let ((joined (and (through-p (redge-from (first edges))) (%joined-redges (first (last edges)) (first edges)))))
                                           (if joined (setf edges (cons joined (butlast (rest edges)))) (return))))
                                (when (and (null (rest edges)) (%whole-redge-p (first edges)) (through-p (redge-from (first edges))))
                                  (setf edges (list (%whole-from-its-place (first edges)))))
                                edges))))))))

(defun %closed-faces-p (faces)
  "Whether each edge of FACES has one that goes the other way."
  (let ((edges (loop for face in faces append (loop for loop in (sface-loops face) unless (%point-loop-p loop) append loop))) (gap (* 100 +region-gap+)))
    (flet ((near (p q) (< (%vlen (%v- p q)) gap)))
      (loop while edges
            always (let* ((edge (pop edges)) (middle (%redge-at edge 1/2))
                          (other (find-if (lambda (other) (and (near (redge-from edge) (redge-to other)) (near (redge-to edge) (redge-from other)) (near middle (%redge-at other 1/2)))) edges)))
                     (when other (setf edges (remove other edges :test #'eq :count 1)) t))))))

(defun %combined-solids (one other operation)
  "The faces of the solids ONE and OTHER, lists of faces, together by OPERATION, :UNION, :INTERSECT or :SUBTRACT; (values NIL T) when
nothing is left, NIL when it cannot be told."
  (let* ((points (mapcan #'%sface-box-points (append one other)))
         (middle (loop for at below 3 collect (/ (+ (reduce #'min points :key (lambda (p) (nth at p))) (reduce #'max points :key (lambda (p) (nth at p)))) 2)))
         (*solid-size* (loop for point in points maximize (%vlen (%v- point middle)))) (*follow-meetings* t)
         (one (funcall '%with-exact-curves one)) (other (funcall '%with-exact-curves other)) (all (append one other))
         (surfaces '()) (curves '()) (uses '()) (made '()) (bent (some (lambda (face) (eq :lofted (sface-kind face))) all)))
    (flet ((state (point)
             (let ((in-one (%in-solid-p one point)) (in-other (%in-solid-p other point)))
               (ecase operation (:union (or in-one in-other)) (:intersect (and in-one in-other)) (:subtract (and in-one (not in-other)))))))
      (dolist (face all)
        (let ((known (find-if (lambda (group) (%same-surface-p (first group) face)) surfaces))) (if known (push face (rest known)) (push (list face face) surfaces))))
      ;; the curves: the edges, and where the surfaces of the two meet
      (dolist (face all) (dolist (loop (sface-loops face)) (unless (%point-loop-p loop) (dolist (edge loop) (push edge curves)))))
      (setf curves (%distinct-pieces curves))
      (dolist (a one)
        (dolist (b other)
          (unless (or *parts-only-touch* (%same-surface-p a b) (%apart-p a b))
            (setf curves (append (handler-case (%surfaces-meet a b)
                                   (unknown-meeting () (if (if (eq :plane (sface-kind a)) (%really-apart-p b a) (%really-apart-p a b)) '() (error 'unknown-meeting))))
                                 curves)))))
      (setf curves (%distinct-pieces curves))
      ;; cut
      (let* ((*corners* (when (some #'redge-curve curves) (%corners-of curves)))
             (pieces (%distinct-pieces
                     (loop for curve in curves
                           append (%redge-pieces curve (funcall '%where-crossed curve (remove curve curves :test #'eq)))))))
        (loop for (surface . faces) in surfaces
              do (let* ((here (remove-if-not (lambda (piece) (loop for part in '(0.0d0 0.29d0 0.5d0 0.83d0) always (< (abs (%surface-distance surface (%redge-at piece part))) 1d-6)))
                                             pieces))
                        (kept (list '() '()))
                        ;; a lofted one that no face goes on with beyond its ends
                        (between (and (eq :lofted (sface-kind surface)) (every (lambda (face) (funcall '%between-its-ends-p face)) faces))))
                   (flet ((side (piece sign &optional (nearer 1))
                            ;; 1 when the solid is under the surface at that side of PIECE, -1 when it is above it, 0 when both or neither
                            (let* ((place (%redge-at piece 0.47d0)) (up (%surface-normal surface place)) (left (%vunit (%cross-product up (%redge-way piece 0.47d0))))
                                   (free (loop for other in here unless (eq other piece) minimize (nth-value 1 (%nearest-part other place))))
                                   (step (min (* 1d-2 *solid-size*) (/ (%redge-length piece) 20) (if (plusp free) (/ free 3) 1d99)))
                                   ;; beside a line where another surface touches this one the gap grows with the square
                                   (rise (/ (* step step) 100 nearer *solid-size*))
                                   (beside (%v+ place (%v* (* sign step) left))) (point (%on-surface surface beside)) (up (%surface-normal surface point))
                                   (above (state (%v+ point (%v* rise up)))) (below (state (%v- point (%v* rise up)))))
                              ;; so near to a bent surface may be too near to tell
                              (when (and (eq above below) (eq :lofted (sface-kind surface)))
                                (setf above (state (%v+ point (%v* (* 10 rise) up))) below (state (%v- point (%v* (* 10 rise) up)))))
                              (cond ((and (sface-profile surface) (not (%ring-profile-p surface)) (< (/ step 2) (%vlen (%v- point beside))))
                                     ;; beyond the end of its profile, where another surface may go on
                                     0)
                                    ((and between (not (< -1d-7 (nth-value 1 (funcall '%lofted-place surface point)) (+ 1 1d-7)))) 0)
                                    ((eq above below) 0) (below 1) (t -1)))))
                     (dolist (piece here)
                       (let ((left (side piece 1)) (right (side piece -1)))
                         ;; the side of a body that goes on beyond PIECE as good as along SURFACE: it is told apart from it nearer to that
                         (when (and bent (= left right) (/= 0 left)) (setf left (side piece 1 100) right (side piece -1 100)))
                         (unless (= left right)
                           (flet ((keep (which edge) (push edge (nth which kept)) (push edge uses)))
                             (case left (1 (keep 0 piece)) (-1 (keep 1 (%reversed-redge piece))))
                             (case right (1 (keep 0 (%reversed-redge piece))) (-1 (keep 1 piece))))))))
                   (loop for pieces in kept for own in (list (let ((face (copy-solid-face surface))) (setf (sface-loops face) '()) face) (%other-side surface))
                         do (when pieces
                              (let ((loops (%chained-on-surface pieces (lambda (place) (%surface-normal own place)))))
                                (unless loops (return-from %combined-solids nil))
                                (setf made (append (%faces-on-surface own loops) made)))))
                   ;; a whole sphere or torus that nothing cuts
                   (when (and (eq :round (sface-kind surface)) (every #'null kept) (some (lambda (face) (null (sface-loops face))) faces))
                     (let* ((point (%face-point surface 0.3d0 0.2d0)) (up (%surface-normal surface point)) (step (* 1d-5 *solid-size*))
                            (above (state (%v+ point (%v* step up)))) (below (state (%v- point (%v* step up)))))
                       (unless (eq above below)
                         (push (if below (let ((face (copy-solid-face surface))) (setf (sface-loops face) '()) face) (%other-side surface)) made)))))))
      ;; each edge goes between two faces
      (cond ((null made) (values nil t))
            ;; a check on what comes before
            ((loop for edge in uses always (evenp (count-if (lambda (other) (and (< (%vlen (%v- (%redge-at edge 1/2) (%redge-at other 1/2))) (* 100 +region-gap+))
                                                                                  (%place-on-redge other (%redge-at edge 1/3)))) uses)))
             (let ((faces (%joined-everywhere (nreverse made))))
               ;; in the order of the sides they come from
               (and (%closed-faces-p faces)
                    (stable-sort faces #'< :key (lambda (face) (or (position-if (lambda (old) (%same-surface-p old face)) all) (length all)))))))
            (t nil)))))

;;; --- lumps and shells ---------------------------------------------------------------------------------------------

(defun %shells-of-faces (faces)
  "FACES in groups that hang together at edges, each in the order of FACES."
  (let ((groups '()) (known '()))
    (flet ((joined (a b) (unless (eq a b)
                           (setf (rest a) (append (rest a) (rest b)) groups (remove b groups :test #'eq))
                           (dolist (entry known) (when (eq (second entry) b) (setf (second entry) a))))))
      (dolist (face faces)
        (let ((group (list :group face)))
          (push group groups)
          (dolist (loop (sface-loops face))
            (unless (%point-loop-p loop)
              (dolist (edge loop)
                (let* ((middle (%redge-at edge 1/2)) (other (find-if (lambda (entry) (< (%vlen (%v- (first entry) middle)) (* 10 +region-gap+))) known)))
                  (cond (other (let ((old (second other))) (joined old group) (setf group old)))
                        (t (push (list middle group) known))))))))))
    (sort (mapcar (lambda (group) (remove-if-not (lambda (face) (member face (rest group) :test #'eq)) faces)) groups)
          #'< :key (lambda (part) (position (first part) faces)))))

(defun %lumps-of-faces (faces)
  "((SHELL VOID ...) ...): FACES as lumps, each a list of lists of faces."
  (let ((shells (%shells-of-faces faces)))
    (if (null (rest shells))
        (list shells)
        (let* ((*solid-size* (reduce #'max (mapcar #'%vlen (mapcan #'%sface-box-points (copy-list faces))))) (outer '()) (voids '()))
          (dolist (shell shells)
            (let ((volume (snumbers-volume (%numbers-of-solid shell)))) (if (minusp volume) (push shell voids) (push (list volume shell) outer))))
          (setf outer (nreverse outer))
          (dolist (void voids)
            (let* ((face (first void)) (edge (first (first (remove-if #'%point-loop-p (sface-loops face))))) (point (if edge (%redge-at edge 0.37d0) (%face-point face 0.3d0 0.2d0)))
                   (around (sort (remove-if-not (lambda (entry) (%in-solid-p (second entry) point)) outer) #'< :key #'first)) (owner (or (first around) (first outer))))
              (when owner (setf (cddr owner) (append (cddr owner) (list void))))))
          (mapcar #'rest outer)))))

;;; --- with a plane -------------------------------------------------------------------------------------------------

(defun %beyond-plane (origin normal faces)
  "The faces of a box on the side of NORMAL of the plane through ORIGIN that goes past the solid of FACES."
  (let* ((points (mapcan #'%sface-box-points (copy-list faces))) (box (%box-of-points points)) (middle (%v* 1/2 (%v+ (first box) (second box))))
         (radius (+ (* 0.55d0 (%vlen (%v- (second box) (first box)))) 1d-3)) (up (%dot-product normal (%v- middle origin)))
         (foot (%v- middle (%v* up normal))) (x (%plane-u normal)) (y (%cross-product normal x)) (height (max (+ radius up) radius)))
    (flet ((corner (a b h) (%v+ foot (%v+ (%v* (* a radius) x) (%v+ (%v* (* b radius) y) (%v* h normal))))))
      (flet ((polygon (h) (list (corner -1 -1 h) (corner 1 -1 h) (corner 1 1 h) (corner -1 1 h))))
        (%between-polygons (polygon 0) (polygon height))))))

(defun %solid-beside-plane (faces origin normal)
  "What the solid of FACES has on the side of NORMAL of the plane through ORIGIN, as %COMBINED-SOLIDS."
  (%combined-solids faces (%beyond-plane origin normal faces) :intersect))

(defun %solid-section (faces origin normal)
  "The faces of the region that the solid of FACES has in the plane through ORIGIN; (values NIL T) when there is nothing."
  (multiple-value-bind (part none) (%solid-beside-plane faces origin normal)
    (if (null part)
        (values nil none)
        (let ((cut (loop for face in part
                         when (and (eq :plane (sface-kind face)) (< (%vlen (%v+ (sface-axis face) normal)) 1d-6)
                                   (< (abs (%dot-product normal (%v- (sface-centre face) origin))) (* 10 +region-gap+)))
                           collect (make-region-face :normal normal :loops (mapcar #'%reversed-loop (sface-loops face))))))
          (values cut (null cut))))))
