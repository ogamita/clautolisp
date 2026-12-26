(in-package #:clautolisp.cador)

;;;; Block editor -- BEDIT / -BEDIT / BCLOSE / BSAVE and REFEDIT / REFCLOSE.
;;;;
;;;; Redefine-and-propagate core (first landing for deferred-cadgui-block-editor).
;;;;
;;;; In cador an INSERT renders the CURRENT members of the block it names -- it
;;;; resolves the block by name at draw time, exactly as a dimension renders its
;;;; anonymous *D block. So redefining a block's members automatically propagates
;;;; to every reference: "propagate" is free, the work is the redefinition.
;;;;
;;;; BEDIT <name> opens a block for editing: subsequent draw commands append to
;;;; that block (via the same open-block-definition owner-redirection the entmake
;;;; BLOCK run uses), not to model space. BCLOSE commits (Save, the default) or
;;;; reverts (Discard, to the members the block had when BEDIT opened). BSAVE marks
;;;; a save point without leaving the editor. REFEDIT picks a reference and edits
;;;; its block; REFCLOSE is its BCLOSE.
;;;;
;;;; Attribute-definition authoring works already: ATTDEF (-> %cmd-attdef) draws
;;;; through the same %command-entity / open-block-definition seam, so an ATTDEF
;;;; entered during BEDIT lands in the open block, and a later INSERT of that block
;;;; materialises one ATTRIB per non-constant attribute (ATTREQ on) -- see the
;;;; command-bedit-attdef-* test.
;;;;
;;;; REFSET [Add|Remove] gives REFEDIT its working-set bookkeeping: the working set
;;;; is the edited block's current members (an INSERT draws exactly that set), so Add
;;;; moves a model-space object into the set (its owner becomes the block) and Remove
;;;; moves a set member back to model space -- a block-ownership flip, the same seam
;;;; RENAME and the entmake BLOCK run use.
;;;;
;;;; Deferred (see the issue): the GUI block-editor space and its authoring tiles,
;;;; editing EXISTING members in place during the session (the headless session
;;;; appends and can erase; a full move/stretch of a member needs the pick loop),
;;;; parameter / action authoring, and nested REFEDIT.

(defun %block-member-entities (host name)
  "The live (non-deleted) member entities of block NAME in HOST's active drawing."
  (remove-if #'entity-handle-deleted-p
             (clautolisp.drawing:block-entities (cador-active-drawing host) name)))

(defun %block-member-snapshot (host name)
  "A snapshot of block NAME's current members as DXF data lists, with the owner
(330), handle (5) and ename (-1) groups stripped so they can be re-added fresh."
  (mapcar (lambda (e)
            (remove-if (lambda (pair)
                         (and (consp pair) (member (car pair) '(330 5 -1))))
                       (clautolisp.drawing:entity-handle-data e)))
          (%block-member-entities host name)))

(defun %ensure-block-record (host name)
  "Return block NAME's table record, creating an empty block definition when it
does not exist."
  (or (cador-find-table-record host :block-record name)
      (let ((header (list (cons 0 "BLOCK") (cons 2 name) (cons 70 0)
                          (cons 10 (list 0.0d0 0.0d0 0.0d0)))))
        (cador-add-table-record host (make-symbol-table-record
                                      :kind :block-record :name name :data header))
        (clautolisp.drawing:add-block (cador-active-drawing host) name header)
        (cador-find-table-record host :block-record name))))

(defun %begin-block-edit (host name)
  "Open block NAME for editing: snapshot its members (for Discard) and redirect
command draws into it. Creates an empty block when NAME is new. Returns NAME, or
NIL when already editing a block (nested BEDIT is not supported here)."
  (unless (cador-block-edit-session host)
    (let ((record (%ensure-block-record host name)))
      (setf (cador-block-edit-session host) (list name (%block-member-snapshot host name)))
      (setf (cador-open-block-definition host)
            (list name (symbol-table-record-data record) record
                  (%block-entity-handle host record)))
      name)))

(defun %end-block-edit (host save-p)
  "Close the block edit session. Save (the default) keeps the members drawn during
the session -- references already reflect them. Discard erases the current members
and restores the snapshot taken at BEDIT. Returns the block name, or NIL when no
session is open."
  (let ((session (cador-block-edit-session host)))
    (when session
      (let ((name (first session))
            (snapshot (second session)))
        (setf (cador-open-block-definition host) nil)
        (unless save-p
          (dolist (e (%block-member-entities host name))
            (%erase-entity-and-run host e))
          (dolist (data snapshot)
            (clautolisp.drawing:add-entity (cador-active-drawing host) data :block name)))
        (setf (cador-block-edit-session host) nil)
        name))))

(defun %save-block-edit (host)
  "BSAVE: mark a save point without leaving the editor -- the current members
become the state a later Discard reverts to. Returns the block name or NIL."
  (let ((session (cador-block-edit-session host)))
    (when session
      (let ((name (first session)))
        (setf (second session) (%block-member-snapshot host name))
        name))))

(defun %cmd-bedit (host tokens)
  "BEDIT / -BEDIT blockname: open the block for editing (see the file header)."
  (let ((name (%plain-string-token (first tokens))))
    (when (and name (plusp (length name)))
      (pop tokens)
      (%begin-block-edit host name)))
  tokens)

(defun %cmd-bclose (host tokens)
  "BCLOSE [Save|Discard]: close the block editor. Save is the default."
  (let ((opt (first tokens))
        (save-p t))
    (cond ((%command-option-p opt "d" "discard") (pop tokens) (setf save-p nil))
          ((%command-option-p opt "s" "save") (pop tokens)))
    (%end-block-edit host save-p))
  tokens)

(defun %cmd-bsave (host tokens)
  "BSAVE: save the block being edited without closing the editor."
  (%save-block-edit host)
  tokens)

(defun %cmd-refedit (host tokens)
  "REFEDIT: pick a block reference (INSERT) and edit its block definition in place."
  (multiple-value-bind (entity pick rest) (%take-pick host tokens)
    (declare (ignore pick))
    (setf tokens rest)
    (when (and entity (eq (entity-handle-kind entity) :insert))
      (let ((name (%entity-group-value entity 2)))
        (when (and (stringp name) (plusp (length name)))
          (%begin-block-edit host name)))))
  tokens)

(defun %cmd-refclose (host tokens)
  "REFCLOSE [Save|Discard]: close the in-place reference edit. Save is the default."
  (%cmd-bclose host tokens))

(defun %refset-apply (host name entity add-p)
  "Move ENTITY between model space and the working set (block NAME). ADD-P true: a
model-space object joins the set (its owner becomes NAME). ADD-P false: a set member
leaves the set, back to model space (its owner becomes NIL). Honours only an entity on
the expected side; returns the entity moved, or NIL."
  (when (and entity (not (entity-handle-deleted-p entity)))
    (let ((owner (entity-handle-block entity)))
      (cond
        ((and add-p (null owner))
         (setf (entity-handle-block entity) name)
         (note-drawing-modified (cador-active-drawing host))
         entity)
        ((and (not add-p) owner (string-equal owner name))
         (setf (entity-handle-block entity) nil)
         (note-drawing-modified (cador-active-drawing host))
         entity)
        (t nil)))))

(defun %cmd-refset (host tokens)
  "REFSET [Add|Remove] <object>: REFEDIT's working-set bookkeeping. The working set is
the edited block's current members, so a later INSERT of the block draws exactly that
set. Add (the default) moves a model-space object INTO the set -- it becomes part of
every reference; Remove moves one of the set's members back OUT to model space.
Requires an active BEDIT / REFEDIT session (otherwise a no-op). BCLOSE/REFCLOSE Save
keeps the moved state; Discard abandons the whole session's edits (an Add-ed object is
dropped rather than returned to model space -- the edit is abandoned)."
  (let ((session (cador-block-edit-session host)))
    (when session
      (let ((name (first session))
            (opt (first tokens))
            (add-p t))
        (cond ((%command-option-p opt "r" "remove") (pop tokens) (setf add-p nil))
              ((%command-option-p opt "a" "add")    (pop tokens)))
        (multiple-value-bind (entity pick rest) (%take-pick host tokens)
          (declare (ignore pick))
          (setf tokens rest)
          (%refset-apply host name entity add-p)))))
  tokens)

(define-cador-command '("BEDIT" "-BEDIT") '%cmd-bedit)
(define-cador-command "BCLOSE" '%cmd-bclose)
(define-cador-command "BSAVE" '%cmd-bsave)
(define-cador-command "REFEDIT" '%cmd-refedit)
(define-cador-command "REFCLOSE" '%cmd-refclose)
(define-cador-command "REFSET" '%cmd-refset)
