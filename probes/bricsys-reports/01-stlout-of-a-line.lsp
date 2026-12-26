;;; STLOUT of a LINE given by COMMAND ends the program.
;;; Seen on BricsCAD V25, V27 (Windows). Expected: a message that the object is no solid.
;;; To repeat: start BricsCAD, new drawing, (load "01-stlout-of-a-line.lsp").
(vl-load-com)
(setvar "CMDECHO" 1)
(setvar "OSMODE" 0)
(princ "\nbefore")
(entmake '((0 . "LINE") (10 0.0 0.0 0.0) (11 10.0 0.0 0.0)))
(command "_.STLOUT" (entlast) "" "_Y" (strcat (getvar "TEMPPREFIX") "report.stl"))
(princ "\nafter: BricsCAD is still there")
(princ)
