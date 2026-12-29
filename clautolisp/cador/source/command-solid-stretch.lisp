;;;; command-solid-stretch.lisp -- DMSTRETCH and TCONNECT of BricsCAD, and its commands that select solids by a side of one:
;;;; SELECTALIGNEDSOLIDS, SELECTALIGNEDFACES, SELECTCONNECTEDSOLIDS, SELECTCONNECTEDFACES and DMSELECTEDGES.
;;;; Measured in BricsCAD V25 and V27: probes/sunset/probe-more-commands-40.lsp and -41.lsp.

(in-package #:clautolisp.cador)

;;; --- a stretched part ---------------------------------------------------------------------------------------------

(defun %half-axes (one two)
  "(values MAJOR MINOR ANGLE) of the ellipse with ONE and TWO as halves of conjugate diameters: its point at the parameter t of
those is the one at t less ANGLE of these."
  (let* ((angle (/ (atan (* 2 (%dot-product one two)) (- (%dot-product one one) (%dot-product two two))) 2))
         (major (%v+ (%v* (cos angle) one) (%v* (sin angle) two))) (minor (%v- (%v* (cos angle) two) (%v* (sin angle) one))))
    (if (< (+ (%vlen major) 1d-12) (%vlen minor))
        (values minor (%v* -1 major) (+ angle (/ +half-turn+ 2)))
        (values major minor angle))))

(defun %stretched-edge (edge point vector)
  "EDGE after the affine change whose functions of points and of vectors are POINT and VECTOR."
  (if (null (redge-centre edge))
      (if (redge-curve edge)
          (%mapped-redge edge point vector)
          (%line-redge (funcall point (redge-from edge)) (funcall point (redge-to edge))))
      (multiple-value-bind (major minor angle) (%half-axes (funcall vector (redge-major edge)) (funcall vector (%redge-minor edge)))
        (%conic-redge (funcall point (redge-centre edge)) major (/ (%vlen minor) (%vlen major)) (%vunit (%cross-product major minor))
                      (- (redge-start edge) angle) (redge-sweep edge)))))

(defun %as-turned (face way)
  "The ball FACE, or the ring around WAY, as a circle, or half of one, that is turned around WAY."
  (let ((ball (zerop (sface-ring face))) (centre (sface-centre face)) (radius (abs (sface-radius face))))
    (unless (or ball (< (%vlen (%cross-product (sface-axis face) way)) 1d-9)) (error 'unknown-meeting))
    (let* ((out (if ball (%plane-u way) (%vunit (sface-major face)))) (axis (%cross-product out way))
           (arc (if ball
                    (%conic-redge centre (%v* (- radius) way) 1.0d0 axis 0.0d0 +half-turn+)
                    (%conic-redge (%v+ centre (%v* (sface-ring face) out)) (%v* radius out) 1.0d0 axis 0.0d0 +turn+)))
           (new (or (%turned-face (%curve-of-conic arc) centre way 1) (error 'unknown-meeting))))
      ;; its normal goes to the outside as that of FACE
      (let ((point (%redge-at arc (if ball 0.5d0 0.0d0))))
        (when (minusp (* (sface-radius face) (%dot-product (%surface-normal new point) out))) (setf (sface-front new) -1)))
      new)))

(defun %stretched-faces (faces from way factor)
  "The solid FACES drawn out by FACTOR along WAY, a unit vector; what is in the plane through FROM across it stays."
  (labels ((stretch (v) (%v+ v (%v* (* (- factor 1) (%dot-product v way)) way)))
           (point (p) (%v+ from (stretch (%v- p from))))
           (across (v axis) (%v- v (%v* (%dot-product v axis) axis)))
           (stretched (face)
             (let ((new (copy-solid-face face)) (axis (sface-axis face)))
               (setf (sface-centre new) (point (sface-centre face))
                     (sface-loops new) (loop for loop in (sface-loops face)
                                             collect (loop for edge in loop collect (%stretched-edge edge #'point #'stretch))))
               (when (eq :round (sface-kind face)) (setf face (%as-turned face way) axis (sface-axis face) (sface-kind new) :turned (sface-front new) (sface-front face)
                                                         (sface-centre new) (point (sface-centre face)) (sface-axis new) axis (sface-major new) (sface-major face)))
               (case (sface-kind face)
                 (:plane (setf (sface-axis new) (%vunit (%v+ axis (%v* (* (- (/ factor) 1) (%dot-product axis way)) way)))
                               (sface-major new) (%vunit (stretch (sface-major face)))))
                 (:cone
                  (cond ((< (%vlen (%cross-product axis way)) 1d-9)
                         ;; the same ellipse, and as much wider for a height that is FACTOR times the one it was
                         (let* ((sine (/ (sface-sine face) factor)) (length (sqrt (+ (* sine sine) (expt (sface-cosine face) 2)))))
                           (setf (sface-sine new) (/ sine length) (sface-cosine new) (/ (sface-cosine face) length))))
                        ;; the sizes of the ellipse grow as they did where the heights stay
                        ((or (< (abs (%cone-slope face)) 1d-12) (< (abs (%dot-product axis way)) 1d-9))
                         (let ((axis (%vunit (stretch axis))))
                           (multiple-value-bind (major minor) (%half-axes (across (stretch (sface-major face)) axis)
                                                                          (across (stretch (%sface-across face)) axis))
                             (setf (sface-axis new) axis (sface-major new) major (sface-ratio new) (/ (%vlen minor) (%vlen major))))
                           (let* ((grown (* (%cone-slope face) (%vlen (sface-major new)))) (slant (sqrt (+ 1 (* grown grown)))) (sign (if (minusp (sface-cosine face)) -1 1)))
                             (setf (sface-cosine new) (/ sign slant) (sface-sine new) (/ (* sign grown) slant)))))
                        (t (error 'unknown-meeting))))
                 ((:swept :ruled :lofted)
                  (let ((mapped (lambda (curve) (and curve (%scurve-mapped curve #'point #'stretch)))))
                    (setf (sface-axis new) (%vunit (stretch axis)) (sface-major new) (stretch (sface-major face)) (sface-seen new) nil
                          (sface-profile new) (funcall mapped (sface-profile face))
                          (sface-over new) (if (eq :lofted (sface-kind face))
                                               (funcall '%rails-mapped (sface-over face) #'point #'stretch)
                                               (funcall mapped (sface-over face))))))
                 (:turned
                  (unless (< (%vlen (%cross-product axis way)) 1d-9) (error 'unknown-meeting))
                  (setf (sface-seen new) nil (sface-profile new) (%scurve-mapped (sface-profile face) #'point #'stretch)))
                 (t (error 'unknown-meeting)))
               new)))
    (mapcar #'stretched faces)))

(defun %shifted-faces (faces by)
  (let ((motion (%translation (first by) (second by) (third by)))) (loop for face in faces collect (funcall '%turned-solid-side face motion))))

(defun %parts-in-a-row (one other origin way)
  "The solids ONE and, beyond the plane through ORIGIN across WAY, OTHER, which was cut from it there, as one solid."
  (or (handler-case (let ((*parts-only-touch* t)) (%solids-together one other :union)) (unknown-meeting () nil))
      ;; all sides but the two where they were cut, when nothing is open then
      (labels ((there-p (point) (< (abs (%dot-product way (%v- point origin))) 1d-7))
               (others (faces sign)
                 (remove-if (lambda (face) (and (eq :plane (sface-kind face)) (there-p (sface-centre face))
                                                (< (- 1 1d-9) (* sign (%dot-product way (sface-axis face))))))
                            faces))
               (ends (faces)
                 (loop for face in faces
                       append (loop for loop in (sface-loops face) append (remove-if-not #'there-p (mapcar #'redge-from loop))) into points
                       finally (return (remove-duplicates points :test (lambda (p q) (< (%vlen (%v- p q)) 1d-5))))))
               ;; an edge there may be in more pieces on the other side
               (pieces (faces points)
                 (loop for face in faces
                       collect (let ((new (copy-solid-face face)))
                                 (setf (sface-loops new)
                                       (loop for loop in (sface-loops face)
                                             collect (loop for edge in loop
                                                           append (if (and (there-p (redge-from edge)) (there-p (%redge-at edge 1/2)) (there-p (redge-to edge)))
                                                                      (%redge-pieces edge (loop for point in points
                                                                                                collect (multiple-value-bind (part gap) (%nearest-part edge point)
                                                                                                          (if (< gap 1d-5) (%redge-at edge part) point))))
                                                                      (list edge)))))
                                 new))))
        (let* ((below (others one 1)) (above (others other -1)) (all (append (pieces below (ends above)) (pieces above (ends below)))))
          (and (< (length below) (length one)) (< (length above) (length other)) (%closed-faces-p all) all)))
      (error 'unknown-meeting)))

(defun %stretched-solid (faces from to length)
  "The solid FACES with LENGTH between the planes through FROM and TO across the way between them; what is behind FROM stays."
  (let* ((was (%vlen (%v- to from))) (way (%vunit (%v- to from))) (by (%v* (- length was) way)) (back (%v* -1 way)))
    (flet ((beside (faces origin normal)
             ;; NIL when nothing is there
             (when faces
               (multiple-value-bind (part none) (%solid-beside-plane faces origin normal)
                 (unless (or part none) (error 'unknown-meeting))
                 part))))
      (let* ((highs (loop for point in (mapcan #'%sface-box-points (copy-list faces)) collect (%dot-product way (%v- point from))))
             (low (reduce #'min highs)) (high (reduce #'max highs)))
        (cond ((<= high 1d-9) faces)
              ((<= (- was 1d-9) low) (%shifted-faces faces by))
              (t (let* ((before (and (< low -1d-9) (beside faces from back)))
                        (rest (if (< low -1d-9) (beside faces from way) faces))
                        (after (and (< (+ was 1d-9) high) (beside rest to way)))
                        (middle (if (< (+ was 1d-9) high) (beside rest to back) rest))
                        (made (and middle (%stretched-faces middle from way (/ length was)))))
                   (when before (setf made (if made (%parts-in-a-row before made from way) before)))
                   (when after
                     (let ((after (%shifted-faces after by))) (setf made (if made (%parts-in-a-row made after (%v+ from (%v* length way)) way) after))))
                   made)))))))

(defun %leaning-side-p (faces way)
  "Whether a side of FACES is neither along WAY nor across it, so that it has an edge where the stretched part begins."
  (notevery (lambda (face)
              (if (member (sface-kind face) '(:plane :cone))
                  (let ((up (abs (%dot-product way (sface-axis face)))))
                    (or (< up 1d-9) (and (< (- 1 1d-9) up) (or (eq :plane (sface-kind face)) (< (abs (%cone-slope face)) 1d-12)))))
                  nil))
            faces))

(defun %cmd-dmstretch (host tokens)
  "DMSTRETCH: solids, the two points of an axis, and the new length of what is between the planes across it there, or a point as
far from the first one; or Continuity, Swap fixed side."
  (let ((*answers* tokens))
    (catch 'no-more-answers
      (let ((solids (%solids-in (%answer-selection host))))
        (cond
          ((null solids) (%region-notice host "No solids selected."))
          (t
           (let ((from (%answer-point)) (to (%answer-point)) (smooth nil))
             (loop
               (multiple-value-bind (answer key) (%answer '(:number :point) '(:continuity "c" "continuity") '(:swap "s" "swap"))
                 (case key
                   (:continuity (setf smooth (eq :g1 (nth-value 1 (%answer '() '(:g0 "g0") '(:g1 "g1"))))))
                   (:swap (rotatef from to))
                   (t
                    (let ((length (cond ((consp answer) (%vlen (%v- (%3d answer) from))) (answer (abs (%num answer)))))
                          (was (%vlen (%v- to from))))
                      (when (and length (< 1d-9 length) (< 1d-9 was) (< 1d-9 (abs (- length was))))
                        (%report-edit-option "the length in DMSTRETCH" "an unknown command"
                                             "V27 makes the part between the two points as long; V25 also goes by the view")
                        (when (and smooth (some (lambda (solid) (%leaning-side-p (rest solid) (%vunit (%v- to from)))) solids))
                          (%region-notice host "DMSTRETCH: clautolisp makes no round transitions: G0 is used."))
                        (loop for (entity . faces) in solids
                              do (let ((made (with-solid-sides (host "DMSTRETCH") (%stretched-solid faces from to length))))
                                   (when made (%change-solid entity made)))))
                      (return))))))))))) 
    *answers*))

;;; --- sides picked by a point --------------------------------------------------------------------------------------

(defun %picks-sides-p (host) (logtest 2 (round (%num (%sysvar-value host "SELECTIONMODES" 0)))))

(defun %picked-point (token)
  "The point of the world of the pick TOKEN, a point or a list of an ename and a point; NIL for another."
  (let ((point (if (%entsel-token-p token) (second token) (%command-token-point token))))
    (when point (%world-of-pick point))))

(defun %side-in-view (host point)
  "(values SOLID SIDE FACES) of the flat side nearest to the viewer on the line of sight through POINT."
  (let ((way (%view-way host)) (best nil) (most nil))
    (when point
      (loop for (entity . faces) in (%solids-of-space host)
            do (dolist (face faces)
                 (let ((slope (if (eq :plane (sface-kind face)) (%dot-product way (sface-axis face)) 0)))
                   (unless (< (abs slope) 1d-9)
                     (let ((far (/ (%dot-product (sface-axis face) (%v- (sface-centre face) point)) slope)))
                       (when (and (or (null most) (< most far)) (%in-face-p face (%v+ point (%v* far way))))
                         (setf most far best (list entity face faces)))))))))
    (values-list best)))

(defun %answer-solid-side (host)
  "(values SOLID SIDE FACES) of the next point, or NIL for RETURN."
  (loop
    (let ((token (first *answers*)))
      (when (or (null token) (%note-input-end token)) (setf *answers* '()) (throw 'no-more-answers t))
      (pop *answers*)
      (when (equal "" token) (return nil))
      (multiple-value-bind (solid side faces) (%side-in-view host (%picked-point token))
        (when side (return (values solid side faces)))))))

(defun %solids-of-space (host)
  "((ENTITY . FACES) ...) of the solids of the space, in the order of the drawing."
  (%solids-in (remove-if-not (lambda (entity) (%in-active-space-p host entity)) (reverse (%selectable-entities host)))))

(defun %sides-in-one-plane-p (one other)
  (and (eq :plane (sface-kind one)) (eq :plane (sface-kind other))
       (< (%vlen (%cross-product (sface-axis one) (sface-axis other))) 1d-9)
       (< (abs (%dot-product (sface-axis one) (%v- (sface-centre other) (sface-centre one)))) 1d-6)))

(defun %sides-touch-p (one other)
  "Whether the flat sides ONE and OTHER, of two solids, lie on each other."
  (and (%sides-in-one-plane-p one other) (minusp (%dot-product (sface-axis one) (sface-axis other)))
       (let ((region (list (make-region-face :normal (sface-axis one) :loops (sface-loops one))))
             (turned (%turned-region (list (make-region-face :normal (sface-axis other) :loops (sface-loops other))))))
         (and (%combined-faces region turned :intersect) t))))

(defun %select-by-side (host tokens test)
  "One pick of a side: the other solids with a side for which TEST, with the picked one, is true are selected, and then its own."
  (let ((*answers* tokens))
    (catch 'no-more-answers
      (multiple-value-bind (solid side) (%answer-solid-side host)
        (when solid
          (let ((others (loop for (entity . faces) in (%solids-of-space host)
                              when (and (not (eq entity solid)) (some (lambda (face) (funcall test side face)) faces))
                                collect entity)))
            (%select-entities host (and others (append others (list solid))))))))
    ;; a RETURN after the pick is one for the next prompt of the products: the command is over
    *answers*))

(defun %select-entities (host entities)
  "ENTITIES are what is selected now, and the previous selection."
  (setf (cador-pickfirst host) (and entities (make-pickset :members entities))
        (cador-previous-selection host) (copy-list entities)))

(defun %cmd-select-aligned (host tokens)
  "SELECTALIGNEDSOLIDS, SELECTALIGNEDFACES: the solids with a side in the plane of the picked one. A script sees the solids only."
  (%select-by-side host tokens #'%sides-in-one-plane-p))

(defun %cmd-select-connected (host tokens)
  "SELECTCONNECTEDSOLIDS, SELECTCONNECTEDFACES: the solids that touch the picked side."
  (%select-by-side host tokens #'%sides-touch-p))

(defun %cmd-dmselectedges (host tokens)
  "DMSELECTEDGES: sides, where SELECTIONMODES has them picked, or solids, until RETURN. A script sees their solids."
  (let ((*answers* tokens))
    (catch 'no-more-answers
      (let ((solids '()))
        (if (%picks-sides-p host)
            (loop for solid = (%answer-solid-side host) while solid do (pushnew solid solids :test #'eq))
            (setf solids (reverse (mapcar #'first (%solids-in (%answer-selection host))))))
        (%select-entities host (reverse solids))))
    *answers*))

;;; --- TCONNECT -----------------------------------------------------------------------------------------------------

(defun %middle-of-side (side)
  (destructuring-bind (low high) (%box-of-points (loop for loop in (sface-loops side) append (loop for edge in loop collect (redge-from edge))))
    (%v* 1/2 (%v+ low high))))

(defun %nearest-side (side solids)
  "(values SOLID SIDE FACES) of the flat side of SOLIDS that is nearest to the middle of SIDE along its normal."
  (let ((middle (%middle-of-side side)) (way (sface-axis side)) (best nil) (most nil))
    (loop for (entity . faces) in solids
          do (dolist (face faces)
               (let ((slope (if (eq :plane (sface-kind face)) (%dot-product way (sface-axis face)) 0)))
                 (unless (< (abs slope) 1d-9)
                   (let ((far (/ (%dot-product (sface-axis face) (%v- (sface-centre face) middle)) slope)))
                     (when (and (< -1d-9 far) (or (null most) (< far most)) (%in-face-p face (%v+ middle (%v* far way))))
                       (setf most far best (list entity face faces))))))))
    (values-list best)))

(defun %connect-side (host solid side faces target-solid target target-faces)
  "SIDE of SOLID goes to the plane of the side TARGET; where KEEPCONNECTIONS is 1, what both solids have then goes from the other one."
  (when (and target (eq :plane (sface-kind side)))
    (let* ((axis (sface-axis target)) (surface (copy-solid-face target)))
      (when (minusp (%dot-product axis (sface-axis side))) (setf (sface-axis surface) (%v* -1 axis)))
      (setf (sface-loops surface) (sface-loops side))
      (let* ((made (with-solid-sides (host "TCONNECT") (%tweaked-solid faces (list (cons side surface)))))
             (keep (plusp (round (%num (%sysvar-value host "KEEPCONNECTIONS" 1)))))
             (rest (and made keep (with-known-meetings ("TCONNECT") (%solids-together target-faces made :subtract)))))
        (when made (%change-solid solid made))
        (when rest (%change-solid target-solid rest))))))

(defun %cmd-tconnect (host tokens)
  "TCONNECT: sides of solids until RETURN, then the side they go to, or RETURN, Connect to nearest; Disconnect is not done."
  (let ((*answers* tokens))
    (catch 'no-more-answers
      (if (not (%picks-sides-p host))
          (progn (%answer-selection host) (%region-notice host "Too few entities selected."))
          (let ((picks (loop for pick = (multiple-value-list (%answer-solid-side host)) while (first pick) collect pick)))
            (if (null picks)
                (%region-notice host "Too few entities selected.")
                (loop
                  (let ((token (first *answers*)))
                    (cond
                      ((and (stringp token) (%command-option-p token "d" "disconnect"))
                       (pop *answers*) (%region-notice host "TCONNECT: clautolisp does not disconnect sides."))
                      (t
                       (let ((target (if (and (stringp token) (%command-option-p token "c" "connect"))
                                         (progn (pop *answers*) nil)
                                         (multiple-value-list (%answer-solid-side host)))))
                         (loop for (solid side) in picks
                               do (let ((faces (%solid-faces (entity-handle-data solid))))
                                    ;; the sides are those of the solid as it is now
                                    (let ((side (find-if (lambda (face) (and (%sides-in-one-plane-p face side) (%near-points-p (%middle-of-side face) (%middle-of-side side)))) faces)))
                                      (when side
                                        (multiple-value-bind (other its-side its-faces)
                                            (if (first target)
                                                (values-list target)
                                                (%nearest-side side (remove solid (%solids-of-space host) :key #'first)))
                                          (when (and other (not (eq other solid)))
                                            (%connect-side host solid side faces other its-side its-faces))))))))
                       (return)))))))))
    *answers*))

(define-cador-command "DMSTRETCH" '%cmd-dmstretch)
(define-cador-command "TCONNECT" '%cmd-tconnect)
(define-cador-command "SELECTALIGNEDSOLIDS" '%cmd-select-aligned)
(define-cador-command "SELECTALIGNEDFACES" '%cmd-select-aligned)
(define-cador-command "SELECTCONNECTEDSOLIDS" '%cmd-select-connected)
(define-cador-command "SELECTCONNECTEDFACES" '%cmd-select-connected)
(define-cador-command "DMSELECTEDGES" '%cmd-dmselectedges)
