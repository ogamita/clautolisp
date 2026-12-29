(in-package #:clautolisp.cador)

;;;; Another name for a block, a linetype or a dimension style: the Name property of ActiveX and
;;;; -RENAME. The record, its object and all that refers to it by name follow.

(defun %rename-followed (host group old new &rest kinds)
  "Give the entities of KINDS, all of them when there are none, NEW for OLD in their GROUP."
  (clautolisp.drawing:map-entities
   (lambda (entity)
     (when (or (null kinds) (member (entity-handle-kind entity) kinds))
       (let ((pair (assoc group (entity-handle-data entity))))
         (when (and pair (stringp (cdr pair)) (string-equal (cdr pair) old))
           (setf (cdr pair) new)))))
   (cador-active-drawing host)))

(defun %rename-block-contents (host old new)
  (let* ((drawing (cador-active-drawing host))
         (header (clautolisp.drawing:find-block drawing old)))
    (clautolisp.drawing:map-entities
     (lambda (entity)
       (when (equalp old (entity-handle-block entity))
         (setf (entity-handle-block entity) new)))
     drawing)
    (when header
      (remhash old (drawing-blocks drawing))
      (clautolisp.drawing:add-block drawing new (loop for pair in header
                                                      collect (if (and (consp pair) (member (car pair) '(2 3))
                                                                       (equalp old (cdr pair)))
                                                                  (cons (car pair) new)
                                                                  pair))))
    (%rename-followed host 2 old new :insert :dimension)))

(defun %rename-followed-record (host kind object new-name)
  "Rename the record of the table KIND that OBJECT is, before its Name property is stored; the name that it has got."
  (let* ((old (%table-object-name object))
         (new (%com-string new-name))
         (record (cador-find-table-record host kind old))
         (prefix (ecase kind (:block-record "BLOCK:") (:ltype "LTYPE:") (:dimstyle "DIMSTYLE:")))
         (ids (cador-live-collection-ids host)))
    (when (or (null new) (%refused-record-name-p new :bar (not *command-renames-p*))
              (and (char= #\* (char new 0)) (or *command-renames-p* (not (eq kind :block-record))))
              (if (eq kind :block-record)
                  (%layout-block-name-p old)
                  (member old '("ByLayer" "ByBlock" "Continuous") :test #'string-equal)))
      (%automation-error "Automation Error. Invalid input: ~A cannot be renamed to ~S." old new-name))
    (when (and (char= #\* (char new 0)) (eq kind :block-record)) (setf new (%allocate-anonymous-block-name host new)))
    (when (and (cador-find-table-record host kind new) (not (string-equal old new)))
      (%automation-error "Automation Error. Duplicate record name: ~A" new))
    (when record
      (remhash old (cador-table host kind))
      (setf (symbol-table-record-name record) new
            (gethash new (cador-table host kind)) record)
      (%set-table-record-group host kind new 2 new)
      (remhash (concatenate 'string prefix (string-upcase old)) ids)
      (setf (gethash (concatenate 'string prefix (string-upcase new)) ids) (cador-com-object-id object))
      (ecase kind
        (:block-record
         (setf (cador-com-object-collection-kind object) (cons :block-entities new))
         (%rename-block-contents host old new))
        (:ltype
         (%rename-followed host 6 old new)
         (dolist (layer (%record-names host :layer))
           (when (equalp old (%layer-record-group host layer 6))
             (%set-layer-record-group host layer 6 new)))
         (when (string-equal old (%getvar-string host "CELTYPE" ""))
           (cador-set-sysvar host "CELTYPE" new)))
        (:dimstyle
         (%rename-followed host 3 old new :dimension :leader :tolerance)
         (when (string-equal old (%getvar-string host "DIMSTYLE" ""))
           (host-set-derived-sysvar host "DIMSTYLE" new)))))
    new))

(defun %followed-record-kind (object)
  "The table of the block, linetype or dimension style OBJECT, or NIL."
  (cdr (assoc (cador-com-object-progid object)
              '(("AutoCAD.Block" . :block-record) ("AutoCAD.Linetype" . :ltype)
                ("AutoCAD.DimStyle" . :dimstyle))
              :test #'string-equal)))
