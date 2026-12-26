;;; nil among the points given to LINE by COMMAND ends the program.
;;; Seen on BricsCAD V27 (Windows). Expected: the command is cancelled.
;;; To repeat: start BricsCAD, new drawing, (load "17-nil-inside-line.lsp").
(vl-load-com)
(setvar "CMDECHO" 1)
(setvar "OSMODE" 0)
(princ "\nbefore")
(command "_LINE" '(0 0) nil '(5 5) "")
(princ "\nafter: BricsCAD is still there")
(princ)
