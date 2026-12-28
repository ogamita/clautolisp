;;;; command-trim.lisp -- TRIM, EXTEND and BREAK of lines, rays, xlines, arcs, circles, ellipses and light
;;;; polylines; the others are in command-trim-curves.lisp and command-trim-hatch.lisp. Measured in AutoCAD 2022, BricsCAD V25.2 and V27:
;;;; probes/sunset/probe-trim-extend.lsp, -2.lsp, -3.lsp and -4.lsp.

(in-package #:clautolisp.cador)

;;; A place on a curve is a number: 0 to 1 on a line, from 0 on a ray, any on an xline; the angle from the
;;; start on an arc, a circle or an ellipse; on a polyline the index of the segment and the part of it; the
;;; parameter on a spline.

(defvar *cutting-curves* '()
  "While TRIM or EXTEND changes an MLINE: the curves that cut it, where each of its lines is cut for itself.")

(defun %mirrored-p (entity)
  "Whether the points of ENTITY are those of a plane seen from below."
  (let ((normal (%entity-group-value entity 210)))
    (and (consp normal) (minusp (%num (third normal)))
         (member (entity-handle-kind entity) '(:arc :circle :lwpolyline)))))

(defun %in-plane-of (entity point)
  (if (%mirrored-p entity) (list (- (first point)) (second point)) (%xy point)))

(defun %turn-between (from to)
  "The angle from FROM to TO counter-clockwise; just before a whole turn is none."
  (let ((turn (mod (- to from) (* 2 pi)))) (if (< (- (* 2 pi) turn) 1d-12) 0.0d0 turn)))

(defun %spans-of (entity)
  "(values SPANS CLOSED VERTICES HEAD TAIL): the segments of a light polyline, a vector, as in command-fillet.lisp."
  (multiple-value-bind (head vertices tail) (%split-lwpolyline (entity-handle-data entity))
    (let ((closed (logtest 1 (%group head 70 0))))
      (values (coerce (loop for (vertex . more) on vertices
                            for next = (or (first more) (and closed (first vertices)))
                            when next
                              collect (list vertex (%xy (cdr (assoc 10 vertex))) (%xy (cdr (assoc 10 next)))
                                            (%num (or (cdr (assoc 42 vertex)) 0))))
                      'vector)
              closed vertices head tail))))

(defun %ellipse-angles (entity)
  "(values START SWEEP) of an ellipse, in its parameter."
  (let* ((from (%num (or (%entity-group-value entity 41) 0))) (to (%num (or (%entity-group-value entity 42) (* 2 pi))))
         (sweep (mod (- to from) (* 2 pi))))
    (values from (if (or (< sweep 1d-9) (< (- (* 2 pi) sweep) 1d-9)) (* 2 pi) sweep))))

(defun %path-range (entity)
  "(values FROM TO CLOSED): the places where ENTITY begins and ends, NIL when it does not; NIL NIL :NONE when it
is no curve that can be cut."
  (case (entity-handle-kind entity)
    (:line (values 0 1 nil))
    (:ray (values 0 nil nil))
    (:xline (values nil nil nil))
    (:circle (values 0 (* 2 pi) t))
    (:arc (values 0 (mod (- (%num (%entity-group-value entity 51)) (%num (%entity-group-value entity 50))) (* 2 pi)) nil))
    (:ellipse (let ((sweep (nth-value 1 (%ellipse-angles entity)))) (values 0 sweep (= sweep (* 2 pi)))))
    (:lwpolyline (multiple-value-bind (spans closed) (%spans-of entity)
                   (if (plusp (length spans)) (values 0 (length spans) closed) (values nil nil :none))))
    (:spline (let ((form (%spline-form entity)))
               (if form
                   (multiple-value-bind (from to) (%spline-ends form) (values from to nil))
                   (values nil nil :none))))
    (t (values nil nil :none))))

(defun %turn-at (entity point)
  "The angle of POINT from the start of ENTITY, an arc, a circle or an ellipse, counter-clockwise."
  (if (eq :ellipse (entity-handle-kind entity))
      (let* ((from (%v- point (%xy (%entity-group-value entity 10)))) (major (%xy (%entity-group-value entity 11)))
             (normal (%entity-group-value entity 210)) (sign (if (and (consp normal) (minusp (%num (third normal)))) -1 1))
             (ratio (%num (%entity-group-value entity 40))) (minor (list (- (* sign (second major))) (* sign (first major)))))
        (%turn-between (%ellipse-angles entity) (atan (/ (%dot-product from minor) ratio) (%dot-product from major))))
      (%turn-between (if (eq :arc (entity-handle-kind entity)) (%num (%entity-group-value entity 50)) 0)
             (%point-angle (%round-centre entity) point))))

(defun %place-on-span (span point)
  "(values PART DISTANCE) of the point of SPAN nearest to POINT."
  (destructuring-bind (vertex from to bulge) span
    (declare (ignore vertex))
    (if (and (zerop bulge) (< (%distance-2d from to) 1d-12))
        (values 0 (%distance-2d from point))
        (let ((part (%span-part span point)) (ends (if (<= (%distance-2d point from) (%distance-2d point to)) 0 1)))
          (cond ((not (<= 0 part 1)) (values ends (%distance-2d point (if (= 0 ends) from to))))
                ((zerop bulge) (values part (%distance-2d point (%v+ from (%v* part (%v- to from))))))
                (t (let ((centre (%span-centre from to bulge)))
                     (values part (abs (- (%distance-2d centre point) (%distance-2d centre from)))))))))))

(defun %place-of (entity point)
  "The place on ENTITY that is nearest to POINT."
  (let ((point (%in-plane-of entity point)))
    (ecase (entity-handle-kind entity)
      ((:line :ray :xline)
       (let* ((a (%xy (%entity-group-value entity 10))) (b (%xy (%entity-group-value entity 11)))
              (at (%line-param a (if (eq :line (entity-handle-kind entity)) b (%v+ a b)) point)))
         (case (entity-handle-kind entity) (:line (max 0 (min 1 at))) (:ray (max 0 at)) (t at))))
      ((:arc :circle :ellipse)
       (multiple-value-bind (from to closed) (%path-range entity)
         (let ((turn (%turn-at entity point)))
           ;; past an end is that end
           (cond ((or closed (<= turn to)) turn)
                 ((< (- turn to) (- (* 2 pi) turn)) to)
                 (t from)))))
      (:lwpolyline
       (let ((best 0) (least nil))
         (loop for span across (%spans-of entity) for i from 0
               do (multiple-value-bind (part far) (%place-on-span span point)
                    (when (or (null least) (< far (- least 1d-9))) (setf least far best (+ i part)))))
         best))
      (:spline (%spline-place entity point)))))

;;; What the places are on: the entity, or for an old polyline and an MLINE a light polyline that is not in the drawing.
(defun %cut-form (host entity)
  (or (case (entity-handle-kind entity)
        ;; AutoCAD cuts a closed one at its start too
        (:polyline (when (logtest 1 (%group (entity-handle-data entity) 70 0))
                     (%report-edit-option "TRIM or BREAK of a closed old polyline" "it is cut at its start too"
                                          "it stays in one part"))
                   (%old-polyline-twin host entity (not (%command-bricscad-p))))
        (:mline (%mline-twin entity)))
      entity))

(defun %between-numbers (a b part) (+ a (* part (- b a))))

(defun %point-of-span (span part)
  "The point at PART of SPAN, also before its start or past its end."
  (destructuring-bind (vertex from to bulge) span
    (declare (ignore vertex))
    (cond ((= 0 part) from)
          ((= 1 part) to)
          ((zerop bulge) (%v+ from (%v* part (%v- to from))))
          (t (let* ((centre (%span-centre from to bulge)) (radius (%distance-2d centre from))
                    (angle (+ (%point-angle centre from) (* part 4 (atan bulge)))))
               (list (+ (first centre) (* radius (cos angle))) (+ (second centre) (* radius (sin angle)))))))))

(defun %part-of-vertex (span from to)
  "The vertex SPAN begins with, for its part between FROM and TO."
  (let* ((vertex (%vertex-at (first span) (%point-of-span span from) (tan (* (- to from) (atan (fourth span))))))
         (wide (cdr (assoc 40 vertex))) (wide-end (cdr (assoc 41 vertex))))
    (when (and wide wide-end (/= wide wide-end))
      (setf (cdr (assoc 40 vertex)) (%between-numbers wide wide-end (max 0 from))
            (cdr (assoc 41 vertex)) (%between-numbers wide wide-end (min 1 to))))
    vertex))

(defun %polyline-part (entity from to)
  "The data of the light polyline ENTITY between two places. On a closed one TO can be after a whole turn, on
an open one the places can be past the ends."
  (multiple-value-bind (spans closed vertices head tail) (%spans-of entity)
    (let* ((count (length spans))
           (first (if closed (floor from) (max 0 (min (1- count) (floor from)))))
           (last (if closed (1- (ceiling to)) (max 0 (min (1- count) (1- (ceiling to))))))
           (kept (loop for k from first to last
                       for span = (aref spans (mod k count))
                       for start = (if (= k first) (- from k) 0) for end = (if (= k last) (- to k) 1)
                       when (< 1d-9 (- end start)) collect (%part-of-vertex span start end)))
           (end-span (aref spans (mod last count)))
           (end (%vertex-at (if (and (not closed) (= to count)) (car (last vertices)) (car (last kept)))
                            (%point-of-span end-span (- to last)) 0.0d0)))
      (setf kept (append kept (list end)))
      (append (%put-group (%put-group head 90 (length kept)) 70 (logandc2 (%group head 70 0) 1))
              (apply #'append kept) tail))))

(defun %linear-data (entity from to)
  "(values KIND DATA) of the line, ray or xline ENTITY between two places; NIL is without an end."
  (let* ((data (entity-handle-data entity)) (kind (entity-handle-kind entity)) (a (%3d (%group data 10)))
         (way (if (eq :line kind) (%v- (%3d (%group data 11)) a) (%3d (%group data 11))))
         (new (cond ((and from to) :line) ((or from to) :ray) (t :xline)))
         (class (cdr (assoc new '((:line . "AcDbLine") (:ray . "AcDbRay") (:xline . "AcDbXline"))))))
    (flet ((at (place) (cond ((eql 0 place) a)
                             ((and (eq :line kind) (eql 1 place)) (%3d (%group data 11)))
                             (t (%v+ a (%v* place way))))))
      (values new
              (loop for (code . value) in data
                    collect (cons code
                                  (case code
                                    (0 (symbol-name new))
                                    (10 (at (or from to 0)))
                                    (11 (cond ((eq :line new) (at to)) (from way) (to (%v* -1 way)) (t way)))
                                    (100 (if (member value '("AcDbLine" "AcDbRay" "AcDbXline") :test #'equalp) class value))
                                    (t value))))))))

(defun %part-data (entity from to)
  "(values KIND DATA) of ENTITY between the places FROM and TO."
  (let ((data (entity-handle-data entity)) (kind (entity-handle-kind entity)))
    (flet ((angle (start turn)
             (let ((angle (mod (+ start turn) (* 2 pi)))) (if (< (- (* 2 pi) angle) 1d-12) 0.0d0 (%num angle)))))
      (ecase kind
        ((:line :ray :xline) (%linear-data entity from to))
        (:lwpolyline (values kind (%polyline-part entity from to)))
        (:circle (values :arc (append (substitute '(0 . "ARC") 0 data :key #'car)
                                      (list (cons 100 "AcDbArc") (cons 50 (angle 0 from)) (cons 51 (angle 0 to))))))
        (:arc (let ((start (%num (%group data 50))) (new (copy-alist data)))
                (unless (eql 0 from) (setf new (%put-group new 50 (angle start from))))
                (unless (= to (nth-value 1 (%path-range entity))) (setf new (%put-group new 51 (angle start to))))
                (values kind new)))
        (:ellipse (let* ((start (%ellipse-angles entity)) (low (angle start from)))
                    (values kind (%put-group (%put-group (copy-alist data) 41 low) 42 (+ low (- to from))))))
        (:spline (values kind (%spline-part entity from to)))))))

(defun %become (entity kind data)
  (setf (entity-handle-kind entity) kind (entity-handle-data entity) data)
  (%note-entity-modified entity))

(defun %put-part (host target source from to)
  "Make the entity TARGET the part of SOURCE between two places."
  (case (entity-handle-kind source)
    (:polyline (%put-polyline-part host target source (%cut-form host source) from to))
    (:mline (%become target :mline (%mline-part host source from to)))
    (t (multiple-value-call #'%become target (%part-data source from to)))))

(defun %take-out (host entity from to &optional opened)
  "Take what is between the places FROM and TO out of ENTITY; NIL is the end of a ray or an xline. On a closed
curve that is from FROM on to TO. The value is :ALL, with nothing done, when nothing would stay; else the entity
made of the second part, or NIL. OPENED says to take a closed curve as an open one."
  (multiple-value-bind (low high closed) (%path-range (%cut-form host entity))
    (cond
      ((and closed (not opened))
       (%put-part host entity entity to (if (< to from) from (+ from high)))
       nil)
      ((and (%closed-spline-p entity) (< (+ low 1d-9) from) (< to (- high 1d-9)) (%spline-goes-over-start-p))
       (%become entity :spline (%with-spline-parts-joined entity from to))
       nil)
      (t
        (let ((before (and from (or (null low) (< (+ low 1d-9) from)))) (after (and to (or (null high) (< to (- high 1d-9))))))
          (cond
            ((not (or before after)) :all)
            ((and before after)
             (let ((second (%clone-entity-with-run host entity)))
               ;; made of the clone, whose groups 5 and 360 are its own
               (%put-part host second second to high)
               (%put-part host entity entity low from)
               second))
            (t (if before (%put-part host entity entity low from) (%put-part host entity entity to high))
               nil)))))))

(defun %closed-spline-p (entity)
  (and (eq :spline (entity-handle-kind entity)) (%spline-closed-p (%spline-form entity))))

(defun %spline-goes-over-start-p ()
  "Whether what stays of a closed SPLINE is one object, over its start: on AutoCAD."
  (%report-edit-option "TRIM or BREAK of a closed SPLINE"
                       "one spline stays, over its start; a part that holds the start, or is cut once, stays as it is"
                       "it is cut at its start too")
  (not (%command-bricscad-p)))

;;; --- where the entity meets the edges ---------------------------------------------------------------------

(defun %flat-copy (entity &optional slope)
  "A copy of ENTITY in the plan, where the products look for the meetings unless PROJMODE is 0. SLOPE, that of %VIEW-SLOPE, carries
it there along the view."
  (let ((height (%num (%group (entity-handle-data entity) 38 0))))
    (make-entity-handle
     :id (entity-handle-id entity) :kind (entity-handle-kind entity)
     :data (loop for (code . value) in (entity-handle-data entity)
                 collect (cons code (cond ((and (member code '(10 11)) (consp value))
                                           (let ((place (if slope (%v- (%xy value) (%v* (or (third value) height) slope)) value)))
                                             (list (first place) (second place) 0.0d0)))
                                          ((eql code 38) 0.0d0)
                                          (t value)))))))

(defun %upright-line-p (flat)
  "Whether FLAT, a %FLAT-COPY, is that of a line that is seen as a point."
  (and (eq :line (entity-handle-kind flat))
       (< (%distance-2d (%group (entity-handle-data flat) 10) (%group (entity-handle-data flat) 11)) 1d-9)))

(defun %copy-as-edge (entity)
  (make-entity-handle :id (entity-handle-id entity) :kind (entity-handle-kind entity) :data (copy-alist (entity-handle-data entity))))

(defun %view-slope (host)
  "*CUTTING-WAY*, or when PROJMODE is 2, how far the view goes in X and in Y for each unit of height; NIL when it looks down, or along
the plan."
  (when *cutting-way* (return-from %view-slope *cutting-way*))
  (when (eql 2 (%sysvar-value host "PROJMODE" 1))
    (destructuring-bind (x y z) (funcall '%view-way host)
      (unless (or (< (abs z) 1d-9) (and (< (abs (/ x z)) 1d-12) (< (abs (/ y z)) 1d-12)))
        (list (/ x z) (/ y z))))))

(defun %out-of-slope (entity slope point)
  "The place on ENTITY of the POINT of its %FLAT-COPY along SLOPE."
  (let ((data (entity-handle-data entity)))
    (if (eq :line (entity-handle-kind entity))
        (let* ((flat (entity-handle-data (%flat-copy entity slope))) (a (%xy (%group flat 10))) (b (%xy (%group flat 11)))
               (part (if (< (%distance-2d a b) 1d-12) 0 (%line-param a b point))) (from (%xy (%group data 10))))
          (%v+ from (%v* part (%v- (%xy (%group data 11)) from))))
        (%v+ point (%v* (%num (or (third (%group data 10)) (%group data 38) 0)) slope)))))

(defun %points-in-common (host one other option)
  "Where two entities meet, as IntersectWith gives it, ((X Y) ...): nowhere, when it does not know one of them."
  (loop for (x y) on (handler-case (entity-intersect-with host one other option)
                       (clautolisp.autolisp-runtime:autolisp-runtime-error () '()))
          by #'cdddr
        collect (list x y)))

(defun %lines-meet-in-space (one other extended longer)
  "The place (X Y) where the lines ONE and OTHER meet in space, in a list; ONE is longer at its ends if EXTENDED, OTHER if LONGER."
  (flet ((ends (line) (let ((data (entity-handle-data line))) (values (%3d (%group data 10)) (%3d (%group data 11)))))
         (on-it-p (part longer) (or longer (<= -1d-9 part (+ 1 1d-9)))))
    (multiple-value-bind (a b) (ends one)
      (multiple-value-bind (c d) (ends other)
        (let* ((u (%v- b a)) (v (%v- d c)) (gap (%v- c a)) (across (%cross-product u v)) (size (%dot-product across across)))
          (unless (<= size (* 1d-18 (%dot-product u u) (%dot-product v v)))
            (let* ((s (/ (%dot-product (%cross-product gap v) across) size)) (r (/ (%dot-product (%cross-product gap u) across) size))
                   (at (%v+ a (%v* s u))))
              (when (and (< (%vlen (%v- at (%v+ c (%v* r v)))) 1d-9) (on-it-p s extended) (on-it-p r longer))
                (list (%xy at))))))))))

(defun %meeting-points (host entity edges extended)
  "Where ENTITY, longer at its ends if EXTENDED, meets EDGES. The edges are longer too when EDGEMODE is 1."
  (let* ((flat (not (eql 0 (%sysvar-value host "PROJMODE" 1))))
         (longer (eql 1 (%sysvar-value host "EDGEMODE" 0)))
         (option (+ (if extended 1 0) (if longer 2 0)))
         (slope (%view-slope host))
         (form (%cut-form host entity)) (own (if flat (%flat-copy form slope) form))
         (spline (and (eq :spline (entity-handle-kind own)) (%spline-form own))))
    (loop for edge in edges
          append (unless (equal (entity-handle-id edge) (entity-handle-id entity))
                   (loop for curve in (%edge-curves host edge)
                         for other = (if flat (%flat-copy curve slope) curve)
                         for met = (cond ((and flat (%upright-line-p other) (eq :line (entity-handle-kind form)))
                                          ;; seen as a point: where they meet in space
                                          (%lines-meet-in-space form curve extended longer))
                                         ((and flat (null spline) (not (eq :spline (entity-handle-kind other)))
                                               (funcall '%leaning-curve-p curve))
                                          (funcall '%meetings-with-leaning host form curve option slope))
                                         (spline
                                          (flet ((at (u) (%spline-point spline u)))
                                            (loop for u in (%crossings host #'at (%spline-samples spline) other longer)
                                                  collect (%xy (at u)))))
                                         ((eq :spline (entity-handle-kind other))
                                          (let ((edge-form (%spline-form other)))
                                            (when edge-form
                                              (flet ((at (u) (%spline-point edge-form u)))
                                                (loop for u in (%crossings host #'at (%spline-samples edge-form) own extended)
                                                      collect (%xy (at u)))))))
                                         (t (%points-in-common host own other option)))
                         append (if (and slope (not (and (%upright-line-p other) (eq :line (entity-handle-kind form))))) (mapcar (lambda (point) (%out-of-slope form slope point)) met) met))))))

(defun %curves-that-cut (host entity edges)
  "The curves of EDGES when ENTITY is an MLINE, whose lines are cut one by one."
  (when (eq :mline (entity-handle-kind entity))
    (loop for edge in edges
          unless (equal (entity-handle-id edge) (entity-handle-id entity))
            append (mapcar #'%flat-copy (%edge-curves host edge)))))

;;; --- TRIM -------------------------------------------------------------------------------------------------

(defun %trim-at (host entity pick edges)
  "Take the part of ENTITY at PICK out, between the edges beside it: :NONE when no edge meets the entity,
else as %TAKE-OUT."
  (when (eq :hatch (entity-handle-kind entity))
    (return-from %trim-at (%trim-hatch-at host entity pick edges)))
  (let ((form (%cut-form host entity)) (*cutting-curves* (%curves-that-cut host entity edges)))
    (multiple-value-bind (low high closed) (%path-range form)
      (if (eq :none closed)
          :none
          (let* ((at (if pick (%place-of form pick) (cond ((and low high) (/ (+ low high) 2)) (t (or low 0)))))
                 (cuts (sort (remove-duplicates
                              (loop for point in (%meeting-points host entity edges nil)
                                    for place = (%place-of form point)
                                    when (or closed (and (or (null low) (< (+ low 1d-9) place))
                                                         (or (null high) (< place (- high 1d-9)))))
                                      collect place)
                              :test (lambda (a b) (< (abs (- a b)) 1d-9)))
                             #'<))
                 (before (find-if (lambda (place) (<= place at)) cuts :from-end t))
                 (after (find-if (lambda (place) (< at place)) cuts)))
            (cond ((null cuts) :none)
                  ;; the part with the start of a closed spline stays on AutoCAD
                  ((and (not (and before after)) (%closed-spline-p entity) (%spline-goes-over-start-p)) :none)
                  ((and closed (null (rest cuts)))
                   (cond ((not (eq :lwpolyline (entity-handle-kind form))) :none)
                         (t (%report-edit-option "TRIM of a closed polyline that meets the edges once" "nothing"
                                                 "it is open at its start, and cut")
                            (cond ((not (%command-bricscad-p)) :none)
                                  (before (%take-out host entity before high t))
                                  (t (%take-out host entity low after t))))))
                  (closed (%take-out host entity (or before (car (last cuts))) (or after (first cuts))))
                  (t (%take-out host entity (or before low) (or after high)))))))))

;;; --- EXTEND -----------------------------------------------------------------------------------------------

(defun %place-past (entity point at-end)
  "The place of POINT past the end of ENTITY, or before its start unless AT-END; NIL when it is not there."
  (let ((point (%in-plane-of entity point)) (kind (entity-handle-kind entity)))
    (multiple-value-bind (low high) (%path-range entity)
      (flet ((past (place) (when (if at-end (< (+ high 1d-9) place) (< place (- low 1d-9))) place)))
        (ecase kind
          ((:line :ray)
           (let ((a (%xy (%entity-group-value entity 10))) (b (%xy (%entity-group-value entity 11))))
             (past (%line-param a (if (eq :line kind) b (%v+ a b)) point))))
          ((:arc :ellipse)
           (let ((turn (%turn-at entity point)))
             (when (< (+ high 1d-9) turn (- (* 2 pi) 1d-9)) (if at-end turn (- turn (* 2 pi))))))
          (:lwpolyline
           (let* ((i (if at-end (1- high) 0)) (span (aref (%spans-of entity) i)))
             (destructuring-bind (from to bulge) (rest span)
               (unless (< (%distance-2d from to) 1d-12)
                 (let ((part (%span-part span point)))
                   ;; an arc goes round to what is before its start
                   (when (and (not (zerop bulge)) (not at-end)) (decf part (/ (* 2 pi) (abs (* 4 (atan bulge))))))
                   (when (< (%distance-2d point (%point-of-span span part)) 1d-6)
                     (past (+ i part)))))))))))))

(defun %nearer-end-p (entity at)
  "Whether the place AT is nearer to the end of ENTITY than to its start, along it."
  (if (eq :lwpolyline (entity-handle-kind entity))
      (let ((whole 0) (before 0))
        (loop for (nil from to bulge) across (%spans-of entity) for i from 0
              for length = (if (< (%distance-2d from to) 1d-12) 0 (%segment-length from to bulge))
              do (incf whole length) (incf before (* length (max 0 (min 1 (- at i))))))
        (<= (- whole before) before))
      (multiple-value-bind (low high) (%path-range entity) (<= (- high at) (- at low)))))

(defun %extend-to (host entity pick edges)
  "Make ENTITY longer at the end nearest to PICK, to the first of EDGES; :NONE when none is there."
  (let ((form (%cut-form host entity)) (*cutting-curves* (%curves-that-cut host entity edges)))
    (multiple-value-bind (low high closed) (%path-range form)
      (if (or closed (null low) (%no-ends-p entity))
          :none
          (let* ((at (if pick (%place-of form pick) (or high 0)))
                 (at-end (and high (or (null pick) (%nearer-end-p form at))))
                 (places (if (eq :spline (entity-handle-kind form))
                             (%spline-places-past host form at-end edges)
                             (loop for point in (%meeting-points host entity edges t)
                                   for place = (%place-past form point at-end)
                                   when place collect place))))
            (cond ((null places) :none)
                  ((and (eq :polyline (entity-handle-kind entity)) (logtest 4 (%group (entity-handle-data entity) 70 0)))
                   (%report-edit-option "EXTEND of a splined old polyline" "its frame gets a vertex on the edge" "nothing")
                   (if (%command-bricscad-p)
                       :none
                       (%extend-frame host entity edges at-end)))
                  (at-end (%put-part host entity entity low (reduce #'min places)) nil)
                  (t (%put-part host entity entity (reduce #'max places) high) nil)))))))

(defun %extend-frame (host entity edges at-end)
  "Give the frame of the splined POLYLINE ENTITY a vertex where its last side, longer, meets EDGES; its curve follows."
  (let* ((own (%own-vertices host entity)) (row (if at-end (reverse own) own)) (end (first row))
         (from (%3d (%entity-group-value (second row) 10))) (to (%3d (%entity-group-value end 10)))
         (side (%made-line entity from to))
         (places (loop for point in (%meeting-points host side edges t)
                       for place = (%place-past side point t)
                       when place collect place)))
    (if (null places)
        :none
        (let ((new (%drop-groups (%put-group (copy-tree (entity-handle-data end)) 10
                                             (mapcar #'%num (%v+ from (%v* (reduce #'min places) (%v- to from)))))
                                 -1 5)))
          (%set-polyline-run host entity (if at-end (append own (list new)) (cons new (mapcar #'entity-handle-data own))))
          (%become entity :polyline (%fitted-again host entity))
          nil))))

(defun %no-ends-p (entity)
  "Whether ENTITY has no ends to extend: a closed old polyline, spline or MLINE."
  (case (entity-handle-kind entity)
    (:mline (null (%mline-twin entity)))
    (:polyline (logtest 1 (%group (entity-handle-data entity) 70 0)))
    (:spline (let ((form (%spline-form entity))) (%spline-closed-p form)))))

(defun %spline-places-past (host entity at-end edges)
  "The nearest place past an end of the SPLINE ENTITY that is on one of EDGES, in a list."
  (let* ((form (%spline-form (%flat-copy entity))) (at (%spline-past-end form at-end)))
    (multiple-value-bind (from to) (%spline-ends form)
      (let ((curves (loop for edge in edges
                          unless (equal (entity-handle-id edge) (entity-handle-id entity))
                            append (mapcar #'%flat-copy (%edge-curves host edge))))
            (longer (eql 1 (%sysvar-value host "EDGEMODE" 0)))
            (end (if at-end to from)) (way (if at-end 1 -1)))
        ;; farther and farther
        (loop repeat 12
              for near = 0.0d0 then far for far = (- to from) then (* 2 far)
              for places = (loop with samples = (%samples (+ end (* way near)) (+ end (* way far)) 64)
                                 for curve in curves
                                 append (remove-if (lambda (u) (< (abs (- u end)) 1d-9))
                                                   (%crossings host at samples curve longer)))
              when places return (list (reduce (if at-end #'min #'max) places)))))))

;;; --- the two commands -------------------------------------------------------------------------------------

(defun %fence-points (host entity fence)
  "Where ENTITY meets the line FENCE."
  (let ((form (%flat-copy (%cut-form host entity))))
    (if (eq :spline (entity-handle-kind form))
        (let ((spline (%spline-form form)))
          (when spline
            (flet ((at (u) (%spline-point spline u)))
              (loop for u in (%crossings host #'at (%spline-samples spline) fence nil) collect (%xy (at u))))))
        (%points-in-common host form fence 0))))

(defun %hatch-pick (host entity points edges crossing)
  "Where the fence through POINTS takes the hatch ENTITY: on BricsCAD, when it stays in one of the parts that EDGES make
of it, there; on AutoCAD at the first corner of a CROSSING, and nowhere for a fence."
  (let* ((loops (mapcar #'%hatch-loop-spans (%hatch-loops (entity-handle-data entity)))))
    (flet ((in-p (point) (%inside-loops-p loops point))
           (line (from to) (make-entity-handle :kind :line :data (list (cons 0 "LINE") (cons 10 (%xyz from)) (cons 11 (%xyz to))))))
      (let ((inside (and (notany #'null loops)
                         (loop for (from to) on points while to
                                 thereis (loop for part from 0 to 64
                                               for point = (%v+ (%xy from) (%v* (/ part 64) (%v- (%xy to) (%xy from))))
                                               when (in-p point) return point)))))
        (when inside
          (%report-edit-option "a hatch in the Fence or the Crossing of TRIM"
                               "it is cut where a Crossing begins, and not by a Fence"
                               "it is cut when they stay in one part of it")
          (if (%command-bricscad-p)
              (unless (loop for edge in edges
                              thereis (and (not (eq edge entity))
                                           (loop for curve in (%edge-curves host edge)
                                                   thereis (loop for (from to) on points while to
                                                                   thereis (some #'in-p (%fence-points host curve (line from to)))))))
                inside)
              (let ((first (%xy (first points)))) (and crossing (in-p first) first))))))))

(defun %fence-picks (host points)
  "What a fence through POINTS meets, ((ENTITY . POINT) ...) along it."
  (let ((place (funcall '%screen-place host)))
    (if place
        (funcall '%fence-picks-on-screen host (mapcar place points) place)
        (%fence-picks-from-above host points))))

(defun %fence-picks-from-above (host points)
  (let ((picks '()))
    (loop for (from to) on points while to
          do (let* ((way (%v- (%xy to) (%xy from)))
                    (fence (make-entity-handle :kind :line
                                               :data (list (cons 0 "LINE") (cons 10 (append (%xy from) '(0.0d0)))
                                                           (cons 11 (append (%xy to) '(0.0d0))))))
                    (met (loop for entity in (%selectable-entities host)
                               append (loop for point in (%fence-points host entity fence)
                                            collect (cons entity point)))))
               (dolist (pick (sort (reverse met) #'<
                                   :key (lambda (pick) (%dot-product (%v- (cdr pick) (%xy from)) way))))
                 (push pick picks))))
    (nreverse picks)))

(defun %crossing-picks (host p1 p2)
  "What the rectangle of the screen with two corners meets, clockwise from the first."
  (let ((place (funcall '%screen-place host)))
    (destructuring-bind ((x1 y1) (x2 y2)) (mapcar (or place #'%xy) (list p1 p2))
      (let* ((a (list x1 y1)) (b (list x1 y2)) (c (list x2 y2)) (d (list x2 y1))
             (points (if (plusp (* (- x2 x1) (- y2 y1))) (list a b c d a) (list a d c b a))))
        (cond ((null place) (%fence-picks-from-above host points))
              ((and (< (min (abs (- x2 x1)) (abs (- y2 y1))) 1d-9)
                    (progn (%report-edit-option "a crossing window of TRIM or EXTEND that is seen as a line" "it takes nothing"
                                                "it takes what it meets")
                           (not (%command-bricscad-p))))
               '())
              (t (funcall '%fence-picks-on-screen host points place)))))))

(defun %trim-setting (host tokens variable names)
  "Set VARIABLE by the option that comes next in TOKENS, one of NAMES, ((VALUE SPELLING...) ...)."
  (loop for (value . spellings) in names
        when (apply #'%command-option-p (first tokens) spellings)
          do (host-setvar host variable value) (return (rest tokens))
        finally (return (if (equal "" (first tokens)) (rest tokens) tokens))))

(defun %trim-or-extend (host tokens operation trims)
  "TRIM and EXTEND: the edges until RETURN, or none for every entity, which AutoCAD does not ask for when
TRIMEXTENDMODE is 1; then picks until RETURN, with the options cuTting edges or Boundary edges, Fence, Crossing, mOde, Project,
Edge, eRase and Undo."
  (let ((edges :all) (steps '()) (edited nil) (start *command-last-point*))
    (labels ((take-edges ()
               (multiple-value-bind (selected rest) (%command-selection host tokens)
                 ;; AutoCAD keeps the edges as they were, BricsCAD as they are
                 (setf tokens rest
                       edges (cond ((null selected) :all)
                                   ((%command-bricscad-p) selected)
                                   (t (loop for edge in selected
                                            append (mapcar #'%copy-as-edge (%edge-curves host edge))))))))
             ;; BricsCAD asks a program for the edges whatever the mode is
             (quick-p () (and (eql 1 (%sysvar-value host "TRIMEXTENDMODE" 1)) (not (%command-bricscad-p))))
             (edges-now ()
               (if (eq :all edges) (%selectable-entities host) (remove-if #'entity-handle-deleted-p edges)))
             (note-edge (entity)
               (when (and (listp edges) (find (entity-handle-id entity) edges :key #'entity-handle-id :test #'equal))
                 (setf edited t)
                 (when (%command-bricscad-p) (setf edges (remove entity edges)))))
             (erase (entity)
               (note-edge entity)
               (%erase-entity-and-run host entity)
               (push (lambda () (bring-back entity)) steps))
             (bring-back (entity)
               (dolist (part (cons entity (mapcar (lambda (handle) (cador-find-entity-by-handle host handle))
                                                  (%entity-subentity-handles host entity))))
                 (when part (setf (entity-handle-deleted-p part) nil)))
               (%set-entity-erased entity nil))
             (change (entity pick)
               (when edited
                 (%report-edit-option "TRIM or EXTEND by an edge the command has changed or erased"
                                      "it stays an edge as it was" "it is no edge any more"))
               (let* ((kind (entity-handle-kind entity)) (data (copy-tree (entity-handle-data entity)))
                      (run (and (eq :polyline kind)
                                (mapcar (lambda (vertex) (copy-tree (entity-handle-data vertex)))
                                        (%polyline-vertices host entity))))
                      (second (funcall '%cut-in-its-plane host operation entity pick (edges-now))))
                 (cond ((and trims (eq :all edges) (quick-p) (member second '(:none :all)))
                        (erase entity)
                        t)
                       ((not (keywordp second))
                        (note-edge entity)
                        (push (lambda ()
                                (when second (%erase-entity-and-run host second))
                                (when run (%set-polyline-run host entity run))
                                (%become entity kind data))
                              steps)
                        t))))
             (change-all (picks &optional once)
               ;; a crossing window changes each object ONCE: where it is met first and the change is possible
               (let ((done '()))
                 (loop for (entity . point) in picks
                       unless (or (entity-handle-deleted-p entity) (member entity done)
                                  (eq :none (nth-value 2 (%path-range (%cut-form host entity)))))
                         do (when (and (change entity point) once) (push entity done)))))
             (change-hatches (points crossing)
               (when (and trims (rest points))
                 (loop for entity in (%selectable-entities host)
                       for pick = (and (eq :hatch (entity-handle-kind entity))
                                       (%hatch-pick host entity points (edges-now) crossing))
                       when pick do (change entity pick)))))
      (unless (quick-p) (take-edges))
      (loop
        (let ((token (first tokens)))
          (cond
            ((or (null tokens) (%note-input-end token)) (return))
            ((equal token "") (pop tokens) (return))
            ((or (%command-option-p token "t" "cutting" "cutting edges")
                 (and (not trims) (%command-option-p token "b" "boundary" "boundary edges")))
             (pop tokens) (take-edges))
            ((%command-option-p token "o" "mode")
             (setf tokens (%trim-setting host (rest tokens) "TRIMEXTENDMODE" '((1 "q" "quick") (0 "s" "standard")))))
            ((%command-option-p token "p" "project")
             (setf tokens (%trim-setting host (rest tokens) "PROJMODE" '((0 "n" "none") (1 "u" "ucs") (2 "v" "view")))))
            ((%command-option-p token "e" "edge")
             (setf tokens (%trim-setting host (rest tokens) "EDGEMODE" '((1 "e" "extend") (0 "n" "no" "no extend")))))
            ((%command-option-p token "u" "undo") (pop tokens) (when steps (funcall (pop steps))))
            ((and trims (%command-option-p token "r" "erase"))
             (multiple-value-bind (selected rest) (%command-selection host (rest tokens))
               (setf tokens rest)
               (mapc #'erase selected)))
            ((%command-option-p token "f" "fence")
             (pop tokens)
             (let ((points (loop while (%command-token-point (first tokens)) collect (%command-token-point (pop tokens)))))
               (when (equal "" (first tokens)) (pop tokens))
               (change-all (%fence-picks host points))
               (change-hatches points nil)))
            ((and (%command-option-p token "c" "crossing") (%command-token-point (second tokens))
                  (%command-token-point (third tokens)))
             (pop tokens)
             (let* ((p1 (%command-token-point (pop tokens))) (p2 (%command-token-point (pop tokens))))
               (setf start p1)
               (change-all (%crossing-picks host p1 p2) t)
               (destructuring-bind ((x1 y1) (x2 y2)) (list (%xy p1) (%xy p2))
                 (change-hatches (list p1 (list x1 y2) p2 (list x2 y1) p1) t))))
            (t (multiple-value-bind (entity pick rest) (%take-pick host tokens)
                 (unless (or entity pick) (return))
                 (setf tokens rest)
                 (when entity (change entity pick)))))))
      (unless (%command-bricscad-p) (setf *command-last-point* start))
      tokens)))

(defun %cmd-trim (host tokens)
  (funcall '%call-in-its-plane host "TRIM" tokens (lambda (host tokens) (%trim-or-extend host tokens #'%trim-at t))))
(defun %cmd-extend (host tokens)
  (funcall '%call-in-its-plane host "EXTEND" tokens (lambda (host tokens) (%trim-or-extend host tokens #'%extend-to nil))))

;;; --- BREAK ------------------------------------------------------------------------------------------------

(defun %cmd-break (host tokens) (funcall '%call-in-its-plane host "BREAK" tokens '%break-object))

(defun %break-object (host tokens)
  "BREAK: an object, at the first point, which the option First gives apart; then the second point."
  (multiple-value-bind (entity first rest) (%take-pick host tokens)
    (let ((tokens (if entity rest tokens)))
      ;; what cannot be broken is asked again; an MLINE ends the command on BricsCAD
      (when (and entity (or (eq :mline (entity-handle-kind entity))
                            (eq :none (nth-value 2 (%path-range (%cut-form host entity))))))
        (when (eq :mline (entity-handle-kind entity))
          (%report-edit-option "BREAK of an MLINE" "another object is asked for" "the command ends")
          (when (%command-bricscad-p) (return-from %break-object tokens)))
        (%note-refused-input "BREAK of ~A" (%entity-type entity))
        (return-from %break-object (%cmd-break-again host tokens)))
      (when entity
        (flet ((take-point () (let ((point (%command-token-point (first tokens)))) (when point (pop tokens) (funcall '%place-as-seen host entity point)))))
          (cond ((%command-option-p (first tokens) "f" "first") (pop tokens) (setf first (take-point)))
                ;; an entity given without a point asks for the first one
                ((null first) (setf first (take-point))))
          (let* ((second (and first (take-point))) (form (%cut-form host entity)) (closed (nth-value 2 (%path-range form))))
            (when (and second (not (eq :none closed))
                       (not (and (eq :circle (entity-handle-kind entity)) (funcall '%seen-from-its-edge-p host entity)
                                 (progn (%report-edit-option "BREAK of a circle that the view shows as a line" "nothing" "the circle is broken")
                                        (not (%command-bricscad-p))))))
              (let ((from (%place-of form first)) (to (%place-of form second)))
                (when (and closed (eq :ellipse (entity-handle-kind entity)) (< 0 to from))
                  (%report-edit-option "BREAK of an ellipse over its start" "the part that is not over it goes"
                                       "what is counter-clockwise from the first point to the second goes"))
                (when (and (< to from)
                           (not (and closed (or (eq :circle (entity-handle-kind entity))
                                                (and (eq :ellipse (entity-handle-kind entity))
                                                     (or (%command-bricscad-p) (= 0 to)))))))
                  (rotatef from to))
                ;; one point opens a closed polyline, and leaves a circle and an ellipse
                (let ((opened (and closed (= from to))))
                  (when (and (%closed-spline-p entity) (%spline-goes-over-start-p))
                    ;; its start as the second point is its end
                    (multiple-value-bind (low high) (%path-range form)
                      (when (and (= from low) (< from to)) (setf from to to high)))
                    (setf opened (= from to)))
                  (unless (and opened (not (eq :lwpolyline (entity-handle-kind form))))
                    (let ((flags (if (or (not (eq :spline (entity-handle-kind entity))) (%command-bricscad-p))
                                     0
                                     (%fitted-spline-flags entity)))
                          (second (%take-out host entity from to opened)))
                      (when (eq :all second) (%erase-entity-and-run host entity))
                      (unless (zerop flags)
                        (dolist (part (list entity second))
                          (when (entity-handle-p part)
                            (let ((data (entity-handle-data part)))
                              (%become part :spline (%put-group (copy-alist data) 70 (logior flags (%group data 70))))))))))))))))
      tokens)))

(defun %cmd-break-again (host tokens)
  "BREAK after an object it refused: what is no object is passed."
  (loop
    (cond ((or (null tokens) (%note-input-end (first tokens))) (return tokens))
          ((equal "" (first tokens)) (return (rest tokens)))
          ((%take-pick host tokens) (return (%break-object host tokens)))
          (t (pop tokens)))))

(define-cador-command "TRIM"   '%cmd-trim)
(define-cador-command "EXTEND" '%cmd-extend)
(define-cador-command "BREAK"  '%cmd-break)
