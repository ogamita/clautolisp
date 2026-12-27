;;;; solid-edges.lisp -- solids with edges rounded or cut off, and with some of their sides on other surfaces.
;;;;
;;;; An edge is rounded by a body along it: what is between the two sides and the arc that touches both, less for an edge that
;;;; stands out, together for one that goes in. A side that goes elsewhere takes its neighbours along: they stay on their
;;;; surfaces, and edges and corners are where the surfaces meet then.

(in-package #:clautolisp.cador)

(define-condition no-such-edge (error) ((why :initarg :why :reader no-such-edge-why))
  (:documentation "An edge cannot be rounded, or a side cannot go where it should: WHY says it."))

(defun %no-edge (why) (error 'no-such-edge :why why))

(defun %near-points-p (p q) (< (%vlen (%v- p q)) (* 100 +region-gap+)))

(defun %extent-of (faces)
  (let ((box (%box-of-points (mapcan #'%sface-box-points (copy-list faces))))) (%vlen (%v- (second box) (first box)))))

;;; --- the edges of a solid -----------------------------------------------------------------------------------------

(defstruct (solid-edge (:conc-name sedge-))
  "EDGE goes as in a loop of the side ONE, and the other way in one of the side TWO."
  edge one two)

(defun %edges-of-solid (faces)
  "The edges between the sides FACES."
  (let ((uses '()) (made '()))
    (dolist (face faces (nreverse made))
      (dolist (loop (sface-loops face))
        (unless (%point-loop-p loop)
          (dolist (edge loop)
            (let* ((middle (%redge-at edge 1/2))
                   (other (find-if (lambda (use)
                                     (and (%near-points-p middle (%redge-at (first use) 1/2))
                                          (%near-points-p (redge-from edge) (redge-to (first use)))
                                                      (%near-points-p (redge-to edge) (redge-from (first use)))))
                                   uses)))
              (cond (other (setf uses (remove other uses :test #'eq))
                           (push (make-solid-edge :edge (first other) :one (second other) :two face) made))
                    (t (push (list edge face) uses))))))))))

(defun %sedge-ways (sedge &optional (part 0))
  "(values POINT ALONG INTO-ONE INTO-TWO RISE) at PART of the way of SEDGE: the ways along the edge and from it into its two sides,
square to it; RISE is over 0 when the edge goes in, under 0 when it stands out, and 0 when the sides go on smoothly."
  (let* ((edge (sedge-edge sedge)) (point (%redge-at edge part)) (along (%redge-direction edge part))
         (up (%surface-normal (sedge-one sedge) point)) (other (%surface-normal (sedge-two sedge) point))
         (one (%cross-product up along)) (two (%cross-product along other)))
    (values point along one two (%dot-product one other))))

(defun %smooth-edge-p (sedge) (< (abs (nth-value 4 (%sedge-ways sedge 0.37d0))) 1d-6))

(defun %edges-with-chains (chosen edges)
  "CHOSEN and those of EDGES that go on with them smoothly."
  (let ((all (copy-list chosen)))
    (flet ((ends (sedge) (let ((edge (sedge-edge sedge)))
                           (list (cons (redge-from edge) (%v* -1 (%redge-direction edge 0)))
                                 (cons (redge-to edge) (%redge-direction edge 1))))))
      (loop for sedge = (find-if (lambda (sedge)
                                   (and (not (member sedge all :test #'eq)) (not (%whole-redge-p (sedge-edge sedge)))
                                        (not (%smooth-edge-p sedge))
                                        (some (lambda (known)
                                                (loop for (at . way) in (ends known)
                                                        thereis (loop for (point . back) in (ends sedge)
                                                                        thereis (and (%near-points-p at point)
                                                                                     (< (%vlen (%v+ way back)) 1d-6)))))
                                              all)))
                                 edges)
            while sedge do (setf all (append all (list sedge)))))
    all))

;;; --- the body along an edge ---------------------------------------------------------------------------------------

(defun %side-across-edge (face sedge point into)
  "What the surface of FACE is across the edge SEDGE at POINT: (:LINE POINT NORMAL) or (:CIRCLE CENTRE RADIUS), RADIUS under 0 around
a hole; INTO is the way from the edge into FACE."
  (declare (ignore into))
  (let* ((edge (sedge-edge sedge)) (normal (%surface-normal face point)) (line (list :line point normal)))
    (flet ((circle (centre radius) (list :circle centre radius)))
      (if (redge-centre edge)
          (let ((axis (redge-axis edge)) (centre (redge-centre edge)))
            (unless (< (abs (- 1 (redge-ratio edge))) 1d-9) (%no-edge :ellipse))
            (flet ((off (p) (%vlen (%cross-product axis (%v- p centre))))
                   (along-p () (< (%vlen (%cross-product axis (sface-axis face))) 1d-9)))
              (ecase (sface-kind face)
                (:plane (if (along-p) line (%no-edge :leaning)))
                (:cone (if (and (along-p) (%circular-p face) (< (off (sface-centre face)) +region-gap+)) line (%no-edge :leaning)))
                (:round (let* ((away (%vunit (%v- point centre))))
                          (cond ((< +region-gap+ (off (sface-centre face))) (%no-edge :leaning))
                                ((zerop (sface-ring face)) (circle (sface-centre face) (sface-radius face)))
                                ((along-p) (circle (%v+ (sface-centre face) (%v* (sface-ring face) away)) (sface-radius face)))
                                (t (%no-edge :leaning))))))))
          (let ((along (%redge-direction edge 0)))
            (ecase (sface-kind face)
              (:plane line)
              (:cone (cond ((not (and (< (%vlen (%cross-product along (sface-axis face))) 1d-9) (%circular-p face)
                                      (< (abs (%cone-slope face)) 1d-12)))
                            (%no-edge :leaning))
                           (t (let ((centre (sface-centre face)))
                                (circle (%v+ centre (%v* (%dot-product along (%v- point centre)) along))
                                        (* (if (minusp (sface-cosine face)) -1 1) (%vlen (sface-major face))))))))
              (:round (%no-edge :leaning))))))))

(defun %ball-between (one other along point rise)
  "The point nearest to POINT that is RISE above both sides ONE and OTHER, as of %SIDE-ACROSS-EDGE, in the plane square to ALONG."
  (let ((axes (%plane-axes along)))
    (flet ((flat (p) (let ((q (%world->plane axes (%v- p point)))) (list (first q) (second q))))
           (dot (a b) (+ (* (first a) (first b)) (* (second a) (second b)))))
      (labels ((place (side)
                 ;; where the points RISE above SIDE are
                 (destructuring-bind (kind at size) side
                   (ecase kind
                     (:line (let ((normal (let ((n (%world->plane axes size))) (list (first n) (second n)))))
                              (list :line normal (+ rise (dot normal (flat at))))))
                     (:circle (let ((radius (if (minusp size) (- (- size) rise) (+ size rise))))
                                (when (<= radius 1d-9) (%no-edge :size)) (list :circle (flat at) radius))))))
               (meet (a b)
                 (cond ((and (eq :line (first a)) (eq :line (first b)))
                        (destructuring-bind (((a1 a2) d) ((b1 b2) e)) (list (rest a) (rest b))
                          (let ((det (- (* a1 b2) (* a2 b1))))
                            (unless (< (abs det) 1d-9) (list (list (/ (- (* d b2) (* e a2)) det) (/ (- (* a1 e) (* b1 d)) det)))))))
                       ((eq :line (first b)) (meet b a))
                       ((eq :line (first a))
                        (destructuring-bind ((normal d) (centre radius)) (list (rest a) (rest b))
                          (let* ((up (- d (dot normal centre))) (square (- (* radius radius) (* up up))))
                            (unless (minusp square)
                              (loop for sign in '(1 -1) for along = (* sign (sqrt square))
                                    collect (list (+ (first centre) (* up (first normal)) (* -1 along (second normal)))
                                                  (+ (second centre) (* up (second normal)) (* along (first normal)))))))))
                       (t (destructuring-bind (((x1 y1) r1) ((x2 y2) r2)) (list (rest a) (rest b))
                            (%circles-meet x1 y1 r1 x2 y2 r2))))))
        (let ((found (first (sort (copy-list (or (meet (place one) (place other)) (%no-edge :size))) #'< :key
                                  (lambda (p) (dot p p))))))
          (%v+ point (%plane->world axes (list (first found) (second found) 0.0d0))))))))

(defun %foot-on-side (side point)
  (destructuring-bind (kind at size) side
    (ecase kind
      (:line (%v- point (%v* (%dot-product size (%v- point at)) size)))
      (:circle (%v+ at (%v* (abs size) (%vunit (%v- point at))))))))

(defun %arc-from-to (centre from to)
  "The shorter arc around CENTRE."
  (let ((a (%v- from centre)) (b (%v- to centre)))
    (%conic-redge centre a 1.0d0 (%vunit (%cross-product a b)) 0.0d0 (atan (%vlen (%cross-product a b)) (%dot-product a b)))))

(defun %along-side (side from to) (if (eq :line (first side)) (%line-redge from to) (%arc-from-to (second side) from to)))

(defun %edge-section (sedge size part)
  "(values FACE CENTRE ONE TWO RISE): the FACE of a region across SEDGE at PART of its way, between its sides and what they get: SIZE is
the radius, or a list of two distances, on ONE and on TWO. ONE and TWO are where it ends on them, CENTRE is that of the arc."
  (multiple-value-bind (point along into-one into-two rise) (%sedge-ways sedge part)
    (when (< (abs rise) 1d-6) (%no-edge :smooth))
    (let ((one (%side-across-edge (sedge-one sedge) sedge point into-one))
          (two (%side-across-edge (sedge-two sedge) sedge point into-two)) (centre nil) (at-one nil) (at-two nil))
      (cond ((consp size)
             (unless (and (eq :line (first one)) (eq :line (first two))) (%no-edge :round-side))
             (setf at-one (%v+ point (%v* (first size) into-one)) at-two (%v+ point (%v* (second size) into-two))))
            (t (setf centre (%ball-between one two along point (if (plusp rise) size (- size)))
                     at-one (%foot-on-side one centre) at-two (%foot-on-side two centre))))
      ;; what is cut off must be there
      (loop with edge = (sedge-edge sedge)
            ;; in the middle of a straight edge: sides that lean are narrower at its ends
            with by = (if (redge-centre edge) '(0.0d0 0.0d0 0.0d0) (%v- (%redge-at edge 1/2) point))
            for (face at) in (list (list (sedge-one sedge) at-one) (list (sedge-two sedge) at-two))
            do (multiple-value-bind (inside distance) (%in-face-p face (%v+ at by))
                 (unless (or inside (< distance 1d-6)) (%no-edge :size))))
      (values (make-region-face :normal (%vunit (%cross-product (%v- at-one point) (%v- at-two point)))
                                :loops (list (list (%along-side one point at-one)
                                                   (if centre (%arc-from-to centre at-one at-two) (%line-redge at-one at-two))
                                                   (%along-side two at-two point))))
              centre at-one at-two rise))))

(defun %faces-at (faces point &rest but)
  "Those of FACES, but not BUT, that have a corner at POINT."
  (remove-if-not (lambda (face)
                   (and (not (member face but :test #'eq))
                        (some (lambda (loop)
                                (and (not (%point-loop-p loop))
                                     (some (lambda (edge) (%near-points-p point (redge-from edge))) loop))) (sface-loops face))))
                 faces))

(defun %end-of-edge (faces sedge point out)
  "How the body along the straight SEDGE ends at its end POINT, OUT being the way there: (:SQUARE), (:PLANE NORMAL) or (:BEYOND)."
  (let ((others (%faces-at faces point (sedge-one sedge) (sedge-two sedge)))
        (sides (list (%surface-normal (sedge-one sedge) point) (%surface-normal (sedge-two sedge) point))))
    (flet ((normal (face) (%surface-normal face point)))
      (cond ((some (lambda (face) (some (lambda (side) (< (%vlen (%v- (normal face) side)) 1d-6)) sides)) others) (list :square))
            ((and others (null (rest others)) (eq :plane (sface-kind (first others))))
             (let ((normal (normal (first others))))
               (if (< (%vlen (%cross-product normal out)) 1d-9) (list :square) (list :plane normal))))
            (t (list :beyond))))))

(defun %body-along-edge (faces sedge size &key (from 0.0d0) (to 0.0d0))
  "(values BODY RISE): the sides of the body that SEDGE of the solid FACES gets or loses. FROM and TO are how much before the ends of
a straight edge it ends."
  (multiple-value-bind (section centre one two rise) (%edge-section sedge size 0)
    (declare (ignore centre))
    (let ((edge (sedge-edge sedge)))
      (values
       (if (redge-centre edge)
           (or (%revolved-faces section (redge-centre edge) (redge-axis edge) (redge-sweep edge)) (%no-edge :size))
           (let* ((along (%redge-direction edge 0)) (length (%redge-length edge)) (body nil) (cuts '())
                  (points (list (redge-from edge) one two)) (low from) (high (- length to)))
             (loop for (at way given) in (list (list (redge-from edge) (%v* -1 along) from) (list (redge-to edge) along to))
                   do (when (zerop given)
                        (destructuring-bind (kind &optional normal) (%end-of-edge faces sedge at way)
                          (let ((more (ecase kind
                                        (:square 0)
                                        (:beyond (if (plusp rise) (%no-edge :corner)
                                                     (loop for p in points maximize (%vlen (%v- p (redge-from edge))))))
                                        (:plane
                                         (when (< (abs (%dot-product normal way)) 1d-6) (%no-edge :corner))
                                         (push (list at normal) cuts)
                                         ;; a little past the leaning side, which cuts it then
                                         (* 1.5d0 (loop for p in points maximize (abs (/ (%dot-product normal (%v- p (redge-from edge))) (%dot-product normal way)))))))))
                            (if (equal way along) (incf high more) (decf low more))))))
             (when (<= high low) (%no-edge :size))
             (setf body (%extruded-faces (%mapped-face section (lambda (p) (%v+ p (%v* low along))) #'identity)
                                         (%v* (- high low) along)))
             (loop for (at normal) in cuts
                   do (setf body (or (%solid-beside-plane body at (%v* -1 normal)) (%no-edge :corner))))
             body))
       rise))))

(defun %corner-with-ball (sedges point radius)
  "What the corner at POINT between three sides loses or gets when its edges SEDGES are rounded: what the ball that touches the three
sides leaves. (values BODY RISE WAYS), WAYS being how much of each edge it takes."
  (let* ((planes (remove-duplicates (loop for sedge in sedges append (list (sedge-one sedge) (sedge-two sedge))) :test #'eq))
         (rises (loop for sedge in sedges collect (nth-value 4 (%sedge-ways sedge)))) (rise (first rises)))
    (unless (and (= 3 (length planes)) (every (lambda (face) (eq :plane (sface-kind face))) planes)) (%no-edge :corner))
    (unless (every (lambda (other) (plusp (* rise other))) rises) (%no-edge :corner))
    (let* ((normals (mapcar #'sface-axis planes)) (height (if (plusp rise) radius (- radius)))
           (centre (destructuring-bind (a b c) normals
                     (%v+ point (%v* (/ height (%dot-product a (%cross-product b c)))
                                     (%v+ (%cross-product b c) (%v+ (%cross-product c a) (%cross-product a b)))))))
           (feet (loop for normal in normals collect (cons normal (%v- centre (%v* height normal)))))
           (on-edges (loop for sedge in sedges
                           collect (let ((way (%redge-direction (sedge-edge sedge) 0)))
                                     (list sedge (%v+ point (%v* (%dot-product way (%v- centre point)) way))))))
           (made '()))
      (flet ((foot (face) (cdr (assoc (sface-axis face) feet :test #'eq)))
             (sided (loop normal inside)
               ;; the loop to the left seen from outside, INSIDE being the way into the body
               (let* ((normal (if (plusp (%dot-product normal inside)) (%v* -1 normal) normal)) (area (%v* 0 normal)))
                 (loop for edge in loop for a = (%v- (redge-from edge) point) for m = (%v- (%redge-at edge 1/2) point) for b = (%v- (redge-to edge) point)
                       do (setf area (%v+ area (%v+ (%cross-product a m) (%cross-product m b)))))
                 (%plane-face (redge-from (first loop)) normal
                              (list (if (minusp (%dot-product area normal)) (%reversed-loop loop) loop))))))
        (let ((middle (%v* 1/4 (reduce #'%v+ (cons point (mapcar #'second on-edges))))))
          (dolist (face planes)
            (let ((ends (loop for (sedge at) in on-edges when (or (eq face (sedge-one sedge))
                                                                  (eq face (sedge-two sedge))) collect at)))
              (push (sided (%polygon-loop (list point (first ends) (foot face) (second ends))) (sface-axis face)
                           (%v- middle point)) made)))
          (let ((arcs '()))
            (loop for (sedge at) in on-edges
                  do (let ((a (foot (sedge-one sedge))) (b (foot (sedge-two sedge))) (way (%redge-direction (sedge-edge sedge) 0)))
                       (push (%arc-from-to centre a b) arcs)
                       (push (sided (list (%line-redge at a) (first arcs) (%line-redge b at)) way (%v- point at)) made)))
            ;; the ball, seen from inside
            (let ((chain (list (pop arcs))))
              (loop while arcs
                    do (let* ((end (redge-to (first chain)))
                              (next (or (find-if (lambda (arc)
                                                   (or (%near-points-p end (redge-from arc))
                                                       (%near-points-p end (redge-to arc)))) arcs) (%no-edge :corner))))
                         (setf arcs (remove next arcs :test #'eq))
                         (push (if (%near-points-p end (redge-from next)) next (%reversed-redge next)) chain)))
              (let* ((loop (reverse chain)) (top (%vunit (%v- point centre)))
                     (ball (make-solid-face :kind :round :centre centre :axis top :major (%plane-u top) :radius (- radius)))
                     ;; the normal of the ball is to its centre there
                     (turn (reduce #'+ (loop for edge in loop collect (%dot-product (%v* -1 top)
                                                                                    (%cross-product (%v- (redge-from edge) centre)
                                                                                                    (%v- (redge-to edge) centre)))))))
                (setf (sface-loops ball) (list (if (plusp turn) loop (%reversed-loop loop))))
                (push ball made)))))
        (values (nreverse made) rise (loop for (sedge at) in on-edges collect (cons sedge (%vlen (%v- at point)))))))))

(defun %solid-with-blends (faces blends)
  "The solid FACES with the edges of BLENDS, ((SOLID-EDGE . SIZE) ...), rounded or cut off, as %EDGE-SECTION has SIZE."
  (let ((bodies '()) (shorter '()) (corners '())
        (*solid-size* (%extent-of faces)))
    (loop for (sedge) in blends for edge = (sedge-edge sedge)
          do (unless (%whole-redge-p edge)
               (dolist (point (list (redge-from edge) (redge-to edge)))
                 (let ((corner (or (find-if (lambda (corner) (%near-points-p point (first corner))) corners)
                                   (first (push (list point) corners)))))
                   (push sedge (rest corner))))))
    (loop for (point . sedges) in corners
          do (when (rest sedges)
               (let ((rises (loop for sedge in sedges collect (nth-value 4 (%sedge-ways sedge))))
                     (sizes (loop for sedge in sedges collect (cdr (assoc sedge blends :test #'eq)))))
                 (when (some (lambda (rise) (minusp (* rise (first rises)))) rises) (%no-edge :corner))
                 (when (and (cddr sedges) (realp (first sizes)))
                   (unless (and (null (cdddr sedges))
                                (every (lambda (size) (and (realp size) (< (abs (- size (first sizes))) 1d-9))) sizes))
                     (%no-edge :corner))
                   (multiple-value-bind (body rise ways) (%corner-with-ball sedges point (first sizes))
                     (push (cons body rise) bodies)
                     (loop for (sedge . way) in ways
                           do (push (list sedge (if (%near-points-p point (redge-from (sedge-edge sedge))) :from :to) way) shorter)))))))
    (loop for (sedge . size) in blends
          do (multiple-value-bind (body rise)
                 (apply #'%body-along-edge faces sedge size
                        (loop for (other end way) in shorter when (eq other sedge) append (list end way)))
               (push (cons body rise) bodies)))
    ;; first what goes, then what comes
    (loop for (body . rise) in (stable-sort (nreverse bodies) (lambda (a b) (and (minusp a) (plusp b))) :key #'cdr)
          do (setf faces (%solids-together faces body (if (minusp rise) :subtract :union))))
    faces))

;;; --- sides on other surfaces --------------------------------------------------------------------------------------

(defun %offset-surface (face by)
  "The surface of FACE that is BY farther out."
  (let ((new (copy-solid-face face)))
    (ecase (sface-kind face)
      (:plane (setf (sface-centre new) (%v+ (sface-centre face) (%v* by (sface-axis face)))))
      (:cone (unless (%circular-p face) (%no-edge :ellipse))
       (let* ((radius (%vlen (sface-major face))) (wide (+ radius (/ by (sface-cosine face))))
              (slope (* radius (%cone-slope face))))
         ;; a cone is told at another height when it has no size there any more
         (when (and (<= wide 1d-9) (< 1d-12 (abs slope)))
           (let ((up (/ (- radius wide) slope)))
             (setf (sface-centre new) (%v+ (sface-centre face) (%v* up (sface-axis face))) wide radius)))
         (when (<= wide 1d-9) (%no-edge :size))
         (setf (sface-major new) (%v* (/ wide radius) (sface-major face)))))
      (:round (let ((radius (+ (sface-radius face) by)))
                (when (<= (* radius (signum (sface-radius face))) 1d-9) (%no-edge :size))
                (setf (sface-radius new) radius))))
    new))

(defun %moved-surface (face motion)
  "The surface of FACE after MOTION, one that keeps sizes."
  (let ((new (copy-solid-face face)))
    (setf (sface-centre new) (%move-point motion (sface-centre face)) (sface-axis new)
          (%vunit (%move-vector motion (sface-axis face)))
          (sface-major new) (%move-vector motion (sface-major face)))
    new))

(defun %tapered-surface (face base way angle)
  "The surface of FACE leaning in by ANGLE along WAY; what is in the plane through BASE across WAY stays."
  (ecase (sface-kind face)
    (:plane
     (let* ((normal (sface-axis face)) (turn (%cross-product normal way)))
       (when (< (%vlen turn) 1d-9) (%no-edge :taper))
       (let* ((turn (%vunit turn)) (across (%vunit (%cross-product turn way))) (rise (%dot-product normal across))
              (at (%v- base (%v* (/ (%surface-distance face base) rise) across))))
         (%moved-surface face (%rotation at turn angle)))))
    (:cone
     (unless (and (%circular-p face) (< (abs (%cone-slope face)) 1d-12) (< (%vlen (%cross-product way (sface-axis face))) 1d-9))
       (%no-edge :taper))
     (let ((new (copy-solid-face face)) (sign (if (minusp (sface-cosine face)) -1 1)))
       (setf (sface-centre new) (%v+ (sface-centre face) (%v* (%dot-product way (%v- base (sface-centre face))) way))
             (sface-axis new) way
             (sface-cosine new) (* sign (cos angle)) (sface-sine new) (- (sin angle)))
       new))
    (:round (%no-edge :taper))))

(defun %tweaked-solid (faces changes)
  "The solid FACES with the surfaces of CHANGES, ((FACE . SURFACE) ...); the sides around them stay on theirs."
  (let ((corners '()) (*solid-size* (* 4 (%extent-of faces))) (made '()))
    (labels ((new-of (face) (or (cdr (assoc face changes :test #'eq)) face))
             (changed-p (face) (and (assoc face changes :test #'eq) t))
             (curves (a b) (handler-case (%surfaces-meet (new-of a) (new-of b)) (unknown-meeting () (%no-edge :curve))))
             (nearest (things distance) (first (sort (copy-list things) #'< :key distance)))
             (curve (sedge)
               ;; the line or circle nearest to where the edge was
               (let ((middle (%redge-at (sedge-edge sedge) 1/2)))
                 (or (nearest (remove-if-not (lambda (curve)
                                               (eq (null (redge-centre curve)) (null (redge-centre (sedge-edge sedge)))))
                                             (curves (sedge-one sedge) (sedge-two sedge)))
                              (lambda (curve) (nth-value 1 (%nearest-part curve middle))))
                     (%no-edge :size))))
             (corner (point sedge)
               (or (cdr (find-if (lambda (corner) (%near-points-p point (first corner))) corners))
                   (let ((new (new-corner point sedge))) (push (cons point new) corners) new)))
             (new-corner (point sedge)
               (let ((here (%faces-at faces point)))
                 (if (notany #'changed-p here)
                     point
                     (let ((found '()) (all (loop for (a . others) on here append (loop for b in others collect (list a b)))))
                       (declare (ignorable sedge))
                       ;; where two of the curves between its sides meet
                       (let ((meeting (loop for (a b) in all
                                            for curves = (if (< (%vlen (%cross-product (%surface-normal a point)
                                                                                       (%surface-normal b point))) 1d-6)
                                                             (let ((line (touching-line (new-of a) (new-of b))))
                                                               (and line (list line)))
                                                             (curves a b))
                                            when curves collect curves)))
                         (loop for (some . others) on meeting
                               do (dolist (other others)
                                    (dolist (a some) (dolist (b other) (setf found (append (%redges-cross a b) found)))))))
                       ;; all of its sides go there
                       (or (nearest (remove-if-not (lambda (p) (every (lambda (face)
                                                                        (< (abs (%surface-distance (new-of face) p)) 1d-6)) here)) found)
                                    (lambda (p) (%vlen (%v- p point))))
                           (%no-edge (if found :corner :size)))))))
             (touching-line (a b)
               ;; the line where the cylinder of one touches the plane of the other
               (when (eq :plane (sface-kind b)) (rotatef a b))
               (when (and (eq :plane (sface-kind a)) (eq :cone (sface-kind b)) (< (abs (%cone-slope b)) 1d-12) (%circular-p b))
                 (let* ((up (%surface-distance a (sface-centre b))) (at (%v- (sface-centre b) (%v* up (sface-axis a)))))
                   (when (and (< (abs (- (abs up) (%vlen (sface-major b)))) 1d-6)
                              (< (abs (%dot-product (sface-axis a) (sface-axis b))) 1d-9))
                     (%long-line at (sface-axis b))))))
             (made-edge (sedge)
               (let ((edge (sedge-edge sedge)))
                 (if (and (not (changed-p (sedge-one sedge))) (not (changed-p (sedge-two sedge)))
                          (or (%whole-redge-p edge)
                              (and (%near-points-p (redge-from edge) (corner (redge-from edge) sedge))
                                   (%near-points-p (redge-to edge) (corner (redge-to edge) sedge)))))
                     edge
                     (let ((curve (if (%smooth-edge-p sedge) (smooth-curve sedge) (curve sedge))))
                       (if (null (redge-centre edge))
                           (let ((new (%line-redge (corner (redge-from edge) sedge) (corner (redge-to edge) sedge))))
                             (unless (< 1d-9 (%dot-product (%redge-way new 0) (%redge-direction edge 0))) (%no-edge :size))
                             new)
                           (let* ((curve (if (minusp (%dot-product (redge-axis curve) (redge-axis edge)))
                                             (%reversed-redge curve) curve)))
                             (if (%whole-redge-p edge)
                                 curve
                                 (flet ((angle (point) (+ (redge-start curve) (* +turn+ (%redge-place curve point)))))
                                   (let* ((start (angle (corner (redge-from edge) sedge)))
                                          (sweep (mod (- (angle (corner (redge-to edge) sedge)) start) +turn+)))
                                     (when (< +half-turn+ (abs (- sweep (redge-sweep edge)))) (%no-edge :size))
                                     (%conic-redge (redge-centre curve) (redge-major curve) (redge-ratio curve)
                                                   (redge-axis curve) start sweep))))))))))
             (smooth-curve (sedge)
               ;; two sides that go on smoothly must do so still
               (let ((curves (or (let ((line (touching-line (new-of (sedge-one sedge)) (new-of (sedge-two sedge)))))
                                   (and line (list line)))
                                 (curves (sedge-one sedge) (sedge-two sedge)))))
                 (unless (and curves (null (rest curves))) (%no-edge :smooth))
                 (first curves))))
      (let ((edges (loop for sedge in (%edges-of-solid faces) collect (cons sedge (made-edge sedge)))))
        (dolist (face faces)
          (let ((new (copy-solid-face (new-of face))))
            (setf (sface-loops new)
                  (loop for loop in (sface-loops face)
                        collect (if (%point-loop-p loop)
                                    (let ((apex (or (%cone-apex new) (%no-edge :size)))) (list (%line-redge apex apex)))
                                    (loop for edge in loop
                                          collect (let ((entry (find-if (lambda (entry) (or (eq edge (sedge-edge (car entry)))
                                                                                            (and (eq face (sedge-two (car entry)))
                                                                                                 (%near-points-p (redge-from edge)
                                                                                                                 (redge-to (sedge-edge (car entry))))
                                                                                                 (%near-points-p (%redge-at edge 1/2) (%redge-at (sedge-edge (car entry)) 1/2)))))
                                                                        edges)))
                                                    (cond ((null entry) (%no-edge :corner))
                                                          ((eq edge (sedge-edge (car entry))) (cdr entry))
                                                          (t (%reversed-redge (cdr entry)))))))))
            (push new made)))
        (let ((made (nreverse made)))
          (dolist (face made)
            ;; no loop may cross itself or another one now
            (when (eq :plane (sface-kind face))
              (let ((axes (%plane-axes (sface-axis face))) (height nil))
                (setf height (third (%world->plane axes (sface-centre face))))
                (when (%loops-cross-p (loop for loop in (sface-loops face)
                                            collect (loop for edge in loop
                                                          collect (%mapped-redge edge (lambda (p) (%v- (%world->plane axes p)
                                                                                                       (list 0 0 height)))
                                                                                 (lambda (v) (%world->plane axes v))))))
                  (%no-edge :size)))))
          (unless (%closed-faces-p made) (%no-edge :corner))
          (unless (let ((numbers (%numbers-of-solid made)))
                    (and numbers (plusp (* (snumbers-volume numbers) (snumbers-volume (%numbers-of-solid faces))))))
            (%no-edge :size))
          made)))))

(defun %loops-cross-p (loops)
  "Whether edges of LOOPS in the plane of X and Y meet elsewhere than where one follows the other."
  (let ((all (reduce #'append loops)))
    (loop for (a . others) on all
            thereis (loop for b in others
                            thereis (some (lambda (point)
                                            (not (or (and (%near-points-p point (redge-to a)) (%near-points-p point (redge-from b)))
                                                     (and (%near-points-p point (redge-from a))
                                                          (%near-points-p point (redge-to b))))))
                                          (%redges-meet a b))))))

(defun %shelled-solid (faces open thickness)
  "The solid FACES made hollow, with walls of THICKNESS inwards, outwards when it is under 0; the sides OPEN have none."
  (let* ((others (remove-if (lambda (face) (member face open :test #'eq)) faces))
         (moved (%tweaked-solid faces (loop for face in others collect (cons face (%offset-surface face (- thickness))))))
         (outer (if (plusp thickness) faces moved)) (inner (if (plusp thickness) moved faces)))
    (if open
        (%solids-together outer inner :subtract)
        (append outer (loop for face in inner
                            collect (let ((new (%other-side face)))
                                      (setf (sface-loops new) (mapcar #'%reversed-loop (sface-loops face))) new))))))
