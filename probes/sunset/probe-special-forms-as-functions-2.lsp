;;;; probe-special-forms-as-functions-2.lsp -- AND, OR and COMMAND given to the VL- functions, and their values
;;;; called. (2026-12-25)
(vl-load-com)
(close (open okw-result-file "w"))
(defun sf-out (s / f) (setq f (open okw-result-file "a")) (write-line s f) (close f))
(sf-out (strcat "product " (vl-princ-to-string (getvar "PRODUCT")) " " (vl-princ-to-string (getvar "ACADVER"))))
(setvar "CMDECHO" 0)
(defun sf-do (src / r e)
  (sf-out (strcat "? " src))
  (setq a nil b nil p 5 q nil f nil e (entlast))
  (setq r (vl-catch-all-apply '(lambda () (eval (read src)))))
  (while (> (getvar "CMDACTIVE") 0) (command))
  (sf-out (strcat src " => " (if (vl-catch-all-error-p r) (strcat "ERR " (vl-catch-all-error-message r)) (vl-prin1-to-string r))
                  (if (eq e (entlast)) "" (strcat " ; made " (cdr (assoc 0 (entget (entlast)))))))))
(foreach s
  '("(vl-catch-all-apply 'command (list \"_.POINT\" '(1.0 1.0)))"
    "(vl-catch-all-apply 'vl-cmdf (list \"_.POINT\" '(2.0 1.0)))"
    "(vl-catch-all-apply (function (lambda () (command \"_.POINT\" '(3.0 1.0)))) nil)"
    "(apply 'command (list \"_.POINT\" '(4.0 1.0)))"
    "(mapcar 'command (list \"_.POINT\" '(5.0 1.0)))"
    "(vl-catch-all-apply 'or '(nil 1))" "(vl-catch-all-apply 'and nil)"
    "(vl-every 'and '(1 nil))" "(vl-every 'and '(1 2))" "(vl-some 'or '(nil 2))" "(vl-remove-if-not 'and '(1 nil 2))" "(vl-member-if 'or '(nil 2 3))"
    "(vl-member-if-not 'or '(1 nil 3))" "(vl-remove-if 'or '(1 nil 3))"
    "(vl-every 'if '(1))" "(vl-some 'progn '(nil 4))"
    "(apply and '(1 nil))" "(progn (setq f and) (f 1 2))" "(type and)" "(type or)" "(type command)" "(type if)" "(progn (setq f or) (apply 'f '(nil 1)))"
    "(apply (function and) '(1 2))" "(apply (function or) '(nil nil))" "(mapcar (function and) '(1 nil) '(2 3))")
  (sf-do s))
(sf-out "DONE")
(princ)
