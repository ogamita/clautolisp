;;; nil among the points that COMMAND gives to LINE makes BricsCAD V27 run without end.
(vl-load-com)
(princ "\nbefore")
(command "_LINE" '(0 0) nil '(5 5) "")
(princ "\nafter")
(princ)
