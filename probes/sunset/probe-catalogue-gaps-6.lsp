;;;; probe-catalogue-gaps-6.lsp -- follow-up of -5: POLAR and the dimension of its
;;;; point, the operators of BOOLE, one argument to MAX / MIN / + / - / * / /, more
;;;; reals given for integers. Same use. (2026-12-23)
(defun m1-out (s / f) (setq f (open okw-result-file "a")) (write-line s f) (close f))
(defun m1 (src / r)
  (setq m1-log nil r (vl-catch-all-apply '(lambda () (eval (read src))) nil))
  (m1-out (strcat src " => " (if (= (type r) 'VL-CATCH-ALL-APPLY-ERROR) (strcat "ERR " (vl-prin1-to-string (vl-catch-all-error-message r))) (vl-prin1-to-string r))
                  (if m1-log (strcat " ; log " (vl-prin1-to-string m1-log)) ""))))
(m1-out (strcat "product " (vl-princ-to-string (getvar "PRODUCT")) " " (vl-princ-to-string (getvar "ACADVER")) " " (vl-princ-to-string (getvar "_VERNUM")) " LISPSYS " (vl-princ-to-string (getvar "LISPSYS")) " LOCALE " (vl-princ-to-string (getvar "LOCALE"))))
(foreach s '("(polar '(0 0) 0 1)" "(polar '(0 0 5) 0 1)" "(polar '(1.0 2.0) 0.0 1.0)" "(polar '(0 0 5 6) 0 1)" "(polar '(0) 0 1)" "(polar nil 0 1)"
             "(polar '(0 0) \"a\" 1)" "(polar '(0 0 \"a\") 0 1)" "(boole -1 3 5)" "(boole 0 3 5)" "(boole 1 3 5)" "(boole 2 3 5)"
             "(boole 3 3 5)" "(boole 4 3 5)" "(boole 5 3 5)" "(boole 6 3 5)" "(boole 7 3 5)" "(boole 8 3 5)"
             "(boole 9 3 5)" "(boole 10 3 5)" "(boole 11 3 5)" "(boole 12 3 5)" "(boole 13 3 5)" "(boole 14 3 5)"
             "(boole 15 3 5)" "(boole 16 3 5)" "(boole 6 1 2 4)" "(boole 8 1 2 4)" "(boole 2 7 2 1)" "(boole 4 1 3 7)"
             "(boole 1)" "(boole 6)" "(boole 1 5)" "(boole 6 5)" "(boole 8 5)" "(boole 0 5)"
             "(boole 1.5 3 1)" "(boole 1 3 1.5)" "(boole 1 -1.5 7)" "(max \"a\")" "(min \"a\")" "(+ \"a\")"
             "(- \"a\")" "(* \"a\")" "(/ \"a\")" "(max nil)" "(min nil)" "(+ nil)"
             "(- nil)" "(* nil)" "(/ nil)" "(max '(1))" "(min '(1))" "(+ '(1))"
             "(- '(1))" "(* '(1))" "(/ '(1))" "(lsh 1 1.5)" "(lsh -1.5 1)" "(vl-string-subst \"x\" \"b\" \"abc\" 1.5)"
             "(vl-string-position 98 \"abc\" 1.5)" "(chr 1e10)" "(nth 1e10 '(1))" "(substr \"abc\" 0.5)" "(substr \"abc\" 1 -0.5)" "(substr \"abc\" 1 nil)"
             "(vl-string-elt \"abc\" -0.5)" "(vl-string-search \"b\" \"abc\" -0.5)" "(distof \"x\" 0)" "(distof \"x\" 6)" "(angtof \"N\" 4)" "(angtof \"1d30'\" 4)"
             "(angtof \"x\" 4)" "(subst 1 2 \"2\")" "(append nil '(1 . 2) nil)" "(append '(1 . 2) '(3) nil)")
  (m1 s))
(m1-out "DONE")
(princ)
