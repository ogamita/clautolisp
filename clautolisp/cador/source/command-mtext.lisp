;;;; command-mtext.lisp -- MTEXT and -MTEXT.
;;;; Measured on AutoCAD 2022, BricsCAD V25 and V27: probes/sunset/probe-mtext-command.lsp.

(in-package #:clautolisp.cador)

(defstruct (mtext-options (:conc-name mto-))
  "What the options of -MTEXT chose: the height, the style, the attachment (71), the angle, and for the columns their
kind (75), the width of all of them and their height."
  height style (attachment 1) (rotation 0.0d0) (columns 0) width (column-height nil))

(defun %fixed-style-height (host name)
  "The height of the text style NAME, or NIL when it has none of its own."
  (let* ((style (cador-find-table-record host :style name)) (height (and style (cdr (assoc 40 (symbol-table-record-data style))))))
    (and (realp height) (plusp height) (%num height))))

(defun %mtext-spacing-factor (token height)
  "The factor of the line spacing that TOKEN gives. On AutoCAD that is a number and x, or the distance of the lines of a text
with HEIGHT; on BricsCAD the number is the factor."
  (%report-edit-option "the line spacing of -MTEXT" "a number is the distance of the lines, and 2x is a factor" "a number is the factor")
  (let ((text (and (stringp token) (string-right-trim " " token))))
    (cond ((%command-bricscad-p) (%command-token-number token))
          ((and text (plusp (length text)) (char-equal #\x (char text (1- (length text)))))
           (%command-token-number (subseq text 0 (1- (length text)))))
          (t (let ((distance (%command-token-number token))) (and distance (/ (* 3 distance) (* 5 height))))))))

(defun %take-mtext-spacing (host tokens height)
  "At least or Exactly, and the spacing: they go to TSPACETYPE and TSPACEFAC, for the next texts too. The rest of TOKENS."
  (with-answers (tokens)
    (let ((type (answer (lambda (token)
                          (cond ((%command-option-p token "a" "atleast" "at least") 1) ((%command-option-p token "e" "exactly") 2)))))
          (factor (answer (lambda (token)
                            (let ((factor (%mtext-spacing-factor token height))) (and factor (<= 0.25d0 factor 4) factor))))))
      (when type (host-setvar host "TSPACETYPE" type))
      (when factor (host-setvar host "TSPACEFAC" (%num factor)))))
  tokens)

(defun %take-mtext-columns (tokens options)
  "(values TOKENS WIDTH) of the option Columns: no columns, columns of a fixed number, or as many as the text needs. With
columns, and without them on BricsCAD, the text comes next, and WIDTH is that of the text."
  (with-answers (tokens)
    (flet ((size () (or (answer #'%positive-answer) 0)))
      (case (answer (lambda (token)
                      (cond ((%command-option-p token "s" "static") :static) ((%command-option-p token "d" "dynamic") :dynamic)
                            ((%command-option-p token "n" "none" "no" "no columns") :none))))
        (:static
         (let ((whole (size)))
           (size) (size)                ; how many, and between them
           (setf (mto-columns options) 1 (mto-column-height options) (size))
           (values tokens whole)))
        (:dynamic
         (let* ((column (size)) (gutter (size)))
           (setf (mto-columns options) 2 (mto-column-height options) (size))
           (values tokens (+ column column gutter))))
        (t (%report-edit-option "-MTEXT with Columns None" "the other corner is asked for" "the text comes next, without a width")
         (values tokens (if (%command-bricscad-p) 0 nil)))))))

(defun %mtext-place (first second options)
  "(values POINT WIDTH) of a text between two corners: the corner, the middle of a side or the middle of all that its
attachment names. The sides are turned with the text on AutoCAD, not on BricsCAD."
  (let* ((turned (not (%command-bricscad-p))) (angle (if turned (mto-rotation options) 0.0d0))
         (along (list (cos angle) (sin angle) 0.0d0)) (up (list (- (sin angle)) (cos angle) 0.0d0))
         (way (%v- (%3d second) (%3d first))) (x (%dot-product way along)) (y (%dot-product way up)))
    (unless (zerop (mto-rotation options))
      (%report-edit-option "-MTEXT with a Rotation and two corners" "the sides of its area are turned" "they are along the axes"))
    (multiple-value-bind (row column) (floor (1- (mto-attachment options)) 3)
      (values (%v+ (%3d first)
                   (%v+ (%v* (+ (min 0 x) (* column 1/2 (abs x))) along)
                        (%v* (- (max 0 y) (* row 1/2 (abs y))) up)))
              (abs x)))))

(defun %cmd-mtext (host tokens)
  "MTEXT, -MTEXT: the first corner, the options Height, Justify, Line spacing, Rotation, Style, Width and Columns, the other
corner, and the lines of the text until RETURN. The height, the style and the line spacing are kept for the next texts."
  (let ((point (%command-token-point (first tokens))) (options (make-mtext-options)) (place nil) (width nil))
    (unless point (return-from %cmd-mtext tokens))
    (pop tokens)
    (flet ((height ()
             (or (mto-height options)
                 (let ((size (%sysvar-value host "TEXTSIZE" 2.5d0))) (if (and (realp size) (plusp size)) (%num size) 2.5d0)))))
      (with-answers (tokens)
        (loop
          (let ((token (first tokens)))
            (cond ((or (null tokens) (%note-input-end token)) (return-from %cmd-mtext tokens))
                  ((%command-token-point token)
                   (pop tokens)
                   (multiple-value-setq (place width) (%mtext-place point (%command-token-point token) options))
                   (return))
                  ((%command-option-p token "h" "height")
                   (pop tokens)
                   (let ((height (answer #'%positive-answer))) (when height (setf (mto-height options) (%num height)))))
                  ((%command-option-p token "j" "justify")
                   (pop tokens)
                   (let ((place (answer (lambda (token)
                                          (position-if (lambda (name) (%command-option-p token name))
                                                       '("tl" "tc" "tr" "ml" "mc" "mr" "bl" "bc" "br"))))))
                     (when place (setf (mto-attachment options) (1+ place)))))
                  ((%command-option-p token "l" "linespacing" "line spacing")
                   (setf tokens (%take-mtext-spacing host (rest tokens) (height))))
                  ((%command-option-p token "r" "rotation")
                   (pop tokens)
                   (let ((angle (answer (lambda (token)
                                          ;; BricsCAD has no base point for the angle
                                          (when (or (%command-token-number token) (null (%command-token-point token))
                                                    (progn (%report-edit-option "-MTEXT with a point for the Rotation"
                                                                                "the direction from the first corner" "it is refused")
                                                           (not (%command-bricscad-p))))
                                            (%command-token-angle token point))))))
                     (when angle (setf (mto-rotation options) angle))))
                  ((%command-option-p token "s" "style")
                   (pop tokens)
                   (let ((name (answer (lambda (token)
                                         (let* ((name (%plain-string-token token))
                                                (style (and name (cador-find-table-record host :style name))))
                                           (and style (symbol-table-record-name style)))))))
                     (when name
                       (setf (mto-style options) name)
                       (let ((fixed (%fixed-style-height host name))) (when fixed (setf (mto-height options) fixed))))))
                  ((%command-option-p token "w" "width")
                   (pop tokens)
                   (let ((given (answer (lambda (token)
                                          (let ((number (%command-token-number token)) (end (%command-token-point token)))
                                            (cond (number (abs number)) (end (%vlen (%v- (%3d end) (%3d point))))))))))
                     (when given (setf width given place point) (return))))
                  ((%command-option-p token "c" "columns")
                   (multiple-value-setq (tokens width) (%take-mtext-columns (rest tokens) options))
                   (when width (setf place point) (return)))
                  (t (%note-refused-input "~A, the other corner of -MTEXT" token) (pop tokens))))))
      (let ((lines (loop for token = (first tokens)
                         while (and tokens (not (equal token "")) (%plain-string-token token))
                         collect (pop tokens))))
        ;; the text is made when RETURN ends it
        (unless (equal "" (first tokens)) (%note-input-end (first tokens)) (return-from %cmd-mtext tokens))
        (pop tokens)
        (let ((height (height)))
          (%command-entity
           host
           (append (list (cons 0 "MTEXT") (cons 100 "AcDbEntity") (cons 100 "AcDbMText") (cons 8 (%current-layer-name host))
                         (cons 10 (mapcar #'%num (%3d place))) (cons 40 height) (cons 71 (mto-attachment options))
                         (cons 7 (or (mto-style options) (%current-text-style-name host)))
                         (cons 1 (format nil "~{~A~^\\P~}" lines))
                         (cons 73 (%sysvar-value host "TSPACETYPE" 1)) (cons 44 (%num (%sysvar-value host "TSPACEFAC" 1.0d0))))
                   (unless (zerop (mto-rotation options))
                     (list (cons 11 (%spatial (%direction (mto-rotation options)))) (cons 50 (mto-rotation options))))
                   (when (and width (plusp width)) (list (cons 41 (%num width))))
                   (when (mto-column-height options)
                     (append (list (cons 46 (%num (mto-column-height options))))
                             (and (%bricscad-p) (list (cons 75 (mto-columns options))))))))
          (when (mto-style options) (host-setvar host "TEXTSTYLE" (mto-style options)))
          ;; the height of a style stays in the style on BricsCAD
          (when (and (mto-height options)
                     (not (and (%command-bricscad-p) (mto-style options) (%fixed-style-height host (mto-style options)))))
            (host-setvar host "TEXTSIZE" height))))))
  tokens)

(define-cador-command '("MTEXT" "-MTEXT") '%cmd-mtext)
