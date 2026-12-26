(in-package #:clautolisp.cador)

;;;; ENTMAKE of 3D polylines and meshes, of MESH, HELIX, solids and regions, and the commands HELIX and
;;;; 3DMESH. Measured 2026-12-24 in AutoCAD 2022, BricsCAD V25.2 and V27.1
;;;; (probes/sunset/probe-entmake-solids.lsp and -2.lsp).

;;; --- The vertices of a polyline ---------------------------------------------------------------

(defun %open-polyline (host)
  "The POLYLINE whose vertices are being made, or NIL."
  (let* ((handle (cador-open-complex-handle host))
         (entity (and handle (cador-find-entity-by-handle host handle))))
    (and entity (equalp "POLYLINE" (%data-type-string (entity-handle-data entity))) entity)))

(defun %run-of-polyline (host head)
  "The entities made after the POLYLINE HEAD, the newest first."
  (loop for handle in (cador-creation-order host)
        until (equal handle (entity-handle-id head))
        for entity = (cador-find-entity-by-handle host handle)
        when entity collect entity))

(defun %abandon-polyline (host head)
  "End the run of the POLYLINE HEAD: AutoCAD makes nothing of it, BricsCAD what it has."
  (setf (cador-open-complex-handle host) nil)
  (let ((drawing (cador-active-drawing host)))
    (if (%bricscad-p)
        (clautolisp.drawing:add-entity
         drawing (list (cons 0 "SEQEND") (cons 8 (%entity-group-value head 8))
                       (cons 330 (entity-handle-id head)))
         :block (entity-handle-block head))
        (dolist (entity (append (%run-of-polyline host head) (list head)))
          (setf (entity-handle-deleted-p entity) t))))
  nil)

(defun %vertex-kind (flags)
  "The kind of the polylines that have the vertices of FLAGS."
  (cond ((logtest 32 flags) :3d)
        ((logtest 128 flags) :faces)
        ((logtest 64 flags) :mesh)))

(defun %polyline-kind (flags)
  (cond ((logtest 8 flags) :3d) ((logtest 16 flags) :mesh) ((logtest 64 flags) :faces)))

(defun %integer-group (data code)
  (let ((value (%group data code 0))) (if (integerp value) value 0)))

(defun %face-record-p (data) (eql 128 (logand 192 (%integer-group data 70))))

(defun %without-groups (data &rest codes)
  (remove-if (lambda (pair) (member (car pair) codes)) data))

(defun %entmade-vertex (host head data)
  "The VERTEX DATA of the POLYLINE HEAD, or NIL: its flags must be those of the kind."
  (let* ((head-data (entity-handle-data head))
         (kind (%polyline-kind (%integer-group head-data 70))))
    (cond ((or (not (eq kind (%vertex-kind (%integer-group data 70))))
               (and kind (not (%bricscad-p)) (not (%data-has-code-p data 10))))
           (%abandon-polyline host head))
          ;; a face before a corner: BricsCAD does not take the corner
          ((and (eq kind :faces) (%bricscad-p) (not (%face-record-p data))
                (let ((last (first (%run-of-polyline host head))))
                  (and last (%face-record-p (entity-handle-data last)))))
           nil)
          (kind
           (let ((data (append (%without-groups data 40 41 42)
                               (unless (%data-has-code-p data 10) (list (list 10 0.0d0 0.0d0 0.0d0))))))
             (if (and (%bricscad-p) (%face-record-p data) (eql 0 (%group data 74)))
                 (%without-groups data 74)
                 data)))
          (t data))))

(defun %count-faces (host head)
  "Write in the POLYLINE HEAD of a polyface mesh the numbers of its corners and faces."
  (let* ((run (remove "SEQEND" (%run-of-polyline host head)
                      :key (lambda (entity) (%data-type-string (entity-handle-data entity)))
                      :test #'equalp))
         (faces (count-if #'%face-record-p run :key #'entity-handle-data))
         (corners (- (length run) faces)))
    ;; BricsCAD stops counting the corners at a face
    (setf (entity-handle-data head)
          (%put-group (%put-group (entity-handle-data head) 71 corners) 72 faces))))

(defun %polyline-marker-agrees-p (data)
  "Whether the class of the POLYLINE DATA, when it has one, is that of its flags."
  (let ((class (case (%polyline-kind (%integer-group data 70))
                 (:3d "AcDb3dPolyline") (:mesh "AcDbPolygonMesh") (:faces "AcDbPolyFaceMesh")
                 (t "AcDb2dPolyline"))))
    (loop for (code . value) in data
          never (and (eql code 100) (stringp value) (not (string-equal value "AcDbEntity"))
                     (not (string-equal value class))))))

(defun %with-polyline-run (host data)
  "DATA, one of the entities of ENTMAKE, or NIL when the run of a polyline has no place for it."
  (let ((type (%data-type-string data)) (head (%open-polyline host)))
    (flet ((is (name) (equalp type name)))
      (cond
        ((is "POLYLINE")
         (let ((agrees (%polyline-marker-agrees-p data)))
           (unless agrees
             (%report-entity-group type "the class of another kind than its group 70"
                                   "the kind of the group 70" "nil, nothing made"))
           (cond ((and (not agrees) (%bricscad-p)) nil)
                 ((%polyline-kind (%integer-group data 70)) (%without-groups data 39 40 41))
                 (t data))))
        ((is "VERTEX") (and head (%entmade-vertex host head data)))
        ((and (is "SEQEND") head)
         (cond ((and (not (%bricscad-p)) (null (%run-of-polyline host head)))
                (%abandon-polyline host head))
               (t (when (eq :faces (%polyline-kind (%integer-group (entity-handle-data head) 70)))
                    (%count-faces host head))
                  data)))
        ((is "SEQEND") (and (cador-open-complex-handle host) data))
        ;; an attribute is made only behind its INSERT (probe-entmakex-of-complex)
        ((is "ATTRIB")
         (let ((insert (and (cador-open-complex-handle host) (cador-find-entity-by-handle host (cador-open-complex-handle host)))))
           (and insert (eq :insert (entity-handle-kind insert)) data)))
        ((or (null head) (%object-data-p data)) data)
        ;; another entity: AutoCAD goes on waiting for the SEQEND, BricsCAD ends the run
        (t (when (%bricscad-p) (%abandon-polyline host head))
           nil)))))

;;; --- MESH -------------------------------------------------------------------------------------

(defun %take-codes (cells code &optional count)
  "(values VALUES REST): the first COUNT values of the groups CODE that begin CELLS."
  (loop while (and cells (eql code (car (first cells))) (or (null count) (plusp count)))
        collect (cdr (pop cells)) into values
        do (when count (decf count))
        finally (return (values values cells))))

(defun %faces-of-list (numbers corners)
  "The faces of the NUMBERS (N I1 ... IN)..., or :INVALID; CORNERS is NIL or how many there are."
  (loop while numbers
        for count = (pop numbers)
        for face = (loop repeat (if (integerp count) (max 0 count) 0)
                         while numbers collect (pop numbers))
        if (and corners (or (not (eql count (length face))) (< count 3)
                            (notevery (lambda (i) (and (integerp i) (< -1 i corners))) face)))
          return :invalid
        else collect face))

(defun %face-edges (faces)
  "The edges of the FACES, the smaller number first, each once."
  (let ((seen (make-hash-table :test #'equal)) (edges '()))
    (dolist (face faces (nreverse edges))
      (loop for (a . more) on face
            for b = (if more (first more) (first face))
            for edge = (list (min a b) (max a b))
            unless (or (= a b) (gethash edge seen))
              do (setf (gethash edge seen) t) (push edge edges)))))

(defun %entmade-mesh (data)
  "AutoCAD counts the edges again from the faces, and wants true counts; BricsCAD counts what is given."
  (multiple-value-bind (head own xdata) (%split-common-groups data)
    (let* ((bricscad (%bricscad-p)) (strict (not bricscad))
           (points (%group-points own 10))
           (counted (member 93 own :key #'car)) (edged (member 94 own :key #'car))
           (creased (member 95 own :key #'car)))
      (flet ((refuse () (return-from %entmade-mesh (%refused-entity :missing-group)))
             (pairs (numbers) (loop for (a b) on numbers by #'cddr when b collect (list a b))))
        (when (or (and points (not (%data-has-code-p own 92)))
                  (and strict (or (not (%data-has-code-p own 71)) (null counted)
                                  (not (eql (length points) (%group own 92))))))
          (refuse))
        (let* ((numbers (and counted (%take-codes (rest counted) 90 (cdr (first counted)))))
               (faces (%faces-of-list numbers (and strict (length points))))
               (given (and edged (pairs (%take-codes (rest edged) 90 (* 2 (cdr (first edged)))))))
               (creases (and creased (%take-codes (rest creased) 140 (cdr (first creased))))))
          (when (or (eq faces :invalid)
                    (and strict (not (eql (cdr (first counted)) (length numbers))))
                    (and strict edged creased (/= (cdr (first edged)) (cdr (first creased))))
                    (and edged (plusp (cdr (first edged))) (null creased)))
            (refuse))
          (let ((edges (if (or strict (null given)) (%face-edges faces) given)))
            (setf creases
                  (if (and bricscad given)
                      creases
                      (loop for edge in edges
                            for place = (position-if (lambda (pair) (or (equal pair edge)
                                                                        (equal (reverse pair) edge)))
                                                     given)
                            collect (or (and place (nth place creases)) 0.0d0))))
            (append head (list (cons 100 "AcDbSubDMesh") (cons 71 2) (%given-or own 72 0)
                               (%given-or own 91 (if strict 3 0)) (cons 92 (length points)))
                    (loop for point in points collect (cons 10 point))
                    (list (cons 93 (length numbers)))
                    (loop for number in numbers collect (cons 90 number))
                    (list (cons 94 (length edges)))
                    (loop for (a b) in edges collect (cons 90 a) collect (cons 90 b))
                    (list (cons 95 (length creases)))
                    (loop for crease in creases collect (cons 140 (%num crease)))
                    (list (cons 90 0))
                    xdata)))))))

;;; --- HELIX -----------------------------------------------------------------------------------

(defstruct (helix (:conc-name helix-))
  "ACROSS is the direction of its start from BASE, a unit vector; HEIGHT that of one turn."
  base axis across (radius 1.0d0) (top 1.0d0) (turns 1.0d0) (height 1.0d0) (left nil))

(defun %helix-angle (helix) (* 2 (%num pi) (helix-turns helix)))

(defun %helix-at (helix angle)
  "(values POINT DERIVATIVE) of the HELIX at ANGLE from its start."
  (let* ((axis (helix-axis helix)) (across (helix-across helix))
         (side (%v* (if (helix-left helix) -1 1) (%cross-product axis across)))
         (slope (/ (- (helix-top helix) (helix-radius helix)) (%helix-angle helix)))
         (radius (+ (helix-radius helix) (* slope angle)))
         (rise (/ (helix-height helix) (* 2 (%num pi))))
         (out (%v+ (%v* (cos angle) across) (%v* (sin angle) side)))
         (along (%v- (%v* (cos angle) side) (%v* (sin angle) across))))
    (values (%v+ (%v+ (helix-base helix) (%v* radius out)) (%v* (* rise angle) axis))
            (%v+ (%v+ (%v* slope out) (%v* radius along)) (%v* rise axis)))))

(defun %bricscad-helix-spline (helix)
  "(values KNOTS POINTS): the cubic through eight points each turn, with the tangents of its ends."
  (let* ((spans (max 1 (round (* 8 (helix-turns helix))))) (angle (%helix-angle helix))
         (fit (loop for i from 0 to spans
                    collect (values (%helix-at helix (/ (* i angle) spans))))))
    (multiple-value-bind (knots points)
        (%fit-spline fit :start-tangent (%vunit (nth-value 1 (%helix-at helix 0.0d0)))
                         :end-tangent (%vunit (nth-value 1 (%helix-at helix angle))))
      (values (coerce knots 'list) points))))

(defun %autocad-helix-spline (helix)
  "(values KNOTS POINTS): cubics that have the points and the derivatives of the helix, one for each step
of the angle. The first step was measured for 0.3 to 7 turns. The other ones, and the first, are longer
when the radius changes: that rule is not known, and the steps of a cylinder are used."
  (let* ((end (%helix-angle helix)) (turns (helix-turns helix))
         (angles (append (loop for angle = 0.0d0 then (+ angle (if (zerop angle)
                                                                   (+ 0.444795d0 (* 3.6565d-5 turns turns)
                                                                      (* 3d-9 (expt turns 4)))
                                                                   0.7515609d0))
                               while (< angle (- end 1d-9)) collect angle)
                         (list end))))
    (values (append (list 0.0d0 0.0d0)
                    (loop for angle in angles collect angle collect angle)
                    (list end end))
            (append (list (values (%helix-at helix 0.0d0)))
                    (loop for (a b) on angles while b
                          for third = (/ (- b a) 3)
                          append (multiple-value-bind (pa da) (%helix-at helix a)
                                   (multiple-value-bind (pb db) (%helix-at helix b)
                                     (list (%v+ pa (%v* third da)) (%v- pb (%v* third db))))))
                    (list (values (%helix-at helix end)))))))

(defun %plane-normal (points)
  "The unit normal of the plane of the POINTS, or NIL when they are in none, or in several."
  (let* ((origin (first points))
         (first (find-if (lambda (point) (< 1d-9 (%vlen (%v- point origin)))) points))
         (normal (and first
                      (loop for point in points
                            for cross = (%cross-product (%v- first origin) (%v- point origin))
                            when (< 1d-9 (%vlen cross)) return (%vunit cross)))))
    (and normal
         (every (lambda (point) (> 1d-9 (abs (%dot-product normal (%v- point origin))))) points)
         normal)))

(defun %spline-body (degree knots points &key (flags 0))
  "The groups of the class of a spline."
  (let ((normal (%plane-normal points)) (tolerance (if (%bricscad-p) 1d-7 1d-9)))
    (append (list (cons 100 "AcDbSpline"))
            (and normal (list (cons 210 normal)))
            (list (cons 70 (logior flags (if normal 8 0))) (cons 71 degree)
                  (cons 72 (length knots)) (cons 73 (length points)) (cons 74 0)
                  (cons 42 tolerance) (cons 43 (if (%bricscad-p) 1d-7 1d-10)))
            (loop for knot in knots collect (cons 40 (%num knot)))
            (loop for point in points collect (cons 10 point)))))

(defun %helix-spline (helix)
  "The groups of the spline of the HELIX."
  (multiple-value-bind (knots points)
      (if (%bricscad-p) (%bricscad-helix-spline helix) (%autocad-helix-spline helix))
    (%spline-body 3 knots points
                  :flags (cond ((< 1d-9 (%vlen (%v- (first points) (car (last points))))) 0)
                               ((%bricscad-p) 1)
                               (t 3)))))

(defun %perpendicular (axis)
  "The direction of the start of a helix about the unit vector AXIS: AutoCAD turns the X of the world
with its Z, BricsCAD takes the X of the plane."
  (destructuring-bind (x y z) axis
    (cond ((> 1d-9 (+ (abs x) (abs y))) (list 1.0d0 0.0d0 0.0d0))
          ((%bricscad-p)
           (%vunit (%cross-product (if (and (< (abs x) 1/64) (< (abs y) 1/64))
                                       '(0.0d0 1.0d0 0.0d0)
                                       '(0.0d0 0.0d0 1.0d0))
                                   axis)))
          (t (list (- 1 (/ (* x x) (+ 1 z))) (- (/ (* x y) (+ 1 z))) (- x))))))

(defun %helix-of-groups (own)
  "The helix of the groups of its class."
  (flet ((point (code default) (%3d (%group own code default)))
         (number (code) (%num (%group own code 1.0d0))))
    (let* ((base (point 10 '(0 0 0))) (axis (%vunit (point 12 '(0 0 1))))
           (out (%v- (point 11 '(0 0 0)) base)) (radius (%vlen out)))
      (make-helix :base base :axis axis :radius radius
                  :across (if (< 1d-9 radius) (%v* (/ radius) out) (%perpendicular axis))
                  :top (number 40) :turns (number 41) :height (number 42)
                  :left (eql 0 (%group own 290 1))))))

(defun %helix-body (own)
  "The groups of the class of a helix, from OWN."
  (cons (cons 100 "AcDbHelix")
        (append (if (%bricscad-p)
                    (list (%given-or own 90 27) (%given-or own 91 1))
                    (list (cons 90 33) (cons 91 205)))
                (loop for (code . default) in '((10 0.0d0 0.0d0 0.0d0) (11 0.0d0 0.0d0 0.0d0)
                                                (12 0.0d0 0.0d0 1.0d0) (40 . 1.0d0) (41 . 1.0d0)
                                                (42 . 1.0d0) (290 . 1) (280 . 0))
                      collect (%given-or own code default)))))

(defun %entmade-helix (data)
  "AutoCAD keeps the spline that is given, BricsCAD draws it from the groups of the helix."
  (let ((from (member-if (lambda (pair) (and (eql 100 (car pair)) (equalp "AcDbHelix" (cdr pair)))) data)))
    (multiple-value-bind (head spline) (%split-common-groups (ldiff data from))
      (multiple-value-bind (more own) (%split-common-groups from)
        (let* ((degree (%group spline 71 (if (%bricscad-p) 3 nil)))
               (knots (%take-codes (member 40 spline :key #'car) 40))
               (points (mapcar #'%3d (%take-codes (member 10 spline :key #'car) 10)))
               (sound (and degree points (= (length knots) (+ (length points) degree 1))))
               (body
                 (cond ((not (%bricscad-p))
                        (and sound
                             (%spline-body degree knots points
                                           :flags (logandc2 (%integer-group spline 70) 8))))
                       ;; the spline is read before it is drawn again
                       ((and (or sound (not (%marked-p data "AcDbSpline")))
                             (plusp (%num (%group own 41 1.0d0))))
                        (%helix-spline (%helix-of-groups own))))))
          (if body
              (append head (remove "AcDbEntity" (remove 0 more :key #'car) :key #'cdr :test #'equalp)
                      body (%helix-body own) (remove-if-not #'xdata-cell-p data))
              (%refused-entity :missing-group)))))))

;;; --- Solids, regions, surfaces ---------------------------------------------------------------

(defparameter *acis-types*
  '("3DSOLID" "REGION" "BODY" "SURFACE" "PLANESURFACE" "EXTRUDEDSURFACE" "LOFTEDSURFACE"
    "REVOLVEDSURFACE" "SWEPTSURFACE" "NURBSURFACE"))

(defun %entmade-solid (data)
  "A solid is what its ACIS data (1, 3) say; nothing is made without them. AutoCAD also wants the
history (350) of a 3DSOLID."
  (let ((bare (not (%data-has-code-p data 1)))
        (without-history (and (equalp "3DSOLID" (%data-type-string data))
                              (not (%data-has-code-p data 350)))))
    (when (and without-history (not bare))
      (%report-entity-group "3DSOLID" "without its group 350" "nil, nothing made" "accepted"))
    (if (or bare (and without-history (eq (%current-product) :autocad)))
        (%refused-entity :missing-group)
        (%with-plain-acis data))))

(defun %with-plain-acis (data)
  "DATA with its ACIS data deciphered, as they are kept."
  (let ((plain (clautolisp.drawing:acis-plain-p
                (clautolisp.drawing:acis-lines (loop for pair in data
                                                     when (member (car pair) '(1 3)) collect (cons (car pair) (%com-string (cdr pair))))))))
    (mapcar (lambda (pair)
              (if (member (car pair) '(1 3))
                  (cons (car pair) (if plain (%com-string (cdr pair)) (clautolisp.drawing:acis-turned-line (%com-string (cdr pair)))))
                  pair))
            data)))

(defun %with-solid-groups (data)
  "(values DATA KNOWN-P): the DATA of an entity of this file, or NIL when none is made."
  (let ((type (%data-type-string data)))
    (cond ((equalp type "MESH") (values (%entmade-mesh data) t))
          ((equalp type "HELIX") (values (%entmade-helix data) t))
          ((member type *acis-types* :test #'equalp) (values (%entmade-solid data) t)))))

;;; --- Commands --------------------------------------------------------------------------------

(defun %cmd-helix (host tokens)
  "HELIX: center, base radius or Diameter, top radius or Diameter, then the height, or Axis endpoint,
Turns, turn Height and tWist."
  (let* ((base (%command-token-point (first tokens)))
         (across nil) (axis (list 0.0d0 0.0d0 1.0d0))
         (turns (or (first (cador-helix-choices host)) 3.0d0))
         (left (second (cador-helix-choices host))))
    (unless base (return-from %cmd-helix tokens))
    (pop tokens)
    (labels ((radius (default)
               (let* ((diameter (when (%command-option-p (first tokens) "d" "diameter") (pop tokens) t))
                      (point (%command-token-point (first tokens)))
                      (number (cond (point (%vlen (%v- point base)))
                                    ((equal "" (first tokens)) default)
                                    (t (%command-token-number (first tokens))))))
                 (when (and point (null across) (plusp number))
                   (setf across (%vunit (%v- point base))))
                 (when number (pop tokens) (if diameter (/ number 2) number))))
             (draw (radius top height)
               (let ((across (or across (%perpendicular axis))))
                 (setf (cador-helix-choices host) (list turns left))
                 (when (minusp height)
                   (setf axis (%v* -1 axis) height (- height)))
                 (let ((own (list (cons 10 base) (cons 11 (%v+ base (%v* radius across))) (cons 12 axis)
                                  (cons 40 top) (cons 41 turns) (cons 42 (/ height turns))
                                  (cons 290 (if left 0 1)) (cons 280 1)))
                       (helix (make-helix :base base :axis axis :across across :radius radius :top top
                                          :turns turns :height (/ height turns) :left left)))
                   (%command-entity host
                                    (append (list (cons 0 "HELIX") (cons 100 "AcDbEntity")
                                                  (cons 8 (%current-layer-name host)))
                                            (%helix-spline helix) (%helix-body own)))))))
      (let* ((radius (radius 1.0d0)) (top (and radius (radius radius))))
        (when (and top (or (plusp radius) (plusp top)))
          (loop
            (let* ((token (first tokens)) (number (%command-token-number token))
                   (point (%command-token-point token))
                   (value (%command-token-number (second tokens))))
              (cond
                (number (pop tokens) (draw radius top number) (return))
                (point (pop tokens) (draw radius top (%vlen (%v- point base))) (return))
                ((and (%command-option-p token "a" "axis") (%command-token-point (second tokens)))
                 (let ((along (%v- (%command-token-point (second tokens)) base)))
                   (setf tokens (cddr tokens))
                   (when (plusp (%vlen along))
                     (setf axis (%vunit along) across nil)
                     (draw radius top (%vlen along)))
                   (return)))
                ((and value (plusp value) (%command-option-p token "t" "turns"))
                 (setf turns value tokens (cddr tokens)))
                ((and value (%command-option-p token "h" "height"))
                 (setf tokens (cddr tokens))
                 (draw radius top (* value turns))
                 (return))
                ((and (%command-option-p token "w" "twist") (not (%note-input-end (second tokens))))
                 (setf left (%command-option-p (second tokens) "cw") tokens (cddr tokens)))
                (t (return))))))))
    tokens))

(defun %cmd-3dmesh (host tokens)
  "3DMESH: M and N, then the M times N corners."
  (let* ((counts (mapcar #'%command-token-number (list (first tokens) (second tokens))))
         (m (and (first counts) (round (first counts)))) (n (and (second counts) (round (second counts)))))
    (unless (and m n (<= 2 m 256) (<= 2 n 256))
      (return-from %cmd-3dmesh tokens))
    (multiple-value-bind (points)
        (loop for token in (cddr tokens) repeat (* m n)
              for point = (%command-token-point token)
              while point collect point)
      (when (= (length points) (* m n))
        (let ((layer (%current-layer-name host)))
          (%command-entity host (list (cons 0 "POLYLINE") (cons 8 layer) (cons 66 1)
                                      (cons 10 (list 0.0d0 0.0d0 0.0d0)) (cons 70 16) (cons 71 m) (cons 72 n)))
          (dolist (point points)
            (%command-entity host (list (cons 0 "VERTEX") (cons 8 layer) (cons 10 point) (cons 70 64))))
          (%command-entity host (list (cons 0 "SEQEND") (cons 8 layer)))))
      (nthcdr (+ 2 (length points)) tokens))))

(define-cador-command "HELIX" '%cmd-helix)
(define-cador-command "3DMESH" '%cmd-3dmesh)
