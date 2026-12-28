;;;; command-solid-twist.lisp -- DMTWIST of BricsCAD.
;;;; Measured in BricsCAD V25: probes/sunset/probe-dmtwist.lsp and -2.lsp. Each section across the axis turns around it, and stays as it is
;;;; otherwise: not at all before the first point, by the whole angle after the second one, and between them by the share T of the way with
;;;; the continuity G0, by 3 T^2 - 2 T^3 with G1 and by 6 T^5 - 15 T^4 + 10 T^3 with G2.

(in-package #:clautolisp.cador)

(defun %twist-share (part smooth)
  "(values SHARE RATE): how much of the angle is done at PART of the way, and how fast it grows there."
  (ecase smooth
    (:g0 (values part 1.0d0))
    (:g1 (values (* part part (- 3 (* 2 part))) (* 6 part (- 1 part))))
    (:g2 (values (* part part part (+ 10 (* part (- (* 6 part) 15)))) (* 30 part part (expt (- 1 part) 2))))))

(defun %turned-solid-side (face motion)
  "FACE of a solid with its loops after MOTION."
  (let ((new (%moved-surface face motion)))
    (setf (sface-loops new)
          (loop for loop in (sface-loops face)
                collect (loop for edge in loop collect (%mapped-redge edge (lambda (p) (%move-point motion p)) (lambda (v) (%move-vector motion v))))))
    new))

(defun %across-p (face way) (and (eq :plane (sface-kind face)) (< (- 1 1d-9) (abs (%dot-product way (sface-axis face))))))

(defun %ends-of-side (face from way low high)
  "(values BOTTOM TOP POINT) of the side FACE whose sections go evenly from the height LOW over FROM along WAY to HIGH: its edges there, both in the
same direction, one of them NIL when there is only the POINT."
  (flet ((height (point) (%dot-product way (%v- point from))) (unknown () (error 'unknown-meeting)))
    (flet ((level-p (edge level) (loop for part in '(0.0d0 0.31d0 0.5d0 1.0d0) always (< (abs (- (height (%redge-at edge part)) level)) 1d-7))))
      (let ((bottoms '()) (tops '()) (sides '()))
        (dolist (loop (sface-loops face))
          (unless (%point-loop-p loop)
            (dolist (edge loop) (cond ((level-p edge low) (push edge bottoms)) ((level-p edge high) (push edge tops)) ((%straight-p edge) (push edge sides)) (t (unknown))))))
        (when (or (rest bottoms) (rest tops) (and (null bottoms) (null tops)) (< 2 (length sides))) (unknown))
        (let* ((bottom (first bottoms)) (top (and tops (%reversed-redge (first tops)))) (one (or bottom top)) (other-level (if bottom high low))
               (point (unless (and bottom top)
                        (or (find-if (lambda (point) (< (abs (- (height point) other-level)) 1d-7)) (loop for side in sides append (list (redge-from side) (redge-to side))))
                            (%cone-apex face) (unknown)))))
          (when (and point (< 1d-6 (abs (- (height point) other-level)))) (unknown))
          (when (and bottom top (redge-centre bottom) (redge-centre top))
            ;; the ellipse of the same shape that begins at the same side
            (let ((as (%conic-redge (redge-centre top) (%v* (/ (%vlen (redge-major top)) (%vlen (redge-major bottom))) (redge-major bottom)) (redge-ratio bottom)
                                    (redge-axis bottom) (redge-start bottom) (redge-sweep bottom))))
              (when (loop for part in '(0.0d0 0.3d0 0.7d0 1.0d0) always (%place-on-redge top (%redge-at as part))) (setf top as))))
          (loop for part in '(0.0d0 0.2d0 0.5d0 0.8d0 1.0d0)
                do (let ((middle (%v* 1/2 (%v+ (%redge-at one part) (if point point (%redge-at top part))))))
                     (unless (< (abs (%surface-distance face middle)) 1d-6) (unknown))))
          (values bottom top point))))))

(defun %twisted-layer (faces from way low high turning)
  "The solid FACES between the heights LOW and HIGH over FROM along WAY, where nothing begins or ends between them. TURNING gives for a height
the angle and how fast it grows."
  (let* ((tall (- high low)) (curves (make-hash-table)) (spots '()) (size 0.0d0))
    (labels ((turn (part) (multiple-value-bind (angle rate) (funcall turning (+ low (* part tall))) (values (%rotation from way angle) (* tall rate))))
             (height (point) (%dot-product way (%v- point from)))
             (fast (motion rate v) (%v* rate (%cross-product way (%move-vector motion v)))))
      (dolist (face faces)
        (unless (%across-p face way)
          (multiple-value-bind (bottom top point) (%ends-of-side face from way low high)
            (let* ((one (%curve-of-edge (or bottom top)))
                   (pair (if point
                             (let ((tip (%scurve-mapped one (lambda (p) (declare (ignore p)) point) (lambda (v) (declare (ignore v)) (list 0.0d0 0.0d0 0.0d0))))) (if bottom (list one tip) (list tip one)))
                             (%all-in-step (list one (%curve-of-edge top))))))
              (setf (gethash face curves) (list pair bottom top))
              (loop for i below 4
                    do (push (loop for curve in pair collect (values (%scurve-values curve (* i 1/4 (%scurve-total curve))))) spots)
                       (setf size (max size (%vlen (%v- (first (first spots)) from)) (%vlen (%v- (second (first spots)) from)))))))))
      (let ((places (%places-between (list 0.0d0 1.0d0)
                                     (lambda (part)
                                       (multiple-value-bind (motion rate) (turn part)
                                         (loop for (a b) in spots for p = (%v+ (%v* (- 1 part) a) (%v* part b))
                                               collect (list (%move-point motion p) (%v+ (%move-vector motion (%v- b a)) (fast motion rate (%v- p from)))))))
                                     (* 4d-6 (max size tall)))))
        (loop for face in faces
              append (if (%across-p face way)
                         (list (%turned-solid-side face (turn (if (< (- (height (sface-centre face)) low) (/ tall 2)) 0.0d0 1.0d0))))
                         (destructuring-bind (pair bottom top) (gethash face curves)
                           (let ((side (loop for part in places
                                             for (curve ways) = (multiple-value-bind (motion rate) (turn part)
                                                                  (let ((near (%weighted-curve (list (- 1 part) part) pair)) (change (%weighted-curve '(-1 1) pair)))
                                                                    (list (%scurve-mapped near (lambda (p) (%move-point motion p)) (lambda (v) (%move-vector motion v)))
                                                                          (make-space-curve
                                                                           :places (scurve-places near) :closed (scurve-closed near)
                                                                           :points (map 'simple-vector (lambda (p d) (%v+ (%move-vector motion d) (fast motion rate (%v- p from)))) (scurve-points near) (scurve-points change))
                                                                           :ways (map 'simple-vector (lambda (w d) (%v+ (%move-vector motion d) (fast motion rate w))) (scurve-ways near) (scurve-ways change))))))
                                             collect curve into all collect ways into fast
                                             finally (return (%lofted-face places all fast 1)))))
                             (flet ((turned (edge part) (let ((motion (turn part))) (%mapped-redge edge (lambda (p) (%move-point motion p)) (lambda (v) (%move-vector motion v))))))
                               (%rails-sides (list side)
                                             (list (list (turned (or bottom top) 0.0d0)) (list (turned (or top bottom) 1.0d0)))
                                             (%whole-redge-p (or bottom top)) :first (null bottom) :last (null top)))))))))))

(defun %twisted-solid (faces from to angle smooth &key sheet)
  "The solid FACES, or those of a SHEET, turned by ANGLE around the way from FROM to TO, more and more between the planes across it there."
  (let* ((long (%vlen (%v- to from))) (way (%vunit (%v- to from))))
    (labels ((height (point) (%dot-product way (%v- point from)))
             (turning (height)
               (cond ((<= height 0) (values 0.0d0 0.0d0)) ((<= long height) (values angle 0.0d0))
                     (t (multiple-value-bind (share rate) (%twist-share (/ height long) smooth) (values (* angle share) (/ (* angle rate) long))))))
             ;; at the ends of a part it goes as fast as beside it on its own side
             (inside (low high) (lambda (height) (if (or (< high 1d-9) (< (- long 1d-9) low)) (turning height)
                                                     (multiple-value-bind (share rate) (%twist-share (max 0.0d0 (min 1.0d0 (/ height long))) smooth) (values (* angle share) (/ (* angle rate) long))))))
             (beside (faces height up)
               (or (values (funcall (if sheet '%sheet-beside-plane '%solid-beside-plane) faces (%v+ from (%v* height way)) (if up way (%v* -1 way)))) (error 'unknown-meeting)))
             (level-p (face height) (and (%across-p face way) (< (abs (- (height (sface-centre face)) height)) 1d-7))))
      (let* ((points (mapcan #'%sface-box-points (copy-list faces))) (low (reduce #'min points :key #'height)) (high (reduce #'max points :key #'height))
             (levels (sort (remove-if-not (lambda (height) (and (< (+ low 1d-7) height (- high 1d-7)) (< -1d-7 height (+ long 1d-7))))
                                          (append (list 0.0d0 long)
                                                  (loop for face in faces append (loop for loop in (sface-loops face) unless (%point-loop-p loop) append (loop for edge in loop unless (%whole-redge-p edge) collect (height (redge-from edge)))))
                                                  (loop for face in faces when (%across-p face way) collect (height (sface-centre face)))))
                           #'<))
             (levels (loop for (height next) on levels unless (and next (< (- next height) 1d-6)) collect height))
             (rest faces) (made nil) (before low))
        (loop for height in (append levels (list high))
              for last = (= height high)
              do (let* ((part (if last rest (beside rest height nil)))
                        (turned (cond ((<= height 1d-7) part)
                                      ((<= (- long 1d-7) before) (let ((motion (%rotation from way angle))) (mapcar (lambda (face) (%turned-solid-side face motion)) part)))
                                      (t (%twisted-layer part from way before height (inside before height))))))
                   (unless last (setf rest (beside rest height t)))
                   (setf made (cond ((or sheet (null made)) (append made turned))
                                    ;; a side of the solid is there: the parts are put together
                                    ((some (lambda (face) (level-p face before)) faces) (let ((*parts-only-touch* t)) (%solids-together made turned :union)))
                                    (t (flet ((unjoined (part) (remove-if (lambda (face) (level-p face before)) part))) (append (unjoined made) (unjoined turned)))))
                         before height)))
        made))))

(defun %cmd-dmtwist (host tokens)
  "DMTWIST: solids, surfaces and regions, the two points of an axis, a point where the turn starts, and the angle, or a point; before it Continuity, G0, G1 or G2."
  (let ((*answers* tokens))
    (catch 'no-more-answers
      (let* ((entities (%answer-selection host)) (solids (%solids-in entities)) (sheets (%sheets-in entities)) (regions (%regions-in entities)))
        (cond
          ((not (or solids sheets regions)) (%region-notice host "No solids, surfaces or regions selected."))
          (t
           (let ((from (%answer-point)) (to (%answer-point)) (smooth :g0))
             ;; measured: where the turn starts means nothing, a point as the angle goes by the axis X
             (%answer-point)
             (loop
               (multiple-value-bind (answer key) (%answer '(:number :point) '(:continuity "c" "continuity"))
                 (cond
                   ((eq :continuity key)
                    (setf smooth (nth-value 1 (%answer '() '(:g0 "g0") '(:g1 "g1") '(:g2 "g2"))))
                    ;; measured: another word ends the command
                    (unless smooth (return)))
                   (t
                    (when (and answer (< 1d-9 (%vlen (%v- to from))))
                      (let ((angle (if (consp answer) (let ((axis (%vunit (%v- to from)))) (%turn-about from axis (%v+ from (%plane-u axis)) answer)) (* (%num answer) (/ pi 180)))))
                        (unless (< (abs angle) 1d-12)
                          (flet ((twisted (faces sheet) (with-solid-sides (host "DMTWIST") (%twisted-solid faces from to (float angle 1.0d0) smooth :sheet sheet))))
                            (loop for (entity . faces) in solids do (let ((made (twisted faces nil))) (when made (%change-solid entity made))))
                            (loop for (entity . faces) in sheets do (let ((made (twisted faces t))) (when made (%change-solid-faces entity made "double out"))))
                            ;; measured: a region is a surface then
                            (loop for (entity . faces) in regions
                                  do (let ((made (twisted (%faces-of-region faces) t)))
                                       (when made (%draw-sheet host "SURFACE" made entity) (%erase-entity-and-run host entity))))))))
                    (return))))))))))
    *answers*))

(define-cador-command "DMTWIST" '%cmd-dmtwist)
