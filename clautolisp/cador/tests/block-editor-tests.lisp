(in-package #:clautolisp.cador.tests)

;;;; block-editor-tests.lisp -- -BEDIT / BSAVE / BCLOSE and -REFEDIT / REFSET /
;;;; REFCLOSE: editing a block alone, and a reference in place. These validate
;;;; the redefine-and-propagate path of master's command-block-editor.lisp and
;;;; command-refedit.lisp (deferred-cadgui-block-editor; the epic's own tests did
;;;; not survive the 2.7.0 "master base + port cadgui" merge, so these are new,
;;;; written against master's implementation).

(in-suite cador-suite)

(defun %be-block-kinds (mock name)
  "The entity kinds of the block NAME, in the drawing of MOCK."
  (loop for handle in (clautolisp.cador::%block-entity-handles mock name)
        for entity = (clautolisp.cador::cador-find-entity-by-handle mock handle)
        when entity collect (clautolisp.cador::entity-handle-kind entity)))

(defun %be-block-first-line (mock name)
  "The first LINE member entity of block NAME, or NIL."
  (loop for handle in (clautolisp.cador::%block-entity-handles mock name)
        for entity = (clautolisp.cador::cador-find-entity-by-handle mock handle)
        when (and entity (eq (clautolisp.cador::entity-handle-kind entity) :line))
          return entity))

(defun %be-first-model-ename (mock)
  "The ename of the first *Model_Space entity of MOCK (a member copy, while a
block is open for editing)."
  (clautolisp.cador::handle->ename
   mock (first (clautolisp.cador::%block-entity-handles mock "*Model_Space"))))

(test bedit-redefines-a-block-and-references-reflect-it
  ;; -BEDIT opens a block (a new one here), command draws append to it, BCLOSE
  ;; Save commits -- and because an INSERT renders the block's current members by
  ;; name, an existing reference reflects the redefinition with no explicit
  ;; propagation.
  (let ((mock (make-cador)))
    (%if-command mock "_.-BEDIT" "B")
    (%if-command mock "_.LINE" "0,0" "1,1" "")
    (%if-command mock "_.BCLOSE" "_S")
    (is (= 1 (count :line (%be-block-kinds mock "B"))))
    ;; insert it, then edit it again to add a second line
    (%if-command mock "_.-INSERT" "B" "5,5" "1" "1" "0" "")
    (%if-command mock "_.-BEDIT" "B")
    (%if-command mock "_.LINE" "2,2" "3,3" "")
    (%if-command mock "_.BCLOSE" "_S")
    ;; the block definition the insert renders now holds both lines
    (is (= 2 (count :line (%be-block-kinds mock "B"))))))

(test bclose-discard-reverts-the-block
  ;; BCLOSE Discard throws away the edits made since the block was opened.
  (let ((mock (make-cador)))
    (%if-command mock "_.-BEDIT" "B")
    (%if-command mock "_.LINE" "0,0" "1,1" "")
    (%if-command mock "_.BCLOSE" "_S")
    (is (= 1 (count :line (%be-block-kinds mock "B"))))
    (%if-command mock "_.-BEDIT" "B")
    (%if-command mock "_.LINE" "2,2" "3,3" "")
    (%if-command mock "_.BCLOSE" "_D")
    ;; the second line was discarded: the block is as it was
    (is (= 1 (count :line (%be-block-kinds mock "B"))))))

(test refedit-edits-the-picked-reference-block
  ;; -REFEDIT picks an INSERT and edits its block in place; what is drawn joins
  ;; the working set, and REFCLOSE Save puts it back into the block.
  (let ((mock (make-cador)))
    (%if-command mock "_.-BEDIT" "B")
    (%if-command mock "_.LINE" "0,0" "1,1" "")
    (%if-command mock "_.BCLOSE" "_S")
    (%if-command mock "_.-INSERT" "B" "5,5" "1" "1" "0" "")
    (let* ((handle (first (last (clautolisp.cador::%block-entity-handles mock "*Model_Space"))))
           (ename (clautolisp.cador::handle->ename mock handle)))
      ;; pick the insert by ename; Ok (depth 1), All objects, no attribute defs
      (%if-command mock "_.-REFEDIT" ename "_O" "_A" "_N")
      (is (string= "B" (sysvar-cell-value (cador-sysvar mock "REFEDITNAME"))))
      ;; draw into the working set and save it back into the block
      (%if-command mock "_.LINE" "2,2" "3,3" "")
      (%if-command mock "_.REFCLOSE" "_S")
      (is (= 2 (count :line (%be-block-kinds mock "B")))))))

(test bsave-commits-a-save-point-without-closing-the-block
  ;; BSAVE commits the current edits into the block but leaves it open, so a
  ;; later BCLOSE Discard reverts only to the BSAVE point, not to before the edit.
  (let ((mock (make-cador)))
    (%if-command mock "_.-BEDIT" "B")
    (%if-command mock "_.LINE" "0,0" "1,1" "")
    (%if-command mock "_.BSAVE")
    ;; the save point is in the block, and the editor is still open
    (is (= 1 (count :line (%be-block-kinds mock "B"))))
    (is (clautolisp.cador::%open-block-editor mock))
    ;; draw more, then discard: the block keeps only what BSAVE committed
    (%if-command mock "_.LINE" "2,2" "3,3" "")
    (%if-command mock "_.BCLOSE" "_D")
    (is (= 1 (count :line (%be-block-kinds mock "B"))))
    (is (not (clautolisp.cador::%open-block-editor mock)))))

(test bedit-move-of-an-existing-member-is-saved-into-the-block
  ;; Editing an EXISTING member in place: during a BEDIT session the block's
  ;; members are ordinary model-space copies (the pre-edit model is pushed aside),
  ;; so MOVE transforms one with no special-casing, and BCLOSE Save writes the
  ;; moved member back into the block definition.
  (let ((mock (make-cador)))
    (%if-command mock "_.-BEDIT" "B")
    (%if-command mock "_.LINE" "0,0" "1,1" "")
    (%if-command mock "_.BCLOSE" "_S")
    ;; reopen; the line is now a model-space copy -- move it by (10,0)
    (%if-command mock "_.-BEDIT" "B")
    (%if-command mock "_.MOVE" (%be-first-model-ename mock) "" "0,0" "10,0")
    (%if-command mock "_.BCLOSE" "_S")
    (let ((line (%be-block-first-line mock "B")))
      (is (not (null line)))
      (is (%ct-near '(10 0 0) (clautolisp.cador::%entity-group-value line 10)))
      (is (%ct-near '(11 1 0) (clautolisp.cador::%entity-group-value line 11))))))

(test bedit-stretch-of-an-existing-member-is-saved-into-the-block
  ;; STRETCH of an open block's existing member: a crossing window over one end
  ;; moves that vertex, and BCLOSE Save commits the stretched member.
  (let ((mock (make-cador)))
    (%if-command mock "_.-BEDIT" "B")
    (%if-command mock "_.LINE" "0,0" "4,0" "")
    (%if-command mock "_.BCLOSE" "_S")
    (%if-command mock "_.-BEDIT" "B")
    ;; crossing window around the (4,0) end only; stretch it to (6,1)
    (%if-command mock "_.STRETCH" "_C" "3,-1" "5,1" "" "4,0" "6,1")
    (%if-command mock "_.BCLOSE" "_S")
    (let ((line (%be-block-first-line mock "B")))
      (is (not (null line)))
      (is (%ct-near '(0 0 0) (clautolisp.cador::%entity-group-value line 10)))
      (is (%ct-near '(6 1 0) (clautolisp.cador::%entity-group-value line 11))))))

(test bedit-erase-of-an-existing-member-removes-it-from-the-block
  ;; ERASE of an open block's existing member drops it; BCLOSE Save keeps only the
  ;; surviving members.
  (let ((mock (make-cador)))
    (%if-command mock "_.-BEDIT" "B")
    (%if-command mock "_.LINE" "0,0" "1,1" "")
    (%if-command mock "_.LINE" "2,2" "3,3" "")
    (%if-command mock "_.BCLOSE" "_S")
    (is (= 2 (count :line (%be-block-kinds mock "B"))))
    (%if-command mock "_.-BEDIT" "B")
    (%if-command mock "_.ERASE" (%be-first-model-ename mock) "")
    (%if-command mock "_.BCLOSE" "_S")
    (is (= 1 (count :line (%be-block-kinds mock "B"))))))

(test refset-remove-keeps-an-object-out-of-the-saved-block
  ;; REFSET Remove takes a drawn object out of the working set, so REFCLOSE Save
  ;; does not put it into the block.
  (let ((mock (make-cador)))
    (%if-command mock "_.-BEDIT" "B")
    (%if-command mock "_.LINE" "0,0" "1,1" "")
    (%if-command mock "_.BCLOSE" "_S")
    (%if-command mock "_.-INSERT" "B" "5,5" "1" "1" "0" "")
    (let* ((ins (first (last (clautolisp.cador::%block-entity-handles mock "*Model_Space"))))
           (ename (clautolisp.cador::handle->ename mock ins)))
      (%if-command mock "_.-REFEDIT" ename "_O" "_A" "_N")
      ;; a new line joins the working set, then is removed from it
      (%if-command mock "_.LINE" "2,2" "3,3" "")
      (let* ((drawn (first (last (clautolisp.cador::%block-entity-handles mock "*Model_Space"))))
             (dename (clautolisp.cador::handle->ename mock drawn)))
        (%if-command mock "_.REFSET" "_R" dename ""))
      (%if-command mock "_.REFCLOSE" "_S"))
    ;; the removed line never reached the block: just the original remains
    (is (= 1 (count :line (%be-block-kinds mock "B"))))))
