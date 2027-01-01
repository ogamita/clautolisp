;;;; Arguments out of range or of another type given to the methods of plot settings, of the summary information,
;;;; of dictionaries, of the draw order and of views: a part of the answers of AutoCAD 2022 and BricsCAD V25, 2027-01-01:
;;;; probe-odd-method-arguments-13.lsp and -14.lsp

(in-package #:clautolisp.autolisp-builtins-core.tests)

(in-suite autolisp-builtins-core-suite)

(test odd-arguments-of-custom-scales
  (let ((program "(defun oq-out (og-s) (if (vl-string-search \" -> \" og-s) (og-out og-s)))
(vl-load-com)
(defun oq-p (oqp-x / oqp-s) (cond ((null oqp-x) \"nil\") ((= 'REAL (type oqp-x)) (rtos oqp-x 2 4))
  ((= 'VARIANT (type oqp-x)) (setq oqp-s (vl-catch-all-apply 'vlax-variant-value (list oqp-x))) (if (vl-catch-all-error-p oqp-s) \"<variant>\" (strcat \"v\" (oq-p oqp-s))))
  ((= 'SAFEARRAY (type oqp-x)) (setq oqp-s (vl-catch-all-apply 'vlax-safearray->list (list oqp-x))) (if (vl-catch-all-error-p oqp-s) \"<empty>\" (oq-p oqp-s)))
  ((= 'VLA-OBJECT (type oqp-x)) (setq oqp-s (vl-catch-all-apply 'vla-get-objectname (list oqp-x))) (if (vl-catch-all-error-p oqp-s) \"<object>\" (strcat \"<\" oqp-s \">\")))
  ((= 'ENAME (type oqp-x)) \"<ename>\")
  ((= 'LIST (type oqp-x)) (setq oqp-s \"(\") (while (and oqp-x (listp oqp-x)) (setq oqp-s (strcat oqp-s (oq-p (car oqp-x)) \" \") oqp-x (cdr oqp-x)))
    (if oqp-x (strcat oqp-s \". \" (oq-p oqp-x) \")\") (strcat oqp-s \")\")))
  (T (vl-prin1-to-string oqp-x))))
(defun oq-try (oqt-form / oqt-r) (setq oqt-r (vl-catch-all-apply 'eval (list oqt-form))) (if (vl-catch-all-error-p oqt-r) \"E\" (oq-p oqt-r)))
(setvar \"CMDECHO\" 0) (setvar \"OSMODE\" 0) (setvar \"DIMZIN\" 0)
(setq oq-doc (vla-get-activedocument (vlax-get-acad-object)) oq-ms (vla-get-modelspace oq-doc) oq-n 0)
(defun oq-pt (oqa-x oqa-y oqa-z) (vlax-3d-point (list oqa-x oqa-y oqa-z)))
(defun oq-da (oqa-l) (vlax-safearray-fill (vlax-make-safearray vlax-vbdouble (cons 0 (1- (length oqa-l)))) oqa-l))
(defun oq-oa (oqa-l) (vlax-safearray-fill (vlax-make-safearray vlax-vbobject (cons 0 (1- (length oqa-l)))) oqa-l))
(defun oq-sq (oqa-x oqa-d / oqa-p) (setq oqa-p (vla-addlightweightpolyline oq-ms (oq-da (list oqa-x oqa-x (+ oqa-x oqa-d) oqa-x (+ oqa-x oqa-d) (+ oqa-x oqa-d) oqa-x (+ oqa-x oqa-d))))) (vla-put-closed oqa-p :vlax-true) oqa-p)
(setq oq-index (list -1 0 1 2 99 0.4 0.6 1.4 \"0\" \"1\" \"a\" \"\" nil T :vlax-true)
      oq-sgn (list -1 0 1 2 3 4 5 1.4 \"1\" \"a\" nil :vlax-true)
      oq-bool (list :vlax-true :vlax-false 1 0 -1 5 2.5 0.4 \"true\" \"a\" nil T)
      oq-point (list (oq-pt 7.0 8.0 9.0) (oq-pt 0.0 0.0 0.0) (oq-da '(1.0 2.0)) (oq-da '(1.0 2.0 3.0 4.0)) 5.0 \"a\" '(7.0 8.0 9.0) nil)
      oq-num (list 5 0 -1 -1.5 0.0 2.5 \"3\" \"a\" nil :vlax-true))
(defun oq-run (oqr-make oqr-method oqr-args oqr-place oqr-values oqr-look / oqr-v oqr-a oqr-r oqr-i)
  (foreach oqr-v oqr-values
    (setq oq-made nil oqr-r (vl-catch-all-apply 'eval (list oqr-make)))
    (if (vl-catch-all-error-p oqr-r) (oq-out (strcat \"not made: \" oqr-method))
      (progn
        (setq oqr-i -1 oqr-a (mapcar '(lambda (oqr-x) (setq oqr-i (1+ oqr-i)) (if (= oqr-i oqr-place) oqr-v (eval oqr-x))) oqr-args)
              oqr-r (vl-catch-all-apply 'vlax-invoke-method (cons oq-o (cons oqr-method oqr-a))))
        (oq-out (strcat (itoa (setq oq-n (1+ oq-n))) \" \" oqr-method \" \" (itoa oqr-place) \" \" (oq-p oqr-v) \" -> \" (if (vl-catch-all-error-p oqr-r) \"E\" (oq-p oqr-r)) \" : \" (oq-try oqr-look)))))
    (foreach oqr-x (append oq-made (if (= \"AddRegion\" oqr-method) nil (list oq-o))) (vl-catch-all-apply 'vla-delete (list oqr-x)))))
(defun oq-get (oqg-m oqg-a / oqg-r) (setq oqg-r (vl-catch-all-apply 'vlax-invoke-method (cons oq-o (cons oqg-m oqg-a)))) (if (vl-catch-all-error-p oqg-r) \"E\" oqg-r))
(setq oq-text (list \"abc\" \"\" 5 2.5 nil T :vlax-true)
      oq-place (list -1 0 1 2 99 0.4 0.6 1.4 \"0\" \"1\" \"a\" nil :vlax-true)
      oq-pair (list (oq-da '(1.0 2.0)) (oq-da '(1.0 2.0 3.0)) (oq-da '(5.0)) 5.0 \"a\" '(1.0 2.0) nil))
(defun oq-list (oql-a) (oq-p (if (= 'VARIANT (type oql-a)) (vl-catch-all-apply 'vlax-safearray->list (list (vlax-variant-value oql-a))) oql-a)))
(setq oq-configs (vla-get-plotconfigurations oq-doc)
      oq-config '(setq oq-o (vla-add oq-configs (strcat \"OQ\" (itoa oq-n)) :vlax-true)))
(setq oq-scale '(progn (oq-get \"GetCustomScale\" '(oq-a oq-b)) (list oq-a oq-b (vla-get-usestandardscale oq-o)))
      oq-window '(progn (oq-get \"GetWindowToPlot\" '(oq-a oq-b)) (list (oq-list oq-a) (oq-list oq-b))))
(oq-run oq-config \"SetCustomScale\" '(2.0 3.0) 0 oq-num oq-scale)
(oq-run oq-config \"SetCustomScale\" '(2.0 3.0) 1 oq-num oq-scale)"))
    (%more-group-values-give :autocad-2022 program "\"1 SetCustomScale 0 5 -> nil : (5.0000 3.0000 :vlax-false )\"
\"6 SetCustomScale 0 2.5000 -> nil : (2.5000 3.0000 :vlax-false )\"
\"7 SetCustomScale 0 \\\"3\\\" -> nil : (3.0000 3.0000 :vlax-false )\"
\"11 SetCustomScale 1 5 -> nil : (2.0000 5.0000 :vlax-false )\"
\"16 SetCustomScale 1 2.5000 -> nil : (2.0000 2.5000 :vlax-false )\"
\"17 SetCustomScale 1 \\\"3\\\" -> nil : (2.0000 3.0000 :vlax-false )\"")
    (%more-group-values-give :bricscad-v25 program "\"1 SetCustomScale 0 5 -> nil : (5.0000 3.0000 :VLAX-FALSE )\" \"2 SetCustomScale 0 0 -> nil : (1.0000 1.0000 :VLAX-TRUE )\"
\"3 SetCustomScale 0 -1 -> nil : (1.0000 1.0000 :VLAX-TRUE )\"
\"4 SetCustomScale 0 -1.5000 -> nil : (1.0000 1.0000 :VLAX-TRUE )\"
\"5 SetCustomScale 0 0.0000 -> nil : (1.0000 1.0000 :VLAX-TRUE )\"
\"6 SetCustomScale 0 2.5000 -> nil : (2.5000 3.0000 :VLAX-FALSE )\"
\"7 SetCustomScale 0 \\\"3\\\" -> nil : (3.0000 3.0000 :VLAX-FALSE )\"
\"8 SetCustomScale 0 \\\"a\\\" -> E : (1.0000 1.0000 :VLAX-TRUE )\"
\"9 SetCustomScale 0 nil -> E : (1.0000 1.0000 :VLAX-TRUE )\"
\"10 SetCustomScale 0 :VLAX-TRUE -> nil : (1.0000 1.0000 :VLAX-TRUE )\"
\"11 SetCustomScale 1 5 -> nil : (2.0000 5.0000 :VLAX-FALSE )\" \"12 SetCustomScale 1 0 -> nil : (1.0000 1.0000 :VLAX-TRUE )\"
\"13 SetCustomScale 1 -1 -> nil : (1.0000 1.0000 :VLAX-TRUE )\"
\"14 SetCustomScale 1 -1.5000 -> nil : (1.0000 1.0000 :VLAX-TRUE )\"
\"15 SetCustomScale 1 0.0000 -> nil : (1.0000 1.0000 :VLAX-TRUE )\"
\"16 SetCustomScale 1 2.5000 -> nil : (2.0000 2.5000 :VLAX-FALSE )\"
\"17 SetCustomScale 1 \\\"3\\\" -> nil : (2.0000 3.0000 :VLAX-FALSE )\"
\"18 SetCustomScale 1 \\\"a\\\" -> E : (1.0000 1.0000 :VLAX-TRUE )\"
\"19 SetCustomScale 1 nil -> E : (1.0000 1.0000 :VLAX-TRUE )\"
\"20 SetCustomScale 1 :VLAX-TRUE -> nil : (1.0000 1.0000 :VLAX-TRUE )\"")))

(test odd-arguments-of-properties-and-dictionaries
  (let ((program "(defun oq-out (og-s) (if (vl-string-search \" -> \" og-s) (og-out og-s)))
(vl-load-com)
(defun oq-p (oqp-x / oqp-s) (cond ((null oqp-x) \"nil\") ((= 'REAL (type oqp-x)) (rtos oqp-x 2 4))
  ((= 'VARIANT (type oqp-x)) (setq oqp-s (vl-catch-all-apply 'vlax-variant-value (list oqp-x))) (if (vl-catch-all-error-p oqp-s) \"<variant>\" (strcat \"v\" (oq-p oqp-s))))
  ((= 'SAFEARRAY (type oqp-x)) (setq oqp-s (vl-catch-all-apply 'vlax-safearray->list (list oqp-x))) (if (vl-catch-all-error-p oqp-s) \"<empty>\" (oq-p oqp-s)))
  ((= 'VLA-OBJECT (type oqp-x)) (setq oqp-s (vl-catch-all-apply 'vla-get-objectname (list oqp-x))) (if (vl-catch-all-error-p oqp-s) \"<object>\" (strcat \"<\" oqp-s \">\")))
  ((= 'ENAME (type oqp-x)) \"<ename>\")
  ((= 'LIST (type oqp-x)) (setq oqp-s \"(\") (while (and oqp-x (listp oqp-x)) (setq oqp-s (strcat oqp-s (oq-p (car oqp-x)) \" \") oqp-x (cdr oqp-x)))
    (if oqp-x (strcat oqp-s \". \" (oq-p oqp-x) \")\") (strcat oqp-s \")\")))
  (T (vl-prin1-to-string oqp-x))))
(defun oq-try (oqt-form / oqt-r) (setq oqt-r (vl-catch-all-apply 'eval (list oqt-form))) (if (vl-catch-all-error-p oqt-r) \"E\" (oq-p oqt-r)))
(setvar \"CMDECHO\" 0) (setvar \"OSMODE\" 0) (setvar \"DIMZIN\" 0)
(setq oq-doc (vla-get-activedocument (vlax-get-acad-object)) oq-ms (vla-get-modelspace oq-doc) oq-n 0)
(defun oq-pt (oqa-x oqa-y oqa-z) (vlax-3d-point (list oqa-x oqa-y oqa-z)))
(defun oq-da (oqa-l) (vlax-safearray-fill (vlax-make-safearray vlax-vbdouble (cons 0 (1- (length oqa-l)))) oqa-l))
(defun oq-oa (oqa-l) (vlax-safearray-fill (vlax-make-safearray vlax-vbobject (cons 0 (1- (length oqa-l)))) oqa-l))
(defun oq-sq (oqa-x oqa-d / oqa-p) (setq oqa-p (vla-addlightweightpolyline oq-ms (oq-da (list oqa-x oqa-x (+ oqa-x oqa-d) oqa-x (+ oqa-x oqa-d) (+ oqa-x oqa-d) oqa-x (+ oqa-x oqa-d))))) (vla-put-closed oqa-p :vlax-true) oqa-p)
(setq oq-index (list -1 0 1 2 99 0.4 0.6 1.4 \"0\" \"1\" \"a\" \"\" nil T :vlax-true)
      oq-sgn (list -1 0 1 2 3 4 5 1.4 \"1\" \"a\" nil :vlax-true)
      oq-bool (list :vlax-true :vlax-false 1 0 -1 5 2.5 0.4 \"true\" \"a\" nil T)
      oq-point (list (oq-pt 7.0 8.0 9.0) (oq-pt 0.0 0.0 0.0) (oq-da '(1.0 2.0)) (oq-da '(1.0 2.0 3.0 4.0)) 5.0 \"a\" '(7.0 8.0 9.0) nil)
      oq-num (list 5 0 -1 -1.5 0.0 2.5 \"3\" \"a\" nil :vlax-true))
(defun oq-run (oqr-make oqr-method oqr-args oqr-place oqr-values oqr-look / oqr-v oqr-a oqr-r oqr-i)
  (foreach oqr-v oqr-values
    (setq oq-made nil oqr-r (vl-catch-all-apply 'eval (list oqr-make)))
    (if (vl-catch-all-error-p oqr-r) (oq-out (strcat \"not made: \" oqr-method))
      (progn
        (setq oqr-i -1 oqr-a (mapcar '(lambda (oqr-x) (setq oqr-i (1+ oqr-i)) (if (= oqr-i oqr-place) oqr-v (eval oqr-x))) oqr-args)
              oqr-r (vl-catch-all-apply 'vlax-invoke-method (cons oq-o (cons oqr-method oqr-a))))
        (oq-out (strcat (itoa (setq oq-n (1+ oq-n))) \" \" oqr-method \" \" (itoa oqr-place) \" \" (oq-p oqr-v) \" -> \" (if (vl-catch-all-error-p oqr-r) \"E\" (oq-p oqr-r)) \" : \" (oq-try oqr-look)))))
    (foreach oqr-x (append oq-made (if (= \"AddRegion\" oqr-method) nil (list oq-o))) (vl-catch-all-apply 'vla-delete (list oqr-x)))))
(defun oq-get (oqg-m oqg-a / oqg-r) (setq oqg-r (vl-catch-all-apply 'vlax-invoke-method (cons oq-o (cons oqg-m oqg-a)))) (if (vl-catch-all-error-p oqg-r) \"E\" oqg-r))
(setq oq-text (list \"abc\" \"\" 5 2.5 nil T :vlax-true)
      oq-place (list -1 0 1 2 99 0.4 0.6 1.4 \"0\" \"1\" \"a\" nil :vlax-true)
      oq-pair (list (oq-da '(1.0 2.0)) (oq-da '(1.0 2.0 3.0)) (oq-da '(5.0)) 5.0 \"a\" '(1.0 2.0) nil))
(defun oq-list (oql-a) (oq-p (if (= 'VARIANT (type oql-a)) (vl-catch-all-apply 'vlax-safearray->list (list (vlax-variant-value oql-a))) oql-a)))
(setq oq-configs (vla-get-plotconfigurations oq-doc)
      oq-config '(setq oq-o (vla-add oq-configs (strcat \"OQ\" (itoa oq-n)) :vlax-true)))
(setq oq-scale '(progn (oq-get \"GetCustomScale\" '(oq-a oq-b)) (list oq-a oq-b (vla-get-usestandardscale oq-o)))
      oq-window '(progn (oq-get \"GetWindowToPlot\" '(oq-a oq-b)) (list (oq-list oq-a) (oq-list oq-b))))
(oq-run oq-config \"GetLocaleMediaName\" '(\"x\") 0 oq-text nil)
(setq oq-info '(progn (setq oq-o (vla-get-summaryinfo oq-doc)) (repeat (vla-numcustominfo oq-o) (vla-removecustombyindex oq-o 0))
                      (vla-addcustominfo oq-o \"One\" \"first\") (vla-addcustominfo oq-o \"Two\" \"second\"))
      oq-all '(progn (setq oq-l nil oq-i 0) (repeat (vla-numcustominfo oq-o) (oq-get \"GetCustomByIndex\" (list oq-i 'oq-a 'oq-b)) (setq oq-l (cons (list oq-a oq-b) oq-l) oq-i (1+ oq-i))) (reverse oq-l))
      oq-what '(list oq-a oq-b))
(oq-run oq-info \"AddCustomInfo\" '(\"Three\" \"third\") 0 (append oq-text (list \"One\" \"one\" \"a b\" \" x\")) oq-all)
(oq-run oq-info \"AddCustomInfo\" '(\"Three\" \"third\") 1 oq-text oq-all)
(foreach oq-v (append oq-text (list \"One\" \"one\" \"ONE \")) (setq oq-a nil oq-b nil) (oq-run oq-info \"GetCustomByKey\" '(\"One\" 'oq-a) 0 (list oq-v) 'oq-a))
(oq-run oq-info \"SetCustomByIndex\" '(0 \"K\" \"v\") 1 (append oq-text (list \"Two\" \"One\")) oq-all)
(oq-run oq-info \"SetCustomByIndex\" '(0 \"K\" \"v\") 2 oq-text oq-all)
(oq-run oq-info \"SetCustomByKey\" '(\"One\" \"v\") 0 (append oq-text (list \"one\")) oq-all)
(oq-run oq-info \"SetCustomByKey\" '(\"One\" \"v\") 1 oq-text oq-all)
(oq-run oq-info \"RemoveCustomByKey\" '(\"One\") 0 (append oq-text (list \"one\")) oq-all)
(foreach oq-q '(vla-put-author vla-put-title vla-put-revisionnumber)
  (foreach oq-v (list \"abc\" \"\" 5 2.5 nil :vlax-true)
    (setq oq-o (vla-get-summaryinfo oq-doc) oq-r (vl-catch-all-apply 'eval (list (list oq-q 'oq-o 'oq-v))))
    (oq-out (strcat (itoa (setq oq-n (1+ oq-n))) \" \" (vl-symbol-name oq-q) \" \" (oq-p oq-v) \" -> \" (if (vl-catch-all-error-p oq-r) \"E\" (oq-p oq-r)) \" : \"
      (oq-try (list (read (strcat \"vla-get\" (substr (vl-symbol-name oq-q) 8))) 'oq-o))))))
(foreach oq-q '(vla-put-author vla-put-title vla-put-revisionnumber) (oq-try (list oq-q 'oq-o \"\")))
(setq oq-dict '(progn (setq oq-o (vla-add (vla-get-dictionaries oq-doc) (strcat \"OQD\" (itoa oq-n))) oq-x (vla-addxrecord oq-o \"X1\") oq-y (vla-addxrecord oq-o \"X2\")))
      oq-keys '(mapcar 'cdr (vl-remove-if-not '(lambda (oq-g) (= 3 (car oq-g))) (entget (vlax-vla-object->ename oq-o)))))
(foreach oq-m '(\"GetObject\" \"Remove\") (oq-run oq-dict oq-m '(\"X1\") 0 (append oq-text (list \"x1\" \"X1\")) oq-keys))
(oq-run oq-dict \"Rename\" '(\"X1\" \"N\") 0 oq-text oq-keys)
(oq-run oq-dict \"Rename\" '(\"X1\" \"N\") 1 (append oq-text (list \"X2\" \"X1\" \"x1\")) oq-keys)
(oq-run oq-dict \"Item\" '(0) 0 oq-place nil)
(oq-run oq-dict \"AddXRecord\" '(\"N\") 0 (append oq-text (list \"X1\")) oq-keys)
(setq oq-view '(setq oq-o (vla-add (vla-get-views oq-doc) (strcat \"OQV\" (itoa oq-n)))))
(foreach oq-q '(\"Height\" \"Width\")
  (foreach oq-v oq-num (oq-try oq-view) (setq oq-r (vl-catch-all-apply 'vlax-put-property (list oq-o oq-q oq-v)))
    (oq-out (strcat (itoa (setq oq-n (1+ oq-n))) \" view \" oq-q \" \" (oq-p oq-v) \" -> \" (if (vl-catch-all-error-p oq-r) \"E\" (oq-p oq-r)) \" : \" (oq-try '(vlax-get-property oq-o oq-q)))) (oq-try '(vla-delete oq-o))))
(foreach oq-q '(\"Center\" \"Direction\" \"Target\")
  (foreach oq-v (append oq-point (list (oq-da '(0.0 0.0)))) (oq-try oq-view) (setq oq-r (vl-catch-all-apply 'vlax-put-property (list oq-o oq-q oq-v)))
    (oq-out (strcat (itoa (setq oq-n (1+ oq-n))) \" view \" oq-q \" \" (oq-p oq-v) \" -> \" (if (vl-catch-all-error-p oq-r) \"E\" (oq-p oq-r)) \" : \" (oq-try '(vlax-get-property oq-o oq-q)))) (oq-try '(vla-delete oq-o))))
(oq-try '(progn (setq oq-o (vla-get-summaryinfo oq-doc)) (repeat (vla-numcustominfo oq-o) (vla-removecustombyindex oq-o 0))))
(setq oq-sort '(progn (setq oq-o (vla-addobject (vla-getextensiondictionary oq-ms) \"ACAD_SORTENTS\" \"AcDbSortentsTable\") oq-l1 (vla-addline oq-ms (oq-pt 0.0 0.0 0.0) (oq-pt 1.0 0.0 0.0)) oq-l2 (vla-addline oq-ms (oq-pt 0.0 1.0 0.0) (oq-pt 1.0 1.0 0.0))
                            oq-made (list oq-l1 oq-l2)))
      oq-objects (list 5 nil \"a\" '(1)))
(foreach oq-m '(\"MoveToBottom\" \"MoveToTop\") (oq-run oq-sort oq-m '((oq-oa (list oq-l1))) 0 oq-objects nil))
(foreach oq-m '(\"MoveAbove\" \"MoveBelow\") (oq-run oq-sort oq-m '((oq-oa (list oq-l1)) oq-l2) 0 oq-objects nil) (oq-run oq-sort oq-m '((oq-oa (list oq-l1)) oq-l2) 1 oq-objects nil))
(foreach oq-k '(0 1) (oq-run oq-sort \"SwapOrder\" '(oq-l1 oq-l2) oq-k oq-objects nil))
(oq-run oq-info \"RemoveCustomByIndex\" '(0) 0 (list 0 1 1.4 0.4 0.6 \"0\" \"1\" nil \"a\" 2 99) oq-all)
(oq-run oq-info \"SetCustomByIndex\" '(0 \"K\" \"v\") 0 (list 0 1 1.4 0.4 0.6 \"0\" \"1\" nil \"a\" 2 99) oq-all)
(oq-run oq-config \"SetWindowToPlot\" '((oq-da '(1.0 2.0)) (oq-da '(30.0 40.0))) 0 (list (oq-da '(1.0 2.0 3.0)) (oq-da '(5.0)) '(1.0 2.0) nil) oq-window)
(oq-run oq-config \"SetWindowToPlot\" '((oq-da '(1.0 2.0)) (oq-da '(30.0 40.0))) 1 (list (oq-da '(1.0 2.0 3.0)) (oq-da '(5.0)) '(1.0 2.0) nil) oq-window)
(foreach oq-v (list 0 1 1.4 0.4 0.6 \"0\" \"1\" nil \"a\" 2 99) (setq oq-a nil oq-b nil) (oq-run oq-info \"GetCustomByIndex\" '(0 'oq-a 'oq-b) 0 (list oq-v) oq-what))"))
    (%more-group-values-give :autocad-2022 program "\"2 GetLocaleMediaName 0 \\\"\\\" -> E : nil\" \"4 GetLocaleMediaName 0 2.5000 -> E : nil\"
\"6 GetLocaleMediaName 0 T -> E : nil\"
\"8 AddCustomInfo 0 \\\"abc\\\" -> nil : ((\\\"One\\\" \\\"first\\\" ) (\\\"Two\\\" \\\"second\\\" ) (\\\"abc\\\" \\\"third\\\" ) )\"
\"10 AddCustomInfo 0 5 -> nil : ((\\\"One\\\" \\\"first\\\" ) (\\\"Two\\\" \\\"second\\\" ) (\\\"5\\\" \\\"third\\\" ) )\"
\"13 AddCustomInfo 0 T -> nil : ((\\\"One\\\" \\\"first\\\" ) (\\\"Two\\\" \\\"second\\\" ) (\\\"-1\\\" \\\"third\\\" ) )\"
\"17 AddCustomInfo 0 \\\"a b\\\" -> nil : ((\\\"One\\\" \\\"first\\\" ) (\\\"Two\\\" \\\"second\\\" ) (\\\"a b\\\" \\\"third\\\" ) )\"
\"19 AddCustomInfo 1 \\\"abc\\\" -> nil : ((\\\"One\\\" \\\"first\\\" ) (\\\"Two\\\" \\\"second\\\" ) (\\\"Three\\\" \\\"abc\\\" ) )\"
\"21 AddCustomInfo 1 5 -> nil : ((\\\"One\\\" \\\"first\\\" ) (\\\"Two\\\" \\\"second\\\" ) (\\\"Three\\\" \\\"5\\\" ) )\"
\"24 AddCustomInfo 1 T -> nil : ((\\\"One\\\" \\\"first\\\" ) (\\\"Two\\\" \\\"second\\\" ) (\\\"Three\\\" \\\"-1\\\" ) )\"
\"26 GetCustomByKey 0 \\\"abc\\\" -> E : nil\" \"28 GetCustomByKey 0 5 -> E : nil\" \"30 GetCustomByKey 0 nil -> E : nil\"
\"32 GetCustomByKey 0 :vlax-true -> E : nil\"
\"36 SetCustomByIndex 1 \\\"abc\\\" -> nil : ((\\\"abc\\\" \\\"v\\\" ) (\\\"Two\\\" \\\"second\\\" ) )\"
\"38 SetCustomByIndex 1 5 -> nil : ((\\\"5\\\" \\\"v\\\" ) (\\\"Two\\\" \\\"second\\\" ) )\"
\"41 SetCustomByIndex 1 T -> nil : ((\\\"-1\\\" \\\"v\\\" ) (\\\"Two\\\" \\\"second\\\" ) )\"
\"43 SetCustomByIndex 1 \\\"Two\\\" -> nil : ((\\\"Two\\\" \\\"v\\\" ) (\\\"Two\\\" \\\"second\\\" ) )\"
\"45 SetCustomByIndex 2 \\\"abc\\\" -> nil : ((\\\"K\\\" \\\"abc\\\" ) (\\\"Two\\\" \\\"second\\\" ) )\"
\"47 SetCustomByIndex 2 5 -> nil : ((\\\"K\\\" \\\"5\\\" ) (\\\"Two\\\" \\\"second\\\" ) )\"
\"50 SetCustomByIndex 2 T -> nil : ((\\\"K\\\" \\\"-1\\\" ) (\\\"Two\\\" \\\"second\\\" ) )\"
\"52 SetCustomByKey 0 \\\"abc\\\" -> E : ((\\\"One\\\" \\\"first\\\" ) (\\\"Two\\\" \\\"second\\\" ) )\"
\"54 SetCustomByKey 0 5 -> E : ((\\\"One\\\" \\\"first\\\" ) (\\\"Two\\\" \\\"second\\\" ) )\"
\"56 SetCustomByKey 0 nil -> E : ((\\\"One\\\" \\\"first\\\" ) (\\\"Two\\\" \\\"second\\\" ) )\"
\"58 SetCustomByKey 0 :vlax-true -> E : ((\\\"One\\\" \\\"first\\\" ) (\\\"Two\\\" \\\"second\\\" ) )\"
\"60 SetCustomByKey 1 \\\"abc\\\" -> nil : ((\\\"One\\\" \\\"abc\\\" ) (\\\"Two\\\" \\\"second\\\" ) )\"
\"62 SetCustomByKey 1 5 -> nil : ((\\\"One\\\" \\\"5\\\" ) (\\\"Two\\\" \\\"second\\\" ) )\"
\"65 SetCustomByKey 1 T -> nil : ((\\\"One\\\" \\\"-1\\\" ) (\\\"Two\\\" \\\"second\\\" ) )\"
\"67 RemoveCustomByKey 0 \\\"abc\\\" -> E : ((\\\"One\\\" \\\"first\\\" ) (\\\"Two\\\" \\\"second\\\" ) )\"
\"69 RemoveCustomByKey 0 5 -> E : ((\\\"One\\\" \\\"first\\\" ) (\\\"Two\\\" \\\"second\\\" ) )\"
\"71 RemoveCustomByKey 0 nil -> E : ((\\\"One\\\" \\\"first\\\" ) (\\\"Two\\\" \\\"second\\\" ) )\"
\"73 RemoveCustomByKey 0 :vlax-true -> E : ((\\\"One\\\" \\\"first\\\" ) (\\\"Two\\\" \\\"second\\\" ) )\"
\"75 vla-put-Author \\\"abc\\\" -> nil : \\\"abc\\\"\" \"77 vla-put-Author 5 -> nil : \\\"5\\\"\"
\"81 vla-put-Title \\\"abc\\\" -> nil : \\\"abc\\\"\" \"83 vla-put-Title 5 -> nil : \\\"5\\\"\"
\"87 vla-put-RevisionNumber \\\"abc\\\" -> nil : \\\"abc\\\"\" \"89 vla-put-RevisionNumber 5 -> nil : \\\"5\\\"\"
\"93 GetObject 0 \\\"abc\\\" -> E : (\\\"X1\\\" \\\"X2\\\" )\" \"95 GetObject 0 5 -> E : (\\\"X1\\\" \\\"X2\\\" )\"
\"97 GetObject 0 nil -> E : (\\\"X1\\\" \\\"X2\\\" )\" \"99 GetObject 0 :vlax-true -> E : (\\\"X1\\\" \\\"X2\\\" )\"
\"103 Remove 0 \\\"\\\" -> E : (\\\"X1\\\" \\\"X2\\\" )\" \"105 Remove 0 2.5000 -> E : (\\\"X1\\\" \\\"X2\\\" )\"
\"107 Remove 0 T -> E : (\\\"X1\\\" \\\"X2\\\" )\" \"111 Rename 0 \\\"abc\\\" -> E : (\\\"X1\\\" \\\"X2\\\" )\"
\"113 Rename 0 5 -> E : (\\\"X1\\\" \\\"X2\\\" )\" \"115 Rename 0 nil -> E : (\\\"X1\\\" \\\"X2\\\" )\"
\"117 Rename 0 :vlax-true -> E : (\\\"X1\\\" \\\"X2\\\" )\" \"119 Rename 1 \\\"\\\" -> E : (\\\"X1\\\" \\\"X2\\\" )\"
\"122 Rename 1 nil -> E : (\\\"X1\\\" \\\"X2\\\" )\" \"124 Rename 1 :vlax-true -> nil : (\\\"-1\\\" \\\"X2\\\" )\"
\"128 Item 0 -1 -> E : nil\" \"130 Item 0 1 -> <AcDbXrecord> : nil\" \"132 Item 0 99 -> E : nil\"
\"134 Item 0 0.6000 -> <AcDbXrecord> : nil\" \"136 Item 0 \\\"0\\\" -> E : nil\" \"138 Item 0 \\\"a\\\" -> E : nil\"
\"140 Item 0 :vlax-true -> E : nil\" \"142 AddXRecord 0 \\\"\\\" -> E : (\\\"X1\\\" \\\"X2\\\" )\"
\"145 AddXRecord 0 nil -> E : (\\\"X1\\\" \\\"X2\\\" )\"
\"147 AddXRecord 0 :vlax-true -> <AcDbXrecord> : (\\\"-1\\\" \\\"X1\\\" \\\"X2\\\" )\" \"149 view Height 5 -> nil : 5.0000\"
\"151 view Height -1 -> nil : -1.0000\" \"153 view Height 0.0000 -> nil : 0.0000\"
\"155 view Height \\\"3\\\" -> nil : 3.0000\" \"159 view Width 5 -> nil : 5.0000\" \"161 view Width -1 -> nil : -1.0000\"
\"163 view Width 0.0000 -> nil : 0.0000\" \"165 view Width \\\"3\\\" -> nil : 3.0000\"
\"171 view Center (1.0000 2.0000 ) -> nil : v(1.0000 2.0000 )\"
\"178 view Direction v(7.0000 8.0000 9.0000 ) -> nil : v(7.0000 8.0000 9.0000 )\"
\"187 view Target v(7.0000 8.0000 9.0000 ) -> nil : v(7.0000 8.0000 9.0000 )\" \"196 MoveToBottom 0 5 -> E : nil\"
\"198 MoveToBottom 0 \\\"a\\\" -> E : nil\" \"200 MoveToTop 0 5 -> E : nil\" \"202 MoveToTop 0 \\\"a\\\" -> E : nil\"
\"204 MoveAbove 0 5 -> E : nil\" \"206 MoveAbove 0 \\\"a\\\" -> E : nil\" \"208 MoveAbove 1 5 -> E : nil\"
\"210 MoveAbove 1 \\\"a\\\" -> E : nil\" \"212 MoveBelow 0 5 -> E : nil\" \"214 MoveBelow 0 \\\"a\\\" -> E : nil\"
\"216 MoveBelow 1 5 -> E : nil\" \"218 MoveBelow 1 \\\"a\\\" -> E : nil\" \"220 SwapOrder 0 5 -> E : nil\"
\"222 SwapOrder 0 \\\"a\\\" -> E : nil\" \"224 SwapOrder 1 5 -> E : nil\" \"226 SwapOrder 1 \\\"a\\\" -> E : nil\"
\"228 RemoveCustomByIndex 0 0 -> nil : ((\\\"Two\\\" \\\"second\\\" ) )\"
\"230 RemoveCustomByIndex 0 1.4000 -> nil : ((\\\"One\\\" \\\"first\\\" ) )\"
\"232 RemoveCustomByIndex 0 0.6000 -> nil : ((\\\"One\\\" \\\"first\\\" ) )\"
\"234 RemoveCustomByIndex 0 \\\"1\\\" -> nil : ((\\\"One\\\" \\\"first\\\" ) )\"
\"236 RemoveCustomByIndex 0 \\\"a\\\" -> E : ((\\\"One\\\" \\\"first\\\" ) (\\\"Two\\\" \\\"second\\\" ) )\"
\"238 RemoveCustomByIndex 0 99 -> E : ((\\\"One\\\" \\\"first\\\" ) (\\\"Two\\\" \\\"second\\\" ) )\"
\"240 SetCustomByIndex 0 1 -> nil : ((\\\"One\\\" \\\"first\\\" ) (\\\"K\\\" \\\"v\\\" ) )\"
\"242 SetCustomByIndex 0 0.4000 -> nil : ((\\\"K\\\" \\\"v\\\" ) (\\\"Two\\\" \\\"second\\\" ) )\"
\"244 SetCustomByIndex 0 \\\"0\\\" -> nil : ((\\\"K\\\" \\\"v\\\" ) (\\\"Two\\\" \\\"second\\\" ) )\"
\"246 SetCustomByIndex 0 nil -> E : ((\\\"One\\\" \\\"first\\\" ) (\\\"Two\\\" \\\"second\\\" ) )\"
\"248 SetCustomByIndex 0 2 -> E : ((\\\"One\\\" \\\"first\\\" ) (\\\"Two\\\" \\\"second\\\" ) )\"
\"250 SetWindowToPlot 0 (1.0000 2.0000 3.0000 ) -> E : (\\\"(0.0000 0.0000 )\\\" \\\"(0.0000 0.0000 )\\\" )\"
\"252 SetWindowToPlot 0 (1.0000 2.0000 ) -> E : (\\\"(0.0000 0.0000 )\\\" \\\"(0.0000 0.0000 )\\\" )\"
\"254 SetWindowToPlot 1 (1.0000 2.0000 3.0000 ) -> E : (\\\"(0.0000 0.0000 )\\\" \\\"(0.0000 0.0000 )\\\" )\"
\"256 SetWindowToPlot 1 (1.0000 2.0000 ) -> E : (\\\"(0.0000 0.0000 )\\\" \\\"(0.0000 0.0000 )\\\" )\"
\"258 GetCustomByIndex 0 0 -> nil : (\\\"One\\\" \\\"first\\\" )\"
\"260 GetCustomByIndex 0 1.4000 -> nil : (\\\"Two\\\" \\\"second\\\" )\"
\"262 GetCustomByIndex 0 0.6000 -> nil : (\\\"Two\\\" \\\"second\\\" )\"
\"264 GetCustomByIndex 0 \\\"1\\\" -> nil : (\\\"Two\\\" \\\"second\\\" )\"
\"266 GetCustomByIndex 0 \\\"a\\\" -> E : (nil nil )\" \"268 GetCustomByIndex 0 99 -> E : (nil nil )\"")
    (%more-group-values-give :bricscad-v25 program "\"2 GetLocaleMediaName 0 \\\"\\\" -> \\\"\\\" : nil\" \"4 GetLocaleMediaName 0 2.5000 -> \\\"\\\" : nil\"
\"6 GetLocaleMediaName 0 T -> \\\"\\\" : nil\"
\"8 AddCustomInfo 0 \\\"abc\\\" -> nil : ((\\\"One\\\" \\\"first\\\" ) (\\\"Two\\\" \\\"second\\\" ) (\\\"abc\\\" \\\"third\\\" ) )\"
\"10 AddCustomInfo 0 5 -> nil : ((\\\"One\\\" \\\"first\\\" ) (\\\"Two\\\" \\\"second\\\" ) (\\\"5\\\" \\\"third\\\" ) )\"
\"13 AddCustomInfo 0 T -> nil : ((\\\"One\\\" \\\"first\\\" ) (\\\"Two\\\" \\\"second\\\" ) (\\\"True\\\" \\\"third\\\" ) )\"
\"17 AddCustomInfo 0 \\\"a b\\\" -> nil : ((\\\"One\\\" \\\"first\\\" ) (\\\"Two\\\" \\\"second\\\" ) (\\\"a b\\\" \\\"third\\\" ) )\"
\"19 AddCustomInfo 1 \\\"abc\\\" -> nil : ((\\\"One\\\" \\\"first\\\" ) (\\\"Two\\\" \\\"second\\\" ) (\\\"Three\\\" \\\"abc\\\" ) )\"
\"21 AddCustomInfo 1 5 -> nil : ((\\\"One\\\" \\\"first\\\" ) (\\\"Two\\\" \\\"second\\\" ) (\\\"Three\\\" \\\"5\\\" ) )\"
\"24 AddCustomInfo 1 T -> nil : ((\\\"One\\\" \\\"first\\\" ) (\\\"Two\\\" \\\"second\\\" ) (\\\"Three\\\" \\\"True\\\" ) )\"
\"26 GetCustomByKey 0 \\\"abc\\\" -> E : nil\" \"28 GetCustomByKey 0 5 -> E : nil\" \"30 GetCustomByKey 0 nil -> E : nil\"
\"32 GetCustomByKey 0 :VLAX-TRUE -> E : nil\"
\"36 SetCustomByIndex 1 \\\"abc\\\" -> nil : ((\\\"abc\\\" \\\"v\\\" ) (\\\"Two\\\" \\\"second\\\" ) )\"
\"38 SetCustomByIndex 1 5 -> nil : ((\\\"5\\\" \\\"v\\\" ) (\\\"Two\\\" \\\"second\\\" ) )\"
\"41 SetCustomByIndex 1 T -> nil : ((\\\"True\\\" \\\"v\\\" ) (\\\"Two\\\" \\\"second\\\" ) )\"
\"43 SetCustomByIndex 1 \\\"Two\\\" -> nil : ((\\\"Two\\\" \\\"v\\\" ) (\\\"Two\\\" \\\"second\\\" ) )\"
\"45 SetCustomByIndex 2 \\\"abc\\\" -> nil : ((\\\"K\\\" \\\"abc\\\" ) (\\\"Two\\\" \\\"second\\\" ) )\"
\"47 SetCustomByIndex 2 5 -> nil : ((\\\"K\\\" \\\"5\\\" ) (\\\"Two\\\" \\\"second\\\" ) )\"
\"50 SetCustomByIndex 2 T -> nil : ((\\\"K\\\" \\\"True\\\" ) (\\\"Two\\\" \\\"second\\\" ) )\"
\"52 SetCustomByKey 0 \\\"abc\\\" -> nil : ((\\\"One\\\" \\\"first\\\" ) (\\\"Two\\\" \\\"second\\\" ) (\\\"abc\\\" \\\"v\\\" ) )\"
\"54 SetCustomByKey 0 5 -> nil : ((\\\"One\\\" \\\"first\\\" ) (\\\"Two\\\" \\\"second\\\" ) (\\\"5\\\" \\\"v\\\" ) )\"
\"57 SetCustomByKey 0 T -> nil : ((\\\"One\\\" \\\"first\\\" ) (\\\"Two\\\" \\\"second\\\" ) (\\\"True\\\" \\\"v\\\" ) )\"
\"59 SetCustomByKey 0 \\\"one\\\" -> nil : ((\\\"One\\\" \\\"v\\\" ) (\\\"Two\\\" \\\"second\\\" ) )\"
\"61 SetCustomByKey 1 \\\"\\\" -> nil : ((\\\"One\\\" \\\"\\\" ) (\\\"Two\\\" \\\"second\\\" ) )\"
\"64 SetCustomByKey 1 nil -> E : ((\\\"One\\\" \\\"first\\\" ) (\\\"Two\\\" \\\"second\\\" ) )\"
\"66 SetCustomByKey 1 :VLAX-TRUE -> nil : ((\\\"One\\\" \\\"True\\\" ) (\\\"Two\\\" \\\"second\\\" ) )\"
\"68 RemoveCustomByKey 0 \\\"\\\" -> nil : ((\\\"One\\\" \\\"first\\\" ) (\\\"Two\\\" \\\"second\\\" ) )\"
\"70 RemoveCustomByKey 0 2.5000 -> nil : ((\\\"One\\\" \\\"first\\\" ) (\\\"Two\\\" \\\"second\\\" ) )\"
\"72 RemoveCustomByKey 0 T -> nil : ((\\\"One\\\" \\\"first\\\" ) (\\\"Two\\\" \\\"second\\\" ) )\"
\"74 RemoveCustomByKey 0 \\\"one\\\" -> nil : ((\\\"Two\\\" \\\"second\\\" ) )\"
\"76 VLA-PUT-AUTHOR \\\"\\\" -> nil : \\\"\\\"\" \"80 VLA-PUT-AUTHOR :VLAX-TRUE -> nil : \\\"True\\\"\"
\"82 VLA-PUT-TITLE \\\"\\\" -> nil : \\\"\\\"\" \"86 VLA-PUT-TITLE :VLAX-TRUE -> nil : \\\"True\\\"\"
\"88 VLA-PUT-REVISIONNUMBER \\\"\\\" -> nil : \\\"\\\"\" \"92 VLA-PUT-REVISIONNUMBER :VLAX-TRUE -> nil : \\\"True\\\"\"
\"94 GetObject 0 \\\"\\\" -> E : (\\\"X1\\\" \\\"X2\\\" )\" \"96 GetObject 0 2.5000 -> E : (\\\"X1\\\" \\\"X2\\\" )\"
\"98 GetObject 0 T -> E : (\\\"X1\\\" \\\"X2\\\" )\" \"102 Remove 0 \\\"abc\\\" -> E : (\\\"X1\\\" \\\"X2\\\" )\"
\"104 Remove 0 5 -> E : (\\\"X1\\\" \\\"X2\\\" )\" \"106 Remove 0 nil -> E : (\\\"X1\\\" \\\"X2\\\" )\"
\"108 Remove 0 :VLAX-TRUE -> E : (\\\"X1\\\" \\\"X2\\\" )\" \"112 Rename 0 \\\"\\\" -> E : (\\\"X1\\\" \\\"X2\\\" )\"
\"114 Rename 0 2.5000 -> E : (\\\"X1\\\" \\\"X2\\\" )\" \"116 Rename 0 T -> E : (\\\"X1\\\" \\\"X2\\\" )\"
\"118 Rename 1 \\\"abc\\\" -> nil : (\\\"abc\\\" \\\"X2\\\" )\" \"120 Rename 1 5 -> nil : (\\\"5\\\" \\\"X2\\\" )\"
\"123 Rename 1 T -> nil : (\\\"True\\\" \\\"X2\\\" )\" \"125 Rename 1 \\\"X2\\\" -> E : (\\\"X1\\\" \\\"X2\\\" )\"
\"130 Item 0 1 -> <AcDbXrecord> : nil\" \"132 Item 0 99 -> E : nil\" \"134 Item 0 0.6000 -> <AcDbXrecord> : nil\"
\"136 Item 0 \\\"0\\\" -> E : nil\" \"138 Item 0 \\\"a\\\" -> E : nil\" \"140 Item 0 :VLAX-TRUE -> E : nil\"
\"142 AddXRecord 0 \\\"\\\" -> <AcDbXrecord> : (\\\"*A1\\\" \\\"X1\\\" \\\"X2\\\" )\"
\"145 AddXRecord 0 nil -> E : (\\\"X1\\\" \\\"X2\\\" )\"
\"147 AddXRecord 0 :VLAX-TRUE -> <AcDbXrecord> : (\\\"True\\\" \\\"X1\\\" \\\"X2\\\" )\" \"149 view Height 5 -> nil : 5.0000\"
\"153 view Height 0.0000 -> nil : 0.0000\" \"155 view Height \\\"3\\\" -> nil : 3.0000\" \"160 view Width 0 -> nil : 0.0000\"
\"164 view Width 2.5000 -> nil : 2.5000\" \"169 view Center v(7.0000 8.0000 9.0000 ) -> nil : v(7.0000 8.0000 )\"
\"171 view Center (1.0000 2.0000 ) -> nil : v(1.0000 2.0000 )\"
\"175 view Center (7.0000 8.0000 9.0000 ) -> nil : v(7.0000 8.0000 )\"
\"178 view Direction v(7.0000 8.0000 9.0000 ) -> nil : v(7.0000 8.0000 9.0000 )\"
\"180 view Direction (1.0000 2.0000 ) -> nil : v(1.0000 2.0000 0.0000 )\"
\"184 view Direction (7.0000 8.0000 9.0000 ) -> nil : v(7.0000 8.0000 9.0000 )\"
\"187 view Target v(7.0000 8.0000 9.0000 ) -> nil : v(7.0000 8.0000 9.0000 )\"
\"189 view Target (1.0000 2.0000 ) -> nil : v(1.0000 2.0000 0.0000 )\"
\"193 view Target (7.0000 8.0000 9.0000 ) -> nil : v(7.0000 8.0000 9.0000 )\" \"196 MoveToBottom 0 5 -> E : nil\"
\"198 MoveToBottom 0 \\\"a\\\" -> E : nil\" \"200 MoveToTop 0 5 -> E : nil\" \"202 MoveToTop 0 \\\"a\\\" -> E : nil\"
\"204 MoveAbove 0 5 -> E : nil\" \"206 MoveAbove 0 \\\"a\\\" -> E : nil\" \"208 MoveAbove 1 5 -> E : nil\"
\"210 MoveAbove 1 \\\"a\\\" -> E : nil\" \"212 MoveBelow 0 5 -> E : nil\" \"214 MoveBelow 0 \\\"a\\\" -> E : nil\"
\"216 MoveBelow 1 5 -> E : nil\" \"218 MoveBelow 1 \\\"a\\\" -> E : nil\" \"220 SwapOrder 0 5 -> E : nil\"
\"222 SwapOrder 0 \\\"a\\\" -> E : nil\" \"224 SwapOrder 1 5 -> E : nil\" \"226 SwapOrder 1 \\\"a\\\" -> E : nil\"
\"228 RemoveCustomByIndex 0 0 -> nil : ((\\\"Two\\\" \\\"second\\\" ) )\"
\"230 RemoveCustomByIndex 0 1.4000 -> nil : ((\\\"One\\\" \\\"first\\\" ) )\"
\"232 RemoveCustomByIndex 0 0.6000 -> nil : ((\\\"Two\\\" \\\"second\\\" ) )\"
\"234 RemoveCustomByIndex 0 \\\"1\\\" -> nil : ((\\\"One\\\" \\\"first\\\" ) )\"
\"236 RemoveCustomByIndex 0 \\\"a\\\" -> E : ((\\\"One\\\" \\\"first\\\" ) (\\\"Two\\\" \\\"second\\\" ) )\"
\"238 RemoveCustomByIndex 0 99 -> E : ((\\\"One\\\" \\\"first\\\" ) (\\\"Two\\\" \\\"second\\\" ) )\"
\"240 SetCustomByIndex 0 1 -> nil : ((\\\"One\\\" \\\"first\\\" ) (\\\"K\\\" \\\"v\\\" ) )\"
\"242 SetCustomByIndex 0 0.4000 -> nil : ((\\\"K\\\" \\\"v\\\" ) (\\\"Two\\\" \\\"second\\\" ) )\"
\"244 SetCustomByIndex 0 \\\"0\\\" -> nil : ((\\\"K\\\" \\\"v\\\" ) (\\\"Two\\\" \\\"second\\\" ) )\"
\"246 SetCustomByIndex 0 nil -> E : ((\\\"One\\\" \\\"first\\\" ) (\\\"Two\\\" \\\"second\\\" ) )\"
\"248 SetCustomByIndex 0 2 -> E : ((\\\"One\\\" \\\"first\\\" ) (\\\"Two\\\" \\\"second\\\" ) )\"
\"250 SetWindowToPlot 0 (1.0000 2.0000 3.0000 ) -> nil : (\\\"(1.0000 2.0000 )\\\" \\\"(30.0000 40.0000 )\\\" )\"")))
