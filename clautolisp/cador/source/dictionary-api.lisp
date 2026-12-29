(in-package #:clautolisp.cador)

;;;; Named-object-dictionary, xrecord and REGAPP HAL methods on
;;;; cador — the AutoLISP adapter over the pure-CL dictionary /
;;;; appid layer in clautolisp.drawing (dictionary.lisp).
;;;;
;;;; Dictionaries and xrecords are stored in the ACTIVE-DRAWING's
;;;; ENTITIES table as handle-bearing entities (see dictionary.lisp),
;;;; so DICTSEARCH / DICTNEXT return the same entget-style
;;;; (-1 . ename)-headed group-code list that ENTGET produces, and the
;;;; object enames feed straight back into ENTGET / ENTMOD / ENTDEL.

;;; --- Helpers ----------------------------------------------------

(defun %dict-member-view (host member-handle)
  "The entget-style AutoLISP view of the dictionary member stored under
MEMBER-HANDLE, or NIL if it no longer exists. XData is suppressed, like
plain ENTGET / DICTSEARCH. HOST supplies the ename intern cache."
  (let ((entity (safe-find-entity (cador-active-drawing host) member-handle)))
    (and entity (entity->al-view host entity))))

(defun %require-dict-handle (host dict-ename operator-name)
  "Resolve DICT-ENAME to a live dictionary hex handle, or NIL when it
is not a dictionary. Signals :invalid-ename only when DICT-ENAME is not
an ename at all."
  (let* ((handle (ename->handle dict-ename operator-name host))
         (drawing (cador-active-drawing host)))
    (and (clautolisp.drawing:find-dictionary drawing handle) handle)))

;;; --- Method definitions -----------------------------------------

;;; --- The named-object dictionary of a fresh drawing -------------
;;;
;;; cador-entget-subclass-layout-and-record-pointers, item 5, and
;;; deferred-nod-default-contents. A new drawing's NOD holds, per product,
;;; the objects *MEASURED-DEFAULT-OBJECTS* (default-objects.lisp, generated
;;; from the entget-pointers probe, section 12) lists: the dictionaries and
;;; what they contain -- layouts, materials, styles, scales, visual styles,
;;; the variable dictionary -- with their measured groups. BricsCAD dialects
;;; get BricsCAD's set, every other dialect AutoCAD's. A layer record's 390
;;; is the Normal plot style name (ACAD_PLOTSTYLENAME's placeholder), its 347
;;; the Global material.

(defparameter *default-object-record-kinds*
  ;; a pointer's TYPE naming a symbol table record -> the table kind
  '(("BLOCK_RECORD" . :block-record) ("LAYER" . :layer) ("LTYPE" . :ltype)
    ("STYLE" . :style) ("VPORT" . :vport) ("DIMSTYLE" . :dimstyle)
    ("APPID" . :appid) ("UCS" . :ucs) ("VIEW" . :view)))

(defun %default-ref-p (pair)
  (and (consp pair) (consp (cdr pair)) (eq :ref (cadr pair))))

(defun %populate-default-named-objects (host drawing root-handle)
  "File the product's default objects in the fresh root dictionary ROOT-HANDLE.
Two passes: make every object (filed in its dictionary), then resolve each
(CODE :REF TYPE NAME) pointer -- to the table record of that name, else to
the made object of that type and key; one to nothing is 0, one that is not
found is left out."
  (let* ((made '())
         (key (%default-objects-key host))
         (forms (%measured-set key *measured-default-objects*)))
    (labels ((make (dict-handle form)
               (destructuring-bind (key type body members &optional xdict) form
                 (let* ((object (clautolisp.drawing:add-entity
                                 drawing (list (cons 0 type))))
                        (handle (clautolisp.drawing:entity-handle-id object)))
                   ;; filed first, its body after: filing stamps the owner
                   ;; by removing every 330, and a LAYOUT has a second one
                   ;; (its block record)
                   (clautolisp.drawing:dictionary-add-entry drawing dict-handle key handle)
                   (setf (clautolisp.drawing:entity-handle-data object)
                         (append (clautolisp.drawing:entity-handle-data object)
                                 (copy-tree body)))
                   (push (list type key handle) made)
                   (dolist (member members)
                     (make handle member))
                   (when xdict
                     (attach-xdict object xdict)))))
             (attach-xdict (owner form)
               ;; OWNER's own extension dictionary FORM, owned by it, and the
               ;; {ACAD_XDICTIONARY (360 . xdict)} group in OWNER's data
               (destructuring-bind (key type body members &optional xdict) form
                 (declare (ignore key xdict))
                 (let* ((object (clautolisp.drawing:add-entity drawing (list (cons 0 type))))
                        (handle (clautolisp.drawing:entity-handle-id object))
                        (data (clautolisp.drawing:entity-handle-data owner)))
                   (setf (clautolisp.drawing:entity-handle-data object)
                         (append (clautolisp.drawing:entity-handle-data object)
                                 (list (cons 330 (clautolisp.drawing:entity-handle-id owner)))
                                 (copy-tree body)))
                   (setf (clautolisp.drawing:entity-handle-data owner)
                         (append (list (first data))
                                 (list (cons 102 "{ACAD_XDICTIONARY") (cons 360 handle)
                                       (cons 102 "}"))
                                 (rest data)))
                   (dolist (member members)
                     (make handle member)))))
             (resolve (type name)
               ;; a pointer to nothing is there, as 0: AutoCAD refuses a detail
               ;; view style without it
               (when (string-equal type "erased")
                 (return-from resolve "0"))
               (let ((kind (cdr (assoc type *default-object-record-kinds*
                                       :test #'string-equal))))
                 ;; the second layout has its block in every new drawing
                 (when (and (eq kind :block-record) (string-equal name "*Paper_Space0")
                            (null (cador-find-table-record host kind name)))
                   (clautolisp.drawing:add-table-record
                    drawing
                    (clautolisp.drawing:make-symbol-table-record
                     :kind :block-record :name name
                     :data (list (cons 0 "BLOCK_RECORD") (cons 2 name) (cons 70 0)))))
                 (if kind
                     (let ((record (cador-find-table-record host kind name)))
                       (and record (symbol-table-record-id record)))
                     (third (find-if (lambda (m)
                                       (and (string-equal type (first m))
                                            (string= name (second m))))
                                     made))))))
      (dolist (form forms)
        (make root-handle form))
      ;; The extension dictionaries (AutoCAD's: layer 0, *Model_Space's
      ;; BLOCK_RECORD, the LAYER TABLE with ACAD_LAYERSTATES), owned by the
      ;; object itself: -1 0 330 5 100 280 281, no reactor group.
      (dolist (entry (%measured-set key *measured-extension-dictionaries*))
        (destructuring-bind (owner (key type body members)) entry
          (declare (ignore key))
          (let ((owner-handle (%extension-dictionary-owner-handle host owner)))
            (when owner-handle
              (let* ((object (clautolisp.drawing:add-entity drawing (list (cons 0 type))))
                     (handle (clautolisp.drawing:entity-handle-id object)))
                (setf (clautolisp.drawing:entity-handle-data object)
                      (append (clautolisp.drawing:entity-handle-data object)
                              (list (cons 330 owner-handle))
                              (copy-tree body)))
                (setf (gethash owner-handle (%cador-extension-dictionaries host)) handle)
                (dolist (member members)
                  (make handle member)))))))
      (dolist (m made)
        (let* ((entity (clautolisp.drawing:find-entity drawing (third m)))
               (data (clautolisp.drawing:entity-handle-data entity)))
          (when (find-if #'%default-ref-p data)
            (setf data
                  (loop for pair in data
                        for target = (and (%default-ref-p pair)
                                          (resolve (third pair) (fourth pair)))
                        if (not (%default-ref-p pair)) collect pair
                        else if target collect (cons (car pair) target)))
            (when (string-equal (first m) "ACDBDICTIONARYWDFLT")
              ;; the default after the entries, as listed:
              ;; ... 3 350 (100 . "AcDbDictionaryWithDefault") (340 . default)
              (let ((tail (member "AcDbDictionaryWithDefault" data
                                  :key (lambda (p) (and (consp p) (cdr p)))
                                  :test #'equal)))
                (when tail
                  (setf data (append (ldiff data tail)
                                     (remove-if-not (lambda (p) (member (car p) '(3 350)))
                                                    tail)
                                     (remove-if (lambda (p) (member (car p) '(3 350)))
                                                tail))))))
            (setf (clautolisp.drawing:entity-handle-data entity) data)))))))

(defun %default-objects-key (host)
  "(PRODUCT UNITS VERSION): the set of default objects a new drawing gets --
BricsCAD's under the BricsCAD dialects, AutoCAD's under the others; imperial
when the drawing's MEASUREMENT is 0 (acad.dwt, Default-imperial.dwt), metric
otherwise (acadiso.dwt, Default-m.dwt); the dialect's version (NIL for a
versionless one) -- the templates the probe:template-defaults jobs measured,
per version as the dialects distinguish them."
  (let ((cell (cador-sysvar host "MEASUREMENT"))
        (dialect (ignore-errors (clautolisp.autolisp-runtime:current-evaluation-dialect))))
    (list (if (eq (%current-product) :bricscad) :bricscad :autocad)
          (if (and cell (eql 0 (sysvar-cell-value cell))) :imperial :metric)
          (and dialect
               (ignore-errors (clautolisp.autolisp-reader:autolisp-dialect-version dialect))))))

(defun %measured-set (key table)
  "The entries of TABLE (((PRODUCT UNITS VERSION) . entries) ...) for KEY
\(PRODUCT UNITS VERSION): that version's; else the same product and units
at the nearest measured version (the newest when VERSION is NIL); else the
product's other units (a set not measured yet)."
  (destructuring-bind (product units version) key
    (flet ((nearest (rows)
             (first (sort (copy-list rows) #'<
                          :key (lambda (row)
                                 (let ((v (third (car row))))
                                   (if version (abs (- v version)) (- v))))))))
      (cdr (or (assoc key table :test #'equal)
               (nearest (remove-if-not (lambda (row) (and (eq product (first (car row)))
                                                          (eq units (second (car row)))))
                                       table))
               (nearest (remove-if-not (lambda (row) (eq product (first (car row))))
                                       table)))))))

(defun %extension-dictionary-owner-handle (host owner)
  "The handle of OWNER, (KIND NAME) a table record or (:TABLE KIND) a symbol
TABLE object, or NIL when the drawing has none."
  (if (eq (first owner) :table)
      (second (assoc (second owner) *symbol-tables*))
      (let ((record (cador-find-table-record host (first owner) (second owner))))
        (and record (symbol-table-record-id record)))))

(defun %cador-extension-dictionaries (host)
  "Owner handle -> extension dictionary handle, for the active drawing."
  (let ((cell (%cador-extension-dictionary-cell host))
        (drawing (cador-active-drawing host)))
    (if (and cell (eq (car cell) drawing))
        (cdr cell)
        (cdr (setf (%cador-extension-dictionary-cell host)
                   (cons drawing (make-hash-table :test #'equalp)))))))

(defun %extension-dictionary-handle (host owner-handle)
  "The handle of the extension dictionary of the object OWNER-HANDLE (a
table record or TABLE object), or NIL; the defaults are made first."
  (%ensure-root-dictionary host)
  (values (gethash owner-handle (%cador-extension-dictionaries host))))

(defun %extension-dictionary-group (host owner-handle)
  "The (102 . \"{ACAD_XDICTIONARY\") (360 . h) (102 . \"}\") pure pairs of
OWNER-HANDLE's extension dictionary, or NIL."
  (let ((xdict (%extension-dictionary-handle host owner-handle)))
    (and xdict
         (list (cons 102 "{ACAD_XDICTIONARY") (cons 360 xdict) (cons 102 "}")))))

(defun %ensure-root-dictionary (host)
  "The active drawing's root named-object dictionary, made on first need
with the vendors' default entries. Making the objects every drawing has
is no change of the drawing: DBMOD is left as it was."
  (let ((drawing (cador-active-drawing host)))
    (if (clautolisp.drawing:drawing-root-dictionary-handle drawing)
        (clautolisp.drawing:ensure-root-dictionary drawing)
        (let ((dbmod (clautolisp.drawing:drawing-dbmod drawing))
              (clautolisp.drawing:*drawing-modification-hook* nil))
          (let ((root (clautolisp.drawing:ensure-root-dictionary drawing)))
            (%populate-default-named-objects
             host drawing (clautolisp.drawing:entity-handle-id root))
            (setf (clautolisp.drawing:drawing-dbmod drawing) dbmod)
            root)))))

(defun %named-object-handle (host &rest keys)
  "The handle of the object reached from the root dictionary through KEYS
\(e.g. \"ACAD_MATERIAL\" \"Global\"), or NIL."
  (let ((drawing (cador-active-drawing host))
        (handle (clautolisp.drawing:entity-handle-id (%ensure-root-dictionary host))))
    (dolist (key keys handle)
      (setf handle (and handle
                        (clautolisp.drawing:dictionary-member-handle drawing handle key))))))

;;; Multiline styles: probes/sunset/probe-multiline-styles*.lsp, on AutoCAD 2022, BricsCAD V25 and V27.

(defun %mline-style (host name &key own)
  "(values HANDLE NAME OFFSETS) of the multiline style with the key NAME, NIL when there is none;
when OWN is true, NAME may also be the name in the style.
Its name is the key in capitals on AutoCAD, the one in the style on BricsCAD; the OFFSETS of its
lines, the highest first."
  (let* ((key (cador-string-value name))
         (drawing (cador-active-drawing host))
         (handle
           (and (stringp key)
                (or (%named-object-handle host "ACAD_MLINESTYLE" key)
                    (and own
                         (loop for (nil . member) in (clautolisp.drawing:dictionary-object-entries
                                                      drawing (%named-object-handle host "ACAD_MLINESTYLE"))
                               for style = (safe-find-entity drawing member)
                               when (and style
                                         (equalp key (cador-string-value
                                                      (cdr (assoc 2 (entity-handle-data style))))))
                                 return member)))))
         (style (and handle (safe-find-entity drawing handle))))
    (when style
      (let ((data (entity-handle-data style)))
        (values handle
                (if (eq (%current-product) :bricscad)
                    (or (cador-string-value (cdr (assoc 2 data))) key)
                    (string-upcase key))
                (sort (loop for (code . value) in data
                            when (eql code 49) collect (coerce value 'double-float))
                      #'>))))))

(defmethod host-namedobjdict ((host cador))
  (handle->ename host (clautolisp.drawing:entity-handle-id (%ensure-root-dictionary host))))

;;; The functions of dictionaries, as AutoCAD 2022 and BricsCAD V25 have them (probes/sunset/probe-dictionary-functions.lsp,
;;; -2, 2026-12-29). Each gives its result and, when that is NIL, the ERRNO of AutoCAD; BricsCAD leaves ERRNO.

(defun %dictnext-place (host dictionary)
  "What DICTNEXT gave last from DICTIONARY, a handle: (:key KEY), or (:seen KEY...); NIL at the start."
  (gethash dictionary (cador-dictnext-iterators host)))

(defun %note-dictnext-place (host dictionary key &key from-the-start)
  "The next DICTNEXT goes on after KEY."
  (setf (gethash dictionary (cador-dictnext-iterators host))
        (cond ((null key) nil)
              ((not (%bricscad-p)) (list :key key))
              (from-the-start
               (cons :seen (loop for (other) in (clautolisp.drawing:dictionary-entries-as-made
                                                 (cador-active-drawing host) dictionary)
                                 collect other until (string-equal other key))))
              (t (list* :seen key (rest (%dictnext-place host dictionary)))))))

(defun %dictnext-entry (host dictionary)
  "The (KEY . HANDLE) after the place of DICTNEXT: by key, or in the order of making on BricsCAD. Entries that were
added or removed meanwhile are minded."
  (let* ((drawing (cador-active-drawing host))
         (place (%dictnext-place host dictionary))
         (entries (if (%bricscad-p)
                      (clautolisp.drawing:dictionary-entries-as-made drawing dictionary)
                      (clautolisp.drawing:dictionary-object-entries drawing dictionary))))
    (find-if (lambda (entry)
               (and (safe-find-entity drawing (cdr entry))
                    (case (first place)
                      ((nil) t)
                      (:key (string-greaterp (car entry) (second place)))
                      (t (not (member (car entry) (rest place) :test #'string-equal))))))
             entries)))

(defmethod host-dictsearch ((host cador) dict-ename name &key next-after)
  (let* ((drawing (cador-active-drawing host))
         (dict-handle (%require-dict-handle host dict-ename 'dictsearch)))
    (when dict-handle
      (let* ((key (cador-string-value name))
             (member (and key (clautolisp.drawing:dictionary-member-handle
                               drawing dict-handle key))))
        (when member
          ;; The optional NEXT-AFTER flag primes the dictnext walk to
          ;; resume just past this entry (vendor dictsearch 3rd arg).
          (when next-after
            (%note-dictnext-place host dict-handle key :from-the-start t))
          (%dict-member-view host member))))))

(defmethod host-dictnext ((host cador) dict-ename &key rewind)
  (let ((dict-handle (%require-dict-handle host dict-ename 'dictnext)))
    (cond ((null dict-handle) (values nil 19))
          (t
           (when rewind (%note-dictnext-place host dict-handle nil))
           (let ((entry (%dictnext-entry host dict-handle)))
             (when entry
               (%note-dictnext-place host dict-handle (car entry))
               (%dict-member-view host (cdr entry))))))))

(defun %starred-key (host dictionary)
  "The key that a name beginning with * becomes in DICTIONARY: *A and a number."
  (format nil "*A~D"
          (1+ (loop with most = 0
                    for (key) in (clautolisp.drawing:dictionary-object-entries (cador-active-drawing host) dictionary)
                    when (and (> (length key) 2) (string-equal "*A" key :end2 2)
                              (every #'digit-char-p (subseq key 2)))
                      do (setf most (max most (parse-integer key :start 2)))
                    finally (return most)))))

(defun %new-dictionary-key (host dictionary key)
  "The key that KEY becomes in DICTIONARY; NIL when it may not be a key."
  (cond ((and (plusp (length key)) (char= #\* (char key 0))) (%starred-key host dictionary))
        ((%refused-record-name-p key) nil)
        (t key)))

(defmethod host-dictadd ((host cador) dict-ename name object-ename)
  (let* ((drawing (cador-active-drawing host))
         (dictionary (%require-dict-handle host dict-ename 'dictadd))
         (given (cador-string-value name))
         (handle (ename->handle object-ename 'dictadd host))
         (object (safe-find-entity drawing handle))
         (key (and dictionary given (%new-dictionary-key host dictionary given))))
    (cond ((null dictionary) (values nil 1046))
          ((null object) (values nil 1080))
          ((null key) (values nil 1033))
          ((clautolisp.drawing:dictionary-member-handle drawing dictionary key) (values nil 1023))
          ((equalp handle dictionary) (values nil 1034))
          (t
           (when (clautolisp.drawing:graphical-entity-p object)
             (funcall '%report-dictionary "DICTADD" "a graphical entity" "nil" "the entity, added")
             (unless (%bricscad-p) (return-from host-dictadd (values nil 1034))))
           (and (clautolisp.drawing:dictionary-add-entry drawing dictionary key handle) object-ename)))))

(defmethod host-dictremove ((host cador) dict-ename name)
  (let* ((drawing (cador-active-drawing host))
         (dictionary (%require-dict-handle host dict-ename 'dictremove))
         (key (cador-string-value name))
         (member (and dictionary key (clautolisp.drawing:dictionary-member-handle drawing dictionary key))))
    (cond ((null member) (values nil 19))
          (t
           (let ((keptp (and (string-equal key "ACAD_GROUP")
                             (equalp dictionary (clautolisp.drawing:drawing-root-dictionary-handle drawing)))))
             (when keptp
               (funcall '%report-dictionary "DICTREMOVE" "the entry ACAD_GROUP" "the entity name, the entry stays"
                        "the entity name, the entry removed"))
             (unless (and keptp (not (%bricscad-p)))
               (clautolisp.drawing:dictionary-remove-entry drawing dictionary key))
             (values (handle->ename host member) (and keptp 1033)))))))

(defmethod host-dictrename ((host cador) dict-ename old new)
  (let* ((drawing (cador-active-drawing host))
         (dictionary (%require-dict-handle host dict-ename 'dictrename))
         (old-key (cador-string-value old))
         (given (cador-string-value new))
         (member (and dictionary old-key (clautolisp.drawing:dictionary-member-handle drawing dictionary old-key)))
         (new-key (and member given (%new-dictionary-key host dictionary given))))
    (cond ((null dictionary) (values nil 1046))
          ((null member)
           (values nil (if (and given (clautolisp.drawing:dictionary-member-handle drawing dictionary given)) 1023 1022)))
          ;; refused on both products
          ((and (string-equal old-key "ACAD_GROUP")
                (equalp dictionary (clautolisp.drawing:drawing-root-dictionary-handle drawing)))
           (values nil 1033))
          ((null new-key) (values nil 1033))
          ((and (string-equal old-key new-key)
                (progn (funcall '%report-dictionary "DICTRENAME" "the key that the entry has, or another case of it" "nil"
                                "the new key")
                       (not (%bricscad-p))))
           (values nil 1023))
          ((clautolisp.drawing:dictionary-rename-entry drawing dictionary old-key new-key)
           (clautolisp.autolisp-runtime:make-autolisp-string given))
          (t (values nil 1023)))))

(defmethod host-dictobjname ((host cador) dict-ename name)
  (let* ((drawing (cador-active-drawing host))
         (dict-handle (%require-dict-handle host dict-ename 'dictobjname)))
    (when dict-handle
      (let* ((key (cador-string-value name))
             (member (and key (clautolisp.drawing:dictionary-member-handle
                               drawing dict-handle key))))
        (and member (safe-find-entity drawing member) (handle->ename host member))))))

(defmethod host-regapp ((host cador) name)
  (let ((app (cador-string-value name)))
    (and app
         (clautolisp.drawing:register-appid (cador-active-drawing host) app)
         (clautolisp.autolisp-runtime:make-autolisp-string app))))
