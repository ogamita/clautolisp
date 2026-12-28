;;;; command-loft.lisp -- LOFT through outlines whose sides stay flat, through circles on one axis, and from one outline to another.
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

(defun %faces-between-outlines (faces)
  "The faces of the solid between the two regions FACES, whose sides are made of lines; NIL when they have holes, or not as many edges."
  (destructuring-bind (one other) faces
    (when (and (null (rest (rface-loops one))) (null (rest (rface-loops other))) (= (length (first (rface-loops one))) (length (first (rface-loops other)))))
      (let* ((low (first (rface-loops one))) (high (first (rface-loops other)))
             (way (flet ((middle (loop) (%v* (/ 1 (length loop) 4) (reduce #'%v+ (loop for edge in loop append (loop for i below 4 collect (%redge-at edge (/ i 4))))))))
                    (%v- (middle high) (middle low))))
             (low-up (rface-normal one)) (high-up (rface-normal other)) (closed (%whole-redge-p (first low))))
        (when (or (< (abs (%dot-product way low-up)) 1d-9) (< (abs (%dot-product way high-up)) 1d-9) (not (eq (and closed t) (and (%whole-redge-p (first high)) t))))
          (return-from %faces-between-outlines nil))
        (when (minusp (%dot-product way low-up)) (setf low-up (%v* -1 low-up) low (%reversed-loop low)))
        (when (minusp (%dot-product way high-up)) (setf high-up (%v* -1 high-up) high (%reversed-loop high)))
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
          (t (setf high (%edges-in-step high low way))))
        (append
         (list (%plane-face (redge-from (first high)) high-up (list high)) (%plane-face (redge-from (first low)) (%v* -1 low-up) (list (%reversed-loop low))))
         (loop for edge in low for top in high
               collect (let ((straight (and (%straight-p edge) (%straight-p top))))
                         (%swept-side
                          edge top (%line-redge (redge-from edge) (redge-from top)) (%line-redge (redge-to edge) (redge-to top))
                          (cond ((and straight (%flat-corners-p (list (redge-from edge) (redge-to edge) (redge-to top) (redge-from top))))
                                 (make-solid-face :kind :plane :centre (redge-from edge) :major (%redge-direction edge 0)
                                                  :axis (%vunit (%cross-product (%redge-direction edge 0) (%v- (redge-from top) (redge-from edge))))))
                                ((%same-arc-p edge top)
                                 (let* ((outward (if (plusp (%dot-product low-up (redge-axis edge))) 1 -1)) (radius (%vlen (redge-major edge))) (axis (%v- (redge-centre top) (redge-centre edge)))
                                        (height (%vlen axis)) (grown (- (%vlen (redge-major top)) radius)) (slant (sqrt (+ (* grown grown) (* height height)))))
                                   (make-solid-face :kind :cone :centre (redge-centre edge) :axis (%vunit axis) :major (redge-major edge) :ratio 1.0d0
                                                    :sine (/ (* outward grown) slant) :cosine (/ (* outward height) slant))))
                                (t (%ruled-face (%curve-of-edge edge) (%curve-of-edge top) 1)))))))))))

(defun %why-no-loft (why)
  (ecase why
    (:ruled "clautolisp lofts only two outlines with as many edges and no holes, or more of them when they have lines whose sides stay flat, or are circles on one axis")
    (:smooth "clautolisp goes smoothly only through sections on one straight way; LOFTNORMALS 0 goes straight from each to the next")
    (:normals "clautolisp does not bend the sides towards the sections, as LOFTNORMALS says")
    (:path "clautolisp lofts only along a line on the way from the first section to the last one")))

(defun %straight-path-p (edges sections)
  (let ((way (%v- (%loft-middle (first (last sections))) (%loft-middle (first sections)))))
    (and edges (null (rest edges)) (null (redge-centre (first edges)))
         (< (%vlen (%cross-product (%vunit way) (%redge-direction (first edges) 0))) 1d-7)
         (%straight-loft-p sections))))

(defun %cmd-loft (host tokens)
  "LOFT: outlines one after the other, then RETURN, or Path and a line. Mode comes before the outlines."
  (multiple-value-bind (mode tokens) (%take-solid-mode host tokens "LOFT" nil)
    (multiple-value-bind (entities rest) (%command-selection host tokens :groups nil)
      (multiple-value-bind (outlines others) (%outlines host entities)
        (cond ((%input-ended-early-p) rest)
              ((or (null (rest entities)) (and outlines others))
               (%command-notice host "LOFT: at least two outlines are needed, all closed or all open")
               rest)
              ((or (eq mode :surface) others)
               (unless (eq mode :surface) (%command-notice host "LOFT: clautolisp makes no surfaces, which open outlines give"))
               ;; what the products ask next
               (let ((*answers* rest)) (catch 'no-more-answers (%answer-loft-option)) *answers*))
              (t (%loft-outlines host outlines rest)))))))

(defun %answer-loft-option ()
  "NIL for RETURN."
  (nth-value 1 (%answer '() '(:sections "c" "cross") '(:path "p" "path") '(:guides "g" "guides") '(:settings "s" "settings"))))

(defun %loft-outlines (host outlines tokens)
  (let ((*answers* tokens) (sections (loop for (nil face) in outlines collect (%loft-section face)))
        (normals (%sysvar-value host "LOFTNORMALS" 1)) (keep (%sysvar-value host "DELOBJ" 3)) (path nil))
    (catch 'no-more-answers
      (let ((key (%answer-loft-option)) (why nil))
        (case key
          ((:guides :settings)
           (%command-notice host "LOFT: the option ~:[Settings~;Guides~] is not supported" (eq key :guides))
           (throw 'no-more-answers t))
          (:path
           (multiple-value-bind (entity edges closed rest) (%take-path host *answers* "LOFT")
             (declare (ignore closed))
             (setf *answers* rest path entity)
             (unless entity (throw 'no-more-answers t))
             (unless (and (notany #'null sections) (%straight-path-p edges sections)) (setf why :path)))))
        (multiple-value-bind (faces reason)
            (let* ((regions (mapcar #'second outlines)) (two (and (null why) (null path) (null (rest (rest regions))) (< normals 2))) (way (and (null path) (%same-outline-moved regions))))
              (cond (why (values nil why))
                    ((and way (or (< normals 2) (< (%vlen (%cross-product (%vunit way) (rface-normal (first regions)))) 1d-7))) (%extruded-faces (first regions) way))
                    ((and (notany #'null sections) (%lofted-faces sections normals)))
                    ((and two (%faces-between-outlines regions)))
                    ((some #'null sections) (values nil (if (and (null (rest (rest regions))) (<= 2 normals)) :normals :ruled)))
                    (t (%lofted-faces sections normals))))
          (cond ((null faces) (%command-notice host "LOFT: ~A" (%why-no-loft reason)))
                (t (unless (eql 0 keep) (loop for (entity) in outlines do (%erase-entity-and-run host entity)))
                   (when (and path (integerp keep) (<= 2 (abs keep))) (%erase-entity-and-run host path))
                   (%host-add-entity host (%solid-data host faces) 'command))))))
    *answers*))

(define-cador-command "LOFT" '%cmd-loft)
