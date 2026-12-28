(in-package #:clautolisp.alv)

(defun check-geographic-command (target name args facts issue)
  (cond
    ((and (eq target :bricscad-v25) (equal name "GEOIMPORT"))
     (let ((source (equal "missing" (getf facts :source-location)))
           (destination (equal "missing" (getf facts :drawing-location))))
       (when (or source destination)
         (funcall issue "ALV-CMD-338" (first args)
                  (format nil "Assign a geographic location to ~A before GEOIMPORT"
                          (cond ((and source destination) "both drawings")
                                (source "the source drawing")
                                (t "the destination drawing")))
                  :warning))))
    ;; End of geographic checks.
    ))
