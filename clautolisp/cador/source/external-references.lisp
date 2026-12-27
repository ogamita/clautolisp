;;;; external-references.lisp -- blocks that refer to a drawing file: loaded, unloaded, detached and bound.
;;;; Measured in AutoCAD 2022, BricsCAD V25.2 and V27: probes/sunset/probe-xref-command.lsp, -2.lsp and -3.lsp.
;;;;
;;;; The model space of the file is what is in the block, whose flags (70) are 4, and 32 when it is loaded, and
;;;; 8 for an overlay. All the layers, linetypes, styles and blocks of the file come with it, as REFERENCE|NAME
;;;; and with the flags 48; the layers 0 and Defpoints and the linetype Continuous are those of the drawing. An
;;;; anonymous block becomes *D|REF<n>. A reference in the file is one of the drawing under its own name, but an
;;;; overlay in it is left out.

(in-package #:clautolisp.cador)

(defparameter *reference-tables* '(:ltype :style :layer :dimstyle :block-record))

(defun %block-flags (host name)
  (let ((flags (%block-header-group host name 70))) (if (integerp flags) flags 0)))

(defun %external-reference-p (host name)
  "Whether the block NAME is an external reference."
  (and (stringp name) (logtest 4 (%block-flags host name))))

(defun %loaded-reference-p (host name)
  (= 36 (logand 36 (%block-flags host name))))

(defun %reference-names (host)
  "The names of the external references of the drawing, sorted."
  (let ((names '()))
    (clautolisp.drawing:map-blocks (lambda (name header)
                                     (declare (ignore header))
                                     (when (%external-reference-p host name) (push name names)))
                                   (cador-active-drawing host))
    (sort names #'string-lessp)))

;;; --- New names ------------------------------------------------------------------------------------------

(defun %renamed-groups (data name-of handle-of)
  "The groups DATA of an entity or a record, with the names (NAME-OF TABLE NAME) and the handles (HANDLE-OF HANDLE)
where these are not NIL."
  (let ((type (or (cdr (assoc 0 data)) "")))
    ;; the style Standard is not in the groups
    (when (and (member type '("TEXT" "MTEXT" "ATTDEF" "ATTRIB") :test #'equalp) (not (assoc 7 data))
               (funcall name-of :style "Standard"))
      (setf data (append data (list (cons 7 "Standard")))))
    (flet ((table-of (code)
             (case code
               (8 :layer)
               (6 :ltype)
               (7 (and (member type '("TEXT" "MTEXT" "ATTDEF" "ATTRIB") :test #'equalp) :style))
               (3 (and (member type '("DIMENSION" "ARC_DIMENSION" "LARGE_RADIAL_DIMENSION" "LEADER" "TOLERANCE")
                               :test #'equalp)
                       :dimstyle))
               (2 (and (member type '("INSERT" "ACAD_TABLE" "DIMENSION" "ARC_DIMENSION" "LARGE_RADIAL_DIMENSION") :test #'equalp)
                       :block-record)))))
      (loop for pair in data
            for code = (and (consp pair) (integerp (car pair)) (car pair))
            for value = (and code (cdr pair))
            collect (cond ((not (stringp value)) pair)
                          ((table-of code)
                           (let ((new (funcall name-of (table-of code) value))) (if new (cons code new) pair)))
                          ((or (<= 320 code 369) (<= 390 code 399))
                           (let ((new (funcall handle-of value))) (if new (cons code new) pair)))
                          (t pair))))))

(defun %rename-records (drawing mapping)
  "Give the records and the blocks of DRAWING the names of MAPPING, a table (TABLE . NAME) -> new name. One
whose new name is taken goes, and the other is used for it."
  (let ((handles (make-hash-table :test #'equalp)))
    (labels ((name-of (table name) (gethash (cons table (string-upcase name)) mapping))
             (handle-of (handle) (gethash handle handles)))
      (dolist (kind *reference-tables*)
        (let ((table (gethash kind (clautolisp.drawing:drawing-tables drawing))) (renamed '()))
          (when table
            (maphash (lambda (name record) (when (name-of kind name) (push (cons name record) renamed))) table)
            (loop for (name . record) in renamed
                  for new = (name-of kind name)
                  for other = (gethash new table)
                  do (remhash name table)
                     (cond (other
                            (when (and (stringp (symbol-table-record-id record)) (stringp (symbol-table-record-id other)))
                              (setf (gethash (symbol-table-record-id record) handles) (symbol-table-record-id other)))
                            (when (eq kind :block-record)
                              ;; the contents of the one that goes
                              (dolist (entity (clautolisp.drawing:block-entities drawing name))
                                (setf (entity-handle-deleted-p entity) t))))
                           (t (setf (symbol-table-record-name record) new
                                    (symbol-table-record-data record)
                                    (substitute-if (cons 2 new) (lambda (pair) (eql 2 (car pair)))
                                                   (symbol-table-record-data record) :count 1)
                                    (gethash new table) record)))))))
      (let ((blocks (drawing-blocks drawing)) (renamed '()))
        (maphash (lambda (name header) (when (name-of :block-record name) (push (cons name header) renamed))) blocks)
        (loop for (name . header) in renamed
              for new = (name-of :block-record name)
              do (remhash name blocks)
                 (unless (gethash new blocks)
                   (setf (gethash new blocks)
                         (loop for pair in header
                               collect (if (and (member (car pair) '(2 3)) (equalp name (cdr pair)))
                                           (cons (car pair) new)
                                           pair))))))
      (dolist (kind *reference-tables*)
        (clautolisp.drawing:map-table-records
         (lambda (record)
           (setf (symbol-table-record-data record)
                 (%renamed-groups (symbol-table-record-data record) #'name-of #'handle-of)))
         drawing kind))
      (clautolisp.drawing:do-entities (entity drawing)
        (when (stringp (entity-handle-block entity))
          (let ((new (name-of :block-record (entity-handle-block entity))))
            (when new (setf (entity-handle-block entity) new))))
        (when (stringp (entity-handle-layer entity))
          (let ((new (name-of :layer (entity-handle-layer entity))))
            (when new (setf (entity-handle-layer entity) new))))
        (setf (entity-handle-data entity) (%renamed-groups (entity-handle-data entity) #'name-of #'handle-of))))))

(defun %table-names (drawing kind)
  (let ((names '()))
    (clautolisp.drawing:map-table-records (lambda (record) (pushnew (symbol-table-record-name record) names
                                                                    :test #'string-equal))
                                          drawing kind)
    (when (eq kind :block-record)
      (clautolisp.drawing:map-blocks (lambda (name header) (declare (ignore header))
                                       (pushnew name names :test #'string-equal))
                                     drawing))
    names))

(defun %header-flags (drawing name)
  (let ((flags (cdr (assoc 70 (clautolisp.drawing:find-block drawing name))))) (if (integerp flags) flags 0)))

(defun %reference-mapping (host name source)
  "The new names of what is in SOURCE, for the reference NAME."
  (let ((mapping (make-hash-table :test #'equal))
        (number (loop for block in (%table-names (cador-active-drawing host) :block-record)
                      for mark = (search "|REF" block)
                      maximize (or (and mark (char= #\* (char block 0))
                                        (parse-integer block :start (+ mark 4) :junk-allowed t))
                                   0))))
    (dolist (kind *reference-tables* mapping)
      (dolist (old (%table-names source kind))
        (let ((new (cond ((find #\| old) nil)
                         ((member old (case kind
                                        (:layer '("0" "Defpoints"))
                                        (:ltype '("Continuous" "ByLayer" "ByBlock")))
                                  :test #'string-equal)
                          nil)
                         ((not (eq kind :block-record)) (format nil "~A|~A" name old))
                         ((clautolisp.drawing:layout-block-name-p old) nil)
                         ((logtest 4 (%header-flags source old)) nil)
                         ((eql #\* (char old 0))
                          (format nil "~A|REF~D" (string-right-trim "0123456789" old) (incf number)))
                         (t (format nil "~A|~A" name old)))))
          (when new (setf (gethash (cons kind (string-upcase old)) mapping) new)))))))

;;; --- Loading -------------------------------------------------------------------------------------------

(defvar *references-being-loaded* '() "Their names: one in itself is left out.")

(defvar *xref-parent-not-found* nil
  "While a parent reference that cannot be resolved is being emptied, its name. Its
childless nested references are then kept as orphans (their parent recorded) instead
of being detached, so -XREF ? can report them Orphaned. NIL in every other path,
including a normal reload-refresh, where a childless nested reference is detached.")

(defun %reference-file (host path &optional from)
  "The file that the PATH of a reference means: as it is, or from the directory of the drawing FROM, a path, or
its name alone there; NIL when it is not found."
  (let* ((path (substitute #\/ #\\ path))
         (drawing (or from (clautolisp.drawing:drawing-path (cador-active-drawing host))))
         (directory (and drawing (uiop:pathname-directory-pathname drawing))))
    (or (and directory
             (loop for name in (list path (%file-base path))
                   thereis (ignore-errors (probe-file (merge-pathnames (uiop:parse-unix-namestring name) directory)))))
        (cador-find-drawing-file path)
        (cador-find-drawing-file (%file-base path)))))

(defun %leave-out-of (source name)
  "Take the reference NAME and its inserts out of the drawing SOURCE."
  (clautolisp.drawing:do-entities (entity source)
    (when (and (eq :insert (entity-handle-kind entity)) (equalp name (%entity-group-value entity 2)))
      (setf (entity-handle-deleted-p entity) t)))
  (remhash name (gethash :block-record (clautolisp.drawing:drawing-tables source)))
  (remhash name (drawing-blocks source)))

(defun %leave-out-unused-anonymous-blocks (source)
  (let ((used (make-hash-table :test #'equalp)))
    (clautolisp.drawing:do-entities (entity source)
      (let ((name (%entity-group-value entity 2))) (when (stringp name) (setf (gethash name used) t))))
    (dolist (block (%table-names source :block-record))
      (when (and (eql #\* (char block 0)) (not (clautolisp.drawing:layout-block-name-p block))
                 (not (gethash block used)))
        (dolist (entity (clautolisp.drawing:block-entities source block)) (setf (entity-handle-deleted-p entity) t))
        (%leave-out-of source block)))))

(defun %put-dependent-flags (host name)
  "The records that the reference NAME brought depend on it."
  (let ((drawing (cador-active-drawing host)) (prefix (concatenate 'string name "|")))
    (dolist (kind '(:ltype :style :layer :dimstyle))
      (dolist (record (%table-names drawing kind))
        (when (%starts-with-p prefix record)
          (%set-table-record-group host kind record 70
                                   (logior 48 (let ((flags (%layer-like-flags host kind record))) flags))))))
    (dolist (block (%blocks-in-reference host name))
      (%put-block-header-group host block 70 (logior 48 (%block-flags host block))))))

(defun %starts-with-p (prefix name)
  (let ((end (mismatch prefix name :test #'char-equal))) (or (null end) (= end (length prefix)))))

(defun %layer-like-flags (host kind name)
  (let ((flags (cdr (assoc 70 (symbol-table-record-data (cador-find-table-record host kind name))))))
    (if (integerp flags) flags 0)))

(defun %blocks-in-reference (host name)
  "(values BLOCKS REFERENCES): the names of the blocks that the block NAME inserts, at any depth, and of the
references among them, in which it does not look."
  (let ((blocks '()) (references '()) (inside (make-hash-table :test #'equalp)))
    (clautolisp.drawing:do-entities (entity (cador-active-drawing host))
      (when (entity-handle-block entity) (push entity (gethash (entity-handle-block entity) inside))))
    (labels ((visit (block)
               (dolist (entity (gethash block inside))
                 (let ((used (and (member (entity-handle-kind entity)
                                          '(:insert :dimension :arc_dimension :large_radial_dimension))
                                  (%entity-group-value entity 2))))
                   (cond ((or (not (stringp used)) (string-equal used name)) nil)
                         ((%external-reference-p host used) (pushnew used references :test #'string-equal))
                         ((member used blocks :test #'string-equal) nil)
                         ((clautolisp.drawing:find-block (cador-active-drawing host) used)
                          (push used blocks)
                          (visit used)))))))
      (visit name))
    ;; and those of the file that nothing inserts
    (let ((prefix (concatenate 'string name "|")))
      (dolist (block (%table-names (cador-active-drawing host) :block-record))
        (when (%starts-with-p prefix block) (pushnew block blocks :test #'string-equal))))
    (values blocks references)))

(defun %load-reference (host name source path)
  "Put what is in the drawing SOURCE, read from PATH, into the empty block NAME, a reference."
  (let ((*references-being-loaded* (cons name *references-being-loaded*)))
    ;; the references in it first
    (dolist (block (%table-names source :block-record))
      (when (logtest 4 (%header-flags source block))
        (cond ((or (logtest 8 (%header-flags source block))
                   (member block *references-being-loaded* :test #'string-equal))
               (%leave-out-of source block))
              ((clautolisp.drawing:find-block (cador-active-drawing host) block)
               ;; already present: NAME is (also) its parent -- record so an Orphaned
               ;; status survives NAME becoming Not Found.
               (setf (gethash block (cador-reference-parents host)) name))
              (t (let* ((file (cdr (assoc 1 (clautolisp.drawing:find-block source block))))
                        (found (and (stringp file) (%reference-file host file path))))
                   (when found
                     (cador-define-external-reference host file block nil found)
                     (setf (gethash block (cador-reference-parents host)) name)))))))
    (%leave-out-unused-anonymous-blocks source)
    (%rename-records source (%reference-mapping host name source))
    (let ((clautolisp.drawing:*inserting-reference* t))
      (%copy-block-contents host name source "*Model_Space" :everything t))
    (%put-block-header-group host name 70 (logior 36 (%block-flags host name)))
    (%put-dependent-flags host name)
    t))

(defun %empty-reference (host name)
  "Take what the reference NAME loaded out of the drawing, but its layers."
  (%forget-reference-database host name)
  (let ((drawing (cador-active-drawing host)) (prefix (concatenate 'string name "|")))
    (multiple-value-bind (blocks references) (%blocks-in-reference host name)
      ;; one that -XBIND gave to the drawing stays
      (setf blocks (remove-if-not (lambda (block) (find #\| block)) blocks))
      (clautolisp.drawing:do-entities (entity drawing)
        (when (member (entity-handle-block entity) (cons name blocks) :test #'equalp)
          (setf (entity-handle-deleted-p entity) t)))
      (dolist (block blocks) (%forget-block host block))
      (dolist (kind '(:ltype :style :dimstyle))
        (dolist (record (%table-names drawing kind))
          (when (%starts-with-p prefix record) (remhash record (cador-table host kind)))))
      ;; a reference that only this one had goes with it -- unless this one is being
      ;; emptied because it cannot be resolved, when the childless nested reference is
      ;; kept as an orphan (its parent recorded) so -XREF ? can report it Orphaned.
      (dolist (other references)
        (unless (%inserts-of host other)
          (if *xref-parent-not-found*
              (setf (gethash other (cador-reference-parents host)) *xref-parent-not-found*)
              (%detach-reference host other)))))))

(defun %forget-block (host name)
  (remhash name (cador-table host :block-record))
  (remhash name (drawing-blocks (cador-active-drawing host)))
  (remhash (concatenate 'string "BLOCK:" (string-upcase name)) (cador-live-collection-ids host)))

(defun %inserts-of (host name)
  (let ((inserts '()))
    (clautolisp.drawing:do-entities (entity (cador-active-drawing host))
      (when (and (eq :insert (entity-handle-kind entity)) (equalp name (%entity-group-value entity 2)))
        (push entity inserts)))
    (nreverse inserts)))

(defun %reference-status (host name &optional seen)
  "The status of the external reference NAME, as -XREF ? reports it:
\"Loaded\" when its file was read in and it is inserted, \"Unreferenced\" when it
is loaded but no INSERT uses it, \"Unloaded\" when the user unloaded it but the
file is still resolvable, \"Not Found\" when its file cannot be resolved, and
\"Orphaned\" for a nested reference whose parent reference is itself Not Found or
Orphaned (its parent is recorded at splice time, so the status survives the parent
becoming unresolvable). SEEN guards the parent walk against a cycle."
  (let ((parent (gethash name (cador-reference-parents host))))
    (cond ((and (stringp parent)
                (not (member name seen :test #'string-equal))
                (%external-reference-p host parent)
                (member (%reference-status host parent (cons name seen))
                        '("Not Found" "Orphaned") :test #'string=))
           "Orphaned")
          ((%loaded-reference-p host name)
           (if (%inserts-of host name) "Loaded" "Unreferenced"))
          ((%reference-file host (or (%block-header-group host name 1) "")) "Unloaded")
          (t "Not Found"))))

(defun %report-reference (operator given autocad bricscad)
  (clautolisp.autolisp-runtime:report-vendor-divergence "external-reference" operator given autocad bricscad))

(defun %unload-reference (host name &key layers)
  "Unload the reference NAME. Its layers stay, but with LAYERS; AutoCAD takes the flag 32 from them."
  (when (%loaded-reference-p host name)
    (%empty-reference host name)
    (when layers (%remove-reference-layers host name))
    (%put-block-header-group host name 70 (logandc2 (%block-flags host name) 32))
    (%report-reference "COMMAND" "the layers of a reference that is unloaded" "the flags 16" "the flags 48")
    (unless (%command-bricscad-p)
      (let ((prefix (concatenate 'string name "|")))
        (dolist (layer (%table-names (cador-active-drawing host) :layer))
          (when (%starts-with-p prefix layer) (%set-layer-flag host layer 32 nil)))))
    t))

(defun %remove-reference-layers (host name)
  (let ((prefix (concatenate 'string name "|")))
    (dolist (layer (%table-names (cador-active-drawing host) :layer))
      (when (%starts-with-p prefix layer) (remhash layer (cador-table host :layer))))))

(defun %reload-reference (host name)
  "Load the reference NAME again. Its layers keep their properties when VISRETAIN is 1. NIL when the file is not
there: it is not loaded any more then."
  (let* ((path (%reference-file host (or (%block-header-group host name 1) "")))
         (source (and path (ignore-errors (clautolisp.drawing:read-drawing path)))))
    (unless source
      (let ((stored (%block-header-group host name 1)))
        (when (and (stringp stored) (string/= stored ""))
          (%say "; cador: cannot find the external reference file ~A for ~A -- it is not loaded."
                stored name)))
      ;; NAME could not be resolved: keep its childless nested references as orphans.
      (let ((*xref-parent-not-found* name))
        (%unload-reference host name)))
    (when source
      (when (%loaded-reference-p host name) (%empty-reference host name))
      (when (eql 0 (%sysvar-value host "VISRETAIN" 1)) (%remove-reference-layers host name))
      (let ((layers (%table-names source :layer)) (prefix (concatenate 'string name "|")))
        (%load-reference host name source path)
        ;; on AutoCAD the layers that the file has no more go
        (unless (%command-bricscad-p)
          (dolist (layer (%table-names (cador-active-drawing host) :layer))
            (when (and (%starts-with-p prefix layer)
                       (not (member (subseq layer (length prefix)) layers :test #'string-equal)))
              (remhash layer (cador-table host :layer)))))
        t))))

;;; --- ActiveX --------------------------------------------------------------------------------------------

(defun %reference-method-p (name)
  (and (member name '("Unload" "Reload" "Detach" "Bind") :test #'string-equal) t))

(defun %reference-method (host block name args)
  "Unload, Reload, Detach and Bind(bPrefixName) of the block BLOCK."
  (cond ((not (%external-reference-p host block))
         (%report-reference "vlax-invoke-method" (format nil "~A of a block that is no reference" name) "an error" "nil")
         (unless (%command-bricscad-p)
           (%automation-error "Automation Error. ~A is no external reference" block)))
        ((string-equal name "Unload") (%unload-reference host block))
        ((string-equal name "Reload") (%reload-reference host block))
        ((string-equal name "Detach") (%detach-reference host block))
        (t (let ((merge (first args)))
             ;; one that is not loaded yet is loaded for that
             (unless (%loaded-reference-p host block) (%reload-reference host block))
             (unless (%bind-reference host block (and merge (not (eql merge 0))
                                                      (not (%com-symbol-named-p merge ":VLAX-FALSE"))))
               (%automation-error "Automation Error. ~A is not loaded" block)))))
  nil)

(defun %reference-database-key (name) (concatenate 'string "*XREF:" (string-upcase name) "*"))

(defun %reference-database (host name)
  "The drawing that the reference NAME comes from, an AxDbDocument; NIL when its file is not there."
  (let* ((key (%reference-database-key name)) (ids (cador-live-collection-ids host))
         (path (and (null (gethash key ids)) (%reference-file host (or (%block-header-group host name 1) ""))))
         (drawing (and path (ignore-errors (clautolisp.drawing:read-drawing path)))))
    (when drawing
      (push (cons key (cador-prepare-document-drawing host drawing)) (cador-side-documents host))
      (setf (gethash key ids) (%side-document-vla host key (namestring path))))
    (values (gethash key ids))))

(defun %forget-reference-database (host name)
  (let ((key (%reference-database-key name)))
    (when (gethash key (cador-live-collection-ids host))
      (remhash key (cador-live-collection-ids host))
      (setf (cador-side-documents host) (remove key (cador-side-documents host) :key #'car :test #'equal))
      (remhash key (cador-document-sessions host)))))

(defun %nested-reference-p (host name)
  "Whether the reference NAME is there for another one alone."
  (let ((inserts (%inserts-of host name)))
    (and inserts
         (every (lambda (insert)
                  (let ((block (entity-handle-block insert)))
                    (and block (or (find #\| block) (%external-reference-p host block)))))
                inserts))))

(defun %detach-reference (host name)
  "Take the reference NAME and its inserts out of the drawing."
  (%empty-reference host name)
  (dolist (insert (%inserts-of host name)) (%erase-entity-and-run host insert))
  (%remove-reference-layers host name)
  (%forget-block host name)
  (remhash name (cador-reference-parents host))
  t)

;;; --- Binding -------------------------------------------------------------------------------------------

(defun %bound-mapping (host name merge)
  "The names of what the reference NAME brought when it is bound: NAME$<n>$RECORD, or RECORD with MERGE."
  (let* ((drawing (cador-active-drawing host)) (prefix (concatenate 'string name "|"))
         (mapping (make-hash-table :test #'equal)))
    (dolist (kind *reference-tables*)
      (let ((names (%table-names drawing kind)))
        (dolist (old names)
          (when (%starts-with-p prefix old)
            (let ((own (subseq old (length prefix))))
              (setf (gethash (cons kind (string-upcase old)) mapping)
                    (if merge
                        own
                        (loop for n from 0
                              for new = (format nil "~A$~D$~A" name n own)
                              unless (member new names :test #'string-equal) return new))))))))
    (let ((number (loop for block in (%table-names drawing :block-record)
                        when (and (eql #\* (char block 0)) (not (find #\| block)))
                          maximize (or (parse-integer (string-left-trim "*ABCDEFGHIJKLMNOPQRSTUVWXYZ" (string-upcase block))
                                                      :junk-allowed t)
                                       0))))
      (dolist (block (%blocks-in-reference host name))
        (when (and (eql #\* (char block 0)) (find #\| block))
          (setf (gethash (cons :block-record (string-upcase block)) mapping)
                (format nil "~A~D" (subseq block 0 (position #\| block)) (incf number))))))
    mapping))

(defun %bind-reference (host name merge)
  "Make the reference NAME a block of the drawing, and what it brought its own; with MERGE under their own names,
where one of the drawing counts. NIL when it is not loaded."
  (when (%loaded-reference-p host name)
    (multiple-value-bind (blocks references) (%blocks-in-reference host name)
      (declare (ignore blocks))
      (dolist (other references) (%bind-reference host other merge))
      (let ((mapping (%bound-mapping host name merge)) (drawing (cador-active-drawing host)))
        (%report-reference "COMMAND" "what a reference brought when it is bound" "the flags 0" "the flags 32")
        ;; before the names change: a record of the drawing keeps its flags
        (maphash (lambda (key new)
                   (declare (ignore new))
                   (destructuring-bind (kind . old) key
                     (let ((bits (if (%command-bricscad-p) 16 48)))
                       (if (eq kind :block-record)
                           (%put-block-header-group host old 70 (logandc2 (%block-flags host old) bits))
                           (%set-table-record-group host kind old 70
                                                    (logandc2 (%layer-like-flags host kind old) bits))))))
                 mapping)
        (%rename-records drawing mapping)
        (setf (gethash name (drawing-blocks drawing))
              (loop for pair in (clautolisp.drawing:find-block drawing name)
                    unless (eql 1 (car pair))
                      collect (if (eql 70 (car pair)) (cons 70 (logandc2 (cdr pair) 60)) pair)))
        (clautolisp.drawing:note-drawing-modified drawing)
        t))))

(defun %load-references-of (host drawing)
  "Load the references of DRAWING, which was just opened; one whose file is not there has nothing in it."
  (let ((dbmod (clautolisp.drawing:drawing-dbmod drawing)))
    (%call-in-drawing
     host drawing
     (lambda ()
       (dolist (name (%reference-names host))
         (when (and (%loaded-reference-p host name)
                    (null (%block-entity-handles host name)))
           (%reload-reference host name)))))
    (setf (clautolisp.drawing:drawing-dbmod drawing) dbmod))
  drawing)

;;; --- In a file -----------------------------------------------------------------------------------------

(defun %call-without-loaded-contents (host drawing function)
  "Call FUNCTION while the references of DRAWING have nothing in them: a file has only their paths, and their layers
and styles."
  (let ((erased '()) (records '()) (headers '()))
    (unwind-protect
         (progn
           (%call-in-drawing
            host drawing
            (lambda ()
              (let ((all '()))
                (dolist (name (%reference-names host))
                  (push name all)
                  (dolist (block (%blocks-in-reference host name))
                    (push block all)
                    (let ((record (cador-find-table-record host :block-record block))
                          (header (clautolisp.drawing:find-block drawing block)))
                      (when record (push (cons block record) records) (remhash block (cador-table host :block-record)))
                      (when header (push (cons block header) headers) (remhash block (drawing-blocks drawing))))))
                (when all
                  (clautolisp.drawing:do-entities (entity drawing)
                    (when (member (entity-handle-block entity) all :test #'equalp)
                      (push entity erased)))))
              (dolist (entity erased) (setf (entity-handle-deleted-p entity) t))))
           (funcall function))
      (dolist (entity erased) (setf (entity-handle-deleted-p entity) nil))
      (loop for (name . record) in records
            do (setf (gethash name (gethash :block-record (clautolisp.drawing:drawing-tables drawing))) record))
      (loop for (name . header) in headers do (setf (gethash name (drawing-blocks drawing)) header)))))

;;; --- -XREF ---------------------------------------------------------------------------------------------

(defun %references-named (host token)
  "The external references that TOKEN, a list of names and patterns, takes."
  (and (stringp token)
       (let ((names (%reference-names host)))
         (remove-duplicates
          (loop for pattern in (%split-string-on #\, token)
                append (remove-if-not (lambda (name) (or (string-equal name pattern)
                                                         (simple-wildcard-match-p name pattern)))
                                      names))
          :test #'string-equal :from-end t))))

(defun %attached-file (host path)
  "The file that PATH, given to Attach, means: also from the directory of the drawing."
  (or (cador-find-drawing-file path)
      (let ((drawing (clautolisp.drawing:drawing-path (cador-active-drawing host))))
        (and drawing
             (string/= path "")
             (let ((file (ignore-errors
                          (probe-file (merge-pathnames (uiop:parse-unix-namestring (substitute #\/ #\\ path))
                                                       (uiop:pathname-directory-pathname drawing))))))
               (and file (pathname-name file) file))))))

(defun %xref-attach (host tokens overlay)
  "The options Attach and Overlay: the file, or on AutoCAD the name of a reference, then what INSERT asks."
  (loop
    (let ((answer (and tokens (not (%note-input-end (first tokens))) (%text-token (first tokens)) (pop tokens))))
      (when (or (null answer) (string= answer "")) (return tokens))
      (let ((there (and (%external-reference-p host answer) answer)))
        (when there
          (%report-reference "COMMAND" "Attach of the name of a reference that is there" "one more insert" "refused")
          (when (%command-bricscad-p) (return tokens)))
        (let ((name (or there (%file-block-name answer))))
          (multiple-value-bind (donep reason)
              (if there t (cador-define-external-reference host (%path-as-kept host answer) name overlay
                                                                 (%attached-file host answer)))
            (cond ((and donep (not (%loaded-reference-p host name))) (return tokens))
                  (donep (return (%insert-named-block host name tokens)))
                  (t (%note-refused-input "~A, for a reference: ~A" answer reason)))))))))

(defun %cmd-xref (host tokens)
  "-XREF: ?, Bind, Detach, Path, Unload, Reload with names, Overlay, and Attach, which RETURN means."
  (let ((option (pop tokens)))
    (flet ((is (&rest names) (apply #'%command-option-p option names))
           (names ()
             (let ((answer (and tokens (not (%note-input-end (first tokens))) (%text-token (first tokens)) (pop tokens))))
               (%references-named host answer))))
      (cond
        ((or (null option) (%note-input-end option)) nil)
        ((or (equal option "") (is "a" "attach")) (%xref-attach host tokens nil))
        ((is "o" "overlay") (%xref-attach host tokens t))
        ((is "?") (when (%text-token (first tokens)) (funcall '%list-references host (first tokens))) (rest tokens))
        ((is "b" "bind")
         (let ((merge (eql 1 (%sysvar-value host "BINDTYPE" 0))))
           (dolist (name (names) tokens) (when (%external-reference-p host name) (%bind-reference host name merge)))))
        ((is "d" "detach")
         (dolist (name (names) tokens)
           (when (and (%external-reference-p host name) (not (%nested-reference-p host name)))
             (%detach-reference host name))))
        ((is "u" "unload") (dolist (name (names) tokens) (%unload-reference host name)))
        ((is "r" "reload")
         (dolist (name (names) tokens)
           (when (%external-reference-p host name) (%reload-reference host name))))
        ((is "p" "path")
         (dolist (name (names) tokens)
           (let ((path (and tokens (not (%note-input-end (first tokens))) (%text-token (first tokens)) (pop tokens))))
             (when (and path (string/= path ""))
               (if (%reference-file host path)
                   (progn (%put-block-header-group host name 1 path) (%reload-reference host name))
                   (%note-refused-input "~A, for a reference: there is no such file" path))))))
        (t tokens)))))

(define-cador-command "-XREF" '%cmd-xref)
