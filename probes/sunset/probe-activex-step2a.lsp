;;;; probe-activex-step2a.lsp -- activex-emulation-2, slice 1: the services of Document
;;;; and Application: variables, handles, SendCommand, Zoom, active objects, Limits,
;;;; PurgeAll. For a GUI CAD. No ObjectIdToObject of a made-up id: AutoCAD 2022 stops there.
;;;; (2026-12-23)
(vl-load-com)
(setq ax-file (open okw-result-file "w"))
(defun ax-out (s) (write-line s ax-file))
(defun ax-val (x / v)
  (cond ((= (type x) 'VARIANT) (list 'variant (vlax-variant-type x) (ax-val (vlax-variant-value x))))
        ((= (type x) 'SAFEARRAY) (list 'safearray (vlax-safearray-type x) (vlax-safearray->list x)))
        ((= (type x) 'VLA-OBJECT) (setq v (vl-catch-all-apply 'vlax-get (list x 'ObjectName)))
         (list 'object (if (vl-catch-all-error-p v) "?" v) (progn (setq v (vl-catch-all-apply 'vlax-get (list x 'Name))) (if (vl-catch-all-error-p v) "?" (if (= (type v) 'STR) (vl-filename-base v) v)))))
        ((= (type x) 'LIST) (if (listp (cdr x)) (mapcar 'ax-val x) x))
        ((= (type x) 'ENAME) 'ename)
        (t x)))
