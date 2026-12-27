(in-package #:clautolisp.autolisp-opendcl)

;;;; plot-pictures.lisp -- cador, which plots drawings to PDF files, uses the decoders of image
;;;; files that are here.

(defun two-colors-p (octets kind)
  "Whether the BMP or PNG file that holds OCTETS has one bit a pixel, without colours of its own."
  (case kind
    (:png (let ((header (second (assoc "IHDR" (png-chunks octets) :test #'string=))))
            (and header (= 1 (aref octets (+ header 8))) (= 0 (aref octets (+ header 9))))))
    (:bmp (and (<= 40 (octets-field octets 14 4)) (= 1 (octets-field octets 28 2))))))

(defun picture-for-plot (octets)
  "The width, the height, the pixels and whether there are only two colours, of the image file that
holds OCTETS; NIL for a file that cannot be read."
  (handler-case
      (let* ((kind (image-file-kind octets)) (two-colors nil)
             (pixels (case kind
                       ((nil) (when (or (magic-p octets #x49 #x49 42 0) (magic-p octets #x4D #x4D 0 42))
                                (multiple-value-bind (pixels bits) (tiff-pixels octets)
                                  (setf two-colors bits)
                                  pixels)))
                       (:bmp (multiple-value-bind (pixels alphap)
                                 (dib-pixels octets 14 :start (octets-field octets 10 4))
                               (unless alphap
                                 (loop with all = (pixels-octets pixels)
                                       for i from 3 below (length all) by 4
                                       do (setf (aref all i) 255)))
                               pixels))
                       (:gif (gif-pixels octets))
                       (:jpeg (jpeg-pixels octets))
                       (:png (png-pixels octets)))))
        (and pixels
             (values (pixels-width pixels) (pixels-height pixels) (pixels-octets pixels)
                     (or two-colors (two-colors-p octets kind)))))
    (error () nil)))

(setf clautolisp.cador:*picture-reader* 'picture-for-plot
      clautolisp.cador:*octets-packer* 'zlib-compress
      clautolisp.cador:*octets-unpacker* 'zlib-uncompress)
