;;;; -*- mode:lisp; coding:utf-8 -*-
;;;; acet-regex.lisp -- the patterns of ACET-STR-FIND and ACET-STR-REPLACE
;;;; given their REGEX flag (deferred-acet-regex).
;;;;
;;;; Each product's syntax is parsed HERE, by this file's own parsers, and
;;;; turned into a cl-ppcre parse tree (an s-expression) that cl-ppcre then
;;;; compiles: cl-ppcre's Perl-syntax reader never sees a user's pattern, so
;;;; what is accepted and what it means is decided here, from what the
;;;; products do (pjb, 2026-12-18: "we must implement the same regexp syntax
;;;; and convert to cl-ppcre sexps").
;;;;
;;;; Measured 2026-12-18 / -20 in GUI AutoCAD 2022 (fr, Express Tools) and
;;;; GUI BricsCAD V25.2 (fr_FR), three rounds of probes
;;;; (probes/sunset/probe-acet-regex-*.lsp, results/acet-regex-*.txt). The
;;;; two products do not share a syntax:
;;;;
;;;; AUTOCAD -- a small regular-expression engine, with backtracking:
;;;;   c        a character (the ignore-case flag folds it)
;;;;   .        any character, a line break too
;;;;   x* x+    greedy repetition of the previous atom
;;;;   [abc] [a-z] [^a-z]   a class: ranges, ^ first negates, - first or last
;;;;            and \] are literal, ] first closes it (an empty class);
;;;;            the ignore-case flag does NOT fold a class
;;;;   \t       a tab; \c any other character c, literally
;;;;   ^ $      start / end of the string; elsewhere they match nowhere
;;;;   ? ( ) | { } # @ , ~ `  literal characters
;;;;   A * or + with nothing to repeat, and an unclosed [, make the pattern
;;;;   invalid: ACET-STR-FIND answers -1, ACET-STR-REPLACE the string as is.
;;;;   The replacement is literal, but \<digit> is replaced by nothing.
;;;;   Not reproduced: AutoCAD hangs on a** / a*+ and on a replacement whose
;;;;   pattern matches the empty string (clautolisp refuses a** as invalid
;;;;   and replaces no empty match), and its [^...] replacement runs past the
;;;;   string's end ("X1XXX...X4" for "a1b"; clautolisp gives "X1X").
;;;;
;;;; BRICSCAD -- WCMATCH-style wildcards searched within the string:
;;;;   #  a digit;  @  a letter;  ?  any one character;
;;;;   *  ONE character or none (greedy) -- not WCMATCH's any sequence;
;;;;   [abc] [a-z] [~a-z]  a class (~ first negates; ^ is literal there);
;;;;   `c  c literally;  a,b  alternatives;  ~p (first)  the first position
;;;;   where p does not match;  every other character, \ included, literal.
;;;;   .  a non-alphanumeric character in ACET-STR-FIND, ANY character in
;;;;      ACET-STR-REPLACE;  ^ $  literal in ACET-STR-FIND, the start / end
;;;;      of the string in ACET-STR-REPLACE.  The ignore-case flag folds
;;;;      everything, classes included.  The replacement is literal.
;;;;
;;;; Matching is cl-ppcre's: leftmost, then the greedy choices first, with
;;;; backtracking -- what both products do on every case measured.

(in-package #:clautolisp.autolisp-builtins-core)

(define-condition acet-regex-invalid (error)
  ((pattern :initarg :pattern :reader acet-regex-invalid-pattern)
   (reason :initarg :reason :reader acet-regex-invalid-reason))
  (:report (lambda (c stream)
             (format stream "invalid pattern ~S: ~A"
                     (acet-regex-invalid-pattern c) (acet-regex-invalid-reason c)))))

(defvar *rx-pattern* "")
(defvar *rx-position* 0)

(defun %rx-invalid (reason)
  (error 'acet-regex-invalid :pattern *rx-pattern* :reason reason))

(defun %rx-peek (&optional (offset 0))
  (let ((i (+ *rx-position* offset)))
    (and (< i (length *rx-pattern*)) (char *rx-pattern* i))))

(defun %rx-next ()
  (let ((c (%rx-peek)))
    (unless c (%rx-invalid "unexpected end"))
    (incf *rx-position*)
    c))

(defun %rx-any-character ()
  "Any character, a line break too (cl-ppcre's :EVERYTHING leaves it out)."
  '(:alternation :everything #\Newline))

(defparameter +rx-nothing+ '(:negative-lookahead :void)
  "A tree that matches nowhere.")

(defun %rx-folded (c ignore-case)
  "The character C, both cases when IGNORE-CASE."
  (if (and ignore-case (char/= (char-upcase c) (char-downcase c)))
      (list :char-class (char-downcase c) (char-upcase c))
      c))

;;; --- AutoCAD ------------------------------------------------------

(defun %acad-class ()
  "A [...] class, the [ read. ] first closes it."
  (let ((negated (and (eql (%rx-peek) #\^) (%rx-next)))
        (items '()))
    (loop
      (let ((c (%rx-peek)))
        (cond
          ((null c) (%rx-invalid "an unclosed ["))
          ((char= c #\]) (%rx-next) (return))
          (t
           (%rx-next)
           (let ((item (if (and (char= c #\\) (%rx-peek)) (%rx-next) c)))
             (if (and (eql (%rx-peek) #\-) (%rx-peek 1) (char/= (%rx-peek 1) #\]))
                 (progn
                   (%rx-next)
                   (let* ((d (%rx-next))
                          (to (if (and (char= d #\\) (%rx-peek)) (%rx-next) d)))
                     (push (if (char<= item to) (list :range item to) item) items)))
                 (push item items)))))))
    (if (and (null items) (not negated))
        +rx-nothing+                              ; [] matches nothing
        (cons (if negated :inverted-char-class :char-class) (nreverse items)))))

(defun %acad-atom (ignore-case)
  (let ((c (%rx-next)))
    (case c
      (#\. (%rx-any-character))
      (#\[ (%acad-class))
      (#\^ :start-anchor)
      (#\$ :modeless-end-anchor-no-newline)
      (#\\ (let ((d (%rx-next)))
             (if (char= d #\t) #\Tab (%rx-folded d ignore-case))))
      ((#\* #\+) (%rx-invalid "nothing to repeat"))
      (t (%rx-folded c ignore-case)))))

(defun acet-regex-autocad-tree (pattern ignore-case)
  "PATTERN in AutoCAD's syntax as a cl-ppcre parse tree."
  (let ((*rx-pattern* pattern) (*rx-position* 0) (items '()))
    (loop while (%rx-peek)
          do (let ((atom (%acad-atom ignore-case)))
               (case (%rx-peek)
                 ((#\* #\+)
                  (let ((min (if (char= (%rx-next) #\*) 0 1)))
                    (when (member (%rx-peek) '(#\* #\+))
                      ;; a** / a*+ hang AutoCAD: refused here
                      (%rx-invalid "a repetition of a repetition"))
                    (push (list :greedy-repetition min nil atom) items)))
                 (t (push atom items)))))
    (if items (cons :sequence (nreverse items)) :void)))

;;; --- BricsCAD -----------------------------------------------------

(defun %bricscad-class ()
  (let ((negated (and (eql (%rx-peek) #\~) (%rx-next)))
        (items '()))
    (loop
      (let ((c (%rx-peek)))
        (cond
          ((null c) (return-from %bricscad-class nil))   ; unclosed: [ is literal
          ((and (char= c #\]) items) (%rx-next) (return))
          (t
           (%rx-next)
           (let ((item (if (and (char= c #\`) (%rx-peek)) (%rx-next) c)))
             (if (and (eql (%rx-peek) #\-) (%rx-peek 1) (char/= (%rx-peek 1) #\]))
                 (progn
                   (%rx-next)
                   (let ((to (%rx-next)))
                     (push (if (char<= item to) (list :range item to) item) items)))
                 (push item items)))))))
    (cons (if negated :inverted-char-class :char-class) (nreverse items))))

(defun %bricscad-atom (mode)
  (let ((c (%rx-next)))
    (case c
      (#\# '(:char-class (:range #\0 #\9)))
      (#\@ '(:char-class (:range #\a #\z) (:range #\A #\Z)))
      (#\? (%rx-any-character))
      (#\* (list :greedy-repetition 0 1 (%rx-any-character)))
      (#\. (if (eq mode :replace)
               (%rx-any-character)
               '(:inverted-char-class (:range #\a #\z) (:range #\A #\Z) (:range #\0 #\9))))
      (#\` (if (%rx-peek) (%rx-next) #\`))
      (#\^ (if (eq mode :replace) :start-anchor #\^))
      (#\$ (if (eq mode :replace) :modeless-end-anchor-no-newline #\$))
      (#\[ (let ((save *rx-position*))
             (or (%bricscad-class)
                 (progn (setf *rx-position* save) #\[))))
      (t c))))

(defun %bricscad-sequence (mode)
  (let ((items '()))
    (loop while (and (%rx-peek) (char/= (%rx-peek) #\,))
          do (push (%bricscad-atom mode) items))
    (if items (cons :sequence (nreverse items)) :void)))

(defun acet-regex-bricscad-tree (pattern mode)
  "PATTERN in BricsCAD's syntax (MODE :FIND or :REPLACE) as a parse tree."
  (let ((*rx-pattern* pattern) (*rx-position* 0))
    (if (and (eql (%rx-peek) #\~) (> (length pattern) 1))
        ;; ~p: the first position where p does not match
        (progn (%rx-next)
               (list :sequence (list :negative-lookahead (%bricscad-sequence mode))
                     (%rx-any-character)))
        (let ((branches (list (%bricscad-sequence mode))))
          (loop while (eql (%rx-peek) #\,)
                do (%rx-next) (push (%bricscad-sequence mode) branches))
          (if (rest branches) (cons :alternation (nreverse branches)) (first branches))))))

;;; --- The two operations -------------------------------------------

(defun %acet-scanner (pattern ignore-case product mode)
  (if (eq product :bricscad)
      (cl-ppcre:create-scanner
       (let ((tree (acet-regex-bricscad-tree pattern mode)))
         (if ignore-case (list :sequence '(:flags :case-insensitive-p) tree) tree)))
      (cl-ppcre:create-scanner (acet-regex-autocad-tree pattern ignore-case))))

(defun acet-regex-find (pattern string ignore-case &optional (product :autocad))
  "The 0-based start of PATTERN's first match in STRING, or NIL; :INVALID
when AutoCAD would answer -1. An empty pattern finds nothing on BricsCAD
(and matches at the start on AutoCAD)."
  (handler-case
      (and (not (and (eq product :bricscad) (zerop (length pattern))))
           (values (cl-ppcre:scan (%acet-scanner pattern ignore-case product :find) string)))
    (acet-regex-invalid () :invalid)))

(defun %acad-replacement (replacement)
  "AutoCAD's replacement text: literal, \\<digit> replaced by nothing."
  (with-output-to-string (out)
    (loop with i = 0
          while (< i (length replacement))
          do (let ((c (char replacement i))
                   (n (and (< (1+ i) (length replacement)) (char replacement (1+ i)))))
               (if (and (char= c #\\) n (digit-char-p n))
                   (incf i 2)
                   (progn (write-char c out) (incf i)))))))

(defun acet-regex-replace (pattern replacement string ignore-case &optional (product :autocad))
  "STRING with every non-empty match of PATTERN replaced by REPLACEMENT;
STRING itself when the pattern is invalid (AutoCAD)."
  (handler-case
      (let ((scanner (%acet-scanner pattern ignore-case product :replace))
            (text (if (eq product :bricscad) replacement (%acad-replacement replacement)))
            (start 0))
        ;; ALL-MATCHES scans the whole string, so ^ and $ keep their meaning
        (with-output-to-string (out)
          (loop for (s e) on (cl-ppcre:all-matches scanner string) by #'cddr
                unless (= s e)               ; an empty match: no replacement
                  do (write-string string out :start start :end s)
                     (write-string text out)
                     (setf start e))
          (write-string string out :start start)))
    (acet-regex-invalid () string)))