(defun ax-try (src / r)
  (setq r (vl-catch-all-apply '(lambda () (ax-val (eval (read src)))) nil))
  (ax-out (strcat src " => " (if (vl-catch-all-error-p r) (strcat "ERR " (vl-catch-all-error-message r)) (vl-prin1-to-string r)))))
(ax-out (strcat "product " (vl-princ-to-string (getvar "PRODUCT")) " " (vl-princ-to-string (getvar "ACADVER"))))
(setvar "CMDECHO" 0)
(setq ax-app (vlax-get-acad-object) ax-doc (vla-get-activedocument ax-app) ax-ms (vla-get-modelspace ax-doc) ax-sent nil)
(defun ax-view () (list (getvar "VIEWCTR") (getvar "VIEWSIZE")))
(foreach s
  '("(vla-getvariable ax-doc \"CLAYER\")"
    "(vla-getvariable ax-doc \"LUNITS\")"
    "(vla-getvariable ax-doc \"LTSCALE\")"
    "(vla-getvariable ax-doc \"INSBASE\")"
    "(vla-getvariable ax-doc \"LIMMAX\")"
    "(vlax-invoke ax-doc 'GetVariable \"INSBASE\")"
    "(vla-getvariable ax-doc \"NOSUCHVAR\")"
    "(vla-getvariable ax-doc 1)"
    "(vla-setvariable ax-doc \"LTSCALE\" 2.0)"
    "(vla-setvariable ax-doc \"LTSCALE\" 3)"
    "(getvar \"LTSCALE\")"
    "(vla-setvariable ax-doc \"LUNITS\" 2.0)"
    "(vla-setvariable ax-doc \"INSBASE\" (vlax-3d-point 1 2 3))"
    "(getvar \"INSBASE\")"
    "(vlax-invoke ax-doc 'SetVariable \"INSBASE\" '(4.0 5.0 6.0))"
    "(getvar \"INSBASE\")"
    "(vla-setvariable ax-doc \"INSBASE\" '(4.0 5.0 6.0))"
    "(vla-setvariable ax-doc \"CLAYER\" \"NOSUCH\")"
    "(vla-setvariable ax-doc \"ACADVER\" \"x\")"
    "(vla-setvariable ax-doc \"NOSUCHVAR\" 1)"
    "(vla-setvariable ax-doc \"LTSCALE\" \"4\")"
    "(setvar \"LTSCALE\" 1.0)"
    "(setvar \"INSBASE\" '(0 0 0))"
    "(setq ax-l (vla-addline ax-ms (vlax-3d-point 0 0 0) (vlax-3d-point 10 10 0)))"
    "(equal (vla-get-handle (vla-handletoobject ax-doc (vla-get-handle ax-l))) (vla-get-handle ax-l))"
    "(equal (vla-handletoobject ax-doc (vla-get-handle ax-l)) ax-l)"
    "(vla-handletoobject ax-doc (strcase (vla-get-handle ax-l) t))"
    "(vla-handletoobject ax-doc \"FFFFFF\")"
    "(vla-handletoobject ax-doc \"XYZ\")"
    "(vla-handletoobject ax-doc (cdr (assoc 5 (entget (tblobjname \"LAYER\" \"0\")))))"
    "(type (vla-get-objectid ax-l))"
    "(type (vla-get-ownerid ax-l))"
    "(= (vla-get-ownerid ax-l) (vla-get-objectid ax-ms))"
    "(vla-objectidtoobject ax-doc (vla-get-objectid ax-l))"
    "(vla-regen ax-doc acActiveViewport)"
    "(vla-regen ax-doc 7)"
    "(vla-zoomwindow ax-app (vlax-3d-point 0 0 0) (vlax-3d-point 10 10 0))"
    "(ax-view)"
    "(vla-zoomcenter ax-app (vlax-3d-point 3 4 0) 20.0)"
    "(ax-view)"
    "(vla-zoomscaled ax-app 2.0 acZoomScaledRelative)"
    "(ax-view)"
    "(vla-zoomscaled ax-app 2.0 acZoomScaledAbsolute)"
    "(ax-view)"
    "(vla-zoomprevious ax-app)"
    "(ax-view)"
    "(vla-zoomextents ax-app)"
    "(ax-view)"
    "(vla-zoomall ax-app)"
    "(ax-view)"
    "(getvar \"SCREENSIZE\")"
    "(vla-get-activelinetype ax-doc)"
    "(vla-put-activelinetype ax-doc (vla-item (vla-get-linetypes ax-doc) \"Continuous\"))"
    "(getvar \"CELTYPE\")"
    "(setvar \"CELTYPE\" \"ByLayer\")"
    "(vla-get-activedimstyle ax-doc)"
    "(vla-put-activedimstyle ax-doc (vla-add (vla-get-dimstyles ax-doc) \"AXD\"))"
    "(getvar \"DIMSTYLE\")"
    "(vla-get-activelayout ax-doc)"
    "(vla-get-activespace ax-doc)"
    "(vla-get-mspace ax-doc)"
    "(vla-put-activespace ax-doc acPaperSpace)"
    "(getvar \"TILEMODE\")"
    "(vla-get-mspace ax-doc)"
    "(vla-get-activelayout ax-doc)"
    "(vla-put-activelayout ax-doc (vla-item (vla-get-layouts ax-doc) \"Model\"))"
    "(list (getvar \"TILEMODE\") (getvar \"CTAB\") (vla-get-activespace ax-doc))"
    "(vla-put-activespace ax-doc 5)"
    "(vla-get-limits ax-doc)"
    "(vlax-get ax-doc 'Limits)"
    "(vlax-put ax-doc 'Limits '(1.0 2.0 30.0 40.0))"
    "(list (getvar \"LIMMIN\") (getvar \"LIMMAX\"))"
    "(vlax-put ax-doc 'Limits '(1.0 2.0 30.0))"
    "(vla-get-database ax-doc)"
    "(vla-get-count (vla-get-modelspace (vla-get-database ax-doc)))"
    "(vlax-property-available-p (vla-get-database ax-doc) 'Layers)"
    "(vlax-property-available-p (vla-get-database ax-doc) 'Name)"
    "(vlax-property-available-p (vla-get-database ax-doc) 'Limits)"
    "(vla-get-document ax-l)"
    "(equal (vla-get-document ax-l) ax-doc)"
    "(vla-get-database ax-l)"
    "(vla-get-application ax-l)"
    "(progn (vla-add (vla-get-layers ax-doc) \"AXUNUSED\") (vla-add (vla-get-textstyles ax-doc) \"AXST\") (vla-purgeall ax-doc))"
    "(list (if (tblsearch \"LAYER\" \"AXUNUSED\") 'still 'gone) (if (tblsearch \"STYLE\" \"AXST\") 'still 'gone) (if (tblsearch \"DIMSTYLE\" \"AXD\") 'still 'gone))"
    "(vla-get-width ax-doc)"
    "(vla-get-windowtitle ax-doc)"
    "(vla-get-hwnd ax-app)"
    "(vla-get-version ax-app)"
    "(vla-get-visible ax-app)"
    "(vla-get-windowstate ax-app)"
    "(vla-get-caption ax-app)"
    "(vla-listarx ax-app)"
    "(vla-get-statusid ax-app (vla-get-database ax-doc))"
    "(vla-update ax-app)"
    "(vla-getacadstate ax-app)"
    "(vlax-get (vla-getacadstate ax-app) 'IsQuiescent)"
    "(vla-get-objectname ax-doc)"
    "(vla-get-objectsnapmode ax-doc)"
    "(vla-put-objectsnapmode ax-doc :vlax-true)"
    "(getvar \"OSMODE\")"
    "(vla-get-elevationmodelspace ax-doc)"
    "(vla-put-elevationmodelspace ax-doc 2.5)"
    "(getvar \"ELEVATION\")"
    "(vla-get-elevationpaperspace ax-doc)"
    "(vla-sendcommand ax-doc \"(setq ax-sent (quote yes)) \")"
    "ax-sent"
    "(vla-postcommand ax-doc \"(setq ax-posted (quote yes)) \")"
    "ax-posted")
  (ax-try s))
(close ax-file)
(setvar "ELEVATION" 0.0)
(princ)
