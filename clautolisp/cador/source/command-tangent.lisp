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
;;;; SCOPE (this increment): the tangent objects are LINEs and CIRCLEs for Ttr,
;;;; and three LINEs for Ttt. Other object kinds (arcs, ellipses, polylines) and
;;;; Ttt with curved objects are the general Apollonius problem and are deferred
;;;; (deferred-cadgui-circle-tangent-curved). Each construction offers up to
;;;; several solutions; the one nearest the pick points is chosen, as the vendors
;;;; do. Geometry is planar (the z of the result is 0).

;;; --- tangent targets: the selected object reduced to its tangency geometry ---

(defun %tangent-target (entity pick)
  "ENTITY reduced to a tangency target carrying the PICK point (x y) that chose
it: (:LINE AX AY BX BY PX PY) for a line (treated as its infinite line), or
(:CIRCLE CX CY R PX PY) for a circle. NIL for an unsupported kind."
  (let ((data (entity-handle-data entity))
        (px (%num (first pick))) (py (%num (second pick))))
    (flet ((g (code) (cdr (assoc code data :test #'group-code-equal-p))))
      (case (entity-handle-kind entity)
        (:line (let ((a (%xy (g 10))) (b (%xy (g 11))))
                 (list :line (first a) (second a) (first b) (second b) px py)))
        (:circle (let ((c (%xy (g 10))))
                   (list :circle (first c) (second c) (%num (g 40)) px py)))
        (t nil)))))

(defun %tangent-target-pick (target)
  "TARGET's pick point (x y)."
  (ecase (first target)
    (:line (list (nth 5 target) (nth 6 target)))
    (:circle (list (nth 4 target) (nth 5 target)))))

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

(defun circle-ttr (t1 t2 radius)
  "The centre (x y) of the circle of RADIUS tangent to targets T1 and T2, chosen
by their pick points, or NIL when none exists (e.g. parallel lines farther apart
than 2*RADIUS). T1/T2 are %TANGENT-TARGETs; RADIUS > 0."
  (when (and t1 t2 (plusp radius))
    (let ((cands '()))
      (dolist (l1 (%target-loci t1 radius))
        (dolist (l2 (%target-loci t2 radius))
          (dolist (p (%locus-intersections l1 l2))
            (push p cands))))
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
  "CLAL-CIRCLE-TTT: select three tangent objects and draw the circle tangent to
all three, the solution nearest the pick points. This increment supports three
LINEs (the tritangent circles of the triangle they form); curved objects are
deferred (deferred-cadgui-circle-tangent-curved)."
  (multiple-value-bind (t1 tokens) (%cmd-select-tangent host tokens "Select first tangent object: ")
    (multiple-value-bind (t2 tokens) (%cmd-select-tangent host tokens "Select second tangent object: ")
      (multiple-value-bind (t3 tokens) (%cmd-select-tangent host tokens "Select third tangent object: ")
        (when (and t1 t2 t3)
          (let ((sol (circle-ttt-lines t1 t2 t3)))
            (if sol
                (%draw-tangent-circle host (car sol) (cdr sol))
                (host-prompt host "Ttt supports three lines in this release. "))))
        tokens))))

(define-cador-command "CLAL-CIRCLE-TTR" '%cmd-circle-ttr)
(define-cador-command "CLAL-CIRCLE-TTT" '%cmd-circle-ttt)
