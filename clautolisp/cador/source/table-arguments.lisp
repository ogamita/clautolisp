;;;; table-arguments.lisp -- what the methods of tables make of their arguments: an index given as a real or as a text, a cell that
;;;; is not there, the masks of the lines.
;;;;
;;;; Measured by probes/sunset/probe-odd-method-arguments-10.lsp, -11.lsp and -12.lsp on AutoCAD 2022 and BricsCAD V25.

(in-package #:clautolisp.cador)

;;; --- The arguments ---------------------------------------------------------------------------------------------------------

(defun %method-number (value)
  "The number that VALUE is for a method, or NIL: :VLAX-TRUE is -1, and a text may be one."
  (let ((plain (%com-plain value)))
    (cond ((realp plain) plain)
          ((stringp plain) (%parse-real-text (string-trim " " plain)))
          ((%com-true-p plain) -1)
          ((%com-symbol-named-p plain ":VLAX-FALSE") 0))))

(defun %method-integer (value method)
  (let ((number (%method-number value)))
    (if (and number (< (abs number) 2147483648)) (round number) (%index-error method value))))

(defun %method-truth (value method)
  (let ((plain (%com-plain value)))
    (cond ((and (stringp plain) (string-equal plain "true")) t)
          ((and (stringp plain) (string-equal plain "false")) nil)
          ((%method-number value) (/= 0 (%method-number value)))
          (t (%invalid-argument method "boolean")))))

(defun %method-text (value)
  "VALUE as a text; itself when it is none."
  (let ((plain (%com-plain value)))
    (cond ((integerp plain) (format nil "~D" plain))
          ((realp plain) (let ((text (format nil "~F" plain))) (string-right-trim "." (string-right-trim "0" text))))
          ((or (%com-true-p plain) (%com-symbol-named-p plain ":VLAX-FALSE"))
           (let ((true (%com-true-p plain)))
             (%table-divergence "a boolean for a text" "-1 or 0" "True or False")
             (if (%bricscad-p) (if true "True" "False") (if true "-1" "0"))))
          (t value))))

(defparameter *table-argument-kinds*
  '(("MergeCells" :index :index :index :index) ("UnmergeCells" :index :index :index :index) ("SetSubSelection" :index :index :index :index)
    ("GetTextRotation" :row :column) ("GetAutoScale" :row :column) ("GetCellType" :row :column) ("GetCellState" :row :column)
    ("GetCellValue" :row :column) ("GetCellStyle" :row :column) ("GetCellFormat" :row :column) ("GetAttachmentPoint" :row :column)
    ("GetBlockScale" :row :column) ("GetBlockRotation" :row :column) ("IsContentEditable" :row :column) ("IsFormatEditable" :row :column)
    ("GetContentLayout" :row :column) ("GetCellBackgroundColorNone" :row :column) ("GetCellTextStyle" :row :column)
    ("IsMergeAllEnabled" :row :column) ("IsEmpty" :row :column) ("GetFieldId" :row :column) ("DeleteCellContent" :row :column)
    ("RemoveAllOverrides" :row :column)
    ("GetRowType" :row) ("GetMinimumRowHeight" :row) ("GetMinimumColumnWidth" :column) ("GetColumnName" :column) ("GetBreakHeight" :index)
    ("GetTextString" :row :column :index) ("GetHasFormula" :row :column :index) ("GetFormula" :row :column :index)
    ("GetAutoScale2" :row :column :index) ("GetFieldId2" :row :column :index) ("GetDataFormat" :row :column :index)
    ("GetTextHeight2" :row :column :index) ("GetRotation" :row :column :index) ("GetScale" :row :column :index) ("GetOverride" :row :column :index)
    ("GetGridLineWeight2" :row :column :line) ("GetGridVisibility2" :row :column :line) ("GetGridLineStyle" :row :column :line)
    ("GetGridDoubleLineSpacing" :row :column :line) ("GetMargin" :row :column :line) ("GetCellGridVisibility" :row :column :line)
    ("GetCellGridLineWeight" :row :column :line)
    ("SetTextRotation" :row :column :index) ("SetAutoScale" :row :column :truth) ("SetCellState" :row :column :index)
    ("SetCellType" :row :column :index) ("SetCellStyle" :row :column :text) ("SetCellFormat" :row :column :text)
    ("SetCellDataType" :row :column :index :index) ("SetColumnName" :column :text) ("SetBreakHeight" :index :number)
    ("SetBackgroundColorNone" :index :truth) ("SetCellBackgroundColorNone" :row :column :truth) ("SetGridVisibility" :index :index :truth)
    ("GetGridVisibility" :index :index)
    ("InsertRowsAndInherit" :index :index :index) ("InsertColumnsAndInherit" :index :index :index)
    ("SetTextString" :row :column :index :text) ("SetCellValueFromText" :row :column :text :index) ("SetFormula" :row :column :index :text)
    ("CreateContent" :row :column :index) ("MoveContent" :row :column :index :index) ("SetAutoScale2" :row :column :index :truth)
    ("SetContentLayout" :row :column :index) ("SetMargin" :row :column :line :number) ("SetGridLineWeight2" :row :column :line :index)
    ("SetGridVisibility2" :row :column :line :truth) ("SetGridLineStyle" :row :column :index :index)
    ("SetGridDoubleLineSpacing" :row :column :index :number) ("SetOverride" :row :column :index :index) ("EnableMergeAll" :row :column :truth)
    ("SetTextHeight2" :row :column :index :number) ("ClearTableStyleOverrides" :index) ("RecomputeTableBlock" :truth))
  "Method of a table -> what its arguments are: a place, another number, a line, a truth, a text.")

