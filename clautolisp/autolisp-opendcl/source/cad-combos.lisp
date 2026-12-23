(in-package #:clautolisp.autolisp-opendcl)

;;;; cad-combos.lisp -- the combo boxes that show things of the CAD, or of the
;;;; machine, instead of items the program gives: their ComboBoxStyle is 3 or
;;;; more. Their List and ItemData are set here when their form is opened.

(defun combo-style (control)
  "What the combo box CONTROL shows, or NIL for the items of the program."
  (and (eq (control-type control) :combo-box)
       (case (control-value control "ComboBoxStyle")
         (3 :arrows) (4 :colours) (5 :lineweights)
         ;; clautolisp knows no plot style, plotter or paper size
         ((6 7 10 11) :nothing)
         ((8 9) :fonts) (12 :folders) (13 :layers) (14 :linetypes))))

(defparameter *arrow-names*
  '("Closed filled" "Closed blank" "Closed" "Dot" "Architectural tick" "Oblique"
    "Open" "Origin indicator" "Origin indicator 2" "Right angle" "Open 30"
    "Dot small" "Dot blank" "Dot small blank" "Box" "Box filled" "Datum triangle"
    "Datum triangle filled" "Integral" "None"))

(defparameter *colour-items*
  '(("ByLayer" . 256) ("ByBlock" . 0) ("Red" . 1) ("Yellow" . 2) ("Green" . 3)
    ("Cyan" . 4) ("Blue" . 5) ("Magenta" . 6) ("White" . 7)))

(defparameter *lineweight-items*
  (append '(("ByLayer" . -1) ("ByBlock" . -2) ("Default" . -3))
          (loop for weight in '(0 5 9 13 15 18 20 25 30 35 40 50 53 60 70 80 90
                                100 106 120 140 158 200 211)
                collect (cons (format nil "~D.~2,'0D mm"
                                      (floor weight 100) (mod weight 100))
                              weight))))

