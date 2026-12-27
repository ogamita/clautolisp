;;;; command-draw-options.lisp -- PLINE and RECTANG, and the forms of ARC and ELLIPSE with options.
;;;; Measured in AutoCAD 2022, BricsCAD V25.2 and V27: probes/sunset/probe-drawing-options.lsp.

(in-package #:clautolisp.cador)

(defun %command-token-angle (token &optional from)
  "The angle TOKEN gives, in degrees or by a point seen FROM another one; NIL for no angle."
  (let ((number (%command-token-number token)))
    (if number
        (* number (/ pi 180))
        (let ((point (and from (%command-token-point token)))) (and point (%point-angle from point))))))

(defun %command-token-distance (token from)
  "The length TOKEN gives, a number or a point seen FROM another one."
  (or (%command-token-number token)
      (let ((point (%command-token-point token))) (and point (%distance-2d from point)))))

(defun %half-turn (angle)
  "ANGLE between -pi and pi."
  (let ((turn (- (mod (+ angle pi) (* 2 pi)) pi))) (if (< (abs (+ turn pi)) 1d-12) pi turn)))

(defun %beyond (point angle distance)
  (list* (+ (first point) (* distance (cos angle))) (+ (second point) (* distance (sin angle))) (cddr point)))

(defun %angle-of-chord (length radius)
  "The angle of the arc of RADIUS over a chord of LENGTH, or NIL; of the longer one for a negative number."
  (let ((sine (/ (abs length) (* 2 (abs radius)))))
    (when (<= sine (+ 1 1d-9))
      (let ((angle (* 2 (asin (min 1 sine)))))
        (if (minusp (* length radius)) (- (* 2 pi) angle) angle)))))

(defun %report-drawing-option (given autocad bricscad)
  (clautolisp.autolisp-runtime:report-vendor-divergence "drawing-option" "COMMAND" given autocad bricscad))

;;; --- ARC -----------------------------------------------------------------------------------------------

(defun %arc-by-chord (host start end angle)
  "The arc from START to END that turns by ANGLE, clockwise when it is negative."
  (let ((way (- (%point-angle start end) (/ angle 2))))
    (%tangent-arc host start (%direction way) end)))

(defun %arc-from-ends (host start tokens)
  "ARC, start, End, the end and: the centre, Angle, Direction or Radius. The remaining tokens."
  (let ((end (%command-token-point (pop tokens))))
    (when end
      (when (%command-option-p (first tokens) "c" "center")
        (%report-drawing-option "ARC, End and _Center" "it is refused: the centre is given alone" "the centre")
        (when (%command-bricscad-p) (pop tokens)))
      (let ((option (first tokens)))
        (flet ((take (read draw)
                 (pop tokens)
                 (let ((value (funcall read (first tokens))))
                   (cond (value (pop tokens) (funcall draw value))
                         (t (%note-refused-input "~A, for ARC" (first tokens)))))))
          (cond
            ((%command-token-point option)
             (pop tokens)
             (let ((centre (%command-token-point option)))
               (%arc-entity host centre (%distance-2d centre start) (%point-angle centre start)
                            (%point-angle centre end))))
            ((%command-option-p option "a" "angle")
             (take #'%command-token-angle
                   (lambda (angle) (%arc-by-chord host start end angle) (setf *command-last-point* start))))
            ((%command-option-p option "d" "direction")
             (take (lambda (token) (%command-token-angle token start))
                   (lambda (angle)
                     (%tangent-arc host start (%direction angle) end)
                     (setf *command-last-point* (if (%command-bricscad-p) start end)
                           *command-point-differs* "ARC Direction"))))
            ((%command-option-p option "r" "radius")
             (take (lambda (token) (%command-token-distance token end))
                   (lambda (radius)
                     (let ((angle (and (/= 0 radius) (%angle-of-chord (%distance-2d start end) radius))))
                       (if angle
                           (%arc-by-chord host start end angle)
                           (%note-refused-input "the radius ~F, for ARC" radius))
                       (setf *command-last-point* end)))))
            (t (%note-refused-input "~A, for ARC" option))))))
    tokens))

;;; --- PLINE ---------------------------------------------------------------------------------------------

(defstruct (pline-vertex (:conc-name pv-)) point (bulge 0.0d0) (from-width 0.0d0) (to-width 0.0d0) (way 0.0d0) (arcs nil))

(defun %bulge-by-tangent (start way end)
  (tan (/ (%half-turn (- (%point-angle start end) way)) 2)))

(defun %bulge-by-point (start middle end)
  "The bulge of the arc from START to END through MIDDLE."
  (let* ((a (%v- middle start)) (b (%v- end middle))
         (turn (%half-turn (- (atan (second b) (first b)) (atan (second a) (first a))))))
    (tan (/ turn 2))))

(defun %pline-data (host vertices closed &optional elevation thickness)
  "The LWPOLYLINE of VERTICES."
  (append (list (cons 0 "LWPOLYLINE") (cons 100 "AcDbEntity") (cons 100 "AcDbPolyline")
                (cons 8 (%current-layer-name host)) (cons 90 (length vertices)) (cons 70 (if closed 1 0)))
          (let ((widths (loop for v in vertices collect (pv-from-width v) collect (pv-to-width v))))
            (when (every (lambda (width) (= width (first widths))) widths) (list (cons 43 (first widths)))))
          (list (cons 38 (%num (or elevation (third (pv-point (first vertices))) *command-elevation*))))
          (when (and thickness (/= 0 thickness)) (list (cons 39 (%num thickness))))
          (loop for v in vertices
                append (list (cons 10 (%pt2 (pv-point v))) (cons 40 (pv-from-width v)) (cons 41 (pv-to-width v))
                             (cons 42 (pv-bulge v))))))

(defun %take-pline (host tokens name draw)
  "Read what PLINE and, but for the widths, POLYSOLID read: points until Close or RETURN, with the arcs of Arc and its options,
Width, Halfwidth, Length and Undo. The first arc starts in the direction LASTANGLE. DRAW gets the vertices, whether they close and
the last width. The value is the tokens left."
  (let* ((vertices '()) (arcs nil) (closed nil) (tail 0.0d0)
         (width (%num (%sysvar-value host "PLINEWID" 0))) (to-width width)
         (way (%num (%sysvar-value host "LASTANGLE" 0))))
    (labels ((here () (pv-point (first vertices)))
             (end-way (bulge end) (+ (%point-angle (here) end) (* 2 (atan bulge))))
             (add (end &optional (bulge 0.0d0))
               ;; the segment is that of its first vertex
               (let ((end (%3d end)) (vertex (first vertices)))
                 (when (< 0 (%distance-2d (here) end))
                   (setf (pv-bulge vertex) (%num bulge)
                         (pv-from-width vertex) width
                         (pv-to-width vertex) to-width
                         (pv-way vertex) way
                         (pv-arcs vertex) arcs
                         way (end-way bulge end)
                         width to-width
                         tail (%num bulge))
                   (push (make-pline-vertex :point end) vertices)
                   (setf *command-last-point* end))))
             (refuse () (%note-refused-input "~A, for ~A" (first tokens) name))
             (angle (&optional from)
               (let ((angle (%command-token-angle (first tokens) from))) (if angle (pop tokens) (refuse)) angle))
             (place () (let ((point (%command-token-point (first tokens)))) (if point (pop tokens) (refuse)) point))
             (size (from)
               (let ((size (%command-token-distance (first tokens) from))) (if size (pop tokens) (refuse)) size))
             (option (&rest names) (when (apply #'%command-option-p (first tokens) names) (pop tokens) t))
             (add-turn (end angle) (add end (tan (/ angle 4))))
             (around (centre angle)
               ;; go round CENTRE by ANGLE
               (add-turn (%beyond centre (+ (%point-angle centre (here)) angle) (%distance-2d centre (here))) angle))
             (add-chord (radius angle)
               ;; the direction of the chord ends an arc of RADIUS and ANGLE
               (let ((direction (angle (here))))
                 (when direction
                   (add-turn (%beyond (here) direction (* 2 radius (sin (/ (abs angle) 2)))) angle))))
             (by-angle ()
               (let ((angle (angle)))
                 (when angle
                   (cond ((option "ce" "center")
                          (let ((centre (place))) (when centre (around centre angle))))
                         ((option "r" "radius")
                          (let ((radius (size (here)))) (when radius (add-chord radius angle))))
                         (t (let ((end (place))) (when end (add-turn end angle))))))))
             (by-centre ()
               (let ((centre (place)))
                 (when centre
                   (cond ((option "a" "angle") (let ((angle (angle))) (when angle (around centre angle))))
                         ((option "l" "length")
                          (let* ((length (size (here)))
                                 (angle (and length (%angle-of-chord length (%distance-2d centre (here))))))
                            (when angle (around centre angle))))
                         (t (let ((end (place)))
                              (when end
                                (around centre (mod (- (%point-angle centre end) (%point-angle centre (here)))
                                                    (* 2 pi))))))))))
             (by-radius ()
               (let ((radius (size (here))))
                 (when radius
                   (if (option "a" "angle")
                       (let ((angle (angle))) (when angle (add-chord radius angle)))
                       (let* ((end (place))
                              (angle (and end (/= 0 radius) (%angle-of-chord (%distance-2d (here) end) radius))))
                         (when angle
                           (add-turn end (if (minusp (%half-turn (- (%point-angle (here) end) way)))
                                             (- angle) angle))))))))
             (arc-option ()
               (cond ((option "a" "angle") (by-angle) t)
                     ((option "ce" "center") (by-centre) t)
                     ((option "cl" "close")
                      (let ((start (pv-point (first (last vertices)))))
                        (setf (pv-bulge (first vertices)) (%num (%bulge-by-tangent (here) way start))
                              closed t)
                        t))
                     ((option "d" "direction")
                      (let ((angle (angle (here))))
                        (when angle
                          (setf way angle)
                          (let ((end (place))) (when end (add end (%bulge-by-tangent (here) way end))))))
                      t)
                     ((option "l" "line") (setf arcs nil) t)
                     ((option "r" "radius") (by-radius) t)
                     ((option "s" "second")
                      (let* ((middle (place)) (end (and middle (place))))
                        (when end (add end (%bulge-by-point (here) middle end))))
                      t)))
             (line-option ()
               (cond ((option "a" "arc") (setf arcs t) t)
                     ((option "c" "cl" "close") (setf closed t) t)
                     ((option "l" "length")
                      (let ((length (size (here)))) (when length (add (%beyond (here) way length))))
                      t)))
             (widths (factor)
               (let ((from (cond ((equal (first tokens) "") (pop tokens) width)
                                 (t (let ((size (size (here)))) (and size (* factor size)))))))
                 (when from
                   (let ((to (cond ((equal (first tokens) "") (pop tokens) from)
                                   (t (let ((size (size (here)))) (and size (* factor size)))))))
                     (setf width from to-width (or to from)))))))
      (let ((start (%command-token-point (first tokens))))
        (unless start (return-from %take-pline tokens))
        (pop tokens)
        (push (make-pline-vertex :point (%3d start)) vertices))
      (loop
        (let ((token (first tokens)))
          (cond
            (closed (return))
            ((or (null tokens) (%note-input-end token)) (return))
            ((equal token "") (pop tokens) (return))
            ((%command-token-point token)
             (let* ((end (%command-token-point (pop tokens)))
                    (bulge (if arcs (%bulge-by-tangent (here) way end) 0)))
               (if (and arcs (or (< (abs bulge) 1d-12) (< 1d12 (abs bulge))))
                   (progn (%note-refused-input "an arc that goes straight on, for ~A" name)
                          (setf tail 0.0d0 *command-last-point* (here)))
                   (add end bulge))))
            ((and (string= name "PLINE") (option "w" "width")) (widths 1))
            ((and (string= name "PLINE") (option "h" "halfwidth")) (widths 2))
            ((option "u" "undo")
             (when (rest vertices)
               (pop vertices)
               (unless (or (null (rest vertices)) (eq arcs (pv-arcs (second vertices))))
                 (%report-drawing-option "PLINE and Undo of the first arc or line" "it goes back to what it drew before"
                                         "it stays with arcs or lines")
                 (unless (%command-bricscad-p) (setf arcs (pv-arcs (second vertices)))))
               (setf tail 0.0d0 way (pv-way (first vertices)) *command-last-point* (here))))
            ((if arcs (arc-option) (line-option)))
            (t (%note-refused-input "~A, for ~A" token name) (return)))))
      (when (rest vertices)
        (let ((last (first vertices)))
          (setf (pv-from-width last) width (pv-to-width last) to-width)
          ;; the last vertex of an open polyline has the bulge of the arc that ends there
          (when (and arcs (not closed)) (setf (pv-bulge last) tail)))
        (setf tokens (or (funcall draw (reverse vertices) closed to-width tokens) tokens))))
    tokens))

(defun %cmd-pline (host tokens)
  "PLINE: points until Close or RETURN -> one LWPOLYLINE, with the arcs of Arc and its options, Width,
Halfwidth, Length and Undo. The first arc starts in the direction LASTANGLE."
  (%take-pline host tokens "PLINE"
               (lambda (vertices closed width tokens)
                 (cador-set-sysvar host "PLINEWID" width)
                 (%command-entity host (%pline-data host vertices closed))
                 tokens)))

;;; --- RECTANG -------------------------------------------------------------------------------------------

(defun %rectangle-vertices (corners cut round)
  "The vertices of the rectangle CORNERS whose corners are cut at the distances CUT, (BEFORE AFTER), with an
arc when ROUND. BricsCAD starts after the first cut, and leaves the corners when they are too near."
  (destructuring-bind (before after) cut
    (let* ((sides (list (%distance-2d (first corners) (second corners)) (%distance-2d (second corners) (third corners))))
           (fits (<= (+ before after) (reduce #'min sides)))
           (a (%v- (second corners) (first corners))) (b (%v- (third corners) (second corners)))
           (bulge (if (and round fits) (* (signum (- (* (first a) (second b)) (* (second a) (first b)))) (tan (/ pi 8))) 0.0d0)))
      (%report-drawing-option "RECTANG with cut corners" "it starts before the first cut, or has each corner twice"
                              "it starts after the first cut, or has the four corners")
      (unless fits (setf before 0 after 0))
      (when (and (not fits) (%command-bricscad-p))
        (return-from %rectangle-vertices
          (mapcar (lambda (corner) (make-pline-vertex :point corner)) corners)))
      (funcall
       (if (%command-bricscad-p) (lambda (vertices) (append (rest vertices) (list (first vertices)))) #'identity)
       (loop for (previous corner next) in (loop for i below 4
                                                collect (list (nth (mod (1- i) 4) corners) (nth i corners)
                                                              (nth (mod (1+ i) 4) corners)))
            collect (make-pline-vertex :point (%beyond corner (%point-angle corner previous) before) :bulge (%num bulge))
            collect (make-pline-vertex :point (%beyond corner (%point-angle corner next) after)))))))

(defun %cmd-rectang (host tokens)
  "RECTANG: Chamfer, Elevation, Fillet, Thickness and Width, which stay for the next one; a corner; then the
other one, or Area, Dimensions or Rotation."
  (let ((choices (cador-rectangle-choices host)))
    (labels ((choice (key default) (getf choices key default))
             (choose (key value) (setf (getf choices key) value (cador-rectangle-choices host) choices))
             (number (default)
               (cond ((equal (first tokens) "") (pop tokens) default)
                     ((%command-token-number (first tokens)) (%command-token-number (pop tokens)))
                     (t (%note-refused-input "~A, for RECTANG" (first tokens)) nil)))
             (option (&rest names) (when (apply #'%command-option-p (first tokens) names) (pop tokens) t))
             (choose-number (key) (let ((number (number (choice key 0.0d0)))) (when number (choose key number)) number)))
      (loop
        (cond ((option "c" "chamfer")
               (let* ((first (number 0.0d0)) (second (and first (number first))))
                 (when second (choose :cut (list first second)) (choose :round nil))))
              ((option "f" "fillet")
               (let ((radius (number 0.0d0)))
                 (when radius (choose :cut (list radius radius)) (choose :round t))))
              ((option "e" "elevation") (choose-number :elevation))
              ((option "t" "thickness") (choose-number :thickness))
              ((option "w" "width") (choose-number :width))
              (t (return))))
      (let ((start (%command-token-point (first tokens))) (rotation (choice :rotation 0.0d0)) (opposite nil))
        (unless start (return-from %cmd-rectang tokens))
        (pop tokens)
        (loop
          (cond
            ((%command-token-point (first tokens))
             (let ((way (%v- (%command-token-point (pop tokens)) start)))
               (setf opposite (list (+ (* (first way) (cos rotation)) (* (second way) (sin rotation)))
                                    (- (* (second way) (cos rotation)) (* (first way) (sin rotation)))))
               (return)))
            ((option "r" "rotation")
             (let ((angle (%command-token-angle (first tokens) start)))
               (unless angle (return))
               (pop tokens)
               (setf rotation angle)
               (choose :rotation angle)))
            ((option "d" "dimensions")
             (%report-drawing-option "RECTANG and _Dimensions" "the sizes given" "the sizes where the cursor is, in a script")
             (let* ((length (number nil)) (width (and length (number nil)))
                    (side (and width (%command-token-point (first tokens)))))
               (when side
                 (pop tokens)
                 (let ((way (%v- side start)))
                   (flet ((toward (size across) (if (minusp across) (- size) size)))
                     (setf opposite (list (toward length (+ (* (first way) (cos rotation)) (* (second way) (sin rotation))))
                                          (toward width (- (* (second way) (cos rotation)) (* (first way) (sin rotation)))))))))
               (return)))
            ((option "a" "area")
             (%report-drawing-option "RECTANG and _Area" "the area and the side given"
                                     "V25 takes the place of the cursor, and V27 stops, in a script")
             (let* ((area (number nil)) (by-width (and (not (option "l" "length")) (option "w" "width")))
                    (side (and area (number nil))))
               (when (and side (plusp side))
                 (setf opposite (if by-width (list (/ area side) side) (list side (/ area side)))))
               (return)))
            (t (return))))
        (when (and opposite (/= 0 (first opposite)) (/= 0 (second opposite)))
          (destructuring-bind (u v) opposite
            (let* ((corners (mapcar (lambda (corner)
                                      (destructuring-bind (x y) corner
                                        (list (+ (first start) (- (* x (cos rotation)) (* y (sin rotation))))
                                              (+ (second start) (* x (sin rotation)) (* y (cos rotation))))))
                                    (list (list 0 0) (list u 0) (list u v) (list 0 v))))
                   (cut (choice :cut '(0.0d0 0.0d0))) (width (%num (choice :width 0.0d0)))
                   (thickness (choice :thickness 0.0d0))
                   (vertices (if (equal cut '(0.0d0 0.0d0))
                                 (mapcar (lambda (corner) (make-pline-vertex :point corner)) corners)
                                 (%rectangle-vertices corners cut (choice :round nil)))))
              (dolist (vertex vertices) (setf (pv-from-width vertex) width (pv-to-width vertex) width))
              (%command-entity host (%pline-data host vertices t (or (getf choices :elevation) (third start) 0)
                                                 thickness))
              (when (and (%command-bricscad-p) (getf choices :elevation) (consp *command-last-point*))
                (setf *command-last-point* (list (first *command-last-point*) (second *command-last-point*)
                                                 (%num (getf choices :elevation)))))))))
      tokens)))

;;; --- The arc of an ellipse -----------------------------------------------------------------------------

(defun %ellipse-arc (data first-axis tokens)
  "(values DATA TOKENS): DATA, a whole ellipse, from a start to an end, both angles from FIRST-AXIS, or
Parameters; the end may be an Included angle."
  (let* ((ratio (%group data 40)) (major (%group data 11))
         (shift (- (atan (second first-axis) (first first-axis)) (atan (second major) (first major))))
         (parameters nil))
    (labels ((parameter (angle)
               (let ((angle (+ angle shift)))
                 (mod (if parameters angle (atan (/ (sin angle) ratio) (cos angle))) (* 2 pi))))
             (read-angle () (let ((angle (%command-token-angle (first tokens)))) (when angle (pop tokens)) angle)))
      (when (%command-option-p (first tokens) "p" "parameter") (pop tokens) (setf parameters t))
      (let* ((start (read-angle))
             (included (and start (%command-option-p (first tokens) "i" "included") (pop tokens) t))
             (end (and start (read-angle))))
        (if end
            (let ((from (parameter start)) (to (parameter (if included (+ start end) end))))
              (when (<= to from) (incf to (* 2 pi)))
              (values (%put-group (%put-group data 41 (%num from)) 42 (%num to)) tokens))
            (values nil tokens))))))

(define-cador-command "PLINE" '%cmd-pline)
(define-cador-command "RECTANG" '%cmd-rectang)
