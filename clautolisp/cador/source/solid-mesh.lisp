;;;; solid-mesh.lisp -- the surface of a solid as triangles, for STLOUT.
;;;;
;;;; An edge has the same points for both of its faces, so that the triangles close. A face is cut in the plane of its own
;;;; coordinates (of %FACE-PLACE for one that is not flat): by its corners first, then the points inside a round face are put in,
;;;; and the sides that are no edges are turned until the triangles are those of Delaunay.

(in-package #:clautolisp.cador)

;;; --- points in the plane ------------------------------------------------------------------------------------------

(defstruct (mesh-point (:conc-name mpoint-))
  "A point of a face: X and Y in its plane, PLACE in the world, NUMBER that of the place. Several may have one NUMBER: the two sides
of a seam, or the top of a cone."
  (x 0.0d0 :type double-float) (y 0.0d0 :type double-float) place number)

(declaim (inline %mesh-turn))
(defun %mesh-turn (a b c)
  "Twice the area of the triangle A B C, positive when it turns to the left."
  (- (* (- (mpoint-x b) (mpoint-x a)) (- (mpoint-y c) (mpoint-y a)))
     (* (- (mpoint-y b) (mpoint-y a)) (- (mpoint-x c) (mpoint-x a)))))

(defun %mesh-area (loop)
  "Twice the area in LOOP, positive when it goes to the left."
  (let ((first (first loop))) (loop for (a b) on (rest loop) while b sum (%mesh-turn first a b))))

(defun %same-mesh-place-p (a b) (and (= (mpoint-x a) (mpoint-x b)) (= (mpoint-y a) (mpoint-y b))))

(defun %in-mesh-loop-p (point loop)
  (let ((in nil) (x (mpoint-x point)) (y (mpoint-y point)))
    (loop for (a next) on loop for b = (or next (first loop))
          do (when (and (not (eq (< y (mpoint-y a)) (< y (mpoint-y b))))
                        (< x (+ (mpoint-x a) (/ (* (- (mpoint-x b) (mpoint-x a)) (- y (mpoint-y a))) (- (mpoint-y b) (mpoint-y a))))))
               (setf in (not in))))
    in))

(defun %mesh-sides-cross-p (a b c d)
  (and (minusp (* (%mesh-turn a b c) (%mesh-turn a b d))) (minusp (* (%mesh-turn c d a) (%mesh-turn c d b)))))

(defun %with-mesh-hole (outer hole)
  "The loop OUTER with a bridge to HOLE, around it and back."
  (let* ((loops (list outer hole))
         (best nil))
    (dolist (from outer)
      (dolist (to hole)
        (let ((size (+ (expt (- (mpoint-x to) (mpoint-x from)) 2) (expt (- (mpoint-y to) (mpoint-y from)) 2))))
          (when (and (or (null best) (< size (first best)))
                     (loop for loop in loops
                           never (loop for (a next) on loop for b = (or next (first loop))
                                       thereis (%mesh-sides-cross-p from to a b))))
            (setf best (list size from to))))))
    (if best
        (destructuring-bind (from to) (rest best)
          (let ((at (position from outer)) (start (position to hole)))
            (append (subseq outer 0 (1+ at)) (nthcdr start hole) (subseq hole 0 start) (list to) (nthcdr at outer))))
        outer)))

;;; --- triangles ----------------------------------------------------------------------------------------------------

(defun %cut-mesh-loop (loop)
  "The triangles, lists of three points, of the inside of LOOP, which goes to the left: a corner after the other is cut off."
  (let ((points (coerce loop 'vector)) (triangles '()))
    (flet ((corner (at) (aref points (mod at (length points))))
           (without (at) (setf points (concatenate 'vector (subseq points 0 at) (subseq points (1+ at))))))
      (loop while (< 3 (length points))
            do (let* ((count (length points))
                      (hollow (loop for at below count
                                    when (<= (%mesh-turn (corner (+ at -1 count)) (corner at) (corner (1+ at))) 0) collect (corner at)))
                      (ear (loop for at below count
                                 for a = (corner (+ at -1 count)) for b = (corner at) for c = (corner (1+ at))
                                 when (and (plusp (%mesh-turn a b c))
                                           (loop for point in hollow
                                                 never (and (not (%same-mesh-place-p point a)) (not (%same-mesh-place-p point b))
                                                            (not (%same-mesh-place-p point c))
                                                            (<= 0 (%mesh-turn a b point)) (<= 0 (%mesh-turn b c point))
                                                            (<= 0 (%mesh-turn c a point)))))
                                   do (return at)))
                      ;; no corner left: what remains is flat; the turned sides see to it later
                      (at (or ear (position-if (lambda (at) (zerop (%mesh-turn (corner (+ at -1 count)) (corner at) (corner (1+ at)))))
                                               (loop for i below count collect i))
                              0)))
                 (push (list (corner (+ at -1 count)) (corner at) (corner (1+ at))) triangles)
                 (without at)))
      (when (= 3 (length points)) (push (coerce points 'list) triangles)))
    (nreverse triangles)))

(defun %put-into-mesh (point triangles)
  "TRIANGLES, a list, with POINT, which is in one of them, or on a side that two have."
  (loop for rest on triangles
        for (a b c) = (first rest)
        for size = (%mesh-turn a b c) for least = (* -1d-9 size)
        do (when (and (plusp size) (<= least (%mesh-turn a b point)) (<= least (%mesh-turn b c point)) (<= least (%mesh-turn c a point)))
             (return
               (loop for (from to across) in (list (list a b c) (list b c a) (list c a b))
                     do (when (<= (%mesh-turn from to point) (* 1d-9 size))
                          (let ((other (member-if (lambda (triangle) (loop for (p q) on (append triangle (list (first triangle)))
                                                                           thereis (and (eq p to) (eq q from))))
                                                  triangles)))
                            (when other
                              (let ((far (find-if-not (lambda (p) (or (eq p from) (eq p to))) (first other))))
                                (setf (first rest) (list from point across) (first other) (list to point far))
                                (return (list* (list point to across) (list point from far) triangles))))))
                     finally (setf (first rest) (list a b point))
                             (return (list* (list b c point) (list c a point) triangles)))))
        finally (return triangles)))

(defun %mesh-angle (a at b)
  "The angle at AT between A and B."
  (let ((x1 (- (mpoint-x a) (mpoint-x at))) (y1 (- (mpoint-y a) (mpoint-y at)))
        (x2 (- (mpoint-x b) (mpoint-x at))) (y2 (- (mpoint-y b) (mpoint-y at))))
    (abs (atan (- (* x1 y2) (* y1 x2)) (+ (* x1 x2) (* y1 y2))))))

(defun %turned-mesh-sides (triangles fixed)
  "TRIANGLES after the sides that are not in the table FIXED were turned as Delaunay wants. A side is a pair of points."
  (let ((all (coerce triangles 'vector)))
    (loop repeat 500
          do (let ((sides (make-hash-table :test #'eq :size (* 2 (length all)))) (touched (make-array (length all) :initial-element nil)) (turned nil))
               ;; the table has for a point the sides from it: (TO TRIANGLE ACROSS)
               (loop for triangle across all for number from 0
                     do (destructuring-bind (a b c) triangle
                          (push (list b number c) (gethash a sides)) (push (list c number a) (gethash b sides)) (push (list a number b) (gethash c sides))))
               (loop for number below (length all)
                     do (destructuring-bind (a b c) (aref all number)
                          (loop for (from to across) in (list (list a b c) (list b c a) (list c a b))
                                until (aref touched number)
                                do (let ((other (assoc from (gethash to sides) :test #'eq)))
                                     (when (and other (not (aref touched (second other))) (not (member to (gethash from fixed) :test #'eq))
                                                (not (member from (gethash to fixed) :test #'eq)))
                                       (let ((far (third other)))
                                         (when (and (plusp (%mesh-turn far across from)) (plusp (%mesh-turn across far to))
                                                    (< (+ +half-turn+ 1d-7) (+ (%mesh-angle from across to) (%mesh-angle from far to))))
                                           (setf (aref all number) (list from far across) (aref all (second other)) (list far to across)
                                                 (aref touched number) t (aref touched (second other)) t turned t))))))))
               (unless turned (return))))
    (coerce all 'list)))

(defun %mesh-of-loops (outer holes inside)
  "The triangles of the inside of OUTER without HOLES, with the points INSIDE."
  (let ((fixed (make-hash-table :test #'eq)) (loop outer))
    (dolist (loop (cons outer holes))
      (loop for (a next) on loop do (push (or next (first loop)) (gethash a fixed))))
    (dolist (hole holes) (setf loop (%with-mesh-hole loop hole)))
    (let ((triangles (%cut-mesh-loop loop)))
      (dolist (point inside) (setf triangles (%put-into-mesh point triangles)))
      (%turned-mesh-sides triangles fixed))))

;;; --- faces --------------------------------------------------------------------------------------------------------

(defvar *mesh-places* nil "The places of the mesh that is made: a table from rounded coordinates to (PLACE . NUMBER).")
(defvar *mesh-gap* 1.0d0 "How far a triangle may be from the face.")
(defvar *mesh-turn-count* nil "A function of a radius: into how many parts, a real number, a whole turn of it is cut.")

(defun %mesh-place (point)
  "(values PLACE NUMBER) of POINT, those of one that was there before when it is near."
  (flet ((key (offsets) (mapcar (lambda (value offset) (+ offset (floor value 1d-6))) point offsets)))
    (dolist (x '(0 -1 1))
      (dolist (y '(0 -1 1))
        (dolist (z '(0 -1 1))
          (dolist (known (gethash (key (list x y z)) *mesh-places*))
            (when (< (%vlen (%v- (car known) point)) 5d-7) (return-from %mesh-place (values (car known) (cdr known))))))))
    (let ((number (incf (gethash :count *mesh-places* -1))))
      (push (cons point number) (gethash (key '(0 0 0)) *mesh-places*))
      (values point number))))

(defun %mesh-point (x y place)
  (multiple-value-bind (place number) (%mesh-place place)
    (make-mesh-point :x (float x 1d0) :y (float y 1d0) :place place :number number)))

(defun %mesh-parts (radius angle)
  "Into how many parts ANGLE of a circle of RADIUS is cut."
  (max 1 (ceiling (- (/ (* (funcall *mesh-turn-count* radius) angle) +turn+) 1d-6))))

(defun %redge-places (edge)
  "The points of EDGE without its end, and the parts of it where they are."
  (if (redge-centre edge)
      (let ((parts (%mesh-parts (* (%vlen (redge-major edge)) (max 1 (redge-ratio edge))) (redge-sweep edge))))
        ;; no edge is one side, or two of them would be one
        (loop with parts = (max 2 parts) for i below parts collect (%redge-at edge (/ i parts))))
      (if (redge-curve edge)
          (let* ((turning (%scurve-turning (redge-curve edge))) (parts (max 2 (%mesh-parts (/ (%redge-length edge) (max turning 1d-6)) turning))))
            (loop for i below parts collect (%redge-at edge (/ i parts))))
          (list (redge-from edge)))))

(defun %flat-mesh-loops (face)
  "The loops of a plane FACE as points, the outer one first."
  (destructuring-bind (u v w) (%plane-axes (sface-axis face))
    (declare (ignore w))
    (let ((origin (sface-centre face)))
      (sort (loop for loop in (sface-loops face)
                  collect (loop for edge in loop
                                append (loop for point in (%redge-places edge)
                                             for out = (%v- point origin)
                                             collect (%mesh-point (%dot-product out u) (%dot-product out v) point))))
            #'> :key (lambda (loop) (abs (%mesh-area loop)))))))

(defun %curved-mesh-loop (face loop)
  "(values SAMPLES TURNS RISES): the points (U V PLACE) of LOOP on FACE, each near to the one before, and how often it goes around."
  (let* ((round (or (eq :round (sface-kind face)) (%ring-face-p face)))
         ;; the ends of a side between open curves are a whole turn apart, and not one place
         (open (and (member (sface-kind face) '(:ruled :lofted)) (not (scurve-closed (sface-profile face))))) (points (loop for edge in loop append (%redge-places edge))) (samples '())
         (start (position-if (lambda (point) (< 1d-9 (nth-value 4 (%face-place face point)))) points)))
    (unless start (return-from %curved-mesh-loop (values nil 0 0)))
    (setf points (append (nthcdr start points) (subseq points 0 start) (list (nth start points))))
    (dolist (point points)
      (multiple-value-bind (u v a b across) (%face-place face point)
        (declare (ignore a b))
        (let ((last (first samples)))
          (when last
            (when round (setf v (%past v (- (second last) +half-turn+))))
            (cond ((< across 1d-9) (setf u (first last)))
                  (t (unless open (setf u (%past u (- (first last) +half-turn+))))
                     ;; away from a pole in another direction than to it
                     (when (and (fourth last) (< 1d-9 (abs (- u (first last))))) (push (list u (second last) (third last) t) samples)))))
          (push (list u v point (< across 1d-9)) samples))))
    (setf samples (nreverse samples))
    (let ((first (first samples)) (last (first (last samples))))
      (values (butlast samples) (round (- (first last) (first first)) +turn+) (round (- (second last) (second first)) +turn+)))))

(defun %mesh-grid (low high count) (loop for i to count collect (+ low (/ (* i (- high low)) count))))

(defun %whole-mesh (face sphere columns rows)
  "The triangles of a whole sphere or ring, FACE, between COLUMNS around its axis and ROWS upwards."
  (let* ((points (make-array (list columns (1+ rows)))) (from (if sphere (%face-limits face) 0.0d0)) (height (if sphere (- (nth-value 1 (%face-limits face)) from) +turn+)))
    (dotimes (i columns)
      (dotimes (j (1+ rows))
        (let ((x (/ (* i +turn+) columns)) (y (+ from (/ (* j height) rows))))
          (setf (aref points i j) (%mesh-point x y (values (%face-point face x y)))))))
    (loop for i below columns for next = (mod (1+ i) columns)
          append (loop for j below rows
                       for a = (aref points i j) for b = (aref points next j) for c = (aref points next (1+ j)) for d = (aref points i (1+ j))
                       collect (list a b c) collect (list a c d)))))

(defun %twisted-p (face)
  "Whether FACE is made of lines that turn from one to the next, so that no flat triangles between two of them lie on it."
  (when (eq :ruled (sface-kind face))
    (loop with count = 16 for i below count for u = (* i (/ +turn+ count)) for next = (* (1+ i) (/ +turn+ count))
          thereis (let* ((low (%face-point face u 0)) (a (%v- (%face-point face next 0) low)) (b (%v- (%face-point face u 1) low)) (c (%v- (%face-point face next 1) low))
                         (up (%cross-product a b)) (size (%vlen up)))
                    (and (< 1d-9 size) (< (* 1d-3 (%vlen b)) (abs (/ (%dot-product up c) size))))))))

(defun %rows-across (face)
  "Into how many rows the side FACE between curves is cut from the first to the last one, so that none is farther from it than *MESH-GAP*."
  (let* ((parts 16) (most 0.0d0))
    (dotimes (i 17)
      (let* ((u (* i (/ +turn+ 16))) (places (coerce (loop for j to parts collect (%face-point face u (/ j parts))) 'vector)))
        (loop for j from 1 below parts
              do (setf most (max most (%vlen (loop for a in (aref places (1- j)) for b in (aref places j) for c in (aref places (1+ j)) collect (+ a (* -2 b) c))))))))
    (max 4 (min 64 (ceiling (* parts (sqrt (/ most 8 *mesh-gap*))))))))

(defun %curved-mesh (face)
  "The triangles of a FACE that is not flat, or :UNKNOWN. The gap is half as wide on a sphere of BricsCAD (probe-solid-files.lsp)."
  (let* ((lofted (or (eq :lofted (sface-kind face)) (%twisted-p face))) (cone (and (not lofted) (member (sface-kind face) '(:cone :swept :ruled)))) (sphere (and (not cone) (not lofted) (not (%ring-face-p face))))
         (outward (%face-outward face))
         ;; of a profile, half its size
         (wide (if (sface-profile face) (/ (%vlen (apply #'%v- (%box-of-points (coerce (scurve-points (sface-profile face)) 'list)))) 2) 0.0d0))
         (tube (if (sface-profile face) wide (abs (sface-radius face)))) (slope (if (eq :cone (sface-kind face)) (%cone-slope face) 0.0d0))
         (finer (if (%bricscad-p) 2 1))
         (around (funcall *mesh-turn-count* (if (or cone lofted) (if (sface-profile face) wide (%vlen (sface-major face))) (* finer (if (sface-profile face)
                                                                  (loop for point across (scurve-points (sface-profile face)) maximize (%dot-product (sface-major face) (%v- point (sface-centre face))))
                                                                  (+ (sface-ring face) tube))))))
         (up (cond (cone 1) (lofted (* +turn+ (%rows-across face))) (t (funcall *mesh-turn-count* (* finer tube)))))
         (loops (loop for loop in (remove-if #'%point-loop-p (sface-loops face))
                      collect (multiple-value-list (%curved-mesh-loop face loop))))
         (belts (remove-if (lambda (loop) (and (zerop (second loop)) (zerop (third loop)))) loops))
         (holes (mapcar #'first (set-difference loops belts)))
         (swapped (and belts (zerop (second (first belts))))))
    (when (and (null loops) (not cone) (not lofted))
      (return-from %curved-mesh (values (%whole-mesh face sphere (ceiling (- around 1d-6)) (ceiling (- (if sphere (/ up 2) up) 1d-6))) outward)))
    ;; X goes around with the belts: it is V when they go around the tube
    (flet ((x (sample) (if swapped (second sample) (first sample)))
           (y (sample) (if swapped (first sample) (second sample)))
           (place (x y) (values (if swapped (%face-point face y x) (%face-point face x y))))
           (area (samples) (loop for ((u v) next) on samples for (p q) = (or next (first samples)) sum (- (* u q) (* p v)))))
      (let* ((way (if swapped (- outward) outward)) (columns (ceiling (- (if swapped up around) 1d-6))) (outer nil) (seams nil))
        (labels ((moved (samples by) (mapcar (lambda (sample) (list (+ by (x sample)) (y sample) (third sample))) samples))
                 (belt (loop)
                   ;; its points from the left to the right, with the first one again at the end
                   (let* ((samples (moved (first loop) 0)) (samples (if (plusp (+ (second loop) (third loop))) samples (reverse samples)))
                          (first (first samples)))
                     (append samples (list (list (+ +turn+ (first first)) (second first) (third first))))))
                 (turned-belt (belt count)
                   ;; the same from its point COUNT on
                   (let ((start (mod count (1- (length belt)))) (open (butlast belt)))
                     (let ((points (append (nthcdr start open)
                                           (mapcar (lambda (p) (list* (+ +turn+ (first p)) (rest p))) (subseq open 0 start)))))
                       (append points (list (list* (+ +turn+ (first (first points))) (rest (first points))))))))
                 (nearest (belt x)
                   ;; the same from the point that is nearest to X on, a turn moved when that is nearer
                   (let* ((at (loop with best = nil for (u) in (butlast belt) for i from 0
                                    for gap = (abs (- u x (* +turn+ (round (- u x) +turn+))))
                                    do (when (or (null best) (< gap (- (car best) 1d-9))) (setf best (cons gap i)))
                                    finally (return (cdr best))))
                          (belt (turned-belt belt at)) (by (* -1 +turn+ (round (- (first (first belt)) x) +turn+))))
                     (mapcar (lambda (p) (list* (+ by (first p)) (rest p))) belt)))
                 (straight (y from) (mapcar (lambda (x) (list x y (place x y))) (%mesh-grid from (+ from +turn+) (max 3 columns))))
                 (seam (from to)
                   ;; the points between two, without them
                   (let ((count (if cone 1 (max 1 (ceiling (- (/ (* (if swapped around up) (abs (- (second to) (second from)))) +turn+) 1d-6))))))
                     (loop for i from 1 below count
                           collect (let ((x (+ (first from) (* (/ i count) (- (first to) (first from)))))
                                         (y (+ (second from) (* (/ i count) (- (second to) (second from))))))
                                     (list x y (place x y))))))
                 (closed (low high)
                   (append low (seam (first (last low)) (first (last high))) (reverse high) (seam (first high) (first low))))
                 (whole (from)
                   ;; the whole surface, cut open at FROM
                   (cond (sphere (multiple-value-bind (low high) (%face-limits face)
                                 (if (and low high) (closed (straight low from) (straight high from)) (return-from %curved-mesh :unknown))))
                         ((or cone lofted) nil)
                         (t (closed (straight from from) (straight (+ from +turn+) from)))))
                 (loop-of (samples) (mapcar (lambda (p) (%mesh-point (first p) (second p) (third p))) samples))
                 (fits (outer)
                   ;; the holes, each moved into OUTER, or NIL when one is not in it as a whole
                   (let ((outer (loop-of outer)) (places '()))
                     (dolist (hole holes (values t places))
                       (push (or (loop for turn in '(0 -1 1)
                                       thereis (loop for rise in (if (or cone sphere) '(0) '(0 -1 1))
                                                     thereis (let ((moved (mapcar (lambda (p) (list (+ (* turn +turn+) (first p)) (+ (* rise +turn+) (second p)) (third p)))
                                                                                  (moved hole 0))))
                                                               (and (every (lambda (point) (%in-mesh-loop-p point outer)) (loop-of moved)) moved))))
                                 (return nil))
                             places)))))
          (cond
            ((< 2 (length belts)) (return-from %curved-mesh :unknown))
            ((some (lambda (belt) (or (/= 1 (+ (abs (second belt)) (abs (third belt)))) (not (eq swapped (zerop (second belt)))))) belts)
             (return-from %curved-mesh :unknown))
            ((= 2 (length belts))
             (let* ((lows (remove-if-not (lambda (loop) (plusp (* way (+ (second loop) (third loop))))) belts))
                    (high (first (set-difference belts lows))))
               (unless (= 1 (length lows)) (return-from %curved-mesh :unknown))
               (let ((low (belt (first lows))) (high (belt high)))
                 ;; around a tube or a ring what is above may be a turn lower
                 (when (and (not cone) (not lofted) (not sphere) (<= (second (first high)) (second (first low))))
                   (setf high (mapcar (lambda (p) (list (first p) (+ +turn+ (second p)) (third p))) high)))
                 (setf seams (loop for start below (1- (length low))
                                   collect (let ((start start)) (lambda () (let ((low (turned-belt low start))) (closed low (nearest high (first (first low))))))))))))
            ((= 1 (length belts))
             (let* ((belt (belt (first belts))) (below (plusp (* way (+ (second (first belts)) (third (first belts))))))
                    (end (cond ((and sphere (not swapped)) (multiple-value-bind (low high) (%face-limits face) (if below high low)))
                               ((and cone (< 1d-12 (abs slope))) (/ -1 slope))
                               ((and lofted (eq :lofted (sface-kind face)))
                                ;; sides that go to a point
                                (cond ((and below (funcall '%tip-p face t)) 1.0d0) ((and (not below) (funcall '%tip-p face nil)) 0.0d0))))))
               (unless (and end (if below (< (second (first belt)) end) (< end (second (first belt))))) (return-from %curved-mesh :unknown))
               (setf seams (loop for start below (1- (length belt))
                                 collect (let ((start start))
                                           (lambda ()
                                             (let* ((belt (turned-belt belt start))
                                                    (ends (mapcar (lambda (p) (list (first p) end (place (first p) end))) belt)))
                                               (if below (closed belt ends) (closed ends belt)))))))))
            (t
             (let ((outside (find-if (lambda (hole) (plusp (* outward (area hole)))) holes)))
               (cond (outside (setf holes (remove outside holes) seams (list (lambda () (moved outside 0)))))
                     ((or cone lofted) (return-from %curved-mesh :unknown))
                     (t (setf seams (loop for i below (max 1 columns) collect (let ((from (/ (* i +turn+) columns))) (lambda () (whole from))))))))))
          (let ((places '()))
            (setf outer (loop for seam in seams
                              thereis (let ((outer (funcall seam)))
                                        (multiple-value-bind (fits moved) (fits outer) (when fits (setf places moved) outer)))))
            (unless outer (return-from %curved-mesh :unknown))
            (let* ((xs (mapcar #'first outer)) (ys (mapcar #'second outer)) (left (reduce #'min xs)) (right (reduce #'max xs))
                   (low (reduce #'min ys)) (high (reduce #'max ys)) (rows (if swapped around up))
                   (step (/ +turn+ columns))
                   ;; so that a step up is as long as one around, and nothing of a cone goes over several of its lines
                   (stretch (if cone (/ step (max 1d-9 (- high low))) (/ (float rows 1d0) columns))))
              (labels ((flat (p) (%mesh-point (first p) (* stretch (second p)) (third p)))
                       (left-loop (samples to) (let ((points (mapcar #'flat samples))) (if (minusp (* to (%mesh-area points))) (reverse points) points))))
                (let* ((outer (left-loop outer 1)) (holes (mapcar (lambda (hole) (left-loop hole -1)) places)) (inside '()))
                  (unless cone
                    (let ((across (max 1 (round (- right left) step))) (upwards (max 1 (ceiling (- (/ (* rows (- high low)) +turn+) 1d-6))))
                          (sides (loop for loop in (cons outer holes)
                                       append (loop for (a next) on loop collect (cons a (or next (first loop)))))))
                      (loop for x in (rest (butlast (%mesh-grid left right across)))
                            do (loop for y in (rest (butlast (%mesh-grid low high upwards)))
                                     do (let ((probe (make-mesh-point :x x :y (* stretch y))))
                                          (when (and (%in-mesh-loop-p probe outer) (notany (lambda (hole) (%in-mesh-loop-p probe hole)) holes)
                                                     (loop for (a . b) in sides never (< (%mesh-gap probe a b) (* 0.3d0 step))))
                                            (push (flat (list x y (place x y))) inside)))))))
                  (values (%mesh-of-loops outer holes inside) (if swapped (- outward) outward)))))))))))

(defun %mesh-gap (point a b)
  "The distance of POINT from the side A B in the plane."
  (let* ((x (- (mpoint-x b) (mpoint-x a))) (y (- (mpoint-y b) (mpoint-y a))) (size (+ (* x x) (* y y)))
         (u (- (mpoint-x point) (mpoint-x a))) (v (- (mpoint-y point) (mpoint-y a)))
         (part (if (zerop size) 0.0d0 (max 0.0d0 (min 1.0d0 (/ (+ (* u x) (* v y)) size))))))
    (sqrt (+ (expt (- u (* part x)) 2) (expt (- v (* part y)) 2)))))

(defun %solid-mesh (faces fineness)
  "The triangles of the solid of FACES, each a list of three points, to the left seen from outside; NIL when one of its faces can't be
cut. FINENESS is FACETRES: a side is no farther from its arc than a part of 2000 times that of the diagonal of the box, and no
longer than 15 degrees. (AutoCAD 2022: probes/sunset/solid-files-*.scr.)"
  (let* ((corners (mapcan #'%sface-box-points (copy-list faces)))
         (gap (/ (%vlen (loop for axis below 3 collect (- (loop for p in corners maximize (nth axis p)) (loop for p in corners minimize (nth axis p)))))
                 2000 (max 0.01d0 fineness)))
         (*mesh-places* (make-hash-table :test #'equal)) (*mesh-gap* gap) (all '())
         (*mesh-turn-count* (lambda (radius) (if (<= radius gap) 24 (max 24 (/ +half-turn+ (acos (- 1 (/ gap radius)))))))))
    (dolist (face faces (nreverse all))
      (multiple-value-bind (triangles way)
          (if (eq :plane (sface-kind face))
              (let* ((loops (%flat-mesh-loops face))
                     (loops (loop for loop in loops for sign = 1 then -1
                                  collect (if (minusp (* sign (%mesh-area loop))) (reverse loop) loop))))
                (values (if loops (%mesh-of-loops (first loops) (rest loops) '()) :unknown) 1))
              (%curved-mesh face))
        (when (eq triangles :unknown) (return nil))
        (loop for (a b c) in triangles
              ;; what has one place twice was at the top of a cone or at a pole
              unless (or (eql (mpoint-number a) (mpoint-number b)) (eql (mpoint-number b) (mpoint-number c)) (eql (mpoint-number c) (mpoint-number a)))
                do (push (if (plusp way) (list (mpoint-place a) (mpoint-place b) (mpoint-place c)) (list (mpoint-place a) (mpoint-place c) (mpoint-place b)))
                         all))))))
