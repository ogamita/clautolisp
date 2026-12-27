;;;; associative-arrays.lisp -- ARRAYRECT, ARRAYPOLAR, ARRAYPATH, ARRAY and ARRAYEDIT.
;;;; Measured in AutoCAD 2022, BricsCAD V25 and V27: probes/sunset/probe-array-commands.lsp, -2 to -6, and
;;;; probe-array-objects.lsp.
;;;;
;;;; An associative array is an INSERT of an anonymous block with one INSERT for each item, of another anonymous
;;;; block with the objects. An ACDBASSOCACTION in the network of the space ties them together: it has the numbers of
;;;; the array, and its body, an ACDBASSOCARRAYACTIONBODY, the items. The insert of a rectangular one stands at the
;;;; base point; those of the others at the origin, with their items where they are in the world. An array on a path
;;;; follows it.
;;;;
;;;; By COMMAND, AutoCAD asks as its first version did, unless INITCOMMANDVERSION said otherwise.

(in-package #:clautolisp.cador)

(defstruct (grid (:conc-name grid-))
  "An array. KIND is :RECTANGULAR, :POLAR or :PATH, VALUES ((NAME . NUMBER) ...) as in its action, ITEMS
((ITEM ROW LEVEL) . INSERT) in the order in which they were made. NORMAL and WAY are those of its plane, ORIGIN is the
centre of a polar one, BASE where its first item is in the array block. The rest are handles, but for SOURCE and BLOCK, the names of the
two blocks, and INSERT, an entity. While a command asks, SELECTION are the objects, SIZES those of their box, MIDDLE its middle, ORDER
the items there will be, GIVEN-BASE the answer to Base point and TANGENT whether Tangent direction had one."
  kind action network body index insert insert-dependency block-dependency source-dependency path-dependency parameters
  values items normal way origin (base (list 0.0d0 0.0d0 0.0d0)) source block path
  selection order (associative t) tangent sizes middle given-base)

(defparameter *grid-bodies*
  '((:rectangular . "AcDbAssocArrayRectangularParameters") (:polar . "AcDbAssocArrayPolarParameters")
    (:path . "AcDbAssocArrayPathParameters")))

(defparameter *grid-names*
  '((:rectangular "AlignItems" "AxesAngle" "ItemSpacing" "Items" "LevelSpacing" "Levels" "RowElevation" "RowSpacing" "Rows")
    (:polar "FillAngle" "ItemSpacing" "Items" "LevelSpacing" "Levels" "RowElevation" "RowSpacing" "Rows" "Radius" "StartAngle"
     "AlignItems" "Direction")
    (:path "ItemSpacing" "Items" "LevelSpacing" "Levels" "RowElevation" "RowSpacing" "Rows" "AlignItems" "FillPath" "MaintainZ"
     "Orientation" "Method" "PathDirection" "TangentOrientationAngle"))
  "The numbers of each kind, in the order of AutoCAD.")

(defparameter *bricscad-grid-names*
  '((:rectangular "AlignItems" "AxesAngle" "ItemSpacing" "Items" "LevelSpacing" "Levels" "RowElevation" "RowSpacing" "Rows")
    (:polar "FillAngle" "ItemSpacing" "Items" "LevelSpacing" "Levels" "RowElevation" "RowSpacing" "Rows" "StartAngle" "Radius"
     "AlignItems" "Direction")
    (:path "ItemSpacing" "Items" "LevelSpacing" "Levels" "RowElevation" "RowSpacing" "Rows" "PathDirection" "AlignItems" "FillPath"
     "MaintainZ" "TangentOrientationAngle" "Orientation" "Method")))

(defun %said-when-0-p (kind name)
  "Whether the action of KIND has NAME only when it is 0."
  (or (and (eq :polar kind) (string= name "AlignItems")) (and (eq :path kind) (string= name "Method"))
      (and (string= name "PathDirection") (not (%bricscad-p)))))

