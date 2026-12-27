(in-package #:clautolisp.autolisp-opendcl)

;;;; list-controls.lisp -- the functions of combo boxes and list boxes.
;;;;
;;;; clautolisp holds the items (the property List), their data (ItemData) and
;;;; what is selected, and works out what each function does to them; the
;;;; renderer is told the result (see CHANGED-LATER). It is only asked for what it
;;;; alone knows: what is scrolled where, what is selected in an edit box.
;;;;
;;;; Where OpenDCL does not do what its documentation says, this does what OpenDCL
;;;; does, since that is what programs were tried with. "Windows" below is its
;;;; own list and combo boxes, which OpenDCL shows as they are.

;;; Items

(defun control-value (control name)
  (cdr (assoc name (control-properties control) :test #'string-equal)))

(defun note-value (control name value)
  "Give the property NAME of CONTROL a VALUE."
  (let ((property (assoc name (control-properties control)
                         :test #'string-equal)))
    (if property
        (setf (cdr property) value)
        (setf (control-properties control)
              (append (control-properties control) (list (cons name value)))))
    (pushnew name (control-changed control) :test #'string=)))

(defun put-value (control name value)
  "The same, and have the renderer know it."
  (note-value control name value)
  (changed-later control name))

(defun items (control)
  (if (image-combo-p control)
      (mapcar #'entry-text (control-entries control))
      (control-value control "List")))
(defun item-count (control) (length (items control)))

(defun item (control index)
  "The text of the item INDEX, or NIL."
  (and (<= 0 index) (nth index (items control))))

(defun item-data (control)
  "The data of all the items, in a new list."
  (if (image-combo-p control)
      (mapcar #'entry-data (control-entries control))
      (loop with data = (control-value control "ItemData")
            repeat (item-count control)
            collect (or (pop data) 0))))

(defun put-items (control items data)
  (put-value control "List" items)
  (when (or data (control-value control "ItemData"))
    (put-value control "ItemData" data)))

(defun combo-box-p (control)
  (member (control-type control) '(:combo-box :image-combo-box)))

(defun edit-box-p (control)
  "Whether the user can type in CONTROL, a combo box."
  (member (control-value control "ComboBoxStyle") '(nil 0 1 9)))

(defun multiple-selection-p (control)
  (member (control-value control "SelectionStyle") '(1 2)))

;;; Selection. That of a list box is not a property and does not outlive the
;;; form; that of a combo box is the item its Text names.

(defun put-selection (control indices)
  (setf (control-selection control) indices)
  (changed-later control "Selection"))

(defun select-item (control index)
  "Select the item INDEX of CONTROL and no other, or none when there is no such
item, as when INDEX is -1."
  (put-selection control (and (item control index) (list index)))
  (when (combo-box-p control)
    (put-value control "Text" (or (item control index) ""))))

(defun current-index (control)
  (or (first (control-selection control)) -1))

(defun find-item (control text start matcher)
  "The index of the first item after START that MATCHER, given the item and TEXT,
accepts, coming back to the first after the last one; -1 if there is none."
  (let* ((items (coerce (items control) 'vector))
         (count (length items))
         (start (if (< -1 start count) start -1)))
    (loop for i from 1 to (if (and (image-combo-p control) (string= text ""))
                              0         ; in no item there
                              count)
          for index = (mod (+ start i) count)
          when (funcall matcher (aref items index) text)
            return index
          finally (return -1))))

(defun item-begins-with-p (item text)
  (and (<= (length text) (length item))
       (string-equal item text :end1 (length text))))

(defun select-text (control)
  "Select the item of CONTROL, a combo box, that its Text names, if any."
  (let* ((text (or (control-value control "Text") ""))
         (index (if (string= text "")
                    -1
                    (find-item control text -1 #'string-equal))))
    (put-selection control (if (minusp index) '() (list index)))
    ;; Windows shows the item as it is written in the list.
    (unless (or (minusp index) (string= text (item control index)))
      (put-value control "Text" (item control index)))))

(defun refill (control &optional openingp)
  "What Windows does when all the items of CONTROL are given again: sort them if
they are to be, and forget the selection, which a combo box finds again. OPENINGP
says that the form is being opened."
  (if (image-combo-p control)
      (fill-from-list control)
      (fill-from-cad control openingp))
  (when (and (control-value control "Sorted") (null (combo-style control)))
    (let ((sorted (stable-sort (mapcar #'cons (items control) (item-data control))
                               #'string-lessp :key #'car)))
      (unless (equal (mapcar #'car sorted) (items control))
        (put-items control
                   (mapcar #'car sorted)
                   (and (control-value control "ItemData")
                        (mapcar #'cdr sorted))))))
  (if (combo-box-p control)
      (select-text control)
      (put-selection control '())))

(defun list-control-p (control)
  (member (control-type control) '(:combo-box :list-box :image-combo-box)))

(defun prepare-list-control (control)
  "CONTROL is about to be shown."
  (when (list-control-p control)
    (refill control t)
    ;; the renderer begins with nothing selected
    (unless (control-selection control)
      (setf (control-unsent control)
            (remove "Selection" (control-unsent control) :test #'string=)))))

(defun list-property-set (control name)
  "The program has set the property NAME of CONTROL."
  (when (list-control-p control)
    (cond ((string= name "List") (refill control))
          ((not (and (string= name "Text")
                     (combo-box-p control))))
          ((eq (combo-style control) :folders)
           (show-folder control (control-value control "Text")))
          (t (select-text control)))))

(defun list-property-changed (control name)
  "The user has changed the property NAME of CONTROL."
  (when (and (string= name "Text") (eq (combo-style control) :folders))
    (show-folder control (control-value control "Text"))
    (folder-chosen control)))

(defun insert-item (control index text)
  "Put TEXT before the item INDEX, after the last one if INDEX is -1. Return true
if that is possible. This does not sort."
  (let* ((items (items control))
         (count (length items))
         (index (if (= index -1) count index)))
    (when (<= 0 index count)
      (let ((data (and (control-value control "ItemData") (item-data control))))
        (flet ((insert (new list)
                 (append (subseq list 0 index) (list new) (nthcdr index list))))
          (put-items control (insert text items) (and data (insert 0 data)))))
      (put-selection control
                     (mapcar (lambda (i) (if (<= index i) (1+ i) i))
                             (control-selection control)))
      t)))

(defun delete-item (control index)
  "Remove the item INDEX. Return true if there is one."
  (when (item control index)
    (let ((data (and (control-value control "ItemData") (item-data control))))
      (flet ((without (list)
               (append (subseq list 0 index) (nthcdr (1+ index) list))))
        (if (image-combo-p control)
            (put-entries control (without (control-entries control)) t)
            (put-items control (without (items control))
                       (and data (without data))))))
    (put-selection control
                   (loop for i in (control-selection control)
                         unless (= i index)
                           collect (if (< index i) (1- i) i)))
    (when (and (combo-box-p control)
               (not (edit-box-p control))
               (null (control-selection control)))
      (put-value control "Text" ""))
    t))

(defun directory-names (folder filter kind)
  "The names in FOLDER that match FILTER: of files if KIND is 1, of folders if it
is -1."
  (let ((names (call-autolisp-function
                (resolve-autolisp-function-designator
                 (symbol-named "vl-directory-files"))
                (make-autolisp-string folder)
                (make-autolisp-string filter)
                kind)))
    (sort (mapcar #'autolisp-string-value names) #'string-lessp)))

(defun folder-items (folder filter)
  "The names in FOLDER that match FILTER: files, then folders in brackets."
  (append (directory-names folder filter 1)
          (loop for name in (directory-names folder filter -1)
                unless (string= name ".")
                  collect (format nil "[~A]" name))))

;;; Arguments

(defun take-list-control (type)
  "A control of TYPE whose form is active."
  (let ((control (take-control)))
    (unless (eq (control-type control) type)
      (argument-error "~A is not a ~(~A~)" (control-path control)
                      (substitute #\Space #\- (string type))))
    (unless (form-number (control-form control))
      (argument-error "the form of ~A is not active" (control-path control)))
    control))

(defun take-strings ()
  "The strings that come next, in a list or not; none for nil."
  (need-argument)
  (cond ((string-next-p) (loop while (string-next-p) collect (take-string)))
        ((and (listp (first *arguments*))
              (every (lambda (item) (typep item 'autolisp-string))
                     (first *arguments*)))
         (mapcar #'autolisp-string-value (pop *arguments*)))
        (t (argument-error "a string or a list of strings is expected"))))

(defun take-optional-integer (default)
  (if (integerp (first *arguments*)) (take-integer) default))

(defun take-data ()
  "The number attached to an item: a real when it is large."
  (need-argument)
  (let ((data (first *arguments*)))
    (cond ((integerp data) (take-integer))
          ((and (floatp data) (<= 0 data)) (pop *arguments*) (truncate data))
          (t (argument-error "an integer is expected")))))

;;; The functions

(defmacro define-list-function ((control &rest types) name &body body)
  "Define dcl-CLASS-NAME for the class of each of TYPES. BODY takes the arguments
after CONTROL, all of which must be used."
  `(progn
     ,@(loop for type in types
             for class = (remove #\- (string-capitalize type))
             collect `(define-opendcl-function ,(format nil "~A-~A" class name)
                        (let ((,control (take-list-control ,type)))
                          ,@body)))))

(defmacro define-asking-function (type name &body body)
  "Define dcl-CLASS-NAME, which asks the renderer. BODY gives the list of the
arguments to send."
  (let ((name (format nil "~A-~A" (remove #\- (string-capitalize type)) name)))
    `(define-opendcl-function ,name
       (let* ((control (take-list-control ,type))
              (arguments (progn ,@body)))
         (no-more-arguments)
         (ask-renderer control ,name arguments)))))

(defun ask-renderer (control function arguments)
  "What the renderer returns for FUNCTION, as an AutoLISP value. The CID of a form
is 0."
  (to-autolisp
   (with-renderer-errors
     (send-changes)
     (wire-request *channel* :call (form-number (control-form control))
                   (if (eq control (form-itself (control-form control)))
                      0
                      (control-id control))
                  function arguments))))

(defun ask-list (control function &rest arguments)
  "The same, for the FUNCTION of the class of CONTROL."
  (ask-renderer control
                (format nil "~A-~A" (control-class-name control) function)
                arguments))

(macrolet
    ((define-adding (name)
       `(define-list-function (control :combo-box :list-box) ,name
          (let ((new (take-strings)))
            (no-more-arguments)
            (when new
              (put-items control (append (items control) new)
                         (control-value control "ItemData"))
              (refill control))
            ;; not where a sorted list has it, but as OpenDCL answers
            (let ((last (1- (item-count control))))
              (and (<= 0 last) last))))))
  (define-adding "AddString")
  (define-adding "AddList"))

(define-list-function (control :combo-box :list-box :image-combo-box)
    "Clear"
  (no-more-arguments)
  (cond ((image-combo-p control) (put-entries control '() t))
        (t (put-items control '() '())
           (fill-from-cad control nil)))
  (select-item control -1)
  (autolisp-true-symbol))

(define-list-function (control :combo-box :list-box :image-combo-box :dwg-list)
    "GetCount"
  (no-more-arguments)
  (item-count control))

(define-list-function (control :combo-box :list-box :image-combo-box)
    "DeleteItem"
  (let ((index (take-integer)))
    (no-more-arguments)
    (true-value (delete-item control index))))

(define-list-function (control :combo-box :list-box) "InsertString"
  (let* ((index (take-integer))
         (text (take-string)))
    (no-more-arguments)
    (true-value (insert-item control index text))))

(define-list-function (control :combo-box :list-box :image-combo-box)
    "FindString"
  (let* ((text (take-string))
         (start (take-optional-integer -1)))
    (no-more-arguments)
    (find-item control text start #'item-begins-with-p)))

;; Exact but for the case, whatever the documentation says.
(define-list-function (control :combo-box :list-box :image-combo-box)
    "FindStringExact"
  (let* ((text (take-string))
         (start (take-optional-integer -1)))
    (no-more-arguments)
    (find-item control text start #'string-equal)))

(define-list-function (control :combo-box :list-box :image-combo-box)
    "SelectString"
  (let* ((text (take-string))
         (start (take-optional-integer (current-index control)))
         (index (find-item control text start #'item-begins-with-p)))
    (no-more-arguments)
    (cond ((minusp index))
          ((multiple-selection-p control)
           (select-range control index index t))
          (t (select-item control index)))
    index))

(define-list-function (control :combo-box :list-box :image-combo-box)
    "GetItemData"
  (let ((index (take-integer)))
    (no-more-arguments)
    (to-autolisp (if (item control index)
                     (nth index (item-data control))
                     -1))))

(define-list-function (control :combo-box :list-box :image-combo-box)
    "SetItemData"
  (let* ((index (take-integer))
         (new (take-data)))
    (no-more-arguments)
    (when (item control index)
      (let ((data (item-data control)))
        (setf (nth index data) new)
        (cond ((image-combo-p control)
               (setf (entry-data (nth index (control-entries control))) new)
               (put-entries control (control-entries control) t))
              (t (put-value control "ItemData" data))))
      (autolisp-true-symbol))))

(define-list-function (control :combo-box :list-box) "Dir"
  (let* ((folder (take-string))
         (filter (if (string-next-p) (take-string) "*.*")))
    (no-more-arguments)
    (put-items control (folder-items folder filter) '())
    (refill control)
    (true-value (or (eq (control-type control) :list-box) (items control)))))

(define-list-function (control :combo-box :image-combo-box) "GetCurSel"
  (no-more-arguments)
  (current-index control))

(define-list-function (control :combo-box :image-combo-box) "SetCurSel"
  (let ((index (take-integer)))
    (no-more-arguments)
    (select-item control index)
    (true-value (= index (current-index control)))))

(define-list-function (control :combo-box :image-combo-box) "GetLBText"
  (let ((index (take-integer)))
    (no-more-arguments)
    (make-autolisp-string (or (item control index) ""))))

(define-list-function (control :combo-box :image-combo-box) "GetEBText"
  (no-more-arguments)
  ;; without an edit box, what is shown is the item selected
  (make-autolisp-string
   (or (if (edit-box-p control)
           (control-value control "Text")
           (item control (current-index control)))
       "")))

(define-list-function (control :list-box :dwg-list) "GetCurSel"
  (no-more-arguments)
  (if (multiple-selection-p control)
      ;; not what is selected, but the item the keyboard acts on
      (ask-list control "GetFocusIndex")
      (current-index control)))

(define-list-function (control :list-box) "SetCurSel"
  (let ((index (take-integer)))
    (no-more-arguments)
    (cond ((multiple-selection-p control) (true-value (= index -1)))
          (t (select-item control index)
             (true-value (= index (current-index control)))))))

(define-list-function (control :list-box) "GetItemText"
  (let ((index (take-integer)))
    (no-more-arguments)
    (make-autolisp-string (or (item control index) ""))))

(define-list-function (control :list-box :dwg-list) "GetSelCount"
  (no-more-arguments)
  (if (multiple-selection-p control)
      (length (control-selection control))
      -1))

(define-list-function (control :list-box :dwg-list) "GetSelectedItems"
  (no-more-arguments)
  (loop for index in (control-selection control)
        collect (make-autolisp-string (item control index))))

;; Nothing for a list box where only one item can be selected.
(define-list-function (control :list-box :dwg-list) "GetSelectedNths"
  (no-more-arguments)
  (and (multiple-selection-p control)
       (copy-list (control-selection control))))

(define-list-function (control :list-box :dwg-list) "IsItemSelected"
  (let ((index (take-integer)))
    (no-more-arguments)
    (true-value (member index (control-selection control)))))

(defun select-range (control first last select)
  "Select the items FIRST to LAST of CONTROL too, or no more. Return true if
CONTROL allows it."
  (when (multiple-selection-p control)
    (let ((range (loop for i from (max 0 (min first last)) to (max first last)
                       while (< i (item-count control))
                       collect i)))
      (put-selection control
                     (if select
                         (sort (union range (control-selection control)) #'<)
                         (remove-if (lambda (i) (member i range))
                                    (control-selection control))))
      t)))

(define-list-function (control :list-box :dwg-list) "SelectItem"
  (let* ((index (take-integer))
         (select (take-optional-flag t)))
    (no-more-arguments)
    (true-value (cond ((= index -1)     ; all of them
                       (select-range control 0 (1- (item-count control)) select))
                      ((item control index)
                       (select-range control index index select))))))

(define-list-function (control :list-box :dwg-list) "SelItemRange"
  (let* ((first (take-integer))
         (last (take-integer))
         (select (progn (need-argument) (take-optional-flag t))))
    (no-more-arguments)
    (true-value (select-range control first last select))))

;;; What only the renderer knows

(macrolet
    ((define-asking-functions (type)
       `(progn
          (define-asking-function ,type "GetTopIndex" '())
          (define-asking-function ,type "SetTopIndex" (list (take-integer)))
          (define-asking-function ,type "GetDroppedWidth" '())
          (define-asking-function ,type "SetDroppedWidth" (list (take-integer)))
          ;; The end comes first, then the start.
          (define-asking-function ,type "GetEditSel" '())
          (define-asking-function ,type "SetEditSel"
            (list (take-integer) (take-integer)))
          ;; This removes what is selected in the edit box, not all of its text.
          (define-asking-function ,type "ClearEdit" '()))))
  (define-asking-functions :combo-box)
  (define-asking-functions :image-combo-box))
(define-asking-function :list-box "GetTopIndex" '())
(define-asking-function :list-box "SetTopIndex" (list (take-integer)))
(define-asking-function :list-box "GetFocusIndex" '())
(define-asking-function :list-box "SetFocusIndex" (list (take-integer)))
(define-asking-function :list-box "GetAnchorIndex" '())
(define-asking-function :list-box "SetAnchorIndex" (list (take-integer)))
(define-asking-function :list-box "HitPointTest"
  (list (take-integer) (take-integer)))
