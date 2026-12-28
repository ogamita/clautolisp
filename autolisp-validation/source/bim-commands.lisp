(in-package #:clautolisp.alv)

(defun bim-selection (inputs)
  (let ((end (position "" inputs :key #'string-literal :test #'equal)))
    (when end (named-selection (subseq inputs 0 (1+ end))))))

(defun check-bim-command (analysis name args facts state issue)
  (declare (ignorable analysis state))
  (cond
    ((equal name "BIMADDECCENTRICITY")
     (dolist (item (bim-selection (rest args)))
       (when (selected-entity-p item facts :nonstructural-solids)
         (funcall issue "ALV-CMD-141" item
                  "BIMADDECCENTRICITY requires a structural element. Check the solid classification" :warning))))
    ;; End of BIM checks.
    ))
