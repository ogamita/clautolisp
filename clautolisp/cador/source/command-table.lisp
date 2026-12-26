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
;;;; cell text get/set, merged cells (CLAL-TABLEMERGE / CLAL-TABLEUNMERGE), and DXF
;;;; round-trip. Deferred to the cadgui / vlax layers (deferred-acad-table-and-field):
;;;; TABLESTYLE cell formatting (fonts, alignment, colours, borders), the vla table
;;;; cell API, canvas rendering of the grid, and the entire FIELD / FIELDEVAL
;;;; subsystem.
;;;;
;;;; Cells are stored on the entity under a clautolisp-reserved group 300 as a
;;;; length-prefixed row-major encoding ("<len>:<text>" per cell) -- unambiguous
;;;; for any text content and a plain string on disk; it is NOT the vendors'
;;;; structured AcDbTable cell encoding (that faithful form is deferred). Merged cell
;;;; ranges live on a clautolisp-reserved group 301 as "r1,c1,r2,c2;..." -- again a
;;;; stand-in for the vendors' structured merge encoding.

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

;;; --- merged cells -----------------------------------------------------------
;;; A merge is a 0-based inclusive rectangle (R1 C1 R2 C2). The grid LINEs that
;;; fall INSIDE a merged region are not drawn, so the merged cells read as one; the
;;; merged cell's text is the top-left (anchor) cell's.

