;;;; probe-property-values.lsp -- activex-emulation-1: the property names GETPROPERTYVALUE
;;;; knows for seven entity types, their values and which are read-only, then what
;;;; SETPROPERTYVALUE does with some of them. Only reads and sets properties of
;;;; entities it makes itself. For a GUI CAD. (2026-12-23)
(vl-load-com)
(setq pv-file (open okw-result-file "w"))
(defun pv-out (s) (write-line s pv-file))
(defun pv-call (f args / r)
  (setq r (vl-catch-all-apply f args))
  (if (vl-catch-all-error-p r) (strcat "ERR " (vl-catch-all-error-message r)) (vl-prin1-to-string r)))
(pv-out (strcat "product " (vl-princ-to-string (getvar "PRODUCT")) " " (vl-princ-to-string (getvar "ACADVER"))))
(setvar "CMDECHO" 0)
(entmake '((0 . "LAYER") (100 . "AcDbSymbolTableRecord") (100 . "AcDbLayerTableRecord") (2 . "PVLAY") (70 . 0) (62 . 3) (6 . "Continuous")))
(entmake '((0 . "BLOCK") (2 . "PVBLOCK") (70 . 0) (10 0.0 0.0 0.0)))
(entmake '((0 . "LINE") (8 . "0") (10 0.0 0.0 0.0) (11 1.0 1.0 0.0)))
(entmake '((0 . "ENDBLK")))
(setq pv-names
  '("Angle" "Annotative" "BlockId" "CastShadows" "Color" "Delta" "EndParam" "EndPoint" "EndPoint/X" "Handle" "Hyperlink"
    "IsErased" "IsPeriodic" "IsPlanar" "Layer" "LayerId" "Length" "LineWeight" "LinetypeScale" "Linetype" "LinetypeId" "Material" "ObjectId"
    "OwnerId" "PlotStyle" "PlotStyleName" "ReceiveShadows" "StartParam" "StartPoint" "StartPoint/X" "StartPoint/Y" "StartPoint/Z"
    "Thickness" "Transparency" "Visible" "Normal" "Normal/X"
    "Center" "Center/X" "Position" "Position/X" "Radius" "Diameter" "Circumference" "Area" "StartAngle" "EndAngle" "TotalAngle"
    "Closed" "Elevation" "ConstantWidth" "HasWidth" "HasBulges" "IsOnlyLines" "Vertices" "Vertices/0/Position" "NumberOfVertices"
    "TextString" "Height" "Rotation" "Oblique" "WidthFactor" "TextStyle" "TextStyleId" "TextStyleName" "Justify" "HorizontalMode" "VerticalMode" "AlignmentPoint"
    "IsMirroredInX" "IsMirroredInY" "Contents" "Text" "TextHeight" "Width" "Attachment" "FlowDirection" "LineSpacingFactor" "Location" "ActualHeight" "ActualWidth"
    "Name" "BlockTableRecord" "ScaleFactors" "ScaleFactors/X" "Scale" "BlockName" "BlockUnit" "UnitFactor"))
(setq pv-dxf
  '(((0 . "LINE") (8 . "0") (10 0.0 0.0 0.0) (11 3.0 4.0 0.0))
    ((0 . "CIRCLE") (8 . "0") (10 1.0 2.0 0.0) (40 . 2.0))
    ((0 . "ARC") (8 . "0") (10 1.0 2.0 0.0) (40 . 2.0) (50 . 0.5) (51 . 2.0))
    ((0 . "LWPOLYLINE") (100 . "AcDbEntity") (8 . "0") (100 . "AcDbPolyline") (90 . 3) (70 . 1) (43 . 0.0) (10 0.0 0.0) (10 4.0 0.0) (10 4.0 3.0))
    ((0 . "TEXT") (8 . "0") (10 1.0 2.0 0.0) (40 . 2.5) (1 . "abc") (50 . 0.5) (41 . 0.8) (51 . 0.1) (7 . "Standard"))
    ((0 . "MTEXT") (100 . "AcDbEntity") (8 . "0") (100 . "AcDbMText") (10 1.0 2.0 0.0) (40 . 2.5) (41 . 20.0) (71 . 1) (1 . "mtx") (7 . "Standard"))
    ((0 . "INSERT") (8 . "0") (2 . "PVBLOCK") (10 1.0 2.0 0.0) (41 . 2.0) (42 . 3.0) (43 . 1.0) (50 . 0.5))
    ((0 . "POINT") (8 . "0") (10 1.0 2.0 0.0))))
(setq pv-ents nil)
(foreach d pv-dxf
  (entmake d)
  (setq pv-e (entlast) pv-ents (cons (cons (cdr (assoc 0 d)) pv-e) pv-ents))
  (pv-out (strcat "== " (cdr (assoc 0 d))))
  (if listallproperties (pv-out (strcat "list " (pv-call 'listallproperties (list pv-e)))))
  (foreach n pv-names
    (setq pv-v (pv-call 'getpropertyvalue (list pv-e n)))
    (if (/= (substr pv-v 1 4) "ERR ")
      (pv-out (strcat n " = " pv-v " ro " (pv-call 'ispropertyreadonly (list pv-e n)))))))
(defun pv-set (type name value codes / e)
  (setq e (cdr (assoc type pv-ents)))
  (pv-out (strcat "set " type " " name " " (vl-prin1-to-string value) " => " (pv-call 'setpropertyvalue (list e name value))
    " now " (pv-call 'getpropertyvalue (list e name))
    " dxf " (vl-prin1-to-string (vl-remove-if-not '(lambda (p) (member (car p) codes)) (entget e))))))
(foreach s
  '(("LINE" "Color" "1" (62 420 430)) ("LINE" "Color" "red" (62 420 430)) ("LINE" "Color" "10,20,30" (62 420 430)) ("LINE" "Color" "BYLAYER" (62 420 430)) ("LINE" "Color" 5 (62 420 430))
    ("LINE" "Layer" "PVLAY" (8)) ("LINE" "Layer" "NOSUCHLAYER" (8)) ("LINE" "LayerId" "PVLAY" (8)) ("LINE" "Linetype" "Continuous" (6)) ("LINE" "LinetypeScale" 2.0 (48)) ("LINE" "LinetypeScale" 3 (48)) ("LINE" "LinetypeScale" "4" (48))
    ("LINE" "LineWeight" 25 (370)) ("LINE" "Thickness" 1.5 (39)) ("LINE" "StartPoint" (1.0 1.0 0.0) (10 11)) ("LINE" "StartPoint/Y" 7.0 (10 11)) ("LINE" "Handle" "FF" (5)) ("LINE" "Visible" 0 (60))
    ("CIRCLE" "Radius" 3.0 (40)) ("CIRCLE" "Radius" -1.0 (40)) ("CIRCLE" "Diameter" 8.0 (40)) ("CIRCLE" "Center" (5.0 6.0 0.0) (10))
    ("ARC" "StartAngle" 1.0 (50 51)) ("ARC" "EndAngle" 3.0 (50 51))
    ("LWPOLYLINE" "Closed" 0 (70)) ("LWPOLYLINE" "ConstantWidth" 0.5 (43 40 41)) ("LWPOLYLINE" "Elevation" 2.0 (38))
    ("TEXT" "TextString" "new" (1)) ("TEXT" "Height" 3.5 (40)) ("TEXT" "Rotation" 1.0 (50)) ("TEXT" "Position" (3.0 3.0 0.0) (10)) ("TEXT" "TextString" 12 (1))
    ("MTEXT" "Contents" "new m" (1)) ("MTEXT" "TextHeight" 4.0 (40)) ("MTEXT" "Width" 30.0 (41))
    ("INSERT" "Rotation" 1.0 (50)) ("INSERT" "Position" (3.0 3.0 0.0) (10)) ("INSERT" "ScaleFactors" (1.0 1.0 1.0) (41 42 43)) ("INSERT" "ScaleFactors/X" 5.0 (41 42 43)))
  (apply 'pv-set s))
(pv-out (strcat "dumpall " (pv-call 'dumpallproperties (list (cdr (assoc "LINE" pv-ents))))))
(pv-out (strcat "dumpall1 " (pv-call 'dumpallproperties (list (cdr (assoc "LINE" pv-ents)) 1))))
(foreach x (list nil 1 "abc" 'foo)
  (pv-out (strcat "bad " (vl-prin1-to-string x) " get " (pv-call 'getpropertyvalue (list x "Color")) " set " (pv-call 'setpropertyvalue (list x "Color" "1")) " ro " (pv-call 'ispropertyreadonly (list x "Color"))
    " dump " (pv-call 'dumpallproperties (list x)) (if listallproperties (strcat " list " (pv-call 'listallproperties (list x)) " valid " (pv-call 'ispropertyvalid (list x "Color"))) ""))))
(pv-out (strcat "name-type " (pv-call 'getpropertyvalue (list (cdr (assoc "LINE" pv-ents)) 'Color)) " / " (pv-call 'getpropertyvalue (list (cdr (assoc "LINE" pv-ents)) 1))))
(pv-out (strcat "layer-record " (pv-call 'getpropertyvalue (list (tblobjname "LAYER" "PVLAY") "Name")) " / " (pv-call 'getpropertyvalue (list (tblobjname "LAYER" "PVLAY") "Color"))))
(foreach x (list nil 1 "abc") (if vle-collection->list (pv-out (strcat "coll " (vl-prin1-to-string x) " " (pv-call 'vle-collection->list (list x)) " / " (pv-call 'vla-collection->list (list x)) " / " (pv-call 'vle-safearray->list (list x))))))
(pv-out "end")
(close pv-file)
(princ)
