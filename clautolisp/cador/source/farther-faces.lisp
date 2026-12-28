;;;; farther-faces.lisp -- the surface at a distance from a bent side, one of LOFT or one ruled between two curves, for THICKEN and SURFOFFSET.
;;;;
;;;; Measured on AutoCAD 2022: probes/sunset/results/thicken-of-lofts-autocad-2022-console.txt. The surface is another smooth one, with the same
;;;; angle and height at each place, and as many rails and nodes as it needs to be exact to 1e-6 of its size.

(in-package #:clautolisp.cador)

(defun %bent-point (face u v)
  "%FACE-POINT, but beyond the first and the last section a :LOFTED face goes on with the bend that it has there, not straight on."
  (if (or (<= 0 v 1) (not (eq :lofted (sface-kind face))))
      (%face-point face u v)
      (let* ((end (if (minusp v) 0.0d0 1.0d0)) (step (if (minusp v) 0.01d0 -0.01d0)) (far (- v end)))
        (flet ((ways (i) (multiple-value-list (%face-point face u (+ end (* i step))))))
          ;; across it is a cubic, so that three places tell how its way changes
          (destructuring-bind ((point0 u0 v0) (point1 u1 v1) (point2 u2 v2)) (list (ways 0) (ways 1) (ways 2))
            (declare (ignore point1 point2))
            (flet ((change (a b c) (%v* (/ (* 2 step)) (%v+ (%v* -3 a) (%v+ (%v* 4 b) (%v* -1 c))))))
              (let ((bend (change v0 v1 v2)))
                (values (%v+ point0 (%v+ (%v* far v0) (%v* (/ (* far far) 2) bend))) (%v+ u0 (%v* far (change u0 u1 u2))) (%v+ v0 (%v* far bend))))))))))

(defun %farther-place (face u v by)
  "The point BY before FACE at U and V, or NIL where it has no normal."
  (multiple-value-bind (point along-u along-v) (%bent-point face u v)
    (let* ((normal (%cross-product along-u along-v)) (size (%vlen normal)))
      (when (< 1d-12 size) (%v+ point (%v* (/ (* by (sface-front face)) size) normal))))))

(defun %way-of-places (place at low high ring step)
  "How fast the point (PLACE AT) goes at AT, between LOW and HIGH; over them only with RING."
  (flet ((sum (&rest terms) (reduce #'%v+ (loop for (factor part) on terms by #'cddr collect (%v* (/ factor step) (or (funcall place (+ at (* part step))) (throw 'no-farther-face nil)))))))
    (cond ((or ring (and (<= low (- at step)) (<= (+ at step) high))) (sum 1/2 1 -1/2 -1))
          ((< (- at low) (- high at)) (sum -3/2 0 2 1 -1/2 2))
          (t (sum 3/2 0 -2 -1 1/2 -2)))))

;;; --- where two sides meet at an angle -----------------------------------------------------------------------------------

(defun %foot-on-face (face point u v)
  "(values U V FOOT NORMAL ALONG-U ALONG-V) of the place of FACE next to POINT, looked for from U and V on, beyond its ends too."
  (loop for turn from 0
        do (multiple-value-bind (foot along-u along-v) (%bent-point face u v)
             (let* ((out (%v- point foot)) (uu (%dot-product along-u along-u)) (uv (%dot-product along-u along-v)) (vv (%dot-product along-v along-v))
                    (a (%dot-product out along-u)) (b (%dot-product out along-v)) (size (- (* uu vv) (* uv uv))))
               (when (< size (* 1d-12 uu vv)) (throw 'no-farther-face nil))
               (let ((du (/ (- (* vv a) (* uv b)) size)) (dv (/ (- (* uu b) (* uv a)) size)))
                 (when (or (= turn 60) (< (+ (abs du) (abs dv)) 1d-13))
                   (return (values u v foot (%v* (sface-front face) (%vunit (%cross-product along-u along-v))) along-u along-v)))
                 (incf u du) (incf v dv))))))

(defun %solved (rows sums)
  "The vector whose products with the three ROWS are SUMS."
  (destructuring-bind (a b c) rows
    (let* ((bc (%cross-product b c)) (size (%dot-product a bc)))
      (when (< (abs size) 1d-12) (throw 'no-farther-face nil))
      (%v* (/ size) (%v+ (%v* (first sums) bc) (%v+ (%v* (second sums) (%cross-product c a)) (%v* (third sums) (%cross-product a b))))))))

(defun %meeting-farther (one u other w v by)
  "(values U V) on ONE, beyond its end U or before it, of the point BY before ONE and before OTHER at the height V of their edge; W is the end of OTHER.
Of the points on that curve it is the one that the two heights are as far from as each other."
  (let* ((edge (values (%bent-point one u v))) (start (if (eq one other) v (nth-value 1 (%face-place other edge))))
         (sign (if (eq one other)
                   1
                   (let ((ahead (nth-value 1 (%face-place other (values (%bent-point one u (if (< v 0.5d0) (+ v 1d-3) (- v 1d-3)))))))) (if (eq (< v 0.5d0) (< start ahead)) 1 -1))))
         (ua u) (va v) (ub w) (vb start) (point nil))
    (flet ((normal (face u v) (multiple-value-bind (at along-u along-v) (%bent-point face u v) (declare (ignore at))
                                (let ((normal (%cross-product along-u along-v))) (when (< (%vlen normal) 1d-12) (throw 'no-farther-face nil)) (%v* (sface-front face) (%vunit normal)))))
           ;; how the height goes with the point
           (rise (normal along-u along-v) (let ((across (%cross-product normal along-u))) (%v* (/ (%dot-product across along-v)) across))))
      (let* ((a (normal one ua va)) (b (normal other ub vb)) (cosine (%dot-product a b)))
        (when (< (+ 1 cosine) 1d-3) (throw 'no-farther-face nil))
        (setf point (%v+ edge (%v* (/ by (+ 1 cosine)) (%v+ a b)))))
      (loop repeat 60
            do (multiple-value-bind (u1 v1 foot-a a a-u a-v) (%foot-on-face one point ua va)
                 (multiple-value-bind (u2 v2 foot-b b b-u b-v) (%foot-on-face other point ub vb)
                   (setf ua u1 va v1 ub u2 vb v2)
                   (let ((step (%solved (list a b (%v+ (rise a a-u a-v) (%v* sign (rise b b-u b-v))))
                                        (list (- by (%dot-product a (%v- point foot-a))) (- by (%dot-product b (%v- point foot-b)))
                                              (- (+ (- va v) (* sign (- vb start))))))))
                     (setf point (%v+ point step))
                     (when (< (%vlen step) 1d-12) (return)))))
            finally (throw 'no-farther-face nil))
      (values ua va))))

(defun %ends-of-farther (face faces by)
  "(START END): what gives, of a height of the bent FACE, the angle and the height where the surface BY before it ends as it meets that before the next
one of FACES; NIL for an end where it goes on smoothly or there is none."
  (let ((turn (if (%ring-profile-p face) +turn+ +half-turn+)))
    (flet ((ending (other u w)
             (let ((known (make-hash-table :test 'eql)))
               (lambda (v) (values-list (or (gethash v known) (setf (gethash v known) (multiple-value-list (%meeting-farther face u other w v by))))))))
           (corner-p (other u w)
             (let ((point (values (%bent-point face u 0.5d0))))
               (multiple-value-bind (nothing v) (%face-place other point)
                 (declare (ignore nothing))
                 (flet ((normal (face u v) (multiple-value-bind (at along-u along-v) (%bent-point face u v) (declare (ignore at)) (%v* (sface-front face) (%vunit (%cross-product along-u along-v))))))
                   (< 1d-5 (%vlen (%v- (normal face u 0.5d0) (normal other w v)))))))))
      (if (%ring-profile-p face)
          (if (corner-p face 0.0d0 turn) (list (ending face 0.0d0 turn) (ending face turn 0.0d0)) (list nil nil))
          (loop for u in (list 0.0d0 turn)
                collect (block %end (let ((places (loop for v in '(0.3d0 0.5d0 0.7d0) collect (values (%bent-point face u v)))))
                          (loop for other in faces
                                unless (or (eq other face) (not (member (sface-kind other) '(:ruled :lofted))) (%ring-profile-p other))
                                  do (loop for w in (list 0.0d0 +half-turn+)
                                           when (loop for point in places
                                                      always (multiple-value-bind (at v) (%face-place other point)
                                                               (and (< (abs (- at w)) 1d-5) (< (%vlen (%v- point (%bent-point other w v))) 1d-6))))
                                             do (return-from %end (and (corner-p other u w) (ending other u w))))))))))))

(defun %farther-places (face by ends)
  "What gives the point BY before FACE, with the ENDS of %ENDS-OF-FARTHER, of an angle and a height."
  (destructuring-bind (&optional start end) ends
    (let ((turn (if (%ring-profile-p face) +turn+ +half-turn+)))
      (if (or start end)
          (lambda (u v)
            (multiple-value-bind (u0 v0) (if start (funcall start v) (values 0.0d0 v))
              (multiple-value-bind (u1 v1) (if end (funcall end v) (values turn v))
                (let ((part (/ u turn))) (%farther-place face (+ u0 (* part (- u1 u0))) (+ v0 (* part (- v1 v0))) by)))))
          (lambda (u v) (%farther-place face u v by))))))

(defun %farther-surface (face place corner us vs)
  "The :LOFTED face through the points that PLACE gives for the angles and heights of FACE, with nodes at the angles US and rails at the heights VS. With
CORNER a closed one does not go on smoothly where it begins."
  (let* ((closed (%ring-profile-p face)) (ring (and closed (not corner))) (turn (if closed +turn+ +half-turn+)) (scale (%profile-scale face)))
    (labels ((at (u v) (or (funcall place u v) (throw 'no-farther-face nil)))
             (along-u (u v) (%way-of-places (lambda (u) (at u v)) u 0.0d0 turn ring 1d-4))
             (along-v (u v) (%way-of-places (lambda (v) (at u v)) v 0.0d0 1.0d0 nil 1d-4))
             (twist (u v) (%way-of-places (lambda (u) (%way-of-places (lambda (v) (at u v)) v 0.0d0 1.0d0 nil 1d-3)) u 0.0d0 turn ring 1d-3))
             (curve (point way) (%scurve-of-nodes (loop for u in us collect (list (/ u scale) (funcall point u) (%v* scale (funcall way u)))) :closed closed)))
      (%lofted-face vs
                    (loop for v in vs collect (curve (lambda (u) (at u v)) (lambda (u) (along-u u v))))
                    (loop for v in vs collect (curve (lambda (u) (along-v u v)) (lambda (u) (twist u v))))
                    (sface-front face)))))

(defun %parted (places parts)
  "PLACES with PARTS steps between two of them."
  (append (loop for (from to) on places while to append (loop for i below parts collect (+ from (* (/ i parts) (- to from))))) (last places)))

(defun %without-turning-back-p (face new)
  "Whether the surface NEW, at a distance from FACE, goes the same way as it everywhere: farther than the bend is wide it would turn back."
  (loop for i to 24 for u = (* i (/ (if (%ring-profile-p face) +turn+ +half-turn+) 24))
        always (loop for j to 12 for v = (/ j 12.0d0)
                     always (flet ((normal (face) (multiple-value-bind (point along-u along-v) (%bent-point face u v) (declare (ignore point)) (%cross-product along-u along-v)))
                                   (ways (face) (rest (multiple-value-list (%bent-point face u v)))))
                              (and (plusp (%dot-product (normal face) (normal new)))
                                   (every (lambda (a b) (plusp (%dot-product a b))) (ways face) (ways new)))))))

(defun %bent-face-farther (face by &optional faces)
  "The surface BY before FACE, a :LOFTED or :RULED one, without loops; NIL when there is none. It ends where it meets those before the other FACES."
  (let* ((curve (sface-profile face)) (size (max 1d-6 (funcall '%reach-of (list face) '()))))
      (catch 'no-farther-face
        (let* ((ends (%ends-of-farther face faces by)) (place (%farther-places face by ends)) (corner (and (%ring-profile-p face) (first ends) t)) (scale (%profile-scale face)) (knots (map 'list (lambda (at) (* scale at)) (scurve-places curve)))
               (heights (if (eq :lofted (sface-kind face)) (map 'list #'first (sface-over face)) (list 0.0d0 1.0d0)))
               (columns (max 1 (ceiling 8 (length knots)))) (rows (max 2 (ceiling 6 (length heights)))))
          ;; measured: the surface before a side that is closed with a corner is not made where the corner opens
          (when (and corner (or (minusp (funcall (first ends) 0.5d0)) (< +turn+ (funcall (second ends) 0.5d0)))) (throw 'no-farther-face nil))
          (loop for close = 0.01d0 then (/ close 4) repeat 5
                do (let* ((us (%parted knots columns))
                          ;; the sides bend in jumps where a section is: a rail close to it on both sides
                          (vs (sort (append (%parted heights rows) (loop for (before at after) on heights while after collect (- at (* close (- at before))) collect (+ at (* close (- after at))))) #'<))
                          (new (%farther-surface face place corner us vs)) (off-u 0.0d0) (off-v 0.0d0))
                     (flet ((off (u v) (%vlen (%v- (%face-point new u v) (or (funcall place u v) (throw 'no-farther-face nil))))))
                       (loop for (v next) on vs while next
                             do (loop for (u after) on us while after
                                      do (setf off-u (max off-u (off (/ (+ u after) 2) v)) off-v (max off-v (off u (/ (+ v next) 2)))))))
                     (when (< (max off-u off-v) (* 1d-6 size))
                       (return (and (%without-turning-back-p face new) new)))
                     (when (<= (* 0.5d-6 size) off-u) (setf columns (* 2 columns)))
                     (when (<= (* 0.5d-6 size) off-v) (setf rows (* 2 rows)))))))))

(defun %places-on-face (edge face)
  "((U V) ...) on FACE along EDGE at its ends and 7 places between, the angles going on from each other."
  (let ((turn (and (%ring-profile-p face) +turn+)) (last nil))
    (loop for i to 8
          collect (multiple-value-bind (u v) (%face-place face (%redge-at edge (/ i 8)))
                    (when (and turn last) (setf u (+ last (- (mod (+ (- u last) (/ turn 2)) turn) (/ turn 2)))))
                    (setf last u)
                    (list u v)))))

(defun %curve-on-face (face place count)
  "The curve on FACE where (PLACE PART), (U V), goes from the part 0 to 1, with COUNT steps."
  (flet ((at (part) (destructuring-bind (u v) (funcall place part) (values (%face-point face u v)))))
    (%scurve-of-nodes (loop for i to count for part = (/ i (float count 1.0d0)) collect (list part (at part) (%way-of-places #'at part 0.0d0 1.0d0 nil 1d-4))))))

(defun %bent-edge-farther (edge face new)
  "(values OTHER ONE): the edge on NEW, the surface at a distance from FACE, that EDGE of FACE goes over to, and two curves in step along the two, as
(ONE OTHER)."
  (let* ((places (%places-on-face edge face)) (first (first places)) (last (first (last places))) (ring (%ring-profile-p face)))
    (flet ((same (of) (loop for place in places always (< (abs (- (funcall of place) (funcall of first))) 1d-6)))
           (rail (face v us)
             (let ((scale (%profile-scale new)))
               (%scurve-of-nodes (loop for u in us collect (multiple-value-bind (point along-u) (%face-point face u v) (list (/ u scale) point (%v* scale along-u))))
                                 :closed (%whole-redge-p edge))))
           (parts (from to all) (let ((low (min from to)) (high (max from to))) (append (list low) (remove-if-not (lambda (at) (< (+ low 1d-6) at (- high 1d-6))) all) (list high))))
           (both (one other backwards)
             (when backwards (setf one (%scurve-reversed one) other (%scurve-reversed other)))
             (values (%straightened other) (list one other))))
      (cond ((same #'second)
             ;; along a section
             (let* ((scale (%profile-scale new)) (all (map 'list (lambda (at) (* scale at)) (scurve-places (sface-profile new))))
                    (us (parts (first first) (first last) (if ring (loop for shift in (list (- +turn+) 0.0d0 +turn+) append (mapcar (lambda (u) (+ u shift)) all)) all)))
                    (v (let ((v (second first))) (cond ((< (abs v) 1d-6) 0.0d0) ((< (abs (- v 1)) 1d-6) 1.0d0) (t v)))))
               (both (rail face v us) (rail new v us) (< (first last) (first first)))))
            ((same #'first)
             ;; across
             (let* ((u (first first)) (vs (parts (second first) (second last) (map 'list #'first (sface-over new)))))
               (flet ((line (face) (%scurve-of-nodes (loop for v in vs collect (multiple-value-bind (point along-u along-v) (%face-point face u v) (declare (ignore along-u)) (list v point along-v))))))
                 (both (line face) (line new) (< (second last) (second first))))))
            (t (let ((count 48))
                 (flet ((place (part) (multiple-value-list (%face-place face (%redge-at edge part)))))
                   (both (%curve-on-face face #'place count) (%curve-on-face new #'place count) nil))))))))

(defun %bent-side-of-thick (curves away loops)
  "The side with LOOPS between CURVES, two in step, the first under the other; AWAY is its normal in the middle."
  (destructuring-bind (one other) curves
    (let* ((side (%ruled-face one other 1)) (part (* (%scurve-total one) 0.5d0)))
      (when (minusp (%dot-product away (%surface-normal side (%v* 1/2 (%v+ (%scurve-values one part) (%scurve-values other part)))))) (setf (sface-front side) -1))
      (setf (sface-loops side) loops)
      side)))
