;;; (vl-vplayer-set-color LAYER VIEWPORT 0) crashes BricsCAD V25.
(vl-load-com)
(princ "\nbefore")
(setvar "TILEMODE" 0)
(command "_.MVIEW" '(10.0 10.0) '(100.0 100.0))
(vl-catch-all-apply 'vl-vplayer-set-color (list "0" (entlast) 0))
(princ "\nafter")
(princ)
