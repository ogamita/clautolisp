;;;; command-mesh-edits.lisp -- what AutoCAD does with single sides, edges and corners of a MESH: MESHCREASE, MESHUNCREASE, MESHCAP,
;;;; MESHCOLLAPSE, MESHEXTRUDE, MESHMERGE, MESHSPIN and MESHSPLIT.
;;;; Measured on 2026-12-29 on AutoCAD 2022: probes/sunset/probe-mesh-editing.lsp, -2.lsp and -3.lsp. BricsCAD has none of them.

(in-package #:clautolisp.cador)

;;; --- the parts that are picked ------------------------------------------------------------------------------------------
;;; A part is (:CORNER NUMBER), (:EDGE (SMALLER LARGER)) or (:SIDE NUMBER). They are where the mesh shows them at its level.

(defun %shown-parts (mesh)
  "(values CORNERS EDGES SIDES) as MESH shows them: a vector of points, a list of (EDGE POINT ...), and for each side its polygons."
  (if (zerop (smesh-level mesh))
      (flet ((at (number) (aref (smesh-points mesh) number)))
        (values (smesh-points mesh)
                (loop for edge in (%face-edges (smesh-sides mesh)) collect (cons edge (mapcar #'at edge)))
                (loop for side in (smesh-sides mesh) collect (list (mapcar #'at side)))))
      (multiple-value-bind (numbered fine grids) (%smoothed-mesh mesh)
        (declare (ignore numbered))
        (let ((points (smesh-points fine)) (edges (make-hash-table :test 'equal)))
          (labels ((at (grid i j) (aref points (aref grid i j)))
                   (size (grid) (1- (array-dimension grid 0)))
                   (polygons (grid)
                     (loop for i below (size grid)
                           append (loop for j below (size grid) collect (list (at grid i j) (at grid (1+ i) j) (at grid (1+ i) (1+ j)) (at grid i (1+ j)))))))
            (let ((sides (loop for side in (smesh-sides mesh)
                               collect (let ((own (loop repeat (length side) collect (pop grids))))
                                         (loop for (from . more) on side for (grid . others) on own
                                               for to = (if more (first more) (first side)) for next = (if others (first others) (first own))
                                               do (setf (gethash (%edge-key from to) edges)
                                                        (append (loop for i from 0 to (size grid) collect (at grid i 0))
                                                                (loop for j from (1- (size next)) downto 0 collect (at next 0 j)))))
                                         (loop for grid in own append (polygons grid))))))
              (values points (loop for edge in (%face-edges (smesh-sides mesh)) collect (cons edge (gethash edge edges))) sides)))))))

(defun %flat-distance (point from to)
  "How far POINT is from the line FROM TO, all of them seen from above."
  (let* ((way (%v- (%xy to) (%xy from))) (out (%v- (%xy point) (%xy from))) (square (%dot-product way way))
         (part (if (< square 1d-24) 0 (max 0 (min 1 (/ (%dot-product way out) square))))))
    (%vlen (%v- out (%v* part way)))))

(defun %height-at (point polygon)
  "The third coordinate of the plane of POLYGON at POINT."
  (let ((normal (%normal-of-corners polygon)) (middle (%mean-point polygon)))
    (if (< (abs (third normal)) 1d-9)
        (third middle)
        (- (third middle) (/ (%dot-product (%xy normal) (%v- (%xy point) (%xy middle))) (third normal))))))

(defun %normal-of-corners (corners)
  (let ((sum (list 0.0d0 0.0d0 0.0d0)) (first (first corners)))
    (loop for (a b) on (rest corners) while b do (setf sum (%v+ sum (%cross-product (%v- a first) (%v- b first)))))
    (if (< (%vlen sum) 1d-24) sum (%vunit sum))))

(defun %meshes-in-view (host)
  "((ENTITY MESH CORNERS EDGES SIDES) ...) with the places in the axes of the view, and those axes."
  (let ((axes (%plane-axes (%view-way host))))
    (flet ((seen (point) (%world->plane axes point)))
      (values (loop for entity in (%selectable-entities host)
                    when (%mesh-entity-p entity)
                      collect (let ((mesh (%read-smooth-mesh (entity-handle-data entity))))
                                (multiple-value-bind (corners edges sides) (%shown-parts mesh)
                                  (list entity mesh (map 'vector #'seen corners) (loop for (edge . points) in edges collect (cons edge (mapcar #'seen points)))
                                        (loop for polygons in sides collect (loop for polygon in polygons collect (mapcar #'seen polygon)))))))
              axes))))

(defun %mesh-part-at (host point kinds)
  "(values ENTITY MESH PART) at POINT, or NIL: a corner before an edge before a side, as far as KINDS has them. Of edges that are seen in the
same place the first one, of sides the one in front."
  (multiple-value-bind (meshes axes) (%meshes-in-view host)
    (let ((point (%world->plane axes (%3d point))) (reach (%subentity-reach host)) (best nil) (least nil))
      (flet ((offer (distance &rest found) (when (or (null least) (< distance (- least 1d-9))) (setf least distance best found)))
             (found () (when best (return-from %mesh-part-at (values-list best)))))
        (when (member :corner kinds)
          (loop for (entity mesh corners) in meshes
                do (dotimes (i (length (smesh-points mesh)))
                     (let ((distance (%vlen (%v- (%xy (aref corners i)) (%xy point))))) (when (<= distance reach) (offer distance entity mesh (list :corner i))))))
          (found))
        (when (member :edge kinds)
          (loop for (entity mesh nil edges) in meshes
                do (loop for (edge . points) in edges
                         do (let ((distance (loop for (from to) on points while to minimize (%flat-distance point from to))))
                              (when (<= distance reach) (offer distance entity mesh (list :edge edge))))))
          (found))
        (when (member :side kinds)
          (loop for (entity mesh nil nil sides) in meshes
                do (loop for polygons in sides for i from 0
                         do (dolist (polygon polygons)
                              (when (%in-polygon-p (%xy point) (mapcar #'%xy polygon)) (offer (- (%height-at point polygon)) entity mesh (list :side i))))))
          (found))))))

(defun %mesh-parts-in-window (host from to kinds crossing)
  "((ENTITY MESH PART) ...): those within the window; CROSSING: the corners in it and the edges that it touches, but no sides (measured)."
  (multiple-value-bind (meshes axes) (%meshes-in-view host)
    (let* ((from (%world->plane axes (%3d from))) (to (%world->plane axes (%3d to)))
           (low (list (min (first from) (first to)) (min (second from) (second to)))) (high (list (max (first from) (first to)) (max (second from) (second to))))
           (rim (list low (list (first high) (second low)) high (list (first low) (second high)))))
      (labels ((in-p (point) (and (<= (first low) (first point) (first high)) (<= (second low) (second point) (second high))))
               (touches-p (a b) (or (in-p a) (in-p b)
                                    (loop for (c . more) on rim for d = (if more (first more) (first rim)) thereis (%ways-cross-p a b c d)))))
        (loop for (entity mesh corners edges sides) in meshes
              append (append (when (member :corner kinds)
                               (loop for i below (length (smesh-points mesh)) when (in-p (aref corners i)) collect (list entity mesh (list :corner i))))
                             (when (member :edge kinds)
                               (loop for (edge . points) in edges
                                     when (if crossing (loop for (a b) on points while b thereis (touches-p a b)) (every #'in-p points))
                                       collect (list entity mesh (list :edge edge))))
                             (when (and (member :side kinds) (not crossing))
                               (loop for polygons in sides for i from 0
                                     when (every (lambda (polygon) (every #'in-p polygon)) polygons) collect (list entity mesh (list :side i))))))))))

(defun %ways-cross-p (a b c d)
  "Whether the lines A B and C D cross, seen from above."
  (flet ((turn (p q r) (- (* (- (first q) (first p)) (- (second r) (second p))) (* (- (second q) (second p)) (- (first r) (first p))))))
    (and (<= (* (turn a b c) (turn a b d)) 0) (<= (* (turn c d a) (turn c d b)) 0)
         (or (/= 0 (turn a b c)) (/= 0 (turn a b d))))))

(defun %kinds-that-may-be-picked (host kinds)
  "KINDS less those that SUBOBJSELECTIONMODE excludes, unless that leaves none."
  (or (intersection kinds (case (round (%num (%sysvar-value host "SUBOBJSELECTIONMODE" 0))) (1 '(:corner)) (2 '(:edge)) (3 '(:side)) (t kinds))) kinds))

(defun %answer-mesh-parts (host name kinds &key option (test (constantly t)) more again)
  "((ENTITY MESH PART ...) ...) of a selection of parts, up to a RETURN. OPTION is called first and says whether it has taken a word. Those
for which TEST, called with MESH and PART, is false are refused. MORE gives all the parts that a picked one stands for. AGAIN: a RETURN
after nothing is asked again."
  (let ((found '()) (kinds (%kinds-that-may-be-picked host kinds)))
    (flet ((add (entity mesh part)
             (if (funcall test mesh part)
                 (let ((entry (or (assoc entity found :test #'eq) (first (push (list entity mesh) found)))))
                   (dolist (part (if more (funcall more mesh part) (list part)))
                     (unless (member part (cddr entry) :test #'equal) (setf (cddr entry) (append (cddr entry) (list part))))))
                 (%command-notice host "~A: this is no part that it can take" name))))
      (loop
        (let ((token (first *answers*)))
          (when (or (null *answers*) (%note-input-end token)) (throw 'no-more-answers nil))
          (cond ((and option (funcall option)))
                ((equal "" token) (pop *answers*) (when (or found (not again)) (return (nreverse found))))
                ((or (%command-option-p token "w" "window") (%command-option-p token "c" "crossing"))
                 (pop *answers*)
                 (let ((from (%answer '(:point))) (to (%answer '(:point))))
                   (loop for (entity mesh part) in (%mesh-parts-in-window host from to kinds (%command-option-p token "c" "crossing"))
                         when (funcall test mesh part) do (add entity mesh part))))
                (t (pop *answers*)
                   (let ((point (and (not (%command-token-number token)) (%command-token-point token))))
                     (multiple-value-bind (entity mesh part) (and point (%mesh-part-at host point kinds))
                       (if entity (add entity mesh part) (%command-notice host "~A: no side, edge or corner of a mesh is there" name)))))))))))

(defun %answer-mesh-part (host name kinds &optional (test (constantly t)))
  "(values ENTITY MESH PART) of the next pick for which TEST, called with the three, is true; after another one it asks again."
  (loop
    (let ((token (first *answers*)))
      (when (or (null *answers*) (%note-input-end token)) (throw 'no-more-answers nil))
      (pop *answers*)
      (when (equal "" token) (throw 'no-more-answers nil))
      (let ((point (and (not (%command-token-number token)) (%command-token-point token))))
        (multiple-value-bind (entity mesh part) (and point (%mesh-part-at host point kinds))
          (if (and entity (funcall test entity mesh part))
              (return (values entity mesh part))
              (%command-notice host "~A: this is no part that it can take" name)))))))

;;; --- changes of meshes --------------------------------------------------------------------------------------------------

(defun %edges-of-side (side) (loop for (a . more) on side collect (list a (if more (first more) (first side)))))

(defun %sides-at-edge (mesh edge)
  "The numbers of the sides of MESH that have EDGE."
  (loop for side in (smesh-sides mesh) for i from 0
        when (loop for (a b) in (%edges-of-side side) thereis (equal edge (%edge-key a b))) collect i))

(defun %edges-of-part (mesh part)
  (destructuring-bind (kind which) part
    (ecase kind
      (:edge (list which))
      (:side (loop for (a b) in (%edges-of-side (nth which (smesh-sides mesh))) collect (%edge-key a b)))
      (:corner (remove-if-not (lambda (edge) (member which edge)) (%face-edges (smesh-sides mesh)))))))

(defun %put-creases (mesh parts crease)
  (dolist (part parts)
    (dolist (edge (%edges-of-part mesh part))
      (if (zerop crease) (remhash edge (smesh-creases mesh)) (setf (gethash edge (smesh-creases mesh)) crease)))))

(defun %without-unused-points (mesh)
  "MESH without the points that no side has; the others keep their order."
  (let ((numbers (make-array (length (smesh-points mesh)) :initial-element nil)) (creases (make-hash-table :test 'equal)) (count 0))
    (dolist (side (smesh-sides mesh)) (dolist (number side) (setf (aref numbers number) t)))
    (dotimes (i (length numbers)) (when (aref numbers i) (setf (aref numbers i) count) (incf count)))
    (maphash (lambda (edge crease) (when (every (lambda (end) (aref numbers end)) edge) (setf (gethash (mapcar (lambda (end) (aref numbers end)) edge) creases) crease)))
             (smesh-creases mesh))
    (make-smooth-mesh :points (coerce (loop for point across (smesh-points mesh) for number across numbers when number collect point) 'vector)
                      :sides (loop for side in (smesh-sides mesh) collect (mapcar (lambda (number) (aref numbers number)) side))
                      :creases creases :level (smesh-level mesh))))

(defun %with-sides (mesh points sides)
  (make-smooth-mesh :points (concatenate 'vector (smesh-points mesh) points) :sides sides :creases (smesh-creases mesh) :level (smesh-level mesh)))

(defun %collapsed-mesh (mesh corners)
  "MESH with its CORNERS put together in the middle, or NIL when a triangle beside them would go, which AutoCAD refuses."
  (let* ((kept (reduce #'min corners)) (points (copy-seq (smesh-points mesh))) (creases (make-hash-table :test 'equal))
         (sides (loop for side in (smesh-sides mesh)
                      for new = (let ((all (mapcar (lambda (number) (if (member number corners) kept number)) side)))
                                  (loop for (a b) in (%edges-of-side all) unless (= a b) collect a))
                      if (<= 3 (length new)) collect new
                        else do (unless (subsetp side corners) (return-from %collapsed-mesh nil)))))
    (when sides
      (setf (aref points kept) (%mean-point (mapcar (lambda (number) (aref points number)) corners)))
      ;; measured: the edges of the corners that go lose their crease
      (maphash (lambda (edge crease) (when (null (intersection edge (remove kept corners))) (setf (gethash edge creases) crease))) (smesh-creases mesh))
      (%without-unused-points (make-smooth-mesh :points points :sides sides :creases creases :level (smesh-level mesh))))))

(defun %merged-sides (one other)
  "The outline around the sides ONE and OTHER, or NIL when they do not meet along one way."
  (let* ((others (%edges-of-side other)) (count (length one))
         (shared (coerce (loop for (a b) in (%edges-of-side one) collect (and (member (list b a) others :test #'equal) t)) 'vector))
         (starts (loop for i below count when (and (aref shared (mod (1- i) count)) (not (aref shared i))) collect i)))
    (when (and starts (null (rest starts)))
      (let* ((start (first starts))
             (own (loop for i from start for corner = (nth (mod i count) one) collect corner until (aref shared (mod i count))))
             (at (position (first (last own)) other)))
        (append own (loop for i from 1 below (length other) for corner = (nth (mod (+ at i) (length other)) other)
                          until (= corner (first own)) collect corner))))))

(defun %mesh-with-merged-sides (mesh numbers)
  "MESH with those of its sides NUMBERS that meet as one, or NIL."
  (let* ((sides (smesh-sides mesh)) (left (sort (copy-list numbers) #'<)) (gone (list (pop left))) (whole (nth (first gone) sides)))
    (loop
      (let ((next (find-if (lambda (number) (if (rest gone) (%merged-sides (nth number sides) whole) (%merged-sides whole (nth number sides)))) left)))
        (unless next (return))
        (setf whole (if (rest gone) (%merged-sides (nth next sides) whole) (%merged-sides whole (nth next sides))) left (remove next left))
        (push next gone)))
    (when (rest gone)
      (%without-unused-points
       (%with-sides mesh nil (append (loop for side in sides for i from 0 unless (member i gone) collect side) (list whole)))))))

(defun %mesh-with-turned-edge (mesh one two)
  "MESH with the edge between the triangles ONE and TWO, numbers of sides, turned to their other corners; NIL when they have none."
  (let* ((low (min one two)) (high (max one two)) (sides (smesh-sides mesh)) (first (nth low sides)) (second (nth high sides))
         (edge (find-if (lambda (edge) (member (reverse edge) (%edges-of-side second) :test #'equal)) (%edges-of-side first))))
    (when edge
      (destructuring-bind (a b) edge
        (let ((p (find-if-not (lambda (corner) (member corner edge)) first)) (q (find-if-not (lambda (corner) (member corner edge)) second)))
          (remhash (%edge-key a b) (smesh-creases mesh))
          (%with-sides mesh nil (loop for side in sides for i from 0
                                      collect (cond ((= i low) (list a q p)) ((= i high) (list b p q)) (t side)))))))))

(defun %split-mesh (mesh number from to)
  "MESH with the side NUMBER cut from FROM to TO, each (:CORNER NUMBER) or (:EDGE EDGE POINT); NIL when both are on one edge."
  (let ((points '()) (count (length (smesh-points mesh))) (sides (copy-list (smesh-sides mesh))))
    (flet ((place (end)
             (if (eq :corner (first end))
                 (second end)
                 (destructuring-bind ((a b) point) (rest end)
                   (let ((new (+ count (length points))) (crease (gethash (list a b) (smesh-creases mesh))))
                     (setf points (append points (list point)))
                     (when crease
                       (remhash (list a b) (smesh-creases mesh))
                       (setf (gethash (list a new) (smesh-creases mesh)) crease (gethash (list b new) (smesh-creases mesh)) crease))
                     (setf sides (loop for side in sides
                                       collect (loop for (u v) in (%edges-of-side side) collect u when (equal (list a b) (%edge-key u v)) collect new)))
                     new)))))
      (let ((side (nth number sides)))
        (flet ((edges (end) (if (eq :corner (first end))
                                (loop for (a b) in (%edges-of-side side) when (or (= a (second end)) (= b (second end))) collect (%edge-key a b))
                                (list (second end)))))
          (when (or (equal from to) (intersection (edges from) (edges to) :test #'equal)) (return-from %split-mesh nil))))
      (let* ((a (place from)) (b (place to)) (side (nth number sides)))
        (flet ((after (start end)
                 (loop with count = (length side) with at = (position start side)
                       for i from 1 below count for corner = (nth (mod (+ at i) count) side) until (= corner end) collect corner)))
          (%with-sides mesh points
                       (append (loop for side in sides for i from 0 unless (= i number) collect side)
                               (list (list* a b (after b a)) (list* b a (after a b))))))))))

(defun %capped-mesh (mesh edges)
  "MESH with a side in the hole along EDGES, which one side has each, or NIL when they are no way that goes on."
  (let* ((directed (loop for edge in (%face-edges (smesh-sides mesh))
                         when (member edge edges :test #'equal)
                           collect (loop for side in (smesh-sides mesh)
                                         thereis (loop for (a b) in (%edges-of-side side) when (equal edge (%edge-key a b)) return (list b a)))))
         (open (find-if-not (lambda (way) (find (first way) directed :key #'second)) directed))
         (start (or open (first (last directed))))
         (outline (when start
                    (loop with way = start repeat (length directed)
                          collect (first way) into corners
                          do (let ((next (assoc (second way) directed)))
                               (cond ((and next (not (eq next start))) (setf way next))
                                     (t (return (if open (append corners (list (second way))) corners)))))))))
    (when (and (<= 3 (length outline)) (= (length directed) (if open (1- (length outline)) (length outline))))
      (%with-sides mesh nil (append (smesh-sides mesh) (list outline))))))

(defun %chain-of-edge (mesh edge)
  "The edges with one side that go on from EDGE on both sides, up to a corner where two of them are of the same side."
  (let* ((rim (loop for edge in (%face-edges (smesh-sides mesh)) for sides = (%sides-at-edge mesh edge) when (null (rest sides)) collect (cons edge (first sides))))
         (chain (list edge)))
    (dolist (end edge chain)
      (loop with last = edge
            do (let* ((next (remove-if-not (lambda (entry) (and (member end (first entry)) (not (equal last (first entry))))) rim)))
                 (when (or (null next) (rest next) (= (rest (first next)) (rest (assoc last rim :test #'equal))) (member (first (first next)) chain :test #'equal))
                   (return))
                 (setf last (first (first next)) end (first (remove end last)))
                 (push last chain))))))

;;; --- MESHEXTRUDE

(defun %place-with (conditions)
  "The shortest vector D with WAY . D = LENGTH for the CONDITIONS (WAY LENGTH), the first ones when they do not go together."
  (let ((axes '()) (sum (list 0.0d0 0.0d0 0.0d0)))
    (loop for (way length) in conditions
          do (let ((rest way) (left length))
               (loop for (axis along) in axes do (let ((part (%dot-product way axis))) (setf rest (%v- rest (%v* part axis)) left (- left (* part along)))))
               (let ((size (%vlen rest)))
                 (when (< 1d-7 size) (push (list (%v* (/ size) rest) (/ left size)) axes)))))
    (loop for (axis along) in axes do (setf sum (%v+ sum (%v* along axis))))
    sum))

(defun %extruded-mesh (mesh numbers apart shift)
  "MESH with the sides NUMBERS moved and new ones between. APART: each for itself. SHIFT gets the number of a corner, and the directed edges
at the rim of what moves and the sides there, and gives the way of the corner. NIL when two of the sides meet in a corner only."
  (let* ((sides (smesh-sides mesh)) (count (length (smesh-points mesh))) (numbers (sort (copy-list numbers) #'<)) (points '()) (between '()) (moved '()))
    (flet ((new-corners (corners rim own)
             ;; the numbers of the new corners by the old ones
             (loop for corner in corners
                   collect (cons corner (+ count (length points)))
                   do (setf points (append points (list (%v+ (aref (smesh-points mesh) corner) (funcall shift corner rim own))))))))
      (if apart
          (dolist (number numbers)
            (let* ((side (nth number sides)) (new (new-corners side (%edges-of-side side) (list side))))
              (flet ((new (corner) (rest (assoc corner new))))
                (push (cons number (mapcar #'new side)) moved)
                (loop for (a b) in (let ((edges (%edges-of-side side))) (append (last edges) (butlast edges)))
                      do (push (list (new b) (new a) a b) between)))))
          (let* ((own (loop for number in numbers collect (nth number sides))) (all (loop for side in own append (%edges-of-side side)))
                 (rim (remove-if (lambda (edge) (member (reverse edge) all :test #'equal)) all))
                 (new (new-corners (sort (remove-duplicates (apply #'append own)) #'<) rim own)))
            (when (loop for (edge . more) on rim thereis (member (first edge) more :key #'first)) (return-from %extruded-mesh nil))
            (flet ((new (corner) (rest (assoc corner new))))
              (loop for number in numbers for side in own do (push (cons number (mapcar #'new side)) moved))
              (dolist (edge (%face-edges sides))
                (let ((way (find-if (lambda (way) (equal edge (%edge-key (first way) (second way)))) rim)))
                  (when way (destructuring-bind (a b) way (push (list b (new b) (new a) a) between)))))))))
    (%with-sides mesh points (append (loop for side in sides for i from 0 collect (or (rest (assoc i moved)) side)) (nreverse between)))))

(defun %shift-of-height (mesh height taper)
  "The function SHIFT of %EXTRUDED-MESH: each side goes HEIGHT along its normal, and in by TAPER at the rim."
  (let ((inset (* (abs height) (tan taper))))
    (flet ((normal (side) (%normal-of-corners (loop for number in side collect (aref (smesh-points mesh) number)))))
      (lambda (corner rim own)
        (let ((own (remove-if-not (lambda (side) (member corner side)) own)))
          (%place-with
           (append (loop for side in own collect (list (normal side) height))
                   (loop for (a b) in rim
                         when (or (= a corner) (= b corner))
                           collect (let ((side (find-if (lambda (side) (member (list a b) (%edges-of-side side) :test #'equal)) own)))
                                     (list (%vunit (%cross-product (normal side) (%v- (aref (smesh-points mesh) b) (aref (smesh-points mesh) a)))) inset))))))))))

(defun %shift-along (mesh numbers way)
  "The function SHIFT for a line as the path: the sides end square to it."
  (let ((middle (%mean-point (loop for number in (remove-duplicates (loop for number in numbers append (copy-list (nth number (smesh-sides mesh)))))
                                   collect (aref (smesh-points mesh) number)))))
    (lambda (corner rim own)
      (declare (ignore rim own))
      (%v* (+ 1 (/ (%dot-product way (%v- middle (aref (smesh-points mesh) corner))) (%dot-product way way))) way))))

;;; --- the commands -------------------------------------------------------------------------------------------------------

(defmacro with-mesh-edits ((host name entity mesh) (answers) &body change)
  "Read ANSWERS, ((ENTITY MESH PART ...) ...) with PARTS as the variable of that name; CHANGE gives the new mesh, or NIL and a message."
  `(loop for (,entity ,mesh . parts) in ,answers
         do (let ((new (progn ,@change)))
              (if new (%change-mesh ,entity new) (%command-notice ,host "~A: that cannot be done with these parts" ,name)))))

(defun %numbers-of-sides (parts) (loop for (kind which) in parts when (eq :side kind) collect which))

(defun %cmd-meshcrease (host tokens)
  "MESHCREASE: sides, edges and corners, whose edges get a crease: a number, below 0 as Always, which RETURN is too; 0 takes it away."
  (let ((*answers* tokens))
    (catch 'no-more-answers
      (let ((found (%answer-mesh-parts host "MESHCREASE" '(:corner :edge :side))))
        (when found
          (with-solid-input (*answers*)
            (let ((crease (if (or (option "") (option "a" "always")) -1.0d0 (number))))
              (with-mesh-edits (host "MESHCREASE" entity mesh) (found) (%put-creases mesh parts (if (minusp crease) -1.0d0 crease)) mesh))))))
    *answers*))

(defun %cmd-meshuncrease (host tokens)
  "MESHUNCREASE: sides, edges and corners, whose edges lose their crease."
  (let ((*answers* tokens))
    (catch 'no-more-answers
      (with-mesh-edits (host "MESHUNCREASE" entity mesh) ((%answer-mesh-parts host "MESHUNCREASE" '(:corner :edge :side)))
        (%put-creases mesh parts 0) mesh))
    *answers*))

(defun %cmd-meshcap (host tokens)
  "MESHCAP: edges with a side on one side only, or CHain and one of them; they get a side in between."
  (let ((*answers* tokens) (chain nil))
    (catch 'no-more-answers
      (with-mesh-edits (host "MESHCAP" entity mesh)
          ((%answer-mesh-parts host "MESHCAP" '(:edge) :again t
                               :option (lambda ()
                                         (cond ((%command-option-p (first *answers*) "ch" "chain") (pop *answers*) (setf chain t))
                                               ((%command-option-p (first *answers*) "e" "edges") (pop *answers*) (setf chain nil) t)))
                               :test (lambda (mesh part) (null (rest (%sides-at-edge mesh (second part)))))
                               :more (lambda (mesh part) (if chain (loop for edge in (%chain-of-edge mesh (second part)) collect (list :edge edge)) (list part)))))
        (%capped-mesh mesh (mapcar #'second parts))))
    *answers*))

(defun %cmd-meshcollapse (host tokens)
  "MESHCOLLAPSE: an edge or a side, whose corners become one."
  (let ((*answers* tokens))
    (catch 'no-more-answers
      (multiple-value-bind (entity mesh part) (%answer-mesh-part host "MESHCOLLAPSE" '(:edge :side))
        (let ((new (%collapsed-mesh mesh (if (eq :edge (first part)) (second part) (nth (second part) (smesh-sides mesh))))))
          (if new (%change-mesh entity new) (%command-notice host "MESHCOLLAPSE: a triangle beside it is in the way")))))
    *answers*))

(defun %cmd-meshmerge (host tokens)
  "MESHMERGE: sides that lie beside each other and become one."
  (let ((*answers* tokens))
    (catch 'no-more-answers
      (with-mesh-edits (host "MESHMERGE" entity mesh) ((%answer-mesh-parts host "MESHMERGE" '(:side)))
        (%mesh-with-merged-sides mesh (%numbers-of-sides parts))))
    *answers*))

(defun %cmd-meshspin (host tokens)
  "MESHSPIN: two triangles, whose common edge goes between their other corners."
  (let ((*answers* tokens))
    (catch 'no-more-answers
      (flet ((triangle-p (mesh part) (= 3 (length (nth (second part) (smesh-sides mesh))))))
        (multiple-value-bind (entity mesh part) (%answer-mesh-part host "MESHSPIN" '(:side) (lambda (entity mesh part) (declare (ignore entity)) (triangle-p mesh part)))
          (let ((new nil))
            (%answer-mesh-part host "MESHSPIN" '(:side)
                               (lambda (other mesh-too part-too)
                                 (and (eq entity other) (triangle-p mesh-too part-too) (/= (second part) (second part-too))
                                      (setf new (%mesh-with-turned-edge mesh (second part) (second part-too))))))
            (%change-mesh entity new)))))
    *answers*))

(defun %cmd-meshsplit (host tokens)
  "MESHSPLIT: a side and two points on its edges, or Vertex and corners of it, between which it is cut."
  (let ((*answers* tokens) (by-corner nil))
    (catch 'no-more-answers
      (multiple-value-bind (entity mesh part) (%answer-mesh-part host "MESHSPLIT" '(:side))
        (let ((side (nth (second part) (smesh-sides mesh))) (reach (%subentity-reach host)) (axes (%plane-axes (%view-way host))))
          (labels ((at (number) (aref (smesh-points mesh) number))
                   (away (one other) (%vlen (%xy (%world->plane axes (%v- one other)))))
                   (corner (point tolerance) (let ((best (reduce (lambda (one other) (if (<= (away (at one) point) (away (at other) point)) one other)) side)))
                                               (and (<= (away (at best) point) tolerance) (list :corner best))))
                   (on-edge (point)
                     (let ((best nil) (least reach))
                       (loop for (a b) in (%edges-of-side side)
                             do (let* ((line (%line-redge (at a) (at b))) (place (%redge-at line (%nearest-part line point))) (distance (away place point)))
                                  (when (<= distance least) (setf least (- distance 1d-9) best (list :edge (%edge-key a b) place)))))
                       (and best (or (corner (third best) 1d-9) best))))
                   (next ()
                     (loop
                       (when (or (null *answers*) (%note-input-end (first *answers*))) (throw 'no-more-answers nil))
                       (let ((token (pop *answers*)))
                         (cond ((equal "" token) (throw 'no-more-answers nil))
                               ((%command-option-p token "v" "vertex") (setf by-corner t))
                               ((%command-option-p token "p" "point") (setf by-corner nil))
                               (t (let* ((point (%command-token-point token)) (place (and point (if by-corner (corner (%3d point) reach) (on-edge (%3d point))))))
                                    (if place (return place) (%command-notice host "MESHSPLIT: this is not on an edge of the side")))))))))
            (let* ((from (next)) (to (next)) (new (%split-mesh mesh (second part) from to)))
              (if new (%change-mesh entity new) (%command-notice host "MESHSPLIT: the two points are on one edge")))))))
    *answers*))

(defun %cmd-meshextrude (host tokens)
  "MESHEXTRUDE: sides, after Setting and whether neighbours stay together (Yes or No); then the height or RETURN for that of the last time,
Direction and two points, or Path and a line, after Taper angle and its value."
  (let ((*answers* tokens))
    (catch 'no-more-answers
      (let ((found (%answer-mesh-parts host "MESHEXTRUDE" '(:side) :again t
                                       :option (lambda ()
                                                 (when (%command-option-p (first *answers*) "s" "setting")
                                                   (pop *answers*)
                                                   (loop
                                                     (when (or (null *answers*) (%note-input-end (first *answers*))) (throw 'no-more-answers nil))
                                                     (let ((token (pop *answers*)))
                                                       (cond ((%command-option-p token "y" "yes")
                                                              (setf (getf (cador-edit-choices host) :mesh-sides-apart) nil) (return t))
                                                             ((%command-option-p token "n" "no")
                                                              (setf (getf (cador-edit-choices host) :mesh-sides-apart) t) (return t))
                                                             ((equal "" token) (return t))
                                                             (t (%command-notice host "MESHEXTRUDE: Yes or No is wanted"))))))))))
        (with-solid-input (*answers*)
          (let ((taper 0.0d0) (way nil) (along nil) (height nil) (apart (getf (cador-edit-choices host) :mesh-sides-apart)))
            (loop while (option "t" "taper") do (setf taper (given (%command-token-angle (first *answers*)))))
            (cond ((option "d" "direction") (setf way (two-points)))
                  ((option "p" "path")
                   (when (or (null *answers*) (%note-input-end (first *answers*))) (stop))
                   (let ((path (%take-pick host *answers*)))
                     (pop *answers*)
                     (unless (and path (eq :line (entity-handle-kind path)))
                       (%command-notice host "MESHEXTRUDE: clautolisp takes only a line as the path")
                       (stop))
                     (setf along (%v- (%3d (%entity-group-value path 11)) (%3d (%entity-group-value path 10))))))
                  (t (setf height (height '(0.0d0 0.0d0 0.0d0) (%last-size host :height "EXTRUDE")))
                     (when (zerop height) (stop))
                     ;; measured: after a taper the height is not remembered
                     (when (zerop taper) (%keep-size host :height "EXTRUDE" height))))
            (with-mesh-edits (host "MESHEXTRUDE" entity mesh) (found)
              (let ((numbers (%numbers-of-sides parts)))
                (%extruded-mesh mesh numbers apart
                                (cond (way (constantly way)) (along (%shift-along mesh numbers along)) (t (%shift-of-height mesh height taper))))))))))
    *answers*))

(define-cador-command "MESHCREASE" '%cmd-meshcrease)
(define-cador-command "MESHUNCREASE" '%cmd-meshuncrease)
(define-cador-command "MESHCAP" '%cmd-meshcap)
(define-cador-command "MESHCOLLAPSE" '%cmd-meshcollapse)
(define-cador-command "MESHEXTRUDE" '%cmd-meshextrude)
(define-cador-command "MESHMERGE" '%cmd-meshmerge)
(define-cador-command "MESHSPIN" '%cmd-meshspin)
(define-cador-command "MESHSPLIT" '%cmd-meshsplit)
