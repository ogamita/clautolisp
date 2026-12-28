(in-package #:clautolisp.alv)

(defun check-plot-command (name args facts issue)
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
    ;; End of plot checks.
    ))
