;;;; plot-pictures-tests.lisp -- the pictures of images in the PDF files of -PLOT.

(in-package #:clautolisp.autolisp-opendcl.tests)

(in-suite autolisp-opendcl-suite)

(defparameter *tiff-files*
  '((:lzw
     "49492a001a00000080028281e6419064ff8400215020f43202000a00000103000100000003000000" 
     "01010300010000000200000002010300030000009800000003010300010000000500000006010300" 
     "01000000020000001101040001000000080000001501030001000000030000001601030001000000" 
     "020000001701040001000000110000001c010300010000000100000000000000080008000800")
    (:pack-bits
     "49492a001a000000050a141ec86432fefffe00050a141e0a141e0a00000103000100000003000000" 
     "01010300010000000200000002010300030000009800000003010300010000000580000006010300" 
     "01000000020000001101040001000000080000001501030001000000030000001601030001000000" 
     "020000001701040001000000120000001c010300010000000100000000000000080008000800")
    (:deflate
     "49492a0022000000789ce312913b9162f4ffff7f0606062e11392002003a0f0510000a0000010300" 
     "01000000030000000101030001000000020000000201030003000000a00000000301030001000000" 
     "08000000060103000100000002000000110104000100000008000000150103000100000003000000" 
     "1601030001000000020000001701040001000000190000001c010300010000000100000000000000" 
     "080008000800")
    (:two-colours
     "49492a00080000000800000104000100000003000000010104000100000002000000030103000100" 
     "00000100000006010300010000000100000011010400010000006e00000016010400010000000200" 
     "00001701040001000000020000001c0103000100000001000000000000002000"))
  "Files of three by two pixels, written with Pillow.")

