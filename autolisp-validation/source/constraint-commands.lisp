(in-package #:clautolisp.alv)

(defun dimension-pick (analysis name inputs)
  (if (equal name "DCALIGNED")
      (let ((choice (reference-choice analysis name (first inputs)
                                      '(("OBJECT" "_O" "_OBJECT") ("ENTITY" "_E" "_ENTITY")
                                        ("2LINES" "_2L" "_2LINES") ("POINT & LINE" "_P" "_POINT & LINE")))))
        (cond ((member choice '("OBJECT" "ENTITY") :test #'equal) (edge-input-p (second inputs)))
              (choice (and (edge-input-p (second inputs)) (edge-input-p (third inputs))))
              (t (and (edge-input-p (first inputs)) (edge-input-p (second inputs))))))
      (edge-input-p (first inputs))))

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
    ((and (or (member name '("DCALIGNED" "DCDIAMETER") :test #'equal)
              (and (equal name "DCRADIUS") (member target '(:autocad-2022 :bricscad-v25))))
          (equal "success" (getf facts :constraint-result))
          (equal "none" (getf facts :other-locks)) (equal "fixed" (getf facts :pose-use))
          (dimension-pick analysis name (rest args)))
     (funcall issue "ALV-CMD-172" (first args)
              "A dimension fixes size or distance. Constrain the remaining position and orientation separately"
              :warning))
    ;; End of constraint checks.
    ))
