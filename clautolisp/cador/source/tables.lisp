;;;; tables.lisp -- the tables (ACAD_TABLE): AddTable, their cells, rows and columns, and the block
;;;; that shows them.
;;;; Measured 2026-12-25 in AutoCAD 2022, BricsCAD V25.2 and V27.1: probes/sunset/probe-table-entities.lsp
;;;; and -2.lsp.
;;;;
;;;; The groups of a table are: those of its reference to the block; the style 342, the block 343, the
;;;; direction 11, the flags 90, the rows 91, the columns 92, and four words 93 to 96 of bits that say
;;;; which of the groups that follow are its own instead of those of its style; a 141 for the height of
;;;; each row, a 142 for the width of each column; and the cells, row by row, each from a 171 on.

(in-package #:clautolisp.cador)

;;; --- The groups --------------------------------------------------------------------------------------------------

(defstruct cell
  "LOOK: the groups from 171 to 92; BLOCK: among them those of the block it shows, from 340 on, or NIL; VALUE: those from
301 to 304."
  look block value)

(defstruct (table (:conc-name table-))
  "HEAD: the groups before the own ones of the table; OWN: these, (KEY . VALUE); ROWS: the lists of the cells;
TAIL: what comes after the cells."
  head own heights widths rows tail)

(defparameter *row-types* '(:data :title :header) "In the order of their groups.")
(defparameter *edge-codes* '(0 1 2 3 4 5)
  "The lines of the rows of a type: the top, the horizontal ones inside, the bottom, the left, the vertical ones
inside, the right.")

(defun %table-own-grammar (bricscad)
  "((KEY WORD BIT CODE)...): the groups a table may have of its own, in their order, and the bit of the word 93 + WORD
that says so."
  (flet ((bit-of (base type) (+ base (ecase type (:title 0) (:header 1) (:data 2)))))
    (append
     (let ((flow '((:flow 0 2 70) (:horizontal-margin 0 3 40) (:vertical-margin 0 4 41)))
           (rows '((:title-suppressed 0 0 280) (:header-suppressed 0 1 281))))
       (if bricscad (append rows flow) (append flow rows)))
     (loop for (name base code) in '((:text-style 17 7) (:text-height 20 140) (:alignment 14 170) (:fill 11 63) (:color 5 64))
           append (loop for type in *row-types* collect (list (list name type) 0 (bit-of base type) code)))
     (loop for type in *row-types*
           collect (list (list :unfilled type) 0 (bit-of 8 type) 283)
           append (loop for edge in *edge-codes* for bit = (+ edge (* 6 (bit-of 0 type)))
                        collect (list (list :edge-weight type edge) 2 bit (+ 274 edge))
                        collect (list (list :edge-hidden type edge) 3 bit (+ 284 edge))
                        ;; the left lines have the code of a fill, which stands before
                        collect (list (list :edge-color type edge) 1 bit (if (eql 3 edge) 63 (+ 64 edge))))))))

(defun %split-at-code (groups &rest codes)
  "(values BEFORE FROM): GROUPS before the first one of CODES, and from it on."
  (let ((rest (member-if (lambda (pair) (and (consp pair) (member (car pair) codes))) groups)))
    (values (ldiff groups rest) rest)))

(defun %table-of (data)
  "The table of the groups DATA of an ACAD_TABLE."
  (let* ((start (rest (member '(100 . "AcDbTable") data :test #'equal))) (head (ldiff data start)))
    (multiple-value-bind (base rest) (%split-at-code start 141 142 171)
      (multiple-value-bind (words own) (%split-at-code base 96)
        (let ((words (append words (and own (list (first own))))) (own (copy-list (rest own))) (found '())
              (heights (loop while (eql 141 (car (first rest))) collect (%num (cdr (pop rest)))))
              (widths (loop while (eql 142 (car (first rest))) collect (%num (cdr (pop rest)))))
              (cells '()))
          (loop for (key word bit code) in (%table-own-grammar (%bricscad-p))
                for pair = (and (logbitp bit (%group words (+ 93 word) 0))
                                (or (assoc code own) (and (eq :edge-color (and (consp key) (first key))) (eql 63 code) (assoc 67 own))))
                when pair do (push (cons key (cdr pair)) found) (setf own (remove pair own :test #'eq :count 1)))
          (loop while (eql 171 (car (first rest)))
                do (multiple-value-bind (cell others) (%split-at-code (rest rest) 171)
                     (push (cons (first rest) cell) cells)
                     (setf rest others)))
          (let* ((last (first cells))
                 (end (rest (or (member 304 last :key (lambda (pair) (and (consp pair) (car pair)))) (last last)))))
            (when cells (setf (first cells) (ldiff last end)))
            (let ((columns (length widths))
                  (cells (mapcar (lambda (groups)
                                   (if (eql 2 (cdr (assoc 171 groups)))
                                       (%block-cell-of groups)
                                       (multiple-value-bind (look value) (%split-at-code groups 301 1 2 3 340 344)
                                         (make-cell :look look :value value))))
                                 (reverse cells))))
              (make-table :head (append head words) :own (reverse found) :heights heights :widths widths
                          :rows (loop repeat (length heights)
                                      collect (loop repeat columns collect (or (pop cells) (%empty-cell))))
                          :tail (append end rest)))))))))

(defun %block-cell-of (groups)
  "The cell of GROUPS, that shows a block."
  (multiple-value-bind (look rest) (%split-at-code groups 340 301)
    (let* ((end (or (member-if-not (lambda (pair) (member (car pair) '(340 144 179 331 300))) rest)))
           (block (ldiff rest end)))
      (multiple-value-bind (more value) (%split-at-code end 301)
        (make-cell :look (append look more) :block block :value value)))))

(defun %cell-groups (cell)
  "The groups of CELL: those of its block come before what it has of its own."
  (multiple-value-bind (look own)
      (if (cell-block cell) (apply #'%split-at-code (cell-look cell) 92 (%cell-code-order)) (values (cell-look cell) nil))
    (append look (cell-block cell) own (cell-value cell))))

(defun %table-groups (table)
  "The groups of TABLE."
  (let* ((words (list 0 0 0 0)) (own (table-own table))
         (shown (loop for (key word bit code) in (%table-own-grammar (%bricscad-p))
                      for pair = (assoc key own :test #'equal)
                      when pair
                        collect (progn (setf (nth word words) (logior (ash 1 bit) (nth word words)))
                                       (cons code (cdr pair))))))
    (let* ((start (rest (member '(100 . "AcDbTable") (table-head table) :test #'equal)))
           (head (ldiff (table-head table) start)))
      (setf start (%put-groups start 91 (length (table-heights table)) 92 (length (table-widths table))))
      (loop for code from 93 for word in words do (setf start (%put-group start code word)))
      (append head start shown
              (loop for height in (table-heights table) collect (cons 141 height))
              (loop for width in (table-widths table) collect (cons 142 width))
              (loop for row in (table-rows table)
                    append (loop for cell in row append (%cell-groups cell)))
              (table-tail table)))))

(defun %own (table key) (cdr (assoc key (table-own table) :test #'equal)))
(defun %own-p (table key) (and (assoc key (table-own table) :test #'equal) t))
(defun %put-own (table key value)
  (setf (table-own table) (cons (cons key value) (remove key (table-own table) :key #'car :test #'equal))))

;;; What is worked out many times over while a table is drawn, and stays the same then.

(defvar *table-facts* nil "What was found about the table being drawn: a hash table, or NIL.")

(defmacro with-table-facts (&body body)
  `(let ((*table-facts* (make-hash-table :test #'equal))) ,@body))

(defmacro %table-fact (key &body body)
  "What BODY gives, kept as KEY while a table is drawn."
  (let ((name (gensym)) (value (gensym)) (found (gensym)))
    `(if *table-facts*
         (let ((,name ,key))
           (multiple-value-bind (,value ,found) (gethash ,name *table-facts*)
             (if ,found ,value (setf (gethash ,name *table-facts*) (progn ,@body)))))
         (progn ,@body))))

;;; --- The style ---------------------------------------------------------------------------------------------------

(defun %table-style-handle (host name)
  "The handle of the TABLESTYLE NAME, or NIL."
  (let ((root (entity-handle-id (%ensure-root-dictionary host))))
    (%dictionary-entry host (and root (%dictionary-entry host root "ACAD_TABLESTYLE")) name)))

(defun %table-style-name (host handle)
  (let ((root (entity-handle-id (%ensure-root-dictionary host))))
    (or (car (rassoc handle (%dictionary-entries host (%dictionary-entry host root "ACAD_TABLESTYLE")) :test #'equalp))
        "Standard")))

(defun %style-data (host table)
  "The groups of the style of TABLE."
  (let* ((handle (%group (table-head table) 342)) (style (and (stringp handle) (cador-find-entity-by-handle host handle))))
    (and style (entity-handle-data style))))

(defun %style-sections (style)
  "(values HEAD (DATA TITLE HEADER)): the groups of a TABLESTYLE before those of the first row type, and those of each: from
a 7 on, or from a 140 where there is no 7."
  (loop with sections = '() and head = '()
        for previous = nil then pair
        for pair in style for code = (and (consp pair) (car pair))
        do (cond ((or (eql code 7) (and (eql code 140) (not (eql 7 (and (consp previous) (car previous)))))) (push (list pair) sections))
                 (sections (push pair (first sections)))
                 (t (push pair head)))
        finally (return (values (nreverse head) (nreverse (mapcar #'nreverse sections))))))

(defun %put-section-group (section code value)
  "The SECTION of a row type with VALUE for its group CODE; a 7 is the first one."
  (if (and (eql code 7) (not (assoc 7 section))) (cons (cons 7 value) section) (%put-group section code value)))

(defun %style-section (style type) (nth (position type *row-types*) (nth-value 1 (%style-sections style))))

(defparameter *style-codes*
  '((:text-style 7 "Standard") (:text-height 140 0.18d0) (:alignment 170 2) (:color 62 0) (:fill 63 7))
  "What a row type has -> its group in a style, and what it is without.")

(defun %style-type-value (style type name)
  (if (eq name :unfilled)
      (if (eql 1 (%group (%style-section style type) 283 0)) 0 1)
      (destructuring-bind (code default) (rest (assoc name *style-codes*))
        (%group (%style-section style type) code default))))

(defun %style-head-value (style name)
  (let ((head (%style-sections style)))
    (ecase name
      (:flow (%group head 70 0))
      (:horizontal-margin (%num (%group head 40 0.06d0)))
      (:vertical-margin (%num (%group head 41 0.06d0)))
      ;; on AutoCAD a 280 before the name is the version
      (:title-suppressed (or (cdr (assoc 280 (rest (member 41 head :key #'car)))) 0))
      (:header-suppressed (%group head 281 0)))))

;;; --- What the table says, or its style -----------------------------------------------------------------------------

(defun %table-value (host table name)
  (%table-fact name
    (if (%own-p table name) (%own table name) (%style-head-value (%style-data host table) name))))

(defun %type-value (host table type name)
  (let ((key (list name type)))
    (%table-fact key
      (if (%own-p table key) (%own table key) (%style-type-value (%style-data host table) type name)))))

(defun %row-type (host table row)
  (let ((title (if (eql 1 (%table-value host table :title-suppressed)) 0 1))
        (header (if (eql 1 (%table-value host table :header-suppressed)) 0 1)))
    (cond ((< row title) :title) ((< row (+ title header)) :header) (t :data))))

(defun %row-type-number (type) (ecase type (:data 1) (:title 2) (:header 4)))

(defparameter *cell-codes*
  '((:alignment 170 1) (:unfilled 283 2) (:fill 63 4) (:color 64 8) (:text-style 7 16) (:text-height 140 32))
  "What a cell may have of its own -> its group, and its bit in the flags 91.")

(defun %cell-flags (cell) (or (%group (cell-look cell) 91) 0))

(defun %own-cell-value (cell name)
  "(values VALUE FOUND) of what CELL has of its own."
  (destructuring-bind (code bit) (rest (assoc name *cell-codes*))
    (let ((pair (and (logtest bit (%cell-flags cell)) (assoc code (cell-look cell)))))
      (values (cdr pair) (and pair t)))))

(defun %cell-value (host table row cell name)
  (multiple-value-bind (value found) (%own-cell-value cell name)
    (if found value (%type-value host table (%row-type host table row) name))))

(defun %cell-code-order ()
  "The order of the own groups of a cell."
  (if (%bricscad-p)
      '(170 283 63 64 7 140 69 65 66 68 279 275 276 278 289 285 286 288)
      '(170 63 64 283 7 140 275 285 65 276 286 66 278 288 68 279 289 69)))

(defun %put-cell-group (cell code value bit)
  "Give CELL the own group CODE; NIL takes it away. BIT is its bit in the flags, or NIL."
  (let* ((look (cell-look cell)) (order (%cell-code-order)) (codes (append order '(92)))
         (own (remove-if-not (lambda (pair) (member (car pair) codes)) look))
         (others (remove-if (lambda (pair) (member (car pair) codes)) look)))
    (setf own (remove code own :key #'car))
    (when value (push (cons code value) own))
    (when bit
      (setf others (%put-group others 91 (if value
                                             (logior bit (%cell-flags cell))
                                             (logandc2 (%cell-flags cell) bit)))))
    (setf (cell-look cell)
          (append others
                  (sort own #'< :key (lambda (pair) (position (car pair) codes)))))))

(defun %put-cell-value (cell name value)
  (destructuring-bind (code bit) (rest (assoc name *cell-codes*)) (%put-cell-group cell code value bit)))

(defun %put-cell-place (cell code value) (setf (cell-look cell) (%put-group (cell-look cell) code value)))

;;; --- The content of a cell -----------------------------------------------------------------------------------------

(defconstant +cell-has-content+ 262144)

(defun %value-groups (kind type value text)
  (append (list (cons 301 "CELL_VALUE") (cons 93 kind) (cons 90 type)) value
          (list (cons 94 0) (cons 300 "") (cons 302 text) (cons 304 "ACVALUE_END"))))

(defun %empty-value (&optional (kind 3)) (%value-groups kind 0 (and (%bricscad-p) (list (cons 91 0))) ""))

(defun %empty-cell ()
  (make-cell :look (list (cons 171 1) (cons 172 0) (cons 173 0) (cons 174 0) (cons 175 1) (cons 176 1) (cons 91 0)
                         (cons 178 0) (cons 145 0.0d0) (cons 92 0))
             :value (%empty-value)))

(defun %drop-cell-block (cell)
  "Make CELL one of text."
  (when (cell-block cell)
    (setf (cell-block cell) nil)
    (%put-cell-place cell 171 1)
    (%put-cell-place cell 174 0)))

(defun %cell-text (cell)
  "The text CELL shows."
  (let ((value (cell-value cell)))
    (or (and (%group value 344) (funcall '%cell-field-text cell))
        (%com-string (%group value 302))
        (apply #'concatenate 'string
               (loop for code in '(3 2 1)
                     append (loop for pair in value when (eql code (car pair)) collect (%com-string (cdr pair))))))))

(defun %put-cell-content (cell value)
  "Put VALUE, a string or a number, in CELL. A block that was there goes."
  (%drop-cell-block cell)
  (let ((flags (%cell-flags cell)) (kind (if (and (%bricscad-p) (eql 4 (%group (cell-value cell) 93))) 4 6)))
    (cond ((and (equal value "") (not (%bricscad-p)))
           (setf (cell-value cell) (%empty-value 7))
           (%put-cell-place cell 91 (logandc2 flags +cell-has-content+)))
          (t (setf (cell-value cell)
                   (etypecase value
                     (string (%value-groups kind 4 (list (cons 1 value)) value))
                     (integer (%value-groups 6 1 (list (cons 91 value)) (princ-to-string value)))
                     (real (let ((value (%num value)))
                             (%value-groups 6 2 (list (cons 140 value)) (%fixed-text value 6))))))
             (%put-cell-place cell 91 (logior flags +cell-has-content+))))))

;;; --- The merged cells ------------------------------------------------------------------------------------------------

(defun %nth-cell (table row column) (nth column (nth row (table-rows table))))

(defun %table-ranges (table)
  "The merged cells, as (FIRST-ROW LAST-ROW FIRST-COLUMN LAST-COLUMN)."
  (%table-fact :ranges
    (loop for row in (table-rows table) for r from 0
          append (loop for cell in row for c from 0
                       for wide = (%group (cell-look cell) 175 1) for tall = (%group (cell-look cell) 176 1)
                       when (and (eql 0 (%group (cell-look cell) 173 0)) (or (< 1 wide) (< 1 tall)))
                         collect (list r (+ r tall -1) c (+ c wide -1))))))

(defun %range-of (table row column)
  "The merged cells that the cell ROW COLUMN belongs to, or NIL."
  (find-if (lambda (range) (destructuring-bind (r0 r1 c0 c1) range (and (<= r0 row r1) (<= c0 column c1))))
           (%table-ranges table)))

(defun %put-ranges (table ranges)
  (dolist (row (table-rows table))
    (dolist (cell row)
      (loop for (code value) in '((173 0) (175 1) (176 1)) do (%put-cell-place cell code value))))
  (loop for (r0 r1 c0 c1) in ranges
        when (and (<= r0 r1) (<= c0 c1) (or (< r0 r1) (< c0 c1)))
          do (loop for r from r0 to r1
                   do (loop for c from c0 to c1
                            for cell = (%nth-cell table r c)
                            do (cond ((and (= r r0) (= c c0))
                                      (%put-cell-place cell 175 (1+ (- c1 c0)))
                                      (%put-cell-place cell 176 (1+ (- r1 r0))))
                                     (t (%put-cell-place cell 173 1)))))))

;;; --- Sizes -----------------------------------------------------------------------------------------------------------

(defvar *cell-text-sizes* (make-hash-table :test #'equal)
  "(TEXT HEIGHT WIDTH) -> (WIDTH HEIGHT) of the text of a cell; a table asks for all of them on each change.")

(defun %cell-text-size (text height width)
  "(values WIDTH HEIGHT) of TEXT, its lines at most WIDTH wide: a word too long for it is cut."
  (when (< 5000 (hash-table-count *cell-text-sizes*)) (clrhash *cell-text-sizes*))
  (let ((key (list text height width (%bricscad-p))))
    (values-list
     (or (gethash key *cell-text-sizes*)
         (setf (gethash key *cell-text-sizes*)
               (let ((*mtext-cuts-words* t))
                 (multiple-value-bind (wide tall) (%mtext-extents text height (max width 0.0d0))
                   (list (or wide 0.0d0) (or tall height)))))))))

(defun %text-rotation (cell) (%num (%group (cell-look cell) 145 0.0d0)))

(defun %upright-p (cell)
  "Does the text of CELL have the width of the cell for its lines? Not when it goes up or down."
  (< 1d-3 (abs (cos (%text-rotation cell)))))

(defun %turned-size (cell width height)
  "(values WIDE TALL) of the box around WIDTH and HEIGHT turned as the text of CELL is."
  (let* ((angle (%text-rotation cell)) (c (abs (cos angle))) (s (abs (sin angle))))
    (values (+ (* c width) (* s height)) (+ (* s width) (* c height)))))

(defun %minimum-height (host table row)
  "The least height of ROW: that of its texts in the width of their cells, and the margins."
  (let ((margin (%table-value host table :horizontal-margin)) (least 0.0d0))
    (loop for cell in (nth row (table-rows table)) for c from 0
          for look = (cell-look cell)
          unless (or (eql 1 (%group look 173 0)) (< 1 (%group look 176 1)))
            do (let* ((height (%num (%cell-value host table row cell :text-height))) (text (%cell-text cell))
                      (wide (loop for width in (nthcdr c (table-widths table)) repeat (%group look 175 1) sum width))
                      (line (* 4/3 height))
                      (tall (if (or (string= text "") (not (%upright-p cell)))
                                line
                                (multiple-value-bind (width height) (%cell-text-size text height (- wide (* 2 margin)))
                                  (nth-value 1 (%turned-size cell width height)))))
                      ;; a block that is fitted takes the room there is
                      (tall (if (and (cell-block cell) (not (%fitted-block-p cell)))
                                (max tall (%block-cell-height host cell))
                                tall)))
                 (setf least (max least (if (and (%bricscad-p) (string/= text "")) tall (max line tall))))))
    (+ least (* 2 (%table-value host table :vertical-margin)))))

(defun %minimum-width (host table column &optional everywhere)
  "The least width of COLUMN: the height of its texts and the margins. The cells over several columns count EVERYWHERE,
or where they begin with :FIRST."
  (+ (* 2 (%table-value host table :horizontal-margin))
     (loop with least = 0.0d0
           for row in (table-rows table) for r from 0 for cell = (nth column row)
           when (or (eq everywhere t)
                    (and (eql 0 (%group (cell-look cell) 173 0))
                         (or everywhere (= 1 (%group (cell-look cell) 175 1)))))
             do (setf least (max least (%num (%cell-value host table r cell :text-height))))
           finally (return least))))

(defun %fit-table (host table)
  "Make the columns and the rows of TABLE large enough."
  (with-table-facts
    (setf (table-widths table)
          (loop for width in (table-widths table) for c from 0 collect (max width (%minimum-width host table c))))
    (setf (table-heights table)
          (loop for height in (table-heights table) for r from 0 collect (max height (%minimum-height host table r)))))
  (%fit-cell-blocks host table)
  table)

(defun %total (numbers) (reduce #'+ numbers :initial-value 0.0d0))
(defun %upward-p (host table) (eql 1 (%table-value host table :flow)))

(defun %row-lines (host table)
  "The y of the line before each row, and of the one after the last, from the insertion point."
  (let ((sign (if (%upward-p host table) 1 -1)) (y 0.0d0))
    (cons 0.0d0 (loop for height in (table-heights table) collect (incf y (* sign height))))))

(defun %column-lines (table)
  (let ((x 0.0d0)) (cons 0.0d0 (loop for width in (table-widths table) collect (incf x width)))))

(defun %cell-box (host table row column)
  "(values LEFT BOTTOM RIGHT TOP) of the cell, or of the merged cells that begin there."
  (let* ((look (cell-look (%nth-cell table row column))) (ys (%row-lines host table)) (xs (%column-lines table))
         (y0 (nth row ys)) (y1 (nth (+ row (%group look 176 1)) ys)))
    (values (nth column xs) (min y0 y1) (nth (+ column (%group look 175 1)) xs) (max y0 y1))))

;;; --- The lines ---------------------------------------------------------------------------------------------------------

(defparameter *cell-edges* '((:top 1 0 279 289 69) (:right 2 1 275 285 65) (:bottom 4 2 276 286 66) (:left 8 3 278 288 68))
  "(EDGE MASK BIT WEIGHT HIDDEN COLOR): the bit of the masks of the methods, the bit of the flags 91 above 64 for the
color, above 1024 for the lineweight and above 16384 for being hidden, and the groups.")

(defun %edge-owners (table row column edge)
  "((ROW COLUMN EDGE)...): the cells at both sides of the EDGE of a cell. The first one holds what it is: on AutoCAD the
cell under it or at its right, on BricsCAD the one above it or at its left."
  (let ((places (ecase edge
                  (:top (list (list row column :top) (list (1- row) column :bottom)))
                  (:bottom (list (list (1+ row) column :top) (list row column :bottom)))
                  (:left (list (list row column :left) (list row (1- column) :right)))
                  (:right (list (list row (1+ column) :left) (list row column :right))))))
    (remove-if-not (lambda (place)
                     (and (< -1 (first place) (length (table-heights table)))
                          (< -1 (second place) (length (table-widths table)))))
                   (if (%bricscad-p) (reverse places) places))))

(defun %edge-group (name edge)
  "(values CODE BIT) of the :COLOR, the :WEIGHT or :HIDDEN of EDGE."
  (destructuring-bind (mask bit weight hidden color) (rest (assoc edge *cell-edges*))
    (declare (ignore mask))
    (ecase name
      (:color (values color (ash 64 bit)))
      (:weight (values weight (ash 1024 bit)))
      (:hidden (values hidden (ash 16384 bit))))))

(defun %edge-type-index (host table row column edge)
  "Which line of the rows of its type the EDGE of a cell is, 0 to 5."
  (let ((type (%row-type host table row)))
    (flet ((same (row) (and (< -1 row (length (table-heights table))) (eq type (%row-type host table row)))))
      (ecase edge
        (:top (if (same (1- row)) 1 0))
        (:bottom (if (same (1+ row)) 1 2))
        (:left (if (plusp column) 4 3))
        (:right (if (< (1+ column) (length (table-widths table))) 4 5))))))

(defun %own-edge-value (table row column edge name)
  "(values VALUE FOUND) of what the EDGE has of its own."
  (loop for (r c side) in (%edge-owners table row column edge)
        for cell = (%nth-cell table r c)
        do (multiple-value-bind (code bit) (%edge-group name side)
             (let ((pair (and (logtest bit (%cell-flags cell)) (assoc code (cell-look cell)))))
               (when pair (return (values (cdr pair) t)))))
        finally (return (values nil nil))))

(defun %edge-value (host table row column edge name &optional (own-lines t))
  "The :COLOR, the :WEIGHT or :HIDDEN (0 or 1) of the EDGE of a cell. OWN-LINES: what the methods SetGrid... said counts."
  (multiple-value-bind (value found) (%own-edge-value table row column edge name)
    (if found
        value
        (let* ((type (%row-type host table row)) (index (%edge-type-index host table row column edge))
               (key (list (ecase name (:color :edge-color) (:weight :edge-weight) (:hidden :edge-hidden)) type index)))
          (if (and own-lines (%own-p table key))
              (%own table key)
              (%table-fact (cons :of-style key)
                (let ((section (%style-section (%style-data host table) type)))
                  (ecase name
                    (:color (%group section (+ 64 index) 0))
                    (:weight (%group section (+ 274 index) -2))
                    (:hidden (if (eql 0 (%group section (+ 284 index) 1)) 1 0))))))))))

(defun %put-edge (host table row column edge name value)
  (let ((owners (%edge-owners table row column edge)))
    (flet ((look (name)
             (multiple-value-bind (found own) (%own-edge-value table row column edge name)
               (if own found (%edge-value host table row column edge name nil))))
           (note (cell edge)
             (%put-cell-place cell 172 (logior (second (assoc edge *cell-edges*)) (%group (cell-look cell) 172 0)))))
      (if (%bricscad-p)
          (loop for (r c side) in owners for first = t then nil for cell = (%nth-cell table r c)
                do (multiple-value-bind (code bit) (%edge-group name side)
                     (note cell side)
                     (if first
                         (%put-cell-group cell code value bit)
                         (%put-cell-place cell 91 (logior bit (%cell-flags cell))))
                     ;; the line comes from the cell above or at the left
                     (when (and (eq name :color) (not first))
                       (%put-cell-place cell 178 (logior (second (assoc side *cell-edges*)) (%group (cell-look cell) 178 0))))))
          ;; all that a line is goes together
          (destructuring-bind (r c side) (first owners)
            (let ((cell (%nth-cell table r c))
                  (values (loop for each in '(:color :weight :hidden)
                                collect (list each (if (eq each name) value (look each))))))
              (note cell side)
              (loop for (each value) in values
                    do (multiple-value-bind (code bit) (%edge-group each side)
                         (%put-cell-group cell code (if (and (eq each :hidden) (eql 0 value)) nil value) bit)
                         (%put-cell-place cell 91 (logior bit (%cell-flags cell)))))))))))

(defun %table-lines (host table)
  "(values ACROSS DOWN): the lines of TABLE as (LINE FROM TO LOOK), from the line number FROM to TO of the other
direction; LOOK is (COLOR WEIGHT HIDDEN). Those that look the same go on."
  (let ((rows (length (table-heights table))) (columns (length (table-widths table))) (own (%bricscad-p)))
    (flet ((look (row column edge)
             (mapcar (lambda (name) (%edge-value host table row column edge name own)) '(:color :weight :hidden)))
           (joined (line looks)
             (let ((pieces '()))
               (loop for look in looks for i from 0
                     do (cond ((null look))
                              ((and pieces (= i (third (first pieces))) (equal look (fourth (first pieces))))
                               (setf (third (first pieces)) (1+ i)))
                              (t (push (list line i (1+ i) look) pieces))))
               (reverse pieces)))
           (inside-p (row column down across)
             ;; both sides are in the same merged cells
             (let ((range (%range-of table row column)))
               (and range (equal range (%range-of table (- row down) (- column across)))))))
      (values
       (loop for line from 0 to rows
             append (joined line (loop for c below columns
                                       collect (cond ((= line rows) (look (1- rows) c :bottom))
                                                     ((and (plusp line) (inside-p line c 1 0)) nil)
                                                     (t (look line c :top))))))
       (loop for line from 0 to columns
             append (joined line (loop for r below rows
                                       collect (cond ((= line columns) (look r (1- columns) :right))
                                                     ((and (plusp line) (inside-p r line 0 1)) nil)
                                                     (t (look r line :left))))))))))

;;; --- The block ---------------------------------------------------------------------------------------------------------

(defun %text-in-cell (host table row column)
  "(values POINT ROOM WIDTH HEIGHT): where the MTEXT of the cell goes, the width it may have, and its size."
  (multiple-value-bind (left bottom right top) (%cell-box host table row column)
    (let* ((cell (%nth-cell table row column)) (alignment (%cell-value host table row cell :alignment))
           (across (mod (1- alignment) 3)) (down (min 2 (floor (1- alignment) 3)))
           (dx (%table-value host table :horizontal-margin)) (dy (%table-value host table :vertical-margin))
           (left (+ left dx)) (right (- right dx)) (bottom (+ bottom dy)) (top (- top dy))
           (angle (%text-rotation cell)) (upright (%upright-p cell)) (room (if upright (- right left) (- top bottom))))
      (multiple-value-bind (width height)
          (%cell-text-size (%cell-text cell) (%num (%cell-value host table row cell :text-height)) room)
        (flet ((between (from to part) (+ from (* 1/2 part (- to from)))))
          (values
           (if (zerop angle)
               (list (between left right across) (between top bottom down) 0.0d0)
               ;; the turned box of the text goes to its side of the cell, and the point is at a side of the text
               (multiple-value-bind (wide tall) (%turned-size cell width height)
                (let* ((x (between (+ left (/ wide 2)) (- right (/ wide 2)) across))
                      (y (between (- top (/ tall 2)) (+ bottom (/ tall 2)) down))
                      (u (* (/ width 2) (1- across))) (v (* (/ height 2) (- 1 down))) (c (cos angle)) (s (sin angle)))
                 (list (+ x (- (* c u) (* s v))) (+ y (* s u) (* c v)) 0.0d0))))
           room width height))))))

(defun %table-parts (host table)
  "The groups of the entities that show TABLE, from its insertion point: the grounds, the texts, the lines."
  (let ((bricscad (%bricscad-p)) (up (list 0.0d0 0.0d0 1.0d0)) (grounds '()) (texts '())
        (ys (%row-lines host table)) (xs (%column-lines table)) (blocks '()))
    (labels ((entity (type marker common groups)
               (append (list (cons 0 type) (cons 100 "AcDbEntity")) common (list (cons 100 marker)) groups))
             (common (color)
               (append (list (cons 8 "0") (cons 62 color)) (unless bricscad (list (cons 440 #x1000000)))))
             (ground (row column cell)
               (when (eql 0 (%cell-value host table row cell :unfilled))
                 (multiple-value-bind (left bottom right top) (%cell-box host table row column)
                   (let ((a (list left top 0.0d0)) (b (list right top 0.0d0)) (c (list left bottom 0.0d0)) (d (list right bottom 0.0d0)))
                     (push (entity "SOLID" "AcDbTrace" (common (%cell-value host table row cell :fill))
                                   (append (if bricscad
                                               (list (cons 10 a) (cons 11 b) (cons 12 c) (cons 13 d))
                                               (list (cons 10 a) (cons 11 c) (cons 12 b) (cons 13 d) (cons 39 0.0d0)))
                                           (list (cons 210 up))))
                           grounds)))))
             (text (row column cell)
               (let ((text (%cell-text cell)) (angle (%text-rotation cell)))
                 (unless (string= text "")
                   (multiple-value-bind (point room width height) (%text-in-cell host table row column)
                     (let ((made (entity "MTEXT" "AcDbMText" (common (%cell-value host table row cell :color))
                                   (append (list (cons 10 point) (cons 40 (%num (%cell-value host table row cell :text-height)))
                                                 (cons 41 room) (cons 46 0.0d0)
                                                 (cons 71 (max 1 (min 9 (%cell-value host table row cell :alignment)))) (cons 72 5)
                                                 (cons 1 text) (cons 7 (%com-string (%cell-value host table row cell :text-style)))
                                                 (cons 210 up)
                                                 (cons 11 (%tidy (list (cos angle) (sin angle) 0.0d0)))
                                                 (cons 42 (if bricscad width 0.0d0)) (cons 43 (if bricscad height 0.0d0))
                                                 (cons 50 angle) (cons 73 1) (cons 44 1.0d0))
                                           (and bricscad (list (cons 75 0)))))))
                       (if bricscad (push made grounds) (push made texts)))))))
             (block-of (row column cell)
               (dolist (part (and (cell-block cell) (%cell-insert-parts host table row column cell (common (%cell-value host table row cell :color)))))
                 (if bricscad (push part grounds) (push part blocks))))
             (line (from to look)
               (destructuring-bind (color weight hidden) look
                 (entity "LINE" "AcDbLine"
                         (list* (cons 8 (if (eql 1 hidden) *definition-points-layer* "0"))
                                (append (let ((look (list (cons 62 (if (eql 1 hidden) 8 color)) (cons 6 "ByBlock"))))
                                          (if bricscad (reverse look) look))
                                        (unless bricscad (list (cons 440 #x1000000)))
                                        (list (cons 370 (if (eql 1 hidden) 0 weight)))))
                         (list (cons 10 from) (cons 11 to) (cons 210 up))))))
      (loop for row in (table-rows table) for r from 0
            do (loop for cell in row for c from 0
                     when (eql 0 (%group (cell-look cell) 173 0))
                       do (ground r c cell) (text r c cell) (block-of r c cell)))
      (multiple-value-bind (across down) (if (and (table-rows table) (table-widths table)) (%table-lines host table) (values nil nil))
        (append (reverse grounds) (reverse texts) (reverse blocks)
                (loop for (line from to look) in across
                      for y = (nth line ys)
                      collect (line (list (nth from xs) y 0.0d0) (list (nth to xs) y 0.0d0) look))
                (loop for (line from to look)
                        in (if bricscad
                               ;; those that begin higher first; of the first row the two sides
                               (stable-sort (copy-list down) #'< :key #'second)
                               down)
                      for x = (nth line xs)
                      collect (line (list x (nth from ys) 0.0d0) (list x (nth to ys) 0.0d0) look))
                (unless bricscad
                  (list (entity "LINE" "AcDbLine"
                                (list (cons 8 *definition-points-layer*) (cons 62 8) (cons 440 #x1000000) (cons 60 1) (cons 370 0))
                                (list (cons 10 (list 0.0d0 0.0d0 0.0d0)) (cons 11 (list 0.0d0 0.0d0 0.0d0)) (cons 210 up))))))))))

(defun %new-table-block (host)
  (%new-dimension-block host nil "*T"))

(defun %table-block-entities (host name)
  "What is in the block NAME of a table, the attributes and the SEQEND of an INSERT after it."
  (loop for entity in (%dimension-block-entities host name)
        when entity
          append (cons entity (loop for handle in (and (eq :insert (entity-handle-kind entity)) (%entity-subentity-handles host entity))
                                    for part = (cador-find-entity-by-handle host handle)
                                    when part collect part))))

(defun %draw-table (host table)
  "Draw TABLE in its block, a new one when it has none. TABLE."
  (let* ((name (%com-string (%group (table-head table) 2)))
         (name (if (and name (cador-find-table-record host :block-record name)) name (%new-table-block host)))
         (parts (with-table-facts (%table-parts host table))) (old (%table-block-entities host name))
         (record (cador-find-table-record host :block-record name)))
    (setf (table-head table) (%put-group (%put-group (table-head table) 2 name) 343 (symbol-table-record-id record)))
    (when (some (lambda (part) (equal *definition-points-layer* (%group part 8))) parts)
      (%ensure-layer host *definition-points-layer*))
    ;; what is there stays the same entity when it is of the same type
    (let ((kept (and (= (length old) (length parts))
                     (every (lambda (entity part) (equalp (%entity-type entity) (%group part 0))) old parts)))
          (insert nil))
      (unless kept (dolist (entity old) (setf (entity-handle-deleted-p entity) t)))
      (loop for part in parts
            for data = (if (member (%group part 0) '("ATTRIB" "SEQEND") :test #'equal)
                           (append part (list (cons 330 (entity-handle-id insert))))
                           part)
            for entity = (if kept
                             (let ((entity (pop old)))
                               (setf (entity-handle-data entity) (cons (cons 5 (entity-handle-id entity)) data))
                               entity)
                             (clautolisp.drawing:add-entity (cador-active-drawing host) data :block name))
            when (equal "INSERT" (%group part 0)) do (setf insert entity)))
    table))

(defvar *tables-not-regenerated* (clautolisp.autolisp-runtime:make-weak-key-eq-hash-table)
  "The tables whose RegenerateTableSuppressed is true.")

(defun %not-regenerated-p (entity) (and *tables-not-regenerated* (gethash entity *tables-not-regenerated*)))

(defun %change-table (host entity table)
  "Give ENTITY what TABLE has become, and draw it. NIL."
  (funcall '%refresh-table-fields host table)
  (unless (%bricscad-p)
    (dolist (row (table-rows table))
      (dolist (cell row)
        (when (eql 3 (%group (cell-value cell) 93)) (setf (cell-value cell) (%put-group (cell-value cell) 93 7))))))
  (unless (%not-regenerated-p entity) (%draw-table host (%fit-table host table)))
  (%change-entity entity (%table-groups table)))

(defmacro with-changed-table ((table) &body body)
  "Do BODY, with HOST and ENTITY bound, on the TABLE of ENTITY, then give it to ENTITY."
  `(let ((,table (%table-of (copy-tree (entity-handle-data entity)))))
     ,@body
     (%change-table host entity ,table)))

(defun %entmade-table (host data)
  "The groups DATA of a table given to ENTMAKE, drawn when its block is not there."
  (if (and (member 141 data :key #'car) (member 142 data :key #'car)
           (not (cador-find-table-record host :block-record (%com-string (%group data 2 "")))))
      (%table-groups (%draw-table host (%table-of data)))
      data))

(defun %entmodded-table (host data)
  "ENTMOD: a text that was changed in its group 1 alone is the one shown."
  (let ((table (%table-of data)))
    (dolist (row (table-rows table))
      (dolist (cell row)
        (let ((value (cell-value cell)))
          (when (and (eql 4 (%group value 90)) (%group value 1))
            (setf (cell-value cell) (%put-group value 302 (%com-string (%group value 1))))))))
    (%table-groups (%draw-table host (%fit-table host table)))))

(defun %own-table-block (host entity)
  "Give the table ENTITY, a copy, a block of its own."
  (setf (entity-handle-data entity)
        (%table-groups (%draw-table host (let ((table (%table-of (entity-handle-data entity))))
                                           (setf (table-head table) (%put-group (table-head table) 2 ""))
                                           table)))))

;;; --- AddTable ------------------------------------------------------------------------------------------------------------

(defun %add-table (host owner point rows columns height width &optional style-name)
  (declare (ignore owner))
  (let ((point (%point-argument point "AddTable")) (rows (%com-plain rows)) (columns (%com-plain columns))
        (height (%number-argument height "AddTable")) (width (%number-argument width "AddTable")))
    (when (and (< height 0) (not (%bricscad-p)))
      (%report-member "a height of less than 0 for the rows of a table" "as high as they must be" "an error")
      ;; probe-odd-method-arguments-2.lsp, 2026-12-30
      (setf height 1d-3))
    (unless (and (integerp rows) (integerp columns) (plusp rows) (plusp columns) (plusp height) (plusp width))
      (%invalid-argument "AddTable" "size"))
    (let* ((style (or (%table-style-handle host (or style-name (%sysvar-value host "CTABLESTYLE" nil) "Standard"))
                      (%table-style-handle host "Standard")))
           (table (make-table
                   :head (append (%entity-head host "ACAD_TABLE" "AcDbBlockReference")
                                 (list (cons 2 "") (cons 10 point) (cons 41 1.0d0) (cons 42 1.0d0) (cons 43 1.0d0)
                                       (cons 50 0.0d0) (cons 70 0) (cons 71 0) (cons 44 0.0d0) (cons 45 0.0d0)
                                       (cons 210 (list 0.0d0 0.0d0 1.0d0)) (cons 100 "AcDbTable"))
                                 (unless (%bricscad-p) (list (cons 280 0)))
                                 (and style (list (cons 342 style)))
                                 (list (cons 343 "") (cons 11 (list 1.0d0 0.0d0 0.0d0)) (cons 90 22) (cons 91 rows)
                                       (cons 92 columns) (cons 93 0) (cons 94 0) (cons 95 0) (cons 96 0)))
                   :heights (make-list rows :initial-element height) :widths (make-list columns :initial-element width)
                   :rows (loop repeat rows collect (loop repeat columns collect (%empty-cell))))))
      (when (eq :title (%row-type host table 0)) (%put-ranges table (list (list 0 0 0 (1- columns)))))
      (%table-groups (%draw-table host (%fit-table host table))))))

;;; --- The place of a table ----------------------------------------------------------------------------------------------------

(defun %table-reference (data)
  "The groups of an INSERT that is where the table DATA is."
  (let* ((normal (%3d (%group data 210 '(0 0 1))))
         (way (%world->plane (%plane-axes normal) (%3d (%group data 11 '(1 0 0))))))
    (list (cons 0 "INSERT") (cons 2 (%com-string (%group data 2 ""))) (cons 10 (%3d (%group data 10 '(0 0 0))))
          (cons 50 (atan (second way) (first way))) (cons 210 normal))))

(defun %table-motion (host data) (values (%insert-motion host (%table-reference data))))

(defun %table-points (host data)
  "The corners of the table DATA, in the world."
  (let* ((table (%table-of data)) (motion (%table-motion host data)) (wide (%total (table-widths table)))
         (tall (first (last (%row-lines host table)))))
    (loop for (x y) in (list (list 0.0d0 0.0d0) (list wide 0.0d0) (list wide tall) (list 0.0d0 tall))
          collect (%move-point motion (list x y 0.0d0)))))

(defun %table-segments (host data)
  "The lines of the table DATA, for a pick."
  (let* ((table (%table-of data)) (motion (%table-motion host data)) (xs (%column-lines table)) (ys (%row-lines host table)))
    (flet ((segment (x0 y0 x1 y1)
             (mapcar (lambda (point) (%xy (%move-point motion point))) (list (list x0 y0 0.0d0) (list x1 y1 0.0d0)))))
      (multiple-value-bind (across down) (%table-lines host table)
        (append (loop for (line from to) in across collect (segment (nth from xs) (nth line ys) (nth to xs) (nth line ys)))
                (loop for (line from to) in down collect (segment (nth line xs) (nth from ys) (nth line xs) (nth to ys))))))))

(defun %moved-table (host data motion)
  "The groups DATA of a table after MOTION. One made larger or smaller has the sizes of its own."
  (let* ((scale (motion-scale motion)) (normal (%3d (%group data 210 '(0 0 1)))) (plane (%plane-motion motion normal))
         (start (member '(100 . "AcDbBlockReference") data :test #'equal))
         (way (%vunit (%move-vector motion (%3d (%group data 11 '(1 0 0))))))
         (moved (append (ldiff data start) (%put-groups start 10 (funcall (plane-point plane) (%3d (%group data 10 '(0 0 0))))
                                                              11 (%tidy way))))
         (moved (%put-normal moved (plane-normal plane))))
    (if (< (abs (- scale 1)) 1d-12)
        moved
        (let ((table (%table-of moved)))
          (dolist (name '(:horizontal-margin :vertical-margin))
            (%put-own table name (* scale (%table-value host table name))))
          (loop for row in (table-rows table) for r from 0
                do (dolist (cell row)
                     (when (cell-block cell) (%put-block-scale cell (* scale (%cell-block-scale cell))))
                     (%put-cell-value cell :text-height (* scale (%num (%cell-value host table r cell :text-height))))))
          (unless (%bricscad-p)
            (dolist (type *row-types*)
              (%put-own table (list :text-height type) (* scale (%num (%type-value host table type :text-height))))))
          (setf (table-widths table) (mapcar (lambda (width) (* scale width)) (table-widths table))
                (table-heights table) (mapcar (lambda (height) (* scale height)) (table-heights table)))
          (%table-groups (%draw-table host (%fit-table host table)))))))

(defun %explode-table (host entity)
  "The texts, the grounds and the lines of the table ENTITY, beside it."
  (let ((motion (%table-motion host (entity-handle-data entity))))
    (loop for part in (%dimension-block-entities host (%com-string (%entity-group-value entity 2)))
          unless (or (null part) (eql 1 (%entity-group-value part 60)))
            collect (let ((new (%clone-entity-with-run host part :signal nil :block (entity-handle-block entity))))
                      (let ((*pending-modified-entities* '())) (%move-entity host new motion))
                      (%inherit-from-insert new entity)
                      (%signal-entity-appended new)
                      new))))

;;; --- The methods of the cells ------------------------------------------------------------------------------------------------

(defun %entity-table (entity) (%table-of (entity-handle-data entity)))

(defun %cell-argument (table row column method)
  "The cell ROW COLUMN, and its numbers."
  (let ((r (%index-argument row (length (table-heights table)) method))
        (c (%index-argument column (length (table-widths table)) method)))
    (values (%nth-cell table r c) r c)))

;;; A column less than 0 stands for the whole row in the alignment and the height of the text; a row less than 0 for the table, of which
;;; the cells show nothing (probe-odd-method-arguments-6.lsp, 2027-01-01).

(defun %place-of-cells (table row column method)
  "What ROW and COLUMN are: :CELL, :ROW, :COLUMN for a row less than 0, :TABLE for both, or :NONE; an error when they are no integers, and on
BricsCAD for :NONE and what is less than -1."
  (let ((r (%com-plain row)) (c (%com-plain column)))
    (unless (and (integerp r) (integerp c)) (%index-error method (if (integerp r) column row)))
    (when (and (%bricscad-p) (or (< r -1) (< c -1))) (%index-error method (if (< r -1) row column)))
    (cond ((or (<= (length (table-heights table)) r) (<= (length (table-widths table)) c))
           (%table-divergence "a cell beyond the table" "its text is 0.18 high and in the upper left" "an error")
           (if (%bricscad-p) (%index-error method (if (<= (length (table-heights table)) r) row column)) :none))
          ((and (minusp r) (minusp c)) :table)
          ((minusp r) :column)
          ((minusp c) :row)
          (t :cell))))

(defun %table-divergence (given autocad bricscad)
  (clautolisp.autolisp-runtime:report-vendor-divergence "table" "vlax-invoke-method" given autocad bricscad))

(defun %cell-or-nil (entity row column)
  (unless (integerp (%com-plain row)) (%index-error "GetText" row))
  (unless (integerp (%com-plain column)) (%index-error "GetText" column))
  (handler-case (%cell-argument (%entity-table entity) row column "cell")
    (clautolisp.autolisp-runtime:autolisp-runtime-error () nil)))

(defun %table-get-text (host entity row column &optional content)
  (declare (ignore host))
  (let ((cell (%cell-or-nil entity row column)))
    (%al-string (cond ((null cell) "") ((funcall '%further-content entity row column content)) (t (%cell-text cell))))))

(defun %table-set-text (host entity row column text)
  (funcall '%check-editable host entity row column 3)
  (with-changed-table (table)
    (funcall '%cell-take-text host table (%cell-argument table row column "SetText") (%string-argument text) nil)))

(defun %table-set-text-string (host entity row column content text)
  (unless (funcall '%put-further-content entity row column content (%string-argument text))
    (%table-set-text host entity row column text)))

(defun %table-get-value (host entity row column)
  (declare (ignore host))
  (let ((value (cell-value (%cell-argument (%entity-table entity) row column "GetCellValue"))))
    ;; an empty cell may have a type
    (case (if (or (assoc 91 value) (assoc 140 value) (assoc 1 value)) (%group value 90 0) 0)
      (1 (%com-variant :long (%group value 91 0)))
      (2 (%com-variant :double (%num (%group value 140 0.0d0))))
      (4 (%com-variant :string (%al-string (%com-string (%group value 1 "")))))
      (t (%com-variant :empty nil)))))

(defun %table-set-value (host entity row column value)
  (funcall '%check-editable host entity row column 3)
  (with-changed-table (table)
    (let ((plain (%com-plain value)))
      ;; the value of no variant (probe-odd-method-arguments-12.lsp, 2027-01-01)
      (when (or (null plain) (%com-true-p plain) (and (integerp value) (%bricscad-p)))
        (%table-divergence "SetCellValue of an integer, a boolean or nil in no variant" "the number, 1, or an empty cell" "an error")
        (when (%bricscad-p) (%invalid-argument "SetCellValue" "value"))
        (setf plain (if (null plain) "" 1)))
      (when (realp plain) (%check-number-fits (%cell-argument table row column "SetCellValue")))
      (unless (or (stringp plain) (realp plain)) (%invalid-argument "SetCellValue" "value"))
      (%put-cell-content (%cell-argument table row column "SetCellValue") plain))))

(defun %table-cell-type (host entity row column)
  (declare (ignore host))
  (cond ((%cell-or-nil entity row column) (if (cell-block (%cell-or-nil entity row column)) 2 1))
        (t (%table-divergence "GetCellType of a cell that is not there" "0" "an error")
           (if (%bricscad-p) (%index-error "GetCellType" row) 0))))

(defun %cell-type-as-said (host entity row column)
  "GetCellType: BricsCAD keeps what SetCellType said."
  (let ((type (%table-cell-type host entity row column)))
    (or (and (eql 1 type) (%bricscad-p) (funcall '%table-note entity (funcall '%cell-key :type entity row column "GetCellType"))) type)))

(defun %cell-reader (method name &optional (convert #'identity))
  (lambda (host entity row column)
    (let* ((table (%entity-table entity))
           (place (if (member name '(:alignment :text-height)) (%place-of-cells table row column method) :cell)))
      (case place
        ((:cell :row)
         (multiple-value-bind (cell r) (%cell-argument table row (if (eq place :row) 0 column) method)
           (funcall convert (%cell-value host table r cell name))))
        (t (if (eq name :alignment) 1 0.18d0))))))

(defun %alignment-argument (value method)
  (let ((number (%com-plain value)))
    (cond ((and (integerp number) (<= 1 number 9)) number)
          ((not (integerp number)) (%invalid-argument method "alignment"))
          (t (%table-divergence "an alignment that is none" "an error" "it is kept")
             (if (%bricscad-p) number (%invalid-argument method "alignment"))))))

(defun %height-argument (value method)
  (let ((number (%number-argument value method))) (if (plusp number) number (%invalid-argument method "height"))))

(defun %style-argument (host value method)
  (let ((name (%string-argument value)))
    (if (cador-find-table-record host :style name) name (%invalid-argument method "text style"))))

(defun %color-argument (host value method) (gethash "ColorIndex" (%color-properties host value method)))

(defun %color-object (host index) (com-object->vla (%color-of host index nil)))

(defun %cell-writer (method name convert)
  "The method that gives a cell NAME, what CONVERT makes of the value, called with the host, the value and METHOD."
  (lambda (host entity row column value)
    (let ((new (funcall convert host value method)))
      (with-changed-table (table)
       (block put
        (when (member name '(:alignment :text-height))
          (case (%place-of-cells table row column method)
            (:row (dolist (cell (nth (%com-plain row) (table-rows table))) (%put-cell-value cell name new))
             (return-from put nil))
            (:column
             (when (and (eq name :text-height) (%bricscad-p))
               (dolist (cells (table-rows table)) (%put-cell-value (nth (%com-plain column) cells) name new)))
             (return-from put nil))
            (:table (return-from put nil))))
        (multiple-value-bind (cell r) (%cell-argument table row column method)
          (unless (and (eq name :text-style) (equalp new (%com-string (%cell-value host table r cell name))))
            (%put-cell-value cell name new))))))))

(defun %put-cell-ground (host table row cell fill)
  "Give CELL the ground of the color FILL, or none with NIL."
  (cond (fill (%put-cell-value cell :fill fill) (%put-cell-value cell :unfilled 0))
        ((eql 1 (%type-value host table (%row-type host table row) :unfilled))
         (%put-cell-value cell :fill nil) (%put-cell-value cell :unfilled nil))
        (t (%put-cell-value cell :unfilled 1))))

(defun %cell-set-ground (host entity row column color)
  (let ((index (%color-argument host color "SetCellBackgroundColor")))
    (with-changed-table (table)
      (multiple-value-bind (cell r) (%cell-argument table row column "SetCellBackgroundColor")
        (%put-cell-ground host table r cell index)))))

(defun %cell-set-no-ground (host entity row column none)
  (let ((none (%com-boolean-in none "SetCellBackgroundColorNone")))
    (with-changed-table (table)
      (multiple-value-bind (cell r) (%cell-argument table row column "SetCellBackgroundColorNone")
        (%put-cell-ground host table r cell (if none nil (%cell-value host table r cell :fill)))))))

(defparameter *text-turns* (list 0.0d0 (/ pi 2) pi (* 3/2 pi)) "The TextRotation of a cell, 0 to 3, as an angle.")

(defun %cell-rotation (host entity row column)
  (declare (ignore host))
  (let ((angle (%text-rotation (%cell-argument (%entity-table entity) row column "GetTextRotation"))))
    (or (position angle *text-turns* :test (lambda (a b) (< (abs (- a b)) 1d-3)))
        (progn (%table-divergence "GetTextRotation of another angle" "-1" "0") (if (%bricscad-p) 0 -1)))))

(defun %cell-set-rotation (host entity row column turn)
  (let ((turn (%com-plain turn)))
    (when (eql turn -1)
      (%table-divergence "SetTextRotation of -1" "an error" "nothing is done")
      (when (%bricscad-p) (return-from %cell-set-rotation nil)))
    (unless (and (integerp turn) (<= 0 turn 3)) (%invalid-argument "SetTextRotation" "rotation"))
    (with-changed-table (table)
      ;; the column -1 is the whole row
      (if (eql -1 (%com-plain column))
          (dolist (cell (nth (%index-argument row (length (table-heights table)) "SetTextRotation") (table-rows table)))
            (%put-cell-place cell 145 (nth turn *text-turns*)))
          (%put-cell-place (%cell-argument table row column "SetTextRotation") 145 (nth turn *text-turns*))))))

(defun %one-edge (mask method)
  "The edge of the MASK, the first one when there are several."
  (or (first (find-if (lambda (row) (and (integerp mask) (logtest (second row) mask))) *cell-edges*))
      (%invalid-argument method "edge")))

(defun %edge-reader (method name convert)
  (lambda (host entity row column mask)
    (let ((table (%entity-table entity)))
      (multiple-value-bind (cell r c) (%cell-argument table row column method)
        (declare (ignore cell))
        (funcall convert host (%edge-value host table r c (%one-edge (%com-plain mask) method) name))))))

(defun %edge-writer (method name convert)
  (lambda (host entity row column mask value)
    (let ((mask (%com-plain mask)) (new (funcall convert host value method)))
      (%one-edge mask method)
      (with-changed-table (table)
        (multiple-value-bind (cell r c) (%cell-argument table row column method)
          (declare (ignore cell))
          (loop for (edge bit) in *cell-edges*
                when (logtest bit mask) do (%put-edge host table r c edge name new)))))))

(defun %edge-shown (host entity row column mask)
  "GetCellGridVisibility; that of BricsCAD tells whether the line is hidden."
  (let ((shown (funcall (%edge-reader "GetCellGridVisibility" :hidden (lambda (host hidden) (declare (ignore host)) (eql 0 hidden)))
                        host entity row column mask)))
    (%table-divergence "GetCellGridVisibility" "true for a line that is shown" "true for a hidden line")
    (%vlax-boolean (if (%bricscad-p) (not shown) shown))))

(defun %weight-argument (host value method)
  (declare (ignore host))
  (let ((weight (%com-plain value)))
    (if (member weight *line-weights*) weight (%invalid-argument method "lineweight"))))

(defun %hidden-argument (host value method) (declare (ignore host)) (if (%com-boolean-in value method) 0 1))

(defun %cell-in-world (host entity points) (mapcar (lambda (point) (%move-point (%table-motion host (entity-handle-data entity)) point)) points))

(defun %cell-extents (host entity row column outer)
  "GetCellExtents: the corners of the cell, of the room inside its margins unless OUTER."
  (let ((table (%entity-table entity)))
    (multiple-value-bind (cell r c) (%cell-argument table row column "GetCellExtents")
      (declare (ignore cell))
      (let ((range (%range-of table r c)))
        (multiple-value-bind (left bottom right top) (%cell-box host table (if range (first range) r) (if range (third range) c))
          (unless (%com-boolean-in outer "GetCellExtents")
            (let ((dx (%table-value host table :horizontal-margin)) (dy (%table-value host table :vertical-margin)))
              (incf left dx) (decf right dx) (incf bottom dy) (decf top dy)))
          (%points-variant (%cell-in-world host entity
                                           (loop for (x y) in (list (list left top) (list right top) (list left bottom) (list right bottom))
                                                 collect (list x y 0.0d0)))))))))

(defun %attachment-point (host entity row column)
  "GetAttachmentPoint; on AutoCAD that of a table without any change is its insertion point."
  (let ((table (%entity-table entity)))
    (multiple-value-bind (cell r c) (%cell-argument table row column "GetAttachmentPoint")
      (let* ((range (%range-of table r c)) (new (eql 3 (%group (cell-value cell) 93))))
        (when new
          (%table-divergence "GetAttachmentPoint in a table nothing was put in" "the insertion point of the table" "the place of the text"))
        (%point-variant
         (first (%cell-in-world host entity
                                (list (if (and new (not (%bricscad-p)))
                                          (list 0.0d0 0.0d0 0.0d0)
                                          (%text-in-cell host table (if range (first range) r) (if range (third range) c)))))))))))

(defun %place-in-table (host entity point)
  "(X Y) of the POINT of the drawing, from the insertion point along the rows and the columns."
  (let* ((data (entity-handle-data entity)) (origin (%move-point (%table-motion host data) (list 0.0d0 0.0d0 0.0d0)))
         (way (%vunit (%3d (%group data 11 '(1 0 0))))) (up (%cross-product (%3d (%group data 210 '(0 0 1))) way))
         (from (%v- point origin)))
    (list (%dot-product from way) (%dot-product from up))))

(defun %hit-test (host entity point view)
  "HitTest(Point, View, Row, Column): (ROW COLUMN HIT)."
  (declare (ignore view))
  (destructuring-bind (x y &aux (table (%entity-table entity))) (%place-in-table host entity (%point-argument point "HitTest"))
    (flet ((between (value lines)
             (loop for (a b) on lines for i from 0 while b
                   when (<= (min a b) value (max a b)) return i)))
      (let ((row (between y (%row-lines host table))) (column (between x (%column-lines table))))
        (if (and row column) (list row column (%vlax-boolean t)) (list -1 -1 (%vlax-boolean nil)))))))

;;; --- The methods of the rows and the columns ------------------------------------------------------------------------------------

(defun %table-row-height (host entity row)
  (declare (ignore host))
  (let ((index (%com-plain row)) (all (table-heights (%entity-table entity))))
    (if (and (integerp index) (not (< -1 index (length all))))
        0.0d0
        (nth (%index-argument row (length all) "GetRowHeight") all))))

(defun %table-set-row-height (host entity row height)
  (let ((height (%height-argument height "SetRowHeight")))
    (with-changed-table (table)
      (setf (table-heights table)
            (%replace-at (table-heights table) (%index-argument row (length (table-heights table)) "SetRowHeight") height)))))

(defun %table-least-row-height (host entity row)
  (let ((table (%entity-table entity)))
    (%minimum-height host table (%index-argument row (length (table-heights table)) "GetMinimumRowHeight"))))

(defun %table-column-width (host entity column)
  (declare (ignore host))
  (let ((index (%com-plain column)) (all (table-widths (%entity-table entity))))
    (if (and (integerp index) (not (< -1 index (length all))))
        0.0d0
        (nth (%index-argument column (length all) "GetColumnWidth") all))))

(defun %table-set-column-width (host entity column width)
  (let ((width (%height-argument width "SetColumnWidth")))
    (with-changed-table (table)
      (setf (table-widths table)
            (%replace-at (table-widths table) (%index-argument column (length (table-widths table)) "SetColumnWidth") width)))))

(defun %table-row-type (host entity row)
  (let ((table (%entity-table entity)))
    (%row-type-number (%row-type host table (%index-argument row (length (table-heights table)) "GetRowType")))))

(defun %copied-cell (cell)
  "A cell that looks like CELL, empty."
  (let ((new (make-cell :look (copy-tree (cell-look cell)) :value (%empty-value))))
    (%put-cell-place new 91 (logandc2 (%cell-flags new) +cell-has-content+))
    (%put-cell-place new 171 1)
    (%put-cell-place new 174 0)
    new))

(defvar *like-others* nil "True while columns are put in that look like another one.")

(defun %shifted-range (range at count axis size)
  "The merged cells RANGE after COUNT rows (AXIS 0) or columns (AXIS 2) are put before AT. The cells over all SIZE of them
go on on AutoCAD when it is after the last one."
  (let ((range (copy-list range)))
    (symbol-macrolet ((from (nth axis range)) (to (nth (1+ axis) range)))
      (let ((whole (and (= axis 2) (= 0 from) (= to (1- size)))))
        (cond ((and *like-others* whole (if (%bricscad-p) (= at to) (= at 0)))
               ;; what is over all the columns: a new first one goes in it on AutoCAD, one before the last does not on BricsCAD
               (%table-divergence "InsertColumnsAndInherit by cells merged over all the columns" "they go on" "not before the first and the last one")
               (unless (%bricscad-p) (incf to count)))
              (t
               (when (or (< at (1+ to)) (and (not (%bricscad-p)) (= at size) whole))
                 (incf to count))
               (when (<= at from) (incf from count))))))
    range))

(defun %insert-table-rows (host table at count height &optional like)
  "Put COUNT rows of HEIGHT before the row AT, which look like the row LIKE."
  (declare (ignore host))
  (let ((ranges (mapcar (lambda (range) (%shifted-range range at count 0 (length (table-heights table)))) (%table-ranges table)))
        (new (loop repeat count
                   collect (loop for cell in (if like (nth like (table-rows table)) (table-widths table))
                                 collect (if like (%copied-cell cell) (%empty-cell))))))
    (setf (table-heights table) (append (subseq (table-heights table) 0 at) (make-list count :initial-element height)
                                        (nthcdr at (table-heights table)))
          (table-rows table) (append (subseq (table-rows table) 0 at) new (nthcdr at (table-rows table))))
    (%put-ranges table ranges)))

(defun %insert-table-columns (host table at count width &optional like)
  (declare (ignore host))
  (let ((ranges (mapcar (lambda (range) (%shifted-range range at count 2 (length (table-widths table)))) (%table-ranges table))))
    (setf (table-widths table) (append (subseq (table-widths table) 0 at) (make-list count :initial-element width)
                                       (nthcdr at (table-widths table)))
          (table-rows table) (loop for row in (table-rows table)
                                   collect (append (subseq row 0 at)
                                                   (loop repeat count
                                                         collect (if like (%copied-cell (nth like row)) (%empty-cell)))
                                                   (nthcdr at row))))
    (%put-ranges table ranges)))

(defun %place-argument (value count method)
  "Where new rows or columns go: after the last one for a number too great or less than 0."
  (let ((place (%com-plain value)))
    (unless (integerp place) (%index-error method value))
    (if (<= 0 place count) place count)))

(defun %new-size-argument (value method)
  "The height or the width VALUE of new rows or columns: not 0; one less than 0 becomes the least there can be."
  (let ((size (%number-argument value method)))
    (if (zerop size) (%invalid-argument method "size") size)))

(defun %count-argument (value method)
  (let ((count (%com-plain value)))
    (if (and (integerp count) (plusp count)) count (%invalid-argument method "number"))))

(defun %table-insert-rows (host entity row height count)
  (let ((height (%new-size-argument height "InsertRows")) (count (%count-argument count "InsertRows")))
    (with-changed-table (table)
      (let ((at (%place-argument row (length (table-heights table)) "InsertRows")))
        (%insert-table-rows host table at count height)
        (funcall '%shift-table-notes entity 1 at count)))))

(defun %like-argument (like count method)
  "The number of the row or the column to look like, or NIL for none of them."
  (let ((index (%com-plain like)))
    (unless (integerp index) (%index-error method like))
    (when (minusp index)
      (%table-divergence (format nil "~A like one less than 0" method) "an error" "like none")
      (unless (%bricscad-p) (%index-error method like)))
    (and (< -1 index count) index)))

(defun %table-insert-rows-like (host entity row like count)
  (let ((count (%count-argument count "InsertRowsAndInherit")))
    (with-changed-table (table)
      (let* ((size (length (table-heights table))) (like (%like-argument like size "InsertRowsAndInherit"))
             (at (%place-argument row size "InsertRowsAndInherit"))
             (merged (and like (remove-if-not (lambda (range) (and (eql like (first range)) (eql like (second range)))) (%table-ranges table)))))
        (%insert-table-rows host table at count (nth (or like (1- size)) (table-heights table)) like)
        ;; cells that are merged in the row are so in the new ones
        (when merged
          (%put-ranges table (append (%table-ranges table)
                                     (loop for row from at repeat count
                                           append (loop for (nil nil from to) in merged collect (list row row from to))))))
        (funcall '%shift-table-notes entity 1 at count)))))

(defun %table-insert-columns (host entity column width count)
  (let ((width (%new-size-argument width "InsertColumns")) (count (%count-argument count "InsertColumns")))
    (with-changed-table (table)
      (let ((at (%place-argument column (length (table-widths table)) "InsertColumns")))
        (%insert-table-columns host table at count width)
        (funcall '%shift-table-notes entity 2 at count)))))

(defun %table-insert-columns-like (host entity column like count)
  (let ((count (%count-argument count "InsertColumnsAndInherit")))
    (with-changed-table (table)
      (let ((like (%index-argument like (length (table-widths table)) "InsertColumnsAndInherit"))
            (at (%place-argument column (length (table-widths table)) "InsertColumnsAndInherit")))
        (let ((*like-others* t)) (%insert-table-columns host table at count (nth like (table-widths table)) like))
        (funcall '%shift-table-notes entity 2 at count)))))

(defun %cut-range (range at end axis)
  "RANGE without the rows (AXIS 0) or the columns (AXIS 2) from AT to before END, or NIL."
  (let* ((range (copy-list range)) (from (nth axis range)) (to (nth (1+ axis) range))
         (left (loop for i from from to to unless (and (<= at i) (< i end)) collect (if (<= end i) (- i (- end at)) i))))
    (when left
      (setf (nth axis range) (first left) (nth (1+ axis) range) (first (last left)))
      range)))

(defun %without-part (list at end) (append (subseq list 0 at) (nthcdr end list)))

(defun %removed-part (at count size method)
  "(values FROM END) of the COUNT rows or columns to remove: those that are there (probe-odd-method-arguments-6.lsp, 2027-01-01)."
  (let* ((from (%index-argument at size method)) (number (%com-plain count)))
    (when (and (integerp number) (<= number 0))
      (%table-divergence (format nil "~A of none" method) "an error" "nothing changes")
      (when (%bricscad-p) (return-from %removed-part (values from from))))
    (let ((end (+ from (%count-argument count method))))
      (when (and (= 0 from) (= size end)) (%index-error method count))
      (when (and (= 0 from) (< size end))
        (%table-divergence (format nil "~A of more than there are" method) "all are removed" "an error")
        (when (%bricscad-p) (%index-error method count)))
      (values from (min end size)))))

(defun %table-delete-rows (host entity row count)
  (with-changed-table (table)
    (multiple-value-bind (from end) (%removed-part row count (length (table-heights table)) "DeleteRows")
      (let ((ranges (remove nil (mapcar (lambda (range) (%cut-range range from end 0)) (%table-ranges table))))
            (gone (loop for r from from below end collect (%row-type host table r))))
        ;; the next row does not become the title
        (when (member :title gone) (%put-own table :title-suppressed 1))
        (when (member :header gone) (%put-own table :header-suppressed 1))
        (setf (table-heights table) (%without-part (table-heights table) from end)
              (table-rows table) (%without-part (table-rows table) from end))
        (funcall '%shift-table-notes entity 1 from (- from end))
        (%put-ranges table ranges)))))

(defun %table-delete-columns (host entity column count)
  (with-changed-table (table)
    (multiple-value-bind (from end) (%removed-part column count (length (table-widths table)) "DeleteColumns")
      (let ((ranges (remove nil (mapcar (lambda (range) (%cut-range range from end 2)) (%table-ranges table)))))
        (setf (table-widths table) (%without-part (table-widths table) from end)
              (table-rows table) (mapcar (lambda (row) (%without-part row from end)) (table-rows table)))
        (funcall '%shift-table-notes entity 2 from (- from end))
        (%put-ranges table ranges)))))

(defun %range-arguments (table row0 row1 column0 column1 method)
  (let ((r0 (%index-argument row0 (length (table-heights table)) method)) (r1 (%index-argument row1 (length (table-heights table)) method))
        (c0 (%index-argument column0 (length (table-widths table)) method)) (c1 (%index-argument column1 (length (table-widths table)) method)))
    (unless (and (<= r0 r1) (<= c0 c1)) (%invalid-argument method "range"))
    (list r0 r1 c0 c1)))

(defun %range-over (a b)
  "The least range with the ranges A and B."
  (list (min (first a) (first b)) (max (second a) (second b)) (min (third a) (third b)) (max (fourth a) (fourth b))))

(defun %ranges-meet-p (a b)
  (and (<= (first a) (second b)) (<= (first b) (second a)) (<= (third a) (fourth b)) (<= (third b) (fourth a))))

(defun %table-merge (host entity row0 row1 column0 column1)
  "MergeCells: AutoCAD drops the texts of the cells but the first."
  (with-changed-table (table)
    (let ((range (%range-arguments table row0 row1 column0 column1 "MergeCells")))
      (destructuring-bind (r0 r1 c0 c1) range
        ;; merged cells must be wholly in the new ones
        (dolist (other (%table-ranges table))
          (when (and (%ranges-meet-p range other) (not (equal other (%range-over range other))) (not (equal range (%range-over range other))))
            (%invalid-argument "MergeCells" "range")))
        (loop for r from r0 to r1
              do (loop for c from c0 to c1
                       unless (or (and (= r r0) (= c c0)) (string= "" (%cell-text (%nth-cell table r c))))
                         do (%table-divergence "MergeCells of cells with texts" "the texts of all but the first go" "they stay, not shown")
                            (unless (%bricscad-p) (%put-cell-content (%nth-cell table r c) "")))))
      (%put-ranges table (cons range (remove-if (lambda (other) (%ranges-meet-p range other)) (%table-ranges table)))))))

(defun %unmerge-range (table row0 row1 column0 column1)
  "The range of UnmergeCells: its ends may be exchanged, and go beyond the table on AutoCAD."
  (let ((numbers (mapcar #'%com-plain (list row0 row1 column0 column1))) (rows (length (table-heights table))) (columns (length (table-widths table))))
    (loop for number in numbers for count in (list rows rows columns columns)
          do (unless (and (integerp number) (<= 0 number)) (%index-error "UnmergeCells" number))
             (when (<= count number)
               (%table-divergence "UnmergeCells beyond the table" "the cells that are there" "an error")
               (when (%bricscad-p) (%index-error "UnmergeCells" number))))
    (destructuring-bind (r0 r1 c0 c1) numbers (list (min r0 r1) (max r0 r1) (min c0 c1) (max c0 c1)))))

(defun %table-unmerge (host entity row0 row1 column0 column1)
  (with-changed-table (table)
    (let ((range (%unmerge-range table row0 row1 column0 column1)))
      (%put-ranges table (remove-if (lambda (other) (%ranges-meet-p range other)) (%table-ranges table))))))

(defun %table-merged-p (host entity row column)
  "IsMergedCell: (FIRST-ROW LAST-ROW FIRST-COLUMN LAST-COLUMN MERGED); 0 without."
  (declare (ignore host))
  (let ((table (%entity-table entity)))
    (multiple-value-bind (cell r c) (%cell-argument table row column "IsMergedCell")
      (declare (ignore cell))
      (let ((range (%range-of table r c)))
        (append (or range (list 0 0 0 0)) (list (%vlax-boolean (and range t))))))))

;;; --- What the rows of a type are ------------------------------------------------------------------------------------------------------

(defun %types-of-mask (mask method)
  "The row types of MASK: 1 the data, 2 the title, 4 the header."
  (let ((mask (%com-plain mask)))
    (or (and (integerp mask)
             (loop for type in *row-types* when (logtest (%row-type-number type) mask) collect type))
        (%invalid-argument method "row type"))))

(defun %several-types-p (entity mask name)
  "Whether MASK is not that of one type of rows for the alignment or the height of the texts of a table."
  (and (eq :acad_table (entity-handle-kind entity)) (member name '(:alignment :text-height))
       (integerp (%com-plain mask)) (not (member (%com-plain mask) '(1 2 4)))))

(defun %value-of-several-types (mask name method)
  "What GetAlignment or GetTextHeight gives for a MASK of no type or of several (probe-odd-method-arguments-6.lsp, 2027-01-01)."
  (%table-divergence (format nil "~A of no type of rows, or of several" method) "1, or 0.18" "1 or an error, or 0.0")
  (cond ((not (%bricscad-p)) (if (eq name :alignment) 1 0.18d0))
        ((eq name :text-height) 0.0d0)
        ((member (%com-plain mask) '(-1 0 3)) 1)
        (t (%invalid-argument method "row type"))))

(defun %type-reader (method name convert)
  (lambda (host entity mask)
   (block several
    (let ((type (if (%several-types-p entity mask name)
                    (return-from several (%value-of-several-types mask name method))
                    (first (%types-of-mask mask method)))))
      (funcall convert host
               (if (eq :tablestyle (entity-handle-kind entity))
                   (%style-type-value (entity-handle-data entity) type name)
                   (%type-value host (%entity-table entity) type name)))))))

(defun %with-style-value (style type name value)
  "The groups STYLE of a TABLESTYLE whose rows of TYPE have VALUE."
  (multiple-value-bind (head sections) (%style-sections style)
    (let ((index (position type *row-types*))
          (code (if (eq name :unfilled) 283 (second (assoc name *style-codes*))))
          (value (if (eq name :unfilled) (- 1 value) value)))
      (append head (loop for section in sections for i from 0
                         append (if (= i index) (%put-section-group section code value) section))))))

(defun %put-type-value (host entity mask name value method)
  "Give the rows of the types MASK of a table or a style what NAME says; the cells without one of their own follow."
  (let ((types (if (%several-types-p entity mask name)
                   (progn
                     (when (eq name :alignment)
                       (%table-divergence (format nil "~A of no type of rows, or of several" method) "an error" "they get it")
                       (unless (and (%bricscad-p) (or (eql 0 (%com-plain mask)) (logtest 7 (%com-plain mask)))) (%invalid-argument method "row type")))
                     (remove-if-not (lambda (type) (logtest (%row-type-number type) (%com-plain mask))) *row-types*))
                   (%types-of-mask mask method))))
    (if (eq :tablestyle (entity-handle-kind entity))
        (let ((data (entity-handle-data entity)))
          (dolist (type types) (setf data (%with-style-value data type name value)))
          (%change-entity entity data))
        (with-changed-table (table)
          (dolist (type types)
            (let ((old (%type-value host table type name)))
              (unless (and (eq name :text-style) (equalp old value))
                (%put-own table (list name type) value)
                (loop for row in (table-rows table) for r from 0
                      when (eq type (%row-type host table r))
                        do (dolist (cell row)
                             (multiple-value-bind (own found) (%own-cell-value cell name)
                               (when (or (not found) (equalp own old)) (%put-cell-value cell name value))))))))))))

(defun %type-writer (method name convert)
  (lambda (host entity mask value) (%put-type-value host entity mask name (funcall convert host value method) method)))

(defun %type-set-ground (host entity mask color)
  (let ((index (%color-argument host color "SetBackgroundColor")))
    (%put-type-value host entity mask :fill index "SetBackgroundColor")
    (%put-type-value host entity mask :unfilled 0 "SetBackgroundColor")))

(defun %grid-reader (method name convert)
  (lambda (host entity lines mask)
    (let* ((type (first (%types-of-mask mask method))) (lines (%com-plain lines))
           (edge (or (and (integerp lines) (find-if (lambda (edge) (logbitp edge lines)) *edge-codes*)) (%invalid-argument method "line")))
           (table (and (eq :acad_table (entity-handle-kind entity)) (%entity-table entity)))
           (key (list (ecase name (:color :edge-color) (:weight :edge-weight) (:hidden :edge-hidden)) type edge))
           (section (%style-section (if table (%style-data host table) (entity-handle-data entity)) type)))
      (funcall convert host
               (if (and table (%own-p table key))
                   (%own table key)
                   (ecase name
                     (:color (%group section (+ 64 edge) 0))
                     (:weight (%group section (+ 274 edge) -2))
                     (:hidden (if (eql 0 (%group section (+ 284 edge) 1)) 1 0))))))))

(defun %shared-edges (type edge)
  "The lines ((TYPE EDGE)...) of a table that get what the line EDGE of the rows of TYPE is given: on AutoCAD the
line between two kinds of rows is one."
  (let ((place (list type edge)))
    (cond ((%bricscad-p) (list place))
          ((equal place '(:data 0)) '((:data 0) (:data 2) (:header 2)))
          ((equal place '(:header 2)) '((:header 2) (:data 0)))
          ((member place '((:title 2) (:header 0)) :test #'equal) '((:title 2) (:header 0)))
          (t (list place)))))

(defun %grid-writer (method name convert)
  "SetGridColor and the like: AutoCAD keeps them, and draws the lines as before."
  (lambda (host entity lines mask value)
    (let ((types (%types-of-mask mask method)) (lines (%com-plain lines)) (value (funcall convert host value method)))
      (unless (and (integerp lines) (<= 1 lines 63)) (%invalid-argument method "line"))
      (if (eq :tablestyle (entity-handle-kind entity))
          (multiple-value-bind (head sections) (%style-sections (entity-handle-data entity))
            (%change-entity
             entity
             (append head
                     (loop for section in sections for type in *row-types*
                           append (if (member type types)
                                      (loop with new = section
                                            for edge in *edge-codes*
                                            when (logbitp edge lines)
                                              do (setf new (ecase name
                                                             (:color (%put-group new (+ 64 edge) value))
                                                             (:weight (%put-group new (+ 274 edge) value))
                                                             (:hidden (%put-group new (+ 284 edge) (- 1 value)))))
                                            finally (return new))
                                      section)))))
          (progn
            (%table-divergence (format nil "~A of a table" method) "the lines are drawn as before" "they are drawn so")
            (with-changed-table (table)
              (dolist (type types)
                (dolist (edge *edge-codes*)
                  (when (logbitp edge lines)
                    (loop for (type edge) in (%shared-edges type edge)
                          do (%put-own table
                                       (list (ecase name (:color :edge-color) (:weight :edge-weight) (:hidden :edge-hidden)) type edge)
                                       value)))))))))))

;;; --- The table of the methods -------------------------------------------------------------------------------------------------------------

(defvar *table-methods* '()
  "(METHOD ARGUMENTS FUNCTION . MORE-CLASSES), as *ENTITY-PART-METHODS*, for :ACAD_TABLE and MORE-CLASSES.")

(flet ((plain (host value &optional method) (declare (ignore host method)) value)
       (text (host value) (declare (ignore host)) (%al-string (%com-string value)))
       (yes (host value) (declare (ignore host)) (%vlax-boolean (eql 1 value)))
       (shown (host value) (declare (ignore host)) (%vlax-boolean (eql 0 value)))
       (alignment (host value method) (declare (ignore host)) (%alignment-argument value method))
       (height (host value method) (declare (ignore host)) (%height-argument value method))
       (unfilled (host value method) (declare (ignore host)) (if (%com-boolean-in value method) 1 0)))
  (setf *table-methods*
    (append
     (list
      '("GetText" 2 %table-get-text) '("SetText" 3 %table-set-text) '("GetTextString" 3 %table-get-text)
      '("SetTextString" 4 %table-set-text-string) '("GetCellValue" 2 %table-get-value) '("SetCellValue" 3 %table-set-value)
      '("GetCellType" 2 %cell-type-as-said)
      (list "GetCellAlignment" 2 (%cell-reader "GetCellAlignment" :alignment))
      (list "SetCellAlignment" 3 (%cell-writer "SetCellAlignment" :alignment #'alignment))
      (list "GetCellTextHeight" 2 (%cell-reader "GetCellTextHeight" :text-height #'%num))
      (list "SetCellTextHeight" 3 (%cell-writer "SetCellTextHeight" :text-height #'height))
      (list "GetCellTextStyle" 2 (%cell-reader "GetCellTextStyle" :text-style (lambda (name) (%al-string (%com-string name)))))
      (list "SetCellTextStyle" 3 (%cell-writer "SetCellTextStyle" :text-style #'%style-argument))
      (list "GetCellContentColor" 2 (lambda (host entity row column)
                                      (%color-object host (funcall (%cell-reader "GetCellContentColor" :color) host entity row column))))
      (list "SetCellContentColor" 3 (%cell-writer "SetCellContentColor" :color #'%color-argument))
      (list "GetCellBackgroundColor" 2 (lambda (host entity row column)
                                         (%color-object host (funcall (%cell-reader "GetCellBackgroundColor" :fill) host entity row column))))
      '("SetCellBackgroundColor" 3 %cell-set-ground)
      (list "GetCellBackgroundColorNone" 2 (%cell-reader "GetCellBackgroundColorNone" :unfilled (lambda (value) (%vlax-boolean (eql 1 value)))))
      '("SetCellBackgroundColorNone" 3 %cell-set-no-ground)
      '("GetTextRotation" 2 %cell-rotation) '("SetTextRotation" 3 %cell-set-rotation)
      (list "GetCellGridColor" 3 (%edge-reader "GetCellGridColor" :color #'%color-object))
      (list "SetCellGridColor" 4 (%edge-writer "SetCellGridColor" :color #'%color-argument))
      (list "GetCellGridLineWeight" 3 (%edge-reader "GetCellGridLineWeight" :weight #'plain))
      (list "SetCellGridLineWeight" 4 (%edge-writer "SetCellGridLineWeight" :weight #'%weight-argument))
      '("GetCellGridVisibility" 3 %edge-shown)
      (list "SetCellGridVisibility" 4 (%edge-writer "SetCellGridVisibility" :hidden #'%hidden-argument))
      '("GetCellExtents" 3 %cell-extents) '("GetAttachmentPoint" 2 %attachment-point) '("HitTest" 2 %hit-test)
      '("GetHasFormula" 3 %table-has-formula) '("GetFormula" 3 %table-get-formula) '("SetFormula" 4 %table-set-formula)
      '("GetFieldId" 2 %table-field-id) '("GetFieldId2" 3 %table-field-id)
      (list "IsEmpty" 2 (lambda (host entity row column) (declare (ignore host)) (let ((cell (%cell-argument (%entity-table entity) row column "IsEmpty"))) (%vlax-boolean (and (null (cell-block cell)) (string= "" (%cell-text cell)))))))
      '("GetRowHeight" 1 %table-row-height) '("SetRowHeight" 2 %table-set-row-height)
      '("GetMinimumRowHeight" 1 %table-least-row-height) '("GetColumnWidth" 1 %table-column-width)
      '("SetColumnWidth" 2 %table-set-column-width) '("GetRowType" 1 %table-row-type)
      '("InsertRows" 3 %table-insert-rows) '("InsertRowsAndInherit" 3 %table-insert-rows-like) '("DeleteRows" 2 %table-delete-rows)
      '("InsertColumns" 3 %table-insert-columns) '("InsertColumnsAndInherit" 3 %table-insert-columns-like)
      '("DeleteColumns" 2 %table-delete-columns) '("MergeCells" 4 %table-merge) '("UnmergeCells" 4 %table-unmerge)
      '("IsMergedCell" 2 %table-merged-p)
      (list "RecomputeTableBlock" 1 (lambda (host entity force)
                                      (declare (ignore force))
                                      (%draw-table host (%fit-table host (%entity-table entity))) nil))
      (list "GenerateLayout" 0 (lambda (host entity) (with-changed-table (table) table))))
     ;; those a style has too
     (mapcar (lambda (row) (append row '(:tablestyle)))
             (list
              (list "GetTextHeight" 1 (%type-reader "GetTextHeight" :text-height (lambda (host value) (declare (ignore host)) (%num value))))
              (list "SetTextHeight" 2 (%type-writer "SetTextHeight" :text-height #'height))
              (list "GetTextStyle" 1 (%type-reader "GetTextStyle" :text-style #'text))
              (list "SetTextStyle" 2 (%type-writer "SetTextStyle" :text-style #'%style-argument))
              (list "GetAlignment" 1 (%type-reader "GetAlignment" :alignment #'plain))
              (list "SetAlignment" 2 (%type-writer "SetAlignment" :alignment #'alignment))
              (list "GetBackgroundColorNone" 1 (%type-reader "GetBackgroundColorNone" :unfilled #'yes))
              (list "SetBackgroundColorNone" 2 (%type-writer "SetBackgroundColorNone" :unfilled #'unfilled))
              (list "GetBackgroundColor" 1 (%type-reader "GetBackgroundColor" :fill #'%color-object))
              '("SetBackgroundColor" 2 %type-set-ground)
              (list "GetContentColor" 1 (%type-reader "GetContentColor" :color #'%color-object))
              (list "SetContentColor" 2 (%type-writer "SetContentColor" :color #'%color-argument))
              (list "GetColor" 1 (%type-reader "GetColor" :color #'%color-object))
              (list "SetColor" 2 (%type-writer "SetColor" :color #'%color-argument))
              (list "GetGridColor" 2 (%grid-reader "GetGridColor" :color #'%color-object))
              (list "SetGridColor" 3 (%grid-writer "SetGridColor" :color #'%color-argument))
              (list "GetGridLineWeight" 2 (%grid-reader "GetGridLineWeight" :weight #'plain))
              (list "SetGridLineWeight" 3 (%grid-writer "SetGridLineWeight" :weight #'%weight-argument))
              (list "GetGridVisibility" 2 (%grid-reader "GetGridVisibility" :hidden #'shown))
              (list "SetGridVisibility" 3 (%grid-writer "SetGridVisibility" :hidden #'%hidden-argument)))))))

(setf *entity-part-methods*
      (append (remove-if (lambda (row) (equal (cdddr row) '(:acad_table))) *entity-part-methods*)
              (loop for (name arguments function . classes) in *table-methods*
                    collect (list* name arguments function
                                   ;; what the texts are written in is GetContentColor of a table, GetColor of a style
                                   (cond ((member name '("GetColor" "SetColor") :test #'string=) classes)
                                         ((member name '("GetContentColor" "SetContentColor") :test #'string=) '(:acad_table))
                                         (t (cons :acad_table classes)))))))

;;; --- The properties --------------------------------------------------------------------------------------------------------------------------

(defmacro define-acad-table-property (name get &optional put)
  "A property of tables; PUT changes TABLE."
  `(define-entity-property ,name (:acad_table)
     :get (let ((table (%table-of data))) (declare (ignorable table)) ,get)
     ,@(and put `(:put (progn (with-changed-table (table) ,put) nil)))))

(define-entity-property "Rows" (:acad_table)
  :get (length (table-heights (%table-of data)))
  :put (let ((rows (%integer-value value name 1)))
         (with-changed-table (table)
           (let ((count (length (table-heights table))))
             (funcall '%shift-table-notes entity 1 rows (min 0 (- rows count)))
             (if (< rows count)
                 (setf (table-heights table) (subseq (table-heights table) 0 rows) (table-rows table) (subseq (table-rows table) 0 rows))
                 (%insert-table-rows host table count (- rows count) 0.0d0))))
         nil))

(define-entity-property "Columns" (:acad_table)
  :get (length (table-widths (%table-of data)))
  :put (let ((columns (%integer-value value name 1)))
         (with-changed-table (table)
           (let* ((count (length (table-widths table))) (ranges (%table-ranges table)))
             (funcall '%shift-table-notes entity 2 columns (min 0 (- columns count)))
             (cond ((<= count columns)
                    (%insert-table-columns host table count (- columns count) (first (last (table-widths table)))))
                   (t (setf (table-widths table) (subseq (table-widths table) 0 columns)
                            (table-rows table) (mapcar (lambda (row) (subseq row 0 columns)) (table-rows table)))
                      (%put-ranges table (remove nil (mapcar (lambda (range) (%cut-range range columns count 2)) ranges)))))))
         nil))

(defun %spread (sizes total)
  "SIZES in the same proportions, TOTAL together."
  (let ((whole (%total sizes))) (mapcar (lambda (size) (* size (/ total whole))) sizes)))

(define-acad-table-property "Width" (%total (table-widths table))
                 (setf (table-widths table) (%spread (table-widths table) (%real-value value name :above 0))))
(define-acad-table-property "Height" (%total (table-heights table))
                 (setf (table-heights table) (%spread (table-heights table) (%real-value value name :above 0))))
(define-acad-table-property "RowHeight" (%refuse-value name "a property that is only set")
                 (setf (table-heights table) (mapcar (constantly (%real-value value name :above 0)) (table-heights table))))
(define-acad-table-property "ColumnWidth" (%refuse-value name "a property that is only set")
                 (setf (table-widths table) (mapcar (constantly (%real-value value name :above 0)) (table-widths table))))
(define-acad-table-property "MinimumTableHeight"
                 (%total (loop for r from 0 below (length (table-heights table)) collect (%minimum-height host table r))))
(define-acad-table-property "MinimumTableWidth"
                 (let ((widths (loop for c from 0 below (length (table-widths table))
                                     collect (%minimum-width host table c (if (%bricscad-p) :first t)))))
                   (clautolisp.autolisp-runtime:report-vendor-divergence
                    "table" "vlax-get-property" "MinimumTableWidth of a table with cells over several columns"
                    "their texts count for all these columns" "for the first one")
                   (%total widths)))
(define-acad-table-property "HorzCellMargin" (%num (%table-value host table :horizontal-margin))
                 (%put-own table :horizontal-margin (%real-value value name :from 0)))
(define-acad-table-property "VertCellMargin" (%num (%table-value host table :vertical-margin))
                 (%put-own table :vertical-margin (%real-value value name :from 0)))

(defun %put-suppressed (table name on)
  (%put-own table name (if on 1 0))
  (when (%bricscad-p) (setf (table-head table) (%put-group (table-head table) 90 (logior 32 (%group (table-head table) 90 22))))))

(define-acad-table-property "TitleSuppressed" (eql 1 (%table-value host table :title-suppressed)) (%put-suppressed table :title-suppressed value))
(define-acad-table-property "HeaderSuppressed" (eql 1 (%table-value host table :header-suppressed)) (%put-suppressed table :header-suppressed value))

(define-acad-table-property "StyleName" (%al-string (%table-style-name host (%group (table-head table) 342)))
                 (let ((handle (or (%table-style-handle host (%string-value value name)) (%refuse-value name value)))
                       (title (%table-value host table :title-suppressed)) (header (%table-value host table :header-suppressed))
                       (across (%table-value host table :horizontal-margin)) (down (%table-value host table :vertical-margin)))
                   (setf (table-head table) (%put-group (table-head table) 342 handle))
                   ;; the title and the headers stay what they are
                   (unless (eql title (%table-value host table :title-suppressed)) (%put-own table :title-suppressed title))
                   (unless (eql header (%table-value host table :header-suppressed)) (%put-own table :header-suppressed header))
                   (when (or (/= across (%table-value host table :horizontal-margin)) (/= down (%table-value host table :vertical-margin)))
                     (clautolisp.autolisp-runtime:report-vendor-divergence
                      "table" "vlax-put-property" "the StyleName of a table" "the margins are those of the new style" "they stay")
                     (when (%bricscad-p) (%put-own table :horizontal-margin across) (%put-own table :vertical-margin down)))))

(define-entity-property "FlowDirection" (:acad_table)
  :get (%table-value host (%table-of data) :flow)
  :put (let ((flow (%integer-value value name 0 1)))
         (with-changed-table (table)
           (unless (eql flow (%table-value host table :flow))
             ;; the table stays where it is: its insertion point goes to the other end
             (let* ((far (list 0.0d0 (first (last (%row-lines host table))) 0.0d0))
                    (axes (%plane-axes (%3d (%group data 210 '(0 0 1))))) (point (%move-point (%table-motion host data) far))
                    (start (member '(100 . "AcDbBlockReference") (table-head table) :test #'equal)))
               (setf (table-head table)
                     (append (ldiff (table-head table) start)
                             (%put-groups start 10 (%world->plane axes point) 90 (logandc2 (%group start 90 22) 16)))))
             (%put-own table :flow flow)))
         nil))

(define-entity-property "Direction" (:acad_table)
  :get (%point-variant (%group data 11 '(1 0 0)))
  :put (let ((way (%point-value value name)))
         (when (zerop (%vlen way)) (%refuse-value name value))
         (%put-group data 11 (%tidy (%vunit way)))))

(define-entity-property "InsertionPoint" (:acad_table)
  :get (%point-variant (%drawing-point data (%group data 10)))
  :put (%put-group data 10 (%own-point data (%point-value value name))))

(define-entity-property "RegenerateTableSuppressed" (:acad_table)
  :get (and (%not-regenerated-p entity) t)
  :put (progn (cond ((null *tables-not-regenerated*))
                    (value (setf (gethash entity *tables-not-regenerated*) t))
                    (t (remhash entity *tables-not-regenerated*) (with-changed-table (table) table)))
              nil))

(define-entity-property "HasSubSelection" (:acad_table) :get (funcall '%has-sub-selection-p entity))

;;; What a table says of its breaks is in no group that ENTGET shows: it is noted for the session, and the table stays whole.

(macrolet ((switches (&rest names)
             `(progn ,@(loop for name in names
                             collect `(define-entity-property ,name (:acad_table)
                                        :get (funcall '%table-note entity '(:switch ,name))
                                        :put (funcall '%put-table-note entity '(:switch ,name) value))))))
  (switches "AllowManualHeights" "AllowManualPositions" "BreaksEnabled" "RepeatTopLabels" "RepeatBottomLabels"))

(define-entity-property "TableBreakFlowDirection" (:acad_table)
  :get (funcall '%table-note entity '(:break-flow) 1)
  :put (funcall '%put-table-note entity '(:break-flow) (%integer-value value name)))
(define-entity-property "TableBreakHeight" (:acad_table)
  :get (or (funcall '%table-note entity '(:break nil nil 0))
           ;; without one, the height of the table on AutoCAD
           (if (%bricscad-p) 0.0d0 (reduce #'+ (table-heights (%table-of data)))))
  :put (funcall '%put-table-note entity '(:break nil nil 0) (%real-value value name)))
(define-entity-property "TableStyleOverrides" (:acad_table) :get (funcall '%table-style-overrides entity))
(define-entity-property "BreakSpacing" (:acad_table)
  :get (cond ((funcall '%table-note entity '(:break-spacing)))
             ((%bricscad-p) 0.99d0)
             (t (* 5.5d0 (%num (%type-value host (%table-of data) :data :text-height)))))
  :put (let ((spacing (%real-value value name)))
         (when (minusp spacing) (%refuse-value name value))
         (funcall '%put-table-note entity '(:break-spacing) spacing)))

;;; --- The styles --------------------------------------------------------------------------------------------------------------------------------

(defun %table-style-dxf (host)
  "The groups of a new TABLESTYLE. BricsCAD makes one of millimetres in a metric drawing."
  (let ((metric (and (%bricscad-p) (eql 1 (%sysvar-value host "MEASUREMENT" 0)))) (rows 0))
    (append (list (cons 0 "TABLESTYLE") (cons 330 "0"))
            (loop for part in (rest (assoc "TABLESTYLE" (if (%bricscad-p) *bricscad-whole-objects* *autocad-whole-objects*) :test #'string=))
                  for (code . value) = (if (consp part) part (cons nil nil))
                  unless (eq value :absent)
                    collect (cond ((stringp part) (cons 100 part))
                                  ((eql code 7) (cons 7 "Standard"))
                                  ((eql code 71) (cons 71 0))
                                  ((eql code 170) (cons 170 (if (= 1 (incf rows)) 2 5)))
                                  ((and metric (member code '(40 41))) (cons code 1.5d0))
                                  ((and metric (eql code 140)) (cons code (if (< value 0.2d0) 4.5d0 6.0d0)))
                                  (t (cons code value)))))))

(define-entity-property "Name" (:tablestyle)
  :get (%al-string (%table-style-name host (entity-handle-id entity)))
  :put (progn (%rename-style host entity name value) nil))
(define-entity-property "Description" (:tablestyle)
  :get (%al-string (%com-string (%group data 3 "")))
  :put (%put-group data 3 (%string-value value name)))

(defun %put-style-head (style code value)
  "The groups STYLE of a TABLESTYLE, whose group CODE before the rows is VALUE; the first 280 may be a version."
  (multiple-value-bind (head sections) (%style-sections style)
    (let ((start (if (eql code 280) (member 41 head :key #'car) head)))
      (append (ldiff head start) (%put-group start code value) (apply #'append sections)))))

(define-entity-property "FlowDirection" (:tablestyle)
  :get (%style-head-value data :flow) :put (%put-style-head data 70 (%integer-value value name 0 1)))
(define-entity-property "HorzCellMargin" (:tablestyle)
  :get (%style-head-value data :horizontal-margin) :put (%put-style-head data 40 (%real-value value name :from 0)))
(define-entity-property "VertCellMargin" (:tablestyle)
  :get (%style-head-value data :vertical-margin) :put (%put-style-head data 41 (%real-value value name :from 0)))
(define-entity-property "TitleSuppressed" (:tablestyle)
  :get (eql 1 (%style-head-value data :title-suppressed)) :put (%put-style-head data 280 (if value 1 0)))
(define-entity-property "HeaderSuppressed" (:tablestyle)
  :get (eql 1 (%style-head-value data :header-suppressed)) :put (%put-style-head data 281 (if value 1 0)))
