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
;;;; tangent along the span nearest the pick: a bulged span reduces to an :ARC
;;;; (sweep-constrained like a standalone ARC), a straight span to a :LINE (its
;;;; infinite line, as a standalone LINE). Still deferred
;;;; (deferred-cadgui-circle-tangent-curved): ELLIPSE tangents, old-style (VERTEX-run)
;;;; POLYLINE spans, clipping a straight span's tangent to the finite segment, and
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

(defun %lwpolyline-tangent-target (entity px py)
  "The LWPOLYLINE span nearest the pick (PX PY) reduced to a tangency target: an :ARC
target (sweep-constrained) for a bulged span, else a :LINE target (its infinite line, as
for a standalone LINE). NIL when the polyline has no span."
  (let* ((spans (%lwpolyline-tangent-spans entity))
         (best (when spans
                 (first (stable-sort (copy-list spans) #'<
                                     :key (lambda (s) (%span-distance s px py)))))))
    (when best
      (destructuring-bind (ax ay bx by bulge) best
        (let ((arc (%span-arc ax ay bx by bulge)))
          (if arc
              (destructuring-bind (cx cy r sa ea) arc
                (list :arc cx cy r sa ea px py))
              (list :line ax ay bx by px py)))))))

(defun %tangent-target (entity pick)
  "ENTITY reduced to a tangency target carrying the PICK point (x y) that chose
it: (:LINE AX AY BX BY PX PY) for a line (its infinite line), (:CIRCLE CX CY R PX
PY) for a circle, or (:ARC CX CY R START END PX PY) for an arc (its underlying
circle plus the drawn sweep START->END, CCW radians). An LWPOLYLINE reduces to the
target of its span nearest the pick (a bulged span -> an :ARC, a straight span ->
a :LINE). NIL for an unsupported kind."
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
        (:lwpolyline (%lwpolyline-tangent-target entity px py))
        (t nil)))))

(defun %tangent-target-pick (target)
  "TARGET's pick point (x y)."
  (ecase (first target)
    (:line (list (nth 5 target) (nth 6 target)))
    (:circle (list (nth 4 target) (nth 5 target)))
    (:arc (list (nth 6 target) (nth 7 target)))))

(defun %tangent-point-on (target center)
  "The point where a circle centred at CENTER (x y) touches TARGET: the foot of
the perpendicular from CENTER to a line, or the point on a circle in CENTER's
direction. Used to pick the solution nearest the pick points."
  (ecase (first target)
    (:line (destructuring-bind (k ax ay bx by px py) target
             (declare (ignore k px py))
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
                  (list (+ cx (* r (/ vx len))) (+ cy (* r (/ vy len))))))))))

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
    (:line (destructuring-bind (k ax ay bx by px py) target
             (declare (ignore k px py))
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

(defun %candidate-valid-p (center radius targets)
  "True iff a solution circle of RADIUS at CENTER touches every :ARC target on its
drawn sweep. Non-arc targets impose no sweep constraint."
  (every (lambda (target)
           (or (not (eq (first target) :arc))
               (%ccw-between-p (nth 4 target) (nth 5 target)
                               (%arc-touch-angle target center radius))))
         targets))

(defun circle-ttr (t1 t2 radius)
  "The centre (x y) of the circle of RADIUS tangent to targets T1 and T2, chosen
by their pick points, or NIL when none exists (e.g. parallel lines farther apart
than 2*RADIUS, or no solution whose touch lies on an arc's sweep). T1/T2 are
%TANGENT-TARGETs (:LINE / :CIRCLE / :ARC); RADIUS > 0."
  (when (and t1 t2 (plusp radius))
    (let ((cands '()))
      (dolist (l1 (%target-loci t1 radius))
        (dolist (l2 (%target-loci t2 radius))
          (dolist (p (%locus-intersections l1 l2))
            (when (%candidate-valid-p p radius (list t1 t2))
              (push p cands)))))
      (%tangent-choose cands (list t1 t2)))))

(defun %tg-solve-2x2 (a11 a12 b1 a21 a22 b2)
  "Solve the 2x2 system [a11 a12; a21 a22][x y]=[b1 b2]; NIL if singular."
  (let ((det (- (* a11 a22) (* a12 a21))))
    (when (> (abs det) *tangent-eps*)
      (list (/ (- (* b1 a22) (* b2 a12)) det)
            (/ (- (* a11 b2) (* a21 b1)) det)))))

(defun %line-normal (target)
  "(values P0x P0y Nx Ny) for a :LINE TARGET: a point on it and its unit normal."
  (destructuring-bind (k ax ay bx by px py) target
    (declare (ignore k px py))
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
            (let ((best (%tangent-choose (mapcar #'car cands) (list t1 t2 t3))))
              (when best
                (assoc best cands :test #'equal)))))))))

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

(defun circle-ttt (t1 t2 t3)
  "The centre+radius (cons (x y) . r) of a circle tangent to three targets, chosen
by the pick points: three LINEs via circle-ttt-lines, any curved mix via the
general Apollonius solver. NIL when no (on-sweep) solution exists."
  (when (and t1 t2 t3)
    (if (and (eq (first t1) :line) (eq (first t2) :line) (eq (first t3) :line))
        (circle-ttt-lines t1 t2 t3)
        (circle-ttt-general t1 t2 t3))))

;;; --- the engine commands ----------------------------------------------------

(defun %cmd-select-tangent (host tokens prompt)
  "Read a pick point (from the leading TOKENS or, failing that, prompted through
the park seam after PROMPT) and resolve it to a %TANGENT-TARGET under it.
Returns (values TARGET-or-NIL REMAINING-TOKENS). A point that hits nothing, or
hits an unsupported object kind, yields NIL."
  (let ((p (%command-token-point (first tokens))))
    (if p
        (pop tokens)
        (progn (when prompt (host-prompt host prompt))
               (setf p (%cmd-prompt-point host))))
    (if (null p)
        (values nil tokens)
        (let ((entity (%pick-entity host (%xy p))))
          (values (and entity (%tangent-target entity (%xy p))) tokens)))))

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
  "CLAL-CIRCLE-TTR: select two tangent objects (lines/circles), read a radius,
and draw the circle of that radius tangent to both, the solution nearest the
pick points (deferred-cadgui-circle-tangent-geometry). The cadgui CIRCLE action
form reaches this through the Ttr keyword."
  (multiple-value-bind (t1 tokens) (%cmd-select-tangent host tokens "Select first tangent object: ")
    (multiple-value-bind (t2 tokens) (%cmd-select-tangent host tokens "Select second tangent object: ")
      (when (and t1 t2)
        (let ((radius (let ((rtok (%command-token-number (first tokens))))
                        (if rtok (progn (pop tokens) rtok)
                            (progn (host-prompt host "Specify radius of circle: ")
                                   (%cmd-prompt-radius host '(0d0 0d0)))))))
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
