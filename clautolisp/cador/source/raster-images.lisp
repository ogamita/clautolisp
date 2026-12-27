;;;; raster-images.lisp -- the raster images of ActiveX: AddRaster, the properties and ClipBoundary. The commands are in
;;;; command-image.lisp. Measured in AutoCAD 2022, BricsCAD V25.2 and V27: probes/sunset/probe-activex-raster.lsp.

(in-package #:clautolisp.cador)

(defun %image-definition (host image)
  (safe-find-entity (cador-active-drawing host) (princ-to-string (%entity-group-value image 340))))

(defun %image-with-sides (data width height)
  "The DATA of an IMAGE with the sides WIDTH and HEIGHT, in units of the drawing; NIL leaves one as it is."
  (flet ((side (data code pixels length)
           (let ((way (%3d (%group data code))))
             (if length (%put-group data code (%v* (/ length (* (%num pixels) (%vlen way))) way)) data))))
    (destructuring-bind (columns rows &rest z) (%group data 13)
      (declare (ignore z))
      (side (side data 11 columns width) 12 rows height))))

(defun %image-side (data code)
  "How long the side of an IMAGE along the group CODE, 11 or 12, is."
  (* (%vlen (%3d (%group data code))) (%num (nth (- code 11) (%group data 13)))))

(defun %image-scale-unit (host entity)
  "How wide the image is where its ScaleFactor is 1."
  (if (%bricscad-p)
      ;; SPEC-UNCERTAIN: measured in a drawing in millimeters only
      1d-3
      (let* ((definition (%image-definition host entity)) (pixel (%entity-group-value definition 11)))
        (/ (* (%num (first pixel)) (%num (first (%entity-group-value definition 10))))
           (if (eql 0 (%entity-group-value definition 281)) 1.0d0 (%image-unit host))))))

(defun %add-raster (host owner file point scale rotation)
  "AddRaster(ImageFileName, InsertionPoint, ScaleFactor, RotationAngle): the scale is the width of the image. AutoCAD
gives each one a definition of its own, OAImg and a number; BricsCAD takes the one with the name of the file, or makes it."
  (let* ((path (or (%com-string file) (%invalid-argument "AddRaster" "file name")))
         (point (%point-argument point "AddRaster")) (width (abs (%number-argument scale "AddRaster")))
         (rotation (%number-argument rotation "AddRaster"))
         (names (mapcar #'car (%image-definitions host))))
    (clautolisp.autolisp-runtime:report-vendor-divergence
     "edit-option" "vlax-invoke-method" "the definition that AddRaster gives an image"
     "a new one for each image, OAImg and a number" "one with the name of the file")
    (multiple-value-bind (handle why)
        (%define-image host path :in-full t
                                 :name (if (%bricscad-p)
                                           (let ((base (pathname-name (%file-base (substitute #\/ #\\ path)))))
                                             (unless (member base names :test #'string-equal) base))
                                           (loop for number from 1 for name = (format nil "OAImg~D" number)
                                                 unless (member name names :test #'string-equal) return name)))
      (unless handle (%automation-error "Automation Error. File access error: ~A, ~A" path why))
      (let* ((image (%add-image host handle point 1.0d0 0.0d0))
             (data (%image-with-sides (entity-handle-data image) 1.0d0 nil))
             ;; the pixels are square
             (length (/ (if (zerop width) 1.0d0 width) (%num (first (%group data 13)))))
             (c (* length (cos rotation))) (s (* length (sin rotation))))
        (setf (entity-handle-data image)
              (%put-groups data 10 (%3d point) 11 (list c s 0.0d0) 12 (list (- 0.0d0 s) c 0.0d0)
                                280 (if (%bricscad-p) 1 0)))
        (setf (entity-handle-block image) owner)
        (handle->ename host (entity-handle-id image))))))

(define-entity-property "Name" (:image)
  :get (let ((handle (princ-to-string (%group data 340))))
         (%al-string (or (car (rassoc handle (%image-definitions host) :test #'equalp)) "")))
  :put (let* ((new (%string-value value name)) (handle (princ-to-string (%group data 340)))
              (old (car (rassoc handle (%image-definitions host) :test #'equalp))))
         (when (string= new "") (%refuse-value name value))
         (unless (string= new old)
           (when (and (not (string-equal new old)) (assoc new (%image-definitions host) :test #'string-equal))
             (%refuse-value name value))
           (clautolisp.drawing:dictionary-rename-entry (cador-active-drawing host) (%image-dictionary host) old new))
         nil))

(define-entity-property "ImageFile" (:image)
  :get (%al-string (or (%entity-group-value (%image-definition host entity) 1) ""))
  :put (let* ((path (%string-value value name)) (file (%image-file host path)) (head (and file (%image-head file)))
              (definition (%image-definition host entity)))
         (cond
           (head
            (%entity-set-group definition 1 path)
            (%entity-set-group definition 280 1)
            (%entity-set-group definition 10 (list (%num (first head)) (%num (second head)) 0.0d0))
            ;; the images stay as large as they are
            (dolist (image (%images-of host (entity-handle-id definition)) nil)
              (let* ((data (entity-handle-data image)) (width (%image-side data 11)) (height (%image-side data 12)))
                (setf (entity-handle-data image)
                      (%image-with-sides (%put-group data 13 (list (%num (first head)) (%num (second head)) 0.0d0))
                                         width height)))))
           ((%bricscad-p) (%entity-set-group definition 1 path) nil)
           (t (%automation-error "Automation Error. File access error: ~A" path)))))

(define-entity-property "Origin" (:image)
  :get (%wrap-com-point (%3d (%group data 10)))
  :put (%put-group data 10 (%point-value value name)))

;;; pixels, which cannot be put
(define-entity-property "Width" (:image) :get (%num (first (%group data 13))))
(define-entity-property "Height" (:image) :get (%num (second (%group data 13))))

(define-entity-property "ImageWidth" (:image)
  :get (%image-side data 11) :put (%image-with-sides data (%real-value value name :above 0) nil))
(define-entity-property "ImageHeight" (:image)
  :get (%image-side data 12) :put (%image-with-sides data nil (%real-value value name :above 0)))

(define-entity-property "ScaleFactor" (:image)
  :get (/ (%image-side data 11) (%image-scale-unit host entity))
  ;; BricsCAD spoils the image with 0 or less; it is refused here
  :put (let* ((width (* (%real-value value name :above 0) (%image-scale-unit host entity)))
              (ratio (/ (%num (second (%group data 13))) (%num (first (%group data 13))))))
         (%image-with-sides data width (* ratio width))))

(define-entity-property "Rotation" (:image)
  :get (let ((way (%3d (%group data 11)))) (%turn (atan (second way) (first way))))
  :put (let* ((angle (%real-value value name)) (c (cos angle)) (s (sin angle))
              (u (%vlen (%3d (%group data 11)))) (v (%vlen (%3d (%group data 12)))))
         (%put-groups data 11 (list (* u c) (* u s) 0.0d0) 12 (list (- 0.0d0 (* v s)) (* v c) 0.0d0))))

(macrolet ((flags (&rest names-and-bits)
             `(progn ,@(loop for (name bit) on names-and-bits by #'cddr
                             collect `(define-entity-property ,name (:image)
                                        :get (%flag-value data 70 ,bit)
                                        :put (%put-flag data 70 ,bit value)))))
           (levels (&rest names-and-codes)
             `(progn ,@(loop for (name code) on names-and-codes by #'cddr
                             collect `(define-entity-property ,name (:image)
                                        :get (or (%group data ,code) 0)
                                        :put (%put-group data ,code (%integer-value value name 0 100)))))))
  (flags "ImageVisibility" 1 "ShowRotation" 2 "ClippingEnabled" 4 "Transparency" 8)
  (levels "Brightness" 281 "Contrast" 282 "Fade" 283))

(defun %raster-clip-boundary (host entity points)
  "ClipBoundary(PointsArray): the points X and Y of a closed polygon in the plane of the drawing."
  (declare (ignore host))
  (let* ((numbers (%unwrap-com-point points "ClipBoundary"))
         (points (loop for (x y) on numbers by #'cddr collect (list x (or y 0.0d0) 0.0d0))))
    (unless (and (evenp (length numbers)) (nthcdr 2 points)) (%invalid-argument "ClipBoundary" "points"))
    (when (< 1d-9 (%vlen (%v- (first points) (car (last points)))))
      ;; BricsCAD closes it
      (clautolisp.autolisp-runtime:report-vendor-divergence
       "edit-option" "vlax-invoke-method" "ClipBoundary of points that are not closed" "an error" "they are closed")
      (unless (%bricscad-p) (%invalid-argument "ClipBoundary" "points"))
      (setf points (append points (list (first points)))))
    (%set-image-boundary entity 2 (%image-points entity points))
    (%entity-set-group entity 280 1)
    (%note-entity-modified entity)
    nil))
