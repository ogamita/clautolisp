;;;; command-quick-dimension.lisp -- QDIM: the dimensions of several entities at once.
;;;;
;;;; Measured on AutoCAD 2022, BricsCAD V25 and V27: probes/sunset/probe-dimension-commands-5.lsp and -6.lsp.

(in-package #:clautolisp.cador)

(defvar *quick-dimension-kind* :continuous "The kind of dimensions QDIM made last, which it proposes.")

(defparameter *quick-dimension-kinds*
  '((:continuous "c" "continuous") (:staggered "s" "staggered") (:baseline "b" "baseline")
    (:ordinate "o" "ordinate") (:radius "r" "radius") (:diameter "d" "diameter")))

;;; --- What is measured ------------------------------------------------------------------------------------

(defun %quick-points (host entity)
  "The points of ENTITY that QDIM measures: ends, vertices and centers."
  (case (entity-handle-kind entity)
    (:line (list (%into-ucs (%3d (%entity-group-value entity 10)))
                 (%into-ucs (%3d (%entity-group-value entity 11)))))
    ((:circle :arc) (list (values (%round-geometry entity))))
    ((:lwpolyline :polyline)
     (mapcar (lambda (part) (%into-ucs (%3d (%group part 10)))) (%polyline-parts host entity)))))

(defun %quick-arcs (host entity)
  "(CENTER RADIUS START STOP) of each circle and arc of ENTITY; START is NIL for a circle."
  (case (entity-handle-kind entity)
    ((:circle :arc) (list (multiple-value-list (%round-geometry entity))))
    ((:lwpolyline :polyline) (remove nil (%polyline-arcs host entity)))))

