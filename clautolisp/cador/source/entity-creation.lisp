;;;; entity-creation.lisp -- the Add... methods of a block, the model space or the paper
;;;; space (activex-emulation-2, slice 4), but the dimensions: dimension-creation.lisp.
;;;; Measured in AutoCAD 2022, BricsCAD V25.2 and V27.1:
;;;; probes/sunset/probe-activex-step2d.lsp and -step2e.lsp.

(in-package #:clautolisp.cador)

;;; --- The arguments --------------------------------------------------------------

(defun %invalid-argument (method &optional (what "argument"))
  (%automation-error "Automation Error. Invalid ~A in ~A" what method))

(defun %number-argument (value method)
  (let ((number (%com-plain value)))
    (if (realp number) (%num number) (%invalid-argument method "number"))))

(defun %truth-argument (value method)
  (let ((plain (%com-plain value)))
    (cond ((realp plain) (/= 0 plain))
          ((%com-true-p plain) t)
          ((%com-symbol-named-p plain ":VLAX-FALSE") nil)
          (t (%invalid-argument method "boolean")))))

(defun %point-argument (value method)
  "A point of three coordinates."
  (let ((point (%unwrap-com-point value method)))
    (case (length point)
      (3 (copy-list point))
      (2 (append point (list 0.0d0)))
      (t (%invalid-argument method "point")))))

(defun %points-argument (value method &key (minimum 2) exactly)
  "The points of an array of doubles x1 y1 z1 x2 y2 z2 ..."
  (let* ((numbers (%unwrap-com-point value method)) (count (length numbers)))
    (unless (and (zerop (mod count 3))
                 (if exactly (= count (* 3 exactly)) (>= count (* 3 minimum))))
      (%invalid-argument method "number of coordinates"))
    (loop for (x y z) on numbers by #'cdddr collect (list x y z))))

(defun %same-point-p (a b)
  (< (%vlen (%v- a b)) 1d-10))

;;; --- The entities ---------------------------------------------------------------

(defun %entity-head (host type &rest markers)
  "The first groups of an entity TYPE, on the current layer, with its subclass MARKERS."
  (append (list (cons 0 type) (cons 100 "AcDbEntity") (cons 8 (%current-layer-name host)))
          (mapcar (lambda (marker) (cons 100 marker)) markers)))

(defun %create-entity (host owner data method &optional (operator 'add-entity))
  "Make the entity of the groups DATA in the block OWNER; its ename."
  (multiple-value-bind (entity ename) (%host-add-entity host data operator owner)
    (declare (ignore entity))
    (or ename (%invalid-argument method))))

(defun %style-number (host name code default)
  "The group CODE of the text style NAME, or DEFAULT."
  (let ((record (cador-find-table-record host :style name)))
    (%num (or (and record (%group (symbol-table-record-data record) code)) default))))

(defun %current-text-style (host) (or (%sysvar-value host "TEXTSTYLE" nil) "Standard"))

(defun %add-text (host owner text point height)
  (let ((point (%point-argument point "AddText")) (height (%number-argument height "AddText")))
    (unless (plusp height) (%invalid-argument "AddText" "height"))
    (let ((ename (%create-entity host owner
                                 (append (%entity-head host "TEXT" "AcDbText")
                                         (list (cons 10 point) (cons 40 height)
                                               (cons 1 (%string-argument text))
                                               (cons 7 (%current-text-style host)))
                                         ;; the look of the style: probe-odd-method-arguments-3.lsp, 2026-12-30
                                         (let* ((style (%current-text-style host)) (way (round (%style-number host style 71 0))))
                                           (list* (cons 41 (%style-number host style 41 1.0d0)) (cons 51 (%style-number host style 50 0.0d0))
                                                  (unless (or (%bricscad-p) (zerop way)) (list (cons 71 way)))))
                                         (list (cons 11 (list 0.0d0 0.0d0 0.0d0))))
                                 "AddText")))
      ;; the second point is not used, but it is at the height of the first
      (setf (cdr (assoc 11 (entity-handle-data
                            (cador-find-entity-by-handle host (ename->handle ename 'add-text)))))
            (list 0.0d0 0.0d0 (third point)))
      ename)))

(defun %add-mtext (host owner point width text)
  (declare (ignore owner))
  (let* ((text (%string-argument text))
         (fixed (%style-number host (%current-text-style host) 40 0.0d0))
         (height (if (and (plusp fixed) (not (%bricscad-p))) fixed (%num (%sysvar-value host "TEXTSIZE" 2.5d0))))
         (width (max 0.0d0 (%number-argument width "AddMText"))))
    (append (%entity-head host "MTEXT" "AcDbMText")
            (list (cons 10 (%point-argument point "AddMText")) (cons 40 height)
                  (cons 41 width) (cons 71 1) (cons 1 text)
                  (cons 7 (%current-text-style host)))
            ;; the extents: BricsCAD computes them at once, AutoCAD when it draws
            (if (%bricscad-p)
                (multiple-value-bind (ink-width ink-height) (%mtext-extents text height width)
                  (and ink-width
                       (list (cons 42 ink-width) (cons 43 ink-height))))
                (list (cons 42 0.0d0) (cons 43 0.0d0))))))

(defun %add-polyline-vertices (host owner points method &key three-d)
  "A POLYLINE through POINTS with its VERTEX and SEQEND entities; its ename."
  (let ((layer (cons 8 (%current-layer-name host))))
    (prog1 (%create-entity host owner
                           (append (%entity-head host "POLYLINE"
                                                 (if three-d "AcDb3dPolyline" "AcDb2dPolyline"))
                                   (list (cons 66 1) (cons 10 (list 0.0d0 0.0d0 0.0d0))
                                         (cons 70 (if three-d 8 0))))
                           method)
      (dolist (point points)
        (%create-entity host owner
                        (list (cons 0 "VERTEX") (cons 100 "AcDbEntity") layer
                              (cons 100 "AcDbVertex")
                              (cons 100 (if three-d "AcDb3dPolylineVertex" "AcDb2dVertex"))
                              ;; the heights are not kept in a 2D polyline
                              (cons 10 (if three-d
                                           point
                                           (list (first point) (second point) 0.0d0)))
                              (cons 70 (if three-d 32 0)))
                        method))
      (%create-entity host owner (list (cons 0 "SEQEND") (cons 100 "AcDbEntity") layer) method))))

(defun %add-half-line (host type marker method from to)
  (let ((from (%point-argument from method)) (to (%point-argument to method)))
    (append (%entity-head host type marker)
            (list (cons 10 from)
                  (cons 11 (cond ((not (%same-point-p from to)) (%vunit (%v- to from)))
                                 ;; BricsCAD makes one of no direction
                                 ((%bricscad-p) (list 0.0d0 0.0d0 0.0d0))
                                 (t (%automation-error
                                     "Automation Error. The points coincide in ~A" method))))))))

(defun %add-ellipse (host owner center axis ratio)
  (declare (ignore owner))
  (let ((axis (%point-argument axis "AddEllipse")) (ratio (%number-argument ratio "AddEllipse")))
    ;; the axis is in the plane of the ellipse, that of the drawing
    (unless (and (< 0 ratio) (<= ratio 1) (zerop (third axis)) (plusp (%vlen axis)))
      (%invalid-argument "AddEllipse"))
    (append (%entity-head host "ELLIPSE" "AcDbEllipse")
            (list (cons 10 (%point-argument center "AddEllipse")) (cons 11 axis)
                  (cons 210 (list 0.0d0 0.0d0 1.0d0))
                  (cons 40 ratio) (cons 41 0.0d0) (cons 42 (* 2 pi))))))

(defun %straight-normal (way)
  "The normal of a line along WAY: Z when it is square to it, or the x axis of the plane that a normal WAY has."
  (if (< (abs (third way)) (* 1d-9 (%vlen way)))
      (list 0.0d0 0.0d0 1.0d0)
      (if (and (zerop (first way)) (zerop (second way)))
          (list 1.0d0 0.0d0 0.0d0)
          (%vunit (list (- (second way)) (first way) 0.0d0)))))

(defun %spline-shape (points tangents)
  "(values FLAGS NORMAL) of a spline through POINTS with TANGENTS: 1 closed, 8 in a plane and 16 straight, besides 1056; NORMAL is NIL
when it is in no plane (probe-odd-method-arguments-3.lsp, 2026-12-30)."
  (let* ((from (first points)) (ways (append (remove-if (lambda (way) (< (%vlen way) 1d-10)) (mapcar (lambda (point) (%v- point from)) (rest points)))
                                             (remove nil tangents)))
         (closed (if (%same-point-p from (first (last points))) 1 0))
         (way (first ways))
         (normal (loop for other in ways for normal = (%cross-product way other)
                       when (> (%vlen normal) (* 1d-9 (%vlen way) (%vlen other))) return (%vunit normal))))
    (cond ((null normal) (values (+ 1080 closed) (%straight-normal way)))
          ((every (lambda (other) (< (abs (%dot-product normal other)) (* 1d-9 (%vlen other)))) ways)
           (values (+ 1064 closed)
                   ;; the side: up on AutoCAD, along the first axis that it isn't square to on BricsCAD
                   (let ((first (find-if (lambda (number) (> (abs number) 1d-9)) (if (%bricscad-p) normal (list (third normal) (first normal) (second normal))))))
                     (mapcar (lambda (number) (+ 0.0d0 (if (minusp first) (- number) number))) normal))))
          (t (+ 1056 closed)))))

(defun %add-spline (host owner points start end)
  "Through POINTS. BricsCAD takes the end tangent for the start, and leaves the end free."
  (declare (ignore owner))
  (flet ((tangent (value)
           (let ((v (%point-argument value "AddSpline"))) (and (plusp (%vlen v)) (%vunit v)))))
    (let* ((points (%points-argument points "AddSpline"))
           (start (tangent start)) (end (tangent end)))
      (when (%bricscad-p) (setf start end end nil))
      (when (loop for (a b) on points while b thereis (%same-point-p a b))
        (%invalid-argument "AddSpline" "points"))
      (multiple-value-bind (knots controls)
          (%fit-spline points :start-tangent start :end-tangent end)
       (multiple-value-bind (flags normal) (%spline-shape points (list start end))
        (append (%entity-head host "SPLINE" "AcDbSpline")
                (and normal (list (cons 210 normal)))
                (list (cons 70 flags) (cons 71 3) (cons 72 (length knots))
                      (cons 73 (length controls)) (cons 74 (length points))
                      (cons 42 1d-9) (cons 43 1d-10) (cons 44 1d-10))
                (if (%bricscad-p)
                    (list (cons 12 (or start (list 0.0d0 0.0d0 0.0d0)))
                          (cons 13 (list 0.0d0 0.0d0 0.0d0)))
                    (append (and start (list (cons 12 start))) (and end (list (cons 13 end)))))
                (map 'list (lambda (knot) (cons 40 knot)) knots)
                (mapcar (lambda (point) (cons 10 point)) controls)
                (mapcar (lambda (point) (cons 11 point)) points)))))))

(defun %add-four-corners (host type points)
  "A SOLID or a TRACE. AutoCAD puts a SOLID flat, at the height of its last corner."
  (append (%entity-head host type "AcDbTrace")
          (loop with height = (third (fourth points))
                for code from 10 for (x y z) in points
                collect (list code x y
                              (if (and (string= type "SOLID") (not (%bricscad-p))) height z)))))

(defun %add-shape (host owner name point scale rotation)
  "BricsCAD does not look the name up."
  (declare (ignore owner))
  (unless (or (%bricscad-p) (cador-shape-files host))
    (%automation-error "Automation Error. No such shape: ~A" (%string-argument name)))
  (append (%entity-head host "SHAPE" "AcDbShape")
          (list (cons 10 (%point-argument point "AddShape"))
                (cons 40 (%number-argument scale "AddShape"))
                (cons 2 (%string-argument name))
                (cons 50 (%number-argument rotation "AddShape"))
                (cons 41 1.0d0) (cons 51 0.0d0) (cons 210 (list 0.0d0 0.0d0 1.0d0)))))

(defun %add-minsert-block (host owner point name xs ys zs rotation rows columns row-spacing
                           column-spacing)
  (let ((name (%string-argument name)) (rows (%com-plain rows)) (columns (%com-plain columns))
        (method "AddMInsertBlock"))
    (unless (or (cador-find-table-record host :block-record name)
                (find-block-definition-p host name))
      (%automation-error "Automation Error. File error: ~A" name))
    (unless (and (integerp rows) (integerp columns) (<= -32768 rows 32767) (<= -32768 columns 32767)
                 (or (%bricscad-p) (and (plusp rows) (plusp columns))))
      (%invalid-argument method "number of rows or columns"))
    (let ((point (%point-argument point method)) (scales (mapcar (lambda (scale) (%number-argument scale method)) (list xs ys zs)))
          (rotation (mod (%number-argument rotation method) (* 2 pi)))
          (grid (list (cons 70 columns) (cons 71 rows) (cons 44 (%number-argument column-spacing method))
                      (cons 45 (%number-argument row-spacing method)))))
      (when (some #'zerop scales) (%invalid-argument method "scale"))
      (if (%block-attdefs host name)
          ;; with its attributes, as any insert: probe-made-with-current-properties.lsp, 2026-12-30
          (destructuring-bind (xs ys zs) scales
            (let* ((ename (%place-block host name point xs ys zs rotation :owner owner :layer (%current-layer-name host)))
                   (entity (cador-find-entity-by-handle host (ename->handle ename 'add-minsert-block host))))
              (setf (entity-handle-data entity)
                    (append (substitute-if (cons 100 "AcDbMInsertBlock") (lambda (pair) (equal pair '(100 . "AcDbBlockReference")))
                                           (entity-handle-data entity))
                            grid))
              ename))
          (append (%entity-head host "INSERT" "AcDbMInsertBlock")
                  (list (cons 2 name) (cons 10 point))
                  (mapcar #'cons '(41 42 43) scales)
                  (list (cons 50 rotation))
                  grid
                  (list (cons 210 (list 0.0d0 0.0d0 1.0d0))))))))

;;; --- Hatches --------------------------------------------------------------------

(defparameter *standard-hatch-names*
  '("ANGLE" "ANSI31" "ANSI32" "ANSI33" "ANSI34" "ANSI35" "ANSI36" "ANSI37" "ANSI38"
    "AR-B816" "AR-B816C" "AR-B88" "AR-BRELM" "AR-BRSTD" "AR-CONC" "AR-HBONE" "AR-PARQ1"
    "AR-RROOF" "AR-RSHKE" "AR-SAND" "BOX" "BRASS" "BRICK" "BRSTONE" "CLAY" "CORK" "CROSS"
    "DASH" "DOLMIT" "DOTS" "EARTH" "ESCHER" "FLEX" "GRASS" "GRATE" "GRAVEL" "HEX" "HONEY"
    "HOUND" "INSUL" "LINE" "MUDST" "NET" "NET3" "PLAST" "PLASTI" "SACNCR" "SQUARE" "STARS"
    "STEEL" "SWAMP" "TRANS" "TRIANG" "ZIGZAG" "ACAD_ISO02W100" "ACAD_ISO03W100"
    "ACAD_ISO04W100" "ACAD_ISO05W100" "ACAD_ISO06W100" "ACAD_ISO07W100" "ACAD_ISO08W100"
    "ACAD_ISO09W100" "ACAD_ISO10W100" "ACAD_ISO11W100" "ACAD_ISO12W100" "ACAD_ISO13W100"
    "ACAD_ISO14W100" "ACAD_ISO15W100")
  "The patterns both products have. The lines of most are not known here: command-hatch.lisp.")

(defparameter *gradient-names*
  '("LINEAR" "CYLINDER" "INVCYLINDER" "SPHERICAL" "INVSPHERICAL" "HEMISPHERICAL"
    "INVHEMISPHERICAL" "CURVED" "INVCURVED"))

(defun %gradient-name (name method)
  "NAME as a hatch has it; AutoCAD knows nine of them, BricsCAD takes any."
  (cond ((%bricscad-p) name)
        ((find name *gradient-names* :test #'string-equal))
        (t (%automation-error "Automation Error. ~A: no such gradient: ~A" method name))))

(defun %hatch-seeds ()
  (if (%bricscad-p) (list (cons 98 0)) (list (cons 98 1) (cons 10 (list 0.0d0 0.0d0 0.0d0)))))

(defun %gradient-groups (name)
  "The last groups of the gradient NAME, in the colours a new one has."
  (destructuring-bind (single from from-rgb to to-rgb)
      (if (%bricscad-p) '(1 7 #xffffff 18 0) '(0 5 #x0000ff 7 #xffffff))
    (list (cons 450 1) (cons 451 0) (cons 460 0.0d0) (cons 461 0.0d0) (cons 452 single)
          (cons 462 0.0d0) (cons 453 2) (cons 463 0.0d0) (cons 63 from) (cons 421 from-rgb)
          (cons 463 1.0d0) (cons 63 to) (cons 421 to-rgb) (cons 470 name))))

(defun %add-gradient (host type name associative)
  "AddHatch with the ObjectType 1, a gradient: BricsCAD does not look at the pattern type."
  (let ((name (%gradient-name (%string-argument name) "AddHatch")))
    (unless (or (eql type 0) (%bricscad-p))
      (%automation-error "Automation Error. AddHatch: a gradient of the pattern type ~A" type))
    (append (%entity-head host "HATCH" "AcDbHatch")
            (list (cons 10 (list 0.0d0 0.0d0 0.0d0)) (cons 210 (list 0.0d0 0.0d0 1.0d0))
                  (cons 2 "SOLID") (cons 70 1) (cons 71 (if (%com-true-p associative) 1 0))
                  (cons 91 0) (cons 75 0) (cons 76 (if (%bricscad-p) 1 0)))
            (%hatch-seeds)
            (%gradient-groups name))))

(defun %add-hatch (host owner type name associative &optional object-type)
  "AddHatch(PatternType, PatternName, Associativity [, HatchObjectType])."
  (declare (ignore owner))
  (case (and object-type (%com-plain object-type))
    ((nil 0) (%add-pattern-hatch host type name associative))
    (1 (%add-gradient host (%com-plain type) name associative))
    (t (%invalid-argument "AddHatch" "object type"))))

(defun %add-pattern-hatch (host given-type name associative)
  ;; probe-odd-method-arguments-2.lsp and -3.lsp, 2026-12-30: only a name such as _USER is that of a user's pattern; AutoCAD takes any type
  ;; for a predefined one, BricsCAD 1 alone, and only :VLAX-TRUE itself as true
  (let* ((name (%string-argument name)) (given-type (%com-plain given-type)) (bricscad (%bricscad-p))
         (own (and (eql given-type 0) (eql 0 (search "_U" name :test #'char-equal))))
         (type (if own 0 1))
         (solid (string-equal name "SOLID"))
         (lines (if own '((0 0 0 0 1)) (%hatch-pattern-lines host name))))
    (unless (typep given-type '(integer 0 2)) (%invalid-argument "AddHatch" "pattern type"))
    (unless (or own (eql given-type 1))
      (%report-member "the type of a pattern of the user or of a file for one that is predefined" "the predefined one" "an error")
      (when bricscad (%invalid-argument "AddHatch" "pattern type")))
    (unless (or own solid (not (eq lines :unknown))
                (member name *standard-hatch-names* :test #'string-equal))
      (%automation-error "Automation Error. No such pattern: ~A" name))
    (unless (or own bricscad) (setf name (string-upcase name)))
    (append (%entity-head host "HATCH" "AcDbHatch")
            (list (cons 10 (list 0.0d0 0.0d0 0.0d0)) (cons 210 (list 0.0d0 0.0d0 1.0d0))
                  (cons 2 name) (cons 70 (if solid 1 0))
                  (cons 71 (if (%truth-argument associative "AddHatch") 1 0)) (cons 91 0)
                  (cons 75 0) (cons 76 (if (eql type 0) 0 1)))
            (unless solid
              (%hatch-pattern-groups (if (eq lines :unknown) '() lines) 1.0d0 0.0d0))
            (%hatch-seeds)
            (and solid (not (%bricscad-p))
                 (list (cons 450 0) (cons 451 0) (cons 460 0.0d0) (cons 461 0.0d0) (cons 452 0)
                       (cons 462 0.0d0) (cons 453 0) (cons 470 ""))))))

(defun %add-mline (host owner points)
  "AddMLine(VertexList). BricsCAD takes CMLSCALE and CMLJUST; AutoCAD a scale of 1, the middle
of the lines on the points."
  (declare (ignore owner))
  (let* ((bricscad (%bricscad-p))
         (points (%points-argument points "AddMLine" :minimum (if bricscad 1 2)))
         ;; a multiline is flat
         (points (loop for (x y) in points collect (list x y (third (first points)))))
         (scale (if bricscad (%num (%sysvar-value host "CMLSCALE" 1.0d0)) 1.0d0))
         (justification (if bricscad (%sysvar-value host "CMLJUST" 0) 1))
         (current (%sysvar-value host "CMLSTYLE" "Standard")))
    (multiple-value-bind (style offsets angles) (%mline-style-groups host current)
      (append (%entity-head host "MLINE" "AcDbMline")
              style
              (list (cons 40 scale) (cons 70 justification) (cons 71 1) (cons 72 (length points))
                    (cons 73 (if bricscad 0 (length offsets)))
                    (cons 10 (first points)) (cons 210 (list 0.0d0 0.0d0 1.0d0)))
              (%mline-vertices points (%mline-offsets offsets scale justification) nil bricscad angles)))))

(defun %entity-edges (entity)
  "ENTITY as (START END GROUPS REVERSED-GROUPS), the edge groups of a hatch loop; START is
NIL when it is closed. NIL for a kind that makes no boundary here."
  (flet ((value (code) (%entity-group-value entity code))
         (line (p q) (list (cons 72 1) (cons 10 (%xyz p)) (cons 11 (%xyz q))))
         (arc (center radius a0 a1 forward)
           ;; clockwise: the angles count the other way
           (list (cons 72 2) (cons 10 (%xyz center)) (cons 40 (%num radius))
                 (cons 50 (if forward a0 (- a1))) (cons 51 (if forward a1 (- a0)))
                 (cons 73 (if forward 1 0)))))
    (case (entity-handle-kind entity)
      (:circle (list nil nil (arc (value 10) (value 40) 0.0d0 (* 2 pi) t)))
      (:line (let ((p (%xy (value 10))) (q (%xy (value 11))))
               (list p q (line p q) (line q p))))
      (:arc (let* ((c (%xy (value 10))) (r (%num (value 40))) (a0 (%num (value 50)))
                   (a1 (%num (value 51))))
              (when (< a1 a0) (incf a1 (* 2 pi)))
              (flet ((at (a) (%v+ c (list (* r (cos a)) (* r (sin a))))))
                (list (at a0) (at a1) (arc c r a0 a1 t) (arc c r a0 a1 nil)))))
      (:lwpolyline
       (let* ((pairs (%boundary-vertices entity))
              (closed (%closed-boundary-p entity))
              (spans (loop for ((p . b) (q)) on (if closed
                                                    (append pairs (list (first pairs)))
                                                    pairs)
                           while q collect (list p q b))))
         (flet ((span (p q b)
                  (cond ((zerop b) (line p q))
                        ((plusp b) (%bulge-arc-edge p q b))
                        (t ;; the same arc, the other way
                         (let ((edge (%bulge-arc-edge q p (- b))))
                           (list (first edge) (second edge) (third edge)
                                 (cons 50 (- (cdr (fifth edge)))) (cons 51 (- (cdr (fourth edge))))
                                 (cons 73 0)))))))
           (list (and (not closed) (car (first pairs)))
                 (and (not closed) (car (first (last pairs))))
                 (loop for (p q b) in spans append (span p q b))
                 (loop for (p q b) in (reverse spans) append (span q p (- b)))))))
      (t nil))))

(defun %chained-edges (edges)
  "The groups of the loop the EDGES make, joined end to end, or NIL."
  (if (and (null (first (first edges))) (null (rest edges)))
      (third (first edges))
      (destructuring-bind (start end groups reversed) (first edges)
        (declare (ignore reversed))
        (let ((left (rest edges)) (chain (list groups)))
          (when (null start) (return-from %chained-edges nil))
          (flet ((near (a b) (and a b (< (%vlen (%v- a b)) 1d-6))))
            (loop while left
                  do (let* ((next (find-if (lambda (edge) (or (near end (first edge))
                                                              (near end (second edge))))
                                           left)))
                       (unless next (return-from %chained-edges nil))
                       (setf left (remove next left :test #'eq))
                       (if (near end (first next))
                           (progn (push (third next) chain) (setf end (second next)))
                           (progn (push (fourth next) chain) (setf end (first next))))))
            (and (near end start) (apply #'append (nreverse chain))))))))

(defun %hatch-append-loop (host hatch objects flag method)
  "Add the loop the OBJECTS make to HATCH, as edges; FLAG is 1 for an outer one."
  (let* ((handles (mapcar (lambda (vla) (%vla-handle host vla)) (%com-list objects)))
         (edges (mapcar (lambda (handle)
                          (%entity-edges (cador-find-entity-by-handle host handle)))
                        handles))
         (groups (and handles (notany #'null edges) (%chained-edges edges)))
         (data (entity-handle-data hatch))
         (count (find 91 data :key (lambda (pair) (and (consp pair) (car pair)))))
         (tail (member-if (lambda (pair) (and (consp pair) (eql 75 (car pair)))) data)))
    (unless (and groups count tail)
      (%automation-error "Automation Error. ~A: the objects do not make a closed boundary" method))
    (let ((loop-groups
            (append (list (cons 92 flag) (cons 93 (count 72 groups :key #'car)))
                    groups
                    (if (eql 1 (%entity-group-value hatch 71))
                        (cons (cons 97 (length handles))
                              (mapcar (lambda (handle) (cons 330 handle)) handles))
                        (list (cons 97 0))))))
      (setf (cdr count) (1+ (cdr count))
            (entity-handle-data hatch) (append (ldiff data tail) loop-groups tail))
      (funcall '%associate host hatch)
      (%note-entity-modified hatch)
      nil)))

(defparameter *hatch-methods*
  '(("AppendOuterLoop" . 1) ("AppendInnerLoop" . 0) ("Evaluate" . nil))
  "The methods of a hatch -> the flag of the loop it adds.")

(defun %hatch-method (host object name)
  "The function (HOST OBJECT ARGS) of the method NAME of the hatch OBJECT is, or NIL."
  (let ((entry (assoc name *hatch-methods* :test #'string-equal))
        (entity (%resolve-backing-entity host object)))
    (when (and entry entity (eq :hatch (entity-handle-kind entity)))
      (lambda (host object args)
        (declare (ignore object))
        (when (cdr entry)
          (%hatch-append-loop host entity (first args) (cdr entry) (car entry)))))))

;;; --- Leaders --------------------------------------------------------------------

(defvar *dimension-data* nil
  "The groups of the dimension or the leader that is drawn again, or NIL for a new one.")

(defun %dimension-setting (host name default)
  "The dimension variable NAME: the one of the entity that is drawn again, or the current one."
  (if *dimension-data*
      (%dimension-value host *dimension-data* name)
      (%sysvar-value host name default)))

(defun %dimension-variable (host name default)
  "The dimension variable NAME, times DIMSCALE when it is a size, and for the annotation scale."
  (let ((value (%dimension-setting host name default))
        (scale (%dimension-setting host "DIMSCALE" 1.0d0)))
    (if (floatp value)
        (* value (if (and (realp scale) (plusp scale)) scale 1.0d0)
           (funcall '%dimension-annotation-units host *dimension-data*))
        value)))

(defun %leader-hook (host note points)
  "Where the line of a leader ends for the MTEXT NOTE: under the text, a gap before it.
(values POINT WIDTH HEIGHT ON-THE-RIGHT), or NIL."
  (multiple-value-bind (width height)
      (%mtext-extents (%entity-group-value note 1) (%num (%entity-group-value note 40)))
    (when width
      (let* ((at (%entity-group-value note 10))
             (gap (%dimension-variable host "DIMGAP" 0.625d0))
             (whole (max width (%num (or (%entity-group-value note 41) 0))))
             (right (> (first (car (last points 2))) (+ (first at) (/ whole 2)))))
        (values (list (if right (+ (first at) whole gap) (- (first at) gap))
                      ;; under the text; without DIMTAD, at the middle of it
                      ;; -- or at its insertion point when the leader is changed
                      (- (second at) (cond ((not (eql 0 (%dimension-setting host "DIMTAD" 1)))
                                            (+ height gap))
                                           (*dimension-data* 0)
                                           (t (/ height 2))))
                      (or (third at) 0.0d0))
                width height right)))))

(defun %leader-vertices (host type points end right)
  "(values VERTICES HOOKED-P): the last of POINTS is moved to END, after a horizontal piece as
long as an arrow when the line comes at more than 15 degrees; not for a spline."
  (let* ((from (car (last points 2)))
         (run (abs (- (first end) (first from)))) (rise (abs (- (second end) (second from))))
         (arrow (/ (%dimension-variable host "DIMASZ" 2.5d0)
                   ;; the less, the larger the text: BricsCAD V26, probe-annotative-objects-5.lsp
                   (if (and *made-for-a-leader* (plusp *made-for-a-leader*)) *made-for-a-leader* 1))))
    (if (and (evenp type) (> (atan rise run) (/ pi 12)))
        (values (append (butlast points)
                        (list (list (if right (+ (first end) arrow) (- (first end) arrow))
                                    (second end) (third end))
                              end))
                t)
        (values (append (butlast points) (list end)) nil))))

(defun %add-leader (host owner points annotation type)
  "AddLeader(Points, Annotation, Type): the last point is moved to the annotation."
  (declare (ignore owner))
  (let* ((minimum (if (%bricscad-p) 1 2))
         (points (%points-argument points "AddLeader" :minimum minimum))
         (type (%com-plain type)) (note nil) (vertices points) (hooked nil) (on-right nil)
         (width 0.0d0) (height 0.0d0))
    (unless (member type '(0 1 2 3)) (%invalid-argument "AddLeader" "type"))
    (when (null annotation)
      (when (%bricscad-p)
        (clautolisp.autolisp-runtime:report-vendor-crash
         "AddLeader" "nil for the annotation" :bricscad "BricsCAD V25 stops"))
      (%automation-error "Automation Error. AddLeader: the annotation is not optional"))
    (setf note (cador-find-entity-by-handle host (%vla-handle host annotation)))
    (when (and (rest points) (eq :mtext (entity-handle-kind note)))
      (multiple-value-bind (end w h right) (%leader-hook host note points)
        (when end
          (setf width w height h on-right right)
          (setf (values vertices hooked) (%leader-vertices host type points end right)))))
      (append (%entity-head host "LEADER" "AcDbLeader")
              (list (cons 3 (or (%sysvar-value host "DIMSTYLE" nil) "Standard"))
                    (cons 71 (if (>= type 2) 1 0)) (cons 72 (if (oddp type) 1 0))
                    (cons 73 (case (entity-handle-kind note) (:mtext 0) (:tolerance 1) (:insert 2)
                               (t 3)))
                    (cons 74 (if (or on-right (null (rest points))) 1 0)) (cons 75 (if hooked 1 0))
                    (cons 40 height) (cons 41 width) (cons 76 (length vertices)))
              (mapcar (lambda (point) (cons 10 point)) vertices)
              (list (cons 340 (entity-handle-id note))
                    (cons 211 (list 1.0d0 0.0d0 0.0d0)) (cons 210 (list 0.0d0 0.0d0 1.0d0))
                    (cons 212 (list 0.0d0 0.0d0 0.0d0)) (cons 213 (list 0.0d0 0.0d0 0.0d0))))))
