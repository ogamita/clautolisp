;;;; solid-meetings.lisp -- where two surfaces meet in a curve that is no line, circle or ellipse: two cylinders that cross, a
;;;; ball beside the axis of a cylinder, a cone cut upright, a ring cut anywhere.
;;;; Measured on AutoCAD 2022, BricsCAD V25 and V27: probes/sunset/probe-solid-curved-meetings.lsp.
;;;;
;;;; The one surface is looked over in its own coordinates for places where the distance from the other changes its sign; from each
;;;; the curve is followed both ways, square to both normals, to the end of what both faces reach.

(in-package #:clautolisp.cador)

(defconstant +curve-gap+ 1d-8 "How far the middle between two nodes of a curve may be from its surfaces.")

(defun %on-both-surfaces (one other point)
  "(values POINT WAY SINE) of the place on the surfaces ONE and OTHER that is near to POINT, the unit vector along both there, and
the sine of the angle between them; NIL when there is none near."
  (let ((start point))
    (loop repeat 40
          do (let* ((n1 (%surface-normal one point)) (n2 (%surface-normal other point)) (across (%cross-product n1 n2)) (square (%dot-product across across))
                    ;; what counts outward from the axis or upwards, for either side of a surface
                    (d1 (%signed-distance one point)) (d2 (%signed-distance other point)) (c (%dot-product n1 n2)))
               (when (< square 1d-12) (return nil))
               (let* ((a (/ (- (* c d2) d1) square)) (b (/ (- (* c d1) d2) square)) (move (%v+ (%v* a n1) (%v* b n2))))
                 (setf point (%v+ point move))
                 (when (> (%vlen (%v- point start)) (* 4 *solid-size*)) (return nil))
                 (when (< (%vlen move) (* 1d-14 (+ 1 *solid-size*)))
                   (return (values point (%v* (/ (sqrt square)) across) (sqrt square)))))))))

(defun %signed-distance (face point)
  "%SURFACE-DISTANCE along the normal of FACE to its outside."
  (* (%face-outward face) (%surface-distance face point)))

(defun %reach-in-common (one other)
  "The box ((LOW HIGH) ...) of what the faces ONE and OTHER both reach, with some room."
  (let ((room (* 2d-2 *solid-size*)))
    (loop for (a b) in (%face-box one) for (c d) in (%face-box other) collect (list (- (max a c) room) (+ (min b d) room)))))

(defun %in-reach-p (box point) (loop for (low high) in box for x in point always (<= low x high)))

;;; --- where they only touch ----------------------------------------------------------------------------------------

(defun %touching-place (one other point)
  "Where the surfaces ONE and OTHER have the same tangent plane and no gap, near to POINT; (values PLACE WAYS), WAYS the unit vectors of
the two curves that cross there, or NIL where they only touch. NIL when there is no such place near."
  (let ((start point) (h (* 1d-5 *solid-size*)))
    (setf point (%on-surface one point))
    (loop repeat 30
          do (let* ((axes (%plane-axes (%surface-normal one point))) (x (first axes)) (y (second axes)))
               (flet ((slope (a b)
                        (let* ((at (%on-surface one (%v+ point (%v+ (%v* a x) (%v* b y))))) (up (%surface-normal one at)) (normal (%surface-normal other at))
                               ;; the gap grows this way along the surface ONE
                               (sign (if (minusp (%dot-product up normal)) -1 1)) (rest (%v- (%v* sign normal) up)))
                          (list (%dot-product x rest) (%dot-product y rest)))))
                 (let* ((here (slope 0 0)) (by-x (%v* (/ 1/2 h) (mapcar #'- (append (slope h 0) '(0)) (append (slope (- h) 0) '(0)))))
                        (by-y (%v* (/ 1/2 h) (mapcar #'- (append (slope 0 h) '(0)) (append (slope 0 (- h)) '(0)))))
                        (a (first by-x)) (b (/ (+ (second by-x) (first by-y)) 2)) (c (second by-y)) (under (- (* a c) (* b b))))
                   (when (< (abs under) (/ 1d-8 *solid-size* *solid-size*)) (return nil))
                   (let ((dx (/ (- (* b (second here)) (* c (first here))) under)) (dy (/ (- (* b (first here)) (* a (second here))) under)))
                     (when (< (+ (abs dx) (abs dy)) (* 1d-12 *solid-size*))
                       (return (when (< (abs (%surface-distance other point)) (* 1d-9 (+ 1 *solid-size*)))
                                 (values point
                                         (when (minusp under)
                                           ;; a xx + 2 b xy + c yy = 0
                                           (let ((q (- (+ b (if (minusp b) (- (sqrt (- under))) (sqrt (- under)))))))
                                             (mapcar (lambda (way) (%vunit (%v+ (%v* (first way) x) (%v* (second way) y)))) (list (list q a) (list c q)))))))))
                     (setf point (%on-surface one (%v+ point (%v+ (%v* dx x) (%v* dy y)))))
                     (when (< (* 1/4 *solid-size*) (%vlen (%v- point start))) (return nil)))))))))

(defun %end-of-surface-ahead (one other point way reach)
  "(values PLACE ALONG): where the surfaces ONE and OTHER meet at the end of an open profile or at the tip of a cone of either, ahead of POINT on WAY and not
farther than REACH, and the unit vector along both there; NIL when there is no such place."
  (loop for (face second) in (list (list one other) (list other one))
        when (and (member (sface-kind face) '(:swept :ruled :lofted)) (not (%ring-profile-p face)))
          do (dolist (u (list 0.0d0 +half-turn+))
               (let ((v (nth-value 1 (%face-place face point))))
                 (loop repeat 40
                       do (multiple-value-bind (at along-u along-v) (%face-point face u v)
                            (declare (ignore along-u))
                            (let* ((normal (%surface-normal second at)) (slope (%dot-product normal along-v)))
                              (when (< (abs slope) (* 1d-6 (%vlen along-v))) (return))
                              (let ((move (/ (%signed-distance second at) slope)) (out (%v- at point)))
                                (when (< (abs (* move (%vlen along-v))) (* 1d-14 (+ 1 *solid-size*)))
                                  (when (and (<= (%vlen out) reach) (plusp (%dot-product out way)))
                                    (let ((along (%cross-product normal (%surface-normal face at))))
                                      (when (< 1d-3 (%vlen along))
                                        (return-from %end-of-surface-ahead
                                                     (values at (%v* (if (minusp (%dot-product along way)) -1 1)
                                                                     (%vunit along)))))))
                                  (return))
                                (decf v move)))))))
        when (and (eq :cone (sface-kind face)) (< 1d-12 (abs (%cone-slope face))))
          do (let* ((tip (values (%face-point face 0.0d0 (/ -1 (%cone-slope face))))) (out (%v- tip point)))
               (when (and (<= (%vlen out) reach) (plusp (%dot-product out way))
                          (< (abs (%surface-distance second tip)) (* 1d-9 (+ 1 *solid-size*))))
                 ;; the line of the cone that is along the other surface there
                 (let ((u (values (%face-place face point))) (normal (%surface-normal second tip)))
                   (loop repeat 40
                         do (multiple-value-bind (at along-u) (%face-point face u 0.0d0)
                              (let ((slope (%dot-product normal along-u)) (line (%v- tip at)))
                                (when (< (abs slope) (* 1d-6 (%vlen along-u))) (return))
                                (let ((move (/ (- (%dot-product normal line)) slope)))
                                  (when (< (abs move) 1d-14)
                                    (return-from %end-of-surface-ahead
                                                 (values tip (%v* (if (minusp (%dot-product line way)) -1 1) (%vunit line)))))
                                  (decf u move))))))))))

(defun %followed-meeting (one other start box touching)
  "The curve where ONE and OTHER meet, from START on both ways as far as BOX goes. TOUCHING: ((PLACE WAY WAY) ...), where they touch and two
such curves cross."
  (progn
    (labels ((touching-near (point reach) (find-if (lambda (known) (< (%vlen (%v- (first known) point)) reach)) touching))
             (touching-ahead (point way reach but)
               (let ((ahead (remove-if-not (lambda (known)
                                             (let ((out (%v- (first known) point)))
                                               (and (not (eq known but)) (< (%vlen out) reach)
                                                    (< (* 0.7d0 (%vlen out)) (%dot-product way out)))))
                                           touching)))
                 (when ahead (reduce (lambda (a b)
                                       (if (< (%vlen (%v- (first b) point)) (%vlen (%v- (first a) point))) b a)) ahead))))
             (place (point)
               (multiple-value-bind (point way sine) (%on-both-surfaces one other point)
                 (unless (and point (or (< 1d-3 sine) (and (< 1d-6 sine) (touching-near point (* 5d-2 *solid-size*)))))
                   (error 'unknown-meeting))
                 (values point way sine)))
             (size (p v q w) (* (%vlen (%v- q p)) (+ 1 (/ (expt (atan (%vlen (%cross-product v w)) (%dot-product v w)) 2) 24))))
             (fits-p (p v q w)
               (and (< (atan (%vlen (%cross-product v w)) (%dot-product v w)) 0.4d0)
                    (loop with curve = (%scurve-of-nodes (list (list 0.0d0 p v) (list (size p v q w) q w)))
                          for part in '(0.5d0 0.21d0)
                          for at = (%scurve-values curve (* part (%scurve-total curve)))
                          always (and (< (abs (%surface-distance one at)) +curve-gap+)
                                      (< (abs (%surface-distance other at)) +curve-gap+)
                                      ;; where the surfaces are nearly along each other the gaps say little
                                      (or (null touching)
                                          (multiple-value-bind (there way sine) (%on-both-surfaces one other at)
                                            (declare (ignore way))
                                            (or (null there) (< sine 1d-4) (< (%vlen (%v- there at)) (* 5 +curve-gap+)))))))))
             (follow (from way)
               ;; (values NODES CLOSED), the last node first
               (let ((nodes (list (list 0.0d0 from way))) (point from) (step (* 1d-2 *solid-size*)) (gone 0.0d0) (passed nil))
                 (labels ((go-to (next along)
                            (incf gone (size point way next along))
                            (push (list gone next along) nodes)
                            (setf point next way along)
                            (unless (%in-reach-p box point) (return-from follow (values nodes nil))))
                          (step-on ()
                            (multiple-value-bind (next along)
                              (handler-case (place (%v+ point (%v* step way))) (unknown-meeting () nil))
                              (let ((along (and next (if (minusp (%dot-product along way)) (%v* -1 along) along))))
                                (cond ((and next (< (%vlen (%v- next point)) (* 1.5d0 step))
                                            (< (* 0.5d0 step) (%vlen (%v- next point))) (fits-p point way next along))
                                       (setf step (min (* 1.4d0 step) (* 0.25d0 *solid-size*)))
                                       (go-to next along))
                                      ((progn
                                            ;; one of the surfaces ends there
                                            (multiple-value-bind (end along)
                                              (%end-of-surface-ahead one other point way (* 1.5d0 step))
                                              (when (and end (fits-p point way end along))
                                                (go-to end along)
                                                (return-from follow (values nodes nil))))))
                                      (t (setf step (* 0.6d0 step))
                                         (when (< step (* 1d-7 *solid-size*)) (error 'unknown-meeting))))))))
                   (loop repeat 20000
                         do (let* ((back (%v- from point)) (ahead (%dot-product back way)))
                              ;; the beginning is within reach
                              (when (and (< (* 3 step) gone) (< 0 ahead (* 1.01d0 step)) (< (%vlen back) (* 1.01d0 step))
                                         (fits-p point way from (third (first (last nodes)))))
                                (push (list (+ gone (size point way from (third (first (last nodes))))) from
                                            (third (first (last nodes)))) nodes)
                                (return-from follow (values nodes t)))
                              ;; no crumb is left before it
                              (when (and (< (* 3 step) gone) (< (* 1.01d0 step) ahead (* 2 step)) (< (%vlen back) (* 2 step)))
                                (setf step (/ ahead 2)))
                              (let ((touch (touching-ahead point way (* 2 step) passed)))
                                (cond
                                  (touch
                                   ;; through it: the curve goes on straight
                                   (let* ((along (reduce (lambda (a b)
                                                           (if (< (abs (%dot-product a way)) (abs (%dot-product b way))) b a))
                                                         (rest touch)))
                                          (along (if (minusp (%dot-product along way)) (%v* -1 along) along))
                                          (left (%vlen (%v- (first touch) point))))
                                     (cond ((< (* 1.01d0 step) left) (setf step (/ left 2)) (step-on))
                                           ((fits-p point way (first touch) along) (setf passed touch) (go-to (first touch) along))
                                           (t (setf step (/ left 2)) (step-on)))
                                     (when (< step (* 1d-7 *solid-size*)) (error 'unknown-meeting))))
                                  (t (step-on)
                                     (when (and passed (< (* 5d-2 *solid-size*) (%vlen (%v- point (first passed)))))
                                       (setf passed nil)))))))
                   (error 'unknown-meeting)))))
      (multiple-value-bind (from way) (place start)
        (multiple-value-bind (ahead closed) (follow from way)
          (if closed
              (%scurve-of-nodes (reverse ahead) :closed t :carrier (list :meeting))
              (let ((behind (follow from (%v* -1 way))))
                ;; the way back turned round, its first node being that of the way ahead
                (%scurve-of-nodes (append (loop for (at point way) in (butlast behind) collect (list (- at) point (%v* -1 way)))
                                          (reverse ahead)) :carrier (list :meeting)))))))))

(defun %most-bent (face low high)
  "How fast the normal of the surface of FACE turns at most, between the heights LOW and HIGH of a cone."
  (ecase (sface-kind face)
    (:plane 0.0d0)
    ((:ruled :lofted)
     ;; by how much it turns along both curves, and along the lines between them
     (flet ((normal (u v) (multiple-value-bind (point along-u along-v) (%face-point face u v) (values (%vunit (%cross-product along-u along-v)) point))))
       (let* ((count (* 4 (%scurve-count (sface-profile face)))) (high (if (%ring-profile-p face) +turn+ +half-turn+)) (most 1d-9))
         (flet ((note (u v x y)
                  (multiple-value-bind (one from) (normal u v)
                    (multiple-value-bind (other to) (normal x y)
                      (let ((step (%vlen (%v- to from)))) (when (< 1d-9 step) (setf most (max most (* 1.2d0 (/ (%vlen (%cross-product one other)) step))))))))))
           (dotimes (i count) (let ((u (* high (/ i count))) (x (* high (/ (1+ i) count)))) (note u 0.0d0 x 0.0d0) (note u 1.0d0 x 1.0d0) (note u 0.0d0 u 0.5d0) (note u 0.5d0 u 1.0d0)
                              (when (eq :lofted (sface-kind face))
                                (loop with steps = (* 4 (1- (length (sface-over face)))) for j below steps
                                      do (note u (/ j 1.0d0 steps) u (/ (1+ j) 1.0d0 steps)) (note u (/ (+ j 1/2) 1.0d0 steps) x (/ (+ j 1/2) 1.0d0 steps)))))))
         most)))
    ((:swept :turned)
     ;; by how much the profile turns from place to place, and the circles nearest to the axis
     (let* ((curve (sface-profile face)) (total (%scurve-total curve)) (count (* 8 (%scurve-count curve))))
       (max (loop with last = nil for i to count
                  for (point way) = (multiple-value-list (%scurve-values curve (* i (/ total count))))
                  for step = (if last (%vlen (%v- point (first last))) 0)
                  when (< 1d-9 step) maximize (/ (%vlen (%cross-product (%vunit way) (%vunit (second last)))) step)
                  do (setf last (list point way)))
            (if (eq :swept (sface-kind face))
                0
                (loop for point across (scurve-points curve)
                      for far = (%dot-product (sface-major face) (%v- point (sface-centre face)))
                      when (< 1d-3 far) maximize (/ far)))
            1d-9)))
    (:cone (let* ((slope (%cone-slope face)) (radius (* (%vlen (sface-major face)) (expt (min (sface-ratio face) (/ (sface-ratio face))) 2)))
                  (least (cond ((< (abs slope) 1d-12) 1) ((< -1d90 low) (min (+ 1 (* low slope)) (+ 1 (* high slope)))) (t 0))))
             (/ (max 1d-9 (* radius least)))))
    (:round (max (/ (abs (sface-radius face))) (if (plusp (sface-ring face)) (/ (max 1d-9 (- (sface-ring face) (abs (sface-radius face))))) 0)))))

(defun %looked-over (one other box)
  "Points near to all curves where the surface of ONE, not a plane or a ball, and that of OTHER meet inside BOX; and as a second value the
places ((PLACE WAY WAY) ...) where they touch and two such curves cross."
  (let* ((cone (member (sface-kind one) '(:cone :swept :ruled :lofted))) (found '()) (ruled (eq :ruled (sface-kind one)))
         (lofted (when (eq :lofted (sface-kind one)) (multiple-value-list (funcall '%lofted-speeds one))))
         (fastest (if (sface-profile one)
                      (loop for i to 64 maximize (let ((place (* i 1/64 (if (%ring-profile-p one) +turn+ +half-turn+))))
                                                   (max (%vlen (nth-value 1 (%profile-values one place))) (if ruled (%vlen (nth-value 3 (%ruled-values one place))) 0))))))
         ;; how long the lines of a ruled one are
         (lines (if ruled (loop for i to 64 maximize (%vlen (nth-value 2 (%face-point one (* i 1/64 (if (%ring-profile-p one) +turn+ +half-turn+)) 0.0d0)))) 1))
         (around (if (and (member (sface-kind one) '(:swept :ruled :lofted)) (not (%ring-profile-p one))) +half-turn+ +turn+)) (touching '())
         (heights (when cone (loop for loop in (sface-loops one) append (loop for edge in loop append (mapcar (lambda (point) (nth-value 1 (%face-place one point))) (%redge-box-points edge))))))
         (room (/ (* 2d-2 *solid-size*) (if lofted (second lofted) lines))) (slope (if (eq :cone (sface-kind one)) (%cone-slope one) 0.0d0)) (open (and (eq :turned (sface-kind one)) (not (%ring-profile-p one))))
         (low (cond (cone (- (reduce #'min heights) room)) (open 0.0d0) (t (/ +turn+ -2))))
         (high (cond (cone (+ (reduce #'max heights) room)) (open +half-turn+) (t (/ +turn+ 2))))
         (tip (when (< 1d-12 (abs slope)) (/ -1 slope)))
         (low (if (and tip (plusp slope)) (max low tip) low)) (high (if (and tip (minusp slope)) (min high tip) high))
         (along-u (cond
                    (lofted (first lofted))
                    ((member (sface-kind one) '(:swept :ruled :lofted)) (* 1.1d0 fastest))
                    ((eq :turned (sface-kind one)) (loop for point across (scurve-points (sface-profile one)) maximize (%dot-product (sface-major one) (%v- point (sface-centre one)))))
                    (cone (* (%vlen (sface-major one)) (max 1 (sface-ratio one)) (loop for v in (list low high) maximize (abs (+ 1 (* v slope))))))
                    (t (+ (sface-ring one) (abs (sface-radius one))))))
         (along-v (cond
                    (lofted (second lofted))
                    ((member (sface-kind one) '(:swept :ruled :lofted)) lines)
                    ((eq :turned (sface-kind one)) fastest)
                    (cone (+ 1 (abs (* slope (%vlen (sface-major one)) (max 1 (sface-ratio one))))))
                    (t (abs (sface-radius one)))))
         (bent (+ (%most-bent one low high) (%most-bent other -1d99 1d99))) (fine (/ +turn+ 48)) (budget 200000))
    (labels ((point (u v) (values (%face-point one u v)))
             (gap (u v) (%surface-distance other (point u v)))
             (between (u0 v0 u1 v1 first)
               ;; where the distance changes its sign on the way
               (let ((low 0.0d0) (high 1.0d0))
                 (flet ((at (part) (values (+ u0 (* part (- u1 u0))) (+ v0 (* part (- v1 v0))))))
                   (loop repeat 40 for middle = (/ (+ low high) 2)
                         do (if (plusp (* first (multiple-value-call #'gap (at middle)))) (setf low middle) (setf high middle)))
                   (multiple-value-call #'point (at low)))))
             (look (u0 u1 v0 v1 g00 g10 g11 g01)
               ;; G..: the gaps at the four corners
               (let* ((u (/ (+ u0 u1) 2)) (v (/ (+ v0 v1) 2)) (reach (+ (* (- u1 u0) along-u) (* (- v1 v0) along-v))))
                 (when (minusp (decf budget)) (error 'unknown-meeting))
                 (when (and (<= (max (abs g00) (abs g11)) reach) (<= (max (abs g01) (abs g10)) reach))
                   (let* ((middle (point u v)) (reach (/ reach 2)) (near-p (loop for (a b) in box for x in middle always (<= (- a reach) x (+ b reach))))
                          (wide (> (- u1 u0) fine)) (tall (or (> (* (- v1 v0) along-v) (* along-u fine)) (and (not cone) (> (- v1 v0) (* 2 fine))))))
                     (cond ((not near-p) nil)
                           (wide (let ((low (gap u v0)) (high (gap u v1))) (look u0 u v0 v1 g00 low high g01) (look u u1 v0 v1 low g10 g11 high)))
                           (tall (let ((left (gap u0 v)) (right (gap u1 v))) (look u0 u1 v0 v g00 g10 right left) (look u0 u1 v v1 left right g11 g01)))
                           (t (let* ((here (gap u v)) (sine (%vlen (%cross-product (%surface-normal one middle) (%surface-normal other middle))))
                                     ;; the gap grows as fast as the surfaces lean to each other
                                     (steep (min 1 (+ sine (* bent reach)))))
                                (when (<= (abs here) (* 1.01d0 steep reach))
                                  (let ((corners (list (list u0 v0) (list u1 v0) (list u1 v1) (list u0 v1))) (gaps (list g00 g10 g11 g01)) (any nil))
                                    (loop for ((a b) (c d)) on (append corners (list (first corners))) for (g h) on (append gaps (list (first gaps)))
                                          while h
                                          do (when (minusp (* g h)) (setf any t) (push (between a b c d g) found)))
                                    (when (< sine 0.4d0)
                                      (multiple-value-bind (place ways) (%touching-place one other middle)
                                        (when (and place ways (< (%vlen (%v- place middle)) (* 2 reach)) (notany (lambda (known) (< (%vlen (%v- (first known) place)) (* 1d-6 *solid-size*))) touching))
                                          (push (cons place ways) touching)))
                                      ;; a small ring inside, or two arcs that come near to each other: only where both surfaces go the same way
                                      (unless any
                                        (if (< reach (* 2d-4 *solid-size*))
                                            ;; curves that cross there are found beside it
                                            (when (and (< (abs here) (* 1d-7 *solid-size*)) (null (nth-value 1 (%touching-place one other middle)))) (error 'unknown-meeting))
                                            (let ((south (gap u v0)) (east (gap u1 v)) (north (gap u v1)) (west (gap u0 v)))
                                              (look u0 u v0 v g00 south here west) (look u u1 v0 v south g10 east here)
                                              (look u u1 v v1 here east g11 north) (look u0 u v v1 west here north g01)))))))))))))))
      (let* ((columns 16) (rows (max 1 (min 200 (ceiling (- high low) (max 1d-9 (/ (* along-u (/ +turn+ 16)) along-v))))))
             (gaps (make-array (list (1+ columns) (1+ rows)))))
        (flet ((u (i) (/ (* i around) columns)) (v (j) (+ low (/ (* j (- high low)) rows))))
          (dotimes (i (1+ columns)) (dotimes (j (1+ rows)) (setf (aref gaps i j) (gap (u i) (v j)))))
          (dotimes (i columns)
            (dotimes (j rows)
              (look (u i) (u (1+ i)) (v j) (v (1+ j)) (aref gaps i j) (aref gaps (1+ i) j) (aref gaps (1+ i) (1+ j)) (aref gaps i (1+ j)))))))
      (values found touching))))

(defun %traced-meetings (one other)
  "The curves where the surfaces of the faces ONE and OTHER meet, as far as both reach; UNKNOWN-MEETING when they touch, or when nobody
asks for such curves."
  (flet ((rank (face)
           ;; the one that is looked over in its coordinates: they are quick to have on a cone, while the distance from a profile is not
           (cond ((eq :plane (sface-kind face)) 5) ((eq :cone (sface-kind face)) 0) ((sface-profile face) 2)
                 ((plusp (sface-ring face)) 1) (t 4))))
    (when (< (rank other) (rank one)) (rotatef one other))
    (unless (and *follow-meetings*
                 (or (= 1 (rank one)) (eq :turned (sface-kind one))
                     (and (member (sface-kind one) '(:cone :swept :ruled :lofted))
                          (some (lambda (loop) (not (%point-loop-p loop))) (sface-loops one)))))
      (error 'unknown-meeting))
    (let ((box (%reach-in-common one other)) (curves '()))
      (when (loop for (low high) in box always (< low high))
        (multiple-value-bind (starts touching) (%looked-over one other box)
          (dolist (start starts)
            (when (and (%in-reach-p box start)
                       ;; beyond the end of a profile the distance changes its sign without being 0
                       (< (abs (%surface-distance other start)) (* 1d-6 *solid-size*))
                       ;; one beside a place where they touch says little: the curves are met farther on too
                       (or (< 2d-2 (%vlen (%cross-product (%surface-normal one start) (%surface-normal other start))))
                           (notany (lambda (known) (< (%vlen (%v- (first known) start)) (* 1d-1 *solid-size*))) touching))
                       (notany (lambda (curve) (< (nth-value 1 (%nearest-part curve start)) (* 1d-5 *solid-size*))) curves))
              (setf curves (append (%cut-at (%curve-redge (%followed-meeting one other start box touching))
                                            (mapcar #'first touching)) curves))))))
      curves)))

(defun %cut-at (edge points)
  "The parts of EDGE, a curve, between those nodes of it that are POINTS."
  (let* ((curve (redge-curve edge)) (total (%scurve-total curve))
         (parts (loop for i from 0 to (%scurve-count curve) for place across (scurve-places curve)
                      when (and (< i (length (scurve-points curve))) (member (svref (scurve-points curve) i) points :test #'equal)) collect (/ place total))))
    (cond ((null parts) (list edge))
          (t (let* ((parts (remove-duplicates (append '(0) parts '(1)) :test #'=)) (pieces (loop for (from to) on parts while to collect (%redge-part edge from to))))
               pieces)))))

(defun %exact-curve (curve one other)
  "CURVE, which comes from a file and is near to where the faces ONE and OTHER meet, as near to it as a followed one is; the same CURVE when
it is so, or cannot be made so."
  (let ((nodes (%scurve-nodes curve)) (made '()))
    (labels ((near-p (point) (and (< (abs (%surface-distance one point)) +curve-gap+) (< (abs (%surface-distance other point)) +curve-gap+)))
             (fits-p (a b) (loop with piece = (%scurve-of-nodes (list a b)) for part in '(0.5d0 0.21d0) always (near-p (%scurve-values piece (* part (%scurve-total piece))))))
             (node (at point way end-p)
               (multiple-value-bind (there along) (%on-both-surfaces one other point)
                 (unless (and there (< (%vlen (%v- there point)) (* 1d-3 *solid-size*))) (return-from %exact-curve curve))
                 (list at (if end-p point there) (%v* (* (signum (%dot-product along way)) (%vlen way)) along))))
             (between (a b depth)
               ;; the nodes from A to B, without A
               (if (or (fits-p a b) (> depth 12))
                   (list b)
                   (let ((total (- (first b) (first a))) (piece (%scurve-of-nodes (list a b))))
                     (multiple-value-bind (point way) (%scurve-values piece (/ total 2))
                       (let ((middle (node (+ (first a) (/ total 2)) point way nil))) (append (between a middle (1+ depth)) (between middle b (1+ depth)))))))))
      (if (loop for (a b) on nodes while b always (fits-p a b))
          curve
          (let ((nodes (loop for ((at point way) . more) on nodes for first = t then nil collect (node at point way (and (not (scurve-closed curve)) (or first (null more)))))))
            (setf made (cons (first nodes) (loop for (a b) on nodes while b append (between a b 0))))
            (%scurve-of-nodes made :closed (scurve-closed curve) :carrier (scurve-carrier curve)))))))

(defun %with-exact-curves (faces)
  "FACES with the curves of a file as near to their surfaces as those that are followed here."
  (let ((known '()))
    (flet ((edges (face) (loop for loop in (sface-loops face) append (remove-if-not #'redge-curve loop))))
      (if (notany #'edges faces)
          faces
          (loop for face in faces
                collect (let ((copy (copy-solid-face face)))
                          (setf (sface-loops copy)
                                (loop for loop in (sface-loops face)
                                      collect (loop for edge in loop
                                                    collect (if (null (redge-curve edge))
                                                                edge
                                                                (let* ((middle (%redge-at edge 1/2))
                                                                       (same (find-if (lambda (entry) (< (%vlen (%v- (first entry) middle)) (* 10 +region-gap+))) known))
                                                                       (other (find-if (lambda (other) (and (not (eq other face))
                                                                                                            (some (lambda (edge) (< (%vlen (%v- (%redge-at edge 1/2) middle)) (* 10 +region-gap+))) (edges other))))
                                                                                       faces)))
                                                                  (cond ((null other) edge)
                                                                        ;; the second face goes the other way on the same one
                                                                        (same (if (eq (second same) edge) (third same) (%reversed-redge (third same))))
                                                                        (t (let* ((curve (%exact-curve (redge-curve edge) face other)) (new (if (eq curve (redge-curve edge)) edge (%curve-redge curve))))
                                                                             (push (list middle edge new) known) new))))))))
                          copy))))))

(defun %corners-on (edge &optional edges)
  "Those of *CORNERS* that EDGE goes through; or of the ends of EDGES when there are none."
  (flet ((on-it (points) (remove-if-not (lambda (point) (< (nth-value 1 (%nearest-part edge point)) +region-gap+)) points)))
    (if *corners*
        (multiple-value-bind (known known-p) (gethash edge (cdr *corners*))
          (if known-p known (setf (gethash edge (cdr *corners*)) (on-it (car *corners*)))))
        (on-it (loop for edge in edges unless (%whole-redge-p edge) collect (redge-from edge) and collect (redge-to edge))))))

(defun %corners-of (edges)
  "A value for *CORNERS*: the ends of EDGES."
  (let ((points '()))
    (dolist (edge edges)
      (unless (%whole-redge-p edge)
        (dolist (end (list (redge-from edge) (redge-to edge)))
          (unless (find-if (lambda (point) (< (%vlen (%v- point end)) +region-gap+)) points) (push end points)))))
    (cons points (make-hash-table :test #'eq))))

(defun %bows-cross (bow edge)
  "The points where the edge BOW, a curve of this file, crosses EDGE; none where they lie on each other."
  (let* ((ends (intersection (%corners-on bow (list bow edge)) (%corners-on edge (list bow edge)) :test #'eq))
         (curve (redge-curve bow)) (spans (%scurve-count curve)) (total (%scurve-total curve)) (points '())
         ;; a curve of few nodes is looked at between them too
         (split (if (< spans 16) (ceiling 16 spans) 1)) (count (* split spans))
         (parts (append (loop for i below spans
                              for from = (svref (scurve-places curve) i) for to = (svref (scurve-places curve) (1+ i))
                              append (loop for j below split collect (/ (+ from (* (/ j split) (- to from))) total)))
                        (list (/ (svref (scurve-places curve) spans) total))))
         (seen (if (= 1 split) (scurve-points curve) (map 'vector (lambda (part) (values (%redge-at bow part))) parts)))
         (gaps (coerce (loop for point across seen collect (nth-value 1 (%nearest-part edge point))) 'vector))
         (parts (coerce parts 'vector)))
    (flet ((gap (i) (cond ((<= 0 i count) (aref gaps i)) ((scurve-closed curve) (aref gaps (mod i count))) (t 1d99))))
      (loop for i to count
            do (let ((own (gap i)))
                 (when (and (<= own (gap (1- i))) (<= own (gap (1+ i)))
                            (< own (loop for j in (list (1- i) (1+ i)) when (<= 0 j count) maximize (%vlen (%v- (svref seen j)
                                                                                                                (svref seen i)))))
                            (not (and (< own (* 10 +region-gap+))
                                      (or (< (gap (1- i)) (* 10 +region-gap+)) (< (gap (1+ i)) (* 10 +region-gap+))))))
                   (let ((s (aref parts i)) (t1 (%nearest-part edge (svref seen i))))
                     ;; the least distance of the two, by their directions
                     (loop repeat 60
                           do (let* ((p (%redge-at bow s)) (q (%redge-at edge t1)) (v (%redge-way bow s)) (w (%redge-way edge t1))
                                     (out (%v- q p))
                                     (a (%dot-product v v)) (b (%dot-product v w)) (c (%dot-product w w)) (d (%dot-product v out))
                                     (e (%dot-product w out))
                                     (under (- (* a c) (* b b))))
                                (when (< under (* 1d-16 a c)) (return))
                                (let ((ds (/ (- (* c d) (* b e)) under)) (dt (/ (- (* b d) (* a e)) under)))
                                  (setf s (max 0 (min 1 (+ s ds))) t1 (max 0 (min 1 (+ t1 dt))))
                                  (when (< (+ (abs ds) (abs dt)) 1d-15) (return)))))
                     (let ((p (%redge-at bow s)))
                       ;; near an end on both the two may go along each other for a while
                       (when (and (< (%vlen (%v- p (%redge-at edge t1))) +region-gap+)
                                  (notany (lambda (end) (< (%vlen (%v- end p)) (* 1d-2 *solid-size*))) ends))
                         (push p points)))))))
      (append ends points))))

(defun %place-of-touch (edge other point)
  "Where EDGE touches OTHER near POINT: how near they are says little about it, where they go the same way says it well. POINT when
they do not touch, or go along each other."
  (let* ((at (%nearest-part edge point)) (reach (min 0.1d0 (/ (* 1d-3 *solid-size*) (max 1d-300 (%redge-length edge))))) (whole (%whole-redge-p edge))
         (low (- at reach)) (high (+ at reach)) (across nil))
    (flet ((place (part) (%redge-at edge (if whole (mod part 1) part)))
           (away (part)
             ;; the way of EDGE less what of it is along OTHER
             (let* ((part (if whole (mod part 1) part)) (a (%vunit (%redge-way edge part))) (b (%vunit (%redge-way other (%nearest-part other (%redge-at edge part))))))
               (%v- a (%v* (%dot-product a b) b)))))
      (unless whole (setf low (max low 0.0d0) high (min high 1.0d0)))
      (when (some (lambda (part) (< (nth-value 1 (%nearest-part other (place part))) (* 3d-7 (max 1 *solid-size*)))) (list low high))
        (return-from %place-of-touch point))
      (setf across (%v- (away high) (away low)))
      (flet ((side (part) (%dot-product across (away part))))
        (if (and (< low high) (< 1d-9 (%vlen across)) (<= (side low) 0 (side high)))
            (progn
              (loop repeat 40 do (let ((middle (/ (+ low high) 2))) (if (minusp (side middle)) (setf low middle) (setf high middle))))
              (let ((touch (place low)))
                (if (< (nth-value 1 (%nearest-part other touch)) (* 1d-7 (max 1 *solid-size*))) touch point)))
            point)))))

(defun %where-crossed (edge others)
  "The points where EDGE meets OTHERS. A curve that only touches another edge says little about where: when both are crossed at a clear
angle close by, that is the place, the same one for all that go through it."
  (flet ((touching-p (other point)
           (let ((a (%vunit (%redge-way edge (%nearest-part edge point)))) (b (%vunit (%redge-way other (%nearest-part other point)))))
             (< (%vlen (%cross-product a b)) 1d-2))))
    (if (and (null (redge-curve edge)) (notany #'redge-curve others))
        (loop for other in others append (%redges-cross edge other))
        (let ((clear '()) (vague '()))
          (dolist (other others)
            (dolist (point (%redges-cross edge other))
              (if (and (or (redge-curve edge) (redge-curve other)) (touching-p other point)) (push (cons (%place-of-touch edge other point) other) vague) (push point clear))))
          (append (loop for (point . other) in vague
                        unless (some (lambda (known) (and (< 0 (%vlen (%v- known point)) (* 1d-3 *solid-size*)) (%place-on-redge other known))) clear)
                          collect point)
                  clear)))))
