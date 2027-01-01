;;;; table-contents.lisp -- what the cells of a table hold besides plain texts: blocks, formats and types of values.
;;;;
;;;; Measured by probes/sunset/probe-table-contents.lsp and probe-table-contents-2.lsp on AutoCAD 2022, BricsCAD V27 and V25.

(in-package #:clautolisp.cador)

;;; --- The block of a cell ---------------------------------------------------------------------------------------------

(defun %cell-block-name (host cell) (%record-name-of-handle host :block-record (%group (cell-block cell) 340)))
(defun %cell-block-scale (cell) (%num (%group (cell-block cell) 144 1.0d0)))
(defun %put-block-scale (cell scale) (setf (cell-block cell) (%put-group (cell-block cell) 144 scale)))
(defun %fitted-block-p (cell) (eql 1 (%group (cell-look cell) 174)))

(defun %cell-attributes (cell)
  "(HANDLE . PAIR) of each attribute of the block of CELL: its ATTDEF, and the group of its text."
  (loop for (pair text) on (cell-block cell)
        when (eql 331 (car pair)) collect (cons (cdr pair) text)))

(defun %cell-attribute-groups (host cell insert)
  "The groups of the attributes of the block of CELL when it is as the groups INSERT say."
  (let* ((name (%group insert 2)) (base (%block-base host name)))
    (loop for (handle . text) in (%cell-attributes cell)
          for attdef = (cador-find-entity-by-handle host handle)
          when attdef
            collect (%attribute-of-definition attdef (cdr text) insert base))))

(defun %insert-groups (name point scale angle)
  (list (cons 2 name) (cons 10 point) (cons 41 scale) (cons 42 scale) (cons 43 scale) (cons 50 angle)))

(defun %cell-block-sides (host cell)
  "(LEFT RIGHT LOW HIGH) of the block of CELL and its attributes, turned as they are, at the scale 1, from the base point."
  (let ((name (%cell-block-name host cell)))
    (if (null name)
        (list 0.0d0 0.0d0 0.0d0 0.0d0)
        (destructuring-bind (left right low high) (%block-sides host name)
          (dolist (groups (%cell-attribute-groups host cell (%insert-groups name (list 0.0d0 0.0d0 0.0d0) 1.0d0 0.0d0)))
            (dolist (corner (%text-corners (make-entity-handle :id "0" :kind :attrib :data groups)))
              (setf left (min left (first corner)) right (max right (first corner))
                    low (min low (second corner)) high (max high (second corner)))))
          (let* ((angle (%text-rotation cell)) (c (cos angle)) (s (sin angle))
                 (corners (loop for x in (list left right)
                                append (loop for y in (list low high) collect (list (- (* c x) (* s y)) (+ (* s x) (* c y))))))
                 (xs (mapcar #'first corners)) (ys (mapcar #'second corners)))
            (list (reduce #'min xs) (reduce #'max xs) (reduce #'min ys) (reduce #'max ys)))))))

(defun %drawn-block-scale (cell)
  "A block is not drawn with the scale 0 nor one below."
  (let ((scale (%cell-block-scale cell))) (if (plusp scale) scale 1.0d0)))

(defun %block-cell-height (host cell)
  (destructuring-bind (left right low high) (%cell-block-sides host cell)
    (declare (ignore left right))
    (* (%drawn-block-scale cell) (- high low))))

(defun %room-in-cell (host table row column)
  "(values LEFT BOTTOM RIGHT TOP) of the cell without its margins."
  (let ((dx (%table-value host table :horizontal-margin)) (dy (%table-value host table :vertical-margin)))
    (multiple-value-bind (left bottom right top) (%cell-box host table row column)
      (values (+ left dx) (+ bottom dy) (- right dx) (- top dy)))))

(defun %fit-cell-blocks (host table)
  "Give the blocks that are fitted the scale at which they fill their cells."
  (loop for row in (table-rows table) for r from 0
        do (loop for cell in row for c from 0
                 when (and (cell-block cell) (%fitted-block-p cell) (eql 0 (%group (cell-look cell) 173 0)))
                   do (destructuring-bind (x0 x1 y0 y1) (%cell-block-sides host cell)
                        (multiple-value-bind (left bottom right top) (%room-in-cell host table r c)
                          (let ((ratios (append (and (< 1d-9 (- x1 x0)) (list (/ (- right left) (- x1 x0))))
                                                (and (< 1d-9 (- y1 y0)) (list (/ (- top bottom) (- y1 y0)))))))
                            (when ratios (%put-block-scale cell (reduce #'min ratios)))))))))

(defun %cell-insert-parts (host table row column cell common)
  "The groups of the INSERT that shows the block of CELL, and of its attributes. COMMON: its layer and colour."
  (let ((name (%cell-block-name host cell)) (scale (%drawn-block-scale cell)) (angle (%text-rotation cell))
        (alignment (%cell-value host table row cell :alignment)))
    (when name
      (multiple-value-bind (left bottom right top) (%room-in-cell host table row column)
        (destructuring-bind (x0 x1 y0 y1) (mapcar (lambda (side) (* scale side)) (%cell-block-sides host cell))
          (flet ((place (low high part) (+ low (* 1/2 part (- high low)))))
            (let* ((across (mod (1- alignment) 3)) (down (min 2 (floor (1- alignment) 3)))
                   (point (list (place (- left x0) (- right x1) across) (place (- top y1) (- bottom y0) down) 0.0d0))
                   (insert (%insert-groups name point scale angle))
                   (attributes (%cell-attribute-groups host cell insert)))
              (cons (append (list (cons 0 "INSERT") (cons 100 "AcDbEntity")) common (list (cons 100 "AcDbBlockReference"))
                            (and attributes (list (cons 66 1))) insert
                            (list (cons 70 0) (cons 71 0) (cons 44 0.0d0) (cons 45 0.0d0) (cons 210 (list 0.0d0 0.0d0 1.0d0))))
                    (and attributes
                         (append attributes (list (append (list (cons 0 "SEQEND") (cons 100 "AcDbEntity")) common))))))))))))

;;; --- The texts of numbers in a format --------------------------------------------------------------------------------

(defun %format-parts (format)
  "((KEY . TEXT)...) of the codes of FORMAT: %pr2 is (\"pr\" . \"2\"), %ps[a,b] is (\"ps\" . \"a,b\")."
  (loop with start = 0
        for at = (position #\% format :start start)
        while (and at (< (+ at 2) (length format)))
        collect (let* ((key (subseq format (1+ at) (+ at 3))) (from (+ at 3))
                       (digits (or (position-if-not #'digit-char-p format :start from) (length format)))
                       ;; %ct8[0.01] has both a number and a text
                       (end (and (< digits (length format)) (char= #\[ (char format digits)) (position #\] format :start digits))))
                  (setf start (if end (1+ end) digits))
                  (cons (string-downcase key) (if end (subseq format (1+ digits) end) (subseq format from digits))))))

(defun %format-character (text)
  "The character of a code such as 44, or of [\\,]."
  (cond ((string= text "") nil)
        ((every #'digit-char-p text) (code-char (parse-integer text)))
        (t (char text (1- (length text))))))

(defun %cell-decimal-text (value precision zeros decimal thousands)
  "VALUE with PRECISION decimals. ZEROS: 4 leaves out the zero before the point, 8 those at the end."
  (let* ((text (if (logtest 8 zeros) (%rounded-text value precision) (%fixed-text value precision)))
         (sign (if (char= #\- (char text 0)) "-" "")) (text (string-left-trim "-" text)) (point (position #\. text))
         (whole (subseq text 0 point)) (part (if point (subseq text (1+ point)) "")))
    (when (and (logtest 4 zeros) (string= whole "0") (string/= part "")) (setf whole ""))
    (when thousands
      (setf whole (format nil "~{~A~}" (loop for digit across whole for left downfrom (length whole)
                                             when (and (< left (length whole)) (zerop (mod left 3))) collect thousands
                                             collect digit))))
    (format nil "~A~A~:[~A~A~;~]" sign whole (string= part "") (or decimal #\.) part)))

(defun %formatted-number (host value format &key field)
  "The text of the number VALUE in FORMAT, codes as those of fields. FIELD: it is one of a field, not of a cell."
  (let ((parts (%format-parts format)))
    (labels ((part (key) (cdr (assoc key parts :test #'string=)))
             (number (key default) (or (parse-integer (or (part key) "") :junk-allowed t) default)))
      (let* ((unit (number "lu" nil)) (angle (number "au" nil)) (factor (part "ct"))
             (scale (or (and factor (%parse-real-text factor)) 1)) (value (%num (* scale value))))
        (when (and angle (not unit) (not field))
          (%table-divergence "a format of angles for a number" "it has no effect" "the number is an angle in radians")
          (unless (%bricscad-p) (setf angle nil)))
        (let* ((unit (if (eql unit 6) (%sysvar-value host "LUNITS" 2) unit))
               (text (cond (unit
                            (let ((precision (min 15 (number "pr" (%sysvar-value host "LUPREC" 4)))))
                              (or (and (/= unit 2) (<= 1 unit 5) (clautolisp.autolisp-host:linear-text value unit (min 8 precision)))
                                  (%cell-decimal-text value precision (number "zs" 0) (%format-character (or (part "ds") ""))
                                                 (%format-character (or (part "th") ""))))))
                           (angle
                            (clautolisp.autolisp-host:angular-text value (if (<= 0 angle 4) angle (%sysvar-value host "AUNITS" 0))
                                                                   (min 8 (number "pr" (%sysvar-value host "AUPREC" 0)))))
                           (t (%fixed-text value 6))))
               (around (or (part "ps") "")) (comma (position #\, around)))
          (concatenate 'string (subseq around 0 comma) text (if comma (subseq around (1+ comma)) "")))))))

;;; --- The values of the cells -----------------------------------------------------------------------------------------

(defun %cell-number (cell)
  "The number in CELL, or NIL."
  (let ((value (cell-value cell)))
    (if (%group value 344) (return-from %cell-number (funcall '%cell-field-number cell)))
    (case (%group value 90) (1 (%group value 91)) (2 (%group value 140)))))

(defun %check-number-fits (cell)
  "BricsCAD does not put a number in a cell that has a text or a block."
  (when (or (cell-block cell) (and (eql 4 (%group (cell-value cell) 90)) (string/= "" (%cell-text cell))))
    (%table-divergence "SetCellValue of a number in a cell with a text or a block" "the cell gets the number" "an error")
    (when (%bricscad-p) (%invalid-argument "SetCellValue" "value"))))

(defun %put-cell-format (host cell format)
  "Give the value of CELL FORMAT, and show it so."
  (let ((value (%cell-number cell)) (string (eql 4 (%group (cell-value cell) 90))))
    (when (and (or value string) (not (cell-block cell)))
      (setf (cell-value cell) (%put-group (cell-value cell) 93 4))
      (unless (floatp value)
        (%table-divergence "a format for a text or an integer" "it is not kept" "it is kept"))
      (when (or (floatp value) (%bricscad-p))
        (setf (cell-value cell) (%put-last-group (cell-value cell) 300 format)))
      (when (and value (or (floatp value) (%bricscad-p)))
        (setf (cell-value cell) (%put-group (cell-value cell) 302 (%formatted-number host value format)))))))

(defun %put-last-group (groups code value)
  "GROUPS with VALUE for the last one of CODE."
  (let ((old (assoc code (reverse groups)))) (substitute (cons code value) old groups :test #'eq)))

(defun %cell-get-format (host entity row column &optional content)
  (declare (ignore host content))
  (let* ((cell (%cell-or-nil entity row column)) (format (or (and cell (%com-string (%group (cell-value cell) 300))) "")))
    (%al-string (if (and cell (%bricscad-p) (string= format ""))
                    (funcall '%table-note entity (funcall '%cell-key :format-of-cell entity row column "GetCellFormat") "")
                    format))))

(defun %cell-set-format (host entity row column format)
  (let ((format (%string-argument format)))
    (if (or (%cell-or-nil entity row column) (%bricscad-p))
        (with-changed-table (table)
          (let ((cell (%cell-argument table row column "SetCellFormat")))
            (when (eql 0 (%group (cell-value cell) 90 0))
              (%table-divergence "SetCellFormat of an empty cell" "it is not kept" "it is kept")
              (when (%bricscad-p)
                (funcall '%put-table-note entity (funcall '%cell-key :format-of-cell entity row column "SetCellFormat") format)))
            (%put-cell-format host cell format)))
        (%table-divergence "SetCellFormat of a cell that is not there" "nothing is done" "an error"))
    nil))

(defun %cell-data-type (host entity row column)
  "The type and the unit of the value of a cell."
  (declare (ignore host))
  (%table-divergence "GetCellDataType" "the type and the unit" "an error")
  (when (%bricscad-p) (%automation-error "GetCellDataType: Error in arguments"))
  (let* ((value (cell-value (%cell-argument (%entity-table entity) row column "GetCellDataType"))) (type (%group value 90 0)))
    (list (if (eql type 0) 512 type) (%group value 94 0))))

(defun %converted-value (value type)
  "What VALUE, a number or a string, is as TYPE: 1 an integer, 2 a real, 4 a string; NIL when it can't be."
  (let ((number (if (stringp value) (%parse-real-text value) value)))
    (case type
      (1 (and number (truncate number)))
      (2 (and number (%num number))))))

(defun %cell-set-data-type (host entity row column type unit)
  (let ((type (%com-plain type)) (unit (%com-plain unit)))
    (unless (and (integerp type) (integerp unit)) (%invalid-argument "SetCellDataType" "type"))
    (with-changed-table (table)
      (let* ((cell (%cell-argument table row column "SetCellDataType")) (old (cell-value cell))
             (value (if (eql 4 (%group old 90)) (%com-string (%group old 1)) (%cell-number cell))))
        (cond ((cell-block cell))
              ((null value)
               (%table-divergence "a data type for an empty cell" "the cell keeps it" "it is forgotten")
               (unless (%bricscad-p)
                 (setf (cell-value cell) (%put-groups (%empty-value 5) 90 (if (eql type 512) 0 type)
                                                       ;; only a number has a unit, of six bits
                                                       94 (if (member type '(1 2)) (logand 63 unit) 0)))))
              ((eql type 4) (unless (stringp value) (%put-cell-content cell (%cell-text cell))))
              (t (let ((new (%converted-value value type)))
                   (when new
                     (unless (eql type (%group old 90)) (%put-cell-content cell new))
                     (setf (cell-value cell) (%put-group (cell-value cell) 94 unit))
                     (when (member unit '(1 2))
                       (%put-cell-format host cell (if (eql unit 1) "%lu6" "%au6")))))))))))

;;; --- The methods -----------------------------------------------------------------------------------------------------

(defun %object-id-of-handle (handle) (or (and (stringp handle) (parse-integer handle :radix 16 :junk-allowed t)) 0))

(defun %cell-block-id (host entity row column &optional content)
  (declare (ignore host content))
  (let ((cell (%cell-or-nil entity row column))) (%object-id-of-handle (and cell (%group (cell-block cell) 340)))))

(defun %cell-set-block-id (host entity row column id fitted)
  (let* ((method "SetBlockTableRecordId") (fitted (%com-boolean-in fitted method))
         (handle (format nil "~X" (%com-integer-argument id method))) (name (%record-name-of-handle host :block-record handle)))
    ;; a layout, or the block of a table, could have the table in it
    (when (or (null name) (string= name "") (and (char= #\* (char name 0)) (not (string-equal "*U" name :end2 (min 2 (length name))))))
      (%invalid-argument method "block"))
    (with-changed-table (table)
      (let ((cell (%cell-argument table row column method)))
        (%put-cell-place cell 171 2)
        (%put-cell-place cell 174 (if fitted 1 0))
        (%put-cell-place cell 91 (logandc2 (%cell-flags cell) +cell-has-content+))
        (let ((attributes (loop for attdef in (%block-attdefs host name)
                                append (list (cons 331 (entity-handle-id attdef))
                                             (cons 300 (%attribute-text (entity-handle-data attdef)))))))
          (setf (cell-block cell) (append (list (cons 340 handle) (cons 144 1.0d0))
                                          (and (or attributes (not (%bricscad-p)))
                                               (list (cons 179 (floor (length attributes) 2))))
                                          attributes)
                (cell-value cell) (if (%bricscad-p) (%empty-value) (%value-groups 1 4 nil ""))))))))

(defun %cell-set-block-id-of-content (host entity row column content id fitted)
  (declare (ignore content))
  (%table-divergence "SetBlockTableRecordId2" "the block is put in the cell" "an error")
  (when (%bricscad-p) (%automation-error "SetBlockTableRecordId2: Invalid argument"))
  (%cell-set-block-id host entity row column id fitted))

(defun %cell-get-scale (host entity row column &optional content)
  (declare (ignore host))
  (let ((cell (%cell-or-nil entity row column)))
    (cond ((and cell (cell-block cell)) (%cell-block-scale cell))
          ((or cell content) 1.0d0)
          (t (%table-divergence "GetBlockScale of a cell that is not there" "1.0" "an error")
             (if (%bricscad-p) (%index-error "GetBlockScale" row) 1.0d0)))))

(defun %cell-set-scale (host entity row column scale)
  (let ((scale (%number-argument scale "SetBlockScale")))
    (when (zerop scale)
      (%table-divergence "SetBlockScale 0" "an error" "it is kept")
      (unless (%bricscad-p) (%invalid-argument "SetBlockScale" "scale")))
    (with-changed-table (table)
      (let ((cell (%cell-argument table row column "SetBlockScale"))) (when (cell-block cell) (%put-block-scale cell scale))))))

(defun %cell-get-angle (host entity row column &optional content)
  (declare (ignore host content))
  (%text-rotation (%cell-argument (%entity-table entity) row column "GetBlockRotation")))

(defun %cell-set-angle (host entity row column angle)
  (let ((angle (%number-argument angle "SetBlockRotation")))
    (with-changed-table (table) (%put-cell-place (%cell-argument table row column "SetBlockRotation") 145 angle))))

(defun %cell-fitted (host entity row column)
  (declare (ignore host))
  (%vlax-boolean (%fitted-block-p (%cell-argument (%entity-table entity) row column "GetAutoScale"))))

(defun %cell-set-fitted (host entity row column fitted)
  (let ((fitted (%com-boolean-in fitted "SetAutoScale")))
    (with-changed-table (table)
      (let ((cell (%cell-argument table row column "SetAutoScale")))
        (%put-cell-place cell 174 (if fitted 1 0))))))

(defun %cell-set-fitted-content (host entity row column fitted)
  "SetAutoScale2: AutoCAD keeps the contrary."
  (%table-divergence "SetAutoScale2" "GetAutoScale2 tells the contrary" "it is kept")
  (let ((fitted (%com-boolean-in fitted "SetAutoScale2")))
    (%cell-set-fitted host entity row column (%vlax-boolean (if (eq :autocad (%current-product)) (not fitted) fitted)))))

(defun %empty-the-cell (cell)
  (%drop-cell-block cell)
  (%put-cell-place cell 91 (logandc2 (%cell-flags cell) +cell-has-content+))
  (setf (cell-value cell) (%empty-value)))

(defun %cell-delete-content (host entity row column)
  (funcall '%check-editable host entity row column 3)
  (when (funcall '%further-contents entity row column) (funcall '%put-further-contents entity row column '()))
  (with-changed-table (table) (%empty-the-cell (%cell-argument table row column "DeleteCellContent"))))

(defun %cell-set-type (host entity row column type)
  "1 a text, 2 a block. A cell of text stays one until it is given a block."
  (let ((type (%com-plain type)))
    (when (member type '(-1 0))
      (%table-divergence "SetCellType of 0 or -1" "an error" "nothing is done")
      (when (%bricscad-p) (return-from %cell-set-type nil)))
    (unless (member type '(1 2)) (%invalid-argument "SetCellType" "type"))
    (when (%bricscad-p) (funcall '%put-table-note entity (funcall '%cell-key :type entity row column "SetCellType") type))
    (with-changed-table (table)
      (let ((cell (%cell-argument table row column "SetCellType")))
        (when (and (eql type 1) (cell-block cell))
          (%table-divergence "SetCellType to text of a cell with a block" "the block goes" "nothing is done")
          (unless (%bricscad-p) (%empty-the-cell cell)))))))

(defun %cell-attribute-pair (cell id method)
  (and cell (cdr (assoc (format nil "~X" (%com-integer-argument id method)) (%cell-attributes cell) :test #'equalp))))

(defun %cell-attribute-value (host entity row column id)
  (declare (ignore host))
  (%al-string (or (%com-string (cdr (%cell-attribute-pair (%cell-or-nil entity row column) id "GetBlockAttributeValue"))) "")))

(defun %cell-set-attribute-value (host entity row column id text)
  (let ((text (%string-argument text)))
    (with-changed-table (table)
      (let* ((cell (%cell-argument table row column "SetBlockAttributeValue"))
             (pair (or (%cell-attribute-pair cell id "SetBlockAttributeValue") (%invalid-argument "SetBlockAttributeValue" "attribute"))))
        (setf (cell-block cell) (substitute (cons 300 text) pair (cell-block cell) :test #'eq))))))

(flet ((of-content (function)
         "The method FUNCTION of a cell with the number of a content after the column: a cell has one content."
         (lambda (host entity row column content value) (declare (ignore content)) (funcall function host entity row column value))))
  (setf *entity-part-methods*
        (append
         *entity-part-methods*
         (loop for (name arguments function)
                 in (list
                     '("GetCellFormat" 2 %cell-get-format) '("SetCellFormat" 3 %cell-set-format)
                     '("GetDataFormat" 3 %cell-get-format) (list "SetDataFormat" 4 (of-content '%cell-set-format))
                     '("GetCellDataType" 2 %cell-data-type) '("SetCellDataType" 4 %cell-set-data-type)
                     '("GetBlockTableRecordId" 2 %cell-block-id) '("SetBlockTableRecordId" 4 %cell-set-block-id)
                     '("GetBlockTableRecordId2" 3 %cell-block-id) '("SetBlockTableRecordId2" 5 %cell-set-block-id-of-content)
                     '("GetBlockScale" 2 %cell-get-scale) '("SetBlockScale" 3 %cell-set-scale)
                     '("GetScale" 3 %cell-get-scale) (list "SetScale" 4 (of-content '%cell-set-scale))
                     '("GetBlockRotation" 2 %cell-get-angle) '("SetBlockRotation" 3 %cell-set-angle)
                     '("GetRotation" 3 %cell-get-angle) (list "SetRotation" 4 (of-content '%cell-set-angle))
                     '("GetAutoScale" 2 %cell-fitted) '("SetAutoScale" 3 %cell-set-fitted)
                     '("SetCellType" 3 %cell-set-type)
                     '("DeleteCellContent" 2 %cell-delete-content) '("DeleteContent" 2 %cell-delete-content)
                     '("GetBlockAttributeValue" 3 %cell-attribute-value) '("SetBlockAttributeValue" 4 %cell-set-attribute-value)
                     (list "GetValue" 3 (lambda (host entity row column content) (declare (ignore content)) (%table-get-value host entity row column)))
                     (list "SetValue" 4
                           (lambda (host entity row column content value)
                             (declare (ignore content))
                             (when (integerp (%com-plain value))
                               (%table-divergence "SetValue of an integer" "the cell gets it" "an error")
                               (when (%bricscad-p) (%invalid-argument "SetValue" "value")))
                             (%table-set-value host entity row column value)))
                     (list "SetValueFromText" 5
                           (lambda (host entity row column content text option)
                             (declare (ignore content option))
                             (%table-set-text host entity row column text)))
                     (list "GetTextHeight2" 3
                           (lambda (host entity row column content)
                             (declare (ignore content))
                             (funcall (%cell-reader "GetTextHeight2" :text-height #'%num) host entity row column)))
                     (list "GetTextStyle2" 3
                           (lambda (host entity row column content)
                             (declare (ignore content))
                             (funcall (%cell-reader "GetTextStyle2" :text-style (lambda (name) (%al-string (%com-string name))))
                                      host entity row column)))
                     (list "GetContentType" 2
                           (lambda (host entity row column)
                             (declare (ignore host))
                             (let ((cell (%cell-or-nil entity row column))) (cond ((null cell) 0) ((cell-block cell) 4) (t 1))))))
               collect (list name arguments function :acad_table)))))
