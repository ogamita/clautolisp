;;; SetXData by VLAX-INVOKE with plain lists ends the program.
;;; Seen on BricsCAD V25 (Windows). Expected: the data is set, or an error.
;;; To repeat: start BricsCAD, new drawing, (load "15-setxdata-with-lists.lsp").
(vl-load-com)
(setvar "CMDECHO" 1)
(setvar "OSMODE" 0)
(princ "\nbefore")
(regapp "REPORTAPP")
(setq ms (vla-get-modelspace (vla-get-activedocument (vlax-get-acad-object))))
(setq o (vla-addline ms (vlax-3d-point 0.0 0.0 0.0) (vlax-3d-point 10.0 0.0 0.0)))
(vl-catch-all-apply 'vlax-invoke (list o 'SetXData '(1001 1000) '("REPORTAPP" "z")))
(princ "\nafter: BricsCAD is still there")
(princ)
