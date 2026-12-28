;;;; command-presspull.lisp -- PRESSPULL of AutoCAD: a solid on an area among curves and the edges of solids, or on a closed curve, and a
;;;; surface on an open one.
;;;;
;;;; Measured on AutoCAD 2022 by COMMAND: probes/sunset/probe-presspull.lsp. The curves stay whatever DELOBJ is, what is made is a solid
;;;; of its own on the current layer, and the solids whose edges bound the area stay as they are. BricsCAD has the name as an alias
;;;; of DMPUSHPULL.

(in-package #:clautolisp.cador)

(defun %flat-in-plan-p (curve)
  "Whether CURVE lies in the plane Z = 0."
  (let ((normal (%own-normal curve)))
    (and (or (null normal) (%looks-up-p normal))
         (loop for (code . value) in (entity-handle-data curve)
               always (case code
                        ((10 11) (or (not (consp value)) (< (abs (%num (or (third value) 0))) 1d-6)))
                        (38 (< (abs (%num value)) 1d-6))
                        (t t))))))

(defun %curves-in-plane (host down)
  "Copies of the curves, and of the edges of solids, surfaces and regions, that lie in the plan after the motion DOWN; the newest first."
  (let ((*insert-parts* :curves))
    (loop for entity in (%selectable-entities host)
          append (loop for part in (cond ((member (entity-handle-kind entity) '(:text :mtext :attdef :hatch)) '())
                                         ((%with-sides-p entity)
                                          (loop for edge in (ignore-errors (%edges-to-snap entity))
                                                for groups = (%redge-groups edge (or (redge-axis edge) *z-axis*))
                                                collect (%made-entity entity (intern (cdr (first groups)) :keyword) groups)))
                                         (t (%edge-curves host entity)))
                       for flat = (%made-entity entity (entity-handle-kind part)
                                                (%moved-groups host (copy-tree (entity-handle-data part)) down))
                       when (%flat-in-plan-p flat) collect flat))))

(defun %redges-of-area-loop (host loop &key splines)
  "The edges of LOOP, or NIL when it has a part of a spline and SPLINES is not true."
  (let ((edges (area-loop-edges loop)))
    (if (and (= 2 (length edges)) (every #'area-edge-whole edges) (%area-loop-polyline-p loop))
        ;; the two halves of a circle
        (let* ((from (%3d (area-edge-from (first edges)))) (to (%3d (area-edge-to (first edges)))) (centre (%v* 1/2 (%v+ from to))))
          (list (%conic-redge centre (%v- from centre) 1 *z-axis* 0.0d0 +turn+)))
        (loop for edge in edges
              for smooth = (area-edge-smooth edge)
              append (cond ((null smooth)
                            (%redges-of-spans (list (cons (%3d (area-edge-from edge)) (area-edge-bulge edge)) (cons (%3d (area-edge-to edge)) 0.0d0))
                                              nil (%plane-axes *z-axis*) *z-axis*))
                           ((not (eq :ellipse (entity-handle-kind smooth)))
                            (let* ((form (and splines (%spline-form smooth))) (start (area-edge-start edge)) (end (and start (+ start (area-edge-sweep edge))))
                                   (curves (and form (%scurves-of-form (%form-part form (min start end) (max start end)))))
                                   (redges (mapcar #'%curve-redge curves)))
                              (unless redges (return nil))
                              (if (< end start) (%reversed-loop redges) redges)))
                           (t (let* ((whole (first (%redges-of-curve host smooth))) (sweep (area-edge-sweep edge)) (start (area-edge-start edge))
                                     (part (%conic-redge (redge-centre whole) (redge-major whole) (redge-ratio whole) (redge-axis whole)
                                                         (if (minusp sweep) (+ start sweep) start) (abs sweep))))
                                (list (if (minusp sweep) (%reversed-redge part) part)))))))))

(defun %region-face-of-loop (loop) (make-region-face :normal *z-axis* :loops (list loop)))

(defun %behind-a-solid-p (host point place)
  "Whether a solid has a side at POINT, or one that the view shows before PLACE, the point of the plane."
  (let ((way (%view-way host)) (off (< 1d-6 (%vlen (%v- point place)))))
    (loop for entity in (%selectable-entities host)
          thereis (and (%solid-p entity)
                       (let ((faces (%solid-faces (entity-handle-data entity) t)))
                         (or (and off (%faces-picked host faces point) t)
                             (loop for face in faces
                                   for slope = (if (eq :plane (sface-kind face)) (%dot-product way (sface-axis face)) 0)
                                   thereis (and (< 1d-9 (abs slope))
                                                (let ((far (/ (%dot-product (sface-axis face) (%v- (sface-centre face) place)) slope)))
                                                  (and (< 1d-6 far) (values (%in-face-p face (%v+ place (%v* far way))))))))))))))

(defun %face-around (host point)
  "The face, in the world, of the area in the plane of the UCS around the place where the view shows POINT, a point of the world. NIL
when there is none, and when a side of a solid is seen there; :SPLINE when a spline bounds it."
  (let* ((frame (%ucs-frame host)) (down (%frame-inverse frame)) (at (%move-point down (%3d point))) (way (%move-vector down (%view-way host))))
    (unless (< (abs (third way)) 1d-9)
      (let* ((place (%v- at (%v* (/ (third at) (third way)) way)))
             (*area-entities* (unless (%behind-a-solid-p host (%3d point) (%move-point (%frame-motion frame) place))
                                (reverse (%curves-in-plane host down))))
             (loops (and *area-entities* (%area-loops host (%xy place))))
             (edges (mapcar (lambda (loop) (%redges-of-area-loop host loop :splines t)) loops)))
        (cond ((null loops) nil)
              ((member nil edges) :spline)
              (t (let ((up (%frame-motion frame)))
                   ;; the outer one to the left, the islands to the right
                   (%mapped-face (make-region-face :normal *z-axis*
                                                   :loops (loop for loop in edges for first = t then nil
                                                                collect (if (eq first (plusp (%loop-area loop))) loop (%reversed-loop loop))))
                                 (lambda (point) (%move-point up point)) (lambda (vector) (%move-vector up vector))))))))))

(defun %profile-to-pull (host token)
  "(values PROFILE POINT) for the point TOKEN: what %MAKE-SOLIDS takes for the curve there, or for the area around it. NIL when there is
none, and :SPLINE as %FACE-AROUND. A number is no pick: AutoCAD takes it for a distance to wherever the cursor is."
  (multiple-value-bind (entity point) (and (not (%command-token-number token)) (%take-pick-as-given host (list token)))
    (when point
      (values (or (and entity (not (%with-sides-p entity))
                       (or (first (%outlines host (list entity))) (first (funcall '%surface-profiles host entity nil))))
                  (let ((face (%face-around host point)))
                    (if (region-face-p face) (list nil face) face)))
              point))))

(defun %cmd-presspull (host tokens)
  "PRESSPULL: a point in an area or on a curve, then the height, a number or a point, or RETURN for the last one; Multiple at either
prompt takes more of them until RETURN. It goes on with the next one until RETURN."
  (let ((*answers* tokens) (profiles '()) (base nil) (several nil))
    (labels ((next ()
               (let ((token (first *answers*)))
                 (when (or (null token) (%note-input-end token)) (setf *answers* '()) (throw 'no-more-answers t))
                 (pop *answers*)))
             (multiple-p (token) (%command-option-p token "m" "multiple"))
             (take (token)
               (multiple-value-bind (profile point) (%profile-to-pull host token)
                 (cond ((and profile (not (eq :spline profile))) (setf base point) (push profile profiles)
                        (when several (%region-notice host "~D selected, ~:*~D total" (length profiles))))
                       ((%input-ended-early-p))
                       ((eq :spline profile) (%command-notice host "PRESSPULL: clautolisp makes no solid of a part of a spline"))
                       (t (%command-notice host "PRESSPULL: pick on a curve or inside of a bounded area")))))
             (take-several ()
               (setf several t)
               (loop for token = (next) until (equal "" token) unless (multiple-p token) do (take token))
               (setf several nil))
             (rise (token)
               ;; how far the height that TOKEN gives goes, NIL when it is none
               (let ((point (%command-token-point token)))
                 (cond ((equal "" token) (%last-size host :height "EXTRUDE"))
                       ((%command-token-number token))
                       (point (%dot-product (%v- (%3d point) (%3d base)) (normal (first profiles)))))))
             (normal (profile) (if (consp profile) (rface-normal (second profile)) (funcall '%surface-profile-normal profile)))
             (pull (height)
               (%keep-size host :height "EXTRUDE" height)
               (let ((made (length profiles)))
                 (when (%make-solids host "PRESSPULL" (reverse profiles)
                                     (lambda (entity face) (declare (ignore entity)) (%extruded-faces face (%v* height (rface-normal face))))
                                     (lambda (profile) (funcall '%extruded-surface host profile nil height 0.0d0))
                                     #'%why-no-solid t)
                   (%region-notice host "~D extrusion~:P created" made)))
               (setf profiles '())))
      (catch 'no-more-answers
        (loop
          (let ((token (next)))
            (cond ((equal "" token) (return))
                  ((multiple-p token) (take-several))
                  (t (take token))))
          (loop while profiles
                do (let ((token (next)))
                     (if (multiple-p token)
                         (take-several)
                         (let ((height (rise token)))
                           (cond ((null height) (%command-notice host "PRESSPULL: a number or a point is wanted for the height"))
                                 ((< (abs height) 1d-9) (%command-notice host "PRESSPULL: the height must not be 0"))
                                 (t (pull (%num height)))))))))))
    *answers*))

(define-cador-command "PRESSPULL" '%cmd-presspull)
