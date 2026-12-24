(in-package #:clautolisp.cador)

;;;; What the editing commands share -- the pick of an object, the ends of a line -- and -OVERKILL.
;;;; TRIM, EXTEND and BREAK are in command-trim.lisp, FILLET and CHAMFER in command-fillet.lisp, OFFSET and
;;;; others in command-edit-options.lisp, PEDIT in command-pedit.lisp.

;;; --- Picks: (ename point), a point on an object, or a bare ename -------

(defun %take-pick (host tokens)
  "One object pick from TOKENS: (values ENTITY PICK-POINT REMAINING), or
NIL when the first token is not a pick."
  (let ((token (first tokens)))
    (cond ((%entsel-token-p token)
           (multiple-value-bind (e p) (%entsel-entity host token)
             (values e (and p (%xy p)) (rest tokens))))
          ((typep token 'clautolisp.autolisp-runtime:autolisp-ename)
           (let ((e (cador-find-entity-by-handle
                     host (clautolisp.autolisp-runtime:autolisp-ename-value token))))
             (values e nil (rest tokens))))
          ((%command-token-point token)
           (let ((p (%xy (%command-token-point token))))
             (values (%pick-entity host p) p (rest tokens))))
          ((and (stringp token) (safe-find-entity (cador-active-drawing host) token))
           (values (safe-find-entity (cador-active-drawing host) token) nil (rest tokens)))
          (t nil))))

(defun %line-ends (e)
  (values (%xy (%entity-group-value e 10)) (%xy (%entity-group-value e 11))))

(defun %set-line-ends (e a b)
  (let ((z (or (third (%entity-group-value e 10)) 0.0d0)))
    (%entity-set-group e 10 (list (first a) (second a) z))
    (%entity-set-group e 11 (list (first b) (second b) z))))

(defun %line-param (a b p)
  "The parameter of P's projection on the line A + t (B - A)."
  (let ((d (%v- b a)))
    (/ (reduce #'+ (mapcar #'* (%v- p a) d))
       (max 1d-300 (reduce #'+ (mapcar #'* d d))))))

;;; --- -OVERKILL (Express Tools): exact duplicates erased -----------------
;;; Selection, RETURN, then the options line (RETURN for the defaults).
;;; Two objects are duplicates when kind, layer and every geometry group
;;; agree; the first created is kept.
(defun %entity-signature (e)
  (cons (entity-handle-kind e)
        (loop for pair in (entity-handle-data e)
              when (and (consp pair) (integerp (car pair))
                        (or (member (car pair) '(8 62 6 40 41 42 50 51 70 90))
                            (<= 10 (car pair) 18)))
                collect (cons (car pair)
                              (if (consp (cdr pair))
                                  (mapcar (lambda (x) (if (realp x) (/ (round (* x 1d6)) 1d6) x))
                                          (cdr pair))
                                  (cdr pair))))))

(defun %cmd-overkill (host tokens)
  (multiple-value-bind (entities rest) (%command-selection host tokens)
    (loop while (equal (first rest) "") do (pop rest) (return))
    (let ((seen (make-hash-table :test #'equal)))
      (dolist (e (sort (copy-list entities) #'<
                       :key (lambda (e) (or (position (entity-handle-id e)
                                                      (reverse (clautolisp.drawing:drawing-creation-order
                                                                (cador-active-drawing host)))
                                                      :test #'equal)
                                            0))))
        (let ((sig (%entity-signature e)))
          (if (gethash sig seen)
              (%erase-entity-and-run host e)
              (setf (gethash sig seen) t)))))
    rest))

(define-cador-command '("-OVERKILL" "OVERKILL") '%cmd-overkill)
