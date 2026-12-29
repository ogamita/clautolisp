(in-package #:clautolisp.autolisp-host)

;;;; Curve geometry — the analytic model behind vlax-curve-* and the
;;;; geometric ActiveX properties (ArcLength, TotalAngle, Length, Area, ...).
;;;;
;;;; It lives in the host layer because BOTH consumers sit on top of it and
;;;; must agree: the vlax-curve-* builtins (autolisp-builtins-core) and the
;;;; cador ActiveX property bridge (cador/vlax-api). Neither depends on the
;;;; other.
;;;;
;;;; Input is the entget DXF of the curve (entget conventions: angles in
;;;; RADIANS, points WCS for LINE, OCS = WCS for the default +Z normal); a
;;;; 2D POLYLINE also needs the entget DXF of its VERTEX entities.
;;;;
;;;; Parameter conventions (AcDbCurve; MEASURED on AutoCAD 2022 GUI and
;;;; AcCoreConsole, BricsCAD V25 Windows and V26 macOS by the
;;;; curve-geometry:probe:* jobs, 2026-10-08 -- see
;;;; issues/*/cador-curve-length-and-sampling.issue for every data point):
;;;;   LINE        param = distance from the start point, 0 .. length;
;;;;   RAY / XLINE param = distance along the unit direction;
;;;;   CIRCLE      param = angle in radians, 0 .. 2pi;
;;;;   ARC         param = angle in radians, start angle .. end angle, the end
;;;;               angle raised by 2pi when it is not above the start angle;
;;;;   LWPOLYLINE / 2D / 3D POLYLINE
;;;;               param = vertex index + fraction of the segment, 0 .. n-1
;;;;               (open) or 0 .. n (closed); on a bulge (arc) segment the
;;;;               fraction is proportional to the swept angle.
;;;; Distances are arc lengths from the start of the curve: a bulge segment
;;;; contributes R * |theta|, theta = 4 * atan(bulge).
;;;;
;;;;   ELLIPSE     param = angle, 41 .. 42, raised by 2pi when 42 is not above 41;
;;;;   SPLINE      param = that of its knots.
;;;; The last two are the type :SMOOTH, in smooth-curves.lisp.
;;;;
;;;; What happens OUTSIDE the curve, at its ends and off it differs per entity
;;;; and per PRODUCT (the measured behaviour, AutoCAD's for every dialect but
;;;; the BricsCAD ones). The rules live in the functions below, each with its
;;;; evidence; the product is the current evaluation dialect's.

(defparameter *curve-point-tolerance* 1d-10
  "Absolute distance under which a point counts as lying on a curve (the
AcGe default equalPoint tolerance). Both vendors reject a point 1e-7 off an
ARC, a LINE or a 2D POLYLINE (measured); it is widened by the magnitude of
the coordinates (see %POINT-TOLERANCE) so that rounding on real-world
coordinates does not reject a point computed on the curve.")

(defparameter *curve-param-tolerance* 1d-9
  "Relative slack accepted on a parameter or distance at a curve's ends.")

(defparameter *curve-bricscad-dist-tolerance* 1d-3
  "How far past an end, as a DISTANCE, BricsCAD's getParamAtDist still
answers the end's param (probe curve-geometry, second round, BricsCAD V26
macOS, 2026-10-24): up to 1e-4 past either end it does, 1e-2 past it answers
the curve's LENGTH; the threshold lies in (1e-4, 1e-2).")

(defparameter *curve-autocad-lwpolyline-dist-slack* 5d-7
  "AutoCAD 2022's LWPOLYLINE getParamAtDist: 1e-8 and 1e-7 past the length
answer the end param, 1e-6 nil; ANY distance below 0 (-1e-8) is nil (probe
curve-geometry second round, job 17435959369).")

(defparameter *curve-bricscad-arc-extrapolation* 5d-9
  "Up to how far past an end BricsCAD's getParamAtDist on an ARC still
EXTRAPOLATES: 1e-9 past the length answers end + 1e-10 (R 10), 1e-8 answers
the end itself (same runs, first and second round); in [1e-9, 1e-8).")

(defparameter *curve-bricscad-arc-param-slack* 1d-3
  "How far past its end PARAM BricsCAD's getDistAtParam still answers an
ARC's length: 1e-4 rad yes, 1e-2 nil (same run); in [1e-4, 1e-2).")

(defparameter *curve-bricscad-polyline-param-slack* 5d-5
  "The same for an LWPOLYLINE / 2D POLYLINE: 1e-5 yes, 1e-4 nil (same run);
in [1e-5, 1e-4). Not a distance: on the ARC 1e-4 rad is 1e-3 along it and
accepted, on the polyline 1e-4 is 1e-3 along a straight end segment and
refused.")

(defconstant +two-pi+ (* 2 pi))

;;; --- product --------------------------------------------------------------

(defun current-curve-product ()
  "The product whose curve behaviour applies: :BRICSCAD under a BricsCAD
dialect, :AUTOCAD otherwise (AutoCAD is the behavioural template of the
strict, autocad, clautolisp and lax dialects)."
  (let ((dialect (ignore-errors
                  (clautolisp.autolisp-runtime:current-evaluation-dialect))))
    (if (and dialect
             (eq :bricscad (ignore-errors
                            (clautolisp.autolisp-reader:autolisp-dialect-product dialect))))
        :bricscad
        :autocad)))

(defun %bricscad-p (curve) (eq (getf curve :product) :bricscad))

;;; --- small vector kit ---------------------------------------------------

(defun %cg-d (x) (coerce (if (realp x) x 0) 'double-float))
(defun %cg-v (p &optional (z 0.0d0))
  "Coerce a point list to (x y z) doubles; a 2D point takes Z."
  (list (%cg-d (nth 0 p)) (%cg-d (nth 1 p))
        (if (and (consp (cddr p)) (realp (third p))) (%cg-d (third p)) (%cg-d z))))
(defun %cg+ (a b) (mapcar #'+ a b))
(defun %cg- (a b) (mapcar #'- a b))
(defun %cg* (a s) (mapcar (lambda (x) (* x s)) a))
(defun %cg-dot (a b) (reduce #'+ (mapcar #'* a b)))
(defun %cg-len (a) (sqrt (%cg-dot a a)))
(defun %cg-dist (a b) (%cg-len (%cg- a b)))
(defun %cg-unit (a) (let ((l (%cg-len a))) (if (zerop l) a (%cg* a (/ 1.0d0 l)))))
(defun %cg-polar (center radius angle)
  (list (+ (first center) (* radius (cos angle)))
        (+ (second center) (* radius (sin angle)))
        (third center)))
(defun %cg-angle-of (center p)
  (atan (- (second p) (second center)) (- (first p) (first center))))
(defun %cg-norm-angle (a)
  "A in [0, 2pi)."
  (let ((m (mod a +two-pi+))) (if (>= m +two-pi+) 0.0d0 m)))

(defun %cg-string (x)
  (cond ((stringp x) x)
        ((typep x 'clautolisp.autolisp-runtime:autolisp-string)
         (clautolisp.autolisp-runtime:autolisp-string-value x))
        (t x)))

(defun %cg-ref (dxf code)
  (cdr (find-if (lambda (e) (and (consp e) (eql (car e) code))) dxf)))

;;; --- segments -------------------------------------------------------------
;;;
;;; A polyline is a list of segments, each a plist:
;;;   (:kind :line :a A :b B :len L)
;;;   (:kind :arc  :a A :b B :len L :center C :radius R :a0 START-ANGLE
;;;                :theta SIGNED-SWEEP)

(defun make-curve-segment (a b bulge)
  "The segment from A to B (3D points) with BULGE (0 = straight)."
  (let ((chord (%cg-dist a b)))
    (if (or (null bulge) (zerop bulge) (zerop chord))
        (list :kind :line :a a :b b :len chord)
        (let* ((theta (* 4 (atan bulge)))
               (half (/ theta 2))
               (radius (abs (/ chord (* 2 (sin half)))))
               (mid (%cg* (%cg+ a b) 0.5d0))
               (dir (%cg-unit (%cg- b a)))
               (left (list (- (second dir)) (first dir) 0.0d0))
               (center (%cg+ mid (%cg* left (* 0.5d0 chord (/ (cos half) (sin half)))))))
          (setf (third center) (third a))
          (list :kind :arc :a a :b b :center center :radius radius
                :a0 (%cg-angle-of center a) :theta theta
                :len (* radius (abs theta)))))))

(defun %segment-point (seg f)
  "The point at fraction F of SEG; F outside [0, 1] extrapolates along the
segment's own geometry (the AutoCAD 2D POLYLINE below its start)."
  (if (eq (getf seg :kind) :line)
      (%cg+ (getf seg :a) (%cg* (%cg- (getf seg :b) (getf seg :a)) f))
      (cond ((= f 1) (copy-list (getf seg :b)))
            ((= f 0) (copy-list (getf seg :a)))
            (t (%cg-polar (getf seg :center) (getf seg :radius)
                          (+ (getf seg :a0) (* f (getf seg :theta))))))))

(defun %segment-deriv (seg f)
  "First derivative on SEG. Measured: a straight segment answers its chord
vector B - A; a bulge segment answers the tangent of length R (the
derivative with respect to the swept ANGLE, not to the segment fraction),
oriented along the travel."
  (if (eq (getf seg :kind) :line)
      (%cg- (getf seg :b) (getf seg :a))
      (let* ((r (getf seg :radius)) (th (getf seg :theta))
             (ang (+ (getf seg :a0) (* f th)))
             (s (float (signum th) 1d0)))
        (list (* s -1 r (sin ang)) (* s r (cos ang)) 0.0d0))))

(defun %segment-deriv2 (seg f product)
  "Second derivative on SEG: -R (cos, sin) on a bulge segment, multiplied by
the sign of the bulge on AutoCAD (measured: a negative bulge answers
(-5 0 0) on AutoCAD and (5 0 0) on BricsCAD at the same point)."
  (if (eq (getf seg :kind) :line)
      (list 0.0d0 0.0d0 0.0d0)
      (let* ((r (getf seg :radius)) (th (getf seg :theta))
             (ang (+ (getf seg :a0) (* f th)))
             (s (if (eq product :autocad) (float (signum th) 1d0) 1d0)))
        (list (* s -1 r (cos ang)) (* s -1 r (sin ang)) 0.0d0))))

(defun %segment-closest (seg pt &optional extend-start extend-end)
  "(values POINT FRACTION) of the point of SEG nearest PT."
  (if (eq (getf seg :kind) :line)
      (let* ((a (getf seg :a)) (ab (%cg- (getf seg :b) a)) (l2 (%cg-dot ab ab)))
        (if (zerop l2)
            (values (copy-list a) 0.0d0)
            (let ((f (/ (%cg-dot (%cg- pt a) ab) l2)))
              (unless extend-start (setf f (max 0.0d0 f)))
              (unless extend-end (setf f (min 1.0d0 f)))
              (values (%cg+ a (%cg* ab f)) f))))
      (let* ((c (getf seg :center)) (th (getf seg :theta))
             (sweep (abs th))
             (ang (%cg-angle-of c pt))
             (delta (%cg-norm-angle (if (plusp th)
                                        (- ang (getf seg :a0))
                                        (- (getf seg :a0) ang)))))
        (if (<= delta sweep)
            (let ((f (/ delta sweep)))
              (values (%segment-point seg f) f))
            (if (< (%cg-dist pt (getf seg :a)) (%cg-dist pt (getf seg :b)))
                (values (copy-list (getf seg :a)) 0.0d0)
                (values (copy-list (getf seg :b)) 1.0d0))))))

;;; --- parsing ----------------------------------------------------------------

(defun %polyline-vertices-from-lwpolyline (dxf)
  "List of (point bulge) from an LWPOLYLINE's ordered 10/42 groups."
  (let ((z (%cg-d (or (%cg-ref dxf 38) 0))) (out '()))
    (dolist (pair dxf)
      (when (consp pair)
        (case (car pair)
          (10 (push (list (%cg-v (cdr pair) z) 0.0d0) out))
          (42 (when (and out (realp (cdr pair)))
                (setf (second (first out)) (%cg-d (cdr pair))))))))
    (nreverse out)))

(defun %polyline-vertices-from-vertex-dxfs (header vertex-dxfs)
  (let ((z (third (%cg-v (or (%cg-ref header 10) '(0 0 0))))))
    (loop for v in vertex-dxfs
          for flags = (let ((f (%cg-ref v 70))) (if (integerp f) f 0))
          unless (logbitp 4 flags)          ; spline frame control point
            collect (list (%cg-v (%cg-ref v 10) z) (%cg-d (or (%cg-ref v 42) 0))))))

(defun %make-polyline-curve (vertices closed subtype elevation product &optional three-d)
  (if (null (rest vertices))
    ;; one vertex: a curve without length
    (and vertices (list :type :vertex :at (first (first vertices)) :subtype subtype :three-d three-d :product product))
    (let ((segs (loop for (v w) on vertices while w
                      collect (make-curve-segment (first v) (first w) (second v)))))
      (when closed
        (let ((last (car (last vertices))))
          (setf segs (append segs (list (make-curve-segment
                                         (first last) (first (first vertices))
                                         (second last)))))))
      (list :type :polyline :segments segs :closed (and closed t)
            :subtype subtype :three-d three-d :elevation elevation :product product))))

(defun parse-curve-dxf (dxf &optional vertex-dxfs (product (current-curve-product)))
  "Parse the entget DXF of a curve into a descriptor plist, or NIL when the
entity is not an analytically supported curve. VERTEX-DXFS are the entget
lists of a 2D/3D POLYLINE's VERTEX sub-entities. PRODUCT (:autocad or
:bricscad) selects the measured vendor behaviour."
  (let ((type (%cg-string (%cg-ref dxf 0))))
    (cond
      ((equal type "LINE")
       (let ((a (%cg-v (%cg-ref dxf 10))) (b (%cg-v (%cg-ref dxf 11))))
         (list :type :line :start a :end b :length (%cg-dist a b) :product product)))
      ((member type '("RAY" "XLINE") :test #'equal)
       (list :type (if (equal type "RAY") :ray :xline) :product product
             :base (%cg-v (%cg-ref dxf 10)) :dir (%cg-unit (%cg-v (%cg-ref dxf 11)))))
      ((equal type "CIRCLE")
       (list :type :circle :center (%cg-v (%cg-ref dxf 10)) :product product
             :radius (%cg-d (%cg-ref dxf 40))))
      ((equal type "ARC")
       ;; entget angles are RADIANS (only a DXF *file* stores degrees).
       ;; AutoCAD stores them normalised into [0, 2pi) (entmake normalises);
       ;; BricsCAD keeps an entmade angle as given and measures from it: the
       ;; start param is the stored start angle, the end param start +
       ;; (end - start) mod 2pi (measured: 50 = -pi/4, 51 = 7 -> params
       ;; -0.785398 .. 0.716815).
       (let* ((raw-s (%cg-d (%cg-ref dxf 50)))
              (raw-e (%cg-d (%cg-ref dxf 51)))
              (s (if (eq product :bricscad) raw-s (%cg-norm-angle raw-s)))
              (sweep (%cg-norm-angle (- raw-e raw-s))))
         (when (zerop sweep) (setf sweep +two-pi+))
         (list :type :arc :center (%cg-v (%cg-ref dxf 10)) :product product
               :radius (%cg-d (%cg-ref dxf 40)) :start-angle s :end-angle (+ s sweep)
               :raw-out-of-range (not (and (<= 0 raw-s) (< raw-s +two-pi+)
                                           (<= 0 raw-e) (< raw-e +two-pi+))))))
      ((equal type "LWPOLYLINE")
       (%make-polyline-curve (%polyline-vertices-from-lwpolyline dxf)
                             (logbitp 0 (let ((f (%cg-ref dxf 70))) (if (integerp f) f 0)))
                             :lwpolyline (%cg-d (or (%cg-ref dxf 38) 0)) product))
      ((equal type "POLYLINE")
       (let ((flags (let ((f (%cg-ref dxf 70))) (if (integerp f) f 0))))
         ;; polyface (64) and polygon mesh (16) are not curves
         (unless (or (logbitp 4 flags) (logbitp 6 flags))
           (%make-polyline-curve
            (%polyline-vertices-from-vertex-dxfs dxf vertex-dxfs)
            (logbitp 0 flags) :polyline
            (third (%cg-v (or (%cg-ref dxf 10) '(0 0 0)))) product (logbitp 3 flags)))))
      ;; a leader with straight pieces
      ((and (equal type "LEADER") (not (eql 1 (%cg-ref dxf 72))))
       (%make-polyline-curve (loop for point in (%cg-values dxf 10) collect (list (%cg-v point) 0.0d0))
                             nil :leader 0.0d0 product))
      ((equal type "ELLIPSE") (%make-smooth-curve :ellipse dxf product))
      ((equal type "SPLINE") (%make-smooth-curve :spline dxf product))
      ;; the groups of its spline come first; those of AcDbHelix have the same codes
      ((equal type "HELIX")
       (%make-smooth-curve :spline
                           (loop for group in dxf
                                 until (and (eql 100 (car group)) (equalp "AcDbHelix" (%cg-string (cdr group))))
                                 collect group)
                           product))
      (t nil))))

(defun host-curve-descriptor (host ename)
  "The curve descriptor of entity ENAME on HOST (entget, and for a heavy
POLYLINE the following VERTEX entities up to SEQEND), or NIL."
  (let ((dxf (host-entget host ename nil)))
    (when dxf
      (if (equal (%cg-string (%cg-ref dxf 0)) "POLYLINE")
          (let ((vertices '()))
            (loop for next = (host-entnext host ename) then (host-entnext host next)
                  for vdxf = (and next (host-entget host next nil))
                  while (and vdxf (equal (%cg-string (%cg-ref vdxf 0)) "VERTEX"))
                  do (push vdxf vertices))
            (parse-curve-dxf dxf (nreverse vertices)))
          (parse-curve-dxf dxf)))))

;;; --- queries ---------------------------------------------------------------

(defun curve-type (curve) (getf curve :type))

(defun %segments (curve) (getf curve :segments))

(defun curve-length (curve)
  (case (getf curve :type)
    (:line (getf curve :length))
    (:circle (* +two-pi+ (getf curve :radius)))
    (:arc (* (getf curve :radius) (- (getf curve :end-angle) (getf curve :start-angle))))
    (:polyline (reduce #'+ (%segments curve) :key (lambda (s) (getf s :len))
                                             :initial-value 0.0d0))
    (:smooth (%smooth-dist-at-param curve (getf curve :to)))
    (:vertex 0.0d0)
    (t nil)))

(defun curve-total-angle (curve)
  "The swept angle of an ARC (end - start, in (0, 2pi]) or 2pi for a CIRCLE."
  (case (getf curve :type)
    (:arc (- (getf curve :end-angle) (getf curve :start-angle)))
    (:circle +two-pi+)
    (t nil)))

(defun curve-start-param (curve)
  (case (getf curve :type)
    ((:line :circle :polyline :ray :vertex) 0.0d0)
    (:arc (getf curve :start-angle))
    (:smooth (getf curve :from))
    (t nil)))

(defun curve-end-param (curve)
  (case (getf curve :type)
    (:line (getf curve :length))
    (:circle +two-pi+)
    (:arc (getf curve :end-angle))
    (:polyline (coerce (length (%segments curve)) 'double-float))
    (:smooth (getf curve :to))
    ;; a polyline of one vertex (probe-curve-functions-2.lsp)
    (:vertex (cond ((eq :lwpolyline (getf curve :subtype)) (if (%bricscad-p curve) 0.0d0 1.0d0))
                   ((not (%bricscad-p curve)) 0.0d0)))
    (t nil)))

(defun %clamp-into (x lo hi scale)
  "X clamped onto [LO, HI] when within the tolerance, else NIL. A NIL bound
is unbounded."
  (let ((eps (* *curve-param-tolerance* (max 1.0d0 (abs scale)))))
    (cond ((and lo (< x (- lo eps))) nil)
          ((and hi (> x (+ hi eps))) nil)
          ((and lo (< x lo)) lo)
          ((and hi (> x hi)) hi)
          (t x))))

(defparameter *curve-autocad-param-slack* 1d-7
  "How far before its start AutoCAD 2022's LWPOLYLINE still answers its start point: 1e-8 yes, 1e-6 nil. Past the end
nothing is accepted, not even 1e-14 (probe-curve-functions-2.lsp).")

(defun %valid-param (curve p &optional (slack *curve-bricscad-polyline-param-slack*))
  "P clamped into the curve's parameter range, or NIL when outside. BricsCAD accepts P up to SLACK past an end."
  (let ((s (curve-start-param curve)) (e (curve-end-param curve)))
    (if (%bricscad-p curve)
        (cond ((and s (< p s)) (and (<= (- s p) slack) s))
              ((and e (> p e)) (and (<= (- p e) slack) e))
              (t p))
        ;; what rounding makes of the end itself is the end
        (let ((rounding (if (and (%heavy-p curve) (not (getf curve :three-d))) 5d-11 (* 1d-15 (max 1d0 (abs (or e 0)))))))
          (cond ((and s (< p s))
                 (and (<= (- s p) (if (eq :lwpolyline (getf curve :subtype)) *curve-autocad-param-slack* rounding)) s))
                ((and e (> p e)) (and (<= (- p e) rounding) e))
                (t p))))))

(defparameter *curve-bricscad-derivative-slack* 5d-10
  "How far past an end BricsCAD V25 still answers a derivative: 1e-10 yes, 1e-9 nil (probe-curve-functions-2.lsp).")

(defun %bricscad-param-in-reach (curve p)
  "BricsCAD: P clamped into the parameter range when it overshoots an end by
no more than the type's slack (*CURVE-BRICSCAD-ARC-PARAM-SLACK*,
*CURVE-BRICSCAD-POLYLINE-PARAM-SLACK*); else NIL."
  (let ((s (curve-start-param curve)) (e (curve-end-param curve))
        (slack (if (eq (getf curve :type) :arc)
                   *curve-bricscad-arc-param-slack*
                   *curve-bricscad-polyline-param-slack*)))
    (cond ((and s (< p s)) (and (<= (- s p) slack) s))
          ((and e (> p e)) (and (<= (- p e) slack) e))
          (t p))))

(defun %arc-param-on-arc (curve p)
  "The parameter of angle P on an ARC, brought into [start, end], or NIL when the angle is not on the arc. AutoCAD takes P
modulo 2pi (getPointAtParam of the ARC 315-45 deg at 0.1 answers the point at angle 0.1, at end + 0.5 nil), BricsCAD adds
turns to one below the start, but takes none from one above the end (probe-curve-functions.lsp)."
  (let* ((s (getf curve :start-angle)) (e (getf curve :end-angle)) (bricscad (%bricscad-p curve))
         (eps (if bricscad *curve-bricscad-polyline-param-slack* 5d-11)))
    (cond ((<= (- s eps) p (+ e eps)) (max s (min e p)))
          ((and bricscad (> p e)) nil)
          (t (let ((q (+ s (%cg-norm-angle (- p s)))))
               (cond ((<= q (+ e eps)) (min q e))
                     ((>= q (- (+ s +two-pi+) eps)) s)))))))

(defun %arc-derivative-param (curve p)
  "The angle on an ARC at which the derivatives at P are those of the arc, or NIL. BricsCAD takes P as it is."
  (if (%bricscad-p curve)
      (%valid-param curve p *curve-bricscad-derivative-slack*)
      (%arc-param-on-arc curve p)))

(defun %polyline-locate (curve p)
  "(values SEGMENT FRACTION INDEX) of parameter P on a polyline."
  (let* ((segs (%segments curve)) (n (length segs))
         (i (max 0 (min (floor p) (1- n)))))
    (values (nth i segs) (- p i) i)))

;;; A LEADER, measured in AutoCAD 2022 (probe-curve-ellipse-spline.lsp): the parameters go on for one piece after the end,
;;; on the way back to the start. BricsCAD V25 and V27 stop at such a call; its dialects get what lies on the leader.

(defun %leader-p (curve)
  (and (eq (getf curve :type) :polyline) (eq (getf curve :subtype) :leader)))

(defun %leader-way-back (curve param)
  "The piece from the end of a leader to its start when PARAM is on it, in AutoCAD."
  (and (%leader-p curve) (not (%bricscad-p curve))
       (< 0 (- param (curve-end-param curve)) 1)
       (make-curve-segment (curve-end-point curve) (curve-start-point curve) 0.0d0)))

(defun %heavy-p (curve)
  "True for a POLYLINE entity, of two or of three dimensions."
  (and (eq (getf curve :type) :polyline) (eq (getf curve :subtype) :polyline)))

(defun %heavy-autocad-p (curve)
  (and (%heavy-p curve) (not (%bricscad-p curve))))

(defun %past-the-end-p (curve param)
  "True when PARAM is on the piece that a closed POLYLINE entity would go on with after its end."
  (and (%heavy-p curve) (getf curve :closed) (< 0 (- param (curve-end-param curve)) 1)))

(defun %on-vertex-p (curve param)
  "True when PARAM is one of the polyline of one vertex CURVE."
  (<= -1d-6 param (cond ((getf curve :three-d) 0) ((eq :polyline (getf curve :subtype)) 1d-11) ((%bricscad-p curve) 1d-6) (t 1))))

(defun curve-point-at-param (curve param)
  "LINE / LWPOLYLINE: nil outside the range (both vendors). CIRCLE: any
angle. ARC: an angle on the arc modulo 2pi. AutoCAD's 2D POLYLINE
extrapolates BELOW its start along its first segment (measured at -0.5 on a
bulge segment: (5 5 0)), not above its end."
  (case (getf curve :type)
    (:line
     (if (zerop (getf curve :length))
         ;; a line without length: always its point on BricsCAD, never on AutoCAD
         (and (%bricscad-p curve) (copy-list (getf curve :start)))
         (let ((p (%valid-param curve param)))
           (and p (%cg+ (getf curve :start)
                        (%cg* (%cg-unit (%cg- (getf curve :end) (getf curve :start))) p))))))
    (:circle (%cg-polar (getf curve :center) (getf curve :radius) param))
    (:smooth (values (%smooth-value curve param)))
    (:vertex (and (%on-vertex-p curve param)
                  (or (%bricscad-p curve) (< (abs param) 1d-6) (= param (curve-end-param curve)))
                  (copy-list (getf curve :at))))
    (:arc (let ((p (%arc-param-on-arc curve param)))
            (and p (%cg-polar (getf curve :center) (getf curve :radius) p))))
    (t
     (let ((p (%valid-param curve param)))
       (cond
         (p
          (case (getf curve :type)
            ((:ray :xline) (%cg+ (getf curve :base) (%cg* (getf curve :dir) p)))
            (:polyline (multiple-value-bind (seg f) (%polyline-locate curve p)
                         (%segment-point seg f)))))
         ((and (%heavy-autocad-p curve) (not (getf curve :three-d)) (< -1 param 0))
          (%segment-point (first (%segments curve)) param))
         ;; BricsCAD goes round again, AutoCAD stays at the end of one of two dimensions
         ((%past-the-end-p curve param)
          (cond ((%bricscad-p curve) (%segment-point (first (%segments curve)) (- param (curve-end-param curve))))
                ((not (getf curve :three-d)) (curve-end-point curve))))
         ((and (eq (getf curve :type) :ray) (not (%bricscad-p curve)))
          (%cg+ (getf curve :base) (%cg* (getf curve :dir) param)))
         ((%leader-way-back curve param)
          (%segment-point (%leader-way-back curve param) (- param (curve-end-param curve))))
         (t nil))))))

(defun curve-start-point (curve)
  (case (getf curve :type)
    (:line (if (zerop (getf curve :length)) (copy-list (getf curve :start)) (curve-point-at-param curve (curve-start-param curve))))
    (:vertex (copy-list (getf curve :at)))
    (t (let ((p (curve-start-param curve))) (and p (curve-point-at-param curve p))))))

(defun curve-end-point (curve)
  (case (getf curve :type)
    (:line (if (zerop (getf curve :length)) (copy-list (getf curve :end)) (curve-point-at-param curve (curve-end-param curve))))
    (:vertex (copy-list (getf curve :at)))
    (t (let ((p (curve-end-param curve))) (and p (curve-point-at-param curve p))))))

(defun curve-dist-at-param (curve param)
  "LINE / CIRCLE: extrapolated (p, R*p) on both vendors. ARC: R*(p - start)
extrapolated on AutoCAD, nil outside [start, end] on BricsCAD. LWPOLYLINE:
nil outside. AutoCAD's 2D POLYLINE extrapolates below its start along the
first segment (measured -0.1 -> -0.1 * 5pi), nil above its end."
  (case (getf curve :type)
    (:line param)
    ;; the distance from the base point, on either side (both vendors)
    ((:ray :xline) (abs param))
    (:vertex (and (%on-vertex-p curve param) 0.0d0))
    (:circle (* (getf curve :radius) param))
    (:smooth (%smooth-dist-at-param curve param))
    (:arc (let ((p (if (%bricscad-p curve) (%bricscad-param-in-reach curve param) param)))
            (and p (* (getf curve :radius) (- p (getf curve :start-angle))))))
    (:polyline
     (let ((p (if (%bricscad-p curve)
                  (%bricscad-param-in-reach curve param)
                  (%valid-param curve param))))
       (cond
         (p (multiple-value-bind (seg f i) (%polyline-locate curve p)
              (+ (reduce #'+ (subseq (%segments curve) 0 i)
                         :key (lambda (s) (getf s :len)) :initial-value 0.0d0)
                 (* f (getf seg :len)))))
         ((and (%heavy-autocad-p curve) (< -1 param 0))
          (* (if (getf curve :three-d) (- param) param) (getf (first (%segments curve)) :len)))
         ((and (%heavy-autocad-p curve) (getf curve :three-d) (%past-the-end-p curve param))
          (curve-length curve))
         ((%leader-way-back curve param)
          (+ (curve-length curve) (* (- param (curve-end-param curve)) (getf (%leader-way-back curve param) :len))))
         ((%leader-p curve) (if (minusp param) 0.0d0 (curve-length curve)))
         (t nil))))
    (t nil)))

(defun %polyline-param-at-dist (curve d)
  (let ((acc 0.0d0) (segs (%segments curve)))
    (loop for seg in segs for i from 0
          for l = (getf seg :len)
          when (or (<= d (+ acc l)) (null (nthcdr (1+ i) segs)))
            do (return (+ i (if (zerop l) 0.0d0 (max 0d0 (min 1.0d0 (/ (- d acc) l))))))
          do (incf acc l))))

(defun curve-param-at-dist (curve dist)
  "LINE: extrapolated (both). CIRCLE: d/R, wrapped into [0, 2pi) on AutoCAD
(len + 1 -> 0.2 for R 5), extrapolated on BricsCAD (-1 -> -0.2). ARC:
start + d/R extrapolated on AutoCAD; on BricsCAD the same within a small
tolerance of the ends and the arc's LENGTH beyond it. LWPOLYLINE: clamped
within the tolerance, else nil on AutoCAD and the LENGTH on BricsCAD.
AutoCAD's 2D POLYLINE refuses a distance at or past its length (measured:
nil at exactly getDistAtParam of the end param)."
  (let ((len (curve-length curve))
        (bricscad (%bricscad-p curve)))
    (case (getf curve :type)
      (:line dist)
      (:smooth (%smooth-param-at-dist curve dist))
      ((:ray :xline) dist)
      (:vertex (if (or bricscad (and (eq :lwpolyline (getf curve :subtype)) (< (abs dist) 1d-6))) 0.0d0 nil))
      (:circle (let ((p (/ dist (getf curve :radius))))
                 ;; AutoCAD: exactly 2pi stays 2pi (measured), beyond wraps
                 (if (or bricscad (<= 0 p +two-pi+)) p (%cg-norm-angle p))))
      (:arc
       (cond ((not bricscad)
              (+ (getf curve :start-angle) (/ dist (getf curve :radius))))
             ;; BricsCAD: a hair past an end extrapolates (1e-9 measured), a
             ;; little past is the end (1e-8 .. 1e-4), far past the LENGTH
             ((or (< dist (- *curve-bricscad-dist-tolerance*))
                  (> dist (+ len *curve-bricscad-dist-tolerance*)))
              len)
             ((or (< dist (- *curve-bricscad-arc-extrapolation*))
                  (> dist (+ len *curve-bricscad-arc-extrapolation*)))
              (+ (getf curve :start-angle)
                 (/ (max 0d0 (min len dist)) (getf curve :radius))))
             (t (+ (getf curve :start-angle) (/ dist (getf curve :radius))))))
      (:polyline
       (cond
         ((and (%heavy-autocad-p curve) (getf curve :three-d))
          (cond ((minusp dist) (let ((first (getf (first (%segments curve)) :len))) (and (plusp first) (/ dist first))))
                ((<= dist (* len (+ 1 1d-15))) (%polyline-param-at-dist curve (min dist len)))))
         ((and bricscad (%heavy-p curve) (getf curve :closed) (not (getf curve :three-d))
               (< *curve-bricscad-dist-tolerance* (- dist len) len))
          (+ (curve-end-param curve) (%polyline-param-at-dist curve (- dist len))))
         ((%heavy-autocad-p curve)
          (and (<= 0 dist) (< dist len) (%polyline-param-at-dist curve dist)))
         ((and (%leader-p curve) (not bricscad))
          (and (<= 0 dist (+ len 1d-12)) (%polyline-param-at-dist curve dist)))
         ((not bricscad)
          (cond ((< dist 0d0) nil)
                ((<= dist len) (%polyline-param-at-dist curve dist))
                ((<= dist (+ len *curve-autocad-lwpolyline-dist-slack*))
                 (%polyline-param-at-dist curve len))
                (t nil)))
         (t
          (let ((d (%clamp-into dist 0.0d0 len len)))
            (cond (d (%polyline-param-at-dist curve d))
                  (bricscad
                   (if (<= (- *curve-bricscad-dist-tolerance*) dist
                           (+ len *curve-bricscad-dist-tolerance*))
                       (%polyline-param-at-dist curve (max 0d0 (min len dist)))
                       len))
                  (t nil))))))
      (t nil))))

(defun curve-point-at-dist (curve dist)
  (case (getf curve :type)
    (:vertex (and (if (%bricscad-p curve) (< (abs dist) *curve-bricscad-dist-tolerance*) (curve-param-at-dist curve dist))
                  (copy-list (getf curve :at))))
    ;; not BricsCAD's param for a distance off the arc, which is its length
    (:arc (and (<= (- *curve-bricscad-dist-tolerance*) dist (+ (curve-length curve) *curve-bricscad-dist-tolerance*))
               (curve-point-at-param curve (curve-param-at-dist curve dist))))
    (t (let ((p (curve-param-at-dist curve dist)))
         (and p (curve-point-at-param curve p))))))

(defun %derivative-place (curve param)
  "(values SEGMENT FRACTION) where the derivatives of a polyline at PARAM are taken, or NIL."
  (let* ((segments (%segments curve)) (p (%valid-param curve param *curve-bricscad-derivative-slack*)))
    (cond ((and (%heavy-autocad-p curve)
                (or (< -1 param 0)
                    (and (getf curve :three-d) (getf curve :closed) (<= 0 (- param (curve-end-param curve))) (%past-the-end-p curve (+ param 1d-9)))))
           (values (first segments) 0.0d0))
          (p (multiple-value-bind (segment f i) (%polyline-locate curve p)
               ;; a piece without length: the next one, on BricsCAD only at its start
               (if (and (zerop (getf segment :len)) (find 0 (nthcdr i segments) :key (lambda (s) (getf s :len)) :test #'<))
                   (and (or (zerop f) (not (%bricscad-p curve)))
                        (values (find 0 (nthcdr i segments) :key (lambda (s) (getf s :len)) :test #'<) 0.0d0))
                   (values segment f)))))))

(defun curve-first-deriv (curve param)
  "LINE: END - START whatever the param, past its ends too (both vendors,
catalogue case 376; not the unit vector).
CIRCLE / ARC: R (-sin, cos). Polylines: see %SEGMENT-DERIV."
  (case (getf curve :type)
    (:line (%cg- (getf curve :end) (getf curve :start)))
    (:smooth (nth-value 1 (%smooth-value curve param)))
    ((:ray :xline) (copy-list (getf curve :dir)))
    ((:circle :arc) (let ((r (getf curve :radius)) (param (if (eq :arc (getf curve :type)) (%arc-derivative-param curve param) param)))
                      (and param (list (* (- r) (sin param)) (* r (cos param)) 0.0d0))))
    (:polyline (let ((p (%valid-param curve param *curve-bricscad-derivative-slack*)) (back (%leader-way-back curve param)))
                 ;; at a vertex of a leader: of the piece before it, on BricsCAD of the one after it
                 (cond ((and (%leader-p curve) (%bricscad-p curve))
                        (and p (%segment-deriv (%polyline-locate curve p) 0.0d0)))
                       ((and p (plusp p) (%leader-p curve)) (%segment-deriv (nth (1- (ceiling p)) (%segments curve)) 0.0d0))
                       ((not (%leader-p curve))
                        (multiple-value-bind (seg f) (%derivative-place curve param) (and seg (%segment-deriv seg f))))
                       (p (%segment-deriv (first (%segments curve)) 0.0d0))
                       (back (%segment-deriv back 0.0d0))
                       ((and (%leader-p curve) (minusp param)) (%segment-deriv (first (%segments curve)) 0.0d0)))))
    (t nil)))

(defun curve-second-deriv (curve param)
  "Polylines: see %SEGMENT-DERIV2. AutoCAD's LWPOLYLINE answers the
ELEVATION as the Z of its second derivative (measured: (0 0 5) on a
straight segment at elevation 5; BricsCAD (0 0 0))."
  (case (getf curve :type)
    ((:line :ray :xline) (list 0.0d0 0.0d0 0.0d0))
    (:smooth (nth-value 2 (%smooth-value curve param)))
    ((:circle :arc) (let ((r (getf curve :radius)) (param (if (eq :arc (getf curve :type)) (%arc-derivative-param curve param) param)))
                      (and param (list (* (- r) (cos param)) (* (- r) (sin param)) 0.0d0))))
    (:polyline
     (multiple-value-bind (seg f) (if (%leader-p curve) nil (%derivative-place curve param))
       (cond (seg (let ((v (%segment-deriv2 seg f (getf curve :product))))
                    (when (and (not (%bricscad-p curve))
                               (eq (getf curve :subtype) :lwpolyline))
                      (setf (third v) (getf curve :elevation)))
                    v))
             ;; BricsCAD: a leader and a polyline of three dimensions have none anywhere, one of two dimensions none for one
             ;; piece after its end
             ((and (%bricscad-p curve)
                   (or (%leader-p curve) (getf curve :three-d) (and (%heavy-p curve) (< 0 (- param (curve-end-param curve)) 1))))
              (list 0.0d0 0.0d0 0.0d0)))))
    (t nil)))

(defun %curve-plane-z (curve)
  (let ((start (case (getf curve :type)
                 (:line (getf curve :start))
                 ((:ray :xline) (getf curve :base))
                 ((:circle :arc) (getf curve :center))
                 (:vertex (getf curve :at))
                 (:polyline (getf (first (%segments curve)) :a)))))
    (if start (third start) 0.0d0)))

(defun %plane-point (curve pt)
  "PT as a 3D point. A 2D point takes the Z of the curve's plane on AutoCAD
and 0 on BricsCAD (measured on an LWPOLYLINE at elevation 5: (4 0) is on it
for AutoCAD, not for BricsCAD)."
  (%cg-v pt (if (%bricscad-p curve) 0.0d0 (%curve-plane-z curve))))

(defun %closest-and-param (curve pt extend)
  "(values POINT PARAM) of the curve point nearest PT (3D)."
  (case (getf curve :type)
    (:smooth (%smooth-closest curve pt :extend extend))
    ;; BricsCAD finds none
    (:vertex (if (%bricscad-p curve) (values nil nil) (values (copy-list (getf curve :at)) 0.0d0)))
    (:line
     (let* ((a (getf curve :start)) (len (getf curve :length)))
       (multiple-value-bind (cp f)
           (%segment-closest (list :kind :line :a a :b (getf curve :end)) pt extend extend)
         (values cp (* f len)))))
    (:ray
     (let* ((base (getf curve :base)) (dir (getf curve :dir))
            (p (%cg-dot (%cg- pt base) dir)))
       (unless extend (setf p (max 0.0d0 p)))
       (values (%cg+ base (%cg* dir p)) p)))
    (:xline
     (let* ((base (getf curve :base)) (dir (getf curve :dir))
            (p (%cg-dot (%cg- pt base) dir)))
       (values (%cg+ base (%cg* dir p)) p)))
    (:circle
     (let ((a (%cg-norm-angle (%cg-angle-of (getf curve :center) pt))))
       (values (%cg-polar (getf curve :center) (getf curve :radius) a) a)))
    (:arc
     (let* ((s (getf curve :start-angle)) (e (getf curve :end-angle))
            (a (+ s (%cg-norm-angle (- (%cg-angle-of (getf curve :center) pt) s)))))
       (cond ((< (%cg-dist (%cg-v (list (first pt) (second pt) (third (getf curve :center)))) (getf curve :center))
                 (* 1d-12 (getf curve :radius)))
              ;; from the centre: the start
              (values (%cg-polar (getf curve :center) (getf curve :radius) s) s))
             ((or extend (<= a e))
              (values (%cg-polar (getf curve :center) (getf curve :radius) a) a))
             (t (let ((ps (%cg-polar (getf curve :center) (getf curve :radius) s))
                      (pe (%cg-polar (getf curve :center) (getf curve :radius) e)))
                  (if (< (%cg-dist pt ps) (%cg-dist pt pe))
                      (values ps s) (values pe e)))))))
    (:polyline
     ;; EXTEND: ignored on an LWPOLYLINE, honoured on the straight end
     ;; segments of a 2D POLYLINE (both vendors measured: (1000 1000 0) with
     ;; extend -> (10 10 0) on the LWPOLYLINE, (10 1000 0) on the POLYLINE).
     (let* ((best nil) (best-d nil) (best-p nil)
            (segs (%segments curve))
            (ext (and extend (%heavy-p curve))))
       ;; AutoCAD: the first piece of a polyline of three dimensions, from its end on
       (when (and ext (getf curve :three-d) (not (%bricscad-p curve)))
         (let ((f (max 1.0d0 (nth-value 1 (%segment-closest (first segs) pt t t)))))
           (return-from %closest-and-param (values (%segment-point (first segs) f) f))))
       (loop for seg in segs for i from 0
             do (multiple-value-bind (cp f)
                    (%segment-closest seg pt (and ext (= i 0))
                                      (and ext (null (nthcdr (1+ i) segs))))
                  (let ((d (%cg-dist pt cp)))
                    ;; strict < keeps the first segment at a shared vertex
                    (when (or (null best-d) (< d (- best-d 1d-12)))
                      (setf best cp best-d d best-p (+ i f))))))
       (values best best-p)))
    (t (values nil nil))))

(defun curve-closest-point (curve pt &optional extend)
  (values (%closest-and-param curve (%plane-point curve pt) extend)))

(defun curve-closest-point-seen (curve pt normal &optional extend)
  "The point of CURVE nearest PT as seen along NORMAL. BricsCAD goes on past the ends with EXTEND, AutoCAD does not
(probe-curve-functions-2.lsp, probe-curve-functions-3.lsp)."
  (let ((pt (%plane-point curve pt)) (normal (%cg-v normal)) (extend (and extend (%bricscad-p curve))))
    (cond ((zerop (%cg-len normal)) (if (%bricscad-p curve) nil (curve-closest-point curve pt)))
          ((eq :smooth (getf curve :type)) (values (%smooth-closest curve pt :extend extend :normal normal)))
          ((eq :vertex (getf curve :type)) (values (%closest-and-param curve pt nil)))
          (t (%nearest-seen curve pt (%cg-unit normal) extend)))))

(defun %seen-pieces (curve extend)
  "The pieces (SEGMENT EXTEND-START EXTEND-END) of CURVE."
  (case (getf curve :type)
    (:line (list (list (make-curve-segment (getf curve :start) (getf curve :end) 0) extend extend)))
    ((:ray :xline)
     (let ((base (getf curve :base)))
       (list (list (list :kind :line :a base :b (%cg+ base (getf curve :dir)) :len 1d0) (or extend (eq :xline (getf curve :type))) t))))
    ((:circle :arc)
     (let ((whole (or extend (eq :circle (getf curve :type)))) (from (or (getf curve :start-angle) 0d0)))
       (list (list (list :kind :arc :center (getf curve :center) :radius (getf curve :radius) :a0 from
                         :theta (if whole +two-pi+ (- (getf curve :end-angle) from)))
                   nil nil))))
    (:polyline
     (let ((extend (and extend (or (%heavy-p curve) (and (eq :lwpolyline (getf curve :subtype)) (not (getf curve :closed)))))))
       (loop for (segment . others) on (%segments curve) for first = extend then nil
             collect (list segment first (and extend (null others))))))))

(defun %nearest-seen (curve pt normal extend)
  "The point of CURVE nearest PT seen along the unit vector NORMAL: the first one of several, but within an arc the one that
is nearest in space."
  (let ((best nil) (best-seen nil) (without-z (and (getf curve :three-d) (not (%bricscad-p curve)))))
    (labels ((flat (v)
               (let ((flat (%cg- v (%cg* normal (%cg-dot v normal)))))
                 ;; a polyline of three dimensions on AutoCAD
                 (if without-z (list (first flat) (second flat) 0d0) flat)))
             (seen (point) (%cg-len (flat (%cg- point pt))))
             (on-line (segment before after)
               (let* ((a (getf segment :a)) (ab (%cg- (getf segment :b) a)) (way (flat ab)) (square (%cg-dot way way))
                      (f (if (<= square (* 1d-24 (%cg-dot ab ab)))
                             ;; seen along itself: the nearest in space
                             (if (zerop (%cg-dot ab ab)) 0d0 (/ (%cg-dot (%cg- pt a) ab) (%cg-dot ab ab)))
                             (/ (%cg-dot (flat (%cg- pt a)) way) square))))
                 (unless before (setf f (max 0d0 f)))
                 (unless after (setf f (min 1d0 f)))
                 (%cg+ a (%cg* ab f))))
             (on-arc (segment whole)
               (let* ((center (getf segment :center)) (r (getf segment :radius)) (from (getf segment :a0))
                      (sweep (if whole +two-pi+ (getf segment :theta))) (count (max 4 (ceiling (abs (* 64 (/ sweep +two-pi+))))))
                      (found nil) (found-seen nil))
                 (labels ((at (i) (if (= i count) (+ from sweep) (+ from (* sweep (/ i count)))))
                          (point (angle) (%cg-polar center r angle))
                          (slope (angle)
                            (* (signum sweep) r (%cg-dot (flat (%cg- (point angle) pt)) (list (- (sin angle)) (cos angle) 0d0))))
                          (try (angle)
                            (let* ((point (point angle)) (seen (seen point)))
                              (when (or (null found) (< seen (- found-seen 1d-9))
                                        (and (< seen (+ found-seen 1d-9)) (< (%cg-dist point pt) (- (%cg-dist found pt) 1d-9))))
                                (setf found point found-seen seen)))))
                   (try from)
                   (loop for i from 1 to count
                         for a = (at (1- i)) for b = (at i)
                         do (when (and (minusp (slope a)) (>= (slope b) 0))
                              (let ((low a) (high b))
                                (loop repeat 60
                                      do (let ((middle (/ (+ low high) 2)))
                                           (if (minusp (slope middle)) (setf low middle) (setf high middle))))
                                (try (/ (+ low high) 2)))))
                   (try (+ from sweep))
                   found))))
      (loop for (segment before after) in (%seen-pieces curve extend)
            for point = (if (eq :line (getf segment :kind))
                            (on-line segment before after)
                            (on-arc segment (or before after)))
            for seen = (seen point)
            do (when (or (null best) (< seen (- best-seen (* 1d-10 (+ 1 best-seen)))))
                 (setf best point best-seen seen)))
      best)))

(defparameter *curve-bricscad-lwpolyline-tolerance* 1d-7
  "BricsCAD's LWPOLYLINE accepts a point 1e-8 off it in its plane (x and y
both: 1.41e-8) and answers it as off at 1e-6 (probe curve-geometry second
round, BricsCAD V26 macOS); in [1.41e-8, 1.41e-6).")

(defparameter *curve-bricscad-lwpolyline-normal-tolerance* 5d-6
  "BricsCAD's LWPOLYLINE accepts a point 1e-6 above the end of a STRAIGHT
segment and answers it as off at 1e-5 (same run); in [1e-6, 1e-5).")

(defparameter *curve-bricscad-bulge-normal-tolerance* 5d-7
  "Above the end of a BULGE segment (an LWPOLYLINE at elevation 5) it accepts
1e-7 (lwpoly-bulge-elevation-5) and refuses 1e-6 (same run); in [1e-7, 1e-6).")

(defparameter *curve-bricscad-line-tolerance* 3d-8
  "BricsCAD's LINE accepts a point 1e-8 off it (x and y both, and in Z, at
Z 0 and Z 5) and answers it as off at 3.8e-8 (probe-curve-functions.lsp, V25), at 1e-7 above its end (line-10, V26 and
V25 alike) and at 1e-6 (same runs): in [1.41e-8, 3.8e-8).")

(defparameter *curve-bricscad-arc-tolerance* 5d-10
  "BricsCAD's ARC (R 10) accepts a point (1e-10, 1e-10) beside it in its
plane and refuses one (1e-9, 1e-9) beside it, about 1e-9 off radially (same
run): in [1e-10, 1e-9).")

(defparameter *curve-bricscad-arc-normal-tolerance* 5d-9
  "Above the ARC's plane it accepts 1e-9 and refuses 1e-8 (same run).")

(defparameter *curve-bricscad-v25-arc-tolerance* 5d-8
  "BricsCAD V25 (Windows, job 17435959368) is far looser on an ARC: 1e-8
beside or above it is on, 1e-7 above its end point (every arc-* and the
circle) and 1e-6 off, in its plane and across it alike -- in [1.41e-8, 1e-7). The two runs differ in version AND platform (V25 Windows, V26
macOS); the rule is taken as the version's, a geometric tolerance being more
likely to change between releases than between platforms.")

(defun %bricscad-dialect-version ()
  (ignore-errors
   (clautolisp.autolisp-reader:autolisp-dialect-version
    (clautolisp.autolisp-runtime:current-evaluation-dialect))))

(defun %bricscad-arc-tolerances ()
  "(values IN-PLANE ACROSS) for a point on a BricsCAD ARC / CIRCLE."
  (if (eql (%bricscad-dialect-version) 25)
      (values *curve-bricscad-v25-arc-tolerance* *curve-bricscad-v25-arc-tolerance*)
      (values *curve-bricscad-arc-tolerance* *curve-bricscad-arc-normal-tolerance*)))

(defun %bricscad-lwpolyline-p (curve)
  (and (%bricscad-p curve)
       (eq (getf curve :type) :polyline)
       (eq (getf curve :subtype) :lwpolyline)))

(defparameter *curve-autocad-line-tolerance* 1d-10
  "AutoCAD 2022's LINE (probe curve-geometry second round, job 17435959369):
1e-10 above it is ON (inclusive: at Z 5, (5 + 1e-10) - 5 rounds above 1e-10
and is off), (1e-10, 1e-10) beside it -- 1.41e-10 -- is off.")

(defparameter *curve-autocad-lwpolyline-tolerance* 5d-6
  "AutoCAD's LWPOLYLINE, in its plane (the Z of the point is ignored), at
the end of a STRAIGHT segment: (1e-6, 1e-6) is on, (1e-5, 1e-5) off -- in
[1.41e-6, 1.41e-5).")

(defparameter *curve-autocad-bulge-tolerance* 1d-7
  "... at the end of a BULGE segment: (1e-8, 1e-8) on, (1e-6, 1e-6) off --
in [1.41e-8, 1.41e-6).")

(defparameter *curve-smooth-tolerance* 1d-6
  "An ellipse on AutoCAD and a spline on both products: 1e-7 beside it is on, 1e-5 off, and
1e-6 one or the other from case to case (probe curve-ellipse-spline).")

(defun %segment-at (curve p)
  (and (eq (getf curve :type) :polyline)
       (values (%polyline-locate curve (or p 0d0)))))

(defun %on-curve-tolerances (curve p)
  "How far off CURVE a point may be at its param P and still be on it:
(values IN-PLANE ACROSS) when the plane offset and the normal one are
weighed apart, (values DISTANCE NIL) for a plain 3D distance (inclusive),
or (values NIL NIL) for the strict default *CURVE-POINT-TOLERANCE*."
  (let ((type (getf curve :type)))
    (cond
      ((member type '(:arc :circle))
       ;; AutoCAD 2022 and BricsCAD V26 alike: in [1e-10, 1e-9) beside, in
       ;; [1e-9, 1e-8) above; BricsCAD V25 looser
       (if (%bricscad-p curve)
           (%bricscad-arc-tolerances)
           (values *curve-bricscad-arc-tolerance* *curve-bricscad-arc-normal-tolerance*)))
      ((%bricscad-lwpolyline-p curve)
       (values *curve-bricscad-lwpolyline-tolerance*
               (if (eq (getf (%segment-at curve p) :kind) :arc)
                   *curve-bricscad-bulge-normal-tolerance*
                   *curve-bricscad-lwpolyline-normal-tolerance*)))
      ((and (eq type :polyline) (eq (getf curve :subtype) :lwpolyline))
       ;; AutoCAD: the point was put in the plane already (Z ignored)
       (values (if (eq (getf (%segment-at curve p) :kind) :arc)
                   *curve-autocad-bulge-tolerance*
                   *curve-autocad-lwpolyline-tolerance*)
               most-positive-double-float))
      ((eq type :line)
       (values (if (%bricscad-p curve)
                   *curve-bricscad-line-tolerance*
                   *curve-autocad-line-tolerance*)
               nil))
      ;; BricsCAD: the strict default for an ellipse
      ((and (eq type :smooth) (not (and (%bricscad-p curve) (%smooth-ellipse-p curve))))
       ;; exactly 1e-6 above it: off on AutoCAD, on on BricsCAD
       (values (if (%bricscad-p curve) *curve-smooth-tolerance* (* *curve-smooth-tolerance* (- 1 1d-14)))
               nil))
      (t (values nil nil)))))

(defun %point-tolerance (curve pt)
  "The strict default distance, widened by the coordinates' magnitude."
  (declare (ignore curve))
  (max *curve-point-tolerance*
       (* 1d-14 (reduce #'max (mapcar #'abs pt) :initial-value 1d0))))

(defun %on-curve-p (curve pt cp p)
  "Whether PT, whose closest point on CURVE is CP at param P, counts as on
it, by the measured tolerances of %ON-CURVE-TOLERANCES."
  (let ((slack (* 1d-14 (reduce #'max (mapcar #'abs pt) :initial-value 1d0))))
    (multiple-value-bind (in across) (%on-curve-tolerances curve p)
      (cond
        ((and in across)
         (and (<= (sqrt (+ (expt (- (first pt) (first cp)) 2)
                           (expt (- (second pt) (second cp)) 2)))
                  (max in slack))
              (<= (abs (- (or (third pt) 0d0) (or (third cp) 0d0))) across)))
        (in (<= (%cg-dist pt cp) (max in slack)))
        (t (< (%cg-dist pt cp) (%point-tolerance curve pt)))))))

(defun %polyline-projected-end-param (curve pt p)
  "P, or -- when P is a polyline's start / end param and the segment there is
straight -- the param of PT's projection on that segment's line, past the
end: both vendors answer a point a hair past an LWPOLYLINE's end with end +
hair / segment length (AutoCAD 2.0000001 for 1e-6 on a 10-long segment,
BricsCAD 2.000000001 for 1e-8)."
  (let* ((segs (%segments curve))
         (s (curve-start-param curve)) (e (curve-end-param curve)))
    (flet ((beyond (seg from to sign base)
             (if (eq (getf seg :kind) :line)
                 (let* ((u (%cg- to from))
                        (l2 (reduce #'+ (mapcar #'* u u)))
                        (tt (if (zerop l2) 0d0
                                (/ (reduce #'+ (mapcar #'* u (%cg- pt from))) l2))))
                   (if (> tt 1d0) (+ base (* sign (- tt 1d0))) p))
                 p)))
      (cond ((and (not (getf curve :closed)) segs (= p e))
             (let ((seg (car (last segs))))
               (beyond seg (getf seg :a) (getf seg :b) 1 e)))
            ((and (not (getf curve :closed)) segs (= p s))
             (let ((seg (first segs)))
               (beyond seg (getf seg :b) (getf seg :a) -1 s)))
            (t p)))))

(defun %bricscad-line-param (curve pt)
  "The param of PT projected on the LINE's infinite line: BricsCAD answers
a point a hair past the end with end + that hair (10 + 1e-8 measured), not
the end."
  (let* ((a (getf curve :start))
         (u (%cg-unit (%cg- (getf curve :end) a)))
         (v (%cg- pt a)))
    (reduce #'+ (mapcar #'* u v))))

(defun curve-param-at-point (curve pt)
  "Parameter of PT when it lies on the curve, else NIL -- with the measured
vendor exceptions: AutoCAD's LWPOLYLINE ignores the Z of PT (1e-4 above
the end vertex answers the end param); BricsCAD takes a point off any curve
for (0 0 0): when the curve begins or ends there it answers that end's param,
else nil (probe curve-spline-off-point, V27); a CIRCLE point just below angle
0 answers 2pi - epsilon on AutoCAD and 0 on BricsCAD."
  (let ((pt (%plane-point curve pt))
        (bricscad (%bricscad-p curve)))
    (when (and (not bricscad)
               (eq (getf curve :type) :polyline)
               (eq (getf curve :subtype) :lwpolyline))
      (setf pt (list (first pt) (second pt) (%curve-plane-z curve))))
    (multiple-value-bind (cp p) (%closest-and-param curve pt nil)
      (cond
        ;; no point is on a line without length, on AutoCAD, nor on a polyline of one vertex
        ((or (eq (getf curve :type) :vertex) (and (not bricscad) (eq (getf curve :type) :line) (zerop (getf curve :length)))) nil)
        ((and cp (%on-curve-p curve pt cp p))
         (cond ((and bricscad (eq (getf curve :type) :circle)
                     (> p (- +two-pi+ 1d-10)))
                0.0d0)
               ;; a closed curve: the end when PT is nearer to it, be it by the last bit
               ((and (eq (getf curve :type) :smooth) (getf curve :closed)
                     (or bricscad (not (%smooth-ellipse-p curve)))
                     (< (- p (getf curve :from)) 1d-9)
                     (< (%cg-dist pt (curve-end-point curve)) (%cg-dist pt (curve-start-point curve))))
                (getf curve :to))
               ((and bricscad (eq (getf curve :type) :line))
                (%bricscad-line-param curve pt))
               ((and (eq (getf curve :type) :polyline)
                     (eq (getf curve :subtype) :lwpolyline))
                (%polyline-projected-end-param curve pt p))
               (t p)))
        ((and bricscad cp) (%param-of-end-at-origin curve))
        (t nil)))))

(defun %param-of-end-at-origin (curve)
  (flet ((origin-p (point) (and point (< (%cg-len point) *curve-point-tolerance*))))
    (cond ((origin-p (curve-start-point curve)) (curve-start-param curve))
          ((origin-p (curve-end-point curve)) (curve-end-param curve)))))

(defun curve-dist-at-point (curve pt)
  (let ((p (curve-param-at-point curve pt)))
    (cond (p (curve-dist-at-param curve p))
          ;; BricsCAD: 0 for a point that is not on the line
          ((and (eq :xline (getf curve :type)) (%bricscad-p curve)) 0.0d0))))

(defun curve-closed-p (curve)
  (case (getf curve :type)
    (:circle t)
    ((:polyline :smooth) (getf curve :closed))
    (t nil)))

(defun %three-d-normal (curve)
  "The normal of a polyline of three dimensions, as long as twice the area it encloses, and whether it is flat."
  (let* ((points (mapcar (lambda (segment) (getf segment :a)) (%segments curve)))
         (points (if (getf curve :closed) points (append points (list (getf (car (last (%segments curve))) :b)))))
         (origin (first points)) (sum (list 0d0 0d0 0d0)) (normal nil))
    (loop for (p q) on points while q
          do (setf sum (%cg+ sum (%cg-cross (%cg- p origin) (%cg- q origin)))))
    (setf normal (%plane-of-points points (if (plusp (%cg-len sum)) (%cg-unit sum) (list 0d0 0d0 1d0))))
    (values sum (or normal
                    ;; all on one line
                    (loop for (p q) on points while q
                          always (<= (%cg-len (%cg-cross (%cg- p origin) (%cg- q origin))) (* 1d-9 (+ 1 (%cg-dot (%cg- q origin) (%cg- q origin))))))))))

(defun curve-planar-p (curve)
  (cond ((eq (getf curve :type) :smooth) (and (getf curve :normal) t))
        ((getf curve :segments) (or (not (getf curve :three-d)) (and (nth-value 1 (%three-d-normal curve)) t)))
        (t t)))

(defun curve-periodic-p (curve)
  "CIRCLE and closed LWPOLYLINE, an ELLIPSE even when it is an arc, no SPLINE and no POLYLINE entity (measured on both
vendors)."
  (case (getf curve :type)
    (:circle t)
    (:smooth (%smooth-ellipse-p curve))
    (:polyline (and (getf curve :closed) (not (%heavy-p curve))))
    (t nil)))

(defun curve-area (curve)
  "Enclosed area; an open curve is closed by the chord from its end to its
start (the vendor Area convention); a LINE has area 0. BricsCAD answers 0
for an ARC whose stored angles lie outside [0, 2pi) (measured)."
  (case (cond ((%leader-p curve) :leader) ((getf curve :three-d) :three-d) (t (getf curve :type)))
    ((:line :vertex) 0.0d0)
    ((:leader :ray :xline) (and (%bricscad-p curve) 0.0d0))
    (:three-d (if (eq :vertex (getf curve :type))
                  0.0d0
                  (multiple-value-bind (sum flat) (%three-d-normal curve) (and flat (/ (%cg-len sum) 2)))))
    (:smooth (%smooth-area curve))
    (:circle (* pi (getf curve :radius) (getf curve :radius)))
    (:arc (if (and (%bricscad-p curve) (getf curve :raw-out-of-range))
              0.0d0
              (let ((r (getf curve :radius))
                    (dt (- (getf curve :end-angle) (getf curve :start-angle))))
                (* 0.5d0 r r (- dt (sin dt))))))
    (:polyline
     (let ((a 0.0d0))
       (dolist (seg (%segments curve))
         (let ((p (getf seg :a)) (q (getf seg :b)))
           (incf a (* 0.5d0 (- (* (first p) (second q)) (* (first q) (second p)))))
           (when (eq (getf seg :kind) :arc)
             (let ((th (getf seg :theta)) (r (getf seg :radius)))
               (incf a (* (signum th) 0.5d0 r r (- (abs th) (sin (abs th)))))))))
       (unless (getf curve :closed)         ; the closing chord
         (let ((p (getf (car (last (%segments curve))) :b))
               (q (getf (first (%segments curve)) :a)))
           (incf a (* 0.5d0 (- (* (first p) (second q)) (* (first q) (second p)))))))
       ;; AutoCAD, of a closed LWPOLYLINE: what it encloses when the parts on both sides are as large as each other
       (or (and (< (abs a) 1d-9) (getf curve :closed) (not (%heavy-p curve)) (not (%bricscad-p curve)) (%enclosed-area (%segments curve)))
           (abs a))))
    (t nil)))

(defun curve-enclosed-area (curve)
  "The property Area: on AutoCAD what a polyline that crosses itself encloses, else as CURVE-AREA."
  (or (and (eq (getf curve :type) :polyline) (not (%leader-p curve)) (not (getf curve :three-d)) (not (%bricscad-p curve))
           (%enclosed-area (%segments curve)))
      (curve-area curve)))
