(in-package #:clautolisp.autolisp-opendcl)

;;;; blocks.lisp -- the view of a block, and the list of the blocks of a drawing.
;;;;
;;;; Both show the current drawing, or one read from a file, which no document
;;;; has. What a view shows is a SCENE (see block-lines.lisp), sent as Scene, and
;;;; View says from where it is seen. The renderer alone knows how the user has
;;;; turned it since then. A list is a list view of one column, whose images,
;;;; BlockScenes, are the scenes of its blocks.

(defstruct (source (:constructor make-source (drawing file &optional preloaded)))
  "A drawing read from FILE. PRELOADED is true when a program names its blocks,
false when it is only shown."
  drawing file preloaded)

(defparameter *largest-preview* 2000
  "The points after which the rest of a block is left out of its image.")
(defparameter *largest-previews* 200000
  "The points of all the images, after which the other blocks have none.")

(defun current-drawing ()
  (let ((host (current-evaluation-host)))
    (and (typep host 'clautolisp.cador:cador)
         (clautolisp.cador:cador-active-drawing host))))

(defun source-in-file (name preloaded)
  "The SOURCE in the file NAME; NIL, after a word to the user, if it cannot be
read."
  (let* ((file (support-file name))
         (drawing (and file
                       (handler-case (clautolisp.drawing:read-drawing file)
                         (error () nil)))))
    (cond (drawing (make-source drawing file preloaded))
          (t (notice "The drawing ~A cannot be loaded." name)
             nil))))

(defun drawing-of (control)
  "The drawing CONTROL was given, or the current one."
  (if (control-source control)
      (source-drawing (control-source control))
      (current-drawing)))

(defun space-name-p (name)
  (let ((end (min 12 (length name))))
    (or (string-equal name "*Model_Space")
        (string-equal "*Paper_Space" name :end2 end))))

(defun block-names (drawing)
  "The names of the blocks of DRAWING, its spaces first."
  (let ((names '()))
    (flet ((add (name) (pushnew name names :test #'string-equal)))
      (clautolisp.drawing:map-table-records
       (lambda (record)
         (add (clautolisp.drawing:symbol-table-record-name record)))
       drawing :block-record)
      (clautolisp.drawing:map-blocks (lambda (name header)
                                       (declare (ignore header))
                                       (add name))
                                     drawing))
    (append '("*Model_Space" "*Paper_Space")
            (sort (remove-if (lambda (name)
                               (member name '("*Model_Space" "*Paper_Space")
                                       :test #'string-equal))
                             names)
                  #'string-lessp))))

(defun block-in (drawing name)
  "The name of the block NAME of DRAWING, or NIL."
  (find name (block-names drawing) :test #'string-equal))

;;; The view

(defun put-scene (control scene)
  (setf (control-scene control) scene)
  (changed-later control "Scene"))

(defun put-view (control direction zoom to-scale-p newp)
  "Have CONTROL seen from DIRECTION. ZOOM is 0 for all of the block, what enlarges
it, or the units in a pixel when TO-SCALE-P. NEWP says that the control was
cleared first."
  (setf (control-view control)
        (append (mapcar (lambda (x) (coerce x 'double-float)) direction)
                (list (coerce zoom 'double-float) to-scale-p newp)))
  (changed-later control "View"))

(defun clear-view (control)
  (setf (control-source control) nil)
  (put-scene control nil))

(defun show-block (control name direction zoom to-scale-p)
  "What DisplayBlock does. Return true if there is such a block."
  (let* ((source (control-source control))
         (drawing (if (and source (source-preloaded source))
                      (source-drawing source)
                      (current-drawing)))
         (found (and drawing (string/= name "") (block-in drawing name))))
    (cond ((string= name "") (clear-view control) nil)
          ((null found)
           ;; the drawing that was loaded is lost, what is shown is not
           (when drawing (setf (control-source control) nil))
           nil)
          (t (put-value control "BlockName" name)
             (put-scene control (scene-of drawing found))
             (put-view control direction zoom to-scale-p nil)
             t))))

(defun show-drawing (control name direction zoom to-scale-p)
  "What DisplayDwg does. Return true if the drawing can be read."
  (clear-view control)
  (let ((source (and (string/= name "") (source-in-file name nil))))
    (when source
      (setf (control-source control) source)
      (put-scene control (scene-of (source-drawing source) "*Model_Space"))
      (put-view control direction zoom to-scale-p t)
      t)))

(defparameter *directions*
  '((0 0 1) (0 0 -1) (1 0 0) (-1 0 0) (0 -1 0) (0 1 0)
    (-1 -1 1) (1 -1 1) (-1 1 1) (1 1 1))
  "From where the views 0 to 9 are seen: above, below, right, left, front, back,
south-west, south-east, north-west, north-east.")

(defun take-real ()
  (need-argument)
  (unless (realp (first *arguments*)) (argument-error "a number is expected"))
  (pop *arguments*))

(defun take-view ()
  "A direction and a zoom: the number of a view, then perhaps a zoom; or X, Y, Z
and a zoom; or X, Y and a zoom, whatever the documentation says of Z."
  (cond ((null *arguments*) (values '(0 0 1) 0))
        ((integerp (first *arguments*))
         (unless (<= 0 (first *arguments*) 9)
           (argument-error "a number from 0 to 9 is expected"))
         (values (nth (pop *arguments*) *directions*)
                 (if *arguments* (take-real) 0)))
        (t (let* ((x (take-real)) (y (take-real)) (third (take-real)))
             (if *arguments*
                 (values (list x y third) (take-real))
                 (values (list x y 0) third))))))

(macrolet
    ((define-showing (name function to-scale-p)
       `(define-list-function (control :block-view) ,name
          (let ((what (take-string)))
            (multiple-value-bind (direction zoom) (take-view)
              (no-more-arguments)
              (true-value (,function control what direction zoom
                                     ,to-scale-p)))))))
  (define-showing "DisplayBlock" show-block nil)
  (define-showing "DisplayBlockToScale" show-block t)
  (define-showing "DisplayDwg" show-drawing nil)
  (define-showing "DisplayDwgToScale" show-drawing t))

(define-list-function (control :block-view) "DisplayPaperSpace"
  (no-more-arguments)
  (true-value (show-block control "*Paper_Space" '(0 0 1) 1 nil)))

(define-list-function (control :block-view) "Clear"
  (no-more-arguments)
  (clear-view control)
  (autolisp-true-symbol))

(define-list-function (control :block-view) "PreLoadDwg"
  (let ((name (take-string)))
    (no-more-arguments)
    (clear-view control)
    (let ((source (and (string/= name "") (source-in-file name t))))
      (setf (control-source control) source)
      (true-value source))))

(define-list-function (control :block-view) "RefreshBlock"
  (no-more-arguments)
  (let* ((drawing (drawing-of control))
         (source (control-source control))
         (name (control-value control "BlockName"))
         (name (cond ((and name (string/= name "")) name)
                     (source "*Model_Space")))
         (found (and drawing name (block-in drawing name))))
    (when found
      (let ((shownp (control-scene control)))
        (put-scene control (scene-of drawing found))
        ;; the view stays as the user has turned it
        (unless shownp (put-view control '(0 0 1) 0 t nil)))))
  (autolisp-true-symbol))

(define-list-function (control :block-view) "GetBlockList"
  (no-more-arguments)
  (let ((drawing (drawing-of control)))
    (and drawing (mapcar #'make-autolisp-string (block-names drawing)))))

(defun drawing-corner (control name)
  "The value of EXTMIN or EXTMAX in what CONTROL shows, or NIL."
  (if (control-source control)
      (clautolisp.drawing:drawing-variable (source-drawing (control-source control))
                                           name)
      (clautolisp.autolisp-host:host-getvar (current-evaluation-host) name)))

(define-list-function (control :block-view) "GetDwgSize"
  (no-more-arguments)
  (when (drawing-of control)
    (let ((low (drawing-corner control "EXTMIN"))
          (high (drawing-corner control "EXTMAX")))
      (when (and (consp low) (consp high))
        (loop for a in low
              for b in high
              repeat 2
              collect (coerce (- b a) 'double-float))))))

(define-asking-function :block-view "Zoom" (list (coerce (take-real) 'double-float)))

(define-list-function (control :block-view) "SetHighlight"
  (set-highlight control))
(define-list-function (control :block-view) "RemoveHighlight"
  (remove-highlight control))

;;; The list

(defun listed-blocks (drawing)
  "The names a list shows: neither the spaces, nor what the CAD has named, nor what
is in other files."
  (remove-if (lambda (name)
               (or (string= name "")
                   (char= #\* (char name 0))
                   (logtest 4 (integer-group
                               (clautolisp.drawing:find-block drawing name)
                               70 0))))
             (block-names drawing)))

(defun block-previews (drawing names)
  "The scenes of the blocks NAMES; NIL for those that come after too many points."
  (let ((blocks (entities-by-block drawing))
        (count 0))
    (loop for name in names
          collect (when (< count *largest-previews*)
                    (multiple-value-bind (scene points)
                        (let ((*largest-scene* *largest-preview*))
                          (scene-of drawing name :blocks blocks :quietp t))
                      (incf count (min points *largest-preview*))
                      scene)))))

(defun list-blocks (control)
  "Give CONTROL the blocks of its drawing. What was selected first still is."
  (let* ((drawing (drawing-of control))
         (names (and drawing (listed-blocks drawing)))
         (selected (cell-text (cell (find-row control
                                              (or (first (control-selection control))
                                                  -1))
                                    0))))
    (setf (control-scene control) (and drawing (block-previews drawing names)))
    (changed-later control "BlockScenes")
    (let ((rows (loop for name in names
                      for image from 0
                      collect (make-row (list (make-cell name image))))))
      (delete-rows control)
      (if (member (control-value control "Sorting") '(1 2))
          (dolist (row rows) (add-row control row 0))
          (put-rows control rows))
      (let ((index (position selected (rows control) :test #'string-equal
                             :key (lambda (row) (cell-text (cell row 0))))))
        (put-selection control (and index (list index)))))))

(define-list-function (control :block-list) "LoadDwg"
  (let ((name (take-string)))
    (no-more-arguments)
    (setf (control-source control) nil)
    (when (or (string= name "")
              (setf (control-source control) (source-in-file name t)))
      (list-blocks control)
      (autolisp-true-symbol))))

(define-list-function (control :block-list) "Reset"
  (no-more-arguments)
  (setf (control-source control) nil)
  (list-blocks control)
  (autolisp-true-symbol))

(define-list-function (control :block-list) "GetFileName"
  (no-more-arguments)
  (let ((source (control-source control)))
    (and source (make-autolisp-string (source-file source)))))

(define-list-function (control :block-list) "SortTextItems"
  (let ((upwards (take-optional-flag t)))
    (no-more-arguments)
    (sort-rows-on control 0 #'text-before-p #'identity upwards)
    (autolisp-true-symbol)))

;;; Both

(defun prepare-block-control (control)
  "CONTROL is about to be shown."
  (case (control-type control)
    (:block-view
     (setf (control-source control) nil
           (control-scene control) nil)
     (let ((name (control-value control "BlockName")))
       (when (and name (string/= name ""))
         (show-block control name '(0 0 1) 0 t))))
    (:block-list
     (setf (control-source control) nil
           (control-list-view control) (make-list-view)
           (control-selection control) '())
     (list-blocks control))))

(defun block-property-set (control name)
  "The program has set the property NAME of CONTROL."
  (when (and (eq (control-type control) :block-view)
             (string= name "BlockName")
             (form-number (control-form control)))
    (show-block control (control-value control "BlockName") '(0 0 1) 0 t)))

(defun block-to-wire (control name)
  "What the renderer gets as the property NAME of CONTROL."
  (cond ((string= name "Scene") (scene-to-wire (control-scene control)))
        ((string= name "View") (control-view control))
        ((string= name "BlockScenes")
         (mapcar #'scene-to-wire (control-scene control)))))
