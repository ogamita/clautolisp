(in-package #:clautolisp.autolisp-opendcl)

;;;; drawing-files.lisp -- the list of the drawings in a folder, and the preview
;;;; of a drawing.
;;;;
;;;; The list is a list box whose items are the folders, then the drawings: their
;;;; data say which, 0 or 1. The renderer reads the previews in the files. The
;;;; folder and the file are the slot FILE of the control, and no property.

;;; The preview

(define-list-function (control :dwg-preview) "LoadDwg"
  (let ((file (support-file (take-string))))
    ;; an unknown file leaves the former one
    (when file
      (setf (control-file control) file)
      (changed-later control "DwgName")
      (autolisp-true-symbol))))

(define-list-function (control :dwg-preview) "GetDwgName"
  (no-more-arguments)
  (make-autolisp-string (control-file control)))

(define-list-function (control :dwg-preview) "Clear"
  (no-more-arguments)
  (setf (control-file control) "")
  (changed-later control "DwgName")
  (autolisp-true-symbol))

(define-list-function (control :dwg-preview) "SetHighlight"
  (set-highlight control))

(define-list-function (control :dwg-preview) "RemoveHighlight"
  (remove-highlight control))

;;; The list

(defun drawing-name-p (name)
  (let ((start (- (length name) 4)))
    (and (<= 0 start) (string-equal ".dwg" name :start2 start))))

(defun show-drawings (control folder)
  "Have CONTROL list what is in FOLDER; the current folder when it is empty."
  (let* ((folder (full-folder-name (if (string= folder "") "." folder)))
         (folders (remove-if (lambda (name)
                               (member name '("." "..") :test #'string=))
                             (directory-names folder "*" -1)))
         (drawings (remove-if-not #'drawing-name-p
                                  (directory-names folder "*" 1))))
    (setf (control-file control) folder)
    (changed-later control "Folder")
    ;; when the form is opened, it is to be sent before the items
    (pushnew "Folder" (control-changed control) :test #'string=)
    (put-items control (append folders drawings)
               (append (mapcar (constantly 0) folders)
                       (mapcar (constantly 1) drawings)))
    (put-selection control '())))

(defun prepare-drawing-control (control)
  "CONTROL is about to be shown."
  (case (control-type control)
    (:dwg-list (show-drawings control ""))
    (:dwg-preview (setf (control-file control) ""))))

(defun controls-beside (control test)
  "The controls of the form of CONTROL that pass TEST."
  (remove-if-not test (form-controls (control-form control))))

(defun folder-chosen (combo)
  "The user has chosen a folder in COMBO: the first list of drawings of the form
shows it."
  (let ((list (first (controls-beside
                      combo (lambda (control)
                              (eq (control-type control) :dwg-list))))))
    (when list
      (show-drawings list (control-value combo "Text")))))

(defun folder-opened (control folder)
  "The user has opened FOLDER in CONTROL: the combo box of folders follows."
  (show-drawings control folder)
  (let ((combo (first (last (controls-beside
                             control (lambda (other)
                                       (and (eq (control-type other) :combo-box)
                                            (eq (combo-style other) :folders))))))))
    (when combo
      (show-folder combo folder))))

(define-list-function (control :dwg-list) "Dir"
  (let ((folder (take-string)))
    (no-more-arguments)
    (show-drawings control folder)
    (autolisp-true-symbol)))

(define-list-function (control :dwg-list) "GetDir"
  (no-more-arguments)
  (make-autolisp-string (with-separator (control-file control))))

(defun current-item (control)
  "The index of the item selected; when several can be, of the one the keyboard
acts on."
  (if (multiple-selection-p control)
      (or (ask-list control "GetFocusIndex") -1)
      (current-index control)))

(define-list-function (control :dwg-list) "GetFileName"
  (no-more-arguments)
  (let ((name (item control (current-item control))))
    (and name
         (make-autolisp-string
          (concatenate 'string (with-separator (control-file control)) name)))))

(define-list-function (control :dwg-list) "GetText"
  (let ((index (take-integer)))
    (no-more-arguments)
    (make-autolisp-string (or (item control index) ""))))

(define-list-function (control :dwg-list) "GetType"
  (let ((index (take-integer)))
    (no-more-arguments)
    (and (item control index)
         (nth index (item-data control)))))

(define-list-function (control :dwg-list) "SetCurSel"
  (let ((index (take-integer)))
    (no-more-arguments)
    (unless (multiple-selection-p control)
      (select-item control index)
      (true-value (<= 0 (current-index control))))))

;; T even when there is no such item
(define-list-function (control :dwg-list) "DeleteItem"
  (let ((index (take-integer)))
    (no-more-arguments)
    (delete-item control index)
    (autolisp-true-symbol)))

(define-asking-function :dwg-list "GetTopIndex" '())
(define-asking-function :dwg-list "SetTopIndex" (list (take-integer)))
(define-asking-function :dwg-list "GetFocusIndex" '())
(define-asking-function :dwg-list "SetFocusIndex" (list (take-integer)))
(define-asking-function :dwg-list "GetAnchorIndex" '())
(define-list-function (control :dwg-list) "SetAnchorIndex"
  (let ((index (take-integer)))
    (no-more-arguments)
    (ask-list control "SetAnchorIndex" index)
    (autolisp-true-symbol)))
