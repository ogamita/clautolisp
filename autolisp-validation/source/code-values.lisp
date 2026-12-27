(in-package #:clautolisp.alv)

(defstruct known-list elements)

(defun code-list (items span)
  (clautolisp.autolisp-reader.internal:make-cons-object :elements items :span span))

(defun code-symbol (name span)
  (clautolisp.autolisp-reader.internal:make-symbol-object
   :canonical-name name :original-name name :span span))

(defun materialize-code (value span)
  ;; Unknown fragments invalidate the whole constructed expression.
  (let ((budget 2048))
    (labels ((convert (v depth)
               (when (or (> depth 48) (minusp (decf budget)))
                 (return-from materialize-code :unknown))
               (cond ((null v) (code-symbol "NIL" span))
                     ((known-list-p v)
                      (code-list (loop for x in (known-list-elements v)
                                       collect (convert x (1+ depth))) span))
                     ((object-span v) v)
                     (t (return-from materialize-code :unknown)))))
      (convert value 0))))

(defun code-elements (value)
  (cond ((null value) nil)
        ((known-list-p value) (known-list-elements value))
        ((proper-form-p value) (form-items value))
        (t :unknown)))

(defun transform-list (name values)
  (let* ((cons-p (equal name "CONS"))
         (parts (mapcar #'code-elements (if cons-p (rest values) values))))
    (when (or (member :unknown parts) (> (loop for p in parts sum (length p)) 2048))
      (return-from transform-list :unknown))
    (let ((result (cond (cons-p (cons (first values) (first parts)))
                        ((equal name "CAR") (return-from transform-list
                                              (literal-result (caar parts))))
                        ((equal name "CDR") (cdar parts))
                        (t (loop for part in parts append part)))))
      (when result (make-known-list :elements result)))))

(defun index-generated (analysis form origin)
  (push (list :sink (object-span origin) :source (object-span form))
        (analysis-code-origins analysis))
  (index-forms analysis (list form))
  (pop (analysis-unit-forms analysis))
  (gethash form (analysis-indexed-objects analysis)))
