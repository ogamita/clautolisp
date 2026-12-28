(in-package #:clautolisp.alv)

(defun plane-object-picks (analysis args)
  (when (reference-choice analysis "PLANESURF" (second args) '(("OBJECT" "_O" "_OBJECT")))
    (named-selection (cddr args))))

(defun invalid-plane-boundary-p (pick picks facts)
  (let ((segments (profile-segments pick facts)))
    (or (noncoplanar-axes-p segments)
        (and (null (rest picks))
             (or (selected-entity-p pick facts :open-entities)
                 (and segments (not (selected-entity-p pick facts :closed-entities))
                      (not (equal (subseq (first segments) 0 3)
                                  (nthcdr 3 (car (last segments)))))))))))

(defun check-surface-retention (analysis name args facts issue)
  (let ((picks (if (equal name "PLANESURF")
                   (plane-object-picks analysis args)
                   (multiple-value-bind (selection tail) (mesh-selection (rest args))
                     (and tail selection)))))
    (dolist (pick picks)
      (let ((setting (second (mesh-row pick facts :delobj-deletions))))
        (when (and setting (eql setting (getf facts :delobj))
                   (selected-entity-p pick facts :retained-entities))
          (funcall issue "ALV-CMD-447" pick
                   (format nil "DELOBJ ~D removes this required source. Preserve it or migrate dependent references" setting)
                   :warning))))))

(defun check-surface-command (analysis target name args facts issue)
  (when (and (target-matches-p target :autocad)
             (member name '("PLANESURF" "THICKEN") :test #'equal))
    (check-surface-retention analysis name args facts issue))
  (cond
    ((and (target-matches-p target :autocad) (equal name "PLANESURF"))
     (let ((picks (plane-object-picks analysis args)))
       (dolist (pick picks)
         (when (invalid-plane-boundary-p pick picks facts)
           (funcall issue "ALV-CMD-446" pick
                    "PLANESURF Object requires a closed planar boundary. Close the contour and check coplanarity"
                    :warning)))))
    ;; End of surface checks.
    ))
