;;;; solid-commands.lisp -- BOX, WEDGE, CYLINDER, CONE, SPHERE, TORUS, PYRAMID, EXTRUDE and REVOLVE, and the methods AddBox,
;;;; AddCylinder and so on. Measured 2026-12-26: see solids.lisp.

(in-package #:clautolisp.cador)

(defmacro with-solid-input ((tokens) &body body)
  "Run BODY with readers that take what they want from the beginning of TOKENS, and leave it when that is not there. The value is
TOKENS then."
  (let ((block (gensym "INPUT")))
    `(block ,block
       (labels ((stop () (return-from ,block ,tokens))
                (option (&rest names) (when (apply #'%command-option-p (first ,tokens) names) (pop ,tokens) t))
                (given (value) (if value (progn (pop ,tokens) value) (stop)))
                (point () (given (%command-token-point (first ,tokens))))
                (number () (given (%command-token-number (first ,tokens))))
                (two-points () (let ((from (point))) (%v- (point) from)))
                ;; RETURN takes what is REMEMBERED, if there is something
                (again (remembered) (and remembered (option "") (progn (%report-last-size) remembered)))
                (distance (base &optional remembered)
                  (or (again remembered)
                      (given (or (%command-token-number (first ,tokens))
                                 (let ((point (%command-token-point (first ,tokens)))) (and point (%vlen (%v- point base))))))))
                (height (base &optional remembered)
                  (cond ((again remembered))
                        ((option "2p" "2point") (%vlen (two-points)))
                        (t (given (or (%command-token-number (first ,tokens))
                                      (let ((point (%command-token-point (first ,tokens))))
                                        (and point (let ((rise (- (third point) (third base))))
                                                     (if (zerop rise) (%vlen (%v- point base)) rise))))))))))
         (declare (ignorable #'stop #'option #'given #'point #'number #'two-points #'again #'distance #'height))
         ,@body)
       ,tokens)))

(defun %report-last-size ()
  (clautolisp.autolisp-runtime:report-vendor-divergence
   "solid" "COMMAND" "RETURN for the size of a solid" "the size of the last solid of any command"
   "the size of the last solid of a like command, where there is one"))

(defun %draw-solid (host faces) (%command-entity host (%solid-data host faces)))

(defvar *draws-shape* nil "What gets the host and the shape that BOX, WEDGE, CYLINDER, CONE, SPHERE, TORUS or PYRAMID reads in place of making the
solid: MESH does (command-mesh-primitives.lisp).")

(defmacro %draw-shape (host shape faces)
  "Make the solid of FACES, or what *DRAWS-SHAPE* makes of SHAPE."
  `(if *draws-shape* (funcall *draws-shape* ,host ,shape) (%draw-solid ,host ,faces)))

;;; Measured 2026-12-27: RETURN takes the size of the last time. AutoCAD has one height for all of these and EXTRUDE, one radius for all
;;; round ones and the corners of PYRAMID, and one for the tube of TORUS. BricsCAD has a height for BOX and WEDGE, one for EXTRUDE, a
;;; radius and a height for CYLINDER and CONE, and refuses it for the others.

(defun %last-size-key (kind name)
  "The key that the KIND of size, :HEIGHT, :RADIUS or :TUBE, of the command NAME has among the choices of a drawing, or NIL."
  (if (%command-bricscad-p)
      (cond ((member name '("CYLINDER" "CONE") :test #'string=) (if (eq kind :height) :round-height :round-radius))
            ((not (eq kind :height)) nil)
            ((member name '("BOX" "WEDGE") :test #'string=) :box-height)
            ((string= name "EXTRUDE") :extrusion-height))
      (ecase kind (:height :solid-height) (:radius :solid-radius) (:tube :solid-tube))))

(defun %last-size (host kind name)
  (let ((key (%last-size-key kind name))) (and key (not (and *draws-shape* (eq kind :tube))) (getf (cador-edit-choices host) key))))

(defun %keep-size (host kind name size)
  ;; measured 2026-12-29: MESH has the sizes of the solids too, but only those of a box, a wedge, a cylinder and a cone are kept
  (let ((key (unless (and *draws-shape* (member name '("SPHERE" "TORUS" "PYRAMID") :test #'string=)) (%last-size-key kind name))))
    (when key (setf (getf (cador-edit-choices host) key) size))
    size))

(defun %refuse-solid (host name size)
  (%note-refused-input "~A of ~A, which it refuses" size name)
  (%command-notice host "~A: a solid cannot have this size" name))

;;; --- BOX and WEDGE ------------------------------------------------------------------------------------------------

(defun %cmd-box-or-wedge (host tokens name)
  (with-solid-input (tokens)
    (let* ((centred (option "c" "center" "ce")) (from (point)) (sizes nil) (height nil))
      ;; measured 2026-12-29: MESH refuses a height of 0 and asks again
      (flet ((height (base remembered)
               (when *draws-shape* (loop while (= 0 (or (%command-token-number (first tokens)) 1)) do (pop tokens)))
               (height base remembered)))
        (cond ((option "c" "cube") (setf sizes (let ((side (distance from))) (list side side)) height (first sizes)))
              ((option "l" "length") (setf sizes (let* ((length (distance from)) (width (distance from))) (list length width)) height (height from (%last-size host :height name))))
              (t (let* ((way (%v- (point) from)))
                   (setf sizes (list (first way) (second way))
                         height (cond ((/= 0 (third way)) (third way)) (t (let ((height (height from (%last-size host :height name)))) (if centred (/ height 2) height))))
                         sizes (if centred (%v* 2 sizes) sizes) height (if centred (* 2 height) height)
                         from (if centred (%v- from (list (/ (first sizes) 2) (/ (second sizes) 2) (/ height 2))) from)
                         centred nil))))
        (when centred (setf from (%v- from (%v* 1/2 (append sizes (list height))))))
        (let ((to (%v+ from (append sizes (list height)))))
          (unless (zerop height) (%keep-size host :height name height))
          (cond ((some #'zerop (cons height sizes)) (%refuse-solid host name 0))
                ((string= name "BOX") (%draw-shape host (list :box from to) (%box-faces (mapcar #'min from to) (mapcar #'max from to))))
                (t (%draw-shape host (list :wedge from to) (%wedge-faces (subseq from 0 2) (subseq to 0 2) (third from) (third to))))))))))

(defun %cmd-box (host tokens)
  "BOX: two corners or Center and a corner, then the height; or Cube, or Length and the three sizes."
  (%cmd-box-or-wedge host tokens "BOX"))
(defun %cmd-wedge (host tokens)
  "WEDGE: what BOX reads; it is high at the first corner."
  (%cmd-box-or-wedge host tokens "WEDGE"))

;;; --- round ones ---------------------------------------------------------------------------------------------------

(defparameter *z-axis* '(0.0d0 0.0d0 1.0d0))
(defparameter *x-axis* '(1.0d0 0.0d0 0.0d0))

(defun %circle-through (a b c)
  "(values CENTRE RADIUS AXIS) of the circle through three points of space, or NIL."
  (let* ((across (%cross-product (%v- b a) (%v- c a))))
    (when (< 1d-12 (%vlen across))
      (let* ((axis (%vunit (if (minusp (third across)) (%v* -1 across) across))) (axes (%plane-axes axis)))
        (multiple-value-bind (centre radius) (apply #'%circumscribe (mapcar (lambda (p) (%world->plane axes p)) (list a b c)))
          (when centre (values (%plane->world axes (list (first centre) (second centre) (%dot-product axis a))) radius axis)))))))

(defun %take-base (host name tokens &key ellipse)
  "(values CENTRE MAJOR RATIO AXIS REST LEGS) of the base that the options of CYLINDER, CONE, SPHERE and TORUS give, or no CENTRE. LEGS is NIL,
or for an ellipse the second axis that was given, and the length of the first."
  (let ((centre nil) (major nil) (ratio 1.0d0) (axis *z-axis*) (legs nil))
    (flet ((radius (length) (when (plusp length) (setf major (list length 0.0d0 0.0d0)))))
      (with-solid-input (tokens)
        (cond ((option "3p" "3point")
               (let ((a (point)) (b (point)) (c (point)))
                 (multiple-value-bind (at length along) (%circle-through a b c)
                   (when at (setf axis along major (%v* length (first (%plane-axes along))) centre at)))))
              ((option "2p" "2point")
               (let* ((a (point)) (b (point))) (when (radius (/ (%vlen (%v- b a)) 2)) (setf centre (%v* 1/2 (%v+ a b))))))
              ((%command-option-p (first tokens) "t" "ttr")
               (%command-notice host "~A: the option Ttr is not supported" name)
               (stop))
              ((and ellipse (option "e" "elliptical"))
               (let* ((at (if (option "c" "center") (point) nil)) (from (if at nil (point))) (to (if at nil (point)))
                      (at (or at (%v* 1/2 (%v+ from to))))
                      (first (if to (%v- to at)
                                 (let ((token (first tokens)))
                                   (if (%command-token-number token) (list (distance at) 0.0d0 0.0d0) (%v- (point) at)))))
                      (toward (unless (%command-token-number (first tokens)) (%command-token-point (first tokens))))
                      (second (distance at)))
                 (when (and (plusp (%vlen first)) (plusp second))
                   ;; measured 2026-12-29: MESH takes a number along the first axis
                   (setf legs (list (if toward (%v- toward at) (%v* second (%vunit first))) (%vlen first)))
                   (let ((across (%cross-product *z-axis* first)) (length (%vlen first)))
                     (setf centre at
                           major (if (< second length) first (%v* (/ second length) across)) ratio (/ (min second length) (max second length)))))))
              (t (let* ((at (point)) (diameter (option "d" "diameter"))
                        (length (distance at (let ((last (%last-size host :radius name))) (and last (if diameter (* 2 last) last))))))
                   (if (radius (if diameter (/ length 2) length)) (setf centre at) (%refuse-solid host name length)))))))
    (when (and centre (not (and *draws-shape* legs))) (%keep-size host :radius name (%vlen major)))
    (values centre major ratio axis tokens legs)))

(defun %cmd-cylinder-or-cone (host tokens name)
  (multiple-value-bind (centre major ratio axis tokens legs) (%take-base host name tokens :ellipse t)
    (if (null centre)
        tokens
        (let ((top (if (string= name "CONE") 0.0d0 1.0d0)))
          (with-solid-input (tokens)
            (loop while (and (string= name "CONE") (option "t" "top"))
                  do (let ((radius (distance centre))) (if (minusp radius) (stop) (setf top (/ radius (%vlen major))))))
            (let ((height (if (option "a" "axis")
                              (let* ((way (%v- (point) centre)) (length (%vlen way)))
                                (when (plusp length)
                                  (setf axis (%vunit way)
                                        ;; the ellipse keeps what it can of its direction
                                        major (let ((flat (%v- major (%v* (%dot-product major axis) axis))))
                                                (%v* (%vlen major) (if (< (%vlen flat) (* 1d-6 (%vlen major))) (first (%plane-axes axis)) (%vunit flat))))))
                                length)
                              (height centre (%last-size host :height name)))))
              (unless (zerop height) (%keep-size host :height name height))
              (cond ((zerop height) (%refuse-solid host name 0))
                    (*draws-shape* (funcall *draws-shape* host (funcall '%round-shape name centre (%vlen major) legs axis (%v* height axis) top)))
                    (t (when (minusp height) (setf axis (%v* -1 axis) height (- height)))
                       (%draw-solid host (%cone-faces centre major ratio axis height top))))))))))

(defun %cmd-cylinder (host tokens)
  "CYLINDER: center, 3P, 2P or Elliptical and the radius or Diameter; then the height, 2Point or Axis endpoint."
  (%cmd-cylinder-or-cone host tokens "CYLINDER"))
(defun %cmd-cone (host tokens)
  "CONE: what CYLINDER reads, and Top radius before the height."
  (%cmd-cylinder-or-cone host tokens "CONE"))

(defun %cmd-sphere (host tokens)
  "SPHERE: center, 3P or 2P, and the radius or Diameter."
  (multiple-value-bind (centre major ratio axis rest) (%take-base host "SPHERE" tokens)
    (declare (ignore ratio axis))
    (when centre (%draw-shape host (list :sphere centre (%vlen major)) (%round-face centre *z-axis* *x-axis* 0.0d0 (%vlen major))))
    rest))

(defun %cmd-torus (host tokens)
  "TORUS: what SPHERE reads, then the radius of the tube, 2Point or Diameter."
  (multiple-value-bind (centre major ratio axis tokens) (%take-base host "TORUS" tokens)
    (declare (ignore ratio))
    (if (null centre)
        tokens
        (with-solid-input (tokens)
          ;; measured 2026-12-29: MESH has no last radius for the tube, and asks again
          (when *draws-shape* (loop while (option "")))
          (let ((radius (cond ((option "2p" "2point") (%vlen (two-points)))
                              ((option "d" "diameter") (/ (distance centre) 2))
                              (t (distance centre (%last-size host :tube "TORUS"))))))
            (when (plusp radius) (%keep-size host :tube "TORUS" radius))
            (if (plusp radius)
                (%draw-shape host (list :torus centre axis (%vlen major) radius) (%round-face centre axis (%vunit major) (%vlen major) radius))
                (%refuse-solid host "TORUS" radius)))))))

(defun %cmd-pyramid (host tokens)
  "PYRAMID: Sides, Edge or the center and the radius of the base, Inscribed or Circumscribed; then the height, 2Point, Axis
endpoint or Top radius. BricsCAD measures the radius to a corner unless it is told Circumscribed, AutoCAD as the last time, at first to the
middle of a side. That one is along X when the radius is a number; on BricsCAD it is on the way to the origin."
  ;; measured 2026-12-29: MESH begins with four sides and the middle of a side each time
  (let* ((choices (unless *draws-shape* (cador-edit-choices host))) (sides (getf choices :pyramid-sides 4)) (inscribed (or (%command-bricscad-p) (getf choices :pyramid-inscribed)))
         (chosen nil) (centre nil) (radius nil) (turn 0.0d0) (top 0.0d0) (axis *z-axis*))
    (with-solid-input (tokens)
      (loop while (option "s" "sides")
            do (let ((number (number))) (if (<= 3 number 32) (progn (setf sides (round number)) (unless *draws-shape* (setf (getf (cador-edit-choices host) :pyramid-sides) sides))) (stop))))
      (let ((half (/ +turn+ 2 sides)))
        ;; RADIUS becomes that of a corner, TURN the direction of the middle of a side
        (if (option "e" "edge")
            (let* ((from (point)) (way (%v- (point) from)) (length (%vlen way)))
              (when (zerop length) (stop))
              (setf radius (/ length 2 (sin half)) turn (- (atan (second way) (first way)) (/ +turn+ 4))
                    centre (%v+ (%v+ from (%v* 1/2 way)) (%v* (/ (* radius (cos half)) length) (%cross-product *z-axis* way)))))
            (progn
              (setf centre (point))
              (loop (cond ((option "i" "inscribed") (setf inscribed t chosen t)) ((option "c" "circumscribed") (setf inscribed nil chosen t)) (t (return))))
              (when (and chosen (not *draws-shape*)) (setf (getf (cador-edit-choices host) :pyramid-inscribed) inscribed))
              (let* ((toward (and (not (%command-token-number (first tokens))) (%command-token-point (first tokens))))
                     ;; what is kept is the distance to a corner
                     (last (again (%last-size host :radius "PYRAMID")))
                     (length (cond ((null last) (distance centre)) ((or inscribed *draws-shape*) last) (t (* last (cos half))))))
                (unless (plusp length) (%refuse-solid host "PYRAMID" length) (stop))
                (when (and (not chosen) (null toward) (null last) (null *draws-shape*))
                  (clautolisp.autolisp-runtime:report-vendor-divergence
                   "solid" "COMMAND" (if inscribed "the radius of the PYRAMID to a corner" "the radius of the PYRAMID to the middle of a side")
                   "to the middle of a side" "to a corner"))
                (let* ((way (cond (toward (%v- toward centre)) ((%command-bricscad-p) (%v* -1 centre)) (t (list 1.0d0 0.0d0 0.0d0))))
                       (flat (sqrt (+ (expt (first way) 2) (expt (second way) 2)))))
                  (if (< flat 1d-9) (setf way (list 1.0d0 0.0d0 0.0d0)) (unless toward (setf length (* length (/ flat (%vlen way))))))
                  (setf turn (+ (atan (second way) (first way)) (if inscribed half 0))))
                (setf radius (if inscribed length (/ length (cos half)))))))
        (%keep-size host :radius "PYRAMID" radius)
        (when (option "t" "top")
          ;; BricsCAD does as if there were four sides
          (setf top (/ (distance centre) (cond (inscribed 1) ((%command-bricscad-p) (cos (/ +turn+ 8))) (t (cos half))))))
        (let ((height (if (option "a" "axis")
                          (let* ((way (%v- (point) centre))) (when (plusp (%vlen way)) (setf axis (%vunit way))) (%vlen way))
                          (height centre (%last-size host :height "PYRAMID")))))
          (when (zerop height) (%refuse-solid host "PYRAMID" 0) (stop))
          (%keep-size host :height "PYRAMID" height)
          (let* ((axes (if (equal axis *z-axis*) *identity-rows* (%plane-axes axis))) (end (%v+ centre (%v* height axis))))
            (flet ((corners (at radius)
                     (loop for k below sides
                           for i = (if (and (minusp height) (null *draws-shape*)) (- k) k)
                           for angle = (+ turn half (* i 2 half))
                           collect (%v+ at (%plane->world axes (list (* radius (cos angle)) (* radius (sin angle)) 0.0d0))))))
              (%draw-shape host (list :pyramid (corners centre radius) centre (%v- end centre) (if (< top 1d-9) 0 (/ top radius)))
                           (%between-polygons (corners centre radius) (if (< top 1d-9) (list end) (corners end top)))))))))))

;;; --- from outlines ------------------------------------------------------------------------------------------------

(defun %outlines (host entities)
  "(values ((ENTITY . FACES) ...) OTHERS): the faces that each of ENTITIES bounds by itself, and those that bound none."
  (let ((found '()) (others '()))
    (dolist (entity entities)
      (let ((faces (if (%region-p entity)
                       (%region-faces (entity-handle-data entity) t)
                       (first (first (%regions-of-curves host (list entity) :splines t))))))
        (if faces (push (cons entity faces) found) (push entity others))))
    (values (nreverse found) (nreverse others))))

(defun %why-no-solid (why)
  (ecase why
    (:flat "the height is 0 along the normal of the outline")
    (:taper "the outline cannot get smaller or larger by this angle, or clautolisp cannot do it with these corners")
    (:plane "the axis is not in the plane of the outline")
    (:crossed "the outline is on both sides of the axis")))

;;; Measured 2026-12-27 (probe-swept-surfaces): an open curve makes a surface, and in the mode SUrface so does a closed one or a region.
;;; AutoCAD keeps the mode for the next commands, and the curves of a surface stay; on BricsCAD the mode is for one command, with the
;;; mode SOlid an open curve makes nothing, and the curves go as those of a solid.

(defun %take-solid-mode (host tokens name &optional (surfaces t))
  "(values MODE REST) after the options MOde: MODE is :SURFACE, :SOLID, or :AUTO when BricsCAD is given none. Without SURFACES the
command makes none, and says so."
  (let ((mode (cond ((%command-bricscad-p) :auto) (surfaces (getf (cador-edit-choices host) :profile-mode :solid)) (t :solid))) (given nil))
    (loop while (%command-option-p (first tokens) "mo" "mode")
          do (pop tokens)
             (let ((token (pop tokens)))
               (setf mode (cond ((%command-option-p token "su" "surface") :surface) ((%command-option-p token "so" "solid") :solid) (t mode))
                     given t))
             (cond ((not surfaces)
                    (when (eq mode :surface)
                      (%command-notice host "~A: clautolisp makes solids only, no surfaces" name)
                      (return-from %take-solid-mode (values mode tokens))))
                   ((not (%command-bricscad-p)) (setf (getf (cador-edit-choices host) :profile-mode) mode))))
    (when (and surfaces (eq mode :surface) (not given) (not (%input-ended-early-p)))
      (clautolisp.autolisp-runtime:report-vendor-divergence
       "solid" "COMMAND" (format nil "~A after the MOde SUrface of an earlier command" name) "a surface" "a solid of a closed outline"))
    (values mode tokens)))

(defun %take-solid-profiles (host tokens name)
  "(values PROFILES REST): what EXTRUDE, REVOLVE and SWEEP select, after their option MOde: (ENTITY . FACES) for what makes a solid, a
SURFACE-PROFILE for what makes a surface."
  (multiple-value-bind (mode tokens) (%take-solid-mode host tokens name)
    (multiple-value-bind (entities rest) (%command-selection host tokens :groups :single)
      (let ((profiles '()) (left 0))
        (dolist (entity entities)
          (let ((outline (and (not (eq mode :surface)) (first (%outlines host (list entity))))))
            (if outline
                (push outline profiles)
                (let ((found (funcall '%surface-profiles host entity (eq mode :surface))))
                  (when (and found (eq mode :solid) (not (%input-ended-early-p)))
                    (clautolisp.autolisp-runtime:report-vendor-divergence
                     "solid" "COMMAND" (format nil "~A of an open curve in the mode SOlid" name) "a surface" "nothing for the MOde SOlid"))
                  (cond ((null found) (incf left))
                        ((and (eq mode :solid) (%command-bricscad-p)) (incf left))
                        (t (setf profiles (append (reverse found) profiles))))))))
        (when (and (plusp left) (not (%input-ended-early-p)))
          (%command-notice host "~A: ~D object~:P left out" name left))
        (setf profiles (nreverse profiles))
        ;; measured: BricsCAD makes the solids first
        (values (if (%command-bricscad-p) (append (remove-if-not #'consp profiles) (remove-if #'consp profiles)) profiles) rest)))))

(defun %curves-that-go (host surface name)
  "(values CURVES PATH): whether the curves of a new SURFACE or solid go away, and its path. DELOBJ is 0 when all stay and 1 when the path
does. A surface of AutoCAD keeps them while SURFACEASSOCIATIVITY is 1 (probe-delobj, -2)."
  (let ((keep (%sysvar-value host "DELOBJ" 3)))
    (when (and surface (not (%input-ended-early-p)))
      (clautolisp.autolisp-runtime:report-vendor-divergence
       "solid" "COMMAND" (format nil "the curve of the surface of ~A" name) "it stays while SURFACEASSOCIATIVITY is 1" "it goes, unless DELOBJ is 0"))
    (if (or (eql 0 keep) (and surface (not (%command-bricscad-p)) (eql 1 (%sysvar-value host "SURFACEASSOCIATIVITY" 1))))
        (values nil nil)
        (values t (and (integerp keep) (<= 2 (abs keep)))))))

(defun %make-solids (host name profiles solid surface &optional (why #'%why-no-solid) (keep nil))
  "What the function SOLID makes of the ENTITY and each of the FACES of a profile, or SURFACE, the groups of one, of a SURFACE-PROFILE. The
entities go away as %CURVES-THAT-GO says, unless KEEP. The value is whether there is something new."
  (let ((any nil))
    (dolist (profile profiles any)
      (let* ((surface-p (not (consp profile))) (entity (if surface-p (funcall '%surface-profile-entity profile) (first profile)))
             (made (loop for face in (if surface-p (list profile) (rest profile))
                         collect (multiple-value-bind (made reason) (if surface-p (funcall surface face) (funcall solid entity face))
                                   (cond ((null made) (%command-notice host "~A: ~A" name (funcall why reason)) nil)
                                         (surface-p made)
                                         (t (%solid-data host made)))))))
        (when (and made (notany #'null made))
          (setf any t)
          (unless (or keep (not (%curves-that-go host surface-p name))) (%erase-entity-and-run host entity))
          (dolist (data made) (%host-add-entity host data 'command)))))))

;;; Measured 2026-12-28 (probe-extrude-which-way): BricsCAD goes along the normal of the curve. On AutoCAD a curve in a plane parallel to that
;;; of the UCS goes up from it, also when it was drawn upside down; a region goes along its own normal.
(defun %way-of-height (host entity normal height)
  "By what EXTRUDE moves ENTITY, in a plane with NORMAL, for a HEIGHT."
  (let ((way (%v* height normal)))
    (if (%region-p entity)
        way
        (destructuring-bind (x y) (rest (%ucs-frame host))
          (let ((up (%vunit (%cross-product x y))))
            (cond ((< (- 1d-9 1) (%dot-product normal up)) way)
                  (t (unless (or (zerop height) (%input-ended-early-p))
                       (clautolisp.autolisp-runtime:report-vendor-divergence
                        "solid" "COMMAND" "EXTRUDE by a height of a curve drawn upside down" "up from the current plane" "along the normal of the curve"))
                     (if (%command-bricscad-p) way (%v* height up)))))))))

(defun %cmd-extrude (host tokens)
  "EXTRUDE: outlines and open curves, after MOde; then the height or RETURN for that of the last time, or Direction and two points, or
Path, after Taper angle and its value."
  (multiple-value-bind (profiles tokens) (%take-solid-profiles host tokens "EXTRUDE")
    (if (null profiles)
        tokens
        (let ((taper 0.0d0) (way nil) (height nil))
          (with-solid-input (tokens)
            (loop while (option "t" "taper") do (setf taper (given (%command-token-angle (first tokens)))))
            (cond ((option "d" "direction") (setf way (two-points)))
                  ((option "p" "path") (setf tokens (funcall '%extrude-by-path host tokens profiles)) (stop))
                  ((%command-option-p (first tokens) "x" "expression")
                   (%command-notice host "EXTRUDE: the option Expression is not supported")
                   (stop))
                  (t (setf height (height '(0.0d0 0.0d0 0.0d0) (%last-size host :height "EXTRUDE")))))
            ;; measured: after a direction AutoCAD has the height 1, and BricsCAD the length of it
            (let ((size (cond (height) ((%command-bricscad-p) (%vlen way)) (t 1.0d0))))
              (unless (zerop size) (%keep-size host :height "EXTRUDE" size)))
            (%make-solids host "EXTRUDE" profiles
                          (lambda (entity face)
                            (%extruded-faces face (or way (%way-of-height host entity (rface-normal face) height)) taper))
                          (lambda (profile)
                            (funcall '%extruded-surface host profile
                                     (or way (%way-of-height host (funcall '%surface-profile-entity profile) (funcall '%surface-profile-normal profile) height))
                                     height taper))))))))

(defvar *axis-is-picked* nil "Whether a point for the axis of REVOLVE picks an object: DMREVOLVE.")

(defun %cmd-revolve (host tokens)
  "REVOLVE: outlines and open curves, after MOde; then the axis: two points, Object, X, Y or Z; then the angle, after STart angle and
Reverse, which BricsCAD does not have."
  (multiple-value-bind (profiles tokens) (%take-solid-profiles host tokens "REVOLVE")
    (if (null profiles)
        tokens
        (let* ((frame (%ucs-frame host)) (base (first frame)) (end nil) (axis nil) (start 0.0d0) (turned nil))
          (with-solid-input (tokens)
            (cond ((option "x") (setf axis (second frame)))
                  ((option "y") (setf axis (third frame)))
                  ((option "z") (setf axis (%cross-product (second frame) (third frame))))
                  ((option "o" "object")
                   (multiple-value-bind (entity point rest) (%take-pick host tokens)
                     (unless entity (stop))
                     (setf tokens rest)
                     (let ((data (entity-handle-data entity)))
                       (unless (eq :line (entity-handle-kind entity))
                         (%command-notice host "REVOLVE: the axis can be a LINE only")
                         (stop))
                       ;; from the end nearer to the pick to the other one
                       (let ((from (%3d (%group data 10))) (to (%3d (%group data 11))))
                         (when (and point (< (%vlen (%v- (%3d point) to)) (%vlen (%v- (%3d point) from)))) (rotatef from to))
                         (setf base from end to axis (%v- to from))))))
                  ((and *axis-is-picked* (not (option "2" "2points" "")))
                   ;; along the object, or its side, whichever end is the nearer one
                   (loop
                     (multiple-value-bind (entity point rest) (%take-pick host tokens)
                       (setf tokens (cond (entity rest) (tokens (rest tokens)) (t (stop))))
                       (let ((way (and entity (%direction-of-pick host entity point))))
                         (when (and way (or point (eq :line (entity-handle-kind entity))))
                           (setf base (%3d (or point (%group (entity-handle-data entity) 10))) axis way)
                           (return))))))
                  (t (setf base (point) end (point) axis (%v- end base))))
            (when (zerop (%vlen axis)) (stop))
            (flet ((report (what) (clautolisp.autolisp-runtime:report-vendor-divergence
                                   "solid" "COMMAND" (format nil "the option ~A of REVOLVE" what) "there" "refused")))
              (loop (cond ((option "st" "start") (report "STart angle")
                           (unless (%command-bricscad-p) (setf start (given (%command-token-angle (first tokens))))))
                          ((option "r" "reverse") (report "Reverse")
                           (unless (%command-bricscad-p) (setf turned (not turned))))
                          (t (return)))))
            (let ((angle (if (equal "" (first tokens)) (progn (pop tokens) +turn+) (given (%command-token-angle (first tokens))))))
              (when (zerop angle) (%refuse-solid host "REVOLVE" 0) (stop))
              (%make-solids host "REVOLVE" profiles
                            (lambda (entity face)
                              (declare (ignore entity))
                              (%revolved-faces face base axis (if turned (- angle) angle) start))
                            (lambda (profile) (funcall '%revolved-surface host profile base (or end base) axis angle start turned)))))))))

(define-cador-command "BOX" '%cmd-box)
(define-cador-command "WEDGE" '%cmd-wedge)
(define-cador-command "CYLINDER" '%cmd-cylinder)
(define-cador-command "CONE" '%cmd-cone)
(define-cador-command "SPHERE" '%cmd-sphere)
(define-cador-command "TORUS" '%cmd-torus)
(define-cador-command "PYRAMID" '%cmd-pyramid)
(define-cador-command "EXTRUDE" '%cmd-extrude)
(define-cador-command "REVOLVE" '%cmd-revolve)

;;; --- ActiveX ------------------------------------------------------------------------------------------------------

(defun %create-solid (host owner method faces) (%create-entity host owner (%solid-data host faces) method))

(defun %solid-size (value method)
  (let ((number (%number-argument value method)))
    ;; both products: a wedge as large as its sizes without their signs (probe-odd-method-arguments-2.lsp, 2026-12-30)
    (when (string= method "AddWedge") (setf number (abs number)))
    (unless (plusp number)
      (clautolisp.autolisp-runtime:report-vendor-divergence "solid" method "an error for a size of 0 or less" "the same" "a solid with nothing in it")
      (%automation-error "Automation Error. Out of range"))
    number))

(defmacro define-solid-method (name lisp-name (point &rest sizes) &body faces)
  "The method NAME that makes the solid of FACES at POINT with SIZES."
  `(defun ,lisp-name (host owner ,point ,@sizes)
     (let ((,point (%point-argument ,point ,name)) ,@(loop for size in sizes collect `(,size (%solid-size ,size ,name))))
       (%create-solid host owner ,name (progn ,@faces)))))

(defun %down (point height) (%v- point (list 0.0d0 0.0d0 (/ height 2))))

(define-solid-method "AddBox" %add-box (centre length width height)
  (let ((half (%v* 1/2 (list length width height)))) (%box-faces (%v- centre half) (%v+ centre half))))
(define-solid-method "AddWedge" %add-wedge (centre length width height)
  (let* ((half (%v* 1/2 (list length width height))) (from (%v- centre half)) (to (%v+ centre half)))
    (%wedge-faces (subseq from 0 2) (subseq to 0 2) (third from) (third to))))
(define-solid-method "AddCylinder" %add-cylinder (centre radius height)
  (%cone-faces (%down centre height) (list radius 0.0d0 0.0d0) 1.0d0 *z-axis* height 1.0d0))
(define-solid-method "AddCone" %add-cone (centre radius height)
  (%cone-faces (%down centre height) (list radius 0.0d0 0.0d0) 1.0d0 *z-axis* height 0.0d0))
(define-solid-method "AddSphere" %add-sphere (centre radius) (%round-face centre *z-axis* *x-axis* 0.0d0 radius))
(define-solid-method "AddTorus" %add-torus (centre radius tube) (%round-face centre *z-axis* *x-axis* radius tube))

(defun %elliptic-faces (centre major minor height top)
  ;; the sizes are those along X and Y
  (let ((along (<= minor major)))
    (%cone-faces (%down centre height) (if along (list major 0.0d0 0.0d0) (list 0.0d0 minor 0.0d0)) (/ (min major minor) (max major minor))
                 *z-axis* height top)))
(define-solid-method "AddEllipticalCylinder" %add-elliptical-cylinder (centre major minor height)
  (%elliptic-faces centre major minor height 1.0d0))
(define-solid-method "AddEllipticalCone" %add-elliptical-cone (centre major minor height)
  (%elliptic-faces centre major minor height 0.0d0))

(defun %profile-argument (host profile method)
  "The faces of the region PROFILE."
  (let* ((handle (ignore-errors (%vla-handle host profile))) (entity (and handle (cador-find-entity-by-handle host handle))))
    (or (and entity (%region-p entity) (%region-faces (entity-handle-data entity) t)) (%invalid-argument method "region"))))

(defun %solid-of-profile (host owner method faces function)
  (multiple-value-bind (made why) (funcall function (first faces))
    (unless made (%automation-error "Automation Error. ~A: ~A" method (%why-no-solid why)))
    (%create-solid host owner method made)))

(defun %add-extruded-solid (host owner profile height taper)
  (let ((height (%number-argument height "AddExtrudedSolid")) (taper (%number-argument taper "AddExtrudedSolid")))
    (%solid-of-profile host owner "AddExtrudedSolid" (%profile-argument host profile "AddExtrudedSolid")
                       (lambda (face) (%extruded-faces face (%v* height (rface-normal face)) taper)))))

(defun %add-revolved-solid (host owner profile point direction angle)
  (let ((point (%point-argument point "AddRevolvedSolid")) (direction (%point-argument direction "AddRevolvedSolid"))
        (angle (%number-argument angle "AddRevolvedSolid")))
    (when (or (zerop angle) (zerop (%vlen direction))) (%invalid-argument "AddRevolvedSolid" "axis or angle"))
    (%solid-of-profile host owner "AddRevolvedSolid" (%profile-argument host profile "AddRevolvedSolid")
                       (lambda (face) (%revolved-faces face point direction angle)))))
