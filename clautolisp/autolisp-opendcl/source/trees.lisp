(in-package #:clautolisp.autolisp-opendcl)

;;;; trees.lisp -- the functions of trees.
;;;;
;;;; clautolisp holds the items, which are open and which one is selected. A tree
;;;; begins empty each time its form is opened. The renderer gets what a program
;;;; does to it, in order, as the property Changes, which exists only between the
;;;; two: it says so in return with SelectedItem, ItemOpen and EditedLabel. As in
;;;; list-controls.lisp, this does what OpenDCL does where its documentation says
;;;; something else.
;;;;
;;;; An item goes by its key, a string, if it has one, or else by its handle, here
;;;; a number that no other item has.

(defvar *tree-item-count* 0 "The handle of the last item made.")

(defmethod print-object ((item tree-item) stream)
  ;; it has its parent, which has it
  (print-unreadable-object (item stream)
    (format stream "tree item ~D ~S" (tree-item-id item) (tree-item-text item))))

(defun prepare-tree (control)
  "CONTROL is about to be shown."
  (when (eq (control-type control) :tree)
    (setf (control-tree control) (make-tree))))

(defun note-tree-change (control &rest change)
  (push change (tree-changes (control-tree control)))
  (changed-later control "Changes"))

(defun tree-to-wire (control)
  "What was done to CONTROL since the last time."
  (reverse (shiftf (tree-changes (control-tree control)) '())))

;;; Finding

(defun item-by-id (control id)
  (gethash id (tree-items (control-tree control))))

(defun item-by-key (control key)
  (if (string= key "")
      ;; as in OpenDCL, the oldest of the items without a key
      (loop with oldest = nil
            for item being the hash-values of (tree-items (control-tree control))
            when (and (string= "" (tree-item-key item))
                      (or (null oldest)
                          (< (tree-item-id item) (tree-item-id oldest))))
              do (setf oldest item)
            finally (return oldest))
      (gethash key (tree-keys (control-tree control)))))

(defun tree-item-value (item)
  "What a program gets for ITEM; NIL for none."
  (cond ((null item) nil)
        ((string= "" (tree-item-key item)) (tree-item-id item))
        (t (make-autolisp-string (tree-item-key item)))))

(defun take-tree-item (control)
  "The item the next argument names, by its key or its handle, or NIL."
  (if (string-next-p)
      (item-by-key control (take-string))
      (item-by-id control (take-data))))

(defun tree-root (control)
  (tree-top (control-tree control)))

(defun top-level-p (item) (null (tree-item-parent (tree-item-parent item))))

(defun parent-item (item)
  (unless (top-level-p item) (tree-item-parent item)))

(defun next-sibling (item)
  (second (member item (tree-item-children (tree-item-parent item)))))

(defun previous-sibling (item)
  (loop for (one next) on (tree-item-children (tree-item-parent item))
        when (eq next item) return one))

(defun next-visible (item)
  "The item under ITEM, whether or not it is in the part of the tree one sees."
  (if (and (tree-item-open item) (tree-item-children item))
      (first (tree-item-children item))
      (loop for above = item then (tree-item-parent above)
            while (tree-item-parent above)
            thereis (next-sibling above))))

(defun previous-visible (item)
  (let ((before (previous-sibling item)))
    (if before
        (loop while (and (tree-item-open before) (tree-item-children before))
              do (setf before (first (last (tree-item-children before))))
              finally (return before))
        (parent-item item))))

(defun inside-p (item other)
  "Whether ITEM is OTHER or something under it."
  (loop for above = item then (tree-item-parent above)
        while above
        thereis (eq above other)))

(defun items-under (item)
  "The items under ITEM, each after those under it."
  (loop for child in (tree-item-children item)
        append (items-under child)
        collect child))

;;; What an item goes through. The handlers run here too, as in OpenDCL, not only
;;; when it is the user who does it.

(defun call-item-handler (control event item)
  (call-handler control event
                (list (tree-item-text item) (item-name item))))

(defun item-name (item)
  "ITEM as an argument of CALL-HANDLER."
  (if (string= "" (tree-item-key item)) (tree-item-id item) (tree-item-key item)))

(defun live-item-p (control item)
  (eq item (item-by-id control (tree-item-id item))))

(defun open-item (control item always)
  "Show what is under ITEM. The handlers hear of it if ALWAYS, or if it was never
open."
  (when (and (tree-item-children item) (not (tree-item-open item)))
    (let ((tell (or always (not (tree-item-opened item)))))
      (when tell (call-item-handler control "ItemExpanding" item))
      ;; the handler may have changed what is under it, or removed it
      (when (and (live-item-p control item) (tree-item-children item)
                 (not (tree-item-open item)))
        (setf (tree-item-open item) t
              (tree-item-opened item) t)
        (note-tree-change control :open (tree-item-id item) t)
        (when tell (call-item-handler control "ItemExpanded" item))))))

(defun close-item (control item)
  (when (tree-item-open item)
    (setf (tree-item-open item) nil)
    (note-tree-change control :open (tree-item-id item) nil)
    (let ((selected (tree-selected (control-tree control))))
      (when (and selected (not (eq selected item)) (inside-p selected item))
        (select-tree-item control item)))))

(defun reveal-item (control item)
  "Open what ITEM is in. Return whether it is still there."
  (dolist (above (nreverse (loop for above = (parent-item item)
                                   then (parent-item above)
                                 while above collect above)))
    (when (live-item-p control above) (open-item control above t)))
  (live-item-p control item))

(defun select-tree-item (control item)
  "Select ITEM, or nothing when it is NIL."
  (let ((tree (control-tree control)))
    (unless (or (eq item (tree-selected tree))
                (and item (not (reveal-item control item))))
      (setf (tree-selected tree) item)
      (note-tree-change control :select (if item (tree-item-id item) 0))
      (when item (call-item-handler control "SelChanged" item)))))

(defun put-label (control item text)
  (setf (tree-item-text item) text
        (tree-relabelled (control-tree control)) t)
  (note-tree-change control :label (tree-item-id item) text))

(defun tree-changed (control name value)
  "The user has changed NAME, which is no property, of CONTROL."
  (let ((tree (control-tree control)))
    (flet ((item (id) (item-by-id control id)))
      (cond ((string= name "SelectedItem")
             (setf (tree-selected tree) (item value)))
            ((string= name "ItemOpen")
             (destructuring-bind (id open) value
               (let ((item (item id)))
                 (when item
                   (setf (tree-item-open item)
                         (and open (tree-item-children item) t))
                   (when open (setf (tree-item-opened item) t))))))
            ((string= name "EditedLabel")
             (destructuring-bind (id text) value
               (let ((item (item id)))
                 (cond ((null item))
                       ;; its handler comes first
                       ((cdr (assoc "EndLabelEdit" (control-events control)
                                    :test #'string-equal))
                        (setf (tree-edited tree) text))
                       (t (setf (tree-item-text item) text))))))))))

(defun tree-event (control name arguments)
  "Call the handler of the event NAME of CONTROL. For the renderer an item is a
number; its handler gets the text and the key too."
  (let* ((tree (control-tree control))
         (item (and arguments (item-by-id control (first (last arguments))))))
    (flet ((event-p (&rest names) (member name names :test #'string-equal)))
      (cond
        ((event-p "SelChanged" "ItemExpanding" "ItemExpanded")
         (when item (call-item-handler control name item)))
        ((event-p "BeginLabelEdit")
         (when item (call-handler control name (list (item-name item)))))
        ((event-p "EndLabelEdit")
         (let ((text (shiftf (tree-edited tree) nil)))
           (when item
             (setf (tree-relabelled tree) nil)
             (prog1 (call-handler control name
                                  (list (first arguments) (item-name item)))
               ;; what the handler gives replaces what the user has typed
               (when (and text (not (tree-relabelled tree)))
                 (setf (tree-item-text item) text))))))
        (t (call-handler control name arguments))))))

;;; Adding

(defun add-tree-item (control parent before text key image selected-image open-image)
  "Put an item under PARENT, before the item BEFORE or at the end. Return it, or
NIL when another one has its KEY."
  (let ((tree (control-tree control)))
    (unless (and (string/= key "") (item-by-key control key))
      (let ((item (make-tree-item
                   :id (incf *tree-item-count*) :parent parent :text text
                   :key key :image image :selected-image selected-image
                   :open-image open-image)))
        (setf (gethash (tree-item-id item) (tree-items tree)) item)
        (unless (string= key "") (setf (gethash key (tree-keys tree)) item))
        (setf (tree-item-children parent)
              (if before
                  (loop for child in (tree-item-children parent)
                        when (eq child before) collect item
                        collect child)
                  (nconc (tree-item-children parent) (list item))))
        (note-tree-change control :add (tree-item-id item)
                          (tree-item-id parent)
                          (if before (tree-item-id before) 0)
                          text image selected-image open-image)
        item))))

(defun take-item-parts ()
  "A text, then a key and the numbers of three images, all optional: as it is
usually, when it is selected, when it is open."
  (let* ((text (take-string))
         (key (if (string-next-p) (take-string) ""))
         (image (take-optional-integer -1))
         (selected-image (take-optional-integer image)))
    (list text key image selected-image (take-optional-integer -1))))

(defun call-with-entries (function)
  "Call FUNCTION, which takes arguments, on these, or on each of the lists in the
one that comes first. Give up when it returns false. Return the number of the calls."
  (need-argument)
  (cond ((consp (first *arguments*))
         (let ((entries (pop *arguments*)))
           (no-more-arguments)
           (unless (every #'listp entries)
             (argument-error "a list of lists is expected"))
           (loop for entry in entries
                 count t
                 while (let ((*arguments* entry))
                         (prog1 (funcall function) (no-more-arguments))))))
        (t (funcall function) (no-more-arguments) 1)))

(define-list-function (control :tree) "AddParent"
  (let* ((item nil)
         (count (call-with-entries
                 (lambda ()
                   (setf item (apply #'add-tree-item control (tree-root control)
                                     nil (take-item-parts)))))))
    (cond ((null item) nil)
          ((< 1 count) (autolisp-true-symbol))
          (t (tree-item-id item)))))

(define-list-function (control :tree) "AddChild"
  (let ((item nil) (several nil) (failed nil))
    (call-with-entries
     (lambda ()
       (let ((parent (take-tree-item control))
             (parts (take-item-parts)))
         (setf several (and item t))
         (if parent
             (setf item (apply #'add-tree-item control parent nil parts))
             (setf failed t)))
       t))
    (cond (failed nil)
          (several (autolisp-true-symbol))
          ;; 0, and not nil, when the key was taken
          (t (if item (tree-item-id item) 0)))))

(define-list-function (control :tree) "AddSibling"
  (let* ((item (take-tree-item control))
         (before (take-optional-flag nil))
         (parts (take-item-parts)))
    (no-more-arguments)
    (when item
      (let ((new (apply #'add-tree-item control (tree-item-parent item)
                        (if before item (next-sibling item))
                        parts)))
        (and new (tree-item-id new))))))

;;; Removing

(defun forget-item (control item)
  (let ((tree (control-tree control)))
    (remhash (tree-item-id item) (tree-items tree))
    (when (eq item (gethash (tree-item-key item) (tree-keys tree)))
      (remhash (tree-item-key item) (tree-keys tree)))))

(defun delete-tree-item (control item)
  "Remove ITEM and what is under it."
  (let* ((tree (control-tree control))
         (heir (and (tree-selected tree) (inside-p (tree-selected tree) item)
                    (or (next-sibling item) (parent-item item)
                        (previous-sibling item))))
         (selected (and (tree-selected tree)
                        (inside-p (tree-selected tree) item)))
         (parent (tree-item-parent item)))
    (dolist (one (append (items-under item) (list item)))
      (when (live-item-p control one)
        (call-item-handler control "DeleteItem" one)
        (forget-item control one)))
    (setf (tree-item-children parent)
          (remove item (tree-item-children parent)))
    (unless (tree-item-children parent)
      (setf (tree-item-open parent) nil))
    (note-tree-change control :remove (tree-item-id item))
    (when selected
      (setf (tree-selected tree) nil)
      (note-tree-change control :select 0)
      (when (and heir (live-item-p control heir))
        (select-tree-item control heir)))))

(define-list-function (control :tree) "DeleteItem"
  (let ((item (take-tree-item control)))
    (no-more-arguments)
    (when item
      (delete-tree-item control item)
      (autolisp-true-symbol))))

(define-list-function (control :tree) "Clear"
  (no-more-arguments)
  (let ((old (items-under (tree-root control))))
    (setf (control-tree control) (make-tree))
    (note-tree-change control :clear)
    ;; the keys are gone already
    (dolist (item old)
      (call-handler control "DeleteItem"
                    (list (tree-item-text item) (tree-item-id item))))
    (autolisp-true-symbol)))

;;; Going from one item to another

(define-list-function (control :tree) "GetCount"
  (no-more-arguments)
  (hash-table-count (tree-items (control-tree control))))

(define-list-function (control :tree) "GetRootItem"
  (no-more-arguments)
  ;; the first one, not what they are all in
  (tree-item-value (first (tree-item-children (tree-root control)))))

(define-list-function (control :tree) "GetSelectedItem"
  (no-more-arguments)
  (tree-item-value (tree-selected (control-tree control))))

(macrolet ((define-going (&rest functions)
             `(progn
                ,@(loop for (name function) in functions
                        collect
                        `(define-list-function (control :tree) ,name
                           (let ((item (take-tree-item control)))
                             (no-more-arguments)
                             (and item (tree-item-value (,function item)))))))))
  (define-going ("GetParentItem" parent-item)
    ("GetFirstChildItem" first-child)
    ("GetNextSiblingItem" next-sibling)
    ("GetPrevSiblingItem" previous-sibling)
    ("GetNextVisibleItem" next-visible)
    ("GetPrevVisibleItem" previous-visible)))

(defun first-child (item) (first (tree-item-children item)))

(define-list-function (control :tree) "ItemHasChildren"
  (let ((item (take-tree-item control)))
    (no-more-arguments)
    (true-value (and item (tree-item-children item)))))

(define-list-function (control :tree) "IsItemExpanded"
  (let ((item (take-tree-item control)))
    (no-more-arguments)
    ;; so true of the last item, which has nothing in it nor under it
    (true-value (and item (eq (first-child item) (next-visible item))))))

(define-list-function (control :tree) "GetItemKey"
  (need-argument)
  (when (string-next-p) (argument-error "a handle is expected"))
  (let ((item (take-tree-item control)))
    (no-more-arguments)
    (when (and item (string/= "" (tree-item-key item)))
      (make-autolisp-string (tree-item-key item)))))

(define-list-function (control :tree) "GetItemHandle"
  (let ((item (item-by-key control (take-string))))
    (no-more-arguments)
    (and item (tree-item-id item))))

;;; What an item has

(define-list-function (control :tree) "GetItemLabel"
  (let ((item (take-tree-item control)))
    (no-more-arguments)
    (and item (make-autolisp-string (tree-item-text item)))))

(define-list-function (control :tree) "SetItemLabel"
  (let ((item (take-tree-item control))
        (text (take-string)))
    (no-more-arguments)
    (when item
      (put-label control item text)
      (autolisp-true-symbol))))

(define-list-function (control :tree) "GetItemData"
  (let ((item (take-tree-item control)))
    (no-more-arguments)
    (and item (to-autolisp (tree-item-data item)))))

(define-list-function (control :tree) "SetItemData"
  (let ((item (take-tree-item control))
        (data (take-data)))
    (no-more-arguments)
    (when item
      (setf (tree-item-data item) data)
      (autolisp-true-symbol))))

(defun images-of (item)
  (list (tree-item-image item) (tree-item-selected-image item)
        (tree-item-open-image item)))

(defun put-images (control item image selected-image open-image)
  (setf (tree-item-image item) image
        (tree-item-selected-image item) selected-image
        (tree-item-open-image item) open-image)
  (note-tree-change control :images (tree-item-id item) image selected-image
                    open-image)
  (autolisp-true-symbol))

(define-list-function (control :tree) "GetItemImages"
  (let ((item (take-tree-item control)))
    (no-more-arguments)
    (and item (images-of item))))

(define-list-function (control :tree) "SetItemImages"
  (let* ((item (take-tree-item control))
         (image (take-integer))
         (selected-image (take-optional-integer image))
         ;; not -1, as for an item that is added
         (open-image (take-optional-integer image)))
    (no-more-arguments)
    (when item (put-images control item image selected-image open-image))))

;;; These three are not in the documentation.

(define-list-function (control :tree) "GetExpandedImage"
  (let ((item (take-tree-item control)))
    (no-more-arguments)
    (and item (tree-item-open-image item))))

(define-list-function (control :tree) "SetExpandedImage"
  (let ((item (take-tree-item control))
        (image (take-integer)))
    (no-more-arguments)
    (when item
      (put-images control item (tree-item-image item)
                  (tree-item-selected-image item) image))))

(define-list-function (control :tree) "GetItem"
  (need-argument)
  (let* ((name (first *arguments*))
         (item (take-tree-item control)))
    (no-more-arguments)
    (and item (list (make-autolisp-string (tree-item-text item))
                    (tree-item-image item) (tree-item-selected-image item)
                    name))))

;;; What is selected, open or seen

(define-list-function (control :tree) "SelectItem"
  (let ((item (if (and (string-next-p)
                       (string= "" (autolisp-string-value (first *arguments*))))
                  (progn (take-string) nil)
                  (take-tree-item control))))
    (no-more-arguments)
    ;; one that is not there: nothing is selected any more
    (select-tree-item control item)
    (autolisp-true-symbol)))

(define-list-function (control :tree) "ExpandItem"
  (let ((item (take-tree-item control))
        (action (take-integer)))
    (unless (<= -1 action 1) (argument-error "-1, 0 or 1 is expected"))
    (no-more-arguments)
    (when (and item (tree-item-children item))
      (if (or (= action 1) (and (= action 0) (not (tree-item-open item))))
          (open-item control item nil)
          (close-item control item))
      (autolisp-true-symbol))))

(define-list-function (control :tree) "EnsureVisible"
  (let ((item (take-tree-item control)))
    (no-more-arguments)
    (when (and item (reveal-item control item))
      (note-tree-change control :show (tree-item-id item))
      (autolisp-true-symbol))))

(define-list-function (control :tree) "SelectSetFirstVisible"
  (let ((item (take-tree-item control)))
    (no-more-arguments)
    ;; which selects nothing, whatever its name says
    (when (and item (reveal-item control item))
      (note-tree-change control :top (tree-item-id item))
      (autolisp-true-symbol))))

(define-list-function (control :tree) "SortChildren"
  (let ((item (take-tree-item control)))
    (no-more-arguments)
    (when (and item (tree-item-children item))
      (setf (tree-item-children item)
            (stable-sort (tree-item-children item) #'string-lessp
                         :key #'tree-item-text))
      (note-tree-change control :order (tree-item-id item)
                        (mapcar #'tree-item-id (tree-item-children item)))
      (autolisp-true-symbol))))

;;; What only the renderer knows

(define-list-function (control :tree) "GetFirstVisibleItem"
  (no-more-arguments)
  (let ((id (ask-renderer control "Tree-GetFirstVisibleItem" '())))
    (and id (tree-item-value (item-by-id control id)))))

(define-asking-function :tree "GetVisibleCount" '())
(define-asking-function :tree "CancelLabelEdit" '())

(define-list-function (control :tree) "StartLabelEdit"
  (let ((item (take-tree-item control)))
    (no-more-arguments)
    (when (and item (control-value control "EditLabels"))
      (select-tree-item control item)
      (when (live-item-p control item)
        (ask-renderer control "Tree-StartLabelEdit" (list (tree-item-id item)))))))
