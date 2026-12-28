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
    ;; End of plot checks.
    ))
