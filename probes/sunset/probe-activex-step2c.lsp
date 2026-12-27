;;;; probe-activex-step2c.lsp -- activex-emulation-2, slice 3: Utility, but its Get...
;;;; prompts, which wait for the user. For a GUI CAD; for BricsCAD V27 without the lines of
;;;; CreateTypedArray, which sets a quoted symbol (see probe-activex-step2b.lsp). (2026-12-23)
;;;; Never AngleToString with a precision of 99: AutoCAD 2022 stopped there.
(vl-load-com)
;; each line reaches the disk before the next call: what stops the CAD is the last "?" line
(close (open okw-result-file "w"))
(defun ax-out (s / f) (setq f (open okw-result-file "a")) (write-line s f) (close f))
(defun ax-val (x / v)
  (cond ((= (type x) 'VARIANT) (list 'variant (vlax-variant-type x) (ax-val (vlax-variant-value x))))
        ((= (type x) 'SAFEARRAY) (list 'safearray (vlax-safearray-type x) (vlax-safearray->list x)))
        ((= (type x) 'VLA-OBJECT) (setq v (vl-catch-all-apply 'vlax-get (list x 'ObjectName)))
         (list 'object (if (vl-catch-all-error-p v) "?" v) (progn (setq v (vl-catch-all-apply 'vlax-get (list x 'Name))) (if (vl-catch-all-error-p v) "?" (if (= (type v) 'STR) (vl-filename-base v) v)))))
        ((= (type x) 'LIST) (if (listp (cdr x)) (mapcar 'ax-val x) x))
        ((= (type x) 'ENAME) 'ename)
        (t x)))
