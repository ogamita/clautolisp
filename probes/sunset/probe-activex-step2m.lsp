;;;; probe-activex-step2m.lsp -- activex-emulation-2, slice 7: vertices of polylines, Coordinate,
;;;; CopyObjects, loops of hatches, meshes, tolerances, materials, layouts. (2026-12-23)
;; GetLoopAt is not here: AutoCAD 2022 stopped at (vla-getloopat hatch 0 'a). Do not run it there.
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
(foreach s (list
    "(progn (setq o (ax-mk 'lw)) (vla-setwidth o 1 0.5 1.0) (vla-getwidth o 1 'a 'b) (list a b (vla-getbulge o 0) (ax-ent o)))"
    "(progn (setq o (ax-mk 'lw)) (vla-getwidth o 9 'a 'b))"
    "(progn (setq o (ax-mk 'lw)) (vla-setwidth o 9 0.5 1.0))"
    "(progn (setq o (ax-mk 'lw)) (vla-setwidth o 0 -0.5 1.0) (ax-ent o))"
    "(progn (setq o (ax-mk 'poly)) (vla-setwidth o 1 0.5 1.0) (vla-getwidth o 1 'a 'b) (vla-setbulge o 0 0.5) (list a b (vla-getbulge o 0) (ax-verts o)))"
    "(progn (setq o (ax-mk 'poly)) (vla-setbulge o 7 0.5))"
    "(progn (setq o (ax-mk 'poly3)) (vla-setbulge o 0 0.5))"
    "(progn (setq o (ax-mk 'lw)) (vla-addvertex o 1 (vlax-make-variant (vlax-safearray-fill (vlax-make-safearray vlax-vbdouble '(0 . 1)) '(2. -1.)))) (ax-ent o))"
    "(progn (setq o (ax-mk 'lw)) (vla-addvertex o 3 (ax-pts '(9. 9.))) (ax-val (vla-get-coordinates o)))"
    "(progn (setq o (ax-mk 'lw)) (vla-addvertex o 4 (ax-pts '(9. 9.))) (ax-val (vla-get-coordinates o)))"
    "(progn (setq o (ax-mk 'lw)) (vla-addvertex o 0 (ax-pts '(9. 9.))) (ax-ent o))"
    "(progn (setq o (ax-mk 'lw)) (vla-put-constantwidth o 0.5) (vla-addvertex o 1 (ax-pts '(9. 9.))) (ax-ent o))"
    "(progn (setq o (ax-mk 'lw)) (vla-addvertex o 1 (ax-p 9 9 0)) (ax-val (vla-get-coordinates o)))"
    "(progn (setq o (ax-mk 'poly)) (vla-appendvertex o (ax-p 9 9 5)) (list (ax-val (vla-get-coordinates o)) (ax-verts o)))"
    "(progn (setq o (ax-mk 'poly3)) (vla-appendvertex o (ax-p 9 9 5)) (ax-val (vla-get-coordinates o)))"
    "(progn (setq o (ax-mk 'poly)) (vla-addvertex o 1 (ax-p 9 9 5)))"
    "(progn (setq o (ax-mk 'lw)) (ax-val (vla-get-coordinate o 1)))"
    "(progn (setq o (ax-mk 'lw)) (vla-put-coordinate o 1 (ax-pts '(7. 8.))) (ax-val (vla-get-coordinates o)))"
    "(progn (setq o (ax-mk 'lw)) (vla-get-coordinate o 9))"
    "(progn (setq o (ax-mk 'poly)) (vla-put-coordinate o 1 (ax-p 7 8 9)) (list (ax-val (vla-get-coordinate o 1)) (ax-val (vla-get-coordinates o))))"
    "(progn (setq o (ax-mk 'poly3)) (vla-put-coordinate o 1 (ax-p 7 8 9)) (ax-val (vla-get-coordinate o 1)))"
    "(mapcar '(lambda (k) (setq r (vl-catch-all-apply '(lambda () (ax-val (vla-get-coordinate (ax-mk k) 0))))) (if (vl-catch-all-error-p r) 'err r)) '(line point solid face leader spline))"
    "(progn (setq o (ax-mk 'solid)) (vla-put-coordinate o 2 (ax-p 5 5 0)) (ax-val (vla-get-coordinates o)))"
    "(progn (setq o (ax-mk 'leader)) (vla-put-coordinate o 1 (ax-p 3 3 0)) (ax-val (vla-get-coordinates o)))"
    "(progn (setq o (ax-mk 'face)) (vla-getinvisibleedge o 1))"
    "(progn (setq o (ax-mk 'face)) (vla-setinvisibleedge o 1 :vlax-true) (list (vla-getinvisibleedge o 1) (vla-getinvisibleedge o 0) (cdr (assoc 70 (entget (vlax-vla-object->ename o))))))"
    "(progn (setq o (ax-mk 'spline)) (list (vla-getcontrolpoint o 1) (vla-getfitpoint o 1) (vl-catch-all-error-p (vl-catch-all-apply 'vla-getweight (list o 1)))))"
    "(progn (setq o (ax-mk 'spline)) (vla-setcontrolpoint o 1 (ax-p 2 5 0)) (ax-ent o))"
    "(progn (setq o (ax-mk 'spline)) (vla-setfitpoint o 1 (ax-p 4 5 0)) (ax-ent o))"
    "(progn (setq o (ax-mk 'spline)) (vla-addfitpoint o 1 (ax-p 2 2 0)) (ax-ent o))"
    "(progn (setq o (ax-mk 'spline)) (vla-deletefitpoint o 1) (ax-ent o))"
    "(progn (setq o (ax-mk 'spline)) (vla-setweight o 1 2.0) (list (vla-getweight o 1) (vla-getweight o 0) (ax-ent o)))"
    "(progn (setq o (ax-mk 'spline)) (vla-reverse o) (ax-ent o))"
    "(progn (setq o (ax-mk 'spline)) (vla-elevateorder o 4) (vla-get-degree o))"
    "(progn (setq o (ax-mk 'spline)) (vla-purgefitdata o) (list (vla-get-numberoffitpoints o) (ax-ent o)))"
    "(progn (setq o (ax-mk 'hatch)) (vla-setpattern o achatchpatterntypepredefined \"ANSI37\") (list (vla-get-patternname o) (ax-ent o)))"
    "(progn (setq o (ax-mk 'hatch)) (vla-setpattern o achatchpatterntypepredefined \"NOPE\") (vla-get-patternname o))"
    "(progn (setq o (ax-mk 'hatch)) (vla-insertloopat o 1 0 (ax-objs (list (vla-addcircle ax-ms (ax-p 1 2 0) 1.0)))) (vla-evaluate o) (list (vla-get-numberofloops o) (vla-get-area o)))"
    "(progn (setq a (vla-copyobjects ax-doc (ax-objs (list (ax-mk 'line) (ax-mk 'circle))))) (list (ax-val a) (mapcar 'ax-ent (vlax-safearray->list (vlax-variant-value a)))))"
    "(progn (setq a (vla-copyobjects ax-doc (ax-objs (list (ax-mk 'line))) (vla-item (vla-get-blocks ax-doc) \"AXB\"))) (list (vla-get-count (vla-item (vla-get-blocks ax-doc) \"AXB\")) (ax-val a)))"
    "(progn (setq a (vla-copyobjects ax-doc (ax-objs (list (ax-mk 'line))) (vla-get-paperspace ax-doc) 'm0)) (list (ax-val a) (ax-val m0)))"
    "(progn (setq o (vla-item (vla-get-layers ax-doc) \"AXL\")) (vla-get-count (vla-get-layers ax-doc)))"
    "(ax-val (vla-getconstantattributes (ax-mk 'insert)))"
    "(ax-val (vla-getdynamicblockproperties (ax-mk 'insert)))"
    "(progn (setq o (ax-mk 'insert)) (list (ax-val (vla-getattributes o)) (vla-get-hasattributes o)))"
    "(progn (setq o (vla-add3dmesh ax-ms 2 3 (ax-pts '(0. 0. 0. 1. 0. 0. 2. 0. 0. 0. 1. 1. 1. 1. 1. 2. 1. 1.)))) (list (vla-get-objectname o) (ax-ent o)))"
    "(ax-gets o '(MVertexCount NVertexCount MClose NClose MDensity NDensity Type Coordinates))"
    "(progn (vla-put-mclose o :vlax-true) (vla-put-nclose o :vlax-true) (cdr (assoc 70 (entget (vlax-vla-object->ename o)))))"
    "(vla-add3dmesh ax-ms 2 3 (ax-pts '(0. 0. 0. 1. 0. 0.)))"
    "(vla-add3dmesh ax-ms 1 3 (ax-pts '(0. 0. 0. 1. 0. 0. 2. 0. 0.)))"
    "(progn (setq o (vla-addpolyfacemesh ax-ms (ax-pts '(0. 0. 0. 1. 0. 0. 1. 1. 0. 0. 1. 0.)) (vlax-make-variant (vlax-safearray-fill (vlax-make-safearray vlax-vbinteger '(0 . 3)) '(1 2 3 4))))) (list (vla-get-objectname o) (ax-ent o)))"
    "(ax-gets o '(NumberOfFaces NumberOfVertices Coordinates Faces))"
    "(progn (setq e (entnext (vlax-vla-object->ename o)) l nil) (while (= (cdr (assoc 0 (entget e))) \"VERTEX\") (setq l (cons (vl-remove-if '(lambda (g) (= (type (cdr g)) 'ENAME)) (entget e)) l) e (entnext e))) (reverse l))"
    "(progn (setq o (vla-addtolerance ax-ms \"{\\\\Fgdt;j}%%v0.1\" (ax-p 1 2 0) (ax-p 1 0 0))) (list (vla-get-objectname o) (ax-raw o)))"
    "(ax-gets o '(TextString InsertionPoint DirectionVector Normal StyleName TextHeight DimensionLineColor TextColor TextStyle ScaleFactor))"
    "(progn (setq o (vla-addmline ax-ms (ax-pts '(0. 0. 0. 4. 0. 0. 4. 3. 0.)))) (list (vla-get-objectname o) (ax-raw o)))"
    "(ax-gets o '(Coordinates StyleName Justification MLineScale))"
    "(progn (setq o (vla-adddimradiallarge ax-ms (ax-p 0 0 0) (ax-p 3 4 0) (ax-p 1 0 0) (ax-p 2 2 0) 0.7)) (list (vla-get-objectname o) (ax-raw o)))"
    "(progn (setq o (vla-get-materials ax-doc)) (list (vla-get-count o) (mapcar '(lambda (i) (vla-get-name (vla-item o i))) '(0 1 2)) (vla-get-objectname (vla-item o \"Global\"))))"
    "(progn (setq m (vla-add o \"AXM\")) (list (vla-get-name m) (vla-get-description m) (vla-get-count o) (vla-get-objectname m)))"
    "(progn (vla-put-description m \"abc\") (setq l (ax-mk 'line)) (vla-put-material l \"AXM\") (list (vla-get-description m) (vla-get-material l) (assoc 347 (entget (vlax-vla-object->ename l)))))"
    "(list (ax-val (vla-get-activematerial ax-doc)) (getvar \"CMATERIAL\"))"
    "(progn (vla-put-activematerial ax-doc m) (list (getvar \"CMATERIAL\") (vla-get-material (ax-mk 'line))))"
    "(progn (vla-put-activematerial ax-doc (vla-item o \"ByLayer\")) (getvar \"CMATERIAL\"))"
    "(ax-gets (vla-item (vla-get-linetypes ax-doc) \"Continuous\") '(Name Description ObjectName))"
    "(ax-gets (vla-item (vla-get-layers ax-doc) \"0\") '(Description Material Lineweight PlotStyleName Used ViewportDefault Plottable))"
    "(progn (setq o (vla-item (vla-get-layers ax-doc) \"AXL\")) (vla-put-description o \"hello\") (vla-put-lineweight o 30) (list (vla-get-description o) (vla-get-lineweight o) (vl-remove-if '(lambda (g) (= (type (cdr g)) 'ENAME)) (entget (tblobjname \"LAYER\" \"AXL\") '(\"*\")))))"
    "(ax-gets (vla-item (vla-get-blocks ax-doc) \"AXB\") '(Name Origin IsLayout IsXRef IsDynamicBlock Explodable BlockScaling Units Comments Path XRefDatabase Layout Material))"
    "(progn (setq o (vla-item (vla-get-blocks ax-doc) \"AXB\")) (vla-put-explodable o :vlax-false) (vla-put-blockscaling o 1) (vla-put-units o 6) (vla-put-comments o \"note\") (vla-put-origin o (ax-p 1 1 0)) (list (ax-gets o '(Explodable BlockScaling Units Comments Origin)) (tblsearch \"BLOCK\" \"AXB\") (vl-remove-if '(lambda (g) (= (type (cdr g)) 'ENAME)) (entget (cdr (assoc 330 (entget (tblobjname \"BLOCK\" \"AXB\"))))))))"
    "(ax-gets (vla-get-modelspace ax-doc) '(Name Layout IsLayout Units))"
    "(ax-gets (vla-get-activelayout ax-doc) '(Name TabOrder ModelType Block CanonicalMediaName ConfigName CenterPlot PaperUnits PlotRotation PlotType StandardScale StyleSheet UseStandardScale ShowPlotStyles PlotHidden PlotWithPlotStyles ScaleLineweights))"
    "(list (vla-get-objectid32 (ax-mk 'line)))"
    "(= 'STR (type (vla-getobjectidstring (vla-get-utility ax-doc) (ax-mk 'line) :vlax-false)))"
    "(progn (setq o (vla-addattribute (vla-add (vla-get-blocks ax-doc) (ax-p 0 0 0) \"AXC\") 2.0 acattributemodeconstant \"Prompt?\" (ax-p 0 0 0) \"TAG\" \"val\")) (list (ax-raw o) (ax-gets o '(Constant Invisible Verify Preset PromptString TagString TextString LockPosition MTextAttribute FieldLength))))"
    "(progn (setq o (vla-insertblock ax-ms (ax-p 5 5 0) \"AXC\" 1.0 1.0 1.0 0.0) r (vla-getconstantattributes o)) (list (ax-val r) (vla-get-hasattributes o) (ax-val (vla-getattributes o)) (mapcar '(lambda (x) (list (vla-get-tagstring x) (vla-get-textstring x))) (vlax-safearray->list (vlax-variant-value r)))))"
    "(progn (setq o (ax-mk 'mtext)) (vl-catch-all-error-p (vl-catch-all-apply 'vla-fieldcode (list o))) (vla-fieldcode o))"
    "(vla-fieldcode (ax-mk 'text))")
  ;; AutoCAD reads an output symbol that has a value: new ones each time
  (setq a nil b nil m0 nil) (ax-try s))
(princ)
