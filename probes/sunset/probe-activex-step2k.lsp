;;;; probe-activex-step2k.lsp -- activex-emulation-2, slice 6: setting the properties of
;;;; entities: the groups that change. (2026-12-23)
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
;; set the property N of a new K to V: what it is then, and the groups that changed
(defun ax-raw (o) (vl-remove-if '(lambda (g) (= (type (cdr g)) 'ENAME)) (entget (vlax-vla-object->ename o) '("*"))))
(defun ax-put (k n v / o a b r)
  (setq o (ax-mk k) a (ax-raw o))
  (setq r (vl-catch-all-apply 'vlax-put-property (list o n v)))
  (setq b (ax-raw o))
  (list n (if (vl-catch-all-error-p r) 'refused r)
        (progn (setq r (vl-catch-all-apply '(lambda () (ax-val (vlax-get-property o n))))) (if (vl-catch-all-error-p r) 'err r))
        (list 'new (vl-remove-if '(lambda (g) (member g a)) b) 'gone (vl-remove-if '(lambda (g) (member g b)) a))))
(setq ax-pt (ax-p 7 8 0))
(vla-add (vla-get-layers ax-doc) "AXL")
(setq ax-ts (vla-add (vla-get-textstyles ax-doc) "AXS"))
(vla-add (vla-get-dimstyles ax-doc) "AXD")
(foreach s
  '(
    "(ax-put 'line \"LinetypeScale\" 2.5)"
    "(ax-put 'line \"LinetypeScale\" 0.0)"
    "(ax-put 'line \"LinetypeScale\" -1.0)"
    "(ax-put 'line \"EntityTransparency\" \"50\")"
    "(ax-put 'line \"EntityTransparency\" \"ByBlock\")"
    "(ax-put 'line \"EntityTransparency\" \"95\")"
    "(ax-put 'line \"Normal\" (ax-p 0 1 1))"
    "(ax-put 'line \"Normal\" (ax-p 0 0 0))"
    "(ax-put 'line \"Thickness\" 2.0)"
    "(ax-put 'line \"Lineweight\" 30)"
    "(ax-put 'line \"Lineweight\" 31)"
    "(ax-put 'line \"Material\" \"Global\")"
    "(ax-put 'line \"Material\" \"Nope\")"
    "(ax-put 'line \"PlotStyleName\" \"ByLayer\")"
    "(ax-put 'line \"PlotStyleName\" \"Nope\")"
    "(ax-put 'line \"Delta\" ax-pt)"
    "(ax-put 'line \"Color\" 0)"
    "(ax-put 'line \"StartPoint\" ax-pt)"
    "(ax-put 'circle \"Normal\" (ax-p 0 0 -1))"
    "(ax-put 'circle \"Normal\" (ax-p 1 0 0))"
    "(ax-put 'circle \"Area\" 10.0)"
    "(ax-put 'circle \"Area\" -1.0)"
    "(ax-put 'circle \"Radius\" -1.0)"
    "(ax-put 'circle \"Radius\" 0.0)"
    "(ax-put 'arc \"StartAngle\" 7.0)"
    "(ax-put 'arc \"StartAngle\" -1.0)"
    "(ax-put 'arc \"Normal\" (ax-p 0 0 -1))"
    "(ax-put 'ellipse \"Center\" ax-pt)"
    "(ax-put 'ellipse \"StartAngle\" 0.5)"
    "(ax-put 'ellipse \"EndAngle\" 2.0)"
    "(ax-put 'ellipse \"StartParameter\" 0.5)"
    "(ax-put 'ellipse \"EndParameter\" 7.0)"
    "(ax-put 'ellipse \"MajorAxis\" (ax-p 0 6 0))"
    "(ax-put 'ellipse \"MajorRadius\" 8.0)"
    "(ax-put 'ellipse \"MajorRadius\" 1.0)"
    "(ax-put 'ellipse \"MinorRadius\" 1.0)"
    "(ax-put 'ellipse \"MinorRadius\" 5.0)"
    "(ax-put 'ellipse \"RadiusRatio\" 0.25)"
    "(ax-put 'ellipse \"RadiusRatio\" 1.5)"
    "(ax-put 'ellipse \"Normal\" (ax-p 0 0 -1))"
    "(ax-put 'ellipse \"Normal\" (ax-p 0 1 0))"
    "(ax-put 'lw \"ConstantWidth\" 0.5)"
    "(ax-put 'lw \"ConstantWidth\" -1.0)"
    "(ax-put 'lw \"Elevation\" 3.0)"
    "(ax-put 'lw \"LinetypeGeneration\" :vlax-true)"
    "(ax-put 'lw \"Normal\" (ax-p 0 0 -1))"
    "(ax-put 'lw \"Coordinates\" (ax-pts '(1. 1. 2. 2. 3. 1. 4. 4.)))"
    "(ax-put 'poly \"ConstantWidth\" 0.5)"
    "(ax-put 'poly \"Elevation\" 3.0)"
    "(ax-put 'poly \"LinetypeGeneration\" :vlax-true)"
    "(ax-put 'poly \"Closed\" :vlax-true)"
    "(ax-put 'poly \"Type\" 2)"
    "(ax-put 'poly \"Type\" 9)"
    "(ax-put 'poly \"Normal\" (ax-p 0 0 -1))"
    "(ax-put 'poly \"Coordinates\" (ax-pts '(1. 1. 0. 2. 2. 0. 3. 1. 0.)))"
    "(ax-put 'poly3 \"Type\" 1)"
    "(ax-put 'poly3 \"Closed\" :vlax-true)"
    "(ax-put 'text \"Backward\" :vlax-true)"
    "(ax-put 'text \"UpsideDown\" :vlax-true)"
    "(ax-put 'text \"TextGenerationFlag\" 6)"
    "(ax-put 'text \"TextGenerationFlag\" 3)"
    "(ax-put 'text \"ObliqueAngle\" 0.3)"
    "(ax-put 'text \"ObliqueAngle\" 2.0)"
    "(ax-put 'text \"ObliqueAngle\" -0.3)"
    "(ax-put 'text \"ScaleFactor\" 0.5)"
    "(ax-put 'text \"ScaleFactor\" 0.0)"
    "(ax-put 'text \"StyleName\" \"AXS\")"
    "(ax-put 'text \"StyleName\" \"NOPE\")"
    "(ax-put 'text \"Normal\" (ax-p 0 0 -1))"
    "(ax-put 'text \"Height\" 0.0)"
    "(ax-put 'text \"Rotation\" 7.0)"
    "(ax-put 'text \"TextAlignmentPoint\" ax-pt)"
    "(ax-put 'text \"Alignment\" 1)"
    "(ax-put 'text \"Thickness\" 2.0)"
    "(ax-put 'mtext \"AttachmentPoint\" 5)"
    "(ax-put 'mtext \"AttachmentPoint\" 10)"
    "(ax-put 'mtext \"BackgroundFill\" :vlax-true)"
    "(ax-put 'mtext \"DrawingDirection\" 1)"
    "(ax-put 'mtext \"DrawingDirection\" 3)"
    "(ax-put 'mtext \"LineSpacingDistance\" 5.0)"
    "(ax-put 'mtext \"LineSpacingFactor\" 2.0)"
    "(ax-put 'mtext \"LineSpacingFactor\" 5.0)"
    "(ax-put 'mtext \"LineSpacingStyle\" 2)"
    "(ax-put 'mtext \"Rotation\" 0.5)"
    "(ax-put 'mtext \"Width\" 20.0)"
    "(ax-put 'mtext \"Width\" -1.0)"
    "(ax-put 'mtext \"Normal\" (ax-p 0 0 -1))"
    "(ax-put 'mtext \"Height\" 1.0)"
    "(ax-put 'point \"Coordinates\" ax-pt)"
    "(ax-put 'point \"Thickness\" 2.0)"
    "(ax-put 'point \"Normal\" (ax-p 0 0 -1))"
    "(ax-put 'insert \"XEffectiveScaleFactor\" 3.0)"
    "(ax-put 'insert \"Name\" \"NOPE\")"
    "(ax-put 'insert \"Normal\" (ax-p 0 0 -1))"
    "(ax-put 'insert \"XScaleFactor\" 0.0)"
    "(ax-put 'insert \"Rotation\" -1.0)"
    "(ax-put 'minsert \"Columns\" 4)"
    "(ax-put 'minsert \"Columns\" 0)"
    "(ax-put 'minsert \"ColumnSpacing\" 6.0)"
    "(ax-put 'minsert \"Rows\" 5)"
    "(ax-put 'minsert \"RowSpacing\" 7.0)"
    "(ax-put 'spline \"StartTangent\" (ax-p 0 1 0))"
    "(ax-put 'spline \"FitTolerance\" 0.5)"
    "(ax-put 'spline \"ControlPoints\" (ax-pts '(0. 0. 0. 1. 1. 0. 4. 5. 0. 7. 1. 0. 8. 1. 0.)))"
    "(ax-put 'spline \"FitPoints\" (ax-pts '(0. 0. 0. 4. 4. 0. 8. 0. 0.)))"
    "(ax-put 'spline \"SplineMethod\" 1)"
    "(ax-put 'spline \"SplineFrame\" 0)"
    "(ax-put 'solid \"Coordinates\" (ax-pts '(0. 0. 0. 3. 0. 0. 0. 3. 0. 3. 3. 0.)))"
    "(ax-put 'solid \"Normal\" (ax-p 0 0 -1))"
    "(ax-put 'solid \"Thickness\" 2.0)"
    "(ax-put 'face \"VisibilityEdge1\" :vlax-false)"
    "(ax-put 'face \"VisibilityEdge4\" :vlax-false)"
    "(ax-put 'face \"Coordinates\" (ax-pts '(0. 0. 0. 3. 0. 0. 3. 3. 0. 0. 3. 0.)))"
    "(ax-put 'ray \"BasePoint\" ax-pt)"
    "(ax-put 'ray \"DirectionVector\" (ax-p 0 5 0))"
    "(ax-put 'ray \"SecondPoint\" ax-pt)"
    "(ax-put 'ray \"DirectionVector\" (ax-p 0 0 0))"
    "(ax-put 'xline \"BasePoint\" ax-pt)"
    "(ax-put 'xline \"SecondPoint\" ax-pt)"
    "(ax-put 'hatch \"PatternAngle\" 0.5)"
    "(ax-put 'hatch \"PatternScale\" 2.0)"
    "(ax-put 'hatch \"PatternScale\" 0.0)"
    "(ax-put 'hatch \"PatternDouble\" :vlax-true)"
    "(ax-put 'hatch \"PatternSpace\" 2.0)"
    "(ax-put 'hatch \"HatchStyle\" 1)"
    "(ax-put 'hatch \"HatchStyle\" 5)"
    "(ax-put 'hatch \"Elevation\" 3.0)"
    "(ax-put 'hatch \"AssociativeHatch\" :vlax-true)"
    "(ax-put 'hatch \"ISOPenWidth\" 50)"
    "(ax-put 'hatch \"Normal\" (ax-p 0 0 -1))"
    "(ax-put 'hatch \"Origin\" (ax-pts '(1. 1.)))"
    "(ax-put 'dim \"TextOverride\" \"x<>\")"
    "(ax-put 'dim \"StyleName\" \"AXD\")"
    "(ax-put 'dim \"StyleName\" \"NOPE\")"
    "(ax-put 'dim \"TextPosition\" ax-pt)"
    "(ax-put 'dim \"TextRotation\" 0.5)"
    "(ax-put 'dim \"Rotation\" 0.5)"
    "(ax-put 'dim \"ArrowheadSize\" 1.0)"
    "(ax-put 'dim \"DimensionLineColor\" 1)"
    "(ax-put 'dim \"DimensionLineColor\" 300)"
    "(ax-put 'dim \"ExtensionLineColor\" 2)"
    "(ax-put 'dim \"TextColor\" 3)"
    "(ax-put 'dim \"TextHeight\" 5.0)"
    "(ax-put 'dim \"TextGap\" 1.0)"
    "(ax-put 'dim \"PrimaryUnitsPrecision\" 4)"
    "(ax-put 'dim \"LinearScaleFactor\" 2.0)"
    "(ax-put 'dim \"ScaleFactor\" 2.0)"
    "(ax-put 'dim \"RoundDistance\" 0.5)"
    "(ax-put 'dim \"DecimalSeparator\" \".\")"
    "(ax-put 'dim \"TextPrefix\" \"a\")"
    "(ax-put 'dim \"TextSuffix\" \"b\")"
    "(ax-put 'dim \"Arrowhead1Type\" 4)"
    "(ax-put 'dim \"VerticalTextPosition\" 0)"
    "(ax-put 'dim \"HorizontalTextPosition\" 1)"
    "(ax-put 'dim \"SuppressTrailingZeros\" :vlax-false)"
    "(ax-put 'dim \"SuppressLeadingZeros\" :vlax-true)"
    "(ax-put 'dim \"ExtensionLineExtend\" 2.0)"
    "(ax-put 'dim \"ExtensionLineOffset\" 1.0)"
    "(ax-put 'dim \"ExtLine1Suppress\" :vlax-true)"
    "(ax-put 'dim \"DimLine1Suppress\" :vlax-true)"
    "(ax-put 'dim \"DimensionLineWeight\" 30)"
    "(ax-put 'dim \"TextStyle\" \"AXS\")"
    "(ax-put 'dim \"TextInside\" :vlax-true)"
    "(ax-put 'dim \"TextInsideAlign\" :vlax-true)"
    "(ax-put 'dim \"TextOutsideAlign\" :vlax-true)"
    "(ax-put 'dim \"TextMovement\" 1)"
    "(ax-put 'dim \"Fit\" 0)"
    "(ax-put 'dim \"ForceLineInside\" :vlax-false)"
    "(ax-put 'dim \"UnitsFormat\" 1)"
    "(ax-put 'dim \"ToleranceDisplay\" 1)"
    "(ax-put 'dim \"AltRoundDistance\" 0.5)"
    "(ax-put 'leader \"Type\" 2)"
    "(ax-put 'leader \"Type\" 9)"
    "(ax-put 'leader \"ArrowheadSize\" 1.0)"
    "(ax-put 'leader \"ArrowheadType\" 4)"
    "(ax-put 'leader \"StyleName\" \"AXD\")"
    "(ax-put 'leader \"ScaleFactor\" 2.0)"
    "(ax-put 'leader \"DimensionLineColor\" 1)"
    "(ax-put 'leader \"Coordinates\" (ax-pts '(0. 0. 0. 3. 3. 0. 6. 3. 0.)))"
    "(ax-put 'leader \"VerticalTextPosition\" 0)"
    "(ax-put 'leader \"TextGap\" 1.0)"
    "(progn (setq ax-c (vla-get-truecolor (setq ax-l (ax-mk 'line)))) (list (vla-get-colorindex ax-c) (vla-get-colormethod ax-c) (vla-get-red ax-c) (vla-get-green ax-c) (vla-get-blue ax-c) (vla-get-entitycolor ax-c) (vla-get-colorname ax-c) (vla-get-bookname ax-c)))"
    "(progn (vla-setrgb ax-c 10 20 30) (list (vla-get-colormethod ax-c) (vla-get-red ax-c) (vla-get-entitycolor ax-c) (vla-get-red (vla-get-truecolor ax-l))))"
    "(progn (vla-put-truecolor ax-l ax-c) (list (vl-remove-if-not '(lambda (g) (member (car g) '(62 420 430))) (entget (vlax-vla-object->ename ax-l))) (vla-get-color ax-l) (vla-get-red (vla-get-truecolor ax-l)) (vla-get-colorindex (vla-get-truecolor ax-l))))"
    "(progn (vla-put-colorindex ax-c 1) (vla-put-truecolor ax-l ax-c) (list (vl-remove-if-not '(lambda (g) (member (car g) '(62 420 430))) (entget (vlax-vla-object->ename ax-l))) (vla-get-color ax-l) (vla-get-colormethod ax-c) (vla-get-entitycolor ax-c) (vla-get-red ax-c)))"
    "(progn (vla-put-color ax-l 3) (setq ax-c (vla-get-truecolor ax-l)) (list (vla-get-colorindex ax-c) (vla-get-colormethod ax-c) (vla-get-red ax-c) (vla-get-green ax-c) (vla-get-entitycolor ax-c)))"
    "(progn (vla-setrgb ax-c 1 2 3) (vla-put-truecolor ax-l ax-c) (vla-put-color ax-l 5) (vl-remove-if-not '(lambda (g) (member (car g) '(62 420))) (entget (vlax-vla-object->ename ax-l))))"
    "(progn (setq ax-y (vla-item (vla-get-layers ax-doc) \"AXL\") ax-c (vla-get-truecolor ax-y)) (vla-setrgb ax-c 1 2 3) (vla-put-truecolor ax-y ax-c) (list (vla-get-color ax-y) (vl-remove-if-not '(lambda (g) (member (car g) '(62 420))) (tblsearch \"LAYER\" \"AXL\"))))"
    "(progn (setq ax-h (vla-get-hyperlinks ax-l)) (list (vla-get-count ax-h)))"
    "(mapcar '(lambda (k) (vla-get-entitytype (ax-mk k))) '(line circle arc ellipse lw poly poly3 text mtext point insert minsert spline solid face ray xline hatch dim leader))"
    "(mapcar '(lambda (k) (vla-get-entityname (ax-mk k))) '(line circle arc ellipse lw poly poly3 text mtext point insert minsert spline solid face ray xline hatch dim leader))"
    "(mapcar '(lambda (d) (list (vla-get-objectname d) (vla-get-entitytype d) (vla-get-measurement d))) (list (vla-adddimaligned ax-ms (ax-p 0 0 0) (ax-p 3 4 0) (ax-p 0 6 0)) (vla-adddimradial ax-ms (ax-p 0 0 0) (ax-p 3 4 0) 2.0) (vla-adddimangular ax-ms (ax-p 0 0 0) (ax-p 40 0 0) (ax-p 0 40 0) (ax-p 30 30 0)) (vla-adddimordinate ax-ms (ax-p 3 4 0) (ax-p 5 10 0) :vlax-true)))")
  (ax-try s))
(princ)
