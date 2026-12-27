;;;; sheet-commands-tests.lisp -- CHSPACE, VPMAX, VPMIN and SETBYLAYER (probe-sheet-commands.lsp and -2.lsp, AutoCAD 2022,
;;;; BricsCAD V25 and V27, 2026-12-27). %DVIEW-GIVES and its functions are in dview-tests.lisp.

(in-package #:clautolisp.autolisp-builtins-core.tests)

(in-suite autolisp-builtins-core-suite)

(defun %from-model-to-sheet (view)
  "A program that moves a line, a text and a circle through a viewport 8 by 4 at 5,3 that shows a height of 10 at 10,5, turned by
the options VIEW of DVIEW; then their groups on the sheet."
  (format nil "(progn (entdel (entlast)) ~A (dv '~A) (setq all (list (entmakex '((0 . \"LINE\") (10 2.0 2.0 0.0) (11 8.0 6.0 0.0)))
 (entmakex '((0 . \"TEXT\") (10 3.0 3.0 0.0) (40 . 0.5) (1 . \"ab\") (50 . 0.2))) (entmakex '((0 . \"CIRCLE\") (10 5.0 5.0 0.0) (40 . 1.0)))) last (entlast))
 (command \"_.CHSPACE\" (car all) (cadr all) (caddr all) \"\") (if (null (entget (car all))) (setq all (list (setq e (entnext last)) (setq e (entnext e)) (entnext e))))
 (list (g (car all) 10) (g (car all) 11) (g (cadr all) 50) (g (caddr all) 10) (g (caddr all) 40) (g (caddr all) 210) (g (caddr all) 67)))"
          (string-right-trim " " (subseq +in-viewport+ (length "(progn "))) view))

(test chspace-through-a-turned-viewport
  (%dview-gives
   `((,(%from-model-to-sheet "(\"\")") "((1.8 1.8 0.0) (4.2 3.4 0.0) 0.2 (3.0 3.0 0.0) 0.4 (0.0 0.0 1.0) 1.0)")
     (,(%from-model-to-sheet "(\"_TW\" 30.0 \"\")")
       "((2.829 0.361 0.0) (4.107 2.946 0.0) 0.724 (3.268 2.0 0.0) 0.4 (0.0 0.0 1.0) 1.0)"))))

(test chspace-back-to-the-model
  (%dview-gives
   `((,(concatenate 'string +in-viewport+
                    "(dv '(\"_TW\" 30.0 \"\")) (command \"_.ERASE\" (ssget \"_X\" (list '(0 . \"VIEWPORT\") (cons 69 2))) \"\") (command \"_.PSPACE\") (setq c (entmakex '((0 . \"CIRCLE\") (10 5.0 5.0 0.0) (40 . 1.0)))) (command \"_.CHSPACE\" c \"\") (if (null (entget c)) (setq c (entlast))) (list (g c 10) (g c 40) (g c 67)))")
       "((12.5 9.33 1.5) 2.5 0.0)" "((12.5 9.33 0.0) 2.5 0.0)"))))

(test vpmax-fills-the-window
  ;; the same scale, and the same place for what is shown
  (%dview-gives
   `((,(concatenate 'string +in-viewport+
                    "(command \"_.PSPACE\") (setq old (mapcar '(lambda (c) (g v c)) '(10 40 41 12 45))) (command \"_.VPMAX\" v) (setq d (mapcar '- (g v 10) (car old)) s (/ (g v 41) (g v 45))) (list (= (getvar \"CVPORT\") (g v 69)) (> (g v 41) 4.0) (rd s) (equal (mapcar '- (g v 12) (nth 3 old)) (mapcar '(lambda (x) (/ x 0.4)) d) 0.01) (progn (command \"_.VPMIN\") (equal old (mapcar '(lambda (c) (g v c)) '(10 40 41 12 45)))) (getvar \"CVPORT\")))")
       "(T T 0.4 T T 1)")
     ;; from the model, where BricsCAD stays; and the tab of the model brings the size back
     (,(concatenate 'string +in-viewport+
                    "(command \"_.VPMAX\") (command \"_.VPMIN\") (setq r (= 1 (getvar \"CVPORT\"))) (command \"_.MSPACE\") (command \"_.VPMAX\") (setq big (g v 41)) (setvar \"TILEMODE\" 1) (list r (> big 4.0) (g v 41)))")
       "(T T 4.0)" "(NIL T 4.0)"))))

(test setbylayer-asks-and-remembers
  (flet ((colours (source)
           (concatenate 'string "(progn (command \"_.-LAYER\" \"_N\" \"LK\" \"_LO\" \"LK\" \"\") (setq a (entmakex '((0 . \"LINE\") (10 0.0 0.0 0.0) (11 1.0 0.0 0.0) (62 . 1) (370 . 30) (48 . 2.0))) b (entmakex '((0 . \"LINE\") (10 0.0 0.0 0.0) (11 1.0 0.0 0.0) (6 . \"ByBlock\") (62 . 0) (370 . -2))) c (entmakex '((0 . \"LINE\") (10 0.0 0.0 0.0) (11 1.0 0.0 0.0) (62 . 5) (420 . 1193046))) d (entmakex '((0 . \"LINE\") (8 . \"LK\") (10 0.0 0.0 0.0) (11 1.0 0.0 0.0) (62 . 5)))) (defun gs () (mapcar '(lambda (e) (mapcar '(lambda (k) (cdr (assoc k (entget e)))) '(62 6 370 420 48))) (list a b c))) " source ")")))
    (%dview-gives
     `((,(colours "(command \"_.SETBYLAYER\" a b c \"\" \"_Y\" \"_Y\") (list (gs) (getvar \"SETBYLAYERMODE\"))")
         "(((NIL NIL NIL NIL 2.0) (NIL NIL NIL NIL NIL) (NIL NIL NIL NIL NIL)) 255)")
       (,(colours "(command \"_.-SETBYLAYER\" a b c d \"\" \"_N\" \"_N\") (list (gs) (getvar \"SETBYLAYERMODE\") (g d 62))")
         "(((NIL NIL NIL NIL 2.0) (0 \"BYBLOCK\" -2 NIL NIL) (NIL NIL NIL NIL NIL)) 159 5.0)")
       ;; RETURN is the last answer
       (,(colours "(command \"_.SETBYLAYER\" c \"\" \"_N\" \"_Y\") (command \"_.SETBYLAYER\" b \"\" \"\" \"\") (list (getvar \"SETBYLAYERMODE\") (cadr (gs)))")
         "(223 (0 \"BYBLOCK\" -2 NIL NIL))")
       ;; only the colour
       (,(colours "(setvar \"SETBYLAYERMODE\" 97) (command \"_.SETBYLAYER\" a b \"\" \"\" \"\") (list (car (gs)) (cadr (gs)))")
         "((NIL NIL 30 NIL 2.0) (NIL \"BYBLOCK\" -2 NIL NIL))")))
    ;; what is in a block; BricsCAD leaves the insert too when the block is not to be changed
    (flet ((in-block (answers)
             (format nil "(progn (entmake '((0 . \"BLOCK\") (2 . \"DVB\") (70 . 0) (10 0.0 0.0 0.0))) (entmake '((0 . \"LINE\") (10 0.0 0.0 0.0) (11 1.0 0.0 0.0) (62 . 1))) (entmake '((0 . \"LINE\") (10 0.0 0.0 0.0) (11 1.0 1.0 0.0) (62 . 0))) (entmake '((0 . \"ENDBLK\"))) (setq i (entmakex '((0 . \"INSERT\") (2 . \"DVB\") (10 1.0 1.0 0.0) (62 . 3)))) (command \"_.SETBYLAYER\" i \"\" ~A) (setq e (cdr (assoc -2 (tblsearch \"BLOCK\" \"DVB\")))) (list (cdr (assoc 62 (entget i))) (cdr (assoc 62 (entget e))) (cdr (assoc 62 (entget (entnext e))))))" answers)))
      (%dview-gives
       `((,(in-block "\"_Y\" \"_N\"") "(NIL 1 0)" "(3 1 0)")
         (,(in-block "\"_N\" \"_Y\"") "(NIL NIL 0)")
         (,(in-block "\"_Y\" \"_Y\"") "(NIL NIL NIL)"))))))

(test mspace-goes-to-the-new-viewport
  (%dview-gives
   '(("(progn (setvar \"TILEMODE\" 0) (command \"_.PSPACE\") (command \"_.MVIEW\" '(1.0 1.0) '(4.0 3.0)) (command \"_.MVIEW\" '(5.0 1.0) '(9.0 3.0)) (setq n (g (entlast) 69)) (command \"_.MSPACE\") (= n (getvar \"CVPORT\")))"
      "T"))))
