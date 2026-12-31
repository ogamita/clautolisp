(in-package #:clautolisp.cador)

;;;; side-drawings.lisp -- what the object of a drawing that ObjectDBX opened (objectdbx.lisp) has beside its
;;;; collections, and CopyObjects from one drawing to another.
;;;;
;;;; The members are those that the reference of ObjectDBX gives AxDbDocument: those of a Database, and Save. It has
;;;; none of what belongs to a window: no active layer, no variables, no selection sets, no Utility.

;;; --- Members ------------------------------------------------------------------------------------------------

(defparameter *side-document-properties*
  '("DimStyles" "Dictionaries" "Groups" "Materials" "RegisteredApplications" "UserCoordinateSystems" "Viewports"
    "PlotConfigurations" "Preferences" "SummaryInfo" "Limits" "ElevationModelSpace" "ElevationPaperSpace" "Database"
    "SectionManager")
  "The properties of a side document that a document has too, but those that are bound when it is opened.")

;;; probes/sunset/probe-side-drawings-3.lsp to -5.lsp, 2026-12-31, AutoCAD 2022 and BricsCAD V25

(defun %dbx-save (host object args)
  "AxDbDocument.Save: write the drawing to the file it came from or went to. AutoCAD refuses it always."
  (declare (ignore args))
  (let ((name (%com-string (gethash "Name" (cador-com-object-properties object)))))
    (when (or (null name) (string= name ""))
      (%automation-error "Automation Error. The drawing has no file yet: use SaveAs"))
    (%report-member "Save of a drawing opened through ObjectDBX" "an Automation error: use SaveAs" "it is written")
    (when (eq :autocad (%current-product))
      (%automation-error "Automation Error. A drawing opened through ObjectDBX is written by SaveAs, not by Save"))
    (%dbx-save-as host object (list (%al-string name)))))

(defun %dbx-dxf-out (host object args)
  "AxDbDocument.DxfOut(FileName, [Precision, SaveThumbnailImage]): a DXF file. In BricsCAD, not in AutoCAD, the drawing takes its
name."
  (%write-dxf-copy host (%path-argument (first args) "DxfOut"))
  (when (%bricscad-p)
    (setf (gethash "Name" (cador-com-object-properties object)) (first args)))
  nil)

(defun %dbx-dxf-in (host object args)
  "AxDbDocument.DxfIn(FileName, [LogFileName]): the drawing is that of the DXF file, and takes its name."
  (%dbx-open host object (list (first args))))

(defparameter *side-document-methods*
  (list (cons "HandleToObject" '%document-handle-to-object)
        (cons "ObjectIdToObject" '%document-object-id-to-object)
        (cons "CopyObjects" '%document-copy-objects)))

;;; --- CopyObjects between two drawings -------------------------------------------------------------------------

(defun %copies-in-another-drawing (host objects owner)
  "CopyObjects of the VLA-objects OBJECTS, of the current drawing, into OWNER, a block or a collection of another one:
the VLA-objects of the copies and, of entities, the originals. A record goes into its own table, whatever OWNER is. What they need comes with them; of what both drawings have, that of the other counts."
  ;; probe-side-drawings-2.lsp, 2026-12-31
  (let* ((place (resolve-vla-object host owner 'vlax-invoke-method))
         (kind (cador-com-object-collection-kind place))
         (source (cador-active-drawing host))
         (entities-p (and (not (%object-record host (resolve-vla-object host (first objects) 'vlax-invoke-method)))
                          (consp kind) (eq :block-entities (car kind)))))
    (flet ((entity (vla) (cador-find-entity-by-handle host (%vla-handle host vla)))
           (record (vla)
             (let* ((object (resolve-vla-object host vla 'vlax-invoke-method))
                    (record (%object-record host object)))
               (unless record (%invalid-argument "CopyObjects"))
               (list (symbol-table-record-kind record) (symbol-table-record-name record)))))
      (let* ((entities (and entities-p (mapcar #'entity objects)))
             (all (loop for entity in entities
                        collect entity
                        append (loop for handle in (%entity-subentity-handles host entity)
                                     collect (cador-find-entity-by-handle host handle))))
             (records (unless entities-p (mapcar #'record objects)))
             (*pending-modified-entities* '()))
        (call-with-cador-document
         host (cador-com-object-document-key place)
         (lambda ()
           (let ((handles (clautolisp.drawing:copy-into-drawing
                           (cador-active-drawing host) source
                           :entities all :block-name (if entities-p (%space-owner-name kind) nil) :records records
                           ;; BricsCAD brings the linetype of a layer that is there
                           :needed-only (not (%bricscad-p)))))
             (dolist (entity entities)
               (let ((copy (cador-find-entity-by-handle host (gethash (entity-handle-id entity) handles))))
                 (setf (entity-handle-data copy) (%without-space-groups (entity-handle-data copy)))
                 (%signal-entity-appended copy)))
             (values
              (append (loop for entity in entities collect (%handle->vla host (gethash (entity-handle-id entity) handles)))
                     (loop for (kind name) in records
                           collect (%vla-of-record host (symbol-table-record-id (cador-find-table-record host kind name)))))
              entities))))))))

(defun %of-another-drawing-p (host vla)
  "Whether VLA belongs to a document that is not the current one."
  (let ((key (%vla-document-key host vla)))
    (and key (not (eq key :application)) (not (equal key (cador-active-document-key host))))))
