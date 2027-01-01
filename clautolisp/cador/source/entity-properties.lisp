;;;; entity-properties.lisp -- the ActiveX properties of the entities, but those of the
;;;; dimensions and the leaders (activex-emulation-2, slice 6).
;;;; Measured in AutoCAD 2022, BricsCAD V25.2 and V27.1: probes/sunset/probe-activex-step2j.lsp
;;;; (reading), -step2k.lsp (setting) and -step2l.lsp.

(in-package #:clautolisp.cador)

;;; --- The table --------------------------------------------------------------------------

(defvar *entity-properties* (make-hash-table :test 'equalp)
  "Name -> ((CLASSES GETTER PUTTER)...). GETTER takes the host, the entity and its groups;
PUTTER takes the new value too, and returns the new groups, or NIL when nothing changes; it
is NIL for a property that cannot be set. The properties of vlax-api.lisp are looked for
after these.")

(defun %register-entity-property (name classes getter putter)
  (let ((entry (find classes (gethash name *entity-properties*) :key #'first :test #'equal)))
    (if entry
        (setf (rest entry) (list getter putter))
        (push (list classes getter putter) (gethash name *entity-properties*)))
    name))

(defmacro define-entity-property (name classes &key get put)
  "The property NAME of the entities of CLASSES (see %ENTITY-CLASSES). In GET and PUT, HOST,
ENTITY, DATA (the groups of the entity), NAME, and in PUT VALUE, are bound."
  `(%register-entity-property
    ,name ',classes
    (lambda (host entity data &aux (name ,name))
      (declare (ignorable host entity data name))
      ,get)
    ,(and put
          `(lambda (host entity data value &aux (name ,name))
             (declare (ignorable host entity data name value))
             ,put))))

(defparameter *not-graphical-kinds*
  '(:dictionary :xrecord :group :dictionaryvar :layout :material :mlinestyle :mleaderstyle
    :tablestyle :visualstyle :scale :sun :acdbplaceholder :acdbdictionarywdflt :plotsettings
    :sortentstable :field :fieldlist :imagedef :imagedef_reactor :section_settings :section_manager)
  "The kinds of the objects that are not in a block.")

(defun %graphical-object-p (entity) (not (member (entity-handle-kind entity) *not-graphical-kinds*)))

(defun %entity-classes (entity)
  "What the CLASSES of a property name: the kind of ENTITY, :GRAPHICAL, and for the kinds
with several ObjectNames, :MINSERT, :POLYLINE-2D, :POLYLINE-3D, :POLYGON-MESH, :POLYFACE-MESH or the
ObjectName."
  (let* ((kind (entity-handle-kind entity)) (classes (list kind)))
    (when (%graphical-object-p entity) (push :graphical classes))
    (case kind
      (:insert (when (%minsert-p entity) (push :minsert classes)))
      (:polyline (let ((flags (or (%entity-group-value entity 70) 0)))
                   (cond ((logtest 8 flags) (push :polyline-3d classes))
                         ((logtest 16 flags) (push :polygon-mesh classes))
                         ((logtest 64 flags) (push :polyface-mesh classes))
                         (t (push :polyline-2d classes)))))
      ((:dimension :arc_dimension :large_radial_dimension)
       (push (%dimension-class (entity-handle-data entity)) classes)))
    classes))

(defparameter *autocad-only-properties*
  '("SplineFrame" "SplineMethod" "KnotParameterization" "Closed2" "Degree2" "SubUnitsFactor" "SubUnitsSuffix" "AltSubUnitsFactor" "AltSubUnitsSuffix"
    "DimConstrDesc" "DimConstrExpression" "DimConstrName" "DimConstrValue" "DimConstrForm" "DimConstrReference" "DimTxtDirection"
    "WireframeType" "MaintainAssociativity" "ShowAssociativity" "StartSmoothContinuity" "EndSmoothContinuity" "StartSmoothMagnitude" "EndSmoothMagnitude" "Periodic"
    "Smoothness" "VertexCount" "FaceCount")
  "The properties the entities do not have on BricsCAD.")

(defparameter *autocad-only-style-properties* '("TextAttachmentDirection" "TextTopAttachmentType" "TextBottomAttachmentType")
  "Those that a multileader style does not have there, but a multileader has.")

(defparameter *members-not-there*
  '((:polyline-3d "Area" "Thickness")
    (:polygon-mesh "Area" "Closed" "Length" "Thickness")
    (:polyface-mesh "Area" "Closed" "Length" "Thickness"))
  "Class -> the properties that other entities of the same kind have, and it has not.")

(defun %member-not-there-p (entity name)
  "Whether ENTITY has no property NAME in spite of its kind: see *MEMBERS-NOT-THERE*. Path is of external references alone."
  (or (loop with classes = (%entity-classes entity)
            for (class . names) in *members-not-there*
              thereis (and (member class classes) (member name names :test #'string-equal)))
      ;; measured: a mesh of BricsCAD has neither these nor Smoothness, VertexCount, FaceCount
      (and (eq :mesh (entity-handle-kind entity)) (%bricscad-p) (string-equal name "Coordinates"))
      ;; measured: a multiline style of AutoCAD has no members of its own
      (and (eq :mlinestyle (entity-handle-kind entity)) (eq :autocad (%current-product)) (member name '("Name" "Description") :test #'string-equal))
      (and (string-equal name "Path") (eq :insert (entity-handle-kind entity))
           (let ((host (clautolisp.autolisp-runtime:current-evaluation-host)))
             ;; BricsCAD gives an empty string all the same
             (and (typep host 'cador) (not (%bricscad-p))
                  (not (funcall '%external-reference-p host (%entity-group-value entity 2))))))))

(defun %entity-property (entity name)
  "The (CLASSES GETTER PUTTER) of the property NAME of ENTITY, or NIL."
  (let ((entries (and (not (%member-not-there-p entity name))
                      (not (and (or (member name *autocad-only-properties* :test #'string-equal)
                                    (and (eq :mleaderstyle (entity-handle-kind entity))
                                         (member name *autocad-only-style-properties* :test #'string-equal)))
                                (%bricscad-p)))
                      (gethash name *entity-properties*))))
    (and entries
         (let* ((classes (%entity-classes entity))
                (row (find-if (lambda (entry) (intersection (first entry) classes :test #'equal))
                              entries)))
           ;; a radius with a jog has no extension lines; BricsCAD shows what they would be
           (if (and row (member :large_radial_dimension classes)
                    (eql 0 (search "ExtensionLine" name :test #'char-equal)))
               (and (%bricscad-p) (list (first row) (second row) nil))
               row)))))

(defun %get-entity-property (host entity row)
  (funcall (second row) host entity (entity-handle-data entity)))

(defun %put-entity-property (host entity row name value)
  (unless (third row)
    (clautolisp.autolisp-runtime:signal-autolisp-runtime-error
     :com-read-only-property "VLA-OBJECT property ~A is read-only." name))
  (let ((new (funcall (third row) host entity (entity-handle-data entity) value)))
    ;; BricsCAD: a property given the value it has is no change
    (when (and new (not (and (%bricscad-p) (equal new (entity-handle-data entity)))))
      (setf (entity-handle-data entity) new)
      (unless (string-equal name "InsertionPoint") (%realign-text entity))
      (%note-entity-modified entity))
    value))

;;; --- Values -----------------------------------------------------------------------------

(defun %refuse-value (name value)
  (clautolisp.autolisp-runtime:signal-autolisp-runtime-error
   :invalid-com-property-value "Property ~A does not take ~S." name value))

(defun %real-value (value name &key above from to)
  "VALUE as a double: more than ABOVE, at least FROM, at most TO."
  (let ((number (%com-plain value)))
    (unless (and (realp number) (or (null above) (> number above)) (or (null from) (>= number from))
                 (or (null to) (<= number to)))
      (%refuse-value name value))
    (coerce number 'double-float)))

(defun %integer-value (value name &optional from to)
  (let ((number (%com-plain value)))
    (unless (and (integerp number) (or (null from) (<= from number)) (or (null to) (<= number to)))
      (%refuse-value name value))
    number))

(defun %string-value (value name)
  (let ((string (%com-string value)))
    (if (stringp string) string (%refuse-value name value))))

(defun %point-value (value name) (%3d (%unwrap-com-point value name)))

(defun %point-values (value name size)
  "The points of SIZE coordinates in the array VALUE."
  (let ((numbers (%unwrap-com-point value name)))
    (unless (and numbers (zerop (mod (length numbers) size))) (%refuse-value name value))
    (loop for rest on numbers by (lambda (list) (nthcdr size list))
          collect (subseq rest 0 size))))

(defun %points-variant (points) (%wrap-com-point (apply #'append points)))

(defun %refuse-unless-bricscad (name value)
  "What AutoCAD refuses and BricsCAD does not do."
  (if (%bricscad-p) nil (%refuse-value name value)))

(defun %turn (angle)
  "ANGLE in [0, 2 pi)."
  (let ((angle (%num angle))) (if (and (<= 0 angle) (< angle (* 2 pi))) angle (mod angle (* 2 pi)))))

(defun %put-groups (data &rest codes-and-values)
  (loop for (code value) on codes-and-values by #'cddr
        do (setf data (%put-group data code value)))
  data)

(defun %drop-groups (data &rest codes)
  (remove-if (lambda (pair) (and (consp pair) (member (car pair) codes))) data))

(defun %flag-value (data code bit) (logtest bit (or (%group data code) 0)))

(defun %put-flag (data code bit on)
  (let ((flags (or (%group data code) 0)))
    (%put-group data code (if on (logior flags bit) (logandc2 flags bit)))))

;;; --- Points of the drawing and of the plane of an entity ----------------------------------

(defun %own-axes (data)
  "The axes of the plane of the entity DATA, or NIL when they are those of the drawing."
  (let ((normal (%3d (%group data 210 '(0 0 1)))))
    (and (not (equal normal '(0.0d0 0.0d0 1.0d0))) (plusp (%vlen normal)) (%plane-axes normal))))

(defun %drawing-point (data point)
  (let ((axes (%own-axes data)) (point (%3d (or point '(0 0 0)))))
    (if axes (%tidy (%plane->world axes point)) point)))

(defun %own-point (data point)
  (let ((axes (%own-axes data))) (if axes (%world->plane axes point) point)))

(defun %point-variant (point) (%wrap-com-point (%3d (or point '(0 0 0)))))

;;; --- Every entity ------------------------------------------------------------------------

(define-entity-property "LinetypeScale" (:graphical)
  :get (%num (%group (%without-sweep-scale data) 48 1.0d0))
  :put (%with-linetype-scale data (%real-value value name :from (if (%bricscad-p) nil 0))))

(defparameter *line-weights*
  '(-3 -2 -1 0 5 9 13 15 18 20 25 30 35 40 50 53 60 70 80 90 100 106 120 140 158 200 211))

(define-entity-property "Lineweight" (:graphical)
  :get (%group data 370 -1)
  :put (let ((weight (%integer-value value name)))
         (if (member weight *line-weights*)
             (%put-group data 370 weight)
             (%refuse-unless-bricscad name value))))

(define-entity-property "Color" (:graphical)
  :get (%group data 62 256)
  :put (let ((index (%integer-value value name 0 256)))
         (%put-group (%drop-groups data 420 430) 62 index)))

(defun %color-of (host index rgb)
  "A new AcCmColor: the true colour RGB, whose nearest is INDEX, or the colour INDEX."
  (let ((color (%make-accmcolor host)))
    (if (integerp rgb)
        (%accmcolor-set color +color-method-by-rgb+ index (ldb (byte 8 16) rgb)
                        (ldb (byte 8 8) rgb) (ldb (byte 8 0) rgb))
        (%accmcolor-set-index color index))
    color))

(defun %color-properties (host value name)
  "The property table of the AcCmColor VALUE."
  (let ((color (resolve-vla-object host value 'vlax-put-property)))
    (unless (%accmcolor-p color) (%refuse-value name value))
    (cador-com-object-properties color)))

(defun %color-rgb (properties)
  "The packed true colour of an AcCmColor, or NIL when it is one of the palette."
  (and (eql (gethash "ColorMethod" properties) +color-method-by-rgb+)
       (logior (ash (gethash "Red" properties) 16) (ash (gethash "Green" properties) 8)
               (gethash "Blue" properties))))

(define-entity-property "TrueColor" (:graphical)
  :get (let* ((color (%color-of host (%group data 62 256) (%group data 420))) (names (%com-string (%group data 430)))
              (mark (and (stringp names) (position #\$ names))) (properties (cador-com-object-properties color)))
         (when mark
           (setf (gethash "BookName" properties) (%al-string (subseq names 0 mark))
                 (gethash "ColorName" properties) (%al-string (subseq names (1+ mark)))))
         (com-object->vla color))
  :put (let* ((color (%color-properties host value name)) (rgb (%color-rgb color))
              (data (%put-group (%drop-groups data 420 430) 62 (gethash "ColorIndex" color))))
         (if rgb
             (let ((data (%put-group data 420 rgb)) (book (%com-string (gethash "BookName" color)))
                   (shade (%com-string (gethash "ColorName" color))))
               (if (or (equal book "") (equal shade "")) data (%put-group data 430 (format nil "~A$~A" book shade))))
             data)))

(defconstant +transparency-by-block+ #x1000000)
(defconstant +transparency-of-value+ #x2000000)

(define-entity-property "EntityTransparency" (:graphical)
  :get (let ((group (%group data 440)))
         (%al-string (cond ((null group) "ByLayer")
                           ((logtest +transparency-of-value+ group)
                            (format nil "~D" (round (* 100 (- 255 (ldb (byte 8 0) group))) 255)))
                           ((logtest +transparency-by-block+ group) "ByBlock")
                           (t "ByLayer"))))
  ;; a percentage to 90 is the opacity in 255ths; another text changes nothing
  :put (let* ((text (string-trim " " (%string-value value name)))
              (percent (and (plusp (length text)) (every #'digit-char-p text)
                            (parse-integer text))))
         (cond ((string-equal text "ByLayer") (%drop-groups data 440))
               ((string-equal text "ByBlock") (%put-group data 440 +transparency-by-block+))
               ((and percent (<= percent 90))
                (%put-group data 440 (%transparency-group percent))))))

(defun %materials (host)
  "The (NAME . HANDLE) entries of the materials of the drawing."
  (let* ((drawing (cador-active-drawing host))
         (root (clautolisp.drawing:entity-handle-id (%ensure-root-dictionary host)))
         (dictionary (clautolisp.drawing:dictionary-member-handle drawing root "ACAD_MATERIAL")))
    (and dictionary (%dictionary-entries host dictionary))))

(define-entity-property "Material" (:graphical)
  :get (let ((handle (%group data 347)))
         (%al-string (or (and (stringp handle)
                              (car (rassoc handle (%materials host) :test #'equalp)))
                         "ByLayer")))
  :put (let* ((text (%string-value value name))
              (entry (assoc text (%materials host) :test #'string-equal)))
         (cond ((string-equal text "ByLayer") (%drop-groups data 347))
               (entry (%put-group data 347 (cdr entry)))
               (t (%refuse-value name value)))))

(define-entity-property "PlotStyleName" (:graphical)
  ;; the drawings here have colour-dependent plot styles
  :get (%al-string "ByLayer")
  :put (if (string-equal (%string-value value name) "ByLayer")
           (%refuse-unless-bricscad name value)
           (%refuse-value name value)))

(define-entity-property "EntityName" (:graphical)
  :get (%al-string (%entity-object-name entity)))

(defparameter *entity-type-numbers*
  '(("AcDbFace" . 1) ("AcDb3dPolyline" . 2) ("AcDb3dSolid" . 3) ("AcDbArc" . 4)
    ("AcDbAttributeDefinition" . 5) ("AcDbAttribute" . 6) ("AcDbBlockReference" . 7)
    ("AcDbCircle" . 8) ("AcDbAlignedDimension" . 9) ("AcDb2LineAngularDimension" . 10)
    ("AcDbDiametricDimension" . 12) ("AcDbOrdinateDimension" . 13) ("AcDbRadialDimension" . 14)
    ("AcDbRotatedDimension" . 15) ("AcDbEllipse" . 16) ("AcDbHatch" . 17) ("AcDbLeader" . 18)
    ("AcDbLine" . 19) ("AcDbMText" . 21) ("AcDbPoint" . 22) ("AcDb2dPolyline" . 23)
    ("AcDbPolyline" . 24) ("AcDbPolygonMesh" . 25) ("AcDbRasterImage" . 26) ("AcDbRay" . 27)
    ("AcDbRegion" . 28) ("AcDbShape" . 29) ("AcDbSolid" . 30) ("AcDbSpline" . 31)
    ("AcDbText" . 32) ("AcDbFcf" . 33) ("AcDbTrace" . 34) ("AcDbViewport" . 35)
    ("AcDbXline" . 36) ("AcDbMInsertBlock" . 38) ("AcDbPolyFaceMesh" . 39) ("AcDbMline" . 40)
    ("AcDb3PointAngularDimension" . 41) ("AcDbMLeader" . 48) ("AcDbPdfReference" . 50) ("AcDbSubDMesh" . 49))
  "ObjectName -> EntityType, the AcEntityName enumeration.")

(define-entity-property "EntityType" (:graphical)
  :get (or (and (not (%bricscad-p))
                (cdr (assoc (%entity-object-name entity) *entity-type-numbers* :test #'equal)))
           (%automation-error "Automation Error E_NOTIMPL; [EntityType] not implemented yet")))

;;; --- Normal -------------------------------------------------------------------------------

(defun %normal-value (value name)
  (let ((v (%point-value value name)))
    (if (plusp (%vlen v)) (%tidy (%vunit v)) (%refuse-value name value))))

(defun %points-in-plane (data normal codes)
  "DATA in the plane of NORMAL, the points of CODES staying where they are."
  (let ((new (%put-normal data normal)))
    (dolist (code codes new)
      (when (%group data code)
        (setf new (%put-group new code
                              (%own-point new (%drawing-point data (%group data code)))))))))

(define-entity-property "Normal"
    (:line :lwpolyline :polyline-2d :text :attrib :attdef :point :insert :hatch :shape)
  ;; the coordinates in the plane stay the same
  :get (%point-variant (%group data 210 '(0 0 1)))
  :put (%put-normal data (%normal-value value name)))

(define-entity-property "Normal" (:circle :arc)
  :get (%point-variant (%group data 210 '(0 0 1)))
  :put (%points-in-plane data (%normal-value value name) '(10)))

(define-entity-property "Normal" (:solid :trace)
  :get (%point-variant (%group data 210 '(0 0 1)))
  :put (%points-in-plane data (%normal-value value name) (and (%bricscad-p) '(10 11 12 13))))

(define-entity-property "Normal" (:ellipse)
  :get (%point-variant (%group data 210 '(0 0 1)))
  :put (let ((normal (%normal-value value name)))
         (cond ((%bricscad-p) nil)
               ((> (abs (%dot-product normal (%vunit (%3d (%group data 11))))) 1d-9)
                (%refuse-value name value))
               (t (%put-normal data normal)))))

(define-entity-property "Normal" (:mtext)
  :get (%point-variant (%group data 210 '(0 0 1)))
  :put (let* ((normal (%normal-value value name)) (new (%put-normal data normal)))
         ;; AutoCAD keeps the angle, BricsCAD the direction
         (if (%bricscad-p)
             (%drop-groups new 50)
             (%put-group (%drop-groups new 50) 11
                         (%tidy (%drawing-point new (%direction (%mtext-rotation entity))))))))

;;; --- Lines, arcs, circles, points -----------------------------------------------------------

(define-entity-property "Center" (:circle :arc)
  :get (%wrap-com-point (%drawing-point data (%group data 10)))
  :put (%put-group data 10 (%own-point data (%point-value value name))))

(defun %put-radius (data value name)
  (%put-group data 40 (%real-value value name :above (if (%bricscad-p) nil 0))))

(define-entity-property "Radius" (:circle :arc)
  :get (%num (%group data 40 0.0d0))
  :put (%put-radius data value name))

(define-entity-property "Area" (:circle)
  :get (* pi (expt (%num (%group data 40 0.0d0)) 2))
  :put (let ((area (%real-value value name)))
         (if (or (plusp area) (and (zerop area) (%bricscad-p)))
             (%put-group data 40 (sqrt (/ area pi)))
             (%refuse-unless-bricscad name value))))

(defun %arc-point (data code)
  (%wrap-com-point
   (%drawing-point data (%v+ (%3d (%group data 10))
                             (%v* (%num (%group data 40))
                                  (%spatial (%direction (%num (%group data code)))))))))

(define-entity-property "StartPoint" (:arc) :get (%arc-point data 50))
(define-entity-property "EndPoint" (:arc) :get (%arc-point data 51))

(define-entity-property "StartAngle" (:arc)
  :get (%num (%group data 50 0.0d0))
  :put (%put-group data 50 (%turn (%real-value value name))))

(define-entity-property "EndAngle" (:arc)
  :get (%num (%group data 51 0.0d0))
  :put (%put-group data 51 (%turn (%real-value value name))))

(define-entity-property "Coordinates" (:point)
  :get (%point-variant (%group data 10))
  :put (%put-group data 10 (%point-value value name)))

(define-entity-property "BasePoint" (:ray :xline)
  :get (%point-variant (%group data 10))
  :put (%put-group data 10 (%point-value value name)))

(defun %put-direction (data vector)
  (cond ((plusp (%vlen vector)) (%put-group data 11 (%tidy (%vunit vector))))
        ((%bricscad-p) nil)
        (t (%put-group data 11 (list 0.0d0 0.0d0 0.0d0)))))

(define-entity-property "DirectionVector" (:ray :xline)
  :get (%point-variant (%group data 11))
  :put (%put-direction data (%point-value value name)))

(define-entity-property "SecondPoint" (:ray :xline)
  :get (%wrap-com-point (%v+ (%3d (%group data 10)) (%3d (%group data 11))))
  :put (%put-direction data (%v- (%point-value value name) (%3d (%group data 10)))))

;;; --- Solids and faces -------------------------------------------------------------------------

(defparameter *corner-codes* '(10 11 12 13))

(define-entity-property "Coordinates" (:solid :trace)
  :get (%points-variant (loop for code in *corner-codes*
                              collect (%drawing-point data (%group data code))))
  :put (let ((points (%point-values value name 3)))
         (unless (= 4 (length points)) (%refuse-value name value))
         (loop for code in *corner-codes* for point in points
               do (setf data (%put-group data code (%own-point data point))))
         data))

(define-entity-property "Coordinates" (:3dface)
  :get (%points-variant (loop for code in *corner-codes* collect (%3d (%group data code))))
  :put (let ((points (%point-values value name 3)))
         (unless (= 4 (length points)) (%refuse-value name value))
         (loop for code in *corner-codes* for point in points
               do (setf data (%put-group data code point)))
         data))

(macrolet ((edges ()
             `(progn
                ,@(loop for edge from 1 to 4
                        collect `(define-entity-property ,(format nil "VisibilityEdge~D" edge)
                                     (:3dface)
                                   :get (not (%flag-value data 70 ,(ash 1 (1- edge))))
                                   :put (%put-flag data 70 ,(ash 1 (1- edge)) (not value)))))))
  (edges))

;;; --- Ellipses ------------------------------------------------------------------------------------
;;;
;;; The groups 41 and 42 are parameters: the angle of the point the ellipse is squeezed
;;; from. StartAngle and EndAngle are the angles seen from the centre.

(defun %ellipse-ratio (data) (%num (%group data 40 1.0d0)))

(defun %ellipse-minor-axis (data)
  (let ((normal (%3d (%group data 210 '(0 0 1)))))
    (%unsigned-zeros (%v* (%ellipse-ratio data) (%cross-product (%vunit normal) (%3d (%group data 11)))))))

(defun %unsigned-zeros (vector)
  "VECTOR without the zeros that have a sign."
  (mapcar (lambda (x) (if (zerop x) 0.0d0 x)) vector))

(defun %ellipse-point (data parameter)
  (%v+ (%3d (%group data 10))
       (%v+ (%v* (cos parameter) (%3d (%group data 11)))
            (%v* (sin parameter) (%ellipse-minor-axis data)))))

(defun %squeezed-angle (angle ratio)
  "The angle the direction ANGLE has when the ordinates are multiplied by RATIO, on the same
turn."
  (let ((new (mod (atan (* ratio (sin angle)) (cos angle)) (* 2 pi)))
        (turned (mod angle (* 2 pi))))
    ;; near a whole turn: do not jump over it
    (cond ((> (- new turned) pi) (decf new (* 2 pi)))
          ((< (- new turned) (- pi)) (incf new (* 2 pi))))
    (+ angle (- new turned))))

(defun %ellipse-parameter (value name)
  (let ((parameter (%real-value value name)))
    (if (<= 0 parameter (* 2 pi)) parameter (%turn parameter))))

(macrolet
    ((ends (&rest rows)
       `(progn
          ,@(loop for (end code default) in rows
                  append
                  `((define-entity-property ,(concatenate 'string end "Parameter") (:ellipse)
                      :get ,(if (= code 42)
                                '(clautolisp.autolisp-host:curve-end-param (%data-curve data))
                                `(%num (%group data ,code ,default)))
                      :put (%put-group data ,code (%ellipse-parameter value name)))
                    (define-entity-property ,(concatenate 'string end "Angle") (:ellipse)
                      :get (%squeezed-angle (%num (%group data ,code ,default))
                                            (%ellipse-ratio data))
                      :put (%put-group data ,code
                                       (%squeezed-angle (%ellipse-parameter value name)
                                                        (/ (%ellipse-ratio data)))))
                    (define-entity-property ,(concatenate 'string end "Point") (:ellipse)
                      :get (%wrap-com-point
                            (%ellipse-point data (%num (%group data ,code ,default))))))))))
  (ends ("Start" 41 0.0d0) ("End" 42 (* 2 pi))))

(define-entity-property "Area" (:ellipse)
  ;; an arc of ellipse is closed by its chord
  :get (let ((sweep (- (%num (%group data 42 (* 2 pi))) (%num (%group data 41 0.0d0))))
             (axis (%vlen (%3d (%group data 11)))))
         (when (minusp sweep) (incf sweep (* 2 pi)))
         (* 1/2 axis axis (%ellipse-ratio data) (- sweep (sin sweep)))))

(define-entity-property "Center" (:ellipse)
  :get (%point-variant (%group data 10))
  :put (%put-group data 10 (%point-value value name)))

(define-entity-property "MajorAxis" (:ellipse)
  :get (%point-variant (%group data 11))
  :put (let ((axis (%point-value value name)) (normal (%3d (%group data 210 '(0 0 1)))))
         (cond ((zerop (%vlen axis)) (%refuse-unless-bricscad name value))
               ((> (abs (%dot-product (%vunit axis) normal)) 1d-9) (%refuse-value name value))
               (t (%put-group data 11 axis)))))

(define-entity-property "MinorAxis" (:ellipse)
  :get (%wrap-com-point (%ellipse-minor-axis data)))

(define-entity-property "MajorRadius" (:ellipse)
  :get (%vlen (%3d (%group data 11)))
  :put (let* ((axis (%3d (%group data 11))) (minor (* (%ellipse-ratio data) (%vlen axis)))
              (radius (%real-value value name :above 0 :from minor)))
         (%put-groups data 11 (%v* radius (%vunit axis)) 40 (/ minor radius))))

(define-entity-property "MinorRadius" (:ellipse)
  :get (* (%ellipse-ratio data) (%vlen (%3d (%group data 11))))
  :put (let ((major (%vlen (%3d (%group data 11)))))
         (%put-group data 40 (/ (%real-value value name :above 0 :to major) major))))

(define-entity-property "RadiusRatio" (:ellipse)
  :get (%ellipse-ratio data)
  :put (%put-group data 40 (%real-value value name :above 0 :to 1)))

;;; --- Polylines -----------------------------------------------------------------------------------

(defun %constant-width (vertices)
  "The width all the VERTICES, lists of groups, have, or NIL."
  (let ((widths (loop for vertex in vertices
                      collect (%num (%group vertex 40 0.0d0)) collect (%num (%group vertex 41 0.0d0)))))
    (if (every (lambda (width) (= width (first widths))) widths) (or (first widths) 0.0d0) nil)))

(defun %no-constant-width (name)
  (%automation-error "Automation Error. ~A: the segments have several widths" name))

(define-entity-property "Path" (:insert)
  :get (let ((block (%group data 2)))
         (if (%external-reference-p host block)
             (%al-string (or (%block-header-group host block 1) ""))
             (%al-string "")))
  :put (let ((block (%group data 2)))
         (unless (%external-reference-p host block)
           (%automation-error "Automation Error. ~A is no external reference" block))
         (%put-block-header-group host block 1 (%string-value value name))
         nil))

(define-entity-property "ConstantWidth" (:lwpolyline)
  :get (multiple-value-bind (head vertices) (%split-lwpolyline data)
         (or (and (notany (lambda (vertex) (or (%group vertex 40) (%group vertex 41))) vertices)
                  (%num (%group head 43 0.0d0)))
             (%constant-width vertices)
             (%no-constant-width name)))
  :put (let ((width (%real-value value name :from 0)))
         (multiple-value-bind (head vertices tail) (%split-lwpolyline data)
           (append (%put-group head 43 width)
                   (loop for vertex in vertices
                         append (%map-groups (lambda (code value)
                                               (declare (ignore value))
                                               (and (member code '(40 41)) width))
                                             vertex))
                   tail))))

(define-entity-property "Coordinates" (:lwpolyline)
  :get (%points-variant (loop for (x y) in (%group-values data 10)
                              collect (list (%num x) (%num y))))
  :put (let ((points (%point-values value name 2)))
         (unless (or (rest points) (and points (%bricscad-p))) (%refuse-value name value))
         (multiple-value-bind (head vertices tail) (%split-lwpolyline data)
           (append (%put-group head 90 (length points))
                   ;; the vertices there are keep their widths and bulge
                   (loop for point in points
                         for (place . more) = (pop vertices)
                         append (cons (cons 10 point)
                                      (if place more (%new-vertex-groups head))))
                   tail))))

(defun %new-vertex-groups (head)
  "The width groups of a vertex added to the lightweight polyline HEAD."
  (let ((width (%num (%group head 43 0.0d0))))
    (list (cons 40 width) (cons 41 width) (cons 42 0.0d0))))

(define-entity-property "LinetypeGeneration" (:lwpolyline :polyline-2d)
  :get (%flag-value data 70 128)
  :put (%put-flag data 70 128 value))

(define-entity-property "ConstantWidth" (:polyline-2d)
  :get (or (%constant-width (%polyline-parts host entity)) (%no-constant-width name))
  :put (let ((width (%real-value value name :from (if (%bricscad-p) nil 0))))
         (dolist (vertex (if (minusp width) '() (%polyline-vertices host entity)))
           (setf (entity-handle-data vertex)
                 (%put-groups (entity-handle-data vertex) 40 width 41 width)))
         (copy-list data)))

(define-entity-property "Elevation" (:polyline-2d)
  :get (third (%3d (%group data 10 '(0 0 0))))
  :put (let ((elevation (%real-value value name)))
         (dolist (vertex (%polyline-vertices host entity))
           (let ((at (%3d (%group (entity-handle-data vertex) 10))))
             (setf (entity-handle-data vertex)
                   (%put-group (entity-handle-data vertex) 10
                               (list (first at) (second at) elevation)))))
         (%put-group data 10 (list 0.0d0 0.0d0 elevation))))

(define-entity-property "Elevation" (:hatch)
  :get (third (%3d (%group data 10 '(0 0 0))))
  :put (%put-group data 10 (list 0.0d0 0.0d0 (%real-value value name))))

(defun %own-vertices (host entity)
  "The vertices of a POLYLINE its points are given by: not those a fit added, nor the faces of
a mesh."
  (remove-if (lambda (vertex) (let ((flags (or (%entity-group-value vertex 70) 0)))
                                (or (logtest 9 flags) (= 128 (logand 192 flags)))))
             (%polyline-vertices host entity)))

(defun %put-vertices (host entity points)
  "Move the vertices of the POLYLINE to POINTS, in its plane; add or erase some."
  (let ((vertices (%own-vertices host entity)))
    (loop for point in points
          for vertex in vertices
          do (setf (entity-handle-data vertex)
                   (%put-group (entity-handle-data vertex) 10 point)))
    (dolist (vertex (nthcdr (length points) vertices)) (setf (entity-handle-deleted-p vertex) t))
    (when (nthcdr (length vertices) points)
      ;; without the widths and the bulge of the vertex they are made of
      (funcall '%set-polyline-run host entity
               (append vertices
                       (loop for point in (nthcdr (length vertices) points)
                             collect (loop for (code . value)
                                             in (%put-group (entity-handle-data (first vertices)) 10 point)
                                           collect (cons code (if (member code '(40 41 42)) 0.0d0 value)))))))
    (copy-list (entity-handle-data entity))))

(define-entity-property "Coordinates" (:polyline-2d)
  :get (%points-variant (loop for vertex in (%own-vertices host entity)
                              collect (%3d (%entity-group-value vertex 10))))
  :put (let ((points (%point-values value name 3))
             (elevation (third (%3d (%group data 10 '(0 0 0))))))
         (unless (rest points) (%refuse-value name value))
         (%put-vertices host entity
                        (loop for (x y) in points collect (list x y elevation)))
         (%fitted-again host entity)))

(define-entity-property "Coordinates" (:polyline-3d)
  :get (%points-variant (loop for vertex in (%own-vertices host entity)
                              collect (%3d (%entity-group-value vertex 10))))
  :put (let ((points (%point-values value name 3)))
         (unless (rest points) (%refuse-value name value))
         (%put-vertices host entity points)
         (%fitted-again host entity)))

;;; --- Splines ---------------------------------------------------------------------------------------
;;;
;;; Group 70: 1 closed, 2 periodic, 4 rational, 8 planar; 32, 64 and 128 for the chord,
;;; square root and uniform knots; 512 the frame does not show, 1024 made with fit points.

(defun %group-values (data code)
  (loop for pair in data when (and (consp pair) (eql code (car pair))) collect (cdr pair)))

(defun %group-points (data code) (mapcar #'%3d (%group-values data code)))

(defun %replace-run (data code values)
  "DATA with VALUES in its groups CODE, which follow each other."
  (let* ((from (member code data :key #'car))
         (tail (member code from :key #'car :test-not #'eql)))
    (append (ldiff data from) (mapcar (lambda (value) (cons code value)) values) tail)))

(defun %without-fit (data)
  "The spline DATA without what it was fitted to."
  (%put-groups (%drop-groups data 11 12 13 44)
               70 (logior 8 (logand 7 (%group data 70 0))) 74 0))

(defparameter *knot-parameterizations* '((0 32 1) (1 64 1/2) (2 128 0))
  "KnotParameterization, its bit in the group 70, and the power of the chords.")

(defun %refitted-spline (data name value &key (points (%group-points data 11))
                                           (start (%group data 12)) (end (%group data 13)))
  "The spline DATA through POINTS, with the tangents START and END, unless null."
  (flet ((tangent (v) (and v (plusp (%vlen (%3d v))) (%vunit (%3d v)))))
    (unless (rest points)
      (%automation-error "Automation Error. ~A: the spline has no fit points" name))
    (if (member name '("SetFitPoint" "AddFitPoint") :test #'string=)
        ;; one on the next is one with it
        (setf points (loop for (a b) on points unless (and b (%same-point-p a b)) collect a))
        (when (loop for (a b) on points while b thereis (%same-point-p a b)) (%refuse-value name value)))
    (let ((power (or (third (find-if (lambda (row) (%flag-value data 70 (second row)))
                                     *knot-parameterizations*))
                     1)))
      (multiple-value-bind (knots controls)
          (%fit-spline points :start-tangent (tangent start) :end-tangent (tangent end)
                              :power power)
        (setf data (%replace-run data 40 (coerce knots 'list))
              data (%replace-run data 10 controls)
              data (%replace-run data 11 points))
        (%with-plane-of-points (%put-groups data 72 (length knots) 73 (length controls) 74 (length points)))))))

(defun %with-plane-of-points (data)
  "The spline DATA, which has no normal and not the flag 8 when its points are not in the plane of its normal."
  (let* ((points (%group-points data 10)) (normal (%group data 210)) (from (first points)))
    (if (and normal
             (some (lambda (point)
                     (let ((way (%v- point from))) (> (abs (%dot-product (%3d normal) way)) (* 1d-9 (max 1d0 (%vlen way))))))
                   (rest points)))
        (%put-groups (%drop-groups data 210) 70 (logandc2 (%group data 70 0) 8))
        data)))

(defun %put-tangent (data code value name)
  "DATA with the tangent VALUE in its group CODE, 12 or 13; a null one is no tangent."
  (let* ((vector (%point-value value name)) (null (zerop (%vlen vector)))
         (tangent vector)
         (data (cond ((and null (not (%bricscad-p))) (%drop-groups data code))
                     ((%group data code) (%put-group data code tangent))
                     (t ;; before the knots
                      (let ((from (member-if (lambda (pair) (member (car pair) '(13 40))) data)))
                        (append (ldiff data from) (list (cons code tangent)) from))))))
    (%refitted-spline data name value)))

(define-entity-property "StartTangent" (:spline)
  :get (%point-variant (%group data 12)) :put (%put-tangent data 12 value name))
(define-entity-property "EndTangent" (:spline)
  :get (%point-variant (%group data 13)) :put (%put-tangent data 13 value name))

(defun %first-replaced (old new) (append new (nthcdr (length new) old)))

(defun %shown-fit-points (data)
  "The points that the spline DATA was fitted to. AutoCAD finds them again in a spline that says that it was, and has none."
  (if (or (%group data 11) (not (%flag-value data 70 1024)) (%bricscad-p))
      (%group-points data 11)
      (funcall '%points-at-knots data t)))

(define-entity-property "FitPoints" (:spline)
  :get (or (and (%shown-fit-points data) (%points-variant (%shown-fit-points data)))
           (%automation-error "Automation Error. ~A: the spline has none" name))
  ;; the number of points does not change
  :put (let ((old (%group-points data 11)) (new (%point-values value name 3)))
         (%refitted-spline data name value
                           :points (subseq (%first-replaced old new) 0 (length old)))))

(define-entity-property "ControlPoints" (:spline)
  :get (%points-variant (%group-points data 10))
  :put (let ((old (%group-points data 10)) (new (%point-values value name 3)))
         (%without-fit (%replace-run data 10 (subseq (%first-replaced old new) 0 (length old))))))

(define-entity-property "Knots" (:spline)
  :get (%wrap-com-point (mapcar #'%num (%group-values data 40)))
  :put (let ((knots (%unwrap-com-point value name)))
         (cond ((and (= (length knots) (length (%group-values data 40))) (apply #'<= knots))
                (%without-fit (%replace-run data 40 knots)))
               (t (%refuse-unless-bricscad name value)))))

(define-entity-property "Weights" (:spline)
  ;; on BricsCAD a spline without weights has an empty array, and only loses its fit points here
  :get (if (or (%flag-value data 70 4) (%bricscad-p))
           (%wrap-com-point (mapcar #'%num (%group-values data 41)))
           (%automation-error "Automation Error. ~A: the spline is not rational" name))
  :put (let ((weights (%unwrap-com-point value name)))
         (cond ((%flag-value data 70 4)
                (if (= (length weights) (length (%group-values data 41)))
                    (%without-fit (%replace-run data 41 weights))
                    (%refuse-unless-bricscad name value)))
               ((%bricscad-p) (%without-fit data))
               (t (%automation-error "Automation Error. ~A: the spline is not rational" name)))))

(define-entity-property "Degree" (:spline) :get (%group data 71 3))
(define-entity-property "Closed" (:spline)
  :get (or (%flag-value data 70 1)
           (let ((curve (%data-curve data))) (and curve (clautolisp.autolisp-host:curve-closed-p curve)))))
;; ENTMAKE repeats the knots at the ends, and the spline is not periodic any more, whatever its flags
;; (probe-curves-offset.lsp); AutoCAD does not count the last point of a closed one.
(defun %periodic-controls-p (data)
  "Whether AutoCAD closed the spline DATA by its control points: it has as many as before, and is periodic."
  (and (not (%bricscad-p)) (eql 2050 (logand 3074 (%group data 70 0)))))

(define-entity-property "IsPeriodic" (:spline)
  :get (let ((knots (%group-values data 40)))
         (if (and (not (%periodic-controls-p data)) (rest knots) (= (first knots) (second knots))) (%flag-value data 70 0) (%flag-value data 70 2))))
(define-entity-property "IsRational" (:spline) :get (%flag-value data 70 4))
(define-entity-property "IsPlanar" (:spline) :get (%flag-value data 70 8))
(define-entity-property "NumberOfControlPoints" (:spline)
  :get (let ((points (%group-values data 10)))
         (cond ((%periodic-controls-p data) (- (length points) (%group data 71 3)))
               ((and (rest points) (not (%bricscad-p)) (%same-point-p (%3d (first points)) (%3d (first (last points)))))
                (1- (length points)))
               (t (length points)))))
(define-entity-property "NumberOfFitPoints" (:spline) :get (length (%shown-fit-points data)))

(define-entity-property "FitTolerance" (:spline)
  ;; the curve is not smoothed here
  :get (%num (%group data 44 0.0d0))
  :put (cond ((%group data 11) (%put-group data 44 (%real-value value name :from 0)))
             ((not (%bricscad-p)) (%automation-error "Automation Error. General modeling failure"))))

(define-entity-property "SplineFrame" (:spline)
  :get (if (%flag-value data 70 512) 0 1)
  :put (%put-flag data 70 512 (eql 0 (%integer-value value name))))

(define-entity-property "SplineMethod" (:spline)
  :get (if (%flag-value data 70 1024) 0 1)
  :put (cond ((eql 1 (%integer-value value name)) (%without-fit data))
             ((%flag-value data 70 1024) nil)
             (t (funcall '%fitted-to-itself data))))

(define-entity-property "KnotParameterization" (:spline)
  :get (or (first (find-if (lambda (row) (%flag-value data 70 (second row)))
                           *knot-parameterizations*))
           15)
  :put (let* ((row (assoc (%integer-value value name 0 2) *knot-parameterizations*))
              (flags (logior (second row) (logandc2 (%group data 70 0) 224)))
              (fitted (%refitted-spline (%put-group data 70 flags) name value)))
         ;; AutoCAD forgets the fit points
         (%put-group (%without-fit fitted) 70 flags)))

(defun %data-curve (data)
  "The curve model of the ELLIPSE or the SPLINE of the groups DATA, or NIL."
  (clautolisp.autolisp-host:parse-curve-dxf data))

(define-entity-property "Area" (:spline)
  ;; of a spline that crosses its chord, AutoCAD adds the areas of both sides, but for degree 1
  :get (let ((curve (%data-curve data)))
         (cond ((null curve) 0.0d0)
               ((%bricscad-p) (or (clautolisp.autolisp-host:curve-area curve) 0.0d0))
               ((not (clautolisp.autolisp-host:curve-planar-p curve))
                (clautolisp.autolisp-runtime:signal-autolisp-runtime-error
                 :invalid-com-property-value "A spline that is not in a plane has no Area."))
               ((eql 1 (%group data 71)) (clautolisp.autolisp-host:curve-area curve))
               (t (clautolisp.autolisp-host:curve-area-of-sides curve)))))

;;; --- Texts --------------------------------------------------------------------------------------------

(define-entity-property "InsertionPoint" (:text :attrib :attdef :insert)
  :get (%wrap-com-point (%drawing-point data (%group data 10)))
  :put (%put-group data 10 (%own-point data (%point-value value name))))

(define-entity-property "TextAlignmentPoint" (:text :attrib :attdef)
  :get (%wrap-com-point (%drawing-point data (%group data 11)))
  :put (if (zerop (%entity-alignment entity))
           (progn (%point-value value name) (%refuse-unless-bricscad name value))
           (%put-group data 11 (%own-point data (%point-value value name)))))

(defun %put-text-style (host data value name)
  (let ((record (cador-find-table-record host :style (%string-value value name))))
    (if record
        (%put-group data 7 (symbol-table-record-name record))
        (%refuse-unless-bricscad name value))))

(define-entity-property "StyleName" (:text :attrib :attdef)
  :get (%al-string (%group data 7 "Standard")) :put (%put-text-style host data value name))

(define-entity-property "Height" (:text :attrib :attdef)
  :get (%num (%group data 40 0.0d0))
  :put (%put-group data 40 (%real-value value name :above 0)))

(define-entity-property "Rotation" (:text :attrib :attdef)
  :get (%turn (%group data 50 0.0d0))
  :put (let ((angle (%real-value value name)))
         (%put-group data 50 (if (%bricscad-p) angle (%turn angle)))))

(defun %inclination (angle)
  "ANGLE between -85 and 85 degrees, whole turns apart, or NIL (probe-odd-property-values.lsp, 2026-12-30)."
  (let* ((turn (%turn angle)) (angle (if (> turn pi) (- turn (* 2 pi)) turn)))
    (and (<= (abs angle) (+ 1d-12 (* 85 (/ pi 180)))) angle)))

(define-entity-property "ObliqueAngle" (:text :attrib :attdef)
  :get (%num (%group data 51 0.0d0))
  :put (let* ((given (%real-value value name)) (angle (%inclination given)))
         (cond (angle (%put-group data 51 (if (%bricscad-p) angle (%turn given))))
               ;; AutoCAD leaves the text as it is for a negative one, without an error
               ((and (minusp given) (not (%bricscad-p))) nil)
               (t (%refuse-value name value)))))

(define-entity-property "ScaleFactor" (:text :attrib :attdef)
  :get (%num (%group data 41 1.0d0))
  ;; what AutoCAD does not take changes nothing there; the limit lies between 1000 and 10001
  :put (let ((factor (%real-value value name)))
         (unless (< 0 factor 10000.5) (%report-property-value name "a factor out of range" "it stays as it is" "it is taken"))
         (if (or (%bricscad-p) (< 0 factor 10000.5)) (%put-group data 41 factor) nil)))

(define-entity-property "TextGenerationFlag" (:text :attrib :attdef)
  :get (logand 6 (%group data 71 0))
  :put (let ((flags (%integer-value value name)))
         (when (and (logtest (lognot 6) flags) (not (%bricscad-p))) (%refuse-value name value))
         (%put-group data 71 (logand 6 flags))))

(define-entity-property "Backward" (:text :attrib :attdef)
  :get (%flag-value data 71 2) :put (%put-flag data 71 2 value))
(define-entity-property "UpsideDown" (:text :attrib :attdef)
  :get (%flag-value data 71 4) :put (%put-flag data 71 4 value))

;;; --- MText ----------------------------------------------------------------------------------------------

(defun %mtext-rotation (entity)
  (let ((direction (%entity-group-value entity 11)))
    (if direction
        (%mtext-angle entity direction)
        (%num (or (%entity-group-value entity 50) 0)))))

(defun %measured-mtext (data)
  "The MTEXT DATA with its extents, 42 and 43, when they are known here."
  (multiple-value-bind (width height)
      (%mtext-extents (or (%com-string (%group data 1)) "") (%num (%group data 40 1.0d0))
                      (%num (%group data 41 0.0d0))
                      :exact (eql 2 (%group data 73 1)) :factor (%num (%group data 44 1.0d0)))
    (if width (%put-groups data 42 width 43 height) data)))

(defmacro define-mtext-property (name &key get put)
  "AutoCAD measures the text when it changes."
  `(define-entity-property ,name (:mtext)
     :get ,get
     :put (let ((new ,put)) (and new (%measured-mtext new)))))

(define-mtext-property "TextString"
  :get (%al-string (or (%com-string (%group data 1)) ""))
  :put (%put-group data 1 (%string-value value name)))

(define-mtext-property "Height"
  :get (%num (%group data 40 0.0d0))
  :put (%put-group data 40 (%real-value value name :above 0)))

(define-mtext-property "Width"
  :get (%num (%group data 41 0.0d0))
  :put (%put-group data 41 (max 0.0d0 (%real-value value name))))

(define-mtext-property "StyleName"
  :get (%al-string (%group data 7 "Standard")) :put (%put-text-style host data value name))

(define-mtext-property "Rotation"
  :get (let ((angle (- (%mtext-rotation entity)
                       (%mtext-ucs-turn host (%group data 210 '(0 0 1)) t))))
         (if (%bricscad-p) (%turn angle) angle))
  :put (let ((angle (%turn (%real-value value name))) (normal (%group data 210 '(0 0 1))))
         (%put-group (%drop-groups data 50) 11
                     (%mtext-direction-at normal (+ angle (%mtext-ucs-turn host normal t))))))

(define-mtext-property "AttachmentPoint"
  :get (%group data 71 1)
  :put (let ((new (%integer-value value name 1 9)) (old (%group data 71 1))
             (measured (%measured-mtext data)))
         (if (%bricscad-p)
             (%put-group data 71 new)
             ;; AutoCAD leaves the text where it is
             (let* ((frame (%num (%group data 41 0.0d0)))
                    (width (if (plusp frame) frame (%num (%group measured 42 0.0d0))))
                    (height (%num (%group measured 43 0.0d0)))
                    (right (* width 1/2 (- (mod (1- new) 3) (mod (1- old) 3))))
                    (down (* height 1/2 (- (floor (1- new) 3) (floor (1- old) 3))))
                    (angle (%mtext-rotation entity)))
               (%put-groups data 71 new
                            10 (%v+ (%3d (%group data 10))
                                    (%drawing-point
                                     data (%rotate (list right (- down)) angle))))))))

(define-mtext-property "DrawingDirection"
  :get (%group data 72 (if (%bricscad-p) 1 5))
  :put (let ((direction (%integer-value value name)))
         (cond ((member direction '(1 3 5)) (%put-group data 72 direction))
               ((and (%bricscad-p) (not (member direction '(2 4)))) nil)
               (t (%refuse-value name value)))))

(define-mtext-property "LineSpacingStyle"
  :get (%group data 73 1)
  :put (let ((style (%integer-value value name)))
         (cond ((member style '(1 2)) (%put-group data 73 style))
               ((%bricscad-p) (%put-group data 73 2))
               (t (%refuse-value name value)))))

(define-mtext-property "LineSpacingFactor"
  :get (%num (%group data 44 1.0d0))
  :put (%put-group data 44 (%real-value value name :from 1/4 :to 4)))

(define-mtext-property "LineSpacingDistance"
  :get (* 5/3 (%num (%group data 40 0.0d0)) (%num (%group data 44 1.0d0)))
  :put (let ((factor (/ (%real-value value name) (* 5/3 (%num (%group data 40 1.0d0))))))
         (if (<= 1/4 factor 4) (%put-group data 44 factor) (%refuse-value name value))))

(define-mtext-property "BackgroundFill"
  :get (%flag-value data 90 1)
  :put (cond (value (%put-groups data 90 3 63 9 421 13158600 45 1.5d0 441 0))
             ((%group data 90) (%put-group (%drop-groups data 63 421 45 441) 90 2))
             (t nil)))

;;; --- Blocks -----------------------------------------------------------------------------------------------

(macrolet
    ((scales (&rest rows)
       `(progn
          ,@(loop for (axis code) in rows
                  append
                  (loop for what in '("ScaleFactor" "EffectiveScaleFactor")
                        collect `(define-entity-property ,(concatenate 'string axis what) (:insert)
                                   :get (%num (%group data ,code 1.0d0))
                                   :put (let ((factor (%real-value value name)))
                                          (if (zerop factor)
                                              (%refuse-value name value)
                                              (%put-group data ,code factor)))))))))
  (scales ("X" 41) ("Y" 42) ("Z" 43)))

(define-entity-property "Rotation" (:insert)
  :get (%num (%group data 50 0.0d0))
  :put (%put-group data 50 (%turn (%real-value value name))))

(define-entity-property "Name" (:insert)
  :get (%al-string (%group data 2 ""))
  ;; BricsCAD leaves the reference without a block; it is refused here too
  :put (let ((record (cador-find-table-record host :block-record (%string-value value name))))
         (if record
             (%put-group data 2 (symbol-table-record-name record))
             (%refuse-value name value))))

(define-entity-property "InsUnits" (:insert)
  ;; the units of the blocks are not kept here
  :get (%al-string (if (%bricscad-p) "kNone" "Unitless")))
(define-entity-property "InsUnitsFactor" (:insert) :get 1.0d0)
(define-entity-property "IsDynamicBlock" (:insert) :get nil)

(define-entity-property "Columns" (:minsert)
  :get (%group data 70 1)
  :put (%put-group data 70 (%integer-value value name (if (%bricscad-p) 0 1) 32767)))
(define-entity-property "Rows" (:minsert)
  :get (%group data 71 1)
  :put (%put-group data 71 (%integer-value value name (if (%bricscad-p) 0 1) 32767)))
(define-entity-property "ColumnSpacing" (:minsert)
  :get (%num (%group data 44 0.0d0)) :put (%put-group data 44 (%real-value value name)))
(define-entity-property "RowSpacing" (:minsert)
  :get (%num (%group data 45 0.0d0)) :put (%put-group data 45 (%real-value value name)))

;;; --- Hatches ------------------------------------------------------------------------------------------------

(defun %map-pattern (data function)
  "DATA with, for each group of the lines of the hatch pattern, the value FUNCTION gives."
  (let ((from (member 78 data :key #'car)) (lines t))
    (append (ldiff data from)
            (loop for pair in from
                  ;; the 98 seed points come after the lines
                  when (eql 98 (car pair)) do (setf lines nil)
                  collect (let ((new (and lines (funcall function (car pair) (cdr pair)))))
                            (if new (cons (car pair) new) pair))))))

(defun %pattern-vectors (data function)
  "DATA with the base (43 44) and the offset (45 46) of each pattern line given to FUNCTION,
with :BASE or :OFFSET, which returns the new one."
  (let ((new nil))
    (loop for ((code . value) (nil . next)) on data
          for what = (case code (43 :base) (45 :offset))
          if (and what (%group data 78))
            do (setf new (funcall function what (list (%num value) (%num next))))
            and collect (cons code (first new))
          else if (and new (member code '(44 46)))
                 collect (cons code (second new)) and do (setf new nil)
          else collect (cons code value))))

(defun %scaled-pattern (data scale)
  (let ((ratio (/ scale (%num (%group data 41 1.0d0)))))
    (%put-group (%map-pattern data (lambda (code value)
                                     (and (member code '(43 44 45 46 49)) (* ratio (%num value)))))
                41 scale)))

(defun %put-pattern-scale (data value name)
  (let ((scale (%real-value value name)))
    (cond ((not (plusp scale)) (%refuse-unless-bricscad name value))
          ((%group data 41) (%scaled-pattern data scale))
          ;; a solid hatch has no pattern
          (t nil))))

(define-entity-property "PatternScale" (:hatch)
  :get (%num (%group data 41 1.0d0)) :put (%put-pattern-scale data value name))
(define-entity-property "PatternSpace" (:hatch)
  :get (%num (%group data 41 1.0d0)) :put (%put-pattern-scale data value name))

(define-entity-property "PatternAngle" (:hatch)
  :get (%num (%group data 52 0.0d0))
  :put (let* ((angle (%real-value value name)) (turn (- angle (%num (%group data 52 0.0d0)))))
         (and (%group data 52)
              (%put-group
               (%map-pattern (%pattern-vectors data (lambda (what vector)
                                                      (declare (ignore what))
                                                      (%rotate vector turn)))
                             (lambda (code value)
                               (and (eql code 53)
                                    (let ((new (+ (%num value) turn)))
                                      (if (%bricscad-p) new (%turn new))))))
               52 angle))))

(define-entity-property "PatternDouble" (:hatch)
  :get (eql 1 (%group data 77))
  :put (and (%group data 77) (not (%bricscad-p)) (%put-group data 77 (if value 1 0))))

(define-entity-property "PatternName" (:hatch) :get (%al-string (%group data 2 "")))
(define-entity-property "PatternType" (:hatch) :get (%group data 76 1))

(defparameter *iso-pen-widths* '(13 18 25 35 50 70 100 140 200)
  "AcISOPenWidth, in hundredths of a millimetre.")

(define-entity-property "ISOPenWidth" (:hatch)
  :get (let ((width (round (* 100 (%num (%group data 41 1.0d0))))))
         (if (and (not (%bricscad-p)) (member width *iso-pen-widths*)) width -1))
  :put (let ((width (%integer-value value name)))
         (cond ((plusp width) (%put-pattern-scale data (/ width 100) name))
               ;; acPenWidthUnk
               ((or (%bricscad-p) (= width -1)) nil)
               (t (%refuse-value name value)))))

(define-entity-property "HatchStyle" (:hatch)
  :get (%group data 75 0)
  :put (%put-group data 75 (%integer-value value name 0 (if (%bricscad-p) nil 2))))

(define-entity-property "AssociativeHatch" (:hatch)
  :get (eql 1 (%group data 71))
  :put (if (and value (not (eql 1 (%group data 71))) (not (%bricscad-p)))
           (%refuse-value name value)
           (cond (value (%put-group data 71 1))
                 (t (funcall '%forget-hatch host entity)
                    (funcall '%without-sources data)))))

(define-entity-property "Origin" (:hatch)
  :get (let ((at (cdr (assoc 1010 (%application-xdata data "ACAD")))))
         (%wrap-com-point (mapcar #'%num (if at (subseq at 0 2) '(0 0)))))
  :put (let* ((at (%flat (%point-value value name)))
              (old (cdr (assoc 1010 (%application-xdata data "ACAD"))))
              (shift (%v- at (if old (mapcar #'%num (subseq old 0 2)) '(0.0d0 0.0d0))))
              (data (%put-xdata host data "ACAD" (list (cons 1010 (%spatial at))))))
         ;; BricsCAD moves the lines of the pattern too
         (if (%bricscad-p)
             (%pattern-vectors data (lambda (what vector)
                                      (if (eq what :base) (%v+ vector shift) vector)))
             data)))

(defun %gradient-p (data) (eql 1 (%group data 450)))

(define-entity-property "HatchObjectType" (:hatch)
  :get (%group data 450 0)
  :put (let ((type (%integer-value value name 0 1)) (from (member 75 data :key #'car)))
         (cond ((eql type (%group data 450 0)) nil)
               ((eql type 0) (%put-group data 450 0))
               ;; a pattern becomes a gradient; BricsCAD only fills it
               (t (append (%put-groups (ldiff data from) 2 "SOLID" 70 1)
                          (list (cons 75 (%group data 75 0)) (cons 76 (%group data 76 1)))
                          (%hatch-seeds)
                          (unless (%bricscad-p) (%gradient-groups "LINEAR"))
                          (remove-if-not #'xdata-cell-p from))))))

(define-entity-property "GradientName" (:hatch)
  :get (%al-string (%group data 470 ""))
  ;; the hatch of a pattern stays what it is
  :put (let ((gradient (%gradient-name (%string-value value name) name)))
         (and (%gradient-p data) (%put-group data 470 gradient))))

(define-entity-property "GradientAngle" (:hatch)
  :get (%num (%group data 460 0.0d0))
  :put (let ((angle (%real-value value name)))
         (and (%gradient-p data) (%put-group data 460 angle))))

(define-entity-property "GradientCentered" (:hatch)
  :get (zerop (%num (%group data 461 0.0d0)))
  :put (and (%gradient-p data) (%put-group data 461 (if value 0.0d0 1.0d0))))

(defun %gradient-stop (data index)
  "(values STOP TAIL): the groups of the colour INDEX of a gradient, 463 63 421, and those after."
  (let* ((from (loop for rest on data
                     when (and (consp (first rest)) (eql 463 (car (first rest)))
                               (minusp (decf index)))
                       return rest))
         (tail (member-if-not (lambda (pair) (and (consp pair) (member (car pair) '(63 421))))
                              (rest from))))
    (values (ldiff from tail) tail)))

(defun %gradient-color (host data index)
  (let ((stop (and (%gradient-p data) (%gradient-stop data index))))
    (cond (stop (com-object->vla (%color-of host (%group stop 63 7) (%group stop 421))))
          ((%bricscad-p) nil)
          (t (%automation-error "Automation Error. The hatch is not a gradient")))))

(defun %put-gradient-color (host data index value name)
  "AutoCAD keeps the true colour of one of the palette, and its number in extended data."
  (let* ((color (%color-properties host value name)) (rgb (%color-rgb color))
         (number (gethash "ColorIndex" color)))
    (when (%gradient-p data)
      (multiple-value-bind (stop tail) (%gradient-stop data index)
        (let* ((shown (or rgb
                          (and (not (%bricscad-p))
                               (destructuring-bind (r g b) (%color-index-rgb number)
                                 (logior (ash r 16) (ash g 8) b)))))
               (new (append (ldiff data (member (first stop) data :test #'eq))
                            (list (first stop) (cons 63 number))
                            (and shown (list (cons 421 shown)))
                            tail)))
          (if (%bricscad-p)
              new
              (%put-xdata host new (format nil "GradientColor~DACI" (1+ index))
                          (and (null rgb) (list (cons 1070 number))))))))))

(define-entity-property "GradientColor1" (:hatch)
  :get (%gradient-color host data 0) :put (%put-gradient-color host data 0 value name))
(define-entity-property "GradientColor2" (:hatch)
  :get (%gradient-color host data 1) :put (%put-gradient-color host data 1 value name))

(defconstant +color-method-none+ 200)

(define-entity-property "BackgroundColor" (:hatch)
  ;; EntityColor in the extended data HATCHBACKGROUNDCOLOR
  :get (let* ((packed (cdr (assoc 1071 (%application-xdata data "HATCHBACKGROUNDCOLOR"))))
              (color (%make-accmcolor host)))
         (cond ((null packed)
                (%accmcolor-set color +color-method-none+ 257 0 0 0)
                (setf (gethash "EntityColor" (cador-com-object-properties color))
                      (- (ash +color-method-none+ 24) (ash 1 32))))
               ((= (ldb (byte 8 24) packed) +color-method-by-rgb+)
                (%accmcolor-set-rgb color (ldb (byte 8 16) packed) (ldb (byte 8 8) packed)
                                    (ldb (byte 8 0) packed)))
               (t (%accmcolor-set-index color (ldb (byte 16 0) packed))))
         (com-object->vla color))
  :put (let ((color (%color-properties host value name)))
         (%put-xdata host data "HATCHBACKGROUNDCOLOR"
                     (and (/= +color-method-none+ (gethash "ColorMethod" color))
                          (list (cons 1071 (gethash "EntityColor" color))
                                (cons 1000 "") (cons 1000 ""))))))

(defun %plane-cross (p q) (- (* (first p) (second q)) (* (first q) (second p))))

(defun %hatch-edge-area (type groups)
  "Twice what an edge of a hatch loop adds to the area of the loop, or NIL for a spline."
  (flet ((at (code) (mapcar #'%num (subseq (%group groups code) 0 2)))
         (number (code) (%num (%group groups code 0))))
    (if (eql type 1)
        (%plane-cross (at 10) (at 11))
        (when (member type '(2 3))
          (let* ((major (if (eql type 2) (list (number 40) 0.0d0) (at 11)))
                 (minor (%v* (if (eql type 2) 1 (number 40)) (%left-of major)))
                 (sense (if (eql 0 (%group groups 73)) -1 1))
                 (from (* sense (number 50))) (to (* sense (number 51))))
            (flet ((point (a) (%v+ (%v* (cos a) major) (%v* (sin a) minor))))
              (+ (%plane-cross (at 10) (%v- (point to) (point from)))
                 (* (%plane-cross major minor) (- to from)))))))))

(defun %hatch-loop-area (flag groups)
  "The area of the loop of GROUPS, or NIL."
  (if (logtest 2 flag)
      (let ((vertices (loop for ((code . value) (next . bulge)) on groups
                            when (eql code 10)
                              collect (list (%xy value) (if (eql next 42) (%num bulge) 0.0d0)))))
        (abs (* 1/2 (loop for ((p bulge) (q)) on (append vertices (list (first vertices)))
                          while q
                          sum (+ (%plane-cross p q) (%bulge-segment p q bulge))))))
      (let ((parts '()) (edges (member 72 groups :key #'car)))
        (loop while edges
              do (let ((next (member 72 (rest edges) :key #'car)))
                   (push (%hatch-edge-area (cdr (first edges)) (ldiff (rest edges) next)) parts)
                   (setf edges next)))
        (and parts (notany #'null parts) (abs (/ (reduce #'+ parts) 2))))))

(defun %bulge-segment (p q bulge)
  "Twice the area between the chord P Q and its arc."
  (if (zerop bulge)
      0.0d0
      (let* ((sweep (* 4 (atan bulge)))
             (radius (/ (%vlen (%v- q p)) 2 (sin (/ (abs sweep) 2)))))
        (* (signum sweep) radius radius (- (abs sweep) (sin (abs sweep)))))))

(define-entity-property "Area" (:hatch)
  :get (let* ((end (member 75 data :key #'car))
              (loops (ldiff (member 92 data :key #'car) end)) (total 0.0d0) (known nil) (all (funcall '%hatch-loops data)) (here all))
         (loop while loops
               do (let* ((next (member 92 (rest loops) :key #'car)) (flag (cdr (first loops)))
                         (area (%hatch-loop-area flag (ldiff (rest loops) next))))
                    (unless area (setf known nil) (return))
                    (setf known t loops next)
                    ;; a loop inside another one is a hole, also when it is called an outer one
                    (incf total (if (let ((own (pop here))) (and (logtest 17 flag) (not (and (rest all) (funcall '%hole-of-hatch-p own all))))) area (- area)))))
         (if known (abs total) (%automation-error "Automation Error. The area is not known"))))

;;; --- Multilines --------------------------------------------------------------------------------------------

(defun %put-mline (host data points)
  "The MLINE DATA through POINTS, with its style, its scale and its justification."
  (let ((from (member 11 data :key #'car)))
    (multiple-value-bind (style offsets angles) (%mline-style-groups host (%group data 2 "Standard"))
      (declare (ignore style))
      (append (%put-groups (ldiff data from) 10 (first points) 72 (length points))
              (%mline-vertices points
                               (%mline-offsets offsets (%num (%group data 40 1.0d0)) (%group data 70 0))
                               (%flag-value data 71 2) (%bricscad-p) angles)
              (remove-if-not #'xdata-cell-p from)))))

;;; AutoCAD leaves the lines where they are when the scale or the justification changes, until the
;;; points do (probe-multiline-styles-3.lsp).

(define-entity-property "Coordinates" (:mline)
  :get (%points-variant (%group-points data 11))
  :put (let ((points (%point-values value name 3)))
         (unless (or (rest points) (%bricscad-p)) (%refuse-value name value))
         (%put-mline host data points)))

(define-entity-property "MLineScale" (:mline)
  :get (%num (%group data 40 1.0d0))
  :put (let ((new (%put-group data 40 (%real-value value name))))
         (if (%bricscad-p) (%put-mline host new (%group-points data 11)) new)))

(define-entity-property "Justification" (:mline)
  :get (%group data 70 0)
  :put (let ((new (%put-group data 70 (%integer-value value name 0 (if (%bricscad-p) nil 2)))))
         (if (%bricscad-p) (%put-mline host new (%group-points data 11)) new)))

(define-entity-property "StyleName" (:mline) :get (%al-string (%group data 2 "Standard")))

;;; --- Extended data ---------------------------------------------------------------------------------------------

(defun %application-xdata (data application)
  "The groups of the extended data of APPLICATION in DATA."
  (cdr (assoc application (cdr (find-if #'xdata-cell-p data)) :test #'string-equal)))

(defun %put-xdata (host data application pairs)
  "DATA with PAIRS for the extended data of APPLICATION, or without any when there are none."
  (when (and pairs (not (cador-find-table-record host :appid application)))
    (%add-record host :appid application (list (cons 70 0))))
  (let* ((present (copy-list (cdr (find-if #'xdata-cell-p data))))
         (old (assoc application present :test #'string-equal)))
    (setf present (cond ((null pairs) (remove old present :test #'eq))
                        (old (substitute (cons (car old) pairs) old present :test #'eq))
                        (t (append present (list (cons application pairs))))))
    (append (remove-if #'xdata-cell-p data) (and present (list (cons -3 present))))))

;;; --- Hyperlinks ------------------------------------------------------------------------------------------------
;;;
;;; The links are in the extended data PE_URL: the address, then in braces the description
;;; and the place in the document; AutoCAD adds the flags in inner braces.

(defun %read-hyperlinks (pairs)
  "The (URL DESCRIPTION PLACE) lists of the PAIRS of PE_URL."
  (let ((links '()) (depth 0))
    (loop for (code . value) in pairs
          do (cond ((and (eql code 1002) (equal value "{")) (incf depth))
                   ((eql code 1002) (decf depth))
                   ((and (eql code 1000) (zerop depth)) (push (list value) links))
                   ((and (eql code 1000) (= depth 1)) (push value (first links)))))
    (loop for link in (nreverse links)
          collect (destructuring-bind (url &optional (description "") (place "")) (reverse link)
                    (list url description place)))))

(defun %hyperlink-pairs (links)
  (loop for (url description place) in links
        for described = (or (string/= description "") (string/= place ""))
        for texts = (and described (list (cons 1000 description) (cons 1000 place)))
        append (list (cons 1000 url))
        append (if (%bricscad-p)
                   (and described `((1002 . "{") ,@texts (1002 . "}")))
                   `((1002 . "{") ,@texts (1002 . "{") (1071 . 0) (1002 . "}") (1002 . "}")))))

(defparameter *hyperlink-properties* '("URL" "URLDescription" "URLNamedLocation"))

(defun %hyperlink-of (vla-or-object)
  (let ((properties (cador-com-object-properties vla-or-object)))
    (loop for name in *hyperlink-properties*
          collect (or (%com-string (gethash name properties)) ""))))

(defun %hyperlinks-entity (host collection)
  (or (safe-find-entity (cador-active-drawing host) (cdr (cador-com-object-collection-kind collection)))
      (%automation-error "Automation Error. The object was erased.")))

(defun %store-hyperlinks (host collection)
  "Write the links of COLLECTION in its entity."
  (let ((entity (%hyperlinks-entity host collection)))
    (setf (entity-handle-data entity)
          (%put-xdata host (entity-handle-data entity) "PE_URL"
                      (%hyperlink-pairs (mapcar #'%hyperlink-of
                                                (cador-com-object-collection-members collection)))))
    (%note-entity-modified entity)
    nil))

(defun %make-hyperlink (host collection link)
  (let ((object (%register-cador-com-object
                 host (make-cador-com-object :progid "AutoCAD.Hyperlink"
                                             :collection-kind (cons :hyperlink collection)))))
    (loop for name in *hyperlink-properties* for text in link
          do (setf (gethash name (cador-com-object-properties object)) (%al-string text)))
    (setf (gethash "Delete" (cador-com-object-methods object))
          (lambda (host object args)
            (declare (ignore args))
            (setf (cador-com-object-collection-members collection)
                  (remove object (cador-com-object-collection-members collection))
                  (cador-com-object-released-p object) t)
            (%store-hyperlinks host collection)))
    object))

(defun %hyperlink-objects (host collection)
  "The links of COLLECTION, made again when the extended data say something else."
  (let ((links (%read-hyperlinks (%application-xdata
                                  (entity-handle-data (%hyperlinks-entity host collection))
                                  "PE_URL"))))
    (unless (equal links (mapcar #'%hyperlink-of (cador-com-object-collection-members collection)))
      (setf (cador-com-object-collection-members collection)
            (mapcar (lambda (link) (%make-hyperlink host collection link)) links)))
    (cador-com-object-collection-members collection)))

(defun %hyperlinks-add (host collection args)
  "Hyperlinks.Add(Name [, Description] [, NamedLocation])."
  (let* ((url (%require-com-string-argument args "Add"))
         (place (or (%com-string (third args)) ""))
         ;; AutoCAD 2022 puts the place in the description too
         (description (if (and (not (%bricscad-p)) (string/= place ""))
                          place
                          (or (%com-string (second args)) "")))
         (present (%hyperlink-objects host collection))
         (object (%make-hyperlink host collection (list url description place))))
    (setf (cador-com-object-collection-members collection) (append present (list object)))
    (%store-hyperlinks host collection)
    (com-object->vla object)))

(defun %hyperlink-after-put (host object)
  "A property of the Hyperlink OBJECT was set: write it in the entity."
  (let ((kind (cador-com-object-collection-kind object)))
    (when (and (consp kind) (eq :hyperlink (car kind)))
      (%store-hyperlinks host (cdr kind)))))

(define-entity-property "Hyperlinks" (:graphical)
  :get (let ((handle (entity-handle-id entity)))
         (com-object->vla
          (%live-com-object host (concatenate 'string "HYPERLINKS:" handle)
                            (lambda ()
                              (make-cador-com-object :progid "AutoCAD.Hyperlinks" :collection-p t
                                                     :collection-kind (cons :hyperlinks handle)))))))

(define-entity-property "Name" (:mlinestyle) :get (%al-string (%group data 2 "")))

(define-entity-property "Description" (:mlinestyle) :get (%al-string (%group data 3 "")))
