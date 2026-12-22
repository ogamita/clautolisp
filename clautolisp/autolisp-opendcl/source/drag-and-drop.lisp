(in-package #:clautolisp.autolisp-opendcl)

;;;; drag-and-drop.lisp -- what the user drags to a control.
;;;;
;;;; The renderer says with the event Dropped what goes to a list or to a tree for
;;;; which the program has no handler, and with Taken what was moved away from one.

(defun drag-event-p (name)
  (member name '("DragnDropBegin" "DragOverFromControl" "DragnDropFromControl"
                 "DragnDropFromOther" "Dropped" "Taken")
          :test #'string-equal))

(defun drop-place (control place)
  "The PLACE of the mouse on CONTROL as an argument of a handler: a point, or an
item of a tree, NIL when there is none."
  (if (listp place)
      (mapcar (lambda (coordinate) (coerce coordinate 'double-float)) place)
      (let ((item (item-by-id control place)))
        (and item (item-name item)))))

(defun drag-event (control name arguments)
  "Deal with the event NAME of CONTROL. Return what its handler returns."
  (flet ((is (event) (string-equal name event)))
    (cond ((is "Dropped") (apply #'put-dropped control arguments) nil)
          ((is "Taken") (take-away control (first arguments)) nil)
          ((is "DragnDropBegin") (call-handler control name '()))
          ((is "DragnDropFromOther")
           (call-handler control name
                         (list (drop-place control (first arguments)))))
          (t
           (destructuring-bind (number id place) arguments
             (let* ((form (find-active-form number))
                    (source (and form (find-control-by-id form id))))
               ;; its form may have been closed meanwhile
               (when source
                 (call-handler control name
                               (list (project-key (form-project form))
                                     (form-name form) (control-name source)
                                     (drop-place control place))))))))))

(defun parts (text delimiters emptyp)
  "The parts of TEXT between DELIMITERS, the empty ones too if EMPTYP."
  (loop with start = 0
        for end = (position-if (lambda (c) (find c delimiters)) text :start start)
        for part = (subseq text start end)
        when (or emptyp (string/= part "")) collect part
        while end
        do (setf start (1+ end))))

(defun lines-of (text)
  (parts text '(#\Return #\Newline) nil))

(defun put-dropped (control place text source movep)
  "Put TEXT in CONTROL, before the row PLACE, or under the item PLACE. SOURCE are the
rows or the item it comes from when they are of CONTROL too: remove them if MOVEP."
  (ecase (control-type control)
    (:list-box (put-in-list-box control place text source movep))
    (:list-view (put-in-list-view control place text source movep))
    (:tree (put-in-tree control place text source movep))))

(defun take-away (control items)
  "The user has moved ITEMS from CONTROL to elsewhere."
  (case (control-type control)
    ((:list-box :dwg-list)
     (delete-items control items)
     (tell-selection control))
    (:list-view (delete-items control items))
    (:tree (let ((item (item-by-id control (first items))))
             (when item (delete-tree-item control item))))))

(defun delete-items (control indices)
  (dolist (index (sort (copy-list indices) #'>))
    (if (control-list-view control)
        (delete-row control index)
        (delete-item control index))))

(defun place-without (place indices)
  "Where PLACE is once the rows INDICES are gone."
  (- place (count-if (lambda (index) (< index place)) indices)))

(defun tell-selection (control)
  "Call the handler of SelChanged of CONTROL, a list box, as when the user
selects."
  (let ((selection (control-selection control)))
    (call-handler control "SelChanged"
                  (if (multiple-selection-p control)
                      (list (length selection) "")
                      (list (current-index control)
                            (or (item control (current-index control)) ""))))))

(defun put-in-list-box (control place text source movep)
  (when movep
    (setf place (place-without place source))
    (delete-items control source))
  (let ((new (loop for line in (lines-of text)
                   for index from (min place (item-count control))
                   do (insert-item control index line)
                   collect index)))
    (when new
      (put-selection control
                     (if (multiple-selection-p control)
                         (sort (append new (control-selection control)) #'<)
                         (list (first new)))))
    (tell-selection control)))

(defun put-in-list-view (control place text source movep)
  "A line of TEXT is a row, its cells with tabs between them."
  ;; as OpenDCL, no image unless it was already here
  (let ((image (if source
                   (cell-image (cell (find-row control (first source)) 0))
                   -1)))
    (when movep
      (setf place (place-without place source))
      (delete-items control source))
    (setf place (min place (length (rows control))))
    (dolist (line (lines-of text))
      (let ((index (add-row control
                            (make-row (loop for text in (parts line '(#\Tab) t)
                                            for number = image then -1
                                            collect (make-cell text number)))
                            place)))
        (put-selection control
                       (if (control-value control "MultipleSelection")
                           (sort (adjoin index
                                         (copy-list (control-selection control)))
                                 #'<)
                           (list index)))
        (put-mark control index)
        (setf place (1+ index))))))

(defun tree-item-parts (item)
  "ITEM and what is under it: ((TEXT KEY IMAGE...) CHILD...)."
  (cons (list (tree-item-text item) (tree-item-key item) (tree-item-image item)
              (tree-item-selected-image item) (tree-item-open-image item))
        (mapcar #'tree-item-parts (tree-item-children item))))

(defun add-tree-parts (control parent before parts keysp)
  "The reverse, the new item being under PARENT, before BEFORE or at the end."
  (destructuring-bind ((text key . images) . children) parts
    (let ((item (apply #'add-tree-item control parent before text (if keysp key "")
                       images)))
      (dolist (child children item)
        (add-tree-parts control item nil child keysp)))))

(defun put-in-tree (control place text source movep)
  (let* ((parent (or (item-by-id control place) (tree-root control)))
         (first (first (tree-item-children parent)))
         (item (and source (item-by-id control (first source)))))
    (cond ((and source (or (null item) (and movep (inside-p parent item)))))
          (item
           (let ((parts (tree-item-parts item)))
             (when movep
               ;; the new ones have the same keys
               (dolist (one (cons item (items-under item)))
                 (remhash (tree-item-key one) (tree-keys (control-tree control)))))
             (select-tree-item control
                               (add-tree-parts control parent first parts movep))
             (when (and movep (live-item-p control item))
               (delete-tree-item control item))))
          (t (select-tree-item control
                               (add-tree-item control parent first text "" -1 -1
                                              -1))))))
