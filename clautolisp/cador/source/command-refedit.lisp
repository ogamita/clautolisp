;;;; command-refedit.lisp -- -REFEDIT, REFSET and REFCLOSE: a block is edited where an insert shows it.
;;;;
;;;; Measured 2026-12-26 in BricsCAD V25 and V27 (probes/sunset/probe-refedit.lsp) and in the core console of AutoCAD 2022
;;;; (the same cases, refedit-1.scr): the three do the same.
;;;;
;;;; While the block is open the insert is on a layer of its own, "0-RefEdit0" for one on the layer 0, what is edited is hidden
;;;; in the block (60 . 1), and copies of it are in the drawing: the working set, with all that is drawn from then on.

(in-package #:clautolisp.cador)

(defstruct (refedit (:conc-name re-))
  "A block that is open."
  name                                  ; of the block
  insert                                ; the handle of the insert, the outermost one
  layer temporary                       ; its layer, and the one it is on meanwhile
  motions                               ; from the block to the drawing, the innermost first
  copies                                ; ((COPY ORIGINAL . DATA) ...): handles, and what the copy was
  before                                ; the handles in the drawing before
  added removed)                        ; the handles that REFSET added and removed

(defun %open-refedit (host)
  "The REFEDIT that is open, or NIL: also when it was undone."
  (let* ((open (doc-session-refedit (cador-document-session host))) (insert (and open (cador-find-entity-by-handle host (re-insert open)))))
    (when (and insert (string-equal (re-temporary open) (%group (entity-handle-data insert) 8 "0")))
      open)))

(defun %note-refedit (host)
  "REFEDITNAME says what is open. Also after U, UNDO and REDO."
  (let ((open (%open-refedit host)))
    (when (doc-session-refedit (cador-document-session host))
      (host-set-derived-sysvar host "REFEDITNAME" (if open (re-name open) "")))
    open))

(defun %hide-in-block (entity hidden)
  (setf (entity-handle-data entity)
        (if hidden (%put-group (entity-handle-data entity) 60 1) (%drop-groups (entity-handle-data entity) 60))))

(defun %refedit-layer (host insert)
  "The name of a new layer for INSERT, made as its own."
  (let* ((layer (%group (entity-handle-data insert) 8 "0"))
         (name (loop for n from 0 for name = (format nil "~A-RefEdit~D" layer n)
                     unless (cador-find-table-record host :layer name) return name))
         (record (cador-find-table-record host :layer layer)))
    (%ensure-layer host name)
    (when record
      (let ((new (cador-find-table-record host :layer name)))
        (dolist (code '(6 62 420 370))
          (let ((value (%group (symbol-table-record-data record) code)))
            (when value
              (setf (symbol-table-record-data new) (%put-group (symbol-table-record-data new) code value)))))))
    name))

(defun %insert-on-layer (host insert layer hide)
  "INSERT, and the end of its attributes, on LAYER; its attributes hidden when HIDE."
  (%entity-set-group insert 8 layer)
  (dolist (handle (%entity-subentity-handles host insert))
    (let ((part (cador-find-entity-by-handle host handle)))
      (when part
        (if (eq :attrib (entity-handle-kind part)) (%hide-in-block part hide) (%entity-set-group part 8 layer)))))
  (%note-entity-modified insert))

(defun %open-block (host path parts)
  "Edit PARTS, entities of the block of the last insert of PATH, which goes from the outermost one in."
  (let* ((insert (first path)) (space (entity-handle-block insert)) (last (first (last path)))
         (motions (loop for one in (reverse path) collect (%insert-motion host (entity-handle-data one))))
         (before (%block-entity-handles host (or space "*Model_Space")))
         (layer (%group (entity-handle-data insert) 8 "0"))
         (copies (loop for part in parts
                       for copy = (%clone-entity-with-run host part :signal nil :block space)
                       do (dolist (motion motions) (%move-entity host copy motion))
                       collect copy)))
    (funcall '%hatch-copies host (mapcar #'cons parts copies))
    (dolist (part parts)
      ;; AutoCAD leaves the attribute definitions of the block in sight
      (unless (and (eq :attdef (entity-handle-kind part)) (not (%command-bricscad-p)))
        (%hide-in-block part t)))
    (let ((temporary (%refedit-layer host insert)))
      (%insert-on-layer host insert temporary t)
      (dolist (copy copies) (%signal-entity-appended copy))
      (setf (doc-session-refedit (cador-document-session host))
            (make-refedit :name (%group (entity-handle-data last) 2) :insert (entity-handle-id insert)
                          :layer layer :temporary temporary :motions motions :before before
                          :copies (loop for part in parts for copy in copies
                                        collect (list* (entity-handle-id copy) (entity-handle-id part)
                                                       (entity-handle-data copy)))))
      (%note-refedit host))))

(defun %picked-path (host token)
  "The inserts, from the outermost in, that TOKEN, a pick of -REFEDIT, goes through, and the part it hits."
  (multiple-value-bind (entity point) (%take-pick-as-given host (list token))
    (when (and entity (eq :insert (entity-handle-kind entity)))
      (if point
          (multiple-value-bind (distance part containers) (%nested-part host entity point)
            (declare (ignore distance))
            (values (or (reverse containers) (list entity)) part))
          (list entity)))))

(defun %cmd-refedit (host tokens)
  "-REFEDIT: a point on a reference, how deep (Next, Ok), All its objects or Nested, picks of some, and whether its attribute
definitions show."
  (when (%open-refedit host)
    (%command-notice host "-REFEDIT: a reference is open already; REFCLOSE closes it")
    (return-from %cmd-refedit tokens))
  (let* ((path (%picked-path host (first tokens))) (depth 1))
    (cond ((null tokens) (return-from %cmd-refedit nil))
          ((null path)
           (%command-notice host "-REFEDIT: this is not a reference")
           (return-from %cmd-refedit (rest tokens))))
    (pop tokens)
    (with-answers (tokens)
      (flet ((next-p () (answer (lambda (token) (cond ((%command-option-p token "n" "next") :next)
                                                      ((%command-option-p token "o" "ok") :ok))))))
        (loop for way = (next-p)
              do (when (%input-ended-early-p) (return-from %cmd-refedit tokens))
                 (if (and (not (eq :ok way)) (< depth (length path))) (incf depth) (return))))
      (let* ((path (subseq path 0 depth)) (insert (first (last path))) (name (%group (entity-handle-data insert) 2))
             (record (cador-find-table-record host :block-record name)) (some '()) (nested nil))
        (when (or (null record) (logtest (+ 4 16 32) (or (%group (%record-table-data host record) 70) 0))
                  (notevery (lambda (one) (nth-value 1 (%insert-motion host (entity-handle-data one)))) path))
          (%command-notice host "-REFEDIT: ~A is not a block that is scaled alike in every direction" name)
          (return-from %cmd-refedit tokens))
        (setf nested (eq :nested (answer (lambda (token) (cond ((%command-option-p token "n" "nested") :nested)
                                                              ((%command-option-p token "a" "all") :all))))))
        (when nested
          (loop
            (let ((token (first tokens)))
              (when (or (null tokens) (%note-input-end token)) (return-from %cmd-refedit tokens))
              (pop tokens)
              (when (equal token "") (return))
              (multiple-value-bind (hit part) (%picked-path host token)
                ;; an insert of the block counts when the pick goes on in it
                (let ((one (cond ((or (null hit) (not (eq (first hit) (first path)))) nil)
                                 ((< depth (length hit)) (nth depth hit))
                                 ((= depth (length hit)) part))))
                  (when (and one (entity-handle-block one) (string-equal name (entity-handle-block one)))
                    (pushnew one some)))))))
        (let ((definitions (answer (lambda (token) (cond ((%command-option-p token "y" "yes") :yes)
                                                         ((%command-option-p token "n" "no") :no))))))
          (when (%input-ended-early-p) (return-from %cmd-refedit tokens))
          (let ((parts (loop for handle in (%block-entity-handles host name)
                             for part = (cador-find-entity-by-handle host handle)
                             when (and part (or (not nested) (member part some))
                                       (or (eq :yes definitions) (not (eq :attdef (entity-handle-kind part)))))
                               collect part)))
            (%open-block host path parts))))))
  tokens)

;;; --- The working set, and the end --------------------------------------

(defun %working-set (host open)
  "(values KEPT NEW): the entities of the working set that were copied, as (COPY . the rest of its entry), and the others."
  (let* ((space (let ((insert (cador-find-entity-by-handle host (re-insert open)))) (entity-handle-block insert)))
         (removed (re-removed open)) (new '()))
    (dolist (handle (%block-entity-handles host (or space "*Model_Space")))
      (unless (or (assoc handle (re-copies open) :test #'equal) (member handle removed :test #'equal)
                  (and (member handle (re-before open) :test #'equal) (not (member handle (re-added open) :test #'equal))))
        (push (cador-find-entity-by-handle host handle) new)))
    (values (loop for (handle . rest) in (re-copies open)
                  for copy = (cador-find-entity-by-handle host handle)
                  when (and copy (not (member handle removed :test #'equal))) collect (cons copy rest))
            (nreverse new))))

(defun %cmd-refset (host tokens)
  "REFSET: Add or Remove, and the objects that go to the working set or leave it."
  (let ((open (%open-refedit host)))
    (unless open
      (%command-notice host "REFSET: no reference is open; -REFEDIT opens one")
      (return-from %cmd-refset tokens))
    (with-answers (tokens)
      (let ((way (answer (lambda (token) (cond ((%command-option-p token "a" "add") :add)
                                               ((%command-option-p token "r" "remove") :remove))))))
        (when (%input-ended-early-p) (return-from %cmd-refset tokens))
        (multiple-value-bind (entities rest) (%command-selection host tokens)
          (dolist (entity entities)
            (let ((handle (entity-handle-id entity)))
              (unless (equal handle (re-insert open))
                (if (eq :remove way)
                    (progn (pushnew handle (re-removed open) :test #'equal)
                           (setf (re-added open) (remove handle (re-added open) :test #'equal)))
                    (progn (setf (re-removed open) (remove handle (re-removed open) :test #'equal))
                           (pushnew handle (re-added open) :test #'equal))))))
          (setf tokens rest)))))
  tokens)

(defun %save-block (host open)
  (let ((back (loop for motion in (reverse (re-motions open))
                    for inverse = (%inverse-motion motion)
                    do (setf (motion-scale inverse) (/ 1.0d0 (motion-scale motion))
                             (motion-mirrored inverse) (motion-mirrored motion))
                    collect inverse)))
    (multiple-value-bind (kept new) (%working-set host open)
      (%save-in-block host (re-name open) (re-copies open) kept new back)
      (dolist (entity new) (%erase-entity-and-run host entity)))))

(defun %save-in-block (host name entries kept new back)
  "Put what is KEPT of ENTRIES, ((COPY ORIGINAL . DATA) ...), and the entities NEW in the block NAME, after the motions BACK: what
was changed takes the place of what it was made from, what is new comes last. Returns the entries of the block as it is now."
  (let ((now '()))
      (flet ((in-block (entity)
               (let ((one (%clone-entity-with-run host entity :signal nil :block name)))
                 (dolist (motion back) (%move-entity host one motion))
                 one)))
        (loop for (nil original) in entries
              for part = (cador-find-entity-by-handle host original)
              unless (or (null part) (find original kept :key #'second :test #'equal))
                do (%erase-entity-and-run host part))
        (loop for (copy original . data) in kept
              for part = (cador-find-entity-by-handle host original)
              do (push (list* (entity-handle-id copy) original (entity-handle-data copy)) now)
              unless (or (null part)
                         (and (equalp data (entity-handle-data copy)) (null (%entity-subentity-handles host copy))))
                do (let ((one (in-block copy)))
                     (cond ((%entity-subentity-handles host copy)
                            (%erase-entity-and-run host part)
                            (setf (second (first now)) (entity-handle-id one)))
                           (t (let ((owner (assoc 330 (entity-handle-data part))))
                                (setf (entity-handle-data part)
                                      (loop for pair in (entity-handle-data one)
                                            collect (cond ((not (consp pair)) pair)
                                                          ((eql 5 (car pair)) (cons 5 original))
                                                          ((and owner (eql 330 (car pair))) owner)
                                                          (t pair)))))
                              (setf (entity-handle-deleted-p one) t)))))
        (let ((copies (mapcar #'in-block new)))
          (funcall '%hatch-copies host (mapcar #'cons new copies))
          (append (nreverse now)
                  (loop for entity in new for one in copies
                        collect (list* (entity-handle-id entity) (entity-handle-id one) (entity-handle-data entity))))))))

(defun %close-block (host open save)
  (when save (%save-block host open))
  (let ((insert (cador-find-entity-by-handle host (re-insert open))))
    (loop for (copy original) in (re-copies open)
          for part = (cador-find-entity-by-handle host original)
          for one = (cador-find-entity-by-handle host copy)
          do (when part (%hide-in-block part nil))
             (when (and one (not (and save (member copy (re-removed open) :test #'equal))))
               (%erase-entity-and-run host one)))
    ;; without Save what was drawn goes too
    (unless save (dolist (entity (nth-value 1 (%working-set host open)))
                   (unless (member (entity-handle-id entity) (re-added open) :test #'equal)
                     (%erase-entity-and-run host entity))))
    (%insert-on-layer host insert (re-layer open) nil)
    (remhash (re-temporary open) (cador-table host :layer))
    ;; what was open stays known: U may bring it back
    (%note-refedit host)))

(defun %cmd-refclose (host tokens)
  "REFCLOSE: Save the changes, the default, or Discard them."
  (let ((open (%open-refedit host)))
    (unless open
      (%command-notice host "REFCLOSE: no reference is open; -REFEDIT opens one")
      (return-from %cmd-refclose tokens))
    (with-answers (tokens)
      (let ((way (answer (lambda (token) (cond ((%command-option-p token "s" "save") :save)
                                               ((%command-option-p token "d" "discard") :discard))))))
        (unless (%input-ended-early-p) (%close-block host open (not (eq :discard way)))))))
  tokens)

(define-cador-command "-REFEDIT" '%cmd-refedit)
(define-cador-command "REFSET" '%cmd-refset)
(define-cador-command "REFCLOSE" '%cmd-refclose)
