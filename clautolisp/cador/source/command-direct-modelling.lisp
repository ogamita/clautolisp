;;;; command-direct-modelling.lisp -- DMEXTRUDE, DMMOVE, DMROTATE, DMDELETE, DMTHICKEN, DMPUSHPULL, DMFILLET, DMCHAMFER and DRAG of BricsCAD,
;;;; its commands that switch an object snap, and 3DMOVE, 3DSCALE and 3DROTATE of AutoCAD.
;;;; Measured in AutoCAD 2022, BricsCAD V25 and V27: probes/sunset/probe-direct-modelling.lsp and -2.lsp.

(in-package #:clautolisp.cador)

;;; --- picks of faces -----------------------------------------------------------------------------------------------

(defun %side-seen (host faces point)
  "The flat side of the solid FACES that is seen at POINT, the nearest to the viewer; the one that POINT is on when there is none."
  (let ((way (%view-way host)) (reach (%subentity-reach host)) (best nil) (most nil))
    (dolist (face faces)
      (when (eq :plane (sface-kind face))
        (let ((slope (%dot-product way (sface-axis face))))
          (unless (< (abs slope) 1d-9)
            (let ((far (/ (%dot-product (sface-axis face) (%v- (sface-centre face) point)) slope)))
              (multiple-value-bind (inside distance) (%in-face-p face (%v+ point (%v* far way)))
                (when (and (or inside (and distance (< distance (min reach 1d-3)))) (or (null most) (< most far)))
                  (setf most far best face))))))))
    (or best (%nearer-side host (%faces-picked host faces point)))))

(defun %answer-sides-seen (host)
  "Picks of sides of one solid until RETURN: (values SOLID FACES SIDES), the sides as they were picked."
  (let ((solid nil) (faces '()) (sides '()))
    (loop
      (let ((token (first *answers*)))
        (when (or (null token) (%note-input-end token)) (setf *answers* '()) (throw 'no-more-answers t))
        (pop *answers*)
        (if (equal "" token)
            (when sides (return (values solid faces (nreverse sides))))
            (multiple-value-bind (found there point) (%picked-solid host token :only solid :as :side)
              (when (and found point)
                (unless solid (setf solid found faces there))
                (let ((side (%side-seen host faces point)))
                  (when side (pushnew side sides :test #'eq))))))))))

(defun %answer-how-far (&rest options)
  "(values NUMBER KEY) of a distance; RETURN ends the command, which does nothing then."
  (multiple-value-bind (answer key) (apply #'%answer '(:number) options)
    (unless (or answer key) (throw 'no-more-answers t))
    (values (and answer (%num answer)) key)))

(defun %cmd-dmpushpull (host tokens)
  "DMPUSHPULL: sides of a solid, and how far they go; those around them go on. Enable or Disable subtract changes nothing here."
  (let ((*answers* tokens))
    (catch 'no-more-answers
      (multiple-value-bind (solid faces sides) (%answer-sides-seen host)
        (let ((by (loop (let ((by (%answer-how-far '(:enable "e" "enable") '(:disable "d" "disable")))) (when by (return by))))))
          (unless (zerop by)
            (let ((made (with-solid-sides (host "DMPUSHPULL")
                          (%tweaked-solid faces (loop for side in sides collect (cons side (%offset-surface side by)))))))
              (when made (%change-solid solid made)))))))
    *answers*))

(defun %cmd-drag (host tokens)
  "DRAG: sides of a solid, and how far it goes along the normal of the first one."
  (let ((*answers* tokens))
    (catch 'no-more-answers
      (multiple-value-bind (solid faces sides) (%answer-sides-seen host)
        (declare (ignore faces))
        (let ((by (%answer-how-far)))
          (when (eq :plane (sface-kind (first sides)))
            (%move-entity host solid (apply #'%translation (%v* by (sface-axis (first sides)))))))))
    *answers*))

;;; --- edges --------------------------------------------------------------------------------------------------------

(defun %blend-picked-edges (host tokens name options)
  "Edges of one solid until RETURN, then their radius, or the distance of their bevel on both sides."
  (let ((*answers* tokens) (solid nil) (faces '()) (edges '()) (chosen '()))
    (catch 'no-more-answers
      (flet ((refuse () (%command-notice host "~A: this mode is not supported" name) (throw 'no-more-answers t)))
        (loop
          (let ((token (first *answers*)))
            (when (or (null token) (%note-input-end token)) (setf *answers* '()) (throw 'no-more-answers t))
            (pop *answers*)
            (cond ((equal "" token) (when chosen (return)))
                  ((some (lambda (option) (apply #'%command-option-p token (rest option))) options) (refuse))
                  (t (multiple-value-bind (found there point) (%picked-solid host token :only solid :as :edge)
                       (when (and found point)
                         (unless solid (setf solid found faces there edges (%edges-of-solid there)))
                         (let ((sedge (%edge-at host faces edges point)))
                           (when sedge (pushnew sedge chosen :test #'eq)))))))))
        (multiple-value-bind (size key) (apply #'%answer-how-far options)
          (when key (refuse))
          (when (plusp size)
            (%blend-solid host name solid faces
                          (loop for sedge in (nreverse chosen)
                                collect (cons sedge (if (string= name "DMCHAMFER") (list size size) size))))))))
    *answers*))

(defun %cmd-dmfillet (host tokens)
  "DMFILLET: edges of a solid, and the radius."
  (%blend-picked-edges host tokens "DMFILLET" '((:variable "v" "variable") (:intermediate "i" "intermediate"))))

(defun %cmd-dmchamfer (host tokens)
  "DMCHAMFER: edges of a solid, and how far from them the bevel begins on both sides."
  (%blend-picked-edges host tokens "DMCHAMFER" '((:enable "e" "enable"))))

;;; --- DMTHICKEN and DMDELETE ---------------------------------------------------------------------------------------

(defun %pipe (host edges closed radius)
  "The faces of the pipe of RADIUS around the path EDGES; or NIL and why not."
  (let ((face (first (first (first (%regions-of-curves host (list (make-entity-handle
                                                                    :id "0" :kind :circle
                                                                    :data (list '(0 . "CIRCLE") '(10 0.0d0 0.0d0 0.0d0) (cons 40 radius))))))))))
    (when face (%faces-along (%placed-profile face '(0.0d0 0.0d0 0.0d0) edges) edges closed))))

(defun %thick-faces (host entity by both)
  "The faces of the solid that ENTITY is when it is BY thick, to one side or, when BOTH, half to each; a curve becomes a pipe of this radius."
  (let ((flat (cond ((%region-p entity) (%region-faces (entity-handle-data entity) t))
                    ((%surface-p entity)
                     (let ((faces (%solid-faces (entity-handle-data entity) t)))
                       (and both (every (lambda (face) (eq :plane (sface-kind face))) faces)
                            (loop for face in faces collect (make-region-face :normal (sface-axis face) :loops (sface-loops face)))))))))
    (cond (flat (loop for face in flat
                      for way = (%v* by (rface-normal face))
                      append (%extruded-faces (if both (%moved-face face (%v* -1/2 way)) face) way)))
          ((%surface-p entity) (and (not both) (%thickened (%solid-faces (entity-handle-data entity) t) by)))
          (t (multiple-value-bind (edges normal closed) (%path-edges host entity)
               (declare (ignore normal))
               (and edges (%pipe host edges closed (abs by))))))))

(defun %cmd-dmthicken (host tokens)
  "DMTHICKEN: regions, surfaces and curves; Both sides or SIngle side; how thick."
  (let ((*answers* tokens) (both nil))
    (catch 'no-more-answers
      (let ((entities (remove-if-not (lambda (entity) (or (%region-p entity) (%surface-p entity) (%path-edges host entity)))
                                     (remove-if #'%solid-p (%answer-selection host)))))
        (unless entities
          (%command-notice host "DMTHICKEN: these entities cannot get a thickness")
          (throw 'no-more-answers t))
        (loop
          (multiple-value-bind (by key) (%answer-how-far '(:both "b" "both") '(:single "si" "single"))
            (case key
              (:both (setf both t))
              (:single (setf both nil))
              (t (unless (zerop by)
                   (dolist (entity entities)
                     (let ((faces (with-solid-sides (host "DMTHICKEN") (%thick-faces host entity by both))))
                       (if faces
                           (%put-converted host entity (%solid-data host faces))
                           (%command-notice host "DMTHICKEN: clautolisp cannot do it with this entity and this thickness")))))
                 (return)))))))
    *answers*))

(defun %cmd-dmdelete (host tokens)
  "DMDELETE: solids and other entities, but no lines, which are erased."
  (multiple-value-bind (entities rest) (%command-selection host tokens)
    (unless (%input-ended-early-p)
      (dolist (entity entities)
        (unless (eq :line (entity-handle-kind entity)) (%erase-entity-and-run host entity))))
    rest))

;;; --- DMMOVE, DMROTATE -----------------------------------------------------------------------------------------------------

(defun %cmd-dmmove (host tokens)
  "DMMOVE: MOVE without the option Displacement; RETURN for the second point ends it."
  (multiple-value-bind (entities rest) (%command-selection host tokens)
    (if (or (equal (second rest) "") (and (stringp (first rest)) (string/= "" (first rest)) (not (%command-token-point (first rest)))))
        (cddr rest)
        (multiple-value-bind (vector rest) (%take-displacement rest)
          (when vector
            (dolist (entity entities) (%move-entity host entity (apply #'%translation vector))))
          rest))))

(defun %turn-about (origin axis from to)
  "The angle from FROM to TO around the line through ORIGIN along AXIS."
  (flet ((across (point) (let ((way (%v- (%3d point) origin))) (%v- way (%v* (%dot-product way axis) axis)))))
    (let ((a (across from)) (b (across to)))
      (atan (%dot-product axis (%cross-product a b)) (%dot-product a b)))))

(defun %cmd-dmrotate (host tokens)
  "DMROTATE: entities; Xaxis, Yaxis, Zaxis, through the origin, or 2Points; a point where the turn starts; the angle, or a point; before
it Copy, Repeat, which goes on until RETURN, or Base angle."
  (let ((*answers* tokens) (origin (%ucs-origin)) (axis nil) (base 0.0d0) (copy nil))
    (catch 'no-more-answers
      (let ((entities (%answer-selection host)))
        (when (null entities) (throw 'no-more-answers t))
        (multiple-value-bind (point key)
            (%answer '(:point) '(:x "x" "xaxis") '(:y "y" "yaxis") '(:z "z" "zaxis") '(:points "2" "2points"))
          (case key
            (:x (setf axis (%command-direction '(1.0d0 0.0d0 0.0d0)))) (:y (setf axis (%command-direction '(0.0d0 1.0d0 0.0d0))))
            (:z (setf axis (%command-direction '(0.0d0 0.0d0 1.0d0))))
            (:points (setf origin (%3d (%answer-point)))
             (let ((way (%v- (%3d (%answer-point)) origin))) (setf axis (and (< 1d-9 (%vlen way)) (%vunit way)))))
            (t (when point
                 (%command-notice host "DMROTATE: without an axis it goes by the place of the cursor, which is not supported")))))
        (unless axis (throw 'no-more-answers t))
        (let ((start (loop (let ((point (%answer '(:point))))
                             (unless point (throw 'no-more-answers t))
                             (when (< 1d-9 (%vlen (%cross-product axis (%v- (%3d point) origin)))) (return point))))))
          (loop
            (multiple-value-bind (answer key)
                (%answer '(:number :point) '(:copy "c" "copy") '(:repeat "r" "repeat") '(:base "b" "base"))
              (case key
                (:copy (setf copy t))
                (:repeat (setf copy :again))
                (:base (setf base (%num (or (%answer '(:number)) 0))))
                (t (unless answer (return))
                   (let ((motion (%rotation origin axis
                                            (- (if (consp answer) (%turn-about origin axis start answer) (* (%num answer) (/ pi 180)))
                                               (* base (/ pi 180))))))
                     (dolist (entity entities)
                       (if copy (%copy-moved host entity motion :in-command t) (%move-entity host entity motion))))
                   (unless (eq :again copy) (return)))))))))
    *answers*))

;;; --- 3DROTATE -----------------------------------------------------------------------------------------------------

(defun %cmd-3drotate (host tokens)
  "3DROTATE: ROTATE3D in BricsCAD, ROTATE in AutoCAD, where the axis can only be chosen with the mouse."
  (%report-edit-option "3DROTATE" "a base point and the angle, as for ROTATE" "the axis and the angle, as for ROTATE3D")
  (if (eq :autocad (%current-product)) (%cmd-rotate host tokens) (%cmd-rotate3d host tokens)))

;;; --- commands that switch an object snap --------------------------------------------------------------------------

(defun %switch-snap (host bit)
  "Switch the object snap BIT of OSMODE; the snaps are on then."
  (host-setvar host "OSMODE" (logxor bit (logand 16383 (host-getvar host "OSMODE")))))

(define-cador-command "ENDPOINT" (lambda (host tokens) (%switch-snap host 1) tokens))
(define-cador-command "MIDPOINT" (lambda (host tokens) (%switch-snap host 2) tokens))
(define-cador-command "CENTER" (lambda (host tokens) (%switch-snap host 4) tokens))
(define-cador-command "NODE" (lambda (host tokens) (%switch-snap host 8) tokens))
(define-cador-command "QUADRANT" (lambda (host tokens) (%switch-snap host 16) tokens))
(define-cador-command "INTERSECTION" (lambda (host tokens) (%switch-snap host 32) tokens))
(define-cador-command "3DINTERSECTION" (lambda (host tokens) (%switch-snap host 32) tokens))
(define-cador-command "INSERTION" (lambda (host tokens) (%switch-snap host 64) tokens))
(define-cador-command "PERPENDICULAR" (lambda (host tokens) (%switch-snap host 128) tokens))
(define-cador-command "TANGENT" (lambda (host tokens) (%switch-snap host 256) tokens))
(define-cador-command "NEAREST" (lambda (host tokens) (%switch-snap host 512) tokens))
(define-cador-command "GCENTER" (lambda (host tokens) (%switch-snap host 1024) tokens))
(define-cador-command "APPARENT" (lambda (host tokens) (%switch-snap host 2048) tokens))
(define-cador-command "2DINTERSECTION" (lambda (host tokens) (%switch-snap host 2048) tokens))
(define-cador-command "EXTENSION" (lambda (host tokens) (%switch-snap host 4096) tokens))
(define-cador-command "PARALLEL" (lambda (host tokens) (%switch-snap host 8192) tokens))
(define-cador-command "NONE" (lambda (host tokens) (host-setvar host "OSMODE" 0) tokens))

(define-cador-command "DMEXTRUDE" '%cmd-extrude)
(define-cador-command "DMMOVE" '%cmd-dmmove)
(define-cador-command "DMROTATE" '%cmd-dmrotate)
(define-cador-command "DMDELETE" '%cmd-dmdelete)
(define-cador-command "DMTHICKEN" '%cmd-dmthicken)
(define-cador-command "DMPUSHPULL" '%cmd-dmpushpull)
(define-cador-command "DMFILLET" '%cmd-dmfillet)
(define-cador-command "DMCHAMFER" '%cmd-dmchamfer)
(define-cador-command "DRAG" '%cmd-drag)
(define-cador-command "3DMOVE" '%cmd-move)
(define-cador-command "3DSCALE" '%cmd-scale)
(define-cador-command "3DROTATE" '%cmd-3drotate)
