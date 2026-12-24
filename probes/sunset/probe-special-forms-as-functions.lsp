;;;; probe-special-forms-as-functions.lsp -- what APPLY, MAPCAR, VL-CATCH-ALL-APPLY and a call through a
;;;; variable do of the operators that do not evaluate all their arguments. (2026-12-24)
(vl-load-com)
(close (open okw-result-file "w"))
(defun sf-out (s / f) (setq f (open okw-result-file "a")) (write-line s f) (close f))
(sf-out (strcat "product " (vl-princ-to-string (getvar "PRODUCT")) " " (vl-princ-to-string (getvar "ACADVER"))))
;; one line per case, on the disk before the next one
(defun sf-do (src / r)
  (sf-out (strcat "? " src))
  (setq a nil b nil p 5 q nil)
  (setq r (vl-catch-all-apply '(lambda () (eval (read src)))))
  (sf-out (strcat src " => " (if (vl-catch-all-error-p r) (strcat "ERR " (vl-catch-all-error-message r)) (vl-prin1-to-string r))
                  " ; " (vl-prin1-to-string (list a b p q)))))
(foreach s
  '("(mapcar 'set '(a b) '(1 2))" "(apply 'set '(a 3))" "(apply 'set (list 'a 'p))" "(apply 'set '(a))" "(apply 'set '(a 1 b 2))" "(mapcar set '(a b) '(1 2))"
    "(set 'a 1 'b 2)" "(set 'a)"
    "(mapcar 'setq '(a b) '(1 2))" "(apply 'setq '(a 3))" "(apply 'setq '(a 3 b 4))" "(apply 'setq '(a p))"
    "(apply 'and '(1 2 3))" "(apply 'and '(1 nil 3))" "(apply 'and nil)" "(apply 'and '(p q))" "(apply 'and '((setq a 1) (setq b 2)))" "(mapcar 'and '(1 nil) '(1 1))"
    "(apply 'or '(1 2 3))" "(apply 'or '(nil nil))" "(apply 'or nil)" "(apply 'or '(q))" "(apply 'or '((setq a 1) (setq b 2)))" "(mapcar 'or '(1 nil) '(nil nil))" "(apply or '(nil 1))"
    "(apply 'if '(1 2 3))" "(apply 'if '(nil 2 3))" "(apply 'if '(q p 3))" "(apply 'if '(1 (setq a 7) (setq b 8)))" "(mapcar 'if '(1 nil) '(2 3) '(4 5))"
    "(apply 'progn '(1 2 3))" "(apply 'progn '(p))" "(apply 'progn '((setq a 1) (setq b 2)))" "(mapcar 'progn '(1 2))"
    "(apply 'quote '(3))" "(apply 'quote '(p))" "(mapcar 'quote '(a (b c)))" "(apply 'function '(p))"
    "(apply 'cond '((q 1) (t 2)))" "(apply 'cond '((1 2)))" "(mapcar 'cond '((1 2) (nil 3)))"
    "(apply 'while '(nil 1))" "(apply 'repeat '(2 (setq a (cons 1 a))))" "(apply 'foreach '(x (1 2) (setq a x)))" "(apply 'foreach '(x '(1 2) (setq a x)))"
    "(apply 'lambda '((x) x))" "(apply 'defun '(sf-f (x) (list x x)))" "(sf-f 2)" "(apply 'defun-q '(sf-g (x) (list x)))" "(sf-g 2)"
    "(apply 'trace '(sf-f))" "(apply 'untrace '(sf-f))"
    "((eval 'if) nil 1 2)" "((eval 'and) 1 nil)" "((eval 'set) 'a 4)" "(progn (setq f set) (f 'a 4))" "(progn (setq f if) (f nil (setq a 1) (setq b 2)))" "(progn (setq f setq) (f a 4))"
    "(vl-catch-all-apply 'and '(1 nil))" "(vl-catch-all-apply 'set '(a 6))" "(vl-catch-all-apply 'setq '(a 6))" "(vl-catch-all-apply 'if '(q 1 2))"
    "(vl-every 'or '(1 nil))" "(vl-some 'and '(1 nil))" "(vl-remove-if 'and '(1 nil 2))" "(vl-sort '(3 1 2) '<)")
  (sf-do s))
(sf-out "DONE")
(princ)
