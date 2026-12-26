;;;; command-block-editor.lisp -- -BEDIT, BSAVE and BCLOSE: a block is edited alone, in the place of the drawing.
;;;; Measured 2026-12-26 in BricsCAD V25 and V27: probes/sunset/probe-block-editor.lsp; AutoCAD 2022: -autocad.lsp.
;;;;
;;;; While the block is open what the model holds is aside, in a block of no definition; the model has copies of the entities of
;;;; the block, which stays as it is until it is saved.

(in-package #:clautolisp.cador)

(defparameter +aside+ "*Bedit_Space" "What owns the entities of the model meanwhile.")

(defstruct (block-editor (:conc-name be-))
  name                                  ; of the block
  aside                                 ; the handles of what was in the model
  entries                               ; ((COPY ORIGINAL . DATA) ...), as those of a REFEDIT
  layout                                ; the layout that was current
  open-p)

(defun %model-entities (host)
  "Every entity of the model, with the vertices and the attributes."
  (loop for handle in (%block-entity-handles host "*Model_Space")
        for entity = (cador-find-entity-by-handle host handle)
        collect entity
        append (loop for part in (%entity-subentity-handles host entity)
                     for one = (cador-find-entity-by-handle host part) when one collect one)))

(defun %open-block-editor (host)
  "The BLOCK-EDITOR that is open, or NIL: also when it was undone."
  (let* ((editor (doc-session-block-editor (cador-document-session host)))
         (first (and editor (be-aside editor) (cador-find-entity-by-handle host (first (be-aside editor))))))
    (and editor (if first (equal +aside+ (entity-handle-block first)) (be-open-p editor)) editor)))

(defun %note-block-editor (host)
  "BLOCKEDITOR says whether a block is open. Also after U, UNDO and REDO."
  (let ((open (%open-block-editor host)))
    (when (doc-session-block-editor (cador-document-session host))
      (host-set-derived-sysvar host "BLOCKEDITOR" (if open 1 0)))
    open))

(defun %cmd-bedit (host tokens)
  "-BEDIT: the name of a block, a new one perhaps; ? lists them."
  (let ((name (%text-token (first tokens))))
    (cond ((%note-input-end (first tokens)) tokens)
          ((and (equal name "?") (%text-token (second tokens))) (funcall '%list-blocks host (second tokens)) (cddr tokens))
          ((or (null name) (string= "" name)) tokens)
          ((%open-block-editor host)
           (%command-notice host "-BEDIT: a block is open already; BCLOSE closes it")
           tokens)
          (t
           (let ((record (cador-find-table-record host :block-record name)))
             (cond
               ((or (char= #\* (char name 0))
                    (and record (logtest (+ 4 16 32) (or (%group (%record-table-data host record) 70) 0))))
                (%command-notice host "-BEDIT: ~A can't be edited" name))
               (t (%edit-block-alone host (if record (symbol-table-record-name record) name) record)))
             (rest tokens))))))

(defun %ensure-edited-block (host name)
  (unless (cador-find-table-record host :block-record name)
    (let ((header (list (cons 0 "BLOCK") (cons 2 name) (cons 70 0) (cons 10 (list 0.0d0 0.0d0 0.0d0)))))
      (cador-add-table-record host (make-symbol-table-record :kind :block-record :name name :data header))
      (clautolisp.drawing:add-block (cador-active-drawing host) name header))))

(defun %edit-block-alone (host name record)
  (let* ((layout (%current-layout-name host)) (aside (%model-entities host))
         (parts (and record (loop for handle in (%block-entity-handles host name) collect (cador-find-entity-by-handle host handle)))))
    ;; AutoCAD makes a new block at once, BricsCAD when it is saved
    (unless (%command-bricscad-p) (%ensure-edited-block host name))
    (%make-layout-current host "Model")
    (dolist (entity aside) (setf (entity-handle-block entity) +aside+))
    (let ((copies (loop for part in parts collect (%clone-entity-with-run host part :signal nil :block nil))))
      (funcall '%hatch-copies host (mapcar #'cons parts copies))
      (setf (doc-session-block-editor (cador-document-session host))
            (make-block-editor :name name :layout layout :open-p t :aside (mapcar #'entity-handle-id aside)
                               :entries (loop for part in parts for copy in copies
                                              collect (list* (entity-handle-id copy) (entity-handle-id part) (entity-handle-data copy))))))
    (%note-block-editor host)))

(defun %edited-parts (host editor)
  "(values KEPT NEW): the copies that are left, (COPY . the rest of its entry), and what was drawn."
  (let ((entries (be-entries editor)))
    (values (loop for (handle . rest) in entries
                  for copy = (cador-find-entity-by-handle host handle)
                  when copy collect (cons copy rest))
            (loop for handle in (%block-entity-handles host "*Model_Space")
                  unless (assoc handle entries :test #'equal) collect (cador-find-entity-by-handle host handle)))))

(defun %block-changed-p (host editor)
  (multiple-value-bind (kept new) (%edited-parts host editor)
    (or new (/= (length kept) (length (be-entries editor))) (null (cador-find-table-record host :block-record (be-name editor)))
        (loop for (copy nil . data) in kept thereis (not (equalp data (entity-handle-data copy)))))))

(defun %save-edited-block (host editor)
  (let ((name (be-name editor)))
    (%ensure-edited-block host name)
    (multiple-value-bind (kept new) (%edited-parts host editor)
      (setf (be-entries editor) (%save-in-block host name (be-entries editor) kept new '())))))

(defun %leave-block-editor (host editor)
  (dolist (entity (%model-entities host)) (setf (entity-handle-deleted-p entity) t))
  (dolist (handle (be-aside editor))
    (let ((entity (cador-find-entity-by-handle host handle)))
      (when entity (setf (entity-handle-block entity) nil))))
  (setf (be-open-p editor) nil)
  (%make-layout-current host (be-layout editor))
  ;; the editor stays known: U may bring it back
  (%note-block-editor host))

(defun %call-outside-block-editor (host drawing function)
  "Call FUNCTION, which writes DRAWING, while what was in the model is there again."
  (let ((editor (and (eq drawing (cador-active-drawing host)) (%open-block-editor host))))
    (if (null editor)
        (funcall function)
        (let ((shown (%model-entities host))
              (aside (loop for handle in (be-aside editor) for entity = (cador-find-entity-by-handle host handle) when entity collect entity)))
          (dolist (entity aside) (setf (entity-handle-block entity) nil))
          (dolist (entity shown) (setf (entity-handle-deleted-p entity) t))
          (unwind-protect (funcall function)
            (dolist (entity shown) (setf (entity-handle-deleted-p entity) nil))
            (dolist (entity aside) (setf (entity-handle-block entity) +aside+)))))))

(defun %cmd-bsave (host tokens)
  "BSAVE: the block is as what is edited now."
  (let ((editor (%open-block-editor host)))
    (if editor
        (%save-edited-block host editor)
        (%command-notice host "BSAVE: no block is open; -BEDIT opens one"))
    tokens))

(defun %cmd-bclose (host tokens)
  "BCLOSE: Save the changes, the default, or Discard them. AutoCAD asks when there are any."
  (let ((editor (%open-block-editor host)))
    (unless editor
      (%command-notice host "BCLOSE: no block is open; -BEDIT opens one")
      (return-from %cmd-bclose tokens))
    (if (or (%command-bricscad-p) (%block-changed-p host editor))
        (with-answers (tokens)
          (let ((way (answer (lambda (token) (cond ((%command-option-p token "s" "save") :save)
                                                   ((%command-option-p token "d" "discard") :discard))))))
            (unless (%input-ended-early-p)
              (unless (eq :discard way) (%save-edited-block host editor))
              (%leave-block-editor host editor))))
        (%leave-block-editor host editor)))
  tokens)

(define-cador-command "-BEDIT" '%cmd-bedit)
(define-cador-command "BSAVE" '%cmd-bsave)
(define-cador-command "BCLOSE" '%cmd-bclose)
