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

(defun surface-edge-rows (args facts)
  (when (fifth args)
    (let* ((picks (subseq args 1 5))
           (edges (mapcar (lambda (item) (mesh-row item facts :mesh-edges)) picks)))
      (if (every #'identity edges) edges
          (let ((profiles (mapcar (lambda (item) (mesh-row item facts :profile-vertices)) picks)))
            (when (every #'identity profiles)
              (loop for profile in profiles
                    collect (list (first profile) (second profile) (car (last profile))))))))))

(defun swapped-surface-axes-p (edges facts)
  (let ((m (getf facts :surftab1)) (n (getf facts :surftab2))
        (required (getf facts :surface-m-edges)))
    (and m n (plusp m) (plusp n) (/= m n)
         (not (member (first (first edges)) required :test #'string-equal))
         (some (lambda (edge)
                 (and (member (first edge) required :test #'string-equal)
                      (intersection (rest (first edges)) (rest edge) :test #'equal)))
               (rest edges)))))

(defun check-surface-command (analysis target name args values facts issue)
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
    ((equal name "EDGESURF")
     (let ((edges (surface-edge-rows args facts)))
       (when (and edges (mesh-cycle-p edges) (swapped-surface-axes-p edges facts))
         (funcall issue "ALV-CMD-449" (second args)
                  "The first curve sets M and exchanges the required mesh densities. Select the intended M edge or its opposite first"
                  :warning))
       (when (and edges (not (mesh-cycle-p edges)))
         (funcall issue "ALV-CMD-448" (first args)
                  "The four edge curves do not form one closed loop. Check endpoint connectivity before EDGESURF"
                  :warning))))
    ((and (equal name "REVSURF") (edge-input-p (second args)) (edge-input-p (third args)))
     (let ((start (command-number (fourth values)))
           (sweep (command-number (fifth values)))
           (end (getf facts :revolution-end-degrees)))
       (when (and start sweep end (not (zerop (mod start 360)))
                  (= sweep (/ (first end) (second end))))
         (funcall issue "ALV-CMD-450" (fifth args)
                  (format nil "REVSURF takes an included sweep from ~A degrees. Subtract the start from the intended end and choose the required direction" start)
                  :warning))))
    ((and (eq target :bricscad-v25) (equal name "RULESURF"))
     (dolist (pick (list (second args) (third args)))
       (when (and pick (or (selected-entity-p pick facts :closed-entities)
                           (selected-entity-p pick facts :spatial-entities)
                           (noncoplanar-axes-p (profile-segments pick facts))))
         (funcall issue "ALV-CMD-451" pick
                  "RULESURF requires open 2D boundary entities on BricsCAD V25. Select a supported open curve"
                  :warning))))
    ;; End of surface checks.
    ))
