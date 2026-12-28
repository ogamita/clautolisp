(in-package #:clautolisp.alv)

(defun mesh-row (arg facts key)
  (when (and (name-of arg) (edge-input-p arg))
    (assoc (name-of arg) (getf facts key) :test #'string-equal)))

(defun mesh-selection (inputs)
  (let ((end (position "" inputs :key #'string-literal :test #'equal)))
    (when end
      (values (remove-duplicates (named-selection (subseq inputs 0 (1+ end)))
                                 :key #'name-of :test #'string-equal)
              (nthcdr (1+ end) inputs)))))

(defun mesh-connected-p (items adjacent)
  (let ((pending (list (first items))) (unseen (rest items)))
    (loop for item = (pop pending) while item
          do (setf unseen (remove-if (lambda (other)
                                       (when (funcall adjacent item other)
                                         (push other pending)))
                                     unseen)))
    (null unseen)))

(defun mesh-cycle-p (edges)
  (let ((vertices (loop for edge in edges append (rest edge))))
    (and (>= (length edges) 3)
         (every (lambda (id) (= 2 (count id vertices :test #'equal))) vertices)
         (mesh-connected-p edges (lambda (a b) (intersection (rest a) (rest b) :test #'equal))))))

(defun protected-crease-p (pick facts)
  (and (selected-entity-p pick facts :existing-creases)
       (selected-entity-p pick facts :required-creases)))

(defun check-mesh-crease (analysis args values facts issue)
  (multiple-value-bind (picks tail) (mesh-selection (rest args))
    (when (and picks tail)
      (let* ((value (nth (- (length values) (length tail)) values))
             (level (or (command-number value)
                        (and (stringp value) (<= (length value) 128) (unsigned-decimal-value value)))))
        (when (and level (zerop level))
          (dolist (pick picks)
            (when (protected-crease-p pick facts)
              (funcall issue "ALV-CMD-434" pick
                       "Zero removes this required crease. Use a suitable positive level or Always"
                       :warning))))
        (when (and (equal "visual" (getf facts :crease-inspection))
                   (or (and level (plusp level))
                       (reference-choice analysis "MESHCREASE" (first tail) '(("ALWAYS" "_A" "_ALWAYS")))))
          (dolist (pick picks)
            (when (and (selected-entity-p pick facts :stored-creases)
                       (eql 0 (second (mesh-row pick facts :mesh-smoothness))))
              (funcall issue "ALV-CMD-433" pick
                       "This stored crease is invisible at smoothing level zero. Inspect its property or a smoothed representation"
                       :warning))))))))

(defun adjacent-mesh-faces-p (a b)
  (intersection (rest a) (rest b) :test #'equal))

(defun selected-mesh-faces (picks facts)
  (mapcar (lambda (pick) (mesh-row pick facts :mesh-faces)) picks))

(defun mesh-adjacent-pair (rows)
  (loop for (a . others) on rows
        for b = (find-if (lambda (other) (adjacent-mesh-faces-p a other)) others)
        when b return (list a b)))

(defun mesh-corner-p (rows facts)
  (flet ((normal (row)
           (rest (assoc (first row) (getf facts :mesh-normals) :test #'string-equal))))
    (loop for (a . others) on rows
          thereis (loop for b in others
                        thereis (and (adjacent-mesh-faces-p a b)
                                     (normal a) (normal b)
                                     (nonparallel-faces-p (list (normal a) (normal b))))))))

(defun selected-whole-meshes (inputs facts)
  (remove-if-not (lambda (pick) (selected-entity-p pick facts :whole-meshes))
                 (named-selection inputs)))

(defun check-mesh-budget (meshes facts issue)
  (dolist (cost '((:refined-faces :mesh-face-limit "faces") (:refined-bytes :mesh-byte-limit "bytes")))
    (destructuring-bind (key limit-key units) cost
      (let ((limit (getf facts limit-key)))
        (when limit
          (loop for mesh in (remove-duplicates meshes :key #'name-of :test #'string-equal)
                sum (or (second (mesh-row mesh facts key)) 0) into total
                when (> total limit)
                  do (funcall issue "ALV-CMD-439" mesh
                              (format nil "Whole mesh refinement requires at least ~D ~A, exceeding the limit of ~D. Reduce resolution or refine fewer faces"
                                      total units limit)
                              :warning)
                     (return-from check-mesh-budget)))))))

(defun check-mesh-conversion (target args facts issue)
  (dolist (pick (named-selection (rest args)))
    (when (selected-entity-p pick facts :mesh-conversions)
      (let ((analytic (selected-entity-p pick facts :analytic-mesh-reads)))
        (when (and analytic (selected-entity-p pick facts :solid-entities))
          (funcall issue "ALV-CMD-440" pick
                   "The tessellated mesh cannot preserve the exact solid representation. Retain the analytic source or validate approximation accuracy"
                   :warning))
        (when (target-matches-p target :bricscad)
          (let ((identity (and (selected-entity-p pick facts :bim-identified)
                               (selected-entity-p pick facts :identity-free-meshes)))
                (surface (and analytic (selected-entity-p pick facts :surface-entities))))
            (when (or identity surface)
              (funcall issue "ALV-CMD-445" pick
                       (cond ((and identity surface)
                              "CONVTOMESH retains BIM identity but approximates the surface. Verify identity removal and retain the analytic source")
                             (identity
                              "CONVTOMESH preserves BIM data and GUID. Verify removal separately before using a mesh without identity")
                             (t "CONVTOMESH approximates the surface. Keep the analytic source or validate tessellation for this consumer"))
                       :warning))))))))

(defun point-on-mesh-edge-p (point a b)
  ;; Recover a common segment parameter from one nonconstant coordinate.
  (let* ((delta (mapcar #'- b a))
         (i (position-if-not #'zerop delta))
         (u (and i (/ (- (nth i point) (nth i a)) (nth i delta)))))
    (and u (<= 0 u 1)
         (every (lambda (x start step) (= x (+ start (* u step)))) point a delta))))

(defun check-mesh-split (analysis args values facts issue)
  (let ((vertices (rest (mesh-row (second args) facts :mesh-boundaries))))
    (when (and vertices
               (not (reference-choice analysis "MESHSPLIT" (third args) '(("VERTEX" "_V" "_VERTEX")))))
      (loop for arg in (cddr args) for value in (cddr values) for i below 2
            for point = (construction-point analysis arg value)
            while (and point (= (length point) (length (first vertices))))
            unless (loop for (a b) on vertices
                         thereis (point-on-mesh-edge-p point a (or b (first vertices))))
              do (funcall issue "ALV-CMD-443" arg
                          "Split point lies outside the selected face edges. Pick a point on a bounded edge or use Vertex"
                          :warning)
                 (return)))))

(defun check-mesh-command (analysis name args values facts state issue)
  (cond
    ((equal name "MESHCAP")
     (let ((mode (reference-choice analysis name (second args)
                                   '(("EDGES" "_E" "_EDGES") ("CHAIN" "_C" "_CHAIN")))))
       (unless (equal mode "CHAIN")
         (multiple-value-bind (picks tail) (mesh-selection (if mode (cddr args) (rest args)))
           (let ((edges (mapcar (lambda (pick) (mesh-row pick facts :mesh-edges)) picks)))
             (when (and edges (every #'identity edges)
                        (reference-choice analysis name (first tail) '(("NO" "_N" "_NO" "N" "NO")))
                        (not (mesh-cycle-p edges)))
               (funcall issue "ALV-CMD-431" (first picks)
                        "Selected mesh edges do not form one closed loop. Resolve the gap boundary before capping"
                        :warning)))))))
    ((equal name "MESHCOLLAPSE")
     (let* ((affected (rest (mesh-row (second args) facts :mesh-collapse-effects)))
            (protected (intersection affected (getf facts :protected-mesh-features) :test #'equal)))
       (when protected
         (funcall issue "ALV-CMD-432" (second args)
                  (format nil "Collapse changes protected mesh features ~{~A~^, ~}. Select another edge or face" protected)
                  :warning))))
    ((equal name "MESHCREASE")
     (check-mesh-crease analysis args values facts issue))
    ((and (equal name "MESHEXTRUDE")
          (equal "separate" (getf facts :mesh-extrusion))
          (equal "required" (getf facts :mesh-join)))
     (multiple-value-bind (picks tail) (mesh-selection (rest args))
       (let ((pair (mesh-adjacent-pair (selected-mesh-faces picks facts))))
         (when (and tail pair)
           (funcall issue "ALV-CMD-435" (first args)
                    (format nil "Adjacent faces ~A and ~A will extrude separately. Enable joining and verify the resulting topology"
                            (first (first pair)) (first (second pair)))
                    :warning)))))
    ((equal name "MESHMERGE")
     (let* ((picks (named-selection (rest args)))
            (rows (selected-mesh-faces picks facts)))
       (when (and (rest rows) (every #'identity rows))
         (cond ((not (mesh-connected-p rows #'adjacent-mesh-faces-p))
                (funcall issue "ALV-CMD-436" (first args)
                         "The selected mesh faces form disconnected groups. Merge one edge-connected group at a time"
                         :warning))
               ((and (equal "required" (getf facts :watertight-use))
                     (member (getf facts :merge-seal) '("open" "unchecked") :test #'equal)
                     (mesh-corner-p rows facts))
                (funcall issue "ALV-CMD-437" (first args)
                         (if (equal "open" (getf facts :merge-seal))
                             "The corner merge left an open mesh. Restore a watertight boundary"
                             "The merge crosses a corner. Verify watertightness before relying on a closed mesh")
                         :warning))))))
    ((equal name "MESHREFINE")
     (let ((refined (loop for mesh in (selected-whole-meshes (rest args) facts)
                          when (selected-entity-p mesh facts :refined-meshes) collect (name-of mesh))))
       (when refined
         (setf (effect-state-facts state)
               (list :whole-meshes refined
                     :mesh-smoothness (loop for id in refined collect (list id 0))))))
     (check-mesh-budget (selected-whole-meshes (rest args) facts) facts issue)
     (dolist (mesh (selected-whole-meshes (rest args) facts))
       (let ((level (second (mesh-row mesh facts :mesh-smoothness))))
         (when (and (equal "preserve" (getf facts :mesh-baseline)) level (plusp level))
           (funcall issue "ALV-CMD-438" mesh
                    (format nil "Whole mesh refinement resets smoothing from ~D to zero. Refine faces or recompute the baseline" level)
                    :warning)))))
    ((equal name "MESHSMOOTHLESS")
     (dolist (mesh (selected-whole-meshes (rest args) facts))
       (when (eql 0 (second (mesh-row mesh facts :mesh-smoothness)))
         (funcall issue "ALV-CMD-441" mesh
                  "The mesh is at smoothing level zero. Decrease only levels of one or more"
                  :warning))))
    ((equal name "MESHSPIN")
     (let ((a (mesh-row (second args) facts :mesh-faces))
           (b (mesh-row (third args) facts :mesh-faces)))
       (when (and a b)
         (cond ((or (/= 4 (length a)) (/= 4 (length b)))
                (funcall issue "ALV-CMD-442" (if (/= 4 (length a)) (second args) (third args))
                         "MESHSPIN needs triangular faces. Split a suitable quadrilateral with MESHSPLIT Vertex first"
                         :warning))
               ((/= 1 (length (adjacent-mesh-faces-p a b)))
                (funcall issue "ALV-CMD-442" (third args)
                         "Select two different triangular faces sharing exactly one edge"
                         :warning))))))
    ((equal name "MESHSPLIT")
     (check-mesh-split analysis args values facts issue))
    ((equal name "MESHUNCREASE")
     (dolist (pick (named-selection (rest args)))
       (when (protected-crease-p pick facts)
         (funcall issue "ALV-CMD-444" pick
                  "Uncreasing this subobject removes a required sharp feature. Exclude it or validate an authorized change"
                  :warning))))
    ;; End of mesh checks.
    ))
