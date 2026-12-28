(in-package #:clautolisp.alv)

(defun bim-selection (inputs)
  (let ((end (position "" inputs :key #'string-literal :test #'equal)))
    (when end (named-selection (subseq inputs 0 (1+ end))))))

(defun spatial-action (analysis inputs)
  (let* ((selection (bim-selection inputs))
         (token (if selection (nth (1+ (length selection)) inputs) (first inputs))))
    (values (reference-choice analysis "BIMATTACHSPATIALLOCATION" token
                              '(("AUTO ATTACH LOCATIONS" "_A" "_AUTO" "_AUTO ATTACH LOCATIONS")
                                ("UNATTACH CURRENT LOCATION" "_U" "_UNATTACH" "_UNATTACH CURRENT LOCATION")
                                ("SELECT SPACE" "_S" "_SELECT" "_SELECT SPACE")))
            token selection)))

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
    ((equal name "BIMATTACHSPATIALLOCATION")
     (multiple-value-bind (choice token selection) (spatial-action analysis (rest args))
       (declare (ignorable selection))
       (when (equal choice "AUTO ATTACH LOCATIONS")
         (let ((allowed (getf facts :project-locations :unknown)))
           (unless (eq allowed :unknown)
             (dolist (location (getf facts :created-locations))
               (unless (member location allowed :test #'equal)
                 (funcall issue "ALV-CMD-143" token
                          (format nil "Auto attach creates ~A outside the project structure. Select an approved space"
                                  location) :warning))))))))
    ;; End of BIM checks.
    ))