(defun %table-encode-merges (merges)
  "Encode MERGES (a list of (R1 C1 R2 C2)) as \"r1,c1,r2,c2;...\"."
  (with-output-to-string (s)
    (loop for m in merges for first = t then nil
          do (unless first (write-char #\; s))
             (format s "~D,~D,~D,~D" (first m) (second m) (third m) (fourth m)))))

(defun %table-decode-merges (string)
  "Decode the %TABLE-ENCODE-MERGES form back to a list of (R1 C1 R2 C2); malformed
parts are dropped, so a truncated / empty string yields what it can without error."
  (let ((out '()) (len (length (or string ""))) (pos 0))
    (when (and (stringp string) (plusp len))
      (loop while (< pos len) do
        (let* ((semi (or (position #\; string :start pos) len))
               (part (subseq string pos semi))
               (plen (length part)) (ppos 0) (nums '()))
          (dotimes (k 4)
            (declare (ignore k))
            (let* ((comma (or (position #\, part :start ppos) plen))
                   (n (ignore-errors (parse-integer part :start ppos :end comma))))
              (push n nums)
              (setf ppos (min plen (1+ comma)))))
          (setf nums (nreverse nums))
          (when (and (= 4 (length nums)) (every #'integerp nums))
            (push nums out))
          (setf pos (1+ semi)))))
    (nreverse out)))

(defun %table-merges (data)
  "The merged cell ranges (R1 C1 R2 C2) of a table ENTITY's DATA (group 301)."
  (%table-decode-merges (or (%table-group data 301 "") "")))

(defun %table-put-merges (entity merges)
  "Store MERGES back on ENTITY under group 301 (removed when empty)."
  (let* ((data (entity-handle-data entity))
         (cell (assoc 301 data :test #'group-code-equal-p)))
    (cond ((null merges)
           (when cell (setf (entity-handle-data entity) (remove cell data))))
          (cell (setf (cdr cell) (%table-encode-merges merges)))
          (t (setf (entity-handle-data entity)
                   (append data (list (cons 301 (%table-encode-merges merges)))))))
    merges))

(defun %cell-covering-merge (r c merges)
  "The merge (R1 C1 R2 C2) covering the 0-based cell (R C), or NIL."
  (find-if (lambda (m) (destructuring-bind (r1 c1 r2 c2) m
                         (and (<= r1 r r2) (<= c1 c c2))))
           merges))

(defun %h-edge-interior-p (i c merges)
  "True when the horizontal grid edge at row-boundary I, over cell column C, is
interior to a merged region (a boundary strictly between two merged rows, within the
merge's columns), so it must not be drawn."
  (some (lambda (m) (destructuring-bind (r1 c1 r2 c2) m
                      (and (< r1 i) (<= i r2) (<= c1 c) (<= c c2))))
        merges))

(defun %v-edge-interior-p (j r merges)
  "True when the vertical grid edge at column-boundary J, over cell row R, is interior
to a merged region, so it must not be drawn."
  (some (lambda (m) (destructuring-bind (r1 c1 r2 c2) m
                      (and (< c1 j) (<= j c2) (<= r1 r) (<= r r2))))
        merges))

(defun %table-emit-hruns (drawing blk layer merges i ncols cw y)
  "Emit boundary I's horizontal grid as maximal runs, skipping columns whose edge is
interior to a merge. With no merge the boundary is one full-width LINE (so a table
without merges draws exactly as before)."
  (let ((start nil))
    (flet ((emit (a b) (clautolisp.drawing:add-entity
                        drawing (list (cons 0 "LINE") (cons 8 layer)
                                      (cons 10 (list (* a cw) y 0d0))
                                      (cons 11 (list (* b cw) y 0d0)))
                        :block blk)))
      (dotimes (c ncols)
        (if (%h-edge-interior-p i c merges)
            (when start (emit start c) (setf start nil))
            (unless start (setf start c))))
      (when start (emit start ncols)))))

(defun %table-emit-vruns (drawing blk layer merges j nrows rh x)
  "Emit boundary J's vertical grid as maximal runs, skipping rows whose edge is
interior to a merge (one full-height LINE when no merge touches it)."
  (let ((start nil))
    (flet ((emit (a b) (clautolisp.drawing:add-entity
                        drawing (list (cons 0 "LINE") (cons 8 layer)
                                      (cons 10 (list x (- (* a rh)) 0d0))
                                      (cons 11 (list x (- (* b rh)) 0d0)))
                        :block blk)))
      (dotimes (r nrows)
        (if (%v-edge-interior-p j r merges)
            (when start (emit start r) (setf start nil))
            (unless start (setf start r))))
      (when start (emit start nrows)))))

(defun %table-regenerate (host entity)
  "Rebuild ENTITY's backing block from its grid dimensions, cell texts and merged
ranges: the horizontal / vertical grid LINEs (grid edges interior to a merge are
dropped) plus a TEXT per non-empty cell (a merged region draws only its anchor
cell's text), in block-local coordinates (origin at the table's top-left corner,
rows descending in -Y)."
  (let* ((data (entity-handle-data entity))
         (blk (%table-blockname data)))
    (when blk
      (let* ((nrows (%table-nrows data)) (ncols (%table-ncols data))
             (rh (%table-rowheight data)) (cw (%table-colwidth data))
             (layer (or (%table-group data 8 nil) (%current-layer-name host)))
             (cells (%table-cells data))
             (merges (%table-merges data))
             (drawing (cador-active-drawing host)))
        ;; clear the block's current members
        (dolist (e (%block-member-entities host blk))
          (%erase-entity-and-run host e))
        ;; horizontal / vertical grid lines, split around merge interiors
        (loop for i from 0 to nrows
              do (%table-emit-hruns drawing blk layer merges i ncols cw (- (* i rh))))
        (loop for j from 0 to ncols
              do (%table-emit-vruns drawing blk layer merges j nrows rh (* j cw)))
        ;; a TEXT per non-empty cell (merged region: its anchor cell only), inset
        (loop for r from 0 below nrows do
          (loop for c from 0 below ncols
                for mg = (%cell-covering-merge r c merges)
                for text = (nth (+ (* r ncols) c) cells)
                when (and (stringp text) (plusp (length text))
                          (or (null mg) (and (= r (first mg)) (= c (second mg)))))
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

(defun %table-merge-cells (host entity r1 c1 r2 c2)
  "Merge the 0-based inclusive cell range (R1 C1)-(R2 C2) of table ENTITY into one
cell and regenerate. The range is normalised (min/max); it must be in range and cover
at least two cells. Any existing merge that intersects it is dropped first. The merged
cell shows the top-left (anchor) cell's text. Returns the normalised range, else NIL."
  (let* ((data (entity-handle-data entity))
         (nrows (%table-nrows data)) (ncols (%table-ncols data))
         (lr1 (min r1 r2)) (lr2 (max r1 r2))
         (lc1 (min c1 c2)) (lc2 (max c1 c2)))
    (when (and (<= 0 lr1) (< lr2 nrows) (<= 0 lc1) (< lc2 ncols)
               (or (< lr1 lr2) (< lc1 lc2)))              ; >= 2 cells
      (let* ((merges (%table-merges data))
             (kept (remove-if (lambda (m)
                                (destructuring-bind (mr1 mc1 mr2 mc2) m
                                  (and (<= lr1 mr2) (<= mr1 lr2)   ; row overlap
                                       (<= lc1 mc2) (<= mc1 lc2)))) ; col overlap
                              merges)))
        (%table-put-merges entity (append kept (list (list lr1 lc1 lr2 lc2))))
        (%table-regenerate host entity)
        (list lr1 lc1 lr2 lc2)))))

(defun %table-unmerge-cell (host entity row col)
  "Remove the merge covering the 0-based cell (ROW COL) of table ENTITY and
regenerate. Returns the removed range, or NIL when the cell is in no merge."
  (let* ((data (entity-handle-data entity))
         (merges (%table-merges data))
         (mg (%cell-covering-merge row col merges)))
    (when mg
      (%table-put-merges entity (remove mg merges :test #'equal))
      (%table-regenerate host entity)
      mg)))

(defun %cmd-clal-tablemerge (host tokens)
  "CLAL-TABLEMERGE <point> <r1> <c1> <r2> <c2>: merge the 0-based inclusive cell range
(R1 C1)-(R2 C2) of the ACAD_TABLE at <point> into one cell. This is a clautolisp
extension -- AutoCAD and BricsCAD merge cells only through the in-place cell editor (a
GUI action with no command), so the capability is exposed here as an explicit command.
<point> selects the table (canvas pick / cador-last-pick). An out-of-range or
single-cell range, or a point that selects no table, is a no-op. Returns the
unconsumed tokens."
  (let ((p (%command-token-point (first tokens))))
    (when p
      (pop tokens)
      (let ((entity (%table-entity-at host p)))
        (when entity
          (let ((nums (loop repeat 4
                            for n = (%command-token-number (first tokens))
                            while n collect (progn (pop tokens) (truncate n)))))
            (when (= 4 (length nums))
              (apply #'%table-merge-cells host entity nums)))))))
  tokens)

(define-cador-command "CLAL-TABLEMERGE" '%cmd-clal-tablemerge)

(defun %cmd-clal-tableunmerge (host tokens)
  "CLAL-TABLEUNMERGE <point> <row> <col>: remove the merge covering the 0-based cell
(ROW COL) of the ACAD_TABLE at <point> (clautolisp extension, the inverse of
CLAL-TABLEMERGE). A cell in no merge, or a point that selects no table, is a no-op.
Returns the unconsumed tokens."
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
              (%table-unmerge-cell host entity (truncate row) (truncate col))))))))
  tokens)

(define-cador-command "CLAL-TABLEUNMERGE" '%cmd-clal-tableunmerge)
