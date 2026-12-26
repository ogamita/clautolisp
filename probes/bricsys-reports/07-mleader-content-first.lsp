;;; MLEADER with the option Content first and two corners, given by COMMAND, ends the program.
;;; Seen on BricsCAD V25, V27 (Windows). Expected: a multileader.
;;; To repeat: start BricsCAD, new drawing, (load "07-mleader-content-first.lsp").
(vl-load-com)
(setvar "CMDECHO" 1)
(setvar "OSMODE" 0)
(princ "\nbefore")
(command "_.ZOOM" "_W" '(-10.0 -10.0) '(60.0 60.0))
(command "_.MLEADER" "_C" '(20.0 20.0) '(40.0 25.0) "TEXT" '(0.0 0.0))
(princ "\nafter: BricsCAD is still there")
(princ)
