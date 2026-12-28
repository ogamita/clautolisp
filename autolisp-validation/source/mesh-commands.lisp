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

(defun check-mesh-command (analysis name args values facts issue)
  (declare (ignore values))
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
    ;; End of mesh checks.
    ))
