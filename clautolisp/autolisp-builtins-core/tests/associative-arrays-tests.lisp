;;;; associative-arrays-tests.lisp -- ARRAYRECT, ARRAYPOLAR, ARRAYPATH, ARRAYEDIT (probe-array-commands to -7, 2026-12-27).

(in-package #:clautolisp.autolisp-builtins-core.tests)

(in-suite autolisp-builtins-core-suite)

(defparameter +arrays+
  "(setvar \"OSMODE\" 0) (setvar \"CMDECHO\" 0)
(defun rd (x) (cond ((= 'real (type x)) (/ (fix (+ (* 100.0 x) (if (< x 0) -0.5 0.5))) 100.0)) ((listp x) (mapcar 'rd x)) (T x)))
(defun g (n e) (cdr (assoc n (entget e))))
(defun circle () (setq c (entmakex '((0 . \"CIRCLE\") (8 . \"0\") (62 . 1) (10 2.0 1.0 0.0) (40 . 0.5)))))
(defun way () (setq w (entmakex '((0 . \"LWPOLYLINE\") (100 . \"AcDbEntity\") (8 . \"0\") (100 . \"AcDbPolyline\") (90 . 3) (70 . 0) (10 20.0 0.0) (10 30.0 0.0) (10 30.0 10.0))) p (list w '(20.5 0.0 0.0))))
(defun run (l) (apply 'command l) (repeat 3 (if (/= 0 (logand 3 (getvar \"CMDACTIVE\"))) (command))))
(defun run2 (l) (initcommandversion 2) (run l))
(defun in-block (n / e l) (setq e (cdr (assoc -2 (tblsearch \"BLOCK\" n)))) (while e (setq l (cons e l) e (entnext e))) (reverse l))
(defun items (/ a l) (setq a (entlast) l (in-block (g 2 a)))
  (rd (mapcar '(lambda (i) (mapcar '+ (g 10 a) (g 10 i))) l)))
(defun all (/ e l) (setq e (entnext)) (while e (setq l (cons (if (= \"INSERT\" (g 0 e)) 'array (cons (read (g 0 e)) (if (= \"CIRCLE\" (g 0 e)) (rd (g 10 e))))) l) e (entnext e))) (reverse l))
(defun rect () (circle) (run2 (list \"_.ARRAYRECT\" c \"\" \"_COU\" \"2\" \"2\" \"_S\" \"6.0\" \"7.0\" \"_X\")) (entlast))
(defun on-way () (circle) (way) (run2 (list \"_.ARRAYPATH\" c \"\" p \"_M\" \"_D\" \"_I\" \"3\" \"_X\")) (entlast))
"
  "RECT and ON-WAY make an array of a circle, ITEMS tells where the items of the last one are, ALL what there is in the drawing.")

(defun %arrays-give (cases)
  "Each case: a source, the value on AutoCAD, and that on BricsCAD where it is another one; :OTHER: BricsCAD does what is not followed."
  (loop for (source autocad bricscad) in cases
        do (loop for (dialect value) in `((:autocad-2022 ,autocad) (:bricscad-v27 ,(or bricscad autocad)))
                 for result = (%dialect-print dialect (concatenate 'string +arrays+ source))
                 unless (eq :other value) do (is (equal value result) "~A under ~A: ~A, not ~A" source dialect result value))))

(test rectangular-arrays
  ;; AutoCAD asks for the rows first in its first version, and takes numbers at the corner
  (%arrays-give
   '(("(progn (circle) (run (list \"_.ARRAYRECT\" c \"\" \"_C\" \"2\" \"3\" \"_S\" \"6.0\" \"7.0\" \"\")) (items))"
      "((2.0 1.0 0.0) (2.0 7.0 0.0) (9.0 1.0 0.0) (9.0 7.0 0.0) (16.0 1.0 0.0) (16.0 7.0 0.0))"
      "((2.0 1.0 0.0) (2.0 8.0 0.0) (2.0 15.0 0.0) (8.0 1.0 0.0) (8.0 8.0 0.0) (8.0 15.0 0.0) (14.0 1.0 0.0) (14.0 8.0 0.0) (14.0 15.0 0.0) (20.0 1.0 0.0) (20.0 8.0 0.0) (20.0 15.0 0.0))")
     ("(progn (circle) (run (list \"_.ARRAYRECT\" c \"\" \"_COU\" \"2\" \"3\" \"_S\" \"6.0\" \"7.0\" \"_X\")) (items))"
      "((2.0 1.0 0.0) (2.0 7.0 0.0) (9.0 1.0 0.0) (9.0 7.0 0.0) (16.0 1.0 0.0) (16.0 7.0 0.0))"
      "((2.0 1.0 0.0) (2.0 8.0 0.0) (2.0 15.0 0.0) (8.0 1.0 0.0) (8.0 8.0 0.0) (8.0 15.0 0.0))")
     ("(progn (circle) (run2 (list \"_.ARRAYRECT\" c \"\" \"_X\")) (items))"
      "((2.0 1.0 0.0) (2.0 2.5 0.0) (2.0 4.0 0.0) (3.5 1.0 0.0) (3.5 2.5 0.0) (3.5 4.0 0.0) (5.0 1.0 0.0) (5.0 2.5 0.0) (5.0 4.0 0.0) (6.5 1.0 0.0) (6.5 2.5 0.0) (6.5 4.0 0.0))")
     ("(progn (circle) (run2 (list \"_.ARRAYRECT\" c \"\" \"_COU\" \"2\" \"1\" \"_L\" \"3\" \"8.0\" \"_X\")) (items))"
      "((2.0 1.0 0.0) (2.0 1.0 8.0) (2.0 1.0 16.0) (3.5 1.0 0.0) (3.5 1.0 8.0) (3.5 1.0 16.0))"
      "((2.0 1.0 0.0) (3.5 1.0 0.0) (2.0 1.0 8.0) (2.0 1.0 16.0) (3.5 1.0 8.0) (3.5 1.0 16.0))")
     ("(progn (circle) (run2 (list \"_.ARRAYRECT\" c \"\" \"_AS\" \"_N\" \"_COU\" \"2\" \"2\" \"_S\" \"6.0\" \"7.0\" \"_X\")) (list (all) (getvar \"ARRAYASSOCIATIVITY\") (null (entget c))))"
      "(((CIRCLE 2.0 1.0 0.0) (CIRCLE 2.0 8.0 0.0) (CIRCLE 8.0 1.0 0.0) (CIRCLE 8.0 8.0 0.0)) 0 nil)"
      "(((CIRCLE 2.0 1.0 0.0) (CIRCLE 2.0 8.0 0.0) (CIRCLE 8.0 1.0 0.0) (CIRCLE 8.0 8.0 0.0)) 0 T)"))))

(test polar-arrays
  (%arrays-give
   '(("(progn (circle) (run (list \"_.ARRAYPOLAR\" c \"\" '(0.0 0.0 0.0) \"4\" \"180\" \"_X\")) (items))"
      "((2.0 1.0 0.0) (0.13 2.23 0.0) (-1.87 1.23 0.0) (-2.0 -1.0 0.0))"
      "((2.0 1.0 0.0) (0.13 2.23 0.0) (-1.87 1.23 0.0) (-2.0 -1.0 0.0) (-0.13 -2.23 0.0) (1.87 -1.23 0.0))")
     ("(progn (circle) (run2 (list \"_.ARRAYPOLAR\" c \"\" '(0.0 0.0 0.0) \"_I\" \"4\" \"_F\" \"180\" \"_X\")) (items))"
      "((2.0 1.0 0.0) (0.13 2.23 0.0) (-1.87 1.23 0.0) (-2.0 -1.0 0.0))")
     ("(progn (circle) (run2 (list \"_.ARRAYPOLAR\" c \"\" '(0.0 0.0 0.0) \"_X\")) (items))"
      "((2.0 1.0 0.0) (0.13 2.23 0.0) (-1.87 1.23 0.0) (-2.0 -1.0 0.0) (-0.13 -2.23 0.0) (1.87 -1.23 0.0))")
     ("(progn (circle) (run2 (list \"_.ARRAYPOLAR\" c \"\" '(0.0 0.0 0.0) \"_I\" \"3\" \"_A\" \"30\" \"_X\")) (items))"
      "((2.0 1.0 0.0) (1.23 1.87 0.0) (0.13 2.23 0.0))"))))

(test arrays-on-a-path
  (%arrays-give
   '(("(progn (circle) (way) (run (list \"_.ARRAYPATH\" c \"\" p \"5\" \"_D\" \"_X\")) (items))"
      "((20.0 0.0 0.0) (25.0 0.0 0.0) (30.0 0.0 0.0) (30.0 5.0 0.0) (30.0 10.0 0.0))"
      :other)
     ("(progn (circle) (way) (run2 (list \"_.ARRAYPATH\" c \"\" p \"_M\" \"_D\" \"_I\" \"5\" \"_X\")) (items))"
      "((20.0 0.0 0.0) (25.0 0.0 0.0) (30.0 0.0 0.0) (30.0 5.0 0.0) (30.0 10.0 0.0))")
     ("(progn (setq a (on-way)) (run (list \"_.MOVE\" w \"\" '(0.0 0.0 0.0) '(0.0 5.0 0.0))) (items))"
      "((20.0 5.0 0.0) (30.0 5.0 0.0) (30.0 15.0 0.0))"))))

(test arrayedit-changes-the-numbers
  (%arrays-give
   '(("(progn (rect) (run (list \"_.ARRAYEDIT\" (entlast) \"_COL\" \"3\" \"5.0\" \"_X\")) (items))"
      "((2.0 1.0 0.0) (2.0 8.0 0.0) (7.0 1.0 0.0) (7.0 8.0 0.0) (12.0 1.0 0.0) (12.0 8.0 0.0))")
     ("(progn (rect) (run (list \"_.ARRAYEDIT\" (entlast) \"_R\" \"3\" \"5.0\" \"0.0\" \"_X\")) (items))"
      "((2.0 1.0 0.0) (2.0 6.0 0.0) (8.0 1.0 0.0) (8.0 6.0 0.0) (2.0 11.0 0.0) (8.0 11.0 0.0))")
     ("(progn (rect) (run (list \"_.ARRAYEDIT\" (entlast) \"_L\" \"2\" \"5.0\" \"_X\")) (items))"
      "((2.0 1.0 0.0) (2.0 8.0 0.0) (8.0 1.0 0.0) (8.0 8.0 0.0) (2.0 1.0 5.0) (2.0 8.0 5.0) (8.0 1.0 5.0) (8.0 8.0 5.0))"))))

(test arrays-move-copy-explode-and-scale
  ;; a copy is an array of its own; a scaled array gets other distances on AutoCAD
  (%arrays-give
   '(("(progn (rect) (run (list \"_.MOVE\" (entlast) \"\" '(0.0 0.0 0.0) '(1.0 1.0 0.0))) (items))"
      "((3.0 2.0 0.0) (3.0 9.0 0.0) (9.0 2.0 0.0) (9.0 9.0 0.0))")
     ("(progn (rect) (run (list \"_.COPY\" (entlast) \"\" '(0.0 0.0 0.0) '(100.0 0.0 0.0) \"\")) (setq a (all)) (run (list \"_.ARRAYEDIT\" (entlast) \"_COL\" \"1\" \"5.0\" \"_X\")) (list a (items) (length (in-block (g 2 (entnext))))))"
      "((ARRAY ARRAY) ((102.0 1.0 0.0) (102.0 8.0 0.0)) 4)")
     ("(progn (setq a (rect)) (if (getvar \"VENDORNAME\") (run (list \"_.EXPLODE\" a \"\")) (run (list \"_.EXPLODE\" a))) (all))"
      "((CIRCLE 2.0 1.0 0.0) (CIRCLE 2.0 8.0 0.0) (CIRCLE 8.0 1.0 0.0) (CIRCLE 8.0 8.0 0.0))")
     ("(progn (circle) (run '(\"_.UNDO\" \"_M\")) (run2 (list \"_.ARRAYRECT\" c \"\" \"_COU\" \"2\" \"2\" \"_X\")) (run '(\"_.UNDO\" \"_B\")) (all))"
      "((CIRCLE 2.0 1.0 0.0))")
     ("(progn (rect) (run (list \"_.SCALE\" (entlast) \"\" '(0.0 0.0 0.0) \"2\")) (list (rd (g 41 (entlast))) (items)))"
      "(1.0 ((4.0 2.0 0.0) (4.0 16.0 0.0) (16.0 2.0 0.0) (16.0 16.0 0.0)))"
      "(2.0 ((4.0 2.0 0.0) (4.0 9.0 0.0) (10.0 2.0 0.0) (10.0 9.0 0.0)))"))))

(test initcommandversion-takes-an-integer
  (%arrays-give
   '(("(mapcar 'initcommandversion '(1 2))"
      "(T T)")
     ("(vl-catch-all-error-p (vl-catch-all-apply 'initcommandversion '(\"x\")))"
      "nil"
      "T"))))

(test a-replaced-item-comes-back
  (let ((source "(progn (rect) (setq a (entlast)) (circle) (entmod (subst '(40 . 0.25) (assoc 40 (entget c)) (entget c)))
(defun radii () (mapcar '(lambda (i) (g 40 (car (in-block (g 2 i))))) (in-block (g 2 a))))
(run (list \"_.ARRAYEDIT\" a \"_REP\" c \"\" '(2.0 1.0 0.0) '(8.5 8.0 0.0) \"\" \"_X\")) (setq r (rd (radii))) (run (list \"_.ARRAYEDIT\" a \"_RES\" \"_X\")) (list r (rd (radii))))"))
    (%arrays-give `((,source "((0.5 0.5 0.5 0.25) (0.5 0.5 0.5 0.5))")))))

(test arrays-in-a-dxf-file
  ;; the array is one again when the file is read; its blocks know the objects that made them, without which AutoCAD drops it
  (dolist (dialect '(:bricscad-v25 :bricscad-v27))
    (uiop:with-temporary-file (:pathname file :type "dxf")
      (is (equal "(T ((2.0 1.0 0.0) (2.0 8.0 0.0) (8.0 1.0 0.0) (8.0 8.0 0.0) (14.0 1.0 0.0) (14.0 8.0 0.0)))"
                 (%dialect-print dialect (format nil "~A (progn (rect) (command \"_.DXFOUT\" ~S \"_V\" \"2018\" \"16\") (entdel (entlast))
(command \"_.OPEN\" ~S) (setq a (entlast)) (run (list \"_.ARRAYEDIT\" a \"_COL\" \"3\" \"6.0\" \"_X\"))
(list (= \"ACDBASSOCDEPENDENCY\" (g 0 (g 330 (g 330 (tblobjname \"BLOCK\" (g 2 (entlast))))))) (items)))"
                                                 +arrays+ (%lisp-path file) (%lisp-path file))))
          "~A" dialect))))
