;;;; section-geometry.lisp -- GenerateSectionGeometry of a section plane: the curves where it cuts a solid, their hatches, and
;;;; what is behind it and before it, in the plane. Measured in AutoCAD 2022, BricsCAD V25.2 and V27.1:
;;;; probes/sunset/probe-sections-2.lsp and -6.lsp.

(in-package #:clautolisp.cador)

;;; --- What is behind the section -------------------------------------------------------------------------------------------

;; The section and what is behind it make a prism: up to the ends of the drawing for a plane, up to the corners behind the line
;; for a boundary, between the heights too for a volume. What a solid has in the prism shows; its faces in the front of the
;; prism are where the section cuts it.

(defun %section-fronts (data)
  "The parts (FROM TO) of the line of a section that cut, those that go like the first one, and as second value the others."
  (let ((along (nth-value 1 (%section-frame data))) (cuts '()) (jogs '()))
    (loop for (from to) on (%section-points data 11)
          while to
          do (let* ((way (%v- to from)) (length (%vlen way)))
               (when (> length 1d-9)
                 (let ((straight (abs (/ (%dot-product along way) length))))
                   (cond ((> straight (- 1 1d-9)) (push (list from to) cuts))
                         ((< straight 1d-9) (push (list from to) jogs))
                         (t (%automation-error "Automation Error. GenerateSectionGeometry: clautolisp does not cut along a line that turns yet")))))))
    (values (nreverse cuts) (nreverse jogs))))

(defun %section-prism (data reach)
  "The faces of the prism of the section DATA; REACH is farther than what it is to cut."
  (multiple-value-bind (up along view) (%section-frame data)
    (let* ((line (%section-points data 11)) (state (%group data 90)) (bounded (member state '(2 4)))
           (corners (if bounded
                        (append line (%section-points data 12))
                        (let ((first (%v- (first line) (%v* reach along))) (last (%v+ (first (last line)) (%v* reach along))))
                          (append (list first) (butlast (rest line)) (list last)
                                  (list (%v+ last (%v* (* 2 reach) view)) (%v+ first (%v* (* 2 reach) view)))))))
           (corners (loop for (one two) on (append corners (list (first corners)))
                          when (and two (> (%vlen (%v- two one)) 1d-9)) collect one))
           (area (let ((from (first corners)))
                   (loop for (one two) on (rest corners) while two
                         sum (%dot-product up (%cross-product (%v- one from) (%v- two from))))))
           (corners (if (minusp area) (reverse corners) corners))
           (above (if (eql 4 state) (%num (%group data 40)) reach)) (below (if (eql 4 state) (%num (%group data 41)) reach)))
      (flet ((at (height) (mapcar (lambda (point) (%v+ point (%v* height up))) corners)))
        (%between-polygons (at (- below)) (at above))))))

(defun %faces-in-plane (faces outside point)
  "Those of FACES that are flat, look to OUTSIDE and are in the plane through POINT."
  (remove-if-not (lambda (face)
                   (and (eq :plane (sface-kind face)) (< (%vlen (%v- (sface-axis face) outside)) 1d-6)
                        (< (abs (%dot-product outside (%v- (sface-centre face) point))) (* 10 +region-gap+))))
                 faces))

;;; --- In the plane ---------------------------------------------------------------------------------------------------------

(defun %flat-edge-pieces (from middle to)
  "The lines that an arc seen from its side makes: it goes from FROM to TO by the points MIDDLE, where it turns back."
  (loop for (one two) on (append (list from) middle (list to))
        when (and two (> (%vlen (%v- two one)) 1d-7)) collect (%line-redge one two)))

(defun %projected-edges (edge origin normal)
  "The edges that EDGE makes in the plane through ORIGIN, seen along NORMAL."
  (flet ((flat (vector) (%v- vector (%v* (%dot-product normal vector) normal))))
    (flet ((down (point) (%v+ origin (flat (%v- point origin)))))
      (if (null (redge-centre edge))
          (%flat-edge-pieces (down (redge-from edge)) '() (down (redge-to edge)))
          (let* ((one (flat (redge-major edge))) (two (flat (%redge-minor edge))) (centre (down (redge-centre edge)))
                 (start (redge-start edge)) (sweep (redge-sweep edge)) (across (%cross-product one two)))
            (if (< (%vlen across) (* 1d-9 (%dot-product (redge-major edge) (redge-major edge))))
                ;; from its side
                (let* ((way (if (> (%vlen one) (%vlen two)) one two))
                       (turn (atan (%dot-product way two) (%dot-product way one)))
                       (turns (loop for angle from (+ turn (* pi (floor (- start turn) pi))) by pi
                                    until (>= angle (- (+ start sweep) 1d-9)) when (> angle (+ start 1d-9)) collect angle)))
                  (%flat-edge-pieces (down (redge-from edge)) (mapcar (lambda (angle) (down (%redge-on edge angle))) turns)
                                     (down (redge-to edge))))
                (let* ((angle (/ (atan (* 2 (%dot-product one two)) (- (%dot-product one one) (%dot-product two two))) 2))
                       (major (%v+ (%v* (cos angle) one) (%v* (sin angle) two))) (minor (%v- (%v* (cos angle) two) (%v* (sin angle) one)))
                       (start (- start angle)))
                  (when (< (+ (%vlen major) 1d-9) (%vlen minor))
                    (psetf major minor minor (%v* -1 major))
                    (decf start (/ pi 2)))
                  (list (%conic-redge centre major (min 1.0d0 (/ (%vlen minor) (%vlen major))) (%vunit across) start sweep)))))))))

(defun %pieces-on (edge part)
  "The parts of EDGE, a line where a round face turns away, that are on the solid PART; the point PART's inside is told from is
a little to the side that INSIDE gives."
  (destructuring-bind (edge inside) edge
    (let* ((steps 48) (on (loop for step below steps
                                for at = (/ (+ step 1/2) steps) for point = (%redge-at edge at)
                                collect (%in-solid-p part (%v+ point (%v* 1d-5 (funcall inside point)))))))
      (flet ((limit (out in)
               ;; between a part of the way that is out and one that is in
               (loop repeat 40
                     do (let* ((middle (/ (+ out in) 2)) (point (%redge-at edge middle)))
                          (if (%in-solid-p part (%v+ point (%v* 1d-5 (funcall inside point)))) (setf in middle) (setf out middle)))
                     finally (return (coerce in 'double-float)))))
        (cond ((every #'identity on) (list edge))
              (t (loop with begin = (and (first on) 0)
                       for (now next) on on for step from 0
                       for here = (/ (+ step 1/2) steps) for there = (/ (+ step 3/2) steps)
                       when (and next (not now)) do (setf begin (limit here there))
                       when (and now (or (not next)))
                         collect (%redge-part edge begin (if (nthcdr (1+ step) on) (limit there here) 1)))))))))

(defun %section-outlines (faces view)
  "The edges where the round faces of the solid FACES turn away from who looks along VIEW."
  (let ((found '()))
    (dolist (face faces)
      (let ((axis (sface-axis face)) (centre (sface-centre face)))
        (flet ((note (edge inside) (setf found (append found (%pieces-on (list edge inside) faces)))))
          (cond
            ((and (eq :round (sface-kind face)) (< (abs (sface-ring face)) 1d-9))
             (note (%circle-of centre view (abs (sface-radius face)))
                   (lambda (point) (%v* (signum (sface-radius face)) (%vunit (%v- centre point))))))
            ((and (eq :cone (sface-kind face)) (%circular-p face))
             (let* ((one (%vunit (sface-major face))) (two (%cross-product axis one)) (size (%vlen (sface-major face)))
                    (a (%dot-product one view)) (b (%dot-product two view)) (across (sqrt (+ (* a a) (* b b))))
                    (heights (mapcar (lambda (point) (%dot-product axis (%v- point centre))) (%sface-box-points face))))
               (when (> across 1d-9)
                 (let ((cosine (/ (* (sface-sine face) (%dot-product axis view)) (* (sface-cosine face) across))))
                   (when (< (abs cosine) (- 1 1d-9))
                     (dolist (angle (list (+ (atan b a) (acos cosine)) (- (atan b a) (acos cosine))))
                       (let ((out (%v+ (%v* (cos angle) one) (%v* (sin angle) two))) (slope (* size (%cone-slope face))))
                         (flet ((at (height) (%v+ (%v+ centre (%v* height axis)) (%v* (+ size (* height slope)) out))))
                           (note (%line-redge (at (reduce #'min heights)) (at (reduce #'max heights)))
                                 (lambda (point) (declare (ignore point)) (%v* (- (signum (sface-cosine face))) out)))))))))))))))
    ;; two faces of one surface have the same ones
    (remove-duplicates found :test #'%same-edge-p :from-end t)))

(defun %same-edge-p (one two)
  (flet ((near (a b) (< (%vlen (%v- a b)) 1d-6)))
    (cond ((and (null (redge-centre one)) (null (redge-centre two)))
           (or (and (near (redge-from one) (redge-from two)) (near (redge-to one) (redge-to two)))
               (and (near (redge-from one) (redge-to two)) (near (redge-to one) (redge-from two)))))
          ((and (redge-centre one) (redge-centre two))
           (and (near (redge-centre one) (redge-centre two)) (near (%redge-at one 1/2) (%redge-at two 1/2))
                (< (abs (- (redge-sweep one) (redge-sweep two))) 1d-6)
                (or (and (%whole-redge-p one) (< (abs (- (%vlen (redge-major one)) (%vlen (redge-major two)))) 1d-6))
                    (near (redge-from one) (redge-from two)) (near (redge-from one) (redge-to two)))))
          ((and (%whole-redge-p one) (%whole-redge-p two))
           (and (near (redge-centre one) (redge-centre two)) (< (abs (- (%vlen (redge-major one)) (%vlen (redge-major two)))) 1d-6))))))

(defun %uncovered (edge drawn)
  "The parts of the line EDGE that no line of DRAWN covers."
  (let* ((from (redge-from edge)) (way (%v- (redge-to edge) from)) (length (%vlen way)) (unit (%vunit way)) (left (list (list 0 length))))
    (dolist (other drawn)
      (unless (redge-centre other)
        (flet ((place (point)
                 (let ((at (%dot-product unit (%v- point from)))) (and (< (%vlen (%v- point (%v+ from (%v* at unit)))) 1d-6) at))))
          (let ((one (place (redge-from other))) (two (place (redge-to other))))
            (when (and one two)
              (let ((low (min one two)) (high (max one two)))
                (setf left (loop for (a b) in left
                                 when (> (- (min b low) a) 1d-6) collect (list a (min b low))
                                 when (> (- b (max a high)) 1d-6) collect (list (max a high) b)))))))))
    (if (equal left (list (list 0 length)))
        (list edge)
        (loop for (a b) in left collect (%line-redge (%v+ from (%v* a unit)) (%v+ from (%v* b unit)))))))

(defun %section-seen-edges (faces first origin normal view)
  "The edges in the plane of all those of the solid FACES, once each. Those of the faces FIRST come before the others. AutoCAD
draws no line twice, not even a part of one."
  (let ((drawn '()))
    (flet ((draw (edges)
             (dolist (edge edges)
               (dolist (flat (%projected-edges edge origin normal))
                 (cond ((and (null (redge-centre flat)) (not (%bricscad-p))) (setf drawn (append drawn (%uncovered flat drawn))))
                       ((not (member flat drawn :test #'%same-edge-p)) (setf drawn (append drawn (list flat)))))))))
      (flet ((edges-of (some) (loop for face in some append (loop for loop in (sface-loops face) unless (%point-loop-p loop) append loop))))
        (draw (edges-of first))
        (draw (edges-of (set-difference faces first)))
        (draw (%section-outlines faces view))))
    drawn))

;;; --- The entities ---------------------------------------------------------------------------------------------------------

(defun %drawn-as (host data geometry)
  "The groups DATA of an entity with the layer, the linetype, the colour, the scale and the lineweight of GEOMETRY."
  (let* ((layer (%group geometry 8)) (type (%group geometry 6)) (colour (%group geometry 62)) (scale (%num (%group geometry 40 1.0d0)))
         (weight (%group geometry 370 -1))
         (look (append (list (cons 8 (if (and (string/= "" layer) (cador-find-table-record host :layer layer)) layer "0")))
                       (when (and (string/= "" type) (not (string-equal "ByLayer" type)) (cador-find-table-record host :ltype type))
                         (list (cons 6 type)))
                       (when (and colour (/= 256 colour)) (list (cons 62 colour)))
                       (unless (= 1 scale) (list (cons 48 scale)))
                       (unless (member weight '(-1 -3)) (list (cons 370 weight)))))
         (data (remove-if (lambda (pair) (or (eql 8 (car pair)) (equal pair '(100 . "AcDbEntity")))) data)))
    (append (list (first data) (cons 100 "AcDbEntity")) look (rest data))))

(defun %hatch-edge-groups (edge normal)
  "The groups of EDGE in a hatch with NORMAL."
  (let* ((axes (%plane-axes normal)) (edge (if (redge-turned edge) (%reversed-redge edge) edge)))
    (flet ((flat (point) (let ((point (%world->plane axes point))) (list (first point) (second point) 0.0d0))))
      (if (null (redge-centre edge))
          (list (cons 72 1) (cons 10 (flat (redge-from edge))) (cons 11 (flat (redge-to edge))))
          (let* ((left (plusp (%dot-product normal (redge-axis edge)))) (circle (< (abs (- 1 (redge-ratio edge))) 1d-12))
                 (major (flat (redge-major edge)))
                 ;; the angles of an arc count from the x axis, those of an ellipse from its own; clockwise the other way round
                 (turn (if circle (if left (atan (second major) (first major)) (- (atan (second major) (first major)))) 0.0d0))
                 (start (if (%whole-redge-p edge) 0.0d0 (mod (+ turn (redge-start edge)) +turn+))))
            (append (list (cons 72 (if circle 2 3)) (cons 10 (flat (redge-centre edge))))
                    (if circle (list (cons 40 (%vlen major))) (list (cons 11 major) (cons 40 (redge-ratio edge))))
                    (list (cons 50 start) (cons 51 (+ start (redge-sweep edge))) (cons 73 (if left 1 0)))))))))

(defun %section-hatch (host loops origin normal geometry)
  "The groups of the hatch inside LOOPS, edges in the plane through ORIGIN."
  (let* ((name (%group geometry 2)) (name (if (string= "" name) "SOLID" name))
         (data (%add-pattern-hatch host 1 name nil)) (tail (member 75 data :key #'car))
         (solid (string-equal "SOLID" name)))
    (%drawn-as host
               (append (loop for (code . value) in (ldiff data tail)
                             collect (cons code (case code (10 (list 0.0d0 0.0d0 (%dot-product normal origin))) (210 normal) (91 (length loops)) (t value))))
                       (loop for loop in loops for flags = 1 then 0
                             append (append (list (cons 92 flags) (cons 93 (length loop)))
                                            (loop for edge in loop append (%hatch-edge-groups edge normal))
                                            (list (cons 97 0))))
                       (if (or solid (not (%bricscad-p))) tail (mapcar (lambda (pair) (if (eql 76 (car pair)) (cons 76 1) pair)) tail)))
               (remove 6 geometry :key #'car))))

(defun %section-of-solid (host data faces type)
  "(BOUNDARY FILL BACKGROUND FOREGROUND TANGENCY), lists of groups of entities: what GenerateSectionGeometry makes of the solid of
FACES with the settings TYPE."
  (multiple-value-bind (up along view) (%section-frame data)
    (multiple-value-bind (cuts jogs) (%section-fronts data)
      (let* ((origin (first (%section-points data 11))) (normal (%cross-product up along))
             (points (append (mapcan #'%sface-box-points (copy-list faces)) (%section-points data 11)))
             (reach (+ 10 (* 2 (loop for point in points maximize (%vlen (%v- point origin))))))
             (prism (%section-prism data reach)) (behind (%combined-solids faces prism :intersect)))
        (labels ((shown (bit) (%section-geometry type bit))
                 (visible (bit) (logtest 1 (%group (shown bit) 92)))
                 (curve (edge geometry &optional upright)
                   (let ((groups (%redge-groups edge normal)))
                     (%drawn-as host (if (and upright (null (redge-centre edge)) (not (%bricscad-p))) (%put-group groups 210 normal) groups) geometry)))
                 (flat (loops) (mapcar (lambda (loop) (loop for edge in loop append (%projected-edges edge origin normal))) loops))
                 (cut-faces (part)
                   (remove-duplicates (loop for (from) in cuts append (%faces-in-plane part (%v* -1 view) from)) :from-end t))
                 ;; what AutoCAD draws of a face at a jog, seen from its side: lines without a length too
                 (jog-lines (face)
                   (let ((up (sface-axis face)))
                     (flet ((down (point) (%v- point (%v* (%dot-product normal (%v- point origin)) normal))))
                       (loop for loop in (sface-loops face)
                             append (loop for edge in loop
                                          unless (redge-centre edge)
                                            collect (%drawn-as host (%put-group (%redge-groups (%line-redge (down (redge-from edge)) (down (redge-to edge))) up)
                                                                                210 up)
                                                               (shown 1)))))))
                 (look (part first bit)
                   (cond ((null part) '())
                         ((eql 4 (stype-kind type)) (list (%drawn-as host (%solid-data host part) (shown bit))))
                         (t (mapcar (lambda (edge) (curve edge (shown bit))) (%section-seen-edges part first origin normal view))))))
          (let* ((cut (cut-faces behind))
                 (loops (mapcar (lambda (face) (flat (mapcar #'%reversed-loop (sface-loops face)))) cut))
                 (sides (unless (%bricscad-p)
                          (remove-duplicates (loop for (from) in jogs
                                                   append (%faces-in-plane behind along from)
                                                   append (%faces-in-plane behind (%v* -1 along) from))
                                             :from-end t))))
            (when sides (%report-member "GenerateSectionGeometry of a section with a jog" "the sides of the jog are drawn too" "they are not"))
            (list (append (loop for face in loops append (loop for loop in face append (loop for edge in loop collect (curve edge (shown 1) t))))
                          (loop for face in sides append (jog-lines face)))
                  (when (visible 2) (loop for face in loops collect (%section-hatch host face origin normal (shown 2))))
                  (when (or (visible 4) (eql 4 (stype-kind type))) (look behind cut 4))
                  (when (visible 8)
                    (let ((before (%combined-solids faces prism :subtract))) (look before '() 8)))
                  '())))))))

(defun %array-of-value (value)
  "The array of a variant VALUE, as a variable gets it."
  (let ((content (and (typep value 'clautolisp.autolisp-runtime:autolisp-variant) (clautolisp.autolisp-runtime:autolisp-variant-value value))))
    (cond ((and (consp content) (eq :array (car content))) (cdr content)) (content) (t value))))

(defun %generate-section-geometry (host entity object)
  "GenerateSectionGeometry(pEntity, pIntersectionBoundaryObjs, pIntersectionFillObjs, pBackgroundObjects, pForegroundObjects,
pCurveTangencyObjects)."
  (let* ((method "GenerateSectionGeometry") (data (entity-handle-data entity)) (other (%other-entity host object method))
         (settings (%object-of host (%group data 360)))
         (type (%section-type-of (entity-handle-data settings) (%group (entity-handle-data settings) 90 2)))
         (faces (if (%solid-p other)
                    (%faces-of-solid-or-error other method)
                    (progn (when (%region-p other) (%automation-error "Automation Error. ~A: clautolisp does not cut a region yet" method))
                           (%automation-error "Automation Error. ~A: the parameter is incorrect: an entity that is no solid" method)))))
    (loop for groups in (with-known-meetings-in-method ("GenerateSectionGeometry") (%section-of-solid host data faces type))
          collect (let ((made (loop for new in groups collect (nth-value 0 (%host-add-entity host new 'add-entity (entity-handle-block entity))))))
                    ;; the variables of the program get arrays, not variants
                    (%array-of-value (%wrap-com-objects (mapcar (lambda (new) (%entity-vla host new)) made)))))))

(push '("GenerateSectionGeometry" 1 %generate-section-geometry :sectionobject) *entity-part-methods*)
