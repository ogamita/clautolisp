;;;; wildcards.lisp -- the patterns of WCMATCH, which the filters of SSGET and the names given to commands follow too.
;;;; Measured in AutoCAD 2022 and BricsCAD V25: probes/sunset/probe-wildcards-in-filters.lsp and -2.lsp.
;;;;
;;;;   *  any text             #  a digit      `c      the character c itself, a comma too
;;;;   ?  any character        @  a letter     [abc]   one of them, or of a range a-c; [~abc] none of them
;;;;   ~  at the start: what the rest does not match       .  neither a letter nor a digit
;;;;   ,  stands between patterns, also inside brackets

(in-package #:clautolisp.autolisp-runtime)

(defun wildcard-alternatives (pattern)
  "The patterns between the commas of PATTERN that are not after a backquote."
  (let ((parts '()) (start 0) (place 0))
    (loop while (< place (length pattern))
          do (case (char pattern place)
               (#\` (incf place 2))
               (#\, (push (subseq pattern start place) parts) (incf place) (setf start place))
               (t (incf place))))
    (nreverse (cons (subseq pattern start) parts))))

(defun wildcard-pattern-p (text)
  "Whether TEXT has a character with a meaning in a pattern."
  (and (find-if (lambda (c) (find c "*?#@.~[`,")) text) t))

(defun %class-end (pattern start product)
  "The place of the bracket that ends the class whose first character is at START; NIL when it is open. A ] that comes first is one of the
characters on AutoCAD."
  (let ((first (if (and (< start (length pattern)) (char= #\~ (char pattern start))) (1+ start) start)))
    (position #\] pattern :start (if (eq :bricscad product) start (min (1+ first) (length pattern))))))

(defun %in-class-p (character class)
  "Whether CLASS, a text like a-z_, has CHARACTER."
  (loop with place = 0
        while (< place (length class))
          thereis (cond ((and (< (+ place 2) (length class)) (char= #\- (char class (1+ place))))
                         (prog1 (char<= (char class place) character (char class (+ place 2))) (incf place 3)))
                        (t (prog1 (char= (char class place) character) (incf place))))))

(defun %matches-one-pattern-p (text pattern product)
  (let ((ends (length text)) (last (length pattern)))
    (labels ((after (at next) (matches-p (1+ at) next))
             (matches-p (at next)
               (if (= next last)
                   (= at ends)
                   (let ((token (char pattern next)))
                     (cond ((char= token #\*)
                            (let ((next (or (position #\* pattern :start next :test-not #'eql) last)))
                              (or (= next last) (loop for place from at to ends thereis (matches-p place next)))))
                           ((= at ends) nil)
                           (t (let ((c (char text at)))
                                (case token
                                  (#\? (after at (1+ next)))
                                  (#\# (and (digit-char-p c) (after at (1+ next))))
                                  (#\@ (and (alpha-char-p c) (after at (1+ next))))
                                  (#\. (and (not (alphanumericp c)) (after at (1+ next))))
                                  (#\` (if (< (1+ next) last)
                                           (and (char= c (char pattern (1+ next))) (after at (+ next 2)))
                                           ;; the last character is itself on AutoCAD, and nothing on BricsCAD
                                           (and (not (eq :bricscad product)) (char= c #\`) (after at last))))
                                  (#\[ (let* ((end (%class-end pattern (1+ next) product))
                                              ;; an open class ends with the pattern on BricsCAD
                                              (end (or end (and (eq :bricscad product) (< (1+ next) last) last)))
                                              (class (and end (subseq pattern (1+ next) end)))
                                              (none (and class (plusp (length class)) (char= #\~ (char class 0)))))
                                         (and class (plusp (length class))
                                              (if none (not (%in-class-p c (subseq class 1))) (%in-class-p c class))
                                              (after at (min last (1+ end))))))
                                  (t (and (char= c token) (after at (1+ next))))))))))))
      (matches-p 0 0))))

(defun wcmatch-p (text pattern &key product fold)
  "Whether TEXT is matched by PATTERN, as WCMATCH takes it on PRODUCT, :AUTOCAD unless it is :BRICSCAD; FOLD ignores case."
  (let ((text (if fold (string-upcase text) text)) (pattern (if fold (string-upcase pattern) pattern)))
    (loop for one in (wildcard-alternatives pattern)
            thereis (if (and (plusp (length one)) (char= #\~ (char one 0)))
                        (not (%matches-one-pattern-p text (subseq one 1) product))
                        (%matches-one-pattern-p text one product)))))
