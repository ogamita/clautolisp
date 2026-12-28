(in-package #:clautolisp.alv)

(defparameter *editor-only-commands*
  '("BATTORDER" "BPARAMETER" "BTESTBLOCK" "BACTION" "BACTIONTOOL"
    "BCPARAMETER" "BCYCLEORDER" "BTABLE" "BCONSTRUCTION"))

(defun block-editor-facts (facts mode)
  (list* :blockeditor mode
         (loop for key in '(:instance-geometry :construction-items
                               :bactionbarmode :parameter-action :parameter-use :bedit-result :bclose-result)
               when (getf facts key) append (list key (getf facts key)))))

(defun movement-parameter-p (inputs)
  (and (member (string-literal (first inputs))
               '("_POINT" "_LINEAR" "_POLAR" "_XY" "_ROTATION" "_FLIP") :test #'equalp)
       (protocol-point-p (second inputs))
       (or (equalp "_POINT" (string-literal (first inputs))) (protocol-point-p (third inputs)))))

(defun check-pending-action (facts issue)
  (let ((token (getf facts :pending-parameter)))
    (when token
      (funcall issue "ALV-CMD-106" token
               "This parameter has no action to move geometry. Associate an action and test the block" :warning))))

(defun check-construction-items (facts issue)
  (dolist (item (getf facts :construction-items))
    (funcall issue "ALV-CMD-108" item
             "Construction geometry is hidden in inserted blocks. Revert this object to normal geometry" :warning)))

(defun construction-inputs (inputs facts)
  (let ((mode (string-literal (first inputs)))
        (items (getf facts :construction-items))
        (selection (named-selection (rest inputs))))
    (cond ((member mode '("_SHOW" "_HIDE" "_SHOWALL" "_HIDEALL") :test #'equalp) items)
          ((and selection (member mode '("_C" "_CONVERT" "_R" "_REVERT") :test #'equalp))
           (dolist (item selection items)
             (when (selected-entity-p item facts :instance-geometry)
               (if (member mode '("_C" "_CONVERT") :test #'equalp)
                   (pushnew item items :key #'name-of :test #'equal)
                   (setf items (remove (name-of item) items :key #'name-of :test #'equal)))))))))

(defun check-block-command (target name args facts state issue)
  (let ((editor (getf facts :blockeditor)))
    (when (target-matches-p target :autocad)
      (when (and (eql editor 1)
                 (or (equal name "BSAVE")
                     (and (equal name "BCLOSE") (equal "success" (getf facts :bclose-result))
                          (member (string-literal (second args)) '("_S" "_SAVE") :test #'equalp))))
        (check-construction-items facts issue)
        (check-pending-action facts issue))
      (cond
        ((member name '("BEDIT" "BCLOSE") :test #'equal)
         (let* ((open (equal name "BEDIT"))
                (outcome (getf facts (if open :bedit-result :bclose-result))))
           (when outcome
             (setf (effect-state-facts state)
                   (block-editor-facts (if (equal outcome "success")
                                           (list* :construction-items nil facts)
                                           facts)
                                       (if (equal outcome "success") (if open 1 0) editor))))))
        ((member name '("BACTIONSET" "BASSOCIATE" "BLOOKUPTABLE") :test #'equal)
         (when (and (eql editor 1) (eql 1 (getf facts :bactionbarmode)))
           (funcall issue "ALV-CMD-107" (first args)
                    (format nil "BACTIONBARMODE 1 disables ~A. Use legacy action objects for this operation" name)
                    :warning))
         (setf (effect-state-facts state) (block-editor-facts facts editor)))
        ((member name *editor-only-commands* :test #'equal)
         (when (eql editor 0)
           (funcall issue "ALV-CMD-105" (first args)
                    (format nil "~A requires the Block Editor. Open the block with BEDIT first" name) :warning))
         (setf (effect-state-facts state) (block-editor-facts facts editor))
         (when (eql editor 1)
           (when (equal name "BCONSTRUCTION")
             (setf (effect-state-facts state)
                   (list* :construction-items (construction-inputs (rest args) facts)
                          (effect-state-facts state))))
           (cond ((equal name "BTESTBLOCK") (check-pending-action facts issue))
                 ((and (equal name "BPARAMETER") (movement-parameter-p (rest args))
                       (equal "none" (getf facts :parameter-action))
                       (equal "movement" (getf facts :parameter-use)))
                  (setf (effect-state-facts state)
                        (list* :pending-parameter (first args) (effect-state-facts state)))))))))))
