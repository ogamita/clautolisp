;;;; regions.lisp -- regions: what their ACIS text says, their numbers, REGION and AddRegion, UNION, SUBTRACT, INTERSECT
;;;; and Boolean, MASSPROP, and what they fall apart into. Measured in AutoCAD 2022, BricsCAD V25.2 and V27:
;;;; probes/sunset/probe-regions.lsp, -2.lsp and -3.lsp.
;;;;
;;;; A region is faces in one plane; a face has loops, the material at their left. An edge is a line, or a part of an
;;;; ellipse, a circle being one, that goes counterclockwise about its axis. The text is read when something is asked and
;;;; written when something is made, as the product writes it. An edge that is a spline (space-curves.lisp) is given only to those that
;;;; ask for such ones; to the others a region with it is one that cannot be read.

(in-package #:clautolisp.cador)

(defstruct (region-edge (:conc-name redge-))
  "FROM and TO are points of the world. A part of an ellipse has also CENTRE, MAJOR, RATIO and AXIS, and goes from the
parameter START on for SWEEP. TURNED: the edge of the text goes the other way. CURVE: the whole curve of space-curves.lisp that an
edge is which is neither a line nor an ellipse."
  from to centre major (ratio 1.0d0) axis (start 0.0d0) sweep turned curve)

(defstruct (region-face (:conc-name rface-)) normal loops)

(defconstant +turn+ (* 2 (coerce pi 'double-float)))
(defconstant +region-gap+ 1d-7 "Points nearer than this are the same one.")

;;; --- edges --------------------------------------------------------------------------------------------------------

(defun %redge-minor (edge) (%v* (redge-ratio edge) (%cross-product (redge-axis edge) (redge-major edge))))

(defun %redge-on (edge angle)
  (%v+ (redge-centre edge) (%v+ (%v* (cos angle) (redge-major edge)) (%v* (sin angle) (%redge-minor edge)))))

(defun %redge-at (edge part)
  "The point of EDGE at PART of its way, from 0 to 1."
  (cond ((redge-centre edge) (%redge-on edge (+ (redge-start edge) (* part (redge-sweep edge)))))
        ((redge-curve edge) (values (%scurve-values (redge-curve edge) (* part (%scurve-total (redge-curve edge))))))
        (t (%v+ (redge-from edge) (%v* part (%v- (redge-to edge) (redge-from edge)))))))

(defun %redge-way (edge part)
  "The derivative of %REDGE-AT."
  (cond ((redge-centre edge)
         (let ((angle (+ (redge-start edge) (* part (redge-sweep edge)))))
           (%v* (redge-sweep edge) (%v- (%v* (cos angle) (%redge-minor edge)) (%v* (sin angle) (redge-major edge))))))
        ((redge-curve edge)
         (let ((total (%scurve-total (redge-curve edge)))) (%v* total (nth-value 1 (%scurve-values (redge-curve edge) (* part total))))))
        (t (%v- (redge-to edge) (redge-from edge)))))

(defun %straight-p (edge) (not (or (redge-centre edge) (redge-curve edge))))

(defun %whole-redge-p (edge)
  (if (redge-curve edge) (scurve-closed (redge-curve edge)) (and (redge-centre edge) (< (- +turn+ 1d-9) (redge-sweep edge)))))

(defun %curve-redge (curve)
  (let* ((points (scurve-points curve)) (from (svref points 0)))
    (make-region-edge :curve curve :from from :to (if (scurve-closed curve) from (svref points (1- (length points)))))))

(defun %line-redge (from to) (make-region-edge :from (%3d from) :to (%3d to)))

(defun %conic-redge (centre major ratio axis start sweep)
  (let ((edge (make-region-edge :centre (%3d centre) :major (%3d major) :ratio (%num ratio) :axis (%3d axis) :start (%num start)
                                :sweep (%num sweep))))
    (setf (redge-from edge) (%redge-at edge 0)
          (redge-to edge) (if (%whole-redge-p edge) (redge-from edge) (%redge-at edge 1)))
    edge))

(defun %redge-part (edge from to)
  "The part of EDGE between FROM and TO, parts of its way."
  (cond ((redge-centre edge)
         (%conic-redge (redge-centre edge) (redge-major edge) (redge-ratio edge) (redge-axis edge)
                       (+ (redge-start edge) (* from (redge-sweep edge))) (* (- to from) (redge-sweep edge))))
        ((redge-curve edge) (let ((total (%scurve-total (redge-curve edge)))) (%curve-redge (%scurve-part (redge-curve edge) (* from total) (* to total)))))
        (t (%line-redge (%redge-at edge from) (%redge-at edge to)))))

(defun %reversed-redge (edge)
  (let ((new (copy-region-edge edge)))
    (setf (redge-from new) (redge-to edge) (redge-to new) (redge-from edge) (redge-turned new) (not (redge-turned edge)))
    (when (redge-curve edge) (setf (redge-curve new) (%scurve-reversed (redge-curve edge))))
    (when (redge-centre edge)
      (setf (redge-axis new) (%v* -1 (redge-axis edge)) (redge-start new) (- (+ (redge-start edge) (redge-sweep edge)))))
    new))

(defun %reversed-loop (loop) (reverse (mapcar #'%reversed-redge loop)))

(defun %mapped-redge (edge point vector)
  "EDGE after the similarity whose functions of points and of vectors are POINT and VECTOR."
  (let ((new (copy-region-edge edge)))
    (setf (redge-from new) (funcall point (redge-from edge)) (redge-to new) (funcall point (redge-to edge)))
    (when (redge-curve edge) (setf (redge-curve new) (%scurve-mapped (redge-curve edge) point vector)))
    (when (redge-centre edge)
      (let ((major (funcall vector (redge-major edge))) (minor (funcall vector (%redge-minor edge))))
        (setf (redge-centre new) (funcall point (redge-centre edge)) (redge-major new) major
              (redge-axis new) (%vunit (%cross-product major minor)))))
    new))

(defun %mapped-face (face point vector)
  "FACE after a similarity; one that mirrors turns the loops round, for the normal goes along."
  (let* ((normal (%vunit (funcall vector (rface-normal face)))) (axes (%plane-axes (rface-normal face)))
         (across (%cross-product (funcall vector (%plane->world axes '(1 0 0))) (funcall vector (%plane->world axes '(0 1 0)))))
         (loops (mapcar (lambda (loop) (mapcar (lambda (edge) (%mapped-redge edge point vector)) loop)) (rface-loops face))))
    (make-region-face :normal normal
                      :loops (if (minusp (%dot-product across normal)) (mapcar #'%reversed-loop loops) loops))))

;;; --- reading the text ---------------------------------------------------------------------------------------------

(defun %faces-of-records (records older &optional curves)
  "The faces of the typed RECORDS, or NIL when there is something else in them. In OLDER text the last edge comes first. CURVES: those
with edges that are splines too."
  (let ((records (coerce records 'vector)))
    (labels ((record (number) (if (< -1 number (length records)) (aref records number) (return-from %faces-of-records nil)))
             (field (record at) (cdr (nth (+ 3 at) (rest record))))
             (next (record) (field record 0))
             (is (record name) (or (equal (first record) name) (return-from %faces-of-records nil)))
             (vertex (number) (let ((vertex (record number))) (is vertex "vertex") (field (record (field vertex 2)) 0)))
             (edge (coedge)
               (is coedge "coedge")
               (let* ((edge (record (field coedge 3))) (curve (record (field edge 5)))
                      (backwards (equal "reversed" (field edge 6))) (start (field edge 1)) (end (field edge 3))
                      (made (cond
                              ((equal "straight-curve" (first curve)) (%line-redge (vertex (field edge 0)) (vertex (field edge 2))))
                              ((equal "intcurve-curve" (first curve))
                               (%curve-redge (or (and curves (%curve-of-record curve start end backwards)) (return-from %faces-of-records nil))))
                              (t
                                (progn (is curve "ellipse-curve")
                                       (when backwards (rotatef start end) (setf start (- start) end (- end)))
                                       (%conic-redge (field curve 0) (field curve 2) (field curve 3) (field curve 1)
                                                     start (- end start)))))))
                 (when (and backwards (redge-centre made)) (setf made (%reversed-redge made) (redge-turned made) nil))
                 (if (equal "reversed" (field coedge 4)) (%reversed-redge made) made)))
             (coedges (first)
               (let ((edges (loop with number = first for coedge = (record number)
                                  collect (edge coedge) do (setf number (next coedge)) until (= number first))))
                 (if older (append (rest edges) (list (first edges))) edges)))
             (loops (number)
               (loop until (minusp number)
                     collect (let ((loop (record number))) (is loop "loop") (setf number (next loop)) (coedges (field loop 1))))))
      (loop for record across records
            when (equal "face" (first record))
              collect (let* ((surface (record (field record 4))) (normal (field surface 1)))
                        (is surface "plane-surface")
                        (make-region-face :normal (if (equal "reversed" (field record 5)) (%v* -1 normal) normal)
                                          :loops (loops (field record 1))))))))

(defun %region-faces (data &optional curves)
  "The faces of the region of the groups DATA, or NIL when its text cannot be read, or has a spline and CURVES is not true."
  (let* ((lines (clautolisp.drawing:acis-plain-lines (clautolisp.drawing:acis-lines data)))
         (records (ignore-errors (clautolisp.drawing:acis-typed-records lines))))
    (and records (ignore-errors (%faces-of-records records (eql 0 (search "700 " (first lines))) curves)))))

(defun %region-p (entity) (eq :region (entity-handle-kind entity)))

;;; --- writing it ---------------------------------------------------------------------------------------------------

(defstruct (acis-node (:conc-name node-)) name fields number)

(defun %numbered-nodes (first)
  "The nodes that FIRST leads to, each level before the next one, with their numbers."
  (let ((queue first) (all '()) (next -1))
    (loop while queue
          do (let ((node (pop queue)))
               (unless (node-number node)
                 (setf (node-number node) (incf next)) (push node all)
                 (setf queue (append queue (remove-if-not #'acis-node-p (node-fields node)))))))
    (nreverse all)))

(defun %plane-u (normal)
  "The direction of the first parameter of a plane."
  (destructuring-bind (x y z) (mapcar #'abs normal)
    (cond ((and (>= z x) (>= z y)) (if (< (+ x y) 1d-12) '(1.0d0 0.0d0 0.0d0) (%vunit (%cross-product '(0 1 0) normal))))
          ((>= y x) (%vunit (%cross-product '(1 0 0) normal)))
          (t (%vunit (%cross-product '(0 0 1) normal))))))

(defun %edge-for-text (edge normal bricscad)
  "The part of an ellipse EDGE with the major axis and the start that the product gives it."
  (let* ((new (copy-region-edge edge)) (round (< (abs (- 1 (redge-ratio edge))) 1d-12))
         (radius (%vlen (redge-major edge))) (out (%v- (redge-from edge) (redge-centre edge))))
    (cond ((and bricscad round)
           (let* ((major (%v* radius (%plane->world (%plane-axes normal) '(1 0 0))))
                  (minor (%cross-product (redge-axis edge) major))
                  (start (atan (%dot-product out minor) (%dot-product out major))))
             (setf (redge-major new) major (redge-start new) (if (< (abs start) 1d-12) 0.0d0 start))))
          (bricscad)
          ((%whole-redge-p edge)
           (setf (redge-major new) (%v* -1 (if round out (redge-major edge)))
                 (redge-start new) (- (if round 0.0d0 (redge-start edge)) (/ +turn+ 2))))
          (round (setf (redge-major new) out (redge-start new) 0.0d0)))
    new))

(defun %middle-of-sides (face)
  "The centre of gravity of the edges of FACE, where the text has the origin of the plane."
  (let ((sum '(0.0d0 0.0d0 0.0d0)) (length 0.0d0) (only (first (first (rface-loops face)))))
    (when (and (null (rest (rface-loops face))) (redge-centre only) (%whole-redge-p only)) (return-from %middle-of-sides (redge-centre only)))
    (dolist (loop (rface-loops face) (%v* (/ length) sum))
      (dolist (edge loop)
        (%map-redge-places (lambda (point way weight)
                             (let ((weight (* weight (%vlen way)))) (incf length weight) (setf sum (%v+ sum (%v* weight point)))))
                           edge)))))

(defun %lines-of-body (body bricscad)
  "The lines of the text of the node BODY."
  (let ((nodes (%numbered-nodes (if bricscad (list body) (list (make-acis-node :name "asmheader") body)))))
    (append
     (if bricscad
         (list "700 0 1 0 "
               (format nil "@10 clautolisp @14 ACIS ~A NT @24 ~A "
                       (if (eql 27 (%current-dialect-version)) "35.0.1" "34.0.1") (%c-date (get-universal-time)))
               "1 9.9999999999999995e-007 1e-010 ")
         (list (format nil "22300 ~D 2 4          " (length nodes)) "10 clautolisp 21 ASM 227.7.10.65535 NT 0  "
               "1 9.999999999999999547e-07 1.000000000000000036e-10 "))
     (loop for node in nodes
           collect (if (equal "asmheader" (node-name node))
                       "asmheader $-1 -1 @14 227.7.10.65535 #"
                       (format nil "~A $-1 -1 $-1 ~{~A ~}#" (node-name node)
                               (loop for field in (node-fields node)
                                     unless (eq field :nothing)
                                       collect (cond ((acis-node-p field) (format nil "$~D" (node-number field)))
                                                     ((null field) "$-1")
                                                     (t field))))))
     (when bricscad (list "End-of-ACIS-data ")))))

(defun %region-lines (faces)
  "The lines of the text of a region of FACES."
  (let* ((bricscad (%bricscad-p)) (body (make-acis-node :name "body")))
    (labels ((text (number) (let ((number (+ 0.0d0 (%num number))))
                              (if bricscad
                                  (clautolisp.drawing:acis-number-text number 17 3)
                                  (clautolisp.drawing:acis-number-text number 19))))
             (triple (point) (format nil "~{~A~^ ~}" (mapcar #'text point)))
             (node (name &rest fields) (make-acis-node :name name :fields fields))
             (range (start end)
               (if start (list "F" (text start) "F" (text end)) (list "I" "I")))
             (loop-node (edges face next normal)
               ;; the vertex I is where the edge I starts
               (let* ((count (length edges)) (loop (make-acis-node :name "loop"))
                      (vertices (loop for edge in edges collect (node "vertex" nil nil (node "point" (triple (redge-from edge))))))
                      (coedges (loop repeat count collect (make-acis-node :name "coedge"))))
                 (flet ((of (list at) (nth (mod at count) list)))
                   (loop for edge in edges for at from 0 for coedge in coedges
                         do (let* ((own (if (redge-turned edge) (%reversed-redge edge) edge))
                                   (from (of vertices (if (redge-turned edge) (1+ at) at)))
                                   (to (of vertices (if (redge-turned edge) at (1+ at))))
                                   (own (if (redge-centre own) (%edge-for-text own normal bricscad) own))
                                   (length (%vlen (%v- (redge-to own) (redge-from own))))
                                   (total (and (redge-curve own) (%scurve-total (redge-curve own))))
                                   (curve (cond
                                            ((redge-curve own) (apply #'node "intcurve-curve" (%curve-fields (redge-curve own) #'text)))
                                            ((redge-centre own)
                                              (apply #'node "ellipse-curve" (triple (redge-centre own)) (triple (redge-axis own))
                                                     (triple (redge-major own)) (text (redge-ratio own))
                                                     (if (or bricscad (%whole-redge-p own))
                                                         (range nil nil)
                                                         (range (redge-start own) (+ (redge-start own) (redge-sweep own))))))
                                            (t (apply #'node "straight-curve" (triple (redge-from own))
                                                     (triple (%v* (/ length) (%v- (redge-to own) (redge-from own))))
                                                     (if bricscad (range nil nil) (range 0 length))))))
                                   (made (node "edge" from (text (if (redge-centre own) (redge-start own) 0))
                                               to (text (cond (total total) ((redge-centre own) (+ (redge-start own) (redge-sweep own))) (t length)))
                                               coedge curve "forward" "@7 unknown")))
                              (loop for vertex in (if (eq from to) (list from) (list from to)) for end from 0
                                    unless (first (node-fields vertex))
                                      do (setf (first (node-fields vertex)) made
                                               (second (node-fields vertex))
                                               (cond (bricscad :nothing) ((eq from to) "2") (t (format nil "~D" end)))))
                              (setf (node-fields coedge)
                                    (append (list (of coedges (1+ at)) (of coedges (1- at)) nil made
                                                  (if (redge-turned edge) "reversed" "forward") loop)
                                            (unless bricscad (list "0")) (list nil)))))
                   (setf (node-fields loop) (list next (of coedges (if bricscad -1 0)) face)))
                 loop))
             (lump-node (face next)
               (let* ((normal (rface-normal face)) (lump (make-acis-node :name "lump")) (shell (make-acis-node :name "shell"))
                      (made (make-acis-node :name "face")) (centre (%middle-of-sides face)) (loops nil))
                 (dolist (loop (reverse (rface-loops face))) (setf loops (loop-node loop made loops normal)))
                 (setf (node-fields lump) (list next shell body)
                       (node-fields shell) (list nil nil made nil lump)
                       (node-fields made) (list nil loops shell nil
                                                (node "plane-surface" (triple centre) (triple normal) (triple (%plane-u normal))
                                                      "forward_v" "I" "I" "I" "I")
                                                "forward" "double" "out"))
                 lump)))
      (let ((lumps nil))
        (dolist (face (reverse faces)) (setf lumps (lump-node face lumps)))
        (setf (node-fields body) (list lumps nil nil)))
      (%lines-of-body body bricscad))))

(defun %c-date (time)
  "TIME as asctime of C writes it."
  (multiple-value-bind (second minute hour day month year weekday) (decode-universal-time time)
    (format nil "~A ~A ~2,'0D ~2,'0D:~2,'0D:~2,'0D ~D" (nth weekday '("Mon" "Tue" "Wed" "Thu" "Fri" "Sat" "Sun"))
            (nth (1- month) '("Jan" "Feb" "Mar" "Apr" "May" "Jun" "Jul" "Aug" "Sep" "Oct" "Nov" "Dec"))
            day hour minute second year)))

(defvar *guid-random-state* nil "Made at the first use: a saved program would begin each run with the same numbers.")

(defun %region-guid ()
  (let ((*random-state* (or *guid-random-state* (setf *guid-random-state* (make-random-state t)))))
    (format nil "{~(~8,'0X-~4,'0X-4~3,'0X-~4,'0X-~12,'0X~)}" (random (ash 1 32)) (random (ash 1 16)) (random (ash 1 12))
            (+ #x8000 (random #x4000)) (random (ash 1 48)))))

(defun %region-data (host faces)
  "The groups of a new region of FACES."
  (append (list (cons 0 "REGION") (cons 100 "AcDbEntity") (cons 8 (%current-layer-name host)) (cons 100 "AcDbModelerGeometry")
                (cons 70 1))
          (clautolisp.drawing:acis-groups (%region-lines faces))
          (list (cons 290 1) (cons 2 (%region-guid)))))

(defun %put-region-faces (data faces) (clautolisp.drawing:with-acis-lines data (%region-lines faces)))

(defun %moved-region (data motion)
  (let ((faces (%region-faces data t)))
    (if faces
        (%put-region-faces data (mapcar (lambda (face)
                                          (%mapped-face face (lambda (point) (%move-point motion point))
                                                        (lambda (vector) (%move-vector motion vector))))
                                        faces))
        ;; one with edges that are not known here: only its transform
        (funcall '%moved-body data motion))))

;;; --- its numbers --------------------------------------------------------------------------------------------------

(defun %redge-box-points (edge)
  "Points whose box is that of EDGE."
  (append (list (redge-from edge) (redge-to edge))
          (when (redge-curve edge) (%scurve-box-points (redge-curve edge)))
          (when (redge-centre edge)
            (let ((major (redge-major edge)) (minor (%redge-minor edge)))
              (loop for axis from 0 below 3
                    for angle = (atan (nth axis minor) (nth axis major))
                    append (loop for at in (list angle (+ angle (/ +turn+ 2)))
                                 when (or (%whole-redge-p edge) (< (mod (- at (redge-start edge)) +turn+) (redge-sweep edge)))
                                   collect (%redge-on edge at)))))))

(defun %face-box-points (face) (mapcan (lambda (loop) (mapcan #'%redge-box-points loop)) (copy-list (rface-loops face))))

(defun %region-box-points (entity) (mapcan #'%face-box-points (%region-faces (entity-handle-data entity) t)))

(defparameter *gauss-places*
  '((0.1834346424956498d0 . 0.3626837833783620d0) (0.5255324099163290d0 . 0.3137066458778873d0)
    (0.7966664774136267d0 . 0.2223810344533745d0) (0.9602898564975363d0 . 0.1012285362903763d0))
  "Half of the places and weights of the rule of eight points.")

(defun %map-redge-places (function edge)
  "Call FUNCTION with a point of EDGE, the derivative there, and a weight, for an integral over it."
  (flet ((panel (from size)
           (loop for (place . weight) in *gauss-places*
                 do (dolist (side '(-1 1))
                      (let ((part (+ from (* size (+ 1/2 (/ (* side place) 2))))))
                        (funcall function (%redge-at edge part) (%redge-way edge part) (* weight size 1/2)))))))
    (if (redge-curve edge)
        ;; from node to node, several at a time where they are near to each other
        (let* ((places (scurve-places (redge-curve edge))) (total (%scurve-total (redge-curve edge))) (from 0.0d0))
          (loop for at across places for last from (1- (length places)) downto 0
                do (when (or (zerop last) (< (/ total 200) (- at from))) (when (< from at) (panel (/ from total) (/ (- at from) total))) (setf from at))))
        (let ((panels (if (redge-centre edge) (max 1 (ceiling (redge-sweep edge) (/ +turn+ 16))) 1)))
          (dotimes (panel panels) (panel (/ panel panels) (/ 1 panels)))))))

(defun %redge-length (edge)
  (cond ((redge-curve edge)
         (or (scurve-length (redge-curve edge))
             (setf (scurve-length (redge-curve edge))
                   (let ((sum 0.0d0)) (%map-redge-places (lambda (point way weight) (declare (ignore point)) (incf sum (* weight (%vlen way)))) edge) sum))))
        ((null (redge-centre edge)) (%vlen (%v- (redge-to edge) (redge-from edge))))
        ((< (abs (- 1 (redge-ratio edge))) 1d-12) (* (%vlen (redge-major edge)) (redge-sweep edge)))
        (t (let ((sum 0.0d0))
             (loop for at below 8
                   do (%map-redge-places (lambda (point way weight) (declare (ignore point)) (incf sum (* weight (%vlen way))))
                                         (%redge-part edge (/ at 8) (/ (1+ at) 8))))
             sum))))

(defun %loop-integrals (loop axes origin)
  "The integrals of 1, x, y, xx, yy and xy over what LOOP goes around, in the plane of AXES from ORIGIN on."
  (let ((sums (list 0.0d0 0.0d0 0.0d0 0.0d0 0.0d0 0.0d0)))
    (dolist (edge loop sums)
      (%map-redge-places
       (lambda (point way weight)
         (destructuring-bind ((x y z) (dx dy dz)) (list (%world->plane axes (%v- point origin)) (%world->plane axes way))
           (declare (ignore z dz))
           (setf sums (mapcar (lambda (sum value) (+ sum (* weight value))) sums
                              (list (/ (- (* x dy) (* y dx)) 2) (/ (* x x dy) 2) (- (/ (* y y dx) 2)) (/ (* x x x dy) 3)
                                    (- (/ (* y y y dx) 3)) (/ (* x x y dy) 2))))))
       edge))))

(defstruct (region-numbers (:conc-name rnumbers-))
  "AREA, PERIMETER, CENTROID, and SECOND, a function of two axes: the integral of the product of the coordinates."
  area perimeter centroid second)

(defun %numbers-of-faces (faces &key (point #'identity) (vector #'identity))
  "The numbers of FACES in the coordinates that POINT and VECTOR turn those of the world into."
  (let* ((normal (rface-normal (first faces))) (axes (%plane-axes normal))
         (origin (redge-from (first (first (rface-loops (first faces))))))
         (sums (reduce (lambda (a b) (mapcar #'+ a b))
                       (loop for face in faces
                             append (loop with same = (plusp (%dot-product normal (rface-normal face)))
                                          for loop in (rface-loops face)
                                          collect (let ((sums (%loop-integrals loop axes origin)))
                                                    (if same sums (mapcar #'- sums)))))))
         (area (first sums)) (x (/ (second sums) area)) (y (/ (third sums) area))
         (u (funcall vector (%plane->world axes '(1.0d0 0.0d0 0.0d0)))) (v (funcall vector (%plane->world axes '(0.0d0 1.0d0 0.0d0))))
         (centroid (%v+ (funcall point origin) (%v+ (%v* x u) (%v* y v))))
         (xx (- (fourth sums) (* area x x))) (yy (- (fifth sums) (* area y y))) (xy (- (sixth sums) (* area x y))))
    (make-region-numbers
     :area area :centroid centroid
     :perimeter (loop for face in faces sum (loop for loop in (rface-loops face) sum (reduce #'+ (mapcar #'%redge-length loop))))
     :second (lambda (i j &optional about-centroid)
               (+ (* xx (nth i u) (nth j u)) (* yy (nth i v) (nth j v))
                  (* xy (+ (* (nth i u) (nth j v)) (* (nth j u) (nth i v))))
                  (if about-centroid 0 (* area (nth i centroid) (nth j centroid))))))))

(defun %vector-into-ucs (vector) (%v- (%into-ucs vector) (%into-ucs '(0.0d0 0.0d0 0.0d0))))

(defun %region-numbers (host entity &key (in-plane nil))
  "The numbers of the region ENTITY, in the UCS on AutoCAD; NIL IN-PLANE and it not in the plane of the UCS there."
  (let ((faces (or (%region-faces (entity-handle-data entity) t)
                   (%automation-error "Automation Error. The ACIS data of this region has something that clautolisp does not know."))))
    (if (%bricscad-p)
        (%numbers-of-faces faces)
        (let* ((frame (%ucs-frame host)) (*command-ucs* frame)
               (normal (%vector-into-ucs (rface-normal (first faces))))
               (point (%into-ucs (redge-from (first (first (rface-loops (first faces))))))))
          (when (and in-plane (or (< (abs (third normal)) (- 1 1d-9)) (< 1d-6 (abs (third point)))))
            (%automation-error "Automation Error. The region is not in the plane of the UCS"))
          (%numbers-of-faces faces :point #'%into-ucs :vector #'%vector-into-ucs)))))

(defun %inertia-of-numbers (numbers &optional about-centroid)
  "(values IX IY XY): the moments about the axes X and Y, and the integral of xy."
  (flet ((of (i j) (funcall (rnumbers-second numbers) i j about-centroid)))
    (values (+ (of 1 1) (of 2 2)) (+ (of 0 0) (of 2 2)) (of 0 1))))

(defun %principal-axes (numbers)
  "((MOMENT DIRECTION) (MOMENT DIRECTION)) about the centroid; the first direction is the one nearer to X."
  (multiple-value-bind (ix iy xy) (%inertia-of-numbers numbers t)
    (let* ((small (* 1d-9 (max (abs ix) (abs iy))))
           ;; the matrix is (IX -XY) (-XY IY)
           (angle (if (< (abs xy) small) 0.0d0 (/ (atan (* -2 xy) (- ix iy)) 2)))
           ;; at 45 degrees BricsCAD has the first one to the left of X, AutoCAD to the right
           (near (if (%bricscad-p) 1d-9 -1d-9))
           (angle (cond ((< (+ (/ pi 4) near) angle) (- angle (/ pi 2))) ((< angle (+ (/ pi -4) near)) (+ angle (/ pi 2))) (t angle)))
           (c (cos angle)) (s (sin angle)))
      (flet ((moment (x y) (- (+ (* ix x x) (* iy y y)) (* 2 xy x y))))
        (list (list (moment c s) (list c s)) (list (moment (- s) c) (list (- s) c)))))))

(define-entity-property "Area" (:region) :get (progn data (rnumbers-area (%region-numbers host entity))))
(define-entity-property "Perimeter" (:region) :get (progn data (rnumbers-perimeter (%region-numbers host entity))))

(defun %number-variant (&rest numbers) (%wrap-com-point (mapcar #'%num numbers) :variant))

(define-entity-property "Centroid" (:region)
  :get (destructuring-bind (x y z) (rnumbers-centroid (%region-numbers host entity :in-plane t))
         (declare (ignore z))
         (%number-variant x y)))

(define-entity-property "Normal" (:region)
  :get (apply #'%number-variant (rface-normal (or (first (%region-faces data t)) (make-region-face :normal '(0 0 1))))))

(define-entity-property "MomentOfInertia" (:region)
  :get (multiple-value-bind (ix iy) (%inertia-of-numbers (%region-numbers host entity :in-plane t))
         (when (and (%bricscad-p) (< (abs (third (rface-normal (first (%region-faces data t))))) (- 1 1d-9)))
           (%automation-error "Automation Error 80200092; [IAcadRegion] Error accessing [MOMENTOFINERTIA] property. ErrIndex=0;~%Non coplanar geometry"))
         (%number-variant ix iy)))

(define-entity-property "ProductOfInertia" (:region)
  :get (- (nth-value 2 (%inertia-of-numbers (%region-numbers host entity :in-plane t)))))

(define-entity-property "PrincipalMoments" (:region)
  ;; V27 has a third one, 0
  :get (apply #'%number-variant (append (mapcar #'first (%principal-axes (%region-numbers host entity :in-plane t)))
                                        (when (and (%bricscad-p) (eql 27 (%current-dialect-version))) (list 0)))))

(define-entity-property "PrincipalDirections" (:region)
  :get (destructuring-bind ((i (a b)) (j (c d))) (%principal-axes (%region-numbers host entity :in-plane t))
         (declare (ignore i j))
         (if (%bricscad-p) (%number-variant a b c d) (%number-variant a c b d))))

(define-entity-property "RadiiOfGyration" (:region)
  :get (let ((numbers (%region-numbers host entity :in-plane t)))
         (multiple-value-bind (ix iy) (%inertia-of-numbers numbers)
           (%number-variant (sqrt (/ ix (rnumbers-area numbers))) (sqrt (/ iy (rnumbers-area numbers)))))))

;;; --- one region in another ----------------------------------------------------------------------------------------
;;;
;;; These work in the coordinates of the plane: an edge has z = 0 and its axis is (0 0 1) or (0 0 -1).

(defun %redge-place (edge point)
  "Which part of the way of EDGE is nearest to POINT, for one near it; less than 0 or more than 1 outside."
  (when (redge-curve edge) (return-from %redge-place (values (funcall '%nearest-part edge point))))
  (if (redge-centre edge)
      (let* ((out (%v- point (redge-centre edge))) (major (redge-major edge)) (minor (%redge-minor edge))
             (angle (atan (/ (%dot-product out minor) (%dot-product minor minor))
                          (/ (%dot-product out major) (%dot-product major major))))
             (way (mod (- angle (redge-start edge)) +turn+)))
        (when (< (/ (+ +turn+ (redge-sweep edge)) 2) way) (decf way +turn+))
        (/ way (redge-sweep edge)))
      (let ((way (%v- (redge-to edge) (redge-from edge))))
        (/ (%dot-product (%v- point (redge-from edge)) way) (%dot-product way way)))))

(defun %place-on-redge (edge point)
  "The part of the way of EDGE where POINT is, or NIL when it is not on it."
  (let* ((place (%redge-place edge point)) (part (max 0 (min 1 place))))
    (and (< (%vlen (%v- (%redge-at edge part) point)) +region-gap+) part)))

(defun %redge-curve (edge)
  "EDGE as a curve of intersect.lisp."
  (if (redge-centre edge)
      (let ((sign (signum (third (redge-axis edge)))) (major (redge-major edge)) (minor (%redge-minor edge)))
        (if (< (abs (- 1 (redge-ratio edge))) 1d-12)
            (%iw-arc-curve (redge-centre edge) (%vlen major)
                           (+ (atan (second major) (first major)) (* sign (redge-start edge))) (* sign (redge-sweep edge)) nil nil)
            (%make-iw-curve :shape :ellipse :center (redge-centre edge) :major (%flat major) :minor (%flat minor)
                            :start (redge-start edge) :sweep (redge-sweep edge))))
      (%iw-line-curve (redge-from edge) (redge-to edge) 0d0 1d0)))

(defun %flat-curves-cross (a b)
  "The points where the edges A and B, in the plane z = 0 and one of them a spline, cross each other: found on short chords of both."
  (flet ((places (edge)
           (let ((count (cond ((redge-curve edge) (max 64 (* 8 (%scurve-count (redge-curve edge)))))
                              ((redge-centre edge) (max 8 (ceiling (* 64 (redge-sweep edge)) +turn+)))
                              (t 1))))
             (loop for i to count for part = (/ i count 1.0d0) collect (cons part (%flat (%redge-at edge part))))))
         (side (p q r) (- (* (- (first q) (first p)) (- (second r) (second p))) (* (- (second q) (second p)) (- (first r) (first p)))))
         (refined (s u)
           (loop repeat 40
                 do (let* ((v (%redge-way a s)) (w (%redge-way b u)) (out (%v- (%redge-at b u) (%redge-at a s)))
                           (under (- (* (first v) (second w)) (* (second v) (first w)))))
                      (when (< (abs under) (* 1d-4 (%vlen v) (%vlen w))) (return nil))
                      (let ((ds (/ (- (* (first out) (second w)) (* (second out) (first w))) under))
                            (du (/ (- (* (first out) (second v)) (* (second out) (first v))) under)))
                        (setf s (max 0.0d0 (min 1.0d0 (+ s ds))) u (max 0.0d0 (min 1.0d0 (+ u du))))
                        (when (< (+ (abs ds) (abs du)) 1d-14) (return))))
                 finally (return))
           (let ((point (%redge-at a s))) (and (< (%vlen (%v- point (%redge-at b u))) +region-gap+) point))))
    (let ((chords (places b)) (found '()))
      (loop for ((s . p) (s* . q)) on (places a) while q
            do (let ((left (min (first p) (first q))) (right (max (first p) (first q))) (low (min (second p) (second q))) (high (max (second p) (second q))))
                 (loop for ((u . c) (u* . d)) on chords while d
                       do (when (and (<= left (max (first c) (first d))) (<= (min (first c) (first d)) right)
                                     (<= low (max (second c) (second d))) (<= (min (second c) (second d)) high)
                                     (not (plusp (* (side p q c) (side p q d)))) (not (plusp (* (side c d p) (side c d q)))))
                            (let ((point (refined (/ (+ s s*) 2) (/ (+ u u*) 2))))
                              (when point (pushnew point found :test (lambda (p q) (< (%vlen (%v- p q)) +region-gap+)))))))))
      found)))

(defun %redges-meet (a b)
  "The points where the edges A and B meet; when they lie on each other, their ends."
  (let ((ends (append (loop for end in (list (redge-from a) (redge-to a)) when (%place-on-redge b end) collect end)
                      (loop for end in (list (redge-from b) (redge-to b)) when (%place-on-redge a end) collect end))))
    (when (or (redge-curve a) (redge-curve b))
      (return-from %redges-meet (append ends (unless (%same-carrier-p a b) (%flat-curves-cross a b)))))
    (if (%same-carrier-p a b)
        ends
        (append ends (loop for point in (%iw-pair-points (%redge-curve a) (%redge-curve b) :autocad)
                           for flat = (list (%num (first point)) (%num (second point)) 0.0d0)
                           when (and (%place-on-redge a flat) (%place-on-redge b flat)) collect flat)))))

(defun %same-carrier-p (a b)
  "Whether the edges A and B are parts of one line or ellipse."
  (flet ((near (p q) (< (%vlen (%v- p q)) +region-gap+)))
    (cond ((or (redge-curve a) (redge-curve b))
           (and (redge-curve a) (redge-curve b) (eq (scurve-carrier (redge-curve a)) (scurve-carrier (redge-curve b)))))
          ((and (redge-centre a) (redge-centre b))
           (and (near (redge-centre a) (redge-centre b)) (< (abs (- (redge-ratio a) (redge-ratio b))) 1d-9)
                (if (< (abs (- 1 (redge-ratio a))) 1d-9)
                    (< (abs (- (%vlen (redge-major a)) (%vlen (redge-major b)))) +region-gap+)
                    (or (near (redge-major a) (redge-major b)) (near (redge-major a) (%v* -1 (redge-major b)))))))
          ((or (redge-centre a) (redge-centre b)) nil)
          (t (let ((way (%vunit (%v- (redge-to a) (redge-from a)))))
               (every (lambda (end) (< (%vlen (%cross-product way (%v- end (redge-from a)))) +region-gap+))
                      (list (redge-from b) (redge-to b))))))))

(defun %redge-pieces (edge points)
  "The parts of EDGE between the POINTS on it."
  (let* ((length (max 1d-300 (%redge-length edge))) (near (/ +region-gap+ length))
         (places (sort (loop for point in points for place = (%place-on-redge edge point)
                             when (and place (< near place (- 1 near))) collect place)
                       #'<))
         (places (loop with last = 0 for place in places
                       when (< near (- place last)) collect (setf last place)))
         ;; a spline is cut where it starts too on AutoCAD (probe-region-splines-2.lsp; BricsCAD goes on there), another curve when it has a corner there
         (whole (and (%whole-redge-p edge) (or (and (redge-curve edge) (or (and *seams-stay* (scurve-form (redge-curve edge))) (not (%smooth-end-p (redge-curve edge))))) (some (lambda (point) (< (%vlen (%v- point (redge-from edge))) +region-gap+)) points)))))
    (cond ((null places) (list edge))
          ;; a circle that is not cut where it starts goes on there
          ((and (%whole-redge-p edge) (not whole))
           (loop for (from to) on (append places (list (1+ (first places)))) while to collect (%redge-part edge from to)))
          (t (loop for (from to) on (append (list 0) places (list 1)) while to collect (%redge-part edge from to))))))

(defun %angle-seen (edge point)
  "The angle that EDGE turns through around POINT, which is not on it."
  (flet ((angle (from to)
           (let ((a (%v- from point)) (b (%v- to point)))
             (atan (- (* (first a) (second b)) (* (second a) (first b))) (+ (* (first a) (first b)) (* (second a) (second b)))))))
    (when (redge-curve edge)
      (return-from %angle-seen
        (loop with count = (* 4 (%scurve-count (redge-curve edge))) with last = (redge-from edge)
              for i from 1 to count for next = (%redge-at edge (/ i count)) sum (angle last next) do (setf last next))))
    (if (null (redge-centre edge))
        (angle (redge-from edge) (redge-to edge))
        (let* ((parts (max 1 (ceiling (redge-sweep edge) (/ +turn+ 4)))) (sign (signum (third (redge-axis edge))))
               (out (%v- point (redge-centre edge))) (major (redge-major edge)) (minor (%redge-minor edge))
               ;; where the ellipse is the circle of radius 1
               (x (/ (%dot-product out major) (%dot-product major major))) (y (/ (%dot-product out minor) (%dot-product minor minor)))
               (inside (< (+ (* x x) (* y y)) 1)))
          (loop for at below parts
                for from = (+ (redge-start edge) (* (/ at parts) (redge-sweep edge)))
                for to = (+ (redge-start edge) (* (/ (1+ at) parts) (redge-sweep edge)))
                for middle = (/ (+ from to) 2)
                sum (+ (angle (%redge-on edge from) (%redge-on edge to))
                       ;; between the chord and the curve the way round is the other one
                       (if (and inside (< (cos (/ (- to from) 2)) (+ (* x (cos middle)) (* y (sin middle))))) (* sign +turn+) 0)))))))

(defun %place-in-loops (loops point way)
  "Where POINT is to what LOOPS go around: :INSIDE, :OUTSIDE, or on an edge that goes along WAY, :SAME, or against it,
:OPPOSITE."
  (dolist (loop loops (if (< (/ +turn+ 2) (loop for loop in loops sum (loop for edge in loop sum (%angle-seen edge point))))
                          :inside
                          :outside))
    (dolist (edge loop)
      (let ((place (%place-on-redge edge point)))
        (when place
          (return-from %place-in-loops (if (plusp (%dot-product way (%redge-way edge place))) :same :opposite)))))))

(defun %chained-loops (pieces)
  "The loops that PIECES, edges with the material at their left, make; at a corner of several the one most to the left goes
on. A piece that leads nowhere is left out."
  (let ((left (copy-list pieces)) (loops '()))
    (flet ((near (p q) (< (%vlen (%v- p q)) (* 10 +region-gap+)))
           (turning (from to)
             ;; from -pi, a turn back, to pi
             (let* ((a (%redge-way from 1)) (b (%redge-way to 0))
                    (angle (atan (- (* (first a) (second b)) (* (second a) (first b)))
                                 (+ (* (first a) (first b)) (* (second a) (second b))))))
               (if (< (- pi (abs angle)) 1d-6) (- pi) angle))))
      (loop while left
            do (let* ((first (pop left)) (chain (list first)))
                 (loop
                   (when (near (redge-to (first chain)) (redge-from first)) (push (nreverse chain) loops) (return))
                   (let ((next nil) (most nil))
                     (dolist (piece left)
                       (when (near (redge-to (first chain)) (redge-from piece))
                         (let ((angle (turning (first chain) piece))) (when (or (null most) (< most angle)) (setf next piece most angle)))))
                     (unless next (return))
                     (setf left (remove next left :test #'eq))
                     (push next chain))))))
    (nreverse loops)))

(defun %joined-redges (a b)
  "The edge that A and B, which starts where it ends, are together, or NIL."
  (cond ((not (or (%same-carrier-p a b)
                  ;; followed between two pairs of surfaces that are the same ones beside it
                  (and (redge-curve a) (redge-curve b) (eq :meeting (first (scurve-carrier (redge-curve a)))) (eq :meeting (first (scurve-carrier (redge-curve b))))
                       (< (%vlen (%cross-product (%vunit (%redge-way a 1)) (%vunit (%redge-way b 0)))) 1d-5))))
         nil)
        ((redge-curve a)
         (when (and (not (eq :end (scurve-seam (redge-curve a)))) (not (eq :start (scurve-seam (redge-curve b))))
                    (< (%vlen (%v- (redge-to a) (redge-from b))) 1d-5) (plusp (%dot-product (%redge-way a 1) (%redge-way b 0)))
                    (< (%vlen (%cross-product (%vunit (%redge-way a 1)) (%vunit (%redge-way b 0)))) 1d-5))
           (%curve-redge (%scurves-joined (redge-curve a) (redge-curve b)))))
        ((redge-centre a)
         (when (plusp (%dot-product (redge-axis a) (redge-axis b)))
           (%conic-redge (redge-centre a) (redge-major a) (redge-ratio a) (redge-axis a) (redge-start a)
                         (let ((sweep (+ (redge-sweep a) (redge-sweep b)))) (if (< (- +turn+ 1d-9) sweep) +turn+ sweep)))))
        ((plusp (%dot-product (%redge-way a 1) (%redge-way b 0))) (%line-redge (redge-from a) (redge-to b)))))

(defun %joined-loop (loop)
  "LOOP with the edges that go on with each other as one."
  (let ((edges '()))
    (dolist (edge loop)
      (let ((joined (and edges (%joined-redges (first edges) edge))))
        (if joined (setf (first edges) joined) (push edge edges))))
    (setf edges (nreverse edges))
    (loop while (rest edges)
          do (let ((joined (%joined-redges (first (last edges)) (first edges))))
               (if joined (setf edges (cons joined (butlast (rest edges)))) (return))))
    (when (and (null (rest edges)) (%whole-redge-p (first edges)))
      ;; a whole circle starts at its right
      (let ((edge (first edges)))
        (when (and (redge-centre edge) (< (abs (- 1 (redge-ratio edge))) 1d-12))
          (setf edges (list (%conic-redge (redge-centre edge) (list (%vlen (redge-major edge)) 0 0) 1 (redge-axis edge) 0 +turn+))))))
    edges))

(defun %loop-area (loop) (first (%loop-integrals loop (%plane-axes '(0.0d0 0.0d0 1.0d0)) (redge-from (first loop)))))

(defun %faces-of-loops (loops)
  "The faces of LOOPS: those that turn left, each with the holes that are in it, its holes before it."
  (let* ((sized (loop for loop in loops collect (cons (%loop-area loop) loop)))
         (outer (remove-if-not #'plusp sized :key #'car)) (holes (remove-if-not #'minusp sized :key #'car))
         (places (loop for (area . loop) in holes
                       collect (let ((middle (%redge-at (first loop) 0.5d0)) (best nil))
                                 (dolist (entry outer (list best loop area))
                                   (when (and (or (null best) (< (car entry) (car best)))
                                              (not (eq :outside (%place-in-loops (list (cdr entry)) middle '(1 0 0)))))
                                     (setf best entry)))))))
    (loop for entry in outer
          collect (make-region-face :normal '(0.0d0 0.0d0 1.0d0)
                                    :loops (append (loop for (around hole) in places when (eq around entry) collect hole)
                                                   (list (cdr entry)))))))

(defun %combined-loops (one other operation)
  "The loops of the region of the loops ONE and OTHER together, by OPERATION: :UNION, :INTERSECT or :SUBTRACT."
  (let ((met (make-hash-table :test #'eq)) (*seams-stay* (not (%bricscad-p))))
    (dolist (a (apply #'append one))
      (dolist (b (apply #'append other))
        (let ((points (%redges-meet a b)))
          (when points (setf (gethash a met) (append points (gethash a met)) (gethash b met) (append points (gethash b met)))))))
    (flet ((pieces (loops around kept turned)
             (loop for edge in (apply #'append loops)
                   append (loop for piece in (%redge-pieces edge (gethash edge met))
                                when (member (%place-in-loops around (%redge-at piece 0.5d0) (%redge-way piece 0.5d0)) kept)
                                  collect (if turned (%reversed-redge piece) piece)))))
      (mapcar #'%joined-loop
              (%chained-loops
               (ecase operation
                 (:union (append (pieces one other '(:outside :same) nil) (pieces other one '(:outside) nil)))
                 (:intersect (append (pieces one other '(:inside :same) nil) (pieces other one '(:inside) nil)))
                 (:subtract (append (pieces one other '(:outside :opposite) nil) (pieces other one '(:inside) t)))))))))

(defun %in-plane-loops (faces axes height)
  "The loops of FACES in the plane of AXES at HEIGHT, the material at their left there."
  (loop for face in faces
        for same = (plusp (third (%world->plane axes (rface-normal face))))
        append (loop for loop in (rface-loops face)
                     for flat = (mapcar (lambda (edge)
                                          (%mapped-redge edge
                                                         (lambda (point) (%v- (%world->plane axes point) (list 0 0 height)))
                                                         (lambda (vector) (%world->plane axes vector))))
                                        loop)
                     collect (if same flat (%reversed-loop flat)))))

(defun %faces-out-of-plane (faces axes height)
  (mapcar (lambda (face)
            (%mapped-face face (lambda (point) (%plane->world axes (%v+ point (list 0 0 height))))
                          (lambda (vector) (%plane->world axes vector))))
          faces))

(defun %face-plane (faces)
  "(values AXES HEIGHT) of the plane of FACES."
  (let ((axes (%plane-axes (rface-normal (first faces)))))
    (values axes (third (%world->plane axes (redge-from (first (first (rface-loops (first faces))))))))))

(defun %coplanar-p (one other)
  (multiple-value-bind (axes height) (%face-plane one)
    (let ((normal (%world->plane axes (rface-normal (first other)))))
      (and (< (- 1 1d-9) (abs (third normal)))
           (< (abs (- height (third (%world->plane axes (redge-from (first (first (rface-loops (first other)))))))))
              1d-6)))))

(defun %combined-faces (one other operation)
  "The faces of the regions ONE and OTHER, in the same plane, together; NIL when nothing is left."
  (multiple-value-bind (axes height) (%face-plane one)
    (let ((edges (append (mapcan (lambda (face) (apply #'append (rface-loops face))) (copy-list one))
                         (mapcan (lambda (face) (apply #'append (rface-loops face))) (copy-list other)))))
      (dolist (edge edges) (setf (redge-turned edge) nil)))
    (%faces-out-of-plane (%faces-of-loops (%combined-loops (%in-plane-loops one axes height) (%in-plane-loops other axes height)
                                                           operation))
                         axes height)))

;;; --- a region of curves -------------------------------------------------------------------------------------------

(defun %redges-of-spans (vertices closed axes normal)
  "The edges between VERTICES, each ((X Y Z) . BULGE) in the plane of AXES, whose normal is NORMAL."
  (loop for ((from . bulge) (to)) on (if closed (append vertices (list (first vertices))) vertices)
        while to
        unless (< (%vlen (%v- to from)) 1d-12)
          collect (if (zerop bulge)
                      (%line-redge (%plane->world axes from) (%plane->world axes to))
                      (let* ((centre (%span-centre (%flat from) (%flat to) bulge)) (out (%v- (%flat from) centre))
                             (middle (append centre (list (third from)))))
                        (%conic-redge (%plane->world axes middle) (%plane->world axes (append out (list 0))) 1
                                      (%v* (signum bulge) normal) 0 (abs (* 4 (atan bulge))))))))

(defun %redges-of-spline (entity)
  "(values EDGES NORMAL) of a SPLINE in a plane, one edge from each corner to the next; NORMAL is NIL for an open one."
  (let* ((form (%spline-form entity)) (curves (and form (%scurves-of-form form)))
         (points (loop for curve in curves append (coerce (scurve-points curve) 'list)))
         (normal (and curves (%plane-normal-of-points (map 'list (lambda (control) (%v* (/ (fourth control)) (subseq control 0 3))) (sf-controls form))))))
    (when normal
      (values (mapcar #'%curve-redge curves)
              (when (< (%vlen (%v- (first points) (first (last points)))) +region-gap+)
                (destructuring-bind (x y z) normal
                  (if (minusp (cond ((< 1d-9 (abs z)) z) ((< 1d-9 (abs y)) y) (t x))) (%v* -1 normal) normal)))))))

(defun %redges-of-curve (host entity &key splines)
  "(values EDGES NORMAL) of the curve ENTITY, or NIL for what makes no region. A spline is not known here, but with SPLINES."
  (let* ((data (entity-handle-data entity)) (normal (%vunit (%3d (or (%group data 210) '(0 0 1))))) (axes (%plane-axes normal)))
    (flet ((place (point) (%plane->world axes point))
           (spans (vertices closed) (%redges-of-spans vertices closed axes normal)))
      (case (entity-handle-kind entity)
        (:line (let ((from (%3d (%group data 10))) (to (%3d (%group data 11))))
                 (unless (< (%vlen (%v- to from)) 1d-12) (list (%line-redge from to)))))
        ((:circle :arc)
         (let* ((radius (%num (%group data 40))) (whole (eq :circle (entity-handle-kind entity)))
                (start (if whole 0.0d0 (%num (%group data 50)))) (end (if whole +turn+ (%num (%group data 51)))))
           (values (list (%conic-redge (place (%3d (%group data 10))) (place (list radius 0 0)) 1 normal start
                                       (if whole +turn+ (let ((sweep (mod (- end start) +turn+))) (if (zerop sweep) +turn+ sweep)))))
                   normal)))
        (:ellipse
         (let* ((start (%num (%group data 41 0))) (sweep (mod (- (%num (%group data 42 +turn+)) start) +turn+)))
           (values (list (%conic-redge (%3d (%group data 10)) (%3d (%group data 11)) (%num (%group data 40)) normal start
                                       (if (or (< sweep 1d-9) (< (- +turn+ sweep) 1d-9)) +turn+ sweep)))
                   normal)))
        (:lwpolyline
         (let ((height (%num (%group data 38 0))) (vertices '()))
           (loop for (code . value) in data
                 do (case code
                      (10 (push (cons (list (%num (first value)) (%num (second value)) height) 0.0d0) vertices))
                      (42 (when vertices (setf (cdr (first vertices)) (%num value))))))
           (values (spans (nreverse vertices) (logtest 1 (%group data 70 0))) normal)))
        (:spline (when splines (%redges-of-spline entity)))
        (:polyline
         (let ((twin (and (not (logtest (+ 8 16 64) (%group data 70 0))) (%old-polyline-twin host entity))))
           (and twin (%redges-of-curve host twin))))))))

(defun %closed-chain-p (edges) (< (%vlen (%v- (redge-to (first (last edges))) (redge-from (first edges)))) +region-gap+))

(defun %plane-of-redges (edges)
  "The normal of the plane of EDGES, one that goes up, or NIL when they have none."
  (let* ((points (loop for edge in edges append (list (redge-from edge) (%redge-at edge 0.5d0) (redge-to edge))))
         (normal (%plane-normal points)))
    (when normal
      (destructuring-bind (x y z) normal
        (let ((leading (cond ((< 1d-9 (abs z)) z) ((< 1d-9 (abs y)) y) (t x)))) (if (minusp leading) (%v* -1 normal) normal))))))

(defun %spline-crosses-itself-p (edge)
  "Whether EDGE, a spline in the plane z = 0, meets itself."
  (let* ((count (* 16 (%scurve-count (redge-curve edge)))) (points (loop for i to count collect (%flat (%redge-at edge (/ i count))))))
    (flet ((side (a b c) (- (* (- (first b) (first a)) (- (second c) (second a))) (* (- (second b) (second a)) (- (first c) (first a))))))
      (loop for (a b . more) on points for i from 0 while more
              thereis (loop for (c d) on more for j from (+ i 2) while d
                              thereis (and (not (and (= i 0) (= j (1- count)) (%whole-redge-p edge)))
                                           (minusp (* (side a b c) (side a b d))) (minusp (* (side c d a) (side c d b)))))))))

(defun %crossing-redges-p (edges)
  "Whether two of EDGES, in the plane z = 0, meet elsewhere than at the ends of both, or one meets itself."
  (loop for (a . others) on edges
          thereis (or (and (redge-curve a) (%spline-crosses-itself-p a))
                  (some (lambda (b)
                          (some (lambda (point)
                                  (flet ((end-p (edge) (or (< (%vlen (%v- point (redge-from edge))) (* 10 +region-gap+))
                                                           (< (%vlen (%v- point (redge-to edge))) (* 10 +region-gap+)))))
                                    (not (and (end-p a) (end-p b)))))
                                (%redges-meet a b)))
                        others))))

(defun %cells-of-redges (edges)
  "The loops, turning left, of the least areas that EDGES, in the plane z = 0, bound where they cross each other."
  (let* ((pieces (loop for edge in edges
                       append (%redge-pieces edge (loop for other in edges unless (eq other edge) append (%redges-meet edge other)))))
         (pieces (loop for again = pieces then rest
                       for rest = (remove-if-not
                                   (lambda (piece)
                                     (flet ((joined-p (end)
                                              (some (lambda (other)
                                                      (and (not (eq other piece))
                                                           (or (< (%vlen (%v- end (redge-from other))) (* 10 +region-gap+))
                                                               (< (%vlen (%v- end (redge-to other))) (* 10 +region-gap+)))))
                                                    again)))
                                       (and (joined-p (redge-from piece)) (joined-p (redge-to piece)))))
                                   again)
                       when (= (length rest) (length again)) return rest)))
    (remove-if-not #'plusp (%chained-loops (append pieces (mapcar #'%reversed-redge pieces))) :key #'%loop-area)))

(defun %ordered-chain (edges)
  "The EDGES of one loop from the last one on, in its direction, or NIL when an end has not just one other: they are in
one plane, and go round to the left in it."
  (flet ((near (p q) (< (%vlen (%v- p q)) (* 10 +region-gap+))))
    (let* ((first (first (last edges))) (left (remove first edges)) (chain (list first)))
      (loop while left
            do (let* ((end (redge-to (first chain)))
                      (next (remove-if-not (lambda (edge) (or (near end (redge-from edge)) (near end (redge-to edge)))) left)))
                 (when (or (null next) (rest next)) (return-from %ordered-chain nil))
                 (setf left (remove (first next) left))
                 (push (if (near end (redge-from (first next))) (first next) (%reversed-redge (first next))) chain)))
      (setf chain (nreverse chain))
      (and (%closed-chain-p chain) chain))))

(defun %groups-of-redges (edges)
  "EDGES in groups that hang together by their ends, or, on BricsCAD, where they cross."
  (let ((groups '()) (touch (%bricscad-p)))
    (dolist (edge edges (nreverse (mapcar #'nreverse groups)))
      (flet ((joined-p (other)
               (or (loop for p in (list (redge-from edge) (redge-to edge))
                           thereis (loop for q in (list (redge-from other) (redge-to other))
                                           thereis (< (%vlen (%v- p q)) (* 10 +region-gap+))))
                   (and touch (let ((normal (%plane-of-redges (list edge other))))
                                (and normal
                                     (let* ((axes (%plane-axes normal)) (height (third (%world->plane axes (redge-from edge)))))
                                       (flet ((flat (edge)
                                                (%mapped-redge edge (lambda (point) (%v- (%world->plane axes point) (list 0 0 height)))
                                                               (lambda (vector) (%world->plane axes vector)))))
                                         (%redges-meet (flat edge) (flat other))))))))))
        (let ((mine (remove-if-not (lambda (group) (some #'joined-p group)) groups)))
          (setf groups (cons (cons edge (apply #'append mine)) (set-difference groups mine))))))))

(defun %from-last-object (loop turned chain)
  "LOOP, a CHAIN of single curves that begins with the last one of them, or ends with it when it was TURNED, from there on;
BricsCAD writes the last edge first."
  (cond ((or (not chain) (eq (not turned) (not (%bricscad-p)))) loop)
        (turned (append (last loop) (butlast loop)))
        (t (append (rest loop) (list (first loop))))))

(defun %face-of-chain (edges normal cells)
  "The faces that EDGES, a closed chain or, with CELLS, any edges, bound: a list, empty when they make none."
  (let ((normal (or normal (%plane-of-redges edges))))
    (when normal
      (let* ((axes (%plane-axes normal)) (height (third (%world->plane axes (redge-from (first edges)))))
             (flat (mapcar (lambda (edge)
                             (%mapped-redge edge (lambda (point) (%v- (%world->plane axes point) (list 0 0 height)))
                                            (lambda (vector) (%world->plane axes vector))))
                           edges)))
        (when (every (lambda (edge) (every (lambda (point) (< (abs (third point)) 1d-6))
                                           (if (redge-curve edge) (scurve-points (redge-curve edge)) (list (redge-from edge) (redge-to edge)))))
                     flat)
          (let ((loops (cond ((and (null (rest flat)) (%whole-redge-p (first flat)) (not (and (redge-curve (first flat)) (%spline-crosses-itself-p (first flat))))) (list flat))
                             ((%crossing-redges-p flat)
                              (%report-crossing) (and (%bricscad-p) (%cells-of-redges flat)))
                             (cells (let ((chain (%ordered-chain flat)))
                                      (cond (chain (list chain)) ((%bricscad-p) (%cells-of-redges flat)))))
                             (t (list flat)))))
            (loop for loop in loops
                  for area = (%loop-area loop)
                  unless (< (abs area) 1d-12)
                    append (%faces-out-of-plane
                            (list (make-region-face :normal '(0.0d0 0.0d0 1.0d0)
                                                    :loops (list (%from-last-object (if (minusp area) (%reversed-loop loop) loop)
                                                                                    (and cells (minusp area)) cells))))
                            axes height))))))))

(defun %report-crossing ()
  (%report-edit-option "curves that cross each other for REGION" "they make no region" "each area that they bound is a region"))

(defun %regions-of-curves (host entities &key splines)
  "((FACES . ENTITIES) ...), one for each region that the curves ENTITIES make, those that are splines only with SPLINES."
  (let ((found '()) (loose '()))
    (dolist (entity entities)
      (multiple-value-bind (edges normal) (%redges-of-curve host entity :splines splines)
        (cond ((null edges))
              ((or (%whole-redge-p (first edges)) (and (rest edges) (%closed-chain-p edges)))
               (loop for face in (%face-of-chain edges normal nil) do (push (list (list face) entity) found)))
              (t (dolist (edge edges) (push (cons edge entity) loose))))))
    (setf loose (nreverse loose))
    (dolist (group (%groups-of-redges (mapcar #'car loose)))
      (loop for face in (and (rest group) (%face-of-chain group nil t))
            do (push (cons (list face) (remove-duplicates (loop for edge in group collect (cdr (assoc edge loose))))) found)))
    (nreverse found)))

;;; --- commands -----------------------------------------------------------------------------------------------------

(defun %region-notice (host control &rest arguments)
  (when (%cador-cmdecho-on-p host) (apply #'%say control arguments)))

(defun %cmd-region (host tokens)
  "REGION: curves. Each closed one, and each chain of the others, becomes a region and goes away unless DELOBJ is 0."
  (multiple-value-bind (entities rest) (%command-selection host tokens :groups :single)
    (unless (%input-ended-early-p)
      (let ((found (%regions-of-curves host entities :splines t)))
        (%region-notice host "~D loop~:P extracted." (length found))
        (%region-notice host "~D Region~:P created." (length found))
        (loop with erased = '()
              for (faces . sources) in found
              do (dolist (source (if (eql 0 (%sysvar-value host "DELOBJ" 3)) '() sources))
                   (unless (member source erased) (push source erased) (%erase-entity-and-run host source)))
                 (%host-add-entity host (%region-data host faces) 'command))))
    rest))

(defun %regions-in (entities)
  "((ENTITY . FACES) ...) of those of ENTITIES that are regions that can be read."
  (loop for entity in entities
        for faces = (and (%region-p entity) (%region-faces (entity-handle-data entity) t))
        when faces collect (cons entity faces)))

(defun %without-own-colour (data)
  "DATA without a colour: that of a solid or a region goes to its faces when it is put together with another one (measured on
2026-12-26, probe-solid-booleans-2.lsp)."
  (%drop-groups data 62 420 430))

(defun %combine-regions (host regions others operation)
  "Make the first of REGIONS what all of them, less or in common with OTHERS, are; the rest go away. A NIL result: it too."
  (let* ((first (first regions)) (faces (rest first)))
    (loop for (nil . more) in (rest regions)
          while faces
          do (setf faces (%combined-faces faces more (if (eq operation :intersect) :intersect :union))))
    (loop for (nil . more) in others while faces do (setf faces (%combined-faces faces more :subtract)))
    (loop for (entity) in (append (rest regions) others) do (%erase-entity-and-run host entity))
    (cond (faces
           (setf (entity-handle-data (first first)) (%put-region-faces (%without-own-colour (entity-handle-data (first first))) faces))
           (%note-entity-modified (first first)))
          (t (%region-notice host "Null region created - deleted.")
             (%erase-entity-and-run host (first first))))
    faces))

(defun %massprop-lines (host faces)
  "The lines that MASSPROP writes about FACES."
  (let* ((numbers (%numbers-of-faces faces :point #'%into-ucs :vector #'%vector-into-ucs))
         (box (%box-of-points (mapcar #'%into-ucs (mapcan #'%face-box-points (copy-list faces)))))
         (centroid (rnumbers-centroid numbers))
         (flat (and (< (- 1 1d-9) (abs (third (%vector-into-ucs (rface-normal (first faces))))))
                    (< (abs (third centroid)) 1d-6))))
    (labels ((text (number) (%length-text (%num number) host))
             (ranges (axes)
               (loop for axis in axes for name = (nth axis '("X" "Y" "Z")) for label = "Bounding box:" then ""
                     collect (format nil "~25A~A: ~A  --  ~A" label name (text (nth axis (first box))) (text (nth axis (second box))))))
             (pair (label x y) (list (format nil "~25AX: ~A" label (text x)) (format nil "~25AY: ~A" "" (text y)))))
      (append
       (list "" " ----------------   REGIONS   ----------------" ""
             (format nil "~25A~A" "Area:" (text (rnumbers-area numbers))) (format nil "~25A~A" "Perimeter:" (text (rnumbers-perimeter numbers))))
       (ranges (if flat '(0 1) '(0 1 2)))
       (pair "Centroid:" (first centroid) (second centroid))
       (unless flat (list (format nil "~25AZ: ~A" "" (text (third centroid)))))
       (when flat
         (multiple-value-bind (ix iy xy) (%inertia-of-numbers numbers)
           (append (pair "Moments of inertia:" ix iy) (list (format nil "~25AXY: ~A" "Product of inertia:" (text (- xy))))
                   (pair "Radii of gyration:" (sqrt (/ ix (rnumbers-area numbers))) (sqrt (/ iy (rnumbers-area numbers))))
                   (list "Principal moments and X-Y directions about centroid:")
                   (loop for (moment direction) in (%principal-axes numbers) for name in '("I" "J")
                         collect (format nil "~25A~A: ~A along [~{~A~^ ~}]" "" name (text moment) (mapcar #'text direction))))))))))

(defun %cmd-massprop (host tokens)
  "MASSPROP: regions in one plane; then whether to write what it says to a file, and that file."
  (multiple-value-bind (entities rest) (%command-selection host tokens :groups :single)
    (let* ((regions (%regions-in entities)) (plane (rest (first regions)))
           (faces (loop for (nil . faces) in regions when (%coplanar-p plane faces) append faces))
           (solids (loop for entity in entities when (funcall '%solid-p entity) append (funcall '%solid-faces (entity-handle-data entity) t))))
      (cond ((%input-ended-early-p))
            ((not (or faces solids)) (%region-notice host "No solids or regions selected."))
            (t (let ((lines (append (and solids (funcall '%solid-massprop-lines host solids)) (and faces (%massprop-lines host faces)))))
                 (dolist (line lines) (%say "~A" line))
                 (cond ((%note-input-end (first rest)))
                       ((%command-option-p (pop rest) "y" "yes")
                        (let ((name (unless (%note-input-end (first rest)) (%answer-text (pop rest)))))
                          (when (and name (string/= "" name) (not (%input-ended-early-p)))
                            (let ((path (if (pathname-type name) name (concatenate 'string name ".mpr"))))
                              (with-open-file (out (uiop:parse-native-namestring path)
                                                   :direction :output :if-exists :supersede :external-format :utf-8)
                                (dolist (line lines) (write-line line out))))))))))))
    rest))

(define-cador-command "REGION" '%cmd-region)
(define-cador-command "MASSPROP" '%cmd-massprop)

;;; --- what it falls apart into -------------------------------------------------------------------------------------

(defun %redge-groups (edge normal)
  "The groups of the curve that EDGE of a face of NORMAL becomes."
  (flet ((entity (type class &rest groups)
           (list* (cons 0 type) (cons 100 class) groups)))
    (let ((edge (if (redge-turned edge) (%reversed-redge edge) edge)) (up '((210 0.0d0 0.0d0 1.0d0))))
      (cond ((redge-curve edge) (%curve-spline-groups (redge-curve edge)))
            ((null (redge-centre edge)) (append (entity "LINE" "AcDbLine" (cons 10 (redge-from edge)) (cons 11 (redge-to edge))) up))
            ((< (abs (- 1 (redge-ratio edge))) 1d-12)
             (let* ((whole (%whole-redge-p edge))
                    ;; a circle of BricsCAD keeps its own axis
                    (normal (if (and whole (%bricscad-p)) (redge-axis edge) normal))
                    (axes (%plane-axes normal)) (centre (%world->plane axes (redge-centre edge))) (radius (%vlen (redge-major edge))))
               (flet ((angle (point) (let ((out (%v- (%world->plane axes point) centre))) (mod (atan (second out) (first out)) +turn+))))
                 (if whole
                     (append (entity "CIRCLE" "AcDbCircle" (cons 10 centre) (cons 40 radius)) (list (cons 210 normal)))
                     (let ((from (angle (redge-from edge))) (to (angle (redge-to edge))))
                       (when (minusp (%dot-product normal (redge-axis edge))) (rotatef from to))
                       (append (entity "ARC" "AcDbCircle" (cons 10 centre) (cons 40 radius)) (list (cons 210 normal))
                               (list (cons 100 "AcDbArc") (cons 50 from) (cons 51 to))))))))
            (t (let* ((same (plusp (%dot-product normal (redge-axis edge)))) (start (redge-start edge))
                      (end (+ start (redge-sweep edge)))
                      (from (if same start (- end))) (whole (%whole-redge-p edge)))
                 (entity "ELLIPSE" "AcDbEllipse" (cons 10 (redge-centre edge)) (cons 11 (redge-major edge)) (cons 210 normal)
                         (cons 40 (redge-ratio edge)) (cons 41 (if whole 0.0d0 (mod from +turn+)))
                         (cons 42 (if whole +turn+ (+ (mod from +turn+) (redge-sweep edge)))))))))))

(defun %loop-as-written (loop) (if (%bricscad-p) (append (last loop) (butlast loop)) loop))

(defun %region-curves (data)
  "The groups of the curves around all the faces of the region of DATA."
  (loop for face in (%region-faces data t)
        append (loop for loop in (rface-loops face)
                     append (loop for edge in (%loop-as-written loop) collect (%redge-groups edge (rface-normal face))))))

(defun %region-parts (host data)
  "The groups of what a region explodes into: regions when it has several faces, else its curves."
  (let ((faces (%region-faces data t)))
    (if (rest faces)
        (loop for face in faces
              collect (remove-if (lambda (pair) (or (equal pair '(100 . "AcDbEntity")) (eql 8 (car pair)))) (%region-data host (list face))))
        ;; AutoCAD gives the lines the normal of the region
        (let ((normal (rface-normal (first faces))))
          (loop for groups in (%region-curves data)
                collect (if (and (not (%bricscad-p)) (equal "LINE" (cdr (assoc 0 groups))) (not (%looks-up-p normal)))
                            (%put-group groups 210 (%3d normal))
                            groups))))))

;;; --- ActiveX ------------------------------------------------------------------------------------------------------

(defun %add-region (host owner curves)
  "AddRegion: the regions of the array CURVES, which stay. AutoCAD has them from the last curve on."
  (let* ((entities (loop for curve in (or (ignore-errors (%com-list curves)) (%invalid-argument "AddRegion" "array of objects"))
                         for handle = (ignore-errors (%vla-handle host curve))
                         for entity = (and handle (cador-find-entity-by-handle host handle))
                         collect (or entity (%invalid-argument "AddRegion" "object"))))
         (found (%regions-of-curves host entities :splines t)))
    (unless found (%automation-error "Automation Error. Invalid input: the curves of AddRegion bound no area"))
    (let ((made (loop for (faces) in (if (%bricscad-p) found (reverse found))
                      collect (cador-find-entity-by-handle
                               host (ename->handle (%create-entity host owner (%region-data host faces) "AddRegion") "AddRegion" host)))))
      (%entities-variant host made))))

(defun %region-explode (host entity)
  "The method Explode of a region, which stays."
  (%entities-variant host
                     (loop for groups in (%region-parts host (entity-handle-data entity))
                           collect (let* ((look (remove-if (lambda (pair) (assoc (car pair) (rest groups))) (%look-of entity)))
                                          (new (clautolisp.drawing:add-entity
                                                (cador-active-drawing host)
                                                (list* (first groups) (cons 100 "AcDbEntity") (append look (rest groups)))
                                                :block (entity-handle-block entity))))
                                     (%signal-entity-appended new)
                                     new))))

;;; --- what the inquiries say ---------------------------------------------------------------------------------------

(define-lister ("REGION") (entity data)
  (let ((faces (%region-faces data t)))
    (when faces
      (let ((numbers (%numbers-of-faces faces)) (box (%box-of-points (mapcar #'%in-ucs (mapcan #'%face-box-points (copy-list faces))))))
        (%say-item "Area" (%length-text (rnumbers-area numbers)))
        (%say-item "Perimeter" (%length-text (rnumbers-perimeter numbers)))
        (loop for label in '("Bounding Box:    Lower Bound" "                 Upper Bound") for point in box
              do (%say "~A ~A" label (%loose-point-field point)))))))
