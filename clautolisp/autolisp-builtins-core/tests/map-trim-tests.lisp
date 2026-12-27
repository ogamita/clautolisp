;;;; map-trim-tests.lisp -- MAPTRIM, DIMLEADER, NCOPY and VIEWGO (probe-trim-commands.lsp and -2.lsp, 2026-12-27).

(in-package #:clautolisp.autolisp-builtins-core.tests)

(in-suite autolisp-builtins-core-suite)

(defparameter +map-trim+
  "(vl-load-com) (setvar \"CMDECHO\" 0) (setvar \"OSMODE\" 0)
(defun ro (x) (cond ((= 'real (type x)) (/ (fix (+ (* 1000.0 x) (if (< x 0) -0.5 0.5))) 1000.0)) ((and (listp x) (vl-list-length x)) (mapcar 'ro x)) ((listp x) (cons (ro (car x)) (ro (cdr x)))) (T x)))
(defun li (a b c d) (entmakex (list '(0 . \"LINE\") (list 10 a b 0.0) (list 11 c d 0.0))))
(defun ci (x y r) (entmakex (list '(0 . \"CIRCLE\") (list 10 x y 0.0) (cons 40 r))))
(defun pl (pts f) (entmakex (append (list '(0 . \"LWPOLYLINE\") '(100 . \"AcDbEntity\") '(100 . \"AcDbPolyline\") (cons 90 (length pts)) (cons 70 f)) (mapcar '(lambda (p) (cons 10 p)) pts))))
(defun sq (x y w) (pl (list (list x y) (list (+ x w) y) (list (+ x w) (+ y w)) (list x (+ y w))) 1))
(defun tx (x y) (entmakex (list '(0 . \"TEXT\") (list 10 x y 0.0) '(40 . 1.0) '(1 . \"cross\"))))
(defun all (from / e l) (setq e (entnext from)) (while e (setq l (cons (mapcar 'ro (vl-remove-if-not '(lambda (p) (member (car p) (if (assoc 90 (entget e)) '(0 10) '(0 10 11 40 50 51)))) (entget e))) l) e (entnext e))) (reverse l))
(defun ln (from) (mapcar '(lambda (d) (if (= \"LINE\" (cdar d)) (mapcar 'cadr (cdr d)) (append (list (cdar d)) (mapcar 'cdr (cdr d))))) (all from)))
(defun tr (b side rest) (command \"_.MAPTRIM\" b \"_A\" side rest) (ln b))
(entmake '((0 . \"BLOCK\") (2 . \"NCB\") (70 . 0) (10 0.0 0.0 0.0))) (entmake '((0 . \"LINE\") (8 . \"0\") (62 . 0) (10 0.0 0.0 0.0) (11 4.0 0.0 0.0))) (entmake '((0 . \"CIRCLE\") (8 . \"NCL\") (10 2.0 2.0 0.0) (40 . 1.0))) (entmake '((0 . \"ENDBLK\")))
(entmake '((0 . \"BLOCK\") (2 . \"NCO\") (70 . 0) (10 0.0 0.0 0.0))) (entmake '((0 . \"INSERT\") (8 . \"NCL\") (2 . \"NCB\") (10 1.0 1.0 0.0) (50 . 1.5707963267949))) (entmake '((0 . \"LINE\") (8 . \"0\") (10 5.0 0.0 0.0) (11 5.0 4.0 0.0))) (entmake '((0 . \"ENDBLK\")))
(defun ins (n s u) (entmakex (list '(0 . \"INSERT\") (cons 2 n) '(10 0.0 0.0 0.0) (cons 41 s) (cons 42 u) (cons 43 s) '(50 . 0.0))))
(setq o '(0.0 0.0 0.0) up '(0.0 10.0 0.0))
"
  "TR trims all at a boundary and gives what is newer than it: the x of the ends of lines, the numbers of the others.")

(defun %map-trim-gives (cases dialects)
  (loop for (source value) in cases
        do (loop for dialect in dialects
                 for result = (%dialect-print dialect (concatenate 'string +map-trim+ source))
                 do (is (equal value result) "~A under ~A: ~A, not ~A" source dialect result value))))

(test maptrim-cuts-at-a-boundary
  (%map-trim-gives
   '(("(setq b (sq 0.0 0.0 10.0)) (li -5.0 5.0 15.0 5.0) (li 20.0 0.0 21.0 5.0) (li 2.0 2.0 4.0 4.0) (tr b \"_O\" \"_I\")" "((0.0 10.0) (2.0 4.0))")
     ("(setq b (sq 0.0 0.0 10.0)) (li -5.0 5.0 15.0 5.0) (li 20.0 0.0 21.0 5.0) (li 2.0 2.0 4.0 4.0) (tr b \"_I\" \"_I\")" "((-5.0 0.0) (20.0 21.0) (10.0 15.0))")
     ;; RETURN: all, and what is outside goes
     ("(setq b (sq 0.0 0.0 10.0)) (li -5.0 5.0 15.0 5.0) (command \"_.MAPTRIM\" b \"\" \"\" \"\") (ln b)" "((0.0 10.0))")
     ;; Define leaves no boundary
     ("(setq e (li -5.0 5.0 15.0 5.0)) (command \"_.MAPTRIM\" \"_D\" '(0.0 0.0 0.0) '(10.0 0.0 0.0) '(10.0 10.0 0.0) '(0.0 10.0 0.0) \"\" \"_A\" \"_O\" \"_D\") (list (ro (cdr (assoc 11 (entget e)))) (entnext e))"
      "((10.0 5.0 0.0) NIL)")
     ("(setq b (sq 0.0 0.0 10.0)) (ci 10.0 5.0 2.0) (tr b \"_O\" \"_I\")" "((\"ARC\" (10.0 5.0 0.0) 2.0 1.571 4.712))")
     ("(setq b (sq 0.0 0.0 10.0)) (ci 10.0 5.0 2.0) (tr b \"_I\" \"_I\")" "((\"ARC\" (10.0 5.0 0.0) 2.0 4.712 1.571))")
     ("(setq b (ci 5.0 5.0 4.0)) (li -5.0 5.0 15.0 5.0) (ci 9.0 5.0 2.0) (tr b \"_O\" \"_I\")" "((1.0 9.0) (\"ARC\" (9.0 5.0 0.0) 2.0 1.823 4.46))")
     ;; closed polylines, also over their start
     ("(setq b (sq 0.0 0.0 10.0)) (sq 8.0 8.0 4.0) (tr b \"_O\" \"_I\")" "((\"LWPOLYLINE\" (8.0 10.0) (8.0 8.0) (10.0 8.0)))")
     ("(setq b (sq 0.0 0.0 10.0)) (sq 8.0 8.0 4.0) (tr b \"_I\" \"_I\")" "((\"LWPOLYLINE\" (10.0 8.0) (12.0 8.0) (12.0 12.0) (8.0 12.0) (8.0 10.0)))")
     ("(setq b (sq 0.0 0.0 10.0)) (sq 2.0 -2.0 4.0) (tr b \"_O\" \"_I\")" "((\"LWPOLYLINE\" (6.0 0.0) (6.0 2.0) (2.0 2.0) (2.0 0.0)))")
     ;; a ray and an xline
     ("(setq b (sq 0.0 0.0 10.0)) (entmakex '((0 . \"XLINE\") (100 . \"AcDbEntity\") (100 . \"AcDbXline\") (10 5.0 5.0 0.0) (11 1.0 0.0 0.0))) (entmakex '((0 . \"RAY\") (100 . \"AcDbEntity\") (100 . \"AcDbRay\") (10 5.0 6.0 0.0) (11 1.0 0.0 0.0))) (tr b \"_O\" \"_I\")"
      "((0.0 10.0) (5.0 10.0))")
     ;; what touches the boundary, or lies on it
     ("(setq b (ci 5.0 5.0 4.0)) (li 1.0 0.0 1.0 10.0) (tr b \"_O\" \"_I\")" "((1.0 1.0))")
     ("(setq b (ci 5.0 5.0 4.0)) (li 1.0 0.0 1.0 10.0) (tr b \"_I\" \"_I\")" "((1.0 1.0) (1.0 1.0))")
     ("(setq b (sq 0.0 0.0 10.0)) (li 0.0 10.0 15.0 10.0) (li 5.0 5.0 10.0 5.0) (li 10.0 7.0 12.0 7.0) (tr b \"_O\" \"_I\")" "((0.0 15.0) (5.0 10.0))")
     ("(setq b (sq 0.0 0.0 10.0)) (li 0.0 10.0 15.0 10.0) (li 5.0 5.0 10.0 5.0) (li 10.0 7.0 12.0 7.0) (tr b \"_I\" \"_I\")" "((10.0 15.0) (10.0 12.0))")
     ("(setq b (sq 0.0 0.0 10.0)) (sq 0.0 0.0 4.0) (tr b \"_O\" \"_I\")" "((\"LWPOLYLINE\" (4.0 0.0) (4.0 4.0) (0.0 4.0)))")
     ;; what cannot be cut
     ("(setq b (sq 0.0 0.0 10.0)) (tx 2.0 2.0) (tx 20.0 2.0) (tx 9.5 5.0) (mapcar 'cadr (tr b \"_O\" \"_I\"))" "((2.0 2.0 0.0) (9.5 5.0 0.0))")
     ("(setq b (sq 0.0 0.0 10.0)) (tx 2.0 2.0) (tx 20.0 2.0) (tx 9.5 5.0) (mapcar 'cadr (tr b \"_I\" \"_D\"))" "((20.0 2.0 0.0))")
     ("(setq b (sq 0.0 0.0 10.0)) (foreach p '((3.0 3.0 0.0) (10.0 3.0 0.0) (13.0 3.0 0.0)) (entmakex (list '(0 . \"POINT\") (cons 10 p)))) (mapcar 'cadr (tr b \"_O\" \"_I\"))" "((3.0 3.0 0.0) (10.0 3.0 0.0))")
     ;; a line that ends the command at once; a locked layer
     ("(setq b (li 0.0 0.0 0.0 10.0)) (li -5.0 5.0 15.0 5.0) (command \"_.MAPTRIM\" b) (list (logand 3 (getvar \"CMDACTIVE\")) (ln b))" "(0 ((-5.0 15.0)))")
     ("(setq b (sq 0.0 0.0 10.0)) (command \"_.-LAYER\" \"_N\" \"LK\" \"_LO\" \"LK\" \"\") (entmakex '((0 . \"LINE\") (8 . \"LK\") (10 -5.0 7.0 0.0) (11 15.0 7.0 0.0))) (tr b \"_O\" \"_I\")" "((-5.0 15.0))"))
   '(:bricscad-v25 :bricscad-v27)))

(test dimleader-is-leader
  (%map-trim-gives
   '(("(command \"_.DIMLEADER\" o '(3.0 4.0 0.0) '(8.0 4.0 0.0) \"_A\" \"\" \"_N\") (cdr (assoc 0 (entget (entlast))))" "\"LEADER\"")
     ;; Entire drawing is without what is in blocks
     ("(li 0.0 0.0 4.0 0.0) (command \"_.FITLINE\" \"\") (mapcar '(lambda (k) (ro (cdr (assoc k (entget (entlast)))))) '(10 11))" "((0.0 0.0 0.0) (4.0 0.0 0.0))")
     ("(command \"_.DIMSTYLESET\") (logand 3 (getvar \"CMDACTIVE\"))" "0"))
   '(:bricscad-v25 :bricscad-v27)))

(test ncopy-copies-parts-of-blocks
  (%map-trim-gives
   '(("(setq b (ins \"NCB\" 1.0 1.0)) (command \"_.NCOPY\" '(3.5 0.0 0.0) \"\" o up) (setq d (entget (entlast))) (mapcar '(lambda (k) (ro (cdr (assoc k d)))) '(0 8 62 10 11))" "(\"LINE\" \"0\" 0 (0.0 10.0 0.0) (4.0 10.0 0.0))")
     ;; twice the same part, and another
     ("(setq b (ins \"NCB\" 1.0 1.0)) (command \"_.NCOPY\" '(3.5 0.0 0.0) '(3.0 2.0 0.0) '(3.5 0.0 0.0) \"\" o up) (ln b)" "((0.0 4.0) (\"CIRCLE\" (2.0 12.0 0.0) 1.0))")
     ("(setq b (ins \"NCB\" 2.0 1.0)) (command \"_.NCOPY\" '(6.0 2.0 0.0) \"\" o up) (ln b)" "((\"ELLIPSE\" (4.0 12.0 0.0) (2.0 0.0 0.0) 0.5))")
     ;; in a block of the block
     ("(setq b (ins \"NCO\" 1.0 1.0)) (command \"_.NCOPY\" '(1.0 3.0 0.0) '(5.0 3.0 0.0) \"\" o up) (ln b)" "((1.0 1.0) (5.0 5.0))")
     ("(setq b (ins \"NCB\" 1.0 1.0)) (command \"_.NCOPY\" b) (list (logand 3 (getvar \"CMDACTIVE\")) (ln b))" "(0 nil)")
     ;; Multiple, Undo, Array, eXit
     ("(setq b (ins \"NCB\" 1.0 1.0)) (command \"_.NCOPY\" '(3.5 0.0 0.0) \"\" \"_M\" o up \"_U\" '(0.0 30.0 0.0) \"_A\" 3 '(5.0 0.0 0.0) \"_E\") (ln b)" "((0.0 4.0) (5.0 9.0) (10.0 14.0))")
     ("(setq b (ins \"NCB\" 1.0 1.0)) (command \"_.NCOPY\" '(3.5 0.0 0.0) \"\" o \"_A\" 3 \"_F\" '(8.0 0.0 0.0)) (ln b)" "((4.0 8.0) (8.0 12.0))")
     ;; a displacement, which RETURN gives again
     ("(setq b (ins \"NCB\" 1.0 1.0)) (command \"_.NCOPY\" '(3.5 0.0 0.0) \"\" '(7.0 0.0 0.0) \"\") (command \"_.NCOPY\" \"_S\" \"_I\" '(3.0 2.0 0.0) \"\" \"\" \"\") (ln b)" "((7.0 11.0) (\"CIRCLE\" (9.0 2.0 0.0) 1.0))")
     ("(setq b (li 0.0 0.0 4.0 0.0)) (command \"_.NCOPY\" '(3.5 0.0 0.0) \"\" \"_D\" '(1.0 0.0 0.0)) (ln b)" "((1.0 5.0))"))
   '(:autocad-2022)))

(test viewgo-shows-a-view
  (%map-trim-gives
   '(("(command \"_.-VIEW\" \"_W\" \"VG1\" o '(4.0 2.0 0.0)) (command \"_.ZOOM\" \"_W\" '(-40.0 -40.0 0.0) '(40.0 40.0 0.0)) (command \"_.VIEWGO\" \"nosuch\") (setq a (car (getvar \"VIEWCTR\"))) (command \"_.VIEWGO\" \"VG1\") (list (ro a) (ro (car (getvar \"VIEWCTR\"))))"
      "(0.0 2.0)"))
   '(:autocad-2022)))
