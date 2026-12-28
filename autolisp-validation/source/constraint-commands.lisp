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

(defun ordered-constraint-picks (analysis target name inputs)
  (cond ((equal name "GCSYMMETRIC")
         (let ((data (if (reference-choice analysis name (first inputs)
                                           '(("OBJECT" "_O" "_OBJECT") ("ENTITY" "_E" "_ENTITY")))
                         (rest inputs) inputs)))
           (when (and (= 3 (length data)) (edge-input-p (third data))
                      (edge-pair-p (butlast data)))
             (butlast data))))
        ((and (eq target :bricscad-v25) (equal name "GCCOLINEAR"))
         (cond ((reference-choice analysis name (first inputs) '(("MULTIPLE" "_M" "_MULTIPLE")))
                (named-selection (rest inputs)))
               ((edge-pair-p inputs) inputs)))
        ((and (member name '("GCPARALLEL" "GCPERPENDICULAR" "GCCONCENTRIC" "GCTANGENT") :test #'equal)
              (edge-pair-p inputs))
         inputs)))

(defun check-constraint-order (analysis target name inputs facts issue)
  (let ((picks (ordered-constraint-picks analysis target name inputs)))
    (when (and picks (every #'name-of picks))
      (dolist (item (rest picks))
        (when (and (not (string-equal (name-of item) (name-of (first picks))))
                   (selected-entity-p item facts :protected-positions)
                   (selected-entity-p item facts :constraint-adjustments))
          (funcall issue "ALV-CMD-177" item
                   (format nil "~A holds the first object fixed. This later selection moves a protected reference" name)
                   :warning))))))

(defun result-segment (pick facts)
  (when (and (name-of pick) (edge-input-p pick))
    (rest (assoc (name-of pick) (getf facts :result-segments) :test #'string-equal))))

(defun outside-segment-p (segment x y)
  (destructuring-bind (a b c d) segment
    (let ((dx (- c a)) (dy (- d b)))
      (not (<= 0 (+ (* dx (- x a)) (* dy (- y b))) (+ (* dx dx) (* dy dy)))))))

(defun disjoint-perpendicular-p (left right)
  ;; For perpendicular lines each projection is the same intersection.
  (when (and left right)
    (destructuring-bind (a b c d) left
      (destructuring-bind (x y u v) right
        (and (zerop (+ (* (- c a) (- u x)) (* (- d b) (- v y))))
             (or (outside-segment-p left x y) (outside-segment-p right a b)))))))

(defun contact-on-extension-p (segment point)
  (when (and segment point)
    (destructuring-bind (a b c d) segment
      (destructuring-bind (x y) point
        (and (= (* (- c a) (- y b)) (* (- d b) (- x a)))
             (outside-segment-p segment x y))))))

(defun contact-picks (analysis name inputs)
  (cond ((and (equal name "GCCOINCIDENT")
              (reference-choice analysis name (first inputs)
                                '(("OBJECT" "_O" "_OBJECT") ("ENTITY" "_E" "_ENTITY")))
              (edge-pair-p (rest inputs)))
         (list (second inputs)))
        ((edge-pair-p inputs) inputs)))

(defun dm-reference-inputs (analysis name inputs)
  (if (reference-choice analysis name (first inputs)
                        '(("WORLD" "_WO" "_WORLD") ("BLOCK" "_BL" "_BLOCK")))
      (rest inputs) inputs))

(defun check-constraint-command (analysis target name args facts state issue)
  (when (getf facts :protected-positions)
    (check-constraint-order analysis target name (rest args) facts issue))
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
    ((and (equal name "GCPERPENDICULAR") (edge-pair-p (rest args))
          (equal "success" (getf facts :constraint-result))
          (equal "shared" (getf facts :intersection-need))
          (disjoint-perpendicular-p (result-segment (second args) facts)
                                    (result-segment (third args) facts)))
     (funcall issue "ALV-CMD-178" (first args)
              "The perpendicular segments do not meet. Verify finite intersection or constrain coincidence"
              :warning))
    ((and (member name '("GCTANGENT" "GCCOINCIDENT") :test #'equal)
          (equal "success" (getf facts :constraint-result))
          (equal "physical" (getf facts :contact-use)))
     (dolist (item (contact-picks analysis name (rest args)))
       (when (contact-on-extension-p (result-segment item facts) (getf facts :contact-point))
         (funcall issue "ALV-CMD-179" item
                  "The contact lies on the extension of this segment. Verify contact on the finite geometry"
                  :warning))))
    ((and (equal name "GCSMOOTH") (edge-pair-p (rest args))
          (selected-entity-p (second args) facts :spline-entities)
          (selected-entity-p (third args) facts :protected-shapes)
          (selected-entity-p (third args) facts :constraint-adjustments)
          (not (string-equal (name-of (second args)) (name-of (third args)))))
     (funcall issue "ALV-CMD-180" (third args)
              "GCSMOOTH stretches the second curve for G2 continuity and coincident endpoints. Preserve it as the first spline when supported"
              :warning))
    ((and (eq target :bricscad-v25) (equal name "DMCONCENTRIC3D"))
     (let ((picks (dm-reference-inputs analysis name (rest args))))
       (when (edge-pair-p picks)
         (dolist (item picks)
           (when (selected-entity-p item facts :noncircular-subentities)
             (funcall issue "ALV-CMD-181" item
                      "DMCONCENTRIC3D requires a circular edge or surface for each pick"
                      :warning))))))
    ((and (eq target :bricscad-v25) (equal name "DMFIX3D"))
     (let* ((data (rest args))
            (mode (reference-choice analysis name (first data)
                                    '(("MULTIPLE" "_M" "_MULTIPLE") ("BLOCK" "_BL" "_BLOCK"))))
            (inputs (if mode (rest data) data))
            (picks (if (equal mode "MULTIPLE")
                       (named-selection inputs)
                       (when (and (= 1 (length inputs)) (edge-input-p (first inputs))) inputs))))
       (dolist (item picks)
         (when (and (selected-entity-p item facts :edge-subentities)
                    (selected-entity-p item facts :rotation-lock-required))
           (funcall issue "ALV-CMD-182" item
                    "Fixing an edge permits adjacent faces to rotate. Fix the required face or solid"
                    :warning)))))
    ((and (eq target :bricscad-v25) (equal name "DMPATH3D"))
     (let ((data (dm-reference-inputs analysis name (rest args))))
       (when (and (= 3 (length data)) (edge-pair-p (butlast data))
                  (selected-entity-p (first data) facts :nonunit-paths)
                  (option-number-p (third data))
                  (equal "distance" (getf facts :path-input-kind)))
         (funcall issue "ALV-CMD-183" (third data)
                  "DMPATH3D expects a curve parameter. Convert the distance using the selected path's parameterization"
                  :warning))))
    ;; End of constraint checks.
    ))
