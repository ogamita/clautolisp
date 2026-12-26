;;; RECTANG with the option Area, given by COMMAND, ends the program.
;;; Seen on BricsCAD V27 (Windows). Expected: a rectangle of that area.
;;; To repeat: start BricsCAD, new drawing, (load "10-rectang-area.lsp").
(vl-load-com)
(setvar "CMDECHO" 1)
(setvar "OSMODE" 0)
(princ "\nbefore")
(command "_.RECTANG" '(0.0 0.0) "_A" 50.0 "_L" 10.0 '(20.0 20.0))
(princ "\nafter: BricsCAD is still there")
(princ)
