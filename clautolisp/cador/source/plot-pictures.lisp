;;;; plot-pictures.lisp -- the pictures of the images in the PDF files of the plots.
;;;;
;;;; The pictures were measured in AutoCAD 2022: probes/sunset/plot-pictures-1.scr and the following. Its driver reduces them to the
;;;; resolution of its settings; here they keep all their pixels. A JPEG file that nothing changes goes in the PDF file as it is.
;;;; The decoders of image files are those of OpenDCL, a system that needs this one: it puts them in the two variables.

(in-package #:clautolisp.cador)

(defvar *picture-reader* nil
  "A function of the octets of an image file. It returns the width, the height, the pixels from the upper left corner, blue, green,
red and alpha, in a vector of octets, and whether the picture has only two colours; or NIL for a file it cannot read.")

(defvar *octets-packer* nil
  "A function of a vector of octets that returns a zlib stream of them.")

(deftype %octets () '(simple-array (unsigned-byte 8) (*)))

(defun %file-octets (path)
  (with-open-file (in path :element-type '(unsigned-byte 8))
    (let ((octets (make-array (file-length in) :element-type '(unsigned-byte 8))))
      (read-sequence octets in)
      octets)))

(defun %jpeg-components (octets)
  "The number of colours of the JPEG file that holds OCTETS, or NIL when it is none; the second value is whether it has the
marker of Adobe, whose files have four colours the other way round."
  (let ((end (length octets)) (at 2) (adobe nil))
    (flet ((octet (i) (if (< i end) (aref octets i) (return-from %jpeg-components nil))))
      (when (and (= #xFF (octet 0)) (= #xD8 (octet 1)))
        (loop
          (unless (= #xFF (octet at)) (return nil))
          (let ((marker (octet (1+ at))))
            (cond ((= marker #xFF) (incf at))
                  ((or (= marker 1) (<= #xD0 marker #xD8)) (incf at 2))
                  ((member marker '(#xD9 #xDA)) (return nil))
                  ((and (<= #xC0 marker #xCF) (not (member marker '(#xC4 #xC8 #xCC)))) (return (values (octet (+ at 9)) adobe)))
                  (t (when (= marker #xEE) (setf adobe t))
                     (incf at (+ 2 (* 256 (octet (+ at 2))) (octet (+ at 3))))))))))))

(defun %picture-curve (brightness contrast fade)
  "What the 256 values of a colour become. The three go from 0 to 100; 50, 50 and 0 change nothing."
  (let ((table (make-array 256 :element-type '(unsigned-byte 8))))
    (flet ((power (base setting)
             ;; the setting 50 is the exponent 1
             (cond ((<= base 0) 0.0d0)
                   ((<= setting 0) (if (< base 1) 0.0d0 1.0d0))
                   ((>= setting 100) 1.0d0)
                   (t (expt base (/ (log 0.5d0) (log (- 1 (/ setting 100.0d0)))))))))
      (dotimes (i 256 table)
        (let* ((value (if (<= brightness 0) 0.0d0 (if (>= brightness 100) 1.0d0 (power (/ i 255.0d0) brightness))))
               (far (- (* 2 value) 1))
               (value (/ (1+ (* (signum far) (if (<= contrast 0) 0.0d0 (power (abs far) contrast)))) 2))
               (value (+ value (* (/ fade 100.0d0) (- 1 value)))))
          (setf (aref table i) (max 0 (min 255 (round (* 255 value))))))))))

(defun %picture-stream (entries octets)
  "(ENTRIES OCTETS) of an object of a PDF file, packed when there is a packer."
  (if *octets-packer*
      (list (format nil "~A /Filter /FlateDecode" entries) (funcall *octets-packer* octets))
      (list entries octets)))

(defun %picture-of-pixels (width height pixels two-colors brightness contrast fade see-through ink)
  "The picture as (ENTRIES OCTETS MASK), MASK being NIL or such a list. The dark pixels of a picture of TWO-COLORS have the colour
INK, (RED GREEN BLUE) from 0 to 1. With SEE-THROUGH its light pixels, or those with an alpha, let see what is behind."
  (declare (type %octets pixels) (type fixnum width height))
  (let* ((count (* width height)) (curve (%picture-curve brightness contrast fade)) (masked nil)
         (colors (make-array (* 3 count) :element-type '(unsigned-byte 8)))
         (mask (make-array (if see-through count 0) :element-type '(unsigned-byte 8)))
         (ink (map '%octets (lambda (part) (max 0 (min 255 (round (* 255 part))))) ink)))
    (declare (type fixnum count) (type %octets curve colors mask ink))
    (dotimes (i count)
      (let ((from (* 4 i)) (to (* 3 i)))
        (declare (type fixnum from to))
        (if two-colors
            (let ((dark (< (aref pixels from) 128)))
              (dotimes (j 3) (setf (aref colors (+ to j)) (if dark (aref ink j) 255)))
              (when see-through
                (setf (aref mask i) (if dark 255 0) masked t)))
            (progn
              (dotimes (j 3) (setf (aref colors (+ to j)) (aref curve (aref pixels (+ from (- 2 j))))))
              (when see-through
                (let ((alpha (aref pixels (+ from 3))))
                  (when (< alpha 255) (setf masked t))
                  (setf (aref mask i) alpha)))))))
    (flet ((entries (space) (format nil "/Width ~D /Height ~D /ColorSpace /~A /BitsPerComponent 8" width height space)))
      (append (%picture-stream (entries "DeviceRGB") colors)
              (list (and masked (%picture-stream (entries "DeviceGray") mask)))))))

(defun %read-picture (file settings ink)
  "The picture in FILE as (ENTRIES OCTETS MASK), or NIL. SETTINGS are the brightness, the contrast, the fade and whether the picture
is transparent."
  (ignore-errors
   (destructuring-bind (brightness contrast fade see-through) settings
     (multiple-value-bind (octets components adobe)
         (let ((octets (%file-octets file))) (multiple-value-call #'values octets (%jpeg-components octets)))
       (if (and (member components '(1 3 4)) (equal (list brightness contrast fade) '(50 50 0)))
           (destructuring-bind (width height &rest rest) (%image-head file)
             (declare (ignore rest))
             (list (format nil "/Width ~D /Height ~D /ColorSpace /~A /BitsPerComponent 8 /Filter /DCTDecode~@[ /Decode [1 0 1 0 1 0 1 0]~]"
                           width height (case components (1 "DeviceGray") (3 "DeviceRGB") (t "DeviceCMYK"))
                           (and (= components 4) adobe))
                   octets nil))
           (when *picture-reader*
             (multiple-value-bind (width height pixels two-colors) (funcall *picture-reader* octets)
               (and width
                    (%picture-of-pixels width height pixels two-colors brightness contrast fade see-through ink)))))))))

(defun %picture-name (sheet file settings ink)
  "The name in the page of the picture in FILE, that is read once for the same looks; NIL when it cannot be read."
  (let* ((pictures (sheet-pictures sheet)) (key (list (namestring file) settings ink)) (place (position key pictures :key #'car :test #'equal)))
    (unless place
      (setf place (vector-push-extend (cons key (%read-picture file settings ink)) pictures)))
    (and (cdr (aref pictures place)) (format nil "/Im~D" place))))

(defun %shown-part-of-image (data size)
  "The corners of the boundary of the image DATA, in pixels from its lower left corner; the second value is whether what is
inside of it is hidden."
  (destructuring-bind (width height &rest rest) size
    (declare (ignore rest))
    (let ((points (and (eql 1 (%group data 280)) (logtest 4 (or (%group data 70) 0))
                       (loop for (code . value) in (remove-if-not #'consp data)
                             when (eql code 14)
                               collect (list (+ (first value) 0.5d0) (- height (second value) 0.5d0))))))
      (when (= 2 (length points))
        (destructuring-bind ((a b) (c d)) points (setf points (list (list a b) (list c b) (list c d) (list a d)))))
      (if (< 2 (length points))
          (values points (eql 1 (%group data 290)))
          (values (list (list 0 0) (list width 0) (list width height) (list 0 height)) nil)))))

(defun %framed-images-p (host)
  "Whether the frames of the images are plotted."
  (let ((all (%sysvar-value host "FRAME" 3)))
    (eql 1 (if (eql 3 all) (%sysvar-value host "IMAGEFRAME" 1) all))))

(defun %plot-image (sheet entity color width)
  "The picture of the image ENTITY, or what its boundary leaves of it, and its frame with lines of WIDTH."
  (let* ((host (sheet-host sheet)) (data (entity-handle-data entity)) (size (%group data 13)) (flags (or (%group data 70) 0))
         (at (%3d (%group data 10))) (u (%3d (%group data 11))) (v (%3d (%group data 12)))
         (definition (%com-string (%group data 340)))
         (path (and definition (%com-string (%entity-group-value (cador-find-entity-by-handle host definition) 1))))
         (file (and path (%image-file host path))))
    (labels ((world (point) (%v+ at (%v+ (%v* (first point) u) (%v* (second point) v))))
             (page (point) (%page-point sheet (world point)))
             (outline (points)
               (loop for point in points for first = t then nil for (x y) = (page point)
                     do (%write-operator sheet (if first "m" "l") x y))
               (%write-operator sheet "h")))
      (when size
        (multiple-value-bind (boundary hidden) (%shown-part-of-image data size)
          (let ((name (and file (logtest 1 flags)
                           (%picture-name sheet file
                                          (list (%group data 281 50) (%group data 282 50) (%group data 283 0) (logtest 8 flags))
                                          (%color-parts sheet color))))
                (all (list (list 0 0) (list (first size) 0) size (list 0 (second size)))))
            (when name
              (with-saved-state (sheet)
                (when hidden (outline all))
                (outline boundary)
                (%write-operator sheet (if hidden "W* n" "W n"))
                (destructuring-bind ((x y) (xu yu) (xv yv)) (mapcar #'page (list (first all) (second all) (fourth all)))
                  (%write-operator sheet "cm" (- xu x) (- yu y) (- xv x) (- yv y) x y))
                (%write-operator sheet (format nil "~A Do" name)))))
          (when (%framed-images-p host)
            (%set-ink sheet color)
            (%set-line sheet width '())
            (%write-path sheet (mapcar #'world (append boundary (list (first boundary)))))))))))
