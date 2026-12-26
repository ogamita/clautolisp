;;; AppendOuterLoop of an associative hatch of AddHatch ends the program.
;;; Seen on BricsCAD V25, V27 (Windows). Expected: the loop is added.
;;; To repeat: start BricsCAD, new drawing, (load "06-appendouterloop-of-an-associative-hatch.lsp").
(vl-load-com)
(setvar "CMDECHO" 1)
(setvar "OSMODE" 0)
(princ "\nbefore")
(setq ms (vla-get-modelspace (vla-get-activedocument (vlax-get-acad-object))))
(setq c (vla-addcircle ms (vlax-3d-point 0.0 0.0 0.0) 5.0))
(setq h (vla-addhatch ms 0 "ANSI31" :vlax-true))
(setq a (vlax-make-safearray vlax-vbobject '(0 . 0)))
(vlax-safearray-put-element a 0 c)
(vl-catch-all-apply 'vla-appendouterloop (list h a))
(princ "\nafter: BricsCAD is still there")
(princ)