(defun table-names (kind)
  "The names in the symbol table KIND of the current drawing, if there is one."
  (let ((host (current-evaluation-host)))
    (when (typep host 'clautolisp.cador:cador)
      (loop for name being the hash-keys of (clautolisp.cador:cador-table host kind)
            ;; as the CADs write them
            collect (or (find name '("ByLayer" "ByBlock") :test #'string-equal)
                        name)))))

(defun layer-state (name)
  "(COLOUR OFF FROZEN) of the layer NAME, as OpenDCL shows them beside it, or NIL.
COLOUR is a number of AutoCAD, or (RED GREEN BLUE)."
  (let ((host (current-evaluation-host)))
    (when (typep host 'clautolisp.cador:cador)
      (loop for other being the hash-keys of (clautolisp.cador:cador-table host :layer)
              using (hash-value record)
            when (string-equal name other)
              return (let* ((data (clautolisp.drawing:table-record-dxf record))
                            (number (integer-group data 62 7)))
                       (list (or (true-colour data) (abs number))
                             (minusp number)
                             (logtest 1 (integer-group data 70 0))))))))

(defun layer-states (control)
  "The LAYER-STATE of each item of CONTROL."
  (mapcar #'layer-state (items control)))

(defvar *renderer-fonts* '()
  "(CHANNEL . NAMES): the fonts of the machine where the renderer runs.")

(defun font-names ()
  (when *channel*
    (unless (eq *channel* (car *renderer-fonts*))
      ;; not a control: 0 is the form
      (let ((form (first *active-forms*))
            (channel *channel*))
        (setf *renderer-fonts*
              (cons channel
                    (with-renderer-errors
                      (wire-request channel :call (form-number form) 0
                                    "Fonts" '()))))))
    (cdr *renderer-fonts*)))

(defun fill-from-cad (control openingp)
  "Give CONTROL the items its style is for. Those that come from the drawing and
the machine are looked up each time, as OpenDCL does: a program cannot add to them.
The others are set when the form is opened only."
  (flet ((names (names) (put-items control (sort names #'string-lessp) '()))
         (pairs (pairs)
           (when openingp
             (put-items control (mapcar #'car pairs) (mapcar #'cdr pairs)))))
    (ecase (combo-style control)
      ((nil))
      (:arrows (when openingp (put-items control *arrow-names* '())))
      (:colours (pairs *colour-items*))
      (:lineweights (pairs *lineweight-items*))
      (:fonts (names (copy-list (font-names))))
      (:layers (names (table-names :layer))
       (when (items control) (changed-later control "LayerStates")))
      (:linetypes (names (table-names :ltype)))
      (:nothing (names '()))
      (:folders (when openingp
                  (show-folder control (or (control-value control "Text") "")))))))

(defun take-combo-of-style (style what)
  "A combo box that shows STYLE, which WHAT names for the user."
  (let ((control (take-list-control :combo-box)))
    (unless (eq (combo-style control) style)
      (argument-error "~A is not a combo box for ~A" (control-path control) what))
    control))

(defun index-of-data (control data)
  "The index of the first item of CONTROL that has DATA, or NIL."
  (position data (item-data control)))

(define-opendcl-function "ComboBox-AddColor"
  (let ((control (take-combo-of-style :colours "colours"))
        (colour (take-integer)))
    (no-more-arguments)
    (when (<= 0 colour 256)
      (unless (index-of-data control colour)
        (put-items control
                   (append (items control) (list (format nil "Color ~D" colour)))
                   (append (item-data control) (list colour)))
        (put-selection control (control-selection control)))
      (autolisp-true-symbol))))

(define-opendcl-function "ComboBox-FindColor"
  (let ((control (take-combo-of-style :colours "colours"))
        (colour (take-integer)))
    (no-more-arguments)
    (index-of-data control colour)))

(define-opendcl-function "ComboBox-FindLineWeight"
  (let ((control (take-combo-of-style :lineweights "lineweights"))
        (weight (take-integer)))
    (no-more-arguments)
    (index-of-data control weight)))

;;; Folders. OpenDCL shows a tree; here the list has the folders that lead to the
;;; one selected, then those in it. Choosing one makes the list anew.

(defun separator-p (character)
  (find character "/\\"))

(defun folder-names (path)
  "The names in PATH, and what begins it: \"/\" or \"C:\\\"; that of the current
folder when PATH does not begin with one."
  (let* ((path (if (or (find-if #'separator-p path :end (min 1 (length path)))
                       (and (< 1 (length path)) (char= (char path 1) #\:)))
                   path
                   (format nil "~A/~A" (autolisp-current-directory) path)))
         (drive (and (< 1 (length path)) (char= (char path 1) #\:)
                     (subseq path 0 2)))
         (names (remove "" (uiop:split-string (if drive (subseq path 2) path)
                                              :separator "/\\")
                        :test #'string=))
         (kept '()))
    (dolist (name names)
      (cond ((string= name "."))
            ((string= name "..") (pop kept))
            (t (push name kept))))
    (values (reverse kept) (if drive (format nil "~A\\" drive) "/"))))

(defun with-separator (folder)
  "FOLDER, ending with its own separator."
  (if (separator-p (char folder (1- (length folder))))
      folder
      (format nil "~A~C" folder (or (find-if #'separator-p folder) #\\))))

(defun full-folder-name (path)
  "PATH from the root, without a separator at its end."
  (multiple-value-bind (names root) (folder-names path)
    (let ((separator (char root (1- (length root)))))
      (with-output-to-string (out)
        (write-string root out)
        (loop for (name . more) on names
              do (write-string name out)
                 (when more (write-char separator out)))))))

(defun folder-list (path)
  "The folders that lead to PATH, then those in it; second value: the index of
PATH, or -1 when it is empty."
  (multiple-value-bind (names root) (folder-names path)
    (let ((folder root)
          (folders (list root))
          (separator (char root (1- (length root)))))
      (flet ((inside (folder name)
               (if (string= folder root)
                   (concatenate 'string folder name)
                   (format nil "~A~C~A" folder separator name))))
        (unless (string= path "")
          (dolist (name names)
            (setf folder (inside folder name))
            (push folder folders)))
        (values (append (reverse folders)
                        (loop for name in (directory-names folder "*" -1)
                              unless (member name '("." "..") :test #'string=)
                                collect (inside folder name)))
                (if (string= path "") -1 (1- (length folders))))))))

(defun show-folder (control path)
  "Have CONTROL list the folders around PATH, and select it; nothing is selected
when PATH is empty."
  (multiple-value-bind (folders index) (folder-list path)
    (put-items control folders '())
    (select-item control index)))

(define-opendcl-function "ComboBox-AddPath"
  (let ((control (take-combo-of-style :folders "folders"))
        (path (take-string)))
    (no-more-arguments)
    (show-folder control path)
    (autolisp-true-symbol)))

(define-opendcl-function "ComboBox-GetDir"
  (let ((control (take-combo-of-style :folders "folders")))
    (no-more-arguments)
    (make-autolisp-string
     (with-separator (or (item control (current-index control)) "\\")))))
