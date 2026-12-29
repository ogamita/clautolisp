(in-package #:clautolisp.cador)

;;;; Moving, turning, scaling and mirroring entities (activex-emulation-2, slice 5), for the
;;;; ActiveX methods and the commands. What each kind of entity becomes was measured
;;;; 2026-12-23 in GUI AutoCAD 2022, BricsCAD V25.2 and V27.1
;;;; (probes/sunset/probe-activex-step2g.lsp, step2i).

;;; --- Motions -----------------------------------------------------------------------

(defstruct (motion (:conc-name motion-))
  "The point P goes to TARGET + LINEAR (P - BASE). LINEAR is three rows. SCALE is the factor
of the lengths, MIRRORED whether left becomes right."
  linear (base (list 0.0d0 0.0d0 0.0d0)) (target (list 0.0d0 0.0d0 0.0d0))
  (scale 1.0d0) (mirrored nil))

(defparameter *identity-rows*
  '((1.0d0 0.0d0 0.0d0) (0.0d0 1.0d0 0.0d0) (0.0d0 0.0d0 1.0d0)))

(defun %dot-product (a b) (%with-triples ((a ax ay az) (b bx by bz)) (+ (+ (* ax bx) (* ay by)) (* az bz)) (reduce #'+ (mapcar #'* a b))))

(defun %cross-product (a b)
  (%with-triples ((a ax ay az) (b bx by bz))
    (list (- (* ay bz) (* az by)) (- (* az bx) (* ax bz)) (- (* ax by) (* ay bx)))
    (destructuring-bind (ax ay az) a
      (destructuring-bind (bx by bz) b
        (list (- (* ay bz) (* az by)) (- (* az bx) (* ax bz)) (- (* ax by) (* ay bx)))))))

(defun %3d (point)
  (list (%num (first point)) (%num (second point)) (%num (or (third point) 0.0d0))))

(defun %move-vector (motion vector)
  (mapcar (lambda (row) (%dot-product row vector)) (motion-linear motion)))

(defun %move-point (motion point)
  (%v+ (motion-target motion) (%move-vector motion (%v- point (motion-base motion)))))

(defun %translation (dx dy dz)
  (make-motion :linear *identity-rows* :target (list (%num dx) (%num dy) (%num dz))))

(defun %scaling (base factor)
  (make-motion :linear (mapcar (lambda (row) (%v* factor row)) *identity-rows*)
               :base (%3d base) :target (%3d base) :scale (abs factor)
               :mirrored (minusp factor)))

(defun %rotation (base axis angle)
  "A turn of ANGLE about the AXIS, a vector, through BASE."
  (destructuring-bind (x y z) (%vunit axis)
    (let* ((c (cos angle)) (s (sin angle)) (k (- 1 c)))
      (make-motion
       :base (%3d base) :target (%3d base)
       :linear (list (list (+ c (* k x x)) (- (* k x y) (* s z)) (+ (* k x z) (* s y)))
                     (list (+ (* k x y) (* s z)) (+ c (* k y y)) (- (* k y z) (* s x)))
                     (list (- (* k x z) (* s y)) (+ (* k y z) (* s x)) (+ c (* k z z))))))))

(defun %reflection (base normal)
  "The mirror whose plane goes through BASE."
  (let ((n (%vunit normal)))
    (make-motion :base (%3d base) :target (%3d base)
                 :mirrored (plusp (%vlen n))
                 :linear (loop for row in *identity-rows*
                               for x in n
                               collect (%v- row (%v* (* 2 x) n))))))

(defun %matrix-motion (rows)
  "(values MOTION SIMILAR) of the matrix of 4 ROWS of 4, whose last row does not count.
SIMILAR is NIL when it does not scale alike in every direction."
  (let* ((linear (loop for row in (subseq rows 0 3) collect (mapcar #'%num (subseq row 0 3))))
         (columns (apply #'mapcar #'list linear))
         (lengths (mapcar #'%vlen columns))
         (scale (first lengths))
         (tolerance (* 1d-9 (max 1.0d0 scale))))
    (values (make-motion :linear linear :target (mapcar (lambda (row) (%num (fourth row)))
                                                        (subseq rows 0 3))
                         :scale scale
                         :mirrored (minusp (%dot-product (%cross-product (first columns)
                                                                         (second columns))
                                                         (third columns))))
            (and (every (lambda (length) (< (abs (- length scale)) tolerance)) lengths)
                 (loop for (a . others) on columns
                       always (every (lambda (b) (< (abs (%dot-product a b))
                                                    (* tolerance (max 1.0d0 scale))))
                                     others))))))

;;; --- The plane of an entity --------------------------------------------------------
;;;
;;; The points of flat entities are in the coordinates of their plane, whose normal is
;;; the group 210; its axes come from the normal alone.

(defun %tidy (vector)
  "VECTOR, a unit one, without the dust of the computation."
  (mapcar (lambda (x)
            (cond ((< (abs x) 1d-15) 0.0d0)
                  ((< (abs (- (abs x) 1)) 1d-15) (float (signum x) 1.0d0))
                  (t x)))
          vector))

(defun %plane-axes (normal)
  (let* ((x (%vunit (%cross-product (if (and (< (abs (first normal)) 1/64)
                                             (< (abs (second normal)) 1/64))
                                        '(0.0d0 1.0d0 0.0d0)
                                        '(0.0d0 0.0d0 1.0d0))
                                    normal))))
    (list x (%vunit (%cross-product normal x)) normal)))

(defun %plane->world (axes point)
  (%v+ (%v+ (%v* (first point) (first axes)) (%v* (second point) (second axes)))
       (%v* (third point) (third axes))))

(defun %world->plane (axes point)
  (mapcar (lambda (axis) (%dot-product axis point)) axes))

(defstruct (plane-motion (:conc-name plane-))
  "What a MOTION does in the plane of an entity: its new NORMAL, the TURN of its x axis,
and the functions POINT and VECTOR from the old coordinates to the new ones."
  normal turn point vector mirrored)

(defun %plane-motion (motion normal &key flip)
  "FLIP: the new normal is the other one when MOTION mirrors, for the entities that keep
the sense of their curves."
  (let* ((normal (%3d normal))
         (upright (equal normal '(0.0d0 0.0d0 1.0d0)))
         (image (%tidy (%vunit (%move-vector motion normal))))
         (new (cond ((zerop (%vlen image)) normal)
                    ((and flip (motion-mirrored motion)) (%v* -1 image))
                    (t image)))
         (old-axes (and (not upright) (%plane-axes normal)))
         (new-axes (and (not (equal new '(0.0d0 0.0d0 1.0d0))) (%plane-axes new))))
    (flet ((through (function)
             (lambda (p)
               (let* ((world (if old-axes (%plane->world old-axes p) p))
                      (moved (funcall function motion world)))
                 (if new-axes (%world->plane new-axes moved) moved)))))
      (let* ((vector (through #'%move-vector))
             (x (funcall vector (list 1.0d0 0.0d0 0.0d0))))
        (make-plane-motion :normal new :vector vector :point (through #'%move-point)
                           :turn (if (and (< (abs (second x)) 1d-15) (plusp (first x)))
                                     0.0d0
                                     (atan (second x) (first x)))
                           :mirrored (and (motion-mirrored motion) (not flip)))))))

(defun %move-angle (plane angle)
  "What the ANGLE of a direction in the plane becomes."
  (let ((turn (plane-turn plane)))
    (cond ((plane-mirrored plane) (mod (- turn angle) (* 2 pi)))
          ((zerop turn) angle)
          (t (mod (+ turn angle) (* 2 pi))))))

;;; --- The groups --------------------------------------------------------------------

(defun %map-groups (function data)
  "DATA with, for each pair (CODE . VALUE), the value FUNCTION gives, unless it is NIL."
  (loop for pair in data
        collect (let ((new (and (consp pair) (integerp (car pair))
                                (funcall function (car pair) (cdr pair)))))
                  (if new (cons (car pair) new) pair))))

(defun %group (data code &optional default)
  (let ((pair (find code data :key (lambda (pair) (and (consp pair) (car pair))))))
    (if pair (cdr pair) default)))

(defun %put-group (data code value)
  "DATA with VALUE in its first group CODE, added at the end when there is none."
  (let ((pair (find code data :key (lambda (pair) (and (consp pair) (car pair))))))
    (if pair
        (substitute (cons code value) pair data :test #'eq)
        (append data (list (cons code value))))))

(defun %sweep-part (data)
  "The groups of DATA from the class of an extruded or a swept surface on, where 48 is how much the profile grows; else NIL."
  (member-if (lambda (pair) (and (consp pair) (eql 100 (car pair)) (member (%com-string (cdr pair)) '("AcDbExtrudedSurface" "AcDbSweptSurface") :test #'equal))) data))

(defun %without-sweep-scale (data) (let ((own (%sweep-part data))) (if own (ldiff data own) data)))

(defun %with-linetype-scale (data value)
  "DATA with VALUE as the scale of the linetype."
  (let* ((own (%sweep-part data)) (common (%without-sweep-scale data)) (layer (find 8 common :key (lambda (pair) (and (consp pair) (car pair))))))
    (if (or (null own) (null layer) (assoc 48 (remove-if-not #'consp common)))
        (append (%put-group common 48 value) own)
        (append (loop for pair in common collect pair when (eq pair layer) collect (cons 48 value)) own))))

(defun %put-normal (data normal)
  (if (or (assoc 210 (remove-if-not #'consp data)) (not (equal normal '(0.0d0 0.0d0 1.0d0))))
      (%put-group data 210 normal)
      data))

(defun %moved-line (data motion)
  (let ((plane (%plane-motion motion (%group data 210 '(0 0 1)))))
    (%put-normal (%map-groups (lambda (code value)
                                (case code ((10 11) (%move-point motion (%3d value)))))
                              data)
                 (plane-normal plane))))

(defun %moved-point (data motion)
  (let ((plane (%plane-motion motion (%group data 210 '(0 0 1)))))
    (%put-group (%put-normal (%map-groups (lambda (code value)
                                            (case code (10 (%move-point motion (%3d value)))))
                                          data)
                             (plane-normal plane))
                50 (%move-angle plane (%num (%group data 50 0.0d0))))))

(defun %moved-half-line (data motion)
  (%map-groups (lambda (code value)
                 (case code
                   (10 (%move-point motion (%3d value)))
                   (11 (%vunit (%move-vector motion (%3d value))))))
               data))

(defun %moved-corners (data motion)
  "A 3DFACE. AutoCAD turns a mirrored one, so that its visible side stays so."
  (let ((data (%map-groups (lambda (code value)
                             (case code ((10 11 12 13) (%move-point motion (%3d value)))))
                           data)))
    (if (and (motion-mirrored motion) (not (%bricscad-p)))
        (let ((flags (%group data 70 0)))
          (%map-groups (lambda (code value)
                         (declare (ignore value))
                         (case code
                           (10 (%group data 13 (%group data 12))) (11 (%group data 12))
                           (12 (%group data 11)) (13 (%group data 10))
                           ;; the edges 1-2 and 3-4 change places
                           (70 (logior (logand flags 10) (ash (logand flags 1) 2)
                                       (ash (logand flags 4) -2)))))
                       data))
        data)))

(defun %moved-flat (data motion)
  "A CIRCLE, ARC, SOLID or TRACE."
  (let* ((plane (%plane-motion motion (%group data 210 '(0 0 1))))
         (start (%group data 50)) (end (%group data 51)))
    (%put-normal
     (%map-groups (lambda (code value)
                    (case code
                      ((10 11 12 13) (funcall (plane-point plane) (%3d value)))
                      ((39 40) (* (motion-scale motion) (%num value)))
                      ;; an arc goes counter-clockwise
                      (50 (%move-angle plane (%num (if (plane-mirrored plane) end start))))
                      (51 (%move-angle plane (%num (if (plane-mirrored plane) start end))))))
                  data)
     (plane-normal plane))))

(defun %moved-ellipse (data motion)
  (%put-normal (%map-groups (lambda (code value)
                              (case code
                                (10 (%move-point motion (%3d value)))
                                (11 (%move-vector motion (%3d value)))))
                            data)
               (plane-normal (%plane-motion motion (%group data 210 '(0 0 1)) :flip t))))

(defun %moved-spline (data motion)
  (let* ((normal (%group data 210))
         (image (and normal (plane-normal (%plane-motion motion normal)))))
    (%map-groups (lambda (code value)
                   (case code
                     ((10 11) (%move-point motion (%3d value)))
                     ((12 13) (%vunit (%move-vector motion (%3d value))))
                     ;; of the two normals, the one whose last coordinate is positive
                     (210 (if (minusp (or (find-if-not #'zerop (reverse image)) 0))
                              (%v* -1 image)
                              image))))
                 data)))

(defun %moved-lwpolyline (data motion)
  (let* ((plane (%plane-motion motion (%group data 210 '(0 0 1))))
         (elevation (%num (%group data 38 0.0d0))) (scale (motion-scale motion))
         (height (third (funcall (plane-point plane) (list 0.0d0 0.0d0 elevation))))
         (moved (%map-groups
                 (lambda (code value)
                   (case code
                     (10 (%flat (funcall (plane-point plane) (append (%xy value) (list elevation)))))
                     ((39 40 41 43) (* scale (%num value)))
                     (38 height)
                     (42 (if (plane-mirrored plane) (- (%num value)) value))))
                 data)))
    (when (and (/= height elevation) (null (%group data 38)))
      ;; before the vertices
      (let ((at (or (position 10 moved :key (lambda (pair) (and (consp pair) (car pair)))) (length moved))))
        (setf moved (append (subseq moved 0 at) (list (cons 38 height)) (nthcdr at moved)))))
    (%put-normal moved
                 (plane-normal plane))))

(defun %moved-polyline (data motion)
  (let ((flags (%group data 70 0)))
    (if (logtest (+ 8 16 64) flags)
        data                            ; its vertices say all
        (let* ((plane (%plane-motion motion (%group data 210 '(0 0 1))))
               (origin (%3d (%group data 10 '(0 0 0)))))
          (%put-normal
           (%map-groups (lambda (code value)
                          (case code
                            (10 (list 0.0d0 0.0d0 (third (funcall (plane-point plane) origin))))
                            ((39 40 41) (* (motion-scale motion) (%num value)))))
                        data)
           (plane-normal plane))))))

(defun %moved-vertex (data motion polyline)
  "The groups DATA of a VERTEX of the entity whose groups were POLYLINE."
  (if (logtest (+ 8 16 64) (%group polyline 70 0))
      (%map-groups (lambda (code value) (case code (10 (%move-point motion (%3d value))))) data)
      (let ((plane (%plane-motion motion (%group polyline 210 '(0 0 1)))))
        (%map-groups (lambda (code value)
                       (case code
                         (10 (funcall (plane-point plane) (%3d value)))
                         ((40 41) (* (motion-scale motion) (%num value)))
                         (42 (if (plane-mirrored plane) (- (%num value)) value))
                         (50 (%move-angle plane (%num value)))))
                     data))))

(defun %moved-insert (data motion)
  (let* ((plane (%plane-motion motion (%group data 210 '(0 0 1))))
         (mirrored (plane-mirrored plane)) (scale (motion-scale motion))
         (angle (%move-angle plane (%num (%group data 50 0.0d0))))
         (x-scale (* (if mirrored -1 1) scale)))
    ;; mirrored: the block is, along its x axis, and it turns the other way
    (loop for (code value) in (list (list 41 (* x-scale (%num (%group data 41 1.0d0))))
                                    (list 42 (* scale (%num (%group data 42 1.0d0))))
                                    (list 43 (* scale (%num (%group data 43 1.0d0))))
                                    (list 50 (if mirrored (mod (+ angle pi) (* 2 pi)) angle)))
          do (setf data (if (and (= value (if (= code 50) 0 1)) (not (%group data code)))
                            data
                            (%put-group data code value))))
    (%put-normal (%map-groups (lambda (code value)
                                (case code
                                  (10 (funcall (plane-point plane) (%3d value)))
                                  (44 (* x-scale (%num value)))
                                  (45 (* scale (%num value)))))
                              data)
                 (plane-normal plane))))

(defun %moved-leader (data motion)
  "The hook, the last piece, keeps its length."
  (let* ((plane (%plane-motion motion (%group data 210 '(0 0 1))))
         (scale (motion-scale motion))
         (points (loop for pair in data
                       when (and (consp pair) (eql 10 (car pair))) collect (%3d (cdr pair))))
         (moved (mapcar (lambda (point) (%move-point motion point)) points)))
    (when (and (eql 1 (%group data 75)) (/= scale 0) (rest points))
      (destructuring-bind (hook end) (last moved 2)
        (setf moved (append (butlast moved 2)
                            (list (%v+ end (%v* (/ scale) (%v- hook end))) end)))))
    (%put-normal (%map-groups (lambda (code value)
                                (case code
                                  (10 (pop moved))
                                  (211 (%vunit (%move-vector motion (%3d value))))
                                  ((212 213) (%move-vector motion (%3d value)))
                                  ;; the size of the note, which AutoCAD leaves
                                  ((40 41) (and (%bricscad-p) (* scale (%num value))))))
                              data)
                 (plane-normal plane))))

(defun %moved-hatch (data motion)
  "The boundary moves in the plane of the hatch; mirrored, the pattern stays as it is."
  (let* ((plane (%plane-motion motion (%group data 210 '(0 0 1))))
         (elevation (third (%3d (%group data 10 '(0 0 0)))))
         (mirrored (plane-mirrored plane)) (scale (motion-scale motion)) (turn (plane-turn plane))
         (part :head) (edge nil) (clockwise nil) (shift 0))
    (labels ((at (value) (funcall (plane-point plane) (append (%xy value) (list elevation))))
             (2d (value moved) (if (cddr value) (list (first moved) (second moved) 0.0d0)
                                   (%flat moved)))
             (turned (x y) (let ((v (funcall (plane-vector plane) (list x y 0.0d0)))) v))
             (sweep-angle (code value)
               ;; a clockwise edge counts its angles the other way
               (let ((value (%num value)))
                 (cond (mirrored
                        (let ((new (if clockwise (+ value turn) (- value turn))))
                          ;; BricsCAD: the start is in the first turn
                          (when (= code 50)
                            (setf shift (if (%bricscad-p) (- (mod new (* 2 pi)) new) 0)))
                          (+ new shift)))
                       (clockwise (- value turn))
                       (t (+ value turn))))))
      (let ((moved
              (loop
                for (pair . more) on data
                for code = (and (consp pair) (car pair))
                for value = (and (consp pair) (cdr pair))
                collect
                (progn
                  (case code
                    (92 (when (eq part :head) (setf part :loops))
                     (when (eq part :loops) (setf edge (if (logtest 2 value) :polyline nil))))
                    (75 (setf part :pattern))
                    (98 (setf part :seeds)))
                  (ecase part
                    (:head (if (eql code 10)
                               (cons 10 (list 0.0d0 0.0d0
                                              (third (funcall (plane-point plane)
                                                              (list 0.0d0 0.0d0 elevation)))))
                               pair))
                    (:loops
                     (when (and (eql code 72) (not (eq edge :polyline)))
                       (setf edge value
                             clockwise (and (member value '(2 3))
                                            (eql 0 (cdr (assoc 73 (remove-if-not #'consp more)))))))
                     (cond ((and (eql code 10)) (cons 10 (2d value (at value))))
                           ((and (eql code 11) (eql edge 1)) (cons 11 (2d value (at value))))
                           ((and (eql code 11) (eql edge 3))
                            (cons 11 (2d value (turned (first value) (second value)))))
                           ((and (eql code 40) (eql edge 2)) (cons 40 (* scale (%num value))))
                           ((and (member code '(50 51)) (eql edge 2)) (cons code (sweep-angle code value)))
                           ((and (eql code 42) (eq edge :polyline) mirrored) (cons 42 (- (%num value))))
                           ((and (eql code 73) (member edge '(2 3)) mirrored) (cons 73 (- 1 value)))
                           (t pair)))
                    (:pattern
                     (if mirrored
                         pair
                         (case code
                           ((52 53) (cons code (if (zerop turn) value (+ (%num value) turn))))
                           ((41 49) (cons code (* scale (%num value))))
                           ((43 45)
                            ;; x and y are two groups: this one, and the next
                            (let ((y (cdr (first more))))
                              (setf edge (if (= code 43)
                                             (at (list value y))
                                             (turned (%num value) (%num y))))
                              (cons code (first edge))))
                           ((44 46) (cons code (second edge)))
                           (t pair))))
                    (:seeds (if (eql code 10) (cons 10 (2d value (at value))) pair)))))))
        (%put-normal moved (plane-normal plane))))))

;;; --- Texts ----------------------------------------------------------------------------

(defun %readable-direction-p (angle)
  "Whether a text of this ANGLE goes from left to right, or up."
  (let ((x (cos angle))) (and (or (> x 1d-9) (and (> x -1d-9) (plusp (sin angle)))) t)))

(defun %moved-text (data motion mirror-text)
  "A TEXT, ATTRIB, ATTDEF or SHAPE. A mirrored one stays readable, in the mirrored place,
unless MIRROR-TEXT, which is :UPSIDE-DOWN for one that is not to be turned."
  (let* ((plane (%plane-motion motion (%group data 210 '(0 0 1))))
         (old-angle (%num (%group data 50 0.0d0)))
         (angle (%move-angle plane old-angle))
         (scale (motion-scale motion))
         ;; a mirrored text reads the way it did; with MIRRTEXT it is backward, which upside
         ;; down and turned is too
         (backward (and (plane-mirrored plane)
                        (case mirror-text
                          ((nil) (not (eq (%readable-direction-p angle)
                                          (%readable-direction-p old-angle))))
                          (:upside-down nil)
                          (t t))))
         (angle (if backward (mod (+ angle pi) (* 2 pi)) angle))
         (vertical (if (equalp "TEXT" (%group data 0)) 73 74))
         (justified (or (/= 0 (%group data 72 0)) (/= 0 (%group data vertical 0))))
         (elevation (third (%3d (%group data 10 '(0 0 0)))))
         (moved (%map-groups
                 (lambda (code value)
                   (case code
                     (10 (funcall (plane-point plane) (%3d value)))
                     (11 (if justified
                             (funcall (plane-point plane) (%3d value))
                             (list 0.0d0 0.0d0 (third (funcall (plane-point plane)
                                                               (list 0.0d0 0.0d0 elevation))))))
                     ((39 40) (* scale (%num value)))))
                 data)))
    (when (or (%group data 50) (/= angle 0))
      (setf moved (%put-group moved 50 angle)))
    (when (plane-mirrored plane)
      (setf moved (if mirror-text
                      (%put-group moved 71 (logxor (if backward 2 4) (%group data 71 0)))
                      (%unmirrored-text moved angle backward justified vertical))))
    (%put-normal moved (plane-normal plane))))

(defun %unmirrored-text (data angle backward justified vertical)
  "The text of the mirrored groups DATA, moved so that its ink takes the mirrored place.
Its alignment point keeps its place in the text."
  (multiple-value-bind (x0 y0 x1 y1 advance)
      (clautolisp.autolisp-runtime:text-ink-box
       (let ((text (%group data 1 ""))) (or (%com-string text) ""))
       (%num (%group data 40 1.0d0)) :width-factor (%num (%group data 41 1.0d0))
       :bricscad (%bricscad-p))
    (let* ((h (%group data 72 0)) (v (%group data vertical 0)) (height (%num (%group data 40 1.0d0)))
           (along (%direction angle))
           (first (%3d (%group data 10 '(0 0 0))))
           (second (%3d (%group data 11 '(0 0 0))))
           (offset (%v- second first))
           (shift (cond ((and backward (%bricscad-p))
                         (let ((ink (- x1 x0)))
                           (+ ink (* (case h ((1 4) 1) (2 2) (t 0)) (- advance ink)))))
                        ;; measured: a text aligned on the right of its base line
                        ((and backward (eql h 2) (eql v 0)) advance)
                        (backward (+ x0 x1))
                        ((and (%bricscad-p) (or (eql v 2) (eql h 4))) height)
                        (t (+ y0 y1))))
           (first (%v- first (%spatial (%v* shift (if backward along (%left-of along)))))))
      (setf data (%put-group data 10 first))
      (when justified
        ;; the mirror turned over one coordinate of the offset, in the frame of the text
        (let* ((axis (%spatial (if backward along (%left-of along))))
               (offset (%v- offset (%v* (* 2 (%dot-product offset axis)) axis))))
          (setf data (%put-group data 11 (%v+ first offset)))))
      data)))

(defun %moved-mtext (data motion mirror-text)
  (let* ((flip (and mirror-text (motion-mirrored motion)))
         (old (%3d (%group data 210 '(0 0 1))))
         (plane (%plane-motion motion old :flip flip))
         (direction (if (%group data 11)
                        (%3d (%group data 11))
                        (%plane->world (%plane-axes old)
                                       (%spatial (%direction (%num (%group data 50 0.0d0)))))))
         (new (%vunit (%move-vector motion direction)))
         (angle-in (lambda (v)
                     (let ((p (%world->plane (%plane-axes (plane-normal plane)) v)))
                       (atan (second p) (first p)))))
         (readable (let ((p (%world->plane (%plane-axes old) direction)))
                     (%readable-direction-p (atan (second p) (first p)))))
         (attachment (%group data 71 1)))
    (when (plane-mirrored plane)
      ;; it stays as readable as it was, in the mirrored place: the other side is attached
      (multiple-value-bind (row column) (floor (1- attachment) 3)
        (if (eq readable (%readable-direction-p (funcall angle-in new)))
            (setf attachment (+ 1 column (* 3 (- 2 row))))
            (setf new (%v* -1 new)
                  attachment (+ 1 (- 2 column) (* 3 row))))))
    (let* ((new (%tidy new))
           (angle (mod (funcall angle-in new) (* 2 pi)))
           (moved (%map-groups
                   (lambda (code value)
                     (case code
                       (10 (%move-point motion (%3d value)))
                       (11 new)
                       (50 angle)
                       ((40 41 42 43 46) (* (motion-scale motion) (%num value)))
                       (71 attachment)))
                   data)))
      (unless (or (%group data 11) (zerop angle)) (setf moved (%put-group moved 11 new)))
      (%put-normal moved (plane-normal plane)))))

;;; --- An entity -------------------------------------------------------------------------

(defun %moved-mline (data motion)
  (let ((plane (%plane-motion motion (%group data 210 '(0 0 1)))) (scale (motion-scale motion)))
    (%put-normal
     (%map-groups (lambda (code value)
                    (case code
                      ((10 11) (%move-point motion (%3d value)))
                      ((12 13) (%tidy (%vunit (%move-vector motion (%3d value)))))
                      ((40 41) (* scale (%num value)))))
                  data)
     (plane-normal plane))))

(defun %moved-groups (host data motion &key polyline (mirror-text t))
  "The groups DATA of an entity after MOTION. POLYLINE: those its polyline had, for a
VERTEX."
  (let ((type (string-upcase (%data-type-string data))))
    (flet ((of (&rest types) (member type types :test #'string=)))
      (cond ((of "LINE") (%moved-line data motion))
            ((of "POINT") (%moved-point data motion))
            ((of "RAY" "XLINE") (%moved-half-line data motion))
            ((of "3DFACE") (%moved-corners data motion))
            ((of "CIRCLE" "ARC" "SOLID" "TRACE") (%moved-flat data motion))
            ((of "ELLIPSE") (%moved-ellipse data motion))
            ((of "SPLINE") (%moved-spline data motion))
            ((of "LWPOLYLINE") (%moved-lwpolyline data motion))
            ((of "POLYLINE") (%moved-polyline data motion))
            ((of "VERTEX") (%moved-vertex data motion polyline))
            ((of "INSERT" "PDFUNDERLAY" "PDFREFERENCE") (%moved-insert data motion))
            ((of "LEADER") (%moved-leader data motion))
            ((of "ACAD_TABLE") (funcall '%moved-table host data motion))
            ((of "MULTILEADER") (funcall '%moved-multileader data motion mirror-text))
            ((of "HATCH") (%moved-hatch data motion))
            ((of "REGION") (funcall '%moved-region data motion))
            ((of "3DSOLID" "BODY" "SURFACE" "PLANESURFACE") (funcall '%moved-body data motion))
            ((of "EXTRUDEDSURFACE") (funcall '%moved-extrusion data motion))
            ((of "REVOLVEDSURFACE" "SWEPTSURFACE") (funcall '%moved-sweep data motion))
            ((of "LOFTEDSURFACE") (funcall '%moved-loft data motion))
            ((of "ATTRIB" "ATTDEF") (funcall '%moved-attribute data motion mirror-text))
            ((of "TEXT" "SHAPE") (%moved-text data motion mirror-text))
            ((of "MTEXT") (%moved-mtext data motion mirror-text))
            ((of "MLINE") (%moved-mline data motion))
            ((of "SECTIONOBJECT") (funcall '%moved-section data motion))
            ((of "DIMENSION" "ARC_DIMENSION" "LARGE_RADIAL_DIMENSION") (%moved-dimension host data motion))
            ((of "SEQEND") data)
            ;; its place and its size on the sheet, not what it shows
            ((of "VIEWPORT")
             (%map-groups (lambda (code value)
                            (case code
                              (10 (%move-point motion (%3d value)))
                              ((40 41) (* (motion-scale motion) (%num value)))))
                          data))
            ;; the sides of a pixel, not points
            ((of "IMAGE" "WIPEOUT")
             (%map-groups (lambda (code value)
                            (case code
                              (10 (%move-point motion (%3d value)))
                              ((11 12) (%move-vector motion (%3d value)))))
                          data))
            ((of "TOLERANCE")
             (%map-groups (lambda (code value)
                            (case code
                              (10 (%move-point motion (%3d value)))
                              (11 (let ((direction (%move-vector motion (%3d value))))
                                    (if (%bricscad-p) direction (%unit-vector direction))))))
                          data))
            (t (%map-groups (lambda (code value)
                              (and (<= 10 code 13) (consp value)
                                   (if (cddr value)
                                       (%move-point motion (%3d value))
                                       (%flat (%move-point motion (%3d value))))))
                            data))))))

(defun %entity-parts (host entity)
  "The attributes or vertices of ENTITY; other kinds have none, which saves a search."
  (when (member (entity-handle-kind entity) '(:insert :polyline))
    (loop for handle in (%entity-subentity-handles host entity)
          for sub = (cador-find-entity-by-handle host handle)
          when sub collect sub)))

(defun %move-entity (host entity motion &key (mirror-text t))
  "Apply MOTION to ENTITY and to its attributes or vertices."
  (let ((polyline (entity-handle-data entity))
        (finish (funcall '%moved-contexts host entity motion mirror-text)))
    (dolist (one (cons entity (%entity-parts host entity)))
      (setf (entity-handle-data one)
            (%moved-groups host (entity-handle-data one) motion
                           :polyline polyline :mirror-text mirror-text)))
    (when finish (funcall finish))
    (funcall '%move-breaks host entity motion)
    (when (and (member (entity-handle-kind entity) '(:hatch :dimension :arc_dimension :large_radial_dimension :leader))
               (listp *command-moved-hatches*))
      (pushnew entity *command-moved-hatches*))
    (%note-entity-modified entity)
    entity))

(defun %copy-moved (host entity motion &key (mirror-text t) in-command)
  "A copy of ENTITY to which MOTION was applied. The reactors hear of the copy; IN-COMMAND
they hear of the motion too, at the end of the command (measured for COPY)."
  (let ((new (%clone-entity-with-run host entity :signal in-command)))
    (if in-command
        (%move-entity host new motion :mirror-text mirror-text)
        (let ((*pending-modified-entities* '()))
          (%move-entity host new motion :mirror-text mirror-text)))
    (if in-command
        (push (cons entity new) *command-copies*)
        (progn (funcall '%hatch-copied-alone host entity new)
               (%signal-entity-appended new entity)))
    new))

(defun %entity-translate (host entity dx dy dz)
  (%move-entity host entity (%translation dx dy dz)))

(defun %entity-rotate-one (host entity bx by angle)
  (%move-entity host entity (%rotation (list bx by 0) '(0.0d0 0.0d0 1.0d0) angle)))

(defun %mirror-text-p (host) (not (eql 0 (%sysvar-value host "MIRRTEXT" 0))))

;;; --- Dimensions ------------------------------------------------------------------------

(defparameter *dimension-points*
  '(("AcDbAlignedDimension" 10 13 14) ("AcDbRotatedDimension" 10 13 14)
    ("AcDbOrdinateDimension" 10 13 14) ("AcDbRadialDimension" 10 15)
    ("AcDbDiametricDimension" 10 15) ("AcDbRadialDimensionLarge" 10 13 14 15) ("AcDb2LineAngularDimension" 10 13 14 15 16)
    ("AcDb3PointAngularDimension" 10 13 14 15) ("AcDbArcDimension" 10 13 14 15))
  "Class -> the groups with a point of the drawing.")

(defun %dimension-class (data)
  (cdr (find 100 data :key (lambda (pair) (and (consp pair) (car pair))) :from-end t)))

(defparameter *linear-dimensions* '("AcDbAlignedDimension" "AcDbRotatedDimension"))

(defun %fresh-dimension (host data class)
  "A dimension of CLASS made from the points of DATA, or NIL. Called with *DIMENSION-DATA* bound to
DATA."
  (flet ((at (code) (%3d (%group data code)))
         (is (name) (string= class name)))
    (let* ((*redrawn-dimension-block* (%group data 2))
           (placed (and (logtest 128 (%group data 70 0)) (at 11)))
           (leader (if placed (%vlen (%v- placed (at 15))) (%num (%group data 40 0.0d0)))))
      (cond ((is "AcDbAlignedDimension") (%add-dim-aligned host nil (at 13) (at 14) (at 10)))
            ((is "AcDbRotatedDimension")
             (%add-dim-rotated host nil (at 13) (at 14) (at 10) (%num (%group data 50 0.0d0))))
            ((is "AcDbRadialDimension")
             (%add-dim-radial host nil (at 10) (at 15) leader))
            ((is "AcDbRadialDimensionLarge")
             (%add-dim-radial-large host nil (at 10) (at 15) (at 13) (at 14)
                                    (or (%dimension-value host data "DIMJOGANG") (/ pi 4))))
            ((is "AcDbDiametricDimension")
             (%add-dim-diametric host nil (at 15) (at 10) leader))
            ((is "AcDbOrdinateDimension")
             (%add-dim-ordinate host nil (at 13) (at 14)
                                (if (logtest 64 (%group data 70 0)) -1 0) (at 10)))
            ((is "AcDb2LineAngularDimension")
             (%add-dim-2-line-angular host (at 13) (at 14) (at 15) (at 10) (at 16)))
            ((is "AcDb3PointAngularDimension")
             (%add-dim-3-point-angular host nil (at 15) (at 13) (at 14) (at 10)))
            ((is "AcDbArcDimension")
             (%add-dim-arc host nil (at 15) (at 13) (at 14) (at 10)))))))

(defun %redrawn-groups (data fresh class)
  "The dimension DATA of CLASS with the place of its text and its measure as in FRESH."
  (dolist (code (cond ((member class *linear-dimensions* :test #'string=) '(10 11 42))
                      ((string= class "AcDbRadialDimensionLarge") '(11 14 42))
                      (t '(11 42)))
                data)
    (setf data (%put-group data code (%group fresh code)))))

(defun %redrawn-dimension (host data class)
  "The dimension DATA, whose points or variables changed, made again, or NIL. Called with
*DIMENSION-DATA* bound to DATA."
  (let ((fresh (%fresh-dimension host data class)))
    (and fresh (%redrawn-groups data fresh class))))

(defun %moved-dimension (host data motion)
  (let* ((class (%dimension-class data))
         (codes (rest (assoc class *dimension-points* :test #'equal)))
         (plane (%plane-motion motion (%group data 210 '(0 0 1))))
         (scale (motion-scale motion)) (block (%group data 2))
         (angular (member class '("AcDb2LineAngularDimension" "AcDb3PointAngularDimension")
                          :test #'equal))
         (seen '())
         (moved (%map-groups
                 (lambda (code value)
                   (cond ((and (member code codes) (consp value) (not (member code seen)))
                          (push code seen)
                          (%move-point motion (%3d value)))
                         ((eql code 11) (funcall (plane-point plane) (%3d value)))
                         ((and (eql code 50) (equal class "AcDbRotatedDimension"))
                          (%move-angle plane (%num value)))
                         ((and (eql code 42) (not (member 42 seen)))
                          (push 42 seen)
                          (if angular value (* scale (%num value))))))
                 data))
         (moved (%put-group moved 12 (list 0.0d0 0.0d0 (third (%group moved 11)))))
         (moved (funcall '%jog-moved host (%put-normal moved (plane-normal plane)) motion))
         (drawn (and (stringp block) (cador-find-table-record host :block-record block))))
    (cond ((and drawn (equal (plane-normal plane) '(0.0d0 0.0d0 1.0d0))
                (member class *linear-dimensions* :test #'equal)
                (let ((*dimension-data* moved)) (%redrawn-dimension host moved class))))
          (t (when drawn
               (dolist (part (%dimension-block-entities host block))
                 (setf (entity-handle-data part)
                       (%moved-groups host (entity-handle-data part) motion :mirror-text nil))))
             moved))))
