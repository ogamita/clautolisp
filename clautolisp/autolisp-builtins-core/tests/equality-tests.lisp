(in-package #:clautolisp.autolisp-builtins-core.tests)

(in-suite autolisp-builtins-core-suite)

;;;; Which values are the same for =, EQ, EQUAL, MEMBER, ASSOC, VL-POSITION, VL-REMOVE and SUBST; what VL-SORT leaves out.
;;;; Measured on AutoCAD 2022 and BricsCAD V25, 2026-12-29: probe-equality-of-objects.lsp, -2, probe-vl-sort-duplicates.lsp,
;;;; probe-vl-sort-calls.lsp

(defparameter *equality-of*
  "(vl-load-com)
(defun yn (yn-v) (if yn-v 'y 'n))
(defun all (al-a al-b) (mapcar 'yn (list (= al-a al-b) (eq al-a al-b) (equal al-a al-b) (member al-a (list al-b)) (assoc al-a (list (cons al-b 7)))
  (vl-position al-a (list al-b)) (null (vl-remove al-a (list al-b))) (equal (subst 'zz al-a (list al-b)) '(zz)))))
(defun arr (ar-t ar-b ar-l) (vlax-safearray-fill (vlax-make-safearray ar-t ar-b) ar-l))
(setq e1 (entmakex '((0 . \"LINE\") (10 0.0 0.0 0.0) (11 1.0 0.0 0.0))) h1 (cdr (assoc 5 (entget e1))) v1 (vlax-ename->vla-object e1))")

(defun %equality-gives (cases)
  "Each of CASES is (EXPRESSIONS AUTOCAD BRICSCAD): the answers, y or n, for = eq equal member assoc position remove subst."
  (loop for (expressions autocad bricscad) in cases
        do (loop for (dialect value) in `((:autocad-2022 ,autocad) (:bricscad-v25 ,(or bricscad autocad)))
                 for got = (%dialect-print dialect (format nil "(progn ~A (all ~A))" *equality-of* expressions))
                 do (is (string-equal value got) "~A ~A GIVES ~A" dialect expressions got))))

(test numbers-that-are-the-same
  (%equality-gives
   '(("1 1.0" "(Y Y Y Y Y N N Y)" "(Y Y Y Y Y Y Y N)")
     ("0 -0.0" "(Y Y Y Y Y N N Y)" "(Y Y Y Y Y Y Y N)")
     ("'(1) '(1.0)" "(N N Y Y Y N N Y)" "(N N Y Y Y Y Y N)")
     ("(+ 1.0 1e-11) 1.0" "(N N N N N N N N)" "(N N N N Y N N N)")
     ("1e-10 0.0" "(N N N N N N N N)" "(N N N N Y N N N)")
     ("2e-10 0.0" "(N N N N N N N N)")
     ("(list (+ 1.0 1e-14) 2.0) '(1.0 2.0)" "(N N N N N N N N)" "(N N N N Y N N N)")
     ("1 \"1\"" "(N N N N N N N N)")
     ("\"a\" (strcat \"a\" \"\")" "(Y Y Y Y Y Y Y Y)"))))

(test objects-that-are-the-same
  (%equality-gives
   '(("(handent h1) (handent h1)" "(N Y Y Y Y Y Y Y)")
     ("(car (list e1 5)) e1" "(Y Y Y Y Y Y Y Y)")
     ("(ssname (ssadd e1) 0) e1" "(N Y Y Y Y Y Y Y)")
     ("(cdr (assoc -1 (entget e1))) e1" "(N Y Y Y Y Y Y Y)")
     ("v1 (vlax-ename->vla-object e1)" "(N N Y Y Y Y Y Y)" "(Y Y Y Y Y Y Y Y)")
     ("e1 v1" "(N N N N N N N N)"))))

(test arrays-and-variants-that-are-the-same
  (%equality-gives
   '(("(arr vlax-vbdouble '(0 . 1) '(1.0 2.0)) (arr vlax-vbdouble '(0 . 1) '(1.0 2.0))" "(N N Y Y Y Y Y Y)" "(N N Y Y Y Y Y N)")
     ("(arr vlax-vbdouble '(0 . 1) '(1.0 2.0)) (arr vlax-vbdouble '(0 . 1) '(1.0 3.0))" "(N N N N N N N N)")
     ("(arr vlax-vbdouble '(0 . 1) '(1.0 2.0)) (arr vlax-vbinteger '(0 . 1) '(1 2))" "(N N N N N N N N)")
     ("(arr vlax-vbinteger '(1 . 2) '(1 2)) (arr vlax-vbinteger '(0 . 1) '(1 2))" "(N N Y Y Y Y Y Y)" "(N N N N N N N N)")
     ("(vlax-make-variant 1) (vlax-make-variant 1)" "(N N Y Y Y Y Y Y)" "(N N Y Y Y Y Y N)")
     ("(vlax-make-variant 1) (vlax-make-variant 1.0)" "(N N N N N N N N)")
     ("(vlax-make-variant \"a\") (vlax-make-variant \"A\")" "(N N N N N N N N)")
     ("(vlax-make-variant (arr vlax-vbdouble '(0 . 1) '(1.0 2.0))) (vlax-make-variant (arr vlax-vbdouble '(0 . 1) '(1.0 3.0)))"
      "(N N Y Y Y Y Y Y)" "(N N N N N N N N)"))))

(test vl-sort-leaves-out-duplicates
  (loop for (list function autocad bricscad)
          in '(("'(3 1 2 1 3 1)" "'<" "((1 2 3) (5 3 1 2 4 0))")
               ("'(100000 5 100000 70000 70000)" "'<" "((5 70000 100000) (1 4 3 2 0))")
               ("'(3.0 1.0 2.0 1.0 3.0)" "'<" "((1.0 1.0 2.0 3.0 3.0) (3 1 2 4 0))")
               ("'(1 1.0 2 1)" "'<" "((1.0 1 2) (3 1 0 2))" "((1 1.0 1 2) (3 1 0 2))")
               ("'(1.0 1 1.0 1 2.0 2)" "'<" "((1.0 1.0 1 2.0 2) (3 2 1 0 5 4))" "((1.0 1 1.0 1 2.0 2) (3 2 1 0 5 4))")
               ("'(\"b\" \"a\" \"b\" \"a\")" "'<" "((\"a\" \"a\" \"b\" \"b\") (3 1 2 0))")
               ("((lambda (s) (list s \"a\" s)) \"b\")" "'<" "((\"a\" \"b\") (1 2 0))")
               ("'(b a b c a)" "'(lambda (a b) (< (vl-symbol-name a) (vl-symbol-name b)))" "((A B C) (4 1 2 0 3))")
               ("'((2 a) (1 b) (2 c) (1 d))" "'(lambda (a b) (< (car a) (car b)))" "(((1 B) (1 D) (2 A) (2 C)) (3 1 2 0))")
               ("'(1 -1 1 2 -2 2)" "'(lambda (a b) (< (abs a) (abs b)))" "((1 -1 1 2 -2 2) (2 1 0 5 4 3))")
               ("'(1 3 5 1 3 5 2)" "'(lambda (a b) (< (rem a 2) (rem b 2)))"
                "((2 3 5 1 3 5) (6 5 4 3 2 1 0))" "((2 1 3 5 1 3 5) (6 5 4 3 2 1 0))")
               ("nil" "'<" "(nil nil)"))
        do (loop for (dialect value) in `((:autocad-2022 ,autocad) (:bricscad-v25 ,(or bricscad autocad)))
                 for got = (%dialect-print dialect (format nil "(list (vl-sort ~A ~A) (vl-sort-i ~A ~A))" list function list function))
                 do (is (string-equal value got) "~A ~A GIVES ~A" dialect list got)))
  ;; functions that are no order: how AutoCAD merges
  (loop for (list function value)
          in '(("'(3 1 2 1 3 3)" "nil" "((3 2 1 3) (5 4 3 2 1 0))")
               ("'(3 1 2 1 3 3)" "T" "((3 1 2 1 3) (0 1 2 3 4 5))")
               ("'(3 1 2 1 3)" "(<= a b)" "((1 2 3) (1 3 2 0 4))"))
        for got = (%dialect-print :autocad-2022 (format nil "(list (vl-sort ~A '(lambda (a b) ~A)) (vl-sort-i ~A '(lambda (a b) ~A)))"
                                                        list function list function))
        do (is (string-equal value got) "~A GIVES ~A" list got)))