(defun %grid-values-in-order (grid)
  (loop with kind = (grid-kind grid)
        for name in (rest (assoc kind (if (%bricscad-p) *bricscad-grid-names* *grid-names*)))
        for entry = (assoc name (grid-values grid) :test #'string=)
        when (and entry (or (eql 0 (cdr entry)) (not (%said-when-0-p kind name))))
          collect entry))

(defparameter *grid-angles* '("AxesAngle" "FillAngle" "StartAngle"))
(defparameter *grid-lengths* '("ItemSpacing" "LevelSpacing" "RowElevation" "RowSpacing" "Radius"))

(defun %grid-value (grid name &optional default)
  (let ((entry (assoc name (grid-values grid) :test #'string=))) (if entry (cdr entry) default)))

(defun (setf %grid-value) (value grid name)
  (let ((entry (assoc name (grid-values grid) :test #'string=)))
    (setf (grid-values grid)
          (if entry
              (substitute (cons name value) entry (grid-values grid) :test #'eq)
              (append (grid-values grid) (list (cons name value)))))
    value))

(defun %grid-count (grid name) (max 1 (round (%grid-value grid name 1))))

;;; --- Motions ----------------------------------------------------------------------------------------------------------

(defun %motion-through (outer inner)
  "INNER, and then OUTER."
  (let ((columns (apply #'mapcar #'list (motion-linear inner))))
    (make-motion :linear (loop for row in (motion-linear outer)
                               collect (loop for column in columns collect (%num (%dot-product row column))))
                 :target (%move-point outer (%move-point inner (list 0.0d0 0.0d0 0.0d0)))
                 :scale (* (motion-scale outer) (motion-scale inner))
                 :mirrored (not (eq (and (motion-mirrored outer) t) (and (motion-mirrored inner) t))))))

(defun %still-p (motion)
  "Whether MOTION moves nothing."
  (and (every (lambda (x) (< (abs x) 1d-9)) (%move-point motion (list 0.0d0 0.0d0 0.0d0)))
       (every (lambda (row one) (every (lambda (a b) (< (abs (- a b)) 1d-12)) row one)) (motion-linear motion) *identity-rows*)))

(defun %tidy-motion (motion)
  (make-motion :linear (mapcar #'%tidy (motion-linear motion)) :base (motion-base motion) :target (motion-target motion)
               :scale (motion-scale motion) :mirrored (motion-mirrored motion)))

(defun %shift (vector) (apply #'%translation vector))

(defun %turned-way (way normal angle)
  (%move-vector (%rotation (list 0.0d0 0.0d0 0.0d0) normal angle) way))

;;; --- The path ---------------------------------------------------------------------------------------------------------

(defun %grid-curve (host grid)
  (let ((entity (and (grid-path grid) (%source-entity host (grid-path grid)))))
    (and entity (not (entity-handle-deleted-p entity)) (%curve-of host entity))))

(defun %path-length (curve) (%num (clautolisp.autolisp-host:curve-length curve)))

(defun %items-that-fit (curve spacing)
  (let ((number (floor (+ 1d-9 (/ (%path-length curve) (max spacing 1d-9))))))
    (if (clautolisp.autolisp-host:curve-closed-p curve) (max 1 number) (1+ number))))

(defun %path-frame (grid curve distance)
  "(values POINT WAY) at DISTANCE from where GRID begins on CURVE. At a corner AutoCAD takes the way the path comes, BricsCAD
the one it goes."
  (let* ((length (%path-length curve)) (back (eql 0 (%grid-value grid "PathDirection" 1)))
         (closed (clautolisp.autolisp-host:curve-closed-p curve)) (step (* 1d-6 length)))
    (labels ((along (d) (let ((d (if closed (mod d length) (max 0.0d0 (min length d))))) (if back (- length d) d)))
             (way-at (d)
               (let ((way (%3d (clautolisp.autolisp-host:curve-first-deriv
                                curve (clautolisp.autolisp-host:curve-param-at-dist curve (along d))))))
                 (%vunit (if back (%v* -1 way) way)))))
      (let ((coming (and (< step distance) (way-at (- distance step))))
            (going (and (or closed (< distance (- length step))) (way-at (+ distance step)))))
        (values (%3d (clautolisp.autolisp-host:curve-point-at-dist curve (along distance)))
                (cond ((or (null coming) (null going)) (way-at distance))
                      ((< (%vlen (%v- coming going)) 1d-4) (way-at distance))
                      (t (%report-edit-option "an item of an array at a corner of its path" "it lies along the side before it"
                                              "it lies along the side after it")
                         (if (%bricscad-p) going coming))))))))

(defun %settle-path-numbers (grid curve)
  "The number of items on CURVE and their distance."
  (let ((length (%path-length curve)))
    (if (eql 0 (%grid-value grid "Method" 1))
        (let ((count (%grid-count grid "Items")))
          (setf (%grid-value grid "ItemSpacing")
                (cond ((clautolisp.autolisp-host:curve-closed-p curve) (/ length count))
                      ((< 1 count) (/ length (1- count)))
                      (t length))))
        (let ((fit (%items-that-fit curve (%grid-value grid "ItemSpacing" 1.0d0))))
          (setf (%grid-value grid "Items")
                (if (eql 0 (round (%grid-value grid "FillPath" 0))) (min fit (%grid-count grid "Items")) fit))))))

(defun %frame-of-way (way normal)
  "The motion of the axes to WAY and NORMAL, about the origin."
  (let* ((side (%cross-product normal way)) (side (if (< (%vlen side) 1d-9) (second (%plane-axes normal)) (%vunit side))))
    (make-motion :linear (mapcar #'list (%cross-product side normal) side normal))))

;;; --- The items --------------------------------------------------------------------------------------------------------

(defun %grid-locators (grid)
  (loop for item below (%grid-count grid "Items")
        append (loop for row below (%grid-count grid "Rows")
                     append (loop for level below (%grid-count grid "Levels") collect (list item row level)))))

(defun %reordered-locators (old new)
  "NEW, those that are in OLD first and in its order."
  (append (remove-if-not (lambda (place) (member place new :test #'equal)) old)
          (remove-if (lambda (place) (member place old :test #'equal)) new)))

(defun %polar-step (grid)
  (let ((fill (%num (%grid-value grid "FillAngle" (* 2 pi)))) (count (%grid-count grid "Items")))
    (* (if (eql 0 (%grid-value grid "Direction" 1)) -1 1)
       (if (or (> fill (- (* 2 pi) 1d-9)) (= 1 count)) (/ fill count) (/ fill (1- count))))))

(defun %grid-motions (host grid)
  "A function from (ITEM ROW LEVEL) to the motion of the source block in the array block; NIL without the path."
  (let* ((normal (grid-normal grid)) (rows (%num (%grid-value grid "RowSpacing" 1.0d0)))
         (rise (%num (%grid-value grid "RowElevation" 0.0d0))) (levels (%num (%grid-value grid "LevelSpacing" 1.0d0)))
         (items (%num (%grid-value grid "ItemSpacing" 1.0d0))) (align (not (eql 0 (%grid-value grid "AlignItems" 1)))))
    (flet ((up (row level) (%v* (+ (* row rise) (* level levels)) normal)))
      (ecase (grid-kind grid)
        (:rectangular
         (let ((side (%tidy (%turned-way (grid-way grid) normal (%num (%grid-value grid "AxesAngle" (/ pi 2)))))))
           (lambda (place)
             (destructuring-bind (item row level) place
               (%shift (%v+ (%v+ (%v* (* item items) (grid-way grid)) (%v* (* row rows) side)) (up row level)))))))
        (:polar
         (let* ((step (%polar-step grid)) (origin (grid-origin grid)) (arm (%v- (grid-base grid) origin))
                (out (%v- arm (%v* (%dot-product arm normal) normal)))
                (out (if (< (%vlen out) 1d-12) (grid-way grid) (%vunit out))))
           (lambda (place)
             (destructuring-bind (item row level) place
               (let* ((turn (%rotation origin normal (* item step)))
                      (at (%move-point turn (%v+ (%v+ (grid-base grid) (%v* (* row rows) out)) (up row level)))))
                 (if (and align (/= 0 item)) (%tidy-motion (make-motion :linear (motion-linear turn) :target at)) (%shift at)))))))
        (:path
         (let ((curve (%grid-curve host grid)))
           (when curve
             (%settle-path-numbers grid curve)
             (let* ((spacing (%num (%grid-value grid "ItemSpacing" 1.0d0)))
                    (lean (%rotation (list 0.0d0 0.0d0 0.0d0) '(0.0d0 0.0d0 1.0d0)
                                     (- (%num (%grid-value grid "TangentOrientationAngle" 0.0d0)))))
                    (upright (eql 0 (%grid-value grid "Orientation" 1))) (first (nth-value 1 (%path-frame grid curve 0.0d0))))
               (lambda (place)
                 (destructuring-bind (item row level) place
                   (multiple-value-bind (point way) (%path-frame grid curve (* item spacing))
                     (let ((frame (%frame-of-way way normal)))
                       (setf point (%v+ (%v+ point (%v* (* row rows) (%move-vector frame '(0.0d0 1.0d0 0.0d0)))) (up row level)))
                       (let* ((way (if align way first)) (frame (%frame-of-way way normal))
                              (linear (if upright
                                          (mapcar #'list (%move-vector frame '(0.0d0 1.0d0 0.0d0)) normal (%vunit way))
                                          (motion-linear (%motion-through frame lean)))))
                         (%tidy-motion (make-motion :linear linear :target point)))))))))))))))

(defun %item-groups (host name motion)
  "The groups of the INSERT of the block NAME that is an item."
  (let ((material (%named-object-handle host "ACAD_MATERIAL" "ByBlock")))
    (%moved-groups host
                   (append (list (cons 0 "INSERT") (cons 100 "AcDbEntity") (cons 8 "0"))
                           (if (%bricscad-p)
                               (list (cons 6 "ByBlock") (cons 347 (or material "0")) (cons 62 0))
                               (list (cons 62 0) (cons 6 "ByBlock") (cons 347 (or material "0"))))
                           (list (cons 440 #x1000000) (cons 370 -2))
                           (unless (%bricscad-p) (list (cons 380 1)))
                           (list (cons 100 "AcDbBlockReference") (cons 2 name) (cons 10 '(0.0d0 0.0d0 0.0d0))
                                 (cons 41 1.0d0) (cons 42 1.0d0) (cons 43 1.0d0) (cons 50 0.0d0)))
                   motion)))

(defun %fit-items (host grid)
  "Put the items of GRID where its numbers say. NIL, and nothing is done, when its path is not there."
  (let ((motions (%grid-motions host grid)))
    (when motions
      (let* ((places (%reordered-locators (mapcar #'car (grid-items grid)) (%grid-locators grid)))
             (places (if (grid-order grid) (%reordered-locators (grid-order grid) places) places)) (items '()))
        (dolist (item (grid-items grid))
          (unless (member (car item) places :test #'equal) (setf (entity-handle-deleted-p (cdr item)) t)))
        (dolist (place places)
          (let* ((there (cdr (assoc place (grid-items grid) :test #'equal)))
                 (groups (%item-groups host (if there (%com-string (%entity-group-value there 2)) (grid-source grid))
                                       (funcall motions place))))
            (if there
                (let ((data (entity-handle-data there)))
                  (setf (entity-handle-data there)
                        (%put-normal (%put-groups data 10 (%group groups 10) 50 (%group groups 50 0.0d0))
                                     (%3d (or (%group groups 210) '(0.0d0 0.0d0 1.0d0))))))
                (setf there (clautolisp.drawing:add-entity (cador-active-drawing host) groups :block (grid-block grid))))
            (push (cons place there) items)))
        (setf (grid-items grid) (nreverse items) (grid-order grid) '())
        t))))

;;; --- The objects of an array ------------------------------------------------------------------------------------------

(defun %matrix-groups (motion)
  (append (%motion-groups motion) (loop for x in '(0.0d0 0.0d0 0.0d0 1.0d0) collect (cons 40 x))))

(defun %insert-matrix-groups (host insert)
  (%matrix-groups (%insert-motion host (entity-handle-data insert))))

(defun %grid-item-groups (host item)
  (destructuring-bind (place . insert) item
    (let* ((motion (%insert-motion host (entity-handle-data insert))) (at (%move-point motion (list 0.0d0 0.0d0 0.0d0)))
           (moved (%still-p (%motion-through (%shift (%v* -1 at)) motion))))
      (append (list (cons 100 "AcDbAssocArrayItem") (cons 90 0)) (loop for n in place collect (cons 90 n))
              (list (cons 90 (if moved 8 12)))
              (if moved (list (cons 11 at)) (%matrix-groups motion))
              (list (cons 330 (entity-handle-id insert)))))))

(defun %grid-dependency-groups (action object index flags value)
  (append (list (cons 0 "ACDBASSOCDEPENDENCY") (cons 330 action) (cons 100 "AcDbAssocDependency") (cons 90 2) (cons 90 0))
          (loop for flag in flags collect (cons 290 flag))
          (list (cons 90 value) (cons 330 object) (cons 290 0) (cons 330 "0") (cons 330 "0") (cons 360 "0") (cons 90 index))))

(defun %vertex-parameter-groups (action name point)
  (list (cons 0 "ACDBASSOCVERTEXACTIONPARAM") (cons 330 action) (cons 100 "AcDbAssocActionParam") (cons 90 1) (cons 90 0) (cons 1 name)
        (cons 100 "AcDbAssocSingleDependencyActionParam") (cons 90 0) (cons 330 "0") (cons 100 "AcDbAssocVertexActionParam")
        (cons 90 0) (cons 10 (%3d point))))

(defun %path-geometry-groups (host grid)
  "The groups of what the path was: a line, a circle or an arc, or pieces; other curves as lines."
  (let* ((entity (%source-entity host (grid-path grid))) (data (entity-handle-data entity)))
    (flet ((line (from to) (list (cons 90 23) (cons 10 (%3d from)) (cons 10 (%3d (%v- to from))))))
      (case (entity-handle-kind entity)
        (:line (line (%3d (%group data 10)) (%3d (%group data 11))))
        ((:circle :arc)
         (let* ((normal (%3d (or (%group data 210) '(0 0 1)))) (axes (%plane-axes normal)) (arc (eq :arc (entity-handle-kind entity)))
                (from (if arc (%num (%group data 50)) 0.0d0)) (to (if arc (%num (%group data 51)) (* 2 pi))))
           (list (cons 90 11) (cons 10 (%plane->world axes (%3d (%group data 10)))) (cons 10 normal) (cons 10 (first axes))
                 (cons 40 (%num (%group data 40))) (cons 40 from) (cons 40 (if (< to from) (+ to (* 2 pi)) to)) (cons 40 0.0d0))))
        (t
         (let* ((curve (%curve-of host entity)) (length (%path-length curve))
                (points (loop for i from 0 to 32
                              collect (%3d (clautolisp.autolisp-host:curve-point-at-dist curve (min length (* i (/ length 32))))))))
           (when (and (eq :lwpolyline (entity-handle-kind entity)) (every #'zerop (mapcar #'%num (%group-values data 42))))
             (let ((axes (%plane-axes (%3d (or (%group data 210) '(0 0 1))))) (height (%num (%group data 38 0.0d0))))
               (setf points (loop for p in (%group-values data 10) collect (%plane->world axes (append (%xy p) (list height)))))
               (when (logtest 1 (or (%group data 70) 0)) (setf points (append points (list (first points)))))))
           (append (list (cons 90 47) (cons 90 (1- (length points))))
                   (loop for (from to) on points while to append (line from to)))))))))

(defun %row-profile-groups (host grid)
  (append (list (cons 0 "ACDBASSOCEDGEACTIONPARAM") (cons 330 (grid-action grid)) (cons 100 "AcDbAssocActionParam") (cons 90 1) (cons 90 0)
                (cons 1 "RowProfile") (cons 100 "AcDbAssocSingleDependencyActionParam") (cons 90 0)
                (cons 330 (or (grid-path-dependency grid) "0")) (cons 100 "AcDbAssocEdgeActionParam") (cons 90 0) (cons 330 "0") (cons 290 1))
          (if (grid-path grid)
              (%path-geometry-groups host grid)
              (list (cons 90 19) (cons 10 '(0.0d0 0.0d0 0.0d0)) (cons 10 (%3d (grid-way grid)))))))

(defun %grid-parameters-needed (host grid)
  "The groups of each parameter of GRID."
  (append (list (%vertex-parameter-groups (grid-action grid) "BaseNormal" (grid-normal grid))
                (%vertex-parameter-groups (grid-action grid) "Origin" (or (grid-origin grid) '(0.0d0 0.0d0 0.0d0))))
          (when (or (and (grid-path grid) (%grid-curve host grid))
                    (and (eq :rectangular (grid-kind grid))
                         (or (%bricscad-p) (> (%vlen (%v- (grid-way grid) '(1.0d0 0.0d0 0.0d0))) 1d-12))))
            (list (%row-profile-groups host grid)))
          (list (%vertex-parameter-groups (grid-action grid) "basePoint" '(0.0d0 0.0d0 0.0d0)))))

(defun %grid-value-groups (grid name value)
  "The groups of one number of the action."
  (append (list (cons 90 0) (cons 1 name)
                (cons 90 (cond ((and (string= name "ItemSpacing") (eq :polar (grid-kind grid))) 2)
                               ((member name *grid-angles* :test #'string=) 2) ((member name *grid-lengths* :test #'string=) 1) (t 0)))
                (cons 90 1) (if (integerp value) (cons 90 value) (cons 40 value)) (cons 330 "0") (cons 330 "0"))))

(defun %write-grid (host grid)
  "Say in the objects of GRID what it is now."
  (when (eq :polar (grid-kind grid))
    (let* ((arm (%v- (grid-base grid) (grid-origin grid))) (axes (%plane-axes (grid-normal grid))) (flat (%world->plane axes arm)))
      (setf (%grid-value grid "ItemSpacing") (%num (abs (%polar-step grid)))
            (%grid-value grid "Radius") (%num (%vlen (%xy flat)))
            (%grid-value grid "StartAngle") (%num (%angle-of flat)))))
  (let ((needed (%grid-parameters-needed host grid)) (old (grid-parameters grid)) (action (grid-action grid)))
    (setf (grid-parameters grid)
          (loop for groups in needed
                for handle = (pop old)
                collect (if handle (progn (%set-object-groups host handle groups) handle) (%new-object host groups))))
    (dolist (handle old) (let ((object (%object-of host handle))) (when object (setf (entity-handle-deleted-p object) t))))
    (%set-object-groups host (grid-body grid)
                        (append (list (cons 0 "ACDBASSOCARRAYACTIONBODY") (cons 330 action) (cons 100 "AcDbAssocActionBody") (cons 90 2)
                                      (cons 100 "AcDbAssocArrayActionBody") (cons 90 1) (cons 1 (cdr (assoc (grid-kind grid) *grid-bodies*)))
                                      (cons 90 0) (cons 90 (length (grid-items grid))) (cons 1 "AcDbAssocArrayItem"))
                                (loop for item in (grid-items grid) append (%grid-item-groups host item))
                                (%insert-matrix-groups host (grid-insert grid))))
    (let ((dependencies (remove nil (list (grid-path-dependency grid) (grid-block-dependency grid) (grid-source-dependency grid)
                                          (grid-insert-dependency grid)))))
      (%set-object-groups
       host action
       (append (list (cons 0 "ACDBASSOCACTION") (cons 330 (grid-network grid)) (cons 100 "AcDbAssocAction") (cons 90 2) (cons 90 0)
                     (cons 330 (grid-network grid)) (cons 360 (grid-body grid)) (cons 90 (grid-index grid))
                     (cons 90 (if (eq :path (grid-kind grid)) 4 3)) (cons 90 (length dependencies)))
               (loop for handle in dependencies collect (cons 360 handle))
               (list (cons 90 0) (cons 90 (length (grid-parameters grid))))
               (loop for handle in (grid-parameters grid) collect (cons 360 handle))
               (list (cons 90 0) (cons 90 (length (%grid-values-in-order grid))))
               (loop for (name . value) in (%grid-values-in-order grid) append (%grid-value-groups grid name value)))))))

(defun %tie-block (host name dependency &optional scales)
  "The record of the block NAME knows its DEPENDENCY, or none; the block SCALES alike in every direction only."
  (let ((record (cador-find-table-record host :block-record name)))
    (when record
      (let ((data (%without-reactor (symbol-table-record-data record))))
        (unless (equalp "BLOCK_RECORD" (%data-type-string data))
          (setf data (list (cons 0 "BLOCK_RECORD") (cons 5 (symbol-table-record-id record)) (cons 100 "AcDbSymbolTableRecord")
                           (cons 100 "AcDbBlockTableRecord") (cons 2 name) (cons 70 0) (cons 280 1) (cons 281 0))))
        (when dependency
          (let ((head (ldiff data (member 100 data :key #'car))))
            (setf data (append (remove 330 head :key #'car) (list (cons 102 "{ACAD_REACTORS") (cons 330 dependency) (cons 102 "}"))
                               (remove 330 head :key #'car :test-not #'eql) (%put-group (nthcdr (length head) data) 281 (if scales 1 0))))))
        (setf (symbol-table-record-data record) data)))))

(defun %tie-grid (host grid)
  "Make the objects of GRID, of which the insert and the blocks are there."
  (let* ((insert (grid-insert grid)) (network (%space-network host (entity-handle-block insert)))
         (index (1+ (nth-value 3 (%network-facts network))))
         (action (%new-object host (list (cons 0 "ACDBASSOCACTION") (cons 330 (entity-handle-id network)))))
         (last (if (grid-path grid) 1 0)))
    (flet ((depends (object index flags value) (%new-object host (%grid-dependency-groups action object index flags value))))
      (setf (grid-network grid) (entity-handle-id network) (grid-index grid) index (grid-action grid) action (grid-parameters grid) '()
            (grid-body grid) (%new-object host (list (cons 0 "ACDBASSOCARRAYACTIONBODY") (cons 330 action)))
            (grid-path-dependency grid) (and (grid-path grid) (depends (grid-path grid) 1 '(1 0 1 1) 0))
            (grid-block-dependency grid) (depends (%block-handle host (grid-block grid)) (+ last 1) '(0 1 1 1) 0)
            (grid-source-dependency grid) (depends (%block-handle host (grid-source grid)) (+ last 2) '(1 0 1 1) 0)
            (grid-insert-dependency grid) (depends (entity-handle-id insert) (+ last 3) '(1 1 1 1) (- (expt 2 31))))
      (%add-reactor insert (grid-insert-dependency grid))
      (%tie-block host (grid-block grid) (grid-block-dependency grid) t)
      (%tie-block host (grid-source grid) (grid-source-dependency grid))
      (when (grid-path grid) (%add-reactor (%source-entity host (grid-path grid)) (grid-path-dependency grid)))
      (%put-network-members host network (append (nth-value 2 (%network-facts network)) (list action)) :index index)
      (%write-grid host grid)
      grid)))

(defun %drop-path (host grid)
  "GRID follows its path no more."
  (let ((path (and (grid-path grid) (%source-entity host (grid-path grid)))) (object (%object-of host (grid-path-dependency grid))))
    (when path (setf (entity-handle-data path) (%without-only-reactor path (grid-path-dependency grid))))
    (when object (setf (entity-handle-deleted-p object) t))
    (setf (grid-path grid) nil (grid-path-dependency grid) nil)))

(defun %drop-grid (host grid)
  "Erase the objects of GRID; its insert and its blocks stay."
  (when (grid-path grid) (%drop-path host grid))
  (%tie-block host (grid-block grid) nil)
  (%tie-block host (grid-source grid) nil)
  (let ((network (%object-of host (grid-network grid))))
    (when network
      (%put-network-members host network (remove (grid-action grid) (nth-value 2 (%network-facts network)) :test #'equalp))))
  (dolist (handle (list* (grid-action grid) (grid-body grid) (grid-insert-dependency grid) (grid-block-dependency grid)
                         (grid-source-dependency grid) (grid-parameters grid)))
    (let ((object (%object-of host handle))) (when object (setf (entity-handle-deleted-p object) t)))))

;;; --- Reading them ------------------------------------------------------------------------------------------------------

(defun %object-kind-p (object kind) (and object (equalp kind (%data-type-string (entity-handle-data object)))))

(defun %read-grid-items (host data)
  "The items in the groups DATA of a body."
  (let ((items '()) (place nil) (inside nil))
    (loop for (code . value) in data
          do (cond ((eql 100 code) (setf inside (equal value "AcDbAssocArrayItem") place '()))
                   ((not inside))
                   ((eql 90 code) (push value place))
                   ((eql 330 code)
                    (let ((insert (%object-of host (princ-to-string value))))
                      (when (and insert (<= 5 (length place)))
                        (push (cons (subseq (reverse place) 1 4) insert) items))
                      (setf inside nil)))))
    (nreverse items)))

(defun %read-grid (host action)
  "The GRID of the object ACTION, or NIL when it is another action."
  (let* ((data (rest (member '(100 . "AcDbAssocAction") (entity-handle-data action) :test #'equal)))
         (body (and data (equalp "ACDBASSOCACTION" (%data-type-string (entity-handle-data action))) (%object-of host (%group data 360))))
         (body-data (and (%object-kind-p body "ACDBASSOCARRAYACTIONBODY") (entity-handle-data body)))
         (kind (car (rassoc (%group (member '(100 . "AcDbAssocArrayActionBody") body-data :test #'equal) 1) *grid-bodies* :test #'equal))))
    (when kind
      (let* ((grid (make-grid :kind kind :action (entity-handle-id action) :network (%group data 330) :body (entity-handle-id body)
                              :normal (list 0.0d0 0.0d0 1.0d0) :way (list 1.0d0 0.0d0 0.0d0) :origin (list 0.0d0 0.0d0 0.0d0)
                              :items (%read-grid-items host body-data)))
             (rest (rest (member 360 data :key #'car))))
        (setf (grid-index grid) (cdr (first rest)))
        (loop for (code . handle) in rest
              for object = (and (eql 360 code) (%object-of host handle)) for facts = (and object (entity-handle-data object))
              do (cond
                   ((%object-kind-p object "ACDBASSOCDEPENDENCY")
                    (let* ((facts (rest (member '(100 . "AcDbAssocDependency") facts :test #'equal)))
                           (target (%source-entity host (%group facts 330))) (name (%block-name-of-handle host (%group facts 330)))
                           (writes (eql 0 (first (%group-values facts 290)))))
                      (cond ((and target (eql (- (expt 2 31)) (third (%group-values facts 90))))
                             (setf (grid-insert grid) target (grid-insert-dependency grid) handle))
                            ((and name writes) (setf (grid-block grid) name (grid-block-dependency grid) handle))
                            (name (setf (grid-source grid) name (grid-source-dependency grid) handle))
                            (target (setf (grid-path grid) (entity-handle-id target) (grid-path-dependency grid) handle)))))
                   (object
                    (setf (grid-parameters grid) (append (grid-parameters grid) (list handle)))
                    (let ((name (%group facts 1)) (point (%group facts 10)))
                      (cond ((equal name "BaseNormal") (setf (grid-normal grid) (%vunit (%3d point))))
                            ((equal name "Origin") (setf (grid-origin grid) (%3d point)))
                            ((and (equal name "RowProfile") (eql 19 (first (last (%group-values facts 90)))))
                             (setf (grid-way grid) (%vunit (%3d (second (%group-values facts 10)))))))))))
        (loop for (pair . more) on data
              when (and (eql 1 (car pair)) (stringp (cdr pair)))
                do (setf (%grid-value grid (cdr pair)) (cdr (third more))))
        (let ((first (cdr (assoc '(0 0 0) (grid-items grid) :test #'equal))))
          (when first (setf (grid-base grid) (%move-point (%insert-motion host (entity-handle-data first)) (list 0.0d0 0.0d0 0.0d0)))))
        (and (grid-insert grid) (grid-source grid) (grid-block grid) grid)))))

(defun %block-name-of-handle (host handle)
  "The name of the block whose record has HANDLE, or NIL."
  (let ((record (and (stringp handle) (clautolisp.drawing:find-table-record-by-handle (cador-active-drawing host) handle))))
    (and record (eq :block-record (symbol-table-record-kind record)) (symbol-table-record-name record))))

(defun %grid-of-insert (host insert)
  "The GRID of the entity INSERT when it is an array."
  (and insert (eq :insert (entity-handle-kind insert))
       (loop for handle in (%reactors-of insert)
             for object = (%object-of host handle)
               thereis (and (%object-kind-p object "ACDBASSOCDEPENDENCY")
                            (let ((action (%object-of host (%group (entity-handle-data object) 330))))
                              (and action (%read-grid host action)))))))

(defun %drawing-grids (host)
  (loop for network in (%drawing-networks host)
        append (loop for handle in (nth-value 2 (%network-facts network))
                     for action = (%object-of host handle)
                     for grid = (and action (%read-grid host action))
                     when grid collect grid)))

;;; --- Making one ------------------------------------------------------------------------------------------------------

(defun %into-block (host name entities motion)
  "Copies of ENTITIES after MOTION in the block NAME."
  (let ((copies '()) (*pending-modified-entities* '()))
    (dolist (entity (funcall '%hatches-first (sort (copy-list entities) #'<
                                                   :key (lambda (entity) (parse-integer (entity-handle-id entity) :radix 16)))))
      (let ((copy (%clone-entity-with-run host entity :signal nil :block name)))
        (push (cons entity copy) copies)
        (%move-entity host copy motion)))
    (funcall '%hatch-copies host (reverse copies))))

(defun %linear-part (motion)
  (make-motion :linear (motion-linear motion) :scale (motion-scale motion) :mirrored (motion-mirrored motion)))

(defun %into-source (grid first)
  "The motion of the objects to the source block; FIRST is that of the first item."
  (let ((back (%shift (%v* -1 (or (grid-given-base grid) (grid-middle grid))))))
    (if (eq :path (grid-kind grid))
        (cond ((grid-given-base grid)
               (if (grid-tangent grid) back (%motion-through (%inverse-motion (%linear-part first)) back)))
              ((grid-tangent grid) (%shift (%v* -1 (motion-target first))))
              (t (%inverse-motion first)))
        back)))

(defun %array-insert (host name point)
  (%command-entity host (list (cons 0 "INSERT") (cons 100 "AcDbEntity") (cons 8 (%current-layer-name host))
                              (cons 100 "AcDbBlockReference") (cons 2 name) (cons 10 point)
                              (cons 41 1.0d0) (cons 42 1.0d0) (cons 43 1.0d0) (cons 50 0.0d0))))

(defun %make-grid (host grid)
  "Make the array that GRID describes, of its SELECTION."
  (let ((base (or (grid-given-base grid) (grid-middle grid))))
    (when (eq :polar (grid-kind grid))
      ;; the centre at the level of the base
      (let ((normal (grid-normal grid)) (origin (grid-origin grid)))
        (setf (grid-base grid) base
              (grid-origin grid) (%v+ origin (%v* (%dot-product (%v- base origin) normal) normal)))))
    (let ((motions (%grid-motions host grid)))
      (when motions
        (%note-order host grid)
        (let* ((into (%into-source grid (funcall motions '(0 0 0)))) (at (if (eq :rectangular (grid-kind grid)) base (list 0.0d0 0.0d0 0.0d0))))
          (cond
            ((grid-associative grid)
             (setf (grid-source grid) (%new-dimension-block host nil "*U") (grid-block grid) (%new-dimension-block host nil "*U"))
             (%into-block host (grid-source grid) (grid-selection grid) into)
             (dolist (entity (grid-selection grid)) (%erase-entity-and-run host entity))
             (%fit-items host grid)
             (setf (grid-insert grid) (%array-insert host (grid-block grid) at))
             (%tie-grid host grid))
            (t
             (dolist (place (%grid-locators grid))
               (let ((motion (%motion-through (%shift at) (%motion-through (funcall motions place) into))))
                 ;; AutoCAD leaves the objects, BricsCAD makes new ones
                 (unless (and (equal place '(0 0 0)) (not (%bricscad-p)) (%still-p motion))
                   (dolist (entity (grid-selection grid)) (%copy-moved host entity (%tidy-motion motion) :in-command t)))))
             (when (or (%bricscad-p)
                       (not (%still-p (%motion-through (%shift at) (%motion-through (funcall motions '(0 0 0)) into)))))
               (dolist (entity (grid-selection grid)) (%erase-entity-and-run host entity))))))))))

;;; --- What the commands ask --------------------------------------------------------------------------------------------

(defvar *answers* '() "The tokens that a command on arrays has not read yet.")

(defvar *hosts-with-upright-items* (make-hash-table :test 'eq)
  "Those whose last ARRAYPATH said not to align the items.")

(defun %first-version-p () (and (not (%bricscad-p)) (not (eql 2 *command-version*))))

(defun %answer (kinds &rest options)
  "(values ANSWER KEY) of the first token that is of one of KINDS, :NUMBER, :COUNT, a whole number from 1 on, or :POINT, or spells one of
OPTIONS, (KEY . SPELLINGS). The products refuse the others and ask again. RETURN gives NIL. Without an answer the command ends."
  (loop
    (let ((token (first *answers*)))
      (when (or (null token) (%note-input-end token)) (setf *answers* '()) (throw 'no-more-answers t))
      (pop *answers*)
      (when (equal "" token) (return nil))
      (let ((number (%command-token-number token)))
        (when (and number (member :number kinds)) (return number))
        (when (and number (member :count kinds) (<= 1 number) (notany (lambda (c) (find c ".eE")) token)) (return (values (round number)))))
      (let ((option (find-if (lambda (option) (apply #'%command-option-p token (rest option))) options)))
        (when option (return (values nil (first option)))))
      (when (member :point kinds)
        (let ((point (%command-token-point token))) (when point (return point)))))))

(defun %answer-point () (loop (let ((point (%answer '(:point)))) (when point (return point)))))

(defun %answer-distance (default &rest options)
  "(values DISTANCE KEY): a number, two points, or RETURN for DEFAULT."
  (multiple-value-bind (answer key) (apply #'%answer '(:number :point) options)
    (values (cond (key nil) ((null answer) default) ((consp answer) (%vlen (%v- (%answer-point) answer))) (t answer)) key)))

(defun %answer-spacing (grid name count)
  "The distance NAME between the COUNT rows, items or levels, or the whole one after Total."
  (multiple-value-bind (distance key) (%answer-distance (%grid-value grid name) '(:total "t" "total"))
    (setf (%grid-value grid name)
          (%num (if (eq :total key)
                    (/ (%answer-distance (* (%num (%grid-value grid name)) (max 1 (1- count)))) (max 1 (1- count)))
                    distance)))))

(defun %answer-count (grid name)
  (setf (%grid-value grid name) (or (%answer '(:count)) (%grid-count grid name))))

(defun %answer-yes-p (default)
  (let ((key (nth-value 1 (%answer '() '(:yes "y" "yes") '(:no "n" "no"))))) (if key (eq :yes key) default)))

(defun %angle-from-degrees (degrees) (* degrees (/ pi 180)))

(defun %set-fill (grid angle)
  "The items of a polar GRID fill ANGLE, clockwise when it is negative."
  (setf (%grid-value grid "FillAngle") (%num (if (zerop angle) (* 2 pi) (min (abs angle) (* 2 pi))))
        (%grid-value grid "Direction") (if (minusp angle) 0 1)))

(defun %set-angle-between (grid degrees)
  (%set-fill grid (* (%angle-from-degrees degrees) (max 1 (1- (%grid-count grid "Items"))))))

(defun %note-order (host grid)
  "The items there will be. BricsCAD, and ARRAYEDIT, make them at each answer: the new ones come after the others."
  (let ((curve (and (eq :path (grid-kind grid)) (%grid-curve host grid)))) (when curve (%settle-path-numbers grid curve)))
  (setf (grid-order grid) (%reordered-locators (grid-order grid) (%grid-locators grid))))

(defun %put-associative (host grid)
  (setf (grid-associative grid) (%answer-yes-p (grid-associative grid)))
  (host-set-derived-sysvar host "ARRAYASSOCIATIVITY" (if (grid-associative grid) 1 0)))

(defun %put-base (grid point)
  "The answer POINT to Base point. BricsCAD adds that of a rectangular array to the middle."
  (setf (grid-given-base grid)
        (cond ((not (eq :rectangular (grid-kind grid))) point)
              (t (%report-edit-option "Base point of a rectangular array" "it is this point"
                                      "it is this point away from the middle of the objects")
                 (if (%bricscad-p) (%v+ (grid-middle grid) point) point)))))

(defun %put-rows (grid)
  (let ((count (%answer-count grid "Rows")))
    (%answer-spacing grid "RowSpacing" count)
    (setf (%grid-value grid "RowElevation") (%num (%answer-distance (%grid-value grid "RowElevation"))))))

(defun %put-levels (grid) (%answer-spacing grid "LevelSpacing" (%answer-count grid "Levels")))

(defun %put-method (grid divide)
  (setf (%grid-value grid "Method") (if divide 0 1))
  (when (and divide (not (%bricscad-p))) (setf (%grid-value grid "FillPath") 0.0d0)))

(defun %put-path-distance (grid)
  "The first version asks for the distance after the number of items, or for Divide or Total."
  (multiple-value-bind (distance key)
      (%answer-distance (%grid-value grid "ItemSpacing") '(:divide "d" "divide") '(:total "t" "total"))
    (%put-method grid (eq :divide key))
    (case key
      (:divide)
      (:total (setf (%grid-value grid "ItemSpacing")
                    (%num (/ (%answer-distance (%grid-value grid "ItemSpacing")) (max 1 (1- (%grid-count grid "Items")))))
                    (%grid-value grid "FillPath") 0.0d0))
      (t (setf (%grid-value grid "ItemSpacing") (%num distance) (%grid-value grid "FillPath") 0.0d0)))))

(defun %put-path-items (grid)
  (cond ((eql 0 (%grid-value grid "Method" 1)) (%answer-count grid "Items"))
        ((%first-version-p) (%answer-count grid "Items") (%put-path-distance grid))
        (t (setf (%grid-value grid "ItemSpacing") (%num (%answer-distance (%grid-value grid "ItemSpacing"))))
           (let ((count (%answer '(:count) '(:fill "f" "fill"))))
             (when count (setf (%grid-value grid "Items") count))
             (setf (%grid-value grid "FillPath") (if count 0.0d0 1.0d0))))))

(defun %put-array-tangent (grid)
  "The way of the objects that lies along the path: two points, or Normal, for which their z does."
  (multiple-value-bind (from key) (%answer '(:point) '(:normal "n" "normal"))
    (cond ((eq :normal key) (setf (%grid-value grid "Orientation") 0 (grid-tangent grid) t))
          (from
           (let* ((way (%v- (%answer-point) from)) (axes (%plane-axes (grid-normal grid))) (flat (%world->plane axes way)))
             (unless (< (%vlen flat) 1d-12)
               (setf (%grid-value grid "TangentOrientationAngle") (%num (%angle-of flat)) (grid-tangent grid) t)))))))

(defparameter *array-options*
  '((:associative "as" "associative") (:method "m" "method") (:base "b" "base" "basepoint") (:replace "rep" "replace")
    (:reset "res" "reset") (:tangent "t" "tangent" "tangentdirection") (:count "cou" "count") (:spacing "s" "spacing")
    (:columns "col" "columns") (:items "i" "items") (:angle "a" "anglebetween") (:fill "f" "fillangle") (:rotate "rot" "rotateitems")
    (:rows "r" "rows") (:align "a" "alignitems") (:height "z" "zdirection") (:levels "l" "levels") (:exit "x" "exit")))

(defun %options-of-array (grid editing)
  (let ((first (%first-version-p)))
    (append (unless editing '(:associative)) (when editing '(:replace :reset)) '(:base)
            (ecase (grid-kind grid)
              (:rectangular (if (or first editing) '(:columns :rows) '(:count :spacing :columns :rows)))
              (:polar '(:items :angle :fill :rotate :rows))
              (:path (append '(:items :rows :align :height) (unless (and first (not editing)) '(:method))
                             (unless (or first editing) '(:tangent)))))
            '(:levels :exit))))

(defun %spellings-of-array (grid editing)
  (loop for key in (%options-of-array grid editing)
        for option = (assoc key *array-options*)
        collect (cond ((and (eq :rows key) (eq :polar (grid-kind grid)) (not editing)) '(:rows "row" "rows"))
                      ;; no other option of BricsCAD begins so
                      ((and (eq :associative key) (%bricscad-p) (eq :rectangular (grid-kind grid))) '(:associative "a" "associative"))
                      (t option))))

(defun %ask-options (host grid &key editing)
  "The options of the array until eXit or RETURN."
  (loop with options = (%spellings-of-array grid editing)
        with ordered = (or editing (%bricscad-p))
          initially (when ordered (%note-order host grid))
        for key = (nth-value 1 (apply #'%answer '() options))
        while (and key (not (eq :exit key)))
        do (ecase key
             (:associative (%put-associative host grid))
             (:base (let ((point (%answer '(:point))))
                      (when point (if editing (%rebase-grid host grid point) (%put-base grid point)))))
             (:replace (%replace-in-grid host grid))
             (:reset (%reset-grid grid))
             (:count (%answer-count grid "Items") (%answer-count grid "Rows"))
             (:spacing (setf (%grid-value grid "ItemSpacing") (%num (%answer-distance (%grid-value grid "ItemSpacing")))
                             (%grid-value grid "RowSpacing") (%num (%answer-distance (%grid-value grid "RowSpacing")))))
             (:columns (%answer-spacing grid "ItemSpacing" (%answer-count grid "Items")))
             (:rows (%put-rows grid))
             (:levels (%put-levels grid))
             (:items (if (eq :path (grid-kind grid)) (%put-path-items grid) (%answer-count grid "Items")))
             (:angle (let ((degrees (%answer '(:number)))) (when degrees (%set-angle-between grid degrees))))
             (:fill (%set-fill grid (%angle-from-degrees (or (%answer '(:number)) 360))))
             (:rotate (setf (%grid-value grid "AlignItems") (if (%answer-yes-p t) 1 0)))
             (:align (let ((yes (%answer-yes-p (not (eql 0 (%grid-value grid "AlignItems" 1))))))
                       (setf (%grid-value grid "AlignItems") (if yes 1 0))
                       ;; BricsCAD does not mind that of ARRAYEDIT
                       (unless (and editing (%bricscad-p)) (%remember-alignment host yes))))
             (:height (setf (%grid-value grid "MaintainZ") (if (%answer-yes-p t) 1.0d0 0.0d0)))
             (:tangent (%put-array-tangent grid))
             (:method (let ((method (nth-value 1 (%answer '() '(:divide "d" "divide") '(:measure "m" "measure")))))
                        (when method (%put-method grid (eq :divide method))))))
           (when ordered (%note-order host grid))))

(defun %remember-alignment (host yes)
  "The next ARRAYPATH aligns its items as this one."
  (setf (gethash host *hosts-with-upright-items*) (not yes)))

;;; the first version

(defun %span-in-axes (grid vector)
  "The parts of VECTOR along the columns and the rows of GRID."
  (values (%dot-product vector (grid-way grid)) (%dot-product vector (%cross-product (grid-normal grid) (grid-way grid)))))

(defun %answer-corner (grid &rest options)
  "(values COLUMNS ROWS KEY): the ways to a corner; a number goes along the columns, or the rows when there is one column."
  (multiple-value-bind (answer key) (apply #'%answer '(:number :point) options)
    (cond ((consp answer)
           (multiple-value-bind (x y) (%span-in-axes grid (%v- answer (or (grid-given-base grid) (grid-middle grid)))) (values x y nil)))
          ((and answer (= 1 (%grid-count grid "Items")) (< 1 (%grid-count grid "Rows"))) (values 0.0d0 answer nil))
          (answer (values answer 0.0d0 nil))
          (t (values nil nil key)))))

(defun %ask-first-rectangle (grid)
  (loop
    (multiple-value-bind (x y key)
        (%answer-corner grid '(:base "b" "basepoint") '(:angle "a" "angle") '(:count "c" "count"))
      (cond (x (flet ((count-in (name spacing way)
                        (setf (%grid-value grid name) (1+ (floor (+ 1d-9 (/ (abs way) (%grid-value grid spacing))))))))
                 (count-in "Items" "ItemSpacing" x) (count-in "Rows" "RowSpacing" y))
               (return))
            ((eq :base key) (let ((point (%answer '(:point)))) (when point (%put-base grid point))))
            ((eq :angle key)
             (let ((degrees (or (%answer '(:number)) 0.0d0)))
               (setf (grid-way grid) (%tidy (%turned-way (grid-way grid) (grid-normal grid) (%angle-from-degrees degrees))))))
            (t (setf (%grid-value grid "Rows") (or (%answer '(:count)) 4) (%grid-value grid "Items") (or (%answer '(:count)) 4))
               (return)))))
  (multiple-value-bind (x y) (%answer-corner grid '(:spacing "s" "spacing"))
    (if x
        (flet ((space-in (name count way)
                 (when (< 1 (%grid-count grid count))
                   (setf (%grid-value grid name) (%num (/ way (1- (%grid-count grid count))))))))
          (space-in "ItemSpacing" "Items" x) (space-in "RowSpacing" "Rows" y))
        (loop for (name count) in '(("RowSpacing" "Rows") ("ItemSpacing" "Items"))
              when (< 1 (%grid-count grid count))
                do (setf (%grid-value grid name) (%num (%answer-distance (%grid-value grid name))))))))

(defun %ask-centre (grid)
  "The centre of a polar array, or its axis."
  (loop
    (multiple-value-bind (point key) (%answer '(:point) '(:base "b" "basepoint") '(:axis "a" "axisofrotation"))
      (cond (point (setf (grid-origin grid) point) (return))
            ((eq :base key) (let ((base (%answer '(:point)))) (when base (%put-base grid base))))
            ((eq :axis key)
             (let* ((from (%answer-point)) (way (%v- (%answer-point) from)))
               (unless (< (%vlen way) 1d-12)
                 (setf (grid-origin grid) from (grid-normal grid) (%vunit way) (grid-way grid) (first (%plane-axes (%vunit way))))
                 (return))))))))

(defun %ask-first-polar (grid)
  (multiple-value-bind (count key) (%answer '(:count) '(:angle "a" "anglebetween"))
    (if (eq :angle key)
        (let ((degrees (or (%answer '(:number)) 90.0d0)))
          (setf (%grid-value grid "Items") (or (%answer '(:count)) 4))
          (%set-angle-between grid degrees))
        (progn (setf (%grid-value grid "Items") (or count 4))
               (%set-fill grid (%angle-from-degrees (or (%answer '(:number)) 360)))))))

(defun %ask-path (host grid)
  "The path. The array begins at the end nearer to the pick; one of an entity by its name is at the origin of the world."
  (loop
    (when (or (null *answers*) (%note-input-end (first *answers*))) (setf *answers* '()) (throw 'no-more-answers t))
    (let* ((token (first *answers*)) (point (and (stringp token) (string/= "" token) (%command-token-point token))) (entity (%take-pick host *answers*)))
      (pop *answers*)
      (let ((curve (and entity (%curve-of host entity))))
        (when curve
          (setf (grid-path grid) (entity-handle-id entity))
          (let* ((from (or point (list 0.0d0 0.0d0 0.0d0))) (near (%3d (clautolisp.autolisp-host:curve-closest-point curve from)))
                 (along (%num (or (ignore-errors (clautolisp.autolisp-host:curve-dist-at-point curve near)) 0.0d0))))
            (when (and (< (/ (%path-length curve) 2) along)
                       ;; both ends as near: the start
                       (< (+ 1d-9 (%vlen (%v- near from)))
                          (%vlen (%v- (%3d (clautolisp.autolisp-host:curve-point-at-dist curve 0.0d0)) from)))) (setf (%grid-value grid "PathDirection") 0)))
          (return))))))

(defun %box-of-selection (host entities)
  "(values MIDDLE SIZES), in the world; the sizes are along the axes of the UCS."
  (let ((corners '()) (into (if *command-ucs* (%inverse-motion (%frame-motion *command-ucs*)) (%shift (list 0.0d0 0.0d0 0.0d0)))))
    (dolist (entity entities)
      (destructuring-bind (&optional from to) (%entity-bounding-box host entity)
        (when from
          (loop for x in (list (first from) (first to))
                do (loop for y in (list (second from) (second to))
                         do (loop for z in (list (or (third from) 0.0d0) (or (third to) 0.0d0))
                                  do (push (%move-point into (%3d (list x y z))) corners)))))))
    (let* ((corners (or corners (list (list 0.0d0 0.0d0 0.0d0))))
           (low (apply #'mapcar #'min corners)) (high (apply #'mapcar #'max corners)))
      (values (%move-point (%inverse-motion into) (%v* 0.5d0 (%v+ low high))) (%v- high low)))))

(defun %new-grid (host kind entities)
  "The GRID of KIND, with the numbers before the first answer."
  (multiple-value-bind (middle sizes) (%box-of-selection host entities)
    (flet ((spacing (size) (if (< size 1d-9) 1.0d0 (%num (* 3/2 size)))))
      (let ((grid (make-grid :kind kind :selection entities :middle middle :sizes sizes
                             :normal (%tidy (%command-direction (list 0.0d0 0.0d0 1.0d0)))
                             :way (%tidy (%command-direction (list 1.0d0 0.0d0 0.0d0)))
                             :associative (not (eql 0 (%sysvar-value host "ARRAYASSOCIATIVITY" 1)))))
            (rows (if (eq :rectangular kind) 3 1)))
        (setf (%grid-value grid "ItemSpacing") (spacing (first sizes)) (%grid-value grid "RowSpacing") (spacing (second sizes))
              (%grid-value grid "LevelSpacing") (spacing (third sizes)) (%grid-value grid "Rows") rows (%grid-value grid "Levels") 1
              (%grid-value grid "RowElevation") 0.0d0
              (%grid-value grid "Items") (ecase kind (:rectangular 4) (:polar 6) (:path 1)))
        (ecase kind
          (:rectangular (setf (%grid-value grid "AlignItems") 0 (%grid-value grid "AxesAngle") (/ pi 2)))
          (:polar (setf (%grid-value grid "AlignItems") 1 (%grid-value grid "FillAngle") (* 2 pi)))
          (:path (setf (%grid-value grid "AlignItems") (if (gethash host *hosts-with-upright-items*) 0 1)
                       (%grid-value grid "FillPath") 1.0d0 (%grid-value grid "MaintainZ") 1.0d0 (%grid-value grid "Orientation") 1
                       (%grid-value grid "Method") 1 (%grid-value grid "PathDirection") 1
                       (%grid-value grid "TangentOrientationAngle") 0.0d0)))
        grid))))

(defun %take-array (host tokens kind &optional stays)
  "ARRAYRECT, ARRAYPOLAR and ARRAYPATH: the objects, then the answers for KIND. When the program ends it at the options, the array is
there if it STAYS, and on BricsCAD as soon as it shows."
  (multiple-value-bind (entities rest) (%command-selection host tokens)
    (if (or (null entities) (%input-ended-early-p))
        rest
        (let* ((*answers* rest) (grid (%new-grid host kind entities)) (first (%first-version-p))
               (shown nil) (type (ecase kind (:rectangular 0) (:path 1) (:polar 2)))
               (unfinished (catch 'no-more-answers
                             (host-set-derived-sysvar host "ARRAYTYPE" type)
                             (ecase kind
                               (:rectangular (when first (%ask-first-rectangle grid)))
                               (:polar (%ask-centre grid) (when first (%ask-first-polar grid)))
                               (:path (%ask-path host grid)
                                (when first
                                  (setf (%grid-value grid "Items") (max 1 (round (or (%answer '(:number)) 1))))
                                  (%put-path-distance grid))))
                             (setf shown t)
                             (%ask-options host grid)
                             nil)))
          (when (and (ecase kind (:rectangular t) (:polar (grid-origin grid)) (:path (grid-path grid)))
                     (or (not unfinished) (%bricscad-p) (and shown stays)))
            (%make-grid host grid))
          *answers*))))

(defun %cmd-arrayrect (host tokens) (%take-array host tokens :rectangular))
(defun %cmd-arraypolar (host tokens) (%take-array host tokens :polar))
(defun %cmd-arraypath (host tokens) (%take-array host tokens :path))

(defun %cmd-classic-array (host tokens)
  "-ARRAY: Rectangular, the rows, the columns and the distances between them, or the two corners of a cell; or Polar, the centre, the
items, the angle to fill, or RETURN for the items or 0 for the angle and the angle between them, and whether they turn."
  (multiple-value-bind (entities rest) (%command-selection host tokens)
    (if (or (null entities) (%input-ended-early-p))
        rest
        (let ((*answers* rest))
          (catch 'no-more-answers
            (if (eq :polar (nth-value 1 (%answer '() '(:rectangular "r" "rectangular") '(:polar "p" "polar"))))
                (%ask-classic-polar host entities)
                (%ask-classic-rectangle host entities)))
          *answers*))))

(defun %ask-classic-rectangle (host entities)
  (let* ((rows (or (%answer '(:count)) 1)) (columns (or (%answer '(:count)) 1)) (row-gap 0) (column-gap 0))
    (when (< 1 rows)
      (let ((answer (or (%answer '(:number :point)) 0)))
        (if (consp answer)
            (let ((other (%answer-point)))
              (setf row-gap (- (second other) (second answer)) column-gap (- (first other) (first answer)) columns (max 1 columns)))
            (setf row-gap answer))
        (when (and (< 1 columns) (not (consp answer))) (setf column-gap (or (%answer '(:number)) 0)))))
    (when (and (= 1 rows) (< 1 columns)) (setf column-gap (or (%answer '(:number)) 0)))
    (%rect-array host entities rows columns row-gap column-gap :column-major (not (%command-bricscad-p)))))

(defun %ask-classic-polar (host entities)
  (let* ((centre (%answer-point)) (items (%answer '(:count))) (fill (or (%answer '(:number)) 360)) (between nil))
    (when (and items (zerop fill)) (setf fill nil))
    (unless (and items fill)
      (setf between (loop thereis (%answer '(:number))))
      (if items
          (setf fill (* between (1- items)))
          (setf items (1+ (floor (+ 1d-9 (abs (/ fill between))))) fill (* (signum fill) (abs between) (1- items)))))
    (let ((turn (%answer-yes-p t)))
      (if between
          (loop for i from 1 below items
                do (dolist (entity entities)
                     (%copy-rotated host entity centre (* i (/ fill (1- items)) (/ pi 180)) turn)))
          (%polar-array host entities centre items fill turn)))))

(defun %cmd-array (host tokens)
  "ARRAY: by COMMAND, the old one, as -ARRAY; in AutoCAD after (INITCOMMANDVERSION 2) the kind, then what the first version asks for it."
  (if (or (%bricscad-p) (%first-version-p))
      (%cmd-classic-array host tokens)
      (multiple-value-bind (entities rest) (%command-selection host tokens)
        (if (or (null entities) (%input-ended-early-p))
            rest
            (let* ((*answers* rest) (kind :rectangular)
                   (unfinished (catch 'no-more-answers
                                 (setf kind (or (nth-value 1 (%answer '() '(:rectangular "r" "rectangular") '(:path "pa" "path") '(:polar "po" "polar")))
                                                :rectangular))
                                 nil)))
              (if unfinished
                  *answers*
                  (let ((*command-version* 1))
                    (%take-array host (append (mapcar #'entity-handle-id entities) (list "") *answers*) kind t))))))))

;;; --- ARRAYEDIT -------------------------------------------------------------------------------------------------------

(defun %grid-insert-motion (host grid) (%insert-motion host (entity-handle-data (grid-insert grid))))

(defun %grid-first-motion (host grid)
  (let ((first (cdr (assoc '(0 0 0) (grid-items grid) :test #'equal))))
    (if first (%insert-motion host (entity-handle-data first)) (%shift (list 0.0d0 0.0d0 0.0d0)))))

(defun %source-parts (host name)
  (remove-if (lambda (entity) (or (null entity) (entity-handle-deleted-p entity))) (%dimension-block-entities host name)))

(defun %rebase-grid (host grid point)
  "POINT, in the world, is the base of GRID: its objects stay where they are in the first item."
  (let* ((outer (%grid-insert-motion host grid)) (first (%grid-first-motion host grid))
         (in-block (%move-point (%inverse-motion outer) point)) (in-source (%move-point (%inverse-motion first) in-block)))
    (dolist (part (%source-parts host (grid-source grid))) (%move-entity host part (%shift (%v* -1 in-source))))
    (ecase (grid-kind grid)
      (:rectangular
       (let ((data (entity-handle-data (grid-insert grid))))
         (setf (entity-handle-data (grid-insert grid)) (%moved-groups host data (%shift (%v- point (motion-target outer)))))))
      (:polar (setf (grid-base grid) in-block))
      (:path))))

(defun %item-at (host grid point)
  "The place of the item of GRID at POINT, in the world: the one whose box is the nearest."
  (let ((point (%move-point (%inverse-motion (%grid-insert-motion host grid)) point)) (best nil) (least nil))
    (dolist (item (grid-items grid) best)
      (destructuring-bind (&optional from to) (%entity-bounding-box host (cdr item))
        (when from
          (let ((away (%vlen (mapcar (lambda (p a b) (max 0 (- a p) (- p b))) (%xy point) (%xy from) (%xy to)))))
            (when (or (null least) (< away least)) (setf least away best (car item)))))))))

(defun %replace-in-grid (host grid)
  "Replace: objects, their base point, then the items to replace, or Source objects for all of them."
  (multiple-value-bind (entities rest) (%command-selection host *answers*)
    (setf *answers* rest)
    (when entities
      (let ((base (%answer '(:point))) (places '()) (every nil))
        (unless base (setf base (%box-of-selection host entities)))
        (loop
          (multiple-value-bind (point key) (%answer '(:point) '(:source "s" "sourceobjects"))
            (when (eq :source key) (setf every t) (return))
            (unless point (return))
            (let ((place (%item-at host grid point))) (when place (pushnew place places :test #'equal)))))
        (cond
          (every
           (let ((old (%source-parts host (grid-source grid))))
             (%into-block host (grid-source grid) entities (%shift (%v* -1 base)))
             (dolist (part old) (%erase-entity-and-run host part))))
          (places
           (let ((name (%new-dimension-block host nil "*U")))
             (%into-block host name entities (%shift (%v* -1 base)))
             (dolist (place (reverse places))
               (let ((old (cdr (assoc place (grid-items grid) :test #'equal))))
                 (setf (entity-handle-deleted-p old) t
                       (grid-items grid)
                       (append (remove place (grid-items grid) :key #'car :test #'equal)
                               (list (cons place (clautolisp.drawing:add-entity
                                                  (cador-active-drawing host)
                                                  (%put-group (remove 5 (copy-tree (entity-handle-data old)) :key #'%code) 2 name)
                                                  :block (grid-block grid)))))))))))
        (when (or every places) (dolist (entity entities) (%erase-entity-and-run host entity)))
        (setf (grid-order grid) (%reordered-locators (mapcar #'car (grid-items grid)) (grid-order grid)))))))

(defun %reset-grid (grid)
  "The items that were replaced come back."
  (loop for (nil . insert) in (grid-items grid)
        do (setf (entity-handle-data insert) (%put-group (entity-handle-data insert) 2 (grid-source grid)))))

(defun %cmd-arrayedit (host tokens)
  "ARRAYEDIT: an associative array, then what to change."
  (let* ((*answers* tokens) (grid nil)
         (unfinished
           (catch 'no-more-answers
             (loop until grid
                   do (when (or (null *answers*) (%note-input-end (first *answers*))) (setf *answers* '()) (throw 'no-more-answers t))
                      (setf grid (%grid-of-insert host (%take-pick host *answers*)))
                      (pop *answers*))
             (setf (grid-order grid) (mapcar #'car (grid-items grid)))
             (%ask-options host grid :editing t)
             nil)))
    (when (and grid (or (not unfinished) (%bricscad-p)) (%fit-items host grid))
      (%write-grid host grid)
      (%note-entity-modified (grid-insert grid)))
    *answers*))

;;; --- What follows ----------------------------------------------------------------------------------------------------

(defun %last-insert-matrix (host grid)
  "The sixteen numbers of the insert when the array was written."
  (last (%group-values (entity-handle-data (%object-of host (grid-body grid))) 40) 16))

(defun %same-numbers-p (a b) (and (= (length a) (length b)) (every (lambda (x y) (< (abs (- x y)) 1d-9)) a b)))

(defun %take-scale (host grid)
  "AutoCAD scales the objects and the distances of an array, not its insert."
  (let* ((data (entity-handle-data (grid-insert grid))) (scales (mapcar (lambda (code) (%num (%group data code 1.0d0))) '(41 42 43)))
         (scale (abs (first scales))))
    (when (and (every (lambda (other) (< (abs (- (abs other) scale)) 1d-9)) scales) (< 1d-9 (abs (- scale 1))))
      (%report-edit-option "SCALE of an associative array" "its objects and its distances have the scale" "its insert has the scale")
      (unless (%bricscad-p)
        (let ((motion (%scaling (list 0.0d0 0.0d0 0.0d0) scale)))
          (dolist (name (remove-duplicates (cons (grid-source grid) (loop for (nil . item) in (grid-items grid)
                                                                          collect (%com-string (%entity-group-value item 2))))
                                           :test #'equalp))
            (dolist (part (%source-parts host name)) (%move-entity host part motion))))
        (dolist (name '("ItemSpacing" "RowSpacing" "RowElevation" "LevelSpacing"))
          (unless (and (string= name "ItemSpacing") (eq :polar (grid-kind grid)))
            (setf (%grid-value grid name) (* scale (%num (%grid-value grid name 0.0d0))))))
        (setf (grid-base grid) (%v* scale (grid-base grid)) (grid-origin grid) (%v* scale (grid-origin grid)))
        (setf (entity-handle-data (grid-insert grid))
              (apply #'%put-groups data (loop for code in '(41 42 43) for old in scales append (list code (/ old scale)))))
        (%fit-items host grid)))))

(defun %to-the-origin (grid)
  (setf (entity-handle-data (grid-insert grid))
        (%put-normal (%put-groups (entity-handle-data (grid-insert grid)) 10 (list 0.0d0 0.0d0 0.0d0) 41 1.0d0 42 1.0d0 43 1.0d0 50 0.0d0)
                     (list 0.0d0 0.0d0 1.0d0))))

(defun %settle-grid (host grid)
  (let* ((insert (grid-insert grid)) (path (and (grid-path grid) (%source-entity host (grid-path grid)))))
    (cond
      ((entity-handle-deleted-p insert) (%drop-grid host grid))
      (t
       (when (and path (entity-handle-deleted-p path))
         (%drop-path host grid)
         (%write-grid host grid)
         (setf path nil))
       (let* ((matrix (%last-insert-matrix host grid)) (now (mapcar #'cdr (%insert-matrix-groups host insert)))
              (moved (not (%same-numbers-p matrix now))))
         (cond
           ((and path (listp *pending-modified-entities*) (member path *pending-modified-entities*))
            (when moved
              (%take-scale host grid)
              (when (%same-numbers-p matrix (mapcar #'cdr (%matrix-groups (%shift (list 0.0d0 0.0d0 0.0d0))))) (%to-the-origin grid)))
            (when (%fit-items host grid)
              (%write-grid host grid)
              (%note-entity-modified insert)))
           (moved (%take-scale host grid) (%write-grid host grid))))))))

(defun %settle-grids (host)
  "A command has done its work: the arrays follow."
  (let ((*command-ucs* nil)) (dolist (grid (%drawing-grids host)) (%settle-grid host grid))))

(defun %copied-block (host old)
  "A copy of the block OLD, and ((PART . COPY) ...)."
  (let ((new (%new-dimension-block host nil "*U")) (copies '()))
    (dolist (part (%source-parts host old))
      (push (cons part (%clone-entity-with-run host part :signal nil :block new)) copies))
    (funcall '%hatch-copies host (reverse copies))
    new))

(defun %array-copied (host entity copy round)
  "COPY of the array ENTITY has its own blocks. It is on a path when ROUND, a list (ENTITY . COPY), has that one too."
  (let ((grid (%grid-of-insert host entity)))
    (when grid
      (let* ((path (and (grid-path grid) (cdr (assoc (grid-path grid) round :key #'entity-handle-id :test #'equalp))))
             (before (%insert-matrix-groups host entity)) (new (copy-grid grid)) (sources '()))
        (flet ((copied (name)
                 (cdr (or (assoc name sources :test #'equalp)
                          (first (push (cons name (%copied-block host name)) sources))))))
          ;; AutoCAD makes the block of the objects first
          (unless (%bricscad-p) (copied (grid-source grid)))
          (setf (grid-block new) (%new-dimension-block host nil "*U") (grid-source new) (copied (grid-source grid))
                (grid-insert new) copy (grid-path new) (and path (entity-handle-id path))
                (grid-items new)
                (loop for (place . item) in (grid-items grid)
                      collect (cons place (clautolisp.drawing:add-entity
                                           (cador-active-drawing host)
                                           (%put-group (remove 5 (copy-tree (entity-handle-data item)) :key #'%code)
                                                       2 (copied (%com-string (%entity-group-value item 2))))
                                           :block (grid-block new))))))
        (setf (entity-handle-data copy) (%put-group (%without-reactor (entity-handle-data copy)) 2 (grid-block new)))
        (when path
          (setf (entity-handle-data path) (%without-only-reactor path (grid-path-dependency grid)))
          (when (%same-numbers-p (mapcar #'cdr before) (mapcar #'cdr (%matrix-groups (%shift (list 0.0d0 0.0d0 0.0d0)))))
            (%to-the-origin new)
            (%fit-items host new)))
        (%tie-grid host new)))))

(defun %array-copies (host copies)
  "COPIES are (ENTITY . COPY), of a command."
  (dolist (round (%copy-rounds copies))
    (loop for (entity . copy) in round do (%array-copied host entity copy round))))

(defun %array-parts (host insert)
  "The command EXPLODE: the objects of the array INSERT at each of its items, or NIL when it is none."
  (let ((grid (%grid-of-insert host insert)))
    (when grid
      (let ((outer (%grid-insert-motion host grid)))
        (loop for (nil . item) in (grid-items grid)
              for motion = (%motion-through outer (%insert-motion host (entity-handle-data item)))
              append (let* ((parts (%source-parts host (%com-string (%entity-group-value item 2))))
                            (new (loop for part in parts collect (%exploded-part host insert part motion t t))))
                       (funcall '%hatch-copies host (mapcar #'cons parts new))
                       new))))))

(define-cador-command "ARRAYRECT" '%cmd-arrayrect)
(define-cador-command "ARRAYPOLAR" '%cmd-arraypolar)
(define-cador-command "ARRAYPATH" '%cmd-arraypath)
(define-cador-command "ARRAY" '%cmd-array)
(define-cador-command "-ARRAY" '%cmd-classic-array)
(define-cador-command "ARRAYEDIT" '%cmd-arrayedit)
