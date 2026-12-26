;;; VLAX-CURVE-GETPOINTATPARAM of a LEADER at its last parameter ends the program.
;;; Seen on BricsCAD V25, V27 (Windows). Expected: the last point.
;;; To repeat: start BricsCAD, new drawing, (load "09-curve-point-of-a-leader.lsp").
(vl-load-com)
(setvar "CMDECHO" 1)
(setvar "OSMODE" 0)
(princ "\nbefore")
(setq ms (vla-get-modelspace (vla-get-activedocument (vlax-get-acad-object))))
(command "_.LEADER" '(0.0 0.0) '(5.0 5.0) '(10.0 5.0) "" "" "_N")
(vl-catch-all-apply 'vlax-curve-getpointatparam (list (entlast) 2.0))
(princ "\nafter: BricsCAD is still there")
(princ)
