(in-package #:clautolisp.autolisp-opendcl)

;;;; grids.lisp -- the functions of grids.
;;;;
;;;; clautolisp holds the rows and the current cell, which begin empty each time
;;;; the form is opened. The columns come from the properties ColumnCaptionList,
;;;; ColumnWidthList and so on, and the functions that add and remove columns
;;;; change these. The renderer gets the properties Rows, Columns, Cells (some
;;;; cells only) and CurrentCell, which exist only between the two. It edits the
;;;; cells, and asks for the items a cell lets the user choose from.
;;;;
;;;; As in list-controls.lisp, this does what OpenDCL does where its
;;;; documentation says something else.

(defun nth-row (control index)
  (and (<= 0 index) (nth index (grid-rows (control-grid control)))))
(defun nth-cell (row column)
  (and row (<= 0 column) (nth column (grid-row-cells row))))
(defun nth-grid-column (control index)
  (and (<= 0 index) (nth index (grid-columns (control-grid control)))))
(defun grid-column-count (control)
  (length (grid-columns (control-grid control))))

(defun grid-cell-text-or-empty (cell) (if cell (grid-cell-text cell) ""))

(defun need-cell (row column)
  "The cell of ROW in COLUMN, made with those before it if there are none."
  (loop repeat (- (1+ column) (length (grid-row-cells row)))
        do (setf (grid-row-cells row)
                 (append (grid-row-cells row) (list (make-grid-cell)))))
  (nth column (grid-row-cells row)))

(defun own-cell (row column)
  "The same, when it is given more than a text: the images of its column are not
its images any more."
  (setf (grid-row-owned row) (max (grid-row-owned row) (1+ column)))
  (need-cell row column))

;;; What a cell takes from its column

(defun of-column (control name column)
  "What the property NAME, a list, has for COLUMN, or NIL."
  (and (<= 0 column) (nth column (control-value control name))))

(defun cell-style (control row column)
  "The style that counts: that of the cell, or else that of its column."
  (let ((cell (nth-cell row column)))
    (if (and cell (/= (grid-cell-style cell) -1))
        (grid-cell-style cell)
        (or (of-column control "ColumnStyleList" column) -1))))

(defun toggle-image (control row column checked)
  "The image of a cell of style 3, when it is CHECKED or when it is not."
  (let ((image (if (< column (grid-row-owned row))
                   (funcall (if checked #'grid-cell-other #'grid-cell-image)
                            (nth-cell row column))
                   (or (of-column control (if checked
                                              "ColumnAlternateImageList"
                                              "ColumnDefaultImageList")
                                  column)
                       -1))))
    (cond ((<= 0 image) image) (checked 1) (t 0))))

(defun cell-checked-p (control row column)
  (let ((cell (nth-cell row column)))
    ;; giving it other images can change this, as in OpenDCL
    (and cell (= (grid-cell-state cell)
                 (1+ (toggle-image control row column t))))))

(defun check-cell (control row column checked)
  (setf (grid-cell-state (need-cell row column))
        (1+ (toggle-image control row column checked)))
  (touch-cell control row column))

(defun cell-list (control row column)
  "The texts a cell lets the user choose from, and their images."
  (let ((cell (nth-cell row column)))
    (if (and cell (/= (grid-cell-style cell) -1))
        (values (grid-cell-items cell) (grid-cell-item-images cell))
        (values (of-column control "ColumnListItems" column)
                (of-column control "ColumnListImages" column)))))

;;; Changing

(defun put-grid-rows (control rows)
  (let ((grid (control-grid control)))
    (setf (grid-rows grid) rows
          (grid-touched grid) '()
          (control-unsent control)
          (remove "Cells" (control-unsent control) :test #'string=))
    (changed-later control "Rows")))

(defun put-grid-columns (control columns)
  (setf (grid-columns (control-grid control)) columns)
  (changed-later control "Columns")
  ;; each row has a cell for each column
  (put-grid-rows control (grid-rows (control-grid control))))

(defun touch-cell (control row column)
  "Have the renderer get the cell of ROW in COLUMN, but not all the others."
  (let* ((grid (control-grid control))
         (place (list (position row (grid-rows grid)) column)))
    (unless (or (null (first place))
                (member "Rows" (control-unsent control) :test #'string=))
      (pushnew place (grid-touched grid) :test #'equal)
      (changed-later control "Cells"))))

(defun put-cell-text (control row column text)
  (setf (grid-cell-text (need-cell row column)) text)
  ;; for some styles the image is that of the text in the list
  (when (member (cell-style control row column) '(19 20 29 30 31 32 33 34 35))
    (multiple-value-bind (texts images) (cell-list control row column)
      (let ((place (position text texts :test #'string=)))
        (setf (grid-cell-image (own-cell row column))
              (or (and place (nth place images)) -1)))))
  (touch-cell control row column))

(defun go-to-cell (control row column)
  "Make a cell the current one; the whole row when COLUMN is -1."
  (let* ((grid (control-grid control))
         (old (grid-current grid))
         (new (list row
                    (if (or (minusp row)
                            (and (= column 0) (control-value control "RowHeader")))
                        -1
                        column))))
    (setf (grid-current grid) new)
    (changed-later control "CurrentCell")
    ;; the handler runs here too, not only when the user does it
    (unless (equal old new) (call-handler control "SelChanged" new))))

(defun columns-from-properties (control)
  (flet ((value (name) (control-value control name)))
    (loop with captions = (value "ColumnCaptionList")
          with sides = (value "ColumnAlignmentList")
          with widths = (value "ColumnWidthList")
          with images = (value "ColumnImageList")
          repeat (max (length captions) (length sides) (length widths)
                      (length images))
          collect (let ((width (or (pop widths) 50)))
                    (make-column (or (pop captions) "") (or (pop sides) 0)
                                 (and (<= 0 width) width)
                                 (or (pop images) -1))))))

(defun prepare-grid (control)
  "CONTROL is about to be shown."
  (when (eq (control-type control) :grid)
    (setf (control-grid control) (make-grid))
    (let ((columns (columns-from-properties control)))
      (when columns
        (setf (grid-columns (control-grid control)) columns)
        (changed-later control "Columns")))))

(defun grid-property-set (control name)
  "The program has set the property NAME of CONTROL."
  (let ((grid (control-grid control)))
    (cond ((null grid))
          ((string= name "ColumnWidthList")
           (loop for column in (grid-columns grid)
                 for width in (control-value control name)
                 do (setf (column-width column) width))
           (changed-later control "Columns"))
          ((member name '("ColumnCaptionList" "ColumnAlignmentList"
                          "ColumnImageList")
                   :test #'string=)
           (let* ((columns (columns-from-properties control))
                  (count (length columns)))
             (dolist (row (grid-rows grid))
               (when (< count (length (grid-row-cells row)))
                 (setf (grid-row-cells row) (subseq (grid-row-cells row) 0 count)
                       (grid-row-owned row) (min count (grid-row-owned row)))))
             (put-grid-columns control columns)))
          ((member name '("ColumnStyleList" "ColumnDefaultImageList"
                          "ColumnAlternateImageList")
                   :test #'string=)
           (put-grid-rows control (grid-rows grid))))))

;;; The renderer

(defun cell-to-wire (control row column)
  "(TEXT STYLE IMAGE CHECKED OTHER LAYER): without the last ones when they say
nothing, and TEXT alone when it is all there is. LAYER is the LAYER-STATE of the
layer that TEXT names, for the style of layers."
  (let* ((cell (nth-cell row column))
         (text (grid-cell-text-or-empty cell))
         (image (if cell (grid-cell-image cell) -1))
         (style (cell-style control row column)))
    (case style
      ((1 2) (list text style -1 (cell-checked-p control row column)))
      (3 (list text style (toggle-image control row column nil)
               (cell-checked-p control row column)
               (toggle-image control row column t)))
      (t (cond ((and (= style 27) (layer-state text))
                (list text style -1 nil -1 (layer-state text)))
               ((/= image -1) (list text style image))
               ((plusp style) (list text style))
               (t text))))))

(defun grid-to-wire (control name)
  "What the renderer gets as the property NAME of CONTROL."
  (let ((grid (control-grid control)))
    (cond ((string= name "CurrentCell") (grid-current grid))
          ((string= name "Columns") (columns-to-wire (grid-columns grid)))
          ((string= name "Cells")
           (loop for (row column) in (reverse (shiftf (grid-touched grid) '()))
                 for found = (nth-row control row)
                 when (and found (< column (grid-column-count control)))
                   collect (list row column (cell-to-wire control found column))))
          ((string= name "Rows")
           (loop with count = (grid-column-count control)
                 for row in (grid-rows grid)
                 collect (loop for column below count
                               collect (cell-to-wire control row column)))))))

(defun value-of-item (style text)
  "The colour or the lineweight that TEXT names, for a cell of STYLE."
  (or (cdr (assoc text (if (= style 20) *colour-items* *lineweight-items*)
                  :test #'string=))
      (and (= style 20) (eql 0 (search "Color " text))
           (parse-integer text :start 6 :junk-allowed t))
      -1))

(defun grid-changed (control name value)
  "The user has changed NAME, which is no property, of CONTROL."
  (let ((grid (control-grid control)))
    (cond
      ((string= name "CurrentCell") (setf (grid-current grid) value))
      ((string= name "ColumnWidths")
       (loop for column in (grid-columns grid)
             for index from 0
             for width in value
             ;; the property has the width measured, not what the user makes of it
             do (when (minusp (or (column-width column) -1))
                  (change-nth control "ColumnWidthList" index width))
                (setf (column-width column) width)))
      ((string= name "CellColor")
       (destructuring-bind (index column text image) value
         (let ((row (nth-row control index)))
           (when row
             (put-cell-text control row column text)
             (setf (grid-cell-image (own-cell row column)) image)))))
      ((member name '("CellText" "CellChecked") :test #'string=)
       (destructuring-bind (index column new) value
         (let ((row (nth-row control index)))
           (cond ((null row))
                 ((string= name "CellChecked") (check-cell control row column new))
                 (t (let ((style (cell-style control row column)))
                      (put-cell-text control row column new)
                      (case style
                        ((20 32)
                         (setf (grid-cell-image (own-cell row column))
                               (value-of-item style new)))
                        ((19 22 23 33 34 35 36 37 43)
                         (setf (grid-cell-image (own-cell row column)) -1))))))))))))

(defun cell-items (number id index column)
  "What the user can choose from in a cell: ((TEXT VALUE)...), where VALUE is that
of an image, of a colour or of a lineweight, or -1."
  (let* ((form (find-active-form number))
         (control (and form (find-control-by-id form id)))
         (row (and control (control-grid control) (nth-row control index))))
    (when row
      (multiple-value-bind (texts images) (cell-list control row column)
        (flet ((names (names) (mapcar (lambda (name) (list name -1))
                                      (sort (copy-list names) #'string-lessp)))
               (pairs (pairs) (loop for (name . value) in pairs
                                    collect (list name value)))
               (own () (loop for text in texts
                             collect (list text (or (pop images) -1)))))
          (case (cell-style control row column)
            (19 (append (mapcar (lambda (name) (list name -1)) *arrow-names*)
                        (own)))
            (20 (let ((image (grid-cell-image (need-cell row column))))
                  (append (pairs *colour-items*)
                          (when (< 7 image 256)
                            (list (list (format nil "Color ~D" image) image)))
                          (own))))
            (21 (names (table-names :style)))
            ;; clautolisp knows no plotter
            (24 '())
            (25 (names (font-names)))
            (26 (mapcar (lambda (name) (list name -1))
                        (folder-list (grid-cell-text-or-empty
                                      (nth-cell row column)))))
            (27 (loop for (name value) in (names (table-names :layer))
                      collect (list name value (layer-state name))))
            (28 (names (table-names :dimstyle)))
            (32 (append (pairs *lineweight-items*) (own)))
            (33 (append (names (table-names :ltype)) (own)))
            (t (own))))))))

;;; Rows

(defun add-grid-row (control image texts index)
  "Put a row in CONTROL, at INDEX if it is not sorted, and return where it is; NIL
when INDEX is not a place."
  (when (<= 0 index)
    (let* ((rows (grid-rows (control-grid control)))
           (index (sorted-place control (or (first texts) "") index rows
                                (lambda (row)
                                  (grid-cell-text-or-empty (nth-cell row 0)))))
           (row (make-grid-row)))
      (setf (grid-cell-image (own-cell row 0)) image)
      (put-grid-rows control (append (subseq rows 0 index) (list row)
                                     (nthcdr index rows)))
      (loop for text in texts
            for column from 0
            do (if (= column 0)
                   (setf (grid-cell-text (nth-cell row 0)) text)
                   (put-cell-text control row column text)))
      index)))

(defun row-count (control)
  (length (grid-rows (control-grid control))))

(defun take-image-and-texts ()
  "(IMAGE TEXT...): an image if it is given, the text of the first column, those of
the others."
  (call-with-optional-list
   (lambda ()
     (let* ((image (take-optional-integer -1))
            (text (take-string)))
       (list* image text (and *arguments* (take-strings)))))))

(define-list-function (control :grid) "AddRow"
  (destructuring-bind (image &rest texts) (take-image-and-texts)
    (no-more-arguments)
    (add-grid-row control image texts (row-count control))))

(define-list-function (control :grid) "InsertRow"
  (let ((index (take-integer)))
    (destructuring-bind (image &rest texts) (take-image-and-texts)
      (no-more-arguments)
      (true-value (add-grid-row control image texts index)))))

(defun take-split-text ()
  "The parts of a text, between tabs or the characters that come next."
  (let ((text (take-string)))
    (split-text text (if *arguments* (take-string) (string #\Tab)))))

(define-list-function (control :grid) "AddString"
  (let ((texts (take-split-text)))
    (no-more-arguments)
    (add-grid-row control -1 texts (row-count control))))

(define-list-function (control :grid) "InsertString"
  (let* ((index (take-integer))
         (texts (take-split-text)))
    (no-more-arguments)
    (true-value (add-grid-row control -1 texts index))))

(defun delete-grid-rows (control)
  (put-grid-rows control '())
  (go-to-cell control -1 -1))

(define-list-function (control :grid) "Clear"
  (no-more-arguments)
  (delete-grid-rows control)
  (autolisp-true-symbol))

(define-list-function (control :grid) "FillList"
  (let ((rows (take-table)))
    (no-more-arguments)
    (delete-grid-rows control)
    (flet ((row (cells)
             (make-grid-row :owned (length cells)
                            :cells (loop for cell in cells
                                         collect (make-grid-cell
                                                  :text (cell-text cell)
                                                  :image (cell-image cell))))))
      (let ((new (mapcar (lambda (row) (row (row-cells row))) rows)))
        (put-grid-rows
         control
         (case (control-value control "Sorting")
           (1 (stable-sort new #'string-greaterp :key #'first-text))
           (2 (stable-sort new #'string-lessp :key #'first-text))
           (t new)))))
    (autolisp-true-symbol)))

(defun first-text (row)
  (grid-cell-text-or-empty (nth-cell row 0)))

(define-list-function (control :grid) "DeleteRow"
  (let ((index (take-integer)))
    (no-more-arguments)
    (when (nth-row control index)
      (let ((rows (grid-rows (control-grid control))))
        (put-grid-rows control (append (subseq rows 0 index)
                                       (nthcdr (1+ index) rows))))
      ;; the current cell does not follow its row
      (when (= index (first (grid-current (control-grid control))))
        (go-to-cell control -1 -1))
      (autolisp-true-symbol))))

(define-list-function (control :grid) "GetRowCount"
  (no-more-arguments)
  (row-count control))

(define-list-function (control :grid) "GetRowCells"
  (let ((row (nth-row control (take-integer))))
    (no-more-arguments)
    (loop for column below (grid-column-count control)
          collect (make-autolisp-string
                   (grid-cell-text-or-empty (nth-cell row column))))))

(define-list-function (control :grid) "GetColumnCells"
  (let ((column (take-integer)))
    (no-more-arguments)
    (loop for row in (grid-rows (control-grid control))
          collect (make-autolisp-string
                   (grid-cell-text-or-empty (nth-cell row column))))))

(define-list-function (control :grid) "GetRowData"
  (let ((row (nth-row control (take-integer))))
    (no-more-arguments)
    (if row (to-autolisp (grid-row-data row)) 0)))

(define-list-function (control :grid) "SetRowData"
  (let* ((row (nth-row control (take-integer)))
         (data (take-data)))
    (no-more-arguments)
    (when row
      (setf (grid-row-data row) data)
      (autolisp-true-symbol))))

;;; Cells

(define-list-function (control :grid) "GetCellText"
  (let* ((row (nth-row control (take-integer)))
         (column (take-optional-integer 0)))
    (no-more-arguments)
    (make-autolisp-string (grid-cell-text-or-empty (nth-cell row column)))))

(define-list-function (control :grid) "SetCellText"
  (let* ((row (nth-row control (take-integer)))
         (column (take-integer))
         (text (take-string)))
    (no-more-arguments)
    (when (and row (<= 0 column))
      (put-cell-text control row column text)
      (autolisp-true-symbol))))

(define-list-function (control :grid) "GetCellStyle"
  (let* ((row (nth-row control (take-integer)))
         (cell (nth-cell row (take-integer))))
    (no-more-arguments)
    (if cell (grid-cell-style cell) -1)))

(defun change-case (style text)
  "TEXT as a cell of STYLE has it."
  (case style
    ((10 40) (string-upcase text))
    ((11 41) (string-downcase text))
    (t text)))

(define-list-function (control :grid) "SetCellStyle"
  (let* ((row (nth-row control (take-integer)))
         (column (take-integer))
         (style (take-integer))
         (image (take-optional-integer -1))
         (other (take-optional-integer -1))
         (item (if *arguments* (take-string) "")))
    (no-more-arguments)
    (unless (<= -1 style 43)
      (argument-error "a number from -1 to 43 is expected"))
    (when (and row (<= 0 column))
      (let ((cell (own-cell row column)))
        (setf (grid-cell-style cell) style
              (grid-cell-image cell) image
              (grid-cell-other cell) other
              (grid-cell-items cell) (if (string= item "") '() (list item))
              (grid-cell-item-images cell) '())
        (case style
          ((1 2 3) (setf (grid-cell-state cell)
                         (1+ (toggle-image control row column nil))))
          ((10 11 40 41)
           (setf (grid-cell-text cell)
                 (change-case style (grid-cell-text cell))))))
      (touch-cell control row column))
    (autolisp-true-symbol)))

(define-list-function (control :grid) "GetCellImages"
  (let* ((row (nth-row control (take-integer)))
         (cell (nth-cell row (take-optional-integer 0))))
    (no-more-arguments)
    (if cell
        (list (grid-cell-image cell) (grid-cell-other cell))
        (list -1 -1))))

(define-list-function (control :grid) "SetCellImages"
  (let* ((row (nth-row control (take-integer)))
         (column (take-integer))
         (image (take-integer))
         (other (take-optional-integer -2)))
    (no-more-arguments)
    (when (and row (<= 0 column))
      (let ((cell (own-cell row column)))
        (setf (grid-cell-image cell) image)
        (when (<= -1 other) (setf (grid-cell-other cell) other)))
      (touch-cell control row column))
    (autolisp-true-symbol)))

(define-list-function (control :grid) "GetCellCheckState"
  (let* ((row (nth-row control (take-integer)))
         (column (take-integer)))
    (no-more-arguments)
    (if (and row (<= 0 column) (cell-checked-p control row column)) 1 0)))

(define-list-function (control :grid) "SetCellCheckState"
  (let* ((row (nth-row control (take-integer)))
         (column (take-integer))
         (state (take-integer)))
    (no-more-arguments)
    (when (and row (<= 0 column))
      (check-cell control row column (plusp state))
      (autolisp-true-symbol))))

;; The list of the cell, not that of its column.
(define-list-function (control :grid) "GetCellDropList"
  (let* ((row (nth-row control (take-integer)))
         (cell (nth-cell row (take-integer))))
    (no-more-arguments)
    (list (and cell (mapcar #'make-autolisp-string (grid-cell-items cell)))
          (and cell (copy-list (grid-cell-item-images cell))))))

(define-list-function (control :grid) "SetCellDropList"
  (let* ((row (nth-row control (take-integer)))
         (column (take-integer))
         (texts (take-strings))
         (images (and *arguments* (take-integers))))
    (no-more-arguments)
    (when (and row (<= 0 column))
      (let ((cell (own-cell row column))
            (style (cell-style control row column)))
        (setf (grid-cell-items cell)
              (mapcar (lambda (text) (change-case style text)) texts)
              (grid-cell-item-images cell) images)))
    (autolisp-true-symbol)))

;;; The current cell

(define-list-function (control :grid) "GetCurCell"
  (no-more-arguments)
  (copy-list (grid-current (control-grid control))))

(define-list-function (control :grid) "SetCurCell"
  (let* ((row (take-integer))
         (column (take-optional-integer -1)))
    (no-more-arguments)
    (go-to-cell control row column)
    (autolisp-true-symbol)))

(define-list-function (control :grid) "StartCellEdit"
  (let ((row (take-optional-integer -1))
        (column (take-optional-integer -1)))
    (no-more-arguments)
    (destructuring-bind (current-row current-column)
        (grid-current (control-grid control))
      (go-to-cell control
                  (if (minusp row) current-row row)
                  (if (minusp column) current-column column)))
    (when (form-number (control-form control)) ; its handler can close the form
      (ask-renderer control "Grid-StartCellEdit" '()))
    (autolisp-true-symbol)))

;; This keeps what the user has typed.
(define-list-function (control :grid) "CancelCellEdit"
  (no-more-arguments)
  (ask-renderer control "Grid-CancelCellEdit" '())
  (autolisp-true-symbol))

;;; Sorting

(defun sort-grid (control before key)
  "Sort the rows with BEFORE on what KEY returns for the cell, or NIL, in the
column that comes next; the other way round if the flag after it is nil."
  (let ((column (take-integer))
        (upwards (take-optional-flag t)))
    (no-more-arguments)
    (when (nth-grid-column control column)
      (put-grid-rows
       control
       (mapcar #'cdr
               (stable-sort
                (loop for row in (grid-rows (control-grid control))
                      collect (cons (funcall key (nth-cell row column)) row))
                (if upwards before (lambda (a b) (funcall before b a)))
                :key #'car)))
      (autolisp-true-symbol))))

(define-list-function (control :grid) "SortTextCells"
  (sort-grid control (lambda (a b) (and (string< a b) t))
             #'grid-cell-text-or-empty))

;; What is checked counts before the image, and the image before the number.
(define-list-function (control :grid) "SortNumericCells"
  (sort-grid control
             (lambda (a b)
               (loop for x in a
                     for y in b
                     unless (= x y) return (< x y)))
             (lambda (cell)
               (if cell
                   (list (grid-cell-state cell) (grid-cell-image cell)
                         (leading-integer (grid-cell-text cell)))
                   (list 0 -1 0)))))

;;; Columns

(defparameter *column-properties*
  '(("ColumnCaptionList" "") ("ColumnAlignmentList" 0) ("ColumnWidthList" -1)
    ("ColumnImageList" -1) ("ColumnStyleList" 0) ("ColumnDefaultImageList" -1)
    ("ColumnAlternateImageList" -1) ("ColumnListItems" ()) ("ColumnListImages" ()))
  "The properties that have an item for each column, and that of a new one.")

(defun change-nth (control name index value)
  "Give the item INDEX of the property NAME, a list, a VALUE, if there is one."
  (let ((list (control-value control name)))
    (when (< index (length list))
      (let ((new (copy-list list)))
        (setf (nth index new) value)
        (note-value control name new)))))

(defun insert-grid-column (control index column)
  "Put COLUMN in CONTROL at INDEX, or at the end when there are fewer."
  (let* ((columns (grid-columns (control-grid control)))
         (index (min index (length columns))))
    (flet ((with (new list)
             (append (subseq list 0 index) (list new) (nthcdr index list))))
      (loop for (name value) in *column-properties*
            for list = (control-value control name)
            when (<= index (length list))
              do (note-value control name
                             (with (cond ((string= name "ColumnCaptionList")
                                          (column-caption column))
                                         ((string= name "ColumnAlignmentList")
                                          (column-justification column))
                                         ((string= name "ColumnWidthList")
                                          ;; -1 until the renderer measures it
                                          (or (column-width column) -1))
                                         ((string= name "ColumnImageList")
                                          (column-image column))
                                         (t value))
                                   list)))
      (dolist (row (grid-rows (control-grid control)))
        (when (plusp index) (need-cell row (1- index)))
        ;; not of the style of the column, but of none
        (setf (grid-row-cells row) (with (make-grid-cell :style 0)
                                         (grid-row-cells row))
              (grid-row-owned row) (1+ (max index (grid-row-owned row)))))
      (put-grid-columns control (with column columns)))))

(define-list-function (control :grid) "AddColumns"
  (let ((new (take-columns)))
    (no-more-arguments)
    (dolist (column new (autolisp-true-symbol))
      (insert-grid-column control (grid-column-count control) column))))

(define-list-function (control :grid) "InsertColumn"
  (let* ((index (take-integer))
         (column (call-with-optional-list #'take-column)))
    (no-more-arguments)
    (when (<= 0 index)
      (insert-grid-column control index column)
      (autolisp-true-symbol))))

(define-list-function (control :grid) "DeleteColumn"
  (let ((index (take-integer)))
    (no-more-arguments)
    (when (nth-grid-column control index)
      (flet ((without (list)
               (if (< index (length list))
                   (append (subseq list 0 index) (nthcdr (1+ index) list))
                   list)))
        (loop for (name) in *column-properties*
              for list = (control-value control name)
              when list
                do (note-value control name (without list)))
        (dolist (row (grid-rows (control-grid control)))
          (setf (grid-row-cells row) (without (grid-row-cells row)))
          (when (< index (grid-row-owned row)) (decf (grid-row-owned row))))
        (put-grid-columns control
                          (without (grid-columns (control-grid control)))))
      (when (= index (second (grid-current (control-grid control))))
        (go-to-cell control -1 -1))
      (autolisp-true-symbol))))

(define-list-function (control :grid) "GetColumnCount"
  (no-more-arguments)
  (grid-column-count control))

;; These three change what is shown, not the properties.
(macrolet
    ((define-changing (name reader take)
       `(define-list-function (control :grid) ,name
          (let* ((column (nth-grid-column control (take-integer)))
                 (value ,take))
            (no-more-arguments)
            (when column
              (setf (,reader column) value)
              (changed-later control "Columns")
              (autolisp-true-symbol))))))
  (define-changing "SetColumnWidth" column-width (take-integer))
  (define-changing "SetColumnCaption" column-caption (take-string))
  (define-changing "SetColumnImage" column-image (take-integer)))

(define-list-function (control :grid) "GetColumnCaption"
  (let ((column (nth-grid-column control (take-integer))))
    (no-more-arguments)
    (and column (make-autolisp-string (column-caption column)))))

(define-list-function (control :grid) "GetColumnImage"
  (let ((column (nth-grid-column control (take-integer))))
    (no-more-arguments)
    (and column (column-image column))))

;;; What only the renderer knows

(define-asking-function :grid "GetColumnWidth" (list (take-integer)))
(define-asking-function :grid "CalcColumnWidth" (list (take-string)))
(define-asking-function :grid "HitPointTest" (list (take-integer) (take-integer)))
