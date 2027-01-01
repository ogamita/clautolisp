(in-package #:clautolisp.cador)

;;;; The collections of Document (activex-emulation-2, slice 2): Dictionaries and their
;;;; XRecords, Groups, RegisteredApplications, UserCoordinateSystems, Views, Viewports,
;;;; SelectionSets, and SummaryInfo. What each product answers was measured 2026-12-23 in
;;;; GUI AutoCAD 2022, BricsCAD V25.2 and V27.1 (probes/sunset/probe-activex-step2b.lsp).
;;;;
;;;; A dictionary, a group and an XRecord are the objects of the drawing DICTSEARCH and
;;;; ENTGET show; the records are those of the symbol tables. A selection set is ActiveX's
;;;; own, and lives in its document's session.

(defun %bricscad-p () (eq :bricscad (%current-product)))

(defun %missing-key-error (what key)
  (%automation-error "Automation Error. Key not found: ~A ~A" what key))

;;; --- The arguments -----------------------------------------------------------------

(defun %com-list (value)
  "The elements of VALUE, a list, or an array in a VARIANT or not."
  (if (listp value)
      value
      (let ((unwrap clautolisp.autolisp-runtime:*com-point-unwrap-hook*))
        (or (and unwrap (funcall unwrap value))
            (%automation-error "Automation Error. An array was expected, got ~S." value)))))

(defun %com-plain (value)
  "VALUE out of its VARIANT: a CL string, a number, or the list of an array."
  (cond ((typep value 'clautolisp.autolisp-runtime:autolisp-variant)
         (let ((content (clautolisp.autolisp-runtime:autolisp-variant-value value)))
           (if (and (consp content) (eq :array (car content)))
               (mapcar #'%com-plain (%com-list value))
               (%com-plain (if (consp content) (cdr content) content)))))
        ((%com-string value))
        (t value)))

(defun %com-key (value)
  "The key an Item method takes: a CL string or an integer."
  (let ((key (%com-plain value)))
    (if (or (stringp key) (integerp key))
        key
        (%automation-error "Automation Error. Item expects a name or an index, got ~S." value))))

(defun %vla-handle (host vla)
  "The handle of the entity VLA is, or an error."
  (or (and (typep vla 'clautolisp.autolisp-runtime:autolisp-vla-object)
           (cador-com-object-backing-ename (resolve-vla-object host vla 'vlax-invoke-method)))
      (%automation-error "Automation Error. An entity was expected, got ~S." vla)))

(defun %handle->vla (host handle)
  (host-vlax-ename->vla-object host (handle->ename host handle)))

(defun %live-handle-p (host handle)
  (and (safe-find-entity (cador-active-drawing host) handle) t))

;;; --- Dictionaries --------------------------------------------------------------------

(defun %object-collection-kind (host handle)
  "What the wrapper of the object HANDLE is besides an entity: NIL, :XRECORD, :SORTENTSTABLE, :PLOTSETTINGS, or
(KIND . HANDLE), KIND one of :DICTIONARIES, the root, :GROUPS, :MATERIALS, :PLOT-CONFIGURATIONS,
:DICTIONARY and :GROUP."
  (let* ((drawing (cador-active-drawing host))
         (entity (safe-find-entity drawing handle)))
    (case (and entity (entity-handle-kind entity))
      (:xrecord :xrecord)
      (:sortentstable :sortentstable)
      (:plotsettings :plotsettings)
      (:group (cons :group handle))
      (:dictionary
       (let ((root (clautolisp.drawing:drawing-root-dictionary-handle drawing)))
         (cons (cond ((null root) :dictionary)
                     ((equalp handle root) :dictionaries)
                     ((equalp handle (clautolisp.drawing:dictionary-member-handle
                                      drawing root "ACAD_GROUP"))
                      :groups)
                     ((equalp handle (clautolisp.drawing:dictionary-member-handle
                                      drawing root "ACAD_MATERIAL"))
                      :materials)
                     ((equalp handle (clautolisp.drawing:dictionary-member-handle
                                      drawing root "ACAD_PLOTSETTINGS"))
                      :plot-configurations)
                     (t :dictionary))
               handle))))))

(defun %collection-type (object)
  "The keyword of OBJECT's collection kind, or NIL."
  (let ((kind (cador-com-object-collection-kind object)))
    (if (consp kind) (car kind) kind)))

(defun %dictionary-type-p (type) (member type '(:dictionaries :groups :materials :plot-configurations :dictionary)))

(defun %dictionary-entries (host handle)
  "The (KEY . HANDLE) entries of the dictionary HANDLE whose objects are there, by key."
  (sort (remove-if-not (lambda (entry) (%live-handle-p host (cdr entry)))
                       (copy-list (clautolisp.drawing:dictionary-object-entries
                                   (cador-active-drawing host) handle)))
        #'string-lessp :key #'car))

(defun %dictionary-member (host handle key)
  "The handle of the entry KEY, a name or an index, of the dictionary HANDLE."
  (let ((entries (%dictionary-entries host handle)))
    (or (cdr (if (integerp key)
                 (and (<= 0 key) (nth key entries))
                 (assoc key entries :test #'string-equal)))
        (if (integerp key)
            (%automation-error "Automation Error. Invalid index: ~D" key)
            (%missing-key-error "dictionary entry" key)))))

(defun %owning-dictionary (host handle)
  "(values DICTIONARY-HANDLE KEY) of the entry the object HANDLE is, or NIL."
  (let* ((drawing (cador-active-drawing host))
         (entity (safe-find-entity drawing handle))
         (owner (and entity (%entity-group-value entity 330)))
         (entry (and (stringp owner)
                     (clautolisp.drawing:find-dictionary drawing owner)
                     (rassoc handle (clautolisp.drawing:dictionary-object-entries drawing owner)
                             :test #'equalp))))
    (and entry (values owner (car entry)))))

(defun %add-dictionary-object (host dictionary key dxf)
  "The VLA-object of the entry KEY of DICTIONARY, a new object of the groups DXF unless
there is one of the same type."
  (when (%refused-record-name-p key)
    (%automation-error "Automation Error. Invalid name: ~S" key))
  (let* ((drawing (cador-active-drawing host))
         (present (cdr (assoc key (%dictionary-entries host dictionary) :test #'string-equal))))
    (cond ((null present)
           (let ((handle (entity-handle-id (clautolisp.drawing:add-entity drawing dxf :object-p t))))
             ;; an entry whose object was erased gives its place
             (clautolisp.drawing:dictionary-remove-entry drawing dictionary key)
             (clautolisp.drawing:dictionary-add-entry drawing dictionary key handle)
             (%handle->vla host handle)))
          ((equal (cdr (assoc 0 dxf))
                  (cdr (assoc 0 (entity-handle-data (safe-find-entity drawing present)))))
           (%handle->vla host present))
          (t (%automation-error "Automation Error. Duplicate key: ~A" key)))))

(defun %dictionary-dxf ()
  (list (cons 0 "DICTIONARY") (cons 330 "0") (cons 100 "AcDbDictionary") (cons 280 0) (cons 281 1)))

(defun %xrecord-dxf ()
  (list (cons 0 "XRECORD") (cons 330 "0") (cons 100 "AcDbXrecord") (cons 280 1)))

(defun %group-dxf ()
  (list (cons 0 "GROUP") (cons 330 "0") (cons 100 "AcDbGroup") (cons 300 "") (cons 70 0)
        (cons 71 1)))

(defun %erase-dictionary-object (host handle)
  "Erase the object HANDLE, what it holds if it is a dictionary, and its entry."
  (let* ((drawing (cador-active-drawing host))
         (entity (safe-find-entity drawing handle)))
    (when (equalp handle (clautolisp.drawing:drawing-root-dictionary-handle drawing))
      (%automation-error "Automation Error. The named object dictionary cannot be erased."))
    (when entity
      (multiple-value-bind (owner key) (%owning-dictionary host handle)
        (when (eq :dictionary (entity-handle-kind entity))
          (dolist (entry (%dictionary-entries host handle))
            (%erase-dictionary-object host (cdr entry))))
        (when owner (clautolisp.drawing:dictionary-remove-entry drawing owner key))
        (when (eq :group (entity-handle-kind entity))
          (%note-group-members host handle (%members-of-group (entity-handle-data entity)) '()))
        (%forget-extension-dictionary host handle)
        (%entity-delete host entity))))
  nil)

(defun %rename-dictionary-entry (host dictionary old new)
  (let ((drawing (cador-active-drawing host)))
    (%dictionary-member host dictionary old)
    (when (%refused-record-name-p new)
      (%automation-error "Automation Error. Invalid name: ~S" new))
    (or (string-equal old new)
        (clautolisp.drawing:dictionary-rename-entry drawing dictionary old new)
        (%automation-error "Automation Error. Duplicate key: ~A" new))
    nil))

(defun %rename-style (host entity name value)
  "Give ENTITY, a style in a dictionary, the name VALUE, that of its property NAME: true when it has got it."
  (let ((new (%string-value value name)))
    (multiple-value-bind (dictionary old) (%owning-dictionary host (entity-handle-id entity))
      (cond ((null dictionary) nil)
            ((string= new "") (%refuse-value name value))
            ;; AutoCAD says nothing of a name that another style has
            ((and (not (string-equal new old)) (assoc new (%dictionary-entries host dictionary) :test #'string-equal))
             (when (%bricscad-p) (%refuse-value name value)))
            (t (%rename-dictionary-entry host dictionary old new)
               t)))))

(defun %object-handle-of-kind (object)
  (cdr (cador-com-object-collection-kind object)))

(defun %add-dictionary-of-class (host object args)
  "Dictionary.AddObject(Keyword, ObjectName)."
  (let ((class (%com-plain (second args))))
    (%add-dictionary-object
     host (%object-handle-of-kind object) (%string-argument (first args))
     (cond ((equalp class "AcDbDictionary") (%dictionary-dxf))
           ((equalp class "AcDbXrecord")
            (clautolisp.autolisp-runtime:report-vendor-divergence
             "document-method" "vlax-invoke-method" "AddObject of an AcDbXrecord" "an error: use AddXRecord" "it is made")
            (when (eq :autocad (%current-product))
              (%automation-error "Automation Error. AddObject makes no AcDbXrecord: use AddXRecord."))
            (%xrecord-dxf))
           ((equalp class "AcDbTableStyle") (funcall '%table-style-dxf host))
           ((equalp class "AcDbMLeaderStyle") (funcall '%mleader-style-dxf host))
           ((equalp class "AcDbSortentsTable")
            (funcall '%sort-table-dxf host (%object-handle-of-kind object)))
           (t (%automation-error "Automation Error. AddObject cannot make a ~A here." class))))))

;;; --- XRecords ------------------------------------------------------------------------

(defun %xrecord-pairs (entity)
  "The data groups of the XRECORD ENTITY: what follows its 280."
  (rest (member 280 (entity-handle-data entity) :key #'car)))

(defun %group-variant (code value)
  "VALUE of the DXF group CODE as the VARIANT the products give."
  (cond ((stringp value) (%com-variant :string (%al-string value)))
        ((consp value) (%wrap-com-point (mapcar (lambda (x) (coerce x 'double-float)) value)))
        ((and (integerp value) (<= 290 code 299) (%bricscad-p)) (%vlax-boolean (plusp value)))
        ((floatp value) (%com-variant :double (coerce value 'double-float)))
        ((and (integerp value) (or (<= 90 code 99) (<= 420 code 429) (<= 440 code 459) (= code 1071)))
         (%com-variant :long value))
        ((integerp value) (%com-variant :short value))
        (t value)))

(defun %com-array (type values)
  "The bare array of VALUES; their list without the builtins."
  (let ((wrap clautolisp.autolisp-runtime:*com-array-wrap-hook*))
    (if wrap (funcall wrap type values) values)))

(defun %xrecord-get-data (host object)
  "What GetXRecordData gives: the arrays of the types and of the values, NIL twice when
there is no data."
  (let ((pairs (%xrecord-pairs (%resolve-backing-entity host object))))
    (if (null pairs)
        (list nil nil)
        (list (%com-array :short (mapcar #'car pairs))
              (%com-array :variant (loop for (code . value) in pairs
                                         collect (%group-variant code value)))))))

(defun %xrecord-value-of-type (code value)
  "VALUE converted to the type of the group CODE as a VARIANT is, or as it is when the group takes any
(probe-odd-method-arguments-4.lsp, 2026-12-31)."
  (when (and (<= 60 code 299) (%com-symbol-named-p value ":VLAX-TRUE")) (setf value -1))
  (when (and (<= 60 code 299) (%com-symbol-named-p value ":VLAX-FALSE")) (setf value 0))
  (flet ((refuse () (%automation-error "Automation Error. The group ~D cannot hold ~S." code value))
         (number () (if (stringp value)
                        (let ((text (string-trim " " value)))
                          (or (and (plusp (length text)) (every (lambda (c) (find c "+-.0123456789")) text)
                                   (ignore-errors (let ((*read-eval* nil)) (let ((read (read-from-string text))) (and (realp read) read)))))
                              nil))
                        value)))
    (cond ((and (realp value) (or (<= 0 code 4) (<= 6 code 9) (<= 300 code 309)))
           ;; BricsCAD leaves it empty
           (cond ((%bricscad-p) "") ((integerp value) (princ-to-string value))
                 ((= value (ftruncate value)) (format nil "~D" (truncate value)))
                 (t (string-right-trim "0" (format nil "~F" value)))))
          ((and (stringp value) (or (<= 38 code 59) (<= 140 code 149))) (or (number) (refuse)))
          ((and (or (realp value) (stringp value)) (or (<= 60 code 79) (<= 90 code 99) (<= 170 code 179) (<= 270 code 299)))
           (let* ((number (or (number) (refuse))) (integer (if (< (abs number) 1d10) (round number) (refuse))))
             (cond ((<= 90 code 99) (if (typep integer '(signed-byte 32)) integer (refuse)))
                   ((not (typep integer '(signed-byte 16))) (refuse))
                   ((and (<= 290 code 299) (%bricscad-p)) (if (zerop integer) 0 1))
                   ((<= 280 code 299) (if (and (minusp integer) (%bricscad-p)) integer (logand integer 255)))
                   (t integer))))
          (t value))))

(defun %xrecord-value (code value)
  "VALUE as the group CODE stores it, or an error."
  (let ((value (%xrecord-value-of-type code (%com-plain value))))
    (cond ((and (consp value) (every #'realp value))
           (mapcar (lambda (x) (coerce x 'double-float)) (if (= 2 (length value)) (append value (list 0d0)) value)))
          ((and (realp value) (or (<= 10 code 59) (<= 110 code 149) (<= 210 code 239)
                                  (<= 460 code 469) (<= 1010 code 1059)))
           (coerce value 'double-float))
          ((or (stringp value) (realp value)) value)
          (t (%automation-error "Automation Error. The group ~D cannot hold ~S." code value)))))

(defun %xrecord-set-data (host object args)
  "XRecord.SetXRecordData(Type, Data). A list in a plain list of values is refused by
BricsCAD."
  (let ((entity (%resolve-backing-entity host object))
        (codes (mapcar #'%com-plain (%com-list (first args))))
        (values (%com-list (second args))))
    (unless (and (= (length codes) (length values)) (every #'integerp codes))
      (%automation-error "Automation Error. SetXRecordData needs as many values as group codes."))
    (when (and (%bricscad-p) (listp (second args)) (some #'consp values))
      (%automation-error "Automation Error. A list in the list of values: use an array."))
    (let* ((data (entity-handle-data entity))
           (kept (ldiff data (%xrecord-pairs entity))))
      (setf (entity-handle-data entity)
            (append kept (loop for code in codes
                               for value in values
                               collect (cons code (%xrecord-value code value)))))
      (clautolisp.drawing:note-drawing-modified (cador-active-drawing host)))
    nil))

;;; --- Groups ---------------------------------------------------------------------------

(defun %group-handles (host handle)
  "The handles of the entities in the group HANDLE that are there."
  (loop for (code . value) in (entity-handle-data
                               (safe-find-entity (cador-active-drawing host) handle))
        when (and (eql code 340) (stringp value) (%live-handle-p host value))
          collect value))

(defun %members-of-group (data)
  "The handles in the groups 340 of DATA, those of erased entities too."
  (loop for pair in data
        when (and (consp pair) (eql 340 (car pair))) collect (princ-to-string (cdr pair))))

(defun %note-group-members (host group before after)
  "The entities of the group with the handle GROUP were BEFORE, and are AFTER: each has the group among its reactors, after
those it had, and loses it when it leaves (probe-group-reactors.lsp)."
  (flet ((entities (handles others)
           (loop for handle in (remove-duplicates (set-difference handles others :test #'equalp) :test #'equalp)
                 for entity = (safe-find-entity (cador-active-drawing host) handle :include-deleted t)
                 when entity collect entity)))
    (dolist (entity (entities before after))
      (setf (entity-handle-data entity) (funcall '%without-reactor (entity-handle-data entity) group)))
    (dolist (entity (entities after before))
      (let ((present (funcall '%reactors-of entity)))
        (unless (member group present :test #'equalp)
          (funcall '%put-reactors entity (append present (list group))))))))

(defun %set-group-handles (host handle handles)
  (let ((entity (safe-find-entity (cador-active-drawing host) handle)))
    (%note-group-members host handle (%members-of-group (entity-handle-data entity)) handles)
    (setf (entity-handle-data entity)
          (append (remove 340 (entity-handle-data entity) :key #'car)
                  (mapcar (lambda (member) (cons 340 member)) handles)))
    (clautolisp.drawing:note-drawing-modified (cador-active-drawing host))
    nil))

(defun %objects-in (array)
  "The elements of ARRAY, for the entities of a group; BricsCAD passes over numbers."
  (let ((elements (%com-list array)))
    (if (and (%bricscad-p) (not (atom elements))) (remove-if #'realp elements) elements)))

(defun %group-append (host object args)
  (let* ((handle (%object-handle-of-kind object))
         (present (%group-handles host handle))
         (new (mapcar (lambda (vla) (%vla-handle host vla)) (%objects-in (first args)))))
    (when (and (null new) (eq :autocad (%current-product)))
      (%automation-error "Automation Error. AppendItems needs an entity."))
    (when (or (intersection new present :test #'equalp)
              (/= (length new) (length (remove-duplicates new :test #'equalp))))
      (%automation-error "Automation Error. The entity is already in the group."))
    (%set-group-handles host handle (append present new))))

(defun %group-remove (host object args)
  (let* ((handle (%object-handle-of-kind object))
         (present (%group-handles host handle))
         (gone (mapcar (lambda (vla) (%vla-handle host vla)) (%objects-in (first args)))))
    (when (and (null (first args)) (eq :autocad (%current-product)))
      (%automation-error "Automation Error. RemoveItems needs an array of objects."))
    (when (set-difference gone present :test #'equalp)
      (%automation-error "Automation Error. The entity is not in the group."))
    (%set-group-handles host handle
                        (remove-if (lambda (h) (member h gone :test #'equalp)) present))))

(defparameter *group-properties* '("Layer" "Color" "Linetype" "LinetypeScale" "Lineweight" "Visible")
  "The properties of a Group, which can only be set: each of its entities takes them.")

;;; --- The records of the symbol tables ----------------------------------------------------

(defparameter *record-classes*
  '((:appid "APPID:" "AutoCAD.RegisteredApplication" "AcDbRegAppTableRecord")
    (:ucs   "UCS:"   "AutoCAD.UCS"                   "AcDbUCSTableRecord")
    (:vport "VPORT:" "AutoCAD.Viewport"              "AcDbViewportTableRecord")
    (:view  "VIEW:"  "AutoCAD.View"                  "AcDbViewTableRecord"))
  "Table -> the prefix of its objects' keys, their ProgID and ObjectName.")

(defun %record-table (object)
  "The table of *RECORD-CLASSES* the record OBJECT is in, or NIL."
  (car (find (cador-com-object-progid object) *record-classes* :key #'third :test #'string-equal)))

(defun %record-object (host table name)
  (destructuring-bind (prefix progid class) (cdr (assoc table *record-classes*))
    (%live-com-object
     host (concatenate 'string prefix (string-upcase name))
     (lambda ()
       (let* ((object (make-cador-com-object :progid progid))
              (properties (cador-com-object-properties object)))
         (setf (gethash "Name" properties) (%al-string name)
               (gethash "ObjectName" properties) (%al-string class))
         object)))))

(defun %record-vla (host table name)
  (com-object->vla (%record-object host table name)))

(defun %rename-record (host object new-name)
  "Rename the record OBJECT is, before its Name property is stored."
  (let* ((table (%record-table object))
         (prefix (second (assoc table *record-classes*)))
         (old (%table-object-name object))
         (new (%com-string new-name))
         (record (cador-find-table-record host table old))
         (ids (cador-live-collection-ids host)))
    (when (or (null new) (%refused-record-name-p new)
              (and (eq table :appid) (string-equal old "ACAD")))
      (%automation-error "Automation Error. Invalid input: ~A cannot be renamed to ~S." old new-name))
    (when (and (cador-find-table-record host table new) (not (string-equal old new)))
      (%automation-error "Automation Error. Duplicate record name: ~A" new))
    (when record
      (remhash old (cador-table host table))
      (setf (symbol-table-record-name record) new
            (gethash new (cador-table host table)) record)
      (%set-table-record-group host table new 2 new)
      (remhash (concatenate 'string prefix (string-upcase old)) ids)
      (setf (gethash (concatenate 'string prefix (string-upcase new)) ids)
            (cador-com-object-id object))
      (when (and (eq table :ucs) (string-equal old (%getvar-string host "UCSNAME" "")))
        (host-set-derived-sysvar host "UCSNAME" new)))
    nil))

(defun %application-in-use-p (host name)
  "Whether an entity has extended data of the application NAME."
  (clautolisp.drawing:map-entities
   (lambda (entity)
     (dolist (cell (remove-if-not #'xdata-cell-p (entity-handle-data entity)))
       (when (and (consp (rest cell)) (find name (rest cell) :key (lambda (part) (%com-string (if (consp part) (first part) part))) :test #'equalp))
         (return-from %application-in-use-p t))))
   (cador-active-drawing host))
  nil)

(defun %delete-record (host object)
  (let ((table (%record-table object)) (name (%table-object-name object)))
    (when (or (and (eq table :appid)
                   ;; an application in use: an error on AutoCAD, deleted by BricsCAD
                   (or (string-equal name "ACAD") (and (not (%bricscad-p)) (%application-in-use-p host name))))
              (and (eq table :vport) (string-equal name "*Active")))
      (%refuse-delete name)
      (return-from %delete-record nil))
    (remhash name (cador-table host table))
    (when (and (eq table :ucs) (string-equal name (%getvar-string host "UCSNAME" "")))
      (host-set-derived-sysvar host "UCSNAME" ""))
    (setf (cador-com-object-released-p object) t)
    nil))

(defun %add-record (host table name data)
  (cador-add-table-record
   host (make-symbol-table-record :kind table :name name
                                  :data (list* (cons 0 (string-upcase (symbol-name table)))
                                               (cons 2 name) data)))
  (%record-vla host table name))

(defun %registered-applications-add (host object args)
  (declare (ignore object))
  (let* ((name (%require-record-name (%require-com-string-argument args "Add") "Add"))
         (drawing (cador-active-drawing host)))
    (clautolisp.drawing:register-appid drawing name)
    (%record-vla host :appid (symbol-table-record-name
                              (cador-find-table-record host :appid name)))))

(defun %views-add (host object args)
  "Views.Add(Name): on AutoCAD the current view, on BricsCAD one of 1 by 1 at the origin."
  (declare (ignore object))
  (let ((name (%require-record-name (%require-com-string-argument args "Add") "Add")))
    (if (cador-find-table-record host :view name)
        (%record-vla host :view name)
        (let ((data (copy-alist (cdr (assoc :view *entmake-table-record-defaults*)))))
          (unless (%bricscad-p)
            (multiple-value-bind (centre height) (%view host)
              (when (plusp height)
                (setf (cdr (assoc 40 data)) height
                      (cdr (assoc 10 data)) (copy-list centre)
                      (cdr (assoc 41 data)) (coerce (* height *zoom-aspect*) 'double-float)))))
          (%add-record host :view name data)))))

(defun %viewports-add (host object args)
  (declare (ignore object))
  (let ((name (%require-record-name (%require-com-string-argument args "Add") "Add")))
    (if (cador-find-table-record host :vport name)
        (%record-vla host :vport name)
        (%add-record host :vport name
                     (loop for (code . value) in (cdr (assoc :vport *entmake-table-record-defaults*))
                           collect (cons code (cond ((eq value :vport-aspect)
                                                     (coerce *zoom-aspect* 'double-float))
                                                    ((consp value) (copy-list value))
                                                    (t value))))))))

(defun %viewports-delete-configuration (host object args)
  (declare (ignore object))
  (let ((name (%require-com-string-argument args "DeleteConfiguration")))
    (unless (cador-find-table-record host :vport name)
      (%missing-key-error "viewport configuration" name))
    (remhash name (%cador-viewport-configurations host))
    (%delete-record host (%record-object host :vport name))))

;;; --- User coordinate systems ----------------------------------------------------------------

(defun %unit-vector (vector)
  (let ((length (sqrt (reduce #'+ (mapcar #'* vector vector)))))
    (when (< length 1d-12)
      (%automation-error "Automation Error. A UCS axis has no length."))
    (mapcar (lambda (x) (/ x length)) vector)))

(defun %three-doubles (value operator)
  (let ((point (%unwrap-com-point value operator)))
    (list (first point) (or (second point) 0d0) (or (third point) 0d0))))

(defun %ucs-add (host object args)
  "UserCoordinateSystems.Add(Origin, XAxisPoint, YAxisPoint, Name). AutoCAD refuses axes
that are not perpendicular."
  (declare (ignore object))
  (destructuring-bind (&optional origin x-point y-point name) args
    (let* ((name (%require-record-name (%require-com-string-argument (list name) "Add") "Add"))
           (origin (%three-doubles origin "Add"))
           (x (%unit-vector (mapcar #'- (%three-doubles x-point "Add") origin)))
           (y (%unit-vector (mapcar #'- (%three-doubles y-point "Add") origin))))
      (when (and (not (%bricscad-p)) (> (abs (reduce #'+ (mapcar #'* x y))) 1d-8))
        (%automation-error "Automation Error. The X and Y axes of the UCS are not perpendicular."))
      (when (cador-find-table-record host :ucs name)
        (remhash name (cador-table host :ucs)))
      (%add-record host :ucs name
                   (list (cons 70 0) (cons 10 origin) (cons 11 x) (cons 12 y) (cons 79 0)
                         (cons 146 0d0))))))

(defun %ucs-axes (host name)
  "(values ORIGIN X Y) of the UCS record NAME."
  (let ((data (symbol-table-record-data (cador-find-table-record host :ucs name))))
    (values (cdr (assoc 10 data)) (cdr (assoc 11 data)) (cdr (assoc 12 data)))))

(defun %activate-ucs (host name)
  (multiple-value-bind (origin x y) (%ucs-axes host name)
    (loop for (variable value) in (list (list "UCSNAME" name) (list "UCSORG" (copy-list origin))
                                        (list "UCSXDIR" (copy-list x)) (list "UCSYDIR" (copy-list y))
                                        (list "WORLDUCS"
                                              (if (and (every #'zerop origin)
                                                       (equalp x '(1 0 0)) (equalp y '(0 1 0)))
                                                  1 0)))
          do (host-set-derived-sysvar host variable value))
    ;; AutoCAD takes the elevation of the record too
    (let ((elevation (%num (or (cdr (assoc 146 (symbol-table-record-data (cador-find-table-record host :ucs name)))) 0))))
      (unless (= elevation (%num (%sysvar-value host "ELEVATION" 0)))
        (funcall '%report-member "a UCS made the ActiveUCS while ELEVATION is another than that of the UCS"
                 "ELEVATION becomes that of the UCS" "ELEVATION stays")
        (unless (%bricscad-p) (host-set-derived-sysvar host "ELEVATION" elevation))))
    nil))

(defun %ucs-matrix (host object args)
  "UCS.GetUCSMatrix: a 4 by 4 array, the axes in columns."
  (declare (ignore args))
  (multiple-value-bind (origin x y) (%ucs-axes host (%table-object-name object))
    (let ((z (list (- (* (second x) (third y)) (* (third x) (second y)))
                   (- (* (third x) (first y)) (* (first x) (third y)))
                   (- (* (first x) (second y)) (* (second x) (first y)))))
          (wrap clautolisp.autolisp-runtime:*com-array-wrap-hook*))
      (let ((rows (append (mapcar (lambda (&rest row)
                                    (mapcar (lambda (n) (+ 0d0 n)) row)) ; no -0.0
                                  x y z origin)
                          (list (list 0d0 0d0 0d0 1d0)))))
        (if wrap (funcall wrap :matrix rows) rows)))))

;;; --- The properties of the records --------------------------------------------------------------

(defparameter *record-properties*
  '((:ucs  ("Origin" 10 :point) ("XVector" 11 :vector) ("YVector" 12 :vector))
    (:view ("Center" 10 :point-2d) ("Height" 40 :real) ("Width" 41 :real) ("Direction" 11 :point)
           ("Target" 12 :point))
    (:vport ("LowerLeftCorner" 10 :point-2d) ("UpperRightCorner" 11 :point-2d)
            ("Center" 12 :point-2d "VIEWCTR") ("Height" 40 :real "VIEWSIZE")
            ("Direction" 16 :point "VIEWDIR") ("Target" 17 :point "TARGET")
            ("SnapRotationAngle" 50 :real "SNAPANG") ("SnapOn" 75 :flag "SNAPMODE")
            ("GridOn" 76 :flag "GRIDMODE") ("UCSIconOn" 74 :flag "UCSICON")
            ("OrthoOn" nil :flag "ORTHOMODE")))
  "Table -> (NAME GROUP TYPE VARIABLE); the active viewport reads and sets VARIABLE.")

(defun %record-property (object name)
  (let ((table (%record-table object)))
    (and table (assoc name (cdr (assoc table *record-properties*)) :test #'string-equal))))

(defun %active-viewport-p (object)
  (and (eq :vport (%record-table object)) (string-equal "*Active" (%table-object-name object))))

(defun %record-property-get (host object row)
  (destructuring-bind (name code type &optional variable) row
    (declare (ignore name))
    (let ((value (if (and variable (%active-viewport-p object))
                     (host-getvar host variable)
                     (cdr (assoc code (symbol-table-record-data
                                       (cador-find-table-record host (%record-table object)
                                                                (%table-object-name object))))))))
      (ecase type
        (:flag (%vlax-boolean (and (integerp value) (logtest 1 value))))
        (:real (coerce (or value 0) 'double-float))
        (:point-2d (%wrap-com-point
                    (%doubles (subseq (or value (if (eql code 11) '(1 1) '(0 0))) 0 2))))
        ((:point :vector) (%wrap-com-point (%doubles (or value '(0 0 0)))))))))

(defun %record-property-put (host object row value)
  (destructuring-bind (name code type &optional variable) row
    (let* ((table (%record-table object))
           (record-name (%table-object-name object))
           (new (ecase type
                  (:flag (if (or (eq value t) (%com-true-p value)) 1 0))
                  (:real (let ((new (%com-real-argument value name)))
                           ;; a viewport without a height on AutoCAD, a size below 0 on BricsCAD
                           (when (and (member code '(40 41))
                                      (if (%bricscad-p) (minusp new) (and (eq table :vport) (not (plusp new)))))
                             (%refuse-value name value))
                           new))
                  (:point-2d (subseq (%three-doubles value name) 0 2))
                  (:point (%three-doubles value name))
                  (:vector (%unit-vector (%three-doubles value name))))))
      (cond ((and variable (%active-viewport-p object))
             (cond ((string= variable "VIEWCTR") (%store-view host new (nth-value 1 (%view host))))
                   ((string= variable "VIEWSIZE") (%store-view host (%view host) new))
                   ((string= variable "UCSICON")
                    (host-setvar host variable
                                 (logior new (logandc2 (host-getvar host variable) 1))))
                   ((member variable '("VIEWDIR" "TARGET") :test #'string=)
                    (host-set-derived-sysvar host variable new))
                   (t (host-setvar host variable new))))
            (code
             ;; the height of a viewport changes and its width stays
             (when (and (eq table :vport) (eql code 40) (plusp new))
               (let ((data (symbol-table-record-data (cador-find-table-record host table record-name))))
                 (%set-table-record-group host table record-name 41
                                          (/ (* (%num (or (cdr (assoc 41 data)) 1)) (%num (or (cdr (assoc 40 data)) 1))) new))))
             (%set-table-record-group host table record-name code new)
             ;; the current UCS follows its record on AutoCAD
             (when (and (eq table :ucs) (not (%bricscad-p))
                        (string-equal record-name (%getvar-string host "UCSNAME" "")))
               (%activate-ucs host record-name))))
      nil)))

;;; --- Selection sets ------------------------------------------------------------------------------
;;;
;;; The members of a SelectionSet object are handles. CURRENT, what SSGET selected last, and
;;; PICKFIRST are two more sets: always counted on BricsCAD, from the first time the program
;;; asks for them on AutoCAD.

(defun %selection-sets-collection (host)
  (let ((collection
          (%live-com-object host "SELECTIONSETS"
                            (lambda () (make-cador-com-object :progid "AutoCAD.SelectionSets"
                                                              :collection-p t
                                                              :collection-kind :selection-sets)))))
    collection))

(defun %selection-set-object (host name kind)
  "The selection set NAME, made when there is none."
  (let* ((collection (%selection-sets-collection host))
         (present (find-if (lambda (object) (string-equal name (%table-object-name object)))
                           (cador-com-object-collection-members collection))))
    (or present
        (let ((object (%register-cador-com-object
                       host (make-cador-com-object :progid "AutoCAD.SelectionSet"
                                                   :collection-p t :collection-kind kind))))
          (setf (gethash "Name" (cador-com-object-properties object)) (%al-string name)
                (cador-com-object-collection-members collection)
                (append (cador-com-object-collection-members collection) (list object)))
          object))))

(defun %current-selection-set (host) (%selection-set-object host "CURRENT" :current-selection))
(defun %pickfirst-selection-set (host) (%selection-set-object host "PICKFIRST" :pickfirst-selection))

(defun %selection-set-objects (host)
  (when (%bricscad-p)
    (%current-selection-set host)
    (%pickfirst-selection-set host))
  (cador-com-object-collection-members (%selection-sets-collection host)))

(defun %selection-handles (host object)
  "The handles of the entities in the selection set OBJECT that are there."
  (remove-if-not (lambda (handle) (%live-handle-p host handle))
                 (case (cador-com-object-collection-kind object)
                   (:current-selection
                    (mapcar #'entity-handle-id (cador-previous-selection host)))
                   (:pickfirst-selection
                    (let ((set (cador-pickfirst host)))
                      (and set (mapcar #'entity-handle-id (pickset-members set)))))
                   (t (cador-com-object-collection-members object)))))

(defun %selection-sets-add (host object args)
  (declare (ignore object))
  (let ((name (%require-com-string-argument args "Add")))
    (when (or (string= "" name)
              (find name (%selection-set-objects host)
                    :key #'%table-object-name :test #'string-equal))
      (%automation-error "Automation Error. The selection set ~S cannot be added." name))
    (com-object->vla (%selection-set-object host name :selection-set))))

(defun %selection-sets-item (host key)
  "Item: AutoCAD distinguishes the case of the name, BricsCAD does not."
  (let ((objects (%selection-set-objects host)))
    (com-object->vla
     (or (if (integerp key)
             (and (<= 0 key) (nth key objects))
             (find key objects :key #'%table-object-name
                               :test (if (eq :autocad (%current-product)) #'string= #'string-equal)))
         (%missing-key-error "selection set" key)))))

(defun %selection-set-delete (host object)
  (let ((collection (%selection-sets-collection host)))
    (setf (cador-com-object-collection-members collection)
          (remove object (cador-com-object-collection-members collection))
          (cador-com-object-released-p object) t)
    nil))

(defun %selection-add-handles (host object handles)
  (setf (cador-com-object-collection-members object)
        (let ((members (%selection-handles host object)))
          (dolist (handle handles members)
            (unless (member handle members :test #'equalp)
              (setf members (append members (list handle)))))))
  nil)

(defun %selection-filter (type data)
  "The filter list of SSGET for the FilterType and FilterData arguments, or NIL."
  (when type
    ;; plain lists are not the arrays the products ask for: an error on AutoCAD, on
    ;; BricsCAD a filter nothing passes
    (when (and (consp type) (member (%current-product) '(:autocad :bricscad)))
      (if (%bricscad-p)
          (return-from %selection-filter :nothing)
          (%automation-error "Automation Error. Invalid argument: FilterType, FilterData.")))
    (let ((codes (mapcar #'%com-plain (%com-list type)))
          (values (mapcar #'%com-plain (%com-list data))))
      (unless (= (length codes) (length values))
        (%automation-error "Automation Error. As many filter values as filter types are needed."))
      (loop for code in codes
            for value in values
            collect (cons code (if (stringp value) (%al-string value) value))))))

(defun %segments (points closed)
  "The segments ((X0 Y0) (X1 Y1)) of the polyline POINTS."
  (loop for (a b) on (if closed (append points (list (first points))) points)
        while b collect (list a b)))

(defun %segments-meet-p (first second)
  (destructuring-bind (((ax ay) (bx by)) ((cx cy) (dx dy))) (list first second)
    (flet ((side (px py qx qy rx ry)
             (signum (- (* (- qx px) (- ry py)) (* (- qy py) (- rx px)))))
           (within (px py qx qy rx ry)
             (and (<= (min px qx) rx (max px qx)) (<= (min py qy) ry (max py qy)))))
      (let ((s1 (side ax ay bx by cx cy)) (s2 (side ax ay bx by dx dy))
            (s3 (side cx cy dx dy ax ay)) (s4 (side cx cy dx dy bx by)))
        (or (and (/= s1 s2) (/= s3 s4))
            (and (zerop s1) (within ax ay bx by cx cy))
            (and (zerop s2) (within ax ay bx by dx dy))
            (and (zerop s3) (within cx cy dx dy ax ay))
            (and (zerop s4) (within cx cy dx dy bx by)))))))

(defun %in-polygon-p (point polygon)
  (let ((x (first point)) (y (second point)) (inside nil))
    (loop for ((ax ay) (bx by)) in (%segments polygon t)
          when (and (not (eq (> ay y) (> by y)))
                    (< x (+ ax (/ (* (- bx ax) (- y ay)) (- by ay)))))
            do (setf inside (not inside)))
    inside))

(defun %selection-outline (host entity)
  "(values POINTS CLOSED) of ENTITY: its outline, or the box around it."
  (if (eq :circle (entity-handle-kind entity))
      (let ((centre (%ss-xy (%entity-group-value entity 10))))
        (values (%ss-arc-points (first centre) (second centre)
                                (%ss-num (%entity-group-value entity 40)) 0d0 (* 2 pi))
                t))
      (multiple-value-bind (points closed) (%ss-entity-outline entity)
        (if points
            (values points closed)
            (let ((box (%ss-entity-box host entity)))
              (and box
                   (destructuring-bind (x0 y0 x1 y1) box
                     (values (list (list x0 y0) (list x1 y0) (list x1 y1) (list x0 y1)) t))))))))

(defun %polygon-takes-p (host entity mode polygon)
  "True when the selection MODE over the points POLYGON takes ENTITY: 2 a fence, 6 what is
in the polygon, 7 what is in it or crosses it."
  (multiple-value-bind (points closed) (%selection-outline host entity)
    (and points
         (let ((crosses (loop with edges = (%segments polygon (/= mode 2))
                              for segment in (if (eq :multileader (entity-handle-kind entity))
                                                 (funcall '%multileader-outline host (entity-handle-data entity))
                                                 (%segments points closed))
                              thereis (some (lambda (edge) (%segments-meet-p segment edge)) edges))))
           (ecase mode
             (2 crosses)
             (6 (and (not crosses) (every (lambda (point) (%in-polygon-p point polygon)) points)))
             (7 (or crosses (some (lambda (point) (%in-polygon-p point polygon)) points))))))))

(defun %in-current-space-p (host entity)
  (and (main-space-entity-p entity)
       (%in-active-space-p host entity)))

(defun %selected-handles (host selection)
  "The handles of the pickset value SELECTION, a former selection staying the previous one.
The products give them in opposite orders: the newest first on AutoCAD."
  (let ((handles (and selection
                      (mapcar #'entity-handle-id
                              (pickset-members (ap->pickset host selection 'select)))))
        (order (cador-creation-order host)))
    (sort handles (if (eq :autocad (%current-product)) #'< #'>)
          :key (lambda (handle) (or (position handle order :test #'equalp) 0)))))

(defmacro %keeping-previous-selection ((host) &body body)
  "BODY, SSGET's previous selection left as it was: it is not ActiveX's."
  (let ((previous (gensym)) (picked (gensym)) (h (gensym)))
    `(let* ((,h ,host) (,previous (cador-previous-selection ,h)) (,picked (cador-previous-picked ,h)))
       (unwind-protect (progn ,@body)
         (setf (cador-previous-selection ,h) ,previous (cador-previous-picked ,h) ,picked)))))

(defun %whole-argument (value)
  "VALUE, or the integer that it is made when it is a real or the text of a number."
  (let* ((plain (%com-plain value))
         (number (if (stringp plain)
                     (and (plusp (length plain)) (every #'digit-char-p plain) (parse-integer plain))
                     plain)))
    (if (and (floatp number) (< (abs number) 1d9)) (round number) (or number value))))

(defun %selection-select (host object args)
  "SelectionSet.Select(Mode, Point1, Point2, FilterType, FilterData): add what the mode
finds."
  (destructuring-bind (&optional mode point1 point2 type data) args
    (let ((filter (%selection-filter type data)) (mode (%whole-argument mode)))
      (flet ((select (mode &optional points)
               (%keeping-previous-selection (host)
                 (%selected-handles
                  host (host-ssget host filter :mode (%al-string mode) :points points))))
             (corners () (list (%three-doubles point1 "Select") (%three-doubles point2 "Select"))))
        (if (eq filter :nothing)
            nil
            (%selection-add-handles
             host object
             (case mode
               (0 (select "_W" (corners)))
               (1 (select "_C" (corners)))
               (3 (select "_P"))
               (4 (select "_L"))
               (5 (select "_X"))
               (t (%automation-error "Automation Error. Invalid argument: the selection mode ~S."
                                     mode)))))))))

(defun %selection-by-polygon (host object args)
  "SelectionSet.SelectByPolygon(Mode, PointsList, FilterType, FilterData); PointsList holds
three numbers a point."
  (destructuring-bind (&optional mode points type data) args
    (unless (member mode '(2 6 7))
      (%automation-error "Automation Error. Invalid argument: the selection mode ~S." mode))
    (let ((filter (%selection-filter type data))
          (polygon (loop for (x y) on (%unwrap-com-point points "SelectByPolygon") by #'cdddr
                         when y collect (list x y))))
      (when (< (length polygon) (if (= mode 2) 2 3))
        (%automation-error "Automation Error. Invalid argument: too few points."))
      (unless (eq filter :nothing)
        (%selection-add-handles
         host object
         (%selected-handles
          host (%ss-select-if host filter
                              (lambda (entity)
                                (and (%in-current-space-p host entity)
                                     (%polygon-takes-p host entity mode polygon)))
                              :all)))))))

(defun %selection-at-point (host object args)
  "SelectionSet.SelectAtPoint(Point, FilterType, FilterData): the newest entity in the pick
box around the point, 1% of the height of the view."
  (destructuring-bind (&optional point type data) args
    (let* ((filter (%selection-filter type data))
           (centre (%three-doubles point "SelectAtPoint"))
           (half (* 0.005d0 (nth-value 1 (%view host))))
           (box (list (- (first centre) half) (- (second centre) half)
                      (+ (first centre) half) (+ (second centre) half)))
           (selection (and (not (eq filter :nothing))
                           (%ss-select-if host filter
                                          (lambda (entity)
                                            (and (%in-current-space-p host entity)
                                                 (%ss-entity-meets-rect-p host entity box)))
                                          :all)))
           (handle (and selection
                        (first (mapcar #'entity-handle-id
                                       (pickset-members
                                        (ap->pickset host selection 'select)))))))
      (when handle (%selection-add-handles host object (list handle)))
      nil)))

(defun %selection-remove-items (host object args)
  "RemoveItems: an entity that is not in the set is an error on AutoCAD."
  (unless (first args) (%automation-error "Automation Error. RemoveItems needs an array of objects."))
  (let ((gone (mapcar (lambda (vla) (%vla-handle host vla)) (%com-list (first args))))
        (members (%selection-handles host object)))
    (when (and (not (%bricscad-p)) (set-difference gone members :test #'equalp))
      (%automation-error "Automation Error. The entity is not in the selection set."))
    (setf (cador-com-object-collection-members object)
          (remove-if (lambda (handle) (member handle gone :test #'equalp)) members))
    nil))

(defun %selection-erase (host object)
  (dolist (handle (%selection-handles host object))
    (host-vlax-invoke-method host (%handle->vla host handle) "Delete" '()))
  (setf (cador-com-object-collection-members object) '())
  nil)

;;; --- SummaryInfo -------------------------------------------------------------------------------------

(defparameter *summary-properties*
  '("Title" "Subject" "Author" "Keywords" "Comments" "HyperlinkBase" "RevisionNumber"
    "LastSavedBy"))

(defun %summary-info-p (object)
  (string-equal (cador-com-object-progid object) "AutoCAD.SummaryInfo"))

(defun %utility-object-p (object)
  (string-equal (cador-com-object-progid object) "AutoCAD.Utility"))

(defun %summary-value (host name)
  "The property NAME of the current drawing. The base of its hyperlinks is HYPERLINKBASE; what a program gives
SummaryInfo is that variable on AutoCAD 2022, and beside it on BricsCAD V27 and V25 (2026-12-26)."
  (let ((value (clautolisp.drawing:drawing-property (cador-active-drawing host) name)))
    (if (and (string-equal name "HyperlinkBase") (or (string= "" value) (not (%bricscad-p))))
        (or (%com-string (%sysvar-value host "HYPERLINKBASE" "")) "")
        value)))

(defun (setf %summary-value) (value host name)
  (if (and (string-equal name "HyperlinkBase") (not (%bricscad-p)))
      (cador-set-sysvar host "HYPERLINKBASE" value)
      (setf (clautolisp.drawing:drawing-property (cador-active-drawing host) name) value))
  (clautolisp.drawing:note-drawing-modified (cador-active-drawing host))
  value)

(defun %custom-info (host)
  "The custom properties of the drawing: a list of (KEY VALUE)."
  (clautolisp.drawing:drawing-custom-properties (cador-active-drawing host)))

(defun (setf %custom-info) (value host)
  (setf (clautolisp.drawing:drawing-custom-properties (cador-active-drawing host)) value))

(defun %find-custom-info (host key)
  "The first custom property KEY; NIL on BricsCAD, an error elsewhere, when there is none."
  (or (find key (%custom-info host) :key #'first :test #'string-equal)
      (unless (%bricscad-p) (%missing-key-error "custom property" key))))

(defun %nth-custom-info (host index)
  (or (and (integerp index) (<= 0 index) (nth index (%custom-info host)))
      (%automation-error "Automation Error. Invalid argument: the index ~S." index)))

(defun %string-argument (value)
  (let ((plain (%com-plain value)))
    (cond ((stringp plain) plain)
          ;; 2.5, not 2.5d0
          ((realp plain) (funcall '%method-text plain))
          (t (%automation-error "Automation Error. A string was expected, got ~S." value)))))

;;; The arguments of the methods of the summary information, as AutoCAD 2022 and BricsCAD V25 take them
;;; (probe-odd-method-arguments-13.lsp and -14.lsp, 2027-01-01).

(defun %info-text (value)
  "A key or a value: a number or a boolean becomes a text."
  (%string-argument (funcall '%method-text value)))

(defun %info-index (value method)
  "An index: a real is rounded on AutoCAD, cut off on BricsCAD."
  (let ((number (funcall '%method-number value)))
    (when (and (eql number -1) (string= method "GetCustomByIndex"))
      (clautolisp.autolisp-runtime:report-vendor-crash method "the index -1" :autocad "AutoCAD hangs"))
    (when (and (floatp number) (/= (round number) (truncate number)))
      (clautolisp.autolisp-runtime:report-vendor-divergence "real-for-integer" method (format nil "~A" number)
                                                               (format nil "~D" (round number)) (format nil "~D" (truncate number))))
    (cond ((null number) value)
          ((%bricscad-p) (values (truncate number)))
          (t (values (round number))))))

(defun %report-odd-key (key)
  (funcall '%report-member (format nil "the key ~S of AddCustomInfo" key) "an error" "it is taken"))

(defun %add-custom-info (host object args)
  "AddCustomInfo(Key, Value): AutoCAD refuses a key that is there."
  (declare (ignore object))
  (let ((key (%info-text (first args))) (value (%info-text (second args))))
    (when (or (string= key "") (char= #\Space (char key 0)) (find #\, key))
      (%report-odd-key key)
      (unless (%bricscad-p) (%automation-error "Automation Error. Invalid key: ~S" key)))
    (when (and (not (%bricscad-p))
               (find key (%custom-info host) :key #'first :test #'string-equal))
      (%automation-error "Automation Error. Duplicate key: ~A" key))
    (setf (%custom-info host) (append (%custom-info host) (list (list key value))))
    nil))

(defun %remove-custom-info (host entry)
  (when entry (setf (%custom-info host) (remove entry (%custom-info host) :test #'eq)))
  nil)

(defparameter *summary-methods*
  (list (cons "NumCustomInfo" (lambda (host object args)
                                (declare (ignore object args))
                                (length (%custom-info host))))
        (cons "AddCustomInfo" '%add-custom-info)
        (cons "GetCustomByIndex" (lambda (host object args)
                                   (declare (ignore object))
                                   (mapcar #'%al-string (%nth-custom-info host (%info-index (first args) "GetCustomByIndex")))))
        (cons "GetCustomByKey" (lambda (host object args)
                                 (declare (ignore object))
                                 (let ((key (%info-text (first args))))
                                   (list (%al-string
                                          (second (or (%find-custom-info host key)
                                                      (%missing-key-error "custom property" key))))))))
        (cons "SetCustomByIndex" (lambda (host object args)
                                   (declare (ignore object))
                                   (let ((entry (%nth-custom-info host (%info-index (first args) "SetCustomByIndex")))
                                         (key (%info-text (second args))) (value (%info-text (third args))))
                                     (setf (first entry) key (second entry) value)
                                     nil)))
        (cons "SetCustomByKey" (lambda (host object args)
                                 (declare (ignore object))
                                 (let* ((key (%info-text (first args))) (entry (%find-custom-info host key)) (value (%info-text (second args))))
                                   ;; BricsCAD adds one that is not there
                                   (if entry
                                       (setf (second entry) value)
                                       (setf (%custom-info host) (append (%custom-info host) (list (list key value)))))
                                   nil)))
        (cons "RemoveCustomByIndex" (lambda (host object args)
                                      (declare (ignore object))
                                      (%remove-custom-info
                                       host (%nth-custom-info host (%info-index (first args) "RemoveCustomByIndex")))))
        (cons "RemoveCustomByKey" (lambda (host object args)
                                    (declare (ignore object))
                                    (%remove-custom-info
                                     host (%find-custom-info
                                           host (%info-text (first args))))))))

;;; --- The dispatch ---------------------------------------------------------------------------------------

(defun %delete-dictionary-object-method (host object args)
  (declare (ignore args))
  (%erase-dictionary-object host (cador-com-object-backing-ename object)))

(defun %highlight-method (host object args)
  "Highlight: there is no display, but what is no boolean is an error. BricsCAD takes nil."
  (declare (ignore host object))
  (unless (and (null (first args)) (%bricscad-p)) (%truth-argument (first args) "Highlight"))
  nil)

(defun %no-display-method (host object args)
  "Highlight and Update: there is no display."
  (declare (ignore host object args))
  nil)

(defparameter *collection-methods*
  `((:dictionaries
     ("Add" . ,(lambda (host object args)
                 (%add-dictionary-object host (%object-handle-of-kind object)
                                         (%require-com-string-argument args "Add")
                                         (%dictionary-dxf))))
     ("Delete" . %delete-dictionary-object-method))
    (:materials ("Add" . %materials-add))
    (:plot-configurations ("Add" . %plot-configurations-add))
    (:plotsettings ("Delete" . %delete-dictionary-object-method))
    (:hyperlinks ("Add" . %hyperlinks-add))
    (:groups
     ("Add" . ,(lambda (host object args)
                 (%add-dictionary-object host (%object-handle-of-kind object)
                                         (%require-com-string-argument args "Add")
                                         (%group-dxf))))
     ("Delete" . %delete-dictionary-object-method))
    (:dictionary
     ("AddXRecord" . ,(lambda (host object args)
                        (%add-dictionary-object host (%object-handle-of-kind object)
                                                (let ((key (%require-com-string-argument args "AddXRecord")))
                                                  (when (string= key "")
                                                    (funcall '%report-member "AddXRecord with no name" "an error" "a name such as *A1"))
                                                  (if (and (string= key "") (%bricscad-p))
                                                      (loop for number from 1 for name = (format nil "*A~D" number)
                                                            unless (assoc name (%dictionary-entries host (%object-handle-of-kind object))
                                                                          :test #'string-equal)
                                                              return name)
                                                      key))
                                                (%xrecord-dxf))))
     ("AddObject" . %add-dictionary-of-class)
     ("GetObject" . ,(lambda (host object args)
                       (%handle->vla host (%dictionary-member
                                           host (%object-handle-of-kind object)
                                           (%require-com-string-argument args "GetObject")))))
     ("GetName" . ,(lambda (host object args)
                     (let ((entry (rassoc (%vla-handle host (first args))
                                          (%dictionary-entries host (%object-handle-of-kind object))
                                          :test #'equalp)))
                       (if entry
                           (%al-string (car entry))
                           (%missing-key-error "dictionary entry" "of the object")))))
     ("Remove" . ,(lambda (host object args)
                    (let* ((handle (%dictionary-member
                                    host (%object-handle-of-kind object)
                                    (%require-com-string-argument args "Remove")))
                           (vla (%handle->vla host handle)))
                      (%erase-dictionary-object host handle)
                      vla)))
     ("Replace" . %dictionary-replace)
     ("Rename" . ,(lambda (host object args)
                    (%rename-dictionary-entry host (%object-handle-of-kind object)
                                              (%string-argument (first args))
                                              (%string-argument (second args)))))
     ("Delete" . %delete-dictionary-object-method))
    (:xrecord
     ("GetXRecordData" . ,(lambda (host object args)
                            (declare (ignore args))
                            (%xrecord-get-data host object)))
     ("SetXRecordData" . %xrecord-set-data)
     ("Delete" . %delete-dictionary-object-method))
    (:group
     ("AppendItems" . %group-append)
     ("RemoveItems" . %group-remove)
     ("Highlight" . %highlight-method)
     ("Update" . %no-display-method)
     ("Delete" . %delete-dictionary-object-method))
    (:registered-applications ("Add" . %registered-applications-add))
    (:ucss ("Add" . %ucs-add))
    (:views ("Add" . %views-add))
    (:layouts ("Add" . %layouts-add))
    (:viewports ("Add" . %viewports-add)
                ("DeleteConfiguration" . %viewports-delete-configuration))
    (:selection-sets ("Add" . %selection-sets-add))
    (:selection-set
     ("Select" . %selection-select)
     ("SelectByPolygon" . %selection-by-polygon)
     ("SelectAtPoint" . %selection-at-point)
     ("SelectOnScreen" . ,(lambda (host object args)
                            (declare (ignore object args))
                            (signal-unavailable-in-headless host 'select-on-screen)))
     ("AddItems" . ,(lambda (host object args)
                      (unless (first args) (%automation-error "Automation Error. AddItems needs an array of objects."))
                      (%selection-add-handles
                       host object (mapcar (lambda (vla) (%vla-handle host vla))
                                           (%com-list (first args))))))
     ("RemoveItems" . %selection-remove-items)
     ("Clear" . ,(lambda (host object args)
                   (declare (ignore host args))
                   (setf (cador-com-object-collection-members object) '())
                   nil))
     ("Erase" . ,(lambda (host object args)
                   (declare (ignore args))
                   (%selection-erase host object)))
     ("Highlight" . %highlight-method)
     ("Update" . %no-display-method)
     ("Delete" . ,(lambda (host object args)
                    (declare (ignore args))
                    (%selection-set-delete host object)))))
  "Collection type -> (METHOD . FUNCTION (HOST OBJECT ARGS)).")

(defun %collection-method (object name)
  "The function (HOST OBJECT ARGS) of the method NAME of a collection, a record or the
SummaryInfo of this file, or NIL."
  (flet ((in (methods) (cdr (assoc name methods :test #'string-equal))))
    (let ((type (%collection-type object)) (table (%record-table object)))
      (cond ((%summary-info-p object) (in *summary-methods*))
            ((%utility-object-p object)
             (let* ((hook clautolisp.autolisp-runtime:*com-utility-method-hook*)
                    (method (and hook (funcall hook name))))
               (and method
                    (lambda (host object args) (declare (ignore host object)) (funcall method args)))))
            ((and (equal "AutoCAD.Layout" (cador-com-object-progid object)) (string-equal name "Delete"))
             '%layout-delete-method)
            ((funcall '%plotting-method object name))
            ((and table (string-equal name "Delete"))
             (lambda (host object args) (declare (ignore args)) (%delete-record host object)))
            ((and (eq table :ucs) (string-equal name "GetUCSMatrix")) '%ucs-matrix)
            ((funcall '%record-method object name))
            ((funcall '%extra-method object name))
            (t (in (cdr (assoc type *collection-methods*))))))))

(defun %live-members (host object)
  "(values MEMBERS T) of a collection of this file: its VLA-objects."
  (let ((type (%collection-type object)))
    (flet ((records (table)
             (mapcar (lambda (name) (%record-vla host table name))
                     (%record-names host table)))
           (entities (handles) (mapcar (lambda (handle) (%handle->vla host handle)) handles)))
      (cond ((%dictionary-type-p type)
             (values (entities (mapcar #'cdr (%dictionary-entries
                                              host (%object-handle-of-kind object))))
                     t))
            (t (case type
                 (:group (values (entities (%group-handles host (%object-handle-of-kind object))) t))
                 (:hyperlinks (values (mapcar #'com-object->vla (%hyperlink-objects host object)) t))
                 (:sections (values (funcall '%section-vlas host) t))
                 (:registered-applications (values (records :appid) t))
                 (:ucss (values (records :ucs) t))
                 (:viewports (values (records :vport) t))
                 (:selection-sets
                  (values (mapcar #'com-object->vla (%selection-set-objects host)) t))
                 ((:selection-set :current-selection :pickfirst-selection)
                  (values (entities (%selection-handles host object)) t))
                 (t (values nil nil))))))))

(defun %collection-keyed-item (host object args)
  "(values ITEM T) of the Item method, for a collection whose items are not found by their
Name property."
  (let ((type (%collection-type object)))
    (cond ((%dictionary-type-p type)
           (values (%handle->vla host (%dictionary-member host (%object-handle-of-kind object)
                                                          (%com-key (first args))))
                   t))
          ((eq type :selection-sets)
           (values (%selection-sets-item host (%com-key (first args))) t))
          (t (values nil nil)))))

(defparameter *document-collections*
  '(("RegisteredApplications" "AutoCAD.RegisteredApplications" :registered-applications "AcDbRegAppTable")
    ("UserCoordinateSystems" "AutoCAD.UCSs" :ucss "AcDbUCSTable")
    ("Viewports" "AutoCAD.Viewports" :viewports "AcDbViewportTable"))
  "Property of Document -> the ProgID, the kind and the ObjectName of the collection.")

(defparameter *document-collection-properties*
  '("Dictionaries" "Groups" "RegisteredApplications" "UserCoordinateSystems" "Viewports"
    "SummaryInfo" "SelectionSets" "ActiveUCS" "ActiveViewport" "ActiveSelectionSet"
    "PickfirstSelectionSet" "Utility" "Materials" "ActiveMaterial" "Plot"
    "PlotConfigurations"))

(defun %document-collection-property (host name)
  "The value of the property NAME, one of *DOCUMENT-COLLECTION-PROPERTIES*."
  (flet ((is (string) (string-equal name string)))
    (cond ((is "Dictionaries") (host-vlax-ename->vla-object host (host-namedobjdict host)))
          ((is "Groups")
           (%ensure-root-dictionary host)
           (or (let ((handle (%named-object-handle host "ACAD_GROUP")))
                 (and handle (%live-handle-p host handle) (%handle->vla host handle)))
               (%add-dictionary-object host (%named-object-handle host) "ACAD_GROUP"
                                       (%dictionary-dxf))))
          ((is "PlotConfigurations")
           (%ensure-root-dictionary host)
           (let ((handle (%named-object-handle host "ACAD_PLOTSETTINGS")))
             (if (and handle (%live-handle-p host handle))
                 (%handle->vla host handle)
                 (%add-dictionary-object host (%named-object-handle host) "ACAD_PLOTSETTINGS" (%dictionary-dxf)))))
          ((is "Materials")
           (%ensure-root-dictionary host)
           (%handle->vla host (or (%named-object-handle host "ACAD_MATERIAL")
                                  (%automation-error "Automation Error. No materials here."))))
          ((is "ActiveMaterial") (%active-material host))
          ((is "SelectionSets") (com-object->vla (%selection-sets-collection host)))
          ((is "ActiveSelectionSet") (com-object->vla (%current-selection-set host)))
          ((is "PickfirstSelectionSet") (com-object->vla (%pickfirst-selection-set host)))
          ((is "ActiveViewport") (%record-vla host :vport "*Active"))
          ((is "ActiveUCS")
           (let ((ucs (%getvar-string host "UCSNAME" "")))
             (cond ((cador-find-table-record host :ucs ucs) (%record-vla host :ucs ucs))
                   ;; measured: no named UCS is current
                   ((%bricscad-p) nil)
                   (t (%automation-error "Automation Error. No named UCS is current.")))))
          ((is "Utility")
           (com-object->vla
            (%live-com-object host "UTILITY"
                              (lambda () (make-cador-com-object :progid "AutoCAD.Utility")))))
          ((is "Plot")
           (com-object->vla
            (%live-com-object host "PLOT" (lambda () (make-cador-com-object :progid "AutoCAD.Plot")))))
          ((is "SummaryInfo")
           (com-object->vla
            (%live-com-object host "SUMMARYINFO"
                              (lambda () (make-cador-com-object :progid "AutoCAD.SummaryInfo")))))
          (t
           (destructuring-bind (progid kind class)
               (cdr (assoc name *document-collections* :test #'string-equal))
             (com-object->vla
              (%live-com-object
               host (string-upcase name)
               (lambda ()
                 (let ((object (make-cador-com-object :progid progid :collection-p t
                                                      :collection-kind kind)))
                   (setf (gethash "ObjectName" (cador-com-object-properties object))
                         (%al-string class))
                   object)))))))))

(defun %put-document-collection-property (host name value)
  "Set ActiveUCS or ActiveViewport; the others are read-only."
  (flet ((record () (resolve-vla-object host value 'vlax-put-property)))
    (cond ((and (string-equal name "ActiveUCS") (eq :ucs (%record-table (record))))
           (%activate-ucs host (%table-object-name (record))))
          ;; the active viewport follows its properties at once; what Split made of one is shown now
          ((and (string-equal name "ActiveViewport") (eq :vport (%record-table (record))))
           (unless (%bricscad-p) (%vports-restore host (%table-object-name (record))))
           nil)
          ((string-equal name "ActiveMaterial")
           (host-setvar host "CMATERIAL" (host-vlax-get-property host value "Name")))
          (t (%automation-error "Automation Error. ~A cannot be set to ~S." name value)))))

(defun %collection-property-p (object name)
  "True for a property the objects of this file have, but Count, Name and ObjectName of
those with a table of properties."
  (flet ((in (names) (and (member name names :test #'string-equal) t)))
    (let ((type (%collection-type object)))
      (or (and (%table-property object name) t)
          (and (%summary-info-p object) (in *summary-properties*))
          (and (assoc type *collection-object-names*) (in '("ObjectName")))
          (and (%record-property object name) t)
          (and (or (eq type :group) (eq type :dictionary) (eq type :xrecord)) (in '("Name")))
          (and (eq type :xrecord) (in '("TranslateIDs")))
          (and (eq type :group) (in *group-properties*))))))

(defparameter *collection-object-names*
  '((:blocks . "AcDbBlockTable") (:layers . "AcDbLayerTable") (:linetypes . "AcDbLinetypeTable")
    (:textstyles . "AcDbTextStyleTable") (:dimstyles . "AcDbDimStyleTable")
    (:views . "AcDbViewTable") (:layouts . "AcDbDictionary"))
  "Collection kind -> its ObjectName.")

(defun %collection-property-get (host object name)
  (let ((entity (%resolve-backing-entity host object)))
    (cond ((%table-property object name)
           (%get-table-property host object (%table-property object name)))
          ((string-equal name "ObjectName")
           (%al-string (cdr (assoc (%collection-type object) *collection-object-names*))))
          ((%summary-info-p object)
           (%al-string (%summary-value host name)))
          ((%record-property object name)
           (%record-property-get host object (%record-property object name)))
          ((null entity) (%automation-error "Automation Error. The object was erased."))
          ((string-equal name "Name")
           (let ((key (nth-value 1 (%owning-dictionary host (entity-handle-id entity)))))
             ;; an extension dictionary has none
             (unless (or key (not (eq :dictionary (%collection-type object))))
               (%automation-error "Automation Error. The dictionary has no name."))
             (%al-string (or key ""))))
          ((string-equal name "TranslateIDs")
           (%vlax-boolean (eql 1 (%entity-group-value entity 280))))
          (t (%automation-error "Automation Error. ~A of a group can only be set." name)))))

(defun %collection-property-put (host object name value)
  (let ((entity (%resolve-backing-entity host object)))
    (cond ((%table-property object name)
           (%put-table-property host object (%table-property object name) name value))
          ((%summary-info-p object)
           (setf (%summary-value host name) (%string-argument value)))
          ((%record-property object name)
           (%record-property-put host object (%record-property object name) value))
          ((null entity) (%automation-error "Automation Error. The object was erased."))
          ((string-equal name "Name")
           (multiple-value-bind (owner key) (%owning-dictionary host (entity-handle-id entity))
             (unless owner (%automation-error "Automation Error. The object has no name."))
             (%rename-dictionary-entry host owner key (%string-argument value))))
          ((string-equal name "TranslateIDs")
           (setf (entity-handle-data entity) (%put-group (entity-handle-data entity) 280 (if (%com-true-p value) 1 0))))
          (t (dolist (handle (%group-handles host (entity-handle-id entity)))
               (host-vlax-put-property host (%handle->vla host handle) name value))))
    nil))
