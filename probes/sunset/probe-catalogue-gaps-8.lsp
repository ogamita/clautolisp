;;;; probe-catalogue-gaps-8.lsp -- ENTMOD of a list with only some of the entity's
;;;; groups: which others stay; and -LAYER Set of a layer that is not there (last: a
;;;; refused answer may end an accoreconsole script). In a new drawing. (2026-12-23)
(defun nl () (setq *l* (entmakex '((0 . "LINE") (62 . 3) (39 . 2.0) (10 0 0 0) (11 10 0 0)))))
(defun dat (e) (vl-remove-if '(lambda (p) (member (car p) '(-1 5 330 100 67 410 210))) (entget e)))
(defun m1-out (s / f) (setq f (open okw-result-file "a")) (write-line s f) (close f))
(defun m1 (src / r)
  (setvar "ERRNO" 0)
  (setq m1-log nil r (vl-catch-all-apply '(lambda () (eval (read src))) nil))
  (m1-out (strcat src " => " (if (= (type r) 'VL-CATCH-ALL-APPLY-ERROR) (strcat "ERR " (vl-prin1-to-string (vl-catch-all-error-message r))) (vl-prin1-to-string r)) " ; ERRNO " (itoa (getvar "ERRNO"))
                  (if m1-log (strcat " ; log " (vl-prin1-to-string m1-log)) ""))))
(m1-out (strcat "product " (vl-princ-to-string (getvar "PRODUCT")) " " (vl-princ-to-string (getvar "ACADVER")) " " (vl-princ-to-string (getvar "_VERNUM")) " LISPSYS " (vl-princ-to-string (getvar "LISPSYS")) " LOCALE " (vl-princ-to-string (getvar "LOCALE"))))
(foreach s (list "(progn (nl) (dat *l*))"
             "(progn (nl) (entmod (list (cons -1 *l*) '(8 . \"0\"))) (dat *l*))"
             "(progn (nl) (entmod (list (cons -1 *l*) '(62 . 5))) (dat *l*))"
             "(progn (nl) (entmod (list (cons -1 *l*) '(10 1 1 1))) (dat *l*))"
             "(progn (nl) (entmod (list (cons -1 *l*))) (dat *l*))"
             "(progn (nl) (entmod (vl-remove-if '(lambda (p) (= (car p) 62)) (entget *l*))) (dat *l*))"
             "(progn (nl) (entmod (vl-remove-if '(lambda (p) (= (car p) 39)) (entget *l*))) (dat *l*))"
             "(progn (nl) (entmod (vl-remove-if '(lambda (p) (= (car p) 10)) (entget *l*))) (dat *l*))"
             "(progn (nl) (entmod (vl-remove-if '(lambda (p) (= (car p) 0)) (entget *l*))) (dat *l*))"
             "(progn (nl) (entmod (list (cons -1 *l*) '(0 . \"CIRCLE\") '(40 . 2.0))) (dat *l*))"
             "(progn (nl) (entmod (list (cons -1 *l*) '(40 . 2.0))) (dat *l*))"
             "(progn (nl) (entmod (list (cons -1 *l*) '(8 . \"NEWLAY\"))) (list (dat *l*) (tblsearch \"LAYER\" \"NEWLAY\")))"
             "(progn (nl) (entmod (list (cons -1 *l*) '(6 . \"NOLT\"))) (dat *l*))"
             "(progn (setq *p* (entmakex '((0 . \"LWPOLYLINE\") (100 . \"AcDbEntity\") (100 . \"AcDbPolyline\") (90 . 3) (70 . 0) (10 0 0) (42 . 0.5) (10 10 0) (10 10 10)))) (dat *p*))"
             "(progn (entmod (list (cons -1 *p*) '(70 . 1))) (dat *p*))"
             "(progn (entmod (list (cons -1 *p*) '(90 . 2) '(10 1 1) '(10 2 2))) (dat *p*))"
             "(progn (entmod (list (cons -1 *p*) '(10 5 5))) (dat *p*))"
             "(progn (setq *t* (entmakex '((0 . \"TEXT\") (10 0 0 0) (40 . 1) (1 . \"a\") (50 . 0.5)))) (entmod (list (cons -1 *t*) '(1 . \"bb\"))) (dat *t*))"
             "(progn (nl) (setq *x* (entmod (list (cons -1 *l*) '(8 . \"\")))) (list *x* (dat *l*)))"
             "(progn (nl) (setq *x* (entmod (list (cons -1 *l*) '(8 . \"a*b\")))) (list *x* (dat *l*)))"
             "(progn (nl) (entdel *l*) (setq *x* (entmod (list (cons -1 *l*) '(8 . \"0\")))) (entdel *l*) (list *x* (dat *l*)))"
             "(progn (command \"_.-LAYER\" \"_S\" \"PCAT_NOPE\" \"\") (list (tblsearch \"LAYER\" \"PCAT_NOPE\") (getvar \"CLAYER\") (getvar \"CMDACTIVE\")))")
  (m1 s))
(m1-out "DONE")
(princ)
