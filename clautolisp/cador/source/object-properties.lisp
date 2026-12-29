(in-package #:clautolisp.cador)

;;;; The generic properties of an object (activex-emulation-1): what
;;;; GETPROPERTYVALUE, SETPROPERTYVALUE, ISPROPERTYREADONLY, ISPROPERTYVALID,
;;;; LISTALLPROPERTIES and DUMPALLPROPERTIES work on.
;;;;
;;;; They are not the ActiveX properties: Position, not InsertionPoint; Layer a
;;;; layer's ename, not its name. The names, which are read-only, and the values are
;;;; those measured 2026-12-23 in GUI AutoCAD 2022, BricsCAD V25.2 and V27.1 for a
;;;; LINE, CIRCLE, ARC, LWPOLYLINE, TEXT, MTEXT, INSERT and POINT
;;;; (probes/sunset/probe-property-values.lsp). The products also have names not
;;;; in the table -- shadows, materials, hyperlinks, annotation, the measures of
;;;; a text: they are unknown here, an error, not a made-up value.

(defparameter *object-properties*
  '(("Angle"       (:line)                      :ro :ro :angle)
    ("Area"        (:circle)                    :ro :rw :area)
    ("Area"        (:arc :lwpolyline)           :ro :ro :area)
    ("BlockId"     t                            :ro :ro :owner)
    ("OwnerId"     t                            :ro :ro :owner)
    ("ObjectId"    t                            :ro :ro :self)
    ("Color"       t                            :rw :rw :color)
    ("Delta"       (:line)                      :ro :rw :delta)
    ("Handle"      t                            :ro :ro :handle)
    ("IsErased"    t                            :ro :ro :erased)
    ("IsPeriodic"  (:line :circle :arc :lwpolyline) :ro :ro :periodic)
    ("IsPlanar"    (:line :circle :arc :lwpolyline :text :mtext :insert :point) :ro :ro :planar)
    ("Layer"       t                            nil :rw (:layer 8 "0"))
    ("LayerId"     t                            :rw :rw (:layer 8 "0"))
    ("Linetype"    t                            nil :rw (:ltype 6 "ByLayer"))
    ("LinetypeId"  t                            :rw :rw (:ltype 6 "ByLayer"))
    ("LinetypeScale" (:insert)                  :ro :rw (:real 48 1d0))
    ("LinetypeScale" t                          :rw :rw (:real 48 1d0))
    ("LineWeight"  t                            :rw :rw (:integer 370 -1))
    ("Transparency" t                           :rw :rw (:integer 440 -1))
    ("PlotStyleName" t                          :ro :ro :plot-style)
    ("PlotStyle"   t                            nil :ro :plot-style)
    ("Visible"     t                            :rw :rw (:integer 60 0))
    ("Thickness"   (:line :circle :arc :lwpolyline :text :point) :rw :rw (:real 39 0d0))
    ("Normal"      (:line :insert :point)       :rw nil (:point 210 (0d0 0d0 1d0)))
    ("Normal"      (:circle :arc)               :ro :rw (:point 210 (0d0 0d0 1d0)))
    ("Normal"      (:lwpolyline :text :mtext)   :rw :rw (:point 210 (0d0 0d0 1d0)))
    ("Length"      (:line)                      :ro :rw :length)
    ("Length"      (:arc :lwpolyline)           :ro :ro :length)
    ("StartParam"  (:line :circle :arc :lwpolyline) :ro :ro :start-param)
    ("EndParam"    (:line :circle :arc :lwpolyline) :ro :ro :end-param)
    ("StartPoint"  (:line)                      :rw :rw (:point 10 nil))
    ("EndPoint"    (:line)                      :rw :rw (:point 11 nil))
    ("StartPoint"  (:arc)                       :ro :ro :start-point)
    ("EndPoint"    (:arc)                       :ro :ro :end-point)
    ("StartPoint"  (:lwpolyline)                nil :ro :start-point)
    ("EndPoint"    (:lwpolyline)                nil :ro :end-point)
    ("Center"      (:circle :arc)               :rw :rw (:point 10 nil))
    ("Radius"      (:circle :arc)               :rw :rw (:real 40 0d0))
    ("Diameter"    (:circle)                    :rw :rw :diameter)
    ("Circumference" (:circle)                  :rw :rw :circumference)
    ("StartAngle"  (:arc)                       :rw :rw (:real 50 0d0))
    ("EndAngle"    (:arc)                       :rw :rw (:real 51 0d0))
    ("TotalAngle"  (:arc)                       :ro :rw :total-angle)
    ("Closed"      (:lwpolyline)                :rw :rw (:bit 70 1))
    ("Elevation"   (:lwpolyline)                :rw :rw (:real 38 0d0))
    ("ConstantWidth" (:lwpolyline)              :rw :rw :constant-width)
    ("HasWidth"    (:lwpolyline)                :ro :ro :has-width)
    ("HasBulges"   (:lwpolyline)                :ro :ro :has-bulges)
    ("IsOnlyLines" (:lwpolyline)                :ro :ro :only-lines)
    ("Vertices"    (:lwpolyline)                nil :ro :vertices)
    ("TextString"  (:text)                      :rw :rw (:string 1 ""))
    ("Contents"    (:text)                      nil :rw (:string 1 ""))
    ("Contents"    (:mtext)                     :rw :rw :mtext-contents)
    ("Height"      (:text)                      :rw :rw (:real 40 0d0))
    ("Rotation"    (:text :mtext :insert)       :rw :rw (:real 50 0d0))
    ("Oblique"     (:text)                      :rw :rw (:real 51 0d0))
    ("WidthFactor" (:text)                      :rw :rw (:real 41 1d0))
    ("TextStyle"   (:text :mtext)               nil :rw (:style 7 "Standard"))
    ("TextStyleId" (:text :mtext)               :rw :rw (:style 7 "Standard"))
    ("HorizontalMode" (:text)                   :rw :rw (:integer 72 0))
    ("VerticalMode" (:text)                     :rw :rw (:integer 73 0))
    ("AlignmentPoint" (:text)                   :ro :ro (:point 11 (0d0 0d0 0d0)))
    ("IsMirroredInX" (:text)                    :rw :rw (:bit 71 2))
    ("IsMirroredInY" (:text)                    :rw :rw (:bit 71 4))
    ("TextHeight"  (:mtext)                     :rw :rw (:real 40 0d0))
    ("Width"       (:mtext)                     :rw :rw (:real 41 0d0))
    ("Attachment"  (:mtext)                     :rw :rw (:integer 71 1))
    ("Location"    (:mtext)                     :rw :rw (:point 10 nil))
    ("Position"    (:text :insert)              :rw :rw (:point 10 nil))
    ("Position"    (:mtext)                     nil :rw (:point 10 nil))
    ("Position"    (:point)                     :rw nil (:point 10 nil))
    ("PositionPoint" (:point)                   nil :rw (:point 10 nil))
    ("BlockTableRecord" (:insert)               :ro nil :block-record)
    ("ScaleFactors" (:insert)                   :rw nil :scale-factors)
    ("ScaleX"      (:insert)                    nil :rw (:real 41 1d0))
    ("ScaleY"      (:insert)                    nil :rw (:real 42 1d0))
    ("ScaleZ"      (:insert)                    nil :rw (:real 43 1d0))
    ;; probes/sunset/probe-mesh-members.lsp
    ("NumberOfVertices" (:mesh)                 :ro nil :mesh-points)
    ("NumberOfEdges" (:mesh)                    :ro nil :mesh-edges)
    ("NumberOfFaces" (:mesh)                    :ro nil :mesh-sides)
    ("Watertight"  (:mesh)                      :ro nil :mesh-closed))
  "The generic object properties: (NAME KINDS AUTOCAD BRICSCAD ACCESS). KINDS is T or
the entity kinds; AUTOCAD and BRICSCAD are :RW, :RO, or NIL when the product has no
such property of these kinds; ACCESS is (TYPE GROUP DEFAULT) for a DXF group, or a
keyword of %COMPUTED-PROPERTY.")

(defun %property-access (row)
  "How the dialect's product has the property of ROW: :RW, :RO or NIL. A dialect of
neither product has what one of them has, writable when one lets it be."
  (destructuring-bind (name kinds autocad bricscad access) row
    (declare (ignore name kinds access))
    (case (%current-product)
      (:autocad autocad)
      (:bricscad bricscad)
      (t (if (or (eq autocad :rw) (eq bricscad :rw)) :rw (or autocad bricscad))))))

(defun %object-property-rows (entity)
  "The rows of *OBJECT-PROPERTIES* that hold for ENTITY in the dialect, one a name."
  (let ((rows '()))
    (dolist (row *object-properties* (nreverse rows))
      (when (and (or (eq t (second row)) (member (entity-handle-kind entity) (second row)))
                 (%property-access row)
                 (not (assoc (first row) rows :test #'string-equal)))
        (push row rows)))))

(defun %point-component (name)
  "The property and the index NAME, \"StartPoint/X\", selects, or NIL. BricsCAD has no
such names."
  (let ((slash (position #\/ name)))
    (and slash (= (length name) (+ slash 2))
         (not (eq :bricscad (%current-product)))
         (let ((index (position (char-upcase (char name (1+ slash))) "XYZ")))
           (and index (values (subseq name 0 slash) index))))))

(defun %point-property-p (row)
  (let ((access (fifth row)))
    (or (and (consp access) (eq :point (first access)))
        (member access '(:delta :start-point :end-point :scale-factors)))))

(defun %find-object-property (entity name)
  "(values ROW COMPONENT) of the property NAME of ENTITY, COMPONENT the index of the
coordinate that a name such as Center/X selects; NIL when there is none."
  (let ((rows (%object-property-rows entity)))
    (or (assoc name rows :test #'string-equal)
        (multiple-value-bind (base index) (%point-component name)
          (let ((row (and base (assoc base rows :test #'string-equal))))
            (and row (%point-property-p row) (values row index)))))))

;;; --- Reading ----------------------------------------------------------------

(defun %doubles (point)
  (mapcar (lambda (x) (coerce x 'double-float)) point))

(defun %entity-color-string (entity)
  "The Color of ENTITY: \"256\" for ByLayer, an index, or \"R,G,B\"."
  (let ((rgb (%entity-group-value entity 420)))
    (if (integerp rgb)
        (format nil "~D,~D,~D" (ldb (byte 8 16) rgb) (ldb (byte 8 8) rgb) (ldb (byte 8 0) rgb))
        (princ-to-string (or (%entity-group-value entity 62) 256)))))

(defun %entity-groups (entity code)
  (loop for pair in (entity-handle-data entity)
        when (and (consp pair) (eql code (car pair))) collect (cdr pair)))

(defun %computed-property (host entity ename key)
  (let ((curve (and (member key '(:area :length :start-param :end-param :start-point
                                  :end-point :total-angle :periodic))
                    (clautolisp.autolisp-host:host-curve-descriptor host ename))))
    (flet ((flag (value) (if value 1 0))
           (some-nonzero-p (&rest codes)
             (some (lambda (code)
                     (some (lambda (value) (and (realp value) (not (zerop value))))
                           (%entity-groups entity code)))
                   codes)))
      (ecase key
        (:owner (cdr (assoc 330 (host-entget host ename))))
        (:self ename)
        (:handle (if (eq :autocad (%current-product))
                     nil                ; measured
                     (%al-string (entity-handle-id entity))))
        (:color (%al-string (%entity-color-string entity)))
        (:erased 0)
        (:planar 1)
        (:plot-style (%al-string "ByColor"))
        (:periodic (flag (or (eq :circle (entity-handle-kind entity)) (getf curve :closed))))
        (:area (clautolisp.autolisp-host:curve-area curve))
        (:length (clautolisp.autolisp-host:curve-length curve))
        (:total-angle (clautolisp.autolisp-host:curve-total-angle curve))
        (:start-param (coerce (clautolisp.autolisp-host:curve-start-param curve) 'double-float))
        (:end-param (coerce (clautolisp.autolisp-host:curve-end-param curve) 'double-float))
        (:start-point (%doubles (clautolisp.autolisp-host:curve-start-point curve)))
        (:end-point (%doubles (clautolisp.autolisp-host:curve-end-point curve)))
        (:delta (mapcar #'- (%doubles (%entity-group-value entity 11))
                        (%doubles (%entity-group-value entity 10))))
        (:angle (destructuring-bind (x y &rest z)
                    (%computed-property host entity ename :delta)
                  (declare (ignore z))
                  (mod (if (and (zerop x) (zerop y)) 0d0 (atan y x)) (* 2 pi))))
        (:diameter (* 2d0 (%entity-group-value entity 40)))
        (:circumference (* 2 pi (%entity-group-value entity 40)))
        (:constant-width
         (coerce (or (%entity-group-value entity 43) (%entity-group-value entity 40) 0)
                 'double-float))
        (:has-width (flag (some-nonzero-p 40 41 43)))
        (:has-bulges (flag (some-nonzero-p 42)))
        (:only-lines (flag (not (some-nonzero-p 42))))
        (:vertices (length (%entity-groups entity 10)))
        ((:mesh-points :mesh-edges :mesh-sides :mesh-closed) (funcall '%mesh-count entity key))
        (:mtext-contents
         (%al-string (format nil "~{~A~}~A" (%entity-groups entity 3)
                             (or (%entity-group-value entity 1) ""))))
        (:block-record
         (let ((record (cador-find-table-record host :block-record
                                                (%entity-group-value entity 2))))
           (and record (handle->ename host (symbol-table-record-id record)))))
        (:scale-factors
         (mapcar (lambda (code) (coerce (or (%entity-group-value entity code) 1) 'double-float))
                 '(41 42 43)))))))

(defun %object-property-value (host entity ename row)
  (let ((access (fifth row)))
    (if (keywordp access)
        (%computed-property host entity ename access)
        (destructuring-bind (type group default) access
          (if (eq type :bit)
              (if (logtest default (or (%entity-group-value entity group) 0)) 1 0)
              (let ((value (or (%entity-group-value entity group) default)))
                (ecase type
                  (:string (%al-string value))
                  (:real (coerce value 'double-float))
                  (:integer value)
                  (:point (let ((point (%doubles value)))
                            (if (= 2 (length point)) (append point '(0d0)) point)))
                  ((:layer :ltype :style)
                   (let ((record (cador-find-table-record host type value)))
                     (and record (handle->ename host (symbol-table-record-id record))))))))))))

;;; --- Writing ----------------------------------------------------------------

(defun %put-entity-color-string (entity value)
  "Set the Color of ENTITY; false when VALUE is no colour. AutoCAD and BricsCAD make a
name they do not know ByBlock; AutoCAD does so with ByLayer, BricsCAD with an
integer. A dialect of neither product takes both, and refuses an unknown name."
  (let* ((product (%current-product))
         (string (%com-string value))
         (index (cond ((integerp value) (if (eq :bricscad product) 0 value))
                      ((null string) nil)
                      ((ignore-errors (parse-integer string)))
                      ((and (string-equal string "BYLAYER") (not (eq :autocad product))) 256)
                      ((string-equal string "BYBLOCK") 0)))
         (rgb (and string (not index)
                   (let ((parts (mapcar (lambda (part)
                                          (ignore-errors (parse-integer part)))
                                        (uiop:split-string string :separator ","))))
                     (and (= 3 (length parts))
                          (every (lambda (part) (and part (<= 0 part 255))) parts)
                          parts)))))
    (when (and string (not index) (not rgb) (member product '(:autocad :bricscad)))
      (setf index 0))
    (flet ((drop (code)
             (setf (entity-handle-data entity)
                   (remove-if (lambda (pair) (and (consp pair) (eql code (car pair))))
                              (entity-handle-data entity)))))
      (cond
        (rgb (destructuring-bind (r g b) rgb
               (%entity-set-group entity 62 (clautolisp.autolisp-runtime:aci-nearest-index r g b))
               (%entity-set-group entity 420 (logior (ash r 16) (ash g 8) b)))
             t)
        ((and index (<= 0 index 256))
         (drop 420)
         (%entity-set-group entity 62 index)
         (when (= index 256) (drop 62))
         t)))))

(defun %put-computed-property (entity key value)
  "Set the computed property KEY of ENTITY; false when it does not take VALUE."
  (let ((number (and (realp value) (coerce value 'double-float))))
    (flet ((radius (radius) (%entity-set-group entity 40 radius) t)
           (end-point (point) (%entity-set-group entity 11 point) t)
           (start () (%doubles (%entity-group-value entity 10)))
           (end () (%doubles (%entity-group-value entity 11))))
      (case key
        (:color (%put-entity-color-string entity value))
        (:mtext-contents
         (when (%com-string value)
           (setf (entity-handle-data entity)
                 (remove-if (lambda (pair) (and (consp pair) (eql 3 (car pair))))
                            (entity-handle-data entity)))
           (%entity-set-group entity 1 (%com-string value))
           t))
        (:delta
         (let ((delta (%maybe-com-point value)))
           (when (= 3 (length delta)) (end-point (mapcar #'+ (start) delta)))))
        (:scale-factors
         (let ((factors (%maybe-com-point value)))
           (when (= 3 (length factors))
             (loop for code in '(41 42 43) for factor in factors
                   do (%entity-set-group entity code factor))
             t)))
        (:constant-width
         (when number
           (%entity-set-group entity 43 number)
           (dolist (pair (entity-handle-data entity) t)
             (when (and (consp pair) (member (car pair) '(40 41)))
               (setf (cdr pair) number)))))
        (:length
         (let* ((delta (mapcar #'- (end) (start)))
                (length (sqrt (reduce #'+ (mapcar #'* delta delta)))))
           (when (and number (plusp number) (plusp length))
             (end-point (mapcar (lambda (a d) (+ a (* d (/ number length))))
                                (start) delta)))))
        (:diameter (when (and number (plusp number)) (radius (/ number 2))))
        (:circumference (when (and number (plusp number)) (radius (/ number 2 pi))))
        (:area (when (and number (plusp number)) (radius (sqrt (/ number pi)))))
        (:total-angle
         (when number
           (%entity-set-group entity 51 (mod (+ (%entity-group-value entity 50) number)
                                             (* 2 pi)))
           t))))))

(defun %put-object-property (host entity row value)
  "Set the property of ROW of ENTITY; false when it does not take VALUE."
  (let ((access (fifth row)))
    (if (keywordp access)
        (%put-computed-property entity access value)
        (destructuring-bind (type group default) access
          (let ((new
                  (ecase type
                    (:string (or (%com-string value)
                                 ;; BricsCAD writes the number
                                 (and (realp value) (eq :bricscad (%current-product))
                                      (princ-to-string value))))
                    (:real (and (realp value)
                                (or (plusp value) (not (eql group 40))
                                    (eq :bricscad (%current-product)))
                                (coerce value 'double-float)))
                    (:integer (and (integerp value) value))
                    (:bit (and (integerp value)
                               (let ((flags (or (%entity-group-value entity group) 0)))
                                 (if (zerop value)
                                     (logandc2 flags default)
                                     (logior flags default)))))
                    (:point (let ((point (%maybe-com-point value)))
                              (and (member (length point) '(2 3))
                                   (append point (when (= 2 (length point)) '(0d0))))))
                    ((:layer :ltype :style)
                     (let ((record (and (typep value 'clautolisp.autolisp-runtime:autolisp-ename)
                                        (%find-table-record-by-id
                                         host
                                         (clautolisp.autolisp-runtime:autolisp-ename-value
                                          value)))))
                       (and record (eq type (symbol-table-record-kind record))
                            (symbol-table-record-name record)))))))
            (when new
              (%entity-set-group entity group new)
              t))))))

;;; --- The host operations ----------------------------------------------------

(defun %object-of-ename (host ename)
  "The live entity of ENAME, the table record it names, or NIL."
  (let* ((handle (and (typep ename 'clautolisp.autolisp-runtime:autolisp-ename)
                      (clautolisp.autolisp-runtime:autolisp-ename-value ename)))
         (entity (and handle (safe-find-entity (cador-active-drawing host) handle))))
    (cond ((and entity (not (entity-handle-deleted-p entity))) entity)
          (handle (%find-table-record-by-id host handle)))))

(defmethod clautolisp.autolisp-host:host-object-properties ((host cador) ename)
  (let ((object (%object-of-ename host ename)))
    (cond ((typep object 'entity-handle)
           (values (sort (mapcar (lambda (row)
                                   (list (first row) (eq :ro (%property-access row))))
                                 (%object-property-rows object))
                         #'string< :key #'first)
                   t))
          (object (values (list* (list "Name" nil)
                                 (when (eq :layer (symbol-table-record-kind object))
                                   (list (list "Color" nil))))
                          t))
          (t (values nil nil)))))

(defmethod clautolisp.autolisp-host:host-object-property ((host cador) ename name)
  (let ((object (%object-of-ename host ename)))
    (cond
      ((typep object 'entity-handle)
       (multiple-value-bind (row component) (%find-object-property object name)
         (if row
             (let ((value (%object-property-value host object ename row)))
               (values (if component (nth component value) value)
                       (%property-access row)))
             (values nil nil))))
      ((null object) (values nil nil))
      ((string-equal name "Name")
       (values (%al-string (symbol-table-record-name object)) :rw))
      ((and (string-equal name "Color") (eq :layer (symbol-table-record-kind object)))
       (values (%al-string (princ-to-string
                            (abs (or (cdr (assoc 62 (symbol-table-record-data object))) 7))))
               :rw))
      (t (values nil nil)))))

(defmethod clautolisp.autolisp-host:host-put-object-property ((host cador) ename name value)
  (let ((object (%object-of-ename host ename)))
    (when (typep object 'entity-handle)
      (multiple-value-bind (row component) (%find-object-property object name)
        (when (and row (eq :rw (%property-access row)))
          (when component
            (let ((point (%object-property-value host object ename row)))
              (setf value (and (realp value)
                               (substitute-if value (constantly t) (copy-list point)
                                              :start component :end (1+ component))))))
          (%call-signalling-changes-once
           (lambda () (%put-object-property host object row value))))))))
