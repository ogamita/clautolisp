;;;; syntax-error-tests.lisp -- READ and LOAD of a text that is no expression, FUNCALL, and an ATTRIB without its INSERT.
;;;; (probe-syntax-error-messages, probe-all-functions and probe-entmakex-of-complex, 2026-12-26)

(in-package #:clautolisp.autolisp-builtins-core.tests)

(in-suite autolisp-builtins-core-suite)

(defun %caught (dialect call)
  "What CALL gives under DIALECT, or the message of its error."
  (%dialect-print dialect (format nil "(progn (setq q (vl-catch-all-apply '(lambda () ~A))) (if (vl-catch-all-error-p q) (vl-catch-all-error-message q) q))" call)))

(test read-takes-the-first-expression
  (dolist (dialect '(:autocad-2022 :bricscad-v27))
    (is (string-equal "(list 1 2)" (%caught dialect "(read \"(list 1 2))\")")))
    (is (string-equal "a" (%caught dialect "(read \"a )\")")))
    (is (string-equal "(a . b)" (%caught dialect "(read \"(a . b) ( . \")")))))

(test syntax-errors-are-told-in-words
  (dolist (dialect '(:autocad-2022 :bricscad-v27))
    (loop for (text . words) in '(("(a b" "malformed list on input" "line 1, column 1, is not closed")
                                  (")" "extra right paren on input" "line 1, column 1")
                                  ("(a . )" "extra right paren on input" "column 6")
                                  ("(a . b c)" "extra cdrs in dotted pair on input")
                                  ("( . b)" "misplaced dot on input")
                                  ("(a \\\"b)" "malformed string on input" "column 4"))
          for message = (%caught dialect (format nil "(read ~A)" (format nil "\"~A\"" text)))
          do (dolist (word words) (is (search word message) "~A of ~A: ~A" word text message))
             (is (not (search "#S(" message)) "~A" message))))

(test load-stops-at-a-syntax-error
  ;; AutoCAD has evaluated what stands before it, BricsCAD nothing
  (uiop:with-temporary-file (:pathname file :type "lsp")
    (with-open-file (out file :direction :output :if-exists :supersede)
      (format out "(setq sx 1)~%(defun f (x)~%  (+ x 1)~%(setq sx 2)~%"))
    (let ((call (format nil "(progn (setq sx nil m (vl-catch-all-apply 'load (list ~S))) (list sx (vl-catch-all-error-message m)))" (%lisp-path file))))
      (loop for (dialect value) in '((:autocad-2022 "(1 ") (:bricscad-v27 "(NIL "))
            for result = (%dialect-print dialect call)
            do (is (eql 0 (search value result)) "~A: ~A" dialect result)
               ;; the form that is not closed is the one of line 2, although the end is where it is missed
               (dolist (word '("malformed list on input" "line 2, column 1, is not closed" "at line 5, column 1 of"))
                 (is (search word result) "~A" result))))))

(test funcall-of-bricscad
  (loop for (value source) in '(("1" "(funcall 'car '(1 2))") ("7" "(funcall '(lambda (x y) (+ x y)) 3 4)") ("ERR" "(funcall 'no-such-function 1)")
                                ("ERR" "(funcall nil 1)"))
        do (is (equal value (%dialect-print :bricscad-v27 source)) "~A" source))
  (is (null (values (%rules-run :strict "(type funcall)")))))

(test an-attribute-needs-its-insert
  (dolist (dialect '(:autocad-2022 :bricscad-v27))
    (is (string-equal "(nil nil)"
                      (%activex-print dialect "(list (entmake '((0 . \"ATTRIB\") (70 . 0) (2 . \"N\") (1 . \"v\") (10 0.0 0.0 0.0) (40 . 1.0))) (entlast))")))
    (is (string-equal "\"v\""
                      (%activex-print dialect "(entmake '((0 . \"BLOCK\") (2 . \"B\") (70 . 2) (10 0.0 0.0 0.0)))
                         (entmake '((0 . \"ATTDEF\") (3 . \"\") (70 . 0) (2 . \"N\") (1 . \"\") (10 0.0 0.0 0.0) (40 . 1.0)))
                         (entmake '((0 . \"ENDBLK\")))
                         (setq i (entmakex '((0 . \"INSERT\") (2 . \"B\") (10 0.0 0.0 0.0) (66 . 1))))
                         (entmake '((0 . \"ATTRIB\") (70 . 0) (2 . \"N\") (1 . \"v\") (10 0.0 0.0 0.0) (40 . 1.0)))
                         (entmake '((0 . \"SEQEND\"))) (cdr (assoc 1 (entget (entnext i))))")))))
