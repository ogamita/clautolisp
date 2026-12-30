(in-package #:clautolisp.autolisp-builtins-core.tests)

(in-suite autolisp-builtins-core-suite)

;;;; Values out of range or of another type put into the ActiveX properties of entities and records, a new object for each: some of the
;;;; answers of AutoCAD 2022 and BricsCAD V25, 2026-12-30: probe-odd-property-values.lsp, -2

(test odd-values-of-properties
  (let ((program "(vl-load-com)
(defun ov-p (ovp-x / ovp-s) (cond ((null ovp-x) \"nil\") ((= 'REAL (type ovp-x)) (rtos ovp-x 2 6))
  ((= 'VARIANT (type ovp-x)) (setq ovp-s (vl-catch-all-apply 'vlax-variant-value (list ovp-x))) (if (vl-catch-all-error-p ovp-s) \"<variant>\" (ov-p ovp-s)))
  ((= 'SAFEARRAY (type ovp-x)) (setq ovp-s (vl-catch-all-apply 'vlax-safearray->list (list ovp-x))) (if (vl-catch-all-error-p ovp-s) \"<empty>\" (ov-p ovp-s)))
  ((= 'VLA-OBJECT (type ovp-x)) \"<object>\")
  ((= 'LIST (type ovp-x)) (setq ovp-s \"(\") (while (and ovp-x (listp ovp-x)) (setq ovp-s (strcat ovp-s (ov-p (car ovp-x)) \" \") ovp-x (cdr ovp-x))) (strcat ovp-s \")\"))
  (T (vl-prin1-to-string ovp-x))))
(setq ov-doc (vla-get-activedocument (vlax-get-acad-object)) ov-ms (vla-get-modelspace ov-doc) ov-n 0)
(defun ov-pt (ova-x ova-y ova-z) (vlax-3d-point (list ova-x ova-y ova-z)))
(defun ov-da (ova-l) (vlax-safearray-fill (vlax-make-safearray vlax-vbdouble (cons 0 (1- (length ova-l)))) ova-l))
(entmake '((0 . \"BLOCK\") (2 . \"OV-B\") (70 . 0) (10 0.0 0.0 0.0))) (entmake '((0 . \"LINE\") (8 . \"0\") (10 0.0 0.0 0.0) (11 1.0 0.0 0.0))) (entmake '((0 . \"ENDBLK\")))
(defun ov-new (ovn-k)
  (setq ov-n (1+ ov-n))
  (cond ((= ovn-k \"Line\") (vla-addline ov-ms (ov-pt 1.0 2.0 0.0) (ov-pt 5.0 2.0 0.0)))
        ((= ovn-k \"Circle\") (vla-addcircle ov-ms (ov-pt 1.0 2.0 0.0) 3.0))
        ((= ovn-k \"Arc\") (vla-addarc ov-ms (ov-pt 1.0 2.0 0.0) 3.0 0.5 2.0))
        ((= ovn-k \"Text\") (vla-addtext ov-ms \"abc\" (ov-pt 1.0 2.0 0.0) 2.5))
        ((= ovn-k \"MText\") (vla-addmtext ov-ms (ov-pt 1.0 2.0 0.0) 20.0 \"abc\"))
        ((= ovn-k \"Polyline\") (vla-addlightweightpolyline ov-ms (ov-da '(0.0 0.0 4.0 0.0 4.0 3.0))))
        ((= ovn-k \"Ellipse\") (vla-addellipse ov-ms (ov-pt 1.0 2.0 0.0) (ov-pt 4.0 0.0 0.0) 0.5))
        ((= ovn-k \"Insert\") (vla-insertblock ov-ms (ov-pt 1.0 2.0 0.0) \"OV-B\" 1.0 1.0 1.0 0.5))
        ((= ovn-k \"Point\") (vla-addpoint ov-ms (ov-pt 1.0 2.0 0.0)))
        ((= ovn-k \"Dimension\") (vla-adddimaligned ov-ms (ov-pt 0.0 0.0 0.0) (ov-pt 4.0 0.0 0.0) (ov-pt 2.0 2.0 0.0)))
        ((= ovn-k \"Hatch\") (vla-addhatch ov-ms 1 \"ANSI31\" :vlax-false))
        ((= ovn-k \"Layer\") (vla-add (vla-get-layers ov-doc) (strcat \"OV-\" (itoa ov-n))))
        ((= ovn-k \"TextStyle\") (vla-add (vla-get-textstyles ov-doc) (strcat \"OV-\" (itoa ov-n))))))
(setq ov-real (list 5 0 -1 -1.5 0.0 100.0 1.0e10 \"2.5\" \"a\" nil :vlax-true)
      ov-angle (list 7 -1 -1.5 100.0 \"2.5\" \"a\" nil)
      ov-int (list -1 0 1 2 7 25 255 256 257 300 40000 70000 1.4 2.6 \"3\" \"a\" nil)
      ov-text (list \"\" \"no such\" 5 1.5 nil)
      ov-flag (list 0 1 -1 2 1.5 \"a\" \"1\" nil T)
      ov-point (list (ov-pt 7.0 8.0 9.0) (ov-pt 0.0 0.0 0.0) (ov-da '(1.0 2.0)) (ov-da '(1.0 2.0 3.0 4.0)) (vlax-make-variant 5.0) 5.0 \"a\" '(7.0 8.0 9.0) nil))
(setq ov-common (list (list \"Layer\" ov-text) (list \"Linetype\" ov-text) (list \"LinetypeScale\" ov-real) (list \"Lineweight\" ov-int) (list \"Color\" ov-int) (list \"Visible\" ov-flag)))
(setq ov-kinds (list
 (cons \"Line\" (append ov-common (list (list \"StartPoint\" ov-point) (list \"Normal\" ov-point) (list \"Thickness\" ov-real))))
 (cons \"Circle\" (list (list \"Center\" ov-point) (list \"Radius\" ov-real) (list \"Diameter\" ov-real) (list \"Circumference\" ov-real) (list \"Area\" ov-real) (list \"Normal\" ov-point)))
 (cons \"Arc\" (list (list \"Radius\" ov-real) (list \"StartAngle\" ov-angle) (list \"EndAngle\" ov-angle)))
 (cons \"Text\" (list (list \"TextString\" ov-text) (list \"Height\" ov-real) (list \"Rotation\" ov-angle) (list \"ScaleFactor\" ov-real) (list \"ObliqueAngle\" ov-angle) (list \"Alignment\" ov-int) (list \"StyleName\" ov-text) (list \"Backward\" ov-flag) (list \"UpsideDown\" ov-flag) (list \"InsertionPoint\" ov-point) (list \"TextAlignmentPoint\" ov-point) (list \"TextGenerationFlag\" ov-int)))
 (cons \"MText\" (list (list \"TextString\" ov-text) (list \"Height\" ov-real) (list \"Width\" ov-real) (list \"Rotation\" ov-angle) (list \"AttachmentPoint\" ov-int) (list \"DrawingDirection\" ov-int) (list \"LineSpacingFactor\" ov-real) (list \"LineSpacingStyle\" ov-int) (list \"LineSpacingDistance\" ov-real) (list \"StyleName\" ov-text) (list \"BackgroundFill\" ov-flag)))
 (cons \"Polyline\" (list (list \"Closed\" ov-flag) (list \"ConstantWidth\" ov-real) (list \"Elevation\" ov-real) (list \"LinetypeGeneration\" ov-flag) (list \"Coordinates\" (list (ov-da '(1.0 2.0)) (ov-da '(1.0 2.0 3.0)) (ov-da '(1.0 2.0 3.0 4.0)) 5 nil))))
 (cons \"Ellipse\" (list (list \"MajorAxis\" ov-point) (list \"RadiusRatio\" ov-real) (list \"MajorRadius\" ov-real) (list \"MinorRadius\" ov-real) (list \"StartAngle\" ov-angle) (list \"EndParameter\" ov-angle)))
 (cons \"Insert\" (list (list \"Name\" ov-text) (list \"XScaleFactor\" ov-real) (list \"Rotation\" ov-angle) (list \"InsertionPoint\" ov-point)))
 (cons \"Point\" (list (list \"Coordinates\" ov-point)))
 (cons \"Dimension\" (list (list \"TextOverride\" ov-text) (list \"StyleName\" ov-text) (list \"TextHeight\" ov-real) (list \"ScaleFactor\" ov-real) (list \"ArrowheadSize\" ov-real) (list \"PrimaryUnitsPrecision\" ov-int) (list \"UnitsFormat\" ov-int) (list \"DimensionLineColor\" ov-int) (list \"TextColor\" ov-int) (list \"VerticalTextPosition\" ov-int) (list \"HorizontalTextPosition\" ov-int) (list \"ToleranceDisplay\" ov-int) (list \"Fit\" ov-int) (list \"LinearScaleFactor\" ov-real) (list \"TextRotation\" ov-angle) (list \"Rotation\" ov-angle) (list \"TextGap\" ov-real) (list \"RoundDistance\" ov-real) (list \"ExtensionLineExtend\" ov-real)))
 (cons \"Hatch\" (list (list \"PatternAngle\" ov-angle) (list \"PatternScale\" ov-real) (list \"PatternSpace\" ov-real) (list \"PatternDouble\" ov-flag) (list \"HatchStyle\" ov-int) (list \"AssociativeHatch\" ov-flag) (list \"ISOPenWidth\" ov-int) (list \"Elevation\" ov-real)))
 (cons \"Layer\" (list (list \"Color\" ov-int) (list \"Linetype\" ov-text) (list \"Lineweight\" ov-int) (list \"LayerOn\" ov-flag) (list \"Freeze\" ov-flag) (list \"Lock\" ov-flag) (list \"Plottable\" ov-flag) (list \"Description\" ov-text)))
 (cons \"TextStyle\" (list (list \"Height\" ov-real) (list \"LastHeight\" ov-real) (list \"Width\" ov-real) (list \"ObliqueAngle\" ov-angle) (list \"TextGenerationFlag\" ov-int)))))
(defun ov-get (ovg-o ovg-m / ovg-v) (setq ovg-v (vl-catch-all-apply 'vlax-get-property (list ovg-o ovg-m))) (if (vl-catch-all-error-p ovg-v) \"unreadable\" (ov-p ovg-v)))
(foreach ov-k ov-kinds
 (foreach ov-m (cdr ov-k)
  (foreach ov-v (cadr ov-m)
   (setq ov-o (vl-catch-all-apply 'ov-new (list (car ov-k))))
   (if (vl-catch-all-error-p ov-o) (og-out (strcat (car ov-k) \" not made\"))
    (progn
     (setq ov-b (ov-get ov-o (car ov-m)) ov-r (vl-catch-all-apply 'vlax-put-property (list ov-o (car ov-m) ov-v)) ov-a (ov-get ov-o (car ov-m)))
     (og-out (strcat (car ov-k) \".\" (car ov-m) \" = \" (ov-p ov-v) \" -> \" (cond ((vl-catch-all-error-p ov-r) \"ERROR\") (T (ov-p ov-r))) \" : \" ov-a (if (= ov-a ov-b) \" (as before)\" \"\")))
     (vl-catch-all-apply 'vla-delete (list ov-o)))))))"))
    (%more-group-values-give :autocad-2022 program "\"Line.Linetype = \\\"\\\" -> ERROR : \\\"ByLayer\\\" (as before)\" \"Line.LinetypeScale = 0 -> nil : 0.000000\"
\"Line.LinetypeScale = 0.000000 -> nil : 0.000000\" \"Line.LinetypeScale = \\\"a\\\" -> ERROR : 1.000000 (as before)\"
\"Line.Lineweight = -1 -> nil : -1 (as before)\" \"Line.Lineweight = 2 -> ERROR : -1 (as before)\"
\"Line.Lineweight = 300 -> ERROR : -1 (as before)\" \"Line.Lineweight = \\\"a\\\" -> ERROR : -1 (as before)\"
\"Line.Color = 0 -> nil : 0\" \"Line.Color = 7 -> nil : 7\" \"Line.Color = 256 -> nil : 256 (as before)\"
\"Line.Color = 40000 -> ERROR : 256 (as before)\" \"Line.Color = 2.600000 -> nil : 3\"
\"Line.Color = nil -> ERROR : 256 (as before)\" \"Line.Visible = -1 -> nil : :vlax-true (as before)\"
\"Line.Visible = \\\"a\\\" -> ERROR : :vlax-true (as before)\" \"Line.Visible = T -> nil : :vlax-true (as before)\"
\"Line.StartPoint = (1.000000 2.000000 3.000000 4.000000 ) -> ERROR : (1.000000 2.000000 0.000000 ) (as before)\"
\"Line.Normal = \\\"a\\\" -> ERROR : (0.000000 0.000000 1.000000 ) (as before)\"
\"Line.Thickness = 0 -> nil : 0.000000 (as before)\" \"Line.Thickness = 0.000000 -> nil : 0.000000 (as before)\"
\"Circle.Center = (0.000000 0.000000 0.000000 ) -> nil : (0.000000 0.000000 0.000000 )\"
\"Circle.Radius = 0 -> ERROR : 3.000000 (as before)\" \"Circle.Radius = \\\"a\\\" -> ERROR : 3.000000 (as before)\"
\"Circle.Diameter = 5 -> nil : 5.000000\" \"Circle.Diameter = -1.500000 -> ERROR : 6.000000 (as before)\"
\"Circle.Diameter = 10000000000.00000 -> nil : 10000000000.00000\"
\"Circle.Diameter = :vlax-true -> ERROR : 6.000000 (as before)\" \"Circle.Circumference = 100.000000 -> nil : 100.000000\"
\"Circle.Area = 0 -> ERROR : 28.274334 (as before)\" \"Circle.Area = nil -> ERROR : 28.274334 (as before)\"
\"Circle.Normal = nil -> ERROR : (0.000000 0.000000 1.000000 ) (as before)\" \"Arc.Radius = 100.000000 -> nil : 100.000000\"
\"Arc.StartAngle = -1 -> nil : 5.283185\" \"Arc.EndAngle = -1 -> nil : 5.283185\"
\"Text.TextString = \\\"no such\\\" -> nil : \\\"no such\\\"\" \"Text.Height = 5 -> nil : 5.000000\"
\"Text.Height = -1.500000 -> ERROR : 2.500000 (as before)\" \"Text.Height = 10000000000.00000 -> nil : 10000000000.00000\"
\"Text.Height = :vlax-true -> ERROR : 2.500000 (as before)\" \"Text.Rotation = -1.500000 -> nil : 4.783185\"
\"Text.Rotation = nil -> ERROR : 0.000000 (as before)\" \"Text.ScaleFactor = -1 -> nil : 1.000000 (as before)\"
\"Text.ScaleFactor = 100.000000 -> nil : 100.000000\" \"Text.ObliqueAngle = -1 -> nil : 5.283185\"
\"Text.Alignment = -1 -> ERROR : 0 (as before)\" \"Text.Alignment = 2 -> nil : 2\"
\"Text.Alignment = 255 -> ERROR : 0 (as before)\" \"Text.Alignment = 1.400000 -> nil : 1\"
\"Text.StyleName = \\\"no such\\\" -> ERROR : \\\"Standard\\\" (as before)\" \"Text.Backward = -1 -> nil : :vlax-true\"
\"Text.Backward = T -> nil : :vlax-true\" \"Text.UpsideDown = -1 -> nil : :vlax-true\"
\"Text.UpsideDown = \\\"a\\\" -> ERROR : :vlax-false (as before)\" \"Text.UpsideDown = T -> nil : :vlax-true\"
\"Text.InsertionPoint = (1.000000 2.000000 3.000000 4.000000 ) -> ERROR : (1.000000 2.000000 0.000000 ) (as before)\"
\"Text.TextAlignmentPoint = \\\"a\\\" -> ERROR : (0.000000 0.000000 0.000000 ) (as before)\"
\"Text.TextGenerationFlag = 25 -> ERROR : 0 (as before)\" \"Text.TextGenerationFlag = 70000 -> ERROR : 0 (as before)\"
\"MText.TextString = \\\"\\\" -> nil : \\\"\\\"\" \"MText.Height = 10000000000.00000 -> nil : 10000000000.00000\"
\"MText.Width = -1 -> nil : 0.000000\" \"MText.Width = 100.000000 -> nil : 100.000000\"
\"MText.Rotation = -1 -> nil : 5.283185\" \"MText.AttachmentPoint = 0 -> ERROR : 1 (as before)\"
\"MText.AttachmentPoint = 7 -> nil : 7\" \"MText.AttachmentPoint = 256 -> ERROR : 1 (as before)\"
\"MText.AttachmentPoint = 2.600000 -> nil : 3\" \"MText.DrawingDirection = 1 -> nil : 1\"
\"MText.DrawingDirection = 257 -> ERROR : 5 (as before)\" \"MText.DrawingDirection = \\\"3\\\" -> nil : 3\"
\"MText.LineSpacingFactor = -1.500000 -> ERROR : 1.000000 (as before)\"
\"MText.LineSpacingFactor = :vlax-true -> ERROR : 1.000000 (as before)\" \"MText.LineSpacingStyle = 1 -> nil : 1 (as before)\"
\"MText.LineSpacingStyle = 25 -> ERROR : 1 (as before)\" \"MText.LineSpacingStyle = 70000 -> ERROR : 1 (as before)\"
\"MText.StyleName = \\\"\\\" -> ERROR : \\\"Standard\\\" (as before)\" \"MText.BackgroundFill = 1 -> nil : :vlax-true\"
\"MText.BackgroundFill = 1.500000 -> nil : :vlax-true\" \"MText.BackgroundFill = nil -> ERROR : :vlax-false (as before)\"
\"Polyline.Closed = 1 -> nil : :vlax-true\" \"Polyline.Closed = 1.500000 -> nil : :vlax-true\"
\"Polyline.ConstantWidth = 0 -> nil : 0.000000 (as before)\"
\"Polyline.ConstantWidth = 0.000000 -> nil : 0.000000 (as before)\"
\"Polyline.ConstantWidth = \\\"a\\\" -> ERROR : 0.000000 (as before)\" \"Polyline.Elevation = 5 -> nil : 5.000000\"
\"Polyline.Elevation = -1.500000 -> nil : -1.500000\" \"Polyline.Elevation = 10000000000.00000 -> nil : 10000000000.00000\"
\"Polyline.Elevation = :vlax-true -> nil : -1.000000\" \"Polyline.LinetypeGeneration = -1 -> nil : :vlax-true\"
\"Polyline.LinetypeGeneration = \\\"a\\\" -> ERROR : :vlax-false (as before)\"
\"Polyline.LinetypeGeneration = T -> nil : :vlax-true\"
\"Polyline.Coordinates = (1.000000 2.000000 3.000000 4.000000 ) -> nil : (1.000000 2.000000 3.000000 4.000000 )\"
\"Ellipse.MajorAxis = \\\"a\\\" -> ERROR : (4.000000 0.000000 0.000000 ) (as before)\"
\"Ellipse.RadiusRatio = 0.000000 -> ERROR : 0.500000 (as before)\"
\"Ellipse.RadiusRatio = :vlax-true -> ERROR : 0.500000 (as before)\" \"Ellipse.MajorRadius = 100.000000 -> nil : 100.000000\"
\"Ellipse.MinorRadius = 0 -> ERROR : 2.000000 (as before)\"
\"Ellipse.MinorRadius = \\\"a\\\" -> ERROR : 2.000000 (as before)\" \"Ellipse.StartAngle = 7 -> nil : 0.716815\"
\"Ellipse.StartAngle = 100.000000 -> nil : 5.752220\" \"Ellipse.EndParameter = 7 -> nil : 0.716815\"
\"Ellipse.EndParameter = 100.000000 -> nil : 5.752220\" \"Insert.Name = 1.500000 -> ERROR : \\\"OV-B\\\" (as before)\"
\"Insert.XScaleFactor = 0.000000 -> ERROR : 1.000000 (as before)\" \"Insert.Rotation = 7 -> nil : 0.716815\"
\"Insert.Rotation = 100.000000 -> nil : 5.752220\"
\"Insert.InsertionPoint = (0.000000 0.000000 0.000000 ) -> nil : (0.000000 0.000000 0.000000 )\"
\"Point.Coordinates = (1.000000 2.000000 ) -> ERROR : (1.000000 2.000000 0.000000 ) (as before)\"
\"Dimension.TextOverride = 5 -> nil : \\\"5\\\"\" \"Dimension.TextHeight = 100.000000 -> nil : 100.000000\"
\"Dimension.ScaleFactor = 0 -> nil : 1.000000 (as before)\" \"Dimension.ScaleFactor = 0.000000 -> nil : 1.000000 (as before)\"
\"Dimension.ScaleFactor = \\\"a\\\" -> ERROR : 1.000000 (as before)\" \"Dimension.ArrowheadSize = 5 -> nil : 5.000000\"
\"Dimension.ArrowheadSize = 100.000000 -> nil : 100.000000\" \"Dimension.PrimaryUnitsPrecision = 1 -> nil : 1\"
\"Dimension.PrimaryUnitsPrecision = 2.600000 -> nil : 3\" \"Dimension.UnitsFormat = 7 -> ERROR : 2 (as before)\"
\"Dimension.UnitsFormat = 40000 -> ERROR : 2 (as before)\" \"Dimension.UnitsFormat = 2.600000 -> nil : 3\"
\"Dimension.UnitsFormat = nil -> ERROR : 2 (as before)\" \"Dimension.DimensionLineColor = 1 -> nil : 1\"
\"Dimension.DimensionLineColor = 25 -> nil : 25\" \"Dimension.DimensionLineColor = 70000 -> nil : 0 (as before)\"
\"Dimension.DimensionLineColor = \\\"3\\\" -> nil : 3\" \"Dimension.TextColor = -1 -> ERROR : 0 (as before)\"
\"Dimension.TextColor = 2 -> nil : 2\" \"Dimension.TextColor = 255 -> nil : 255\"
\"Dimension.TextColor = 300 -> nil : 0 (as before)\" \"Dimension.TextColor = 1.400000 -> nil : 1\"
\"Dimension.VerticalTextPosition = 2.600000 -> nil : 3\" \"Dimension.HorizontalTextPosition = 0 -> nil : 0 (as before)\"
\"Dimension.HorizontalTextPosition = 7 -> ERROR : 0 (as before)\"
\"Dimension.HorizontalTextPosition = 40000 -> ERROR : 0 (as before)\"
\"Dimension.HorizontalTextPosition = 2.600000 -> nil : 3\" \"Dimension.HorizontalTextPosition = nil -> ERROR : 0 (as before)\"
\"Dimension.ToleranceDisplay = 1 -> nil : 1\" \"Dimension.ToleranceDisplay = 25 -> ERROR : 0 (as before)\"
\"Dimension.ToleranceDisplay = 70000 -> ERROR : 0 (as before)\" \"Dimension.ToleranceDisplay = \\\"3\\\" -> nil : 3\"
\"Dimension.Fit = 0 -> nil : 0\" \"Dimension.Fit = 1.400000 -> nil : 1\"
\"Dimension.Fit = \\\"a\\\" -> ERROR : 3 (as before)\"
\"Dimension.LinearScaleFactor = 0.000000 -> ERROR : 1.000000 (as before)\" \"Dimension.TextRotation = 7 -> nil : 0.716815\"
\"Dimension.TextRotation = 100.000000 -> nil : 5.752220\" \"Dimension.Rotation = 7 -> nil : 0.716815\"
\"Dimension.Rotation = 100.000000 -> nil : 5.752220\" \"Dimension.TextGap = 5 -> nil : 5.000000\"
\"Dimension.TextGap = -1.500000 -> nil : -1.500000\" \"Dimension.TextGap = 10000000000.00000 -> nil : 10000000000.00000\"
\"Dimension.RoundDistance = 0 -> nil : 0.000000 (as before)\"
\"Dimension.RoundDistance = 0.000000 -> nil : 0.000000 (as before)\" \"Dimension.ExtensionLineExtend = 5 -> nil : 5.000000\"
\"Dimension.ExtensionLineExtend = 100.000000 -> nil : 100.000000\" \"Hatch.PatternAngle = -1 -> nil : -1.000000\"
\"Hatch.PatternScale = 0 -> ERROR : 1.000000 (as before)\" \"Hatch.PatternScale = \\\"a\\\" -> ERROR : 1.000000 (as before)\"
\"Hatch.PatternSpace = 5 -> nil : 5.000000\" \"Hatch.PatternSpace = -1.500000 -> ERROR : 1.000000 (as before)\"
\"Hatch.PatternSpace = 10000000000.00000 -> nil : 10000000000.00000\"
\"Hatch.PatternSpace = :vlax-true -> ERROR : 1.000000 (as before)\" \"Hatch.PatternDouble = -1 -> nil : :vlax-true\"
\"Hatch.PatternDouble = \\\"a\\\" -> ERROR : :vlax-false (as before)\" \"Hatch.PatternDouble = T -> nil : :vlax-true\"
\"Hatch.HatchStyle = 1 -> nil : 1\" \"Hatch.HatchStyle = 257 -> ERROR : 0 (as before)\"
\"Hatch.HatchStyle = \\\"3\\\" -> ERROR : 0 (as before)\" \"Hatch.AssociativeHatch = 0 -> nil : :vlax-false (as before)\"
\"Hatch.AssociativeHatch = 2 -> ERROR : :vlax-false (as before)\" \"Hatch.ISOPenWidth = -1 -> nil : 100 (as before)\"
\"Hatch.ISOPenWidth = 2 -> nil : -1\" \"Hatch.ISOPenWidth = 255 -> nil : -1\" \"Hatch.ISOPenWidth = 300 -> nil : -1\"
\"Hatch.ISOPenWidth = 1.400000 -> nil : -1\" \"Hatch.Elevation = 0 -> nil : 0.000000 (as before)\"
\"Hatch.Elevation = 0.000000 -> nil : 0.000000 (as before)\" \"Hatch.Elevation = \\\"a\\\" -> ERROR : 0.000000 (as before)\"
\"Layer.Color = 2 -> nil : 2\" \"Layer.Color = 255 -> nil : 255\" \"Layer.Color = 300 -> ERROR : 7 (as before)\"
\"Layer.Color = 1.400000 -> nil : 1\" \"Layer.Color = \\\"a\\\" -> ERROR : 7 (as before)\"
\"Layer.Linetype = nil -> ERROR : \\\"Continuous\\\" (as before)\" \"Layer.Lineweight = 25 -> nil : 25\"
\"Layer.Lineweight = 70000 -> ERROR : -3 (as before)\" \"Layer.LayerOn = 0 -> nil : :vlax-false\"
\"Layer.LayerOn = 2 -> nil : :vlax-true (as before)\" \"Layer.LayerOn = \\\"1\\\" -> nil : :vlax-true (as before)\"
\"Layer.Freeze = 0 -> nil : :vlax-false (as before)\" \"Layer.Freeze = 2 -> nil : :vlax-true\"
\"Layer.Freeze = \\\"1\\\" -> nil : :vlax-true\" \"Layer.Lock = 0 -> nil : :vlax-false (as before)\"
\"Layer.Lock = 2 -> nil : :vlax-true\" \"Layer.Lock = \\\"1\\\" -> nil : :vlax-true\"
\"Layer.Plottable = 0 -> nil : :vlax-false\" \"Layer.Plottable = 2 -> nil : :vlax-true (as before)\"
\"Layer.Plottable = \\\"1\\\" -> nil : :vlax-true (as before)\" \"Layer.Description = \\\"\\\" -> nil : \\\"\\\" (as before)\"
\"TextStyle.Height = -1 -> ERROR : 0.000000 (as before)\" \"TextStyle.Height = 100.000000 -> nil : 100.000000\"
\"TextStyle.Height = nil -> ERROR : 0.000000 (as before)\" \"TextStyle.LastHeight = 0.000000 -> ERROR : 2.500000 (as before)\"
\"TextStyle.Width = 5 -> nil : 5.000000\" \"TextStyle.Width = 10000000000.00000 -> ERROR : 1.000000 (as before)\"
\"TextStyle.ObliqueAngle = -1.500000 -> ERROR : 0.000000 (as before)\"
\"TextStyle.TextGenerationFlag = 0 -> nil : 0 (as before)\" \"TextStyle.TextGenerationFlag = 7 -> nil : 7\"
\"TextStyle.TextGenerationFlag = 256 -> ERROR : 0 (as before)\" \"TextStyle.TextGenerationFlag = 2.600000 -> nil : 3\"")
    (%more-group-values-give :bricscad-v25 program "\"Line.Linetype = \\\"\\\" -> ERROR : \\\"ByLayer\\\" (as before)\" \"Line.LinetypeScale = 0 -> nil : 0.000000\"
\"Line.LinetypeScale = 0.000000 -> nil : 0.000000\" \"Line.LinetypeScale = \\\"a\\\" -> ERROR : 1.000000 (as before)\"
\"Line.Lineweight = -1 -> nil : -1 (as before)\" \"Line.Lineweight = 2 -> nil : -1 (as before)\"
\"Line.Lineweight = 255 -> nil : -1 (as before)\" \"Line.Lineweight = 300 -> nil : -1 (as before)\"
\"Line.Lineweight = 1.400000 -> nil : -1 (as before)\" \"Line.Lineweight = \\\"a\\\" -> ERROR : -1 (as before)\"
\"Line.Color = 0 -> nil : 0\" \"Line.Color = 7 -> nil : 7\" \"Line.Color = 256 -> nil : 256 (as before)\"
\"Line.Color = 70000 -> ERROR : 256 (as before)\" \"Line.Color = \\\"3\\\" -> nil : 3\"
\"Line.Visible = 0 -> nil : :VLAX-FALSE\" \"Line.Visible = 2 -> nil : :VLAX-TRUE (as before)\"
\"Line.Visible = \\\"1\\\" -> nil : :VLAX-TRUE (as before)\"
\"Line.StartPoint = (0.000000 0.000000 0.000000 ) -> nil : (0.000000 0.000000 0.000000 )\"
\"Line.StartPoint = \\\"a\\\" -> ERROR : (1.000000 2.000000 0.000000 ) (as before)\"
\"Line.Normal = (1.000000 2.000000 ) -> nil : (0.447214 0.894427 0.000000 )\"
\"Line.Normal = nil -> ERROR : (0.000000 0.000000 1.000000 ) (as before)\" \"Line.Thickness = -1 -> nil : -1.000000\"
\"Line.Thickness = 100.000000 -> nil : 100.000000\"
\"Circle.Center = (1.000000 2.000000 3.000000 4.000000 ) -> nil : (1.000000 2.000000 3.000000 )\"
\"Circle.Radius = 5 -> nil : 5.000000\" \"Circle.Radius = -1.500000 -> nil : -1.500000\"
\"Circle.Radius = 10000000000.00000 -> nil : 10000000000.00000\" \"Circle.Diameter = 5 -> nil : 5.000000\"
\"Circle.Diameter = -1.500000 -> nil : -1.500000\" \"Circle.Diameter = 10000000000.00000 -> nil : 10000000000.00000\"
\"Circle.Circumference = 5 -> nil : 5.000000\" \"Circle.Circumference = -1.500000 -> nil : -1.500000\"
\"Circle.Circumference = 10000000000.00000 -> nil : 10000000000.00000\" \"Circle.Area = 5 -> nil : 5.000000\"
\"Circle.Area = -1.500000 -> nil : 28.274334 (as before)\" \"Circle.Area = \\\"a\\\" -> ERROR : 28.274334 (as before)\"
\"Circle.Normal = (1.000000 2.000000 ) -> nil : (0.447214 0.894427 0.000000 )\"
\"Circle.Normal = nil -> ERROR : (0.000000 0.000000 1.000000 ) (as before)\" \"Arc.Radius = -1 -> nil : -1.000000\"
\"Arc.Radius = 100.000000 -> nil : 100.000000\" \"Arc.StartAngle = -1 -> nil : 5.283185\"
\"Arc.EndAngle = -1 -> nil : 5.283185\" \"Text.TextString = \\\"no such\\\" -> nil : \\\"no such\\\"\"
\"Text.Height = 5 -> nil : 5.000000\" \"Text.Height = -1.500000 -> ERROR : 2.500000 (as before)\"
\"Text.Height = 10000000000.00000 -> nil : 10000000000.00000\" \"Text.Height = :VLAX-TRUE -> ERROR : 2.500000 (as before)\"
\"Text.Rotation = -1.500000 -> nil : 4.783185\" \"Text.ScaleFactor = 5 -> nil : 5.000000\"
\"Text.ScaleFactor = -1.500000 -> nil : -1.500000\" \"Text.ScaleFactor = 10000000000.00000 -> nil : 10000000000.00000\"
\"Text.ScaleFactor = :VLAX-TRUE -> nil : -1.000000\" \"Text.ObliqueAngle = -1.500000 -> ERROR : 0.000000 (as before)\"
\"Text.Alignment = 0 -> nil : 0 (as before)\" \"Text.Alignment = 7 -> nil : 7\"
\"Text.Alignment = 256 -> ERROR : 0 (as before)\" \"Text.Alignment = 2.600000 -> nil : 2\"
\"Text.StyleName = 5 -> nil : \\\"Standard\\\" (as before)\" \"Text.Backward = 0 -> nil : :VLAX-FALSE (as before)\"
\"Text.Backward = 2 -> nil : :VLAX-TRUE\" \"Text.Backward = \\\"1\\\" -> nil : :VLAX-TRUE\"
\"Text.UpsideDown = 1 -> nil : :VLAX-TRUE\" \"Text.UpsideDown = 1.500000 -> nil : :VLAX-TRUE\"
\"Text.UpsideDown = T -> nil : :VLAX-TRUE\"
\"Text.InsertionPoint = (1.000000 2.000000 3.000000 4.000000 ) -> nil : (1.000000 2.000000 3.000000 )\"
\"Text.TextAlignmentPoint = (0.000000 0.000000 0.000000 ) -> nil : (0.000000 0.000000 0.000000 ) (as before)\"
\"Text.TextGenerationFlag = 1 -> nil : 0 (as before)\" \"Text.TextGenerationFlag = 25 -> nil : 0 (as before)\"
\"Text.TextGenerationFlag = 257 -> nil : 0 (as before)\" \"Text.TextGenerationFlag = 70000 -> nil : 0 (as before)\"
\"Text.TextGenerationFlag = \\\"3\\\" -> nil : 2\" \"MText.TextString = \\\"\\\" -> nil : \\\"\\\"\"
\"MText.TextString = nil -> ERROR : \\\"abc\\\" (as before)\" \"MText.Height = 10000000000.00000 -> nil : 10000000000.00000\"
\"MText.Width = -1 -> nil : 0.000000\" \"MText.Width = 100.000000 -> nil : 100.000000\"
\"MText.Width = nil -> ERROR : 20.000000 (as before)\" \"MText.Rotation = -1 -> nil : 5.283185\"
\"MText.Rotation = \\\"a\\\" -> ERROR : 0.000000 (as before)\" \"MText.AttachmentPoint = 7 -> nil : 7\"
\"MText.AttachmentPoint = 40000 -> ERROR : 1 (as before)\" \"MText.AttachmentPoint = 2.600000 -> nil : 2\"
\"MText.AttachmentPoint = nil -> ERROR : 1 (as before)\" \"MText.DrawingDirection = 1 -> nil : 1 (as before)\"
\"MText.DrawingDirection = 25 -> nil : 1 (as before)\" \"MText.DrawingDirection = 257 -> nil : 1 (as before)\"
\"MText.DrawingDirection = 70000 -> nil : 1 (as before)\" \"MText.DrawingDirection = \\\"3\\\" -> nil : 3\"
\"MText.LineSpacingFactor = 5 -> ERROR : 1.000000 (as before)\"
\"MText.LineSpacingFactor = 10000000000.00000 -> ERROR : 1.000000 (as before)\"
\"MText.LineSpacingStyle = 1 -> nil : 1 (as before)\" \"MText.LineSpacingStyle = 25 -> nil : 2\"
\"MText.LineSpacingStyle = 257 -> nil : 2\" \"MText.LineSpacingStyle = 70000 -> nil : 2\"
\"MText.LineSpacingStyle = \\\"3\\\" -> nil : 2\" \"MText.StyleName = \\\"\\\" -> nil : \\\"Standard\\\" (as before)\"
\"MText.StyleName = 1.500000 -> nil : \\\"Standard\\\" (as before)\" \"MText.BackgroundFill = 1 -> nil : :VLAX-TRUE\"
\"MText.BackgroundFill = 1.500000 -> nil : :VLAX-TRUE\" \"MText.BackgroundFill = nil -> nil : :VLAX-FALSE (as before)\"
\"Polyline.Closed = 1 -> nil : :VLAX-TRUE\" \"Polyline.Closed = 1.500000 -> nil : :VLAX-TRUE\"
\"Polyline.Closed = nil -> nil : :VLAX-FALSE (as before)\" \"Polyline.ConstantWidth = 0 -> nil : 0.000000 (as before)\"
\"Polyline.ConstantWidth = 0.000000 -> nil : 0.000000 (as before)\" \"Polyline.Elevation = 5 -> nil : 5.000000\"
\"Polyline.Elevation = -1.500000 -> nil : -1.500000\" \"Polyline.Elevation = 10000000000.00000 -> nil : 10000000000.00000\"
\"Polyline.Elevation = :VLAX-TRUE -> nil : -1.000000\" \"Polyline.LinetypeGeneration = -1 -> nil : :VLAX-TRUE\"
\"Polyline.LinetypeGeneration = T -> nil : :VLAX-TRUE\"
\"Polyline.Coordinates = (1.000000 2.000000 3.000000 4.000000 ) -> nil : (1.000000 2.000000 3.000000 4.000000 )\"
\"Ellipse.MajorAxis = (0.000000 0.000000 0.000000 ) -> nil : (4.000000 0.000000 0.000000 ) (as before)\"
\"Ellipse.RadiusRatio = 0 -> ERROR : 0.500000 (as before)\"
\"Ellipse.RadiusRatio = \\\"2.5\\\" -> ERROR : 0.500000 (as before)\"
\"Ellipse.MajorRadius = -1 -> ERROR : 4.000000 (as before)\" \"Ellipse.MajorRadius = 100.000000 -> nil : 100.000000\"
\"Ellipse.MajorRadius = nil -> ERROR : 4.000000 (as before)\"
\"Ellipse.MinorRadius = 0.000000 -> ERROR : 2.000000 (as before)\" \"Ellipse.StartAngle = 7 -> nil : 0.716815\"
\"Ellipse.StartAngle = 100.000000 -> nil : 5.752220\" \"Ellipse.EndParameter = 7 -> nil : 0.716815\"
\"Ellipse.EndParameter = 100.000000 -> nil : 5.752220\" \"Insert.Name = nil -> ERROR : \\\"OV-B\\\" (as before)\"
\"Insert.XScaleFactor = -1 -> nil : -1.000000\" \"Insert.XScaleFactor = 100.000000 -> nil : 100.000000\"
\"Insert.Rotation = -1 -> nil : 5.283185\"
\"Insert.InsertionPoint = (1.000000 2.000000 ) -> nil : (1.000000 2.000000 0.000000 ) (as before)\"
\"Point.Coordinates = (1.000000 2.000000 3.000000 4.000000 ) -> nil : (1.000000 2.000000 3.000000 )\"
\"Dimension.TextOverride = \\\"\\\" -> nil : \\\"\\\" (as before)\"
\"Dimension.TextOverride = nil -> ERROR : \\\"\\\" (as before)\"
\"Dimension.TextHeight = 10000000000.00000 -> nil : 10000000000.00000\"
\"Dimension.ScaleFactor = -1 -> ERROR : 1.000000 (as before)\" \"Dimension.ScaleFactor = 100.000000 -> nil : 100.000000\"
\"Dimension.ScaleFactor = nil -> ERROR : 1.000000 (as before)\" \"Dimension.ArrowheadSize = 0 -> nil : 0.000000\"
\"Dimension.ArrowheadSize = 10000000000.00000 -> nil : 10000000000.00000\" \"Dimension.PrimaryUnitsPrecision = 7 -> nil : 7\"
\"Dimension.PrimaryUnitsPrecision = \\\"3\\\" -> nil : 3\" \"Dimension.UnitsFormat = 1 -> nil : 1\"
\"Dimension.UnitsFormat = 25 -> ERROR : 2 (as before)\" \"Dimension.UnitsFormat = 70000 -> ERROR : 2 (as before)\"
\"Dimension.UnitsFormat = \\\"3\\\" -> nil : 3\" \"Dimension.DimensionLineColor = -1 -> ERROR : 0 (as before)\"
\"Dimension.DimensionLineColor = 2 -> nil : 2\" \"Dimension.DimensionLineColor = 255 -> nil : 255\"
\"Dimension.DimensionLineColor = 2.600000 -> nil : 2\" \"Dimension.TextColor = 1 -> nil : 1\"
\"Dimension.TextColor = 25 -> nil : 25\" \"Dimension.TextColor = 300 -> ERROR : 0 (as before)\"
\"Dimension.TextColor = 1.400000 -> nil : 1\" \"Dimension.TextColor = \\\"a\\\" -> ERROR : 0 (as before)\"
\"Dimension.VerticalTextPosition = 2.600000 -> nil : 3\" \"Dimension.HorizontalTextPosition = 0 -> nil : 0 (as before)\"
\"Dimension.HorizontalTextPosition = 256 -> ERROR : 0 (as before)\" \"Dimension.HorizontalTextPosition = 2.600000 -> nil : 3\"
\"Dimension.ToleranceDisplay = 2 -> nil : 1\" \"Dimension.ToleranceDisplay = 300 -> ERROR : 0 (as before)\"
\"Dimension.ToleranceDisplay = 1.400000 -> nil : 1\" \"Dimension.ToleranceDisplay = \\\"a\\\" -> ERROR : 0 (as before)\"
\"Dimension.Fit = 0 -> nil : 0\" \"Dimension.Fit = 7 -> ERROR : 3 (as before)\"
\"Dimension.Fit = 40000 -> ERROR : 3 (as before)\" \"Dimension.Fit = 2.600000 -> nil : 3 (as before)\"
\"Dimension.Fit = nil -> ERROR : 3 (as before)\" \"Dimension.LinearScaleFactor = -1 -> nil : -1.000000\"
\"Dimension.LinearScaleFactor = 100.000000 -> nil : 100.000000\" \"Dimension.TextRotation = -1 -> nil : -1.000000\"
\"Dimension.Rotation = -1 -> nil : 5.283185\" \"Dimension.TextGap = -1 -> nil : -1.000000\"
\"Dimension.TextGap = 100.000000 -> nil : 100.000000\" \"Dimension.RoundDistance = 5 -> nil : 5.000000\"
\"Dimension.RoundDistance = 10000000000.00000 -> nil : 10000000000.00000\"
\"Dimension.ExtensionLineExtend = 0.000000 -> nil : 0.000000\" \"Hatch.PatternAngle = 7 -> nil : 7.000000\"
\"Hatch.PatternAngle = 100.000000 -> nil : 100.000000\" \"Hatch.PatternScale = 5 -> nil : 5.000000\"
\"Hatch.PatternScale = \\\"a\\\" -> ERROR : 1.000000 (as before)\" \"Hatch.PatternSpace = 100.000000 -> nil : 100.000000\"
\"Hatch.PatternSpace = nil -> ERROR : 1.000000 (as before)\" \"Hatch.PatternDouble = -1 -> nil : :VLAX-FALSE (as before)\"
\"Hatch.PatternDouble = \\\"1\\\" -> nil : :VLAX-FALSE (as before)\" \"Hatch.HatchStyle = 0 -> nil : 0 (as before)\"
\"Hatch.HatchStyle = 7 -> nil : 7\" \"Hatch.HatchStyle = 256 -> nil : 256\" \"Hatch.HatchStyle = 40000 -> nil : 40000\"
\"Hatch.HatchStyle = 2.600000 -> nil : 3\" \"Hatch.HatchStyle = nil -> ERROR : 0 (as before)\"
\"Hatch.AssociativeHatch = -1 -> nil : :VLAX-TRUE\" \"Hatch.AssociativeHatch = \\\"a\\\" -> ERROR : :VLAX-FALSE (as before)\"
\"Hatch.AssociativeHatch = T -> nil : :VLAX-TRUE\" \"Hatch.ISOPenWidth = 1 -> nil : -1 (as before)\"
\"Hatch.ISOPenWidth = 25 -> nil : -1 (as before)\" \"Hatch.ISOPenWidth = 257 -> nil : -1 (as before)\"
\"Hatch.ISOPenWidth = 70000 -> nil : -1 (as before)\" \"Hatch.ISOPenWidth = \\\"3\\\" -> nil : -1 (as before)\"
\"Hatch.Elevation = 5 -> nil : 5.000000\" \"Hatch.Elevation = -1.500000 -> nil : -1.500000\"
\"Hatch.Elevation = 10000000000.00000 -> nil : 10000000000.00000\" \"Hatch.Elevation = :VLAX-TRUE -> nil : -1.000000\"
\"Layer.Color = 1 -> nil : 1\" \"Layer.Color = 25 -> nil : 25\" \"Layer.Color = 70000 -> ERROR : 7 (as before)\"
\"Layer.Color = \\\"3\\\" -> nil : 3\" \"Layer.Linetype = \\\"\\\" -> ERROR : \\\"Continuous\\\" (as before)\"
\"Layer.Lineweight = 0 -> nil : 0\" \"Layer.Lineweight = 7 -> nil : -1\" \"Layer.Lineweight = 256 -> nil : -1\"
\"Layer.Lineweight = 40000 -> nil : -1\" \"Layer.Lineweight = 2.600000 -> nil : -1\"
\"Layer.LayerOn = -1 -> nil : :VLAX-TRUE (as before)\" \"Layer.LayerOn = T -> nil : :VLAX-TRUE (as before)\"
\"Layer.Freeze = -1 -> nil : :VLAX-TRUE\" \"Layer.Freeze = \\\"a\\\" -> ERROR : :VLAX-FALSE (as before)\"
\"Layer.Freeze = T -> nil : :VLAX-TRUE\" \"Layer.Lock = -1 -> nil : :VLAX-TRUE\" \"Layer.Lock = T -> nil : :VLAX-TRUE\"
\"Layer.Plottable = -1 -> nil : :VLAX-TRUE (as before)\" \"Layer.Plottable = \\\"a\\\" -> ERROR : :VLAX-TRUE (as before)\"
\"Layer.Plottable = T -> nil : :VLAX-TRUE (as before)\" \"Layer.Description = 5 -> nil : \\\"5\\\"\"
\"TextStyle.Height = 0 -> nil : 0.000000\" \"TextStyle.Height = 0.000000 -> nil : 0.000000\"
\"TextStyle.LastHeight = 0 -> ERROR : 2.500000 (as before)\"
\"TextStyle.LastHeight = \\\"a\\\" -> ERROR : 2.500000 (as before)\" \"TextStyle.Width = 5 -> nil : 5.000000\"
\"TextStyle.Width = -1.500000 -> nil : 1.000000 (as before)\"
\"TextStyle.Width = 10000000000.00000 -> nil : 10000000000.00000\" \"TextStyle.ObliqueAngle = 7 -> nil : 0.716815\"
\"TextStyle.ObliqueAngle = 100.000000 -> nil : 5.752220\" \"TextStyle.TextGenerationFlag = -1 -> nil : 6\"
\"TextStyle.TextGenerationFlag = 2 -> nil : 2\" \"TextStyle.TextGenerationFlag = 255 -> nil : 6\"
\"TextStyle.TextGenerationFlag = 300 -> nil : 4\" \"TextStyle.TextGenerationFlag = 1.400000 -> nil : 0 (as before)\"")))

(test odd-values-of-more-properties
  (let ((program "(vl-load-com)
(defun ov-p (ovp-x / ovp-s) (cond ((null ovp-x) \"nil\") ((= 'REAL (type ovp-x)) (rtos ovp-x 2 6))
  ((= 'VARIANT (type ovp-x)) (setq ovp-s (vl-catch-all-apply 'vlax-variant-value (list ovp-x))) (if (vl-catch-all-error-p ovp-s) \"<variant>\" (ov-p ovp-s)))
  ((= 'SAFEARRAY (type ovp-x)) (setq ovp-s (vl-catch-all-apply 'vlax-safearray->list (list ovp-x))) (if (vl-catch-all-error-p ovp-s) \"<empty>\" (ov-p ovp-s)))
  ((= 'VLA-OBJECT (type ovp-x)) \"<object>\")
  ((= 'LIST (type ovp-x)) (setq ovp-s \"(\") (while (and ovp-x (listp ovp-x)) (setq ovp-s (strcat ovp-s (ov-p (car ovp-x)) \" \") ovp-x (cdr ovp-x))) (strcat ovp-s \")\"))
  (T (vl-prin1-to-string ovp-x))))
(setq ov-doc (vla-get-activedocument (vlax-get-acad-object)) ov-ms (vla-get-modelspace ov-doc) ov-n 0)
(defun ov-pt (ova-x ova-y ova-z) (vlax-3d-point (list ova-x ova-y ova-z)))
(defun ov-da (ova-l) (vlax-safearray-fill (vlax-make-safearray vlax-vbdouble (cons 0 (1- (length ova-l)))) ova-l))
(entmake '((0 . \"BLOCK\") (2 . \"OV-B\") (70 . 0) (10 0.0 0.0 0.0))) (entmake '((0 . \"LINE\") (8 . \"0\") (10 0.0 0.0 0.0) (11 1.0 0.0 0.0))) (entmake '((0 . \"ENDBLK\")))
(defun ov-new (ovn-k)
  (setq ov-n (1+ ov-n))
  (cond ((= ovn-k \"Line\") (vla-addline ov-ms (ov-pt 1.0 2.0 0.0) (ov-pt 5.0 2.0 0.0)))
        ((= ovn-k \"Circle\") (vla-addcircle ov-ms (ov-pt 1.0 2.0 0.0) 3.0))
        ((= ovn-k \"Arc\") (vla-addarc ov-ms (ov-pt 1.0 2.0 0.0) 3.0 0.5 2.0))
        ((= ovn-k \"Text\") (vla-addtext ov-ms \"abc\" (ov-pt 1.0 2.0 0.0) 2.5))
        ((= ovn-k \"MText\") (vla-addmtext ov-ms (ov-pt 1.0 2.0 0.0) 20.0 \"abc\"))
        ((= ovn-k \"Polyline\") (vla-addlightweightpolyline ov-ms (ov-da '(0.0 0.0 4.0 0.0 4.0 3.0))))
        ((= ovn-k \"Ellipse\") (vla-addellipse ov-ms (ov-pt 1.0 2.0 0.0) (ov-pt 4.0 0.0 0.0) 0.5))
        ((= ovn-k \"Insert\") (vla-insertblock ov-ms (ov-pt 1.0 2.0 0.0) \"OV-B\" 1.0 1.0 1.0 0.5))
        ((= ovn-k \"Point\") (vla-addpoint ov-ms (ov-pt 1.0 2.0 0.0)))
        ((= ovn-k \"Dimension\") (vla-adddimaligned ov-ms (ov-pt 0.0 0.0 0.0) (ov-pt 4.0 0.0 0.0) (ov-pt 2.0 2.0 0.0)))
        ((= ovn-k \"Hatch\") (vla-addhatch ov-ms 1 \"ANSI31\" :vlax-false))
        ((= ovn-k \"Attribute\") (vla-addattribute ov-ms 2.5 0 \"prompt\" (ov-pt 1.0 2.0 0.0) \"TAG\" \"abc\"))
        ((= ovn-k \"Leader\") (vlax-ename->vla-object (entmakex (list '(0 . \"LEADER\") '(100 . \"AcDbEntity\") '(8 . \"0\") '(100 . \"AcDbLeader\") (cons 3 (getvar \"DIMSTYLE\")) '(71 . 1) '(72 . 0) '(73 . 3) '(74 . 1) '(75 . 0) '(40 . 1.0) '(41 . 1.0) '(76 . 3) '(10 0.0 0.0 0.0) '(10 4.0 3.0 0.0) '(10 8.0 3.0 0.0)))))
        ((= ovn-k \"Spline\") (vla-addspline ov-ms (ov-da '(0.0 0.0 0.0 1.0 2.0 0.0 3.0 1.0 0.0 5.0 2.0 0.0)) (ov-pt 0.0 0.0 0.0) (ov-pt 0.0 0.0 0.0)))
        ((= ovn-k \"Ray\") (vla-addray ov-ms (ov-pt 1.0 2.0 0.0) (ov-pt 2.0 2.0 0.0)))
        ((= ovn-k \"Solid\") (vla-addsolid ov-ms (ov-pt 0.0 0.0 0.0) (ov-pt 1.0 0.0 0.0) (ov-pt 0.0 1.0 0.0) (ov-pt 1.0 1.0 0.0)))
        ((= ovn-k \"3DFace\") (vla-add3dface ov-ms (ov-pt 0.0 0.0 0.0) (ov-pt 1.0 0.0 0.0) (ov-pt 1.0 1.0 0.0) (ov-pt 0.0 1.0 0.0)))
        ((= ovn-k \"3DPoly\") (vla-add3dpoly ov-ms (ov-da '(0.0 0.0 0.0 1.0 2.0 0.0 3.0 1.0 0.0))))
        ((= ovn-k \"Heavy\") (vla-addpolyline ov-ms (ov-da '(0.0 0.0 0.0 1.0 2.0 0.0 3.0 1.0 0.0))))
        ((= ovn-k \"Box\") (vla-addbox ov-ms (ov-pt 5.0 5.0 5.0) 2.0 3.0 4.0))
        ((= ovn-k \"Tolerance\") (vla-addtolerance ov-ms \"{\\\\Fgdt;j}%%v0.1\" (ov-pt 1.0 2.0 0.0) (ov-pt 1.0 0.0 0.0)))
        ((= ovn-k \"Block\") (vla-add (vla-get-blocks ov-doc) (ov-pt 0.0 0.0 0.0) (strcat \"OV-\" (itoa ov-n))))
        ((= ovn-k \"Linetype\") (vla-add (vla-get-linetypes ov-doc) (strcat \"OV-\" (itoa ov-n))))
        ((= ovn-k \"View\") (vla-add (vla-get-views ov-doc) (strcat \"OV-\" (itoa ov-n))))
        ((= ovn-k \"Viewport\") (vla-add (vla-get-viewports ov-doc) (strcat \"OV-\" (itoa ov-n))))
        ((= ovn-k \"UCS\") (vla-add (vla-get-usercoordinatesystems ov-doc) (ov-pt 0.0 0.0 0.0) (ov-pt 1.0 0.0 0.0) (ov-pt 0.0 1.0 0.0) (strcat \"OV-\" (itoa ov-n))))
        ((= ovn-k \"Layer\") (vla-add (vla-get-layers ov-doc) (strcat \"OV-\" (itoa ov-n))))
        ((= ovn-k \"TextStyle\") (vla-add (vla-get-textstyles ov-doc) (strcat \"OV-\" (itoa ov-n))))))
(setq ov-real (list 5 0 -1 -1.5 0.0 100.0 1.0e10 \"2.5\" \"a\" nil :vlax-true)
      ov-angle (list 7 -1 -1.5 100.0 \"2.5\" \"a\" nil)
      ov-int (list -1 0 1 2 7 25 255 256 257 300 40000 70000 1.4 2.6 \"3\" \"a\" nil)
      ov-text (list \"\" \"no such\" 5 1.5 nil)
      ov-flag (list 0 1 -1 2 1.5 \"a\" \"1\" nil T)
      ov-point (list (ov-pt 7.0 8.0 9.0) (ov-pt 0.0 0.0 0.0) (ov-da '(1.0 2.0)) (ov-da '(1.0 2.0 3.0 4.0)) (vlax-make-variant 5.0) 5.0 \"a\" '(7.0 8.0 9.0) nil))
(setq ov-name (list \"\" \"no such\" \"a|b\" \"a*b\" \"0\" \"Standard\" 5 1.5 nil \"ByLayer\" \"ByBlock\" \"CONTINUOUS\"))
(setq ov-kinds (list
 (cons \"Text\" (list (list \"ScaleFactor\" (list 1.0e-7 1.0e-6 0.001 0.01 99.0 101.0 1000.0 10001.0 1.0e6 1.0e7)) (list \"ObliqueAngle\" (list 1.4 1.483 1.484 1.49 1.6 2.0 4.0 4.7 4.79 4.8 4.9 -1.483 -1.484 -2.0 -4.8)) (list \"TextGenerationFlag\" (list 2 4 6 0)) (list \"Color\" (list 257 258 \"ByLayer\")) (list \"Layer\" (list \"Defpoints\"))))
 (cons \"Layer\" (list (list \"Linetype\" (list \"ByLayer\" \"ByBlock\" \"CONTINUOUS\" \"continuous\")) (list \"Color\" (list 255 -3)) (list \"Name\" ov-name)))
 (cons \"TextStyle\" (list (list \"Width\" (list 1.0e-7 0.001 0.01 101.0 1000.0 10001.0 1.0e6)) (list \"ObliqueAngle\" (list 1.4 1.483 1.484 1.49 1.6 2.0 4.0 4.7 4.79 4.8 4.9 -1.483 -1.484 -2.0 -4.8)) (list \"LastHeight\" (list 1.0e-7 1.0e10)) (list \"FontFile\" ov-text) (list \"Name\" ov-name)))
 (cons \"Attribute\" (list (list \"TagString\" (list \"\" \"a b\" \"ab\" 5 1.5 nil)) (list \"PromptString\" ov-text) (list \"TextString\" ov-text) (list \"Mode\" ov-int) (list \"Invisible\" ov-flag) (list \"Constant\" ov-flag) (list \"FieldLength\" ov-int) (list \"Height\" ov-real) (list \"Alignment\" ov-int) (list \"StyleName\" ov-text)))
 (cons \"Leader\" (list (list \"Type\" ov-int) (list \"ArrowheadType\" ov-int) (list \"ArrowheadSize\" ov-real) (list \"DimensionLineColor\" ov-int) (list \"StyleName\" ov-text) (list \"ScaleFactor\" ov-real) (list \"TextGap\" ov-real)))
 (cons \"Spline\" (list (list \"FitTolerance\" ov-real) (list \"Closed\" ov-flag) (list \"StartTangent\" ov-point)))
 (cons \"Ray\" (list (list \"BasePoint\" ov-point) (list \"SecondPoint\" ov-point) (list \"DirectionVector\" ov-point)))
 (cons \"Solid\" (list (list \"Normal\" ov-point) (list \"Thickness\" ov-real)))
 (cons \"3DFace\" (list (list \"VisibilityEdge1\" ov-flag)))
 (cons \"3DPoly\" (list (list \"Closed\" ov-flag) (list \"Type\" ov-int)))
 (cons \"Heavy\" (list (list \"Closed\" ov-flag) (list \"Type\" ov-int) (list \"Elevation\" ov-real) (list \"Thickness\" ov-real) (list \"ConstantWidth\" ov-real) (list \"Normal\" ov-point)))
 (cons \"Box\" (list (list \"Material\" ov-text) (list \"Color\" ov-int)))
 (cons \"Tolerance\" (list (list \"TextString\" ov-text) (list \"StyleName\" ov-text) (list \"TextHeight\" ov-real) (list \"TextColor\" ov-int) (list \"ScaleFactor\" ov-real) (list \"DirectionVector\" ov-point) (list \"InsertionPoint\" ov-point)))
 (cons \"Block\" (list (list \"Name\" ov-name) (list \"Origin\" ov-point) (list \"Units\" ov-int) (list \"BlockScaling\" ov-int) (list \"Explodable\" ov-flag) (list \"Comments\" ov-text)))
 (cons \"Linetype\" (list (list \"Name\" ov-name) (list \"Description\" ov-text)))
 (cons \"View\" (list (list \"Name\" ov-name) (list \"Height\" ov-real) (list \"Width\" ov-real) (list \"Center\" ov-point) (list \"Direction\" ov-point) (list \"Target\" ov-point)))
 (cons \"Viewport\" (list (list \"Height\" ov-real) (list \"Width\" ov-real) (list \"GridOn\" ov-flag) (list \"SnapOn\" ov-flag) (list \"SnapRotationAngle\" ov-angle) (list \"ArcSmoothness\" ov-int) (list \"Direction\" ov-point) (list \"Center\" ov-point)))
 (cons \"UCS\" (list (list \"Origin\" ov-point) (list \"XVector\" ov-point) (list \"YVector\" ov-point)))))
(defun ov-get (ovg-o ovg-m / ovg-v) (setq ovg-v (vl-catch-all-apply 'vlax-get-property (list ovg-o ovg-m))) (if (vl-catch-all-error-p ovg-v) \"unreadable\" (ov-p ovg-v)))
(foreach ov-k ov-kinds
 (foreach ov-m (cdr ov-k)
  (foreach ov-v (cadr ov-m)
   (setq ov-o (vl-catch-all-apply 'ov-new (list (car ov-k))))
   (if (vl-catch-all-error-p ov-o) (og-out (strcat (car ov-k) \" not made\"))
    (progn
     (setq ov-b (ov-get ov-o (car ov-m)) ov-r (vl-catch-all-apply 'vlax-put-property (list ov-o (car ov-m) ov-v)) ov-a (ov-get ov-o (car ov-m)))
     (og-out (strcat (car ov-k) \".\" (car ov-m) \" = \" (ov-p ov-v) \" -> \" (cond ((vl-catch-all-error-p ov-r) \"ERROR\") (T (ov-p ov-r))) \" : \" ov-a (if (= ov-a ov-b) \" (as before)\" \"\")))
     (vl-catch-all-apply 'vla-delete (list ov-o)))))))"))
    (%more-group-values-give :autocad-2022 program "\"Text.ScaleFactor = 0.001000 -> nil : 0.001000\" \"Text.ScaleFactor = 101.000000 -> nil : 101.000000\"
\"Text.ScaleFactor = 1000000.000000 -> nil : 1.000000 (as before)\" \"Text.ObliqueAngle = 1.483000 -> nil : 1.483000\"
\"Text.ObliqueAngle = 4.700000 -> ERROR : 0.000000 (as before)\" \"Text.ObliqueAngle = 4.900000 -> nil : 4.900000\"
\"Text.ObliqueAngle = -2.000000 -> nil : 0.000000 (as before)\" \"Text.TextGenerationFlag = 4 -> nil : 4\"
\"Text.Color = 258 -> ERROR : 256 (as before)\" \"Layer.Linetype = \\\"ByLayer\\\" -> nil : \\\"Continuous\\\" (as before)\"
\"Layer.Linetype = \\\"continuous\\\" -> nil : \\\"Continuous\\\" (as before)\"
\"Layer.Name = \\\"a*b\\\" -> ERROR : \\\"OV-43\\\" (as before)\" \"Layer.Name = 5 -> nil : \\\"5\\\"\"
\"Layer.Name = \\\"ByBlock\\\" -> nil : \\\"ByBlock\\\"\" \"TextStyle.Width = 1000.000000 -> ERROR : 1.000000 (as before)\"
\"TextStyle.ObliqueAngle = 1.400000 -> nil : 1.400000\" \"TextStyle.ObliqueAngle = 1.490000 -> ERROR : 0.000000 (as before)\"
\"TextStyle.ObliqueAngle = 4.800000 -> nil : 4.800000\" \"TextStyle.LastHeight = 0.000000 -> nil : 0.000000\"
\"TextStyle.Name = \\\"a*b\\\" -> ERROR : \\\"OV-84\\\" (as before)\"
\"TextStyle.Name = \\\"ByLayer\\\" -> ERROR : \\\"OV-90\\\" (as before)\" \"Attribute.TagString = 5 -> nil : \\\"5\\\"\"
\"Attribute.PromptString = \\\"no such\\\" -> nil : \\\"no such\\\"\" \"Attribute.TextString = \\\"\\\" -> nil : \\\"\\\"\"
\"Attribute.Mode = 1 -> nil : 1\" \"Attribute.Mode = 25 -> nil : 25\" \"Attribute.Mode = 257 -> ERROR : 0 (as before)\"
\"Attribute.Mode = \\\"3\\\" -> nil : 3\" \"Attribute.Invisible = 0 -> nil : :vlax-false (as before)\"
\"Attribute.Invisible = 2 -> nil : :vlax-true\" \"Attribute.Invisible = \\\"1\\\" -> nil : :vlax-true\"
\"Attribute.Constant = 0 -> nil : :vlax-false (as before)\" \"Attribute.Constant = 2 -> nil : :vlax-true\"
\"Attribute.Constant = \\\"1\\\" -> nil : :vlax-true\" \"Attribute.FieldLength = 2 -> nil : 2\"
\"Attribute.FieldLength = 255 -> nil : 255\" \"Attribute.FieldLength = 300 -> nil : 300\"
\"Attribute.FieldLength = 2.600000 -> nil : 3\" \"Attribute.FieldLength = nil -> ERROR : 0 (as before)\"
\"Attribute.Height = 100.000000 -> nil : 100.000000\" \"Attribute.Alignment = 0 -> nil : 0 (as before)\"
\"Attribute.Alignment = 7 -> nil : 7\" \"Attribute.Alignment = 256 -> ERROR : 0 (as before)\"
\"Attribute.Alignment = 2.600000 -> nil : 3\" \"Attribute.StyleName = 5 -> ERROR : \\\"Standard\\\" (as before)\"
\"Leader.Type = 1 -> nil : 1\" \"Leader.ArrowheadType = 0 -> nil : 0 (as before)\" \"Leader.ArrowheadType = 7 -> nil : 7\"
\"Leader.ArrowheadType = 256 -> ERROR : 0 (as before)\" \"Leader.ArrowheadType = 2.600000 -> nil : 3\"
\"Leader.ArrowheadSize = 0.000000 -> nil : 0.000000\" \"Leader.DimensionLineColor = 2 -> nil : 2\"
\"Leader.DimensionLineColor = 255 -> nil : 255\" \"Leader.DimensionLineColor = 300 -> ERROR : 0 (as before)\"
\"Leader.DimensionLineColor = 1.400000 -> nil : 1\" \"Leader.DimensionLineColor = \\\"a\\\" -> ERROR : 0 (as before)\"
\"Leader.ScaleFactor = 0 -> nil : 1.000000 (as before)\" \"Leader.ScaleFactor = 0.000000 -> nil : 1.000000 (as before)\"
\"Spline.FitTolerance = 5 -> nil : 5.000000\" \"Spline.FitTolerance = 10000000000.00000 -> nil : 10000000000.00000\"
\"Spline.Closed = -1 -> ERROR : :vlax-false (as before)\" \"Spline.Closed = T -> ERROR : :vlax-false (as before)\"
\"Ray.BasePoint = (0.000000 0.000000 0.000000 ) -> nil : (0.000000 0.000000 0.000000 )\"
\"Ray.SecondPoint = (1.000000 2.000000 ) -> ERROR : (2.000000 2.000000 0.000000 ) (as before)\"
\"Ray.DirectionVector = (1.000000 2.000000 3.000000 4.000000 ) -> ERROR : (1.000000 0.000000 0.000000 ) (as before)\"
\"Solid.Normal = \\\"a\\\" -> ERROR : (0.000000 0.000000 1.000000 ) (as before)\"
\"Solid.Thickness = 0 -> nil : 0.000000 (as before)\" \"Solid.Thickness = 0.000000 -> nil : 0.000000 (as before)\"
\"3DFace.VisibilityEdge1 = 0 -> nil : :vlax-false\" \"3DFace.VisibilityEdge1 = 2 -> nil : :vlax-true (as before)\"
\"3DFace.VisibilityEdge1 = \\\"1\\\" -> nil : :vlax-true (as before)\" \"3DPoly.Closed = 0 -> nil : :vlax-false (as before)\"
\"3DPoly.Closed = 2 -> nil : :vlax-true\" \"3DPoly.Closed = \\\"1\\\" -> nil : :vlax-true\"
\"3DPoly.Type = -1 -> ERROR : 0 (as before)\" \"3DPoly.Type = 2 -> nil : 2\" \"3DPoly.Type = 255 -> ERROR : 0 (as before)\"
\"3DPoly.Type = 1.400000 -> nil : 1\" \"Heavy.Closed = 1 -> nil : :vlax-true\" \"Heavy.Closed = 1.500000 -> nil : :vlax-true\"
\"Heavy.Closed = nil -> ERROR : :vlax-false (as before)\" \"Heavy.Type = 0 -> nil : 0 (as before)\"
\"Heavy.Type = 7 -> ERROR : 0 (as before)\" \"Heavy.Type = 40000 -> ERROR : 0 (as before)\"
\"Heavy.Type = 2.600000 -> nil : 3\" \"Heavy.Type = nil -> ERROR : 0 (as before)\" \"Heavy.Elevation = -1 -> nil : -1.000000\"
\"Heavy.Elevation = 100.000000 -> nil : 100.000000\" \"Heavy.Thickness = 0 -> nil : 0.000000 (as before)\"
\"Heavy.Thickness = 0.000000 -> nil : 0.000000 (as before)\" \"Heavy.Thickness = \\\"a\\\" -> ERROR : 0.000000 (as before)\"
\"Heavy.ConstantWidth = 5 -> nil : 5.000000\" \"Heavy.ConstantWidth = -1.500000 -> ERROR : 0.000000 (as before)\"
\"Heavy.ConstantWidth = 10000000000.00000 -> nil : 10000000000.00000\"
\"Heavy.ConstantWidth = :vlax-true -> ERROR : 0.000000 (as before)\"
\"Box.Material = \\\"\\\" -> ERROR : \\\"ByLayer\\\" (as before)\" \"Box.Color = 0 -> nil : 0\" \"Box.Color = 7 -> nil : 7\"
\"Box.Color = 256 -> nil : 256 (as before)\" \"Box.Color = 2.600000 -> nil : 3\"
\"Tolerance.TextString = 5 -> nil : \\\"5\\\"\" \"Tolerance.TextHeight = 100.000000 -> nil : 100.000000\"
\"Tolerance.TextColor = 0 -> nil : 0 (as before)\" \"Tolerance.TextColor = 7 -> nil : 7\"
\"Tolerance.TextColor = 256 -> nil : 256\" \"Tolerance.TextColor = 2.600000 -> nil : 3\"
\"Tolerance.ScaleFactor = -1 -> ERROR : 1.000000 (as before)\" \"Tolerance.ScaleFactor = 100.000000 -> nil : 100.000000\"
\"Tolerance.ScaleFactor = nil -> ERROR : 1.000000 (as before)\"
\"Tolerance.DirectionVector = nil -> ERROR : (1.000000 0.000000 0.000000 ) (as before)\"
\"Block.Name = \\\"\\\" -> ERROR : \\\"OV-551\\\" (as before)\" \"Block.Name = 5 -> nil : \\\"5\\\"\"
\"Block.Name = \\\"ByBlock\\\" -> nil : \\\"ByBlock\\\"\"
\"Block.Origin = (1.000000 2.000000 ) -> ERROR : (0.000000 0.000000 0.000000 ) (as before)\" \"Block.Units = 2 -> nil : 2\"
\"Block.Units = 2.600000 -> nil : 3\" \"Block.Units = nil -> ERROR : 0 (as before)\"
\"Block.BlockScaling = 1.400000 -> nil : 1\" \"Block.Explodable = 0 -> nil : :vlax-false\"
\"Block.Explodable = 2 -> nil : :vlax-true (as before)\" \"Block.Explodable = \\\"1\\\" -> nil : :vlax-true (as before)\"
\"Block.Comments = \\\"\\\" -> nil : \\\"\\\" (as before)\" \"Block.Comments = nil -> ERROR : \\\"\\\" (as before)\"
\"Linetype.Name = \\\"a|b\\\" -> nil : \\\"a|b\\\"\" \"Linetype.Name = \\\"Standard\\\" -> nil : \\\"Standard\\\"\"
\"Linetype.Description = \\\"\\\" -> nil : \\\"\\\" (as before)\"
\"View.Name = \\\"a*b\\\" -> ERROR : \\\"OV-640\\\" (as before)\" \"View.Name = 5 -> nil : \\\"5\\\"\"
\"View.Name = \\\"ByBlock\\\" -> nil : \\\"ByBlock\\\"\" \"View.Height = 0 -> nil : 0.000000\"
\"View.Height = 0.000000 -> nil : 0.000000\" \"View.Width = 5 -> nil : 5.000000\"
\"View.Width = -1.500000 -> nil : -1.500000\" \"View.Width = 10000000000.00000 -> nil : 10000000000.00000\"
\"View.Direction = (0.000000 0.000000 0.000000 ) -> nil : (0.000000 0.000000 0.000000 )\"
\"View.Direction = \\\"a\\\" -> ERROR : (0.000000 0.000000 1.000000 ) (as before)\"
\"View.Target = nil -> ERROR : (0.000000 0.000000 0.000000 ) (as before)\"
\"Viewport.Height = 100.000000 -> nil : 100.000000\" \"Viewport.Width = 100.000000 -> nil : 100.000000\"
\"Viewport.GridOn = 1 -> nil : :vlax-true\" \"Viewport.GridOn = 1.500000 -> nil : :vlax-true\"
\"Viewport.SnapOn = 1 -> nil : :vlax-true\" \"Viewport.SnapOn = 1.500000 -> nil : :vlax-true\"
\"Viewport.SnapOn = nil -> ERROR : :vlax-false (as before)\" \"Viewport.SnapRotationAngle = -1 -> nil : -1.000000\"
\"Viewport.SnapRotationAngle = \\\"a\\\" -> ERROR : 0.000000 (as before)\" \"Viewport.ArcSmoothness = 7 -> nil : 7\"
\"Viewport.ArcSmoothness = 256 -> nil : 256\" \"Viewport.ArcSmoothness = 40000 -> ERROR : 100 (as before)\"
\"Viewport.ArcSmoothness = 2.600000 -> nil : 3\" \"Viewport.ArcSmoothness = nil -> ERROR : 100 (as before)\"
\"Viewport.Center = (1.000000 2.000000 ) -> nil : (1.000000 2.000000 )\"
\"UCS.XVector = (1.000000 2.000000 ) -> ERROR : (1.000000 0.000000 0.000000 ) (as before)\"
\"UCS.YVector = \\\"a\\\" -> ERROR : (0.000000 1.000000 0.000000 ) (as before)\"")
    (%more-group-values-give :bricscad-v25 program "\"Text.ScaleFactor = 0.001000 -> nil : 0.001000\" \"Text.ScaleFactor = 101.000000 -> nil : 101.000000\"
\"Text.ScaleFactor = 1000000.000000 -> nil : 1000000.000000\" \"Text.ObliqueAngle = 1.483000 -> nil : 1.483000\"
\"Text.ObliqueAngle = 4.700000 -> ERROR : 0.000000 (as before)\" \"Text.ObliqueAngle = 4.900000 -> nil : -1.383185\"
\"Text.ObliqueAngle = -2.000000 -> ERROR : 0.000000 (as before)\" \"Text.TextGenerationFlag = 4 -> nil : 4\"
\"Text.Color = 258 -> ERROR : 256 (as before)\" \"Layer.Linetype = \\\"ByLayer\\\" -> nil : \\\"ByLayer\\\"\"
\"Layer.Linetype = \\\"continuous\\\" -> nil : \\\"Continuous\\\" (as before)\"
\"Layer.Name = \\\"a*b\\\" -> ERROR : \\\"OV-43\\\" (as before)\" \"Layer.Name = 5 -> nil : \\\"5\\\"\"
\"Layer.Name = \\\"ByBlock\\\" -> nil : \\\"ByBlock\\\"\" \"TextStyle.Width = 0.001000 -> nil : 0.001000\"
\"TextStyle.Width = 1000.000000 -> nil : 1000.000000\" \"TextStyle.ObliqueAngle = 1.400000 -> nil : 1.400000\"
\"TextStyle.ObliqueAngle = 1.490000 -> nil : 0.000000 (as before)\"
\"TextStyle.ObliqueAngle = 4.000000 -> nil : 0.000000 (as before)\" \"TextStyle.ObliqueAngle = 4.800000 -> nil : 4.800000\"
\"TextStyle.ObliqueAngle = -1.484000 -> nil : 0.000000 (as before)\" \"TextStyle.LastHeight = 0.000000 -> nil : 0.000000\"
\"TextStyle.FontFile = \\\"no such\\\" -> nil : \\\"no such\\\"\"
\"TextStyle.Name = \\\"\\\" -> ERROR : \\\"OV-81\\\" (as before)\"
\"TextStyle.Name = nil -> ERROR : \\\"OV-89\\\" (as before)\"
\"TextStyle.Name = \\\"CONTINUOUS\\\" -> nil : \\\"CONTINUOUS\\\"\" \"Attribute.TagString = \\\"ab\\\" -> nil : \\\"ab\\\"\"
\"Attribute.PromptString = \\\"\\\" -> nil : \\\"\\\"\" \"Attribute.PromptString = nil -> ERROR : \\\"prompt\\\" (as before)\"
\"Attribute.TextString = 5 -> nil : \\\"5\\\"\" \"Attribute.Mode = 0 -> nil : 0 (as before)\"
\"Attribute.Mode = 7 -> nil : 7\" \"Attribute.Mode = 256 -> nil : 0 (as before)\"
\"Attribute.Mode = 40000 -> nil : 0 (as before)\" \"Attribute.Mode = 2.600000 -> nil : 3\"
\"Attribute.Invisible = -1 -> nil : :VLAX-TRUE\" \"Attribute.Invisible = T -> nil : :VLAX-TRUE\"
\"Attribute.Constant = -1 -> nil : :VLAX-TRUE\" \"Attribute.Constant = \\\"a\\\" -> ERROR : :VLAX-FALSE (as before)\"
\"Attribute.FieldLength = 0 -> nil : 0 (as before)\" \"Attribute.FieldLength = 7 -> nil : 7\"
\"Attribute.FieldLength = 256 -> nil : 256\" \"Attribute.FieldLength = 40000 -> nil : 40000\"
\"Attribute.FieldLength = \\\"3\\\" -> nil : 3\" \"Attribute.Height = 5 -> nil : 5.000000\"
\"Attribute.Height = 10000000000.00000 -> nil : 10000000000.00000\" \"Attribute.Alignment = 1 -> nil : 1\"
\"Attribute.Alignment = 257 -> ERROR : 0 (as before)\" \"Attribute.Alignment = \\\"3\\\" -> nil : 3\"
\"Attribute.StyleName = \\\"\\\" -> nil : \\\"Standard\\\" (as before)\"
\"Attribute.StyleName = 1.500000 -> nil : \\\"Standard\\\" (as before)\" \"Leader.Type = 7 -> nil : 1\"
\"Leader.Type = 257 -> nil : 1\" \"Leader.ArrowheadType = 1 -> nil : 1\" \"Leader.ArrowheadType = 25 -> nil : 0 (as before)\"
\"Leader.ArrowheadType = 257 -> nil : 0 (as before)\" \"Leader.ArrowheadType = 70000 -> nil : 0 (as before)\"
\"Leader.ArrowheadType = \\\"3\\\" -> nil : 3\" \"Leader.ArrowheadSize = 5 -> nil : 5.000000\"
\"Leader.ArrowheadSize = 100.000000 -> nil : 100.000000\" \"Leader.DimensionLineColor = 0 -> nil : 0 (as before)\"
\"Leader.DimensionLineColor = 7 -> nil : 7\" \"Leader.DimensionLineColor = 256 -> nil : 256\"
\"Leader.DimensionLineColor = \\\"a\\\" -> ERROR : 0 (as before)\" \"Leader.ScaleFactor = 0 -> nil : 1.000000 (as before)\"
\"Leader.ScaleFactor = 0.000000 -> nil : 1.000000 (as before)\" \"Leader.TextGap = 5 -> nil : 5.000000\"
\"Leader.TextGap = -1.500000 -> nil : -1.500000\" \"Leader.TextGap = 10000000000.00000 -> nil : 10000000000.00000\"
\"Spline.FitTolerance = 0 -> nil : 0.000000 (as before)\"
\"Spline.FitTolerance = 10000000000.00000 -> nil : 10000000000.00000\"
\"Spline.Closed = 2 -> ERROR : :VLAX-FALSE (as before)\"
\"Spline.StartTangent = (0.000000 0.000000 0.000000 ) -> nil : (0.000000 0.000000 0.000000 ) (as before)\"
\"Ray.BasePoint = (1.000000 2.000000 ) -> nil : (1.000000 2.000000 0.000000 ) (as before)\"
\"Ray.SecondPoint = (1.000000 2.000000 3.000000 4.000000 ) -> nil : (1.000000 2.000000 1.000000 )\"
\"Ray.DirectionVector = (0.000000 0.000000 0.000000 ) -> nil : (1.000000 0.000000 0.000000 ) (as before)\"
\"Ray.DirectionVector = \\\"a\\\" -> ERROR : (1.000000 0.000000 0.000000 ) (as before)\"
\"Solid.Normal = (1.000000 2.000000 ) -> nil : (0.447214 0.894427 0.000000 )\"
\"Solid.Normal = nil -> ERROR : (0.000000 0.000000 1.000000 ) (as before)\" \"Solid.Thickness = -1 -> nil : -1.000000\"
\"Solid.Thickness = 100.000000 -> nil : 100.000000\" \"3DFace.VisibilityEdge1 = 1 -> nil : :VLAX-TRUE (as before)\"
\"3DFace.VisibilityEdge1 = 1.500000 -> nil : :VLAX-TRUE (as before)\"
\"3DFace.VisibilityEdge1 = T -> nil : :VLAX-TRUE (as before)\" \"3DPoly.Closed = -1 -> nil : :VLAX-TRUE\"
\"3DPoly.Closed = \\\"a\\\" -> ERROR : :VLAX-FALSE (as before)\" \"3DPoly.Closed = T -> nil : :VLAX-TRUE\"
\"3DPoly.Type = 1 -> nil : 1\" \"3DPoly.Type = 257 -> ERROR : 0 (as before)\"
\"3DPoly.Type = \\\"3\\\" -> ERROR : 0 (as before)\" \"Heavy.Closed = 0 -> nil : :VLAX-FALSE (as before)\"
\"Heavy.Closed = 2 -> nil : :VLAX-TRUE\" \"Heavy.Closed = \\\"1\\\" -> nil : :VLAX-TRUE\"
\"Heavy.Type = -1 -> ERROR : 0 (as before)\" \"Heavy.Type = 2 -> nil : 2\" \"Heavy.Type = 255 -> ERROR : 0 (as before)\"
\"Heavy.Type = 1.400000 -> nil : 1\" \"Heavy.Elevation = 0 -> nil : 0.000000 (as before)\"
\"Heavy.Elevation = 0.000000 -> nil : 0.000000 (as before)\" \"Heavy.Elevation = \\\"a\\\" -> ERROR : 0.000000 (as before)\"
\"Heavy.Thickness = 5 -> nil : 5.000000\" \"Heavy.Thickness = -1.500000 -> nil : -1.500000\"
\"Heavy.Thickness = 10000000000.00000 -> nil : 10000000000.00000\" \"Heavy.Thickness = :VLAX-TRUE -> nil : -1.000000\"
\"Heavy.ConstantWidth = -1 -> nil : 0.000000 (as before)\" \"Heavy.ConstantWidth = 100.000000 -> nil : 100.000000\"
\"Heavy.Normal = (1.000000 2.000000 ) -> nil : (0.447214 0.894427 0.000000 )\"
\"Box.Material = 5 -> ERROR : \\\"ByLayer\\\" (as before)\" \"Box.Color = 2 -> nil : 2\" \"Box.Color = 255 -> nil : 255\"
\"Box.Color = 40000 -> ERROR : 256 (as before)\" \"Box.Color = 2.600000 -> nil : 2\"
\"Box.Color = nil -> ERROR : 256 (as before)\" \"Tolerance.TextString = 5 -> nil : \\\"5\\\"\"
\"Tolerance.TextHeight = 100.000000 -> nil : 100.000000\" \"Tolerance.TextColor = 0 -> nil : 0 (as before)\"
\"Tolerance.TextColor = 7 -> nil : 7\" \"Tolerance.TextColor = 256 -> nil : 256\"
\"Tolerance.TextColor = 70000 -> ERROR : 0 (as before)\" \"Tolerance.TextColor = \\\"3\\\" -> nil : 3\"
\"Tolerance.ScaleFactor = 5 -> nil : 5.000000\" \"Tolerance.ScaleFactor = 100.000000 -> nil : 100.000000\"
\"Tolerance.ScaleFactor = nil -> ERROR : 1.000000 (as before)\"
\"Tolerance.DirectionVector = (1.000000 2.000000 ) -> nil : (1.000000 2.000000 0.000000 )\"
\"Tolerance.DirectionVector = nil -> ERROR : (1.000000 0.000000 0.000000 ) (as before)\"
\"Tolerance.InsertionPoint = (1.000000 2.000000 3.000000 4.000000 ) -> nil : (1.000000 2.000000 3.000000 )\"
\"Block.Name = \\\"\\\" -> ERROR : \\\"OV-551\\\" (as before)\" \"Block.Name = 5 -> nil : \\\"5\\\"\"
\"Block.Name = \\\"ByBlock\\\" -> nil : \\\"ByBlock\\\"\"
\"Block.Origin = (1.000000 2.000000 ) -> nil : (1.000000 2.000000 0.000000 )\" \"Block.Units = 2 -> nil : 2\"
\"Block.Units = 2.600000 -> nil : 2\" \"Block.Units = nil -> ERROR : 0 (as before)\"
\"Block.BlockScaling = 1.400000 -> nil : 1\" \"Block.Explodable = 0 -> nil : :VLAX-FALSE\"
\"Block.Explodable = 2 -> nil : :VLAX-TRUE (as before)\" \"Block.Explodable = \\\"1\\\" -> nil : :VLAX-TRUE (as before)\"
\"Block.Comments = \\\"\\\" -> nil : \\\"\\\" (as before)\" \"Block.Comments = nil -> ERROR : \\\"\\\" (as before)\"
\"Linetype.Name = \\\"a|b\\\" -> nil : \\\"a|b\\\"\" \"Linetype.Name = \\\"Standard\\\" -> nil : \\\"Standard\\\"\"
\"Linetype.Description = 5 -> nil : \\\"5\\\"\" \"View.Name = \\\"no such\\\" -> nil : \\\"no such\\\"\"
\"View.Name = \\\"Standard\\\" -> nil : \\\"Standard\\\"\" \"View.Name = \\\"ByLayer\\\" -> nil : \\\"ByLayer\\\"\"
\"View.Height = 5 -> nil : 5.000000\" \"View.Height = 10000000000.00000 -> nil : 10000000000.00000\"
\"View.Width = -1 -> ERROR : 1.000000 (as before)\" \"View.Width = 100.000000 -> nil : 100.000000\"
\"View.Width = nil -> ERROR : 1.000000 (as before)\" \"View.Center = (1.000000 2.000000 ) -> nil : (1.000000 2.000000 )\"
\"View.Center = nil -> ERROR : (0.000000 0.000000 ) (as before)\"
\"View.Direction = (1.000000 2.000000 3.000000 4.000000 ) -> nil : (1.000000 2.000000 3.000000 )\"
\"View.Target = (0.000000 0.000000 0.000000 ) -> nil : (0.000000 0.000000 0.000000 ) (as before)\"
\"Viewport.Height = 0 -> nil : 0.000000\" \"Viewport.Height = 0.000000 -> nil : 0.000000\"
\"Viewport.Height = \\\"a\\\" -> ERROR : 9.000000 (as before)\" \"Viewport.Width = 5 -> nil : 5.000000\"
\"Viewport.Width = 100.000000 -> nil : 100.000000\" \"Viewport.GridOn = 1 -> nil : :VLAX-TRUE\"
\"Viewport.GridOn = 1.500000 -> nil : :VLAX-TRUE\" \"Viewport.GridOn = T -> nil : :VLAX-TRUE\"
\"Viewport.SnapOn = -1 -> nil : :VLAX-TRUE\" \"Viewport.SnapRotationAngle = 7 -> nil : 7.000000\"
\"Viewport.SnapRotationAngle = 100.000000 -> nil : 100.000000\" \"Viewport.ArcSmoothness = -1 -> ERROR : 100 (as before)\"
\"Viewport.ArcSmoothness = 2 -> nil : 2\" \"Viewport.ArcSmoothness = 255 -> nil : 255\"
\"Viewport.ArcSmoothness = 300 -> nil : 300\" \"Viewport.ArcSmoothness = 1.400000 -> nil : 1\"
\"Viewport.Direction = (1.000000 2.000000 ) -> nil : (1.000000 2.000000 0.000000 )\"
\"Viewport.Center = (1.000000 2.000000 3.000000 4.000000 ) -> nil : (1.000000 2.000000 )\"
\"UCS.Origin = (0.000000 0.000000 0.000000 ) -> nil : (0.000000 0.000000 0.000000 ) (as before)\"
\"UCS.Origin = \\\"a\\\" -> ERROR : (0.000000 0.000000 0.000000 ) (as before)\"
\"UCS.XVector = (1.000000 2.000000 3.000000 4.000000 ) -> nil : (0.267261 0.534522 0.801784 )\"
\"UCS.YVector = (1.000000 2.000000 ) -> nil : (0.447214 0.894427 0.000000 )\"")))
