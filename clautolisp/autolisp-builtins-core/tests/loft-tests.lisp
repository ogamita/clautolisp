;;;; loft-tests.lisp -- LOFT (probe-loft.lsp, 2026-12-27), and entities whose handle is the name of a command.

(in-package #:clautolisp.autolisp-builtins-core.tests)

(in-suite autolisp-builtins-core-suite)

(defparameter +loft+
  "(vl-load-com) (setvar \"CMDECHO\" 0) (setvar \"LOFTNORMALS\" 1)
(defun pl (z pts) (entmakex (append (list '(0 . \"LWPOLYLINE\") '(100 . \"AcDbEntity\") '(100 . \"AcDbPolyline\") (cons 90 (length pts)) '(70 . 1) (cons 38 z)) (mapcar '(lambda (p) (cons 10 p)) pts))))
(defun re (z a b w h) (pl z (list (list a b) (list (+ a w) b) (list (+ a w) (+ b h)) (list a (+ b h)))))
(defun ci (z a b r) (entmakex (list '(0 . \"CIRCLE\") (list 10 a b z) (cons 40 r))))
(defun li (z a b c d) (entmakex (list '(0 . \"LINE\") (list 10 a b z) (list 11 c d z))))
(defun all (/ e l) (setq e (entnext)) (while e (setq l (cons e l) e (entnext e))) (reverse l))
(defun lo (l) (apply 'command (cons \"_.LOFT\" l)) (while (/= 0 (logand 3 (getvar \"CMDACTIVE\"))) (command))
  (mapcar '(lambda (e / o) (setq o (vlax-ename->vla-object e)) (if (= \"3DSOLID\" (cdr (assoc 0 (entget e)))) (mapcar '(lambda (x) (fix (+ 0.5 (* 10 x)))) (cons (vla-get-volume o) (vlax-safearray->list (vlax-variant-value (vla-get-centroid o))))) (cdr (assoc 0 (entget e))))) (all)))"
  "LO runs LOFT and gives ten times the volume and the centroid of each solid, and the type of what else there is.")

(defun %loft-gives (cases)
  (loop for (source value) in cases
        do (loop for dialect in '(:autocad-2022 :bricscad-v25 :bricscad-v27)
                 for result = (%dialect-print dialect (format nil "~A (lo (list ~A))" +loft+ source))
                 do (is (equal value result) "~A under ~A: ~A, not ~A" source dialect result value))))

(test loft-through-outlines-with-flat-sides
  (%loft-gives
   '(("(re 0.0 0.0 0.0 10.0 6.0) (re 8.0 0.0 0.0 10.0 6.0) \"\" \"\"" "((4800 50 30 40))")
     ("(re 0.0 0.0 0.0 10.0 6.0) (re 8.0 2.0 1.0 5.0 3.0) \"\" \"_C\"" "((2800 48 28 31))")
     ("(re 8.0 2.0 1.0 5.0 3.0) (re 0.0 0.0 0.0 10.0 6.0) \"\" \"\"" "((2800 48 28 31))")
     ("(re 0.0 0.0 0.0 10.0 6.0) (re 8.0 2.0 1.0 4.0 5.0) \"\" \"\"" "((3120 46 32 33))")
     ;; wherever the outline begins, and whichever way it goes
     ("(re 0.0 0.0 0.0 10.0 6.0) (pl 8.0 '((10.0 0.0) (10.0 6.0) (0.0 6.0) (0.0 0.0))) \"\" \"\"" "((4800 50 30 40))")
     ("(re 0.0 0.0 0.0 10.0 6.0) (pl 8.0 '((0.0 0.0) (0.0 6.0) (10.0 6.0) (10.0 0.0))) \"\" \"\"" "((4800 50 30 40))")
     ("\"_MO\" \"_SO\" (pl 0.0 '((0.0 0.0) (10.0 0.0) (0.0 8.0))) (pl 5.0 '((1.0 1.0) (6.0 1.0) (1.0 5.0))) \"\" \"\"" "((1167 31 25 20))"))))

(test loft-through-circles
  (%loft-gives
   '(("(ci 0.0 0.0 0.0 5.0) (ci 8.0 0.0 0.0 5.0) \"\" \"\"" "((6283 0 0 40))")
     ("(ci 0.0 0.0 0.0 5.0) (ci 8.0 0.0 0.0 2.0) \"\" \"\"" "((3267 0 0 29))")
     ;; one beside the other
     ("(ci 0.0 0.0 0.0 5.0) (ci 8.0 3.0 0.0 5.0) \"\" \"\"" "((6283 15 0 40))")
     ("(ci 0.0 0.0 0.0 5.0) (ci 8.0 3.0 0.0 2.0) \"\" \"\"" "((3267 11 0 29))")
     ("(ci 0.0 0.0 0.0 5.0) (ci 5.0 0.0 0.0 5.0) (ci 10.0 0.0 0.0 5.0) \"\" \"\"" "((7854 0 0 50))"))))

(test loft-from-section-to-section
  (%loft-gives
   '(("(progn (setvar \"LOFTNORMALS\" 0) (re 0.0 0.0 0.0 10.0 6.0)) (re 5.0 2.0 1.0 5.0 3.0) (re 10.0 0.0 0.0 10.0 6.0) \"\" \"\"" "((3500 48 28 50))")
     ("(progn (setvar \"LOFTNORMALS\" 0) (ci 0.0 0.0 0.0 5.0)) (ci 5.0 0.0 0.0 3.0) (ci 10.0 0.0 0.0 5.0) \"\" \"\"" "((5131 0 0 50))")
     ;; one outline, or an open one with a closed one
     ("(re 0.0 0.0 0.0 10.0 6.0) \"\" \"\"" "(\"LWPOLYLINE\")")
     ("(re 0.0 0.0 0.0 10.0 6.0) (li 5.0 0.0 2.0 10.0 2.0) \"\" \"\"" "(\"LWPOLYLINE\" \"LINE\")"))))

(test loft-along-a-line
  (loop for dialect in '(:autocad-2022 :bricscad-v27)
        do (is (equal "(\"LINE\" (6283 0 0 40))"
                      (%dialect-print dialect (format nil "~A (setvar \"DELOBJ\" 1) (setq p (entmakex '((0 . \"LINE\") (10 0.0 0.0 0.0) (11 0.0 0.0 8.0)))) (lo (list (ci 0.0 0.0 0.0 5.0) (ci 8.0 0.0 0.0 5.0) \"\" \"_P\" p))" +loft+))))))

(test what-loft-does-not-make-stays-as-it-is
  (%loft-gives
   '(("(re 0.0 -5.0 -5.0 10.0 10.0) (ci 8.0 0.0 0.0 3.0) \"\" \"\"" "(\"LWPOLYLINE\" \"CIRCLE\")")
     ("(ci 0.0 0.0 0.0 5.0) (ci 5.0 0.0 0.0 3.0) (ci 10.0 0.0 0.0 5.0) \"\" \"\"" "(\"CIRCLE\" \"CIRCLE\" \"CIRCLE\")")
     ("(li 0.0 0.0 0.0 10.0 0.0) (li 5.0 0.0 2.0 10.0 2.0) \"\" \"\"" "(\"LINE\" \"LINE\")"))))

(test an-entity-whose-handle-is-the-name-of-a-command
  "The handle 3D was taken for the command 3D when the entity came in a COMMAND of its own."
  (loop for dialect in '(:autocad-2022 :bricscad-v27)
        do (is (equal "(\"3D\" 1.0)"
                      (%dialect-print dialect "(setvar \"CMDECHO\" 0) (setq h \"\") (while (/= h \"3D\") (setq e (entmakex '((0 . \"POINT\") (10 0.0 0.0 0.0))) h (cdr (assoc 5 (entget e)))))
(command \"_.MOVE\") (command e) (command \"\") (command '(0.0 0.0 0.0)) (command '(1.0 0.0 0.0)) (list h (cadr (assoc 10 (entget e))))"))
               "~A" dialect)))
