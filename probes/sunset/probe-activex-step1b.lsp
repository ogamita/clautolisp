;;;; probe-activex-step1b.lsp -- activex-emulation-1, second part: the limits of
;;;; TextStyles (existing names, styles in use), the AcCmColor ProgIDs, a type library
;;;; that exists, and the other events of the undo, dwg and insert reactors. The
;;;; callbacks only record. For a GUI CAD. (2026-12-23)
(vl-load-com)
(setq ax-file (open okw-result-file "w") ax-log nil)
(defun ax-out (s) (write-line s ax-file))
(defun ax-try (src / r)
  (setq ax-log nil)
  (setq r (vl-catch-all-apply '(lambda () (eval (read src))) nil))
  (ax-out (strcat src " => " (if (vl-catch-all-error-p r) (strcat "ERR " (vl-catch-all-error-message r)) (vl-prin1-to-string r))))
  (if ax-log (ax-out (strcat "   events " (vl-prin1-to-string (reverse ax-log))))))
(defun ax-arg (x)
  (cond ((= (type x) 'STR) (if (vl-filename-directory x) (if (= (vl-filename-directory x) "") x (strcat "<path>" (vl-filename-base x) (if (vl-filename-extension x) (vl-filename-extension x) ""))) x))
        ((= (type x) 'LIST) (mapcar 'ax-arg x))
        ((member (type x) '(VLA-OBJECT ENAME)) (type x))
        (t x)))
(defun ax-cb (reactor args)
  (setq ax-log (cons (list (vlr-current-reaction-name) (ax-arg args)) ax-log)))
(defun ax-names (prefix) (acad_strlsort (vl-remove-if-not '(lambda (n) (= (strcase (substr n 1 (strlen prefix))) (strcase prefix))) (atoms-family 1))))
(defun ax-first (l n / r) (while (and l (> n 0)) (setq r (cons (car l) r) l (cdr l) n (1- n))) (reverse r))
(defun ax-import (file tag / r)
  (setq r (vl-catch-all-apply 'eval (list (list 'vlax-import-type-library :tlb-filename file :methods-prefix (strcat tag "m-") :properties-prefix (strcat tag "p-") :constants-prefix (strcat tag "c-")))))
  (ax-out (strcat "import " (vl-filename-base file) " exists " (if (findfile file) "yes" "no") " => " (if (vl-catch-all-error-p r) (strcat "ERR " (vl-catch-all-error-message r)) (vl-prin1-to-string r))
    " counts " (vl-prin1-to-string (mapcar '(lambda (k) (length (ax-names (strcat tag k)))) '("m-" "p-" "c-")))
    " some " (vl-prin1-to-string (mapcar '(lambda (k) (ax-first (ax-names (strcat tag k)) 5)) '("m-" "p-" "c-"))))))
(ax-out (strcat "product " (vl-princ-to-string (getvar "PRODUCT")) " " (vl-princ-to-string (getvar "ACADVER"))))
(setvar "CMDECHO" 0)
(setq ax-app (vlax-get-acad-object) ax-doc (vla-get-activedocument ax-app) ax-ms (vla-get-modelspace ax-doc) ax-tss (vla-get-textstyles ax-doc))
(foreach s
  '("(setq ax-t (vla-add ax-tss \"AXS\"))"
    "(progn (vla-put-height ax-t 1.0) (vla-get-height (vla-add ax-tss \"axs\")))"
    "(vla-add ax-tss \"\")"
    "(vla-delete (vla-item ax-tss \"Standard\"))"
    "(progn (entmake '((0 . \"TEXT\") (8 . \"0\") (10 0.0 0.0 0.0) (40 . 1.0) (1 . \"x\") (7 . \"AXS\"))) (vla-delete ax-t))"
    "(if (tblsearch \"STYLE\" \"AXS\") 'still 'gone)"
    "(progn (entdel (entlast)) (vla-put-activetextstyle ax-doc ax-t) (getvar \"TEXTSTYLE\"))"
    "(vla-delete ax-t)"
    "(progn (vla-put-name ax-t \"AXR\") (list (getvar \"TEXTSTYLE\") (vla-get-name ax-t) (if (tblsearch \"STYLE\" \"AXS\") 'still 'gone)))"
    "(progn (setvar \"TEXTSTYLE\" \"Standard\") (vla-delete ax-t) (if (tblsearch \"STYLE\" \"AXR\") 'still 'gone))"
    "(vla-put-obliqueangle (vla-add ax-tss \"AXS\") 2.0)"
    "(vla-put-height (vla-item ax-tss \"AXS\") -1.0)"
    "(vla-put-width (vla-item ax-tss \"AXS\") -1.0)"
    "(progn (vla-put-fontfile (vla-item ax-tss \"AXS\") \"txt.shx\") (vla-get-fontfile (vla-item ax-tss \"AXS\")))"
    "(progn (vla-put-textgenerationflag (vla-item ax-tss \"AXS\") 2) (cdr (assoc 71 (tblsearch \"STYLE\" \"AXS\"))))"
    "(vla-get-count (vla-get-dimstyles ax-doc))"
    "(progn (vla-put-name (vla-add ax-tss \"AXN\") \"AXM\") (list (if (tblsearch \"STYLE\" \"AXN\") 'still 'gone) (if (tblsearch \"STYLE\" \"AXM\") 'there 'absent)))"
    "(progn (vla-add (vla-get-layers ax-doc) \"AXL\") (entmake '((0 . \"POINT\") (8 . \"AXL\") (10 0.0 0.0 0.0))) (vla-put-name (vla-item (vla-get-layers ax-doc) \"AXL\") \"AXK\") (list (if (tblsearch \"LAYER\" \"AXL\") 'still 'gone) (if (tblsearch \"LAYER\" \"AXK\") 'there 'absent) (cdr (assoc 8 (entget (entlast))))))"
    "(vla-put-name (vla-item (vla-get-layers ax-doc) \"0\") \"AXZ\")"
    "(vlax-get (vla-item ax-tss \"AXS\") 'NoSuch)")
  (ax-try s))
(setq ax-s2 (vlax-make-safearray vlax-vbinteger '(0 . 1) '(0 . 2)))
(vlax-safearray-fill ax-s2 '((1 2 3) (4 5 6)))
(foreach s
  '("(vlax-safearray->list ax-s2)" "(vlax-variant-value (vlax-make-variant 1))"
    "(mapcar '(lambda (x) (vle-variantp x)) (list (vlax-make-variant 1) ax-s2 ax-doc 1 nil))"
    "(mapcar '(lambda (x) (vle-safearrayp x)) (list (vlax-make-variant 1) ax-s2 ax-doc 1 nil (vlax-make-variant ax-s2)))"
    "(mapcar '(lambda (x) (vle-vlaobjectp x)) (list (vlax-make-variant 1) ax-s2 ax-doc 1 nil))"
    "(vlax-put-property ax-doc 'ActiveTextStyle (vla-item ax-tss \"Standard\"))"
    "(vlax-put ax-doc 'ActiveTextStyle (vla-item ax-tss \"Standard\"))")
  (ax-try s))
(foreach p '("AutoCAD.AcCmColor" "AutoCAD.AcCmColor.16" "AutoCAD.AcCmColor.23" "AutoCAD.AcCmColor.24" "AutoCAD.AcCmColor.25" "AutoCAD.AcCmColor.26" "AutoCAD.AcCmColor.27" "AutoCAD.AcCmColor.99")
  (setq ax-r (vl-catch-all-apply 'vla-getinterfaceobject (list ax-app p)))
  (ax-out (strcat p " => " (if (vl-catch-all-error-p ax-r) (strcat "ERR " (vl-catch-all-error-message ax-r))
    (vl-prin1-to-string (list (type ax-r) (vla-get-colormethod ax-r) (vla-get-colorindex ax-r) (vl-catch-all-apply 'vlax-get (list ax-r 'Red))))))))
(ax-import "C:/Windows/System32/scrrun.dll" "ax1")
(ax-import "C:/Program Files/Common Files/Autodesk Shared/acax24enu.tlb" "ax2")
;; No import without prefixes here: scrrun's Read then replaced READ on AutoCAD 2022.
(setq ax-rs nil)
(foreach r
  '((vlr-dwg-reactor :vlr-beginclose :vlr-databaseconstructed :vlr-begindwgopen :vlr-enddwgopen :vlr-dwgfileopened :vlr-beginsave :vlr-savecomplete)
    (vlr-insert-reactor :vlr-begininsert :vlr-begininsertm :vlr-otherinsert :vlr-endinsert :vlr-abortinsert)
    (vlr-undo-reactor :vlr-undosubcommandauto :vlr-undosubcommandcontrol :vlr-undosubcommandbegin :vlr-undosubcommandend :vlr-undosubcommandmark :vlr-undosubcommandback :vlr-undosubcommandnumber)
    (vlr-lisp-reactor :vlr-lispwillstart :vlr-lispended :vlr-lispcancelled))
  (setq ax-r (vl-catch-all-apply (car r) (list nil (mapcar '(lambda (e) (cons e 'ax-cb)) (cdr r)))))
  (if (not (vl-catch-all-error-p ax-r)) (setq ax-rs (cons ax-r ax-rs))))
(setq ax-dir (vl-string-translate "\\" "/" (vl-filename-directory okw-result-file)))
(foreach s
  '("(command \"_.LINE\" \"0,0\" \"1,1\" \"\")"
    "(command \"_.UNDO\" \"_A\" \"_OFF\")" "(command \"_.UNDO\" \"_A\" \"_ON\")"
    "(command \"_.UNDO\" \"_C\" \"_O\")" "(command \"_.UNDO\" \"_C\" \"_A\")"
    "(command \"_.LINE\" \"0,0\" \"1,1\" \"\")" "(command \"_.LINE\" \"0,0\" \"1,1\" \"\")" "(command \"_.UNDO\" 2)"
    "(command \"_.UNDO\" \"_E\")"
    "(progn (command \"_.LINE\" \"0,0\" \"1,1\" \"\") (command \"_.UNDO\" \"_BE\") (command \"_.UNDO\" \"_BE\") (command \"_.UNDO\" \"_E\") (command \"_.UNDO\" \"_E\"))"
    "(command \"_.-WBLOCK\" (strcat ax-dir \"/ax-wb.dwg\") \"\" \"0,0\" (entlast) \"\")"
    "(command \"_.INSERT\" (strcat \"AXFILE=\" ax-dir \"/ax-wb.dwg\") \"0,0\" 1 1 0)"
    "(command \"_.-SAVEAS\" \"\" (strcat ax-dir \"/ax-s2.dwg\"))"
    "(command \"_.SAVEAS\" \"2018\" (strcat ax-dir \"/ax-s3.dwg\"))"
    "(vla-insertblock ax-ms (vlax-3d-point 0.0 0.0 0.0) (strcat ax-dir \"/ax-wb.dwg\") 1 1 1 0)")
  (ax-try s))
(foreach r ax-rs (vlr-remove r))
(ax-out "end")
(close ax-file)
(princ)
