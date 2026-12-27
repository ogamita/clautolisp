;;;; command-table.lisp -- the command -TABLE.
;;;;
;;;; Measured 2026-12-26 in AutoCAD 2022 (probes/sunset/table-command-1.scr and -2.scr, in the core console) and in BricsCAD V25
;;;; and V27 (probes/sunset/probe-table-command.lsp and -2.lsp). It asks for the columns, the rows, and a point, or two corners
;;;; when one of the numbers is Auto. The title and the header come on top of the rows; for BricsCAD V25 they are among them,
;;;; the dialects of BricsCAD do as V27.

(in-package #:clautolisp.cador)

(defstruct (table-answers (:conc-name ta-))
  "What -TABLE was told last. HEIGHT is in lines of text. A width of NIL is that of the product."
  (columns 5) (rows nil) (width nil) (height 1))

(defun %whole-answer (token)
  (let ((number (%command-token-number token)))
    (when (and number (= number (round number)) (plusp number)) (round number))))

(defun %first-table-width (host)
  "The width of the columns before any was given."
  (let ((metric (eql 1 (%sysvar-value host "MEASUREMENT" 0))))
    (cond ((%command-bricscad-p) (if metric 152.0d0 6.0d0)) (metric 63.5d0) (t 2.5d0))))

(defun %table-layer-name (host)
  "The layer of new tables, made when it is not there: TABLELAYER, or the current one."
  (let ((name (%com-string (%sysvar-value host "TABLELAYER" "."))))
    (if (or (null name) (member (string-trim "\"" name) '("" "." "use current") :test #'string-equal))
        (%current-layer-name host)
        (progn (%ensure-layer host name) name))))

(defun %table-of-command (host at along style rows columns width lines size)
  "The groups of a new table at the point AT, whose rows go ALONG. ROWS, without the title and the header, or COLUMNS are NIL when
SIZE, the width and the height between the two corners, says how many there are. WIDTH is that of a column, LINES the least height
of a cell in lines of text."
  (let* ((bricscad (%command-bricscad-p)) (tiny 1d-9)
         (table (%table-of (%add-table host nil at 3 2 tiny tiny style)))
         (least-width (with-table-facts (%minimum-width host table 0)))
         (heads (loop for r below 3 count (not (eq :data (%row-type host table r)))))
         (heights (loop for r below 3
                        for least = (with-table-facts (%minimum-height host table r))
                        for line = (* 4/3 (%num (with-table-facts (%type-value host table (%row-type host table r) :text-height))))
                        ;; AutoCAD counts the lines of text between the margins, BricsCAD takes whole rows
                        collect (if bricscad (* lines least) (+ least (* (1- lines) line)))))
         (data-height nil) (stretch 0.0d0))
    ;; all the rows of BricsCAD are as high as the highest
    (when bricscad (setf heights (make-list 3 :initial-element (reduce #'max heights))))
    (setf data-height (nth heads (append heights (last heights))))
    (when (/= 1 lines)
      (%table-divergence "a cell height of several lines in -TABLE" "the lines and the margins once"
                         "that many times the height of a row"))
    (flet ((height (row) (if (< row heads) (nth row heights) data-height)))
      (let* ((drawn-columns (null columns)) (drawn-rows (null rows))
             (columns (or columns (max 1 (floor (+ 1d-9 (/ (first size) (max width least-width)))))))
             (width (cond ((or (null size) drawn-columns) width)
                          ;; the columns that were asked for, in the width that was drawn
                          ((< (/ (first size) columns) least-width) (if bricscad width least-width))
                          (t (/ (first size) columns))))
             (count (cond (rows (+ rows heads))
                          (t (let ((fit (loop with sum = 0 for r from 0 do (incf sum (height r)) while (<= sum (+ 1d-9 (second size))) count t)))
                               (when (<= fit heads)
                                 (%table-divergence "a table drawn too small for one row of data in -TABLE" "it has one"
                                                    "only the rows that fit, at least one"))
                               (max fit (if bricscad 1 (1+ heads))))))))
        ;; the rows that were asked for, in the height that was drawn
        (when (and size (not drawn-rows))
          (setf stretch (max 0 (/ (- (second size) (loop for r below count sum (height r))) count))))
        (let ((table (%table-of (%add-table host nil at count columns tiny width style))))
          (setf (table-heights table) (loop for r below count collect (+ 0.0d0 (height r) stretch))
                (table-head table) (%put-group (%put-group (table-head table) 11 along) 8 (%table-layer-name host)))
          (%table-groups (%draw-table host table)))))))

(defun %cmd-table (host tokens)
  "-TABLE: the number of columns or Auto, the number of rows or Auto, the options Style, Width and Height, and the insertion point,
or two corners. What it is told is kept for the next table."
  (let* ((kept (or (cador-table-answers host) (make-table-answers))) (new (copy-table-answers kept))
         (style nil) (columns nil) (rows nil) (first nil))
    (when (%command-option-p (first tokens) "s" "from style" "l" "data link" "link")
      (%command-notice host "-TABLE: no table style has a table to start from, and data links are not there")
      (return-from %cmd-table (rest tokens)))
    (with-answers (tokens)
      (flet ((number-or-auto (default)
               (or (answer (lambda (token) (if (%command-option-p token "a" "auto") :auto (%whole-answer token)))) default)))
        (setf columns (number-or-auto (ta-columns kept)))
        (when (%input-ended-early-p) (return-from %cmd-table tokens))
        (setf rows (number-or-auto (or (ta-rows kept) (if (%command-bricscad-p) 3 1))))
        (when (%input-ended-early-p) (return-from %cmd-table tokens))
        (unless (eq :auto columns) (setf (ta-columns new) columns))
        (unless (eq :auto rows) (setf (ta-rows new) rows))
        (loop
          (let ((token (first tokens)))
            (cond ((or (null tokens) (%note-input-end token)) (return-from %cmd-table tokens))
                  ((%command-option-p token "s" "style")
                   (pop tokens)
                   (setf style (or (answer (lambda (token)
                                             (let ((name (%plain-string-token token)))
                                               (and name (%table-style-handle host token) token))))
                                   style)))
                  ((and (eq :auto rows) (eq :auto columns) (not (%command-token-point token)) (not (%command-bricscad-p)))
                   ;; AutoCAD has no options then
                   (%note-refused-input "~A, the first corner of -TABLE" token) (pop tokens))
                  ((and (not (and (numberp columns) (eq :auto rows))) (%command-option-p token "w" "width"))
                   (pop tokens)
                   (let ((width (answer #'%positive-answer))) (when width (setf (ta-width new) (%num width)))))
                  ((and (not (and (numberp rows) (eq :auto columns))) (%command-option-p token "h" "height"))
                   (pop tokens)
                   (let ((height (answer #'%whole-answer))) (when height (setf (ta-height new) height))))
                  ((%command-token-point token) (pop tokens) (setf first (%command-token-point token)) (return))
                  (t (%note-refused-input "~A, the place of -TABLE" token) (pop tokens)))))
        (let ((size nil) (x (if *command-ucs* (second *command-ucs*) (list 1.0d0 0.0d0 0.0d0)))
              (y (if *command-ucs* (third *command-ucs*) (list 0.0d0 1.0d0 0.0d0))))
          (when (or (eq :auto rows) (eq :auto columns))
            (let ((other (answer #'%command-token-point)))
              (unless other (return-from %cmd-table tokens))
              (let ((way (%v- other first))) (setf size (list (abs (%dot-product way x)) (abs (%dot-product way y)))))))
          (%command-entity host (%table-of-command host first (copy-list x) style (and (numberp rows) rows) (and (numberp columns) columns)
                                                   (or (ta-width new) (%first-table-width host)) (ta-height new) size))
          ;; BricsCAD forgets the height
          (when (%command-bricscad-p) (setf (ta-height new) 1))
          (setf (cador-table-answers host) new)))))
  tokens)

(define-cador-command "-TABLE" '%cmd-table)
;; Bare TABLE opens the Insert Table dialog in the products; clautolisp is
;; headless, so it runs the -TABLE command-line sequence, as VPORTS / QSELECT do.
(define-cador-command "TABLE" '%cmd-table)
