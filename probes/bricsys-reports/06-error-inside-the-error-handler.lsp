;;; an error inside *error* crashes the LISP engine.
(vl-load-com)
(princ "\nbefore")
(defun *error* (m) (cdr 1))
(/ 1 0)
(princ "\nafter")
(princ)
