;;;; -*- mode:lisp; coding:utf-8 -*-
;;;;
;;;; What changes the degree and the closure of a spline: Closed2, Degree2, SplineMethod, Weights and ElevateOrder of
;;;; ActiveX (probes/sunset/probe-entity-members.lsp).

(in-package #:clautolisp.cador)

;;; --- Blossoms -------------------------------------------------------------------------------------------------------
;;;
;;; The piece of a spline of degree p between two knots is a symmetric function of p numbers, affine in each; the control
;;; points are its values at p knots that follow each other.  Points are lists, of four coordinates when there are weights.

(defun %mixed-point (s a b) (mapcar (lambda (x y) (+ (* (- 1 s) x) (* s y))) a b))

(defun %spline-blossom (knots controls degree span arguments)
  "The value at the DEGREE ARGUMENTS of the piece that begins at the knot SPAN; KNOTS and CONTROLS are vectors."
  (let ((points (coerce (subseq controls (- span degree) (1+ span)) 'vector)))
    (loop for argument in arguments
          for level from 1 to degree
          do (loop for j from degree downto level
                   for low = (aref knots (+ j (- span degree)))
                   for high = (aref knots (+ j 1 (- span level)))
                   do (setf (aref points j)
                            (%mixed-point (/ (- argument low) (- high low)) (aref points (1- j)) (aref points j)))))
    (aref points degree)))

(defun %spline-lists (data)
  "(values KNOTS CONTROLS DEGREE RATIONAL-P) of the spline DATA, vectors; the controls of a rational one times their weight."
  (let ((rational (%flag-value data 70 4)) (points (%group-points data 10)))
    (values (map 'vector #'%num (%group-values data 40))
            (coerce (if rational
                        (mapcar (lambda (point weight) (append (%v* weight point) (list weight)))
                                points (mapcar #'%num (%group-values data 41)))
                        points)
                    'vector)
            (%group data 71 3) rational)))

(defun %with-spline-body (data degree knots controls)
  "The spline DATA, without fit points, of another DEGREE, KNOTS and CONTROLS, as %SPLINE-LISTS gives them."
  (let* ((rational (%flag-value data 70 4)) (controls (coerce controls 'list))
         (data (%without-fit data)) (from (member 40 data :key #'car))
         (tail (member-if-not (lambda (pair) (member (car pair) '(40 41 10))) from)))
    (append (%put-groups (ldiff data from) 71 degree 72 (length knots) 73 (length controls))
            (map 'list (lambda (knot) (cons 40 knot)) knots)
            (when rational (mapcar (lambda (control) (cons 41 (fourth control))) controls))
            (mapcar (lambda (control)
                      (cons 10 (if rational (%v* (/ (fourth control)) (subseq control 0 3)) control)))
                    controls)
            tail)))

(defun %piece-of-control (knots degree index)
  "The first knot that begins a piece which the control point INDEX changes."
  (position-if (lambda (j) (< (aref knots j) (aref knots (1+ j))))
               (coerce (loop for j below (1- (length knots)) collect j) 'vector) :start (max index degree)))

(defun %elevated-spline (data degree)
  "The spline DATA of the higher DEGREE: the same curve; each knot comes once more for each degree."
  (loop while (< (%group data 71 3) degree)
        do (multiple-value-bind (knots controls old) (%spline-lists data)
             (let* ((new (coerce (loop for (knot next) on (coerce knots 'list)
                                       collect knot
                                       unless (and next (= knot next)) collect knot)
                                 'vector))
                    (count (- (length new) old 2)))
               (setf data
                     (%with-spline-body
                      data (1+ old) new
                      (loop for i below count
                            for arguments = (coerce (subseq new (1+ i) (+ i old 2)) 'list)
                            for span = (position (aref new (%piece-of-control new (1+ old) i)) knots :from-end t)
                            collect (%v-average
                                     (loop for k from 0 to old
                                           collect (%spline-blossom knots controls old span
                                                             (append (subseq arguments 0 k) (nthcdr (1+ k) arguments)))))))))))
  data)

(defun %v-average (points)
  (mapcar (lambda (sum) (/ sum (length points))) (reduce (lambda (a b) (mapcar #'+ a b)) points)))

;;; --- Closing ---------------------------------------------------------------------------------------------------------

(defun %closed-control-spline (data)
  "The spline DATA closed by its control points: the uniform periodic spline of them, whose third point from the end is the
first, with the knots repeated at its ends."
  (multiple-value-bind (knots controls degree) (%spline-lists data)
    (declare (ignore knots))
    (let* ((count (length controls))
           (points (coerce (loop for i below (+ count degree) collect (aref controls (mod (+ i (- count degree)) count))) 'vector))
           (uniform (coerce (loop for i from (- degree) to (+ count degree) collect (float i 1d0)) 'vector))
           (new (coerce (append (make-list degree :initial-element 0d0)
                                (loop for i from 0 to count collect (float i 1d0))
                                (make-list degree :initial-element (float count 1d0)))
                        'vector)))
      (%put-flag
       (%put-flag
        (%with-spline-body
         data degree new
         (loop for i below (+ count degree)
               for arguments = (coerce (subseq new (1+ i) (+ i degree 1)) 'list)
               for span = (floor (aref new (%piece-of-control new degree i)))
               collect (%spline-blossom uniform points degree (+ span degree) arguments)))
        70 1 t)
       70 2050 t))))

(defun %closed-spline-data (data)
  (if (rest (%group-values data 11))
      (multiple-value-bind (knots controls) (%fit-closed-spline (%group-points data 11))
        (let ((flags (%group data 70 0)))
          (%put-group (%with-spline-body (%put-flag data 70 4 nil) 3 knots controls) 70 (logior flags 1 2 2048))))
      (%closed-control-spline data)))

(defun %points-at-knots (data &optional end)
  "The points of the spline DATA at its knots, each once, with that of the END or without."
  (multiple-value-bind (knots controls degree rational) (%spline-lists data)
    (flet ((point (span at)
             (let ((point (%spline-blossom knots controls degree span (make-list degree :initial-element at))))
               (if rational (%v* (/ (fourth point)) (subseq point 0 3)) point))))
      (let ((spans (loop for span from degree below (length controls)
                         when (< (aref knots span) (aref knots (1+ span))) collect span)))
        (append (loop for span in spans collect (point span (aref knots span)))
                (when (and end spans)
                  (let ((last (first (last spans)))) (list (point last (aref knots (1+ last)))))))))))

(defun %opened-control-spline (data)
  "The spline that %CLOSED-CONTROL-SPLINE closed: its pieces have the control points of the periodic one."
  (multiple-value-bind (knots controls degree) (%spline-lists data)
    (let ((count (- (length controls) degree)))
      (%with-spline-body data degree
                         (concatenate 'vector (make-list degree :initial-element 0d0)
                                      (loop for i from 0 to (- count degree) collect (float i 1d0))
                                      (make-list degree :initial-element (float (- count degree) 1d0)))
                         (loop for i below count
                               collect (%spline-blossom knots controls degree (+ i degree)
                                                        (loop for k from 1 to degree collect (float (+ i k) 1d0))))))))

(defun %opened-spline-data (data)
  "The closed spline DATA open: through the points where its pieces meet, but the last, when it was made with fit points;
one whose degree changed loses its last control point."
  (let ((open (%put-group data 70 (logandc2 (%group data 70 0) 2051))))
    (cond ((%flag-value data 70 1024) (%fitted-data data (%points-at-knots data) (%group open 70)))
          ((%flag-value data 70 2048) (%opened-control-spline open))
          (t (multiple-value-bind (knots controls degree) (%spline-lists open)
               (%with-spline-body open degree (subseq knots 0 (1- (length knots))) (subseq controls 0 (1- (length controls)))))))))

(defun %fitted-to-itself (data)
  "The spline DATA made by fit points: itself when it is cubic; the cubic through points of it that are evenly spaced, with
the directions of its ends, when it is not."
  (multiple-value-bind (knots controls degree) (%spline-lists data)
    (let ((flags (logior 1280 (%group data 70 0))))
      (if (or (= degree 3) (%flag-value data 70 4))
          (%put-group data 70 flags)
          (let* ((count (- (length controls) degree)) (end (aref knots (1- (length knots)))) (start (aref knots 0))
                 (points (loop for i from 0 to count
                               for at = (+ start (* (/ i count) (- end start)))
                               for span = (loop for j from (1- (length controls)) downto degree
                                                when (and (< (aref knots j) (aref knots (1+ j))) (<= (aref knots j) at)) return j)
                               collect (%spline-blossom knots controls degree span (make-list degree :initial-element at)))))
            ;; the derivatives at the ends, for knots that are one apart
            (flet ((way (from to span)
                     (let ((way (%v* (/ (* degree (/ (- end start) count)) span) (%v- to from))))
                       (and (plusp (%vlen way)) way))))
              (multiple-value-bind (even new)
                  (%fit-spline points :start-tangent (way (aref controls 0) (aref controls 1) (- (aref knots (1+ degree)) start))
                                      :end-tangent (way (aref controls (- (length controls) 2)) (aref controls (1- (length controls)))
                                                        (- end (aref knots (1- (length controls)))))
                                      :power 0)
                (%put-group (%with-spline-body data 3
                                               (map 'vector (lambda (knot) (+ start (* knot (/ (- end start) count)))) even) new)
                            70 flags))))))))

(defun %fitted-data (data points flags)
  "The spline DATA through POINTS, without tangents, with FLAGS in its group 70."
  (let* ((data (%put-group (%with-spline-body data 3 '() '()) 70 flags))
         (from (rest (member 74 data :key #'car))))
    (multiple-value-bind (body tail)
        (let ((tail (member-if-not (lambda (pair) (member (car pair) '(42 43))) from))) (values (ldiff from tail) tail))
      (%refitted-spline (append (ldiff data from) body (list (cons 44 1d-10))
                                (list (cons 40 0d0) (cons 10 (first points)) (cons 11 (first points)))
                                tail)
                        "Closed2" nil :points points :start nil :end nil))))

(define-entity-property "Closed2" (:spline)
  :get (%flag-value data 70 1)
  :put (cond ((eq (and value t) (and (%flag-value data 70 1) t)) nil)
             (value (%closed-spline-data data))
             (t (%opened-spline-data data))))

(define-entity-property "Degree2" (:spline)
  ;; one that is not higher, or is too high, changes nothing
  :get (%group data 71 3)
  :put (let ((degree (%integer-value value name)))
         (when (< (%group data 71 3) degree 11) (%elevated-spline data degree))))

(defun %spline-elevate-order (host entity order)
  (declare (ignore host))
  (when (%bricscad-p)
    (%automation-error "Automation Error E_NOTIMPL; [IOdaSpline] function [ELEVATEORDER] not implemented yet~%"))
  (let ((data (entity-handle-data entity)) (order (%com-plain order)))
    (unless (and (integerp order) (< (1+ (%group data 71 3)) order 27))
      (%automation-error "Automation Error. Invalid argument Order in ElevateOrder method"))
    (%change-entity entity (%elevated-spline data (1- order)))))
