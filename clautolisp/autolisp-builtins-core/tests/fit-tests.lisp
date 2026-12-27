;;;; fit-tests.lisp -- FITLINE, FITARC, XFACES and MODEL (probe-fit-commands.lsp, -2.lsp and -3.lsp, 2026-12-27).

(in-package #:clautolisp.autolisp-builtins-core.tests)

(in-suite autolisp-builtins-core-suite)

(defparameter +fit+
  "(vl-load-com) (setvar \"CMDECHO\" 0) (setvar \"OSMODE\" 0)
(defun ro (x) (cond ((= 'real (type x)) (/ (fix (+ (* 1000.0 x) (if (< x 0) -0.5 0.5))) 1000.0)) ((listp x) (mapcar 'ro x)) (T x)))
(defun pt (x y z) (entmakex (list '(0 . \"POINT\") (list 10 x y z))))
(defun li (a b c d) (entmakex (list '(0 . \"LINE\") (list 10 a b 0.0) (list 11 c d 0.0))))
(defun pl (pts f) (entmakex (append (list '(0 . \"LWPOLYLINE\") '(100 . \"AcDbEntity\") '(100 . \"AcDbPolyline\") (cons 90 (length pts)) (cons 70 f)) (mapcar '(lambda (p) (cons 10 p)) pts))))
(defun p3 (l) (entmake '((0 . \"POLYLINE\") (100 . \"AcDbEntity\") (100 . \"AcDb3dPolyline\") (66 . 1) (10 0.0 0.0 0.0) (70 . 8))) (foreach p l (entmake (list '(0 . \"VERTEX\") '(100 . \"AcDbEntity\") '(100 . \"AcDbVertex\") '(100 . \"AcDb3dPolylineVertex\") (cons 10 p) '(70 . 32)))) (entmake '((0 . \"SEQEND\"))) (entlast))
(defun wave () (pl '((0.0 0.0) (1.0 0.2) (2.0 -0.1) (3.0 0.1) (4.0 0.0) (6.0 0.3)) 0))
(defun bow () (pl '((5.0 0.0) (4.0 3.0) (3.0 4.0) (0.0 5.1) (-3.0 4.0) (-4.0 3.0)) 0))
(defun ar () (entmakex '((0 . \"ARC\") (10 1.0 2.0 0.0) (40 . 5.0) (50 . 0.5) (51 . 2.5))))
(defun new (/ d) (setq d (entget (entlast))) (cons (cdr (assoc 0 d)) (mapcar '(lambda (k) (ro (cdr (assoc k d)))) (if (= \"LINE\" (cdr (assoc 0 d))) '(10 11) (if (assoc 50 d) '(10 40 50 51) '(10 40))))))
(command \"_.FITLINE\" \"_E\" \"_N\" \"\") (command \"_.FITLINE\" \"_D\" \"_N\" \"_F\" \"_N\" (li 0.0 0.0 1.0 0.0) \"\") (command \"_.FITARC\" \"_G\" 60.0 (bow) \"\")
"
  "NEW: the type and the numbers of the last entity. The options are what they are at first.")

(defun %fit-gives (cases &optional (dialects '(:bricscad-v25 :bricscad-v27)))
  (loop for (source value) in cases
        do (loop for dialect in dialects
                 for result = (%dialect-print dialect (concatenate 'string +fit+ source))
                 do (is (equal value result) "~A under ~A: ~A, not ~A" source dialect result value))))

(test fitline-draws-the-line-nearest-to-the-points
  (%fit-gives
   '(;; the points between two sides of a polyline count twice
     ("(command \"_.FITLINE\" (wave) \"\") (new)" "(\"LINE\" (6.003 0.14 0.0) (0.0 0.017 0.0))")
     ("(command \"_.FITLINE\" (li 0.0 0.0 4.0 1.0) (li 5.0 1.0 9.0 2.5) \"\") (new)" "(\"LINE\" (9.035 2.372 0.0) (0.029 -0.105 0.0))")
     ;; only the ends of an arc
     ("(command \"_.FITLINE\" (ar) \"\") (new)" "(\"LINE\" (5.388 4.397 0.0) (-3.006 4.992 0.0))")
     ("(command \"_.FITLINE\" (pl '((0.0 0.0) (4.0 1.0) (4.0 3.0)) 1) \"\") (new)" "(\"LINE\" (4.386 2.339 0.0) (0.099 -0.169 0.0))")
     ;; in the plane, or in space
     ("(command \"_.FITLINE\" (pt 0.0 0.0 0.0) (pt 1.0 0.0 1.0) (pt 2.0 0.3 2.0) (pt 5.0 0.0 5.5) \"\") (new)" "(\"LINE\" (0.0 0.075 0.0) (5.0 0.075 0.0))")
     ("(command \"_.FITLINE\" \"_F\" \"_Y\" (pt 0.0 0.0 0.0) (pt 1.0 0.0 1.0) (pt 2.0 0.3 2.0) (pt 5.0 0.0 5.5) \"\") (new)"
      "(\"LINE\" (0.045 0.078 -0.041) (5.025 0.071 5.477))")
     ;; which end is the first
     ("(mapcar '(lambda (p) (command \"_.FITLINE\" (pt 0.0 0.0 0.0) (apply 'pt p) \"\") (cadr (new))) '((1.0 5.0 0.0) (-1.0 5.0 0.0) (5.0 0.0 0.0) (5.0 1.0 0.0) (5.0 -1.0 0.0) (5.0 5.0 0.0) (5.0 -5.0 0.0)))"
      "((0.0 0.0 0.0) (0.0 0.0 0.0) (0.0 0.0 0.0) (5.0 1.0 0.0) (5.0 -1.0 0.0) (0.0 0.0 0.0) (5.0 -5.0 0.0))")
     ;; RETURN alone takes the whole drawing
     ("(foreach e (list (entlast)) (entdel e)) (command \"_.ERASE\" \"_ALL\" \"\") (wave) (li 0.0 5.0 9.0 5.0) (command \"_.FITLINE\" \"\") (new)"
      "(\"LINE\" (9.58 3.543 0.0) (0.092 -0.232 0.0))")))
  ;; V25 takes only the ends of a polyline of space
  (let ((source "(command \"_.FITLINE\" \"_F\" \"_Y\" (p3 '((5.0 0.0 0.0) (3.0 4.0 4.0) (0.0 5.0 5.0) (-3.0 4.0 4.0))) \"\") (new)"))
    (%fit-gives `((,source "(\"LINE\" (5.983 0.796 0.796) (-1.359 5.329 5.329))")) '(:bricscad-v27))
    (%fit-gives `((,source "(\"LINE\" (5.0 0.0 0.0) (-3.0 4.0 4.0))")) '(:bricscad-v25))))

(test fitarc-draws-an-arc-or-a-circle
  (%fit-gives
   '(("(command \"_.FITARC\" (bow) \"\") (new)" "(\"ARC\" (0.008 0.09 0.0) 4.956 6.265 2.514)")
     ("(command \"_.ERASE\" \"_ALL\" \"\") (ar) (li 0.0 0.0 3.0 1.0) (command \"_.FITARC\" \"_ALL\" \"\") (new)" "(\"ARC\" (1.051 4.348 0.0) 4.198 2.984 0.011)")
     ;; a circle when no gap is wider than the option says
     ("(command \"_.FITARC\" \"_G\" 400.0 (bow) \"\") (new)" "(\"CIRCLE\" (0.008 0.09 0.0) 4.956)")
     ("(command \"_.FITARC\" (pl '((5.0 0.0) (4.0 3.0) (0.0 5.0) (-4.0 3.0) (-5.0 0.0) (-3.0 -4.0) (0.0 -5.0) (3.0 -4.0)) 1) \"\") (new)" "(\"CIRCLE\" (0.0 0.0 0.0) 5.0)")
     ;; a line gives none, and ends the command
     ("(setq e (li 0.0 0.0 4.0 0.0)) (command \"_.FITARC\" e) (list (logand 3 (getvar \"CMDACTIVE\")) (car (new)))" "(0 \"LINE\")")
     ;; points: in a window
     ("(command \"_.ERASE\" \"_ALL\" \"\") (pt 5.0 0.0 0.0) (pt 0.0 5.0 0.0) (pt -5.0 0.0 0.0) (command \"_.FITARC\" \"_ALL\" \"\") (new)" "(\"ARC\" (0.0 0.0 0.0) 5.0 0.0 3.142)")))
  (%fit-gives
   '(("(command \"_.FITARC\" \"_F\" \"_Y\" (p3 '((5.0 0.0 0.0) (0.0 0.0 5.0) (-5.0 0.0 0.0))) \"\") (append (new) (list (ro (cdr (assoc 210 (entget (entlast)))))))"
      "(\"ARC\" (0.0 0.0 0.0) 5.0 0.0 3.142 (0.0 1.0 0.0))"))
   '(:bricscad-v27)))

(test the-options-of-the-fits-are-kept-when-the-command-ends
  (%fit-gives
   '(("(command \"_.FITLINE\" \"_D\" \"_Y\" (setq a (wave)) \"\") (command \"_.FITARC\" (setq b (bow)) \"\") (command \"_.FITARC\" \"_D\" \"_N\" (setq c (bow)) \"\") (mapcar '(lambda (e) (not (entget e))) (list a b c))"
      "(T T NIL)")
     ;; not when it is cancelled
     ("(command \"_.FITLINE\" \"_D\" \"_Y\") (command) (command \"_.FITLINE\" (setq a (wave)) \"\") (not (not (entget a)))" "T")))
  ;; RETURN at a question of Yes or No takes the other answer on V27
  (let ((source "(command \"_.FITLINE\" \"_D\") (command \"\") (command (setq a (wave))) (command \"\") (if (entget a) \"there\" \"away\")"))
    (%fit-gives `((,source "\"away\"")) '(:bricscad-v27))
    (%fit-gives `((,source "\"there\"")) '(:bricscad-v25))))

(test xfaces-makes-regions-and-surfaces-of-faces
  (let ((box "(command \"_.VPOINT\" '(1.0 -2.0 1.5)) (command \"_.ZOOM\" \"_W\" '(-20.0 -20.0 0.0) '(20.0 20.0 0.0)) (command \"_.BOX\" '(0.0 0.0 0.0) '(4.0 3.0 2.0))
(defun box (/ a b) (vla-getboundingbox (vlax-ename->vla-object (entlast)) 'a 'b) (list (cdr (assoc 0 (entget (entlast)))) (ro (vlax-safearray->list a)) (ro (vlax-safearray->list b)))) "))
    (%fit-gives
     (loop for (source value) in '(("(command \"_.XFACES\" '(1.0 0.0 1.0) \"\") (box)" "(\"REGION\" (0.0 0.0 0.0) (4.0 0.0 2.0))")
                                   ("(command \"_.XFACES\" '(1.0 0.0 1.0) '(4.0 1.0 1.0) \"\") (box)" "(\"SURFACE\" (0.0 0.0 0.0) (4.0 3.0 2.0))")
                                   ;; what is not on a solid is asked again
                                   ("(command \"_.XFACES\" '(15.0 15.0 0.0) \"\") (setq a (logand 3 (getvar \"CMDACTIVE\"))) (command) (list a (car (box)))" "(1 \"3DSOLID\")"))
           collect (list (concatenate 'string box source) value)))
    ;; V25 moves them elsewhere
    (%fit-gives
     (loop for (source value) in '(("(command \"_.XFACES\" \"_M\" '(1.0 0.0 1.0) \"\" \"\" '(1.0 2.0 3.0)) (box)" "(\"REGION\" (1.0 2.0 3.0) (5.0 2.0 5.0))")
                                   ("(command \"_.XFACES\" '(1.0 0.0 1.0) \"_M\" '(1.0 1.0 1.0) '(2.0 3.0 4.0)) (box)" "(\"REGION\" (1.0 2.0 3.0) (5.0 2.0 5.0))"))
           collect (list (concatenate 'string box source) value))
     '(:bricscad-v27))))

(test model-goes-to-the-model
  (flet ((tab (dialect)
           (%dialect-print dialect "(setvar \"CMDECHO\" 0) (setvar \"CTAB\" (car (layoutlist))) (command \"_.MODEL\") (= \"Model\" (getvar \"CTAB\"))")))
    (is (equal "T" (tab :autocad-2022)))
    (is (equal "T" (tab :bricscad-v27)))
    ;; V25 does not have it
    (is (string-equal "nil" (tab :bricscad-v25)))))
