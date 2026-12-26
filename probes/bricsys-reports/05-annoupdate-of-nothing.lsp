;;; ANNOUPDATE with an empty selection ends the program.
;;; Seen on BricsCAD V25, V27 (Windows). Expected: the command ends.
;;; To repeat: start BricsCAD, new drawing, (load "05-annoupdate-of-nothing.lsp").
(vl-load-com)
(setvar "CMDECHO" 1)
(setvar "OSMODE" 0)
(princ "\nbefore")
(command "_.ANNOUPDATE" "")
(princ "\nafter: BricsCAD is still there")
(princ)
