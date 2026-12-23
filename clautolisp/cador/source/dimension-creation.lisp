;;;; dimension-creation.lisp -- the AddDim... methods of a block, the model space or the
;;;; paper space (activex-emulation-2, slice 4), and the table of all the Add... methods.
;;;; Measured in AutoCAD 2022, BricsCAD V25.2 and V27.1:
;;;; probes/sunset/probe-activex-step2e.lsp and -step2f.lsp.

(in-package #:clautolisp.cador)

;;; --- What a dimension shows -------------------------------------------------------

(defstruct (dimension-look (:conc-name look-))
  "What the block of a dimension draws: LINES ((P Q)...), ARCS ((CENTER RADIUS A0 A1)...),
ARROWS ((TIP DIRECTION)...), and TEXT in the middle of AT, turned by ANGLE."
  (lines '()) (arcs '()) (arrows '()) (text "") (at (list 0.0d0 0.0d0 0.0d0)) (angle 0.0d0))

(defun %flat (point) (list (first point) (second point)))

(defun %spatial (point &optional (z 0.0d0)) (list (first point) (second point) z))

(defun %direction (angle) (list (cos angle) (sin angle)))

(defun %left-of (direction) (list (- (second direction)) (first direction)))

(defun %angle-of (vector) (mod (atan (second vector) (first vector)) (* 2 pi)))

(defun %readable-angle (angle)
  "ANGLE, or the opposite one, so that a text is not upside down."
  (let ((a (mod angle pi))) (if (> a (+ (/ pi 2) 1d-9)) (+ a pi) a)))

(defun %dimension-number (host value)
  "VALUE as a dimension text: DIMDEC decimals, DIMDSEP, DIMZIN 8 (no trailing zeros)."
  (let* ((digits (%sysvar-value host "DIMDEC" 2))
         (zeros (%sysvar-value host "DIMZIN" 8))
         (separator (%sysvar-value host "DIMDSEP" "."))
         (text (format nil "~,vF" digits value)))
    (when (and (integerp zeros) (logtest 8 zeros) (find #\. text))
      (setf text (string-right-trim "0" text)))
    (setf text (string-right-trim "." text))
    (when (or (string= text "") (char= #\. (char text 0)))
      (setf text (concatenate 'string "0" text)))
    (substitute (cond ((and (stringp separator) (plusp (length separator))) (char separator 0))
                      ((and (integerp separator) (plusp separator)) (code-char separator))
                      (t #\.))
                #\. text)))

(defun %dimension-text-extents (host text)
  (%mtext-extents text (%dimension-variable host "DIMTXT" 2.5d0)))

(defun %text-above (host text)
  "The distance from a line to the middle of the TEXT over it, 0 when DIMTAD puts it in the
line."
  (if (eql 0 (%sysvar-value host "DIMTAD" 1))
      0.0d0
      (+ (%dimension-variable host "DIMGAP" 0.625d0)
         (/ (nth-value 1 (%dimension-text-extents host text)) 2))))

(defun %text-beyond (host text)
  "The distance from the end of a line to the middle of the TEXT after it."
  (+ (%dimension-variable host "DIMGAP" 0.625d0)
     (/ (values (%dimension-text-extents host text)) 2)))

;;; --- The block of a dimension -------------------------------------------------------

(defun %dimension-block-name (host)
  (loop for n from 1
        for name = (format nil "*D~D" n)
        unless (cador-find-table-record host :block-record name) return name))

(defun %new-dimension-block (host)
  "An empty anonymous block; its name."
  (let ((name (%dimension-block-name host)))
    (cador-add-table-record
     host (make-symbol-table-record
           :kind :block-record :name name
           :data (list (cons 0 "BLOCK") (cons 2 name) (cons 70 1)
                       (cons 10 (list 0.0d0 0.0d0 0.0d0)))))
    (clautolisp.drawing:add-block (cador-active-drawing host) name
                                  (list (cons 0 "BLOCK") (cons 2 name) (cons 70 1)
                                        (cons 10 (list 0.0d0 0.0d0 0.0d0))))
    name))

(defun %dimension-block-entities (host name)
  (loop for handle in (%block-entity-handles host name)
        collect (cador-find-entity-by-handle host handle)))

(defun %copy-dimension-block (host entity)
  "Give the dimension ENTITY, a copy, a block of its own."
  (let ((old (%entity-group-value entity 2)))
    (when (and (stringp old) (cador-find-table-record host :block-record old))
      (let ((new (%new-dimension-block host)))
        (dolist (part (%dimension-block-entities host old))
          (clautolisp.drawing:add-entity (cador-active-drawing host)
                                         (copy-tree (entity-handle-data part)) :block new))
        (setf (entity-handle-data entity) (%put-group (entity-handle-data entity) 2 new))))))

(defun %draw-dimension (host name look)
  "Draw LOOK in the block NAME, instead of what is in it; NAME."
  (dolist (part (%dimension-block-entities host name))
    (setf (entity-handle-deleted-p part) t))
  (let ((size (%dimension-variable host "DIMASZ" 2.5d0)))
    (flet ((draw (type marker &rest groups)
             ;; quietly: the reactors hear of the dimension, not of its picture
             (clautolisp.drawing:add-entity
              (cador-active-drawing host)
              (append (list (cons 0 type) (cons 100 "AcDbEntity") (cons 8 "0") (cons 62 0)
                            (cons 100 marker))
                      groups)
              :block name)))
      (loop for (p q) in (look-lines look)
            unless (< (%vlen (%v- p q)) 1d-10)
              do (draw "LINE" "AcDbLine" (cons 10 (%spatial p)) (cons 11 (%spatial q))))
      (loop for (center radius a0 a1) in (look-arcs look)
            do (draw "ARC" "AcDbCircle" (cons 10 (%spatial center)) (cons 40 radius)
                     (cons 100 "AcDbArc") (cons 50 a0) (cons 51 a1)))
      (loop for (tip direction) in (look-arrows look)
            for back = (%v- tip (%v* size direction))
            for side = (%v* (/ size 6) (%left-of direction))
            do (draw "SOLID" "AcDbTrace" (cons 10 (%spatial (%v+ back side)))
                     (cons 11 (%spatial (%v- back side))) (cons 12 (%spatial tip))
                     (cons 13 (%spatial tip))))
      (draw "MTEXT" "AcDbMText" (cons 10 (copy-list (look-at look)))
            (cons 40 (%dimension-variable host "DIMTXT" 2.5d0)) (cons 41 0.0d0) (cons 71 5)
            (cons 72 1) (cons 1 (look-text look)) (cons 7 "Standard")
            ;; DIMTIH: always horizontal
            (cons 11 (if (eql 1 (%sysvar-value host "DIMTIH" 0))
                         (list 1.0d0 0.0d0 0.0d0)
                         (%spatial (%direction (look-angle look)))))))
    name))

;;; --- The entity --------------------------------------------------------------------

(defvar *redrawn-dimension-block* nil
  "The name of the block to draw a dimension in, when it is there already.")

(defun %dimension-groups (host look marker flags measure &key (at-10 nil) (at-13 nil) (at-14 nil)
                                                           (at-15 nil) (at-16 nil) (angle 0.0d0)
                                                           (type "DIMENSION") more)
  "The groups of a dimension of the class MARKER, whose block draws LOOK."
  (let ((zero (list 0.0d0 0.0d0 0.0d0)))
    (flet ((at (code point) (cons code (copy-list (or point zero)))))
      (append (%entity-head host type "AcDbDimension")
              (list (cons 280 0) (cons 2 (%draw-dimension host
                                               (or *redrawn-dimension-block*
                                                   (%new-dimension-block host))
                                               look))
                    (at 10 at-10) (at 11 (look-at look)) (at 12 nil) (cons 70 flags) (cons 1 "")
                    (cons 71 5) (cons 72 1) (cons 41 1.0d0) (cons 42 measure) (cons 73 0)
                    (cons 74 0) (cons 75 0) (cons 52 0.0d0) (cons 53 0.0d0) (cons 54 0.0d0)
                    (cons 51 0.0d0) (cons 210 (list 0.0d0 0.0d0 1.0d0))
                    (cons 3 (or (%sysvar-value host "DIMSTYLE" nil) "Standard"))
                    (cons 100 marker) (at 13 at-13) (at 14 at-14) (at 15 at-15))
              (if (string= type "DIMENSION")
                  (list* (at 16 at-16) (cons 40 0.0d0) (cons 50 angle) more)
                  (append (list (cons 70 0) (cons 40 0.0d0) (cons 41 0.0d0) (cons 71 0)
                                (at 16 nil) (at 17 nil))
                          more))))))

(defun %linear-look (host from to angle line-point text)
  "(values LOOK END) of a dimension between FROM and TO, its line at ANGLE through LINE-POINT;
END is where the line meets the extension of TO."
  (let* ((u (%direction angle)) (n (%left-of u))
         (dot (lambda (a b) (reduce #'+ (mapcar #'* a b))))
         (height (funcall dot (%flat line-point) n)))
    (flet ((foot (p) (%v+ (%v* (funcall dot p u) u) (%v* height n)))
           (extension (p foot)
             (let ((away (%v- foot p)))
               (if (< (%vlen away) 1d-10)
                   (list p p)
                   (let ((d (%vunit away)))
                     (list (%v+ p (%v* (%dimension-variable host "DIMEXO" 0.625d0) d))
                           (%v+ foot (%v* (%dimension-variable host "DIMEXE" 1.25d0) d))))))))
      (let* ((a (foot (%flat from))) (b (foot (%flat to)))
             (reading (%readable-angle angle))
             (middle (%v* 0.5d0 (%v+ a b)))
             (toward (if (< (%vlen (%v- b a)) 1d-10) u (%vunit (%v- b a)))))
        (values (make-dimension-look
                 :lines (list (extension (%flat from) a) (extension (%flat to) b) (list a b))
                 :arrows (list (list a (%v* -1 toward)) (list b toward))
                 :text text :angle reading
                 :at (%spatial (%v+ middle (%v* (%text-above host text)
                                                (%left-of (%direction reading))))
                               (third line-point)))
                (%spatial b (third line-point)))))))

(defun %add-dim-aligned (host owner from to text-point)
  (declare (ignore owner))
  (let* ((method "AddDimAligned")
         (from (%point-argument from method)) (to (%point-argument to method))
         (length (%vlen (%v- to from)))
         (angle (if (< length 1d-10) 0.0d0 (%angle-of (%v- to from)))))
    (multiple-value-bind (look end)
        (%linear-look host from to angle (%point-argument text-point method)
                      (%dimension-number host length))
      (%dimension-groups host look "AcDbAlignedDimension" 33 length
                         :at-10 end :at-13 from :at-14 to))))

(defun %add-dim-rotated (host owner from to line-point angle)
  (declare (ignore owner))
  (let* ((method "AddDimRotated")
         (from (%point-argument from method)) (to (%point-argument to method))
         (angle (%number-argument angle method))
         (length (abs (reduce #'+ (mapcar #'* (%flat (%v- to from)) (%direction angle))))))
    (multiple-value-bind (look end)
        (%linear-look host from to angle (%point-argument line-point method)
                      (%dimension-number host length))
      (%dimension-groups host look "AcDbAlignedDimension" 32 length
                         :at-10 end :at-13 from :at-14 to :angle angle
                         :more (list (cons 100 "AcDbRotatedDimension"))))))

(defun %add-dim-ordinate (host owner point end x-axis)
  "The distance of POINT from the origin of the drawing, along x when X-AXIS is true."
  (declare (ignore owner))
  (let* ((method "AddDimOrdinate")
         (point (%point-argument point method)) (end (%point-argument end method))
         (x-p (%com-true-p x-axis))
         (measure (abs (if x-p (first point) (second point))))
         (text (%dimension-number host measure))
         (away (if x-p (- (second end) (second point)) (- (first end) (first point))))
         (beyond (* (if (minusp away) -1 1) (%text-beyond host text)))
         (above (%text-above host text)))
    (%dimension-groups
     host
     (make-dimension-look
      :lines (list (list (%flat point) (%flat end))) :text text
      :angle (if x-p (/ pi 2) 0.0d0)
      :at (if x-p
              (list (- (first end) above) (+ (second end) beyond) 0.0d0)
              (list (+ (first end) beyond) (+ (second end) above) 0.0d0)))
     "AcDbOrdinateDimension" (if x-p 102 38) measure :at-13 point :at-14 end)))

(defun %round-look (host center chord leader text over)
  "The look of a radius or a diameter: a line out of the circle at CHORD, the TEXT at the end
of LEADER, or after two arrows when it is shorter; OVER the line or in it."
  (let* ((radius (%vlen (%v- chord center)))
         (out (if (plusp radius) (%vunit (%v- chord center)) (list 1.0d0 0.0d0)))
         (arrows (* 2 (%dimension-variable host "DIMASZ" 2.5d0)))
         (reading (%readable-angle (%angle-of out)))
         (distance (if (< leader arrows) (+ arrows (%text-beyond host text)) leader))
         (middle (%v+ chord (%v* distance out))))
    (make-dimension-look
     :lines (list (list chord (%v+ chord (%v* (max arrows (if over distance leader)) out))))
     :arrows (list (list chord (%v* -1 out)))
     :text text :angle reading
     :at (%spatial (if over
                       (%v+ middle (%v* (%text-above host text) (%left-of (%direction reading))))
                       middle)))))

(defun %add-dim-radial (host owner center chord leader)
  (declare (ignore owner))
  (let* ((method "AddDimRadial")
         (center (%point-argument center method)) (chord (%point-argument chord method))
         (leader (%number-argument leader method)) (radius (%vlen (%v- chord center)))
         (text (concatenate 'string "R" (%dimension-number host radius)))
         ;; a text that was given its place: BricsCAD for any leader
         (placed (if (%bricscad-p)
                     (plusp leader)
                     (>= leader (* 2 (%dimension-variable host "DIMASZ" 2.5d0))))))
    (%dimension-groups host (%round-look host (%flat center) (%flat chord) leader text (not placed))
                       "AcDbRadialDimension" (if placed 164 36) radius
                       :at-10 center :at-15 chord)))

(defun %add-dim-diametric (host owner chord far-chord leader)
  (declare (ignore owner))
  (let* ((method "AddDimDiametric")
         (chord (%point-argument chord method)) (far-chord (%point-argument far-chord method))
         (leader (%number-argument leader method)) (diameter (%vlen (%v- chord far-chord)))
         (text (format nil "~C~A" (code-char 216) (%dimension-number host diameter)))
         (placed (plusp leader)))
    (%dimension-groups host
                       (%round-look host (%v* 0.5d0 (%v+ (%flat chord) (%flat far-chord)))
                                    (%flat chord) leader text (not placed))
                       "AcDbDiametricDimension" (if placed 163 35) diameter
                       :at-10 far-chord :at-15 chord)))

;;; --- Angles ----------------------------------------------------------------------------

(defun %sector (angles at)
  "(values START SWEEP) of the sector between two neighbours of ANGLES in which the angle AT is."
  (let ((sorted (sort (mapcar (lambda (a) (mod a (* 2 pi))) angles) #'<)))
    (loop for (a b) on (append sorted (list (+ (first sorted) (* 2 pi))))
          while b
          when (or (<= a at b) (<= a (+ at (* 2 pi)) b))
            do (return (values a (- b a)))
          finally (return (values (first sorted) 0.0d0)))))

(defun %angular-look (host center ends start sweep radius text)
  (let* ((middle (+ start (/ sweep 2))) (stop (+ start sweep))
         (reading (%readable-angle (- middle (/ pi 2)))))
    (flet ((at (r a) (%v+ center (%v* r (%direction a)))))
      (make-dimension-look
       :lines (loop for end in ends for a in (list start stop)
                    collect (list end (at (+ radius (%dimension-variable host "DIMEXE" 1.25d0)) a)))
       :arcs (list (list (%spatial center) radius (mod start (* 2 pi)) (mod stop (* 2 pi))))
       :arrows (list (list (at radius start) (%direction (- start (/ pi 2))))
                     (list (at radius stop) (%direction (+ stop (/ pi 2)))))
       :text text :angle reading
       :at (%spatial (%v+ (at radius middle)
                          (%v* (%text-above host text) (%left-of (%direction reading)))))))))

(defun %angular-parts (host method center first-end second-end text-point rays arc)
  "(values GROUP-POINTS LOOK MEASURE POINT): what the angular dimensions share. The dimension
line goes through TEXT-POINT, in the sector of RAYS (2 or 4) that has it; POINT is a third
of the way on it."
  (let* ((center (%point-argument center method)) (a (%point-argument first-end method))
         (b (%point-argument second-end method)) (at (%point-argument text-point method))
         (c (%flat center)) (toward (%v- (%flat at) c)) (radius (%vlen toward))
         (first-angle (%angle-of (%v- (%flat a) c))) (second-angle (%angle-of (%v- (%flat b) c)))
         (angles (if (= rays 4)
                     (list first-angle second-angle (+ first-angle pi) (+ second-angle pi))
                     (list first-angle second-angle))))
    (when (zerop radius) (%invalid-argument method "text point"))
    (multiple-value-bind (start sweep) (%sector angles (%angle-of toward))
      (let* ((measure (if arc (* sweep (%vlen (%v- (%flat a) c))) sweep))
             (text (if arc
                       (%dimension-number host measure)
                       (format nil "~D~C" (round (/ (* sweep 180) pi)) (code-char 176))))
             (ends (if (< (abs (sin (/ (- first-angle start) 2))) 1d-9)
                       (list (%flat a) (%flat b))
                       (list (%flat b) (%flat a)))))
        (values (list center a b)
                (%angular-look host c ends start sweep radius text)
                measure
                (%spatial (%v+ c (%v* radius (%direction (+ start (/ sweep 3)))))))))))

(defun %add-dim-angular (host owner center first-end second-end text-point)
  "Between two lines: the text can be in any of the four sectors they make."
  (declare (ignore owner))
  (multiple-value-bind (points look measure point)
      (%angular-parts host "AddDimAngular" center first-end second-end text-point 4 nil)
    (destructuring-bind (center a b) points
      (%dimension-groups host look "AcDb2LineAngularDimension" 34 measure
                         :at-10 b :at-13 center :at-14 a :at-15 center :at-16 point))))

(defun %add-dim-3-point-angular (host owner center first-end second-end text-point)
  (declare (ignore owner))
  (multiple-value-bind (points look measure point)
      (%angular-parts host "AddDim3PointAngular" center first-end second-end text-point 2 nil)
    (destructuring-bind (center a b) points
      (%dimension-groups host look "AcDb3PointAngularDimension" 37 measure
                         :at-10 point :at-13 a :at-14 b :at-15 center))))

(defun %add-dim-arc (host owner center first-end second-end arc-point)
  (declare (ignore owner))
  (multiple-value-bind (points look measure point)
      (%angular-parts host "AddDimArc" center first-end second-end arc-point 2 t)
    (destructuring-bind (center a b) points
      (%dimension-groups host look "AcDbArcDimension" (if (%bricscad-p) 40 37) measure
                         :at-10 point :at-13 a :at-14 b :at-15 center :type "ARC_DIMENSION"
                         :more (and (not (%bricscad-p))
                                    (list (cons 18 (list 0.0d0 0.0d0 0.0d0)) (cons 42 0.0d0)
                                          (cons 50 0.0d0)))))))

;;; --- The Add... methods ------------------------------------------------------------------

(defparameter *creation-methods*
  `(("AddText" 3 3 %add-text)
    ("AddMText" 3 3 %add-mtext)
    ("AddPoint" 1 1 ,(lambda (host owner point)
                       (declare (ignore owner))
                       (append (%entity-head host "POINT" "AcDbPoint")
                               (list (cons 10 (%point-argument point "AddPoint"))))))
    ("AddPolyline" 1 1 ,(lambda (host owner points)
                          (%add-polyline-vertices
                           host owner (%points-argument points "AddPolyline") "AddPolyline")))
    ("Add3DPoly" 1 1 ,(lambda (host owner points)
                        (%add-polyline-vertices
                         host owner (%points-argument points "Add3DPoly") "Add3DPoly" :three-d t)))
    ("AddRay" 2 2 ,(lambda (host owner from to)
                     (declare (ignore owner))
                     (%add-half-line host "RAY" "AcDbRay" "AddRay" from to)))
    ("AddXline" 2 2 ,(lambda (host owner from to)
                       (declare (ignore owner))
                       (%add-half-line host "XLINE" "AcDbXline" "AddXline" from to)))
    ("AddEllipse" 3 3 %add-ellipse)
    ("AddSpline" 3 3 %add-spline)
    ("AddSolid" 4 4 ,(lambda (host owner &rest points)
                       (declare (ignore owner))
                       (%add-four-corners
                        host "SOLID"
                        (mapcar (lambda (point) (%point-argument point "AddSolid")) points))))
    ("AddTrace" 1 1 ,(lambda (host owner points)
                       (declare (ignore owner))
                       (%add-four-corners host "TRACE"
                                          (%points-argument points "AddTrace" :exactly 4))))
    ("Add3DFace" 4 4 ,(lambda (host owner &rest points)
                        (declare (ignore owner))
                        (append (%entity-head host "3DFACE" "AcDbFace")
                                (loop for code from 10 for point in points
                                      collect (cons code (%point-argument point "Add3DFace")))
                                (list (cons 70 0)))))
    ("AddShape" 4 4 %add-shape)
    ("AddMInsertBlock" 10 11 ,(lambda (host owner &rest args)
                                (apply #'%add-minsert-block host owner (subseq args 0 10))))
    ("AddHatch" 3 4 %add-hatch)
    ("AddLeader" 3 3 %add-leader)
    ("AddDimAligned" 3 3 %add-dim-aligned)
    ("AddDimRotated" 4 4 %add-dim-rotated)
    ("AddDimRadial" 3 3 %add-dim-radial)
    ("AddDimDiametric" 3 3 %add-dim-diametric)
    ("AddDimOrdinate" 3 3 %add-dim-ordinate)
    ("AddDimAngular" 4 4 %add-dim-angular)
    ("AddDim3PointAngular" 4 4 %add-dim-3-point-angular)
    ("AddDimArc" 4 4 %add-dim-arc))
  "(METHOD FEWEST MOST FUNCTION): FUNCTION takes the host, the block that owns the entity, and
the arguments, and returns the groups of the entity, or its ename when it made it.")

(defun %creation-method (host object name)
  "The function (HOST OBJECT ARGS) of the method NAME of OBJECT, which makes an entity in a
block or adds a loop to a hatch, or NIL."
  (let ((kind (cador-com-object-collection-kind object)))
    (if (and (consp kind) (eq :block-entities (car kind)))
        (let ((entry (assoc name *creation-methods* :test #'string-equal)))
          (and entry
               (destructuring-bind (method fewest most function) entry
                 (lambda (host object args)
                   (declare (ignore object))
                   (unless (<= fewest (length args) most)
                     (%invalid-argument method "number of arguments"))
                   (let* ((owner (%space-owner-name kind))
                          (made (apply function host owner args)))
                     (host-vlax-ename->vla-object
                      host (if (listp made) (%create-entity host owner made method) made)))))))
        (%hatch-method host object name))))
