(in-package #:clautolisp.drawing)

;;;; What was changed in a drawing between two moments, to be made again on another state of it.
;;;;
;;;; A command given over several calls runs again with each of them, on the drawing as it was
;;;; before it (cador/source/command-api.lisp). What the program did between the calls is found
;;;; with a mark: MARK-DRAWING when the call ends, DRAWING-CHANGES when the next one begins. A mark
;;;; keeps the lists of the drawing, not copies: every change makes a new list.

(defstruct (drawing-mark (:conc-name mark-))
  (entities (make-hash-table :test #'equal))   ; key -> (DATA DELETED-P BLOCK LAYER KIND)
  (records '())                                ; (KIND NAME RECORD . DATA)
  (blocks '())                                 ; (NAME . HEADER)
  (objects '())                                ; (HANDLE . DATA)
  (dictionaries '()))                          ; see %DICTIONARY-LIST

(defun %entity-state (entity)
  (list (entity-handle-data entity) (entity-handle-deleted-p entity) (entity-handle-block entity)
        (entity-handle-layer entity) (entity-handle-kind entity)))

(defun %hash-list (table)
  (let ((list '())) (maphash (lambda (key value) (push (cons key value) list)) table) list))

(defun %record-list (drawing)
  (loop for (kind . table) in (%hash-list (drawing-tables drawing))
        append (loop for (name . record) in (%hash-list table)
                     collect (list* kind name record (symbol-table-record-data record)))))

(defun %dictionary-list (dictionary &optional path)
  "((PATH KEY) . VALUE) of all the entries below DICTIONARY; the value of a dictionary is :DICTIONARY."
  (when (dictionary-p dictionary)
    (loop for (key . value) in (%hash-list (dictionary-entries dictionary))
          if (dictionary-p value)
            collect (cons (list path key) :dictionary)
            and append (%dictionary-list value (append path (list key)))
          else collect (cons (list path key) value))))

(defun mark-drawing (drawing)
  "A mark of DRAWING as it is, for DRAWING-CHANGES."
  (let ((mark (make-drawing-mark :records (%record-list drawing)
                                 :blocks (%hash-list (drawing-blocks drawing))
                                 :objects (%hash-list (drawing-objects drawing))
                                 :dictionaries (%dictionary-list (drawing-named-object-dictionary drawing)))))
    (maphash (lambda (key entity) (setf (gethash key (mark-entities mark)) (%entity-state entity)))
             (drawing-entities drawing))
    mark))

(defun marked-entity-data (mark key)
  "(values DATA DELETED-P PRESENT-P) of the entity KEY when MARK was made."
  (multiple-value-bind (state present) (gethash key (mark-entities mark))
    (values (first state) (second state) present)))

(defstruct (drawing-change (:conc-name change-))
  what        ; :ENTITY, :RECORD, :BLOCK, :OBJECT or :ENTRY
  key         ; its handle; (KIND NAME); a name; a handle; (PATH KEY)
  value       ; what is there now
  gone        ; true when nothing is
  object)     ; the ENTITY-HANDLE or the record, which stays the same

(defun %changed-pairs (what now then test)
  "The changes of kind WHAT from the pairs THEN to the pairs NOW, (KEY . VALUE)."
  (let ((old (make-hash-table :test test)) (seen (make-hash-table :test test)))
    (loop for (key . value) in then do (setf (gethash key old) value))
    (append (loop for (key . value) in now
                  do (setf (gethash key seen) t)
                  unless (multiple-value-bind (before present) (gethash key old)
                           (and present (or (eq before value) (equalp before value))))
                    collect (make-drawing-change :what what :key key :value value))
            (loop for (key) in then
                  unless (gethash key seen) collect (make-drawing-change :what what :key key :gone t)))))

(defun drawing-changes (drawing mark)
  "The changes of DRAWING since MARK, in an order in which they can be made."
  (flet ((records (list) (loop for (kind name nil . data) in list collect (cons (list kind name) data))))
    (append
     (let ((changes (%changed-pairs :record (records (%record-list drawing)) (records (mark-records mark)) #'equalp)))
       (dolist (change changes changes)
         (destructuring-bind (kind name) (change-key change)
           (setf (change-object change) (gethash name (gethash kind (drawing-tables drawing)
                                                               (load-time-value (make-hash-table :test #'equalp))))))))
     (%changed-pairs :block (%hash-list (drawing-blocks drawing)) (mark-blocks mark) #'equalp)
     (%changed-pairs :object (%hash-list (drawing-objects drawing)) (mark-objects mark) #'equalp)
     (loop for key in (reverse (drawing-creation-order drawing))
           for entity = (gethash key (drawing-entities drawing))
           for state = (and entity (%entity-state entity))
           for before = (gethash key (mark-entities mark))
           when (and entity (not (and before (every #'eq state before))))
             collect (make-drawing-change :what :entity :key key :value state :object entity))
     ;; those with the shortest path first: a dictionary before what is in it
     (sort (%changed-pairs :entry (%dictionary-list (drawing-named-object-dictionary drawing))
                           (mark-dictionaries mark) #'equalp)
           #'< :key (lambda (change) (length (first (change-key change))))))))

(defun make-change-again (drawing change)
  "Make CHANGE in DRAWING, which may be in another state than when it was found."
  (let ((key (change-key change)) (value (change-value change)) (object (change-object change)))
    (ecase (change-what change)
      (:entity
       (destructuring-bind (data deleted-p block layer kind) value
         (let ((entity (gethash key (drawing-entities drawing))))
           (unless entity
             (setf entity object
                   (gethash key (drawing-entities drawing)) entity)
             (push key (drawing-creation-order drawing)))
           (setf (entity-handle-data entity) data (entity-handle-deleted-p entity) deleted-p
                 (entity-handle-block entity) block (entity-handle-layer entity) layer
                 (entity-handle-kind entity) kind))))
      (:record
       (destructuring-bind (kind name) key
         (let ((table (or (gethash kind (drawing-tables drawing))
                          (setf (gethash kind (drawing-tables drawing)) (make-hash-table :test #'equalp)))))
           (cond ((change-gone change) (remhash name table))
                 (t (let ((record (gethash name table)))
                      (unless record (setf record object (gethash name table) record))
                      (setf (symbol-table-record-name record) name
                            (symbol-table-record-data record) value)))))))
      ((:block :object)
       (let ((table (if (eq :block (change-what change)) (drawing-blocks drawing) (drawing-objects drawing))))
         (if (change-gone change) (remhash key table) (setf (gethash key table) value))))
      (:entry
       (destructuring-bind (path name) key
         (let ((dictionary (drawing-named-object-dictionary drawing)))
           (dolist (step path)
             (setf dictionary (and (dictionary-p dictionary) (gethash step (dictionary-entries dictionary)))))
           (when (dictionary-p dictionary)
             (let ((entries (dictionary-entries dictionary)))
               (cond ((change-gone change) (remhash name entries))
                     ((not (eq value :dictionary)) (setf (gethash name entries) value))
                     ((not (dictionary-p (gethash name entries)))
                      (setf (gethash name entries) (make-dictionary))))))))))
    drawing))

(defun order-new-entities (drawing base)
  "Put the entities at the end of DRAWING that BASE, an earlier copy of it, does not have in the order of their handles.
New ones between older ones, as the vertices of a polyline that was a light one, stay where they are."
  (let* ((order (drawing-creation-order drawing))
         (end (or (position-if (lambda (key) (nth-value 1 (gethash key (drawing-entities base)))) order)
                  (length order))))
    (setf (drawing-creation-order drawing)
          (append (sort (subseq order 0 end) #'> :key #'handle->integer) (nthcdr end order)))
    drawing))
