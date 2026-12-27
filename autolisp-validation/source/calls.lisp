(in-package #:clautolisp.alv)

;; Ordinary, side-effect-free signatures from the corresponding Function
;; Entries in AutoLISP Spec 0.14.87. Only the strict preview seeds these.
(defparameter *strict-call-signatures*
  '(("1+" . 1) ("1-" . 1) ("ABS" . 1) ("ATOM" . 1)
    ("CAR" . 1) ("CDR" . 1) ("CONS" . 2) ("LENGTH" . 1)
    ("NULL" . 1) ("REVERSE" . 1) ("SQRT" . 1)
    ("LIST" . :variadic) ("STRLEN" . :variadic)))

(defun call-arity (target)
  (typecase target
    (definition (definition-arity target))
    (string (cdr (assoc target *strict-call-signatures* :test #'string=)))))

(defun resolve-calls (analysis)
  ;; Follow only straight-line invocations rooted in the supplied files.
  ;; A declaration can correspond to many cells, one per invocation.
  (let ((namespace (make-hash-table :test 'equal))
        (objects (analysis-indexed-objects analysis))
        (remaining 100000))
    (when (eq :strict (clautolisp.autolisp-reader:autolisp-dialect-name
                       (analysis-dialect analysis)))
      (loop for (name) in *strict-call-signatures*
            do (setf (gethash name namespace)
                     (make-abstract-cell :value name :value-known-p t))))
    (labels
        ((lookup (object frames caller)
           (let ((occurrence (gethash object objects)))
             (when occurrence
               (multiple-value-bind (cell origin)
                   (resolve-dynamic-cell (occurrence-name occurrence) frames namespace
                                         :complete-chain-p t)
                 (let ((use (make-resolution :occurrence occurrence :cell cell
                                             :origin origin :caller caller)))
                   (push use (analysis-resolutions analysis))
                   use)))))
         (sequence-of (forms frames caller)
           (dolist (form forms) (visit form frames caller)))
         (direct-call (form head args frames caller)
           (let* ((use (lookup head frames caller))
                  (cell (resolution-cell use))
                  (target (and cell (eq :namespace (resolution-origin use))
                               (abstract-cell-value cell)))
                  (arity (call-arity target)))
             (setf (resolution-target use) target)
             (cond
               ;; Unknown operators may consume unevaluated operands and
               ;; change any global, including previously known functions.
               ((null arity) (clrhash namespace))
               ((and (integerp arity) (/= arity (length args)))
                (add-finding analysis "ALV-CALL-002"
                             (format nil "~A expects ~D argument~:P, got ~D"
                                     (name-of head) arity (length args))
                             :span (object-span form))
                (when (some #'proper-form-p args) (clrhash namespace)))
               (t
                (sequence-of args frames caller)
                (when (and (typep target 'definition)
                           (eq cell (gethash (name-of head) namespace)))
                  (if (or (find target frames :key #'invocation-frame-definition)
                          (>= (length frames) 64))
                      (clrhash namespace)
                      (sequence-of (definition-body target)
                                   (cons (make-frame-for-definition target) frames)
                                   use)))))))
         (assign (symbol value frames caller)
           (visit value frames caller)
           (let ((use (lookup symbol frames caller)))
             (cond
               ((null use) (clrhash namespace))
               ((eq :frame (resolution-origin use))
                (write-abstract-cell-value (resolution-cell use) nil
                                           :known-p (named-p value "NIL")))
               (t
                ;; A new reaching write invalidates any prior callable.
                (let ((cell (make-abstract-cell :value-known-p (named-p value "NIL"))))
                  (setf (gethash (name-of symbol) namespace) cell
                        (resolution-cell use) cell
                        (resolution-origin use) :namespace))))))
         (visit (form frames caller)
           (when (minusp (decf remaining))
             (setf (analysis-incomplete-p analysis) t)
             (add-finding analysis "ALV-INPUT" "Direct call analysis limit reached"
                          :span (object-span form))
             (return-from resolve-calls nil))
           (cond
             ((name-of form) (lookup form frames caller))
             ((proper-form-p form)
              (let* ((items (form-items form)) (head (first items)) (args (rest items))
                     (definition (gethash form objects)))
                (cond
                  ((null items) nil)
                  ((null (name-of head)) (clrhash namespace))
                  ((gethash head objects) (direct-call form head args frames caller))
                  ;; A caller may also shadow a presumed core operator.
                  ((or (gethash (name-of head) namespace)
                       (resolve-dynamic-cell (name-of head) frames namespace))
                   (clrhash namespace))
                  ((named-p head "QUOTE") nil)
                  ((named-p head "PROGN") (sequence-of args frames caller))
                  ((named-p head "SETQ")
                   (loop for (symbol value) on args by #'cddr
                         do (assign symbol value frames caller)))
                  ((and definition (null frames) (eq :defun (definition-kind definition)))
                   (setf (gethash (definition-name definition) namespace)
                         (make-abstract-cell :value definition :value-known-p t)))
                  (t (clrhash namespace))))))))
      (unless (or (analysis-incomplete-p analysis) (analysis-diagnostics analysis))
        (dolist (forms (reverse (analysis-unit-forms analysis)))
          (sequence-of forms nil nil))))
    analysis))

(defun complete-index (analysis check-calls)
  (when check-calls (resolve-calls analysis))
  (setf (analysis-resolutions analysis) (nreverse (analysis-resolutions analysis))
        (analysis-unit-forms analysis) nil
        (analysis-indexed-objects analysis) nil)
  (dolist (definition (analysis-definitions analysis))
    (setf (definition-body definition) nil))
  (finish-analysis analysis))
