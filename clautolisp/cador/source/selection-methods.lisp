;;;; selection-methods.lisp -- SSNAMEX: how the entities of a selection set were selected. Measured on AutoCAD 2022,
;;;; BricsCAD V25.2 and V27: probes/sunset/probe-ssnamex.lsp.
;;;;
;;;; PICKSET-PICKED holds (ENTITY METHOD . PLACE); an entity without an entry came in by SSADD, "_X", "_A" or "_L" and is
;;;; of the method 0. The METHOD is 1, a pick, with the PLACE (:POINT P); 2 or 3, a window or a crossing, with
;;;; (:RECTANGLE P1 P2) or (:POLYGON P...), the same (EQ) for all that one selection took; 4, a fence, with
;;;; (:FENCE P...); 6, the implied set. The points are in the world.
;;;;
;;;; AutoCAD's rectangles are half a pixel larger on each side than the points given: not done here.

(in-package #:clautolisp.cador)

(defun %fence-segment-hits (host entity from to)
  "The points where the segment FROM TO meets ENTITY, from FROM on."
  (let* ((line (make-entity-handle :kind :line :data (list (cons 0 "LINE") (cons 10 (%xyz from)) (cons 11 (%xyz to)))))
         (flat (ignore-errors (entity-intersect-with host line entity 0)))
         (hits (or (loop for (x y z) on flat by #'cdddr collect (list x y z))
                   ;; texts, inserts and others by their outlines
                   (let ((d (%v- to from)))
                     (loop for segment in (%entity-outline host entity)
                           for way = (%ss-way-along (list (list from to)) (list segment))
                           when way collect (%xyz (%v+ from (%v* way d))))))))
    (sort (remove-duplicates hits :test (lambda (p q) (< (%distance-2d p q) 1d-9)))
          #'< :key (lambda (p) (%distance-2d p from)))))

(defun %fence-hits (host entity points bricscad)
  "Where the fence POINTS meets ENTITY: along the fence on AutoCAD, a point on a circle twice; backwards on BricsCAD."
  (let ((hits (loop for (from to) on points while to append (%fence-segment-hits host entity from to))))
    (cond (bricscad (reverse hits))
          ((eq :circle (entity-handle-kind entity)) (loop for hit in hits collect hit collect hit))
          (t hits))))

(defun %selection-corners (place bricscad)
  "The corners of the PLACE of a window or a crossing, in the order of the product: AutoCAD starts a rectangle at the
upper left and gives a polygon backwards, BricsCAD starts at the first corner's side."
  (destructuring-bind (kind . points) place
    (if (eq :polygon kind)
        (if bricscad points (reverse points))
        (destructuring-bind ((x1 y1 &rest r1) (x2 y2 &rest r2)) points
          (declare (ignore r1 r2))
          (unless bricscad (psetf x1 (min x1 x2) x2 (max x1 x2) y1 (min y1 y2) y2 (max y1 y2)))
          (list (list x1 y2) (list x2 y2) (list x2 y1) (list x1 y1))))))

(defun %ssnamex-answer (host set index bricscad)
  (let ((outlines '()))
    (flet ((point-at (point) (list 0 (%xyz point))))
      (let ((answer
              (loop for entity in (if index (list (nth index (pickset-members set))) (pickset-members set))
                    for (method . place) = (rest (assoc entity (pickset-picked set)))
                    collect (list* (cond ((null method) 0) ((and bricscad (eql 6 method)) 0) (t method))
                                   (handle->ename host (entity-handle-id entity))
                                   0
                                   (case method
                                     (1 (list (point-at (second place))))
                                     ((2 3)
                                      (unless (member place outlines :test #'eq)
                                        (setf outlines (append outlines (list place))))
                                      (list (- (1+ (position place outlines :test #'eq)))))
                                     (4 (mapcar #'point-at (%fence-hits host entity (rest place) bricscad))))))))
        (append answer
                (loop for place in outlines for number from 1
                      collect (cons (- number) (mapcar #'point-at (%selection-corners place bricscad)))))))))

(defun %same-answer-p (one other)
  (typecase one
    (cons (and (consp other) (%same-answer-p (car one) (car other)) (%same-answer-p (cdr one) (cdr other))))
    (clautolisp.autolisp-runtime:autolisp-ename
     (and (typep other 'clautolisp.autolisp-runtime:autolisp-ename)
          (equal (clautolisp.autolisp-runtime:autolisp-ename-value one)
                 (clautolisp.autolisp-runtime:autolisp-ename-value other))))
    (t (eql one other))))

(defmethod clautolisp.autolisp-host:host-ssnamex ((host cador) ap index)
  (let ((set (ap->pickset host ap 'ssnamex)) (index (and index (not (minusp index)) index)))
    (when (and (pickset-members set) (or (null index) (< index (length (pickset-members set)))))
      (let ((autocad (%ssnamex-answer host set index nil)) (bricscad (%ssnamex-answer host set index t)))
        (unless (%same-answer-p autocad bricscad)
          (clautolisp.autolisp-runtime:report-vendor-divergence
           "host-answer" "SSNAMEX" "a set taken by a window, a polygon, a fence or as the implied one"
           "rectangles from their upper left corner, polygons backwards, the points along a fence, the method 6 for the implied set"
           "outlines from the first corner given, the points of a fence from its end, the method 0 for the implied set"))
        (if (%command-bricscad-p) bricscad autocad)))))
