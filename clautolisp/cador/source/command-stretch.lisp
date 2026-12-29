(in-package #:clautolisp.cador)

;;;; STRETCH: the points of the objects that are in the window by which each was selected move; what
;;;; was picked moves whole. Measured on AutoCAD 2022 in its core console:
;;;; probes/sunset/probe-stretch.lsp, probe-stretch-2.lsp and probe-stretch-3.lsp.

(defvar *stretch-inside* nil "Whether a point of the drawing is in the window of the object that is stretched.")
(defvar *stretch-shift* '(0.0d0 0.0d0 0.0d0) "How far the points move.")

(defun %way-test (way &optional place)
  "The function that tells whether a point is in the window or the polygon WAY of a selection, on the screen where PLACE puts it."
  (destructuring-bind (kind . points) way
    (when place
      (let ((test (%way-test (cons kind (mapcar place points)))))
        (return-from %way-test (lambda (point) (funcall test (funcall place point))))))
    (ecase kind
      (:window (multiple-value-bind (x0 y0 x1 y1) (%rect-corners (first points) (second points))
                 (lambda (point) (%point-in-rect-p point x0 y0 x1 y1))))
      (:polygon (let ((corners (mapcar #'%xy points))) (lambda (point) (%in-polygon-p point corners)))))))

(defun %pulled-p (point &optional axes)
  "Whether POINT, of the plane of AXES or of the drawing, moves."
  (let ((point (%3d point))) (funcall *stretch-inside* (if axes (%plane->world axes point) point))))

(defun %shifted (point &optional axes)
  (%v+ (%3d point) (if axes (%world->plane axes *stretch-shift*) *stretch-shift*)))

(defun %pulled-if (test point) (if test (%shifted point) (%3d point)))

(defun %pulled (point &optional axes) (if (%pulled-p point axes) (%shifted point axes) (%3d point)))

(defun %pulled-points (points &optional axes)
  "POINTS with those in the window moved; :WHOLE when all are, NIL when none is."
  (let ((in (mapcar (lambda (point) (%pulled-p point axes)) points)))
    (cond ((notany #'identity in) nil)
          ((every #'identity in) :whole)
          (t (loop for point in points for in-p in in collect (if in-p (%shifted point axes) (%3d point)))))))

(defun %own-plane (data)
  "The axes of the plane of DATA, or NIL when it is that of the drawing."
  (let ((normal (%group data 210)))
    (and normal (not (equal '(0.0d0 0.0d0 1.0d0) (%3d normal))) (%plane-axes (%3d normal)))))

(defun %whole-if (test) (and test :whole))

;;; --- Arcs keep their height above the chord ----------------------------------------------------------------------

(defun %stretched-bulge (bulge from to new-from new-to)
  "The bulge of the arc from NEW-FROM to NEW-TO that is as high above its chord as the one from FROM to TO."
  (let ((old (%vlen (%flat (%v- to from)))) (new (%vlen (%flat (%v- new-to new-from)))))
    (if (or (zerop new) (zerop bulge) (= old new)) bulge (* bulge (/ old new)))))

(defun %stretched-arc (entity data)
  (let* ((axes (%own-plane data)) (center (%3d (%group data 10))) (radius (%num (%group data 40)))
         (from (%num (%group data 50))) (to (%num (%group data 51)))
         (ends (loop for angle in (list from to) collect (%along center radius (append (%direction angle) '(0.0d0)))))
         (moved (%pulled-points ends axes)))
    (if (consp moved)
        (let* ((bulge (%stretched-bulge (tan (/ (mod (- to from) (* 2 pi)) 4)) (first ends) (second ends) (first moved) (second moved)))
               (arc (%span-entity-data entity (%flat (first moved)) (%flat (second moved)) bulge (third center))))
          (if (assoc 40 arc)
              (%put-groups data 10 (%group arc 10) 40 (%group arc 40) 50 (%group arc 50) 51 (%group arc 51))
              data))
        moved)))

(defun %turned-with-its-chord (data chord new)
  "The arc of an ellipse DATA turned and scaled as its CHORD to NEW, its centre moved as the middle of the chord: BricsCAD. Its ends
are then not those of the chord."
  (let* ((normal (%vunit (%3d (%group data 210 '(0 0 1))))) (square (%dot-product chord chord)))
    (if (or (zerop square) (< (%vlen new) 1d-9))
        data
        (let ((along (/ (%dot-product new chord) square)) (across (/ (%dot-product new (%cross-product normal chord)) square))
              (major (%3d (%group data 11))))
          (%put-group data 11 (%unsigned-zeros (%v+ (%v* along major) (%v* across (%cross-product normal major)))))))))

(defun %stretched-ellipse (data)
  "An arc of an ellipse is drawn out along its chord, and stays as wide across it; BricsCAD turns and scales it."
  (let* ((from (%num (%group data 41 0.0d0))) (to (%num (%group data 42 (* 2 pi)))) (sweep (- to from)))
    (when (<= sweep 0) (incf sweep (* 2 pi)))
    (if (< (abs (- sweep (* 2 pi))) 1d-9)
        (%whole-if (%pulled-p (%group data 10)))
        (let* ((center (%3d (%group data 10))) (major (%3d (%group data 11))) (minor (%3d (%ellipse-minor-axis data)))
               (ends (list (%ellipse-point data from) (%ellipse-point data to)))
               (moved (%pulled-points ends)))
          (cond
            ((not (consp moved)) moved)
            ((%command-bricscad-p)
             (%put-group (%turned-with-its-chord data (%v- (second ends) (first ends)) (%v- (second moved) (first moved)))
                         10 (%v+ center (%v* 1/2 (%3d *stretch-shift*)))))
            (t
              (let* ((normal (%vunit (%3d (%group data 210 '(0 0 1)))))
                     (chord (%v- (second ends) (first ends))) (new (%v- (second moved) (first moved)))
                     (long (%vlen chord)) (new-long (%vlen new)))
                (if (or (zerop long) (zerop new-long))
                    data
                    (let* ((u (%v* (/ long) chord)) (v (%cross-product normal u))
                           (new-u (%v* (/ new-long) new)) (new-v (%cross-product normal new-u)))
                      (flet ((image (vector)
                               (%v+ (%v* (* (/ new-long long) (%dot-product vector u)) new-u) (%v* (%dot-product vector v) new-v))))
                        ;; half diameters of the image, conjugate but not at right angles
                        (let* ((p (image major)) (q (image minor))
                               (turn (/ (atan (* 2 (%dot-product p q)) (- (%dot-product p p) (%dot-product q q))) 2))
                               (axis (%v+ (%v* (cos turn) p) (%v* (sin turn) q)))
                               (other (%v- (%v* (cos turn) q) (%v* (sin turn) p)))
                               (start (- from turn)))
                          ;; AutoCAD has the start in the first half turn, its end included
                          (loop while (<= start 1d-9) do (incf start pi) (setf axis (%v* -1 axis)))
                          (loop while (> start (+ pi 1d-9)) do (decf start pi) (setf axis (%v* -1 axis)))
                          (%put-groups data
                                       10 (%unsigned-zeros (%v+ (first moved) (image (%v- center (first ends)))))
                                       11 (%unsigned-zeros axis) 40 (/ (%vlen other) (%vlen axis))
                                       41 start 42 (+ start sweep)))))))))))))

;;; --- Polylines, splines, multilines ------------------------------------------------------------------------------

(defun %stretched-bulges (points moved bulges closed)
  (loop for bulge in bulges
        for (from . to) on points for (new-from . new-to) on moved
        collect (cond ((or to closed)
                       (%stretched-bulge bulge from (or (first to) (first points)) new-from (or (first new-to) (first moved))))
                      (t bulge))))

(defun %stretched-lwpolyline (data)
  (let* ((axes (%own-plane data)) (z (%num (%group data 38 0.0d0)))
         (points (mapcar (lambda (p) (append (%xy p) (list z))) (%group-points data 10)))
         (moved (%pulled-points points axes)))
    (if (not (consp moved))
        moved
        (let ((bulges (let ((rows '()))
                        (loop for (code . value) in data
                              do (case code (10 (push 0.0d0 rows)) (42 (when rows (setf (first rows) (%num value))))))
                        (nreverse rows))))
          (setf bulges (cons nil (%stretched-bulges points moved bulges (logtest 1 (%group data 70 0)))))
          (%map-groups (lambda (code value)
                         (declare (ignorable value))
                         (case code
                           (10 (pop bulges) (%flat (pop moved)))
                           (42 (first bulges))))
                       data)))))

(defun %stretch-polyline (host entity)
  "Move the vertices of a POLYLINE. Returns :WHOLE when all are to move."
  (let* ((data (entity-handle-data entity)) (flat (not (logtest (logior 8 16 64) (%group data 70 0))))
         (axes (and flat (%own-plane data)))
         (vertices (remove-if (lambda (part) (or (not (eq :vertex (entity-handle-kind part)))
                                                 ;; a face, not a point
                                                 (eql 128 (logand 192 (%group (entity-handle-data part) 70 0)))))
                              (%entity-parts host entity)))
         (points (mapcar (lambda (vertex) (%3d (%group (entity-handle-data vertex) 10))) vertices))
         (moved (and points (%pulled-points points axes))))
    (when (consp moved)
      (let ((bulges (if flat
                        (%stretched-bulges points moved
                                           (mapcar (lambda (vertex) (%num (%group (entity-handle-data vertex) 42 0.0d0))) vertices)
                                           (logtest 1 (%group data 70 0)))
                        '())))
        (loop for vertex in vertices for old in points for new in moved
              for bulge = (pop bulges)
              for groups = (entity-handle-data vertex)
              do (unless (equal old new) (setf groups (%put-group groups 10 new)))
                 (when (and bulge (%group groups 42) (/= bulge (%num (%group groups 42)))) (setf groups (%put-group groups 42 bulge)))
                 (setf (entity-handle-data vertex) groups))
        (%note-entity-modified entity)))
    moved))

(defun %stretched-spline (data)
  (let* ((fit (%group-points data 11)) (moved (%pulled-points (or fit (%group-points data 10)))))
    (cond ((not (consp moved)) moved)
          (fit (or (ignore-errors (%refitted-spline data "FitPoints" nil :points moved)) data))
          (t (%replace-run data 10 moved)))))

(defun %stretched-points (data codes &optional axes)
  "DATA with the points of its groups CODES moved one by one."
  (let* ((codes (remove-if-not (lambda (code) (%group data code)) codes))
         (moved (%pulled-points (mapcar (lambda (code) (%group data code)) codes) axes)))
    (if (consp moved)
        (loop for code in codes for point in moved do (setf data (%put-group data code point)) finally (return data))
        moved)))

;;; --- Texts -------------------------------------------------------------------------------------------------------

(defun %stretched-text (data vertical)
  "A text moves with its place, one between two points with either. For BricsCAD the second of two points also moves alone, and
the start of the letters takes the text along. VERTICAL is the group of its vertical place."
  (let ((axes (%own-plane data)) (across (%group data 72 0)))
    (%whole-if (cond ((and (member across '(3 5)) (%command-bricscad-p) (%pulled-p (%group data 11) axes)
                           (not (%pulled-p (%group data 10) axes)))
                      (return-from %stretched-text
                        (%normalise-text-alignment (%put-group data 11 (%shifted (%group data 11) axes)))))
                     ((member across '(3 5)) (or (%pulled-p (%group data 10) axes) (%pulled-p (%group data 11) axes)))
                     ((or (/= 0 across) (/= 0 (%group data vertical 0)))
                      (or (%pulled-p (%group data 11 '(0 0 0)) axes)
                          (and (%command-bricscad-p) (%pulled-p (%group data 10) axes))))
                     (t (%pulled-p (%group data 10) axes))))))

(defun %stretched-width (entity data)
  "For BricsCAD an MTEXT has one more point, level with its place, at its right end (at the left one for a text that
ends at its place), which changes its width; the place stays."
  (let* ((width (%num (%group data 41 0.0d0))) (column (mod (1- (max 1 (min 9 (%group data 71 1)))) 3))
         (corners (%mtext-corners entity)) (u (%vunit (%v- (second corners) (first corners)))) (side (if (= column 2) -1 1)) (part (if (= column 1) 1/2 1))
         (end (%along (%3d (%group data 10)) (* side part width) u)))
    (when (and (plusp width) (%pulled-p end))
      (let ((new (+ width (/ (* side (%dot-product *stretch-shift* u)) part))))
        (if (plusp new) (%put-group data 41 (* 1.0d0 new)) data)))))

(defun %stretched-mtext (entity data)
  "An MTEXT moves with its place; a corner of its frame moves the two sides that meet there, and two corners the
side between them."
  (let ((width (%num (%group data 41 0.0d0))))
    (cond ((%pulled-p (%group data 10)) :whole)
          ((zerop width) nil)
          ((%command-bricscad-p) (%stretched-width entity data))
          (t
           (let ((corners (%mtext-corners entity)))
             (destructuring-bind (top-left top-right low-left low-right) (mapcar #'%pulled-p corners)
               (if (not (or top-left top-right low-left low-right))
                   nil
                   (let* ((u (%vunit (%v- (second corners) (first corners))))
                          (v (let ((up (%v- (first corners) (third corners)))) (if (zerop (%vlen up)) '(0.0d0 0.0d0 0.0d0) (%vunit up))))
                          (along (%dot-product *stretch-shift* u)) (up (%dot-product *stretch-shift* v))
                          (upright (or (and top-left low-left) (and top-right low-right)))
                          (level (or (and top-left top-right) (and low-left low-right)))
                          (left (if (and (or top-left low-left) (or upright (not level))) along 0))
                          (right (if (and (or top-right low-right) (or upright (not level))) along 0))
                          (top (if (and (or top-left top-right) (or level (not upright))) up 0))
                          (low (if (and (or low-left low-right) (or level (not upright))) up 0))
                          (new-width (- (+ width right) left)))
                     (multiple-value-bind (row column) (floor (1- (max 1 (min 9 (%group data 71 1)))) 3)
                       (if (plusp new-width)
                           (%put-groups data
                                        10 (%v+ (%3d (%group data 10))
                                                (%v+ (%v* (+ left (* (/ column 2) (- right left))) u)
                                                     (%v* (+ top (* (/ row 2) (- low top))) v)))
                                        41 (* 1.0d0 new-width))
                           data))))))))))

;;; --- Dimensions --------------------------------------------------------------------------------------------------

(defun %stretched-linear (host data class)
  (let* ((first (%3d (%group data 13))) (second (%3d (%group data 14))) (end (%3d (%group data 10)))
         (aligned (equal class "AcDbAlignedDimension"))
         (way (if aligned (%vunit (%flat (%v- second first))) (%direction (%num (%group data 50 0.0d0)))))
         (line (or (%pulled-p end)
                   ;; the other end of the dimension line
                   (%pulled-p (%along end (%dot-product (%flat (%v- first end)) way) (append way '(0.0d0))))))
         (from (%pulled-p first)) (to (%pulled-p second)))
    (cond ((and from to line) :whole)
          ((or from to line)
           ;; the dimension line goes through the same point as before
           (%put-groups data 13 (%pulled first) 14 (%pulled second) 10 (%pulled-if line end)))
          ((%pulled-p (%group data 11))
           (let ((place (%shifted (%group data 11))))
             (setf data (%put-groups data 11 place 70 (logior 128 (%group data 70 0))))
             ;; the dimension line goes with the text
             (if (eql 0 (%dimension-value host data "DIMTMOVE")) (%put-group data 10 place) data))))))

(defun %stretched-ordinate (data)
  (let ((origin (%pulled-p (%group data 10))) (feature (%pulled-p (%group data 13)))
        (end (or (%pulled-p (%group data 14)) (%pulled-p (%group data 11)))))
    (cond ((and origin feature end) :whole)
          ((or origin feature end)
           (setf data (%put-groups data 10 (%pulled (%group data 10)) 13 (%pulled (%group data 13))))
           (if end
               (%put-groups data 14 (%shifted (%group data 14)) 11 (%shifted (%group data 11)) 70 (logior 128 (%group data 70 0)))
               data)))))

(defun %turned-with-its-text (data class)
  "The radius or diameter DATA of BricsCAD: it turns with its point on the circle and keeps the distance of its text; with its text
too, which stays where it was put outside of the circle; its center moves alone, and it turns to its text."
  (let* ((place (%3d (%group data 11))) (chord (%3d (%group data 15))) (far (%3d (%group data 10)))
         (diameter (equal class "AcDbDiametricDimension"))
         (center (if diameter (%v* 0.5d0 (%v+ chord far)) far))
         (radius (%vlen (%v- chord center))) (distance (%vlen (%v- place center)))
         (far-p (%pulled-p far)) (chord-p (%pulled-p chord)) (text-p (%pulled-p place)))
    (flet ((toward (point center text)
             ;; TEXT: its new place, or its distance
             (let ((way (%v- point center)))
               (if (zerop (%vlen way))
                   data
                   (let ((way (%vunit way)))
                     (%put-groups data 10 (if diameter (%along center (- radius) way) center) 15 (%along center radius way)
                                  11 (if (consp text) text (%along center text way))))))))
      (cond ((and far-p (or chord-p text-p)) :whole)
            (far-p (if diameter
                       (toward (%v- (%v* 2.0d0 center) (%shifted far)) center distance)
                       (toward place (%shifted far) place)))
            (text-p (let ((new (%shifted place)))
                      (toward new center (if (< distance radius) distance new))))
            (chord-p (toward (%shifted chord) center distance))))))

(defun %stretched-round (data class)
  "A radius or a diameter turns about its center when its point on the circle moves; a text that was placed then
comes nearer by a tenth, as on AutoCAD."
  (let* ((place (%3d (%group data 11))) (chord (%3d (%group data 15))) (far (%3d (%group data 10)))
         (diameter (equal class "AcDbDiametricDimension"))
         (center (if diameter (%v* 0.5d0 (%v+ chord far)) far))
         (radius (%vlen (%v- chord center)))
         (far-p (%pulled-p far)) (chord-p (%pulled-p chord)) (text-p (%pulled-p place)))
    (flet ((turned (toward radius)
             (let* ((way (%v- toward center)) (long (%vlen way)))
               (if (zerop long)
                   data
                   (let ((way (%v* (/ long) way)))
                     (setf data (%put-group data 15 (%along center radius way)))
                     (when diameter (setf data (%put-group data 10 (%along center (- radius) way))))
                     (if (logtest 128 (%group data 70 0))
                         (%put-group data 11 (%along center (* 0.9d0 (%vlen (%v- place center))) way))
                         data))))))
      (cond ((and far-p (or chord-p text-p)) :whole)
            (chord-p (turned (%shifted chord) radius))
            ((and far-p diameter)
             (let ((away (%v- (%shifted far) center))) (turned (%v- center away) (%vlen away))))
            ;; the center: towards the text, which goes back to its own place
            (far-p
             (let* ((new (%shifted far)) (way (%v- place new)))
               (if (zerop (%vlen way))
                   data
                   (%put-groups data 10 new 15 (%along new radius (%vunit way))
                                70 (logandc2 (%group data 70 0) 128)))))))))

(defun %stretched-jogged (data)
  (let ((override (%pulled-p (%group data 13))) (jog (%pulled-p (%group data 14))) (chord (%pulled-p (%group data 15))))
    (cond ((and override jog) :whole)
          ((or override jog chord)
           (when chord
             (let* ((center (%3d (%group data 10))) (old (%3d (%group data 15))) (way (%v- (%shifted old) center)))
               (unless (zerop (%vlen way))
                 (setf data (%put-group data 15 (%along center (%vlen (%v- old center)) (%vunit way))))
                 (when (%command-bricscad-p) (setf data (%put-group data 14 (%level-jog data (%3d (%group data 14)))))))))
           (when override
             (let ((new (%shifted (%group data 13))))
               (setf data (%put-groups data 13 new 14 (%v* 0.5d0 (%v+ new (%3d (%group data 15))))))))
           (cond ((not jog) data)
                 ((%command-bricscad-p) (%put-group data 14 (%level-jog data (%shifted (%group data 14)))))
                 (t (%put-group data 14 (%shifted (%group data 14)))))))))

(defun %level-jog (data point)
  "POINT brought half way between the line of the jogged radius DATA and its own center, where BricsCAD keeps the jog."
  (let* ((center (%3d (%group data 10))) (out (%vunit (%v- (%3d (%group data 15)) center)))
         (arm (%v- (%3d (%group data 13)) center)) (along (%dot-product arm out)))
    (%v+ (%along center (%dot-product (%v- point center) out) out) (%v* 0.5d0 (%v- arm (%v* along out))))))

(defun %place-after-jog (host data)
  "The middle of the line of a jogged radius DATA between the jog and the arrowhead."
  (let* ((*dimension-data* data) (center (%3d (%group data 10)))
         (chord (%v- (%3d (%group data 15)) center)) (radius (%vlen chord)))
    (if (zerop radius)
        (%3d (%group data 11))
        (let* ((out (%v* (/ radius) chord)) (arm (%v- (%3d (%group data 13)) center))
               (across (%vlen (%v- arm (%v* (%dot-product arm out) out))))
               (jog (- (%dot-product (%v- (%3d (%group data 14)) center) out)
                       (/ across 2 (tan (%num (or (%dimension-value host data "DIMJOGANG") (/ pi 4))))))))
          (%along center (/ (+ jog (- radius (%num (%dimension-variable host "DIMASZ" 0.18d0)))) 2) out)))))

(defun %arc-with-its-text (data at)
  "The point of the arc of DATA, the group AT, goes to the other side of the text."
  (let* ((center (if (= at 16)
                     (or (%line-intersection-point (%3d (%group data 13)) (%3d (%group data 14)) (%3d (%group data 15)) (%3d (%group data 10)))
                         (%3d (%group data 15)))
                     (%3d (%group data 15)))) (old (%v- (%3d (%group data 11)) center)) (new (%shifted (%group data 11)))
         (arm (%v- (%3d (%group data at)) center)))
    (if (zerop (%vlen old))
        data
        (let* ((axis (%vunit old)) (other (%v- (%v* (* 2 (%dot-product arm axis)) axis) arm)))
          (%put-groups data 11 new 70 (logior 128 (%group data 70 0))
                       at (%along center (%vlen (%v- new center)) (%vunit other)))))))

(defun %stretched-angular (host data class)
  "The groups with the ends of the sides move one by one, and the arc with its own point or its text."
  (let* ((lines (equal class "AcDb2LineAngularDimension")) (arc (equal class "AcDbArcDimension"))
         (at (if lines 16 10))
         ;; the center of an arc stays, but for BricsCAD
         (ends (cond (lines '(10 13 14 15)) ((and arc (not (%command-bricscad-p))) '(13 14)) (t '(13 14 15))))
         (in (loop for code in ends collect (%pulled-p (%group data code))))
         (at-p (or (%pulled-p (%group data at)) (and (not arc) (%pulled-p (%group data 11))))))
    (cond ((and (or at-p (%command-bricscad-p)) (or (not arc) (%command-bricscad-p)) (every #'identity in)) :whole)
          ((not (%command-bricscad-p))
           (when (or at-p (some #'identity in)) (%stretched-ends host data class ends in at at-p)))
          ;; BricsCAD: one of three points moves whole only
          ((not (or arc lines)) nil)
          ;; the arc goes through the new place of the text
          ((and (notany #'identity in) (%pulled-p (%group data 11))) (%arc-with-its-text data at))
          ((or at-p (some #'identity in)) (%stretched-ends host data class ends in at at-p)))))

(defun %stretched-ends (host data class ends in at at-p)
  "The angular or arc dimension DATA with those groups of ENDS moved that IN says, and its arc, through the group AT, when AT-P."
  (loop for code in ends for in-p in in when in-p do (setf data (%put-group data code (%shifted (%group data code)))))
  (when at-p (setf data (%put-group data at (%shifted (%group data at)))))
  (let ((fresh (ignore-errors (let ((*dimension-data* data)) (%fresh-dimension host data class)))))
    (if fresh (%put-group data at (%group fresh at)) data)))

(defun %stretched-dimension (host data)
  (let* ((class (%dimension-class data))
         (new (cond ((member class *linear-dimensions* :test #'equal) (%stretched-linear host data class))
                    ((equal class "AcDbOrdinateDimension") (%stretched-ordinate data))
                    ((member class '("AcDbRadialDimension" "AcDbDiametricDimension") :test #'equal)
                     (if (%command-bricscad-p) (%turned-with-its-text data class) (%stretched-round data class)))
                    ((equal class "AcDbRadialDimensionLarge") (%stretched-jogged data))
                    (t (%stretched-angular host data class)))))
    (cond ((not (consp new)) new)
          ((and (equal class "AcDbRadialDimensionLarge") (not (and (%command-bricscad-p) (equal (%group new 15) (%group data 15))))
                (or (not (equal (%group new 13) (%group data 13))) (not (equal (%group new 15) (%group data 15)))))
           (%drawn-again host (%put-group new 11 (%place-after-jog host new))))
          ;; a text that is not placed is said to be on the line
          ((and (equal class "AcDbRadialDimension") (logtest 128 (logandc2 (%group data 70 0) (%group new 70 0))))
           (let* ((drawn (%drawn-again host new)) (center (%3d (%group drawn 10)))
                  (way (%vunit (%v- (%3d (%group drawn 15)) center))))
             (%put-group drawn 11 (%along center (%dot-product (%v- (%3d (%group drawn 11)) center) way) way))))
          (t (%drawn-again host new)))))

;;; --- The rest ----------------------------------------------------------------------------------------------------

(defun %stretched-hatch (host entity)
  "A hatch moves whole, with the middle of its box."
  (let ((box (%entity-bounding-box host entity)))
    (when box (%whole-if (%pulled-p (%v* 0.5d0 (%v+ (%3d (first box)) (%3d (second box)))))))))

(defun %stretched-wipeout (data)
  (let* ((corner (%3d (%group data 10))) (u (%3d (%group data 11))) (v (%3d (%group data 12)))
         (points (loop for p in (%group-points data 14)
                       collect (%v+ corner (%v+ (%v* (+ 0.5d0 (first p)) u) (%v* (- 0.5d0 (second p)) v)))))
         (moved (%pulled-points points)))
    (if (or (not (consp moved)) (/= 0 (second u)) (/= 0 (first v)))
        (and (eq :whole moved) moved)
        (let* ((xs (mapcar #'first moved)) (ys (mapcar #'second moved))
               (left (reduce #'min xs)) (low (reduce #'min ys)) (high (reduce #'max ys))
               (size (max (- (reduce #'max xs) left) (- high low))))
          ;; AutoCAD keeps the square at the upper left corner, BricsCAD at the lower left one
          (when (%command-bricscad-p) (setf high (+ low size)))
          (%replace-run (%put-groups data 10 (list left (- high size) (third corner)) 11 (list size 0.0d0 0.0d0) 12 (list 0.0d0 size 0.0d0))
                        14 (loop for (x y) in moved
                                 collect (list (- (/ (- x left) size) 0.5d0) (- (/ (- high y) size) 0.5d0) 0.0d0)))))))

(defun %stretched-multileader (data)
  "The points of the arrows of a multileader move one by one, the landing and the text together. Measured on BricsCAD only."
  (let ((content (or (%pulled-p (%part-group data :leader 10 '(0 0 0))) (%pulled-p (%part-group data :context 12 '(0 0 0)))))
        (points '()))
    (%map-parts (lambda (section code value) (when (and (eq section :line) (eql code 10)) (push value points) nil)) data)
    (setf points (nreverse points))
    (cond ((and content (every #'%pulled-p points)) :whole)
          ((or content (some #'%pulled-p points))
           (%map-parts (lambda (section code value)
                         (declare (ignore value))
                         (when (and (eq section :line) (eql code 10)) (%pulled (pop points))))
                       (if content (%moved-multileader data (apply #'%translation *stretch-shift*) nil) data))))))

(defun %stretched (host entity)
  "The data of ENTITY with the points in the window moved, :WHOLE when it moves whole, or NIL."
  (let ((data (entity-handle-data entity)))
    (case (entity-handle-kind entity)
      (:line (%stretched-points data '(10 11)))
      (:3dface (%stretched-points data '(10 11 12 13)))
      ((:solid :trace) (%stretched-points data '(10 11 12 13) (%own-plane data)))
      (:arc (%stretched-arc entity data))
      (:ellipse (%stretched-ellipse data))
      (:lwpolyline (%stretched-lwpolyline data))
      (:polyline (%stretch-polyline host entity))
      (:spline (%stretched-spline data))
      (:mline (let ((moved (%pulled-points (%group-points data 11)))) (if (consp moved) (%put-mline host data moved) moved)))
      (:multileader (%stretched-multileader data))
      (:leader (let ((moved (%pulled-points (%group-points data 10)))) (if (consp moved) (%replace-run data 10 moved) moved)))
      (:text (%stretched-text data 73))
      (:attdef (%stretched-text data 74))
      (:mtext (%stretched-mtext entity data))
      ((:dimension :arc_dimension :large_radial_dimension) (%stretched-dimension host data))
      ((:hatch :mpolygon) (%stretched-hatch host entity))
      (:wipeout (%stretched-wipeout data))
      ((:circle :insert :shape :acad_table) (%whole-if (%pulled-p (%group data 10) (%own-plane data))))
      (:tolerance
       (%whole-if (or (%pulled-p (%group data 10))
                      ;; BricsCAD: by the end of its frame, too
                      (and (%command-bricscad-p)
                           (let ((box (%entity-bounding-box host entity)))
                             (and box (%pulled-p (list (first (second box)) (/ (+ (second (first box)) (second (second box))) 2) 0.0d0))))))))
      ((:point :ray :xline :image :viewport :pdfunderlay :pdfreference) (%whole-if (%pulled-p (%group data 10))))
      ;; not measured: whole, when all that shows is in the window
      (t (let ((outline (%entity-outline host entity)))
           (%whole-if (and outline (every (lambda (side) (and (%pulled-p (first side)) (%pulled-p (second side)))) outline))))))))

(defun %report-stretch (entity new)
  "Warn when ENTITY is of a kind of which the products do not move the same points; NEW is what it becomes."
  (let* ((data (entity-handle-data entity))
         (class (and (member (entity-handle-kind entity) '(:dimension :arc_dimension :large_radial_dimension)) (%dimension-class data))))
    (flet ((say (given autocad bricscad) (%report-edit-option (format nil "STRETCH of a part of ~A" given) autocad bricscad)))
      (cond ((or (eq new :whole) (and (not (consp new)) (null class))))
            ((eq :ellipse (entity-handle-kind entity)) (say "an arc of an ellipse" "its ends go with the window" "it is only turned and scaled"))
            ((eq :mtext (entity-handle-kind entity)) (say "the frame of an MTEXT" "its corners move" "one point changes its width"))
            ((member class '("AcDbRadialDimension" "AcDbDiametricDimension" "AcDbRadialDimensionLarge") :test #'equal)
             (say "a radius or a diameter" "a text alone stays" "it turns with its text"))
            ((member class '("AcDb3PointAngularDimension" "AcDb2LineAngularDimension" "AcDbArcDimension") :test #'equal)
             (say "an angular dimension" "its points move one by one"
                  "one of three points stays, the text of the others takes the arc along"))))))

(defun %cmd-stretch (host tokens)
  "STRETCH: a selection, then the base point and the second one, or the displacement."
  (let ((ways '()))
    (multiple-value-bind (entities tokens)
        (let ((*selection-ways* (list :ways)))
          (multiple-value-prog1 (%command-selection host tokens) (setf ways (rest *selection-ways*))))
      (multiple-value-bind (shift tokens) (%take-displacement tokens)
        (when shift
          (dolist (entity entities)
            (let ((way (or (cdr (assoc entity ways)) :whole)))
              ;; BricsCAD moves what Last and All select
              (when (and (eq way :none) (%command-bricscad-p)) (setf way :whole))
              (cond ((eq way :whole) (%move-entity host entity (apply #'%translation shift)))
                    ((consp way)
                     (let* ((*stretch-inside* (%way-test way (funcall '%screen-place host))) (*stretch-shift* shift) (new (%stretched host entity)))
                       (%report-stretch entity new)
                       (cond ((eq new :whole) (%move-entity host entity (apply #'%translation shift)))
                             ((and (consp new) (not (eq :polyline (entity-handle-kind entity)))
                                   (not (eq new (entity-handle-data entity))))
                              (setf (entity-handle-data entity) new)
                              (%note-entity-modified entity)))))))))
        tokens))))
