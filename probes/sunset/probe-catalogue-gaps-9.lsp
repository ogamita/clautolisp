;;;; probe-catalogue-gaps-9.lsp -- after -7 and -8: integers to a negative power; what
;;;; ENTMOD returns for a partial list, with and without the subclass marker, and the
;;;; vertices of an LWPOLYLINE; what (ssget "_A"), "_L" and "_P" take. In a new
;;;; drawing. (2026-12-23)
(defun nl () (setq *l* (entmakex '((0 . "LINE") (62 . 3) (10 0 0 0) (11 10 0 0)))))
(defun dat (e) (vl-remove-if '(lambda (p) (member (car p) '(-1 5 330 100 67 410 210 43 38 39 40 41 91))) (entget e)))
(defun em (e l) (cons (if (entmod (cons (cons -1 e) l)) 'yes) (cons (getvar "ERRNO") (dat e))))
(defun np () (setq *p* (entmakex '((0 . "LWPOLYLINE") (100 . "AcDbEntity") (100 . "AcDbPolyline") (90 . 3) (70 . 0) (10 0 0) (42 . 0.5) (10 10 0) (10 10 10)))))
(defun hs (s / i r) (if s (progn (setq i 0) (repeat (sslength s) (setq r (cons (cdr (assoc 40 (entget (ssname s i)))) r) i (1+ i))) (reverse r))))
(defun ci (r lay spc) (entmakex (append (list '(0 . "CIRCLE") (cons 8 lay) (cons 40 r) '(10 0 0 0)) spc)))
(defun ly (n f c) (entmakex (list '(0 . "LAYER") '(100 . "AcDbSymbolTableRecord") '(100 . "AcDbLayerTableRecord") (cons 2 n) (cons 70 f) (cons 62 c) '(6 . "Continuous"))))
(defun m1-out (s / f) (setq f (open okw-result-file "a")) (write-line s f) (close f))
(defun m1 (src / r)
  (setvar "ERRNO" 0)
  (setq m1-log nil r (vl-catch-all-apply '(lambda () (eval (read src))) nil))
  (m1-out (strcat src " => " (if (= (type r) 'VL-CATCH-ALL-APPLY-ERROR) (strcat "ERR " (vl-prin1-to-string (vl-catch-all-error-message r))) (vl-prin1-to-string r)) " ; ERRNO " (itoa (getvar "ERRNO"))
                  (if m1-log (strcat " ; log " (vl-prin1-to-string m1-log)) ""))))
(m1-out (strcat "product " (vl-princ-to-string (getvar "PRODUCT")) " " (vl-princ-to-string (getvar "ACADVER")) " " (vl-princ-to-string (getvar "_VERNUM")) " LISPSYS " (vl-princ-to-string (getvar "LISPSYS")) " LOCALE " (vl-princ-to-string (getvar "LOCALE"))))
(foreach s (list "(expt 2 -1)"
             "(expt 2 -2)"
             "(expt 3 -1)"
             "(expt 1 -1)"
             "(expt -1 -1)"
             "(expt -1 -2)"
             "(expt -2 -1)"
             "(expt 10 -3)"
             "(expt 2.0 -1)"
             "(expt 2 -1.0)"
             "(expt 0 0)"
             "(expt 0 0.0)"
             "(expt 0.0 0)"
             "(expt 5 0)"
             "(expt 0 2)"
             "(expt 0 -1.5)"
             "(progn (nl) (em *l* '((62 . 5))))"
             "(progn (nl) (em *l* '((10 1 1 1))))"
             "(progn (nl) (em *l* '((100 . \"AcDbLine\") (10 1 1 1))))"
             "(progn (nl) (em *l* '((100 . \"AcDbEntity\") (10 1 1 1))))"
             "(progn (nl) (em *l* '((0 . \"LINE\") (10 1 1 1))))"
             "(progn (nl) (em *l* '((0 . \"CIRCLE\"))))"
             "(progn (nl) (em *l* '((40 . 2.0))))"
             "(progn (nl) (em *l* '((100 . \"AcDbLine\") (40 . 2.0))))"
             "(progn (nl) (em *l* '((62 . 5) (40 . 2.0))))"
             "(progn (nl) (em *l* '((6 . \"NOLT\"))))"
             "(progn (nl) (em *l* '((62 . 5) (6 . \"NOLT\"))))"
             "(progn (nl) (em *l* '((62 . 256))))"
             "(progn (nl) (em *l* '((62 . 5) (62 . 6))))"
             "(progn (np) (em *p* '((70 . 1))))"
             "(progn (np) (em *p* '((100 . \"AcDbPolyline\") (70 . 1))))"
             "(progn (np) (em *p* '((100 . \"AcDbPolyline\") (90 . 2) (10 1 1) (10 2 2))))"
             "(progn (np) (em *p* '((100 . \"AcDbPolyline\") (10 1 1) (10 2 2))))"
             "(progn (np) (em *p* '((100 . \"AcDbPolyline\") (90 . 3) (70 . 1))))"
             "(progn (np) (em *p* '((62 . 4))))"
             "(progn (np) (em *p* '((8 . \"PL\"))))"
             "(progn (ly \"FROZ\" 1 7) (ly \"LOCK\" 4 7) (ly \"OFF\" 0 -7) (ci 1.0 \"0\" nil) (ci 2.0 \"FROZ\" nil) (ci 3.0 \"LOCK\" nil) (ci 4.0 \"OFF\" nil) (ci 5.0 \"0\" '((67 . 1))) (entdel (ci 6.0 \"0\" nil)) (hs (ssget \"_X\" '((0 . \"CIRCLE\")))))"
             "(hs (ssget \"_P\"))"
             "(hs (ssget \"_A\" '((0 . \"CIRCLE\"))))"
             "(hs (ssget \"_P\"))"
             "(hs (ssget \"_L\"))"
             "(hs (ssget \"_P\"))"
             "(progn (ci 7.0 \"0\" nil) (hs (ssget \"_L\")))"
             "(progn (ci 7.0 \"0\" nil) (hs (ssget \"L\" '((40 . 1.0)))))"
             "(progn (ci 8.0 \"FROZ\" nil) (hs (ssget \"_L\")))"
             "(progn (ci 9.0 \"OFF\" nil) (hs (ssget \"_L\")))"
             "(progn (ci 10.0 \"0\" '((67 . 1))) (hs (ssget \"_L\")))"
             "(progn (setq s (ssget \"_X\" '((40 . 1.0)))) (list (hs (ssget \"_P\")) (hs (ssget \"_P\" '((40 . 7.0))))))"
             "(progn (setq s (ssget \"_X\" '((40 . 7.0)))) (ssadd (entlast) s) (hs (ssget \"_P\")))"
             "(progn (setq s (ssget \"_X\" '((40 . 7.0)))) (entdel (ssname s 0)) (hs (ssget \"_P\")))"
             "(progn (ssget \"_X\" '((40 . 99.0))) (hs (ssget \"_P\")))"
             "(eq (ssget \"_P\") (ssget \"_P\"))")
  (m1 s))
(m1-out "DONE")
(princ)
