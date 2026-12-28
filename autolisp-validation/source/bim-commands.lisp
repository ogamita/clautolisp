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
    ((and (equal name "BIMAPPLYPROFILE")
          (not (some (lambda (arg)
                       (reference-choice analysis name arg
                                         '(("DETACH CURRENT PROFILE" "_DE" "_DETACH")
                                           ("CONVERT SOLIDS TO LINE" "_L" "_LINE"))))
                     (rest args))))
     (dolist (item (bim-selection (rest args)))
       (let ((range (assoc (name-of item) (getf facts :path-z-ranges) :test #'string-equal)))
         (when (and range (not (every #'zerop (rest range))))
           (funcall issue "ALV-CMD-142" item
                    "The profile path leaves the current UCS XY plane. Align the UCS or transform the path"
                    :warning)))))
    ;; End of BIM checks.
    ))
