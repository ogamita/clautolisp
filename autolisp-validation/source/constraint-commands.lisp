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

(defun hidden-dimension-use (facts issue)
  (dolist (item (getf facts :pending-hidden))
    (funcall issue "ALV-CMD-173" item
             "DCDISPLAY Hide leaves dimensional constraints active. Check or remove the constraints explicitly"
             :warning)))

(defun track-hidden-dimensions (analysis inputs facts state)
  (let* ((end (position "" inputs :key #'string-literal :test #'equal))
         (items (when end (named-selection (subseq inputs 0 (1+ end)))))
         (choice (when end (reference-choice analysis "DCDISPLAY" (nth (1+ end) inputs)
                                             '(("HIDE" "_H" "_HIDE") ("SHOW" "_S" "_SHOW")))))
         (known (remove-if-not (lambda (item) (selected-entity-p item facts :dimensioned-entities)) items))
         (use (getf facts :dimension-use-after-hide)))
    (when (and (equal choice "HIDE") (equal "success" (getf facts :constraint-result)))
      (setf (effect-state-facts state)
            (list :hidden-dimensions (append (mapcar #'name-of known) (getf facts :hidden-dimensions))
                  :dimension-use-after-hide use :pending-hidden (when (equal use "absent") known))))))

(defun axis-constraint-inputs-p (analysis name inputs)
  (if (uiop:string-prefix-p "DC" name)
      (if (reference-choice analysis name (first inputs)
                            '(("OBJECT" "_O" "_OBJECT") ("ENTITY" "_E" "_ENTITY")))
          (edge-input-p (second inputs))
          (and (edge-input-p (first inputs)) (edge-input-p (second inputs))))
      (if (reference-choice analysis name (first inputs) '(("2POINTS" "_2P" "_2POINTS")))
          (and (edge-input-p (second inputs)) (edge-input-p (third inputs)))
          (edge-input-p (first inputs)))))

(defun equal-constraint-picks (analysis inputs)
  (let* ((mode (reference-choice analysis "GCEQUAL" (first inputs)
                                 '(("MULTIPLE" "_M" "_MULTIPLE") ("OBJECT" "_O" "_OBJECT"))))
         (data (if mode (rest inputs) inputs)))
    (cond ((equal mode "MULTIPLE") (named-selection data))
          ((and (edge-pair-p data) (every #'name-of data)) data))))

(defun check-equal-constraint (analysis inputs facts issue)
  (let* ((picks (equal-constraint-picks analysis inputs))
         (sizes (getf facts :entity-sizes))
         (base (and picks (assoc (name-of (first picks)) sizes :test #'string-equal))))
    (when base
      (dolist (item (rest picks))
        (let ((size (assoc (name-of item) sizes :test #'string-equal)))
          (when (and size (selected-entity-p item facts :protected-sizes)
                     (equal (second size) (second base)) (/= (third size) (third base)))
            (funcall issue "ALV-CMD-176" item
                     (format nil "GCEQUAL changes this protected ~A from ~D to ~D to match the first object"
                             (second size) (third size) (third base))
                     :warning)))))))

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
    ((equal name "DCDISPLAY") (track-hidden-dimensions analysis (rest args) facts state))
    ((and (equal name "MOVE") (equal "free-move" (getf facts :dimension-use-after-hide)))
     (let ((end (position "" args :key #'string-literal :test #'equal)))
       (when (and end (stretch-displacement-p (nthcdr (1+ end) args)))
         (dolist (item (named-selection (subseq args 1 (1+ end))))
           (when (selected-entity-p item facts :hidden-dimensions)
             (funcall issue "ALV-CMD-173" item
                      "Hidden dimensions still constrain this entity. Verify constraints before moving it"
                      :warning))))))
    ((and (member name '("DCHORIZONTAL" "DCVERTICAL" "GCHORIZONTAL" "GCVERTICAL") :test #'equal)
          (equal "rotated" (getf facts :ucs-axes))
          (equal "world" (getf facts :constraint-axes))
          (axis-constraint-inputs-p analysis name (rest args)))
     (funcall issue "ALV-CMD-174" (first args)
              (format nil "~A uses the current UCS ~A axis. Set UCS World or transform the expected direction"
                      name (if (search "HORIZONTAL" name) "X" "Y"))
              :warning))
    ((and (equal name "GCFIX") (equal "success" (getf facts :constraint-result))
          (equal "none" (getf facts :other-locks)) (equal "fixed" (getf facts :pose-use))
          (or (protocol-point-p (second args)) (selected-entity-p (second args) facts :constraint-points)))
     (funcall issue "ALV-CMD-175" (second args)
              "Fixing one point allows rotation about it. Fix the whole entity or constrain its orientation"
              :warning))
    ((and (equal name "GCEQUAL") (equal "success" (getf facts :constraint-result)))
     (check-equal-constraint analysis (rest args) facts issue))
    ;; End of constraint checks.
    ))
