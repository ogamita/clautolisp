(in-package #:clautolisp.autolisp-builtins-core.tests)

(in-suite autolisp-builtins-core-suite)

;;;; Idioms that programs use every day, measured on AutoCAD 2022 and BricsCAD V25, 2026-12-30: probe-idioms.lsp, -2, -3. Left out are
;;;; those whose answers hang on the template, the zoom or the installation.

(test idioms-of-every-day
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
(foreach id-f '(
 (progn (entmod (subst '(8 . \"ID-NEW\") (assoc 8 (entget id-l)) (entget id-l))) (list (cdr (assoc 8 (entget id-l))) (cdr (assoc 62 (tblsearch \"LAYER\" \"ID-NEW\")))))
 (progn (entmod (vl-remove (assoc 62 (entget id-l)) (entget id-l))) (assoc 62 (entget id-l)))
 (progn (entmod (append (entget id-c) '((62 . 4) (6 . \"Continuous\") (370 . 30)))) (mapcar '(lambda (c) (cdr (assoc c (entget id-c)))) '(62 6 370)))
 (mapcar 'cdr (vl-remove-if-not '(lambda (x) (= 10 (car x))) (entget id-pl)))
 (progn (setq id-r nil id-e id-i) (while (and (setq id-e (entnext id-e)) (= \"ATTRIB\" (cdr (assoc 0 (entget id-e))))) (setq id-r (cons (cons (cdr (assoc 2 (entget id-e))) (cdr (assoc 1 (entget id-e)))) id-r))) (reverse id-r))
 (mapcar '(lambda (a) (list (vla-get-tagstring a) (vla-get-textstring a))) (vlax-invoke (id-o id-i) 'getattributes))
 (progn (foreach a (vlax-safearray->list (vlax-variant-value (vla-getattributes (id-o id-i)))) (if (= \"TAG2\" (vla-get-tagstring a)) (vla-put-textstring a \"new\"))) (cdr (assoc 1 (entget (entnext (entnext id-i))))))
 (progn (setq id-r nil) (vlax-for o id-ms (setq id-r (cons (vla-get-objectname o) id-r))) (reverse id-r))
 (progn (setq id-r nil) (vlax-for l (vla-get-layers id-doc) (if (wcmatch (vla-get-name l) \"ID-*\") (setq id-r (cons (vla-get-name l) id-r)))) (acad_strlsort id-r))
 (progn (vla-startundomark id-doc) (vla-erase (id-o id-l)) (vla-endundomark id-doc) (entget id-l))
 (vlax-curve-getdistatparam id-pl (vlax-curve-getendparam id-pl))
 (vlax-curve-getpointatdist (id-o id-c) pi)
 (vlax-curve-getclosestpointto id-l '(3.0 9.0 0.0))
 (vlax-get (id-o id-pl) 'coordinates)
 (vla-get-coordinates (id-o id-pl))
 (vlax-get (id-o id-c) 'center)
 (progn (vlax-put (id-o id-c) 'center '(9.0 9.0 0.0)) (cdr (assoc 10 (entget id-c))))
 (progn (vla-put-center (id-o id-c) (vlax-3d-point '(8.0 9.0 0.0))) (cdr (assoc 10 (entget id-c))))
 (progn (vla-getboundingbox (id-o id-c) 'id-a 'id-b) (list (vlax-safearray->list id-a) (vlax-safearray->list id-b)))
 (vlax-invoke (id-o id-l) 'intersectwith (id-o id-c) acextendnone)
 (vlax-variant-value (vla-intersectwith (id-o id-l) (id-o id-c) acextendboth))
 (vlax-invoke (id-o id-c) 'offset 0.5)
 (progn (command \"_.ERASE\" id-l \"\") (entget id-l))
 (progn (command \"_.MOVE\" id-c \"\" \"0,0\" \"10,0\") (cdr (assoc 10 (entget id-c))))
 (progn (command \"_.COPY\" id-c \"\" '(0.0 0.0 0.0) '(0.0 10.0 0.0)) (cdr (assoc 10 (entget (entlast)))))
 (progn (command \"_.PEDIT\" id-pl \"_W\" 0.5 \"\") (cdr (assoc 43 (entget id-pl))))
 (progn (command \"_.CHPROP\" id-c \"\" \"_C\" 6 \"_LA\" \"ID-A\" \"\") (list (cdr (assoc 62 (entget id-c))) (cdr (assoc 8 (entget id-c)))))
 (progn (command \"_.-LAYER\" \"_M\" \"ID-M\" \"_C\" 5 \"\" \"\") (list (getvar \"CLAYER\") (cdr (assoc 62 (tblsearch \"LAYER\" \"ID-M\")))))
 (progn (setvar \"CLAYER\" \"0\") (command \"_.-INSERT\" \"ID-BL\" \"2,2\" 1 1 0 \"w1\" \"w2\") (list (cdr (assoc 0 (entget (entlast)))) (cdr (assoc 66 (entget (entlast))))))
 (progn (setq id-s (ssadd)) (ssadd id-l id-s) (ssadd id-c id-s) (ssadd id-l id-s) (ssdel id-c id-s) (list (sslength id-s) (if (ssmemb id-l id-s) \"in\" \"out\")))
 (sslength (ssget \"_X\" '((-4 . \"<OR\") (0 . \"LINE\") (-4 . \"<AND\") (0 . \"CIRCLE\") (-4 . \">=\") (40 . 2.0) (-4 . \"AND>\") (-4 . \"OR>\"))))
 (sslength (ssget \"_X\" (list '(0 . \"*LINE,TEXT\") (cons 410 (getvar \"CTAB\")))))
 (vl-remove-if 'listp (mapcar 'cadr (ssnamex (ssget \"_X\" '((8 . \"ID-A\"))))))
 (mapcar '(lambda (e) (cdr (assoc 0 (entget e)))) (vl-remove-if 'listp (mapcar 'cadr (ssnamex (ssget \"_X\")))))
 (progn (setq id-s (ssget \"_X\" '((8 . \"ID-A\"))) id-r nil) (vlax-for o (vla-get-activeselectionset id-doc) (setq id-r (cons (vla-get-objectname o) id-r))) id-r)
 (progn (regapp \"ID-APP\") (entmod (append (entget id-l) '((-3 (\"ID-APP\" (1000 . \"k\") (1070 . 5) (1040 . 2.5)))))) (cdadr (assoc -3 (entget id-l '(\"ID-APP\")))))
 (progn (setq id-d (vla-getextensiondictionary (id-o id-l)) id-x (vla-addxrecord id-d \"K\")) (vla-setxrecorddata id-x (vlax-safearray-fill (vlax-make-safearray vlax-vbinteger '(0 . 0)) '(1)) (vlax-safearray-fill (vlax-make-safearray vlax-vbvariant '(0 . 0)) '(\"val\"))) (cdr (assoc 1 (dictsearch (cdr (assoc 360 (entget id-l))) \"K\"))))
 (progn (dictremove (namedobjdict) \"ID-DICT\") (dictadd (namedobjdict) \"ID-DICT\" (entmakex '((0 . \"DICTIONARY\") (100 . \"AcDbDictionary\")))) (cdr (assoc 0 (dictsearch (namedobjdict) \"ID-DICT\"))))
 (progn (vlax-ldata-put \"ID-LD\" \"a\" '(1 \"b\" 2.5)) (vlax-ldata-get \"ID-LD\" \"a\"))
 (vl-sort '(\"b\" \"A\" \"c\" \"a\") '<)
 (vl-sort (list '(2 . \"x\") '(1 . \"y\")) '(lambda (a b) (< (car a) (car b))))
 (progn (setq id-str \"a,b,,c\" id-r nil) (while (setq id-k (vl-string-search \",\" id-str)) (setq id-r (cons (substr id-str 1 id-k) id-r) id-str (substr id-str (+ 2 id-k)))) (reverse (cons id-str id-r)))
 (progn (setq id-str \"x-y-z\") (while (vl-string-search \"-\" id-str) (setq id-str (vl-string-subst \"+\" \"-\" id-str))) id-str)
 (apply 'strcat (mapcar '(lambda (x) (strcat (itoa x) \";\")) '(1 2 3)))
 (apply 'mapcar (cons 'list '((1 2) (3 4) (5 6))))
 (mapcar '+ '(1 2 3) '(4.5 5.5 6.5))
 (trans '(1.0 2.0 0.0) id-l 0)
 (trans '(1.0 2.0) 1 0)
 (progn (setq id-u (getvar \"UNDOCTL\")) (numberp id-u))
 (vla-get-name (vla-get-block (vla-get-activelayout id-doc)))
 (progn (setq id-r nil) (vlax-for b (vla-get-blocks id-doc) (if (and (= :vlax-false (vla-get-islayout b)) (= :vlax-false (vla-get-isxref b))) (setq id-r (cons (vla-get-name b) id-r)))) (reverse id-r))
 (vla-get-count (vla-item (vla-get-blocks id-doc) \"ID-BL\"))
 (progn (vla-put-layer (id-o id-l) \"0\") (cdr (assoc 8 (entget id-l))))
 (vl-catch-all-error-p (vl-catch-all-apply 'vla-item (list (vla-get-layers id-doc) \"ID-NONE\")))
 (progn (setq id-k (vla-add (vla-get-layers id-doc) \"ID-L9\")) (vla-put-color id-k acred) (vla-put-lineweight id-k aclnwt030) (list (vla-get-color id-k) (cdr (assoc 370 (entget (tblobjname \"LAYER\" \"ID-L9\"))))))
 (progn (setq id-k (vla-get-truecolor (id-o id-l))) (vla-setrgb id-k 10 20 30) (vla-put-truecolor (id-o id-l) id-k) (list (cdr (assoc 420 (entget id-l))) (vla-get-red (vla-get-truecolor (id-o id-l)))))
 (progn (setq id-k (vla-getinterfaceobject id-app (strcat \"AutoCAD.AcCmColor.\" (substr (getvar \"ACADVER\") 1 2)))) (vla-put-colorindex id-k 3) (vla-get-colorindex id-k))
 (progn (setq id-k (vla-addmtext id-ms (vlax-3d-point 0 0 0) 10.0 \"a\\\\Pb\")) (list (vla-get-textstring id-k) (vla-get-attachmentpoint id-k)))
 (progn (vla-put-alignment (id-o id-tx) acalignmentmiddlecenter) (vla-put-textalignmentpoint (id-o id-tx) (vlax-3d-point 5.0 5.0 0.0)) (mapcar '(lambda (c) (cdr (assoc c (entget id-tx)))) '(72 73 11)))
 (mapcar '(lambda (p) (mapcar '- p '(1.0 0.0 0.0))) (textbox (entget id-tx)))
 (progn (setq id-k (vlax-create-object \"Scripting.FileSystemObject\")) (setq id-r (vlax-invoke id-k 'folderexists \"C:\\\\\")) (vlax-release-object id-k) id-r)
 (progn (setq id-k (vla-copy (id-o id-c))) (vla-move id-k (vlax-3d-point 0 0 0) (vlax-3d-point 1 1 0)) (vlax-get id-k 'center))
 (progn (setq id-k (vlax-invoke id-doc 'copyobjects (list (id-o id-c) (id-o id-l)) id-ms)) (mapcar 'vla-get-objectname id-k))
 (progn (vla-explode (id-o id-pl)) (list (cdr (assoc 0 (entget (entlast)))) (null (entget id-pl))))
 (mapcar 'vla-get-objectname (vlax-invoke (id-o id-pl) 'explode))
 (progn (vla-addvertex (id-o id-pl) 1 (id-v '(2.0 -1.0))) (cdr (assoc 90 (entget id-pl))))
 (progn (vla-setbulge (id-o id-pl) 0 1.0) (list (vla-getbulge (id-o id-pl) 0) (vlax-get (id-o id-pl) 'area)))
 (vlax-map-collection (vla-get-linetypes id-doc) 'vla-get-name)
 (mapcar '(lambda (v) (vla-getvariable id-doc v)) '(\"CMDECHO\" \"DIMZIN\" \"CTAB\"))
 (progn (vlax-put-property (id-o id-l) 'Color 6) (vlax-get-property (id-o id-l) 'Color))
 (progn (vlax-dump-object (id-o id-l) nil))
 (list (vlax-property-available-p (id-o id-l) 'Length) (vlax-property-available-p (id-o id-l) 'Length T) (vlax-method-applicable-p (id-o id-l) 'Copy))
 (handent (cdr (assoc 5 (entget id-l))))
 (vla-get-objectname (vla-handletoobject id-doc (cdr (assoc 5 (entget id-l)))))
 (vla-get-objectname (vla-objectidtoobject id-doc (vla-get-ownerid (id-o id-l))))
 (vla-get-effectivename (id-o id-i))
 (progn (setq id-k (id-o id-i)) (vla-put-xscalefactor id-k 2.0) (vla-put-rotation id-k (/ pi 2)) (mapcar '(lambda (c) (cdr (assoc c (entget id-i)))) '(41 42 50)))
 (progn (setq id-r nil) (foreach x (entget id-pl) (if (member (car x) '(10 42)) (setq id-r (cons x id-r)))) (reverse id-r))
 (entupd id-l)
 (progn (entdel id-l) (entdel id-l) (cdr (assoc 0 (entget id-l))))
 (progn (setq id-e (entnext) id-k 0) (while id-e (setq id-k (1+ id-k) id-e (entnext id-e))) id-k)
 (list (angtos (angle '(0 0) '(1 1)) 0 2) (rtos 3.14159 2 3) (distance '(0 0) '(3 4)) (polar '(0 0 0) 0 2) (inters '(0 0) '(2 2) '(0 2) '(2 0)))
 (list (menucmd \"M=$(edtime,2460000,YYYY-MO-DD)\") (strcase (vl-filename-base \"C:/x/Plan.dwg\")) (vl-filename-extension \"a.b.lsp\"))
 (list (cvunit 1 \"inch\" \"mm\") (findfile \"no-such-file.lsp\") (strlen (getvar \"DWGPREFIX\")))
)
  (id-t id-f))
(id-clean) (setvar \"CLAYER\" \"0\")"))
    (%more-group-values-give :autocad-2022 program "\"1 -> (\\\"ID-NEW\\\" 7 )\" \"2 -> (62 . 1)\" \"3 -> (4 \\\"Continuous\\\" 30 )\"
\"4 -> ((0.0000 0.0000 ) (4.0000 0.0000 ) (4.0000 3.0000 ) )\"
\"5 -> ((\\\"TAG1\\\" . \\\"v1\\\") (\\\"TAG2\\\" . \\\"v2\\\") )\"
\"6 -> ((\\\"TAG1\\\" \\\"v1\\\" ) (\\\"TAG2\\\" \\\"v2\\\" ) )\" \"7 -> \\\"new\\\"\"
\"8 -> (\\\"AcDbLine\\\" \\\"AcDbCircle\\\" \\\"AcDbPolyline\\\" \\\"AcDbText\\\" \\\"AcDbBlockReference\\\" )\"
\"9 -> (\\\"ID-A\\\" \\\"ID-B\\\" \\\"ID-NEW\\\" )\" \"10 -> nil\" \"11 -> 12.6365\" \"12 -> (3.0000 5.0000 0.0000 )\"
\"13 -> (3.0000 2.0000 0.0000 )\" \"14 -> (0.0000 0.0000 4.0000 0.0000 4.0000 3.0000 )\"
\"15 -> #a(0.0000 0.0000 4.0000 0.0000 4.0000 3.0000 )\" \"16 -> (3.0000 3.0000 0.0000 )\" \"17 -> (9.0000 9.0000 0.0000 )\"
\"18 -> (8.0000 9.0000 0.0000 )\" \"19 -> ((1.0000 1.0000 0.0000 ) (5.0000 5.0000 0.0000 ) )\"
\"20 -> (4.7321 2.0000 0.0000 1.2679 2.0000 0.0000 )\" \"21 -> a(4.7321 2.0000 0.0000 1.2679 2.0000 0.0000 )\"
\"22 -> (<AcDbCircle> )\" \"23 -> nil\" \"24 -> (13.0000 3.0000 0.0000 )\" \"25 -> (3.0000 13.0000 0.0000 )\" \"26 -> 0.5000\"
\"27 -> (6 \\\"ID-A\\\" )\" \"28 -> (\\\"ID-M\\\" 5 )\" \"29 -> (\\\"INSERT\\\" 1 )\" \"30 -> (1 \\\"in\\\" )\" \"31 -> 2\"
\"32 -> 3\" \"33 -> (<e> <e> <e> )\" \"34 -> (\\\"INSERT\\\" \\\"TEXT\\\" \\\"LWPOLYLINE\\\" \\\"CIRCLE\\\" \\\"LINE\\\" )\"
\"35 -> (\\\"AcDbLine\\\" \\\"AcDbPolyline\\\" \\\"AcDbBlockReference\\\" )\"
\"36 -> ((1000 . \\\"k\\\") (1070 . 5) (1040 . 2.5000) )\" \"37 -> \\\"val\\\"\" \"38 -> \\\"DICTIONARY\\\"\"
\"39 -> (1 \\\"b\\\" 2.5000 )\" \"40 -> (\\\"A\\\" \\\"a\\\" \\\"b\\\" \\\"c\\\" )\"
\"41 -> ((1 . \\\"y\\\") (2 . \\\"x\\\") )\" \"42 -> (\\\"a\\\" \\\"b\\\" \\\"\\\" \\\"c\\\" )\" \"43 -> \\\"x+y+z\\\"\"
\"44 -> \\\"1;2;3;\\\"\" \"45 -> ((1 3 5 ) (2 4 6 ) )\" \"46 -> (5.5000 7.5000 9.5000 )\" \"47 -> (1.0000 2.0000 0.0000 )\"
\"48 -> (1.0000 2.0000 0.0000 )\" \"49 -> T\" \"50 -> \\\"*Model_Space\\\"\" \"51 -> (\\\"ID-BL\\\" )\" \"52 -> 3\"
\"53 -> \\\"0\\\"\" \"54 -> T\" \"55 -> (1 30 )\" \"56 -> (660510 10 )\" \"58 -> (\\\"a\\\\\\\\Pb\\\" 1 )\"
\"59 -> (1 2 (5.0000 5.0000 0.0000 ) )\" \"60 -> ((-0.9836 0.0000 0.0000 ) (0.3994 0.5020 0.0000 ) )\"
\"62 -> (4.0000 4.0000 0.0000 )\" \"63 -> (\\\"AcDbLine\\\" \\\"AcDbCircle\\\" )\" \"64 -> (\\\"LINE\\\" nil )\"
\"65 -> (\\\"AcDbArc\\\" \\\"AcDbLine\\\" \\\"AcDbLine\\\" )\" \"66 -> 4\" \"67 -> (1.0000 12.2832 )\"
\"68 -> <AcDbLinetypeTable>\" \"69 -> (#0 #0 #\\\"Model\\\" )\" \"70 -> 6\" \"71 -> T\" \"72 -> (T nil T )\" \"73 -> <e>\"
\"74 -> \\\"AcDbLine\\\"\" \"75 -> \\\"AcDbBlockTableRecord\\\"\" \"76 -> \\\"ID-BL\\\"\" \"77 -> (2.0000 1.0000 1.5708 )\"
\"78 -> ((10 0.0000 0.0000 ) (42 . 0.5000) (10 4.0000 0.0000 ) (42 . 0.0000) (10 4.0000 3.0000 ) (42 . 0.0000) )\"
\"79 -> <e>\" \"80 -> \\\"LINE\\\"\" \"81 -> 8\"
\"82 -> (\\\"45.00\\\" \\\"3.142\\\" 5.0000 (2.0000 0.0000 0.0000 ) (1.0000 1.0000 ) )\"
\"83 -> (\\\"2023-02-24\\\" \\\"PLAN\\\" \\\".lsp\\\" )\"")
    (%more-group-values-give :bricscad-v25 program "\"1 -> (\\\"ID-NEW\\\" 7 )\" \"2 -> (62 . 1)\" \"3 -> (4 \\\"Continuous\\\" 30 )\"
\"4 -> ((0.0000 0.0000 ) (4.0000 0.0000 ) (4.0000 3.0000 ) )\"
\"5 -> ((\\\"TAG1\\\" . \\\"v1\\\") (\\\"TAG2\\\" . \\\"v2\\\") )\"
\"6 -> ((\\\"TAG1\\\" \\\"v1\\\" ) (\\\"TAG2\\\" \\\"v2\\\" ) )\" \"7 -> \\\"new\\\"\"
\"8 -> (\\\"AcDbLine\\\" \\\"AcDbCircle\\\" \\\"AcDbPolyline\\\" \\\"AcDbText\\\" \\\"AcDbBlockReference\\\" )\"
\"9 -> (\\\"ID-A\\\" \\\"ID-B\\\" \\\"ID-NEW\\\" )\" \"10 -> nil\" \"11 -> 12.6365\" \"12 -> (3.0000 5.0000 0.0000 )\"
\"13 -> (3.0000 2.0000 0.0000 )\" \"14 -> (0.0000 0.0000 4.0000 0.0000 4.0000 3.0000 )\"
\"15 -> #a(0.0000 0.0000 4.0000 0.0000 4.0000 3.0000 )\" \"16 -> (3.0000 3.0000 0.0000 )\" \"17 -> (9.0000 9.0000 0.0000 )\"
\"18 -> (8.0000 9.0000 0.0000 )\" \"19 -> ((1.0000 1.0000 0.0000 ) (5.0000 5.0000 0.0000 ) )\"
\"20 -> (4.7321 2.0000 0.0000 1.2679 2.0000 0.0000 )\" \"21 -> a(4.7321 2.0000 0.0000 1.2679 2.0000 0.0000 )\"
\"22 -> (<AcDbCircle> )\" \"23 -> nil\" \"24 -> (13.0000 3.0000 0.0000 )\" \"25 -> (3.0000 13.0000 0.0000 )\" \"26 -> 0.5000\"
\"27 -> (6 \\\"ID-A\\\" )\" \"28 -> (\\\"ID-M\\\" 5 )\" \"29 -> (\\\"INSERT\\\" 1 )\" \"30 -> (1 \\\"in\\\" )\" \"31 -> 2\"
\"32 -> 3\" \"33 -> (<e> <e> <e> )\" \"34 -> (\\\"INSERT\\\" \\\"TEXT\\\" \\\"LWPOLYLINE\\\" \\\"CIRCLE\\\" \\\"LINE\\\" )\"
\"35 -> (\\\"AcDbLine\\\" \\\"AcDbPolyline\\\" \\\"AcDbBlockReference\\\" )\"
\"36 -> ((1000 . \\\"k\\\") (1070 . 5) (1040 . 2.5000) )\" \"37 -> \\\"val\\\"\" \"38 -> \\\"DICTIONARY\\\"\"
\"39 -> (1 \\\"b\\\" 2.5000 )\" \"40 -> (\\\"A\\\" \\\"a\\\" \\\"b\\\" \\\"c\\\" )\"
\"41 -> ((1 . \\\"y\\\") (2 . \\\"x\\\") )\" \"42 -> (\\\"a\\\" \\\"b\\\" \\\"\\\" \\\"c\\\" )\" \"43 -> \\\"x+y+z\\\"\"
\"44 -> \\\"1;2;3;\\\"\" \"45 -> ((1 3 5 ) (2 4 6 ) )\" \"46 -> (5.5000 7.5000 9.5000 )\" \"47 -> (1.0000 2.0000 0.0000 )\"
\"48 -> (1.0000 2.0000 0.0000 )\" \"49 -> T\" \"50 -> \\\"*Model_Space\\\"\" \"51 -> (\\\"ID-BL\\\" )\" \"52 -> 3\"
\"53 -> \\\"0\\\"\" \"54 -> T\" \"55 -> (1 30 )\" \"56 -> (660510 10 )\" \"58 -> (\\\"a\\\\\\\\Pb\\\" 1 )\"
\"59 -> (1 2 (5.0000 5.0000 0.0000 ) )\" \"60 -> ((-0.9836 0.0000 0.0000 ) (0.3994 0.5020 0.0000 ) )\"
\"62 -> (4.0000 4.0000 0.0000 )\" \"63 -> (\\\"AcDbCircle\\\" \\\"AcDbLine\\\" )\" \"64 -> (\\\"LINE\\\" nil )\"
\"65 -> (\\\"AcDbArc\\\" \\\"AcDbLine\\\" \\\"AcDbLine\\\" )\" \"66 -> 4\" \"67 -> (1.0000 12.2832 )\"
\"68 -> <AcDbLinetypeTable>\" \"69 -> (#0 #0 #\\\"Model\\\" )\" \"70 -> 6\" \"71 -> T\" \"72 -> (T nil T )\" \"73 -> <e>\"
\"74 -> \\\"AcDbLine\\\"\" \"75 -> \\\"AcDbBlockTableRecord\\\"\" \"76 -> \\\"ID-BL\\\"\" \"77 -> (2.0000 1.0000 1.5708 )\"
\"78 -> ((10 0.0000 0.0000 ) (42 . 0.5000) (10 4.0000 0.0000 ) (42 . 0.0000) (10 4.0000 3.0000 ) (42 . 0.0000) )\"
\"79 -> <e>\" \"80 -> \\\"LINE\\\"\" \"81 -> 8\"
\"82 -> (\\\"45.00\\\" \\\"3.142\\\" 5.0000 (2.0000 0.0000 0.0000 ) (1.0000 1.0000 ) )\"
\"83 -> (\\\"2023-02-24\\\" \\\"PLAN\\\" \\\".lsp\\\" )\"")))

(test more-idioms-of-every-day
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
(foreach id-f '(
 (progn (command \"_.ZOOM\" \"_W\" \"-20,-20\" \"20,20\") (setq id-s (ssget \"_W\" '(0.5 0.5) '(5.5 5.5))) (if id-s (mapcar '(lambda (e) (cdr (assoc 0 (entget e)))) (vl-remove-if 'listp (mapcar 'cadr (ssnamex id-s))))))
 (progn (setq id-s (ssget \"_C\" '(4.5 1.5) '(4.9 2.5) '((0 . \"LINE\")))) (if id-s (sslength id-s)))
 (progn (setq id-s (ssget \"_F\" '((-1.0 2.0) (9.0 2.1)))) (if id-s (acad_strlsort (mapcar '(lambda (e) (cdr (assoc 0 (entget e)))) (vl-remove-if 'listp (mapcar 'cadr (ssnamex id-s)))))))
 (progn (setq id-s (ssget \"_CP\" '((0.0 0.0) (6.0 0.0) (3.0 6.0)))) (if id-s (sslength id-s)))
 (progn (setq id-s (ssget \"_WP\" '((-1.0 -1.0) (9.0 -1.0) (3.0 16.0)))) (if id-s (sslength id-s)))
 (progn (setq id-s (ssget '(1.0 2.0))) (if id-s (cdr (assoc 0 (entget (ssname id-s 0))))))
 (progn (setq id-s (ssget \"_X\" '((0 . \"LINE\")))) (sssetfirst nil id-s) (setq id-k (ssget \"_I\")) (sssetfirst nil nil) (if id-k (sslength id-k)))
 (progn (command \"_.LINE\" \"0,0\" \"1,1\" \"\") (setq id-s (ssget \"_L\")) (cdr (assoc 11 (entget (ssname id-s 0)))))
 (progn (command \"_.SELECT\" id-l id-c \"\") (sslength (ssget \"_P\")))
 (cdr (assoc 0 (entget (car (nentselp '(7.0 6.0 0.0))))))
 (progn (setq id-r (nentselp '(8.0 7.0 0.0))) (list (length id-r) (cdr (assoc 0 (entget (car id-r)))) (caddr id-r)))
 (progn (setq id-k (vla-get-layouts id-doc) id-r nil) (vlax-for x id-k (setq id-r (cons (vla-get-taborder x) id-r))) (vl-sort id-r '<))
 (length (layoutlist))
 (progn (setq id-k (vla-add (vla-get-layouts id-doc) \"ID-LAY\")) (setq id-r (list (vla-get-name id-k) (if (member \"ID-LAY\" (layoutlist)) \"listed\") (vla-get-count (vla-get-block id-k)))) (vla-delete id-k) id-r)
 (progn (setq id-k (vla-get-activelayout id-doc)) (list (vla-get-name id-k) (vla-get-modeltype id-k) (vla-get-plotrotation id-k)))
 (progn (setq id-k (vla-addtable id-ms (vlax-3d-point 0 0 0) 3 2 1.0 5.0)) (vla-settext id-k 1 0 \"a\") (vla-settext id-k 1 1 \"2.5\") (list (vla-get-rows id-k) (vla-get-columns id-k) (vla-gettext id-k 1 1) (vla-getcolumnwidth id-k 1)))
 (progn (setq id-k (vla-addtable id-ms (vlax-3d-point 0 0 0) 4 3 1.0 5.0)) (vla-mergecells id-k 1 2 0 1) (vla-insertrows id-k 2 1.0 1) (vla-deletecolumns id-k 2 1) (list (vla-get-rows id-k) (vla-get-columns id-k) (vla-ismergedcell id-k 1 0 'a 'b 'c 'd)))
 (progn (setq id-k (vla-adddimaligned id-ms (vlax-3d-point 0 0 0) (vlax-3d-point 4 3 0) (vlax-3d-point 0 5 0))) (vla-put-textoverride id-k \"<> mm\") (list (vla-get-measurement id-k) (cdr (assoc 1 (entget (entlast)))) (cdr (assoc 70 (entget (entlast))))))
 (progn (setq id-k (vla-adddimrotated id-ms (vlax-3d-point 0 0 0) (vlax-3d-point 4 3 0) (vlax-3d-point 0 5 0) 0.0)) (vla-put-textcolor id-k 1) (vla-put-arrowheadsize id-k 0.3) (list (vla-get-measurement id-k) (cdr (assoc -3 (entget (entlast) '(\"ACAD\"))))))
 (progn (command \"_.DIMLINEAR\" \"0,0\" \"4,0\" \"2,2\") (list (cdr (assoc 0 (entget (entlast)))) (cdr (assoc 42 (entget (entlast))))))
 (progn (command \"_.-HATCH\" \"_P\" \"SOLID\" \"_S\" id-c \"\" \"\") (list (cdr (assoc 0 (entget (entlast)))) (cdr (assoc 2 (entget (entlast)))) (vlax-get (id-o (entlast)) 'area)))
 (progn (setq id-k (vla-addhatch id-ms achatchpatterntypepredefined \"ANSI31\" :vlax-true)) (vlax-invoke id-k 'appendouterloop (list (id-o id-c))) (vla-evaluate id-k) (vla-put-patternscale id-k 2.0) (list (vla-get-numberofloops id-k) (vla-get-area id-k)))
 (progn (setq id-k (vlax-invoke id-ms 'addregion (list (id-o id-c)))) (list (length id-k) (vla-get-area (car id-k)) (vlax-get (car id-k) 'centroid)))
 (progn (command \"_.REGION\" id-pl \"\") (list (cdr (assoc 0 (entget (entlast)))) (null (entget id-pl))))
 (progn (command \"_.EXPLODE\" id-i) (if (> (getvar \"CMDACTIVE\") 0) (command \"\")) (setq id-e id-i id-k nil) (while (setq id-e (entnext id-e)) (setq id-k (cons (cdr (assoc 0 (entget id-e))) id-k))) (reverse id-k))
 (progn (command \"_.-BLOCK\" \"ID-NB\" \"0,0\" id-l id-c \"\") (list (null (entget id-l)) (cdr (assoc 0 (entget (cdr (assoc -2 (tblsearch \"BLOCK\" \"ID-NB\"))))))))
 (progn (setq id-k (vla-add (vla-get-blocks id-doc) (vlax-3d-point 0 0 0) \"ID-VB\")) (vla-addline id-k (vlax-3d-point 0 0 0) (vlax-3d-point 1 0 0)) (setq id-r (vla-insertblock id-ms (vlax-3d-point 2 2 0) \"ID-VB\" 1 1 1 0)) (list (vla-get-name id-r) (vla-get-count id-k)))
 (progn (setq id-r nil) (vlax-for x (vla-item (vla-get-blocks id-doc) \"ID-BL\") (if (= \"AcDbCircle\" (vla-get-objectname x)) (progn (vla-put-radius x 1.5) (setq id-r (vla-get-radius x))))) (vla-regen id-doc acallviewports) id-r)
 (progn (command \"_.-GROUP\" \"_C\" \"ID-G\" \"d\" id-l id-c \"\") (length (vl-remove-if-not '(lambda (x) (= 340 (car x))) (dictsearch (cdr (assoc -1 (dictsearch (namedobjdict) \"ACAD_GROUP\"))) \"ID-G\"))))
 (progn (setq id-k (vla-add (vla-get-groups id-doc) \"ID-G2\")) (vlax-invoke id-k 'appenditems (list (id-o id-l) (id-o id-c))) (vla-get-count id-k))
 (progn (command \"_.TRIM\" id-c \"\" (list id-l '(1.05 2.0 0.0)) \"\") (list (cdr (assoc 10 (entget id-l))) (cdr (assoc 11 (entget id-l)))))
 (progn (command \"_.EXTEND\" id-pl \"\" (list id-l '(1.1 2.0 0.0)) \"\") (list (cdr (assoc 10 (entget id-l))) (cdr (assoc 11 (entget id-l)))))
 (progn (setvar \"FILLETRAD\" 0.5) (command \"_.FILLET\" \"_P\" id-pl) (cdr (assoc 90 (entget id-pl))))
 (progn (command \"_.OFFSET\" 0.5 id-pl '(9.0 0.0 0.0) \"\") (vlax-get (id-o (entlast)) 'area))
 (progn (command \"_.ROTATE\" id-l \"\" \"0,0\" 90) (list (cdr (assoc 10 (entget id-l))) (cdr (assoc 11 (entget id-l)))))
 (progn (command \"_.SCALE\" id-c \"\" \"0,0\" 2) (cdr (assoc 40 (entget id-c))))
 (progn (command \"_.MIRROR\" id-l \"\" \"0,0\" \"0,1\" \"_Y\") (list (null (entget id-l)) (cdr (assoc 10 (entget (entlast))))))
 (progn (command \"_.STRETCH\" \"_C\" \"4.5,1.5\" \"5.5,2.5\" \"\" \"0,0\" \"1,0\") (cdr (assoc 11 (entget id-l))))
 (progn (command \"_.BREAK\" id-l \"2,2\" \"3,2\") (list (cdr (assoc 11 (entget id-l))) (cdr (assoc 10 (entget (entlast))))))
 (progn (command \"_.LENGTHEN\" \"_DE\" 1 (list id-l '(4.9 2.0 0.0)) \"\") (cdr (assoc 11 (entget id-l))))
 (progn (command \"_.-ARRAY\" id-c \"\" \"_R\" 2 3 10 20) (sslength (ssget \"_X\" '((0 . \"CIRCLE\")))))
 (progn (command \"_.DIVIDE\" id-l 4) (sslength (ssget \"_X\" '((0 . \"POINT\")))))
 (progn (command \"_.MEASURE\" id-l 1.5) (sslength (ssget \"_X\" '((0 . \"POINT\")))))
 (progn (command \"_.-PURGE\" \"_B\" \"ID-NB\" \"_N\") (null (tblsearch \"BLOCK\" \"ID-NB\")))
 (progn (command \"_.-RENAME\" \"_LA\" \"ID-A\" \"ID-RA\") (setq id-r (cdr (assoc 8 (entget id-l)))) (command \"_.-RENAME\" \"_LA\" \"ID-RA\" \"ID-A\") id-r)
 (progn (command \"_.UCS\" \"_W\") (command \"_.UCS\" \"_Z\" 90) (setq id-r (list (trans '(1.0 0.0 0.0) 1 0) (getvar \"UCSXDIR\"))) (command \"_.LINE\" \"1,0\" \"2,0\" \"\") (setq id-r (append id-r (list (cdr (assoc 11 (entget (entlast))))))) (command \"_.UCS\" \"_W\") id-r)
 (progn (command \"_.UNDO\" \"_BE\") (command \"_.ERASE\" id-l \"\") (command \"_.UNDO\" \"_E\") (command \"_.UNDO\" 1) (cdr (assoc 0 (entget id-l))))
 (progn (command \"_.CHANGE\" id-tx \"\" \"_P\" \"_LA\" \"0\" \"\") (cdr (assoc 8 (entget id-tx))))
 (progn (command \"_.MATCHPROP\" id-l id-c \"\") (list (cdr (assoc 8 (entget id-c))) (cdr (assoc 62 (entget id-c)))))
 (progn (command \"_.-TEXT\" \"_J\" \"_MC\" \"3,3\" 1.5 0 \"abc\") (mapcar '(lambda (c) (cdr (assoc c (entget (entlast))))) '(0 1 40 72 73)))
 (progn (command \"_.-MTEXT\" \"0,0\" \"_W\" 10 \"l1\" \"l2\" \"\") (mapcar '(lambda (c) (cdr (assoc c (entget (entlast))))) '(0 1 41)))
 (progn (command \"_.PLINE\" \"0,0\" \"_W\" 0.2 0.2 \"5,0\" \"_A\" \"5,2\" \"_L\" \"0,2\" \"_C\") (mapcar '(lambda (c) (cdr (assoc c (entget (entlast))))) '(0 90 70 43)))
 (progn (command \"_.RECTANG\" \"0,0\" \"3,2\") (vlax-curve-getarea (entlast)))
 (progn (command \"_.POLYGON\" 6 \"0,0\" \"_I\" 2) (cdr (assoc 90 (entget (entlast)))))
 (progn (command \"_.ARC\" \"0,0\" \"1,1\" \"2,0\") (mapcar '(lambda (c) (cdr (assoc c (entget (entlast))))) '(0 40 50 51)))
 (progn (command \"_.ELLIPSE\" \"0,0\" \"4,0\" \"1\") (mapcar '(lambda (c) (cdr (assoc c (entget (entlast))))) '(0 10 11 40)))
 (progn (command \"_.SPLINE\" \"0,0\" \"1,1\" \"2,0\" \"\" \"\" \"\") (mapcar '(lambda (c) (cdr (assoc c (entget (entlast))))) '(0 71 74)))
 (progn (command \"_.JOIN\" id-l \"\") (cdr (assoc 0 (entget id-l))))
 (progn (entmake '((0 . \"LINE\") (10 5.0 2.0 0.0) (11 6.0 3.0 0.0))) (command \"_.PEDIT\" \"_M\" id-l (entlast) \"\" \"_Y\" \"_J\" 0.0 \"\") (mapcar '(lambda (c) (cdr (assoc c (entget (entlast))))) '(0 90)))
 (progn (command \"_.DRAWORDER\" id-l \"\" \"_F\") (setq id-d (vla-getextensiondictionary id-ms)) (vla-get-objectname (vla-item id-d \"ACAD_SORTENTS\")))
 (progn (setq id-f1 (vl-filename-mktemp \"idt\" nil \".txt\") id-k (open id-f1 \"w\")) (write-line \"l1\" id-k) (princ \"l2\" id-k) (close id-k) (setq id-k (open id-f1 \"a\")) (write-line \"x\" id-k) (close id-k) (setq id-k (open id-f1 \"r\") id-r nil) (while (setq id-x (read-line id-k)) (setq id-r (cons id-x id-r))) (close id-k) (vl-file-delete id-f1) (reverse id-r))
 (progn (setq id-e *error*) (defun *error* (m) (setq id-r m) (princ)) (setq id-k (vl-catch-all-apply '/ '(1 0)) *error* id-e) (vl-catch-all-error-p id-k))
 (progn (initget \"Yes No\") 1)
 (progn (command \"_.LAYFRZ\" id-c \"\") (setq id-r (logand 1 (cdr (assoc 70 (tblsearch \"LAYER\" \"ID-B\"))))) (command \"_.LAYTHW\") id-r)
 (progn (command \"_.-LAYER\" \"_OFF\" \"ID-B\" \"\") (setq id-r (cdr (assoc 62 (tblsearch \"LAYER\" \"ID-B\")))) (command \"_.-LAYER\" \"_ON\" \"ID-B\" \"\") id-r)
 (progn (vlax-for x (vla-get-layers id-doc) (vl-catch-all-apply 'vla-put-lock (list x :vlax-false))) (cdr (assoc 70 (tblsearch \"LAYER\" \"ID-A\"))))
 (progn (command \"_.XLINE\" \"_H\" \"0,3\" \"\") (mapcar '(lambda (c) (cdr (assoc c (entget (entlast))))) '(0 10 11)))
 (progn (command \"_.LEADER\" \"0,0\" \"2,2\" \"\" \"note\" \"\") (cdr (assoc 1 (entget (entlast)))))
)
  (id-t id-f))
(id-clean) (setvar \"CLAYER\" \"0\")"))
    (%more-group-values-give :autocad-2022 program "\"1 -> (\\\"TEXT\\\" \\\"CIRCLE\\\" \\\"LINE\\\" )\" \"2 -> 1\" \"3 -> (\\\"CIRCLE\\\" \\\"LWPOLYLINE\\\" )\" \"7 -> 1\"
\"8 -> (1.0000 1.0000 0.0000 )\" \"9 -> 2\" \"10 -> \\\"CIRCLE\\\"\"
\"11 -> (4 \\\"CIRCLE\\\" ((1.0000 0.0000 0.0000 7.0000 ) (0.0000 1.0000 0.0000 7.0000 ) (0.0000 0.0000 1.0000 0.0000 ) (0.0000 0.0000 0.0000 1.0000 ) ) )\"
\"12 -> (0 1 2 )\" \"13 -> 2\" \"14 -> (\\\"ID-LAY\\\" \\\"listed\\\" 0 )\" \"17 -> (5 2 :vlax-true )\"
\"18 -> (5.0000 \\\"<> mm\\\" 33 )\"
\"19 -> (4.0000 ((\\\"ACAD\\\" (1000 . \\\"DSTYLE\\\") (1002 . \\\"{\\\") (1070 . 41) (1040 . 0.3000) (1070 . 178) (1070 . 1) (1002 . \\\"}\\\") ) ) )\"
\"20 -> (\\\"DIMENSION\\\" 4.0000 )\" \"21 -> (\\\"HATCH\\\" \\\"SOLID\\\" 12.5664 )\" \"22 -> (1 12.5664 )\"
\"23 -> (1 12.5664 (3.0000 3.0000 ) )\" \"24 -> (\\\"REGION\\\" T )\"
\"25 -> (\\\"CIRCLE\\\" \\\"ATTDEF\\\" \\\"ATTDEF\\\" )\" \"26 -> (T \\\"LINE\\\" )\" \"27 -> (\\\"ID-VB\\\" 1 )\"
\"28 -> 1.5000\" \"29 -> 2\" \"30 -> 2\" \"32 -> ((1.0000 2.0000 0.0000 ) (5.0000 2.0000 0.0000 ) )\" \"33 -> 6\"
\"34 -> 16.1717\" \"35 -> ((-2.0000 1.0000 0.0000 ) (-2.0000 5.0000 0.0000 ) )\" \"36 -> 4.0000\"
\"37 -> (nil (7.0000 7.0000 0.0000 ) )\" \"38 -> (6.0000 2.0000 0.0000 )\"
\"39 -> ((2.0000 2.0000 0.0000 ) (3.0000 2.0000 0.0000 ) )\" \"40 -> (6.0000 2.0000 0.0000 )\" \"41 -> 6\" \"42 -> 3\"
\"43 -> 2\" \"44 -> T\" \"45 -> \\\"ID-RA\\\"\"
\"46 -> ((0.0000 1.0000 0.0000 ) (0.0000 1.0000 0.0000 ) (0.0000 2.0000 0.0000 ) )\" \"47 -> \\\"LINE\\\"\"
\"48 -> \\\"0\\\"\" \"49 -> (\\\"ID-A\\\" 1 )\" \"50 -> (\\\"TEXT\\\" \\\"abc\\\" 1.5000 1 2 )\"
\"51 -> (\\\"MTEXT\\\" \\\"l1\\\\\\\\Pl2\\\" 10.0000 )\" \"52 -> (\\\"LWPOLYLINE\\\" 4 1 0.2000 )\" \"53 -> 6.0000\"
\"54 -> 6\" \"55 -> (\\\"ARC\\\" 1.0000 0.0000 3.1416 )\"
\"56 -> (\\\"ELLIPSE\\\" (2.0000 0.0000 0.0000 ) (-2.0000 0.0000 0.0000 ) 0.5000 )\" \"57 -> (\\\"SPLINE\\\" 3 3 )\"
\"58 -> \\\"LINE\\\"\" \"59 -> (\\\"LWPOLYLINE\\\" 3 )\" \"60 -> \\\"AcDbSortentsTable\\\"\"
\"61 -> (\\\"l1\\\" \\\"l2x\\\" )\" \"62 -> T\" \"63 -> 1\" \"64 -> 0\" \"65 -> -3\" \"66 -> 0\"
\"67 -> (\\\"XLINE\\\" (0.0000 3.0000 0.0000 ) (1.0000 0.0000 0.0000 ) )\" \"68 -> \\\"note\\\"\"")
    (%more-group-values-give :bricscad-v25 program "\"1 -> (\\\"TEXT\\\" \\\"CIRCLE\\\" \\\"LINE\\\" )\" \"2 -> 1\" \"3 -> (\\\"CIRCLE\\\" \\\"LWPOLYLINE\\\" )\" \"4 -> 4\"
\"7 -> 1\" \"8 -> (1.0000 1.0000 0.0000 )\" \"9 -> 2\" \"10 -> \\\"CIRCLE\\\"\"
\"11 -> (4 \\\"CIRCLE\\\" ((1.0000 0.0000 0.0000 7.0000 ) (0.0000 1.0000 0.0000 7.0000 ) (0.0000 0.0000 1.0000 0.0000 ) (0.0000 0.0000 0.0000 1.0000 ) ) )\"
\"12 -> (0 1 2 )\" \"13 -> 2\" \"14 -> (\\\"ID-LAY\\\" \\\"listed\\\" 0 )\" \"15 -> (\\\"Model\\\" :VLAX-TRUE 0 )\"
\"17 -> (5 2 :VLAX-TRUE )\" \"18 -> (5.0000 \\\"<> mm\\\" 33 )\" \"20 -> (\\\"DIMENSION\\\" 4.0000 )\"
\"21 -> (\\\"HATCH\\\" \\\"SOLID\\\" 12.5664 )\" \"22 -> (1 12.5664 )\" \"23 -> (1 12.5664 (3.0000 3.0000 ) )\"
\"24 -> (\\\"REGION\\\" T )\" \"25 -> (\\\"CIRCLE\\\" \\\"ATTDEF\\\" \\\"ATTDEF\\\" )\" \"27 -> (\\\"ID-VB\\\" 1 )\"
\"28 -> 1.5000\" \"29 -> 2\" \"30 -> 2\" \"31 -> ((1.2679 2.0000 0.0000 ) (5.0000 2.0000 0.0000 ) )\"
\"32 -> ((1.0000 2.0000 0.0000 ) (5.0000 2.0000 0.0000 ) )\" \"33 -> 4\" \"34 -> 16.1717\"
\"35 -> ((-2.0000 1.0000 0.0000 ) (-2.0000 5.0000 0.0000 ) )\" \"36 -> 4.0000\" \"37 -> (nil (7.0000 7.0000 0.0000 ) )\"
\"38 -> (6.0000 2.0000 0.0000 )\" \"39 -> ((2.0000 2.0000 0.0000 ) (3.0000 2.0000 0.0000 ) )\"
\"40 -> (6.0000 2.0000 0.0000 )\" \"41 -> 6\" \"42 -> 3\" \"43 -> 2\" \"44 -> T\" \"45 -> \\\"ID-RA\\\"\"
\"46 -> ((0.0000 1.0000 0.0000 ) (0.0000 1.0000 0.0000 ) (0.0000 2.0000 0.0000 ) )\" \"47 -> \\\"LINE\\\"\"
\"48 -> \\\"0\\\"\" \"49 -> (\\\"ID-A\\\" 1 )\" \"50 -> (\\\"TEXT\\\" \\\"abc\\\" 1.5000 1 2 )\"
\"51 -> (\\\"MTEXT\\\" \\\"l1\\\\\\\\Pl2\\\" 10.0000 )\" \"52 -> (\\\"LWPOLYLINE\\\" 4 1 0.2000 )\" \"53 -> 6.0000\"
\"54 -> 6\" \"55 -> (\\\"ARC\\\" 1.0000 0.0000 3.1416 )\"
\"56 -> (\\\"ELLIPSE\\\" (2.0000 0.0000 0.0000 ) (-2.0000 0.0000 0.0000 ) 0.5000 )\" \"57 -> (\\\"SPLINE\\\" 3 3 )\"
\"58 -> \\\"LINE\\\"\" \"60 -> \\\"AcDbSortentsTable\\\"\" \"61 -> (\\\"l1\\\" \\\"l2x\\\" )\" \"62 -> T\" \"63 -> 1\"
\"64 -> 1\" \"65 -> -3\" \"66 -> 0\" \"67 -> (\\\"XLINE\\\" (0.0000 3.0000 0.0000 ) (1.0000 0.0000 0.0000 ) )\"
\"68 -> \\\"note\\\"\"")))

(test details-of-idioms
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
(defun id-ty (e) (cdr (assoc 0 (entget e))))
(defun id-all (idq-s) (if idq-s (acad_strlsort (mapcar 'id-ty (vl-remove-if 'listp (mapcar 'cadr (ssnamex idq-s)))))))
(defun id-run (idr-l / idr-r) (foreach idr-x idr-l (command idr-x) (setq idr-r (cons (list (getvar \"CMDACTIVE\") (getvar \"CMDNAMES\")) idr-r))) (repeat 3 (if (> (getvar \"CMDACTIVE\") 0) (command))) (reverse idr-r))
(foreach id-f '(
 (list (getvar \"TRIMEXTENDMODE\") (getvar \"PEDITACCEPT\") (getvar \"PICKBOX\") (getvar \"VIEWSIZE\") (getvar \"EXPERT\") (getvar \"ATTREQ\") (getvar \"INSUNITS\"))
 (id-all (ssget \"_CP\" '((0.0 0.0) (6.0 0.0) (3.0 6.0))))
 (id-all (ssget \"_CP\" '((0.0 0.0) (6.0 0.0) (6.0 6.0) (0.0 6.0))))
 (id-all (ssget \"_WP\" '((-1.0 -1.0) (9.0 -1.0) (3.0 16.0))))
 (id-all (ssget \"_WP\" '((-1.0 -1.0) (6.0 -1.0) (6.0 6.0) (-1.0 6.0))))
 (id-all (ssget \"_W\" '(-1.0 -1.0) '(6.0 6.0)))
 (id-all (ssget \"_WP\" '((-1.0 -1.1) (6.0 -1.1) (6.0 6.0) (-1.0 6.0))))
 (id-all (ssget \"_CP\" '((1.0 2.5) (6.0 2.5) (6.0 6.0))))
 (id-all (ssget \"_CP\" '((0.9 0.9) (1.3 0.9) (1.1 1.7))))
 (id-all (ssget \"_CP\" '((0.0 0.0) (6.0 0.1) (3.0 6.0))))
 (id-all (ssget \"_CP\" '((0.1 0.2) (6.0 0.1) (3.0 6.0))))
 (id-run (list \"_.-BLOCK\" \"ID-NB\" \"0,0\" id-l id-c \"\"))
 (progn (if (tblobjname \"BLOCK\" \"ID-NB\") (setq id-r \"there\") (setq id-r \"none\")) (id-run (list \"_.-BLOCK\" \"ID-NC\" '(0.0 0.0 0.0) id-l \"\")) (list id-r (null (tblobjname \"BLOCK\" \"ID-NC\")) (null (entget id-l))))
 (progn (id-run (list \"_.-BLOCK\" \"ID-ND\" \"0,0\" (ssadd id-l (ssadd id-c)) \"\")) (list (null (tblobjname \"BLOCK\" \"ID-ND\")) (null (entget id-l))))
 (progn (entmake '((0 . \"LINE\") (10 5.0 2.0 0.0) (11 6.0 3.0 0.0))) (list (id-run (list \"_.PEDIT\" \"_M\" id-l (entlast) \"\" \"_Y\" \"_J\" 0.0 \"\")) (id-ty (entlast))))
 (progn (entmake '((0 . \"LINE\") (10 5.0 2.0 0.0) (11 6.0 3.0 0.0))) (list (id-run (list \"_.PEDIT\" \"_M\" id-l (entlast) \"\" \"_J\" 0.0 \"\")) (id-ty (entlast))))
 (progn (entmake '((0 . \"LINE\") (10 5.0 2.0 0.0) (11 6.0 3.0 0.0))) (setq id-k (entlast)) (list (id-run (list \"_.PEDIT\" id-l \"_Y\" \"_J\" id-k \"\" \"\")) (id-ty (entlast))))
 (progn (entmake '((0 . \"LINE\") (10 5.0 2.0 0.0) (11 6.0 3.0 0.0))) (setq id-k (entlast)) (list (id-run (list \"_.PEDIT\" id-l \"_J\" id-k \"\" \"\")) (id-ty (entlast))))
 (list (id-run (list \"_.PEDIT\" \"_M\" id-pl \"\" \"_W\" 0.2 \"\")) (cdr (assoc 43 (entget id-pl))))
 (mapcar 'vla-get-objectname (vlax-invoke id-doc 'copyobjects (list (id-o id-c) (id-o id-l) (id-o id-tx) (id-o id-pl)) id-ms))
 (mapcar 'vla-get-objectname (vlax-invoke id-doc 'copyobjects (list (id-o id-pl) (id-o id-tx) (id-o id-c)) (vla-add (vla-get-blocks id-doc) (vlax-3d-point 0 0 0) \"ID-CB\")))
 (progn (setq id-r nil) (vlax-for x (vla-item (vla-get-blocks id-doc) \"ID-CB\") (setq id-r (cons (vla-get-objectname x) id-r))) (reverse id-r))
 (progn (vlax-invoke id-doc 'copyobjects (list (id-o id-c) (id-o id-l)) id-ms) (setq id-r nil id-e id-tx) (vlax-for x id-ms (setq id-r (cons (vla-get-objectname x) id-r))) (reverse id-r))
 (mapcar 'vla-get-objectname (vlax-safearray->list (vlax-variant-value (vla-copyobjects id-doc (vlax-safearray-fill (vlax-make-safearray vlax-vbobject '(0 . 2)) (list (id-o id-c) (id-o id-l) (id-o id-tx)))))))
 (progn (setq id-m nil id-k (vlax-invoke-method id-doc 'copyobjects (vlax-safearray-fill (vlax-make-safearray vlax-vbobject '(0 . 1)) (list (id-o id-c) (id-o id-l))) id-ms 'id-m)) (list id-k id-m))
 (progn (setq id-k (vlax-invoke (id-o id-i) 'explode)) (mapcar 'vla-get-objectname id-k))
 (progn (setq id-k (vlax-invoke (id-o id-c) 'arrayrectangular 2 2 1 10.0 20.0 0.0)) (mapcar '(lambda (o) (vlax-get o 'center)) id-k))
 (progn (setq id-k (vlax-invoke (id-o id-c) 'arraypolar 4 6.2831853 '(0.0 0.0 0.0))) (mapcar '(lambda (o) (vlax-get o 'center)) id-k))
)
  (id-t id-f))
(id-clean) (setvar \"CLAYER\" \"0\")"))
    (%more-group-values-give :autocad-2022 program "\"3 -> (\\\"CIRCLE\\\" \\\"LINE\\\" \\\"LWPOLYLINE\\\" \\\"TEXT\\\" )\" \"8 -> (\\\"CIRCLE\\\" \\\"LWPOLYLINE\\\" )\"
\"9 -> (\\\"LWPOLYLINE\\\" \\\"TEXT\\\" )\" \"13 -> (\\\"there\\\" nil T )\" \"14 -> (nil T )\"
\"15 -> (((1 \\\"PEDIT\\\" ) (1 \\\"PEDIT\\\" ) (1 \\\"PEDIT\\\" ) (1 \\\"PEDIT\\\" ) (1 \\\"PEDIT\\\" ) (1 \\\"PEDIT\\\" ) (1 \\\"PEDIT\\\" ) (1 \\\"PEDIT\\\" ) (0 \\\"\\\" ) ) \\\"LWPOLYLINE\\\" )\"
\"20 -> (\\\"AcDbLine\\\" \\\"AcDbCircle\\\" \\\"AcDbPolyline\\\" \\\"AcDbText\\\" )\"
\"21 -> (\\\"AcDbCircle\\\" \\\"AcDbPolyline\\\" \\\"AcDbText\\\" )\"
\"22 -> (\\\"AcDbPolyline\\\" \\\"AcDbText\\\" \\\"AcDbCircle\\\" )\"
\"23 -> (\\\"AcDbLine\\\" \\\"AcDbCircle\\\" \\\"AcDbPolyline\\\" \\\"AcDbText\\\" \\\"AcDbBlockReference\\\" \\\"AcDbCircle\\\" \\\"AcDbLine\\\" )\"
\"24 -> (\\\"AcDbLine\\\" \\\"AcDbCircle\\\" \\\"AcDbText\\\" )\"
\"26 -> (\\\"AcDbCircle\\\" \\\"AcDbAttributeDefinition\\\" \\\"AcDbAttributeDefinition\\\" )\"
\"27 -> ((3.0000 13.0000 0.0000 ) (23.0000 3.0000 0.0000 ) (23.0000 13.0000 0.0000 ) )\"
\"28 -> ((-4.0981 1.0981 0.0000 ) (1.0981 -4.0981 0.0000 ) (3.0000 3.0000 0.0000 ) )\"")
    (%more-group-values-give :bricscad-v25 program "\"2 -> (\\\"CIRCLE\\\" \\\"LINE\\\" \\\"LWPOLYLINE\\\" \\\"TEXT\\\" )\"
\"3 -> (\\\"CIRCLE\\\" \\\"LINE\\\" \\\"LWPOLYLINE\\\" \\\"TEXT\\\" )\"
\"7 -> (\\\"CIRCLE\\\" \\\"LINE\\\" \\\"LWPOLYLINE\\\" \\\"TEXT\\\" )\" \"8 -> (\\\"CIRCLE\\\" \\\"LWPOLYLINE\\\" )\"
\"9 -> (\\\"LWPOLYLINE\\\" \\\"TEXT\\\" )\" \"10 -> (\\\"CIRCLE\\\" \\\"LINE\\\" \\\"LWPOLYLINE\\\" \\\"TEXT\\\" )\"
\"11 -> (\\\"CIRCLE\\\" \\\"LINE\\\" \\\"LWPOLYLINE\\\" \\\"TEXT\\\" )\" \"13 -> (\\\"there\\\" nil T )\" \"14 -> (nil T )\"
\"20 -> (\\\"AcDbCircle\\\" \\\"AcDbLine\\\" \\\"AcDbText\\\" \\\"AcDbPolyline\\\" )\"
\"21 -> (\\\"AcDbPolyline\\\" \\\"AcDbText\\\" \\\"AcDbCircle\\\" )\"
\"22 -> (\\\"AcDbPolyline\\\" \\\"AcDbText\\\" \\\"AcDbCircle\\\" )\"
\"23 -> (\\\"AcDbLine\\\" \\\"AcDbCircle\\\" \\\"AcDbPolyline\\\" \\\"AcDbText\\\" \\\"AcDbBlockReference\\\" \\\"AcDbCircle\\\" \\\"AcDbLine\\\" )\"
\"24 -> (\\\"AcDbCircle\\\" \\\"AcDbLine\\\" \\\"AcDbText\\\" )\" \"25 -> (#a(<AcDbCircle> <AcDbLine> ) nil )\"
\"26 -> (\\\"AcDbCircle\\\" \\\"AcDbAttributeDefinition\\\" \\\"AcDbAttributeDefinition\\\" )\"
\"27 -> ((23.0000 3.0000 0.0000 ) (3.0000 13.0000 0.0000 ) (23.0000 13.0000 0.0000 ) )\"
\"28 -> ((-4.0981 1.0981 0.0000 ) (1.0981 -4.0981 0.0000 ) (3.0000 3.0000 0.0000 ) )\"")))
