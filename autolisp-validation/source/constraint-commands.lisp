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
    ;; End of constraint checks.
    ))
