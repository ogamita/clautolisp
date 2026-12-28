(in-package #:clautolisp.alv)

;; Interpret CAD paths lexically. A project may target a different OS and
;; no drawing or external reference should be opened during validation.
(defun command-file (inputs dialog-file)
  (let ((text (string-literal (first inputs))))
    (if (or (null inputs) (equal text "~")) dialog-file text)))

(defun file-extension-p (file extension)
  (let ((dot (and file (position #\. file :from-end t))))
    (and dot (plusp dot) (not (find (char file (1- dot)) "/\\"))
         (string-equal file extension :start1 (1+ dot)))))

(defun check-file-command (target name args facts issue)
  (when (and (target-matches-p target :autocad) (equal name "ACISIN"))
    (let* ((declared (getf facts :acis-file))
           (path (command-file (rest args) declared))
           (version (and (equal path declared) (getf facts :sat-version))))
      (when (or (file-extension-p path "sab")
                (and (file-extension-p path "sat") version
                     (or (> (first version) 7)
                         (and (= (first version) 7) (plusp (second version))))))
        (funcall issue "ALV-CMD-082" (or (second args) (first args))
                 "AutoCAD ACISIN requires ASCII SAT version 7.0 or earlier. Export a compatible SAT file" :warning))))
  (when (and (equal name "RECOVERALL") (getf facts :repair-files)
             (getf facts :recovery-file)
             (equal (getf facts :recovery-file) (command-file (rest args) (getf facts :recovery-file))))
    (let ((outside (find-if-not (lambda (path) (member path (getf facts :repair-files) :test #'equal))
                                (getf facts :nested-xrefs))))
      (when outside
        (funcall issue "ALV-CMD-081" (first args)
                 (format nil "RECOVERALL can resave the unauthorized reference ~A. Isolate the drawing graph first" outside)
                 :warning))))
  (cond
    ((and (member name '("RECOVER" "RECOVERALL") :test #'equal)
          (equal "repair" (getf facts :recovery-use))
          (file-extension-p (command-file (rest args) (getf facts :recovery-file)) "dxf"))
     (funcall issue "ALV-CMD-080" (or (second args) (first args))
              "Opening DXF does not repair it. Validate the DXF independently before release" :warning))
    ((and (target-matches-p target :bricscad) (equal name "ACISIN")
          (equal "automatic" (getf facts :acis-scale))
          (getf facts :acis-units) (getf facts :drawing-units)
          (not (equal (getf facts :acis-units) (getf facts :drawing-units)))
          (let ((file (getf facts :acis-file)))
            (and (equal file (command-file (rest args) file))
                 (or (file-extension-p file "sat") (file-extension-p file "sab")))))
     (funcall issue "ALV-CMD-083" (or (second args) (first args))
              (format nil "BricsCAD reads ACIS coordinates as drawing units. Convert explicitly from ~A to ~A"
                      (getf facts :acis-units) (getf facts :drawing-units)) :warning))
    ;; End of file command checks.
    ))
