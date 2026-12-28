(in-package #:clautolisp.cador)

;;;; What the editing commands share: the pick of an object, the ends of a line.
;;;; TRIM, EXTEND and BREAK are in command-trim.lisp, FILLET and CHAMFER in command-fillet.lisp, OFFSET and
;;;; others in command-edit-options.lisp, PEDIT in command-pedit.lisp.

;;; --- Picks: (ename point), a point on an object, or a bare ename -------

(defun %take-pick (host tokens)
  "One object pick from TOKENS: (values ENTITY PICK-POINT REMAINING), or
NIL when the first token is not a pick. In a view from a side, the point is
the one of the object that the view shows there."
  (multiple-value-bind (entity point rest) (%take-pick-as-given host tokens)
    (values entity (and point (if entity (funcall '%place-as-seen host entity point) (%xy point))) rest)))

(defun %take-pick-as-given (host tokens)
  "%TAKE-PICK with the point that was given, which has its height."
  (let ((token (first tokens)))
    (cond ((%entsel-token-p token)
           (multiple-value-bind (e p) (%entsel-entity host token)
             (values e (and p (%3d p)) (rest tokens))))
          ((typep token 'clautolisp.autolisp-runtime:autolisp-ename)
           (let ((e (cador-find-entity-by-handle
                     host (clautolisp.autolisp-runtime:autolisp-ename-value token))))
             (values e nil (rest tokens))))
          ((%command-token-point token)
           (let ((p (%3d (%command-token-point token))))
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
