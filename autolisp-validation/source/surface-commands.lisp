(in-package #:clautolisp.alv)

(defun plane-object-picks (analysis args)
  (when (reference-choice analysis "PLANESURF" (second args) '(("OBJECT" "_O" "_OBJECT")))
    (named-selection (cddr args))))

(defun invalid-plane-boundary-p (pick picks facts)
  (let ((segments (profile-segments pick facts)))
    (or (noncoplanar-axes-p segments)
        (and (null (rest picks))
             (or (selected-entity-p pick facts :open-entities)
                 (and segments (not (selected-entity-p pick facts :closed-entities))
                      (not (equal (subseq (first segments) 0 3)
                                  (nthcdr 3 (car (last segments)))))))))))

(defun check-surface-retention (analysis name args facts issue)
  (let ((picks (if (equal name "PLANESURF")
                   (plane-object-picks analysis args)
                   (multiple-value-bind (selection tail) (mesh-selection (rest args))
                     (and tail selection)))))
    (dolist (pick picks)
      (let ((setting (second (mesh-row pick facts :delobj-deletions))))
        (when (and setting (eql setting (getf facts :delobj))
                   (selected-entity-p pick facts :retained-entities))
          (funcall issue "ALV-CMD-447" pick
                   (format nil "DELOBJ ~D removes this required source. Preserve it or migrate dependent references" setting)
                   :warning))))))

(defun surface-edge-rows (args facts)
  (when (fifth args)
    (let* ((picks (subseq args 1 5))
           (edges (mapcar (lambda (item) (mesh-row item facts :mesh-edges)) picks)))
      (if (every #'identity edges) edges
          (let ((profiles (mapcar (lambda (item) (mesh-row item facts :profile-vertices)) picks)))
            (when (every #'identity profiles)
              (loop for profile in profiles
                    collect (list (first profile) (second profile) (car (last profile))))))))))

(defun swapped-surface-axes-p (edges facts)
  (let ((m (getf facts :surftab1)) (n (getf facts :surftab2))
        (required (getf facts :surface-m-edges)))
    (and m n (plusp m) (plusp n) (/= m n)
         (not (member (first (first edges)) required :test #'string-equal))
         (some (lambda (edge)
                 (and (member (first edge) required :test #'string-equal)
                      (intersection (rest (first edges)) (rest edge) :test #'equal)))
               (rest edges)))))

(defun blend-inputs (analysis inputs facts)
  (let ((mode (getf facts :blend-continuity)) (token nil))
    (loop while (reference-choice analysis "BLEND" (first inputs)
                                  '(("CONTINUITY" "_CON" "_CONTINUITY")))
          do (pop inputs)
             (let* ((arg (pop inputs))
                    (choice (reference-choice analysis "BLEND" arg
                                              '(("TANGENT" "_T" "_TANGENT") ("SMOOTH" "_S" "_SMOOTH")))))
               (cond (choice (setf mode (string-downcase choice) token arg))
                     ((not (equal "" (string-literal arg))) (return-from blend-inputs nil)))))
    (when (and (edge-input-p (first inputs)) (edge-input-p (second inputs)))
      (values (subseq inputs 0 2) mode token))))

(defun check-presspull-pick (pick multiple facts issue)
  (when (and (selected-entity-p pick facts :solid-face-picks)
             (selected-entity-p pick facts :independent-solids))
    (funcall issue "ALV-CMD-456" pick
             "PRESSPULL offsets a face on the existing solid. Extrude a separate profile to obtain an independent solid"
             :warning))
  (let* ((id (second (mesh-row pick facts :presspull-targets)))
         (scope (getf facts :presspull-scope :unknown)))
    (cond ((and multiple id (not (eq scope :unknown)) (not (member id scope :test #'equal)))
           (funcall issue "ALV-CMD-455" pick
                    (format nil "PRESSPULL Multiple includes ~A outside the authorized set. Narrow the selection" id)
                    :warning))
          ((and (selected-entity-p pick facts :open-profiles)
                (selected-entity-p pick facts :presspull-solids))
           (funcall issue "ALV-CMD-455" pick
                    "This open profile extrudes to a surface. Select a bounded area or closed profile for the required solid"
                    :warning)))))

(defun check-presspull (analysis inputs values facts issue)
  (loop while inputs
        do (let ((multiple (reference-choice analysis "PRESSPULL" (first inputs)
                                             '(("MULTIPLE" "_M" "_MULTIPLE")))))
             (multiple-value-bind (picks tail)
                 (if multiple (mesh-selection (rest inputs))
                     (values (and (name-of (first inputs)) (edge-input-p (first inputs))
                                  (list (first inputs)))
                             (rest inputs)))
               (unless (and picks tail) (return))
               (setf values (nthcdr (- (length inputs) (length tail)) values))
               (when (zerop (or (command-number (first values)) 0)) (return))
               (dolist (pick picks)
                 (check-presspull-pick pick multiple facts issue))
               (setf inputs (rest tail) values (rest values))))))

(defun check-imprint-sources (analysis inputs facts issue)
  (loop for (source response) on inputs by #'cddr
        while (and response (edge-input-p source))
        do (let ((choice (reference-choice analysis "IMPRINT" response
                                           '(("YES" "_Y" "_YES") ("NO" "_N" "_NO")))))
             (when (and (selected-entity-p source facts :retained-entities)
                        (or (equal choice "YES")
                            (and (null choice) (selected-entity-p source facts :imprint-deletions))))
               (funcall issue "ALV-CMD-458" response
                        "IMPRINT deletes a required source. Retain the source or migrate its dependent references"
                        :warning)))))

(defun projection-view-token (analysis inputs)
  (let ((picks 0))
    (loop for arg in inputs
          do (cond ((edge-input-p arg) (incf picks))
                   ((equal "" (string-literal arg)))
                   ((and (>= picks 2)
                         (reference-choice analysis "PROJECTGEOMETRY" arg
                                           '(("SET PROJECTION DIRECTION" "_PRO" "_PROJECTION")))))
                   (t (return
                        (and (>= picks 2)
                             (reference-choice analysis "PROJECTGEOMETRY" arg
                                               '(("VIEW" "_V" "_VIEW") ("PROJECT TO VIEW" "_PROJECTTOVIEW")))
                             arg)))))))

(defun protected-section-output-p (mode destination facts)
  (cond ((equal mode "replace")
         (member destination (getf facts :protected-blocks) :test #'string-equal))
        ((equal mode "export")
         (let ((parts (export-components destination)))
           (and parts (member parts (getf facts :protected-files) :key #'export-components :test #'equalp))))))

(defun check-fillet-chains (analysis inputs facts issue)
  (loop while inputs
        do (let* ((arg (pop inputs))
                  (mode (reference-choice analysis "FILLETEDGE" arg
                                          '(("CHAIN" "_C" "_CHAIN") ("LOOP" "_L" "_LOOP")
                                            ("RADIUS" "_R" "_RADIUS")))))
             (cond ((equal mode "CHAIN")
                    (let* ((seed (pop inputs))
                           (added (rest (mesh-row seed facts :tangent-chains)))
                           (outside (intersection added (getf facts :protected-edges) :test #'equal)))
                      (when outside
                        (funcall issue "ALV-CMD-464" seed
                                 (format nil "Chain includes protected tangent edges ~{~A~^, ~}. Select permitted edges individually" outside)
                                 :warning))))
                   ((equal mode "RADIUS") (pop inputs))
                   ((not (edge-input-p arg)) (return))))))

(defun incompatible-chamfer-edge (inputs facts)
  (let ((common nil))
    (loop for pick in inputs
          while (and (name-of pick) (edge-input-p pick))
          do (let ((faces (rest (mesh-row pick facts :edge-faces))))
               (when faces
                 (setf common (if common (intersection common faces :test #'equal) faces))
                 (unless common (return pick)))))))

(defun check-surface-command (analysis target name args values facts issue)
  (when (and (target-matches-p target :autocad)
             (member name '("PLANESURF" "THICKEN") :test #'equal))
    (check-surface-retention analysis name args facts issue))
  (cond
    ((and (target-matches-p target :autocad) (equal name "PLANESURF"))
     (let ((picks (plane-object-picks analysis args)))
       (dolist (pick picks)
         (when (invalid-plane-boundary-p pick picks facts)
           (funcall issue "ALV-CMD-446" pick
                    "PLANESURF Object requires a closed planar boundary. Close the contour and check coplanarity"
                    :warning)))))
    ((equal name "EDGESURF")
     (let ((edges (surface-edge-rows args facts)))
       (when (and edges (mesh-cycle-p edges) (swapped-surface-axes-p edges facts))
         (funcall issue "ALV-CMD-449" (second args)
                  "The first curve sets M and exchanges the required mesh densities. Select the intended M edge or its opposite first"
                  :warning))
       (when (and edges (not (mesh-cycle-p edges)))
         (funcall issue "ALV-CMD-448" (first args)
                  "The four edge curves do not form one closed loop. Check endpoint connectivity before EDGESURF"
                  :warning))))
    ((and (equal name "REVSURF") (edge-input-p (second args)) (edge-input-p (third args)))
     (let ((start (command-number (fourth values)))
           (sweep (command-number (fifth values)))
           (end (getf facts :revolution-end-degrees)))
       (when (and start sweep end (not (zerop (mod start 360)))
                  (= sweep (/ (first end) (second end))))
         (funcall issue "ALV-CMD-450" (fifth args)
                  (format nil "REVSURF takes an included sweep from ~A degrees. Subtract the start from the intended end and choose the required direction" start)
                  :warning))))
    ((and (eq target :bricscad-v25) (equal name "RULESURF"))
     (dolist (pick (list (second args) (third args)))
       (when (and pick (or (selected-entity-p pick facts :closed-entities)
                           (selected-entity-p pick facts :spatial-entities)
                           (noncoplanar-axes-p (profile-segments pick facts))))
         (funcall issue "ALV-CMD-451" pick
                  "RULESURF requires open 2D boundary entities on BricsCAD V25. Select a supported open curve"
                  :warning))))
    ((and (equal name "TABSURF") (edge-input-p (second args))
          (some (lambda (key) (selected-entity-p (third args) facts key))
                '(:closed-entities :arc-entities :spline-entities :curved-entities)))
     (funcall issue "ALV-CMD-452" (third args)
              "The second TABSURF pick defines the direction. Select a line or an open polyline with distinct endpoints"
              :warning))
    ((and (target-matches-p target :autocad) (equal name "BLEND"))
     (multiple-value-bind (picks mode token) (blend-inputs analysis (rest args) facts)
       (dolist (pick picks)
         (let ((size (mesh-row pick facts :entity-sizes))
               (required (second (mesh-row pick facts :blend-lengths))))
           (when (and required (equal "length" (second size)) (/= required (third size)))
             (funcall issue "ALV-CMD-454" pick
                      (format nil "BLEND leaves source length ~D unchanged. Explicitly ~A the source to reach ~D"
                              (third size) (if (< required (third size)) "trim" "extend") required)
                      :warning))))
       (when (and picks (equal mode "tangent") (equal "smooth" (getf facts :blend-required)))
         (funcall issue "ALV-CMD-453" (or token (first args))
                  "Tangent does not ensure the required smooth continuity. Choose Smooth and verify the resulting spline"
                  :warning))))
    ((and (target-matches-p target :autocad) (equal name "PRESSPULL"))
     (check-presspull analysis (rest args) (rest values) facts issue))
    ((and (eq target :bricscad-v25) (equal name "IMPRINT"))
     (when (and (edge-input-p (second args))
                (not (eql 0 (second (mesh-row (second args) facts :planar-face-counts)))))
       (check-imprint-sources analysis (cddr args) facts issue))
     (when (eql 0 (second (mesh-row (second args) facts :planar-face-counts)))
       (funcall issue "ALV-CMD-457" (second args)
                "The imprint target has no planar face. Select a flat face or use a compatible projection operation"
                :warning)))
    ((and (equal name "PROJECTGEOMETRY")
          (nonparallel-faces-p (getf facts :projection-vectors)))
     (let ((view (projection-view-token analysis (rest args))))
       (when view
         (funcall issue "ALV-CMD-459" view
                  "The view direction differs from the required projection axis. Choose UCS or define the vector with Points"
                  :warning))))
    ((and (equal name "LIVESECTION")
          (or (eq (second values) :static-section)
              (selected-entity-p (second args) facts :static-sections)))
     (funcall issue "ALV-CMD-460" (second args)
              "SECTION creates a static 2D region. Use SECTIONPLANE for live sectioning or regenerate the region"
              :warning))
    ((and (target-matches-p target :autocad) (equal name "SECTIONPLANEJOG"))
     (let ((line (rest (mesh-row (second args) facts :section-lines)))
           (point (construction-point analysis (third args) (third values))))
       (when (and line point (= (length point) (length (first line)))
                  (not (loop for (a b) on line while b thereis (point-on-mesh-edge-p point a b))))
         (funcall issue "ALV-CMD-461" (third args)
                  "The jog point is outside the current section line. Pick a point on one of its segments"
                  :warning))))
    ((and (eq target :bricscad-v25) (equal name "SECTIONPLANETOBLOCK"))
     (let* ((row (mesh-row (second args) facts :section-outputs))
            (destination (third row)))
       (when (protected-section-output-p (second row) destination facts)
         (funcall issue "ALV-CMD-463" (second args)
                  (format nil "Section output would overwrite protected ~A. Choose an authorized destination" destination)
                  :warning)))
     (let ((scope (getf facts :section-source-scope :unknown))
           (items (rest (mesh-row (second args) facts :section-candidates))))
       (when (and (equal "all" (getf facts :section-source-mode)) (not (eq scope :unknown)))
         (let ((outside (set-difference items scope :test #'equal)))
           (when outside
             (funcall issue "ALV-CMD-462" (second args)
                      (format nil "Include all entities adds ~{~A~^, ~} outside the section scope. Select authorized geometry explicitly" outside)
                      :warning))))))
    ((and (target-matches-p target :autocad) (equal name "FILLETEDGE"))
     (check-fillet-chains analysis (rest args) facts issue))
    ((and (target-matches-p target :autocad) (equal name "CHAMFEREDGE"))
     (let ((edge (incompatible-chamfer-edge (rest args) facts)))
       (when edge
         (funcall issue "ALV-CMD-465" edge
                  "No single face contains all selected edges. Group the chamfer operations by face"
                  :warning))))
    ;; End of surface checks.
    ))
