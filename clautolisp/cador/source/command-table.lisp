(in-package #:clautolisp.cador)

;;;; ACAD_TABLE entities -- a headless foundation (deferred-acad-table-and-field).
;;;;
;;;; As the vendors do since 2007, a table is a block reference: the ACAD_TABLE
;;;; entity carries the grid dimensions and the cell contents, and a backing
;;;; anonymous block ("*U<n>") holds the grid LINEs and a TEXT per non-empty cell
;;;; -- so the grid and text round-trip through DXF and render through the block
;;;; path, reusing the existing machinery. The authoritative state lives on the
;;;; entity; %TABLE-REGENERATE derives the block from it.
;;;;
;;;; SCOPE (this increment): headless creation (the TABLE command), the cell grid,
;;;; cell text get/set, and DXF round-trip. Deferred to the cadgui / vlax layers
;;;; (deferred-acad-table-and-field): TABLESTYLE cell formatting (fonts, alignment,
;;;; colours, borders), merged cells, the interactive TABLEEDIT command and the
;;;; vla table cell API, canvas rendering of the grid, and the entire FIELD /
;;;; FIELDEVAL subsystem.
;;;;
;;;; Cells are stored on the entity under a clautolisp-reserved group 300 as a
;;;; length-prefixed row-major encoding ("<len>:<text>" per cell) -- unambiguous
;;;; for any text content and a plain string on disk; it is NOT the vendors'
;;;; structured AcDbTable cell encoding (that faithful form is deferred).

(defun %table-encode-cells (cells)
  "Encode CELLS (a row-major list of strings) as \"<len>:<text>\"..., which
round-trips as one DXF string and parses back unambiguously."
  (with-output-to-string (s)
    (dolist (c cells)
      (let ((text (or c "")))
        (format s "~D:~A" (length text) text)))))

(defun %table-decode-cells (string n)
  "Decode N row-major cell strings from STRING (the %TABLE-ENCODE-CELLS form).
Missing / short data yields empty cells, so a truncated string never errors."
  (let ((pos 0) (out '()) (len (length string)))
    (dotimes (i n (nreverse out))
      (declare (ignore i))
      (let ((colon (and (< pos len) (position #\: string :start pos))))
        (if (null colon)
            (progn (push "" out) (setf pos len))
            (let* ((clen (or (ignore-errors (parse-integer string :start pos :end colon)) 0))
                   (start (1+ colon))
                   (end (min len (+ start clen))))
              (push (subseq string start end) out)
              (setf pos end)))))))

(defun %table-group (data code default)
  (let ((cell (assoc code data :test #'group-code-equal-p)))
    (if cell (cdr cell) default)))

(defun %table-nrows (data) (truncate (%table-group data 91 0)))
(defun %table-ncols (data) (truncate (%table-group data 92 0)))
(defun %table-rowheight (data) (%num (%table-group data 141 10d0)))
(defun %table-colwidth (data) (%num (%table-group data 142 40d0)))
(defun %table-blockname (data) (%table-group data 2 nil))

(defun %table-cells (data)
  "The row-major cell strings of a table ENTITY's DATA."
  (%table-decode-cells (or (%table-group data 300 "") "")
                       (* (%table-nrows data) (%table-ncols data))))

(defun %table-put-cells (entity cells)
  "Store CELLS (row-major strings) back on ENTITY under group 300."
  (let* ((data (entity-handle-data entity))
         (encoded (%table-encode-cells cells))
         (cell (assoc 300 data :test #'group-code-equal-p)))
    (if cell
        (setf (cdr cell) encoded)
        (setf (entity-handle-data entity) (append data (list (cons 300 encoded)))))
    cells))

(defun %table-regenerate (host entity)
  "Rebuild ENTITY's backing block from its grid dimensions and cell texts: the
horizontal / vertical grid LINEs plus a TEXT per non-empty cell, in block-local
coordinates (origin at the table's top-left corner, rows descending in -Y)."
  (let* ((data (entity-handle-data entity))
         (blk (%table-blockname data)))
    (when blk
      (let* ((nrows (%table-nrows data)) (ncols (%table-ncols data))
             (rh (%table-rowheight data)) (cw (%table-colwidth data))
             (layer (or (%table-group data 8 nil) (%current-layer-name host)))
             (cells (%table-cells data))
             (drawing (cador-active-drawing host))
             (w (* ncols cw)) (h (* nrows rh)))
        ;; clear the block's current members
        (dolist (e (%block-member-entities host blk))
          (%erase-entity-and-run host e))
        ;; horizontal grid lines
        (loop for i from 0 to nrows
              for y = (- (* i rh))
              do (clautolisp.drawing:add-entity
                  drawing (list (cons 0 "LINE") (cons 8 layer)
                                (cons 10 (list 0d0 y 0d0)) (cons 11 (list w y 0d0)))
                  :block blk))
        ;; vertical grid lines
        (loop for j from 0 to ncols
              for x = (* j cw)
              do (clautolisp.drawing:add-entity
                  drawing (list (cons 0 "LINE") (cons 8 layer)
                                (cons 10 (list x 0d0 0d0)) (cons 11 (list x (- h) 0d0)))
                  :block blk))
        ;; a TEXT per non-empty cell, inset into the cell
        (loop for r from 0 below nrows do
          (loop for c from 0 below ncols
                for text = (nth (+ (* r ncols) c) cells)
                when (and (stringp text) (plusp (length text)))
                  do (clautolisp.drawing:add-entity
                      drawing (list (cons 0 "TEXT") (cons 8 layer)
                                    (cons 10 (list (+ (* c cw) (* cw 0.1d0))
                                                   (- (- (* r rh)) (* rh 0.75d0))
                                                   0d0))
                                    (cons 40 (* rh 0.6d0)) (cons 1 text))
                      :block blk)))))))

(defun %table-set-cell (host entity row col text)
  "Set the 0-based (ROW COL) cell of table ENTITY to TEXT and regenerate the
backing block. Returns TEXT, or NIL when the cell is out of range."
  (let* ((data (entity-handle-data entity))
         (nrows (%table-nrows data)) (ncols (%table-ncols data)))
    (when (and (<= 0 row) (< row nrows) (<= 0 col) (< col ncols))
      (let ((cells (%table-cells data)))
        (setf (nth (+ (* row ncols) col) cells) (or text ""))
        (%table-put-cells entity cells)
        (%table-regenerate host entity)
        text))))

(defun %table-get-cell (entity row col)
  "The text of the 0-based (ROW COL) cell of table ENTITY, or NIL out of range."
  (let* ((data (entity-handle-data entity))
         (nrows (%table-nrows data)) (ncols (%table-ncols data)))
    (when (and (<= 0 row) (< row nrows) (<= 0 col) (< col ncols))
      (nth (+ (* row ncols) col) (%table-cells data)))))

(defun %cmd-table (host tokens)
  "TABLE <columns> <rows> [<colwidth> <rowheight> [<x> <y>]] [Data <cell>...].
Creates an ACAD_TABLE of COLUMNS x ROWS at (X Y) (default 0,0), each column
COLWIDTH wide (default 40) and each row ROWHEIGHT tall (default 10), optionally
filling the cells row-major from the Data tokens. The vendors' TABLE opens a
dialog; clautolisp is headless and takes this positional prompt sequence."
  (let ((ncols (%command-token-number (first tokens))))
    (when ncols (pop tokens))
    (let ((nrows (%command-token-number (first tokens))))
      (when nrows (pop tokens))
      (when (and ncols nrows (plusp ncols) (plusp nrows))
        (let ((cw 40d0) (rh 10d0) (x 0d0) (y 0d0) (cells '()))
          ;; optional column width + row height
          (when (%command-token-number (first tokens))
            (setf cw (%num (%command-token-number (pop tokens))))
            (when (%command-token-number (first tokens))
              (setf rh (%num (%command-token-number (pop tokens))))))
          ;; optional insertion point
          (when (%command-token-number (first tokens))
            (setf x (%num (%command-token-number (pop tokens))))
            (when (%command-token-number (first tokens))
              (setf y (%num (%command-token-number (pop tokens))))))
          ;; optional Data <cell>...
          (when (%command-option-p (first tokens) "Data" "D")
            (pop tokens)
            (loop for tk = (first tokens)
                  while (and (stringp tk) (plusp (length tk)))
                  do (push (pop tokens) cells)))
          (setf cells (nreverse cells))
          (let* ((ncells (* (truncate ncols) (truncate nrows)))
                 (cells (subseq (append cells (make-list ncells :initial-element ""))
                                0 ncells))
                 (blk (%allocate-anonymous-block-name host)))
            (%ensure-block-record host blk)
            (multiple-value-bind (entity ename)
                (%command-entity
                 host
                 (list (cons 0 "ACAD_TABLE") (cons 100 "AcDbEntity")
                       (cons 8 (%current-layer-name host))
                       (cons 100 "AcDbBlockReference") (cons 2 blk)
                       (cons 10 (list x y 0d0))
                       (cons 100 "AcDbTable")
                       (cons 91 (truncate nrows)) (cons 92 (truncate ncols))
                       (cons 141 rh) (cons 142 cw)
                       (cons 7 (or (ignore-errors
                                     (let ((c (cador-sysvar host "CTABLESTYLE")))
                                       (and c (sysvar-cell-value c))))
                                   "Standard"))
                       (cons 300 (%table-encode-cells cells))))
              (declare (ignore ename))
              (when entity (%table-regenerate host entity))))))))
  tokens)

(define-cador-command '("TABLE" "-TABLE") '%cmd-table)

(defun %table-entity-at (host point)
  "The ACAD_TABLE entity selected by POINT -- the entity %pick-entity hits there,
else the current pick (cador-last-pick) -- or NIL when neither is an ACAD_TABLE."
  (let ((e (and point (or (%pick-entity host point) (cador-last-pick host)))))
    (when e
      (let ((ty (cdr (assoc 0 (entity-handle-data e) :test #'eql))))
        (and (stringp ty) (string-equal ty "ACAD_TABLE") e)))))

(defun %cmd-tabledit (host tokens)
  "TABLEDIT / -TABLEDIT <point> <row> <col> <text>: set the 0-based (ROW COL) cell of the
ACAD_TABLE at <point> to TEXT and regenerate its backing block (the backing grid + cell
TEXT are rebuilt). The vendors' TABLEDIT opens an in-place cell editor on the picked cell;
clautolisp is headless, so the cell address and new text are given positionally and <point>
only selects the table (the canvas click sets the current pick; a headless caller relies on
that pick / cador-last-pick). A point that selects no table, or an out-of-range cell, is a
no-op. Returns the unconsumed tokens."
  (let ((p (%command-token-point (first tokens))))
    (when p
      (pop tokens)
      (let ((entity (%table-entity-at host p))
            (row (%command-token-number (first tokens))))
        (when (and entity row)
          (pop tokens)
          (let ((col (%command-token-number (first tokens))))
            (when col
              (pop tokens)
              (let ((text (first tokens)))
                (when (stringp text)
                  (pop tokens)
                  (%table-set-cell host entity (truncate row) (truncate col) text)))))))))
  tokens)

(define-cador-command '("TABLEDIT" "-TABLEDIT") '%cmd-tabledit)