(defun ax-try (src / r)
  (ax-out (strcat "? " src))
  (setq r (vl-catch-all-apply '(lambda () (ax-val (eval (read src)))) nil))
  (ax-out (strcat src " => " (if (vl-catch-all-error-p r) (strcat "ERR " (vl-catch-all-error-message r)) (vl-prin1-to-string r)))))
(ax-out (strcat "product " (vl-princ-to-string (getvar "PRODUCT")) " " (vl-princ-to-string (getvar "ACADVER"))))
(setvar "CMDECHO" 0)
(setq ax-app (vlax-get-acad-object) ax-doc (vla-get-activedocument ax-app) ax-ms (vla-get-modelspace ax-doc) ax-sent nil)
(foreach s
  '("(setq ax-u (vla-get-utility ax-doc))"
    "(equal ax-u (vla-get-utility ax-doc))"
    "(vlax-get ax-u 'ObjectName)"
    "(vla-polarpoint ax-u (vlax-3d-point 1 2 3) 0.5 10.0)"
    "(vlax-invoke ax-u 'PolarPoint '(1.0 2.0 3.0) 0.5 10.0)"
    "(vla-polarpoint ax-u '(1.0 2.0 3.0) 0.5 10.0)"
    "(vla-anglefromxaxis ax-u (vlax-3d-point 0 0 0) (vlax-3d-point 1 1 5))"
    "(vla-anglefromxaxis ax-u (vlax-3d-point 0 0 0) (vlax-3d-point 1 -1 0))"
    "(vla-anglefromxaxis ax-u (vlax-3d-point 0 0 0) (vlax-3d-point 0 0 0))"
    "(vla-angletoreal ax-u \"45\" acdegrees)"
    "(vla-angletoreal ax-u \"45d30'\" acdegreeminuteseconds)"
    "(vla-angletoreal ax-u \"50g\" acgrads)"
    "(vla-angletoreal ax-u \"1.5r\" acradians)"
    "(vla-angletoreal ax-u \"N45dE\" acdegreeminuteseconds)"
    "(vla-angletoreal ax-u \"abc\" acdegrees)"
    "(vla-angletoreal ax-u \"\" acdegrees)"
    "(vla-angletoreal ax-u \"45\" 99)"
    "(vla-angletoreal ax-u \"400\" acdegrees)"
    "(vla-angletoreal ax-u \"-45\" acdegrees)"
    "(vla-angletostring ax-u 0.785398 acdegrees 4)"
    "(vla-angletostring ax-u 0.785398 acdegreeminuteseconds 4)"
    "(vla-angletostring ax-u 0.785398 acgrads 3)"
    "(vla-angletostring ax-u 0.785398 acradians 3)"
    "(vla-angletostring ax-u 0.785398 99 3)"
    "(vla-angletostring ax-u 1 acdegrees 2)"
    "(vla-distancetoreal ax-u \"17.5\" acdecimal)"
    "(vla-distancetoreal ax-u \"1.75E+01\" acscientific)"
    "(vla-distancetoreal ax-u \"1'-5.5\\\"\" acengineering)"
    "(vla-distancetoreal ax-u \"1'-5 1/2\\\"\" acarchitectural)"
    "(vla-distancetoreal ax-u \"17 1/2\" acfractional)"
    "(vla-distancetoreal ax-u \"abc\" acdecimal)"
    "(vla-distancetoreal ax-u \"\" acdecimal)"
    "(vla-distancetoreal ax-u \"17.5\" acdefaultunits)"
    "(vla-distancetoreal ax-u \"17.5\" 99)"
    "(vla-realtostring ax-u 17.5 acdecimal 3)"
    "(vla-realtostring ax-u 17.5 acscientific 3)"
    "(vla-realtostring ax-u 17.5 acengineering 3)"
    "(vla-realtostring ax-u 17.5 acarchitectural 3)"
    "(vla-realtostring ax-u 17.5 acfractional 3)"
    "(vla-realtostring ax-u 17.5 acdefaultunits 3)"
    "(vla-realtostring ax-u 17.5 99 3)"
    "(vla-realtostring ax-u 17 acdecimal 3)"
    "(vla-realtostring ax-u \"x\" acdecimal 3)"
    "(setvar \"DIMZIN\" 0)"
    "(vla-realtostring ax-u 17.5 acdecimal 3)"
    "(progn (vla-put-activeucs ax-doc (vla-add (vla-get-usercoordinatesystems ax-doc) (vlax-3d-point 1 2 0) (vlax-3d-point 1 3 0) (vlax-3d-point 0 2 0) \"AXU\")) (getvar \"UCSNAME\"))"
    "(vla-translatecoordinates ax-u (vlax-3d-point 1 0 0) acworld acucs :vlax-false)"
    "(vla-translatecoordinates ax-u (vlax-3d-point 1 0 0) acucs acworld :vlax-false)"
    "(vla-translatecoordinates ax-u (vlax-3d-point 1 0 0) acucs acworld :vlax-true)"
    "(vla-translatecoordinates ax-u (vlax-3d-point 1 0 0) acworld acdisplaydcs :vlax-false)"
    "(vla-translatecoordinates ax-u (vlax-3d-point 1 2 3) acocs acworld :vlax-false (vlax-3d-point 1 0 0))"
    "(vla-translatecoordinates ax-u (vlax-3d-point 1 2 3) acworld acocs :vlax-false (vlax-3d-point 1 0 0))"
    "(vla-translatecoordinates ax-u (vlax-3d-point 1 2 3) acocs acworld :vlax-false)"
    "(vla-translatecoordinates ax-u (vlax-3d-point 1 0 0) 99 acworld :vlax-false)"
    "(vlax-invoke ax-u 'TranslateCoordinates '(1.0 0.0 0.0) acworld acucs 0)"
    "(trans '(1.0 0.0 0.0) 0 1)"
    "(progn (command \"_.UCS\" \"_W\") (getvar \"WORLDUCS\"))"
    "(vla-prompt ax-u \"\\nhello\")"
    "(vla-prompt ax-u 1)"
    "(vla-initializeuserinput ax-u 1 \"Yes No\")"
    "(vla-initializeuserinput ax-u 1)"
    "(vla-initializeuserinput ax-u 9999 \"Yes\")"
    "(vla-initializeuserinput ax-u 0 \"\")"
    "(vla-isurl ax-u \"http://www.example.com\")"
    "(vla-isurl ax-u \"c:/a.dwg\")"
    "(progn (vla-createtypedarray ax-u 'ax-a vlax-vbdouble 1.0 2.0 3.0) ax-a)"
    "(progn (vlax-invoke-method ax-u 'CreateTypedArray 'ax-a vlax-vbinteger 1 2) ax-a)"
    "(vlax-method-applicable-p ax-u 'GetPoint)"
    "(vlax-method-applicable-p ax-u 'GetEntity)"
    "(vlax-method-applicable-p ax-u 'GetInput)"
    "(vlax-method-applicable-p ax-u 'GetObjectIdString)"
    "(vlax-method-applicable-p ax-u 'GetSubEntity)"
    "(vlax-method-applicable-p ax-u 'GetRemoteFile)"
    "(vlax-method-applicable-p ax-u 'LaunchBrowserDialog)"
    "(vlax-method-applicable-p ax-u 'Nope)"
    "(vla-getobjectidstring ax-u ax-ms :vlax-false)")
  (ax-try s))
(princ)
