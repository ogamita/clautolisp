;;;; imprint-tests.lisp -- IMPRINT, SOLIDEDIT Body Imprint, MREDO, GROUPEDIT, LAYERPMODE, IMAGEQUALITY, RESETBLOCK
;;;; (probe-more-commands-32.lsp and -33.lsp, 2026-12-27).

(in-package #:clautolisp.autolisp-builtins-core.tests)

(in-suite autolisp-builtins-core-suite)

(defparameter +imprint+
  "(defun lz (a b c d z) (entmakex (list '(0 . \"LINE\") (list 10 a b z) (list 11 c d z))))
(defun pz (pts closed z) (entmakex (append (list '(0 . \"LWPOLYLINE\") '(100 . \"AcDbEntity\") '(100 . \"AcDbPolyline\") (cons 90 (length pts)) (cons 70 closed) (cons 38 z)) (mapcar '(lambda (p) (cons 10 p)) pts))))
(defun ar (y a b) (entmakex (list '(0 . \"ARC\") (list 10 2.0 y 2.0) '(40 . 1.0) (cons 50 a) (cons 51 b))))
(defun there (e) (if (entget e) 1 0))
;; the areas of the sides, and the volume before
(defun pa (e / v r n) (setq v (ro (vla-get-volume (vlax-ename->vla-object e)))) (command \"_.EXPLODE\" e) (while (/= 0 (logand 3 (getvar \"CMDACTIVE\"))) (command \"\"))
  (setq n (entnext)) (while n (if (= \"REGION\" (cdr (assoc 0 (entget n)))) (setq r (cons (ro (vla-get-area (vlax-ename->vla-object n))) r))) (setq n (entnext n))) (cons v (reverse r)))
"
  "PA: the volume of a solid, and the areas of the sides that EXPLODE makes of it.")

(defun %imprint-gives (cases dialects)
  (%direct-gives (loop for (source value) in cases collect (list (concatenate 'string +imprint+ source) value)) dialects))

(test imprint-divides-the-sides
  (%imprint-gives
   '(("(setq b (bx) l (lz 1.0 -1.0 1.0 4.0 2.0)) (command \"_.IMPRINT\" b l \"_Y\" \"\") (list (there l) (pa b))" "(0 (24.0 9.0 3.0 12.0 8.0 6.0 8.0 6.0))")
     ("(setq b (bx) l (lz 1.0 -1.0 1.0 4.0 0.0)) (command \"_.IMPRINT\" b l \"\" \"\") (list (there l) (pa b))" "(1 (24.0 3.0 12.0 9.0 8.0 6.0 8.0 6.0))")
     ("(setq b (bx) l (lz 0.0 0.0 4.0 3.0 2.0)) (command \"_.IMPRINT\" b l \"_Y\" \"\") (pa b)" "(24.0 6.0 6.0 12.0 8.0 6.0 8.0 6.0)")
     ("(setq b (bx) l (pz '((1.0 -1.0) (1.0 1.0) (3.0 1.0) (3.0 5.0)) 0 2.0)) (command \"_.IMPRINT\" b l \"_Y\" \"\") (pa b)" "(24.0 5.0 7.0 12.0 8.0 6.0 8.0 6.0)")
     ("(setq b (bx) l (pz '((1.0 1.0) (3.0 1.0) (3.0 2.0) (1.0 2.0)) 1 2.0)) (command \"_.IMPRINT\" b l \"_Y\" \"\") (pa b)" "(24.0 2.0 10.0 12.0 8.0 6.0 8.0 6.0)")
     ("(setq b (bx) l (pz '((1.0 1.0) (5.0 1.0) (5.0 2.0) (1.0 2.0)) 1 2.0)) (command \"_.IMPRINT\" b l \"_Y\" \"\") (pa b)" "(24.0 9.0 3.0 12.0 8.0 6.0 8.0 6.0)")
     ("(setq b (bx) l (ar 0.0 0.0 3.141592653589793)) (command \"_.IMPRINT\" b l \"_Y\" \"\") (pa b)" "(24.0 10.43 1.57 12.0 8.0 6.0 8.0 6.0)")
     ("(setq b (bx) l (entmakex '((0 . \"CIRCLE\") (10 2.0 1.5 2.0) (40 . 1.0)))) (command \"_.IMPRINT\" b l \"_Y\" \"\") (pa b)" "(24.0 3.14 8.86 12.0 8.0 6.0 8.0 6.0)")
     ("(setq b (bx) l (entmakex '((0 . \"CIRCLE\") (10 0.0 0.0 0.0) (40 . 1.0)))) (command \"_.IMPRINT\" b l \"_Y\" \"\") (pa b)" "(24.0 0.79 12.0 11.21 8.0 6.0 8.0 6.0)")
     ("(setq b (bx) l (entmakex '((0 . \"LINE\") (10 2.0 0.0 -1.0) (11 2.0 0.0 5.0)))) (command \"_.IMPRINT\" b l \"_Y\" \"\") (pa b)" "(24.0 4.0 12.0 12.0 4.0 6.0 8.0 6.0)")
     ("(setq b (bx)) (command \"_.CYLINDER\" '(2.0 1.5 2.0) 1.0 1.0) (setq l (entlast)) (command \"_.IMPRINT\" b l \"_Y\" \"\") (pa b)" "(24.0 3.14 8.86 12.0 8.0 6.0 8.0 6.0)")
     ("(setq b (bx)) (command \"_.CIRCLE\" '(2.0 1.5 2.0) 1.0) (command \"_.REGION\" \"_L\" \"\") (setq l (entlast)) (command \"_.IMPRINT\" b l \"_Y\" \"\") (pa b)" "(24.0 3.14 8.86 12.0 8.0 6.0 8.0 6.0)")
     ;; a box through a large one, 2 by 2 at the corner
     ("(command \"_.BOX\" o '(40.0 30.0 20.0)) (setq b (entlast)) (command \"_.BOX\" '(-1.0 -1.0 -1.0) '(2.0 2.0 21.0)) (setq l (entlast)) (command \"_.IMPRINT\" b l \"_Y\" \"\") (vl-sort (cdr (pa b)) '(lambda (a b) (<= a b)))"
      "(4.0 4.0 40.0 40.0 560.0 600.0 760.0 800.0 1196.0 1196.0)")
     ;; what divides nothing
     ("(setq b (bx) l (ar 1.5 0.0 3.141592653589793)) (command \"_.IMPRINT\" b l \"_Y\" \"\") (list (there l) (pa b))" "(0 (24.0 12.0 12.0 8.0 6.0 8.0 6.0))")
     ("(setq b (bx) l (entmakex '((0 . \"LINE\") (10 1.0 1.5 -1.0) (11 1.0 1.5 5.0)))) (command \"_.IMPRINT\" b l \"_Y\" \"\") (list (there l) (pa b))" "(0 (24.0 12.0 12.0 8.0 6.0 8.0 6.0))")
     ;; one that touches nothing is refused
     ("(setq b (bx) l (lz 1.0 -1.0 1.0 4.0 5.0)) (command \"_.IMPRINT\" b l \"\") (list (there l) (logand 3 (getvar \"CMDACTIVE\")) (pa b))" "(1 0 (24.0 12.0 12.0 8.0 6.0 8.0 6.0))"))
   '(:autocad-2022 :bricscad-v25 :bricscad-v27)))

(test solidedit-makes-imprints
  (%imprint-gives
   '(("(setq b (bx) l (lz 1.0 -1.0 1.0 4.0 2.0)) (command \"_.SOLIDEDIT\" \"_B\" \"_I\" b l \"_Y\" \"\" \"\" \"\") (list (there l) (pa b))" "(0 (24.0 9.0 3.0 12.0 8.0 6.0 8.0 6.0))")
     ;; the answer Yes is the one of RETURN then
     ("(setq b (bx) l (lz 1.0 -1.0 1.0 4.0 2.0) m (lz -1.0 1.0 5.0 1.0 2.0)) (command \"_.SOLIDEDIT\" \"_B\" \"_I\" b l \"_Y\" m \"\" \"\" \"\" \"\") (list (there l) (there m) (vl-sort (cdr (pa b)) '(lambda (a b) (<= a b))))"
      "(0 0 (1.0 2.0 3.0 6.0 6.0 6.0 8.0 8.0 12.0))"))
   '(:autocad-2022 :bricscad-v27)))

(test mredo-brings-steps-back
  (flet ((steps (more) (concatenate 'string "(foreach r '(1.0 2.0 3.0 4.0 5.0) (command \"_.CIRCLE\" o r)) (repeat 4 (command \"_.U\")) (defun n (/ e i) (setq i 0 e (entnext)) (while e (setq i (1+ i) e (entnext e))) i) " more)))
    (%direct-gives
     (list (list (steps "(n)") "1")
           (list (steps "(command \"_.MREDO\" 2) (n)") "3")
           (list (steps "(command \"_.MREDO\" 2) (command \"_.MREDO\" 1) (n)") "4")
           (list (steps "(command \"_.MREDO\" \"_A\") (n)") "5")
           (list (steps "(command \"_.MREDO\" \"_L\") (n)") "2")
           (list (steps "(command \"_.MREDO\" \"\") (n)") "2")
           (list (steps "(command \"_.MREDO\" 9) (n)") "5")
           ;; refused, and asked again
           (list (steps "(command \"_.MREDO\" 0 -1 \"_X\" 1) (n)") "2")
           (list (steps "(command \"_.CIRCLE\" o 9.0) (command \"_.MREDO\" 1) (n)") "2")
           ;; REDO once, after U
           (list (steps "(command \"_.REDO\") (command \"_.REDO\") (n)") "2"))
     '(:autocad-2022))
    (%direct-gives (list (list (steps "(command \"_.REDO\") (command \"_.REDO\") (n)") "3")) '(:bricscad-v27))))

(test groupedit-changes-a-group
  (%direct-gives
   '(("(setq a (li 0.0 0.0 1.0 0.0) b (li 0.0 1.0 1.0 1.0) c (ci 1.0) d (ci 2.0)) (command \"_.-GROUP\" \"_C\" \"G1\" \"about\" a b \"\")
(defun gr (/ d r) (setq d (dictsearch (namedobjdict) \"ACAD_GROUP\")) (foreach p d (if (= 3 (car p)) (setq r (cons (cdr p) (cons (length (vl-remove-if-not '(lambda (q) (= 340 (car q))) (dictsearch (cdr (assoc -1 d)) (cdr p)))) r))))) r)
(setq r (list (gr))) (command \"_.GROUPEDIT\" a \"_A\" c \"\") (setq r (cons (gr) r)) (command \"_.GROUPEDIT\" \"_N\" \"G1\" \"_R\" b \"\") (setq r (cons (gr) r))
(command \"_.GROUPEDIT\" a \"_REN\" \"G2\") (setq r (cons (gr) r)) (command \"_.GROUPEDIT\" \"_N\" \"NONE\" \"\") (command \"_.GROUPEDIT\" d \"\") (command \"_.GROUPEDIT\" \"_N\" \"G2\" \"_REN\" \"\") (setq r (cons (logand 3 (getvar \"CMDACTIVE\")) r))
(command \"_.GROUPEDIT\" \"_N\" \"G2\" \"_R\" a c \"\") (reverse (cons (gr) r))"
      "((\"G1\" 2) (\"G1\" 3) (\"G1\" 2) (\"G2\" 2) 0 (\"G2\" 0))"))
   '(:autocad-2022)))

(test layerpmode-imagequality-resetblock
  (%direct-gives
   '(("(command \"_.LAYERPMODE\" \"_OFF\") (command \"_.-LAYER\" \"_N\" \"LPM\" \"_OFF\" \"LPM\" \"\") (command \"_.LAYERP\") (setq a (cdr (assoc 62 (tblsearch \"LAYER\" \"LPM\")))) (command \"_.LAYERPMODE\" \"_ON\") (command \"_.-LAYER\" \"_ON\" \"LPM\" \"\") (setq b (cdr (assoc 62 (tblsearch \"LAYER\" \"LPM\")))) (command \"_.LAYERP\") (list a b (cdr (assoc 62 (tblsearch \"LAYER\" \"LPM\"))))"
      "(-7 7 -7)"))
   '(:autocad-2022))
  (%direct-gives
   '(("(defun iq () (cdr (assoc 71 (dictsearch (namedobjdict) \"ACAD_IMAGE_VARS\")))) (command \"_.IMAGEQUALITY\" \"_D\") (setq a (iq)) (command \"_.IMAGEQUALITY\" \"\") (setq b (iq)) (command \"_.IMAGEQUALITY\" \"_H\") (list a b (iq))" "(0 0 1)")
     ("(entmake '((0 . \"BLOCK\") (2 . \"RB\") (70 . 0) (10 0.0 0.0 0.0))) (entmake '((0 . \"LINE\") (10 0.0 0.0 0.0) (11 1.0 0.0 0.0))) (entmake '((0 . \"ENDBLK\"))) (command \"_.RESETBLOCK\" (entmakex '((0 . \"INSERT\") (2 . \"RB\") (10 3.0 3.0 0.0))) \"\") (list (logand 3 (getvar \"CMDACTIVE\")) (cdr (assoc 0 (entget (entlast)))))" "(0 \"INSERT\")"))
   '(:autocad-2022 :bricscad-v27)))
