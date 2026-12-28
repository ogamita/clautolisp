;;;; command-project-geometry.lisp -- PROJECTGEOMETRY, and CONVTOMESH of BricsCAD.
;;;; Measured in AutoCAD 2022, BricsCAD V25 and V27: probes/sunset/probe-project-geometry.lsp and probe-more-commands-32.lsp.

(in-package #:clautolisp.cador)

;;; --- a curve seen along a way ---------------------------------------------------------------------------------------

(defun %behind-p (edge way point)
  "Whether the line through POINT along WAY goes through EDGE. A curtain of any other curve ends where that does."
  (when (redge-curve edge) (return-from %behind-p t))
  (if (redge-centre edge)
      (let ((rise (%dot-product way (redge-axis edge))))
        (%place-on-redge edge (%v+ point (%v* (/ (%dot-product (%v- (redge-centre edge) point) (redge-axis edge)) rise) way))))
      ;; the distance of POINT along EDGE, seen along WAY
      (flet ((flat (v) (%v- v (%v* (%dot-product v way) way))))
        (let* ((run (flat (%v- (redge-to edge) (redge-from edge)))) (out (flat (%v- point (redge-from edge))))
               (part (max 0 (min 1 (/ (%dot-product out run) (%dot-product run run))))))
          (< (%vlen (%v- out (%v* part run))) (* 10 +region-gap+))))))

(defun %curtain-of (edge way face)
  "The surface that EDGE makes when it moves along WAY, a unit vector, as far as FACE reaches; NIL when it makes none."
  (flet ((moved (edge rise) (let ((out (%v* rise way))) (%mapped-redge edge (lambda (p) (%v+ p out)) #'identity)))
         (reach (points) (loop for point in points for at = (%dot-product point way) minimize at into low maximize at into high finally (return (list low high)))))
    (let* ((section (cond ((null (redge-centre edge)) edge)
                          ((< (abs (%dot-product way (redge-axis edge))) 1d-9) (return-from %curtain-of nil))
                          (t (%redge-onto edge way (redge-centre edge) way))))
           (box (%face-box face)) (room (* 5d-2 *solid-size*))
           (far (reach (loop for x in (first box) append (loop for y in (second box) append (loop for z in (third box) collect (list x y z))))))
           (own (reach (%redge-box-points section)))
           (low (moved section (- (first far) (second own) room))) (high (moved section (+ (- (second far) (first own)) room)))
           (loops (if (%whole-redge-p edge)
                      (list (list low) (list (%reversed-redge high)))
                      (list (list low (%line-redge (redge-to low) (redge-to high)) (%reversed-redge high)
                                  (%line-redge (redge-from high) (redge-from low)))))))
      (cond ((redge-curve edge)
             (make-solid-face :kind :swept :centre (redge-from edge) :axis way :major (%plane-u way) :profile
                              (redge-curve edge) :front 1 :loops loops))
            ((redge-centre edge)
             (make-solid-face :kind :cone :centre (redge-centre section) :axis (redge-axis section) :major (redge-major section)
                              :ratio (redge-ratio section) :sine 0.0d0 :cosine 1.0d0 :loops loops))
            (t (let ((across (%cross-product (%v- (redge-to edge) (redge-from edge)) way)))
                 (unless (< (%vlen across) 1d-9) (%plane-face (redge-from edge) (%vunit across) loops))))))))

(defun %seen-from-the-side (edge way)
  "EDGE, or for a curve in a plane that has WAY the line that it is along that."
  (let ((across (and (redge-curve edge)
                     (loop for part from 1 to 8
                           for out = (%v- (%redge-at edge (/ part 8)) (redge-from edge)) for side = (%cross-product way out)
                           when (< (* 1d-6 *solid-size*) (%vlen side)) return (%vunit (%cross-product side way))))))
    (if (and across
             (let ((normal (%cross-product across way)))
               (loop for part from 1 to 32 always (< (abs (%dot-product normal (%v- (%redge-at edge (/ part 32))
                                                                                    (redge-from edge)))) 1d-7))))
        (let* ((axes (list across way (%cross-product across way)))
               (seen (%mapped-redge edge (lambda (p) (%world->plane axes p)) (lambda (v) (%world->plane axes v))))
               (places (mapcar #'first (%redge-box-points seen))))
          (flet ((at (x) (%v+ (redge-from edge) (%v* (- x (first (redge-from seen))) across))))
            (%line-redge (at (reduce #'min places)) (at (reduce #'max places)))))
        edge)))

(defun %as-a-spline (piece)
  "PIECE, a line, as a curve with the same ends."
  (let ((way (%v- (redge-to piece) (redge-from piece))))
    (%curve-redge (%scurve-of-nodes (list (list 0.0d0 (redge-from piece) (%vunit way))
                                          (list (%vlen way) (redge-to piece) (%vunit way)))))))

(defun %on-face-p (face point)
  "Whether POINT of the surface of FACE is in FACE or on its border."
  (multiple-value-bind (inside distance) (%in-face-p face point) (or inside (and distance (< distance 1d-6)))))

(defun %seam-crossings (curve face)
  "The points where the edge CURVE goes through the seam of FACE, one with a closed profile that is moved."
  (when (and (member (sface-kind face) '(:swept :ruled :lofted)) (%ring-profile-p face))
    (labels ((side (part) (let ((u (mod (values (%face-place face (%redge-at curve part))) +turn+))) (if (< u (/ +turn+ 2)) u (- u +turn+))))
             (near-p (side) (< (abs side) (/ +turn+ 4)))
             (place (low high first)
               (loop repeat 50 for middle = (/ (+ low high) 2) do (if (plusp (* first (side middle))) (setf low middle) (setf high middle)))
               (values (%redge-at curve low))))
      (loop with count = 64 with last = (side 0.0d0)
            for i from 1 to count for at = (/ i 1.0d0 count) for here = (side at)
            when (and (near-p last) (near-p here) (<= (* last here) 0))
              collect (cond ((zerop here) (values (%redge-at curve at)))
                            ((zerop last) (values (%redge-at curve (/ (1- i) 1.0d0 count))))
                            (t (place (/ (1- i) 1.0d0 count) at last)))
            do (setf last here)))))

(defun %poles-on (curve face)
  "The poles of FACE, a ball, that are on the edge CURVE, for AutoCAD: a curve is cut there."
  (when (and (eq :round (sface-kind face)) (zerop (sface-ring face)))
    (let ((poles (loop for sign in '(1 -1)
                       for pole = (%v+ (sface-centre face) (%v* (* sign (abs (sface-radius face))) (sface-axis face)))
                       when (%place-on-redge curve pole) collect pole)))
      (when poles
        (%report-edit-option "PROJECTGEOMETRY through the pole of a ball" "the curve is cut there" "it goes on")
        (unless (%command-bricscad-p) poles)))))

(defun %edge-onto-face (edge way face)
  "The pieces of curves that EDGE, moved along WAY, draws on FACE."
  (let ((curtain (%curtain-of edge way face))
        (border (loop for loop in (sface-loops face) unless (%point-loop-p loop) append loop)))
    (when curtain
      (let* ((flat (eq :plane (sface-kind face))) (rise (if flat (%dot-product way (sface-axis face)) 0.0d0))
             (ends (unless (%whole-redge-p edge)
                     (list (%long-line (%near-size (redge-from edge) way (sface-centre face)) way)
                           (%long-line (%near-size (redge-to edge) way (sface-centre face)) way))))
             (curves (cond ((and flat (< 1d-9 (abs rise))) (list (%redge-onto edge way (sface-centre face) (sface-axis face))))
                           ;; the face is in the curtain: the ends of that are drawn on it
                           ((%same-surface-p curtain face) (when (and ends (%lies-on-p edge face)) ends))
                           (t (%surfaces-meet curtain face)))))
        (loop for curve in curves
              append (mapcar
                      ;; what a spline draws is a spline, a straight one too
                      (lambda (piece)
                        (if (and (redge-curve edge) (null (redge-curve piece)) (null (redge-centre piece)))
                            (%as-a-spline piece) piece))
                      (remove-if-not (lambda (piece)
                                      (let ((middle (%redge-at piece 1/2)))
                                        (and (%on-face-p face middle) (%behind-p edge way middle))))
                                    (%redge-pieces curve (append (%seam-crossings curve face) (%poles-on curve face) (loop for other in (append border ends) append (%redges-cross curve other)))))))))))

(defun %inwards (edge face)
  "EDGE, for a circle or an ellipse with its axis to the inside of the solid of FACE."
  (if (and (redge-centre edge) (plusp (%dot-product (redge-axis edge) (%surface-normal face (%redge-at edge 1/2)))))
      (let ((new (%reversed-redge edge))) (setf (redge-turned new) nil) new)
      edge))

(defun %curve-on-faces (edges way faces)
  "What the curve of EDGES draws on FACES along WAY."
  (let ((lying nil) (pieces '()))
    (dolist (face faces)
      (dolist (edge edges)
        (dolist (piece (%edge-onto-face edge way face))
          (when (%place-on-redge edge (%redge-at piece 1/2)) (setf lying t))
          (push (cons edge (%inwards piece face)) pieces))))
    (setf pieces (nreverse pieces))
    (when lying
      (%report-edit-option "PROJECTGEOMETRY of a curve that is on the solid" "it is drawn on every side" "it is drawn only where it is")
      (when (%command-bricscad-p)
        (setf pieces (remove-if-not (lambda (pair) (%place-on-redge (car pair) (%redge-at (cdr pair) 1/2))) pieces))))
    (%distinct-pieces (mapcar #'cdr pieces))))

(defun %point-on-faces (point way faces)
  "(values POINTS EDGES) that POINT draws on FACES along WAY: a line on a side that has that way."
  (let ((line (%long-line (%near-size point way (sface-centre (first faces))) way)) (points '()) (lines '()))
    (dolist (face faces)
      (if (and (eq :plane (sface-kind face)) (< (abs (%dot-product way (sface-axis face))) 1d-9))
          (when (%lies-on-p line face)
            (dolist (piece (%redge-pieces line (loop for loop in (sface-loops face) append (loop for edge in loop append (%redges-cross line edge)))))
              (when (%on-face-p face (%redge-at piece 1/2)) (push piece lines))))
          (dolist (at (%line-hits face point way))
            (let ((hit (%v+ point (%v* at way))))
              (when (%on-face-p face hit) (pushnew hit points :test (lambda (p q) (< (%vlen (%v- p q)) 1d-6))))))))
    (values (remove-if (lambda (hit) (some (lambda (edge) (%place-on-redge edge hit)) lines)) (nreverse points))
            (%distinct-pieces (nreverse lines)))))

(defun %answer-way (host)
  "The direction of PROJECTGEOMETRY: that of the View, of the Z of the UCS, or of two Points."
  (ecase (or (nth-value 1 (%answer '() '(:view "v" "view") '(:ucs "u" "ucs") '(:points "p" "points"))) :view)
    (:view (%view-way host))
    (:ucs (%vunit (%command-direction '(0.0d0 0.0d0 1.0d0))))
    (:points (let* ((from (%answer-point)) (way (%v- (%answer-point) from)))
               (if (< (%vlen way) 1d-12) (throw 'no-more-answers t) (%vunit way))))))

(defun %faces-to-draw-on (entity &optional curves)
  (cond ((%region-p entity)
         (loop for face in (%region-faces (entity-handle-data entity))
               collect (%plane-face (redge-from (first (first (rface-loops face)))) (rface-normal face) (rface-loops face))))
        ((or (%solid-p entity) (%surface-p entity)) (%sides-as-exploded (%solid-faces (entity-handle-data entity) curves)))))

(defun %cmd-projectgeometry (host tokens)
  "PROJECTGEOMETRY: curves and points, a solid, a surface or a region, and the direction. New curves are drawn on its sides."
  (let ((*answers* tokens))
    (catch 'no-more-answers
      (let* ((curves (loop for entities = (%answer-selection host)
                           for fit = (remove-if-not (lambda (entity)
                                                      (member (entity-handle-kind entity)
                                                              '(:line :arc :circle :ellipse :lwpolyline :polyline :spline :helix :point)))
                                                    entities)
                           do (cond (fit (return fit)) ((or (null entities) (null *answers*)) (throw 'no-more-answers t)))))
             (target (%next-pick host (lambda (entity) (or (%region-p entity) (%solid-p entity) (%surface-p entity)))))
             (way (%answer-way host)) (faces (%faces-to-draw-on target t)) (*follow-meetings* t))
        (if (null faces)
            (%region-notice host "PROJECTGEOMETRY: clautolisp cannot read this object.")
            (flet ((draw (groups)
                     (%command-entity host (list* (first groups) (cons 100 "AcDbEntity") (cons 8 (%current-layer-name host))
                                                  (rest groups)))))
              (dolist (curve curves)
                (with-solid-sides (host "PROJECTGEOMETRY")
                  (if (eq :point (entity-handle-kind curve))
                      (multiple-value-bind (points lines)
                          (let* ((point (%3d (%group (entity-handle-data curve) 10)))
                                 (*solid-size* (%reach-of faces (list (%line-redge point point)))))
                            (%point-on-faces point way faces))
                        (dolist (point points) (draw (list (cons 0 "POINT") (cons 100 "AcDbPoint") (cons 10 point))))
                        (mapc #'draw (%curves-of-edges (list lines))))
                      (let ((edges (or (values (%path-edges host curve)) (%edges-of-curve-in-space host curve))))
                        (if edges
                            (let* ((*solid-size* (%reach-of faces edges))
                                   (edges (mapcar (lambda (edge) (%seen-from-the-side edge way)) edges)))
                              (mapc #'draw (%curves-of-edges (list (%curve-on-faces edges way faces)))))
                            (%region-notice host "PROJECTGEOMETRY: clautolisp does not project this curve.")))))))))
      nil)
    *answers*))

;;; --- CONVTOMESH ---------------------------------------------------------------------------------------------------

(defun %corners-of-faces (faces)
  "(values POINTS CORNERS) of flat FACES with straight edges and no hole, as %MESH-OF-FACES takes them; NIL for others."
  (when (and faces (every (lambda (face) (and (eq :plane (sface-kind face)) (null (rest (sface-loops face)))
                                              (notany #'redge-centre (first (sface-loops face)))))
                          faces))
    (let ((points '()) (count 0) (corners '()))
      (dolist (face faces)
        (push (loop for edge in (first (sface-loops face)) do (push (redge-from edge) points) collect (1- (incf count))) corners))
      (values (nreverse points) (nreverse corners)))))

(defun %cmd-convtomesh (host tokens)
  "CONVTOMESH: solids, surfaces and regions become meshes with the same sides."
  (let ((*answers* tokens))
    (dolist (entity (%answer-selection host))
      (when (or (%region-p entity) (%solid-p entity) (%surface-p entity))
        (multiple-value-bind (points corners) (%corners-of-faces (%faces-to-draw-on entity))
          (if (null points)
              (%region-notice host "CONVTOMESH: clautolisp makes meshes of flat sides without holes only.")
              (progn
                (%command-entity host (list* (cons 0 "MESH") (cons 100 "AcDbEntity")
                                             (cons 8 (%group (entity-handle-data entity) 8 "0"))
                                             (%mesh-of-faces points corners)))
                (%erase-entity-and-run host entity))))))
    *answers*))

(define-cador-command "PROJECTGEOMETRY" '%cmd-projectgeometry)
(define-cador-command "CONVTOMESH" '%cmd-convtomesh)
