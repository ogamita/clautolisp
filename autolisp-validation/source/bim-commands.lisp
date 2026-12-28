(in-package #:clautolisp.alv)

(defun bim-selection (inputs)
  (let ((end (position "" inputs :key #'string-literal :test #'equal)))
    (when end (named-selection (subseq inputs 0 (1+ end))))))

(defun spatial-action (analysis inputs)
  (let* ((selection (bim-selection inputs))
         (token (if selection (nth (1+ (length selection)) inputs) (first inputs))))
    (values (reference-choice analysis "BIMATTACHSPATIALLOCATION" token
                              '(("AUTO ATTACH LOCATIONS" "_A" "_AUTO" "_AUTO ATTACH LOCATIONS")
                                ("UNATTACH CURRENT LOCATION" "_U" "_UNATTACH" "_UNATTACH CURRENT LOCATION")
                                ("SELECT SPACE" "_S" "_SELECT" "_SELECT SPACE")))
            token selection)))

(defun track-spatial-action (choice selection facts state)
  (let ((pending (getf facts :removed-locations)))
    (cond
      ((and (equal choice "UNATTACH CURRENT LOCATION")
            (equal "success" (getf facts :unattach-result)))
       (dolist (item selection)
         (when (selected-entity-p item facts :location-required)
           (pushnew item pending :key #'name-of :test #'equal))))
      ((member choice '("SELECT SPACE" "AUTO ATTACH LOCATIONS") :test #'equal)
       (let ((outcome (getf facts :reattach-result)))
         ;; Unknown reattachment leaves no proof of a missing assignment.
         (when (or (null outcome) (equal outcome "original"))
           (dolist (item selection)
             (when (selected-entity-p item facts :location-required)
               (setf pending (remove (name-of item) pending :key #'name-of :test #'equal)))))))
      (t (return-from track-spatial-action)))
    (when pending
      (setf (effect-state-facts state)
            (list :removed-locations pending :location-required (getf facts :location-required)
                  :unattach-result (getf facts :unattach-result)
                  :reattach-result (getf facts :reattach-result))))))

(defun check-removed-locations (facts issue)
  (dolist (item (getf facts :removed-locations))
    (funcall issue "ALV-CMD-144" item
             "Unattach removes the required spatial location. Restore it before using the assignment" :warning)))

(defun bim-outside-scope (facts affected scope)
  (let ((allowed (getf facts scope :unknown)))
    (unless (eq allowed :unknown)
      (find-if-not (lambda (item) (member item allowed :test #'string-equal)) (getf facts affected)))))

(defun oblique-bim-end (analysis name inputs facts)
  (let* ((beam (equal name "BIMBEAM"))
         (data (if (reference-choice analysis name (first inputs)
                                     '(("CREATION MODE" "_CREATION" "_CREATION MODE")))
                   (rest inputs) inputs))
         (single (reference-choice analysis name (first data)
                                   (if beam '(("SINGLE BEAM" "_SINGLE" "_SINGLE BEAM"))
                                       '(("SINGLE WALL" "_SINGLE" "_SINGLE WALL")))))
         (points (if single (rest data) data))
         (a (literal-point-2d (first points))) (b (literal-point-2d (second points))))
    (when (and (or single (equal "single" (getf facts :placement-mode)))
               (or beam (equal "axes" (getf facts :wall-snap)))
               a b (/= (first a) (first b)) (/= (second a) (second b)))
      (second points))))

(defun report-decomposed-solid (item issue)
  (funcall issue "ALV-CMD-147" item
           "BIMDECOMPOSE groups the plies in a block. Traverse the plies or retain the original solid" :warning))

(defun noncoplanar-axes-p (axes)
  (when (rest axes)
    (let* ((origin (subseq (first axes) 0 3))
           (direction (mapcar #'- (nthcdr 3 (first axes)) origin))
           (vectors (loop for axis in (rest axes)
                          collect (mapcar #'- (subseq axis 0 3) origin)
                          collect (mapcar #'- (nthcdr 3 axis) origin))))
      (destructuring-bind (a b c) direction
        (loop for (x y z) in vectors
              for normal = (list (- (* b z) (* c y)) (- (* c x) (* a z)) (- (* a y) (* b x)))
              unless (every #'zerop normal)
                return (some (lambda (v) (not (zerop (reduce #'+ (mapcar #'* normal v))))) vectors))))))

(defun check-flow-connection (token facts issue)
  (when (and (equal "fixed" (getf facts :connector-count))
             (noncoplanar-axes-p (getf facts :flow-axes)))
    (funcall issue "ALV-CMD-149" token
             "Noncoplanar segments introduce extra connectors. Account for them in the assembly count" :warning))
  (let ((sections (getf facts :flow-sections)))
    (when (and (equal "forbidden" (getf facts :reducer-use))
               (some (lambda (section) (not (equal section (first sections)))) (rest sections)))
      (funcall issue "ALV-CMD-148" token
               "Different flow cross-sections require a reducer. Match the sections or include the extra part"
               :warning))))

(defun short-reference-selection (inputs facts minimum)
  (let ((picks (bim-selection inputs)))
    (when (and picks (every (lambda (item) (selected-entity-p item facts :planar-references)) picks)
               (< (length (remove-duplicates picks :key #'name-of :test #'string-equal)) minimum))
      (first picks))))

(defun track-bim-axes (name inputs facts state)
  (let ((pending (getf facts :reset-axes))
        (selection (bim-selection inputs)))
    (cond ((and (equal name "BIMRECALCULATEAXIS") (equal "success" (getf facts :axis-result)))
           (dolist (item selection)
             (when (and (selected-entity-p item facts :eccentric-axes)
                        (selected-entity-p item facts :axis-required))
               (pushnew item pending :key #'name-of :test #'equal))))
          ((and pending (equal name "BIMADDECCENTRICITY"))
           (let ((outcome (getf facts :axis-restoration)))
             (when (or (null outcome) (equal outcome "original"))
               (dolist (item selection)
                 (when (selected-entity-p item facts :axis-required)
                   (setf pending (remove (name-of item) pending :key #'name-of :test #'equal)))))))
          (t (return-from track-bim-axes)))
    (when pending
      (setf (effect-state-facts state)
            (list :reset-axes pending :axis-required (getf facts :axis-required)
                  :axis-restoration (getf facts :axis-restoration)
                  :axis-result (getf facts :axis-result) :eccentric-axes (getf facts :eccentric-axes))))))

(defun check-reset-axes (facts issue)
  (dolist (item (getf facts :reset-axes))
    (funcall issue "ALV-CMD-156" item
             "BIMRECALCULATEAXIS centers this axis. Restore the required eccentricity before use" :warning)))

(defun selected-boundary (analysis name inputs facts)
  (let* ((data (if (reference-choice analysis name (first inputs)
                                     '(("CREATION MODE" "_CREATION" "_CREATION MODE")))
                   (rest inputs) inputs))
         (select (reference-choice analysis name (first data)
                                   '(("SELECT ENTITIES" "_SELECT" "_SELECT ENTITIES"))))
         (picks (cond (select (bim-selection (rest data)))
                      ((equal "select" (getf facts :boundary-mode)) (bim-selection data)))))
    (when (and (= 1 (length picks)) (selected-entity-p (first picks) facts :open-profiles))
      (first picks))))

(defun zero-stair-rise (inputs facts)
  (let* ((points (if (and (= 3 (length inputs)) (name-of (first inputs)) (edge-input-p (first inputs)))
                     (rest inputs) inputs))
         (a (literal-point-coordinates (first points) '(3)))
         (b (literal-point-coordinates (second points) '(3)))
         (levels (getf facts :stair-levels)))
    (cond ((and a b (= (length points) 2)) (= (third a) (third b)))
          ((and (null inputs) levels) (= (first levels) (second levels))))))

(defun nonparallel-faces-p (normals)
  (when normals
    (destructuring-bind ((a b c) (x y z)) normals
      (or (/= (* b z) (* c y)) (/= (* c x) (* a z)) (/= (* a y) (* b x))))))

(defun check-bim-command (analysis name args values facts state issue)
  (track-bim-axes name (rest args) facts state)
  (when (member name '("BIMPROPAGATE" "BIMPROPAGATEPATTERN" "BIMPROPAGATECORNER"
                       "BIMPROPAGATEEDGES" "BIMPROPAGATELINEAR" "BIMPROPAGATEPLANAR") :test #'equal)
    (let ((outside (bim-outside-scope facts :accepted-copies :copy-locations)))
      (when outside
        (funcall issue "ALV-CMD-154" (first args)
                 (format nil "Accepted propagation copies a detail to ~A. Reject that suggestion or limit the search"
                         outside) :warning))))
  (cond
    ((equal name "BIMADDECCENTRICITY")
     (dolist (item (bim-selection (rest args)))
       (when (selected-entity-p item facts :nonstructural-solids)
         (funcall issue "ALV-CMD-141" item
                  "BIMADDECCENTRICITY requires a structural element. Check the solid classification" :warning))))
    ((and (equal name "BIMAPPLYPROFILE")
          (not (some (lambda (arg)
                       (reference-choice analysis name arg
                                         '(("DETACH CURRENT PROFILE" "_DE" "_DETACH")
                                           ("CONVERT SOLIDS TO LINE" "_L" "_LINE"))))
                     (rest args))))
     (dolist (item (bim-selection (rest args)))
       (let ((range (assoc (name-of item) (getf facts :path-z-ranges) :test #'string-equal)))
         (when (and range (not (every #'zerop (rest range))))
           (funcall issue "ALV-CMD-142" item
                    "The profile path leaves the current UCS XY plane. Align the UCS or transform the path"
                    :warning)))))
    ((equal name "BIMATTACHSPATIALLOCATION")
     (multiple-value-bind (choice token selection) (spatial-action analysis (rest args))
       (track-spatial-action choice selection facts state)
       (when (equal choice "AUTO ATTACH LOCATIONS")
         (let ((allowed (getf facts :project-locations :unknown)))
           (unless (eq allowed :unknown)
             (dolist (location (getf facts :created-locations))
               (unless (member location allowed :test #'equal)
                 (funcall issue "ALV-CMD-143" token
                          (format nil "Auto attach creates ~A outside the project structure. Select an approved space"
                                  location) :warning))))))))
    ((equal name "BIMAUTOMATCH")
     (let ((outside (bim-outside-scope facts :matched-entities :property-edit-set)))
       (when outside
         (funcall issue "ALV-CMD-145" (first args)
                  (format nil "Auto Match changes properties on ~A outside the edit scope. Restrict the matches"
                          outside) :warning))))
    ((member name '("BIMBEAM" "BIMWALL") :test #'equal)
     (let ((end (oblique-bim-end analysis name (rest args) facts)))
       (when end
         (funcall issue "ALV-CMD-146" end
                  "The requested segment is oblique to both UCS axes. Use unconstrained placement" :warning))))
    ((and (equal name "BIMDECOMPOSE") (equal "success" (getf facts :decompose-result)))
     (let ((changed nil))
       (dolist (item (bim-selection (rest args)))
         (when (selected-entity-p item facts :solid-entities)
           (if (selected-entity-p item facts :single-solid-use)
               (report-decomposed-solid item issue)
               (push (name-of item) changed))))
       (when changed
         (setf (effect-state-facts state) (list :decomposed-solids changed)))))
    ((and (equal name "MASSPROP") (getf facts :decomposed-solids))
     (dolist (item (bim-selection (rest args)))
       (when (selected-entity-p item facts :decomposed-solids)
         (report-decomposed-solid item issue))))
    ((and (equal name "BIMFLOWCONNECT") (equal "automatic" (getf facts :flow-connection))
          (or (null (rest args)) (and (null (cddr args)) (equal "" (string-literal (second args))))))
     (check-flow-connection (first args) facts issue))
    ((and (equal name "BIMINVERTSPACES")
          (or (reference-choice analysis name (second args)
                                '(("ENTIRE DRAWING" "_ENTIRE" "_ENTIRE DRAWING")))
              (and (null (rest args)) (equal "entire" (getf facts :inversion-mode)))))
     (let ((outside (bim-outside-scope facts :inversion-inputs :inversion-scope)))
       (when outside
         (funcall issue "ALV-CMD-150" (or (second args) (first args))
                  (format nil "Entire drawing includes ~A. Select approved inputs for space inversion" outside)
                  :warning))))
    ((equal name "BIMPROPAGATECORNER")
     (let ((short (short-reference-selection (rest args) facts 3)))
       (when short
         (funcall issue "ALV-CMD-152" short
                  "Select at least three planar reference solids forming a 3D corner" :warning))))
    ((equal name "BIMPROPAGATEPLANAR")
     (let ((short (short-reference-selection (rest args) facts 2)))
       (when short
         (funcall issue "ALV-CMD-153" short
                  "Select at least two connected planar reference solids before selecting details" :warning))))
    ((and (equal name "BIMQUICKBUILDING")
          (equal "success" (getf facts :quickbuilding-result))
          (equal "generated" (getf facts :building-query)))
     (setf (effect-state-facts state)
           (list :building-created t :document-handles (getf facts :document-handles))))
    ((member name '("BIMROOF" "BIMSLAB") :test #'equal)
     (let ((open (selected-boundary analysis name (rest args) facts)))
       (when open
         (funcall issue "ALV-CMD-157" open
                  "The selected contour is open. Supply a closed 2D boundary for the roof or slab" :warning))))
    ((and (equal name "BIMSECTION") (protocol-point-p (second args))
          (or (protocol-point-p (third args)) (option-number-p (third args)))
          (equal "rotated" (getf facts :ucs-axes))
          (equal "world" (getf facts :section-axes)))
     (funcall issue "ALV-CMD-158" (second args)
              "BIMSECTION uses the current UCS XY plane and negative Z view. Set UCS World or transform the frame"
              :warning))
    ((and (equal name "BIMSECTIONUPDATE") (equal "success" (getf facts :section-update)))
     (let ((allowed (getf facts :writable-drawings :unknown)))
       (unless (eq allowed :unknown)
         (dolist (item (if (= 2 (length args)) (rest args) (bim-selection (rest args))))
           (when (and (name-of item) (edge-input-p item))
             (let ((paths (loop for (binding path) in (getf facts :section-files)
                                when (string-equal binding (name-of item)) collect path)))
               (when (and paths (null (rest paths)) (not (member (first paths) allowed :test #'equal)))
                 (funcall issue "ALV-CMD-159" item
                          (format nil "BIMSECTIONUPDATE writes ~A outside the authorized drawings" (first paths))
                          :warning))))))))
    ((and (equal name "BIMSPACE") (getf facts :gapped-enclosure)
          (member (literal-point-coordinates (second args) '(2 3))
                  (getf facts :unenclosed-points) :test #'equal))
     (funcall issue "ALV-CMD-160" (second args)
              "The BIM space pick lies in an unenclosed area. Repair the boundary or choose an enclosed point"
              :warning))
    ((and (equal name "BIMSTAIR") (equal "positive" (getf facts :stair-rise))
          (zero-stair-rise (rest args) facts))
     (funcall issue "ALV-CMD-161" (car (last args))
              "BIMSTAIR uses the elevation difference. Equal Z coordinates give zero rise" :warning))
    ((equal name "BIMSTRUCTURALCONNECT")
     (let* ((selection (bim-selection (rest args)))
            (axes (loop for pick in selection
                        for axis = (assoc (name-of pick) (getf facts :structural-axes) :test #'string-equal)
                        when axis collect (rest axis))))
       (when (noncoplanar-axes-p axes)
         (funcall issue "ALV-CMD-162" (first args)
                  "BIMSTRUCTURALCONNECT requires coplanar axes. Realign the profiles or change the connection"
                  :warning))))
    ((member name '("BIMTAG" "BIMREASSOCIATE") :test #'equal)
     (let ((viewport (if (and (equal name "BIMTAG")
                              (reference-choice analysis name (second args) '(("MANUAL" "_M" "_MANUAL"))))
                         (third args) (second args))))
       (when (selected-entity-p viewport facts :ordinary-viewports)
         (funcall issue "ALV-CMD-163" viewport
                  "Select a BIM section viewport. An ordinary viewport lacks the section associations" :warning))))
    ((equal name "BIMUPDATESPACE")
     (dolist (item (bim-selection (rest args)))
       (when (every (lambda (key) (selected-entity-p item facts key))
                    '(:manual-spaces :changed-space-boundaries :fresh-quantity-use))
         (funcall issue "ALV-CMD-164" item
                  "BIMUPDATESPACE skips manual spaces. Recalculate this space before reading its quantities"
                  :warning))))
    ((equal name "BIMWINDOWCREATE")
     (let ((profile (if (reference-choice analysis name (second args)
                                          '(("WINDOW" "_W" "_WINDOW") ("OPENING" "_O" "_OPENING")))
                        (third args) (second args))))
       (when (selected-entity-p profile facts :open-profiles)
         (funcall issue "ALV-CMD-165" profile
                  "BIMWINDOWCREATE requires a closed profile. Close the curve or select a closed boundary"
                  :warning))))
    ((and (equal name "BIMWINDOWUPDATE") (getf facts :failed-openings))
     (let ((pick (second values)) (result (getf facts :opening-update)))
       (cond ((equal result "failed") (setf (effect-state-facts state) facts))
             ((and (consp pick) (eq (first pick) :stale-opening))
              ;; An unknown correction cannot prove continued failure on the selected object.
              (setf (effect-state-facts state)
                    (list :failed-openings (remove (second pick) (getf facts :failed-openings)
                                                   :test #'string-equal)
                          :opening-update result :opening-read (getf facts :opening-read)))))))
    ((and (equal name "BIMANALYTICALMODEL")
          (equal "automatic" (getf facts :analytical-proposal))
          (equal "exact" (getf facts :axis-use))
          (loop for (limit movement) in (getf facts :axis-deviations)
                thereis (and (plusp movement) (<= movement limit))))
     (funcall issue "ALV-CMD-167" (first args)
              "The analytical proposal moves physical axes. Adjust deviations and verify exported positions"
              :warning))
    ((and (equal name "BIMSETREFERENCEFACE")
          (equal "variable" (getf facts :ply-thickness))
          (equal "parallel" (getf facts :opposite-use))
          (nonparallel-faces-p (getf facts :face-normals)))
     (funcall issue "ALV-CMD-168" (first args)
              "The opposing face is not parallel. Use the actual face and local thickness for this composition"
              :warning))
    ((and (equal name "BIMPYTHON") (security-checks-p analysis)
          (equal "untrusted" (getf facts :script-origin)))
     ;; The command takes its input from a dialog, not from a positional argument.
     (let ((path (getf facts :selected-script))
           (identity (getf facts :script-identity))
           (allowed (getf facts :approved-scripts :unknown)))
       (when (and path identity (not (eq allowed :unknown))
                  (not (member (list path identity) allowed :test #'equal)))
         (funcall issue "ALV-CMD-169" (first args)
                  "BIMPYTHON would run an untrusted script. Verify the selected path and identity before execution"
                  :warning))))
    ((and (equal name "BIMROOM")
          (member (getf facts :room-operation) '("create" "geometry") :test #'equal))
     (funcall issue "ALV-CMD-216" (first args)
              "BIMROOM only opens existing rooms. Use BIMSPACE to create rooms or modify their geometry"
              :warning))
    ;; End of BIM checks.
    ))
