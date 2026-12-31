(in-package #:clautolisp.autolisp-builtins-core.tests)

(in-suite autolisp-builtins-core-suite)

;;;; Drawings opened through ObjectDBX: what is in them, CopyObjects between them and the active drawing, saving, their members, as
;;;; measured on AutoCAD 2022 and BricsCAD V25, 2026-12-31: probe-side-drawings.lsp, -2, -3, -5; DXF files here.

(test drawings-opened-through-objectdbx
  (let ((program "(defun id-out (og-s) (if (vl-string-search \" -> \" og-s) (og-out og-s)))
(vl-load-com)
(setvar \"CMDECHO\" 0) (setvar \"OSMODE\" 0) (setvar \"DIMZIN\" 0)
(setq id-app (vlax-get-acad-object) id-doc (vla-get-activedocument id-app) id-ms (vla-get-modelspace id-doc))
(defun id-p (idp-x) (cond ((null idp-x) \"nil\") ((= 'REAL (type idp-x)) (rtos idp-x 2 4)) ((= 'VARIANT (type idp-x)) (strcat \"#\" (id-p (vlax-variant-value idp-x))))
  ((= 'SAFEARRAY (type idp-x)) (strcat \"a\" (id-p (vl-catch-all-apply 'vlax-safearray->list (list idp-x))))) ((= 'VLA-OBJECT (type idp-x)) (strcat \"<\" (vl-princ-to-string (vl-catch-all-apply 'vla-get-objectname (list idp-x))) \">\"))
  ((= 'ENAME (type idp-x)) \"<e>\") ((= 'PICKSET (type idp-x)) (strcat \"<s \" (itoa (sslength idp-x)) \">\"))
  ((and (= 'LIST (type idp-x)) (vl-list-length idp-x)) (strcat \"(\" (apply 'strcat (mapcar '(lambda (idp-y) (strcat (id-p idp-y) \" \")) idp-x)) \")\"))
  ((= 'LIST (type idp-x)) (strcat \"(\" (id-p (car idp-x)) \" . \" (id-p (cdr idp-x)) \")\")) (T (vl-prin1-to-string idp-x))))
(setq id-n 0)
(defun id-clean (/ idc-s idc-i) (if (setq idc-s (ssget \"_X\")) (progn (setq idc-i 0) (repeat (sslength idc-s) (entdel (ssname idc-s idc-i)) (setq idc-i (1+ idc-i))))))
(defun id-t (idt-f / idt-r) (id-clean)
  (entmake '((0 . \"LINE\") (8 . \"ID-A\") (62 . 1) (10 1.0 2.0 0.0) (11 5.0 2.0 0.0))) (entmake '((0 . \"CIRCLE\") (8 . \"ID-B\") (10 3.0 3.0 0.0) (40 . 2.0)))
  (entmake '((0 . \"LWPOLYLINE\") (100 . \"AcDbEntity\") (8 . \"ID-A\") (100 . \"AcDbPolyline\") (90 . 3) (70 . 1) (10 0.0 0.0) (42 . 0.5) (10 4.0 0.0) (10 4.0 3.0)))
  (entmake '((0 . \"TEXT\") (8 . \"ID-B\") (10 1.0 1.0 0.0) (40 . 0.5) (1 . \"T-12\"))) (entmake '((0 . \"INSERT\") (8 . \"ID-A\") (66 . 1) (2 . \"ID-BL\") (10 7.0 7.0 0.0)))
  (entmake '((0 . \"ATTRIB\") (8 . \"0\") (10 7.0 8.0 0.0) (40 . 1.0) (1 . \"v1\") (2 . \"TAG1\") (70 . 0))) (entmake '((0 . \"ATTRIB\") (8 . \"0\") (10 7.0 9.0 0.0) (40 . 1.0) (1 . \"v2\") (2 . \"TAG2\") (70 . 0))) (entmake '((0 . \"SEQEND\")))
  (setq id-n (1+ id-n) id-i (ssname (ssget \"_X\" '((0 . \"INSERT\"))) 0) id-l (ssname (ssget \"_X\" '((0 . \"LINE\"))) 0) id-c (ssname (ssget \"_X\" '((0 . \"CIRCLE\"))) 0) id-pl (ssname (ssget \"_X\" '((0 . \"LWPOLYLINE\"))) 0) id-tx (ssname (ssget \"_X\" '((0 . \"TEXT\"))) 0))
  (setq idt-r (vl-catch-all-apply 'eval (list idt-f)))
  (id-out (strcat (itoa id-n) \" -> \" (if (vl-catch-all-error-p idt-r) \"ERROR\" (id-p idt-r)))))
(foreach id-x '(\"ID-A\" \"ID-B\") (entmake (list '(0 . \"LAYER\") '(100 . \"AcDbSymbolTableRecord\") '(100 . \"AcDbLayerTableRecord\") (cons 2 id-x) '(70 . 0) '(62 . 3) '(6 . \"Continuous\"))))
(entmake '((0 . \"BLOCK\") (2 . \"ID-BL\") (70 . 2) (10 0.0 0.0 0.0))) (entmake '((0 . \"CIRCLE\") (8 . \"0\") (10 0.0 0.0 0.0) (40 . 1.0)))
(entmake '((0 . \"ATTDEF\") (8 . \"0\") (10 0.0 1.0 0.0) (40 . 1.0) (1 . \"d1\") (3 . \"p1\") (2 . \"TAG1\") (70 . 0))) (entmake '((0 . \"ATTDEF\") (8 . \"0\") (10 0.0 2.0 0.0) (40 . 1.0) (1 . \"d2\") (3 . \"p2\") (2 . \"TAG2\") (70 . 0))) (entmake '((0 . \"ENDBLK\")))
(defun id-o (idn-e) (vlax-ename->vla-object idn-e))
(defun id-v (idv-l) (vlax-make-variant (vlax-safearray-fill (vlax-make-safearray vlax-vbdouble (cons 0 (1- (length idv-l)))) idv-l)))
(setq id-dir (getvar \"DWGPREFIX\") id-w1 (vl-filename-mktemp \"sdone\" nil \".dxf\") id-w2 (vl-filename-mktemp \"sdtwo\" nil \".dxf\"))
(foreach id-x (list id-w1 id-w2) (if (findfile id-x) (vl-file-delete id-x)))
(setq id-pid (strcat \"ObjectDBX.AxDbDocument.\" (if (vl-catch-all-error-p (vl-catch-all-apply 'vla-getinterfaceobject (list id-app \"ObjectDBX.AxDbDocument.25\"))) \"24\" \"25\")))
(defun id-dbx (/ idb-d) (setq idb-d (vla-getinterfaceobject id-app id-pid)) idb-d)
(defun id-op (ido-n / ido-d) (setq ido-d (id-dbx)) (vla-open ido-d ido-n) ido-d)
(defun id-names (idz-c / idz-r) (vlax-for idz-x idz-c (setq idz-r (cons (vla-get-name idz-x) idz-r))) (reverse idz-r))
(defun id-types (idz-c / idz-r) (vlax-for idz-x idz-c (setq idz-r (cons (vla-get-objectname idz-x) idz-r))) (reverse idz-r))
(defun id-sig (l) (vl-remove-if-not '(lambda (x) (wcmatch (strcase x) \"ID-*,SD-*,0\")) l))
(foreach id-f '(
 (progn (setq id-s (ssadd)) (foreach x (list id-l id-c id-pl id-tx id-i) (ssadd x id-s)) (command \"_.-WBLOCK\" id-w1 \"\" \"0,0\" id-s \"\") (list (if (findfile id-w1) \"written\") (if (entget id-l) \"still\" \"gone\")))
 (progn (setq id-d (id-op id-w1)) (list (strcase (vl-filename-base (vla-get-name id-d))) (vla-get-count (vla-get-modelspace id-d))))
 (id-types (vla-get-modelspace (id-op id-w1)))
 (id-sig (id-names (vla-get-layers (id-op id-w1))))
 (id-sig (id-names (vla-get-blocks (id-op id-w1))))
 (vla-get-count (vla-get-layouts (id-op id-w1)))
 (progn (setq id-d (id-op id-w1) id-r nil) (vlax-for x (vla-get-modelspace id-d) (if (= \"AcDbBlockReference\" (vla-get-objectname x)) (foreach a (vlax-invoke x 'getattributes) (setq id-r (cons (list (vla-get-tagstring a) (vla-get-textstring a)) id-r))))) (reverse id-r))
 (progn (setq id-d (id-op id-w1)) (vlax-for x (vla-get-modelspace id-d) (if (= \"AcDbBlockReference\" (vla-get-objectname x)) (foreach a (vlax-invoke x 'getattributes) (vla-put-textstring a \"changed\"))) (if (= \"AcDbCircle\" (vla-get-objectname x)) (vla-put-radius x 9.0)) (if (= \"AcDbText\" (vla-get-objectname x)) (vla-delete x))) (vla-saveas id-d id-w2) (if (findfile id-w2) \"saved\"))
 (progn (setq id-d (id-op id-w2) id-r nil) (vlax-for x (vla-get-modelspace id-d) (setq id-r (cons (cond ((= \"AcDbBlockReference\" (vla-get-objectname x)) (mapcar 'vla-get-textstring (vlax-invoke x 'getattributes))) ((= \"AcDbCircle\" (vla-get-objectname x)) (vla-get-radius x)) (T (vla-get-objectname x))) id-r))) (reverse id-r))
 (progn (setq id-d (id-op id-w2)) (vla-add (vla-get-layers id-d) \"SD-NEW\") (vla-put-color (vla-item (vla-get-layers id-d) \"SD-NEW\") 4) (vla-saveas id-d id-w2) (setq id-d (id-op id-w2)) (vla-get-color (vla-item (vla-get-layers id-d) \"SD-NEW\")))
 (progn (setq id-d (id-op id-w1) id-r nil) (vlax-for x (vla-get-modelspace id-d) (setq id-r (cons x id-r))) (setq id-k (vlax-invoke id-d 'copyobjects (list (last id-r)) id-ms)) (list (length id-k) (vla-get-objectname (car id-k)) (vla-get-layer (car id-k)) (cdr (assoc 0 (entget (entlast))))))
 (progn (setq id-d (id-op id-w2)) (vlax-invoke id-d 'copyobjects (list (vla-item (vla-get-layers id-d) \"SD-NEW\")) (vla-get-layers id-doc)) (cdr (assoc 62 (tblsearch \"LAYER\" \"SD-NEW\"))))
 (progn (setq id-d (id-op id-w1)) (vlax-invoke id-doc 'copyobjects (list (id-o id-l) (id-o id-c)) (vla-get-modelspace id-d)) (vla-get-count (vla-get-modelspace id-d)))
 (progn (setq id-d (id-op id-w1)) (vlax-invoke id-doc 'copyobjects (list (vla-item (vla-get-blocks id-doc) \"ID-NEWB\")) (vla-get-blocks id-d)) (id-sig (id-names (vla-get-blocks id-d))))
 (progn (setq id-k (vla-add (vla-get-blocks id-doc) (vlax-3d-point 0 0 0) \"SD-B\")) (vla-addline id-k (vlax-3d-point 0 0 0) (vlax-3d-point 1 0 0)) (setq id-d (id-op id-w1)) (vlax-invoke id-doc 'copyobjects (list id-k) (vla-get-blocks id-d)) (list (id-sig (id-names (vla-get-blocks id-d))) (vla-get-count (vla-item (vla-get-blocks id-d) \"SD-B\"))))
 (progn (setq id-d (id-op id-w1) id-r nil) (vlax-for b (vla-get-blocks id-d) (if (= :vlax-true (vla-get-islayout b)) (setq id-r (cons (vla-get-name b) id-r)))) (vl-sort id-r '<))
 (progn (setq id-d (id-op id-w1)) (list (vla-get-name (vla-get-activelayer id-d))))
 (progn (setq id-d (id-op id-w1)) (vla-get-fullname id-d))
 (progn (setq id-d (id-op id-w1)) (vla-getvariable id-d \"INSUNITS\"))
 (progn (setq id-d (id-op id-w1)) (vla-save id-d))
 (progn (setq id-d (id-op id-w1)) (vla-get-selectionsets id-d))
 (progn (setq id-d (id-op id-w1)) (vla-get-utility id-d))
 (progn (setq id-d (id-op id-w1)) (vla-close id-d))
 (progn (setq id-d (id-op id-w1)) (vla-purgeall id-d))
 (progn (setq id-d (id-op id-w1)) (vla-get-database id-d))
 (progn (setq id-d (id-op id-w1)) (vla-get-objectname (vla-handletoobject id-d (vla-get-handle (vla-item (vla-get-modelspace id-d) 0)))))
 (progn (setq id-d (id-op id-w1) id-k (vla-item (vla-get-modelspace id-d) 0)) (setq id-e (vlax-vla-object->ename id-k)) (list id-e (cdr (assoc 0 (entget id-e)))))
 (progn (setq id-d (id-op id-w1) id-k (vla-item (vla-get-modelspace id-d) 0)) (vlax-curve-getendparam id-k))
 (progn (setq id-d (id-op id-w1)) (vla-get-count (vla-get-dictionaries id-d)) T)
 (progn (setq id-d (id-op id-w1)) (vlax-ldata-put id-d \"k\" 5) (vlax-ldata-get id-d \"k\"))
 (progn (setq id-d (id-op id-w1)) (vla-addline (vla-get-modelspace id-d) (vlax-3d-point 0 0 0) (vlax-3d-point 1 1 0)) (vla-addtext (vla-get-paperspace id-d) \"p\" (vlax-3d-point 0 0 0) 1.0) (list (vla-get-count (vla-get-modelspace id-d)) (vla-get-count (vla-get-paperspace id-d))))
 (progn (setq id-d (id-dbx)) (vla-get-count (vla-get-modelspace id-d)))
 (progn (setq id-d (id-dbx)) (vla-get-name id-d))
 (progn (setq id-d (id-dbx)) (id-names (vla-get-layers id-d)))
 (progn (setq id-d (id-op id-w1)) (vla-open id-d id-w2) (strcase (vl-filename-base (vla-get-name id-d))))
 (progn (id-op (vl-filename-mktemp \"sdnone\" nil \".dxf\")))
 (progn (setq id-d (id-op id-w1)) (vlax-release-object id-d) (vlax-object-released-p id-d))
 (progn (setq id-d (id-op id-w1)) (vlax-property-available-p id-d 'ActiveLayer T))
 (progn (setq id-d (id-op id-w1)) (vla-get-objectname (vla-insertblock (vla-get-modelspace id-d) (vlax-3d-point 0 0 0) \"ID-BL\" 1 1 1 0)))
 (progn (setq id-k (vla-insertblock id-ms (vlax-3d-point 0 0 0) id-w1 1 1 1 0)) (list (strcase (vla-get-name id-k)) (vla-get-count (vla-item (vla-get-blocks id-doc) (vla-get-name id-k)))))
 (progn (command \"_.-INSERT\" (strcat \"SD-INS=\" id-w1) \"0,0\" 1 1 0) (cdr (assoc 2 (entget (entlast)))))
 (progn (setq id-d (id-op id-w1)) (vla-get-count (vla-get-registeredapplications id-d)) (id-sig (id-names (vla-get-textstyles id-d))))
 (progn (setq id-d (id-op id-w1)) (vla-get-value (vla-get-summaryinfo id-d)))
 (progn (setq id-d (id-op id-w1) id-k (vla-get-summaryinfo id-d)) (vla-put-title id-k \"tt\") (vla-get-title id-k))
)
  (id-t id-f))
(foreach id-x (list id-w1 id-w2) (id-out (strcat \"file \" (vl-prin1-to-string (if (findfile id-x) (vl-file-delete id-x))))))
(id-clean) (setvar \"CLAYER\" \"0\")"))
    (%more-group-values-give :autocad-2022 program "\"1 -> (\\\"written\\\" \\\"gone\\\" )\"
\"3 -> (\\\"AcDbLine\\\" \\\"AcDbCircle\\\" \\\"AcDbPolyline\\\" \\\"AcDbText\\\" \\\"AcDbBlockReference\\\" )\"
\"4 -> (\\\"0\\\" \\\"ID-A\\\" \\\"ID-B\\\" )\" \"5 -> (\\\"ID-BL\\\" )\" \"6 -> 2\"
\"7 -> ((\\\"TAG1\\\" \\\"v1\\\" ) (\\\"TAG2\\\" \\\"v2\\\" ) )\" \"8 -> \\\"saved\\\"\"
\"9 -> (\\\"AcDbLine\\\" 9.0000 \\\"AcDbPolyline\\\" (\\\"changed\\\" \\\"changed\\\" ) )\"
\"11 -> (1 \\\"AcDbLine\\\" \\\"ID-A\\\" \\\"LINE\\\" )\" \"13 -> 7\" \"15 -> ((\\\"ID-BL\\\" \\\"SD-B\\\" ) 1 )\"
\"16 -> (\\\"*Model_Space\\\" \\\"*Paper_Space\\\" )\" \"26 -> \\\"AcDbLine\\\"\" \"27 -> (<e> \\\"LINE\\\" )\"
\"28 -> 4.0000\" \"29 -> T\" \"31 -> (6 1 )\" \"32 -> 0\" \"33 -> \\\"\\\"\" \"34 -> (\\\"0\\\" )\" \"37 -> T\" \"38 -> nil\"
\"39 -> \\\"AcDbBlockReference\\\"\" \"41 -> \\\"SD-INS\\\"\" \"42 -> nil\" \"44 -> \\\"tt\\\"\"")
    (%more-group-values-give :bricscad-v25 program "\"1 -> (\\\"written\\\" \\\"gone\\\" )\"
\"3 -> (\\\"AcDbLine\\\" \\\"AcDbCircle\\\" \\\"AcDbPolyline\\\" \\\"AcDbText\\\" \\\"AcDbBlockReference\\\" )\"
\"4 -> (\\\"0\\\" \\\"ID-A\\\" \\\"ID-B\\\" )\" \"5 -> (\\\"ID-BL\\\" )\" \"6 -> 2\"
\"7 -> ((\\\"TAG1\\\" \\\"v1\\\" ) (\\\"TAG2\\\" \\\"v2\\\" ) )\" \"8 -> \\\"saved\\\"\"
\"9 -> (\\\"AcDbLine\\\" 9.0000 \\\"AcDbPolyline\\\" (\\\"changed\\\" \\\"changed\\\" ) )\" \"10 -> 4\"
\"11 -> (1 \\\"AcDbLine\\\" \\\"ID-A\\\" \\\"LINE\\\" )\" \"12 -> 4\" \"13 -> 7\" \"15 -> ((\\\"ID-BL\\\" \\\"SD-B\\\" ) 1 )\"
\"16 -> (\\\"*Model_Space\\\" \\\"*Paper_Space\\\" )\" \"20 -> nil\" \"26 -> \\\"AcDbLine\\\"\" \"27 -> (<e> \\\"LINE\\\" )\"
\"28 -> 4.0000\" \"29 -> T\" \"31 -> (6 1 )\" \"32 -> 0\" \"33 -> \\\"\\\"\" \"34 -> (\\\"0\\\" )\" \"37 -> T\" \"38 -> nil\"
\"39 -> \\\"AcDbBlockReference\\\"\" \"41 -> \\\"SD-INS\\\"\" \"42 -> nil\" \"44 -> \\\"tt\\\"\"")))

(test copies-between-two-drawings
  (let ((program "(defun id-out (og-s) (if (vl-string-search \" -> \" og-s) (og-out og-s)))
(vl-load-com)
(setvar \"CMDECHO\" 0) (setvar \"OSMODE\" 0) (setvar \"DIMZIN\" 0)
(setq id-app (vlax-get-acad-object) id-doc (vla-get-activedocument id-app) id-ms (vla-get-modelspace id-doc))
(defun id-p (idp-x) (cond ((null idp-x) \"nil\") ((= 'REAL (type idp-x)) (rtos idp-x 2 4)) ((= 'VARIANT (type idp-x)) (strcat \"#\" (id-p (vlax-variant-value idp-x))))
  ((= 'SAFEARRAY (type idp-x)) (strcat \"a\" (id-p (vl-catch-all-apply 'vlax-safearray->list (list idp-x))))) ((= 'VLA-OBJECT (type idp-x)) (strcat \"<\" (vl-princ-to-string (vl-catch-all-apply 'vla-get-objectname (list idp-x))) \">\"))
  ((= 'ENAME (type idp-x)) \"<e>\") ((= 'PICKSET (type idp-x)) (strcat \"<s \" (itoa (sslength idp-x)) \">\"))
  ((and (= 'LIST (type idp-x)) (vl-list-length idp-x)) (strcat \"(\" (apply 'strcat (mapcar '(lambda (idp-y) (strcat (id-p idp-y) \" \")) idp-x)) \")\"))
  ((= 'LIST (type idp-x)) (strcat \"(\" (id-p (car idp-x)) \" . \" (id-p (cdr idp-x)) \")\")) (T (vl-prin1-to-string idp-x))))
(setq id-n 0)
(defun id-clean (/ idc-s idc-i) (if (setq idc-s (ssget \"_X\")) (progn (setq idc-i 0) (repeat (sslength idc-s) (entdel (ssname idc-s idc-i)) (setq idc-i (1+ idc-i))))))
(defun id-t (idt-f / idt-r) (id-clean)
  (entmake '((0 . \"LINE\") (8 . \"ID-A\") (62 . 1) (10 1.0 2.0 0.0) (11 5.0 2.0 0.0))) (entmake '((0 . \"CIRCLE\") (8 . \"ID-B\") (10 3.0 3.0 0.0) (40 . 2.0)))
  (entmake '((0 . \"LWPOLYLINE\") (100 . \"AcDbEntity\") (8 . \"ID-A\") (100 . \"AcDbPolyline\") (90 . 3) (70 . 1) (10 0.0 0.0) (42 . 0.5) (10 4.0 0.0) (10 4.0 3.0)))
  (entmake '((0 . \"TEXT\") (8 . \"ID-B\") (10 1.0 1.0 0.0) (40 . 0.5) (1 . \"T-12\"))) (entmake '((0 . \"INSERT\") (8 . \"ID-A\") (66 . 1) (2 . \"ID-BL\") (10 7.0 7.0 0.0)))
  (entmake '((0 . \"ATTRIB\") (8 . \"0\") (10 7.0 8.0 0.0) (40 . 1.0) (1 . \"v1\") (2 . \"TAG1\") (70 . 0))) (entmake '((0 . \"ATTRIB\") (8 . \"0\") (10 7.0 9.0 0.0) (40 . 1.0) (1 . \"v2\") (2 . \"TAG2\") (70 . 0))) (entmake '((0 . \"SEQEND\")))
  (setq id-n (1+ id-n) id-i (ssname (ssget \"_X\" '((0 . \"INSERT\"))) 0) id-l (ssname (ssget \"_X\" '((0 . \"LINE\"))) 0) id-c (ssname (ssget \"_X\" '((0 . \"CIRCLE\"))) 0) id-pl (ssname (ssget \"_X\" '((0 . \"LWPOLYLINE\"))) 0) id-tx (ssname (ssget \"_X\" '((0 . \"TEXT\"))) 0))
  (setq idt-r (vl-catch-all-apply 'eval (list idt-f)))
  (id-out (strcat (itoa id-n) \" -> \" (if (vl-catch-all-error-p idt-r) \"ERROR\" (id-p idt-r)))))
(foreach id-x '(\"ID-A\" \"ID-B\") (entmake (list '(0 . \"LAYER\") '(100 . \"AcDbSymbolTableRecord\") '(100 . \"AcDbLayerTableRecord\") (cons 2 id-x) '(70 . 0) '(62 . 3) '(6 . \"Continuous\"))))
(entmake '((0 . \"BLOCK\") (2 . \"ID-BL\") (70 . 2) (10 0.0 0.0 0.0))) (entmake '((0 . \"CIRCLE\") (8 . \"0\") (10 0.0 0.0 0.0) (40 . 1.0)))
(entmake '((0 . \"ATTDEF\") (8 . \"0\") (10 0.0 1.0 0.0) (40 . 1.0) (1 . \"d1\") (3 . \"p1\") (2 . \"TAG1\") (70 . 0))) (entmake '((0 . \"ATTDEF\") (8 . \"0\") (10 0.0 2.0 0.0) (40 . 1.0) (1 . \"d2\") (3 . \"p2\") (2 . \"TAG2\") (70 . 0))) (entmake '((0 . \"ENDBLK\")))
(defun id-o (idn-e) (vlax-ename->vla-object idn-e))
(defun id-v (idv-l) (vlax-make-variant (vlax-safearray-fill (vlax-make-safearray vlax-vbdouble (cons 0 (1- (length idv-l)))) idv-l)))
(setq id-dir (getvar \"DWGPREFIX\") id-w1 (vl-filename-mktemp \"seone\" nil \".dxf\") id-w2 (vl-filename-mktemp \"setwo\" nil \".dxf\"))
(foreach id-x (list id-w1 id-w2) (if (findfile id-x) (vl-file-delete id-x)))
(setq id-pid (strcat \"ObjectDBX.AxDbDocument.\" (if (vl-catch-all-error-p (vl-catch-all-apply 'vla-getinterfaceobject (list id-app \"ObjectDBX.AxDbDocument.25\"))) \"24\" \"25\")))
(defun id-dbx (/ idb-d) (setq idb-d (vla-getinterfaceobject id-app id-pid)) idb-d)
(defun id-op (ido-n / ido-d) (setq ido-d (id-dbx)) (vla-open ido-d ido-n) ido-d)
(defun id-names (idz-c / idz-r) (vlax-for idz-x idz-c (setq idz-r (cons (vla-get-name idz-x) idz-r))) (reverse idz-r))
(defun id-types (idz-c / idz-r) (vlax-for idz-x idz-c (setq idz-r (cons (vla-get-objectname idz-x) idz-r))) (reverse idz-r))
(defun id-sig (l) (vl-remove-if-not '(lambda (x) (wcmatch (strcase x) \"ID-*,SD-*,0\")) l))
(defun id-g (idg-c idg-e) (cdr (assoc idg-c (entget idg-e))))
(defun id-lt (n l) (entmake (list '(0 . \"LTYPE\") '(100 . \"AcDbSymbolTableRecord\") '(100 . \"AcDbLinetypeTableRecord\") (cons 2 n) '(70 . 0) (cons 3 n) '(72 . 65) '(73 . 2) (cons 40 (* 2.0 l)) (cons 49 l) '(74 . 0) (cons 49 (- l)) '(74 . 0))))
(id-lt \"SE-LT\" 1.0)
(entmake '((0 . \"STYLE\") (100 . \"AcDbSymbolTableRecord\") (100 . \"AcDbTextStyleTableRecord\") (2 . \"SE-ST\") (70 . 0) (40 . 0.0) (41 . 0.7) (50 . 0.0) (71 . 0) (42 . 2.5) (3 . \"txt\") (4 . \"\")))
(entmake '((0 . \"LAYER\") (100 . \"AcDbSymbolTableRecord\") (100 . \"AcDbLayerTableRecord\") (2 . \"SE-LA\") (70 . 0) (62 . 5) (6 . \"SE-LT\")))
(entmake '((0 . \"BLOCK\") (2 . \"SE-IN\") (70 . 0) (10 0.0 0.0 0.0))) (entmake '((0 . \"LINE\") (8 . \"SE-LA\") (10 0.0 0.0 0.0) (11 1.0 0.0 0.0))) (entmake '((0 . \"ENDBLK\") (8 . \"0\")))
(entmake '((0 . \"BLOCK\") (2 . \"SE-OUT\") (70 . 0) (10 0.0 0.0 0.0))) (entmake '((0 . \"INSERT\") (8 . \"0\") (2 . \"SE-IN\") (10 2.0 0.0 0.0))) (entmake '((0 . \"TEXT\") (8 . \"0\") (7 . \"SE-ST\") (10 0.0 0.0 0.0) (40 . 1.0) (1 . \"in\"))) (entmake '((0 . \"ENDBLK\") (8 . \"0\")))
(id-clean)
(entmake '((0 . \"LINE\") (8 . \"SE-LA\") (10 0.0 0.0 0.0) (11 1.0 1.0 0.0))) (entmake '((0 . \"TEXT\") (8 . \"0\") (7 . \"SE-ST\") (10 5.0 0.0 0.0) (40 . 1.0) (1 . \"txt\")))
(entmake '((0 . \"INSERT\") (8 . \"SE-LA\") (2 . \"SE-OUT\") (10 9.0 0.0 0.0)))
(entmake '((0 . \"POLYLINE\") (8 . \"SE-LA\") (66 . 1) (10 0.0 0.0 0.0) (70 . 0))) (entmake '((0 . \"VERTEX\") (8 . \"SE-LA\") (10 0.0 0.0 0.0))) (entmake '((0 . \"VERTEX\") (8 . \"SE-LA\") (10 3.0 4.0 0.0))) (entmake '((0 . \"SEQEND\") (8 . \"SE-LA\")))
(entmake '((0 . \"INSERT\") (8 . \"ID-A\") (66 . 1) (2 . \"ID-BL\") (10 7.0 7.0 0.0))) (entmake '((0 . \"ATTRIB\") (8 . \"0\") (10 7.0 8.0 0.0) (40 . 1.0) (1 . \"w1\") (2 . \"TAG1\") (70 . 0))) (entmake '((0 . \"SEQEND\") (8 . \"0\")))
(command \"_.-WBLOCK\" id-w1 \"\" \"0,0\" (ssget \"_X\") \"\")
(id-clean)
(setq id-la (vla-item (vla-get-layers id-doc) \"SE-LA\")) (vl-catch-all-apply 'vla-put-linetype (list id-la \"Continuous\")) (vla-put-color id-la 1)
(defun id-drop () (id-clean) (foreach idd-n '(\"SE-OUT\" \"SE-IN\") (vl-catch-all-apply '(lambda () (vla-delete (vla-item (vla-get-blocks id-doc) idd-n)))))
 (vl-catch-all-apply '(lambda () (vla-delete (vla-item (vla-get-textstyles id-doc) \"SE-ST\")))) (vl-catch-all-apply '(lambda () (vla-delete (vla-item (vla-get-linetypes id-doc) \"SE-LT\")))))
(defun id-here () (mapcar '(lambda (idh-p) (if (tblsearch (car idh-p) (cdr idh-p)) 1 0)) '((\"BLOCK\" . \"SE-OUT\") (\"BLOCK\" . \"SE-IN\") (\"STYLE\" . \"SE-ST\") (\"LTYPE\" . \"SE-LT\") (\"LAYER\" . \"SE-LA\"))))
(defun id-of (ido-d ido-n / ido-r) (vlax-for ido-x (vla-get-modelspace ido-d) (if (= ido-n (vla-get-objectname ido-x)) (setq ido-r ido-x))) ido-r)
(defun id-last () (vlax-vla-object->ename (vla-item id-ms (1- (vla-get-count id-ms)))))
(defun id-er (ide-x) (if (vl-catch-all-error-p ide-x) \"ERROR\" ide-x))
(defun id-try (idt-o idt-l idt-w) (id-er (vl-catch-all-apply 'vlax-invoke (list idt-o 'copyobjects idt-l idt-w))))
(foreach id-f '(
 (progn (id-drop) (id-here))
 (progn (setq id-d (id-op id-w1)) (id-types (vla-get-modelspace id-d)))
 (progn (id-drop) (setq id-d (id-op id-w1) id-k (id-try id-d (list (id-of id-d \"AcDbLine\")) id-ms)) (list (type id-k) (id-here) (id-g 8 (id-last)) (id-g 10 (id-last)) (id-g 11 (id-last))))
 (cdr (assoc 62 (tblsearch \"LAYER\" \"SE-LA\")))
 (cdr (assoc 6 (tblsearch \"LAYER\" \"SE-LA\")))
 (progn (id-drop) (setq id-d (id-op id-w1) id-k (id-try id-d (list (id-of id-d \"AcDbText\")) id-ms)) (list (type id-k) (id-here) (id-g 7 (id-last)) (cdr (assoc 41 (tblsearch \"STYLE\" \"SE-ST\")))))
 (progn (id-drop) (setq id-d (id-op id-w1) id-k (id-try id-d (list (vla-item (vla-get-modelspace id-d) 2)) id-ms)) (list (type id-k) (id-here) (id-g 2 (id-last)) (id-types (vla-item (vla-get-blocks id-doc) \"SE-OUT\"))))
 (progn (id-drop) (setq id-d (id-op id-w1) id-k (id-try id-d (list (id-of id-d \"AcDb2dPolyline\")) id-ms)) (list (type id-k) (id-g 0 (id-last)) (id-g 0 (entnext (id-last))) (id-g 10 (entnext (entnext (id-last)))) (id-g 0 (entnext (entnext (entnext (id-last)))))))
 (progn (id-drop) (setq id-d (id-op id-w1) id-k (id-try id-d (list (id-of id-d \"AcDbBlockReference\")) id-ms)) (list (type id-k) (id-g 2 (id-last)) (id-g 66 (id-last)) (id-g 1 (entnext (id-last))) (mapcar 'vla-get-textstring (vlax-invoke (vlax-ename->vla-object (id-last)) 'getattributes))))
 (progn (id-drop) (setq id-d (id-op id-w1) id-r nil) (vlax-for x (vla-get-modelspace id-d) (setq id-r (cons x id-r))) (setq id-k (id-try id-d (reverse id-r) id-ms)) (list (mapcar 'vla-get-objectname id-k) (id-here) (id-types id-ms)))
 (progn (id-drop) (setq id-d (id-op id-w1) id-r nil) (vlax-for x (vla-get-modelspace id-d) (setq id-r (cons x id-r))) (setq id-k (id-try id-d id-r id-ms)) (list (mapcar 'vla-get-objectname id-k) (id-types id-ms)))
 (progn (id-drop) (setq id-d (id-op id-w1) id-k (id-try id-d (list (vla-item (vla-get-blocks id-d) \"SE-OUT\")) (vla-get-blocks id-doc))) (list (mapcar 'vla-get-name id-k) (id-here) (vla-get-count (vla-item (vla-get-blocks id-doc) \"SE-OUT\"))))
 (progn (id-drop) (setq id-d (id-op id-w1) id-k (id-try id-d (list (vla-item (vla-get-textstyles id-d) \"SE-ST\")) (vla-get-textstyles id-doc))) (list (mapcar 'vla-get-name id-k) (id-here)))
 (progn (id-drop) (setq id-d (id-op id-w1) id-k (id-try id-d (list (vla-item (vla-get-linetypes id-d) \"SE-LT\")) (vla-get-linetypes id-doc))) (list (mapcar 'vla-get-name id-k) (id-here) (cdr (assoc 40 (tblsearch \"LTYPE\" \"SE-LT\")))))
 (progn (id-drop) (setq id-d (id-op id-w1) id-k (id-try id-d (list (vla-item (vla-get-layers id-d) \"SE-LA\")) (vla-get-layers id-doc))) (list (if (listp id-k) (mapcar 'vla-get-name id-k) id-k) (if (listp id-k) (mapcar 'vla-get-color id-k)) (id-here) (cdr (assoc 62 (tblsearch \"LAYER\" \"SE-LA\")))))
 (progn (setq id-d (id-op id-w1)) (vla-add (vla-get-layers id-d) \"SE-NEW1\") (vla-put-color (vla-item (vla-get-layers id-d) \"SE-NEW1\") 4) (vla-put-linetype (vla-item (vla-get-layers id-d) \"SE-NEW1\") \"SE-LT\") (id-drop) (setq id-k (id-try id-d (list (vla-item (vla-get-layers id-d) \"SE-NEW1\")) (vla-get-layers id-doc))) (list (if (listp id-k) (mapcar 'vla-get-linetype id-k) id-k) (id-here)))
 (progn (setq id-d (id-op id-w1)) (vla-add (vla-get-dimstyles id-d) \"SE-DS\") (setq id-k (id-try id-d (list (vla-item (vla-get-dimstyles id-d) \"SE-DS\")) (vla-get-dimstyles id-doc))) (list (if (listp id-k) (mapcar 'vla-get-name id-k) id-k) (if (tblsearch \"DIMSTYLE\" \"SE-DS\") 1 0)))
 (progn (setq id-d (id-op id-w1)) (id-try id-d (list (id-of id-d \"AcDbLine\")) (vla-get-layers id-doc)))
 (progn (setq id-d (id-op id-w1)) (id-try id-d (list (vla-item (vla-get-layers id-d) \"SE-LA\")) id-ms))
 (progn (setq id-d (id-op id-w1)) (id-try id-d (list (vla-item (vla-get-layers id-d) \"SE-LA\")) (vla-get-blocks id-doc)))
 (progn (setq id-d (id-op id-w1)) (id-try id-doc (list (id-of id-d \"AcDbLine\")) id-ms))
 (progn (setq id-d (id-op id-w1)) (id-er (vl-catch-all-apply 'vlax-invoke (list id-d 'copyobjects (list (id-of id-d \"AcDbLine\"))))) (vla-get-count (vla-get-modelspace id-d)))
 (progn (setq id-d (id-op id-w1)) (id-try id-d (list (id-of id-d \"AcDbLine\")) (vla-get-paperspace id-doc)))
 (progn (setq id-d (id-op id-w1)) (id-try id-d (list (id-of id-d \"AcDbLine\")) (vla-item (vla-get-blocks id-doc) \"ID-BL\")) (id-types (vla-item (vla-get-blocks id-doc) \"ID-BL\")))
 (progn (setq id-d (id-op id-w1) id-e (id-op id-w1)) (list (type (id-try id-d (list (id-of id-d \"AcDbLine\")) (vla-get-modelspace id-e))) (vla-get-count (vla-get-modelspace id-e)) (vla-get-count (vla-get-modelspace id-d))))
 (progn (setq id-d (id-dbx)) (id-try id-doc (list (id-o id-l) (id-o id-i)) (vla-get-modelspace id-d)) (list (id-types (vla-get-modelspace id-d)) (id-sig (id-names (vla-get-layers id-d))) (id-sig (id-names (vla-get-blocks id-d)))))
 (progn (setq id-d (id-dbx)) (id-try id-doc (list (id-o id-l) (id-o id-i)) (vla-get-modelspace id-d)) (vla-saveas id-d id-w2) (setq id-d (id-op id-w2)) (list (id-types (vla-get-modelspace id-d)) (mapcar 'vla-get-textstring (vlax-invoke (vla-item (vla-get-modelspace id-d) 1) 'getattributes))))
 (progn (setq id-d (id-op id-w1) id-pr nil) (vl-catch-all-apply 'vlax-invoke-method (list id-d 'copyobjects (vlax-make-variant (vlax-safearray-fill (vlax-make-safearray vlax-vbobject '(0 . 0)) (list (id-of id-d \"AcDbLine\")))) id-ms 'id-pr)) (list (vla-get-count id-ms) (type id-pr) (if id-pr (length (vlax-safearray->list (if (= 'VARIANT (type id-pr)) (vlax-variant-value id-pr) id-pr))))))
 (progn (vlax-ldata-put id-l \"k\" 5) (vla-getextensiondictionary (id-o id-l)) (setq id-d (id-op id-w1) id-k (id-try id-doc (list (id-o id-l)) (vla-get-modelspace id-d))) (list (type id-k) (id-er (vl-catch-all-apply '(lambda () (vla-get-hasextensiondictionary (car id-k)))))))
 (progn (regapp \"SE-APP\") (entmod (append (entget id-l) '((-3 (\"SE-APP\" (1000 . \"x\"))))))  (setq id-d (id-op id-w1) id-k (id-try id-doc (list (id-o id-l)) (vla-get-modelspace id-d))) (cdr (assoc -3 (entget (vlax-vla-object->ename (car id-k)) '(\"SE-APP\")))))
 (progn (setq id-d (id-op id-w1)) (mapcar '(lambda (n) (if (vlax-property-available-p id-d n) 1 0)) '(Name FullName Path Database DimStyles Dictionaries Groups Materials RegisteredApplications UserCoordinateSystems Viewports PlotConfigurations Preferences SummaryInfo Limits ElevationModelSpace ElevationPaperSpace SectionManager Saved ReadOnly Active ActiveSpace Layouts Views Application)))
 (progn (setq id-d (id-op id-w1)) (mapcar '(lambda (n) (if (vlax-method-applicable-p id-d n) 1 0)) '(Open Save SaveAs DxfIn DxfOut CopyObjects HandleToObject ObjectIdToObject PurgeAll AuditInfo Close Regen Wblock Import Export GetVariable SetVariable SendCommand)))
 (progn (setq id-d (id-op id-w1)) (vla-addline (vla-get-modelspace id-d) (vlax-3d-point 0 0 0) (vlax-3d-point 1 1 0)) (vla-save id-d) (setq id-d (id-op id-w1)) (vla-get-count (vla-get-modelspace id-d)))
 (progn (setq id-d (id-dbx)) (id-er (vl-catch-all-apply 'vla-save (list id-d))))
 (progn (setq id-d (id-op id-w1)) (vlax-safearray->list (vlax-variant-value (vla-get-limits id-d))))
 (progn (setq id-d (id-op id-w1)) (vla-put-elevationmodelspace id-d 2.5) (vla-get-elevationmodelspace id-d))
 (progn (setq id-d (id-op id-w1)) (list (vla-get-measurement (vla-get-preferences id-d))))
)
  (id-t id-f))
(foreach id-x (list id-w1 id-w2) (id-out (strcat \"file \" (vl-prin1-to-string (if (findfile id-x) (vl-file-delete id-x))))))
(id-clean) (setvar \"CLAYER\" \"0\")"))
    (%more-group-values-give :autocad-2022 program "\"1 -> (0 0 0 0 1 )\"
\"2 -> (\\\"AcDbLine\\\" \\\"AcDbText\\\" \\\"AcDbBlockReference\\\" \\\"AcDb2dPolyline\\\" \\\"AcDbBlockReference\\\" )\"
\"3 -> (LIST (0 0 0 0 1 ) \\\"SE-LA\\\" (0.0000 0.0000 0.0000 ) (1.0000 1.0000 0.0000 ) )\" \"4 -> 1\"
\"5 -> \\\"Continuous\\\"\" \"6 -> (LIST (0 0 1 0 1 ) \\\"SE-ST\\\" 0.7000 )\"
\"7 -> (LIST (1 1 1 0 1 ) \\\"SE-OUT\\\" (\\\"AcDbBlockReference\\\" \\\"AcDbText\\\" ) )\"
\"8 -> (LIST \\\"POLYLINE\\\" \\\"VERTEX\\\" (3.0000 4.0000 0.0000 ) \\\"SEQEND\\\" )\"
\"9 -> (LIST \\\"ID-BL\\\" 1 \\\"w1\\\" (\\\"w1\\\" ) )\"
\"10 -> ((\\\"AcDbLine\\\" \\\"AcDbText\\\" \\\"AcDbBlockReference\\\" \\\"AcDb2dPolyline\\\" \\\"AcDbBlockReference\\\" ) (1 1 1 0 1 ) (\\\"AcDbLine\\\" \\\"AcDbText\\\" \\\"AcDbBlockReference\\\" \\\"AcDb2dPolyline\\\" \\\"AcDbBlockReference\\\" ) )\"
\"11 -> ((\\\"AcDbLine\\\" \\\"AcDbText\\\" \\\"AcDbBlockReference\\\" \\\"AcDb2dPolyline\\\" \\\"AcDbBlockReference\\\" ) (\\\"AcDbBlockReference\\\" \\\"AcDb2dPolyline\\\" \\\"AcDbBlockReference\\\" \\\"AcDbText\\\" \\\"AcDbLine\\\" ) )\"
\"12 -> (nil (1 1 1 0 1 ) 2 )\" \"13 -> (nil (0 0 1 0 1 ) )\" \"14 -> (nil (0 0 0 1 1 ) 2.0000 )\"
\"15 -> (nil nil (0 0 0 0 1 ) 1 )\" \"16 -> (nil (0 0 0 1 1 ) )\" \"17 -> (nil 1 )\" \"19 -> nil\" \"20 -> nil\"
\"21 -> \\\"ERROR\\\"\" \"22 -> 6\" \"23 -> (<AcDbLine> )\"
\"24 -> (\\\"AcDbCircle\\\" \\\"AcDbAttributeDefinition\\\" \\\"AcDbAttributeDefinition\\\" \\\"AcDbLine\\\" )\"
\"25 -> (LIST 6 5 )\" \"26 -> ((\\\"AcDbLine\\\" \\\"AcDbBlockReference\\\" ) (\\\"0\\\" \\\"ID-A\\\" ) (\\\"ID-BL\\\" ) )\"
\"27 -> ((\\\"AcDbLine\\\" \\\"AcDbBlockReference\\\" ) (\\\"v1\\\" \\\"v2\\\" ) )\" \"29 -> (LIST :vlax-true )\"
\"30 -> ((\\\"SE-APP\\\" (1000 . \\\"x\\\") ) )\" \"32 -> (1 1 1 1 1 1 1 1 0 0 0 0 0 0 0 0 0 0 )\" \"34 -> \\\"ERROR\\\"\"
\"36 -> 2.5000\"")
    (%more-group-values-give :bricscad-v25 program "\"1 -> (0 0 0 0 1 )\"
\"2 -> (\\\"AcDbBlockReference\\\" \\\"AcDb2dPolyline\\\" \\\"AcDbBlockReference\\\" \\\"AcDbText\\\" \\\"AcDbLine\\\" )\"
\"3 -> (LIST (0 0 0 1 1 ) \\\"SE-LA\\\" (0.0000 0.0000 0.0000 ) (1.0000 1.0000 0.0000 ) )\" \"4 -> 1\"
\"5 -> \\\"Continuous\\\"\" \"6 -> (LIST (0 0 1 0 1 ) \\\"SE-ST\\\" 0.7000 )\"
\"7 -> (LIST (1 1 1 1 1 ) \\\"SE-OUT\\\" (\\\"AcDbBlockReference\\\" \\\"AcDbText\\\" ) )\"
\"8 -> (LIST \\\"POLYLINE\\\" \\\"VERTEX\\\" (3.0000 4.0000 0.0000 ) \\\"SEQEND\\\" )\"
\"10 -> ((\\\"AcDbBlockReference\\\" \\\"AcDb2dPolyline\\\" \\\"AcDbBlockReference\\\" \\\"AcDbText\\\" \\\"AcDbLine\\\" ) (1 1 1 1 1 ) (\\\"AcDbBlockReference\\\" \\\"AcDb2dPolyline\\\" \\\"AcDbBlockReference\\\" \\\"AcDbText\\\" \\\"AcDbLine\\\" ) )\"
\"11 -> ((\\\"AcDbLine\\\" \\\"AcDbText\\\" \\\"AcDbBlockReference\\\" \\\"AcDb2dPolyline\\\" \\\"AcDbBlockReference\\\" ) (\\\"AcDbLine\\\" \\\"AcDbText\\\" \\\"AcDbBlockReference\\\" \\\"AcDb2dPolyline\\\" \\\"AcDbBlockReference\\\" ) )\"
\"12 -> ((\\\"SE-OUT\\\" ) (1 1 1 1 1 ) 2 )\" \"13 -> ((\\\"SE-ST\\\" ) (0 0 1 0 1 ) )\"
\"14 -> ((\\\"SE-LT\\\" ) (0 0 0 1 1 ) 2.0000 )\" \"15 -> ((\\\"SE-LA\\\" ) (1 ) (0 0 0 1 1 ) 1 )\"
\"16 -> ((\\\"SE-LT\\\" ) (0 0 0 1 1 ) )\" \"17 -> ((\\\"SE-DS\\\" ) 1 )\" \"18 -> \\\"ERROR\\\"\"
\"19 -> (<AcDbLayerTableRecord> )\" \"20 -> (<AcDbLayerTableRecord> )\" \"21 -> \\\"ERROR\\\"\" \"22 -> 6\"
\"23 -> (<AcDbLine> )\"
\"24 -> (\\\"AcDbCircle\\\" \\\"AcDbAttributeDefinition\\\" \\\"AcDbAttributeDefinition\\\" \\\"AcDbLine\\\" )\"
\"25 -> (LIST 6 5 )\" \"26 -> ((\\\"AcDbLine\\\" \\\"AcDbBlockReference\\\" ) (\\\"0\\\" \\\"ID-A\\\" ) (\\\"ID-BL\\\" ) )\"
\"27 -> ((\\\"AcDbLine\\\" \\\"AcDbBlockReference\\\" ) (\\\"v1\\\" \\\"v2\\\" ) )\" \"28 -> (6 nil nil )\"
\"29 -> (LIST :VLAX-TRUE )\" \"30 -> ((\\\"SE-APP\\\" (1000 . \\\"x\\\") ) )\"
\"31 -> (1 0 0 1 1 1 1 1 1 1 1 1 1 1 1 1 1 1 0 0 0 0 1 1 1 )\" \"32 -> (1 1 1 1 1 1 1 1 0 0 0 0 0 0 0 0 0 0 )\" \"33 -> 6\"
\"34 -> \\\"ERROR\\\"\" \"36 -> 2.5000\"")))

(test saving-and-members-of-side-drawings
  (let ((program "(defun id-out (og-s) (if (vl-string-search \" -> \" og-s) (og-out og-s)))
(vl-load-com)
(setvar \"CMDECHO\" 0) (setvar \"OSMODE\" 0) (setvar \"DIMZIN\" 0)
(setq id-app (vlax-get-acad-object) id-doc (vla-get-activedocument id-app) id-ms (vla-get-modelspace id-doc))
(defun id-p (idp-x) (cond ((null idp-x) \"nil\") ((= 'REAL (type idp-x)) (rtos idp-x 2 4)) ((= 'VARIANT (type idp-x)) (strcat \"#\" (id-p (vlax-variant-value idp-x))))
  ((= 'SAFEARRAY (type idp-x)) (strcat \"a\" (id-p (vl-catch-all-apply 'vlax-safearray->list (list idp-x))))) ((= 'VLA-OBJECT (type idp-x)) (strcat \"<\" (vl-princ-to-string (vl-catch-all-apply 'vla-get-objectname (list idp-x))) \">\"))
  ((= 'ENAME (type idp-x)) \"<e>\") ((= 'PICKSET (type idp-x)) (strcat \"<s \" (itoa (sslength idp-x)) \">\"))
  ((and (= 'LIST (type idp-x)) (vl-list-length idp-x)) (strcat \"(\" (apply 'strcat (mapcar '(lambda (idp-y) (strcat (id-p idp-y) \" \")) idp-x)) \")\"))
  ((= 'LIST (type idp-x)) (strcat \"(\" (id-p (car idp-x)) \" . \" (id-p (cdr idp-x)) \")\")) (T (vl-prin1-to-string idp-x))))
(setq id-n 0)
(defun id-clean (/ idc-s idc-i) (if (setq idc-s (ssget \"_X\")) (progn (setq idc-i 0) (repeat (sslength idc-s) (entdel (ssname idc-s idc-i)) (setq idc-i (1+ idc-i))))))
(defun id-t (idt-f / idt-r) (id-clean)
  (entmake '((0 . \"LINE\") (8 . \"ID-A\") (62 . 1) (10 1.0 2.0 0.0) (11 5.0 2.0 0.0))) (entmake '((0 . \"CIRCLE\") (8 . \"ID-B\") (10 3.0 3.0 0.0) (40 . 2.0)))
  (entmake '((0 . \"LWPOLYLINE\") (100 . \"AcDbEntity\") (8 . \"ID-A\") (100 . \"AcDbPolyline\") (90 . 3) (70 . 1) (10 0.0 0.0) (42 . 0.5) (10 4.0 0.0) (10 4.0 3.0)))
  (entmake '((0 . \"TEXT\") (8 . \"ID-B\") (10 1.0 1.0 0.0) (40 . 0.5) (1 . \"T-12\"))) (entmake '((0 . \"INSERT\") (8 . \"ID-A\") (66 . 1) (2 . \"ID-BL\") (10 7.0 7.0 0.0)))
  (entmake '((0 . \"ATTRIB\") (8 . \"0\") (10 7.0 8.0 0.0) (40 . 1.0) (1 . \"v1\") (2 . \"TAG1\") (70 . 0))) (entmake '((0 . \"ATTRIB\") (8 . \"0\") (10 7.0 9.0 0.0) (40 . 1.0) (1 . \"v2\") (2 . \"TAG2\") (70 . 0))) (entmake '((0 . \"SEQEND\")))
  (setq id-n (1+ id-n) id-i (ssname (ssget \"_X\" '((0 . \"INSERT\"))) 0) id-l (ssname (ssget \"_X\" '((0 . \"LINE\"))) 0) id-c (ssname (ssget \"_X\" '((0 . \"CIRCLE\"))) 0) id-pl (ssname (ssget \"_X\" '((0 . \"LWPOLYLINE\"))) 0) id-tx (ssname (ssget \"_X\" '((0 . \"TEXT\"))) 0))
  (setq idt-r (vl-catch-all-apply 'eval (list idt-f)))
  (id-out (strcat (itoa id-n) \" -> \" (if (vl-catch-all-error-p idt-r) \"ERROR\" (id-p idt-r)))))
(foreach id-x '(\"ID-A\" \"ID-B\") (entmake (list '(0 . \"LAYER\") '(100 . \"AcDbSymbolTableRecord\") '(100 . \"AcDbLayerTableRecord\") (cons 2 id-x) '(70 . 0) '(62 . 3) '(6 . \"Continuous\"))))
(entmake '((0 . \"BLOCK\") (2 . \"ID-BL\") (70 . 2) (10 0.0 0.0 0.0))) (entmake '((0 . \"CIRCLE\") (8 . \"0\") (10 0.0 0.0 0.0) (40 . 1.0)))
(entmake '((0 . \"ATTDEF\") (8 . \"0\") (10 0.0 1.0 0.0) (40 . 1.0) (1 . \"d1\") (3 . \"p1\") (2 . \"TAG1\") (70 . 0))) (entmake '((0 . \"ATTDEF\") (8 . \"0\") (10 0.0 2.0 0.0) (40 . 1.0) (1 . \"d2\") (3 . \"p2\") (2 . \"TAG2\") (70 . 0))) (entmake '((0 . \"ENDBLK\")))
(defun id-o (idn-e) (vlax-ename->vla-object idn-e))
(defun id-v (idv-l) (vlax-make-variant (vlax-safearray-fill (vlax-make-safearray vlax-vbdouble (cons 0 (1- (length idv-l)))) idv-l)))
(setq id-dir (getvar \"DWGPREFIX\") id-w1 (vl-filename-mktemp \"sgone\" nil \".dxf\") id-w2 (vl-filename-mktemp \"sgtwo\" nil \".dxf\"))
(foreach id-x (list id-w1 id-w2) (if (findfile id-x) (vl-file-delete id-x)))
(setq id-pid (strcat \"ObjectDBX.AxDbDocument.\" (if (vl-catch-all-error-p (vl-catch-all-apply 'vla-getinterfaceobject (list id-app \"ObjectDBX.AxDbDocument.25\"))) \"24\" \"25\")))
(defun id-dbx (/ idb-d) (setq idb-d (vla-getinterfaceobject id-app id-pid)) idb-d)
(defun id-op (ido-n / ido-d) (setq ido-d (id-dbx)) (vla-open ido-d ido-n) ido-d)
(defun id-names (idz-c / idz-r) (vlax-for idz-x idz-c (setq idz-r (cons (vla-get-name idz-x) idz-r))) (reverse idz-r))
(defun id-types (idz-c / idz-r) (vlax-for idz-x idz-c (setq idz-r (cons (vla-get-objectname idz-x) idz-r))) (reverse idz-r))
(defun id-sig (l) (vl-remove-if-not '(lambda (x) (wcmatch (strcase x) \"ID-*,SD-*,0\")) l))
(setq id-w3 (vl-filename-mktemp \"sgthree\" nil \".dxf\") id-w4 (vl-filename-mktemp \"sgfour\" nil \".dxf\")) (foreach id-x (list id-w3 id-w4) (if (findfile id-x) (vl-file-delete id-x)))
(defun id-er (ide-f / ide-x) (setq ide-x (vl-catch-all-apply 'eval (list ide-f))) (if (vl-catch-all-error-p ide-x) \"ERROR\" ide-x))
(defun id-let (idl-d) (id-er '(vlax-release-object idl-d)) (gc) T)
(defun id-lay (idl-d / idl-r) (vlax-for x (vla-get-layouts idl-d) (setq idl-r (cons (cons (vla-get-taborder x) (vla-get-name (vla-get-block x))) idl-r))) (vl-sort idl-r '(lambda (a b) (< (car a) (car b)))))
(defun id-t2 () (setq id-l (entmakex '((0 . \"LINE\") (8 . \"0\") (10 0.0 0.0 0.0) (11 1.0 0.0 0.0)))))
(foreach id-f '(
 (progn (setq id-d (id-dbx)) (vla-addline (vla-get-modelspace id-d) (vlax-3d-point 0 0 0) (vlax-3d-point 1 0 0)) (list (id-er '(vla-saveas id-d id-w1)) (strcase (vl-filename-base (vla-get-name id-d))) (if (findfile id-w1) 1 0)))
 (list (id-er '(vla-save id-d)) (id-er '(vla-saveas id-d id-w1)) (id-er '(vla-saveas id-d id-w2)))
 (progn (id-let id-d) (setq id-d (id-op id-w1)) (list (id-er '(vla-save id-d)) (id-er '(vla-saveas id-d id-w1)) (id-er '(vla-saveas id-d id-w3)) (strcase (vl-filename-base (vla-get-name id-d)))))
 (progn (list (id-er '(vla-save id-d)) (id-er '(vla-saveas id-d id-w1)) (id-er '(vla-saveas id-d id-w3))))
 (progn (id-let id-d) (if (vl-file-delete id-w3) 1 0))
 (progn (setq id-d (id-op id-w1)) (setq id-r (if (vl-file-delete id-w1) 1 0)) (id-let id-d) (list id-r (if (vl-file-delete id-w1) 1 0)))
 (progn (setq id-d (id-op id-w2) id-e (id-op id-w2)) (setq id-r (id-er '(vla-saveas id-e id-w4))) (id-let id-d) (id-let id-e) id-r)
 (progn (setq id-d (id-dbx)) (id-er '(vla-save id-d)))
 (progn (setq id-d (id-dbx)) (list (id-er '(id-lay id-d)) (id-er '(vla-get-count (vla-get-layouts id-d)))))
 (progn (setq id-r nil) (vlax-for x (vla-get-layouts id-d) (setq id-r (cons (vla-get-taborder x) id-r))) (vl-sort id-r '<))
 (progn (id-t2) (if (findfile id-w3) (vl-file-delete id-w3)) (command \"_.-WBLOCK\" id-w3 \"\" \"0,0\" id-l \"\") (setq id-d (id-op id-w3) id-r (id-er '(id-lay id-d))) (id-let id-d) id-r)
 (progn (setq id-d (id-op id-w2) id-r (id-er '(id-lay id-d))) (id-let id-d) id-r)
 (progn (setq id-d (id-op id-w2)) (mapcar '(lambda (n) (setq id-n1 n) (id-er '(progn (vlax-get-property id-d id-n1) 1))) '(ActiveLayer ActiveLinetype ActiveTextStyle ActiveDimStyle ActiveLayout ActiveSpace ActiveUCS ActiveViewport FullName Path Saved ReadOnly Active SelectionSets Utility Plot SectionManager Database Preferences SummaryInfo Limits ElevationModelSpace ElevationPaperSpace Materials PlotConfigurations Groups Views Viewports Application HWND Height)))
 (mapcar '(lambda (n) (setq id-n1 n) (id-er '(vla-getvariable id-d id-n1))) '(\"INSUNITS\" \"CLAYER\" \"ACADVER\" \"NO-SUCH\"))
 (id-er '(vla-setvariable id-d \"INSUNITS\" 5))
 (progn (vla-add (vla-get-layers id-d) \"SG-L\") (id-er '(vla-put-activelayer id-d (vla-item (vla-get-layers id-d) \"SG-L\"))) (id-er '(vla-get-name (vla-get-activelayer id-d))))
 (mapcar '(lambda (n) (setq id-n1 n) (id-er '(if (vlax-method-applicable-p id-d id-n1) 1 0))) '(Open Save SaveAs DxfIn DxfOut CopyObjects HandleToObject ObjectIdToObject PurgeAll AuditInfo Close Regen Wblock Import Export GetVariable SetVariable SendCommand Activate New))
 (mapcar '(lambda (n) (setq id-n1 n) (id-er '(if (vlax-property-available-p id-d id-n1) 1 0))) '(ActiveLayer ActiveTextStyle ActiveLayout FullName Path Database SelectionSets Utility SummaryInfo SectionManager Limits Preferences Materials))
 (mapcar '(lambda (n) (setq id-n1 n) (id-er '(if (vlax-property-available-p id-d id-n1 T) 1 0))) '(Name ActiveLayer ActiveTextStyle ActiveLayout Database Limits ElevationModelSpace))
 (progn (id-let id-d) 1)
)
  (id-t id-f))
(foreach id-x (list id-w1 id-w2 id-w3 id-w4) (id-out (strcat \"file \" (vl-prin1-to-string (if (findfile id-x) (vl-file-delete id-x))))))
(id-clean) (setvar \"CLAYER\" \"0\")"))
    (%more-group-values-give :autocad-2022 program "\"2 -> (\\\"ERROR\\\" nil nil )\" \"4 -> (\\\"ERROR\\\" nil nil )\" \"5 -> 1\" \"7 -> nil\" \"8 -> \\\"ERROR\\\"\"
\"9 -> (((0 . \\\"*Model_Space\\\") (1 . \\\"*Paper_Space\\\") (2 . \\\"*Paper_Space0\\\") ) 3 )\" \"10 -> (0 1 2 )\"
\"11 -> ((0 . \\\"*Model_Space\\\") (1 . \\\"*Paper_Space\\\") )\"
\"12 -> ((0 . \\\"*Model_Space\\\") (1 . \\\"*Paper_Space\\\") (2 . \\\"*Paper_Space0\\\") )\"
\"13 -> (\\\"ERROR\\\" \\\"ERROR\\\" \\\"ERROR\\\" \\\"ERROR\\\" \\\"ERROR\\\" \\\"ERROR\\\" \\\"ERROR\\\" \\\"ERROR\\\" \\\"ERROR\\\" \\\"ERROR\\\" \\\"ERROR\\\" \\\"ERROR\\\" \\\"ERROR\\\" \\\"ERROR\\\" \\\"ERROR\\\" \\\"ERROR\\\" \\\"ERROR\\\" 1 1 1 1 1 1 1 1 1 1 1 \\\"ERROR\\\" \\\"ERROR\\\" \\\"ERROR\\\" )\"
\"14 -> (\\\"ERROR\\\" \\\"ERROR\\\" \\\"ERROR\\\" \\\"ERROR\\\" )\" \"15 -> \\\"ERROR\\\"\" \"16 -> \\\"ERROR\\\"\"
\"17 -> (1 1 1 1 1 1 1 1 0 0 0 0 0 0 0 0 0 0 0 0 )\" \"18 -> (0 0 0 0 0 1 0 0 1 1 1 1 1 )\" \"19 -> (1 0 0 0 0 1 1 )\"
\"20 -> 1\"")
    (%more-group-values-give :bricscad-v25 program "\"2 -> (nil nil nil )\" \"4 -> (nil nil nil )\" \"5 -> 1\" \"6 -> (1 0 )\" \"7 -> nil\" \"8 -> \\\"ERROR\\\"\"
\"9 -> (((0 . \\\"*Model_Space\\\") (1 . \\\"*Paper_Space\\\") (2 . \\\"*Paper_Space0\\\") ) 3 )\" \"10 -> (0 1 2 )\"
\"11 -> ((0 . \\\"*Model_Space\\\") (1 . \\\"*Paper_Space\\\") )\"
\"12 -> ((0 . \\\"*Model_Space\\\") (1 . \\\"*Paper_Space\\\") (2 . \\\"*Paper_Space0\\\") )\"
\"13 -> (\\\"ERROR\\\" \\\"ERROR\\\" \\\"ERROR\\\" \\\"ERROR\\\" \\\"ERROR\\\" \\\"ERROR\\\" \\\"ERROR\\\" \\\"ERROR\\\" \\\"ERROR\\\" \\\"ERROR\\\" \\\"ERROR\\\" \\\"ERROR\\\" \\\"ERROR\\\" \\\"ERROR\\\" \\\"ERROR\\\" \\\"ERROR\\\" 1 1 1 1 1 1 1 1 1 1 1 1 1 \\\"ERROR\\\" \\\"ERROR\\\" )\"
\"17 -> (1 1 1 1 1 1 1 1 0 0 0 0 0 0 0 0 0 0 0 0 )\" \"18 -> (0 0 0 0 0 1 0 0 1 1 1 1 1 )\" \"20 -> 1\"")))

(test side-drawings-and-dxf-files
  (let ((program "(defun id-out (og-s) (if (vl-string-search \" -> \" og-s) (og-out og-s)))
(vl-load-com)
(setvar \"CMDECHO\" 0) (setvar \"OSMODE\" 0) (setvar \"DIMZIN\" 0)
(setq id-app (vlax-get-acad-object) id-doc (vla-get-activedocument id-app) id-ms (vla-get-modelspace id-doc))
(defun id-p (idp-x) (cond ((null idp-x) \"nil\") ((= 'REAL (type idp-x)) (rtos idp-x 2 4)) ((= 'VARIANT (type idp-x)) (strcat \"#\" (id-p (vlax-variant-value idp-x))))
  ((= 'SAFEARRAY (type idp-x)) (strcat \"a\" (id-p (vl-catch-all-apply 'vlax-safearray->list (list idp-x))))) ((= 'VLA-OBJECT (type idp-x)) (strcat \"<\" (vl-princ-to-string (vl-catch-all-apply 'vla-get-objectname (list idp-x))) \">\"))
  ((= 'ENAME (type idp-x)) \"<e>\") ((= 'PICKSET (type idp-x)) (strcat \"<s \" (itoa (sslength idp-x)) \">\"))
  ((and (= 'LIST (type idp-x)) (vl-list-length idp-x)) (strcat \"(\" (apply 'strcat (mapcar '(lambda (idp-y) (strcat (id-p idp-y) \" \")) idp-x)) \")\"))
  ((= 'LIST (type idp-x)) (strcat \"(\" (id-p (car idp-x)) \" . \" (id-p (cdr idp-x)) \")\")) (T (vl-prin1-to-string idp-x))))
(setq id-n 0)
(defun id-clean (/ idc-s idc-i) (if (setq idc-s (ssget \"_X\")) (progn (setq idc-i 0) (repeat (sslength idc-s) (entdel (ssname idc-s idc-i)) (setq idc-i (1+ idc-i))))))
(defun id-t (idt-f / idt-r) (id-clean)
  (entmake '((0 . \"LINE\") (8 . \"ID-A\") (62 . 1) (10 1.0 2.0 0.0) (11 5.0 2.0 0.0))) (entmake '((0 . \"CIRCLE\") (8 . \"ID-B\") (10 3.0 3.0 0.0) (40 . 2.0)))
  (entmake '((0 . \"LWPOLYLINE\") (100 . \"AcDbEntity\") (8 . \"ID-A\") (100 . \"AcDbPolyline\") (90 . 3) (70 . 1) (10 0.0 0.0) (42 . 0.5) (10 4.0 0.0) (10 4.0 3.0)))
  (entmake '((0 . \"TEXT\") (8 . \"ID-B\") (10 1.0 1.0 0.0) (40 . 0.5) (1 . \"T-12\"))) (entmake '((0 . \"INSERT\") (8 . \"ID-A\") (66 . 1) (2 . \"ID-BL\") (10 7.0 7.0 0.0)))
  (entmake '((0 . \"ATTRIB\") (8 . \"0\") (10 7.0 8.0 0.0) (40 . 1.0) (1 . \"v1\") (2 . \"TAG1\") (70 . 0))) (entmake '((0 . \"ATTRIB\") (8 . \"0\") (10 7.0 9.0 0.0) (40 . 1.0) (1 . \"v2\") (2 . \"TAG2\") (70 . 0))) (entmake '((0 . \"SEQEND\")))
  (setq id-n (1+ id-n) id-i (ssname (ssget \"_X\" '((0 . \"INSERT\"))) 0) id-l (ssname (ssget \"_X\" '((0 . \"LINE\"))) 0) id-c (ssname (ssget \"_X\" '((0 . \"CIRCLE\"))) 0) id-pl (ssname (ssget \"_X\" '((0 . \"LWPOLYLINE\"))) 0) id-tx (ssname (ssget \"_X\" '((0 . \"TEXT\"))) 0))
  (setq idt-r (vl-catch-all-apply 'eval (list idt-f)))
  (id-out (strcat (itoa id-n) \" -> \" (if (vl-catch-all-error-p idt-r) \"ERROR\" (id-p idt-r)))))
(foreach id-x '(\"ID-A\" \"ID-B\") (entmake (list '(0 . \"LAYER\") '(100 . \"AcDbSymbolTableRecord\") '(100 . \"AcDbLayerTableRecord\") (cons 2 id-x) '(70 . 0) '(62 . 3) '(6 . \"Continuous\"))))
(entmake '((0 . \"BLOCK\") (2 . \"ID-BL\") (70 . 2) (10 0.0 0.0 0.0))) (entmake '((0 . \"CIRCLE\") (8 . \"0\") (10 0.0 0.0 0.0) (40 . 1.0)))
(entmake '((0 . \"ATTDEF\") (8 . \"0\") (10 0.0 1.0 0.0) (40 . 1.0) (1 . \"d1\") (3 . \"p1\") (2 . \"TAG1\") (70 . 0))) (entmake '((0 . \"ATTDEF\") (8 . \"0\") (10 0.0 2.0 0.0) (40 . 1.0) (1 . \"d2\") (3 . \"p2\") (2 . \"TAG2\") (70 . 0))) (entmake '((0 . \"ENDBLK\")))
(defun id-o (idn-e) (vlax-ename->vla-object idn-e))
(defun id-v (idv-l) (vlax-make-variant (vlax-safearray-fill (vlax-make-safearray vlax-vbdouble (cons 0 (1- (length idv-l)))) idv-l)))
(setq id-dir (getvar \"DWGPREFIX\") id-w1 (vl-filename-mktemp \"shone\" nil \".dxf\") id-w2 (vl-filename-mktemp \"shtwo\" nil \".dxf\"))
(foreach id-x (list id-w1 id-w2) (if (findfile id-x) (vl-file-delete id-x)))
(setq id-pid (strcat \"ObjectDBX.AxDbDocument.\" (if (vl-catch-all-error-p (vl-catch-all-apply 'vla-getinterfaceobject (list id-app \"ObjectDBX.AxDbDocument.25\"))) \"24\" \"25\")))
(defun id-dbx (/ idb-d) (setq idb-d (vla-getinterfaceobject id-app id-pid)) idb-d)
(defun id-op (ido-n / ido-d) (setq ido-d (id-dbx)) (vla-open ido-d ido-n) ido-d)
(defun id-names (idz-c / idz-r) (vlax-for idz-x idz-c (setq idz-r (cons (vla-get-name idz-x) idz-r))) (reverse idz-r))
(defun id-types (idz-c / idz-r) (vlax-for idz-x idz-c (setq idz-r (cons (vla-get-objectname idz-x) idz-r))) (reverse idz-r))
(defun id-sig (l) (vl-remove-if-not '(lambda (x) (wcmatch (strcase x) \"ID-*,SD-*,0\")) l))
(setq id-w3 (vl-filename-mktemp \"shthree\" nil \".dxf\") id-w4 (vl-filename-mktemp \"shfour\" nil \".dxf\")) (foreach id-x (list id-w3 id-w4) (if (findfile id-x) (vl-file-delete id-x)))
(defun id-er (ide-f / ide-x) (setq ide-x (vl-catch-all-apply 'eval (list ide-f))) (if (vl-catch-all-error-p ide-x) \"ERROR\" ide-x))
(defun id-let (idl-d) (id-er '(vlax-release-object idl-d)) (gc) T)
(defun id-lay (idl-d / idl-r) (vlax-for x (vla-get-layouts idl-d) (setq idl-r (cons (cons (vla-get-taborder x) (vla-get-name (vla-get-block x))) idl-r))) (vl-sort idl-r '(lambda (a b) (< (car a) (car b)))))
(defun id-t2 () (setq id-l (entmakex '((0 . \"LINE\") (8 . \"0\") (10 0.0 0.0 0.0) (11 1.0 0.0 0.0)))))
(setq id-w5 (vl-filename-mktemp \"shfive\" nil \".dxf\") id-w6 (vl-filename-mktemp \"shsix\" nil \".dxf\")) (foreach id-x (list id-w5 id-w6) (if (findfile id-x) (vl-file-delete id-x)))
(defun id-nm (d) (strcase (vl-filename-base (vla-get-name d))))
(defun id-bn (idb-n) (strcase (strcat (vl-filename-base idb-n) (cond ((vl-filename-extension idb-n)) (\"\")))))
(foreach id-f '(
 (progn (setq id-d (id-dbx)) (vla-addline (vla-get-modelspace id-d) (vlax-3d-point 0 0 0) (vlax-3d-point 1 0 0)) (vla-add (vla-get-layers id-d) \"SH-L\") (list (id-er '(vlax-invoke id-d 'dxfout id-w5)) (if (findfile id-w5) 1 0) (id-bn (vla-get-name id-d))))
 (list (id-er '(vlax-invoke id-d 'dxfout id-w5 6)) (if (findfile id-w5) 1 0) (id-bn (vla-get-name id-d)))
 (list (id-er '(vlax-invoke-method id-d 'dxfout id-w6 6)) (if (findfile id-w6) 1 0))
 (list (id-er '(vlax-invoke id-d 'dxfout id-w6 6 :vlax-true)) (if (findfile id-w6) 1 0))
 (list (id-er '(vlax-invoke-method id-d 'dxfout id-w6 6 :vlax-true)) (if (findfile id-w6) 1 0))
 (list (id-er '(vla-dxfout id-d id-w6 6 :vlax-true)) (if (findfile id-w6) 1 0))
 (progn (setq id-e (id-dbx)) (list (id-er '(vlax-invoke id-e 'dxfin id-w5)) (vla-get-count (vla-get-modelspace id-e)) (id-bn (vla-get-name id-e)) (id-names (vla-get-layers id-e))))
 (progn (setq id-e (id-dbx)) (list (id-er '(vla-dxfin id-e id-w5)) (id-er '(vla-get-count (vla-get-modelspace id-e)))))
 (progn (setq id-e (id-dbx)) (list (id-er '(vlax-invoke id-e 'dxfin id-w5 (vl-filename-mktemp \"shlog\" nil \".dxf\"))) (id-er '(vla-get-count (vla-get-modelspace id-e))) (if (findfile \"sh-log.txt\") 1 0)))
 (progn (setq id-e (id-dbx)) (list (id-er '(vla-open id-e id-w5)) (id-er '(vla-get-count (vla-get-modelspace id-e)))))
 (progn (setq id-e (id-dbx)) (list (id-er '(vla-saveas id-e id-w1)) (id-bn (vla-get-name id-e))))
 (progn (setq id-d (id-dbx)) (setvar \"CLAYER\" \"ID-A\") (setq id-r (id-er '(vla-get-layer (vla-addline (vla-get-modelspace id-d) (vlax-3d-point 0 0 0) (vlax-3d-point 1 0 0))))) (setvar \"CLAYER\" \"0\") id-r)
 (progn (setvar \"CECOLOR\" \"3\") (setq id-d (id-dbx)) (setq id-r (id-er '(vla-get-color (vla-addline (vla-get-modelspace id-d) (vlax-3d-point 0 0 0) (vlax-3d-point 1 0 0))))) (setvar \"CECOLOR\" \"BYLAYER\") id-r)
 (progn (setq id-d (id-dbx)) (id-er '(vla-get-stylename (vla-addtext (vla-get-modelspace id-d) \"a\" (vlax-3d-point 0 0 0) 1.0))))
 (progn (setq id-d (id-dbx)) (list (id-er '(vla-get-name (vla-get-activelayer id-d))) (id-er '(vlax-get id-d 'activelayer)) (id-er '(vla-get-activetextstyle id-d))))
 (progn (id-let id-d) (id-let id-e) 1)
)
  (id-t id-f))
(foreach id-x (list id-w1 id-w2 id-w3 id-w4 id-w5 id-w6 (vl-filename-mktemp \"shlog\" nil \".dxf\")) (id-out (strcat \"file \" (vl-prin1-to-string (if (findfile id-x) (vl-file-delete id-x))))))
(id-clean) (setvar \"CLAYER\" \"0\")"))
    (%more-group-values-give :autocad-2022 program "\"1 -> (nil 1 \\\"\\\" )\" \"2 -> (nil 1 \\\"\\\" )\" \"3 -> (nil 1 )\" \"5 -> (nil 1 )\" \"12 -> \\\"0\\\"\" \"13 -> 256\"
\"14 -> \\\"Standard\\\"\" \"15 -> (\\\"ERROR\\\" \\\"ERROR\\\" \\\"ERROR\\\" )\" \"16 -> 1\"")
    (%more-group-values-give :bricscad-v25 program "\"3 -> (nil 1 )\" \"4 -> (nil 1 )\" \"5 -> (nil 1 )\" \"6 -> (nil 1 )\" \"8 -> (nil 1 )\" \"9 -> (nil 1 0 )\"
\"12 -> \\\"0\\\"\" \"13 -> 256\" \"14 -> \\\"Standard\\\"\" \"16 -> 1\"")))

(test saveas-of-a-side-drawing-with-a-type
  ;; it hangs AutoCAD 2022: an error there, taken elsewhere
  (let ((program "(progn (vl-load-com) (setq sst-f (vl-filename-mktemp \"sst\" nil \".dxf\")
  sst-d (vla-getinterfaceobject (vlax-get-acad-object) (strcat \"ObjectDBX.AxDbDocument.\" sst-n)))
 (setq sst-r (vl-catch-all-apply 'vla-saveas (list sst-d sst-f 61)))
 (setq sst-w (if (findfile sst-f) 1 0)) (if (= 1 sst-w) (vl-file-delete sst-f))
 (list (if (vl-catch-all-error-p sst-r) \"ERROR\" sst-r) sst-w))"))
    (is (string-equal "(\"ERROR\" 0)" (%dialect-print :autocad-2022 (format nil "(progn (setq sst-n \"24\") ~A)" program))))
    (is (string-equal "(nil 1)" (%dialect-print :bricscad-v25 (format nil "(progn (setq sst-n \"25\") ~A)" program))))))
