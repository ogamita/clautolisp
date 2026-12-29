;;;; smooth-curves.lisp -- ellipses and splines: the evaluation of their points and derivatives,
;;;; and what vlax-curve-* need of them that takes a numerical search.
;;;; Measured in AutoCAD 2022, BricsCAD V25.2 and V27.1 (the two BricsCAD agree):
;;;; probes/sunset/probe-curve-ellipse-spline.lsp and probe-curve-spline-off-point.lsp.

(in-package #:clautolisp.autolisp-host)

;;; --- Evaluation -----------------------------------------------------------------------------
;;;
;;; A curve is (values FUNCTION BREAKS NORMAL CLOSED-P). FUNCTION gives, at a parameter of a
;;; piece, the point and the two first derivatives; outside the piece it goes on with the same
;;; polynomial, as the products do.

(defun %cg-cross (a b)
  (destructuring-bind (ax ay az) a
    (destructuring-bind (bx by bz) b
      (list (- (* ay bz) (* az by)) (- (* az bx) (* ax bz)) (- (* ax by) (* ay bx))))))

(defun %cg-values (dxf code)
  (loop for pair in dxf when (and (consp pair) (eql code (car pair))) collect (cdr pair)))

(defun de-boor (u span degree knots controls)
  "The point at U, in the knots SPAN and SPAN + 1, of the B-spline of the CONTROLS, a vector."
  (let ((d (make-array (1+ degree))))
    (dotimes (j (1+ degree)) (setf (aref d j) (aref controls (+ j (- span degree)))))
    (loop for r from 1 to degree
          do (loop for j from degree downto r
                   for low = (aref knots (+ j (- span degree)))
                   for high = (aref knots (+ j 1 (- span r)))
                   for a = (/ (- u low) (- high low))
                   do (setf (aref d j) (%cg+ (%cg* (aref d (1- j)) (- 1 a)) (%cg* (aref d j) a)))))
    (aref d degree)))

(defun ellipse-curve (dxf)
  "The curve of an ELLIPSE; its four pieces are separated by parameters."
  (let* ((center (%cg-v (%cg-ref dxf 10))) (major (%cg-v (%cg-ref dxf 11)))
         (normal (%cg-unit (%cg-v (or (%cg-ref dxf 210) '(0 0 1)))))
         (minor (%cg* (%cg-cross normal major) (%cg-d (or (%cg-ref dxf 40) 1))))
         (from (%cg-d (or (%cg-ref dxf 41) 0))) (to (%cg-d (or (%cg-ref dxf 42) +two-pi+))))
    (when (<= to from) (incf to +two-pi+))
    (flet ((mix (a b) (%cg+ (%cg* major a) (%cg* minor b))))
      (values (lambda (u piece)
                (declare (ignore piece))
                (let ((c (cos u)) (s (sin u)))
                  (values (%cg+ center (mix c s)) (mix (- s) c) (mix (- c) (- s)))))
              (loop for i to 4 collect (+ from (* i 1/4 (- to from))))
              normal
              (>= (- to from) (- +two-pi+ 1d-9))))))

(defun %spline-derivative (controls knots degree)
  "(values CONTROLS KNOTS) of the derivative."
  (values (coerce (loop for i below (1- (length controls))
                        for width = (- (aref knots (+ i degree 1)) (aref knots (1+ i)))
                        collect (if (zerop width)
                                    (%cg* (aref controls i) 0)
                                    (%cg* (%cg- (aref controls (1+ i)) (aref controls i))
                                          (/ degree width))))
                  'vector)
          (subseq knots 1 (1- (length knots)))))

(defun %plane-of-points (points normal)
  "NORMAL when POINTS are in a plane it is the normal of, the normal of theirs, or NIL."
  (flet ((flat-p (n) (every (lambda (p) (< (abs (%cg-dot n (%cg- p (first points))))
                                           (* 1d-9 (+ 1 (%cg-len p)))))
                            points)))
    (if (flat-p normal)
        normal
        (let ((n (loop with a = (first points)
                       for (b c) on (rest points) while c
                       for cross = (%cg-cross (%cg- b a) (%cg- c a))
                       when (> (%cg-len cross) 1d-12) return (%cg-unit cross))))
          (and n (flat-p n) n)))))

(defun spline-curve (dxf)
  "The curve of a SPLINE; the normal is NIL when it is not in a plane. NIL without control points."
  (let* ((degree (or (%cg-ref dxf 71) 3)) (points (mapcar #'%cg-v (%cg-values dxf 10)))
         (weights (or (mapcar #'%cg-d (%cg-values dxf 41)) (mapcar (constantly 1.0d0) points)))
         (controls (coerce (loop for p in points for w in weights
                                 collect (append (%cg* p w) (list w)))
                           'vector))
         (knots (coerce (mapcar #'%cg-d (%cg-values dxf 40)) 'vector))
         (last (- (length knots) degree 1)))
    (when (and (> (length controls) degree) (= last (length controls)))
      (multiple-value-bind (controls1 knots1) (%spline-derivative controls knots degree)
        (multiple-value-bind (controls2 knots2)
            (if (> degree 1) (%spline-derivative controls1 knots1 (1- degree)) (values nil nil))
          (values
           (lambda (u span)
             (destructuring-bind (p p1 p2)
                 (list (de-boor u span degree knots controls)
                       (de-boor u (1- span) (1- degree) knots1 controls1)
                       (if controls2
                           (de-boor u (- span 2) (- degree 2) knots2 controls2)
                           (list 0.0d0 0.0d0 0.0d0 0.0d0)))
               (flet ((part (v) (subseq v 0 3)))
                 (let* ((w (fourth p)) (c (%cg* (part p) (/ w)))
                        (c1 (%cg* (%cg- (part p1) (%cg* c (fourth p1))) (/ w)))
                        (c2 (%cg* (%cg- (part p2) (%cg+ (%cg* c1 (* 2 (fourth p1)))
                                                        (%cg* c (fourth p2))))
                                  (/ w))))
                   (values c c1 c2)))))
           (loop for span from degree below last
                 for a = (aref knots span) for b = (aref knots (1+ span))
                 when (< a b) collect (list a b span))
           (%plane-of-points points (%cg-unit (%cg-v (or (%cg-ref dxf 210) '(0 0 1)))))
           (logtest 1 (or (%cg-ref dxf 70) 0))))))))

(defun curve-pieces (breaks)
  "The pieces (FROM TO SPAN) of the BREAKS, which may be parameters."
  (if (consp (first breaks)) breaks (loop for (a b) on breaks while b collect (list a b nil))))

;;; --- The descriptor ---------------------------------------------------------------------------

(defun %make-smooth-curve (kind dxf product)
  "The descriptor of an ELLIPSE or a SPLINE, or NIL."
  (multiple-value-bind (function breaks normal closed)
      (if (eq kind :ellipse)
          (and (%cg-ref dxf 10) (%cg-ref dxf 11) (ellipse-curve dxf))
          (spline-curve dxf))
    (let ((pieces (and function (curve-pieces breaks))))
      (when pieces
        (let ((from (first (first pieces))) (to (second (first (last pieces)))))
          (list :type :smooth :kind kind :product product :function function :pieces pieces
                :from from :to to :normal normal
                :closed (or closed
                            (and (eq kind :spline)
                                 (< (%cg-dist (funcall function from (third (first pieces)))
                                              (funcall function to (third (first (last pieces)))))
                                    1d-9)))))))))

(defun %smooth-ellipse-p (curve) (eq :ellipse (getf curve :kind)))

(defun %smooth-piece (curve param)
  "The piece of PARAM; the first or the last one outside the curve."
  (let ((pieces (getf curve :pieces)))
    (or (find param pieces :key #'second :test #'<) (first (last pieces)))))

(defun %smooth-value (curve param)
  "(values POINT FIRST SECOND) at PARAM, also outside the curve."
  (funcall (getf curve :function) param (third (%smooth-piece curve param))))

;;; --- Lengths ------------------------------------------------------------------------------------

(defparameter *gauss-nodes*
  ;; of the Legendre polynomial of degree 10, by symmetry
  '((0.1488743389816312d0 0.2955242247147529d0) (0.4333953941292472d0 0.2692667193099963d0)
    (0.6794095682990244d0 0.2190863625159820d0) (0.8650633666889845d0 0.1494513491505806d0)
    (0.9739065285171717d0 0.0666713443086881d0))
  "(NODE WEIGHT)")

(defun %integral (function from to)
  "The integral of FUNCTION, halved until two halves agree with the whole."
  (labels ((gauss (a b)
             (let ((middle (/ (+ a b) 2)) (half (/ (- b a) 2)))
               (* half (loop for (node weight) in *gauss-nodes*
                             sum (* weight (+ (funcall function (+ middle (* half node)))
                                              (funcall function (- middle (* half node)))))))))
           (refine (a b whole depth)
             (let* ((middle (/ (+ a b) 2)) (left (gauss a middle)) (right (gauss middle b)))
               (if (or (zerop depth)
                       (<= (abs (- (+ left right) whole)) (* 1d-13 (+ 1d-3 (abs whole)))))
                   (+ left right)
                   (+ (refine a middle left (1- depth)) (refine middle b right (1- depth)))))))
    (if (= from to) 0.0d0 (refine from to (gauss from to) 24))))

(defun %smooth-run (curve piece from to)
  "The length from the parameter FROM to TO on the polynomial of PIECE."
  (let ((function (getf curve :function)))
    (%integral (lambda (u) (%cg-len (nth-value 1 (funcall function u (third piece))))) from to)))

(defun %smooth-dist-at-param (curve param)
  "The length from the start to PARAM; outside, the nearest end (both products)."
  (let ((param (max (getf curve :from) (min param (getf curve :to)))))
    (loop with length = 0.0d0
          for piece in (getf curve :pieces)
          for (from to) = piece
          while (< from param)
          do (incf length (%smooth-run curve piece from (min param to)))
          finally (return length))))

(defun %param-after (curve piece from dist)
  "The parameter at DIST, of either sign, after FROM on the polynomial of PIECE."
  (let ((function (getf curve :function)) (sign (if (minusp dist) -1 1))
        (goal (abs dist)) (low 0.0d0) (high nil) (step nil))
    (flet ((speed (offset)
             (%cg-len (nth-value 1 (funcall function (+ from (* sign offset)) (third piece)))))
           (over (offset) (- (abs (%smooth-run curve piece from (+ from (* sign offset)))) goal)))
      (setf step (let ((speed (speed 0.0d0)))
                   (if (> speed 1d-9) (/ goal speed) (- (second piece) (first piece)))))
      (loop repeat 200
            for error = (over step)
            do (if (plusp error) (setf high step) (setf low step))
               (when (<= (abs error) (* 1d-14 (+ 1 goal))) (return))
               ;; a rational curve has an end at infinity: BricsCAD answers 1e20
               (when (and (null high) (> step 1d20)) (setf step 1d20) (return))
               ;; Newton, kept between the bounds
               (let* ((speed (speed step))
                      (next (if (> speed 1d-12) (- step (/ error speed)) -1)))
                 (setf next (cond ((and (null high) (> next low)) (min next (* 4 (max step 1d-6))))
                                  ((null high) (* 2 (max step 1d-6)))
                                  ((< low next high) next)
                                  (t (/ (+ low high) 2))))
                 (when (= next step) (return))
                 (setf step next)))
      (+ from (* sign step)))))

(defun %smooth-param-at-dist (curve dist)
  "The curve goes on past its ends; but AutoCAD answers 0 for a spline, whatever its first
parameter, and goes round an ellipse, as BricsCAD does when the ellipse is complete."
  (let* ((pieces (getf curve :pieces)) (length (%smooth-dist-at-param curve (getf curve :to)))
         (slack (* 1d-10 (max 1 length))) (ellipse (%smooth-ellipse-p curve))
         (bricscad (%bricscad-p curve)))
    (cond ((<= (abs (- dist length))
               ;; a complete ellipse begins again at once: 1e-9 after its end the parameter is 0
               (if (and ellipse (getf curve :closed)) (* 1d-14 (max 1 length)) slack))
           (getf curve :to))
          ((<= (abs dist) slack) (getf curve :from))
          ((< 0 dist length)
           (loop for piece in pieces
                 for run = (%smooth-run curve piece (first piece) (second piece))
                 when (or (<= dist run) (eq piece (first (last pieces))))
                   return (min (second piece) (%param-after curve piece (first piece) dist))
                 do (decf dist run)))
          ((and (not ellipse) (not bricscad)) 0.0d0)
          ((minusp dist) (%param-after curve (first pieces) (getf curve :from) dist))
          (t (let ((over (- dist length)))
               (when ellipse
                 (let* ((from (getf curve :from)) (piece (first pieces)))
                   (multiple-value-bind (turns rest)
                       (floor dist (* 2 (%smooth-run curve piece from (+ from pi))))
                     (when (plusp turns)
                       (return-from %smooth-param-at-dist
                         (+ (%param-after curve piece from rest)
                            (if (and bricscad (not (getf curve :closed)))
                                (* turns +two-pi+)
                                0)))))))
               (%param-after curve (first (last pieces)) (getf curve :to) over))))))

;;; --- The closest point --------------------------------------------------------------------------

(defun %smooth-closest (curve pt &key extend normal)
  "(values POINT PARAM) of the point of CURVE nearest PT: the first one of several. With EXTEND
an arc of ellipse is a whole one; a spline does not go on. With NORMAL the distances are those
seen along it."
  (let* ((function (getf curve :function)) (best nil) (best-param nil) (best-distance nil)
         (pieces (getf curve :pieces)) (normal (and normal (%cg-unit normal))))
    (when (and extend (%smooth-ellipse-p curve) (not (getf curve :closed)))
      (let ((from (getf curve :from)))
        (setf pieces (loop for i below 4 collect (list (+ from (* i pi 1/2))
                                                       (+ from (* (1+ i) pi 1/2)) nil)))))
    (labels ((flat (v) (if normal (%cg- v (%cg* normal (%cg-dot v normal))) v))
             (try (u span)
               (let* ((point (values (funcall function u span)))
                      (distance (%cg-len (flat (%cg- point pt)))))
                 (when (or (null best) (< distance (- best-distance 1d-12)))
                   (setf best point best-param u best-distance distance))))
             (slope (u span)
               (multiple-value-bind (point first) (funcall function u span)
                 (%cg-dot (flat (%cg- point pt)) first))))
      (loop for (from to span) in pieces
            for count = (if (%smooth-ellipse-p curve) 16 32)
            do (flet ((at (i) (if (= i count) to (+ from (* (- to from) (/ i count))))))
                 (try from span)
                 (loop with a = from with slope-a = (slope from span)
                       for i from 1 to count
                       for b = (at i) for slope-b = (slope b span)
                       ;; the distance stops decreasing in between
                       do (when (and (minusp slope-a) (>= slope-b 0))
                            (let ((low a) (high b))
                              (loop repeat 60
                                    for middle = (/ (+ low high) 2)
                                    while (< low middle high)
                                    do (if (minusp (slope middle span))
                                           (setf low middle)
                                           (setf high middle)))
                              (try (/ (+ low high) 2) span)))
                          (setf a b slope-a slope-b))
                 (try to span))))
    (values best best-param)))

;;; --- The area -----------------------------------------------------------------------------------

(defun %smooth-area (curve &optional (parts (getf curve :pieces)))
  "The area between the curve, or the PARTS of its pieces, and its chord; NIL when it is not in
a plane. What is on one side of the chord is taken from what is on the other."
  (let ((normal (getf curve :normal)) (function (getf curve :function))
        (origin (%smooth-value curve (getf curve :from))))
    (and normal
         (abs (/ (loop for (from to span) in parts
                       sum (%integral (lambda (u)
                                        (multiple-value-bind (point first) (funcall function u span)
                                          (%cg-dot normal (%cg-cross (%cg- point origin) first))))
                                      from to))
                 2)))))

(defun curve-area-of-sides (curve)
  "As CURVE-AREA for a SPLINE, but with the areas on both sides of the chord added: the
property Area on AutoCAD."
  (let* ((normal (getf curve :normal)) (function (getf curve :function))
         (origin (%smooth-value curve (getf curve :from)))
         (chord (%cg- (%smooth-value curve (getf curve :to)) origin)))
    (cond ((null normal) nil)
          ((or (getf curve :closed) (< (%cg-len chord) 1d-9)) (%smooth-area curve))
          (t (let ((across (%cg-unit (%cg-cross normal chord))) (total 0) (parts '()) (count 32))
               (loop for (from to span) in (getf curve :pieces)
                     do (flet ((side (u) (%cg-dot across (%cg- (values (funcall function u span)) origin))))
                          (loop with start = from
                                for i from 1 to count
                                for a = (+ from (* (- to from) (/ (1- i) count)))
                                for b = (+ from (* (- to from) (/ i count)))
                                do (when (< (* (side a) (side b)) 0)
                                     (loop repeat 60
                                           with sign = (signum (side a))
                                           for middle = (/ (+ a b) 2)
                                           while (< a middle b)
                                           do (if (= sign (signum (side middle)))
                                                  (setf a middle)
                                                  (setf b middle)))
                                     (push (list start a span) parts)
                                     (incf total (%smooth-area curve parts))
                                     (setf parts '() start a))
                                finally (push (list start to span) parts))))
               (+ total (%smooth-area curve parts)))))))
