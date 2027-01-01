(in-package #:clautolisp.cador)

;;;; The ActiveX methods on the parts of an entity (activex-emulation-2, slice 7): the vertices
;;;; of polylines, the points of splines, the loops and the pattern of hatches, the attributes
;;;; of references; meshes, tolerances and CopyObjects. What each product answers was measured
;;;; 2026-12-23 in GUI AutoCAD 2022, BricsCAD V25.2 and V27.1
;;;; (probes/sunset/probe-activex-step2m.lsp).

(defun %index-error (method index)
  (%automation-error "Automation Error. ~A: invalid index ~S" method index))

(defun %index-argument (value count method)
  "The index VALUE of one of COUNT things."
  (let ((index (%com-plain value)))
    (if (and (integerp index) (< -1 index count)) index (%index-error method value))))

(defun %change-entity (entity data)
  "Give ENTITY the groups DATA; NIL, what the methods that change one return."
  (setf (entity-handle-data entity) data)
  (%note-entity-modified entity)
  nil)

(defun %insert-at (list index element) (append (subseq list 0 index) (list element) (nthcdr index list)))
(defun %remove-at (list index) (append (subseq list 0 index) (nthcdr (1+ index) list)))
(defun %replace-at (list index element) (append (subseq list 0 index) (list element) (nthcdr (1+ index) list)))

;;; --- Vertices ------------------------------------------------------------------------------

(defun %vertex-widths (vertex head)
  "The widths of the lightweight VERTEX, its groups, in the polyline of the groups HEAD."
  (let ((constant (%num (%group head 43 0.0d0))))
    (list (%num (%group vertex 40 constant)) (%num (%group vertex 41 constant)))))

(defun %vertex-get-width (host entity index)
  (handler-case (%vertex-width-values host entity index)
    ;; AutoCAD: no error, the variables stay nil
    (clautolisp.autolisp-runtime:autolisp-runtime-error (condition)
      (if (%bricscad-p) (error condition) (list nil nil)))))

(defun %vertex-width-values (host entity index)
  (let ((data (entity-handle-data entity)))
    (if (eq :lwpolyline (entity-handle-kind entity))
        (multiple-value-bind (head vertices) (%split-lwpolyline data)
          (%vertex-widths (nth (%index-argument index (length vertices) "GetWidth") vertices) head))
        (let* ((vertices (%own-vertices host entity))
               (vertex (entity-handle-data
                        (nth (%index-argument index (length vertices) "GetWidth") vertices))))
          (list (%num (%group vertex 40 0.0d0)) (%num (%group vertex 41 0.0d0)))))))

(defun %vertex-set-width (host entity index start end)
  (let ((start (%number-argument start "SetWidth")) (end (%number-argument end "SetWidth")))
    (if (eq :lwpolyline (entity-handle-kind entity))
        (multiple-value-bind (head vertices tail) (%split-lwpolyline (entity-handle-data entity))
          (let ((index (%index-argument index (length vertices) "SetWidth")))
            (%change-entity
             entity
             (append (%drop-groups head 43)
                     (loop for vertex in vertices
                           for i from 0
                           for (w0 w1) = (if (= i index)
                                             (list start end)
                                             (%vertex-widths vertex head))
                           append (list* (first vertex) (cons 40 w0) (cons 41 w1)
                                         (%drop-groups (rest vertex) 40 41)))
                     tail))))
        (let* ((vertices (%own-vertices host entity))
               (vertex (nth (%index-argument index (length vertices) "SetWidth") vertices)))
          (setf (entity-handle-data vertex)
                (%put-groups (entity-handle-data vertex) 40 start 41 end))
          (%note-entity-modified entity)
          nil))))

(defun %vertex-get-bulge (host entity index)
  (let ((vertices (%own-vertices host entity)))
    (%num (or (%entity-group-value (nth (%index-argument index (length vertices) "GetBulge") vertices)
                                   42)
              0.0d0))))

(defun %vertex-set-bulge (host entity index bulge)
  (let* ((vertices (%own-vertices host entity))
         (vertex (nth (%index-argument index (length vertices) "SetBulge") vertices)))
    (setf (entity-handle-data vertex)
          (%put-group (entity-handle-data vertex) 42 (%number-argument bulge "SetBulge")))
    (%note-entity-modified entity)
    nil))

(defun %add-vertex (host entity index point)
  "LWPolyline.AddVertex(Index, Vertex): POINT becomes the vertex INDEX."
  (declare (ignore host))
  (let ((point (%unwrap-com-point point "AddVertex")))
    ;; BricsCAD takes a point in space
    (unless (or (= 2 (length point)) (and (%bricscad-p) (< 2 (length point))))
      (%automation-error "Automation Error. AddVertex: a vertex has two coordinates"))
    (multiple-value-bind (head vertices tail) (%split-lwpolyline (entity-handle-data entity))
      (let ((index (%index-argument index (1+ (length vertices)) "AddVertex")))
        (%change-entity
         entity
         (append (%put-group head 90 (1+ (length vertices)))
                 (apply #'append
                        (%insert-at vertices index
                                    (cons (cons 10 (mapcar #'%num (subseq point 0 2)))
                                          (%new-vertex-groups head))))
                 tail))))))

(defun %append-vertex (host entity point)
  (let* ((given (%unwrap-com-point point "AppendVertex"))
         (point (cond ((and (%bricscad-p) (consp given) (< 3 (length given))) (subseq given 0 3))
                      ((and (eq :autocad (%current-product)) (consp given) (= 2 (length given))) (%refuse-value "AppendVertex" point))
                      (t (%point-argument point "AppendVertex"))))
         (points (mapcar (lambda (vertex) (%3d (%entity-group-value vertex 10)))
                         (%own-vertices host entity))))
    (%put-vertices host entity (append points (list point)))
    (%change-entity entity (%fitted-again host entity))))

(defun %entity-coordinate (host entity index &optional (new nil new-p))
  "The property Coordinate(INDEX): one of the points of Coordinates; it becomes NEW if given."
  (let* ((row (%entity-property entity "Coordinates"))
         (size (if (eq :lwpolyline (entity-handle-kind entity)) 2 3))
         (points (%point-values (%get-entity-property host entity row) "Coordinates" size))
         (index (%index-argument index (length points) "Coordinate")))
    (if new-p
        (let ((point (%unwrap-com-point new "Coordinate")))
          (unless (= size (length point)) (%refuse-value "Coordinate" new))
          (if (eq :polyline (entity-handle-kind entity))
              ;; a vertex of its own height, also in a plane polyline
              (let ((vertex (nth index (%own-vertices host entity))))
                (setf (entity-handle-data vertex)
                      (%put-group (entity-handle-data vertex) 10 point))
                (%note-entity-modified entity))
              (%put-entity-property host entity row "Coordinates"
                                    (%points-variant (%replace-at points index point))))
          new)
        (%wrap-com-point (nth index points)))))

;;; The edges of a 3DFACE: AutoCAD answers whether the edge shows, whatever the name says, and
;;; so takes the value.

(defun %face-get-edge (host entity index)
  (declare (ignore host))
  (let ((hidden (%flag-value (entity-handle-data entity) 70
                             (ash 1 (%index-argument index 4 "GetInvisibleEdge")))))
    (%vlax-boolean (if (%bricscad-p) hidden (not hidden)))))

(defun %face-set-edge (host entity index value)
  (declare (ignore host))
  (let ((index (%index-argument index 4 "SetInvisibleEdge")) (true (%truth-argument value "SetInvisibleEdge")))
    (%change-entity entity (%put-flag (entity-handle-data entity) 70 (ash 1 index)
                                      (if (%bricscad-p) true (not true))))))

;;; --- Splines ----------------------------------------------------------------------------------

(defun %spline-point-method (code method)
  "The function that gives the point INDEX of the groups CODE of a spline."
  (lambda (host entity index)
    (declare (ignore host))
    (let ((points (%group-points (entity-handle-data entity) code)))
      (%wrap-com-point (nth (%index-argument index (length points) method) points)))))

(defun %spline-set-control-point (host entity index point)
  (declare (ignore host))
  (let* ((data (entity-handle-data entity)) (points (%group-points data 10))
         (index (%index-argument index (length points) "SetControlPoint")))
    (%change-entity entity
                    (%with-plane-of-points
                     (%without-fit
                      (%replace-run data 10
                                    (%replace-at points index
                                                 (%point-argument point "SetControlPoint"))))))))

(defun %change-fit-points (entity points method)
  (%change-entity entity (%refitted-spline (entity-handle-data entity) method nil :points points)))

(defun %spline-set-fit-point (host entity index point)
  (declare (ignore host))
  (let ((points (%group-points (entity-handle-data entity) 11)))
    (when (and (%bricscad-p) (integerp (%com-plain index)) (minusp (%com-plain index)))
      ;; nothing is changed, and nothing said
      (return-from %spline-set-fit-point nil))
    (%change-fit-points entity
                        (%replace-at points (%index-argument index (length points) "SetFitPoint")
                                     (%point-argument point "SetFitPoint"))
                        "SetFitPoint")))

(defun %spline-add-fit-point (host entity index point)
  (declare (ignore host))
  (let ((points (%group-points (entity-handle-data entity) 11)))
    (%change-fit-points entity
                        (%insert-at points
                                    ;; before the first one or after the last one when it is beyond
                                    (let ((at (%com-plain index)))
                                      (if (integerp at) (max 0 (min at (length points))) (%index-error "AddFitPoint" index)))
                                    (%point-argument point "AddFitPoint"))
                        "AddFitPoint")))

(defun %spline-delete-fit-point (host entity index)
  (declare (ignore host))
  (let ((points (%group-points (entity-handle-data entity) 11)))
    (%change-fit-points entity
                        (%remove-at points
                                    (%index-argument index (length points) "DeleteFitPoint"))
                        "DeleteFitPoint")))

(defun %spline-weights (data)
  (or (mapcar #'%num (%group-values data 41))
      (make-list (length (%group-values data 10)) :initial-element 1.0d0)))

(defun %report-weightless ()
  (clautolisp.autolisp-runtime:report-vendor-divergence
   "document-method" "vlax-invoke-method" "GetWeight of a spline without weights" "an error" "-1"))

(defun %spline-get-weight (host entity index)
  (declare (ignore host))
  (let* ((data (entity-handle-data entity)) (weights (%spline-weights data)))
    (unless (or (assoc 41 data) (not (integerp (%com-plain index))))
      (%report-weightless)
      (case (%current-product)
        (:autocad (%automation-error "Automation Error. GetWeight: the spline is not rational"))
        (:bricscad (return-from %spline-get-weight -1.0d0))))
    (nth (%index-argument index (length weights) "GetWeight") weights)))

(defun %spline-set-weight (host entity index weight)
  (declare (ignore host))
  (when (%bricscad-p) (%automation-error "Automation Error. SetWeight: the spline is not rational"))
  (let* ((data (entity-handle-data entity)) (weights (%spline-weights data))
         (index (%index-argument index (length weights) "SetWeight"))
         (weight (%number-argument weight "SetWeight")))
    (unless (plusp weight) (%refuse-value "SetWeight" weight))
    (let* ((data (%put-flag (%drop-groups data 41) 70 4 t))
           (controls (member 10 data :key #'car)))
      (%change-entity entity
                      (append (ldiff data controls)
                              (mapcar (lambda (weight) (cons 41 weight))
                                      (%replace-at weights index weight))
                              controls)))))

(defun %reverse-spline-method (host entity)
  (declare (ignore host))
  (let* ((data (entity-handle-data entity))
         (knots (mapcar #'%num (%group-values data 40)))
         (ends (+ (first knots) (car (last knots))))
         (start (%group data 12)) (end (%group data 13)))
    (flet ((back (vector) (%tidy (%v* -1 (%3d vector)))))
      (setf data (%replace-run data 40 (reverse (mapcar (lambda (knot) (- ends knot)) knots))))
      (dolist (code '(41 10 11))
        (when (%group data code)
          (setf data (%replace-run data code (reverse (%group-values data code))))))
      ;; a tangent that is not there on one side is not there on the other afterwards
      (loop for (pair . more) on data
            for new = (case (and (consp pair) (car pair))
                        (12 (cons 12 (back (or end '(0 0 0)))))
                        (13 (cons 13 (back (or start '(0 0 0)))))
                        (t pair))
            collect new into result
            finally (return (%change-entity entity result))))))

(defun %spline-purge-fit-data (host entity)
  (declare (ignore host))
  (when (and (%bricscad-p) (null (%group (entity-handle-data entity) 11)))
    (%automation-error "Automation Error E_FAIL; [IOdaSpline] function [PURGEFITDATA] unspecified error~%"))
  (%change-entity entity (%without-fit (entity-handle-data entity))))

;;; --- Hatches -------------------------------------------------------------------------------------

(defun %hatch-set-pattern (host entity type name)
  "Hatch.SetPattern(PatternType, PatternName): the pattern keeps the scale and the angle."
  (when (and (%gradient-p (entity-handle-data entity)) (not (%bricscad-p)))
    (%automation-error "Automation Error. SetPattern: the hatch is a gradient"))
  (let* ((data (entity-handle-data entity))
         (scale (%group data 41)) (angle (%group data 52))
         (new (%add-hatch host nil type name 0)))
    (flet ((pattern (data) (member 75 data :key #'car)))
      (setf (entity-handle-data entity)
            (append (%put-groups (ldiff data (pattern data)) 2 (%group new 2) 70 (%group new 70))
                    (pattern new)
                    (remove-if-not #'xdata-cell-p data)))
      (loop for (property value) in `(("PatternScale" ,scale) ("PatternAngle" ,angle))
            when (and value (%group new 41))
              do (setf (entity-handle-data entity)
                       (or (funcall (third (%entity-property entity property))
                                    host entity (entity-handle-data entity) value)
                           (entity-handle-data entity))))
      (%note-entity-modified entity)
      nil)))

(defun %hatch-insert-loop (host entity index type objects)
  "Hatch.InsertLoopAt(Index, LoopType, Loop)."
  (let* ((type (%integer-value type "InsertLoopAt" 0 (if (eq :autocad (%current-product)) 15 63))) (count (%group (entity-handle-data entity) 91 0)) (place (%com-plain index))
         (index (cond ((and (integerp place) (not (<= 0 place count)))
                       (funcall '%report-member "a place beyond the loops for InsertLoopAt" "nothing is done" "an error")
                       (if (eq :autocad (%current-product)) (return-from %hatch-insert-loop nil) (%index-error "InsertLoopAt" index)))
                      (t (%index-argument index (1+ count) "InsertLoopAt")))))
    (%hatch-append-loop host entity objects type "InsertLoopAt")
    ;; it was added after the others
    (let* ((data (entity-handle-data entity))
           (from (rest (member 91 data :key #'car)))
           (tail (member 75 from :key #'car))
           (loops '()))
      (dolist (pair (ldiff from tail))
        (if (eql 92 (car pair)) (push (list pair) loops) (push pair (first loops))))
      (setf loops (reverse (mapcar #'reverse loops)))
      (setf (entity-handle-data entity)
            (append (ldiff data from)
                    (apply #'append (%insert-at (butlast loops) index (car (last loops))))
                    tail))
      nil)))

;;; --- References and texts --------------------------------------------------------------------------

(defun %constant-attributes (host entity)
  "Insert.GetConstantAttributes(): the constant attribute definitions of the block."
  (%wrap-com-objects
   (loop for vla in (host-vlax-collection-items
                     host (com-object->vla (%block-object host (%entity-group-value entity 2))))
         for part = (cador-find-entity-by-handle host (%vla-handle host vla))
         when (and (eq :attdef (entity-handle-kind part))
                   (logtest 2 (or (%entity-group-value part 70) 0)))
           collect vla)))

(defparameter *entity-part-methods*
  `(("Display" 1 %viewport-display :viewport)
    ("ClipBoundary" 1 %raster-clip-boundary :image)
    ("ClipBoundary" 1 %underlay-clip-boundary :pdfunderlay :pdfreference)
    ("GetWidth" 1 %vertex-get-width :lwpolyline :polyline-2d)
    ("SetWidth" 3 %vertex-set-width :lwpolyline :polyline-2d)
    ("GetBulge" 1 %vertex-get-bulge :polyline-2d)
    ("SetBulge" 2 %vertex-set-bulge :polyline-2d)
    ("AddVertex" 2 %add-vertex :lwpolyline)
    ("AppendVertex" 1 %append-vertex :polyline-2d :polyline-3d)
    ("AppendVertex" 1 %append-mesh-row :polygon-mesh)
    ("Coordinate" nil %entity-coordinate
                  :lwpolyline :polyline-2d :polyline-3d :polygon-mesh :polyface-mesh :solid :trace
                  :3dface :leader :mesh)
    ("GetInvisibleEdge" 1 %face-get-edge :3dface)
    ("SetInvisibleEdge" 2 %face-set-edge :3dface)
    ("GetControlPoint" 1 ,(%spline-point-method 10 "GetControlPoint") :spline)
    ("SetControlPoint" 2 %spline-set-control-point :spline)
    ("GetFitPoint" 1 ,(%spline-point-method 11 "GetFitPoint") :spline)
    ("SetFitPoint" 2 %spline-set-fit-point :spline)
    ("AddFitPoint" 2 %spline-add-fit-point :spline)
    ("DeleteFitPoint" 1 %spline-delete-fit-point :spline)
    ("GetWeight" 1 %spline-get-weight :spline)
    ("SetWeight" 2 %spline-set-weight :spline)
    ("Reverse" 0 %reverse-spline-method :spline)
    ("PurgeFitData" 0 %spline-purge-fit-data :spline)
    ("ElevateOrder" 1 %spline-elevate-order :spline)
    ("SetPattern" 2 %hatch-set-pattern :hatch)
    ("InsertLoopAt" 3 %hatch-insert-loop :hatch)
    ("GetLoopAt" 1 %hatch-loop-at :hatch)
    ("Evaluate" 0 %nothing-to-do :leader)
    ("ResetBlock" 0 %nothing-to-do :insert)
    ("UpdateMTextAttribute" 0 %nothing-to-do :attdef :attrib)
    ("ConvertToAnonymousBlock" 0 %convert-to-anonymous-block :insert)
    ("ConvertToStaticBlock" 1 %convert-to-static-block :insert)
    ("GetConstantAttributes" 0 %constant-attributes :insert)
    ("GetDynamicBlockProperties" 0 ,(lambda (host entity)
                                      (declare (ignore host entity))
                                      (%wrap-com-objects '()))
                                 :insert)
    ("GetLeaderIndex" 1 %leader-index-method :multileader)
    ("GetLeaderLineIndexes" 1 %leader-line-indexes :multileader)
    ("GetLeaderLineVertices" 1 %leader-line-vertices :multileader)
    ("SetLeaderLineVertices" 2 %set-leader-line-vertices :multileader)
    ("GetVertexCount" 1 %leader-vertex-count :multileader)
    ("GetDoglegDirection" 1 %dogleg-direction :multileader)
    ("SetDoglegDirection" 2 %set-dogleg-direction :multileader)
    ("AddLeader" 0 %add-empty-leader :multileader)
    ("AddLeaderLine" 2 %add-leader-line :multileader)
    ("AddLeaderLineEx" 1 %add-leader-line-ex :multileader)
    ("RemoveLeader" 1 %remove-leader :multileader)
    ("RemoveLeaderLine" 1 %remove-leader-line :multileader)
    ("GetBlockAttributeValue" 1 %leader-attribute-value :multileader)
    ("SetBlockAttributeValue" 2 %set-leader-attribute-value :multileader)
    ("FieldCode" 0 %entity-field-code :text :mtext))
  "(METHOD ARGUMENTS FUNCTION . CLASSES), CLASSES as in DEFINE-ENTITY-PROPERTY.")

(defparameter *methods-of-32*
  (loop for (name . numbers) in '(("BlockAttributeValue" "" "2") ("BlockTableRecordId" "" "2") ("FieldId" "" "2") ("GridLinetype" ""))
        append (loop for number in numbers
                     collect (format nil "Get~A~A" name number) collect (format nil "Set~A~A" name number)))
  "The methods that BricsCAD has a second time with 32 after the name, for numbers of objects of 32 bits.")

(defun %name-of-32 (name)
  "NAME without a 32 at its end that BricsCAD adds to a method."
  (let ((end (- (length name) 2)))
    (if (and (plusp end) (string= "32" name :start2 end) (%bricscad-p)
             (member (subseq name 0 end) *methods-of-32* :test #'string-equal))
        (subseq name 0 end)
        name)))

(defun %entity-part-method (entity name)
  "The row of the method NAME of ENTITY in *ENTITY-PART-METHODS*, or NIL."
  (let ((rows (remove (%name-of-32 name) *entity-part-methods* :key #'first :test-not #'string-equal)))
    (and rows (not (and (eq :mesh (entity-handle-kind entity)) (%bricscad-p))) ; Coordinate is AutoCAD's
         (let ((classes (%entity-classes entity)))
           (find-if (lambda (row) (intersection (cdddr row) classes)) rows)))))

;;; --- Meshes and tolerances ---------------------------------------------------------------------------

(defun %add-mesh (host owner method marker vertex-marker header vertices)
  "A POLYLINE with the groups HEADER and VERTICES, the lists of groups after the markers."
  (let ((layer (cons 8 (%current-layer-name host))))
    (prog1 (%create-entity host owner
                           (append (%entity-head host "POLYLINE" marker)
                                   (list (cons 66 1) (cons 10 (list 0.0d0 0.0d0 0.0d0)))
                                   header)
                           method)
      (dolist (vertex vertices)
        (%create-entity host owner
                        (append (list (cons 0 "VERTEX") (cons 100 "AcDbEntity") layer)
                                ;; a face is no vertex
                                (unless (eql 128 (%group vertex 70))
                                  (list (cons 100 "AcDbVertex")))
                                (list (cons 100 (if (eql 128 (%group vertex 70))
                                                    "AcDbFaceRecord"
                                                    vertex-marker)))
                                vertex)
                        method))
      (%create-entity host owner (list (cons 0 "SEQEND") (cons 100 "AcDbEntity") layer) method))))

(defun %add-3d-mesh (host owner rows columns points)
  "Add3DMesh(M, N, PointsMatrix)."
  (let ((points (%points-argument points "Add3DMesh" :minimum 1))
        (rows (%com-plain rows)) (columns (%com-plain columns)))
    ;; probe-odd-method-arguments-3.lsp, 2026-12-30
    (unless (and (integerp rows) (integerp columns)
                 (case (%current-product)
                   (:autocad (and (<= -32768 rows 32767) (<= -32768 columns 32767) (<= 4 (length points))))
                   (:bricscad (and (<= 2 rows 256) (<= 2 columns 256)))
                   (t (and (<= 2 rows 256) (<= 2 columns 256) (= (* rows columns) (length points))))))
      (%invalid-argument "Add3DMesh" "number of points"))
    (unless (and (<= 2 rows 256) (<= 2 columns 256) (= (* rows columns) (length points)))
      (%report-member "another number of points of a mesh than its rows and columns make, or fewer than 2 rows or columns"
                      "taken when there are four points" "taken when there are 2 to 256 rows and columns"))
    (%add-mesh host owner "Add3DMesh" "AcDbPolygonMesh" "AcDbPolygonMeshVertex"
               (list (cons 70 16) (cons 71 rows) (cons 72 columns))
               (loop for point in points collect (list (cons 10 point) (cons 70 64))))))

(defun %add-polyface-mesh (host owner points faces)
  "AddPolyfaceMesh(VerticesList, FaceList): the faces are four vertices from 1, less than 0
before an edge that does not show."
  (let ((points (%points-argument points "AddPolyfaceMesh" :minimum 3))
        (faces (mapcar #'%com-plain (%com-list faces))))
    (unless (and faces (zerop (mod (length faces) 4))
                 (every (lambda (n) (and (integerp n) (<= (abs n) (length points)))) faces))
      (%invalid-argument "AddPolyfaceMesh" "faces"))
    (%add-mesh host owner "AddPolyfaceMesh" "AcDbPolyFaceMesh" "AcDbPolyFaceMeshVertex"
               (list (cons 70 64) (cons 71 (length points)) (cons 72 (/ (length faces) 4)))
               (append (loop for point in points collect (list (cons 10 point) (cons 70 192)))
                       (loop for (a b c d) on faces by #'cddddr
                             collect (list (cons 10 (list 0.0d0 0.0d0 0.0d0)) (cons 70 128)
                                           (cons 71 a) (cons 72 b) (cons 73 c) (cons 74 d)))))))

(defun %add-tolerance (host owner text point direction)
  (declare (ignore owner))
  (let* ((direction (%point-argument direction "AddTolerance")) (length (%vlen direction)))
    (unless (and (< (abs (- length 1)) 1d-9) (zerop (third direction)))
      (%report-member "a direction of a tolerance that is not one long or not in the plane" "one long, or an error when it is not in the plane"
                      "as it is"))
    (unless (or (zerop (third direction)) (%bricscad-p)) (%invalid-argument "AddTolerance" "direction"))
    (append (%entity-head host "TOLERANCE" "AcDbFcf")
            (list (cons 3 (or (%sysvar-value host "DIMSTYLE" nil) "Standard"))
                  (cons 10 (%point-argument point "AddTolerance"))
                  (cons 1 (%string-argument text))
                  (cons 210 (list 0.0d0 0.0d0 1.0d0))
                  (cons 11 (if (or (zerop length) (%bricscad-p)) direction (%tidy (%vunit direction))))))))

(define-entity-property "MVertexCount" (:polygon-mesh) :get (%group data 71 0))
(define-entity-property "NVertexCount" (:polygon-mesh) :get (%group data 72 0))
(define-entity-property "MClose" (:polygon-mesh)
  :get (%flag-value data 70 1) :put (%put-flag data 70 1 value))
(define-entity-property "NClose" (:polygon-mesh)
  :get (%flag-value data 70 32) :put (%put-flag data 70 32 value))
(define-entity-property "MDensity" (:polygon-mesh)
  :get (%group data 73 0) :put (%put-group data 73 (%integer-value value name 2 256)))
(define-entity-property "NDensity" (:polygon-mesh)
  :get (%group data 74 0) :put (%put-group data 74 (%integer-value value name 2 256)))

(define-entity-property "Type" (:polygon-mesh)
  :get (case (%group data 75 0) (5 1) (6 2) (8 3) (t 0))
  :put (if (eql value (case (%group data 75 0) (5 1) (6 2) (8 3) (t 0)))
           nil
           (%automation-error "Automation Error. Type: meshes are not smoothed here")))

(define-entity-property "NumberOfVertices" (:polyface-mesh) :get (%group data 71 0))
(define-entity-property "NumberOfFaces" (:polyface-mesh) :get (%group data 72 0))

(define-entity-property "Coordinates" (:polygon-mesh :polyface-mesh)
  :get (%points-variant (mapcar (lambda (vertex) (%3d (%entity-group-value vertex 10)))
                                (%own-vertices host entity)))
  :put (let ((points (%point-values value name 3)))
         ;; the size of a mesh does not change
         (unless (= (length points) (length (%own-vertices host entity)))
           (%refuse-value name value))
         (%put-vertices host entity points)))

(define-entity-property "TextStyle" (:tolerance)
  :get (%dimension-text-style host data) :put (%put-dimension-text-style host data value name))

(define-entity-property "TextString" (:tolerance)
  :get (%al-string (%group data 1 "")) :put (%put-group data 1 (%string-value value name)))
(define-entity-property "InsertionPoint" (:tolerance)
  :get (%point-variant (%group data 10)) :put (%put-group data 10 (%point-value value name)))
(define-entity-property "DirectionVector" (:tolerance)
  :get (%point-variant (%group data 11))
  ;; BricsCAD takes any; that of AutoCAD lies in the plane of the tolerance
  :put (let ((vector (%point-value value name)) (normal (%3d (%group data 210 '(0 0 1)))))
         (cond ((or (%bricscad-p) (zerop (%vlen vector))) (%put-group data 11 vector))
               ((< 1d-9 (abs (/ (%dot-product vector normal) (%vlen vector)))) (%refuse-value name value))
               (t (%put-group data 11 (%tidy (%vunit vector)))))))
(define-entity-property "Normal" (:tolerance)
  :get (%point-variant (%group data 210 '(0 0 1)))
  :put (%put-group data 210 (%normal-value value name)))

(macrolet
    ((variables ()
       `(progn
          ,@(loop for (name variable type range) in '(("TextHeight" "DIMTXT" :real (:above 0))
                                                      ("ScaleFactor" "DIMSCALE" :real (:above 0)))
                  collect `(define-entity-property ,name (:tolerance)
                             :get (%get-variable host data ,variable ,type)
                             :put (%put-variable host data value name ,variable ,type ',range)))
          ,@(loop for (name variable) in '(("DimensionLineColor" "DIMCLRD") ("TextColor" "DIMCLRT"))
                  collect `(define-entity-property ,name (:tolerance)
                             :get (or (%dimension-value host data ,variable) 0)
                             :put (%put-dimension-variables host data ,variable
                                                            (%integer-value value name 0 256)))))))
  (variables))

(define-entity-property "StyleName" (:tolerance)
  :get (%al-string (%group data 3 "Standard"))
  :put (let ((record (cador-find-table-record host :dimstyle (%string-value value name))))
         (if record
             (%put-group data 3 (symbol-table-record-name record))
             (%refuse-value name value))))

;;; --- CopyObjects ----------------------------------------------------------------------------------------

(defun %copied-to (host entity owner)
  "A copy of ENTITY and its parts in the block OWNER."
  (flet ((copy (entity)
           (let* ((ename (%create-entity host owner
                                         (remove-if (lambda (pair) (member (car pair) '(-1 5 67 330 410)))
                                                    (copy-tree (entity-handle-data entity)))
                                         "CopyObjects" 'copy-objects))
                  (new (cador-find-entity-by-handle host (ename->handle ename 'copy-objects))))
             (%own-extension-dictionary host new)
             (when (eq :image (entity-handle-kind new)) (%note-copied-image host new))
             (when (member (entity-handle-kind new) '(:pdfunderlay :pdfreference)) (funcall '%note-new-underlay host new))
             ename)))
    (prog1 (host-vlax-ename->vla-object host (copy entity))
      (mapc #'copy (%entity-parts host entity)))))

(defun %in-the-order-of (entities copies)
  "COPIES in the order of the handles of their originals, ENTITIES."
  (mapcar #'cdr (stable-sort (mapcar (lambda (entity copy) (cons (parse-integer (entity-handle-id entity) :radix 16) copy)) entities copies)
                             #'< :key #'car)))

(defun %document-copy-objects (host args)
  "Document.CopyObjects(Objects, [Owner]): the copies, in the block Owner or beside each; with
:ID-PAIRS after them, the list of the IDPair objects and the copies."
  (destructuring-bind (objects &optional owner id-pairs) args
    (when (and owner (funcall '%of-another-drawing-p host owner) (%com-list objects))
      (multiple-value-bind (copies originals) (funcall '%copies-in-another-drawing host (%com-list objects) owner)
       (when (null originals)
         (%report-member "CopyObjects of records into another drawing" "nil" "the copies"))
       (let ((result (cond ((and (null originals) (eq :autocad (%current-product))) nil)
                           ((or (%bricscad-p) (null originals)) (%wrap-com-objects copies))
                           (t (%wrap-com-objects (%in-the-order-of originals copies))))))
        (return-from %document-copy-objects (if id-pairs (list (%id-pairs host (%com-list objects) copies) result) result)))))
    (let* ((entities (mapcar (lambda (vla) (cador-find-entity-by-handle host (%vla-handle host vla)))
                             (%com-list objects)))
           (kind (and owner (cador-com-object-collection-kind
                             (resolve-vla-object host owner 'vlax-invoke-method)))))
      (when (or (null entities)
                (and owner (not (and (consp kind) (eq :block-entities (car kind))))))
        (%invalid-argument "CopyObjects"))
      (let* ((copies (mapcar (lambda (entity)
                               (if owner
                                   (%copied-to host entity (%space-owner-name kind))
                                   (%entity-copy host entity)))
                             entities))
             ;; probe-idioms-3.lsp, 2026-12-30: they are made in the order of the list, but AutoCAD gives them in that of their originals
             (result (%wrap-com-objects
                      (if (%bricscad-p)
                          copies
                          (%in-the-order-of entities copies)))))
        (if id-pairs
            ;; BricsCAD leaves the variable nil
            (list (%id-pairs host (%com-list objects) copies) result)
            result)))))

(defun %id-pairs (host originals copies)
  "The IDPair objects of CopyObjects, of AutoCAD."
  (and (not (%bricscad-p))
       (%com-array :object (loop for original in originals for copy in copies collect (%id-pair host original copy)))))

(defun %id-pair (host original copy)
  "An IDPair: the ObjectID of ORIGINAL and that of its COPY."
  (let* ((object (%register-cador-com-object host (make-cador-com-object :progid "AutoCAD.IDPair")))
         (properties (cador-com-object-properties object)))
    (flet ((id (vla) (host-vlax-get-property host vla "ObjectID")))
      (setf (gethash "Key" properties) (id original) (gethash "Value" properties) (id copy)))
    (dolist (name '("IsCloned" "IsPrimary" "IsOwnerXlated") (com-object->vla object))
      (setf (gethash name properties) t))))

;;; --- Attributes ------------------------------------------------------------------------------------------

(macrolet
    ((flags (&rest rows)
       `(progn ,@(loop for (name bit . classes) in rows
                       collect `(define-entity-property ,name ,classes
                                  :get (%flag-value data 70 ,bit)
                                  :put (%put-flag data 70 ,bit value))))))
  (flags ("Invisible" 1 :attdef :attrib) ("Constant" 2 :attdef) ("Verify" 4 :attdef) ("Preset" 8 :attdef)))

;; an attribute of an insert only says that it is constant
(define-entity-property "Constant" (:attrib) :get (%flag-value data 70 2))

(define-entity-property "FieldLength" (:attdef :attrib)
  :get (%group data 73 0) :put (%put-group data 73 (%integer-value value name 0)))

(defun %lock-position-cell (data)
  "The last group 280: AutoCAD has another before the prompt."
  (find 280 data :key #'car :from-end t))

(define-entity-property "LockPosition" (:attrib)
  :get (eql 1 (cdr (%lock-position-cell data))))
(define-entity-property "LockPosition" (:attdef)
  :get (eql 1 (cdr (%lock-position-cell data)))
  :put (let ((cell (%lock-position-cell data)) (new (cons 280 (if value 1 0))))
         (if cell (substitute new cell data :test #'eq) (append data (list new)))))
