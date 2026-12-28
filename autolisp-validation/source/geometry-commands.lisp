(in-package #:clautolisp.alv)

(defun cv-removal-point (analysis args axis)
  (let* ((choice (reference-choice analysis "CVREMOVE" (third args)
                                   '(("DIRECTION" "_D" "_DIRECTION") ("POINT" "_P" "_POINT")
                                     ("REMOVE KNOTS" "_REMOVEKNOTS" "_REMOVE KNOTS")
                                     ("REMOVE EDIT POINT" "_REMOVEEDITPOINT" "_REMOVE EDIT POINT"))))
         (point (cond ((equal choice "DIRECTION")
                       (and (member axis '("u" "v") :test #'equal)
                            (member (string-literal (fourth args))
                                    (list axis (concatenate 'string "_" axis)) :test #'equalp)
                            (fifth args)))
                      ((or (equal choice "POINT")
                           (equal choice (if (equal axis "curve") "REMOVE EDIT POINT" "REMOVE KNOTS")))
                       (fourth args))
                      ((null choice) (third args)))))
    (and point (command-point-input-p analysis point) point)))

(defun check-geometry-command (analysis target name args facts issue)
  (cond
    ((and (target-matches-p target :autocad)
          (member name '("CVADD" "CVREMOVE") :test #'equal)
          (selected-entity-p (second args) facts :spline-entities)
          (reference-choice analysis name (third args) '(("DIRECTION" "_D" "_DIRECTION"))))
     (funcall issue "ALV-CMD-409" (third args)
              "Direction U/V applies to surfaces. Use the spline point or edit point prompt"
              :warning))
    ((and (target-matches-p target :autocad) (equal name "CVREMOVE")
          (edge-input-p (second args)) (name-of (second args)))
     (let ((row (assoc (name-of (second args)) (getf facts :cv-removals) :test #'string-equal)))
       (when row
         (let ((point (cv-removal-point analysis args (second row)))
               (remaining (- (third row) (fourth row))))
           (when (and point (< remaining 2))
             (funcall issue "ALV-CMD-408" point
                      (format nil "Removal leaves ~D control vertices along ~A. Retain at least two" remaining (second row))
                      :warning))))))
    ;; End of geometry checks.
    ))
