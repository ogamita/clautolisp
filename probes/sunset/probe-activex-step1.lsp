;;;; probe-activex-step1.lsp -- activex-emulation-1: TextStyles, the collection and
;;;; safearray helpers, the property accessors, AcCmColor by GetInterfaceObject,
;;;; vlax-import-type-library of a missing file, and the events of the dwg, insert,
;;;; undo and Lisp reactors. The callbacks only record. For a GUI CAD. (2026-12-23)
(vl-load-com)
(setq ax-file (open okw-result-file "w") ax-log nil)
(defun ax-out (s) (write-line s ax-file))
(defun ax-show (x) (vl-prin1-to-string x))
(defun ax-try (src / r)
  (setq ax-log nil)
  (setq r (vl-catch-all-apply '(lambda () (eval (read src))) nil))
  (ax-out (strcat src " => " (if (vl-catch-all-error-p r) (strcat "ERR " (vl-catch-all-error-message r)) (ax-show r))))
  (if ax-log (ax-out (strcat "   events " (ax-show (reverse ax-log))))))
(defun ax-arg (x)
  (cond ((= (type x) 'STR) (vl-string-translate "\\" "/" (if (vl-string-search "clal" (strcase x T)) (strcat "<path>" (vl-filename-base x) (if (vl-filename-extension x) (vl-filename-extension x) "")) x)))
        ((= (type x) 'LIST) (mapcar 'ax-arg x))
        ((member (type x) '(VLA-OBJECT ENAME)) (type x))
        (t x)))
(defun ax-cb (reactor args)
  (setq ax-log (cons (list (vlr-type reactor) (vlr-current-reaction-name) (ax-arg args)) ax-log)))
(ax-out (strcat "product " (vl-princ-to-string (getvar "PRODUCT")) " " (vl-princ-to-string (getvar "ACADVER")) " " (vl-princ-to-string (getvar "_VERNUM"))))
(setvar "CMDECHO" 0)
(setq ax-app (vlax-get-acad-object) ax-doc (vla-get-activedocument ax-app) ax-ms (vla-get-modelspace ax-doc))
(entmake '((0 . "LINE") (8 . "0") (10 0.0 0.0 0.0) (11 3.0 4.0 0.0)))
(setq ax-e (entlast) ax-o (vlax-ename->vla-object ax-e))
(setq ax-sa (vlax-make-safearray vlax-vbdouble '(0 . 2)))
(vlax-safearray-fill ax-sa '(1.0 2.0 3.0))
(setq ax-s2 (vlax-make-safearray vlax-vbinteger '(0 . 1) '(0 . 1)))
(vlax-safearray-fill ax-s2 '((1 2) (3 4)))
(foreach s
  '("(vlax-property-available-p ax-doc 'TextStyles)"
    "(type (vla-get-textstyles ax-doc))"
    "(vla-get-count (vla-get-textstyles ax-doc))"
    "(setq ax-ts (vla-item (vla-get-textstyles ax-doc) 0))"
    "(mapcar '(lambda (p) (cons p (vl-catch-all-apply 'vlax-get (list ax-ts p)))) '(Name FontFile BigFontFile Height Width ObliqueAngle LastHeight TextGenerationFlag ObjectName Handle))"
    "(progn (setq ax-t2 (vla-add (vla-get-textstyles ax-doc) \"AXSTYLE\")) (mapcar '(lambda (p) (vl-catch-all-apply 'vlax-get (list ax-t2 p))) '(Name FontFile Height Width ObliqueAngle)))"
    "(entget (tblobjname \"STYLE\" \"AXSTYLE\"))"
    "(progn (vla-put-width ax-t2 0.8) (vla-put-height ax-t2 2.5) (vla-put-obliqueangle ax-t2 0.1) (cdr (entget (tblobjname \"STYLE\" \"AXSTYLE\"))))"
    "(vla-put-width ax-t2 0.0)"
    "(vla-put-fontfile ax-t2 \"no-such-font.shx\")"
    "(vla-item (vla-get-textstyles ax-doc) \"NOSUCHSTYLE\")"
    "(vla-get-activetextstyle ax-doc)"
    "(progn (vla-delete ax-t2) (tblsearch \"STYLE\" \"AXSTYLE\"))"
    "(type vle-collection->list)" "(type vla-collection->list)" "(type vle-safearray->list)"
    "(vle-collection->list (vla-get-layers ax-doc))"
    "(vla-collection->list ax-doc 'Layers)"
    "(vla-collection->list (vla-get-layers ax-doc))"
    "(vle-collection->list ax-o)"
    "(vle-safearray->list ax-sa)"
    "(vle-safearray->list ax-s2)"
    "(vle-safearray->list (vlax-make-variant ax-sa))"
    "(type getpropertyvalue)" "(type listallproperties)" "(type dumpallproperties)"
    "(getpropertyvalue ax-e \"Length\")" "(getpropertyvalue ax-e \"StartPoint\")" "(getpropertyvalue ax-e \"StartPoint/X\")"
    "(getpropertyvalue ax-e \"LayerId/Name\")" "(getpropertyvalue ax-e \"Color\")" "(getpropertyvalue ax-e \"ClassName\")"
    "(getpropertyvalue ax-e \"length\")" "(getpropertyvalue ax-e \"NoSuch\")" "(getpropertyvalue ax-o \"Length\")"
    "(setpropertyvalue ax-e \"EndPoint/X\" 6.0)" "(setpropertyvalue ax-e \"Length\" 6.0)" "(setpropertyvalue ax-e \"Color\" 1)"
    "(entget ax-e)"
    "(ispropertyvalid ax-e \"Length\")" "(ispropertyvalid ax-e \"NoSuch\")"
    "(ispropertyreadonly ax-e \"Length\")" "(ispropertyreadonly ax-e \"EndPoint/X\")" "(ispropertyreadonly ax-e \"NoSuch\")"
    "(listallproperties ax-e)"
    "(progn (setq ax-c (vla-getinterfaceobject ax-app (strcat \"AutoCAD.AcCmColor.\" (substr (getvar \"ACADVER\") 1 2)))) (type ax-c))"
    "(progn (vla-setrgb ax-c 10 20 30) (list (vla-get-red ax-c) (vla-get-green ax-c) (vla-get-blue ax-c) (vla-get-colormethod ax-c) (vla-get-colorindex ax-c)))"
    "(vlax-import-type-library :tlb-filename \"C:/no/such/file.tlb\" :methods-prefix \"axm-\" :properties-prefix \"axp-\" :constants-prefix \"axc-\")")
  (ax-try s))
(setq ax-rs nil)
(foreach r
  '((vlr-dwg-reactor :vlr-beginclose :vlr-databaseconstructed :vlr-begindwgopen :vlr-enddwgopen :vlr-dwgfileopened :vlr-beginsave :vlr-savecomplete)
    (vlr-insert-reactor :vlr-begininsert :vlr-begininsertm :vlr-otherinsert :vlr-endinsert :vlr-abortinsert)
    (vlr-undo-reactor :vlr-undosubcommandauto :vlr-undosubcommandcontrol :vlr-undosubcommandbegin :vlr-undosubcommandend :vlr-undosubcommandmark :vlr-undosubcommandback :vlr-undosubcommandnumber)
    (vlr-lisp-reactor :vlr-lispwillstart :vlr-lispended :vlr-lispcancelled)
    (vlr-command-reactor :vlr-commandwillstart :vlr-commandended))
  (setq ax-r (vl-catch-all-apply (car r) (list nil (mapcar '(lambda (e) (cons e 'ax-cb)) (cdr r)))))
  (if (vl-catch-all-error-p ax-r) (ax-out (strcat (ax-show (car r)) " ERR " (vl-catch-all-error-message ax-r)))
    (setq ax-rs (cons ax-r ax-rs))))
(entmake '((0 . "BLOCK") (2 . "AXBLOCK") (70 . 0) (10 0.0 0.0 0.0)))
(entmake '((0 . "LINE") (8 . "0") (10 0.0 0.0 0.0) (11 1.0 1.0 0.0)))
(entmake '((0 . "ENDBLK")))
(setq ax-dir (vl-filename-directory okw-result-file))
(foreach s
  '("(command \"_.INSERT\" \"AXBLOCK\" \"0,0\" 1 1 0)"
    "(progn (vla-insertblock ax-ms (vlax-3d-point 0.0 0.0 0.0) \"AXBLOCK\" 1 1 1 0) nil)"
    "(command \"_.UNDO\" \"_BE\")" "(command \"_.LINE\" \"0,0\" \"1,1\" \"\")" "(command \"_.UNDO\" \"_E\")"
    "(command \"_.UNDO\" \"_M\")" "(command \"_.LINE\" \"0,0\" \"2,1\" \"\")" "(command \"_.UNDO\" \"_B\")"
    "(command \"_.LINE\" \"0,0\" \"3,1\" \"\")" "(command \"_.UNDO\" 1)" "(command \"_.U\")"
    "(vla-startundomark ax-doc)" "(vla-endundomark ax-doc)"
    "(vla-saveas ax-doc (strcat ax-dir \"/ax-saved.dwg\"))"
    "(vla-save ax-doc)"
    "(command \"_.QSAVE\")")
  (ax-try s))
(foreach r ax-rs (vlr-remove r))
(ax-out "end")
(close ax-file)
(princ)
