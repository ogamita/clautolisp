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
  (declare (ignore target))
  (cond
    ((and (member name '("RECOVER" "RECOVERALL") :test #'equal)
          (equal "repair" (getf facts :recovery-use))
          (file-extension-p (command-file (rest args) (getf facts :recovery-file)) "dxf"))
     (funcall issue "ALV-CMD-080" (or (second args) (first args))
              "Opening DXF does not repair it. Validate the DXF independently before release" :warning))
    ;; End of file command checks.
    ))
