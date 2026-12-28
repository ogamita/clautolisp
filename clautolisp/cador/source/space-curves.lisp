;;;; space-curves.lisp -- the curves where the sides of a solid meet that are no lines, circles or ellipses.
;;;;
;;;; Such a curve is a row of places with a point and a derivative at each: a cubic from one to the next, which is what a
;;;; spline of degree 3 with double knots is, as the text of a solid has it. Both edges that go along one share a carrier.

(in-package #:clautolisp.cador)

(defstruct (space-curve (:conc-name scurve-))
  "POINTS, WAYS and PLACES are vectors: a point, the derivative there, and the parameter, which begins with 0. CARRIER is the
same for all parts of one curve. LENGTH is kept once it is known. CONIC: it is a part of a parabola or hyperbola, which a file has
as a spline of degree 2. FORM: the spline, a SPLINE-FORM whose parameter begins with 0 too, that it is exactly, when it comes from one.
SEAM: which end of a part, :START or :END, is where the closed spline that it was cut from begins; the parts stay two there.
WHOLE: (CURVE FROM TO BACKWARDS), of what curve that has a form it is a part, so that two parts are put together as exactly as they were cut."
  points ways places closed (carrier (list :curve)) length conic form seam whole)

(defun %form-moved (form from &key point (sign 1))
  "FORM with its knots less FROM, against its way when SIGN is -1, and its controls after the function POINT."
  (let ((knots (map 'vector (lambda (knot) (* sign (- knot from))) (sf-knots form)))
        (controls (if point
                      (map 'vector (lambda (control) (let ((w (fourth control))) (append (%v* w (funcall point (%v* (/ w) (subseq control 0 3)))) (list w)))) (sf-controls form))
                      (sf-controls form))))
    (make-spline-form :degree (sf-degree form) :knots (if (minusp sign) (reverse knots) knots) :controls (if (minusp sign) (reverse controls) controls)
                      :rational (sf-rational form))))

(defun %form-part (form from to)
  "The part of FORM between two parameters, which begins with 0."
  (multiple-value-bind (knots controls) (%spline-piece form from to)
    (%form-moved (make-spline-form :degree (sf-degree form) :knots (coerce knots 'vector) :controls (coerce controls 'vector) :rational (sf-rational form)) from)))

(defun %scurve-count (curve) "How many pieces CURVE has." (1- (length (scurve-places curve))))

(defun %scurve-total (curve) (svref (scurve-places curve) (%scurve-count curve)))

(defun %scurve-values (curve at)
  "(values POINT WAY) of CURVE at the parameter AT."
  (let* ((places (scurve-places curve)) (low 0) (high (%scurve-count curve)))
    (loop while (< 1 (- high low))
          do (let ((middle (ash (+ low high) -1))) (if (< at (svref places middle)) (setf high middle) (setf low middle))))
    (let* ((from (svref places low)) (size (- (svref places high) from)) (s (/ (- at from) size)) (s2 (* s s)) (s3 (* s2 s))
           (a (+ (* 2 s3) (* -3 s2) 1)) (b (* size (+ s3 (* -2 s2) s))) (c (- (* 3 s2) (* 2 s3))) (d (* size (- s3 s2)))
           (da (/ (* 6 (- s2 s)) size)) (db (+ (* 3 s2) (* -4 s) 1)) (dd (- (* 3 s2) (* 2 s)))
           (p (svref (scurve-points curve) low)) (q (svref (scurve-points curve) high))
           (v (svref (scurve-ways curve) low)) (w (svref (scurve-ways curve) high)))
      (values (mapcar (lambda (p v q w) (+ (* a p) (* b v) (* c q) (* d w))) p v q w)
              (mapcar (lambda (p v q w) (+ (* da (- p q)) (* db v) (* dd w))) p v q w)))))

(defun %scurve-of-nodes (nodes &key closed (carrier (list :curve)) conic)
  "The curve of NODES, each (PLACE POINT WAY)."
  (let ((first (first (first nodes))))
    (make-space-curve :places (map 'simple-vector (lambda (node) (float (- (first node) first) 1.0d0)) nodes) :points (map 'simple-vector #'second nodes)
                      :ways (map 'simple-vector #'third nodes) :closed closed :carrier carrier :conic conic)))

(defun %scurve-nodes (curve)
  (loop for place across (scurve-places curve) for point across (scurve-points curve) for way across (scurve-ways curve)
        collect (list place point way)))

(defvar *seams-stay* nil
  "Whether a closed spline stays cut where it begins, as in regions that are put together on AutoCAD; the sides of solids are joined there.")

(defun %scurve-part (curve from to)
  "The part of CURVE between the parameters FROM and TO; in a closed one TO may be after its end."
  (let* ((total (%scurve-total curve)) (near (* 1d-10 total)) (nodes '()))
    (flet ((node (at)
             (multiple-value-bind (point way) (%scurve-values curve (cond ((<= at total) at) ((scurve-closed curve) (- at total)) (t total)))
               (list at point way))))
      (push (node from) nodes)
      (dolist (shift (if (scurve-closed curve) (list 0 total) (list 0)))
        (loop for (at point way) in (%scurve-nodes curve)
              do (let ((at (+ at shift)))
                   (when (< (+ (first (first nodes)) near) at (- to near)) (push (list at point way) nodes)))))
      (push (node to) nodes))
    (let ((part (%scurve-of-nodes (nreverse nodes) :carrier (scurve-carrier curve) :conic (scurve-conic curve))))
      (when (and (scurve-form curve) (< (- near) from) (< to (+ total near))) (setf (scurve-form part) (%form-part (scurve-form curve) (max from 0.0d0) (min to total)))
        (setf (scurve-seam part)
              (cond ((not *seams-stay*) nil)
                    ((< from near) (if (scurve-closed curve) :start (and (eq :start (scurve-seam curve)) :start)))
                    ((< (- total near) to) (if (scurve-closed curve) :end (and (eq :end (scurve-seam curve)) :end))))))
      (setf (scurve-whole part)
            (cond ((scurve-whole curve)
                   (destructuring-bind (whole low high backwards) (scurve-whole curve)
                     (if backwards (list whole (- high to) (- high from) t) (list whole (+ low from) (+ low to) nil))))
                  ((scurve-form curve) (list curve from to nil))))
      part)))

(defun %scurves-of-one (one other)
  "The curve that the parts ONE and OTHER of one curve are together, OTHER beginning where ONE ends, or NIL."
  (when (and (scurve-whole one) (scurve-whole other))
    (destructuring-bind ((whole low high backwards) (same from to back)) (list (scurve-whole one) (scurve-whole other))
      (when (and (eq whole same) (eq backwards back))
        (when backwards (psetf low from high to from low to high))
        (let* ((total (%scurve-total whole)) (near (* 1d-9 total)))
          ;; around the start of a closed one
          (when (and (scurve-closed whole) (< (abs (- high total from)) near)) (incf from total) (incf to total))
          (when (< (abs (- high from)) near)
            (let ((joined (if (< (- total near) (- to low)) (if (scurve-closed whole) whole (%scurve-part whole 0.0d0 total)) (%scurve-part whole low (min to (* 2 total))))))
              (if backwards (%scurve-reversed joined) joined))))))))

(defun %scurve-reversed (curve)
  (let ((total (%scurve-total curve)) (new (copy-space-curve curve)))
    (setf (scurve-points new) (reverse (scurve-points curve))
          (scurve-ways new) (map 'simple-vector (lambda (way) (%v* -1 way)) (reverse (scurve-ways curve)))
          (scurve-places new) (map 'simple-vector (lambda (at) (- total at)) (reverse (scurve-places curve)))
          (scurve-seam new) (case (scurve-seam curve) (:start :end) (:end :start))
          (scurve-whole new) (when (scurve-whole curve) (destructuring-bind (whole low high backwards) (scurve-whole curve) (list whole low high (not backwards))))
          (scurve-form new) (and (scurve-form curve) (%form-moved (scurve-form curve) total :sign -1)))
    new))

(defun %scurve-mapped (curve point vector)
  "CURVE after the map whose functions of points and of vectors are POINT and VECTOR."
  (let ((new (copy-space-curve curve)))
    (setf (scurve-points new) (map 'simple-vector point (scurve-points curve)) (scurve-ways new) (map 'simple-vector vector (scurve-ways curve))
          (scurve-form new) (and (scurve-form curve) (%form-moved (scurve-form curve) 0.0d0 :point point))
          (scurve-length new) nil (scurve-whole new) nil)
    new))

(defun %scurves-joined (one other)
  "The curve ONE with OTHER, which starts where it ends."
  (or
   (%scurves-of-one one other)
  (let* ((total (%scurve-total one)) (closed (< (%vlen (%v- (svref (scurve-points one) 0) (svref (scurve-points other) (%scurve-count other)))) 1d-5))
         (nodes (append (%scurve-nodes one) (loop for (at point way) in (rest (%scurve-nodes other)) collect (list (+ total at) point way)))))
    (when closed
      ;; a corner there stays one
      (destructuring-bind (at point way) (first (last nodes))
        (declare (ignore point))
        (let ((first (third (first nodes))))
          (setf nodes (append (butlast nodes) (list (list at (second (first nodes)) (if (< (%vlen (%v- (%vunit way) (%vunit first))) 1d-6) first way))))))))
    (%scurve-of-nodes nodes :closed closed :carrier (scurve-carrier one) :conic (and (scurve-conic one) (scurve-conic other))))))

(defun %scurve-from-node (curve at)
  "The closed CURVE from its node AT on."
  (let* ((nodes (coerce (%scurve-nodes curve) 'vector)) (count (%scurve-count curve)) (total (%scurve-total curve)))
    (%scurve-of-nodes (loop for i from at to (+ at count)
                            collect (destructuring-bind (place point way) (aref nodes (mod i count)) (list (+ place (* total (floor i count))) point way)))
                      :closed t :carrier (scurve-carrier curve))))

(defun %scurve-box-points (curve)
  "Points whose box is that of CURVE: its nodes, and where it turns back along an axis."
  (append (coerce (scurve-points curve) 'list)
          (loop for i below (%scurve-count curve)
                for v = (svref (scurve-ways curve) i) for w = (svref (scurve-ways curve) (1+ i))
                for from = (svref (scurve-places curve) i) for to = (svref (scurve-places curve) (1+ i))
                append (loop for axis below 3
                             when (minusp (* (nth axis v) (nth axis w)))
                               collect (let ((low from) (high to) (sign (signum (nth axis v))))
                                         (loop repeat 40 for middle = (/ (+ low high) 2)
                                               do (if (plusp (* sign (nth axis (nth-value 1 (%scurve-values curve middle))))) (setf low middle) (setf high middle)))
                                         (values (%scurve-values curve low)))))))

(defun %scurve-turning (curve)
  "How much the direction of CURVE turns on its way."
  (loop for i below (%scurve-count curve)
        sum (let ((v (svref (scurve-ways curve) i)) (w (svref (scurve-ways curve) (1+ i)))) (atan (%vlen (%cross-product v w)) (%dot-product v w)))))

;;; --- as splines ---------------------------------------------------------------------------------------------------

(defun %scurve-controls (curve)
  "The control points of CURVE as a spline of degree 3."
  (let ((last (%scurve-count curve)) (points (scurve-points curve)) (ways (scurve-ways curve)) (places (scurve-places curve)))
    (append (list (svref points 0))
            (loop for i below last for third = (/ (- (svref places (1+ i)) (svref places i)) 3)
                  collect (%v+ (svref points i) (%v* third (svref ways i))) collect (%v- (svref points (1+ i)) (%v* third (svref ways (1+ i)))))
            (list (svref points last)))))

(defvar *nearness-of-nodes* 1d-8 "How far a curve that is made of nodes may be from the true one.")

(defun %nodes-along (function places)
  "The nodes, for %SCURVE-OF-NODES, of the curve whose point and derivative FUNCTION gives, at PLACES and as many between them as it takes."
  (flet ((node (at) (multiple-value-bind (point way) (funcall function at) (list at point way))))
    (let ((nodes (list (node (first places)))))
      (loop for (nil to) on places while to
            do (labels ((add (low high depth)
                          ;; a cubic is one already; others are cut until the middles agree
                          (let* ((middle (/ (+ (first low) (first high)) 2)) (true (node middle))
                                 (seen (%scurve-values (%scurve-of-nodes (list low high)) (- middle (first low)))))
                            (cond ((or (zerop depth) (< (%vlen (%v- seen (second true))) *nearness-of-nodes*)) (push high nodes))
                                  (t (add low true (1- depth)) (add true high (1- depth)))))))
                 (add (first nodes) (node to) 10)))
      (nreverse nodes))))

(defun %scurve-of-spline (degree knots controls weights &key closed (carrier (list :curve)))
  "The spline of DEGREE, KNOTS ((PLACE COUNT) ...), CONTROLS and WEIGHTS, lists, as a curve; NIL when it has a corner. At its ends DEGREE
knots count, one less than in an entity."
  (let* ((places (mapcar #'first knots)) (last (length places)) (function (or (clautolisp.drawing:acis-spline-function degree knots controls weights) (return-from %scurve-of-spline nil))))
    (loop for ((before nil) (at count)) on knots while at
          do (when (and (< at (first (first (last knots)))) (>= count degree))
               ;; the text of a body has such knots where the curve goes on smoothly too
               (let ((to (nth-value 1 (funcall function at))) (from (nth-value 1 (funcall function (- at (* 1d-7 (- at before)))))))
                 (when (or (> count degree) (< (* 1d-4 (%vlen to)) (%vlen (%v- to from)))) (return-from %scurve-of-spline nil)))))
    (let ((curve (%scurve-of-nodes (%nodes-along function places) :closed closed :carrier carrier :conic (and (= 2 degree) (= 2 last))))
          (knots (loop for (place count) in knots for i from 1 append (make-list (if (< 1 i last) count (1+ degree)) :initial-element place))))
      (setf (scurve-form curve)
            (%form-moved (make-spline-form :degree degree :knots (coerce knots 'vector) :rational (and weights (notevery (lambda (weight) (= weight (first weights))) weights))
                                           :controls (map 'vector (lambda (point weight) (append (%v* weight (%3d point)) (list weight)))
                                                          controls (or weights (make-list (length controls) :initial-element 1.0d0))))
                         (first places)))
      curve)))

(defun %scurves-of-form (form)
  "The curves of FORM, a SPLINE-FORM of an entity, from one corner to the next; all of them share a carrier. NIL when it has no length."
  (let* ((degree (sf-degree form)) (knots (sf-knots form)) (from (aref knots degree)) (to (aref knots (length (sf-controls form)))) (carrier (list :curve))
         (corners (append (list from)
                          (loop for i from (1+ degree) below (length (sf-controls form)) for knot = (aref knots i)
                                when (and (< (+ from 1d-9) knot (- to 1d-9)) (<= degree (count knot knots)) (/= knot (aref knots (1- i)))) collect knot)
                          (list to))))
    (when (< from to)
      (loop for (low high) on corners while high
            collect (let* ((part (%form-part form low high)) (places (remove-duplicates (coerce (sf-knots part) 'list))) (controls (coerce (sf-controls part) 'list))
                           (first nil) (last nil))
                      (flet ((flat (control) (%v* (/ (fourth control)) (subseq control 0 3))))
                        (setf first (flat (first controls)) last (flat (first (last controls))))
                        (or (%scurve-of-spline degree
                                               (loop for place in places for i from 1
                                                     collect (list place (if (< 1 i (length places)) (count place (sf-knots part)) degree)))
                                               (mapcar #'flat controls) (and (sf-rational form) (mapcar #'fourth controls))
                                               :closed (< (%vlen (%v- last first)) 1d-7) :carrier carrier)
                            (return nil))))))))

(defun %curve-of-record (record start end backwards)
  "The curve from START to END, the parameters of an edge, on the spline of the typed RECORD; BACKWARDS: the edge goes against it."
  (destructuring-bind (degree closure knots controls weights fit) (rest (cdr (nth 5 record)))
    (declare (ignore fit))
    (let* ((backwards (not (eq (and backwards t) (equal "reversed" (cdr (nth 4 record)))))) (from (first (first knots)))
           (whole (%scurve-of-spline degree knots controls weights :closed (plusp closure))))
      (when whole
        (let* ((total (%scurve-total whole)) (low (- (if backwards (- end) start) from)) (high (- (if backwards (- start) end) from)) (near (* 1d-7 total)) (part whole))
          (when (minusp (- high low)) (rotatef low high))
          (when (scurve-closed whole) (let ((turns (* total (floor (+ low near) total)))) (decf low turns) (decf high turns)))
          (unless (and (< (abs low) near) (< (abs (- high total)) near))
            (setf part (%scurve-part whole (max low 0.0d0) (if (scurve-closed whole) (min high (+ low total)) (min high total))))
            (when (and (scurve-closed whole) (< (- total near) (- high low))) (setf (scurve-closed part) t)))
          (if backwards (%scurve-reversed part) part))))))

(defun %smooth-end-p (curve)
  "Whether the closed CURVE has no corner where it ends."
  (let ((v (%vunit (svref (scurve-ways curve) 0))) (w (%vunit (svref (scurve-ways curve) (%scurve-count curve)))))
    (and (plusp (%dot-product v w)) (< (%vlen (%cross-product v w)) 1d-6))))

(defun %scurve-offset (curve by up)
  "CURVE, which lies in a plane across UP, moved BY to its left; NIL when it turns more sharply than that somewhere. A closed one with a
corner is cut where it crosses itself there; NIL when it does not."
  (let* ((total (%scurve-total curve)) (closed (scurve-closed curve)) (step (* 1d-5 total))
         (exact (and (scurve-form curve) (multiple-value-call #'clautolisp.drawing:acis-spline-function (%curve-spline curve)))))
    (flet ((values-at (at) (if exact (funcall exact at) (%scurve-values curve at))))
      (flet ((moved (at)
               (multiple-value-bind (point way) (values-at at)
                 (let* ((low (max 0.0d0 (- at step))) (high (min total (+ at step))) (speed (%vlen way))
                        (bend (%v* (/ (- high low)) (%v- (nth-value 1 (values-at high)) (nth-value 1 (values-at low)))))
                        (scale (if (< speed 1d-12) 0.0d0 (- 1 (/ (* by (%dot-product up (%cross-product way bend))) (* speed speed speed))))))
                   (when (< scale 1d-6) (return-from %scurve-offset nil))
                   (values (%v+ point (%v* (/ by speed) (%cross-product up way))) (%v* scale way))))))
        (let ((nodes (%nodes-along #'moved (coerce (scurve-places curve) 'list))))
          (if (or (not closed) (%smooth-end-p curve))
              (%scurve-of-nodes nodes :closed closed)
              (%cut-at-its-corner (%scurve-of-nodes nodes))))))))

(defun %cut-at-its-corner (curve)
  "The closed curve that CURVE is from where its beginning crosses its end on, or NIL."
  (let* ((total (%scurve-total curve)) (whole (funcall '%curve-redge curve)) (low nil) (high nil)
         (first (funcall '%redge-part whole 0.0d0 0.5d0)) (last (funcall '%redge-part whole 0.5d0 1.0d0)))
    (dolist (point (funcall '%redges-cross first last))
      (let ((from (* 0.5d0 (funcall '%nearest-part first point))) (to (+ 0.5d0 (* 0.5d0 (funcall '%nearest-part last point)))))
        ;; not where the halves join, and the crossing nearest to the corner
        (when (and (< from 0.4999d0) (< 0.5001d0 to) (or (null low) (< from low))) (setf low from high to))))
    (when low
      (let ((part (%scurve-part curve (* low total) (* high total)))) (setf (scurve-closed part) t) part))))

(defun %conic-controls (curve)
  "(values CONTROLS WEIGHTS) of the part CURVE of a parabola or hyperbola as a spline of degree 2."
  (let* ((last (%scurve-count curve)) (a (svref (scurve-points curve) 0)) (b (svref (scurve-points curve) last))
         (v (%vunit (svref (scurve-ways curve) 0))) (w (%vunit (svref (scurve-ways curve) last))) (point (%scurve-values curve (/ (%scurve-total curve) 2))))
    (flet ((parts (out u v)
             ;; OUT = x U + y V
             (let* ((uu (%dot-product u u)) (vv (%dot-product v v)) (uv (%dot-product u v)) (ou (%dot-product out u)) (ov (%dot-product out v)) (d (- (* uu vv) (* uv uv))))
               (values (/ (- (* ou vv) (* ov uv)) d) (/ (- (* ov uu) (* ou uv)) d)))))
      (let ((tip (%v+ a (%v* (parts (%v- b a) v w) v))))
        (multiple-value-bind (y z) (parts (%v- point a) (%v- tip a) (%v- b a))
          (values (list a tip b) (list 1.0d0 (/ y 2 (sqrt (* z (- 1 y z)))) 1.0d0)))))))

(defun %curve-spline (curve)
  "(values DEGREE KNOTS CONTROLS WEIGHTS) of CURVE, the ends counting DEGREE times in KNOTS."
  (when (scurve-form curve)
    (let* ((form (scurve-form curve)) (degree (sf-degree form)) (knots (sf-knots form)) (places '()))
      (loop for knot across knots
            do (if (and places (< (- knot (first (first places))) 1d-12)) (incf (second (first places))) (push (list knot 1) places)))
      (decf (second (first places)))
      (setf places (nreverse places))
      (decf (second (first places)))
      (return-from %curve-spline
        (values degree places (map 'list (lambda (control) (%v* (/ (fourth control)) (subseq control 0 3))) (sf-controls form))
                (and (sf-rational form) (map 'list #'fourth (sf-controls form)))))))
  (if (scurve-conic curve)
      (multiple-value-bind (controls weights) (%conic-controls curve) (values 2 (list (list 0.0d0 2) (list (%scurve-total curve) 2)) controls weights))
      (values 3 (loop with last = (%scurve-count curve) for i to last collect (list (svref (scurve-places curve) i) (if (< 0 i last) 2 3))) (%scurve-controls curve) nil)))

(defun %curve-fields (curve text)
  "The fields of the record of CURVE in the text of a body; TEXT writes a number."
  (multiple-value-bind (degree knots controls weights) (%curve-spline curve)
    (flet ((text (number) (funcall text (if (< (abs number) 1d-15) 0.0d0 number))))
      (append (if (%bricscad-p) (list "forward" "{" "exactcur" "full") (list "forward" "{" "exact_int_cur" "22601" "full"))
              (list (if weights "nurbs" "nubs") (format nil "~D" degree) (cond ((not (scurve-closed curve)) "open") ((%smooth-end-p curve) "periodic") (t "closed")) (format nil "~D" (length knots)))
              (loop for (place count) in knots collect (text place) collect (format nil "~D" count))
              (loop for point in controls for at from 0 append (mapcar #'text point) when weights collect (text (nth at weights)))
              (list "0" "null_surface" "null_surface" "nullbs" "nullbs" "I" "I" "0" "0" "0")
              (unless (%bricscad-p) (list "0"))
              (list "F" "1" "F" "0")
              (unless (%bricscad-p) (list "UNEXTENDED" "UNEXTENDED"))
              (list "}" "I" "I")))))

(defun %plane-normal-of-points (points)
  "The unit normal of the plane that POINTS lie in, its first coordinate that is not 0 being positive; NIL when there is none, or many."
  (let* ((from (first points)) (normal (list 0.0d0 0.0d0 0.0d0)) (size (loop for point in points maximize (%vlen (%v- point from)))))
    (loop for (p q) on (rest points) while q
          do (let ((across (%cross-product (%v- p from) (%v- q from)))) (setf normal (%v+ normal (if (minusp (%dot-product across normal)) (%v* -1 across) across)))))
    (unless (< (%vlen normal) (* 1d-9 size size))
      (let ((normal (%vunit normal)))
        (when (every (lambda (point) (< (abs (%dot-product normal (%v- point from))) (* 1d-7 (+ 1 size)))) points)
          (let ((normal (mapcar (lambda (x) (if (< (abs x) 1d-12) 0.0d0 x)) normal))) (if (minusp (find-if-not #'zerop normal)) (mapcar (lambda (x) (- 0.0d0 x)) normal) normal)))))))

(defun %curve-spline-groups (curve)
  "The groups of the SPLINE that CURVE is as an entity: measured in probes/sunset/probe-solid-curves-as-splines.lsp."
  (multiple-value-bind (degree knots controls weights) (%curve-spline curve)
    (let* ((count (loop for (nil count) in knots sum count)) (normal (%plane-normal-of-points controls)) (bricscad (funcall '%command-bricscad-p))
           ;; BricsCAD has a weight for each point always
           (weights (or weights (and bricscad (make-list (length controls) :initial-element 1.0d0)))))
      (append (list (cons 0 "SPLINE") (cons 100 "AcDbSpline"))
              (when normal (list (cons 210 normal)))
              (list (cons 70 (logior (if (scurve-closed curve) (if (or bricscad (not (%smooth-end-p curve))) 1 3) 0) (if weights 4 0) (if normal 8 0))) (cons 71 degree) (cons 72 (+ 2 count)) (cons 73 (length controls))
                    (cons 74 0) (cons 42 1d-7) (cons 43 1d-7))
              (loop for (place count) in knots for i from 0
                    append (make-list (if (or (= i 0) (= i (1- (length knots)))) (1+ count) count) :initial-element (cons 40 place)))
              (loop for point in controls for at from 0 collect (cons 10 point) when weights collect (cons 41 (nth at weights)))))))
