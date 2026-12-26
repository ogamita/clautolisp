;;; U after a change by program of the height of a text with a field ends the program.
;;; Seen on BricsCAD V27 (Windows). Expected: the height is as before.
;;; To repeat: start BricsCAD, new drawing, (load "11-undo-of-the-height-of-a-text-with-a-field.lsp").
(vl-load-com)
(setvar "CMDECHO" 1)
(setvar "OSMODE" 0)
(princ "\nbefore")
(setq ms (vla-get-modelspace (vla-get-activedocument (vlax-get-acad-object))))
(setq o (vla-addtext ms "%<\\AcVar Login>%" (vlax-3d-point 0.0 0.0 0.0) 2.5))
(vla-put-height o 5.0)
(command "_.U")
(princ "\nafter: BricsCAD is still there")
(princ)
