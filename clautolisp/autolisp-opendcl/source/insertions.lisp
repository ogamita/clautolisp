(in-package #:clautolisp.autolisp-opendcl)

;;;; insertions.lisp -- drawing files inserted in the current drawing or attached to it,
;;;; from an event too, where the commands are not possible.

(defun current-cador ()
  (let ((host (current-evaluation-host)))
    (and (typep host 'clautolisp.cador:cador) host)))

(defun take-optional-point ()
  "A point, or NIL when something else comes."
  (let ((point (first *arguments*)))
    (when (and (consp point) (listp (cdr point)) (null (cdr (last point)))
               (<= 2 (length point) 3) (every #'realp point))
      (pop *arguments*)
      (loop for i below 3
            collect (coerce (or (nth i point) 0) 'double-float)))))

(defun take-optional-real (default)
  (if (realp (first *arguments*)) (pop *arguments*) default))

(defun take-end ()
  "The end of the arguments; one NIL may come before it."
  (when (and *arguments* (null (first *arguments*))) (pop *arguments*))
  (no-more-arguments))

(defun file-block-name (path)
  "The name of the file PATH up to its first point, as OpenDCL has it."
  (let ((base (subseq path (1+ (or (position-if (lambda (c) (find c "/\\:")) path
                                                :from-end t)
                                   -1)))))
    (subseq base 0 (position #\. base))))

(defun drawing-placed (name donep reason point rotation)
  "Insert the block NAME if DONEP; else say why it is not there."
  (cond (donep
         (and (clautolisp.cador:cador-insert-block
               (current-cador) name (or point (list 0d0 0d0 0d0)) rotation
               :attributes "")
              t))
        (t (notice "~A: ~A." *function-name* reason)
           nil)))

(define-opendcl-function "InsertBlock"
  (let* ((path (take-text))
         (point (take-optional-point))
         (rotation (if point (take-optional-real nil) nil))
         (given (if rotation (take-optional-string "") ""))
         (name (if (string= given "") (file-block-name path) given))
         (host (current-cador)))
    (take-end)
    (true-value
     (when host
       (multiple-value-bind (donep reason)
           (clautolisp.cador:cador-define-block-from-file host path name)
         (drawing-placed name donep reason point (or rotation 0)))))))

(define-opendcl-function "AttachXref"
  (let* ((path (take-text))
         (given (take-optional-string nil))
         (point (progn (unless given
                         (when (and *arguments* (null (first *arguments*)))
                           (pop *arguments*)))
                       (take-optional-point)))
         (rotation (if point (take-optional-real 0) 0))
         (name (if (member given '(nil "") :test #'equal) (file-block-name path) given))
         (host (current-cador)))
    (no-more-arguments)
    (true-value
     (when host
       (multiple-value-bind (donep reason)
           (clautolisp.cador:cador-define-external-reference host path name)
         (drawing-placed name donep reason point rotation))))))
