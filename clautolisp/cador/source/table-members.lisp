;;;; table-members.lisp -- the methods of tables and table styles for one cell, one of its contents, one cell style: data
;;;; types, formats, overrides, margins, states, names, regions.
;;;;
;;;; Measured by probes/sunset/probe-table-members.lsp and -2.lsp on AutoCAD 2022, BricsCAD V27 and V25.
;;;;
;;;; Most of it is in no group of the ACAD_TABLE that ENTGET shows (the programs have it in a TABLECONTENT that they do not
;;;; show). Here it is noted beside the entity, for the session: a file does not keep it.

(in-package #:clautolisp.cador)

;;; --- What is noted about a table or a style --------------------------------------------------------------------------------

(defvar *table-notes* (clautolisp.autolisp-runtime:make-weak-key-eq-hash-table)
  "Entity -> hash table. The key of what is of one cell is (KIND ROW COLUMN ...), of a column (KIND NIL COLUMN); the others
have no number at these places.")

(defun %table-notes (entity)
  (or (gethash entity *table-notes*) (setf (gethash entity *table-notes*) (make-hash-table :test #'equal))))

(defun %table-note (entity key &optional default)
  (let ((notes (and *table-notes* (gethash entity *table-notes*)))) (if notes (gethash key notes default) default)))

(defun %put-table-note (entity key value)
  (when *table-notes* (setf (gethash key (%table-notes entity)) value))
  nil)

(defun %drop-table-notes (entity test)
  "Forget the notes for whose key TEST is true."
  (let ((notes (and *table-notes* (gethash entity *table-notes*))))
    (when notes
      (dolist (key (loop for key being the hash-keys of notes when (funcall test key) collect key)) (remhash key notes)))
    nil))

(defun %shift-table-notes (entity axis at count)
  "COUNT rows (AXIS 1) or columns (AXIS 2) were put before AT, or, when COUNT is negative, taken away from AT on."
  (let ((notes (and *table-notes* (gethash entity *table-notes*))))
    (when notes
      (let ((moved (loop for key being the hash-keys of notes using (hash-value value)
                         for number = (nth axis key)
                         when (and (integerp number) (<= at number)) collect (list key number value))))
        (loop for (key) in moved do (remhash key notes))
        (loop for (key number value) in moved
              unless (< (+ number count) at)
                do (let ((key (copy-list key))) (setf (nth axis key) (+ number count) (gethash key notes) value)))))
    nil))

(defun %cell-key (kind entity row column method)
  "The key of the note KIND of a cell."
  (multiple-value-bind (cell r c) (%cell-argument (%entity-table entity) row column method)
    (declare (ignore cell))
    (list kind r c)))

(defun %integer-argument (value method what)
  (let ((number (%com-plain value))) (if (integerp number) number (%invalid-argument method what))))

(defun %without-bricscad (method interface function)
  "FUNCTION, for a METHOD that BricsCAD has not implemented."
  (lambda (host entity &rest arguments)
    (%table-divergence method "it works" "an error, E_NOTIMPL")
    (when (%bricscad-p)
      (%automation-error "Automation Error E_NOTIMPL; [~A] function [~A] not implemented yet" interface (string-upcase method)))
    (apply function host entity arguments)))

(defun %without-outputs (method function)
  "FUNCTION, for a METHOD of BricsCAD that refuses the variables for its integers."
  (lambda (host entity &rest arguments)
    (%table-divergence method "the type and the unit" "an error")
    (when (%bricscad-p) (%automation-error "Automation Error DISP_E_TYPEMISMATCH; ~A: Error in arguments" method))
    (apply function host entity arguments)))

;;; --- The states of a cell --------------------------------------------------------------------------------------------------

(defun %cell-state (host entity row column)
  (declare (ignore host))
  (%table-note entity (%cell-key :state entity row column "GetCellState") 0))

(defun %cell-set-state (host entity row column state)
  (declare (ignore host))
  (%put-table-note entity (%cell-key :state entity row column "SetCellState")
                   ;; that the format is locked is not kept by itself
                   (logandc2 (%integer-argument state "SetCellState" "state") 4)))

(defun %content-editable (host entity row column) (%vlax-boolean (not (logtest 3 (%cell-state host entity row column)))))
(defun %format-editable (host entity row column)
  (let ((locked (logtest 12 (%cell-state host entity row column))))
    (when locked (%table-divergence "IsFormatEditable of a cell whose format is locked" "false" "true"))
    (%vlax-boolean (or (not locked) (%bricscad-p)))))

(defun %check-editable (host entity row column bits)
  "An error when the state of the cell has one of BITS: 3 for its content, 12 for its look."
  (when (and (%cell-or-nil entity row column) (logtest bits (%cell-state host entity row column)))
    (%automation-error "Automation Error. The cell is write protected")))

;;; --- The contents of a cell -------------------------------------------------------------------------------------------------

(defun %further-contents (entity row column)
  "The texts after the first one."
  (and (%cell-or-nil entity row column) (%table-note entity (%cell-key :contents entity row column "content"))))

(defun %put-further-contents (entity row column texts)
  (%put-table-note entity (%cell-key :contents entity row column "content") texts))

(defun %further-content (entity row column content)
  "The text of the CONTENT of a cell, for one after the first that is there."
  (let ((content (%com-plain content)))
    (and (integerp content) (plusp content) (nth (1- content) (%further-contents entity row column)))))

(defun %put-further-content (entity row column content text)
  "True when the CONTENT is one after the first and got TEXT."
  (let ((content (%com-plain content)))
    (when (and (integerp content) (plusp content) (not (funcall '%fresh-cell-p entity row column)))
      (unless (%further-content entity row column content)
        (%table-divergence "SetTextString of a content that is not there" "an error" "it is made")
        (unless (%bricscad-p) (%index-error "SetTextString" content)))
      (let ((texts (copy-list (%further-contents entity row column))))
        (if (< (1- content) (length texts))
            (setf (nth (1- content) texts) text)
            (setf texts (append texts (list text))))
        (%put-further-contents entity row column texts)
        t))))

(defun %cell-create-content (host entity row column index)
  "CreateContent: the number of the new content."
  (let ((index (%integer-argument index "CreateContent" "index")) (cell (%cell-or-nil entity row column)))
    (unless cell
      (%table-divergence "CreateContent of a cell that is not there" "-1" "an error")
      (if (%bricscad-p) (%index-error "CreateContent" row) (return-from %cell-create-content -1)))
    ;; the first content of a cell
    (when (funcall '%fresh-cell-p entity row column)
      (%put-table-note entity (%cell-key :content entity row column "CreateContent") t)
      (return-from %cell-create-content 0))
    (let* ((texts (%further-contents entity row column)) (count (1+ (length texts))))
      (cond ((<= 1 index (1- count)))
            ((eql index 0)
             ;; the text that is shown becomes the second one
             (%put-further-contents entity row column (cons (%com-string (%table-get-text host entity row column)) texts))
             (%table-set-text host entity row column "")
             (return-from %cell-create-content 0))
            ((and (= index 1 count) (string= "" (%cell-text cell)) (null (cell-block cell)))
             (%table-divergence "CreateContent, the second one of an empty cell" "none is made" "it is made")
             (unless (%bricscad-p) (return-from %cell-create-content -1))))
      (let ((place (if (<= 1 index (1- count)) index count)))
        (%put-further-contents entity row column (append (subseq texts 0 (1- place)) (list "") (nthcdr (1- place) texts)))
        place))))

(defun %cell-move-content (host entity row column from to)
  (let* ((from (%com-plain from)) (to (%com-plain to)) (texts (cons (%com-string (%table-get-text host entity row column))
                                                                    (%further-contents entity row column))))
    (when (funcall '%fresh-cell-p entity row column) (%index-error "MoveContent" from))
    (flet ((there-p (index) (and (integerp index) (< -1 index (length texts)))))
      (unless (and (there-p from) (there-p to)) (%index-error "MoveContent" (if (there-p from) to from))))
    (let* ((rest (append (subseq texts 0 from) (nthcdr (1+ from) texts)))
           (new (append (subseq rest 0 to) (list (nth from texts)) (nthcdr to rest))))
      (%put-further-contents entity row column (rest new))
      (%table-set-text host entity row column (first new)))))

(defun %cell-reset-value (host entity row column)
  (with-changed-table (table)
    (%check-editable host entity row column 3)
    (%empty-the-cell (%cell-argument table row column "ResetCellValue"))))

;;; --- What a cell has of its own ----------------------------------------------------------------------------------------------

(defparameter *cell-overrides*
  '((:alignment 130 16) (:unfilled 131) (:fill 132 512) (:color 133 32) (:text-style 134 64) (:text-height 135 128))
  "What a cell has of its own -> its number for GetCellStyleOverrides, and its bit for GetOverride.")

(defun %edge-numbers (entity table row column)
  "The numbers of what the edges of the cell have of their own. On AutoCAD all that a line is goes together: what is as by
default counts when it was said."
  (loop with cell = (%nth-cell table row column)
        for name in '(:color :weight :hidden) for first in '(136 140 144) for default in '(0 -2 0)
        append (loop for (edge) in *cell-edges* for i from 0
                     when (multiple-value-bind (code bit) (%edge-group name edge)
                            (or (%table-note entity (list :line row column edge name))
                                (and (logtest bit (%cell-flags cell))
                                     (or (%bricscad-p) (not (eql default (%group (cell-look cell) code default)))))))
                       collect (+ first i))))

(defun %has-data-type-p (cell)
  "True for a cell whose value has a type; BricsCAD tells no type."
  (and (not (%bricscad-p)) (not (cell-block cell)) (not (eql 0 (%group (cell-value cell) 90 0)))))

(defun %long-array (numbers)
  (let ((array clautolisp.autolisp-runtime:*com-array-wrap-hook*)) (if array (funcall array :long numbers) numbers)))

(defun %own-overrides (host entity table cell row column)
  "The names in *CELL-OVERRIDES* of what the cell has of its own, and not from its cell style."
  (let ((style (%cell-style-of host entity table row column)))
    (loop for (name) in *cell-overrides*
          when (multiple-value-bind (value found) (%own-cell-value cell name)
                 (and found (not (and style (equalp value (%cell-style-value (first style) (second style) name))))))
            collect name)))

(defun %cell-overrides (host entity row column)
  (let ((table (%entity-table entity)))
    (multiple-value-bind (cell r c) (%cell-argument table row column "GetCellStyleOverrides")
      (%long-array
       (append (mapcar (lambda (name) (second (assoc name *cell-overrides*))) (%own-overrides host entity table cell r c))
               (%edge-numbers entity table r c)
               (and (%has-data-type-p cell) (list 148)))))))

(defun %cell-override (host entity row column content)
  "GetOverride: the bits of what the cell has of its own."
  (declare (ignore content))
  (let ((table (%entity-table entity)))
    (multiple-value-bind (cell r c) (%cell-argument table row column "GetOverride")
      (reduce #'logior (loop for name in (%own-overrides host entity table cell r c)
                             for bit = (third (assoc name *cell-overrides*)) when bit collect bit)
              ;; the type and the format of the data
              :initial-value (if (%has-data-type-p cell) 3 (or (and (%bricscad-p) (%table-note entity (list :override r c))) 0))))))

(defun %cell-override-as-said (host entity row column content)
  "GetOverride: what SetOverride said, when it is said again to AutoCAD."
  (or (and (not (%bricscad-p)) (%cell-or-nil entity row column) (%table-note entity (%cell-key :override entity row column "GetOverride")))
      (%cell-override host entity row column content)))

(defun %cell-set-override (host entity row column content bits)
  "SetOverride: what is said becomes the own of the cell, as it is; the rest does not stay its own."
  (when (and (eql -1 (%com-plain content)) (not (%bricscad-p)))
    (return-from %cell-set-override nil))
  (let ((bits (%integer-argument bits "SetOverride" "override")))
    (%table-divergence "SetOverride" "the cell has, or has no longer, groups of its own" "only GetOverride tells it")
    (if (%bricscad-p)
        (%put-table-note entity (%cell-key :override entity row column "SetOverride") bits)
        (with-changed-table (table)
          (multiple-value-bind (cell r) (%cell-argument table row column "SetOverride")
            (%put-table-note entity (%cell-key :override entity row column "SetOverride") bits)
            (loop for (name nil bit) in *cell-overrides*
                  for own = (nth-value 1 (%own-cell-value cell name))
                  when bit
                    do (cond ((and (logtest bit bits) (not own)) (%put-cell-value cell name (%cell-value host table r cell name)))
                             ((and own (not (logtest bit bits))) (%put-cell-value cell name nil)))))))))

(defun %cell-without-overrides (table row column)
  (let ((cell (%nth-cell table row column)))
    (loop for (name) in *cell-overrides* do (%put-cell-value cell name nil))
    (loop for (edge) in *cell-edges*
          do (dolist (owner (%edge-owners table row column edge))
               (destructuring-bind (r c side) owner
                 (when (or (%bricscad-p) (and (= r row) (= c column)))
                   (dolist (name '(:color :weight :hidden))
                     (multiple-value-bind (code bit) (%edge-group name side)
                       (%put-cell-group (%nth-cell table r c) code nil bit)))))))))

(defun %cell-remove-overrides (host entity row column)
  (with-changed-table (table)
    (multiple-value-bind (cell r c) (%cell-argument table row column "RemoveAllOverrides")
      (declare (ignore cell))
      (%cell-without-overrides table r c)
      (%drop-table-notes entity (lambda (key) (and (member (first key) '(:margin :line-style :spacing :linetype :layout :merge-all :line :override))
                                                   (eql r (second key)) (eql c (third key))))))))

(defparameter *table-overrides*
  '((:title-suppressed . 1) (:header-suppressed . 2) (:flow . 3) (:horizontal-margin . 4) (:vertical-margin . 5)
    (:color . 6) (:unfilled . 9) (:fill . 12) (:alignment . 15) (:text-style . 18) (:text-height . 21) (:data-type . 24)
    (:edge-color . 40) (:edge-weight . 70) (:edge-hidden . 100))
  "What a table has of its own -> its number in TableStyleOverrides, that of the title when the rows of a type have it.")

(defun %table-override-numbers (entity)
  "The numbers of what the table has of its own, not of its style."
  (let ((types '(:title :header :data)))
    (sort (append
           (loop for (key) in (table-own (%entity-table entity))
                 collect (if (consp key)
                             (destructuring-bind (name type &optional edge) key
                               (+ (cdr (assoc name *table-overrides*)) (if edge (+ edge (* 6 (position type types))) (position type types))))
                             (cdr (assoc key *table-overrides*))))
           (loop for type in types for number from 24 when (%table-note entity (list :data-type type)) collect number))
          #'<)))

(defun %table-style-overrides (entity) (%long-array (%table-override-numbers entity)))

(defun %table-clear-overrides (host entity option)
  (%integer-argument option "ClearTableStyleOverrides" "option")
  (%drop-table-notes entity (lambda (key) (member (first key) '(:data-type :format))))
  (with-changed-table (table) (setf (table-own table) '())))

;;; --- The lines of a cell, by the types of the lines ----------------------------------------------------------------------------

(defun %line-edge (line method)
  "The edge of the line LINE: 1 the top, 4 the bottom, 8 the left, 32 the right."
  (case (%com-plain line) (1 :top) (4 :bottom) (8 :left) (32 :right) (t (%invalid-argument method "line"))))

(defun %line-reader (method name convert)
  (lambda (host entity row column line)
    (let ((table (%entity-table entity)) (edge (%line-edge line method)))
      (multiple-value-bind (cell r c) (%cell-argument table row column method)
        (declare (ignore cell))
        (funcall convert host (%edge-value host table r c edge name))))))

(defun %line-writer (method name convert)
  (lambda (host entity row column line value)
    (let ((edge (%line-edge line method)) (new (funcall convert host value method)))
      (with-changed-table (table)
        (multiple-value-bind (cell r c) (%cell-argument table row column method)
          (declare (ignore cell))
          (%put-edge host table r c edge name new)
          (%put-table-note entity (list :line r c edge name) t)
          (when (and (%bricscad-p) (eq name :hidden) (eql 0 new))
            (loop for (r c side) in (%edge-owners table r c edge)
                  do (multiple-value-bind (code bit) (%edge-group name side)
                       (%put-cell-group (%nth-cell table r c) code nil bit)))))))))

(defun %line-note-reader (kind method default)
  (lambda (host entity row column line)
    (%table-note entity (append (%cell-key kind entity row column method) (list (%line-edge line method)))
                 (if (functionp default) (funcall default host entity row column line) default))))

(defun %line-note-writer (kind method convert)
  (lambda (host entity row column line value)
    (%put-table-note entity (append (%cell-key kind entity row column method) (list (%line-edge line method)))
                     (funcall convert host value method))))

(defun %line-shown (host entity row column line)
  "GetGridVisibility2: AutoCAD tells the contrary of what a line has of its own."
  (let ((shown (eql 0 (funcall (%line-reader "GetGridVisibility2" :hidden (lambda (host hidden) (declare (ignore host)) hidden))
                               host entity row column line))))
    (%table-divergence "GetGridVisibility2" "true for a hidden line, false for one that is shown" "true for a line that is shown")
    (%vlax-boolean (if (%bricscad-p) shown (not shown)))))

(defun %line-spacing (host entity row column line)
  "GetGridDoubleLineSpacing: that of AutoCAD gives the lineweight."
  (let ((own (funcall (%line-note-reader :spacing "GetGridDoubleLineSpacing" 0.045d0) host entity row column line)))
    (%table-divergence "GetGridDoubleLineSpacing" "the lineweight" "the space between the lines")
    (if (%bricscad-p) own (%num (funcall (%line-reader "GetGridLineWeight2" :weight (lambda (host value) (declare (ignore host)) value))
                                         host entity row column line)))))

(defun %line-linetype (host entity row column line)
  "GetGridLinetype: the number of the line type."
  (or (funcall (%line-note-reader :linetype "GetGridLinetype" nil) host entity row column line)
      (let ((record (cador-find-table-record host :ltype "ByBlock")))
        (%object-id-of-handle (and record (symbol-table-record-id record))))))

(defun %linetype-argument (host value method)
  (let ((id (%integer-argument value method "line type")))
    (if (%record-name-of-handle host :ltype (format nil "~X" id)) id (%invalid-argument method "line type"))))

(defun %line-color (host entity row column line)
  (clautolisp.autolisp-runtime:report-vendor-crash "GetGridColor2" "a line of a cell" :bricscad "BricsCAD ends")
  (%table-divergence "GetGridColor2" "the color 0 for each line" "BricsCAD ends")
  (funcall (%line-reader "GetGridColor2" :color (lambda (host index) (%color-object host (if (%bricscad-p) index 0))))
           host entity row column line))

(defun %cell-color (host entity row column content)
  (declare (ignore content))
  (clautolisp.autolisp-runtime:report-vendor-crash "GetContentColor2" "a cell" :bricscad "BricsCAD ends")
  (%color-object host (funcall (%cell-reader "GetContentColor2" :color) host entity row column)))

;;; --- The margins -----------------------------------------------------------------------------------------------------------------

(defun %margin-argument (margin method)
  (let ((margin (%com-plain margin))) (if (member margin '(1 2 4 8 16 32)) margin (%invalid-argument method "margin"))))

(defun %cell-margin (host entity row column margin)
  "GetMargin: 1 the top, 2 the left, 4 the bottom, 8 the right, 16 and 32 the spaces between contents."
  (let* ((margin (%margin-argument margin "GetMargin")) (key (%cell-key :margin entity row column "GetMargin"))
         (table (%entity-table entity)))
    (or (%table-note entity (append key (list margin)))
        (let ((own (%table-value host table (if (member margin '(1 4 32)) :vertical-margin :horizontal-margin))))
          (cond ((< margin 16) own)
                (t (%table-divergence "GetMargin of the space between contents" "three times the margin" "the margin")
                   (if (%bricscad-p) own (* 3 own))))))))

(defun %cell-set-margin (host entity row column margin value)
  (declare (ignore host))
  (let ((value (%number-argument value "SetMargin")))
    (%put-table-note entity (append (%cell-key :margin entity row column "SetMargin") (list (%margin-argument margin "SetMargin"))) value)))

(defun %table-least-column-width (host entity column)
  "GetMinimumColumnWidth: the greatest of the heights of the texts, with the margins of their cells."
  (let* ((table (%entity-table entity)) (c (%index-argument column (length (table-widths table)) "GetMinimumColumnWidth")))
    (loop for row in (table-rows table) for r from 0 for cell = (nth c row)
          ;; the cells in a merged one count on AutoCAD
          unless (and (%bricscad-p) (< 0 c) (%range-of table r c))
            maximize (+ (%num (%cell-value host table r cell :text-height)) (* 2 (%cell-margin host entity r c 2))))))

;;; --- Data types and formats of the rows of a type -----------------------------------------------------------------------------

(defun %first-type (mask method) (first (%types-of-mask mask method)))

(defun %type-data-type (host entity mask)
  (declare (ignore host))
  (copy-list (%table-note entity (list :data-type (%first-type mask "GetDataType")) '(512 0))))

(defun %type-set-data-type (host entity mask type unit)
  (declare (ignore host))
  (let ((new (list (%integer-argument type "SetDataType" "type") (%integer-argument unit "SetDataType" "unit"))))
    (dolist (type (%types-of-mask mask "SetDataType")) (%put-table-note entity (list :data-type type) new))))

(defun %type-format (host entity mask)
  (declare (ignore host))
  (%al-string (%table-note entity (list :format (%first-type mask "GetFormat")) "")))

(defun %type-set-format (host entity mask format)
  (declare (ignore host))
  (let ((format (%string-argument format)))
    (dolist (type (%types-of-mask mask "SetFormat")) (%put-table-note entity (list :format type) format))))

(defun %cell-data-type-of-content (host entity row column content) (declare (ignore content)) (%cell-data-type host entity row column))

(defun %cell-set-data-type-of-content (host entity row column content type unit)
  (declare (ignore content))
  (%table-divergence "SetDataType2" "the cell gets the type" "nothing is done")
  (unless (%bricscad-p) (%cell-set-data-type host entity row column type unit)))

;;; --- Names, data and the region that is selected ----------------------------------------------------------------------------------

(defun %column-key (entity column method)
  (list :column-name nil (%index-argument column (length (table-widths (%entity-table entity))) method)))

(defun %column-name (host entity column) (declare (ignore host)) (%al-string (%table-note entity (%column-key entity column "GetColumnName") "")))
(defun %column-set-name (host entity column name)
  (declare (ignore host))
  (%put-table-note entity (%column-key entity column "SetColumnName") (%string-argument name)))

(defun %custom-data-key (entity row column key method) (append (%cell-key :custom entity row column method) (list (%string-argument key))))

(defun %cell-custom-data (host entity row column key)
  "GetCustomData: a list of the value, for the variable."
  (declare (ignore host))
  (let ((value (%table-note entity (%custom-data-key entity row column key "GetCustomData") :none)))
    (when (eq value :none) (%automation-error "Automation Error. Key not found"))
    (list value)))

(defun %cell-set-custom-data (host entity row column key value)
  (declare (ignore host))
  (%put-table-note entity (%custom-data-key entity row column key "SetCustomData") value))

(defun %sub-selection (host entity)
  "GetSubSelection: (FIRST-ROW LAST-ROW FIRST-COLUMN LAST-COLUMN)."
  (declare (ignore host))
  (let ((region (%table-note entity '(:selection))))
    (unless region
      (%table-divergence "GetSubSelection when no cell is selected" "an error" "-1 for each number")
      (unless (%bricscad-p) (%automation-error "Automation Error. No cell of the table is selected")))
    (copy-list (or region '(-1 -1 -1 -1)))))

(defun %region-value () "What the methods that select give: nothing, in a VARIANT on BricsCAD." (and (%bricscad-p) (%com-variant :empty nil)))

(defun %select-region (host entity from to view-way view-x type more)
  "SelectSubRegion: the rows and the columns between the points FROM and TO, the whole ones with TYPE 1, those that are touched
with 2. HasSubSelection does not become true."
  (declare (ignore view-way view-x more))
  (let* ((table (%entity-table entity)) (type (%integer-argument type "SelectSubRegion" "type of selection"))
         (a (%place-in-table host entity (%point-argument from "SelectSubRegion")))
         (b (%place-in-table host entity (%point-argument to "SelectSubRegion"))))
    (flet ((span (p q lines)
             (loop with low = (min p q) and high = (max p q)
                   for (u v) on lines for i from 0 while v
                   when (if (eql type 1) (and (<= low (min u v)) (<= (max u v) high)) (and (< (min u v) high) (< low (max u v))))
                     collect i)))
      (let ((rows (span (second a) (second b) (%row-lines host table))) (columns (span (first a) (first b) (%column-lines table))))
        (unless (and rows columns) (%invalid-argument "SelectSubRegion" "region"))
        (list (first rows) (first (last rows)) (first columns) (first (last columns)) (%region-value))))))

(defun %set-sub-selection (host entity row0 row1 column0 column1)
  "The ends may be exchanged, or beyond the table; merged cells are taken whole."
  (declare (ignore host))
  (destructuring-bind (r0 r1 c0 c1) (mapcar (lambda (value) (%integer-argument value "SetSubSelection" "index")) (list row0 row1 column0 column1))
    (when (some #'minusp (list r0 r1 c0 c1))
      (%table-divergence "SetSubSelection of an index less than 0" "an error" "nothing is selected")
      (when (%bricscad-p) (return-from %set-sub-selection (%clear-sub-selection nil entity)))
      (%index-error "SetSubSelection" (min r0 r1 c0 c1)))
    (let ((range (list (min r0 r1) (max r0 r1) (min c0 c1) (max c0 c1))) (others (%table-ranges (%entity-table entity))))
      (loop for over = (reduce #'%range-over (remove-if-not (lambda (other) (%ranges-meet-p range other)) others) :initial-value range)
            until (equal over range) do (setf range over))
      (%put-table-note entity '(:selection) range))))

(defun %clear-sub-selection (host entity) (declare (ignore host)) (%drop-table-notes entity (lambda (key) (eq :selection (first key)))))
(defun %has-sub-selection-p (entity) (and (%table-note entity '(:selection)) t))

(defun %break-height (host entity index)
  (declare (ignore host))
  (let ((index (%integer-argument index "GetBreakHeight" "index")))
    (when (minusp index)
      (clautolisp.autolisp-runtime:report-vendor-crash "GetBreakHeight" "an index less than 0" :autocad "AutoCAD hangs"))
    (%table-note entity (list :break nil nil index) 0.0d0)))
(defun %set-break-height (host entity index height)
  (declare (ignore host))
  (let ((index (%integer-argument index "SetBreakHeight" "index")) (height (%number-argument height "SetBreakHeight")))
    (when (and (minusp index) (%bricscad-p)) (%index-error "SetBreakHeight" index))
    (when (zerop height)
      (%table-divergence "SetBreakHeight of 0" "the height of the table" "0")
      (unless (%bricscad-p) (setf height (%total (table-heights (%entity-table entity))))))
    (%put-table-note entity (list :break nil nil index) height)))

;;; --- The cell styles of a table style ----------------------------------------------------------------------------------------

(defparameter *base-cell-styles* '(("_DATA" . :data) ("_TITLE" . :title) ("_HEADER" . :header)))

(defun %base-cell-style (name) (cdr (assoc name *base-cell-styles* :test #'string-equal)))
(defun %further-cell-styles (style) "((NAME . GROUPS)...) of those that were made." (%table-note style '(:cell-styles)))
(defun %cell-style-names (style) (append (mapcar #'car *base-cell-styles*) (mapcar #'car (%further-cell-styles style))))
(defun %cell-style-p (style name) (and (member name (%cell-style-names style) :test #'string-equal) t))

(defun %check-cell-style (style name)
  (unless (%cell-style-p style name) (%automation-error "Automation Error. Key not found")))

(defun %new-cell-style (style) "The groups of a new one: those of the data, and another alignment."
  (%put-group (%style-section (entity-handle-data style) :data) 170 1))

(defun %cell-style-groups (style name)
  "The groups of the cell style NAME; those of a new one for a name that is not there."
  (let ((type (%base-cell-style name)))
    (cond (type (%style-section (entity-handle-data style) type))
          ((cdr (assoc name (%further-cell-styles style) :test #'string-equal)))
          (t (%new-cell-style style)))))

(defun %put-cell-style-groups (style name groups)
  (let ((base (%base-cell-style name)))
    (if base
        (multiple-value-bind (head sections) (%style-sections (entity-handle-data style))
          (%change-entity style (append head (loop for section in sections for type in *row-types*
                                                   append (if (eq type base) groups section)))))
        (%put-table-note style '(:cell-styles)
                         (loop for entry in (%further-cell-styles style)
                               collect (if (string-equal name (car entry)) (cons (car entry) groups) entry))))))

(defun %cell-style-fact (style name fact)
  "The :CLASS, :MERGE-ALL, :ROTATION, :DATA-TYPE or :FORMAT of a cell style; they are in no group."
  (let ((type (%base-cell-style name)))
    (%table-note style (list fact :of-cell-style (string-upcase name))
                 (ecase fact
                   (:class (cond ((member type '(:title :header)) 1) ((and (%bricscad-p) (not (%cell-style-p style name))) 0) (t 2)))
                   (:merge-all (eq type :title))
                   (:rotation 0.0d0)
                   (:data-type 512)
                   (:format "")))))

(defun %put-cell-style-fact (style name fact value)
  (%check-cell-style style name)
  (%put-table-note style (list fact :of-cell-style (string-upcase name)) value))

(defun %cell-style-value (style name what)
  (unless (%cell-style-p style name)
    (%table-divergence "a cell style that is not there" "what a new one has" "the height and the class are 0")
    (when (and (eq what :text-height) (%bricscad-p)) (return-from %cell-style-value 0.0d0)))
  (let ((groups (%cell-style-groups style name)))
    (if (eq what :unfilled)
        (if (eql 1 (%group groups 283 0)) 0 1)
        (destructuring-bind (code default) (rest (assoc what *style-codes*)) (%group groups code default)))))

(defun %cell-style-reader (what convert)
  (lambda (host style name) (funcall convert host (%cell-style-value style (%string-argument name) what))))

(defun %cell-style-writer (method what convert)
  (lambda (host style name value)
    (let ((name (%string-argument name)) (new (funcall convert host value method)))
      (%check-cell-style style name)
      (%put-cell-style-groups style name
                              (let ((groups (%put-section-group (%cell-style-groups style name) (second (assoc what *style-codes*)) new)))
                                (if (eq what :fill) (%put-group groups 283 1) groups))))))

(defun %cell-style-line (line method)
  "The number, 0 to 5, of the first of the lines LINE."
  (let ((line (%com-plain line)))
    (or (and (integerp line) (find-if (lambda (edge) (logbitp edge line)) *edge-codes*)) (%invalid-argument method "line"))))

(defun %cell-style-line-reader (method base default convert)
  (lambda (host style name line)
    (funcall convert host (%group (%cell-style-groups style (%string-argument name)) (+ base (%cell-style-line line method)) default))))

(defun %cell-style-line-writer (method base convert)
  (lambda (host style name lines value)
    (let ((name (%string-argument name)) (lines (%com-plain lines)) (new (funcall convert host value method)))
      (%check-cell-style style name)
      (unless (and (integerp lines) (<= 1 lines 63)) (%invalid-argument method "line"))
      (let ((groups (%cell-style-groups style name)))
        (dolist (edge *edge-codes*) (when (logbitp edge lines) (setf groups (%put-group groups (+ base edge) new))))
        (%put-cell-style-groups style name groups)))))

(defun %cell-style-fact-reader (fact convert)
  (lambda (host style name) (declare (ignore host)) (funcall convert (%cell-style-fact style (%string-argument name) fact))))

(defun %cell-style-fact-writer (method fact convert)
  (lambda (host style name value)
    (declare (ignore host))
    (%put-cell-style-fact style (%string-argument name) fact (funcall convert value method))))

(defun %add-cell-style (style name groups)
  (when (%cell-style-p style name) (%automation-error "Automation Error. Duplicate key"))
  (%put-table-note style '(:cell-styles) (append (%further-cell-styles style) (list (cons name groups)))))

(defun %create-cell-style (host style name) (declare (ignore host)) (%add-cell-style style (%string-argument name) (%new-cell-style style)))

(defun %create-cell-style-like (host style name source)
  (declare (ignore host))
  (let ((name (%string-argument name)) (source (%string-argument source)))
    (%check-cell-style style source)
    (%add-cell-style style name (%cell-style-groups style source))
    (dolist (fact '(:class :merge-all :rotation :data-type :format))
      (%put-cell-style-fact style name fact (%cell-style-fact style source fact)))))

(defun %forget-cell-style-facts (style name)
  (%drop-table-notes style (lambda (key) (and (eq :of-cell-style (second key)) (string= (string-upcase name) (third key))))))

(defun %delete-cell-style (host style name)
  (declare (ignore host))
  (let ((name (%string-argument name)))
    (when (%base-cell-style name) (%invalid-argument "DeleteCellStyle" "cell style"))
    (%check-cell-style style name)
    (%forget-cell-style-facts style name)
    (%put-table-note style '(:cell-styles) (remove name (%further-cell-styles style) :key #'car :test #'string-equal))))

(defun %rename-cell-style (host style name new)
  (declare (ignore host))
  (let ((name (%string-argument name)) (new (%string-argument new)))
    (when (or (%base-cell-style name) (%cell-style-p style new)) (%invalid-argument "RenameCellStyle" "cell style"))
    (%check-cell-style style name)
    (let ((facts (loop for fact in '(:class :merge-all :rotation :data-type :format) collect (cons fact (%cell-style-fact style name fact)))))
      (%forget-cell-style-facts style name)
      (%put-table-note style '(:cell-styles)
                       (loop for entry in (%further-cell-styles style)
                             collect (if (string-equal name (car entry)) (cons new (cdr entry)) entry)))
      (loop for (fact . value) in facts do (%put-cell-style-fact style new fact value)))))

(defun %unique-cell-style-name (host style name)
  (declare (ignore host))
  (let ((name (%string-argument name)))
    (%al-string (if (%cell-style-p style name)
                    (loop for number from 2 for new = (format nil "~A (~D)" name number) unless (%cell-style-p style new) return new)
                    name))))

(defun %cell-styles (host style)
  "GetCellStyles: a list of the array, for the variable."
  (declare (ignore host))
  (%table-divergence "GetCellStyles" "an error: the array is of no type of AutoLISP" "the names")
  (unless (%bricscad-p) (%automation-error "Automation Error. The value of GetCellStyles is not one for a variable"))
  (let ((array clautolisp.autolisp-runtime:*com-array-wrap-hook*) (names (mapcar #'%al-string (%cell-style-names style))))
    (list (if array (funcall array :string names) names))))

;;; --- The cell style of a cell -----------------------------------------------------------------------------------------------------

(defun %style-of-table (host table) (cador-find-entity-by-handle host (%group (table-head table) 342)))

(defun %cell-style-of (host entity table row column)
  "(STYLE NAME) of the cell style of a cell, NIL when it has none, or one that is no longer there."
  (let ((name (%table-note entity (list :style row column))) (style (%style-of-table host table)))
    (and name style (%cell-style-p style name) (list style name))))

(defun %cell-style (host entity row column)
  (let ((table (%entity-table entity)))
    (multiple-value-bind (cell r c) (%cell-argument table row column "GetCellStyle")
      (declare (ignore cell))
      (%al-string (or (second (%cell-style-of host entity table r c)) "")))))

(defun %cell-set-style (host entity row column name)
  "SetCellStyle: what the cell style has and the rows of the type of the cell have not becomes the cell's own."
  (let* ((name (%string-argument name)) (key (%cell-key :style entity row column "SetCellStyle"))
         (style (%style-of-table host (%entity-table entity))))
    (cond ((or (string= name "") (and style (%cell-style-p style name)))
           (with-changed-table (table)
             (multiple-value-bind (cell r c) (%cell-argument table row column "SetCellStyle")
               (let ((old (%cell-style-of host entity table r c)) (own (%own-overrides host entity table cell r c)))
                 (loop for (what) in *cell-codes*
                       for new = (and (string/= name "") (%cell-style-value style name what))
                       unless (member what own)
                         do (when old (%put-cell-value cell what nil))
                            (unless (or (null new) (equalp new (%type-value host table (%row-type host table r) what)))
                              (%put-cell-value cell what new))))))
           (%put-table-note entity key (and (string/= name "") name)))
          (t (%table-divergence "SetCellStyle of a cell style that is not there" "an error" "nothing is done")
             (unless (%bricscad-p) (%automation-error "Automation Error. Key not found"))))))

(defun %cell-merges-all (host entity row column)
  (let ((table (%entity-table entity)))
    (multiple-value-bind (cell r c) (%cell-argument table row column "IsMergeAllEnabled")
      (declare (ignore cell))
      (let ((style (%cell-style-of host entity table r c)))
        (%vlax-boolean (%table-note entity (list :merge-all r c)
                                    (if style (%cell-style-fact (first style) (second style) :merge-all) (eq :title (%row-type host table r)))))))))

(defun %cell-set-merges-all (host entity row column on)
  (declare (ignore host))
  (%put-table-note entity (%cell-key :merge-all entity row column "EnableMergeAll") (%com-boolean-in on "EnableMergeAll")))

(define-entity-property "NumCellStyles" (:tablestyle) :get (length (%cell-style-names entity)))
(define-entity-property "BitFlags" (:tablestyle)
  :get (%group data 71 0) :put (%put-style-head data 71 (%integer-value value name)))
(define-entity-property "TemplateId" (:tablestyle)
  :get (progn (%table-divergence "TemplateId" "0" "an error, E_NOTIMPL")
              (when (%bricscad-p)
                (%automation-error "Automation Error E_NOTIMPL; [IAcadTableStyle] function [TEMPLATEID] not implemented yet"))
              0))

(defun %cell-styles-of-types (mask method)
  "The names of the cell styles of the types of rows in MASK."
  (loop for type in (%types-of-mask mask method)
        collect (ecase type (:title "_TITLE") (:header "_HEADER") (:data "_DATA"))))

(defun %type-fact-reader (method fact convert)
  "GetDataType and GetFormat of a table style: they are those of the cell style of the rows."
  (lambda (host style mask)
    (declare (ignore host))
    (funcall convert (%cell-style-fact style (first (%cell-styles-of-types mask method)) fact))))

(defun %select-cell (host entity point view across width height outside)
  "Select(Point, View, ViewX, Width, Height, AllowOutside, Row, Column): the cell at the point, or, when OUTSIDE is true, the next one."
  (declare (ignore view across width height))
  (destructuring-bind (x y &aux (table (%entity-table entity))) (%place-in-table host entity (%point-argument point "Select"))
    (flet ((between (value lines)
             (loop for (a b) on lines for i from 0 while b when (<= (min a b) value (max a b)) return i))
           (nearest (value lines)
             (loop with best = 0 and least = nil
                   for (a b) on lines for i from 0 while b
                   do (let ((away (max 0 (- (min a b) value) (- value (max a b)))))
                        (when (or (null least) (< away least)) (setf best i least away)))
                   finally (return best))))
      (let* ((rows (%row-lines host table)) (columns (%column-lines table)) (inside (and (between y rows) (between x columns))))
        (cond ((or inside (%com-boolean-in outside "Select"))
               (let* ((row (nearest y rows)) (column (nearest x columns)) (merged (%range-of table row column)))
                 ;; of merged cells, the first one
                 (if merged (list (first merged) (third merged)) (list row column))))
              (t (%table-divergence "Select of a point outside" "an error" "-1 and -1")
                 (if (%bricscad-p) (list -1 -1) (%automation-error "Automation Error. The point is out of the limits of the table"))))))))

;;; --- The table of the methods -------------------------------------------------------------------------------------------------------

(flet ((plain (host value &optional method) (declare (ignore host method)) value)
       (shown (host value) (declare (ignore host)) (%vlax-boolean (eql 1 value)))
       (alignment (host value method) (declare (ignore host)) (%alignment-argument value method))
       (height (host value method) (declare (ignore host)) (%height-argument value method))
       (number-of (host value &optional method) (declare (ignore host)) (if method (%number-argument value method) (%num value)))
       (line-shown (host value method) (declare (ignore host)) (if (%com-boolean-in value method) 1 0))
       (truth (value method) (%com-boolean-in value method))
       (of-content (function)
         (lambda (host entity row column content &rest more) (declare (ignore content)) (apply function host entity row column more))))
  (setf *entity-part-methods*
        (append
         *entity-part-methods*
         (loop for (name arguments function)
                 in (list
                     '("GetCellState" 2 %cell-state) '("SetCellState" 3 %cell-set-state)
                     '("IsContentEditable" 2 %content-editable) '("IsFormatEditable" 2 %format-editable)
                     '("CreateContent" 3 %cell-create-content) '("MoveContent" 4 %cell-move-content)
                     (list "SetCellValueFromText" 4
                           (lambda (host entity row column text option) (declare (ignore option)) (%table-set-text host entity row column text)))
                     (list "FormatValue" 4 (%without-bricscad "FormatValue" "IAcadTable" (constantly nil)))
                     (list "ResetCellValue" 2 (%without-bricscad "ResetCellValue" "IAcadTable" '%cell-reset-value))
                     (list "GetDataType2" 3 (%without-outputs "GetDataType2" '%cell-data-type-of-content))
                     '("SetDataType2" 5 %cell-set-data-type-of-content)
                     (list "GetDataType" 1 (%without-outputs "GetDataType" '%type-data-type))
                     (list "SetDataType" 3 (%without-bricscad "SetDataType" "IAcadTable" '%type-set-data-type))
                     (list "GetFormat" 1 (%without-bricscad "GetFormat" "IAcadTable" '%type-format))
                     (list "SetFormat" 2 (%without-bricscad "SetFormat" "IAcadTable" '%type-set-format))
                     '("GetContentColor2" 3 %cell-color)
                     (list "SetContentColor2" 4 (of-content (%cell-writer "SetContentColor2" :color #'%color-argument)))
                     (list "SetTextHeight2" 4
                           (let ((set (%cell-writer "SetTextHeight2" :text-height #'height)))
                             (lambda (host entity row column content height)
                               (when (and (plusp content) (%cell-or-nil entity row column) (<= (1+ (length (%further-contents entity row column))) content))
                                 (%table-divergence "SetTextHeight2 of a content that is not there" "the cell gets it" "an error")
                                 (when (%bricscad-p) (%index-error "SetTextHeight2" content)))
                               (funcall set host entity row column height))))
                     (list "SetTextStyle2" 4 (of-content (%cell-writer "SetTextStyle2" :text-style #'%style-argument)))
                     (list "GetAutoScale2" 3 (of-content '%cell-fitted)) (list "SetAutoScale2" 4 (of-content '%cell-set-fitted-content))
                     (list "GetBlockAttributeValue2" 4 (of-content '%cell-attribute-value))
                     (list "SetBlockAttributeValue2" 5 (of-content '%cell-set-attribute-value))
                     '("GetGridColor2" 3 %line-color)
                     (list "SetGridColor2" 4 (%line-writer "SetGridColor2" :color #'%color-argument))
                     (list "GetGridLineWeight2" 3 (%line-reader "GetGridLineWeight2" :weight #'plain))
                     (list "SetGridLineWeight2" 4 (%line-writer "SetGridLineWeight2" :weight
                                                                   ;; any number is kept
                                                                   (lambda (host value method)
                                                                     (declare (ignore host)) (%integer-argument value method "lineweight"))))
                     '("GetGridVisibility2" 3 %line-shown)
                     (list "SetGridVisibility2" 4 (%line-writer "SetGridVisibility2" :hidden #'%hidden-argument))
                     (list "GetGridLineStyle" 3 (%line-note-reader :line-style "GetGridLineStyle" 1))
                     (list "SetGridLineStyle" 4 (%line-note-writer :line-style "SetGridLineStyle"
                                                                   (lambda (host value method) (declare (ignore host)) (%integer-argument value method "line style"))))
                     '("GetGridDoubleLineSpacing" 3 %line-spacing)
                     (list "SetGridDoubleLineSpacing" 4 (%line-note-writer :spacing "SetGridDoubleLineSpacing" #'number-of))
                     '("GetMargin" 3 %cell-margin) '("SetMargin" 4 %cell-set-margin)
                     '("GetMinimumColumnWidth" 1 %table-least-column-width)
                     '("GetOverride" 3 %cell-override-as-said) '("SetOverride" 4 %cell-set-override)
                     '("GetGridLinetype" 3 %line-linetype) (list "SetGridLinetype" 4 (%line-note-writer :linetype "SetGridLinetype" #'%linetype-argument)) '("GetCellStyleOverrides" 2 %cell-overrides)
                     '("RemoveAllOverrides" 2 %cell-remove-overrides) '("ClearTableStyleOverrides" 1 %table-clear-overrides)
                     '("GetColumnName" 1 %column-name) '("SetColumnName" 2 %column-set-name)
                     (list "GetCustomData" 3 (%without-bricscad "GetCustomData" "IAcadTable" '%cell-custom-data))
                     (list "SetCustomData" 4 (%without-bricscad "SetCustomData" "IAcadTable" '%cell-set-custom-data))
                     '("GetCellStyle" 2 %cell-style) '("SetCellStyle" 3 %cell-set-style)
                     (list "GetContentLayout" 2 (lambda (host entity row column)
                                                  (declare (ignore host)) (%table-note entity (%cell-key :layout entity row column "GetContentLayout") 1)))
                     (list "SetContentLayout" 3 (lambda (host entity row column layout)
                                                  (declare (ignore host))
                                                  (%put-table-note entity (%cell-key :layout entity row column "SetContentLayout")
                                                                   (%integer-argument layout "SetContentLayout" "layout"))))
                     (list "IsMergeAllEnabled" 2 (%without-bricscad "IsMergeAllEnabled" "IAcadTable" '%cell-merges-all))
                     (list "EnableMergeAll" 3 (%without-bricscad "EnableMergeAll" "IAcadTable" '%cell-set-merges-all))
                     '("GetSubSelection" 0 %sub-selection) '("SetSubSelection" 4 %set-sub-selection)
                     '("ClearSubSelection" 0 %clear-sub-selection) '("Select" 6 %select-cell)
                     '("SetFieldId" 3 %table-set-field-id) '("SetFieldId2" 5 %table-set-field-id-of-content)
                     (list "ReselectSubRegion" 0 (lambda (host entity) (declare (ignore host entity)) (%region-value))) '("SelectSubRegion" 6 %select-region)
                     '("GetBreakHeight" 1 %break-height) '("SetBreakHeight" 2 %set-break-height)
                     (list "SetToolTip" 3 (lambda (host entity row column text)
                                            (declare (ignore host)) (%string-argument text) (%cell-key :tip entity row column "SetToolTip") nil)))
               collect (list name arguments function :acad_table))
         (loop for (name arguments function)
                 in (list
                     '("CreateCellStyle" 1 %create-cell-style) '("CreateCellStyleFromStyle" 2 %create-cell-style-like)
                     '("DeleteCellStyle" 1 %delete-cell-style) '("RenameCellStyle" 2 %rename-cell-style)
                     '("GetUniqueCellStyleName" 1 %unique-cell-style-name) '("GetCellStyles" 0 %cell-styles)
                     (list "GetDataType" 1 (%without-outputs "GetDataType" (%type-fact-reader "GetDataType" :data-type (lambda (type) (list type 0)))))
                     (list "SetDataType" 3 (lambda (host style mask type unit)
                                             (declare (ignore host unit))
                                             (dolist (name (%cell-styles-of-types mask "SetDataType"))
                                               (%put-cell-style-fact style name :data-type (%integer-argument type "SetDataType" "type")))))
                     (list "GetFormat" 1 (%type-fact-reader "GetFormat" :format #'%al-string))
                     (list "SetFormat" 2 (lambda (host style mask format)
                                           (declare (ignore host))
                                           (dolist (name (%cell-styles-of-types mask "SetFormat"))
                                             (%put-cell-style-fact style name :format (%string-argument format)))))
                     (list "GetIsCellStyleInUse" 1 (constantly (%vlax-boolean nil)))
                     (list "GetCellClass" 1 (%cell-style-fact-reader :class #'identity))
                     (list "SetCellClass" 2 (%cell-style-fact-writer "SetCellClass" :class (lambda (value method) (%integer-argument value method "class"))))
                     (list "GetIsMergeAllEnabled" 1 (%cell-style-fact-reader :merge-all #'%vlax-boolean))
                     (list "EnableMergeAll" 2 (%cell-style-fact-writer "EnableMergeAll" :merge-all #'truth))
                     (list "GetRotation" 1 (%cell-style-fact-reader :rotation #'identity))
                     (list "SetRotation" 2 (%cell-style-fact-writer "SetRotation" :rotation #'%number-argument))
                     (list "GetFormat2" 1 (%cell-style-fact-reader :format (lambda (format) (list (%al-string format)))))
                     (list "SetFormat2" 2 (%cell-style-fact-writer "SetFormat2" :format (lambda (value method) (declare (ignore method)) (%string-argument value))))
                     ;; the unit is not kept
                     (list "GetDataType2" 1 (%without-outputs "GetDataType2" (%cell-style-fact-reader :data-type (lambda (type) (list type 0)))))
                     (list "SetDataType2" 3 (lambda (host style name type unit)
                                              (declare (ignore host unit))
                                              (%put-cell-style-fact style (%string-argument name) :data-type (%integer-argument type "SetDataType2" "type"))))
                     (list "GetAlignment2" 1 (%cell-style-reader :alignment #'plain))
                     (list "SetAlignment2" 2 (%cell-style-writer "SetAlignment2" :alignment #'alignment))
                     (list "GetTextHeight2" 1 (%cell-style-reader :text-height #'number-of))
                     (list "SetTextHeight2" 2 (%cell-style-writer "SetTextHeight2" :text-height #'height))
                     (list "GetColor2" 1 (%cell-style-reader :color #'%color-object))
                     (list "SetColor2" 2 (%cell-style-writer "SetColor2" :color #'%color-argument))
                     (list "GetBackgroundColor2" 1 (%cell-style-reader :fill #'%color-object))
                     (list "SetBackgroundColor2" 2 (%cell-style-writer "SetBackgroundColor2" :fill #'%color-argument))
                     (list "GetTextStyleId" 1 (%cell-style-reader :text-style (lambda (host name) (let ((record (cador-find-table-record host :style (%com-string name))))
                                                                                      (%object-id-of-handle (and record (symbol-table-record-id record)))))))
                     (list "SetTextStyleId" 2 (%cell-style-writer "SetTextStyleId" :text-style
                                                                  (lambda (host value method)
                                                                    (or (%record-name-of-handle host :style (format nil "~X" (%com-integer-argument (%com-plain value) method)))
                                                                        (%invalid-argument method "text style")))))
                     (list "GetGridColor2" 2 (%cell-style-line-reader "GetGridColor2" 64 0 #'%color-object))
                     (list "SetGridColor2" 3 (%cell-style-line-writer "SetGridColor2" 64 #'%color-argument))
                     (list "GetGridLineWeight2" 2 (%cell-style-line-reader "GetGridLineWeight2" 274 -2 #'plain))
                     (list "SetGridLineWeight2" 3 (%cell-style-line-writer "SetGridLineWeight2" 274 #'%weight-argument))
                     (list "GetGridVisibility2" 2 (%cell-style-line-reader "GetGridVisibility2" 284 1 #'shown))
                     (list "SetGridVisibility2" 3 (%cell-style-line-writer "SetGridVisibility2" 284 #'line-shown)))
               collect (list name arguments function :tablestyle)))))
