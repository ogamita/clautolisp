(in-package #:clautolisp.cador)

;;;; The command UCS, and the commands in a UCS that is not the world.
;;;; Measured 2026-12-24 on AutoCAD 2022, BricsCAD V25.2 and V27.1:
;;;; probes/sunset/probe-ucs-command.lsp and -2.lsp.
;;;;
;;;; A command that draws makes its entities in the coordinates of the UCS; %COMMAND-ENTITY
;;;; carries them to the world. For the other commands %COMMAND-TOKEN-POINT gives world points,
;;;; and %COMMAND-DIRECTION the world direction of an axis of the UCS.

(defun %ucs-frame (host)
  "(ORIGIN X Y) of the current UCS, in the world."
  (flet ((vector-of (name default) (%3d (or (%sysvar-value host name nil) default))))
    (list (vector-of "UCSORG" '(0 0 0)) (vector-of "UCSXDIR" '(1 0 0)) (vector-of "UCSYDIR" '(0 1 0)))))

(defun %world-frame-p (frame)
  (every (lambda (vector world) (every (lambda (a b) (< (abs (- a b)) 1d-10)) vector world))
         frame '((0 0 0) (1 0 0) (0 1 0))))

(defun %frame-motion (frame)
  "The motion from the coordinates of FRAME to the world."
  (destructuring-bind (origin x y) frame
    (make-motion :target origin
                 :linear (mapcar #'list x y (%cross-product x y)))))

(defun %frame-inverse (frame)
  "The motion from the world to the coordinates of FRAME."
  (destructuring-bind (origin x y) frame
    (make-motion :base origin :linear (list x y (%cross-product x y)))))

(defparameter *drawing-commands*
  '("LINE" "CIRCLE" "TEXT" "-TEXT" "DTEXT" "ATTDEF" "-ATTDEF" "3DFACE" "DONUT" "SOLID" "ARC" "PLINE" "MTEXT" "-MTEXT" "INSERT" "-INSERT" "POINT"
    "RAY" "XLINE" "ELLIPSE" "POLYGON" "RECTANG" "TRACE" "3DPOLY" "SPLINE" "MLINE" "SHAPE" "ADDSELECTED" "REVCLOUD"
    "DIMLINEAR" "DIMROTATED" "DIMALIGNED" "DIMRADIUS" "DIMDIAMETER" "DIMJOGGED" "DIMARC" "DIMCENTER"
    "DIMANGULAR" "DIMORDINATE" "DIMCONTINUE" "DIMBASELINE" "LEADER" "MLEADER"
    "CENTERMARK" "CENTERLINE" "CENTERREASSOCIATE" "UCS" "BOX" "WEDGE" "CYLINDER" "CONE" "SPHERE" "TORUS" "PYRAMID"
    "POLYSOLID" "3D" "AI_BOX" "AI_WEDGE" "AI_PYRAMID" "AI_CONE" "AI_CYLINDER" "AI_SPHERE" "AI_DISH" "AI_DOME" "AI_TORUS" "DISH" "DOME"
    "FITLINE" "FITARC" "DIMLEADER" "MESH")
  "The commands that read points in the UCS and make entities from them alone.")

(defun %call-in-ucs (host name function)
  "Call FUNCTION, the command NAME, with the current UCS and elevation."
  (let* ((frame (%ucs-frame host)) (world (%world-frame-p frame))
         (*command-ucs* (and (not world) frame))
         (*command-draws* (and (member name *drawing-commands* :test #'string-equal) t))
         (*command-elevation* (%num (%sysvar-value host "ELEVATION" 0.0d0)))
         (*command-takes-current-properties* (%command-takes-current-properties name))
         (*command-points* (make-hash-table :test 'eq))
         (start (let ((point (%last-point host)))
                  (if (or world *command-draws*) point (%move-point (%frame-motion frame) point))))
         (*command-last-point* start)
         (*command-first-point* nil)
         (*command-point-before* nil)
         (*command-host* host)
         (*command-start-point* start)
         (*command-later-points* nil)
         (*command-point-differs* nil)
         (*command-keeps-point* (%point-kept name))
         (*command-first-options* *options-taken*)
         (*command-angles* (cons (%num (%sysvar-value host "ANGBASE" 0))
                                 (if (eql 1 (%sysvar-value host "ANGDIR" 0)) -1 1)))
         (*command-drawn* nil)
         (*command-polyline* nil))
    (multiple-value-prog1 (funcall function)
      (%leave-last-point host name start))))

(defun %ucs-turn (normal &optional (motion (and *command-ucs* (%frame-motion *command-ucs*))))
  "The angle of the x axis of the UCS in the plane of NORMAL, that of the UCS or, without MOTION, of an object; 0 in the UCS of the
world."
  (cond ((null motion) 0.0d0)
        ((equal (%3d normal) '(0.0d0 0.0d0 1.0d0)) (mod (plane-turn (%plane-motion motion normal)) (* 2 pi)))
        (t (let ((way (%world->plane (%plane-axes (%vunit (%3d normal))) (second *command-ucs*))))
             (if (< (%vlen (%xy way)) 1d-9) 0.0d0 (mod (atan (second way) (first way)) (* 2 pi)))))))

(defun %entity-in-ucs (host data)
  "The groups DATA, of an entity in the coordinates of the UCS, in the world."
  (let* ((type (%data-type-string data))
         (motion (%frame-motion *command-ucs*))
         (moved (%moved-groups host data motion :polyline *command-polyline*)))
    (when (equalp type "POLYLINE") (setf *command-polyline* data))
    ;; where the x axis of the UCS is, the other way round; AutoCAD has the place of an angle between lines in the plane
    (when (and (search "DIMENSION" (string-upcase type)) (assoc 51 moved))
      (setf moved (%put-group moved 51 (mod (- (%ucs-turn '(0 0 1) motion)) (* 2 pi))))
      (when (and (not (%bricscad-p)) (equal (%dimension-class moved) "AcDb2LineAngularDimension") (%group moved 16))
        (setf moved (%put-group moved 16 (%world->plane (%plane-axes (%vunit (%3d (%group moved 210 '(0 0 1)))))
                                                        (%3d (%group moved 16)))))))
    (if (equalp type "POINT")
        ;; the angle of the x axis of the UCS, the other way round
        (let ((angle (- (plane-turn (%plane-motion motion '(0 0 1))))))
          (%put-group moved 50 (if (%bricscad-p) angle (mod angle (* 2 pi)))))
        moved)))

;;; --- The current UCS ---------------------------------------------------------------------

(defun %install-ucs (host frame &optional (name ""))
  "Make FRAME the current UCS, under NAME."
  (let ((world (%world-frame-p frame)))
    (when world (setf frame '((0.0d0 0.0d0 0.0d0) (1.0d0 0.0d0 0.0d0) (0.0d0 1.0d0 0.0d0))))
    (%last-point-in-new-ucs host (%ucs-frame host) frame world)
    (loop for variable in '("UCSORG" "UCSXDIR" "UCSYDIR")
          for value in frame
          do (host-set-derived-sysvar host variable (copy-list value)))
    (host-set-derived-sysvar host "WORLDUCS" (if world 1 0))
    (host-set-derived-sysvar host "UCSNAME" name)
    ;; the points of this command that follow are in the new one
    (setf *command-ucs* (and (not world) frame))
    (clrhash *command-points*)
    ;; (measured in the model; the documents say that it does nothing in a sheet)
    (when (and (eql 1 (%sysvar-value host "UCSFOLLOW" 0)) (%in-model-space-p host))
      (%look-from-above host frame))))

(defun %change-ucs (host origin x y &optional (name ""))
  "Make ORIGIN, X, Y the current UCS; UCS Previous and VL-UCS-PREVIOUS go back."
  (push-previous-ucs host (append (%ucs-frame host) (list (%getvar-string host "UCSNAME" ""))))
  (%install-ucs host (list origin (%tidy (%vunit x)) (%tidy (%vunit y))) name))

(defun %previous-ucs (host)
  (let ((previous (pop-previous-ucs host)))
    (when previous
      (destructuring-bind (origin x y &optional (name "")) previous
        (%install-ucs host (list origin x y) (if (string= name "*NO NAME*") "" name))))))

(defun %ucs-from-points (host origin x-point y-point)
  "The UCS at ORIGIN, its x axis toward X-POINT, its y axis on the side of Y-POINT."
  (let* ((x (%vunit (%v- x-point origin)))
         (z (%cross-product x (if y-point
                                  (%v- y-point origin)
                                  ;; the y axis stays as near as it can to the old one
                                  (%command-direction '(0 1 0))))))
    (unless (or (zerop (%vlen x)) (zerop (%vlen z)))
      (%change-ucs host origin x (%cross-product (%vunit z) x)))))

(defun %ucs-of-entity (host entity pick)
  "(values ORIGIN X Y) of ENTITY, where BricsCAD looks at the point PICK."
  (let* ((data (entity-handle-data entity))
         (axes (%plane-axes (%vunit (%3d (%group data 210 '(0 0 1))))))
         (type (string-upcase (%data-type-string data)))
         (start (%3d (%group data 10 '(0 0 0))))
         (pick (and pick (%bricscad-p) (%3d pick))))
    (labels ((turned (angle)
               (%v+ (%v* (cos angle) (first axes)) (%v* (sin angle) (second axes))))
             (answer (origin x) (values origin x (%cross-product (third axes) x)))
             (nearer (a b) (if (and pick (< (%vlen (%v- pick b)) (%vlen (%v- pick a)))) b a)))
      (cond
        ((string= type "LINE")
         (let* ((end (%3d (%group data 11 '(0 0 0)))) (from (nearer start end)))
           (answer from (%vunit (%v- (if (eq from start) end start) from)))))
        ((string= type "ARC")
         (let ((centre (%plane->world axes start)) (radius (%num (%group data 40 1))))
           (flet ((end (code) (%v+ centre (%v* radius (turned (%num (%group data code 0)))))))
             (answer centre (%vunit (%v- (nearer (end 50) (end 51)) centre))))))
        ((string= type "CIRCLE")
         (let* ((centre (%plane->world axes start))
                (across (and pick (%world->plane axes (%v- pick centre)))))
           (answer centre (if (and across (< 1d-9 (%vlen (%flat across))))
                              (turned (atan (second across) (first across)))
                              (first axes)))))
        ((string= type "LWPOLYLINE")
         (let* ((height (%num (%group data 38 0)))
                (points (loop for (code . value) in data
                              when (eql code 10)
                                collect (%plane->world axes (list (first value) (second value) height)))))
           (answer (first points)
                   (if (rest points) (%vunit (%v- (second points) (first points))) (first axes)))))
        ((member type '("TEXT" "ATTRIB" "ATTDEF" "INSERT" "SHAPE") :test #'string=)
         (answer (%plane->world axes start) (turned (%num (%group data 50 0)))))
        ;; along the first side, a 3DFACE in the plane of its first, second and last points
        ;; (probe-marked-questions-2.lsp: AutoCAD 2022 and BricsCAD V27)
        ((member type '("SOLID" "TRACE") :test #'string=)
         (let ((from (%plane->world axes start)) (to (%plane->world axes (%3d (%group data 11 '(0 0 0))))))
           (answer from (if (< 1d-9 (%vlen (%v- to from))) (%vunit (%v- to from)) (first axes)))))
        ((string= type "3DFACE")
         (let* ((x (%v- (%3d (%group data 11 start)) start)) (beside (%v- (%3d (%group data 13 start)) start))
                (normal (%cross-product x beside)))
           (if (< 1d-9 (%vlen normal))
               (values start (%vunit x) (%vunit (%cross-product normal x)))
               (answer start (first axes)))))
        ((string= type "MTEXT")
         (let ((along (%3d (%group data 11 '(1 0 0)))))
           (answer start (if (< 1d-9 (%vlen along)) (%vunit along) (first axes)))))
        (t (answer start (first axes)))))))

;;; The names are those of AutoCAD; it writes them in its language.
(defparameter *orthographic-ucss*
  '((("t" "top") "*TOP*" (1 0 0) (0 1 0)) (("b" "bottom") "*BOTTOM*" (-1 0 0) (0 1 0))
    (("f" "fr" "front") "*FRONT*" (1 0 0) (0 0 1)) (("ba" "back") "*BACK*" (-1 0 0) (0 0 1))
    (("l" "left") "*LEFT*" (0 -1 0) (0 0 1)) (("r" "ri" "right") "*RIGHT*" (0 1 0) (0 0 1))))

(defun %ucs-orthographic (host token)
  (let ((row (find-if (lambda (row) (apply #'%command-option-p token (first row)))
                      *orthographic-ucss*)))
    ;; F and R are not enough for BricsCAD
    (when (and row (not (and (%bricscad-p) (%command-option-p token "f" "r"))))
      (destructuring-bind (spellings name x y) row
        (declare (ignore spellings))
        ;; AutoCAD has them of the UCS of UCSBASE
        (let ((base (let ((name (%getvar-string host "UCSBASE" "")))
                      (and (cador-find-table-record host :ucs name) name))))
          (when base
            (%report-drawing-option "UCS orthoGraphic while UCSBASE names a UCS" "goes from that UCS" "goes from the world"))
          (if (and base (not (%bricscad-p)))
              (multiple-value-bind (origin base-x base-y) (%ucs-axes host base)
                (let ((motion (%frame-motion (list (%3d origin) (%3d base-x) (%3d base-y)))))
                  (%change-ucs host (%3d origin) (%move-vector motion (%3d x)) (%move-vector motion (%3d y)) name)))
              (%change-ucs host (list 0.0d0 0.0d0 0.0d0) (%3d x) (%3d y) (if (%bricscad-p) "" name))))))))

;;; --- The command ---------------------------------------------------------------------------

(defun %save-ucs (host name)
  (destructuring-bind (origin x y) (%ucs-frame host)
    (when (cador-find-table-record host :ucs name)
      (remhash name (cador-table host :ucs)))
    (%add-record host :ucs name (list (cons 70 0) (cons 10 origin) (cons 11 x) (cons 12 y)
                                      (cons 79 0) (cons 146 0.0d0)))
    (host-set-derived-sysvar host "UCSNAME" name)))

(defun %restore-ucs (host name)
  (let ((record (cador-find-table-record host :ucs name)))
    (if record
        (multiple-value-bind (origin x y) (%ucs-axes host name)
          (%change-ucs host (%3d origin) (%3d x) (%3d y) (symbol-table-record-name record)))
        (%command-notice host "UCS: there is no UCS named ~A" name))))

(defun %delete-ucs (host name)
  (let ((record (cador-find-table-record host :ucs name)))
    (when record
      (%delete-record host (%record-object host :ucs (symbol-table-record-name record)))
      (when (string-equal name (%getvar-string host "UCSNAME" ""))
        (host-set-derived-sysvar host "UCSNAME" "")))))

(defun %cmd-ucs (host tokens)
  "UCS: Apply (nothing to do), World, Origin (Move), X, Y, Z, 3point, ZAxis, OBject (Entity), View, Previous, orthoGraphic,
NAmed, Save, Restore, Delete, or points: the origin, one on the x axis, one beside it."
  (destructuring-bind (origin x y) (%ucs-frame host)
    (let ((z (%cross-product x y)) (token (first tokens)))
      (labels ((option-p (&rest names) (apply #'%command-option-p token names))
               ;; the points are in the UCS there is when they are read
               (world (token)
                 (let ((point (%command-token-point token)))
                   (and point
                        (if *command-ucs* (%move-point (%frame-motion *command-ucs*) point) point))))
               (turn (axis)
                 (let* ((given (first tokens)) (from (world given)) (to (and from (world (second tokens))))
                        (angle (cond ((%command-token-number given))
                                     ((and from to)
                                      (let ((d (%world->plane (list x y z) (%v- to from))))
                                        (setf tokens (rest tokens))
                                        (* (atan (second d) (first d)) (/ 180 pi))))
                                     ((equal given "") 90.0d0))))
                   (when angle
                     (pop tokens)
                     (let ((motion (%rotation '(0 0 0) axis (* angle (/ pi 180)))))
                       (%change-ucs host origin (%move-vector motion x) (%move-vector motion y))))))
               (name () (let ((name (%plain-string-token (first tokens)))) (when name (pop tokens)) name))
               (along-z (at normal)
                 (let ((axes (%plane-axes (%vunit normal))))
                   (%change-ucs host at (first axes) (second axes)))))
        (cond
          ((null tokens))
          ((world token)
           (let ((at (world token)))
             (pop tokens)
             (cond ((world (first tokens))
                    ;; the point on the x axis is already in the UCS at the new origin
                    (let* ((before *command-ucs*)
                           (*command-ucs* (list at x y))
                           (on-x (progn (clrhash *command-points*) (world (pop tokens))))
                           (beside (world (first tokens))))
                      (if beside (pop tokens) (when (equal (first tokens) "") (pop tokens)))
                      (let ((*command-ucs* before))
                        (%ucs-from-points host at on-x beside))))
                   (t (when (equal (first tokens) "") (pop tokens))
                      (%change-ucs host at x y)))))
          (t
           (pop tokens)
           (cond
             ((or (equal token "") (option-p "w" "world"))
              (%change-ucs host (list 0.0d0 0.0d0 0.0d0) (list 1.0d0 0.0d0 0.0d0) (list 0.0d0 1.0d0 0.0d0))
              (host-set-derived-sysvar host "ELEVATION" 0.0d0))
             ((option-p "o" "origin" "m" "move")
              (let ((at (world (first tokens))))
                (when at (pop tokens) (%change-ucs host at x y))))
             ;; the old option New is still there: an origin, or one of the other ways
             ((option-p "n" "new")
              (let ((at (world (first tokens))))
                (cond (at (pop tokens) (%change-ucs host at x y))
                      ((equal (first tokens) "") (pop tokens))
                      (tokens (setf tokens (%cmd-ucs host tokens))))))
             ((option-p "x") (turn x))
             ((option-p "y") (turn y))
             ((option-p "z") (turn z))
             ((option-p "3" "3point")
              (let ((points (mapcar #'world (list (first tokens) (second tokens) (third tokens)))))
                (when (every #'identity points)
                  (setf tokens (cdddr tokens))
                  (apply #'%ucs-from-points host points))))
             ((option-p "za" "zaxis")
              (let ((at (world (first tokens))) (toward (world (second tokens))))
                (when (and at toward)
                  (setf tokens (cddr tokens))
                  (unless (zerop (%vlen (%v- toward at))) (along-z at (%v- toward at))))))
             ((option-p "ob" "object" "e" "entity")
              (multiple-value-bind (entities rest) (%command-selection host (list (first tokens)) :groups nil)
                (declare (ignore rest))
                (when entities
                  (let ((pick (when (%entsel-token-p (first tokens)) (second (first tokens)))))
                    (pop tokens)
                    (multiple-value-call #'%change-ucs host
                      (%ucs-of-entity host (first entities) pick))))))
             ((option-p "v" "view")
              (let ((axes (%plane-axes (%vunit (%3d (host-getvar host "VIEWDIR"))))))
                (%change-ucs host origin (first axes) (second axes))))
             ((option-p "p" "previous") (%previous-ucs host))
             ;; the model has one viewport here, which has the current UCS
             ((option-p "a" "apply") (when tokens (pop tokens)))
             ((option-p "g" "orthographic") (%ucs-orthographic host (pop tokens)))
             (t
              (when (option-p "na" "named") (setf token (pop tokens)))
              (let ((action (cond ((option-p "s" "save") #'%save-ucs)
                                  ((option-p "r" "restore") #'%restore-ucs)
                                  ((option-p "d" "delete" "del") #'%delete-ucs))))
                (cond
                    (action (let ((name (name))) (when name (funcall action host name))))
                    ((option-p "?") (funcall '%list-coordinate-systems host (%text-token (pop tokens))))
                    (t (%command-notice host "UCS: the option ~A is not there" token))))))))
        tokens))))

(define-cador-command "UCS" '%cmd-ucs)
