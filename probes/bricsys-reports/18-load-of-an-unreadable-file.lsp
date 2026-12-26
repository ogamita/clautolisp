;;; after a LOAD that fails on the token .5, though it is caught, Documents.Add ends the program.
;;; Seen on BricsCAD V26 (macOS) (Windows). Expected: a new drawing.
;;; To repeat: start BricsCAD, new drawing, (load "18-load-of-an-unreadable-file.lsp").
(vl-load-com)
(setvar "CMDECHO" 1)
(setvar "OSMODE" 0)
(princ "\nbefore")
(setq n (strcat (getvar "TEMPPREFIX") "report-dot5.lsp"))
(setq f (open n "w"))
(write-line "(setq v .5)" f)
(close f)
(vl-catch-all-apply 'load (list n))
(vla-add (vla-get-documents (vlax-get-acad-object)))
(princ "\nafter: BricsCAD is still there")
(princ)
