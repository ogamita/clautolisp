(in-package #:clautolisp.cador)

;;;; Draw constructions of the command engine (alref Phase 4 S1,
;;;; autolisp-spec-alref-commands.issue).
;;;;
;;;; Each command is built against what the vendors MAKE, measured by
;;;; probes/sources/probe-commands.lsp, not against their documentation:
;;;; the entity type, the groups, the vertex order and where a polygon
;;;; starts are all read off the probe results (BricsCAD V26 macOS
;;;; 20261003T151707Z; AutoCAD 2022 alongside). Input is the token
;;;; sequence of one (command ...) call; malformed input degrades to
;;;; record-only, as everywhere in the engine.

(defun %pt2 (p) (list (first p) (second p)))

(defun %command-bricscad-p ()
  "True under a BricsCAD dialect (any spelling); the commands follow
AutoCAD everywhere else, strict included."
  (eq :bricscad-v26
      (clautolisp.autolisp-reader:autolisp-dialect-template-name
       (clautolisp.autolisp-runtime:current-evaluation-dialect-name))))

(defun %take-points (tokens)
  "Consume point tokens up to RETURN (consumed) or the first non-point.
Returns (values POINTS REMAINING)."
  (let ((points '()))
    (loop
      (let ((token (first tokens)))
        (cond ((null tokens) (return))
              ((equal token "") (pop tokens) (return))
              ((%command-token-point token)
               (push (%command-token-point token) points)
               (pop tokens))
              (t (return)))))
    (values (nreverse points) tokens)))

(defun %lwpolyline-data (host points &key closed)
  "An LWPOLYLINE through POINTS (2D vertices), with the subclass markers
a command-made R13+ entity needs."
  (append (list (cons 0 "LWPOLYLINE")
                (cons 100 "AcDbEntity") (cons 100 "AcDbPolyline")
                (cons 8 (%current-layer-name host))
                (cons 90 (length points))
                (cons 70 (if closed 1 0))
                (cons 38 (or (third (first points)) *command-elevation*)))
          (mapcar (lambda (p) (cons 10 (%pt2 p))) points)))

;;; POINT: one point.
(defun %cmd-point (host tokens)
  (let ((p (%command-token-point (first tokens))))
    (when p
      (pop tokens)
      (%command-entity host (list (cons 0 "POINT")
                                  (cons 8 (%current-layer-name host))
                                  (cons 10 p) (cons 50 0.0d0)))))
  tokens)

;;; RAY: a base point, then through points until RETURN -- one RAY each,
;;; group 11 the UNIT direction (measured: "1,1" -> 0.707107,0.707107).
(defun %cmd-ray (host tokens)
  (let ((base (%command-token-point (first tokens))))
    (unless base (return-from %cmd-ray tokens))
    (pop tokens)
    (multiple-value-bind (throughs rest) (%take-points tokens)
      (dolist (p throughs)
        (%command-entity host (list (cons 0 "RAY")
                                    (cons 100 "AcDbEntity") (cons 100 "AcDbRay")
                                    (cons 8 (%current-layer-name host))
                                    (cons 10 base)
                                    (cons 11 (%vunit (%v- p base))))))
      rest)))

;;; XLINE: a point, then through points until RETURN; Hor or Ver and points,
;;; Ang, the angle in degrees and points. Bisect and Offset are not modelled.
;;; ELLIPSE: axis endpoint, axis endpoint, distance to the other axis --
;;; or _Center: center, axis endpoint, distance. Measured: the center is
;;; the axis midpoint (or the given center), group 11 the vector from the
;;; center to the FIRST axis point given, 40 = distance / half-axis.
(defun %ellipse-data (host center axis-end distance)
  (let* ((major (%v- axis-end center))
         (a (%vlen major)))
    (when (and (plusp a) (plusp distance))
      (when (> distance a)
        ;; The other axis is the longer one: it becomes the major axis,
        ;; a quarter turn to the left on AutoCAD, to the right on BricsCAD.
        (let ((perp (%v* (/ (if (%command-bricscad-p) (- distance) distance) a) (list (- (second major)) (first major) 0.0d0))))
          (setf a distance major perp distance (%vlen (%v- axis-end center)))))
      (list (cons 0 "ELLIPSE")
            (cons 100 "AcDbEntity") (cons 100 "AcDbEllipse")
            (cons 8 (%current-layer-name host))
            (cons 10 center) (cons 11 major)
            (cons 40 (/ distance a))
            (cons 41 0.0d0) (cons 42 (* 2 pi))))))

(defun %cmd-ellipse (host tokens)
  (let* ((arc (and (%command-option-p (first tokens) "a" "arc") (pop tokens) t))
         (centered (%command-option-p (first tokens) "c" "center")))
    (when centered (pop tokens))
    (let* ((p1 (%command-token-point (first tokens)))
           (p2 (%command-token-point (second tokens)))
           (center (and p1 p2 (if centered p1 (%v* 0.5d0 (%v+ p1 p2)))))
           (axis-end (if centered p2 p1))
           (turned (and center (%command-option-p (third tokens) "r" "rotation") (%command-token-angle (fourth tokens))))
           (d (cond ((null center) nil)
                    (turned (* (abs (cos turned)) (%vlen (%v- axis-end center))))
                    (t (%command-token-distance (third tokens) center)))))
      (unless (and p1 p2 d) (return-from %cmd-ellipse tokens))
      (setf tokens (if turned (cddddr tokens) (cdddr tokens)))
      (let ((data (%ellipse-data host center axis-end d)))
        (when (and arc data)
          (setf (values data tokens) (%ellipse-arc data (%v- axis-end center) tokens)))
        (when data
          (%command-entity host data)
          (setf *command-last-point* center)))
      tokens)))

;;; POLYGON: sides, then a center and Inscribed/Circumscribed with a
;;; radius -- or _Edge and two points. Measured vertex order (6 inscribed
;;; r2, 5 circumscribed r2): counter-clockwise, the bottom edge
;;; horizontal, starting at vertex floor(n/2) of the sequence that begins
;;; just right of straight down: angle_j = 270 + 180/n + (floor(n/2)+j)
;;; x 360/n degrees. A circumscribed radius is the apothem. By edge: the
;;; two points, then onward counter-clockwise (the polygon on their left).
(defun %polygon-vertices (center radius n inscribed)
  (let ((r (if inscribed radius (/ radius (cos (/ pi n)))))
        (step (/ (* 2 pi) n))
        (start (+ (* 1.5d0 pi) (/ pi n) (* (floor n 2) (/ (* 2 pi) n)))))
    (loop for j below n
          for a = (+ start (* j step))
          collect (list (+ (first center) (* r (cos a)))
                        (+ (second center) (* r (sin a)))))))

(defun %polygon-toward (center point n inscribed)
  "The polygon with a vertex at POINT, or with the middle of a side there."
  (let* ((step (/ (* 2 pi) n)) (angle (%point-angle center point)) (distance (%vlen (%v- (%pt2 point) (%pt2 center)))))
    (unless inscribed (setf angle (+ angle (/ step 2)) distance (/ distance (cos (/ step 2)))))
    (loop for j below n
          collect (list (+ (first center) (* distance (cos (+ angle (* j step)))))
                        (+ (second center) (* distance (sin (+ angle (* j step)))))))))

(defun %polygon-edge-vertices (p1 p2 n)
  (let ((step (/ (* 2 pi) n))
        (side (%vlen (%v- (%pt2 p2) (%pt2 p1))))
        (heading (atan (- (second p2) (second p1)) (- (first p2) (first p1))))
        (points (list (%pt2 p1))))
    (loop repeat (1- n)
          for a = heading then (+ a step)
          do (let ((last (first points)))
               (push (list (+ (first last) (* side (cos a)))
                           (+ (second last) (* side (sin a))))
                     points)))
    (nreverse points)))

(defun %cmd-polygon (host tokens)
  (let ((n (%command-token-number (first tokens))))
    (unless (and n (>= n 3) (= n (ffloor n))) (return-from %cmd-polygon tokens))
    (pop tokens)
    (setf n (round n))
    (cond
      ((%command-option-p (first tokens) "e" "edge")
       (pop tokens)
       (let ((p1 (%command-token-point (first tokens)))
             (p2 (%command-token-point (second tokens))))
         (when (and p1 p2)
           (setf tokens (cddr tokens))
           (%command-entity host (%lwpolyline-data
                                  host (%polygon-edge-vertices p1 p2 n) :closed t)))))
      (t
       (let ((center (%command-token-point (first tokens))))
         (when center
           (pop tokens)
           (let ((inscribed t))
             (cond ((%command-option-p (first tokens) "i" "inscribed") (pop tokens))
                   ((%command-option-p (first tokens) "c" "circumscribed")
                    (setf inscribed nil) (pop tokens)))
             (let* ((radius (%command-token-number (first tokens)))
                    (point (and (not radius) (%command-token-point (first tokens)))))
               (when (or radius point)
                 (pop tokens)
                 (%command-entity host (%lwpolyline-data
                                        host (if point
                                                 (%polygon-toward center point n inscribed)
                                                 (%polygon-vertices center radius n inscribed))
                                        :closed t)))))))))
    tokens))

;;; TRACE: width, then points until RETURN. One TRACE per segment, its
;;; corners start-left, start-right, end-left, end-right; consecutive
;;; segments meet MITERED (measured: (0,0)-(4,0)-(4,3) width 0.5 ->
;;; (0,0.25) (0,-0.25) (3.75,0.25) (4.25,-0.25), then from the miter).
(defun %offset-line-intersection (p d q e)
  "Intersection of the lines P + tD and Q + uE (2D), or NIL if parallel."
  (let ((den (- (* (first d) (second e)) (* (second d) (first e)))))
    (unless (< (abs den) 1d-12)
      (let ((tt (/ (- (* (- (first q) (first p)) (second e))
                      (* (- (second q) (second p)) (first e)))
                   den)))
        (list (+ (first p) (* tt (first d))) (+ (second p) (* tt (second d))))))))

(defun %cmd-trace (host tokens)
  ;; AutoCAD 2022 makes NOTHING for this sequence (probe-commands, job
  ;; 16914120564): its TRACE is not the old wide-line command. BricsCAD
  ;; draws. So the command is consumed, and draws only under BricsCAD.
  (unless (%command-bricscad-p)
    (return-from %cmd-trace (%consume-through-return tokens)))
  (let ((w (%command-token-number (first tokens))))
    (unless w (return-from %cmd-trace tokens))
    (pop tokens)
    (multiple-value-bind (points rest) (%take-points tokens)
      (let* ((h (/ w 2.0d0))
             (pts (mapcar #'%pt2 points))
             (n (length pts)))
        (when (>= n 2)
          (flet ((left (d) (list (- (second d)) (first d))))
            (let ((dirs (loop for (a b) on pts while b collect (%vunit (%v- b a))))
                  (start-l nil) (start-r nil))
              (loop for i from 0
                    for (a b) on pts while b
                    for d = (nth i dirs)
                    for nl = (%v* h (left d))
                    do (let* ((sl (or start-l (%v+ a nl)))
                              (sr (or start-r (%v- a nl)))
                              (next (nth (1+ i) dirs))
                              (el (or (and next (%offset-line-intersection
                                                 (%v+ a nl) d
                                                 (%v+ b (%v* h (left next))) next))
                                      (%v+ b nl)))
                              (er (or (and next (%offset-line-intersection
                                                 (%v- a nl) d
                                                 (%v- b (%v* h (left next))) next))
                                      (%v- b nl))))
                         (%command-entity host
                                          (list (cons 0 "TRACE")
                                                (cons 8 (%current-layer-name host))
                                                (cons 10 (append sl (list *command-elevation*)))
                                                (cons 11 (append sr (list *command-elevation*)))
                                                (cons 12 (append el (list *command-elevation*)))
                                                (cons 13 (append er (list *command-elevation*)))))
                         (setf start-l el start-r er))))))
        rest))))

;;; 3DPOLY: points until RETURN -> a 3D POLYLINE (70 = 8) with one VERTEX
;;; (70 = 32) per point and a SEQEND, as measured.
(defun %draw-3dpoly (host points)
  "A 3D polyline through POINTS."
  (let ((layer (%current-layer-name host)))
    (%command-entity host (list (cons 0 "POLYLINE") (cons 8 layer)
                                (cons 66 1) (cons 10 (list 0.0d0 0.0d0 0.0d0))
                                (cons 70 8)))
    (dolist (p points)
      (%command-entity host (list (cons 0 "VERTEX") (cons 8 layer)
                                  (cons 10 p) (cons 70 32))))
    (%command-entity host (list (cons 0 "SEQEND") (cons 8 layer)))))

(defun %cmd-3dpoly (host tokens)
  (multiple-value-bind (points rest) (%take-points tokens)
    (when (>= (length points) 2) (%draw-3dpoly host points))
    rest))

(define-cador-command "POINT"   '%cmd-point)
(define-cador-command "RAY"     '%cmd-ray)
(define-cador-command "ELLIPSE" '%cmd-ellipse)
(define-cador-command "POLYGON" '%cmd-polygon)
(define-cador-command "TRACE"   '%cmd-trace)
(define-cador-command "3DPOLY"  '%cmd-3dpoly)

;;; SPLINE (fit points): points until RETURN, then the start and end
;;; tangent prompts answered by RETURN (default tangents). Measured on
;;; BricsCAD (0,0) (1,1) (2,0) (3,1): a degree-3 SPLINE, flags 1064, with
;;; CHORD-LENGTH parameters, a clamped knot vector whose interior knots
;;; are the interior fit points' parameters, and n+2 control points
;;; solving the interpolation with NATURAL ends (zero second derivative)
;;; -- reproduced to 1e-6 by this construction (.spline-fit check).

(defun %bspline-basis (i k u knots)
  "Cox-de Boor B-spline basis N(i,k) at U; the last span is closed."
  (if (zerop k)
      (let ((a (aref knots i)) (b (aref knots (1+ i))))
        (if (or (and (<= a u) (< u b))
                (and (= u (aref knots (1- (length knots)))) (< a u) (<= u b)))
            1.0d0 0.0d0))
      (let* ((d1 (- (aref knots (+ i k)) (aref knots i)))
             (d2 (- (aref knots (+ i k 1)) (aref knots (1+ i))))
             (l (if (zerop d1) 0.0d0
                    (* (/ (- u (aref knots i)) d1) (%bspline-basis i (1- k) u knots))))
             (r (if (zerop d2) 0.0d0
                    (* (/ (- (aref knots (+ i k 1)) u) d2)
                       (%bspline-basis (1+ i) (1- k) u knots)))))
        (+ l r))))

(defun %second-derivative-row (n knots p i)
  "Coefficients over the N control points of R_I, the I-th control point
of the spline's second derivative."
  (flet ((q (j)
           (let ((row (make-array n :initial-element 0.0d0))
                 (s (/ p (- (aref knots (+ j p 1)) (aref knots (1+ j))))))
             (incf (aref row (1+ j)) s)
             (decf (aref row j) s)
             row)))
    (let ((s (/ (1- p) (- (aref knots (+ i p 1)) (aref knots (+ i 2)))))
          (q1 (q (1+ i))) (q0 (q i)))
      (map 'vector (lambda (a b) (* s (- a b))) q1 q0))))

(defun %solve-linear (rows rhs)
  "Solve ROWS X = RHS (vectors) by Gaussian elimination with pivoting."
  (let* ((n (length rows))
         (m (make-array (list n (1+ n)))))
    (dotimes (r n)
      (dotimes (c n) (setf (aref m r c) (aref (elt rows r) c)))
      (setf (aref m r n) (elt rhs r)))
    (dotimes (c n)
      (let ((piv c))
        (loop for r from c below n
              when (> (abs (aref m r c)) (abs (aref m piv c))) do (setf piv r))
        (dotimes (k (1+ n)) (rotatef (aref m c k) (aref m piv k)))
        (dotimes (r n)
          (unless (= r c)
            (let ((f (/ (aref m r c) (aref m c c))))
              (dotimes (k (1+ n)) (decf (aref m r k) (* f (aref m c k)))))))))
    (loop for r below n collect (/ (aref m r n) (aref m r r)))))

(defun %end-tangent-row (n knots i scale-index)
  "Coefficients of the derivative at an end: 3 (P_I+1 - P_I) over the end's knot span."
  (let ((row (make-array n :initial-element 0.0d0))
        (s (/ 3 (- (aref knots (+ scale-index 1)) (aref knots scale-index)))))
    (setf (aref row (1+ i)) s (aref row i) (- s))
    row))

(defun %fit-spline (fit &key start-tangent end-tangent (power 1))
  "Knots and control points of the cubic through the FIT points, natural at an end without
a tangent (a unit vector). The knots are spaced by the POWER of the chords: 1, 1/2 or 0."
  (let* ((p 3)
         (params (let ((acc (list 0.0d0)))
                   (loop for (a b) on fit while b
                         do (push (+ (first acc) (%num (expt (%vlen (%v- b a)) power))) acc))
                   (nreverse acc)))
         (last-u (car (last params)))
         (knots (coerce (append (make-list 4 :initial-element 0.0d0)
                                (butlast (rest params))
                                (make-list 4 :initial-element last-u))
                        'vector))
         (n (+ (length fit) 2))
         (rows (append (loop for u in params
                             collect (let ((row (make-array n)))
                                       (dotimes (i n)
                                         (setf (aref row i) (%bspline-basis i p u knots)))
                                       row))
                       (list (if start-tangent
                                 (%end-tangent-row n knots 0 3)
                                 (%second-derivative-row n knots p 0))
                             (if end-tangent
                                 (%end-tangent-row n knots (- n 2) (- n 1))
                                 (%second-derivative-row n knots p (- n 3)))))))
    (values knots
            (let ((coords (loop for axis below 3
                                collect (%solve-linear
                                         rows
                                         (append (mapcar (lambda (pt) (nth axis pt)) fit)
                                                 (list (nth axis (or start-tangent '(0.0d0 0.0d0 0.0d0)))
                                                       (nth axis (or end-tangent '(0.0d0 0.0d0 0.0d0)))))))))
              (apply #'mapcar #'list coords)))))

(defun %start-of-cubic (points)
  "The derivative at the first of four POINTS of the cubic through them."
  (let* ((at (let ((sum 0.0d0))
               (cons 0.0d0 (loop for (a b) on points while b
                                 collect (incf sum (sqrt (%vlen (%v- b a))))))))
         (weights (loop for i from 1 to 3
                        collect (let ((x (nth i at)))
                                  ;; of Lagrange's polynomials; that of the first point is minus their sum
                                  (/ (reduce #'* (loop for j from 1 to 3 unless (= i j) collect (- (nth j at))))
                                     (* x (reduce #'* (loop for j from 1 to 3 unless (= i j) collect (- x (nth j at))))))))))
    (reduce #'%v+ (loop for point in (rest points) for weight in weights
                        collect (%v* weight (%v- (%3d point) (%3d (first points))))))))

(defun %closed-fit-spline (host fit)
  "The closed spline through FIT: it keeps the fit points, the first again at the end, and
has the same unit tangent, 12 and 13, at both ends: that of the cubic polynomial through its first four
points, whose parameters are spaced by the square roots of the chords. 70 has bit 2, periodic, on AutoCAD
alone."
  (let* ((points (append fit (list (first fit))))
         (tangent (%vunit (%start-of-cubic (subseq points 0 4)))))
    (multiple-value-bind (knots controls) (%fit-spline points :start-tangent tangent :end-tangent tangent)
      (%command-entity
       host
       (append (list (cons 0 "SPLINE") (cons 100 "AcDbEntity") (cons 100 "AcDbSpline")
                     (cons 8 (%current-layer-name host))
                     (cons 70 (if (%command-bricscad-p) 1065 1067)) (cons 71 3) (cons 72 (length knots)) (cons 73 (length controls))
                     (cons 74 (length points)) (cons 42 0.0d0) (cons 43 0.0d0) (cons 44 0.0d0)
                     (cons 12 tangent) (cons 13 tangent))
               (when *command-ucs* (list (cons 210 (list 0.0d0 0.0d0 1.0d0))))
               (map 'list (lambda (k) (cons 40 k)) knots)
               (mapcar (lambda (c) (cons 10 c)) controls)
               (mapcar (lambda (f) (cons 11 f)) points))))))

(defun %cmd-spline (host tokens)
  (multiple-value-bind (fit rest closed) (%take-points tokens)
    (when (and (<= 3 (length fit)) (%command-option-p (first rest) "c" "close"))
      (setf closed t)
      (pop rest))
    ;; The start / end tangent prompts, answered by RETURN.
    (loop repeat (if closed 1 2) while (equal (first rest) "") do (pop rest))
    (when (and closed (>= (length fit) 3))
      (%closed-fit-spline host fit)
      (setf *command-last-point* (first fit))
      (return-from %cmd-spline rest))
    (when (>= (length fit) 2)
      (multiple-value-bind (knots controls) (%fit-spline fit)
        (%command-entity
         host
         (append (list (cons 0 "SPLINE")
                       (cons 100 "AcDbEntity") (cons 100 "AcDbSpline")
                       (cons 8 (%current-layer-name host))
                       (cons 70 1064) (cons 71 3)
                       (cons 72 (length knots)) (cons 73 (length controls))
                       (cons 74 (length fit))
                       (cons 42 1d-10) (cons 43 1d-10) (cons 44 0.0d0))
                 ;; Default tangents: BricsCAD lists 12 / 13 as (0 0 0),
                 ;; AutoCAD omits them (measured).
                 (when (%command-bricscad-p)
                   (list (cons 12 (list 0.0d0 0.0d0 0.0d0))
                         (cons 13 (list 0.0d0 0.0d0 0.0d0))))
                 (when *command-ucs* (list (cons 210 (list 0.0d0 0.0d0 1.0d0))))
                 (map 'list (lambda (k) (cons 40 k)) knots)
                 (mapcar (lambda (c) (cons 10 c)) controls)
                 (mapcar (lambda (f) (cons 11 f)) fit)))))
    rest))

(define-cador-command "SPLINE" '%cmd-spline)

;;; MLINE: points until RETURN (or _Close), in the current multiline
;;; style, scale and justification (CMLSTYLE, CMLSCALE, CMLJUST), which its
;;; options _STyle, _Scale and _Justification set; _Undo drops a point.
;;; Measured on BricsCAD (0,0) (4,0) (4,3), scale 20, Top: per vertex the
;;; vertex (11), the outgoing segment direction (12; the last segment's at
;;; the end), the miter (13: the normalised sum of the adjacent segments'
;;; left normals), then per element 74=2, the distance along the miter
;;; (offset x scale / (miter . left normal)), 0, 75=0.
;;; Other styles: probes/sunset/probe-multiline-styles.lsp.

(defun %sysvar-value (host name default)
  (let ((cell (ignore-errors (cador-sysvar host name))))
    (cond ((funcall '%ucs-variable host name))
          (cell (sysvar-cell-value cell))
          (t default))))

(defun %mline-offsets (offsets scale justification)
  "The distances from the points, on their left, of the lines at OFFSETS, the highest first; the
JUSTIFICATION 0 puts the highest line on them, 1 the middle of the style, another one the lowest."
  (let ((zero (case justification
                (0 (first offsets)) (1 0.0d0) (t (car (last offsets))))))
    (mapcar (lambda (offset) (* scale (- offset zero))) offsets)))

(defun %mline-style-groups (host name)
  "(values GROUPS OFFSETS ANGLES) of a multiline in the style NAME: its groups 2 and 340, and the angles of its ends."
  (multiple-value-bind (handle own-name offsets) (%mline-style host name :own t)
    (if (and handle offsets)
        (values (list (cons 2 own-name) (cons 340 handle)) offsets
                (let ((data (entity-handle-data (safe-find-entity (cador-active-drawing host) handle))))
                  (list (%group data 51) (%group data 52))))
        (values (list (cons 2 (if (stringp name) name "Standard"))) (list 0.5d0 -0.5d0)))))

(defun %mline-directions (points closed bricscad)
  "The direction of each segment of a multiline. Of one between two points at the same place,
that of the next one on BricsCAD, up on AutoCAD."
  (let ((vectors (loop for (a b) on (if closed (append points (list (first points))) points)
                       while b collect (%v- b a))))
    (loop for rest on vectors
          for next = (and bricscad (find-if #'plusp rest :key #'%vlen))
          collect (cond ((plusp (%vlen (first rest))) (%vunit (first rest)))
                        (next (%vunit next))
                        (bricscad (list 1.0d0 0.0d0 0.0d0))
                        (t (list 0.0d0 1.0d0 0.0d0))))))

(defun %mline-vertices (points offsets closed bricscad &optional angles)
  "The groups of the vertices of a multiline through POINTS, whose lines are at OFFSETS; ANGLES are those of its first
and its last end, from the direction of the lines."
  (let* ((directions (or (%mline-directions points closed bricscad) (list (list 1.0d0 0.0d0 0.0d0))))
         (last (car (last directions))))
    (flet ((left (d) (list (- (second d)) (first d) 0.0d0))
           (plain (v) (mapcar (lambda (x) (if (zerop x) 0.0d0 x)) v)))
      (loop for point in points
            for in = (and closed last) then out
            for out = (or (pop directions) last)
            for sum = (if in (%v+ (left in) (left out)) (left out))
            ;; back on its steps: the lines go to a point far away
            for back = (< (%vlen sum) 1d-9)
            for angle = (and (not closed)
                             (cond ((eq point (first points)) (first angles))
                                   ((eq point (car (last points))) (second angles))))
            ;; a right angle needs nothing
            for slanted = (and (realp angle) (< 1d-4 (abs (cos angle))) (< 1d-4 (abs (sin angle))))
            for miter = (cond (slanted (%v+ (%v* (cos angle) out) (%v* (sin angle) (left out))))
                              ((not back) (%vunit sum)) (bricscad in) (t out))
            for cosine = (cond (slanted (sin angle))
                               ((not back) (%dot-product miter (left out))) (bricscad -1d-3) (t 1d-4))
            append (list (cons 11 point) (cons 12 out) (cons 13 (plain miter)))
            append (loop for offset in offsets
                         append (list (cons 74 2)
                                      (cons 41 (if (zerop offset) 0.0d0 (/ offset cosine)))
                                      (cons 41 0.0d0) (cons 75 0)))))))

(defun %cmd-mline (host tokens)
  (let ((closed nil) (points '()))
    (loop
      (let ((token (first tokens)))
        ;; the options, before the first point
        (loop while (and (null points) (rest tokens))
              do (when (and (%command-option-p token "st" "style" "s" "scale" "j" "justification")
                            (%note-input-end (second tokens)))
                   (return-from %cmd-mline tokens))
                 (cond ((%command-option-p token "st" "style")
                        (host-setvar host "CMLSTYLE" (second tokens)))
                       ((%command-option-p token "s" "scale")
                        (let ((scale (%command-token-number (second tokens))))
                          (when scale (host-setvar host "CMLSCALE" scale))))
                       ((%command-option-p token "j" "justification")
                        (let ((place (position-if (lambda (names)
                                                    (apply #'%command-option-p (second tokens) names))
                                                  '(("t" "top") ("z" "zero") ("b" "bottom")))))
                          (when place (host-setvar host "CMLJUST" place))))
                       (t (return)))
                 (setf tokens (cddr tokens) token (first tokens)))
        (cond ((null tokens) (return))
              ((equal token "") (pop tokens) (return))
              ((and points (%command-option-p token "c" "close"))
               (setf closed t) (pop tokens) (return))
              ((and (rest points) (%command-option-p token "u" "undo")) (pop points) (pop tokens))
              ((%command-token-point token)
               (push (%command-token-point token) points) (pop tokens))
              (t (return)))))
    (setf points (nreverse points))
    (when (>= (length points) 2)
      (multiple-value-bind (style offsets angles)
          (%mline-style-groups host (%sysvar-value host "CMLSTYLE" "Standard"))
        (let* ((scale (coerce (%sysvar-value host "CMLSCALE" 1.0d0) 'double-float))
               (just (%sysvar-value host "CMLJUST" 0))
               (offsets (%mline-offsets offsets scale just)))
          (%command-entity
           host
           (append (list (cons 0 "MLINE")
                         (cons 100 "AcDbEntity") (cons 100 "AcDbMline")
                         (cons 8 (%current-layer-name host)))
                   style
                   (list (cons 40 scale) (cons 70 just) (cons 71 (if closed 3 1))
                         (cons 72 (length points)) (cons 73 (length offsets))
                         (cons 10 (first points)) (cons 210 (list 0.0d0 0.0d0 1.0d0)))
                   (%mline-vertices points offsets closed (%command-bricscad-p) angles))))))
    tokens))

(define-cador-command "MLINE" '%cmd-mline)

;;; LOAD (the command, not the AutoLISP function) and SHAPE -- probe-commands,
;;; "SHAPE TRACK1 from ltypeshp.shx" (AutoCAD 2022 job 16961057455, BricsCAD
;;; V25 16961057459, V26 16961057456): after (command "_.LOAD" "ltypeshp.shx"),
;;; (command "_.SHAPE" "TRACK1" "0,0" "1" "0") makes, IDENTICALLY on both,
;;;   0=SHAPE 8=0 10=0,0,0 40=1 2=TRACK1 50=0 41=1 51=0
;;; (size, name, rotation, relative x-scale 1, oblique 0). cador does not read
;;; .shx files: once a shape file is loaded into the drawing any shape name is
;;; accepted; with none loaded, SHAPE makes nothing.

(defun %find-shape-file (name)
  (%find-support-file (if (search "." (file-namestring name))
                          (list name)
                          (list (concatenate 'string name ".shx") name))))

(defun %cmd-load (host tokens)
  (let ((name (first tokens)))
    (when (stringp name)
      (pop tokens)
      (let ((file (%find-shape-file name)))
        (when file
          (pushnew (namestring file) (cador-shape-files host) :test #'string=)))))
  tokens)

(defun %cmd-shape (host tokens)
  (let ((name (first tokens)))
    (when (and (stringp name) (plusp (length name)) (cador-shape-files host))
      (pop tokens)
      (let ((p (%command-token-point (first tokens))))
        (when p
          (pop tokens)
          (let ((size (or (%command-token-number (first tokens)) 1)))
            (pop tokens)
            (let ((rotation (or (%command-token-number (first tokens)) 0)))
              (pop tokens)
              (%command-entity host (list (cons 0 "SHAPE")
                                          (cons 8 (%current-layer-name host))
                                          (cons 10 p)
                                          (cons 40 (float size 1d0))
                                          (cons 2 (string-upcase name))
                                          (cons 50 (* (float rotation 1d0) (/ pi 180)))
                                          (cons 41 1d0)
                                          (cons 51 0d0)))))))))
  tokens)

(define-cador-command "LOAD"  '%cmd-load)
(define-cador-command "SHAPE" '%cmd-shape)

