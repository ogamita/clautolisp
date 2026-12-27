;;;; probe-common-lisp-of-bricscad-2.lsp -- the finer points of DO, UNTIL and the Common Lisp functions of BricsCAD.
;;;; (A DEFUN of LET ends BricsCAD V25, V26 and V27: not in the list.)
;;;; For BricsCAD. (2026-12-27)
(vl-load-com)
(close (open okw-result-file "w"))
(defun cl-out (cl-s / cl-f) (setq cl-f (open okw-result-file "a")) (write-line cl-s cl-f) (close cl-f))
(defun cl-try (cl-text / cl-r)
  (setq cl-r (vl-catch-all-apply '(lambda () (eval (read cl-text)))))
  (cl-out (strcat cl-text " => " (if (vl-catch-all-error-p cl-r) (strcat "ERR " (vl-catch-all-error-message cl-r)) (vl-prin1-to-string cl-r)))))
(foreach cl-x
 '("(type do)" "(type let)" "(type acons)" "(type gensym)" "(type symbol-value)" "(type format)" "(type defmacro)"
   "(do ((i 0 (1+ i)) (j 5)) ((> i 2) (list i j)))"
   "(do ((i 0 (1+ i)) (j 5 i)) ((> i 2) (list i j)))"
   "(progn (setq acc nil) (do ((i 0 (1+ i))) ((> i 2) 'a acc) (setq acc (cons i acc)) (setq acc (cons 'x acc))))"
   "(progn (setq i 77) (do ((i 0 (1+ i))) ((> i 2))) i)"
   "(progn (setq k 7) (do ((k 1) (m k)) (T (list k m))))"
   "(progn (setq c 0) (do () ((> c 3) c) (setq c (1+ c))))"
   "(do (a (b)) (T (list a b)))"
   "(do ((i 0 (1+ i))) (nil) (if (> i 2) (car 1)))"
   "(do ((i 0)) ((setq i (1+ i))))"
   "(do 5 (T 1))" "(do ((5 0)) (T 1))" "(do ((i 0 1 2)) (T 1))"
   "(progn (setq n 0) (until (= n 2) (setq n (1+ n))) n)" "(until 5 1)" "(until 'abc)"
   "(progn (defun until (a b) (list 'mine a b)) (until 1 2))" "(type until)"
   "(progn (defun do (a b) (list 'mine a b)) (do 1 2))" "(type do)"
   "(progn (setq f1 (list 1 2)) (nconc f1 (list 3)) f1)" "(nconc (list 1) nil (list 2))" "(nconc (list 1) 2)" "(nconc 1 (list 2))" "(nconc nil)" "(nconc nil nil)" "(nconc 5)" "(nconc (list 1) (list 2) (list 3) 4)" "(nconc \"a\" (list 1))"
   "(acons 1 2 3)" "(acons 'a '(1 2) nil)" "(acons 'a)" "(acons nil nil nil)" "(acons 'a 1 'b)"
   "(atan2 1 2)" "(atan2 0 -1)" "(atan2 -1 0)" "(atan2 0 0)" "(atan2 1.0)" "(atan2 \"a\" 1)" "(atan2 1 nil)" "(atan2 -1.0 -1.0)"
   "(consp '(1 . 2))" "(consp 5)" "(consp \"a\")" "(consp)" "(consp 1 2)"
   "(symbolp 5)" "(symbolp T)" "(symbolp '(a))" "(symbolp)" "(symbolp 'unset-one)" "(symbolp car)"
   "(symbol-name nil)" "(symbol-name T)" "(symbol-name \"a\")" "(symbol-name 5)" "(symbol-name)"
   "(symbol-value 'pi)" "(symbol-value 5)" "(symbol-value 'car)"
   "(symbol-function 'cl-out)" "(type (symbol-function 'cl-out))" "(symbol-function car)" "(symbol-function \"car\")" "(symbol-function nil)" "(symbol-function 5)" "((symbol-function '+) 1 2)" "(apply (symbol-function '+) '(1 2))" "(progn (setq sfv 5) (symbol-function 'sfv))" "(type (symbol-function 'if))"
   "(eq (gensym) (gensym))" "(progn (setq g1 (gensym) g2 (gensym)) (- (atoi (substr (vl-symbol-name g2) 2)) (atoi (substr (vl-symbol-name g1) 2))))" "(vl-symbol-name (gensym))" "(progn (setq g3 (gensym)) (eq g3 (read (vl-symbol-name g3))))"
   "(remove 1 '(1 1.0 2))" "(remove 1.0 '(1 1.0 2))" "(remove \"a\" '(\"a\" \"b\"))" "(remove \"a\" '(\"A\"))" "(remove nil '(nil 1))" "(remove 1 nil)" "(remove 1 5)" "(remove 1 '(1 2 . 3))" "(remove 0.1 (list (- 0.3 0.2)))" "(progn (setq e1 '(1)) (remove e1 (list e1 2)))"
   "(vl-remove '(1) '((1) 2))" "(vl-remove 1.0 '(1 2))" "(vl-remove \"a\" '(\"a\" \"b\"))"
   "(position 1 '(2 1.0 1))" "(position 1.0 '(1))" "(position \"a\" '(\"b\" \"a\"))" "(position nil '(1 nil))" "(position 1 nil)" "(position 1 5)" "(progn (setq e1 '(1)) (position e1 (list 2 e1)))"
   "(vl-position '(1) '((1)))" "(vl-position 1.0 '(1))"
   "(mod 7 -3)" "(mod -7 -3)" "(mod 7 0)" "(mod 7.0 2)" "(mod 7 2.0)" "(mod 7)" "(mod \"a\" 2)"
   "(floor 1e12)" "(floor \"a\")" "(floor -0.5)" "(ceiling -0.5)" "(ceiling 7 2)" "(ceiling 1e12)" "(round -2.5)" "(round -1.5)" "(round 0.5)" "(round 1e12)" "(round 5)" "(type (floor 2.0))" "(floor nil)")
 (cl-try cl-x))
(cl-out "END")
