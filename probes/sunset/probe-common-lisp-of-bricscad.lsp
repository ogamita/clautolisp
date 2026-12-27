;;;; probe-common-lisp-of-bricscad.lsp -- UNTIL, which BricsCAD documents, and what else of Common Lisp it has without saying so.
;;;; For BricsCAD. (2026-12-27)
(vl-load-com)
(close (open okw-result-file "w"))
(defun cl-out (cl-s / cl-f) (setq cl-f (open okw-result-file "a")) (write-line cl-s cl-f) (close cl-f))
(defun cl-try (cl-text / cl-r)
  (setq cl-r (vl-catch-all-apply '(lambda () (eval (read cl-text)))))
  (cl-out (strcat cl-text " => " (if (vl-catch-all-error-p cl-r) (strcat "ERR " (vl-catch-all-error-message cl-r)) (vl-prin1-to-string cl-r)))))
(foreach cl-x
 '("(type until)" "(progn (setq n 0) (until (> n 3) (setq n (1+ n))))" "(progn (setq n 0) (until T (setq n 9)) n)" "(until T)" "(until T 1 2)" "(progn (setq n 0) (until (> n 2) (setq n (1+ n)) 'last))"
   "(let ((a 1) (b 2)) (+ a b))" "(progn (setq a 5) (list (let ((a 1) (b a)) (list a b)) a))" "(progn (setq a 5) (list (let* ((a 1) (b a)) (list a b)) a))" "(let (a (b 2)) (list a b))" "(let ((a 1)))" "(let nil 7)" "(let ((a 1)) (setq a 2) a)" "(let ((a)) a)"
   "(do ((i 0 (1+ i)) (s 0 (+ s i))) ((= i 4) s))" "(do ((i 0 (1+ i))) ((= i 2)))"
   "(progn (setq u nil) (vl-catch-all-apply '(lambda () (unwind-protect (car 1) (setq u 'done)))) u)" "(unwind-protect 1 2 3)"
   "(acons 'a 1 '((b . 2)))" "(atan2 1.0 1.0)" "(nconc (list 1 2) (list 3))" "(nconc nil (list 3))" "(nconc)" "(consp '(1))" "(consp nil)" "(remove 2 '(1 2 3 2))" "(remove '(1) '((1) 2))" "(position 'c '(a b c))" "(position 9 '(1 2))" "(position '(1) '((1)))"
   "(acos 0.5)" "(asin 0.5)" "(tan 1.0)" "(ceiling 1.2)" "(floor 1.8)" "(round 2.5)" "(round 3.5)" "(ceiling -1.2)" "(floor -1.2)" "(ceiling 3)" "(mod 7 3)" "(mod -7 3)" "(mod 7.5 2)" "(floor 7 2)"
   "(symbolp 'a)" "(symbolp nil)" "(symbolp \"a\")" "(symbol-name 'abc)" "(progn (setq sv 8) (symbol-value 'sv))" "(type (symbol-function 'car))" "(symbol-function 'no-such)" "(type (gensym))" "(gensym)" "(gensym \"X\")"
   "(format nil \"~a and ~s\" \"x\" \"y\")" "(format nil \"~d~%\" 12)" "(format \"~a\" 1)" "(format nil \"abc\")"
   "(defmacro mm (x) (list '+ x 1))" "(progn (defmacro mm (x) (list '+ x 1)) (mm 4))" "(type (function mm))" "(progn (defmacro m2 (x &rest y) (cons 'progn y)) (m2 1 2 3))"
   "(aref '(1 2) 1)" "(type aref)" "(boundp 'car)" "(listp nil)" "(numberp 1.5)"
   "(let ((x 1)) (defun lx () x) (lx))" "(progn (let ((x 1)) (defun lx () x)) (lx))"
   "(type when)" "(type unless)" "(type incf)" "(type push)" "(type dotimes)" "(type dolist)" "(type prog1)" "(type return)" "(type block)" "(type loop)" "(type flet)" "(type labels)" "(type case)" "(type setf)" "(type every)" "(type some)" "(type find)" "(type sort)" "(type mapc)" "(type mapcan)" "(type string)" "(type char)" "(type values)" "(type macroexpand)")
 (cl-try cl-x))
(cl-out "END")