(defun %table-argument (value kind method)
  (case kind
    ((:row :column :index :line) (%method-integer value method))
    (:number (or (let ((number (%method-number value))) (and number (%num number))) (%invalid-argument method "number")))
    (:truth (%vlax-boolean (%method-truth value method)))
    (:text (%method-text value))
    (t value)))

;;; --- A cell that is not there ----------------------------------------------------------------------------------------------

(defparameter *answers-without-a-cell*
  '(("GetTextRotation" 0 -1 0 :error) ("GetAutoScale" :false :false :false :false) ("GetCellState" 0 0 0 0)
    ("GetCellValue" :empty :empty :empty :empty) ("GetCellStyle" :of-row "" :of-row "") ("GetAttachmentPoint" :place :place :error :error)
    ("GetBlockScale" 1.0d0 1.0d0 1.0d0 :error) ("GetBlockRotation" 0.0d0 0.0d0 0.0d0 :error)
    ("IsContentEditable" :false :false :false :false) ("IsFormatEditable" :true :false :false :false)
    ("GetRowType" 1 1 1 1) ("GetMinimumRowHeight" :height :height :height :height) ("GetMinimumColumnWidth" :first :width :width :width)
    ("GetColumnName" "" "" "" "") ("GetHasFormula" :false :false :false :false) ("GetFormula" "" "" :error :error)
    ("GetAutoScale2" :false :false :false :false) ("GetFieldId" 0 0 0 0) ("GetFieldId2" 0 0 0 0)
    ("GetRotation" 0.0d0 0.0d0 0.0d0 :error) ("GetScale" 1.0d0 1.0d0 1.0d0 :error) ("GetOverride" 0 0 0 0)
    ("GetContentLayout" 1 1 1 1) ("GetCellBackgroundColorNone" :true :true :true :error) ("GetCellTextStyle" :of-row "" :of-row "")
    ("IsMergeAllEnabled" :false :false :error :error) ("IsEmpty" :true :true :error :error)
    ("GetGridLineWeight2" -2 -2 -2 :error) ("GetGridVisibility2" :false :false :true :error) ("GetGridLineStyle" 1 1 1 :error)
    ("GetGridDoubleLineSpacing" -2.0d0 -2.0d0 0.045d0 :error) ("GetMargin" 0.06d0 0.06d0 :margin :error)
    ("GetCellGridVisibility" :true :true :false :error) ("GetCellGridLineWeight" -2 -2 -2 :error)
    ("SetCellStyle" nil :call nil :call) ("SetContentLayout" nil :error :error :error) ("SetColumnName" :error :error nil nil)
    ("RemoveAllOverrides" nil :error nil nil))
  "Method -> its answers on AutoCAD for a row or a column less than 0 and for one beyond the table, and the two on BricsCAD.")

