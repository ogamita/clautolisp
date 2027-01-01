;;;; -*- mode:lisp; coding:utf-8 -*-
;;;;
;;;; Methods of hatches, references, meshes and leaders, and properties of solids: GetLoopAt, ConvertToStaticBlock,
;;;; ConvertToAnonymousBlock, ResetBlock, AppendVertex, Evaluate, History, Position (probes/sunset/probe-entity-members.lsp
;;;; and -2).

(in-package #:clautolisp.cador)

;;; --- Hatches --------------------------------------------------------------------------------------------------------

(defun %hatch-loop-at (host entity index)
  "Hatch.GetLoopAt(Index, Loop): the objects that the loop INDEX was made of, when the hatch follows them."
  (when (and (eql -1 (%com-plain index)) (%bricscad-p)) (return-from %hatch-loop-at (list nil)))
  (let* ((loops (%hatch-loops (entity-handle-data entity))) (index (%index-argument index (length loops) "GetLoopAt"))
         (handles (loop for (code . value) in (nth index loops) when (eql code 330) collect value)))
    (list (and handles (%com-array :object (mapcar (lambda (handle) (%handle->vla host handle)) handles))))))

;;; --- References -----------------------------------------------------------------------------------------------------

(defun %copy-block-as (host source name)
  "Make the block NAME, with what is in the block SOURCE."
  (let ((header (%put-group (copy-tree (symbol-table-record-data (cador-find-table-record host :block-record source))) 2 name)))
    ;; a new object has its own handle
    (setf header (%drop-groups header 5 330 360))
    (cador-add-table-record host (make-symbol-table-record :kind :block-record :name name :data header))
    (clautolisp.drawing:add-block (cador-active-drawing host) name header)
    (dolist (handle (%block-entity-handles host source))
      (%clone-entity-with-run host (cador-find-entity-by-handle host handle) :signal nil :block name))
    name))

(defun %convert-to-anonymous-block (host entity)
  "Insert.ConvertToAnonymousBlock(): the reference shows a block of its own, also when its block is not dynamic."
  (let ((data (entity-handle-data entity)))
    (%change-entity entity (%put-group data 2 (%copy-block-as host (%com-string (%group data 2))
                                                              (%allocate-anonymous-block-name host))))))

(defun %convert-to-static-block (host entity name)
  "Insert.ConvertToStaticBlock(NewBlockName)."
  (let ((name (%string-argument name)) (data (entity-handle-data entity)))
    (cond ((not (cador-find-table-record host :block-record name))
           (%change-entity entity (%put-group data 2 (%copy-block-as host (%com-string (%group data 2)) name))))
          ;; BricsCAD does nothing with a name that is taken; AutoCAD has made an anonymous block before it refuses the name
          ((not (%bricscad-p))
           (%convert-to-anonymous-block host entity)
           (%automation-error "Automation Error. Duplicate key")))))

(defun %nothing-to-do (host entity)
  "ResetBlock of a block that is not dynamic; Evaluate of a leader, which is drawn again after each change."
  (declare (ignore host entity))
  nil)

;;; --- Meshes ---------------------------------------------------------------------------------------------------------

(defun %append-mesh-row (host entity points)
  "PolygonMesh.AppendVertex(Vertex): one more row, of N points. BricsCAD does nothing."
  (unless (%bricscad-p)
    (let* ((data (entity-handle-data entity)) (row (%point-values points "AppendVertex" 3)))
      (unless (= (length row) (%group data 72 0))
        (%automation-error "Automation Error. Invalid argument vertex in IAcadPolygonMesh::AppendVertex"))
      (%put-vertices host entity
                     (append (mapcar (lambda (vertex) (%3d (%entity-group-value vertex 10))) (%own-vertices host entity)) row))
      (%change-entity entity (%put-group (entity-handle-data entity) 71 (1+ (%group data 71 0)))))))

;;; --- Solids ---------------------------------------------------------------------------------------------------------

;;; Whether a solid records its history is an object that clautolisp does not have: it is kept for the session.

(defun %solid-note (host entity name)
  (gethash (format nil "SOLID:~A:~A" (entity-handle-id entity) name) (cador-live-collection-ids host)))
(defun (setf %solid-note) (value host entity name)
  (setf (gethash (format nil "SOLID:~A:~A" (entity-handle-id entity) name) (cador-live-collection-ids host)) value))

(define-entity-property "History" (:3dsolid)
  :get (progn data (%vlax-boolean (%solid-note host entity name)))
  :put (progn (setf (%solid-note host entity name) (and value t)) data))
(define-entity-property "ShowHistory" (:3dsolid)
  :get (progn data (%vlax-boolean (%solid-note host entity name)))
  :put (progn (setf (%solid-note host entity name) (and value t)) data))

(defun %put-solid-position (host entity data point name)
  (unless (%bricscad-p) (%automation-error "Automation Error. No description was entered."))
  (let ((way (%v- point (%3d (%unwrap-com-point (funcall (second (%entity-property entity name)) host entity data) name)))))
    (%move-entity host entity (apply #'%translation way))
    (entity-handle-data entity)))
