;;; AddRegion of one open line ends the program.
;;; Seen on BricsCAD V25, V27 (Windows). Expected: an Automation error, as for other curves that enclose nothing.
;;; To repeat: start BricsCAD, new drawing, (load "03-addregion-of-an-open-line.lsp").
(vl-load-com)
(setvar "CMDECHO" 1)
(setvar "OSMODE" 0)
(princ "\nbefore")
(setq ms (vla-get-modelspace (vla-get-activedocument (vlax-get-acad-object))))
(setq o (vla-addline ms (vlax-3d-point 0.0 0.0 0.0) (vlax-3d-point 10.0 0.0 0.0)))
(setq a (vlax-make-safearray vlax-vbobject '(0 . 0)))
(vlax-safearray-put-element a 0 o)
(vl-catch-all-apply 'vla-addregion (list ms a))
(princ "\nafter: BricsCAD is still there")
(princ)
