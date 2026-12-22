(in-package #:clautolisp.autolisp-opendcl)

;;;; hatch.lisp -- the functions of the controls that show a hatch pattern.
;;;;
;;;; The patterns are those of the files .pat of the CAD, when they are on the
;;;; support path, or the few that clautolisp has for the command HATCH.

(defun pattern-number (text)
  "The number written in TEXT, such as 1, -.5 or 1.5e-3; NIL when it is not one."
  (let ((position 0) (end (length text)))
    (labels ((next () (and (< position end) (char text position)))
             (accept (characters)
               (when (and (next) (find (next) characters))
                 (prog1 (next) (incf position))))
             (digits ()
               (let ((start position))
                 (loop while (and (next) (digit-char-p (next)))
                       do (incf position))
                 (subseq text start position))))
      (let* ((sign (if (eql #\- (accept "+-")) -1 1))
             (whole (digits))
             (fraction (if (accept ".") (digits) ""))
             (exponent (if (accept "eE")
                           (let ((sign (if (eql #\- (accept "+-")) -1 1))
                                 (digits (digits)))
                             (and (<= 1 (length digits) 2)
                                  (* sign (parse-integer digits))))
                           0))
             (digits (concatenate 'string whole fraction)))
        (and (= position end) exponent (<= 1 (length digits) 40)
             (coerce (* sign (parse-integer digits)
                        (expt 10 (- exponent (length fraction))))
                     'double-float))))))

(defun pattern-line (text)
  "The numbers in TEXT, a line of a pattern: the angle, a point, the offset of
the next line along it and beside it, the dashes. NIL when it is not that."
  (let ((numbers (mapcar (lambda (field) (pattern-number (blankless field)))
                         (uiop:split-string text :separator ","))))
    (and (<= 5 (length numbers)) (notany #'null numbers) numbers)))

(defun blankless (text)
  (string-trim '(#\Space #\Tab #\Return) text))

(defun read-pattern (name file)
  "The lines of the pattern NAME in FILE, a .pat; :UNKNOWN when it has none."
  ;; the descriptions are in any encoding, the rest is in ASCII
  (with-open-file (in file :external-format :iso-8859-1)
    (loop with lines = :unknown
          for text = (read-line in nil)
          for line = (and text (blankless (subseq text 0 (position #\; text))))
          while line
          do (cond ((string= line ""))
                   ((char= #\* (char line 0))
                    (when (listp lines) (return (nreverse lines)))
                    (when (string-equal name (blankless
                                              (subseq line 1 (position #\, line))))
                      (setf lines '())))
                   ((listp lines)
                    (let ((numbers (pattern-line line)))
                      (when numbers (push numbers lines)))))
          finally (return (if (listp lines) (nreverse lines) lines)))))

(defun metric-p ()
  "Whether the current drawing has millimetres."
  (eql 1 (ignore-errors (clautolisp.autolisp-host:host-getvar
                         (current-evaluation-host) "MEASUREMENT"))))

(defun find-pattern (name)
  "The lines of the pattern NAME, or :UNKNOWN."
  (dolist (file (list* (concatenate 'string name ".pat")
                       (if (metric-p)
                           '("acadiso.pat" "iso.pat")
                           '("acad.pat" "default.pat")))
                (let ((host (current-evaluation-host)))
                  (if (typep host 'clautolisp.cador:cador)
                      (clautolisp.cador::%hatch-pattern-lines host name)
                      :unknown)))
    (let* ((path (support-file file))
           (lines (if path
                      (handler-case (read-pattern name path)
                        ((or file-error stream-error) () :unknown))
                      :unknown)))
      (unless (eq lines :unknown) (return lines)))))

(defun scaled-line (line scale)
  "LINE for a drawing where a unit is SCALE times larger."
  ;; the table of clautolisp has single floats: 3.175 is not 3.174999952316284
  (flet ((scaled (number scale)
           (coerce (* scale (rationalize number)) 'double-float)))
    (cons (scaled (first line) 1)
          (mapcar (lambda (number) (scaled number scale)) (rest line)))))

(defun show-pattern (control solidp lines)
  (ask-renderer control "Hatch-SetPattern" (list solidp lines))
  ;; as OpenDCL, whatever the name was
  (autolisp-true-symbol))

(define-list-function (control :hatch) "SetPattern"
  (let ((name (take-string)))
    (no-more-arguments)
    (if (string-equal name "SOLID")
        (show-pattern control t '())
        (let ((lines (find-pattern name)))
          (when (eq lines :unknown)
            (notice "the hatch pattern ~A is not known: no file .pat on the support path has it."
                    name)
            (setf lines '()))
          (show-pattern control nil
                        (loop with scale = (if (metric-p) 1 127/5)
                              for line in lines
                              collect (scaled-line line scale)))))))

(define-list-function (control :hatch) "Clear"
  (no-more-arguments)
  (show-pattern control nil '()))
