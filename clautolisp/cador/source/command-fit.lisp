;;;; command-fit.lisp -- FITLINE, FITARC and XFACES of BricsCAD, and MODEL.
;;;; Measured on 2026-12-27 on BricsCAD V25.2 and V27.1, MODEL also on AutoCAD 2022: probes/sunset/probe-fit-commands.lsp, -2 and -3.

(in-package #:clautolisp.cador)

;;; --- The points of the entities ------------------------------------------------------------------------------------------

(defun %vertices-of-curve (curve)
  "The points of the polyline CURVE at its whole parameters."
  (loop for at from (round (clautolisp.autolisp-host:curve-start-param curve)) to (round (clautolisp.autolisp-host:curve-end-param curve))
        for point = (ignore-errors (clautolisp.autolisp-host:curve-point-at-param curve at))
        when point collect (%3d point)))

(defun %points-to-fit (host entity)
  "The points of ENTITY, in the world, that a line or an arc is fitted to: both ends of each side of a polyline, so that those
between two sides count twice; the ends of the other open curves, but for ellipses; the corners of a face; the place of a text."
  (let ((kind (entity-handle-kind entity)))
    (flet ((ends (curve)
             (let ((from (ignore-errors (clautolisp.autolisp-host:curve-start-point curve)))
                   (to (ignore-errors (clautolisp.autolisp-host:curve-end-point curve))))
               (and from to (< 1d-9 (%vlen (%v- (%3d from) (%3d to)))) (list (%3d from) (%3d to))))))
      (case kind
        ((:line :arc :spline) (let ((curve (%curve-of host entity))) (and curve (ends curve))))
        ((:lwpolyline :polyline)
         (let ((curve (%curve-of host entity)))
           (cond ((null curve) '())
                 ;; V25 takes only the ends of one of space
                 ((and (eq :polyline kind) (logtest 8 (or (%entity-group-value entity 70) 0)) (< (or (%current-dialect-version) 27) 26))
                  (ends curve))
                 (t (loop for (from to) on (%vertices-of-curve curve) while to append (list from to))))))
        ((:3dface :solid :trace) (%all-group-points entity '(10 11 12 13)))
        ((:point :text :mtext :insert) (%all-group-points entity '(10)))))))

;;; --- The line and the circle ---------------------------------------------------------------------------------------------

(defun %spread-of-points (points)
  "(values CENTROID AXES): ((AMOUNT DIRECTION) ...), the directions in which POINTS are spread, the most first."
  (let* ((count (length points)) (centre (%v* (/ 1.0d0 count) (reduce #'%v+ points)))
         (m (make-array '(3 3) :initial-element 0.0d0)) (d (make-array '(3 3) :initial-element 0.0d0)))
    (dolist (point points)
      (let ((v (%v- point centre)))
        (dotimes (i 3) (dotimes (j 3) (incf (aref m i j) (* (elt v i) (elt v j)))))))
    (let ((trace (+ (aref m 0 0) (aref m 1 1) (aref m 2 2))))
      (dotimes (i 3) (setf (aref d i i) 1.0d0))
      (loop repeat 40
            do (loop for (p q) in '((0 1) (1 2) (0 2))
                     do (let ((off (aref m p q)))
                          (unless (<= (abs off) (* 1d-14 trace))
                            (let* ((theta (/ (- (aref m q q) (aref m p p)) (* 2 off)))
                                   (tangent (/ (if (minusp theta) -1 1) (+ (abs theta) (sqrt (+ 1 (* theta theta))))))
                                   (c (/ (sqrt (+ 1 (* tangent tangent))))) (s (* tangent c)))
                              (flet ((turn (one other set)
                                       (dotimes (k 3)
                                         (let ((a (funcall one k)) (b (funcall other k)))
                                           (funcall set k (- (* c a) (* s b)) (+ (* s a) (* c b)))))))
                                (turn (lambda (k) (aref m k p)) (lambda (k) (aref m k q))
                                      (lambda (k a b) (setf (aref m k p) a (aref m k q) b)))
                                (turn (lambda (k) (aref m p k)) (lambda (k) (aref m q k))
                                      (lambda (k a b) (setf (aref m p k) a (aref m q k) b)))
                                (turn (lambda (k) (aref d k p)) (lambda (k) (aref d k q))
                                      (lambda (k a b) (setf (aref d k p) a (aref d k q) b)))))))))
      (values centre (sort (loop for i below 3 collect (list (aref m i i) (loop for k below 3 collect (aref d k i)))) #'> :key #'first)))))

(defun %fitted-line-way (way)
  "The unit vector WAY or the other way round, as BricsCAD draws its line: to the left when it goes more along X than
along Y and Z, but for one that is along X; else up."
  (let* ((largest (reduce #'max way :key #'abs))
         ;; at 45 degrees it is not along X
         (most (or (position-if (lambda (n) (< (- largest (abs n)) 1d-9)) way :from-end t) 0))
         (flat (and (zerop most) (every (lambda (n) (< (abs n) 1d-12)) (rest way)))))
    (if (eq (plusp (elt way most)) (or flat (plusp most))) way (%v* -1 way))))

(defun %fitted-line (points)
  "(FROM TO) of the line with the least squares of the distances from POINTS, or NIL."
  (multiple-value-bind (centre axes) (%spread-of-points points)
    (destructuring-bind ((most way) (next other) last) axes
      (declare (ignore other last))
      (when (and (< 1d-18 most) (< (* 1d-12 most) (- most next)))
        (let* ((way (%fitted-line-way way)) (places (mapcar (lambda (point) (%dot-product way (%v- point centre))) points)))
          (list (%v+ centre (%v* (reduce #'min places) way)) (%v+ centre (%v* (reduce #'max places) way))))))))

(defun %fitted-circle (points)
  "(values X Y RADIUS) of the circle with the least squares of the distances from POINTS, (X Y) ..., not in a line. BricsCAD stops
a little earlier: a flat bow of the radius 25.649 has 25.642 there."
  (let* ((count (length points)) (mx (/ (reduce #'+ points :key #'first) count)) (my (/ (reduce #'+ points :key #'second) count))
         (points (loop for (x y) in points collect (list (- x mx) (- y my)))))
    (flet ((least (rows wanted)
             ;; the three numbers with the least squares of what ROWS leave of WANTED
             (handler-case
                 (%solve-linear (loop for i below 3 collect (coerce (loop for j below 3 collect (loop for row in rows sum (* (elt row i) (elt row j)))) 'vector))
                                (loop for i below 3 collect (loop for row in rows for w in wanted sum (* w (elt row i)))))
               (arithmetic-error () nil))))
      ;; first the one that is found at once, then the true one, nearer each time
      (destructuring-bind (&optional a b c)
          (least (loop for (x y) in points collect (list x y 1.0d0)) (loop for (x y) in points collect (- (+ (* x x) (* y y)))))
        (when a
          (let ((x (/ a -2)) (y (/ b -2)) (radius (sqrt (max 0.0d0 (- (/ (+ (* a a) (* b b)) 4) c)))))
            (loop repeat 200
                  do (let ((step (least (loop for (px py) in points
                                              for distance = (max 1d-300 (sqrt (+ (expt (- px x) 2) (expt (- py y) 2))))
                                              collect (list (/ (- x px) distance) (/ (- y py) distance) -1.0d0))
                                        (loop for (px py) in points collect (- radius (sqrt (+ (expt (- px x) 2) (expt (- py y) 2))))))))
                       (unless step (return))
                       (incf x (first step)) (incf y (second step)) (incf radius (third step))
                       (when (< (reduce #'max step :key #'abs) (* 1d-13 radius)) (return))))
            (values (+ x mx) (+ y my) radius)))))))

(defun %fitted-arc (points gap)
  "The groups of the arc, or the circle when no two points are farther from each other than GAP degrees, through POINTS; NIL
when they are fewer than three or in a line."
  (multiple-value-bind (centre axes) (if points (%spread-of-points points) (values nil '((0 nil) (0 nil) (0 (0 0 1)))))
    (when (< (* 1d-12 (first (first axes))) (first (second axes)))
      (let* ((normal (let ((way (second (third axes))))
                       (if (minusp (find (reduce #'max way :key #'abs) way :key #'abs :test #'=)) (%v* -1 way) way)))
             (frame (%plane-axes normal)) (flat (mapcar (lambda (point) (%world->plane frame point)) points)))
        (multiple-value-bind (x y radius) (%fitted-circle flat)
          (when x
            (let* ((angles (sort (loop for (px py) in flat collect (mod (atan (- py y) (- px x)) (* 2 pi))) #'<))
                   (height (third (%world->plane frame centre))) (widest 0.0d0) (from nil) (to nil))
              ;; the arc begins after the widest gap, the last one of those
              (loop for (angle next) on angles
                    for after = (or next (+ (* 2 pi) (first angles)))
                    do (when (<= (- widest 1d-9) (- after angle)) (setf widest (- after angle) from (or next (first angles)) to angle)))
              (append (list (cons 0 (if (<= widest (+ 1d-9 (%angle-from-degrees gap))) "CIRCLE" "ARC"))
                            (cons 10 (list x y height)) (cons 40 radius) (cons 210 normal))
                      (when (< (+ 1d-9 (%angle-from-degrees gap)) widest)
                        (list (cons 50 from) (cons 51 to)))))))))))

;;; --- FITLINE and FITARC --------------------------------------------------------------------------------------------------

(defvar *fit-options* '(:delete nil :space nil :entire nil :gap 60)
  "What FITLINE and FITARC keep from one time to the next, both the same.")

(defun %fit-option (name) (getf *fit-options* name))

(defun (setf %fit-option) (value name)
  (setf *fit-options* (list* name value (loop for (key old) on *fit-options* by #'cddr unless (eq key name) append (list key old))))
  value)

(defun %answer-fit-switch (name)
  "Yes or No for the option NAME. RETURN keeps what is shown, but V27 takes the other one."
  (setf (%fit-option name)
        (%answer-yes-p (if (<= 27 (or (%current-dialect-version) 27)) (not (%fit-option name)) (%fit-option name)))))

(defun %answer-gap ()
  (loop (let ((gap (%answer '(:number))))
          (cond ((null gap) (return))
                ((<= 0 gap) (return (setf (%fit-option :gap) gap)))))))

(defun %answer-fit-options (arc)
  "The options that come first. True when there was one."
  (let ((answered nil))
    (loop
      (let ((token (first *answers*)))
        (flet ((option (&rest names) (when (apply #'%command-option-p token names) (setf answered t) (pop *answers*) t)))
          (cond ((option "e" "entire") (%answer-fit-switch :entire))
                ((option "f" "fit") (%answer-fit-switch :space))
                ((option "d" "delete") (%answer-fit-switch :delete))
                ((and arc (option "g" "gap")) (%answer-gap))
                (t (return answered))))))))

(defun %entities-of-space (host)
  "The entities of the space that is current."
  (let ((found '()))
    (clautolisp.drawing:do-entities (entity (cador-active-drawing host))
      (when (and (clautolisp.drawing:graphical-entity-p entity) (not (entity-handle-deleted-p entity))
                 ;; not in a block
                 (main-space-entity-p entity) (%in-active-space-p host entity))
        (push entity found)))
    (nreverse found)))

(defun %fit-entities (host entities arc)
  "(values GROUPS POINTS): what is fitted to ENTITIES in the plane of the UCS, or in space; NIL when nothing can be."
  (let* ((frame (or *command-ucs* '((0.0d0 0.0d0 0.0d0) (1.0d0 0.0d0 0.0d0) (0.0d0 1.0d0 0.0d0)))) (motion (%frame-motion frame))
         (up (%vunit (%cross-product (second frame) (third frame))))
         (points (loop for entity in entities append (%points-to-fit host entity))))
    (unless (%fit-option :space)
      (setf points (loop for point in points
                         collect (%v- point (%v* (%dot-product up (%v- point (first frame))) up)))))
    (cond ((null points) nil)
          (arc (%fitted-arc points (%fit-option :gap)))
          (t (let* ((back (%frame-inverse frame))
                    ;; the way of the line is that of its coordinates in the UCS
                    (line (%fitted-line (if (%fit-option :space) points (mapcar (lambda (point) (%move-point back point)) points)))))
               (when line
                 (destructuring-bind (from to) (if (%fit-option :space) line (mapcar (lambda (point) (%move-point motion point)) line))
                   (list (cons 0 "LINE") (cons 10 from) (cons 11 to)))))))))

(defun %fit-command (host tokens arc)
  "FITLINE, or FITARC when ARC. The options are kept when the command has ended: one whose answers come in several calls begins
again each time, and the products forget those of one that is cancelled."
  (let ((kept *fit-options*))
    (multiple-value-prog1 (let ((*fit-options* kept)) (prog1 (%run-fit host tokens arc) (setf kept *fit-options*)))
      (unless (%input-ended-early-p) (setf *fit-options* kept)))))

(defun %run-fit (host tokens arc)
  (let ((*answers* tokens))
    (catch 'no-more-answers
      (flet ((unfit-p (entities) (and arc (null (%fit-entities host entities t)))))
        ;; FITARC ends at once where the whole drawing gives no arc
        (when (and (%fit-option :entire) (unfit-p (%entities-of-space host))) (throw 'no-more-answers t))
        (let* ((answered (%answer-fit-options arc))
               (first (let ((token (first *answers*)))
                        (and (stringp token) (string/= "" token) (safe-find-entity (cador-active-drawing host) token)))))
          (when (or (null *answers*) (%note-input-end (first *answers*))) (setf *answers* '()) (throw 'no-more-answers t))
          ;; and at a first object that alone gives none
          (when (and first (not (%fit-option :entire)) (unfit-p (list first))) (pop *answers*) (throw 'no-more-answers t))
          (let ((entities (%answer-selection host)))
            (unless (or entities answered) (setf (%fit-option :entire) t))
            (when (%fit-option :entire) (setf entities (%entities-of-space host)))
            (unless (%input-ended-early-p)
              (let ((groups (and entities (%fit-entities host entities arc))))
                (cond (groups
                       (when (%fit-option :delete) (dolist (entity entities) (%erase-entity-and-run host entity)))
                       (let ((*command-draws* nil))
                         (%command-entity host (list* (first groups) (cons 8 (%current-layer-name host)) (rest groups)))))
                      (entities
                       ;; BricsCAD draws a line with coordinates of -922337203685478 there
                       (%command-notice host "Nothing can be fitted to these entities.")))))))))
    *answers*))

(defun %cmd-fitline (host tokens) (%fit-command host tokens nil))
(defun %cmd-fitarc (host tokens) (%fit-command host tokens t))

;;; --- XFACES ----------------------------------------------------------------------------------------------------------------

(defun %nearer-side (host sides)
  "The one of SIDES that faces the viewer most."
  (if (rest sides)
      (let ((way (%vunit (%3d (%sysvar-value host "VIEWDIR" '(0 0 1))))) (best nil) (most nil))
        (dolist (side sides best)
          (let ((toward (if (eq :plane (sface-kind side)) (%dot-product way (%vunit (sface-axis side))) 0)))
            (when (or (null most) (< most toward)) (setf best side most toward)))))
      (first sides)))

(defun %connected-sides (faces sides)
  "SIDES of the solid of FACES in groups that have edges in common."
  (let ((edges (%edges-of-solid faces)) (groups (mapcar #'list sides)))
    (dolist (sedge edges groups)
      (let ((one (find (sedge-one sedge) groups :test #'member)) (two (find (sedge-two sedge) groups :test #'member)))
        (when (and one two (not (eq one two)))
          (setf groups (substitute (append one two) one (remove two groups))))))))

(defun %extracted-faces (host faces sides motion)
  "The groups of a region, or a surface, of the connected SIDES, moved by MOTION."
  (flet ((point (p) (%move-point motion p)) (vector-of (v) (%move-vector motion v)))
    (let ((side (first sides)))
      (declare (ignorable faces))
      (if (and (null (rest sides)) (eq :plane (sface-kind side)))
          (%region-data host (list (%mapped-face (make-region-face :normal (sface-axis side) :loops (sface-loops side)) #'point #'vector-of)))
          (%surface-data host "SURFACE"
                         (loop for side in sides
                               for new = (%moved-surface side motion)
                               do (setf (sface-loops new)
                                        (loop for loop in (sface-loops side)
                                              collect (mapcar (lambda (edge) (%mapped-redge edge #'point #'vector-of)) loop)))
                               collect new))))))

(defun %cmd-xfaces (host tokens)
  "XFACES: picks of sides of solids, with Move for a displacement, until RETURN. Each side that is flat becomes a region, and
those that have an edge in common, or are not flat, a surface."
  (let ((*answers* tokens) (chosen '()) (move nil) (motion (%translation 0.0d0 0.0d0 0.0d0)))
    (catch 'no-more-answers
      (loop
        (let ((token (first *answers*)))
          (when (or (null token) (%note-input-end token)) (setf *answers* '()) (throw 'no-more-answers t))
          (pop *answers*)
          (cond ((equal "" token) (when chosen (return)))
                ((%command-option-p token "m" "move") (setf move t) (when chosen (return)))
                (t (multiple-value-bind (solid faces point) (%picked-solid host token :as :side)
                     (when (and solid point)
                       (let ((side (%nearer-side host (%faces-picked host faces point)))
                             (entry (or (assoc solid chosen) (first (push (list solid faces) chosen)))))
                         ;; the faces of the entry: each pick reads them anew
                         (when side
                           (let ((own (find-if (lambda (face) (or (eq face side) (%same-side-p face side))) (second entry))))
                             (when own (setf (cddr entry) (adjoin own (cddr entry))))))
                         (unless (cddr entry) (setf chosen (remove entry chosen))))))))))
      (when move
        (let* ((by (or (%answer '(:point) '(:displacement "d" "displacement")) :displacement)))
          (setf motion (apply #'%translation (if (consp by) (%v- (%answer-point) by) (%answer-point))))))
      (dolist (entry (reverse chosen))
        (destructuring-bind (solid faces . sides) entry
          (declare (ignore solid))
          (dolist (group (%connected-sides faces (reverse sides)))
            (%host-add-entity host (%extracted-faces host faces group motion) 'command)))))
    *answers*))

(defun %same-side-p (one other)
  (and (eq (sface-kind one) (sface-kind other)) (equalp (sface-centre one) (sface-centre other)) (equalp (sface-axis one) (sface-axis other))))

;;; --- MODEL -------------------------------------------------------------------------------------------------------------------

(defun %cmd-model (host tokens)
  "MODEL: go to the model."
  (host-setvar host "CTAB" "Model")
  tokens)

(define-cador-command "FITLINE" '%cmd-fitline)
(define-cador-command "FITARC" '%cmd-fitarc)
(define-cador-command "XFACES" '%cmd-xfaces)
(define-cador-command "MODEL" '%cmd-model)
