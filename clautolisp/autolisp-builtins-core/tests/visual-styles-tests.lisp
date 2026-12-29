;;;; visual-styles-tests.lisp -- -VISUALSTYLES. The values are those of AutoCAD 2022 and BricsCAD V25
;;;; (probe-visual-styles.lsp, -2 and -3, 2026-12-29).

(in-package #:clautolisp.autolisp-builtins-core.tests)

(in-suite autolisp-builtins-core-suite)

(defparameter +visual-styles+
  "(setvar \"CMDECHO\" 0)
(defun dic () (cdr (assoc -1 (dictsearch (namedobjdict) \"ACAD_VISUALSTYLE\"))))
(defun names (/ r) (foreach g (entget (dic)) (if (= 3 (car g)) (setq r (cons (cdr g) r)))) (reverse r))
(setq first (names))
(defun vs (toks) (command \"_.-VISUALSTYLES\") (foreach k toks (if (/= 0 (logand 3 (getvar \"CMDACTIVE\"))) (command k))) (repeat 3 (if (/= 0 (logand 3 (getvar \"CMDACTIVE\"))) (command))))
(defun now (/ d) (setq d (entget (tblobjname \"VPORT\" \"*Active\"))) (list (vl-remove-if '(lambda (n) (member n first)) (names)) (cdr (assoc 281 d)) (cdr (assoc 2 (entget (cdr (assoc 348 d)))))))
(defun all (l) (foreach c l (vs c)) (now))"
  "(all ((ANSWER...)...)) runs the command for each list; it gives the new styles, how the view is rendered and the style it shows.")

(defun %visual-styles-give (cases)
  "CASES are lists (SOURCE AUTOCAD [BRICSCAD])."
  (loop for (source autocad bricscad) in cases
        do (loop for (dialect expected) in (list (list :autocad-2022 autocad) (list :bricscad-v25 (or bricscad autocad)))
                 for value = (%dialect-print dialect (format nil "(progn ~A ~A)" +visual-styles+ source))
                 do (is (string-equal expected value) "~A in ~A~%gave ~A, not ~A" source dialect value expected))))

(test visual-styles-show-and-save
  (%visual-styles-give
   '(("(all '((\"_C\" \"_R\")))" "(nil 4 \"Realistic\")")
     ("(all '((\"_C\" \"_O\" \"Conceptual\")))" "(nil 6 \"Conceptual\")")
     ("(all '((\"_C\" \"_O\" \"Nope\" \"\" \"Conceptual\")))" "(nil 6 \"Conceptual\")")
     ;; a style that AutoCAD keeps for itself
     ("(all '((\"_C\" \"_O\" \"Flat\")))" "(nil 0 \"2dWireframe\")" "(nil 3 \"Flat\")")
     ;; the 2D wireframe can't be saved
     ("(all '((\"_S\" \"A1\")))" "(nil 0 \"2dWireframe\")")
     ;; the copy is what AutoCAD shows then; BricsCAD's copy keeps the name inside
     ("(all '((\"_C\" \"_R\") (\"_S\" \"A1\")))" "((\"A1\") 4 \"A1\")" "((\"A1\") 4 \"Realistic\")")
     ("(all '((\"_C\" \"_X\") (\"_S\" \"bad*name\" \"\" \"A1\") (\"_C\" \"_H\") (\"_C\" \"_O\" \"a1\")))" "((\"A1\") 6 \"A1\")" "((\"A1\") 6 \"X-Ray\")")
     ("(all '((\"_C\" \"_R\") (\"_S\" \"Conceptual\")))" "(nil 4 \"Conceptual\")" "(nil 4 \"Realistic\")")
     ;; one that is there: Yes, No or Retry on AutoCAD, which does not replace the one in use
     ("(all '((\"_C\" \"_R\") (\"_S\" \"A1\") (\"_S\" \"A1\" \"\" \"A2\")))" "((\"A1\" \"A2\") 4 \"A2\")" "((\"A1\") 4 \"Realistic\")")
     ("(progn (all '((\"_C\" \"_R\") (\"_S\" \"A1\") (\"_C\" \"_X\") (\"_S\" \"A1\" \"_Y\"))) (list (now) (cdr (assoc 70 (dictsearch (dic) \"A1\")))))"
      "(((\"A1\") 6 \"A1\") 10)" "(((\"A1\") 6 \"X-Ray\") 25)")
     ("(progn (setvar \"TILEMODE\" 0) (all '((\"_C\" \"_R\") (\"_S\" \"A1\"))))" "(nil 0 \"2dWireframe\")"))))

(test visual-styles-rename-and-delete
  (flet ((after (commands) (format nil "(all '((\"_C\" \"_R\") (\"_S\" \"A1\") (\"_S\" \"A2\") (\"_C\" \"_H\") ~A))" commands)))
    (%visual-styles-give
     (list (list (after "(\"_R\" \"A1\" \"A3\")") "((\"A2\" \"A3\") 2 \"Hidden\")")
           (list (after "(\"_R\" \"Realistic\" \"\" \"A1\" \"A2\" \"A3\")") "((\"A2\" \"A3\") 2 \"Hidden\")")
           (list (after "(\"_R\" \"A1\" \"Realistic\" \"A3\")") "((\"A1\" \"A2\") 2 \"Hidden\")" "((\"A2\" \"A3\") 2 \"Hidden\")")
           ;; AutoCAD asks whether it is meant
           (list (after "(\"_D\" \"A1\")") "((\"A1\" \"A2\") 2 \"Hidden\")" "((\"A2\") 2 \"Hidden\")")
           (list (after "(\"_D\" \"A1\" \"_Y\")") "((\"A2\") 2 \"Hidden\")")
           (list (after "(\"_D\" \"A1\" \"_N\" \"A2\" \"_Y\")") "((\"A1\") 2 \"Hidden\")" "((\"A2\") 2 \"Hidden\")")
           (list (after "(\"_D\" \"Realistic\" \"Nope\" \"a2\" \"_Y\")") "((\"A1\") 2 \"Hidden\")")
           ;; the one that is in use stays
           (list (after "(\"_C\" \"_O\" \"A1\") (\"_D\" \"A1\" \"_Y\")") "((\"A1\" \"A2\") 4 \"A1\")" "((\"A1\" \"A2\") 4 \"Realistic\")")))))
