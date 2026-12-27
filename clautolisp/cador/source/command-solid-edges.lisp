;;;; command-solid-edges.lisp -- FILLET and CHAMFER of solids, FILLETEDGE, CHAMFEREDGE, OFFSETEDGE and SOLIDEDIT.

(in-package #:clautolisp.cador)

(defun %say-no-edge (host name why)
  (%region-notice
   host "~A: ~A. Nothing is changed." name
   (ecase why
     (:size "the size does not fit there")
     (:smooth "the sides of this edge go on smoothly")
     (:corner "clautolisp does not make such a corner yet")
     (:ellipse "clautolisp cannot do it with an ellipse yet")
     (:leaning "clautolisp cannot do it where a round side does not go along the edge yet")
     (:round-side "clautolisp cuts edges off between flat sides, and between them and cylinders and cones, only")
     (:taper "this side cannot lean that way")
     (:curve "these sides would meet in a curve that is no line, circle or ellipse"))))

(defmacro with-solid-sides ((host name) &body body)
  "The value of BODY, or NIL and a message when the solid cannot become that."
  `(handler-case (with-known-meetings (,name) ,@body)
     (no-such-edge (condition) (%say-no-edge ,host ,name (no-such-edge-why condition)) nil)))

;;; --- picks of edges and sides -------------------------------------------------------------------------------------

(defun %world-of-pick (point)
  (if *command-ucs* (%move-point (%frame-motion *command-ucs*) (%3d point)) (%3d point)))

(defun %picked-solid (host token &key only)
  "(values SOLID FACES POINT) of the pick TOKEN: a point on an edge or a side of a solid, or with its ename; POINT is one of the
world. ONLY: of this solid alone."
  (let* ((pair (%entsel-token-p token))
         (point (cond (pair (and (second token) (%world-of-pick (second token))))
                      ((%command-token-point token)
                       (if *command-draws* (%world-of-pick (%command-token-point token)) (%command-token-point token)))))
         (named (cond (pair (%entsel-entity host token))
                      ((typep token 'clautolisp.autolisp-runtime:autolisp-ename)
                       (cador-find-entity-by-handle host (clautolisp.autolisp-runtime:autolisp-ename-value token)))
                      ((and (stringp token) (not point)) (safe-find-entity (cador-active-drawing host) token)))))
    (cond (named (when (and (%solid-p named) (or (null only) (eq only named)))
                   (values named (%solid-faces (entity-handle-data named)) point)))
          (point
           ;; the solid that has an edge or a side there; one seen there when none has
           (let ((reach (%subentity-reach host)) (way (%view-way host)) (best nil) (least nil))
             (dolist (entity (if only (list only) (remove-if-not #'%solid-p (%selectable-entities host))))
               (let ((faces (%solid-faces (entity-handle-data entity))))
                 (when faces
                   (let ((distance (min (%distance-of-faces faces point) (%distance-seen faces point way))))
                     (when (and (<= distance reach) (or (null least) (< distance least)))
                       (setf least distance best (list entity faces)))))))
             (when best (values (first best) (second best) point)))))))

(defun %view-way (host) (%vunit (%command-direction (%3d (host-getvar host "VIEWDIR")))))

(defun %distance-of-faces (faces point)
  "How far POINT is from the nearest side or edge."
  (loop for face in faces
        minimize (let ((away (abs (%surface-distance face point))))
                   (multiple-value-bind (inside distance) (%in-face-p face (%on-surface face point))
                     (if inside away (sqrt (+ (* away away) (* distance distance))))))))

(defun %distance-seen (faces point way)
  "How far POINT is from the nearest edge, seen along WAY."
  (loop for sedge in (%edges-of-solid faces) minimize (nth-value 1 (%nearest-seen (sedge-edge sedge) point way))))

(defun %nearest-seen (edge point way)
  "(values HEIGHT DISTANCE) of the place of EDGE that is nearest to POINT seen along WAY."
  (let ((best nil) (least nil) (count (if (redge-centre edge) 64 1)))
    (flet ((flat (p) (%v- p (%v* (%dot-product (%v- p point) way) way))))
      (dotimes (i count)
        (let* ((from (%redge-at edge (/ i count))) (to (%redge-at edge (/ (1+ i) count))) (line (%line-redge (flat from) (flat to)))
               (part (if (%near-points-p (redge-from line) (redge-to line)) 0 (%nearest-part line point))))
          (let ((distance (%vlen (%v- (%redge-at line part) point))))
            (when (or (null least) (< distance least))
              (setf least distance best (%dot-product (%v- (%redge-at edge (/ (+ i part) count)) point) way)))))))
    (values best least)))

(defun %edge-at (host faces edges point)
  "The one of EDGES of the solid FACES that POINT is on, or that is seen there."
  (declare (ignore faces))
  (let ((reach (%subentity-reach host)) (way (%view-way host)))
    (flet ((nearest (key) (let ((best nil) (least nil))
                            (dolist (sedge edges best)
                              (let ((distance (funcall key sedge)))
                                (when (and distance (or (null least) (< distance least))) (setf best sedge least distance)))))))
      (or (nearest (lambda (sedge)
                     (let ((distance (nth-value 1 (%nearest-part (sedge-edge sedge) point)))) (and (<= distance reach) distance))))
          ;; the one in front
          (nearest (lambda (sedge)
                     (multiple-value-bind (height distance) (%nearest-seen (sedge-edge sedge) point way)
                       (and (<= distance reach) (- height)))))))))

(defun %faces-picked (host faces point)
  "The side of the solid FACES that POINT is in, or the two of the edge there."
  (let* ((reach (%subentity-reach host)) (edges (%edges-of-solid faces))
         (inside (find-if (lambda (face)
                            (and (<= (abs (%surface-distance face point)) (max 1d-6 (min reach 1d-3)))
                                 (multiple-value-bind (inside distance) (%in-face-p face (%on-surface face point))
                                   (and inside (or (null distance) (< reach distance))))))
                          faces)))
    (if inside
        (list inside)
        (let ((sedge (%edge-at host faces edges point))) (and sedge (list (sedge-one sedge) (sedge-two sedge)))))))

(defun %loop-of-edge (sedge face edges)
  "Those of EDGES in the loop of FACE that has SEDGE."
  (let ((loop (find-if (lambda (loop)
                         (some (lambda (edge) (%near-points-p (%redge-at edge 1/2) (%redge-at (sedge-edge sedge) 1/2))) loop))
                       (remove-if #'%point-loop-p (sface-loops face)))))
    (loop for edge in loop
          append (let ((found (find-if (lambda (other) (and (or (eq face (sedge-one other)) (eq face (sedge-two other)))
                                                            (%near-points-p (%redge-at edge 1/2)
                                                                            (%redge-at (sedge-edge other) 1/2))))
                                       edges)))
                   (and found (not (%smooth-edge-p found)) (list found))))))

;;; --- rounded edges ------------------------------------------------------------------------------------------------

(defun %blend-solid (host name solid faces blends)
  "BLENDS as of %SOLID-WITH-BLENDS, without the edges that go on smoothly and the ones that come twice: the last size counts."
  (let ((blends (remove-duplicates (remove-if (lambda (blend) (%smooth-edge-p (car blend))) blends) :key #'car :test #'eq)))
    (when blends
      (let ((made (with-solid-sides (host name) (%solid-with-blends faces blends))))
        (when made (%change-solid solid made))))))

(defun %answer-edges (host solid faces edges size chain-p options)
  "Read picks of EDGES of SOLID until RETURN, as FILLET and FILLETEDGE do. SIZE is that of the next ones; the option Radius changes it.
\(values BLENDS SIZE)."
  (let ((blends '()) (way (if chain-p :chain :edge)))
    (flet ((add (sedges) (dolist (sedge (if (consp size) sedges (%edges-with-chains sedges edges)))
                           (setf blends (append blends (list (cons sedge size)))))))
      (loop
        (let ((token (first *answers*)))
          (when (or (null token) (%note-input-end token)) (setf *answers* '()) (throw 'no-more-answers t))
          (pop *answers*)
          (cond ((equal "" token) (return))
                ((and (member :radius options) (%command-option-p token "r" "radius"))
                 (let ((radius (%answer-distance size))) (when (plusp radius) (setf size radius))))
                ((and (member :chain options) (%command-option-p token "c" "chain")) (setf way :chain))
                ((and (member :edge options) (%command-option-p token "e" "edge")) (setf way :edge))
                ((and (member :loop options) (%command-option-p token "l" "loop"))
                 ;; an edge, then which of its two sides: Accept or Next
                 (let ((sedge (%answer-edge host solid faces edges)))
                   (when sedge
                     (let ((side (sedge-one sedge)))
                       (loop (multiple-value-bind (answer key) (%answer '() '(:next "n" "next") '(:accept "a" "accept" "o" "ok"))
                               (declare (ignore answer))
                               (if (eq :next key)
                                   (setf side (if (eq side (sedge-one sedge)) (sedge-two sedge) (sedge-one sedge)))
                                   (return))))
                       (add (%loop-of-edge sedge side edges))))))
                (t (multiple-value-bind (found faces-there point) (%picked-solid host token :only solid)
                     (declare (ignore faces-there))
                     (let ((sedge (and found point (%edge-at host faces edges point)))) (when sedge (add (list sedge))))))))))
    (values blends size way)))

(defun %answer-edge (host solid faces edges)
  (let ((token (pop *answers*)))
    (unless token (throw 'no-more-answers t))
    (multiple-value-bind (found there point) (%picked-solid host token :only solid)
      (declare (ignore there))
      (and found point (%edge-at host faces edges point)))))

(defun %fillet-solid (host tokens)
  "FILLET whose first pick, the first of TOKENS, is on a solid: the radius, then more edges, Chain, Loop or Radius until RETURN. (values T REST), or NIL when it is no solid."
  (multiple-value-bind (solid faces point) (%picked-solid host (first tokens))
    (when solid
      (let ((*answers* (rest tokens)) (edges (%edges-of-solid faces)))
        (catch 'no-more-answers
          (let* ((sedge (and point (%edge-at host faces edges point)))
                 (radius (%answer-distance (%num (%sysvar-value host "FILLETRAD" 0.0d0)))))
            (when (plusp radius) (host-setvar host "FILLETRAD" radius))
            (let ((blends (%answer-edges host solid faces edges radius nil '(:radius :chain :edge :loop))))
              (when (and sedge (plusp radius))
                (%blend-solid host "FILLET" solid faces
                              (append (loop for each in (%edges-with-chains (list sedge) edges) collect (cons each radius)) blends))))))
        (values t *answers*)))))

(defun %sized-on (sedge base one other)
  "The two distances for SEDGE: ONE on the side BASE, OTHER on the other one."
  (cons sedge (if (eq base (sedge-one sedge)) (list one other) (list other one))))

(defun %chamfer-solid (host tokens)
  "CHAMFER whose first pick is on an edge of a solid: the base side, Next or OK, its distance and the other one, then edges of that side or Loop."
  (multiple-value-bind (solid faces point) (%picked-solid host (first tokens))
    (when solid
      (let ((*answers* (rest tokens)) (edges (%edges-of-solid faces)))
        (catch 'no-more-answers
          (let* ((sedge (and point (%edge-at host faces edges point))) (base (and sedge (sedge-one sedge))))
            (when sedge
              (loop (multiple-value-bind (answer key) (%answer '() '(:next "n" "next") '(:ok "o" "ok" "okay"))
                      (declare (ignore answer))
                      (if (eq :next key) (setf base (if (eq base (sedge-one sedge)) (sedge-two sedge) (sedge-one sedge)))
                          (return))))
              (let* ((one (%answer-distance (%num (%sysvar-value host "CHAMFERA" 0.0d0))))
                     (other (%answer-distance (%num (%sysvar-value host "CHAMFERB" 0.0d0))))
                     (chosen (%answer-base-edges host solid faces edges base)))
                (host-setvar host "CHAMFERA" one) (host-setvar host "CHAMFERB" other)
                (when (and (plusp one) (plusp other))
                  (%blend-solid host "CHAMFER" solid faces (loop for each in chosen collect (%sized-on each base one other))))))))
        (values t *answers*)))))

(defun %answer-base-edges (host solid faces edges base)
  "Edges of the side BASE until RETURN; with Loop a pick gives all of the loop it is in."
  (let ((chosen '()) (loop-p nil))
    (loop
      (let ((token (first *answers*)))
        (when (or (null token) (%note-input-end token)) (setf *answers* '()) (throw 'no-more-answers t))
        (cond ((equal "" token) (pop *answers*) (return chosen))
              ((%command-option-p token "l" "loop") (pop *answers*) (setf loop-p t))
              ((%command-option-p token "e" "edge") (pop *answers*) (setf loop-p nil))
              (t (let ((sedge (%answer-edge host solid faces edges)))
                   (when (and sedge (or (eq base (sedge-one sedge)) (eq base (sedge-two sedge))))
                     (setf chosen (append chosen (if loop-p (%loop-of-edge sedge base edges) (list sedge))))))))))))

(defun %first-edge-of-solid (host options sizes)
  "Read options, whose functions SIZES are, until a pick is on an edge of a solid; that token stays. (values SOLID FACES KEY)."
  (loop
    (let ((token (first *answers*)))
      (when (or (null token) (%note-input-end token)) (setf *answers* '()) (throw 'no-more-answers t))
      (when (equal "" token) (pop *answers*) (throw 'no-more-answers t))
      (let ((option (find-if (lambda (option) (apply #'%command-option-p token (rest option))) options)))
        (cond ((and option (funcall sizes (first option))) (pop *answers*) (funcall (funcall sizes (first option))))
              (option (let ((pick (second *answers*)))
                        (multiple-value-bind (solid faces) (and pick (%picked-solid host pick))
                          (when solid (return (values solid faces (first option)))))
                        (pop *answers*)))
              (t (multiple-value-bind (solid faces) (%picked-solid host token)
                   (when solid (return (values solid faces nil))))
                 (pop *answers*)))))))

(defun %cmd-filletedge (host tokens)
  "FILLETEDGE: edges of a solid, or Chain, Loop and Radius, until RETURN; then RETURN, or Radius and another one, before it."
  (let ((*answers* tokens) (radius (%edge-size host :radius 1.0d0)))
    (catch 'no-more-answers
      (flet ((ask () (let ((new (%answer-distance radius))) (when (plusp new) (setf radius new (%edge-size host :radius) new)))))
        (multiple-value-bind (solid faces)
            (%first-edge-of-solid host '((:radius "r" "radius") (:chain "c" "chain") (:loop "l" "loop"))
                                  (lambda (key) (and (eq :radius key) #'ask)))
          (multiple-value-bind (blends size)
            (%answer-edges host solid faces (%edges-of-solid faces) radius nil '(:radius :chain :edge :loop))
            (setf radius size (%edge-size host :radius) size)
            (when blends
              (loop (multiple-value-bind (answer key) (%answer '() '(:radius "r" "radius"))
                      (declare (ignore answer))
                      (unless (eq :radius key) (return))
                      (ask)
                      ;; the last radius is that of all
                      (setf blends (loop for (sedge) in blends collect (cons sedge radius)))))
              (%blend-solid host "FILLETEDGE" solid faces blends))))))
    *answers*))

(defun %cmd-chamferedge (host tokens)
  "CHAMFEREDGE: edges of one side of a solid, or Loop and Distance, until RETURN; then RETURN, or Distance and other ones, before it."
  (let ((*answers* tokens) (one (%edge-size host :one 1.0d0)) (other (%edge-size host :other 1.0d0)))
    (catch 'no-more-answers
      (flet ((ask () (let* ((a (%answer-distance one)) (b (%answer-distance other)))
                       (when (and (plusp a) (plusp b)) (setf one a other b (%edge-size host :one) a (%edge-size host :other) b)))))
        (multiple-value-bind (solid faces)
            (%first-edge-of-solid host '((:distance "d" "distance") (:loop "l" "loop"))
                                  (lambda (key) (and (eq :distance key) #'ask)))
          (let ((edges (%edges-of-solid faces)) (chosen '()) (base nil))
            (loop
              (let ((token (first *answers*)))
                (when (or (null token) (%note-input-end token)) (setf *answers* '()) (throw 'no-more-answers t))
                (cond ((equal "" token) (pop *answers*) (return))
                      ((%command-option-p token "d" "distance") (pop *answers*) (ask))
                      ((%command-option-p token "l" "loop")
                       (pop *answers*)
                       (let* ((sedge (%answer-edge host solid faces edges)) (side (and sedge (sedge-one sedge))))
                         (when sedge
                           (loop (multiple-value-bind (answer key) (%answer '() '(:next "n" "next") '(:accept "a" "accept"))
                                   (declare (ignore answer))
                                   (if (eq :next key)
                                       (setf side (if (eq side (sedge-one sedge)) (sedge-two sedge) (sedge-one sedge))) (return))))
                           (setf base side chosen (append chosen (%loop-of-edge sedge side edges))))))
                      (t (let ((sedge (%answer-edge host solid faces edges)))
                           (when sedge
                             ;; all of them are edges of one side
                             (cond ((null chosen) (setf base (list (sedge-one sedge) (sedge-two sedge)) chosen (list sedge)))
                                   (t (let ((common (intersection (if (listp base) base (list base))
                                                                  (list (sedge-one sedge) (sedge-two sedge)) :test #'eq)))
                                        (when common (setf base (if (rest common) common (first common)) chosen
                                                           (append chosen (list sedge)))))))))))))
            (when chosen
              (loop (multiple-value-bind (answer key) (%answer '() '(:distance "d" "distance"))
                      (declare (ignore answer))
                      (if (eq :distance key) (ask) (return))))
              (let ((base (if (listp base) (first base) base)))
                (%blend-solid host "CHAMFEREDGE" solid faces
                              (loop for sedge in chosen collect (%sized-on sedge base one other)))))))))
    *answers*))

(defun %edge-size (host key &optional default) (getf (cador-rectangle-choices host) key default))
(defun (setf %edge-size) (value host key)
  (let ((choices (cador-rectangle-choices host))) (setf (getf choices key) value (cador-rectangle-choices host) choices) value))

;;; --- OFFSETEDGE ---------------------------------------------------------------------------------------------------

(defun %cmd-offsetedge (host tokens)
  "OFFSETEDGE: a flat side of a solid, then a point to go through, or Distance with a point on the side to go to, or Corner, Sharp or Rounded;
again until RETURN. A closed polyline, or a circle, in the plane of the side."
  (let ((*answers* tokens) (rounded nil))
    (catch 'no-more-answers
      (loop
        (let ((token (pop *answers*)))
          (when (or (null token) (equal "" token)) (return))
          (when (%note-input-end token) (setf *answers* '()) (return))
          (multiple-value-bind (solid faces point) (%picked-solid host token)
            (let ((face (and solid point (find :plane (%faces-picked host faces point) :key #'sface-kind))))
              (when face
                (let ((given nil) (through nil))
                  (loop
                    (multiple-value-bind (answer key) (%answer '(:point) '(:distance "d" "distance") '(:corner "c" "corner"))
                      (case key
                        (:distance (setf given (%answer-distance (%edge-size host :offset 1.0d0)) (%edge-size host :offset) given
                                         through (%answer-point)) (return))
                        (:corner (setf rounded (eq :rounded (nth-value 1 (%answer '() '(:sharp "s" "sharp")
                                                                                  '(:rounded "r" "rounded"))))))
                        (t (when answer (setf through answer) (return))))))
                  (%offset-side host face through given rounded))))))))
    *answers*))

(defun %offset-side (host face through given rounded)
  "Draw the outline of the flat side FACE as far from it as THROUGH is, or as far as GIVEN on the side of THROUGH."
  (let* ((normal (sface-axis face)) (through (%on-surface face through)) (loop (first (last (sface-loops face)))))
    (multiple-value-bind (inside distance near) (%in-face-p-with-loop face through)
      (let* ((loop (or near loop)) (by (* (if inside 1 -1) (or given distance))))
        (when (< 1d-9 (abs by))
          (let ((edges (if (and (every (lambda (edge) (null (redge-centre edge))) loop) rounded (minusp by))
                           (%rounded-offset loop normal by)
                           (%tapered-loop loop normal by))))
            (if (null edges)
                (%say-no-edge host "OFFSETEDGE" :size)
                (%host-add-entity host (%outline-groups host edges normal) 'command))))))))

(defun %in-face-p-with-loop (face point) (%in-loops-p (sface-loops face) point (lambda (place) (%surface-normal face place))))

(defun %rounded-offset (loop normal by)
  "LOOP of lines BY to its left, which is outside, with arcs around the corners that stand out."
  (loop for (edge next) on (append loop (list (first loop)))
        while next
        append (let* ((one (%offset-redge edge by normal)) (two (%offset-redge next by normal))
                      (turn (%dot-product normal (%cross-product (%redge-direction edge 1) (%redge-direction next 0)))))
                 (cond ((minusp turn) (return nil))
                       ((< turn 1d-9) (list one))
                       (t (list one (%arc-from-to (redge-to edge) (redge-to one) (redge-from two))))))))

(defun %outline-groups (host edges normal)
  "The closed EDGES in a plane of NORMAL as a light polyline, or a circle."
  (let* ((axes (%plane-axes normal)) (layer (list (cons 100 "AcDbEntity") (cons 8 (%current-layer-name host)))))
    (if (%whole-redge-p (first edges))
        (append (list (cons 0 "CIRCLE")) layer
                (list (cons 100 "AcDbCircle") (cons 10 (%world->plane axes (redge-centre (first edges))))
                      (cons 40 (%vlen (redge-major (first edges)))) (cons 210 normal)))
        (append (list (cons 0 "LWPOLYLINE")) layer
                (list (cons 100 "AcDbPolyline") (cons 90 (length edges)) (cons 70 1) (cons 43 0.0d0)
                      (cons 38 (third (%world->plane axes (redge-from (first edges))))) (cons 39 0.0d0))
                (loop for edge in edges for at = (%world->plane axes (redge-from edge))
                      append (list (cons 10 (list (first at) (second at))) (cons 40 0.0d0) (cons 41 0.0d0)
                                   (cons 42 (if (redge-centre edge)
                                                (* (if (plusp (%dot-product normal (redge-axis edge))) 1 -1)
                                                   (tan (/ (redge-sweep edge) 4)))
                                                0.0d0))
                                   (cons 91 0)))
                (list (cons 210 normal))))))

;;; --- SOLIDEDIT ----------------------------------------------------------------------------------------------------

(defvar *solid-edits* nil "What SOLIDEDIT did in this run, the last first: functions that take it back.")

(defun %answer-parts (host)
  "Picks of sides of one solid, with Undo, Remove, Add and ALL, until RETURN: (values SOLID FACES SIDES)."
  (let ((solid nil) (faces '()) (sides '()) (removing nil) (history '()))
    (loop
      (let ((token (first *answers*)))
        (when (or (null token) (%note-input-end token)) (setf *answers* '()) (throw 'no-more-answers t))
        (pop *answers*)
        (cond ((equal "" token) (return (values solid faces sides)))
              ((%command-option-p token "u" "undo") (when history (setf sides (pop history))))
              ((%command-option-p token "r" "remove") (setf removing t))
              ((%command-option-p token "a" "add") (setf removing nil))
              ((%command-option-p token "all") (push sides history) (setf sides (if removing '() (copy-list faces))))
              (t (multiple-value-bind (found there point)
                   (if solid (%picked-solid host token :only solid) (%picked-solid host token))
                   (when found
                     (unless solid (setf solid found faces there))
                     (let ((picked (and point (%faces-picked host faces point))))
                       (push sides history)
                       (setf sides (if removing
                                       (remove-if (lambda (side) (member side picked :test #'eq)) sides)
                                       (append sides (remove-if (lambda (side) (member side sides :test #'eq)) picked)))))))))))))

(defun %edit-solid (solid faces)
  "SOLID is that of FACES now, which Undo of SOLIDEDIT takes back."
  (let ((old (entity-handle-data solid)))
    (push (lambda () (setf (entity-handle-data solid) old) (%note-entity-modified solid)) *solid-edits*)
    (%change-solid solid faces)))

(defun %draw-part (host groups)
  (let ((made (%host-add-entity host groups 'command)))
    (push (lambda () (%erase-entity-and-run host made)) *solid-edits*)
    made))

(defun %on-surfaces (host solid faces sides function)
  "The SIDES of SOLID go to the surfaces that FUNCTION gives of them."
  (when sides
    (let ((made (with-solid-sides (host "SOLIDEDIT")
                                  (%tweaked-solid faces (loop for side in sides collect (cons side (funcall function side)))))))
      (when made (%edit-solid solid made)))))

(defun %extrude-sides (host solid faces sides height taper)
  (let ((flat (remove-if-not (lambda (side) (eq :plane (sface-kind side))) sides)))
    (cond ((or (null flat) (zerop height)) (when sides (%region-notice host "SOLIDEDIT: only a flat face can be extruded.")))
          (t (let ((made (with-solid-sides (host "SOLIDEDIT")
                           (let ((bodies (loop for side in flat
                                               collect (or (%extruded-faces (make-region-face :normal (sface-axis side) :loops
                                                                                              (sface-loops side))
                                                                            (%v* height (sface-axis side)) taper)
                                                           (%no-edge :size)))))
                             (dolist (body bodies faces)
                               (setf faces (or (%solids-together faces body (if (plusp height) :union :subtract))
                                               (%no-edge :size))))))))
               (when made (%edit-solid solid made)))))))

(defun %without-sides (faces sides)
  "FACES without SIDES, when each loop of what stays goes along SIDES wholly or not at all, as around a hole; or NIL."
  (let ((edges (%edges-of-solid faces)))
    (flet ((beside (edge)
             (let ((sedge (find-if (lambda (sedge)
                                     (%near-points-p (%redge-at edge 1/2) (%redge-at (sedge-edge sedge) 1/2))) edges)))
               (and sedge (or (member (sedge-one sedge) sides :test #'eq) (member (sedge-two sedge) sides :test #'eq)) t))))
      (loop for face in faces
            unless (member face sides :test #'eq)
              collect (let ((new (copy-solid-face face)))
                        (setf (sface-loops new)
                              (loop for loop in (sface-loops face)
                                    for marks = (if (%point-loop-p loop) '(nil) (mapcar #'beside loop))
                                    unless (every #'identity marks)
                                      collect (if (some #'identity marks) (return-from %without-sides nil) loop)))
                        (unless (or (null (sface-loops face)) (sface-loops new)) (return-from %without-sides nil))
                        new)))))

(defun %delete-sides (host solid faces sides)
  (when sides
    (let ((left (%without-sides faces sides)))
      (if left (%edit-solid solid left)
          (%region-notice host "SOLIDEDIT: clautolisp deletes the faces of a whole hole or knob only. Nothing is changed.")))))

(defun %answer-angle ()
  "An angle in radians: a number of degrees, or the direction between two points."
  (multiple-value-bind (answer) (%answer '(:number :point))
    (cond ((null answer) 0.0d0)
          ((consp answer) (let ((way (%v- (%answer-point) answer))) (atan (second way) (first way))))
          (t (* answer (/ +half-turn+ 180))))))

(defun %answer-turn (host)
  "The axis and the angle of Rotate: a motion."
  (multiple-value-bind (point key)
      (%answer '(:point) '(:object "a" "axis" "axis by object") '(:view "v" "view") '(:x "x" "xaxis") '(:y "y" "yaxis")
               '(:z "z" "zaxis") '(:two "2points" "2p"))
    (let (base way)
      (ecase key
        ((nil :two) (setf base (or point (%answer-point)) way (%v- (%answer-point) base)))
        ((:x :y :z) (setf way (nth (position key '(:x :y :z))
                                   (if *command-ucs*
                                       (destructuring-bind (x y) (rest *command-ucs*)
                                         (list x y (%cross-product x y))) *identity-rows*)) base (%answer-point)))
        (:view (setf way (%view-way host) base (%answer-point)))
        (:object
         (let ((entity (%next-pick host (lambda (entity) (member (entity-handle-kind entity) '(:line :circle :arc :ellipse))))))
           (if (eq :line (entity-handle-kind entity))
               (setf base (%3d (%entity-group-value entity 10)) way (%v- (%3d (%entity-group-value entity 11)) base))
               (let ((edge (first (%redges-of-curve host entity)))) (setf base (redge-centre edge) way (redge-axis edge)))))))
      (when (< (%vlen way) 1d-9) (throw 'no-more-answers t))
      (let ((angle (if (%command-option-p (first *answers*) "r" "reference")
                       (progn (pop *answers*) (let ((from (%answer-angle))) (- (%answer-angle) from)))
                       (%answer-angle))))
        (%rotation base (%vunit way) angle)))))

(defun %edit-faces (host)
  "The option Face of SOLIDEDIT, until eXit or RETURN."
  (loop
    (multiple-value-bind (answer key)
        (%answer '() '(:extrude "e" "extrude") '(:move "m" "move") '(:rotate "r" "rotate") '(:offset "o" "offset")
                 '(:taper "t" "taper") '(:delete "d" "delete")
                 '(:copy "c" "copy") '(:color "l" "color") '(:material "a" "material") '(:undo "u" "undo") '(:exit "x" "exit"))
      (declare (ignore answer))
      (case key
        ((nil :exit) (return))
        (:undo (when *solid-edits* (funcall (pop *solid-edits*))))
        (t (multiple-value-bind (solid faces sides) (%answer-parts host)
             (ecase key
               (:extrude
                (multiple-value-bind (height path) (%answer-distance 0.0d0 '(:path "p" "path"))
                  (cond (path (%next-pick host (constantly t))
                              (%region-notice host "SOLIDEDIT: clautolisp does not extrude a face along a path yet."))
                        (t (let ((taper (%answer-angle))) (%extrude-sides host solid faces sides height taper))))))
               (:move (let* ((from (%answer-point)) (to (%answer-point)) (motion (apply #'%translation (%v- to from))))
                        (%on-surfaces host solid faces sides (lambda (side) (%moved-surface side motion)))))
               (:rotate (let ((motion (%answer-turn host)))
                          (%on-surfaces host solid faces sides (lambda (side) (%moved-surface side motion)))))
               (:offset (let ((by (%answer-distance 0.0d0)))
                          (unless (zerop by) (%on-surfaces host solid faces sides (lambda (side) (%offset-surface side by))))))
               (:taper (let* ((base (%answer-point)) (way (%v- (%answer-point) base)) (angle (%answer-angle)))
                         (unless (or (zerop angle) (< (%vlen way) 1d-9))
                           (%on-surfaces host solid faces sides (lambda (side) (%tapered-surface side base (%vunit way) angle))))))
               (:delete (%delete-sides host solid faces sides))
               (:copy (let* ((from (%answer-point)) (motion (apply #'%translation (%v- (%answer-point) from))))
                        (dolist (side sides)
                          (if (eq :plane (sface-kind side))
                              (%draw-part host (%region-data host (list (%mapped-face (make-region-face :normal (sface-axis side) :loops (sface-loops side))
                                                                                       (lambda (p) (%move-point motion p))
                                                                                      (lambda (v) (%move-vector motion v))))))
                              (let ((new (%moved-surface side motion)))
                                (setf (sface-loops new) (loop for loop in (sface-loops side)
                                                              collect (mapcar (lambda (edge)
                                                                                (%mapped-redge edge (lambda (p) (%move-point motion p)) (lambda (v) (%move-vector motion v)))) loop)))
                                (%draw-part host (%surface-data host "SURFACE" (list new))))))))
               ((:color :material)
                (pop *answers*) (%region-notice host "SOLIDEDIT: clautolisp keeps no colours and materials of faces.")))))))))

(defun %edit-edges (host)
  "The option Edge of SOLIDEDIT, until eXit or RETURN."
  (loop
    (multiple-value-bind (answer key)
      (%answer '() '(:copy "c" "copy") '(:color "l" "color") '(:undo "u" "undo") '(:exit "x" "exit"))
      (declare (ignore answer))
      (case key
        ((nil :exit) (return))
        (:undo (when *solid-edits* (funcall (pop *solid-edits*))))
        (t (let ((chosen '()) (removing nil))
             (loop
               (let ((token (first *answers*)))
                 (when (or (null token) (%note-input-end token)) (setf *answers* '()) (throw 'no-more-answers t))
                 (pop *answers*)
                 (cond ((equal "" token) (return))
                       ((%command-option-p token "u" "undo") (pop chosen))
                       ((%command-option-p token "r" "remove") (setf removing t))
                       ((%command-option-p token "a" "add") (setf removing nil))
                       (t (multiple-value-bind (solid faces point) (%picked-solid host token)
                            (let ((sedge (and solid point (%edge-at host faces (%edges-of-solid faces) point))))
                              (when sedge
                                (flet ((same (other) (and (%near-points-p (%redge-at (sedge-edge sedge) 1/2)
                                                                          (%redge-at (sedge-edge other) 1/2)))))
                                  (setf chosen (remove-if #'same chosen))
                                  (unless removing (push sedge chosen))))))))))
             (if (eq :color key)
                 (progn (pop *answers*) (%region-notice host "SOLIDEDIT: clautolisp keeps no colours of edges."))
                 (let* ((from (%answer-point)) (motion (apply #'%translation (%v- (%answer-point) from))))
                   (dolist (sedge (reverse chosen))
                     (let ((edge (%mapped-redge (sedge-edge sedge) (lambda (p) (%move-point motion p))
                                                (lambda (v) (%move-vector motion v)))))
                       (destructuring-bind (type . groups)
                         (%redge-groups edge (if (redge-centre edge) (redge-axis edge) '(0.0d0 0.0d0 1.0d0)))
                         (%draw-part host (list* type (cons 100 "AcDbEntity")
                                                 (cons 8 (%current-layer-name host)) groups)))))))))))))

(defun %edit-bodies (host)
  "The option Body of SOLIDEDIT, until eXit or RETURN."
  (loop
    (multiple-value-bind (answer key)
        (%answer '() '(:imprint "i" "imprint") '(:separate "p" "separate" "separate solids") '(:shell "s" "shell")
                 '(:clean "l" "clean") '(:check "c" "check")
                 '(:undo "u" "undo") '(:exit "x" "exit"))
      (declare (ignore answer))
      (case key
        ((nil :exit) (return))
        (:undo (when *solid-edits* (funcall (pop *solid-edits*))))
        (t (let* ((solid (%next-pick host #'%solid-p)) (faces (%solid-faces (entity-handle-data solid))))
             (unless faces (%region-notice host "SOLIDEDIT: clautolisp cannot read this solid.") (throw 'no-more-answers t))
             (ecase key
               (:check (%region-notice host "This object is a valid ShapeManager solid."))
               (:clean)
               (:imprint (%region-notice host "SOLIDEDIT: clautolisp makes no imprints yet.") (throw 'no-more-answers t))
               (:separate
                (let ((lumps (%lumps-of-faces faces)))
                  (cond ((null (rest lumps)) (%region-notice host "The selected solid does not have multiple lumps."))
                        (t (%edit-solid solid (reduce #'append (first lumps)))
                           (dolist (lump (rest lumps))
                             (let ((made (%solid-of-rest host solid (reduce #'append lump))))
                               (push (lambda () (%erase-entity-and-run host made)) *solid-edits*)))))))
               (:shell
                (let ((open '()) (removing t))
                  (loop
                    (let ((token (first *answers*)))
                      (when (or (null token) (%note-input-end token)) (setf *answers* '()) (throw 'no-more-answers t))
                      (pop *answers*)
                      (cond ((equal "" token) (return))
                            ((%command-option-p token "u" "undo") (pop open))
                            ((%command-option-p token "a" "add") (setf removing nil))
                            ((%command-option-p token "r" "remove") (setf removing t))
                            ((%command-option-p token "all") (setf open (if removing (copy-list faces) '())))
                            (t (multiple-value-bind (found there point) (%picked-solid host token :only solid)
                                 (declare (ignore there))
                                 (dolist (side (and found point (%faces-picked host faces point)))
                                   (setf open (if removing (adjoin side open :test #'eq) (remove side open :test #'eq)))))))))
                  (let ((thickness (%answer-distance 0.0d0)))
                    (unless (or (zerop thickness) (= (length open) (length faces)))
                      (let ((made (with-solid-sides (host "SOLIDEDIT") (%shelled-solid faces open thickness))))
                        (when made (%edit-solid solid made)))))))))))))) 

(defun %cmd-solidedit (host tokens)
  "SOLIDEDIT: Face, Edge, Body, Undo or eXit, until eXit or RETURN."
  (let ((*answers* tokens) (*solid-edits* '()))
    (catch 'no-more-answers
      (loop
        (multiple-value-bind (answer key)
          (%answer '() '(:face "f" "face") '(:edge "e" "edge") '(:body "b" "body") '(:undo "u" "undo") '(:exit "x" "exit"))
          (declare (ignore answer))
          (ecase key
            ((nil :exit) (return))
            (:face (%edit-faces host))
            (:edge (%edit-edges host))
            (:body (%edit-bodies host))
            (:undo (when *solid-edits* (funcall (pop *solid-edits*))))))))
    *answers*))

(define-cador-command "FILLETEDGE" '%cmd-filletedge)
(define-cador-command "CHAMFEREDGE" '%cmd-chamferedge)
(define-cador-command "OFFSETEDGE" '%cmd-offsetedge)
(define-cador-command "SOLIDEDIT" '%cmd-solidedit)
