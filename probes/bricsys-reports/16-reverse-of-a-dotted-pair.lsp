;;; REVERSE of a dotted pair ends the program, at once or a few evaluations later.
;;; Seen on BricsCAD V25, V26 (macOS) (Windows). Expected: an error: bad list.
;;; To repeat: start BricsCAD, new drawing, (load "16-reverse-of-a-dotted-pair.lsp").
(vl-load-com)
(setvar "CMDECHO" 1)
(setvar "OSMODE" 0)
(princ "\nbefore")
(vl-catch-all-apply 'reverse (list '(1 . 2)))
(repeat 200 (vl-catch-all-apply 'reverse (list '(1 . 2))) (reverse (list 1 2 3)) (gc))
(princ "\nafter: BricsCAD is still there")
(princ)
