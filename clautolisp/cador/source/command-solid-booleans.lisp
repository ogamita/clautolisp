;;;; command-solid-booleans.lisp -- UNION, SUBTRACT, INTERSECT of solids and regions, SLICE, SECTION and -INTERFERE, and the
;;;; methods Boolean, SliceSolid, SectionSolid and CheckInterference.
;;;;
;;;; Measured on 2026-12-26 on AutoCAD 2022, BricsCAD V25 and V27 (probes/sunset/probe-solid-booleans.lsp, solid-booleans-*.scr):
;;;; the solid selected first keeps its name and layer, not its own colour, which goes to its faces, the others go away; what is left of nothing goes away too. AutoCAD
;;;; joins the solids that one subtracts from, BricsCAD leaves them apart. A solid that a plane cuts is what is on the side of the
;;;; normal of the plane, a copy of it the rest; SliceSolid has it the other way round. -INTERFERE draws on the current layer
;;;; on AutoCAD, on that of INTERFERELAYER on BricsCAD.

(in-package #:clautolisp.cador)

(defun %solids-in (entities)
  "((ENTITY . FACES) ...) of those of ENTITIES that are solids that can be read."
  (loop for entity in entities
        for faces = (and (%solid-p entity) (%solid-faces (entity-handle-data entity) t))
        when faces collect (cons entity faces)))

(defun %say-unknown-meeting (name)
  (%say "~A: the sides of these solids touch or meet in a way that clautolisp cannot follow: nothing is changed." name))

(defmacro with-known-meetings ((name) &body body)
  "The value of BODY; when it stops because two surfaces meet in a curve that is not known, the command NAME says so: NIL."
  `(handler-case (progn ,@body)
     (unknown-meeting () (%say-unknown-meeting ,name) nil)))

(defun %boxes-apart-p (one other)
  (destructuring-bind ((low high) (other-low other-high))
      (loop for faces in (list one other) collect (%box-of-points (mapcan #'%sface-box-points (copy-list faces))))
    (loop for a in low for b in high for c in other-low for d in other-high thereis (or (< (+ b 1d-6) c) (< (+ d 1d-6) a)))))

(defun %solids-together (one other operation)
  "%COMBINED-SOLIDS, or an UNKNOWN-MEETING when it cannot tell."
  ;; what is far apart stays as it is, one after the other
  (when (and (eq :union operation)
             (let ((shells (%shells-of-faces one)) (others (%shells-of-faces other)))
               (loop for shell in shells always (loop for more in others always (%boxes-apart-p shell more)))))
    (return-from %solids-together (append one other)))
  (multiple-value-bind (faces none) (%combined-solids one other operation)
    (cond (faces) (none nil) (t (error 'unknown-meeting)))))

(defun %put-solid-faces (data faces) (clautolisp.drawing:with-acis-lines data (%body-lines faces)))

(defun %change-solid (entity faces &key together)
  "ENTITY is the solid of FACES now; it has no colour of its own any more when it was put TOGETHER with another one."
  (setf (entity-handle-data entity)
        (%put-solid-faces (if together (%without-own-colour (entity-handle-data entity)) (entity-handle-data entity)) faces))
  (%note-entity-modified entity))

(defun %solid-of-rest (host entity faces)
  "A new solid of FACES that looks like ENTITY."
  (let ((new (%clone-entity-with-run host entity :signal nil)))
    (setf (entity-handle-data new) (%put-solid-faces (entity-handle-data new) faces))
    (%signal-entity-appended new)
    new))

(defun %combine-solids (host solids others operation)
  "Make the first of SOLIDS what all of them, less or in common with OTHERS, are; the rest go away. A null result: it too."
  (destructuring-bind ((first . faces) . rest) solids
    (loop for (nil . more) in rest
          while faces do (setf faces (%solids-together faces more (if (eq operation :intersect) :intersect :union))))
    (loop for (nil . more) in others while faces do (setf faces (%solids-together faces more :subtract)))
    (loop for (entity) in (append rest others) do (%erase-entity-and-run host entity))
    (cond (faces (%change-solid first faces :together t))
          (t (%region-notice host "Null solid created - deleted.")
             (%erase-entity-and-run host first)))
    faces))

;;; --- UNION, SUBTRACT, INTERSECT -----------------------------------------------------------------------------------

(defun %cmd-combine (host tokens operation name)
  (multiple-value-bind (entities rest) (%command-selection host tokens :groups :single)
    (unless (%input-ended-early-p)
      (let* ((solids (%solids-in entities)) (sheets (funcall '%sheets-in entities)) (regions (%regions-in entities)) (mixed (and solids regions (eq operation :intersect))) (plane (rest (first regions)))
             (same (remove-if-not (lambda (region) (%coplanar-p plane (rest region))) regions))
             (solids-p (rest solids))
             (regions-p (and (rest same) (or (eq operation :union) (= (length same) (length regions))))))
        (when mixed
          (%report-edit-option "a region and a solid in INTERSECT" "the solids and the regions are intersected apart from each other"
                               "the part of the region in the solids becomes a surface, or nothing changes when there is none")
          (when (%command-bricscad-p)
            (%region-notice host "INTERSECT: clautolisp makes no surfaces: nothing is changed.")
            (return-from %cmd-combine rest)))
        (when (and sheets (with-known-meetings (name) (funcall '%combine-sheets host solids sheets operation)))
          (setf solids-p nil))
        (unless (or solids-p regions-p sheets)
          (%region-notice host "At least 2 solids, surfaces, or coplanar regions must be selected."))
        (when solids-p (with-known-meetings (name) (%combine-solids host solids '() operation)))
        (when regions-p (%combine-regions host same '() operation))))
    rest))

(defun %cmd-union (host tokens)
  "UNION: solids and regions; each kind is joined for itself."
  (%cmd-combine host tokens :union "UNION"))
(defun %cmd-intersect (host tokens)
  "INTERSECT: solids and regions; each kind is intersected for itself."
  (%cmd-combine host tokens :intersect "INTERSECT"))

(defun %subtract-solids (host from off)
  (cond ((null (rest from)) (%combine-solids host from off :subtract))
        (t (%report-edit-option "several solids to subtract from" "they become one" "each stays for itself")
           (if (%command-bricscad-p)
               ;; first what is left of each, so that nothing is changed when one is not known
               (let ((left (loop for (nil . faces) in from
                                 collect (progn (loop for (nil . more) in off while faces do (setf faces (%solids-together faces more :subtract))) faces))))
                 (loop for (entity) in off do (%erase-entity-and-run host entity))
                 (loop for (entity) in from for faces in left
                       do (if faces (%change-solid entity faces :together t) (%erase-entity-and-run host entity))))
               (%combine-solids host from off :subtract)))))

(defun %cmd-subtract (host tokens)
  "SUBTRACT: the solids and regions to subtract from, then those to subtract."
  (multiple-value-bind (entities rest) (%command-selection host tokens :groups :single)
    (let ((solids (%solids-in entities)) (from (%regions-in entities)) (sheets (funcall '%sheets-in entities)))
      (cond ((%input-ended-early-p) rest)
            ((not (or solids from sheets)) (%region-notice host "No solids, surfaces, or regions selected.") rest)
            (t (multiple-value-bind (more rest) (%command-selection host rest :groups :single)
                 (let* ((more (remove-if (lambda (entity) (member entity entities)) more)) (plane (rest (first from)))
                        (solids-off (and (or solids sheets) (%solids-in more))) (sheets-off (and sheets (funcall '%sheets-in more)))
                        (off (and from (remove-if-not (lambda (region) (%coplanar-p plane (rest region))) (%regions-in more))))
                        (from (remove-if-not (lambda (region) (%coplanar-p plane (rest region))) from)))
                   (unless (%input-ended-early-p)
                     (unless (or solids-off off sheets-off) (%region-notice host "No solids, surfaces, or regions selected."))
                     (when (or sheets-off (and sheets solids-off))
                       (with-known-meetings ("SUBTRACT") (funcall '%subtract-from-sheets host sheets solids-off sheets-off)))
                     (when (and solids solids-off) (with-known-meetings ("SUBTRACT") (%subtract-solids host solids solids-off)))
                     (when off (%combine-regions host from off :subtract))))
                 rest))))))

(define-cador-command "UNION" '%cmd-union)
(define-cador-command "SUBTRACT" '%cmd-subtract)
(define-cador-command "INTERSECT" '%cmd-intersect)

;;; --- SLICE and SECTION --------------------------------------------------------------------------------------------

(defun %plane-of-object (host name entity)
  "(values POINT NORMAL) of the plane of ENTITY, or NIL when it has none."
  (if (member (%entity-type entity) '("CIRCLE" "ARC" "ELLIPSE" "LWPOLYLINE" "POLYLINE" "REGION") :test #'string=)
      (if (%region-p entity)
          (let ((face (first (%region-faces (entity-handle-data entity)))))
            (and face (values (redge-from (first (first (rface-loops face)))) (rface-normal face))))
          (multiple-value-bind (origin x y) (%ucs-of-entity host entity nil)
            (values origin (%vunit (%cross-product x y)))))
      (progn (%region-notice host "~A: the object must be a circle, an arc, an ellipse, a 2D polyline or a region." name) nil)))

(defun %take-plane (host tokens name)
  "(values POINT NORMAL REST) of the plane that SLICE and SECTION read; NIL when it is not there. SLICE takes two points for a plane
through them along the z axis, SECTION three."
  (let ((origin nil) (normal nil) (frame (%ucs-frame host)) (slice (string= name "SLICE")))
    (let ((z (%cross-product (second frame) (third frame))))
      (setf tokens
            (with-solid-input (tokens)
              (labels ((base () (if (equal "" (first tokens)) (progn (pop tokens) (first frame)) (point)))
                       (through (normal-of) (setf origin (base) normal normal-of))
                       (three () (let* ((from (point)) (to (point)) (beside (point))) (setf origin from normal (%cross-product (%v- to from) (%v- beside from))))))
                (cond ((option "xy") (through z))
                      ((option "yz") (through (second frame)))
                      ((option "zx") (through (third frame)))
                      ((option "z" "zaxis") (let ((from (point))) (setf normal (%v- (point) from) origin from)))
                      ((option "v" "view") (through (%3d (host-getvar host "VIEWDIR"))))
                      ((option "o" "object" "e" "entity")
                       (multiple-value-bind (entity at rest) (%take-pick host tokens)
                         (declare (ignore at))
                         (unless entity (stop))
                         (setf tokens rest)
                         (multiple-value-setq (origin normal) (%plane-of-object host name entity))))
                      ((or (option "3" "3points") (equal "" (first tokens))) (when (equal "" (first tokens)) (pop tokens)) (three))
                      (slice (let ((from (point))) (setf normal (%cross-product (%v- (point) from) z) origin from)))
                      (t (three)))))))
    (if (and origin normal (< 1d-9 (%vlen normal)))
        (values origin (%vunit normal) tokens)
        (values nil nil tokens))))

(defun %sliced-solid (faces origin normal)
  "(values ABOVE BELOW): the faces of the solid on both sides of a plane, one of them NIL when it does not cut the solid."
  (let ((above (multiple-value-list (%solid-beside-plane faces origin normal))) (below (multiple-value-list (%solid-beside-plane faces origin (%v* -1 normal)))))
    (unless (and (or (first above) (second above)) (or (first below) (second below))) (error 'unknown-meeting))
    (values (first above) (first below))))

(defun %cut-by-sheet (host solids sheets sheet tokens)
  "SLICE by the surface of the faces SHEET: the part at its back stays the object, the one before it is new. Then Both, or the part that
stays is picked."
  (let ((side nil))
    (cond ((or (null tokens) (%input-ended-early-p)) (return-from %cut-by-sheet tokens))
          ((%command-option-p (first tokens) "b" "both") (pop tokens))
          ((equal "" (first tokens)) (pop tokens))
          (t (multiple-value-bind (entity at rest) (%take-pick host tokens)
               (setf tokens rest)
               ;; by its name it is the one that stays
               (when entity (setf side (if (consp at) (%3d at) :behind)))
               (unless entity (return-from %cut-by-sheet tokens)))))
    (when (%input-ended-early-p) (return-from %cut-by-sheet tokens))
    (loop for (entity . parts) in (with-known-meetings ("SLICE")
                                    (append (loop for (entity . faces) in solids collect (list* entity :solid (multiple-value-list (funcall '%solid-by-sheet faces sheet))))
                                            (loop for (entity . faces) in sheets collect (list* entity :sheet (multiple-value-list (funcall '%sheet-by-sheet faces sheet))))))
          do (destructuring-bind (kind behind &optional before) parts
               (cond ((null before) (%region-notice host "The surface does not cut the selected object."))
                     ((eq kind :sheet)
                      (funcall '%put-sheet-parts host entity (cond ((null side) (list behind before)) ((and (consp side) (%nearer-to-edges-p side before behind)) (list before)) (t (list behind)))))
                     ((null side) (%change-solid entity behind) (%solid-of-rest host entity before))
                     (t (%change-solid entity (if (and (consp side) (%nearer-to-edges-p side before behind)) before behind))))))
    tokens))

(defun %nearer-to-edges-p (point one other)
  "Whether POINT is nearer to the edges of the faces ONE than to those of OTHER."
  (flet ((far (faces) (loop for face in faces minimize (loop for loop in (sface-loops face) minimize (loop for edge in loop minimize (nth-value 1 (%nearest-part edge point)))))))
    (< (far one) (far other))))

(defun %cmd-slice (host tokens)
  "SLICE: solids and surfaces, the plane or a surface, then a point on the side that stays, or Both."
  (multiple-value-bind (entities tokens) (%command-selection host tokens :groups :single)
    (let ((solids (%solids-in entities)) (sheets (funcall '%sheets-in entities)))
      (cond
        ((%input-ended-early-p) tokens)
        ((not (or solids sheets)) (%region-notice host "No solids or surfaces selected.") tokens)
        ((%command-option-p (first tokens) "s" "surface")
         (multiple-value-bind (entity at rest) (%take-pick host (rest tokens))
           (declare (ignore at))
           (let ((sheet (and entity (rest (first (funcall '%sheets-in (list entity)))))))
             (cond ((%input-ended-early-p) rest)
                   ((null sheet) (%region-notice host "SLICE: a surface must be selected.") rest)
                   (t (%cut-by-sheet host solids sheets sheet rest))))))
        (t
         (multiple-value-bind (origin normal tokens) (%take-plane host tokens "SLICE")
           (if (null origin)
               tokens
               (with-solid-input (tokens)
                 (let ((side (unless (or (option "b" "both") (and (equal "" (first tokens)) (progn (pop tokens) t)))
                               (when sheets
                                 (%report-edit-option "SLICE of a surface" "one picks the part that stays" "a point tells the side that stays")
                                 (unless (%command-bricscad-p)
                                   (multiple-value-bind (entity at rest) (%take-pick host tokens)
                                     (setf tokens rest)
                                     (unless entity (stop))
                                     (setf tokens (if (consp at) (cons at tokens) (cons (%v+ origin normal) tokens))))))
                               (loop (let ((up (%dot-product normal (%v- (point) origin))))
                                       (if (< (abs up) 1d-9)
                                           (%region-notice host "The point must not be on the slicing plane.")
                                           (return (if (plusp up) :above :below))))))))
                   (with-known-meetings ("SLICE")
                     (loop for (entity above below) in (loop for (entity . faces) in solids
                                                             collect (cons entity (multiple-value-list (%sliced-solid faces origin normal))))
                           do (cond ((not (and above below)) (%region-notice host "The slicing plane does not cut the selected solid."))
                                    (t (%change-solid entity (if (eq side :below) below above))
                                       (unless side (%solid-of-rest host entity below)))))
                     (loop for (entity . faces) in sheets
                           do (unless (funcall '%slice-sheet host entity faces origin normal side)
                                (%region-notice host "The slicing plane does not cut the selected surface.")))))))))))))

(defun %solid-section-at (faces origin normal)
  "%SOLID-SECTION, also of a side of the solid that is in the plane: then :SIDE is the third value."
  (multiple-value-bind (cut none) (%solid-section faces origin normal)
    (cond (cut)
          ((not none) (error 'unknown-meeting))
          (t (multiple-value-bind (cut none) (%solid-section faces origin (%v* -1 normal))
               (cond (cut (values cut nil :side)) (none nil) (t (error 'unknown-meeting))))))))

(defun %turned-region (faces)
  (mapcar (lambda (face) (make-region-face :normal (%v* -1 (rface-normal face)) :loops (mapcar #'%reversed-loop (rface-loops face)))) faces))

(defun %with-normal (faces normal) (if (minusp (%dot-product normal (rface-normal (first faces)))) (%turned-region faces) faces))

(defun %cmd-section (host tokens)
  "SECTION: solids and the plane; a region of each solid in it, on the current layer."
  (multiple-value-bind (entities tokens) (%command-selection host tokens :groups :single)
    (let ((solids (%solids-in entities)))
      (cond
        ((%input-ended-early-p) tokens)
        ((null solids) (%region-notice host "No solids selected.") tokens)
        (t (multiple-value-bind (origin normal tokens) (%take-plane host tokens "SECTION")
             (when origin
               (with-known-meetings ("SECTION")
                 (dolist (cut (loop for (nil . faces) in solids collect (%solid-section-at faces origin normal)))
                   (if cut
                       (%host-add-entity host (%region-data host (%with-normal cut normal)) 'command)
                       (%region-notice host "The section plane does not cut the selected solid.")))))
             tokens))))))

(define-cador-command "SLICE" '%cmd-slice)
(define-cador-command "SECTION" '%cmd-section)

;;; --- -INTERFERE ---------------------------------------------------------------------------------------------------

(defun %cmd-interfere (host tokens)
  "-INTERFERE: a set of solids, a second one or RETURN; then whether what two of them have in common becomes a solid."
  (multiple-value-bind (entities tokens) (%command-selection host tokens :groups :single)
    (if (%input-ended-early-p)
        tokens
        (multiple-value-bind (more tokens) (if (%command-option-p (first tokens) "k" "check") (values '() (rest tokens)) (%command-selection host tokens :groups :single))
          (let ((first (%solids-in entities)) (second (%solids-in (remove-if (lambda (entity) (member entity entities)) more))))
            (if (or (%input-ended-early-p) (null first))
                tokens
                (with-solid-input (tokens)
                  (let ((common (with-known-meetings ("-INTERFERE")
                                  (loop for (one . others) on first
                                        append (loop for other in (or second others)
                                                     for faces = (%solids-together (rest one) (rest other) :intersect)
                                                     when faces collect faces)))))
                    (cond ((null common) (%region-notice host "Solids do not interfere."))
                          ((case (%yes-or-no (first tokens)) (:yes (pop tokens) t) (:no (pop tokens) nil)
                             (t (if (equal "" (first tokens)) (progn (pop tokens) (%command-bricscad-p)) (stop))))
                           (let ((layer (or (%sysvar-value host "INTERFERELAYER" nil) "Interferences")) (current (%current-layer-name host)))
                             (unless (string-equal layer current)
                               (%report-edit-option "-INTERFERE" "the new solids are on the current layer" "they are on the layer of INTERFERELAYER"))
                             (when (%command-bricscad-p) (%ensure-layer host layer) (setf current layer))
                             (dolist (faces common)
                               (%host-add-entity host (%put-group (%solid-data host faces) 8 current) 'command)))))))))))))

(define-cador-command "-INTERFERE" '%cmd-interfere)

;;; --- ActiveX ------------------------------------------------------------------------------------------------------

(defmacro with-known-meetings-in-method ((method) &body body)
  `(handler-case (progn ,@body)
     (unknown-meeting () (%automation-error "Automation Error. ~A: the sides of these solids touch or meet in a way that clautolisp cannot follow" ,method))))

(defun %faces-of-solid-or-error (entity method)
  (or (%solid-faces (entity-handle-data entity) t) (%automation-error "Automation Error. ~A: the ACIS data of a solid has something that clautolisp does not know" method)))

(defun %other-entity (host object method)
  (let ((handle (ignore-errors (%vla-handle host object))))
    (or (and handle (cador-find-entity-by-handle host handle)) (%invalid-argument method "object"))))

(defun %entity-boolean (host entity operation other)
  "Boolean: OPERATION is 0 a union, 1 what is in both, 2 a subtraction. OTHER goes away."
  (let ((kind (or (cdr (assoc (%com-integer-argument operation "Boolean") '((0 . :union) (1 . :intersect) (2 . :subtract))))
                  (%invalid-argument "Boolean" "operation")))
        (second (%other-entity host other "Boolean")))
    (cond
      ((or (eq entity second) (not (eq (entity-handle-kind entity) (entity-handle-kind second))))
       (%automation-error "Automation Error. Boolean: two solids, or two regions in one plane, are needed"))
      ((%solid-p entity)
       (let ((one (cons entity (%faces-of-solid-or-error entity "Boolean"))) (two (cons second (%faces-of-solid-or-error second "Boolean"))))
         (with-known-meetings-in-method ("Boolean")
           (if (eq kind :subtract) (%combine-solids host (list one) (list two) kind) (%combine-solids host (list one two) '() kind)))))
      (t
       (let ((one (first (%regions-in (list entity)))) (two (first (%regions-in (list second)))))
         (unless (and one two (%coplanar-p (rest one) (rest two)))
           (%automation-error "Automation Error. Boolean: two regions in one plane are needed"))
         (if (eq kind :subtract) (%combine-regions host (list one) (list two) kind) (%combine-regions host (list one two) '() kind)))))
    nil))

(define-condition points-on-a-line (error) () (:documentation "The three points of a plane are on a line."))

(defun %plane-through (method &rest points)
  "(values POINT NORMAL) of the plane through three POINTS."
  (destructuring-bind (from to beside) (mapcar (lambda (point) (%point-argument point method)) points)
    (let ((normal (%cross-product (%v- to from) (%v- beside from))))
      (when (< (%vlen normal) 1d-9) (error 'points-on-a-line))
      (values from (%vunit normal)))))

(defun %slice-solid (host entity one two three negative)
  "SliceSolid: ENTITY is what is under the plane of three points; what is above it is a new solid when NEGATIVE is true."
  (multiple-value-bind (origin normal negative)
      (handler-case (let ((negative (or (eq negative t) (%truth-argument negative "SliceSolid"))))
                      (multiple-value-bind (origin normal) (%plane-through "SliceSolid" one two three) (values origin normal negative)))
        ;; three points on a line cut nothing
        (points-on-a-line () (return-from %slice-solid nil)))
    (multiple-value-bind (above below) (with-known-meetings-in-method ("SliceSolid") (%sliced-solid (%faces-of-solid-or-error entity "SliceSolid") origin normal))
      (when (and above below)
        (let ((new (when negative (%solid-of-rest host entity above))))
          (%change-solid entity below)
          (and new (%entity-vla host new)))))))

(defun %section-solid (host entity one two three)
  "SectionSolid: the region of ENTITY in the plane of three points, on the current layer."
  (multiple-value-bind (origin normal)
      (handler-case (%plane-through "SectionSolid" one two three)
        (points-on-a-line ()
          (%report-drawing-option "SectionSolid with three points on a line" "an error" "nil")
          (if (%bricscad-p) (return-from %section-solid nil) (%invalid-argument "SectionSolid" "points"))))
    (multiple-value-bind (cut none side)
        (with-known-meetings-in-method ("SectionSolid") (%solid-section-at (%faces-of-solid-or-error entity "SectionSolid") origin normal))
      (declare (ignore none))
      (when cut
        (let ((normal (if (and side (eq :autocad (%current-product))) normal (%v* -1 normal))))
          (%entity-vla host (nth-value 0 (%host-add-entity host (%region-data host (%with-normal cut normal)) 'add-entity))))))))

(defun %check-interference (host entity other create)
  "CheckInterference: (WHETHER SOLID), whether ENTITY and OTHER have something in common, and that as a solid when CREATE is true."
  (let* ((second (%other-entity host other "CheckInterference")) (create (or (eq create t) (%truth-argument create "CheckInterference")))
         (faces (with-known-meetings-in-method ("CheckInterference")
                  (%solids-together (%faces-of-solid-or-error entity "CheckInterference") (%faces-of-solid-or-error second "CheckInterference") :intersect))))
    (list (%com-boolean-out (and faces t))
          (when (and faces create)
            (%entity-vla host (nth-value 0 (%host-add-entity host (%solid-data host faces) 'add-entity)))))))
