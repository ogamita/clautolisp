(in-package #:clautolisp.alv)

(defun check-point-cloud-command (target name args values facts issue)
  (when (and (eq target :bricscad-v25)
             (member name '("POINTCLOUDCOMPRESS" "POINTCLOUDDECOMPRESS") :test #'equal))
    (let* ((roots (getf facts :cache-write-roots :unknown))
           (directory (cond ((null (rest args)) (getf facts :cache-folder))
                            ((eql 0 (getf facts :filedia)) (second values))))
           (target-path (export-components directory)))
      (when (and target-path (not (eq roots :unknown))
                 (every (lambda (root) (outside-output-root-p (export-components root) target-path)) roots))
        (funcall issue "ALV-CMD-358" (or (second args) (first args))
                 "This cache directory is outside the permitted write roots. Use a separate authorized cache"
                 :warning))))
  (cond
    ((and (eq target :bricscad-v25) (equal name "POINTCLOUDCOMPRESS")
          (equal "v21" (getf facts :cache-receiver))
          (equal "pnz" (getf facts :delivered-cache-format)))
     (funcall issue "ALV-CMD-357" (first args)
              "BricsCAD V21 requires uncompressed PNT cache files. Decompress the PNZ files before delivery"
              :warning))
    ;; End of point cloud checks.
    ))
