;;;; probe-catalogue-gaps-5.lsp -- list and string functions on arguments of another
;;;; type: which elements FOREACH walks, reals as indexes, atoms given to SUBST. Use:
;;;; set okw-result-file to the output path, load. (2026-12-23)
(defun m1-out (s / f) (setq f (open okw-result-file "a")) (write-line s f) (close f))
(defun m1 (src / r)
  (setq m1-log nil r (vl-catch-all-apply '(lambda () (eval (read src))) nil))
  (m1-out (strcat src " => " (if (= (type r) 'VL-CATCH-ALL-APPLY-ERROR) (strcat "ERR " (vl-prin1-to-string (vl-catch-all-error-message r))) (vl-prin1-to-string r))
                  (if m1-log (strcat " ; log " (vl-prin1-to-string m1-log)) ""))))
(m1-out (strcat "product " (vl-princ-to-string (getvar "PRODUCT")) " " (vl-princ-to-string (getvar "ACADVER")) " " (vl-princ-to-string (getvar "_VERNUM")) " LISPSYS " (vl-princ-to-string (getvar "LISPSYS")) " LOCALE " (vl-princ-to-string (getvar "LOCALE"))))
(foreach s '("(foreach x 1 (setq m1-log (cons x m1-log)) 7)" "(foreach x \"ab\" (setq m1-log (cons x m1-log)) 7)" "(foreach x '(1 . 2) (setq m1-log (cons (list x) m1-log)) 7)"
             "(foreach x '(1 2 . 3) (setq m1-log (cons (list x) m1-log)) 7)" "(foreach x 1)" "(foreach x '(1 . 2))" "(foreach x 1.5 7)" "(foreach x 'abc 7)"
             "(last '(1 2 . 3))" "(append '(1 2 . 3) '(4))" "(append '(1 . 2) '(3 . 4))" "(append '(1) '(3 . 4))" "(append '(1 . 2))" "(append '(1 . 2) nil)" "(append '(1 . 2) '(3 . 4) '(5))" "(append 5)" "(append nil 5)" "(append nil 5 nil)"
             "(apply '+ '(1 2 . 3))" "(apply 'list '(1 2 . 3))" "(apply 'list 1)"
             "(subst 1 2 \"a\")" "(subst 1 2 nil)" "(subst 1 2 2)" "(subst 1 2 'a)" "(subst 1 2 2.5)" "(subst 1 2 '(2 (2) 3))" "(subst 1 2 '(3 . 2))" "(subst 1 2 '(2 . 3))" "(subst 1 '(2) '(1 2))"
             "(nth 0.9 '(1 2))" "(nth 1.9 '(1 2))" "(nth -0.5 '(1 2))" "(nth -1.5 '(1 2))" "(nth 2.0 '(1 2))" "(nth \"1\" '(1 2))" "(nth 0 nil)" "(nth 1 nil)" "(nth 0 1)" "(nth 0 '(1 . 2))"
             "(chr 65.9)" "(chr 0.5)" "(chr -0.5)" "(chr 300.7)" "(chr \"A\")" "(itoa 1.5)" "(substr \"abc\" 1.5)" "(substr \"abc\" 2 1.5)" "(boole 1 3.7 1)" "(lsh 1.5 1)" "(logand 3.5 1)" "(~ 1.5)" "(gcd 4.5 2)" "(rem 5.5 2)" "(ascii 5)" "(vl-list->string '(65.5))" "(vl-string-elt \"abc\" 1.5)" "(vl-string-search \"b\" \"abc\" 1.5)" "(vl-string-position 98.5 \"abc\")" "(rtos 1.0 2.5 2)" "(rtos 1.0 2 2.5)" "(angtos 1.0 0.5 2)" "(distof \"1\" 2.5)" "(angtof \"1\" 0.5)"
             "(vl-string-subst nil \"a\" \"b\")" "(vl-string-subst nil \"a\" \"abc\")" "(vl-string-subst 1 \"a\" \"abc\")" "(vl-string-subst 1 \"x\" \"abc\")" "(vl-string-subst \"x\" nil \"abc\")" "(vl-string-subst \"x\" 1 \"abc\")" "(vl-string-subst \"x\" \"a\" nil)" "(vl-string-subst \"x\" \"a\" \"abc\" 99)" "(vl-string-subst \"x\" \"a\" \"abc\" 3)" "(vl-string-subst \"x\" \"a\" \"abc\" -1)" "(vl-string-subst 'x \"a\" \"abc\")" "(vl-string-subst \"x\" 'a \"abc\")"
             "(vl-string-search \"a\" \"abc\" 3)" "(vl-string-search \"\" \"abc\" 3)" "(vl-string-search \"\" \"abc\" 4)" "(vl-string-search \"a\" \"abc\" 4)" "(vl-string-search \"a\" \"\" 0)" "(vl-string-search \"a\" \"\" 1)" "(vl-string-search 'b \"abc\")" "(vl-string-search 'b \"ABC\")" "(vl-string-search \"a\" 'abc)"
             "(vl-string-position 97 \"abc\" 3)" "(vl-string-position 97 \"abc\" 4)" "(vl-string-position 97 \"abc\" 99)" "(vl-string-position 97 \"abc\" -1)" "(vl-string-position 97 \"abc\" 2 T)" "(vl-string-position 97 \"abc\" 0 T)"
             "(distof \"1\" 0)" "(distof \"1\" 5)" "(distof \"1\" 6)" "(distof \"1\" -1)" "(distof \"x\" 9)" "(angtof \"1\" 4)" "(angtof \"1\" 5)" "(angtof \"1\" 9)" "(angtof \"1\" -1)" "(angtof \"x\" 9)")
  (m1 s))
(m1-out "DONE")
(princ)