(defun %quick-upright-p (points place)
  "Whether the dimensions of POINTS go up along the line at PLACE, which is beside them."
  (let* ((across (mapcar #'first points)) (low (reduce #'min across)) (high (reduce #'max across)) (x (first place)))
    (if (eq (%current-product) :bricscad)
        (not (< low x high))
        (not (<= low x high)))))

(defun %quick-stations (points place upright)
  "One of POINTS for each coordinate along the dimension line, the nearest to PLACE, in ascending order."
  (let ((along (if upright #'second #'first)) (across (if upright #'first #'second)) (stations '()))
    (dolist (point points)
      (let ((same (find-if (lambda (other) (< (abs (- (funcall along other) (funcall along point))) 1d-8)) stations)))
        (flet ((far (p) (abs (- (funcall across p) (funcall across place)))))
          (cond ((null same) (push point stations))
                ((< (far point) (far same)) (setf stations (substitute point same stations :test #'eq)))))))
    (sort stations #'< :key along)))

(defun %quick-dedup-points (points)
  "POINTS with coincident points (within 1d-8 in the plane) merged -- QDIM's dimension
points are the distinct stations, so a point shared by two entities counts once. Keeps the
first occurrence and the order."
  (let ((unique '()))
    (dolist (point points (nreverse unique))
      (unless (find-if (lambda (other) (< (%vlen (%v- (%flat other) (%flat point))) 1d-8)) unique)
        (push point unique)))))

(defun %quick-nearest-point (points place)
  "The one of POINTS closest to PLACE in the plane, or NIL when POINTS is empty."
  (when points
    (let ((at (%flat place)))
      (reduce (lambda (a b) (if (< (%vlen (%v- (%flat b) at)) (%vlen (%v- (%flat a) at))) b a))
              points))))

;;; --- The dimensions --------------------------------------------------------------------------------------

(defun %add-quick-linear (host from to place upright &optional side)
  "The dimension between FROM and TO through PLACE; SIDE is its DIMJUST, when that is set for it."
  (let ((made (%add-command-dimension
               host '()
               (lambda ()
                 (%add-dim-rotated host nil from to place
                                   (cond ((not upright) 0.0d0)
                                         ((eq (%current-product) :bricscad) (/ pi 2))
                                         (t (* 3 (/ pi 2)))))))))
    (when (and made side)
      (%edit-dimensions host (list made)
                        (lambda (data) (%put-overrides-by-name host data (list "DIMJUST" side)))))))

(defun %quick-level (host place points upright level)
  "PLACE, LEVEL times DIMDLI farther from POINTS, or nearer to them when LEVEL is negative."
  (let* ((across (if upright #'first #'second))
         (sign (if (< (funcall across place)
                      (/ (+ (reduce #'min points :key across) (reduce #'max points :key across)) 2))
                   -1 1))
         (step (* sign level (%dimension-variable host "DIMDLI" 3.75d0))))
    (%v+ place (if upright (list step 0.0d0 0.0d0) (list 0.0d0 step 0.0d0)))))

(defun %quick-staggered (host stations place upright)
  "Pairs from the middle to the ends: AutoCAD puts the innermost at PLACE, BricsCAD the outermost."
  (let* ((count (length stations)) (half (floor count 2))
         (pairs (loop for i from 0
                      for low = (- half 1 i)
                      for high = (+ half i)
                      while (and (<= 0 low) (< high count))
                      collect (list i (nth low stations) (nth high stations))))
         (inwards (eq (%current-product) :bricscad)))
    (loop for (level from to) in (if inwards (reverse pairs) pairs)
          do (%add-quick-linear host from to
                                (%quick-level host place stations upright
                                              (if inwards (- level (1- (length pairs))) level))
                                upright
                                ;; every other text to one side
                                (cond ((zerop level) nil) ((oddp level) 2) (t 1))))))

(defun %quick-baseline (host stations place upright datum given)
  "From the station nearest to DATUM to the others. AutoCAD goes away from PLACE on each side of it; BricsCAD
puts the longest at PLACE, and starts from the first station unless the datum point is GIVEN."
  (let* ((along (if upright #'second #'first)) (bricscad (eq (%current-product) :bricscad)))
    (flet ((far (point from) (abs (- (funcall along point) (funcall along from)))))
      (let* ((base (if (and bricscad (not given))
                       (first stations)
                       (reduce (lambda (a b) (if (< (far b datum) (far a datum)) b a)) stations)))
             (at (position base stations)) (others (remove base stations)))
        (flet ((row (points outwards)
                 (loop for point in points
                       for level from 0
                       do (%add-quick-linear host base point
                                             (%quick-level host place stations upright (if outwards level (- level)))
                                             upright))))
          (cond (bricscad (row (sort (copy-list others) #'> :key (lambda (point) (far point base))) nil))
                (t (row (reverse (subseq stations 0 at)) t)
                   (row (subseq stations (1+ at)) t))))))))

(defun %quick-ordinate (host stations place upright datum given)
  (let ((along (if upright #'second #'first)))
    (dolist (point (if (and given (eq (%current-product) :bricscad))
                       (flet ((above-p (point) (<= (funcall along datum) (funcall along point))))
                         (append (remove-if-not #'above-p stations) (reverse (remove-if #'above-p stations))))
                       stations))
      (let* ((end (if upright
                      (list (first place) (second point) (third place))
                      (list (first point) (second place) (third place))))
             (made (%add-command-dimension
                    host '() (lambda () (%add-dim-ordinate host nil point end (if upright 0 -1) datum)))))
        ;; BricsCAD writes at the end of the line, not over it
        (when (and made (eq (%current-product) :bricscad)) (%quick-in-line host made))))))

(defun %quick-in-line (host dimension)
  "Draw the ordinate DIMENSION again with its text in its line, which its groups do not tell."
  (let ((data (entity-handle-data dimension)))
    (setf (entity-handle-data dimension)
          (%put-dimension-overrides
           host (%drawn-again host (%put-overrides-by-name host data (list "DIMTAD" 0)))
           (%dimension-overrides data)))))

(defun %quick-round (host arcs place diameter)
  "The radius or the diameter of each of ARCS, on the side where PLACE is from the first."
  (let* ((way (%v- (%flat place) (%flat (first (first arcs)))))
         (common (if (< (%vlen way) 1d-10) 0.0d0 (%angle-of way)))
         ;; the texts of BricsCAD are not placed: they go where there is room
         (leader (if (eq (%current-product) :bricscad) 0.0d0 1.0d0)))
    (loop for (center radius start stop) in arcs
          for angle = (if start (+ start (/ (mod (- stop start) (* 2 pi)) 2)) common)
          for chord = (%on-circle center radius angle)
          do (let ((center center) (radius radius) (angle angle) (chord chord))
               (%add-command-dimension
                host '()
                (lambda ()
                  (if diameter
                      (%add-dim-diametric host nil chord (%on-circle center radius (+ angle pi)) leader)
                      (%add-dim-radial host nil center chord leader))))))))

;;; --- The command -----------------------------------------------------------------------------------------

(defun %make-quick-dimensions (host entities kind place datum given &optional points)
  "The dimensions of ENTITIES of KIND through PLACE. POINTS, when given, is the edited set
of dimension points to measure (QDIM Edit), used instead of the entities' own points; it
does not apply to the arc kinds :radius / :diameter, which always measure the arcs."
  (if (member kind '(:radius :diameter))
      (let ((arcs (loop for entity in entities append (%quick-arcs host entity))))
        (when arcs (%quick-round host arcs place (eq kind :diameter))))
      (let* ((points (or points (loop for entity in entities append (%quick-points host entity))))
             (upright (%quick-upright-p points place)) (stations (%quick-stations points place upright)))
        (ecase kind
          (:continuous (loop for (from to) on stations
                             while to do (%add-quick-linear host from to place upright)))
          (:staggered (%quick-staggered host stations place upright))
          (:baseline (%quick-baseline host stations place upright datum given))
          (:ordinate (%quick-ordinate host stations place upright datum given))))))

(defun %cmd-qdim (host tokens)
  "QDIM: entities, the options, and the place of the dimensions."
  (multiple-value-bind (entities tokens) (%command-selection host tokens)
    (let ((entities (remove-if-not (lambda (entity) (%quick-points host entity)) entities))
          (datum (list 0.0d0 0.0d0 0.0d0)) (given nil) (edited nil))
      (when entities
        (loop
          (let* ((token (first tokens))
                 (kind (find-if (lambda (kind) (apply #'%command-option-p token (rest kind))) *quick-dimension-kinds*)))
            (cond ((or (null tokens) (%note-input-end token)) (return))
                  ((equal token "") (pop tokens) (return))
                  ((%command-token-point token)
                   (pop tokens)
                   (when (member *quick-dimension-kind* '(:staggered :baseline :ordinate))
                     (%report-edit-option
                      (format nil "QDIM ~(~A~)" *quick-dimension-kind*)
                      "the dimensions go away from the entities, and texts are over their lines"
                      "they go towards the entities, and the texts of ordinates are in their lines"))
                   (%make-quick-dimensions host entities *quick-dimension-kind* (%command-token-point token)
                                           datum given edited)
                   (return))
                  (kind (pop tokens) (setf *quick-dimension-kind* (first kind)))
                  ;; Edit sub-loop: pick dimension points to Remove (the nearest station to
                  ;; the pick) or Add (the picked point), Remove the default, until eXit / an
                  ;; empty line. The candidate set starts from the entities' distinct
                  ;; stations; EDITED then replaces them when the dimensions are built.
                  ((%command-option-p token "e" "edit")
                   (pop tokens)
                   (let ((candidates (%quick-dedup-points
                                      (loop for entity in entities append (%quick-points host entity))))
                         (adding nil))
                     (loop
                       (let ((tk (first tokens)))
                         (cond ((or (null tokens) (%note-input-end tk) (equal tk "")) (return))
                               ((%command-option-p tk "x" "exit") (pop tokens) (return))
                               ((%command-option-p tk "a" "add") (pop tokens) (setf adding t))
                               ((%command-option-p tk "r" "remove") (pop tokens) (setf adding nil))
                               ((%command-token-point tk)
                                (let ((point (%command-token-point tk)))
                                  (pop tokens)
                                  (if adding
                                      (setf candidates (append candidates (list (%3d point))))
                                      (let ((near (%quick-nearest-point candidates point)))
                                        (when near
                                          (setf candidates (remove near candidates :test #'eq :count 1)))))))
                               (t (%note-refused-input "~S" tk) (pop tokens)))))
                     (setf edited candidates)))
                  ((%command-option-p token "p" "datumpoint")
                   (multiple-value-bind (point rest) (%take-point (rest tokens))
                     (setf tokens rest)
                     (when (consp point) (setf datum point given t))))
                  (t (%note-refused-input "~S" token) (pop tokens)))))))
    tokens))

(define-cador-command "QDIM" '%cmd-qdim)
