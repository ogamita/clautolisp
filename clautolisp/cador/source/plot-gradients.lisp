;;;; plot-gradients.lisp -- hatches with gradients, transparent entities and the boundaries of XCLIP, in the PDF files of plots.
;;;;
;;;; Measured in AutoCAD 2022: probes/sunset/plot-gradients-1.scr to -5.scr. It makes pictures of the gradients; here they are
;;;; shadings of the PDF file.

(in-package #:clautolisp.cador)

;;; --- Transparency -----------------------------------------------------------------------------------------------------------

(defun %transparency-plotted-p (host layout)
  "Whether a plot of LAYOUT shows what is transparent as such: PLOTTRANSPARENCYOVERRIDE is 2, or 1 and the layout has it in its
plot settings, which is extended data there."
  (case (%sysvar-value host "PLOTTRANSPARENCYOVERRIDE" 1)
    (0 nil)
    (2 t)
    (t (let ((settings (and (layout-entity layout)
                            (find "PLOTTRANSPARENCY" (%xdata-groups (layout-entity layout))
                                  :key (lambda (group) (and (consp group) (%com-string (first group)))) :test #'equalp))))
         (eql 1 (cdr (find-if (lambda (pair) (and (consp pair) (eql 1071 (car pair)))) (rest settings))))))))

(defun %plotted-alpha (host data pen layer)
  "How much of the entity DATA is seen, from 0 to 255."
  (flet ((alpha (group otherwise)
           (case (ash (or group 0) -24) (1 (pen-alpha pen)) (2 (ldb (byte 8 0) group)) (t (funcall otherwise)))))
    (alpha (%group data 440) (lambda () (alpha (%layer-transparency-group host layer) (constantly 255))))))

(defun %write-alpha (sheet alpha)
  "What comes next is seen as much as ALPHA says."
  (when (or (/= 255 alpha) (assoc :alpha (sheet-state sheet)))
    (unless (find alpha (sheet-alphas sheet)) (vector-push-extend alpha (sheet-alphas sheet)))
    (%write-state sheet :alpha "gs" (format nil "/A~D" alpha))))

;;; --- The boundary of an insert ----------------------------------------------------------------------------------------------

(defun %insert-boundary (host insert)
  "(values POLYGON INVERTED) for the boundary of XCLIP of INSERT, in the drawing or the block that INSERT is in. It goes with the
insert when that is moved."
  (let* ((filter (%spatial-filter host insert)) (data (and filter (entity-handle-data filter))))
    (when (and data (not (eql 0 (%group data 71))))
      (let* ((numbers (loop for (code . value) in (remove-if-not #'consp data) when (eql code 40) collect (%num value)))
             (points (%group-points data 10)))
        (flet ((motion (numbers)
                 (let ((rows (loop for tail on numbers by #'cddddr collect (subseq tail 0 4))))
                   (make-motion :linear (mapcar (lambda (row) (subseq row 0 3)) rows) :target (mapcar #'fourth rows)))))
          (when (and (<= 24 (length numbers)) (<= 2 (length points)))
            (when (= 2 (length points))
              (destructuring-bind ((x y &rest a) (u v &rest b)) points
                (declare (ignore a b))
                (setf points (list (list x y) (list u y) (list u v) (list x v)))))
            (let* ((last (last numbers 24)) (back (motion (subseq last 0 12))) (world (%inverse-motion (motion (subseq last 12))))
                   (there (%insert-motion host (entity-handle-data insert))))
              (when world
                (values (loop for point in points
                              collect (%move-point there (%move-point back (%move-point world (%3d point)))))
                        (eql 1 (%group data 290)))))))))))

(defun %write-boundary-clip (sheet polygon inverted)
  "Show only what is in POLYGON, points of the world, or only what is not in it when INVERTED."
  (flet ((path (points)
           (loop for (x y) in points for first = t then nil do (%write-operator sheet (if first "m" "l") x y))
           (%write-operator sheet "h")))
    (when inverted (path '((-30000 -30000) (30000 -30000) (30000 30000) (-30000 30000))))
    (path (mapcar (lambda (point) (%page-point sheet point)) polygon))
    (%write-operator sheet (if inverted "W* n" "W n"))))

(defun %framed-inserts-p (host)
  "Whether the boundaries of XCLIP are plotted."
  (let ((all (%sysvar-value host "FRAME" 3)))
    (eql 1 (if (eql 3 all) (%sysvar-value host "XCLIPFRAME" 2) all))))

;;; --- Gradients --------------------------------------------------------------------------------------------------------------

(defun %gradient-part (kind shifted place)
  "How much of the second colour a gradient of KIND has at PLACE, from 0 to 1: across it, or from its centre outwards."
  (flet ((across () (cond ((not shifted) place) ((< place 5/16) (* 8/5 place)) (t (+ 1/2 (* 8/11 (- place 5/16)))))))
    (cond ((string= kind "LINEAR") (across))
          ((string= kind "CYLINDER") (sin (* pi (across))))
          (t (cos (* 1/2 pi place))))))

(defun %gradient-octets (kind inverted shifted from to)
  "The colours, 65 of them with three octets each, in hexadecimal digits."
  (with-output-to-string (out)
    (dotimes (i 65)
      (let* ((part (%gradient-part kind shifted (/ i 64))) (part (max 0 (min 1 (if inverted (- 1 part) part)))))
        (loop for a in from for b in to do (format out "~2,'0X" (round (+ (* (- 1 part) a) (* part b)))))))))

(defun %gradient-colors (data)
  "The first and the last colour of the gradient DATA."
  (let ((colors '()))
    (loop for (code . value) in (rest (member 453 (remove-if-not #'consp data) :key #'car))
          do (case code
               (463 (push nil colors))
               (63 (when (and colors (null (first colors)) (integerp value)) (setf (first colors) (%plotted-index-rgb (abs value)))))
               (421 (when (and colors (integerp value))
                      (setf (first colors) (list (ldb (byte 8 16) value) (ldb (byte 8 8) value) (ldb (byte 8 0) value)))))))
    (let ((colors (reverse (remove nil colors))))
      (values (or (first colors) '(0 0 0)) (or (car (last colors)) '(255 255 255))))))

(defun %plot-gradient (sheet data polygons)
  "The gradient of the hatch DATA in POLYGONS, points of the world. In a table of plot styles nothing changes it."
  (let* ((name (string-upcase (or (%com-string (%group data 470)) "LINEAR")))
         (inverted (and (< 3 (length name)) (string= "INV" name :end2 3))) (kind (if inverted (subseq name 3) name))
         (shifted (/= 0 (%num (%group data 461 0.0d0)))) (angle (%num (%group data 460 0.0d0))) (c (cos angle)) (s (sin angle))
         (plane (%plane-axes (%3d (%group data 210 '(0 0 1)))))
         (points (mapcar (lambda (point) (%world->plane plane point)) (apply #'append polygons))) (z (third (first points))))
    (destructuring-bind ((left low) (right high)) (%corners-of-points points)
      (let* ((width (- right left)) (height (- high low)) (x (/ (+ left right) 2)) (y (/ (+ low high) 2))
             (long (+ (* width (abs c)) (* height (abs s)))) (wide (+ (* width (abs s)) (* height (abs c)))) (side (max long wide))
             (linear (member kind '("LINEAR" "CYLINDER") :test #'string=)))
        (labels ((place (u v)
                   ;; the point of the page for one of the frame of the gradient, that is turned and has its origin in the middle
                   (%page-point sheet (%plane->world plane (list (+ x (- (* c u) (* s v))) (+ y (+ (* s u) (* c v))) z))))
                 (shade (at-u at-v along up)
                   (let ((origin (place at-u at-v)) (key (list kind inverted shifted)))
                     (multiple-value-bind (from to) (%gradient-colors data)
                       (let* ((entry (list (if linear 2 3) (apply #'%gradient-octets (append key (list from to)))))
                              (shades (sheet-shades sheet))
                              (index (or (position entry shades :test #'equal) (vector-push-extend entry shades))))
                         (destructuring-bind ((a b) (d e))
                             (list (mapcar #'- (place (+ at-u along) at-v) origin) (mapcar #'- (place at-u (+ at-v up)) origin))
                           (%write-operator sheet "cm" a b d e (first origin) (second origin)))
                         (%write-operator sheet "sh" (format nil "/Sh~D" index)))))))
          (when (and (plusp long) (plusp wide))
            (with-saved-state (sheet)
              (dolist (polygon polygons)
                (loop for point in polygon for first = t then nil
                      for (px py) = (%page-point sheet point) do (%write-operator sheet (if first "m" "l") px py))
                (%write-operator sheet "h"))
              (%write-operator sheet "W* n")
              (cond (linear (shade (- (/ long 2)) 0 long wide))
                    ((string= kind "HEMISPHERICAL") (shade (if shifted (- (/ side 2)) 0) (- (/ side 2)) side side))
                    ((string= kind "CURVED")
                     (shade (if shifted (- (/ long 4)) 0) (- (/ wide 2)) (* long (if shifted 5/4 3/2)) wide))
                    (t (shade (if shifted (- (/ side 4)) 0) (if shifted (/ side 4) 0) (/ side 2) (/ side 2)))))))))))
