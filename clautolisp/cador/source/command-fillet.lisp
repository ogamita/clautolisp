;;;; command-fillet.lisp -- FILLET and CHAMFER with their options.
;;;; Measured in AutoCAD 2022, BricsCAD V25.2 and V27: probes/sunset/probe-edit-options-2.lsp and -4.lsp.

(in-package #:clautolisp.cador)

(defun %trims-p (host) (not (eql 0 (%sysvar-value host "TRIMMODE" 1))))

(defun %shared-properties (e1 e2)
  "The common properties of what FILLET and CHAMFER make: those that the entities E1 and E2 share."
  (loop for code in '(62 420 6 48 370 440)
        for value = (%entity-group-value e1 code)
        when (and value (equalp value (%entity-group-value e2 code)))
          collect (cons code value)))

(defun %fillet-arc (host e1 e2 centre radius from to)
  "The arc from the angle FROM to the angle TO."
  (%command-entity host (list* (cons 0 "ARC")
                               (cons 8 (%entity-group-value e1 8))
                               (cons 10 (%3d centre))
                               (cons 40 radius)
                               (cons 50 (mod from (* 2 pi)))
                               (cons 51 (mod to (* 2 pi)))
                               (append (%shared-properties e1 e2)
                                       ;; the products give it the current one
                                       (unless (or (%entity-group-value e1 440) (%entity-group-value e2 440))
                                         (funcall '%current-transparency-groups host))))))

(defun %fillet-between (host e1 e2 centre radius from to)
  "The arc between the points FROM and TO, the short way round."
  (let ((a1 (%point-angle centre from)) (a2 (%point-angle centre to)))
    (when (> (mod (- a2 a1) (* 2 pi)) pi) (rotatef a1 a2))
    (%fillet-arc host e1 e2 centre radius a1 a2)))

(defun %move-line-end (line end point)
  "Move the end of LINE that is not END to POINT."
  (multiple-value-bind (a b) (%line-ends line)
    (if (equal end a) (%set-line-ends line a point) (%set-line-ends line point b))))

;;; --- two lines ------------------------------------------------------------------------------------------

(defun %line-intersection-point (a b c d)
  (let* ((r (%v- b a)) (s (%v- d c))
         (den (- (* (first r) (second s)) (* (second r) (first s)))))
    (unless (< (abs den) 1d-12)
      (let ((tt (/ (- (* (- (first c) (first a)) (second s))
                      (* (- (second c) (second a)) (first s)))
                   den)))
        (%v+ a (%v* tt r))))))

(defun %corner-geometry (e1 p1 e2 p2)
  "For two picked lines: (values CORNER U1 U2 FAR1 FAR2) -- the corner, the
unit directions from it toward the PICKED sides, and the end of each line
that is kept (the one on the picked side)."
  (multiple-value-bind (a1 b1) (%line-ends e1)
    (multiple-value-bind (a2 b2) (%line-ends e2)
      (let ((x (%line-intersection-point a1 b1 a2 b2)))
        (when x
          (flet ((toward (a b p)
                   (let* ((far (if (> (%vlen (%v- a x)) (%vlen (%v- b x))) a b))
                          (pa (or p far))
                          (u (%vunit (%v- (if (< (%vlen (%v- pa x)) 1d-12) far pa) x))))
                     ;; keep the end on the picked side of the corner
                     (values u (if (> (%dot-product (%v- a x) u) (%dot-product (%v- b x) u)) a b)))))
            (multiple-value-bind (u1 far1) (toward a1 b1 p1)
              (multiple-value-bind (u2 far2) (toward a2 b2 p2)
                (values x u1 u2 far1 far2)))))))))

(defun %cut-corner (host e1 e2 x u1 u2 far1 far2 d1 d2)
  "Cut the lines E1 and E2 at D1 and D2 from their corner X: (values POINT1 POINT2), or NIL when a line is
too short."
  (when (and (< d1 (%dot-product (%v- far1 x) u1)) (< d2 (%dot-product (%v- far2 x) u2)))
    (let ((q1 (%v+ x (%v* d1 u1))) (q2 (%v+ x (%v* d2 u2))))
      ;; without a cut the lines meet, trimmed or not
      (when (or (%trims-p host) (and (zerop d1) (zerop d2)))
        (%move-line-end e1 far1 q1)
        (%move-line-end e2 far2 q2))
      (values q1 q2))))

(defun %fillet-parallel (host e1 p1 e2)
  "A half circle at the picked end of E1; E2 is made as long there. The radius is half of what is between them."
  (multiple-value-bind (a1 b1) (%line-ends e1)
    (multiple-value-bind (a2 b2) (%line-ends e2)
      (let* ((p1 (or p1 b1)) (way (%vunit (%v- b1 a1)))
             (end (if (<= (%distance-2d p1 b1) (%distance-2d p1 a1)) b1 a1))
             (out (if (equal end b1) way (%v* -1 way)))
             (far (if (< (%dot-product a2 out) (%dot-product b2 out)) a2 b2))
             (across (%v+ a2 (%v* (%dot-product (%v- end a2) way) way)))
             (radius (/ (%vlen (%v- across end)) 2)))
        (when (< 1d-12 radius)
          (when (%trims-p host) (%move-line-end e2 far across))
          (let ((angle (atan (second out) (first out))))
            (%fillet-arc host e1 e2 (%v* 1/2 (%v+ end across)) radius (- angle (/ pi 2)) (+ angle (/ pi 2)))))))))

(defun %fillet-lines (host e1 p1 e2 p2 r)
  (multiple-value-bind (x u1 u2 far1 far2) (%corner-geometry e1 p1 e2 p2)
    (if (null x)
        (%fillet-parallel host e1 p1 e2)
        (let* ((half (/ (acos (max -1d0 (min 1d0 (%dot-product u1 u2)))) 2)) (cut (/ r (tan half))))
          (multiple-value-bind (t1 t2) (%cut-corner host e1 e2 x u1 u2 far1 far2 cut cut)
            (when t1
              (or (< r 1d-12)
                  (%fillet-between host e1 e2 (%v+ x (%v* (/ r (sin half)) (%vunit (%v+ u1 u2)))) r t1 t2))))))))

(defun %chamfer-distances (host angle)
  "The two distances of CHAMFER at a corner of ANGLE."
  (if (eql 1 (%sysvar-value host "CHAMMODE" 0))
      (let ((length (%num (%sysvar-value host "CHAMFERC" 0.0d0))) (at (%num (%sysvar-value host "CHAMFERD" 0.0d0))))
        (values length (if (< 0 (+ at angle) pi) (/ (* length (sin at)) (sin (+ at angle))) 0.0d0)))
      (values (%num (%sysvar-value host "CHAMFERA" 0.0d0)) (%num (%sysvar-value host "CHAMFERB" 0.0d0)))))

(defun %chamfer-lines (host e1 p1 e2 p2)
  (multiple-value-bind (x u1 u2 far1 far2) (%corner-geometry e1 p1 e2 p2)
    (when x
      (multiple-value-bind (d1 d2) (%chamfer-distances host (acos (max -1d0 (min 1d0 (%dot-product u1 u2)))))
        (multiple-value-bind (q1 q2) (%cut-corner host e1 e2 x u1 u2 far1 far2 d1 d2)
          (when q1
            (or (and (zerop d1) (zerop d2))
                (%command-entity host (list* (cons 0 "LINE")
                                             (cons 8 (%entity-group-value e1 8))
                                             (cons 10 (%3d q1))
                                             (cons 11 (%3d q2))
                                             (%shared-properties e1 e2))))))))))

;;; --- arcs and circles -------------------------------------------------------------------------------------

(defun %round-p (entity) (member (entity-handle-kind entity) '(:arc :circle)))
(defun %round-centre (entity) (%xy (%entity-group-value entity 10)))
(defun %round-radius (entity) (%num (%entity-group-value entity 40)))

(defun %parallels (entity r)
  "What is at R from ENTITY: lines (:LINE POINT WAY) or circles (:CIRCLE CENTRE RADIUS)."
  (if (%round-p entity)
      (loop for radius in (list (+ (%round-radius entity) r) (abs (- (%round-radius entity) r)))
            when (< 1d-12 radius) collect (list :circle (%round-centre entity) radius))
      (multiple-value-bind (a b) (%line-ends entity)
        (let* ((way (%vunit (%v- b a))) (side (list (- (second way)) (first way))))
          (list (list :line (%v+ a (%v* r side)) way) (list :line (%v- a (%v* r side)) way))))))

(defun %meetings (one other)
  "The points where two of %PARALLELS meet."
  (cond
    ((eq :line (first other)) (if (eq :line (first one)) '() (%meetings other one)))
    (t (destructuring-bind (centre radius) (rest other)
         (multiple-value-bind (foot way reach)
             (if (eq :line (first one))
                 (destructuring-bind (point way) (rest one)
                   (let ((foot (%v+ point (%v* (%dot-product (%v- centre point) way) way))))
                     (values foot way (- (expt radius 2) (expt (%vlen (%v- foot centre)) 2)))))
                 (destructuring-bind (from size) (rest one)
                   (let ((gap (%vlen (%v- centre from))))
                     (when (< 1d-12 gap)
                       (let* ((way (%vunit (%v- centre from)))
                              (along (/ (+ (expt gap 2) (- (expt size 2) (expt radius 2))) (* 2 gap))))
                         (values (%v+ from (%v* along way)) (list (- (second way)) (first way))
                                 (- (expt size 2) (expt along 2))))))))
           (when (and foot (<= -1d-9 reach))
             (let ((off (%v* (sqrt (max 0 reach)) way)))
               (list (%v+ foot off) (%v- foot off)))))))))

(defun %touching-point (entity centre r)
  "Where the circle of radius R about CENTRE touches ENTITY."
  (if (%round-p entity)
      (let* ((from (%round-centre entity)) (arm (%v* (%round-radius entity) (%vunit (%v- centre from))))
             (near (%v+ from arm)) (far (%v- from arm)))
        (if (< (abs (- r (%distance-2d centre near))) (abs (- r (%distance-2d centre far)))) near far))
      (multiple-value-bind (a b) (%line-ends entity)
        (let ((way (%vunit (%v- b a)))) (%v+ a (%v* (%dot-product (%v- centre a) way) way))))))

(defun %trim-toward (entity pick point)
  "End ENTITY at POINT, and keep the side of PICK. A circle stays whole."
  (case (entity-handle-kind entity)
    (:line (multiple-value-bind (a b) (%line-ends entity)
             (let ((way (%v- pick point)))
               (%move-line-end entity (if (> (%dot-product (%v- a point) way) (%dot-product (%v- b point) way)) a b) point))))
    (:arc (let* ((centre (%round-centre entity)) (from (%num (%entity-group-value entity 50)))
                 (to (%num (%entity-group-value entity 51))) (at (%point-angle centre point)))
            (flet ((turn (from to) (mod (- to from) (* 2 pi))))
              (%entity-set-group entity
                                 (if (if (<= (turn from at) (turn from to))
                                         (<= (turn from (%point-angle centre pick)) (turn from at))
                                         (< (turn to at) (turn at from)))
                                     51 50)
                                 (mod at (* 2 pi))))))))

(defun %fillet-round (host e1 p1 e2 p2 r)
  "The circle of radius R that touches both nearest to the picks."
  (let ((best nil) (least nil))
    (dolist (one (%parallels e1 r))
      (dolist (other (%parallels e2 r))
        (dolist (centre (%meetings one other))
          (let* ((t1 (%touching-point e1 centre r)) (t2 (%touching-point e2 centre r))
                 (far (+ (%distance-2d p1 t1) (%distance-2d p2 t2))))
            (when (or (null least) (< far least)) (setf least far best (list centre t1 t2)))))))
    (when best
      (destructuring-bind (centre t1 t2) best
        (when (%trims-p host) (%trim-toward e1 p1 t1) (%trim-toward e2 p2 t2))
        (%fillet-between host e1 e2 centre r t1 t2)))))

;;; --- polylines --------------------------------------------------------------------------------------------

(defun %vertex-at (vertex point bulge)
  "VERTEX moved to POINT, with BULGE."
  (loop for (code . value) in vertex
        collect (case code
                  (10 (cons 10 (append (%xy point) (nthcdr 2 value))))
                  (42 (cons 42 bulge))
                  (t (cons code value)))))

(defun %cut-polyline (host entity corner &optional only)
  "Cut the corners of the light polyline ENTITY, or the one of index ONLY. CORNER gives for the angle of a
corner how much of the segments before and after it goes, and the angle between the new ends. True when one is cut."
  (multiple-value-bind (head vertices tail) (%split-lwpolyline (entity-handle-data entity))
    (let* ((vertices (coerce (mapcar (lambda (vertex) (if (assoc 42 vertex) vertex (append vertex (list (cons 42 0.0d0)))))
                                     vertices)
                             'vector))
           (count (length vertices)) (closed (logtest 1 (%group head 70 0))) (made '()) (last '()) (done nil)
           (left (make-array count)))
      (labels ((at (i) (%xy (cdr (assoc 10 (aref vertices (mod i count))))))
               (straight-p (i) (zerop (cdr (assoc 42 (aref vertices (mod i count)))))))
        (dotimes (i count) (setf (aref left i) (%distance-2d (at i) (at (1+ i)))))
        (dotimes (i count)
          (let ((vertex (aref vertices i)) (before (mod (1- i) count)) (cut nil))
            (when (and (if only (= i only) t) (or closed (< 0 i (1- count))) (straight-p before) (straight-p i)
                       (plusp (aref left before)) (plusp (aref left i)))
              (let* ((u1 (%vunit (%v- (at before) (at i)))) (u2 (%vunit (%v- (at (1+ i)) (at i))))
                     (angle (acos (max -1d0 (min 1d0 (%dot-product u1 u2))))))
                (when (< 1d-9 angle (- pi 1d-9))
                  (multiple-value-bind (d1 d2 turn) (funcall corner angle)
                    (when (and (or (plusp d1) (plusp d2))
                               (<= d1 (+ 1d-9 (aref left before))) (<= d2 (+ 1d-9 (aref left i))))
                      (decf (aref left before) d1) (decf (aref left i) d2)
                      (let* ((left-turn (plusp (- (* (first u2) (second u1)) (* (second u2) (first u1)))))
                             (in (%vertex-at vertex (%v+ (at i) (%v* d1 u1))
                                             (* (if left-turn 1 -1) (tan (/ turn 4)))))
                             (out (%vertex-at vertex (%v+ (at i) (%v* d2 u2)) 0.0d0)))
                        (setf cut t done t)
                        ;; the first corner of a closed one: its first point goes last
                        (if (zerop i) (setf last (list in)) (push in made))
                        (push out made)))))))
            (unless cut (push vertex made)))))
      (when done
        (let ((new (append (reverse made) last)))
          (setf (entity-handle-data entity)
                (append (%put-group head 90 (length new)) (apply #'append new) tail))
          (%note-entity-modified entity)
          t)))))

(defun %picked-segment (entity pick)
  "The index of the segment of the light polyline ENTITY that is nearest to PICK, and how many there are."
  (multiple-value-bind (head vertices) (%split-lwpolyline (entity-handle-data entity))
    (let* ((points (mapcar (lambda (vertex) (%xy (cdr (first vertex)))) vertices))
           (closed (logtest 1 (%group head 70 0))) (best nil) (least nil))
      (loop for i from 0
            for (from . more) on points
            for to = (if more (first more) (and closed (first points)))
            when to
              do (let* ((way (%v- to from)) (size (max 1d-300 (%dot-product way way)))
                        (part (max 0 (min 1 (/ (%dot-product (%v- pick from) way) size))))
                        (far (%distance-2d pick (%v+ from (%v* part way)))))
                   (when (or (null least) (< far least)) (setf least far best i))))
      (values best (length points)))))

(defun %join-corner (host line p1 polyline p2 corner)
  "Make the LINE a part of the open light POLYLINE, at its first or its last segment, and cut the corner."
  (multiple-value-bind (segment count) (%picked-segment polyline p2)
    (multiple-value-bind (head vertices tail) (%split-lwpolyline (entity-handle-data polyline))
      (let* ((first (eql segment 0)) (last (eql segment (- count 2)))
             (at (lambda (i) (%xy (cdr (assoc 10 (nth i vertices)))))))
        ;; with one segment only, the pick tells the end
        (when (and first last)
          (if (<= (%distance-2d p2 (funcall at 0)) (%distance-2d p2 (funcall at 1))) (setf last nil) (setf first nil)))
        (when (and (or first last) (not (logtest 1 (%group head 70 0)))
                   (zerop (%num (or (cdr (assoc 42 (nth segment vertices))) 0))))
          (multiple-value-bind (a1 b1) (%line-ends line)
            (let ((x (%line-intersection-point a1 b1 (funcall at segment) (funcall at (1+ segment)))))
              (when x
                (let* ((way (%v- p1 x))
                       (far (if (> (%dot-product (%v- a1 x) way) (%dot-product (%v- b1 x) way)) a1 b1))
                       (new (%vertex-at (first vertices) far 0.0d0)) (old (entity-handle-data polyline))
                       (kept (if first
                                 (list* new (%vertex-at (first vertices) x 0.0d0) (rest vertices))
                                 (append (butlast vertices) (list (%vertex-at (car (last vertices)) x 0.0d0) new)))))
                  (setf (entity-handle-data polyline)
                        (append (%put-group head 90 (1+ count)) (apply #'append (mapcar #'copy-list kept)) tail))
                  (cond ((%cut-polyline host polyline corner (if first 1 (1- count)))
                         (%erase-entity-and-run host line)
                         t)
                        (t (setf (entity-handle-data polyline) old) nil)))))))))))

(defun %cut-segments (host entity p1 p2 corner)
  "Cut the corner between the segments of ENTITY at P1 and P2, when they are neighbours."
  (multiple-value-bind (one count) (%picked-segment entity p1)
    (let ((other (%picked-segment entity p2)))
      (cond ((= other (mod (1+ one) count)) (%cut-polyline host entity corner other))
            ((= one (mod (1+ other) count))
             ;; the first distance is for the first pick
             (%cut-polyline host entity
                            (lambda (angle) (multiple-value-bind (d1 d2 turn) (funcall corner angle) (values d2 d1 turn)))
                            one))))))

;;; --- the commands -----------------------------------------------------------------------------------------

(defun %cmd-corner (host tokens name sizes corner lines round)
  "FILLET and CHAMFER. SIZES reads the options that set the sizes: the tokens after them, or NIL. LINES cuts
two lines, ROUND, when there is one, a line and an arc or two arcs, and CORNER is for %CUT-POLYLINE.
In a COMMAND, AutoCAD refuses Multiple and mEthod, and ends after the sizes."
  (let ((multiple nil) (start *command-last-point*))
    (flet ((end (tokens)
             (unless (%command-bricscad-p) (setf *command-last-point* start))
             (return-from %cmd-corner tokens)))
      (loop
        (let ((rest (funcall sizes tokens)))
          (cond
            (rest
             (setf tokens (first rest))
             (when (second rest) (end tokens)))
            ((%command-option-p (first tokens) "t" "trim")
             (pop tokens)
             (cond ((%command-option-p (first tokens) "t" "trim") (host-setvar host "TRIMMODE" 1))
                   ((%command-option-p (first tokens) "n" "no" "no trim") (host-setvar host "TRIMMODE" 0))
                   (t (end tokens)))
             (pop tokens))
            ((%command-option-p (first tokens) "m" "multiple")
             (%report-edit-option (concatenate 'string name " Multiple") "the option is refused" "the option is taken")
             (unless (%command-bricscad-p) (end tokens))
             (pop tokens)
             (setf multiple t))
            ((and multiple (equal (first tokens) "")) (end (rest tokens)))
            ((%command-option-p (first tokens) "p" "polyline")
             (multiple-value-bind (entity pick rest) (%take-pick host (rest tokens))
               (declare (ignore pick))
               (unless (and entity (eq :lwpolyline (entity-handle-kind entity))) (end tokens))
               (%cut-polyline host entity corner)
               (setf tokens rest)
               (unless multiple (end tokens))))
            (t
             (multiple-value-bind (e1 p1 rest) (%take-pick host tokens)
               (multiple-value-bind (e2 p2 rest) (and e1 (%take-pick host rest))
                 (unless (and e1 e2) (end tokens))
                 (let ((k1 (entity-handle-kind e1)) (k2 (entity-handle-kind e2)))
                   (cond
                     ((and (eq :line k1) (eq :line k2)) (funcall lines e1 p1 e2 p2))
                     ((and round p1 p2 (not (eq e1 e2)) (or (eq :line k1) (%round-p e1)) (or (eq :line k2) (%round-p e2)))
                      (funcall round e1 p1 e2 p2))
                     ((and (eq e1 e2) (eq :lwpolyline k1) p1 p2)
                      (%report-edit-option (concatenate 'string name " of two segments of a polyline")
                                           "nothing" "the corner is cut")
                      (when (%command-bricscad-p) (%cut-segments host e1 p1 p2 corner)))
                     ((and round p1 p2 (eq :line k1) (eq :lwpolyline k2)) (%join-corner host e1 p1 e2 p2 corner))
                     ((and round p1 p2 (eq :line k2) (eq :lwpolyline k1)) (%join-corner host e2 p2 e1 p1 corner))
                     (t (end tokens))))
                 (setf tokens rest)
                 (unless multiple (end tokens)))))))))))

(defun %cmd-fillet (host tokens)
  "FILLET: Radius, which ends the command, Trim, Polyline, Multiple; then two lines, arcs or circles."
  (flet ((radius () (%num (%sysvar-value host "FILLETRAD" 0.0d0))))
    (%cmd-corner host tokens "FILLET"
                 (lambda (tokens)
                   (when (%command-option-p (first tokens) "r" "radius")
                     (let ((r (%command-token-number (second tokens))))
                       (when r (ignore-errors (host-setvar host "FILLETRAD" r)))
                       (list (cddr tokens) t))))
                 (lambda (angle) (let ((cut (/ (radius) (tan (/ angle 2))))) (values cut cut (- pi angle))))
                 (lambda (e1 p1 e2 p2) (%fillet-lines host e1 p1 e2 p2 (radius)))
                 (lambda (e1 p1 e2 p2) (%fillet-round host e1 p1 e2 p2 (radius))))))

(defun %cmd-chamfer (host tokens)
  "CHAMFER: Distance, Angle, which end the command on AutoCAD, mEthod, Trim, Polyline, Multiple; then two lines."
  (%cmd-corner host tokens "CHAMFER"
               (lambda (tokens)
                 (flet ((sizes (one two mode unit)
                          (let ((a (%command-token-number (second tokens))) (b (%command-token-number (third tokens))))
                            (when (and a b)
                              (ignore-errors (host-setvar host one a) (host-setvar host two (* b unit))
                                             (host-setvar host "CHAMMODE" mode)))
                            (list (cdddr tokens) (not (%command-bricscad-p))))))
                   (cond
                     ((%command-option-p (first tokens) "d" "distance") (sizes "CHAMFERA" "CHAMFERB" 0 1))
                     ((%command-option-p (first tokens) "a" "angle") (sizes "CHAMFERC" "CHAMFERD" 1 (/ pi 180)))
                     ((%command-option-p (first tokens) "e" "method")
                      (%report-edit-option "CHAMFER mEthod" "the option is refused" "the option is taken")
                      (let ((mode (cond ((%command-option-p (second tokens) "d" "distance") 0)
                                        ((%command-option-p (second tokens) "a" "angle") 1))))
                        (when (and mode (%command-bricscad-p))
                          (host-setvar host "CHAMMODE" mode)
                          (list (cddr tokens) nil)))))))
               (lambda (angle) (multiple-value-bind (d1 d2) (%chamfer-distances host angle) (values d1 d2 0.0d0)))
               (lambda (e1 p1 e2 p2) (%chamfer-lines host e1 p1 e2 p2))
               nil))

(define-cador-command "FILLET"  '%cmd-fillet)
(define-cador-command "CHAMFER" '%cmd-chamfer)
