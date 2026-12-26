;;; VLAX-INVOKE of SetWindowToPlot with plain lists of two reals crashes the LISP engine.
(vl-load-com)
(princ "\nbefore")
(setq l (vla-get-activelayout (vla-get-activedocument (vlax-get-acad-object))))
(setq r (vl-catch-all-apply 'vlax-invoke (list l 'SetWindowToPlot '(1.0 2.0) '(41.0 32.0))))
(if (vl-catch-all-error-p r) (princ (strcat "\nerror: " (vl-catch-all-error-message r))))
(princ "\nafter")
(princ)
