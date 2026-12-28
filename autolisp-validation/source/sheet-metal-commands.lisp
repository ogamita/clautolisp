(in-package #:clautolisp.alv)

(defun check-sheet-metal-command (analysis name args values facts state issue)
  (declare (ignorable analysis values state))
  (cond
    ((equal name "SMASSEMBLYEXPORT")
     (when (equal "report" (getf facts :export-proof))
       (loop for (part status) in (getf facts :assembly-report)
             when (and (member part (getf facts :required-dxf-parts) :test #'equal)
                       (member status '("poor" "unprocessed") :test #'equal))
               do (funcall issue "ALV-CMD-197" (first args)
                           (format nil "SMASSEMBLYEXPORT reports ~A as ~A. Verify each required DXF before accepting delivery"
                                   part status)
                           :warning)
                  (return))))
    ;; End of sheet metal checks.
    ))
