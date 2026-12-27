;;;; command-section-plane.lisp -- SECTIONPLANE, SECTIONPLANEJOG and LIVESECTION; the sections are in section-objects.lisp.
;;;; Measured on 2026-12-27 on AutoCAD 2022, BricsCAD V25.2 and V27.1: probes/sunset/probe-section-commands.lsp and -2.lsp.
;;;; Not done: a point on a face of a solid, which AutoCAD takes for the face; it is a point of the line here.

(in-package #:clautolisp.cador)

(defparameter *section-cut-types*
  '("3DSOLID" "BODY" "SURFACE" "PLANESURFACE" "EXTRUDEDSURFACE" "REVOLVEDSURFACE" "LOFTEDSURFACE" "SWEPTSURFACE" "NURBSURFACE" "MESH")
  "What gives a new section its size. Lines and 3DFACEs do not; of the others only 3DSOLID is measured.")

(defun %corners-of-cuts (host)
  "The corners of the boxes around the solids in the space where one is."
  (let ((space (%current-space-block host)) (corners '()))
    (with-block-boxes ()
      (clautolisp.drawing:do-entities (entity (cador-active-drawing host))
        (when (and (not (entity-handle-deleted-p entity)) (equalp space (entity-handle-block entity))
                   (member (%data-type-string (entity-handle-data entity)) *section-cut-types* :test #'equalp))
          (let ((box (%entity-bounding-box host entity)))
            (when box (setf corners (append (%box-corners box) corners)))))))
    corners))

(defun %reach (corners direction)
  "(values LOW HIGH) of CORNERS along DIRECTION."
  (let ((ways (mapcar (lambda (corner) (%dot-product direction corner)) corners)))
    (values (reduce #'min ways) (reduce #'max ways))))

(defun %heights-of-section (corners from up)
  "(values ABOVE BELOW) of a section through FROM: the solids and 15 % of their height. BricsCAD does not look at solids that are
altogether on the other side."
  (if (null corners)
      (values 5.0d0 5.0d0)
      (multiple-value-bind (low high) (%reach corners up)
        (let ((base (%dot-product up from)) (margin (* 0.15d0 (- high low))))
          (flet ((height (way) (cond ((<= -1d-9 way) (+ (max 0.0d0 way) margin)) ((%bricscad-p) 5.0d0) (t margin))))
            (when (or (< base (- low 1d-9)) (< (+ high 1d-9) base))
              (%report-edit-option "SECTIONPLANE above or below all solids" "the height away from them is 15 % of theirs" "it is 5"))
            (values (height (- high base)) (height (- base low))))))))

(defun %draw-section (host points up type &key (seen t) above below (corners (%corners-of-cuts host)))
  "A section of TYPE, :PLANE, :SLICE, :BOUNDARY or :VOLUME, through POINTS, its heights along UP. SEEN: it is seen from the side that
the normal of the line leaves."
  (multiple-value-bind (up-way down-way) (if above (values above below) (%heights-of-section corners (first points) up))
    (let* ((data (append (%entity-head host "SECTIONOBJECT" "AcDbSection")
                         (list (cons 90 (ecase type (:plane 1) ((:slice :boundary) 2) (:volume 4))) (cons 91 (if seen 4 0))
                               (cons 1 (%unique-section-name host "" :numbered t)) (cons 10 up) (cons 40 up-way) (cons 41 down-way) (cons 70 70))
                         (list (cons 92 (length points))) (mapcar (lambda (point) (cons 11 point)) points) (list (cons 93 0))))
           (data (if (eq :plane type)
                     data
                     (%put-section-points data points
                                          (if (eq :slice type)
                                              (%section-corners data (* 0.04d0 (if corners
                                                                                   (multiple-value-bind (low high) (%reach corners (nth-value 2 (%section-frame data)))
                                                                                     (- high low))
                                                                                   (%section-extent data))))
                                              (%section-corners data)))))
           (section (%command-entity host data)))
      (%complete-section host section)
      (when (eq :slice type) (%note-slice host section t))
      (unless (%bricscad-p) (%change-entity section (%live-section-groups host section t)))
      (%report-edit-option "SECTIONPLANE" "the new section is live" "it is not")
      section)))

;;; --- The options --------------------------------------------------------------------------------------------------------

(defun %up-of-ucs () (if *command-ucs* (%vunit (%cross-product (second *command-ucs*) (third *command-ucs*))) (list 0.0d0 0.0d0 1.0d0)))

(defun %no-section-line-p (from to up) (< (%vlen (%cross-product up (%v- to from))) 1d-9))

(defun %crosses-section-line-p (points point up)
  "Whether the way from the last of POINTS to POINT meets the line before it, or goes back on it."
  (let* ((last (first (last points))) (x (%vunit (let ((way (%v- (second points) (first points)))) (%v- way (%v* (%dot-product way up) up)))))
         (y (%cross-product up x)))
    (flet ((flat (point) (list (%dot-product x point) (%dot-product y point))))
      (let ((before (%v- (flat last) (flat (first (last points 2))))) (way (%v- (flat point) (flat last))))
        (or (and (minusp (+ (* (first before) (first way)) (* (second before) (second way))))
                 (< (abs (- (* (first before) (second way)) (* (second before) (first way)))) 1d-9))
            (loop for (from to next) on points
                  while next
                  thereis (%segments-intersect-p (flat from) (flat to) (flat last) (flat point))))))))

(defun %straight-on-p (points point)
  (let ((before (%v- (first (last points)) (first (last points 2)))) (way (%v- point (first (last points)))))
    (and (< (%vlen (%cross-product (%vunit before) way)) 1d-9) (plusp (%dot-product before way)))))

(defun %section-side (points side up)
  "Whether SIDE is where the normal of the line through POINTS leaves: AutoCAD looks at the part of the line that is nearest, BricsCAD at
the first one."
  (flet ((beyond (from to) (%dot-product (%cross-product up (%v- to from)) (%v- side from)))
         (away (from to)
           (let* ((way (%v- to from)) (part (max 0 (min 1 (/ (%dot-product way (%v- side from)) (%dot-product way way))))))
             (%vlen (%v- side (%v+ from (%v* part way)))))))
    (let ((first (beyond (first points) (second points)))
          (nearest (loop with best = nil and distance = nil
                         for (from to) on points while to
                         when (or (null best) (< (away from to) (- distance 1d-9))) do (setf distance (away from to) best (beyond from to))
                         finally (return best))))
      (unless (eq (minusp first) (minusp nearest))
        (%report-edit-option "the side of a section with corners" "it is that of the nearest part" "it is that of the first part"))
      (<= -1d-9 (if (%bricscad-p) first nearest)))))

(defun %ask-section-line (up type)
  "(values POINTS SEEN) after Draw. AutoCAD draws a slice with two points."
  (let ((points (list (%answer-point))))
    (loop
      (let ((point (%answer '(:point))) (last (first (last points))))
        (cond ((null point) (return))
              ((%no-section-line-p last point up))
              ((and (rest points) (%crosses-section-line-p points point up)) (%note-refused-input "a line that crosses itself, which SECTIONPLANE refuses"))
              ((and (rest points) (%straight-on-p points point)) (setf points (append (butlast points) (list point))))
              (t (setf points (append points (list point)))))
        (when (and (eq :slice type) (not (%bricscad-p)) (rest points)) (return))))
    (cond ((null (rest points)) nil)
          ((and (eq :slice type) (not (%bricscad-p))) (values points t))
          (t (let ((side (loop for side = (%answer '(:point)) until (or side (not (%bricscad-p))) finally (return side))))
               (values points (or (null side) (%section-side points side up))))))))

(defun %draw-orthographic-section (host key type)
  "A section through the middle of the solids, across the axes of the UCS; without solids, of the limits. AutoCAD takes
the size of the solids along X, Y and Z of the world, whatever the axes of the UCS are."
  (let* ((corners (%corners-of-cuts host)) (frame (or *command-ucs* (list (list 0.0d0 0.0d0 0.0d0) (list 1.0d0 0.0d0 0.0d0) (list 0.0d0 1.0d0 0.0d0))))
         (axes (list (%3d (second frame)) (%3d (third frame)) (%up-of-ucs))))
    (destructuring-bind (low high)
        (if corners
            (%box-of-points corners)
            (let ((from (%3d (%sysvar-value host "LIMMIN" '(0 0)))) (to (%3d (%sysvar-value host "LIMMAX" '(420 297)))))
              (list from (append (%xy to) (list (max (- (first to) (first from)) (- (second to) (second from))))))))
      (destructuring-bind (x y z)
          (cond ((or (null corners) (not (%bricscad-p))) (%v- high low))
                (t (loop for axis in axes collect (multiple-value-bind (low high) (%reach corners axis) (- high low)))))
        (let* ((middle (%v* 0.5d0 (%v+ low high))) (margin (if corners 0.65d0 0.6d0))
               (axis-x (first axes)) (axis-y (second axes)) (axis-z (third axes)))
          (when corners (%report-edit-option "SECTIONPLANE Orthographic" "the line goes 10 % beyond the solids" "it goes as far as the solids"))
          (multiple-value-bind (along length up height seen)
              (ecase key
                (:front (values axis-x x axis-z z t)) (:back (values axis-x x axis-z z nil))
                (:top (values axis-x x axis-y y t)) (:bottom (values axis-x x axis-y y nil))
                (:right (values axis-y y axis-z z t)) (:left (values axis-y y axis-z z nil)))
            (let ((half (%v* (* length (if (and corners (%bricscad-p)) 0.5d0 0.6d0)) along)))
              (%draw-section host (list (%v- middle half) (%v+ middle half)) up type :seen seen :above (* margin height) :below (* margin height)
                                                                                     :corners corners))))))))

(defun %type-of-sections (host) (gethash "SECTION:TYPE" (cador-live-collection-ids host) :plane))

(defun %cmd-sectionplane (host tokens)
  "SECTIONPLANE: two points, or Draw, Orthographic, Type."
  (let* ((*answers* tokens) (up (%up-of-ucs)) (old (and (%bricscad-p) (< (or (%current-dialect-version) 27) 26)))
         (options '((:draw "d" "draw" "drawsection") (:orthographic "o" "orthographic") (:type "t" "type")))
         (type (if (%bricscad-p) :plane (%type-of-sections host))))
    (when old (setf options (butlast options)))
    (catch 'no-more-answers
      (loop
        (multiple-value-bind (point key)
            (apply #'%answer '(:point) options)
          (cond
            (point (let ((other (loop for other = (%answer '(:point)) until (or (null other) (not (%no-section-line-p point other up)))
                                      finally (return other))))
                     (when other (%draw-section host (list point other) up type))
                     (return)))
            ((eq :draw key)
             (multiple-value-bind (points seen) (%ask-section-line up type)
               ;; V25 has no types, and this is its boundary
               (when points (%draw-section host points up (if old :boundary type) :seen seen))
               (return)))
            ((eq :orthographic key)
             (let ((side (nth-value 1 (%answer '() '(:front "f" "front") '(:back "a" "back") '(:top "t" "top") '(:bottom "b" "bottom")
                                               '(:left "l" "left") '(:right "r" "right")))))
               (when side (%draw-orthographic-section host side type))
               (return)))
            ((eq :type key)
             (let ((new (nth-value 1 (%answer '() '(:plane "p" "plane") '(:slice "s" "slice") '(:boundary "b" "boundary") '(:volume "v" "volume")))))
               (when new
                 (setf type new)
                 (%report-edit-option "Type of SECTIONPLANE" "the next sections are of this type too" "only this one is")
                 (unless (%bricscad-p) (setf (gethash "SECTION:TYPE" (cador-live-collection-ids host)) new)))))
            ((not (%bricscad-p)) (return))))))
    *answers*))

(defun %answer-section (host)
  "The section that is picked; the products ask again for another object."
  (loop
    (when (or (null *answers*) (%note-input-end (first *answers*))) (setf *answers* '()) (throw 'no-more-answers t))
    (let ((entity (%take-pick host *answers*)))
      (pop *answers*)
      (when (and entity (eq :sectionobject (entity-handle-kind entity))) (return entity)))))

(defun %cmd-livesection (host tokens)
  "LIVESECTION: turns the live section on, or off again."
  (let ((*answers* tokens))
    (catch 'no-more-answers
      (let ((section (%answer-section host)))
        (%change-entity section (%live-section-groups host section (not (logtest 1 (%entity-group-value section 91)))))))
    *answers*))

(defun %cmd-sectionplanejog (host tokens)
  "SECTIONPLANEJOG: a section and a point on its line."
  (let ((*answers* tokens))
    (catch 'no-more-answers
      (let ((section (%answer-section host)))
        (loop for point = (%answer '(:point))
              until (or (null point) (%section-place (entity-handle-data section) point))
              do (%note-refused-input "a point that is not on the section line, which SECTIONPLANEJOG refuses")
              finally (when point (%jog-section section (%3d point) (%section-place (entity-handle-data section) point))))))
    *answers*))

(define-cador-command "SECTIONPLANE" '%cmd-sectionplane)
(define-cador-command "SECTIONPLANEJOG" '%cmd-sectionplanejog)
(define-cador-command "LIVESECTION" '%cmd-livesection)
