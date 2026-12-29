;;;; solids.lisp -- solids: what their ACIS text says, their numbers, box and lines, and the faces of the simple ones.
;;;; Measured 2026-12-26 in AutoCAD 2022, BricsCAD V25.2 and V27.1 (probes/sunset/probe-solids.lsp) and, for the prompts, MASSPROP
;;;; and what is plotted, in the core console of AutoCAD 2022.

(in-package #:clautolisp.cador)

;;; --- faces --------------------------------------------------------------------------------------------------------
;;;
;;; The edges are those of the regions; the edge that two faces have is in a loop of the one, and turned round in one of the
;;; other. All is in the coordinates of the world.

(defstruct (solid-face (:conc-name sface-))
  "A part of a surface. KIND says which, and LOOPS go around it with what is in it on their left, seen from outside.
:PLANE: CENTRE, AXIS, its normal to the outside, and MAJOR, a direction in it.
:CONE, a cylinder too: around AXIS from CENTRE on, where MAJOR and RATIO are its ellipse. The normal to the outside is COSINE
times the one away from the axis less SINE times AXIS; both are negative around a hole.
:ROUND, a torus or, when RING is 0, a sphere: around AXIS, RADIUS is that of the tube, negative around a hole. MAJOR is the
direction where the angle around AXIS begins. A loop that is one point, the top of a cone, has one line of no length.
:SWEPT: PROFILE, a SPACE-CURVE, moved along AXIS, a unit vector that need not stand on it.
:TURNED: PROFILE turned around AXIS, which goes through CENTRE; it lies in the plane of AXIS and MAJOR, on the side of MAJOR.
:RULED: from each place on PROFILE a line goes to the same place on the curve OVER, whose places are the same numbers; AXIS is about the way
of them.
:LOFTED: a smooth surface through several curves, the first one being PROFILE; OVER has them all (lofted-faces.lisp). Of these four, FRONT is 1 when the normal to the outside is the first of the ways of %FACE-POINT times the second, -1 when it is against it, and
SEEN keeps places on the profile, BORDER whether the loops of a :LOFTED one are the ends of its surface."
  kind centre axis major (ratio 1.0d0) (sine 0.0d0) (cosine 1.0d0) (ring 0.0d0) (radius 0.0d0) loops profile (front 1) seen over border)

(defconstant +half-turn+ (coerce pi 'double-float))

(defun %point-loop-p (loop)
  (and (null (rest loop)) (%straight-p (first loop)) (< (%vlen (%v- (redge-to (first loop)) (redge-from (first loop)))) +region-gap+)))

;;; What the kinds have in common: two coordinates U and V, both angles on a ring, U one on a cone and a ball. The place on a profile is
;;; made an angle too, a whole turn for a closed one and a half for an open one, so that all that follows angles is right for it.

(defun %ring-profile-p (face) (and (sface-profile face) (scurve-closed (sface-profile face)) t))

(defun %face-outward (face)
  "1, or -1 when the normal to the outside goes to the axis."
  (if (minusp (ecase (sface-kind face) (:plane 1) (:cone (sface-cosine face)) (:round (sface-radius face)) ((:swept :turned :ruled :lofted) (sface-front face)))) -1 1))

(defun %ring-face-p (face)
  "Whether both coordinates of FACE go around."
  (case (sface-kind face) (:round (plusp (sface-ring face))) (:turned (%ring-profile-p face))))

(defun %profile-scale (face) (/ (if (%ring-profile-p face) +turn+ +half-turn+) (%scurve-total (sface-profile face))))

(defun %profile-values (face at)
  "(values POINT WAY) of the profile of FACE at its place AT, an angle."
  (let ((scale (%profile-scale face)))
    (multiple-value-bind (point way) (%scurve-values (sface-profile face) (/ (if (%ring-profile-p face) (mod at +turn+) at) scale))
      (values point (%v* (/ scale) way)))))

;;; A :RULED face: V is 0 on the profile and 1 on the other curve.

(defun %ruled-values (face at)
  "(values POINT WAY POINT WAY) of the two curves of a :RULED face at the place AT, an angle."
  (let* ((scale (%profile-scale face)) (place (/ (if (and (%ring-profile-p face) (not (<= 0 at +turn+))) (mod at +turn+) at) scale)))
    (multiple-value-bind (a a-way) (%scurve-values (sface-profile face) place)
      (multiple-value-bind (b b-way) (%scurve-values (sface-over face) place) (values a (%v* (/ scale) a-way) b (%v* (/ scale) b-way))))))

(defun %lines-side-by-side (seen)
  "For each (AT A B) of SEEN the start A, the way to B and the square of its length, in one array of floats."
  (let ((all (make-array (* 7 (length seen)) :element-type 'double-float)))
    (loop for (nil a b) across seen for at from 0 by 7
          do (let ((way (%v- b a)))
               (loop for x in (append a way (list (%dot-product way way))) for i from at do (setf (aref all i) (float x 1.0d0)))))
    all))

(defun %nearest-of-lines (all point)
  "The number of the line of ALL, as %LINES-SIDE-BY-SIDE gives them, that comes nearest to POINT, and how far along it: up to a quarter
beyond its ends."
  (declare (type (simple-array double-float (*)) all))
  (destructuring-bind (x y z) (mapcar (lambda (x) (float x 1.0d0)) point)
    (declare (type double-float x y z))
    (let ((best 0) (least most-positive-double-float) (up 0.0d0))
      (declare (type fixnum best) (type double-float least up))
      (loop for at of-type fixnum from 0 below (length all) by 7 for i of-type fixnum from 0
            do (let* ((dx (- x (aref all at))) (dy (- y (aref all (+ at 1)))) (dz (- z (aref all (+ at 2))))
                      (wx (aref all (+ at 3))) (wy (aref all (+ at 4))) (wz (aref all (+ at 5))) (square (aref all (+ at 6)))
                      (v (if (< square 1d-24) 0.0d0 (max -0.25d0 (min 1.25d0 (/ (+ (* dx wx) (* dy wy) (* dz wz)) square)))))
                      (ex (- dx (* v wx))) (ey (- dy (* v wy))) (ez (- dz (* v wz))) (far (+ (* ex ex) (* ey ey) (* ez ez))))
                 (declare (type double-float dx dy dz wx wy wz square v ex ey ez far))
                 (when (< far least) (setf least far best i up v))))
      (values best up))))

(defun %ruled-place (face point)
  "(values U V) of the place on a :RULED FACE, which may go on beyond its curves, that is nearest to POINT."
  (let* ((curve (sface-profile face)) (scale (%profile-scale face)) (closed (%ring-profile-p face)) (high (if closed +turn+ +half-turn+)))
    (flet ((on-line (a b) (let* ((way (%v- b a)) (square (%dot-product way way))) (if (< square 1d-24) 0.0d0 (/ (%dot-product way (%v- point a)) square)))))
      (unless (sface-seen face)
        (setf (sface-seen face)
              (coerce (append (loop for i below (%scurve-count curve)
                                    append (loop for part below 4
                                                 collect (let* ((from (svref (scurve-places curve) i)) (at (* scale (+ from (* part 1/4 (- (svref (scurve-places curve) (1+ i)) from))))))
                                                           (multiple-value-bind (a a-way b) (%ruled-values face at) (declare (ignore a-way)) (list at a b)))))
                              (list (multiple-value-bind (a a-way b) (%ruled-values face (if closed 0.0d0 high)) (declare (ignore a-way)) (list high a b))))
                      'simple-vector))
        (setf (aref (sface-seen face) 0) (append (aref (sface-seen face) 0) (list (%lines-side-by-side (sface-seen face))))))
      (let* ((seen (sface-seen face)) (last (1- (length seen))) (corner (and closed (not (%smooth-end-p curve)))) (round (and closed (not corner))))
        (labels ((follow (best up)
                   (let* ((low (cond ((plusp best) (car (svref seen (1- best)))) (round (- (car (svref seen (1- last))) +turn+)) (t 0.0d0)))
                          (top (cond ((< best last) (car (svref seen (1+ best)))) (round (+ +turn+ (car (svref seen 1)))) (t high)))
                          (at (car (svref seen best))))
                     (loop repeat 40
                           do (multiple-value-bind (there along-u along-v) (%face-point face at up)
                                (let* ((out (%v- point there)) (uu (%dot-product along-u along-u)) (vv (%dot-product along-v along-v)) (uv (%dot-product along-u along-v))
                                       (wu (%dot-product out along-u)) (wv (%dot-product out along-v)) (size (- (* uu vv) (* uv uv))))
                                  (when (< size (* 1d-18 (max 1d-300 (* uu vv)))) (return))
                                  (let* ((next (max low (min top (+ at (/ (- (* wu vv) (* wv uv)) size))))) (step (abs (- next at))))
                                    (setf at next)
                                    (multiple-value-bind (a a-way b) (%ruled-values face at)
                                      (declare (ignore a-way))
                                      (let ((new (on-line a b))) (when (and (< step 1d-14) (< (abs (- new up)) 1d-14)) (setf up new) (return)) (setf up new)))))))
                     (values (if closed (mod at +turn+) at) up at)))
                 (far (at up) (%vlen (%v- point (values (%face-point face at up))))))
          (multiple-value-bind (best up) (%nearest-of-lines (fourth (aref seen 0)) point)
            (multiple-value-bind (u v at) (follow best up)
              ;; closed with a corner: the place may be on its other side
              (let ((least (if corner (far at v) 0.0d0)))
                (when (< 1d-10 least)
                  (dolist (start (list 0 last))
                    (multiple-value-bind (other-u other-v other-at) (follow start up)
                      (let ((far (far other-at other-v))) (when (< far least) (setf least far u other-u v other-v)))))))
              (values u v))))))))

(defun %all-in-step (curves)
  "CURVES with nodes at the same places, those of the first one; the places on the others are made longer or shorter for that."
  (let* ((one (first curves)) (total (%scurve-total one)) (rates (mapcar (lambda (curve) (/ (%scurve-total curve) total)) curves)) (closed (every #'scurve-closed curves))
         (places (sort (loop for curve in curves for rate in rates append (loop for at across (scurve-places curve) collect (/ at rate))) #'<)) (kept '()))
    (dolist (at places) (unless (and kept (< (- at (first kept)) (* 1d-9 total))) (push at kept)))
    ;; the last one is the end
    (setf kept (nreverse (cons total (rest kept))))
    (loop for curve in curves for rate in rates
          collect (%scurve-of-nodes (loop for at in kept
                                          collect (multiple-value-bind (point way) (%scurve-values curve (min (%scurve-total curve) (* rate at))) (list at point (%v* rate way))))
                                    :closed closed))))

(defun %curves-in-step (one other) (values-list (%all-in-step (list one other))))

(defun %ruled-face (one other front)
  "The :RULED surface, without loops, from the curve ONE to OTHER, both closed or both open."
  (multiple-value-bind (profile over) (%curves-in-step one other)
    (let* ((way (%v- (%scurve-values over 0.0d0) (%scurve-values profile 0.0d0))) (axis (if (< (%vlen way) 1d-12) '(0.0d0 0.0d0 1.0d0) (%vunit way))))
      (make-solid-face :kind :ruled :centre (svref (scurve-points profile) 0) :axis axis :major (%plane-u axis) :profile profile :over over :front front))))

(defun %profile-seen (face point way)
  "(values POINT WAY) of a place on the profile seen along the axis of a :SWEPT, or as (FAR HEIGHT 0) of a :TURNED one."
  (let ((axis (sface-axis face)))
    (if (eq :swept (sface-kind face))
        (flet ((flat (v) (%v- v (%v* (%dot-product v axis) axis)))) (values (flat point) (flat way)))
        (let ((out (%v- point (sface-centre face))) (major (sface-major face)))
          (values (list (%dot-product out major) (%dot-product out axis) 0.0d0) (list (%dot-product way major) (%dot-product way axis) 0.0d0))))))

(defun %place-on-profile (face target)
  "The place on the profile of FACE that is seen nearest to TARGET, as %PROFILE-SEEN gives it."
  (let* ((curve (sface-profile face)) (scale (%profile-scale face)) (closed (%ring-profile-p face)) (high (if closed +turn+ +half-turn+)))
    (unless (sface-seen face)
      (setf (sface-seen face)
            (coerce (loop for i below (%scurve-count curve)
                          append (loop for part below 4
                                       collect (let* ((from (svref (scurve-places curve) i)) (at (* scale (+ from (* part 1/4 (- (svref (scurve-places curve) (1+ i)) from))))))
                                                 (cons at (multiple-value-call #'%profile-seen face (%profile-values face at)))))
                            into seen
                          finally (return (append seen (list (cons high (multiple-value-call #'%profile-seen face (%profile-values face (if closed 0.0d0 high))))))))
                    'simple-vector)))
    (let* ((seen (sface-seen face)) (last (1- (length seen))) (best 0) (least nil))
      (loop for (nil . point) across seen for i from 0
            do (let ((far (%vlen (%v- point target)))) (when (or (null least) (< far least)) (setf least far best i))))
      ;; from the nearest place on, between its neighbours
      (let* ((low (cond ((plusp best) (car (svref seen (1- best)))) (closed (- (car (svref seen (1- last))) +turn+)) (t 0.0d0)))
             (top (cond ((< best last) (car (svref seen (1+ best)))) (closed (+ +turn+ (car (svref seen 1)))) (t high)))
             (at (car (svref seen best))))
        (loop repeat 40
              do (multiple-value-bind (point way) (multiple-value-call #'%profile-seen face (%profile-values face at))
                   (let* ((square (%dot-product way way)) (step (if (< square 1d-24) 0.0d0 (/ (%dot-product (%v- target point) way) square)))
                          (next (max low (min top (+ at step)))))
                     (when (< (abs (- next at)) 1d-14) (return))
                     (setf at next))))
        (if closed (mod at +turn+) at)))))

(defun %face-limits (face)
  "(values LOW HIGH): where V ends in one point of FACE, at a pole or the top of a cone, or NIL."
  (case (sface-kind face)
    (:cone (let ((slope (%cone-slope face))) (when (< 1d-12 (abs slope)) (values (/ -1 slope) (/ -1 slope)))))
    (:round (when (zerop (sface-ring face)) (values (/ +turn+ -4) (/ +turn+ 4))))
    (:turned (unless (%ring-profile-p face)
               (flet ((pole (at) (when (< (abs (first (multiple-value-call #'%profile-seen face (%profile-values face at)))) 1d-7) at)))
                 (values (pole 0.0d0) (pole +half-turn+)))))))

(defun %sface-across (face)
  "The second axis of the ellipse of a cone, or of the angles of a round face."
  (%v* (sface-ratio face) (%cross-product (sface-axis face) (sface-major face))))

;;; The line where the profile of a :SWEPT face begins, and where a :TURNED one does, is an edge that the text has and LOOPS has not: the
;;; loop goes along it twice. Both CADs write it, and draw it.

(defun %loops-without-seams (loops)
  "LOOPS without the edges that one of them goes along both ways, each cut into the loops that are left of it; what one of these edges cut
in two goes together again."
  (loop for loop in loops
        append (let ((seams (remove-if-not (lambda (edge) (< 1 (count edge loop :test '%same-redge-p))) loop)))
                 (if (or (null seams) (%point-loop-p loop))
                     (list loop)
                     (let ((parts '()) (part '()))
                       (dolist (edge loop)
                         (cond ((member edge seams :test #'eq) (when part (push (nreverse part) parts) (setf part '())))
                               ;; around a tube both edges are whole ones
                               (t (push edge part))))
                       ;; what is before the first seam goes on after the last one
                       (when part
                         (let ((first (first (last parts))))
                           (if (and first (not (member (first loop) seams :test #'eq)))
                               (setf parts (append (butlast parts) (list (append (nreverse part) first))))
                               (push (nreverse part) parts))))
                       (let ((open (remove-if (lambda (part) (< (%vlen (%v- (redge-from (first part)) (redge-to (first (last part))))) +region-gap+)) parts)))
                         (append (set-difference parts open :test #'eq)
                                 (loop while open
                                       collect (let ((chain (pop open)))
                                                 (loop for next = (find-if (lambda (part) (< (%vlen (%v- (redge-from (first part)) (redge-to (first (last chain))))) +region-gap+)) open)
                                                       while (and next (<= +region-gap+ (%vlen (%v- (redge-from (first chain)) (redge-to (first (last chain)))))))
                                                       do (setf open (remove next open :test #'eq) chain (append chain next)))
                                                 chain)))))))))

(defun %turned-face (curve base axis front)
  "The :TURNED face of the profile CURVE around AXIS through BASE, or NIL when they are in no plane, or the curve goes across the axis."
  (let ((out nil) (far 0.0d0))
    (flet ((across (point) (let ((from (%v- point base))) (%v- from (%v* (%dot-product from axis) axis)))))
      (loop for point across (scurve-points curve)
            do (let ((across (across point))) (when (< far (%vlen across)) (setf far (%vlen across) out across))))
      (when (< 1d-7 far)
        (let ((major (%vunit out)))
          (when (loop for point across (scurve-points curve)
                      always (let* ((across (across point)) (along (%dot-product across major))) (and (< -1d-6 along) (< (%vlen (%v- across (%v* along major))) (* 1d-6 (+ 1 far))))))
            (make-solid-face :kind :turned :centre base :axis axis :major major :profile curve :front front)))))))

(defun %profile-part (face from to)
  "The edge along the profile of FACE between two of its places, angles, where it lies."
  (let* ((scale (%profile-scale face)) (curve (sface-profile face)) (total (%scurve-total curve)) (from (/ from scale)) (to (/ to scale)))
    (%curve-redge (if (and (< (abs from) (* 1d-9 total)) (< (abs (- to total)) (* 1d-9 total))) curve (%scurve-part curve from to)))))

(defun %place-circle (face place from to)
  "The arc on the :TURNED FACE at PLACE of its profile between two angles; NIL on the axis."
  (destructuring-bind (far height none) (values (multiple-value-call #'%profile-seen face (%profile-values face place)))
    (declare (ignore none))
    (when (< 1d-7 far)
      (%conic-redge (%v+ (sface-centre face) (%v* height (sface-axis face))) (%v* far (sface-major face)) 1.0d0 (sface-axis face) from (min +turn+ (- to from))))))

(defun %face-seams (face)
  "(values EDGES LOOPS): the edges that the text of FACE has where its surface begins, and the loops with them; no edges when there are none."
  (let* ((loops (remove-if #'%point-loop-p (sface-loops face))) (closed (%ring-profile-p face)) (turned (eq :turned (sface-kind face))))
    (flet ((none () (return-from %face-seams (values '() (sface-loops face)))))
      (when (not (sface-profile face)) (none))
      (if (and (null loops) turned closed)
          (let ((edge (%profile-part face 0.0d0 +turn+)) (circle (or (%place-circle face 0.0d0 0.0d0 +turn+) (none))))
            (values (list edge circle)
                    (list (if (plusp (sface-front face))
                              (list circle edge (%reversed-redge circle) (%reversed-redge edge))
                              (list edge circle (%reversed-redge edge) (%reversed-redge circle))))))
          (let* ((turns (mapcar (lambda (loop) (multiple-value-list (%loop-turns face loop))) loops))
                 ;; around the tube, the seam is an arc; else a part of the profile, or a line
                 (tube (and turned closed (some (lambda (turn) (/= 0 (second turn))) turns)))
                 (belts (loop for loop in loops for turn in turns when (/= 0 (if tube (second turn) (first turn))) collect loop))
                 (rest (set-difference loops belts :test #'eq)) (ends '()))
            (multiple-value-bind (low high) (if turned (%face-limits face) (values nil nil))
              (when (or (and (not turned) (not closed)) (< 2 (length belts)) (and (null belts) (not (and turned low high)))) (none))
              ;; each end: (PLACE . LOOP), the loop going from a corner on the seam on
              (dolist (belt belts)
                (let ((at (position-if (lambda (edge)
                                         (multiple-value-bind (u v) (%face-place face (redge-from edge))
                                           (let ((x (mod (if tube v u) +turn+))) (< (min x (- +turn+ x)) 1d-6))))
                                       belt)))
                  (unless at (none))
                  (multiple-value-bind (u v) (%face-place face (redge-from (nth at belt)))
                    (push (cons (if tube (mod u +turn+) v) (append (nthcdr at belt) (subseq belt 0 at))) ends))))
              (when (= 1 (length ends)) (push (list (if (and high (or (not low) (funcall '%in-face-p face (values (%face-point face 0.0d0 high))))) high (or low (none)))) ends))
              (when (null ends) (setf ends (list (list low) (list high))))
              (destructuring-bind ((from . one) (to . two)) (sort ends #'< :key #'car)
                (let ((seam (cond (tube (%place-circle face 0.0d0 from to))
                                  (turned (%profile-part face from to))
                                  (t (%line-redge (%face-point face 0.0d0 from) (%face-point face 0.0d0 to))))))
                  (unless seam (none))
                  (values (list seam) (cons (append one (list seam) two (list (%reversed-redge seam))) (nreverse rest)))))))))))

;;; --- reading the text ---------------------------------------------------------------------------------------------

(defun %solid-lumps (data &optional curves)
  "The lumps of the solid of the groups DATA, each a list of faces, or NIL when there is in its text what is not known here, or an edge
that is a spline and CURVES is not true."
  (let* ((lines (clautolisp.drawing:acis-plain-lines (clautolisp.drawing:acis-lines data)))
         (records (coerce (or (ignore-errors (clautolisp.drawing:acis-typed-records lines)) (return-from %solid-lumps nil)) 'vector)))
    (multiple-value-bind (rows place scale) (clautolisp.drawing:acis-transform lines)
      (unless rows (return-from %solid-lumps nil))
      (let ((splines (make-hash-table))
            ;; a body that mirrors has its loops the other way round
            (mirrored (minusp (%dot-product (first rows) (%cross-product (second rows) (third rows))))))
      (labels ((bad () (return-from %solid-lumps nil))
               (record (number name)
                 (let ((record (if (< -1 number (length records)) (aref records number) (bad))))
                   (if (or (null name) (equal name (first record))) record (bad))))
               (field (record at) (cdr (nth (+ 3 at) (rest record))))
               (direction (v) (%v* scale (reduce #'%v+ (mapcar #'%v* v rows))))
               (point (p) (%v+ place (direction p)))
               (vertex (number) (field (record (field (record number "vertex") 2) "point") 0))
               (edge (coedge)
                 (let* ((edge (record (field coedge 3) "edge")) (start (field edge 1)) (end (field edge 3))
                        (backwards (equal "reversed" (field edge 6)))
                        (from (vertex (field edge 0))) (to (vertex (field edge 2)))
                        (curve (if (minusp (field edge 5)) nil (record (field edge 5) nil)))
                        (made (cond ((or (null curve) (equal "straight-curve" (first curve))) (%line-redge from to))
                                    ((equal "intcurve-curve" (first curve))
                                     (let ((key (field coedge 3)))
                                       (or (gethash key splines)
                                           (setf (gethash key splines) (%curve-redge (or (and curves (%curve-of-record curve start end backwards)) (bad)))))))
                                    ((equal "ellipse-curve" (first curve))
                                     (when backwards (rotatef start end) (setf start (- start) end (- end)))
                                     (%conic-redge (field curve 0) (field curve 2) (field curve 3) (field curve 1) start (- end start)))
                                    (t (bad)))))
                   (when (and backwards (redge-centre made)) (setf made (%reversed-redge made) (redge-turned made) nil))
                   (%mapped-redge (if (equal "reversed" (field coedge 4)) (%reversed-redge made) made) #'point #'direction)))
               (coedges (first)
                 (loop with number = first for coedge = (record number "coedge")
                       collect (edge coedge) do (setf number (field coedge 0)) until (= number first)))
               (loops (number)
                 (loop until (minusp number)
                       collect (let ((loop (record number "loop"))) (setf number (field loop 0)) (coedges (field loop 1)))))
               (profile-face (sheet outward)
                 (destructuring-bind (kind reversed spline place way low high) sheet
                   (declare (ignore low high))
                   (destructuring-bind (degree closure knots controls weights fit) (rest spline)
                     (declare (ignore fit))
                     (let* ((over (when (eq kind :ruled)
                                    (or (and curves (%scurve-of-spline degree knots way nil :closed (plusp closure))) (bad))))
                            (curve (or (and curves (%scurve-of-spline degree knots controls weights :closed (plusp closure))) (bad)))
                            (curve (%scurve-mapped (if reversed (%scurve-reversed curve) curve) #'point #'direction))
                            (axis (if (or over (eq kind :lofted)) nil (%vunit (direction way)))) (front (if (eq kind :turned) (- outward) outward)) (front (if mirrored (- front) front)))
                       (when (eq kind :lofted) (return-from profile-face (or (and curves (funcall '%lofted-face-of-sheet sheet #'point #'direction front)) (bad))))
                       (when over (return-from profile-face (%ruled-face curve (%scurve-mapped over #'point #'direction) front)))
                       (if (eq kind :swept)
                           (make-solid-face :kind :swept :centre (svref (scurve-points curve) 0) :axis axis :major (%plane-u axis) :profile curve :front front)
                           (or (%turned-face curve (point place) axis front) (bad)))))))
               (surface (record outward)
                 ;; OUTWARD is -1 when the face is the other side of its surface
                 (let ((name (first record)))
                   (flet ((of (at) (field record at)) (way (v) (%vunit (direction v))))
                     (cond
                       ((equal name "plane-surface")
                        (make-solid-face :kind :plane :centre (point (of 0)) :axis (%v* outward (way (of 1))) :major (way (of 2))))
                       ((equal name "cone-surface")
                        (let* ((rest (nthcdr 7 (rest record)))
                               (numbers (progn
                                          ;; two ranges, with a number after an F
                                          (loop repeat 2 do (when (equal "F" (cdr (pop rest))) (pop rest)))
                                          (mapcar #'cdr rest)))
                               (sine (first numbers)) (cosine (second numbers))
                               (major (direction (of 2))) (axis (way (of 1))))
                          (make-solid-face :kind :cone :centre (point (of 0)) :axis axis :major major :ratio (of 3)
                                           :sine (* outward sine) :cosine (* outward cosine))))
                       ((equal name "sphere-surface")
                        (make-solid-face :kind :round :centre (point (of 0)) :radius (* outward scale (of 1)) :major (way (of 2))
                                         :axis (way (of 3))))
                       ((equal name "torus-surface")
                        (make-solid-face :kind :round :centre (point (of 0)) :axis (way (of 1)) :ring (* scale (of 2))
                                         :radius (* outward scale (of 3)) :major (way (of 4))))
                       ((equal name "spline-surface")
                        (profile-face (of 1) (if (equal "reversed" (of 0)) (- outward) outward)))
                       (t (bad))))))
               (faces (number)
                 (loop until (minusp number)
                       collect (let* ((record (record number "face"))
                                      (face (surface (record (field record 4) nil) (if (equal "reversed" (field record 5)) -1 1))))
                                 (setf (sface-loops face) (loops (field record 1)) number (field record 0))
                                 (when (sface-profile face)
                                   ;; inside, it is around like a cylinder; the text has a line where the profile begins
                                   (setf (sface-loops face) (%loops-without-seams (sface-loops face))))
                                 face)))
               (shells (number)
                 (loop until (minusp number)
                       append (let ((shell (record number "shell")))
                                (unless (minusp (field shell 1)) (bad))
                                (setf number (field shell 0))
                                (faces (field shell 2)))))
               (lumps (number)
                 (loop until (minusp number)
                       collect (let ((lump (record number "lump"))) (setf number (field lump 0)) (shells (field lump 1))))))
        (let ((lumps (ignore-errors (lumps (field (or (find "body" records :key #'first :test #'equal) (bad)) 0)))))
          (when mirrored
            (dolist (face (reduce #'append lumps))
              (setf (sface-loops face) (mapcar #'%reversed-loop (sface-loops face)))))
          (remove nil lumps)))))))

(defun %solid-faces (data &optional curves) (reduce #'append (%solid-lumps data curves)))

(defun %solid-p (entity) (eq :3dsolid (entity-handle-kind entity)))

;;; --- moving it ----------------------------------------------------------------------------------------------------

(defun %moved-body (data motion)
  "The groups DATA of a solid, a body or a surface after MOTION: only the transform of its text changes."
  (let* ((lines (clautolisp.drawing:acis-plain-lines (clautolisp.drawing:acis-lines data)))
         (scale (motion-scale motion)))
    (multiple-value-bind (rows place own) (clautolisp.drawing:acis-transform lines)
      (or (when (and rows (plusp scale)
                     (every (lambda (row) (< (abs (- 1 (/ (%vlen (%move-vector motion row)) scale))) 1d-9)) *identity-rows*))
            (let ((new (clautolisp.drawing:acis-with-transform
                        lines (mapcar (lambda (row) (%tidy (%v* (/ scale) (%move-vector motion row)))) rows)
                        (%move-point motion place) (* own scale))))
              (and new (clautolisp.drawing:with-acis-lines data new))))
          data))))

;;; --- its numbers --------------------------------------------------------------------------------------------------
;;;
;;; The integrals over the volume are ones over the faces, and those over a round face ones around it: of 1, the coordinates
;;; and their products, times the distance of the plane that touches the face from the origin.

(defun %face-place (face point)
  "(values U V A B ACROSS): the coordinates of POINT on a FACE that is not a plane. U is the angle around its axis, V the height
or, on a round one, the angle on its tube."
  (case (sface-kind face)
    (:swept (let* ((at (%place-on-profile face (%profile-seen face point '(0.0d0 0.0d0 0.0d0)))) (height (%dot-product (sface-axis face) (%v- point (%profile-values face at)))))
              (return-from %face-place (values at height 0.0d0 0.0d0 1.0d0 height))))
    (:lofted (multiple-value-bind (u v) (funcall '%lofted-place face point) (return-from %face-place (values u v 0.0d0 0.0d0 1.0d0 v))))
    (:ruled (multiple-value-bind (u v) (%ruled-place face point) (return-from %face-place (values u v 0.0d0 0.0d0 1.0d0 v))))
    (:turned (let* ((out (%v- point (sface-centre face))) (axis (sface-axis face)) (height (%dot-product out axis))
                    (a (%dot-product out (sface-major face))) (b (%dot-product out (%sface-across face))) (across (sqrt (+ (* a a) (* b b)))))
               (return-from %face-place
                 (values (if (< across 1d-12) 0.0d0 (atan b a)) (%place-on-profile face (list across height 0.0d0)) a b across height)))))
  (let* ((major (sface-major face)) (minor (%sface-across face)) (out (%v- point (sface-centre face)))
         (a (/ (%dot-product out major) (%dot-product major major))) (b (/ (%dot-product out minor) (%dot-product minor minor)))
         (height (%dot-product out (sface-axis face))) (across (sqrt (+ (* a a) (* b b)))))
    (values (if (< across 1d-12) 0.0d0 (atan b a))
            (if (eq :cone (sface-kind face)) height (atan height (- across (sface-ring face))))
            a b across height)))

(defun %face-way (face point way)
  "(values DU DV): how the coordinates of %FACE-PLACE change along WAY at POINT."
  (when (sface-profile face)
    (return-from %face-way
      (multiple-value-bind (u v) (%face-place face point)
        (multiple-value-bind (at along-u along-v) (%face-point face u v)
          (declare (ignore at))
          (let* ((uu (%dot-product along-u along-u)) (vv (%dot-product along-v along-v)) (uv (%dot-product along-u along-v))
                 (wu (%dot-product way along-u)) (wv (%dot-product way along-v)) (size (- (* uu vv) (* uv uv))))
            (cond ((< size (* 1d-18 (max 1d-300 (* vv vv)))) (values 0.0d0 (/ wv (max 1d-300 vv))))
                  (t (values (/ (- (* wu vv) (* wv uv)) size) (/ (- (* wv uu) (* wu uv)) size)))))))))
  (multiple-value-bind (u v a b across height) (%face-place face point)
    (declare (ignore u v))
    (if (< across 1d-12)
        (values 0.0d0 (if (eq :cone (sface-kind face)) (%dot-product way (sface-axis face)) 0.0d0))
        (let* ((major (sface-major face)) (minor (%sface-across face)) (axis (sface-axis face))
               (da (/ (%dot-product way major) (%dot-product major major))) (db (/ (%dot-product way minor) (%dot-product minor minor)))
               (rise (%dot-product way axis)) (du (/ (- (* a db) (* b da)) (* across across))))
          (values du (if (eq :cone (sface-kind face))
                         rise
                         (/ (- (* (- across (sface-ring face)) rise) (* height (/ (+ (* a da) (* b db)) across)))
                            (* (sface-radius face) (sface-radius face)))))))))

(defun %cone-slope (face)
  "How much the size of the ellipse of a cone grows, in parts of it, for a height of 1."
  (/ (sface-sine face) (sface-cosine face) (%vlen (sface-major face))))

(defun %face-point (face u v)
  "(values POINT ALONG-U ALONG-V) at the coordinates of %FACE-PLACE."
  (case (sface-kind face)
    (:swept (return-from %face-point
              (multiple-value-bind (point way) (%profile-values face u) (values (%v+ point (%v* v (sface-axis face))) way (sface-axis face)))))
    (:lofted (return-from %face-point (funcall '%lofted-values face u v)))
    (:ruled (return-from %face-point
              (multiple-value-bind (a a-way b b-way) (%ruled-values face u)
                (let ((up (%v- b a))) (values (%v+ a (%v* v up)) (%v+ (%v* (- 1 v) a-way) (%v* v b-way)) up)))))
    (:turned (return-from %face-point
               (destructuring-bind ((far height none) (far-way height-way zero))
                   (multiple-value-list (multiple-value-call #'%profile-seen face (%profile-values face v)))
                 (declare (ignore none zero))
                 (let* ((major (sface-major face)) (minor (%sface-across face)) (axis (sface-axis face)) (c (cos u)) (s (sin u))
                        (out (%v+ (%v* c major) (%v* s minor))))
                   (values (%v+ (sface-centre face) (%v+ (%v* far out) (%v* height axis))) (%v* far (%v- (%v* c minor) (%v* s major)))
                           (%v+ (%v* far-way out) (%v* height-way axis))))))))
  (let* ((major (sface-major face)) (minor (%sface-across face)) (axis (sface-axis face)) (c (cos u)) (s (sin u))
         (out (%v+ (%v* c major) (%v* s minor))) (turn (%v- (%v* c minor) (%v* s major))))
    (if (eq :cone (sface-kind face))
        (let* ((slope (%cone-slope face)) (size (+ 1 (* v slope))))
          (values (%v+ (sface-centre face) (%v+ (%v* size out) (%v* v axis))) (%v* size turn) (%v+ axis (%v* slope out))))
        (let* ((radius (abs (sface-radius face))) (across (+ (sface-ring face) (* radius (cos v)))))
          (values (%v+ (sface-centre face) (%v+ (%v* across out) (%v* (* radius (sin v)) axis)))
                  (%v* across turn) (%v- (%v* (* radius (cos v)) axis) (%v* (* radius (sin v)) out)))))))

(defun %map-places (function from to step)
  "Call FUNCTION with places between FROM and TO, and their weights."
  (let* ((length (- to from)) (panels (max 1 (ceiling (abs length) step))) (part (/ length panels)))
    (dotimes (panel panels)
      (loop for (place . weight) in *gauss-places*
            do (dolist (side '(-1 1))
                 (funcall function (+ from (* part (+ panel 1/2 (/ (* side place) 2)))) (/ (* weight part) 2)))))))

(defun %terms (point)
  (destructuring-bind (x y z) point (list 1.0d0 x y z (* x x) (* y y) (* z z) (* x y) (* y z) (* z x))))

(defparameter *no-terms* (make-list 10 :initial-element 0.0d0))

(defun %plane-face-integrals (face origin)
  "The integrals of %TERMS from ORIGIN on over a plane FACE, times its distance."
  (let* ((axes (%plane-axes (sface-axis face))) (start (redge-from (first (first (sface-loops face)))))
         (base (%v- start origin)) (distance (%dot-product base (sface-axis face)))
         (sums (reduce (lambda (a b) (mapcar #'+ a b)) (mapcar (lambda (loop) (%loop-integrals loop axes start)) (sface-loops face)))))
    (destructuring-bind (one x y xx yy xy) sums
      (destructuring-bind (u v w) axes
        (declare (ignore w))
        (flet ((product (i j)
                 (let ((a (nth i base)) (b (nth j base)) (ui (nth i u)) (uj (nth j u)) (vi (nth i v)) (vj (nth j v)))
                   (+ (* a b one) (* a (+ (* uj x) (* vj y))) (* b (+ (* ui x) (* vi y)))
                      (* ui uj xx) (* vi vj yy) (* xy (+ (* ui vj) (* vi uj)))))))
          (mapcar (lambda (term) (* distance term))
                  (append (list one) (loop for i below 3 collect (+ (* one (nth i base)) (* x (nth i u)) (* y (nth i v))))
                          (list (product 0 0) (product 1 1) (product 2 2) (product 0 1) (product 1 2) (product 2 0)))))))))

(defun %loop-turns (face loop)
  "(values TURNS RISES): how often LOOP goes around the axis of FACE, and around its tube."
  (let ((u 0.0d0) (v 0.0d0))
    (dolist (edge loop)
      (%map-redge-places (lambda (point way weight)
                           (multiple-value-bind (du dv) (%face-way face point way) (incf u (* weight du)) (incf v (* weight dv))))
                         edge))
    (values (round u +turn+) (round v +turn+))))

(defun %past (angle start) "ANGLE within a turn after START." (+ start (mod (- angle start) +turn+)))

(defun %ball-with-free-poles (face)
  "The FACE of a sphere with its axis where it is far from all edges: every axis is as good as another."
  (let ((edges (reduce #'append (remove-if #'%point-loop-p (sface-loops face)))) (best nil) (most -1) (radius (abs (sface-radius face))))
    (if (null edges)
        face
        (dolist (way '((0.0d0 0.0d0 1.0d0) (1.0d0 0.0d0 0.0d0) (0.0d0 1.0d0 0.0d0) (0.48d0 0.6d0 0.64d0) (-0.48d0 0.64d0 0.6d0) (0.64d0 -0.6d0 0.48d0)
                       (0.6d0 0.48d0 -0.64d0) (0.8d0 0.6d0 0.0d0) (0.0d0 0.8d0 0.6d0) (0.6d0 0.0d0 0.8d0) (0.8d0 -0.6d0 0.0d0) (0.0d0 0.8d0 -0.6d0) (-0.6d0 0.0d0 0.8d0))
                     (let ((new (copy-solid-face face)))
                       (setf (sface-axis new) best (sface-major new) (%plane-u best))
                       new))
          (let ((free (loop for pole in (list (%v+ (sface-centre face) (%v* radius way)) (%v- (sface-centre face) (%v* radius way)))
                            minimize (loop for edge in edges minimize (nth-value 1 (funcall '%nearest-part edge pole))))))
            ;; one that is good enough stays
            (when (< (* 1.2d0 most) free) (setf most free best way)))))))

(defun %edge-in-step (face edge)
  "EDGE of a :RULED or :LOFTED FACE in parts, cut where the profile has its nodes: between them alone the surface is smooth, and the edge may be another
curve than those of the surface."
  (let* ((scale (%profile-scale face)) (closed (%ring-profile-p face))
         (nodes (loop for place across (scurve-places (sface-profile face)) collect (* scale place)))
         (places (if (redge-curve edge)
                     (let ((curve (redge-curve edge)))
                       (loop with total = (%scurve-total curve) for (a b) on (coerce (scurve-places curve) 'list)
                             collect (/ a total) when b collect (/ (+ a b) 2 total)))
                     (loop for i to 16 collect (/ i 16.0d0))))
         (cuts '()))
    (flet ((place (at beside) (let ((u (values (%face-place face (%redge-at edge at))))) (if (and closed beside) (%past u (- beside +half-turn+)) u))))
      (loop with last-at = (first places) with last = (place last-at nil) for at in (rest places)
            do (let ((u (place at last)))
                 (dolist (turn (if closed '(-1 0 1) '(0)))
                   (dolist (node nodes)
                     (let ((goal (+ node (* turn +turn+))))
                       (when (and (< (abs (- u last)) 1) (< (+ (min u last) 1d-9) goal (- (max u last) 1d-9)))
                         (let ((low last-at) (high at) (up (< last u)))
                           (loop repeat 45 do (let ((middle (/ (+ low high) 2))) (if (eq up (< (place middle last) goal)) (setf low middle) (setf high middle))))
                           (push (/ (+ low high) 2) cuts))))))
                 (setf last-at at last u))))
    (setf cuts (remove-if-not (lambda (at) (< 1d-7 at (- 1 1d-7))) (sort cuts #'<)))
    (if cuts
        (loop for (a b) on (append (list 0.0d0) cuts (list 1.0d0)) while b when (< (+ a 1d-9) b) collect (%redge-part edge a b))
        (list edge))))

(defvar *only-area* nil "True where %CURVED-FACE-INTEGRALS goes over the face itself: the first of its sums is the area then.")

(defun %curved-face-integrals (face origin)
  "The integrals of %TERMS over a FACE that is not a plane, times the distance of the plane that touches it."
  (let* ((face (if (and (eq :round (sface-kind face)) (zerop (sface-ring face))) (%ball-with-free-poles face) face)) (loops (remove-if #'%point-loop-p (sface-loops face)))
         (loops (if (member (sface-kind face) '(:ruled :lofted)) (loop for loop in loops collect (loop for edge in loop append (%edge-in-step face edge))) loops)) (cone (eq :cone (sface-kind face)))
         (ring-p (%ring-face-p face)) (sums *no-terms*) (turned (member (sface-kind face) '(:turned :lofted)))
         (low nil) (high nil) (sphere (progn (multiple-value-setq (low high) (%face-limits face)) (and (not cone) low high)))
         (outward (%face-outward face))
         (turns (mapcar (lambda (loop) (multiple-value-list (%loop-turns face loop))) loops))
         (across (and ring-p (some (lambda (turn) (/= 0 (second turn))) turns)))
         ;; a profile is smooth only between its nodes
         (nodes (if (eq :lofted (sface-kind face)) (map 'list #'first (sface-over face)) (when turned (let ((scale (%profile-scale face))) (map 'list (lambda (place) (* scale place)) (scurve-places (sface-profile face))))))))
    (labels ((value (u v)
               (multiple-value-bind (point pu pv) (%face-point face u v)
                 (let* ((point (%v- point origin)) (weight (if *only-area* (%vlen (%cross-product pu pv)) (%dot-product point (%cross-product pu pv)))))
                   (mapcar (lambda (term) (* weight term)) (%terms point)))))
             (add (weight terms) (setf sums (mapcar (lambda (sum term) (+ sum (* weight term))) sums terms)))
             (inner (function from to step)
               (let ((sum *no-terms*))
                 (%map-places (lambda (at weight) (setf sum (mapcar (lambda (a b) (+ a (* weight b))) sum (funcall function at))))
                              from to step)
                 sum))
             (up (u from to)
               (cond ((and turned (< to from)) (mapcar #'- (up u to from)))
                     (turned
                      (let ((sum *no-terms*) (places (append (loop for turn in (if ring-p '(-1 0 1) '(0))
                                                                   append (loop for node in (if ring-p (butlast nodes) nodes) collect (+ node (* turn +turn+))))
                                                             nil)))
                        (loop for (a b) on (append (list from) (remove-if-not (lambda (place) (< (+ from 1d-12) place (- to 1d-12))) places) (list to)) while b
                              do (setf sum (mapcar #'+ sum (inner (lambda (v) (value u v)) a b 1d99))))
                        sum))
                     (t (inner (lambda (v) (value u v)) from to (if (or cone (not (eq :round (sface-kind face)))) 1d99 (/ +turn+ 8))))))
             (around (v from to) (inner (lambda (u) (value u v)) from to (/ +turn+ 8)))
             (ring (v from turns)
               ;; a whole turn at V that no edge is on
               (%map-places (lambda (u weight) (add (* -1 turns weight) (up u from v))) 0.0d0 +turn+ (/ +turn+ 8))))
      (cond
        ((null loops)
         (if sphere
             (ring high low (- outward))
             (when ring-p (ring +turn+ 0.0d0 (- outward)))))
        (ring-p
         ;; a ring: along each loop both angles go on without a jump. Of those around the axis, or around the tube, the face is after the
         ;; one that has it at its left, so the others are lifted to come after that one.
         (let* ((belt-p (lambda (turn) (/= 0 (if across (second turn) (first turn)))))
                (base (loop for loop in loops for turn in turns when (plusp (* outward (if across (- (second turn)) (first turn)))) return loop))
                (samples (when base (%face-samples face base))) (encloses nil))
           (flet ((lifted (u v)
                    (flet ((nearest (part at) (loop with best = nil with least = nil for sample in samples
                                                    for far = (abs (- (%past (- (nth part sample) at) (- +half-turn+)) 0)) when (or (null least) (< far least)) do (setf best sample least far)
                                                    finally (return best))))
                      (if across
                          (values (%past u (- (first (nearest 1 v)) 1d-9)) v)
                          (values u (%past v (- (second (nearest 0 u)) 1d-9)))))))
             (dolist (loop loops)
               (multiple-value-bind (last-u last-v) (%face-place face (redge-from (first loop)))
                 (let ((turn (nth (position loop loops :test #'eq) turns)) (area 0.0d0))
                   (when (funcall belt-p turn) (if (eq loop base) (setf last-u (first (first samples)) last-v (second (first samples)))
                                                   (when base (multiple-value-setq (last-u last-v) (lifted last-u last-v)))))
                   (dolist (edge loop)
                     (%map-redge-places (lambda (point way weight)
                                          (multiple-value-bind (u v) (%face-place face point)
                                            (setf last-u (%past u (- last-u +half-turn+)) last-v (%past v (- last-v +half-turn+)))
                                            (multiple-value-bind (du dv) (%face-way face point way)
                                              (decf area (* weight du last-v))
                                              (if across
                                                  (unless (< (abs dv) 1d-12) (add (* weight dv) (around last-v 0.0d0 last-u)))
                                                  (unless (< (abs du) 1d-12) (add (* -1 weight du) (up last-u 0.0d0 last-v)))))))
                                        edge))
                   (when (plusp (* outward area)) (setf encloses t))))))
           ;; holes only: all of the ring but them
           (unless (or base encloses) (ring +turn+ 0.0d0 (- outward)))))
        (t
         (let* ((slope (if cone (%cone-slope face) 0.0d0))
                (start (cond ((and cone (< 1d-12 (abs slope))) (/ -1 slope)) (low low) (high high)
                             ;; no edge is at the tip of sides that go to a point, which counts nothing from there
                             ((and (eq :lofted (sface-kind face)) (funcall '%tip-p face t)) 1.0d0)
                             (t 0.0d0)))
                (pole-seen nil))
           (dolist (loop loops)
             (progn
               ;; at the upper pole the loop turns on the spot, with the face at its left
               (when sphere
                 (loop with pole = (values (%face-point face 0.0d0 high))
                       for (edge . more) on loop for next = (or (first more) (first loop))
                       when (< (%vlen (%v- (redge-to edge) pole)) 1d-7)
                         do (flet ((angle (at edge) (values (%face-place face (%redge-at edge at)))))
                              (let* ((from (angle (- 1 1d-4) edge)) (turn (- (* outward (mod (* outward (- from (angle 1d-4 next))) +turn+)))))
                                (setf pole-seen t)
                                (%map-places (lambda (u weight) (add (* -1 weight) (up u start high))) from (+ from turn) (/ +turn+ 8))))))
               (dolist (edge loop)
                 (%map-redge-places (lambda (point way weight)
                                      (multiple-value-bind (u v) (%face-place face point)
                                        (let ((du (%face-way face point way)))
                                          (unless (< (abs du) 1d-12) (add (* -1 weight du) (up u start v))))))
                                    edge))))
           ;; the upper pole is in the face, away from all edges
           (when (and sphere (not pole-seen) (funcall '%in-face-p face (%face-point face 0.0d0 high))) (ring high start (- outward)))))))
    sums))

(defun %area-of-faces (faces)
  (loop for face in faces
        sum (abs (if (eq :plane (sface-kind face))
                     (let ((axes (%plane-axes (sface-axis face))) (start (redge-from (first (first (sface-loops face))))))
                       (loop for loop in (sface-loops face) sum (first (%loop-integrals loop axes start))))
                     (let ((*only-area* t)) (first (%curved-face-integrals face (sface-centre face))))))))

(defstruct (solid-numbers (:conc-name snumbers-))
  "VOLUME, CENTROID, and SECOND, a function of two axes: the integral of the product of the coordinates."
  volume centroid second)

(defun %numbers-of-solid (faces &key (point #'identity) (vector #'identity))
  "The numbers of the solid of FACES in the coordinates that POINT and VECTOR turn those of the world into."
  (let* ((points (mapcan #'%sface-box-points (copy-list faces))) (box (%box-of-points points))
         (origin (%v* 1/2 (%v+ (first box) (second box))))
         (sums (reduce (lambda (a b) (mapcar #'+ a b))
                       (mapcar (lambda (face) (if (eq :plane (sface-kind face))
                                                  (%plane-face-integrals face origin)
                                                  (%curved-face-integrals face origin)))
                               faces)))
         (volume (/ (first sums) 3)))
    (when (< (abs volume) 1d-300) (return-from %numbers-of-solid nil))
    (destructuring-bind (x y z) (mapcar (lambda (sum) (/ sum 4 volume)) (subseq sums 1 4))
      (destructuring-bind (xx yy zz xy yz zx) (mapcar (lambda (sum) (/ sum 5)) (subseq sums 4))
        (let* ((matrix (list (list (- xx (* volume x x)) (- xy (* volume x y)) (- zx (* volume z x)))
                             (list (- xy (* volume x y)) (- yy (* volume y y)) (- yz (* volume y z)))
                             (list (- zx (* volume z x)) (- yz (* volume y z)) (- zz (* volume z z)))))
               (turned (mapcar vector *identity-rows*)) (centroid (funcall point (%v+ origin (list x y z)))))
          (make-solid-numbers
           :volume volume :centroid centroid
           :second (lambda (i j &optional about-centroid)
                     (+ (loop for a below 3 sum (loop for b below 3 sum (* (nth i (nth a turned)) (nth j (nth b turned)) (nth b (nth a matrix)))))
                        (if about-centroid 0 (* volume (nth i centroid) (nth j centroid)))))))))))

(defun %moments-of-solid (numbers)
  "(values MOMENTS PRODUCTS RADII) about the axes: X Y Z, and the integrals of xy yz zx."
  (flet ((of (i j) (funcall (snumbers-second numbers) i j)))
    (let ((moments (list (+ (of 1 1) (of 2 2)) (+ (of 0 0) (of 2 2)) (+ (of 0 0) (of 1 1)))))
      (values moments (list (of 0 1) (of 1 2) (of 2 0))
              (mapcar (lambda (moment) (sqrt (abs (/ moment (snumbers-volume numbers))))) moments)))))

(defun %principal-axes-of-solid (numbers)
  "((MOMENT DIRECTION) ...) about the centroid, each the one nearest to X, Y, Z."
  (flet ((of (i j) (funcall (snumbers-second numbers) i j t)))
    (let* ((trace (+ (of 0 0) (of 1 1) (of 2 2)))
           (m (make-array '(3 3))) (d (make-array '(3 3) :initial-element 0.0d0)))
      (dotimes (i 3) (setf (aref d i i) 1.0d0) (dotimes (j 3) (setf (aref m i j) (- (if (= i j) trace 0) (of i j)))))
      ;; turns that make one pair 0 after the other; none is more than an eighth, and that one goes to the right
      (loop repeat 40
            do (loop for (p q) in '((0 1) (1 2) (0 2))
                     do (let ((off (aref m p q)))
                          (unless (< (abs off) (* 1d-13 (max 1d-300 (abs trace))))
                            (let* ((theta (/ (- (aref m q q) (aref m p p)) (* 2 off)))
                                   (tangent (/ (if (< theta 1d-9) -1 1) (+ (abs theta) (sqrt (+ 1 (* theta theta))))))
                                   (c (/ (sqrt (+ 1 (* tangent tangent))))) (s (* tangent c)))
                              (dotimes (k 3) (let ((a (aref m k p)) (b (aref m k q)))
                                               (setf (aref m k p) (- (* c a) (* s b)) (aref m k q) (+ (* s a) (* c b)))))
                              (dotimes (k 3) (let ((a (aref m p k)) (b (aref m q k)))
                                               (setf (aref m p k) (- (* c a) (* s b)) (aref m q k) (+ (* s a) (* c b)))))
                              (dotimes (k 3) (let ((a (aref d k p)) (b (aref d k q)))
                                               (setf (aref d k p) (- (* c a) (* s b)) (aref d k q) (+ (* s a) (* c b))))))))))
      (loop for i below 3 collect (list (aref m i i) (loop for k below 3 collect (aref d k i)))))))

;;; --- where it is --------------------------------------------------------------------------------------------------

(defun %face-samples (face loop)
  "Points of LOOP in the coordinates of a FACE that is not a plane, each near to the one before."
  (let ((samples '()))
    (dolist (edge loop (nreverse samples))
      (let ((count (cond ((redge-centre edge) (max 4 (ceiling (redge-sweep edge) (/ +turn+ 64)))) ((redge-curve edge) 64) (t 1))))
        (loop for i to count
              do (let* ((point (%redge-at edge (/ i count))) (last (first samples)))
                   (multiple-value-bind (u v a b across) (%face-place face point)
                     (declare (ignore a b))
                     (cond ((and last (< across 1d-9)) (setf u (first last)))
                           (last (setf u (%past u (- (first last) +half-turn+)))))
                     (when (and last (or (eq :round (sface-kind face)) (%ring-face-p face)))
                       (setf v (%past v (- (second last) +half-turn+))))
                     (push (list u v) samples))))))))

(defun %sample-crossings (samples at part)
  "((WHERE . WAY) ...): the places of the other coordinate where the line of SAMPLES has the coordinate PART, 0 or 1, equal to AT
or whole turns from it; WAY is 1 where that one grows."
  (loop for (one two) on samples
        while two
        append (let* ((a (nth part one)) (b (nth part two)))
                 (unless (= a b)
                   (loop for turn from (ceiling (- (min a b) at) +turn+)
                         for place = (+ at (* turn +turn+))
                         while (< place (max a b))
                         collect (cons (let ((k (/ (- place a) (- b a))) (c (nth (- 1 part) one)) (d (nth (- 1 part) two))) (+ c (* k (- d c))))
                                         (if (< a b) 1 -1)))))))

(defun %face-spans (face at part)
  "((FROM TO) ...): where the line of the coordinate PART = AT, U for 0 and V for 1, is in FACE."
  (let* ((ring (%ring-face-p face)) (low nil) (high nil)
         (sphere (progn (multiple-value-setq (low high) (%face-limits face)) (and low high (not (eq :cone (sface-kind face))))))
         (loops (remove-if #'%point-loop-p (sface-loops face)))
         (outward (%face-outward face))
         ;; what is in the face is above a line that goes to the right, and left of one that goes up
         (enters (if (= part 0) outward (- outward)))
         (found (loop for loop in loops append (%sample-crossings (%face-samples face loop) at part)))
         (circular (if (= part 1) (or (not (member (sface-kind face) '(:swept :ruled :lofted))) (%ring-profile-p face)) ring)))
    (when circular (setf found (mapcar (lambda (crossing) (cons (mod (car crossing) +turn+) (cdr crossing))) found)))
    (setf found (sort (remove-duplicates found :test (lambda (a b) (and (eql (cdr a) (cdr b)) (< (abs (- (car a) (car b))) 1d-9)))) #'<
                      :key #'car))
    (cond
      ((null found)
       ;; all of it or nothing: between the ends that a loop around the axis has
       (cond ((and (null loops) circular) (list (list 0.0d0 +turn+)))
             ((and (null loops) sphere) (list (list low high)))
             ((and sphere loops (= part 0))
              (when (funcall '%in-face-p face (%face-point face at (/ (+ low high) 2))) (list (list low high))))
             ((and circular (= part 1) loops
                   (let ((spans (%face-spans face (first (first (%face-samples face (first loops)))) 0)))
                     (loop for (from to) in spans thereis (or (<= from at to) (<= from (+ at +turn+) to) (<= from (- at +turn+) to)))))
              (list (list 0.0d0 +turn+)))))
      (circular
       (let ((first (position enters found :key #'cdr)))
         (when first
           (let ((ring (append (nthcdr first found)
                               (mapcar (lambda (crossing) (cons (+ +turn+ (car crossing)) (cdr crossing))) (subseq found 0 first)))))
             (loop for ((from . way) (to)) on ring by #'cddr
                   when (and to (= way enters)) collect (list from to))))))
      (t
       (let ((low (and (= part 0) low)) (high (and (= part 0) high)))
         (when (and low (/= enters (cdr (first found)))) (push (cons low enters) found))
         (when (and high (= enters (cdr (first (last found))))) (setf found (append found (list (cons high (- enters))))))
         (loop for ((from . way) (to)) on found by #'cddr
               when (and to (= way enters)) collect (list from to)))))))

(defun %sface-box-points (face)
  "Points whose box is that of FACE."
  (append (mapcan (lambda (loop) (mapcan #'%redge-box-points loop)) (copy-list (sface-loops face)))
          (when (eq :lofted (sface-kind face)) (funcall '%lofted-far-points face))
          (when (eq :turned (sface-kind face))
            (loop for place in (multiple-value-list (%face-limits face))
                  when place append (let ((pole (values (%face-point face 0.0d0 place)))) (when (or (null (sface-loops face)) (funcall '%in-face-p face pole)) (list pole)))))
          (when (eq :turned (sface-kind face))
            ;; where the profile turns back along an axis, with the angle where the circle does
            (loop for way in (append *identity-rows* (mapcar (lambda (row) (%v* -1 row)) *identity-rows*))
                  append (let* ((axis (sface-axis face)) (rise (%dot-product way axis)) (flat (%v- way (%v* rise axis))) (wide (%vlen flat))
                                (angle (if (< wide 1d-9) 0.0d0 (atan (%dot-product flat (%sface-across face)) (%dot-product flat (sface-major face)))))
                                (count (* 4 (%scurve-count (sface-profile face)))) (step (/ (if (%ring-profile-p face) +turn+ +half-turn+) count)))
                           (flet ((slope (at)
                                    (let ((way (nth-value 1 (multiple-value-call #'%profile-seen face (%profile-values face at)))))
                                      (+ (* wide (first way)) (* rise (second way))))))
                             (loop for i below count for from = (* i step) for to = (* (1+ i) step)
                                   when (and (<= 0 (slope from)) (<= (slope to) 0))
                                     append (let* ((low from) (high to))
                                              (loop repeat 40 for middle = (/ (+ low high) 2) do (if (plusp (slope middle)) (setf low middle) (setf high middle)))
                                              (let ((point (values (%face-point face angle low))))
                                                (when (or (null (sface-loops face)) (funcall '%in-face-p face point)) (list point)))))))))
          (when (eq :round (sface-kind face))
            ;; where it is farthest along each axis; a cone is farthest at an edge
            (loop for way in (append *identity-rows* (mapcar (lambda (row) (%v* -1 row)) *identity-rows*))
                  append (let* ((axis (sface-axis face)) (rise (%dot-product way axis)) (flat (%v- way (%v* rise axis)))
                                (out (if (< (%vlen flat) 1d-9) (sface-major face) (%vunit flat)))
                                (point (%v+ (sface-centre face)
                                            (%v+ (%v* (sface-ring face) out) (%v* (abs (sface-radius face)) way)))))
                           (when (or (null (sface-loops face)) (funcall '%in-face-p face point)) (list point)))))))

(defun %solid-box-points (entity) (mapcan #'%sface-box-points (%solid-faces (entity-handle-data entity) t)))

(defun %isoline-places (face part count)
  "The values of the coordinate PART, 0 or 1, of FACE where lines are drawn on it, COUNT of them for a whole turn: from 0 on when
the face goes all around, else as many as belong to its part of the turn, at equal distances between its ends."
  (let* ((places (loop for loop in (remove-if #'%point-loop-p (sface-loops face))
                       append (mapcar (lambda (sample) (nth part sample)) (%face-samples face loop))))
         (low (if places (reduce #'min places) 0)) (range (if places (- (reduce #'max places) low) +turn+)))
    (if (or (< (- +turn+ 1d-6) range) (< range 1d-6)
            ;; the loops are around holes only
            (%face-spans face (- low (min 1d-3 (/ (- +turn+ range) 2))) part))
        (loop for i below count collect (/ (* i +turn+) count))
        ;; measured on AutoCAD 2022: a half is dropped, and there is always one
        (let ((inside (if (plusp count) (max 1 (ceiling (- (/ (* count range) +turn+) 0.5d0 1d-6))) 0)))
          (loop for i from 1 to inside collect (+ low (/ (* i range) (1+ inside))))))))

(defun %solid-line-edges (host data)
  "The edges of the solid of DATA, and the ISOLINES on its round faces."
  (let ((count (max 0 (round (%num (%sysvar-value host "ISOLINES" 4))))) (lines '()) (done '()))
    (labels ((add (edge)
               (let ((middle (%redge-at edge 1/2)))
                 (unless (loop for (from to at) in done
                               thereis (and (< (%vlen (%v- at middle)) 1d-7)
                                            (or (< (+ (%vlen (%v- from (redge-from edge))) (%vlen (%v- to (redge-to edge)))) 1d-7)
                                                (< (+ (%vlen (%v- to (redge-from edge))) (%vlen (%v- from (redge-to edge)))) 1d-7))))
                   (push (list (redge-from edge) (redge-to edge) middle) done)
                   (push edge lines))))
             (arc (centre major axis from to) (add (%conic-redge centre major 1.0d0 axis from (min +turn+ (- to from))))))
      (dolist (face (let ((faces (%solid-faces data t))) (dolist (face (funcall '%faces-with-seams faces)) (when (sface-profile face) (dolist (loop (sface-loops face)) (mapc #'add loop)))) faces)
                    (nreverse lines))
        (dolist (loop (sface-loops face)) (unless (%point-loop-p loop) (mapc #'add loop)))
        (case (sface-kind face)
          (:cone (dolist (u (%isoline-places face 0 count))
                   (progn
                     (loop for (from to) in (%face-spans face u 0)
                           do (add (%line-redge (%face-point face u from) (%face-point face u to)))))))
          ((:swept :ruled) (dolist (u (%isoline-places face 0 count))
                    (loop for (from to) in (%face-spans face u 0) do (add (%line-redge (%face-point face u from) (%face-point face u to))))))
          (:lofted (dolist (u (%isoline-places face 0 count))
                     (loop for (from to) in (%face-spans face u 0) do (add (funcall '%straightened (funcall '%lofted-line face u from to))))))
          (:turned
           (dolist (u (%isoline-places face 0 count))
             (let ((motion (%rotation (sface-centre face) (sface-axis face) u)))
               (loop for (from to) in (%face-spans face u 0)
                     do (add (%mapped-redge (%profile-part face from to) (lambda (p) (%move-point motion p)) (lambda (v) (%move-vector motion v)))))))
           (dolist (v (%isoline-places face 1 count))
             (loop for (from to) in (%face-spans face v 1) do (let ((arc (%place-circle face v from to))) (when arc (add arc))))))
          (:round
           (let* ((sphere (zerop (sface-ring face))) (radius (abs (sface-radius face))) (axis (sface-axis face)))
             (dolist (u (%isoline-places face 0 count))
               (let* ((out (%v+ (%v* (cos u) (sface-major face)) (%v* (sin u) (%sface-across face)))))
                 (loop for (from to) in (%face-spans face u 0)
                       do (arc (%v+ (sface-centre face) (%v* (sface-ring face) out)) (%v* radius out) (%cross-product out axis) from to))))
             (loop for v in (if sphere
                                (loop for i from 1 below count collect (- (/ (* i +turn+) 2 count) (/ +turn+ 4)))
                                (%isoline-places face 1 count))
                   for across = (+ (sface-ring face) (* radius (cos v)))
                   when (< 1d-9 across)
                     do (loop for (from to) in (%face-spans face v 1)
                              do (arc (%v+ (sface-centre face) (%v* (* radius (sin v)) axis)) (%v* across (sface-major face)) axis from to))))))))))

(defun %solid-lines (host data)
  "The groups of %SOLID-LINE-EDGES."
  (loop for edge in (%solid-line-edges host data)
        collect (%redge-groups edge (if (redge-centre edge) (redge-axis edge) '(0.0d0 0.0d0 1.0d0)))))

;;; --- writing the text ---------------------------------------------------------------------------------------------

(defun %body-lines (faces &optional (sides "single"))
  "The lines of the text of a body of FACES: a lump for each part that hangs together, with a shell for its outside and for each void."
  (let ((bricscad (%bricscad-p)) (body (make-acis-node :name "body")) (shell nil) (vertices '()) (edges '())
        ;; in a surface three faces or more may meet at an edge, whatever their fronts are
        (sheet (not (equal sides "single"))) (current nil))
    (labels ((text (number)
               (let ((number (+ 0.0d0 (%num number))))
                 (if bricscad (clautolisp.drawing:acis-number-text number 17 3) (clautolisp.drawing:acis-number-text number 19))))
             (triple (point) (format nil "~{~A~^ ~}" (mapcar #'text (mapcar (lambda (x) (if (< (abs x) 1d-15) 0.0d0 x)) point))))
             (node (name &rest fields) (make-acis-node :name name :fields fields))
             ;; where bent surfaces touch, the corners that are one lie so far apart; ACIS takes 1e-6 as nothing
             (near (a b) (< (%vlen (%v- a b)) (* 15 +region-gap+)))
             (vertex (point)
               (or (cdr (assoc point vertices :test #'near))
                   (let ((made (node "vertex" nil (if bricscad :nothing "0") (node "point" (triple point)))))
                     (push (cons point made) vertices)
                     made)))
             (curve (edge)
               (cond ((redge-curve edge) (make-acis-node :name "intcurve-curve" :fields (%curve-fields (redge-curve edge) #'text)))
                     ((redge-centre edge)
                      (node "ellipse-curve" (triple (redge-centre edge)) (triple (redge-axis edge)) (triple (redge-major edge))
                            (text (redge-ratio edge)) "I" "I"))
                     ((near (redge-from edge) (redge-to edge)) nil)
                     (t (node "straight-curve" (triple (redge-from edge)) (triple (%vunit (%v- (redge-to edge) (redge-from edge)))) "I" "I"))))
             (inward (redge middle) (%vunit (%cross-product (funcall '%surface-normal current middle) (%redge-way redge 1/2))))
             (edge (redge coedge)
               ;; (values NODE SENSE); the coedge of the other face becomes the partner
               (let* ((middle (%redge-at redge 1/2))
                      (known (find-if (lambda (known)
                                        (destructuring-bind (from to at node other around) known
                                          (declare (ignore node around))
                                          (and other (near at middle)
                                               (or (and (near from (redge-to redge)) (near to (redge-from redge)))
                                                   (and sheet (near from (redge-from redge)) (near to (redge-to redge))))
                                               (not (near (redge-from redge) middle)))))
                                      edges)))
                 (cond
                   ((and known sheet)
                    ;; all of them in the order in which they stand around the edge
                    (destructuring-bind (way first . around) (sixth known)
                      (setf around (sort (cons (cons (%turned-by first (inward redge middle) way) coedge) around) #'< :key #'car)
                            (cddr (sixth known)) around)
                      (loop for ((nil . one) . more) on around
                            do (setf (third (node-fields one)) (cdr (or (first more) (first around)))))
                      (values (fourth known) (if (plusp (%dot-product way (%redge-way redge 1/2))) "forward" "reversed"))))
                   (known
                    (let ((other (fifth known)))
                      (setf (third (node-fields other)) coedge (third (node-fields coedge)) other (fifth known) nil)
                      (values (fourth known) "reversed")))
                   (t
                     (let* ((start (redge-start redge)) (from (vertex (redge-from redge))) (to (vertex (redge-to redge)))
                            (point (and (%straight-p redge) (near (redge-from redge) (redge-to redge))))
                            (made (node "edge" from (text (cond (point 1) ((redge-centre redge) start) (t 0)))
                                        to (text (cond (point 0) ((redge-centre redge) (+ start (redge-sweep redge)))
                                                       ((redge-curve redge) (%scurve-total (redge-curve redge)))
                                                       (t (%vlen (%v- (redge-to redge) (redge-from redge))))))
                                        coedge (curve redge) "forward" "@7 unknown")))
                       (loop for vertex in (list from to) for end in '("0" "1")
                             unless (first (node-fields vertex))
                               do (setf (first (node-fields vertex)) made)
                                  (unless bricscad (setf (second (node-fields vertex)) end)))
                       (push (list (redge-from redge) (redge-to redge) middle made coedge
                                   (when (and sheet (not point)) (list (%vunit (%redge-way redge 1/2)) (inward redge middle) (cons 0.0d0 coedge)))) edges)
                       (values made (if point "reversed" "forward")))))))
             (loop-node (redges face next)
               (let* ((loop (make-acis-node :name "loop")) (count (length redges))
                      (coedges (loop repeat count collect (node "coedge" nil nil nil nil nil nil))))
                 (loop for redge in redges for coedge in coedges for at from 0
                       do (setf (first (node-fields coedge)) (nth (mod (1+ at) count) coedges)
                                (second (node-fields coedge)) (nth (mod (1- at) count) coedges))
                          (multiple-value-bind (edge sense) (edge redge coedge)
                            (setf (cdddr (node-fields coedge))
                                  (append (list edge sense loop) (unless bricscad (list "0")) (list nil)))))
                 (setf (node-fields loop) (list next (first coedges) face))
                 loop))
             (lofted-sheet (face)
               (multiple-value-bind (knots controls across rows) (funcall '%lofted-sheet face)
                 (let ((curve (sface-profile face)))
                   (append (list "spline-surface" "forward")
                           (clautolisp.drawing:acis-sheet-tokens
                            (list :lofted nil (list t 3 (cond ((not (scurve-closed curve)) 0) ((%smooth-end-p curve) 2) (t 1)) knots controls nil 0.0d0) across rows 0.0d0 1.0d0)
                            (if bricscad 700 22300) (if bricscad 17 19) (if bricscad 3 2))
                           (list "I" "I" "I" "I")))))
             (sheet (face)
               ;; the normal of the surface goes to the outside when the profile goes the right way
               (let* ((swept (not (eq :turned (sface-kind face)))) (loops (remove-if #'%point-loop-p (sface-loops face)))
                      (curve (if (plusp (if swept (sface-front face) (- (sface-front face)))) (sface-profile face) (%scurve-reversed (sface-profile face))))
                      (places (loop for loop in loops append (mapcar (if swept #'second #'first) (%face-samples face loop))))
                      (low (if places (reduce #'min places) 0.0d0)) (high (if places (reduce #'max places) 0.0d0)))
                 ;; it goes all the way around too when it meets itself again at an edge
                 (when (and (not swept)
                            (or (< (- high low) 1d-9) (< (- +turn+ 1d-6) (- high low))
                                (loop for loop in loops
                                        thereis (loop for (edge . more) on loop
                                                        thereis (and (redge-curve edge)
                                                                     (find-if (lambda (other)
                                                                                (and (near (redge-from edge) (redge-to other)) (near (redge-to edge) (redge-from other))
                                                                                     (near (%redge-at edge 1/2) (%redge-at other 1/2))))
                                                                              more))))))
                   (setf low 0.0d0 high +turn+))
                 (when (eq :ruled (sface-kind face)) (setf low 0.0d0 high 1.0d0))
                 (multiple-value-bind (degree knots controls weights) (%curve-spline curve)
                   (append (list "spline-surface" "forward")
                           (clautolisp.drawing:acis-sheet-tokens
                            (list (sface-kind face) nil
                                  (list t degree (cond ((not (scurve-closed curve)) 0) ((%smooth-end-p curve) 2) (t 1)) knots controls weights 0.0d0)
                                  (if swept (first controls) (sface-centre face))
                                  (if (eq :ruled (sface-kind face))
                                      (nth-value 2 (%curve-spline (if (plusp (sface-front face)) (sface-over face) (%scurve-reversed (sface-over face)))))
                                      (sface-axis face))
                                  low high)
                            (if bricscad 700 22300) (if bricscad 17 19) (if bricscad 3 2))
                           (list "I" "I" "I" "I")))))
             (surface (face)
               (when (sface-profile face)
                 ;; thousands of fields: too many for APPLY
                 (destructuring-bind (name . fields) (if (eq :lofted (sface-kind face)) (lofted-sheet face) (sheet face))
                   (return-from surface (make-acis-node :name name :fields fields))))
               (let ((centre (triple (sface-centre face))) (axis (triple (sface-axis face))) (major (triple (sface-major face))))
                 (ecase (sface-kind face)
                   (:plane (node "plane-surface" centre axis major "forward_v" "I" "I" "I" "I"))
                   (:cone (node "cone-surface" centre axis major (text (sface-ratio face)) "I" "I" (text (sface-sine face))
                                (text (sface-cosine face)) (text (%vlen (sface-major face))) "forward" "I" "I" "I" "I"))
                   (:round (if (zerop (sface-ring face))
                               (node "sphere-surface" centre (text (sface-radius face)) major axis "forward_v" "I" "I" "I" "I")
                               (node "torus-surface" centre axis (text (sface-ring face)) (text (sface-radius face)) major "forward_v"
                                     "I" "I" "I" "I"))))))
             (face-node (face next)
               (let ((made (make-acis-node :name "face")) (loops nil))
                 (setf current face)
                 (dolist (loop (reverse (sface-loops face))) (setf loops (loop-node loop made loops)))
                 (setf (node-fields made) (list next loops shell nil (surface face) "forward" sides))
                 made)))
      (let ((lumps nil))
        (dolist (parts (reverse (if sheet (mapcar #'list (funcall '%shells-of-faces faces)) (funcall '%lumps-of-faces faces))))
          (let ((lump (make-acis-node :name "lump")) (shells nil))
            (dolist (part (reverse parts))
              (let ((made nil))
                (setf shell (make-acis-node :name "shell") vertices '() edges '())
                (dolist (face (reverse (funcall '%faces-with-seams part))) (setf made (face-node face made)))
                (setf (node-fields shell) (list shells nil made nil lump) shells shell)))
            (setf (node-fields lump) (list lumps shells body) lumps lump)))
        (setf (node-fields body) (list lumps nil nil))
        (%lines-of-body body bricscad)))))

(defun %solid-data (host faces)
  "The groups of a new solid of FACES."
  (append (list (cons 0 "3DSOLID") (cons 100 "AcDbEntity") (cons 8 (%current-layer-name host)) (cons 100 "AcDbModelerGeometry") (cons 70 1))
          (clautolisp.drawing:acis-groups (%body-lines faces))
          (list (cons 290 1) (cons 2 (%region-guid)) (cons 100 "AcDb3dSolid"))
          (unless (%bricscad-p) (list (cons 350 "0")))))

;;; --- the faces of simple solids -----------------------------------------------------------------------------------

(defun %plane-face (point normal loops)
  (make-solid-face :kind :plane :centre point :axis normal :major (%plane-u normal) :loops loops))

(defun %polygon-loop (points) (loop for (from to) on (append points (list (first points))) while to collect (%line-redge from to)))

(defun %polyhedron (sides)
  "The faces of a solid with flat SIDES, each the list of its corners, to the left seen from outside."
  (loop for points in sides
        collect (let ((normal (loop with sum = '(0.0d0 0.0d0 0.0d0) for (a b) on (append points (list (first points)))
                                    while b do (setf sum (%v+ sum (%cross-product (%v- a (first points)) (%v- b (first points)))))
                                    finally (return (%vunit sum)))))
                  (%plane-face (first points) normal (list (%polygon-loop points))))))

(defun %between-polygons (low high)
  "The solid between two polygons, to the left seen from the side of HIGH; HIGH may be one point."
  (let ((count (length low)))
    (%polyhedron (append (list (reverse low))
                         (when (rest high) (list high))
                         (loop for i below count for j = (mod (1+ i) count)
                               collect (if (rest high)
                                           (list (nth i low) (nth j low) (nth j high) (nth i high))
                                           (list (nth i low) (nth j low) (first high))))))))

(defun %box-faces (low high)
  (destructuring-bind ((x y z) (u v w)) (list low high)
    (%between-polygons (list (list x y z) (list u y z) (list u v z) (list x v z)) (list (list x y w) (list u y w) (list u v w) (list x v w)))))

(defun %wedge-faces (from to low high)
  "FROM and TO are corners of the base, (x y): it is high at the x of FROM."
  (destructuring-bind ((x y) (u v)) (list from to)
    (let* ((y0 (min y v)) (y1 (max y v))
           (sides (list (list (list x y0 low) (list u y0 low) (list x y0 high)) (list (list x y1 low) (list u y1 low) (list x y1 high)))))
      ;; seen from the side of Y1 the corners must go to the left
      (if (plusp (* (- u x) (- high low)))
          (%between-polygons (reverse (first sides)) (reverse (second sides)))
          (%between-polygons (first sides) (second sides))))))

(defun %cone-faces (centre major ratio axis height top)
  "A cone or a cylinder with the ellipse MAJOR, RATIO at CENTRE; TOP is the part of its size at HEIGHT, 0 for a point."
  (let* ((base (%conic-redge centre major ratio axis 0.0d0 +turn+)) (end (%v+ centre (%v* height axis))) (point (< top 1d-12))
         (rim (unless point (%conic-redge end (%v* top major) ratio axis 0.0d0 +turn+)))
         (radius (%vlen major)) (shrink (* radius (- top 1))) (slant (sqrt (+ (* shrink shrink) (* height height)))))
    (append (list (make-solid-face :kind :cone :centre centre :axis axis :major major :ratio ratio
                                   :sine (/ shrink slant) :cosine (/ height slant)
                                   :loops (list (list base) (list (if point (%line-redge end end) (%reversed-redge rim)))))
                  (%plane-face centre (%v* -1 axis) (list (list (%reversed-redge base)))))
            (unless point (list (%plane-face end axis (list (list rim))))))))

(defun %round-face (centre axis major ring radius)
  (list (make-solid-face :kind :round :centre centre :axis axis :major major :ring ring :radius radius)))

(defun %redge-direction (edge part) (%vunit (%redge-way edge part)))

(defun %tapered-loop (loop normal inset &optional open)
  "LOOP, or a chain that is OPEN, with each edge INSET to its left, or NIL when that cannot be."
  (labels ((left (way) (%cross-product normal way))
           (shifted (edge)
             (cond ((redge-curve edge) nil)
                   ((null (redge-centre edge)) (let ((by (%v* inset (left (%redge-direction edge 0))))) (%line-redge (%v+ (redge-from edge) by) (%v+ (redge-to edge) by))))
                   ((< 1d-9 (abs (- 1 (redge-ratio edge)))) nil)
                   (t (let* ((radius (%vlen (redge-major edge))) (new (if (plusp (%dot-product normal (redge-axis edge))) (- radius inset) (+ radius inset))))
                        (when (< 1d-9 new)
                          (%conic-redge (redge-centre edge) (%v* (/ new radius) (redge-major edge)) 1.0d0 (redge-axis edge) (redge-start edge)
                                        (redge-sweep edge))))))))
    (let ((edges (mapcar #'shifted loop)) (count (length loop)))
      (when (notany #'null edges)
        (let ((corners (loop for i below count
                             for one = (nth i loop) for two = (nth (mod (1+ i) count) loop)
                             collect (let ((a (%redge-direction one 1)) (b (%redge-direction two 0)))
                                       (cond ((and open (= i (1- count))) nil)
                                             ((< (%vlen (%v- a b)) 1d-7) (redge-to (nth i edges)))
                                             ((or (redge-centre one) (redge-centre two)) (return-from %tapered-loop nil))
                                             (t (let* ((p (redge-from (nth i edges))) (q (redge-from (nth (mod (1+ i) count) edges)))
                                                       (across (%dot-product normal (%cross-product a b))))
                                                  (when (< (abs across) 1d-9) (return-from %tapered-loop nil))
                                                  (%v+ p (%v* (/ (%dot-product normal (%cross-product (%v- q p) b)) across) a)))))))))
          (loop for i below count for edge in edges
                for made = (if (redge-centre edge) edge (%line-redge (or (nth (mod (1- i) count) corners) (redge-from edge)) (or (nth i corners) (redge-to edge))))
                ;; an edge that turned round: there is no such top
                unless (or (redge-centre made) (plusp (%dot-product (%v- (redge-to made) (redge-from made)) (%redge-direction (nth i loop) 0))))
                  do (return nil)
                collect made))))))

(defun %corner-going-up (one other normal inset height)
  "(values EDGE A B): the way that the corner between the edges ONE and OTHER goes while both move INSET to their left and HEIGHT along
NORMAL, and where it ends on the one and on the other, parts of their ways; NIL when they part. EDGE is straight between straight ones.
Beyond its ends a spline goes on straight, a line and an arc as they are."
  (destructuring-bind (u v w) (%plane-axes normal)
    (declare (ignore w))
    (let ((known (list (list 0.0d0 1.0d0 0.0d0))))
      (labels ((inside (edge at) (if (redge-curve edge) (max 0.0d0 (min 1.0d0 at)) at))
               (side (edge at) (%v* inset (%vunit (%cross-product normal (%redge-way edge (inside edge at))))))
               (on (edge at by)
                 (let ((near (inside edge at))) (%v+ (%v+ (%redge-at edge near) (if (= near at) '(0.0d0 0.0d0 0.0d0) (%v* (- at near) (%redge-way edge near)))) (%v* by (side edge at)))))
               (along (edge at by)
                 ;; to the side of an end that AT is on
                 (let ((low (if (= at 0) 0.0d0 (- at 1d-5))) (high (if (= at 1) 1.0d0 (+ at 1d-5)))) (%v* (/ (- high low)) (%v- (on edge high by) (on edge low by)))))
               (solved (p q goal)
                 ;; (values A B) with A P - B Q = GOAL in the plane
                 (let* ((pu (%dot-product p u)) (pv (%dot-product p v)) (qu (%dot-product q u)) (qv (%dot-product q v)) (gu (%dot-product goal u)) (gv (%dot-product goal v))
                        (size (- (* qu pv) (* pu qv))))
                   (when (< (abs size) (* 1d-9 (%vlen p) (%vlen q))) (return-from %corner-going-up nil))
                   (values (/ (- (* qu gv) (* qv gu)) size) (/ (- (* pu gv) (* pv gu)) size))))
               (corner (at)
                 (destructuring-bind (a b) (rest (loop with best = nil for entry in known when (or (null best) (< (abs (- at (first entry))) (abs (- at (first best))))) do (setf best entry)
                                                       finally (return best)))
                   (loop repeat 40
                         do (multiple-value-bind (da db) (solved (along one a at) (along other b at) (%v- (on other b at) (on one a at)))
                              (let ((next-a (+ a da)) (next-b (+ b db)))
                                (when (and (< (abs (- next-a a)) 1d-14) (< (abs (- next-b b)) 1d-14)) (return))
                                (setf a next-a b next-b))))
                   (when (< (* 1d-7 (max 1.0d0 (abs inset))) (%vlen (%v- (on other b at) (on one a at)))) (return-from %corner-going-up nil))
                   (push (list at a b) known)
                   (multiple-value-bind (da) (solved (along one a at) (along other b at) (%v- (side other b) (side one a)))
                     (values (%v+ (on one a at) (%v* (* at height) normal)) (%v+ (%v* da (along one a at)) (%v+ (side one a) (%v* height normal))) a b)))))
        (let ((straight nil) (nodes nil))
          (multiple-value-bind (point way a b) (corner 1.0d0)
            (declare (ignore way))
            (setf straight (and (or (%straight-p one) (and (redge-curve one) (< 1 a))) (or (%straight-p other) (and (redge-curve other) (< b 0)))) known (last known))
            (unless straight (setf nodes (%nodes-along #'corner (loop for i to 8 collect (/ i 8.0d0)))))
            (values (if straight (%line-redge (redge-to one) point) (%curve-redge (%scurve-of-nodes nodes))) a b)))))))

(defun %without-corner-at-its-end (loop)
  "LOOP, cut in two at the middle of its parameter when it is one spline that has a corner where it ends."
  (let ((curve (redge-curve (first loop))))
    (if (and curve (null (rest loop)) (scurve-closed curve) (not (%smooth-end-p curve)))
        (list (%redge-part (first loop) 0.0d0 0.5d0) (%redge-part (first loop) 0.5d0 1.0d0))
        loop)))

(defun %tapered-sides (loop normal inset height &optional open)
  "The sides that LOOP makes while it moves INSET to its left and HEIGHT along NORMAL, each a list (EDGE TOP ONE TWO WHOLE): EDGE goes over to
TOP, ONE and TWO are what its ends go along, and WHOLE is TOP before it was cut at these; EDGE is NIL for the triangle beside a spline that had
to go on straight to a corner. NIL when that cannot be."
  (let* ((count (length loop)) (up (%v* height normal))
         ;; the products are content with 0.0003
         (*nearness-of-nodes* 1d-6)
         (wholes (loop for edge in loop
                       collect (%mapped-redge (or (and (or (null (redge-centre edge)) (< (abs (- 1 (redge-ratio edge))) 1d-9)) (funcall '%offset-redge edge inset normal)) (return-from %tapered-sides nil))
                                              (lambda (point) (%v+ point up)) #'identity)))
         ;; what goes up at the end of each edge: (EDGE END-ON-THIS START-ON-THE-NEXT)
         (corners (loop for one in loop for i from 0 for next = (mod (1+ i) count) for other = (nth next loop)
                        collect (if (or (and open (= next 0)) (< (%vlen (%v- (%redge-direction one 1) (%redge-direction other 0))) 1d-7))
                                    (list (%line-redge (redge-to one) (redge-to (nth i wholes))) 1.0d0 0.0d0)
                                    (multiple-value-bind (edge a b) (%corner-going-up one other normal inset height)
                                      (unless edge (return-from %tapered-sides nil))
                                      (list edge a b)))))
         (sides '()))
    (loop for edge in loop for whole in wholes for i from 0
          for (two to) = (nth i corners) for (one nil from) = (if (and open (= i 0)) (list (%line-redge (redge-from edge) (redge-from whole)) nil 0.0d0) (nth (mod (1- i) count) corners))
          for before = (and (redge-curve edge) (< from -1d-12)) for after = (and (redge-curve edge) (< (+ 1 1d-12) to))
          do ;; an edge that turned round: there is no such top
             (unless (< from to) (return-from %tapered-sides nil))
             (when before
               (let ((line (%line-redge (redge-from edge) (redge-from whole)))) (push (list nil (%line-redge (redge-to one) (redge-from whole)) one line nil) sides) (setf one line)))
             (let ((last (if after (%line-redge (redge-to edge) (redge-to whole)) two)))
               (push (list edge
                           (cond ((%whole-redge-p edge) whole)
                                 ((%straight-p edge) (%line-redge (redge-to one) (redge-to two)))
                                 ((and (or before (< (abs from) 1d-12)) (or after (< (abs (- 1 to)) 1d-12))) whole)
                                 (t (%redge-part whole (if before 0.0d0 from) (if after 1.0d0 to))))
                           one last whole)
                     sides)
               (when after (push (list nil (%line-redge (redge-to whole) (redge-to two)) last two nil) sides))))
    (nreverse sides)))

(defun %swept-side (edge other one two surface)
  "The face SURFACE that EDGE goes over to OTHER, either of them NIL for a point, ONE and TWO being the ways of its ends, or NIL for none."
  (setf (sface-loops surface)
        (if (%whole-redge-p (or edge other))
            ;; the seam comes with the text
            (append (and edge (list (list edge))) (and other (list (list (%reversed-redge other)))))
            (list (append (and edge (list edge)) (and two (list two)) (and other (list (%reversed-redge other))) (and one (list (%reversed-redge one)))))))
  surface)

;;; What a turned or a slanted side goes over is a circle or a SPACE-CURVE; an ellipse is a spline of the second degree with weights, exactly.

(defun %squeezed-p (edge) (and (redge-centre edge) (< 1d-9 (abs (- 1 (redge-ratio edge))))))

(defun %curve-of-conic (edge)
  "The arc EDGE of a circle or an ellipse as a SPACE-CURVE."
  (let* ((count (max 2 (ceiling (- (* 4 (/ (redge-sweep edge) +turn+)) 1d-9)))) (size (/ (redge-sweep edge) count)) (weight (cos (/ size 2)))
         (points '()) (weights '()))
    (flet ((at (angle size)
             (%v+ (redge-centre edge) (%v* size (%v+ (%v* (cos angle) (redge-major edge)) (%v* (sin angle) (%redge-minor edge)))))))
      (loop for i to count for angle = (+ (redge-start edge) (* i size))
            do (push (at angle 1) points) (push 1.0d0 weights)
               (when (< i count) (push (at (+ angle (/ size 2)) (/ weight)) points) (push weight weights)))
      (%scurve-of-spline 2 (loop for i to count collect (list (float i 1.0d0) 2)) (nreverse points) (nreverse weights) :closed (%whole-redge-p edge)))))

(defun %without-ellipses (loops)
  (loop for loop in loops collect (loop for edge in loop collect (if (%squeezed-p edge) (%curve-redge (%curve-of-conic edge)) edge))))

(defun %extruded-faces (face way &optional (taper 0.0d0) open)
  "The faces of FACE of a region moved by WAY and, when that is along its normal, getting smaller by the angle TAPER; or NIL and
why not. The last two are its ends. With OPEN its loops are chains that do not close, and these two mean nothing."
  (let* ((normal (rface-normal face)) (loops (rface-loops face)) (height (%dot-product way normal)))
    (when (< (abs height) 1d-9) (return-from %extruded-faces (values nil :flat)))
    (when (minusp height) (setf normal (%v* -1 normal) loops (mapcar #'%reversed-loop loops) height (- height)))
    (let* ((along (%vunit way)) (upright (< (- 1 (%dot-product along normal)) 1d-14)) (inset (* height (tan taper)))
           (loops (if (and upright (zerop taper)) loops (%without-ellipses loops)))
           (loops (if (zerop taper) loops (mapcar #'%without-corner-at-its-end loops)))
           ;; for each loop its sides: (EDGE TOP ONE TWO WHOLE)
           (ways (loop for loop in loops
                       collect (if (zerop taper)
                                   (loop for edge in loop
                                         collect (let ((top (%mapped-redge edge (lambda (point) (%v+ point way)) #'identity)))
                                                   (list edge top (%line-redge (redge-from edge) (redge-from top)) (%line-redge (redge-to edge) (redge-to top)) nil)))
                                   (or (%tapered-sides loop normal inset height open) (return-from %extruded-faces (values nil :taper))))))
           (tops (loop for sides in ways collect (mapcar #'second sides)))
           (sides '()))
      (loop for loop-sides in ways
            do (loop for (edge other one two whole) in loop-sides
                     do (push
                         (%swept-side
                          edge other one two
                          (cond
                            ((null edge)
                             (make-solid-face :kind :plane :centre (redge-from one) :major (%redge-direction other 0)
                                              :axis (%vunit (%cross-product (%redge-direction other 0) (%v- (redge-to one) (redge-from one))))))
                            ((and whole (redge-curve edge)) (%ruled-face (redge-curve edge) (redge-curve whole) 1))
                            ((redge-curve edge)
                             ;; the outside is at the right of the edge
                             (make-solid-face :kind :swept :centre (redge-from edge) :axis along :major (%plane-u along) :profile (redge-curve edge) :front 1))
                            ((null (redge-centre edge))
                              (make-solid-face :kind :plane :centre (redge-from edge) :major (%redge-direction edge 0)
                                               :axis (%vunit (%cross-product (%redge-direction edge 0) (%v- (redge-from other) (redge-from edge))))))
                            (t
                              (let* ((outward (if (plusp (%dot-product normal (redge-axis edge))) 1 -1)) (radius (%vlen (redge-major edge)))
                                     (grown (- (%vlen (redge-major other)) radius)) (slant (sqrt (+ (* grown grown) (* height height)))))
                                (cond
                                  (upright (make-solid-face :kind :cone :centre (redge-centre edge) :axis normal :major (redge-major edge) :ratio (redge-ratio edge)
                                                            :sine (/ (* outward grown) slant) :cosine (/ (* outward height) slant)))
                                  ;; a circle that leans is an ellipse across its way
                                  (t (make-solid-face :kind :cone :centre (redge-centre edge) :axis along :cosine (float outward 1.0d0)
                                                      :major (%v* radius (%vunit (%cross-product normal along)))
                                                      :ratio (%dot-product normal along))))))))
                         sides)))
      (append (nreverse sides)
              (list (%plane-face (redge-from (first (first tops))) normal tops)
                    (%plane-face (redge-from (first (first loops))) (%v* -1 normal) (mapcar #'%reversed-loop loops)))))))

(defun %revolved-faces (face base axis angle &optional (start 0.0d0))
  "The faces of FACE of a region turned by ANGLE about AXIS through BASE, from START on; or NIL and why not."
  (let* ((axis (%vunit axis)) (normal (rface-normal face)) (loops (%without-ellipses (rface-loops face))) (whole (< (- +turn+ 1d-9) (abs angle))))
    (when (or (< 1d-7 (abs (%dot-product axis normal))) (< 1d-7 (abs (%dot-product normal (%v- (redge-from (first (first loops))) base)))))
      (return-from %revolved-faces (values nil :plane)))
    (unless (zerop start)
      (let* ((motion (%rotation base axis start)) (turned (%mapped-face face (lambda (p) (%move-point motion p)) (lambda (v) (%move-vector motion v)))))
        (setf normal (rface-normal turned) loops (%without-ellipses (rface-loops turned)))))
    (when (minusp angle) (setf axis (%v* -1 axis) angle (- angle)))
    (let* ((out (%vunit (%cross-product normal axis))) (motion (%rotation base axis angle)) (sides '()))
      (flet ((across (point) (%dot-product out (%v- point base))))
        (let ((distances (loop for loop in loops append (loop for edge in loop append (mapcar #'across (%redge-box-points edge))
                                                              append (unless (%straight-p edge) (loop for i from 1 below 32 collect (across (%redge-at edge (/ i 32)))))))))
          (when (and (some (lambda (x) (< x -1d-7)) distances) (some (lambda (x) (< 1d-7 x)) distances))
            (return-from %revolved-faces (values nil :crossed)))
          (when (some (lambda (x) (< x -1d-7)) distances) (setf out (%v* -1 out))))
        (let ((forward (%cross-product axis out)))
          (when (minusp (%dot-product forward normal)) (setf loops (mapcar #'%reversed-loop loops)))
          (labels ((on-axis (point) (< (across point) 1d-7))
                   (moved (edge) (%mapped-redge edge (lambda (p) (%move-point motion p)) (lambda (v) (%move-vector motion v))))
                   (level (point) (%v+ base (%v* (%dot-product axis (%v- point base)) axis)))
                   (way (point) (unless (on-axis point)
                                  (%conic-redge (level point) (%v* (across point) out) 1.0d0 axis 0.0d0 (if whole +turn+ angle))))
                   (surface (edge)
                     (let* ((from (redge-from edge)) (to (redge-to edge)))
                       (cond
                         ((redge-curve edge)
                          (or (%turned-face (redge-curve edge) base axis -1) (return-from %revolved-faces (values nil :plane))))
                         ((null (redge-centre edge))
                           (let* ((away (%cross-product (%redge-direction edge 0) forward)) (rise (%dot-product axis (%v- to from))))
                             (if (< (abs rise) 1d-9)
                                 (%plane-face from away nil)
                                 (let ((wide (if (< (across from) (across to)) to from)))
                                   (make-solid-face :kind :cone :centre (level wide) :axis axis :major (%v* (across wide) out)
                                                    :cosine (%dot-product away out) :sine (- (%dot-product away axis)))))))
                         (t
                           (let* ((centre (redge-centre edge)) (ring (across centre)) (radius (%vlen (redge-major edge)))
                                  (radius (if (plusp (%dot-product forward (redge-axis edge))) radius (- radius))))
                             (first (%round-face (level centre) axis out (if (< (abs ring) 1d-9) 0.0d0 ring) radius))))))))
            (dolist (loop loops)
              (dolist (edge loop)
                (unless (and (%straight-p edge) (on-axis (redge-from edge)) (on-axis (redge-to edge)))
                  (let ((side (surface edge)) (one (way (redge-from edge))) (two (way (redge-to edge))))
                    (cond
                      ((not whole) (%swept-side edge (moved edge) one two side))
                      ((%whole-redge-p edge))
                      (t (setf (sface-loops side)
                               (append (and two (list (list two))) (and one (list (list (%reversed-redge one))))
                                       ;; the top of a cone
                                       (when (and (eq :cone (sface-kind side)) (not (and one two)))
                                         (let ((point (if one (redge-to edge) (redge-from edge)))) (list (list (%line-redge point point)))))))))
                    (push side sides)))))
            (append (nreverse sides)
                    (unless whole
                      (list (%plane-face (redge-from (first (first loops))) (%v* -1 forward) (mapcar #'%reversed-loop loops))
                            (let ((ends (mapcar (lambda (loop) (mapcar #'moved loop)) loops)))
                              (%plane-face (redge-from (first (first ends))) (%move-vector motion forward) ends)))))))))))

;;; --- properties ---------------------------------------------------------------------------------------------------

(defun %faces-or-error (data)
  (or (%solid-faces data t)
      (%automation-error "Automation Error. The ACIS data of this solid has something that clautolisp does not know.")))

(defun %solid-numbers (data)
  "Its numbers in the world, whatever the UCS is: probe-mass-properties-in-ucs.lsp. Those of a region are in the UCS on AutoCAD."
  (%numbers-of-solid (%faces-or-error data)))

(defun %six-digits (number)
  "NUMBER as the properties of a solid have it: AutoCAD's have six digits."
  (let ((number (%num number)))
    (if (or (%bricscad-p) (zerop number))
        number
        (let* ((unit (expt 10 (- (floor (log (abs number) 10)) 5)))) (float (* unit (round (rational number) unit)) 1.0d0)))))

(defmacro define-solid-number (name form)
  "A property of a solid; FORM sees its NUMBERS."
  `(define-entity-property ,name (:3dsolid) :get (let ((numbers (%solid-numbers data))) entity ,form)))

(defun %solid-variant (numbers) (apply #'%number-variant (mapcar #'%six-digits numbers)))

(define-solid-number "Volume" (%six-digits (snumbers-volume numbers)))
(define-solid-number "Centroid" (%solid-variant (snumbers-centroid numbers)))
(define-solid-number "MomentOfInertia" (%solid-variant (%moments-of-solid numbers)))
(define-solid-number "ProductOfInertia"
    (let ((products (nth-value 1 (%moments-of-solid numbers)))) (%solid-variant (if (%bricscad-p) products (%v* -1 products)))))
(define-solid-number "RadiiOfGyration" (%solid-variant (nth-value 2 (%moments-of-solid numbers))))
(define-solid-number "PrincipalMoments" (%solid-variant (mapcar #'first (%principal-axes-of-solid numbers))))
(define-solid-number "PrincipalDirections"
    (%solid-variant (reduce #'append (mapcar #'second (%principal-axes-of-solid numbers)))))

(define-entity-property "SolidType" (:3dsolid)
  :get (progn host entity data
              (cond ((not (%bricscad-p)) (%automation-error "Automation Error. No description was entered."))
                    ((eql 27 (%current-dialect-version)) (%al-string ""))
                    (t (%automation-error "Automation Error E_NOTIMPL; [IAcad3DSolid] function [SOLIDTYPE] not implemented yet~%")))))

(define-entity-property "Position" (:3dsolid)
  ;; BricsCAD has the middle of the lower side of its box
  :get (progn host entity
              (if (%bricscad-p)
                  (destructuring-bind ((x y z) (u v w)) (%box-of-points (mapcan #'%sface-box-points (%faces-or-error data)))
                    (declare (ignore w))
                    (%wrap-com-point (list (/ (+ x u) 2) (/ (+ y v) 2) z)))
                  (%automation-error "Automation Error. No description was entered.")))
  :put (funcall '%put-solid-position host entity data (%point-value value name) name))

;;; --- what the inquiries say ---------------------------------------------------------------------------------------

(defun %solid-massprop-lines (host faces)
  "The lines that MASSPROP writes about solids of FACES."
  (let* ((numbers (%numbers-of-solid faces :point #'%into-ucs :vector #'%vector-into-ucs))
         (box (%box-of-points (mapcar #'%into-ucs (mapcan #'%sface-box-points (copy-list faces))))))
    (flet ((text (number) (%length-text (%num number) host)))
      (flet ((rows (label names values)
               (loop for name in names for value in values for first = label then "" collect (format nil "~22A~2@A: ~A" first name (text value)))))
        (multiple-value-bind (moments products radii) (%moments-of-solid numbers)
          (append
           (list "" " ----------------   SOLIDS    ----------------" "")
           (loop for label in '("Mass:" "Volume:") collect (format nil "~25A~A" label (text (snumbers-volume numbers))))
           (loop for name in '("X" "Y" "Z") for low in (first box) for high in (second box) for first = "Bounding box:" then ""
                 collect (format nil "~22A~2@A: ~A  --  ~A" first name (text low) (text high)))
           (rows "Centroid:" '("X" "Y" "Z") (snumbers-centroid numbers))
           (rows "Moments of inertia:" '("X" "Y" "Z") moments)
           (rows "Products of inertia:" '("XY" "YZ" "ZX") (%v* -1 products))
           (rows "Radii of gyration:" '("X" "Y" "Z") radii)
           (list "Principal moments and X-Y-Z directions about centroid:")
           (loop for (moment direction) in (%principal-axes-of-solid numbers) for name in '("I" "J" "K")
                 collect (format nil "~22A~2@A: ~A along [~{~A~^ ~}]" "" name (text moment) (mapcar #'text direction)))))))))

(define-lister ("3DSOLID") (entity data)
  (%say-item "History" "None")
  (%say-item "Show History" "No")
  (let ((points (mapcan #'%sface-box-points (%solid-faces data t))))
    (when points
      (loop for label in '("Bounding Box:    Lower Bound" "                 Upper Bound") for point in (%box-of-points (mapcar #'%in-ucs points))
            do (%say "~A ~A" label (%loose-point-field point))))))

;;; --- what it falls apart into -------------------------------------------------------------------------------------

(defun %sides-as-exploded (faces)
  "FACES in the order that EXPLODE has: of a box, whose six sides may come after new ones, the top is before the bottom and the left
side before the right one."
  (let* ((count (- (length faces) 6)) (box (when (<= 0 count) (nthcdr count faces))))
    (flet ((opposite-p (a b) (< (%vlen (%v+ (sface-axis (nth a box)) (sface-axis (nth b box)))) 1d-9)))
      (if (and box (every (lambda (face) (eq :plane (sface-kind face))) box) (opposite-p 0 1) (opposite-p 2 4) (opposite-p 3 5))
          (append (subseq faces 0 count) (mapcar (lambda (place) (nth place box)) '(1 0 2 5 4 3)))
          faces))))

(defun %loops-without-slits (loops)
  "LOOPS without the edges that go both ways, where another surface stands on the face."
  (loop for loop in loops
        for left = (if (%point-loop-p loop) loop (remove-if (lambda (edge) (< 1 (count edge loop :test '%same-redge-p))) loop))
        when left collect left))

(defun %solid-parts (host data)
  "The groups of what a solid or a surface explodes into: a region for each flat face, a surface for each other one; the edges of a
surface that one curve made."
  (loop with faces = (%solid-faces data t)
          initially (when (and (null (rest faces)) (member (%com-string (cdr (assoc 0 data))) '("SURFACE" "EXTRUDEDSURFACE" "REVOLVEDSURFACE" "SWEPTSURFACE" "LOFTEDSURFACE") :test #'equalp))
                      (return (funcall '%curves-of-edges (loop for face in faces append (sface-loops face)))))
                    ;; measured: on BricsCAD a solid that is one side of a turned spline falls apart into the lines where it begins, each twice
                    (when (and (null (rest faces)) (sface-profile (first faces)) (%bricscad-p))
                      (return (loop for loop in (sface-loops (first (funcall '%faces-with-seams faces)))
                                    append (loop for edge in loop append (funcall '%curves-of-edges (list (list edge)))))))
        ;; a plane surface is one region, also when it has several parts
        with whole = (equalp "PLANESURFACE" (%com-string (cdr (assoc 0 data))))
        for face in (if whole (list (first faces)) (%sides-as-exploded faces))
        collect (remove-if
                 (lambda (pair) (or (equal pair '(100 . "AcDbEntity")) (eql 8 (car pair))))
                 (if (eq :plane (sface-kind face))
                     (%region-data host (loop for face in (if whole faces (list face))
                                              collect (make-region-face :normal (sface-axis face) :loops (%loops-without-slits (sface-loops face)))))
                     (append (list (cons 0 "SURFACE") (cons 100 "AcDbModelerGeometry") (cons 70 1))
                             (clautolisp.drawing:acis-groups (%body-lines (list face) "double out"))
                             (list (cons 290 1) (cons 2 (%region-guid)) (cons 100 "AcDbSurface") (cons 71 6) (cons 72 6)))))))
