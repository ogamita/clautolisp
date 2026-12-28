(in-package #:clautolisp.alv)

(defun check-point-cloud-command (target name args facts issue)
  (cond
    ((and (eq target :bricscad-v25) (equal name "POINTCLOUDCOMPRESS")
          (equal "v21" (getf facts :cache-receiver))
          (equal "pnz" (getf facts :delivered-cache-format)))
     (funcall issue "ALV-CMD-357" (first args)
              "BricsCAD V21 requires uncompressed PNT cache files. Decompress the PNZ files before delivery"
              :warning))
    ;; End of point cloud checks.
    ))
