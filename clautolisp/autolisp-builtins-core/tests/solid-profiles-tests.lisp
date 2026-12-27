;;;; solid-profiles-tests.lisp -- SOLPROF, -FLATSHOT, UNDOENT, the 3D object snaps, APERTURE and BLIPMODE, and VPOINT in a UCS
;;;; (probe-solid-profiles.lsp, -2 and -3, probe-more-commands-34.lsp, 2026-12-27).

(in-package #:clautolisp.autolisp-builtins-core.tests)

(in-suite autolisp-builtins-core-suite)

(defparameter +profiles+
  "(defun g (c d) (cdr (assoc c d)))
(defun many (l / u r x) (foreach x l (if (setq u (assoc x r)) (setq r (subst (cons x (1+ (cdr u))) u r)) (setq r (append r (list (cons x 1)))))) r)
(defun kinds (n / e r) (setq e (cdr (assoc -2 (tblsearch \"BLOCK\" n)))) (while e (setq r (cons (g 0 (entget e)) r) e (entnext e))) (many (acad_strlsort r)))
(defun bx () (command \"_.BOX\" o '(4.0 3.0 2.0)) (entlast))
(defun cy () (command \"_.CYLINDER\" o 2.0 3.0) (entlast))
(defun paper () (setvar \"CMDECHO\" 0) (setvar \"TILEMODE\" 0) (command \"_.MVIEW\" '(0.0 0.0) '(100.0 100.0)) (command \"_.MSPACE\") (iso))
(defun iso () (command \"_.VPOINT\" '(1.0 -1.0 1.0)))
(defun ins (/ e r d) (setq e (entnext)) (while e (setq d (entget e)) (if (= \"INSERT\" (g 0 d)) (setq r (cons (list (substr (g 8 d) 1 3) (kinds (g 2 d))) r))) (setq e (entnext e))) (reverse r))
(defun sp (s a) (apply 'command (append (list \"_.SOLPROF\") s (list \"\") a)) (ins))
(defun fl (a / n) (setq n (entlast)) (apply 'command (cons \"_.-FLATSHOT\" a)) (if (eq n (entlast)) \"none\" (kinds (g 2 (entget (entlast))))))
"
  "SP: the layers of the blocks that SOLPROF makes of S with the answers A, and how many of each type they hold. FL: that of -FLATSHOT.")

(defun %profiles-give (cases dialects)
  (%direct-gives (loop for (source value) in cases collect (list (concatenate 'string +profiles+ source) value)) dialects))

(test solprof-draws-the-seen-and-the-hidden-edges
  (%profiles-give
   '(("(paper) (sp (list (bx)) '(\"_Y\" \"_Y\" \"_Y\"))" "((\"PV-\" ((\"LINE\" . 9))) (\"PH-\" ((\"LINE\" . 3))))")
     ("(paper) (sp (list (cy)) '(\"_Y\" \"_Y\" \"_Y\"))" "((\"PV-\" ((\"ELLIPSE\" . 2) (\"LINE\" . 2))) (\"PH-\" ((\"ELLIPSE\" . 1))))")
     ("(sp (list (bx)) '(\"_Y\" \"_Y\" \"_Y\"))" "nil"))
   +cads+)
  ;; without a layer for them the hidden ones are left out, or drawn like the others
  (%profiles-give
   '(("(paper) (sp (list (bx)) '(\"_N\" \"_Y\" \"_Y\"))" "((\"PV-\" ((\"LINE\" . 9))))"))
   '(:autocad-2022))
  (%profiles-give
   '(("(paper) (sp (list (bx)) '(\"_N\" \"_Y\" \"_Y\"))" "((\"PV-\" ((\"LINE\" . 12))))"))
   '(:bricscad-v25 :bricscad-v27))
  ;; nothing is hidden
  (%profiles-give
   '(("(paper) (command \"_.VPOINT\" '(0.0 0.0 1.0)) (length (sp (list (bx)) '(\"_Y\" \"_Y\" \"_Y\")))" "2")
     ("(paper) (sp (list (bx)) '(\"_Y\" \"_Y\" \"_Y\")) (setq x (tblnext \"LAYER\" T)) (while x (if (wcmatch (g 2 x) \"P[VH]-*\") (setq r (cons (list (substr (g 2 x) 1 3) (g 6 x) (g 70 x)) r))) (setq x (tblnext \"LAYER\"))) (reverse r)" "((\"PH-\" \"Continuous\" 2) (\"PV-\" \"Continuous\" 2))"))
   '(:autocad-2022))
  (%profiles-give
   '(("(paper) (command \"_.VPOINT\" '(0.0 0.0 1.0)) (length (sp (list (bx)) '(\"_Y\" \"_Y\" \"_Y\")))" "1")
     ("(paper) (sp (list (bx)) '(\"_Y\" \"_Y\" \"_Y\")) (setq x (tblnext \"LAYER\" T)) (while x (if (wcmatch (g 2 x) \"P[VH]-*\") (setq r (cons (list (substr (g 2 x) 1 3) (g 6 x) (g 70 x)) r))) (setq x (tblnext \"LAYER\"))) (reverse r)" "((\"PH-\" \"HIDDEN\" 0) (\"PV-\" \"Continuous\" 0))"))
   '(:bricscad-v25 :bricscad-v27)))

(test flatshot-makes-one-block-of-the-view
  (%profiles-give
   '(("(iso) (bx) (fl (list \"_I\" o \"\" \"\" \"\"))" "((\"LINE\" . 12))")
     ("(iso) (cy) (fl (list \"_I\" o \"\" \"\" \"\"))" "((\"ELLIPSE\" . 3) (\"LINE\" . 2))")
     ("(iso) (bx) (fl (list \"_A\" \"_H\" \"_S\" \"_N\" \"\" \"\" \"_I\" o \"\" \"\" \"\"))" "((\"LINE\" . 9))")
     ("(iso) (bx) (fl (list \"_I\" o \"\" \"\" \"\")) (setq n (entlast)) (command \"_.CYLINDER\" '(9.0 0.0 0.0) 1.0 2.0) (command \"_.-FLATSHOT\" \"_R\" n) (kinds (g 2 (entget n)))" "((\"ELLIPSE\" . 3) (\"LINE\" . 14))"))
   '(:bricscad-v27))
  ;; no command of AutoCAD and of BricsCAD V25
  (%profiles-give
   '(("(iso) (bx) (fl (list \"_I\" o \"\" \"\" \"\"))" "\"none\""))
   '(:autocad-2022 :bricscad-v25)))

(test undoent-takes-changes-of-one-object-back
  ;; RETURN is one more; what is taken back stays so when the command is given up
  (%profiles-give
   '(("(setq l (entmakex '((0 . \"LINE\") (10 0.0 0.0 0.0) (11 4.0 0.0 0.0)))) (foreach k '(1 2 3) (command \"_.MOVE\" l \"\" o '(1.0 0.0 0.0))) (defun x0 () (cadr (assoc 10 (entget l)))) (command \"_.UNDOENT\" l 2 \"_X\") (x0)" "1.0")
     ("(setq l (entmakex '((0 . \"LINE\") (10 0.0 0.0 0.0) (11 4.0 0.0 0.0)))) (foreach k '(1 2 3) (command \"_.MOVE\" l \"\" o '(1.0 0.0 0.0))) (defun x0 () (cadr (assoc 10 (entget l)))) (command \"_.UNDOENT\" l 2 \"\" \"_X\") (x0)" "0.0")
     ("(setq l (entmakex '((0 . \"LINE\") (10 0.0 0.0 0.0) (11 4.0 0.0 0.0)))) (foreach k '(1 2 3) (command \"_.MOVE\" l \"\" o '(1.0 0.0 0.0))) (defun x0 () (cadr (assoc 10 (entget l)))) (command \"_.UNDOENT\" l \"\" \"\" \"_R\" \"_X\") (x0)" "2.0")
     ("(setq l (entmakex '((0 . \"LINE\") (10 0.0 0.0 0.0) (11 4.0 0.0 0.0)))) (foreach k '(1 2 3) (command \"_.MOVE\" l \"\" o '(1.0 0.0 0.0))) (defun x0 () (cadr (assoc 10 (entget l)))) (command \"_.UNDOENT\" l 9 \"\" \"_X\") (x0)" "2.0")
     ("(setq l (entmakex '((0 . \"LINE\") (10 0.0 0.0 0.0) (11 4.0 0.0 0.0)))) (foreach k '(1 2 3) (command \"_.MOVE\" l \"\" o '(1.0 0.0 0.0))) (defun x0 () (cadr (assoc 10 (entget l)))) (command \"_.UNDOENT\") (command l) (command 2) (setq a (x0)) (command) (list a (x0))" "(1.0 1.0)"))
   '(:bricscad-v25 :bricscad-v27)))

(test solid-snaps-and-apertures-are-commands
  (%profiles-give
   '(("(mapcar '(lambda (k) (command \"_.-3DOSNAP\" k) (getvar \"3DOSMODE\")) '(\"_ZVER\" \"_ZMID,_ZCEN\" \"_ZKNO\" \"_ZPER,_ZNEA\" \"_NON\" \"_ZNEA\" \"_ZNON\" \"_OFF\" \"\"))" "(2 12 16 96 0 64 1 0 0)"))
   '(:autocad-2022))
  (%profiles-give
   '(("(mapcar '(lambda (k) (command \"_.-3DOSNAP\" k) (getvar \"3DOSMODE\")) '(\"_ZVER\" \"_ZMID,_ZCEN\" \"_ZKNO\" \"_ZPER,_ZNEA\" \"_NON\" \"_ZNEA\" \"_ZNON\" \"_OFF\" \"\"))" "(2 12 16 96 0 64 0 1 1)")
     ("(setvar \"3DOSMODE\" 0) (command \"_.ZVERTEX\") (command \"_.ZKNOT\") (setq a (getvar \"3DOSMODE\")) (command \"_.ZVERTEX\") (setq b (getvar \"3DOSMODE\")) (command \"_.ZNONE\") (list a b (getvar \"3DOSMODE\"))" "(18 16 0)"))
   '(:bricscad-v25 :bricscad-v27))
  (%profiles-give
   '(("(mapcar '(lambda (k) (command \"_.APERTURE\" k) (command) (getvar \"APERTURE\")) '(5 0 51 50))" "(5 5 5 50)")
     ("(command \"_.UCS\" \"_X\" 90.0) (command \"_.VPOINT\" '(1.0 -1.0 1.0)) (command \"_.UCS\" \"_W\") (ro (getvar \"VIEWDIR\"))" "(1.0 -1.0 1.0)"))
   +cads+))
