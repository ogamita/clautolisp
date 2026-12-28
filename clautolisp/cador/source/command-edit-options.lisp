;;;; command-edit-options.lisp -- the editing commands with their options: OFFSET, COPY, SCALE, ROTATE,
;;;; ALIGN, LENGTHEN, JOIN, DIVIDE, MEASURE and XLINE.
;;;; Measured in AutoCAD 2022, BricsCAD V25.2 and V27: probes/sunset/probe-edit-options.lsp and -3.lsp.

(in-package #:clautolisp.cador)

(defun %report-edit-option (given autocad bricscad)
  (clautolisp.autolisp-runtime:report-vendor-divergence "edit-option" "COMMAND" given autocad bricscad))

(defun %curve-of (host entity)
  "The curve model of ENTITY, or NIL."
  (if (equal "0" (entity-handle-id entity))
      ;; a part of another entity, not in the drawing
      (clautolisp.autolisp-host:parse-curve-dxf (entity-handle-data entity))
      (clautolisp.autolisp-host:host-curve-descriptor host (handle->ename host (entity-handle-id entity)))))

(defun %curve-direction-at (curve point)
  "The angle of CURVE at its POINT."
  (let ((way (clautolisp.autolisp-host:curve-first-deriv
              curve (clautolisp.autolisp-host:curve-param-at-point curve point))))
    (atan (second way) (first way))))

(defun %take-length (tokens)
  "(values LENGTH TOKENS): a number, or the distance of two points."
  (let ((number (%command-token-number (first tokens))) (from (%command-token-point (first tokens))))
    (cond (number (values number (rest tokens)))
          ((and from (%command-token-point (second tokens)))
           (values (%vlen (%v- (%command-token-point (second tokens)) from)) (cddr tokens)))
          (t (values nil tokens)))))

;;; --- OFFSET --------------------------------------------------------------------------------------------

(defun %signed-offset (host entity side distance)
  "The distance, signed as %ENTITY-OFFSET wants it, that moves ENTITY toward the point SIDE: DISTANCE, or
with NIL as far as that point."
  (let ((data (entity-handle-data entity)) (side (%3d side)))
    (case (entity-handle-kind entity)
      ((:circle :arc)
       (let ((way (- (%vlen (%v- (%flat side) (%flat (%3d (%group data 10))))) (%num (%group data 40)))))
         (if distance (if (plusp way) distance (- distance)) way)))
      (t
       (let* ((line (member (entity-handle-kind entity) '(:line :xline)))
              (curve (unless line (%curve-of host entity)))
              (near (if line (%3d (%group data 10)) (clautolisp.autolisp-host:curve-closest-point curve side)))
              (way (cond ((eq :line (entity-handle-kind entity)) (%v- (%3d (%group data 11)) near))
                         (line (%3d (%group data 11)))
                         (t (clautolisp.autolisp-host:curve-first-deriv
                             curve (clautolisp.autolisp-host:curve-param-at-point curve near)))))
              (off (%v- side (%3d near)))
              (left (/ (- (* (first way) (second off)) (* (second way) (first off))) (max 1d-300 (%vlen (%flat way)))))
              (size (or distance (if line (abs left) (%vlen (%flat off))))))
         ;; a line goes to the left, a polyline to the right
         (if (eq (minusp left) (and line t)) (- size) size))))))

(defun %stands-on-the-plane-p (entity)
  "Whether ENTITY is a line that has no direction in the plane where OFFSET would move it."
  (and (eq :line (entity-handle-kind entity))
       (multiple-value-bind (a b) (%line-ends entity) (< (%distance-2d a b) 1d-9))))

(defun %offset-toward (host entity side distance)
  "The new entities beside ENTITY, or NIL when there is none."
  (handler-case (%offset-entities host entity (%num (%signed-offset host entity side distance)) t)
    (clautolisp.autolisp-runtime:autolisp-runtime-error () nil)))

(defun %cmd-offset (host tokens) (funcall '%call-in-its-plane host "OFFSET" tokens '%offset-objects))

(defun %offset-objects (host tokens)
  "OFFSET: Through, Erase and Layer, which stay; the distance; then an entity and a side, or Multiple and
sides until RETURN; Undo; RETURN or Exit."
  (let* ((kept (%sysvar-value host "OFFSETDIST" -1.0d0)) (distance (and (plusp kept) (%num kept))) (made '()))
    (loop
      (cond
        ((%command-option-p (first tokens) "t" "through") (pop tokens) (setf distance nil) (return))
        ((%command-option-p (first tokens) "e" "erase")
         (pop tokens)
         (cond ((%command-option-p (first tokens) "y" "yes") (pop tokens) (setf (getf (cador-edit-choices host) :offset-erases) t))
               ((%command-option-p (first tokens) "n" "no") (pop tokens) (setf (getf (cador-edit-choices host) :offset-erases) nil))
               (t (return-from %offset-objects tokens))))
        ((%command-option-p (first tokens) "l" "layer")
         (pop tokens)
         (cond ((%command-option-p (first tokens) "c" "current") (pop tokens) (setf (getf (cador-edit-choices host) :offset-layer) t))
               ((%command-option-p (first tokens) "s" "source") (pop tokens) (setf (getf (cador-edit-choices host) :offset-layer) nil))
               (t (return-from %offset-objects tokens))))
        ((equal (first tokens) "") (pop tokens) (return))
        (t (multiple-value-bind (length rest) (%take-length tokens)
             (unless (and length (plusp length)) (return-from %offset-objects tokens))
             (setf distance (%num length) tokens rest)
             (return)))))
    (host-set-derived-sysvar host "OFFSETDIST" (or distance -1.0d0))
    (labels ((beside (entity side erase)
               (let ((new (unless (or (funcall '%seen-from-its-edge-p host entity) (%stands-on-the-plane-p entity))
                            (%offset-toward host entity side distance))))
                 (when new
                   (when (getf (cador-edit-choices host) :offset-layer)
                     (dolist (one new) (%entity-set-group one 8 (%current-layer-name host))))
                   (when erase (%erase-entity-and-run host entity))
                   ;; Undo takes them all back in AutoCAD, the last one in BricsCAD
                   (if (%command-bricscad-p)
                       (loop for one in new
                             for old = (and erase entity) then nil
                             do (push (cons (list one) old) made))
                       (push (cons new (and erase entity)) made)))
                 (first (last new))))
             (undo ()
               (when made
                 (when (member (entity-handle-kind (first (first (first made)))) '(:spline))
                   (%report-edit-option "Undo of OFFSET after several new objects" "they are all taken back" "the last one is taken back"))
                 (destructuring-bind (new . old) (pop made)
                   (dolist (one new) (%erase-entity-and-run host one))
                   (when old (%set-entity-erased old nil))))))
      (loop
        (cond
          ((or (null tokens) (%note-input-end (first tokens))) (return))
          ((or (equal (first tokens) "") (%command-option-p (first tokens) "e" "exit")) (pop tokens) (return))
          ((%command-option-p (first tokens) "u" "undo") (pop tokens) (undo))
          (t (multiple-value-bind (entity pick rest) (%take-pick host tokens)
               (unless entity (return))
               (setf pick (or (%command-token-point (first tokens)) pick) tokens rest)
               (let ((erase (getf (cador-edit-choices host) :offset-erases))
                     (multiple (when (%command-option-p (first tokens) "m" "multiple") (pop tokens) t)))
                 (loop
                   (let ((side (%command-token-point (first tokens))))
                     (cond (side (pop tokens)
                                 (setf side (funcall '%on-the-plane-as-seen host entity side))
                                 (let ((new (beside entity side erase)))
                                   ;; BricsCAD counts the pick of a line or a circle, not the side
                                   (when (and pick (%command-bricscad-p)
                                              (not (member (entity-handle-kind entity) '(:lwpolyline :polyline))))
                                     (setf *command-last-point* (%3d pick)))
                                   (unless multiple (return))
                                   (when new (setf entity new erase nil))))
                           ((%command-option-p (first tokens) "u" "undo") (pop tokens) (undo))
                           (t (when (and multiple (equal (first tokens) "")) (pop tokens))
                              (%note-input-end (first tokens))
                              (return)))))))))))
    tokens))

;;; --- COPY, SCALE, ROTATE --------------------------------------------------------------------------------

(defun %cmd-copy (host tokens)
  "COPY: object selection, RETURN; Displacement and one vector, or a base point and RETURN for the same;
or a base point and a second one; with Multiple, one point after another until RETURN, and Undo. Array makes
several copies on a line. AutoCAD has no mOde in a COMMAND."
  (multiple-value-bind (entities tokens) (%command-selection host tokens)
    (let ((multiple nil) (steps '()))
      (loop
        (cond ((%command-option-p (first tokens) "m" "multiple") (pop tokens) (setf multiple t))
              ((%command-option-p (first tokens) "o" "mode")
               (%report-edit-option "COPY mOde" "the option is refused" "the option is taken")
               (unless (%command-bricscad-p) (return-from %cmd-copy tokens))
               (pop tokens)
               (cond ((%command-option-p (first tokens) "s" "single") (pop tokens) (setf multiple nil))
                     ((%command-option-p (first tokens) "m" "multiple") (pop tokens) (setf multiple t))
                     (t (return-from %cmd-copy tokens)))
               (ignore-errors (host-setvar host "COPYMODE" (if multiple 0 1))))
              (t (return))))
      (let ((base (%command-token-point (first tokens))))
        (flet ((copy (vector)
                 (loop for entity in (funcall '%hatches-first entities)
                       collect (%copy-moved host entity (apply #'%translation vector) :in-command t))))
          (cond
            ((or (%command-option-p (first tokens) "d" "displacement") (equal (first tokens) "") (and base (equal (second tokens) "")))
             (multiple-value-bind (vector rest) (%take-kept-displacement host :copy-displacement tokens)
               (when vector (copy vector))
               (setf tokens rest)))
            (base
             (pop tokens)
             (loop
               (let ((to (%command-token-point (first tokens))))
                 (cond
                   (to (pop tokens) (push (copy (%v- to base)) steps))
                   ((%command-option-p (first tokens) "a" "array")
                    (let* ((items (%command-token-number (second tokens)))
                           (fit (and items (%command-option-p (third tokens) "f" "fit")))
                           (rest (if fit (cdddr tokens) (cddr tokens)))
                           (to (and items (<= 2 items) (%command-token-point (first rest)))))
                      (unless to (return))
                      (setf tokens (rest rest))
                      (let ((vector (%v* (/ 1 (if fit (1- (round items)) 1)) (%v- to base))))
                        (push (loop for i from 1 below (round items) append (copy (%v* i vector))) steps))))
                   ((%command-option-p (first tokens) "u" "undo")
                    (pop tokens)
                    (mapc (lambda (new) (%erase-entity-and-run host new)) (pop steps)))
                   ((or (equal (first tokens) "") (%command-option-p (first tokens) "e" "exit")) (pop tokens) (return))
                   (t (return)))
                 (unless multiple (return))))
             (when multiple (setf *command-last-point* base)))))))
    tokens))

(defun %take-new-length (base tokens)
  "(values LENGTH TOKENS): a number, a point seen from BASE, or Points and two of them."
  (if (%command-option-p (first tokens) "p" "points")
      (let ((kept *command-last-point*))
        (multiple-value-prog1 (%take-length (rest tokens))
          (setf *command-last-point*
                (or (and (%command-bricscad-p) (%command-token-point (third tokens))) kept))))
      (values (%command-token-distance (first tokens) base) (rest tokens))))

(defun %factor-by-point (host entities base point)
  "The factor that POINT gives SCALE, and its distance from BASE: this is half the longest side of the box of ENTITIES times the
factor (probe-displacement.lsp, probe-edit-options-2.lsp)."
  (let* ((distance (%vlen (%v- (%3d point) (%3d base))))
         (size (reduce #'max (nth-value 1 (%box-of-selection host entities)))))
    (values (if (< 1d-9 size) (/ (* 2 distance) size) distance) distance)))

(defun %cmd-scale (host tokens)
  "SCALE: object selection, RETURN, base point; Copy; the factor, a point (%FACTOR-BY-POINT), or Reference with the length
there is and the new one."
  (multiple-value-bind (entities tokens) (%command-selection host tokens)
    (let ((base (%command-token-point (first tokens))) (copy nil) (factor nil) (kept nil))
      (unless base (return-from %cmd-scale tokens))
      (pop tokens)
      (when (%command-option-p (first tokens) "c" "copy") (pop tokens) (setf copy t))
      (cond
        ((%command-option-p (first tokens) "r" "reference")
         (multiple-value-bind (old rest)
             (if (equal (second tokens) "")
                 (let ((last (getf (cador-edit-choices host) :scale-reference 1)))
                   (%report-edit-option "SCALE Reference with RETURN" "the length 1" "the length of the last one")
                   (values (if (%command-bricscad-p) last 1) (cddr tokens)))
                 (%take-length (rest tokens)))
           (when (and old (/= 0 old))
             (setf (getf (cador-edit-choices host) :scale-reference) old)
             (multiple-value-bind (new rest) (%take-new-length base rest)
               (when new (setf factor (/ new old) tokens rest))))))
        (t (cond ((equal (first tokens) "") (setf factor (getf (cador-edit-choices host) :scale 1)))
                 ((%command-token-number (first tokens)) (setf factor (%command-token-number (first tokens))))
                 ((%command-token-point (first tokens))
                  (multiple-value-bind (by distance) (%factor-by-point host entities base (%command-token-point (first tokens)))
                    ;; BricsCAD keeps the distance for RETURN
                    (setf factor by kept (and (%command-bricscad-p) distance)))))
           (when factor (pop tokens))))
      (when (and factor (plusp factor))
        (setf (getf (cador-edit-choices host) :scale) (or kept factor))
        (dolist (entity entities)
          (if copy
              (%copy-moved host entity (%scaling base (%num factor)) :in-command t)
              (%entity-scale host entity base factor))))
      tokens)))

(defun %cmd-rotate (host tokens)
  "ROTATE: object selection, RETURN, base point; Copy; the angle, in degrees or by a point, RETURN for the
one of the last ROTATE, or Reference: the angle there is, by a number or by two points, and the new one, by a number or by a point from the base."
  (multiple-value-bind (entities tokens) (%command-selection host tokens)
    (let ((base (%command-token-point (first tokens))) (copy nil) (angle nil))
      (unless base (return-from %cmd-rotate tokens))
      (pop tokens)
      (when (%command-option-p (first tokens) "c" "copy") (pop tokens) (setf copy t))
      (if (%command-option-p (first tokens) "r" "reference")
          (multiple-value-bind (degrees rest) (%reference-angle base (rest tokens))
            (setf tokens rest angle (and degrees (* degrees (/ pi 180)))))
          (when (setf angle (if (equal (first tokens) "")
                                (getf (cador-edit-choices host) :rotation 0.0d0)
                                (%command-token-angle (first tokens) base)))
            (pop tokens)))
      (when angle
        (setf (getf (cador-edit-choices host) :rotation) angle)
        (let ((motion (%rotation base (%command-direction '(0.0d0 0.0d0 1.0d0)) angle)))
          (dolist (entity entities)
            (if copy
                (%copy-moved host entity motion :in-command t)
                (%move-entity host entity motion)))))
      tokens)))

;;; --- ALIGN ----------------------------------------------------------------------------------------------

(defun %align-axes (origin along side)
  "The axes of the plane of three points, the first toward ALONG; NIL when they are on one line."
  (let* ((x (%vunit (%v- (%3d along) (%3d origin)))) (z (%cross-product x (%v- (%3d side) (%3d origin)))))
    (when (< 1d-9 (%vlen z))
      (let ((z (%vunit z))) (list x (%cross-product z x) z)))))

(defun %turn-toward (host entity base from to)
  "Turn ENTITY about BASE, by the least angle that brings the direction FROM to TO."
  (when (and (< 1d-12 (%vlen from)) (< 1d-12 (%vlen to)))
    (let* ((from (%vunit from)) (to (%vunit to)) (across (%cross-product from to)) (up (%command-direction '(0.0d0 0.0d0 1.0d0)))
           (axis (cond ((< 1d-12 (%vlen across)) (%vunit across))
                       ;; the other way round: about the axis Z of the UCS, as far as it is square to them
                       ((< 1d-9 (%vlen (%cross-product from up)))
                        (%vunit (%cross-product (%cross-product from up) from)))
                       (t (%command-direction '(1.0d0 0.0d0 0.0d0)))))
           (angle (atan (%vlen across) (%dot-product from to))))
      (unless (zerop angle) (%move-entity host entity (%rotation (%3d base) axis angle))))))

(defun %cmd-align (host tokens)
  "ALIGN: object selection, RETURN; one pair of points moves, two turn too, and may scale to fit; three turn in
space."
  (multiple-value-bind (entities tokens) (%command-selection host tokens)
    (let ((points '()) (start *command-last-point*) (scale 1))
      (loop until (= 6 (length points))
            do (let ((point (%command-token-point (first tokens))))
                 (cond (point (pop tokens) (push point points))
                       ((and points (evenp (length points)) (equal (first tokens) "")) (pop tokens) (return))
                       (t (return-from %cmd-align tokens)))))
      (destructuring-bind (s1 d1 &optional s2 d2 s3 d3) (reverse points)
        (when d3
          (let ((from (%align-axes s1 s2 s3)) (to (%align-axes d1 d2 d3)))
            (when (and from to)
              (let ((motion (make-motion
                             :base (%3d s1) :target (%3d d1)
                             :linear (loop for row in (apply #'mapcar #'list to)
                                           collect (loop for column in (apply #'mapcar #'list from)
                                                         collect (%dot-product row column))))))
                (dolist (entity entities) (%move-entity host entity motion)))))
          (unless (%command-bricscad-p) (setf *command-last-point* start))
          (return-from %cmd-align tokens))
        (when (= 4 (length points))
          (cond ((%command-option-p (first tokens) "y" "yes")
                 (pop tokens)
                 (setf scale (/ (%vlen (%v- d2 d1)) (max 1d-300 (%vlen (%v- s2 s1))))))
                ((or (equal (first tokens) "") (%command-option-p (first tokens) "n" "no")) (pop tokens))
                (t (return-from %cmd-align tokens))))
        (dolist (entity entities)
          (when s2
            (let ((from (%v- (%3d s2) (%3d s1))) (to (%v- (%3d d2) (%3d d1))))
              (if (and (null *command-ucs*) (< (+ (abs (third from)) (abs (third to))) 1d-12))
                  (%entity-rotate-one host entity (first s1) (second s1) (- (%point-angle d1 d2) (%point-angle s1 s2)))
                  (%turn-toward host entity s1 from to))))
          (apply #'%entity-translate host entity (%v- (%3d d1) (%3d s1)))
          (unless (= 1 scale) (%entity-scale host entity d1 scale))))
      (unless (%command-bricscad-p) (setf *command-last-point* start)))
    tokens))

;;; --- 3DALIGN --------------------------------------------------------------------------------------------
;;; Measured on AutoCAD 2022, which alone has it: probes/sunset/probe-align-and-blend-2.lsp and probe-align-3.lsp.

(defun %3dalign-axes (points target)
  "The axes of the plane of one to three POINTS. The x axis is that of the UCS without a second point; without a third
one the y axis is horizontal in the UCS. NIL for points on one line and, for the TARGET, which AutoCAD does not take,
when the x axis is neither horizontal nor vertical and there is no third point."
  (destructuring-bind (origin &optional along side) points
    (let* ((up (%command-direction '(0 0 1)))
           (x (if along (%v- along origin) (%command-direction '(1 0 0)))))
      (cond ((> 1d-9 (%vlen x)) nil)
            (side (%align-axes origin (%v+ origin x) side))
            (t (let* ((x (%vunit x)) (level (%cross-product up x)) (upright (> 1d-9 (%vlen level))))
                 (unless (and target (not upright) (< 1d-9 (abs (%dot-product up x))))
                   (let ((y (if upright (%command-direction '(0 1 0)) (%vunit level))))
                     (list x y (%cross-product x y))))))))))

(defun %cmd-3dalign (host tokens)
  "3DALIGN: a selection, RETURN; Copy; one to three points of the objects, Continue or RETURN after the first or the
second; then their places, eXit or RETURN after the first or the second."
  (multiple-value-bind (entities tokens) (%command-selection host tokens)
    (let ((copy (when (%command-option-p (first tokens) "c" "copy") (pop tokens) t)))
      (flet ((points (&rest words)
               ;; one to three points
               (loop with points = '()
                     do (let ((point (and tokens (%command-token-point (first tokens)))))
                          (cond (point (pop tokens) (push (%3d point) points)
                                       (when (= 3 (length points)) (return (reverse points))))
                                ((and points tokens
                                      (or (equal "" (first tokens)) (apply #'%command-option-p (first tokens) words)))
                                 (pop tokens)
                                 (return (reverse points)))
                                (t (return nil)))))))
        (let* ((from (points "c" "continue")) (to (and from (points "x" "exit"))))
          (when to
            (let ((axes (%3dalign-axes from nil)) (new (%3dalign-axes to t)))
              (when (and axes new)
                (let ((motion (make-motion
                               :base (first from) :target (first to)
                               :linear (loop for row in (apply #'mapcar #'list new)
                                             collect (loop for column in (apply #'mapcar #'list axes)
                                                           collect (%dot-product row column))))))
                  (dolist (entity entities)
                    (if copy
                        (%copy-moved host entity motion :in-command t)
                        (%move-entity host entity motion)))))))
          tokens)))))

;;; --- LENGTHEN -------------------------------------------------------------------------------------------

(defun %lengthened (host entity pick new-length new-angle)
  "Make ENTITY, a line, an arc or an open polyline, as long as NEW-LENGTH gives from its length, or its angle
as NEW-ANGLE does, at the end that is nearest to PICK."
  (let ((data (entity-handle-data entity)))
    (case (entity-handle-kind entity)
      (:line
       (when new-length
         (let* ((a (%3d (%group data 10))) (b (%3d (%group data 11)))
                (at-b (< (%distance-2d pick b) (- (%distance-2d pick a) 1d-9)))
                (from (if at-b a b)) (to (if at-b b a))
                (length (funcall new-length (%vlen (%v- to from)))))
           (when (minusp length)
             (%report-edit-option "LENGTHEN by more than the line has" "nothing" "a line the other way"))
           (when (or (plusp length) (and (minusp length) (%command-bricscad-p)))
             (%entity-set-group entity (if at-b 11 10) (%v+ from (%v* length (%vunit (%v- to from)))))))))
      (:arc
       (let* ((centre (%3d (%group data 10))) (radius (%num (%group data 40)))
              (from (%num (%group data 50))) (to (%num (%group data 51)))
              (sweep (mod (- to from) (* 2 pi)))
              (angle (if new-angle (funcall new-angle sweep) (/ (funcall new-length (* radius sweep)) radius)))
              (at (%point-angle centre pick))
              (at-end (<= (abs (%half-turn (- at to))) (abs (%half-turn (- at from))))))
         (when (< 0 angle (* 2 pi))
           (if at-end
               (%entity-set-group entity 51 (mod (+ from angle) (* 2 pi)))
               (%entity-set-group entity 50 (mod (- to angle) (* 2 pi)))))))
      (:lwpolyline
       (when (and new-length (not (logtest 1 (%group data 70 0))))
         (%lengthen-polyline host entity pick new-length))))))

(defun %lengthened-segment (fixed end bulge length more)
  "(values POINT BULGE) of the segment from FIXED to END, which is LENGTH long, once it is longer by MORE."
  (if (zerop bulge)
      (values (%v+ fixed (%v* (+ length more) (%vunit (%v- end fixed)))) 0.0d0)
      (let* ((chord (%v- end fixed)) (sweep (* 4 (atan bulge))) (turn (* sweep (/ more length)))
             (offset (/ (- 1 (* bulge bulge)) (* 4 bulge)))
             (centre (list (- (/ (+ (first fixed) (first end)) 2) (* offset (second chord)))
                           (+ (/ (+ (second fixed) (second end)) 2) (* offset (first chord)))))
             (arm (%v- end centre)))
        (values (list (+ (first centre) (- (* (cos turn) (first arm)) (* (sin turn) (second arm))))
                      (+ (second centre) (+ (* (sin turn) (first arm)) (* (cos turn) (second arm)))))
                (tan (/ (+ sweep turn) 4))))))

(defun %segment-length (from to bulge)
  (let ((chord (%vlen (%v- to from))) (half (* 2 (atan (abs bulge)))))
    (if (zerop bulge) chord (/ (* chord half) (sin half)))))

(defun %lengthen-polyline (host entity pick new-length)
  "Make the polyline ENTITY longer or shorter at its end that is nearest to PICK: along its segment there,
and without the segments that are too much."
  (multiple-value-bind (head vertices tail) (%split-lwpolyline (entity-handle-data entity))
    (flet ((at (vertex) (%flat (mapcar #'%num (cdr (first vertex)))))
           (bulge (vertex) (%num (%group vertex 42 0.0d0))))
      (let* ((at-end (<= (%distance-2d pick (at (car (last vertices)))) (%distance-2d pick (at (first vertices)))))
             (whole (clautolisp.autolisp-host:curve-length (%curve-of host entity)))
             (more (- (funcall new-length whole) whole))
             (path (mapcar #'copy-tree (if at-end (reverse vertices) vertices))))
        (when (plusp (+ whole more))
          (loop
            (destructuring-bind (end next &rest others) path
              ;; the bulge is with the vertex that comes first in the curve
              (let* ((holder (if at-end next end)) (sign (if at-end 1 -1)) (bulge (* sign (bulge holder)))
                     (length (%segment-length (at next) (at end) bulge)))
                (cond
                  ((and others (<= (+ length more) 0)) (incf more length) (pop path))
                  (t (multiple-value-bind (point new) (%lengthened-segment (at next) (at end) bulge length more)
                       (setf (cdr (first end)) (append point (nthcdr 2 (cdr (first end)))))
                       (unless (zerop bulge) (setf (cdr (assoc 42 holder)) (* sign new))))
                     (return))))))
          (let ((kept (if at-end (reverse path) path)))
            (setf (entity-handle-data entity)
                  (append (%put-group head 90 (length kept)) (apply #'append kept) tail))
            (%note-entity-modified entity)))))))

(defun %cmd-lengthen (host tokens) (funcall '%call-in-its-plane host "LENGTHEN" tokens '%lengthen-objects))

(defun %lengthen-objects (host tokens)
  "LENGTHEN: DElta, Percent or Total, a length or Angle and one; then picks until RETURN, and Undo."
  (let ((mode (cond ((%command-option-p (first tokens) "de" "delta") :delta)
                    ((%command-option-p (first tokens) "t" "total") :total)
                    ((%command-option-p (first tokens) "p" "percent") :percent)))
        (done '()) (start *command-last-point*))
    (unless mode (return-from %lengthen-objects tokens))
    (pop tokens)
    (let* ((by-angle (and (not (eq mode :percent)) (%command-option-p (first tokens) "a" "angle") (pop tokens) t))
           (amount (%command-token-number (first tokens)))
           (change (when amount
                     (let ((amount (if by-angle (* amount (/ pi 180)) amount)))
                       (lambda (size)
                         (ecase mode (:delta (+ size amount)) (:total amount) (:percent (/ (* size amount) 100))))))))
      (unless amount (return-from %lengthen-objects tokens))
      (pop tokens)
      (loop
        (cond
          ((or (null tokens) (%note-input-end (first tokens))) (return))
          ((equal (first tokens) "") (pop tokens) (return))
          ((%command-option-p (first tokens) "u" "undo")
           (pop tokens)
           (when done (destructuring-bind (entity . data) (pop done)
                        (setf (entity-handle-data entity) data)
                        (%note-entity-modified entity))))
          (t (multiple-value-bind (entity pick rest) (%take-pick host tokens)
               (unless pick (return))
               (setf tokens rest)
               (when entity
                 (push (cons entity (copy-tree (entity-handle-data entity))) done)
                 (%lengthened host entity pick (unless by-angle change) (when by-angle change)))))))
      (unless (%command-bricscad-p) (setf *command-last-point* start)))
    tokens))

;;; --- JOIN -----------------------------------------------------------------------------------------------

(defun %join-lines (host source lines)
  "Make the line SOURCE as long as it and those of LINES that are on it; these go. T when there are some."
  (let* ((a (%3d (%entity-group-value source 10)))
         (way (%vunit (%v- (%3d (%entity-group-value source 11)) a)))
         (along (lambda (point) (reduce #'+ (mapcar #'* way (%v- point a)))))
         (on-it (lambda (point) (< (%vlen (%v- (%v- point a) (%v* (funcall along point) way))) 1d-9)))
         (ends (lambda (line) (list (%3d (%entity-group-value line 10)) (%3d (%entity-group-value line 11)))))
         (joined (remove-if-not (lambda (line) (every on-it (funcall ends line))) lines)))
    (when joined
      (let ((places (mapcar along (mapcan ends (copy-list (cons source joined))))))
        (%entity-set-group source 10 (%v+ a (%v* (reduce #'min places) way)))
        (%entity-set-group source 11 (%v+ a (%v* (reduce #'max places) way))))
      (dolist (line joined) (%erase-entity-and-run host line))
      t)))

(defun %join-arcs (host source arcs)
  "Make the arc SOURCE go on, counter-clockwise, to the end of the last of ARCS on its circle; these go."
  (let* ((from (%num (%entity-group-value source 50)))
         (turn (lambda (angle) (mod (- angle from) (* 2 pi))))
         (joined (remove-if-not
                  (lambda (arc)
                    (and (< (%vlen (%v- (%3d (%entity-group-value arc 10)) (%3d (%entity-group-value source 10)))) 1d-9)
                         (< (abs (- (%entity-group-value arc 40) (%entity-group-value source 40))) 1d-9)))
                  arcs)))
    (when joined
      (let ((end (reduce #'max (mapcar (lambda (arc) (funcall turn (%num (%entity-group-value arc 51))))
                                       (cons source joined)))))
        (%entity-set-group source 51 (mod (+ from end) (* 2 pi))))
      (dolist (arc joined) (%erase-entity-and-run host arc))
      t)))

(defun %join-closed (host tokens)
  "An arc and cLose make a circle, on AutoCAD: the TOKENS after them, or NIL when they are something else."
  (multiple-value-bind (entity pick rest) (%take-pick host tokens)
    (declare (ignore pick))
    (when (and entity (eq :arc (entity-handle-kind entity)) (%command-option-p (first rest) "l" "close"))
      (%report-edit-option "JOIN cLose of an arc" "a circle" "the arc")
      (unless (%command-bricscad-p)
        (let ((data (entity-handle-data entity)))
          (%erase-entity-and-run host entity)
          (%command-entity host (list (cons 0 "CIRCLE") (cons 100 "AcDbEntity") (cons 100 "AcDbCircle")
                                      (cons 8 (%group data 8)) (assoc 10 data) (assoc 40 data)))))
      (rest rest))))

(defun %cmd-join (host tokens) (funcall '%call-in-its-plane host "JOIN" tokens '%join-objects))

(defun %join-objects (host tokens)
  "JOIN: the source, then what is joined to it, until RETURN: lines on the same line, arcs of the same
circle, or what meets a polyline."
  (let ((closed (%join-closed host tokens)))
    (when closed (return-from %join-objects closed)))
  (multiple-value-bind (entities rest) (%command-selection host tokens)
    (let* ((source (first entities)) (others (rest entities)) (kind (and source (entity-handle-kind source))))
      (flet ((of-kind (kind) (remove kind others :key #'entity-handle-kind :test-not #'eq)))
        (when others
          (cond
            ((member kind '(:lwpolyline :polyline)) (%pedit-join host source others))
            ((and (eq kind :line) (%join-lines host source (of-kind :line))))
            ((and (eq kind :arc) (%join-arcs host source (of-kind :arc))))
            ((member kind '(:line :arc))
             (%report-edit-option "JOIN of a line or an arc and what only meets it" "nothing is joined" "a polyline")
             (when (%command-bricscad-p)
               (let ((polyline (%polyline-of-curve host source)))
                 (when polyline (%pedit-join host (%last-entity host) others)))))))))
    rest))

(defun %last-entity (host)
  (cador-find-entity-by-handle host (ename->handle (host-entlast host) 'command host)))

;;; --- DIVIDE and MEASURE ---------------------------------------------------------------------------------

(defun %place-along (host entity curve distances block aligned)
  "A POINT, or the BLOCK, at each of DISTANCES along CURVE."
  (dolist (distance distances)
    (let* ((point (%3d (clautolisp.autolisp-host:curve-point-at-dist curve distance)))
           (layer (cons 8 (%entity-group-value entity 8)))
           (normal (%3d (%group (entity-handle-data entity) 210 '(0 0 1)))) (flat (equal normal '(0.0d0 0.0d0 1.0d0))))
      (%command-entity
       host
       (cond
         ((and (not flat) (not block))
          ;; the curve has its points in its plane; the point stands in it on AutoCAD, turned back from the x axis of the UCS
          (%report-edit-option "DIVIDE or MEASURE of an object that is not in the plan" "the points have its normal"
                               "the points have the normal of the world")
          (append (list (cons 0 "POINT") layer
                        (cons 10 (if (%own-normal entity) (%plane->world (%plane-axes (%vunit normal)) point) point)))
                  (unless (%command-bricscad-p)
                    (list (cons 50 (- (%ucs-turn normal))) (cons 210 normal)))))
         ((not flat)
          (let ((axes (%plane-axes (%vunit normal))) (own (%own-normal entity)))
            (list (cons 0 "INSERT") (cons 100 "AcDbEntity") (cons 100 "AcDbBlockReference") layer (cons 2 block)
                  (cons 10 (if own point (%world->plane axes point))) (cons 41 1.0d0) (cons 42 1.0d0) (cons 43 1.0d0)
                  (cons 50 (cond ((not aligned) 0.0d0)
                                 (own (mod (%curve-direction-at curve point) (* 2 pi)))
                                 (t (let ((way (%world->plane axes (clautolisp.autolisp-host:curve-first-deriv
                                                                    curve (clautolisp.autolisp-host:curve-param-at-point curve point)))))
                                      (mod (atan (second way) (first way)) (* 2 pi))))))
                  (cons 210 normal))))
         (t
       (if block
           (append (list (cons 0 "INSERT") (cons 100 "AcDbEntity") (cons 100 "AcDbBlockReference") layer (cons 2 block)
                         (cons 10 point) (cons 41 1.0d0) (cons 42 1.0d0) (cons 43 1.0d0))
                   (list (cons 50 (if aligned (mod (%curve-direction-at curve point) (* 2 pi)) 0.0d0))))
           (list (cons 0 "POINT") layer (cons 10 point)))))))))

(defun %cmd-along (host tokens distances)
  "DIVIDE and MEASURE: an entity; Block, its name and whether it is aligned; the number DISTANCES makes the
places of, from the length, the closed curve or not, and whether the pick is nearer to the end."
  (multiple-value-bind (entity pick rest) (%take-pick host tokens)
    (let ((curve (and entity (%curve-of host entity))) (block nil) (aligned nil) (start *command-last-point*))
      (unless curve (return-from %cmd-along tokens))
      (setf tokens rest)
      (when (%command-option-p (first tokens) "b" "block")
        (setf block (%plain-string-token (second tokens)))
        (unless (and block (cador-find-table-record host :block-record block))
          (%note-refused-input "the block ~A, for DIVIDE or MEASURE" (second tokens))
          (return-from %cmd-along (cddr tokens)))
        (setf tokens (cddr tokens))
        (cond ((or (equal (first tokens) "") (%command-option-p (first tokens) "y" "yes")) (setf aligned t))
              ((%command-option-p (first tokens) "n" "no"))
              (t (return-from %cmd-along tokens)))
        (pop tokens))
      (let ((number (%command-token-number (first tokens))) (length (clautolisp.autolisp-host:curve-length curve)))
        (unless number (return-from %cmd-along tokens))
        (pop tokens)
        (let* ((closed (clautolisp.autolisp-host:curve-closed-p curve))
               (from-end (and pick (not closed)
                              (< (%distance-2d pick (clautolisp.autolisp-host:curve-end-point curve))
                                 (%distance-2d pick (clautolisp.autolisp-host:curve-start-point curve))))))
          (%place-along host entity curve (funcall distances number length closed from-end) block aligned)))
      (if (and pick (%command-bricscad-p))
          (setf *command-last-point* (%3d pick))
          (setf *command-last-point* start))
      tokens)))

(defun %cmd-divide (host tokens)
  "On a closed curve AutoCAD begins with its start, BricsCAD ends with it."
  (%cmd-along host tokens
              (lambda (number length closed from-end)
                (declare (ignore from-end))
                (let ((number (round number)))
                  (when (<= 2 number)
                    (loop for i from (if (and closed (not (%command-bricscad-p))) 0 1)
                            to (if (and closed (%command-bricscad-p)) number (1- number))
                          collect (/ (* length i) number)))))))

(defun %cmd-measure (host tokens)
  "From the end that is nearest to the pick; AutoCAD makes them in the order of the curve all the same."
  (%cmd-along host tokens
              (lambda (step length closed from-end)
                (declare (ignore closed))
                (when (plusp step)
                  (let ((places (loop for d = step then (+ d step) while (<= d (+ length 1d-9)) collect (min d length))))
                    (cond ((not from-end) places)
                          ((%command-bricscad-p) (mapcar (lambda (d) (- length d)) places))
                          (t (reverse (mapcar (lambda (d) (- length d)) places)))))))))

;;; --- XLINE ----------------------------------------------------------------------------------------------

(defun %make-xline (host point direction)
  (%command-entity host (list (cons 0 "XLINE") (cons 100 "AcDbEntity") (cons 100 "AcDbXline")
                              (cons 8 (%current-layer-name host))
                              (cons 10 point) (cons 11 (%vunit (%3d direction))))))

(defun %direction-of-pick (host entity pick)
  "The direction of the line ENTITY, or of the segment at PICK."
  (let ((data (entity-handle-data entity)))
    (case (entity-handle-kind entity)
      (:line (%v- (%3d (%group data 11)) (%3d (%group data 10))))
      ((:xline :ray) (%3d (%group data 11)))
      (t (let ((curve (and pick (%curve-of host entity))))
           (when curve
             (%spatial (%direction (%curve-direction-at
                                    curve (clautolisp.autolisp-host:curve-closest-point curve (%3d pick)))))))))))

(defun %direction-in-ucs (host entity pick)
  "%DIRECTION-OF-PICK in the UCS, which XLINE draws in."
  (let ((way (%direction-of-pick host entity pick)))
    (and way (%v- (%into-ucs way) (%into-ucs '(0.0d0 0.0d0 0.0d0))))))

(defun %cmd-xline (host tokens)
  "XLINE: a point and points it goes through; or Hor, Ver or Ang, and points; Bisect, the vertex, the start
and ends; Offset, a distance or Through, and entities with a side."
  (flet ((option (&rest names) (when (apply #'%command-option-p (first tokens) names) (pop tokens) t)))
    (let ((direction (cond ((option "h" "hor") (list 1.0d0 0.0d0 0.0d0))
                           ((option "v" "ver") (list 0.0d0 1.0d0 0.0d0))
                           ((option "a" "ang")
                            (let ((from 0))
                              (when (option "r" "reference")
                                (multiple-value-bind (entity pick rest) (%take-pick host tokens)
                                  (let ((way (and entity (%direction-in-ucs host entity pick))))
                                    (unless way (return-from %cmd-xline tokens))
                                    (setf tokens rest from (atan (second way) (first way))))))
                              (let ((angle (%command-token-number (first tokens))))
                                (unless angle (return-from %cmd-xline tokens))
                                (pop tokens)
                                (%spatial (%direction (+ from (* angle (/ pi 180)))))))))))
      (cond
        (direction
         (multiple-value-bind (points rest) (%take-points tokens)
           (dolist (point points) (%make-xline host point (copy-list direction)))
           rest))
        ((option "b" "bisect")
         (let ((vertex (%command-token-point (first tokens))) (start (%command-token-point (second tokens))))
           (unless (and vertex start) (return-from %cmd-xline tokens))
           (multiple-value-bind (ends rest) (%take-points (cddr tokens))
             (dolist (end ends)
               (let* ((from (%point-angle vertex start)) (turn (%half-turn (- (%point-angle vertex end) from))))
                 (%make-xline host vertex (%direction (+ from (/ turn 2))))))
             (setf *command-last-point* vertex)
             rest)))
        ((option "o" "offset")
         (let ((distance nil))
           (unless (option "t" "through")
             (multiple-value-setq (distance tokens) (%take-length tokens))
             (unless distance (return-from %cmd-xline tokens)))
           (loop
             (when (or (null tokens) (%note-input-end (first tokens))) (return))
             (when (equal (first tokens) "") (pop tokens) (return))
             (multiple-value-bind (entity pick rest) (%take-pick host tokens)
               (let ((way (and entity (%direction-in-ucs host entity pick)))
                     (side (%command-token-point (first rest))))
                 (unless way (return))
                 (setf tokens rest)
                 (unless side (return))
                 (pop tokens)
                 (let* ((on (%into-ucs (if (member (entity-handle-kind entity) '(:line :xline :ray))
                                           (%3d (%entity-group-value entity 10))
                                           (%3d pick))))
                        (off (%v- side on)) (unit (%vunit way))
                        (left (- (* (first unit) (second off)) (* (second unit) (first off)))))
                   (%make-xline host
                                (if distance
                                    (%v+ on (%v* (if (minusp left) (- distance) distance)
                                                 (list (- (second unit)) (first unit) 0.0d0)))
                                    side)
                                way)))))
           tokens))
        (t (let ((base (%command-token-point (first tokens))))
             (unless base (return-from %cmd-xline tokens))
             (multiple-value-bind (throughs rest) (%take-points (rest tokens))
               (dolist (point throughs) (%make-xline host base (%v- point base)))
               rest)))))))

(define-cador-command "OFFSET"   '%cmd-offset)
(define-cador-command "COPY"     '%cmd-copy)
(define-cador-command "SCALE"    '%cmd-scale)
(define-cador-command "ROTATE"   '%cmd-rotate)
(define-cador-command "ALIGN"    '%cmd-align)
(define-cador-command "3DALIGN"  '%cmd-3dalign)
(define-cador-command "LENGTHEN" '%cmd-lengthen)
(define-cador-command "JOIN"     '%cmd-join)
(define-cador-command "DIVIDE"   '%cmd-divide)
(define-cador-command "MEASURE"  '%cmd-measure)
(define-cador-command "XLINE"    '%cmd-xline)
