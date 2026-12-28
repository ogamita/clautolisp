(in-package #:clautolisp.cador.tests)

(in-suite cador-suite)

;;;; CIRCLE Ttr / Ttt tangency tests, recovered from the pre-2.7.0-merge epic
;;;; history (clautolisp 2.5.157 .. 2.5.322) when command-tangent.lisp was
;;;; re-ported to master's cador. See deferred-cadgui-circle-tangent-curved.

;;; CIRCLE Ttr / Ttt tangency (deferred-cadgui-circle-tangent-geometry): the pure
;;; solver, then the engine commands that select + solve + draw.

(test circle-ttr-two-lines-picks-the-quadrant
  ;; A circle of radius 2 tangent to the x-axis and the y-axis sits at one of
  ;; (+/-2, +/-2); the pick points (one on each line) choose the quadrant.
  (let ((t1 (list :line 0d0 0d0 10d0 0d0 5d0 0d0))     ; x-axis, picked at (5,0)
        (t2 (list :line 0d0 0d0 0d0 10d0 0d0 5d0)))    ; y-axis, picked at (0,5)
    (let ((c (clautolisp.cador::circle-ttr t1 t2 2d0)))
      (is (not (null c)))
      (is (< (abs (- 2d0 (first c))) 1d-6))            ; first quadrant
      (is (< (abs (- 2d0 (second c))) 1d-6)))
    ;; pick the fourth quadrant on the y-axis -> (2,-2)
    (let ((c (clautolisp.cador::circle-ttr
              t1 (list :line 0d0 0d0 0d0 10d0 0d0 -5d0) 2d0)))
      (is (< (abs (- 2d0 (first c))) 1d-6))
      (is (< (abs (- -2d0 (second c))) 1d-6)))))

(test circle-ttr-line-and-circle-is-tangent-to-both
  ;; The solved centre lies at the radius from the line and at R+/-radius from
  ;; the circle's centre -- i.e. the circle is genuinely tangent to both.
  (let* ((t1 (list :line -10d0 0d0 10d0 0d0 0d0 1d0))  ; x-axis, pick above it
         (t2 (list :circle 0d0 4d0 1d0 0d0 3d0))        ; circle, pick toward the axis
         (c (clautolisp.cador::circle-ttr t1 t2 2d0)))
    (is (not (null c)))
    (is (< (abs (- 2d0 (abs (second c)))) 1d-6))        ; |y| = radius -> tangent to the axis
    (let ((d (sqrt (+ (* (first c) (first c))
                      (* (- (second c) 4d0) (- (second c) 4d0))))))
      (is (or (< (abs (- d 3d0)) 1d-6)                  ; external (R+radius)
              (< (abs (- d 1d0)) 1d-6))))))             ; internal (|R-radius|)

(test circle-ttt-three-lines-is-the-incircle
  ;; Three lines of the right triangle (0,0)-(6,0)-(0,6): picks inside each side
  ;; select the incircle, centre (r,r), r = 6 - 3*sqrt 2.
  (let* ((r  (- 6d0 (* 3d0 (sqrt 2d0))))
         (t1 (list :line 0d0 0d0 6d0 0d0 3d0 0d0))      ; x-axis
         (t2 (list :line 0d0 0d0 0d0 6d0 0d0 3d0))      ; y-axis
         (t3 (list :line 6d0 0d0 0d0 6d0 3d0 3d0))      ; hypotenuse x+y=6
         (sol (clautolisp.cador::circle-ttt-lines t1 t2 t3)))
    (is (not (null sol)))
    (is (< (abs (- r (cdr sol))) 1d-6))                 ; inradius
    (is (< (abs (- r (first (car sol)))) 1d-6))
    (is (< (abs (- r (second (car sol)))) 1d-6))))

(test command-circle-ttr-draws-the-tangent-circle
  ;; The CLAL-CIRCLE-TTR engine command: select two lines (by a point on each),
  ;; read a radius, draw the tangent circle -- the path the cadgui CIRCLE Ttr
  ;; keyword drives.
  (let ((mock (make-cador)))
    (clautolisp.autolisp-host:host-command mock '("._line" "0,0" "10,0" ""))
    (clautolisp.autolisp-host:host-command mock '("._line" "0,0" "0,10" ""))
    (clautolisp.autolisp-host:host-command mock '("._clal-circle-ttr" "5,0" "0,5" "2"))
    (let ((data (%ct-last-data mock)))
      (is (string= "CIRCLE" (autolisp-string-value (%ct-group data 0))))
      (let ((c (%ct-group data 10)))
        (is (< (abs (- 2.0d0 (first c))) 1d-6))
        (is (< (abs (- 2.0d0 (second c))) 1d-6)))
      (is (< (abs (- 2.0d0 (%ct-group data 40))) 1d-6)))))

(test command-circle-ttt-draws-the-inscribed-circle
  ;; CLAL-CIRCLE-TTT: three lines, no radius, the inscribed circle.
  (let ((mock (make-cador))
        (r (- 6d0 (* 3d0 (sqrt 2d0)))))
    (clautolisp.autolisp-host:host-command mock '("._line" "0,0" "6,0" ""))
    (clautolisp.autolisp-host:host-command mock '("._line" "0,0" "0,6" ""))
    (clautolisp.autolisp-host:host-command mock '("._line" "6,0" "0,6" ""))
    (clautolisp.autolisp-host:host-command mock '("._clal-circle-ttt" "3,0" "0,3" "3,3"))
    (let ((data (%ct-last-data mock)))
      (is (string= "CIRCLE" (autolisp-string-value (%ct-group data 0))))
      (is (< (abs (- r (%ct-group data 40))) 1d-6))
      (let ((c (%ct-group data 10)))
        (is (< (abs (- r (first c))) 1d-6))
        (is (< (abs (- r (second c))) 1d-6))))))


(defun %ct-tangent-to-circle-p (center r cx cy cr)
  "True iff a circle (CENTER, R) is tangent (externally or internally) to circle
(CX CY CR)."
  (let ((d (sqrt (+ (expt (- (first center) cx) 2) (expt (- (second center) cy) 2)))))
    (or (< (abs (- d (+ r cr))) 1d-4)
        (< (abs (- d (abs (- r cr)))) 1d-4))))

(test circle-ttt-three-circles-apollonius
  ;; Three unit circles; the chosen solution is tangent to all three (CCC).
  (let* ((t1 (list :circle 0d0 0d0 1d0 0d0 0d0))
         (t2 (list :circle 5d0 0d0 1d0 5d0 0d0))
         (t3 (list :circle 2.5d0 4d0 1d0 2.5d0 4d0))
         (sol (clautolisp.cador::circle-ttt t1 t2 t3)))
    (is (not (null sol)))
    (when sol
      (let ((c (car sol)) (r (cdr sol)))
        (is (%ct-tangent-to-circle-p c r 0d0 0d0 1d0))
        (is (%ct-tangent-to-circle-p c r 5d0 0d0 1d0))
        (is (%ct-tangent-to-circle-p c r 2.5d0 4d0 1d0))))))

(test circle-ttt-two-lines-and-a-circle
  ;; x-axis + y-axis + a circle: the solution is tangent to both axes and the circle.
  (let* ((t1 (list :line 0d0 0d0 10d0 0d0 5d0 -1d0))
         (t2 (list :line 0d0 0d0 0d0 10d0 -1d0 5d0))
         (t3 (list :circle 6d0 6d0 1d0 6d0 6d0))
         (sol (clautolisp.cador::circle-ttt t1 t2 t3)))
    (is (not (null sol)))
    (when sol
      (let* ((c (car sol)) (r (cdr sol)) (cx (first c)) (cy (second c)))
        (is (< (abs (- (abs cy) r)) 1d-4))      ; tangent to x-axis
        (is (< (abs (- (abs cx) r)) 1d-4))      ; tangent to y-axis
        (is (%ct-tangent-to-circle-p c r 6d0 6d0 1d0))))))

(test circle-ttr-arc-respects-the-sweep
  ;; x-axis + an arc centred (0,3) r 2. A radius-0.5 circle sits at (0,0.5) touching
  ;; the x-axis and the arc's BOTTOM (angle 3pi/2). A sweep including the bottom
  ;; yields that solution; a top-only sweep excludes the touch -> no solution.
  (let ((line (list :line -10d0 0d0 10d0 0d0 0d0 1d0)))
    (let ((sol (clautolisp.cador::circle-ttr
                line (list :arc 0d0 3d0 2d0 pi (* 1.99d0 pi) 0d0 1d0) 0.5d0)))
      (is (not (null sol)))
      (when sol
        (is (< (abs (- (second sol) 0.5d0)) 1d-4))))   ; centre y = r = 0.5
    (let ((sol2 (clautolisp.cador::circle-ttr
                 line (list :arc 0d0 3d0 2d0 0d0 pi 0d0 5d0) 0.5d0)))
      (is (null sol2)))))                               ; bottom touch off the top sweep

(test tangent-target-polyline-straight-span-reduces-to-a-line
  ;; %tangent-target on an LWPOLYLINE reduces the span nearest the pick: a straight span
  ;; becomes a FINITE :LINE target (an 8th element marks it finite, so the tangent contact
  ;; is clipped to the segment -- unlike a standalone LINE's infinite line).
  (let ((mock (make-cador)))
    (clautolisp.autolisp-host:host-command mock '("._pline" "0,0" "10,0" ""))
    (let* ((e (clautolisp.cador::cador-find-entity-by-handle
               mock (clautolisp.autolisp-runtime:autolisp-ename-value
                     (host-entlast mock))))
           (target (clautolisp.cador::%tangent-target mock e '(5.0d0 0.1d0))))
      (is (eq :line (first target)))
      (is (< (abs (- (nth 1 target) 0.0d0)) 1d-9))     ; span start (0,0)
      (is (< (abs (- (nth 2 target) 0.0d0)) 1d-9))
      (is (< (abs (- (nth 3 target) 10.0d0)) 1d-9))    ; span end (10,0)
      (is (< (abs (- (nth 4 target) 0.0d0)) 1d-9))
      (is (not (null (nth 7 target)))))))               ; marked finite (clips to the span)

(test circle-ttr-polyline-span-clips-the-tangent-to-the-finite-segment
  ;; A straight polyline span is a FINITE line: a tangent circle whose contact point
  ;; falls on the span's EXTENSION is rejected (the standalone infinite line accepts it).
  ;; Span / line (0,0)-(10,0); a target circle at (30,5) r2; radius-3 tangent circles sit
  ;; at centre y=3 with foot x ~ 25.4 / 34.6 -- both OUTSIDE [0,10].
  (let ((infinite (list :line 0d0 0d0 10d0 0d0 5d0 0d0))          ; standalone LINE: infinite
        (finite   (list :line 0d0 0d0 10d0 0d0 5d0 0d0 t))        ; polyline span: finite
        (circ     (list :circle 30d0 5d0 2d0 30d0 5d0)))
    ;; the infinite line admits a solution (foot on the line's extension is fine)
    (is (not (null (clautolisp.cador::circle-ttr infinite circ 3d0))))
    ;; the finite span clips it away -> no in-span tangent
    (is (null (clautolisp.cador::circle-ttr finite circ 3d0))))
  ;; and when the contact DOES fall within the span, the finite target keeps the solution:
  ;; target circle at (5,8) r2 -> the radius-3 tangent circle sits at (5,3), foot (5,0).
  (let ((finite (list :line 0d0 0d0 10d0 0d0 5d0 0d0 t))
        (circ   (list :circle 5d0 8d0 2d0 5d0 8d0)))
    (let ((sol (clautolisp.cador::circle-ttr finite circ 3d0)))
      (is (not (null sol)))
      (when sol
        (is (< (abs (- (first sol) 5d0)) 1d-4))          ; centre x = 5 (foot in [0,10])
        (is (< (abs (- (second sol) 3d0)) 1d-4))))))      ; centre y = r = 3

(test tangent-target-polyline-bulged-span-reduces-to-an-arc
  ;; A bulged LWPOLYLINE span becomes an :ARC target: a quarter-circle span (1,0)->(0,1)
  ;; with bulge tan(pi/8) is the CCW arc of radius 1 about the origin, sweep 0 -> pi/2.
  (let ((mock (make-cador)))
    (clautolisp.cador::%command-entity
     mock (list (cons 0 "LWPOLYLINE") (cons 100 "AcDbEntity") (cons 100 "AcDbPolyline")
                (cons 8 "0") (cons 90 2) (cons 70 0)
                (cons 10 (list 1.0d0 0.0d0)) (cons 42 (tan (/ pi 8)))
                (cons 10 (list 0.0d0 1.0d0))))
    (let* ((e (clautolisp.cador::cador-find-entity-by-handle
               mock (clautolisp.autolisp-runtime:autolisp-ename-value
                     (host-entlast mock))))
           ;; pick on the arc at 45 degrees
           (target (clautolisp.cador::%tangent-target
                    mock e (list (cos (/ pi 4)) (sin (/ pi 4))))))
      (is (eq :arc (first target)))
      (is (< (abs (- (nth 1 target) 0.0d0)) 1d-6))      ; centre (0,0)
      (is (< (abs (- (nth 2 target) 0.0d0)) 1d-6))
      (is (< (abs (- (nth 3 target) 1.0d0)) 1d-6))      ; radius 1
      (is (< (abs (- (nth 4 target) 0.0d0)) 1d-6))      ; start angle 0
      (is (< (abs (- (nth 5 target) (/ pi 2))) 1d-6))))) ; end angle pi/2

(defun %ct-old-polyline (mock verts &optional (closed 0))
  "Build a 2D old-style (VERTEX-run) POLYLINE in MOCK from VERTS -- a list of
(X Y BULGE) -- and return the POLYLINE entity (host-entlast skips the VERTEX /
SEQEND subentities)."
  (clautolisp.cador::%command-entity
   mock (list (cons 0 "POLYLINE") (cons 8 "0") (cons 66 1)
              (cons 10 (list 0.0d0 0.0d0 0.0d0)) (cons 70 closed)))
  (dolist (v verts)
    (clautolisp.cador::%command-entity
     mock (list (cons 0 "VERTEX") (cons 8 "0")
                (cons 10 (list (float (first v) 1d0) (float (second v) 1d0) 0.0d0))
                (cons 42 (float (third v) 1d0)) (cons 70 0))))
  (clautolisp.cador::%command-entity mock (list (cons 0 "SEQEND") (cons 8 "0")))
  (clautolisp.cador::cador-find-entity-by-handle
   mock (clautolisp.autolisp-runtime:autolisp-ename-value (host-entlast mock))))

(test tangent-target-old-polyline-bulged-span-reduces-to-an-arc
  ;; An old-style (VERTEX-run) POLYLINE whose span (1,0)->(0,1) carries bulge tan(pi/8)
  ;; reduces to the CCW arc r1 about the origin, 0 -> pi/2 -- the VERTEX run is walked
  ;; through the host (the LWPOLYLINE path reads the groups inline; this one does not).
  (let* ((mock (make-cador))
         (e (%ct-old-polyline mock (list (list 1 0 (tan (/ pi 8))) (list 0 1 0))))
         (target (clautolisp.cador::%tangent-target
                  mock e (list (cos (/ pi 4)) (sin (/ pi 4))))))
    (is (eq :arc (first target)))
    (is (< (abs (- (nth 1 target) 0.0d0)) 1d-6))      ; centre (0,0)
    (is (< (abs (- (nth 2 target) 0.0d0)) 1d-6))
    (is (< (abs (- (nth 3 target) 1.0d0)) 1d-6))      ; radius 1
    (is (< (abs (- (nth 4 target) 0.0d0)) 1d-6))      ; start angle 0
    (is (< (abs (- (nth 5 target) (/ pi 2))) 1d-6)))) ; end angle pi/2

(test command-circle-ttr-tangent-to-an-old-style-polyline-span
  ;; End to end: a radius-2 circle tangent to an old-style POLYLINE's straight span (on
  ;; the x-axis) and a line (the y-axis) sits at (2,2), the quadrant nearest the picks.
  (let ((mock (make-cador)))
    (%ct-old-polyline mock (list (list 0 0 0) (list 10 0 0)))
    (clautolisp.autolisp-host:host-command mock '("._line" "0,0" "0,10" ""))
    (clautolisp.autolisp-host:host-command mock '("._clal-circle-ttr" "5,0" "0,5" "2"))
    (let ((data (%ct-last-data mock)))
      (is (string= "CIRCLE" (autolisp-string-value (%ct-group data 0))))
      (let ((c (%ct-group data 10)))
        (is (< (abs (- 2.0d0 (first c))) 1d-6))
        (is (< (abs (- 2.0d0 (second c))) 1d-6)))
      (is (< (abs (- 2.0d0 (%ct-group data 40))) 1d-6)))))

(test command-circle-ttr-tangent-to-a-polyline-span
  ;; End to end: a radius-2 circle tangent to an LWPOLYLINE's straight span (on the x-axis)
  ;; and a line (the y-axis) sits at (2,2), the quadrant nearest the pick points.
  (let ((mock (make-cador)))
    (clautolisp.autolisp-host:host-command mock '("._pline" "0,0" "10,0" ""))
    (clautolisp.autolisp-host:host-command mock '("._line" "0,0" "0,10" ""))
    (clautolisp.autolisp-host:host-command mock '("._clal-circle-ttr" "5,0" "0,5" "2"))
    (let ((data (%ct-last-data mock)))
      (is (string= "CIRCLE" (autolisp-string-value (%ct-group data 0))))
      (let ((c (%ct-group data 10)))
        (is (< (abs (- 2.0d0 (first c))) 1d-6))
        (is (< (abs (- 2.0d0 (second c))) 1d-6)))
      (is (< (abs (- 2.0d0 (%ct-group data 40))) 1d-6)))))

;;; --- ellipse tangents (deferred-cadgui-circle-tangent-curved) ----------------

(defun %ct-ellipse-point (ex ey mjx mjy mnx mny th)
  (list (+ ex (* mjx (cos th)) (* mnx (sin th)))
        (+ ey (* mjy (cos th)) (* mny (sin th)))))

(defun %ct-tangent-to-ellipse-p (center r ex ey mjx mjy mnx mny)
  "True iff a circle (CENTER, R) is tangent to the full ellipse (centre (EX EY),
major vector (MJX MJY), minor vector (MNX MNY)): the minimum distance from CENTER
to the ellipse equals R (dense sampling)."
  (let ((best nil) (n 4000))
    (dotimes (i n)
      (let* ((th (* 2d0 pi (/ i (float n 1d0))))
             (p (%ct-ellipse-point ex ey mjx mjy mnx mny th))
             (d (sqrt (+ (expt (- (first p) (first center)) 2)
                         (expt (- (second p) (second center)) 2)))))
        (when (or (null best) (< d best)) (setf best d))))
    (< (abs (- best r)) 1d-3)))

(test circle-ttr-ellipse-and-line-is-tangent-to-both
  ;; Ellipse centre (0,0), major (20,0), minor (0,10) [ratio 0.5], full. Its top is
  ;; (0,10) with a vertical normal; a radius-5 circle tangent there from outside is
  ;; centred (0,15), which is also tangent to the line y=20. Picks near the top choose it.
  (let* ((ell (list :ellipse 0d0 0d0 20d0 0d0 0d0 10d0 0d0 (* 2d0 pi) 0d0 10d0))
         (line (list :line -10d0 20d0 10d0 20d0 0d0 20d0))
         (c (clautolisp.cador::circle-ttr ell line 5d0)))
    (is (not (null c)))
    (when c
      (is (< (abs (first c)) 1d-3))
      (is (< (abs (- (second c) 15d0)) 1d-3))
      (is (%ct-tangent-to-ellipse-p c 5d0 0d0 0d0 20d0 0d0 0d0 10d0))
      (is (< (abs (- (abs (- (second c) 20d0)) 5d0)) 1d-3)))))  ; dist to line y=20 = 5

(test circle-ttr-ellipse-and-circle-is-tangent-to-both
  ;; Same ellipse; a radius-5 circle tangent at the top (0,15) is externally tangent
  ;; to the circle centred (0,25) r5 (centres 10 apart = 5+5).
  (let* ((ell (list :ellipse 0d0 0d0 20d0 0d0 0d0 10d0 0d0 (* 2d0 pi) 0d0 10d0))
         (circ (list :circle 0d0 25d0 5d0 0d0 25d0))
         (c (clautolisp.cador::circle-ttr ell circ 5d0)))
    (is (not (null c)))
    (when c
      (is (< (abs (first c)) 1d-3))
      (is (< (abs (- (second c) 15d0)) 1d-3))
      (is (%ct-tangent-to-ellipse-p c 5d0 0d0 0d0 20d0 0d0 0d0 10d0))
      (is (%ct-tangent-to-circle-p c 5d0 0d0 25d0 5d0)))))

(test circle-ttr-ellipse-sweep-rejects-an-off-sweep-touch
  ;; A half ellipse drawn over the TOP (params 0..pi: the +y half). The top solution
  ;; (0,15) touches at param pi/2, on the drawn sweep -> found. The same ellipse drawn
  ;; only over the BOTTOM half (params pi..2pi) has no on-sweep touch for a circle
  ;; tangent to the line y=20 above -> NIL.
  (let ((line (list :line -10d0 20d0 10d0 20d0 0d0 20d0)))
    (let ((c (clautolisp.cador::circle-ttr
              (list :ellipse 0d0 0d0 20d0 0d0 0d0 10d0 0d0 pi 0d0 10d0) line 5d0)))
      (is (not (null c)))
      (when c (is (< (abs (- (second c) 15d0)) 1d-3))))
    (let ((c2 (clautolisp.cador::circle-ttr
               (list :ellipse 0d0 0d0 20d0 0d0 0d0 10d0 pi pi 0d0 -10d0) line 5d0)))
      (is (null c2)))))

(test circle-ttt-one-ellipse-and-two-circles
  ;; Ellipse-in-Ttt, solved numerically. A ratio-1 ellipse (a circle) r2 at (0,3) and
  ;; two circles r3 at (4,0) and (-4,0); the radius-1 circle externally tangent to all
  ;; three is centred (0,0) -- distance to the ellipse 3 = 1+2, to each circle 4 = 1+3.
  ;; The radii differ so no internal-tangency solution shares the centre; picks near the
  ;; touch points (0,1) / (1,0) / (-1,0) choose it.  A ratio-1 ellipse keeps the answer
  ;; analytic while still exercising the ellipse-parameter solver path.
  (let* ((te (list :ellipse 0d0 3d0 2d0 0d0 0d0 2d0 0d0 (* 2d0 pi) 0d0 1d0))
         (c2 (list :circle 4d0 0d0 3d0 1d0 0d0))
         (c3 (list :circle -4d0 0d0 3d0 -1d0 0d0))
         (sol (clautolisp.cador::circle-ttt te c2 c3)))
    (is (not (null sol)))
    (when sol
      (is (< (abs (first (car sol))) 1d-3))          ; centre x = 0
      (is (< (abs (second (car sol))) 1d-3))         ; centre y = 0
      (is (< (abs (- (cdr sol) 1d0)) 1d-3)))))        ; radius 1

(test circle-ttt-two-ellipses-and-a-circle
  ;; Two ellipses + one circle in Ttt, solved numerically
  ;; (deferred-cadgui-circle-tangent-residual-cases). Two ratio-1 ellipses (circles) r3 at
  ;; (4,0) and (-4,0) and a circle r2 at (0,3); the radius-1 circle externally tangent to all
  ;; three is centred (0,0) -- distance to each ellipse 4 = 1+3, to the circle 3 = 1+2. Picks
  ;; near the touch points (1,0)/(-1,0)/(0,1) choose it. Mirrors the single-ellipse Ttt test
  ;; with the roles of the ellipse and the two circles swapped, so the answer stays analytic.
  (let* ((e1 (list :ellipse 4d0 0d0 3d0 0d0 0d0 3d0 0d0 (* 2d0 pi) 1d0 0d0))
         (e2 (list :ellipse -4d0 0d0 3d0 0d0 0d0 3d0 0d0 (* 2d0 pi) -1d0 0d0))
         (c (list :circle 0d0 3d0 2d0 0d0 1d0))
         (sol (clautolisp.cador::circle-ttt e1 e2 c)))
    (is (not (null sol)))
    (when sol
      (is (< (abs (first (car sol))) 1d-3))          ; centre x = 0
      (is (< (abs (second (car sol))) 1d-3))         ; centre y = 0
      (is (< (abs (- (cdr sol) 1d0)) 1d-3)))))        ; radius 1

(test circle-ttt-three-ellipses-stays-deferred
  ;; THREE ellipse targets in Ttt are still NIL (the two-parameter numerical case, a nested
  ;; solve over two ellipse feet and the radius); the command then reports "no tangent
  ;; circle" rather than erroring. Two ellipses + a line/circle/arc are now solved.
  (let ((e1 (list :ellipse 0d0 0d0 20d0 0d0 0d0 10d0 0d0 (* 2d0 pi) 0d0 10d0))
        (e2 (list :ellipse 0d0 30d0 20d0 0d0 0d0 10d0 0d0 (* 2d0 pi) 0d0 20d0))
        (e3 (list :ellipse 30d0 15d0 10d0 0d0 0d0 20d0 0d0 (* 2d0 pi) 20d0 15d0)))
    (is (null (clautolisp.cador::circle-ttt e1 e2 e3)))))

(test command-circle-ttr-tangent-to-an-ellipse
  ;; End to end: an ELLIPSE entity (centre origin, major (20,0), ratio 0.5) and the
  ;; line y=20; a radius-5 circle tangent to both, chosen near the ellipse top, at (0,15).
  (let ((mock (make-cador)))
    (clautolisp.cador::%command-entity
     mock (list (cons 0 "ELLIPSE") (cons 100 "AcDbEntity") (cons 100 "AcDbEllipse")
                (cons 8 "0") (cons 10 (list 0.0d0 0.0d0 0.0d0))
                (cons 11 (list 20.0d0 0.0d0 0.0d0)) (cons 40 0.5d0)
                (cons 41 0.0d0) (cons 42 (* 2d0 pi))))
    (clautolisp.autolisp-host:host-command mock '("._line" "-10,20" "10,20" ""))
    (clautolisp.autolisp-host:host-command mock '("._clal-circle-ttr" "0,10" "0,20" "5"))
    (let ((data (%ct-last-data mock)))
      (is (string= "CIRCLE" (autolisp-string-value (%ct-group data 0))))
      (let ((c (%ct-group data 10)))
        (is (< (abs (first c)) 1d-3))
        (is (< (abs (- (second c) 15.0d0)) 1d-3)))
      (is (< (abs (- 5.0d0 (%ct-group data 40))) 1d-3)))))

(test circle-ttr-two-ellipses-circular-case-matches-known-circle
  ;; Two ellipse-circles (ratio 1) r3 at (0,0) and (10,0); a radius-4 circle
  ;; externally tangent to both is centred (5, +/-sqrt(24)). Picks near the tops
  ;; choose the +y one. Cross-checks the ellipse+ellipse solver on a configuration
  ;; whose answer a circle+circle solve also gives.
  (let* ((e1 (list :ellipse 0d0 0d0 3d0 0d0 0d0 3d0 0d0 (* 2d0 pi) 0d0 3d0))
         (e2 (list :ellipse 10d0 0d0 3d0 0d0 0d0 3d0 0d0 (* 2d0 pi) 10d0 3d0))
         (c (clautolisp.cador::circle-ttr e1 e2 4d0)))
    (is (not (null c)))
    (when c
      (is (< (abs (- (first c) 5d0)) 1d-3))
      (is (< (abs (- (second c) (sqrt 24d0))) 1d-3))
      (is (%ct-tangent-to-ellipse-p c 4d0 0d0 0d0 3d0 0d0 0d0 3d0))
      (is (%ct-tangent-to-ellipse-p c 4d0 10d0 0d0 3d0 0d0 0d0 3d0)))))

(test circle-ttr-two-ellipses-generic-is-tangent-to-both
  ;; Two wide flat ellipses stacked with an 18-unit vertical gap (facing vertices
  ;; at y=6 and y=24); a radius-9 circle fits between, centred (0,15), tangent to
  ;; each at its facing vertex. Picks in the gap choose it.
  (let* ((e1 (list :ellipse 0d0 0d0 16d0 0d0 0d0 6d0 0d0 (* 2d0 pi) 0d0 6d0))
         (e2 (list :ellipse 0d0 30d0 16d0 0d0 0d0 6d0 0d0 (* 2d0 pi) 0d0 24d0))
         (c (clautolisp.cador::circle-ttr e1 e2 9d0)))
    (is (not (null c)))
    (when c
      (is (< (abs (first c)) 1d-2))
      (is (< (abs (- (second c) 15d0)) 1d-2))
      (is (%ct-tangent-to-ellipse-p c 9d0 0d0 0d0 16d0 0d0 0d0 6d0))
      (is (%ct-tangent-to-ellipse-p c 9d0 0d0 30d0 16d0 0d0 0d0 6d0)))))

(test circle-ttr-two-ellipses-far-apart-returns-nil
  ;; No radius-1 circle can touch two ellipses 1000 apart: NIL, not an error.
  (let ((e1 (list :ellipse 0d0 0d0 5d0 0d0 0d0 3d0 0d0 (* 2d0 pi) 0d0 3d0))
        (e2 (list :ellipse 1000d0 0d0 5d0 0d0 0d0 3d0 0d0 (* 2d0 pi) 1000d0 3d0)))
    (is (null (clautolisp.cador::circle-ttr e1 e2 1d0)))))

(test command-circle-ttr-tangent-to-two-ellipses
  ;; End to end: two ELLIPSE entities (wide flat, ratio 0.375, centres (0,0) and
  ;; (0,30)); a radius-9 circle tangent to both in the gap, centred (0,15).
  (let ((mock (make-cador)))
    (dolist (cen '((0.0d0 0.0d0 0.0d0) (0.0d0 30.0d0 0.0d0)))
      (clautolisp.cador::%command-entity
       mock (list (cons 0 "ELLIPSE") (cons 100 "AcDbEntity") (cons 100 "AcDbEllipse")
                  (cons 8 "0") (cons 10 cen)
                  (cons 11 (list 16.0d0 0.0d0 0.0d0)) (cons 40 0.375d0)
                  (cons 41 0.0d0) (cons 42 (* 2d0 pi)))))
    (clautolisp.autolisp-host:host-command mock '("._clal-circle-ttr" "0,6" "0,24" "9"))
    (let ((data (%ct-last-data mock)))
      (is (string= "CIRCLE" (autolisp-string-value (%ct-group data 0))))
      (let ((c (%ct-group data 10)))
        (is (< (abs (first c)) 1d-2))
        (is (< (abs (- (second c) 15.0d0)) 1d-2)))
      (is (< (abs (- 9.0d0 (%ct-group data 40))) 1d-2)))))

