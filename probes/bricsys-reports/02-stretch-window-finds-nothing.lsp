;;; STRETCH whose crossing window finds nothing, given by COMMAND, never comes back.
;;; Seen on BricsCAD V25, V27 (Windows). Expected: the command goes on asking for objects, or ends.
;;; To repeat: start BricsCAD, new drawing, (load "02-stretch-window-finds-nothing.lsp").
(vl-load-com)
(setvar "CMDECHO" 1)
(setvar "OSMODE" 0)
(princ "\nbefore")
(entmake '((0 . "LINE") (10 0.0 0.0 0.0) (11 10.0 0.0 0.0)))
(command "_.ZOOM" "_W" '(-10.0 -10.0) '(120.0 120.0))
(command "_.STRETCH" "_C" '(100.0 100.0) '(110.0 110.0) "" '(0.0 0.0) '(5.0 0.0))
(princ "\nafter: BricsCAD is still there")
(princ)
