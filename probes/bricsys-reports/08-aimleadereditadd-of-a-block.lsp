;;; AIMLEADEREDITADD of a multileader that shows a block ends the program.
;;; Seen on BricsCAD V25, V27 (Windows). Expected: a leader line is added.
;;; To repeat: start BricsCAD, new drawing, (load "08-aimleadereditadd-of-a-block.lsp").
(vl-load-com)
(setvar "CMDECHO" 1)
(setvar "OSMODE" 0)
(princ "\nbefore")
(entmake '((0 . "BLOCK") (2 . "MB1") (70 . 0) (10 0.0 0.0 0.0)))
(entmake '((0 . "CIRCLE") (10 0.0 0.0 0.0) (40 . 1.0)))
(entmake '((0 . "ENDBLK")))
(setq ms (vla-get-modelspace (vla-get-activedocument (vlax-get-acad-object))))
(setq a (vlax-make-safearray vlax-vbdouble '(0 . 5)))
(vlax-safearray-fill a '(0.0 0.0 0.0 10.0 5.0 0.0))
(setq m (vla-addmleader ms a 0))
(vlax-put-property m 'ContentType 1)
(vlax-put-property m 'ContentBlockName "MB1")
(command "_.AIMLEADEREDITADD" (vlax-vla-object->ename m) '(35.0 8.0 0.0) '(1.0 8.0 0.0) "")
(princ "\nafter: BricsCAD is still there")
(princ)
