;;; MVIEW given by COMMAND in the Model tab never comes back.
;;; Seen on BricsCAD V27 (Windows). Expected: a message that the command is for layouts.
;;; To repeat: start BricsCAD, new drawing, (load "13-mview-in-the-model-tab.lsp").
(vl-load-com)
(setvar "CMDECHO" 1)
(setvar "OSMODE" 0)
(princ "\nbefore")
(setvar "TILEMODE" 1)
(command "_.MVIEW" '(10.0 10.0) '(100.0 100.0))
(princ "\nafter: BricsCAD is still there")
(princ)
