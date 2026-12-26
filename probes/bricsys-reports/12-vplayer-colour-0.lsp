;;; (vl-vplayer-set-color LAYER VIEWPORT 0) never comes back.
;;; Seen on BricsCAD V25, V27 (Windows). Expected: nil or an error.
;;; To repeat: start BricsCAD, new drawing, (load "12-vplayer-colour-0.lsp").
(vl-load-com)
(setvar "CMDECHO" 1)
(setvar "OSMODE" 0)
(princ "\nbefore")
(setvar "TILEMODE" 0)
(command "_.MVIEW" '(10.0 10.0) '(100.0 100.0))
(vl-catch-all-apply 'vl-vplayer-set-color (list "0" (entlast) 0))
(princ "\nafter: BricsCAD is still there")
(princ)
