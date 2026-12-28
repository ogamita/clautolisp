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

(defun %normal-at (face u v)
  (multiple-value-bind (point along-u along-v) (%bent-point face u v)
    (declare (ignore point))
    (let ((normal (%cross-product along-u along-v)))
      (when (< (%vlen normal) 1d-12) (throw 'no-farther-face nil))
      (%v* (sface-front face) (%vunit normal)))))

(defun %way-of-places (place at low high ring step)
  "How fast the point (PLACE AT) goes at AT, between LOW and HIGH; over them only with RING."
  (flet ((sum (&rest terms) (reduce #'%v+ (loop for (factor part) on terms by #'cddr collect (%v* (/ factor step) (or (funcall place (+ at (* part step))) (throw 'no-farther-face nil)))))))
    (cond ((or ring (and (<= low (- at step)) (<= (+ at step) high))) (sum 1/2 1 -1/2 -1))
          ((< (- at low) (- high at)) (sum -3/2 0 2 1 -1/2 2))
          (t (sum 3/2 0 -2 -1 1/2 -2)))))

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

(defun %corner-that-opens-p (face by)
  "Whether the ends of the surface BY before FACE, which is closed with a corner where it begins, leave a gap between them there."
  (multiple-value-bind (point start) (%bent-point face 0.0d0 0.5d0)
    (declare (ignore point))
    (multiple-value-bind (point end) (%bent-point face +turn+ 0.5d0)
      (declare (ignore point))
      (minusp (* by (%dot-product (%v- (%vunit start) (%vunit end)) (%v+ (%normal-at face 0.0d0 0.5d0) (%normal-at face +turn+ 0.5d0))))))))

(defun %ends-at-own-corner (face by)
  "(START END) for %FARTHER-PLACES of FACE, closed with a corner where it begins."
  (loop for (u w) in (list (list 0.0d0 +turn+) (list +turn+ 0.0d0))
        collect (let ((known (make-hash-table :test 'eql)) (u u) (w w))
                  (lambda (v) (values-list (or (gethash v known) (setf (gethash v known) (multiple-value-list (%meeting-farther face u face w v by)))))))))

(defun %farther-places (face by ends)
  "What gives the point BY before FACE, of an angle and a height. ENDS are what gives, of a height, the angle and the height where
that surface begins and ends; NIL for the end of FACE."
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

(defun %bent-face-farther (face by &optional given)
  "The surface BY before FACE, a :LOFTED or :RULED one, without loops; NIL when there is none. It ends where the functions GIVEN say, and
is then more exact, because it shares its ends with other surfaces."
  (let* ((limit (if given 3d-8 1d-6)) (curve (sface-profile face)) (size (max 1d-6 (funcall '%reach-of (list face) '()))) (corner (and (%ring-profile-p face) (not (%smooth-end-p curve)))))
      ;; measured: a side that is closed with a corner has none where the corner opens
      (catch 'no-farther-face
        (when (and corner (%corner-that-opens-p face by)) (throw 'no-farther-face nil))
        (let* ((ends (if corner (%ends-at-own-corner face by) given)) (place (%farther-places face by ends)) (scale (%profile-scale face)) (knots (map 'list (lambda (at) (* scale at)) (scurve-places curve)))
               (heights (if (eq :lofted (sface-kind face)) (map 'list #'first (sface-over face)) (list 0.0d0 1.0d0)))
               (columns (max 1 (ceiling 8 (length knots)))) (rows (max 2 (ceiling 6 (length heights)))))
          (loop for close = 0.01d0 then (/ close 4) repeat 7
                do (let* ((us (%parted knots columns))
                          ;; the sides bend in jumps where a section is: a rail close to it on both sides
                          (vs (sort (append (%parted heights rows) (loop for (before at after) on heights while after collect (- at (* close (- at before))) collect (+ at (* close (- after at))))) #'<))
                          (new (%farther-surface face place corner us vs)) (off-u 0.0d0) (off-v 0.0d0))
                     (flet ((off (u v) (%vlen (%v- (%face-point new u v) (or (funcall place u v) (throw 'no-farther-face nil))))))
                       (loop for (v next) on vs while next
                             do (loop for (u after) on us while after
                                      do (setf off-u (max off-u (off (/ (+ u after) 2) v)) off-v (max off-v (off u (/ (+ v next) 2)))))))
                     (when (< (max off-u off-v) (* limit size))
                       (return (and (%without-turning-back-p face new) new)))
                     (when (<= (* 1/2 limit size) off-u) (setf columns (* 2 columns)))
                     (when (<= (* 1/2 limit size) off-v) (setf rows (* 2 rows)))))))))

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
  (let* ((places (%places-on-face edge face)) (ring (%ring-profile-p face))
         ;; the angles from 0 on: at a corner where the face is closed the end is not the beginning
         (shift (if ring (* -1 +turn+ (floor (+ 1d-6 (reduce #'min places :key #'first)) +turn+)) 0.0d0))
         (places (if ring (loop for (u v) in places collect (list (+ u shift) v)) places)) (first (first places)) (last (first (last places))))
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

;;; --- sheets with corners ------------------------------------------------------------------------------------------------

;;; Measured: the sides around a thick sheet stand on its edges along its normals. At a corner the sides and the surfaces at the distance go on until
;;; they meet; where two of them lean otherwise, the rim of the one ends in the surface before the other a little before their corner, with one more edge.

(defun %root-near (function guess)
  "Where FUNCTION of a number is 0, looked for from GUESS on."
  (let* ((a guess) (b (+ guess 1d-3)) (fa (funcall function a)) (fb (funcall function b)))
    (loop repeat 60
          do (when (or (< (abs fb) 1d-13) (< (abs (- b a)) 1d-14)) (return-from %root-near b))
             (when (= fa fb) (return-from %root-near (if (< (abs fb) 1d-9) b (throw 'no-farther-face nil))))
             (let ((next (- b (* fb (/ (- b a) (- fb fa)))))) (setf a b fa fb b next fb (funcall function next))))
    (if (< (abs fb) 1d-9) b (throw 'no-farther-face nil))))

(defun %vector-root-near (function guess)
  "The three numbers where FUNCTION of them gives the vector 0, looked for from GUESS on."
  (let ((at (copy-list guess)) (step 1d-6))
    (loop repeat 40
          do (let ((here (apply function at)))
               (when (< (%vlen here) 1d-12) (return-from %vector-root-near at))
               (let* ((columns (loop for i below 3 collect (let ((beside (copy-list at))) (incf (nth i beside) step) (%v* (/ step) (%v- (apply function beside) here)))))
                      (change (%solved (apply #'mapcar #'list columns) (%v* -1 here))))
                 (setf at (%v+ at change)))))
    (if (< (%vlen (apply function at)) 1d-9) at (throw 'no-farther-face nil))))

(defstruct (sheet-corner (:conc-name corner-))
  "Where the bent face ONE at its end U (0 or a half turn) meets OTHER at its end W. OPPOSITE: their heights go against each other. RIMS: for the heights 0
and 1 of ONE what %RIM-CORNER gives. EDGE is the one where the surfaces at the distance meet."
  one u other w opposite rims edge)

(defun %mitre-place (one u other w v by)
  "(values U POINT HEIGHT): the angle on ONE near its end U where the surface BY before it meets the one before OTHER, at the height V of ONE, and the height
on OTHER there."
  (let* ((edge (values (%face-point one u v))) (start (nth-value 1 (%face-place other edge))) (ub w) (vb start) (a (%normal-at one u v)) (b (%normal-at other w start)))
    (labels ((point (at) (%v+ (values (%bent-point one at v)) (%v* by (%normal-at one at v))))
             (off (at) (let ((point (point at)))
                         (multiple-value-bind (u v foot normal) (%foot-on-face other point ub vb) (setf ub u vb v) (- (%dot-product normal (%v- point foot)) by)))))
      ;; both surfaces as planes for a beginning
      (let* ((cosine (%dot-product a b)) (way (nth-value 1 (%bent-point one u v))) (slope (%dot-product way b)))
        (when (or (< (+ 1 cosine) 1d-3) (< (abs slope) 1d-9)) (throw 'no-farther-face nil))
        (let ((at (%root-near #'off (+ u (/ (* by (- 1 cosine)) slope))))) (off at) (values at (point at) vb))))))

(defun %rim-corner (one u other w v by)
  "What there is at the end V, 0 or 1, of the corner of ONE and OTHER: (FIRST UPRIGHT PIECE RIM-U RIM-W END-V TIP-U): FIRST is the face whose rim goes to END,
the end of the edge where the surfaces meet, that of the other one ending at a TIP before it; NIL when both end there. UPRIGHT is the edge from the
corner of the sheet to TIP, PIECE that from TIP to END, RIM-U the angle on ONE and RIM-W that on OTHER where their rims end, END-V the height of END on ONE, TIP-U the angle
of TIP on FIRST."
  (multiple-value-bind (ua pa height) (%mitre-place one u other w v by)
    (declare (ignore pa))
    (let* ((there (if (< (abs height) (abs (- height 1))) 0.0d0 1.0d0)) (over (if (zerop there) (- height) (- height 1))))
      (labels ((at (face u v far) (%v+ (values (%bent-point face u v)) (%v* far (%normal-at face u v))))
               ;; the line where the sides under both rims meet, at the distance FAR on FACE; with where it is on the other one
               (upright (face v other w far guess)
                 (let ((found (%vector-root-near (lambda (a b far-b) (%v- (at face a v far) (at other b w far-b))) guess))) (values (at face (first found) v far) found)))
               (line (face v other w tip start) (loop with guess = start for i from 1 to 12
                                                      collect (multiple-value-bind (point found) (upright face v other w (* tip (/ i 12.0d0)) guess) (setf guess (list (first found) (second found) (* (third found) (/ (min 12 (1+ i)) (float i 1.0d0))))) (list point found)))))
        (flet ((edge (places) (%curve-through (cons (values (%face-point one u v)) (mapcar #'first places))))
               ;; on the side under the rim of FIRST and on the surface before SECOND
               (piece (first v second w at height far)
                 (%curve-through (loop with ub = w with vb = height for i to 12
                                       collect (let ((far (+ far (* (- by far) (/ i 12.0d0)))))
                                                 (setf at (%root-near (lambda (a) (let ((point (at first a v far)))
                                                                                    (multiple-value-bind (u v foot normal) (%foot-on-face second point ub vb)
                                                                                      (setf ub u vb v) (- (%dot-product normal (%v- point foot)) by))))
                                                                      at))
                                                 (at first at v far))))))
          (cond ((< (abs over) 1d-6)
                 (let ((all (line one v other there by (list u w (/ by 12)))))
                   (list nil (edge all) nil ua (second (second (first (last all)))) v)))
                ((plusp over)
                 ;; the rim of ONE would end beyond that of OTHER: that of OTHER goes to the end
                 (multiple-value-bind (ub pb height) (%mitre-place other w one u there by)
                   (declare (ignore pb))
                   (let* ((all (line one v other there by (list u w (/ by 12)))) (last (second (first (last all)))))
                     (list other (edge all) (piece other there one u (second last) v (third last)) (first last) ub height (second last)))))
                (t
                 (let* ((all (line other there one v by (list w u (/ by 12)))) (last (second (first (last all)))))
                   (list one (edge all) (piece one v other w (second last) there (third last)) ua (first last) v (second last))))))))))

(defun %corners-of-bent-sheet (faces)
  "The SHEET-CORNERs of the bent FACES; NIL as second value when a side of them is cut or another one, so that the ends are not known."
  (let ((corners '()))
    (flet ((next-one (face u)
             (let ((places (loop for v in '(0.3d0 0.5d0 0.7d0) collect (values (%face-point face u v)))))
               (loop for other in faces
                     unless (eq other face)
                       do (loop for w in (list 0.0d0 +half-turn+)
                                for heights = (loop for point in places collect (multiple-value-bind (at v) (%face-place other point)
                                                                                  (and (< (abs (- at w)) 1d-5) (< (%vlen (%v- point (%face-point other w v))) 1d-6) v)))
                                when (every #'identity heights) do (return-from next-one (values other w (> (first heights) (third heights)))))))))
      (dolist (face faces)
        (unless (and (member (sface-kind face) '(:ruled :lofted)) (not (%ring-profile-p face)) (= 1 (length (sface-loops face))) (= 4 (length (first (sface-loops face)))))
          (return-from %corners-of-bent-sheet (values nil nil)))
        (dolist (u (list 0.0d0 +half-turn+))
          (unless (find-if (lambda (corner) (and (eq face (corner-other corner)) (= u (corner-w corner)))) corners)
            (multiple-value-bind (other w opposite) (next-one face u)
              (when (and other (< 1d-5 (%vlen (%v- (%normal-at face u 0.5d0) (%normal-at other w (nth-value 1 (%face-place other (values (%face-point face u 0.5d0)))))))))
                (push (make-sheet-corner :one face :u u :other other :w w :opposite opposite) corners)))))))
    (values corners t)))

(defun %chained-round (edges)
  "EDGES as a loop that begins with the first of them as it goes; NIL when they are none."
  (let* ((loop (list (first edges))) (rest (rest edges)))
    (loop while rest
          do (let* ((end (redge-to (first loop))) (next (find-if (lambda (edge) (or (< (%vlen (%v- end (redge-from edge))) 1d-6) (< (%vlen (%v- end (redge-to edge))) 1d-6))) rest)))
               (unless next (return-from %chained-round nil))
               (setf rest (remove next rest :test #'eq))
               (push (if (< (%vlen (%v- end (redge-from next))) 1d-6) next (%reversed-redge next)) loop)))
    (and (< (%vlen (%v- (redge-to (first loop)) (redge-from (first (last loop))))) 1d-6) (nreverse loop))))

(defun %corner-of (corners face u)
  "(values CORNER WHETHER-FACE-IS-ITS-ONE) at the end U of FACE."
  (loop for corner in corners
        do (cond ((and (eq face (corner-one corner)) (= u (corner-u corner))) (return (values corner t)))
                 ((and (eq face (corner-other corner)) (= u (corner-w corner))) (return (values corner nil))))))

(defun %rim-at (corner first-p v)
  "What %RIM-CORNER gave for the height V of the face that is the one of CORNER, with FIRST-P, or of the other."
  (nth (round (if (and (not first-p) (corner-opposite corner)) (- 1 v) v)) (corner-rims corner)))

(defun %side-under-rim (face edge v ends rim uprights by)
  "The side on EDGE of the sheet, that of FACE at the height V, to RIM at the distance BY, between UPRIGHTS; its surface goes on to the angles ENDS."
  (let* ((from (min 0.0d0 (reduce #'min ends))) (to (max +half-turn+ (reduce #'max ends))) (count 64))
    (flet ((along (far) (flet ((at (part) (let ((u (+ from (* part (- to from))))) (%v+ (values (%bent-point face u v)) (%v* far (%normal-at face u v))))))
                          (%scurve-of-nodes (loop for i to count for part = (/ i (float count 1.0d0)) collect (list part (at part) (%way-of-places #'at part 0.0d0 1.0d0 nil 1d-4))))))
           (out (part) (%vunit (%cross-product (%redge-way edge part) (%surface-normal face (%redge-at edge part))))))
      (let ((away (out 1/2)) (one (along 0.0d0)) (other (along by))
            (loops (list (or (%chained-round (list* (if (plusp by) edge (%reversed-redge edge)) rim uprights)) (throw 'no-farther-face nil)))))
        (if (every (lambda (point) (< (abs (%dot-product away (%v- point (redge-from edge)))) 1d-8)) (append (coerce (scurve-points one) 'list) (coerce (scurve-points other) 'list)))
            (%plane-face (redge-from edge) away loops)
            (%bent-side-of-thick (list one other) away loops))))))

(defun %sheet-with-corners-made-thick (faces by corners)
  "The faces of the solid that the bent FACES with CORNERS are when they are BY thick, and those at that distance; NIL when there is none."
  (catch 'no-farther-face
    (dolist (corner corners)
      (setf (corner-rims corner)
            (loop for v in '(0.0d0 1.0d0) collect (%rim-corner (corner-one corner) (corner-u corner) (corner-other corner) (corner-w corner) v by))))
    (let ((all (loop for face in faces append (%sheet-edges face))) (news '()) (there '()) (sides '()) (angles (list 0.0d0 +half-turn+)))
      ;; the surfaces at the distance, as far as they go on until they meet
      (dolist (face faces)
        (let ((ends (loop for u in angles
                          collect (multiple-value-bind (corner first-p) (%corner-of corners face u)
                                    (when corner
                                      (let ((known (make-hash-table :test 'eql)) (u u) (other (if first-p (corner-other corner) (corner-one corner)))
                                            (w (if first-p (corner-w corner) (corner-u corner))))
                                        (lambda (v) (values (or (gethash v known) (setf (gethash v known) (values (%mitre-place face u other w v by)))) v))))))))
          (push (list face (or (%bent-face-farther face by ends) (throw 'no-farther-face nil)) ends) news)))
      (setf news (nreverse news))
      (dolist (corner corners)
        (destructuring-bind (low high) (corner-rims corner)
          (setf (corner-edge corner) (%straightened (%lofted-line (second (assoc (corner-one corner) news)) (corner-u corner) (sixth low) (sixth high))))))
      (loop for (face new ends) in news
            do (flet ((angle (v u)
                        ;; the angle on NEW of the one on FACE
                        (let ((from (if (first ends) (values (funcall (first ends) v)) 0.0d0)) (to (if (second ends) (values (funcall (second ends) v)) +half-turn+)))
                          (* +half-turn+ (/ (- u from) (- to from)))))
                      (along-p (edge v) (every (lambda (place) (< (abs (- (second place) v)) 1d-6)) (%places-on-face edge face))))
                 (let ((loop-edges '()) (first nil))
                   (dolist (v '(0.0d0 1.0d0))
                     (let ((edge (or (find-if (lambda (edge) (along-p edge v)) (first (sface-loops face))) (throw 'no-farther-face nil))) (reached '()) (tips '()) (uprights '()))
                       (dolist (u angles)
                         (multiple-value-bind (corner first-p) (%corner-of corners face u)
                           (if (null corner)
                               (let ((from (values (%face-point face u v))))
                                 (push u reached) (push (%line-redge from (%v+ from (%v* by (%normal-at face u v)))) uprights))
                               (destructuring-bind (longer upright piece rim-u rim-w end-v &optional tip-u) (%rim-at corner first-p v)
                                 (declare (ignore end-v))
                                 (push (if first-p rim-u rim-w) reached)
                                 (push upright uprights)
                                 (when piece (if (eq longer face) (progn (push piece uprights) (push tip-u tips)) (push piece loop-edges)))))))
                       (destructuring-bind (to from) reached
                         (let ((a (angle v from)) (b (angle v to)))
                           (let ((rim (%straightened (%curve-on-face new (lambda (part) (list (+ (* (- 1 part) a) (* part b)) v)) 64))))
                             (if (zerop v)
                                 (let ((places (%places-on-face edge face))) (setf first (if (< (first (first places)) (first (first (last places)))) rim (%reversed-redge rim))))
                                 (push rim loop-edges))
                             (push (%side-under-rim face edge v (append tips reached) rim uprights by) sides))))))
                   (dolist (u angles)
                     (let ((corner (%corner-of corners face u))
                           (edge (find-if (lambda (edge) (every (lambda (place) (< (abs (- (first place) u)) 1d-5)) (%places-on-face edge face))) (first (sface-loops face)))))
                       (unless edge (throw 'no-farther-face nil))
                       (if corner
                           (push (corner-edge corner) loop-edges)
                           (multiple-value-bind (other curves) (%bent-edge-farther edge face new)
                             (push other loop-edges)
                             (when (= 1 (count edge all :test #'%same-redge-p))
                               (push (or (%side-of-thick edge other face by curves) (throw 'no-farther-face nil)) sides))))))
                   (setf (sface-loops new) (list (or (%chained-round (cons first loop-edges)) (throw 'no-farther-face nil))))
                   (push new there))))
      (setf there (nreverse there))
      (let ((solid (append (if (plusp by) there faces) (mapcar #'%face-from-behind (if (plusp by) faces there)) (nreverse sides))))
        (when (%closed-faces-p solid) (values solid there))))))
