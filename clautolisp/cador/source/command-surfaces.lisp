;;;; command-surfaces.lisp -- PLANESURF, CONVTOSURFACE, CONVTOSOLID and THICKEN.
;;;;
;;;; Measured on AutoCAD 2022, BricsCAD V25 and V27: probes/sunset/probe-surfaces-and-solids.lsp, -2 and -3. The surfaces are
;;;; bodies of faces with two sides; the one of a curve with a thickness also keeps the curve, as the bits it has in a DWG file.

(in-package #:clautolisp.cador)

(defparameter *surface-kinds* '(:surface :planesurface :extrudedsurface :revolvedsurface :sweptsurface :loftedsurface)
  "The surfaces whose faces are read; what else there may be has faces that are not known here.")

(defun %surface-p (entity) (and (member (entity-handle-kind entity) *surface-kinds*) t))

(defun %surface-data (host type faces &optional own)
  "The groups of a new surface of TYPE and FACES, OWN being what comes after those of every surface."
  (append (list (cons 0 type) (cons 100 "AcDbEntity") (cons 8 (%current-layer-name host)) (cons 100 "AcDbModelerGeometry")
                (cons 70 1))
          (clautolisp.drawing:acis-groups (%body-lines faces "double out"))
          (list (cons 290 1) (cons 2 (%region-guid)) (cons 100 "AcDbSurface") (cons 71 6) (cons 72 6))
          own))

(defun %faces-of-region (faces)
  (mapcar (lambda (face)
            (%plane-face (redge-from (first (first (rface-loops face)))) (rface-normal face) (rface-loops face))) faces))

(defun %with-look-of (source data)
  "DATA of a new entity with the layer and the look of SOURCE, from which it is made."
  (let ((look (loop for code in '(8 6 62 370 48 60 420 430 440) for value = (%group (entity-handle-data source) code)
                    ;; the 48 of these is another one
                    when (and value (not (and (eql code 48)
                                              (member (entity-handle-kind source) '(:extrudedsurface :sweptsurface))))) collect (cons code value))))
    (append (subseq data 0 2) look (remove 8 (nthcdr 2 data) :key #'car :count 1))))

(defun %put-converted (host source data)
  "Draw DATA in the place of SOURCE, which stays when DELOBJ is 0."
  (let ((new (%with-look-of source data)))
    (unless (eql 0 (%sysvar-value host "DELOBJ" 3)) (%erase-entity-and-run host source))
    ;; the points are of the world
    (let ((*command-ucs* nil)) (%command-entity host new))))

;;; --- the curve that a surface keeps -------------------------------------------------------------------------------------

(defun %bit-writer ()
  "(values WRITE BITS): WRITE takes a kind of field of a DWG file and its value; BITS gives all of them, the first one first."
  (let ((bits '()))
    (labels ((put (value count) (loop for at from (1- count) downto 0 do (push (ldb (byte 1 at) value) bits)))
             (bytes (value count) (loop for at below count do (put (ldb (byte 8 (* 8 at)) value) 8)))
             (field (kind value)
               (ecase kind
                 (:double (bytes (clautolisp.drawing:double->bits (%num value)) 8))
                 (:real (let ((value (%num value)))
                          (cond ((= value 0) (put 2 2)) ((= value 1) (put 1 2)) (t (put 0 2) (field :double value)))))
                 (:point (dolist (x (%3d value)) (field :real x)))
                 (:bit (put (if value 1 0) 1))
                 ((:short :long)
                  (cond ((eql 0 value) (put 2 2)) ((< 0 value 256) (put 1 2) (put value 8))
                        (t (put 0 2) (bytes value (if (eq kind :short) 2 4))))))))
      (values #'field (lambda () (reverse bits))))))

(defun %profile-groups (type closed &rest fields)
  "The groups 90 and 310 of a curve of the TYPE of DWG files with FIELDS, (KIND VALUE). Measured: AutoCAD has a byte more than the bits
need, which is not counted, all full of CC; on BricsCAD a line and an arc have 8 bits more, a polyline that is not CLOSED 4, and a spline too, also a closed one."
  (multiple-value-bind (write bits) (%bit-writer)
    (loop for (kind value) in fields do (funcall write kind value))
    (let* ((bits (funcall bits)) (bricscad (%bricscad-p)) (filler (if bricscad 0 #xCC))
           (count (* 8 (ceiling (+ (length bits) (cond ((not bricscad) 0) ((eql type 36) 4) (closed 0) ((eql type 77) 4) (t 8))) 8)))
           (length (if bricscad count (+ count 8)))
           (all (loop with rest = bits for at below length collect (if rest (pop rest) (ldb (byte 1 (- 7 (mod at 8))) filler))))
           (text (format nil "~{~X~}" (loop for (a b c d) on all by #'cddddr collect (+ (* 8 a) (* 4 b) (* 2 c) d)))))
      (list* (cons 90 type) (cons 90 count)
             (loop for start from 0 below (length text) by 254 collect (cons 310 (subseq text start (min (length text)
                                                                                                         (+ start 254)))))))))

(defvar *profile-keeps-thickness* t
  "Whether BricsCAD writes the thickness into the profile of a polyline. Measured: CONVTOSURFACE does, EXTRUDE, REVOLVE and SWEEP do not.")

(defun %polyline-profile (points bulges closed elevation thickness normal)
  "The groups of the profile of a polyline, whose POINTS are in its plane. Only BricsCAD keeps its THICKNESS there."
  (let* ((bent (notevery #'zerop bulges)) (high (/= 0 elevation)) (leaning (< 1d-12 (%vlen (%v- normal *z-axis*))))
         (thick (and *profile-keeps-thickness* (%bricscad-p))) (flags (+ (if leaning 1 0) (if thick 2 0) (if high 8 0) (if bent 16 0) (if closed 512 0))))
    (apply #'%profile-groups 77 closed
           (append (list (list :short flags))
                   (when high (list (list :real elevation)))
                   (when thick (list (list :real thickness)))
                   (when leaning (list (list :point normal)))
                   (list (list :long (length points)))
                   (when bent (list (list :long (length bulges))))
                   (loop for (x y) in points collect (list :double x) collect (list :double y))
                   (when bent (loop for bulge in bulges collect (list :real bulge)))))))

;;; Measured: probes/sunset/probe-spline-surfaces.lsp. The 15 says that the knots are its own ones.
(defun %spline-profile (curve &optional entity)
  "The groups of the profile that CURVE is, the one of the SPLINE ENTITY when it is given."
  (multiple-value-bind (degree knots controls weights) (%curve-spline curve)
    (let* ((last (1- (length knots))) (data (when entity (entity-handle-data entity)))
           ;; as the entity has them, to the last bit
           (controls (if entity (%group-values data 10) controls)) (weights (when weights (if entity (%group-values data 41) weights)))
           (places (if entity (%group-values data 40) (loop for (place count) in knots for i from 0 append (make-list (if (< 0 i last) count (1+ count)) :initial-element place)))))
      (flet ((near (code autocad) (list :real (%num (%group data code (if (%bricscad-p) 1d-7 autocad))))))
        (apply #'%profile-groups 36 (scurve-closed curve)
               (append (list '(:long 1) '(:long 0) '(:long 15) (list :long degree) (list :bit weights) (list :bit (scurve-closed curve)) '(:bit nil)
                             (near 42 1d-9) (near 43 1d-10) (list :long (length places)) (list :long (length controls)) (list :bit weights))
                       (loop for place in places collect (list :real place))
                       (loop for control in controls for i from 0 collect (list :point control) when weights collect (list :real (nth i weights)))))))))

;;; Measured: the centre of an arc or a circle is a point of the world there, and those of a polyline are of its plane.
(defun %profile-of-curve (entity edge normal)
  "The groups of the profile that ENTITY, a line, an arc or a circle, is. EDGE is it in the world."
  (let ((data (entity-handle-data entity)))
    (if (redge-centre edge)
        (flet ((head (type &rest more)
                 (apply #'%profile-groups type (%whole-redge-p edge) (list :point (redge-centre edge))
                        (list :real (%num (%group data 40))) (list :point normal) more)))
          (if (eq :circle (entity-handle-kind entity)) (head 18)
              (head 17 (list :real (%num (%group data 50))) (list :real (%num (%group data 51))))))
        (%profile-groups 19 nil (list :point (redge-from edge)) (list :point (redge-to edge)) (list :point normal)))))

(defun %profile-of-edges (edges closed way normal)
  "The groups of the profile of EDGES, lines and arcs, as a polyline of their plane."
  (let* ((axes (%plane-axes normal)) (last (first (last edges)))
         (points (mapcar (lambda (point) (%world->plane axes point))
                         (append (mapcar #'redge-from edges) (unless closed (list (redge-to last)))))))
    (flet ((bulge (edge)
             (if (redge-centre edge)
                 (* (tan (/ (redge-sweep edge) 4)) (if (plusp (%dot-product normal (redge-axis edge))) 1 -1))
                 0.0d0))
           (tidy (x) (if (< (abs x) 1d-12) 0.0d0 x)))
      (%polyline-profile (loop for (x y) in points collect (list (tidy x) (tidy y)))
                         (append (mapcar #'bulge edges) (unless closed (list 0.0d0))) closed (tidy (third (first points)))
                         (%dot-product way normal) normal))))

(defun %profile-of-polyline (entity closed)
  "The groups of the profile that ENTITY, a LWPOLYLINE, is."
  (let* ((data (entity-handle-data entity)) (points '()) (bulges '()))
    (loop for (code . value) in data
          do (case code
               (10 (push (list (%num (first value)) (%num (second value))) points) (push 0.0d0 bulges))
               (42 (when bulges (setf (first bulges) (%num value))))))
    (%polyline-profile (nreverse points) (nreverse bulges) closed (%num (%group data 38 0.0d0)) (%num (%group data 39 0.0d0))
                       (%vunit (%3d (or (%group data 210) *z-axis*))))))

(defun %surface-matrix (code &optional (place '(0 0 0)) (axes *identity-rows*))
  "Sixteen groups CODE: what puts a thing in the plane of AXES at PLACE."
  (loop for row below 4
        append (loop for column in (append axes (list place)) for last from 1
                     collect (cons code (cond ((< row 3) (%num (nth row column))) ((= last 4) 1.0d0) (t 0.0d0))))))

(defun %axes-of-profile (entity edges normal)
  "The axes that the matrix 46 has for the profile ENTITY. Measured on a line that climbs, and on an arc and a polyline that stand."
  (destructuring-bind (x y z) (%plane-axes normal)
    (cond ((%bricscad-p) (if (eq :line (entity-handle-kind entity)) *identity-rows* (list x y (third *identity-rows*))))
          ((eq :line (entity-handle-kind entity))
           (let* ((along (%redge-direction (first edges) 0)) (across (%vunit (%cross-product z along))))
             (list along across (%cross-product along across))))
          (t (list x y z)))))

(defun %extruded-groups (profile way middle closed axes &optional (taper 0.0d0))
  "The groups of an EXTRUDEDSURFACE after those of every surface. MIDDLE is the point in the middle of its curve, %MIDDLE-OF-EDGES."
  (append (list (cons 100 "AcDbExtrudedSurface")) profile (list (cons 10 way)) (%surface-matrix 40)
          (list (cons 42 taper) (cons 43 0.0d0) (cons 44 0.0d0) (cons 45 0.0d0))
          (unless (%bricscad-p) (list (cons 48 1.0d0)))
          (list (cons 49 0.0d0)) (%surface-matrix 46 middle axes) (%surface-matrix 47)
          (list (cons 290 0) (cons 70 0) (cons 71 (if (%bricscad-p) 1 2)) (cons 292 1) (cons 293 0) (cons 294 0)
                (cons 295 (if (and closed (%bricscad-p)) 0 1)) (cons 296 0) (cons 11 (list 0.0d0 0.0d0 0.0d0)))))

;;; --- faces that stand on curves -----------------------------------------------------------------------------------------

(defun %standing-face (edge way)
  "What EDGE goes over on its WAY, which is at a right angle to it. Its front is to the right of EDGE, seen against WAY."
  (let* ((other (%mapped-redge edge (lambda (point) (%v+ point way)) #'identity)) (up (%vunit way)))
    (%swept-side edge other (%line-redge (redge-from edge) (redge-from other)) (%line-redge (redge-to edge) (redge-to other))
                 (cond
                   ((redge-curve edge) (make-solid-face :kind :swept :centre (redge-from edge) :axis up :major (%plane-u up) :profile (redge-curve edge) :front 1))
                   ((redge-centre edge)
                     (make-solid-face :kind :cone :centre (redge-centre edge) :axis up :major (redge-major edge) :ratio (redge-ratio edge)
                                      :cosine (if (plusp (%dot-product up (redge-axis edge))) 1.0d0 -1.0d0)))
                   (t
                     (make-solid-face :kind :plane :centre (redge-from edge) :major (%redge-direction edge 0)
                                      :axis (%vunit (%cross-product (%redge-direction edge 0) way))))))))

(defun %standing-chain (edges)
  "EDGES one after the other, or NIL when they are no single chain."
  (flet ((near (p q) (< (%vlen (%v- p q)) (* 10 +region-gap+))))
    (let* ((first (or (find-if (lambda (edge) (notany (lambda (other) (near (redge-to other) (redge-from edge))) edges)) edges)
                      (first edges)))
           (chain (list first)) (left (remove first edges)))
      (loop while left
            do (let ((next (find-if (lambda (edge) (near (redge-to (first chain)) (redge-from edge))) left)))
                 (unless next (return-from %standing-chain nil))
                 (push next chain)
                 (setf left (remove next left))))
      (nreverse chain))))

(defun %standing-shell (faces &optional up)
  "(values EDGES WAY CAPPED): the edges that FACES stand on and their way up, when all stand on a chain of edges and are of one height;
CAPPED when they have a floor and a ceiling too. NIL for others. UP is the way up when it is known."
  (flet ((along-p (a b) (< (- 1 (abs (%dot-product a b))) 1d-9)))
    (dolist (up (if up (list up) (let ((cone (or (find :cone faces :key #'sface-kind) (find :swept faces :key #'sface-kind))))
                  (if cone
                      (list (sface-axis cone))
                      (let ((normals (mapcar #'sface-axis faces)))
                        (loop for normal in (rest normals) for across = (%cross-product (first normals) normal)
                              when (< 1d-6 (%vlen across)) collect (%vunit across) into ways
                              finally (return (append ways (remove-duplicates normals :test #'along-p)))))))))
      (let* ((sides (remove-if (lambda (face) (and (eq :plane (sface-kind face)) (along-p up (sface-axis face)))) faces))
             (caps (- (length faces) (length sides)))
             (low nil) (high nil) (edges '()))
        (when (and sides (member caps '(0 2))
                   (every (lambda (face) (if (eq :plane (sface-kind face))
                                             (< (abs (%dot-product up (sface-axis face))) 1d-9)
                                             (and (or (eq :swept (sface-kind face)) (and (eq :cone (sface-kind face)) (< (abs (sface-sine face)) 1d-9)))
                                                  (along-p up (sface-axis face)))))
                          sides))
          (dolist (face sides)
            (let ((heights (loop for loop in (sface-loops face) append (loop for edge in loop collect (%dot-product up (redge-from edge))))))
              (push (reduce #'min heights) low) (push (reduce #'max heights) high)
              (dolist (loop (sface-loops face))
                (dolist (edge loop)
                  (when (and (< (abs (- (first low) (%dot-product up (redge-from edge)))) 1d-7)
                             (< (abs (- (first low) (%dot-product up (redge-to edge)))) 1d-7))
                    (push edge edges))))))
          (let ((chain (and (< (- (reduce #'max low) (reduce #'min low)) 1d-7) (< (- (reduce #'max high) (reduce #'min high)) 1d-7)
                            (= (length edges) (length sides)) (%standing-chain edges))))
            (when (and chain (or (zerop caps) (%whole-redge-p (first chain)) (%closed-chain-p chain)))
              (return (values chain (%v* (- (first high) (first low)) up) (plusp caps))))))))))

(defun %face-from-behind (face)
  (let ((new (copy-solid-face face)))
    (setf (sface-loops new) (mapcar #'%reversed-loop (sface-loops face)))
    (ecase (sface-kind face)
      (:plane (setf (sface-axis new) (%v* -1 (sface-axis face))))
      (:cone (setf (sface-sine new) (- (sface-sine face)) (sface-cosine new) (- (sface-cosine face))))
      (:round (setf (sface-radius new) (- (sface-radius face))))
      ((:swept :turned :ruled :lofted) (setf (sface-front new) (- (sface-front face)))))
    new))

;;; Measured: a motion goes before the matrices 40 and, on AutoCAD, 46, and moves the profile.
(defun %surface-matrix-moved (data code motion)
  "DATA after MOTION went before its matrix of the groups CODE, four rows of four."
  (let ((numbers (loop for pair in data when (eql code (car pair)) collect (%num (cdr pair)))))
    (if (/= 16 (length numbers))
        data
        (let* ((column (lambda (at) (loop for row below 3 collect (nth (+ at (* 4 row)) numbers))))
               (columns (append (loop for at below 3 collect (%move-vector motion (funcall column at)))
                                (list (%move-point motion (funcall column 3)))))
               (new (append (loop for row below 3 append (loop for column in columns collect (%num (nth row column))))
                            (nthcdr 12 numbers))))
          (loop for pair in data collect (if (eql code (car pair)) (cons code (pop new)) pair))))))

(defun %profile-of-chain (edges closed way &optional normal)
  "The groups of the profile of EDGES, which have no other object than the surface that stands on them. WAY goes up from their plane,
or 0,0,0 when NORMAL is given."
  (let* ((up (if normal way (%vunit way))) (normal (or normal (if (minusp (or (find-if (lambda (x) (< 1d-9 (abs x))) (reverse up)) 1)) (%v* -1 up) up)))
         (edge (first edges)))
    (cond ((some #'redge-curve edges)
           (if (rest edges)
               ;; lines and splines together: a polyline close to them
               (%profile-of-edges (loop for edge in edges
                                        append (if (redge-curve edge) (loop for i below 32 collect (%line-redge (%redge-at edge (/ i 32)) (%redge-at edge (/ (1+ i) 32)))) (list edge)))
                                  closed way normal)
               (%spline-profile (redge-curve edge))))
          ((rest edges) (%profile-of-edges edges closed way normal))
          ((and (redge-centre edge) (< 1d-9 (abs (- 1 (redge-ratio edge)))))
           (%profile-groups 35 t (list :point (redge-centre edge)) (list :point (redge-axis edge)) (list :point (redge-major edge))
                            (list :real (redge-ratio edge)) (list :real (redge-start edge)) (list :real (+ (redge-start edge) (redge-sweep edge)))))
          ((null (redge-centre edge))
           (%profile-groups 19 nil (list :point (redge-from edge)) (list :point (redge-to edge)) (list :point normal)))
          (closed (%profile-groups 18 t (list :point (redge-centre edge)) (list :real (%vlen (redge-major edge)))
                                   (list :point normal)))
          (t (let ((axes (%plane-axes (redge-axis edge))))
               (flet ((angle (point) (let ((way (%world->plane axes (%v- point (redge-centre edge)))))
                                       (mod (atan (second way) (first way)) +turn+))))
                 (%profile-groups 17 nil (list :point (redge-centre edge)) (list :real (%vlen (redge-major edge)))
                                  (list :point (redge-axis edge))
                                  (list :real (angle (redge-from edge))) (list :real (angle (redge-to edge))))))))))

(defun %moved-extrusion (data motion)
  "The groups DATA of an EXTRUDEDSURFACE after MOTION."
  (let* ((new (%moved-body data motion)) (own (member "AcDbExtrudedSurface" new :key #'cdr :test #'equal)) (old (assoc 10 own)))
    (if (or (eq new data) (null old))
        new
        (let* ((way (mapcar #'%num (%move-vector motion (%3d (cdr old)))))
               (moved (%surface-matrix-moved (substitute (cons 10 way) old own :test #'eq) 40 motion))
               (moved (if (%bricscad-p) moved (%surface-matrix-moved moved 46 motion)))
               (edges (and (plusp (%vlen way)) (%standing-shell (%solid-faces new) (%vunit way))))
               (edges (if (motion-mirrored motion) (%reversed-path edges) edges))
               (closed (and edges (or (%whole-redge-p (first edges)) (and (rest edges) (%closed-chain-p edges))))))
          (append (ldiff new own)
                  (if edges
                      (cons (first moved) (append (%profile-of-chain edges closed way) (member 10 moved :key #'car)))
                      ;; faces that are not known here: the profile stays as it is
                      moved))))))

;;; --- what is converted --------------------------------------------------------------------------------------------------

(defstruct (standing-outline (:conc-name outline-))
  "The EDGES of an object with a thickness, whether they are CLOSED, their NORMAL, the WAY that the thickness goes, NIL without one,
and the WIDTH of a polyline that has one everywhere. FILLED for a SOLID or a TRACE."
  edges closed normal way (width 0.0d0) filled)

(defun %even-width (data)
  "The width of the polyline of DATA, when it is the same all along; 0 else."
  (let ((widths (or (let ((width (%group data 43))) (and width (list width)))
                    (loop for (code . value) in data when (member code '(40 41)) collect value))))
    (if (and widths (every (lambda (width) (< (abs (- width (first widths))) 1d-12)) widths)) (%num (first widths)) 0.0d0)))

(defun %outline-of (host entity &key splines)
  "The STANDING-OUTLINE of ENTITY, or NIL; that of a spline only with SPLINES."
  (let* ((data (entity-handle-data entity)) (kind (entity-handle-kind entity)) (thickness (%num (%group data 39 0.0d0)))
         (normal (%vunit (%3d (or (%group data 210) *z-axis*)))) (way (unless (zerop thickness) (%v* thickness normal))))
    (case kind
      ((:solid :trace)
       (let* ((axes (%plane-axes normal))
              (points (loop for code in '(10 11 13 12) collect (%plane->world axes (%3d (%group data code)))))
              (edges (remove-if (lambda (edge) (< (%vlen (%v- (redge-to edge) (redge-from edge))) 1d-9)) (%polygon-loop points))))
         (when (rest (rest edges))
           (make-standing-outline :edges edges :closed t :normal normal :way way :filled t))))
      (t (multiple-value-bind (edges own) (%redges-of-curve host entity :splines splines)
           (when (and edges (eq kind :spline) (null own))
             (setf own (%plane-normal-of-points (loop for edge in edges append (coerce (scurve-points (redge-curve edge)) 'list)))))
           (when edges
             (make-standing-outline
              :edges edges :closed (or (%whole-redge-p (first edges)) (and (rest edges) (%closed-chain-p edges)))
              :normal (or own normal) :way way
              :width (case kind
                       (:lwpolyline (%even-width data))
                       (:polyline (let ((twin (%old-polyline-twin host entity)))
                                    (if twin (%even-width (entity-handle-data twin)) 0.0d0)))
                       (t 0.0d0)))))))))

(defun %faces-of-outline (outline)
  "The faces of the region that OUTLINE covers, or NIL: with the width of its line, or what is inside."
  (let ((width (outline-width outline)) (edges (outline-edges outline)) (normal (outline-normal outline)))
    (cond ((plusp width)
           (values (%wall-outline (%without-flat-joints edges) (outline-closed outline) (%strip-offsets width :center) normal)))
          ((outline-closed outline) (%face-of-chain edges normal nil)))))

(defun %middle-of-edges (edges closed)
  "The point that an EXTRUDEDSURFACE has in its matrix for EDGES. Measured on AutoCAD 2022: the one in the middle of the way; for
closed ones the mean of 20 at equal distances, both ends too; the centre of a circle. BricsCAD has 0,0,0 for closed ones. On a spline the
distances are those of its parameter, and one that closes without a corner has its end only once."
  (let ((curve (redge-curve (first edges))))
    (when (and curve (null (rest edges)))
      (flet ((at (part) (values (%scurve-values curve (* part (%scurve-total curve))))))
        (return-from %middle-of-edges
          (cond ((not closed) (at 1/2))
                ((%bricscad-p) (list 0.0d0 0.0d0 0.0d0))
                (t (let ((steps (if (%smooth-end-p curve) 20 19))) (%v* 1/20 (reduce #'%v+ (loop for i below 20 collect (at (/ i steps)))))))))))
  (let* ((lengths (mapcar (lambda (edge) (cond ((redge-curve edge) (%redge-length edge))
                                               ((redge-centre edge) (* (%vlen (redge-major edge)) (abs (redge-sweep edge))))
                                               (t (%vlen (%v- (redge-to edge) (redge-from edge))))))
                          edges))
         (whole (reduce #'+ lengths)))
    (flet ((at (distance)
             (loop for (edge . more) on edges for length in lengths
                   when (or (<= distance (+ length 1d-9)) (null more)) return (%redge-at edge (min 1 (/ distance length)))
                     do (decf distance length))))
      (cond ((and closed (%bricscad-p)) (list 0.0d0 0.0d0 0.0d0))
            ((%whole-redge-p (first edges)) (redge-centre (first edges)))
            (closed (%v* 1/20 (reduce #'%v+ (loop for i below 20 collect (at (/ (* i whole) 19))))))
            (t (at (/ whole 2))))))))

(defun %centre-of-region (face)
  "The centre of the area of FACE: that of what stands on it, brought down. BricsCAD has 0,0,0 here too."
  (when (%bricscad-p) (return-from %centre-of-region (list 0.0d0 0.0d0 0.0d0)))
  (let* ((normal (rface-normal face)) (numbers (%numbers-of-solid (%extruded-faces face normal))))
    (%v- (snumbers-centroid numbers) (%v* 1/2 normal))))

(defun %standing-surface (host entity outline)
  "The data of the surface that ENTITY with its thickness is, or NIL."
  (let* ((way (outline-way outline)) (normal (outline-normal outline)) (edges (outline-edges outline))
         (closed (outline-closed outline)))
    (flet ((made (edges profile middle)
             (%surface-data host "EXTRUDEDSURFACE" (reverse (mapcar (lambda (edge) (%standing-face edge way)) edges))
                            (%extruded-groups profile way middle closed (%axes-of-profile entity edges normal))))
           (along-p (edge) (and (%straight-p edge)
                                (< (- 1 (abs (%dot-product (%vunit way) (%redge-direction edge 0)))) 1d-12))))
      (cond ((or (outline-filled outline) (plusp (outline-width outline)))
             (let* ((faces (%faces-of-outline outline)) (face (first faces)) (loops (and face (rface-loops face))))
               (cond ((or (null face) (rest faces)) nil)
                     ((rest loops)
                      ;; a wall around: no single polyline is its outline
                      (%surface-data host "SURFACE"
                                     (loop for loop in loops append (mapcar (lambda (edge) (%standing-face edge way)) loop)) nil))
                     (t (made (first loops) (%profile-of-edges (first loops) t way normal) (%centre-of-region face))))))
            ((some #'along-p edges) nil)
            ((eq :ellipse (entity-handle-kind entity)) nil)
            (t (made edges
                     (case (entity-handle-kind entity)
                       ((:line :arc :circle) (%profile-of-curve entity (first edges) normal))
                       (:lwpolyline (%profile-of-polyline entity closed))
                       (t (%profile-of-edges edges closed way normal)))
                     (%middle-of-edges edges closed)))))))

(defun %flat-corners (entity)
  "The corners of a 3DFACE, each once, and whether they are in a plane."
  (let* ((data (entity-handle-data entity)) (points '()))
    (dolist (code '(10 11 12 13))
      (let ((point (%3d (or (%group data code) (%group data 12)))))
        (unless (find point points :test (lambda (p q) (< (%vlen (%v- p q)) 1d-9))) (push point points))))
    (let* ((points (nreverse points))
           (normal (and (rest (rest points))
                        (%cross-product (%v- (second points) (first points)) (%v- (third points) (first points))))))
      (values points (and normal (< 1d-12 (%vlen normal))
                          (every (lambda (point)
                                   (< (abs (%dot-product (%vunit normal) (%v- point (first points)))) 1d-9)) points))))))

(defun %surface-of (host entity)
  "(values DATA WHY) of the surface that CONVTOSURFACE makes of ENTITY; WHY is what clautolisp cannot do, when there is one in the products."
  (let ((data (entity-handle-data entity)))
    (flet ((plane (faces) (and faces (%surface-data host "PLANESURFACE" (%faces-of-region faces) nil))))
      (case (entity-handle-kind entity)
        (:region (plane (%region-faces data t)))
        (:3dsolid (let ((faces (%solid-faces data t)))
                    (if faces (%surface-data host "SURFACE" faces nil)
                        (values nil "the faces of this solid are not known to clautolisp"))))
        (:mesh (multiple-value-bind (faces closed why) (funcall '%flat-faces-of-mesh host data)
                 (declare (ignore closed))
                 (if faces (%surface-data host "SURFACE" faces nil) (values nil why))))
        (:3dface (multiple-value-bind (points flat) (%flat-corners entity)
                   (cond (flat (%surface-data host "PLANESURFACE" (%polyhedron (list points)) nil))
                         ((%bricscad-p) nil)
                         ((rest (rest points)) (values nil "a 3DFACE that is not flat has no surface that clautolisp knows")))))
        ((:line :arc :circle :ellipse :lwpolyline :polyline :solid :trace)
         (let ((outline (%outline-of host entity)))
           (cond ((null outline) nil)
                 ;; measured: BricsCAD forgets the thickness of these
                 ((and (outline-way outline) (not (and (outline-filled outline) (%bricscad-p))))
                  (%standing-surface host entity outline))
                 ((outline-closed outline)
                  (setf (outline-width outline) 0.0d0)
                  (plane (%faces-of-outline outline))))))))))

(defun %solid-of (host entity)
  "The data of the solid that CONVTOSOLID makes of ENTITY, or NIL."
  (cond
    ((%surface-p entity)
      (let ((faces (%solid-faces (entity-handle-data entity) t))) (and (%closed-faces-p faces) (%solid-data host faces))))
    ((eq :mesh (entity-handle-kind entity))
     (multiple-value-bind (faces closed why) (funcall '%flat-faces-of-mesh host (entity-handle-data entity))
       (if (and faces closed) (%solid-data host faces) (values nil why))))
    (t
      (let ((outline (and (member (entity-handle-kind entity) '(:circle :ellipse :lwpolyline :polyline :solid :trace))
                          (%outline-of host entity))))
        (when (and outline (outline-way outline))
          (let ((solids (loop for face in (%faces-of-outline outline) append (%extruded-faces face (outline-way outline)))))
            (and solids (%solid-data host solids))))))))

(defun %convert-selected (host tokens name convert)
  "Read a selection; put what CONVERT makes of each of the objects in its place."
  (multiple-value-bind (entities rest) (%command-selection host tokens)
    (unless (%input-ended-early-p)
      (dolist (entity entities)
        (multiple-value-bind (data why) (funcall convert host entity)
          (cond (data (%put-converted host entity data))
                (t (%command-notice host "~A: ~A" name (or why "this object cannot be converted")))))))
    rest))

(defun %cmd-convtosurface (host tokens)
  "CONVTOSURFACE: objects. Lines, arcs, circles and polylines with a thickness stand on their curve then; closed ones without, regions,
3DFACEs and SOLIDs are flat; a solid leaves its skin. Others stay."
  (%convert-selected host tokens "CONVTOSURFACE" #'%surface-of))

(defun %cmd-convtosolid (host tokens)
  "CONVTOSOLID: circles, closed polylines and polylines of one width, with a thickness, and surfaces around something. Others stay."
  (%convert-selected host tokens "CONVTOSOLID" #'%solid-of))

;;; --- PLANESURF ----------------------------------------------------------------------------------------------------------

(defun %cmd-planesurf (host tokens)
  "PLANESURF: two corners in the plane of the UCS, at the height of the first; or Object and curves, which all stay."
  (flet ((draw (faces) (let ((*command-ucs* nil)) (%command-entity host (%surface-data host "PLANESURFACE" faces)))))
    (with-solid-input (tokens)
      (if (or (option "o" "object") (option ""))
          (multiple-value-bind (entities rest) (%command-selection host tokens)
            (setf tokens rest)
            (unless (%input-ended-early-p)
              ;; measured: the last one first
              (dolist (found (reverse (%regions-of-curves host entities :splines t))) (draw (%faces-of-region (first found))))))
          (let ((from (point)) (across (point)))
            (destructuring-bind (origin x y) (%ucs-frame host)
              (declare (ignore origin))
              (let* ((way (%v- across from)) (a (%dot-product x way)) (b (%dot-product y way)))
                (if (or (< (abs a) 1d-9) (< (abs b) 1d-9))
                    (%note-refused-input "corners of PLANESURF without a width or a height between them")
                    (flet ((corner (i j) (%v+ from (%v+ (%v* i x) (%v* j y)))) (low (n) (min n 0.0d0)) (high (n) (max n 0.0d0)))
                      (draw (%polyhedron (list (list (corner (low a) (low b)) (corner (high a) (low b))
                                                     (corner (high a) (high b)) (corner (low a) (high b)))))))))))))))

;;; --- THICKEN ------------------------------------------------------------------------------------------------------------

(defun %hollow (faces edges way by)
  "The faces of the solid between the closed surface of FACES, which stand on EDGES with a floor and a ceiling, and the one BY outside."
  (let* ((up (%vunit way)) (ring (%wall-outline edges t (if (plusp by) (list 0.0d0 (- by)) (list (- by) 0.0d0)) up))
         (loops (and ring (null (rest ring)) (rface-loops (first ring)))))
    (flet ((old-p (loop)
             (some (lambda (edge) (some (lambda (own) (and (eq (null (redge-centre edge)) (null (redge-centre own)))
                                                           (if (redge-centre edge)
                                                               (< (abs (- (%vlen (redge-major edge))
                                                                          (%vlen (redge-major own)))) 1d-9)
                                                               (< (%vlen (%v- (%redge-at edge 1/2) (%redge-at own 1/2))) 1d-9))))
                                        edges))
                   loop)))
      (let ((new (remove-if #'old-p loops)) (height (+ (%vlen way) (* 2 by))))
        (when (and (= 2 (length loops)) (= 1 (length new)) (plusp height))
          (let* ((loop (mapcar (lambda (edge) (%mapped-redge edge (lambda (point) (%v- point (%v* by up))) #'identity))
                               (if (plusp by) (first new) (%reversed-loop (first new)))))
                 (other (%extruded-faces (make-region-face :normal up :loops (list loop)) (%v* height up))))
            (if (plusp by)
                (append other (mapcar #'%face-from-behind faces))
                (append faces (mapcar #'%face-from-behind other)))))))))

(defun %sector-face (edge up)
  "The region between the arc EDGE and its centre."
  (let* ((centre (redge-centre edge))
         (loop (list edge (%line-redge (redge-to edge) centre) (%line-redge centre (redge-from edge)))))
    (make-region-face :normal up :loops (list (if (plusp (%dot-product up (redge-axis edge))) loop (%reversed-loop loop))))))

(defun %thickened (faces by)
  "The faces of the solid that the surface of FACES is when it is BY thick, to the front, or to the back when BY is negative; or NIL."
  (if (and faces (every (lambda (face)
                          (and (eq :plane (sface-kind face))
                               (< (%vlen (%v- (sface-axis face) (sface-axis (first faces)))) 1d-9))) faces))
      (loop for face in (%merged-sheet faces)
            append (%extruded-faces (make-region-face :normal (sface-axis face) :loops (sface-loops face))
                                    (%v* by (sface-axis face))))
      (multiple-value-bind (edges way capped) (and faces (%standing-shell faces))
        (when edges
          (let* ((up (%vunit way)) (closed (or (%whole-redge-p (first edges)) (and (rest edges) (%closed-chain-p edges)))))
            (cond (capped (%hollow faces edges way by))
                  ;; measured: an arc thicker than its radius ends at its centre
                  ((and (null (rest edges)) (not closed) (null (%offset-redge (first edges) (- by) up)))
                   (%extruded-faces (%sector-face (first edges) up) way))
                  (t (loop for face in (%wall-outline edges closed (if (plusp by) (list 0.0d0 (- by)) (list (- by) 0.0d0)) up)
                           append (%extruded-faces face way)))))))))

(defun %cmd-thicken (host tokens)
  "THICKEN: surfaces, and how thick the solids are that they become: a number, two points, or RETURN for that of the last time."
  (multiple-value-bind (entities rest) (%command-selection host tokens)
    (let ((surfaces (remove-if-not #'%surface-p entities)) (choices (cador-rectangle-choices host)))
      (if (or (null surfaces) (%input-ended-early-p))
          rest
          (with-solid-input (rest)
            (let ((by (cond ((option "") (getf choices :thickness 0.0d0))
                            ((%command-token-number (first rest)) (number))
                            (t (%vlen (two-points))))))
              (setf (getf choices :thickness) by (cador-rectangle-choices host) choices)
              (unless (zerop by)
                (dolist (surface surfaces)
                  (let* ((sheet (%solid-faces (entity-handle-data surface) t)) (faces (or (%thickened sheet by) (%sheet-made-thick sheet by))))
                    (if faces
                        (%put-converted host surface (%solid-data host faces))
                        (%command-notice host "THICKEN: clautolisp cannot do it with this surface and this thickness")))))))))))

(define-cador-command "PLANESURF" '%cmd-planesurf)
(define-cador-command "CONVTOSURFACE" '%cmd-convtosurface)
(define-cador-command "CONVTOSOLID" '%cmd-convtosolid)
(define-cador-command "THICKEN" '%cmd-thicken)

;;; --- ActiveX ------------------------------------------------------------------------------------------------------------

(defun %with-own-group (data class code value)
  "DATA with VALUE in the first group CODE after the marker CLASS."
  (let ((own (member-if (lambda (pair) (and (consp pair) (equal class (%com-string (cdr pair))))) data)))
    (append (ldiff data own) (%put-group own code value))))

(define-entity-property "SurfaceType" (:planesurface :extrudedsurface)
  :get (%al-string (if (eq :planesurface (entity-handle-kind entity)) "Planar" "Extrusion")))

(define-entity-property "UIsolineDensity" (:surface :planesurface :extrudedsurface :revolvedsurface :sweptsurface :loftedsurface)
  :get (%group data 71 6) :put (%with-own-group data "AcDbSurface" 71 (%integer-value value name)))
(define-entity-property "VIsolineDensity" (:surface :planesurface :extrudedsurface :revolvedsurface :sweptsurface :loftedsurface)
  :get (%group data 72 6) :put (%with-own-group data "AcDbSurface" 72 (%integer-value value name)))
;; what AutoCAD alone has, as a new surface has it
(define-entity-property "WireframeType" (:surface :planesurface :extrudedsurface :revolvedsurface :sweptsurface :loftedsurface) :get 0)
(define-entity-property "MaintainAssociativity" (:extrudedsurface :revolvedsurface :sweptsurface :loftedsurface) :get 0)
(define-entity-property "ShowAssociativity" (:extrudedsurface :revolvedsurface :sweptsurface :loftedsurface) :get (%com-boolean-out nil))

(defun %way-of-extrusion (data) (%3d (or (cdr (assoc 10 (member "AcDbExtrudedSurface" data :key #'cdr :test #'equal))) '(0 0 0))))

(define-entity-property "Height" (:extrudedsurface) :get (%vlen (%way-of-extrusion data)))
(define-entity-property "TaperAngle" (:extrudedsurface) :get (%num (%group data 42 0.0d0)))
