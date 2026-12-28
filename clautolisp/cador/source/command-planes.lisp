;;;; command-planes.lisp -- TRIM, EXTEND, BREAK, LENGTHEN, OFFSET, FILLET and CHAMFER of objects that do not lie in the plan of the
;;;; world. The commands reckon in X and Y; here the objects are laid down for them, in the coordinates of a plane, and are put back.
;;;; Measured in AutoCAD 2022, BricsCAD V25 and V27: probes/sunset/probe-edits-in-planes.lsp and -2.lsp.

(in-package #:clautolisp.cador)

(defparameter *kinds-laid-down*
  '(:line :circle :arc :ellipse :spline :lwpolyline :polyline :ray :xline :insert :mline :text :mtext :attdef :solid :trace :hatch :point)
  "What these commands change, or take for an edge.")

(defun %frame-of-normal (normal)
  (destructuring-bind (x y z) (%plane-axes (%vunit normal)) (declare (ignore z)) (list (list 0.0d0 0.0d0 0.0d0) x y)))

(defun %frame-normal (frame) (%cross-product (second frame) (third frame)))

(defun %same-way-p (a b) (< (%vlen (%cross-product (%vunit a) (%vunit b))) 1d-9))

(defun %looks-up-p (normal) (< (%vlen (%xy (%vunit normal))) 1d-12))

(defun %frame-from (frame inner)
  "The frame INNER, given in the coordinates of FRAME, in those that FRAME is given in; FRAME NIL for the world."
  (if (null frame)
      inner
      (let ((motion (%frame-motion frame)))
        (list (%move-point motion (first inner)) (%move-vector motion (second inner)) (%move-vector motion (third inner))))))

(defvar *side-of-the-new* nil
  "The normal that a new line or arc is to have, or NIL for that of the plane it was made in.")

(defun %turn-to-side (entity normal)
  "Give ENTITY, a line or an arc, the normal NORMAL when its own is the opposite one; it stays where it is."
  (let* ((data (entity-handle-data entity)) (own (%3d (%group data 210 '(0 0 1)))) (unit (%vunit normal)))
    (when (and (minusp (%dot-product own unit)) (member (entity-handle-kind entity) '(:line :arc)))
      (when (eq :arc (entity-handle-kind entity))
        (let* ((axes (%plane-axes (%vunit own))) (others (%plane-axes unit)) (centre (%plane->world axes (%3d (%group data 10)))))
          (flet ((turned (angle)
                   (let ((way (%v+ (%v* (cos angle) (first axes)) (%v* (sin angle) (second axes)))))
                     (mod (atan (%dot-product way (second others)) (%dot-product way (first others))) (* 2 pi)))))
            (let ((from (turned (%num (%group data 51)))) (to (turned (%num (%group data 50)))))
              (setf data (%put-group data 10 (mapcar (lambda (axis) (%dot-product centre axis)) others))
                    data (%put-group data 50 from)
                    data (%put-group data 51 to))))))
      (setf (entity-handle-data entity) (%put-group data 210 unit)))))

(defun %call-laid-down (host frame entities function)
  "Call FUNCTION while ENTITIES are in the coordinates of FRAME. What it did not change is then as it was, to the last bit; what it
changed or made is put into place."
  (let ((down (%frame-inverse frame)) (up (%frame-motion frame))
        (known (make-hash-table :test 'eq)) (kept (make-hash-table :test 'eq))
        (entities (remove-duplicates (remove-if-not (lambda (entity) (member (entity-handle-kind entity) *kinds-laid-down*)) entities))))
    (labels ((all () (loop for handle in (cador-creation-order host)
                           for entity = (cador-find-entity-by-handle host handle) when entity collect entity))
             (parts (entity) (when (member (entity-handle-kind entity) '(:polyline :insert)) (%entity-parts host entity)))
             (moved (one motion polyline) (%moved-groups host (entity-handle-data one) motion :polyline polyline))
             (put-back (entity)
               (let ((polyline (entity-handle-data entity)))
                 (dolist (one (append (parts entity) (list entity)))
                   (destructuring-bind (&optional before . laid) (gethash one kept)
                     (setf (entity-handle-data one)
                           (if (and laid (equal laid (entity-handle-data one))) before (moved one up polyline))))))))
      (dolist (entity (all)) (setf (gethash entity known) t))
      (dolist (entity entities)
        (let ((polyline (entity-handle-data entity)))
          (dolist (one (append (parts entity) (list entity)))
            (let ((before (entity-handle-data one)) (laid (moved one down polyline)))
              (setf (gethash one kept) (cons before (copy-tree laid)) (entity-handle-data one) laid)))))
      (unwind-protect (let ((*laid-down* (%frame-from *laid-down* frame))) (funcall function))
        (mapc #'put-back entities)
        (dolist (entity (all))
          (unless (or (gethash entity known) (not (member (entity-handle-kind entity) *kinds-laid-down*)))
            (let ((bare (and (eq :line (entity-handle-kind entity)) (not (%group (entity-handle-data entity) 210)))))
              ;; the line of CHAMFER: AutoCAD gives it the normal of the plane, BricsCAD none
              (when (and bare (not (%command-bricscad-p)))
                (setf (entity-handle-data entity) (append (entity-handle-data entity) (list (list 210 0.0d0 0.0d0 1.0d0)))))
              (put-back entity)
              (cond ((and bare (%command-bricscad-p))
                     (setf (entity-handle-data entity) (remove 210 (entity-handle-data entity) :key #'car)))
                    (*side-of-the-new* (%turn-to-side entity *side-of-the-new*))))))))))

;;; --- The plane of a command --------------------------------------------------------------------------------------------------

(defun %own-normal (entity)
  "The normal of the plane of ENTITY when it has one of its own."
  (let ((data (entity-handle-data entity)))
    (when (or (member (entity-handle-kind entity) '(:circle :arc :ellipse :lwpolyline))
              (and (eq :polyline (entity-handle-kind entity)) (not (logtest (+ 8 16 64) (%group data 70 0)))))
      (%3d (%group data 210 '(0 0 1))))))

(defun %objects-picked (host tokens count)
  "The first COUNT objects that TOKENS pick. It only looks: that the input ends there is not noted."
  (let ((*command-points* nil) (*command-run* nil) (*command-last-point* *command-last-point*) (found '()))
    (dolist (token (ldiff tokens (member +input-end+ tokens)) (nreverse found))
      (when (or (not (stringp token)) (%token-coordinates token))
        (let ((entity (ignore-errors (%take-pick-as-given host (list token)))))
          (when entity (push entity found) (when (= count (length found)) (return (nreverse found)))))))))

(defun %plane-of-corner (one two up)
  "(values NORMAL SIDE) of the plane of ONE and TWO, which FILLET or CHAMFER joins; NIL when they have none in common. SIDE is the normal
of what they make when it is not NORMAL. UP: that of the UCS."
  (flet ((ends (entity) (let ((data (entity-handle-data entity))) (values (%3d (%group data 10)) (%3d (%group data 11)))))
         (line-p (entity) (eq :line (entity-handle-kind entity)))
         (own (entity) (%3d (%group (entity-handle-data entity) 210 '(0 0 1)))))
    (let ((normal (or (%own-normal one) (%own-normal two)
                      (when (and (line-p one) (line-p two))
                        (multiple-value-bind (a b) (ends one)
                          (multiple-value-bind (c d) (ends two)
                            (let* ((way (%v- b a)) (other (%v- d c)) (between (%v- c a)) (across (%cross-product way other)))
                              (cond ((< (%vlen across) (* 1d-9 (%vlen way) (%vlen other)))
                                     (let ((across (%cross-product way between)))
                                       (unless (< (%vlen across) (* 1d-9 (%vlen way) (%vlen between))) across)))
                                    ;; lines that pass each other
                                    ((< (* 1d-9 (%vlen across) (+ 1 (%vlen between))) (abs (%dot-product across between))) nil)
                                    (t across)))))))))
      (cond ((null normal) nil)
            ((%same-way-p normal up) up)
            (t (let ((given (if (%same-way-p normal (own one)) (own one) normal)))
                 (%report-edit-option "FILLET or CHAMFER in a plane that is not that of the UCS"
                                      "its normal is on the side of that of the UCS, or the other way round than that of the first object"
                                      "its normal is that of the first object")
                 (values given
                         (cond ((%command-bricscad-p) nil)
                               ((< (abs (%dot-product (%vunit given) (%vunit up))) 1d-9) (%v* -1.0d0 given))
                               ((minusp (%dot-product given up)) (%v* -1.0d0 given))))))))))

(defun %plane-of-one (entity up)
  "The normal of the plane in which PEDIT and JOIN work on ENTITY, UP being that of the UCS; for a line, that of the plane it was
drawn in."
  (or (%own-normal entity)
      (if (not (eq :line (entity-handle-kind entity)))
          up
          (let* ((data (entity-handle-data entity)) (way (%v- (%3d (%group data 11)) (%3d (%group data 10))))
                 (own (%3d (%group data 210 '(0 0 1)))) (lead (find-if (lambda (x) (< 1d-9 (abs x))) own)))
            (cond ((or (null lead) (zerop (%vlen way))) up)
                  ((and *command-ucs* (< (abs (%dot-product (%vunit way) (%vunit up))) 1d-9)) up)
                  ((< 1d-9 (abs (%dot-product (%vunit way) (%vunit own)))) up)
                  ;; the same plane, seen from the other side (measured in the UCS of the world)
                  ((and (%command-bricscad-p) (null *command-ucs*) (minusp lead)) (%v* -1.0d0 own))
                  (t own))))))

(defun %plane-to-join (picked up)
  "The normal of the plane in which JOIN works on PICKED, or NIL when there is no need for one: lines are joined in space."
  (cond ((every (lambda (entity) (eq :line (entity-handle-kind entity))) picked) nil)
        (*command-ucs* (%plane-of-one (first picked) up))
        ((%looks-up-p (%plane-of-one (first picked) up)) nil)
        (t (%report-edit-option "JOIN of objects that are not in the plane of the UCS" "a polyline takes nothing in" "they are joined")
           (and (%command-bricscad-p) (%plane-of-one (first picked) up)))))

(defun %as-boundary (curve)
  "CURVE as a side of an area in the plan: itself, or NIL for what does not lie flat, of which BricsCAD takes the outline seen from
above."
  (let ((normal (%own-normal curve)) (data (entity-handle-data curve)))
    (cond ((or (null normal) (%looks-up-p normal)) curve)
          ((< (abs (third (%vunit normal))) 1d-9) nil)
          (t (%report-edit-option "an area among objects that lean" "they are no sides of it" "it has the sides that are seen from above")
             (when (and (%command-bricscad-p) (eq :lwpolyline (entity-handle-kind curve))
                        (every (lambda (pair) (or (not (eql 42 (car pair))) (zerop (cdr pair)))) data))
               (let ((axes (%plane-axes (%vunit normal))) (height (%num (%group data 38 0))))
                 (make-entity-handle
                  :id (entity-handle-id curve) :kind :lwpolyline
                  :data (loop for (code . value) in data
                              collect (cons code (case code
                                                   (10 (%xy (%plane->world axes (list (first value) (second value) height))))
                                                   (38 0.0d0)
                                                   (210 (list 0.0d0 0.0d0 1.0d0))
                                                   (t value)))))))))))

(defun %plane-for (host name tokens)
  "(values FRAME SIDE): the frame in which the command NAME is to reckon, NIL for the world, and *SIDE-OF-THE-NEW*."
  (let* ((ucs (or *command-ucs* '((0.0d0 0.0d0 0.0d0) (1.0d0 0.0d0 0.0d0) (0.0d0 1.0d0 0.0d0)))) (up (%frame-normal ucs))
         (own (unless (and (%looks-up-p up) (plusp (third up))) ucs)))
    (if (member name '("TRIM" "EXTEND" "-BOUNDARY" "CIRCLE") :test #'string=)
        own
        (let* ((corner (member name '("FILLET" "CHAMFER") :test #'string=)) (join (string= name "JOIN"))
               (picked (%objects-picked host tokens (cond (corner 2) (join 1000) (t 1))))
               (first (first picked)) (kind (and first (entity-handle-kind first))))
          (if (or (null first) (some (lambda (entity) (not (member (entity-handle-kind entity) *kinds-laid-down*))) picked))
              nil
              (multiple-value-bind (normal side)
                    (cond (corner (if (rest picked) (%plane-of-corner first (second picked) up) (or (%own-normal first) up)))
                          (join (%plane-to-join picked up))
                          ((string= name "PEDIT") (%plane-of-one first up))
                          ((%own-normal first))
                          ;; OFFSET moves a line in the plane of the UCS
                          ((or (string= name "OFFSET") (not (eq :line kind))) up)
                          (t (let* ((data (entity-handle-data first)) (way (%v- (%3d (%group data 11)) (%3d (%group data 10)))))
                               (cond ((zerop (%vlen way)) up)
                                     ((< (abs (%dot-product (%vunit way) up)) 1d-12) up)
                                     (t (let ((beside (%cross-product up way)))
                                          (%cross-product way (if (< (%vlen beside) (* 1d-9 (%vlen way))) (second ucs) beside))))))))
                (cond ((null normal) nil)
                      ((%same-way-p normal up) own)
                      ((%looks-up-p normal) nil)
                      (t (values (%frame-of-normal normal) side)))))))))

(defun %call-in-its-plane (host name tokens function)
  "What FUNCTION, the command NAME, gives for TOKENS, with the drawing laid down when its objects do not lie in the plan."
  (multiple-value-bind (frame side) (%plane-for host name tokens)
    (if (null frame)
        (funcall function host tokens)
        (let* ((*side-of-the-new* side) (down (%frame-inverse frame)) (ucs (or *command-ucs* '((0.0d0 0.0d0 0.0d0) (1.0d0 0.0d0 0.0d0) (0.0d0 1.0d0 0.0d0))))
               (inner (list (%move-point down (first ucs)) (%move-vector down (second ucs)) (%move-vector down (third ucs))))
               (last *command-last-point*) (start (and last (%move-point down (%3d last)))) (end start))
          (multiple-value-prog1
              (let ((*command-start-point* (if (eq last *command-start-point*) start *command-start-point*))
                    (*command-ucs* (if (%world-frame-p inner) nil inner))
                    (*command-points* (and *command-points* (make-hash-table :test 'eq)))
                    (*command-last-point* start))
                (multiple-value-prog1
                    (%call-laid-down host frame (%selectable-entities host) (lambda () (funcall function host tokens)))
                  (setf end *command-last-point*)))
            (unless (eq end start) (setf *command-last-point* (and end (%move-point (%frame-motion frame) (%3d end))))))))))

;;; --- TRIM and EXTEND of an object that leans ---------------------------------------------------------------------------------

(defun %cut-in-its-plane (host operation entity pick edges)
  "What OPERATION, %TRIM-AT or %EXTEND-TO, gives for ENTITY. In a plane that leans it is cut there, by EDGES projected along the
axis Z of the UCS or along the view; in one that stands, seen from above as a line, it is left."
  (let ((normal (%own-normal entity)))
    (cond ((or (null normal) (%looks-up-p normal)) (funcall operation host entity pick edges))
          ((< (abs (third (%vunit normal))) 1d-9) :none)
          (t (let* ((frame (%frame-of-normal normal)) (down (%frame-inverse frame)) (on (first (first (%lines-in-space host entity))))
                    (pick (and pick on
                               (let ((flat (list (first pick) (second pick) 0.0d0)))
                                 (%move-point down (list (first pick) (second pick)
                                                         (/ (%dot-product normal (%v- on flat)) (third normal)))))))
                    (*cutting-way* (if (eql 1 (%sysvar-value host "PROJMODE" 1))
                                       (destructuring-bind (x y z) (%move-vector down '(0.0d0 0.0d0 1.0d0)) (list (/ x z) (/ y z)))
                                       *cutting-way*)))
               (%call-laid-down host frame (cons entity edges) (lambda () (funcall operation host entity (and pick (%xy pick)) edges))))))))

(defun %leaning-curve-p (curve)
  (let ((normal (%own-normal curve)))
    (and normal (not (%looks-up-p normal)) (< 1d-9 (abs (third (%vunit normal)))))))

(defun %meetings-with-leaning (host form curve option slope)
  "Where the flat copies of FORM and of CURVE, which lies in a plane that leans, meet: reckoned in that plane, where CURVE has its
shape. SLOPE as %FLAT-COPY has it."
  (let* ((frame (%frame-of-normal (%own-normal curve))) (down (%frame-inverse frame)) (up (%frame-motion frame))
         (slope (or slope '(0.0d0 0.0d0))))
    (destructuring-bind (x y z) (%move-vector down (append slope '(1.0d0)))
      (flet ((laid (entity)
               (%flat-copy (make-entity-handle :id (entity-handle-id entity) :kind (entity-handle-kind entity)
                                               :data (%moved-groups host (entity-handle-data entity) down))
                           (list (/ x z) (/ y z)))))
        (loop for (u v) in (%points-in-common host (laid form) (laid curve) option)
              collect (let ((place (%move-point up (list u v 0.0d0)))) (%v- (%xy place) (%v* (third place) slope))))))))
