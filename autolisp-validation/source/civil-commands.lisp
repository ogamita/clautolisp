(in-package #:clautolisp.alv)

(defun survey-file-import-p (analysis name args values facts)
  (let ((file (getf facts :survey-file)) (format-name (getf facts :survey-format)))
    (and file format-name
         (if (rest args)
             (and (reference-choice analysis name (second args)
                                    '(("IMPORT FROM FILE" "_I" "_IMPORT" "_IMPORT FROM FILE")
                                      ("IMPORT POINTS FROM FILE" "_IMPORT POINTS FROM FILE")))
                  (or (not (third args)) (equal file (third values)))
                  (or (not (fourth args))
                      (and (stringp (fourth values)) (string-equal format-name (fourth values)))))
             (equal "file" (getf facts :survey-source))))))

(defun check-civil-command (analysis name args values facts issue)
  (when (member name '("CIVILPOINT" "-CIVILPOINT") :test #'equal)
    (let ((point (getf facts :survey-xyz)) (graphic (getf facts :graphic-xyz))
          (reading (getf facts :point-reading)))
      (when (and point graphic
                 (cond ((equal reading "graphic-xyz") (not (equal point graphic)))
                       ((equal reading "graphic-xy") (or (/= (first point) (first graphic))
                                                         (/= (second point) (second graphic))))
                       ((equal reading "graphic-z") (/= (third point) (third graphic)))))
        (funcall issue "ALV-CMD-298" (first args)
                 "The graphic position differs from the survey data. Query the Civil Point coordinates and elevation"
                 :warning))))
  (cond
    ((and (member name '("CIVILPOINT" "-CIVILPOINT" "TIN" "-TIN") :test #'equal)
          (survey-file-import-p analysis name args values facts))
     (let ((file (getf facts :survey-columns)) (selected (getf facts :format-columns)))
       (when (and file selected (not (equal file selected)))
         (funcall issue "ALV-CMD-297" (or (fourth args) (first args))
                  (format nil "Format ~A reads X, Y and elevation from columns ~S but ~A uses ~S. Verify the import format"
                          (getf facts :survey-format) selected (getf facts :survey-file) file)
                  :warning))))
    ;; End of Civil checks.
    ))
