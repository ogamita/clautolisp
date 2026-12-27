;;;; explode-hatch.lisp -- what EXPLODE makes of a hatch: the LINEs of its pattern, or the SOLIDs of a solid one.
;;;; Measured on BricsCAD V25, V26 (macOS), V27 and AutoCAD 2022: probes/sunset/probe-explode-hatch.lsp.

(in-package #:clautolisp.cador)

(defvar *hatch-chords* nil "The number of chords in the place of a circle when it is not that of the product.")

(defun %hatch-chords ()
  "The number of chords in the place of a circle: BricsCAD's lines end on 46 chords, those of AutoCAD 2022 on the circle."
  (cond (*hatch-chords*) ((%bricscad-p) 46) (t 8192)))

(defun %arc-chords (from to bulge)
  "FROM and the points of the chords before TO in the place of a span."
  (if (< (abs bulge) 1d-12)
      (list from)
      (let* ((sweep (* 4 (atan bulge))) (chord (%v- to from))
             (count (max 1 (ceiling (- (* (%hatch-chords) (/ (abs sweep) 2 pi)) 1d-6))))
             ;; the centre is at the left of the chord when the arc turns to the left by less than half a turn
             (rise (/ (tan (/ sweep 2)) 1))
             (centre (if (> (abs rise) 1d12)
                         (%v* 0.5d0 (%v+ from to))
                         (%v+ (%v* 0.5d0 (%v+ from to)) (%v* (/ 0.5d0 rise) (%left-of chord)))))
             (spoke (%v- from centre)))
        (loop for k below count for angle = (* sweep (/ k count)) collect (%v+ centre (%rotate spoke angle))))))

(defun %hatch-polygons (data)
  "The loops of the hatch DATA as polygons, or NIL when one has an ellipse or a spline."
  (let ((loops (mapcar #'%hatch-loop-spans (%hatch-loops data))))
    (unless (some #'null loops)
      (loop for spans in loops collect (loop for (nil from to bulge) in spans append (%arc-chords from to bulge))))))

;;; --- Patterns ------------------------------------------------------------------------------------------------------

(defun %hatch-families (data)
  "((ANGLE BASE OFFSET DASHES) ...) of the pattern of the hatch DATA."
  (loop with families = '()
        for (code . value) in (rest (member 78 data :key #'car))
        do (case code
             (53 (push (list (%num value) (list 0.0d0 0.0d0) (list 0.0d0 0.0d0) '()) families))
             (43 (setf (first (second (first families))) (%num value)))
             (44 (setf (second (second (first families))) (%num value)))
             (45 (setf (first (third (first families))) (%num value)))
             (46 (setf (second (third (first families))) (%num value)))
             (79)
             (49 (push (%num value) (fourth (first families))))
             (t (loop-finish)))
        finally (return (loop for (angle base offset dashes) in (reverse families)
                              collect (list angle base offset (reverse dashes))))))

(defun %inside-stretches (edges at)
  "((FROM TO) ...) where the line at the height AT is between the EDGES ((U V) (U V)), and not along one."
  (let ((places (sort (loop for ((u1 v1) (u2 v2)) in edges
                            unless (eq (<= v1 at) (<= v2 at))
                              collect (+ u1 (* (- u2 u1) (/ (- at v1) (- v2 v1)))))
                      #'<)))
    (loop for (from to) on places by #'cddr
          when (and to (> (- to from) 1d-9)
                    (notany (lambda (edge)
                              (destructuring-bind ((u1 v1) (u2 v2)) edge
                                (and (< (abs (- v1 at)) 1d-9) (< (abs (- v2 at)) 1d-9)
                                     (<= (min u1 u2) (/ (+ from to) 2) (max u1 u2)))))
                            edges))
            collect (list from to))))

(defun %dashes-between (from to start dashes)
  "((FROM TO) ...) of what the DASHES, which begin at START, draw between FROM and TO; a dot has no length."
  (let ((period (reduce #'+ dashes :key #'abs)))
    (if (< period 1d-9)
        (list (list from to))
        (loop for place = (+ start (* period (floor (- from start) period))) then (+ place period)
              while (< place to)
              append (loop with at = place
                           for dash in dashes
                           for end = (+ at (abs dash))
                           when (and (plusp dash) (< (+ 1d-9 (max at from)) (min end to)))
                             collect (list (max at from) (min end to))
                           when (and (zerop dash) (<= from at to)) collect (list at at)
                           do (setf at end))))))

(defparameter *exploded-hatch-lines* 100000 "A hatch whose pattern has more lines than this stays.")

(defun %hatch-strokes (data polygons)
  "((FROM TO) ...) of the pattern of the hatch DATA in POLYGONS: line after line, the farthest one first; NIL for too many."
  (let ((total 0))
    (loop for (angle base offset dashes) in (%hatch-families data)
          for way = (%direction angle) for up = (%left-of way) for step = (%dot-product offset up)
          when (> (abs step) 1d-9)
            append (flet ((turned (point)
                            (let ((from (%v- point base))) (list (%dot-product from way) (%dot-product from up)))))
                     (let* ((edges (loop for polygon in polygons append (%segments (mapcar #'turned polygon) t)))
                            (heights (mapcar #'cadar edges))
                            (ends (list (/ (reduce #'min heights) step) (/ (reduce #'max heights) step)))
                            (low (ceiling (- (reduce #'min ends) 1d-9))) (high (floor (+ (reduce #'max ends) 1d-9))))
                       (when (> (incf total (- high low)) *exploded-hatch-lines*) (return nil))
                       (loop for k from high downto low
                             append (loop for (from to) in (%inside-stretches edges (* k step))
                                          append (loop for (a b) in (%dashes-between from to (* k (%dot-product offset way))
                                                                                     dashes)
                                                       collect (flet ((back (u) (%v+ base (%v+ (%v* u way) (%v* (* k step) up)))))
                                                                 (list (back a) (back b)))))))))))

;;; --- Solid hatches -------------------------------------------------------------------------------------------------

(defun %polygon-signed-area (polygon)
  (/ (loop for ((ax ay) (bx by)) in (%segments polygon t) sum (- (* ax by) (* bx ay))) 2))

(defun %left-turn (a b c)
  (- (* (- (first b) (first a)) (- (second c) (second a))) (* (- (second b) (second a)) (- (first c) (first a)))))

(defun %from-lowest (polygon)
  "POLYGON from its point the most to the left, the lowest one of these."
  (let ((place (loop with best = 0
                     for (x y) in polygon for i from 0
                     for (bx by) = (nth best polygon)
                     when (or (< x bx) (and (= x bx) (< y by))) do (setf best i)
                     finally (return best))))
    (append (nthcdr place polygon) (subseq polygon 0 place))))

(defun %without-repeats (polygon)
  (loop for (a b) on (append polygon (list (first polygon))) while b
        unless (< (%distance-2d a b) 1d-9) collect a))

(defun %hatch-regions (polygons)
  "((AROUND HOLE...) ...): each loop in an even number of others, with the ones just in it. AROUND turns to the left, the
holes to the right."
  (let* ((polygons (remove-if (lambda (polygon) (or (null (cddr polygon)) (< (abs (%polygon-signed-area polygon)) 1d-12)))
                              (mapcar #'%without-repeats polygons)))
         (around (loop for polygon in polygons
                       collect (remove-if-not (lambda (other)
                                                (and (not (eq other polygon))
                                                     (> (abs (%polygon-signed-area other)) (abs (%polygon-signed-area polygon)))
                                                     (%in-polygon-p (first polygon) other)))
                                              polygons))))
    (flet ((turning (polygon sign) (if (plusp (* sign (%polygon-signed-area polygon))) polygon (reverse polygon))))
      (loop for polygon in polygons for outer in around
            when (evenp (length outer))
              collect (cons (%from-lowest (turning polygon 1))
                            (loop for hole in polygons for others in around
                                  when (and (= (length others) (1+ (length outer))) (member polygon others))
                                    collect (turning hole -1)))))))

(defun %crossing-p (a b c d)
  "Whether the insides of the segments A B and C D cross."
  (and (minusp (* (%left-turn a b c) (%left-turn a b d))) (minusp (* (%left-turn c d a) (%left-turn c d b)))))

(defun %without-holes (around holes)
  "The polygon AROUND with a cut to each of HOLES."
  (loop while holes
        do (let ((best nil) (edges (loop for polygon in (cons around holes) append (%segments polygon t))))
             (dolist (hole holes)
               (loop for p in around for i from 0
                     do (loop for q in hole for j from 0 for distance = (%distance-2d p q)
                              when (and (or (null best) (< distance (first best)))
                                        (notany (lambda (edge) (%crossing-p p q (first edge) (second edge))) edges))
                                do (setf best (list distance i j hole)))))
             (unless best (return))
             (destructuring-bind (i j hole) (rest best)
               (setf around (append (subseq around 0 (1+ i)) (nthcdr j hole) (subseq hole 0 (1+ j)) (nthcdr i around))
                     holes (remove hole holes)))))
  around)

(defun %triangles (polygon)
  "The triangles of POLYGON, which turns to the left: ((NEXT PREVIOUS CORNER) ...), ear after ear."
  (let ((ring (copy-list polygon)) (triangles '()))
    (loop while (cddr ring)
          do (let* ((count (length ring)) (corners (coerce ring 'vector))
                    (ear (flet ((ear-p (i strict)
                                  (let ((a (aref corners (mod (1- i) count))) (b (aref corners i))
                                        (c (aref corners (mod (1+ i) count))))
                                    (and (if strict (> (%left-turn a b c) 1d-12) (>= (%left-turn a b c) -1d-12))
                                         (notany (lambda (p)
                                                   (and (not (member p (list a b c) :test #'equal))
                                                        (>= (%left-turn a b p) 0) (>= (%left-turn b c p) 0)
                                                        (>= (%left-turn c a p) 0)))
                                                 corners)))))
                           (or (loop for i below count when (ear-p i t) return i)
                               (loop for i below count when (ear-p i nil) return i)
                               0))))
               (let ((a (aref corners (mod (1- ear) count))) (b (aref corners ear)) (c (aref corners (mod (1+ ear) count))))
                 (when (> (abs (%left-turn a b c)) 1d-12) (push (list c a b) triangles)))
               (setf ring (append (subseq ring 0 ear) (nthcdr (1+ ear) ring)))))
    (nreverse triangles)))

;;; --- The entities --------------------------------------------------------------------------------------------------

(defun %hatch-parts (data)
  "The groups of the LINEs, or of the SOLIDs, that the hatch DATA shows. SPEC-UNCERTAIN: a dot of a pattern is a POINT; the
triangles are not cut as BricsCAD cuts them; nothing for a loop with an ellipse or a spline."
  (let* ((polygons (%hatch-polygons data)) (normal (%3d (%group data 210 '(0 0 1)))) (axes (%plane-axes normal))
         (z (third (%3d (%group data 10 '(0 0 0))))) (line-type (cons 6 "Continuous")))
    (flet ((world (point) (%plane->world axes (%spatial point z))))
      (cond ((null polygons) '())
            ((eql 1 (%group data 70 0))
             (let* ((down (%v* -1 normal)) (axes (%plane-axes down)))
               (loop for (around . holes) in (%hatch-regions polygons)
                     append (loop for triangle in (%triangles (%without-holes around holes))
                                  collect (destructuring-bind (a b c)
                                              (mapcar (lambda (point) (%world->plane axes (world point))) triangle)
                                            (list (cons 0 "SOLID") line-type (cons 100 "AcDbTrace") (cons 10 a) (cons 11 b)
                                                  (cons 12 c) (cons 13 (copy-list c)) (cons 210 (copy-list down))))))))
            (t (loop for (from to) in (%hatch-strokes data polygons)
                     collect (if (equal from to)
                                 (list (cons 0 "POINT") line-type (cons 100 "AcDbPoint") (cons 10 (world from)))
                                 (list (cons 0 "LINE") line-type (cons 100 "AcDbLine") (cons 10 (world from))
                                       (cons 11 (world to))))))))))
