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
