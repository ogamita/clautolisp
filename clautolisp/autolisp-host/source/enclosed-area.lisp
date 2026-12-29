;;;; enclosed-area.lisp -- the area that a polyline encloses when it crosses itself or runs along itself: all that cannot be
;;;; reached from outside counts once, whichever way the polyline goes round it. The property Area of AutoCAD 2022 is that area, BricsCAD's is the
;;;; one with signs: probes/sunset/probe-curve-functions-2.lsp.

(in-package #:clautolisp.autolisp-host)

;;; The pieces, lines and arcs, are cut where they meet. Along the parts one walks round each face of the plane, the face on the
;;; left; round the outer one the walk goes the other way, and its area is the one asked for.

(defstruct (flat-piece (:conc-name fp-))
  ax ay bx by                           ; the ends
  cx cy r a0 sweep                      ; of an arc: SWEEP is signed; NIL for a line
  (cuts (list 0d0 1d0)))

(defun %flat-piece (segment origin)
  (destructuring-bind (ox oy &rest z) origin
    (declare (ignore z))
    (let ((a (getf segment :a)) (b (getf segment :b)) (c (getf segment :center)))
      (make-flat-piece :ax (- (first a) ox) :ay (- (second a) oy) :bx (- (first b) ox) :by (- (second b) oy)
                       :cx (and c (- (first c) ox)) :cy (and c (- (second c) oy))
                       :r (getf segment :radius) :a0 (getf segment :a0) :sweep (getf segment :theta)))))

(defun %fp-at (piece f)
  "(values X Y) of the point of PIECE at the fraction F."
  (if (fp-r piece)
      (let ((angle (+ (fp-a0 piece) (* f (fp-sweep piece)))))
        (values (+ (fp-cx piece) (* (fp-r piece) (cos angle))) (+ (fp-cy piece) (* (fp-r piece) (sin angle)))))
      (values (+ (fp-ax piece) (* f (- (fp-bx piece) (fp-ax piece)))) (+ (fp-ay piece) (* f (- (fp-by piece) (fp-ay piece)))))))

(defun %fp-fraction (piece x y tolerance)
  "The fraction of PIECE at which it goes through the point X Y, or NIL."
  (flet ((ends (f) (cond ((<= (abs (complex (- x (fp-ax piece)) (- y (fp-ay piece)))) tolerance) 0d0)
                         ((<= (abs (complex (- x (fp-bx piece)) (- y (fp-by piece)))) tolerance) 1d0)
                         ((< 0 f 1) f))))
    (if (fp-r piece)
        (let ((dx (- x (fp-cx piece))) (dy (- y (fp-cy piece))) (sweep (fp-sweep piece)))
          (and (<= (abs (- (abs (complex dx dy)) (fp-r piece))) tolerance)
               (ends (/ (mod (* (signum sweep) (- (atan dy dx) (fp-a0 piece))) +two-pi+) (abs sweep)))))
        (let* ((ux (- (fp-bx piece) (fp-ax piece))) (uy (- (fp-by piece) (fp-ay piece))) (length (abs (complex ux uy)))
               (dx (- x (fp-ax piece))) (dy (- y (fp-ay piece))))
          (and (plusp length)
               (<= (abs (/ (- (* ux dy) (* uy dx)) length)) tolerance)
               (ends (/ (+ (* ux dx) (* uy dy)) (* length length))))))))

(defun %fp-crossings (p q)
  "The points (X Y) where the line or circle of P meets that of Q; none when they are parallel or the same."
  (cond ((and (fp-r p) (fp-r q))
         (let* ((dx (- (fp-cx q) (fp-cx p))) (dy (- (fp-cy q) (fp-cy p))) (d (abs (complex dx dy))) (r (fp-r p)) (s (fp-r q)))
           (when (> d (* 1d-12 (+ r s)))
             (let* ((along (/ (+ (* d d) (- (* r r) (* s s))) (* 2 d))) (square (- (* r r) (* along along))))
               (when (> square (* -1d-9 r r))
                 (let ((across (sqrt (max 0d0 square))) (ux (/ dx d)) (uy (/ dy d)))
                   (loop for side in (list across (- across))
                         collect (list (+ (fp-cx p) (* along ux) (- (* side uy))) (+ (fp-cy p) (* along uy) (* side ux))))))))))
        ((fp-r p) (%fp-crossings q p))
        (t (let* ((ux (- (fp-bx p) (fp-ax p))) (uy (- (fp-by p) (fp-ay p))) (length (abs (complex ux uy))))
             (when (plusp length)
               (setf ux (/ ux length) uy (/ uy length))
               (if (fp-r q)
                   (let* ((dx (- (fp-cx q) (fp-ax p))) (dy (- (fp-cy q) (fp-ay p))) (along (+ (* dx ux) (* dy uy)))
                          (off (- (* ux dy) (* uy dx))) (r (fp-r q)) (square (- (* r r) (* off off))))
                     (when (> square (* -1d-9 r r))
                       (let ((half (sqrt (max 0d0 square))))
                         (loop for at in (list (- along half) (+ along half))
                               collect (list (+ (fp-ax p) (* at ux)) (+ (fp-ay p) (* at uy)))))))
                   (let* ((vx (- (fp-bx q) (fp-ax q))) (vy (- (fp-by q) (fp-ay q))) (cross (- (* ux vy) (* uy vx))))
                     (when (> (abs cross) (* 1d-12 (abs (complex vx vy))))
                       (let ((at (/ (- (* (- (fp-ax q) (fp-ax p)) vy) (* (- (fp-ay q) (fp-ay p)) vx)) cross)))
                         (list (list (+ (fp-ax p) (* at ux)) (+ (fp-ay p) (* at uy)))))))))))))

(defun %fp-box (piece)
  "(values XMIN YMIN XMAX YMAX) around PIECE, for an arc around its circle."
  (if (fp-r piece)
      (values (- (fp-cx piece) (fp-r piece)) (- (fp-cy piece) (fp-r piece)) (+ (fp-cx piece) (fp-r piece)) (+ (fp-cy piece) (fp-r piece)))
      (values (min (fp-ax piece) (fp-bx piece)) (min (fp-ay piece) (fp-by piece))
              (max (fp-ax piece) (fp-bx piece)) (max (fp-ay piece) (fp-by piece)))))

(defun %cut-pieces (pieces tolerance)
  "Cut PIECES, a closed run, where they meet. True when they meet elsewhere than each at its ends with the one before and after."
  (let* ((count (length pieces)) (meet nil)
         (boxes (sort (loop for piece in pieces for i from 0
                            collect (list* i piece (multiple-value-list (%fp-box piece))))
                      #'< :key #'third)))
    (flet ((neighbours-at-p (i j f g)
             ;; the piece J follows I, F and G being the fractions of the point on them
             (and (= j (mod (1+ i) count)) (= f 1) (= g 0))))
      (loop for ((i p nil ymin xmax ymax) . others) on boxes
            do (loop for (j q xmin2 ymin2 nil ymax2) in others
                     while (<= xmin2 (+ xmax tolerance))
                     when (and (<= ymin2 (+ ymax tolerance)) (<= ymin (+ ymax2 tolerance)))
                       do (loop for (x y) in (list* (list (fp-ax p) (fp-ay p)) (list (fp-bx p) (fp-by p))
                                                    (list (fp-ax q) (fp-ay q)) (list (fp-bx q) (fp-by q))
                                                    (%fp-crossings p q))
                                for f = (%fp-fraction p x y tolerance) for g = (and f (%fp-fraction q x y tolerance))
                                when g
                                  do (pushnew f (fp-cuts p)) (pushnew g (fp-cuts q))
                                     (unless (or (neighbours-at-p i j f g) (neighbours-at-p j i g f)) (setf meet t))))))
    meet))

;;; A part of a piece, as it goes one way: (FROM TO PIECE F G), FROM and TO being numbers of points.

(defun %part-area (part points)
  "The area between PART, the chord to its ends from the origin, with its sign."
  (destructuring-bind (from to piece f g) part
    (destructuring-bind (px . py) (aref points from)
      (destructuring-bind (qx . qy) (aref points to)
        (+ (* 0.5d0 (- (* px qy) (* qx py)))
           (if (fp-r piece)
               (let ((turn (* (- g f) (fp-sweep piece)))) (* 0.5d0 (fp-r piece) (fp-r piece) (- turn (sin turn))))
               0d0))))))

(defun %part-length (part)
  (destructuring-bind (from to piece f g) part
    (declare (ignore from to))
    (* (abs (- g f)) (if (fp-r piece)
                         (* (fp-r piece) (abs (fp-sweep piece)))
                         (abs (complex (- (fp-bx piece) (fp-ax piece)) (- (fp-by piece) (fp-ay piece))))))))

(defun %part-angle (part distance)
  "The direction in which PART leaves its first point, taken at DISTANCE along it: so arcs that touch are told apart."
  (destructuring-bind (from to piece f g) part
    (declare (ignore from to))
    (let ((along (+ f (* (- g f) (/ distance (%part-length part))))))
      (multiple-value-bind (px py) (%fp-at piece f)
        (multiple-value-bind (qx qy) (%fp-at piece along) (atan (- qy py) (- qx px)))))))

(defun %parts-of-pieces (pieces size)
  "(values PARTS POINTS): the parts of the cut PIECES, each once in both ways."
  (let ((points (make-array 16 :adjustable t :fill-pointer 0)) (cells (make-hash-table :test 'equal)) (parts '())
        (known (make-hash-table :test 'equal)) (grid (* 1d-8 size)))
    (flet ((number-of (x y)
             (let ((i (round x grid)) (j (round y grid)))
               (or (loop for di from -1 to 1 thereis (loop for dj from -1 to 1 thereis (gethash (cons (+ i di) (+ j dj)) cells)))
                   (setf (gethash (cons i j) cells) (vector-push-extend (cons x y) points))))))
      (dolist (piece pieces)
        (loop for (f g) on (sort (copy-list (fp-cuts piece)) #'<)
              while g
              do (let ((from (multiple-value-call #'number-of (%fp-at piece f))) (to (multiple-value-call #'number-of (%fp-at piece g)))
                       (middle (multiple-value-list (%fp-at piece (/ (+ f g) 2)))))
                   (unless (= from to)
                     ;; along another part: once
                     (let ((same (gethash (cons (min from to) (max from to)) known)))
                       (unless (find-if (lambda (other) (< (abs (complex (- (first other) (first middle)) (- (second other) (second middle)))) (* 4 grid)))
                                        same)
                         (push middle (gethash (cons (min from to) (max from to)) known))
                         (push (list from to piece f g) parts)
                         (push (list to from piece g f) parts))))))))
    (values parts points)))

(defun %outer-area (parts points)
  "The area of the walk round the outer face along PARTS."
  (let ((leaving (make-array (length points) :initial-element '())) (following (make-hash-table :test 'eq)) (backwards (make-hash-table :test 'eq))
        (distance (* 1d-3 (reduce #'min parts :key #'%part-length))) (walked (make-hash-table :test 'eq)) (area 0d0))
    (loop for (one other) on parts by #'cddr
          do (setf (gethash one backwards) other (gethash other backwards) one)
             (push one (aref leaving (first one))) (push other (aref leaving (first other))))
    ;; after a part that comes in: the next one that leaves, clockwise from the way back
    (loop for some across leaving
          for ordered = (mapcar #'cdr (sort (mapcar (lambda (part) (cons (%part-angle part distance) part)) some) #'< :key #'car))
          do (loop for (part next) on ordered
                   do (setf (gethash (gethash (or next (first ordered)) backwards) following) part)))
    (dolist (part parts area)
      (unless (gethash part walked)
        (setf area (min area (loop for step = part then (gethash step following)
                                   until (gethash step walked)
                                   do (setf (gethash step walked) t)
                                   sum (%part-area step points))))))))

(defun %enclosed-area (segments)
  "The area that SEGMENTS of a polyline, closed by a chord when they are not, enclose; NIL when they neither cross nor touch
each other, and the area with signs is the one."
  (let* ((origin (getf (first segments) :a)) (end (getf (car (last segments)) :b))
         (segments (if (< (%cg-dist origin end) 1d-12) segments (append segments (list (make-curve-segment end origin 0d0)))))
         (pieces (loop for segment in segments
                       unless (zerop (getf segment :len)) collect (%flat-piece segment origin)))
         (size (loop with size = 0d0
                     for piece in pieces
                     do (multiple-value-bind (xmin ymin xmax ymax) (%fp-box piece)
                          (setf size (max size (abs xmin) (abs ymin) (abs xmax) (abs ymax))))
                     finally (return size))))
    (when (and pieces (%cut-pieces pieces (* 1d-10 size)))
      (multiple-value-bind (parts points) (%parts-of-pieces pieces size)
        (if parts (abs (%outer-area parts points)) 0d0)))))
