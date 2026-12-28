;;;; command-solid-paths.lisp -- solids along a path: SWEEP, the option Path of EXTRUDE, AddExtrudedSolidAlongPath, and POLYSOLID.
;;;;
;;;; Measured by probes/sunset/probe-solids-along-paths.lsp, -2 and -3 on AutoCAD 2022, BricsCAD V25 and V27.

(in-package #:clautolisp.cador)

;;; --- paths --------------------------------------------------------------------------------------------------------

(defun %path-edges (host entity)
  "(values EDGES NORMAL CLOSED) of the path ENTITY: lines and arcs of circles, or NIL for any other curve."
  (multiple-value-bind (edges normal)
      (if (and (eq :polyline (entity-handle-kind entity)) (eql 8 (logand 88 (%group (entity-handle-data entity) 70 0))))
          (let ((points (%polyline-points host entity)))
            (%redges-of-spans (mapcar (lambda (point) (cons point 0.0d0)) points) (logtest 1 (%group (entity-handle-data entity) 70 0))
                              (list '(1.0d0 0.0d0 0.0d0) '(0.0d0 1.0d0 0.0d0) *z-axis*) *z-axis*))
          (%redges-of-curve host entity))
    ;; the points of a 3D polyline can be in no plane
    (when (and edges (notany (lambda (edge) (and (redge-centre edge) (< 1d-9 (abs (- 1 (redge-ratio edge)))))) edges))
      (values edges (or normal *z-axis*) (or (%whole-redge-p (first edges)) (and (rest edges) (%closed-chain-p edges)))))))

(defun %without-flat-joints (edges)
  "EDGES with the lines that go straight on as one."
  (let ((kept '()))
    (dolist (edge edges (nreverse kept))
      (let ((last (first kept)))
        (if (and last (%straight-p last) (%straight-p edge)
                 (< (%vlen (%v- (%redge-direction last 1) (%redge-direction edge 0))) 1d-9))
            (setf (first kept) (%line-redge (redge-from last) (redge-to edge)))
            (push edge kept))))))

(defun %reversed-path (edges) (reverse (mapcar #'%reversed-redge edges)))

(defun %smooth-p (one other) (< (%vlen (%v- (%redge-direction one 1) (%redge-direction other 0))) 1d-6))

;;; --- a section on its way -----------------------------------------------------------------------------------------

(defun %redge-onto (edge way place normal)
  "EDGE seen along WAY on the plane through PLACE with NORMAL. A circle becomes an ellipse there."
  (let ((across (%dot-product way normal)))
    (flet ((point (p) (%v+ p (%v* (/ (%dot-product (%v- place p) normal) across) way)))
           (slid (v) (%v- v (%v* (/ (%dot-product v normal) across) way))))
      (if (null (redge-centre edge))
          (if (redge-curve edge)
              (%mapped-redge edge #'point #'slid)
              (%line-redge (point (redge-from edge)) (point (redge-to edge))))
          ;; two half diameters that are conjugate; the axes are where the distance is greatest and least
          (let* ((a (slid (redge-major edge))) (b (slid (%redge-minor edge)))
                 (turn (/ (atan (* 2 (%dot-product a b)) (- (%dot-product a a) (%dot-product b b))) 2)))
            (when (< (%vlen (%cross-product (%v- a (redge-major edge)) (redge-major edge)))
                     (* 1d-12 (%dot-product a a)))
              ;; along the axis already
              (when (< (abs (%dot-product a b)) (* 1d-12 (%dot-product a a)))
                (setf turn (if (< (%vlen a) (- (%vlen b) 1d-12)) (/ pi 2) 0.0d0))))
            (let* ((major (%v+ (%v* (cos turn) a) (%v* (sin turn) b))) (minor (%v- (%v* (cos turn) b) (%v* (sin turn) a)))
                   (ratio (/ (%vlen minor) (%vlen major))))
              (%conic-redge (point (redge-centre edge)) major (if (< (abs (- 1 ratio)) 1d-12) 1.0d0 ratio)
                            (%vunit (%cross-product major minor)) (- (redge-start edge) turn) (redge-sweep edge))))))))

(defun %loops-onto (loops way place normal)
  (mapcar (lambda (loop) (mapcar (lambda (edge) (%redge-onto edge way place normal)) loop)) loops))

(defun %moved-loops (loops motion)
  (mapcar (lambda (loop)
            (mapcar (lambda (edge) (%mapped-redge edge (lambda (p) (%move-point motion p)) (lambda (v) (%move-vector motion v)))) loop))
          loops))

(defun %turned-loops (loops corner from to)
  "LOOPS turned about CORNER as the direction FROM turns to TO."
  (let ((axis (%cross-product from to)))
    (if (< (%vlen axis) 1d-12)
        loops
        (%moved-loops loops (%rotation corner axis (atan (%vlen axis) (%dot-product from to)))))))

(defun %straight-sides (section starts ends way)
  "The sides between the loops STARTS and ENDS along the line WAY; SECTION is what is square to it. NIL when they cross."
  (let ((sides '()))
    (loop for loop in section for start in starts for end in ends
          do (loop for edge in loop for from in start for to in end
                   do (loop for part in '(0 1/4 1/2 3/4)
                            unless (< -1d-7 (%dot-product way (%v- (%redge-at to part) (%redge-at from part))))
                              do (return-from %straight-sides nil))
                      (push (%swept-side
                             from to (%line-redge (redge-from from) (redge-from to)) (%line-redge (redge-to from) (redge-to to))
                             (cond
                               ((redge-curve edge)
                                (make-solid-face :kind :swept :centre (redge-from edge) :axis way :major (%plane-u way) :profile (redge-curve edge) :front 1))
                               ((null (redge-centre edge))
                                 (make-solid-face :kind :plane :centre (redge-from edge) :major (%redge-direction edge 0)
                                                  :axis (%vunit (%cross-product (%redge-direction edge 0) way))))
                               (t
                                 (make-solid-face :kind :cone :centre (redge-centre edge) :axis way :major (redge-major edge)
                                                  :ratio (redge-ratio edge) :sine 0.0d0
                                                  :cosine (if (plusp (%dot-product way (redge-axis edge))) 1.0d0 -1.0d0)))))
                            sides)))
    ;; the sides that end in a point at a corner go
    (loop for side in (nreverse sides)
          do (setf (sface-loops side)
                   (loop for loop in (sface-loops side)
                         collect (remove-if (lambda (edge) (and (%straight-p edge) (< (%vlen (%v- (redge-to edge) (redge-from edge))) 1d-7))) loop)))
          when (every (lambda (loop) (or (rest loop) (%whole-redge-p (first loop)))) (sface-loops side))
            collect side)))

(defun %joined-planes (faces)
  "FACES with the plane ones that go on with each other over an edge as one."
  (labels ((same-p (a b)
             (and (< (- 1 (%dot-product (sface-axis a) (sface-axis b))) 1d-12)
                  (< (abs (%dot-product (sface-axis a) (%v- (sface-centre a) (sface-centre b)))) 1d-7)))
           (back-p (a b)
             (and (< (%vlen (%v- (redge-from a) (redge-to b))) 1d-6) (< (%vlen (%v- (redge-to a) (redge-from b))) 1d-6)
                  (< (%vlen (%v- (%redge-at a 1/2) (%redge-at b 1/2))) 1d-6)))
           (joined (a b)
             (let* ((ones (apply #'append (sface-loops a))) (others (apply #'append (sface-loops b)))
                    (left (remove-if (lambda (edge) (find edge others :test #'back-p)) ones)))
               (when (< (length left) (length ones))
                 (let* ((edges (append left (remove-if (lambda (edge) (find edge ones :test #'back-p)) others)))
                        (axes (%plane-axes (sface-axis a))) (origin (sface-centre a)) (flat '()))
                   (dolist (edge edges)
                     (push (cons (%mapped-redge edge (lambda (p) (%world->plane axes (%v- p origin))) (lambda (v) (%world->plane axes v))) edge) flat))
                   (let ((face (copy-solid-face a)))
                     (setf (sface-loops face)
                           (mapcar (lambda (loop) (mapcar (lambda (edge) (cdr (assoc edge flat :test #'eq))) loop))
                                   (%chained-loops (mapcar #'car flat))))
                     face))))))
    (let ((made '()))
      (dolist (face faces (nreverse made))
        (loop while (eq :plane (sface-kind face))
              do (let ((other (loop for other in made
                                    when (and (eq :plane (sface-kind other)) (same-p other face))
                                      do (let ((joined (joined other face)))
                                           (when joined (setf made (remove other made :test #'eq) face joined) (return t))))))
                   (unless other (return))))
        (push face made)))))

(defun %corner-at-arc-p (edges closed)
  "Whether the path EDGES has a corner where an arc begins or ends."
  (loop for (one other) on edges
        thereis (let ((other (or other (and closed (rest edges) (first edges))))) (and other (or (redge-centre one) (redge-centre other)) (not (%smooth-p one other))))))

(defun %faces-along-in-pieces (loops edges closed)
  "The faces of the solid that LOOPS, square to the path EDGES at its beginning, make along it, where an arc has a corner. At the
inside of the corner the two pieces go into each other; at its outside each goes straight on, along its tangent, as far as the plane
between the two directions. Or NIL and why not."
  (let* ((whole '()) (section loops) (split nil)
         (wide (loop for loop in loops maximize (loop for edge in loop maximize (loop for point in (%redge-box-points edge) maximize (%vlen (%v- point (redge-from (first edges)))))))))
    (labels ((bad (why) (return-from %faces-along-in-pieces (values nil why)))
             (together (one other touch) (let ((*parts-only-touch* touch)) (or (handler-case (%combined-solids one other :union) (unknown-meeting () nil)) (bad :corner))))
             (region (section way) (make-region-face :normal way :loops section))
             (moved (section by) (%moved-loops section (apply #'%translation by)))
             (corner (one other)
               ;; (values NORMAL REACH): the plane between them, and how far it goes along the pieces; nothing when they go on smoothly
               (unless (or (null one) (null other) (%smooth-p one other))
                 (let* ((from (%redge-direction one 1)) (to (%redge-direction other 0)) (between (%v+ from to)))
                   (when (< (%vlen between) 1d-6) (bad :back))
                   (values (%vunit between) (* wide (tan (/ (atan (%vlen (%cross-product from to)) (%dot-product from to)) 2)))))))
             (piece (edge section)
               (if (redge-centre edge)
                   (multiple-value-bind (faces why) (%revolved-faces (region section (%redge-direction edge 0)) (redge-centre edge) (redge-axis edge) (redge-sweep edge))
                     (or faces (bad why)))
                   (%extruded-faces (region section (%redge-direction edge 0)) (%v- (redge-to edge) (redge-from edge)))))
             (after (edge section)
               (if (redge-centre edge)
                   (%moved-loops section (%rotation (redge-centre edge) (redge-axis edge) (redge-sweep edge)))
                   (moved section (%v- (redge-to edge) (redge-from edge)))))
             (wedge (section way at normal)
               ;; what goes on from SECTION along WAY as far as the plane, from which NORMAL goes back
               (%solid-beside-plane (%extruded-faces (region section way) (%v* (+ wide wide (* 4 wide (/ 1 (max 1d-3 (abs (%dot-product way normal)))))) way)) at normal)))
      (loop for edge in edges for i from 0
            for before = (if (plusp i) (nth (1- i) edges) (and closed (first (last edges)))) for next = (or (nth (1+ i) edges) (and closed (first edges)))
            do (multiple-value-bind (first-normal first-reach) (corner before edge)
                 (multiple-value-bind (last-normal last-reach) (corner edge next)
                   (when (< (%redge-length edge) (+ (or first-reach 0) (or last-reach 0))) (bad :short))
                   (let ((faces (piece edge section)) (end (after edge section)))
                     (when first-normal
                       (let* ((way (%v* -1 (%redge-direction edge 0))) (more (wedge (mapcar #'%reversed-loop section) way (redge-from edge) first-normal)))
                         (when more (setf faces (together faces more t)))))
                     (when last-normal
                       (let ((more (wedge end (%redge-direction edge 1) (redge-to edge) (%v* -1 last-normal))))
                         (when more (setf faces (together faces more t))))
                       ;; a curve between a cylinder and a ring, or two rings that turn otherwise, has a corner in the middle
                       (unless (and (redge-centre edge) (redge-centre next) (< (abs (- (%vlen (redge-major edge)) (%vlen (redge-major next)))) 1d-9)
                                    (< (%vlen (%v- (redge-axis edge) (redge-axis next))) 1d-9))
                         (push (redge-to edge) split)))
                     (setf whole (if whole (together whole faces (not first-normal)) faces) section end))
                   (when next (setf section (%turned-loops section (redge-to edge) (%redge-direction edge 1) (%redge-direction next 0)))))))
      (if (and closed (loop for one in loops for other in section
                            thereis (loop for a in one for b in other thereis (< 1d-6 (%vlen (%v- (redge-from a) (redge-from b)))))))
          (values nil :twisted)
          (progn
            (when split
              (dolist (face whole)
                (setf (sface-loops face)
                      (loop for loop in (sface-loops face)
                            collect (loop for edge in loop
                                          append (if (and (redge-curve edge) (not (%whole-redge-p edge))
                                                          (some (lambda (corner) (< (%vlen (%v- (%v* 1/2 (%v+ (redge-from edge) (redge-to edge))) corner)) 1d-6)) split))
                                                     (list (%redge-part edge 0 1/2) (%redge-part edge 1/2 1))
                                                     (list edge)))))))
            whole)))))

(defun %faces-along (face edges closed)
  "The faces of the solid that FACE of a region, which lies at the beginning of the path EDGES, makes along it; or NIL and why not."
  (let* ((way (%redge-direction (first edges) 0)) (start (redge-from (first edges)))
         (front (if (plusp (%dot-product way (rface-normal face))) (rface-normal face) (%v* -1 (rface-normal face))))
         (loops (if (eq front (rface-normal face)) (rface-loops face) (mapcar #'%reversed-loop (rface-loops face))))
         (count (length edges)) (sides '()) (last-loops nil))
    (when (< (abs (%dot-product way front)) 1d-9) (return-from %faces-along (values nil :flat)))
    (when (%whole-redge-p (first edges))
      (return-from %faces-along (%revolved-faces face (redge-centre (first edges)) (redge-axis (first edges)) +turn+)))
    (when (%corner-at-arc-p edges closed)
      (return-from %faces-along (if (< (- 1 (%dot-product way front)) 1d-13) (%faces-along-in-pieces loops edges closed) (values nil :corner))))
    (labels ((joint (i)
               ;; the normal of the plane between the edges I and I + 1
               (let ((one (nth i edges)) (other (nth (mod (1+ i) count) edges)))
                 (cond ((%smooth-p one other) (%redge-direction one 1))
                       (t (let ((between (%v+ (%redge-direction one 1) (%redge-direction other 0))))
                            (when (< (%vlen between) 1d-6) (return-from %faces-along (values nil :back)))
                            (%vunit between)))))))
      (let* ((square (< (- 1 (%dot-product way front)) 1d-13))
             (section (if square loops (%loops-onto loops way start way))) (first-section section))
        (when (and (redge-centre (first edges)) (not square)) (return-from %faces-along (values nil :leaning)))
        (loop for edge in edges for i from 0
              for from = (%redge-direction edge 0) for to = (%redge-direction edge 1)
              do (if (redge-centre edge)
                     (multiple-value-bind (faces why)
                         (%revolved-faces (make-region-face :normal from :loops section) (redge-centre edge) (redge-axis edge) (redge-sweep edge))
                       (unless faces (return-from %faces-along (values nil why)))
                       (setf sides (append sides (butlast faces 2)) section (%moved-loops section (%rotation (redge-centre edge) (redge-axis edge) (redge-sweep edge)))
                             last-loops section))
                     (let* ((starts (cond ((and (zerop i) (not closed)) loops)
                                          (t (%loops-onto section from (redge-from edge) (joint (mod (1- i) count))))))
                            (ends (if (and (= i (1- count)) (not closed))
                                      ;; of a single line both ends are as the outline is
                                      (%moved-loops (if (zerop i) loops section) (apply #'%translation (%v- (redge-to edge) (redge-from edge))))
                                      (%loops-onto section from (redge-to edge) (joint i))))
                            (faces (%straight-sides section starts ends from)))
                       (unless faces (return-from %faces-along (values nil :short)))
                       (setf sides (append sides faces) last-loops ends
                             section (%moved-loops section (apply #'%translation (%v- (redge-to edge) (redge-from edge)))))))
                 (when (or closed (< i (1- count)))
                   (joint i)
                   (setf section (%turned-loops section (redge-to edge) to (%redge-direction (nth (mod (1+ i) count) edges) 0)))))
        (cond ((not closed)
               (append (%joined-planes sides)
                       (list (%plane-face start (%v* -1 front) (mapcar #'%reversed-loop loops))
                             (%plane-face (redge-from (first (first last-loops)))
                                          (if (rest edges) (%redge-direction (first (last edges)) 1) (if square (%redge-direction (first edges) 1) front))
                                          last-loops))))
              ((loop for one in first-section for other in section
                     always (loop for a in one for b in other always (< (%vlen (%v- (redge-from a) (redge-from b))) 1d-6)))
               (%joined-planes sides))
              (t (values nil :twisted)))))))

;;; --- where a profile goes -----------------------------------------------------------------------------------------

(defun %profile-centre (entity face &key along (bricscad (%command-bricscad-p)))
  "The point of the profile ENTITY, whose region is FACE, that follows a path. ALONG: for EXTRUDE; BRICSCAD: as it
does."
  (let ((edges (apply #'append (rface-loops face))))
    (cond
      ((and (null (rest edges)) (redge-centre (first edges))) (redge-centre (first edges)))
      ((and bricscad along)
       ;; the centroid of the outline
       (let ((sum '(0.0d0 0.0d0 0.0d0)) (length 0.0d0))
         (dolist (edge edges (%v* (/ length) sum))
           (loop for i below 32
                 do (let ((piece (%redge-length (%redge-part edge (/ i 32) (/ (1+ i) 32)))))
                      (incf length piece) (setf sum (%v+ sum (%v* piece (%redge-at edge (/ (+ i 1/2) 32))))))))))
      ((or bricscad (%region-p entity)) (rnumbers-centroid (%numbers-of-faces (list face))))
      (t
       ;; AutoCAD takes the mean of twenty points along it, as far from one another, from its beginning to its end: a closed
       ;; outline has its first one twice
       (let* ((edges (first (rface-loops face))) (lengths (mapcar #'%redge-length edges)) (step (/ (reduce #'+ lengths) 19))
              (sum (%v+ (redge-from (first edges)) (redge-from (first edges)))))
         (loop with left = edges with before = 0
               for i from 1 below 19
               do (loop while (and (rest left) (< (+ before (first lengths)) (* i step)))
                        do (incf before (pop lengths)) (pop left))
                  (setf sum (%v+ sum (%redge-at (first left) (/ (- (* i step) before) (first lengths))))))
         (%v* 1/20 sum))))))

(defun %onwards (vector)
  "VECTOR or the opposite one: its first coordinate that is not 0 is positive."
  (let ((first (find-if (lambda (x) (< 1d-9 (abs x))) vector))) (if (and first (minusp first)) (%v* -1 vector) vector)))

(defun %profile-axes (way &optional (bricscad (%command-bricscad-p)))
  "The directions that the x and y of a profile get where a path goes along WAY: (U V)."
  (destructuring-bind (x y z) way
    (cond ((< (sqrt (+ (* x x) (* y y))) 1d-9) '((1.0d0 0.0d0 0.0d0) (0.0d0 1.0d0 0.0d0)))
          ;; AutoCAD looks at the line and not where it goes
          ((not bricscad) (let ((u (%onwards (%vunit (list (- y) x 0.0d0))))) (list u (%cross-product (%onwards way) u))))
          ;; as for the way back when it goes down
          ((< z -1d-9) (%profile-axes (%v* -1 way) t))
          (t (let ((u (%vunit (if (and (< (abs x) 1/64) (< (abs y) 1/64)) (%cross-product '(0 1 0) way) (list (- y) x 0)))))
               (list u (%cross-product way u)))))))

(defun %placed-profile (face centre edges)
  "FACE square to the path EDGES at its beginning, with CENTRE on it."
  (let* ((way (%redge-direction (first edges) 0)) (start (redge-from (first edges))) (axes (%plane-axes (rface-normal face))))
    (destructuring-bind (u v) (%profile-axes way)
      (flet ((turned (way) (let ((at (%world->plane axes way))) (%v+ (%v* (first at) u) (%v* (second at) v)))))
        (let ((loops (mapcar (lambda (loop) (mapcar (lambda (edge) (%mapped-redge edge (lambda (p) (%v+ start (turned (%v- p centre)))) #'turned)) loop))
                             (rface-loops face))))
          (make-region-face :normal way :loops (if (plusp (%dot-product way (%cross-product u v))) loops (mapcar #'%reversed-loop loops))))))))

(defun %moved-face (face by) (%mapped-face face (lambda (p) (%v+ p by)) #'identity))

(defun %path-from (edges closed point)
  "EDGES from the end nearer to POINT on; a circle from its nearest point."
  (when (%whole-redge-p (first edges))
    (let* ((circle (first edges)) (out (%v- point (redge-centre circle))) (x (%dot-product out (redge-major circle))) (y (%dot-product out (%redge-minor circle))))
      (return-from %path-from
        (list (%conic-redge (redge-centre circle) (redge-major circle) 1 (redge-axis circle) (if (= 0 x y) (redge-start circle) (atan y x)) +turn+)))))
  (if (and (not closed) (< (%vlen (%v- (redge-to (first (last edges))) point)) (%vlen (%v- (redge-from (first edges)) point))))
      (%reversed-path edges)
      edges))

(defun %in-outline-box-p (face point)
  "Whether POINT is in the box of FACE of a region, in its plane."
  (let* ((axes (%plane-axes (rface-normal face))) (at (%world->plane axes point))
         (points (mapcar (lambda (point) (%world->plane axes point)) (%face-box-points face))))
    (loop for x in at for i below 3
          always (<= (- (loop for point in points minimize (nth i point)) 1d-6) x (+ (loop for point in points maximize (nth i point)) 1d-6)))))

(defun %extrude-along-path (entity face edges closed)
  "What EXTRUDE makes of FACE, the region of ENTITY, along the path EDGES: it stays where it is, and the path comes to it unless it
begins there."
  (let* ((centre (%profile-centre entity face :along t)) (path (%path-from edges closed centre)) (start (redge-from (first path))))
    (%faces-along face
                  (if (%in-outline-box-p face start)
                      path
                      (mapcar (lambda (edge) (%mapped-redge edge (lambda (p) (%v+ p (%v- centre start))) #'identity)) path))
                  closed)))

(defun %why-not-along (why)
  (case why
    (:corner "clautolisp cannot make the corner of the path at this arc")
    (:back "the path turns back on itself")
    (:leaning "clautolisp takes an arc only where it starts square to the outline")
    (:short "the outline is too wide for a side of the path")
    (:twisted "the outline does not come back as it started")
    (:flat "the path is in the plane of the outline")
    (t (%why-no-solid why))))

;;; --- EXTRUDE along a path, and SWEEP ------------------------------------------------------------------------------

(defun %take-path (host tokens name)
  "(values ENTITY EDGES CLOSED REST): the path that a pick selects; EDGES is NIL, with a notice, for one that cannot be."
  (multiple-value-bind (entity point rest) (%take-pick host tokens)
    (declare (ignore point))
    (if (null entity)
        (values nil nil nil tokens)
        (multiple-value-bind (edges normal closed) (%path-edges host entity)
          (declare (ignore normal))
          (unless edges (%command-notice host "~A: the path can be of lines and arcs of circles only" name))
          (values entity (%without-flat-joints edges) closed rest)))))

(defun %solids-along (host name profiles path closed solid surface)
  "Add what the functions SOLID and SURFACE make of each of PROFILES, %MAKE-SOLIDS; the PATH goes as DELOBJ says."
  (let ((keep (%sysvar-value host "DELOBJ" 3)) (solids (some #'consp profiles)))
    (when (and (%make-solids host name profiles solid surface #'%why-not-along
                             ;; BricsCAD keeps an outline that goes around a closed polyline
                             (and closed (%command-bricscad-p) (not (eq :circle (entity-handle-kind path)))))
               solids (integerp keep) (<= 2 (abs keep)))
      (%erase-entity-and-run host path))))

(defun %extrude-by-path (host tokens profiles)
  (multiple-value-bind (path edges closed rest) (%take-path host tokens "EXTRUDE")
    (when edges
      (%solids-along host "EXTRUDE" profiles path nil
                     (lambda (entity face) (%extrude-along-path entity face edges closed))
                     (lambda (profile) (funcall '%surface-along host profile path edges closed :extrude t))))
    rest))

(defun %report-sweep (entity face edges base aligned)
  "Warn where the other product puts the outline elsewhere on the path."
  (flet ((apart (a b) (some (lambda (a b) (< 1d-6 (%vlen (%v- a b)))) a b)))
    (when (or (and (null base) (apart (list (%profile-centre entity face :bricscad nil)) (list (%profile-centre entity face :bricscad t))))
              (and aligned (%straight-p (first (first (rface-loops face))))
                   (let ((way (%redge-direction (first edges) 0))) (apart (%profile-axes way nil) (%profile-axes way t)))))
      (clautolisp.autolisp-runtime:report-vendor-divergence
       "solid" "COMMAND" "the place of an outline on the path of SWEEP" "the mean of twenty points along it, turned by the line of the path"
       "its centroid, turned by where the path goes"))))

(defun %cmd-sweep (host tokens)
  "SWEEP: outlines and open curves, after MOde; then the path, after Alignment and Yes or No, and Base point and a point."
  (multiple-value-bind (profiles tokens) (%take-solid-profiles host tokens "SWEEP")
    (if (null profiles)
        tokens
        (let ((aligned t) (base nil) (path nil) (edges nil) (closed nil))
          (with-solid-input (tokens)
            (loop
              (cond ((option "a" "alignment")
                     (cond ((option "n" "no") (setf aligned nil)) ((or (option "y" "yes") (option "")) (setf aligned t)) (t (stop))))
                    ((option "b" "base") (setf base (point)))
                    ((or (%command-option-p (first tokens) "s" "scale") (%command-option-p (first tokens) "t" "twist"))
                     (%command-notice host "SWEEP: the options Scale and Twist are not supported")
                     (stop))
                    (t (return))))
            (multiple-value-setq (path edges closed tokens) (%take-path host tokens "SWEEP"))
            (when edges
              (%solids-along host "SWEEP" profiles path closed
                             (lambda (entity face)
                               (let* ((centre (or base (%profile-centre entity face)))
                                      (edges (if (or closed (%command-bricscad-p)) edges (%path-from edges closed centre))))
                                 (%report-sweep entity face edges base aligned)
                                 (%faces-along (cond (aligned (%placed-profile face centre edges))
                                                     ((and (null base) (%in-outline-box-p face (redge-from (first edges)))) face)
                                                     (t (%moved-face face (%v- (redge-from (first edges)) centre))))
                                               edges closed)))
                             (lambda (profile)
                               (funcall '%surface-along host profile path edges closed :base base :aligned aligned)))))))))

(define-cador-command "SWEEP" '%cmd-sweep)

(defun %add-extruded-solid-along-path (host owner profile path)
  (let* ((method "AddExtrudedSolidAlongPath") (faces (%profile-argument host profile method))
         (region (cador-find-entity-by-handle host (%vla-handle host profile)))
         (handle (ignore-errors (%vla-handle host path))) (entity (and handle (cador-find-entity-by-handle host handle))))
    (multiple-value-bind (edges normal closed) (and entity (%path-edges host entity))
      (declare (ignore normal))
      (unless edges (%invalid-argument method "path"))
      (multiple-value-bind (made why) (%extrude-along-path region (first faces) (%without-flat-joints edges) closed)
        (unless made (%automation-error "Automation Error. ~A: ~A" method (%why-not-along why)))
        (%create-solid host owner method made)))))

;;; --- POLYSOLID ----------------------------------------------------------------------------------------------------

(defun %strip-offsets (width side)
  "How far to the left the two edges of a wall of WIDTH are from its path: (LEFT RIGHT). The path is at its SIDE."
  (ecase side (:left (list 0.0d0 (- width))) (:right (list width 0.0d0)) (:center (list (/ width 2) (/ width -2)))))

(defun %left-side-of (edge part up) (%vunit (%cross-product up (%redge-direction edge part))))

(defun %offset-redge (edge by up)
  "EDGE moved BY to its left, or NIL for an arc or a spline that has no such one."
  (when (redge-curve edge) (return-from %offset-redge (let ((curve (%scurve-offset (redge-curve edge) by up))) (and curve (%curve-redge curve)))))
  (if (null (redge-centre edge))
      (let ((by (%v* by (%left-side-of edge 0 up)))) (%line-redge (%v+ (redge-from edge) by) (%v+ (redge-to edge) by)))
      (let* ((radius (%vlen (redge-major edge))) (new (if (plusp (%dot-product up (redge-axis edge))) (- radius by) (+ radius by))))
        (when (< 1d-9 new)
          (%conic-redge (redge-centre edge) (%v* (/ new radius) (redge-major edge)) 1 (redge-axis edge) (redge-start edge) (redge-sweep edge))))))

(defun %signed-area-of (edge normal)
  "What the closed EDGE goes round, plus when it does so to the left seen against NORMAL."
  (if (redge-centre edge)
      (* pi (%dot-product (redge-major edge) (redge-major edge)) (redge-ratio edge) (signum (%dot-product normal (redge-axis edge))))
      (let ((points (scurve-points (redge-curve edge))))
        (/ (loop for i from 1 below (length points)
                 sum (%dot-product normal (%cross-product (%v- (svref points (1- i)) (svref points 0)) (%v- (svref points i) (svref points 0)))))
           2))))

(defun %strip-face (left right normal)
  "The region between the edges LEFT and RIGHT, both going the same way."
  (make-region-face
   :normal normal
   :loops (if (%whole-redge-p left)
              (let* ((left-area (%signed-area-of left normal)) (right-area (%signed-area-of right normal))
                     (outside (if (< (abs left-area) (abs right-area)) right left)) (inside (if (eq outside left) right left)))
                (flet ((going (edge way) (if (plusp (* way (if (eq edge left) left-area right-area))) edge (%reversed-redge edge))))
                  (list (list (going inside -1)) (list (going outside 1)))))
              (list (list right (%line-redge (redge-to right) (redge-to left)) (%reversed-redge left)
                          (%line-redge (redge-from left) (redge-from right)))))))

(defun %corner-face (one other offsets up)
  "What fills the outside of the corner between the edges ONE and OTHER, or NIL."
  (let* ((corner (redge-to one)) (from (%redge-direction one 1)) (to (%redge-direction other 0))
         (turn (%dot-product up (%cross-product from to))) (by (if (plusp turn) (second offsets) (first offsets)))
         (angle (atan (abs turn) (%dot-product from to))))
    (unless (or (< (abs by) 1d-12) (< angle 1d-6))
      (let* ((a (%v+ corner (%v* by (%left-side-of one 1 up)))) (b (%v+ corner (%v* by (%left-side-of other 0 up))))
             (tip (%v+ a (%v* (* (abs by) (tan (/ angle 2))) from)))
             (points (if (plusp turn) (list corner a tip b) (list corner b tip a))))
        (make-region-face :normal up :loops (list (loop for (p q) on (append points (list corner)) while q collect (%line-redge p q))))))))

(defun %wall-outline (edges closed offsets up)
  "The faces of the region that a wall along EDGES covers; or NIL and why not."
  (let ((parts '()))
    (loop for (edge next) on edges
          for left = (%offset-redge edge (first offsets) up) for right = (%offset-redge edge (second offsets) up)
          for after = (or next (and closed (not (%whole-redge-p edge)) (first edges)))
          do (unless (and left right) (return-from %wall-outline (values nil :short)))
             (push (%strip-face left right up) parts)
             (when after
               (when (< (%dot-product (%redge-direction edge 1) (%redge-direction after 0)) (- 1d-9 1)) (return-from %wall-outline (values nil :back)))
               (let ((corner (%corner-face edge after offsets up))) (when corner (push corner parts)))))
    (setf parts (nreverse parts))
    (let ((whole (list (first parts))))
      (dolist (part (rest parts) whole) (setf whole (%combined-faces whole (list part) :union))))))

(defun %carriers-meet (one other corner up)
  "Where the lines or circles that the edges ONE and OTHER are parts of meet, nearest to CORNER, or NIL."
  (let ((axes (%plane-axes up)))
    (flet ((flat (point) (let ((at (%world->plane axes (%v- point corner)))) (list (first at) (second at)))))
      (labels ((meet (a b)
                 (cond ((and (redge-centre a) (redge-centre b))
                        (let* ((c (flat (redge-centre a))) (d (flat (redge-centre b))) (r (%vlen (redge-major a))) (s (%vlen (redge-major b)))
                               (way (mapcar #'- d c)) (apart (sqrt (reduce #'+ (mapcar #'* way way)))))
                          (unless (< apart 1d-9)
                            (let* ((along (/ (+ (* apart apart) (* r r) (- (* s s))) (* 2 apart))) (rest (- (* r r) (* along along))))
                              (unless (minusp rest)
                                (let ((u (mapcar (lambda (x) (/ x apart)) way)) (h (sqrt rest)))
                                  (loop for h in (list h (- h))
                                        collect (list (+ (first c) (* along (first u)) (* -1 h (second u)))
                                                      (+ (second c) (* along (second u)) (* h (first u)))))))))))
                       ((redge-centre a) (meet b a))
                       ((redge-centre b)
                        (let* ((p (flat (redge-from a))) (q (flat (redge-to a))) (c (flat (redge-centre b))) (r (%vlen (redge-major b)))
                               (way (mapcar #'- q p)) (length (sqrt (reduce #'+ (mapcar #'* way way)))) (u (mapcar (lambda (x) (/ x length)) way))
                               (to (mapcar #'- c p)) (along (reduce #'+ (mapcar #'* to u))) (rest (- (* r r) (- (reduce #'+ (mapcar #'* to to)) (* along along)))))
                          (unless (minusp rest)
                            (loop for h in (list (sqrt rest) (- (sqrt rest)))
                                  collect (mapcar (lambda (p u) (+ p (* (+ along h) u))) p u)))))
                       (t (let* ((p (flat (redge-from a))) (v (mapcar #'- (flat (redge-to a)) p))
                                 (q (flat (redge-from b))) (w (mapcar #'- (flat (redge-to b)) q))
                                 (across (- (* (first v) (second w)) (* (second v) (first w)))))
                            (unless (< (abs across) 1d-12)
                              (let ((k (/ (- (* (- (first q) (first p)) (second w)) (* (- (second q) (second p)) (first w))) across)))
                                (list (mapcar (lambda (p v) (+ p (* k v))) p v)))))))))
        (let ((points (meet one other)))
          (when points
            (let ((best (first (sort (copy-list points) #'< :key (lambda (point) (reduce #'+ (mapcar #'* point point)))))))
              (%v+ corner (%plane->world axes (list (first best) (second best) 0))))))))))

(defun %redge-between (edge from to)
  "The line or circle of EDGE between FROM and TO, points on it."
  (if (null (redge-centre edge))
      (%line-redge from to)
      (let* ((sweep (redge-sweep edge)) (middle (+ (redge-start edge) (/ sweep 2))))
        (flet ((angle (point)
                 (let ((out (%v- point (redge-centre edge))))
                   ;; the turn of it that is nearest to the middle of the arc
                   (let ((angle (atan (/ (%dot-product out (%redge-minor edge)) (%dot-product (redge-major edge) (redge-major edge)))
                                      (/ (%dot-product out (redge-major edge)) (%dot-product (redge-major edge) (redge-major edge))))))
                     (+ angle (* +turn+ (round (- middle angle) +turn+)))))))
          (let ((start (angle from)) (end (angle to)))
            (%conic-redge (redge-centre edge) (redge-major edge) 1 (redge-axis edge) start (- end start)))))))

(defun %wall-pieces (edges closed offsets up)
  "The regions of the sides of a wall along EDGES, each by itself; or NIL and why not."
  (let ((count (length edges)))
    (flet ((end (one other offset)
             ;; where the sides of two edges meet at OFFSET
             (let ((a (%offset-redge one offset up)) (b (%offset-redge other offset up)))
               (cond ((not (and a b)) nil)
                     ((%smooth-p one other) (redge-to a))
                     (t (%carriers-meet a b (redge-to one) up))))))
      (loop for edge in edges for i from 0
            for before = (and (or closed (plusp i)) (nth (mod (1- i) count) edges)) for after = (and (or closed (< i (1- count))) (nth (mod (1+ i) count) edges))
            collect (let ((lines (loop for offset in offsets
                                       for line = (%offset-redge edge offset up)
                                       collect (cond ((null line) (return-from %wall-pieces (values nil :short)))
                                                     ((%whole-redge-p edge) line)
                                                     (t (let ((from (if before (end before edge offset) (redge-from line)))
                                                              (to (if after (end edge after offset) (redge-to line))))
                                                          (unless (and from to) (return-from %wall-pieces (values nil :back)))
                                                          (let ((made (%redge-between line from to)))
                                                            (unless (if (redge-centre made)
                                                                        (plusp (redge-sweep made))
                                                                        (plusp (%dot-product (%v- to from) (%redge-direction line 0))))
                                                              (return-from %wall-pieces (values nil :short)))
                                                            made)))))))
                      (%strip-face (first lines) (second lines) up))))))

(defun %crosses-itself-p (edges closed up)
  "Whether two of EDGES, not neighbours, meet."
  (let* ((axes (%plane-axes up)) (origin (redge-from (first edges))) (count (length edges))
         (flat (mapcar (lambda (edge) (%mapped-redge edge (lambda (p) (%world->plane axes (%v- p origin))) (lambda (v) (%world->plane axes v)))) edges)))
    (loop for i below count
          thereis (loop for j from (+ i 2) below count
                        thereis (and (not (and closed (zerop i) (= j (1- count)))) (%redges-meet (nth i flat) (nth j flat)))))))

(defun %sides-that-do-not-cross (edges up)
  "EDGES up to the one that crosses one before it, which neither product takes."
  (loop for count from (length edges) downto 1
        for sides = (subseq edges 0 count)
        unless (%crosses-itself-p sides nil up) do (return sides)))

(defun %walls (edges closed width height side up)
  "The faces of the solids of a wall along EDGES, one list for each: AutoCAD makes one, BricsCAD one of each side. Or NIL and why
not."
  (let* ((level (every (lambda (edge) (< (abs (%dot-product up (%redge-direction edge 0))) 1d-9)) edges))
         (offsets (%strip-offsets width side)) (edges (%without-flat-joints edges)))
    (cond
      ((not level)
       ;; a line that climbs
       (let* ((edge (first edges)) (left (%cross-product up (%redge-direction edge 0))))
         (if (or (rest edges) (< (%vlen left) 1d-9))
             (values nil :climbing)
             (let ((normal (%vunit (%cross-product (%redge-direction edge 0) left))) (left (%vunit left)))
               (flet ((line (by) (%line-redge (%v+ (redge-from edge) (%v* by left)) (%v+ (redge-to edge) (%v* by left)))))
                 (list (%extruded-faces (%strip-face (line (first offsets)) (line (second offsets)) normal) (%v* height up))))))))
      ((%crosses-itself-p edges closed up) (values nil :crossing))
      (t (multiple-value-bind (faces why)
             (if (%command-bricscad-p) (%wall-pieces edges closed offsets up) (%wall-outline edges closed offsets up))
           (if faces
               (mapcar (lambda (face) (%extruded-faces face (%v* height up))) faces)
               (values nil why)))))))

(defun %why-no-wall (why)
  (case why
    (:crossing "it cannot cross itself") (:climbing "its path has to be level") (:short "an arc or a side is too short for its width")
    (t (%why-not-along why))))

(defun %cmd-polysolid (host tokens)
  "POLYSOLID: Height, Width and Justify, which stay for the next one; then points as for PLINE, or Object and a curve."
  (let ((choices (cador-rectangle-choices host)))
    (labels ((size (name) (%num (%sysvar-value host name 0)))
             (choose (key value) (setf (getf choices key) value (cador-rectangle-choices host) choices))
             (draw (edges closed up tokens)
               ;; BricsCAD asks for the height at the end; the value is the tokens left, or NIL when it has no answer
               (when (and (%command-bricscad-p) (getf choices :wall-dynamic t))
                 (let ((token (first tokens)))
                   (cond ((equal token "") (pop tokens))
                         ((%command-token-number token) (let ((height (%command-token-number (pop tokens)))) (unless (zerop height) (cador-set-sysvar host "PSOLHEIGHT" height))))
                         ((%command-token-point token)
                          (let ((height (%vlen (%v- (%command-token-point (pop tokens)) (redge-to (first (last edges))))))) (unless (zerop height) (cador-set-sysvar host "PSOLHEIGHT" height))))
                         (t (%note-input-end token) (return-from draw (values tokens nil))))))
               (when (rest (%without-flat-joints edges))
                 (clautolisp.autolisp-runtime:report-vendor-divergence "solid" "COMMAND" "a POLYSOLID of several sides" "one solid" "a solid of each side"))
               (multiple-value-bind (solids why)
                   (%walls edges closed (size "PSOLWIDTH") (size "PSOLHEIGHT") (getf choices :wall-side :center) up)
                 (dolist (solid solids) (%draw-solid host solid))
                 (unless solids (%command-notice host "POLYSOLID: ~A" (%why-no-wall why)))
                 (values tokens (and solids t)))))
      (with-solid-input (tokens)
        (loop
          (cond ((option "h" "height") (let ((height (number))) (unless (zerop height) (cador-set-sysvar host "PSOLHEIGHT" height))))
                ((option "w" "width") (let ((width (number))) (when (plusp width) (cador-set-sysvar host "PSOLWIDTH" width))))
                ((option "j" "justify" "justification")
                 (choose :wall-side (cond ((option "l" "left") :left) ((option "r" "right") :right) ((or (option "c" "center") (option "")) :center) (t (stop)))))
                ((and (%command-bricscad-p) (option "s" "separate"))
                 (cond ((option "on")) ((option "off") (%command-notice host "POLYSOLID: clautolisp makes a solid of each side")) (t (stop))))
                ((and (%command-bricscad-p) (option "d" "dynamic"))
                 (choose :wall-dynamic (cond ((option "on") t) ((option "off") nil) (t (stop)))))
                (t (return))))
        (if (or (option "o" "object") (option "e" "entity") (option ""))
            (multiple-value-bind (entity point rest) (%take-pick host tokens)
              (declare (ignore point))
              (unless entity (stop))
              (setf tokens rest)
              (multiple-value-bind (edges normal closed) (%path-edges host entity)
                (unless edges (%command-notice host "POLYSOLID: the object can be of lines and arcs of circles only") (stop))
                ;; what is picked is in the world
                (let ((*command-ucs* nil))
                  (multiple-value-bind (rest made) (draw edges closed normal tokens)
                    (setf tokens rest)
                    (when (and made (not (eql 0 (%sysvar-value host "DELOBJ" 3)))) (%erase-entity-and-run host entity))))))
            (setf tokens
                  (%take-pline host tokens "POLYSOLID"
                               (lambda (vertices closed width tokens)
                                 (declare (ignore width))
                                 (let* ((edges (%redges-of-spans (mapcar (lambda (vertex) (cons (%3d (pv-point vertex)) (pv-bulge vertex))) vertices)
                                                                 closed (list '(1.0d0 0.0d0 0.0d0) '(0.0d0 1.0d0 0.0d0) *z-axis*) *z-axis*))
                                        (edges (if closed edges (%sides-that-do-not-cross edges *z-axis*)))
                                        (way (%redge-direction (first (last edges)) 1)))
                                   (%set-last-angle host (atan (second way) (first way)))
                                   (values (draw edges closed *z-axis* tokens)))))))))))

(define-cador-command "POLYSOLID" '%cmd-polysolid)
