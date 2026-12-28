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

(defun sheet-entire-model-p (analysis name token)
  (reference-choice analysis name token '(("ENTIRE MODEL" "_E" "_ENTIRE" "_ENTIRE MODEL"))))

(defun selected-sheet-features (items facts)
  (loop for item in items
        for row = (and (name-of item) (edge-input-p item)
                       (assoc (name-of item) (getf facts :sheet-features) :test #'string-equal))
        when row collect (second row)))

(defun check-removed-sheet-features (name inputs facts issue)
  (when (member name '("SMDELETE" "SMEXPLODE" "SMFLANGEBEND" "SMFLIP" "SMREPLACE") :test #'equal)
    (dolist (item (or (bim-selection inputs) (list (first inputs))))
      (let ((id (first (selected-sheet-features (list item) facts))))
        (when (and id (member id (getf facts :removed-composites) :test #'equal))
          (funcall issue "ALV-CMD-204" item
                   "SMEXPLODE removed the composite feature. Resolve the resulting flanges or bends before editing them"
                   :warning))
        (when (and id (member id (getf facts :dissolved-features) :test #'equal))
          (funcall issue "ALV-CMD-203" item
                   "SMDISSOLVE removed the sheet metal feature. Recognize and verify a new feature before using it"
                   :warning))))))

(defun profile-segments (item facts)
  (when (and (name-of item) (edge-input-p item))
    (loop for (a b) on (rest (assoc (name-of item) (getf facts :profile-vertices)
                                   :test #'string-equal))
          when (and b (not (equal a b))) collect (append a b))))

(defun sheet-pair (inputs)
  (let ((picks (or (named-selection inputs) inputs)))
    (when (and (edge-pair-p picks) (every #'name-of picks) (distinct-picks-p picks))
      picks)))

(defun missing-part-ids (item facts key)
  (when (and (name-of item) (edge-input-p item))
    (let ((row (assoc (name-of item) (getf facts key) :test #'string-equal)))
      (set-difference (second row) (third row) :test #'equal))))

(defun folded-model (item facts)
  (when (and (name-of item) (edge-input-p item))
    (second (assoc (name-of item) (getf facts :folded-models) :test #'string-equal))))

(defun check-unfold-link (name inputs facts issue)
  (let ((model (getf facts :frozen-unfold)))
    (when (and model (member name '("SMDELETE" "SMFLIP" "SMROTATE" "SMFLANGEBEND") :test #'equal))
      (dolist (item (or (bim-selection inputs) (list (first inputs))))
        (when (equal model (folded-model item facts))
          (funcall issue "ALV-CMD-215" item
                   "This folded model edit updates the associative unfold. Save an independent snapshot for frozen geometry"
                   :warning))))))

(defun check-sheet-metal-command (analysis name args values facts state issue)
  (declare (ignorable analysis values state))
  (check-unfold-link name (rest args) facts issue)
  (check-removed-sheet-features name (rest args) facts issue)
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
    ((and (equal name "SMBEAD") (equal "original" (getf facts :bead-use))
          (equal "success" (getf facts :profile-edit-result)))
     (let ((profiles (loop for item in (rest args)
                           when (selected-entity-p item facts :bead-profiles) collect (name-of item))))
       (when profiles
         (setf (effect-state-facts state) (list :bead-profiles profiles :bead-created t)))))
    ((and (getf facts :bead-created) (member name '("MOVE" "SCALE") :test #'equal))
     (let* ((picks (bim-selection (rest args)))
            (start (+ 2 (length picks)))
            (inputs (nthcdr start args))
            (item (find-if (lambda (x) (selected-entity-p x facts :bead-profiles)) picks)))
       (when (and item
                  (if (equal name "MOVE") (nonzero-move-p inputs)
                      (and (= 2 (length inputs)) (protocol-point-p (first inputs))
                           (let ((factor (dm-length (nth (1+ start) values))))
                             (and factor (/= 1 factor))))))
         (funcall issue "ALV-CMD-199" item
                  "Editing this profile updates its associative bead. Preserve the profile or use the updated bead geometry"
                  :warning))))
    ((and (equal name "SMBEND") (sheet-entire-model-p analysis name (second args)))
     (let ((outside (bim-outside-scope facts :bend-candidates :bend-scope)))
       (when outside
         (funcall issue "ALV-CMD-200" (second args)
                  (format nil "Entire Model includes ~A outside the authorized bend scope. Select the permitted edges explicitly"
                          outside)
                  :warning))))
    ((and (equal name "SMCONVERT") (equal "complete" (getf facts :recognition-use)))
     (let ((all (sheet-entire-model-p analysis name (second args)))
           (picks (named-selection (rest args))))
       (loop for (body required recognized) in (getf facts :solid-features)
             for pick = (if all (second args) (find body picks :key #'name-of :test #'string-equal))
             for missing = (set-difference required recognized :test #'equal)
             when (and pick missing)
               do (funcall issue "ALV-CMD-201" pick
                           (format nil "SMCONVERT did not recognize ~A on ~A. Inspect and repair missing features before use"
                                   (first missing) body)
                           :warning))))
    ((equal name "SMDELETE")
     (dolist (item (named-selection (rest args)))
       (let* ((row (assoc (name-of item) (getf facts :flange-neighbors) :test #'string-equal))
              (keep (getf facts :protected-features))
              (removed (intersection (second row) keep :test #'equal))
              (extended (intersection (third row) keep :test #'equal)))
         (when (or removed extended)
           (funcall issue "ALV-CMD-202" item
                    (format nil "Deleting the flange would ~A protected feature ~A. Preserve the adjacent geometry"
                            (if removed "remove" "extend") (first (or removed extended)))
                    :warning)))))
    ((and (equal name "SMDISSOLVE") (equal "success" (getf facts :dissolve-result)))
     (let* ((mode (reference-choice analysis name (second args)
                                    '(("SELECT FACES ON MODEL" "_SELECT FACES ON MODEL")
                                      ("REMOVE FROM THE ENTIRE DRAWING" "_REMOVE FROM THE ENTIRE DRAWING"))))
            (rows (getf facts :sheet-features))
            (ids (if (equal mode "REMOVE FROM THE ENTIRE DRAWING")
                     (mapcar #'second rows)
                     (selected-sheet-features (named-selection (if mode (cddr args) (rest args))) facts))))
       (when ids
         (setf (effect-state-facts state) (list :sheet-features rows :dissolved-features ids)))))
    ((and (equal name "SMEXPLODE") (getf facts :exploded-features))
     (let* ((picks (named-selection (rest args)))
            (ids (intersection (selected-sheet-features picks facts)
                               (getf facts :exploded-features) :test #'equal)))
       (when ids
         (setf (effect-state-facts state)
               (list :sheet-features (getf facts :sheet-features) :removed-composites ids)))))
    ((and (equal name "SMEXPORTOSM") (equal "drawing" (getf facts :osm-use)))
     (let ((unit (getf facts :insunits))
           (export (case (getf facts :measurement) (0 1) (1 4))))
       (when (and export (typep unit '(integer 1 24)) (/= unit export))
         (funcall issue "ALV-CMD-205" (first args)
                  (format nil "SMEXPORTOSM scales the drawing to ~A. Convert the OSM lengths before using them as drawing units"
                          (if (= 1 export) "inches" "millimetres"))
                  :warning))))
    ((and (equal name "SMEXTRUDE") (noncoplanar-axes-p (profile-segments (second args) facts)))
     (funcall issue "ALV-CMD-206" (second args)
              "SMEXTRUDE requires a planar polyline. Project the vertices onto the intended plane"
              :warning))
    ((member name '("SMFLANGE" "SMFLANGECONTOUR") :test #'equal)
     (let ((profiles (or (and (equal name "SMFLANGE") (bim-selection (rest args)))
                         (list (second args)))))
       (dolist (item profiles)
         (when (selected-entity-p item facts :open-profiles)
           (funcall issue "ALV-CMD-207" item
                    (if (equal name "SMFLANGE")
                        "SMFLANGE requires a closed planar profile. Close the curve or select a region"
                        "SMFLANGECONTOUR requires a closed contour. Close the defining curve before extrusion")
                    :warning)))))
    ((equal name "SMFLANGECONNECT")
     (dolist (item (sheet-pair (rest args)))
       (when (selected-entity-p item facts :broad-faces)
         (funcall issue "ALV-CMD-208" item
                  "SMFLANGECONNECT requires the planar thickness face of each flange. Select the narrow side face"
                  :warning))))
    ((equal name "SMFLIP")
     (let* ((inputs (rest args))
            (all (sheet-entire-model-p analysis name (first inputs)))
            (affected (intersection (getf facts :protected-positions) (getf facts :shifted-flanges)
                                    :test #'string-equal))
            (item (if all (first inputs)
                      (find-if (lambda (pick) (member (name-of pick) affected :test #'string-equal))
                               (or (bim-selection inputs)
                                   (when (edge-input-p (first inputs)) (list (first inputs))))))))
       (when (and affected item
                  (not (some (lambda (token)
                               (reference-choice analysis name token
                                                 '(("FLIP REFERENCE SIDE ONLY" "_F" "_FLIP REFERENCE SIDE ONLY"))))
                             inputs)))
         (funcall issue "ALV-CMD-209" item
                  "SMFLIP shifts a protected flange by the sheet thickness. Flip the reference side only"
                  :warning))))
    ((equal name "SMLOFT")
     (let* ((picks (or (bim-selection (rest args)) (sheet-pair (rest args))))
            (segments (when (and (= 2 (length picks)) (distinct-picks-p picks))
                        (mapcar (lambda (item) (profile-segments item facts)) picks))))
       (when (and segments (every #'consp segments)
                  (not (noncoplanar-axes-p (append (first segments) (second segments)))))
         (funcall issue "ALV-CMD-210" (second picks)
                  "SMLOFT requires noncoplanar curves. Select a profile outside the common plane"
                  :warning))))
    ((and (equal name "SMPARAMETRIZE") (equal "complete" (getf facts :parametrization-use)))
     (dolist (item (or (named-selection (rest args)) (list (second args))))
       (let ((features (missing-part-ids item facts :solid-features))
             (constraints (missing-part-ids item facts :part-constraints)))
         (when (and features constraints)
           (funcall issue "ALV-CMD-211" item
                    (format nil "Feature ~A is absent and SMPARAMETRIZE left constraint ~A missing. Verify the generated constraint set"
                            (first features) (first constraints))
                    :warning)))))
    ((equal name "SMREPAIR")
     (let* ((inputs (rest args))
            (first-mode (string-literal (first inputs)))
            (picks (unless first-mode (bim-selection inputs)))
            (mode (if first-mode (first inputs) (nth (if picks (1+ (length picks)) 1) inputs)))
            (part (if first-mode (second inputs) (first inputs))))
       (when (and (not (rest picks))
                  (reference-choice analysis name mode
                                    '(("GLOBAL REPAIRING" "_G" "_GLOBAL" "_GLOBAL REPAIRING"))))
         (let ((outside (missing-part-ids part facts :repair-effects)))
           (when outside
             (funcall issue "ALV-CMD-212" mode
                      (format nil "Global repair changes ~A outside the authorized set. Repair the permitted feature locally"
                              (first outside))
                      :warning))))))
    ((equal name "SMREPLACE")
     (let ((picks (or (bim-selection (rest args)) (list (second args))))
           (defaults nil))
       (dolist (token (rest args))
         (let ((mode (reference-choice analysis name token
                                       '(("COMPONENT DEFAULTS" "_D" "_DEFAULTS" "_COMPONENT DEFAULTS")
                                         ("INHERIT FROM REPLACED FEATURES" "_I" "_INHERIT"
                                          "_INHERIT FROM REPLACED FEATURES")
                                         ("EDIT PARAMETERS" "_E" "_EDIT" "_EDIT PARAMETERS")))))
           (when mode (setf defaults (and (equal mode "COMPONENT DEFAULTS") token)))))
       (when defaults
         (dolist (part picks)
           (let ((lost (missing-part-ids part facts :form-parameters)))
             (when lost
               (funcall issue "ALV-CMD-213" defaults
                        (format nil "Component Defaults does not retain ~A. Inherit the prior parameters or restore and verify them"
                                (first lost))
                        :warning)))))))
    ((and (equal name "SMROTATE") (equal "relative" (getf facts :angle-field))
          (equal "absolute" (getf facts :angle-use)) (edge-input-p (second args))
          (name-of (second args)))
     (let ((angles (assoc (name-of (second args)) (getf facts :flange-angles) :test #'string-equal))
           (input (if (equal "" (string-literal (third args))) 3 2)))
       (let ((value (nth input values)))
         (when (and angles (consp value) (eq :range (first value)) (= (second value) (third value))
                    (zerop (mod (- (second value) (second angles)) 360))
                    (not (zerop (mod (- (second value) (third angles)) 360))))
           (funcall issue "ALV-CMD-214" (nth input args)
                    "SMROTATE displays the angle to the base flange. Switch to absolute rotation with TAB or convert the angle"
                    :warning)))))
    ((and (equal name "SMUNFOLD") (equal "associative" (getf facts :unfold-result))
          (equal "frozen" (getf facts :unfold-use)) (equal "changed" (getf facts :folded-edit-result)))
     (let* ((option (reference-choice analysis name (second args) '(("ASSOCIATIVE" "_A" "_ASSOCIATIVE"))))
            (model (folded-model (if option (third args) (second args)) facts)))
       (when model
         (setf (effect-state-facts state)
               (list :frozen-unfold model :folded-models (getf facts :folded-models))))))
    ;; End of sheet metal checks.
    ))
