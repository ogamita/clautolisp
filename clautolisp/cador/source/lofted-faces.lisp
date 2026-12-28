;;;; lofted-faces.lisp -- the smooth sides that LOFT makes through three sections or more, and between two that it leaves upright.
;;;;
;;;; Measured on 2026-12-28 on AutoCAD 2022, whose files say it all, and BricsCAD V25: probes/sunset/probe-smooth-lofts.lsp. A place on every
;;;; section goes over to the same place on the next one along a cubic. The sections are as far from each other as they are at the mean of 14
;;;; places on each of their edges, and the way through one of them is that of the parabola through it and the two beside.

(in-package #:clautolisp.cador)

;;; The OVER of a :LOFTED face is a vector of rails (V CURVE WAYS): V goes from 0 to 1, CURVE is a SPACE-CURVE, and WAYS another one with the same
;;; places: how fast the points of the surface go there when V grows. CURVE of the first one is the PROFILE.

(defun %curve-sum (&rest terms)
  "The curve that is the sum of TERMS, each (FACTOR CURVE), whose places are the same."
  (flet ((sum (of)
           (apply #'map 'simple-vector (lambda (&rest vectors) (reduce #'%v+ (loop for vector in vectors for (factor) in terms collect (%v* factor vector))))
                  (mapcar (lambda (term) (funcall of (second term))) terms))))
    (let ((first (second (first terms))))
      (make-space-curve :places (scurve-places first) :points (sum #'scurve-points) :ways (sum #'scurve-ways) :closed (scurve-closed first)))))

(defun %parabola-ways (places curves)
  "The WAYS of the rails that are at PLACES and go along CURVES: at each one those of the parabola through it and the ones beside, at the ends
of the same one as next to it. Of two, those of the lines between."
  (let ((chords (loop for (from to) on places for (one other) on curves while to
                      collect (let ((size (- to from))) (%curve-sum (list (/ -1 size) one) (list (/ size) other)))))
        (sizes (loop for (from to) on places while to collect (- to from))))
    (if (null (rest chords))
        (list (first chords) (first chords))
        (let ((inner (loop for (before after) on sizes for (one other) on chords while after
                           collect (%curve-sum (list (/ after (+ before after)) one) (list (/ before (+ before after)) other)))))
          (append (list (%curve-sum (list 2 (first chords)) (list -1 (first inner)))) inner
                  (list (%curve-sum (list 2 (first (last chords))) (list -1 (first (last inner))))))))))

(defun %same-way-everywhere (curve way)
  "The ways of a rail along CURVE that are all WAY."
  (let ((count (length (scurve-places curve))))
    (make-space-curve :places (scurve-places curve) :points (make-array count :initial-element way) :ways (make-array count :initial-element '(0.0d0 0.0d0 0.0d0))
                      :closed (scurve-closed curve))))

(defun %lofted-face (places curves ways front)
  "The :LOFTED surface, without loops, with the rails that are at PLACES, along CURVES in step with each other, with WAYS."
  (let* ((profile (first curves)) (way (%v- (svref (scurve-points (first (last curves))) 0) (svref (scurve-points profile) 0)))
         (axis (if (< (%vlen way) 1d-12) '(0.0d0 0.0d0 1.0d0) (%vunit way))))
    (make-solid-face :kind :lofted :centre (svref (scurve-points profile) 0) :axis axis :major (%plane-u axis) :profile profile :front front
                     :over (map 'simple-vector #'list places curves ways))))

(defun %tip-p (face above)
  "Whether the sides of the :LOFTED FACE go to a point, at V = 1 when ABOVE, else at V = 0."
  (let* ((rails (sface-over face)) (points (scurve-points (second (svref rails (if above (1- (length rails)) 0))))) (first (svref points 0)))
    (every (lambda (point) (< (%vlen (%v- point first)) 1d-9)) points)))

(defun %rails-mapped (rails point vector)
  (map 'simple-vector (lambda (rail) (destructuring-bind (place curve ways) rail (list place (%scurve-mapped curve point vector) (%scurve-mapped ways vector vector)))) rails))

(defun %rails-reversed (rails)
  "RAILS with their curves the other way."
  (map 'simple-vector (lambda (rail) (destructuring-bind (place curve ways) rail (list place (%scurve-reversed curve) (%scurve-reversed ways)))) rails))

;;; What is asked most often, on plain numbers: the SEEN of a :LOFTED face.

(deftype numbers () '(simple-array double-float (*)))

(defstruct (lofted-table (:conc-name ltable-))
  "PLACES of the nodes of the curves; HEIGHTS of the rails; DATA: for each rail and each node on it the point, its way, how fast it goes across and the
way of that, 12 numbers; TURN, U at the end; LOW and HIGH, the V that a place is looked for between, just short of a point that the sides go to; RING whether it is closed; GRID with its COLUMNS and ROWS, and SPOTS, U V X Y Z of each place on it."
  (places nil :type numbers) (heights nil :type numbers) (data nil :type numbers) (turn 0.0d0 :type double-float)
  (low -0.25d0 :type double-float) (high 1.25d0 :type double-float) ring corner (columns 0 :type fixnum) (rows 0 :type fixnum) grid speeds
  (spots (make-array 0 :element-type 'double-float) :type numbers))

(defun %numbers (list) (coerce (mapcar (lambda (number) (float number 1.0d0)) list) 'numbers))

(defun %lofted-table (face)
  "The table of the :LOFTED FACE, which is made once."
  (or (sface-seen face)
      (let* ((rails (sface-over face)) (places (scurve-places (sface-profile face))) (count (length places)) (ring (%ring-profile-p face))
             (data (make-array (* 12 count (length rails)) :element-type 'double-float)) (at 0))
        (loop for (nil curve ways) across rails
              do (dotimes (i count)
                   (dolist (vectors (list (scurve-points curve) (scurve-ways curve) (scurve-points ways) (scurve-ways ways)))
                     (dolist (x (svref vectors i)) (setf (aref data at) (float x 1.0d0)) (incf at)))))
        (setf (sface-seen face)
              (make-lofted-table :places (%numbers (coerce places 'list)) :heights (%numbers (map 'list #'first rails)) :data data
                                 :low (if (%tip-p face nil) 1d-9 -0.25d0) :high (if (%tip-p face t) (- 1 1d-9) 1.25d0)
                                 :ring ring :corner (and ring (not (%smooth-end-p (sface-profile face)))) :turn (if ring +turn+ +half-turn+))))))

(defun %interval-of (numbers at)
  "The number of the one of the ordered NUMBERS that the piece with AT begins at."
  (declare (type numbers numbers) (type double-float at) (optimize speed (safety 1)))
  (let ((low 0) (high (1- (length numbers))))
    (declare (type fixnum low high))
    (loop while (< 1 (- high low)) do (let ((middle (ash (+ low high) -1))) (if (< at (aref numbers middle)) (setf high middle) (setf low middle))))
    low))

(defun %lofted-numbers (table u v out)
  "The point of the surface of TABLE at U and V, its way along U, and along V, nine numbers, to OUT. Beyond its ends it goes straight on."
  (declare (type lofted-table table) (type double-float u v) (type numbers out) (optimize speed (safety 1)))
  (let* ((places (ltable-places table)) (heights (ltable-heights table)) (data (ltable-data table)) (count (length places)) (turn (ltable-turn table))
         (rate (/ (aref places (1- count)) turn))
         (at (* rate (if (and (ltable-ring table) (not (<= 0.0d0 u turn))) (mod u turn) u)))
         (piece (%interval-of places at)) (from (aref places piece)) (size (- (aref places (1+ piece)) from))
         (s (/ (- at from) size)) (s2 (* s s)) (s3 (* s2 s))
         (a (+ (* 2 s3) (* -3 s2) 1)) (b (* size (+ s3 (* -2 s2) s))) (c (- (* 3 s2) (* 2 s3))) (d (* size (- s3 s2)))
         (da (* rate (/ (* 6 (- s2 s)) size))) (db (* rate (+ (* 3 s2) (* -4 s) 1))) (dd (* rate (- (* 3 s2) (* 2 s))))
         (rail (%interval-of heights v)) (low (aref heights rail)) (tall (- (aref heights (1+ rail)) low)) (last (aref heights (1- (length heights))))
         (beyond (cond ((< v 0.0d0) v) ((< last v) (- v last)) (t 0.0d0)))
         (r (/ (- (- v beyond) low) tall)) (r2 (* r r)) (r3 (* r2 r))
         (e (+ (* 2 r3) (* -3 r2) 1)) (f (* tall (+ r3 (* -2 r2) r))) (g (- (* 3 r2) (* 2 r3))) (h (* tall (- r3 r2)))
         (de (/ (* 6 (- r2 r)) tall)) (df (+ (* 3 r2) (* -4 r) 1)) (dh (- (* 3 r2) (* 2 r)))
         (first (* 12 (+ piece (the fixnum (* rail count))))) (second (+ first (the fixnum (* 12 count)))))
    (declare (type fixnum piece rail count first second) (type double-float rate at from size s low tall last beyond r))
    (dotimes (axis 3)
      (flet ((along (base)
               (declare (type fixnum base))
               (let ((p (aref data (+ base axis))) (w (aref data (+ base axis 3))) (q (aref data (+ base axis 12))) (x (aref data (+ base axis 15))))
                 (values (+ (* a p) (* b w) (* c q) (* d x)) (+ (* da (- p q)) (* db w) (* dd x))))))
        (declare (inline along))
        (multiple-value-bind (p p-u) (along first)
          (multiple-value-bind (m m-u) (along (+ first 6))
            (multiple-value-bind (q q-u) (along second)
              (multiple-value-bind (n n-u) (along (+ second 6))
                (let ((way (+ (* de (- p q)) (* df m) (* dh n))) (way-u (+ (* de (- p-u q-u)) (* df m-u) (* dh n-u))))
                  (setf (aref out axis) (+ (* e p) (* f m) (* g q) (* h n) (* beyond way))
                        (aref out (+ 3 axis)) (+ (* e p-u) (* f m-u) (* g q-u) (* h n-u) (* beyond way-u))
                        (aref out (+ 6 axis)) way))))))))
    out))

(defun %lofted-values (face u v)
  "(values POINT ALONG-U ALONG-V) of the :LOFTED FACE. Beyond its ends it goes straight on."
  (let ((out (make-array 9 :element-type 'double-float)))
    (%lofted-numbers (%lofted-table face) (float u 1.0d0) (float v 1.0d0) out)
    (values (list (aref out 0) (aref out 1) (aref out 2)) (list (aref out 3) (aref out 4) (aref out 5)) (list (aref out 6) (aref out 7) (aref out 8)))))

(defun %lofted-grid (face)
  "(COLUMNS ROWS GRID): places (U V POINT) all over the :LOFTED FACE, those with the same V one after the other; kept once it is known."
  (let ((table (%lofted-table face)))
    (unless (ltable-grid table)
      (let* ((curve (sface-profile face)) (scale (%profile-scale face)) (parts (max 2 (ceiling 16 (%scurve-count curve)))) (rails (sface-over face))
             (us (append (loop for i below (%scurve-count curve)
                               append (loop with from = (svref (scurve-places curve) i) with to = (svref (scurve-places curve) (1+ i))
                                            for part below parts collect (* scale (+ from (* part (/ parts) (- to from))))))
                         (list (ltable-turn table))))
             (steps (max (if (< 32 (length rails)) 1 2) (ceiling 6 (1- (length rails)))))
             (vs (append (loop for i below (1- (length rails))
                               append (loop with from = (first (svref rails i)) with to = (first (svref rails (1+ i))) for part below steps collect (+ from (* part (/ steps) (- to from)))))
                         (list 1.0d0)))
             (grid (loop for v in vs append (loop for u in us collect (list u v (values (%lofted-values face u v)))))))
        (setf (ltable-columns table) (length us) (ltable-rows table) (length vs) (ltable-grid table) (coerce grid 'simple-vector)
              (ltable-spots table) (%numbers (loop for (u v point) in grid
                                                 ;; at a point that the sides go to all the angles are the same
                                                 when (< (ltable-low table) v (ltable-high table)) append (list* u v point))))))
    (list (ltable-columns table) (ltable-rows table) (ltable-grid table))))

(defun %lofted-nearest (table x y z)
  "(values U V) of the place on the surface of TABLE that is nearest to X Y Z."
  (declare (type lofted-table table) (type double-float x y z))
  (multiple-value-bind (u v far) (%lofted-nearest-from table x y z nil)
    (declare (type double-float far))
    ;; closed with a corner: the place may be on its other side
    (when (and (ltable-corner table) (< 1d-20 far))
      (dolist (start (list 0.0d0 (ltable-turn table)))
        (multiple-value-bind (w height farther) (%lofted-nearest-from table x y z start)
          (declare (type double-float farther))
          (when (< farther far) (setf u w v height far farther)))))
    (values u v)))

(defun %lofted-nearest-from (table x y z start)
  "%LOFTED-NEAREST, and the square of how far it is, looked for from the angle START on, or from the nearest of the places that are known."
  (declare (type lofted-table table) (type double-float x y z) (optimize speed (safety 1)))
  (let* ((spots (ltable-spots table)) (corner (ltable-corner table)) (ring (and (ltable-ring table) (not corner))) (turn (ltable-turn table)) (best 0) (least most-positive-double-float)
         (here (make-array 9 :element-type 'double-float)) (there (make-array 9 :element-type 'double-float)) (at 0.0d0) (up 0.0d0))
    (declare (type fixnum best) (type double-float least at up turn) (type numbers here there))
    (loop for i of-type fixnum from 0 below (length spots) by 5
          do (let* ((a (- x (aref spots (+ i 2)))) (b (- y (aref spots (+ i 3)))) (c (- z (aref spots (+ i 4)))) (far (+ (* a a) (* b b) (* c c))))
               (when (< far least) (setf least far best i))))
    (setf at (or (the (or null double-float) start) (aref spots best)) up (aref spots (1+ best)))
    (%lofted-numbers table at up here)
    (labels ((far (numbers) (declare (type numbers numbers))
               (let ((a (- x (aref numbers 0))) (b (- y (aref numbers 1))) (c (- z (aref numbers 2)))) (+ (* a a) (* b b) (* c c))))
             (within (u) (declare (type double-float u)) (if ring u (max 0.0d0 (min turn u))))
             (upwards (v) (declare (type double-float v)) (max (ltable-low table) (min (ltable-high table) v)))
             (sum (one other) (declare (type fixnum one other)) (+ (* (aref here one) (aref here other)) (* (aref here (+ one 1)) (aref here (+ other 1))) (* (aref here (+ one 2)) (aref here (+ other 2))))))
      (declare (inline far within upwards sum))
      (loop repeat 40
            do (let* ((a (- x (aref here 0))) (b (- y (aref here 1))) (c (- z (aref here 2))) (uu (sum 3 3)) (vv (sum 6 6)) (uv (sum 3 6))
                      (wu (+ (* a (aref here 3)) (* b (aref here 4)) (* c (aref here 5)))) (wv (+ (* a (aref here 6)) (* b (aref here 7)) (* c (aref here 8))))
                      (size (- (* uu vv) (* uv uv))) (du 0.0d0) (dv 0.0d0) (gap (far here)) (moved 0.0d0))
                 (declare (type double-float du dv moved))
                 (when (< size (* 1d-18 (max 1d-300 (* uu vv)))) (return))
                 (setf du (/ (- (* wu vv) (* wv uv)) size) dv (/ (- (* wv uu) (* wu uv)) size))
                 ;; on a border the other one goes on alone
                 (cond ((and (= (within (+ at du)) at) (plusp vv)) (setf du 0.0d0 dv (/ wv vv)))
                       ((and (= (upwards (+ up dv)) up) (plusp uu)) (setf dv 0.0d0 du (/ wu uu))))
                 ;; a step that goes too far is halved until it comes nearer
                 (loop with share of-type double-float = 1.0d0 repeat 20
                       do (let ((next (within (+ at (* share du)))) (next-up (upwards (+ up (* share dv)))))
                            (%lofted-numbers table next next-up there)
                            (when (or (<= (far there) gap) (< (+ (abs (- next at)) (abs (- next-up up))) 1d-13))
                              (setf moved (+ (abs (- next at)) (abs (- next-up up))) at next up next-up)
                              (rotatef here there)
                              (return))
                            (setf share (/ share 2))))
                 (when (< moved 1d-14) (return)))))
    (let ((a (- x (aref here 0))) (b (- y (aref here 1))) (c (- z (aref here 2)))) (values (if ring (mod at turn) at) (cond ((= up 1d-9 (ltable-low table)) 0.0d0) ((and (= up (ltable-high table)) (< up 1)) 1.0d0) (t up)) (+ (* a a) (* b b) (* c c))))))

(defun %lofted-place (face point)
  "(values U V) of the place on a :LOFTED FACE, which may go on beyond its ends, that is nearest to POINT."
  (%lofted-grid face)
  (destructuring-bind (x y z) point (%lofted-nearest (%lofted-table face) (float x 1.0d0) (float y 1.0d0) (float z 1.0d0))))

(defun %on-lofted-p (face point)
  "Whether the place on the surface of the :LOFTED FACE nearest to POINT is between its ends."
  (let ((v (nth-value 1 (%lofted-place face point)))) (<= -1d-9 v (+ 1 1d-9))))

(defun %between-its-ends-p (face)
  "Whether no edge of the :LOFTED FACE is beyond the ends of its surface."
  (loop for loop in (sface-loops face)
        always (loop for edge in loop
                     always (loop for part in '(0.0d0 0.37d0 0.74d0) always (< -1d-7 (nth-value 1 (%lofted-place face (%redge-at edge part))) (+ 1 1d-7))))))

(defun %whole-lofted-p (face)
  "Whether the loops of the :LOFTED FACE go along the ends of its surface only."
  (let ((loops (sface-loops face)) (last (if (%ring-profile-p face) nil +half-turn+)))
    (unless (and (sface-border face) (eq loops (car (sface-border face))))
      (setf (sface-border face)
            (cons loops
                  (and loops
                       (loop for loop in loops
                             always (loop for edge in loop
                                          always (or (%point-loop-p (list edge))
                                                     (flet ((places (part) (multiple-value-list (%lofted-place face (%redge-at edge part)))))
                                                       (let ((here (list (places 0.13d0) (places 0.5d0) (places 0.87d0))))
                                                         (or (every (lambda (place) (< (abs (second place)) 1d-6)) here) (every (lambda (place) (< (abs (- 1 (second place))) 1d-6)) here)
                                                             (and last (or (every (lambda (place) (< (abs (first place)) 1d-6)) here)
                                                                           (every (lambda (place) (< (abs (- last (first place))) 1d-6)) here)))))))))))))
    (cdr (sface-border face))))

(defun %lofted-speeds (face)
  "(values ALONG-U ALONG-V): how fast a point of the :LOFTED FACE goes at most along its two coordinates."
  (let ((table (%lofted-table face)))
    (values-list (or (ltable-speeds table)
                     (setf (ltable-speeds table)
                           (loop for (u v) across (third (%lofted-grid face)) for (nil du dv) = (multiple-value-list (%lofted-values face u v))
                                 maximize (%vlen du) into along-u maximize (%vlen dv) into along-v
                                 finally (return (list (* 1.15d0 along-u) (* 1.15d0 along-v)))))))))

(defun %lofted-line (face u from to)
  "The curve on the :LOFTED FACE from the height FROM to TO at the angle U."
  (let ((places (append (list from) (loop for (v) across (sface-over face) when (< (+ from 1d-9) v (- to 1d-9)) collect v) (list to))))
    (%scurve-of-nodes (loop for v in places collect (multiple-value-bind (point along-u along-v) (%lofted-values face u v) (declare (ignore along-u)) (list (- v from) point along-v))))))

(defun %straightened (curve)
  "The edge along CURVE: a line when it is one."
  (let* ((from (svref (scurve-points curve) 0)) (to (svref (scurve-points curve) (%scurve-count curve))) (way (%v- to from)) (size (%vlen way)))
    (if (and (< 1d-9 size)
             (let ((unit (%v* (/ size) way)))
               (and (every (lambda (point) (< (%vlen (%cross-product unit (%v- point from))) 1d-9)) (scurve-points curve))
                    (every (lambda (way) (and (plusp (%dot-product unit way)) (< (%vlen (%cross-product unit way)) (* 1d-9 (%vlen way))))) (scurve-ways curve)))))
        (%line-redge from to)
        (%curve-redge curve))))

(defun %lofted-line-hits (face from way)
  "The distances where the line of the unit vector WAY from FROM on meets the surface of the :LOFTED FACE."
  (destructuring-bind (across up ahead) (%plane-axes way)
    (declare (ignore ahead))
    (destructuring-bind (columns rows grid) (%lofted-grid face)
      (multiple-value-bind (fast-u fast-v) (%lofted-speeds face)
        (let ((found '()) (small (/ (max fast-u fast-v) 256)) (table (%lofted-table face)))
          (labels ((off (u v)
                     (multiple-value-bind (point du dv) (%lofted-values face u v)
                       (let ((out (%v- point from))) (values (%dot-product across out) (%dot-product up out) (%dot-product across du) (%dot-product up du) (%dot-product across dv) (%dot-product up dv)))))
                   (improve (u v du dv)
                     ;; the way of Newton; true when it ends at a place of the surface
                     (let ((u0 u) (v0 v))
                       (loop repeat 30
                             do (multiple-value-bind (x y xu yu xv yv) (off u v)
                                  (let ((size (- (* xu yv) (* xv yu))))
                                    (when (< (abs size) 1d-14) (return))
                                    (let ((a (/ (- (* xv y) (* yv x)) size)) (b (/ (- (* yu x) (* xu y)) size)))
                                      (incf u a) (incf v b)
                                      (when (or (< (* 4 du) (abs (- u u0))) (< (* 4 dv) (abs (- v v0)))) (return))
                                      (when (and (< (abs a) 1d-14) (< (abs b) 1d-14))
                                        (when (and (<= -1d-9 v (+ 1 1d-9)) (or (%ring-profile-p face) (<= -1d-9 u (+ +half-turn+ 1d-9))))
                                          (let ((far (%dot-product way (%v- (%lofted-values face u v) from))))
                                            (unless (some (lambda (known) (< (abs (- known far)) 1d-9)) found) (push far found)))
                                          (return t))
                                        (return))))))))
                   (beside-tip-p (v dv)
                     (or (and (plusp (ltable-low table)) (< (- v dv) 0.25d0)) (and (< (ltable-high table) 1) (< 0.75d0 (+ v dv)))))
                   (look (u v du dv)
                     ;; the part of the surface with the middle U V and half as wide as DU and DV
                     (multiple-value-bind (x y) (off u v)
                       (let ((reach (+ (* du fast-u) (* dv fast-v))))
                         (when (<= (sqrt (+ (* x x) (* y y))) reach)
                           (cond ((and (< reach small)
                                       ;; where the sides go to a point the angle goes far for a small step: what leads elsewhere is looked at in smaller parts
                                       (or (improve u v du dv) (not (beside-tip-p v dv)) (< reach (/ small 256)))))
                                 ((< (* dv fast-v) (* du fast-u)) (let ((du (/ du 2))) (look (- u du) v du dv) (look (+ u du) v du dv)))
                                 (t (let ((dv (/ dv 2))) (look u (- v dv) du dv) (look u (+ v dv) du dv)))))))))
            (loop for j below (1- rows)
                  do (loop for i below (1- columns)
                           do (let ((u0 (first (svref grid i))) (u1 (first (svref grid (1+ i)))) (v0 (second (svref grid (* j columns)))) (v1 (second (svref grid (* (1+ j) columns)))))
                                (look (/ (+ u0 u1) 2) (/ (+ v0 v1) 2) (/ (- u1 u0) 2) (/ (- v1 v0) 2))))))
          found)))))

(defun %lofted-far-points (face)
  "The points of the :LOFTED FACE where it is farthest along each axis, but for its edges."
  (destructuring-bind (columns rows grid) (%lofted-grid face)
    (declare (ignore rows))
    (loop for axis below 3
          append (loop for sign in '(1 -1)
                       append (let* ((best (reduce (lambda (a b) (if (< (* sign (nth axis (third a))) (* sign (nth axis (third b)))) b a)) grid)) (u (first best)) (v (second best))
                                     (du (/ (if (%ring-profile-p face) +turn+ +half-turn+) columns)) (dv 0.1d0))
                                (flet ((far (u v) (* sign (nth axis (values (%lofted-values face u v))))))
                                  (loop repeat 60
                                        do (let ((here (far u v)))
                                             (cond ((< here (far (+ u du) v)) (incf u du)) ((< here (far (- u du) v)) (decf u du))
                                                   ((and (<= (+ v dv) 1) (< here (far u (+ v dv)))) (incf v dv)) ((and (<= 0 (- v dv)) (< here (far u (- v dv)))) (decf v dv))
                                                   (t (setf du (/ du 2) dv (/ dv 2)))))
                                           (unless (%ring-profile-p face) (setf u (max 0.0d0 (min +half-turn+ u))))))
                                (let ((point (values (%lofted-values face u v))))
                                  (when (or (null (sface-loops face)) (funcall '%in-face-p face point)) (list point))))))))

;;; --- in a file: rows of controls, each one of the same spline along the profile, and the knots across ------------------------------------

(defun %lofted-sheet (face)
  "(values KNOTS CONTROLS-OF-THE-FIRST KNOTS-ACROSS OTHER-ROWS) of the :LOFTED FACE as a surface of degree 3 both ways, its normal to the outside."
  (let* ((rails (if (plusp (sface-front face)) (sface-over face) (%rails-reversed (sface-over face)))) (last (1- (length rails))) (rows '()))
    (loop for i to last for (place curve ways) = (svref rails i)
          do (flet ((beside (far) (push (%scurve-controls (%curve-sum (list 1 curve) (list (/ far 3) ways))) rows)))
               (when (= i 0) (push (%scurve-controls curve) rows))
               (when (< 0 i) (beside (- (first (svref rails (1- i))) place)))
               (when (< i last) (beside (- (first (svref rails (1+ i))) place)))
               (when (= i last) (push (%scurve-controls curve) rows))))
    (setf rows (nreverse rows))
    (let ((curve (second (svref rails 0))))
      (values (loop with last = (%scurve-count curve) for i to last collect (list (svref (scurve-places curve) i) (if (< 0 i last) 2 3)))
              (first rows)
              (loop for i to last collect (list (first (svref rails i)) (if (< 0 i last) 2 3)))
              (rest rows)))))

(defun %lofted-face-of-sheet (sheet point vector front)
  "The :LOFTED surface of SHEET, (:LOFTED NIL SPLINE KNOTS-ACROSS ROWS LOW HIGH) as a file has it, through the functions POINT and VECTOR; NIL when
it is not smooth."
  (destructuring-bind (spline across rows) (subseq sheet 2 5)
    (destructuring-bind (degree closure knots controls weights fit) (rest spline)
      (declare (ignore fit))
      (when (and (= 3 degree) (null weights))
        (let* ((low (first (first across))) (size (- (first (first (last across))) low)) (rows (cons controls rows)) (places (mapcar #'first knots))
               (columns (apply #'mapcar (lambda (&rest column) (or (clautolisp.drawing:acis-spline-function 3 across column nil) (return-from %lofted-face-of-sheet nil))) rows)))
          (flet ((curve (controls)
                   (let ((function (or (clautolisp.drawing:acis-spline-function degree knots controls nil) (return-from %lofted-face-of-sheet nil))))
                     (%scurve-of-nodes (loop for at in places collect (multiple-value-bind (point way) (funcall function at) (list at point way))) :closed (plusp closure)))))
            (let ((rails (loop for (before (v)) on (cons nil (butlast across 0)) while v
                               collect (let ((values (mapcar (lambda (column) (multiple-value-list (funcall column v))) columns)))
                                         ;; from both sides the same way
                                         (when (and before (< v (first (first (last across)))))
                                           (loop for column in columns for (nil way) in values
                                                 do (let ((from (nth-value 1 (funcall column (- v (* 1d-7 (- v (first before))))))))
                                                      (unless (< (%vlen (%v- way from)) (* 1d-3 (+ 1 (%vlen way)))) (return-from %lofted-face-of-sheet nil)))))
                                         (list (/ (- v low) size) (curve (mapcar #'first values)) (curve (mapcar (lambda (value) (%v* size (second value))) values)))))))
              (let ((rails (%rails-mapped (coerce rails 'simple-vector) point vector)))
                (%lofted-face (map 'list #'first rails) (map 'list #'second rails) (map 'list #'third rails) front)))))))))
