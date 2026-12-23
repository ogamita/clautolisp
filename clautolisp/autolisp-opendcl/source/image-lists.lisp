(in-package #:clautolisp.autolisp-opendcl)

;;;; image-lists.lisp -- the images of a grid, a list view, a tree or a tab strip,
;;;; that a program can change.
;;;;
;;;; The ImageList property is a handle. Two controls can be given the same list.

(defstruct (images (:constructor make-images (value)))
  value                                 ; (:image-list ...), NIL when empty
  (parts '())                           ; the PIXELS of each, once a program changes it
  (stale nil)                           ; whether VALUE is that of other PARTS
  (handle nil))

(defun image-list-of (control)
  "The IMAGES of CONTROL, which has the tree of them until something needs more."
  (let ((images (control-images control)))
    (cond ((images-p images) images)
          (t (setf images (make-images images)
                   (images-handle images) (new-handle images))
             (setf (control-images control) images)))))

(defun controls-with-images (images)
  (loop for project in *projects*
        append (loop for form in (project-forms project)
                     append (remove images (form-controls form)
                                    :key #'control-images :test-not #'eq))))

(defun forget-images (controls)
  "CONTROLS are no more: forget the handles of the lists that no other one has."
  (dolist (control controls)
    (let ((images (control-images control)))
      (when (and (images-p images) (null (controls-with-images images)))
        (remhash (autolisp-ename-value (images-handle images)) *handles*)))))

;;; One bitmap holds all the images of a list, in rows of four

(defun part-of-sheet (sheet alphap masks place width height)
  "The image number PLACE of those in the pixels SHEET, that MASKS hides in part."
  (let* ((columns (max 1 (floor (pixels-width sheet) width)))
         (left (* width (mod place columns)))
         (top (* height (floor place columns)))
         (part (make-pixels width height))
         (blankp t))
    (when (or (> (+ left width) (pixels-width sheet))
              (> (+ top height) (pixels-height sheet)))
      (image-error "an image list that is damaged."))
    (flet ((octet (pixels x y i)
             (aref (pixels-octets pixels)
                   (+ i (* 4 (+ left x (* (+ top y) (pixels-width pixels))))))))
      (when alphap
        (dotimes (y height)
          (dotimes (x width)
            (when (plusp (octet sheet x y 3)) (setf blankp nil)))))
      (dotimes (y height part)
        (dotimes (x width)
          (put-pixel part x y (octet sheet x y 0) (octet sheet x y 1) (octet sheet x y 2)
                     (cond ((not blankp) (octet sheet x y 3))
                           ;; white is not seen
                           ((and masks (> (octet masks x y 0) 127)) 0)
                           (t 255))))))))

(defun image-list-parts (value)
  "The PIXELS of each image of VALUE, (:image-list ...)."
  (when value
    (destructuring-bind (&key count width height image mask) (rest value)
      (flet ((sheet (file) (dib-pixels file 14 :start (octets-field file 10 4))))
        (multiple-value-bind (sheet alphap) (sheet image)
          (let ((masks (and mask (values (sheet mask)))))
            (when (and masks (or (/= (pixels-width masks) (pixels-width sheet))
                                 (/= (pixels-height masks) (pixels-height sheet))))
              (image-error "an image list that is damaged."))
            (loop for place below count
                  collect (part-of-sheet sheet alphap masks place width height))))))))

(defun parts-image-list (parts)
  "The (:image-list ...) of PARTS, all of the same size, or NIL."
  (when parts
    (let* ((parts (coerce parts 'vector)) (count (length parts))
           (width (pixels-width (aref parts 0))) (height (pixels-height (aref parts 0)))
           (rows (ceiling count 4)))
      (labels ((map-row (function y)
                 ;; what FUNCTION gives of each image, in the row Y of the bitmap
                 (multiple-value-bind (row line) (floor y height)
                   (dotimes (i 4)
                     (let ((place (+ i (* 4 row))))
                       (funcall function (and (< place count) (aref parts place)) line))))))
        (list :image-list
              :count count :width width :height height
              :image (bmp-file (* 4 width) (* rows height) 32
                               (lambda (buffer y)
                                 (map-row (lambda (part line)
                                            (put-octets
                                             buffer
                                             (if part
                                                 (subseq (pixels-octets part)
                                                         (* 4 width line)
                                                         (* 4 width (1+ line)))
                                                 (make-list (* 4 width)
                                                            :initial-element 0))))
                                          y)))
              :mask (bmp-file (* 4 width) (* rows height) 1
                              (lambda (buffer y)
                                (let ((bits (make-array (* 4 width) :fill-pointer 0)))
                                  (map-row (lambda (part line)
                                             (dotimes (x width)
                                               (vector-push
                                                (and part
                                                     (zerop (aref (pixels-octets part)
                                                                  (+ 3 (* 4 (+ x (* line width)))))))
                                                bits)))
                                           y)
                                  (bits-row buffer (* 4 width) (lambda (x) (aref bits x)))))
                              #(0 0 0 0 255 255 255 0)))))))

(defun images-present-value (images)
  "The (:image-list ...) of IMAGES, or NIL when there is none in it."
  (when (images-stale images)
    (setf (images-value images) (parts-image-list (images-parts images))
          (images-stale images) nil))
  (images-value images))

(defun image-list-to-wire (control)
  (let ((value (images-present-value (image-list-of control))))
    (and value (project-to-wire value))))

;;; A file as an image

(defun hide-light-grey (pixels)
  (let ((octets (pixels-octets pixels)))
    (loop for position from 0 below (length octets) by 4
          do (setf (aref octets (+ position 3))
                   (if (loop for i below 3 always (= #xC0 (aref octets (+ position i))))
                       0
                       255)))
    pixels))

(defun pixels-of-file (octets)
  "The pixels of the file that holds OCTETS, as an image list has them."
  (let* ((picture (rest (picture-of-file 0 octets)))
         (data (getf picture :data)))
    (cond ((getf picture :image-list) (icon-pixels octets))
          (t (case (image-file-kind data)
               (:bmp (hide-light-grey
                      (values (dib-pixels data 14 :start (octets-field data 10 4)))))
               (:gif (gif-pixels data))
               (:jpeg (hide-light-grey (jpeg-pixels data)))
               (t (image-error "a picture that clautolisp cannot put in an image list.")))))))

(defun scaled-pixels (pixels width height)
  "PIXELS when they have that size, else others with that size."
  (let ((old-width (pixels-width pixels)) (old-height (pixels-height pixels)))
    (if (and (= width old-width) (= height old-height))
        pixels
        (let ((new (make-pixels width height)))
          (dotimes (y height new)
            (dotimes (x width)
              (let ((from (* 4 (+ (floor (* x old-width) width)
                                  (* old-width (floor (* y old-height) height))))))
                (replace (pixels-octets new) (pixels-octets pixels)
                         :start1 (* 4 (+ x (* y width)))
                         :start2 from :end2 (+ from 4)))))))))

;;; The functions

(defun take-images ()
  "An image list, or NIL."
  (need-argument)
  (let* ((argument (first *arguments*))
         (value (and (typep argument 'autolisp-ename) (autolisp-ename-value argument)))
         (images (and (stringp value) (gethash value *handles*))))
    (unless (or (null argument) (images-p images))
      (argument-error "an image list is expected"))
    (pop *arguments*)
    images))

(defun images-size (images)
  "The width and the height, or NIL when nothing has given one."
  (let ((value (rest (images-value images))) (part (first (images-parts images))))
    (cond ((images-stale images)
           (and part (list (pixels-width part) (pixels-height part))))
          (value (list (getf value :width) (getf value :height))))))

(defun images-count (images)
  (if (images-stale images)
      (length (images-parts images))
      (getf (rest (images-value images)) :count 0)))

(defun note-images (control)
  "CONTROL has other images: tell the renderer and the file of the project."
  (pushnew "ImageList" (control-changed control) :test #'string=)
  (changed-later control "ImageList"))

(defun set-image-list (control images)
  "What dcl-Control-SetImageList does."
  (setf (control-images control) images)
  (note-images control))

(defun change-images (images function)
  "IMAGES get the list that FUNCTION makes of theirs."
  (unless (or (images-parts images) (images-stale images))
    (setf (images-parts images) (image-list-parts (images-value images))))
  (setf (images-parts images) (funcall function (images-parts images))
        (images-stale images) t)
  (mapc #'note-images (controls-with-images images)))

(define-opendcl-function "ImageList-GetCount"
  (let ((images (take-images)))
    (no-more-arguments)
    (if images (images-count images) 0)))

(define-opendcl-function "ImageList-GetSize"
  (let ((images (take-images)))
    (no-more-arguments)
    (or (and images (images-size images)) (list -1 -1))))

(define-opendcl-function "ImageList-SetAt"
  (let* ((images (or (take-images) (argument-error "the image list is nil")))
         (index (take-integer))
         (name (progn (need-argument)
                      (if (first *arguments*) (take-string) (pop *arguments*))))
         (width (if *arguments* (take-integer) -1))
         (height (if (= width -1) (take-optional-integer -1) (take-integer)))
         (count (images-count images))
         (size (images-size images)))
    (no-more-arguments)
    (handler-case
        (cond
          ((and size (not (and (member width (list -1 (first size)))
                               (member height (list -1 (second size))))))
           nil)
          ((null name)
           (when (< -1 index count)
             (change-images images (lambda (parts)
                                     (append (subseq parts 0 index)
                                             (nthcdr (1+ index) parts))))
             index))
          ((not (<= -1 index count)) nil)
          (t
           (let* ((file (or (support-file name)
                            (image-error "there is no such file.")))
                  (pixels (pixels-of-file (file-octets file)))
                  (width (cond (size (first size))
                               ((= width -1) (pixels-width pixels))
                               (t width)))
                  (height (cond (size (second size))
                                ((= height -1) (pixels-height pixels))
                                (t height)))
                  (part (progn (check-size (* 4 width) height)
                               (scaled-pixels pixels width height)))
                  (index (if (= index -1) count index)))
             (change-images images (lambda (parts)
                                     (append (subseq parts 0 index) (list part)
                                             (nthcdr (1+ index) parts))))
             index)))
      ((or image-file-error file-error stream-error) (condition)
        (notice "~A cannot be put in the image list: ~A" name condition)
        nil))))
