(in-package #:clautolisp.alv)

(defun plot-dialog-command-p (target name)
  (or (member name '("PAGESETUP" "PLOTSTAMP") :test #'equal)
      (and (target-matches-p target :autocad) (equal name "PSOUT"))
      (and (eq target :bricscad-v25)
           (member name '("CPAGESETUP" "PRINT" "PSETUPIN" "SVGOPTIONS") :test #'equal))))

(defun check-plot-command (target name args facts issue)
  (cond
    ((and (equal name "CONVERTCTB")
          (equal "created" (getf facts :ctb-result))
          (eql 1 (getf facts :pstylemode))
          (equal "named" (getf facts :required-plot-mode)))
     (funcall issue "ALV-CMD-494" (first args)
              "CONVERTCTB writes an STB file. Check PSTYLEMODE and convert the drawing separately before using named styles"
              :warning))
    ((and (equal name "CONVERTPSTYLES")
          (equal "converted" (getf facts :plot-mode-result))
          (member (getf facts :pstylemode) '(0 1))
          (equal (getf facts :required-plot-mode)
                 (if (zerop (getf facts :pstylemode)) "named" "color")))
     (funcall issue "ALV-CMD-495" (first args)
              "CONVERTPSTYLES switches away from the required mode. Check PSTYLEMODE before converting and verify the style mapping"
              :warning))
    ((and (plot-dialog-command-p target name)
          (equal "dialog" (getf facts :plot-interface))
          (equal "batch" (getf facts :interaction))
          (or (rest args) (equal "required" (getf facts :plot-completion))))
     (funcall issue "ALV-CMD-496" (or (second args) (first args))
              (format nil "~A opens a dialog here. Use a verified batch interface or allow interaction and check the result" name)
              :warning))
    ;; End of plot checks.
    ))
