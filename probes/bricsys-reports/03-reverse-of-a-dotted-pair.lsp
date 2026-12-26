;;; REVERSE of a dotted pair crashes the LISP engine.
(vl-load-com)
(princ "\nbefore")
(vl-catch-all-apply 'reverse (list '(1 . 2)))
(princ "\nafter")
(princ)
