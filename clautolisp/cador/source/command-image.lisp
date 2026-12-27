;;;; command-image.lisp -- raster images: -IMAGE and -IMAGEADJUST of AutoCAD, -IMAGEATTACH of BricsCAD, IMAGECLIP
;;;; and TRANSPARENCY.
;;;; Measured on 2026-12-24 in AutoCAD 2022, BricsCAD V25 and V27: probes/sunset/probe-image-and-clip.lsp and -2.
;;;;
;;;; An IMAGE has in 340 its IMAGEDEF, which the dictionary ACAD_IMAGE_DICT has under the name of the file. Of the
;;;; file only the head is read, for its size in pixels and its resolution.

(in-package #:clautolisp.cador)

;;; --- The head of an image file -----------------------------------------------------------------------

(defun %file-number (stream at count &optional big)
  "The number in the COUNT octets at AT of STREAM, the highest first when BIG; an END-OF-FILE behind its end."
  (file-position stream at)
  (let ((octets (loop repeat count collect (read-byte stream))))
    (reduce (lambda (number octet) (+ (* 256 number) octet)) (if big octets (reverse octets)))))

(defun %signed (number bits) (if (logbitp (1- bits) number) (- number (ash 1 bits)) number))

(defun %jpeg-head (stream)
  (let ((at 2) (x nil) (y nil) (units 0))
    (loop
      (unless (= #xFF (%file-number stream at 1)) (return nil))
      (let ((marker (%file-number stream (1+ at) 1)))
        (cond
          ((= marker #xFF) (incf at))                              ; filling
          ((or (= marker 1) (<= #xD0 marker #xD8)) (incf at 2))    ; without a length
          ((or (= marker #xD9) (= marker #xDA)) (return nil))
          ((and (<= #xC0 marker #xCF) (not (member marker '(#xC4 #xC8 #xCC))))
           (return (append (list (%file-number stream (+ at 7) 2 t) (%file-number stream (+ at 5) 2 t))
                           (let ((unit (case units (1 25.4d0) (2 10.0d0))))
                             (when (and unit (plusp x) (plusp y))
                               (list (/ unit x) (/ unit y) (if (= units 1) 5 2)))))))
          (t (when (and (= marker #xE0) (= #x4A464946 (%file-number stream (+ at 4) 4 t)))
               (setf units (%file-number stream (+ at 11) 1)
                     x (%file-number stream (+ at 12) 2 t)
                     y (%file-number stream (+ at 14) 2 t)))
             (incf at (+ 2 (%file-number stream (+ at 2) 2 t)))))))))

(defun %png-head (stream)
  (let ((size (list (%file-number stream 16 4 t) (%file-number stream 20 4 t))) (at 8))
    (loop
      (let ((length (%file-number stream at 4 t)) (type (%file-number stream (+ at 4) 4 t)))
        (cond ((member type '(#x49444154 #x49454E44)) (return size)) ; IDAT, IEND
              ((= type #x70485973)                                   ; pHYs
               (let ((x (%file-number stream (+ at 8) 4 t)) (y (%file-number stream (+ at 12) 4 t)))
                 (return (if (and (= 1 (%file-number stream (+ at 16) 1)) (plusp x) (plusp y))
                             (append size (list (/ 1000.0d0 x) (/ 1000.0d0 y) 3))
                             size)))))
        (incf at (+ 12 length))))))

(defun %bmp-head (stream)
  (if (= 12 (%file-number stream 14 4))
      (list (%file-number stream 18 2) (%file-number stream 20 2))
      (let ((x (%signed (%file-number stream 38 4) 32)) (y (%signed (%file-number stream 42 4) 32)))
        (append (list (%file-number stream 18 4) (abs (%signed (%file-number stream 22 4) 32)))
                (when (and (plusp x) (plusp y)) (list (/ 1000.0d0 x) (/ 1000.0d0 y) 3))))))

(defun %tiff-head (stream)
  (let* ((big (= #x4D (%file-number stream 0 1))) (directory (%file-number stream 4 4 big))
         (values (loop for i below (%file-number stream directory 2 big)
                       for at = (+ directory 2 (* 12 i))
                       for tag = (%file-number stream at 2 big) for type = (%file-number stream (+ at 2) 2 big)
                       when (member tag '(256 257 282 283 296))
                         collect (cons tag (case type
                                             (3 (%file-number stream (+ at 8) 2 big))
                                             (4 (%file-number stream (+ at 8) 4 big))
                                             (5 (let* ((where (%file-number stream (+ at 8) 4 big))
                                                       (under (%file-number stream (+ where 4) 4 big)))
                                                  (if (zerop under) 0 (/ (%file-number stream where 4 big) under))))
                                             (t 0))))))
    (flet ((value (tag default) (or (cdr (assoc tag values)) default)))
      (let ((x (value 282 0)) (y (value 283 0)) (unit (case (value 296 2) (2 25.4d0) (3 10.0d0))))
        (append (list (value 256 0) (value 257 0))
                (when (and unit (plusp x) (plusp y))
                  (list (/ unit x) (/ unit y) (if (= 25.4d0 unit) 5 2))))))))

(defun %image-head (path)
  "(WIDTH HEIGHT [MM-PER-PIXEL-X MM-PER-PIXEL-Y UNITS]) of the image in the file PATH, a JPEG, PNG, BMP, GIF or TIFF;
NIL for another file. UNITS is as the group 281 of an IMAGEDEF has it: 2 centimeters, 3 meters, 5 inches."
  (let ((head (ignore-errors
               (with-open-file (stream path :element-type '(unsigned-byte 8))
                 (let ((mark (%file-number stream 0 4 t)))
                   (cond ((= #xFFD8FF (ash mark -8)) (%jpeg-head stream))
                         ((= mark #x89504E47) (%png-head stream))
                         ((= #x424D (ash mark -16)) (%bmp-head stream))
                         ((= mark #x47494638) (list (%file-number stream 6 2) (%file-number stream 8 2)))
                         ((member mark '(#x49492A00 #x4D4D002A)) (%tiff-head stream))))))))
    (and head (plusp (first head)) (plusp (second head)) head)))

;;; --- Definitions -------------------------------------------------------------------------------------

(defun %image-file (host path)
  "The file that the PATH of an image means: as it is, or from the directory of the drawing; NIL without one."
  (let* ((path (substitute #\/ #\\ path)) (drawing (clautolisp.drawing:drawing-path (cador-active-drawing host)))
         (directory (and drawing (uiop:pathname-directory-pathname drawing))))
    (and (string/= (%file-base path) "")
         (or (and directory
                  (loop for name in (list path (%file-base path))
                        thereis (ignore-errors
                                 (uiop:file-exists-p (merge-pathnames (uiop:parse-native-namestring name) directory)))))
             (%find-support-file (list path (%file-base path)))))))

(defun %image-dictionary (host &optional make)
  "The handle of the dictionary of the images, or NIL; with MAKE it is made."
  (let ((there (%named-object-handle host "ACAD_IMAGE_DICT")))
    (cond ((and there (%live-handle-p host there)) there)
          (make (%add-dictionary-object host (entity-handle-id (%ensure-root-dictionary host)) "ACAD_IMAGE_DICT"
                                        (%dictionary-dxf))
                (%named-object-handle host "ACAD_IMAGE_DICT")))))

(defun %image-definitions (host &optional names)
  "The (NAME . HANDLE) of the images; with NAMES, a list of names and patterns, of these."
  (let ((dictionary (%image-dictionary host)))
    (remove-if-not (lambda (entry)
                     (or (null names)
                         (some (lambda (pattern) (or (string-equal (car entry) pattern)
                                                     (simple-wildcard-match-p (car entry) pattern)))
                               (%split-string-on #\, names))))
                   (and dictionary (%dictionary-entries host dictionary)))))

(defun %ensure-raster-variables (host kind)
  "Make the settings of the images, or with KIND :WIPEOUT those of the wipeouts, when the drawing has none."
  (let ((name (if (eq kind :wipeout) "ACAD_WIPEOUT_VARS" "ACAD_IMAGE_VARS")))
    (unless (let ((there (%named-object-handle host name))) (and there (%live-handle-p host there)))
      (%add-dictionary-object
       host (entity-handle-id (%ensure-root-dictionary host)) name
       (if (eq kind :wipeout)
           (list (cons 0 "WIPEOUTVARIABLES") (cons 330 "0") (cons 100 "AcDbWipeoutVariables") (cons 70 1))
           (list (cons 0 "RASTERVARIABLES") (cons 330 "0") (cons 100 "AcDbRasterVariables")
                 (cons 90 0) (cons 70 1) (cons 71 1)
                 (cons 72 (if (eql 0 (%sysvar-value host "MEASUREMENT" 1)) 5 1))))))))

(defun %image-unit (host)
  "The millimeters of the unit that the images of the drawing are measured in; the RASTERVARIABLES are made when
there are none."
  (%ensure-raster-variables host :image)
  (let ((variables (safe-find-entity (cador-active-drawing host) (%named-object-handle host "ACAD_IMAGE_VARS"))))
    (or (nth (or (%entity-group-value variables 72) 0)
             '(1.0d0 1.0d0 10.0d0 1000.0d0 1.0d6 25.4d0 304.8d0 914.4d0 1609344.0d0))
        1.0d0)))

(defun %define-image (host path &key in-full name)
  "The handle of the definition of the image in the file PATH, the one there is or a new one. NIL and why, when the
file cannot be read. IN-FULL keeps the PATH as it is; with NAME a new definition is made, of this name."
  (let* ((file (%image-file host path)) (head (and file (%image-head file)))
         (new name) (name (or name (and file (pathname-name file))))
         (given (and file (if (or (find #\/ path) (find #\\ path)) path (uiop:native-namestring file))))
         (kept (and file (if (eq given path) (%path-as-kept host path) given)))
         (shown (if in-full given kept)))
    (cond
      ((null file) (values nil "there is no such file"))
      ((null head) (values nil "it is no image that can be read"))
      (t
       (let* ((entries (%image-definitions host)))
         (or (and (null new)
                  (cdr (find-if (lambda (entry)
                                  (let ((definition (safe-find-entity (cador-active-drawing host) (cdr entry))))
                                    (member (%entity-group-value definition 1) (list given kept) :test #'equal)))
                                entries)))
             (let ((dictionary (%image-dictionary host t)) (free name))
               ;; another file with that name
               (when (assoc name entries :test #'string-equal)
                 (%report-edit-option "an image file with the name of another one" "it is asked for a file again"
                                      "it is attached, as NAME_1")
                 (if (%command-bricscad-p)
                     (setf free (loop for n from 1
                                      for free = (format nil "~A_~D" name n)
                                      unless (assoc free entries :test #'string-equal) return free))
                     (return-from %define-image (values nil "there is another image with that name"))))
               (destructuring-bind (width height &optional x y (units 0)) head
                 (cond ((null x)
                        (%report-edit-option "an image file without a resolution" "the image is one unit wide"
                                             "it has 72 pixels per inch")
                        (if (%command-bricscad-p)
                            (setf x (/ 25.4d0 72) y x units 5)
                            (setf x (/ 1.0d0 width) y x)))
                       ;; AutoCAD has no meters there
                       ((and (= units 3) (not (%command-bricscad-p))) (setf units 2)))
                 (%add-dictionary-object
                  host dictionary free
                  (list (cons 0 "IMAGEDEF") (cons 330 dictionary) (cons 100 "AcDbRasterImageDef") (cons 90 0)
                        (cons 1 shown) (list 10 (%num width) (%num height) 0.0d0)
                        (list 11 (%num x) (%num y) 0.0d0) (cons 280 1) (cons 281 units)))
                 (cdr (assoc free (%image-definitions host) :test #'string-equal))))))))))

(defun %full-image-boundary (size)
  (list (list -0.5d0 -0.5d0 0.0d0)
        (list (- (%num (first size)) 0.5d0) (- (%num (second size)) 0.5d0) 0.0d0)))

(defun %note-copied-image (host image)
  "Give the new IMAGE its IMAGEDEF_REACTOR, one of the reactors of its definition."
  (let* ((drawing (cador-active-drawing host)) (handle (%entity-group-value image 340))
         (definition (and handle (safe-find-entity drawing (princ-to-string handle)))))
    (when definition
      (let ((reactor (entity-handle-id
                      (clautolisp.drawing:add-entity
                       drawing (list (cons 0 "IMAGEDEF_REACTOR") (cons 330 (entity-handle-id image))
                                     (cons 100 "AcDbRasterImageDefReactor") (cons 90 2))
                       :object-p t))))
        ;; not the 360 of an extension dictionary, before it
        (let ((place (find-if (lambda (pair) (and (consp pair) (eql 360 (car pair))))
                              (member '(100 . "AcDbRasterImage") (entity-handle-data image) :test #'equal))))
          (when place (setf (cdr place) reactor)))
        (%put-reactors definition (append (%reactors-of definition) (list reactor)))))))

(defun %add-image (host handle point scale rotation)
  "Make an IMAGE of the definition HANDLE; ROTATION is in degrees from the X axis of the UCS."
  (let* ((drawing (cador-active-drawing host)) (definition (safe-find-entity drawing handle))
         (size (%entity-group-value definition 10)) (pixel (%entity-group-value definition 11))
         (unit (if (eql 0 (%entity-group-value definition 281)) 1.0d0 (%image-unit host)))
         (angle (* rotation (/ pi 180))) (c (cos angle)) (s (sin angle))
         (u (/ (* scale (first pixel)) unit)) (v (/ (* scale (second pixel)) unit))
         (last (cons 290 0)))
    (%command-entity
     host
     (append (list (cons 0 "IMAGE") (cons 100 "AcDbEntity") (cons 8 (%current-layer-name host))
                   (cons 100 "AcDbRasterImage") (cons 90 0) (cons 10 (%3d point))
                   (cons 11 (%command-direction (list (* u c) (* u s) 0.0d0)))
                   (cons 12 (%command-direction (list (- 0.0d0 (* v s)) (* v c) 0.0d0)))
                   (cons 13 (%3d size)) (cons 340 handle) (cons 70 7) (cons 280 0) (cons 281 50) (cons 282 50)
                   (cons 283 0))
             (unless (%bricscad-p) (list last))
             (list (cons 360 "0") (cons 71 1) (cons 91 2))
             (loop for corner in (%full-image-boundary size) collect (cons 14 corner))
             (when (%bricscad-p) (list last))))
    (let ((image (%newest-entity host)))
      (when image (%note-copied-image host image))
      image)))

(defun %attach-image (host tokens again)
  "The file, the point, the scale and the rotation. A file that cannot be read is asked for AGAIN on AutoCAD."
  (loop
    (let ((path (and tokens (not (%note-input-end (first tokens))) (%text-token (first tokens)) (pop tokens))))
      (when (or (null path) (string= path "")) (return tokens))
      (multiple-value-bind (handle why)
          (let ((there (assoc path (%image-definitions host) :test #'string-equal)))
            (if there (cdr there) (%define-image host path)))
        (cond (handle
               (with-answers (tokens)
                 (let* ((point (or (answer #'%command-token-point) (list 0.0d0 0.0d0 0.0d0)))
                        (scale (or (answer (lambda (token)
                                             (let ((number (%command-token-number token)))
                                               (and number (/= 0 number) number))))
                                   1.0d0))
                        (rotation (or (answer #'%command-token-number) 0.0d0)))
                   (%add-image host handle point scale rotation)))
               (return tokens))
              (t (%note-refused-input "~A, for an image: ~A" path why)
                 (unless again (return tokens))))))))

(defun %cmd-imageattach (host tokens)
  "-IMAGEATTACH, of BricsCAD: a file, a point, a scale and a rotation."
  (%attach-image host tokens nil))

(defun %images-of (host definition)
  "The images that have the DEFINITION, a handle."
  (loop for entity being the hash-values of (cador-entities host)
        when (and (not (entity-handle-deleted-p entity)) (eq :image (entity-handle-kind entity))
                  (equalp definition (princ-to-string (%entity-group-value entity 340))))
          collect entity))

(defun %detach-image (host name handle)
  "Erase the images of the definition HANDLE, and it."
  (let ((drawing (cador-active-drawing host)))
    (dolist (image (%images-of host handle))
      (let ((reactor (cdr (find 360 (member '(100 . "AcDbRasterImage") (entity-handle-data image) :test #'equal)
                                :key (lambda (pair) (and (consp pair) (car pair)))))))
        (%erase-entity-and-run host image)
        (when (and reactor (%live-handle-p host (princ-to-string reactor)))
          (setf (entity-handle-deleted-p (safe-find-entity drawing (princ-to-string reactor))) t))))
    (clautolisp.drawing:dictionary-remove-entry drawing (%image-dictionary host) name)
    (setf (entity-handle-deleted-p (safe-find-entity drawing handle)) t)))

(defun %cmd-image (host tokens)
  "-IMAGE, of AutoCAD: ?, Detach, Path, Reload, Unload with names, and Attach, which RETURN means."
  (let ((option (pop tokens)) (drawing (cador-active-drawing host)))
    (labels ((is (&rest names) (apply #'%command-option-p option names))
             (text () (and tokens (not (%note-input-end (first tokens))) (%text-token (first tokens)) (pop tokens)))
             (definitions ()
               (let ((names (text))) (and names (string/= names "") (%image-definitions host names))))
             (put (entry code value)
               (let ((definition (safe-find-entity drawing (cdr entry))))
                 (%entity-set-group definition code value)
                 (%note-entity-modified definition))))
      (cond
        ((or (null option) (%note-input-end option)) nil)
        ((or (equal option "") (is "a" "attach")) (%attach-image host tokens t))
        ((is "?") (text) tokens)
        ((is "d" "detach") (loop for (name . handle) in (definitions) do (%detach-image host name handle)) tokens)
        ((is "u" "unload") (dolist (entry (definitions) tokens) (put entry 280 0)))
        ((is "r" "reload")
         (dolist (entry (definitions) tokens)
           (let ((path (%entity-group-value (safe-find-entity drawing (cdr entry)) 1)))
             (if (%image-file host path)
                 (put entry 280 1)
                 (%note-refused-input "~A, for an image: there is no such file" path)))))
        ((is "p" "path")
         (dolist (entry (definitions) tokens)
           (let ((path (text)))
             (when (and path (string/= path ""))
               (cond ((%image-file host path) (put entry 1 path) (put entry 280 1))
                     (t (%note-refused-input "~A, for an image: there is no such file" path)))))))
        (t tokens)))))

;;; --- -IMAGEADJUST and TRANSPARENCY -------------------------------------------------------------------

(defun %of-kind (kind entities) (remove kind entities :test-not #'eq :key #'entity-handle-kind))

(defun %cmd-imageadjust (host tokens)
  "-IMAGEADJUST, of AutoCAD: images; Contrast, Fade or Brightness, which RETURN means, and a number up to 100."
  (multiple-value-bind (entities tokens) (%command-selection host tokens)
    (with-answers (tokens)
      (let* ((option (and tokens (not (%note-input-end (first tokens))) (pop tokens)))
             (code (cond ((null option) nil)
                         ((%command-option-p option "c" "contrast") 282)
                         ((%command-option-p option "f" "fade") 283)
                         ((or (equal option "") (%command-option-p option "b" "brightness")) 281)))
             (value (and code (answer (lambda (token)
                                        (let ((number (%command-token-number token)))
                                          (and number (<= 0 number 100) (round number))))))))
        (when value
          (dolist (image (%of-kind :image entities))
            (%entity-set-group image code value)
            (%note-entity-modified image)))))
    tokens))

(defun %cmd-transparency (host tokens)
  "TRANSPARENCY: images, then ON or OFF, for the background of those that have one."
  (multiple-value-bind (entities tokens) (%command-selection host tokens)
    (when (and tokens (not (%note-input-end (first tokens))))
      (let* ((option (pop tokens))
             (new (cond ((%command-option-p option "on") 8) ((%command-option-p option "off") 0))))
        (when new
          (dolist (image (%of-kind :image entities))
            (%entity-set-group image 70 (logior new (logandc2 (or (%entity-group-value image 70) 0) 8)))
            (%note-entity-modified image)))))
    tokens))

;;; --- Boundaries --------------------------------------------------------------------------------------

(defun %take-clip-boundary (host tokens)
  "(values POINTS KIND INVERTED TOKENS): the boundary that Rectangular, which RETURN means, Polygonal or Select
polyline gives, in the world, or NIL; KIND is :RECTANGLE or :POLYGON. Invert before it turns INVERTED."
  (let ((inverted nil))
    (loop
      (let ((option (and tokens (not (%note-input-end (first tokens))) (pop tokens))))
        (flet ((is (&rest names) (apply #'%command-option-p option names)))
          (cond
            ((null option) (return (values nil nil inverted tokens)))
            ((is "i" "invert")
             (%report-edit-option "Invert for a boundary" "what is outside of it shows" "it is not taken")
             (unless (%command-bricscad-p) (setf inverted (not inverted))))
            ((is "p" "polygonal")
             ;; RETURN before the third point is not taken; it ends the command on BricsCAD
             (let ((points '()))
               (loop
                 (multiple-value-bind (more rest) (%take-points tokens)
                   (setf points (append points more))
                   (when (or (nthcdr 2 points) (null rest) (eq rest tokens) (%command-bricscad-p))
                     (return-from %take-clip-boundary
                       (values (and (nthcdr 2 points) points) :polygon inverted rest)))
                   (setf tokens rest)))))
            ((is "s" "select")
             (multiple-value-bind (entity rest) (%take-picked-entity host tokens)
               (let ((points (and entity (member (entity-handle-kind entity) '(:lwpolyline :polyline))
                                  (let ((motion (%plane-to-world entity)))
                                    (mapcar (lambda (vertex) (%move-point motion (%3d (first vertex))))
                                            (%pedit-vertices host entity))))))
                 (unless (or (eq rest :none) (nthcdr 2 points))
                   (%note-refused-input "an object that is no polyline of three points, for a boundary"))
                 (return (values (and (nthcdr 2 points) points) :polygon inverted
                                 (if (eq rest :none) tokens rest))))))
            ((or (equal option "") (is "r" "rectangular"))
             (with-answers (tokens)
               (let* ((from (answer #'%command-token-point)) (to (and from (answer #'%command-token-point))))
                 (return (values (and to (list from to)) :rectangle inverted tokens)))))))))))

(defun %plane-to-world (entity)
  "The motion from the plane of the polyline ENTITY to the world."
  (let* ((data (entity-handle-data entity)) (axes (%plane-axes (%3d (%group data 210 '(0 0 1))))))
    (make-motion :linear (apply #'mapcar #'list axes)
                 :target (%v* (%num (%group data 38 0.0d0)) (third axes)))))

(defun %old-boundary-goes-p (tokens)
  "(values GOES TOKENS): the answer to whether the old boundary is deleted; RETURN is Yes."
  (let ((answer (and tokens (not (%note-input-end (first tokens))) (pop tokens))))
    (values (and answer (or (equal answer "") (%command-option-p answer "y" "yes")) t) tokens)))

;;; --- IMAGECLIP ---------------------------------------------------------------------------------------

(defun %image-points (image points)
  "POINTS of the world in the pixels of IMAGE, inside of it."
  (let ((at (%3d (%entity-group-value image 10))) (u (%3d (%entity-group-value image 11)))
        (v (%3d (%entity-group-value image 12))) (size (%entity-group-value image 13)))
    (flet ((inside (value length) (max -0.5d0 (min (- (%num length) 0.5d0) value))))
      (loop for point in points
            for way = (%v- (%3d point) at)
            collect (list (inside (- (/ (%dot-product way u) (%dot-product u u)) 0.5d0) (first size))
                          ;; the rows go down
                          (inside (- (second size) (/ (%dot-product way v) (%dot-product v v)) 0.5d0) (second size))
                          0.0d0)))))

(defun %set-image-boundary (image kind points)
  "Give IMAGE the boundary POINTS in its pixels, of the KIND 1, a rectangle, or 2, a polygon."
  (setf (entity-handle-data image)
        (loop for pair in (entity-handle-data image)
              for code = (and (consp pair) (car pair))
              if (eql code 91) append (cons (cons 91 (length points))
                                            (loop for point in points collect (cons 14 point)))
                else if (eql code 71) collect (cons 71 kind)
                       else unless (eql code 14) collect pair)))

(defun %cut-image-p (image)
  "Whether IMAGE has a boundary that is not its edge."
  (and (eql 1 (%entity-group-value image 280))
       (not (and (eql 1 (%entity-group-value image 71))
                 (every (lambda (point edge) (every (lambda (a b) (< (abs (- a b)) 1d-9)) point edge))
                        (loop for (code . value) in (remove-if-not #'consp (entity-handle-data image))
                              when (eql code 14) collect (%3d value))
                        (%full-image-boundary (%entity-group-value image 13)))))))

(defun %cmd-imageclip (host tokens)
  "IMAGECLIP: an image; ON, OFF, Delete, and New, which RETURN means, with a boundary."
  (multiple-value-bind (image rest) (%take-picked-entity host tokens)
    (unless (eq rest :none) (setf tokens rest))
    (cond
      ((not (and image (eq :image (entity-handle-kind image))))
       (when image (%note-refused-input "an object that is no image, for IMAGECLIP")))
      ((and tokens (not (%note-input-end (first tokens))))
       (let ((option (pop tokens)) (flags (or (%entity-group-value image 70) 0)))
         (flet ((is (&rest names) (apply #'%command-option-p option names)))
           (cond
             ((is "on") (%entity-set-group image 70 (logior flags 4)) (%note-entity-modified image))
             ((is "off") (%entity-set-group image 70 (logandc2 flags 4)) (%note-entity-modified image))
             ((is "d" "delete")
              (%report-edit-option "IMAGECLIP Delete" "the image is not clipped, and shows a boundary (280 0, 70 7)"
                                   "the edge is its boundary, which is off (280 1, 70 3)")
              (%set-image-boundary image 1 (%full-image-boundary (%entity-group-value image 13)))
              (cond ((%command-bricscad-p) (%entity-set-group image 70 (logandc2 flags 4)))
                    (t (%entity-set-group image 280 0) (%entity-set-group image 70 (logior flags 4))))
              (%note-entity-modified image))
             ((or (equal option "") (is "n" "new"))
              (let ((goes t) (cut (%cut-image-p image)))
                (when cut (multiple-value-setq (goes tokens) (%old-boundary-goes-p tokens)))
                (when goes
                  (multiple-value-bind (points kind inverted rest) (%take-clip-boundary host tokens)
                    (setf tokens rest)
                    ;; there the old one is gone already
                    (when (and cut (null points) (%command-bricscad-p))
                      (%set-image-boundary image 1 (%full-image-boundary (%entity-group-value image 13)))
                      (%note-entity-modified image))
                    (when points
                      (let ((points (%image-points image points)))
                        (if (eq kind :polygon)
                            (when (< 1d-9 (%vlen (%v- (first points) (car (last points)))))
                              (setf points (append points (list (copy-list (first points))))))
                            (let ((sorted (list (apply #'mapcar #'min points) (apply #'mapcar #'max points))))
                              (unless (equal sorted points)
                                (%report-edit-option "the corners of a rectangle for IMAGECLIP"
                                                     "the image has the lowest one first" "as they are given"))
                              (unless (%command-bricscad-p) (setf points sorted))))
                        (%set-image-boundary image (if (eq kind :polygon) 2 1) points)
                        (%entity-set-group image 280 1)
                        (%entity-set-group image 290 (if inverted 1 0))
                        (%entity-set-group image 70 (logior flags 4))
                        (%note-entity-modified image))))))))))))
    tokens))

(define-cador-command "-IMAGE" '%cmd-image)
(define-cador-command "-IMAGEATTACH" '%cmd-imageattach)
(define-cador-command "-IMAGEADJUST" '%cmd-imageadjust)
(define-cador-command "TRANSPARENCY" '%cmd-transparency)
(define-cador-command "IMAGECLIP" '%cmd-imageclip)
