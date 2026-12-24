;;;; command-inquiry.lisp -- the commands ID, DIST and AREA, and the variables they set.
;;;; Measured in AutoCAD 2022, BricsCAD V25.2 and V27: probes/sunset/probe-inquiry-commands.lsp.

(in-package #:clautolisp.cador)

(defun %say-measures (host &rest names-and-numbers)
  "Print the measures of an inquiry, in decimal units, when the echo is on."
  (when (%cador-cmdecho-on-p host)
    (cador-console-write
     host (cador-prompt-output host)
     (format nil "~{~A = ~A~^, ~}~%"
             (loop for (name number) on names-and-numbers by #'cddr
                   collect name collect (format nil "~,vF" (%sysvar-value host "LUPREC" 4) number)))
     :fresh-line t)))

(defun %cmd-id (host tokens)
  "ID: the point becomes LASTPOINT."
  (let ((point (%command-token-point (first tokens))))
    (cond (point (%say-measures host "X" (first point) "Y" (second point) "Z" (third point))
                 (rest tokens))
          (t tokens))))

(defun %cmd-dist (host tokens)
  "DIST: from a point to another one, or Multiple points; the distance is in DISTANCE."
  (let ((from (%command-token-point (pop tokens))) (total 0.0d0))
    (flet ((done (&rest measures)
             (host-set-derived-sysvar host "DISTANCE" total)
             (apply #'%say-measures host "Distance" total measures)))
      (cond
        ((null from) (%note-refused-input "the first point of DIST"))
        ((%command-option-p (first tokens) "m" "multiple")
         (pop tokens)
         (setf *command-keeps-point* nil)
         (multiple-value-bind (points rest) (%take-points tokens)
           (loop for (a b) on (cons from points) while b do (incf total (%vlen (%v- b a))))
           (setf tokens rest)
           (done)))
        (t
         (let* ((bricscad (%command-bricscad-p)) (token (first tokens))
                (number (and bricscad (%command-token-number token)))
                (to (cond ((equal token "")
                           (%report-inquiry-divergence "DIST and RETURN" "the distance is 0" "it waits for the point")
                           (and (not bricscad) from))
                          (number (%v+ from (list number 0.0d0 0.0d0)))
                          (t (%command-token-point token)))))
           (cond (to (pop tokens)
                     (let ((way (%v- to from)))
                       (setf total (%vlen way))
                       (done "Delta X" (first way) "Delta Y" (second way) "Delta Z" (third way))))
                 (t (%note-refused-input "~A, for the second point of DIST" (first tokens))))))))
    tokens))

(defun %report-inquiry-divergence (given autocad bricscad)
  (clautolisp.autolisp-runtime:report-vendor-divergence "inquiry-command" "COMMAND" given autocad bricscad))

;;; --- AREA ---------------------------------------------------------------------------------------------

(defun %area-of-points (points)
  "(values AREA PERIMETER) of the closed polygon of POINTS, in space."
  (let ((sum (list 0 0 0)) (origin (first points)))
    (loop for (a b) on (rest points) while b
          do (setf sum (%v+ sum (%cross-product (%v- a origin) (%v- b origin)))))
    (values (/ (%vlen sum) 2)
            (loop for (a b) on (append points (list origin)) while b sum (%vlen (%v- b a))))))

(defun %area-of-entity (host entity)
  "(values AREA PERIMETER) of ENTITY, or NIL when it has none. An open curve is closed by its chord, which
the perimeter leaves out. A line, an arc and a polyline in space have an area on BricsCAD."
  (let* ((data (entity-handle-data entity)) (type (string-upcase (%data-type-string data)))
         (row (%entity-property entity "Area"))
         (open (member type '("ARC" "LINE") :test #'string=))
         (spatial (and (string= type "POLYLINE") (logtest 8 (%group data 70 0)))))
    (when open
      (%report-inquiry-divergence (format nil "AREA of the ~A" type) "it has none" "its area and its length"))
    (when spatial
      (%report-inquiry-divergence "AREA of a 3D polyline" "0" "its area and its length")
      (unless (%command-bricscad-p) (return-from %area-of-entity (values 0.0d0 0.0d0))))
    (when (or (and open (%command-bricscad-p))
              (member type '("CIRCLE" "ELLIPSE" "LWPOLYLINE" "POLYLINE" "SPLINE") :test #'string=))
      (let ((curve (clautolisp.autolisp-host:host-curve-descriptor
                    host (handle->ename host (entity-handle-id entity)))))
        (when curve
          (let ((area (cond (spatial
                             (values (%area-of-points
                                      (loop for param from 0 to (clautolisp.autolisp-host:curve-end-param curve)
                                            collect (%3d (clautolisp.autolisp-host:curve-point-at-param curve param))))))
                            (row (ignore-errors (%get-entity-property host entity row)))
                            (t (clautolisp.autolisp-host:curve-area curve)))))
            (values (%num (or area 0)) (%num (clautolisp.autolisp-host:curve-length curve)))))))))

(defun %measure-points (points note)
  "Call NOTE with the area and the perimeter of POINTS, unless the product refuses them."
  (let ((bricscad (%command-bricscad-p)))
    (multiple-value-bind (area length) (%area-of-points points)
      (cond
        ((notevery (lambda (point) (< (abs (- (third point) (third (first points)))) 1d-9)) points)
         (%report-inquiry-divergence "AREA of points at different heights" "the area in space" "nothing is measured")
         (unless bricscad (funcall note area length)))
        ((and (< area 1d-12) (rest (rest points)))
         (%report-inquiry-divergence "AREA of points that enclose nothing" "AREA is 0" "AREA stays")
         (funcall note (if bricscad nil area) length))
        ((rest (rest points)) (funcall note area length))
        (t (%report-inquiry-divergence (format nil "~D point~:P for AREA" (length points)) "it waits for another one"
                                       "their perimeter, and AREA stays")
           (if bricscad
               (funcall note nil length)
               (%note-refused-input "~D points for AREA" (length points))))))))

(defun %cmd-area (host tokens)
  "AREA: points, or an Object (Entity on BricsCAD); Add and Subtract until RETURN. The total is in AREA,
the last perimeter in PERIMETER."
  (let ((total nil) (perimeter nil) (sign nil))
    (labels ((note (area length)
               (when area (setf total (if sign (+ (or total 0.0d0) (* sign area)) area)))
               (setf perimeter length))
             (measure (entity)
               (multiple-value-bind (area length) (%area-of-entity host entity)
                 (if area (note area length) (%note-refused-input "an object without area"))))
             (objects ()
               ;; one object ends the command, but with Add or Subtract
               (loop
                 (let ((token (first tokens)))
                   (cond ((or (null tokens) (%note-input-end token)) (return))
                         ((equal token "") (pop tokens) (return))
                         (t (let ((entities (%command-selection host (list token "") :groups nil)))
                              (unless entities (return))
                              (pop tokens)
                              (measure (first entities))
                              (unless sign (return)))))))))
      (loop
        (let ((token (first tokens)))
          (cond
            ((or (null tokens) (%note-input-end token)) (return))
            ((equal token "") (pop tokens) (return))
            ((%command-option-p token "o" "object" "e" "entity") (pop tokens) (objects)
             (unless sign (return)))
            ((%command-option-p token "a" "add") (pop tokens) (setf sign 1))
            ((%command-option-p token "s" "subtract") (pop tokens) (setf sign -1))
            ((%command-token-point token)
             (let ((points '()))
               (loop
                 (let ((token (first tokens)))
                   (cond ((or (null tokens) (%note-input-end token)) (return))
                         ((equal token "") (pop tokens) (return))
                         ((%command-option-p token "u" "undo")
                          (%report-inquiry-divergence "AREA and Undo" "the last point goes" "it is ignored")
                          (pop tokens)
                          (unless (%command-bricscad-p) (pop points)))
                         ((%command-token-point token)
                          (push (%command-token-point token) points) (pop tokens))
                         (t (return)))))
               (%measure-points (nreverse points) #'note))
             (unless sign (return)))
            (t (%note-refused-input "~A, for AREA" token) (return))))))
    (when perimeter
      (when total (host-set-derived-sysvar host "AREA" total))
      (host-set-derived-sysvar host "PERIMETER" perimeter)
      (%say-measures host "Area" (or total 0) "Perimeter" perimeter))
    tokens))

(define-cador-command "ID" '%cmd-id)
(define-cador-command "DIST" '%cmd-dist)
(define-cador-command "AREA" '%cmd-area)
