;;; AddLeader with nil for the annotation crashes the LISP engine.
(vl-load-com)
(princ "\nbefore")
(setq ms (vla-get-modelspace (vla-get-activedocument (vlax-get-acad-object))))
(setq a (vlax-make-safearray vlax-vbdouble '(0 . 5)))
(vlax-safearray-fill a '(0.0 0.0 0.0 5.0 5.0 0.0))
(vl-catch-all-apply 'vla-addleader (list ms a nil acLineWithArrow))
(princ "\nafter")
(princ)
