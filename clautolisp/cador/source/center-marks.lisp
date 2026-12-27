;;;; center-marks.lisp -- CENTERMARK, CENTERLINE, CENTERRESET, CENTERDISASSOCIATE and CENTERREASSOCIATE.
;;;; Measured in AutoCAD 2022, BricsCAD V25 and V27: probes/sunset/probe-center-marks.lsp, -2, -3 and -4.
;;;;
;;;; A mark is an INSERT of an anonymous block with six lines, a centerline one of a block with one line. An
;;;; ACDBASSOCACTION in the network of the space ties it to its objects: the circle or the arc, or the two lines, or
;;;; segments of light polylines, which the identifiers 91 of their vertices tell. The action keeps how far the lines go
;;;; beyond, the sizes, and what the geometry was. At the end of each command the marks are fitted to what their objects
;;;; have become.
;;;;
;;;; Not followed: BricsCAD V25 draws some centerlines from the other end, and turns some of them wrongly after one of
;;;; the lines was turned.

(in-package #:clautolisp.cador)

;;; --- The geometry --------------------------------------------------------------------------------------------------

(defun %size-expression (text)
  "(values NUMBER RELATIVE-P) of a value of CENTERCROSSSIZE or CENTERCROSSGAP, \"0.1x\" or \"2.5\"; NIL when it is none."
  (let* ((text (string-left-trim " " text)) (end (length text))
         (relative (and (plusp end) (char-equal #\x (char text (1- end))) t))
         (number (subseq text 0 (if relative (1- end) end))))
    (and (plusp (length number)) (some #'digit-char-p number)
         (every (lambda (c) (or (digit-char-p c) (char= c #\.))) number)
         (<= (count #\. number) 1)
         (values (%num (%parse-real-text number)) relative))))

(defun %cross-sizes (radius size gap)
  "(values HALF GAP): the half of the cross in a circle of RADIUS, and the gap after it."
  (multiple-value-bind (size-number size-relative) (%size-expression size)
    (multiple-value-bind (gap-number gap-relative) (%size-expression gap)
      (let ((size-number (or size-number 0.0d0)) (gap-number (or gap-number 0.0d0)))
        (values (if size-relative (* size-number radius) (/ size-number 2))
                (cond (gap-relative (* 2 gap-number radius))
                      ((%bricscad-p) size-number) ; it reads the number of the other one
                      (t gap-number)))))))

(defun %mark-lines (radius size gap beyond)
  "The six lines (FROM TO) of a mark in its block: the cross, then left, right, below and above."
  (multiple-value-bind (half gap) (%cross-sizes radius size gap)
    (let* ((to (+ radius beyond)) (from (+ half gap)))
      (when (and (> from to) (not (%bricscad-p))) (setf from half))
      (list (list (list (- half) 0) (list half 0)) (list (list 0 (- half)) (list 0 half))
            (list (list (- to) 0) (list (- from) 0)) (list (list from 0) (list to 0))
            (list (list 0 (- to)) (list 0 (- from))) (list (list 0 from) (list 0 to))))))

(defun %crossing-point (p way q other)
  "Where the line through P along WAY meets the one through Q along OTHER, or NIL."
  (let ((cross (%iw-cross2 way other)))
    (and (> (abs cross) 1d-9)
         (%v+ p (%v* (/ (%iw-cross2 (%v- q p) other) cross) way)))))

(defun %centerline-ends (one two flags)
  "The two ends of the line in the middle of the lines ONE and TWO, each (FROM TO); FLAGS say for each whether AutoCAD
goes along it from the crossing. NIL for a line without length."
  (destructuring-bind ((p1 q1) (p2 q2)) (list one two)
    (when (some (lambda (line) (< (%distance-2d (first line) (second line)) 1d-9)) (list one two))
      (return-from %centerline-ends nil))
    (let* ((d1 (%vunit (%v- q1 p1))) (d2 (%vunit (%v- q2 p2))) (x (%crossing-point p1 d1 p2 d2)))
      (flet ((middle (a b) (%v* 0.5d0 (%v+ a b))))
        (cond
          ((and (null x) (< (abs (%iw-cross2 d1 (%v- p2 p1))) 1d-9)
                (progn (%report-edit-option "CENTERLINE of two lines that lie on one" "from the middle of one to that of the other"
                                            "between the middles of their ends")
                       (not (%bricscad-p))))
           (list (middle p1 q1) (middle p2 q2)))
          ((null x)
           (when (minusp (%dot-product d1 d2)) (rotatef p2 q2))
           (list (middle p1 p2) (middle q1 q2)))
          (t
           (flet ((ends (p q d flag)
                    ;; (WAY NEAR FAR)
                    (let ((along (if (%bricscad-p) (>= (%distance-2d q x) (%distance-2d p x)) flag)))
                      (if along (list d p q) (list (%v* -1 d) q p)))))
             (destructuring-bind ((way1 near1 far1) (way2 near2 far2))
                 (list (ends p1 q1 d1 (first flags)) (ends p2 q2 d2 (second flags)))
               (let ((way (%vunit (%v+ way1 way2))))
                 (flet ((meet (a b)
                          ;; where the line from A to B crosses the one along WAY, from the crossing; 0 when it does not
                          (let* ((a (%v- a x)) (b (%v- b x)) (left (%iw-cross2 way a)) (right (%iw-cross2 way b)))
                            (cond ((plusp (* left right)) 0.0d0)
                                  ((< (abs (- left right)) 1d-12) (%dot-product way (middle a b)))
                                  (t (%dot-product way (%v+ a (%v* (/ left (- left right)) (%v- b a)))))))))
                   (let ((from (meet near1 near2)) (to (meet far1 far2)))
                     (when (minusp from)
                       (%report-edit-option "CENTERLINE of two lines that cross" "it goes on after the crossing"
                                            "it begins at the crossing, on the side of the longer parts")
                       (when (%bricscad-p) (setf from 0.0d0)))
                     (list (%v+ x (%v* from way)) (%v+ x (%v* to way))))))))))))))

;;; --- What the marks are made of ------------------------------------------------------------------------------------

(defun %segment-vertices (entity index)
  "(values FROM TO), the groups of the vertices of the segment INDEX of the light polyline ENTITY, or NIL."
  (multiple-value-bind (head vertices) (%split-lwpolyline (entity-handle-data entity))
    (let ((from (nth index vertices))
          (to (or (nth (1+ index) vertices) (and (logtest 1 (%group head 70 0)) (first vertices)))))
      (and from to (values from to)))))

(defun %identify-vertices (entity index)
  "The identifiers of the two vertices of the segment INDEX of the light polyline ENTITY, given when they have none."
  (multiple-value-bind (head vertices tail) (%split-lwpolyline (entity-handle-data entity))
    (let ((last (reduce #'max vertices :key (lambda (vertex) (%group vertex 91 0)) :initial-value 0)) (ids '())
          (other (if (nth (1+ index) vertices) (1+ index) 0)))
      (dolist (place (list index other))
        (let ((vertex (nth place vertices)))
          (when (eql 0 (%group vertex 91 0))
            (setf vertices (loop for one in vertices collect (if (eq one vertex) (%put-group one 91 (incf last)) one))))
          (push (%group (nth place vertices) 91) ids)))
      (setf (entity-handle-data entity) (append head (apply #'append vertices) tail))
      (nreverse ids))))

(defun %segment-with-ids (entity ids)
  "The index of the segment of the light polyline ENTITY between the vertices IDS, or NIL."
  (let ((count (length (nth-value 1 (%split-lwpolyline (entity-handle-data entity))))))
    (loop for index below count
            thereis (multiple-value-bind (from to) (%segment-vertices entity index)
                      (and from (equal ids (list (%group from 91) (%group to 91))) index)))))

(defun %center-round (entity index)
  "(CENTER RADIUS NORMAL) of the circle, the arc, or the segment INDEX of the polyline ENTITY, in its own plane; NIL for a
straight segment."
  (let* ((data (entity-handle-data entity)) (normal (%3d (or (%group data 210) '(0 0 1)))))
    (case (entity-handle-kind entity)
      ((:circle :arc) (list (%3d (%group data 10)) (%num (%group data 40)) normal))
      (:lwpolyline
       (multiple-value-bind (from to) (and index (%segment-vertices entity index))
         (let ((bulge (%num (if from (%group from 42 0) 0))) (*command-ucs* nil))
           (unless (or (null from) (zerop bulge))
             (let* ((p (%xy (%group from 10))) (q (%xy (%group to 10)))
                    (arc (if (plusp bulge) (%bulge-arc-edge p q bulge) (%bulge-arc-edge q p (- bulge)))))
               (list (append (%xy (%group arc 10)) (list (%num (%group data 38 0)))) (%num (%group arc 40)) normal)))))))))

(defun %center-segment (entity index)
  "(FROM TO) of the line, or of the straight segment INDEX of the polyline ENTITY, in the world; NIL for an arc."
  (let ((data (entity-handle-data entity)))
    (case (entity-handle-kind entity)
      (:line (list (%3d (%group data 10)) (%3d (%group data 11))))
      (:lwpolyline
       (multiple-value-bind (from to) (and index (%segment-vertices entity index))
         (when (and from (zerop (%num (%group from 42 0))) (%plain-normal-p entity))
           (flet ((place (vertex) (append (%xy (%group vertex 10)) (list (%num (%group data 38 0))))))
             (list (place from) (place to)))))))))

;;; --- The objects of an association ---------------------------------------------------------------------------------

(defun %new-object (host data)
  (entity-handle-id (clautolisp.drawing:add-entity (cador-active-drawing host) data :object-p t)))

(defun %object-of (host handle)
  (and (stringp handle) (safe-find-entity (cador-active-drawing host) handle)))

(defun %set-object-groups (host handle groups)
  "Give the object HANDLE the GROUPS, the first of which is its type."
  (let ((object (%object-of host handle)))
    (setf (entity-handle-data object) (list* (first groups) (cons 5 handle) (rest groups)))))

(defun %ensure-dictionary-entry (host dictionary key data)
  "The handle of the entry KEY of DICTIONARY, a new object of the groups DATA when there is none."
  (or (%dictionary-entry host dictionary key)
      (let ((new (%new-object host data)))
        (clautolisp.drawing:dictionary-add-entry (cador-active-drawing host) dictionary key new)
        new)))

(defun %network-groups (owner parent members index global)
  (append (list (cons 0 "ACDBASSOCNETWORK") (cons 102 "{ACAD_REACTORS") (cons 330 owner) (cons 102 "}") (cons 330 owner)
                (cons 100 "AcDbAssocAction") (cons 90 2) (cons 90 0) (cons 330 parent) (cons 360 "0")
                (cons 90 (if global 0 1)))
          (loop repeat 6 collect (cons 90 0))
          (list (cons 100 "AcDbAssocNetwork") (cons 90 0) (cons 90 index) (cons 90 (length members)))
          (loop for member in members collect (cons (if global 330 360) member))
          (list (cons 90 0))))

(defun %network-in (host dictionary)
  "The network in DICTIONARY, or NIL: the products put it in a dictionary of the same name."
  (let* ((inner (%dictionary-entry host dictionary "ACAD_ASSOCNETWORK"))
         (network (and inner (%object-of host inner) (%dictionary-entry host inner "ACAD_ASSOCNETWORK"))))
    (and network (%object-of host network))))

(defun %ensure-network (host dictionary)
  (or (%network-in host dictionary)
      (let ((inner (%ensure-dictionary-entry host dictionary "ACAD_ASSOCNETWORK"
                                             (list (cons 0 "DICTIONARY") (cons 330 dictionary) (cons 100 "AcDbDictionary")
                                                   (cons 281 1)))))
        (%object-of host (%ensure-dictionary-entry host inner "ACAD_ASSOCNETWORK" (%network-groups inner "0" '() 0 nil))))))

(defun %network-facts (network)
  "(values OWNER PARENT MEMBERS INDEX) of NETWORK."
  (let* ((data (entity-handle-data network)) (action (rest (member '(100 . "AcDbAssocAction") data :test #'equal)))
         (own (rest (member '(100 . "AcDbAssocNetwork") action :test #'equal)))
         (owner (cdr (find 330 (ldiff data (member 100 data :key #'car)) :key #'car :from-end t))))
    (values owner (%group action 330)
            (loop for (code . value) in own when (member code '(330 360)) collect value)
            (or (second (%group-values own 90)) 0))))

(defun %put-network-members (host network members &key index parent global)
  (multiple-value-bind (owner old-parent there old-index) (%network-facts network)
    (declare (ignore there))
    (%set-object-groups host (entity-handle-id network)
                        (%network-groups owner (or parent old-parent "0") members (or index old-index) global))))

(defun %space-network (host block-name)
  "The network of the space BLOCK-NAME, NIL for the model, in that of the drawing."
  (let* ((owner (%extension-dictionary-owner-handle host (list :block-record (or block-name "*Model_Space"))))
         (network (%ensure-network host (%ensure-extension-dictionary host owner)))
         (global (%ensure-network host (entity-handle-id (%ensure-root-dictionary host)))) (id (entity-handle-id network)))
    (multiple-value-bind (its-owner parent members index) (%network-facts global)
      (declare (ignore its-owner parent index))
      (unless (member id members :test #'equalp)
        (%put-network-members host global (append members (list id)) :index 0 :global t)
        (multiple-value-bind (its-owner parent members) (%network-facts network)
          (declare (ignore its-owner parent))
          (%put-network-members host network members :parent (entity-handle-id global)))))
    network))

(defun %drawing-networks (host)
  "The networks of the spaces."
  (let* ((root (clautolisp.drawing:drawing-root-dictionary-handle (cador-active-drawing host)))
         (global (and root (%network-in host root))))
    (and global (remove nil (mapcar (lambda (handle) (%object-of host handle)) (nth-value 2 (%network-facts global)))))))

;;; --- An action -----------------------------------------------------------------------------------------------------

(defstruct (center (:conc-name center-))
  "What an action of a mark or a centerline says. SOURCES are the ACDBASSOCGEOMDEPENDENCYs, PARAMETERS the
ACDBASSOCEDGEACTIONPARAMs, VALUES ((NAME VALUE ...) ...)."
  action network line-p body index sources target parameters values)

(defparameter *center-bodies* '((nil . "AcDbCenterMarkActionBody") (t . "AcDbCenterLineActionBody")))

(defun %read-center (host action)
  "The CENTER of the object ACTION, or NIL when it is another action."
  (let* ((data (rest (member '(100 . "AcDbAssocAction") (entity-handle-data action) :test #'equal)))
         (body (and data (equalp "ACDBASSOCACTION" (%data-type-string (entity-handle-data action)))
                    (%object-of host (%group data 360))))
         (kind (and body (rassoc (%data-type-string (entity-handle-data body)) *center-bodies* :test #'equalp))))
    (when kind
      (let* ((rest (rest (member 360 data :key #'car))) (index (cdr (pop rest)))
             (sources '()) (target nil) (parameters '()) (values '()))
        (pop rest)
        (loop repeat (cdr (pop rest))
              do (let* ((handle (cdr (pop rest))) (object (%object-of host handle)))
                   (cond ((null object))
                         ((equalp "ACDBASSOCGEOMDEPENDENCY" (%data-type-string (entity-handle-data object))) (push handle sources))
                         (t (setf target handle)))))
        (pop rest)
        (loop repeat (cdr (pop rest)) do (push (cdr (pop rest)) parameters))
        (pop rest)
        (loop repeat (or (cdr (pop rest)) 0)
              do (pop rest)
                 (let ((name (cdr (pop rest))))
                   (pop rest)
                   (push (cons name (loop repeat (cdr (pop rest)) collect (cdr (pop rest)) do (pop rest))) values)
                   (pop rest)))
        (make-center :action (entity-handle-id action) :network (%group data 330) :line-p (car kind)
                     :body (entity-handle-id body) :index index :sources (nreverse sources) :target target
                     :parameters (nreverse parameters) :values (nreverse values))))))

(defun %center-value (center name &optional default)
  (let ((entry (assoc name (center-values center) :test #'equal))) (if entry (second entry) default)))

(defun %put-center-value (center name value)
  (let ((entry (assoc name (center-values center) :test #'equal)))
    (if entry
        (setf (center-values center) (substitute (list* name value (cddr entry)) entry (center-values center) :test #'eq))
        (setf (center-values center) (append (center-values center) (list (list name value)))))))

(defun %value-group (name value)
  (cond ((equal name "CenterDepId") (cons 330 value)) ((stringp value) (cons 1 value)) ((integerp value) (cons 90 value))
        (t (cons 40 value))))

(defun %write-center (host center)
  (let ((dependencies (append (center-sources center) (list (center-target center)))))
    (%set-object-groups
     host (center-action center)
     (append (list (cons 0 "ACDBASSOCACTION") (cons 330 (center-network center)) (cons 100 "AcDbAssocAction") (cons 90 2)
                   (cons 90 0) (cons 330 (center-network center)) (cons 360 (center-body center))
                   (cons 90 (center-index center)) (cons 90 (if (center-line-p center) 3 2)) (cons 90 (length dependencies)))
             (loop for handle in dependencies collect (cons 360 handle))
             (list (cons 90 0) (cons 90 (length (center-parameters center))))
             (loop for handle in (center-parameters center) collect (cons 360 handle))
             (list (cons 90 0) (cons 90 (length (center-values center))))
             (loop for (name . values) in (center-values center)
                   append (list (cons 90 0) (cons 1 name) (cons 90 0) (cons 90 (length values)))
                   append (loop for value in values collect (%value-group name value) collect (cons 330 "0"))
                   collect (cons 330 "0"))))))

(defun %dependency-groups (action entity index &key target previous next ids)
  (append (list (cons 0 (if target "ACDBASSOCDEPENDENCY" "ACDBASSOCGEOMDEPENDENCY")) (cons 330 action)
                (cons 100 "AcDbAssocDependency") (cons 90 2) (cons 90 0) (cons 290 1) (cons 290 (if target 1 0)) (cons 290 1)
                (cons 290 1) (cons 90 0) (cons 330 entity) (cons 290 0) (cons 330 (or previous "0")) (cons 330 (or next "0"))
                (cons 360 "0") (cons 90 index))
          (unless target
            (append (list (cons 100 "AcDbAssocGeomDependency") (cons 90 0) (cons 290 1))
                    (if ids
                        (list (cons 1 "AcDbAssocEdgePersSubentId") (cons 90 0) (cons 90 (first ids)) (cons 90 (second ids)))
                        (list (cons 1 "AcDbAssocSingleEdgePersSubentId")))
                    (list (cons 290 0))))))

(defun %dependency-facts (dependency)
  "(values ENTITY PREVIOUS NEXT IDS INDEX) of the object DEPENDENCY."
  (let* ((data (rest (member '(100 . "AcDbAssocDependency") (entity-handle-data dependency) :test #'equal)))
         (pointers (%group-values data 330)) (own (member '(1 . "AcDbAssocEdgePersSubentId") data :test #'equal)))
    (values (first pointers) (second pointers) (third pointers)
            (and own (rest (%group-values own 90))) (cdr (find 90 (member 360 data :key #'car) :key #'car)))))

(defun %link-dependency (host handle &key previous next)
  "Say which dependency of the same entity comes before or after HANDLE."
  (let ((object (and handle (%object-of host handle))))
    (when object
      (multiple-value-bind (entity its-previous its-next ids index) (%dependency-facts object)
        (%set-object-groups host handle
                            (%dependency-groups (%group (entity-handle-data object) 330) entity index
                                                :previous (or previous its-previous) :next (or next its-next) :ids ids))))))

(defun %geometry-dependencies (host entity)
  "The handles of the ACDBASSOCGEOMDEPENDENCYs among the reactors of ENTITY."
  (loop for handle in (%reactors-of entity)
        for object = (%object-of host handle)
        when (and object (equalp "ACDBASSOCGEOMDEPENDENCY" (%data-type-string (entity-handle-data object)))) collect handle))

(defun %new-source (host center entity segment index)
  "A new dependency of CENTER on ENTITY, or on its SEGMENT."
  (let* ((previous (car (last (%geometry-dependencies host entity))))
         (new (%new-object host (%dependency-groups (center-action center) (entity-handle-id entity) index :previous previous
                                                    :ids (and segment (%identify-vertices entity segment))))))
    (%link-dependency host previous :next new)
    (%add-reactor entity new)
    new))

(defun %drop-sources (host center)
  "CENTER follows nothing any more."
  (dolist (handle (center-sources center))
    (let ((object (%object-of host handle)))
      (when object
        (multiple-value-bind (entity previous next) (%dependency-facts object)
          (%link-dependency host previous :next next)
          (%link-dependency host next :previous previous)
          (let ((entity (%source-entity host entity)))
            (when entity (setf (entity-handle-data entity) (%without-only-reactor entity handle)))))
        (setf (entity-handle-deleted-p object) t))))
  (setf (center-sources center) '())
  (%put-center-value center "CachedAssociateStatus" 0.0d0))

(defun %edge-parameter-groups (center source geometry)
  "The groups of the parameter that keeps what the GEOMETRY of SOURCE was."
  (append (list (cons 0 "ACDBASSOCEDGEACTIONPARAM") (cons 330 (center-action center)) (cons 100 "AcDbAssocActionParam")
                (cons 90 1) (cons 90 0) (cons 1 "InputEdge") (cons 100 "AcDbAssocSingleDependencyActionParam") (cons 90 0)
                (cons 330 (or source "0")) (cons 100 "AcDbAssocEdgeActionParam") (cons 90 0) (cons 330 "0") (cons 290 1))
          (if (center-line-p center)
              (list (cons 90 23) (cons 10 (first geometry)) (cons 10 (mapcar #'- (second geometry) (first geometry))))
              (destructuring-bind (place radius normal) geometry
                (list (cons 90 11) (cons 10 place) (cons 10 normal) (cons 10 '(1.0d0 0.0d0 0.0d0)) (cons 40 radius) (cons 40 0.0d0)
                      (cons 40 (* 2 pi)) (cons 40 0.0d0))))))

(defun %write-edge-parameters (host center geometries)
  (let ((sources (center-sources center)))
    (if (center-parameters center)
        (loop for handle in (center-parameters center)
              for geometry in geometries
              do (%set-object-groups host handle (%edge-parameter-groups center (pop sources) geometry)))
        (setf (center-parameters center)
              (loop for geometry in geometries
                    collect (%new-object host (%edge-parameter-groups center (pop sources) geometry)))))))

(defun %drop-center (host center)
  "Erase the association of CENTER; its insert, if it is there, stays."
  (%drop-sources host center)
  (let ((network (%object-of host (center-network center))))
    (when network
      (%put-network-members host network
                            (remove (center-action center) (nth-value 2 (%network-facts network)) :test #'equalp))))
  (dolist (handle (list* (center-action center) (center-body center) (center-target center) (center-parameters center)))
    (let ((object (%object-of host handle))) (when object (setf (entity-handle-deleted-p object) t)))))

(defun %center-insert (host center &key deleted)
  "The INSERT of CENTER, or NIL when it is erased, unless DELETED."
  (let* ((target (%object-of host (center-target center)))
         (insert (and target (%source-entity host (%dependency-facts target)))))
    (and insert (or deleted (not (entity-handle-deleted-p insert))) insert)))

(defun %center-of-insert (host insert)
  "The CENTER of the entity INSERT when it is a mark or a centerline."
  (and (eq :insert (entity-handle-kind insert))
       (loop for handle in (%reactors-of insert)
             for object = (%object-of host handle)
               thereis (and object (equalp "ACDBASSOCDEPENDENCY" (%data-type-string (entity-handle-data object)))
                            (let ((action (%object-of host (%group (entity-handle-data object) 330))))
                              (and action (%read-center host action)))))))

(defun %drawing-centers (host)
  (loop for network in (%drawing-networks host)
        append (loop for handle in (nth-value 2 (%network-facts network))
                     for action = (%object-of host handle)
                     for center = (and action (%read-center host action))
                     when center collect center)))

;;; --- The insert and its block --------------------------------------------------------------------------------------

(defun %center-linetype (host)
  "The name of the linetype of new marks, CENTERLTYPE, which is loaded; NIL for that of the layer."
  (let* ((name (%com-string (%sysvar-value host "CENTERLTYPE" "."))) (there (cador-find-table-record host :ltype name))
         (sizes '(("CENTER" . 1) ("CENTER2" . 1/2) ("CENTERX2" . 2))) (size (cdr (assoc name sizes :test #'string-equal))))
    (cond (there (symbol-table-record-name there))
          (size
           (let* ((unit (* size (if (eql 0 (%sysvar-value host "MEASUREMENT" 1)) 1 25.4d0)))
                  (dashes (mapcar (lambda (dash) (%num (* unit dash))) '(1.25d0 -0.25d0 0.25d0 -0.25d0))) (name (string-upcase name)))
             (cador-add-table-record
              host (make-symbol-table-record
                    :kind :ltype :name name
                    :data (list* (cons 0 "LTYPE") (cons 2 name) (cons 70 0)
                                 (cons 3 (format nil "Center~A ___ _ ___ _ ___ _ ___ _ ___ _ ___"
                                                 (case size (1/2 " (0.5x)") (2 " (2x)") (t ""))))
                                 (cons 72 65) (cons 73 4) (cons 40 (%num (* unit 2)))
                                 (loop for dash in dashes collect (cons 49 dash) collect (cons 74 0)))))
             name))
          ((%linetype-of-file-p name) (%ensure-linetype host name) (string-upcase name)))))

(defun %center-part-groups (host center line role)
  "The groups of the LINE (FROM TO) in the block of CENTER; ROLE is :CROSS, :ARM or :LINE."
  (let ((linetype (%center-value center "SubentLineType" "")) (scale (%center-value center "SubentLinetypeScale" 1.0d0)))
    (append (list (cons 0 "LINE") (cons 100 "AcDbEntity") (cons 8 "0"))
            (cond ((and (eq role :cross) (not (%bricscad-p))) (list (cons 6 "Continuous")))
                  ((string/= "" linetype) (list (cons 6 linetype))))
            (when (and (%bricscad-p) (not (eq role :line)))
              (let ((material (%named-object-handle host "ACAD_MATERIAL" "ByBlock"))) (and material (list (cons 347 material)))))
            (list (cons 62 0))
            (unless (= 1 scale) (list (cons 48 scale)))
            (unless (and (%bricscad-p) (eq role :line)) (list (cons 440 #x1000000)))
            (when (and (eq role :arm) (eql 0 (%sysvar-value host "CENTERMARKEXE" 1))) (list (cons 60 1)))
            (list (cons 100 "AcDbLine") (cons 10 (%xyz (first line))) (cons 11 (%xyz (second line)))))))

(defun %draw-center (host center insert place normal lines)
  "Put INSERT at PLACE with the LINES of its block, given along the axes of the world. Whether something changed."
  (let* ((data (entity-handle-data insert)) (turn (%num (%group data 50 0))) (name (%com-string (%group data 2)))
         (parts (remove nil (%dimension-block-entities host name))) (changed nil)
         (lines (if (center-line-p center)
                    (flet ((turned (point) (list (+ (* (cos turn) (first point)) (* (sin turn) (second point)))
                                                 (- (* (cos turn) (second point)) (* (sin turn) (first point))))))
                      (loop for line in lines collect (mapcar #'turned line)))
                    lines)))
    (flet ((same-p (a b) (every (lambda (x y) (< (abs (- x y)) 1d-9)) a b)))
      (unless (and (same-p place (%3d (%group data 10))) (= 1 (%num (%group data 41 1)) (%num (%group data 42 1)) (%num (%group data 43 1))))
        (setf data (%put-groups data 10 place 41 1.0d0 42 1.0d0 43 1.0d0) changed t))
      (unless (same-p normal (%3d (or (%group data 210) '(0 0 1)))) (setf data (%put-normal data normal) changed t))
      (unless (and (= (length parts) (length lines))
                   (loop for part in parts for (from to) in lines
                         always (and (same-p (%xyz from) (%3d (%entity-group-value part 10)))
                                     (same-p (%xyz to) (%3d (%entity-group-value part 11))))))
        (setf changed t)
        ;; a block that another insert shows too stays as it is
        (when (rest (%inserts-of host name))
          (setf name (%copied-center-block host name) data (%put-group data 2 name)
                parts (%dimension-block-entities host name)))
        (cond ((= (length parts) (length lines))
               (loop for part in parts for (from to) in lines
                     do (setf (entity-handle-data part) (%put-groups (entity-handle-data part) 10 (%xyz from) 11 (%xyz to)))))
              (t (dolist (part parts) (setf (entity-handle-deleted-p part) t))
                 (loop for line in lines
                       for role in (if (center-line-p center) '(:line) '(:cross :cross :arm :arm :arm :arm))
                       do (clautolisp.drawing:add-entity (cador-active-drawing host) (%center-part-groups host center line role)
                                                         :block name)))))
      (when changed (setf (entity-handle-data insert) data))
      changed)))

(defun %copied-center-block (host old)
  (let ((new (%new-dimension-block host nil "*U")))
    (dolist (part (remove nil (%dimension-block-entities host old)) new)
      (clautolisp.drawing:add-entity (cador-active-drawing host) (remove 5 (copy-tree (entity-handle-data part)) :key #'%code)
                                     :block new))))

(defun %center-overshoot (center) (%num (%center-value center (if (center-line-p center) "StartOvershoot" "HorizontalStartOvershoot") 0.0d0)))

(defun %source-geometries (host center)
  "What the objects of CENTER are now, the erased ones too; NIL when one is no longer what it was."
  (let ((geometries
          (loop for handle in (center-sources center)
                collect (multiple-value-bind (entity previous next ids) (%dependency-facts (%object-of host handle))
                          (declare (ignore previous next))
                          (let ((entity (%source-entity host entity)))
                            (and entity
                                 (let ((segment (and ids (%segment-with-ids entity ids))))
                                   (if (center-line-p center) (%center-segment entity segment) (%center-round entity segment)))))))))
    (and geometries (notany #'null geometries) geometries)))

(defun %fit-center (host center insert geometries)
  "Draw CENTER for the GEOMETRIES of its objects. Whether something changed; :LOST when it can't be drawn."
  (if (center-line-p center)
      (destructuring-bind (one two) geometries
        (let ((ends (%centerline-ends (mapcar #'%xy one) (mapcar #'%xy two)
                                      (mapcar (lambda (flag) (eql 1 flag))
                                              (rest (assoc "EdgeRefDirectionEnding" (center-values center) :test #'equal))))))
          (if (or (null ends) (< (%distance-2d (first ends) (second ends)) 1d-9))
              :lost
              (let ((way (%v- (second ends) (first ends))))
                (loop for name in '("CachedCenterLineLength" "CachedCenterLineDirectionX" "CachedCenterLineDirectionY")
                      for value in (cons (%vlen way) (%vunit way)) do (%put-center-value center name (%num value)))
                (%draw-line-of-center host center insert
                                      (append (%v* 0.5d0 (%v+ (first ends) (second ends))) (list (third (first one)))))))))
      (destructuring-bind ((place radius normal)) geometries
        (unless (and (%bricscad-p) (%center-value center "CachedCircleRadius")) ; it keeps the first one
          (%put-center-value center "CachedCircleRadius" radius))
        (%draw-mark host center insert place radius normal))))

(defun %draw-line-of-center (host center insert place)
  (let ((half (%v* (+ (/ (%num (%center-value center "CachedCenterLineLength" 0.0d0)) 2) (%center-overshoot center))
                   (list (%num (%center-value center "CachedCenterLineDirectionX" 1.0d0))
                         (%num (%center-value center "CachedCenterLineDirectionY" 0.0d0))))))
    (%draw-center host center insert place '(0.0d0 0.0d0 1.0d0) (list (list (%v* -1 half) half)))))

(defun %draw-mark (host center insert place radius normal)
  (%draw-center host center insert place normal
                (%mark-lines radius (%center-value center "CrossHairLengthExpression" "0.1x")
                             (%center-value center "CrossHairGapExpression" "0.05x") (%center-overshoot center))))

(defun %redraw-alone (host center insert)
  "Draw CENTER, which follows nothing, where it is."
  (let* ((data (entity-handle-data insert)) (place (%3d (%group data 10))))
    (if (center-line-p center)
        (%draw-line-of-center host center insert place)
        (%draw-mark host center insert place (%num (%center-value center "CachedCircleRadius" 1.0d0))
                    (%3d (or (%group data 210) '(0 0 1)))))))

;;; --- New ones ------------------------------------------------------------------------------------------------------

(defun %new-center (host insert line-p values)
  "A CENTER for INSERT, that follows nothing yet."
  (let* ((network (%space-network host (entity-handle-block insert)))
         (index (1+ (nth-value 3 (%network-facts network))))
         (action (%new-object host (list (cons 0 "ACDBASSOCACTION") (cons 330 (entity-handle-id network)))))
         (kind (cdr (assoc line-p *center-bodies*)))
         (body (%new-object host (list (cons 0 kind) (cons 330 action) (cons 100 "AcDbAssocActionBody") (cons 90 2)
                                       (cons 100 "AcDbSmartCenterActionBody") (cons 90 0))))
         (target (%new-object host (%dependency-groups action (entity-handle-id insert) (if line-p 3 2) :target t)))
         (center (make-center :action action :network (entity-handle-id network) :line-p line-p :body body :index index
                              :target target :values (copy-tree values))))
    (%put-center-value center "CenterDepId" target)
    (%add-reactor insert target)
    (%put-network-members host network (append (nth-value 2 (%network-facts network)) (list action)) :index index)
    center))

(defun %attach-center (host center sources)
  "Have CENTER follow SOURCES, each (ENTITY SEGMENT)."
  (setf (center-sources center) (loop for (entity segment) in sources for index from 1
                                      collect (%new-source host center entity segment index)))
  (setf (center-values center) (remove-if (lambda (entry) (member (first entry) '("IsExplicitlyDeassociatived" "AssociationToBeBroken")
                                                                  :test #'equal))
                                          (center-values center)))
  (%put-center-value center "CachedAssociateStatus" 1.0d0))

(defun %fresh-values (host line-p flags)
  (let ((beyond (%num (%sysvar-value host "CENTEREXE" 3.5d0))) (free 1d60)
        (common (list (list "SubentLineType" (or (%center-linetype host) "")) (list "SubentLineWeight" -1.0d0)
                      (list "SubentLinetypeScale" (%num (%sysvar-value host "CENTERLTSCALE" 1.0d0)))
                      (list "CachedAssociateStatus" 1.0d0))))
    (append
     (if line-p
         (list (list "StartExtLength" free) (list "EndExtLength" free) (list "StartOvershoot" beyond) (list "EndOvershoot" beyond)
               (cons "EdgeRefDirectionEnding" flags) (list "CenterDepId" "0") (list "CachedCenterLineLength" 0.0d0)
               (list "CachedCenterLineDirectionX" 1.0d0) (list "CachedCenterLineDirectionY" 0.0d0)
               (list "CachedCenterLineDirectionZ" 0.0d0))
         (append (loop for name in '("HorizontalStart" "HorizontalEnd" "VerticalStart" "VerticalEnd")
                       collect (list (concatenate 'string name "Extension") free))
                 (loop for name in '("HorizontalStart" "HorizontalEnd" "VerticalStart" "VerticalEnd")
                       collect (list (concatenate 'string name "Overshoot") beyond))
                 (list (list "CrossHairLengthExpression" (%com-string (%sysvar-value host "CENTERCROSSSIZE" "0.1x")))
                       (list "CrossHairGapExpression" (%com-string (%sysvar-value host "CENTERCROSSGAP" "0.05x")))
                       (list "CenterDepId" "0"))))
     common)))

(defun %center-layer (host)
  "The layer of new marks, made when it is not there: CENTERLAYER, or the current one."
  (let ((name (%com-string (%sysvar-value host "CENTERLAYER" "."))))
    (if (or (null name) (member (string-trim "\"" name) '("" "." "use current") :test #'string-equal))
        (%current-layer-name host)
        (%ensure-layer host name))))

(defun %make-center-entity (host sources line-p flags layer)
  "The mark or the centerline of SOURCES, each (ENTITY SEGMENT)."
  (let* ((values (%fresh-values host line-p flags)) (linetype (second (assoc "SubentLineType" values :test #'equal)))
         (scale (second (assoc "SubentLinetypeScale" values :test #'equal)))
         (turn (if (or line-p (null *command-ucs*))
                   0.0d0
                   (progn (%report-edit-option "CENTERMARK in a UCS that is turned" "the mark is turned like it"
                                               "the mark is not turned")
                          (if (%bricscad-p) 0.0d0 (%angle-of (%xy (second *command-ucs*)))))))
         (block (%new-dimension-block host nil "*U"))
         (insert (let ((*command-ucs* nil))
                   (%host-add-entity
                    host (append (list (cons 0 "INSERT") (cons 100 "AcDbEntity") (cons 8 layer))
                                 (when (string/= "" linetype) (list (cons 6 linetype)))
                                 (unless (= 1 scale) (list (cons 48 scale)))
                                 (list (cons 100 "AcDbBlockReference") (cons 2 block) (cons 10 '(0.0d0 0.0d0 0.0d0))
                                       (cons 41 1.0d0) (cons 42 1.0d0) (cons 43 1.0d0) (cons 50 turn)))
                    'command)))
         (center (%new-center host insert line-p values)))
    (%attach-center host center sources)
    (let ((geometries (%source-geometries host center)))
      (%write-edge-parameters host center geometries)
      (cond ((eq :lost (%fit-center host center insert geometries))
             (%drop-center host center)
             (setf (entity-handle-deleted-p insert) t)
             nil)
            (t (%write-center host center) insert)))))

;;; --- What follows --------------------------------------------------------------------------------------------------

(defun %refit-center (host center insert)
  "Fit CENTER to its objects as they are now."
  (let ((geometries (%source-geometries host center)))
    (when geometries
      (let ((changed (%fit-center host center insert geometries)))
        (cond ((eq :lost changed))
              (changed (%write-edge-parameters host center geometries)
                       (%write-center host center)
                       (%note-entity-modified insert)))
        (and changed (not (eq :lost changed)))))))

(defun %settle-center (host center)
  (let ((insert (%center-insert host center)))
    (cond
      ((null insert)
       ;; BricsCAD leaves the association of an erased mark
       (unless (%bricscad-p) (%drop-center host center)))
      ((null (center-sources center)))
      (t
       (let* ((entities (loop for handle in (center-sources center)
                              collect (%source-entity host (%dependency-facts (%object-of host handle)))))
              (lost (some (lambda (entity) (or (null entity) (entity-handle-deleted-p entity))) entities))
              (before (entity-handle-data insert)))
         (when (and (listp *pending-modified-entities*) (member insert *pending-modified-entities*)
                    (notany (lambda (entity) (member entity *pending-modified-entities*)) entities)
                    (%moved-from-its-place-p host center insert))
           (%report-edit-option "a center mark or a centerline moved without its objects"
                                "it stays there and follows them no more" "it goes back to them")
           (unless (%bricscad-p)
             (%drop-sources host center)
             (%put-center-value center "AssociationToBeBroken" 0.0d0)
             (%write-center host center)
             (return-from %settle-center nil)))
         (%refit-center host center insert)
         (when lost
           (%drop-sources host center)
           (when (and (%bricscad-p) (not (center-line-p center))) (%redraw-alone host center insert))
           (%write-center host center)
           (unless (eq before (entity-handle-data insert)) (%note-entity-modified insert))))))))

(defun %moved-from-its-place-p (host center insert)
  "Whether INSERT is not where the objects of CENTER, which did not change, have it."
  (let ((geometries (%source-geometries host center)) (place (%3d (%entity-group-value insert 10))))
    (and geometries
         (let ((right (if (center-line-p center)
                          (let ((ends (%centerline-ends (mapcar #'%xy (first geometries)) (mapcar #'%xy (second geometries))
                                                        (mapcar (lambda (flag) (eql 1 flag))
                                                                (rest (assoc "EdgeRefDirectionEnding" (center-values center) :test #'equal))))))
                            (and ends (%v* 0.5d0 (%v+ (first ends) (second ends)))))
                          (%xy (first (first geometries))))))
           (and right (> (%distance-2d right (%xy place)) 1d-9))))))

(defun %settle-centers (host)
  "A command has done its work: the marks and the centerlines follow."
  (let ((*command-ucs* nil))
    (dolist (center (%drawing-centers host)) (%settle-center host center))))

(defun %center-copied (host entity copy round)
  "COPY of the mark ENTITY follows the copies of its objects, when ROUND, a list (ENTITY . COPY), has them all."
  (let ((center (%center-of-insert host entity)))
    (when center
      (let* ((name (%com-string (%entity-group-value copy 2)))
             (sources (loop for handle in (center-sources center)
                            collect (multiple-value-bind (source previous next ids) (%dependency-facts (%object-of host handle))
                                      (declare (ignore previous next))
                                      (let ((of (cdr (assoc source round :key #'entity-handle-id :test #'equalp))))
                                        (and of (list of (and ids (%segment-with-ids of ids))))))))
             (geometries (%source-geometries host center)) (new nil))
        (setf (entity-handle-data copy)
              (%put-group (%without-reactor (entity-handle-data copy)) 2 (%copied-center-block host name)))
        (setf new (%new-center host copy (center-line-p center) (center-values center)))
        (if (and sources (notany #'null sources))
            (progn (%attach-center host new sources) (setf geometries (or (%source-geometries host new) geometries)))
            (%put-center-value new "CachedAssociateStatus" 0.0d0))
        (when geometries (%write-edge-parameters host new geometries))
        (%write-center host new)))))

(defun %center-copies (host copies)
  "COPIES are (ENTITY . COPY), of a command."
  (when (%drawing-networks host)
    (dolist (round (%copy-rounds copies))
      (loop for (entity . copy) in round do (%center-copied host entity copy round)))))

(defun %parts-of-center (host insert parts)
  "EXPLODE made PARTS of INSERT: in AutoCAD those of a mark have the colour of their layer."
  (when (and (%center-of-insert host insert)
             (progn (%report-edit-option "EXPLODE of a center mark or a centerline" "the lines have the colour of their layer"
                                         "the lines keep the colour of the block")
                    (not (%bricscad-p))))
    (dolist (part parts) (setf (entity-handle-data part) (%drop-groups (entity-handle-data part) 62 440)))))

;;; --- The commands --------------------------------------------------------------------------------------------------

(defun %take-center-source (host tokens line-p)
  "(values SOURCE REST FLAG) of the first pick of a circle or an arc, or with LINE-P of a line: (ENTITY SEGMENT). FLAG is
the point of the pick, in the world. SOURCE is NIL at the end of the input or after RETURN, :LAYER for that option."
  (loop
    (when (or (null tokens) (%note-input-end (first tokens))) (return (values nil tokens)))
    (when (equal "" (first tokens)) (return (values nil (rest tokens))))
    (when (%command-option-p (first tokens) "la" "layer") (return (values :layer (rest tokens))))
    (multiple-value-bind (entity pick rest) (%take-dimension-pick host tokens)
      (setf tokens rest)
      (when entity
        (let* ((pick (and pick (%xy (%out-of-ucs pick))))
               (segment (and pick (eq :lwpolyline (entity-handle-kind entity)) (%picked-segment entity pick))))
          (when (if line-p (%center-segment entity segment) (%center-round entity segment))
            (return (values (list entity segment) tokens pick))))))))

(defun %take-center-layer (host tokens)
  "(values LAYER REST) of the option Layer; \".\" is the current one."
  (multiple-value-bind (name rest) (%take-layer-value tokens #'identity ".")
    (values (cond ((null name) nil) ((string= "." name) (%current-layer-name host)) (t (%ensure-layer host name))) rest)))

(defun %way-from-crossing (source other pick)
  "1 when the line SOURCE goes from where it crosses OTHER towards PICK, else 0; 1 when they do not cross."
  (destructuring-bind ((p q) (r s)) (loop for line in (list source other) collect (mapcar #'%xy line))
    (let ((x (%crossing-point p (%v- q p) r (%v- s r))))
      (if (or (null x) (null pick) (>= (%dot-product (%v- pick x) (%v- q p)) 0)) 1 0))))

(defun %cmd-centermark (host tokens)
  "CENTERMARK: circles and arcs, up to RETURN."
  (let ((layer (%center-layer host)))
    (loop
      (multiple-value-bind (source rest) (%take-center-source host tokens nil)
        (setf tokens rest)
        (cond ((null source) (return tokens))
              ((eq :layer source) (multiple-value-bind (name rest) (%take-center-layer host tokens)
                                    (setf tokens rest layer (or name layer))))
              (t (%make-center-entity host (list source) nil '() layer)))))))

(defun %take-center-lines (host tokens layer)
  "(values SOURCES FLAGS REST LAYER) of the picks of two lines; NIL without both."
  (let ((sources '()) (picks '()))
    (loop until (= 2 (length sources))
          do (multiple-value-bind (source rest pick) (%take-center-source host tokens t)
               (setf tokens rest)
               (cond ((null source) (return-from %take-center-lines (values nil nil tokens layer)))
                     ((eq :layer source) (multiple-value-bind (name rest) (%take-center-layer host tokens)
                                           (setf tokens rest layer (or name layer))))
                     ((member source sources :test #'equal))
                     (t (push source sources) (push pick picks)))))
    (setf sources (nreverse sources) picks (nreverse picks))
    (let ((lines (loop for source in sources collect (apply #'%center-segment source))))
      (values sources (list (%way-from-crossing (first lines) (second lines) (first picks))
                            (%way-from-crossing (second lines) (first lines) (second picks)))
              tokens layer))))

(defun %cmd-centerline (host tokens)
  "CENTERLINE: two lines or straight segments of polylines."
  (multiple-value-bind (sources flags rest layer) (%take-center-lines host tokens (%center-layer host))
    (when sources (%make-center-entity host sources t flags layer))
    rest))

(defun %selected-centers (host tokens)
  "(values ((CENTER . INSERT) ...) REST) of the marks among what TOKENS select."
  (multiple-value-bind (entities rest) (%command-selection host tokens)
    (values (loop for entity in entities
                  for center = (%center-of-insert host entity) when center collect (cons center entity))
            rest)))

(defun %cmd-centerreset (host tokens)
  "CENTERRESET: the lines go beyond as CENTEREXE says now."
  (multiple-value-bind (centers rest) (%selected-centers host tokens)
    (let ((beyond (%num (%sysvar-value host "CENTEREXE" 3.5d0))) (*command-ucs* nil))
      (loop for (center . insert) in centers
            do (loop for (name) in (center-values center)
                     when (search "Overshoot" name) do (%put-center-value center name beyond))
               (unless (%refit-center host center insert)
                 (when (and (null (center-sources center)) (%redraw-alone host center insert)) (%note-entity-modified insert))
                 (%write-center host center))))
    rest))

(defun %cmd-centerdisassociate (host tokens)
  "CENTERDISASSOCIATE: what is selected follows nothing any more."
  (multiple-value-bind (centers rest) (%selected-centers host tokens)
    (loop for (center) in centers
          when (center-sources center)
            do (%drop-sources host center)
               (%put-center-value center "IsExplicitlyDeassociatived" 1.0d0)
               (%write-center host center))
    rest))

(defun %cmd-centerreassociate (host tokens)
  "CENTERREASSOCIATE: a mark and its circle or arc, or a centerline and its two lines."
  (let ((center nil) (insert nil))
    (loop until center
          do (when (or (null tokens) (equal "" (first tokens)) (%note-input-end (first tokens)))
               (return-from %cmd-centerreassociate (rest tokens)))
             (multiple-value-bind (entity pick rest) (%take-dimension-pick host tokens)
               (declare (ignore pick))
               (setf tokens rest insert entity center (and entity (%center-of-insert host entity)))))
    (multiple-value-bind (sources flags rest)
        (if (center-line-p center)
            (%take-center-lines host tokens nil)
            (multiple-value-bind (source rest) (%take-center-source host tokens nil)
              (values (and (consp source) (list source)) '() rest)))
      (when sources
        (when (center-sources center) (%drop-sources host center))
        (%attach-center host center sources)
        (when flags
          (setf (rest (assoc "EdgeRefDirectionEnding" (center-values center) :test #'equal)) flags))
        (let ((*command-ucs* nil))
          (%write-edge-parameters host center (%source-geometries host center))
          (%write-center host center)
          (%refit-center host center insert)))
      rest)))

(define-cador-command "CENTERMARK" '%cmd-centermark)
(define-cador-command "CENTERLINE" '%cmd-centerline)
(define-cador-command "CENTERRESET" '%cmd-centerreset)
(define-cador-command "CENTERDISASSOCIATE" '%cmd-centerdisassociate)
(define-cador-command "CENTERREASSOCIATE" '%cmd-centerreassociate)

;;; --- The variables -------------------------------------------------------------------------------------------------

(defun %center-variable-refused-p (host name value)
  "Whether SETVAR of NAME refuses VALUE: AutoCAD takes sizes of a cross and a gap that fit in the circle, and
linetypes that there are."
  (flet ((report (given) (clautolisp.autolisp-runtime:report-vendor-divergence
                          "setvar-value" "SETVAR" given "it is an error" "it is taken")
           (not (%bricscad-p))))
    (setf value (if (realp value) value (cador-string-of value)))
    (cond ((realp value) (and (string-equal "CENTERLTSCALE" name) (not (plusp value))))
          ((null value) nil)
          ((member name '("CENTERCROSSSIZE" "CENTERCROSSGAP") :test #'string-equal)
           (multiple-value-bind (number relative) (%size-expression value)
             (when (or (null number) (not (plusp number))
                       (and relative
                            (let ((sizes (loop for other in '("CENTERCROSSSIZE" "CENTERCROSSGAP")
                                               collect (if (string-equal other name) value
                                                           (%com-string (%sysvar-value host other "0.05x"))))))
                              (multiple-value-bind (size size-relative) (%size-expression (first sizes))
                                (multiple-value-bind (gap gap-relative) (%size-expression (second sizes))
                                  (> (+ (if size-relative (/ size 2) 0) (if (and gap gap-relative) gap 0))
                                     (+ 0.5d0 1d-9)))))))
               (report (format nil "~A ~S" name value)))))
          ((string-equal name "CENTERLTYPE")
           (unless (or (string= "." value) (cador-find-table-record host :ltype value) (%linetype-of-file-p value)
                       (member value '("Continuous" "ByLayer" "ByBlock") :test #'string-equal))
             (report (format nil "CENTERLTYPE ~S" value)))))))
