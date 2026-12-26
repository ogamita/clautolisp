;;;; dimension-mark-tests.lisp -- DIMJOGLINE and -DIMINSPECT, as AutoCAD 2022 draws them: probes/sunset/dimension-marks-*.scr.

(in-package #:clautolisp.autolisp-builtins-core.tests)

(in-suite autolisp-builtins-core-suite)

(defparameter +dimension-marks+
  "(setvar \"OSMODE\" 0) (setvar \"LUNITS\" 2) (setvar \"DIMZIN\" 0)
(foreach v '((\"DIMTXT\" . 2.5) (\"DIMASZ\" . 2.5) (\"DIMEXO\" . 0.625) (\"DIMEXE\" . 1.25) (\"DIMGAP\" . 0.625) (\"DIMTAD\" . 1) (\"DIMTIH\" . 0) (\"DIMTOH\" . 0) (\"DIMLUNIT\" . 2) (\"DIMDEC\" . 2) (\"DIMSCALE\" . 1.0) (\"DIMTIX\" . 0) (\"DIMTOFL\" . 1) (\"DIMATFIT\" . 3) (\"DIMTMOVE\" . 0) (\"DIMDSEP\" . \".\")) (setvar (car v) (cdr v)))
(defun num (x) (if (< (abs x) 1e-9) \"0.000\" (rtos x 2 3)))
(defun dim (y) (command \"_.DIMLINEAR\" (list 0.0 y 0.0) (list 40.0 y 0.0) (list 10.0 (+ y 10.0) 0.0)) (setq e (entlast)))
(defun parts (kind / s l) (setq s (tblobjname \"BLOCK\" (cdr (assoc 2 (entget e))))) (while (setq s (entnext s)) (if (= kind (cdr (assoc 0 (entget s)))) (setq l (cons (entget s) l)))) (reverse l))
(defun corners () (mapcar '(lambda (g) (mapcar 'num (list (cadr (assoc 10 g)) (caddr (assoc 10 g))))) (cddr (parts \"LINE\"))))
(defun xd (a) (cdadr (assoc -3 (entget e (list a)))))
(defun jog (/ x) (setq x (xd \"ACAD_DSTYLE_DIMJAG_POSITION\")) (list (cdr (cadr x)) (mapcar 'num (list (cadr (cadddr x)) (caddr (cadddr x))))))
")

(defun %marks (source) (%dialect-print :autocad-2022 (concatenate 'string +dimension-marks+ source)))

(test a-dimension-line-has-a-jog
  (flet ((is-put (expected source) (is (equal expected (%marks source)))))
    ;; at the place given; at a quarter of the line without one; not before its beginning
    (is-put "((3 (\"8.000\" \"10.000\")) ((\"2.500\" \"10.000\") (\"6.125\" \"10.000\") (\"7.375\" \"11.875\") (\"8.625\" \"8.125\") (\"9.875\" \"10.000\")))"
            "(dim 0.0) (command \"_.DIMJOGLINE\" (list e (list 5.0 10.0 0.0)) (list 8.0 14.0 0.0)) (list (jog) (corners))")
    (is-put "((1 (\"11.250\" \"10.000\")) 5)"
            "(dim 0.0) (command \"_.DIMJOGLINE\" (list e (list 5.0 10.0 0.0)) \"\") (list (jog) (length (corners)))")
    (is-put "((3 (\"4.375\" \"10.000\")) 4)"
            "(dim 0.0) (command \"_.DIMJOGLINE\" (list e (list 5.0 10.0 0.0)) (list 1.0 10.0 0.0)) (list (jog) (length (corners)))")
    ;; past the end it is kept, and not drawn
    (is-put "((3 (\"36.000\" \"10.000\")) 1)"
            "(dim 0.0) (command \"_.DIMJOGLINE\" (list e (list 5.0 10.0 0.0)) (list 36.0 10.0 0.0)) (list (jog) (length (corners)))")
    ;; it follows, and its height is that of the style
    (is-put "((3 (\"11.000\" \"14.000\")) (\"9.125\" \"14.000\"))"
            "(dim 0.0) (command \"_.DIMJOGLINE\" (list e (list 5.0 10.0 0.0)) (list 8.0 10.0 0.0)) (command \"_.MOVE\" e \"\" (list 0.0 0.0 0.0) (list 3.0 4.0 0.0)) (list (jog) (cadr (corners)))")
    (is-put "(\"10.000\" \"13.750\")"
            "(regapp \"ACAD_DSTYLE_DIMJAG\") (dim 0.0) (setq s (entget (tblobjname \"DIMSTYLE\" (cdr (assoc 3 (entget e)))))) (entmod (append s '((-3 (\"ACAD_DSTYLE_DIMJAG\" (1070 . 388) (1040 . 3.0)))))) (command \"_.DIMJOGLINE\" (list e (list 5.0 10.0 0.0)) \"\") (caddr (corners))")
    (is-put "((0 (\"8.000\" \"10.000\")) 1)"
            "(dim 0.0) (command \"_.DIMJOGLINE\" (list e (list 5.0 10.0 0.0)) (list 8.0 10.0 0.0)) (command \"_.DIMJOGLINE\" \"_R\" (list e (list 5.0 10.0 0.0))) (list (jog) (length (corners)))")
    ;; a radius has none
    (is-put "nil"
            "(command \"_.CIRCLE\" (list 0.0 0.0) 20.0) (command \"_.DIMRADIUS\" (list (entlast) (list 20.0 0.0 0.0)) (list 10.0 0.0 0.0)) (setq e (entlast)) (command \"_.DIMJOGLINE\" (list e (list 15.0 0.0 0.0)) \"\") (command) (xd \"ACAD_DSTYLE_DIMJAG_POSITION\")")))

(test a-jog-is-in-the-side-of-the-text-where-it-is-asked-for
  ;; the second line comes from its own arrowhead: the jog turns the other way
  (is (equal "(\"31.875\" \"30.625\" \"29.375\" \"28.125\")"
             (%marks "(setvar \"DIMTAD\" 0) (dim 0.0) (command \"_.DIMJOGLINE\" (list e (list 5.0 10.0 0.0)) (list 30.0 10.0 0.0)) (mapcar 'car (cddr (corners)))"))))

(test dimensions-have-inspection-data
  (flet ((is-put (expected source) (is (equal expected (%marks source)))))
    (is-put "(((1070 . 396) (1000 . \"50%\") (1070 . 395) (1000 . \"LAB\") (1070 . 394) (1070 . 49) (1070 . 393) (1070 . 1)) 5 2 (\"40.00\" \"LAB\" \"50%\"))"
            "(dim 0.0) (command \"_.-DIMINSPECT\" \"_A\" e \"\" \"_R\" \"LAB\" \"50%\") (list (xd \"ACAD_DSTYLE_DIMINSPECT\") (length (corners)) (length (parts \"ARC\")) (mapcar '(lambda (g) (cdr (assoc 1 g))) (parts \"MTEXT\")))")
    ;; the frame is a gap over the line, and higher than the text by one on each side
    (is-put "(\"10.625\" T)"
            "(dim 0.0) (command \"_.-DIMINSPECT\" \"_A\" e \"\" \"_A\" \"LAB\" \"50%\") (list (cadr (cadr (corners))) (equal 9 (length (corners))))")
    ;; without a frame the line is all there is; the defaults are a round frame and 100%
    (is-put "(1 52)"
            "(dim 0.0) (command \"_.-DIMINSPECT\" \"_A\" e \"\" \"_N\" \"LAB\" \"50%\") (list (length (corners)) (cdr (nth 5 (xd \"ACAD_DSTYLE_DIMINSPECT\"))))")
    (is-put "(((1070 . 396) (1000 . \"100%\") (1070 . 394) (1070 . 33) (1070 . 393) (1070 . 1)) ((1070 . 393) (1070 . 0) (1070 . 396) (1000 . \"100%\") (1070 . 394) (1070 . 33)) 1)"
            "(dim 0.0) (command \"_.-DIMINSPECT\" \"\" e \"\" \"\" \"\" \"\") (setq a (xd \"ACAD_DSTYLE_DIMINSPECT\")) (command \"_.-DIMINSPECT\" \"_R\" e \"\") (list a (xd \"ACAD_DSTYLE_DIMINSPECT\") (length (corners)))")
    ;; the middle of all is the place of the text; what was put by hand stays
    (is-put "T"
            "(dim 0.0) (command \"_.-DIMINSPECT\" \"_A\" e \"\" \"_R\" \"LAB\" \"50%\") (setq a (parts \"ARC\")) (equal (cadr (assoc 11 (entget e))) (* 0.5 (+ (cadr (assoc 10 (car a))) (cadr (assoc 10 (cadr a))))) 1e-6)")
    (is-put "T"
            "(command \"_.CIRCLE\" (list 0.0 0.0) 80.0) (command \"_.DIMRADIUS\" (list (entlast) (list 80.0 0.0 0.0)) (list 40.0 0.0 0.0)) (setq e (entlast) a (cadr (assoc 10 (car (parts \"MTEXT\"))))) (command \"_.-DIMINSPECT\" \"_A\" e \"\" \"_R\" \"LAB\" \"50%\") (equal a (cadr (assoc 10 (car (parts \"MTEXT\")))) 1e-6)")))
