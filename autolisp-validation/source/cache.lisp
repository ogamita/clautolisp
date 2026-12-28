(in-package #:clautolisp.alv)

;; Caller-owned and process-local. Only immutable successful reader results
;; are shared. Always rebuild binding, invocation and policy state.
(defstruct (parse-cache (:constructor make-parse-cache (&key (capacity 128))))
  (capacity 128 :type (integer 1))
  (entries (make-hash-table :test 'equal))
  (hits 0) (misses 0))

(defun cached-read (analysis path text reader)
  (let ((cache (analysis-cache analysis)))
    (unless cache (return-from cached-read (funcall reader)))
    (let* ((entries (parse-cache-entries cache))
           (key (list (copy-seq path)
                      (clautolisp.autolisp-reader:autolisp-dialect-name (analysis-dialect analysis))))
           (entry (gethash key entries)))
      (cond ((and entry (string= (car entry) text))
             (incf (parse-cache-hits cache))
             (cdr entry))
            (t
             (incf (parse-cache-misses cache))
             (let ((result (funcall reader)))
               (when (and (null entry) (>= (hash-table-count entries) (parse-cache-capacity cache)))
                 (remhash (loop for k being the hash-keys of entries return k) entries))
               (setf (gethash key entries) (cons (copy-seq text) result))
               result))))))
