(in-package #:clautolisp.cador)

;;;; The layouts of the drawing.
;;;;
;;;; Built against probes/sunset/probe-layouts.lsp and -2.lsp (AutoCAD 2022, BricsCAD V25, V26 and V27,
;;;; 2026-12-24). A layout is an object LAYOUT of the dictionary ACAD_LAYOUT: its key is its name, as its
;;;; group 1 after the marker AcDbLayout; there too 71 is the place of its tab and the last 330 its block:
;;;; *Model_Space, *Paper_Space, *Paper_Space0 ... The block of the current paper layout, or of the last
;;;; one in model space, is always *Paper_Space: when another becomes current, the two blocks change names.
;;;;
;;;; BricsCAD here is V27: V25 (French) and V26 (macOS) did next to nothing for -LAYOUT.

(defun %report-layout-divergence (operator given autocad bricscad)
  (clautolisp.autolisp-runtime:report-vendor-divergence "layout" operator given autocad bricscad))

(defstruct (layout (:constructor %layout (name entity block order)))
  name                    ; "Model", "Layout1"
  entity                  ; the object LAYOUT; NIL in a drawing without any
  block                   ; the name of its block
  order)                  ; the place of its tab, 0 for Model

(defun %paper-block-name-p (name)
  "Whether NAME is that of the block of a paper layout."
  (and (stringp name) (<= 12 (length name)) (string-equal "*Paper_Space" name :end2 12)))

(defun %layout-groups (entity)
  "The groups of the object LAYOUT from its marker AcDbLayout on: before are the plot settings."
  (member-if (lambda (pair) (and (consp pair) (eql 100 (car pair)) (equal "AcDbLayout" (cdr pair))))
             (entity-handle-data entity)))

(defun %put-layout-group (entity code value)
  (let ((pair (assoc code (rest (%layout-groups entity)))))
    (when pair (setf (cdr pair) value))))

(defun %layout-of-entity (host name entity)
  (let* ((groups (rest (%layout-groups entity)))
         (id (cdr (assoc 330 groups)))
         (record (and id (%find-table-record-by-id host (princ-to-string id)))))
    (%layout name entity (and record (symbol-table-record-name record)) (or (cdr (assoc 71 groups)) 0))))

(defun %layouts (host)
  "The layouts of the drawing, that of the model space too, in the order in which they were made."
  (let* ((dictionary (%named-object-handle host "ACAD_LAYOUT"))
         (layouts (and dictionary
                       (loop for (name . handle) in (%dictionary-entries host dictionary)
                             for entity = (safe-find-entity (cador-active-drawing host) handle)
                             when (and entity (%layout-groups entity))
                               collect (%layout-of-entity host name entity)))))
    (if (some (lambda (layout) (%paper-block-name-p (layout-block layout))) layouts)
        (sort layouts #'< :key (lambda (layout)
                                 (or (parse-integer (princ-to-string (entity-handle-id (layout-entity layout)))
                                                    :radix 16 :junk-allowed t)
                                     0)))
        ;; a file without layouts
        (list (%layout "Model" nil "*Model_Space" 0) (%layout "Layout1" nil "*Paper_Space" 1)))))

