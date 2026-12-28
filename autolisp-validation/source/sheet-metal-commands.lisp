(in-package #:clautolisp.alv)

(defun export-components (path)
  ;; Interpret Windows paths without consulting the analyzer host filesystem.
  (when (and (stringp path) (> (length path) 2))
    (let* ((text (substitute #\/ #\\ path))
           (drive (and (alpha-char-p (char text 0)) (string= ":/" text :end2 3 :start2 1)))
           (unc (uiop:string-prefix-p "//" text))
           (parts (uiop:split-string (subseq text (if drive 3 2)) :separator "/"))
           (root (cond (drive (list (subseq text 0 2)))
                       ((and unc (rest parts) (not (member (first parts) '("" "." "?") :test #'equal))
                             (plusp (length (second parts))))
                        (list "//" (pop parts) (pop parts)))))
           (stack nil))
      (when root
        (dolist (part parts (append root (nreverse stack)))
          (cond ((member part '("" ".") :test #'equal))
                ((equal part "..") (pop stack))
                ((or (some (lambda (c) (find c "%*?:<>|")) part)
                     (find (char part (1- (length part))) " ."))
                 (return nil))
                (t (push part stack))))))))

(defun check-export-folder (analysis args values facts issue)
  (let ((root (export-components (getf facts :assembly-write-root)))
        (target nil) (token nil))
    (when root
      (loop for tail on (rest args) for data on (rest values)
            when (reference-choice analysis "SMASSEMBLYEXPORT" (first tail)
                                   '(("OUTPUT FOLDER" "_O" "_OUTPUT" "_OUTPUT FOLDER")))
              do (setf token (second tail) target (export-components (second data))))
      (when (and target (or (< (length target) (length root))
                            (not (every #'string-equal root target))))
        (funcall issue "ALV-CMD-198" token
                 "SMASSEMBLYEXPORT writes DXF files and an HTML report outside the permitted tree. Choose an authorized folder"
                 :warning)))))

(defun check-sheet-metal-command (analysis name args values facts state issue)
  (declare (ignorable analysis values state))
  (cond
    ((equal name "SMASSEMBLYEXPORT")
     (check-export-folder analysis args values facts issue)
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
