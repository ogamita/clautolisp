(in-package #:clautolisp.autolisp-opendcl)

;;;; image-combos.lisp -- combo boxes whose items have images. Most of their
;;;; functions are those of the other combo boxes: see list-controls.lisp.
;;;;
;;;; Their items are not their List: OpenDCL makes them from it when the form is
;;;; opened, and what AddString adds is not in it. A program that fills one each
;;;; time its form is shown does not find the items of the last time. But the
;;;; functions that remove items or give them data make the List again from the
;;;; items.

(defun put-entries (control entries &optional listp)
  "Give CONTROL these items, and its List too if LISTP."
  (setf (control-entries control) entries)
  (when listp
    (loop for (name reader) in '(("List" entry-text) ("ItemData" entry-data))
          for property = (assoc name (control-properties control)
                                :test #'string-equal)
          when property
            do (setf (cdr property) (mapcar reader entries))
               (pushnew (car property) (control-changed control)
                        :test #'string=)))
  (changed-later control "List")
  (changed-later control "ItemImages")
  ;; the renderer forgets it when it gets the items
  (changed-later control "Selection"))

(defun entry-images (control)
  "What the renderer needs to know of the images of the items of CONTROL."
  (loop for entry in (control-entries control)
        collect (list (entry-image entry) (entry-selected entry)
                      (entry-indent entry))))

(defun fill-from-list (control)
  "Make the items of CONTROL from its properties."
  (put-entries control
               (loop with images = (control-value control "ListImages")
                     with data = (control-value control "ItemData")
                     for text in (control-value control "List")
                     for image = (or (pop images) -1)
                     collect (make-entry text image image 0 (or (pop data) 0)))))

(defun take-entry ()
  "The arguments for an item: a text, an image and, if they are given, the image
when it is selected and the distance from the edge."
  (let* ((text (take-string))
         (image (take-integer))
         (selected (take-optional-integer image)))
    (make-entry text image selected (take-optional-integer 0))))

(define-list-function (control :image-combo-box) "AddString"
  (let* ((entry (take-entry))
         (entries (control-entries control))
         (count (length entries))
         (index (take-optional-integer -1))
         (index (if (= index -1) count index)))
    (no-more-arguments)
    (when (<= 0 index count)
      (put-entries control (append (subseq entries 0 index) (list entry)
                                   (nthcdr index entries)))
      (put-selection control (mapcar (lambda (i) (if (<= index i) (1+ i) i))
                                     (control-selection control)))
      index)))

(define-list-function (control :image-combo-box) "GetItem"
  (let* ((index (take-integer))
         (entry (and (<= 0 index) (nth index (control-entries control)))))
    (no-more-arguments)
    (when entry
      (list (make-autolisp-string (entry-text entry)) (entry-image entry)
            (entry-selected entry) (entry-indent entry)))))

(define-list-function (control :image-combo-box) "SetItem"
  (let* ((index (take-integer))
         (entry (take-entry)))
    (no-more-arguments)
    (when (item control index)
      (let ((entries (copy-list (control-entries control))))
        (setf (entry-data entry) (entry-data (nth index entries))
              (nth index entries) entry)
        (put-entries control entries))
      (autolisp-true-symbol))))
