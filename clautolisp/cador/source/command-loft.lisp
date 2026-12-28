;;;; command-loft.lisp -- LOFT through outlines whose sides stay flat, through circles on one axis, from one outline to another, and smoothly
;;;; through several.
;;;; Measured on 2026-12-27 on AutoCAD 2022, BricsCAD V25.2 and V27.1: probes/sunset/probe-loft.lsp.

(in-package #:clautolisp.cador)

;;; A section is (:circle CENTRE RADIUS NORMAL) or (:corners POINT...).

(defun %loft-section (face)
  "The section that the region FACE is, or NIL for one with other sides or with a hole."
  (let ((edges (first (rface-loops face))))
    (cond ((rest (rface-loops face)) nil)
          ((every #'%straight-p edges) (cons :corners (mapcar #'redge-from edges)))
          ((and (null (rest edges)) (redge-centre (first edges)) (%whole-redge-p (first edges)) (< (abs (- 1 (redge-ratio (first edges)))) 1d-9))
           (list :circle (redge-centre (first edges)) (%vlen (redge-major (first edges))) (rface-normal face))))))

(defun %loft-middle (section)
  (if (eq :circle (first section))
      (second section)
      (%v* (/ 1.0d0 (length (rest section))) (reduce #'%v+ (rest section)))))

(defun %corners-in-step (corners before)
  "CORNERS turned round and begun elsewhere so that they are the least turned from BEFORE, those of the section before."
  (let* ((middle (%loft-middle (cons :corners corners))) (move (%v- middle (%loft-middle (cons :corners before)))) (best nil) (least nil))
    (dolist (candidate (list corners (reverse corners)) best)
      (loop repeat (length corners)
            do (let ((way (loop for a in candidate for b in before
                                for d = (%v- (%v- a b) move) sum (%dot-product d d))))
                 (when (or (null least) (< way (- least 1d-9))) (setf least way best candidate)))
               (setf candidate (append (rest candidate) (list (first candidate))))))))

(defun %flat-corners-p (points)
  (destructuring-bind (a b c &rest more) points
    (let ((normal (%cross-product (%v- b a) (%v- c a))))
      (and (> (%vlen normal) 1d-9)
           (let ((unit (%vunit normal)))
             (every (lambda (point) (< (abs (%dot-product unit (%v- point a))) 1d-7)) more))))))

(defun %sections-in-step (sections)
  "SECTIONS with their corners in the same order, to the left seen from the last one; NIL and why when they are not all alike."
  (let* ((kind (first (first sections))) (way (%v- (%loft-middle (second sections)) (%loft-middle (first sections)))))
    (cond ((or (notevery (lambda (section) (and section (eq kind (first section)))) sections)
               (and (eq kind :corners) (notevery (lambda (section) (= (length section) (length (first sections)))) sections)))
           (values nil :ruled))
          ((eq kind :circle) sections)
          (t (let* ((first (rest (first sections)))
                    (normal (loop with sum = '(0.0d0 0.0d0 0.0d0) for (a b) on (append first (list (first first)))
                                  while b do (setf sum (%v+ sum (%cross-product (%v- a (first first)) (%v- b (first first)))))
                                  finally (return sum)))
                    (before (if (minusp (%dot-product normal way)) (reverse first) first)))
               (cons (cons :corners before)
                     (loop for (nil . corners) in (rest sections)
                           do (setf before (%corners-in-step corners before))
                           collect (cons :corners before))))))))

(defun %section-numbers (section)
  "What changes from section to section: points."
  (if (eq :circle (first section)) (list (second section) (list (third section) 0.0d0 0.0d0)) (rest section)))

(defun %straight-loft-p (sections)
  "Whether the sections between lie on the straight way from the first one to the last one."
  (let* ((from (%section-numbers (first sections))) (to (%section-numbers (first (last sections))))
         (way (%v- (%loft-middle (first (last sections))) (%loft-middle (first sections)))) (square (%dot-product way way)))
    (and (plusp square)
         (loop for section in (butlast (rest sections))
               always (let ((part (/ (%dot-product way (%v- (%loft-middle section) (%loft-middle (first sections)))) square)))
                        (loop for a in from for b in to for p in (%section-numbers section)
                              always (< (%vlen (%v- p (%v+ a (%v* part (%v- b a))))) 1d-7)))))))

(defun %upright-loft-p (sections)
  "Whether the outline goes straight up, the same all the way: then its sides are square to the sections."
  (let ((first (first sections)) (way (%v- (%loft-middle (first (last sections))) (%loft-middle (first sections)))))
    (and (every (lambda (section)
                  (let ((move (%v- (%loft-middle section) (%loft-middle first))))
                    (if (eq :circle (first section))
                        (< (abs (- (third section) (third first))) 1d-7)
                        (loop for a in (rest first) for b in (rest section) always (< (%vlen (%v- (%v- b a) move)) 1d-7)))))
                sections)
         (if (eq :circle (first first))
             (< (%vlen (%cross-product way (fourth first))) 1d-7)
             (every (lambda (corner) (< (abs (%dot-product way (%v- corner (second first)))) 1d-7)) (rest first))))))

(defun %loft-step (one other)
  "(values SIDES BOTTOM TOP) between two sections, or NIL when a side is neither flat nor a part of a cone."
  (if (eq :circle (first one))
      (destructuring-bind ((from radius normal) (to end other-normal)) (list (rest one) (rest other))
        (let* ((way (%v- to from)) (height (%vlen way)))
          (when (and (> height 1d-9) (< (%vlen (%cross-product way normal)) (* 1d-7 height)) (< (%vlen (%cross-product normal other-normal)) 1d-7))
            (let ((axis (%vunit way)))
              (destructuring-bind (side bottom top) (%cone-faces from (%v* radius (%plane-u axis)) 1.0d0 axis height (/ end radius))
                (values (list side) bottom top))))))
      (let ((low (rest one)) (high (rest other)))
        (when (loop for (a b) on (append low (list (first low))) for (c d) on (append high (list (first high)))
                    while b always (%flat-corners-p (list a b d c)))
          (destructuring-bind (bottom top &rest sides) (%between-polygons low high) (values sides bottom top))))))

(defun %lofted-faces (sections normals)
  "The faces of the solid through SECTIONS, with the LOFTNORMALS that is NORMALS; or NIL and why there is none."
  (multiple-value-bind (sections why) (%sections-in-step sections)
    (cond ((null sections) (values nil why))
          ((and (< 1 normals) (not (%upright-loft-p sections))) (values nil :normals))
          ((and (rest (rest sections)) (/= 0 normals) (not (%straight-loft-p sections))) (values nil :smooth))
          (t (let ((all '()) (bottom nil) (top nil))
               ;; what is smooth and straight is one piece
               (loop for (one other) on (if (/= 0 normals) (list (first sections) (first (last sections))) sections)
                     while other
                     do (multiple-value-bind (sides low high) (%loft-step one other)
                          (unless sides (return-from %lofted-faces (values nil :ruled)))
                          (unless bottom (setf bottom low))
                          (setf top high all (append all sides))))
               (append (list top bottom) all))))))

(defun %same-outline-moved (faces)
  "How far the last one of the regions FACES is from the first one when every one is the same outline with a spline in it, and those between are
on the way; or NIL."
  (flet ((edges (face) (reduce #'append (rface-loops face)))
         (middle (face) (let ((points (loop for loop in (rface-loops face) append (loop for edge in loop append (list (redge-from edge) (%redge-at edge 1/2)))))) (%v* (/ (length points)) (reduce #'%v+ points)))))
    (let* ((first (first faces)) (way (%v- (middle (first (last faces))) (middle first))))
      (and (some #'redge-curve (edges first)) (< 1d-9 (%vlen way))
           (loop for (one face) on faces while face
                 always (let ((move (%v- (middle face) (middle one))))
                          (and (= (length (edges face)) (length (edges first))) (plusp (%dot-product move way)) (< (%vlen (%cross-product move (%vunit way))) 1d-7)
                               (loop for edge in (edges one)
                                     always (loop for part in '(0 0.2d0 0.5d0 0.7d0)
                                                  always (let ((point (%v+ move (%redge-at edge part))))
                                                           (some (lambda (other) (< (nth-value 1 (%nearest-part other point)) 1d-6)) (edges face))))))))
           way))))

;;; Two outlines with as many edges: each edge goes over to its other along lines. Measured in probes/sunset/probe-spline-ruled.lsp and -2.

(defun %middle-of-curve (curve &optional (steps 10))
  "The middle of points at even parameters on CURVE, both of its ends among them: from there the products look where a closed one begins."
  (let ((total (%scurve-total curve)))
    (%v* (/ (1+ steps)) (reduce #'%v+ (loop for i to steps collect (values (%scurve-values curve (if (and (= i steps) (scurve-closed curve)) 0.0d0 (* total i (/ steps))))))))))

(defun %curve-begun-towards (curve middle way normal)
  "The smooth closed CURVE begun where it is in the direction WAY from MIDDLE, seen along NORMAL."
  (let* ((total (%scurve-total curve)) (u (%vunit way)) (v (%cross-product normal u)))
    (labels ((on (at) (%v- (values (%scurve-values curve (mod at total))) middle))
             (off (at) (%dot-product v (on at)))
             (ahead-p (at) (plusp (%dot-product u (on at)))))
      (let ((step (/ total 400)))
        (loop for i below 400
              do (let ((low (* i step)) (high (* (1+ i) step)))
                   (when (and (ahead-p low) (ahead-p high) (<= (off low) 0) (< 0 (off high)))
                     (loop repeat 60 do (let ((at (/ (+ low high) 2))) (if (<= (off at) 0) (setf low at) (setf high at))))
                     (return (if (or (< low (* 1d-9 total)) (< (- total (* 1d-9 total)) low))
                                 curve
                                 (let ((part (%scurve-part curve low (+ low total)))) (setf (scurve-closed part) t) part)))))
              finally (return curve))))))

(defun %curve-by-length (curve)
  "CURVE with other parameters, from 0 to 1, as AutoCAD pairs the places of two curves when one has a corner: at each eighth an eighth more of its
length is behind, and between these the parameter goes along a cubic whose slope at each eighth is the smaller one of those of the chords beside."
  (let* ((*nearness-of-nodes* 1d-6) (edge (%curve-redge curve)) (length (%redge-length edge)) (total (%scurve-total curve))
         (places (append (list 0.0d0)
                         (loop with low = 0.0d0 for i from 1 below 8
                               collect (let ((from low) (high 1.0d0) (goal (* length i 1/8)))
                                         (loop repeat 44 do (let ((at (/ (+ from high) 2))) (if (< (%redge-length (%redge-part edge 0.0d0 at)) goal) (setf from at) (setf high at))))
                                         (setf low from)))
                         (list 1.0d0)))
         (chords (loop for (a b) on places while b collect (* 8 (- b a))))
         (round (and (scurve-closed curve) (%smooth-end-p curve))) (ends (min (first chords) (first (last chords))))
         (slopes (append (list (if round ends (first chords))) (loop for (a b) on chords while b collect (min a b)) (list (if round ends (first (last chords)))))))
    (flet ((node (at)
             ;; the point and the derivative by the new parameter
             (let* ((i (min 7 (floor (* 8 at)))) (h 1/8) (x (* 8 (- at (* i h)))) (p (nth i places)) (q (nth (1+ i) places)) (m (* h (nth i slopes))) (n (* h (nth (1+ i) slopes)))
                    (place (+ p (* x m) (* x x (- (* 3 (- q p)) (* 2 m) n)) (* x x x (+ m n (* 2 (- p q))))))
                    (rate (* 8 (+ m (* 2 x (- (* 3 (- q p)) (* 2 m) n)) (* 3 x x (+ m n (* 2 (- p q))))))))
               (multiple-value-bind (point way) (%scurve-values curve (min total (* total place))) (values point (%v* (* total rate) way))))))
      (%scurve-of-nodes (%nodes-along #'node (loop for i to 64 collect (/ i 64.0d0))) :closed (scurve-closed curve)))))

(defun %curve-of-edge (edge)
  "The curve that EDGE is, for a :RULED side; the parameter of an arc is its angle."
  (or (redge-curve edge)
      (%scurve-of-nodes (%nodes-along (lambda (at) (values (%redge-at edge at) (%redge-way edge at))) (if (redge-centre edge) (loop for i to 8 collect (/ i 8.0d0)) (list 0.0d0 1.0d0)))
                        :closed (%whole-redge-p edge))))

(defun %edges-in-step (edges before way)
  "The EDGES of an outline begun elsewhere so that its corners are the least turned from those of the edges BEFORE."
  (declare (ignore way))
  (let* ((corners (%corners-in-step (mapcar #'redge-from edges) (mapcar #'redge-from before))) (at (position (first corners) edges :key #'redge-from :test #'equal)))
    ;; both go to the left, so they are not turned over
    (append (nthcdr at edges) (subseq edges 0 at))))

(defun %same-arc-p (one other)
  "Whether the arcs ONE and OTHER are on one cone, or cylinder, from the same angle on."
  (and (redge-centre one) (redge-centre other)
       (every (lambda (edge) (< (abs (- 1 (redge-ratio edge))) 1d-9)) (list one other))
       (< (%vlen (%cross-product (redge-axis one) (%v- (redge-centre other) (redge-centre one)))) 1d-7)
       (< (abs (- (redge-sweep one) (redge-sweep other))) 1d-9)
       (loop for at in '(0 1/3 1)
             always (< (%vlen (%v- (%vunit (%v- (%redge-at one at) (redge-centre one))) (%vunit (%v- (%redge-at other at) (redge-centre other))))) 1d-7))))

(defun %sides-between (low high up)
  "The faces from each of the edges LOW to that of HIGH, which are in step, along lines. UP is about the way from LOW to HIGH; the front of the faces is
where the way along LOW crossed with it points."
  (loop for edge in low for top in high
        collect (let ((straight (and (%straight-p edge) (%straight-p top))))
                  (%swept-side
                   edge top (%line-redge (redge-from edge) (redge-from top)) (%line-redge (redge-to edge) (redge-to top))
                   (cond ((and straight (%flat-corners-p (list (redge-from edge) (redge-to edge) (redge-to top) (redge-from top))))
                          (make-solid-face :kind :plane :centre (redge-from edge) :major (%redge-direction edge 0)
                                           :axis (%vunit (%cross-product (%redge-direction edge 0) (%v- (redge-from top) (redge-from edge))))))
                         ((%same-arc-p edge top)
                          (let* ((outward (if (plusp (%dot-product up (redge-axis edge))) 1 -1)) (radius (%vlen (redge-major edge))) (axis (%v- (redge-centre top) (redge-centre edge)))
                                 (height (%vlen axis)) (grown (- (%vlen (redge-major top)) radius)) (slant (sqrt (+ (* grown grown) (* height height)))))
                            (make-solid-face :kind :cone :centre (redge-centre edge) :axis (%vunit axis) :major (redge-major edge) :ratio 1.0d0
                                             :sine (/ (* outward grown) slant) :cosine (/ (* outward height) slant))))
                         (t (%ruled-face (%curve-of-edge edge) (%curve-of-edge top) 1)))))))

;;; Measured (probe-lofted-surfaces, probe-loft): a circle is cut where the ways from the middle of the other outline to its corners go.
(defun %circle-cut-for (circle corners up)
  "The arcs of CIRCLE, which goes to the left about UP, that belong to the lines of an outline with the CORNERS; NIL when these do not go once round."
  (let* ((middle (%loft-middle (cons :corners corners))) (x (%vunit (redge-major circle))) (y (%cross-product up x))
         (angles (loop for corner in corners collect (let ((way (%v- corner middle))) (atan (%dot-product y way) (%dot-product x way)))))
         (sweeps (loop for (one other) on (append angles (list (first angles))) while other collect (mod (- other one) +turn+))))
    (when (and (every (lambda (sweep) (< 1d-6 sweep (/ +turn+ 2))) sweeps) (< (abs (- +turn+ (reduce #'+ sweeps))) 1d-6))
      (loop for angle in angles for sweep in sweeps
            collect (%conic-redge (redge-centre circle) (redge-major circle) 1.0d0 up angle sweep)))))

(defun %cut-like (edges others)
  "The single edge of EDGES in as many parts as OTHERS has edges, as long in proportion; NIL when there are several."
  (let ((edge (first edges)))
    (unless (rest edges)
      (let* ((lengths (mapcar #'%redge-length others)) (whole (reduce #'+ lengths)) (at 0.0d0) (own (%redge-length edge))
             (even (or (%straight-p edge) (and (redge-centre edge) (< (abs (- 1 (redge-ratio edge))) 1d-9)))))
        (flet ((part (goal)
                 ;; where so much of the length is behind
                 (if even
                     goal
                     (let ((low 0.0d0) (high 1.0d0))
                       (loop repeat 44 do (let ((at (/ (+ low high) 2))) (if (< (%redge-length (%redge-part edge 0.0d0 at)) (* goal own)) (setf low at) (setf high at))))
                       low))))
          (let ((behind 0.0d0))
            (loop for (length . more) on lengths
                  collect (let ((next (if more (part (incf behind (/ length whole))) 1.0d0))) (prog1 (%redge-part edge at next) (setf at next))))))))))

;;; Measured on AutoCAD 2022 (probe-smooth-lofts.lsp and the files of its console): when one outline has fewer corners than the other, its corners go to
;;; those of the other that are the nearest ones, both seen from the middles of their corners; the sides opposite to those that are left over are cut,
;;; in proportion to the lengths there. When there are several such ways, the cuts are the nearest ones too.

(defun %corners-matched (few many closed)
  "For each corner of the edges FEW, in order, the number of that of the edges MANY that it goes to."
  (flet ((corners (edges) (append (mapcar #'redge-from edges) (unless closed (list (redge-to (first (last edges))))))))
    (let* ((few-points (coerce (corners few) 'vector)) (many-points (coerce (corners many) 'vector)) (n (length few-points)) (m (length many-points))
           (move (%v- (%loft-middle (cons :corners (coerce many-points 'list))) (%loft-middle (cons :corners (coerce few-points 'list)))))
           (lengths (map 'vector #'%redge-length many)) (best nil) (least nil))
      (labels ((far (a b) (let ((d (%v- (%v- b a) move))) (%dot-product d d)))
               (less-p (one other) (or (null other) (< (car one) (- (car other) 1d-9)) (and (< (car one) (+ (car other) 1d-9)) (< (cdr one) (- (cdr other) 1d-9)))))
               (gap (i from to start)
                 ;; how far the cuts of side I are from the corners between FROM and TO
                 (let* ((a (svref few-points i)) (b (svref few-points (mod (1+ i) n))) (whole (loop for k from from below to sum (svref lengths (mod (+ start k) m)))) (at 0.0d0))
                   (loop for k from from below (1- to)
                         sum (progn (incf at (svref lengths (mod (+ start k) m))) (far (%v+ a (%v* (/ at whole) (%v- b a))) (svref many-points (mod (+ start k 1) m)))))))
               (search-from (start)
                 (let ((known (make-hash-table :test #'equal)) (last (if closed m (1- m))))
                   (labels ((on (i at)
                              ;; ((CORNERS . CUTS) PLACE...) from corner I on, which is at AT
                              (let ((key (+ (* i (1+ m)) at)))
                                (or (gethash key known)
                                    (setf (gethash key known)
                                          (if (= i (1- n))
                                              (list (cons 0 (if closed (gap i at last start) 0)) at)
                                              (let ((best nil))
                                                (loop for next from (if (and (not closed) (= i (- n 2))) last (1+ at)) to (if closed (- last (- n 1 i)) (- last (- n 2 i)))
                                                      do (destructuring-bind ((corners . cuts) . places) (on (1+ i) next)
                                                           (let ((cost (cons (+ corners (far (svref few-points (1+ i)) (svref many-points (mod (+ start next) m)))) (+ cuts (gap i at next start)))))
                                                             (when (less-p cost (first best)) (setf best (list* cost at places))))))
                                                best)))))))
                     (on 0 0)))))
        (loop for start below (if closed m 1)
              do (destructuring-bind ((corners . cuts) . places) (search-from start)
                   (let ((cost (cons (+ corners (far (svref few-points 0) (svref many-points start))) cuts)))
                     (when (less-p cost least) (setf least cost best (mapcar (lambda (place) (mod (+ start place) m)) places))))))
        best))))

(defun %cut-like-outline (few many closed)
  "The edges FEW cut so that there is one for each of MANY, in the same order."
  (let* ((places (%corners-matched few many closed)) (count (length many)) (pieces '()))
    (loop for edge in few for i from 0 for from = (nth i places)
          for to = (if (< (1+ i) (length places)) (nth (1+ i) places) (first places))
          do (let ((numbers (loop with at = from collect at do (setf at (if closed (mod (1+ at) count) (1+ at))) until (= at to))))
               (loop for piece in (%cut-like (list edge) (mapcar (lambda (k) (nth k many)) numbers)) for k in numbers do (push (cons k piece) pieces))))
    (mapcar #'cdr (sort pieces #'< :key #'car))))

(defun %goes-on-smoothly-p (edges closed)
  "Whether one of EDGES goes on into the next one without a corner."
  (loop for (one next) on (if closed (append edges (list (first edges))) edges) while next
          thereis (< (%vlen (%v- (%vunit (%redge-way one 1)) (%vunit (%redge-way next 0)))) 1d-6)))

(defun %chains-in-step (chains closed)
  "The CHAINS of edges with as many edges each, one opposite to the other; or NIL. Those that are CLOSED all go to the left about the way."
  (let* ((most (reduce #'max (mapcar #'length chains))) (finest (position most chains :key #'length)))
    (unless (and (some (lambda (chain) (/= most (length chain))) chains)
                 ;; the products take what goes on smoothly for one side there
                 (some (lambda (chain) (and (rest chain) (%goes-on-smoothly-p chain closed))) chains))
      (flet ((like (chain beside) (cond ((< (length chain) (length beside)) (%cut-like-outline chain beside closed)) (closed (%edges-in-step chain beside nil)) (t chain))))
        (let ((before (loop with beside = (nth finest chains) for chain in (reverse (subseq chains 0 finest)) collect (setf beside (like chain beside))))
              (after (loop with beside = (nth finest chains) for chain in (nthcdr (1+ finest) chains) collect (setf beside (like chain beside)))))
          (append (reverse before) (list (nth finest chains)) after))))))

;;; Measured in the files of AutoCAD 2022 (probe-smooth-lofts-2.lsp): an outline without corners, such as a rectangle whose corners are rounded, is one
;;; curve that goes on by its length.

(defun %rounded-p (chain)
  "Whether the outline CHAIN is made of several lines and arcs of circles without a corner."
  (and (rest chain) (every (lambda (edge) (and (null (redge-curve edge)) (or (null (redge-centre edge)) (< (abs (- 1 (redge-ratio edge))) 1d-9)))) chain)
       (loop for (one next) on (append chain (list (first chain))) while next always (< (%vlen (%v- (%vunit (%redge-way one 1)) (%vunit (%redge-way next 0)))) 1d-6))))

(defun %one-by-length (edges places speeds)
  "The closed curve that goes along EDGES, being at the PLACES at their ends, and as fast there as SPEEDS say, both one more than EDGES."
  (flet ((node (at)
           (loop for edge in edges for (from to) on places for (one other) on speeds
                 when (or (<= at to) (null (cddr (member from places))))
                   do (let* ((length (%redge-length edge)) (h (- to from)) (x (/ (- at from) h)) (m (* h one)) (n (* h other)) (a (- (* 3 length) (* 2 m) n)) (b (+ m n (* -2 length)))
                             (gone (+ (* x m) (* x x a) (* x x x b))) (rate (/ (+ m (* 2 x a) (* 3 x x b)) h length)))
                        (return (values (%redge-at edge (/ gone length)) (%v* rate (%redge-way edge (/ gone length)))))))))
    (let ((*nearness-of-nodes* 1d-6)) (%scurve-of-nodes (%nodes-along #'node places) :closed t))))

(defun %rounded-in-step (chains)
  "Whole curves instead of the CHAINS, rounded outlines with as many edges that belong together: each edge takes as much of the parameter as it is long
in proportion at the mean, and where two meet the point goes as fast as on the slower one."
  (let* ((lengths (loop for chain in chains collect (mapcar #'%redge-length chain))) (at 0.0d0)
         (widths (apply #'mapcar (lambda (&rest parts) (/ (reduce #'+ parts) (length parts))) (loop for own in lengths collect (let ((whole (reduce #'+ own))) (mapcar (lambda (length) (/ length whole)) own)))))
         (places (append (list 0.0d0) (loop for (width . more) on widths collect (if more (incf at width) 1.0d0)))))
    (loop for chain in chains for own in lengths
          collect (let* ((rates (mapcar #'/ own widths)) (last (first (last rates))))
                    (list (%curve-redge (%one-by-length chain places (append (list (min last (first rates))) (loop for (a b) on rates while b collect (min a b)) (list (min last (first rates)))))))))))

(defun %after-an-arc (chains)
  "CHAINS, rounded outlines whose edges belong together, begun after the first arc: AutoCAD begins such curves there."
  (let ((at (mod (1+ (or (position-if #'redge-centre (first chains)) -1)) (length (first chains)))))
    (loop for chain in chains collect (append (nthcdr at chain) (subseq chain 0 at)))))

(defun %rounded-as-one (chain)
  "The rounded outline CHAIN as one curve."
  (let ((at 0.0d0))
    (list (%curve-redge (%one-by-length chain (append (list 0.0d0) (loop for edge in chain collect (incf at (%redge-length edge)))) (make-list (1+ (length chain)) :initial-element 1.0d0))))))

(defun %rounded-cut-for (chain corners up)
  "The parts of the rounded outline CHAIN, which goes to the left about UP, that belong to the lines of an outline with the CORNERS; NIL when these do not
go once round."
  (let* ((curve (redge-curve (first (%rounded-as-one chain)))) (middle (%middle-of-outline chain)) (other (%loft-middle (cons :corners corners)))
         (curve (%curve-begun-towards curve middle (%v- (first corners) other) up)) (edge (%curve-redge curve))
         (starts (loop for corner in (rest corners) collect (%place-on-redge edge (svref (scurve-points (%curve-begun-towards curve middle (%v- corner other) up)) 0)))))
    (when (and (notany #'null starts) (apply #'< 0 (append starts (list 1))))
      (loop for (from to) on (append (list 0.0d0) starts (list 1.0d0)) while to collect (%redge-part edge from to)))))

(defun %middle-of-outline (edges)
  "The middle of the length of EDGES: from there AutoCAD measures how far it is to the next outline."
  (let ((whole 0.0d0) (sum (list 0.0d0 0.0d0 0.0d0)))
    (dolist (edge edges (%v* (/ whole) sum))
      (%map-redge-places (lambda (point way weight) (let ((size (* weight (%vlen way)))) (incf whole size) (setf sum (%v+ sum (%v* size point))))) edge))))

(defun %circles-cut (chains ups)
  "CHAINS of edges with each whole circle and rounded outline among them cut opposite to the corners of the first one that is made of lines; without
such a one a rounded outline is one curve, unless all have as many edges."
  (let ((lines (find-if (lambda (chain) (and (rest chain) (every #'%straight-p chain))) chains)) (same (every (lambda (chain) (= (length chain) (length (first chains)))) chains)))
    (loop for chain in chains for up in ups for edge = (first chain)
          collect (or (and lines (%whole-redge-p edge) (redge-centre edge) (< (abs (- 1 (redge-ratio edge))) 1d-9) (%circle-cut-for edge (mapcar #'redge-from lines) up))
                      (and (not same) (%rounded-p chain) (if lines (%rounded-cut-for chain (mapcar #'redge-from lines) up) (%rounded-as-one chain))) chain))))

(defun %faces-between-outlines (faces)
  "The faces of the solid between the two regions FACES, whose sides are made of lines; NIL when they have holes, or no sides that
belong together."
  (destructuring-bind (one other) faces
    (when (and (null (rest (rface-loops one))) (null (rest (rface-loops other))))
      (let* ((low (first (rface-loops one))) (high (first (rface-loops other)))
             (way (flet ((middle (loop) (%v* (/ 1 (length loop) 4) (reduce #'%v+ (loop for edge in loop append (loop for i below 4 collect (%redge-at edge (/ i 4))))))))
                    (%v- (middle high) (middle low))))
             (low-up (rface-normal one)) (high-up (rface-normal other)) (closed nil))
        (when (or (< (abs (%dot-product way low-up)) 1d-9) (< (abs (%dot-product way high-up)) 1d-9))
          (return-from %faces-between-outlines nil))
        (when (minusp (%dot-product way low-up)) (setf low-up (%v* -1 low-up) low (%reversed-loop low)))
        (when (minusp (%dot-product way high-up)) (setf high-up (%v* -1 high-up) high (%reversed-loop high)))
        (destructuring-bind (one other) (%circles-cut (list low high) (list low-up high-up)) (setf low one high other))
        (setf closed (%whole-redge-p (first low)))
        (unless (eq (and closed t) (and (%whole-redge-p (first high)) t)) (return-from %faces-between-outlines nil))
        (cond
          ((and closed (%same-arc-p (first low) (first high))))
          (closed
           (let* ((a (%curve-of-edge (first low))) (b (%curve-of-edge (first high))) (a-smooth (%smooth-end-p a)) (b-smooth (%smooth-end-p b)))
             ;; measured: a circle has its centre when it comes first, else it goes in 16 steps, and a spline in 10
             (let ((a-middle (or (redge-centre (first low)) (%middle-of-curve a))) (b-middle (%middle-of-curve b (if (redge-centre (first high)) 16 10))))
               (cond (a-smooth (setf a (%curve-begun-towards a a-middle (%v- (svref (scurve-points b) 0) (or (redge-centre (first high)) b-middle)) low-up)))
                     (b-smooth (setf b (%curve-begun-towards b b-middle (%v- (svref (scurve-points a) 0) a-middle) high-up)))))
             ;; measured: but for a circle that comes first, which goes by its angle on both
             (unless (or (eq (and a-smooth t) (and b-smooth t)) (redge-centre (first low)))
               (clautolisp.autolisp-runtime:report-vendor-divergence
                "solid" "COMMAND" "LOFT between a closed curve with a corner and one without" "lines between places with as much of the length behind them" "lines between places with the same parameter")
               (unless (%command-bricscad-p) (setf a (%curve-by-length a) b (%curve-by-length b))))
             (setf low (list (%curve-redge a)) high (list (%curve-redge b)))))
          (t (destructuring-bind (&optional one other) (%chains-in-step (list low high) t)
               (unless one (return-from %faces-between-outlines nil))
               (setf low one high other))))
        (append
         (list (%plane-face (redge-from (first high)) high-up (list high)) (%plane-face (redge-from (first low)) (%v* -1 low-up) (list (%reversed-loop low))))
         (%sides-between low high low-up))))))

;;; --- smooth through three sections or more, and upright at them -------------------------------------------------------------

(defun %smooth-places (chains)
  "Where the sections with the edges CHAINS are on the way from the first one, 0, to the last one, 1: as far from each other as they are at the
mean of 14 places on each edge."
  (let* ((far (loop for (one other) on chains while other
                    collect (loop for a in one for b in other sum (loop for i below 14 sum (%vlen (%v- (%redge-at b (/ i 13)) (%redge-at a (/ i 13))))))))
         (whole (reduce #'+ far)) (at 0.0d0))
    (when (every (lambda (gap) (< 1d-9 gap)) far)
      (append (list 0.0d0) (loop for (gap . more) on far collect (if more (incf at (/ gap whole)) 1.0d0))))))

(defun %rails-sides (faces chains closed &key first last)
  "The :LOFTED FACES between the edges of the first and the last one of CHAINS, or, when FIRST or LAST, a point there, with their loops."
  (let* ((starts (mapcar (lambda (face) (%straightened (%lofted-line face 0.0d0 0.0d0 1.0d0))) faces))
         (ends (append (rest starts) (list (if closed (first starts) (%straightened (%lofted-line (first (last faces)) +half-turn+ 0.0d0 1.0d0)))))))
    (loop for face in faces for low in (first chains) for top in (first (last chains)) for one in starts for two in ends
          collect (%swept-side (unless first low) (unless last top) one two face))))

(defun %smooth-sides (chains &key ways closed (measured chains))
  "The :LOFTED sides through the CHAINS of edges, in step with each other, which go to the left about the way when they are CLOSED. WAYS has for
each section the direction and the speed there, or NIL for that of the parabola. How far the sections are from each other is as MEASURED, other chains
for them, say. NIL when two sections touch everywhere."
  (let ((places (or (%smooth-places measured) (return-from %smooth-sides nil))))
    (let* ((faces (apply #'mapcar
                         (lambda (&rest edges)
                           (let ((curves (%all-in-step (mapcar #'%curve-of-edge edges))))
                             (%lofted-face places curves (loop for smooth in (%parabola-ways places curves) for curve in curves for (way . more) = ways then more collect (if way (%same-way-everywhere curve way) smooth)) 1)))
                         chains)))
      (%rails-sides faces chains closed))))

;;; Measured: with LOFTNORMALS 2, 3, 4 and 5 the sides are square to the first section, the last one, both, or all. BricsCAD V25 goes there as fast as the
;;; whole way through the middles is long, and as without at the others. AutoCAD 2022 goes twice as fast as it is far to the next middle, or from
;;; the last but one to the last; what it does at sections that are not named, but for the straight way between two, is not known.

(defun %report-lofted (given autocad bricscad) (clautolisp.autolisp-runtime:report-vendor-divergence "solid" "COMMAND" given autocad bricscad))

(defun %loft-ways (middles ups normals)
  "For each section, with the MIDDLES and normals UPS, the direction and speed of the sides that LOFTNORMALS says, or NIL; and as a second value whether
that is known."
  (let* ((gaps (loop for (one other) on middles while other collect (%vlen (%v- other one)))) (last (1- (length middles))) (bricscad (%command-bricscad-p)))
    (flet ((named-p (i) (case normals (2 (= i 0)) (3 (= i last)) (4 (or (= i 0) (= i last))) (5 t))))
      (cond ((< normals 2) (values (make-list (1+ last)) t))
            ((or (< 5 normals) (and (not bricscad) (notevery #'named-p (loop for i to last collect i)))) (values nil nil))
            (t (values (loop for up in ups for i from 0
                             collect (when (named-p i) (%v* (if bricscad (reduce #'+ gaps) (* 2 (nth (min i (1- last)) gaps))) up)))
                       t))))))

(defun %all-begun-alike (chains ups)
  "CHAINS, each a whole smooth closed edge, begun where the last one begins, seen from their middles; or NIL."
  (let ((curves (loop for (edge) in chains collect (%curve-of-edge edge))))
    (when (every #'%smooth-end-p curves)
      (let* ((done (last curves)))
        ;; measured: a circle has its centre when it comes first, else it goes in 16 steps, and a spline in 10
        (loop for (curve before) on (reverse curves) for ((edge) (edge-before)) on (reverse chains) for up in (rest (reverse ups)) while before
              do (let* ((next (first done)) (centre (redge-centre edge)) (middle (%middle-of-curve curve (if centre 16 10))))
                   (push (%curve-begun-towards before (or (redge-centre edge-before) (%middle-of-curve before)) (%v- (svref (scurve-points next) 0) (or centre middle)) up) done)))
        (mapcar (lambda (curve) (list (%curve-redge curve))) done)))))

(defun %smooth-chains (loops normals ways)
  "(values CHAINS UPS MEASURED): the LOOPS of sections with NORMALS, in step with each other, all of them to the left about WAYS, and their normals along
these; MEASURED are other chains for %SMOOTH-PLACES, or NIL. NIL when it is not known which places belong together."
  (let* ((turned (loop for way in ways for normal in normals collect (minusp (%dot-product way normal))))
         (ups (loop for normal in normals for turn in turned collect (if turn (%v* -1 normal) normal)))
         (chains (%circles-cut (loop for loop in loops for turn in turned collect (if turn (%reversed-loop loop) loop)) ups))
         (whole (count-if (lambda (chain) (%whole-redge-p (first chain))) chains)) (measured nil)
         (chains (cond ((null (rest chains)) chains)
                       ((= whole (length chains)) (%all-begun-alike chains ups))
                       ((plusp whole) nil)
                       ((every #'%rounded-p chains)
                        ;; measured: how far they are from each other is seen on the curves that go by their length
                        (let ((chains (%after-an-arc (%chains-in-step chains t)))) (setf measured (mapcar #'%rounded-as-one chains)) (%rounded-in-step chains)))
                       (t (%chains-in-step chains t)))))
    (values chains ups measured)))

(defun %smooth-faces (regions normals)
  "The faces of the solid that goes smoothly through REGIONS, the first two of them its top and its bottom; or NIL and why there is none."
  (when (some (lambda (region) (rest (rface-loops region))) regions) (return-from %smooth-faces (values nil :ruled)))
  (let* ((loops (mapcar (lambda (region) (first (rface-loops region))) regions)) (middles (mapcar #'%middle-of-outline loops))
         (ways (loop for tail on middles for (one other) = tail for last = nil then way for way = (if other (%v- other one) last) collect way)))
    (when (loop for way in ways for region in regions thereis (< (abs (%dot-product way (rface-normal region))) 1d-9)) (return-from %smooth-faces (values nil :ruled)))
    (multiple-value-bind (chains ups measured) (%smooth-chains loops (mapcar #'rface-normal regions) ways)
      (if (null chains)
          (values nil :smooth)
          (multiple-value-bind (ways known) (%loft-ways middles ups normals)
            (when (< 1 normals)
              (%report-lofted "LOFT with LOFTNORMALS above 1" "the sides leave a section twice as fast as the next one is far" "the sides leave a section as fast as the whole way is long"))
            (if (not known)
                (values nil :normals)
                (let ((sides (%smooth-sides chains :ways ways :closed t :measured (or measured chains))))
                  (if (null sides) (values nil :smooth) (append (funcall '%caps-of-chains chains ups) sides)))))))))

(defun %lofted-sides (regions normals &key kind edges points caps)
  "The sides through REGIONS, with the ends when CAPS: along the path or the guides EDGES when KIND says so, or from and to POINTS; or NIL and why not."
  (let ((loops (loop for region in regions collect (first (rface-loops region)))) (ups (mapcar #'rface-normal regions)))
    (cond ((and (or kind (some #'identity points)) (some (lambda (region) (rest (rface-loops region))) regions)) (values nil :ruled))
          ((some #'identity points) (funcall '%faces-to-points loops ups (first points) (second points) :caps caps))
          ((and (eq kind :path) (let ((sections (mapcar #'%loft-section regions))) (and (notany #'null sections) (%straight-path-p edges sections)
                                          ;; measured: BricsCAD does not go straight along a line that begins elsewhere
                                          (or (not (%command-bricscad-p)) (< (%vlen (%cross-product (%redge-direction (first edges) 0) (%v- (%loft-middle (first sections)) (redge-from (first edges))))) 1d-7)))))
           (or (%faces-through-regions regions normals :path t :caps caps) (%lofted-along-path edges loops ups caps)))
          ((eq kind :path) (%lofted-along-path edges loops ups caps))
          ((eq kind :guides) (funcall '%faces-along-guides edges loops ups :caps caps))
          (t (%faces-through-regions regions normals :caps caps)))))

(defun %lofted-along-path (edges loops ups caps)
  (funcall '%faces-along-path (first edges) loops ups (loop for loop in loops for up in ups collect (list (redge-from (first loop)) up)) :caps caps))

(defun %faces-through-regions (regions normals &key path caps)
  "The sides of the solid through REGIONS, with its ends when CAPS, with the LOFTNORMALS that is NORMALS and, when PATH, a line that they stand on; or NIL
and why not."
  (let* ((sections (mapcar #'%loft-section regions)) (two (and (null path) (null (rest (rest regions))) (< normals 2)))
         (way (and (null path) (%same-outline-moved regions))) (why nil))
    (flet ((ends-first (faces) (if caps faces (nthcdr 2 faces))) (ends-last (faces) (if caps faces (butlast faces 2))))
      (or (and way (or (< normals 2) (< (%vlen (%cross-product (%vunit way) (rface-normal (first regions)))) 1d-7))
               (ends-last (%extruded-faces (first regions) way)))
          (and (notany #'null sections)
               (multiple-value-bind (faces reason) (%lofted-faces sections normals) (setf why reason) (ends-first faces)))
          (and two (ends-first (%faces-between-outlines regions)))
          (and (null path) (plusp normals) (or (rest (rest regions)) (<= 2 normals))
               (multiple-value-bind (faces reason) (%smooth-faces regions normals) (when reason (setf why reason)) (ends-first faces)))
          (values nil (cond (why why) ((and (null (rest (rest regions))) (<= 2 normals)) :normals) (t :ruled)))))))

;;; --- the surfaces ---------------------------------------------------------------------------------------------------------

;;; Measured on 2026-12-28 on AutoCAD 2022 and BricsCAD V25: probes/sunset/probe-lofted-surfaces.lsp. The front of the sheet is where the way
;;; along the first section crossed with the way to the second one points; the second one goes the way that is nearer to that of the first.

(defun %chain-in-step (edges before)
  "The open chain EDGES the way round that is nearer to that of the chain BEFORE."
  (flet ((chord (chain) (%v- (redge-to (first (last chain))) (redge-from (first chain)))))
    (if (minusp (%dot-product (chord edges) (chord before))) (%reversed-path edges) edges)))

(defun %faces-between-chains (low high)
  "The sides between the open chains LOW and HIGH, and HIGH as it was taken; or NIL when they do not have as many edges."
  (let ((high (%chain-in-step high low)))
    (unless (= (length low) (length high))
      (destructuring-bind (&optional one other) (%chains-in-step (list low high) nil)
        (unless one (return-from %faces-between-chains nil))
        (setf low one high other)))
    (values (%sides-between low high (%v- (%redge-at (first high) 1/2) (%redge-at (first low) 1/2))) high)))

(defun %point-profile (point) (%profile-groups 27 t (list :point point) '(:bit t) '(:bit t) '(:real 0)))

(defun %point-of-profile (groups)
  (funcall (%bit-reader (apply #'concatenate 'string (loop for (code . value) in groups when (eql code 310) collect (%com-string value)))) :point))

(defun %lofted-surface (host profiles normals &key kind edges points curves)
  "The data of the LOFTEDSURFACE through PROFILES, SURFACE-PROFILEs that are all closed or all open, or NIL and why not. KIND, EDGES and POINTS as for
%LOFTED-SIDES; CURVES are the entities of the path or the guides."
  (let ((loops (mapcar #'%surface-profile-loops profiles)) (why :ruled) (sides nil))
    (setf sides
          (cond ((some #'rest loops) nil)
                ((%surface-profile-closed (first profiles))
                 (multiple-value-bind (faces reason)
                     (%lofted-sides (loop for profile in profiles collect (make-region-face :normal (%surface-profile-normal profile) :loops (%surface-profile-loops profile)))
                                    normals :kind kind :edges edges :points points)
                   (setf why reason)
                   faces))
                (kind
                 (multiple-value-bind (faces reason)
                     (let ((none (make-list (length loops))) (chains (mapcar #'first loops)))
                       (if (eq kind :guides)
                           (funcall '%faces-along-guides edges chains none)
                           (funcall '%faces-along-path (first edges) chains none
                                    (loop for profile in profiles for chain in chains
                                          collect (if (every #'%straight-p chain) (list (%middle-of-outline chain) nil) (list (redge-from (first chain)) (%surface-profile-normal profile)))))))
                   (setf why reason)
                   faces))
                ((and (< 1 normals)
                      (progn (%report-lofted "LOFT of open curves with LOFTNORMALS above 1" "is refused" "makes the surface of LOFTNORMALS 1") (not (%command-bricscad-p))))
                 (setf why :open)
                 nil)
                ((and (rest (rest profiles)) (/= 0 normals))
                 (let ((chains (loop with before = nil for (chain) in loops collect (setf before (if before (%chain-in-step chain before) chain)))))
                   (setf why :smooth chains (%chains-in-step chains nil))
                   (and chains (%smooth-sides chains))))
                (t (let ((low (first (first loops))) (all '()))
                     (loop for (high) in (rest loops)
                           do (multiple-value-bind (faces taken) (%faces-between-chains low high)
                                (unless faces (return nil))
                                (setf all (append all faces) low taken))
                           finally (return all))))))
    (if (null sides)
        (values nil why)
        (%surface-data host "LOFTEDSURFACE" sides
                       (append (list (cons 100 "AcDbLoftedSurface")) (%surface-matrix 40) (when (first points) (%point-profile (first points)))
                               (loop for profile in profiles append (%surface-profile-groups profile)) (when (second points) (%point-profile (second points)))
                               ;; the path has the code 92, a guide 91
                               (loop for curve in curves for edge in edges
                                     append (destructuring-bind ((code . type) . more) (%curve-profile-groups curve (list edge) nil *z-axis*)
                                              (declare (ignore code)) (cons (cons (if (eq kind :path) 92 91) type) more)))
                               (list (cons 70 0) (cons 41 (/ pi 2)) (cons 42 (/ pi 2)) (cons 43 0.0d0) (cons 44 0.0d0) (cons 290 0) (cons 291 1) (cons 292 1) (cons 293 1)
                                     (cons 294 0) (cons 295 0) (cons 296 0) (cons 297 1)))))))

(defun %moved-loft (data motion)
  "The groups DATA of a LOFTEDSURFACE after MOTION: its matrix, its sections, its path and its guides move."
  (let* ((new (%moved-body data motion)) (own (member "AcDbLoftedSurface" new :key (lambda (pair) (and (consp pair) (%com-string (cdr pair)))) :test #'equal)))
    (if (or (eq new data) (null own))
        new
        (append (ldiff new own)
                (let ((*profile-keeps-thickness* nil) (rest (%surface-matrix-moved own 40 motion)))
                  (loop while rest
                        append (if (and (member (car (first rest)) '(90 91 92)) (eql 90 (car (second rest))))
                                   (let ((end (or (position 310 rest :key #'car :start 2 :test-not #'eql) (length rest))))
                                     (prog1 (if (eql 27 (cdr (first rest)))
                                                (let ((groups (subseq rest 0 end)))
                                                  (cons (first groups) (rest (%point-profile (%move-point motion (%point-of-profile groups))))))
                                                (%moved-profile (subseq rest 0 end) motion))
                                       (setf rest (nthcdr end rest))))
                                   (list (pop rest)))))))))

(defmacro define-loft-number (name code)
  `(define-entity-property ,name (:loftedsurface)
     :get (%num (%own-group data "AcDbLoftedSurface" ,code 0.0d0))
     :put (%with-own-group data "AcDbLoftedSurface" ,code (%real-value value name))))

(define-loft-number "StartDraftAngle" 41)
(define-loft-number "EndDraftAngle" 42)
(define-loft-number "StartDraftMagnitude" 43)
(define-loft-number "EndDraftMagnitude" 44)

;; AutoCAD's own words are known only in French
(define-entity-property "SurfaceType" (:loftedsurface)
  :get (%al-string (if (%bricscad-p) "Loft with guide curves" "Loft with cross sections only")))
(defun %count-of-loft-curves (data code)
  "How many curves of the kind CODE, 90 for the sections and 91 for the guides, the LOFTEDSURFACE of DATA keeps."
  (let ((own (member "AcDbLoftedSurface" data :key (lambda (pair) (and (consp pair) (%com-string (cdr pair)))) :test #'equal)))
    (loop for (one other) on own count (and (eql code (car one)) other (eql 90 (car other))))))

(define-entity-property "NumCrossSections" (:loftedsurface) :get (%count-of-loft-curves data 90))
(define-entity-property "NumGuidePaths" (:loftedsurface) :get (%count-of-loft-curves data 91))
(define-entity-property "SurfaceNormals" (:loftedsurface)
  :get (if (eql 1 (%own-group data "AcDbLoftedSurface" 296 0)) 0 1)
  :put (%with-own-group data "AcDbLoftedSurface" 296 (if (eql 0 (%integer-value value name)) 1 0)))
;; measured: BricsCAD takes it and forgets it
(define-entity-property "Closed" (:loftedsurface)
  :get (%com-boolean-out (eql 1 (%own-group data "AcDbLoftedSurface" 294 0)))
  :put (if (%bricscad-p) nil (%with-own-group data "AcDbLoftedSurface" 294 (if value 1 0))))
;; what AutoCAD alone has, as a new surface has it
(define-entity-property "Periodic" (:loftedsurface) :get (%com-boolean-out nil))
(define-entity-property "StartSmoothContinuity" (:loftedsurface) :get 1)
(define-entity-property "EndSmoothContinuity" (:loftedsurface) :get 1)
(define-entity-property "StartSmoothMagnitude" (:loftedsurface) :get 0.5d0)
(define-entity-property "EndSmoothMagnitude" (:loftedsurface) :get 0.5d0)

(defun %why-no-loft (why)
  (ecase why
    (:ruled "clautolisp lofts no outlines with holes, and none that follow one another in one plane")
    (:smooth "clautolisp does not know which places of these outlines belong together")
    (:normals "clautolisp does not bend the sides as LOFTNORMALS says: under AutoCAD only for 5, and for 4 between two outlines")
    (:open "the objects are not good for LOFTNORMALS above 1, which needs closed ones")
    (:beside "the path does not go through the planes of the sections one after the other")
    (:helix "a helix cannot be the path")
    (:path "clautolisp lofts along a path that is a single line, arc or curve only")
    (:guide "each guide must begin on the first section, end on the last one, and meet those between")
    (:bent "clautolisp does not know how the sides bend along guides between an outline of lines and another one")
    (:corner "clautolisp takes several guides only at the corners of the sections, or on sections without corners")
    (:point "only closed sections can go to a point")))

(defun %straight-path-p (edges sections)
  (let ((way (%v- (%loft-middle (first (last sections))) (%loft-middle (first sections)))))
    (and edges (null (rest edges)) (%straight-p (first edges))
         (< (%vlen (%cross-product (%vunit way) (%redge-direction (first edges) 0))) 1d-7)
         (%straight-loft-p sections))))

;;; Measured: AutoCAD has the option POint, for what comes before the first section or after the last one. BricsCAD V25 does not know it.
(defun %take-loft-sections (host tokens)
  "(values ENTITIES FIRST LAST REST): what LOFT goes through, and the points FIRST and LAST, or NIL."
  (let ((first nil) (last nil))
    (flet ((point-p (token) (%command-option-p token "po" "point"))
           (point (what) (let ((*answers* tokens)) (catch 'no-more-answers (setf what (%answer-point))) (setf tokens *answers*) what)))
      (when (some #'point-p (ldiff tokens (member "" tokens :test #'equal)))
        (%report-lofted "LOFT with the option POint" "the sides go to the point" "there is no such option"))
      (cond ((%command-bricscad-p)
             (multiple-value-bind (entities rest) (%command-selection host tokens :groups nil) (values entities nil nil rest)))
            (t (when (point-p (first tokens)) (pop tokens) (setf first (point nil)))
               (let* ((given (ldiff tokens (member-if (lambda (token) (or (eq token +input-end+) (equal token ""))) tokens))) (at (position-if #'point-p given)))
                 (if (null at)
                     (multiple-value-bind (entities rest) (%command-selection host tokens :groups nil) (values entities first nil rest))
                     (let ((entities (%command-selection host (subseq tokens 0 at) :groups nil)))
                       (setf tokens (nthcdr (1+ at) tokens) last (point nil))
                       (when (equal (first tokens) "") (pop tokens))
                       (values entities first last tokens)))))))))

(defun %cmd-loft (host tokens)
  "LOFT: outlines one after the other, then RETURN, or Path or Guides and curves. Mode comes before the outlines."
  (multiple-value-bind (mode tokens) (%take-solid-mode host tokens "LOFT")
    (multiple-value-bind (entities first last rest) (%take-loft-sections host tokens)
      (multiple-value-bind (outlines others) (%outlines host entities)
        (cond ((%input-ended-early-p) rest)
              ((or (null entities) (and (null (rest entities)) (not first) (not last)) (and outlines others))
               (%command-notice host "LOFT: at least two outlines are needed, all closed or all open")
               rest)
              ((and others (or first last)) (%command-notice host "LOFT: ~A" (%why-no-loft :point)) rest)
              (t (%loft-sections host entities outlines (or (eq mode :surface) others) (list first last) rest)))))))

(defun %answer-loft-option ()
  "NIL for RETURN."
  (nth-value 1 (%answer '() '(:sections "c" "cross") '(:path "p" "path") '(:guides "g" "guides") '(:settings "s" "settings"))))

(defun %loft-sections (host entities outlines sheet points tokens)
  "LOFT of ENTITIES, whose regions are in OUTLINES, to a surface when SHEET, with the rest of what it is asked. POINTS: the ones before and after them, or NIL."
  (let ((*answers* tokens) (normals (%sysvar-value host "LOFTNORMALS" 1)) (profiles (when sheet (loop for entity in entities collect (first (%surface-profiles host entity t)))))
        (ways '()) (kind nil))
    (catch 'no-more-answers
      (let ((key (%answer-loft-option)) (edges '()) (why nil) (*path-axis* nil))
        (case key
          (:settings (%command-notice host "LOFT: the option Settings is not supported") (throw 'no-more-answers t))
          (:path
           (multiple-value-bind (entity own closed rest) (%take-path host *answers* "LOFT")
             (declare (ignore closed))
             (setf *answers* rest)
             (unless (and entity own) (throw 'no-more-answers t))
             (setf kind :path ways (list entity) edges own)
             (cond (*path-axis* (setf why :helix)) ((rest own) (setf why :path)))))
          (:guides
           (setf kind :guides)
           (loop (when (or (null *answers*) (%note-input-end (first *answers*))) (throw 'no-more-answers t))
                 (when (equal (first *answers*) "") (pop *answers*) (return))
                 (multiple-value-bind (entity own closed rest) (%take-path host *answers* "LOFT")
                   (declare (ignore closed))
                   (cond ((null entity) (pop *answers*))
                         (t (setf *answers* rest)
                            (cond ((or (null own) (rest own) *path-axis*) (setf why (or why :guide)))
                                  ((not (member entity ways)) (setf ways (append ways (list entity)) edges (append edges own))))))))
           (unless ways
             (%report-lofted "LOFT with the option Guides and no guide" "nothing is made" "it goes on as without the option")
             (unless (%command-bricscad-p) (throw 'no-more-answers t))
             (setf kind nil))))
        (cond
          ((and (some #'identity points) kind) (%command-notice host "LOFT: a point goes with no path and no guides"))
          ((some #'null profiles) (%command-notice host "LOFT: an object that is no curve"))
          (t
           (multiple-value-bind (made reason)
               (cond (why (values nil why))
                     (sheet (%lofted-surface host profiles normals :kind kind :edges edges :points points :curves ways))
                     (t (%lofted-sides (mapcar #'second outlines) normals :kind kind :edges edges :points points :caps t)))
             (cond ((null made) (%command-notice host "LOFT: ~A" (%why-no-loft reason)))
                   (t (multiple-value-bind (outlines-go ways-go)
                          (if sheet
                              (%curves-that-go host t "LOFT")
                              (let ((keep (%sysvar-value host "DELOBJ" 3))) (values (not (eql 0 keep)) (and (integerp keep) (<= 2 (abs keep))))))
                        (when outlines-go (dolist (entity entities) (unless (entity-handle-deleted-p entity) (%erase-entity-and-run host entity))))
                        (when ways-go (dolist (entity ways) (unless (entity-handle-deleted-p entity) (%erase-entity-and-run host entity)))))
                      (%host-add-entity host (if sheet made (%solid-data host made)) 'command))))))))
    *answers*))

(define-cador-command "LOFT" '%cmd-loft)