(defun %answer-of-the-row (host entity method row)
  "What a method gives for the column -1 of ROW."
  (let ((table (%entity-table entity)))
    (cond ((not (< -1 row (length (table-heights table)))) "")
          ((string= method "GetCellStyle")
           (ecase (%row-type host table row) (:title "_TITLE") (:header "_HEADER") (:data "_DATA")))
          (t (%com-string (%cell-value host table row (%nth-cell table row 0) :text-style))))))

(defun %answer-without-a-cell (host entity method answer row function)
  "The ANSWER of METHOD, one of *ANSWERS-WITHOUT-A-CELL*."
  (flet ((margin (name) (%num (%table-value host (%entity-table entity) name))))
    (case answer
      (:error (%index-error method row))
      (:true (%vlax-boolean t))
      (:false (%vlax-boolean nil))
      (:empty (%com-variant :empty nil))
      (:place (%point-variant (%group (entity-handle-data entity) 10)))
      (:of-row (%al-string (%answer-of-the-row host entity method row)))
      ;; the height of the texts is 0.18
      (:height (+ 0.24d0 (* 2 (if (%bricscad-p) (margin :vertical-margin) 0.06d0))))
      (:width (+ 0.18d0 (* 2 (if (%bricscad-p) (margin :horizontal-margin) 0.06d0))))
      (:margin (margin :vertical-margin))
      (:first (funcall function host entity 0))
      (t (if (stringp answer) (%al-string answer) answer)))))

