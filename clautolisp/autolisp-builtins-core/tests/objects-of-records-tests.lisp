(in-package #:clautolisp.autolisp-builtins-core.tests)

(in-suite autolisp-builtins-core-suite)

;;;; The ActiveX objects of the records of the symbol tables, from their entity names, and Delete of records in use: the answers of
;;;; AutoCAD 2022 and BricsCAD V25, 2026-12-30: probe-objects-of-records.lsp, probe-delete-records-in-use.lsp

(test objects-of-the-records-of-tables
  (let ((program "(defun ro-out (og-s) (if (vl-string-search \" -> \" og-s) (og-out og-s)))
(vl-load-com)
(setvar \"CMDECHO\" 0) (setvar \"OSMODE\" 0) (setvar \"DIMZIN\" 0)
(setq ro-doc (vla-get-activedocument (vlax-get-acad-object)))
(defun ro-t (rot-f / rot-r) (setq rot-r (vl-catch-all-apply 'eval (list rot-f))) (if (vl-catch-all-error-p rot-r) \"ERROR\" (vl-prin1-to-string rot-r)))
(defun ro-get (rog-o rog-n / rog-r) (setq rog-r (vl-catch-all-apply 'vlax-get (list rog-o rog-n)))
  (cond ((vl-catch-all-error-p rog-r) \"ERROR\") ((= 'VLA-OBJECT (type rog-r)) (strcat \"<\" (ro-get rog-r \"ObjectName\") \">\")) (T (vl-prin1-to-string rog-r))))
(entmake '((0 . \"LAYER\") (100 . \"AcDbSymbolTableRecord\") (100 . \"AcDbLayerTableRecord\") (2 . \"RO-L\") (70 . 0) (62 . 5) (6 . \"Continuous\")))
(entmake '((0 . \"LTYPE\") (100 . \"AcDbSymbolTableRecord\") (100 . \"AcDbLinetypeTableRecord\") (2 . \"RO-T\") (70 . 0) (3 . \"text\") (72 . 65) (73 . 2) (40 . 1.5) (49 . 1.0) (74 . 0) (49 . -0.5) (74 . 0)))
(entmake '((0 . \"STYLE\") (100 . \"AcDbSymbolTableRecord\") (100 . \"AcDbTextStyleTableRecord\") (2 . \"RO-S\") (70 . 0) (40 . 0.0) (41 . 0.8) (50 . 0.0) (71 . 0) (42 . 2.5) (3 . \"txt\") (4 . \"\")))
(entmake '((0 . \"DIMSTYLE\") (100 . \"AcDbSymbolTableRecord\") (100 . \"AcDbDimStyleTableRecord\") (2 . \"RO-D\") (70 . 0)))
(entmake '((0 . \"UCS\") (100 . \"AcDbSymbolTableRecord\") (100 . \"AcDbUCSTableRecord\") (2 . \"RO-U\") (70 . 0) (10 0.0 0.0 0.0) (11 1.0 0.0 0.0) (12 0.0 1.0 0.0)))
(entmake '((0 . \"VIEW\") (100 . \"AcDbSymbolTableRecord\") (100 . \"AcDbViewTableRecord\") (2 . \"RO-V\") (70 . 0) (40 . 10.0) (10 0.0 0.0) (41 . 10.0) (11 0.0 0.0 1.0) (12 0.0 0.0 0.0) (42 . 50.0) (43 . 0.0) (44 . 0.0) (50 . 0.0) (71 . 0)))
(regapp \"RO-A\")
(entmake '((0 . \"BLOCK\") (2 . \"RO-B\") (70 . 0) (10 0.0 0.0 0.0))) (entmake '((0 . \"LINE\") (8 . \"0\") (10 0.0 0.0 0.0) (11 1.0 0.0 0.0))) (entmake '((0 . \"ENDBLK\")))
(defun ro-show (ros-n ros-e / ros-o ros-b)
  (setq ros-o (vl-catch-all-apply 'vlax-ename->vla-object (list ros-e)))
  (if (vl-catch-all-error-p ros-o) (ro-out (strcat ros-n \" object -> ERROR\"))
    (progn
      (foreach ros-p '(\"ObjectName\" \"Name\" \"Handle\" \"OwnerID\" \"Color\" \"Linetype\" \"Description\" \"Width\" \"Count\" \"Origin\" \"HasExtensionDictionary\" \"Document\" \"Layer\" \"EntityName\")
        (setq ros-b (ro-get ros-o ros-p))
        (cond ((= ros-p \"Handle\") (setq ros-b (if (= ros-b (vl-prin1-to-string (cdr (assoc 5 (entget ros-e))))) \"same\" (if (= ros-b \"ERROR\") ros-b \"other\"))))
              ((= ros-p \"OwnerID\") (setq ros-b (if (= ros-b \"ERROR\") ros-b \"number\"))))
        (ro-out (strcat ros-n \" \" ros-p \" -> \" ros-b)))
      (setq ros-b (vl-catch-all-apply 'vlax-vla-object->ename (list ros-o)))
      (ro-out (strcat ros-n \" back -> \" (if (vl-catch-all-error-p ros-b) \"ERROR\" (strcat (vl-prin1-to-string (equal ros-b ros-e)) \" \" (vl-prin1-to-string (cdr (assoc 0 (entget ros-b))))))))
      (ro-out (strcat ros-n \" twice equal -> \" (vl-prin1-to-string (equal ros-o (vlax-ename->vla-object ros-e)))))
      (ro-out (strcat ros-n \" dump -> \" (ro-t (list 'vlax-property-available-p ros-o \"Name\")) \" \" (ro-t (list 'vlax-method-applicable-p ros-o \"Delete\")) \" \" (ro-t (list 'vlax-write-enabled-p ros-o)))))))
(foreach ro-c '((\"LAYER\" \"RO-L\") (\"LTYPE\" \"RO-T\") (\"STYLE\" \"RO-S\") (\"DIMSTYLE\" \"RO-D\") (\"UCS\" \"RO-U\") (\"VIEW\" \"RO-V\") (\"APPID\" \"RO-A\") (\"BLOCK\" \"RO-B\"))
  (ro-show (car ro-c) (tblobjname (car ro-c) (cadr ro-c))))
(setq ro-e (tblobjname \"VPORT\" \"*Active\")) (if ro-e (ro-show \"VPORT\" ro-e) (ro-out \"VPORT nothing -> nil\"))
(setq ro-e (cdr (assoc 330 (entget (tblobjname \"BLOCK\" \"RO-B\"))))) (if ro-e (ro-show \"BLOCK_RECORD\" ro-e))
(setq ro-e (cdr (assoc 330 (entget (tblobjname \"LAYER\" \"RO-L\"))))) (if ro-e (ro-show \"TABLE\" ro-e))
(setq ro-e (cdr (assoc 330 (entget (tblobjname \"DIMSTYLE\" \"RO-D\"))))) (if ro-e (ro-show \"DIMTABLE\" ro-e))
(ro-show \"ROOT\" (namedobjdict)) (ro-show \"GROUPS\" (cdr (assoc -1 (dictsearch (namedobjdict) \"ACAD_GROUP\"))))
(ro-show \"MLINESTYLE\" (cdr (assoc -1 (dictnext (cdr (assoc -1 (dictsearch (namedobjdict) \"ACAD_MLINESTYLE\"))) T))))
(setq ro-l (vlax-ename->vla-object (tblobjname \"LAYER\" \"RO-L\")))
(ro-out (strcat \"do color -> \" (ro-t '(vla-put-color ro-l 3)) \" \" (vl-prin1-to-string (cdr (assoc 62 (tblsearch \"LAYER\" \"RO-L\"))))))
(ro-out (strcat \"do name -> \" (ro-t '(vla-put-name ro-l \"RO-L2\")) \" \" (vl-prin1-to-string (cdr (assoc 2 (tblsearch \"LAYER\" \"RO-L2\"))))))
(ro-out (strcat \"do dimstyle -> \" (ro-t '(vla-put-activedimstyle ro-doc (vlax-ename->vla-object (tblobjname \"DIMSTYLE\" \"RO-D\")))) \" \" (vl-prin1-to-string (getvar \"DIMSTYLE\"))))
(ro-out (strcat \"do layer -> \" (ro-t '(vla-put-activelayer ro-doc ro-l)) \" \" (vl-prin1-to-string (getvar \"CLAYER\"))))
(ro-out (strcat \"do style -> \" (ro-t '(vla-put-activetextstyle ro-doc (vlax-ename->vla-object (tblobjname \"STYLE\" \"RO-S\")))) \" \" (vl-prin1-to-string (getvar \"TEXTSTYLE\"))))
(ro-out (strcat \"same as the collection's -> \" (ro-t '(equal ro-l (vla-item (vla-get-layers ro-doc) \"RO-L2\"))) \" \" (ro-t '(eq ro-l (vla-item (vla-get-layers ro-doc) \"RO-L2\")))))
(ro-out (strcat \"handle -> \" (ro-t '(ro-get (vla-handletoobject ro-doc (vla-get-handle ro-l)) \"Name\")) \" \" (ro-t '(ro-get (vla-objectidtoobject ro-doc (vla-get-objectid ro-l)) \"Name\"))))
(ro-out (strcat \"do delete current -> \" (ro-t '(vla-delete ro-l)) \" \" (vl-prin1-to-string (null (tblsearch \"LAYER\" \"RO-L2\")))))
(setq ro-o (vlax-ename->vla-object (tblobjname \"LTYPE\" \"RO-T\")))
(ro-out (strcat \"do delete -> \" (ro-t '(vla-delete ro-o)) \" \" (vl-prin1-to-string (null (tblsearch \"LTYPE\" \"RO-T\"))) \" \" (ro-t '(vlax-erased-p ro-o))))
(ro-out (strcat \"ldata -> \" (ro-t '(vlax-ldata-put ro-l \"k\" 5)) \" \" (ro-t '(vlax-ldata-get (tblobjname \"LAYER\" \"RO-L2\") \"k\"))))
(ro-out (strcat \"xdata -> \" (ro-t '(progn (vla-setxdata ro-l (vlax-safearray-fill (vlax-make-safearray vlax-vbinteger '(0 . 1)) '(1001 1000)) (vlax-safearray-fill (vlax-make-safearray vlax-vbvariant '(0 . 1)) '(\"RO-A\" \"t\"))) (cdr (assoc -3 (entget (tblobjname \"LAYER\" \"RO-L2\") '(\"*\"))))))))
(ro-out (strcat \"erased object -> \" (ro-t '(ro-get ro-o \"Name\"))))"))
    (%more-group-values-give :autocad-2022 program "\"LAYER ObjectName -> \\\"AcDbLayerTableRecord\\\"\" \"LAYER Name -> \\\"RO-L\\\"\" \"LAYER Handle -> same\"
\"LAYER OwnerID -> number\" \"LAYER Color -> 5\" \"LAYER Linetype -> \\\"Continuous\\\"\" \"LAYER Description -> \\\"\\\"\"
\"LAYER HasExtensionDictionary -> 0\" \"LAYER Document -> <ERROR>\" \"LAYER back -> T \\\"LAYER\\\"\"
\"LAYER twice equal -> T\" \"LAYER dump -> T T T\" \"LTYPE ObjectName -> \\\"AcDbLinetypeTableRecord\\\"\"
\"LTYPE Name -> \\\"RO-T\\\"\" \"LTYPE Handle -> same\" \"LTYPE OwnerID -> number\" \"LTYPE Description -> \\\"text\\\"\"
\"LTYPE HasExtensionDictionary -> 0\" \"LTYPE Document -> <ERROR>\" \"LTYPE back -> T \\\"LTYPE\\\"\"
\"LTYPE twice equal -> T\" \"LTYPE dump -> T T T\" \"STYLE ObjectName -> \\\"AcDbTextStyleTableRecord\\\"\"
\"STYLE Name -> \\\"RO-S\\\"\" \"STYLE Handle -> same\" \"STYLE OwnerID -> number\" \"STYLE Width -> 0.8\"
\"STYLE HasExtensionDictionary -> 0\" \"STYLE Document -> <ERROR>\" \"STYLE back -> T \\\"STYLE\\\"\"
\"STYLE twice equal -> T\" \"STYLE dump -> T T T\" \"DIMSTYLE ObjectName -> \\\"AcDbDimStyleTableRecord\\\"\"
\"DIMSTYLE Name -> \\\"RO-D\\\"\" \"DIMSTYLE Handle -> other\" \"DIMSTYLE OwnerID -> number\"
\"DIMSTYLE HasExtensionDictionary -> 0\" \"DIMSTYLE Document -> <ERROR>\" \"DIMSTYLE back -> T \\\"DIMSTYLE\\\"\"
\"DIMSTYLE twice equal -> T\" \"DIMSTYLE dump -> T T T\" \"UCS ObjectName -> \\\"AcDbUCSTableRecord\\\"\"
\"UCS Name -> \\\"RO-U\\\"\" \"UCS Handle -> same\" \"UCS OwnerID -> number\" \"UCS Origin -> (0.0 0.0 0.0)\"
\"UCS HasExtensionDictionary -> 0\" \"UCS Document -> <ERROR>\" \"UCS back -> T \\\"UCS\\\"\" \"UCS twice equal -> T\"
\"UCS dump -> T T T\" \"VIEW ObjectName -> \\\"AcDbViewTableRecord\\\"\" \"VIEW Name -> \\\"RO-V\\\"\" \"VIEW Handle -> same\"
\"VIEW OwnerID -> number\" \"VIEW Width -> 10.0\" \"VIEW HasExtensionDictionary -> 0\" \"VIEW Document -> <ERROR>\"
\"VIEW back -> T \\\"VIEW\\\"\" \"VIEW twice equal -> T\" \"VIEW dump -> T T T\"
\"APPID ObjectName -> \\\"AcDbRegAppTableRecord\\\"\" \"APPID Name -> \\\"RO-A\\\"\" \"APPID Handle -> same\"
\"APPID OwnerID -> number\" \"APPID HasExtensionDictionary -> 0\" \"APPID Document -> <ERROR>\"
\"APPID back -> T \\\"APPID\\\"\" \"APPID twice equal -> T\" \"APPID dump -> T T T\"
\"BLOCK ObjectName -> \\\"AcDbBlockBegin\\\"\" \"BLOCK Handle -> same\" \"BLOCK OwnerID -> number\" \"BLOCK Color -> 256\"
\"BLOCK Linetype -> \\\"ByLayer\\\"\" \"BLOCK HasExtensionDictionary -> 0\" \"BLOCK Document -> <ERROR>\"
\"BLOCK Layer -> \\\"0\\\"\" \"BLOCK EntityName -> \\\"AcDbBlockBegin\\\"\" \"BLOCK back -> T \\\"BLOCK\\\"\"
\"BLOCK twice equal -> T\" \"BLOCK dump -> nil T T\" \"VPORT ObjectName -> \\\"AcDbViewportTableRecord\\\"\"
\"VPORT Name -> \\\"*Active\\\"\" \"VPORT Handle -> same\" \"VPORT OwnerID -> number\" \"VPORT HasExtensionDictionary -> 0\"
\"VPORT Document -> <ERROR>\" \"VPORT back -> T \\\"VPORT\\\"\" \"VPORT twice equal -> T\" \"VPORT dump -> T T T\"
\"BLOCK_RECORD ObjectName -> \\\"AcDbBlockTableRecord\\\"\" \"BLOCK_RECORD Name -> \\\"RO-B\\\"\"
\"BLOCK_RECORD Handle -> same\" \"BLOCK_RECORD OwnerID -> number\" \"BLOCK_RECORD Count -> 1\"
\"BLOCK_RECORD Origin -> (0.0 0.0 0.0)\" \"BLOCK_RECORD HasExtensionDictionary -> 0\" \"BLOCK_RECORD Document -> <ERROR>\"
\"BLOCK_RECORD back -> T \\\"BLOCK_RECORD\\\"\" \"BLOCK_RECORD twice equal -> T\" \"BLOCK_RECORD dump -> T T T\"
\"TABLE ObjectName -> \\\"AcDbLayerTable\\\"\" \"TABLE Handle -> same\" \"TABLE OwnerID -> number\" \"TABLE Count -> 2\"
\"TABLE HasExtensionDictionary -> -1\" \"TABLE Document -> <ERROR>\" \"TABLE back -> T \\\"TABLE\\\"\"
\"TABLE twice equal -> T\" \"TABLE dump -> nil T T\" \"DIMTABLE ObjectName -> \\\"AcDbDimStyleTable\\\"\"
\"DIMTABLE Handle -> same\" \"DIMTABLE OwnerID -> number\" \"DIMTABLE HasExtensionDictionary -> 0\"
\"DIMTABLE Document -> <ERROR>\" \"DIMTABLE back -> T \\\"TABLE\\\"\" \"DIMTABLE twice equal -> T\"
\"DIMTABLE dump -> nil T T\" \"ROOT ObjectName -> \\\"AcDbDictionary\\\"\" \"ROOT Handle -> same\" \"ROOT OwnerID -> number\"
\"ROOT Count -> 15\" \"ROOT HasExtensionDictionary -> 0\" \"ROOT Document -> <ERROR>\" \"ROOT back -> T \\\"DICTIONARY\\\"\"
\"ROOT twice equal -> T\" \"ROOT dump -> nil T T\" \"GROUPS ObjectName -> \\\"AcDbDictionary\\\"\" \"GROUPS Handle -> same\"
\"GROUPS OwnerID -> number\" \"GROUPS Count -> 0\" \"GROUPS HasExtensionDictionary -> 0\" \"GROUPS Document -> <ERROR>\"
\"GROUPS back -> T \\\"DICTIONARY\\\"\" \"GROUPS twice equal -> T\" \"GROUPS dump -> nil T T\"
\"MLINESTYLE ObjectName -> \\\"AcDbMlineStyle\\\"\" \"MLINESTYLE Handle -> same\" \"MLINESTYLE OwnerID -> number\"
\"MLINESTYLE HasExtensionDictionary -> 0\" \"MLINESTYLE Document -> <ERROR>\" \"MLINESTYLE back -> T \\\"MLINESTYLE\\\"\"
\"MLINESTYLE twice equal -> T\" \"MLINESTYLE dump -> nil T T\" \"do color -> nil 3\" \"do name -> nil \\\"RO-L2\\\"\"
\"do dimstyle -> nil \\\"RO-D\\\"\" \"do layer -> nil \\\"RO-L2\\\"\" \"do style -> nil \\\"RO-S\\\"\"
\"same as the collection's -> T nil\" \"handle -> \\\"\\\\\\\"RO-L2\\\\\\\"\\\" \\\"\\\\\\\"RO-L2\\\\\\\"\\\"\"
\"do delete -> nil T T\" \"ldata -> 5 5\" \"xdata -> ((\\\"RO-A\\\" (1000 . \\\"t\\\")))\" \"erased object -> \\\"ERROR\\\"\"")
    (%more-group-values-give :bricscad-v25 program "\"LAYER ObjectName -> \\\"AcDbLayerTableRecord\\\"\" \"LAYER Name -> \\\"RO-L\\\"\" \"LAYER Handle -> same\"
\"LAYER OwnerID -> number\" \"LAYER Color -> 5\" \"LAYER Linetype -> \\\"Continuous\\\"\" \"LAYER Description -> \\\"\\\"\"
\"LAYER HasExtensionDictionary -> 0\" \"LAYER Document -> <ERROR>\" \"LAYER back -> T \\\"LAYER\\\"\"
\"LAYER twice equal -> T\" \"LAYER dump -> T T T\" \"LTYPE ObjectName -> \\\"AcDbLinetypeTableRecord\\\"\"
\"LTYPE Name -> \\\"RO-T\\\"\" \"LTYPE Handle -> same\" \"LTYPE OwnerID -> number\" \"LTYPE Description -> \\\"text\\\"\"
\"LTYPE HasExtensionDictionary -> 0\" \"LTYPE Document -> <ERROR>\" \"LTYPE back -> T \\\"LTYPE\\\"\"
\"LTYPE twice equal -> T\" \"LTYPE dump -> T T T\" \"STYLE ObjectName -> \\\"AcDbTextStyleTableRecord\\\"\"
\"STYLE Name -> \\\"RO-S\\\"\" \"STYLE Handle -> same\" \"STYLE OwnerID -> number\" \"STYLE Width -> 0.8\"
\"STYLE HasExtensionDictionary -> 0\" \"STYLE Document -> <ERROR>\" \"STYLE back -> T \\\"STYLE\\\"\"
\"STYLE twice equal -> T\" \"STYLE dump -> T T T\" \"DIMSTYLE ObjectName -> \\\"AcDbDimStyleTableRecord\\\"\"
\"DIMSTYLE Name -> \\\"RO-D\\\"\" \"DIMSTYLE OwnerID -> number\" \"DIMSTYLE HasExtensionDictionary -> 0\"
\"DIMSTYLE Document -> <ERROR>\" \"DIMSTYLE back -> T \\\"DIMSTYLE\\\"\" \"DIMSTYLE twice equal -> T\"
\"DIMSTYLE dump -> T T T\" \"UCS ObjectName -> \\\"AcDbUCSTableRecord\\\"\" \"UCS Name -> \\\"RO-U\\\"\"
\"UCS Handle -> same\" \"UCS OwnerID -> number\" \"UCS Origin -> (0.0 0.0 0.0)\" \"UCS HasExtensionDictionary -> 0\"
\"UCS Document -> <ERROR>\" \"UCS back -> T \\\"UCS\\\"\" \"UCS twice equal -> T\" \"UCS dump -> T T T\"
\"VIEW ObjectName -> \\\"AcDbViewTableRecord\\\"\" \"VIEW Name -> \\\"RO-V\\\"\" \"VIEW Handle -> same\"
\"VIEW OwnerID -> number\" \"VIEW Width -> 10.0\" \"VIEW HasExtensionDictionary -> 0\" \"VIEW Document -> <ERROR>\"
\"VIEW back -> T \\\"VIEW\\\"\" \"VIEW twice equal -> T\" \"VIEW dump -> T T T\"
\"APPID ObjectName -> \\\"AcDbRegAppTableRecord\\\"\" \"APPID Name -> \\\"RO-A\\\"\" \"APPID Handle -> same\"
\"APPID OwnerID -> number\" \"APPID HasExtensionDictionary -> 0\" \"APPID Document -> <ERROR>\"
\"APPID back -> T \\\"APPID\\\"\" \"APPID twice equal -> T\" \"APPID dump -> T T T\"
\"BLOCK ObjectName -> \\\"AcDbBlockBegin\\\"\" \"BLOCK Handle -> same\" \"BLOCK OwnerID -> number\" \"BLOCK Color -> 256\"
\"BLOCK Linetype -> \\\"ByLayer\\\"\" \"BLOCK HasExtensionDictionary -> 0\" \"BLOCK Document -> <ERROR>\"
\"BLOCK Layer -> \\\"0\\\"\" \"BLOCK EntityName -> \\\"AcDbBlockBegin\\\"\" \"BLOCK back -> T \\\"BLOCK\\\"\"
\"BLOCK twice equal -> T\" \"BLOCK dump -> nil T T\" \"VPORT ObjectName -> \\\"AcDbViewportTableRecord\\\"\"
\"VPORT Name -> \\\"*Active\\\"\" \"VPORT Handle -> same\" \"VPORT OwnerID -> number\" \"VPORT HasExtensionDictionary -> 0\"
\"VPORT Document -> <ERROR>\" \"VPORT back -> T \\\"VPORT\\\"\" \"VPORT twice equal -> T\" \"VPORT dump -> T T T\"
\"BLOCK_RECORD ObjectName -> \\\"AcDbBlockTableRecord\\\"\" \"BLOCK_RECORD Name -> \\\"RO-B\\\"\"
\"BLOCK_RECORD Handle -> same\" \"BLOCK_RECORD OwnerID -> number\" \"BLOCK_RECORD Count -> 1\"
\"BLOCK_RECORD Origin -> (0.0 0.0 0.0)\" \"BLOCK_RECORD HasExtensionDictionary -> 0\" \"BLOCK_RECORD Document -> <ERROR>\"
\"BLOCK_RECORD back -> T \\\"BLOCK_RECORD\\\"\" \"BLOCK_RECORD twice equal -> T\" \"BLOCK_RECORD dump -> T T T\"
\"TABLE ObjectName -> \\\"AcDbLayerTable\\\"\" \"TABLE Handle -> same\" \"TABLE OwnerID -> number\" \"TABLE Count -> 2\"
\"TABLE HasExtensionDictionary -> 0\" \"TABLE Document -> <ERROR>\" \"TABLE back -> T \\\"TABLE\\\"\"
\"TABLE twice equal -> T\" \"TABLE dump -> nil T T\" \"DIMTABLE ObjectName -> \\\"AcDbDimStyleTable\\\"\"
\"DIMTABLE Handle -> same\" \"DIMTABLE OwnerID -> number\" \"DIMTABLE Count -> 2\" \"DIMTABLE HasExtensionDictionary -> 0\"
\"DIMTABLE Document -> <ERROR>\" \"DIMTABLE back -> T \\\"TABLE\\\"\" \"DIMTABLE twice equal -> T\"
\"DIMTABLE dump -> nil T T\" \"ROOT ObjectName -> \\\"AcDbDictionary\\\"\" \"ROOT Handle -> same\" \"ROOT OwnerID -> number\"
\"ROOT HasExtensionDictionary -> 0\" \"ROOT Document -> <ERROR>\" \"ROOT back -> T \\\"DICTIONARY\\\"\"
\"ROOT twice equal -> T\" \"ROOT dump -> nil T T\" \"GROUPS ObjectName -> \\\"AcDbDictionary\\\"\" \"GROUPS Handle -> same\"
\"GROUPS OwnerID -> number\" \"GROUPS Count -> 0\" \"GROUPS HasExtensionDictionary -> 0\" \"GROUPS Document -> <ERROR>\"
\"GROUPS back -> T \\\"DICTIONARY\\\"\" \"GROUPS twice equal -> T\" \"GROUPS dump -> nil T T\"
\"MLINESTYLE ObjectName -> \\\"AcDbMlineStyle\\\"\" \"MLINESTYLE Name -> \\\"Standard\\\"\" \"MLINESTYLE Handle -> same\"
\"MLINESTYLE OwnerID -> number\" \"MLINESTYLE Description -> \\\"\\\"\" \"MLINESTYLE HasExtensionDictionary -> 0\"
\"MLINESTYLE Document -> <ERROR>\" \"MLINESTYLE back -> T \\\"MLINESTYLE\\\"\" \"MLINESTYLE twice equal -> T\"
\"MLINESTYLE dump -> T T T\" \"do color -> nil 3\" \"do name -> nil \\\"RO-L2\\\"\" \"do dimstyle -> nil \\\"RO-D\\\"\"
\"do layer -> nil \\\"RO-L2\\\"\" \"do style -> nil \\\"RO-S\\\"\" \"same as the collection's -> T T\"
\"handle -> \\\"\\\\\\\"RO-L2\\\\\\\"\\\" \\\"\\\\\\\"RO-L2\\\\\\\"\\\"\" \"do delete -> nil T T\" \"ldata -> 5 5\"
\"xdata -> ((\\\"RO-A\\\" (1000 . \\\"t\\\")))\" \"erased object -> \\\"ERROR\\\"\"")))

(test records-in-use-are-not-deleted
  (let ((program "(defun dr-out (og-s) (if (vl-string-search \" -> \" og-s) (og-out og-s)))
(vl-load-com)
(setvar \"CMDECHO\" 0) (setvar \"OSMODE\" 0) (setvar \"DIMZIN\" 0)
(setq dr-doc (vla-get-activedocument (vlax-get-acad-object)) dr-ms (vla-get-modelspace dr-doc))
(defun dr-layer (drl-n drl-t) (entmake (list '(0 . \"LAYER\") '(100 . \"AcDbSymbolTableRecord\") '(100 . \"AcDbLayerTableRecord\") (cons 2 drl-n) '(70 . 0) '(62 . 5) (cons 6 drl-t))))
(defun dr-ltype (drt-n) (entmake (list '(0 . \"LTYPE\") '(100 . \"AcDbSymbolTableRecord\") '(100 . \"AcDbLinetypeTableRecord\") (cons 2 drt-n) '(70 . 0) '(3 . \"text\") '(72 . 65) '(73 . 2) '(40 . 1.5) '(49 . 1.0) '(74 . 0) '(49 . -0.5) '(74 . 0))))
(defun dr-style (drs-n) (entmake (list '(0 . \"STYLE\") '(100 . \"AcDbSymbolTableRecord\") '(100 . \"AcDbTextStyleTableRecord\") (cons 2 drs-n) '(70 . 0) '(40 . 0.0) '(41 . 0.8) '(50 . 0.0) '(71 . 0) '(42 . 2.5) '(3 . \"txt\") '(4 . \"\"))))
(defun dr-dimstyle (drd-n) (entmake (list '(0 . \"DIMSTYLE\") '(100 . \"AcDbSymbolTableRecord\") '(100 . \"AcDbDimStyleTableRecord\") (cons 2 drd-n) '(70 . 0))))
(defun dr-block (drb-n drb-e) (entmake (list '(0 . \"BLOCK\") (cons 2 drb-n) '(70 . 0) '(10 0.0 0.0 0.0))) (entmake drb-e) (entmake '((0 . \"ENDBLK\"))))
(foreach dr-n '(\"DR-FREE\" \"DR-CUR\" \"DR-ENT\" \"DR-BLK\" \"DR-OFF\") (dr-layer dr-n \"Continuous\") (dr-style dr-n) (dr-dimstyle dr-n) (dr-ltype dr-n))
(dr-layer \"DR-LL\" \"DR-REC\") (dr-ltype \"DR-REC\") (dr-layer \"DR-LL\" \"DR-REC\")
(dr-block \"DR-FREE\" '((0 . \"LINE\") (8 . \"0\") (10 0.0 0.0 0.0) (11 1.0 0.0 0.0)))
(dr-block \"DR-ENT\" '((0 . \"LINE\") (8 . \"DR-BLK\") (6 . \"DR-BLK\") (10 0.0 0.0 0.0) (11 1.0 0.0 0.0)))
(dr-block \"DR-BLK\" '((0 . \"TEXT\") (8 . \"0\") (7 . \"DR-BLK\") (10 0.0 0.0 0.0) (40 . 1.0) (1 . \"x\")))
(dr-block \"DR-REC\" '((0 . \"INSERT\") (8 . \"0\") (2 . \"DR-BLK\") (10 0.0 0.0 0.0)))
(entmake '((0 . \"LINE\") (8 . \"DR-ENT\") (6 . \"DR-ENT\") (10 0.0 0.0 0.0) (11 1.0 0.0 0.0)))
(entmake '((0 . \"TEXT\") (8 . \"0\") (7 . \"DR-ENT\") (10 0.0 0.0 0.0) (40 . 1.0) (1 . \"x\")))
(entmake '((0 . \"INSERT\") (8 . \"0\") (2 . \"DR-ENT\") (10 0.0 0.0 0.0)))
(entmake '((0 . \"UCS\") (100 . \"AcDbSymbolTableRecord\") (100 . \"AcDbUCSTableRecord\") (2 . \"DR-FREE\") (70 . 0) (10 0.0 0.0 0.0) (11 1.0 0.0 0.0) (12 0.0 1.0 0.0)))
(entmake '((0 . \"VIEW\") (100 . \"AcDbSymbolTableRecord\") (100 . \"AcDbViewTableRecord\") (2 . \"DR-FREE\") (70 . 0) (40 . 10.0) (10 0.0 0.0) (41 . 10.0) (11 0.0 0.0 1.0) (12 0.0 0.0 0.0) (42 . 50.0) (43 . 0.0) (44 . 0.0) (50 . 0.0) (71 . 0)))
(regapp \"DR-FREE\") (regapp \"DR-ENT\")
(entmod (append (entget (entlast)) '((-3 (\"DR-ENT\" (1000 . \"x\"))))))
(setvar \"CLAYER\" \"DR-CUR\") (setvar \"CELTYPE\" \"DR-CUR\") (setvar \"TEXTSTYLE\" \"DR-CUR\")
(vl-catch-all-apply '(lambda () (vla-put-activedimstyle dr-doc (vla-item (vla-get-dimstyles dr-doc) \"DR-CUR\"))))
(foreach dr-c '((\"LAYER\" \"Layers\") (\"LTYPE\" \"Linetypes\") (\"STYLE\" \"TextStyles\") (\"DIMSTYLE\" \"DimStyles\") (\"BLOCK\" \"Blocks\") (\"UCS\" \"UserCoordinateSystems\") (\"VIEW\" \"Views\") (\"APPID\" \"RegisteredApplications\") (\"VPORT\" \"Viewports\"))
  (foreach dr-n '(\"DR-FREE\" \"DR-CUR\" \"DR-ENT\" \"DR-BLK\" \"DR-REC\" \"0\" \"Standard\" \"Continuous\" \"ByLayer\" \"ACAD\" \"*Active\" \"*Model_Space\" \"Defpoints\")
    (setq dr-o (vl-catch-all-apply 'vla-item (list (vlax-get dr-doc (cadr dr-c)) dr-n)))
    (if (and (not (vl-catch-all-error-p dr-o)) dr-o)
      (progn
        (setq dr-r (vl-catch-all-apply 'vla-delete (list dr-o)))
        (dr-out (strcat (car dr-c) \" \" dr-n \" -> \" (if (vl-catch-all-error-p dr-r) \"ERROR\" (vl-prin1-to-string dr-r)) \" there \" (vl-prin1-to-string (not (null (tblsearch (car dr-c) dr-n))))
          \" object \" (progn (setq dr-r (vl-catch-all-apply 'vlax-get (list dr-o \"Name\"))) (if (vl-catch-all-error-p dr-r) \"ERROR\" (vl-prin1-to-string dr-r)))))))))
(dr-out (strcat \"current \" (vl-prin1-to-string (list (getvar \"CLAYER\") (getvar \"CELTYPE\") (getvar \"TEXTSTYLE\") (getvar \"DIMSTYLE\")))))
(setvar \"CLAYER\" \"0\") (setvar \"CELTYPE\" \"ByLayer\")"))
    (%more-group-values-give :autocad-2022 program "\"LAYER DR-FREE -> nil there nil object ERROR\" \"LAYER DR-CUR -> ERROR there T object \\\"DR-CUR\\\"\"
\"LAYER DR-ENT -> ERROR there T object \\\"DR-ENT\\\"\" \"LAYER DR-BLK -> ERROR there T object \\\"DR-BLK\\\"\"
\"LAYER 0 -> ERROR there T object \\\"0\\\"\" \"LTYPE DR-FREE -> nil there nil object ERROR\"
\"LTYPE DR-CUR -> ERROR there T object \\\"DR-CUR\\\"\" \"LTYPE DR-ENT -> ERROR there T object \\\"DR-ENT\\\"\"
\"LTYPE DR-BLK -> ERROR there T object \\\"DR-BLK\\\"\" \"LTYPE DR-REC -> ERROR there T object \\\"DR-REC\\\"\"
\"LTYPE Continuous -> ERROR there T object \\\"Continuous\\\"\" \"LTYPE ByLayer -> ERROR there T object \\\"ByLayer\\\"\"
\"STYLE DR-FREE -> nil there nil object ERROR\" \"STYLE DR-CUR -> ERROR there T object \\\"DR-CUR\\\"\"
\"STYLE DR-ENT -> ERROR there T object \\\"DR-ENT\\\"\" \"STYLE DR-BLK -> ERROR there T object \\\"DR-BLK\\\"\"
\"STYLE Standard -> ERROR there T object \\\"Standard\\\"\" \"DIMSTYLE DR-FREE -> nil there nil object ERROR\"
\"DIMSTYLE DR-CUR -> ERROR there T object \\\"DR-CUR\\\"\" \"DIMSTYLE DR-ENT -> nil there nil object ERROR\"
\"DIMSTYLE DR-BLK -> nil there nil object ERROR\" \"DIMSTYLE Standard -> nil there nil object ERROR\"
\"BLOCK DR-FREE -> nil there nil object ERROR\" \"BLOCK DR-ENT -> ERROR there T object \\\"DR-ENT\\\"\"
\"BLOCK DR-BLK -> ERROR there T object \\\"DR-BLK\\\"\" \"BLOCK DR-REC -> nil there nil object ERROR\"
\"UCS DR-FREE -> nil there nil object ERROR\" \"VIEW DR-FREE -> nil there nil object ERROR\"
\"APPID DR-FREE -> nil there nil object ERROR\" \"APPID DR-ENT -> ERROR there T object \\\"DR-ENT\\\"\"
\"APPID ACAD -> ERROR there T object \\\"ACAD\\\"\"")
    (%more-group-values-give :bricscad-v25 program "\"LAYER DR-FREE -> nil there nil object ERROR\" \"LAYER DR-CUR -> nil there T object \\\"DR-CUR\\\"\"
\"LAYER DR-ENT -> nil there T object \\\"DR-ENT\\\"\" \"LAYER DR-BLK -> nil there T object \\\"DR-BLK\\\"\"
\"LAYER 0 -> nil there T object \\\"0\\\"\" \"LTYPE DR-FREE -> nil there nil object ERROR\"
\"LTYPE DR-CUR -> nil there T object \\\"DR-CUR\\\"\" \"LTYPE DR-REC -> nil there nil object ERROR\"
\"LTYPE Continuous -> nil there T object \\\"Continuous\\\"\" \"LTYPE ByLayer -> nil there T object \\\"ByLayer\\\"\"
\"STYLE DR-FREE -> nil there nil object ERROR\" \"STYLE DR-CUR -> nil there T object \\\"DR-CUR\\\"\"
\"STYLE DR-ENT -> nil there nil object ERROR\" \"STYLE DR-BLK -> nil there nil object ERROR\"
\"STYLE Standard -> nil there T object \\\"Standard\\\"\" \"DIMSTYLE DR-FREE -> nil there nil object ERROR\"
\"DIMSTYLE DR-CUR -> nil there T object \\\"DR-CUR\\\"\" \"DIMSTYLE DR-ENT -> nil there nil object ERROR\"
\"DIMSTYLE DR-BLK -> nil there nil object ERROR\"")))
