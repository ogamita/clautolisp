;;; AddLeader with nil for the annotation ends the program.
;;; Seen on BricsCAD V25 (Windows). Expected: a leader without annotation, or an error.
;;; To repeat: start BricsCAD, new drawing, (load "14-addleader-without-annotation.lsp").
(vl-load-com)
(setvar "CMDECHO" 1)
(setvar "OSMODE" 0)
(princ "\nbefore")
(setq ms (vla-get-modelspace (vla-get-activedocument (vlax-get-acad-object))))
(setq a (vlax-make-safearray vlax-vbdouble '(0 . 5)))
(vlax-safearray-fill a '(0.0 0.0 0.0 5.0 5.0 0.0))
(vl-catch-all-apply 'vla-addleader (list ms a nil acLineWithArrow))
(princ "\nafter: BricsCAD is still there")
(princ)
