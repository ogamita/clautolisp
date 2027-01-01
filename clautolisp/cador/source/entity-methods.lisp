(in-package #:clautolisp.cador)

;;;; The ActiveX methods of the entities (activex-emulation-2, slice 5): Mirror, Mirror3D,
;;;; Rotate3D, ScaleEntity, TransformBy, Offset, ArrayPolar, ArrayRectangular, Explode,
;;;; GetXData, SetXData, GetExtensionDictionary, Highlight. What each product answers was
;;;; measured 2026-12-23 in GUI AutoCAD 2022, BricsCAD V25.2 and V27.1
;;;; (probes/sunset/probe-activex-step2g.lsp, step2h, step2i).

(defun %entity-vla (host entity) (%handle->vla host (entity-handle-id entity)))

(defun %entities-variant (host entities)
  "The array of the ENTITIES a method made; an empty VARIANT when there are none."
  (if entities
      (%wrap-com-objects (mapcar (lambda (entity) (%entity-vla host entity)) entities))
      (%com-variant :empty nil)))

(defun %entity-type (entity) (string-upcase (%data-type-string (entity-handle-data entity))))

;;; --- Transformations ------------------------------------------------------------------
;;;
;;; AutoCAD refuses what has no meaning; BricsCAD computes something all the same.

(defun %entity-mirror-method (host entity p1 p2)
  (let ((p1 (%point-argument p1 "Mirror")) (p2 (%point-argument p2 "Mirror")))
    (when (and (%same-point-p p1 p2) (not (%bricscad-p)))
      (%invalid-argument "Mirror" "line: the points coincide"))
    (%entity-vla host (%copy-moved host entity
                                   (%reflection p1 (list (- (second p1) (second p2))
                                                         (- (first p2) (first p1)) 0.0d0))
                                   :mirror-text (%mirror-text-p host)))))

(defun %entity-mirror-3d (host entity p1 p2 p3)
  (let* ((method "Mirror3D") (p1 (%point-argument p1 method))
         (normal (%cross-product (%v- (%point-argument p2 method) p1)
                                 (%v- (%point-argument p3 method) p1))))
    (when (< (%vlen normal) 1d-12)
      (unless (%bricscad-p) (%invalid-argument method "plane: the points are on a line")))
    (%entity-vla host (%copy-moved host entity (%reflection p1 normal)
                                   ;; BricsCAD: whatever MIRRTEXT is, but for an MTEXT
                                   :mirror-text (if (and (%bricscad-p) (not (eq :mtext (entity-handle-kind entity))))
                                                    :upside-down
                                                    (%mirror-text-p host))))))

(defun %entity-rotate-3d-method (host entity p1 p2 angle)
  (let* ((method "Rotate3D") (p1 (%point-argument p1 method)) (p2 (%point-argument p2 method))
         (angle (%number-argument angle method)))
    (when (and (%same-point-p p1 p2) (not (%bricscad-p)))
      (%invalid-argument method "axis: the points coincide"))
    (%move-entity host entity (%rotation p1 (%v- p2 p1) angle))
    nil))

(defun %entity-scale-method (host entity base factor)
  (let ((base (%point-argument base "ScaleEntity"))
        (factor (%number-argument factor "ScaleEntity")))
    (unless (or (plusp factor) (%bricscad-p))
      (%invalid-argument "ScaleEntity" "scale factor"))
    (%move-entity host entity (%scaling base factor))
    nil))

(defun %matrix-argument (value method)
  "The rows of a matrix argument, what VLAX-TMATRIX gives."
  (let ((items (and (typep value '(or clautolisp.autolisp-runtime:autolisp-variant
                                   clautolisp.autolisp-runtime:autolisp-safearray))
                    (%com-list value))))
    (when (and (= 4 (length items)) (every #'consp items))
      (setf items (apply #'append items)))
    (unless (and (= 16 (length items)) (every #'realp items))
      (%invalid-argument method "matrix: use vlax-tmatrix"))
    (loop for row below 4 collect (subseq items (* 4 row) (* 4 (1+ row))))))

(defun %entity-transform-by (host entity matrix)
  (multiple-value-bind (motion similar) (%matrix-motion (%matrix-argument matrix "TransformBy"))
    (cond (similar (%move-entity host entity motion))
          ((and (not (%bricscad-p)) (string/= "POINT" (%entity-type entity)))
           (%automation-error
            "Automation Error. TransformBy: the matrix does not scale uniformly"))
          ;; BricsCAD applies it to what is nothing but points, and leaves the others
          ((member (%entity-type entity) '("LINE" "POINT" "3DFACE") :test #'string=)
           (%move-entity host entity motion))))
  nil)

;;; --- Arrays -------------------------------------------------------------------------------

(defun %entity-array-polar (host entity count fill center)
  "The copies only. The angle between two: AutoCAD divides a full turn by COUNT."
  (let* ((method "ArrayPolar") (count (%com-plain count)) (fill (%number-argument fill method))
         (center (%point-argument center method)))
    (unless (and (integerp count) (plusp count)) (%invalid-argument method "number of objects"))
    (when (and (zerop fill) (not (%bricscad-p))) (%invalid-argument method "angle"))
    (let ((step (if (and (not (%bricscad-p)) (< (abs (- (abs fill) (* 2 pi))) 1d-9))
                    (/ fill count)
                    (/ fill (max 1 (1- count))))))
      (%entities-variant
       host
       (loop for i from 1 below count
             collect (%copy-moved host entity
                                  (%rotation center '(0.0d0 0.0d0 1.0d0) (* i step))))))))

;;; --- Offset -----------------------------------------------------------------------------

(defstruct (span (:conc-name span-))
  "A piece of a polyline from P to Q: straight, or an arc of RADIUS about CENTER, SIGN 1
when it goes counter-clockwise. VERTEX is the group of its first point."
  p q center (radius 0.0d0) (sign 0) vertex)

(defun %make-span (p q bulge vertex)
  (if (zerop bulge)
      (make-span :p p :q q :vertex vertex)
      (let* ((chord (%v- q p)) (half (/ (%vlen chord) 2)) (sweep (* 4 (atan bulge)))
             (radius (/ half (abs (sin (/ sweep 2)))))
             (center (%v+ (%v* 0.5d0 (%v+ p q))
                          (%v* (/ half (tan (/ sweep 2))) (%left-of (%vunit chord))))))
        (make-span :p p :q q :center center :radius radius :sign (if (plusp bulge) 1 -1)
                   :vertex vertex))))

(defun %span-bulge (span)
  (if (span-center span)
      (flet ((angle (p) (%angle-of (%v- p (span-center span)))))
        (let ((sweep (mod (* (span-sign span) (- (angle (span-q span)) (angle (span-p span))))
                          (* 2 pi))))
          (* (span-sign span) (tan (/ sweep 4)))))
      0.0d0))

(defun %offset-span (span distance)
  "SPAN moved by DISTANCE to its right, or NIL when nothing is left of it."
  (let ((new (copy-span span)))
    (if (span-center span)
        (let ((radius (+ (span-radius span) (* (span-sign span) distance))))
          (when (> radius 1d-9)
            (flet ((out (p) (%v+ (span-center span)
                                 (%v* (/ radius (span-radius span))
                                      (%v- p (span-center span))))))
              (setf (span-radius new) radius (span-p new) (out (span-p span))
                    (span-q new) (out (span-q span)))
              new)))
        (let ((side (%v* (- distance)
                         (%left-of (%vunit (%v- (span-q span) (span-p span)))))))
          (setf (span-p new) (%v+ (span-p span) side) (span-q new) (%v+ (span-q span) side))
          new))))

(defun %span-crossings (a b)
  "The points the spans A and B have in common, extended without end. Touching is not
crossing on AutoCAD."
  (flet ((line-circle (line circle)
           (let* ((u (%vunit (%v- (span-q line) (span-p line))))
                  (to (%v- (span-center circle) (span-p line)))
                  (along (%dot-product to u))
                  (foot (%v+ (span-p line) (%v* along u)))
                  (left (- (expt (span-radius circle) 2)
                           (expt (%vlen (%v- (span-center circle) foot)) 2))))
             (when (> left (if (%bricscad-p) -1d-9 1d-9))
               (let ((half (%v* (if (< left 1d-9) 0.0d0 (sqrt left)) u)))
                 (list (%v+ foot half) (%v- foot half)))))))
    (cond ((and (span-center a) (span-center b))
           (let* ((between (%v- (span-center b) (span-center a))) (d (%vlen between)))
             (when (> d 1d-9)
               (let* ((ra (span-radius a)) (rb (span-radius b))
                      (along (/ (+ (* d d) (* ra ra) (- (* rb rb))) (* 2 d)))
                      (left (- (* ra ra) (* along along))))
                 (when (> left (if (%bricscad-p) -1d-9 1d-9))
                   (let* ((u (%vunit between))
                          (foot (%v+ (span-center a) (%v* along u)))
                          (half (%v* (if (< left 1d-9) 0.0d0 (sqrt left)) (%left-of u))))
                     (list (%v+ foot half) (%v- foot half))))))))
          ((span-center a) (line-circle b a))
          ((span-center b) (line-circle a b))
          (t (let* ((u (%v- (span-q a) (span-p a))) (v (%v- (span-q b) (span-p b)))
                    (den (- (* (first u) (second v)) (* (second u) (first v)))))
               (when (> (abs den) 1d-12)
                 (let* ((to (%v- (span-p b) (span-p a)))
                        (k (/ (- (* (first to) (second v)) (* (second to) (first v))) den)))
                   (list (%v+ (span-p a) (%v* k u))))))))))

(defun %join-spans (old new closed)
  "Make the spans NEW, moved from OLD, meet where their lines and circles do. Between two
that have no point in common goes an arc about the corner. The list of all of them."
  (loop for (a . more) on new
        for from in old
        for b = (or (first more) (and closed (first new)))
        collect a
        when (and b (>= (%vlen (%v- (span-q a) (span-p b))) 1d-9))
          append (let ((points (%span-crossings a b)) (corner (span-q from)))
                   (if points
                       (let ((point (reduce (lambda (x y)
                                              (if (< (%vlen (%v- y corner)) (%vlen (%v- x corner)))
                                                  y x))
                                            points)))
                         (setf (span-q a) point (span-p b) point)
                         '())
                       (list (%corner-span corner (span-q a) (span-p b) (span-vertex b)))))))

(defun %corner-span (center p q vertex)
  "The arc from P to Q about CENTER, the shorter way."
  (let ((turn (- (* (- (first p) (first center)) (- (second q) (second center)))
                 (* (- (second p) (second center)) (- (first q) (first center))))))
    (make-span :p p :q q :center center :radius (%vlen (%v- p center)) :vertex vertex
               :sign (if (minusp turn) -1 1))))

(defun %span-kept-p (old new)
  "Whether NEW still goes the way OLD does."
  (if (span-center old)
      (<= (abs (- (* 4 (atan (abs (%span-bulge new)))) (* 4 (atan (abs (%span-bulge old))))))
          pi)
      (plusp (%dot-product (%v- (span-q new) (span-p new)) (%v- (span-q old) (span-p old))))))

(defun %offset-spans (spans distance closed)
  "The SPANS of a polyline, moved by DISTANCE to the right and joined; those that vanish
are left out. NIL when nothing is left."
  (loop
    (let* ((pairs (loop for span in spans
                        for new = (%offset-span span distance)
                        when new collect (cons span new)))
           (old (mapcar #'car pairs)) (new (mapcar #'cdr pairs)))
      (when (or (null new) (and closed (< (length new) 2))) (return nil))
      (let* ((joined (%join-spans old new closed))
             (kept (loop for a in old for b in new when (%span-kept-p a b) collect a)))
        (cond ((= (length kept) (length spans)) (return joined))
              ((< (length kept) (if closed 3 1)) (return nil))
              (t (setf spans kept)))))))

(defun %polyline-spans (vertices closed)
  "The spans between the VERTICES, (POINT BULGE WHAT)."
  (loop for ((p bulge what) (q)) on (if closed (append vertices (list (first vertices))) vertices)
        while q
        unless (< (%vlen (%v- p q)) 1d-12)
          collect (%make-span p q bulge what)))

(defun %split-lwpolyline (data)
  "(values HEAD VERTICES TAIL) of the groups of an LWPOLYLINE; a vertex is its groups."
  (let* ((from (member 10 data :key #'car))
         (tail (loop for rest on from
                     unless (member (car (first rest)) '(10 40 41 42 91)) return rest))
         (vertices '()))
    (dolist (pair (ldiff from tail))
      (if (eql 10 (car pair)) (push (list pair) vertices) (push pair (first vertices))))
    (values (ldiff data from) (mapcar #'reverse (nreverse vertices)) tail)))

(defun %polyline-vertices (host entity)
  (remove :vertex (%entity-parts host entity) :key #'entity-handle-kind :test-not #'eq))

(defun %polyline-parts (host entity)
  "The groups of each vertex of ENTITY, of either kind of polyline: those of the curve that
was fitted to it."
  (if (string= "LWPOLYLINE" (%entity-type entity))
      (nth-value 1 (%split-lwpolyline (entity-handle-data entity)))
      (let ((splined (integerp (%polyline-curve (entity-handle-data entity)))))
        (loop for vertex in (%polyline-vertices host entity)
              for data = (entity-handle-data vertex)
              unless (and splined (%flag-value data 70 16)) collect data))))

(defun %offset-polyline (host entity distance)
  "A new polyline at DISTANCE on the right of ENTITY, or NIL."
  (let* ((data (entity-handle-data entity)) (closed (logtest 1 (%group data 70 0)))
         (light (string= "LWPOLYLINE" (%entity-type entity)))
         (parts (%polyline-parts host entity))
         (spans (%offset-spans
                 (%polyline-spans (loop for part in parts
                                        for index from 0
                                        collect (list (%xy (%group part 10))
                                                      (%num (%group part 42 0.0d0)) index))
                                  closed)
                 distance closed)))
    (when spans
      (let* ((places (append (loop for span in spans
                                   collect (list (span-vertex span) (span-p span) (%span-bulge span)))
                             (unless closed
                               (list (list (1- (length parts)) (span-q (first (last spans)))
                                           (%num (%group (first (last parts)) 42 0.0d0)))))))
             (new (%clone-entity-with-run host entity :signal nil)))
        (flet ((moved (part point bulge)
                 (let ((z (cddr (%group part 10))))
                   (setf part (%put-group part 10 (append point z)))
                   (if (or (%group part 42) (/= 0 bulge)) (%put-group part 42 bulge) part))))
          (if light
              (multiple-value-bind (head vertices tail)
                  (%split-lwpolyline (entity-handle-data new))
                (setf (entity-handle-data new)
                      (append (%map-groups (lambda (code value) (declare (ignore value))
                                             (case code (90 (length places))))
                                           head)
                              (loop for (index point bulge) in places
                                    append (moved (nth index vertices) point bulge))
                              tail)))
              ;; there may be more vertices, or less: they are made again
              (let ((vertices (mapcar #'copy-tree (%polyline-parts host new))) (data (entity-handle-data new)))
                (%set-polyline-run
                 host new
                 (loop for (index point bulge) in places
                       ;; the curve is there, not what it was fitted to
                       collect (%put-group (moved (nth index vertices) point bulge) 70 0)))
                (when (%polyline-curve data)
                  (setf (entity-handle-data new)
                        (%put-groups data 70 (logandc2 (%group data 70 0) 6) 75 0))))))
        (%signal-entity-appended new entity)
        new))))

(defparameter *offset-types*
  '("LINE" "XLINE" "CIRCLE" "ARC" "LWPOLYLINE" "POLYLINE" "ELLIPSE" "SPLINE"))

(defun %entity-offset (host entity distance)
  "Offset(Distance): a positive one goes to the left of a line, makes a circle or an arc
bigger, and goes to the right along a polyline."
  (let ((distance (%number-argument distance "Offset")))
    ;; probe-odd-method-arguments.lsp, 2026-12-30
    (when (and (zerop distance) (eq :lwpolyline (entity-handle-kind entity)))
      (%report-member "a distance of 0 for the Offset of a polyline" "an error" "another at its place")
      (unless (%bricscad-p) (%invalid-argument "Offset" "distance")))
    (%entities-variant host (%offset-entities host entity distance))))

(defun %offset-entities (host entity distance &optional side)
  "The new entities at DISTANCE from ENTITY, signed as for %ENTITY-OFFSET; with SIDE a curve's is one to the right."
  (let ((type (%entity-type entity)) (data (entity-handle-data entity)))
    (flet ((fail (why) (%automation-error "Automation Error. Offset: ~A" why))
           (with (&rest changes)
             (let ((new (%clone-entity-with-run host entity :signal nil)))
               (loop for (code value) on changes by #'cddr
                     do (setf (entity-handle-data new)
                              (%put-group (entity-handle-data new) code value)))
               (%signal-entity-appended new entity)
               new))
           (beside (point direction)
             (%v+ (%3d point) (%spatial (%v* distance (%left-of (%vunit (%flat direction))))))))
      (when (and (zerop distance) (%bricscad-p)) (fail "the distance is 0"))
      (cond ((string= type "LINE")
             (let* ((p (%group data 10)) (q (%group data 11)) (direction (%v- (%3d q) (%3d p))))
               (list (with 10 (beside p direction) 11 (beside q direction)))))
            ((string= type "XLINE") (list (with 10 (beside (%group data 10) (%group data 11)))))
            ((member type '("CIRCLE" "ARC") :test #'string=)
             (let ((radius (+ (%num (%group data 40)) distance)))
               (if (> radius 1d-9) (list (with 40 radius)) (fail "nothing is left"))))
            ((member type '("LWPOLYLINE" "POLYLINE") :test #'string=)
             (list (or (%offset-polyline host entity distance) (fail "nothing is left"))))
            (t (loop for groups in (or (%offset-curve host entity distance side) (fail "nothing is left"))
                     for new = (clautolisp.drawing:add-entity (cador-active-drawing host) groups
                                                              :block (entity-handle-block entity))
                     do (%signal-entity-appended new)
                     collect new))))))

;;; --- Extended data and extension dictionary ------------------------------------------

(defun %xdata-groups (entity) (%data-xdata-groups (entity-handle-data entity)))

(defun %data-xdata-groups (data) (cdr (find-if #'xdata-cell-p data)))

(defun %entity-get-xdata (host entity application)
  (declare (ignore host))
  (%get-xdata (entity-handle-data entity) application))

(defun %get-xdata (data application)
  "GetXData(AppName, Types, Values): the two arrays; those of every application for \"\"."
  (let* ((name (%string-argument application))
         (pairs (loop for (key . more) in (%data-xdata-groups data)
                      when (or (string= name "") (string-equal name key))
                        append (cons (cons 1001 key) more))))
    (if (null pairs)
        (list nil nil)
        (list (%com-array :short (mapcar #'car pairs))
              (%com-array :variant (loop for (code . value) in pairs
                                         collect (%group-variant code value)))))))

(defun %entity-set-xdata (host entity types values)
  (setf (entity-handle-data entity) (%data-with-xdata host (entity-handle-data entity) types values))
  (%signal-entity-changed entity :modified t)
  nil)

(defun %xdata-value-of-type (host code value)
  "VALUE for SetXData as the group CODE of extended data holds it, :NONE when it is left out, :DROP when the whole of its application is
(probe-odd-method-arguments-9.lsp, 2027-01-01)."
  (let ((plain (%com-plain value)))
    (flet ((refuse () (%automation-error "Automation Error. SetXData: the group ~D cannot hold ~S." code value))
           (report (given autocad bricscad) (funcall '%report-member (format nil "~A in SetXData" given) autocad bricscad))
           (number () (let ((read (if (stringp plain) (ignore-errors (%xrecord-value-of-type 40 plain)) plain))) (and (realp read) read)))
           (whole (number bits)
             (let ((least (- (expt 2 (1- bits)))) (integer (if (%bricscad-p) (truncate number) (round number))))
               (cond ((<= least integer (- -1 least)) integer)
                     ((%bricscad-p) (+ least (mod (- integer least) (expt 2 bits))))))))
      (case code
        ((1000 1002 1003 1004 1005)
         (let ((text (cond ((stringp plain) plain) ((%bricscad-p) "") ((realp plain) (%xrecord-value-of-type 1 plain)) (t (%string-argument value)))))
           (case code
             (1002 (cond ((member text '("{" "}") :test #'string=) text)
                         (t (report "a group 1002 that is no brace" "is left out" "is an opening brace") (if (%bricscad-p) "{" :none))))
             (1003 (cond ((cador-find-table-record host :layer text) text)
                         (t (report "a layer that is not there" "an error" "the data of the application go") (if (%bricscad-p) :drop (refuse)))))
             (1005 (if (and (<= 1 (length text) 16) (every (lambda (c) (digit-char-p c 16)) text)) text "0"))
             (t text))))
        ((1070 1071)
         (unless (typep plain (if (= code 1070) '(signed-byte 16) '(signed-byte 32)))
           (report "what is no integer of its size" "is converted, or is an error" "has its fraction cut off and wraps around; a text is 0"))
         (cond ((and (%bricscad-p) (stringp plain)) 0)
               ((number) (or (whole (number) (if (= code 1070) 16 32)) (refuse)))
               (t (%xrecord-value code value))))
        ((1040 1041 1042)
         (cond ((not (stringp plain)) (%xrecord-value code value))
               (t (report "a text for a real" "is converted, or is an error" "is 0.0")
                  (if (%bricscad-p) 0.0d0 (coerce (or (number) (refuse)) 'double-float)))))
        (t (if (<= 1000 code 1071) (%xrecord-value code value) (refuse)))))))

(defun %data-with-xdata (host data types values)
  "DATA after SetXData(Types, Values): the data of each application named by a 1001 replace those it
has; none after the name removes them. An unknown application is registered."
  (let* ((method "SetXData")
         (codes (mapcar #'%com-plain (%com-list types))) (values (%com-list values))
         (groups '()))
    ;; AutoCAD leaves the types without a value
    (when (and values (< (length values) (length codes)) (eq :autocad (%current-product))) (setf codes (subseq codes 0 (length values))))
    (unless (and codes (= (length codes) (length values)) (every #'integerp codes)
                 (eql 1001 (first codes)))
      (%invalid-argument method "types and values: the first type is 1001"))
    (loop for code in codes
          for value in values
          do (if (= code 1001)
                 (push (list (%string-argument value)) groups)
                 (let ((taken (%xdata-value-of-type host code value)))
                   (case taken
                     (:none nil)
                     ;; the whole of this application goes
                     (:drop (push :drop (rest (first groups))))
                     (t (push (cons code taken) (rest (first groups))))))))
    (setf groups (mapcar (lambda (group) (if (member :drop (rest group)) (list (first group)) group)) groups))
    (setf groups (loop for (name . pairs) in (nreverse groups)
                       collect (cons name (reverse pairs))))
    (dolist (group groups)
      (unless (cador-find-table-record host :appid (first group))
        (%add-record host :appid (first group) (list (cons 70 0)))))
    (let ((present (copy-list (%data-xdata-groups data))))
      (loop for (name . pairs) in groups
            for old = (assoc name present :test #'string-equal)
            do (setf present
                     (cond ((null pairs) (remove old present :test #'eq))
                           (old (substitute (cons (car old) pairs) old present :test #'eq))
                           (t (append present (list (cons name pairs)))))))
      (append (remove-if #'xdata-cell-p data) (and present (list (cons -3 present)))))))

(defun %entity-extension-dictionary (host entity)
  "The handle of the extension dictionary of ENTITY, or NIL."
  (let ((handle (loop for (pair next) on (entity-handle-data entity)
                      when (equal pair '(102 . "{ACAD_XDICTIONARY")) return (cdr next))))
    (and handle (%live-handle-p host handle) handle)))

(defun %new-extension-dictionary (host owner)
  "The handle of a new dictionary for the object OWNER, a handle."
  (entity-handle-id
   (clautolisp.drawing:add-entity
    (cador-active-drawing host)
    (list (cons 0 "DICTIONARY") (cons 330 owner) (cons 100 "AcDbDictionary") (cons 280 1) (cons 281 1))
    :object-p t)))

(defun %ensure-entity-dictionary (host entity)
  "The handle of the extension dictionary of ENTITY, made if there is none."
  (or (%entity-extension-dictionary host entity)
      (let ((handle (%new-extension-dictionary host (entity-handle-id entity)))
            (data (loop for rest on (entity-handle-data entity)
                        if (equal (first rest) '(102 . "{ACAD_XDICTIONARY"))
                          do (setf rest (cddr rest))
                        else collect (first rest))))
        (setf (entity-handle-data entity)
              (append (list (first data) (cons 102 "{ACAD_XDICTIONARY") (cons 360 handle) (cons 102 "}"))
                      (rest data)))
        (%note-entity-modified entity)
        handle)))

;;; A copy of an entity has a copy of its extension dictionary, with all that is in it
;;; (probe-image-and-clip-2.lsp).

(defun %copied-object (host handle owner)
  "The handle of a copy of the object HANDLE, for the object OWNER; a dictionary goes with its entries."
  (when (equal "FIELD" (%group (entity-handle-data (safe-find-entity (cador-active-drawing host) handle)) 0))
    (return-from %copied-object (funcall '%copy-field host handle owner)))
  (let* ((drawing (cador-active-drawing host)) (object (safe-find-entity drawing handle))
         (dictionaryp (eq :dictionary (entity-handle-kind object)))
         (data (loop for pair in (%without-reactor (copy-tree (entity-handle-data object)))
                     for code = (and (consp pair) (car pair))
                     if (eql code 330) collect (cons 330 owner)
                       else unless (or (member code '(-1 5)) (and dictionaryp (member code '(3 350 360)))) collect pair))
         (new (entity-handle-id (clautolisp.drawing:add-entity drawing data :object-p t))))
    (when dictionaryp
      (loop for (key . member) in (%dictionary-entries host handle)
            do (clautolisp.drawing:dictionary-add-entry drawing new key (%copied-object host member new))))
    new))

(defun %own-extension-dictionary (host copy)
  "Give COPY, that has the extension dictionary of another entity, a copy of that."
  (when (eq :acad_table (entity-handle-kind copy)) (funcall '%copy-table-fields host copy))
  (let ((shared (loop for (pair next) on (entity-handle-data copy)
                      when (equal pair '(102 . "{ACAD_XDICTIONARY")) return next)))
    (when shared
      (if (%live-handle-p host (cdr shared))
          (setf (cdr shared) (%copied-object host (cdr shared) (entity-handle-id copy)))
          (setf (entity-handle-data copy)
                (loop with data = (entity-handle-data copy)
                      with from = (member '(102 . "{ACAD_XDICTIONARY") data :test #'equal)
                      return (append (ldiff data from) (nthcdr 3 from))))))))

(defun %object-extension-dictionary (host object)
  "The handle of the extension dictionary of the entity or record OBJECT is, or NIL."
  (let ((entity (%resolve-backing-entity host object)))
    (if entity
        (%entity-extension-dictionary host entity)
        (let* ((id (%object-handle host object)) (handle (and id (%extension-dictionary-handle host id))))
          (and handle (%live-handle-p host handle) handle)))))

(defun %get-extension-dictionary (host object)
  "GetExtensionDictionary: the dictionary, made if there is none."
  (let ((entity (%resolve-backing-entity host object)))
    (%handle->vla
     host
     (cond (entity (%ensure-entity-dictionary host entity))
           ((%object-extension-dictionary host object))
           (t (let ((id (%object-handle host object)))
                (setf (gethash id (%cador-extension-dictionaries host)) (%new-extension-dictionary host id))))))))

(defun %forget-extension-dictionary (host handle)
  "The extension dictionary HANDLE is erased: its owner has none any more."
  (let* ((drawing (cador-active-drawing host))
         (dictionary (safe-find-entity drawing handle))
         (owner-handle (and dictionary (%group (entity-handle-data dictionary) 330)))
         (owner (and (stringp owner-handle) (safe-find-entity drawing owner-handle))))
    (when owner
      (let* ((data (entity-handle-data owner))
             (from (loop for rest on data
                         when (and (equal (first rest) '(102 . "{ACAD_XDICTIONARY"))
                                   (equalp (cdr (second rest)) handle))
                           return rest)))
        (when from
          (setf (entity-handle-data owner) (append (ldiff data from) (nthcdr 3 from))))))))

(defun %extension-dictionary-method-p (host object name)
  (and (string-equal name "GetExtensionDictionary") (%persistent-object-p object) (%object-handle host object) t))

;;; --- ArrayRectangular ---------------------------------------------------------------

(defun %entity-array-rectangular (host entity rows columns levels row-step column-step level-step)
  "The copies only. AutoCAD makes them level by level and column by column, BricsCAD row by
row with the levels of a place one after the other."
  (let* ((method "ArrayRectangular")
         (counts (mapcar #'%com-plain (list rows columns levels)))
         (steps (mapcar (lambda (step) (%number-argument step method))
                        (list row-step column-step level-step)))
)
    (unless (every (lambda (count) (and (integerp count) (plusp count))) counts)
      (%invalid-argument method "number of rows, columns or levels"))
    (destructuring-bind (row-count column-count level-count) counts
      ;; measured on AutoCAD: one row, two columns and two levels give the levels only
      (when (and (= row-count 1) (> level-count 1) (not (%bricscad-p))) (setf column-count 1))
      (let* ((places
               (if (%bricscad-p)
                   (loop for row below row-count
                         append (loop for column below column-count
                                      append (loop for level below level-count
                                                   collect (list column row level))))
                   (loop for level below level-count
                         append (loop for column below column-count
                                      append (loop for row below row-count
                                                   collect (list column row level))))))
             (copies (loop for (column row level) in (rest places)
                           collect (%copy-moved host entity
                                                (%translation (* column (second steps))
                                                              (* row (first steps))
                                                              (* level (third steps)))))))
        (if (or copies (%bricscad-p))
            (%entities-variant host copies)
            (%wrap-com-objects '()))))))

;;; --- Explode ------------------------------------------------------------------------------

(defun %insert-motion (host data)
  "What the INSERT whose groups are DATA does to the entities of its block, and whether it
scales alike in every direction."
  (let* ((axes (%plane-axes (%3d (%group data 210 '(0 0 1)))))
         (angle (%num (%group data 50 0.0d0))) (c (cos angle)) (s (sin angle))
         (x (%num (%group data 41 1.0d0))) (y (%num (%group data 42 1.0d0)))
         (z (%num (%group data 43 1.0d0)))
         (record (cador-find-table-record host :block-record (%group data 2)))
         (base (or (and record (%group (%record-table-data host record) 10)) '(0 0 0)))
         (at (%plane->world axes (%3d (%group data 10 '(0 0 0)))))
         ;; the images of the three axes of the block
         (columns (list (%tidy (%plane->world axes (list c s 0.0d0)))
                        (%tidy (%plane->world axes (list (- s) c 0.0d0)))
                        (third axes))))
    (values (make-motion :linear (apply #'mapcar (lambda (a b d) (list (* x a) (* y b) (* z d)))
                                        columns)
                         :base (%3d base) :target at :scale (abs x) :mirrored (minusp (* x y z)))
            (and (< (abs (- (abs x) (abs y))) 1d-9) (< (abs (- (abs x) (abs z))) 1d-9)))))

(defun %squeezed-circle (data motion)
  "The ELLIPSE that a CIRCLE or an ARC becomes when MOTION does not scale alike."
  (let* ((axes (%plane-axes (%3d (%group data 210 '(0 0 1)))))
         (radius (%num (%group data 40)))
         (from (%num (%group data 50 0.0d0))) (to (%num (%group data 51 (* 2 pi))))
         (u (%move-vector motion (%v* radius (first axes))))
         (v (%move-vector motion (%v* radius (second axes))))
         ;; the point of the angle T is U cos T + V sin T: the longest one
         (turn (* 0.5d0 (atan (* 2 (%dot-product u v)) (- (%dot-product u u) (%dot-product v v)))))
         (major (%v+ (%v* (cos turn) u) (%v* (sin turn) v)))
         (minor (%v- (%v* (cos turn) v) (%v* (sin turn) u)))
         (sweep (let ((sweep (mod (- to from) (* 2 pi)))) (if (< sweep 1d-9) (* 2 pi) sweep)))
         (start (mod (- from turn) (* 2 pi))))
    (append (list (cons 0 "ELLIPSE"))
            (remove-if (lambda (pair) (member (car pair) '(0 5 330 100 10 39 40 50 51 210))) data)
            (list (cons 10 (%move-point motion (%plane->world axes (%3d (%group data 10)))))
                  (cons 11 (%tidy-vector major))
                  (cons 210 (%tidy (%vunit (%cross-product major minor))))
                  (cons 40 (/ (%vlen minor) (%vlen major)))
                  (cons 41 start) (cons 42 (+ start sweep))))))

(defun %tidy-vector (vector)
  (mapcar (lambda (x) (if (< (abs x) (* 1d-15 (%vlen vector))) 0.0d0 x)) vector))

(defun %explode-insert (host entity &key command)
  "The entities of the block of the INSERT ENTITY, where it shows them. What is on the
layer 0 or has the properties of the block takes those of the insert. AutoCAD's method does nothing with
one of several scales. The COMMAND EXPLODE does, and leaves what is by block so."
  (let* ((data (entity-handle-data entity)) (name (%group data 2)) (array (funcall '%grid-of-insert host entity)))
    (when (and array command) (return-from %explode-insert (funcall '%array-parts host entity)))
    (multiple-value-bind (motion similar) (%insert-motion host data)
      (let ((parts (loop for handle in (%block-entity-handles host name)
                         for part = (cador-find-entity-by-handle host handle)
                         when part collect part)))
        (unless (or similar command (%bricscad-p)) (return-from %explode-insert '()))
        (let ((new (loop for part in parts
                         collect (%exploded-part host entity part motion similar (or command array)))))
          (funcall '%hatch-copies host (mapcar #'cons parts new))
          (when command (funcall '%parts-of-center host entity new))
          new)))))

(defun %exploded-part (host insert part motion similar &optional command)
  (let* ((squeezed (and (not similar)
                        (member (%entity-type part) '("CIRCLE" "ARC") :test #'string=)))
         (new (if squeezed
                  (clautolisp.drawing:add-entity
                   (cador-active-drawing host) (%squeezed-circle (entity-handle-data part) motion)
                   :block (entity-handle-block insert))
                  (%clone-entity-with-run host part :signal nil
                                                    :block (entity-handle-block insert)))))
    (unless squeezed
      (let ((*pending-modified-entities* '())) (%move-entity host new motion :mirror-text (or (not command) (%mirror-text-p host))))
      (unless similar (%squeeze-text new insert)))
    (unless command (%inherit-from-insert new insert))
    (%signal-entity-appended new)
    new))

(defun %squeeze-text (entity insert)
  "A text whose INSERT has two scales takes the height of one and the width of the other."
  (let* ((from (entity-handle-data insert)) (data (entity-handle-data entity))
         (x (abs (%num (%group from 41 1.0d0)))) (y (abs (%num (%group from 42 1.0d0)))))
    (when (and (member (entity-handle-kind entity) '(:text :attdef)) (plusp x) (plusp y))
      (setf (entity-handle-data entity)
            (%put-group (%put-group data 40 (* (/ y x) (%num (%group data 40 1.0d0))))
                        41 (* (/ x y) (%num (%group data 41 1.0d0))))))))

(defun %inherit-from-insert (entity insert)
  "ENTITY, a part of INSERT, takes what it has \"by block\"; one on the layer 0 stays there."
  (let ((from (entity-handle-data insert)) (data (entity-handle-data entity)))
    (loop for (code block-value) in '((62 0) (6 "ByBlock") (370 -2))
          when (equalp block-value (%group data code))
            do (setf data (if (%group from code)
                              (%put-group data code (%group from code))
                              (remove code data :key (lambda (pair) (and (consp pair) (car pair)))))))
    (setf (entity-handle-data entity) data)))

(defun %explode-polyline (host entity)
  "The LINE and ARC entities a polyline is made of."
  (let* ((data (entity-handle-data entity)) (closed (logtest 1 (%group data 70 0)))
         (light (string= "LWPOLYLINE" (%entity-type entity)))
         (parts (%polyline-parts host entity))
         (flat (or light (not (logtest (+ 8 16 64) (%group data 70 0)))))
         (elevation (%num (if light (%group data 38 0.0d0) (third (%3d (%group data 10 '(0 0 0)))))))
         (normal (%3d (%group data 210 '(0 0 1)))) (axes (%plane-axes normal)))
    (loop for ((p) (q)) on (mapcar #'list (if closed (append parts (list (first parts))) parts))
          while q
          for bulge = (%num (%group p 42 0.0d0))
          collect
          (let ((groups
                  (if flat
                      (%span-entity-data entity (%xy (%group p 10)) (%xy (%group q 10)) bulge elevation)
                      (append (%span-entity-data entity '(0.0d0 0.0d0) '(1.0d0 0.0d0) 0.0d0 0.0d0)))))
            (cond ((not flat)
                   (setf groups (%put-group (%put-group groups 10 (%3d (%group p 10)))
                                            11 (%3d (%group q 10)))))
                  ((equal normal '(0.0d0 0.0d0 1.0d0)))
                  ((zerop bulge)
                   (setf groups (%map-groups (lambda (code value)
                                               (case code ((10 11) (%plane->world axes value))))
                                             groups)))
                  (t (setf groups (%put-normal groups normal))))
            (let ((new (clautolisp.drawing:add-entity (cador-active-drawing host) groups
                                                      :block (entity-handle-block entity))))
              (%signal-entity-appended new)
              new)))))

(defun %minsert-p (entity)
  (let ((data (entity-handle-data entity)))
    (or (< 1 (%group data 70 1)) (< 1 (%group data 71 1)))))

(defun %entity-explode (host entity)
  (cond ((string= "REGION" (%entity-type entity)) (funcall '%region-explode host entity))
        ((string/= "INSERT" (%entity-type entity))
         (%entities-variant host (%explode-polyline host entity)))
        ((and (%minsert-p entity) (%bricscad-p)) (%wrap-com-point '() :variant))
        ((%minsert-p entity)
         (%automation-error "Automation Error. Explode: a rectangular array of blocks"))
        (t (%wrap-com-objects (mapcar (lambda (part) (%entity-vla host part))
                                      (%explode-insert host entity))))))

;;; --- The table ------------------------------------------------------------------------------

(defparameter *entity-methods*
  `(("Mirror" 2 %entity-mirror-method)
    ("Mirror3D" 3 %entity-mirror-3d)
    ("Rotate3D" 3 %entity-rotate-3d-method)
    ("ScaleEntity" 2 %entity-scale-method)
    ("TransformBy" 1 %entity-transform-by)
    ("ArrayPolar" 3 %entity-array-polar)
    ("ArrayRectangular" 6 %entity-array-rectangular)
    ("Offset" 1 %entity-offset ,*offset-types*)
    ("Explode" 0 %entity-explode ("LWPOLYLINE" "POLYLINE" "INSERT" "REGION"))
    ("Boolean" 2 %entity-boolean ("REGION" "3DSOLID"))
    ("SliceSolid" 4 %slice-solid ("3DSOLID")) ("SectionSolid" 3 %section-solid ("3DSOLID"))
    ("CheckInterference" 2 %check-interference ("3DSOLID"))
    ("GetXData" 1 %entity-get-xdata)
    ("SetXData" 2 %entity-set-xdata)
    ("Highlight" 1 ,(lambda (host entity on) (declare (ignore host entity on)) nil)))
  "(METHOD ARGUMENTS FUNCTION TYPES): FUNCTION takes the host, the entity and the
ARGUMENTS; TYPES are those that have the method, all of them when there are none.")

(defun %entity-method (entity name)
  "The row of the method NAME of ENTITY in *ENTITY-METHODS* or *ENTITY-PART-METHODS*, or NIL."
  (or (%whole-entity-method entity name) (%entity-part-method entity name)))

(defun %whole-entity-method (entity name)
  (let ((row (assoc name *entity-methods* :test #'string-equal)))
    (and row
         (or (null (fourth row)) (member (%entity-type entity) (fourth row) :test #'string=))
         ;; a polyline in space has no Offset
         (not (and (string-equal name "Offset") (eq :polyline (entity-handle-kind entity))
                   (logtest (+ 8 16 64) (%group (entity-handle-data entity) 70 0))))
         row)))

(defun %call-entity-method (host entity row args)
  (destructuring-bind (name count function &rest types) row
    (declare (ignore types))
    (unless (or (null count) (= count (length args)))
      (%automation-error "Automation Error. ~A expects ~D argument~:P, got ~D." name count
                         (length args)))
    (apply function host entity args)))
