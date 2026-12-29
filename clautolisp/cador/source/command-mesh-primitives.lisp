;;;; command-mesh-primitives.lisp -- AutoCAD's MESH, whose shapes are asked for like the solids, MESHSMOOTH, MESHSMOOTHMORE,
;;;; MESHSMOOTHLESS and MESHREFINE, and what EXPLODE and CONVTOSOLID make of a MESH.
;;;;
;;;; Measured 2026-12-29 (probe-mesh-primitives, -2, probe-mesh-smoothing, -2, probe-mesh-objects-4, -5): the numbers of the points and the
;;;; order of the sides are those of AutoCAD 2022. BricsCAD V25 has none of these commands.

(in-package #:clautolisp.cador)

;;; --- shapes as points and sides -------------------------------------------------------------------------------------
;;;
;;; A shape is a list: (:box FROM TO) and (:wedge FROM TO) between two corners; (:cone CENTRE ACROSS ASIDE END TOP) or :cylinder, with the point
;;; CENTRE + cos ACROSS + sin ASIDE on its base, END above CENTRE and TOP, the part of its size there; (:sphere CENTRE RADIUS);
;;; (:torus CENTRE AXIS RADIUS TUBE); (:pyramid CORNERS CENTRE END TOP).

(defvar *mesh-shapes* nil "The points of the shape that is made, and how many there are.")

(defun %new-mesh-point (point) (vector-push-extend point *mesh-shapes*) (1- (length *mesh-shapes*)))

(defun %point-on-way (from to part) (%v+ from (%v* part (%v- to from))))

(defun %mesh-of-box (from to divisions)
  "The sides of a box, seen from outside to the left when the corner TO is above FROM and to the right of it."
  (destructuring-bind (length width height) divisions
    (let ((numbers (make-hash-table :test 'equal)) (sides '()))
      (labels ((point (i j k)
                 (setf (gethash (list i j k) numbers)
                       (%new-mesh-point (loop for a in from for b in to for at in (list i j k) for count in divisions
                                              collect (+ a (* (/ at count) (- b a)))))))
               (at (i j k) (gethash (list i j k) numbers))
               (side (&rest corners) (push (loop for corner in corners collect (apply #'at corner)) sides)))
        (loop for i to length do (loop for j to width do (point i j height) (point i j 0)))
        (loop for i from 1 below length do (loop for k from 1 below height do (point i width k) (point i 0 k)))
        (loop for j from 1 below width do (loop for k from 1 below height do (point length j k) (point 0 j k)))
        (loop for k from 1 below height do (point 0 0 k) (point 0 width k) (point length 0 k) (point length width k))
        (macrolet ((over ((a a-count b b-count) &rest corners)
                     `(dotimes (,a ,a-count) (dotimes (,b ,b-count) (side ,@(loop for corner in corners collect (cons 'list corner)))))))
          (over (i length j width) (i j height) ((1+ i) j height) ((1+ i) (1+ j) height) (i (1+ j) height))
          (over (i length j width) (i (1+ j) 0) ((1+ i) (1+ j) 0) ((1+ i) j 0) (i j 0))
          (over (i length k height) (i width k) (i width (1+ k)) ((1+ i) width (1+ k)) ((1+ i) width k))
          (over (i length k height) (i 0 k) ((1+ i) 0 k) ((1+ i) 0 (1+ k)) (i 0 (1+ k)))
          (over (j width k height) (length j k) (length (1+ j) k) (length (1+ j) (1+ k)) (length j (1+ k)))
          (over (j width k height) (0 j (1+ k)) (0 (1+ j) (1+ k)) (0 (1+ j) k) (0 j k)))
        (nreverse sides)))))

(defun %mesh-of-wedge (from to divisions)
  "The sides of a wedge that is high at the x of FROM; its two ends are rings around their middles."
  (destructuring-bind (length width height slope rings) divisions
    (destructuring-bind ((x y z) (u v w)) (list from to)
      (let* ((sides '()) (round (+ slope length height)) (middle (list (/ (+ x x u) 3) (/ (+ z z w) 3)))
             ;; the numbers of the points around, from the top down the slope, back along the base and up
             (around (make-array (list round (1+ width)))))
        (labels ((place (t-at)
                   (cond ((<= t-at slope) (let ((part (/ t-at slope))) (list (+ x (* part (- u x))) (+ w (* part (- z w))))))
                         ((<= t-at (+ slope length)) (list (+ u (* (/ (- t-at slope) length) (- x u))) z))
                         (t (list x (+ z (* (/ (- t-at slope length) height) (- w z)))))))
                 (row (t-at) (dotimes (j (1+ width))
                               (destructuring-bind (a c) (place t-at)
                                 (setf (aref around t-at j) (%new-mesh-point (list a (+ y (* (/ j width) (- v y))) c))))))
                 (at (t-at j) (aref around (mod t-at round) j))
                 (side (&rest corners) (push corners sides)))
          (loop for i to slope do (row i))
          (row (+ slope length))
          (loop for k from 1 below height do (row (+ slope length k)))
          (loop for i from 1 below length do (row (- (+ slope length) i)))
          (let ((ends (vector (%new-mesh-point (list (first middle) y (second middle))) (%new-mesh-point (list (first middle) v (second middle)))))
                ;; ring 0 is the outline
                (inner (make-array (list rings round 2))))
            (dotimes (i round)
              (setf (aref inner 0 i 0) (at i 0) (aref inner 0 i 1) (at i width))
              (loop for ring from 1 below rings
                    do (destructuring-bind (a c) (%point-on-way (place i) middle (/ ring rings))
                         (setf (aref inner ring i 1) (%new-mesh-point (list a v c)) (aref inner ring i 0) (%new-mesh-point (list a y c))))))
            (dotimes (j width) (dotimes (i slope) (side (at i j) (at (1+ i) j) (at (1+ i) (1+ j)) (at i (1+ j)))))
            (dotimes (j width)
              (loop for i from (+ slope length) below round do (side (at i j) (at (1+ i) j) (at (1+ i) (1+ j)) (at i (1+ j)))))
            (dotimes (j width)
              (loop for i from (+ slope length) above slope do (side (at i j) (at i (1+ j)) (at (1- i) (1+ j)) (at (1- i) j))))
            (flet ((next (i) (mod (1+ i) round)) (ring (ring i end) (aref inner ring i end)))
              (let ((last (1- rings)) (back (loop for i below round collect (mod (- slope i 1) round))))
                (dotimes (i round) (side (ring last i 1) (ring last (next i) 1) (aref ends 1)))
                (dolist (i back) (side (ring last (next i) 0) (ring last i 0) (aref ends 0)))
                (dotimes (ring last)
                  (dolist (i back) (side (ring ring (next i) 0) (ring ring i 0) (ring (1+ ring) i 0) (ring (1+ ring) (next i) 0)))
                  (dotimes (i round) (side (ring ring i 1) (ring ring (next i) 1) (ring (1+ ring) (next i) 1) (ring (1+ ring) i 1))))))
            (nreverse sides)))))))

(defun %mesh-of-rings (outline end top rows rings)
  "The sides of a cone, a cylinder or a pyramid over the points of OUTLINE around the middle, given last; END is the way up, TOP the part
of the outline there. ROWS up, and RINGS in the base and at the top."
  (let* ((middle (first (last outline))) (outline (butlast outline)) (count (length outline)) (sides '()) (pointed (zerop top)))
    (labels ((ring (part up) (coerce (loop for point in outline collect (%new-mesh-point (%v+ (%point-on-way middle point part) (%v* up end)))) 'vector))
             (at (ring i) (aref ring (mod i count)))
             (side (&rest corners) (push corners sides))
             (inside (part up) (loop for i from 1 below rings collect (ring (* part (/ i rings)) up))))
      (let* ((rows (loop for row to (if pointed (1- rows) rows) collect (ring (- 1 (* (- 1 top) (/ row rows))) (/ row rows))))
             (base (append (inside 1 0) (list (first rows)))) (foot (%new-mesh-point middle))
             (lid (unless pointed (append (inside top 1) (last rows)))) (head (%new-mesh-point (%v+ middle end))))
        (loop for (low high) on rows while high
              do (dotimes (i count) (side (at high (1+ i)) (at high i) (at low i) (at low (1+ i)))))
        (dotimes (i count) (side foot (at (first base) (1+ i)) (at (first base) i)))
        (loop for (in out) on base while out
              do (dotimes (i count) (side (at out (1+ i)) (at out i) (at in i) (at in (1+ i)))))
        (let ((inner (first (or lid (last rows)))))
          (dotimes (i count)
            ;; measured: that of a lid without a division has the middle last
            (if (and lid (= 1 rings)) (side (at inner i) (at inner (1+ i)) head) (side head (at inner i) (at inner (1+ i))))))
        (loop for (in out) on lid while out
              do (dotimes (i count) (side (at out i) (at out (1+ i)) (at in (1+ i)) (at in i))))
        (nreverse sides)))))

(defun %mesh-of-sphere (centre radius around rows)
  (let ((sides '()))
    (flet ((ring (row) (let ((down (* pi (/ row rows))))
                         (coerce (loop for i below around for turn = (* 2 pi (/ i around))
                                       collect (%new-mesh-point (%v+ centre (%v* radius (list (* (sin down) (cos turn)) (* (sin down) (sin turn))
                                                                                              (- (cos down)))))))
                                 'vector)))
           (at (ring i) (aref ring (mod i around)))
           (side (&rest corners) (push corners sides)))
      (let* ((rings (loop for row from 1 below rows collect (ring row)))
             (low (%new-mesh-point (%v- centre (list 0 0 radius)))) (high (%new-mesh-point (%v+ centre (list 0 0 radius)))))
        (dotimes (i around) (side low (at (first rings) (1+ i)) (at (first rings) i)))
        (loop for (under over) on rings while over
              do (dotimes (i around) (side (at over (1+ i)) (at over i) (at under i) (at under (1+ i)))))
        (let ((last (first (last rings)))) (dotimes (i around) (side (at last i) (at last (1+ i)) high)))
        (nreverse sides)))))

(defun %mesh-of-torus (centre axis radius tube around section)
  (let* ((across (first (%plane-axes axis))) (aside (%cross-product axis across)))
    (dotimes (i around)
      (let* ((turn (* 2 pi (/ i around))) (out (%v+ (%v* (cos turn) across) (%v* (sin turn) aside))))
        (dotimes (j section)
          (let ((up (* 2 pi (/ j section))))
            (%new-mesh-point (%v+ centre (%v+ (%v* (+ radius (* tube (cos up))) out) (%v* (* tube (sin up)) axis))))))))
    (flet ((at (i j) (+ (* section (mod i around)) (mod j section))))
      (loop for i below around
            append (loop for j below section collect (list (at (1+ i) j) (at (1+ i) (1+ j)) (at i (1+ j)) (at i j)))))))

(defun %round-shape (name centre radius legs axis end top)
  "The shape of a CYLINDER or a CONE around AXIS, or what stands on an ellipse with LEGS. Measured: a circle that leans begins on the other side
of the one from which the axes of a plane go; an ellipse begins at the second axis that was given."
  (let ((upright (< (+ (abs (first axis)) (abs (second axis))) 1d-9)))
    (destructuring-bind (across aside)
        (cond ((and legs upright)
               (destructuring-bind (second length) legs (list second (%v* length (%cross-product (list 0.0d0 0.0d0 1.0d0) (%vunit second))))))
              (legs (destructuring-bind (x y &rest more) (%plane-axes axis) (declare (ignore more))
                      (list (%v* (%vlen (first legs)) y) (%v* (- (second legs)) x))))
              (upright (list (list radius 0.0d0 0.0d0) (list 0.0d0 radius 0.0d0)))
              (t (let ((across (%vunit (list (second axis) (- (first axis)) 0.0d0)))) (list (%v* radius across) (%v* radius (%cross-product axis across))))))
      (list (if (string= name "CONE") :cone :cylinder) centre across aside end (if (< top 1d-12) 0 top)))))

(defun %mesh-divisions (host &rest names)
  (loop for name in names
        collect (max 1 (round (%num (%sysvar-value host (concatenate 'string "DIVMESH" name) 3))))))

(defun %mesh-of-shape (host shape)
  "(values POINTS SIDES) of the SHAPE with the divisions of the variables DIVMESH...; the sides are to the left seen from outside."
  (let ((*mesh-shapes* (make-array 64 :adjustable t :fill-pointer 0)) (sides '()) (turned nil))
    (flet ((divisions (&rest names) (apply #'%mesh-divisions host names)))
      (ecase (first shape)
        ((:box :wedge)
         (destructuring-bind (from to) (rest shape)
           (setf turned (minusp (reduce #'* (%v- to from)))
                 sides (if (eq :box (first shape))
                           (%mesh-of-box from to (divisions "BOXLENGTH" "BOXWIDTH" "BOXHEIGHT"))
                           (%mesh-of-wedge from to (divisions "WEDGELENGTH" "WEDGEWIDTH" "WEDGEHEIGHT" "WEDGESLOPE" "WEDGEBASE"))))))
        ((:cone :cylinder)
         (destructuring-bind (centre across aside end top) (rest shape)
           (destructuring-bind (around rows rings)
               (if (eq :cylinder (first shape)) (divisions "CYLAXIS" "CYLHEIGHT" "CYLBASE") (divisions "CONEAXIS" "CONEHEIGHT" "CONEBASE"))
             (let ((around (max 3 around)))
               (setf turned (minusp (%dot-product end (%cross-product across aside)))
                     sides (%mesh-of-rings
                            (append (loop for i below around for turn = (* 2 pi (/ i around))
                                          collect (%v+ centre (%v+ (%v* (cos turn) across) (%v* (sin turn) aside))))
                                    (list centre))
                            end top rows rings))))))
        (:pyramid
         (destructuring-bind (corners centre end top) (rest shape)
           (destructuring-bind (along rows rings) (divisions "PYRLENGTH" "PYRHEIGHT" "PYRBASE")
             (setf turned (minusp (%dot-product end (%cross-product (%v- (first corners) centre) (%v- (second corners) centre))))
                   sides (%mesh-of-rings
                          (append (loop for (from to) on (append corners (list (first corners))) while to
                                        append (loop for i below along collect (%point-on-way from to (/ i along))))
                                  (list centre))
                          end top rows rings)))))
        (:sphere
         (destructuring-bind (centre radius) (rest shape)
           (destructuring-bind (around rows) (divisions "SPHEREAXIS" "SPHEREHEIGHT")
             (setf sides (%mesh-of-sphere centre radius (max 3 around) (max 2 rows))))))
        (:torus
         (destructuring-bind (centre axis radius tube) (rest shape)
           (destructuring-bind (around section) (divisions "TORUSPATH" "TORUSSECTION")
             (setf sides (%mesh-of-torus centre axis radius tube (max 3 around) (max 3 section))))))))
    (values (map 'list (lambda (point) (mapcar #'%num point)) *mesh-shapes*) (if turned (mapcar #'reverse sides) sides))))

;;; --- a MESH and its levels --------------------------------------------------------------------------------------------

(defstruct (smooth-mesh (:conc-name smesh-))
  "POINTS and the lists of numbers of SIDES; CREASES has the numbers above 0 or -1, for always, by the edges (SMALLER LARGER)."
  points sides (creases (make-hash-table :test 'equal)) (level 0))

(defun %mesh-entity-p (entity) (eq :mesh (entity-handle-kind entity)))

(defun %read-smooth-mesh (data)
  "The MESH of the entity DATA."
  (let* ((own (rest (member '(100 . "AcDbSubDMesh") data :test #'equalp)))
         (sides (let ((counted (member 93 own :key #'car)))
                  (%faces-of-list (%take-codes (rest counted) 90 (cdr (first counted))) nil)))
         (edges (let ((counted (member 94 own :key #'car)))
                  (loop for (a b) on (%take-codes (rest counted) 90 (* 2 (cdr (first counted)))) by #'cddr collect (list (min a b) (max a b)))))
         (mesh (make-smooth-mesh :points (map 'vector #'%3d (%group-points own 10)) :sides sides :level (or (%group own 91) 0))))
    (loop for edge in edges for crease in (let ((counted (member 95 own :key #'car))) (%take-codes (rest counted) 140 (cdr (first counted))))
          unless (zerop crease) do (setf (gethash edge (smesh-creases mesh)) crease))
    mesh))

(defun %smooth-mesh-groups (mesh)
  "The groups of MESH from the marker AcDbSubDMesh on."
  (let ((edges (%face-edges (smesh-sides mesh))))
    (append (list (cons 100 "AcDbSubDMesh") (cons 71 2) (cons 72 0) (cons 91 (smesh-level mesh)) (cons 92 (length (smesh-points mesh))))
            (map 'list (lambda (point) (cons 10 (copy-list point))) (smesh-points mesh))
            (list (cons 93 (loop for side in (smesh-sides mesh) sum (1+ (length side)))))
            (loop for side in (smesh-sides mesh) collect (cons 90 (length side)) nconc (loop for number in side collect (cons 90 number)))
            (list (cons 94 (length edges)))
            (loop for (a b) in edges collect (cons 90 a) collect (cons 90 b))
            (list (cons 95 (length edges)))
            (loop for edge in edges collect (cons 140 (%num (gethash edge (smesh-creases mesh) 0.0d0))))
            (list (cons 90 0)))))

(defun %edge-key (a b) (list (min a b) (max a b)))

(defun %mean-point (points) (%v* (/ (length points)) (reduce #'%v+ points)))

(defun %smoothed-once (mesh)
  "(values MESH EDGES FIRST): one step of Catmull and Clark. The old points keep their numbers, those of the edges come next, by the table
EDGES, then from FIRST on those of the sides. The sides are not those of the new mesh yet: NIL."
  (let* ((points (smesh-points mesh)) (sides (smesh-sides mesh)) (edges (%face-edges sides)) (count (length points))
         (numbers (make-hash-table :test 'equal)) (beside (make-hash-table :test 'equal)) (creases (make-hash-table :test 'equal))
         (around (make-array count :initial-element '())) (touching (make-array count :initial-element '()))
         (middles (map 'vector (lambda (side) (%mean-point (loop for number in side collect (aref points number)))) sides)))
    (loop for edge in edges for number from count
          do (setf (gethash edge numbers) number) (dolist (end edge) (push edge (aref touching end))))
    (loop for side in sides for number from 0
          do (loop for (a . more) on side do (push number (gethash (%edge-key a (if more (first more) (first side))) beside)) (push number (aref around a))))
    (labels ((crease (edge)
               ;; NIL for one that stays sharp
               (let ((crease (gethash edge (smesh-creases mesh) 0)))
                 (unless (or (minusp crease) (/= 2 (length (gethash edge beside)))) crease)))
             (middle (edge) (%point-on-way (aref points (first edge)) (aref points (second edge)) 1/2))
             (sharpness (edge) (let ((crease (crease edge))) (if crease (min 1 crease) 1)))
             (between (smooth sharp part) (cond ((<= 1 part) sharp) ((zerop part) smooth) (t (%point-on-way smooth sharp part))))
             (edge-point (edge)
               (let ((part (sharpness edge)))
                 (if (<= 1 part)
                     (middle edge)
                     (between (%mean-point (append (mapcar (lambda (end) (aref points end)) edge)
                                                   (mapcar (lambda (side) (aref middles side)) (gethash edge beside))))
                              (middle edge) (%part-of-crease part)))))
             (old-point (number)
               (let* ((point (aref points number)) (own (aref touching number)) (n (length own)) (sharp (remove 0 own :key #'sharpness :test #'=)))
                 (if (or (null own) (null (rest (aref around number))))
                     point
                     (let ((smooth (%v+ (%v+ (%v* (/ n) (%mean-point (mapcar (lambda (side) (aref middles side)) (aref around number))))
                                             (%v* (/ 2 n) (%mean-point (mapcar #'middle own))))
                                        (%v* (/ (- n 3) n) point))))
                       (if (null (rest sharp))
                           smooth
                           (between smooth
                                    (if (rest (rest sharp))
                                        point
                                        (%v+ (%v* 3/4 point)
                                             (%v* 1/8 (reduce #'%v+ (loop for (a b) in sharp collect (aref points (if (= a number) b a)))))))
                                    (/ (reduce #'+ (mapcar #'sharpness sharp)) (length sharp)))))))))
      (dolist (edge edges)
        (let* ((crease (gethash edge (smesh-creases mesh) 0)) (left (if (minusp crease) crease (max 0 (- crease 1)))))
          (unless (zerop left) (dolist (end edge) (setf (gethash (list end (gethash edge numbers)) creases) left)))))
      (values (make-smooth-mesh :points (concatenate 'vector (loop for number below count collect (old-point number)) (mapcar #'edge-point edges) middles)
                                :creases creases)
              numbers (+ count (length edges))))))

(defun %part-of-crease (part)
  "How much of its middle an edge with the crease PART, below 1, gets: the crease goes to the side middles."
  (/ part (- 2 part)))

(defun %smoothed-mesh (mesh)
  "The MESH of level 0 that shows what MESH shows at its level; then, above level 0, the same with other numbers, and for each corner of each
side the grid of its points in that."
  (let ((level (smesh-level mesh)))
    (if (zerop level)
        mesh
        (multiple-value-bind (new numbers first) (%smoothed-once mesh)
          ;; each corner of a side becomes a side of its own, which is a grid of numbers from here on
          (let ((grids (loop for side in (smesh-sides mesh) for middle from first
                             append (loop with count = (length side)
                                          for i from 0 for corner in side
                                          collect (flet ((edge (other) (gethash (%edge-key corner (nth (mod other count) side)) numbers)))
                                                    (make-array '(2 2) :initial-contents (list (list corner (edge (1- i))) (list (edge (1+ i)) middle))))))))
            (flet ((sides (grids)
                     (loop for grid in grids for size = (1- (array-dimension grid 0))
                           append (loop for i below size
                                        append (loop for j below size
                                                     collect (list (aref grid i j) (aref grid (1+ i) j) (aref grid (1+ i) (1+ j)) (aref grid i (1+ j))))))))
              (setf (smesh-sides new) (sides grids))
              (let ((edges (%face-edges (smesh-sides new))) (corners (length (smesh-points new))))
                (loop repeat (1- level)
                      do (multiple-value-bind (finer numbers first) (%smoothed-once new)
                           (setf grids
                                 (loop for grid in grids for size = (1- (array-dimension grid 0))
                                       collect (let ((fine (make-array (list (1+ (* 2 size)) (1+ (* 2 size))))))
                                                 (flet ((edge (i j u v) (gethash (%edge-key (aref grid i j) (aref grid u v)) numbers)))
                                                   (dotimes (i (1+ size))
                                                     (dotimes (j (1+ size))
                                                       (setf (aref fine (* 2 i) (* 2 j)) (aref grid i j))
                                                       (when (< i size) (setf (aref fine (1+ (* 2 i)) (* 2 j)) (edge i j (1+ i) j)))
                                                       (when (< j size) (setf (aref fine (* 2 i) (1+ (* 2 j))) (edge i j i (1+ j))))
                                                       (when (and (< i size) (< j size))
                                                         (setf (aref fine (1+ (* 2 i)) (1+ (* 2 j))) first)
                                                         (incf first)))))
                                                 fine))
                                 (smesh-sides finer) (sides grids)
                                 new finer)))
                (values (if (= 1 level) new (%renumbered-mesh new grids edges corners)) new grids))))))))

(defun %renumbered-mesh (mesh grids edges corners)
  "MESH with its points as AutoCAD numbers them: the CORNERS first ones, those along each of the EDGES from its smaller number on, then those
inside of each of the GRIDS."
  (let* ((order (make-array corners :initial-contents (loop for i below corners collect i) :adjustable t :fill-pointer corners))
         (places (make-hash-table :test 'equal)) (numbers (make-array (length (smesh-points mesh)))) (creases (make-hash-table :test 'equal)))
    (dolist (grid grids)
      (let ((size (1- (array-dimension grid 0))))
        (flet ((along (from to at)
                 (let ((inner (loop for i from 1 below size collect (funcall at i))))
                   (setf (gethash (%edge-key from to) places) (if (< from to) inner (reverse inner))))))
          (let ((a (aref grid 0 0)) (b (aref grid size 0)) (c (aref grid size size)) (d (aref grid 0 size)))
            (along a b (lambda (i) (aref grid i 0))) (along b c (lambda (i) (aref grid size i)))
            (along d c (lambda (i) (aref grid i size))) (along a d (lambda (i) (aref grid 0 i)))))))
    (dolist (edge edges) (dolist (number (gethash edge places)) (vector-push-extend number order)))
    (dolist (grid grids)
      (let ((size (1- (array-dimension grid 0))))
        (loop for j from 1 below size do (loop for i from 1 below size do (vector-push-extend (aref grid i j) order)))))
    (loop for old across order for new from 0 do (setf (aref numbers old) new))
    (maphash (lambda (edge crease) (setf (gethash (%edge-key (aref numbers (first edge)) (aref numbers (second edge))) creases) crease))
             (smesh-creases mesh))
    (make-smooth-mesh :points (map 'vector (lambda (old) (aref (smesh-points mesh) old)) order)
                      :sides (loop for side in (smesh-sides mesh) collect (mapcar (lambda (old) (aref numbers old)) side))
                      :creases creases)))

;;; --- commands ---------------------------------------------------------------------------------------------------------

(defun %mesh-data (host mesh) (list* (cons 0 "MESH") (cons 100 "AcDbEntity") (cons 8 (%current-layer-name host)) (%smooth-mesh-groups mesh)))

(defun %most-smooth (host) (max 0 (round (%num (%sysvar-value host "SMOOTHMESHMAXLEV" 4)))))

(defun %cmd-mesh (host tokens)
  "MESH: SEttings and the level of Smoothness, then a shape, or RETURN for that of the last time, and what the command of the solid reads."
  (let ((shape (getf (cador-edit-choices host) :mesh-shape "BOX")) (level (getf (cador-edit-choices host) :mesh-level 0)))
    (with-solid-input (tokens)
      (loop while (option "se" "settings")
            do (cond ((option "s" "smoothness")
                      (let ((number (number)))
                        (if (<= 0 number (%most-smooth host))
                            (setf level (round number))
                            (%note-refused-input "the level ~A of MESH" number))))
                     (t (%command-notice host "MESH: the settings of the tessellation are the variables DIVMESH...") (stop))))
      (setf shape (cond ((option "b" "box") "BOX") ((option "c" "cone") "CONE") ((option "cy" "cylinder") "CYLINDER")
                        ((option "p" "pyramid") "PYRAMID") ((option "s" "sphere") "SPHERE") ((option "w" "wedge") "WEDGE")
                        ((option "t" "torus") "TORUS") ((option "") shape)
                        ;; measured: a point is no answer here
                        (t (stop))))
      (setf (getf (cador-edit-choices host) :mesh-shape) shape (getf (cador-edit-choices host) :mesh-level) level)
      (setf tokens
            (let ((*draws-shape* (lambda (host shape)
                                   (multiple-value-bind (points sides) (%mesh-of-shape host shape)
                                     (%command-entity host (%mesh-data host (make-smooth-mesh :points points :sides sides :level level)))))))
              (funcall (gethash shape *cador-commands*) host tokens))))))

(defun %answer-some-entities (host name test)
  "The objects of the next selection for which TEST holds; it gives another value, the reason, for the others. When there is none NAME asks
again; without a selection, or when it is not at its end, the command ends."
  (loop
    (let ((entities (%answer-selection host)) (why nil))
      (when (or (null entities) (%input-ended-early-p)) (throw 'no-more-answers nil))
      (let ((good (remove-if-not (lambda (entity) (multiple-value-bind (yes reason) (funcall test entity) (or yes (progn (setf why reason) nil)))) entities)))
        (when why (%command-notice host "~A: ~A" name why))
        (when good (return good))))))

(defun %mesh-or-why (entity) (if (%mesh-entity-p entity) t (values nil "it is no mesh")))

(defun %mesh-level (mesh) (or (%entity-group-value mesh 91) 0))

(defun %put-mesh-level (host mesh level)
  (let ((data (entity-handle-data mesh)))
    (%change-entity mesh (loop with own = nil for pair in data
                               do (when (equalp pair '(100 . "AcDbSubDMesh")) (setf own t))
                               collect (if (and own (eql 91 (car pair))) (progn (setf own nil) (cons 91 level)) pair)))
    host))

(defun %cmd-smooth-by (host tokens name step)
  (let ((*answers* tokens))
    (catch 'no-more-answers
      (dolist (mesh (%answer-some-entities host name #'%mesh-or-why))
        (let ((level (+ step (%mesh-level mesh))))
          (cond ((minusp level) (%command-notice host "~A: the mesh has the lowest level" name))
                ((< (%most-smooth host) level) (%command-notice host "~A: the mesh has the highest level" name))
                (t (%put-mesh-level host mesh level))))))
    *answers*))

(defun %cmd-meshsmoothmore (host tokens)
  "MESHSMOOTHMORE: meshes, which get one level more, up to SMOOTHMESHMAXLEV."
  (%cmd-smooth-by host tokens "MESHSMOOTHMORE" 1))
(defun %cmd-meshsmoothless (host tokens)
  "MESHSMOOTHLESS: meshes, which get one level less, down to 0."
  (%cmd-smooth-by host tokens "MESHSMOOTHLESS" -1))

(defun %change-mesh (entity mesh)
  "Make ENTITY the MESH."
  (let ((data (entity-handle-data entity)))
    (%change-entity entity (append (ldiff data (member '(100 . "AcDbSubDMesh") data :test #'equalp)) (%smooth-mesh-groups mesh) (remove-if-not #'xdata-cell-p data)))))

(defun %cmd-meshrefine (host tokens)
  "MESHREFINE: meshes above level 0; the sides that they show become their own, and the level is 0 again."
  (let ((*answers* tokens))
    ;; measured: a point picks a single side here, and AutoCAD 2022 does nothing with it
    (loop while (and *answers* (not (eq +input-end+ (first *answers*))) (not (%command-token-number (first *answers*))) (%command-token-point (first *answers*)))
          do (pop *answers*) (%command-notice host "MESHREFINE: a single side is not refined"))
    (catch 'no-more-answers
      (dolist (mesh (%answer-some-entities host "MESHREFINE"
                                           (lambda (entity) (cond ((not (%mesh-entity-p entity)) (%mesh-or-why entity))
                                                                  ((plusp (%mesh-level entity)))
                                                                  (t (values nil "the mesh has the lowest level"))))))
        (let ((read (%read-smooth-mesh (entity-handle-data mesh))))
          (if (< (%num (%sysvar-value host "SMOOTHMESHMAXFACE" 1000000))
                 (* (expt 4 (1- (smesh-level read))) (loop for side in (smesh-sides read) sum (length side))))
              (%command-notice host "MESHREFINE: the mesh would have more sides than SMOOTHMESHMAXFACE")
              (%change-mesh mesh (values (%smoothed-mesh read)))))))
    *answers*))

(defun %straight-corners (face)
  (let ((loops (sface-loops face)))
    (and (eq :plane (sface-kind face)) loops (null (rest loops)) (notany #'redge-centre (first loops)) (notany #'redge-curve (first loops))
         (mapcar #'redge-from (first loops)))))

(defun %shape-of-solid (faces)
  "The shape of the primitive solid with FACES, or NIL. The order of the sides tells where it began."
  (labels ((same-p (one other) (< (%vlen (%v- one other)) 1d-7))
           (straight-p (one other) (< (abs (%dot-product one other)) (* 1d-9 (%vlen one) (%vlen other)))))
    (let ((first (first faces)) (sides (mapcar #'%straight-corners faces)))
      (cond
        ((and (eq :round (sface-kind first)) (null (rest faces)) (null (sface-loops first)))
         (if (zerop (sface-ring first))
             (list :sphere (sface-centre first) (sface-radius first))
             (list :torus (sface-centre first) (sface-axis first) (sface-ring first) (sface-radius first))))
        ((and (eq :cone (sface-kind first)) (<= 2 (length faces) 3) (every (lambda (face) (eq :plane (sface-kind face))) (rest faces))
              (= 2 (length (sface-loops first))) (every (lambda (loop) (null (rest loop))) (sface-loops first)))
         (destructuring-bind (low high) (mapcar #'first (sface-loops first))
           (when (and (redge-centre low) (same-p (redge-centre low) (sface-centre first)))
             (let* ((centre (redge-centre low)) (end (%v- (or (redge-centre high) (redge-from high)) centre)) (major (sface-major first))
                    (top (if (redge-centre high) (/ (%vlen (redge-major high)) (%vlen major)) 0)))
               (when (< (%vlen (%cross-product end (sface-axis first))) (* 1d-7 (%vlen end)))
                 (list (if (< (abs (- top 1)) 1d-12) :cylinder :cone) centre major (%v* (sface-ratio first) (%cross-product (sface-axis first) major))
                       end top))))))
        ((member nil sides) nil)
        (t
         ;; the base, seen from below, then the top if there is one
         (let* ((low (reverse (first sides))) (count (length low)))
           (cond
             ;; a box
             ((and (= 6 (length sides)) (every (lambda (side) (= 4 (length side))) sides)
                   (let* ((high (second sides)) (from (first low)) (end (%v- (first high) from))
                          (x (%v- (second low) from)) (y (%v- (fourth low) from)))
                     (and (every (lambda (one other) (same-p (%v+ one end) other)) low high)
                          (same-p (%v+ (second low) y) (third low)) (straight-p x y) (straight-p x end) (straight-p y end)
                          (list :turned-box from x y end)))))
             ;; a wedge, between two triangles with a right angle
             ((and (= 5 (length sides)) (= 3 count) (= 3 (length (second sides)))
                   (let* ((high (second sides)) (end (%v- (first high) (first low)))
                          (at (position-if (lambda (i) (straight-p (%v- (nth (mod (1+ i) 3) low) (nth i low)) (%v- (nth (mod (+ 2 i) 3) low) (nth i low)))) '(0 1 2))))
                     (and at (every (lambda (one other) (same-p (%v+ one end) other)) low high)
                          ;; WEDGE has the low end of the slope in the middle
                          (let ((corner (nth at low)) (x (nth (if (= 2 at) 1 (mod (1+ at) 3)) low)) (z (nth (if (= 2 at) 0 (mod (+ 2 at) 3)) low)))
                            (list :turned-wedge corner (%v- x corner) end (%v- z corner)))))))
             (t
              (let* ((middle (%mean-point low)) (radius (%vlen (%v- (first low) middle)))
                     (pointed (/= count (length (second sides))))
                     (high (if pointed
                               (let ((others (remove-if (lambda (corner) (some (lambda (own) (same-p own corner)) low)) (apply #'append (rest sides)))))
                                 (and others (every (lambda (corner) (same-p corner (first others))) others) (list (first others))))
                               (second sides)))
                     (end (and high (%v- (%mean-point high) middle))))
                (when (and end (= (length sides) (+ count (if pointed 1 2)))
                           (every (lambda (corner) (< (abs (- radius (%vlen (%v- corner middle)))) 1d-7)) low)
                           (every (lambda (corner) (straight-p end (%v- corner middle))) low))
                  (list :pyramid low middle end (if pointed 0 (/ (%vlen (%v- (first high) (%v+ middle end))) radius)))))))))))))

(defun %mesh-of-solid (host shape)
  "(values POINTS SIDES) for a SHAPE of %SHAPE-OF-SOLID, whose boxes and wedges are turned."
  (if (member (first shape) '(:turned-box :turned-wedge))
      (destructuring-bind (from x y z) (rest shape)
        (multiple-value-bind (points sides) (%mesh-of-shape host (list (if (eq :turned-box (first shape)) :box :wedge)
                                                                       (list 0.0d0 0.0d0 0.0d0) (list 1.0d0 1.0d0 1.0d0)))
          (values (loop for (a b c) in points collect (%v+ from (%v+ (%v* a x) (%v+ (%v* b y) (%v* c z)))))
                  (if (minusp (%dot-product z (%cross-product x y))) (mapcar #'reverse sides) sides))))
      (%mesh-of-shape host shape)))

(defun %cmd-meshsmooth (host tokens)
  "MESHSMOOTH: a box, wedge, cylinder, cone, sphere, torus or pyramid becomes the mesh that MESH makes, of the level FACETERSMOOTHLEV."
  (let ((*answers* tokens))
    (catch 'no-more-answers
      (dolist (entity (%answer-some-entities host "MESHSMOOTH" (lambda (entity) (if (%mesh-entity-p entity) (values nil "it is a mesh already") t))))
        (let ((shape (and (%solid-p entity) (%shape-of-solid (%solid-faces (entity-handle-data entity) t)))))
          (if (null shape)
              (%command-notice host "MESHSMOOTH: clautolisp makes meshes of the primitive solids only")
              (multiple-value-bind (points sides) (%mesh-of-solid host shape)
                (%put-converted host entity
                                (%mesh-data host (make-smooth-mesh :points points :sides sides
                                                                   :level (max 0 (round (%num (%sysvar-value host "FACETERSMOOTHLEV" 1))))))))))))
    *answers*))

(define-cador-command "MESH" '%cmd-mesh)
(define-cador-command "MESHSMOOTH" '%cmd-meshsmooth)
(define-cador-command "MESHSMOOTHMORE" '%cmd-meshsmoothmore)
(define-cador-command "MESHSMOOTHLESS" '%cmd-meshsmoothless)
(define-cador-command "MESHREFINE" '%cmd-meshrefine)

;;; --- EXPLODE and CONVTOSOLID --------------------------------------------------------------------------------------------

(defun %faces-of-exploded-mesh (data)
  "The groups of the 3DFACEs that EXPLODE makes of the MESH of DATA: of the sides that it shows. AutoCAD cuts one with more than four corners
from both ends at a time, BricsCAD all from the first corner, and hides the cuts."
  (let* ((mesh (%read-smooth-mesh data)) (bricscad (%bricscad-p)) (wide (some (lambda (side) (< 4 (length side))) (smesh-sides mesh))))
    (when (or wide (plusp (smesh-level mesh)))
      (%report-edit-option (if wide "EXPLODE of a MESH with a side of more than four corners" "EXPLODE of a smooth MESH")
                           (if wide "it cuts the side in a zigzag" "each side begins at its old corner")
                           (if wide "it cuts the side from its first corner and hides the cuts" "each side begins before its old corner")))
    (let* ((level (smesh-level mesh)) (shown (if (and bricscad (plusp level)) (%finer-by-corners mesh level) (%smoothed-mesh mesh))) (points (smesh-points shown)))
      (loop for side in (smesh-sides shown) for corners = (mapcar (lambda (number) (aref points number)) side) for count = (length corners)
            append (cond ((< count 3) nil)
                         ((<= count 4) (list (%face-between corners)))
                         (bricscad
                          (loop for (one other) on (rest corners) for at from 0 while other
                                collect (%face-between (list (first corners) one other) (cond ((zerop at) 12) ((= at (- count 3)) 1) (t 13)))))
                         (t
                          (let ((strip (loop for low from 1 for high downfrom (1- count) while (<= low high)
                                             collect (nth low corners) into order when (< low high) collect (nth high corners) into order
                                             finally (return (cons (first corners) order)))))
                            (loop for (a b c) on strip for odd = nil then (not odd) while c
                                  collect (%face-between (if odd (list c b a) (list a b c)))))))))))

(defun %finer-by-corners (mesh level)
  "MESH smoothed LEVEL times, each side cut at its corners, the second one first, as BricsCAD lists them."
  (loop repeat level
        do (multiple-value-bind (new numbers first) (%smoothed-once mesh)
             (setf (smesh-sides new)
                   (loop for side in (smesh-sides mesh) for middle from first for count = (length side)
                         append (flet ((edge (i) (gethash (%edge-key (nth (mod i count) side) (nth (mod (1+ i) count) side)) numbers)))
                                  (loop for i from 1 to count collect (list (edge (1- i)) (nth (mod i count) side) (edge i) middle))))
                   mesh new)))
  mesh)

(defun %faces-of-mesh (data)
  "(values FACES CLOSED-P): the flat sides that the MESH of DATA shows. One that is not flat is cut from its old corner to its middle."
  (let* ((shown (%smoothed-mesh (%read-smooth-mesh data))) (points (smesh-points shown)) (beside (make-hash-table :test 'equal)))
    (dolist (side (smesh-sides shown))
      (loop for (a . more) on side do (incf (gethash (list a (if more (first more) (first side))) beside 0))))
    (values
     (%polyhedron
      (loop for side in (smesh-sides shown) for corners = (mapcar (lambda (number) (aref points number)) side)
            for normal = (%vunit (loop with sum = (list 0.0d0 0.0d0 0.0d0) for (a b) on (rest corners) while b
                                       do (setf sum (%v+ sum (%cross-product (%v- a (first corners)) (%v- b (first corners))))) finally (return sum)))
            if (every (lambda (corner) (< (abs (%dot-product normal (%v- corner (first corners)))) 1d-7)) corners)
              collect corners
            else append (loop for (one other) on (rest corners) while other collect (list (first corners) one other))))
     (loop for edge being the hash-keys of beside using (hash-value count)
           always (and (= 1 count) (eql 1 (gethash (reverse edge) beside)))))))

(defun %flat-faces-of-mesh (host data)
  "(values FACES CLOSED-P WHY) for CONVTOSOLID and CONVTOSURFACE of the MESH of DATA, by SMOOTHMESHCONVERT: 0 and 1 make smooth sides, which
clautolisp cannot do, 2 flat ones, those of one plane as one, 3 all of them. BricsCAD V25 has 2."
  (let ((way (%sysvar-value host "SMOOTHMESHCONVERT" 0)))
    (when (member way '(0 1))
      (%report-edit-option "CONVTOSOLID or CONVTOSURFACE of a MESH, while SMOOTHMESHCONVERT is 0 or 1" "sides are smooth" "sides are flat"))
    (if (and (member way '(0 1)) (not (%command-bricscad-p)))
        (values nil nil "clautolisp makes only flat sides of a mesh: set SMOOTHMESHCONVERT to 2 or 3")
        (multiple-value-bind (faces closed) (%faces-of-mesh data)
          (values (if (eql 3 way) faces (%joined-planes faces)) closed)))))

;;; --- The members of the object of a mesh, of AutoCAD alone --------------------------------------------------------------------

(defun %report-mesh-member (name)
  (%report-member (format nil "~A of a mesh" name) "it is there" "an error: not available"))

(defun %mesh-count (entity key)
  "The generic properties NumberOf... and Watertight of the mesh ENTITY."
  (let* ((mesh (%read-smooth-mesh (entity-handle-data entity))) (sides (smesh-sides mesh)) (edges (%face-edges sides)))
    (ecase key
      (:mesh-points (length (smesh-points mesh)))
      (:mesh-sides (length sides))
      (:mesh-edges (length edges))
      ;; closed: each edge is that of two sides
      (:mesh-closed (if (and sides (= (* 2 (length edges)) (reduce #'+ sides :key #'length))) 1 0)))))

(defun %whole-number-of (value name)
  "VALUE as an integer: measured, 1.0 and \"2\" do as well."
  (let* ((plain (%com-plain value)) (text (%com-string value)) (number (if (stringp text) (parse-integer text :junk-allowed t) plain)))
    (if (realp number) (round number) (%refuse-value name value))))

(define-entity-property "Smoothness" (:mesh)
  :get (progn (%report-mesh-member name) (%mesh-level entity))
  :put (let ((level (progn (%report-mesh-member name) (%whole-number-of value name))) (most (%most-smooth host)))
         ;; measured: one below 0 is refused as well, and leaves the level 0
         (when (minusp level) (%put-mesh-level host entity 0))
         (unless (<= 0 level most) (%refuse-value name value))
         (%put-mesh-level host entity level)
         nil))

(define-entity-property "VertexCount" (:mesh)
  :get (progn (%report-mesh-member name) (length (smesh-points (%read-smooth-mesh data)))))
(define-entity-property "FaceCount" (:mesh)
  :get (progn (%report-mesh-member name) (length (smesh-sides (%read-smooth-mesh data)))))

;; The points as they show; only those of level 0 can be put, and fewer than all of them are the first ones.
(define-entity-property "Coordinates" (:mesh)
  :get (progn (%report-mesh-member name)
              (let ((mesh (%read-smooth-mesh data)))
                (%points-variant (coerce (smesh-points (if (zerop (smesh-level mesh)) mesh (nth-value 1 (%smoothed-mesh mesh)))) 'list))))
  :put (let ((points (progn (%report-mesh-member name) (%point-values value name 3))) (mesh (%read-smooth-mesh data)))
         (unless (and (zerop (smesh-level mesh)) (<= (length points) (length (smesh-points mesh)))) (%refuse-value name value))
         (replace (smesh-points mesh) (mapcar #'%3d points))
         (%change-mesh entity mesh)
         nil))
