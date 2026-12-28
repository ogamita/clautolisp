(in-package #:clautolisp.alv)

(defparameter *analysis-limits*
  '(:max-forms 60 :max-cyclomatic 10 :max-depth 4 :max-traversals 1 :min-clone-forms 10
    :max-visits 100000 :max-effect-steps 10000 :max-check-steps 100000))

(defun advanced-option (analysis key &optional (default (getf *analysis-limits* key)))
  (let ((options (analysis-advanced analysis)))
    (if (listp options) (getf options key default) default)))

(defun source-of (span)
  (and span (clautolisp.autolisp-reader:source-span-source-name span)))

(defun structural-key (form)
  ;; Do not collapse literals or dotted tails in clone comparisons.
  (typecase form
    (clautolisp.autolisp-reader:cons-object
     (list :list (mapcar #'structural-key (form-items form))
           (structural-key (clautolisp.autolisp-reader:cons-object-tail form))))
    (clautolisp.autolisp-reader:quote-object
     (list :quote (structural-key (clautolisp.autolisp-reader:quote-object-object form))))
    (clautolisp.autolisp-reader:integer-object
     (clautolisp.autolisp-reader:integer-object-value form))
    (clautolisp.autolisp-reader:real-object
     (clautolisp.autolisp-reader:real-object-value form))
    (clautolisp.autolisp-reader:string-object (list :string (string-literal form)))
    (t (raw-symbol-name form))))

(defun measure-definition (a d clones)
  (let ((forms 0) (complexity 1) (depth 0) (traversals 0)
        (span (definition-span d)) (body (definition-body d)))
    (labels ((scan (x level loops)
               (let ((op (operator-name x)))
                 (when (and op (not (member op '("QUOTE" "DEFUN" "DEFUN-Q" "LAMBDA") :test #'equal)))
                   (incf forms)
                   (setf depth (max depth level))
                   (when (member op '("IF" "WHILE" "REPEAT" "FOREACH") :test #'equal)
                     (incf complexity))
                   (when (equal op "FOREACH") (incf loops))
                   (setf traversals (max loops traversals))
                   (dolist (arg (rest (form-items x)))
                     (if (equal op "COND")
                         (when (proper-form-p arg)
                           (unless (named-p (first (form-items arg)) "T") (incf complexity))
                           (dolist (term (form-items arg)) (scan term (1+ level) loops)))
                         (scan arg (1+ level) loops))))))
             (limit (id key actual)
               (let ((bound (advanced-option a key)))
                 (when (> actual bound)
                   (add-finding a id (format nil "~A exceeds ~A (~D > ~D)"
                                             (definition-name d) key actual bound)
                                :span span :severity :info)))))
      (dolist (x body) (scan x 1 0))
      (limit "ALV-MET-001" :max-forms forms)
      (limit "ALV-MET-002" :max-cyclomatic complexity)
      (limit "ALV-MET-003" :max-depth depth)
      (limit "ALV-MET-111" :max-traversals traversals)
      (when (>= forms (advanced-option a :min-clone-forms))
        (let* ((key (mapcar #'structural-key body)) (other (gethash key clones)))
          (if other
              (add-finding a "ALV-MET-004" (format nil "Body duplicates ~A" (definition-name other))
                           :span span :severity :info)
              (setf (gethash key clones) d))))
      (push (list :name (definition-name d) :path (source-of span) :forms forms
                  :cyclomatic complexity :depth depth :traversals traversals)
            (analysis-metrics a)))))

(defun measure-program (a)
  (let ((clones (make-hash-table :test 'equal)) (seen (make-hash-table :test 'equal)))
    (dolist (d (reverse (analysis-definitions a)))
      (measure-definition a d clones))
    (setf (analysis-metrics a) (nreverse (analysis-metrics a)))
    (dolist (r (reverse (analysis-resolutions a)))
      (let ((target (resolution-target r)) (u (resolution-occurrence r)))
        (when (definition-p target)
          (let* ((span (occurrence-span u)) (from (source-of span))
                 (to (source-of (definition-span target)))
                 (edge (list from to (definition-name target))))
            (when (and from to (not (equal from to)) (not (gethash edge seen)))
              (setf (gethash edge seen) t)
              (when (member (list (file-namestring from) (file-namestring to))
                            (advanced-option a :forbidden-edges) :test #'equal)
                (add-finding a "ALV-PROJ-005" (format nil "Forbidden dependency on ~A" to)
                             :severity :warning :span span))
              (when (advanced-option a :infer-dependencies)
                (push (list :from from :to to :via (definition-name target))
                      (analysis-dependencies a))))))))
    (setf (analysis-dependencies a) (nreverse (analysis-dependencies a)))))
