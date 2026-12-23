;;;; probe-activex-step2j.lsp -- activex-emulation-2, slice 6: the properties of each kind of
;;;; entity: value, and whether it can be set. (2026-12-23)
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
;; an entity: its groups that say something of its geometry; and those of its vertices
(defun ax-dump (e)
  (vl-remove-if '(lambda (g) (or (= (type (cdr g)) 'ENAME) (member (car g) '(5 100 102 8 67 410 91 3 7)))) (entget e)))
(defun ax-ent (o / e r)
  (setq e (vlax-vla-object->ename o) r (list (ax-dump e)))
  (if (= (cdr (assoc 0 (entget e))) "POLYLINE")
    (progn (setq e (entnext e))
      (while (= (cdr (assoc 0 (entget e))) "VERTEX")
        (setq r (cons (vl-remove-if-not '(lambda (g) (member (car g) '(10 42 70))) (ax-dump e)) r) e (entnext e)))))
  (reverse r))
(defun ax-pts (l) (vlax-make-variant (vlax-safearray-fill (vlax-make-safearray vlax-vbdouble (cons 0 (1- (length l)))) l)))
(defun ax-objs (l) (vlax-make-variant (vlax-safearray-fill (vlax-make-safearray vlax-vbobject (cons 0 (1- (length l)))) l)))
(setvar "OSMODE" 0)
(setq ax-b (vla-add (vla-get-blocks ax-doc) (vlax-3d-point 0 0 0) "AXB"))
(vla-addline ax-b (vlax-3d-point 0 0 0) (vlax-3d-point 1 0 0))
(vla-addcircle ax-b (vlax-3d-point 1 0 0) 0.5)
(defun ax-p (x y z) (vlax-3d-point x y z))
;; a new entity of the kind K
(defun ax-mk (k / h)
  (cond ((= k 'line) (vla-addline ax-ms (ax-p 1 1 0) (ax-p 4 1 0)))
        ((= k 'circle) (vla-addcircle ax-ms (ax-p 1 2 0) 2.0))
        ((= k 'arc) (vla-addarc ax-ms (ax-p 1 2 0) 2.0 0.5 1.5))
        ((= k 'ellipse) (vla-addellipse ax-ms (ax-p 1 2 0) (ax-p 4 0 0) 0.5))
        ((= k 'lw) (setq h (vla-addlightweightpolyline ax-ms (ax-pts '(0. 0. 4. 0. 4. 3.)))) (vla-setbulge h 0 0.5) h)
        ((= k 'lwc) (setq h (vla-addlightweightpolyline ax-ms (ax-pts '(0. 0. 4. 0. 4. 3. 0. 3.)))) (vla-put-closed h :vlax-true) h)
        ((= k 'poly) (vla-addpolyline ax-ms (ax-pts '(0. 0. 0. 4. 0. 0. 4. 3. 0.))))
        ((= k 'poly3) (vla-add3dpoly ax-ms (ax-pts '(0. 0. 0. 4. 0. 1. 4. 3. 2.))))
        ((= k 'text) (vla-addtext ax-ms "abc" (ax-p 1 2 0) 2.0))
        ((= k 'mtext) (vla-addmtext ax-ms (ax-p 1 2 0) 10.0 "abc"))
        ((= k 'point) (vla-addpoint ax-ms (ax-p 1 2 3)))
        ((= k 'insert) (vla-insertblock ax-ms (ax-p 1 2 0) "AXB" 1.0 2.0 1.0 0.5))
        ((= k 'minsert) (vla-addminsertblock ax-ms (ax-p 1 2 0) "AXB" 1.0 1.0 1.0 0.0 2 3 4.0 5.0))
        ((= k 'spline) (vla-addspline ax-ms (ax-pts '(0. 0. 0. 4. 3. 0. 8. 0. 0.)) (ax-p 1 1 0) (ax-p 1 -1 0)))
        ((= k 'solid) (vla-addsolid ax-ms (ax-p 0 0 0) (ax-p 2 0 0) (ax-p 0 1 0) (ax-p 2 1 0)))
        ((= k 'face) (vla-add3dface ax-ms (ax-p 0 0 0) (ax-p 2 0 0) (ax-p 2 1 1) (ax-p 0 1 1)))
        ((= k 'ray) (vla-addray ax-ms (ax-p 1 1 0) (ax-p 4 5 0)))
        ((= k 'xline) (vla-addxline ax-ms (ax-p 1 1 0) (ax-p 4 5 0)))
        ((= k 'hatch) (setq h (vla-addhatch ax-ms achatchpatterntypepredefined "ANSI31" :vlax-false)) (vla-appendouterloop h (ax-objs (list (ax-mk 'circle)))) (vla-evaluate h) h)
        ((= k 'dim) (vla-adddimrotated ax-ms (ax-p 0 0 0) (ax-p 30 0 0) (ax-p 0 6 0) 0.0))
        ((= k 'leader) (vla-addleader ax-ms (ax-pts '(0. 0. 0. 2. 2. 0. 4. 2. 0.)) (ax-mk 'mtext) aclinewitharrow))))
;; what the method (the body F of a function of O) gives for a new K: the value, the
;; entity after it, and the entities of the value
(defun ax-op (k f / o r l)
  (setq o (ax-mk k) r (eval (list (list 'lambda '(o) f) 'o)))
  (setq l (cond ((= (type r) 'VLA-OBJECT) (list r))
                ((and (= (type r) 'VARIANT) (= (type (vlax-variant-value r)) 'SAFEARRAY) (= (vlax-safearray-type (vlax-variant-value r)) 9))
                 (vlax-safearray->list (vlax-variant-value r)))))
  (append (list (if l (list 'objects (type r) (if (= (type r) 'VARIANT) (vlax-variant-type r)) (length l)) (ax-val r))
                (if (vlax-erased-p o) 'erased (ax-ent o)))
          (mapcar 'ax-ent l)))
;; the values of the properties NS of O, asked one by one; X where the object has none
(defun ax-gets (o ns)
  (mapcar '(lambda (n / v) (setq v (vl-catch-all-apply '(lambda () (ax-val (vlax-get-property o n)))))
             (list n (cond ((vl-catch-all-error-p v) (if (vlax-property-available-p o n) 'E 'X)) (t v)) (if (vlax-property-available-p o n t) 'W 'R)))
          ns))
(foreach s
  '(
    "(ax-gets (ax-mk 'line) '(TrueColor Color EntityTransparency Hyperlinks Layer Linetype LinetypeScale Lineweight Material PlotStyleName Visible EntityName EntityType ObjectName HasExtensionDictionary))"
    "(ax-gets (ax-mk 'line) '(Angle Delta EndPoint Length Normal StartPoint Thickness))"
    "(ax-gets (ax-mk 'circle) '(Area Center Circumference Diameter Normal Radius Thickness))"
    "(ax-gets (ax-mk 'arc) '(ArcLength Area Center EndAngle EndPoint Normal Radius StartAngle StartPoint Thickness TotalAngle))"
    "(ax-gets (ax-mk 'ellipse) '(Area Center EndAngle EndParameter EndPoint MajorAxis MajorRadius MinorAxis MinorRadius Normal RadiusRatio StartAngle))"
    "(ax-gets (ax-mk 'ellipse) '(StartParameter StartPoint))"
    "(ax-gets (ax-mk 'lw) '(Area Closed ConstantWidth Coordinates Elevation Length LinetypeGeneration Normal Thickness))"
    "(ax-gets (ax-mk 'poly) '(Area Closed ConstantWidth Coordinates Elevation Length LinetypeGeneration Normal Thickness Type))"
    "(ax-gets (ax-mk 'poly3) '(Closed Coordinates Length Type))"
    "(ax-gets (ax-mk 'text) '(Alignment Backward Height InsertionPoint Normal ObliqueAngle Rotation ScaleFactor StyleName TextAlignmentPoint TextGenerationFlag TextString))"
    "(ax-gets (ax-mk 'text) '(Thickness UpsideDown))"
    "(ax-gets (ax-mk 'mtext) '(AttachmentPoint BackgroundFill DrawingDirection Height InsertionPoint LineSpacingDistance LineSpacingFactor LineSpacingStyle Normal Rotation StyleName TextString))"
    "(ax-gets (ax-mk 'mtext) '(Width))"
    "(ax-gets (ax-mk 'point) '(Coordinates Normal Thickness))"
    "(ax-gets (ax-mk 'insert) '(EffectiveName HasAttributes InsUnits InsUnitsFactor InsertionPoint IsDynamicBlock Name Normal Rotation XEffectiveScaleFactor XScaleFactor YScaleFactor))"
    "(ax-gets (ax-mk 'insert) '(ZScaleFactor YEffectiveScaleFactor ZEffectiveScaleFactor))"
    "(ax-gets (ax-mk 'minsert) '(Columns ColumnSpacing Rows RowSpacing Name))"
    "(ax-gets (ax-mk 'spline) '(Area Closed ControlPoints Degree EndTangent FitPoints FitTolerance IsPeriodic IsPlanar IsRational Knots NumberOfControlPoints))"
    "(ax-gets (ax-mk 'spline) '(NumberOfFitPoints StartTangent Weights KnotParameterization SplineFrame SplineMethod Closed Degree))"
    "(ax-gets (ax-mk 'solid) '(Coordinates Normal Thickness))"
    "(ax-gets (ax-mk 'face) '(Coordinates VisibilityEdge1 VisibilityEdge2 VisibilityEdge3 VisibilityEdge4))"
    "(ax-gets (ax-mk 'ray) '(BasePoint DirectionVector SecondPoint))"
    "(ax-gets (ax-mk 'xline) '(BasePoint DirectionVector SecondPoint))"
    "(ax-gets (ax-mk 'hatch) '(Area AssociativeHatch BackgroundColor Elevation GradientAngle GradientCentered GradientColor1 GradientColor2 GradientName HatchObjectType HatchStyle ISOPenWidth))"
    "(ax-gets (ax-mk 'hatch) '(Normal NumberOfLoops Origin PatternAngle PatternDouble PatternName PatternScale PatternSpace PatternType))"
    "(ax-gets (ax-mk 'dim) '(AltRoundDistance Arrowhead1Block Arrowhead1Type Arrowhead2Type ArrowheadSize DecimalSeparator DimensionLineColor DimensionLineWeight DimLine1Suppress ExtensionLineColor ExtensionLineExtend ExtensionLineOffset))"
    "(ax-gets (ax-mk 'dim) '(ExtLine1Suppress Fit ForceLineInside HorizontalTextPosition LinearScaleFactor Measurement Normal PrimaryUnitsPrecision Rotation RoundDistance ScaleFactor StyleName))"
    "(ax-gets (ax-mk 'dim) '(SuppressLeadingZeros SuppressTrailingZeros TextColor TextGap TextHeight TextInside TextInsideAlign TextMovement TextOutsideAlign TextOverride TextPosition TextPrefix))"
    "(ax-gets (ax-mk 'dim) '(TextRotation TextStyle TextSuffix ToleranceDisplay UnitsFormat VerticalTextPosition))"
    "(ax-gets (ax-mk 'leader) '(Annotation ArrowheadBlock ArrowheadSize ArrowheadType Coordinates DimensionLineColor Normal ScaleFactor StyleName Type VerticalTextPosition TextGap))")
  (ax-try s))
(princ)
