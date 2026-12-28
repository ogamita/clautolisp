(in-package #:clautolisp.cador)

;;;; CIRCLE tangent constructions: Ttr (tangent-tangent-radius) and Ttt
;;;; (tangent-tangent-tangent) -- deferred-cadgui-circle-tangent-geometry.
;;;;
;;;; Unlike CIRCLE's 2P / 3P / Diameter options, which only read points, Ttr and
;;;; Ttt SELECT existing objects and solve a tangency constraint, so the pick-
;;;; reading cadgui action form cannot express them. The solver here is pure CL
;;;; (unit-tested); the CLAL-CIRCLE-TTR / CLAL-CIRCLE-TTT engine commands do the
;;;; selection + solve + draw, and the cadgui CIRCLE action form dispatches to
;;;; them when the user picks the Ttr / Ttt keyword.
;;;;
;;;; SCOPE: the tangent objects are LINEs, CIRCLEs and ARCs, for both Ttr and Ttt.
;;;; Ttt with any curved object is the general Apollonius problem (see the general
;;;; solver below). An arc is tangent along its underlying circle, but the touch
;;;; point must lie on the arc's drawn sweep -- %candidate-valid-p enforces that
;;;; and a pick with no on-sweep solution is reported, not faked. Each construction
;;;; offers several solutions; the one nearest the pick points is chosen, as the
;;;; vendors do. Geometry is planar (the z of the result is 0). An LWPOLYLINE is
;;;; tangent along the span nearest the pick (LWPOLYLINE and old-style VERTEX-run
;;;; POLYLINE alike): a bulged span reduces to an :ARC (sweep-constrained like a
;;;; standalone ARC), a straight span to a FINITE :LINE segment -- its tangent
;;;; contact point must lie within the span, exactly as a bulged span's must lie on
;;;; the drawn arc sweep (%candidate-valid-p enforces both). A standalone LINE stays
;;;; its infinite line. An ELLIPSE is tangent in Ttr (single: circle-ttr-ellipse;
;;;; two ellipses: circle-ttr-ellipse-ellipse) and in Ttt (one ellipse:
;;;; circle-ttt-ellipse; two ellipses + a line/circle/arc: circle-ttt-two-ellipses):
;;;; its parallel offset is not a conic, so it is solved numerically over the ellipse
;;;; parameter, the touch constrained to the drawn sweep. Still deferred
;;;; (deferred-cadgui-circle-tangent-residual-cases): THREE ellipses in Ttt (a
;;;; two-parameter numerical solve), true 3D / spline-fit polyline tracing, and
;;;; pick-side refinement for near-symmetric configurations (needs a vendor probe).

;;; --- tangent targets: the selected object reduced to its tangency geometry ---

(defun %lwpolyline-tangent-spans (entity)
  "The spans of an LWPOLYLINE as a list (AX AY BX BY BULGE): each consecutive vertex pair
(group 10) carrying the bulge (group 42) of the span that STARTS at the first vertex (0
when absent), plus the closing span when the polyline is closed (group-70 bit 1). Planar
world coordinates."
  (let ((verts '()) (closed nil))
    (dolist (pair (entity-handle-data entity))
      (when (consp pair)
        (cond ((group-code-equal-p (car pair) 10)
               (let ((v (cdr pair)))
                 (push (list (%num (first v)) (%num (second v)) 0d0) verts)))
              ((group-code-equal-p (car pair) 70)
               (setf closed (logtest 1 (truncate (%num (cdr pair))))))
              ((and verts (group-code-equal-p (car pair) 42))
               (setf (third (first verts)) (%num (cdr pair)))))))
    (setf verts (nreverse verts))
    (let ((seq (if (and closed (cdr verts)) (append verts (list (first verts))) verts)))
      (loop for (a b) on seq
            while b
            collect (list (first a) (second a) (first b) (second b) (third a))))))

(defun %span-arc (ax ay bx by bulge)
  "The arc (CX CY R START END) of a bulged span (AX AY)->(BX BY): START->END is the CCW
sweep that coincides with the drawn span (a negative bulge sweeps clockwise, so START/END
are swapped). NIL for a straight span (bulge ~0) or a zero-length span."
  (when (>= (abs bulge) 1d-9)
    (let ((chord (sqrt (+ (expt (- bx ax) 2) (expt (- by ay) 2)))))
      (when (> chord 1d-12)
        (let* ((sweep (* 4 (atan bulge)))
               (ux (/ (- bx ax) chord)) (uy (/ (- by ay) chord))
               (nx (- uy)) (ny ux)
               (mx (/ (+ ax bx) 2d0)) (my (/ (+ ay by) 2d0))
               (h (/ (/ chord 2d0) (tan (/ sweep 2d0))))
               (cx (+ mx (* h nx))) (cy (+ my (* h ny)))
               (r (/ chord (* 2d0 (abs (sin (/ sweep 2d0))))))
               (sa (atan (- ay cy) (- ax cx)))
               (ea (atan (- by cy) (- bx cx))))
          (if (plusp bulge) (list cx cy r sa ea) (list cx cy r ea sa)))))))

(defun %span-distance (span px py)
  "Distance from the pick (PX PY) to a polyline SPAN (AX AY BX BY BULGE): to the segment
for a straight span, or to the arc (|d - r| on the drawn sweep, else the nearer endpoint)
for a bulged span. Used to pick the span the user selected."
  (destructuring-bind (ax ay bx by bulge) span
    (let ((arc (%span-arc ax ay bx by bulge)))
      (if arc
          (destructuring-bind (cx cy r sa ea) arc
            (let ((d (sqrt (+ (expt (- px cx) 2) (expt (- py cy) 2)))))
              (if (and (> d 1d-9) (%ccw-between-p sa ea (atan (- py cy) (- px cx))))
                  (abs (- d r))
                  (min (sqrt (+ (expt (- px ax) 2) (expt (- py ay) 2)))
                       (sqrt (+ (expt (- px bx) 2) (expt (- py by) 2)))))))
          (%point-segment-distance (list px py) (list ax ay) (list bx by))))))

(defun %spans-tangent-target (spans px py)
  "The span (AX AY BX BY BULGE) nearest the pick (PX PY) reduced to a tangency
target: an :ARC target (sweep-constrained) for a bulged span, else a FINITE :LINE
target -- an 8th element T marks it finite, so its tangent contact point is clipped
to the segment (%candidate-valid-p), unlike a standalone LINE's infinite line. NIL
when SPANS is empty. Shared by the LWPOLYLINE and old-style POLYLINE paths."
  (let ((best (when spans
                (first (stable-sort (copy-list spans) #'<
                                    :key (lambda (s) (%span-distance s px py)))))))
    (when best
      (destructuring-bind (ax ay bx by bulge) best
        (let ((arc (%span-arc ax ay bx by bulge)))
          (if arc
              (destructuring-bind (cx cy r sa ea) arc
                (list :arc cx cy r sa ea px py))
              (list :line ax ay bx by px py t)))))))

(defun %lwpolyline-tangent-target (entity px py)
  "The LWPOLYLINE span nearest the pick (PX PY) reduced to a tangency target."
  (%spans-tangent-target (%lwpolyline-tangent-spans entity) px py))

(defun %polyline-tangent-spans (host entity)
  "The spans (AX AY BX BY BULGE) of an old-style POLYLINE from its VERTEX run: each
on-curve VERTEX contributes its point (group 10) and the bulge (group 42) of the
span that STARTS at it, plus the closing span when the polyline is closed (group-70
bit 1). Planar (X Y) -- the tangent solver is 2D -- and spline-frame control points
(VERTEX group-70 bit 16) are skipped, as %iw-polyline-curves-of does."
  (let ((flags (truncate (%num (or (%entity-group-value entity 70) 0))))
        (verts '()))
    (dolist (handle (%entity-subentity-handles host entity))
      (let ((vertex (cador-find-entity-by-handle host handle)))
        (when (and vertex (eq (entity-handle-kind vertex) :vertex)
                   (not (logtest 16 (truncate
                                     (%num (or (%entity-group-value vertex 70) 0))))))
          (let ((p (%entity-group-value vertex 10)))
            (when p
              (push (list (%num (first p)) (%num (second p))
                          (%num (or (%entity-group-value vertex 42) 0)))
                    verts))))))
    (setf verts (nreverse verts))
    (let* ((closed (logtest 1 flags))
           (seq (if (and closed (cdr verts)) (append verts (list (first verts))) verts)))
      (loop for (a b) on seq
            while b
            collect (list (first a) (second a) (first b) (second b) (third a))))))

(defun %polyline-tangent-target (host entity px py)
  "The old-style POLYLINE span nearest the pick (PX PY) reduced to a tangency target."
  (%spans-tangent-target (%polyline-tangent-spans host entity) px py))

(defun %tangent-target (host entity pick)
  "ENTITY reduced to a tangency target carrying the PICK point (x y) that chose
it: (:LINE AX AY BX BY PX PY) for a line (its infinite line), (:CIRCLE CX CY R PX
PY) for a circle, or (:ARC CX CY R START END PX PY) for an arc (its underlying
circle plus the drawn sweep START->END, CCW radians). An LWPOLYLINE or an
old-style POLYLINE reduces to the target of its span nearest the pick (a bulged
span -> an :ARC, a straight span -> a :LINE); the POLYLINE's VERTEX run is walked
through HOST. NIL for an unsupported kind."
  (let ((data (entity-handle-data entity))
        (px (%num (first pick))) (py (%num (second pick))))
    (flet ((g (code) (cdr (assoc code data :test #'group-code-equal-p))))
      (case (entity-handle-kind entity)
        (:line (let ((a (%xy (g 10))) (b (%xy (g 11))))
                 (list :line (first a) (second a) (first b) (second b) px py)))
        (:circle (let ((c (%xy (g 10))))
                   (list :circle (first c) (second c) (%num (g 40)) px py)))
        (:arc (let ((c (%xy (g 10))))
                (list :arc (first c) (second c) (%num (g 40))
                      (%num (g 50)) (%num (g 51)) px py)))
        (:ellipse
         ;; group 10 centre, 11 major-axis vector, 40 ratio, 41/42 params,
         ;; 210 extrusion normal (its Z sign flips the minor axis). Minor =
         ;; ratio * sign * perp(major), as %iw-ellipse-curve builds it.
         (let* ((c (%xy (g 10)))
                (u (%xy (g 11)))
                (ratio (%num (or (g 40) 1)))
                (nrm (g 210))
                (sign (if (and (consp nrm) (minusp (%num (third nrm)))) -1d0 1d0))
                (two-pi (* 2d0 pi))
                (t0 (%num (or (g 41) 0)))
                (t1 (%num (or (g 42) two-pi)))
                (sweep (let ((w (mod (- t1 t0) two-pi)))
                         (if (< w 1d-12) two-pi w)))
                (mjx (float (first u) 1d0)) (mjy (float (second u) 1d0))
                (mnx (* ratio sign (- mjy))) (mny (* ratio sign mjx)))
           (list :ellipse (float (first c) 1d0) (float (second c) 1d0)
                 mjx mjy mnx mny (float t0 1d0) (float sweep 1d0) px py)))
        (:lwpolyline (%lwpolyline-tangent-target entity px py))
        (:polyline (%polyline-tangent-target host entity px py))
        (t nil)))))

(defun %tangent-target-pick (target)
  "TARGET's pick point (x y)."
  (ecase (first target)
    (:line (list (nth 5 target) (nth 6 target)))
    (:circle (list (nth 4 target) (nth 5 target)))
    (:arc (list (nth 6 target) (nth 7 target)))
    (:ellipse (list (nth 9 target) (nth 10 target)))))

(defun %tangent-point-on (target center)
  "The point where a circle centred at CENTER (x y) touches TARGET: the foot of
the perpendicular from CENTER to a line, or the point on a circle in CENTER's
direction. Used to pick the solution nearest the pick points."
  (ecase (first target)
    (:line (destructuring-bind (k ax ay bx by px py &optional finite) target
             (declare (ignore k px py finite))
             (let* ((dx (- bx ax)) (dy (- by ay))
                    (len2 (+ (* dx dx) (* dy dy)))
                    (tt (if (zerop len2) 0d0
                            (/ (+ (* (- (first center) ax) dx)
                                  (* (- (second center) ay) dy))
                               len2))))
               (list (+ ax (* tt dx)) (+ ay (* tt dy))))))
    (:circle (destructuring-bind (k cx cy r px py) target
               (declare (ignore k px py))
               (let* ((vx (- (first center) cx)) (vy (- (second center) cy))
                      (len (sqrt (+ (* vx vx) (* vy vy)))))
                 (if (zerop len) (list (+ cx r) cy)
                     (list (+ cx (* r (/ vx len))) (+ cy (* r (/ vy len))))))))
    (:arc (destructuring-bind (k cx cy r s e px py) target
            (declare (ignore k s e px py))
            (let* ((vx (- (first center) cx)) (vy (- (second center) cy))
                   (len (sqrt (+ (* vx vx) (* vy vy)))))
              (if (zerop len) (list (+ cx r) cy)
                  (list (+ cx (* r (/ vx len))) (+ cy (* r (/ vy len))))))))
    ;; an ellipse's touch point is its closest point to CENTER along the normal
    ;; (found by dense sampling, as its offset is not a conic).
    (:ellipse (%ellipse-closest-point target center))))

;;; --- planar intersection primitives (standalone, 2D) -----------------------

(defparameter *tangent-eps* 1d-9
  "Tolerance for the tangency solver's degeneracy and de-duplication tests.")

(defun %tg-line-line (px py dx dy qx qy ex ey)
  "Intersection of the infinite line through (PX PY) with direction (DX DY) and
the one through (QX QY) with direction (EX EY), as a list of 0 or 1 (x y)."
  (let ((den (- (* dx ey) (* dy ex))))
    (if (< (abs den) *tangent-eps*)
        '()
        (let ((tt (/ (- (* (- qx px) ey) (* (- qy py) ex)) den)))
          (list (list (+ px (* tt dx)) (+ py (* tt dy))))))))

(defun %tg-line-circle (px py dx dy cx cy r)
  "Intersections of the infinite line through (PX PY) with direction (DX DY) and
the circle (CX CY R), as a list of 0, 1 or 2 (x y)."
  (let* ((fx (- px cx)) (fy (- py cy))
         (a (+ (* dx dx) (* dy dy)))
         (b (* 2 (+ (* fx dx) (* fy dy))))
         (c (- (+ (* fx fx) (* fy fy)) (* r r)))
         (disc (- (* b b) (* 4 a c))))
    (cond ((< disc (- *tangent-eps*)) '())
          ((< (abs a) *tangent-eps*) '())
          ((<= disc *tangent-eps*)
           (let ((tt (/ (- b) (* 2 a))))
             (list (list (+ px (* tt dx)) (+ py (* tt dy))))))
          (t (let ((s (sqrt disc)))
               (list (let ((tt (/ (- s b) (* 2 a))))
                       (list (+ px (* tt dx)) (+ py (* tt dy))))
                     (let ((tt (/ (- (- b) s) (* 2 a))))
                       (list (+ px (* tt dx)) (+ py (* tt dy))))))))))

(defun %tg-circle-circle (ax ay ar bx by br)
  "Intersections of circles (AX AY AR) and (BX BY BR), as a list of 0, 1 or 2
(x y)."
  (let* ((dx (- bx ax)) (dy (- by ay))
         (d (sqrt (+ (* dx dx) (* dy dy)))))
    (cond ((< d *tangent-eps*) '())                      ; concentric
          ((> d (+ ar br *tangent-eps*)) '())            ; too far apart
          ((< d (- (abs (- ar br)) *tangent-eps*)) '())  ; one inside the other
          (t (let* ((a (/ (+ (* ar ar) (- (* br br)) (* d d)) (* 2 d)))
                    (h2 (- (* ar ar) (* a a)))
                    (h (sqrt (max 0d0 h2)))
                    (mx (+ ax (* a (/ dx d)))) (my (+ ay (* a (/ dy d))))
                    (ox (* h (/ (- dy) d))) (oy (* h (/ dx d))))
               (if (<= h *tangent-eps*)
                   (list (list mx my))
                   (list (list (+ mx ox) (+ my oy))
                         (list (- mx ox) (- my oy)))))))))

;;; --- distance-R loci: a target's locus of centres at distance R -------------

(defun %target-loci (target radius)
  "The locus of points at distance RADIUS from TARGET, as a list of primitive
loci -- (:LINE PX PY DX DY) point+direction, or (:CIRCLE CX CY R). A line yields
its two parallels offset +/-RADIUS; a circle yields the concentric circles of
radius R+RADIUS and |R-RADIUS| (the inner one dropped when it collapses)."
  (ecase (first target)
    (:line (destructuring-bind (k ax ay bx by px py &optional finite) target
             (declare (ignore k px py finite))
             (let* ((dx (- bx ax)) (dy (- by ay))
                    (len (sqrt (+ (* dx dx) (* dy dy))))
                    (ux (/ dx len)) (uy (/ dy len))
                    (nx (- uy)) (ny ux))
               (list (list :line (+ ax (* radius nx)) (+ ay (* radius ny)) ux uy)
                     (list :line (- ax (* radius nx)) (- ay (* radius ny)) ux uy)))))
    (:circle (destructuring-bind (k cx cy r px py) target
               (declare (ignore k px py))
               (let ((out (list (list :circle cx cy (+ r radius)))))
                 (when (> (abs (- r radius)) *tangent-eps*)
                   (push (list :circle cx cy (abs (- r radius))) out))
                 out)))
    (:arc (destructuring-bind (k cx cy r s e px py) target
            (declare (ignore k s e px py))
            ;; an arc offsets like its circle; the sweep is enforced afterwards
            ;; by %candidate-valid-p, not by the locus.
            (let ((out (list (list :circle cx cy (+ r radius)))))
              (when (> (abs (- r radius)) *tangent-eps*)
                (push (list :circle cx cy (abs (- r radius))) out))
              out)))))

(defun %locus-intersections (l1 l2)
  "The intersection points of two primitive loci (see %TARGET-LOCI)."
  (cond
    ((and (eq (first l1) :line) (eq (first l2) :line))
     (%tg-line-line (nth 1 l1) (nth 2 l1) (nth 3 l1) (nth 4 l1)
                    (nth 1 l2) (nth 2 l2) (nth 3 l2) (nth 4 l2)))
    ((and (eq (first l1) :line) (eq (first l2) :circle))
     (%tg-line-circle (nth 1 l1) (nth 2 l1) (nth 3 l1) (nth 4 l1)
                      (nth 1 l2) (nth 2 l2) (nth 3 l2)))
    ((and (eq (first l1) :circle) (eq (first l2) :line))
     (%tg-line-circle (nth 1 l2) (nth 2 l2) (nth 3 l2) (nth 4 l2)
                      (nth 1 l1) (nth 2 l1) (nth 3 l1)))
    (t
     (%tg-circle-circle (nth 1 l1) (nth 2 l1) (nth 3 l1)
                        (nth 1 l2) (nth 2 l2) (nth 3 l2)))))

;;; --- the solvers ------------------------------------------------------------

(defun %tangent-choose (candidates targets)
  "Of CANDIDATES (centre (x y) list), the one whose tangent points on each of
TARGETS are collectively nearest those targets' pick points. NIL if empty."
  (let ((best nil) (best-score nil))
    (dolist (c candidates best)
      (let ((score (loop for target in targets
                         for tp = (%tangent-point-on target c)
                         for pick = (%tangent-target-pick target)
                         sum (let ((ex (- (first tp) (first pick)))
                                   (ey (- (second tp) (second pick))))
                               (+ (* ex ex) (* ey ey))))))
        (when (or (null best-score) (< score best-score))
          (setf best-score score best c))))))

;;; --- arc sweep validity: a touch point must lie on the drawn arc ------------

(defun %target-center-radius (target)
  "(cx cy r) for a :CIRCLE or :ARC TARGET."
  (ecase (first target)
    ((:circle :arc) (list (nth 1 target) (nth 2 target) (nth 3 target)))))

(defun %arc-touch-angle (target center radius)
  "The angle (radians, from the arc centre) of the point where a solution circle
of RADIUS centred at CENTER touches the :ARC TARGET's underlying circle -- the
intersection of the centre-line with that circle that lies on the solution circle
(so internal and external tangency both land on the right side)."
  (destructuring-bind (k cx cy r s e px py) target
    (declare (ignore k s e px py))
    (let* ((dx (- (first center) cx)) (dy (- (second center) cy))
           (l (sqrt (+ (* dx dx) (* dy dy)))))
      (if (< l *tangent-eps*)
          0d0
          (let* ((ux (/ dx l)) (uy (/ dy l))
                 (p+x (+ cx (* r ux))) (p+y (+ cy (* r uy)))
                 (p-x (- cx (* r ux))) (p-y (- cy (* r uy)))
                 (d+ (abs (- (sqrt (+ (expt (- p+x (first center)) 2)
                                      (expt (- p+y (second center)) 2)))
                             radius)))
                 (d- (abs (- (sqrt (+ (expt (- p-x (first center)) 2)
                                      (expt (- p-y (second center)) 2)))
                             radius))))
            (if (<= d+ d-)
                (atan (- p+y cy) (- p+x cx))
                (atan (- p-y cy) (- p-x cx))))))))

(defun %target-finite-p (target)
  "True when TARGET is a FINITE :LINE segment -- a polyline straight span (marked by
the 8th element) whose tangent contact point must lie within the segment, unlike a
standalone LINE's infinite line."
  (and (eq (first target) :line) (nth 7 target)))

(defun %segment-contains-foot-p (target center)
  "True when the foot of the perpendicular from CENTER (x y) to the finite :LINE
segment TARGET (AX AY)-(BX BY) -- the point where a tangent circle touches the line --
lies within the segment (parameter in [0,1], small tolerance). A zero-length segment
imposes no constraint."
  (destructuring-bind (k ax ay bx by px py &optional finite) target
    (declare (ignore k px py finite))
    (let* ((dx (- bx ax)) (dy (- by ay))
           (len2 (+ (* dx dx) (* dy dy))))
      (or (< len2 *tangent-eps*)
          (let ((tt (/ (+ (* (- (first center) ax) dx)
                          (* (- (second center) ay) dy))
                       len2)))
            (and (>= tt (- *tangent-eps*)) (<= tt (+ 1d0 *tangent-eps*))))))))

(defun %candidate-valid-p (center radius targets)
  "True iff a solution circle of RADIUS at CENTER touches every :ARC target on its
drawn sweep AND every FINITE :LINE target (a polyline straight span) within its
segment. A standalone (infinite) line and a circle impose no such constraint."
  (every (lambda (target)
           (cond
             ((eq (first target) :arc)
              (%ccw-between-p (nth 4 target) (nth 5 target)
                              (%arc-touch-angle target center radius)))
             ((%target-finite-p target)
              (%segment-contains-foot-p target center))
             (t t)))
         targets))

;;; --- ellipse tangents (numerical; deferred-cadgui-circle-tangent-curved) ----
;;;
;;; An ellipse's parallel offset is not a conic, so it does not fit the
;;; offset-locus Ttr path or the linear/quadratic Apollonius Ttt path. Ttr with
;;; one ellipse target is solved numerically over the ellipse parameter t:
;;; P(t) = C + M cos t + N sin t (M the major-axis vector, N = ratio*perp(M)).
;;; A circle of RADIUS tangent to the ellipse at P(t) has its centre on the
;;; ellipse normal there, at C(t) = P(t) +/- RADIUS * n(t); we scan t over the
;;; drawn sweep for the centres that are also tangent to the other target.

(defparameter *ellipse-tangent-samples* 1440
  "Parameter samples across an ellipse's drawn sweep for the numerical tangent
solver (root brackets are refined by bisection).")

(defun %tangent-ellipse-point (target th)
  "The point (x y) at parameter TH on an :ELLIPSE TARGET: P = C + M cos TH + N sin TH."
  (destructuring-bind (k cx cy mjx mjy mnx mny s sw px py) target
    (declare (ignore k s sw px py))
    (let ((ct (cos th)) (st (sin th)))
      (list (+ cx (* mjx ct) (* mnx st))
            (+ cy (* mjy ct) (* mny st))))))

(defun %ellipse-normal (target th)
  "A unit normal (nx ny) to an :ELLIPSE TARGET at parameter TH. The outward sense
is arbitrary; the solver tries both signs."
  (destructuring-bind (k cx cy mjx mjy mnx mny s sw px py) target
    (declare (ignore k cx cy s sw px py))
    (let* ((ct (cos th)) (st (sin th))
           (tx (+ (* (- mjx) st) (* mnx ct)))   ; tangent dP/dTH
           (ty (+ (* (- mjy) st) (* mny ct)))
           (nx ty) (ny (- tx))                   ; normal = perp(tangent)
           (len (sqrt (+ (* nx nx) (* ny ny)))))
      (if (< len *tangent-eps*)
          (list 1d0 0d0)
          (list (/ nx len) (/ ny len))))))

(defun %ellipse-closest-point (target center)
  "The point on an :ELLIPSE TARGET's drawn sweep nearest CENTER (x y), by dense
sampling -- the tangent/touch point used for pick-nearest selection."
  (destructuring-bind (k cx cy mjx mjy mnx mny s sw px py) target
    (declare (ignore k cx cy mjx mjy mnx mny px py))
    (let ((best nil) (best-d2 nil) (n *ellipse-tangent-samples*))
      (dotimes (i (1+ n) best)
        (let* ((th (+ s (* sw (/ i (float n 1d0)))))
               (p (%tangent-ellipse-point target th))
               (ex (- (first p) (first center)))
               (ey (- (second p) (second center)))
               (d2 (+ (* ex ex) (* ey ey))))
          (when (or (null best-d2) (< d2 best-d2))
            (setf best-d2 d2 best p)))))))

(defun %ellipse-tangent-residual (target th other radius sgn branch)
  "Residual whose zero in TH places a circle of RADIUS tangent to the :ELLIPSE
TARGET at parameter TH (on side SGN = +/-1) and tangent to OTHER. BRANCH is :EXT
or :INT for a circle/arc OTHER (external or internal tangency); ignored for a
line. Returns (values RESIDUAL CENTRE-X CENTRE-Y)."
  (destructuring-bind (p n) (list (%tangent-ellipse-point target th) (%ellipse-normal target th))
    (let ((ccx (+ (first p) (* sgn radius (first n))))
          (ccy (+ (second p) (* sgn radius (second n)))))
      (ecase (first other)
        (:line (destructuring-bind (k ax ay bx by opx opy &optional finite) other
                 (declare (ignore k opx opy finite))
                 (let* ((dx (- bx ax)) (dy (- by ay))
                        (len (sqrt (+ (* dx dx) (* dy dy))))
                        (nx (/ (- dy) len)) (ny (/ dx len))
                        (dist (abs (+ (* (- ccx ax) nx) (* (- ccy ay) ny)))))
                   (values (- dist radius) ccx ccy))))
        ((:circle :arc)
         (destructuring-bind (ocx ocy orr) (%target-center-radius other)
           (let* ((dd (sqrt (+ (expt (- ccx ocx) 2) (expt (- ccy ocy) 2))))
                  (want (ecase branch
                          (:ext (+ orr radius))
                          (:int (abs (- orr radius))))))
             (values (- dd want) ccx ccy))))))))

(defun %ellipse-bisect (fn a b)
  "A root of FN in [A B] (FN(A), FN(B) straddle zero), by bisection. FN may return
several values; only the first is used."
  (let ((fa (nth-value 0 (funcall fn a))))
    (loop repeat 60
          for m = (* 0.5d0 (+ a b))
          for fm = (nth-value 0 (funcall fn m))
          do (cond ((<= (abs fm) 1d-13) (return m))
                   ((minusp (* fa fm)) (setf b m))
                   (t (setf a m fa fm)))
          finally (return (* 0.5d0 (+ a b))))))

(defun %ellipse-tangent-centers (te other radius)
  "Centres of circles of RADIUS tangent to the :ELLIPSE TE and to OTHER (:LINE /
:CIRCLE / :ARC), found numerically over TE's drawn sweep. Each centre's touch on
OTHER (and OTHER's arc sweep) is validated; the ellipse touch is on TE's sweep by
construction (the root parameter lies in the scanned range)."
  (destructuring-bind (k cx cy mjx mjy mnx mny s sw px py) te
    (declare (ignore k cx cy mjx mjy mnx mny px py))
    (let ((centers '())
          (n *ellipse-tangent-samples*)
          (branches (if (eq (first other) :line) '(:ext) '(:ext :int))))
      (dolist (sgn '(1d0 -1d0))
        (dolist (branch branches)
          (flet ((resid (th) (%ellipse-tangent-residual te th other radius sgn branch)))
            (let ((prev-th s) (prev-f (nth-value 0 (resid s))))
              (loop for i from 1 to n
                    for th = (+ s (* sw (/ i (float n 1d0))))
                    for f = (nth-value 0 (resid th))
                    do (when (or (<= (abs f) 1d-12) (minusp (* prev-f f)))
                         (let ((root (if (<= (abs f) 1d-12) th
                                         (%ellipse-bisect #'resid prev-th th))))
                           (multiple-value-bind (rf ccx ccy) (resid root)
                             (declare (ignore rf))
                             (let ((c (list ccx ccy)))
                               (when (%candidate-valid-p c radius (list other))
                                 (push c centers))))))
                       (setf prev-th th prev-f f))))))
      centers)))

(defun circle-ttr-ellipse (te other radius)
  "The centre (x y) of a circle of RADIUS tangent to the :ELLIPSE TE and to OTHER
(:LINE / :CIRCLE / :ARC), chosen by the pick points, or NIL. Solved numerically
over TE's parameter (deferred-cadgui-circle-tangent-curved). OTHER must not itself
be an ellipse -- two ellipses route to CIRCLE-TTR-ELLIPSE-ELLIPSE."
  (when (and te other (plusp radius)
             (eq (first te) :ellipse)
             (not (eq (first other) :ellipse)))
    (%tangent-choose (%ellipse-tangent-centers te other radius)
                     (list te other))))

;;; --- ellipse + ellipse Ttr (both offsets non-conic; numerical) --------------
;;;
;;; Neither ellipse's parallel offset is a conic, so the offset-locus path and the
;;; Apollonius path both fail. A radius-R circle tangent to ELLIPSE TE at parameter
;;; t has its centre on TE's normal there, C(t) = P(t) +/- R n(t); such a centre is
;;; also tangent to the second ellipse when the second ellipse's nearest
;;; perpendicular foot to C is at distance R. We scan TE1's sweep (both normal
;;; sides), bracket that residual, and refine. The common nearest-foot tangency is
;;; covered; a circle large enough to ENCLOSE an ellipse (far-side tangency) is not.

(defparameter *ellipse-ellipse-inner-samples* 360
  "Samples across the second ellipse's sweep when locating the nearest
perpendicular foot of a trial centre in the ellipse+ellipse Ttr solve; the
bracketed foot is refined to a genuine perpendicular foot.")

(defun %ellipse-tangent-vec (target th)
  "The (un-normalised) tangent vector dP/dTH of an :ELLIPSE TARGET at TH."
  (destructuring-bind (k cx cy mjx mjy mnx mny s sw px py) target
    (declare (ignore k cx cy s sw px py))
    (let ((ct (cos th)) (st (sin th)))
      (list (+ (* (- mjx) st) (* mnx ct))
            (+ (* (- mjy) st) (* mny ct))))))

(defun %ellipse-foot-g (target th center)
  "g(TH) = (P(TH) - CENTER) . P'(TH): zero at a perpendicular foot (a local
distance extremum) of CENTER on the :ELLIPSE TARGET."
  (let ((p (%tangent-ellipse-point target th))
        (d (%ellipse-tangent-vec target th)))
    (+ (* (- (first p) (first center)) (first d))
       (* (- (second p) (second center)) (second d)))))

(defun %ellipse-nearest-foot (target center)
  "The sweep point of :ELLIPSE TARGET nearest CENTER, as (values DISTANCE TH
INTERIOR-P). INTERIOR-P is true when the nearest point is a genuine perpendicular
foot strictly inside the drawn sweep (CENTER then lies on the ellipse normal
there), false when the nearest point is a clipped sweep endpoint. TH is refined to
a root of %ELLIPSE-FOOT-G by bisection when interior."
  (destructuring-bind (k cx cy mjx mjy mnx mny s sw px py) target
    (declare (ignore k cx cy mjx mjy mnx mny px py))
    (let ((n *ellipse-ellipse-inner-samples*) (best-i 0) (best-d2 nil))
      (dotimes (i (1+ n))
        (let* ((th (+ s (* sw (/ i (float n 1d0)))))
               (p (%tangent-ellipse-point target th))
               (ex (- (first p) (first center))) (ey (- (second p) (second center)))
               (d2 (+ (* ex ex) (* ey ey))))
          (when (or (null best-d2) (< d2 best-d2))
            (setf best-d2 d2 best-i i))))
      (let* ((step (/ sw (float n 1d0)))
             (th0 (+ s (* best-i step)))
             (lo (max s (- th0 step))) (hi (min (+ s sw) (+ th0 step)))
             (th th0) (interior nil))
        (when (and (> best-i 0) (< best-i n)
                   (minusp (* (%ellipse-foot-g target lo center)
                              (%ellipse-foot-g target hi center))))
          (setf th (%ellipse-bisect (lambda (x) (%ellipse-foot-g target x center)) lo hi)
                interior t))
        (let* ((p (%tangent-ellipse-point target th))
               (dx (- (first center) (first p))) (dy (- (second center) (second p))))
          (values (sqrt (+ (* dx dx) (* dy dy))) th interior))))))

(defun %ellipse-ellipse-residual (te1 th1 te2 radius sgn1)
  "Residual whose zero in TH1 places a radius-RADIUS circle tangent to :ELLIPSE TE1
at TH1 (normal side SGN1 = +/-1) and tangent to :ELLIPSE TE2: the centre is
C = P1 +/- RADIUS n1, and the residual is TE2's nearest-foot distance to C minus
RADIUS. Returns (values RESIDUAL CX CY)."
  (let* ((p (%tangent-ellipse-point te1 th1))
         (nn (%ellipse-normal te1 th1))
         (ccx (+ (first p) (* sgn1 radius (first nn))))
         (ccy (+ (second p) (* sgn1 radius (second nn)))))
    (values (- (%ellipse-nearest-foot te2 (list ccx ccy)) radius) ccx ccy)))

(defun %ellipse-ellipse-touch-valid-p (te2 center radius)
  "True iff CENTER is a genuine radius-RADIUS tangent centre for :ELLIPSE TE2: its
nearest sweep point is a perpendicular foot strictly inside the sweep and at
RADIUS. (TE1's touch is a foot on its sweep by construction of CENTER.)"
  (multiple-value-bind (d th interior) (%ellipse-nearest-foot te2 center)
    (declare (ignore th))
    (and interior (<= (abs (- d radius)) 1d-6))))

(defun %ellipse-ellipse-centers-driven (te1 te2 radius)
  "Centres of radius-RADIUS circles tangent to :ELLIPSE TE1 (scanned over its sweep,
both normal sides) and to :ELLIPSE TE2 (nearest perpendicular foot), each validated
so both touch points are genuine on-sweep tangencies."
  (destructuring-bind (k cx cy mjx mjy mnx mny s sw px py) te1
    (declare (ignore k cx cy mjx mjy mnx mny px py))
    (let ((centers '()) (n *ellipse-tangent-samples*))
      (dolist (sgn '(1d0 -1d0))
        (flet ((resid (th) (%ellipse-ellipse-residual te1 th te2 radius sgn)))
          (let ((prev-th s) (prev-f (nth-value 0 (resid s))))
            (loop for i from 1 to n
                  for th = (+ s (* sw (/ i (float n 1d0))))
                  for f = (nth-value 0 (resid th))
                  do (when (or (<= (abs f) 1d-12) (minusp (* prev-f f)))
                       (let ((root (if (<= (abs f) 1d-12) th
                                       (%ellipse-bisect #'resid prev-th th))))
                         (multiple-value-bind (rf ccx ccy) (resid root)
                           (declare (ignore rf))
                           (let ((c (list ccx ccy)))
                             (when (%ellipse-ellipse-touch-valid-p te2 c radius)
                               (push c centers))))))
                     (setf prev-th th prev-f f)))))
      centers)))

(defun %dedup-centers (centers)
  "CENTERS ((x y) ...) with near-duplicates (within *TANGENT-EPS*) removed."
  (let ((out '()))
    (dolist (c centers (nreverse out))
      (unless (find-if (lambda (o) (and (< (abs (- (first c) (first o))) *tangent-eps*)
                                        (< (abs (- (second c) (second o))) *tangent-eps*)))
                       out)
        (push c out)))))

(defun circle-ttr-ellipse-ellipse (te1 te2 radius)
  "The centre (x y) of a radius-RADIUS circle tangent to the two :ELLIPSE targets
TE1 and TE2, chosen by the pick points, or NIL. Solved numerically by scanning each
ellipse's sweep (both normal sides) for a trial centre and requiring the other
ellipse's nearest perpendicular foot to be at RADIUS
(deferred-cadgui-circle-tangent-curved). The common nearest-foot tangency is
covered; a circle that ENCLOSES an ellipse (far-side tangency) is not."
  (when (and te1 te2 (plusp radius)
             (eq (first te1) :ellipse) (eq (first te2) :ellipse))
    (%tangent-choose
     (%dedup-centers (append (%ellipse-ellipse-centers-driven te1 te2 radius)
                             (%ellipse-ellipse-centers-driven te2 te1 radius)))
     (list te1 te2))))

(defun circle-ttr (t1 t2 radius)
  "The centre (x y) of the circle of RADIUS tangent to targets T1 and T2, chosen
by their pick points, or NIL when none exists (e.g. parallel lines farther apart
than 2*RADIUS, or no solution whose touch lies on an arc's sweep). T1/T2 are
%TANGENT-TARGETs (:LINE / :CIRCLE / :ARC / :ELLIPSE); RADIUS > 0. A single
:ELLIPSE target routes to the numerical ellipse solver; two ellipses route to the
ellipse+ellipse numerical solver."
  (when (and t1 t2 (plusp radius))
    (cond
      ((and (eq (first t1) :ellipse) (eq (first t2) :ellipse))
       (circle-ttr-ellipse-ellipse t1 t2 radius))
      ((eq (first t1) :ellipse) (circle-ttr-ellipse t1 t2 radius))
      ((eq (first t2) :ellipse) (circle-ttr-ellipse t2 t1 radius))
      (t
       (let ((cands '()))
         (dolist (l1 (%target-loci t1 radius))
           (dolist (l2 (%target-loci t2 radius))
             (dolist (p (%locus-intersections l1 l2))
               (when (%candidate-valid-p p radius (list t1 t2))
                 (push p cands)))))
         (%tangent-choose cands (list t1 t2)))))))

(defun %tg-solve-2x2 (a11 a12 b1 a21 a22 b2)
  "Solve the 2x2 system [a11 a12; a21 a22][x y]=[b1 b2]; NIL if singular."
  (let ((det (- (* a11 a22) (* a12 a21))))
    (when (> (abs det) *tangent-eps*)
      (list (/ (- (* b1 a22) (* b2 a12)) det)
            (/ (- (* a11 b2) (* a21 b1)) det)))))

(defun %line-normal (target)
  "(values P0x P0y Nx Ny) for a :LINE TARGET: a point on it and its unit normal."
  (destructuring-bind (k ax ay bx by px py &optional finite) target
    (declare (ignore k px py finite))
    (let* ((dx (- bx ax)) (dy (- by ay))
           (len (sqrt (+ (* dx dx) (* dy dy)))))
      (values ax ay (/ (- dy) len) (/ dx len)))))

(defun circle-ttt-lines (t1 t2 t3)
  "The centre+radius (CONS (x y) . r) of a circle tangent to three :LINE targets,
chosen by their pick points, or NIL. There are up to four tritangent circles (the
incircle and three excircles of the triangle the lines form); the signed-distance
sign combinations enumerate them."
  (when (and (eq (first t1) :line) (eq (first t2) :line) (eq (first t3) :line))
    (multiple-value-bind (p1x p1y n1x n1y) (%line-normal t1)
      (multiple-value-bind (p2x p2y n2x n2y) (%line-normal t2)
        (multiple-value-bind (p3x p3y n3x n3y) (%line-normal t3)
          (let ((c1 (+ (* n1x p1x) (* n1y p1y)))     ; N_i . P_i
                (c2 (+ (* n2x p2x) (* n2y p2y)))
                (c3 (+ (* n3x p3x) (* n3y p3y)))
                (cands '()))
            ;; fix s1 = +1; s2,s3 in {+1,-1} give the four tritangent circles
            (dolist (s2 '(1d0 -1d0))
              (dolist (s3 '(1d0 -1d0))
                (let ((k (%tg-solve-2x2
                          (- n1x (* s2 n2x)) (- n1y (* s2 n2y)) (- c1 (* s2 c2))
                          (- n1x (* s3 n3x)) (- n1y (* s3 n3y)) (- c1 (* s3 c3)))))
                  (when k
                    (let ((r (abs (- (+ (* n1x (first k)) (* n1y (second k))) c1))))
                      (when (> r *tangent-eps*)
                        (push (cons k r) cands)))))))
            ;; drop any tritangent circle whose touch falls outside a finite span
            ;; (a standalone line imposes no such clip -- %candidate-valid-p)
            (let* ((valid (remove-if-not
                           (lambda (cr) (%candidate-valid-p (car cr) (cdr cr)
                                                            (list t1 t2 t3)))
                           cands))
                   (best (%tangent-choose (mapcar #'car valid) (list t1 t2 t3))))
              (when best
                (assoc best valid :test #'equal)))))))))

;;; --- general Apollonius (any line / circle / arc mix) -----------------------
;;;
;;; A solution circle (cx cy r) tangent with sign s to:
;;;   a LINE   (unit normal N, offset c0 = N.P):  N.(cx cy) - s r = c0   [linear]
;;;   a CIRCLE (centre C, radius R): (cx-Cx)^2+(cy-Cy)^2 = (R + s r)^2   [nonlinear]
;;; Expanding a circle gives  Q + a cx + b cy + c r + d = 0  with the common
;;; Q = cx^2 + cy^2 - r^2, so DIFFERENCING two circle equations cancels Q and
;;; yields a linear equation. From any mix we gather two linear equations (lines
;;; as-is, circle pairs by difference), solve cx, cy as affine functions of r,
;;; substitute into one full circle equation, and solve the resulting quadratic
;;; in r. Enumerating the eight tangency-sign combinations gives every Apollonius
;;; circle; pure three-line LLL stays on circle-ttt-lines.

(defun %solve-quadratic (a b c)
  "Real roots of A x^2 + B x + C = 0 (handling the linear A~0 case)."
  (cond ((< (abs a) *tangent-eps*)
         (if (< (abs b) *tangent-eps*) '() (list (/ (- c) b))))
        (t (let ((disc (- (* b b) (* 4 a c))))
             (cond ((< disc (- *tangent-eps*)) '())
                   ((<= disc *tangent-eps*) (list (/ (- b) (* 2 a))))
                   (t (let ((s (sqrt disc)))
                        (list (/ (+ (- b) s) (* 2 a))
                              (/ (- (- b) s) (* 2 a))))))))))

(defun %tangent-line-eq (target s)
  "(A B C D) meaning A cx + B cy + C r = D for a :LINE TARGET with tangency sign S."
  (multiple-value-bind (p0x p0y nx ny) (%line-normal target)
    (list nx ny (- s) (+ (* nx p0x) (* ny p0y)))))

(defun %tangent-circle-coeffs (target s)
  "(a b c d) for a :CIRCLE / :ARC TARGET with sign S, the non-Q part of the full
tangency equation cx^2 + cy^2 - r^2 + a cx + b cy + c r + d = 0."
  (destructuring-bind (cx cy r) (%target-center-radius target)
    (list (* -2d0 cx) (* -2d0 cy) (* -2d0 r s)
          (- (+ (* cx cx) (* cy cy)) (* r r)))))

(defun %circle-diff-eq (c1 c2)
  "Linear equation (A B C D), A cx + B cy + C r = D, from differencing two circle
coefficient lists (the common Q cancels)."
  (destructuring-bind (a1 b1 cc1 d1) c1
    (destructuring-bind (a2 b2 cc2 d2) c2
      (list (- a1 a2) (- b1 b2) (- cc1 cc2) (- (- d1 d2))))))

(defun %apollonius-solve (l1 l2 c0)
  "Given two linear equations L1, L2 ((A B C D) = A cx + B cy + C r = D) and one
full circle coefficient list C0 ((a b c d)), return the (cons (x y) r) solutions:
solve L1, L2 for cx, cy affine in r, substitute into C0, solve the quadratic."
  (destructuring-bind (a1 b1 cc1 d1) l1
    (destructuring-bind (a2 b2 cc2 d2) l2
      (let ((det (- (* a1 b2) (* a2 b1))))
        (when (> (abs det) *tangent-eps*)
          (let* ((ax0 (/ (- (* d1 b2) (* d2 b1)) det))
                 (axr (/ (- (* cc2 b1) (* cc1 b2)) det))
                 (ay0 (/ (- (* a1 d2) (* a2 d1)) det))
                 (ayr (/ (- (* a2 cc1) (* a1 cc2)) det)))
            (destructuring-bind (ca cb cc cd) c0
              (let* ((qa (+ (* axr axr) (* ayr ayr) -1d0))
                     (qb (+ (* 2 (+ (* ax0 axr) (* ay0 ayr)))
                            (* ca axr) (* cb ayr) cc))
                     (qc (+ (* ax0 ax0) (* ay0 ay0) (* ca ax0) (* cb ay0) cd)))
                (loop for r in (%solve-quadratic qa qb qc)
                      when (> r *tangent-eps*)
                        collect (cons (list (+ ax0 (* axr r)) (+ ay0 (* ayr r)))
                                      r))))))))))

(defun %apollonius-signed (t1 t2 t3 s1 s2 s3)
  "The (cons (x y) r) solution circles tangent to the three targets with the given
signs. At least one target must be a :CIRCLE / :ARC (pure LLL is circle-ttt-lines)."
  (let ((lines '()) (circs '()))
    (dolist (os (list (cons t1 s1) (cons t2 s2) (cons t3 s3)))
      (if (eq (first (car os)) :line)
          (push os lines)
          (push os circs)))
    (setf lines (nreverse lines) circs (nreverse circs))
    (when circs
      (let ((eqs (mapcar (lambda (o) (%tangent-line-eq (car o) (cdr o))) lines))
            (cc (mapcar (lambda (o) (%tangent-circle-coeffs (car o) (cdr o))) circs)))
        (loop for k from 1 below (length cc)
              while (< (length eqs) 2)
              do (setf eqs (append eqs (list (%circle-diff-eq (first cc) (nth k cc))))))
        (when (>= (length eqs) 2)
          (%apollonius-solve (first eqs) (second eqs) (first cc)))))))

(defun circle-ttt-general (t1 t2 t3)
  "The centre+radius (cons (x y) . r) of a circle tangent to three targets with at
least one curved (:CIRCLE / :ARC), chosen by the pick points over all eight sign
combinations and filtered to touch every arc on its sweep, or NIL."
  (let ((cands '()))
    (dolist (s1 '(1d0 -1d0))
      (dolist (s2 '(1d0 -1d0))
        (dolist (s3 '(1d0 -1d0))
          (dolist (sol (%apollonius-signed t1 t2 t3 s1 s2 s3))
            (when (%candidate-valid-p (car sol) (cdr sol) (list t1 t2 t3))
              (push sol cands))))))
    (let ((best (%tangent-choose (mapcar #'car cands) (list t1 t2 t3))))
      (when best (find best cands :key #'car :test #'equal)))))

;;; --- ellipse in Ttt (numerical; one ellipse + two line/circle/arc) ----------
;;;
;;; Ttt with an ellipse has no Apollonius linearisation and the RADIUS is unknown,
;;; so it is solved over the driver ellipse's parameter t. The centre lies on the
;;; ellipse normal, C = P(t) + sgn R n(t); the FIRST other target fixes R(t) in
;;; closed form along that normal ray (a quadratic for a line, linear for a
;;; circle/arc, per tangency branch), and the SECOND other target's tangency
;;; residual is rooted over t by bracketing + bisection. One ellipse + two
;;; line/circle/arc targets; two or three ellipses stay deferred.

(defun %tangent-quadratic-roots (a b c)
  "The real roots of A x^2 + B x + C = 0, as a list (0, 1 or 2); linear when A ~ 0."
  (if (< (abs a) *tangent-eps*)
      (if (< (abs b) *tangent-eps*) '() (list (/ (- c) b)))
      (let ((disc (- (* b b) (* 4d0 a c))))
        (if (minusp disc)
            '()
            (let ((sq (sqrt disc)))
              (list (/ (- (- b) sq) (* 2d0 a)) (/ (+ (- b) sq) (* 2d0 a))))))))

(defun %ttt-tangent-error (center radius other branch)
  "Signed tangency error of circle (CENTER RADIUS) to OTHER on BRANCH: a :LINE gives
|signed distance| - RADIUS (BRANCH ignored); a :CIRCLE/:ARC gives centre distance
minus (r + RADIUS) on :EXT, minus |r - RADIUS| on :INT."
  (ecase (first other)
    (:line
     (multiple-value-bind (ax ay nx ny) (%line-normal other)
       (- (abs (+ (* (- (first center) ax) nx) (* (- (second center) ay) ny))) radius)))
    ((:circle :arc)
     (destructuring-bind (ocx ocy orr) (%target-center-radius other)
       (let ((dd (sqrt (+ (expt (- (first center) ocx) 2) (expt (- (second center) ocy) 2)))))
         (ecase branch
           (:ext (- dd (+ orr radius)))
           (:int (- dd (abs (- orr radius))))))))))

(defun %ttt-branches (target)
  "The tangency branch keywords to enumerate for TARGET as the radius-solving other:
a :LINE has the two quadratic roots (:LO / :HI), a :CIRCLE/:ARC the two tangencies
(:EXT / :INT)."
  (ecase (first target) (:line '(:lo :hi)) ((:circle :arc) '(:ext :int))))

(defun %ttt-radius-on-normal (p n sgn other branch)
  "The radius R > 0 (or NIL) of a circle centred on the ray C = P + SGN R n that is
tangent to OTHER on BRANCH. For a :LINE, BRANCH :LO / :HI selects the first / second
quadratic root of |a.(P-P0) + R sgn(a.n)| = R; for a :CIRCLE/:ARC the tangency is
linear in R, BRANCH :EXT / :INT."
  (let ((px (first p)) (py (second p)) (nx (first n)) (ny (second n)))
    (ecase (first other)
      (:line
       (multiple-value-bind (ax ay lnx lny) (%line-normal other)
         (let* ((aa (+ (* (- px ax) lnx) (* (- py ay) lny)))
                (bb (* sgn (+ (* nx lnx) (* ny lny))))
                (roots (%tangent-quadratic-roots (- (* bb bb) 1d0) (* 2d0 aa bb) (* aa aa)))
                (r (ecase branch (:lo (first roots)) (:hi (second roots)))))
           (and r (> r *tangent-eps*) r))))
      ((:circle :arc)
       (destructuring-bind (ocx ocy orr) (%target-center-radius other)
         (let* ((wx (- px ocx)) (wy (- py ocy))
                (num (- (* orr orr) (+ (* wx wx) (* wy wy))))
                (dn (* sgn (+ (* nx wx) (* ny wy))))
                (den (ecase branch
                       (:ext (- (* 2d0 dn) (* 2d0 orr)))
                       (:int (+ (* 2d0 dn) (* 2d0 orr))))))
           (when (> (abs den) *tangent-eps*)
             (let ((r (/ num den))) (and (> r *tangent-eps*) r)))))))))

(defun %ttt-ellipse-bisect (fn a b)
  "A root in [A B] of residual FN (first value a number, or NIL mid-interval -> fall
back to the midpoint). A and B straddle zero."
  (let ((fa (nth-value 0 (funcall fn a))))
    (when (numberp fa)
      (loop repeat 60
            for m = (* 0.5d0 (+ a b))
            for fm = (nth-value 0 (funcall fn m))
            do (cond ((not (numberp fm)) (return m))
                     ((<= (abs fm) 1d-13) (return m))
                     ((minusp (* fa fm)) (setf b m))
                     (t (setf a m fa fm)))
            finally (return (* 0.5d0 (+ a b)))))))

(defun %ellipse-ttt-centers (te o2 o3)
  "Centre+radius conses ((x y) . r) of circles tangent to the :ELLIPSE TE (scanned
over its sweep, both normal sides), to O2 (radius solved closed-form) and to O3 (its
tangency residual rooted over TE's parameter). O2 / O3 are :LINE / :CIRCLE / :ARC."
  (destructuring-bind (k cx cy mjx mjy mnx mny s sw px py) te
    (declare (ignore k cx cy mjx mjy mnx mny px py))
    (let ((out '()) (n *ellipse-tangent-samples*))
      (dolist (sgn '(1d0 -1d0))
        (dolist (o2b (%ttt-branches o2))
          (dolist (o3b (%ttt-branches o3))
            (flet ((cr (th)
                     (let* ((p (%tangent-ellipse-point te th)) (nn (%ellipse-normal te th))
                            (r (%ttt-radius-on-normal p nn sgn o2 o2b)))
                       (when r
                         (let ((c (list (+ (first p) (* sgn r (first nn)))
                                        (+ (second p) (* sgn r (second nn))))))
                           (values (%ttt-tangent-error c r o3 o3b) c r))))))
              (let ((prev-th s) (prev-f (nth-value 0 (cr s))))
                (loop for i from 1 to n
                      for th = (+ s (* sw (/ i (float n 1d0))))
                      for f = (nth-value 0 (cr th))
                      do (when (and (numberp prev-f) (numberp f)
                                    (or (<= (abs f) 1d-12) (minusp (* prev-f f))))
                           (let ((root (%ttt-ellipse-bisect #'cr prev-th th)))
                             (when root
                               (multiple-value-bind (rf c r) (cr root)
                                 (declare (ignore rf))
                                 (when (and c r (> r *tangent-eps*)
                                            (%candidate-valid-p c r (list te o2 o3)))
                                   (push (cons c r) out))))))
                         (setf prev-th th prev-f f)))))))
      out)))

(defun %dedup-ttt (cands)
  "CANDS ((x y) . r) with near-duplicates (same centre AND radius within *TANGENT-EPS*)
removed. Two circles may share a centre with different radii (an external and an
internal tangency), so the radius is part of the key -- the centre-based pick heuristic
cannot then separate two same-centre candidates, a known limitation for that case."
  (let ((out '()))
    (dolist (c cands (nreverse out))
      (unless (find-if (lambda (o)
                         (and (< (abs (- (first (car c)) (first (car o)))) *tangent-eps*)
                              (< (abs (- (second (car c)) (second (car o)))) *tangent-eps*)
                              (< (abs (- (cdr c) (cdr o))) *tangent-eps*)))
                       out)
        (push c out)))))

(defun circle-ttt-ellipse (t1 t2 t3)
  "The centre+radius (cons (x y) . r) of a circle tangent to three targets, exactly
ONE an :ELLIPSE and the other two :LINE / :CIRCLE / :ARC, chosen by the pick points,
or NIL. Numerical over the ellipse parameter and radius
(deferred-cadgui-circle-tangent-curved); two or three ellipses stay unsolved."
  (let* ((tts (list t1 t2 t3))
         (te (find :ellipse tts :key #'first))
         (others (remove te tts :test #'eq)))
    (when (and te (= 1 (count :ellipse tts :key #'first))
               (every (lambda (x) (member (first x) '(:line :circle :arc))) others))
      (destructuring-bind (o2 o3) others
        (let* ((cands (%dedup-ttt (append (%ellipse-ttt-centers te o2 o3)
                                          (%ellipse-ttt-centers te o3 o2))))
               (best (%tangent-choose (mapcar #'car cands) tts)))
          (when best (find best cands :key #'car :test #'equal)))))))

(defun %two-ellipse-ttt-centers (te1 te2 o)
  "Centre+radius conses ((x y) . r) of circles tangent to :ELLIPSE TE1 (scanned over its
sweep, both normal sides), to O (:LINE / :CIRCLE / :ARC, radius solved closed-form on the
TE1 normal by %TTT-RADIUS-ON-NORMAL) and to :ELLIPSE TE2 (its nearest perpendicular foot
at that same radius). TE1's touch is on its sweep by construction; TE2's is validated as a
genuine on-sweep perpendicular foot (%ELLIPSE-ELLIPSE-TOUCH-VALID-P) and O's by
%CANDIDATE-VALID-P (arc sweep / segment)."
  (destructuring-bind (k cx cy mjx mjy mnx mny s sw px py) te1
    (declare (ignore k cx cy mjx mjy mnx mny px py))
    (let ((out '()) (n *ellipse-tangent-samples*))
      (dolist (sgn '(1d0 -1d0))
        (dolist (ob (%ttt-branches o))
          (flet ((resid (th)
                   (let* ((p (%tangent-ellipse-point te1 th)) (nn (%ellipse-normal te1 th))
                          (r (%ttt-radius-on-normal p nn sgn o ob)))
                     (when r
                       (let ((c (list (+ (first p) (* sgn r (first nn)))
                                      (+ (second p) (* sgn r (second nn))))))
                         (values (- (%ellipse-nearest-foot te2 c) r) c r))))))
            (let ((prev-th s) (prev-f (nth-value 0 (resid s))))
              (loop for i from 1 to n
                    for th = (+ s (* sw (/ i (float n 1d0))))
                    for f = (nth-value 0 (resid th))
                    do (when (and (numberp prev-f) (numberp f)
                                  (or (<= (abs f) 1d-12) (minusp (* prev-f f))))
                         (let ((root (%ttt-ellipse-bisect #'resid prev-th th)))
                           (when root
                             (multiple-value-bind (rf c r) (resid root)
                               (declare (ignore rf))
                               (when (and c r (> r *tangent-eps*)
                                          (%ellipse-ellipse-touch-valid-p te2 c r)
                                          (%candidate-valid-p c r (list o)))
                                 (push (cons c r) out))))))
                       (setf prev-th th prev-f f))))))
      out)))

(defun circle-ttt-two-ellipses (t1 t2 t3)
  "The centre+radius (cons (x y) . r) of a circle tangent to three targets, exactly TWO an
:ELLIPSE and the third a :LINE / :CIRCLE / :ARC, chosen by the pick points, or NIL.
Numerical (deferred-cadgui-circle-tangent-residual-cases): scan each ellipse's sweep (both
normal sides) for a trial centre on its normal whose radius makes the circle tangent to the
third target, requiring the OTHER ellipse's nearest perpendicular foot to be at that radius;
both scan orderings are tried and the candidates deduped. Three ellipses stay deferred (a
two-parameter numerical solve)."
  (let* ((tts (list t1 t2 t3))
         (es (remove-if-not (lambda (x) (eq (first x) :ellipse)) tts))
         (o (find-if-not (lambda (x) (eq (first x) :ellipse)) tts)))
    (when (and (= 2 (length es)) o (member (first o) '(:line :circle :arc)))
      (destructuring-bind (e1 e2) es
        (let* ((cands (%dedup-ttt (append (%two-ellipse-ttt-centers e1 e2 o)
                                          (%two-ellipse-ttt-centers e2 e1 o))))
               (best (%tangent-choose (mapcar #'car cands) tts)))
          (when best (find best cands :key #'car :test #'equal)))))))

(defun circle-ttt (t1 t2 t3)
  "The centre+radius (cons (x y) . r) of a circle tangent to three targets, chosen
by the pick points: three LINEs via circle-ttt-lines, any line/circle/arc mix via the
general Apollonius solver, exactly one ellipse (two others line/circle/arc) via the
numerical single-ellipse solver, exactly two ellipses (third line/circle/arc) via the
numerical two-ellipse solver. NIL when no (on-sweep) solution exists, and for three ellipse
targets (still deferred -- deferred-cadgui-circle-tangent-residual-cases)."
  (when (and t1 t2 t3)
    (let ((ne (count :ellipse (list t1 t2 t3) :key #'first)))
      (cond
        ((zerop ne)
         (if (and (eq (first t1) :line) (eq (first t2) :line) (eq (first t3) :line))
             (circle-ttt-lines t1 t2 t3)
             (circle-ttt-general t1 t2 t3)))
        ((= ne 1) (circle-ttt-ellipse t1 t2 t3))
        ((= ne 2) (circle-ttt-two-ellipses t1 t2 t3))
        (t nil)))))

;;; --- the engine commands ----------------------------------------------------

(defun %cmd-select-tangent (host tokens prompt)
  "Read a pick point (from the leading TOKENS or, failing that, prompted through
the park seam after PROMPT) and resolve it to a %TANGENT-TARGET under it.
Returns (values TARGET-or-NIL REMAINING-TOKENS). A point that hits nothing, or
hits an unsupported object kind, yields NIL."
  (let ((p (%command-token-point (first tokens))))
    (if p
        (pop tokens)
        ;; No leading point token: read one interactively through the host input
        ;; protocol (cadgui reads a pick; a headless host has no interactive
        ;; input and returns NIL, so the command aborts cleanly).
        (setf p (ignore-errors (host-getpoint host (or prompt "")))))
    (if (null p)
        (values nil tokens)
        (let ((entity (%pick-entity host (%xy p))))
          (values (and entity (%tangent-target host entity (%xy p))) tokens)))))

(defun %draw-tangent-circle (host center radius)
  "Add a CIRCLE of RADIUS at CENTER (x y) on the current layer, as the engine's
centre+radius CIRCLE does. Nothing when CENTER is NIL or RADIUS is not positive."
  (when (and center radius (plusp radius))
    (%command-entity host
                     (list (cons 0 "CIRCLE")
                           (cons 8 (%current-layer-name host))
                           (cons 10 (list (first center) (second center) 0.0d0))
                           (cons 40 radius)))))

(defun %cmd-circle-ttr (host tokens)
  "CLAL-CIRCLE-TTR: select two tangent objects (lines, circles, arcs, ellipses or
polyline spans), read a radius, and draw the circle of that radius tangent to
both, the solution nearest the pick points (deferred-cadgui-circle-tangent-geometry,
-curved). One ellipse target is solved numerically over its parameter; two
ellipses are not yet handled. The cadgui CIRCLE action form reaches this through
the Ttr keyword."
  (multiple-value-bind (t1 tokens) (%cmd-select-tangent host tokens "Select first tangent object: ")
    (multiple-value-bind (t2 tokens) (%cmd-select-tangent host tokens "Select second tangent object: ")
      (when (and t1 t2)
        (let ((radius (let ((rtok (%command-token-number (first tokens))))
                        (if rtok (progn (pop tokens) rtok)
                            ;; No radius token: read one through the host input
                            ;; protocol (a headless host returns NIL -> abort).
                            (ignore-errors
                             (host-getdist host "Specify radius of circle: " :base '(0d0 0d0)))))))
          (when (and radius (plusp radius))
            (%draw-tangent-circle host (circle-ttr t1 t2 radius) radius))))
      tokens)))

(defun %cmd-circle-ttt (host tokens)
  "CLAL-CIRCLE-TTT: select three tangent objects (lines, circles, arcs) and draw
the circle tangent to all three, the solution nearest the pick points -- the
general Apollonius problem, solved over all tangency-sign combinations (three
lines use the tritangent construction). A solution must touch each arc on its
drawn sweep; when none exists it is reported, not faked."
  (multiple-value-bind (t1 tokens) (%cmd-select-tangent host tokens "Select first tangent object: ")
    (multiple-value-bind (t2 tokens) (%cmd-select-tangent host tokens "Select second tangent object: ")
      (multiple-value-bind (t3 tokens) (%cmd-select-tangent host tokens "Select third tangent object: ")
        (when (and t1 t2 t3)
          (let ((sol (circle-ttt t1 t2 t3)))
            (if sol
                (%draw-tangent-circle host (car sol) (cdr sol))
                (host-prompt host "No tangent circle touches all three on their drawn spans. "))))
        tokens))))

(define-cador-command "CLAL-CIRCLE-TTR" '%cmd-circle-ttr)
(define-cador-command "CLAL-CIRCLE-TTT" '%cmd-circle-ttt)
