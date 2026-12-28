;;;; subentities.lisp -- the edges and the vertices of the entity at a point, for BricsCAD's VL-SUBENT-ATPOINT. Measured
;;;; in BricsCAD V25.2 and V27: probes/sunset/probe-subentities.lsp and probe-subentities-2.lsp. AutoCAD has none of
;;;; these functions.

(in-package #:clautolisp.cador)

(defun %subentity-reach (host)
  "How far from its point VL-SUBENT-ATPOINT finds something: PICKBOX and 2 pixels, between the 5.1 found and the 6.4 not
found; without a screen as other picks."
  (let ((pixel (%pixel-size host)))
    (if pixel (max *pick-tolerance* (* pixel (+ 2 (%num (%sysvar-value host "PICKBOX" 4))))) *pick-tolerance*)))

(defun %layer-seen-p (host entity)
  (let ((layer (%com-string (or (%entity-group-value entity 8) "0"))))
    (and (not (minusp (or (%layer-record-group host layer 62) 7)))
         (not (logtest 1 (or (%layer-record-group host layer 70) 0))))))

(defun %filled-at-p (host entity point reach)
  "Whether ENTITY is a SOLID, a TRACE, a HATCH or a text that covers POINT, or a text that has its point there."
  (case (entity-handle-kind entity)
    ((:solid :trace)
     (%point-inside-outline-p point (%entity-outline host entity)))
    ((:text :mtext :attdef)
     (or (let ((corners (%text-box-corners entity 0)))
           (and corners (%point-inside-outline-p point (mapcar #'list corners (append (rest corners) (list (first corners)))))))
         (<= (%distance-2d (%xy (%entity-group-value entity 10)) point) reach)))
    (:hatch
     (let ((loops (mapcar #'%hatch-loop-spans (%hatch-loops (entity-handle-data entity)))))
       (and (notany #'null loops) (%inside-loops-p loops point))))))

(defun %edges-of-polyline (host entity)
  "(values SPANS CLOSED) of a polyline of either form, or NIL."
  (let ((entity (case (entity-handle-kind entity) (:lwpolyline entity) (:polyline (%old-polyline-twin host entity)))))
    (and entity (%spans-of entity))))

(defun %edges-of-face (entity)
  "(NUMBER FROM TO) of the sides of a 3DFACE."
  (let ((corners (loop for code from 10 to 13 collect (%xy (%entity-group-value entity code)))))
    (destructuring-bind (a b c d) corners
      (list (list 1 a b) (list 2 b c) (list 3 d a) (list 4 c d)))))

(defun %subentities-near (host entity point reach)
  "((TYPE INDEX) ...) of the parts of ENTITY within REACH of POINT: 4 a vertex, from 0 on, and 2 an edge, from 1 on; at
a vertex the edges at both its sides."
  (flet ((near-p (from to bulge) (<= (nth-value 1 (%place-on-span (list nil from to bulge) point)) reach)))
    (case (entity-handle-kind entity)
      ((:lwpolyline :polyline)
       (let* ((spans (coerce (%edges-of-polyline host entity) 'list))
              (vertices (loop for span in spans collect (second span)))
              (vertex (position-if (lambda (vertex) (<= (%distance-2d vertex point) reach)) vertices)))
         (append (and vertex (list (list 4 vertex)))
                 (loop for (nil from to bulge) in spans for number from 1
                       when (near-p from to bulge) collect (list 2 number)))))
      (:3dface
       (loop for (number from to) in (%edges-of-face entity)
             when (and (< 0 (%distance-2d from to)) (near-p from to 0.0d0)) collect (list 2 number))))))

(defmethod clautolisp.autolisp-host:host-subentities-at ((host cador) point)
  (let* ((given (%world-point host point)) (point (%xy given)) (reach (%subentity-reach host))
         (found (remove-if-not (lambda (entity)
                                 (and (%layer-seen-p host entity)
                                      (or (<= (%entity-point-distance host entity given) reach)
                                          (%filled-at-p host entity point reach))))
                               (%selectable-entities host))))
    ;; of two entities it finds none
    (when (= 1 (length found))
      (let ((entity (first found)))
        (flet ((name (entity) (handle->ename host (entity-handle-id entity))))
          (if (eq :insert (entity-handle-kind entity))
              (multiple-value-bind (distance part containers) (%nested-part host entity given)
                (declare (ignore distance))
                (list (list* 16 0 (name (or part entity)) (mapcar #'name containers))))
              (append (loop for (type number) in (%subentities-near host entity (funcall '%place-as-seen host entity given) reach)
                            collect (list type number (name entity)))
                      (list (list 16 0 (name entity))))))))))
