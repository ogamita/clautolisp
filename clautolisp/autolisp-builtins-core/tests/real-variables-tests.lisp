;;;; real-variables-tests.lisp -- the numbers that SETVAR refuses for the real variables (probe-real-variables.lsp and -2, 2026-12-27).

(in-package #:clautolisp.autolisp-builtins-core.tests)

(in-suite autolisp-builtins-core-suite)

(defparameter +ranges+
  "(defun tk (n v / old r) (setq old (getvar n) r (mapcar '(lambda (x) (if (vl-catch-all-error-p (vl-catch-all-apply 'setvar (list n x))) 0 1)) v)) (vl-catch-all-apply 'setvar (list n old)) r)
(defun kp (n v) (mapcar '(lambda (x) (setvar n x) (ro (getvar n))) v))
(defun er (n v) (setvar \"ERRNO\" 7) (vl-catch-all-apply 'setvar (list n v)) (getvar \"ERRNO\"))
"
  "TK: which of the numbers V the variable N takes. KP: what it keeps of them. ER: ERRNO after it was given V.")

(defun %ranges-give (cases dialects)
  (%direct-gives (loop for (source value) in cases collect (list (concatenate 'string +ranges+ source) value)) dialects))

(test real-variables-have-the-ranges-of-the-products
  (%ranges-give
   '(("(mapcar '(lambda (n) (tk n '(-1.0 0.0 1.0))) '(\"LTSCALE\" \"CELTSCALE\" \"DIMTFAC\" \"DIMTXT\" \"FILLETRAD\" \"DIMSCALE\" \"PLINEWID\" \"DIMGAP\" \"PDSIZE\" \"ELEVATION\"))"
      "((0 0 1) (0 0 1) (0 0 1) (0 0 1) (0 1 1) (0 1 1) (0 1 1) (1 1 1) (1 1 1) (1 1 1))")
     ("(tk \"FACETRES\" '(0.009 0.01 10.0 10.1))" "(0 1 1 0)")
     ("(tk \"LATITUDE\" '(-90.1 -90.0 90.0 90.1))" "(0 1 1 0)")
     ("(tk \"DIMJOGANG\" (list 0.08 (/ pi 36) (/ pi 2) 1.58))" "(0 1 1 0)")
     ("(tk \"TSPACEFAC\" '(0.2 0.25 4.0 4.1))" "(0 1 1 0)")
     ;; the prompt of the variable as a command asks again
     ("(command \"_.LTSCALE\" 0.0 3.0) (getvar \"LTSCALE\")" "3.0"))
   +cads+)
  (%ranges-give
   '(("(mapcar '(lambda (n) (tk n '(-1.0 0.0 1.0))) '(\"DIMLFAC\" \"DONUTOD\" \"PSOLHEIGHT\" \"TEXTSIZE\" \"LENSLENGTH\"))"
      "((1 0 1) (0 0 1) (0 0 1) (1 0 1) (0 0 1))")
     ("(kp \"TEXTSIZE\" '(-3.0 2.0))" "(3.0 2.0)")
     ("(kp \"SNAPANG\" '(-0.3 6.4 7.0))" "(5.98 0.12 0.72)")
     ("(list (er \"LTSCALE\" 0.0) (er \"DIMSCALE\" -1.0) (er \"LTSCALE\" \"x\") (er \"CENTERLTSCALE\" 0.0) (er \"CENTERLTSCALE\" \"x\"))" "(22 7 87 7 7)"))
   '(:autocad-2022))
  (%ranges-give
   '(("(mapcar '(lambda (n) (tk n '(-1.0 0.0 1.0))) '(\"DIMLFAC\" \"DONUTOD\" \"PSOLHEIGHT\" \"TEXTSIZE\" \"LENSLENGTH\"))"
      "((1 1 1) (0 1 1) (1 1 1) (0 0 1) (0 0 0))")
     ("(kp \"SNAPANG\" '(-0.3 -7.0 6.4))" "(-0.3 -0.72 0.12)")
     ("(tk \"SMDEFAULTKFACTOR\" '(-0.1 0.0 1.0 1.1))" "(0 1 1 0)")
     ("(list (er \"LTSCALE\" 0.0) (er \"LENSLENGTH\" 40.0) (er \"LTSCALE\" \"x\") (er \"LENSLENGTH\" \"x\"))" "(7 20 7 20)"))
   '(:bricscad-v25 :bricscad-v27))
  (%ranges-give '(("(tk \"CVANGLESAMPLINGINTERVAL\" '(-1.0 90.0 91.0))" "(1 1 1)")) '(:bricscad-v25))
  (%ranges-give '(("(tk \"CVANGLESAMPLINGINTERVAL\" '(-1.0 90.0 91.0))" "(0 1 0)")) '(:bricscad-v27)))
