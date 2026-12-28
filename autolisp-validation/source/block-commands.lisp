(in-package #:clautolisp.alv)

(defparameter *editor-only-commands*
  '("BATTORDER" "BPARAMETER" "BTESTBLOCK" "BACTION" "BACTIONTOOL"
    "BCPARAMETER" "BCYCLEORDER" "BTABLE" "BCONSTRUCTION"))

(defun block-editor-facts (facts mode)
  (list* :blockeditor mode
         (loop for key in '(:bedit-result :bclose-result)
               when (getf facts key) append (list key (getf facts key)))))

(defun check-block-command (target name args facts state issue)
  (let ((editor (getf facts :blockeditor)))
    (when (target-matches-p target :autocad)
      (cond
        ((member name '("BEDIT" "BCLOSE") :test #'equal)
         (let* ((open (equal name "BEDIT"))
                (outcome (getf facts (if open :bedit-result :bclose-result))))
           (when outcome
             (setf (effect-state-facts state)
                   (block-editor-facts facts (if (equal outcome "success") (if open 1 0) editor))))))
        ((member name *editor-only-commands* :test #'equal)
         (when (eql editor 0)
           (funcall issue "ALV-CMD-105" (first args)
                    (format nil "~A requires the Block Editor. Open the block with BEDIT first" name) :warning))
         (setf (effect-state-facts state) (block-editor-facts facts editor)))))))
