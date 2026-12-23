;;;; probe-activex-step2l.lsp -- activex-emulation-2, slice 6: the other properties of
;;;; dimensions, leaders and hatches, and the points of entities with another normal. (2026-12-23)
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
(defun ax-gets (o ns)
  (mapcar '(lambda (n / v) (setq v (vl-catch-all-apply '(lambda () (ax-val (vlax-get-property o n)))))
             (list n (cond ((vl-catch-all-error-p v) (if (vlax-property-available-p o n) 'E 'X)) (t v)) (if (vlax-property-available-p o n t) 'W 'R)))
          ns))
(defun ax-dims (k)
  (cond ((= k 'dim) (ax-mk k))
        ((= k 'dimr) (vla-adddimrotated ax-ms (ax-p 0 0 0) (ax-p 30 0 0) (ax-p 0 6 0) 0.5))
        ((= k 'aligned) (vla-adddimaligned ax-ms (ax-p 0 0 0) (ax-p 3 4 0) (ax-p 0 6 0)))
        ((= k 'radial) (vla-adddimradial ax-ms (ax-p 0 0 0) (ax-p 3 4 0) 2.0))
        ((= k 'diametric) (vla-adddimdiametric ax-ms (ax-p -3 -4 0) (ax-p 3 4 0) 2.0))
        ((= k 'angular) (vla-adddimangular ax-ms (ax-p 0 0 0) (ax-p 40 0 0) (ax-p 0 40 0) (ax-p 30 30 0)))
        ((= k 'ordinate) (vla-adddimordinate ax-ms (ax-p 3 4 0) (ax-p 5 10 0) :vlax-true))
        ((= k 'lead0) (vla-addleader ax-ms (ax-pts '(0. 0. 0. 2. 2. 0. 4. 2. 0.)) (ax-mk 'mtext) 0))
        ((= k 'lead1) (vla-addleader ax-ms (ax-pts '(0. 0. 0. 2. 2. 0. 4. 2. 0.)) (ax-mk 'mtext) 1))
        ((= k 'lead3) (vla-addleader ax-ms (ax-pts '(0. 0. 0. 2. 2. 0. 4. 2. 0.)) (ax-mk 'mtext) 3))
        (t (ax-mk k))))
;; several properties of one new K, one after the other: the groups that changed
(defun ax-puts (k l / o a b r)
  (setq o (ax-dims k) a (ax-raw o))
  (foreach p l
    (setq r (cons (if (vl-catch-all-error-p (vl-catch-all-apply 'vlax-put-property (list o (car p) (eval (cadr p))))) 'refused
                    ((lambda (x) (if (vl-catch-all-error-p x) 'err (ax-val x))) (vl-catch-all-apply 'vlax-get-property (list o (car p))))) r)))
  (setq b (ax-raw o))
  (list (reverse r) (list 'new (vl-remove-if '(lambda (g) (member g a)) b) 'gone (vl-remove-if '(lambda (g) (member g b)) a))))
;; the vertices of a polyline
(defun ax-verts (o / e r)
  (setq e (entnext (vlax-vla-object->ename o)))
  (while (= (cdr (assoc 0 (entget e))) "VERTEX")
    (setq r (cons (vl-remove-if-not '(lambda (g) (member (car g) '(10 40 41 70))) (entget e)) r) e (entnext e)))
  (reverse r))
;; the text of the block of a dimension
(defun ax-text (o / e r)
  (setq e (cdr (assoc -2 (tblsearch "BLOCK" (cdr (assoc 2 (entget (vlax-vla-object->ename o))))))))
  (while e (setq r (cons (cond ((= (cdr (assoc 0 (entget e))) "MTEXT") (cdr (assoc 1 (entget e)))) ((= (cdr (assoc 0 (entget e))) "INSERT") (list (cdr (assoc 2 (entget e))) (cdr (assoc 62 (entget e))))) (t (list (cdr (assoc 0 (entget e))) (cdr (assoc 62 (entget e)))))) r) e (entnext e)))
  (reverse r))
(foreach s
  '(
    "(mapcar '(lambda (k) (list k (vlax-get (ax-dims k) 'EntityType))) '(line circle arc ellipse lw poly poly3 text mtext point insert minsert spline solid face ray xline hatch leader dimr aligned radial diametric angular ordinate))"
    "(mapcar '(lambda (k / o) (setq o (ax-mk k)) (vlax-put-property o 'Normal (ax-p 0 0 -1)) (ax-val (vlax-get-property o (if (member k '(circle arc)) 'Center (if (member k '(text insert mtext)) 'InsertionPoint 'Coordinates))))) '(circle arc text insert mtext lw poly point solid))"
    "(mapcar '(lambda (k / o) (setq o (ax-mk k)) (vlax-put-property o 'Normal (ax-p 0 0 -1)) (vlax-put-property o (if (= k 'circle) 'Center 'InsertionPoint) (ax-p 7 8 0)) (cdr (assoc 10 (entget (vlax-vla-object->ename o))))) '(circle text insert))"
    "(progn (setq ax-l (ax-mk 'arc)) (vlax-put-property ax-l 'Normal (ax-p 0 0 -1)) (list (vla-get-startangle ax-l) (ax-val (vla-get-startpoint ax-l))))"
    "(ax-gets (ax-dims 'dim) '(AltSuppressLeadingZeros AltSuppressTrailingZeros AltSuppressZeroFeet AltSuppressZeroInches AltTextPrefix AltTextSuffix AltTolerancePrecision AltToleranceSuppressLeadingZeros AltUnits AltUnitsFormat AltUnitsPrecision AltUnitsScale))"
    "(ax-gets (ax-dims 'dim) '(Arrowhead2Block DimensionLineExtend DimensionLinetype DimLine2Suppress ExtensionLineWeight ExtLine1Linetype ExtLine2Linetype ExtLine2Suppress ExtLine1EndPoint ExtLine1StartPoint ExtLine2EndPoint ExtLine2StartPoint DimLine1StartPoint))"
    "(ax-gets (ax-dims 'dim) '(ExtLineFixedLen ExtLineFixedLenSuppress FractionFormat SuppressZeroFeet SuppressZeroInches TextFill TextFillColor ToleranceHeightScale ToleranceJustification ToleranceLowerLimit ToleranceUpperLimit TolerancePrecision ToleranceSuppressLeadingZeros ToleranceSuppressTrailingZeros))"
    "(ax-gets (ax-dims 'dim) '(AngleFormat TextPrecision CenterType CenterMarkSize LeaderLength ArrowheadBlock ArrowheadType Rotation SubUnitsFactor SubUnitsSuffix ExtLine1Point ExtLine2Point))"
    "(ax-gets (ax-dims 'dimr) '(AngleFormat TextPrecision CenterType CenterMarkSize LeaderLength ArrowheadBlock ArrowheadType Rotation SubUnitsFactor SubUnitsSuffix ExtLine1Point ExtLine2Point))"
    "(ax-gets (ax-dims 'aligned) '(AngleFormat TextPrecision CenterType CenterMarkSize LeaderLength ArrowheadBlock ArrowheadType Rotation SubUnitsFactor SubUnitsSuffix ExtLine1Point ExtLine2Point))"
    "(ax-gets (ax-dims 'radial) '(AngleFormat TextPrecision CenterType CenterMarkSize LeaderLength ArrowheadBlock ArrowheadType Rotation SubUnitsFactor SubUnitsSuffix ExtLine1Point ExtLine2Point))"
    "(ax-gets (ax-dims 'diametric) '(AngleFormat TextPrecision CenterType CenterMarkSize LeaderLength ArrowheadBlock ArrowheadType Rotation SubUnitsFactor SubUnitsSuffix ExtLine1Point ExtLine2Point))"
    "(ax-gets (ax-dims 'angular) '(AngleFormat TextPrecision CenterType CenterMarkSize LeaderLength ArrowheadBlock ArrowheadType Rotation SubUnitsFactor SubUnitsSuffix ExtLine1Point ExtLine2Point))"
    "(ax-gets (ax-dims 'ordinate) '(AngleFormat TextPrecision CenterType CenterMarkSize LeaderLength ArrowheadBlock ArrowheadType Rotation SubUnitsFactor SubUnitsSuffix ExtLine1Point ExtLine2Point))"
    "(ax-gets (ax-dims 'aligned) '(ExtLine1Point ExtLine2Point ArrowheadSize LinearScaleFactor PrimaryUnitsPrecision))"
    "(ax-puts 'dim '((\"AltSuppressLeadingZeros\" :vlax-true)))"
    "(ax-puts 'dim '((\"AltTextPrefix\" \"p\")))"
    "(ax-puts 'dim '((\"AltUnits\" :vlax-true)))"
    "(ax-puts 'dim '((\"AltUnitsFormat\" 4)))"
    "(ax-puts 'dim '((\"AltUnitsPrecision\" 3)))"
    "(ax-puts 'dim '((\"AltUnitsScale\" 2.0)))"
    "(ax-puts 'dim '((\"AltTolerancePrecision\" 3)))"
    "(ax-puts 'dim '((\"AltToleranceSuppressLeadingZeros\" :vlax-true)))"
    "(ax-puts 'dim '((\"DimensionLineExtend\" 1.0)))"
    "(ax-puts 'dim '((\"DimensionLinetype\" \"Continuous\")))"
    "(ax-puts 'dim '((\"DimLine2Suppress\" :vlax-true)))"
    "(ax-puts 'dim '((\"ExtensionLineWeight\" 30)))"
    "(ax-puts 'dim '((\"ExtLine1Linetype\" \"Continuous\")))"
    "(ax-puts 'dim '((\"ExtLine2Suppress\" :vlax-true)))"
    "(ax-puts 'dim '((\"ExtLineFixedLen\" 2.0)))"
    "(ax-puts 'dim '((\"ExtLineFixedLenSuppress\" :vlax-true)))"
    "(ax-puts 'dim '((\"FractionFormat\" 1)))"
    "(ax-puts 'dim '((\"SuppressZeroFeet\" :vlax-false)))"
    "(ax-puts 'dim '((\"SuppressZeroInches\" :vlax-true)))"
    "(ax-puts 'dim '((\"TextFill\" :vlax-true)))"
    "(ax-puts 'dim '((\"TextFillColor\" 3)))"
    "(ax-puts 'dim '((\"ToleranceHeightScale\" 0.5)))"
    "(ax-puts 'dim '((\"ToleranceJustification\" 2)))"
    "(ax-puts 'dim '((\"ToleranceLowerLimit\" 0.1)))"
    "(ax-puts 'dim '((\"ToleranceUpperLimit\" 0.2)))"
    "(ax-puts 'dim '((\"TolerancePrecision\" 3)))"
    "(ax-puts 'dim '((\"ToleranceSuppressLeadingZeros\" :vlax-true)))"
    "(ax-puts 'dim '((\"ToleranceDisplay\" 2)))"
    "(ax-puts 'dim '((\"ToleranceDisplay\" 3)))"
    "(ax-puts 'dim '((\"ToleranceDisplay\" 4)))"
    "(ax-puts 'dim '((\"ToleranceDisplay\" 0)))"
    "(ax-puts 'dim '((\"ToleranceDisplay\" 7)))"
    "(ax-puts 'dim '((\"Normal\" (ax-p 0 0 -1))))"
    "(ax-puts 'dim '((\"TextGap\" -1.0)))"
    "(ax-puts 'dim '((\"TextHeight\" -1.0)))"
    "(ax-puts 'dim '((\"ArrowheadSize\" -1.0)))"
    "(ax-puts 'dim '((\"ScaleFactor\" 0.0)))"
    "(ax-puts 'dim '((\"LinearScaleFactor\" 0.0)))"
    "(ax-puts 'dim '((\"PrimaryUnitsPrecision\" 9)))"
    "(ax-puts 'dim '((\"UnitsFormat\" 9)))"
    "(ax-puts 'dim '((\"VerticalTextPosition\" 7)))"
    "(ax-puts 'dim '((\"HorizontalTextPosition\" 2)))"
    "(ax-puts 'dim '((\"HorizontalTextPosition\" 3)))"
    "(ax-puts 'dim '((\"Fit\" 9)))"
    "(ax-puts 'dim '((\"TextMovement\" 5)))"
    "(ax-puts 'dim '((\"DimensionLineWeight\" 31)))"
    "(ax-puts 'dim '((\"TextStyle\" \"NOPE\")))"
    "(ax-puts 'dim '((\"DecimalSeparator\" \"ab\")))"
    "(ax-puts 'dim '((\"Arrowhead1Block\" \"NOPE\")))"
    "(ax-puts 'dim '((\"Arrowhead1Block\" \"AXB\")))"
    "(ax-puts 'dim '((\"Arrowhead1Block\" \"_DOT\")))"
    "(ax-puts 'dim '((\"Arrowhead2Type\" 4)))"
    "(ax-puts 'dim '((\"Arrowhead1Type\" 0)))"
    "(ax-puts 'dim '((\"Arrowhead1Type\" 25)))"
    "(ax-puts 'dim '((\"ExtensionLineOffset\" -1.0)))"
    "(ax-puts 'dim '((\"RoundDistance\" -1.0)))"
    "(ax-puts 'dim '((\"ArrowheadSize\" 1.0) (\"TextHeight\" 3.0) (\"ArrowheadSize\" 2.0)))"
    "(ax-puts 'dim '((\"ArrowheadSize\" 1.0) (\"ArrowheadSize\" 2.5)))"
    "(ax-puts 'dim '((\"TextPrefix\" \"a\") (\"TextSuffix\" \"b\")))"
    "(ax-puts 'dim '((\"TextSuffix\" \"b\") (\"TextPrefix\" \"a\") (\"TextPrefix\" \"\")))"
    "(ax-puts 'dim '((\"SuppressLeadingZeros\" :vlax-true) (\"SuppressTrailingZeros\" :vlax-false)))"
    "(ax-puts 'dim '((\"ToleranceUpperLimit\" 0.2) (\"ToleranceLowerLimit\" 0.1) (\"ToleranceDisplay\" 1)))"
    "(ax-puts 'dim '((\"ArrowheadSize\" 1.0) (\"StyleName\" \"AXD\")))"
    "(ax-puts 'dim '((\"Arrowhead1Type\" 4) (\"Arrowhead2Type\" 4)))"
    "(ax-puts 'dimr '((\"Rotation\" 0.25)))"
    "(ax-puts 'dimr '((\"TextRotation\" 0.5) (\"TextRotation\" 0.0)))"
    "(ax-puts 'aligned '((\"ExtLine2Point\" (ax-p 6 8 0))))"
    "(ax-puts 'aligned '((\"LinearScaleFactor\" 2.0)))"
    "(ax-puts 'radial '((\"CenterMarkSize\" 1.0)))"
    "(ax-puts 'radial '((\"CenterType\" 1)))"
    "(ax-puts 'radial '((\"CenterType\" 2)))"
    "(ax-puts 'radial '((\"ArrowheadType\" 4)))"
    "(ax-puts 'radial '((\"LeaderLength\" 8.0)))"
    "(ax-puts 'radial '((\"TextOverride\" \"x\")))"
    "(ax-puts 'radial '((\"LinearScaleFactor\" 2.0)))"
    "(ax-puts 'angular '((\"AngleFormat\" 1)))"
    "(ax-puts 'angular '((\"TextPrecision\" 2)))"
    "(mapcar '(lambda (l / o) (setq o (ax-dims 'dim)) (foreach p l (vlax-put-property o (car p) (cadr p))) (ax-text o)) '(() ((\"TextPrefix\" \"a\")) ((\"TextOverride\" \"x<>y\")) ((\"DimensionLineColor\" 1) (\"ExtensionLineColor\" 2) (\"TextColor\" 3)) ((\"Arrowhead1Type\" 4)) ((\"ExtLine1Suppress\" :vlax-true)) ((\"DimLine1Suppress\" :vlax-true)) ((\"PrimaryUnitsPrecision\" 4) (\"SuppressTrailingZeros\" :vlax-false)) ((\"RoundDistance\" 7.0)) ((\"ToleranceUpperLimit\" 0.2) (\"ToleranceDisplay\" 2)) ((\"UnitsFormat\" 1))))"
    "(ax-gets (ax-dims 'lead0) '(Type DimensionLineWeight ArrowheadBlock TextGap))"
    "(ax-gets (ax-dims 'lead1) '(Type DimensionLineWeight ArrowheadBlock TextGap))"
    "(ax-gets (ax-dims 'leader) '(Type DimensionLineWeight ArrowheadBlock TextGap))"
    "(ax-gets (ax-dims 'lead3) '(Type DimensionLineWeight ArrowheadBlock TextGap))"
    "(ax-puts 'lead0 '((\"Type\" 2)))"
    "(ax-puts 'lead0 '((\"Type\" 3)))"
    "(ax-puts 'lead1 '((\"Type\" 0)))"
    "(ax-puts 'leader '((\"Type\" 0)))"
    "(ax-puts 'leader '((\"Type\" 1)))"
    "(ax-puts 'leader '((\"Type\" 3)))"
    "(ax-puts 'leader '((\"Annotation\" (ax-mk (quote text)))))"
    "(ax-puts 'leader '((\"ArrowheadBlock\" \"AXB\")))"
    "(ax-puts 'leader '((\"DimensionLineWeight\" 30)))"
    "(ax-puts 'leader '((\"Coordinates\" (ax-pts (quote (0. 0. 0.))))))"
    "(ax-puts 'mtext '((\"BackgroundFill\" :vlax-true) (\"BackgroundFill\" :vlax-false)))"
    "(ax-puts 'mtext '((\"LineSpacingDistance\" 50.0)))"
    "(ax-puts 'mtext '((\"DrawingDirection\" 2)))"
    "(ax-puts 'mtext '((\"LineSpacingStyle\" 5)))"
    "(ax-puts 'mtext '((\"Rotation\" 7.0)))"
    "(ax-puts 'mtext '((\"Rotation\" 0.5) (\"Rotation\" 0.0)))"
    "(ax-puts 'mtext '((\"AttachmentPoint\" 9)))"
    "(ax-puts 'mtext '((\"StyleName\" \"NOPE\")))"
    "(ax-puts 'mtext '((\"Height\" 0.0)))"
    "(progn (setq ax-l (ax-mk 'hatch) ax-c (vla-get-backgroundcolor ax-l)) (list (vla-get-colorindex ax-c) (vla-get-colormethod ax-c) (vla-get-entitycolor ax-c)))"
    "(progn (vla-setrgb ax-c 1 2 3) (vla-put-backgroundcolor ax-l ax-c) (list (assoc -3 (entget (vlax-vla-object->ename ax-l) '(\"*\"))) (vla-get-red (vla-get-backgroundcolor ax-l))))"
    "(progn (vla-put-colorindex ax-c 3) (vla-put-backgroundcolor ax-l ax-c) (list (assoc -3 (entget (vlax-vla-object->ename ax-l) '(\"*\"))) (vla-get-colorindex (vla-get-backgroundcolor ax-l))))"
    "(progn (setq ax-l (ax-mk 'hatch)) (vla-put-patternscale ax-l 2.0) (list (vlax-get ax-l 'ISOPenWidth) (vlax-get ax-l 'PatternSpace)))"
    "(ax-puts 'hatch '((\"PatternScale\" 2.0) (\"PatternAngle\" 0.5)))"
    "(ax-puts 'hatch '((\"PatternAngle\" 7.0)))"
    "(ax-puts 'hatch '((\"HatchObjectType\" 1)))"
    "(ax-puts 'hatch '((\"GradientAngle\" 0.5)))"
    "(ax-puts 'hatch '((\"GradientCentered\" :vlax-false)))"
    "(ax-puts 'hatch '((\"ISOPenWidth\" 51)))"
    "(progn (setq ax-l (vla-addhatch ax-ms 0 \"SOLID\" :vlax-false)) (list (vl-catch-all-error-p (vl-catch-all-apply 'vlax-put-property (list ax-l 'PatternScale 2.0))) (vlax-get ax-l 'PatternName) (vlax-get ax-l 'PatternScale) (vl-catch-all-error-p (vl-catch-all-apply 'vlax-get (list ax-l 'Area)))))"
    "(progn (setq ax-l (ax-mk 'poly)) (vlax-put-property ax-l \"ConstantWidth\" 0.5) (list (cdr (assoc 70 (entget (vlax-vla-object->ename ax-l)))) (length (ax-verts ax-l)) (ax-verts ax-l)))"
    "(progn (setq ax-l (ax-mk 'poly)) (vlax-put-property ax-l \"Elevation\" 3.0) (list (cdr (assoc 70 (entget (vlax-vla-object->ename ax-l)))) (length (ax-verts ax-l)) (ax-verts ax-l)))"
    "(progn (setq ax-l (ax-mk 'poly)) (vlax-put-property ax-l \"Type\" 1) (list (cdr (assoc 70 (entget (vlax-vla-object->ename ax-l)))) (length (ax-verts ax-l)) (ax-verts ax-l)))"
    "(progn (setq ax-l (ax-mk 'poly)) (vlax-put-property ax-l \"Type\" 2) (list (cdr (assoc 70 (entget (vlax-vla-object->ename ax-l)))) (length (ax-verts ax-l)) (ax-verts ax-l)))"
    "(progn (setq ax-l (ax-mk 'poly)) (vlax-put-property ax-l \"Type\" 3) (list (cdr (assoc 70 (entget (vlax-vla-object->ename ax-l)))) (length (ax-verts ax-l)) (ax-verts ax-l)))"
    "(progn (setq ax-l (ax-mk 'poly)) (vlax-put-property ax-l \"Coordinates\" (ax-pts '(1. 1. 0. 2. 2. 0. 3. 1. 0. 4. 4. 0.))) (list (cdr (assoc 70 (entget (vlax-vla-object->ename ax-l)))) (length (ax-verts ax-l)) (ax-verts ax-l)))"
    "(progn (setq ax-l (ax-mk 'poly3)) (vlax-put-property ax-l 'Type 2) (list (cdr (assoc 70 (entget (vlax-vla-object->ename ax-l)))) (length (ax-verts ax-l)) (ax-val (vla-get-coordinates ax-l))))"
    "(progn (setq ax-l (ax-mk 'poly3)) (vlax-put-property ax-l 'Coordinates (ax-pts '(1. 1. 0. 2. 2. 5. 3. 1. 0.))) (ax-val (vla-get-coordinates ax-l)))"
    "(progn (setq ax-l (ax-mk 'lw)) (vla-setwidth ax-l 0 0.5 1.0) (vlax-get ax-l 'ConstantWidth))"
    "(ax-puts 'spline '((\"Knots\" (ax-pts '(0. 0. 0. 0. 4. 10. 10. 10. 10.)))))"
    "(ax-puts 'spline '((\"EndTangent\" (ax-p 0 -1 0))))"
    "(ax-puts 'spline '((\"KnotParameterization\" 1)))"
    "(ax-puts 'spline '((\"KnotParameterization\" 2)))"
    "(ax-puts 'spline '((\"StartTangent\" (ax-p 0 0 0))))"
    "(ax-puts 'spline '((\"ControlPoints\" (ax-pts '(0. 0. 0. 1. 1. 0. 4. 5. 0.)))))"
    "(ax-puts 'spline '((\"FitPoints\" (ax-pts '(0. 0. 0. 4. 4. 0. 8. 0. 0. 12. 4. 0.)))))"
    "(progn (setq ax-l (ax-mk 'line) ax-h (vla-get-hyperlinks ax-l) ax-y (vla-add ax-h \"http://example.org/\" \"desc\" \"loc\")) (list (vla-get-count ax-h) (vla-get-url ax-y) (vla-get-urldescription ax-y) (vla-get-urlnamedlocation ax-y) (assoc -3 (entget (vlax-vla-object->ename ax-l) '(\"*\")))))"
    "(progn (vla-put-url ax-y \"http://example.org/b\") (list (vla-get-url (vla-item ax-h 0)) (assoc -3 (entget (vlax-vla-object->ename ax-l) '(\"*\")))))"
    "(progn (vla-add ax-h \"http://example.org/c\") (list (vla-get-count ax-h) (assoc -3 (entget (vlax-vla-object->ename ax-l) '(\"*\")))))"
    "(progn (vla-delete ax-y) (list (vla-get-count ax-h) (assoc -3 (entget (vlax-vla-object->ename ax-l) '(\"*\")))))"
    "(ax-puts 'line '((\"Material\" \"ByBlock\")))"
    "(ax-puts 'line '((\"Material\" \"Global\") (\"Material\" \"ByLayer\")))"
    "(ax-puts 'line '((\"Lineweight\" 31)))"
    "(ax-puts 'line '((\"EntityTransparency\" \"0\")))"
    "(ax-puts 'line '((\"EntityTransparency\" \"90\")))"
    "(ax-puts 'line '((\"EntityTransparency\" \"abc\")))"
    "(ax-puts 'line '((\"EntityTransparency\" \"50\") (\"EntityTransparency\" \"ByLayer\")))"
    "(progn (setq ax-l (ax-mk 'ellipse)) (vlax-put-property ax-l 'StartAngle 0.5) (vlax-put-property ax-l 'EndAngle 2.0) (list (vlax-get ax-l 'Area) (vlax-get ax-l 'StartParameter)))"
    "(ax-puts 'ellipse '((\"MajorAxis\" (ax-p 0 0 5))))"
    "(ax-puts 'ellipse '((\"MajorAxis\" (ax-p 0 0 0))))")
  (ax-try s))
(princ)
