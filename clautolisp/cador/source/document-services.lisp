(in-package #:clautolisp.cador)

;;;; The services of Application and Document (activex-emulation-2, slice 1):
;;;; variables, handles and object ids, the active objects, Limits, Database, the Zoom
;;;; family, SendCommand, PurgeAll. What each product answers was measured 2026-12-23 in
;;;; GUI AutoCAD 2022, BricsCAD V25.2 and V27.1 (probes/sunset/probe-activex-step2a.lsp).
;;;; clautolisp has no window: the Zoom methods set VIEWCTR and VIEWSIZE, as if the
;;;; window were *ZOOM-ASPECT* times as wide as high, and Regen has nothing to do.

;; Defined with the collections, in the next file.
(defvar *document-collection-properties*)
(defvar *collection-object-names*)
;; Defined in application-members.lisp.
(defvar *bricscad-only-document-methods*)

(defun %application-object-p (object)
  (string-equal (cador-com-object-progid object) "AutoCAD.Application"))

(defun %database-object-p (object)
  (string-equal (cador-com-object-progid object) "AutoCAD.Database"))

(defun %com-variant (type value)
  "VALUE as the VARIANT of TYPE the vla- functions return; as is without the builtins."
  (let ((wrap clautolisp.autolisp-runtime:*com-variant-wrap-hook*))
    (if wrap (funcall wrap type value) value)))

(defun %com-integer-argument (value operator)
  (if (integerp value)
      value
      (%automation-error "~A expects an integer, got ~S." operator value)))

;;; --- GetVariable, SetVariable ------------------------------------------------

(defun %document-get-variable (host args)
  "Document.GetVariable: a VARIANT. An unknown name is an error on AutoCAD, nil on
BricsCAD."
  (let* ((name (%require-com-string-argument args "GetVariable"))
         (value (view-variable-in-ucs host name (host-getvar host name))))
    (cond ((integerp value) (%com-variant :short value))
          ((realp value) (%com-variant :double (coerce value 'double-float)))
          ((consp value) (%wrap-com-point (mapcar (lambda (x) (coerce x 'double-float)) value)))
          ((%com-string value) (%com-variant :string (%al-string (%com-string value))))
          ((eq :bricscad (%current-product)) nil)
          (t (%automation-error "Automation Error. Error accessing system variable: ~A" name)))))

(defun %variable-value-like (old value)
  "VALUE, an argument of SetVariable, as SETVAR takes it for a variable of value OLD."
  (cond ((and (integerp old) (floatp value) (= value (ffloor value))) (truncate value))
        ((and (floatp old) (integerp value)) (coerce value 'double-float))
        ((and (consp old) (%maybe-com-point value)))
        (t (let ((string (%com-string value))) (if string (%al-string string) value)))))

(defun %document-set-variable (host args)
  "Document.SetVariable: nil. What SETVAR refuses is an error on AutoCAD, and changes
nothing on BricsCAD."
  (let ((name (%require-com-string-argument args "SetVariable")))
    (handler-case
        (host-setvar host name (%variable-value-like (host-getvar host name) (second args)))
      (clautolisp.autolisp-runtime:autolisp-runtime-error ()
        (unless (eq :bricscad (%current-product))
          (%automation-error "Automation Error. Error changing system variable: ~A" name))))
    nil))

;;; --- Handles and object ids ----------------------------------------------------
;;;
;;; An object id is the number the object's handle is: unique in its drawing, which is
;;; all a program can rely on.

(defun %object-table-kind (object)
  (let ((progid (cador-com-object-progid object)))
    (cond ((%layer-object-p object) :layer)
          ((%textstyle-object-p object) :style)
          ((string-equal progid "AutoCAD.Linetype") :ltype)
          ((string-equal progid "AutoCAD.DimStyle") :dimstyle)
          (t (%record-table object)))))

(defun %object-block-name (object)
  (let ((kind (cador-com-object-collection-kind object)))
    (and (consp kind) (eq :block-entities (car kind)) (cdr kind))))

(defun %object-handle (host object)
  "The handle of the entity or table record OBJECT is, or NIL."
  (let ((kind (%object-table-kind object))
        (block-name (%object-block-name object)))
    (cond ((cador-com-object-backing-ename object))
          ((or kind block-name)
           (let ((record (%object-record host object)))
             (and record (princ-to-string (symbol-table-record-id record)))))
          ((funcall '%collection-handle host object))
          ((equal "AutoCAD.Layout" (cador-com-object-progid object))
           (entity-handle-id (funcall '%layout-entity host (%table-object-name object)))))))

(defun %object-record (host object)
  "The record of a symbol table OBJECT is, or NIL."
  (let ((kind (%object-table-kind object)) (block-name (%object-block-name object)))
    (and (or kind block-name)
         (cador-find-table-record host (or kind :block-record) (or block-name (%table-object-name object))))))

(defun %vla-of-record (host handle)
  "The VLA-object of the table record or symbol table HANDLE, or NIL."
  (let* ((record (%find-table-record-by-id host handle))
         (name (and record (symbol-table-record-name record)))
         (object (case (and record (symbol-table-record-kind record))
                   (:layer (%layer-object host name))
                   (:style (%textstyle-object host name))
                   (:ltype (%linetype-object host name))
                   (:dimstyle (%dimstyle-object host name))
                   (:view (%view-object host name))
                   ((:appid :ucs :vport) (%record-object host (symbol-table-record-kind record) name))
                   (:block-record (%block-object host name)))))
    (if object
        (com-object->vla object)
        (funcall '%table-collection-vla host handle))))

(defun %handle-vla (host handle)
  "The VLA-object of the entity, table record or symbol table HANDLE, or NIL."
  (let ((handle (string-upcase handle)))
    (cond ((safe-find-entity (cador-active-drawing host) handle)
           (host-vlax-ename->vla-object host (handle->ename host handle)))
          ((%vla-of-record host handle))
          (t (let ((block (%find-block-record-by-entity-handle host handle)))
               (and block (com-object->vla (%block-object host (symbol-table-record-name block)))))))))

(defun %document-handle-to-object (host args)
  (let ((handle (%require-com-string-argument args "HandleToObject")))
    (or (%handle-vla host handle)
        (%automation-error "Automation Error. Unknown handle: ~A" handle))))

(defun %document-object-id-to-object (host args)
  (let ((id (%com-integer-argument (first args) "ObjectIdToObject")))
    (or (and (plusp id) (%handle-vla host (format nil "~X" id)))
        (progn
          ;; measured: an access violation of AutoCAD 2022, an error of BricsCAD
          (clautolisp.autolisp-runtime:report-vendor-crash
           "ObjectIdToObject" "an id no object has" :autocad "AutoCAD crashes")
          (%automation-error "Automation Error. Unknown object id: ~D" id)))))

(defun %owner-handle (host object)
  "The handle of the owner of OBJECT, 0 when that is the database, or NIL."
  (let* ((handle (%object-handle host object)) (inside nil)
         (owner (and handle
                     ;; not one of the group {ACAD_REACTORS
                     (loop for (code . value) in (host-entget host (handle->ename host handle))
                           do (when (eql code 102) (setf inside (not (equal (%com-string value) "}"))))
                              (when (and (eql code 330) (not inside)) (return value))))))
    (if owner (ename->handle owner 'ownerid host) (and handle "0"))))

;;; --- DimStyles, as far as ActiveDimStyle needs them ----------------------------

(defun %dimstyle-object (host name)
  "The identity-stable AutoCAD.DimStyle COM object of the dimension style NAME."
  (%live-com-object
   host (concatenate 'string "DIMSTYLE:" (string-upcase name))
   (lambda ()
     (let* ((object (make-cador-com-object :progid "AutoCAD.DimStyle"))
            (props (cador-com-object-properties object)))
       (setf (gethash "Name" props)       (%al-string name)
             (gethash "ObjectName" props) (%al-string "AcDbDimStyleTableRecord"))
       object))))

(defun %dimstyles-collection (host)
  "The document's live DimStyles collection object."
  (%live-com-object
   host "DIMSTYLES"
   (lambda () (make-cador-com-object :progid "AutoCAD.DimStyles"
                                     :collection-p t
                                     :collection-kind :dimstyles))))

(defun %dimstyles-add (host args)
  "DimStyles.Add(Name): the dimension style NAME, made from the current one's values
when there is none."
  (let ((name (%require-record-name
               (%require-com-string-argument args "DimStyles.Add") "DimStyles.Add")))
    (unless (cador-find-table-record host :dimstyle name)
      (let ((current (cador-find-table-record host :dimstyle (%current-dimstyle-name host))))
        (cador-add-table-record
         host (make-symbol-table-record
               :kind :dimstyle :name name
               :data (list* (cons 0 "DIMSTYLE") (cons 2 name)
                            (remove-if (lambda (pair) (member (car pair) '(-1 0 2 5 105 330)))
                                       (and current
                                            (copy-alist (symbol-table-record-data current)))))))))
    (com-object->vla (%dimstyle-object host name))))

(defun %getvar-string (host name default)
  (or (%com-string (ignore-errors (host-getvar host name))) default))

(defun %current-dimstyle-name (host)
  (%getvar-string host "DIMSTYLE" "Standard"))

;;; --- The active layout and space -------------------------------------------------

(defun %active-layout-block (host)
  (if (eql 1 (cador-tilemode host)) "*Model_Space" "*Paper_Space"))

(defun %activate-layout-block (host block-name)
  "Make the layout of BLOCK-NAME current: TILEMODE and CTAB."
  (%make-layout-current host (%layout-name host block-name)))

(defun %put-active-space (host value)
  "Document.ActiveSpace: 1 model space, 0 paper space. Another number is an error on
AutoCAD and ignored on BricsCAD."
  (case value
    (1 (%activate-layout-block host "*Model_Space"))
    (0 (%activate-layout-block host "*Paper_Space"))
    (t (unless (eq :bricscad (%current-product))
         (%automation-error "Automation Error. Invalid argument: ActiveSpace ~S" value)))))

;;; --- Zoom ------------------------------------------------------------------------

(defparameter *zoom-aspect* 4/3
  "The width of the window the Zoom methods suppose, for a height of 1.")

(defun %current-view-viewport (host)
  "The viewport of a paper layout through which the model is seen now, or NIL."
  (and (eql 0 (cador-tilemode host))
       (let ((current (first (funcall '%shown-viewports host))))
         (and current (not (funcall '%sheet-p current)) current))))

(defun %window-aspect (host)
  "The width of what is seen, for a height of 1."
  (let ((viewport (%current-view-viewport host)))
    (if viewport
        (/ (%num (%entity-group-value viewport 40)) (%num (%entity-group-value viewport 41)))
        *zoom-aspect*)))

(defun %view (host)
  "The centre (X Y) and the height of the view; that of the limits when there was none yet."
  (let ((centre (host-getvar host "VIEWCTR")) (height (%num (host-getvar host "VIEWSIZE"))))
    (if (plusp height)
        (values (list (%num (first centre)) (%num (second centre))) height)
        (let ((low (host-getvar host "LIMMIN")) (high (host-getvar host "LIMMAX")))
          (values (list (/ (+ (%num (first low)) (%num (first high))) 2) (/ (+ (%num (second low)) (%num (second high))) 2))
                  (max 1d-9 (abs (- (%num (second high)) (%num (second low))))))))))

(defun %store-view (host centre height)
  (flet ((store (name value)
           (cador-vport-before-setvar host name value)
           (setf (sysvar-cell-value (cador-sysvar host name)) value)))
    (unless (funcall '%store-paper-view host centre height)
      (store "VIEWCTR" (list (first centre) (second centre) 0d0))
      (store "VIEWSIZE" height))))

(defun %view-place (host)
  "What is seen now: the model, the sheet or the viewport of a layout. Each has views of its own."
  (if (eql 1 (cador-tilemode host))
      :model
      (let ((current (first (funcall '%shown-viewports host)))) (and current (entity-handle-id current)))))

(defun %view-history (host)
  "The views ZoomPrevious goes back to, the last one first."
  (gethash "VIEW-HISTORY" (cador-live-collection-ids host)))

(defun %set-view (host centre height)
  "Show HEIGHT drawing units around CENTRE, remembering the former view."
  (unless (plusp height) (%automation-error "Automation Error. Invalid argument: zoom ~A" height))
  (multiple-value-bind (old-centre old-height) (%view host)
    (let ((history (cons (list old-centre old-height (%view-place host)) (%view-history host))))
      (setf (gethash "VIEW-HISTORY" (cador-live-collection-ids host))
            (subseq history 0 (min 10 (length history))))))
  (%store-view host centre height)
  nil)

(defun %zoom-box (host low high margin)
  "Show the box of the corners LOW and HIGH, its size times MARGIN."
  (destructuring-bind ((x0 y0 &rest z0) (x1 y1 &rest z1)) (list low high)
    (declare (ignore z0 z1))
    (let ((height (* margin (max (abs (- y1 y0)) (/ (abs (- x1 x0)) (%window-aspect host))))))
      (when (plusp height)
        (%set-view host (list (/ (+ x0 x1) 2d0) (/ (+ y0 y1) 2d0)) (coerce height 'double-float))))
    nil))

(defun %zoom-margin (host)
  "What the products leave around the extents: 2% on BricsCAD, about 1% on AutoCAD."
  (let ((viewport (%current-view-viewport host)))
    (cond ((eq :bricscad (%current-product)) 1.02d0)
          (viewport (funcall '%viewport-margin host (%entity-group-value viewport 40)))
          (t 1.01d0))))

(defun %extents-corners (host)
  "The corners of what the drawing shows, or NIL when it is empty."
  (let ((low (host-getvar host "EXTMIN")) (high (host-getvar host "EXTMAX")))
    (and low high (<= (first low) (first high)) (list low high))))

(defun %extents-or-limits (host)
  (or (%extents-corners host) (list (host-getvar host "LIMMIN") (host-getvar host "LIMMAX"))))

(defun %zoom-extents (host)
  (let ((extents (%extents-corners host)))
    (when extents (%zoom-box host (first extents) (second extents) (%zoom-margin host)))
    nil))

(defun %zoom-all (host)
  "ZoomAll: on AutoCAD the limits and the extents; on BricsCAD the extents."
  (let ((extents (%extents-corners host)))
    (if (eq :bricscad (%current-product))
        (%zoom-extents host)
        (let ((points (list* (host-getvar host "LIMMIN") (host-getvar host "LIMMAX") extents)))
          (%zoom-box host
                     (list (reduce #'min points :key #'first) (reduce #'min points :key #'second))
                     (list (reduce #'max points :key #'first) (reduce #'max points :key #'second))
                     (%zoom-margin host))))))

(defun %zoom-scaled (host args)
  "ZoomScaled(Scale, Type): 0, absolute, is relative to the limits on AutoCAD, and to the
view on BricsCAD like 1 and 2."
  (let ((scale (%com-real-argument (first args) "ZoomScaled"))
        (type (or (second args) 1)))
    (unless (plusp scale) (%automation-error "Automation Error. Invalid argument: ZoomScaled ~A" scale))
    (multiple-value-bind (centre height) (%view host)
      (%set-view host centre
                 (/ (if (and (eql type 0) (not (eq :bricscad (%current-product))))
                        (abs (- (second (host-getvar host "LIMMAX"))
                                (second (host-getvar host "LIMMIN"))))
                        height)
                    scale)))))

(defun %zoom-previous (host)
  (let ((view (find (%view-place host) (%view-history host) :key #'third :test #'equal)))
    (when view
      (setf (gethash "VIEW-HISTORY" (cador-live-collection-ids host))
            (remove view (%view-history host) :test #'eq :count 1))
      (%store-view host (first view) (second view)))
    nil))

(defun %in-current-document (host function)
  "FUNCTION on HOST, whose object is the Application: its current document."
  (call-with-cador-document host (cador-current-document-key host)
                            (lambda () (funcall function host))))

;;; --- PurgeAll --------------------------------------------------------------------

(defun %names-in-use (host)
  "What the entities use: a table of (KIND . NAME) keys, the names in upper case."
  (let ((used (make-hash-table :test #'equal)))
    (flet ((use (kind name)
             (when (stringp name) (setf (gethash (cons kind (string-upcase name)) used) t))))
      (clautolisp.drawing:map-entities
       (lambda (entity)
         (let ((kind (entity-handle-kind entity)))
           (use :layer (or (%entity-group-value entity 8) "0"))
           (use :ltype (%entity-group-value entity 6))
           (when (member kind '(:text :mtext :attrib :attdef))
             (use :style (or (%entity-group-value entity 7) "Standard")))
           (when (member kind '(:insert :acad_table)) (use :block (%entity-group-value entity 2)))
           (when (member kind '(:dimension :leader :tolerance))
             (use :dimstyle (%entity-group-value entity 3))
             (use :block (%entity-group-value entity 2)))
           ;; what a dimension is at another annotation scale
           (when (search "DIMOBJECTCONTEXTDATA" (symbol-name kind)) (use :block (%entity-group-value entity 2)))))
       (cador-active-drawing host))
      (dolist (layer (%record-names host :layer))
        (use :ltype (%layer-record-group host layer 6)))
      (use :layer "0") (use :layer (%current-layer-name host))
      (use :style "Standard") (use :style (%current-textstyle-name host))
      (dolist (name '("ByLayer" "ByBlock" "Continuous")) (use :ltype name))
      (use :ltype (%getvar-string host "CELTYPE" "ByLayer"))
      (use :dimstyle (%current-dimstyle-name host)))
    used))

(defun %purge-tables (host kinds wanted-p &key once)
  "Drop the records of the tables KINDS that nothing uses and whose name WANTED-P takes, until none
is left. WANTED-P is asked once for a name."
  (let ((answers (make-hash-table :test #'equal)))
    (flet ((wanted-p (kind name)
             (let ((key (cons kind name)))
               (multiple-value-bind (answer found) (gethash key answers)
                 (if found answer (setf (gethash key answers) (funcall wanted-p name)))))))
      (%purge-unused host kinds #'wanted-p :once once))))

(defun %document-purge-all (host)
  "Document.PurgeAll: drop the blocks, layers, linetypes, text and dimension styles that
nothing uses. One that is used by what goes stays until the next time (probe-purge-anonymous.lsp)."
  (%purge-unused host '(:block-record :layer :style :ltype :dimstyle) (constantly t) :once t))

(defun %purge-unused (host kinds wanted-p &key once)
  "Drop what nothing uses of KINDS and WANTED-P, called with the kind and the name, takes, until none is left, or ONCE. Blocks without
a name of their own go too."
  (loop
    for used = (%names-in-use host)
    for named = (and (member :block-record kinds) (funcall '%objects-in-use host))
    for dropped = nil
    do (dolist (name (and (member :block-record kinds) (%block-names host)))
         (unless (or (gethash (cons :block (string-upcase name)) used)
                     (%layout-block-name-p name)
                     ;; by its handle: an arrow, the block of a leader
                     (gethash (princ-to-string (%block-handle host name)) named)
                     (find #\| name) (%external-reference-p host name)
                     (not (funcall wanted-p :block-record name)))
           (%block-delete host (%block-object host name))
           (setf dropped t)))
       (loop for (kind prefix) in '((:layer "LAYER:") (:style "STYLE:") (:ltype "LTYPE:")
                                    (:dimstyle "DIMSTYLE:"))
             do (dolist (name (and (member kind kinds) (%record-names host kind)))
                  (unless (or (gethash (cons kind (string-upcase name)) used)
                              (find #\| name) ; of an external reference
                              (not (funcall wanted-p kind name)))
                    (remhash name (cador-table host kind))
                    (let* ((ids (cador-live-collection-ids host))
                           (key (concatenate 'string prefix (string-upcase name)))
                           (object (cador-find-com-object host (gethash key ids))))
                      (when object (setf (cador-com-object-released-p object) t))
                      (remhash key ids))
                    (setf dropped t))))
    while (and dropped (not once)))
  nil)

;;; --- SendCommand ------------------------------------------------------------------

(defun %document-send-command (args)
  "Document.SendCommand: the text is typed on the command line when the running Lisp
code has ended, on both products."
  (clautolisp.autolisp-runtime:queue-command-line-input
   (%require-com-string-argument args "SendCommand"))
  nil)

;;; --- The dispatch -----------------------------------------------------------------

(defun %acad-state-vla (host)
  "Application.GetAcadState: its IsQuiescent is false while Lisp code runs, that is
always here."
  (com-object->vla
   (%live-com-object host "ACAD-STATE"
                     (lambda ()
                       (let ((state (make-cador-com-object :progid "AutoCAD.AcadState")))
                         (setf (gethash "IsQuiescent" (cador-com-object-properties state))
                               (%vlax-boolean nil))
                         state)))))

(defparameter *application-methods*
  (list (cons "ZoomExtents" (lambda (host args) (declare (ignore args)) (%zoom-extents host)))
        (cons "ZoomAll" (lambda (host args) (declare (ignore args)) (%zoom-all host)))
        (cons "ZoomPrevious" (lambda (host args) (declare (ignore args)) (%zoom-previous host)))
        (cons "ZoomScaled" '%zoom-scaled)
        (cons "ZoomWindow"
              (lambda (host args)
                (%zoom-box host (%unwrap-com-point (first args) "ZoomWindow")
                           (%unwrap-com-point (second args) "ZoomWindow") 1d0)))
        (cons "ZoomCenter"
              (lambda (host args)
                (%set-view host (%unwrap-com-point (first args) "ZoomCenter")
                           (%com-real-argument (second args) "ZoomCenter"))))
        (cons "GetAcadState" (lambda (host args) (declare (ignore args)) (%acad-state-vla host)))
        (cons "Update" (lambda (host args) (declare (ignore host args)) nil)))
  "Method name -> function (HOST ARGS), in the current document.")

(defparameter *document-methods*
  (list (cons "GetVariable" '%document-get-variable)
        (cons "SetVariable" '%document-set-variable)
        (cons "HandleToObject" '%document-handle-to-object)
        (cons "ObjectIdToObject" '%document-object-id-to-object)
        (cons "Regen" (lambda (host args)
                        (%com-integer-argument (first args) "Regen")
                        (funcall '%regenerate-fields host 16)
                        nil))
        (cons "CopyObjects" '%document-copy-objects)
        ;; AuditInfo FIX: there are no errors to correct
        (cons "AuditInfo" (lambda (host args)
                            (declare (ignore host))
                            (%com-boolean-in (first args) "AuditInfo")
                            nil))
        (cons "PurgeAll" (lambda (host args) (declare (ignore args)) (%document-purge-all host)))
        (cons "SendCommand" (lambda (host args) (declare (ignore host)) (%document-send-command args)))
        (cons "PostCommand" (lambda (host args) (declare (ignore host)) (%document-send-command args))))
  "Method name -> function (HOST ARGS).")

(defun %service-method (object name)
  (cdr (assoc name (cond ((%application-object-p object) *application-methods*)
                         ((%document-object-p object)
                          (if (and (eq :autocad (%current-product))
                                   (member name *bricscad-only-document-methods* :test #'string-equal))
                              '()
                              *document-methods*))
                         ((funcall '%dbx-object object) (symbol-value '*side-document-methods*))
                         ((%database-object-p object)
                          (remove-if-not (lambda (entry)
                                           (member (car entry) (list* "HandleToObject" "ObjectIdToObject" "CopyObjects"
                                                                      (and (not (eq :autocad (%current-product)))
                                                                           '("ObjectIdToObject32")))
                                                   :test #'string-equal))
                                         *document-methods*)))
              :test #'string-equal)))

(defun %invoke-service-method (host object name args)
  "(values RESULT T) when NAME is a service method of OBJECT."
  (let ((method (%service-method object name)))
    (if (null method)
        (values nil nil)
        (values (if (%application-object-p object)
                    (%in-current-document host (lambda (host) (funcall method host args)))
                    (funcall method host args))
                t))))

(defparameter *database-properties*
  '("Blocks" "Layers" "Linetypes" "TextStyles" "DimStyles" "Views" "Layouts"
    "Preferences" "PlotConfigurations" "Dictionaries" "Groups" "Materials" "RegisteredApplications" "UserCoordinateSystems" "Viewports"
    "SummaryInfo" "ModelSpace" "PaperSpace" "Limits" "ElevationModelSpace" "ElevationPaperSpace")
  "The properties a Database has, its Document's.")

(defparameter *document-service-properties*
  '("ActiveLinetype" "ActiveDimStyle" "ActiveLayout" "ActiveSpace" "MSpace" "ActivePViewport" "Limits"
    "Database" "DimStyles" "ObjectSnapMode" "PaperSpace" "ElevationModelSpace" "ElevationPaperSpace"
    "WindowTitle" "Preferences"))

(defparameter *application-service-properties* '("Name" "Caption" "Version"))

(defun %identity-property-p (object name)
  "True for a property every entity and table object has here."
  (or (and (member name '("Document" "Database" "Application" "ObjectID" "OwnerID" "HasExtensionDictionary" "Handle")
                   :test #'string-equal)
           (%persistent-object-p object))
      (and (member name '("ObjectID32" "OwnerID32") :test #'string-equal)
           (not (eq :autocad (%current-product)))
           (%persistent-object-p object))
      (and (string-equal name "Application")
           (or (member (cador-com-object-progid object)
                       '("AutoCAD.Plot" "AutoCAD.Application" "AutoCAD.Documents" "AutoCAD.SelectionSets" "AutoCAD.SelectionSet")
                       :test #'string-equal)
               (eql 0 (search "AutoCAD.Preferences" (cador-com-object-progid object) :test #'char-equal)))
           t)))

(defun %persistent-object-p (object)
  "True for what is in the drawing: an entity, an object of a dictionary, a symbol table or a record of one."
  (and (or (cador-com-object-backing-ename object) (%object-table-kind object) (%object-block-name object)
           (equal "AutoCAD.Layout" (cador-com-object-progid object))
           (funcall '%collection-table object)
           (eq :layouts (cador-com-object-collection-kind object)))
       t))

(defun %service-property-p (object name)
  (flet ((in (names) (and (member name names :test #'string-equal) t)))
    (cond ((%application-object-p object)
           (or (in *application-service-properties*) (funcall '%extra-property-p object name)))
          ((%document-object-p object)
           (or (in *document-service-properties*) (in *document-collection-properties*)
               (funcall '%extra-property-p object name)))
          ((%database-object-p object) (in *database-properties*))
          ((funcall '%dbx-object object) (in (symbol-value '*side-document-properties*)))
          (t (or (%collection-property-p object name) (%identity-property-p object name))))))

(defun %database-vla (host)
  (com-object->vla
   (%live-com-object host "DATABASE"
                     (lambda () (make-cador-com-object :progid "AutoCAD.Database")))))

(defun %product-name ()
  (case (%current-product) (:bricscad "BricsCAD") (:autocad "AutoCAD") (t "clautolisp")))

(defun %application-service-property (host name)
  (%al-string
   (cond ((string-equal name "Version") (%getvar-string host "ACADVER" ""))
         ((string-equal name "Name") (%product-name))
         (t (format nil "~A - [~A]" (%product-name)
                    (%in-current-document host #'%window-title))))))

(defun %window-title (host)
  (let ((name (clautolisp.drawing:drawing-name (cador-active-drawing host))))
    (if (eq :bricscad (%current-product)) (pathname-name (pathname name)) name)))

(defun %elevation-variable-p (host space)
  "True when the elevation of the block SPACE is ELEVATION: that of the active space, but
on BricsCAD, where ElevationModelSpace does not change it."
  (and (string-equal space (%active-layout-block host))
       (not (eq :bricscad (%current-product)))))

(defun %document-service-property (host name)
  (flet ((is (string) (string-equal name string))
         (elevation (space)
           (if (%elevation-variable-p host space)
               (coerce (host-getvar host "ELEVATION") 'double-float)
               (gethash (concatenate 'string "ELEVATION:" space) (cador-live-collection-ids host)
                        0d0))))
    (cond ((member name *document-collection-properties* :test #'string-equal)
           (%document-collection-property host name))
          ((is "ActiveLinetype")
           (com-object->vla (%linetype-object host (%getvar-string host "CELTYPE" "ByLayer"))))
          ((is "ActiveDimStyle")
           (com-object->vla (%dimstyle-object host (%current-dimstyle-name host))))
          ((is "ActiveLayout") (com-object->vla (%layout-object host (%current-layout-name host))))
          ((is "ActiveSpace") (cador-tilemode host))
          ((is "MSpace")
           (when (and (eql 1 (cador-tilemode host)) (not (eq :bricscad (%current-product))))
             (%automation-error "Automation Error. Invalid mode: MSpace needs a paper layout."))
           (%vlax-boolean (funcall '%in-model-space-p host)))
          ((is "ActivePViewport") (funcall '%active-paper-viewport host))
          ((is "Limits")
           (%wrap-com-point
            (loop for point in (list (host-getvar host "LIMMIN") (host-getvar host "LIMMAX"))
                  append (list (coerce (first point) 'double-float)
                               (coerce (second point) 'double-float)))))
          ((is "Database") (%database-vla host))
          ((is "Preferences") (funcall '%database-preferences host))
          ;; that of the current layout, or of the last one that was
          ((is "PaperSpace") (com-object->vla (%block-object host "*Paper_Space")))
          ((is "DimStyles") (com-object->vla (%dimstyles-collection host)))
          ((is "ObjectSnapMode")
           ;; true when a running object snap is set and not suspended (16384)
           (let ((mode (host-getvar host "OSMODE")))
             (%vlax-boolean (and (integerp mode) (plusp (logand mode 16383))
                                 (not (logtest mode 16384))))))
          ((is "WindowTitle") (%al-string (%window-title host)))
          ((is "ElevationModelSpace") (elevation "*Model_Space"))
          (t (elevation "*Paper_Space")))))

(defun %service-property-get (host object name)
  "(values VALUE T) when NAME is a service or identity property of OBJECT."
  (cond ((not (%service-property-p object name)) (values nil nil))
        ((and (or (%application-object-p object) (%document-object-p object)) (funcall '%extra-property-p object name))
         (values (funcall '%extra-property-get host object name) t))
        ((%application-object-p object) (values (%application-service-property host name) t))
        ((funcall '%dbx-object object)
         (values (if (funcall '%extra-property-p object name)
                     (funcall '%extra-property-get host object name)
                     (%document-service-property host name))
                 t))
        ((%document-object-p object) (values (%document-service-property host name) t))
        ((%database-object-p object)
         (values (host-vlax-get-property
                  host (com-object->vla (%document-object host (cador-active-document-key host)))
                  name)
                 t))
        ((%collection-property-p object name)
         (values (%collection-property-get host object name) t))
        ((string-equal name "Document")
         (let ((key (cador-active-document-key host)))
           (if (assoc key (cador-documents host) :test #'equal)
               (values (com-object->vla (%document-object host key)) t)
               (%automation-error "Automation Error. The object's drawing has no document."))))
        ((string-equal name "Database") (values (%database-vla host) t))
        ((string-equal name "Application") (values (host-vlax-get-acad-object host) t))
        ((string-equal name "HasExtensionDictionary")
         (values (%com-boolean-out (%object-extension-dictionary host object)) t))
        (t
         (let ((handle (if (eql 0 (search "OwnerID" name :test #'char-equal))
                           (%owner-handle host object)
                           (%object-handle host object))))
           (unless handle (%automation-error "Automation Error. ~A: no such object." name))
           (values (if (string-equal name "Handle")
                       (%al-string handle)
                       (parse-integer handle :radix 16))
                   t)))))

(defun %put-document-service-property (host name value)
  (flet ((is (string) (string-equal name string))
         (named () (%al-string (%table-object-name (resolve-vla-object host value 'vlax-put-property)))))
    (cond ((member name *document-collection-properties* :test #'string-equal)
           (%put-document-collection-property host name value))
          ((is "ActiveLinetype") (host-setvar host "CELTYPE" (named)))
          ((is "ActiveDimStyle")
           ;; SETVAR does not set DIMSTYLE, the CAD does
           (setf (sysvar-cell-value (cador-sysvar host "DIMSTYLE")) (%com-string (named))))
          ((is "ActiveLayout")
           (%make-layout-current host (%com-string (named))))
          ((is "ActiveSpace") (%put-active-space host value))
          ((is "MSpace") (funcall '%put-model-space host value))
          ((is "ActivePViewport")
           (funcall '%put-active-paper-viewport host
                    (%resolve-backing-entity host (resolve-vla-object host value 'vlax-put-property))))
          ((is "Limits")
           (let ((limits (%unwrap-com-point value "Limits")))
             (unless (= 4 (length limits))
               (%automation-error "Automation Error. Limits needs 4 numbers, got ~D."
                                  (length limits)))
             (host-setvar host "LIMMIN" (subseq limits 0 2))
             (host-setvar host "LIMMAX" (subseq limits 2 4))))
          ((is "ObjectSnapMode")
           ;; measured: true sets the end point snap when there is none
           (let ((mode (logand 16383 (host-getvar host "OSMODE"))))
             (host-setvar host "OSMODE"
                          (cond ((not (or (eq value t) (%com-true-p value))) (logior mode 16384))
                                ((zerop mode) 1)
                                (t mode)))))
          ((or (is "ElevationModelSpace") (is "ElevationPaperSpace"))
           (let ((space (if (is "ElevationModelSpace") "*Model_Space" "*Paper_Space"))
                 (elevation (%com-real-argument value name)))
             (if (%elevation-variable-p host space)
                 (host-setvar host "ELEVATION" elevation)
                 (setf (gethash (concatenate 'string "ELEVATION:" space)
                                (cador-live-collection-ids host))
                       elevation))))
          (t (%automation-error "Automation Error. ~A is read-only." name)))))

(defun %service-property-put (host object name value)
  "(values VALUE T) when NAME is a service or identity property of OBJECT."
  (cond ((not (%service-property-p object name)) (values nil nil))
        ((and (or (%application-object-p object) (%document-object-p object)) (funcall '%extra-property-p object name))
         (funcall '%extra-property-put host object name value)
         (values value t))
        ((%document-object-p object)
         (%put-document-service-property host name value)
         (values value t))
        ((and (or (%database-object-p object) (funcall '%dbx-object object))
              (member name '("Limits" "ElevationModelSpace" "ElevationPaperSpace")
                      :test #'string-equal))
         (%put-document-service-property host name value)
         (values value t))
        ((%collection-property-p object name)
         (%collection-property-put host object name value)
         (values value t))
        (t (clautolisp.autolisp-runtime:signal-autolisp-runtime-error
            :com-read-only-property "VLA-OBJECT property ~A is read-only." name))))
