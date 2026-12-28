;;;; dimension-associations.lisp -- the dimensions and leaders that follow the objects they measure, DIMREASSOCIATE and
;;;; DIMDISASSOCIATE. Measured in AutoCAD 2022, BricsCAD V25 and V27: probes/sunset/probe-dimension-associations.lsp, -2 to -5 and -file.
;;;;
;;;; While DIMASSOC is 2, a point given with an object snap, or an object that is picked, ties a dimension; coordinates alone
;;;; do not. The entry ACAD_DIMASSOC of the extension dictionary of the dimension, a DIMASSOC, has a reference for each of
;;;; its points: the kind of snap, the object, inside which inserts, which segment of a polyline, and the parameter. The
;;;; objects have the DIMASSOC among their reactors. At the end of each command the dimensions follow the objects that it
;;;; changed. One that is moved without its objects is free afterwards, as is one whose objects are all erased.
;;;;
;;;; Not followed: the numbers with which BricsCAD V25 refers to a segment of a polyline, and the empty DIMASSOC that it
;;;; gives a copy; the text of a radius that AutoCAD draws beside its line first and over it later.
;;;; SPEC-UNCERTAIN: DIMASSOC 0 makes a whole dimension here; no product made anything of it in the probe.

(in-package #:clautolisp.cador)

(defstruct tie
  "What a point of a dimension is on. SNAP: 1 the end, 2 the middle, 3 the center, 4 a point, 5 a quadrant, 6 a crossing, 7 an
insertion point, 8 at a right angle, 9 touching, 10 somewhere on it, 13 the start. PATH: the handles of the inserts around
the object, the outermost first, and its own. INDEX: which segment, from 1, or 0. OTHER: the path of the object that it
crosses. BASE: the tie of the other point, from which 8 and 9 are found."
  snap path (index 0) (param 0.0d0) (place nil) (other nil) (base nil))

(defparameter *dimension-slots*
  '(("AcDbAlignedDimension" 13 14) ("AcDbRotatedDimension" 13 14) ("AcDb2LineAngularDimension" 13 14 15 10)
    ("AcDb3PointAngularDimension" 13 14 15) ("AcDbArcDimension" 13 14 15) ("AcDbOrdinateDimension" nil 13)
    ("AcDbRadialDimension" nil 10) ("AcDbDiametricDimension" nil 10) ("AcDbRadialDimensionLarge" nil 10) ("AcDbLeader" 10))
  "Class -> the groups that have the points of the references 1, 2, 4 and 8.")

;;; --- The objects ----------------------------------------------------------------------------------------------------

