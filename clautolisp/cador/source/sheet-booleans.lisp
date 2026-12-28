;;;; sheet-booleans.lisp -- surfaces of faces that are no solid: cut by planes, solids and each other, solids cut by them, and what
;;;; becomes of them when they get thick.
;;;;
;;;; Measured on AutoCAD 2022, BricsCAD V25 and V27: probes/sunset/probe-surfaces-cut.lsp. As with solids each face is cut into
;;;; pieces along its edges and the curves where it meets the others; here a piece stays by a test at its two sides, both on the face.

(in-package #:clautolisp.cador)

(defun %sheet-edges (face)
  (loop for loop in (sface-loops face) unless (%point-loop-p loop) append loop))

(defun %size-of-faces (faces)
  "A value for *SOLID-SIZE*."
  (let* ((box (%box-of-points (mapcan #'%sface-box-points (copy-list faces)))) (middle (%v* 1/2 (%v+ (first box) (second box)))))
    (max 1d-6 (%vlen (%v- (second box) middle)))))

(defmacro %with-sheets ((&rest variables) &body body)
  "BODY for faces that meet; VARIABLES hold lists of faces."
  `(let* ((*solid-size* (%size-of-faces (append ,@variables))) (*follow-meetings* t)
          ,@(loop for variable in variables collect `(,variable (%with-exact-curves ,variable))))
     ,@body))

(defun %curves-on-face (face others)
  "The curves where the surface of FACE meets OTHERS, whole ones; of one with the same surface, its edges."
  (loop for other in others
        append (cond ((%same-surface-p face other) (copy-list (%sheet-edges other)))
                     ((%apart-p face other) '())
                     (t (handler-case (%surfaces-meet face other)
                          (unknown-meeting ()
                            (if (if (eq :plane (sface-kind face)) (%really-apart-p other face) (%really-apart-p face other)) '() (error 'unknown-meeting))))))))

(defun %cut-pieces (curves)
  "CURVES cut where they cross."
  (let* ((curves (%distinct-pieces curves)) (*corners* (when (some #'redge-curve curves) (%corners-of curves))))
    (%distinct-pieces (loop for curve in curves
                            append (%redge-pieces curve (%where-crossed curve (remove curve curves :test #'eq)))))))

(defun %on-sheet-p (face point)
  "Whether POINT is on FACE or on its edge."
  (and (< (abs (%surface-distance face point)) (* 1d-6 (max 1 *solid-size*)))
       (multiple-value-bind (inside distance) (%in-face-p face point) (or inside (and distance (< distance (* 1d-6 *solid-size*)))))))

(defun %cut-face (face curves inside &optional both)
  "The faces that are left of FACE when it is cut along CURVES and INSIDE, a function of a point on it and the normal there, tells what
stays. Where BOTH says so of a piece that has what stays at its two sides, the face is cut in two there."
  (let ((here (remove-if-not (lambda (piece) (loop for part in '(0.0d0 0.29d0 0.5d0 0.83d0) always (< (abs (%surface-distance face (%redge-at piece part))) 1d-6)))
                             (%cut-pieces (append (%sheet-edges face) curves))))
        (kept '()))
    (labels ((stays (point) (and (%in-face-p face point) (funcall inside point (%surface-normal face point)) t))
             (side (piece sign)
               (let* ((place (%redge-at piece 0.47d0)) (left (%vunit (%cross-product (%surface-normal face place) (%redge-way piece 0.47d0))))
                      (free (loop for other in here unless (eq other piece) minimize (nth-value 1 (%nearest-part other place))))
                      (step (min (* 1d-2 *solid-size*) (/ (%redge-length piece) 20) (if (plusp free) (/ free 3) 1d99))))
                 ;; beyond the end of the surface it is the edge again that is nearest: there is nothing on that side
                 (let ((beside (%on-surface face (%v+ place (%v* (* sign step) left)))))
                   (and (< (* 1/5 step) (nth-value 1 (%nearest-part piece beside))) (stays beside))))))
      (dolist (piece here)
        (let ((left (side piece 1)) (right (side piece -1)))
          (cond ((and left right) (when (and both (funcall both piece)) (push piece kept) (push (%reversed-redge piece) kept)))
                (left (push piece kept))
                (right (push (%reversed-redge piece) kept)))))
      (cond (kept
             (let ((loops (%chained-on-surface (nreverse kept) (lambda (place) (%surface-normal face place)))))
               (unless loops (error 'unknown-meeting))
               (%faces-on-surface (let ((new (copy-solid-face face))) (setf (sface-loops new) '()) new) loops)))
            ;; a whole ball or ring that nothing cuts
            ((and (null (%sheet-edges face)) (eq :round (sface-kind face)))
             (when (stays (values (%face-point face 0.3d0 0.2d0))) (list face)))))))

(defun %joined-in-sheet (faces)
  "FACES with two edges that go on with each other made one where no third edge ends."
  (let ((corners '()) (seen '()))
    (flet ((corner (point) (or (find-if (lambda (corner) (< (%vlen (%v- (first corner) point)) (* 100 +region-gap+))) corners)
                               (first (push (list point 0) corners)))))
      (dolist (face faces)
        (dolist (edge (%sheet-edges face))
          (unless (member edge seen :test #'%same-redge-p)
            (push edge seen) (incf (second (corner (redge-from edge)))) (incf (second (corner (redge-to edge)))))))
      (flet ((through-p (point) (= 2 (second (corner point)))))
        (dolist (face faces faces)
          (setf (sface-loops face)
                (loop for loop in (sface-loops face)
                      collect (if (%point-loop-p loop)
                                  loop
                                  (let ((edges '()))
                                    (dolist (edge loop)
                                      (let ((joined (and edges (through-p (redge-from edge)) (%joined-redges (first edges) edge))))
                                        (if joined (setf (first edges) joined) (push edge edges))))
                                    (setf edges (nreverse edges))
                                    (loop while (rest edges)
                                          do (let ((joined (and (through-p (redge-from (first edges))) (%joined-redges (first (last edges)) (first edges)))))
                                               (if joined (setf edges (cons joined (butlast (rest edges)))) (return))))
                                    edges)))))))))

(defun %sheet-in-solid (sheet solid in)
  "What the surface of the faces SHEET has in the solid of the faces SOLID, or outside of it when IN is false."
  (%with-sheets (sheet solid)
    (%joined-in-sheet
     (loop for face in sheet
           append (%cut-face face (%curves-on-face face solid)
                             (lambda (point up)
                               ;; on a side of the solid what is beside it counts
                               (let* ((rise (* 1d-6 *solid-size*)) (there (or (%in-solid-p solid (%v+ point (%v* rise up))) (%in-solid-p solid (%v- point (%v* rise up))))))
                                 (if in there (not there)))))))))

(defun %sheet-beside-plane (sheet origin normal)
  "What the surface of the faces SHEET has on the side of NORMAL of the plane through ORIGIN."
  (%with-sheets (sheet)
    (let* ((middle (let ((box (%box-of-points (mapcan #'%sface-box-points (copy-list sheet))))) (%v* 1/2 (%v+ (first box) (second box)))))
           ;; near the surface, as the lines that are drawn on it reach no farther than it is large
           (foot (%v- middle (%v* (%dot-product normal (%v- middle origin)) normal)))
           (x (%v* (* 2 *solid-size*) (%plane-u normal))) (y (%cross-product normal x))
           (plane (%plane-face foot normal (list (%polygon-loop (list (%v+ foot (%v- (%v* -1 x) y)) (%v+ foot (%v- x y)) (%v+ foot (%v+ x y)) (%v+ foot (%v- y x))))))))
      (%joined-in-sheet
       (loop for face in sheet
             append (if (%same-surface-p face plane)
                        '()
                        (%cut-face face (%surfaces-meet face plane)
                                   (lambda (point up) (declare (ignore up)) (plusp (%dot-product normal (%v- point origin)))))))))))

(defun %sheets-joined (sheets)
  "The faces of SHEETS, lists of faces, in one surface: each is cut where it meets the others."
  (%joined-in-sheet
   (loop for sheet in sheets
         append (let ((others (loop for other in sheets unless (eq other sheet) append other)) (sheet sheet))
                  (%with-sheets (sheet others)
                    (loop for face in sheet
                          append (%cut-face face (append (%sheets-crossing (list face) others)
                                                         (loop for other in others when (%same-surface-p face other) append (copy-list (%sheet-edges other))))
                                            (constantly t)
                                            (lambda (piece) (some (lambda (other) (loop for part in '(0.21d0 0.5d0 0.77d0) always (%on-sheet-p other (%redge-at piece part)))) others)))))))))

(defun %sheets-crossing (one other)
  "The curves, edges, that the surfaces of the faces ONE and OTHER have in common."
  (%with-sheets (one other)
    (let ((curves '()))
      (dolist (a one)
        (dolist (b other)
          (unless (or (%same-surface-p a b) (%apart-p a b))
            (let ((whole (%curves-on-face a (list b))))
              (dolist (curve whole)
                (dolist (piece (%redge-pieces curve (loop for edge in (append (%sheet-edges a) (%sheet-edges b)) append (%redges-cross curve edge))))
                  (when (loop for part in '(0.21d0 0.5d0 0.77d0) always (let ((point (%redge-at piece part))) (and (%on-sheet-p a point) (%on-sheet-p b point))))
                    (push piece curves))))))))
      ;; those that go on with each other are one
      (setf curves (%distinct-pieces curves))
      (loop
        (let ((done t))
          (loop named pairs
                for a in curves
                do (dolist (b curves)
                     (unless (eq a b)
                       (let ((joined (or (and (< (%vlen (%v- (redge-to a) (redge-from b))) (* 10 +region-gap+)) (%joined-redges a b))
                                         (and (< (%vlen (%v- (redge-to a) (redge-to b))) (* 10 +region-gap+)) (%joined-redges a (%reversed-redge b))))))
                         (when joined (setf curves (substitute joined a (remove b curves :test #'eq) :test #'eq) done nil) (return-from pairs))))))
          (when done (return curves)))))))

(defun %hanging-together (faces wall-edge)
  "FACES in groups that hang together at other edges than those for which WALL-EDGE gives something."
  (let ((groups '()))
    (dolist (face faces groups)
      (let* ((own (remove-if wall-edge (%sheet-edges face)))
             (next (remove-if-not (lambda (group)
                                    (some (lambda (other) (some (lambda (edge) (unless (funcall wall-edge edge) (member edge own :test #'%same-redge-p))) (%sheet-edges other))) group))
                                  groups)))
        (setf groups (cons (cons face (reduce #'append next)) (set-difference groups next :test #'eq)))))))

(defun %cut-along (faces edges)
  "FACES cut in two along those of EDGES that lie on them."
  (loop for face in faces
        append (%cut-face face (loop for edge in edges when (< (abs (%surface-distance face (%redge-at edge 1/2))) 1d-6) collect edge) (constantly t)
                          (lambda (piece) (find-if (lambda (edge) (%place-on-redge edge (%redge-at piece 1/2))) edges)))))

(defun %sheet-by-sheet (sheet other)
  "(values BEHIND BEFORE): the faces of the two parts into which the surface of the faces OTHER cuts SHEET, the first at its back; NIL when it
does not cut it through."
  (let ((edges (%sheets-crossing sheet other)))
    (when edges
      (%with-sheets (sheet other)
        (let ((behind '()) (before '()) (cut (%cut-along sheet edges)))
          (flet ((wall-edge (edge) (find-if (lambda (own) (%place-on-redge own (%redge-at edge 1/2))) edges)))
            (dolist (group (%hanging-together cut #'wall-edge))
              (let ((above 0) (below 0))
                (dolist (face group)
                  (dolist (edge (%sheet-edges face))
                    (when (wall-edge edge)
                      (let* ((place (%redge-at edge 1/2)) (left (%vunit (%cross-product (%surface-normal face place) (%redge-way edge 1/2))))
                             (point (%on-surface face (%v+ place (%v* (* 1d-3 (min *solid-size* (%redge-length edge))) left))))
                             (wall (find-if (lambda (face) (%on-sheet-p face place)) other)))
                        (when wall (if (plusp (%surface-side wall point)) (incf above) (incf below)))))))
                (cond ((and (plusp above) (plusp below)) (return-from %sheet-by-sheet nil))
                      ((plusp above) (setf before (append group before)))
                      ;; what the wall does not reach stays where it was
                      (t (setf behind (append group behind))))))
            (flet ((sorted (part) (%joined-in-sheet (mapcar #'copy-solid-face (remove-if-not (lambda (face) (member face part :test #'eq)) cut)))))
              (when (and behind before) (values (sorted behind) (sorted before))))))))))

(defun %surface-side (face point)
  "More than 0 when POINT is before the surface of FACE."
  (let ((far (%surface-distance face point)))
    (* (%face-outward face) far)))

(defun %solid-by-sheet (solid sheet)
  "(values BEHIND BEFORE): the faces of the two solids into which the surface of the faces SHEET cuts the one of SOLID, the first at the back
of SHEET; NIL when it does not cut it through."
  (let ((wall (%sheet-in-solid sheet solid t)))
    (when wall
      (%with-sheets (solid wall)
        (let* ((edges (loop for face in wall append (%sheet-edges face))) (cut (%cut-along solid edges)) (behind '()) (before '()) (free '()))
          (flet ((wall-edge (edge) (find-if (lambda (own) (%place-on-redge own (%redge-at edge 1/2))) edges)))
            ;; the parts of the skin of the solid that hang together otherwise than at the wall
            (dolist (group (%hanging-together cut #'wall-edge))
              (let ((with 0) (against 0))
                (dolist (face group)
                  (dolist (edge (%sheet-edges face))
                    (let ((own (wall-edge edge)))
                      (when own
                        (if (plusp (%dot-product (%redge-way edge 1/2) (%redge-way own (%nearest-part own (%redge-at edge 1/2))))) (incf with) (incf against))))))
                (cond ((and (plusp with) (plusp against)) (return-from %solid-by-sheet nil))
                      ((plusp against) (setf behind (append group behind)))
                      ((plusp with) (setf before (append group before)))
                      (t (push group free)))))
            (flet ((closed (part wall)
                     (let ((faces (append (remove-if-not (lambda (face) (member face part :test #'eq)) cut) wall)))
                       (and part (%closed-faces-p faces) faces))))
              (let ((back (closed behind wall)) (front (closed before (mapcar #'%face-from-behind wall))))
                (when (and back front)
                  ;; hollows that the wall does not reach
                  (dolist (group free)
                    (let ((point (%redge-at (first (%sheet-edges (first group))) 0.37d0)))
                      (if (%in-solid-p back point) (setf back (append back group)) (setf front (append front group)))))
                  (values (%joined-everywhere (mapcar #'copy-solid-face back)) (%joined-everywhere (mapcar #'copy-solid-face front))))))))))))

;;; --- THICKEN ------------------------------------------------------------------------------------------------------------

(defun %merged-sheet (faces)
  "FACES where those that have a surface and an edge in common are one."
  (let ((groups '()))
    (dolist (face faces)
      (let ((next (remove-if-not (lambda (group)
                                   (some (lambda (other)
                                           (and (%same-surface-p face other)
                                                (some (lambda (edge) (member edge (%sheet-edges other) :test #'%same-redge-p)) (%sheet-edges face))))
                                         group))
                                 groups)))
        (setf groups (append (set-difference groups next :test #'eq) (list (append (reduce #'append next) (list face)))))))
    (loop for group in groups
          append (if (null (rest group))
                     group
                     (let* ((all (loop for face in group append (%sheet-edges face))) (first (first group))
                            (edges (remove-if (lambda (edge) (< 1 (count edge all :test #'%same-redge-p))) all))
                            (loops (and edges (%chained-on-surface edges (lambda (place) (%surface-normal first place))))))
                       (if (null loops)
                           group
                           (let ((new (copy-solid-face first))) (setf (sface-loops new) '()) (%faces-on-surface new loops))))))))

(defun %profile-farther (face by)
  "The profile of the surface that is BY farther to the front of FACE, one with the shape of a spline; NIL when there is none like that."
  (let ((axis (sface-axis face)) (curve (sface-profile face)))
    (when (member (sface-kind face) '(:ruled :lofted)) (return-from %profile-farther nil))
    (if (eq :swept (sface-kind face))
        (and (every (lambda (point) (< (abs (%dot-product axis (%v- point (svref (scurve-points curve) 0)))) 1d-7)) (scurve-points curve))
             (%scurve-offset curve (- (* (sface-front face) by)) axis))
        (let* ((at (find-if (lambda (at) (< 1d-6 (%vlen (%cross-product axis (%v- (%scurve-values curve at) (sface-centre face))))))
                            (list (/ (%scurve-total curve) 2) (/ (%scurve-total curve) 3) (/ (%scurve-total curve) 5))))
               (point (and at (%scurve-values curve at))))
          (when point
            (let* ((up (%vunit (%cross-product axis (%v- point (sface-centre face)))))
                   (ends (loop for end in (list 0.0d0 (%scurve-total curve))
                               when (< (%vlen (%cross-product axis (%v- (%scurve-values curve end) (sface-centre face)))) 1d-7) collect end))
                   ;; UP is the way of the turn there: outside is FRONT times UP x WAY, the left
                   (new (%scurve-offset curve (* (sface-front face) by) up)))
              ;; it must not cross the axis, nor leave it where it ended there
              (and new
                   (loop for at in ends always (< (%vlen (%cross-product axis (%v- (%scurve-values new (if (zerop at) at (%scurve-total new))) (sface-centre face)))) 1d-6))
                   (loop for point across (scurve-points new)
                         always (< -1d-6 (%dot-product up (%cross-product axis (%v- point (sface-centre face))))))
                   new)))))))

(defun %face-farther (face by)
  "The surface of FACE, BY farther to its front, without loops; NIL when there is none."
  (let ((new (copy-solid-face face)))
    (setf (sface-loops new) '())
    (ecase (sface-kind face)
      (:plane (setf (sface-centre new) (%v+ (sface-centre face) (%v* by (sface-axis face)))) new)
      (:cone (let* ((radius (%vlen (sface-major face))) (wider (+ radius (/ by (sface-cosine face)))))
               (when (and (%circular-p face) (< 1d-9 wider)) (setf (sface-major new) (%v* (/ wider radius) (sface-major face))) new)))
      (:round (let ((radius (+ (sface-radius face) by)))
                (when (and (plusp (* radius (sface-radius face))) (< 1d-9 (abs radius))) (setf (sface-radius new) radius) new)))
      ((:ruled :lofted) (%bent-face-farther face by))
      ((:swept :turned) (let ((profile (%profile-farther face by))) (when profile (setf (sface-profile new) profile) new))))))

(defun %edge-farther (edge face by)
  "EDGE of FACE, BY farther to its front, or NIL."
  (flet ((moved (point) (%v+ point (%v* by (%surface-normal face point)))))
    (cond ((redge-curve edge)
           ;; one in a plane that the surface stands on
           (let* ((points (coerce (scurve-points (redge-curve edge)) 'list)) (up (%plane-normal-of-points points)))
             (when (and up (every (lambda (point) (< (abs (%dot-product up (%surface-normal face point))) 1d-7)) points))
               (let ((new (%scurve-offset (redge-curve edge) (* by (signum (%dot-product (%surface-normal face (first points)) (%cross-product up (%redge-way edge 0))))) up)))
                 (and new (%curve-redge new))))))
          ((redge-centre edge)
           (when (< (abs (- 1 (redge-ratio edge))) 1d-9)
             ;; with points of the edge itself: the rest of its circle need not be on the face
             (let* ((centre (redge-centre edge)) (axis (redge-axis edge)) (major (redge-major edge)) (radius (%vlen major)) (heights '()) (scales '()))
               (dolist (part '(0 1/3 2/3 1))
                 (let* ((point (%redge-at edge part)) (out (%v- (moved point) centre)) (height (%dot-product out axis))
                        (flat (%v- out (%v* height axis))) (scale (/ (%dot-product flat (%v- point centre)) (* radius radius))))
                   (unless (< (%vlen (%v- flat (%v* scale (%v- point centre)))) 1d-7) (return-from %edge-farther nil))
                   (push height heights)
                   (push scale scales)))
               (when (and (< (- (reduce #'max heights) (reduce #'min heights)) 1d-7) (< (- (reduce #'max scales) (reduce #'min scales)) 1d-7)
                          (< 1d-9 (* radius (first scales))))
                 (%conic-redge (%v+ centre (%v* (first heights) axis)) (%v* (first scales) major) 1.0d0 axis (redge-start edge) (redge-sweep edge))))))
          (t (let ((from (moved (redge-from edge))) (to (moved (redge-to edge))) (middle (moved (%redge-at edge 1/2))))
               (when (and (< 1d-9 (%vlen (%v- to from))) (< (%vlen (%v- middle (%v* 1/2 (%v+ from to)))) 1d-7)) (%line-redge from to)))))))

(defun %side-of-thick (edge other face by &optional curves)
  "The side between EDGE of FACE and OTHER, the same one BY farther, or NIL; CURVES are two in step along them, of a bent face."
  (flet ((out (part) (%vunit (%cross-product (%redge-way edge part) (%surface-normal face (%redge-at edge part))))))
    (let* ((low (if (plusp by) edge other)) (high (if (plusp by) other edge)) (away (out 1/2))
           (loops (if (%whole-redge-p edge)
                      (list (list low) (list (%reversed-redge high)))
                      (list (list low (%line-redge (redge-to low) (redge-to high)) (%reversed-redge high) (%line-redge (redge-from high) (redge-from low)))))))
      (cond ((loop for part in '(0.0d0 0.13d0 0.31d0 0.77d0 1.0d0) always (< (%vlen (%v- (out part) away)) 1d-7))
             (%plane-face (redge-from edge) away loops))
            (curves (%bent-side-of-thick (if (plusp by) curves (reverse curves)) away loops))
            ((redge-centre edge)
             (let* ((axis (redge-axis edge)) (height (%dot-product axis (%v- (redge-centre other) (redge-centre edge))))
                    (radius (%vlen (redge-major edge))) (wider (- (%vlen (redge-major other)) radius)))
               (when (< 1d-9 (abs height))
                 (let* ((slant (sqrt (+ (* height height) (* wider wider)))) (cosine (/ (abs height) slant)) (sine (* cosine (/ wider height)))
                        (outward (%vunit (%v- (%redge-at edge 1/2) (redge-centre edge))))
                        (sign (if (plusp (%dot-product away (%v- (%v* cosine outward) (%v* sine axis)))) 1 -1)))
                   (make-solid-face :kind :cone :centre (redge-centre edge) :axis axis :major (redge-major edge)
                                    :sine (* sign sine) :cosine (* sign cosine) :loops loops)))))))))

(defun %sheet-made-thick (faces by)
  "The faces of the solid that the surface of FACES is when it is BY thick, to its front, or to its back when BY is negative, and those
of them that are the surface at that distance; NIL when flat or round faces meet at an angle or a side would be no plane, cylinder or cone."
  (let* ((faces (%merged-sheet faces)) (all (loop for face in faces append (%sheet-edges face))) (there '()) (sides '()))
    (when (rest faces)
      (let ((corners (%corners-of-bent-sheet faces))) (when corners (return-from %sheet-made-thick (%sheet-with-corners-made-thick faces by corners)))))
    (dolist (face faces)
      (let* ((bent (member (sface-kind face) '(:ruled :lofted)))
             (new (or (%face-farther face by) (return-from %sheet-made-thick nil))))
        (setf (sface-loops new)
              (loop for loop in (sface-loops face)
                    collect (loop for edge in loop
                                  collect (multiple-value-bind (other curves)
                                              (cond ((%point-loop-p loop) (return-from %sheet-made-thick nil))
                                                    (bent (%bent-edge-farther edge face new))
                                                    (t (%edge-farther edge face by)))
                                            (unless other (return-from %sheet-made-thick nil))
                                            (when (= 1 (count edge all :test #'%same-redge-p))
                                              (push (or (%side-of-thick edge other face by curves) (return-from %sheet-made-thick nil)) sides))
                                            other))))
        (push new there)))
    (setf there (nreverse there))
    (let ((solid (append (if (plusp by) there faces) (mapcar #'%face-from-behind (if (plusp by) faces there)) (nreverse sides))))
      (when (%closed-faces-p solid) (values solid there)))))
