;;;; bricscad-functions.lisp -- what some functions of BricsCAD ask of the drawing: VL-LOCAL-UNDO-..., VL-ANNOTATIVE-...
;;;; VL-VECTOR-PROJECT-POINTTOENTITY and BPOLY. Measured in BricsCAD V25.2 and V27: probes/sunset/probe-undo-annotative.lsp
;;;; and probe-local-undo-2.lsp. AutoCAD has none of them.

(in-package #:clautolisp.cador)

;;; --- local undo ---------------------------------------------------------------------------------------------------

;;; BricsCAD keeps one state only, that of the last push: every pop goes back to it, so that the outer pop of two
;;; does not take back what was changed between the two pushes, though its documentation says so.

(defmethod clautolisp.autolisp-host:host-local-undo ((host cador) operation)
  (let* ((session (cador-document-session host)) (drawing (cador-active-drawing host))
         (kept (doc-session-local-undo session))
         ;; one of a drawing that is not here any more is gone
         (pushes (if (and kept (eq drawing (local-undo-drawing kept))) (local-undo-pushes kept) 0)))
    (flet ((keep (pushes)
             (setf (doc-session-local-undo session)
                   (and (plusp pushes)
                        (make-local-undo :drawing drawing :pushes pushes
                                         :state (clautolisp.drawing:copy-drawing drawing)))))
           (go-back ()
             ;; this uses the state up
             (clautolisp.drawing:restore-drawing drawing (local-undo-state kept)
                                                 :header-variable-p #'drawing-saved-sysvar-p)))
      (ecase operation
        (:steps pushes)
        (:clear (keep 0) t)
        (:push (keep (1+ pushes)) t)
        (:pop (when (plusp pushes) (go-back) (keep (1- pushes)) t))
        (:reset (when (plusp pushes) (go-back) (keep 0) t))))))

;;; --- annotation scales --------------------------------------------------------------------------------------------

(defun %annotation-scales (host)
  "((NAME . HANDLE) ...) of ACAD_SCALELIST."
  (let ((dictionary (%named-object-handle host "ACAD_SCALELIST")))
    (when (and dictionary (%live-handle-p host dictionary))
      (loop for (nil . handle) in (%dictionary-entries host dictionary)
            for name = (%scale-name host handle)
            when name collect (cons name handle)))))

(defun %scale-name (host handle)
  (let ((scale (and handle (safe-find-entity (cador-active-drawing host) handle))))
    (and scale (not (entity-handle-deleted-p scale)) (%entity-group-value scale 300))))

(defmethod clautolisp.autolisp-host:host-annotation-scales ((host cador))
  (mapcar #'car (%annotation-scales host)))

(defmethod clautolisp.autolisp-host:host-add-annotation-scale ((host cador) name paper drawing)
  (let ((dictionary (%named-object-handle host "ACAD_SCALELIST")))
    (when dictionary
      (unless (assoc name (%annotation-scales host) :test #'string-equal)
        (let ((keys (mapcar #'car (%dictionary-entries host dictionary))))
          (%add-dictionary-object host dictionary
                                  (loop for number from 1 for key = (format nil "*A~D" number)
                                        unless (member key keys :test #'string-equal) return key)
                                  (list (cons 0 "SCALE") (cons 330 dictionary) (cons 100 "AcDbScale") (cons 70 0)
                                        (cons 300 name) (cons 140 (float paper 1d0)) (cons 141 (float drawing 1d0))
                                        (cons 290 0)))))
      t)))

(defmethod clautolisp.autolisp-host:host-remove-annotation-scale ((host cador) name)
  (let ((handle (cdr (assoc name (%annotation-scales host) :test #'string-equal))))
    (when (and handle
               (string/= name "1:1")
               (not (equalp name (%text-sysvar host "CANNOSCALE"))))
      (%erase-dictionary-object host handle))
    t))

(defun %text-sysvar (host name)
  (let ((value (host-getvar host name)))
    (if (typep value 'clautolisp.autolisp-runtime:autolisp-string)
        (clautolisp.autolisp-runtime:autolisp-string-value value)
        value)))

(defmethod clautolisp.autolisp-host:host-object-annotation-scales ((host cador) ename)
  (let* ((entity (%object-of-ename host ename)) (kind (and (typep entity 'entity-handle) (entity-handle-kind entity)))
         (dictionary (and kind (%extension-dictionary-handle host (entity-handle-id entity)))))
    (flet ((entry (dictionary key)
             (and dictionary (%live-handle-p host dictionary)
                  (cdr (assoc key (%dictionary-entries host dictionary) :test #'string-equal)))))
      (values
       ;; the data of each scale: its 340 is the SCALE
       (let ((data (entry (entry dictionary "AcDbContextDataManager") "ACDB_ANNOTATIONSCALES")))
         (when (and data (%live-handle-p host data))
           (loop for (nil . handle) in (%dictionary-entries host data)
                 for name = (%scale-name host (%entity-group-value (safe-find-entity (cador-active-drawing host) handle) 340))
                 when name collect name)))
       ;; SPEC-UNCERTAIN: LEADER and MULTILEADER were not measured
       (and (member kind '(:text :mtext :insert :attdef :hatch :dimension :tolerance :leader :multileader)) t)))))

;;; --- projection ---------------------------------------------------------------------------------------------------

(defun %on-plane (point direction origin normal)
  "Where the line through POINT along DIRECTION meets the plane, or NIL when it runs along it."
  (flet ((dot (a b) (reduce #'+ (mapcar #'* a b))))
    (let ((slope (dot direction normal)))
      (unless (<= (abs slope) (* 1d-9 (sqrt (dot direction direction)) (sqrt (dot normal normal))))
        (let ((far (/ (dot (mapcar #'- origin point) normal) slope)))
          (mapcar (lambda (from way) (+ from (* far way))) point direction))))))

(defun %project-to-triangle (point direction a b c)
  (flet ((cross (p q)
           (destructuring-bind ((px py pz) (qx qy qz)) (list p q)
             (list (- (* py qz) (* pz qy)) (- (* pz qx) (* px qz)) (- (* px qy) (* py qx)))))
         (way (from to) (mapcar #'- to from))
         (dot (p q) (reduce #'+ (mapcar #'* p q))))
    (let ((normal (cross (way a b) (way a c))))
      (when (< 1d-18 (dot normal normal))
        (let ((place (%on-plane point direction a normal)))
          (and place
               (loop for (from to) in (list (list a b) (list b c) (list c a))
                     always (<= (* -1d-9 (dot normal normal)) (dot normal (cross (way from to) (way from place)))))
               place))))))

(defmethod clautolisp.autolisp-host:host-project-to-entity ((host cador) point direction ename)
  (let ((entity (%object-of-ename host ename)))
    (when (typep entity 'entity-handle)
      (case (entity-handle-kind entity)
        (:3dface
         (destructuring-bind (a b c d) (loop for code from 10 to 13 collect (%3d (%entity-group-value entity code)))
           (or (%project-to-triangle point direction a b c) (%project-to-triangle point direction a c d))))
        (:circle
         (%project-to-plane point direction entity (third (%3d (%entity-group-value entity 10)))
                            (lambda (place)
                              (<= (%distance-2d place (%xy (%entity-group-value entity 10)))
                                  (+ 1d-9 (%num (%entity-group-value entity 40)))))))
        (:lwpolyline
         (multiple-value-bind (spans closed) (%spans-of entity)
           (when closed
             (%project-to-plane point direction entity (%num (or (%entity-group-value entity 38) 0))
                                (lambda (place)
                                  (%inside-loops-p (list (coerce spans 'list)) place))))))))))

(defun %project-to-plane (point direction entity elevation inside-p)
  "The place in the plane of ENTITY, at ELEVATION, when INSIDE-P accepts it."
  (let* ((normal (mapcar #'%num (or (%entity-group-value entity 210) '(0 0 1)))) (axes (%plane-axes normal))
         (place (%on-plane point direction (%plane->world axes (list 0d0 0d0 elevation)) normal)))
    (and place (funcall inside-p (%xy (%world->plane axes place))) place)))

;;; --- BPOLY --------------------------------------------------------------------------------------------------------

(defmethod clautolisp.autolisp-host:host-boundary-polyline ((host cador) point)
  (flet ((last-handle () (let ((ename (host-entlast host))) (and ename (clautolisp.autolisp-runtime:autolisp-ename-value ename)))))
    (let ((before (last-handle)) (*outer-loop-only* t))
      (%execute-command-tokens
       host (list "_.-BOUNDARY" (clautolisp.autolisp-runtime:command-token-from-value (mapcar #'%num point)) ""))
      (unless (equal before (last-handle)) (host-entlast host)))))
