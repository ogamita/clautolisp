;;;; entity-data-tests.lisp -- DELEDATA, COPYEDATA, MOVEEDATA and -PSETUPIN (probe-more-commands-30.lsp and -31, 2026-12-27).

(in-package #:clautolisp.autolisp-builtins-core.tests)

(in-suite autolisp-builtins-core-suite)

(defparameter +entity-data+
  "(setvar \"CMDECHO\" 0) (foreach a '(\"APA\" \"APB\" \"APC\") (regapp a))
(defun ln (y x) (entmake (append (list '(0 . \"LINE\") (list 10 0.0 y 0.0) (list 11 5.0 y 0.0)) (if x (list (cons -3 x))))) (entlast))
(setq e1 (ln 0.0 '((\"APA\" (1000 . \"one\")) (\"APB\" (1070 . 5)))) e2 (ln 1.0 '((\"APA\" (1000 . \"two\")))) e3 (ln 2.0 nil) e4 (ln 3.0 '((\"APC\" (1000 . \"c\")))))
(defun data (l) (apply 'command l)
  (cons (logand 3 (getvar \"CMDACTIVE\")) (mapcar '(lambda (e) (apply 'strcat (mapcar '(lambda (g) (strcat (car g) \"=\" (vl-princ-to-string (cdadr g)) \" \")) (cdr (assoc -3 (entget e '(\"*\"))))))) (list e1 e2 e3 e4))))"
  "DATA runs a command and gives CMDACTIVE and the extended data of four lines.")

(defun %entity-data-gives (cases)
  (loop for (source value) in cases
        do (loop for dialect in '(:bricscad-v25 :bricscad-v27)
                 for result = (%dialect-print dialect (format nil "~A (data (list ~A))" +entity-data+ source))
                 do (is (equal value result) "~A under ~A: ~A, not ~A" source dialect result value))))

(test deledata-takes-the-data-of-an-application
  (%entity-data-gives
   '(("\"_.DELEDATA\" \"apa\" e1 e2 e3 \"\"" "(0 \"APB=5 \" \"\" \"\" \"APC=c \")")
     ("\"_.DELEDATA\" \"*\" e1 \"\"" "(0 \"\" \"APA=two \" \"\" \"APC=c \")")
     ;; an object is no name; RETURN and ? list the names; an unknown name is taken
     ("\"_.DELEDATA\" e1 \"\" \"APC\" e4 \"\"" "(0 \"APA=one APB=5 \" \"APA=two \" \"\" \"\")")
     ("\"_.DELEDATA\" \"\" e1 \"\"" "(0 \"APA=one APB=5 \" \"APA=two \" \"\" \"APC=c \")")
     ("\"_.DELEDATA\" \"NOTHERE\" \"\"" "(0 \"APA=one APB=5 \" \"APA=two \" \"\" \"APC=c \")"))))

(test copyedata-and-moveedata-give-the-data-of-an-object
  (%entity-data-gives
   '(("\"_.COPYEDATA\" \"APA\" e1 e3 e4 \"\"" "(0 \"APA=one APB=5 \" \"APA=two \" \"APA=one \" \"APC=c APA=one \")")
     ("\"_.COPYEDATA\" \"?\" \"*\" e1 e3 \"\"" "(0 \"APA=one APB=5 \" \"APA=two \" \"APA=one APB=5 \" \"APC=c \")")
     ;; an object without such data: the name is asked for again, by COPYEDATA only
     ("\"_.COPYEDATA\" \"APC\" e1 \"\"" "(1 \"APA=one APB=5 \" \"APA=two \" \"\" \"APC=c \")")
     ("\"_.MOVEEDATA\" \"APC\" e1" "(0 \"APA=one APB=5 \" \"APA=two \" \"\" \"APC=c \")")
     ("\"_.COPYEDATA\" \"APA\" \"\"" "(0 \"APA=one APB=5 \" \"APA=two \" \"\" \"APC=c \")")
     ("\"_.MOVEEDATA\" \"APA\" e1 e3 \"\"" "(0 \"APB=5 \" \"APA=two \" \"APA=one \" \"APC=c \")")
     ("\"_.MOVEEDATA\" \"*\" e1 e3 \"\"" "(0 \"\" \"APA=two \" \"APA=one APB=5 \" \"APC=c \")")
     ;; nothing to give them to
     ("\"_.MOVEEDATA\" \"APA\" e1 \"\"" "(0 \"APA=one APB=5 \" \"APA=two \" \"\" \"APC=c \")"))))

(test data-that-are-there-stop-bricscad-in-a-script
  (multiple-value-bind (value warnings)
      (%dialect-print :bricscad-v27 (format nil "~A (data (list \"_.COPYEDATA\" \"APA\" e1 e2 \"\"))" +entity-data+))
    (is (equal "(0 \"APA=one APB=5 \" \"APA=one \" \"\" \"APC=c \")" value))
    (is (search "[vendor-crash]" warnings))))

(test autocad-does-not-have-the-commands-for-entity-data
  (is (equal "(0 \"APA=one APB=5 \" \"APA=two \" \"\" \"APC=c \")"
             (%dialect-print :autocad-2022 (format nil "~A (data (list \"_.DELEDATA\" \"APA\" e1 \"\"))" +entity-data+)))))

(test psetupin-brings-page-setups-from-a-file
  (uiop:with-temporary-file (:pathname file :type "dxf")
    (let ((name (namestring file)))
      (flet ((setups (dialect answers)
               (%dialect-print
                dialect
                (format nil "(vl-load-com) (setvar \"CMDECHO\" 0) (setq doc (vla-get-activedocument (vlax-get-acad-object)) pcs (vla-get-plotconfigurations doc))
(defun ps (n m r / c) (vla-put-plotrotation (setq c (vla-add pcs n m)) r) c)
(setq made (list (ps \"PSA\" :vlax-true 1) (ps \"PSB\" :vlax-false 2) (ps \"PSC\" :vlax-false 0)) f ~S) (vla-saveas doc f ac2018_dxf)
(mapcar 'vla-delete made) (ps \"PSC\" :vlax-false 3) (apply 'command (append '(\"_.-PSETUPIN\") ~A))
(setq l nil) (vlax-for c pcs (setq l (cons (strcat (vla-get-name c) (itoa (vla-get-plotrotation c)) (if (= :vlax-true (vla-get-modeltype c)) \"M\" \"\")) l)))
(cons (logand 3 (getvar \"CMDACTIVE\")) (acad_strlsort l))" name answers))))
        (loop for (answers autocad bricscad)
                in '(("(list f \"PSA\")" "(0 \"PSA1M\" \"PSC3\")")
                     ("(list f \"NOTHERE\" \"?\" \"psb, PSA\")" "(0 \"PSA1M\" \"PSB2\" \"PSC3\")")
                     ("(list f \"*\" \"_Y\")" "(0 \"PSA1M\" \"PSB2\" \"PSC0\")")
                     ;; BricsCAD asks for names again after a No
                     ("(list f \"PSC\" \"_N\")" "(0 \"PSC3\")" "(1 \"PSC3\")")
                     ("(list f \"\")" "(0 \"PSC3\")")
                     ("(list (strcat f \"x\"))" "(0 \"PSC3\")"))
              do (loop for dialect in '(:autocad-2022 :bricscad-v25 :bricscad-v27)
                       for expected in (list autocad (or bricscad autocad) (or bricscad autocad))
                       for result = (setups dialect answers)
                       do (is (equal expected result) "~A under ~A: ~A, not ~A" answers dialect result expected)))))))

(test a-whole-drawing-is-written-without-its-page-setups
  ;; probe-page-setups.lsp
  (dolist (dialect '(:autocad-2022 :bricscad-v25 :bricscad-v27))
    (uiop:with-temporary-file (:pathname file :type "dxf")
      (is (equal "(\"PSC\" 1 0)"
                 (%dialect-print
                  dialect
                  (format nil "(vl-load-com) (setvar \"CMDECHO\" 0) (setq pcs (vla-get-plotconfigurations (vla-get-activedocument (vlax-get-acad-object))) f ~S)
(vla-add pcs \"PSC\" :vlax-false) (command \"_.-WBLOCK\" f \"_Y\" \"*\") (setq before (vla-get-name (vla-item pcs 0)))
(vla-delete (vla-item pcs 0)) (command \"_.-PSETUPIN\" f \"PSC\") (setq asks (logand 3 (getvar \"CMDACTIVE\"))) (if (/= 0 asks) (command \"\"))
(list before asks (vla-get-count pcs))" (namestring file))))
          "~A" dialect))))

(test the-scale-to-fit-is-one-to-one-where-nothing-is-fitted
  (dolist (dialect '(:autocad-2022 :bricscad-v25 :bricscad-v27))
    (is (equal "(17 0.5 0 1.0)"
               (%dialect-print
                dialect
                "(vl-load-com) (setq pc (vla-add (vla-get-plotconfigurations (vla-get-activedocument (vlax-get-acad-object))) \"PSL\" :vlax-false))
(defun ratio () (cdr (assoc 147 (entget (vlax-vla-object->ename pc)))))
(vla-put-standardscale pc 17) (setq r (list (vla-get-standardscale pc) (ratio))) (vla-put-standardscale pc 0)
(append r (list (vla-get-standardscale pc) (ratio)))"))
        "~A" dialect)))

(test sktolerance-is-a-real-from-zero-to-one-on-autocad
  (is (equal "(0.5 0.25 1.0 T T 1.0)"
             (%dialect-print
              :autocad-2022
              "(defun no (v) (vl-catch-all-error-p (vl-catch-all-apply 'setvar (list \"SKTOLERANCE\" v))))
(list (getvar \"SKTOLERANCE\") (setvar \"SKTOLERANCE\" 0.25) (progn (setvar \"SKTOLERANCE\" 1) (getvar \"SKTOLERANCE\")) (no 1.5) (no -0.1)
 (getvar \"SKTOLERANCE\"))"))))
