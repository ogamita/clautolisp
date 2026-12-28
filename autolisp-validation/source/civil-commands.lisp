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
