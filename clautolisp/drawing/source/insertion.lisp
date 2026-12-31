(in-package #:clautolisp.drawing)

;;;; insertion.lisp -- a drawing copied into another one, as a block: what INSERT
;;;; does with the name of a file.
;;;;
;;;; The model space of the source becomes the block. Its layers, linetypes, text and
;;;; dimension styles, applications and blocks come with it, used or not; where the
;;;; target has one of the same name, that of the target counts. The objects that an
;;;; entity cannot do without, such as the definition of an image, are copied into
;;;; the dictionaries of the same names.
;;;;
;;;; Everything gets a new handle, and the groups that hold handles follow.

(defstruct (insertion (:constructor make-insertion (source target)))
  source target
  (handles (make-hash-table :test #'equal)) ; in the source -> in the target, or :NONE
  (block-names (make-hash-table :test #'equalp)) ; those that had to change
  (layers (make-hash-table :test #'equalp)) ; those the target spells in another way
  (places nil))                          ; handle of an object -> its dictionaries

(defparameter *insertion-tables* '(:appid :ltype :style :layer :dimstyle)
  "The symbol tables that come with an inserted drawing, but the blocks.")

(defun layout-block-name-p (name)
  "Whether NAME is that of the model space or of a paper space."
  (let ((length (length name)))
    (or (string-equal name "*Model_Space")
        (and (<= 12 length) (string-equal name "*Paper_Space" :end1 12)))))

(defun anonymous-block-name-p (name)
  (and (plusp (length name)) (char= (char name 0) #\*)
       (not (layout-block-name-p name))))

(defun %data-value (data code)
  (cdr (assoc code data :test #'%group-code=)))

(defun %handle-code-p (code)
  "Whether a group CODE holds the handle of another object."
  (and (integerp code)
       (or (<= 320 code 369) (<= 390 code 399) (<= 480 code 481) (= code 1005))))

(defun %hard-pointer-code-p (code)
  "Whether what a group CODE names must be there too."
  (or (<= 340 code 349) (<= 360 code 369)))

;;; Objects

(defun %object-places (drawing)
  "Handle of each object in the dictionaries of DRAWING -> the keys that lead to it."
  (let ((places (make-hash-table :test #'equal))
        (root (drawing-root-dictionary-handle drawing)))
    (labels ((walk (handle keys)
               (loop for (key . member) in (dictionary-object-entries drawing handle)
                     for name = (handle->string member)
                     unless (gethash name places)
                       do (setf (gethash name places) (append keys (list key)))
                          (walk name (gethash name places)))))
      (when root
        (walk root '())))
    places))

(defun %dictionary-at (drawing keys)
  "The handle of the dictionary of DRAWING where KEYS lead, made if need be; NIL when
something else is there."
  (let ((handle (entity-handle-id (ensure-root-dictionary drawing))))
    (dolist (key keys handle)
      (let ((member (dictionary-member-handle drawing handle key)))
        (cond ((null member)
               (let ((new (entity-handle-id
                           (add-entity drawing
                                       (list (cons 0 "DICTIONARY")
                                             (cons 100 "AcDbDictionary")
                                             (cons 281 1))
                                       :object-p t))))
                 (dictionary-add-entry drawing handle key new)
                 (setf handle new)))
              ((find-dictionary drawing member) (setf handle member))
              (t (return nil)))))))

(defun %insert-object (insertion handle)
  "The handle in the target of the object HANDLE of the source, copied unless the
target has one of the same name; NIL when it is not one to copy."
  (let* ((source (insertion-source insertion))
         (target (insertion-target insertion))
         (object (find-entity source handle))
         (keys (progn
                 (unless (insertion-places insertion)
                   (setf (insertion-places insertion) (%object-places source)))
                 (gethash handle (insertion-places insertion)))))
    (when (and object keys
               (not (graphical-entity-p object))
               (not (dictionary-entity-p object)))
      (let* ((folder (%dictionary-at target (butlast keys)))
             (key (first (last keys)))
             (present (and folder (dictionary-member-handle target folder key))))
        (cond (present (setf (gethash handle (insertion-handles insertion))
                             (handle->string present)))
              (folder
               (let ((copy (add-entity target
                                       (list (cons 0 (%data-value
                                                      (entity-handle-data object) 0)))
                                       :object-p t)))
                 ;; before its own pointers: they can lead back to it
                 (setf (gethash handle (insertion-handles insertion))
                       (entity-handle-id copy))
                 (setf (entity-handle-data copy)
                       (cons (cons 5 (entity-handle-id copy))
                             (%strip-codes (%moved-data insertion
                                                        (entity-handle-data object))
                                           '(5 330))))
                 (dictionary-add-entry target folder key (entity-handle-id copy))
                 (entity-handle-id copy))))))))

;;; Handles

(defun %moved-handle (insertion code handle)
  "What HANDLE, in a group CODE of the source, is in the target; NIL when nothing."
  (let ((handle (and (stringp handle) (ignore-errors (handle->string handle)))))
    (when handle
      (let ((known (gethash handle (insertion-handles insertion))))
        (cond ((eq known :none) nil)
              (known known)
              ((%hard-pointer-code-p code)
               ;; not again if it cannot be copied
               (setf (gethash handle (insertion-handles insertion)) :none)
               (%insert-object insertion handle)))))))

(defun %moved-extended-data (insertion cell)
  "The (-3 (APPLICATION (CODE . VALUE) ...) ...) CELL of the target."
  (cons (car cell)
        (loop for application in (cdr cell)
              collect (if (consp application)
                          (cons (car application)
                                (loop for pair in (cdr application)
                                      collect (if (and (consp pair) (eql (car pair) 1005))
                                                  (cons 1005
                                                        (or (%moved-handle insertion 1005
                                                                           (cdr pair))
                                                            "0"))
                                                  (copy-tree pair))))
                          application))))

(defun %without-control-groups (data)
  "DATA without the reactors and the extension dictionary, which stay in the source:
(102 . \"{ACAD_...\") to (102 . \"}\")."
  (let ((skippingp nil))
    (loop for pair in data
          for text = (and (consp pair) (%group-code= (car pair) 102) (cdr pair))
          do (when (and (stringp text)
                        (member text '("{ACAD_REACTORS" "{ACAD_XDICTIONARY")
                                :test #'string-equal))
               (setf skippingp t))
          unless skippingp collect pair
          do (when (equal text "}") (setf skippingp nil)))))

(defun %moved-data (insertion data)
  "The groups DATA of the source as they are in the target. A pointer that leads
nowhere there goes."
  (loop for pair in (%without-control-groups data)
        for code = (and (consp pair) (car pair))
        if (%group-code= code -3)
          collect (%moved-extended-data insertion pair)
        else if (%handle-code-p code)
               append (let ((moved (%moved-handle insertion code (cdr pair))))
                        (and moved (list (cons code moved))))
        else if (and (%group-code= code 2) (stringp (cdr pair))
                     (gethash (cdr pair) (insertion-block-names insertion))
                     ;; in the entities that show a block
                     (member (%data-value data 0)
                             '("INSERT" "MINSERT" "DIMENSION" "ARC_DIMENSION"
                               "LARGE_RADIAL_DIMENSION" "ACAD_TABLE")
                             :test #'equalp))
               collect (cons 2 (gethash (cdr pair) (insertion-block-names insertion)))
        else if (and (%group-code= code 8) (stringp (cdr pair)))
               collect (cons 8 (gethash (cdr pair) (insertion-layers insertion) (cdr pair)))
        else unless (%group-code= code -1)
               collect (copy-tree pair)))

;;; Tables and blocks

(defvar *inserting-reference* nil
  "Whether what is inserted is an external reference, whose records have their new names, REFERENCE|NAME, already, and
whose anonymous blocks keep theirs.")

;; The order of a hash table is that of making with some Lisps only: what is copied must have its new handles in the order of the old ones.
(defun %handle-number (record)
  (or (and record (stringp (symbol-table-record-id record))
           (parse-integer (symbol-table-record-id record) :radix 16 :junk-allowed t))
      most-positive-fixnum))

(defun %records-in-order (drawing kind)
  "The records KIND of DRAWING in the order in which they were made, that of their handles."
  (let ((records '()))
    (map-table-records (lambda (record) (push record records)) drawing kind)
    (stable-sort (sort records #'string-lessp :key #'symbol-table-record-name) #'< :key #'%handle-number)))

(defun %insert-records (insertion kind &optional (wanted (constantly t)))
  "Give the target the records KIND of the source that it does not have, those whose name is WANTED. Return
them, each with the data it had, whose pointers are still to be moved."
  (let ((source (insertion-source insertion))
        (target (insertion-target insertion))
        (new '()))
    (mapc
     (lambda (record)
       (let* ((name (symbol-table-record-name record))
              (present (find-table-record target kind name)))
         (unless (or (and (find #\| name) (not *inserting-reference*)) ; of an external reference
                     (not (or present (funcall wanted name))))
           (unless present
             (setf present (add-table-record
                            target (make-symbol-table-record
                                    :kind kind :name name
                                    :data (%strip-codes (symbol-table-record-data record)
                                                        '(5 105)))))
             (push (cons present (symbol-table-record-data record)) new)))
         ;; the target's spelling: AutoCAD 2022 has it in the entities
         (when (and (eq kind :layer) present
                    (string/= name (symbol-table-record-name present)))
           (setf (gethash name (insertion-layers insertion))
                 (symbol-table-record-name present)))
         (when (and present (stringp (symbol-table-record-id record)))
           (setf (gethash (symbol-table-record-id record) (insertion-handles insertion))
                 (symbol-table-record-id present)))))
     (%records-in-order source kind))
    new))

(defun %fresh-block-name (drawing name taken)
  "An anonymous name of the same letter as NAME that neither DRAWING nor TAKEN has."
  (let ((start (string-right-trim "0123456789" name)))
    (loop for number from 1
          for candidate = (format nil "~A~D" start number)
          unless (or (find-block drawing candidate)
                     (find-table-record drawing :block-record candidate)
                     (gethash candidate taken))
            return candidate)))

(defun %erase-block-entities (drawing name)
  (dolist (entity (block-entities drawing name))
    (setf (entity-handle-deleted-p entity) t)))

(defun %define-block (drawing name header units)
  "Give DRAWING the block NAME, without entities yet; the one it had goes. HEADER is
what its BLOCK entity says, UNITS those of its contents, an INSUNITS. Return the handle
of its record."
  (%erase-block-entities drawing name)
  (let* ((old (cdr (assoc 5 (find-block drawing name))))
         (header (%strip-codes header '(5 330 -1 -2)))
         (record (add-table-record
                  drawing (make-symbol-table-record
                           :kind :block-record :name name
                           :data (list (cons 0 "BLOCK_RECORD") (cons 2 name)
                                       (cons 70 units) (cons 280 1) (cons 281 0))))))
    (add-block drawing name
               (list* (cons 0 "BLOCK")
                      (cons 5 (or old (handle->string (allocate-handle drawing))))
                      (remove 0 header :key #'car)))
    (symbol-table-record-id record)))

(defun block-units (drawing name)
  "The units of the block NAME of DRAWING, an INSUNITS; 0 when it does not say."
  (let* ((record (find-table-record drawing :block-record name))
         (data (and record (symbol-table-record-data record)))
         (units (and (equalp "BLOCK_RECORD" (%data-value data 0)) (%data-value data 70))))
    (if (integerp units) units 0)))

(defun %block-name-list (drawing)
  "The names of the blocks of DRAWING, but its spaces."
  (let ((names '()))
    (map-blocks (lambda (name header)
                  (declare (ignore header))
                  (pushnew name names :test #'string-equal))
                drawing)
    (map-table-records (lambda (record)
                         (pushnew (symbol-table-record-name record) names
                                  :test #'string-equal))
                       drawing :block-record)
    (remove-if #'layout-block-name-p (sort names #'string-lessp))))

(defun %record-id (drawing kind name)
  (let ((record (find-table-record drawing kind name)))
    (and record (stringp (symbol-table-record-id record))
         (symbol-table-record-id record))))

(defun %model-space-entities (drawing)
  "The entities of the model space of DRAWING, in order."
  (let ((entities '())
        (insidep nil))                   ; whether the last one was there
    (do-entities (entity drawing)
      (let ((owner (entity-handle-block entity))
            (data (entity-handle-data entity)))
        (when (and (graphical-entity-p entity)
                   (or (null owner) (string-equal owner "*Model_Space")))
          ;; a vertex does not always say that its polyline is in a paper space
          (unless (member (%data-value data 0) '("VERTEX" "ATTRIB" "SEQEND")
                          :test #'equalp)
            (setf insidep (not (eql 1 (%data-value data 67)))))
          (when insidep (push entity entities)))))
    (nreverse entities)))

(defun %insert-entities (insertion entities name)
  "Copy ENTITIES into the block NAME of the target, with the groups they have. Return a
list of (COPY . GROUPS), whose pointers are still to be moved."
  (loop for entity in entities
        for copy = (add-entity (insertion-target insertion)
                               (list (cons 0 (%data-value (entity-handle-data entity)
                                                           0)))
                               :block name)
        do (setf (gethash (entity-handle-id entity) (insertion-handles insertion))
                 (entity-handle-id copy)
                 (entity-handle-layer copy)
                 (gethash (entity-handle-layer entity) (insertion-layers insertion)
                          (entity-handle-layer entity)))
        collect (cons copy (entity-handle-data entity))))

(defun %entities-by-block (drawing)
  "Block name -> its entities in DRAWING, the last one first."
  (let ((table (make-hash-table :test #'equalp)))
    (do-entities (entity drawing)
      (when (entity-handle-block entity)
        (push entity (gethash (entity-handle-block entity) table))))
    table))

(defun %inserted-names (entities)
  "The names of the blocks that ENTITIES insert."
  (loop for entity in entities
        for data = (entity-handle-data entity)
        for name = (and (equalp "INSERT" (%data-value data 0)) (%data-value data 2))
        when (stringp name) collect name))

(defun %block-uses-p (entities start name)
  "Whether the block START is or contains the block NAME, at any depth, where ENTITIES
is what %ENTITIES-BY-BLOCK gives."
  (let ((seen (make-hash-table :test #'equalp)))
    (labels ((visit (block-name)
               (or (string-equal block-name name)
                   (unless (gethash block-name seen)
                     (setf (gethash block-name seen) t)
                     (some #'visit (%inserted-names (gethash block-name entities)))))))
      (visit start))))

(defun %insert-blocks (insertion names inside &optional (but ""))
  "Give the target the blocks NAMES of the source, but the one it calls BUT, with their entities, those INSIDE
has; where it has one of the same name that one stays, and an anonymous one gets a new name. Return what
%INSERT-ENTITIES does."
  (let ((source (insertion-source insertion))
        (target (insertion-target insertion))
        (copies '()))
    ;; the names first: the entities have them
    (dolist (block-name names)
      (when (and (anonymous-block-name-p block-name) (not *inserting-reference*))
        (setf (gethash block-name (insertion-block-names insertion))
              (%fresh-block-name target block-name
                                 (let ((taken (make-hash-table :test #'equalp)))
                                   (maphash (lambda (old new)
                                              (declare (ignore old))
                                              (setf (gethash new taken) t))
                                            (insertion-block-names insertion))
                                   taken)))))
    (flet ((note-record (block-name handle)
             (let ((id (%record-id source :block-record block-name)))
               (when id
                 (setf (gethash id (insertion-handles insertion)) handle)))))
      (dolist (block-name names copies)
        (let ((new-name (gethash block-name (insertion-block-names insertion)
                                 block-name)))
          (cond ((string-equal new-name but)) ; not used, and replaced by the drawing
                ((or (find-block target new-name)
                     (find-table-record target :block-record new-name))
                 (note-record block-name (%record-id target :block-record new-name)))
                (t (note-record
                    block-name
                    (%define-block
                     target new-name
                     (let ((record (find-table-record source :block-record block-name)))
                       (substitute-if (cons 2 new-name)
                                      (lambda (pair) (%group-code= (car pair) 2))
                                      (%without-control-groups
                                       (or (find-block source block-name)
                                           (symbol-table-record-data record)))))
                     (block-units source block-name)))
                   (setf copies (append (%insert-entities
                                         insertion (reverse (gethash block-name inside))
                                         new-name)
                                        copies)))))))))

(defun %move-pointers (insertion records copies)
  "Everything has its handle: give RECORDS and COPIES the groups they had, with the pointers of the target."
  (loop for (record . data) in records
        do (setf (symbol-table-record-data record)
                 (%strip-codes (%moved-data insertion data) '(5 105 330))))
  (loop for (copy . data) in copies
        do (setf (entity-handle-data copy)
                 (cons (cons 5 (entity-handle-id copy))
                       (%strip-codes (%moved-data insertion data) '(5))))))

(defun insert-drawing (target source name)
  "Copy the drawing SOURCE into TARGET, where its model space becomes the block NAME,
whose base point is the INSBASE of SOURCE. A block NAME that TARGET had is replaced. The
other blocks of SOURCE come too, unless TARGET has one of the same name; the anonymous
ones get new names. SOURCE does not change. Return the groups of the block; signal a
DRAWING-ERROR when SOURCE has a block NAME that it uses, since a block cannot be in
itself."
  (let* ((insertion (make-insertion source target))
         (names (%block-name-list source))
         (space (%model-space-entities source))
         (inside (%entities-by-block source))
         (target-inside (%entities-by-block target))
         (records '())
         (copies '())
         (attributesp nil))
    (when (or (string= name "") (layout-block-name-p name))
      (error 'drawing-error :drawing target
                            :format-control "~S is not the name of a block"
                            :format-arguments (list name)))
    (setf attributesp (find "ATTDEF" space
                            :key (lambda (entity)
                                   (%data-value (entity-handle-data entity) 0))
                            :test #'equalp))
    ;; a block of the target counts, where both have one
    (flet ((check (entities)
             (dolist (used (%inserted-names entities))
               (when (cond ((anonymous-block-name-p used) nil)
                           ((find-block target used)
                            (%block-uses-p target-inside used name))
                           (t (string-equal used name)))
                 (error 'drawing-error
                        :drawing source
                        :format-control "the block ~A would be in itself"
                        :format-arguments (list name))))))
      (check space)
      (dolist (block-name names)
        (unless (string-equal block-name name)
          (check (gethash block-name inside)))))
    (dolist (kind *insertion-tables*)
      (setf records (append (%insert-records insertion kind) records)))
    (setf copies (%insert-blocks insertion names inside name))
    (flet ((note-record (block-name handle)
             (let ((id (%record-id source :block-record block-name)))
               (when id
                 (setf (gethash id (insertion-handles insertion)) handle)))))
      (let ((base (drawing-variable source "INSBASE"))
            (units (drawing-variable source "INSUNITS")))
        (note-record "*Model_Space"
                     (%define-block
                      target name
                      (list (cons 8 "0") (cons 2 name)
                            (cons 70 (if attributesp 2 0))
                            (cons 10 (mapcar (lambda (x) (coerce x 'double-float))
                                             (if (consp base) base '(0 0 0)))))
                      (if (integerp units) units 0)))))
    (setf copies (nconc copies (%insert-entities insertion space name)))
    (%move-pointers insertion records copies)
    (find-block target name)))

;;; What one block needs

(defun %names-used (drawing entities inside &optional more there)
  "The names of the records and the blocks of DRAWING that ENTITIES, and those of the names MORE, need, at any depth,
as the keys of a table; INSIDE is what %ENTITIES-BY-BLOCK gives. With THERE, another drawing, not what those need of which it has one
of the same name."
  (let ((names (make-hash-table :test #'equalp))
        (records (make-hash-table :test #'equal)))
    (dolist (kind (cons :block-record *insertion-tables*))
      (map-table-records (lambda (record)
                           (when (stringp (symbol-table-record-id record))
                             (setf (gethash (symbol-table-record-id record) records) record)))
                         drawing kind))
    (labels ((visit-name (name)
               (unless (or (gethash name names) (layout-block-name-p name))
                 (setf (gethash name names) t)
                 (dolist (kind (cons :block-record *insertion-tables*))
                   (let ((record (find-table-record drawing kind name)))
                     (when (and record (not (and there (find-table-record there kind name))))
                       (visit-data (symbol-table-record-data record)))))
                 (unless (and there (find-block there name))
                   (dolist (entity (gethash name inside))
                     (visit-data (entity-handle-data entity))))))
             (visit-data (data)
               (dolist (pair data)
                 (let ((code (and (consp pair) (car pair))) (value (and (consp pair) (cdr pair))))
                   (cond ((%group-code= code -3)
                          (dolist (application value)
                            (when (and (consp application) (stringp (car application)))
                              (visit-name (car application)))))
                         ((and (stringp value) (member code '(2 3 6 7 8))) (visit-name value))
                         ((and (stringp value) (%handle-code-p code))
                          (let ((record (gethash (ignore-errors (handle->string value)) records)))
                            (when record (visit-name (symbol-table-record-name record))))))))))
      (mapc #'visit-name more)
      (dolist (entity entities)
        (visit-data (entity-handle-data entity))))
    names))

(defun insert-block-contents (target name source source-name &key everything)
  "Copy what is in the block SOURCE-NAME of the drawing SOURCE into the block NAME of TARGET, which is there,
with the layers, the styles and the blocks that it needs; where TARGET has one of the same name, that of TARGET
counts. SOURCE does not change. EVERYTHING: all the layers, styles and blocks, needed or not."
  (let* ((insertion (make-insertion source target))
         (inside (%entities-by-block source))
         (entities (if (string-equal source-name "*Model_Space")
                       (%model-space-entities source)
                       (reverse (gethash source-name inside))))
         (used (%names-used source entities inside))
         (wanted-p (if everything (constantly t) (lambda (name) (gethash name used))))
         (records '()))
    (dolist (kind *insertion-tables*)
      (setf records (append (%insert-records insertion kind wanted-p) records)))
    (let* ((names (remove-if-not wanted-p (%block-name-list source)))
           (copies (%insert-blocks insertion names inside)))
      (setf copies (nconc copies (%insert-entities insertion entities name)))
      (%move-pointers insertion records copies)
      name)))

(defun %insert-owned-object (insertion handle owner)
  "Copy the object HANDLE of the source, for OWNER in the target; a dictionary goes with its entries. The new handle."
  (let* ((source (insertion-source insertion)) (target (insertion-target insertion))
         (data (entity-handle-data (find-entity source handle)))
         (dictionaryp (and (find-dictionary source handle) t))
         (copy (add-entity target (list (cons 0 (%data-value data 0))) :object-p t))
         (id (entity-handle-id copy)))
    (setf (gethash (handle->string handle) (insertion-handles insertion)) id
          (entity-handle-data copy)
          (list* (cons 5 id) (cons 0 (%data-value data 0)) (cons 330 owner)
                 (%strip-codes (%moved-data insertion data) (if dictionaryp '(0 3 5 330 350 360) '(0 5 330)))))
    (when dictionaryp
      (loop for (key . member) in (dictionary-entries-as-made source handle)
            ;; the text of a field stays as it is
            when (and (find-entity source member) (string-not-equal key "ACAD_FIELD"))
              do (dictionary-add-entry target id key (%insert-owned-object insertion member id))))
    id))

(defun %insert-extension-dictionary (insertion copy data)
  "Give COPY its own copy of the extension dictionary that the groups DATA of its original name."
  (let ((handle (cdr (second (member '(102 . "{ACAD_XDICTIONARY") data :test #'equal)))))
    (when (and handle (ignore-errors (find-dictionary (insertion-source insertion) handle)))
      (let ((new (%insert-owned-object insertion handle (entity-handle-id copy))))
        (setf (entity-handle-data copy)
              (list* (first (entity-handle-data copy))
                     (cons 102 "{ACAD_XDICTIONARY") (cons 360 new) (cons 102 "}")
                     (rest (entity-handle-data copy))))))))

(defun copy-into-drawing (target source &key entities block-name records needed-only)
  "Copy ENTITIES of the drawing SOURCE, given with their attributes and vertices, into the block BLOCK-NAME of TARGET,
NIL for its model space, and RECORDS, a list of (KIND NAME), into its symbol tables, with the layers, the styles and
the blocks that they need. Where TARGET has one of the same name, that of TARGET counts, and with NEEDED-ONLY what
that of SOURCE needs does not come. SOURCE does not change. Return
a table: handle in SOURCE -> handle in TARGET, or :NONE."
  (let* ((insertion (make-insertion source target))
         (inside (%entities-by-block source))
         (used (%names-used source entities inside (mapcar #'second records) (and needed-only target)))
         (wanted-p (lambda (name) (gethash name used)))
         (from (and entities (or (entity-handle-block (first entities)) "*Model_Space")))
         (new '()))
    (dolist (kind (append (set-difference (mapcar #'first records) (cons :block-record *insertion-tables*))
                          *insertion-tables*))
      (setf new (append (%insert-records insertion kind wanted-p) new)))
    (let ((copies (%insert-blocks insertion (remove-if-not wanted-p (%block-name-list source)) inside))
          (old (and from (%record-id source :block-record from)))
          (place (%record-id target :block-record (or block-name "*Model_Space"))))
      (when (and old place) (setf (gethash old (insertion-handles insertion)) place))
      (setf copies (nconc copies (%insert-entities insertion entities block-name)))
      (%move-pointers insertion new copies)
      (loop for (copy . data) in copies do (%insert-extension-dictionary insertion copy data)))
    (insertion-handles insertion)))
