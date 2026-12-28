;;;; command-swept-surfaces.lisp -- the surfaces that EXTRUDE, REVOLVE and SWEEP make of open curves, and of closed ones in the mode
;;;; SUrface.
;;;;
;;;; Measured on AutoCAD 2022, BricsCAD V25 and V27: probes/sunset/probe-swept-surfaces.lsp, -2 and -3.

(in-package #:clautolisp.cador)

(defstruct (surface-profile (:conc-name %surface-profile-))
  "What a surface is made of: the ENTITY, the LOOPS of its edges in the world, whether they are CLOSED, their NORMAL, and the GROUPS
that the surface keeps of it."
  entity loops closed normal groups)

(defun %line-profile-way (way)
  "Where EXTRUDE takes a line that goes along WAY."
  (destructuring-bind (x y z) way
    (flet ((none (a) (< (abs a) 1d-9)))
      (cond ((none z) *z-axis*) ((none x) *x-axis*) ((none y) (list 0.0d0 1.0d0 0.0d0)) (t (%vunit (%v- *z-axis* (%v* z way))))))))

(defun %one-line (profile)
  "The edge of a PROFILE that is a single line."
  (let ((edges (first (%surface-profile-loops profile))))
    (and (null (rest edges)) (%straight-p (first edges)) (first edges))))

(defun %curve-profile-groups (entity edges closed normal)
  "The groups that a surface keeps of the curve ENTITY."
  (case (entity-handle-kind entity)
    ((:line :arc :circle) (%profile-of-curve entity (first edges) (%vunit (%3d (or (%group (entity-handle-data entity) 210) *z-axis*)))))
    (:lwpolyline (%profile-of-polyline entity closed))
    (:spline (if (rest edges) (%profile-of-chain edges closed '(0.0d0 0.0d0 0.0d0) normal) (%spline-profile (redge-curve (first edges)) entity)))
    (t (%profile-of-chain edges closed '(0.0d0 0.0d0 0.0d0) normal))))

(defun %surface-profiles (host entity closed-too)
  "The SURFACE-PROFILEs of ENTITY, one for each face of a region; NIL when there are none. Closed ones only with CLOSED-TOO."
  (let ((*profile-keeps-thickness* nil))
   (case (entity-handle-kind entity)
    (:region
     (when closed-too
       (loop for face in (%region-faces (entity-handle-data entity) t)
             collect (make-surface-profile
                      :entity entity :loops (rface-loops face) :closed t :normal (rface-normal face)
                      :groups (%profile-of-chain (first (rface-loops face)) t '(0.0d0 0.0d0 0.0d0) (rface-normal face))))))
    ((:line :arc :circle :ellipse :lwpolyline :polyline :spline)
     (let ((outline (%outline-of host entity :splines t)))
       (when (and outline (or closed-too (not (outline-closed outline))))
         (let ((edges (outline-edges outline)))
           (list (make-surface-profile
                  :entity entity :loops (list edges) :closed (outline-closed outline)
                  :normal (if (eq :line (entity-handle-kind entity)) (%line-profile-way (%redge-direction (first edges) 0)) (outline-normal outline))
                  :groups (%curve-profile-groups entity edges (outline-closed outline) (outline-normal outline)))))))))))

;;; Measured: the front of a surface is at the outside of the first arc that it was made with; that of one of straight lines is where the
;;; way along the profile crossed with the way that the profile goes points. That of a line along a path with arcs is to the path's front, or
;;; at its right when the line stands on it.
(defun %sheet-fronted (faces kinds &optional up)
  "FACES, all turned around when the first of KINDS among them has its front inside, or, when there is none, the first has it against UP."
  (let ((round (find-if (lambda (face) (member (sface-kind face) kinds)) faces)))
    (if (cond (round (minusp (%face-outward round)))
              ((and up faces (eq :plane (sface-kind (first faces)))) (< (%dot-product up (sface-axis (first faces))) -1d-9)))
        (mapcar #'%face-from-behind faces)
        faces)))

;;; --- EXTRUDE ------------------------------------------------------------------------------------------------------------

;;; Measured (probe-taper-of-open-curves, probe-extrude-which-way): BricsCAD moves an open curve to its left. AutoCAD moves it to the side where
;;; the area between it and the line from its end to its beginning is, but a spline that crosses that line to its left.
(defun %area-at-the-right-p (edges normal)
  "Whether AutoCAD moves the open curve of EDGES to its right for a taper, seen from NORMAL."
  (let* ((from (redge-from (first edges))) (chord (%v- (redge-to (first (last edges))) from))
         (points (loop for edge in edges
                       append (loop with count = (if (%straight-p edge) 1 64) for i from 1 to count collect (%v- (%redge-at edge (/ i count)) from))))
         (area (loop for (one other) on points while other sum (%dot-product normal (%cross-product one other))))
         (sides (loop for point in points collect (%dot-product normal (%cross-product chord point)))) (small (* 1d-9 (+ 1 (abs area)))))
    (and (< area (- small))
         (not (and (null (rest edges)) (redge-curve (first edges)) (some (lambda (side) (< small side)) sides) (some (lambda (side) (< side (- small))) sides))))))

(defun %extruded-surface (host profile way height taper)
  "The data of the EXTRUDEDSURFACE of PROFILE along WAY, or by HEIGHT when there is none, or NIL and why not."
  (let* ((normal (%surface-profile-normal profile)) (way (or way (%v* height normal))) (line (%one-line profile))
         (closed (%surface-profile-closed profile)) (loops (%surface-profile-loops profile)))
    (when line
      ;; its plane is any that has it
      (let* ((along (%redge-direction line 0)) (across (%v- way (%v* (%dot-product way along) along))))
        (when (< (%vlen across) 1d-9) (return-from %extruded-surface (values nil :flat)))
        (when (< (abs (%dot-product way normal)) 1d-9)
          ;; measured: AutoCAD wants no direction in the plane of the line
          (clautolisp.autolisp-runtime:report-vendor-divergence
           "solid" "COMMAND" "EXTRUDE of a line with a direction in its plane" "nothing" "a surface")
          (unless (%command-bricscad-p) (return-from %extruded-surface (values nil :flat)))
          (setf normal (%vunit across)))))
    (multiple-value-bind (faces why)
        (%extruded-faces (make-region-face :normal normal :loops loops) way
                         (cond ((or closed line (zerop taper) (not (%area-at-the-right-p (first loops) normal))) taper)
                               (t (unless (%input-ended-early-p)
                                    (clautolisp.autolisp-runtime:report-vendor-divergence
                                     "solid" "COMMAND" "EXTRUDE with a taper of an open curve that turns to the right" "to its right" "to its left"))
                                  (if (%command-bricscad-p) taper (- taper))))
                         (not closed))
      (if (null faces)
          (values nil why)
          (%surface-data host "EXTRUDEDSURFACE" (let ((sides (reverse (cond (closed (butlast faces 2))
                                                                                       (line (%sheet-fronted (butlast faces 2) '() (%cross-product (%redge-direction line 0) way)))
                                                                                       (t (%sheet-fronted (butlast faces 2) '(:cone)))))))
                                                    (if (and closed (%bricscad-p)) (append (rest sides) (list (first sides))) sides))
                         (%extruded-groups (%surface-profile-groups profile) way (%middle-of-edges (first loops) closed) closed
                                           (%axes-of-profile (%surface-profile-entity profile) (first loops) normal)
                                           (if (and (%bricscad-p) (minusp (%dot-product way normal))) (- taper) taper)))))))

;;; --- REVOLVE ------------------------------------------------------------------------------------------------------------

(defun %middle-along (loops base along)
  "How far from BASE on the way ALONG the middle between the ends of LOOPS is."
  (let ((heights (loop for loop in loops
                       append (loop for edge in loop
                                    append (loop with count = (if (%straight-p edge) 1 64) for i to count
                                                 collect (%dot-product along (%v- (%redge-at edge (/ i count)) base)))
                                    ;; where a circle turns round
                                    when (redge-centre edge)
                                      append (let ((angle (atan (%dot-product along (%redge-minor edge)) (%dot-product along (redge-major edge)))))
                                               (loop for at in (list angle (+ angle (/ +turn+ 2)))
                                                     when (or (%whole-redge-p edge) (< (mod (- at (redge-start edge)) +turn+) (redge-sweep edge)))
                                                       collect (%dot-product along (%v- (%redge-on edge at) base))))))))
    ;; measured: 3 for a spline whose control points are from -2 to 8; that of an open one was near to it
    (let ((controls (loop for loop in loops append (loop for edge in loop when (redge-curve edge)
                                                           append (loop for point in (nth-value 2 (%curve-spline (redge-curve edge))) collect (%dot-product along (%v- point base)))))))
      (/ (+ (reduce #'min (append controls heights)) (reduce #'max (append controls heights))) 2))))

(defun %revolved-groups (groups point along angle start)
  (append (list (cons 100 "AcDbRevolvedSurface")) groups
          (list (cons 10 point) (cons 11 along) (cons 40 angle) (cons 41 start)) (%surface-matrix 42)
          (list (cons 43 0.0d0) (cons 44 0.0d0) (cons 45 0.0d0) (cons 46 0.0d0) (cons 290 0) (cons 291 0))))

(defun %revolved-surface (host profile base end axis angle start turned)
  "The data of the REVOLVEDSURFACE of PROFILE about the AXIS through BASE, whose other point is END, or NIL and why not."
  (let* ((along (%vunit axis)) (line (%one-line profile)) (loops (%surface-profile-loops profile))
         (normal (if line
                     (let ((across (%cross-product along (%redge-direction line 0))))
                       (if (< (%vlen across) 1d-9) (%cross-product along (%v- (redge-from line) base)) across))
                     (%surface-profile-normal profile)))
         (open (not (%surface-profile-closed profile))) (first (first (first loops)))
         (way (%v* (if (minusp (if turned (- angle) angle)) -1 1) (%cross-product along (%v- (%redge-at first 1/2) base))))
         (normal (if (and open (minusp (%dot-product way normal))) (%v* -1 normal) normal)))
    (when (< (%vlen normal) 1d-9) (return-from %revolved-surface (values nil :plane)))
    (multiple-value-bind (faces why)
        (%revolved-faces (make-region-face :normal (%vunit normal) :loops loops) base axis (if turned (- angle) angle) start)
      (if (null faces)
          (values nil why)
          (let ((groups (%surface-profile-groups profile)))
            (unless (zerop start)
              ;; it is kept where it starts
              (let ((motion (%rotation base axis start)))
                (setf loops (%moved-loops loops motion) groups (%moved-profile groups motion))))
            (%surface-data host "REVOLVEDSURFACE" (let ((sides (if (< (- +turn+ 1d-9) (abs angle)) faces (butlast faces 2))))
                                                               (%joined-in-sheet (if open (%sheet-fronted sides '(:round)) sides)))
                           (%revolved-groups groups
                                             (if (%bricscad-p) end (%v+ base (%v* (%middle-along loops base along) along)))
                                             (let ((along (if (%bricscad-p) axis along))) (if turned (%v* -1 along) along)) angle (if turned (- start) start))))))))

;;; --- SWEEP, and EXTRUDE along a path ------------------------------------------------------------------------------------

(defun %middle-by-count (edges)
  "The point of BricsCAD in the middle of EDGES: as many of them on both sides."
  (multiple-value-bind (at rest) (floor (length edges) 2)
    (%redge-at (nth at edges) (/ rest 2))))

(defun %on-edges-p (point edges)
  (some (lambda (edge)
          (if (redge-curve edge) (< (nth-value 1 (%nearest-part edge point)) 1d-7)
          (if (null (redge-centre edge))
              (let* ((way (%v- (redge-to edge) (redge-from edge))) (part (/ (%dot-product way (%v- point (redge-from edge))) (%dot-product way way))))
                (and (<= -1d-9 part (+ 1 1d-9)) (< (%vlen (%v- point (%redge-at edge part))) 1d-7)))
              (let* ((out (%v- point (redge-centre edge))) (size (%dot-product (redge-major edge) (redge-major edge)))
                     (angle (atan (/ (%dot-product out (%redge-minor edge)) size (redge-ratio edge)) (/ (%dot-product out (redge-major edge)) size)))
                     (from (mod (- angle (redge-start edge)) +turn+)))
                (and (< (%vlen (%v- point (%redge-on edge angle))) 1d-7)
                     (or (%whole-redge-p edge) (< from (+ (redge-sweep edge) 1d-9)) (< (- +turn+ 1d-9) from)))))))
        edges))

(defun %autocad-line-frames (along way)
  "The frames of a line that goes ALONG: one that is square to the WAY of the path stays as it is, any other lies down across it."
  (if (< (abs (%dot-product along way)) 1d-9)
      (let ((frame (list along (%cross-product way along) way))) (values frame frame))
      (let* ((across (%v- way (%v* (%dot-product way along) along)))
             (normal (if (< 1d-9 (%vlen across)) (%vunit across) (%line-profile-way along)))
             (level (%cross-product *z-axis* (%onwards way))) (x (if (< (%vlen level) 1d-9) *x-axis* (%vunit level)))
             (x (if (< (%dot-product x along) -1d-9) (%v* -1 x) x)))
        (values (list along (%cross-product normal along) normal) (list x (%cross-product way x) way)))))

(defun %bricscad-line-frames (along way)
  "The frames of a line that goes ALONG: what is level of it goes across the WAY of the path, what climbs goes up; one along the x axis
turns round."
  (let* ((level (%v- along (%v* (%dot-product along *z-axis*) *z-axis*)))
         (x (cond ((< (%vlen level) 1d-9) *x-axis*) (t (%vunit level)))))
    (destructuring-bind (u v) (%profile-axes way t)
      (when (< (%vlen (%v- along *x-axis*)) 1d-9) (setf u (%v* -1 u) v (%v* -1 v)))
      (values (list x *z-axis* (%cross-product x *z-axis*)) (list u v (%cross-product u v))))))

(defun %sweep-frames (profile way &key on aligned back)
  "(values OWN THERE): three directions of PROFILE, and where the path goes along WAY those that they become. ON says that the path begins on
the profile: BricsCAD then turns a flat one only as far as it must. BACK: AutoCAD looks from the other side."
  (let ((line (%one-line profile)))
    (cond ((and line (or on (not aligned))) (%autocad-line-frames (%redge-direction line 0) way))
          ((and on (null line))
           (let* ((normal (%surface-profile-normal profile)) (normal (if (minusp (%dot-product normal way)) (%v* -1 normal) normal))
                  (axis (%cross-product normal way)) (own (%plane-axes normal)))
             (values own (if (< (%vlen axis) 1d-9)
                             own
                             (let ((turn (%rotation '(0.0d0 0.0d0 0.0d0) axis (atan (%vlen axis) (%dot-product normal way)))))
                               (mapcar (lambda (vector) (%move-vector turn vector)) own))))))
          ((null line)
           (destructuring-bind (u v) (%profile-axes (if back (%v* -1 way) way))
             (values (%plane-axes (%surface-profile-normal profile)) (list u v (%cross-product u v)))))
          ((%command-bricscad-p) (%bricscad-line-frames (%redge-direction line 0) way))
          (t (%autocad-line-frames (%redge-direction line 0) way)))))

(defun %path-axes (way line)
  "The axes that BricsCAD writes where a path goes along WAY; LINE is the edge that goes along it, if it is only one."
  (if line
      (%autocad-line-frames (%redge-direction line 0) way)
      (destructuring-bind (u v) (%profile-axes way) (list u v (%cross-product u v)))))

(defun %path-groups (host entity edges closed)
  "The groups of the path ENTITY; EDGES are given when it is elsewhere than the entity."
  (let ((groups (if edges
                    (%profile-of-chain edges closed '(0.0d0 0.0d0 0.0d0) *z-axis*)
                    (%curve-profile-groups entity (or (%path-edges host entity) (funcall '%edges-of-curve-in-space host entity)) closed *z-axis*))))
    (cons (cons 91 (cdr (first groups))) (rest groups))))

(defun %swept-groups (groups path middle own start there &key extrude at-path aligned)
  "The groups of a SWEPTSURFACE after those of every surface: GROUPS of the profile, where it is on the path, and PATH; the profile had its
MIDDLE and its axes OWN, and goes to START and the axes THERE."
  (let ((bricscad (%bricscad-p)))
    (append (list (cons 100 "AcDbSweptSurface")) groups path (%surface-matrix 40) (%surface-matrix 41)
            (list (cons 42 0.0d0) (cons 43 0.0d0) (cons 44 0.0d0) (cons 45 *sweep-twist*)) (if (and bricscad (= 1 *sweep-scale*)) '() (list (cons 48 *sweep-scale*)))
            (list (cons 49 0.0d0)) (%surface-matrix 46 middle own) (%surface-matrix 47 start there)
            (list (cons 290 0) (cons 70 (cond (bricscad 0) (extrude 3) (aligned 1) (t 2))) (cons 71 (if (and bricscad extrude) 1 2))
                  (cons 292 (if (and *path-axis* (not bricscad)) 0 1)) (cons 293 0) (cons 294 (if (if bricscad (not extrude) at-path) 1 0)) (cons 295 1) (cons 296 1)
                  (cons 11 (list 0.0d0 0.0d0 0.0d0))))))

(defun %surface-along (host profile path edges closed &key extrude base picked (aligned t))
  "The data of the SWEPTSURFACE of PROFILE along EDGES, those of the entity PATH, or NIL and why not. EXTRUDE leaves the profile where it is;
BASE is the point of it that goes on the path, ALIGNED whether it turns to it, and PICKED where the path was picked."
  (let* ((*profile-keeps-thickness* nil) (loops (%surface-profile-loops profile)) (first (first loops)) (open (not (%surface-profile-closed profile))) (bricscad (%command-bricscad-p))
         (face (make-region-face :normal (%surface-profile-normal profile) :loops loops))
         (middle (cond (base) ((not open) (%profile-centre (%surface-profile-entity profile) face :along extrude))
                       ((and bricscad (not extrude)) (%middle-by-count first)) (t (%middle-of-edges first nil))))
         (edges (cond (extrude (%path-from edges closed middle)) (bricscad edges) (t (%path-from-pick edges closed picked))))
         (start (redge-from (first edges))) (way (%redge-direction (first edges) 0)) (line (%one-line profile))
         ;; BricsCAD does that for a line only when it is square to a path that is not upright, and turns the others
         (on-bricscad (and bricscad (not extrude) aligned (null base) (if open (%on-edges-p start first) (%in-outline-box-p face start))
                           (if line
                               (and (< (abs (%dot-product way (%redge-direction line 0))) 1d-9) (< 1d-9 (%vlen (%cross-product way *z-axis*))))
                               (< 1d-9 (abs (%dot-product way (%surface-profile-normal profile)))))))
         ;; AutoCAD leaves a profile where it is when the path begins on it
         (on (and (not bricscad) (null base) (if open (%on-edges-p start first) (%in-outline-box-p face start))
                   ;; but for one that goes in its plane
                   (< 1d-9 (if (%one-line profile)
                               (%vlen (%cross-product way (%redge-direction (first first) 0)))
                               (abs (%dot-product way (%surface-profile-normal profile)))))))
         (at-path (or on base (< (%vlen (%v- start middle)) 1d-9)))
         (middle (if (or on on-bricscad) start middle)) (shift '(0.0d0 0.0d0 0.0d0)))
    (when (and open (not extrude))
      (clautolisp.autolisp-runtime:report-vendor-divergence
       "solid" "COMMAND" "the place of an open curve on the path of SWEEP" "its middle, or where it is when the path begins on it"
       "its middle by the count of its edges, turned by where the path goes"))
    (multiple-value-bind (own there) (%sweep-frames profile way :on on-bricscad :aligned aligned :back (and (not bricscad) (%closed-curve-p edges)))
      (cond (extrude
             (unless (%in-outline-box-p face start)
               (setf shift (%v- start middle)
                     edges (mapcar (lambda (edge) (%mapped-redge edge (lambda (p) (%v- p shift)) #'identity)) edges)))
             (setf own (if (or bricscad (not (%one-line profile))) *identity-rows* own) there own))
            ((not aligned) (setf there own)))
      (flet ((placed (point) (%v+ (if extrude middle start) (%plane->world there (%world->plane own (%v- point middle)))))
             (turned (vector) (%plane->world there (%world->plane own vector))))
        (let* ((turns (plusp (%dot-product (%cross-product (first own) (second own)) (third own))))
               (turns (eq turns (plusp (%dot-product (%cross-product (first there) (second there)) (third there)))))
               (loops (mapcar (lambda (loop) (mapcar (lambda (edge) (%mapped-redge edge #'placed #'turned)) loop)) loops))
               (normal (%vunit (turned (if (%one-line profile) (third own) (%surface-profile-normal profile))))))
          (multiple-value-bind (faces why)
              (%faces-along (make-region-face :normal normal :loops (if (or turns open) loops (mapcar #'%reversed-loop loops))) edges closed)
            (if (null faces)
                (values nil why)
                (%surface-data
                 host "SWEPTSURFACE" (let ((sides (if closed faces (butlast faces 2))))
                                       (reverse
                                        (cond ((or closed extrude (not open)) sides)
                                              ((and line (some #'redge-centre edges))
                                               (let* ((up (%3d (%group (entity-handle-data path) 210 (list 0.0d0 0.0d0 1.0d0))))
                                                      (front (%surface-normal (first sides) start)) (high (%dot-product front up)))
                                                 (if (minusp (if (< (abs high) 1d-9) (%dot-product front (%cross-product way up)) high))
                                                     (mapcar #'%face-from-behind sides)
                                                     sides)))
                                              (t (%sheet-fronted sides '(:cone :round))))))
                 (%swept-groups
                  (cond (extrude (%surface-profile-groups profile))
                        ;; BricsCAD writes 90 37, 70 1 for a closed one, a region without its body, which LibreDWG cannot write to a file
                        (t (%profile-of-chain (first loops) (not open) '(0.0d0 0.0d0 0.0d0)
                                              ;; the normal that a line has there
                                              (cond ((null line) normal)
                                                    ((and bricscad aligned (< (%vlen (%cross-product way *z-axis*)) 1d-9)) (list 0.0d0 1.0d0 0.0d0))
                                                    (t *z-axis*)))))
                  (%path-groups host path (and extrude (not bricscad) (plusp (%vlen shift)) edges) closed)
                  ;; measured: AutoCAD has the way that the path came from here
                  (if bricscad middle (%v+ middle shift)) (if (and bricscad aligned (not extrude)) (if on-bricscad (%path-axes way line) there) own)
                  (cond ((not extrude) start) (bricscad start) (t (%v+ start shift)))
                  (if on-bricscad (%path-axes way line) there)
                  :extrude extrude :at-path at-path :aligned aligned)))))))))

;;; --- moved --------------------------------------------------------------------------------------------------------------

(defun %bit-reader (text)
  "A function that takes a kind of field of a DWG file, %BIT-WRITER, and gives the next one of the hexadecimal digits TEXT."
  (let ((at 0))
    (labels ((take (count)
               (let ((value 0))
                 (dotimes (i count value)
                   (setf value (+ (* 2 value) (if (logbitp (- 3 (mod at 4)) (digit-char-p (char text (floor at 4)) 16)) 1 0)))
                   (incf at))))
             (bytes (count) (loop for i below count sum (ash (take 8) (* 8 i))))
             (field (kind)
               (ecase kind
                 (:double (clautolisp.drawing:bits->double (bytes 8)))
                 (:real (ecase (take 2) (0 (field :double)) (1 1.0d0) (2 0.0d0)))
                 (:point (list (field :real) (field :real) (field :real)))
                 (:bit (plusp (take 1)))
                 ((:short :long) (ecase (take 2) (0 (bytes (if (eq kind :short) 2 4))) (1 (take 8)) (2 0) (3 256))))))
      #'field)))

(defun %edges-of-profile (groups)
  "(values EDGES CLOSED NORMAL) of the GROUPS that a surface keeps of a curve, or NIL for a kind that is not known here."
  (let ((type (cdr (first groups)))
        (field (%bit-reader (apply #'concatenate 'string (loop for (code . value) in groups when (eql code 310) collect (%com-string value))))))
    (flet ((field (kind) (funcall field kind)))
      (case type
        (19 (let* ((from (field :point)) (to (field :point))) (values (list (%line-redge from to)) nil (field :point))))
        ((17 18)
         (let* ((centre (field :point)) (radius (field :real)) (normal (field :point)) (start (if (eql type 17) (field :real) 0.0d0))
                (end (if (eql type 17) (field :real) +turn+)) (sweep (if (eql type 17) (mod (- end start) +turn+) +turn+)))
           (values (list (%conic-redge centre (%v* radius (first (%plane-axes normal))) 1.0d0 normal start sweep)) (eql type 18) normal)))
        (36 (let* ((scenario (field :long)) (degree (progn (field :long) (field :long) (field :long))) (rational (field :bit)) (closed (field :bit)))
              (declare (ignore rational))
              (field :bit) (field :real) (field :real)
              (when (eql 1 scenario)
                (let* ((knots (field :long)) (count (field :long)) (weighted (field :bit)) (knots (loop repeat knots collect (field :real)))
                       (controls (loop repeat count collect (let ((point (field :point))) (append point (list (if weighted (field :real) 1.0d0))))))
                       (curves (%scurves-of-form (make-spline-form :degree degree :knots (coerce knots 'vector) :rational weighted
                                                                   :controls (map 'vector (lambda (c) (append (%v* (fourth c) (subseq c 0 3)) (last c))) controls)))))
                  (values (mapcar #'%curve-redge curves) closed
                          (or (%plane-normal-of-points (mapcar (lambda (control) (subseq control 0 3)) controls)) *z-axis*))))))
        (35 (let* ((centre (field :point)) (normal (field :point)) (major (field :point)) (ratio (field :real)) (start (field :real))
                   (sweep (- (field :real) start)))
              (values (list (%conic-redge centre major ratio normal start sweep)) (< (- +turn+ 1d-9) sweep) normal)))
        (77 (let* ((flags (field :short)) (width (when (logbitp 2 flags) (field :real))) (height (if (logbitp 3 flags) (field :real) 0.0d0))
                   (thickness (when (logbitp 1 flags) (field :real))) (normal (if (logbitp 0 flags) (field :point) *z-axis*))
                   (count (field :long)) (bent (if (logbitp 4 flags) (field :long) 0))
                   (points (loop repeat count collect (let ((x (field :double))) (list x (field :double) height))))
                   (bulges (loop repeat bent collect (field :real))) (closed (logbitp 9 flags)) (axes (%plane-axes normal)))
              (declare (ignore width thickness))
              (values (%redges-of-spans (loop for point in points for i from 0 collect (cons point (or (nth i bulges) 0.0d0))) closed axes normal)
                      closed normal)))))))

(defun %moved-profile (groups motion)
  "The GROUPS that a surface keeps of a curve after MOTION; as they are for a kind that is not known here."
  (multiple-value-bind (edges closed normal) (ignore-errors (%edges-of-profile groups))
    (if (null edges)
        groups
        (let ((new (%profile-of-chain (first (%moved-loops (list (if (and (motion-mirrored motion) (or (rest edges) (redge-centre (first edges)))) (%reversed-path edges) edges))
                                                        motion))
                                     closed
                                      '(0.0d0 0.0d0 0.0d0) (%vunit (%move-vector motion normal)))))
          (cons (cons (car (first groups)) (cdr (first new))) (rest new))))))

(defun %with-moved-profile (own motion)
  "OWN, the groups of a surface from its class on, with its profile, and its path if there is one, after MOTION."
  (let ((*profile-keeps-thickness* nil) (out (list (first own))) (rest (rest own)))
    (when (and (eql 90 (car (first rest))) (eql 70 (car (second rest))))
      (setf out (append out (subseq rest 0 2)) rest (nthcdr 2 rest)))
    (loop while (and rest (or (and (eql 90 (car (first rest))) (eql 90 (car (second rest)))) (eql 91 (car (first rest)))))
          do (let ((end (or (position-if-not (lambda (pair) (member (car pair) '(90 310))) rest :start 1) (length rest))))
               (setf out (append out (%moved-profile (subseq rest 0 end) motion)) rest (nthcdr end rest))))
    (append out rest)))

(defun %moved-sweep (data motion)
  "The groups DATA of a REVOLVEDSURFACE or a SWEPTSURFACE after MOTION. Measured: BricsCAD moves what the surface was made of; AutoCAD
does that when the motion mirrors, and else writes only the matrix 42 or 40, the axis, and how the profile of a sweep turned."
  (let* ((new (%moved-body data motion)) (mirrored (motion-mirrored motion)) (bricscad (%bricscad-p)) (revolved (assoc 0 data))
         (revolved (equalp "REVOLVEDSURFACE" (%com-string (cdr revolved))))
         (own (member (if revolved "AcDbRevolvedSurface" "AcDbSweptSurface") new :key (lambda (pair) (and (consp pair) (%com-string (cdr pair))))
                      :test #'equal)))
    (if (or (eq new data) (null own))
        new
        (flet ((matrices (own motion &rest codes)
                 (dolist (code codes own) (setf own (%surface-matrix-moved own code motion))))
               (numbers (vector) (mapcar #'%num vector)))
          (append
           (ldiff new own)
           (if revolved
               (loop for pair in (matrices (if (or bricscad mirrored) (%with-moved-profile own motion) own) motion 42)
                     collect (case (car pair)
                               (10 (cons 10 (numbers (%move-point motion (%3d (cdr pair))))))
                               (11 (let ((way (%move-vector motion (%3d (cdr pair)))))
                                     (cons 11 (numbers (if (and mirrored (not bricscad)) (%v* -1 way) way)))))
                               (t pair)))
               (cond (bricscad (matrices (%with-moved-profile own motion) motion 40 41))
                     (mirrored (matrices (%with-moved-profile own motion) motion 40 41 46 47))
                     (t (let* ((there (loop for pair in own when (eql 47 (car pair)) collect (%num (cdr pair))))
                               (place (if (= 16 (length there)) (list (nth 3 there) (nth 7 there) (nth 11 there)) (list 0.0d0 0.0d0 0.0d0)))
                               (turn (make-motion :linear (motion-linear motion) :base place :target place :scale (motion-scale motion)))
                               (same (< (abs (- 1 (motion-scale motion))) 1d-12))
                               (own (matrices (if same (%with-moved-profile own turn) own) turn 47)))
                          (matrices (if same own (matrices own (%scaling '(0 0 0) (motion-scale motion)) 46)) motion 40))))))))))

;;; --- ActiveX ------------------------------------------------------------------------------------------------------------

(defun %own-group (data class code default)
  "The value of the first group CODE of DATA after the marker CLASS."
  (let ((pair (assoc code (member-if (lambda (pair) (and (consp pair) (equal class (%com-string (cdr pair))))) data))))
    (if pair (cdr pair) default)))

(define-entity-property "SurfaceType" (:revolvedsurface :sweptsurface)
  :get (%al-string (if (eq :revolvedsurface (entity-handle-kind entity)) "Revolve" "Sweep")))
(define-entity-property "Direction" (:extrudedsurface) :get (%wrap-com-point (%way-of-extrusion data)))
(define-entity-property "RevolutionAngle" (:revolvedsurface) :get (%num (%own-group data "AcDbRevolvedSurface" 40 0.0d0)))
(define-entity-property "AxisPosition" (:revolvedsurface) :get (%wrap-com-point (%3d (%own-group data "AcDbRevolvedSurface" 10 '(0 0 0)))))
(define-entity-property "AxisDirection" (:revolvedsurface) :get (%wrap-com-point (%3d (%own-group data "AcDbRevolvedSurface" 11 '(0 0 1)))))
(define-entity-property "ProfileRotation" (:sweptsurface) :get 0.0d0)
(define-entity-property "Twist" (:sweptsurface) :get (%num (%own-group data "AcDbSweptSurface" 45 0.0d0)))
(define-entity-property "Scale" (:sweptsurface) :get (%num (%own-group data "AcDbSweptSurface" 48 1.0d0)))
(define-entity-property "Bank" (:sweptsurface) :get (%com-boolean-out nil))
(define-entity-property "Length" (:sweptsurface)
  :get (let* ((own (member 91 data :key #'car))
              (path (and own (ignore-errors (%edges-of-profile (cons (first own) (loop for pair in (rest own) while (member (car pair) '(90 310))
                                                                                       collect pair)))))))
         (reduce #'+ (mapcar #'%redge-length path))))