(defun %outside-the-table (entity kinds arguments)
  ":BEFORE for a row or a column less than 0, :BEYOND for one that is too great, or NIL; and the row."
  (let* ((table (%entity-table entity)) (beyond nil) (before nil) (place 0))
    (loop for value in arguments for kind in kinds
          do (when (eq kind :row) (setf place value))
             (when (member kind '(:row :column))
               (cond ((minusp value) (setf before t))
                     ((<= (length (if (eq kind :row) (table-heights table) (table-widths table))) value) (setf beyond t)))))
    (values (cond (beyond :beyond) (before :before)) place)))

(defun %fresh-cell-p (entity row column)
  "True for a cell that never had a content."
  (let ((cell (%cell-or-nil entity row column)))
    (and cell (null (cell-block cell)) (string= "" (%cell-text cell))
         (eql 3 (%group (cell-value cell) 93)) (eql 0 (%group (cell-value cell) 90 0))
         (null (%further-contents entity row column)) (not (%table-note entity (list :content row column))))))

;;; --- The lines and the margins ---------------------------------------------------------------------------------------------

(defun %lines-of-mask (method mask)
  "The lines that the writer METHOD gives its value, for MASK."
  (let ((bits (if (string= method "SetMargin") '(1 2 4 8 16 32) '(1 4 8 32))))
    (or (loop for bit in bits when (logtest bit mask) collect bit)
        (progn
          (unless (eql 0 mask) (%table-divergence (format nil "~A of no line" method) "the margin of the top, or nothing" "nothing is done"))
          (and (string= method "SetMargin") (not (%bricscad-p)) (/= 0 mask) (not (logtest 63 mask)) (list 1))))))

(defun %answer-for-line (host entity method mask)
  "(values ANSWER T) of the reader METHOD for a MASK that is not that of a line."
  (flet ((known-p (&rest masks) (member mask masks))
         (answer (autocad bricscad)
           (%table-divergence (format nil "~A of no line, or of several" method) "the value of one" "an error, or the other value")
           (let ((answer (if (%bricscad-p) bricscad autocad)))
             (return-from %answer-for-line (values (%answer-without-a-cell host entity method answer 0 nil) t)))))
    (cond ((string= method "GetMargin") (unless (known-p 1 2 4 8 16 32) (answer :margin 0.0d0)))
          ((string= method "GetCellGridVisibility") (unless (known-p 1 2 4 8) (answer (if (logtest 15 mask) :call :true) :error)))
          ((string= method "GetCellGridLineWeight") (unless (known-p 1 2 4 8) (answer (if (logtest 15 mask) :call -2) :error)))
          ((string= method "GetGridLineStyle") (unless (known-p 1 4 8 32) (answer 1 (if (known-p 2 16) 1 :error))))
          ;; the lines between the cells
          ((not (known-p 2 16)) nil)
          ((string= method "GetGridLineWeight2") (answer -2 -2))
          ((string= method "GetGridVisibility2") (answer :false :true))
          ((string= method "GetGridDoubleLineSpacing") (answer -2.0d0 0.045d0)))
    (values nil nil)))

;;; --- The methods -----------------------------------------------------------------------------------------------------------

(defun %with-table-arguments (method kinds function)
  "FUNCTION, called with its arguments made what KINDS says, for the cells that are there."
  (let ((answers (rest (assoc method *answers-without-a-cell* :test #'string=))))
    (lambda (host entity &rest arguments)
     (block method
      (let ((arguments (loop for value in arguments for kind in kinds collect (%table-argument value kind method)))
            (line (position :line kinds)))
        (flet ((run (&optional (arguments arguments)) (apply function host entity arguments)))
          (multiple-value-bind (outside row) (%outside-the-table entity kinds arguments)
            (when (and outside answers)
              (destructuring-bind (before beyond bricscad-before bricscad-beyond) answers
                (unless (and (equal before bricscad-before) (equal beyond bricscad-beyond))
                  (%table-divergence (format nil "~A of a cell that is not there" method) "a default" "a default, or an error"))
                (let ((answer (if (%bricscad-p)
                                  (if (eq outside :before) bricscad-before bricscad-beyond)
                                  (if (eq outside :before) before beyond))))
                  (unless (eq answer :call)
                    (return-from method (%answer-without-a-cell host entity method answer row function)))))))
          (when (and (string= method "GetFormula") (%bricscad-p) (%fresh-cell-p entity (first arguments) (second arguments)))
            (%index-error method (first arguments)))
          (cond ((and (string= method "SetBackgroundColorNone") (%bricscad-p) (%com-symbol-named-p (second arguments) ":VLAX-FALSE"))
                 (%table-divergence "SetBackgroundColorNone with false" "the rows have a ground" "nothing is done"))
                ((string= method "GetGridVisibility")
                 (%table-divergence method "true for a line that is shown" "true for a hidden line")
                 (let ((shown (run))) (if (%bricscad-p) (%vlax-boolean (not (%com-symbol-named-p shown ":VLAX-TRUE"))) shown)))
                ((string= method "SetGridVisibility")
                 (destructuring-bind (lines types value) arguments
                   (if (and (%bricscad-p) (or (eql 0 lines) (eql 0 types)))
                       (%table-divergence "SetGridVisibility of no line or no rows" "an error" "nothing is done")
                       (run (list (if (eql -1 lines) 63 lines) types value)))))
                ((null line) (run))
                ((char= #\S (char method 0))
                 (dolist (bit (%lines-of-mask method (nth line arguments)))
                   (run (append (subseq arguments 0 line) (list bit) (nthcdr (1+ line) arguments)))))
                (t (multiple-value-bind (answer there) (%answer-for-line host entity method (nth line arguments))
                     (if (and there (not (eq answer :call))) answer (run)))))))))))

(setf *entity-part-methods*
      (loop for (name count function . classes) in *entity-part-methods*
            for kinds = (rest (assoc name *table-argument-kinds* :test #'string=))
            append (if (and kinds (member :acad_table classes))
                       (append (list (list name count (%with-table-arguments name kinds function) :acad_table))
                               (and (remove :acad_table classes) (list (list* name count function (remove :acad_table classes)))))
                       (list (list* name count function classes)))))
