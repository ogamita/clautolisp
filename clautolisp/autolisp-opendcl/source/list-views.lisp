(in-package #:clautolisp.autolisp-opendcl)

;;;; list-views.lisp -- the functions of list views, and those that a list of blocks
;;;; shares with them.
;;;;
;;;; clautolisp holds the rows, the columns and what is selected. None of these
;;;; is a property: they begin empty each time the form is opened. The renderer
;;;; gets them as the properties Rows, Columns, Selection and SelectionMark, which
;;;; exist only between the two. As in list-controls.lisp, this does what
;;;; OpenDCL does where its documentation says something else.

(defun make-cell (text &optional (image -1)) (cons text image))
(defun cell-text (cell) (if cell (car cell) ""))
(defun cell-image (cell) (if cell (cdr cell) -1))

(defun view (control) (control-list-view control))
(defun rows (control) (list-view-rows (view control)))
(defun columns (control) (list-view-columns (view control)))
(defun mark (control) (list-view-mark (view control)))

(defun report-p (control)
  "Whether CONTROL shows a table: it has columns only then."
  (and (eq (control-type control) :list-view)
       (not (member (control-value control "ListViewStyle") '(0 1 2)))))

(defun find-row (control index)
  (and (<= 0 index) (nth index (rows control))))
(defun find-column (control index)
  (and (report-p control) (<= 0 index) (nth index (columns control))))

(defun cell (row column)
  "The cell of ROW, or of none, in COLUMN; NIL when it was given nothing."
  (and row (<= 0 column) (nth column (row-cells row))))

(defun put-rows (control rows)
  (setf (list-view-rows (view control)) rows)
  (changed-later control "Rows")
  ;; the renderer forgets it when it gets the rows
  (changed-later control "Selection"))

(defun put-columns (control columns)
  (setf (list-view-columns (view control)) columns)
  (changed-later control "Columns"))

(defun put-mark (control index)
  (setf (list-view-mark (view control)) index)
  (changed-later control "SelectionMark"))

(defun put-cell (row column cell)
  "Put CELL in ROW, with empty cells before it if there are none."
  (let ((missing (- (1+ column) (length (row-cells row)))))
    (when (plusp missing)
      (setf (row-cells row)
            (append (row-cells row)
                    (loop repeat missing collect (make-cell "")))))
    (setf (nth column (row-cells row)) cell)))

(defun prepare-list-view (control)
  "CONTROL is about to be shown."
  (when (eq (control-type control) :list-view)
    (setf (control-list-view control) (make-list-view)
          (control-selection control) '())))

(defun list-view-changed (control name value)
  "The user has changed NAME, which is no property, of CONTROL."
  (cond ((string= name "SelectionMark")
         (setf (list-view-mark (view control)) value))
        ((string= name "ColumnWidths")
         (loop for column in (columns control)
               for width in value
               do (setf (column-width column) width)))
        ((string= name "ItemText")
         (destructuring-bind (index text) value
           (let ((row (find-row control index)))
             (when row
               (put-cell row 0 (make-cell text (cell-image (cell row 0))))))))))

(defun columns-to-wire (columns)
  (loop for column in columns
        collect (list (column-caption column) (column-justification column)
                      (column-width column) (column-image column))))

(defun list-view-to-wire (control name)
  "What the renderer gets as the property NAME of CONTROL."
  (cond ((string= name "SelectionMark") (mark control))
        ((string= name "Columns")
         (columns-to-wire (columns control)))
        ((string= name "Rows")
         (loop for row in (rows control)
               collect (loop for (text . image) in (row-cells row)
                             collect (list text image))))))

;;; Rows

(defun sorted-place (control text index rows key)
  "Where a row that begins with TEXT goes among ROWS when it is to be at INDEX:
elsewhere if CONTROL is sorted. KEY returns the text another row begins with."
  (let ((before (case (control-value control "Sorting")
                  (1 #'string-greaterp)
                  (2 #'string-lessp))))
    (or (if before
            (position-if (lambda (other) (funcall before text other)) rows
                         :key key)
            (and (< index (length rows)) index))
        (length rows))))

(defun add-row (control row index)
  "Put ROW in CONTROL, at INDEX if it is not sorted, and return where it is; NIL
when INDEX is not a place."
  (when (<= 0 index)
    (let ((index (sorted-place control (cell-text (cell row 0)) index
                               (rows control)
                               (lambda (row) (cell-text (cell row 0))))))
      (flet ((moved (i) (if (<= index i) (1+ i) i)))
        (put-rows control (append (subseq (rows control) 0 index) (list row)
                                  (nthcdr index (rows control))))
        (put-selection control (mapcar #'moved (control-selection control)))
        (setf (list-view-mark (view control)) (moved (mark control))))
      index)))

(defun delete-row (control index)
  "Remove the row INDEX. Return true if there is one."
  (when (find-row control index)
    (flet ((moved (i) (if (< index i) (1- i) i)))
      (put-rows control (append (subseq (rows control) 0 index)
                                (nthcdr (1+ index) (rows control))))
      (put-selection control
                     (mapcar #'moved (remove index (control-selection control))))
      (setf (list-view-mark (view control))
            (if (= index (mark control)) -1 (moved (mark control)))))
    t))

(defun delete-rows (control)
  (put-rows control '())
  (put-selection control '())
  (setf (list-view-mark (view control)) -1))

(defun call-with-optional-list (function)
  "Call FUNCTION, which takes arguments, on those in the list that comes next, if
there is one."
  (if (consp (first *arguments*))
      (let ((*arguments* (pop *arguments*)))
        (unless (proper-list-p *arguments*)
          (argument-error "a list is expected"))
        (let ((*argument-count* (length *arguments*)))
          (prog1 (funcall function)
            (no-more-arguments))))
      (funcall function)))

(defun take-row ()
  "An image if it is given, the text of the first column, those of the others."
  (call-with-optional-list
   (lambda ()
     (let* ((image (take-optional-integer -1))
            (text (take-string)))
       (make-row (cons (make-cell text image)
                       (and *arguments* (mapcar #'make-cell (take-strings)))))))))

(define-list-function (control :list-view) "AddItem"
  (let ((row (take-row)))
    (no-more-arguments)
    (add-row control row (length (rows control)))))

(define-list-function (control :list-view) "InsertItem"
  (let* ((index (take-integer))
         (row (take-row)))
    (no-more-arguments)
    (true-value (add-row control row index))))

(defun split-text (text delimiters)
  "The parts of TEXT between the characters DELIMITERS. One before all of the text
or after it does not count, as in OpenDCL."
  (loop with start = (if (and (plusp (length text)) (find (char text 0) delimiters))
                         1
                         0)
        for end = (position-if (lambda (c) (find c delimiters)) text :start start)
        collect (subseq text start end)
        while end
        do (setf start (1+ end))
        while (< start (length text))))

(define-list-function (control :list-view) "AddString"
  (let* ((text (take-string))
         (delimiters (if *arguments* (take-string) (string #\Tab)))
         (cells (mapcar #'make-cell (split-text text delimiters))))
    (no-more-arguments)
    ;; Windows gives an item the first image when nothing is said of it
    (setf (cdr (first cells)) 0)
    (add-row control (make-row cells) (length (rows control)))))

(defun take-table ()
  "The rows in a list of lists: a text, an image if it is given, and so on."
  (need-argument)
  (let ((lists (first *arguments*)))
    (unless (and (proper-list-p lists) (every #'proper-list-p lists))
      (argument-error "a list of lists is expected"))
    (pop *arguments*)
    (loop for *arguments* in lists
          for *argument-count* = (length *arguments*)
          when *arguments*
            collect (make-row (loop while *arguments*
                                    collect (make-cell (take-string)
                                                       (take-optional-integer
                                                        -1)))))))

(define-list-function (control :list-view) "FillList"
  (let ((rows (take-table)))
    (no-more-arguments)
    (delete-rows control)
    (if (member (control-value control "Sorting") '(1 2))
        (dolist (row rows) (add-row control row 0))
        (put-rows control rows))
    (autolisp-true-symbol)))

(define-list-function (control :list-view) "Clear"
  (no-more-arguments)
  (delete-rows control)
  (autolisp-true-symbol))

(define-list-function (control :list-view) "DeleteItem"
  (let ((index (take-integer)))
    (no-more-arguments)
    (true-value (delete-row control index))))

(defun take-integers ()
  "The integers that come next, in a list or not."
  (need-argument)
  (call-with-optional-list
   (lambda () (loop while *arguments* collect (take-integer)))))

(define-list-function (control :list-view) "DeleteItems"
  (dolist (index (sort (take-integers) #'>) (autolisp-true-symbol))
    (delete-row control index)))

(define-list-function (control :list-view :block-list) "GetCount"
  (no-more-arguments)
  (length (rows control)))

;;; Cells

(defun take-row-and-column (control)
  "The row, or NIL, and the number of the column, 0 when it is not given."
  (let ((row (find-row control (take-integer))))
    (values row (take-optional-integer 0))))

(define-list-function (control :list-view :block-list) "GetItemText"
  (multiple-value-bind (row column) (take-row-and-column control)
    (no-more-arguments)
    (make-autolisp-string (cell-text (cell row column)))))

(define-list-function (control :list-view) "SetItemText"
  (multiple-value-bind (row column) (take-row-and-column control)
    (let ((text (take-string)))
      (no-more-arguments)
      (when (and row (<= 0 column))
        (put-cell row column (make-cell text (cell-image (cell row column))))
        (put-rows control (rows control))
        (autolisp-true-symbol)))))

(define-list-function (control :list-view) "GetItemImage"
  (multiple-value-bind (row column) (take-row-and-column control)
    (no-more-arguments)
    (cell-image (cell row column))))

(define-list-function (control :list-view) "SetItemImage"
  (let* ((row (find-row control (take-integer)))
         (column (take-integer))
         (image (take-optional-integer nil)))
    (no-more-arguments)
    ;; without a column, the image comes second
    (unless image (shiftf image column 0))
    (when (and row (<= 0 column))
      (put-cell row column (make-cell (cell-text (cell row column)) image))
      (put-rows control (rows control)))
    (autolisp-true-symbol)))

(define-list-function (control :list-view) "GetRowItems"
  (let ((row (find-row control (take-integer))))
    (no-more-arguments)
    (loop for column below (column-count control)
          collect (make-autolisp-string (cell-text (cell row column))))))

(define-list-function (control :list-view) "GetColumnItems"
  (let ((column (take-integer)))
    (no-more-arguments)
    (loop for row in (rows control)
          collect (make-autolisp-string (cell-text (cell row column))))))

(define-list-function (control :list-view) "GetItemData"
  (let ((row (find-row control (take-integer))))
    (no-more-arguments)
    (if row (to-autolisp (row-data row)) 0)))

(define-list-function (control :list-view) "SetItemData"
  (let* ((row (find-row control (take-integer)))
         (data (take-data)))
    (no-more-arguments)
    (when row
      (setf (row-data row) data)
      (autolisp-true-symbol))))

;;; What is selected

(define-list-function (control :list-view :block-list) "GetCurSel"
  (no-more-arguments)
  (mark control))

(define-list-function (control :list-view :block-list) "SetCurSel"
  (let ((index (take-integer)))
    (no-more-arguments)
    (cond ((minusp index)
           (put-selection control '())
           ;; a list of blocks keeps it
           (when (eq (control-type control) :list-view)
             (put-mark control -1)))
          ((find-row control index)
           (put-selection control
                          (if (control-value control "MultipleSelection")
                              (sort (adjoin index
                                            (copy-list (control-selection control)))
                                    #'<)
                              (list index)))
           (put-mark control index)))
    (autolisp-true-symbol)))

(define-list-function (control :list-view :block-list) "GetSelCount"
  (no-more-arguments)
  (length (control-selection control)))

(define-list-function (control :list-view :block-list) "GetSelectedNths"
  (no-more-arguments)
  (copy-list (control-selection control)))

(define-list-function (control :list-view :block-list) "GetSelectedItems"
  (no-more-arguments)
  (loop for index in (control-selection control)
        collect (make-autolisp-string
                 (cell-text (cell (find-row control index) 0)))))

;;; Sorting

(defun leading-integer (text)
  "The number TEXT begins with, as C reads it; 0 when there is none."
  (or (parse-integer text :junk-allowed t) 0))

(defun sort-rows-on (control column before key upwards)
  "Sort the rows on what KEY returns for the text in COLUMN, with BEFORE, or the
other way round unless UPWARDS. What is selected follows its row; the data and the
mark stay where they are."
  (let* ((rows (rows control))
         (order (stable-sort
                 (loop for row in rows
                       for index from 0
                       collect (cons (funcall key (cell-text (cell row column)))
                                     index))
                 (if upwards before (lambda (a b) (funcall before b a)))
                 :key #'car))
         (vector (coerce rows 'vector)))
    (put-rows control
              (loop for (nil . index) in order
                    for old in rows
                    collect (make-row (row-cells (aref vector index))
                                      (row-data old))))
    (put-selection control
                   (loop for (nil . index) in order
                         for new from 0
                         when (member index (control-selection control))
                           collect new))))

(defun sort-rows (control before key)
  "Sort the rows on the column that comes next, the other way round if the flag
after it is nil."
  (let* ((column (take-integer))
         (upwards (take-optional-flag t)))
    (no-more-arguments)
    (when (find-column control column)
      (sort-rows-on control column before key upwards)
      (autolisp-true-symbol))))

(defun text-before-p (a b) (and (string< a b) t))

(define-list-function (control :list-view) "SortTextItems"
  (sort-rows control #'text-before-p #'identity))
(define-list-function (control :list-view) "SortNumericItems"
  (sort-rows control #'< #'leading-integer))

;;; Columns

(defun column-count (control)
  (if (report-p control) (length (columns control)) 1))

(defun take-column ()
  "A caption, then a justification, a width and an image if they are given. A
column is centred when nothing is said, whatever the documentation says."
  (let* ((caption (take-string))
         (justification (take-optional-integer 1)))
    (unless (<= 0 justification 2)
      (argument-error "a number from 0 to 2 is expected"))
    (let ((width (take-optional-integer nil)))
      (make-column caption justification (and width (/= width -1) width)
                   (take-optional-integer -1)))))

(defun take-columns ()
  "The columns in a list of lists, or the one in a list."
  (need-argument)
  (let* ((list (first *arguments*))
         (lists (if (and (consp list) (not (listp (first list)))) (list list) list)))
    (unless (and (proper-list-p lists) (every #'proper-list-p lists))
      (argument-error "a list of lists is expected"))
    (pop *arguments*)
    (loop for *arguments* in lists
          for *argument-count* = (length *arguments*)
          collect (prog1 (take-column) (no-more-arguments)))))

(define-list-function (control :list-view) "AddColumns"
  (let ((new (take-columns)))
    (no-more-arguments)
    (when (report-p control)
      (put-columns control (append (columns control) new))
      (autolisp-true-symbol))))

(defun delete-column (control index)
  "Remove the column INDEX and its cells. Return true if there is one."
  (when (find-column control index)
    (flet ((without (list)
             (append (subseq list 0 index) (nthcdr (1+ index) list))))
      (put-columns control (without (columns control)))
      (dolist (row (rows control))
        (when (cell row index)
          (setf (row-cells row) (without (row-cells row)))))
      (put-rows control (rows control)))
    t))

(define-list-function (control :list-view) "DeleteColumn"
  (let ((index (take-integer)))
    (no-more-arguments)
    (true-value (delete-column control index))))

(define-list-function (control :list-view) "DeleteColumns"
  (dolist (index (sort (take-integers) #'>) (autolisp-true-symbol))
    (delete-column control index)))

(define-list-function (control :list-view) "GetColumnCount"
  (no-more-arguments)
  (column-count control))

(define-list-function (control :list-view) "SetColumnWidth"
  (let* ((column (find-column control (take-integer)))
         (width (take-integer)))
    (no-more-arguments)
    (when column
      (setf (column-width column) width)
      (put-columns control (columns control))
      (autolisp-true-symbol))))

(define-list-function (control :list-view) "GetColumnImage"
  (let ((column (find-column control (take-integer))))
    (no-more-arguments)
    (and column (column-image column))))

(define-list-function (control :list-view) "SetColumnImage"
  (let* ((column (find-column control (take-integer)))
         (image (take-integer)))
    (no-more-arguments)
    (when column
      (setf (column-image column) image)
      (put-columns control (columns control))
      (autolisp-true-symbol))))

;;; What only the renderer knows

(define-asking-function :list-view "GetColumnWidth" (list (take-integer)))
(define-asking-function :list-view "CalcColumnWidth" (list (take-string)))
(define-asking-function :list-view "HitPointTest"
  (list (take-integer) (take-integer)))
(define-asking-function :list-view "StartLabelEdit" (list (take-integer)))
(define-asking-function :list-view "CancelLabelEdit" '())
(defun take-arrangement ()
  (let ((style (take-integer)))
    (unless (<= 0 style 3) (argument-error "a number from 0 to 3 is expected"))
    (list style)))
(define-asking-function :list-view "Arrange" (take-arrangement))
(define-asking-function :block-list "Arrange" (take-arrangement))
