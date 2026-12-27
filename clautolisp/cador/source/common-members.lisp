(in-package #:clautolisp.cador)

;;;; The properties and methods that every object of the drawing has -- Handle, ObjectID, OwnerID, GetXData, Erase... --
;;;; for the symbol tables, their collections, and their records. (probe-members-of-objects, probe-common-members)

(defparameter *collection-tables*
  '((:blocks . :block-record) (:layers . :layer) (:linetypes . :ltype) (:textstyles . :style) (:dimstyles . :dimstyle)
    (:views . :view) (:viewports . :vport) (:ucss . :ucs) (:registered-applications . :appid))
  "Collection kind -> the symbol table it is.")

(defun %collection-table (object)
  "The symbol table the collection OBJECT is, or NIL."
  (let ((kind (cador-com-object-collection-kind object)))
    (and (symbolp kind) (cdr (assoc kind *collection-tables*)))))

(defun %collection-handle (host object)
  "The handle of the symbol table, or the dictionary of the layouts, that the collection OBJECT is, or NIL."
  (let ((table (%collection-table object)))
    (cond (table (second (assoc table *symbol-tables*)))
          ((eq :layouts (cador-com-object-collection-kind object))
           (%named-object-handle host "ACAD_LAYOUT")))))

(defun %table-collection-vla (host handle)
  "The collection of the symbol table HANDLE, or NIL."
  (let ((collection (car (rassoc (first (find handle *symbol-tables* :key #'second :test #'equalp)) *collection-tables*))))
    (case collection
      ((nil) nil)
      (:blocks (com-object->vla (%blocks-collection host)))
      (:layers (com-object->vla (%layers-collection host)))
      (:linetypes (com-object->vla (%linetypes-collection host)))
      (:textstyles (com-object->vla (%textstyles-collection host)))
      (:dimstyles (com-object->vla (%dimstyles-collection host)))
      (:views (com-object->vla (%views-collection host)))
      (t (%document-collection-property host (ecase collection
                                               (:viewports "Viewports") (:ucss "UserCoordinateSystems")
                                               (:registered-applications "RegisteredApplications")))))))

;;; --- The methods -----------------------------------------------------------------------------

(defun %record-method-p (object name)
  "True for a method every record and symbol table has."
  (and (member name '("Delete" "Erase" "GetXData" "SetXData") :test #'string-equal)
       (%persistent-object-p object)))

(defun %call-record-method (host object name args)
  "(values RESULT T) of the method NAME of a record or a symbol table, (values NIL NIL) when it has none such."
  (if (not (%record-method-p object name))
      (values nil nil)
      (values (cond ((string-equal name "GetXData") (%record-get-xdata host object (first args)))
                    ((string-equal name "SetXData") (%record-set-xdata host object (first args) (second args)))
                    (t (%delete-any-record host object)))
              t)))

(defun %record-holder (host object)
  "(values DATA SETTER): the groups of the record or the layout OBJECT is, and what puts others there. Those of a symbol table
are its extended data only, which a file does not keep."
  (let ((record (%object-record host object)))
    (cond (record (values (symbol-table-record-data record) (lambda (data) (setf (symbol-table-record-data record) data))))
          ((%collection-table object)
           (let ((key (concatenate 'string "XDATA-OF-TABLE:" (%object-handle host object))) (table (cador-live-collection-ids host)))
             (values (gethash key table) (lambda (data) (setf (gethash key table) data)))))
          (t (let ((entity (safe-find-entity (cador-active-drawing host) (%object-handle host object))))
               (values (entity-handle-data entity) (lambda (data) (setf (entity-handle-data entity) data))))))))

(defun %record-get-xdata (host object application)
  (%get-xdata (%record-holder host object) application))

(defun %record-set-xdata (host object types values)
  (multiple-value-bind (data setter) (%record-holder host object)
    (funcall setter (%data-with-xdata host data types values))
    (clautolisp.drawing:note-drawing-modified (cador-active-drawing host))
    nil))

(defun %delete-any-record (host object)
  "Erase of a record is its Delete; a symbol table cannot be deleted."
  (let ((kind (%object-table-kind object)))
    (cond ((%object-block-name object) (%block-delete host object))
          ((eq kind :layer) (%layer-delete host object))
          ((eq kind :style) (%textstyle-delete host object))
          ((%record-table object) (%delete-record host object))
          ((equal "AutoCAD.Layout" (cador-com-object-progid object)) (%layout-delete-method host object '()))
          ((member kind '(:ltype :dimstyle)) (%delete-style-record host object kind))
          (t (%automation-error "Automation Error. The collection cannot be deleted.")))))

(defun %delete-style-record (host object kind)
  "Delete of a linetype or a dimension style, that nothing uses."
  (let ((name (%table-object-name object)))
    (when (gethash (cons kind (string-upcase name)) (%names-in-use host))
      (%automation-error "Automation Error. Object is referenced by other object(s): ~A" name))
    (remhash name (cador-table host kind))
    (setf (cador-com-object-released-p object) t)
    nil))
