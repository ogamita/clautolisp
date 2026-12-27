;;;; command-blend.lisp -- BLEND: the spline between the ends of two open curves.
;;;; Measured on AutoCAD 2022, which alone has it: probes/sunset/probe-align-and-blend.lsp and -2.lsp.

(in-package #:clautolisp.cador)

(defun %blend-end (host entity pick)
  "(values POINT WAY BEND) of the end of the open curve ENTITY that is nearest to PICK: WAY is the unit vector that
goes on after it, BEND its vector of curvature. NIL when ENTITY has no end."
  (let ((curve (%curve-of host entity)))
    (when (and curve (not (clautolisp.autolisp-host:curve-closed-p curve))
               (not (member (entity-handle-kind entity) '(:ray :xline))))
      (let* ((from (clautolisp.autolisp-host:curve-start-param curve))
             (to (clautolisp.autolisp-host:curve-end-param curve))
             (first (clautolisp.autolisp-host:curve-point-at-param curve from))
             (last (clautolisp.autolisp-host:curve-point-at-param curve to))
             (at-end (or (null pick) (<= (%distance-2d pick last) (%distance-2d pick first))))
             (at (if at-end to from))
             (way (clautolisp.autolisp-host:curve-first-deriv curve at))
             (turn (or (clautolisp.autolisp-host:curve-second-deriv curve at) (list 0.0d0 0.0d0 0.0d0)))
             (speed (%vlen way)))
        (when (< 1d-300 speed)
          (let ((along (%vunit way)))
            (values (%3d (if at-end last first))
                    (if at-end along (%v* -1 along))
                    (%v* (/ 1 (* speed speed)) (%v- turn (%v* (%dot-product turn along) along))))))))))

(defun %blend-smooth-controls (p way bend q back turn distance)
  "The six points of the smooth curve from P to Q. The first two and the last two are a fifth of DISTANCE apart, on the
tangents; the bend is that of the curves at both ends. The third and the fourth may still slide along the tangents: they
are where the integral of the square of the third derivative is the least."
  (let* ((step (/ distance 5))
         (p1 (%v+ p (%v* step way))) (q1 (%v+ q (%v* step back)))
         (rise (/ (* distance distance) 20))
         (p2 (%v+ (%v- (%v* 2 p1) p) (%v* rise bend)))
         (q2 (%v+ (%v- (%v* 2 q1) q) (%v* rise turn)))
         (zero (list 0.0d0 0.0d0 0.0d0))
         (gram '((1/5 1/10 1/30) (1/10 2/15 1/10) (1/30 1/10 1/5))))
    (flet ((thirds (points)
             (loop for (a b c d) on points while d
                   collect (%v- (%v+ d (%v* 3 b)) (%v+ (%v* 3 c) a))))
           (product (us vs)
             (loop for row in gram for u in us
                   sum (loop for factor in row for v in vs sum (* factor (%dot-product u v))))))
      (let* ((base (thirds (list p p1 p2 q2 q1 q)))
             (one (thirds (list zero zero way zero zero zero)))
             (other (thirds (list zero zero zero back zero zero)))
             (aa (product one one)) (ab (product one other)) (bb (product other other))
             (a (- (product one base))) (b (- (product other base)))
             (determinant (- (* aa bb) (* ab ab))))
        (when (< 1d-12 (abs determinant))
          (setf p2 (%v+ p2 (%v* (/ (- (* a bb) (* b ab)) determinant) way))
                q2 (%v+ q2 (%v* (/ (- (* b aa) (* a ab)) determinant) back))))
        (list p p1 p2 q2 q1 q)))))

(defun %plane-of-points (points)
  "The unit normal of the plane of POINTS, up when they are on one line, NIL when no plane has them all."
  (let* ((origin (first points)) (ways (mapcar (lambda (point) (%v- point origin)) (rest points)))
         (size (reduce #'max ways :key #'%vlen)) (normal nil))
    (loop for (way . others) on ways
          do (loop for other in others
                   for product = (%cross-product way other)
                   when (and (< (* 1d-9 size size) (%vlen product))
                             (or (null normal) (< (%vlen normal) (%vlen product))))
                     do (setf normal product)))
    (cond ((null normal) (list 0.0d0 0.0d0 1.0d0))
          ((every (lambda (way) (< (abs (%dot-product way (%vunit normal))) (* 1d-9 (max 1 size)))) ways)
           (let ((normal (%vunit normal)))
             (mapcar (lambda (x) (float (if (zerop x) 0 x) 1.0d0)) (if (minusp (third normal)) (%v* -1 normal) normal)))))))

(defun %blend-curves (host e1 p1 e2 p2)
  "Make the spline between the ends of E1 and E2 that are nearest to P1 and P2, on the current layer."
  (multiple-value-bind (p way bend) (%blend-end host e1 p1)
    (multiple-value-bind (q back turn) (%blend-end host e2 p2)
      (when (and p q)
        (let* ((distance (%vlen (%v- q p))) (smooth (cador-blend-smooth-p host))
               (degree (if smooth 5 3)) (last-knot (if smooth 1.0d0 (float distance 1.0d0)))
               (points (if smooth
                           (%blend-smooth-controls p way bend q back turn distance)
                           (list p (%v+ p (%v* (/ distance 3) way)) (%v+ q (%v* (/ distance 3) back)) q)))
               (normal (%plane-of-points points)) (flags (if normal 8 0)))
          ;; what AutoCAD makes of ends that touch: a spline at the origin
          (unless (< 1d-9 distance)
            (setf degree 3 last-knot 1.0d0 flags 24 normal (list 0.0d0 0.0d0 1.0d0)
                  points (loop for i from 0 to 3 collect (list (/ i 3.0d0) 0.0d0 0.0d0))))
          (%command-entity
           host
           (append (list (cons 0 "SPLINE") (cons 100 "AcDbEntity") (cons 100 "AcDbSpline")
                         (cons 8 (%current-layer-name host)))
                   (%current-color-groups host)
                   (and normal (list (cons 210 normal)))
                   (list (cons 70 flags) (cons 71 degree) (cons 72 (* 2 (1+ degree))) (cons 73 (1+ degree)) (cons 74 0)
                         (cons 42 0.0d0) (cons 43 0.0d0))
                   (loop for knot in (list 0.0d0 last-knot)
                         append (loop repeat (1+ degree) collect (cons 40 knot)))
                   (loop for point in points
                         collect (cons 10 (mapcar (lambda (x) (float x 1.0d0)) point))))))))))

(defun %cmd-blend (host tokens)
  "BLEND: Continuity, Tangent or Smooth, which is kept; then two picks."
  (loop while (%command-option-p (first tokens) "con" "continuity")
        do (pop tokens)
           (cond ((%command-option-p (first tokens) "t" "tangent") (setf (cador-blend-smooth-p host) nil))
                 ((%command-option-p (first tokens) "s" "smooth") (setf (cador-blend-smooth-p host) t))
                 ((not (equal "" (first tokens))) (return-from %cmd-blend tokens)))
           (pop tokens))
  (multiple-value-bind (e1 p1 rest) (%take-pick host tokens)
    (if (null e1)
        tokens
        (multiple-value-bind (e2 p2 after) (%take-pick host rest)
          (cond ((null e2) rest)
                (t (%blend-curves host e1 p1 e2 p2) after))))))

(define-cador-command "BLEND" '%cmd-blend)