(defun %tie-entities (host path)
  "The entities of PATH, or NIL when one is not there any more."
  (let ((entities (loop for handle in path collect (safe-find-entity (cador-active-drawing host) handle))))
    (and entities (notany #'null entities) (notany #'entity-handle-deleted-p entities) entities)))

(defun %through-inserts (host inserts point &optional inverse)
  "POINT of what the last of INSERTS shows, in the world; or with INVERSE the other way."
  (dolist (insert (if inverse inserts (reverse inserts)) point)
    (let ((motion (%insert-motion host (entity-handle-data insert))))
      (setf point (%move-point (if inverse (%inverse-motion motion) motion) point)))))

(defun %segmented-p (entity) (and (member (entity-handle-kind entity) '(:lwpolyline :polyline)) t))

(defun %segment-round (host entity index)
  "(CENTER RADIUS START SWEEP) of the circle, the arc or the arc INDEX, from 1, of the polyline ENTITY, in its own plane; NIL
for what is straight."
  (let ((data (entity-handle-data entity)) (circle (* 2 pi)))
    (case (entity-handle-kind entity)
      (:circle (list (%3d (%group data 10)) (%num (%group data 40)) 0.0d0 circle))
      (:arc (let ((start (%num (%group data 50))) (stop (%num (%group data 51))))
              (list (%3d (%group data 10)) (%num (%group data 40)) start (mod (- stop start) circle))))
      ((:lwpolyline :polyline)
       (let* ((parts (%polyline-parts host entity)) (from (and (plusp index) (nth (1- index) parts)))
              (to (or (nth index parts) (and (logtest 1 (%group data 70 0)) (first parts))))
              (bulge (if from (%num (%group from 42 0)) 0)))
         (unless (or (null from) (null to) (zerop bulge))
           (let* ((p (%xy (%group from 10))) (q (%xy (%group to 10)))
                  (arc (if (plusp bulge) (%bulge-arc-edge p q bulge) (%bulge-arc-edge q p (- bulge))))
                  (center (%xy (%group arc 10))))
             (list (%spatial center (%num (or (%group data 38) (third (%group from 10)) 0))) (%num (%group arc 40))
                   (%angle-of (%v- p center)) (* 4 (atan bulge))))))))))

(defun %own-place->world (entity point)
  "POINT, in the plane of the circle, the arc or the polyline ENTITY, in the world."
  (%plane->world (%plane-axes (%vunit (%3d (%group (entity-handle-data entity) 210 '(0 0 1))))) (%3d point)))

(defun %segment-params (host entity index)
  "(values START MIDDLE END), the parameters of the segment INDEX of ENTITY."
  (let ((round (and (not (eq :circle (entity-handle-kind entity))) (%segment-round host entity index)))
        (data (entity-handle-data entity)))
    (flet ((all (start sweep) (values start (+ start (/ sweep 2)) (+ start sweep))))
      (cond (round (all (third round) (fourth round)))
            ((eq :ellipse (entity-handle-kind entity))
             (all (%num (%group data 41 0)) (- (%num (%group data 42 (* 2 pi))) (%num (%group data 41 0)))))
            (t (all 0.0d0 1.0d0))))))

(defun %ellipse-axes (data)
  "(values CENTER MAJOR MINOR) of the ellipse DATA."
  (let ((major (%3d (%group data 11))))
    (values (%3d (%group data 10)) major
            (%v* (%num (%group data 40)) (%cross-product (%vunit (%3d (%group data 210 '(0 0 1)))) major)))))

(defun %point-at-tie-param (host entity index param)
  (let ((round (%segment-round host entity index)) (data (entity-handle-data entity)))
    (cond (round (%own-place->world entity (%spatial (%along (%xy (first round)) (second round) (%direction param))
                                                     (third (first round)))))
          ((eq :ellipse (entity-handle-kind entity))
           (multiple-value-bind (center major minor) (%ellipse-axes data)
             (%v+ center (%v+ (%v* (cos param) major) (%v* (sin param) minor)))))
          ((or (%segmented-p entity) (eq :line (entity-handle-kind entity)))
           (let ((piece (nth (max 0 (1- index)) (%snap-pieces host entity))))
             (and piece (%v+ (first piece) (%v* param (%v- (third piece) (first piece)))))))
          (t (let ((curve (ignore-errors (%snap-curve host entity))))
               (and curve (%3d (clautolisp.autolisp-host:curve-point-at-param curve param))))))))

(defun %param-at-point (host entity index point)
  "The parameter of POINT, in the world, on the segment INDEX of ENTITY."
  (let ((round (%segment-round host entity index)) (data (entity-handle-data entity)))
    (cond (round
           (let* ((place (%world->plane (%plane-axes (%vunit (%3d (%group data 210 '(0 0 1))))) (%3d point)))
                  (angle (%angle-of (%v- (%xy place) (%xy (first round))))) (start (third round)))
             (if (or (eq :circle (entity-handle-kind entity)) (>= angle (- start 1d-9))) angle (+ angle (* 2 pi)))))
          ((eq :ellipse (entity-handle-kind entity))
           (multiple-value-bind (center major minor) (%ellipse-axes data)
             (let ((away (%v- (%3d point) center)))
               (mod (atan (/ (%dot-product away minor) (%dot-product minor minor))
                          (/ (%dot-product away major) (%dot-product major major)))
                    (* 2 pi)))))
          ((or (%segmented-p entity) (eq :line (entity-handle-kind entity)))
           (let* ((piece (nth (max 0 (1- index)) (%snap-pieces host entity))) (way (%v- (third piece) (first piece)))
                  (size (%dot-product way way)))
             (if (plusp size) (/ (%dot-product way (%v- (%3d point) (first piece))) size) 0.0d0)))
          (t (let ((curve (ignore-errors (%snap-curve host entity))))
               (or (and curve (ignore-errors (clautolisp.autolisp-host:curve-param-at-point curve (%3d point)))) 0.0d0))))))

(defun %nearest-segment (host entity point)
  "The number, from 1, of the segment of the polyline ENTITY that is nearest to POINT; 0 for something else."
  (if (%segmented-p entity)
      (let ((pieces (%snap-pieces host entity)))
        (1+ (or (position (%nearest-piece point pieces) pieces :test #'eq) 0)))
      0))

;;; --- What a tie says --------------------------------------------------------------------------------------------------

(defun %tied-place (host tie near)
  "Where the TIE is now, in the world: NEAR was its place, which tells one crossing from another. NIL when its object is
gone or has no such point."
  (let ((entities (%tie-entities host (tie-path tie))))
    (when entities
      (let* ((entity (car (last entities))) (inserts (butlast entities)) (index (tie-index tie))
             (inner (and near (%through-inserts host inserts near t))))
        (flet ((out (point) (and point (%through-inserts host inserts (%3d point))))
               (piece () (nth (max 0 (1- index)) (%snap-pieces host entity)))
               (from-base ()
                 (let ((base (and (tie-base tie) (%tied-place host (tie-base tie) nil))))
                   (and base (%through-inserts host inserts base t)))))
          (ignore-errors
           (case (tie-snap tie)
             (13 (out (first (piece))))
             (1 (out (third (piece))))
             (2 (out (second (piece))))
             (3 (out (if (eq :ellipse (entity-handle-kind entity))
                         (%group (entity-handle-data entity) 10)
                         (let ((round (%segment-round host entity index))) (and round (%own-place->world entity (first round)))))))
             (4 (out (%group (entity-handle-data entity) 10)))
             ((5 10) (out (%point-at-tie-param host entity index (tie-param tie))))
             (7 (out (first (%snap-points host entity :ins inner nil))))
             ((8 9) (let ((from (from-base)))
                      (and from (out (%perpendicular-point host entity from (or inner from) (eql 9 (tie-snap tie)))))))
             (6 (let* ((others (%tie-entities host (tie-other tie))) (other (car (last others))))
                  ;; of two objects in the drawing itself
                  (and other near (null inserts) (null (rest others))
                       (%nearest-of near (%snap-crossings host entity other)))))))))))) 

(defun %tie-handles (tie)
  "The handles of the objects of the drawing that TIE names."
  (and tie (remove-duplicates (remove nil (list (first (tie-path tie)) (first (tie-other tie)))) :test #'equalp)))

;;; --- Making a tie ------------------------------------------------------------------------------------------------------

(defun %snap-path (host entity point)
  "The path of ENTITY, or of what the insert that has its name shows at POINT; NIL for the line of an MLINE."
  (let ((there (safe-find-entity (cador-active-drawing host) (entity-handle-id entity))))
    (cond ((null there) nil)
          ((eq there entity) (list (entity-handle-id entity)))
          ((eq :insert (entity-handle-kind there))
           (multiple-value-bind (distance part containers) (%nested-part host there (%3d point))
             (declare (ignore distance))
             (and part (not (member (entity-handle-kind part) '(:vertex :attrib)))
                  (append (mapcar #'entity-handle-id (reverse containers)) (list (entity-handle-id part)))))))))

(defun %end-of-piece (host entity point)
  "(values SNAP INDEX) of the end of ENTITY at POINT. Of the two segments of a polyline there, AutoCAD takes the one that
ends, BricsCAD the one that starts."
  (let ((found (loop for (start nil end) in (%snap-pieces host entity)
                     for index from 1
                     for near = (lambda (place) (< (%vlen (%v- place point)) (* 1d-7 (+ 1 (%vlen point)))))
                     when (funcall near start) collect (list 13 index)
                     when (funcall near end) collect (list 1 index))))
    (destructuring-bind (&optional snap (index 0))
        (or (and (%segmented-p entity) (find (if (%bricscad-p) 13 1) found :key #'first)) (first found))
      (values snap (if (%segmented-p entity) index 0)))))

(defun %tie-place (given)
  "The group 10 of a reference to the point GIVEN, or to an object that was picked."
  (and given (%bricscad-p) (<= 27 (or (%current-dialect-version) 27)) given))

(defun %center-param (host entity index)
  (if (or (%bricscad-p) (member (entity-handle-kind entity) '(:circle :ellipse)))
      0.0d0
      (values (%segment-params host entity index))))

(defun %tie-of-snap (host snapped)
  "The tie of a point of *SNAPPED-POINTS*, or NIL; an edge of a solid or a region ties nothing here."
  (destructuring-bind (point mode entity other from) snapped
    (when (%with-sides-p entity) (return-from %tie-of-snap nil))
    (let* ((path (%snap-path host entity point)) (entities (%tie-entities host path)) (entity (car (last entities))))
      (when entities
        (let* ((inner (%through-inserts host (butlast entities) (%3d point) t)) (index (%nearest-segment host entity inner)))
          (flet ((new (snap &key (index index) (param 0.0d0) other base)
                   (make-tie :snap snap :path path :index index :param param :place (%tie-place point) :other other :base base))
                 (param () (%param-at-point host entity index inner))
                 (base () (let ((at (and from (%snapped-there from)))) (and at (not (eq at snapped)) (%tie-of-snap host at)))))
            (case mode
              (:end (multiple-value-bind (snap index) (%end-of-piece host entity inner)
                      (when snap
                        (multiple-value-bind (start middle end) (%segment-params host entity index)
                          (declare (ignore middle))
                          (new snap :index index :param (if (eql snap 13) start end))))))
              (:mid (new 2 :param (nth-value 1 (%segment-params host entity index))))
              (:cen (let ((index (if (%segmented-p entity) (%arc-index-with-center host entity inner) 0)))
                      (and index (new 3 :index index :param (%center-param host entity index)))))
              (:nod (new 4 :index 0))
              (:ins (new 7 :index 0))
              (:qua (new 5 :param (param)))
              (:nea (new 10 :param (param)))
              (:int (let ((others (and other (%snap-path host other point)))) (and others (new 6 :param (param) :other others))))
              (:per (let ((base (base))) (and base (new 8 :param (param) :base base))))
              (:tan (let ((base (base)))
                      (when base
                        (%report-edit-option "a point of a dimension given with the snap Tangent"
                                             "ties the dimension to the object there" "leaves that point free"))
                      (and base (not (%bricscad-p)) (new 9 :param (param) :base base)))))))))))

(defun %arc-index-with-center (host entity center)
  "The number of the arc of the polyline ENTITY whose center is CENTER, in the world."
  (loop for index from 1 to (length (%snap-pieces host entity))
        for round = (%segment-round host entity index)
        when (and round (< (%vlen (%v- (%own-place->world entity (first round)) center)) (* 1d-7 (+ 1 (%vlen center)))))
          return index))

(defun %snapped-there (point)
  "The element of *SNAPPED-POINTS* at POINT, in the world."
  (find-if (lambda (snapped) (< (%vlen (%v- (first snapped) (%3d point))) (* 1d-9 (+ 1 (%vlen (%3d point)))))) *snapped-points*))

(defun %point-tie (host point)
  "The tie of POINT, of the UCS, when an object snap gave it."
  (let ((snapped (and (consp point) (%snapped-there (%out-of-ucs point))))) (and snapped (%tie-of-snap host snapped))))

(defun %object-tie (host entity index snap &key angular)
  "The tie of the segment INDEX of ENTITY, an object that is picked. ANGULAR: of an angle or a length of arc,
where BricsCAD writes no parameter, and AutoCAD one for the center, too."
  (multiple-value-bind (start middle end) (%segment-params host entity index)
    (declare (ignore middle))
    (make-tie :snap snap :path (list (entity-handle-id entity)) :index index
              :param (cond ((eql snap 3) (if angular (%center-param host entity index) 0.0d0))
                           ((and angular (%bricscad-p)) 0.0d0)
                           ((eql snap 13) start)
                           (t end)))))

(defun %circle-tie (entity angle &optional (snap 5))
  (make-tie :snap snap :path (list (entity-handle-id entity)) :param angle))

(defun %circle-angle-ties (host entity picked point)
  "The ties of the angle in the circle ENTITY from PICKED, where it was picked, to POINT."
  (let ((snap (if (%bricscad-p) 5 10)) (tie (%point-tie host point)))
    (flet ((angle (point) (%param-at-point host entity 0 (%out-of-ucs point))))
      (list (%circle-tie entity (angle picked) snap)
            (and tie (if (%bricscad-p) tie (%circle-tie entity (angle point) snap)))
            (%object-tie host entity 0 3 :angular t)))))

(defun %ends-ties (host entity index &key angular)
  (list (%object-tie host entity index 13 :angular angular) (%object-tie host entity index 1 :angular angular)))

;;; --- The object DIMASSOC -------------------------------------------------------------------------------------------------

(defun %tie-groups (tie)
  "The reference of TIE."
  (let ((place (cond ((tie-place tie))
                     ((and (not (%bricscad-p)) (member (tie-snap tie) '(1 13))) '(0.0d0 0.0d0 2.0d50))
                     (t '(0.0d0 0.0d0 0.0d0)))))
    (append (list (cons 1 "AcDbOsnapPointRef") (cons 72 (tie-snap tie)))
            (loop for handle in (tie-path tie) collect (cons 331 handle))
            (list (cons 73 2) (cons 91 (tie-index tie)) (cons 40 (%num (tie-param tie))) (cons 10 (copy-list place)))
            (when (tie-other tie)
              (append (loop for handle in (tie-other tie) collect (cons 332 handle)) (list (cons 74 2) (cons 92 0))))
            (list (cons 75 (if (tie-base tie) 1 0)))
            (and (tie-base tie) (%tie-groups (tie-base tie))))))

(defun %read-tie (groups)
  "(values TIE REST) of the reference with which GROUPS begin."
  (pop groups)
  (let ((tie (make-tie)) (path '()) (other '()))
    (loop while groups
          do (destructuring-bind (code . value) (first groups)
               (when (eql code 1) (return))
               (pop groups)
               (case code
                 (72 (setf (tie-snap tie) value))
                 (331 (push (princ-to-string value) path))
                 (332 (push (princ-to-string value) other))
                 (91 (setf (tie-index tie) value))
                 (40 (setf (tie-param tie) (%num value)))
                 (10 (unless (or (equal '(0.0d0 0.0d0 0.0d0) (%3d value)) (< 1d40 (abs (%num (third value)))))
                       (setf (tie-place tie) (%3d value))))
                 (75 (when (and (eql 1 value) groups)
                       (multiple-value-bind (base rest) (%read-tie groups) (setf (tie-base tie) base groups rest)))
                  (return)))))
    (setf (tie-path tie) (nreverse path) (tie-other tie) (nreverse other))
    (values tie groups)))

(defun %association-in (host data)
  "The handle of the DIMASSOC of the dimension or leader DATA, or NIL."
  (let* ((dictionary (%data-extension-dictionary host data))
         (handle (and dictionary (%live-handle-p host dictionary) (%dictionary-entry host dictionary "ACAD_DIMASSOC"))))
    (and handle (%live-handle-p host handle) handle)))

(defun %read-ties (host association)
  "(values TIES DIMENSION) of the object ASSOCIATION, a handle: the four ties, NIL for what is free, and the handle."
  (let* ((own (rest (member '(100 . "AcDbDimAssoc") (entity-handle-data (%object-of host association)) :test #'equal)))
         (bits (%group own 90 0)) (references (member 1 own :key #'car)))
    (values (loop for bit in '(1 2 4 8)
                  collect (and (logtest bit bits) references
                               (multiple-value-bind (tie rest) (%read-tie references) (setf references rest) tie)))
            (princ-to-string (%group own 330)))))

(defun %forget-ties (host association ties)
  "Take ASSOCIATION from the reactors of the objects of TIES."
  (dolist (handle (remove-duplicates (mapcan #'%tie-handles (copy-list ties)) :test #'equalp))
    (let ((source (%source-entity host handle)))
      (when source (setf (entity-handle-data source) (%without-only-reactor source association))))))

(defun %free-dimension (host entity)
  "ENTITY follows nothing any more."
  (let ((association (%association-in host (entity-handle-data entity))))
    (when association
      (%forget-ties host association (%read-ties host association))
      (setf (entity-handle-data entity) (%without-only-reactor entity association))
      (let ((dictionary (%data-extension-dictionary host (entity-handle-data entity))))
        (%erase-dictionary-object host association)
        (unless (%dictionary-entries host dictionary) (%erase-dictionary-object host dictionary))))))

(defun %tie-dimension (host entity ties)
  "Make ENTITY follow the objects of TIES, in the order of *DIMENSION-SLOTS*."
  (%free-dimension host entity)
  (when (some #'identity ties)
    (let* ((dictionary (%ensure-entity-dictionary host entity))
           (association (%new-object
                         host
                         (append (list (cons 0 "DIMASSOC") (cons 102 "{ACAD_REACTORS") (cons 330 dictionary) (cons 102 "}")
                                       (cons 330 dictionary) (cons 100 "AcDbDimAssoc") (cons 330 (entity-handle-id entity))
                                       (cons 90 (loop for tie in ties for bit in '(1 2 4 8) when tie sum bit))
                                       (cons 70 0) (cons 71 (if (%bricscad-p) 1 0)))
                                 (loop for tie in ties when tie append (%tie-groups tie))))))
      (clautolisp.drawing:dictionary-add-entry (cador-active-drawing host) dictionary "ACAD_DIMASSOC" association)
      (%add-reactor entity association)
      (%note-tied host association ties)
      association)))

(defun %note-tied (host association ties)
  "The objects of TIES have ASSOCIATION among their reactors."
  (dolist (handle (mapcan #'%tie-handles (copy-list ties)))
    (let ((source (%source-entity host handle))) (when source (%add-reactor source association)))))

(defun %tie-new-dimension (host entity ties)
  "A command made ENTITY, on what TIES say."
  (when (and entity (some #'identity ties) (eql 2 (%sysvar-value host "DIMASSOC" 2))) (%tie-dimension host entity ties))
  entity)

;;; --- Following -------------------------------------------------------------------------------------------------------------

(defun %followed-line (data class from to)
  "(values LINE TEXT) of the linear dimension DATA of CLASS between the new points FROM and TO: its line stays as far from the
nearer of them, or from the first when there is nothing to measure between them, its text as far along the way and beside the line."
  (flet ((at (code) (%xy (%3d (%group data code))))
         (way (a b) (if (equal class "AcDbRotatedDimension")
                        (%direction (%num (%group data 50 0)))
                        (let ((way (%v- (%xy b) (%xy a)))) (if (< (%vlen way) 1d-12) (list 1.0d0 0.0d0) (%vunit way))))))
    (let* ((old (way (at 13) (at 14))) (new (way from to)) (n (%left-of old)) (m (%left-of new))
           (line (%dot-product (at 10) n)) (a (%dot-product (at 13) n)) (b (%dot-product (at 14) n))
           (c (%dot-product (%xy from) m)) (d (%dot-product (%xy to) m))
           (there (cond ((< (abs (%dot-product (%v- (%xy to) (%xy from)) new)) 1d-9) (+ c (- line a)))
                        ((>= line (max a b)) (+ (max c d) (- line (max a b))))
                        ((<= line (min a b)) (+ (min c d) (- line (min a b))))
                        ((<= (abs (- line a)) (abs (- line b))) (+ c (- line a)))
                        (t (+ d (- line b)))))
           (place (%along (%xy to) (- there d) m))
           (start (%dot-product (at 13) old)) (length (- (%dot-product (at 14) old) start))
           (part (if (< (abs length) 1d-9) 0.5d0 (/ (- (%dot-product (at 11) old) start) length)))
           (first (%dot-product (%xy from) new)) (along (+ first (* part (- (%dot-product (%xy to) new) first)))))
      (values (%spatial place (third to))
              (%spatial (%v+ (%v* along new) (%v* (+ there (- (%dot-product (at 11) n) line)) m)) (third (%3d (%group data 11))))))))

(defun %turned-with (place center u v new-center new-u new-v)
  "PLACE, that is in some direction from CENTER between U and V, as far from NEW-CENTER between NEW-U and NEW-V."
  (let* ((way (%v- (%xy place) (%xy center))) (cross (- (* (first u) (second v)) (* (second u) (first v)))))
    (%along (%xy new-center) (%vlen way)
            (%vunit (if (< (abs cross) 1d-6)
                        (%v+ (%v+ new-u new-v) (%v* 1d-6 (%left-of new-u)))
                        (%v+ (%v* (/ (- (* (first way) (second v)) (* (second way) (first v))) cross) new-u)
                             (%v* (/ (- (* (first u) (second way)) (* (second u) (first way))) cross) new-v)))))))

(defun %followed-round (host data class round reassociated)
  "The radius, the diameter or the jogged radius DATA, now of the circle ROUND, (CENTER RADIUS). The text goes with the
circle on BricsCAD; on AutoCAD it keeps its place but goes out of the way."
  (flet ((at (code) (%xy (%3d (%group data code)))))
    (destructuring-bind (center radius) round
      (let* ((z (third center)) (middle (%xy center)) (diameter (equal class "AcDbDiametricDimension"))
             (jogged (equal class "AcDbRadialDimensionLarge")) (chord (at 15))
             (old (if diameter (%v* 0.5d0 (%v+ (at 10) chord)) (at 10)))
             (old-radius (%vlen (%v- chord old))) (out (if (< old-radius 1d-12) '(1.0d0 0.0d0) (%vunit (%v- chord old))))
             (away (%v- (at 11) old)) (far (%vlen away)) (moved (%v- middle old))
             (text (cond ((%bricscad-p) (%v+ middle (%v* (/ radius (max 1d-300 old-radius)) away)))
                         ((or jogged reassociated)
                          (if (< far 1d-12) middle (%along middle (max 0 (+ far (- radius old-radius))) (%vunit away))))
                         (t (%v+ middle away))))
             (new (%put-groups (copy-list data) 15 (%spatial (%along middle radius out) z) 11 (%spatial text)
                               10 (if diameter (%spatial (%along middle (- radius) out) z) (%spatial middle z)))))
        (when jogged
          (setf new (%put-groups new 13 (%v+ (%3d (%group data 13)) (append moved '(0.0d0)))
                                 14 (%v+ (%3d (%group data 14)) (append moved '(0.0d0))))))
        ;; AutoCAD: a text outside that is too near to the greater circle goes to its usual place
        (unless (or (%bricscad-p) jogged reassociated (<= far old-radius) (< (abs (- radius old-radius)) 1d-9))
          (let* ((home (%put-group new 70 (logandc2 (%group new 70 0) 128)))
                 (usual (let ((*dimension-data* home)) (%fresh-dimension host home class)))
                 (least (if usual (abs (%dot-product (%v- (%xy (%group usual 11)) middle) out)) 0)))
            (cond ((>= far least))
                  (diameter (setf new (%put-group new 11 (%spatial (%along middle least out)))))
                  (t (setf new home)))))
        new))))

(defun %followed-angle (host data class points)
  "The angle or the arc length DATA with the POINTS of its slots. Its line is where the products put it, at a third of the
angle; that of an arc turned as a whole turns with it."
  (flet ((at (code) (%xy (%3d (%group data code)))) (way (from to) (%vunit (%v- (%xy to) (%xy from)))))
    (let ((lines (equal class "AcDb2LineAngularDimension")))
      (destructuring-bind (a b c &optional d) points
        (multiple-value-bind (center u v place)
            (if lines
                (values (%lines-meeting (at 13) (at 14) (at 15) (at 10)) (way (at 13) (at 14)) (way (at 15) (at 10)) 16)
                (values (at 15) (way (at 15) (at 13)) (way (at 15) (at 14)) 10))
          (let* ((new-center (if lines (%lines-meeting (%xy a) (%xy b) (%xy c) (%xy d)) (%xy c)))
                 (new-u (if lines (way a b) (way c a))) (new-v (if lines (way c d) (way c b))))
            (when (and center new-center)
              (let* ((line (%spatial (%turned-with (at place) center u v new-center new-u new-v) (third (%3d (%group data place)))))
                     (text (%v- (at 11) center)) (turn (- (%angle-of (%v- (%xy line) new-center)) (%angle-of (%v- (at place) center))))
                     (new (%put-groups (copy-list data) 13 a 14 b 15 c place line
                                       11 (%spatial (%along new-center (%vlen text) (%direction (+ turn (%angle-of text)))))))
                     (new (if lines (%put-group new 10 d) new))
                     ;; AutoCAD: the first point of the leader of an arc goes with the center, but doesn't turn with it
                     (leader (and (not (%bricscad-p)) (equal class "AcDbArcDimension") (%group data 16)))
                     (new (if (and leader (plusp (%vlen (%xy (%3d leader)))))
                              (%put-group new 16 (%v+ (%3d leader) (append (%v- new-center center) '(0.0d0))))
                              new))
                     (fresh (let ((*dimension-data* new)) (%fresh-dimension host new class))))
                (flet ((sweep (from to) (mod (- (%angle-of to) (%angle-of from)) (* 2 pi))))
                  (when fresh
                    (setf new (%put-group new place
                                          (if (and (equal class "AcDbArcDimension")
                                                   (< (abs (- (sweep u v) (sweep new-u new-v))) 1d-9))
                                              (%spatial (%along new-center (%vlen (%v- (at 10) center))
                                                                (%direction (+ (%angle-of new-u) (sweep u (%v- (at 10) center)))))
                                                        (third line))
                                              (%group fresh place))))))
                new))))))))

(defun %lines-meeting (a b c d)
  "Where the lines through A and B and through C and D meet, or NIL."
  (%crossing-point a (%vunit (%v- b a)) c (%vunit (%v- d c))))

(defun %followed-dimension (host data class ties places reassociated)
  "DATA with its points where TIES are now, PLACES, or NIL when it cannot be made."
  (let* ((slots (rest (assoc class *dimension-slots* :test #'equal)))
         (points (loop for slot in slots for place in places collect (or place (and slot (%3d (%group data slot)))))))
    (cond ((equal class "AcDbLeader") (%put-group (copy-list data) 10 (first points)))
          ((member class *linear-dimensions* :test #'equal)
           (destructuring-bind (from to) points
             (multiple-value-bind (line text) (%followed-line data class from to)
               (let ((new (%put-groups (copy-list data) 13 from 14 to 10 line)))
                 (if (logtest 128 (%group data 70 0)) (%put-group new 11 text) new)))))
          ((equal class "AcDbOrdinateDimension")
           (let ((moved (%v- (second points) (%3d (%group data 13)))))
             (%put-groups (copy-list data) 13 (second points) 14 (%v+ (%3d (%group data 14)) moved)
                          11 (%v+ (%3d (%group data 11)) moved))))
          ((member class *angular* :test #'equal) (%followed-angle host data class points))
          (t (let* ((entity (first (last (%tie-entities host (tie-path (second ties))))))
                    (round (and entity (%segment-round host entity (tie-index (second ties))))))
               (and round (%followed-round host data class (list (second points) (second round)) reassociated)))))))

(defun %still-there-p (host data class ties places)
  "Whether the points of DATA are in PLACES already."
  (flet ((same-p (a b) (< (%vlen (%v- a b)) (* 1d-9 (+ 1 (%vlen a))))))
    (and (loop for slot in (rest (assoc class *dimension-slots* :test #'equal))
               for place in places
               always (or (null place) (null slot)
                          (same-p place (if (equal class "AcDbDiametricDimension")
                                            (%v* 0.5d0 (%v+ (%3d (%group data 10)) (%3d (%group data 15))))
                                            (%3d (%group data slot))))))
         (or (not (member class (list* "AcDbRadialDimensionLarge" *round*) :test #'equal))
             (let* ((entity (first (last (%tie-entities host (tie-path (second ties))))))
                    (round (and entity (%segment-round host entity (tie-index (second ties))))))
               (or (null round)
                   (< (abs (- (second round) (%vlen (%v- (%3d (%group data 15)) (second places))))) 1d-9)))))))

(defun %follow-ties (host entity ties &key reassociated)
  "Put the points of ENTITY where TIES say."
  (let* ((data (entity-handle-data entity)) (class (%dimension-class data))
         (slots (rest (assoc class *dimension-slots* :test #'equal)))
         (places (loop for tie in ties for slot in slots
                       collect (and tie (%tied-place host tie (%3d (%group data (or slot 10))))))))
    (when (and slots (some #'identity places) (or (equal class "AcDbLeader") (null (%own-axes data)))
               (not (%still-there-p host data class ties places)))
      (let ((new (%followed-dimension host data class ties places reassociated)))
        (when new
          (setf (entity-handle-data entity) (if (equal class "AcDbLeader") new (%drawn-again host new)))
          (%note-entity-modified entity))))))

(defun %settle-association (host association &key moved changed follow)
  "What the changes have made of ASSOCIATION, a handle. MOVED are the dimensions that a command moved, CHANGED all entities
that it changed; FOLLOW: to be done even when it changed none of the objects."
  (multiple-value-bind (ties dimension) (%read-ties host association)
    (let ((entity (%source-entity host dimension)) (handles (remove-duplicates (mapcan #'%tie-handles (copy-list ties)) :test #'equalp)))
      (flet ((changed-p (handle) (find handle changed :key #'entity-handle-id :test #'equalp)))
        (cond ((or (null entity) (entity-handle-deleted-p entity)) (%forget-ties host association ties))
              ((and (member entity moved) (notevery #'changed-p handles)) (%free-dimension host entity))
              (t (let ((left (loop for tie in ties
                                   collect (and tie (%tie-entities host (tie-path tie))
                                                (or (null (tie-other tie)) (%tie-entities host (tie-other tie)))
                                                tie))))
                   ;; an OOPS brought the dimension back
                   (when (changed-p dimension) (%note-tied host association left))
                   (unless (equal left ties) (%tie-dimension host entity left))
                   (when (and (some #'identity left) (or follow (some #'changed-p handles))) (%follow-ties host entity left)))))))))

(defun %associations-of (host entity)
  "The handles of the DIMASSOC of what follows ENTITY, and of its own."
  (loop for handle in (%reactors-of entity)
        for object = (%object-of host handle)
        when (and object (equalp "DIMASSOC" (%data-type-string (entity-handle-data object)))) collect handle))

(defun %tied-dimensions (host)
  "The dimensions and leaders of the drawing that follow something."
  (let ((found '()))
    (clautolisp.drawing:do-entities (entity (cador-active-drawing host))
      (when (and (member (entity-handle-kind entity) '(:dimension :arc_dimension :large_radial_dimension :leader))
                 (not (entity-handle-deleted-p entity)) (%association-in host (entity-handle-data entity)))
        (push entity found)))
    (nreverse found)))

(defun %settle-all-associations (host)
  "DIMREGEN: all follow what they are tied to."
  (setf (doc-session-changed-sources (cador-document-session host)) '())
  (dolist (entity (%tied-dimensions host))
    (%settle-association host (%association-in host (entity-handle-data entity)) :follow t)))

(defun %settle-associations (host)
  "A command has done its work: the dimensions follow."
  (let* ((*command-ucs* nil) (session (cador-document-session host))
         ;; what programs changed before: AutoCAD leaves it to DIMREGEN
         (before (and (%command-bricscad-p) (shiftf (doc-session-changed-sources session) '())))
         (changed (append (reverse *command-erased*) (reverse *pending-modified-entities*)))
         (moved (loop for entity in *command-moved-hatches* unless (member entity *command-clones*) collect entity)))
    (dolist (association (remove-duplicates (loop for entity in changed append (%associations-of host entity))
                                            :test #'equalp :from-end t))
      (when (%live-handle-p host association) (%settle-association host association :moved moved :changed changed)))
    (dolist (association before)
      (when (%live-handle-p host association) (%settle-association host association :follow t)))))

(defun %note-source-changed (entity change)
  "A program changed, erased or brought back ENTITY: what follows it does so with the next command on BricsCAD."
  (let ((host (clautolisp.autolisp-runtime:current-evaluation-host)))
    (when (and (typep host 'cador) (eq :none *command-erased*))
      (let ((associations (%associations-of host entity)))
        (cond ((null associations))
              ((and (eq change :erased) (%bricscad-p) (not (member (entity-handle-kind entity) *with-leaders*)))
               (dolist (association associations) (%settle-association host association :changed (list entity))))
              (t (dolist (association associations)
                   (pushnew association (doc-session-changed-sources (cador-document-session host)) :test #'equalp))))))))

;;; --- Copies --------------------------------------------------------------------------------------------------------------------

(defun %dimension-copied (host copy round)
  "COPY of a dimension follows what the original does in the copies of ROUND, a list (ENTITY . COPY); with ROUND :ALONE, a copy
by a program, the same objects."
  (let ((association (%association-in host (entity-handle-data copy))))
    (when association
      (let ((ties (%read-ties host association)))
        (labels ((copied (path)
                   (let ((copy (cdr (assoc (first path) round :key #'entity-handle-id :test #'equalp))))
                     (and copy (cons (entity-handle-id copy) (rest path)))))
                 (tie-of (tie)
                   (when tie
                     (let ((path (copied (tie-path tie))) (other (copied (tie-other tie))) (base (tie-of (tie-base tie))))
                       (and path (or other (null (tie-other tie))) (or base (null (tie-base tie)))
                            (let ((new (copy-tie tie))) (setf (tie-path new) path (tie-other new) other (tie-base new) base) new))))))
          (let ((new (cond ((not (eq round :alone)) (mapcar #'tie-of ties))
                           ((and (%bricscad-p) (< (or (%current-dialect-version) 27) 27)) '())
                           (t ties)))
                (dictionary (%data-extension-dictionary host (entity-handle-data copy))))
            ;; the copied object still names the original
            (setf (entity-handle-data copy) (%without-only-reactor copy association))
            (%erase-dictionary-object host association)
            (unless (%dictionary-entries host dictionary) (%erase-dictionary-object host dictionary))
            (%tie-dimension host copy new)))))))

(defun %followed-copies (host copies)
  "COPIES are (ENTITY . COPY), of a command."
  (dolist (round (%copy-rounds copies))
    (loop for (entity . copy) in round
          do (if (member (entity-handle-kind entity) *with-leaders*)
                 (%dimension-copied host copy round)
                 (%without-foreign-associations host copy)))))

(defun %without-foreign-associations (host copy)
  "What follows the original of COPY does not follow it, unless it says so."
  (dolist (association (%associations-of host copy))
    (unless (some (lambda (tie) (member (entity-handle-id copy) (%tie-handles tie) :test #'equalp)) (%read-ties host association))
      (setf (entity-handle-data copy) (%without-only-reactor copy association)))))

(defun %followed-copy (host entity copy)
  "ActiveX made COPY of ENTITY."
  (if (member (entity-handle-kind entity) *with-leaders*)
      (progn
        ;; its block is not yet said to be its own
        (when (eq :dimension (entity-handle-kind copy))
          (setf (entity-handle-data copy)
                (%put-group (entity-handle-data copy) 70 (logandc2 (%group (entity-handle-data copy) 70 0) 32))))
        (%dimension-copied host copy :alone))
      (%without-foreign-associations host copy)))

;;; --- DIMREASSOCIATE and DIMDISASSOCIATE ------------------------------------------------------------------------------------------

(defun %dimension-ties-now (host entity)
  (let ((association (%association-in host (entity-handle-data entity)))) (if association (%read-ties host association) (list nil nil nil nil))))

(defun %take-object-ties (host tokens class)
  "(values TIES REST) of the objects picked for the dimension CLASS."
  (flet ((take (kinds)
           (multiple-value-bind (entity rest pick) (%take-round host tokens kinds)
             (setf tokens rest)
             (and entity (list entity (if (and pick (%segmented-p entity)) (%nearest-segment host entity (%3d (%out-of-ucs pick))) 0)))))
         (centre (picked) (and picked (%segment-round host (first picked) (second picked))
                               (%object-tie host (first picked) (second picked) 3))))
    (values
     (cond ((member class *linear-dimensions* :test #'equal)
            (let ((picked (take '(:line :arc :lwpolyline)))) (and picked (%ends-ties host (first picked) (second picked)))))
           ((equal class "AcDb2LineAngularDimension")
            (let* ((one (take '(:line))) (other (and one (take '(:line)))))
              (and other (append (%ends-ties host (first one) 0 :angular t) (%ends-ties host (first other) 0 :angular t)))))
           ((member class *angular* :test #'equal)
            (let ((picked (take '(:arc))))
              (and picked (append (%ends-ties host (first picked) 0 :angular (not (equal class "AcDbArcDimension")))
                                  (list (centre picked))))))
           (t (let ((tie (centre (take '(:circle :arc :lwpolyline))))) (and tie (list nil tie)))))
     tokens)))

(defun %reassociate (host entity tokens)
  "Ask for the points or the object of ENTITY, or with RETURN for none. The TOKENS after that."
  (let* ((class (%dimension-class (entity-handle-data entity))) (slots (rest (assoc class *dimension-slots* :test #'equal)))
         (ties (%dimension-ties-now host entity)) (new '()))
    (cond ((null slots))
          ((or (null tokens) (%note-input-end (first tokens))))
          ((member class (list* "AcDbRadialDimensionLarge" "AcDbArcDimension" *round*) :test #'equal)
           (if (equal "" (first tokens))
               (pop tokens)
               (multiple-value-setq (new tokens) (%take-object-ties host tokens class))))
          ((%command-option-p (first tokens) "s" "select" "object")
           (multiple-value-setq (new tokens) (%take-object-ties host (rest tokens) class)))
          (t (dolist (slot slots)
               (if slot
                   (multiple-value-bind (point rest) (%take-point tokens)
                     (setf tokens rest)
                     (push (and (consp point) (%point-tie host point)) new))
                   (push nil new)))
             (setf new (nreverse new))))
    (when (and (some #'identity new) (not (%input-ended-early-p)))
      (setf new (loop for i below 4 collect (or (nth i new) (nth i ties))))
      (let ((*command-ucs* nil))
        (%tie-dimension host entity new)
        (%follow-ties host entity new :reassociated t)))
    tokens))

(defun %cmd-dimreassociate (host tokens)
  "DIMREASSOCIATE: dimensions and leaders, or Disassociated for all that follow nothing; then for each a point for each of its
own, given with an object snap, RETURN to pass over it, or Select and an object, or for a radius an object."
  (let ((entities '()))
    (if (%command-option-p (first tokens) "d" "disassociated")
        (let ((free (remove-if (lambda (entity) (or (not (member (entity-handle-kind entity) *with-leaders*))
                                                    (not (%in-active-space-p host entity))
                                                    (%association-in host (entity-handle-data entity))))
                               (reverse (%selectable-entities host)))))
          (pop tokens)
          (setf entities free)
          (when (equal "" (first tokens)) (pop tokens)))
        (multiple-value-setq (entities tokens) (%command-selection host tokens)))
    (dolist (entity entities tokens)
      (when (member (entity-handle-kind entity) *with-leaders*) (setf tokens (%reassociate host entity tokens))))))

(defun %cmd-dimdisassociate (host tokens)
  "DIMDISASSOCIATE: a selection; its dimensions and leaders follow nothing any more."
  (multiple-value-bind (entities rest) (%command-selection host tokens)
    (dolist (entity entities rest)
      (when (member (entity-handle-kind entity) *with-leaders*) (%free-dimension host entity)))))

(define-cador-command "DIMREASSOCIATE" '%cmd-dimreassociate)
(define-cador-command "DIMDISASSOCIATE" '%cmd-dimdisassociate)