(defun %paper-layouts (host &optional by-tab)
  "The layouts but Model, in the order of their tabs when BY-TAB."
  (let ((layouts (remove "Model" (%layouts host) :key #'layout-name :test #'string-equal)))
    (if by-tab (stable-sort layouts #'< :key #'layout-order) layouts)))

(defun %find-layout (host name)
  (find name (%layouts host) :key #'layout-name :test #'string-equal))

(defun %layout-of-block (host block-name)
  (find block-name (%layouts host) :key #'layout-block :test #'equalp))

(defun %layout-name (host block-name)
  "The name of the layout the block BLOCK-NAME belongs to, or NIL."
  (cond ((null block-name) "Model")
        ((string-equal block-name "*Model_Space") "Model")
        ((%paper-block-name-p block-name)
         (let ((layout (%layout-of-block host block-name))) (and layout (layout-name layout))))))

(defun %last-paper-layout (host)
  "The paper layout that is current, or was the last to be."
  (or (%layout-of-block host "*Paper_Space") (first (%paper-layouts host t))))

(defun %current-layout-name (host)
  "CTAB."
  (if (eql 1 (cador-tilemode host)) "Model" (layout-name (%last-paper-layout host))))

(defun %entity-layout-name (entity)
  "The name of the layout ENTITY is in; NIL for one in a block."
  (let ((block (entity-handle-block entity)))
    (if (%paper-block-name-p block)
        (let ((host (ignore-errors (clautolisp.autolisp-runtime:current-evaluation-host))))
          (or (and (typep host 'cador) (%layout-name host block)) "Layout1"))
        (and (or (null block) (string-equal block "*Model_Space")) "Model"))))

(defmethod clautolisp.autolisp-host:host-layout-names ((host cador))
  "The paper layouts of the drawing, in the order in which they were made."
  (mapcar #'layout-name (%paper-layouts host)))

;;; --- The current one ---------------------------------------------------------------------

(defun %exchange-keys (table a b)
  (multiple-value-bind (value-a a-p) (gethash a table)
    (multiple-value-bind (value-b b-p) (gethash b table)
      (if b-p (setf (gethash a table) value-b) (remhash a table))
      (if a-p (setf (gethash b table) value-a) (remhash b table)))))

(defun %exchange-block-names (host a b)
  "The blocks A and B get the name of each other; what they hold, their handles and their objects follow."
  (let* ((drawing (cador-active-drawing host))
         (records (cador-table host :block-record))
         (ids (cador-live-collection-ids host))
         (handles (%cador-block-entity-handles host)))
    (flet ((other (name) (cond ((equalp name a) b) ((equalp name b) a) (t name))))
      (clautolisp.drawing:map-entities
       (lambda (entity) (setf (entity-handle-block entity) (other (entity-handle-block entity))))
       drawing)
      (%exchange-keys records a b)
      (%exchange-keys (drawing-blocks drawing) a b)
      (%exchange-keys handles a b)
      (%exchange-keys handles (list :endblk a) (list :endblk b))
      (dolist (name (list a b))
        (let ((record (gethash name records)) (header (gethash name (drawing-blocks drawing))))
          (when record
            (setf (symbol-table-record-name record) name)
            (%set-table-record-group host :block-record name 2 name))
          (when (listp header)
            (setf (gethash name (drawing-blocks drawing))
                  (loop for pair in header
                        collect (if (and (consp pair) (member (car pair) '(2 3)))
                                    (cons (car pair) (other (cdr pair)))
                                    pair))))))
      (%exchange-keys ids (concatenate 'string "BLOCK:" (string-upcase a))
                      (concatenate 'string "BLOCK:" (string-upcase b)))
      (dolist (name (list a b))
        (let* ((id (gethash (concatenate 'string "BLOCK:" (string-upcase name)) ids))
               (object (and id (cador-find-com-object host id))))
          (when object
            (setf (cador-com-object-collection-kind object) (cons :block-entities name)
                  (gethash "Name" (cador-com-object-properties object)) (%al-string name))))))))

(defun %put-layout-first (host layout)
  "The block of the paper layout LAYOUT becomes *Paper_Space."
  (let ((block (layout-block layout)))
    (when (and block (not (string-equal block "*Paper_Space")))
      (%exchange-block-names host block "*Paper_Space")
      (setf (layout-block layout) "*Paper_Space"))))

(defun %make-layout-current (host name)
  "Go to the layout NAME, and return it; NIL when there is none."
  (let ((layout (%find-layout host name)))
    (when layout
      (let ((model-p (string-equal "Model" (layout-name layout))))
        (funcall '%restore-maximized-viewport host)
        (unless model-p (%put-layout-first host layout))
        (cador-set-sysvar host "TILEMODE" (if model-p 1 0))
        (cador-set-sysvar host "CTAB" (layout-name layout))
        (unless model-p (funcall '%show-layout host)))
      layout)))

(defun %current-space-block (host)
  "The block of what the commands draw now: NIL for the model space."
  (if (funcall '%in-model-space-p host) nil "*Paper_Space"))

(defun %new-entity-block (host data operator)
  "The space of the entity of the groups DATA that OPERATOR makes without an owner; NIL for the model's."
  (let* ((run (cador-open-complex-handle host))
         (family (clautolisp.drawing:find-entity-family (%data-type-string data)))
         (header (and run family (clautolisp.drawing:entity-family-subentity-p family)
                      (cador-find-entity-by-handle host run))))
    (cond ((%object-data-p data) nil)
          (header (entity-handle-block header))
          ((member operator '(entmake entmakex))
           (let* ((name (%com-string (%data-group-value data 410)))
                  (layout (and name (%find-layout host name)))
                  (paper (%data-group-value data 67)))
             (cond ((and layout (%paper-block-name-p (layout-block layout))) (layout-block layout))
                   ((eql 1 paper) "*Paper_Space")
                   ((or layout (eql 0 paper)) nil)
                   (t (%current-space-block host)))))
          ((or (eq operator 'command) (symbol-value '*command-run*)) (%current-space-block host)))))

(defun %without-space-groups (data)
  "DATA without 67 and 410, which ENTGET takes from the block of the entity."
  (remove-if (lambda (pair)
               (and (consp pair) (or (group-code-equal-p (car pair) 67) (group-code-equal-p (car pair) 410))))
             data))

(defun %in-active-space-p (host entity)
  "Whether ENTITY is in the layout that is current, or in the model when a viewport shows it."
  (let ((block (entity-handle-block entity)))
    (if (funcall '%in-model-space-p host)
        (not (%ss-paper-space-entity-p entity))
        (or (equalp block "*Paper_Space")
            (and (null block) (%ss-paper-space-entity-p entity) t)))))

;;; --- Making, copying, renaming and deleting them ------------------------------------------

(defun %new-layout-body (host name order)
  "The groups of a new LAYOUT: those of the second one of a new drawing, never shown yet."
  (let* ((forms (fourth (assoc "ACAD_LAYOUT" (%measured-set (%default-objects-key host)
                                                            *measured-default-objects*)
                               :test #'string-equal)))
         (body (remove-if #'%default-ref-p
                          (copy-tree (third (or (assoc (if (string-equal name "Model") name "Layout2") forms
                                                       :test #'string-equal)
                                                (first forms))))))
         (own (member-if (lambda (pair) (equal pair '(100 . "AcDbLayout"))) body)))
    (append (ldiff body own)
            (loop for pair in own
                  collect (case (car pair) (1 (cons 1 name)) (71 (cons 71 order)) (t pair))))))

(defun %add-layout-object (host name body block-name)
  "File the LAYOUT of the groups BODY, that of the block BLOCK-NAME, in ACAD_LAYOUT."
  (let* ((drawing (cador-active-drawing host))
         (dictionary (or (%named-object-handle host "ACAD_LAYOUT")
                         (progn (%add-dictionary-object host (%named-object-handle host) "ACAD_LAYOUT"
                                                        (%dictionary-dxf))
                                (%named-object-handle host "ACAD_LAYOUT"))))
         (entity (clautolisp.drawing:add-entity drawing (list (cons 0 "LAYOUT")) :object-p t)))
    (clautolisp.drawing:dictionary-remove-entry drawing dictionary name)
    ;; filed first: that takes away every 330
    (clautolisp.drawing:dictionary-add-entry drawing dictionary name (entity-handle-id entity))
    (setf (entity-handle-data entity)
          (append (entity-handle-data entity) body
                  (list (cons 330 (symbol-table-record-id
                                   (cador-find-table-record host :block-record block-name))))))
    entity))

(defun %ensure-layout-objects (host)
  "Give a drawing from a file without layouts those of its spaces."
  (unless (layout-entity (first (%layouts host)))
    (%add-layout-object host "Model" (%new-layout-body host "Model" 0) "*Model_Space")
    (%add-layout-object host "Layout1" (%new-layout-body host "Layout1" 1) "*Paper_Space")))

(defun %add-paper-block (host)
  "A new block *Paper_Space<n>: the numbers of those that are gone are not used again."
  (let* ((drawing (cador-active-drawing host))
         (made (loop for handle in (clautolisp.drawing:drawing-creation-order drawing)
                     ;; the erased ones too
                     for entity = (gethash handle (cador-entities host))
                     count (and entity (equalp "LAYOUT" (%data-type-string (entity-handle-data entity))))))
         (used (loop for layout in (%paper-layouts host)
                     for block = (or (layout-block layout) "")
                     maximize (or (parse-integer block :start (min 12 (length block)) :junk-allowed t) -1)))
         ;; Model and the first one have no number, and the numbers start at 0
         ;; the blocks that are no layout count too
         (blocks (loop for name being the hash-keys of (cador-table host :block-record)
                       count (not (clautolisp.drawing:layout-block-name-p name))))
         (name (format nil "*Paper_Space~D" (max (+ made -2 blocks) (1+ (or used -1)) 0))))
    (cador-add-table-record host (make-symbol-table-record
                                  :kind :block-record :name name
                                  :data (list (cons 0 "BLOCK_RECORD") (cons 2 name) (cons 70 0))))
    name))

(defun %refused-layout-name-p (name)
  (or (null name) (%refused-record-name-p name) (find #\* name)))

(defun %put-layout-order (layout order)
  (setf (layout-order layout) order)
  (when (layout-entity layout) (%put-layout-group (layout-entity layout) 71 order)))

(defun %put-layout-at (host layout place)
  "Put the tab of the paper layout LAYOUT at PLACE, 1 for the first; the others make room."
  (let ((others (remove (layout-name layout) (%paper-layouts host t) :key #'layout-name :test #'string-equal)))
    (loop for other in (append (subseq others 0 (min (1- place) (length others)))
                               (list layout)
                               (nthcdr (1- place) others))
          for order from 1
          do (%put-layout-order other order))))

(defun %free-layout-name (host)
  (loop for n from 1
        for name = (format nil "Layout~D" n)
        unless (%find-layout host name) return name))

(defun %make-layout (host name &key in-command)
  "Make the paper layout NAME. BricsCAD's command puts it first, the rest puts it last."
  (%ensure-layout-objects host)
  (when in-command
    (%report-layout-divergence "COMMAND" "the option New of -LAYOUT" "the tab of the new layout is the last one"
                               "it is the first one"))
  (let* ((count (length (%paper-layouts host)))
         (block (%add-paper-block host)))
    (%add-layout-object host name (%new-layout-body host name (1+ count)) block)
    (let ((layout (%find-layout host name)))
      (when (and in-command (%command-bricscad-p)) (%put-layout-at host layout 1))
      layout)))

(defun %copy-layout (host source name)
  "Make the paper layout NAME a copy of the layout SOURCE, with what is in it."
  (let* ((entity (layout-entity source))
         (place (if (string-equal "*Paper_Space" (layout-block source))
                    (layout-order source)
                    (1+ (layout-order source))))
         (copy (%make-layout host name))
         (own (%layout-groups entity)))
    (%report-layout-divergence "COMMAND" "the option Copy of -LAYOUT"
                               "the tab of the copy is next to that of the original" "it is the last one")
    ;; the settings of the original, with the name, the place and the block of the copy
    (let ((data (entity-handle-data (layout-entity copy))) (body (entity-handle-data entity)))
      (setf (entity-handle-data (layout-entity copy))
            (append (ldiff data (member '(100 . "AcDbPlotSettings") data :test #'equal))
                    (copy-tree (ldiff (member '(100 . "AcDbPlotSettings") body :test #'equal) own))
                    (loop for pair in own
                          for kept = (and (member (car pair) '(1 71 330))
                                          (assoc (car pair) (rest (%layout-groups (layout-entity copy)))))
                          collect (if kept (cons (car kept) (cdr kept)) (copy-tree pair))))))
    (unless (%command-bricscad-p) (%put-layout-at host copy place))
    (let ((copies (loop for handle in (%block-entity-handles host (layout-block source))
                        for entity = (cador-find-entity-by-handle host handle)
                        collect (cons entity (%clone-entity-with-run host entity :signal nil :block (layout-block copy))))))
      (funcall '%clip-copies host copies)
      (funcall '%hatch-copies host copies))
    (unless (%command-bricscad-p) (funcall '%never-shown host (layout-block copy)))
    copy))

(defun %rename-layout (host layout name)
  "Give the paper layout LAYOUT the NAME, which no other has."
  (%ensure-layout-objects host)
  (let* ((drawing (cador-active-drawing host))
         (dictionary (%named-object-handle host "ACAD_LAYOUT"))
         (entity (layout-entity (%find-layout host (layout-name layout))))
         (handle (entity-handle-id entity)))
    (if (string-equal name (layout-name layout))
        ;; the same but for the case
        (let ((key (find-if (lambda (pair) (and (consp pair) (eql 3 (car pair)) (equal (cdr pair) (layout-name layout))))
                            (entity-handle-data (safe-find-entity drawing dictionary)))))
          (when key (setf (cdr key) name)))
        (clautolisp.drawing:dictionary-rename-entry drawing dictionary (layout-name layout) name))
    (%put-layout-group entity 1 name)
    ;; what a file says of its entities
    (clautolisp.drawing:map-entities
     (lambda (member)
       (let ((pair (and (equalp (entity-handle-block member) (layout-block layout))
                        (assoc 410 (entity-handle-data member)))))
         (when pair (setf (cdr pair) name))))
     drawing)
    (when (string-equal (layout-name layout) (%getvar-string host "CTAB" ""))
      (cador-set-sysvar host "CTAB" name))
    (let* ((id (gethash (concatenate 'string "LAYOUT:" (princ-to-string handle)) (cador-live-collection-ids host)))
           (object (and id (cador-find-com-object host id))))
      (when object (setf (gethash "Name" (cador-com-object-properties object)) (%al-string name))))
    (setf (layout-name layout) name)
    layout))

(defun %layout-after (host layout)
  "The layout that is current once LAYOUT, which was, is deleted."
  (let* ((layouts (%paper-layouts host t))
         (others (remove (layout-name layout) layouts :key #'layout-name :test #'string-equal)))
    (%report-layout-divergence nil "the deletion of the current layout"
                               "the next tab becomes current" "the last one becomes current")
    (if (%command-bricscad-p)
        (first (last others))
        (or (find-if (lambda (other) (< (layout-order layout) (layout-order other))) others)
            (first (last others))))))

(defun %delete-layout (host layout)
  "Delete the paper layout LAYOUT and what is in it. BricsCAD keeps the last one, AutoCAD makes a new one."
  (%ensure-layout-objects host)
  (setf layout (%find-layout host (layout-name layout)))
  (let ((last-p (null (rest (%paper-layouts host)))))
    (when last-p
      (%report-layout-divergence nil "the deletion of the only paper layout" "a new Layout1 takes its place"
                                 "it stays")
      (if (%command-bricscad-p)
          (return-from %delete-layout nil)
          ;; its name may be Layout1 too
          (%make-layout host "*new*")))
    (when (string-equal "*Paper_Space" (layout-block layout))
      (%put-layout-first host (%layout-after host layout))
      (setf layout (%find-layout host (layout-name layout))))
    (let ((block (layout-block layout)))
      (dolist (handle (%block-entity-handles host block))
        (%entity-delete host (cador-find-entity-by-handle host handle)))
      (let* ((ids (cador-live-collection-ids host))
             (keys (list (concatenate 'string "BLOCK:" (string-upcase block))
                         (concatenate 'string "LAYOUT:"
                                      (princ-to-string (entity-handle-id (layout-entity layout)))))))
        (dolist (key keys)
          (let ((object (and (gethash key ids) (cador-find-com-object host (gethash key ids)))))
            (when object (setf (cador-com-object-released-p object) t))
            (remhash key ids))))
      (%erase-dictionary-object host (entity-handle-id (layout-entity layout)))
      (remhash block (cador-table host :block-record))
      (remhash block (drawing-blocks (cador-active-drawing host))))
    (when last-p (%rename-layout host (%find-layout host "*new*") "Layout1"))
    (loop for other in (cons (%find-layout host "Model") (%paper-layouts host t))
          for order from 0
          when other do (%put-layout-order other order))
    (when (eql 0 (cador-tilemode host)) (cador-set-sysvar host "CTAB" (%current-layout-name host)))
    t))

;;; --- ActiveX -----------------------------------------------------------------------------

(defun %layout-object (host name)
  "The AutoCAD.Layout object of the layout NAME."
  (let* ((layout (%find-layout host name))
         (object (%live-com-object
                  host (concatenate 'string "LAYOUT:"
                                    (if (layout-entity layout)
                                        (princ-to-string (entity-handle-id (layout-entity layout)))
                                        (string-upcase name)))
                  (lambda ()
                    (let* ((object (make-cador-com-object :progid "AutoCAD.Layout"))
                           (properties (cador-com-object-properties object)))
                      (setf (gethash "ObjectName" properties) (%al-string "AcDbLayout")
                            (gethash "ModelType" properties)
                            (%vlax-boolean (string-equal "Model" (layout-name layout))))
                      object)))))
    ;; UNDO may have given it another name
    (setf (gethash "Name" (cador-com-object-properties object)) (%al-string (layout-name layout)))
    object))

(defun %layouts-in-collection (host)
  "The names of the layouts as the collection Layouts gives them."
  (let ((model-last (append (mapcar #'layout-name (%paper-layouts host)) (list "Model")))
        (by-name (sort (mapcar #'layout-name (%layouts host)) #'string-lessp)))
    (unless (equal model-last by-name)
      (clautolisp.autolisp-runtime:report-vendor-divergence
       "result-order" "VLA-GET-LAYOUTS" "nothing" "the layouts in the order of their names"
       "in the order in which they were made, then Model"))
    (if (eq :autocad (%current-product)) by-name model-last)))

(defun %layouts-add (host object args)
  "Layouts.Add(Name)."
  (declare (ignore object))
  (let* ((name (%require-com-string-argument args "Add"))
         (present (%find-layout host name)))
    (when (%refused-layout-name-p name)
      (%automation-error "Automation Error. Invalid layout name: ~S" name))
    (when present
      (%report-layout-divergence "Add" "the name of a layout there is" "an error" "that layout")
      (unless (%command-bricscad-p) (%automation-error "Automation Error. Duplicate key: ~A" name)))
    (com-object->vla (%layout-object host (layout-name (or present (%make-layout host name)))))))

(defun %layout-delete-method (host object args)
  "Layout.Delete()."
  (declare (ignore args))
  (let ((name (%table-object-name object)))
    (when (string-equal name "Model")
      (%automation-error "Automation Error. The layout of the model space cannot be deleted."))
    (%delete-layout host (%find-layout host name))
    nil))

(defun %rename-layout-object (host object new-name)
  "Layout.Name, before the property is stored."
  (let* ((old (%table-object-name object)) (new (%com-string new-name)) (other (and new (%find-layout host new))))
    (cond ((string-equal old "Model")
           (%automation-error "Automation Error. The layout of the model space cannot be renamed."))
          ((%refused-layout-name-p new)
           (%automation-error "Automation Error. Invalid layout name: ~S" new))
          ((and other (not (string-equal old new)))
           (%automation-error "Automation Error. The layout ~A exists already." new))
          (t (%rename-layout host (%find-layout host old) new)))))

(defun %put-tab-order (host name place)
  "Layout.TabOrder: AutoCAD wants a place there is and moves the other tabs, BricsCAD stores the number."
  (let* ((layout (%find-layout host name)) (count (length (%paper-layouts host)))
         (possible (and (string-not-equal name "Model") (<= 1 place count))))
    (%report-layout-divergence "TabOrder" "a new place for a tab"
                               "the other tabs move, a place there is not is an error"
                               "the number is stored as given")
    (cond ((%command-bricscad-p) (%ensure-layout-objects host)
           (%put-layout-order (%find-layout host name) place))
          (possible (%put-layout-at host layout place))
          (t (%automation-error "Automation Error. Invalid value of the property TabOrder: ~D" place)))))

;;; --- LAYOUT and -LAYOUT --------------------------------------------------------------------

(defun %cmd-layout (host tokens)
  "LAYOUT / -LAYOUT: New, Copy, Rename, Set, Delete, Template and SAveas (layout-files.lisp). RETURN for a name is the current paper layout, or the
last one; a name that is taken, unknown or not valid ends the command."
  (let ((option (pop tokens))
        (default (layout-name (%last-paper-layout host))))
    (labels ((text (default)
               (let ((token (pop tokens)))
                 (if (equal token "") default (and (%text-token token) (%answer-text token)))))
             (there ()
               (let* ((name (text default)) (layout (and name (%find-layout host name))))
                 (when (and name (null layout)) (%note-refused-input "~A, no layout" name))
                 layout))
             (paper ()
               (let ((layout (there)))
                 (if (and layout (string-equal "Model" (layout-name layout)))
                     (%note-refused-input "Model, for a paper layout")
                     layout)))
             (new-name (default &optional old)
               (let* ((name (text default)) (other (and name (%find-layout host name))))
                 (cond ((null name) nil)
                       ((or (%refused-layout-name-p name)
                            (and other (not (and old (string-equal old name)))))
                        (%note-refused-input "~A, for the name of a new layout" name)
                        nil)
                       (t name)))))
      (cond
        ((or (null option) (%note-input-end option)) nil)
        ((%command-option-p option "n" "new")
         (let ((name (new-name (%free-layout-name host)))) (when name (%make-layout host name :in-command t))))
        ((%command-option-p option "c" "copy")
         (let* ((source (progn (%ensure-layout-objects host) (paper)))
                (name (and source (new-name (loop for n from 2
                                                  for name = (format nil "~A (~D)" (layout-name source) n)
                                                  unless (%find-layout host name) return name)))))
           (when name (%copy-layout host source name))))
        ((%command-option-p option "r" "rename")
         (let* ((layout (paper)) (name (and layout (new-name nil (layout-name layout)))))
           (when (and name (string-equal name (layout-name layout)))
             (%report-layout-divergence "COMMAND" "the same name in other letters for a layout" "taken"
                                        "ignored")
             (when (%command-bricscad-p) (setf name nil)))
           (when name (%rename-layout host layout name))))
        ((%command-option-p option "t" "template") (setf tokens (funcall '%layout-template host tokens)))
        ((%command-option-p option "sa" "saveas")
         (let ((layout (paper))) (when layout (setf tokens (funcall '%layout-saveas host layout tokens)))))
        ((%command-option-p option "d" "delete")
         (let ((layout (paper))) (when layout (%delete-layout host layout))))
        ((or (equal option "") (%command-option-p option "s" "set"))
         (let ((layout (there))) (when layout (%make-layout-current host (layout-name layout))))))
      tokens)))
