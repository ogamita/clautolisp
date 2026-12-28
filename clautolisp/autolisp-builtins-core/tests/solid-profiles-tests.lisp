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

(defparameter +curved-profiles+
  "(setvar \"CMDECHO\" 0) (setvar \"DELOBJ\" 0)
(defun spl (l w z / n k i) (setq n (length l) k '(0.0 0.0 0.0 0.0) i 1) (repeat (- n 4) (setq k (cons (float i) k) i (1+ i))) (repeat 4 (setq k (cons (float i) k))) (entmake (append (list '(0 . \"SPLINE\") '(100 . \"AcDbEntity\") '(100 . \"AcDbSpline\") '(210 0.0 0.0 1.0) (cons 70 (+ 8 (if (equal (car l) (last l)) 1 0))) '(71 . 3) (cons 72 (+ n 4)) (cons 73 n) '(74 . 0)) (mapcar '(lambda (x) (cons 40 x)) (reverse k)) (mapcar '(lambda (x) (list 10 (* w (car x)) (* w (cadr x)) z)) l))) (entlast))
(setq hill '((0.0 0.0 0.0) (2.0 5.0 0.0) (6.0 6.0 0.0) (9.0 4.0 0.0) (10.0 0.0 0.0)))
(defun ln (a b) (entmakex (list '(0 . \"LINE\") (cons 10 a) (cons 11 b))))
(defun cr (z r) (entmakex (list '(0 . \"CIRCLE\") (list 10 0.0 0.0 z) (cons 40 r))))
(defun pz (l z c) (entmakex (append (list '(0 . \"LWPOLYLINE\") '(100 . \"AcDbEntity\") '(100 . \"AcDbPolyline\") (cons 90 (length l)) (cons 70 c) (cons 38 z)) (mapcar '(lambda (p) (cons 10 p)) l))))
(defun rg (l) (command \"_.REGION\") (foreach x l (command x)) (command \"\") (entlast))
(defun dome () (rg (list (spl hill 1.0 0.0) (ln '(0.0 0.0 0.0) '(10.0 0.0 0.0)))))
(defun leaf (z k) (spl '((0.0 0.0 0.0) (4.0 -2.0 0.0) (9.0 0.0 0.0) (10.0 5.0 0.0) (5.0 8.0 0.0) (0.0 5.0 0.0) (0.0 0.0 0.0)) k z))
(defun lo (l) (setvar \"LOFTNORMALS\" 1) (command \"_.LOFT\" \"_MO\" \"_SO\") (foreach e l (command e)) (command \"\" \"\") (setq s (entlast)))
(defun rounded (x y x2 y2 r z) (entmakex (append (list '(0 . \"LWPOLYLINE\") '(100 . \"AcDbEntity\") '(100 . \"AcDbPolyline\") '(90 . 8) '(70 . 1) (cons 38 z)) (apply 'append (mapcar '(lambda (p b) (list (cons 10 p) (cons 42 b))) (list (list (+ x r) y) (list (- x2 r) y) (list x2 (+ y r)) (list x2 (- y2 r)) (list (- x2 r) y2) (list (+ x r) y2) (list x (- y2 r)) (list x (+ y r))) '(0.0 0.414213562373095 0.0 0.414213562373095 0.0 0.414213562373095 0.0 0.414213562373095))))))
(defun long (n / e r) (setq e (cdr (assoc -2 (tblsearch \"BLOCK\" n))) r 0.0) (while e (if (/= \"ENDBLK\" (g 0 (entget e))) (setq r (+ r (vlax-curve-getdistatparam e (vlax-curve-getendparam e))))) (setq e (entnext e))) r)
(defun lengths (v / e d r) (paper) (command \"_.VPOINT\" v) (command \"_.ZOOM\" \"_E\") (command \"_.SOLPROF\" s \"\" \"_Y\" \"_Y\" \"_Y\")
  (setq e (entnext)) (while e (setq d (entget e)) (if (= \"INSERT\" (g 0 d)) (setq r (cons (long (g 2 d)) r))) (setq e (entnext e))) (reverse r))
(defun like (v l / r) (setq r (lengths v)) (if (and (= (length r) (length l)) (equal r l 0.03)) \"yes\" r))
"
  "What makes the solids of the probe, and LIKE: whether the seen and the hidden lines of S along V are as long as those of L.")

(test solprof-of-solids-between-curves
  ;; the lengths are those of AutoCAD 2022 (results/spline-profiles-autocad-2022-console.txt)
  (%profiles-give
   (loop for source in
     '("(progn (setq r (dome)) (command \"_.EXTRUDE\" \"_MO\" \"_SO\" r \"\" 4.0) (setq s (entlast))) (like '(0.3 -1.0 0.4) '(41.873 10.784))"
       "(progn (setq r (leaf 0.0 1.0)) (command \"_.EXTRUDE\" \"_MO\" \"_SO\" r \"\" \"_T\" 10.0 3.0) (setq s (entlast))) (like '(1.0 -1.0 1.0) '(37.285 10.964))"
       "(progn (setq r (leaf 0.0 1.0)) (command \"_.EXTRUDE\" \"_MO\" \"_SO\" r \"\" \"_T\" 10.0 3.0) (setq s (entlast))) (like '(1.0 0.7 -0.5) '(31.842 11.389))"
       "(progn (setq r (dome)) (command \"_.EXTRUDE\" \"_MO\" \"_SO\" r \"\" 4.0) (setq s (entlast))(command \"_.CYLINDER\" '(6.0 3.0 -2.0) 1.0 20.0) (setq c (entlast)) (command \"_.SUBTRACT\" s \"\" c \"\") (setq s (entlast))) (like '(0.3 -1.0 0.4) '(46.381 22.762))"
       "(lo (list (leaf 0.0 1.0) (leaf 6.0 0.5))) (like '(1.0 0.7 -0.5) '(32.237 10.559))"
       "(lo (list (cr 0.0 5.0) (cr 4.0 3.0) (cr 10.0 4.0))) (like '(1.0 -1.0 1.0) '(49.168 8.617))"
       "(lo (list (pz '((0.0 0.0) (10.0 0.0) (10.0 6.0) (0.0 6.0)) 0.0 1) (pz '((2.0 1.0) (7.0 1.0) (7.0 4.0) (2.0 4.0)) 4.0 1) (pz '((1.0 0.0) (9.0 0.0) (9.0 6.0) (1.0 6.0)) 10.0 1))) (like '(0.0 0.0 1.0) '(48.886 32.312))"
       "(lo (list (pz '((0.0 0.0) (6.0 0.0) (3.0 5.0)) 0.0 1) (pz '((0.0 0.0) (6.0 0.0) (6.0 4.0) (0.0 4.0)) 5.0 1))) (like '(1.0 -1.0 1.0) '(35.780 12.292))"
       "(lo (list (pz '((0.0 0.0) (10.0 0.0) (10.0 6.0) (0.0 6.0)) 0.0 1) (pz '((2.0 1.0) (7.0 1.0) (7.0 4.0) (2.0 4.0)) 4.0 1) (pz '((1.0 0.0) (9.0 0.0) (9.0 6.0) (1.0 6.0)) 10.0 1))) (like '(0.3 -1.0 0.4) '(65.248 27.287))"
       "(progn (setq r (leaf 0.0 0.5)) (command \"_.REVOLVE\" \"_MO\" \"_SO\" r \"\" '(-4.0 0.0 0.0) '(-4.0 10.0 0.0) 120.0) (setq s (entlast))) (like '(1.0 0.7 -0.5) '(32.897 19.089))"
       "(progn (setq r (leaf 0.0 0.5)) (command \"_.REVOLVE\" \"_MO\" \"_SO\" r \"\" '(-4.0 0.0 0.0) '(-4.0 10.0 0.0) 360.0) (setq s (entlast))) (like '(1.0 0.7 -0.5) '(62.366 13.327))"
       "(progn (setq r (dome)) (command \"_.REVOLVE\" \"_MO\" \"_SO\" r \"\" '(0.0 0.0 0.0) '(10.0 0.0 0.0) 360.0) (setq s (entlast))) (like '(1.0 0.7 -0.5) '(32.372 0.000))"
       "(progn (command \"_.TORUS\" '(0.0 0.0 0.0) 6.0 2.0) (setq s (entlast))) (like '(1.0 0.7 -0.5) '(53.910 5.962))"
       "(progn (lo (list (cr 0.0 5.0) (cr 4.0 3.0) (cr 10.0 4.0))) (setq s1 s) (command \"_.BOX\" '(-8.0 -1.0 4.0) '(8.0 1.0 6.0)) (setq s (ssadd s1)) (ssadd (entlast) s)) (like '(1.0 0.7 -0.5) '(72.356 42.527))")
         collect (list (concatenate 'string +curved-profiles+ source) "\"yes\""))
   '(:autocad-2022))
  ;; those of BricsCAD V25 (results/spline-profiles-bricscad-v25-fr.txt)
  (%profiles-give
   (loop for source in
     '("(progn (setq r (leaf 0.0 1.0)) (command \"_.EXTRUDE\" \"_MO\" \"_SO\" r \"\" \"_T\" 10.0 3.0) (setq s (entlast))) (like '(0.0 0.0 1.0) '(52.256))"
       "(lo (list (pz '((0.0 0.0) (10.0 0.0) (10.0 6.0) (0.0 6.0)) 0.0 1) (pz '((2.0 1.0) (7.0 1.0) (7.0 4.0) (2.0 4.0)) 4.0 1) (pz '((1.0 0.0) (9.0 0.0) (9.0 6.0) (1.0 6.0)) 10.0 1))) (like '(0.0 0.0 1.0) '(48.886 32.311))"
       "(lo (list (cr 0.0 5.0) (cr 4.0 3.0) (cr 10.0 4.0))) (like '(0.0 0.0 1.0) '(56.549 17.891))"
       "(lo (list (leaf 0.0 1.0) (leaf 6.0 0.5))) (like '(0.0 0.0 1.0) '(41.270))")
         collect (list (concatenate 'string +curved-profiles+ source) "\"yes\""))
   '(:bricscad-v25))
  ;; -FLATSHOT draws the seen and the hidden lines of SOLPROF into one block
  (%profiles-give
   (list (list (concatenate 'string +curved-profiles+
                            "(progn (setq r (dome)) (command \"_.EXTRUDE\" \"_MO\" \"_SO\" r \"\" 4.0) (setq s (entlast))) (foreach x (list r) (if (entget x) (entdel x))) (iso) (command \"_.-FLATSHOT\" \"_I\" o \"\" \"\" \"\") (equal (long (g 2 (entget (entlast)))) (+ 41.861 9.707) 0.03)")
               "T"))
   '(:bricscad-v27)))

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
