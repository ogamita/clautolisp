(in-package #:clautolisp.autolisp-builtins-core.tests)

(in-suite autolisp-builtins-core-suite)

;;;; CAR, CDR and their compositions, and functions seldom used, with the answers of AutoCAD 2022 and BricsCAD V25, 2026-12-29:
;;;; probe-parts-of-lists.lsp and probe-functions-seldom-used.lsp

(defun %seldom-used-functions-give (dialect setup calls answers)
  "CALLS one after the other, after SETUP; ANSWERS are their texts, nil where clautolisp does not follow the product."
  (let ((got (%dialect-print
              dialect
              (format nil "(progn (vl-load-com) ~A (setq rf-wrong nil rf-answers '(~A))
(foreach rf-x '(~A) (setq rf-1r (vl-catch-all-apply 'eval (list rf-x)) rf-1r (if (vl-catch-all-error-p rf-1r) \"ERROR\" (strcase (rf-p rf-1r))))
 (if (and (car rf-answers) (/= rf-1r (car rf-answers))) (setq rf-wrong (cons (list rf-x rf-1r (car rf-answers)) rf-wrong))) (setq rf-answers (cdr rf-answers)))
 rf-wrong)" setup answers calls))))
    (is (string-equal "nil" got) "~A: ~A" dialect got)))

(test parts-of-lists
  (let ((setup "(defun rf-p (rfp-x) (cond ((null rfp-x) \"nil\") ((= 'LIST (type rfp-x)) (rf-l rfp-x \"(\")) ((= 'ENAME (type rfp-x)) \"<ename>\") ((= 'VLA-OBJECT (type rfp-x)) (rf-v rfp-x))
  ((= 'variant (type rfp-x)) (strcat \"<v\" (itoa (vlax-variant-type rfp-x)) \" \" (rf-p (vlax-variant-value rfp-x)) \">\")) ((= 'safearray (type rfp-x)) (strcat \"<a \" (rf-p (vl-catch-all-apply 'vlax-safearray->list (cons rfp-x nil))) \">\"))
  ((vl-catch-all-error-p rfp-x) \"err\") ((= 'REAL (type rfp-x)) (rtos rfp-x 2 8)) (T (vl-prin1-to-string rfp-x))))
(defun rf-v (rfv-x / rfv-n) (setq rfv-n (vl-catch-all-apply 'vlax-get-property (list rfv-x 'ObjectName))) (if (vl-catch-all-error-p rfv-n) \"<vla>\" (strcat \"<\" rfv-n \">\")))
(defun rf-l (rfl-x rfl-s) (while (= 'LIST (type rfl-x)) (if rfl-x (setq rfl-s (strcat rfl-s (rf-p (car rfl-x)) \" \") rfl-x (cdr rfl-x)) (setq rfl-x 'rf-end))) (if (= rfl-x 'rf-end) (strcat rfl-s \")\") (if rfl-x (strcat rfl-s \". \" (rf-p rfl-x) \")\") (strcat rfl-s \")\"))))
(setvar \"CMDECHO\" 0) (setvar \"OSMODE\" 0) (setvar \"DIMZIN\" 0)
(setq rv-t '((((xaaaa . xaaad) . (xaada . xaadd)) . ((xadaa . xadad) . (xadda . xaddd))) . (((xdaaa . xdaad) . (xdada . xdadd)) . ((xddaa . xddad) . (xddda . xdddd)))) rv-l '(1 2 3 4 5 6) rv-n '((((1) 2) (3 4)) ((5 6) 7)) rv-d '(1 2 . 3))

(setq rv-t '((((xaaaa . xaaad) . (xaada . xaadd)) . ((xadaa . xadad) . (xadda . xaddd))) . (((xdaaa . xdaad) . (xdada . xdadd)) . ((xddaa . xddad) . (xddda . xdddd)))) rv-l '(1 2 3 4 5 6) rv-n '((((1) 2) (3 4)) ((5 6) 7)) rv-d '(1 2 . 3))
(entmake '((0 . \"LINE\") (8 . \"0\") (10 0.0 0.0 0.0) (11 3.0 4.0 0.0))) (setq rv-e (entlast) rv-s (ssget \"_X\") rv-v (vlax-make-variant 5) rv-a (vlax-make-safearray vlax-vbdouble '(0 . 2)) rv-o (vlax-ename->vla-object rv-e))")
        (calls "(caar rv-t) (caar rv-l) (caar rv-n) (caar rv-d) (caar nil) (cadr rv-t) (cadr rv-l) (cadr rv-n) (cadr rv-d) (cadr nil)
(cdar rv-t) (cdar rv-l) (cdar rv-n) (cdar rv-d) (cdar nil) (cddr rv-t) (cddr rv-l) (cddr rv-n) (cddr rv-d) (cddr nil)
(caaar rv-t) (caaar rv-l) (caaar rv-n) (caaar rv-d) (caaar nil) (caadr rv-t) (caadr rv-l) (caadr rv-n) (caadr rv-d) (caadr nil)
(cadar rv-t) (cadar rv-l) (cadar rv-n) (cadar rv-d) (cadar nil) (caddr rv-t) (caddr rv-l) (caddr rv-n) (caddr rv-d) (caddr nil)
(cdaar rv-t) (cdaar rv-l) (cdaar rv-n) (cdaar rv-d) (cdaar nil) (cdadr rv-t) (cdadr rv-l) (cdadr rv-n) (cdadr rv-d) (cdadr nil)
(cddar rv-t) (cddar rv-l) (cddar rv-n) (cddar rv-d) (cddar nil) (cdddr rv-t) (cdddr rv-l) (cdddr rv-n) (cdddr rv-d) (cdddr nil)
(caaaar rv-t) (caaaar rv-l) (caaaar rv-n) (caaaar rv-d) (caaaar nil) (caaadr rv-t) (caaadr rv-l) (caaadr rv-n) (caaadr rv-d)
(caaadr nil) (caadar rv-t) (caadar rv-l) (caadar rv-n) (caadar rv-d) (caadar nil) (caaddr rv-t) (caaddr rv-l) (caaddr rv-n)
(caaddr rv-d) (caaddr nil) (cadaar rv-t) (cadaar rv-l) (cadaar rv-n) (cadaar rv-d) (cadaar nil) (cadadr rv-t) (cadadr rv-l)
(cadadr rv-n) (cadadr rv-d) (cadadr nil) (caddar rv-t) (caddar rv-l) (caddar rv-n) (caddar rv-d) (caddar nil) (cadddr rv-t)
(cadddr rv-l) (cadddr rv-n) (cadddr rv-d) (cadddr nil) (cdaaar rv-t) (cdaaar rv-l) (cdaaar rv-n) (cdaaar rv-d) (cdaaar nil)
(cdaadr rv-t) (cdaadr rv-l) (cdaadr rv-n) (cdaadr rv-d) (cdaadr nil) (cdadar rv-t) (cdadar rv-l) (cdadar rv-n) (cdadar rv-d)
(cdadar nil) (cdaddr rv-t) (cdaddr rv-l) (cdaddr rv-n) (cdaddr rv-d) (cdaddr nil) (cddaar rv-t) (cddaar rv-l) (cddaar rv-n)
(cddaar rv-d) (cddaar nil) (cddadr rv-t) (cddadr rv-l) (cddadr rv-n) (cddadr rv-d) (cddadr nil) (cdddar rv-t) (cdddar rv-l)
(cdddar rv-n) (cdddar rv-d) (cdddar nil) (cddddr rv-t) (cddddr rv-l) (cddddr rv-n) (cddddr rv-d) (cddddr nil) (caddr 5)
(cddr \"a\") (caar '(1)) (cadr) (cadr nil nil) (cddddr '(1 2 3 4)) (car) (cdr 5) (cddddr '(1 2 3 . 4))"))
    (%seldom-used-functions-give :autocad-2022 setup calls
                    "\"((XAAAA . XAAAD) XAADA . XAADD)\" \"ERROR\" \"((1 ) 2 )\" \"ERROR\" \"NIL\" \"((XDAAA . XDAAD) XDADA . XDADD)\" \"2\" \"((5 6 ) 7 )\" \"2\"
\"NIL\" \"((XADAA . XADAD) XADDA . XADDD)\" \"ERROR\" \"((3 4 ) )\" \"ERROR\" \"NIL\" \"((XDDAA . XDDAD) XDDDA . XDDDD)\" \"(3 4 5 6 )\" \"NIL\"
\"3\" \"NIL\" \"(XAAAA . XAAAD)\" \"ERROR\" \"(1 )\" \"ERROR\" \"NIL\" \"(XDAAA . XDAAD)\" \"ERROR\" \"(5 6 )\" \"ERROR\" \"NIL\" \"(XADAA . XADAD)\"
\"ERROR\" \"(3 4 )\" \"ERROR\" \"NIL\" \"(XDDAA . XDDAD)\" \"3\" \"NIL\" \"ERROR\" \"NIL\" \"(XAADA . XAADD)\" \"ERROR\" \"(2 )\" \"ERROR\" \"NIL\"
\"(XDADA . XDADD)\" \"ERROR\" \"(7 )\" \"ERROR\" \"NIL\" \"(XADDA . XADDD)\" \"ERROR\" \"NIL\" \"ERROR\" \"NIL\" \"(XDDDA . XDDDD)\" \"(4 5 6 )\" \"NIL\"
\"ERROR\" \"NIL\" \"XAAAA\" \"ERROR\" \"1\" \"ERROR\" \"NIL\" \"XDAAA\" \"ERROR\" \"5\" \"ERROR\" \"NIL\" \"XADAA\" \"ERROR\" \"3\" \"ERROR\" \"NIL\" \"XDDAA\"
\"ERROR\" \"NIL\" \"ERROR\" \"NIL\" \"XAADA\" \"ERROR\" \"2\" \"ERROR\" \"NIL\" \"XDADA\" \"ERROR\" \"7\" \"ERROR\" \"NIL\" \"XADDA\" \"ERROR\" \"NIL\" \"ERROR\"
\"NIL\" \"XDDDA\" \"4\" \"NIL\" \"ERROR\" \"NIL\" \"XAAAD\" \"ERROR\" \"NIL\" \"ERROR\" \"NIL\" \"XDAAD\" \"ERROR\" \"(6 )\" \"ERROR\" \"NIL\" \"XADAD\" \"ERROR\"
\"(4 )\" \"ERROR\" \"NIL\" \"XDDAD\" \"ERROR\" \"NIL\" \"ERROR\" \"NIL\" \"XAADD\" \"ERROR\" \"NIL\" \"ERROR\" \"NIL\" \"XDADD\" \"ERROR\" \"NIL\" \"ERROR\" \"NIL\"
\"XADDD\" \"ERROR\" \"NIL\" \"ERROR\" \"NIL\" \"XDDDD\" \"(5 6 )\" \"NIL\" \"ERROR\" \"NIL\" \"ERROR\" \"ERROR\" \"ERROR\" \"ERROR\" \"ERROR\" \"NIL\" \"ERROR\"
\"ERROR\" \"ERROR\"")
    (%seldom-used-functions-give :bricscad-v25 setup calls
                    "\"((XAAAA . XAAAD) XAADA . XAADD)\" \"ERROR\" \"((1 ) 2 )\" \"ERROR\" \"NIL\" \"((XDAAA . XDAAD) XDADA . XDADD)\" \"2\" \"((5 6 ) 7 )\" \"2\"
\"NIL\" \"((XADAA . XADAD) XADDA . XADDD)\" \"ERROR\" \"((3 4 ) )\" \"ERROR\" \"NIL\" \"((XDDAA . XDDAD) XDDDA . XDDDD)\" \"(3 4 5 6 )\" \"NIL\"
\"3\" \"NIL\" \"(XAAAA . XAAAD)\" \"ERROR\" \"(1 )\" \"ERROR\" \"NIL\" \"(XDAAA . XDAAD)\" \"ERROR\" \"(5 6 )\" \"ERROR\" \"NIL\" \"(XADAA . XADAD)\"
\"ERROR\" \"(3 4 )\" \"ERROR\" \"NIL\" \"(XDDAA . XDDAD)\" \"3\" \"NIL\" \"ERROR\" \"NIL\" \"(XAADA . XAADD)\" \"ERROR\" \"(2 )\" \"ERROR\" \"NIL\"
\"(XDADA . XDADD)\" \"ERROR\" \"(7 )\" \"ERROR\" \"NIL\" \"(XADDA . XADDD)\" \"ERROR\" \"NIL\" \"ERROR\" \"NIL\" \"(XDDDA . XDDDD)\" \"(4 5 6 )\" \"NIL\"
\"ERROR\" \"NIL\" \"XAAAA\" \"ERROR\" \"1\" \"ERROR\" \"NIL\" \"XDAAA\" \"ERROR\" \"5\" \"ERROR\" \"NIL\" \"XADAA\" \"ERROR\" \"3\" \"ERROR\" \"NIL\" \"XDDAA\"
\"ERROR\" \"NIL\" \"ERROR\" \"NIL\" \"XAADA\" \"ERROR\" \"2\" \"ERROR\" \"NIL\" \"XDADA\" \"ERROR\" \"7\" \"ERROR\" \"NIL\" \"XADDA\" \"ERROR\" \"NIL\" \"ERROR\"
\"NIL\" \"XDDDA\" \"4\" \"NIL\" \"ERROR\" \"NIL\" \"XAAAD\" \"ERROR\" \"NIL\" \"ERROR\" \"NIL\" \"XDAAD\" \"ERROR\" \"(6 )\" \"ERROR\" \"NIL\" \"XADAD\" \"ERROR\"
\"(4 )\" \"ERROR\" \"NIL\" \"XDDAD\" \"ERROR\" \"NIL\" \"ERROR\" \"NIL\" \"XAADD\" \"ERROR\" \"NIL\" \"ERROR\" \"NIL\" \"XDADD\" \"ERROR\" \"NIL\" \"ERROR\" \"NIL\"
\"XADDD\" \"ERROR\" \"NIL\" \"ERROR\" \"NIL\" \"XDDDD\" \"(5 6 )\" \"NIL\" \"ERROR\" \"NIL\" \"ERROR\" \"ERROR\" \"ERROR\" \"ERROR\" \"ERROR\" \"NIL\" \"ERROR\"
\"ERROR\" \"ERROR\"")))

(test functions-seldom-used
  (let ((setup "(defun rf-p (rfp-x) (cond ((null rfp-x) \"nil\") ((= 'LIST (type rfp-x)) (rf-l rfp-x \"(\")) ((= 'ENAME (type rfp-x)) \"<ename>\") ((= 'VLA-OBJECT (type rfp-x)) (rf-v rfp-x))
  ((= 'variant (type rfp-x)) (strcat \"<v\" (itoa (vlax-variant-type rfp-x)) \" \" (rf-p (vlax-variant-value rfp-x)) \">\")) ((= 'safearray (type rfp-x)) (strcat \"<a \" (rf-p (vl-catch-all-apply 'vlax-safearray->list (cons rfp-x nil))) \">\"))
  ((vl-catch-all-error-p rfp-x) \"err\") ((= 'REAL (type rfp-x)) (rtos rfp-x 2 8)) (T (vl-prin1-to-string rfp-x))))
(defun rf-v (rfv-x / rfv-n) (setq rfv-n (vl-catch-all-apply 'vlax-get-property (list rfv-x 'ObjectName))) (if (vl-catch-all-error-p rfv-n) \"<vla>\" (strcat \"<\" rfv-n \">\")))
(defun rf-l (rfl-x rfl-s) (while (= 'LIST (type rfl-x)) (if rfl-x (setq rfl-s (strcat rfl-s (rf-p (car rfl-x)) \" \") rfl-x (cdr rfl-x)) (setq rfl-x 'rf-end))) (if (= rfl-x 'rf-end) (strcat rfl-s \")\") (if rfl-x (strcat rfl-s \". \" (rf-p rfl-x) \")\") (strcat rfl-s \")\"))))
(setvar \"CMDECHO\" 0) (setvar \"OSMODE\" 0) (setvar \"DIMZIN\" 0)
(setq rv-1 nil)

(entmake '((0 . \"LINE\") (8 . \"0\") (10 0.0 0.0 0.0) (11 3.0 4.0 0.0))) (setq rv-e (entlast) rv-s (ssget \"_X\") rv-v (vlax-make-variant 5) rv-a (vlax-make-safearray vlax-vbdouble '(0 . 2)) rv-o (vlax-ename->vla-object rv-e))")
        (calls "(ssgetfirst) (sssetfirst nil rv-s) (mapcar (quote type) (ssgetfirst)) (sssetfirst nil nil) (sssetfirst nil) (ssgetfirst)
(sssetfirst rv-s rv-s) (mapcar (quote type) (ssgetfirst)) (sssetfirst nil nil) (ssgetfirst 1) (sssetfirst) (sssetfirst nil rv-e)
(sssetfirst nil 5) (sssetfirst nil (ssadd)) (ssgetfirst) (sssetfirst nil nil) (regapp \"RV-APP\") (xdroom rv-e)
(xdsize '(\"RV-APP\" (1000 . \"abc\"))) (xdsize nil) (xdsize '((\"RV-APP\" (1000 . \"abc\") (1070 . 5))))
(xdsize '(-3 (\"RV-APP\" (1000 . \"abc\")))) (xdsize '((\"RV-APP\"))) (xdsize '((\"RV-APP\" (1000 . \"\"))))
(xdsize '((\"RV-APP\" (1070 . 5)))) (xdsize '((\"RV-APP\" (1071 . 5)))) (xdsize '((\"RV-APP\" (1040 . 5.0))))
(xdsize '((\"RV-APP\" (1010 1.0 2.0 3.0)))) (xdsize '((\"RV-APP\" (1002 . \"{\") (1002 . \"}\")))) (xdsize '((\"RV-APP\" (1003 . \"0\"))))
(xdsize '((\"RV-APP\" (1005 . \"0\")))) (xdsize '((\"RV-APP\" (1041 . 5.0) (1042 . 1.0))))
(xdsize '((\"RV-APP\" (1000 . \"abcdefghij\")))) (xdsize '((\"RV-NONE\" (1070 . 5))))
(xdsize '((\"RV-APP\" (1070 . 5)) (\"ACAD\" (1070 . 5)))) (xdsize 5) (xdsize \"a\")
(entmod (append (entget rv-e) (list (cons -3 '((\"RV-APP\" (1000 . \"abc\") (1070 . 5))))))) (xdroom rv-e) (xdroom nil) (xdroom 5)
(xdroom) (xdsize) (xdsize (cdr (assoc -3 (entget rv-e (quote (\"RV-APP\")))))) (vlax-2d-point '(1.0 2.0)) (vlax-2d-point '(1 2))
(vlax-2d-point '(1.0 2.0 3.0)) (vlax-2d-point 1.0 2.0) (vlax-2d-point 1 2) (vlax-2d-point 1 2 3) (vlax-2d-point nil)
(vlax-2d-point '(1)) (vlax-2d-point \"a\" 1) (vlax-2d-point ) (vlax-2d-point 1) (vlax-2d-point '(1 \"a\")) (type (vlax-product-key))
(type (vlax-user-product-key)) (type (vlax-machine-product-key)) (= (vlax-product-key) (vlax-machine-product-key))
(= (vlax-product-key) (vlax-user-product-key)) (vlax-product-key 1) (vlax-safearray-value rv-a) (vlax-safearray-value rv-v)
(vlax-safearray-value nil) (type (vl-getcurrentdir)) (type (vl-getstartupdir)) (vl-getcurrentdir 1)
(setq rv-1 (vl-getcurrentdir) rv-2 5) (vl-setcurrentdir nil) (vl-setcurrentdir 5) (vl-setcurrentdir \"c:/rv-none\")
(vl-setcurrentdir rv-1) (= rv-1 (vl-getcurrentdir)) (vl-setcurrentdir \"\") (= rv-1 (vl-getcurrentdir))
(vl-string-elt rv-1 (1- (strlen rv-1))) (vl-setcurrentdir) (findfile \"rv-none\") (vl-rmdir nil) (vl-rmdir \"\") (vl-rmdir)
(vl-rmdir 5) (type (getpid)) (getpid 1) (type (random)) (type (random 10)) (random 0) (random 1) (random 1.0) (random nil)
(random -5) (< -1 (random 10) 10) (sleep 1) (sleep 0) (sleep nil) (sleep \"a\") (sleep 1.0) (sleep) (setfunhelp \"c:rv-x\")
(setfunhelp \"c:rv-x\" \"acad.chm\") (setfunhelp \"c:rv-x\" \"acad.chm\" \"topic\")
(setfunhelp \"c:rv-x\" \"acad.chm\" \"topic\" \"HH_ALINK_LOOKUP\") (setfunhelp \"rv-x\") (setfunhelp nil) (setfunhelp 5) (setfunhelp)
(setfunhelp \"c:rv-x\" nil) (setfunhelp \"C:RV-X\" \"\") (getcfg \"AppData/rv-none/a\") (getcfg \"\") (getcfg nil) (getcfg \"rv\") (getcfg)
(getcfg 5) (menugroup \"ACAD\") (menugroup \"rv-none\") (menugroup nil) (menugroup \"\") (menugroup) (menugroup 5) (vlr-pers-dictname)
(vlr-pers-dictname 1) (arxunload \"rv-none\" nil) (arxunload \"rv-none.arx\") (arxunload nil) (arxunload) (get_tile \"a\")
(get_attr \"a\" \"value\") (set_tile \"a\" \"1\") (mode_tile \"a\" 1) (action_tile \"a\" \"(princ)\") (client_data_tile \"a\" \"b\")
(dimx_tile \"a\") (dimy_tile \"a\") (start_image \"a\") (end_image) (fill_image 0 0 10 10 1) (vector_image 0 0 10 10 1)
(start_list \"a\") (add_list \"b\") (end_list) (done_dialog) (done_dialog 1) (term_dialog) (unload_dialog 99) (unload_dialog nil)
(get_tile nil) (set_tile \"a\") (get_tile) (done_dialog \"a\") (start_list \"a\" 5) (add_list 5) (defun-q rv-q (a) (+ a 1)) (rv-q 1)
(defun-q-list-ref (quote rv-q)) (defun-q-list-set 'rv-q '((a) (+ a 2))) (rv-q 1) (defun-q-list-ref (quote rv-none))
(defun rv-w (a) a) (defun-q-list-ref 'rv-w) (defun-q-list-ref nil) (defun-q-list-ref \"rv-q\") (defun-q-list-set 'rv-q 5)
(defun-q-list-set 'rv-q nil) (defun-q-list-set 'rv-q '((a / b) (setq b a) (* b 3))) (rv-q 2) (defun-q-list-ref (quote rv-q))
(defun-q-list-set \"rv-q\" '((a) a)) (defun-q-list-set 'rv-q) (defun-q-list-ref 'car)"))
    (%seldom-used-functions-give :autocad-2022 setup calls
                    "\"(NIL NIL )\" nil \"(NIL PICKSET )\" \"(NIL NIL )\" \"(NIL )\" \"(NIL NIL )\" nil \"(NIL PICKSET )\" \"(NIL NIL )\" \"ERROR\" \"NIL\" \"ERROR\"
\"ERROR\" nil \"(NIL NIL )\" \"(NIL NIL )\" \"\\\"RV-APP\\\"\" \"16383\" \"ERROR\" \"ERROR\" \"15\" \"12\" \"0\" \"6\" \"6\" \"8\" \"12\" \"28\" \"7\" \"6\" \"12\" \"21\"
\"26\" \"NIL\" \"12\" \"ERROR\" \"ERROR\" nil \"16368\" \"ERROR\" \"ERROR\" \"ERROR\" \"ERROR\" \"15\" nil nil nil nil nil \"ERROR\" \"ERROR\" \"ERROR\"
\"ERROR\" \"ERROR\" \"ERROR\" \"ERROR\" \"STR\" \"STR\" \"STR\" \"T\" \"T\" \"ERROR\" nil \"ERROR\" \"ERROR\" nil nil \"ERROR\" nil \"ERROR\" \"ERROR\" nil
nil nil nil nil nil \"ERROR\" \"NIL\" \"ERROR\" nil \"ERROR\" \"ERROR\" nil \"ERROR\" \"ERROR\" nil \"ERROR\" nil \"ERROR\" \"ERROR\" \"ERROR\" nil
nil nil \"ERROR\" \"ERROR\" nil \"ERROR\" \"\\\"C:RV-X\\\"\" \"\\\"C:RV-X\\\"\" \"\\\"C:RV-X\\\"\" \"\\\"C:RV-X\\\"\" \"ERROR\" \"ERROR\" \"ERROR\" \"ERROR\" \"ERROR\"
\"\\\"C:RV-X\\\"\" \"NIL\" \"NIL\" \"ERROR\" \"NIL\" \"ERROR\" \"ERROR\" \"\\\"ACAD\\\"\" \"NIL\" \"ERROR\" \"NIL\" \"ERROR\" \"ERROR\" \"\\\"VL-REACTORS\\\"\" \"ERROR\"
\"NIL\" \"ERROR\" \"ERROR\" \"ERROR\" \"NIL\" \"\\\"\\\"\" \"NIL\" \"NIL\" \"NIL\" \"NIL\" \"0\" \"0\" \"NIL\" \"NIL\" \"NIL\" \"NIL\" \"NIL\" \"NIL\" \"NIL\" \"(0 0 )\"
\"(0 0 )\" \"NIL\" \"NIL\" \"ERROR\" \"ERROR\" \"ERROR\" \"ERROR\" \"ERROR\" \"NIL\" \"ERROR\" \"RV-Q\" \"2\" \"((A ) (+ A 1 ) )\" \"RV-Q\" \"3\" \"NIL\" \"RV-W\"
\"NIL\" \"NIL\" \"NIL\" \"ERROR\" \"RV-Q\" \"RV-Q\" \"6\" \"((A / B ) (SETQ B A ) (* B 3 ) )\" \"ERROR\" \"ERROR\" \"NIL\"")
    (%seldom-used-functions-give :bricscad-v25 setup calls
                    "\"(NIL NIL )\" nil \"(NIL PICKSET )\" \"(NIL NIL )\" \"(NIL )\" \"(NIL NIL )\" nil \"(NIL PICKSET )\" \"(NIL NIL )\" \"ERROR\" \"NIL\"
\"(NIL <ENAME> )\" \"(NIL 5 )\" nil \"(NIL NIL )\" \"(NIL NIL )\" \"\\\"RV-APP\\\"\" \"16383\" \"ERROR\" \"ERROR\" \"23\" \"20\" \"14\" \"14\" \"17\" \"19\"
\"23\" \"39\" \"18\" \"16\" \"16\" \"32\" \"34\" \"19\" \"17\" \"ERROR\" \"ERROR\" nil \"16361\" \"ERROR\" \"ERROR\" \"ERROR\" \"ERROR\" \"23\"
\"<V8197 <A (1.00000000 2.00000000 )>>\" \"<V8197 <A (1.00000000 2.00000000 )>>\" \"<V8197 <A (1.00000000 2.00000000 )>>\"
\"<V8197 <A (1.00000000 2.00000000 )>>\" \"<V8197 <A (1.00000000 2.00000000 )>>\" \"ERROR\" \"ERROR\" \"ERROR\" \"ERROR\" \"ERROR\" \"ERROR\"
\"ERROR\" \"STR\" \"STR\" \"STR\" \"T\" \"T\" nil \"(0.00000000 0.00000000 0.00000000 )\" \"ERROR\" \"ERROR\" \"STR\" \"STR\" \"ERROR\" \"5\" \"ERROR\"
\"ERROR\" \"NIL\" \"T\" \"T\" \"NIL\" \"T\" nil \"ERROR\" \"NIL\" \"ERROR\" \"NIL\" \"ERROR\" \"ERROR\" \"INT\" \"ERROR\" \"ERROR\" \"INT\" \"ERROR\" \"0\" \"ERROR\"
\"ERROR\" \"ERROR\" \"T\" \"T\" \"T\" \"ERROR\" \"ERROR\" \"T\" \"ERROR\" \"\\\"C:RV-X\\\"\" \"\\\"C:RV-X\\\"\" \"\\\"C:RV-X\\\"\" \"\\\"C:RV-X\\\"\" \"\\\"RV-X\\\"\" \"ERROR\"
\"ERROR\" \"ERROR\" \"ERROR\" \"\\\"C:RV-X\\\"\" \"NIL\" \"NIL\" \"ERROR\" \"NIL\" \"ERROR\" \"ERROR\" \"NIL\" \"NIL\" \"ERROR\" \"NIL\" \"ERROR\" \"ERROR\"
\"\\\"_LSP_PERSISTENT_REACTORS_\\\"\" \"ERROR\" \"ERROR\" \"ERROR\" \"ERROR\" \"ERROR\" \"NIL\" \"\\\"\\\"\" \"NIL\" \"NIL\" \"NIL\" \"NIL\" \"0\" \"0\" \"NIL\" \"NIL\"
\"NIL\" \"NIL\" \"NIL\" \"NIL\" \"NIL\" \"(0 0 )\" \"(0 0 )\" \"NIL\" \"NIL\" \"ERROR\" \"NIL\" \"ERROR\" \"ERROR\" \"(0 0 )\" \"NIL\" \"NIL\" \"RV-Q\" \"2\"
\"((A ) (+ A 1 ) )\" \"RV-Q\" \"3\" \"NIL\" \"RV-W\" \"NIL\" \"NIL\" \"NIL\" \"ERROR\" \"RV-Q\" \"RV-Q\" \"6\" \"((A / B ) (SETQ B A ) (* B 3 ) )\"
\"ERROR\" \"ERROR\" \"NIL\"")))

(test current-folder-without-a-separator
  "But for a root."
  (is (string-equal "nil" (%dialect-print :bricscad-v25 "(progn (setq f (vl-getcurrentdir)) (and (< 3 (strlen f)) (wcmatch f \"*[/\\\\]\")))"))))
