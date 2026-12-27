;;;; command-mesh-objects.lisp -- The 3D objects that are meshes: 3D, AI_BOX, AI_WEDGE, AI_PYRAMID, AI_CONE, AI_CYLINDER, AI_SPHERE,
;;;; AI_DISH, AI_DOME and AI_TORUS; and -BLOCKREPLACE.
;;;;
;;;; They are commands of BricsCAD; AutoCAD 2022 does not have them. Measured on BricsCAD V25 and V27, 2026-12-27:
;;;; probes/sunset/probe-mesh-objects.lsp, -2.lsp and -3.lsp. The order of the vertices and of the faces is the measured one.

(in-package #:clautolisp.cador)

;;; --- The entities ------------------------------------------------------------------------------------------------------

(defun %world-of-ucs (point)
  "POINT, in the UCS of the command, in the world."
  (if *command-ucs* (%move-point (%frame-motion *command-ucs*) point) (copy-list point)))

(defun %draw-grid (host flags rows columns points)
  "The polygon mesh of the POINTS of the UCS, row after row."
  (let ((layer (%current-layer-name host)) (points (mapcar #'%world-of-ucs points)) (*command-draws* nil))
    (%command-entity host (list (cons 0 "POLYLINE") (cons 8 layer) (cons 66 1) (cons 10 (list 0.0d0 0.0d0 0.0d0))
                                (cons 70 flags) (cons 71 rows) (cons 72 columns)))
    (dolist (point points)
      (%command-entity host (list (cons 0 "VERTEX") (cons 8 layer) (cons 10 point) (cons 70 64))))
    (%command-entity host (list (cons 0 "SEQEND") (cons 8 layer)))))

(defun %draw-polyface (host points faces)
  "The polyface mesh with the vertices POINTS of the UCS and FACES, lists of their numbers from 1 on, less than 0 before an
edge that does not show."
  (let ((layer (%current-layer-name host)) (points (mapcar #'%world-of-ucs points)) (*command-draws* nil))
    (%command-entity host (list (cons 0 "POLYLINE") (cons 8 layer) (cons 66 1) (cons 10 (list 0.0d0 0.0d0 0.0d0)) (cons 70 64)
                                (cons 71 (length points)) (cons 72 (length faces))))
    (dolist (point points)
      (%command-entity host (list (cons 0 "VERTEX") (cons 8 layer) (cons 10 point) (cons 70 192))))
    (dolist (face faces)
      (%command-entity host (append (list (cons 0 "VERTEX") (cons 8 layer) (cons 10 (list 0.0d0 0.0d0 0.0d0)) (cons 70 128))
                                    (loop for code from 71 for corner in face collect (cons code corner)))))
    (%command-entity host (list (cons 0 "SEQEND") (cons 8 layer)))))

;;; --- What they ask -------------------------------------------------------------------------------------------------------

(defvar *zero-is-refused* nil "Whether 0 is no size, though RETURN gives one.")

(defun %answer-size (from default &rest options)
  "(values SIZE KEY): a number greater than 0, or a point at this distance of FROM; DEFAULT, when there is one, for RETURN and 0."
  (loop
    (multiple-value-bind (answer key) (apply #'%answer (if from '(:number :point) '(:number)) options)
      (when key (return (values nil key)))
      (when (consp answer) (setf answer (%vlen (%v- answer from))))
      (cond ((and answer (< 0 answer)) (return (%num answer)))
            ((and default (or (null answer) (and (zerop answer) (not *zero-is-refused*)))) (return (%num default)))))))

(defun %answer-radius (center &optional default (*zero-is-refused* nil))
  "A radius, or a diameter after the option Diameter. RETURN for that of the base of a cone or cylinder is 0 (measured), but 0 is
refused there."
  (multiple-value-bind (radius key) (%answer-size center default '(:diameter "d" "diameter"))
    (if key (/ (%answer-size center default) 2) radius)))

(defun %answer-pieces (default least &optional most)
  "A number of segments."
  (loop
    (let ((number (%answer '(:number))))
      (cond ((and (null number) default) (return default))
            ((and number (= number (round number)) (<= least number) (or (null most) (<= number most)))
             (return (round number)))))))

(defun %answer-new-point (&rest before)
  "A point that is not one of BEFORE."
  (loop (let ((point (%answer-point)))
          (unless (find-if (lambda (other) (> 1d-9 (%vlen (%v- point other)))) before) (return point)))))

(defun %answer-start-point ()
  "A point, or the last one for RETURN."
  (let ((last (copy-list *command-last-point*))) (or (%answer '(:point)) (%3d (or last (list 0.0d0 0.0d0 0.0d0))))))

(defun %answer-turn-about (corner)
  "The angle about the z axis at CORNER, in radians: degrees, the way that ANGDIR says but not from ANGBASE, a point, or RETURN for
0."
  (let ((answer (%answer '(:number :point))))
    (cond ((null answer) 0.0d0)
          ((consp answer) (let ((way (%v- answer corner))) (atan (second way) (first way))))
          (t (* (cdr *command-angles*) (%angle-from-degrees answer))))))

;;; --- Box, wedge, pyramid ---------------------------------------------------------------------------------------------------

(defun %turned-corners (corner angle offsets)
  "The points at OFFSETS from CORNER, turned by ANGLE about its z axis."
  (loop for (x y z) in offsets
        collect (%tidy (%v+ corner (list (- (* x (cos angle)) (* y (sin angle))) (+ (* x (sin angle)) (* y (cos angle))) z)))))

(defun %draw-mesh-box (host)
  (let* ((corner (%answer-start-point)) (length (%answer-size corner nil)) (height nil)
         (width (multiple-value-bind (width key) (%answer-size corner nil '(:cube "c" "cube"))
                  (if key (setf height length) width)))
         (height (or height (%answer-size corner nil))) (angle (%answer-turn-about corner)))
    (%draw-polyface host
                    (%turned-corners corner angle
                                     (loop for z in (list 0.0d0 height)
                                           append (list (list 0.0d0 0.0d0 z) (list length 0.0d0 z) (list length width z)
                                                        (list 0.0d0 width z))))
                    '((1 4 3 2) (5 6 7 8) (1 2 6 5) (4 8 7 3) (1 5 8 4) (2 3 7 6)))))

(defun %draw-mesh-wedge (host)
  (let* ((corner (%answer-point)) (length (%answer-size corner nil)) (width (%answer-size corner nil))
         (height (%answer-size corner nil)) (angle (%answer-turn-about corner)))
    (%draw-polyface host
                    (%turned-corners corner angle
                                     (list (list 0.0d0 0.0d0 0.0d0) (list length 0.0d0 0.0d0) (list length width 0.0d0)
                                           (list 0.0d0 width 0.0d0) (list 0.0d0 0.0d0 height) (list 0.0d0 width height)))
                    '((1 4 3 2) (5 2 3 6) (1 5 6 4) (1 2 5) (4 6 3)))))

(defun %draw-mesh-pyramid (host)
  "Three or four points of the base; then the apex, the points of a top, or, over four, the two of a ridge."
  (let* ((one (%answer-point)) (two (%answer-new-point one)) (three (%answer-new-point one two))
         (four (loop (multiple-value-bind (point key) (%answer '(:point) '(:three "t" "tetrahedron"))
                       (when key (return nil))
                       (when (and point (notany (lambda (other) (> 1d-9 (%vlen (%v- point other)))) (list one two three)))
                         (return point)))))
         (base (if four (list one two three four) (list one two three)))
         ;; (bound here: SBCL compiles APPLY of a conditional constant list wrongly)
         (tops (if four '((:top "t" "top" "topsurface") (:ridge "r" "ridge")) '((:top "t" "top" "topsurface")))))
    (multiple-value-bind (apex key)
        (loop (multiple-value-bind (point key) (apply #'%answer '(:point) tops)
                (when (or point key) (return (values point key)))))
      (let ((above (ecase key
                     ((nil) (list apex))
                     (:ridge (let ((start (%answer-point))) (list start (%answer-new-point start))))
                     (:top (loop repeat (length base) collect (apply #'%answer-new-point points) into points
                                 finally (return points))))))
        (%draw-polyface host (append base above)
                        (if four
                            (ecase (length above)
                              (1 '((1 4 -3) (3 2 -1) (1 2 5) (2 3 5) (3 4 5) (4 1 5)))
                              (2 '((1 4 -3) (3 2 -1) (1 2 -6) (6 5 -1) (2 3 6) (3 4 -5) (5 6 -3) (4 1 5)))
                              (4 '((1 4 -3) (3 2 -1) (5 6 -7) (7 8 -5) (1 2 -6) (6 5 -1) (4 8 -7) (7 3 -4) (1 5 -8) (8 4 -1) (2 3 -7)
                                   (7 6 -2))))
                            (ecase (length above)
                              (1 '((1 3 2) (1 2 4) (2 3 4) (3 1 4)))
                              (3 '((1 3 2) (4 5 6) (1 2 -5) (5 4 -1) (2 3 -6) (6 5 -2) (3 1 -4) (4 6 -3))))))))))

;;; --- Cone, cylinder --------------------------------------------------------------------------------------------------------

(defun %draw-mesh-tube (host bottom top count)
  "The mesh between BOTTOM and TOP, each (CENTER A B) of an ellipse, a circle or a point, with COUNT segments."
  (%draw-grid host 48 2 count
              (loop for (center a b) in (list bottom top)
                    append (loop for i below count for angle = (/ (* 2 pi i) count)
                                 collect (%tidy (%v+ center (%v+ (%v* (cos angle) a) (%v* (sin angle) b))))))))

(defun %answer-ellipse ()
  "(CENTER A B): the two ends of an axis, or the center and an end after the option Center; then the length of the other half."
  (multiple-value-bind (first key) (loop (multiple-value-bind (point key) (%answer '(:point) '(:center "c" "center"))
                                           (when (or point key) (return (values point key)))))
    (let* ((center (if key (%answer-point) nil))
           (end (if key (%answer-new-point center) first)))
      (unless key (setf center (%v* 0.5d0 (%v+ first (%answer-new-point first)))))
      (let* ((a (%v- end center)) (other (%answer-size center nil)) (long (%vlen a)))
        (list center a (%v* (/ other long) (list (- (second a)) (first a) 0.0d0)))))))

(defun %circle-about (center radius) (list center (list radius 0.0d0 0.0d0) (list 0.0d0 radius 0.0d0)))

(defun %answer-base-center ()
  (loop (multiple-value-bind (center key) (%answer '(:point) '(:elliptical "e" "elliptical"))
          (when (or center key) (return center)))))

(defun %draw-mesh-cone (host)
  (let ((center (%answer-base-center)) (nowhere (list 0.0d0 0.0d0 0.0d0)))
    (if center
        (let* ((base (%answer-radius center 0 t)) (above (%answer-radius center 0)) (height (%answer-size center nil)))
          (%draw-mesh-tube host (%circle-about center base) (%circle-about (%v+ center (list 0.0d0 0.0d0 height)) above)
                           (%answer-pieces 16 3)))
        (let ((base (%answer-ellipse)))
          (multiple-value-bind (height key) (%answer-size (first base) nil '(:apex "a" "apex"))
            (let ((apex (if key (%answer-point) (%v+ (first base) (list 0.0d0 0.0d0 height)))))
              (%draw-mesh-tube host base (list apex nowhere nowhere) (%answer-pieces 16 3))))))))

(defun %draw-mesh-cylinder (host)
  (let ((center (%answer-base-center)))
    (flet ((over (base height)
             (%draw-mesh-tube host base (cons (%v+ (first base) (list 0.0d0 0.0d0 height)) (rest base)) (%answer-pieces 16 3))))
      (if center
          (let ((radius (%answer-radius center 0 t))) (over (%circle-about center radius) (%answer-size center nil)))
          (let ((base (%answer-ellipse)))
            (multiple-value-bind (height key) (%answer-size (first base) nil '(:center "c" "center"))
              (if key
                  (%draw-mesh-tube host base (cons (%answer-point) (rest base)) (%answer-pieces 16 3))
                  (over base height))))))))

;;; --- Sphere, dish, dome, torus ------------------------------------------------------------------------------------------------

(defun %draw-mesh-ball (host part)
  "PART is :SPHERE, :DISH, the lower half, or :DOME. A meridian goes from a pole, the first one toward -x, the next ones the
usual way round."
  (let* ((center (%answer-point)) (radius (%answer-radius center)) (around (%answer-pieces 16 2))
         (down (%answer-pieces (if (eq part :sphere) 16 8) 2))
         (span (if (eq part :sphere) pi (/ pi 2))) (pole (if (eq part :dish) -1 1)))
    (%draw-grid host 17 around (1+ down)
                (loop for m below around for angle = (+ pi (/ (* 2 pi m) around))
                      append (loop for n to down for way = (/ (* span n) down)
                                   collect (%tidy (%v+ center (%v* radius (list (* (sin way) (cos angle)) (* (sin way) (sin angle))
                                                                                (* pole (cos way)))))))))))

(defun %draw-mesh-torus (host)
  "The radius of the whole goes to the outer side; the body is at most as thick as half of it, else both are asked again. The center is 0,0,0
after RETURN."
  (let* ((center (or (%answer '(:point)) (list 0.0d0 0.0d0 0.0d0))) (whole 0.0d0) (body 0.0d0))
    (loop (setf whole (%answer-radius center) body (%answer-radius center))
          (when (<= (* 2 body) (+ whole 1d-9)) (return)))
    (let* ((around (%answer-pieces 16 2)) (across (%answer-pieces 16 2)) (middle (- whole body)))
      (%draw-grid host 49 around across
                  (loop for m below around for angle = (- (/ (* 2 pi m) around))
                        append (loop for n below across for way = (/ (* 2 pi n) across) for out = (+ middle (* body (cos way)))
                                     collect (%tidy (%v+ center (list (* out (cos angle)) (* out (sin angle))
                                                                      (* body (sin way)))))))))))

;;; --- Mesh, 3D ---------------------------------------------------------------------------------------------------------------

(defun %draw-mesh-of-corners (host)
  "3D Mesh: four corners, and the numbers of vertices along the first and the second side. The mesh is not moved into the UCS:
BricsCAD takes the coordinates for those of the world."
  (let* ((one (%answer-point)) (two (%answer-point)) (three (%answer-point)) (four (%answer-point))
         (rows (%answer-pieces nil 2 256)) (columns (%answer-pieces nil 2 256)))
    (flet ((between (from to i count) (%v+ from (%v* (/ i (float (1- count) 1d0)) (%v- to from)))))
      (let ((*command-ucs* nil))
        (%draw-grid host 16 rows columns
                    (loop for m below rows for from = (between one four m rows) for to = (between two three m rows)
                          append (loop for n below columns collect (%tidy (between from to n columns)))))))))

(defun %draw-mesh-object (host kind)
  (ecase kind
    (:box (%draw-mesh-box host)) (:wedge (%draw-mesh-wedge host)) (:pyramid (%draw-mesh-pyramid host))
    (:cone (%draw-mesh-cone host)) (:cylinder (%draw-mesh-cylinder host)) (:torus (%draw-mesh-torus host))
    ((:sphere :dish :dome) (%draw-mesh-ball host kind)) (:mesh (%draw-mesh-of-corners host))))

(defun %cmd-mesh-object (host tokens kind)
  "What KIND asks for, or 3D first, which kind it is; the mesh. Without an answer there is none."
  (let ((*answers* tokens))
    (catch 'no-more-answers
      (loop until kind
            do (setf kind (nth-value 1 (%answer '() '(:wedge "w" "wedge") '(:pyramid "p" "pyramid") '(:box "b" "box") '(:cone "c" "cone")
                                                '(:cylinder "l" "cylinder") '(:sphere "s" "sphere") '(:dish "di" "dish")
                                                '(:dome "do" "dome") '(:torus "t" "torus") '(:mesh "m" "mesh")))))
      (%draw-mesh-object host kind))
    *answers*))

(defun %cmd-mesh-3d (host tokens) (%cmd-mesh-object host tokens nil))
(defun %cmd-mesh-box (host tokens) (%cmd-mesh-object host tokens :box))
(defun %cmd-mesh-wedge (host tokens) (%cmd-mesh-object host tokens :wedge))
(defun %cmd-mesh-pyramid (host tokens) (%cmd-mesh-object host tokens :pyramid))
(defun %cmd-mesh-cone (host tokens) (%cmd-mesh-object host tokens :cone))
(defun %cmd-mesh-cylinder (host tokens) (%cmd-mesh-object host tokens :cylinder))
(defun %cmd-mesh-sphere (host tokens) (%cmd-mesh-object host tokens :sphere))
(defun %cmd-mesh-dish (host tokens) (%cmd-mesh-object host tokens :dish))
(defun %cmd-mesh-dome (host tokens) (%cmd-mesh-object host tokens :dome))
(defun %cmd-mesh-torus (host tokens) (%cmd-mesh-object host tokens :torus))

(define-cador-command "3D" '%cmd-mesh-3d)
(define-cador-command "AI_BOX" '%cmd-mesh-box)
(define-cador-command "AI_WEDGE" '%cmd-mesh-wedge)
(define-cador-command "AI_PYRAMID" '%cmd-mesh-pyramid)
(define-cador-command "AI_CONE" '%cmd-mesh-cone)
(define-cador-command "AI_CYLINDER" '%cmd-mesh-cylinder)
(define-cador-command "AI_SPHERE" '%cmd-mesh-sphere)
(define-cador-command '("AI_DISH" "DISH") '%cmd-mesh-dish)
(define-cador-command '("AI_DOME" "DOME") '%cmd-mesh-dome)
(define-cador-command "AI_TORUS" '%cmd-mesh-torus)
(define-cador-command "AI_RULESURF" '%cmd-rulesurf)
(define-cador-command "AI_TABSURF" '%cmd-tabsurf)
(define-cador-command "AI_REVSURF" '%cmd-revsurf)
(define-cador-command "AI_EDGESURF" '%cmd-edgesurf)

;;; --- -BLOCKREPLACE ------------------------------------------------------------------------------------------------------------

(defvar *last-replacing-block* nil "The name of the block that the last -BLOCKREPLACE put in.")

(defun %known-block-name (host name) (find name (%block-names host) :test #'string-equal))

(defun %block-uses-p (host name wanted)
  "Whether the block NAME has an insert of WANTED, at any depth."
  (let ((seen '()))
    (labels ((uses-p (name)
               (unless (member name seen :test #'string-equal)
                 (push name seen)
                 (loop for entity in (clautolisp.drawing:block-entities (cador-active-drawing host) name)
                       for inner = (and (eq :insert (entity-handle-kind entity)) (%entity-group-value entity 2))
                       thereis (and inner (or (string-equal inner wanted) (uses-p inner)))))))
      (uses-p name))))

(defun %insert-entity-p (entity) (eq :insert (entity-handle-kind entity)))

(defun %answer-block-name (host usable-p)
  "(values NAME KEY) of a block for which USABLE-P is true: its name, a file, = and a pick, or RETURN, NAME is NIL then; KEY is :OPTIONS
after *. ? lists the blocks."
  (loop
    (let ((token (first *answers*)))
      (when (or (null token) (%note-input-end token)) (setf *answers* '()) (throw 'no-more-answers t))
      (pop *answers*)
      (cond ((equal token "") (return nil))
            ((equal token "*") (return (values nil :options)))
            ((equal token "?")
             (when *answers* (%list-blocks host (or (%text-token (pop *answers*)) "*"))))
            (t (let ((name (cond ((equal token "=") (%entity-group-value (%next-pick host #'%insert-entity-p) 2))
                                 ((not (%text-token token)) nil)
                                 ((%known-block-name host token))
                                 ((or (%file-name-p token) (cador-find-drawing-file token)) (%insert-command-block host token)))))
                 (cond ((null name) (%command-notice host "The block '~A' was not found." token))
                       ((funcall usable-p name) (return name)))))))))

(defun %replace-blocks (host old entities)
  "Ask for the block that comes in place of OLD, everywhere, or of the inserts ENTITIES, and whether to purge what is not used then.
The attributes of an insert stay as they are."
  (flet ((usable-p (name)
           (cond ((and old (string-equal old name)) (%command-notice host "Block names cannot be equal.") nil)
                 ((and old (%block-uses-p host name old))
                  (%command-notice host "Circular reference. '~A' references '~A'." name old) nil)
                 (t t))))
    (let* ((last (and *last-replacing-block* (%known-block-name host *last-replacing-block*)))
           (new (loop (let ((name (or (%answer-block-name host #'usable-p) (and last (usable-p last) last))))
                        (when name (return name)))))
           (purge (%answer-yes-p t)) (gone '()))
      (setf *last-replacing-block* new)
      (flet ((replace-in (entity)
               (let ((name (and (%insert-entity-p entity) (%entity-group-value entity 2))))
                 (when (and name (not (string-equal name new)) (or (null old) (string-equal name old)))
                   (pushnew name gone :test #'string-equal)
                   (%change-entity entity (%put-group (entity-handle-data entity) 2 new))))))
        (if old
            (clautolisp.drawing:map-entities #'replace-in (cador-active-drawing host))
            (mapc #'replace-in entities)))
      (when (and purge gone)
        (%purge-unused host '(:block-record) (lambda (kind name) (declare (ignore kind)) (member name gone :test #'string-equal)))))))

(defun %cmd-blockreplace (host tokens)
  "-BLOCKREPLACE of BricsCAD: a block, the one that takes its place, and whether to purge. After *, by Name or the Selected inserts."
  (let ((*answers* tokens))
    (catch 'no-more-answers
      (loop
        (multiple-value-bind (old key) (%answer-block-name host (constantly t))
          (cond (old (%replace-blocks host old '()) (return))
                ((null key) (return)))
          ;; the options: SIMilar and Keep are for blocks with parameters, which are not here
          (when (loop
                  (case (nth-value 1 (%answer '() '(:selected "s" "selected") '(:similar "sim" "similar") '(:keep "k" "keep")
                                              '(:name "n" "name")))
                    (:selected (return t))
                    ((:similar :keep) (%answer-yes-p nil))
                    (t (return nil))))
            (let ((entities (loop (let* ((before *answers*) (some (remove-if-not #'%insert-entity-p (%answer-selection host))))
                                    (cond (some (return some))
                                          ((or (null *answers*) (%note-input-end (first *answers*))) (throw 'no-more-answers t))
                                          ;; no way to select: refused
                                          ((eq before *answers*) (pop *answers*)))))))
              (%replace-blocks host nil entities)
              (return))))))
    *answers*))

(define-cador-command "-BLOCKREPLACE" '%cmd-blockreplace)