(defun octets-of-hexadecimal (text)
  (coerce (loop for i from 0 below (length text) by 2
                collect (parse-integer text :start i :end (+ i 2) :radix 16))
          '(simple-array (unsigned-byte 8) (*))))

(defun tiff-file (kind)
  (octets-of-hexadecimal (format nil "~{~A~}" (cdr (assoc kind *tiff-files*)))))

(defun picture-colours (octets)
  "((WIDTH HEIGHT TWO-COLOURS-P) (RED GREEN BLUE)...)"
  (multiple-value-bind (width height pixels two) (funcall clautolisp.cador:*picture-reader* octets)
    (cons (list width height (and two t))
          (loop for i from 0 below (length pixels) by 4
                collect (list (aref pixels (+ i 2)) (aref pixels (+ i 1)) (aref pixels i))))))

(test tiff-files-are-read
  (dolist (kind '(:lzw :pack-bits :deflate))
    (is (equal '((3 2 nil) (10 20 30) (200 100 50) (255 255 255) (0 0 0) (10 20 30) (10 20 30))
               (picture-colours (tiff-file kind)))
        "~S" kind))
  (is (equal '((3 2 t) (0 0 0) (0 0 0) (255 255 255) (0 0 0) (0 0 0) (0 0 0))
             (picture-colours (tiff-file :two-colours)))))

(test a-damaged-tiff-file-gives-no-picture-and-no-error
  (dolist (kind '(:lzw :pack-bits :deflate :two-colours))
    (let ((file (tiff-file kind)))
      (loop for length from 0 below (- (length file) 40) by 3
            do (is (null (funcall clautolisp.cador:*picture-reader* (subseq file 0 length)))
                   "~S ~D" kind length)))))

(test the-colours-of-a-picture-are-adjusted-as-by-autocad
  ;; AutoCAD 2022: probes/sunset/plot-pictures-3.scr, from JPEG pictures
  (loop for (settings . expected) in '(((50 50 0) 0 64 128 192 255) ((20 50 0) 0 4 29 106 255)
                                       ((80 50 0) 7 141 189 224 251) ((50 0 0) 128 128 128 128 128)
                                       ((50 25 0) 0 104 128 154 255) ((50 75 0) 0 38 128 216 255)
                                       ((50 50 30) 79 122 166 210 254) ((20 30 40) 101 106 134 177 254)
                                       ((70 65 20) 51 132 204 233 255))
        for curve = (apply #'clautolisp.cador::%picture-curve settings)
        do (is (every (lambda (value i) (<= (abs (- value (aref curve i))) 7)) expected '(0 64 128 192 255))
               "~S gives ~S" settings (map 'list (lambda (i) (aref curve i)) '(0 64 128 192 255)))))

(defun plotted-with-pictures (settings &rest kinds)
  "The octets of the PDF file of a plot of images of KINDS, as characters. SETTINGS are done to each image."
  (uiop:with-temporary-file (:pathname plot :type "pdf")
    (let ((files (loop for kind in kinds
                       collect (uiop:with-temporary-file (:pathname file :type "tif" :keep t)
                                 (with-open-file (out file :direction :output :if-exists :supersede
                                                           :element-type '(unsigned-byte 8))
                                   (write-sequence (tiff-file kind) out))
                                 file)))
          (*drawing-p* t))
      (flet ((name (path) (substitute #\/ #\\ (uiop:native-namestring path))))
        (unwind-protect
             (with-opendcl (:none)
               (evaluate
                (format nil "(progn (setvar \"CMDECHO\" 0) (setvar \"OSMODE\" 0)
  (defun ch (e l / d g) (setq d (entget e))
    (foreach g l (setq d (if (assoc (car g) d) (subst g (assoc (car g) d) d) (append d (list g))))) (entmod d))
  (setq x 0.0)
  (foreach f '(~{~S~^ ~})
    (command \"_.-IMAGE\" \"_A\" f (list x 0.0 0.0) 1.0 0.0)
    (ch (entlast) (append (list (list 11 2.0 0.0 0.0) (list 12 0.0 2.0 0.0)) ~A))
    (setq x (+ x 10.0)))
  (command \"_.-PLOT\" \"_Y\" \"Model\" \"DWG To PDF.pc3\" \"ISO full bleed A4 (210.00 x 297.00 MM)\" \"_M\" \"_P\" \"_N\"
           \"_W\" \"0,0\" \"40,30\" \"1:1\" \"0,0\" \"_Y\" \".\" \"_N\" \"_A\" ~S \"_N\" \"_Y\"))"
                        (mapcar #'name files) settings (name plot))))
          (mapc #'delete-file files)))
      (with-open-file (in plot :element-type '(unsigned-byte 8))
        (let ((octets (make-array (file-length in) :element-type '(unsigned-byte 8))))
          (read-sequence octets in)
          (map 'string #'code-char octets))))))

(defun offsets-right-p (file)
  "Whether the table of the PDF FILE says where its objects are."
  (let* ((table (search (format nil "~%xref~%") file))
         (count (parse-integer file :start (+ table 8) :junk-allowed t))
         (at (1+ (position #\Newline file :start (+ table 8)))))
    (loop for n from 1 below count
          for offset = (parse-integer file :start (+ at (* 20 n)) :end (+ at (* 20 n) 10))
          always (eql offset (search (format nil "~D 0 obj" n) file :start2 offset :end2 (+ offset 10))))))

(test the-pictures-of-images-are-in-the-pdf-files
  ;; as AutoCAD 2022: probes/sunset/plot-pictures-1.scr to -3.scr; the driver there has other resolutions
  (let ((file (plotted-with-pictures "nil" :lzw :pack-bits :two-colours)))
    (is (offsets-right-p file))
    (is (search "/XObject << /Im0 7 0 R /Im1 8 0 R /Im2 9 0 R >>" file))
    (is (search "/Subtype /Image /Width 3 /Height 2 /ColorSpace /DeviceRGB /BitsPerComponent 8 /Filter /FlateDecode" file))
    ;; six by four millimeters
    (is (search "17.008 0 0 11.339 0 0 cm" file))
    (is (search (format nil "/Im2 Do~%Q~%") file))
    (is (not (search "/SMask" file))))
  ;; transparent, the light pixels let see what is behind
  (let ((file (plotted-with-pictures "'((70 . 15))" :two-colours)))
    (is (offsets-right-p file))
    (is (search "/SMask 8 0 R" file))
    (is (search "/ColorSpace /DeviceGray" file)))
  ;; the picture is not shown: only the frame, as for a file that is not there
  (is (not (search "/XObject" (plotted-with-pictures "'((70 . 6))" :lzw))))
  ;; clipped, and what is inside of the boundary is hidden
  (is (search "W* n" (plotted-with-pictures
                      "'((280 . 1) (14 0.5 0.5 0.0) (290 . 1))" :lzw))))
