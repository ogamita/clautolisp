(in-package #:clautolisp.alv)

(defun check-constraint-command (analysis target name args facts state issue)
  (declare (ignorable analysis state))
  (cond
    ((and (target-matches-p target :bricscad) (equal name "AUTOCONSTRAIN")
          (equal "geometric" (getf facts :constraint-kind)))
     (dolist (item (named-selection (rest args)))
       (when (selected-entity-p item facts :auto-dimensioned)
         (funcall issue "ALV-CMD-170" item
                  "AUTOCONSTRAIN adds a dimension here. Apply the required geometric constraints explicitly"
                  :warning))))
    ((and (equal "every" (getf facts :conversion-use))
          (or (equal name "DCCONVERT")
              (and (equal name "DIMCONSTRAINT") (member target '(:autocad-2022 :bricscad-v25))
                   (reference-choice analysis name (second args) '(("CONVERT" "_C" "_CONVERT"))))))
     (let ((inputs (if (equal name "DCCONVERT") (rest args) (cddr args))))
       (dolist (item (named-selection inputs))
         (when (selected-entity-p item facts :nonassociative-dimensions)
           (funcall issue "ALV-CMD-171" item
                    "Conversion filters out nonassociative dimensions. Create this constraint separately"
                    :warning)))))
    ;; End of constraint checks.
    ))
