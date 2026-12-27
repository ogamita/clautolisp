;;;; mtext-layout.lisp -- the size of the text of an MTEXT, its groups 42 and 43.
;;;; Measured in AutoCAD 2022, BricsCAD V25.2 and V27.1:
;;;; probes/sunset/probe-dimension-points.lsp and -points-2.lsp.
;;;;
;;;; A line of text is a list of runs: (HEIGHT STRING) or, for a stacked fraction,
;;;; (HEIGHT UPPER MARK LOWER), MARK being one of ^ / #. With *MTEXT-LOOKS* a run has a fifth element, its look: a
;;;; property list with :COLOR, :TRUE-COLOR, :FONT, :WIDTH, :SLANT, :UNDER, :OVER and :STRUCK.

(in-package #:clautolisp.cador)

(defun %mtext-line-step (size height)
  "From a line whose text is SIZE high to the next one, in an MTEXT of the text height HEIGHT: 5/3 when they are the same."
  (+ (* 4/3 size) (* 1/3 height)))

(defparameter *percent-codes* '((#\c . 8709) (#\d . 176) (#\p . 177))
  "The letter after %% -> the code of the character it stands for.")

(defvar *mtext-looks* nil
  "Whether the runs of a text have their look; without it, what changes the size in a way we do not know is an error.")

(define-condition unknown-mtext-code (error) ()
  (:documentation "A formatting code that changes the size of the text in a way we do not know."))

(defun %without-percent-codes (text)
  "TEXT with the characters that %%c, %%d and %%p stand for."
  (if (search "%%" text)
      (with-output-to-string (out)
        (loop with i = 0
              while (< i (length text))
              do (let ((code (and (< (+ i 2) (length text)) (string= "%%" text :start2 i :end2 (+ i 2))
                                  (cdr (assoc (char-downcase (char text (+ i 2))) *percent-codes*)))))
                   (cond (code (write-char (code-char code) out) (incf i 3))
                         (t (write-char (char text i) out) (incf i))))))
      text))

(defun %mtext-height-code (code height)
  "The text height after \\H with the argument CODE: a height, or a factor when it ends with x."
  (let* ((relative (and (plusp (length code)) (char-equal #\x (char code (1- (length code))))))
         (value (ignore-errors
                 (let ((*read-eval* nil) (*read-default-float-format* 'double-float))
                   (read-from-string (if relative (subseq code 0 (1- (length code))) code))))))
    (unless (and (realp value) (plusp value)) (error 'unknown-mtext-code))
    (if relative (* height value) (%num value))))

(defun %mtext-runs (text height)
  "The lines of the MTEXT contents TEXT, as runs. Signals UNKNOWN-MTEXT-CODE."
  (let ((text (%without-percent-codes text)) (i 0) (heights (list height)) (looks (list '()))
        (lines '()) (line '()) (characters '()))
    (labels ((next () (prog1 (if (< i (length text)) (char text i) (error 'unknown-mtext-code))
                        (incf i)))
             (end-run ()
               (when characters
                 (push (list* (first heights) (coerce (reverse characters) 'string)
                              (and *mtext-looks* (list nil nil (first looks))))
                       line)
                 (setf characters '())))
             (end-line ()
               ;; spaces at the end of a line have no width
               (when (find #\Space characters :test #'char/=)
                 (loop while (char= #\Space (first characters)) do (pop characters)))
               (end-run) (push (nreverse line) lines) (setf line '()))
             (argument ()
               (let ((end (or (position #\; text :start i) (error 'unknown-mtext-code))))
                 (prog1 (subseq text i end) (setf i (1+ end)))))
             (stack (code)
               (let ((at (or (position-if (lambda (c) (find c "^/#")) code)
                             (error 'unknown-mtext-code))))
                 (end-run)
                 (push (list* (first heights) (subseq code 0 at) (char code at) (subseq code (1+ at))
                              (and *mtext-looks* (list (first looks))))
                       line)))
             (look (property value)
               (end-run)
               (setf (first looks) (list* property value (first looks))))
             (number-of (code)
               (or (parse-integer code :junk-allowed t) (error 'unknown-mtext-code)))
             (look-code (code)
               ;; true when CODE only says how the text looks
               (when *mtext-looks*
                 (case code
                   (#\C (look :color (number-of (argument))) (setf (getf (first looks) :true-color) nil) t)
                   (#\c (look :true-color (number-of (argument))) t)
                   ((#\f #\F) (look :font (argument)) t)
                   (#\W (look :width (%mtext-height-code (string-right-trim "xX" (argument)) 1.0d0)) t)
                   (#\Q (look :slant (* (/ pi 180) (number-of (argument)))) t)
                   ((#\T #\p) (argument) t)
                   (#\L (look :under t) t) (#\l (look :under nil) t)
                   (#\O (look :over t) t) (#\o (look :over nil) t)
                   (#\K (look :struck t) t) (#\k (look :struck nil) t)))))
      (loop while (< i (length text))
            do (let ((char (next)))
                 (case char
                   (#\{ (end-run) (push (first heights) heights) (push (first looks) looks))
                   (#\} (end-run) (when (rest heights) (pop heights) (pop looks)))
                   (#\\ (let ((code (next)))
                          (case code
                            (#\P (end-line))
                            ((#\\ #\{ #\}) (push code characters))
                            (#\~ (push (if *mtext-looks* (code-char 160) #\Space) characters))
                            (#\H (end-run)
                             (setf (first heights) (%mtext-height-code (argument) (first heights))))
                            (#\S (stack (argument)))
                            ;; \U+XXXX, a character by its code
                            (#\U (let ((digits (and (<= (+ i 5) (length text)) (char= #\+ (char text i))
                                                    (parse-integer text :start (1+ i) :end (+ i 5)
                                                                        :radix 16 :junk-allowed t))))
                                   (unless digits (error 'unknown-mtext-code))
                                   (push (code-char digits) characters) (incf i 5)))
                            ;; a color, an alignment: the size is the same
                            (#\A (argument))
                            ((#\C #\c) (unless (look-code code) (argument)))
                            ;; lines under, over and through the text do not change its size
                            (t (unless (or (look-code code) (find code "LlOoKk")) (error 'unknown-mtext-code))))))
                   (t (push char characters)))))
      (end-line)
      (nreverse lines))))

(defun %ink (string height)
  "(values WIDTH LOW HIGH LEFT RIGHT ADVANCE) of STRING."
  (multiple-value-bind (x0 y0 x1 y1 advance)
      (clautolisp.autolisp-runtime:text-ink-box string height :bricscad t)
    (values (- x1 x0) y0 y1 x0 x1 advance)))

(defun %stack-ink (height upper mark lower)
  "(values WIDTH HIGH ADVANCE) of a stacked fraction: it stands on the baseline, a third of the
text height between its two parts; next to each other with #."
  (multiple-value-bind (width low high left right advance) (%ink upper height)
    (declare (ignore left))
    (multiple-value-bind (width-2 low-2 high-2 left-2 right-2 advance-2) (%ink lower height)
      (declare (ignore left-2))
      (let* ((space (/ height 3)) (both (+ (- high low) (- high-2 low-2))))
        (if (char= mark #\#)
            (let ((whole (+ width space width-2)))
              (values whole both (+ whole (- advance-2 right-2))))
            (values (max width width-2) (+ both space)
                    (if (> width width-2)
                        (+ width (- advance right))
                        (+ width-2 (- advance-2 right-2)))))))))

(defun %mtext-line-box (runs height)
  "(values WIDTH LOW HIGH TEXT-HEIGHT) of the line RUNS; it goes up to its text height at least."
  (let ((pen 0.0d0) (from nil) (to nil) (low 0.0d0) (high 0.0d0)
        (size (reduce #'max runs :key #'first :initial-value (if runs 0.0d0 height))))
    (loop for (run-height upper mark lower) in runs
          do (if mark
                 (multiple-value-bind (width top advance) (%stack-ink run-height upper mark lower)
                   (setf from (min (or from pen) pen) to (max (or to pen) (+ pen width))
                         high (max high top))
                   (incf pen advance))
                 (multiple-value-bind (width y0 y1 x0 x1 advance) (%ink upper run-height)
                   (declare (ignore width))
                   (setf from (min (or from (+ pen x0)) (+ pen x0))
                         to (max (or to (+ pen x1)) (+ pen x1))
                         low (min low y0) high (max high y1))
                   (incf pen advance))))
    (values (- (or to 0.0d0) (or from 0.0d0)) low (max high size) size)))

(defun %words-of-runs (runs)
  "The words of the line RUNS, as (RUNS . SPACE): the parts a word is made of, and the run of the space before it."
  (let ((words '()) (word '()) (space nil))
    (loop for run in runs for (height string mark) = run for look = (cddr run)
          do (if mark
                 (push run word)
                 (loop for from = 0 then (1+ to) for to = (position #\Space string :start from)
                       for part = (subseq string from to)
                       do (when (string/= "" part) (push (list* height part look) word))
                          (when to
                            (push (cons (reverse word) space) words)
                            (setf word '() space (list* height " " look)))
                       while to)))
    (reverse (cons (cons (reverse word) space) words))))

(defun %joined-runs (runs)
  "RUNS, those next to each other that look the same being one."
  (let ((joined '()))
    (dolist (run runs (reverse joined))
      (let ((last (first joined)))
        (if (and last (not (third last)) (not (third run)) (eql (first last) (first run)) (equal (cddr last) (cddr run)))
            (setf (first joined) (list* (first run) (concatenate 'string (second last) (second run)) (cddr run)))
            (push run joined))))))

(defvar *mtext-cuts-words* nil "Whether a word wider than the text is cut, as in the cell of a table.")

(defun %cut-word (runs height width)
  "The lines of the line RUNS, at most WIDTH wide, cut after any character: one at least is in each."
  (let ((lines '()) (line '()))
    (dolist (run runs)
      (dolist (piece (if (cddr run) (list run) (map 'list (lambda (char) (list (first run) (string char))) (second run))))
        (let ((longer (%joined-runs (append line (list piece)))))
          (if (or (null line) (<= (values (%mtext-line-box longer height)) width))
              (setf line longer)
              (progn (push line lines) (setf line (list piece)))))))
    (reverse (cons line lines))))

(defun %wrapped-line (runs height width)
  "The lines RUNS makes when it is at most WIDTH wide: it is cut between words."
  (if (<= (values (%mtext-line-box runs height)) width)
      (list runs)
      (let ((lines '()) (line nil))
        (loop for (word . space) in (%words-of-runs runs) for first = t then nil
              for longer = (if (or first (null line)) word (append line (list space) word))
              do (cond ((<= (values (%mtext-line-box (%joined-runs longer) height)) width) (setf line longer))
                       (t (when line (push line lines))
                          (setf line word)
                          ;; what is left of a word that is cut goes on with the next one: "$1,234.5" "0 EUR"
                          (when (and *mtext-cuts-words* (> (values (%mtext-line-box (%joined-runs word) height)) width))
                            (let ((pieces (reverse (%cut-word (%joined-runs word) height width))))
                              (setf line (first pieces) lines (append (rest pieces) lines)))))))
        (mapcar #'%joined-runs (reverse (cons line lines))))))

(defun %mtext-extents (text height &optional (width 0.0d0) &key exact (factor 1))
  "(values WIDTH HEIGHT) of the ink of the MTEXT contents TEXT in the Standard style, in a box
WIDTH wide, or 0 for any width; NIL when we do not know. The lines are FACTOR times as far apart as usual; with EXACT,
the group 73 being 2, as far as for the text HEIGHT whatever theirs, and what they have above and below does not
count (BricsCAD V26, 2026-12-25: probes/sunset/probe-line-spacing-and-groups-twice.lsp)."
  (if (string= text "")
      ;; AutoCAD counts the line that is not there; BricsCAD what is below it, when EXACT
      (values 0.0d0 (* height (- (if exact 4/3 1) (if (%bricscad-p) 1 0))))
      (handler-case
          (let* ((lines (loop for runs in (%mtext-runs text height)
                              append (if (plusp width) (%wrapped-line runs height width) (list runs))))
                 (widest 0.0d0) (over 0.0d0) (steps 0.0d0) (last 0.0d0) (below 0.0d0))
            ;; what a line has over its text height counts, wherever it is
            (loop for runs in lines for first = t then nil
                  do (multiple-value-bind (line-width low high size) (%mtext-line-box runs height)
                       (setf widest (max widest line-width) below (- low) over (max over (- high size)))
                       (unless first (incf steps (* factor (%mtext-line-step last height))))
                       (setf last size)))
            (values widest
                    (if exact
                        (* height (+ 4/3 (* 5/3 factor (max 0 (1- (length lines))))))
                        (+ last over steps below))))
        (unknown-mtext-code () nil))))
