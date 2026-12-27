;;;; command-last-point.lisp -- LASTPOINT and LASTANGLE: what a command leaves for the next one.
;;;; Measured in AutoCAD 2022, BricsCAD V25.2 and V27: probes/sunset/probe-last-point.lsp and -2.lsp.
;;;;
;;;; %CALL-IN-UCS (command-ucs.lisp) starts a command from LASTPOINT, %COMMAND-TOKEN-POINT notes the
;;;; points it reads, and %LEAVE-LAST-POINT keeps the last one.

(in-package #:clautolisp.cador)

(defparameter *commands-that-keep-their-first-point*
  '("TEXT" "-TEXT" "DTEXT" "INSERT" "-INSERT" "ROTATE" "SCALE" "RAY" "DIST" "MEASUREGEOM")
  "The later points of these are distances and angles from the first one.")

(defparameter *commands-that-keep-their-start*
  '("CIRCLE" "XLINE" "POLYGON")
  "These do so when they start with a point; the points after an option are as good as another.")

(defun %point-kept (name)
  (cond ((and (%bricscad-p) (member name '("TEXT" "-TEXT" "DTEXT" "POLYGON") :test #'string-equal)) nil)
        ((member name *commands-that-keep-their-first-point* :test #'string-equal) :first)
        ((member name *commands-that-keep-their-start* :test #'string-equal) :start)))

(defun %leaves-last-point-p (name)
  (not (or (string-equal name "UCS")
           ;; the points that only show something; AutoCAD takes the centre of ZOOM
           (and (string-equal name "ZOOM") (or (%bricscad-p) (not (eq *command-keeps-point* :centre))))
           (and (not (%bricscad-p)) (member name '("-PAN" "-VIEW") :test #'string-equal)))))

;;; --- One last point for the model and one for the sheets on AutoCAD ----------------------------------

(defun %sync-last-point (host)
  "Give LASTPOINT and LASTANGLE the values of the space that is current."
  (let ((space (if (or (%bricscad-p) (funcall '%in-model-space-p host)) :model :paper))
        (kept (cador-last-points host)))
    (unless (eq space (getf kept :space :model))
      (let ((other (getf kept :other)))
        (setf (cador-last-points host)
              (list* :space space
                     :other (list (%sysvar-value host "LASTPOINT" nil) (%sysvar-value host "LASTANGLE" nil))
                     (loop for (key value) on kept by #'cddr
                           unless (member key '(:space :other)) append (list key value))))
        (host-set-derived-sysvar host "LASTPOINT" (or (first other) '(0.0d0 0.0d0 0.0d0)))
        (host-set-derived-sysvar host "LASTANGLE" (or (second other) 0.0d0))))))

(defun %last-point (host)
  "LASTPOINT, in the current UCS."
  (%sync-last-point host)
  (%3d (or (%sysvar-value host "LASTPOINT" nil) '(0 0 0))))

(defun %set-last-angle (host angle &optional raw)
  "AutoCAD has LASTANGLE from -pi to pi, BricsCAD from 0 to 2 pi, but that of an arc."
  (let ((angle (mod angle (* 2 pi))))
    (host-set-derived-sysvar host "LASTANGLE"
                             (if (and (or raw (not (%bricscad-p))) (< (+ pi 1d-9) angle)) (- angle (* 2 pi)) angle))))

;;; --- The end of a command ----------------------------------------------------------------------------

(defun %segment-end-angle (from to bulge)
  "The direction of a segment of a polyline at its end."
  (+ (%point-angle from to) (* 2 (atan bulge))))

(defun %end-angle (data)
  "The angle at which the line, polyline or arc DATA ends, or NIL."
  (let ((type (%data-type-string data)))
    (cond
      ((equalp type "LINE") (%point-angle (%group data 10 nil) (%group data 11 nil)))
      ((equalp type "ARC")
       (let ((centre (%group data 10 nil)) (radius (%group data 40 1)) (start (%group data 50 0)) (end (%group data 51 0)))
         (flet ((at (angle) (list (+ (first centre) (* radius (cos angle))) (+ (second centre) (* radius (sin angle))))))
           ;; drawn clockwise when it starts at the angle 51
           (if (and *command-first-point*
                    (< (%distance-2d *command-first-point* (at end)) (* 1d-6 (max 1 radius)))
                    (< 1d-6 (%distance-2d (at start) (at end))))
               (- start (/ pi 2))
               (+ end (/ pi 2))))))
      ((equalp type "LWPOLYLINE")
       (let ((points '()) (bulges '()))
         (dolist (group data)
           (case (car group)
             (10 (push (cdr group) points) (push 0 bulges))
             (42 (when bulges (setf (first bulges) (cdr group))))))
         (when (rest points)
           (if (logtest 1 (%group data 70 0))
               (%segment-end-angle (first points) (first (last points)) (first bulges))
               (%segment-end-angle (second points) (first points) (second bulges)))))))))

(defun %distance-2d (a b)
  (sqrt (+ (expt (- (first a) (first b)) 2) (expt (- (second a) (second b)) 2))))

(defun %difference-of-last-point (name)
  "What the command NAME did whose last point is another one on the other product, or NIL."
  (let ((is (lambda (&rest names) (member name names :test #'string-equal))))
    (cond (*command-point-differs*)
          ((and (funcall is "ZOOM") (eq *command-keeps-point* :centre)) "ZOOM Center")
          ((and *command-first-point* (funcall is "-PAN" "-VIEW")) name)
          ((and *command-later-points* (funcall is "TEXT" "-TEXT" "DTEXT" "POLYGON")
                (or (not (string-equal name "POLYGON")) (eq *options-taken* *command-first-options*)))
           name))))

(defun %report-last-point (host operator)
  "The point that the program uses now is another one on the other product."
  (let ((difference (getf (cador-last-points host) :differs)))
    (when difference
      (clautolisp.autolisp-runtime:report-vendor-divergence
       "last-point" operator (format nil "LASTPOINT after ~A" (first difference))
       (second difference) (third difference)))))

(defparameter *last-point-differences*
  '(("LINE Close" "the last point given" "the first point")
    ("a selection" "the point before it" "the point given for the selection")
    ("ARC Direction" "the end of the arc" "its start")
    ("ZOOM Center" "the centre" "the point before it")
    ("-PAN" "the point before it" "the second point")
    ("-VIEW" "the point before it" "the last corner")
    (t "the first point" "the last point given"))
  "What AutoCAD and BricsCAD have in LASTPOINT after it.")

(defun %leave-last-point (host name start)
  "The command NAME ends: what it read last is LASTPOINT, unless that is START, where it began."
  (let ((point *command-last-point*) (difference (%difference-of-last-point name)))
    (when (or difference (not (eq point start)))
      (setf (getf (cador-last-points host) :differs)
            (and difference
                 (let ((row (or (assoc difference *last-point-differences* :test #'equalp)
                                (assoc t *last-point-differences*))))
                   (cons difference (rest row))))))
    (when (and point (not (eq point start)) (%leaves-last-point-p name))
      (host-set-derived-sysvar
       host "LASTPOINT"
       (copy-list (%3d (if (and *command-ucs* (not *command-draws*))
                           (%move-point (%frame-inverse *command-ucs*) point)
                           point))))))
  (when (and *command-drawn* (%bricscad-p) *command-point-before* (member name '("3DPOLY" "MLINE") :test #'string-equal))
    (%set-last-angle host (%point-angle *command-point-before* *command-last-point*)))
  (when (and *command-drawn* (member name '("LINE" "ARC" "PLINE") :test #'string-equal))
    (let ((angle (%end-angle *command-drawn*)))
      (when angle
        (%set-last-angle host angle (string-equal name "ARC"))
        (unless (string-equal name "PLINE")
          (let* ((arc (string-equal name "ARC"))
                 (end (if arc
                          (%arc-end-at *command-drawn* angle)
                          (%3d (%group *command-drawn* 11 nil))))
                 (way (%spatial (%direction angle))))
            (setf (getf (cador-last-points host) :end)
                  (if *command-ucs*
                      (let ((motion (%frame-motion *command-ucs*)))
                        (list (%move-point motion end) (%move-vector motion way) arc))
                      (list end way arc)))))))))

(defun %arc-end-at (data angle)
  "The end of the arc DATA where its direction is ANGLE."
  (let* ((centre (%3d (%group data 10 nil))) (radius (%group data 40 1))
         (end (%group data 51 0))
         (at (if (< (cos (- angle (+ end (/ pi 2)))) (- 1 1d-9)) (%group data 50 0) end)))
    (list (+ (first centre) (* radius (cos at))) (+ (second centre) (* radius (sin at))) (third centre))))

(defun %end-to-go-on-from (host)
  "(values POINT DIRECTION ARC) of the end of the last line or arc, for LINE or ARC and RETURN."
  (destructuring-bind (&optional point way arc) (getf (cador-last-points host) :end)
    (when point
      (if *command-ucs*
          (let ((motion (%frame-inverse *command-ucs*)))
            (values (%move-point motion point) (%move-vector motion way) arc))
          (values (copy-list point) way arc)))))

;;; --- A change of the UCS -----------------------------------------------------------------------------

(defun %last-point-in-new-ucs (host old new world)
  "The UCS goes from the frame OLD to NEW: LASTPOINT is its origin, or where it was in the WORLD."
  (let* ((point (%last-point host))
         (angle (%num (%sysvar-value host "LASTANGLE" 0)))
         (way (%move-vector (%frame-inverse new) (%move-vector (%frame-motion old) (%spatial (%direction angle))))))
    (host-set-derived-sysvar
     host "LASTPOINT"
     (if world
         (%move-point (%frame-motion old) point)
         (list 0.0d0 0.0d0 0.0d0)))
    (unless world (setf (getf (cador-last-points host) :differs) nil))
    (unless (or (%bricscad-p) (< (+ (abs (first way)) (abs (second way))) 1d-9))
      (%set-last-angle host (atan (second way) (first way))))))
