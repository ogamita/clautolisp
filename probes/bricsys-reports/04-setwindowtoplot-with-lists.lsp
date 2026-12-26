;;; SetWindowToPlot by VLAX-INVOKE with plain lists ends the program.
;;; Seen on BricsCAD V25, V27 (Windows). Expected: the window is set, or an error.
;;; To repeat: start BricsCAD, new drawing, (load "04-setwindowtoplot-with-lists.lsp").
(vl-load-com)
(setvar "CMDECHO" 1)
(setvar "OSMODE" 0)
(princ "\nbefore")
(setq l (vla-get-activelayout (vla-get-activedocument (vlax-get-acad-object))))
(vl-catch-all-apply 'vlax-invoke (list l 'SetWindowToPlot '(1.0 2.0) '(41.0 32.0)))
(princ "\nafter: BricsCAD is still there")
(princ)
