;;;; command-surface-modelling.lisp -- SURFOFFSET, SURFTRIM, SURFSCULPT and SURFPATCH of AutoCAD.
;;;;
;;;; Measured on AutoCAD 2022: probes/sunset/probe-surface-commands.lsp. BricsCAD does not have them.

(in-package #:clautolisp.cador)

;;; --- SURFOFFSET ---------------------------------------------------------------------------------------------------------

(defun %offset-sheet (faces by)
  "The faces of the surface that is BY before that of FACES, or behind it when BY is negative: those that the solid between the two has
there. NIL when there is none."
  (when (some (lambda (face) (member (sface-kind face) '(:ruled :lofted))) faces)
    (return-from %offset-sheet (let ((there (nth-value 1 (%sheet-made-thick faces by)))) (and there (%joined-in-sheet (mapcar #'copy-solid-face there))))))
  (let ((thick (or (%thickened faces by) (%sheet-made-thick faces by))) (places '()))
    (dolist (face faces) (let ((new (%face-farther face by))) (unless new (return-from %offset-sheet nil)) (push new places)))
    (let ((found (loop for face in thick
                       for place = (find-if (lambda (place) (%same-surface-p place face)) places)
                       when place collect (if (plusp by) face (%face-from-behind face)))))
      (and found (%joined-in-sheet (mapcar #'copy-solid-face found))))))

(defun %sheet-or-region-faces (entity)
  (cond ((%surface-p entity) (%solid-faces (entity-handle-data entity) t))
        ((%region-p entity) (%faces-of-region (%region-faces (entity-handle-data entity) t)))))

(defun %cmd-surfoffset (host tokens)
  "SURFOFFSET: surfaces and regions, then how far, before them or behind them when negative, or RETURN for the last distance; Flip
direction, Both sides, Solid and Connect."
  (multiple-value-bind (entities rest) (%command-selection host tokens)
    (let ((sheets (loop for entity in entities for faces = (%sheet-or-region-faces entity) when faces collect (cons entity faces)))
          (choices (cador-edit-choices host)) (sign 1) (both nil) (solid nil))
      (if (or (null sheets) (%input-ended-early-p))
          rest
          (with-solid-input (rest)
            (let* ((connect (getf choices :offset-connect))
                   (by (loop
                         (cond ((option "f" "flip") (setf sign (- sign)))
                               ((option "b" "both") (setf both t solid nil))
                               ((option "s" "solid") (setf solid t both nil))
                               ((option "c" "connect")
                                (cond ((option "n" "no") (setf connect nil)) ((option "y" "yes" "") (setf connect t))))
                               ((%command-option-p (first rest) "e" "expression")
                                (%command-notice host "SURFOFFSET: the option Expression is not supported") (stop))
                               (t (let ((given (if (option "") (getf choices :surface-offset 0.0d0) (distance (list 0.0d0 0.0d0 0.0d0)))))
                                    (if (zerop given)
                                        (%command-notice host "SURFOFFSET: the distance must not be 0")
                                        (return (* sign (%num given)))))))))
                   (made 0) (failed 0))
              (setf (getf (cador-edit-choices host) :offset-connect) connect)
              (cond ((and connect (rest sheets))
                     (setf failed (length sheets))
                     (%command-notice host "SURFOFFSET: clautolisp does not connect the offsets of several surfaces"))
                    (t (loop for (entity . faces) in sheets
                             do (loop for by in (if both (list (abs by) (- (abs by))) (list by))
                                      for new = (handler-case (if solid (or (%thickened faces by) (%sheet-made-thick faces by)) (%offset-sheet faces by))
                                                  (unknown-meeting () nil))
                                      do (cond ((null new) (incf failed))
                                               (t (incf made)
                                                  (if solid (%put-converted host entity (%solid-data host new)) (%draw-sheet host "SURFACE" new))))))))
              ;; a distance that gives nothing is not remembered
              (unless (zerop made) (setf (getf (cador-edit-choices host) :surface-offset) (if both (abs by) by)))
              (unless (zerop made) (%region-notice host "~D offset~:P made." made))
              (unless (zerop failed) (%region-notice host "~D offset~:P failed." failed))))))))

;;; --- SURFTRIM -----------------------------------------------------------------------------------------------------------

(defun %without-loose-curves (curves edges)
  "CURVES, cut where they cross each other and EDGES, without those that end at nothing."
  (let* ((near (* 1d-6 *solid-size*))
         (pieces (loop for curve in curves
                       append (%redge-pieces curve (loop for other in (append edges (remove curve curves :test #'eq)) append (%redges-cross curve other))))))
    (flet ((held-p (piece point)
             (or (some (lambda (edge) (< (nth-value 1 (%nearest-part edge point)) near)) edges)
                 (some (lambda (other) (and (not (eq other piece))
                                            (or (< (%vlen (%v- point (redge-from other))) near) (< (%vlen (%v- point (redge-to other))) near))))
                       pieces))))
      (loop
        (let ((left (remove-if-not (lambda (piece) (or (%whole-redge-p piece) (and (held-p piece (redge-from piece)) (held-p piece (redge-to piece))))) pieces)))
          (when (= (length left) (length pieces)) (return left))
          (setf pieces left))))))

(defun %curve-lengthened (edges)
  "EDGES of an open curve with its ends going on: a line there is as long as *SOLID-SIZE*, a single arc is its circle; a spline goes on
straight (measured)."
  (let ((first (first edges)) (last (first (last edges))) (far (* 4 *solid-size*)))
    (if (and (null (rest edges)) (redge-centre first))
        (list (%conic-redge (redge-centre first) (redge-major first) (redge-ratio first) (redge-axis first) 0.0d0 +turn+))
        (flet ((before (edge) (%v- (redge-from edge) (%v* far (%redge-direction edge 0))))
               (after (edge) (%v+ (redge-to edge) (%v* far (%redge-direction edge 1)))))
          (append (when (redge-curve first) (list (%line-redge (before first) (redge-from first))))
                  (loop for edge in edges
                        collect (if (%straight-p edge)
                                    (%line-redge (if (eq edge first) (before edge) (redge-from edge)) (if (eq edge last) (after edge) (redge-to edge)))
                                    edge))
                  (when (redge-curve last) (list (%line-redge (redge-to last) (after last)))))))))

(defun %wall-of-curve (host entity way middle extend)
  "The faces that the curve ENTITY makes when it goes along WAY, on both sides of MIDDLE; WAY is a unit vector, or NIL for what goes with
the view. NIL when it is no curve that clautolisp can take so."
  (multiple-value-bind (edges normal) (%redges-of-curve host entity :splines t)
    (when edges
      (let* ((closed (or (%whole-redge-p (first edges)) (%closed-chain-p edges)))
             (view (%vunit (%view-way host)))
             ;; seen from above it goes with the view; else at a right angle to its plane
             (way (or way (if (or (null normal) (< (%vlen (%cross-product view (%ucs-up host))) 1d-9)) view (%vunit normal))))
             (edges (if (and extend (not closed)) (%curve-lengthened edges) edges))
             (far (* 4 *solid-size*)))
        (loop for edge in edges
              collect (let* ((off (- (%dot-product way (%v- middle (redge-from edge))) far))
                             (foot (%mapped-redge edge (lambda (point) (%v+ point (%v* off way))) #'identity)))
                        (cond ((redge-curve edge) (%standing-face foot (%v* (* 2 far) way)))
                              ((redge-centre edge)
                               (unless (< (%vlen (%cross-product way (redge-axis edge))) 1d-9) (return nil))
                               (%standing-face foot (%v* (* 2 far) way)))
                              (t (let* ((along (%redge-direction edge 0)) (across (%cross-product along way)))
                                   (when (< (%vlen across) 1d-9) (return nil))
                                   (let ((from (redge-from foot)) (to (redge-to foot)) (up (%v* (* 2 far) way)))
                                     (%plane-face from (%vunit across) (list (%polygon-loop (list from to (%v+ to up) (%v+ from up)))))))))))))))

(defun %ucs-up (host) (let ((frame (%ucs-frame host))) (%cross-product (second frame) (third frame))))

(defun %sheet-areas (sheet walls extend)
  "The parts, lists of faces, into which the faces WALLS cut SHEET. A wall is (FACES . ON): with ON and EXTEND, its single face goes on as
far as it can."
  (progn
    (let* ((*solid-size* (%size-of-faces sheet)) (*follow-meetings* t) (curves '()))
      (dolist (face sheet)
        (loop for (faces . on) in walls
              do (setf curves (append (if (and extend on (null (rest faces)))
                                          (unless (%same-surface-p face (first faces)) (%curves-on-face face faces))
                                          (%sheets-crossing (list face) faces))
                                      curves))))
      (let* ((curves (%without-loose-curves curves (loop for face in sheet append (%sheet-edges face))))
             (cut (flet ((wall (piece) (some (lambda (curve) (%place-on-redge curve (%redge-at piece 0.47d0))) curves)))
                    (loop for face in sheet append (%cut-face face curves (constantly t) #'wall)))))
        (values (%hanging-together cut (lambda (edge) (some (lambda (curve) (%place-on-redge curve (%redge-at edge 0.47d0))) curves))) cut)))))

(defun %area-at (areas point way)
  "The one of AREAS that is seen at POINT from where WAY, a unit vector, goes to: the nearest to the viewer. An area seen from its side is
there when its edges are."
  (let ((best nil) (most nil))
    (dolist (area areas best)
      (flet ((note (far) (when (or (null most) (< (+ most 1d-9) far)) (setf most far best area))))
        (dolist (face area)
          (dolist (far (%line-hits face point way)) (when (%in-face-p face (%v+ point (%v* far way))) (note far)))
          (dolist (edge (%sheet-edges face))
            (multiple-value-bind (part distance) (%nearest-part edge point way)
              (when (< distance (* 1d-6 *solid-size*))
                (dolist (at (if (and (%straight-p edge) (< (%vlen (%cross-product way (%redge-direction edge 0))) 1d-9)) '(0 1) (list part)))
                  (note (%dot-product way (%v- (%redge-at edge at) point))))))))))))

(defun %cmd-surftrim (host tokens)
  "SURFTRIM: surfaces and regions, after Extend and PROjection direction; then the curves, surfaces and regions that cut them, and a point in each area
that goes. The surfaces stay the same objects."
  (let ((extend (getf (cador-edit-choices host) :trim-extend t)) (project (getf (cador-edit-choices host) :trim-projection :automatic)))
    (loop
      (cond ((%command-option-p (first tokens) "e" "extend")
             (pop tokens) (let ((answer (pop tokens))) (setf extend (not (%command-option-p answer "n" "no")))))
            ((%command-option-p (first tokens) "pro" "projection")
             (pop tokens)
             (let ((answer (pop tokens)))
               (setf project (cond ((%command-option-p answer "v" "view") :view) ((%command-option-p answer "u" "ucs") :ucs)
                                   ;; with None too what is above cuts, as if it were Automatic
                                   ((%command-option-p answer "n" "none") :none) (t :automatic)))))
            (t (return))))
    (multiple-value-bind (entities tokens) (%command-selection host tokens)
      (multiple-value-bind (cutters tokens) (if (%input-ended-early-p) (values '() tokens) (%command-selection host tokens))
        (let ((sheets (loop for entity in entities for faces = (%sheet-or-region-faces entity) when faces collect (cons entity faces))) (*answers* tokens))
          (cond ((%input-ended-early-p))
                ((null sheets) (%command-notice host "SURFTRIM: only surfaces and regions can be trimmed"))
                (t
                 (setf (getf (cador-edit-choices host) :trim-extend) extend (getf (cador-edit-choices host) :trim-projection) project)
                 (catch 'no-more-answers (%trim-sheets host sheets cutters extend project))))
          *answers*)))))

(defun %trim-sheets (host sheets cutters extend project)
  (let* ((*solid-size* (%size-of-faces (loop for (nil . faces) in sheets append faces)))
         (middle (let ((box (%box-of-points (loop for (nil . faces) in sheets append (loop for face in faces append (%sface-box-points face)))))) (%v* 1/2 (%v+ (first box) (second box)))))
         (way (ecase project ((:automatic :none) nil) (:view (%vunit (%view-way host))) (:ucs (%ucs-up host))))
         (walls (loop for entity in cutters
                      for faces = (or (%sheet-or-region-faces entity)
                                      (%wall-of-curve host entity way middle extend))
                      for flat = (and faces (or (%surface-p entity) (%region-p entity)))
                      if faces collect (cons faces (and flat t))
                        else do (%command-notice host "SURFTRIM: clautolisp cannot cut with this object")))
         ;; ((ENTITY . AREAS) ...), and what it was before each pick
         (parts (loop for (entity . faces) in sheets
                      collect (cons entity (handler-case (%sheet-areas faces walls extend) (unknown-meeting () (list faces))))))
         (history '()) (changed '()))
    (flet ((finish ()
             (dolist (entity changed)
               (let ((left (%joined-in-sheet (mapcar #'copy-solid-face (%merged-sheet (loop for area in (rest (assoc entity parts)) append area))))))
                 (cond ((%region-p entity)
                        (setf (entity-handle-data entity) (%put-region-faces (entity-handle-data entity) (%sheet-as-region left)))
                        (%note-entity-modified entity))
                       (t (%change-solid-faces entity left "double out")))))))
      (loop
        (let ((token (first *answers*)))
          (when (or (null token) (%note-input-end token)) (setf *answers* '()) (throw 'no-more-answers (finish)))
          (pop *answers*)
          (cond ((equal "" token) (return (finish)))
                ((%command-option-p token "u" "undo")
                 (if history (setf (values parts changed) (values-list (pop history))) (%region-notice host "Nothing to undo.")))
                ((%command-token-point token)
                 (let* ((point (%3d (%command-token-point token))) (all (loop for (nil . areas) in parts append areas))
                        (area (%area-at all point (%vunit (%view-way host)))) (part (find-if (lambda (part) (member area (rest part) :test #'eq)) parts)))
                   (cond ((null area) (%region-notice host "There is no area of a surface."))
                         ((null (rest (rest part))) (%region-notice host "The last area cannot be removed."))
                         (t (push (list parts changed) history)
                            (setf parts (substitute (cons (first part) (remove area (rest part) :test #'eq)) part parts :test #'eq))
                            (pushnew (first part) changed)))))))))))

;;; --- SURFSCULPT ---------------------------------------------------------------------------------------------------------

(defun %distinct-faces (faces)
  "FACES without those that lie on another one."
  (let ((kept '()))
    (dolist (face faces (nreverse kept))
      (unless (find-if (lambda (other)
                         (and (%same-surface-p face other)
                              (let ((edges (%sheet-edges face)) (there (%sheet-edges other)))
                                (and (= (length edges) (length there))
                                     (every (lambda (edge) (member edge there :test #'%same-redge-p)) edges)
                                     (or (null edges) (%in-face-p other (%point-in-face face)))))))
                       kept)
        (push face kept)))))

(defun %left-of-edge (face edge)
  "The direction from EDGE into FACE at a place on it, and that place."
  (let ((place (%redge-at edge 0.47d0)))
    (values (%vunit (%cross-product (%surface-normal face place) (%redge-way edge 0.47d0))) place)))

(defun %point-in-face (face)
  "A point in FACE, near its first edge."
  (let ((edges (%sheet-edges face)))
    (if (null edges)
        (values (%face-point face 0.3d0 0.2d0))
        (multiple-value-bind (left place) (%left-of-edge face (first edges))
          (loop for step = (min (* 1d-2 *solid-size*) (/ (%redge-length (first edges)) 20)) then (/ step 4)
                repeat 6
                do (let ((point (%on-surface face (%v+ place (%v* step left))))) (when (%in-face-p face point) (return point)))
                finally (return place))))))

(defun %without-loose-faces (faces)
  "FACES without those that have an edge of their own, again and again."
  (loop
    (let* ((edges (loop for face in faces append (%sheet-edges face)))
           (left (remove-if (lambda (face) (some (lambda (edge) (= 1 (count edge edges :test #'%same-redge-p))) (%sheet-edges face))) faces)))
      (when (= (length left) (length faces)) (return left))
      (setf faces left))))

(defun %outermost-face (faces point)
  "(values FACE SIGN): the last of FACES on a way out from POINT; SIGN is 1 when its front is outside, else -1."
  (dolist (way *ray-ways*)
    (let ((best nil) (most nil) (clear t))
      (dolist (face faces)
        (dolist (far (%line-hits face point way))
          (when (or (null most) (< (+ most 1d-9) far))
            (multiple-value-bind (inside distance) (%in-face-p face (%v+ point (%v* far way)))
              (cond ((and distance (< distance (* 1d-6 *solid-size*))) (setf clear nil))
                    (inside (setf most far best face)))))))
      (when (and clear best)
        (let ((slope (%dot-product way (%surface-normal best (%v+ point (%v* most way))))))
          (when (< 1d-6 (abs slope)) (return (values best (if (plusp slope) 1 -1)))))))))

(defun %outer-shell (faces first sign)
  "The faces that bound what FACES enclose, their fronts outside, from FIRST on, whose front is outside when SIGN is 1; what is inside is
left out. NIL when a face is outside on both its sides."
  (let ((seen (list (cons first sign))) (next (list (cons first sign)))
        (places (loop for face in faces append (loop for edge in (%sheet-edges face) collect (cons face edge)))))
    (loop while next
          do (destructuring-bind (face . sign) (pop next)
               (dolist (edge (%sheet-edges face))
                 (multiple-value-bind (into place) (%left-of-edge face edge)
                   (let ((up (%v* sign (%surface-normal face place))) (best nil) (least nil))
                     (loop for (other . its) in places
                           when (and (not (and (eq face other) (eq edge its))) (%same-redge-p edge its))
                             do (let* ((place (%redge-at its (%nearest-part its place)))
                                       (way (%vunit (%cross-product (%surface-normal other place) (%redge-way its (%nearest-part its place)))))
                                       (angle (mod (atan (%dot-product way up) (%dot-product way into)) +turn+))
                                       (angle (if (< angle 1d-9) +turn+ angle)))
                                  (when (or (null least) (< angle least)) (setf best other least angle))))
                     (unless best (return-from %outer-shell nil))
                     (let* ((back (%v- (%v* (sin least) into) (%v* (cos least) up)))
                            (sign (if (plusp (%dot-product back (%surface-normal best place))) 1 -1)) (known (assoc best seen :test #'eq)))
                       (cond ((null known) (push (cons best sign) seen) (push (cons best sign) next))
                             ((/= sign (rest known)) (return-from %outer-shell nil)))))))))
    (loop for (face . sign) in (nreverse seen) collect (if (plusp sign) face (%face-from-behind face)))))

(defun %volume-of-sheets (sheets)
  "The faces of the solid of all that SHEETS, lists of faces, enclose together, or NIL."
  (let* ((*solid-size* (%size-of-faces (reduce #'append sheets))) (*follow-meetings* t)
         (faces (%without-loose-faces (%distinct-faces (if (rest sheets) (%sheets-joined sheets) (first sheets))))) (made '()))
    (loop while faces
          do (multiple-value-bind (first sign) (%outermost-face faces (%point-in-face (first faces)))
               (let ((shell (and first (%outer-shell faces first sign))))
                 (unless (and shell (%closed-faces-p shell)) (return-from %volume-of-sheets nil))
                 (setf made (append made shell)
                       ;; those that are not in it make another part
                       faces (remove-if (lambda (face)
                                          (or (loop for own in shell thereis (and (%same-surface-p own face) (%in-face-p own (%point-in-face face))))
                                              (%in-solid-p shell (%point-in-face face))))
                                        faces)))))
    (let ((solid (and made (%joined-in-sheet (mapcar #'copy-solid-face (%merged-sheet made))))))
      (and solid (%closed-faces-p solid) solid))))

(defun %cmd-surfsculpt (host tokens)
  "SURFSCULPT: surfaces and solids; what they enclose together becomes one solid."
  (multiple-value-bind (entities rest) (%command-selection host tokens)
    (let ((given (loop for entity in entities
                       for faces = (and (or (%surface-p entity) (%solid-p entity)) (%solid-faces (entity-handle-data entity) t))
                       when faces collect (cons entity faces))))
      (unless (or (null given) (%input-ended-early-p))
        (let ((solid (and (or (rest given) (%surface-p (first (first given)))) ; a solid alone stays as it is
                          (handler-case (%volume-of-sheets (mapcar #'rest given)) (unknown-meeting () nil)))))
          (cond (solid
                 (unless (eql 0 (%sysvar-value host "DELOBJ" 3)) (dolist (one given) (%erase-entity-and-run host (first one))))
                 (let ((*command-ucs* nil)) (%command-entity host (%solid-data host solid))))
                (t (%command-notice host "SURFSCULPT: no solid is made, for these enclose no volume that clautolisp finds")))))
      rest)))

;;; --- SURFPATCH ----------------------------------------------------------------------------------------------------------

(defun %cmd-surfpatch (host tokens)
  "SURFPATCH: CUrves, which bound one flat area without holes, then RETURN; the edges of surfaces and the options that bow the
patch are not supported."
  (if (or (%command-option-p (first tokens) "cu" "curves") (equal "" (first tokens)))
      (multiple-value-bind (entities rest) (%command-selection host (rest tokens))
        (unless (or (null entities) (%input-ended-early-p))
          (loop
            (cond ((%command-option-p (first rest) "con" "continuity" "b" "bulge") (setf rest (nthcdr 2 rest)))
                  ((%command-option-p (first rest) "g" "guides") (%command-notice host "SURFPATCH: the option Guides is not supported") (return-from %cmd-surfpatch (rest rest)))
                  (t (return))))
          (when (equal "" (first rest)) (pop rest))
          (let ((found (%regions-of-curves host entities :splines t)))
            (if (and found (null (rest found)) (= (length entities) (length (rest (first found)))))
                (%draw-sheet host "SURFACE" (%faces-of-region (first (first found))))
                (%command-notice host "SURFPATCH: clautolisp makes flat patches only, of lines, arcs and ellipses that close"))))
        rest)
      (progn (unless (null tokens) (%command-notice host "SURFPATCH: give CUrves; the edges of surfaces are not supported"))
             '())))

(define-cador-command "SURFOFFSET" '%cmd-surfoffset)
(define-cador-command "SURFTRIM" '%cmd-surftrim)
(define-cador-command "SURFSCULPT" '%cmd-surfsculpt)
(define-cador-command "SURFPATCH" '%cmd-surfpatch)
