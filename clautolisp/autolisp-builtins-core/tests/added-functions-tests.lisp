(in-package #:clautolisp.autolisp-builtins-core.tests)

(in-suite autolisp-builtins-core-suite)

;;;; The functions VLE-... of BricsCAD and the other functions that its AutoLISP adds, with the answers of BricsCAD V25, and of
;;;; AutoCAD 2022 where it has them, 2026-12-29: probe-vle-lists.lsp, probe-vle-numbers-and-vectors.lsp, probe-vle-vector-tolerance.lsp
;;;; and probe-split-file-names.lsp

(defun %added-functions-give (dialect setup calls answers)
  "CALLS one after the other, after SETUP; ANSWERS are their texts, nil where clautolisp does not follow the product."
  (let ((got (%dialect-print
              dialect
              (format nil "(progn (vl-load-com) ~A (setq rf-wrong nil rf-answers '(~A))
(foreach rf-x '(~A) (setq rf-1r (vl-catch-all-apply 'eval (list rf-x)) rf-1r (if (vl-catch-all-error-p rf-1r) \"ERROR\" (strcase (rf-p rf-1r))))
 (if (and (car rf-answers) (/= rf-1r (car rf-answers))) (setq rf-wrong (cons (list rf-x rf-1r (car rf-answers)) rf-wrong))) (setq rf-answers (cdr rf-answers)))
 rf-wrong)" setup answers calls))))
    (is (string-equal "nil" got) "~A: ~A" dialect got)))

(test lists-of-bricscad-functions
  (let ((setup "(defun rf-p (rfp-x) (cond ((null rfp-x) \"nil\") ((= 'LIST (type rfp-x)) (rf-l rfp-x \"(\")) ((= 'ENAME (type rfp-x)) \"<ename>\") ((= 'VLA-OBJECT (type rfp-x)) (rf-v rfp-x))
  ((= 'variant (type rfp-x)) (strcat \"<v\" (itoa (vlax-variant-type rfp-x)) \" \" (rf-p (vlax-variant-value rfp-x)) \">\")) ((= 'safearray (type rfp-x)) (strcat \"<a \" (rf-p (vl-catch-all-apply 'vlax-safearray->list (cons rfp-x nil))) \">\"))
  ((vl-catch-all-error-p rfp-x) \"err\") ((= 'REAL (type rfp-x)) (rtos rfp-x 2 8)) (T (vl-prin1-to-string rfp-x))))
(defun rf-v (rfv-x / rfv-n) (setq rfv-n (vl-catch-all-apply 'vlax-get-property (list rfv-x 'ObjectName))) (if (vl-catch-all-error-p rfv-n) \"<vla>\" (strcat \"<\" rfv-n \">\")))
(defun rf-l (rfl-x rfl-s) (while (= 'LIST (type rfl-x)) (if rfl-x (setq rfl-s (strcat rfl-s (rf-p (car rfl-x)) \" \") rfl-x (cdr rfl-x)) (setq rfl-x 'rf-end))) (if (= rfl-x 'rf-end) (strcat rfl-s \")\") (if rfl-x (strcat rfl-s \". \" (rf-p rfl-x) \")\") (strcat rfl-s \")\"))))
(setvar \"CMDECHO\" 0) (setvar \"OSMODE\" 0) (setvar \"DIMZIN\" 0)

(entmake '((0 . \"LINE\") (8 . \"0\") (10 0.0 0.0 0.0) (11 3.0 4.0 0.0))) (setq rv-e (entlast) rv-s (ssget \"_X\") rv-v (vlax-make-variant 5) rv-a (vlax-make-safearray vlax-vbdouble '(0 . 2)) rv-o (vlax-ename->vla-object rv-e))")
        (calls "(vle-nth0 '(1 2 3 2 4)) (vle-nth0 nil) (vle-nth0 5) (vle-nth0 \"abc\") (vle-nth0 '(1 2 3 . 4)) (vle-nth0 '(1 . 2))
(vle-nth3 '(1 2 3 2 4)) (vle-nth3 nil) (vle-nth3 5) (vle-nth3 \"abc\") (vle-nth3 '(1 2 3 . 4)) (vle-nth3 '(1 . 2))
(vle-nth9 '(1 2 3 2 4)) (vle-nth9 nil) (vle-nth9 5) (vle-nth9 \"abc\") (vle-nth9 '(1 2 3 . 4)) (vle-nth9 '(1 . 2))
(vle-put-nth '(1 2 3 2 4) 0 'x) (vle-put-nth '(1 2 3 2 4) 2 'x) (vle-put-nth '(1 2 3 2 4) 4 'x) (vle-put-nth '(1 2 3 2 4) 5 'x)
(vle-put-nth '(1 2 3 2 4) 9 'x) (vle-put-nth '(1 2 3 2 4) -1 'x) (vle-put-nth '(1 2 3 2 4) 1.0 'x)
(vle-put-nth '(1 2 3 2 4) 1.6 'x) (vle-put-nth '(1 2 3 2 4) nil 'x) (vle-put-nth '(1 2 3 2 4) \"1\" 'x) (vle-put-nth nil 0 'x)
(vle-put-nth 5 0 'x) (vle-put-nth '(1 2 . 3) 0 'x) (vle-put-nth '(1 2 3 2 4) 1 nil) (vle-put-nth '(1 2 3 2 4) 1)
(vle-put-nth 1 '(1 2 3 2 4) 'x) (vle-subst-nth '(1 2 3 2 4) 0 'x) (vle-subst-nth '(1 2 3 2 4) 2 'x)
(vle-subst-nth '(1 2 3 2 4) 4 'x) (vle-subst-nth '(1 2 3 2 4) 5 'x) (vle-subst-nth '(1 2 3 2 4) 9 'x)
(vle-subst-nth '(1 2 3 2 4) -1 'x) (vle-subst-nth '(1 2 3 2 4) 1.0 'x) (vle-subst-nth '(1 2 3 2 4) 1.6 'x)
(vle-subst-nth '(1 2 3 2 4) nil 'x) (vle-subst-nth '(1 2 3 2 4) \"1\" 'x) (vle-subst-nth nil 0 'x) (vle-subst-nth 5 0 'x)
(vle-subst-nth '(1 2 . 3) 0 'x) (vle-subst-nth '(1 2 3 2 4) 1 nil) (vle-subst-nth '(1 2 3 2 4) 1)
(vle-subst-nth 1 '(1 2 3 2 4) 'x) (vle-replace '(1 2 3 2 4) 0 'x) (vle-replace '(1 2 3 2 4) 2 'x)
(vle-replace '(1 2 3 2 4) 4 'x) (vle-replace '(1 2 3 2 4) 5 'x) (vle-replace '(1 2 3 2 4) 9 'x) (vle-replace '(1 2 3 2 4) -1 'x)
(vle-replace '(1 2 3 2 4) 1.0 'x) (vle-replace '(1 2 3 2 4) 1.6 'x) (vle-replace '(1 2 3 2 4) nil 'x)
(vle-replace '(1 2 3 2 4) \"1\" 'x) (vle-replace nil 0 'x) (vle-replace 5 0 'x) (vle-replace '(1 2 . 3) 0 'x)
(vle-replace '(1 2 3 2 4) 1 nil) (vle-replace '(1 2 3 2 4) 1) (vle-replace 1 '(1 2 3 2 4) 'x) (vle-remove-nth 0 '(1 2 3 2 4))
(vle-remove-nth 2 '(1 2 3 2 4)) (vle-remove-nth 4 '(1 2 3 2 4)) (vle-remove-nth 5 '(1 2 3 2 4)) (vle-remove-nth -1 '(1 2 3 2 4))
(vle-remove-nth 1.0 '(1 2 3 2 4)) (vle-remove-nth 1.6 '(1 2 3 2 4)) (vle-remove-nth nil '(1 2 3 2 4)) (vle-remove-nth 0 nil)
(vle-remove-nth 0 5) (vle-remove-nth 0 '(1 2 . 3)) (vle-remove-nth '(1 2 3 2 4) 0) (vle-remove-idx 0 '(1 2 3 2 4))
(vle-remove-idx 2 '(1 2 3 2 4)) (vle-remove-idx 4 '(1 2 3 2 4)) (vle-remove-idx 5 '(1 2 3 2 4)) (vle-remove-idx -1 '(1 2 3 2 4))
(vle-remove-idx 1.0 '(1 2 3 2 4)) (vle-remove-idx 1.6 '(1 2 3 2 4)) (vle-remove-idx nil '(1 2 3 2 4)) (vle-remove-idx 0 nil)
(vle-remove-idx 0 5) (vle-remove-idx 0 '(1 2 . 3)) (vle-remove-idx '(1 2 3 2 4) 0) (vle-remove-all 'b '(a b c b d))
(vle-remove-all 2 '(1 2 3 2 4)) (vle-remove-all 2.0 '(1 2 3 2 4)) (vle-remove-all 9 '(1 2 3 2 4))
(vle-remove-all nil '(1 nil 2 nil)) (vle-remove-all \"a\" '(\"a\" \"A\" \"a\")) (vle-remove-all \"A\" '(\"a\" \"A\" \"a\"))
(vle-remove-all '(1 2) '((1 2) 3 (1 2))) (vle-remove-all 1 nil) (vle-remove-all 1 5) (vle-remove-all 1 '(1 2 . 3))
(vle-remove-all 3 '(1 2 . 3)) (vle-remove-all 1.0 '(1.0000000001 1.0)) (vle-remove-all '(1 2 3 2 4) 2) (vle-remove-all 1)
(vle-remove-first 'b '(a b c b d)) (vle-remove-first 2 '(1 2 3 2 4)) (vle-remove-first 2.0 '(1 2 3 2 4))
(vle-remove-first 9 '(1 2 3 2 4)) (vle-remove-first nil '(1 nil 2 nil)) (vle-remove-first \"a\" '(\"a\" \"A\" \"a\"))
(vle-remove-first \"A\" '(\"a\" \"A\" \"a\")) (vle-remove-first '(1 2) '((1 2) 3 (1 2))) (vle-remove-first 1 nil) (vle-remove-first 1 5)
(vle-remove-first 1 '(1 2 . 3)) (vle-remove-first 3 '(1 2 . 3)) (vle-remove-first 1.0 '(1.0000000001 1.0))
(vle-remove-first '(1 2 3 2 4) 2) (vle-remove-first 1) (vle-member 'b '(a b c b d)) (vle-member 2 '(1 2 3 2 4))
(vle-member 2.0 '(1 2 3 2 4)) (vle-member 9 '(1 2 3 2 4)) (vle-member nil '(1 nil 2 nil)) (vle-member \"a\" '(\"a\" \"A\" \"a\"))
(vle-member \"A\" '(\"a\" \"A\" \"a\")) (vle-member '(1 2) '((1 2) 3 (1 2))) (vle-member 1 nil) (vle-member 1 5)
(vle-member 1 '(1 2 . 3)) (vle-member 3 '(1 2 . 3)) (vle-member 1.0 '(1.0000000001 1.0)) (vle-member '(1 2 3 2 4) 2)
(vle-member 1) (vle-search 'b '(a b c b d)) (vle-search 2 '(1 2 3 2 4)) (vle-search 2.0 '(1 2 3 2 4))
(vle-search 9 '(1 2 3 2 4)) (vle-search nil '(1 nil 2 nil)) (vle-search \"a\" '(\"a\" \"A\" \"a\")) (vle-search \"A\" '(\"a\" \"A\" \"a\"))
(vle-search '(1 2) '((1 2) 3 (1 2))) (vle-search 1 nil) (vle-search 1 5) (vle-search 1 '(1 2 . 3)) (vle-search 3 '(1 2 . 3))
(vle-search 1.0 '(1.0000000001 1.0)) (vle-search '(1 2 3 2 4) 2) (vle-search 1) (vle-find 'b '(a b c b d))
(vle-find 2 '(1 2 3 2 4)) (vle-find 2.0 '(1 2 3 2 4)) (vle-find 9 '(1 2 3 2 4)) (vle-find nil '(1 nil 2 nil))
(vle-find \"a\" '(\"a\" \"A\" \"a\")) (vle-find \"A\" '(\"a\" \"A\" \"a\")) (vle-find '(1 2) '((1 2) 3 (1 2))) (vle-find 1 nil) (vle-find 1 5)
(vle-find 1 '(1 2 . 3)) (vle-find 3 '(1 2 . 3)) (vle-find 1.0 '(1.0000000001 1.0)) (vle-find '(1 2 3 2 4) 2) (vle-find 1)
(vle-search 2 '(1 2 3 2 4) T) (vle-search 2 '(1 2 3 2 4) nil) (vle-search 9 '(1 2 3 2 4) T) (vle-search 2 '(1 2 3 2 4) 5)
(vle-search 2.0 '(1 2 3 2 4) T) (vle-remove-last '(1 2 3 2 4)) (vle-remove-last '(1)) (vle-remove-last nil) (vle-remove-last 5)
(vle-remove-last '(1 2 . 3)) (vle-remove-last '((1) (1))) (vle-remove-last 2 '(1 2 3 2 4)) (vle-list-split '(1 2 3 2 4) 2)
(vle-list-split '(1 2 3 2 4) 9) (vle-list-split '(1 2 3 2 4) 1) (vle-list-split '(1 2 3 2 4) 4)
(vle-list-split '(1 2 3 2 4) 2.0) (vle-list-split '(1 nil 2) nil) (vle-list-split nil 1) (vle-list-split 5 1)
(vle-list-split '(2) 2) (vle-list-split '(2 2 2) 2) (vle-list-split 2 '(1 2 3 2 4)) (vle-sublist '(1 2 3 2 4) 0 2)
(vle-sublist '(1 2 3 2 4) 1 3) (vle-sublist '(1 2 3 2 4) 1 nil) (vle-sublist '(1 2 3 2 4) 1 0) (vle-sublist '(1 2 3 2 4) 1 -1)
(vle-sublist '(1 2 3 2 4) 1 99) (vle-sublist '(1 2 3 2 4) 4 1) (vle-sublist '(1 2 3 2 4) 5 1) (vle-sublist '(1 2 3 2 4) 9 1)
(vle-sublist '(1 2 3 2 4) -1 2) (vle-sublist '(1 2 3 2 4) 1.0 2.0) (vle-sublist '(1 2 3 2 4) nil 2)
(vle-sublist '(1 2 3 2 4) 1.6 1.6) (vle-sublist nil 0 1) (vle-sublist 5 0 1) (vle-sublist '(1 2 3 2 4) 1)
(vle-sublist '(1 2 . 3) 0 2) (vle-list-diff '(1 2 3 2 4) '(2 5 5)) (vle-list-diff '(1 2 3 2 4) nil)
(vle-list-diff nil '(1 2 3 2 4)) (vle-list-diff nil nil) (vle-list-diff '(1 1 2) '(1.0 2)) (vle-list-diff '(\"a\") '(\"A\"))
(vle-list-diff '((1) (2)) '((1))) (vle-list-diff 5 '(1)) (vle-list-diff '(1) 5) (vle-list-diff '(1 2 2 3) '(3 2))
(vle-list-diff '(nil 1) '(nil)) (vle-list-diff '(1 2 . 3) '(1)) (vle-list-intersect '(1 2 3 2 4) '(2 5 5))
(vle-list-intersect '(1 2 3 2 4) nil) (vle-list-intersect nil '(1 2 3 2 4)) (vle-list-intersect nil nil)
(vle-list-intersect '(1 1 2) '(1.0 2)) (vle-list-intersect '(\"a\") '(\"A\")) (vle-list-intersect '((1) (2)) '((1)))
(vle-list-intersect 5 '(1)) (vle-list-intersect '(1) 5) (vle-list-intersect '(1 2 2 3) '(3 2))
(vle-list-intersect '(nil 1) '(nil)) (vle-list-intersect '(1 2 . 3) '(1)) (vle-list-subtract '(1 2 3 2 4) '(2 5 5))
(vle-list-subtract '(1 2 3 2 4) nil) (vle-list-subtract nil '(1 2 3 2 4)) (vle-list-subtract nil nil)
(vle-list-subtract '(1 1 2) '(1.0 2)) (vle-list-subtract '(\"a\") '(\"A\")) (vle-list-subtract '((1) (2)) '((1)))
(vle-list-subtract 5 '(1)) (vle-list-subtract '(1) 5) (vle-list-subtract '(1 2 2 3) '(3 2)) (vle-list-subtract '(nil 1) '(nil))
(vle-list-subtract '(1 2 . 3) '(1)) (vle-list-union '(1 2 3 2 4) '(2 5 5)) (vle-list-union '(1 2 3 2 4) nil)
(vle-list-union nil '(1 2 3 2 4)) (vle-list-union nil nil) (vle-list-union '(1 1 2) '(1.0 2)) (vle-list-union '(\"a\") '(\"A\"))
(vle-list-union '((1) (2)) '((1))) (vle-list-union 5 '(1)) (vle-list-union '(1) 5) (vle-list-union '(1 2 2 3) '(3 2))
(vle-list-union '(nil 1) '(nil)) (vle-list-union '(1 2 . 3) '(1)) (vle-cdrassoc 1 '((1 . a) (2 b c) (1 . d) (3) e))
(vle-cdrassoc 2 '((1 . a) (2 b c) (1 . d) (3) e)) (vle-cdrassoc 3 '((1 . a) (2 b c) (1 . d) (3) e))
(vle-cdrassoc 4 '((1 . a) (2 b c) (1 . d) (3) e)) (vle-cdrassoc 'e '((1 . a) (2 b c) (1 . d) (3) e))
(vle-cdrassoc 1.0 '((1 . a) (2 b c) (1 . d) (3) e)) (vle-cdrassoc nil '((1 . a) (2 b c) (1 . d) (3) e)) (vle-cdrassoc 1 nil)
(vle-cdrassoc 1 5) (vle-cdrassoc \"A\" '((\"a\" . 1))) (vle-cdrassoc 1 '((1 2) . 3))
(vle-cdrassoc '((1 . a) (2 b c) (1 . d) (3) e) 1) (vle-cadrassoc 1 '((1 . a) (2 b c) (1 . d) (3) e))
(vle-cadrassoc 2 '((1 . a) (2 b c) (1 . d) (3) e)) (vle-cadrassoc 3 '((1 . a) (2 b c) (1 . d) (3) e))
(vle-cadrassoc 4 '((1 . a) (2 b c) (1 . d) (3) e)) (vle-cadrassoc 'e '((1 . a) (2 b c) (1 . d) (3) e))
(vle-cadrassoc 1.0 '((1 . a) (2 b c) (1 . d) (3) e)) (vle-cadrassoc nil '((1 . a) (2 b c) (1 . d) (3) e)) (vle-cadrassoc 1 nil)
(vle-cadrassoc 1 5) (vle-cadrassoc \"A\" '((\"a\" . 1))) (vle-cadrassoc 1 '((1 2) . 3))
(vle-cadrassoc '((1 . a) (2 b c) (1 . d) (3) e) 1) (vle-list-massoc 1 '((1 . a) (2 b c) (1 . d) (3) e))
(vle-list-massoc 2 '((1 . a) (2 b c) (1 . d) (3) e)) (vle-list-massoc 3 '((1 . a) (2 b c) (1 . d) (3) e))
(vle-list-massoc 4 '((1 . a) (2 b c) (1 . d) (3) e)) (vle-list-massoc 'e '((1 . a) (2 b c) (1 . d) (3) e))
(vle-list-massoc 1.0 '((1 . a) (2 b c) (1 . d) (3) e)) (vle-list-massoc nil '((1 . a) (2 b c) (1 . d) (3) e))
(vle-list-massoc 1 nil) (vle-list-massoc 1 5) (vle-list-massoc \"A\" '((\"a\" . 1))) (vle-list-massoc 1 '((1 2) . 3))
(vle-list-massoc '((1 . a) (2 b c) (1 . d) (3) e) 1) (vle-cassoc 1 '((1 . a) (2 b c) (1 . d) (3) e))
(vle-cassoc 2 '((1 . a) (2 b c) (1 . d) (3) e)) (vle-cassoc 3 '((1 . a) (2 b c) (1 . d) (3) e))
(vle-cassoc 4 '((1 . a) (2 b c) (1 . d) (3) e)) (vle-cassoc 'e '((1 . a) (2 b c) (1 . d) (3) e))
(vle-cassoc 1.0 '((1 . a) (2 b c) (1 . d) (3) e)) (vle-cassoc nil '((1 . a) (2 b c) (1 . d) (3) e)) (vle-cassoc 1 nil)
(vle-cassoc 1 5) (vle-cassoc \"A\" '((\"a\" . 1))) (vle-cassoc 1 '((1 2) . 3)) (vle-cassoc '((1 . a) (2 b c) (1 . d) (3) e) 1)
(vle-get-cassoc 1 '((1 . a) (2 b c) (1 . d) (3) e)) (vle-get-cassoc 2 '((1 . a) (2 b c) (1 . d) (3) e))
(vle-get-cassoc 3 '((1 . a) (2 b c) (1 . d) (3) e)) (vle-get-cassoc 4 '((1 . a) (2 b c) (1 . d) (3) e))
(vle-get-cassoc 'e '((1 . a) (2 b c) (1 . d) (3) e)) (vle-get-cassoc 1.0 '((1 . a) (2 b c) (1 . d) (3) e))
(vle-get-cassoc nil '((1 . a) (2 b c) (1 . d) (3) e)) (vle-get-cassoc 1 nil) (vle-get-cassoc 1 5)
(vle-get-cassoc \"A\" '((\"a\" . 1))) (vle-get-cassoc 1 '((1 2) . 3)) (vle-get-cassoc '((1 . a) (2 b c) (1 . d) (3) e) 1)
(vle-get-cdrassoc 1 '((1 . a) (2 b c) (1 . d) (3) e)) (vle-get-cdrassoc 2 '((1 . a) (2 b c) (1 . d) (3) e))
(vle-get-cdrassoc 3 '((1 . a) (2 b c) (1 . d) (3) e)) (vle-get-cdrassoc 4 '((1 . a) (2 b c) (1 . d) (3) e))
(vle-get-cdrassoc 'e '((1 . a) (2 b c) (1 . d) (3) e)) (vle-get-cdrassoc 1.0 '((1 . a) (2 b c) (1 . d) (3) e))
(vle-get-cdrassoc nil '((1 . a) (2 b c) (1 . d) (3) e)) (vle-get-cdrassoc 1 nil) (vle-get-cdrassoc 1 5)
(vle-get-cdrassoc \"A\" '((\"a\" . 1))) (vle-get-cdrassoc 1 '((1 2) . 3)) (vle-get-cdrassoc '((1 . a) (2 b c) (1 . d) (3) e) 1)
(vle-get-cadrassoc 1 '((1 . a) (2 b c) (1 . d) (3) e)) (vle-get-cadrassoc 2 '((1 . a) (2 b c) (1 . d) (3) e))
(vle-get-cadrassoc 3 '((1 . a) (2 b c) (1 . d) (3) e)) (vle-get-cadrassoc 4 '((1 . a) (2 b c) (1 . d) (3) e))
(vle-get-cadrassoc 'e '((1 . a) (2 b c) (1 . d) (3) e)) (vle-get-cadrassoc 1.0 '((1 . a) (2 b c) (1 . d) (3) e))
(vle-get-cadrassoc nil '((1 . a) (2 b c) (1 . d) (3) e)) (vle-get-cadrassoc 1 nil) (vle-get-cadrassoc 1 5)
(vle-get-cadrassoc \"A\" '((\"a\" . 1))) (vle-get-cadrassoc 1 '((1 2) . 3)) (vle-get-cadrassoc '((1 . a) (2 b c) (1 . d) (3) e) 1)
(vle-set-cdrassoc 1 '((1 . a) (2 b c) (1 . d) (3) e) 'x) (vle-set-cdrassoc 2 '((1 . a) (2 b c) (1 . d) (3) e) 'x)
(vle-set-cdrassoc 3 '((1 . a) (2 b c) (1 . d) (3) e) 'x) (vle-set-cdrassoc 4 '((1 . a) (2 b c) (1 . d) (3) e) 'x)
(vle-set-cdrassoc nil '((1 . a) (2 b c) (1 . d) (3) e) 'x) (vle-set-cdrassoc 1 nil 'x) (vle-set-cdrassoc 1 5 'x)
(vle-set-cdrassoc 1 '((1 . 2)) nil) (vle-set-cdrassoc 1 '((1 . 2))) (vle-set-cassoc 1 '((1 . a) (2 b c) (1 . d) (3) e) 'x)
(vle-set-cassoc 2 '((1 . a) (2 b c) (1 . d) (3) e) 'x) (vle-set-cassoc 3 '((1 . a) (2 b c) (1 . d) (3) e) 'x)
(vle-set-cassoc 4 '((1 . a) (2 b c) (1 . d) (3) e) 'x) (vle-set-cassoc nil '((1 . a) (2 b c) (1 . d) (3) e) 'x)
(vle-set-cassoc 1 nil 'x) (vle-set-cassoc 1 5 'x) (vle-set-cassoc 1 '((1 . 2)) nil) (vle-set-cassoc 1 '((1 . 2)))
(vle-append '(1 2 3 2 4) 5) (vle-append '(1 2 3 2 4) nil) (vle-append '(1 2 3 2 4) '(5 6)) (vle-append nil 5)
(vle-append nil nil) (vle-append 5 6) (vle-append '(1 . 2) 3) (vle-append 5)"))
    (%added-functions-give :bricscad-v25 setup calls
                    "\"1\" \"ERROR\" \"ERROR\" \"ERROR\" \"1\" \"1\" \"2\" \"ERROR\" \"ERROR\" \"ERROR\" \"ERROR\" \"ERROR\" \"NIL\" \"ERROR\" \"ERROR\" \"ERROR\" \"ERROR\" \"ERROR\"
\"(X 2 3 2 4 )\" \"(1 2 X 2 4 )\" \"(1 2 3 2 X )\" \"(1 2 3 2 4 X )\" \"(1 2 3 2 4 NIL NIL NIL NIL X )\" \"(1 2 3 2 4 )\" \"ERROR\" \"ERROR\"
\"ERROR\" \"ERROR\" \"(X )\" \"ERROR\" \"(X 2 )\" \"(1 NIL 3 2 4 )\" \"ERROR\" \"ERROR\" \"(X 2 3 2 4 )\" \"(1 2 X 2 4 )\" \"(1 2 3 2 X )\"
\"(1 2 3 2 4 )\" \"(1 2 3 2 4 )\" \"(1 2 3 2 4 )\" \"ERROR\" \"ERROR\" \"ERROR\" \"ERROR\" \"NIL\" \"ERROR\" \"(X 2 )\" \"(1 NIL 3 2 4 )\" \"ERROR\"
\"ERROR\" \"(X 2 3 2 4 )\" \"(1 2 X 2 4 )\" \"(1 2 3 2 X )\" \"(1 2 3 2 4 )\" \"(1 2 3 2 4 )\" \"(1 2 3 2 4 )\" \"ERROR\" \"ERROR\" \"ERROR\"
\"ERROR\" \"NIL\" \"ERROR\" \"(X 2 )\" \"(1 NIL 3 2 4 )\" \"ERROR\" \"ERROR\" \"(2 3 2 4 )\" \"(1 2 2 4 )\" \"(1 2 3 2 )\" \"(1 2 3 2 4 )\"
\"(1 2 3 2 4 )\" \"ERROR\" \"ERROR\" \"ERROR\" \"NIL\" \"ERROR\" \"(2 . 3)\" \"ERROR\" \"(2 3 2 4 )\" \"(1 2 2 4 )\" \"(1 2 3 2 )\" \"(1 2 3 2 4 )\"
\"(1 2 3 2 4 )\" \"ERROR\" \"ERROR\" \"ERROR\" \"NIL\" \"ERROR\" \"(2 . 3)\" \"ERROR\" \"(A C D )\" \"(1 3 4 )\" \"(1 3 4 )\" \"(1 2 3 2 4 )\" \"(1 2 )\"
\"(\\\"A\\\" )\" \"(\\\"A\\\" \\\"A\\\" )\" \"(3 )\" \"NIL\" \"ERROR\" \"(2 3 )\" \"(1 2 . 3)\" \"(1.00000000 )\" \"ERROR\" \"ERROR\" \"(A C B D )\" \"(1 3 2 4 )\"
\"(1 3 2 4 )\" \"(1 2 3 2 4 )\" \"(1 2 NIL )\" \"(\\\"A\\\" \\\"A\\\" )\" \"(\\\"A\\\" \\\"A\\\" )\" \"(3 (1 2 ) )\" \"NIL\" \"ERROR\" \"(2 . 3)\" \"(1 2 . 3)\"
\"(1.00000000 )\" \"ERROR\" \"ERROR\" \"T\" \"T\" \"T\" \"NIL\" \"T\" \"T\" \"T\" \"T\" \"NIL\" \"ERROR\" \"T\" \"NIL\" \"T\" \"ERROR\" \"ERROR\" \"ERROR\" \"ERROR\"
\"ERROR\" \"ERROR\" \"ERROR\" \"ERROR\" \"ERROR\" \"ERROR\" \"ERROR\" \"ERROR\" \"ERROR\" \"ERROR\" \"ERROR\" \"ERROR\" \"ERROR\" \"T\" \"T\" \"T\" \"NIL\" \"T\"
\"T\" \"T\" \"T\" \"NIL\" \"ERROR\" \"T\" \"NIL\" \"T\" \"ERROR\" \"ERROR\" \"1\" \"(2 3 2 4 )\" \"NIL\" \"(2 3 2 4 )\" \"1\" \"(1 2 3 2 )\" \"NIL\" \"NIL\" \"ERROR\"
\"(1 )\" \"((1 ) )\" \"ERROR\" \"((1 ) (2 3 2 4 ) )\" \"((1 2 3 2 4 ) NIL )\" \"(NIL (1 2 3 2 4 ) )\" \"((1 2 3 2 ) (4 ) )\"
\"((1 ) (2 3 2 4 ) )\" \"((1 ) (NIL 2 ) )\" \"NIL\" \"ERROR\" \"(NIL (2 ) )\" \"(NIL (2 2 2 ) )\" \"ERROR\" \"(1 2 )\" \"(2 3 2 )\" \"ERROR\" \"NIL\"
\"(2 3 2 4 )\" \"(2 3 2 4 )\" \"(4 )\" \"NIL\" \"NIL\" \"(1 2 )\" \"ERROR\" \"ERROR\" \"ERROR\" \"NIL\" \"ERROR\" \"ERROR\" \"(1 2 )\" \"(1 3 4 5 5 )\"
\"(1 2 3 2 4 )\" \"(1 2 3 2 4 )\" \"NIL\" \"NIL\" \"(\\\"A\\\" \\\"A\\\" )\" \"((2 ) )\" \"ERROR\" \"ERROR\" \"(1 )\" \"(1 )\" \"(2 )\" \"(2 )\" \"NIL\" \"NIL\"
\"NIL\" \"(1 2 )\" \"NIL\" \"((1 ) )\" \"ERROR\" \"ERROR\" \"(2 3 )\" \"NIL\" \"(1 )\" \"(1 3 4 )\" \"(1 2 3 2 4 )\" \"NIL\" \"NIL\" \"NIL\" \"(\\\"A\\\" )\"
\"((2 ) )\" \"ERROR\" \"ERROR\" \"(1 )\" \"(1 )\" \"(2 )\" \"(1 2 3 4 5 )\" \"(1 2 3 4 )\" \"(1 2 3 4 )\" \"NIL\" \"(1 2 )\" \"(\\\"A\\\" \\\"A\\\" )\"
\"((1 ) (2 ) )\" \"ERROR\" \"ERROR\" \"(1 2 3 )\" \"(NIL 1 )\" \"(1 2 )\" \"A\" \"(B C )\" \"NIL\" \"ERROR\" \"ERROR\" \"A\" \"ERROR\" \"NIL\" \"ERROR\" \"NIL\"
\"(2 )\" \"ERROR\" \"NIL\" \"B\" \"NIL\" \"ERROR\" \"ERROR\" \"NIL\" \"ERROR\" \"NIL\" \"ERROR\" \"NIL\" \"2\" \"ERROR\" \"(A D )\" \"((B C ) )\" \"(NIL )\" \"NIL\"
\"NIL\" \"(A D )\" \"(NIL )\" \"ERROR\" \"ERROR\" \"NIL\" \"((2 ) )\" \"ERROR\" \"A\" \"(B C )\" \"NIL\" \"ERROR\" \"ERROR\" \"A\" \"ERROR\" \"NIL\" \"ERROR\"
\"NIL\" \"(2 )\" \"ERROR\" \"A\" \"(B C )\" \"NIL\" \"ERROR\" \"ERROR\" \"A\" \"ERROR\" \"NIL\" \"ERROR\" \"NIL\" \"(2 )\" \"ERROR\" \"A\" \"(B C )\" \"NIL\"
\"ERROR\" \"ERROR\" \"A\" \"ERROR\" \"NIL\" \"ERROR\" \"NIL\" \"(2 )\" \"ERROR\" \"NIL\" \"B\" \"NIL\" \"ERROR\" \"ERROR\" \"NIL\" \"ERROR\" \"NIL\" \"ERROR\" \"NIL\"
\"2\" \"ERROR\" \"((1 . X) (2 B C ) (1 . X) (3 ) E )\" \"((1 . A) (2 . X) (1 . D) (3 ) E )\" \"((1 . A) (2 B C ) (1 . D) (3 . X) E )\"
\"((1 . A) (2 B C ) (1 . D) (3 ) E )\" \"((1 . A) (2 B C ) (1 . D) (3 ) (NIL . X) )\" \"NIL\" \"ERROR\" \"((1 ) )\" \"ERROR\"
\"((1 . X) (2 B C ) (1 . X) (3 ) E )\" \"((1 . A) (2 . X) (1 . D) (3 ) E )\" \"((1 . A) (2 B C ) (1 . D) (3 . X) E )\"
\"((1 . A) (2 B C ) (1 . D) (3 ) E )\" \"((1 . A) (2 B C ) (1 . D) (3 ) (NIL . X) )\" \"NIL\" \"ERROR\" \"((1 ) )\" \"ERROR\"
\"(1 2 3 2 4 5 )\" \"(1 2 3 2 4 NIL )\" \"(1 2 3 2 4 (5 6 ) )\" \"(5 )\" \"(NIL )\" \"ERROR\" \"(1 3 )\" \"ERROR\"")))

(test numbers-and-vectors-of-bricscad-functions
  (let ((setup "(defun rf-p (rfp-x) (cond ((null rfp-x) \"nil\") ((= 'LIST (type rfp-x)) (rf-l rfp-x \"(\")) ((= 'ENAME (type rfp-x)) \"<ename>\") ((= 'VLA-OBJECT (type rfp-x)) (rf-v rfp-x))
  ((= 'variant (type rfp-x)) (strcat \"<v\" (itoa (vlax-variant-type rfp-x)) \" \" (rf-p (vlax-variant-value rfp-x)) \">\")) ((= 'safearray (type rfp-x)) (strcat \"<a \" (rf-p (vl-catch-all-apply 'vlax-safearray->list (cons rfp-x nil))) \">\"))
  ((vl-catch-all-error-p rfp-x) \"err\") ((= 'REAL (type rfp-x)) (rtos rfp-x 2 8)) (T (vl-prin1-to-string rfp-x))))
(defun rf-v (rfv-x / rfv-n) (setq rfv-n (vl-catch-all-apply 'vlax-get-property (list rfv-x 'ObjectName))) (if (vl-catch-all-error-p rfv-n) \"<vla>\" (strcat \"<\" rfv-n \">\")))
(defun rf-l (rfl-x rfl-s) (while (= 'LIST (type rfl-x)) (if rfl-x (setq rfl-s (strcat rfl-s (rf-p (car rfl-x)) \" \") rfl-x (cdr rfl-x)) (setq rfl-x 'rf-end))) (if (= rfl-x 'rf-end) (strcat rfl-s \")\") (if rfl-x (strcat rfl-s \". \" (rf-p rfl-x) \")\") (strcat rfl-s \")\"))))
(setvar \"CMDECHO\" 0) (setvar \"OSMODE\" 0) (setvar \"DIMZIN\" 0)

(entmake '((0 . \"LINE\") (8 . \"0\") (10 0.0 0.0 0.0) (11 3.0 4.0 0.0))) (setq rv-e (entlast) rv-s (ssget \"_X\") rv-v (vlax-make-variant 5) rv-a (vlax-make-safearray vlax-vbdouble '(0 . 2)) rv-o (vlax-ename->vla-object rv-e))")
        (calls "(vle-integerp 5) (vle-integerp 5.0) (vle-integerp \"a\") (vle-integerp nil) (vle-integerp 'a) (vle-integerp '(1 2))
(vle-integerp '(1.0 2 3)) (vle-integerp '(1 2 3 4)) (vle-integerp '(1)) (vle-integerp '(1 \"a\")) (vle-integerp '(1 2 . 3))
(vle-integerp T) (vle-integerp rv-e) (vle-integerp rv-s) (vle-integerp rv-v) (vle-integerp rv-a) (vle-integerp rv-o)
(vle-integerp) (vle-realp 5) (vle-realp 5.0) (vle-realp \"a\") (vle-realp nil) (vle-realp 'a) (vle-realp '(1 2))
(vle-realp '(1.0 2 3)) (vle-realp '(1 2 3 4)) (vle-realp '(1)) (vle-realp '(1 \"a\")) (vle-realp '(1 2 . 3)) (vle-realp T)
(vle-realp rv-e) (vle-realp rv-s) (vle-realp rv-v) (vle-realp rv-a) (vle-realp rv-o) (vle-realp) (vle-numberp 5)
(vle-numberp 5.0) (vle-numberp \"a\") (vle-numberp nil) (vle-numberp 'a) (vle-numberp '(1 2)) (vle-numberp '(1.0 2 3))
(vle-numberp '(1 2 3 4)) (vle-numberp '(1)) (vle-numberp '(1 \"a\")) (vle-numberp '(1 2 . 3)) (vle-numberp T) (vle-numberp rv-e)
(vle-numberp rv-s) (vle-numberp rv-v) (vle-numberp rv-a) (vle-numberp rv-o) (vle-numberp) (vle-stringp 5) (vle-stringp 5.0)
(vle-stringp \"a\") (vle-stringp nil) (vle-stringp 'a) (vle-stringp '(1 2)) (vle-stringp '(1.0 2 3)) (vle-stringp '(1 2 3 4))
(vle-stringp '(1)) (vle-stringp '(1 \"a\")) (vle-stringp '(1 2 . 3)) (vle-stringp T) (vle-stringp rv-e) (vle-stringp rv-s)
(vle-stringp rv-v) (vle-stringp rv-a) (vle-stringp rv-o) (vle-stringp) (vle-pointp 5) (vle-pointp 5.0) (vle-pointp \"a\")
(vle-pointp nil) (vle-pointp 'a) (vle-pointp '(1 2)) (vle-pointp '(1.0 2 3)) (vle-pointp '(1 2 3 4)) (vle-pointp '(1))
(vle-pointp '(1 \"a\")) (vle-pointp '(1 2 . 3)) (vle-pointp T) (vle-pointp rv-e) (vle-pointp rv-s) (vle-pointp rv-v)
(vle-pointp rv-a) (vle-pointp rv-o) (vle-pointp) (vle-enamep 5) (vle-enamep 5.0) (vle-enamep \"a\") (vle-enamep nil)
(vle-enamep 'a) (vle-enamep '(1 2)) (vle-enamep '(1.0 2 3)) (vle-enamep '(1 2 3 4)) (vle-enamep '(1)) (vle-enamep '(1 \"a\"))
(vle-enamep '(1 2 . 3)) (vle-enamep T) (vle-enamep rv-e) (vle-enamep rv-s) (vle-enamep rv-v) (vle-enamep rv-a) (vle-enamep rv-o)
(vle-enamep) (vle-picksetp 5) (vle-picksetp 5.0) (vle-picksetp \"a\") (vle-picksetp nil) (vle-picksetp 'a) (vle-picksetp '(1 2))
(vle-picksetp '(1.0 2 3)) (vle-picksetp '(1 2 3 4)) (vle-picksetp '(1)) (vle-picksetp '(1 \"a\")) (vle-picksetp '(1 2 . 3))
(vle-picksetp T) (vle-picksetp rv-e) (vle-picksetp rv-s) (vle-picksetp rv-v) (vle-picksetp rv-a) (vle-picksetp rv-o)
(vle-picksetp) (vle-variantp 5) (vle-variantp 5.0) (vle-variantp \"a\") (vle-variantp nil) (vle-variantp 'a) (vle-variantp '(1 2))
(vle-variantp '(1.0 2 3)) (vle-variantp '(1 2 3 4)) (vle-variantp '(1)) (vle-variantp '(1 \"a\")) (vle-variantp '(1 2 . 3))
(vle-variantp T) (vle-variantp rv-e) (vle-variantp rv-s) (vle-variantp rv-v) (vle-variantp rv-a) (vle-variantp rv-o)
(vle-variantp) (vle-safearrayp 5) (vle-safearrayp 5.0) (vle-safearrayp \"a\") (vle-safearrayp nil) (vle-safearrayp 'a)
(vle-safearrayp '(1 2)) (vle-safearrayp '(1.0 2 3)) (vle-safearrayp '(1 2 3 4)) (vle-safearrayp '(1)) (vle-safearrayp '(1 \"a\"))
(vle-safearrayp '(1 2 . 3)) (vle-safearrayp T) (vle-safearrayp rv-e) (vle-safearrayp rv-s) (vle-safearrayp rv-v)
(vle-safearrayp rv-a) (vle-safearrayp rv-o) (vle-safearrayp) (vle-vlaobjectp 5) (vle-vlaobjectp 5.0) (vle-vlaobjectp \"a\")
(vle-vlaobjectp nil) (vle-vlaobjectp 'a) (vle-vlaobjectp '(1 2)) (vle-vlaobjectp '(1.0 2 3)) (vle-vlaobjectp '(1 2 3 4))
(vle-vlaobjectp '(1)) (vle-vlaobjectp '(1 \"a\")) (vle-vlaobjectp '(1 2 . 3)) (vle-vlaobjectp T) (vle-vlaobjectp rv-e)
(vle-vlaobjectp rv-s) (vle-vlaobjectp rv-v) (vle-vlaobjectp rv-a) (vle-vlaobjectp rv-o) (vle-vlaobjectp) (vle-filep 5)
(vle-filep 5.0) (vle-filep \"a\") (vle-filep nil) (vle-filep 'a) (vle-filep '(1 2)) (vle-filep '(1.0 2 3)) (vle-filep '(1 2 3 4))
(vle-filep '(1)) (vle-filep '(1 \"a\")) (vle-filep '(1 2 . 3)) (vle-filep T) (vle-filep rv-e) (vle-filep rv-s) (vle-filep rv-v)
(vle-filep rv-a) (vle-filep rv-o) (vle-filep) (vle-ceiling 2.5) (vle-ceiling 3.5) (vle-ceiling -2.5) (vle-ceiling 2.4)
(vle-ceiling -2.4) (vle-ceiling 0) (vle-ceiling 7) (vle-ceiling -0.2) (vle-ceiling 0.5) (vle-ceiling -0.5) (vle-ceiling 1e10)
(vle-ceiling 3000000000.5) (vle-ceiling 1e20) (vle-ceiling nil) (vle-ceiling \"2\") (vle-floor 2.5) (vle-floor 3.5)
(vle-floor -2.5) (vle-floor 2.4) (vle-floor -2.4) (vle-floor 0) (vle-floor 7) (vle-floor -0.2) (vle-floor 0.5) (vle-floor -0.5)
(vle-floor 1e10) (vle-floor 3000000000.5) (vle-floor 1e20) (vle-floor nil) (vle-floor \"2\") (vle-round 2.5) (vle-round 3.5)
(vle-round -2.5) (vle-round 2.4) (vle-round -2.4) (vle-round 0) (vle-round 7) (vle-round -0.2) (vle-round 0.5) (vle-round -0.5)
(vle-round 1e10) (vle-round 3000000000.5) (vle-round 1e20) (vle-round nil) (vle-round \"2\") (vle-roundto 2.345 2)
(vle-roundto 2.355 2) (vle-roundto -2.345 2) (vle-roundto 1234.5 -2) (vle-roundto 1250 -2) (vle-roundto 2.5 0)
(vle-roundto 3.5 0) (vle-roundto 7 2) (vle-roundto 2.345 1.5) (vle-roundto 2.345 nil) (vle-roundto nil 2)
(vle-roundto 2.345 0.01) (vle-roundto 17 5) (vle-roundto 2.345) (vle-atoi32 \"12\") (vle-atoi32 \"-12\") (vle-atoi32 \"2147483647\")
(vle-atoi32 \"2147483648\") (vle-atoi32 \"4294967295\") (vle-atoi32 \"-2147483649\") (vle-atoi32 \"9999999999\") (vle-atoi32 \"abc\")
(vle-atoi32 \"12abc\") (vle-atoi32 \" 12\") (vle-atoi32 \"\") (vle-atoi32 \"1.9\") (vle-atoi32 5) (vle-atoi32 nil) (vle-itoa32 12)
(vle-int64to32 12) (vle-itoa32 -12) (vle-int64to32 -12) (vle-itoa32 2147483647) (vle-int64to32 2147483647)
(vle-itoa32 -2147483648) (vle-int64to32 -2147483648) (vle-itoa32 5.0) (vle-int64to32 5.0) (vle-itoa32 5.7) (vle-int64to32 5.7)
(vle-itoa32 nil) (vle-int64to32 nil) (vle-itoa32 \"5\") (vle-int64to32 \"5\") (vle-itoa32 3e9) (vle-int64to32 3e9) (vle-tan 0)
(vle-tan 1.0) (vle-tan (/ pi 4)) (vle-tan (/ pi 2)) (vle-tan pi) (vle-tan nil) (vle-tan \"a\") (vle-tan -1.0) (vle-aci2rgb nil)
(vle-rgb2aci nil) (vle-aci2rgb 0) (vle-rgb2aci 0) (vle-aci2rgb 1) (vle-rgb2aci 1) (vle-aci2rgb 7) (vle-rgb2aci 7)
(vle-aci2rgb 8) (vle-rgb2aci 8) (vle-aci2rgb 10) (vle-rgb2aci 10) (vle-aci2rgb 55) (vle-rgb2aci 55) (vle-aci2rgb 255)
(vle-rgb2aci 255) (vle-aci2rgb 256) (vle-rgb2aci 256) (vle-aci2rgb 257) (vle-rgb2aci 257) (vle-aci2rgb -1) (vle-rgb2aci -1)
(vle-aci2rgb 300) (vle-rgb2aci 300) (vle-aci2rgb 1.0) (vle-rgb2aci 1.0) (vle-aci2rgb \"1\") (vle-rgb2aci \"1\")
(vle-rgb2aci 255 0 0) (vle-rgb2aci 0 0 0) (vle-rgb2aci 255 255 255) (vle-rgb2aci 10 20 30) (vle-rgb2aci 256 0 0)
(vle-rgb2aci -1 0 0) (vle-rgb2aci 255 0) (vle-rgb2aci '(255 0 0)) (vle-rgb2aci 16711680) (vle-rgb2aci 16777215)
(vle-rgb2aci 65280) (vle-rgb2aci 1.0 2.0 3.0) (vle-vector-get '(1.0 2.0 3.0) '(4.0 6.0 3.0))
(vle-vector-get '(4.0 6.0 3.0) '(1.0 2.0 3.0)) (vle-vector-get '(1.0 2.0 3.0) '(1 2)) (vle-vector-get '(1 2) '(1.0 2.0 3.0))
(vle-vector-get '(1.0 2.0 3.0) '(2.0 4.0 6.0)) (vle-vector-get '(1.0 2.0 3.0) '(0.0 0.0 0.0))
(vle-vector-get '(0.0 0.0 0.0) '(0.0 0.0 0.0)) (vle-vector-get '(0.0 0.0 1.0) '(-1.0 0.0 0.0))
(vle-vector-get '(-1.0 0.0 0.0) '(0.0 0.0 1.0)) (vle-vector-get nil '(1.0 2.0 3.0)) (vle-vector-get '(1.0 2.0 3.0) nil)
(vle-vector-get 5 '(1.0 2.0 3.0)) (vle-vector-get '(1.0) '(1.0 2.0 3.0)) (vle-vector-get '(1.0 2.0 3.0 4.0) '(1.0 2.0 3.0))
(vle-vector-get '(1.0 \"a\" 2.0) '(1.0 2.0 3.0)) (vle-vector-get '(0.0 0.0 1.0) '(1e-9 0.0 0.0))
(vle-vector-get '(0.0 0.0 1.0) '(0.0 0.0 1.0)) (vle-vector-get '(-1.0 0.0 0.0) '(1e-9 0.0 0.0)) (vle-vector-get '(1.0 2.0 3.0))
(vle-vector-add '(1.0 2.0 3.0) '(4.0 6.0 3.0)) (vle-vector-add '(4.0 6.0 3.0) '(1.0 2.0 3.0))
(vle-vector-add '(1.0 2.0 3.0) '(1 2)) (vle-vector-add '(1 2) '(1.0 2.0 3.0)) (vle-vector-add '(1.0 2.0 3.0) '(2.0 4.0 6.0))
(vle-vector-add '(1.0 2.0 3.0) '(0.0 0.0 0.0)) (vle-vector-add '(0.0 0.0 0.0) '(0.0 0.0 0.0))
(vle-vector-add '(0.0 0.0 1.0) '(-1.0 0.0 0.0)) (vle-vector-add '(-1.0 0.0 0.0) '(0.0 0.0 1.0))
(vle-vector-add nil '(1.0 2.0 3.0)) (vle-vector-add '(1.0 2.0 3.0) nil) (vle-vector-add 5 '(1.0 2.0 3.0))
(vle-vector-add '(1.0) '(1.0 2.0 3.0)) (vle-vector-add '(1.0 2.0 3.0 4.0) '(1.0 2.0 3.0))
(vle-vector-add '(1.0 \"a\" 2.0) '(1.0 2.0 3.0)) (vle-vector-add '(0.0 0.0 1.0) '(1e-9 0.0 0.0))
(vle-vector-add '(0.0 0.0 1.0) '(0.0 0.0 1.0)) (vle-vector-add '(-1.0 0.0 0.0) '(1e-9 0.0 0.0)) (vle-vector-add '(1.0 2.0 3.0))
(vle-vector-sub '(1.0 2.0 3.0) '(4.0 6.0 3.0)) (vle-vector-sub '(4.0 6.0 3.0) '(1.0 2.0 3.0))
(vle-vector-sub '(1.0 2.0 3.0) '(1 2)) (vle-vector-sub '(1 2) '(1.0 2.0 3.0)) (vle-vector-sub '(1.0 2.0 3.0) '(2.0 4.0 6.0))
(vle-vector-sub '(1.0 2.0 3.0) '(0.0 0.0 0.0)) (vle-vector-sub '(0.0 0.0 0.0) '(0.0 0.0 0.0))
(vle-vector-sub '(0.0 0.0 1.0) '(-1.0 0.0 0.0)) (vle-vector-sub '(-1.0 0.0 0.0) '(0.0 0.0 1.0))
(vle-vector-sub nil '(1.0 2.0 3.0)) (vle-vector-sub '(1.0 2.0 3.0) nil) (vle-vector-sub 5 '(1.0 2.0 3.0))
(vle-vector-sub '(1.0) '(1.0 2.0 3.0)) (vle-vector-sub '(1.0 2.0 3.0 4.0) '(1.0 2.0 3.0))
(vle-vector-sub '(1.0 \"a\" 2.0) '(1.0 2.0 3.0)) (vle-vector-sub '(0.0 0.0 1.0) '(1e-9 0.0 0.0))
(vle-vector-sub '(0.0 0.0 1.0) '(0.0 0.0 1.0)) (vle-vector-sub '(-1.0 0.0 0.0) '(1e-9 0.0 0.0)) (vle-vector-sub '(1.0 2.0 3.0))
(vle-vector-midpoint '(1.0 2.0 3.0) '(4.0 6.0 3.0)) (vle-vector-midpoint '(4.0 6.0 3.0) '(1.0 2.0 3.0))
(vle-vector-midpoint '(1.0 2.0 3.0) '(1 2)) (vle-vector-midpoint '(1 2) '(1.0 2.0 3.0))
(vle-vector-midpoint '(1.0 2.0 3.0) '(2.0 4.0 6.0)) (vle-vector-midpoint '(1.0 2.0 3.0) '(0.0 0.0 0.0))
(vle-vector-midpoint '(0.0 0.0 0.0) '(0.0 0.0 0.0)) (vle-vector-midpoint '(0.0 0.0 1.0) '(-1.0 0.0 0.0))
(vle-vector-midpoint '(-1.0 0.0 0.0) '(0.0 0.0 1.0)) (vle-vector-midpoint nil '(1.0 2.0 3.0))
(vle-vector-midpoint '(1.0 2.0 3.0) nil) (vle-vector-midpoint 5 '(1.0 2.0 3.0)) (vle-vector-midpoint '(1.0) '(1.0 2.0 3.0))
(vle-vector-midpoint '(1.0 2.0 3.0 4.0) '(1.0 2.0 3.0)) (vle-vector-midpoint '(1.0 \"a\" 2.0) '(1.0 2.0 3.0))
(vle-vector-midpoint '(0.0 0.0 1.0) '(1e-9 0.0 0.0)) (vle-vector-midpoint '(0.0 0.0 1.0) '(0.0 0.0 1.0))
(vle-vector-midpoint '(-1.0 0.0 0.0) '(1e-9 0.0 0.0)) (vle-vector-midpoint '(1.0 2.0 3.0))
(vle-vector-dotproduct '(1.0 2.0 3.0) '(4.0 6.0 3.0)) (vle-vector-dotproduct '(4.0 6.0 3.0) '(1.0 2.0 3.0))
(vle-vector-dotproduct '(1.0 2.0 3.0) '(1 2)) (vle-vector-dotproduct '(1 2) '(1.0 2.0 3.0))
(vle-vector-dotproduct '(1.0 2.0 3.0) '(2.0 4.0 6.0)) (vle-vector-dotproduct '(1.0 2.0 3.0) '(0.0 0.0 0.0))
(vle-vector-dotproduct '(0.0 0.0 0.0) '(0.0 0.0 0.0)) (vle-vector-dotproduct '(0.0 0.0 1.0) '(-1.0 0.0 0.0))
(vle-vector-dotproduct '(-1.0 0.0 0.0) '(0.0 0.0 1.0)) (vle-vector-dotproduct nil '(1.0 2.0 3.0))
(vle-vector-dotproduct '(1.0 2.0 3.0) nil) (vle-vector-dotproduct 5 '(1.0 2.0 3.0))
(vle-vector-dotproduct '(1.0) '(1.0 2.0 3.0)) (vle-vector-dotproduct '(1.0 2.0 3.0 4.0) '(1.0 2.0 3.0))
(vle-vector-dotproduct '(1.0 \"a\" 2.0) '(1.0 2.0 3.0)) (vle-vector-dotproduct '(0.0 0.0 1.0) '(1e-9 0.0 0.0))
(vle-vector-dotproduct '(0.0 0.0 1.0) '(0.0 0.0 1.0)) (vle-vector-dotproduct '(-1.0 0.0 0.0) '(1e-9 0.0 0.0))
(vle-vector-dotproduct '(1.0 2.0 3.0)) (vle-vector-crossproduct '(1.0 2.0 3.0) '(4.0 6.0 3.0))
(vle-vector-crossproduct '(4.0 6.0 3.0) '(1.0 2.0 3.0)) (vle-vector-crossproduct '(1.0 2.0 3.0) '(1 2))
(vle-vector-crossproduct '(1 2) '(1.0 2.0 3.0)) (vle-vector-crossproduct '(1.0 2.0 3.0) '(2.0 4.0 6.0))
(vle-vector-crossproduct '(1.0 2.0 3.0) '(0.0 0.0 0.0)) (vle-vector-crossproduct '(0.0 0.0 0.0) '(0.0 0.0 0.0))
(vle-vector-crossproduct '(0.0 0.0 1.0) '(-1.0 0.0 0.0)) (vle-vector-crossproduct '(-1.0 0.0 0.0) '(0.0 0.0 1.0))
(vle-vector-crossproduct nil '(1.0 2.0 3.0)) (vle-vector-crossproduct '(1.0 2.0 3.0) nil)
(vle-vector-crossproduct 5 '(1.0 2.0 3.0)) (vle-vector-crossproduct '(1.0) '(1.0 2.0 3.0))
(vle-vector-crossproduct '(1.0 2.0 3.0 4.0) '(1.0 2.0 3.0)) (vle-vector-crossproduct '(1.0 \"a\" 2.0) '(1.0 2.0 3.0))
(vle-vector-crossproduct '(0.0 0.0 1.0) '(1e-9 0.0 0.0)) (vle-vector-crossproduct '(0.0 0.0 1.0) '(0.0 0.0 1.0))
(vle-vector-crossproduct '(-1.0 0.0 0.0) '(1e-9 0.0 0.0)) (vle-vector-crossproduct '(1.0 2.0 3.0))
(vle-vector-angleto '(1.0 2.0 3.0) '(4.0 6.0 3.0)) (vle-vector-angleto '(4.0 6.0 3.0) '(1.0 2.0 3.0))
(vle-vector-angleto '(1.0 2.0 3.0) '(1 2)) (vle-vector-angleto '(1 2) '(1.0 2.0 3.0))
(vle-vector-angleto '(1.0 2.0 3.0) '(2.0 4.0 6.0)) (vle-vector-angleto '(1.0 2.0 3.0) '(0.0 0.0 0.0))
(vle-vector-angleto '(0.0 0.0 0.0) '(0.0 0.0 0.0)) (vle-vector-angleto '(0.0 0.0 1.0) '(-1.0 0.0 0.0))
(vle-vector-angleto '(-1.0 0.0 0.0) '(0.0 0.0 1.0)) (vle-vector-angleto nil '(1.0 2.0 3.0))
(vle-vector-angleto '(1.0 2.0 3.0) nil) (vle-vector-angleto 5 '(1.0 2.0 3.0)) (vle-vector-angleto '(1.0) '(1.0 2.0 3.0))
(vle-vector-angleto '(1.0 2.0 3.0 4.0) '(1.0 2.0 3.0)) (vle-vector-angleto '(1.0 \"a\" 2.0) '(1.0 2.0 3.0))
(vle-vector-angleto '(0.0 0.0 1.0) '(1e-9 0.0 0.0)) (vle-vector-angleto '(0.0 0.0 1.0) '(0.0 0.0 1.0))
(vle-vector-angleto '(-1.0 0.0 0.0) '(1e-9 0.0 0.0)) (vle-vector-angleto '(1.0 2.0 3.0))
(vle-vector-isequal '(1.0 2.0 3.0) '(4.0 6.0 3.0)) (vle-vector-isequal '(4.0 6.0 3.0) '(1.0 2.0 3.0))
(vle-vector-isequal '(1.0 2.0 3.0) '(1 2)) (vle-vector-isequal '(1 2) '(1.0 2.0 3.0))
(vle-vector-isequal '(1.0 2.0 3.0) '(2.0 4.0 6.0)) (vle-vector-isequal '(1.0 2.0 3.0) '(0.0 0.0 0.0))
(vle-vector-isequal '(0.0 0.0 0.0) '(0.0 0.0 0.0)) (vle-vector-isequal '(0.0 0.0 1.0) '(-1.0 0.0 0.0))
(vle-vector-isequal '(-1.0 0.0 0.0) '(0.0 0.0 1.0)) (vle-vector-isequal nil '(1.0 2.0 3.0))
(vle-vector-isequal '(1.0 2.0 3.0) nil) (vle-vector-isequal 5 '(1.0 2.0 3.0)) (vle-vector-isequal '(1.0) '(1.0 2.0 3.0))
(vle-vector-isequal '(1.0 2.0 3.0 4.0) '(1.0 2.0 3.0)) (vle-vector-isequal '(1.0 \"a\" 2.0) '(1.0 2.0 3.0))
(vle-vector-isequal '(0.0 0.0 1.0) '(1e-9 0.0 0.0)) (vle-vector-isequal '(0.0 0.0 1.0) '(0.0 0.0 1.0))
(vle-vector-isequal '(-1.0 0.0 0.0) '(1e-9 0.0 0.0)) (vle-vector-isequal '(1.0 2.0 3.0))
(vle-vector-isparallel '(1.0 2.0 3.0) '(4.0 6.0 3.0)) (vle-vector-isparallel '(4.0 6.0 3.0) '(1.0 2.0 3.0))
(vle-vector-isparallel '(1.0 2.0 3.0) '(1 2)) (vle-vector-isparallel '(1 2) '(1.0 2.0 3.0))
(vle-vector-isparallel '(1.0 2.0 3.0) '(2.0 4.0 6.0)) (vle-vector-isparallel '(1.0 2.0 3.0) '(0.0 0.0 0.0))
(vle-vector-isparallel '(0.0 0.0 0.0) '(0.0 0.0 0.0)) (vle-vector-isparallel '(0.0 0.0 1.0) '(-1.0 0.0 0.0))
(vle-vector-isparallel '(-1.0 0.0 0.0) '(0.0 0.0 1.0)) (vle-vector-isparallel nil '(1.0 2.0 3.0))
(vle-vector-isparallel '(1.0 2.0 3.0) nil) (vle-vector-isparallel 5 '(1.0 2.0 3.0))
(vle-vector-isparallel '(1.0) '(1.0 2.0 3.0)) (vle-vector-isparallel '(1.0 2.0 3.0 4.0) '(1.0 2.0 3.0))
(vle-vector-isparallel '(1.0 \"a\" 2.0) '(1.0 2.0 3.0)) (vle-vector-isparallel '(0.0 0.0 1.0) '(1e-9 0.0 0.0))
(vle-vector-isparallel '(0.0 0.0 1.0) '(0.0 0.0 1.0)) (vle-vector-isparallel '(-1.0 0.0 0.0) '(1e-9 0.0 0.0))
(vle-vector-isparallel '(1.0 2.0 3.0)) (vle-vector-iscodirectional '(1.0 2.0 3.0) '(4.0 6.0 3.0))
(vle-vector-iscodirectional '(4.0 6.0 3.0) '(1.0 2.0 3.0)) (vle-vector-iscodirectional '(1.0 2.0 3.0) '(1 2))
(vle-vector-iscodirectional '(1 2) '(1.0 2.0 3.0)) (vle-vector-iscodirectional '(1.0 2.0 3.0) '(2.0 4.0 6.0))
(vle-vector-iscodirectional '(1.0 2.0 3.0) '(0.0 0.0 0.0)) (vle-vector-iscodirectional '(0.0 0.0 0.0) '(0.0 0.0 0.0))
(vle-vector-iscodirectional '(0.0 0.0 1.0) '(-1.0 0.0 0.0)) (vle-vector-iscodirectional '(-1.0 0.0 0.0) '(0.0 0.0 1.0))
(vle-vector-iscodirectional nil '(1.0 2.0 3.0)) (vle-vector-iscodirectional '(1.0 2.0 3.0) nil)
(vle-vector-iscodirectional 5 '(1.0 2.0 3.0)) (vle-vector-iscodirectional '(1.0) '(1.0 2.0 3.0))
(vle-vector-iscodirectional '(1.0 2.0 3.0 4.0) '(1.0 2.0 3.0)) (vle-vector-iscodirectional '(1.0 \"a\" 2.0) '(1.0 2.0 3.0))
(vle-vector-iscodirectional '(0.0 0.0 1.0) '(1e-9 0.0 0.0)) (vle-vector-iscodirectional '(0.0 0.0 1.0) '(0.0 0.0 1.0))
(vle-vector-iscodirectional '(-1.0 0.0 0.0) '(1e-9 0.0 0.0)) (vle-vector-iscodirectional '(1.0 2.0 3.0))
(vle-vector-isperpendicular '(1.0 2.0 3.0) '(4.0 6.0 3.0)) (vle-vector-isperpendicular '(4.0 6.0 3.0) '(1.0 2.0 3.0))
(vle-vector-isperpendicular '(1.0 2.0 3.0) '(1 2)) (vle-vector-isperpendicular '(1 2) '(1.0 2.0 3.0))
(vle-vector-isperpendicular '(1.0 2.0 3.0) '(2.0 4.0 6.0)) (vle-vector-isperpendicular '(1.0 2.0 3.0) '(0.0 0.0 0.0))
(vle-vector-isperpendicular '(0.0 0.0 0.0) '(0.0 0.0 0.0)) (vle-vector-isperpendicular '(0.0 0.0 1.0) '(-1.0 0.0 0.0))
(vle-vector-isperpendicular '(-1.0 0.0 0.0) '(0.0 0.0 1.0)) (vle-vector-isperpendicular nil '(1.0 2.0 3.0))
(vle-vector-isperpendicular '(1.0 2.0 3.0) nil) (vle-vector-isperpendicular 5 '(1.0 2.0 3.0))
(vle-vector-isperpendicular '(1.0) '(1.0 2.0 3.0)) (vle-vector-isperpendicular '(1.0 2.0 3.0 4.0) '(1.0 2.0 3.0))
(vle-vector-isperpendicular '(1.0 \"a\" 2.0) '(1.0 2.0 3.0)) (vle-vector-isperpendicular '(0.0 0.0 1.0) '(1e-9 0.0 0.0))
(vle-vector-isperpendicular '(0.0 0.0 1.0) '(0.0 0.0 1.0)) (vle-vector-isperpendicular '(-1.0 0.0 0.0) '(1e-9 0.0 0.0))
(vle-vector-isperpendicular '(1.0 2.0 3.0)) (vle-vector-isequal '(0.0 0.0 1.0) '(0.0 0.0 1.00000000001))
(vle-vector-isparallel '(0.0 0.0 1.0) '(0.0 0.0 1.00000000001))
(vle-vector-iscodirectional '(0.0 0.0 1.0) '(0.0 0.0 1.00000000001)) (vle-vector-isequal '(0.0 0.0 1.0) '(0.0 0.0 1.000001))
(vle-vector-isparallel '(0.0 0.0 1.0) '(0.0 0.0 1.000001)) (vle-vector-isparallel '(0.0 0.0 1.0) '(0.0 0.0 -2.0))
(vle-vector-iscodirectional '(0.0 0.0 1.0) '(0.0 0.0 -2.0)) (vle-vector-negate '(1.0 2.0 3.0))
(vle-vector-negate '(4.0 6.0 3.0)) (vle-vector-negate '(1 2)) (vle-vector-negate '(2.0 4.0 6.0))
(vle-vector-negate '(0.0 0.0 0.0)) (vle-vector-negate '(0.0 0.0 1.0)) (vle-vector-negate '(-1.0 0.0 0.0))
(vle-vector-negate nil) (vle-vector-negate 5) (vle-vector-negate '(1.0)) (vle-vector-negate '(1.0 2.0 3.0 4.0))
(vle-vector-negate '(1.0 \"a\" 2.0)) (vle-vector-negate '(1e-9 0.0 0.0)) (vle-vector-negate '(1e-12 0.0 0.0))
(vle-vector-negate '(1.0 0.0 0.0)) (vle-vector-negate '(0.0 1.0 0.0)) (vle-vector-negate '(0.0 0.0 -1.0))
(vle-vector-negate '(0.01 0.01 1.0)) (vle-vector-negate '(5.0 0.0 0.0)) (vle-vector-normalise '(1.0 2.0 3.0))
(vle-vector-normalise '(4.0 6.0 3.0)) (vle-vector-normalise '(1 2)) (vle-vector-normalise '(2.0 4.0 6.0))
(vle-vector-normalise '(0.0 0.0 0.0)) (vle-vector-normalise '(0.0 0.0 1.0)) (vle-vector-normalise '(-1.0 0.0 0.0))
(vle-vector-normalise nil) (vle-vector-normalise 5) (vle-vector-normalise '(1.0)) (vle-vector-normalise '(1.0 2.0 3.0 4.0))
(vle-vector-normalise '(1.0 \"a\" 2.0)) (vle-vector-normalise '(1e-9 0.0 0.0)) (vle-vector-normalise '(1e-12 0.0 0.0))
(vle-vector-normalise '(1.0 0.0 0.0)) (vle-vector-normalise '(0.0 1.0 0.0)) (vle-vector-normalise '(0.0 0.0 -1.0))
(vle-vector-normalise '(0.01 0.01 1.0)) (vle-vector-normalise '(5.0 0.0 0.0)) (vle-vector-length '(1.0 2.0 3.0))
(vle-vector-length '(4.0 6.0 3.0)) (vle-vector-length '(1 2)) (vle-vector-length '(2.0 4.0 6.0))
(vle-vector-length '(0.0 0.0 0.0)) (vle-vector-length '(0.0 0.0 1.0)) (vle-vector-length '(-1.0 0.0 0.0))
(vle-vector-length nil) (vle-vector-length 5) (vle-vector-length '(1.0)) (vle-vector-length '(1.0 2.0 3.0 4.0))
(vle-vector-length '(1.0 \"a\" 2.0)) (vle-vector-length '(1e-9 0.0 0.0)) (vle-vector-length '(1e-12 0.0 0.0))
(vle-vector-length '(1.0 0.0 0.0)) (vle-vector-length '(0.0 1.0 0.0)) (vle-vector-length '(0.0 0.0 -1.0))
(vle-vector-length '(0.01 0.01 1.0)) (vle-vector-length '(5.0 0.0 0.0)) (vle-vector-length2d '(1.0 2.0 3.0))
(vle-vector-length2d '(4.0 6.0 3.0)) (vle-vector-length2d '(1 2)) (vle-vector-length2d '(2.0 4.0 6.0))
(vle-vector-length2d '(0.0 0.0 0.0)) (vle-vector-length2d '(0.0 0.0 1.0)) (vle-vector-length2d '(-1.0 0.0 0.0))
(vle-vector-length2d nil) (vle-vector-length2d 5) (vle-vector-length2d '(1.0)) (vle-vector-length2d '(1.0 2.0 3.0 4.0))
(vle-vector-length2d '(1.0 \"a\" 2.0)) (vle-vector-length2d '(1e-9 0.0 0.0)) (vle-vector-length2d '(1e-12 0.0 0.0))
(vle-vector-length2d '(1.0 0.0 0.0)) (vle-vector-length2d '(0.0 1.0 0.0)) (vle-vector-length2d '(0.0 0.0 -1.0))
(vle-vector-length2d '(0.01 0.01 1.0)) (vle-vector-length2d '(5.0 0.0 0.0)) (vle-vector-length2dxz '(1.0 2.0 3.0))
(vle-vector-length2dxz '(4.0 6.0 3.0)) (vle-vector-length2dxz '(1 2)) (vle-vector-length2dxz '(2.0 4.0 6.0))
(vle-vector-length2dxz '(0.0 0.0 0.0)) (vle-vector-length2dxz '(0.0 0.0 1.0)) (vle-vector-length2dxz '(-1.0 0.0 0.0))
(vle-vector-length2dxz nil) (vle-vector-length2dxz 5) (vle-vector-length2dxz '(1.0)) (vle-vector-length2dxz '(1.0 2.0 3.0 4.0))
(vle-vector-length2dxz '(1.0 \"a\" 2.0)) (vle-vector-length2dxz '(1e-9 0.0 0.0)) (vle-vector-length2dxz '(1e-12 0.0 0.0))
(vle-vector-length2dxz '(1.0 0.0 0.0)) (vle-vector-length2dxz '(0.0 1.0 0.0)) (vle-vector-length2dxz '(0.0 0.0 -1.0))
(vle-vector-length2dxz '(0.01 0.01 1.0)) (vle-vector-length2dxz '(5.0 0.0 0.0)) (vle-vector-length2dyz '(1.0 2.0 3.0))
(vle-vector-length2dyz '(4.0 6.0 3.0)) (vle-vector-length2dyz '(1 2)) (vle-vector-length2dyz '(2.0 4.0 6.0))
(vle-vector-length2dyz '(0.0 0.0 0.0)) (vle-vector-length2dyz '(0.0 0.0 1.0)) (vle-vector-length2dyz '(-1.0 0.0 0.0))
(vle-vector-length2dyz nil) (vle-vector-length2dyz 5) (vle-vector-length2dyz '(1.0)) (vle-vector-length2dyz '(1.0 2.0 3.0 4.0))
(vle-vector-length2dyz '(1.0 \"a\" 2.0)) (vle-vector-length2dyz '(1e-9 0.0 0.0)) (vle-vector-length2dyz '(1e-12 0.0 0.0))
(vle-vector-length2dyz '(1.0 0.0 0.0)) (vle-vector-length2dyz '(0.0 1.0 0.0)) (vle-vector-length2dyz '(0.0 0.0 -1.0))
(vle-vector-length2dyz '(0.01 0.01 1.0)) (vle-vector-length2dyz '(5.0 0.0 0.0)) (vle-vector-isunitlength '(1.0 2.0 3.0))
(vle-vector-isunitlength '(4.0 6.0 3.0)) (vle-vector-isunitlength '(1 2)) (vle-vector-isunitlength '(2.0 4.0 6.0))
(vle-vector-isunitlength '(0.0 0.0 0.0)) (vle-vector-isunitlength '(0.0 0.0 1.0)) (vle-vector-isunitlength '(-1.0 0.0 0.0))
(vle-vector-isunitlength nil) (vle-vector-isunitlength 5) (vle-vector-isunitlength '(1.0))
(vle-vector-isunitlength '(1.0 2.0 3.0 4.0)) (vle-vector-isunitlength '(1.0 \"a\" 2.0)) (vle-vector-isunitlength '(1e-9 0.0 0.0))
(vle-vector-isunitlength '(1e-12 0.0 0.0)) (vle-vector-isunitlength '(1.0 0.0 0.0)) (vle-vector-isunitlength '(0.0 1.0 0.0))
(vle-vector-isunitlength '(0.0 0.0 -1.0)) (vle-vector-isunitlength '(0.01 0.01 1.0)) (vle-vector-isunitlength '(5.0 0.0 0.0))
(vle-vector-iszerolength '(1.0 2.0 3.0)) (vle-vector-iszerolength '(4.0 6.0 3.0)) (vle-vector-iszerolength '(1 2))
(vle-vector-iszerolength '(2.0 4.0 6.0)) (vle-vector-iszerolength '(0.0 0.0 0.0)) (vle-vector-iszerolength '(0.0 0.0 1.0))
(vle-vector-iszerolength '(-1.0 0.0 0.0)) (vle-vector-iszerolength nil) (vle-vector-iszerolength 5)
(vle-vector-iszerolength '(1.0)) (vle-vector-iszerolength '(1.0 2.0 3.0 4.0)) (vle-vector-iszerolength '(1.0 \"a\" 2.0))
(vle-vector-iszerolength '(1e-9 0.0 0.0)) (vle-vector-iszerolength '(1e-12 0.0 0.0)) (vle-vector-iszerolength '(1.0 0.0 0.0))
(vle-vector-iszerolength '(0.0 1.0 0.0)) (vle-vector-iszerolength '(0.0 0.0 -1.0)) (vle-vector-iszerolength '(0.01 0.01 1.0))
(vle-vector-iszerolength '(5.0 0.0 0.0)) (vle-vector-isxaxis '(1.0 2.0 3.0)) (vle-vector-isxaxis '(4.0 6.0 3.0))
(vle-vector-isxaxis '(1 2)) (vle-vector-isxaxis '(2.0 4.0 6.0)) (vle-vector-isxaxis '(0.0 0.0 0.0))
(vle-vector-isxaxis '(0.0 0.0 1.0)) (vle-vector-isxaxis '(-1.0 0.0 0.0)) (vle-vector-isxaxis nil) (vle-vector-isxaxis 5)
(vle-vector-isxaxis '(1.0)) (vle-vector-isxaxis '(1.0 2.0 3.0 4.0)) (vle-vector-isxaxis '(1.0 \"a\" 2.0))
(vle-vector-isxaxis '(1e-9 0.0 0.0)) (vle-vector-isxaxis '(1e-12 0.0 0.0)) (vle-vector-isxaxis '(1.0 0.0 0.0))
(vle-vector-isxaxis '(0.0 1.0 0.0)) (vle-vector-isxaxis '(0.0 0.0 -1.0)) (vle-vector-isxaxis '(0.01 0.01 1.0))
(vle-vector-isxaxis '(5.0 0.0 0.0)) (vle-vector-isyaxis '(1.0 2.0 3.0)) (vle-vector-isyaxis '(4.0 6.0 3.0))
(vle-vector-isyaxis '(1 2)) (vle-vector-isyaxis '(2.0 4.0 6.0)) (vle-vector-isyaxis '(0.0 0.0 0.0))
(vle-vector-isyaxis '(0.0 0.0 1.0)) (vle-vector-isyaxis '(-1.0 0.0 0.0)) (vle-vector-isyaxis nil) (vle-vector-isyaxis 5)
(vle-vector-isyaxis '(1.0)) (vle-vector-isyaxis '(1.0 2.0 3.0 4.0)) (vle-vector-isyaxis '(1.0 \"a\" 2.0))
(vle-vector-isyaxis '(1e-9 0.0 0.0)) (vle-vector-isyaxis '(1e-12 0.0 0.0)) (vle-vector-isyaxis '(1.0 0.0 0.0))
(vle-vector-isyaxis '(0.0 1.0 0.0)) (vle-vector-isyaxis '(0.0 0.0 -1.0)) (vle-vector-isyaxis '(0.01 0.01 1.0))
(vle-vector-isyaxis '(5.0 0.0 0.0)) (vle-vector-iszaxis '(1.0 2.0 3.0)) (vle-vector-iszaxis '(4.0 6.0 3.0))
(vle-vector-iszaxis '(1 2)) (vle-vector-iszaxis '(2.0 4.0 6.0)) (vle-vector-iszaxis '(0.0 0.0 0.0))
(vle-vector-iszaxis '(0.0 0.0 1.0)) (vle-vector-iszaxis '(-1.0 0.0 0.0)) (vle-vector-iszaxis nil) (vle-vector-iszaxis 5)
(vle-vector-iszaxis '(1.0)) (vle-vector-iszaxis '(1.0 2.0 3.0 4.0)) (vle-vector-iszaxis '(1.0 \"a\" 2.0))
(vle-vector-iszaxis '(1e-9 0.0 0.0)) (vle-vector-iszaxis '(1e-12 0.0 0.0)) (vle-vector-iszaxis '(1.0 0.0 0.0))
(vle-vector-iszaxis '(0.0 1.0 0.0)) (vle-vector-iszaxis '(0.0 0.0 -1.0)) (vle-vector-iszaxis '(0.01 0.01 1.0))
(vle-vector-iszaxis '(5.0 0.0 0.0)) (vle-vector-getperpvector '(1.0 2.0 3.0)) (vle-vector-getperpvector '(4.0 6.0 3.0))
(vle-vector-getperpvector '(1 2)) (vle-vector-getperpvector '(2.0 4.0 6.0)) (vle-vector-getperpvector '(0.0 0.0 0.0))
(vle-vector-getperpvector '(0.0 0.0 1.0)) (vle-vector-getperpvector '(-1.0 0.0 0.0)) (vle-vector-getperpvector nil)
(vle-vector-getperpvector 5) (vle-vector-getperpvector '(1.0)) (vle-vector-getperpvector '(1.0 2.0 3.0 4.0))
(vle-vector-getperpvector '(1.0 \"a\" 2.0)) (vle-vector-getperpvector '(1e-9 0.0 0.0)) (vle-vector-getperpvector '(1e-12 0.0 0.0))
(vle-vector-getperpvector '(1.0 0.0 0.0)) (vle-vector-getperpvector '(0.0 1.0 0.0)) (vle-vector-getperpvector '(0.0 0.0 -1.0))
(vle-vector-getperpvector '(0.01 0.01 1.0)) (vle-vector-getperpvector '(5.0 0.0 0.0)) (vle-vector-getucs '(1.0 2.0 3.0))
(vle-vector-getucs '(4.0 6.0 3.0)) (vle-vector-getucs '(1 2)) (vle-vector-getucs '(2.0 4.0 6.0))
(vle-vector-getucs '(0.0 0.0 0.0)) (vle-vector-getucs '(0.0 0.0 1.0)) (vle-vector-getucs '(-1.0 0.0 0.0))
(vle-vector-getucs nil) (vle-vector-getucs 5) (vle-vector-getucs '(1.0)) (vle-vector-getucs '(1.0 2.0 3.0 4.0))
(vle-vector-getucs '(1.0 \"a\" 2.0)) (vle-vector-getucs '(1e-9 0.0 0.0)) (vle-vector-getucs '(1e-12 0.0 0.0))
(vle-vector-getucs '(1.0 0.0 0.0)) (vle-vector-getucs '(0.0 1.0 0.0)) (vle-vector-getucs '(0.0 0.0 -1.0))
(vle-vector-getucs '(0.01 0.01 1.0)) (vle-vector-getucs '(5.0 0.0 0.0)) (vle-vector-to2d '(1.0 2.0 3.0))
(vle-vector-to2d '(4.0 6.0 3.0)) (vle-vector-to2d '(1 2)) (vle-vector-to2d '(2.0 4.0 6.0)) (vle-vector-to2d '(0.0 0.0 0.0))
(vle-vector-to2d '(0.0 0.0 1.0)) (vle-vector-to2d '(-1.0 0.0 0.0)) (vle-vector-to2d nil) (vle-vector-to2d 5)
(vle-vector-to2d '(1.0)) (vle-vector-to2d '(1.0 2.0 3.0 4.0)) (vle-vector-to2d '(1.0 \"a\" 2.0)) (vle-vector-to2d '(1e-9 0.0 0.0))
(vle-vector-to2d '(1e-12 0.0 0.0)) (vle-vector-to2d '(1.0 0.0 0.0)) (vle-vector-to2d '(0.0 1.0 0.0))
(vle-vector-to2d '(0.0 0.0 -1.0)) (vle-vector-to2d '(0.01 0.01 1.0)) (vle-vector-to2d '(5.0 0.0 0.0))
(vle-vector-to3d '(1.0 2.0 3.0)) (vle-vector-to3d '(4.0 6.0 3.0)) (vle-vector-to3d '(1 2)) (vle-vector-to3d '(2.0 4.0 6.0))
(vle-vector-to3d '(0.0 0.0 0.0)) (vle-vector-to3d '(0.0 0.0 1.0)) (vle-vector-to3d '(-1.0 0.0 0.0)) (vle-vector-to3d nil)
(vle-vector-to3d 5) (vle-vector-to3d '(1.0)) (vle-vector-to3d '(1.0 2.0 3.0 4.0)) (vle-vector-to3d '(1.0 \"a\" 2.0))
(vle-vector-to3d '(1e-9 0.0 0.0)) (vle-vector-to3d '(1e-12 0.0 0.0)) (vle-vector-to3d '(1.0 0.0 0.0))
(vle-vector-to3d '(0.0 1.0 0.0)) (vle-vector-to3d '(0.0 0.0 -1.0)) (vle-vector-to3d '(0.01 0.01 1.0))
(vle-vector-to3d '(5.0 0.0 0.0)) (vle-vector-scale '(1 2 3) 2) (vle-vector-scale '(1.0 2.0) 0.5)
(vle-vector-scale '(1.0 2.0 3.0) nil) (vle-vector-scale nil 2) (vle-vector-scale 2 '(1 2 3)) (vle-vector-scale '(1 2 3))
(vle-vector-scale '(1.0 2.0 3.0) 0) (vle-vector-angletoref '(1.0 0.0 0.0) '(0.0 1.0 0.0) '(0.0 0.0 1.0))
(vle-vector-angletoref '(1.0 0.0 0.0) '(0.0 1.0 0.0) '(0.0 0.0 -1.0))
(vle-vector-angletoref '(0.0 1.0 0.0) '(1.0 0.0 0.0) '(0.0 0.0 1.0))
(vle-vector-angletoref '(1.0 0.0 0.0) '(1.0 0.0 0.0) '(0.0 0.0 1.0))
(vle-vector-angletoref '(1.0 0.0 0.0) '(-1.0 0.0 0.0) '(0.0 0.0 1.0))
(vle-vector-angletoref '(1.0 0.0 0.0) '(0.0 1.0 0.0) '(1.0 0.0 0.0))
(vle-vector-angletoref '(1.0 0.0 0.0) '(0.0 1.0 0.0) '(0.0 0.0 0.0)) (vle-vector-angletoref '(1.0 0.0 0.0) '(0.0 1.0 0.0) nil)
(vle-vector-gettolerance) (vle-string-replace \"x\" \"b\" \"abcb\") (vle-string-replace \"\" \"b\" \"abcb\")
(vle-string-replace \"x\" \"\" \"abc\") (vle-string-replace \"b\" \"b\" \"abcb\") (vle-string-replace \"bb\" \"b\" \"abcb\")
(vle-string-replace \"x\" \"B\" \"abcb\") (vle-string-replace \"x\" \"z\" \"abc\") (vle-string-replace nil \"b\" \"abc\")
(vle-string-replace \"x\" nil \"abc\") (vle-string-replace \"x\" \"b\" nil) (vle-string-replace \"x\" \"b\")
(vle-string-replace \"x\" \"aa\" \"aaaaa\") (vle-string-replace \"x\" \"b\" \"\") (vle-string-split \",\" \"a,b,,c\")
(vl-string-split \",\" \"a,b,,c\") (string-split \",\" \"a,b,,c\") (vle-string-split \",;\" \"a,b;c\") (vl-string-split \",;\" \"a,b;c\")
(string-split \",;\" \"a,b;c\") (vle-string-split \"\" \"abc\") (vl-string-split \"\" \"abc\") (string-split \"\" \"abc\")
(vle-string-split \",\" \"\") (vl-string-split \",\" \"\") (string-split \",\" \"\") (vle-string-split \",\" \",a,\")
(vl-string-split \",\" \",a,\") (string-split \",\" \",a,\") (vle-string-split nil \"a\") (vl-string-split nil \"a\") (string-split nil \"a\")
(vle-string-split \",\" nil) (vl-string-split \",\" nil) (string-split \",\" nil) (vle-string-split \",\" \"abc\")
(vl-string-split \",\" \"abc\") (string-split \",\" \"abc\") (vle-string-split \" \" \"  a  b \") (vl-string-split \" \" \"  a  b \")
(string-split \" \" \"  a  b \") (vle-string-split \",\") (vl-string-split \",\") (string-split \",\") (vle-filename \"c:\\\\a\\\\b.dwg\")
(fnsplitl \"c:\\\\a\\\\b.dwg\") (vle-filename \"b.dwg\") (fnsplitl \"b.dwg\") (vle-filename \"b\") (fnsplitl \"b\")
(vle-filename \"c:/a/b.c.d\") (fnsplitl \"c:/a/b.c.d\") (vle-filename \"\") (fnsplitl \"\") (vle-filename \"c:\\\\a\\\\\")
(fnsplitl \"c:\\\\a\\\\\") (vle-filename nil) (fnsplitl nil) (vle-filename 5) (fnsplitl 5) (sinh 0) (sinh 0.5) (sinh 1.0) (sinh -1.0)
(sinh 2.0) (sinh 100.0) (sinh nil) (sinh \"a\") (cosh 0) (cosh 0.5) (cosh 1.0) (cosh -1.0) (cosh 2.0) (cosh 100.0) (cosh nil)
(cosh \"a\") (tanh 0) (tanh 0.5) (tanh 1.0) (tanh -1.0) (tanh 2.0) (tanh 100.0) (tanh nil) (tanh \"a\") (atanh 0) (atanh 0.5)
(atanh 1.0) (atanh -1.0) (atanh 2.0) (atanh 100.0) (atanh nil) (atanh \"a\") (log10 0) (log10 0.5) (log10 1.0) (log10 -1.0)
(log10 2.0) (log10 100.0) (log10 nil) (log10 \"a\") (asin 0) (asin 0.5) (asin 1.0) (asin -1.0) (asin 2.0) (asin 100.0) (asin nil)
(asin \"a\") (acos 0) (acos 0.5) (acos 1.0) (acos -1.0) (acos 2.0) (acos 100.0) (acos nil) (acos \"a\") (tan 0) (tan 0.5) (tan 1.0)
(tan -1.0) (tan 2.0) (tan 100.0) (tan nil) (tan \"a\") (vl-nanp 0) (vl-nanp 0.5) (vl-nanp 1.0) (vl-nanp -1.0) (vl-nanp 2.0)
(vl-nanp 100.0) (vl-nanp nil) (vl-nanp \"a\") (vl-infp 0) (vl-infp 0.5) (vl-infp 1.0) (vl-infp -1.0) (vl-infp 2.0) (vl-infp 100.0)
(vl-infp nil) (vl-infp \"a\") (power 2 3) (power 2.0 0.5) (power -8 0.5) (power 0 0) (power 2 -1) (logxor 5 3) (logxor 5) (logxor)
(logxor 5 3 1) (logxor 5.0 3) (xstrcase \"aBc\") (xstrcase \"aBc\" T) (xstrcase nil) (xstrcase \"ea\") (vl-sysvar-p \"OSMODE\")
(vl-sysvar-p \"NOSUCH\") (vl-sysvar-p nil) (vl-sysvar-p 'osmode) (vl-sysvar-read-only-p \"OSMODE\") (vl-sysvar-read-only-p \"DATE\")
(vl-sysvar-read-only-p \"NOSUCH\") (type (vl-sysvar-list)) (type (car (vl-sysvar-list))) (< 500 (length (vl-sysvar-list)))"))
    (%added-functions-give :bricscad-v25 setup calls
                    "\"T\" \"NIL\" \"NIL\" \"NIL\" \"NIL\" \"NIL\" \"NIL\" \"NIL\" \"NIL\" \"NIL\" \"NIL\" \"NIL\" \"NIL\" \"NIL\" \"NIL\" \"NIL\" \"NIL\" \"ERROR\" \"NIL\" \"T\" \"NIL\"
\"NIL\" \"NIL\" \"NIL\" \"NIL\" \"NIL\" \"NIL\" \"NIL\" \"NIL\" \"NIL\" \"NIL\" \"NIL\" \"NIL\" \"NIL\" \"NIL\" \"ERROR\" \"T\" \"T\" \"NIL\" \"NIL\" \"NIL\" \"NIL\"
\"NIL\" \"NIL\" \"NIL\" \"NIL\" \"NIL\" \"NIL\" \"NIL\" \"NIL\" \"NIL\" \"NIL\" \"NIL\" \"ERROR\" \"NIL\" \"NIL\" \"T\" \"NIL\" \"NIL\" \"NIL\" \"NIL\" \"NIL\" \"NIL\"
\"NIL\" \"NIL\" \"NIL\" \"NIL\" \"NIL\" \"NIL\" \"NIL\" \"NIL\" \"ERROR\" \"NIL\" \"NIL\" \"NIL\" \"NIL\" \"NIL\" \"T\" \"T\" \"NIL\" \"NIL\" \"NIL\" \"ERROR\" \"NIL\"
\"NIL\" \"NIL\" \"NIL\" \"NIL\" \"NIL\" \"ERROR\" \"NIL\" \"NIL\" \"NIL\" \"NIL\" \"NIL\" \"NIL\" \"NIL\" \"NIL\" \"NIL\" \"NIL\" \"NIL\" \"NIL\" \"T\" \"NIL\" \"NIL\"
\"NIL\" \"NIL\" \"ERROR\" \"NIL\" \"NIL\" \"NIL\" \"NIL\" \"NIL\" \"NIL\" \"NIL\" \"NIL\" \"NIL\" \"NIL\" \"NIL\" \"NIL\" \"NIL\" \"T\" \"NIL\" \"NIL\" \"NIL\" \"ERROR\"
\"NIL\" \"NIL\" \"NIL\" \"NIL\" \"NIL\" \"NIL\" \"NIL\" \"NIL\" \"NIL\" \"NIL\" \"NIL\" \"NIL\" \"NIL\" \"NIL\" \"T\" \"NIL\" \"NIL\" \"ERROR\" \"NIL\" \"NIL\" \"NIL\"
\"NIL\" \"NIL\" \"NIL\" \"NIL\" \"NIL\" \"NIL\" \"NIL\" \"NIL\" \"NIL\" \"NIL\" \"NIL\" \"NIL\" \"T\" \"NIL\" \"ERROR\" \"NIL\" \"NIL\" \"NIL\" \"NIL\" \"NIL\" \"NIL\"
\"NIL\" \"NIL\" \"NIL\" \"NIL\" \"NIL\" \"NIL\" \"NIL\" \"NIL\" \"NIL\" \"NIL\" \"T\" \"ERROR\" \"NIL\" \"NIL\" \"NIL\" \"NIL\" \"NIL\" \"NIL\" \"NIL\" \"NIL\" \"NIL\"
\"NIL\" \"NIL\" \"NIL\" \"NIL\" \"NIL\" \"NIL\" \"NIL\" \"NIL\" \"ERROR\" \"3\" \"4\" \"-2\" \"3\" \"-2\" \"0\" \"7\" \"0\" \"1\" \"0\" \"10000000000\" \"3000000001\" nil
\"ERROR\" \"ERROR\" \"2\" \"3\" \"-3\" \"2\" \"-3\" \"0\" \"7\" \"-1\" \"0\" \"-1\" \"10000000000\" \"3000000000\" \"-9223372036854775808\" \"ERROR\" \"ERROR\"
\"3\" \"4\" \"-3\" \"2\" \"-2\" \"0\" \"7\" \"0\" \"1\" \"-1\" \"10000000000\" \"3000000001\" \"-9223372036854775808\" \"ERROR\" \"ERROR\" \"2.35000000\"
\"2.36000000\" \"-2.35000000\" \"1235.00000000\" \"1250.00000000\" \"3.00000000\" \"4.00000000\" \"7.00000000\" \"2.30000000\" \"ERROR\" \"ERROR\"
\"2.00000000\" \"17.00000000\" \"ERROR\" \"12\" \"-12\" \"2147483647\" \"2147483647\" \"2147483647\" \"-2147483648\" \"2147483647\" \"0\" \"12\" \"12\"
\"0\" \"1\" \"ERROR\" \"ERROR\" \"\\\"12\\\"\" \"12\" \"\\\"-12\\\"\" \"-12\" \"\\\"2147483647\\\"\" \"2147483647\" \"\\\"-2147483648\\\"\" \"-2147483648\" \"\\\"5\\\"\" \"5\"
\"\\\"5\\\"\" \"5\" \"ERROR\" \"ERROR\" \"ERROR\" \"ERROR\" \"\\\"-1294967296\\\"\" \"-1294967296\" \"0.00000000\" \"1.55740772\" \"1.00000000\"
\"1.63312394E+16\" \"0.00000000\" \"ERROR\" \"ERROR\" \"-1.55740772\" \"ERROR\" \"ERROR\" \"ERROR\" \"18\" \"(255 0 0 )\" \"18\" \"(255 255 255 )\" \"18\"
\"(128 128 128 )\" \"18\" \"(255 0 0 )\" \"18\" \"(153 153 76 )\" \"18\" \"(255 255 255 )\" \"1\" nil \"98\" \"ERROR\" \"18\" \"ERROR\" \"7\" \"ERROR\" \"18\"
\"(255 0 0 )\" \"18\" \"ERROR\" \"ERROR\" \"1\" \"18\" \"7\" \"168\" \"ERROR\" \"ERROR\" \"ERROR\" \"ERROR\" \"5\" \"7\" \"3\" \"178\"
\"(3.00000000 4.00000000 0.00000000 )\" \"(-3.00000000 -4.00000000 0.00000000 )\" \"(0.00000000 0.00000000 -3.00000000 )\"
\"(0.00000000 0.00000000 3.00000000 )\" \"(1.00000000 2.00000000 3.00000000 )\" \"(-1.00000000 -2.00000000 -3.00000000 )\"
\"(0.00000000 0.00000000 0.00000000 )\" \"(-1.00000000 0.00000000 -1.00000000 )\" \"(1.00000000 0.00000000 1.00000000 )\" \"ERROR\"
\"ERROR\" \"ERROR\" \"ERROR\" \"ERROR\" \"ERROR\" \"(0.00000000 0.00000000 -1.00000000 )\" \"(0.00000000 0.00000000 0.00000000 )\"
\"(1.00000000 0.00000000 0.00000000 )\" \"ERROR\" \"(5.00000000 8.00000000 6.00000000 )\" \"(5.00000000 8.00000000 6.00000000 )\"
\"(2.00000000 4.00000000 3.00000000 )\" \"(2.00000000 4.00000000 3.00000000 )\" \"(3.00000000 6.00000000 9.00000000 )\"
\"(1.00000000 2.00000000 3.00000000 )\" \"(0.00000000 0.00000000 0.00000000 )\" \"(-1.00000000 0.00000000 1.00000000 )\"
\"(-1.00000000 0.00000000 1.00000000 )\" \"ERROR\" \"ERROR\" \"ERROR\" \"ERROR\" \"ERROR\" \"ERROR\" \"(0.00000000 0.00000000 1.00000000 )\"
\"(0.00000000 0.00000000 2.00000000 )\" \"(-1.00000000 0.00000000 0.00000000 )\" \"ERROR\" \"(-3.00000000 -4.00000000 0.00000000 )\"
\"(3.00000000 4.00000000 0.00000000 )\" \"(0.00000000 0.00000000 3.00000000 )\" \"(0.00000000 0.00000000 -3.00000000 )\"
\"(-1.00000000 -2.00000000 -3.00000000 )\" \"(1.00000000 2.00000000 3.00000000 )\" \"(0.00000000 0.00000000 0.00000000 )\"
\"(1.00000000 0.00000000 1.00000000 )\" \"(-1.00000000 0.00000000 -1.00000000 )\" \"ERROR\" \"ERROR\" \"ERROR\" \"ERROR\" \"ERROR\" \"ERROR\"
\"(0.00000000 0.00000000 1.00000000 )\" \"(0.00000000 0.00000000 0.00000000 )\" \"(-1.00000000 0.00000000 0.00000000 )\" \"ERROR\"
\"(2.50000000 4.00000000 3.00000000 )\" \"(2.50000000 4.00000000 3.00000000 )\" \"(1.00000000 2.00000000 1.50000000 )\"
\"(1.00000000 2.00000000 1.50000000 )\" \"(1.50000000 3.00000000 4.50000000 )\" \"(0.50000000 1.00000000 1.50000000 )\"
\"(0.00000000 0.00000000 0.00000000 )\" \"(-0.50000000 0.00000000 0.50000000 )\" \"(-0.50000000 0.00000000 0.50000000 )\" \"ERROR\"
\"ERROR\" \"ERROR\" \"ERROR\" \"ERROR\" \"ERROR\" \"(0.00000000 0.00000000 0.50000000 )\" \"(0.00000000 0.00000000 1.00000000 )\"
\"(-0.50000000 0.00000000 0.00000000 )\" \"ERROR\" \"25.00000000\" \"25.00000000\" \"5.00000000\" \"5.00000000\" \"28.00000000\" \"0.00000000\"
\"0.00000000\" \"0.00000000\" \"0.00000000\" \"ERROR\" \"ERROR\" \"ERROR\" \"ERROR\" \"ERROR\" \"ERROR\" \"0.00000000\" \"1.00000000\" \"0.00000000\"
\"ERROR\" \"(-12.00000000 9.00000000 -2.00000000 )\" \"(12.00000000 -9.00000000 2.00000000 )\" \"(-6.00000000 3.00000000 0.00000000 )\"
\"(6.00000000 -3.00000000 0.00000000 )\" \"(0.00000000 0.00000000 0.00000000 )\" \"(0.00000000 0.00000000 0.00000000 )\"
\"(0.00000000 0.00000000 0.00000000 )\" \"(0.00000000 -1.00000000 0.00000000 )\" \"(0.00000000 1.00000000 0.00000000 )\" \"ERROR\"
\"ERROR\" \"ERROR\" \"ERROR\" \"ERROR\" \"ERROR\" \"(0.00000000 0.00000000 0.00000000 )\" \"(0.00000000 0.00000000 0.00000000 )\"
\"(0.00000000 0.00000000 0.00000000 )\" \"ERROR\" \"0.54431465\" \"0.54431465\" \"0.93027401\" \"0.93027401\" \"0.00000000\" \"0.00000000\"
\"0.00000000\" \"1.57079633\" \"1.57079633\" \"ERROR\" \"ERROR\" \"ERROR\" \"ERROR\" \"ERROR\" \"ERROR\" \"1.57079633\" \"0.00000000\" \"3.14159265\"
\"ERROR\" \"NIL\" \"NIL\" \"NIL\" \"NIL\" \"NIL\" \"NIL\" \"T\" \"NIL\" \"NIL\" \"ERROR\" \"ERROR\" \"ERROR\" \"ERROR\" \"ERROR\" \"ERROR\" \"NIL\" \"T\" \"NIL\"
\"ERROR\" \"NIL\" \"NIL\" \"NIL\" \"NIL\" \"T\" \"NIL\" \"NIL\" \"NIL\" \"NIL\" \"ERROR\" \"ERROR\" \"ERROR\" \"ERROR\" \"ERROR\" \"ERROR\" \"NIL\" \"T\" \"T\"
\"ERROR\" \"NIL\" \"NIL\" \"NIL\" \"NIL\" \"T\" \"NIL\" \"T\" \"NIL\" \"NIL\" \"ERROR\" \"ERROR\" \"ERROR\" \"ERROR\" \"ERROR\" \"ERROR\" \"NIL\" \"T\" \"NIL\"
\"ERROR\" \"NIL\" \"NIL\" \"NIL\" \"NIL\" \"NIL\" \"T\" \"T\" \"T\" \"T\" \"ERROR\" \"ERROR\" \"ERROR\" \"ERROR\" \"ERROR\" \"ERROR\" \"T\" \"NIL\" \"NIL\" \"ERROR\"
\"NIL\" \"T\" \"T\" \"NIL\" \"T\" \"T\" \"NIL\" \"(-1.00000000 -2.00000000 -3.00000000 )\" \"(-4.00000000 -6.00000000 -3.00000000 )\"
\"(-1.00000000 -2.00000000 0.00000000 )\" \"(-2.00000000 -4.00000000 -6.00000000 )\" \"(0.00000000 0.00000000 0.00000000 )\"
\"(0.00000000 0.00000000 -1.00000000 )\" \"(1.00000000 0.00000000 0.00000000 )\" \"ERROR\" \"ERROR\" \"ERROR\" \"ERROR\" \"ERROR\"
\"(0.00000000 0.00000000 0.00000000 )\" \"(0.00000000 0.00000000 0.00000000 )\" \"(-1.00000000 0.00000000 0.00000000 )\"
\"(0.00000000 -1.00000000 0.00000000 )\" \"(0.00000000 0.00000000 1.00000000 )\" \"(-0.01000000 -0.01000000 -1.00000000 )\"
\"(-5.00000000 0.00000000 0.00000000 )\" \"(0.26726124 0.53452248 0.80178373 )\" \"(0.51214752 0.76822128 0.38411064 )\"
\"(0.44721360 0.89442719 0.00000000 )\" \"(0.26726124 0.53452248 0.80178373 )\" \"(0.00000000 0.00000000 0.00000000 )\"
\"(0.00000000 0.00000000 1.00000000 )\" \"(-1.00000000 0.00000000 0.00000000 )\" \"ERROR\" \"ERROR\" \"ERROR\" \"ERROR\" \"ERROR\"
\"(1.00000000 0.00000000 0.00000000 )\" \"(0.00000000 0.00000000 0.00000000 )\" \"(1.00000000 0.00000000 0.00000000 )\"
\"(0.00000000 1.00000000 0.00000000 )\" \"(0.00000000 0.00000000 -1.00000000 )\" \"(0.00999900 0.00999900 0.99990001 )\"
\"(1.00000000 0.00000000 0.00000000 )\" \"3.74165739\" \"7.81024968\" \"2.23606798\" \"7.48331477\" \"0.00000000\" \"1.00000000\" \"1.00000000\"
\"ERROR\" \"ERROR\" \"ERROR\" \"ERROR\" \"ERROR\" \"0.00000000\" \"0.00000000\" \"1.00000000\" \"1.00000000\" \"1.00000000\" \"1.00010000\"
\"5.00000000\" \"2.23606798\" \"7.21110255\" \"2.23606798\" \"4.47213595\" \"0.00000000\" \"0.00000000\" \"1.00000000\" \"ERROR\" \"ERROR\" \"ERROR\"
\"ERROR\" \"ERROR\" \"0.00000000\" \"0.00000000\" \"1.00000000\" \"1.00000000\" \"0.00000000\" \"0.01414214\" \"5.00000000\" \"3.16227766\"
\"5.00000000\" \"1.00000000\" \"6.32455532\" \"0.00000000\" \"1.00000000\" \"1.00000000\" \"ERROR\" \"ERROR\" \"ERROR\" \"ERROR\" \"ERROR\"
\"0.00000000\" \"0.00000000\" \"1.00000000\" \"0.00000000\" \"1.00000000\" \"1.00005000\" \"5.00000000\" \"3.60555128\" \"6.70820393\"
\"2.00000000\" \"7.21110255\" \"0.00000000\" \"1.00000000\" \"0.00000000\" \"ERROR\" \"ERROR\" \"ERROR\" \"ERROR\" \"ERROR\" \"0.00000000\"
\"0.00000000\" \"0.00000000\" \"1.00000000\" \"1.00000000\" \"1.00005000\" \"0.00000000\" \"NIL\" \"NIL\" \"NIL\" \"NIL\" \"NIL\" \"T\" \"T\" \"ERROR\"
\"ERROR\" \"ERROR\" \"ERROR\" \"ERROR\" \"NIL\" \"NIL\" \"T\" \"T\" \"T\" \"NIL\" \"NIL\" \"NIL\" \"NIL\" \"NIL\" \"NIL\" \"T\" \"NIL\" \"NIL\" \"ERROR\" \"ERROR\"
\"ERROR\" \"ERROR\" \"ERROR\" \"NIL\" \"T\" \"NIL\" \"NIL\" \"NIL\" \"NIL\" \"NIL\" \"NIL\" \"NIL\" \"NIL\" \"NIL\" \"NIL\" \"NIL\" \"NIL\" \"ERROR\" \"ERROR\"
\"ERROR\" \"ERROR\" \"ERROR\" \"NIL\" \"NIL\" \"T\" \"NIL\" \"NIL\" \"NIL\" \"NIL\" \"NIL\" \"NIL\" \"NIL\" \"NIL\" \"NIL\" \"NIL\" \"NIL\" \"ERROR\" \"ERROR\"
\"ERROR\" \"ERROR\" \"ERROR\" \"NIL\" \"NIL\" \"NIL\" \"T\" \"NIL\" \"NIL\" \"NIL\" \"NIL\" \"NIL\" \"NIL\" \"NIL\" \"NIL\" \"T\" \"NIL\" \"ERROR\" \"ERROR\" \"ERROR\"
\"ERROR\" \"ERROR\" \"NIL\" \"NIL\" \"NIL\" \"NIL\" \"NIL\" \"NIL\" \"NIL\" \"(-0.89442719 0.44721360 0.00000000 )\"
\"(-0.83205029 0.55470020 0.00000000 )\" \"(-0.89442719 0.44721360 0.00000000 )\" \"(-0.89442719 0.44721360 0.00000000 )\"
\"(0.00000000 0.00000000 0.00000000 )\" \"(1.00000000 0.00000000 0.00000000 )\" \"(0.00000000 -1.00000000 0.00000000 )\" \"ERROR\"
\"ERROR\" \"ERROR\" \"ERROR\" \"ERROR\" \"(0.00000000 1.00000000 0.00000000 )\" \"(0.00000000 0.00000000 0.00000000 )\"
\"(0.00000000 1.00000000 0.00000000 )\" \"(-1.00000000 0.00000000 0.00000000 )\" \"(-1.00000000 0.00000000 0.00000000 )\"
\"(-0.70710678 0.70710678 0.00000000 )\" \"(0.00000000 1.00000000 0.00000000 )\"
\"((-0.89442719 0.44721360 0.00000000 ) (-0.35856858 -0.71713717 0.59761430 ) )\"
\"((-0.83205029 0.55470020 0.00000000 ) (-0.21306625 -0.31959937 0.92328707 ) )\"
\"((-0.89442719 0.44721360 0.00000000 ) (0.00000000 0.00000000 1.00000000 ) )\"
\"((-0.89442719 0.44721360 0.00000000 ) (-0.35856858 -0.71713717 0.59761430 ) )\"
\"((0.00000000 0.00000000 0.00000000 ) (0.00000000 0.00000000 0.00000000 ) )\"
\"((1.00000000 0.00000000 0.00000000 ) (0.00000000 1.00000000 0.00000000 ) )\"
\"((0.00000000 -1.00000000 0.00000000 ) (0.00000000 0.00000000 1.00000000 ) )\" \"ERROR\" \"ERROR\" \"ERROR\" \"ERROR\" \"ERROR\"
\"((0.00000000 1.00000000 0.00000000 ) (0.00000000 0.00000000 1.00000000 ) )\"
\"((0.00000000 0.00000000 0.00000000 ) (0.00000000 0.00000000 0.00000000 ) )\"
\"((0.00000000 1.00000000 0.00000000 ) (0.00000000 0.00000000 1.00000000 ) )\"
\"((-1.00000000 0.00000000 0.00000000 ) (0.00000000 0.00000000 1.00000000 ) )\"
\"((-1.00000000 0.00000000 0.00000000 ) (0.00000000 1.00000000 0.00000000 ) )\"
\"((0.99995000 0.00000000 -0.00999950 ) (-0.00009999 0.99995001 -0.00999850 ) )\"
\"((0.00000000 1.00000000 0.00000000 ) (0.00000000 0.00000000 1.00000000 ) )\" \"(1.00000000 2.00000000 )\"
\"(4.00000000 6.00000000 )\" \"(1.00000000 2.00000000 )\" \"(2.00000000 4.00000000 )\" \"(0.00000000 0.00000000 )\"
\"(0.00000000 0.00000000 )\" \"(-1.00000000 0.00000000 )\" \"ERROR\" \"ERROR\" \"ERROR\" \"ERROR\" \"ERROR\" \"(0.00000000 0.00000000 )\"
\"(0.00000000 0.00000000 )\" \"(1.00000000 0.00000000 )\" \"(0.00000000 1.00000000 )\" \"(0.00000000 0.00000000 )\"
\"(0.01000000 0.01000000 )\" \"(5.00000000 0.00000000 )\" \"(1.00000000 2.00000000 3.00000000 )\"
\"(4.00000000 6.00000000 3.00000000 )\" \"(1.00000000 2.00000000 0.00000000 )\" \"(2.00000000 4.00000000 6.00000000 )\"
\"(0.00000000 0.00000000 0.00000000 )\" \"(0.00000000 0.00000000 1.00000000 )\" \"(-1.00000000 0.00000000 0.00000000 )\" \"ERROR\"
\"ERROR\" \"ERROR\" \"ERROR\" \"ERROR\" \"(0.00000000 0.00000000 0.00000000 )\" \"(0.00000000 0.00000000 0.00000000 )\"
\"(1.00000000 0.00000000 0.00000000 )\" \"(0.00000000 1.00000000 0.00000000 )\" \"(0.00000000 0.00000000 -1.00000000 )\"
\"(0.01000000 0.01000000 1.00000000 )\" \"(5.00000000 0.00000000 0.00000000 )\" \"(2.00000000 4.00000000 6.00000000 )\"
\"(0.50000000 1.00000000 0.00000000 )\" \"ERROR\" \"ERROR\" \"ERROR\" \"ERROR\" \"(0.00000000 0.00000000 0.00000000 )\" \"1.57079633\"
\"4.71238898\" \"4.71238898\" \"0.00000000\" \"3.14159265\" \"1.57079633\" \"1.57079633\" \"1.57079633\" \"0.00000000\" \"\\\"AXCX\\\"\" \"\\\"AC\\\"\"
\"\\\"ABC\\\"\" \"\\\"ABCB\\\"\" \"\\\"ABBCBB\\\"\" \"\\\"ABCB\\\"\" \"\\\"ABC\\\"\" \"ERROR\" \"ERROR\" \"ERROR\" \"ERROR\" \"\\\"XXA\\\"\" \"\\\"\\\"\"
\"(\\\"A\\\" \\\"B\\\" \\\"\\\" \\\"C\\\" )\" \"(\\\"A\\\" \\\"B\\\" \\\"\\\" \\\"C\\\" )\" \"(\\\"A\\\" \\\"B\\\" \\\"\\\" \\\"C\\\" )\" \"(\\\"A\\\" \\\"B\\\" \\\"C\\\" )\"
\"(\\\"A\\\" \\\"B\\\" \\\"C\\\" )\" \"(\\\"A\\\" \\\"B\\\" \\\"C\\\" )\" \"(\\\"ABC\\\" )\" \"(\\\"ABC\\\" )\" \"(\\\"ABC\\\" )\" \"(\\\"\\\" )\" \"(\\\"\\\" )\" \"(\\\"\\\" )\"
\"(\\\"\\\" \\\"A\\\" \\\"\\\" )\" \"(\\\"\\\" \\\"A\\\" \\\"\\\" )\" \"(\\\"\\\" \\\"A\\\" \\\"\\\" )\" \"ERROR\" \"ERROR\" \"ERROR\" \"ERROR\" \"ERROR\" \"ERROR\" \"(\\\"ABC\\\" )\"
\"(\\\"ABC\\\" )\" \"(\\\"ABC\\\" )\" \"(\\\"\\\" \\\"\\\" \\\"A\\\" \\\"\\\" \\\"B\\\" \\\"\\\" )\" \"(\\\"\\\" \\\"\\\" \\\"A\\\" \\\"\\\" \\\"B\\\" \\\"\\\" )\"
\"(\\\"\\\" \\\"\\\" \\\"A\\\" \\\"\\\" \\\"B\\\" \\\"\\\" )\" \"ERROR\" \"ERROR\" \"ERROR\" nil \"(\\\"C:\\\\\\\\A\\\\\\\\\\\" \\\"B\\\" \\\".DWG\\\" )\" nil
\"(\\\"\\\" \\\"B\\\" \\\".DWG\\\" )\" nil \"(\\\"\\\" \\\"B\\\" \\\"\\\" )\" nil \"(\\\"C:/A/\\\" \\\"B.C\\\" \\\".D\\\" )\" nil \"NIL\" nil \"(\\\"C:\\\\\\\\A\\\\\\\\\\\" \\\"\\\" \\\"\\\" )\"
nil \"ERROR\" nil \"ERROR\" \"0.00000000\" \"0.52109531\" \"1.17520119\" \"-1.17520119\" \"3.62686041\" \"1.34405857E+43\" \"ERROR\" \"ERROR\"
\"1.00000000\" \"1.12762597\" \"1.54308063\" \"1.54308063\" \"3.76219569\" \"1.34405857E+43\" \"ERROR\" \"ERROR\" \"0.00000000\" \"0.46211716\"
\"0.76159416\" \"-0.76159416\" \"0.96402758\" \"1.00000000\" \"ERROR\" \"ERROR\" \"0.00000000\" \"0.54930614\" \"INFINITY\" \"-INFINITY\" \"NAN\"
\"NAN\" \"ERROR\" \"ERROR\" \"ERROR\" \"-0.30103000\" \"0.00000000\" \"ERROR\" \"0.30103000\" \"2.00000000\" \"ERROR\" \"ERROR\" \"0.00000000\"
\"0.52359878\" \"1.57079633\" \"-1.57079633\" \"NAN\" \"NAN\" \"ERROR\" \"ERROR\" \"1.57079633\" \"1.04719755\" \"0.00000000\" \"3.14159265\" \"NAN\"
\"NAN\" \"ERROR\" \"ERROR\" \"0.00000000\" \"0.54630249\" \"1.55740772\" \"-1.55740772\" \"-2.18503986\" \"-0.58721392\" \"ERROR\" \"ERROR\" \"NIL\"
\"NIL\" \"NIL\" \"NIL\" \"NIL\" \"NIL\" \"ERROR\" \"ERROR\" \"NIL\" \"NIL\" \"NIL\" \"NIL\" \"NIL\" \"NIL\" \"ERROR\" \"ERROR\" \"8.00000000\" \"1.41421356\"
\"NAN\" \"1.00000000\" \"0.50000000\" nil nil nil nil nil \"\\\"ABC\\\"\" \"ERROR\" \"ERROR\" \"\\\"EA\\\"\" nil nil nil nil nil nil nil nil nil nil")))

(test tolerance-of-bricscad-vectors
  (let ((setup "(defun rf-p (rfp-x) (cond ((null rfp-x) \"nil\") ((= 'LIST (type rfp-x)) (rf-l rfp-x \"(\")) ((= 'ENAME (type rfp-x)) \"<ename>\") ((= 'VLA-OBJECT (type rfp-x)) (rf-v rfp-x))
  ((= 'variant (type rfp-x)) (strcat \"<v\" (itoa (vlax-variant-type rfp-x)) \" \" (rf-p (vlax-variant-value rfp-x)) \">\")) ((= 'safearray (type rfp-x)) (strcat \"<a \" (rf-p (vl-catch-all-apply 'vlax-safearray->list (cons rfp-x nil))) \">\"))
  ((vl-catch-all-error-p rfp-x) \"err\") ((= 'REAL (type rfp-x)) (rtos rfp-x 2 8)) (T (vl-prin1-to-string rfp-x))))
(defun rf-v (rfv-x / rfv-n) (setq rfv-n (vl-catch-all-apply 'vlax-get-property (list rfv-x 'ObjectName))) (if (vl-catch-all-error-p rfv-n) \"<vla>\" (strcat \"<\" rfv-n \">\")))
(defun rf-l (rfl-x rfl-s) (while (= 'LIST (type rfl-x)) (if rfl-x (setq rfl-s (strcat rfl-s (rf-p (car rfl-x)) \" \") rfl-x (cdr rfl-x)) (setq rfl-x 'rf-end))) (if (= rfl-x 'rf-end) (strcat rfl-s \")\") (if rfl-x (strcat rfl-s \". \" (rf-p rfl-x) \")\") (strcat rfl-s \")\"))))
(setvar \"CMDECHO\" 0) (setvar \"OSMODE\" 0) (setvar \"DIMZIN\" 0)

(entmake '((0 . \"LINE\") (8 . \"0\") (10 0.0 0.0 0.0) (11 3.0 4.0 0.0))) (setq rv-e (entlast) rv-s (ssget \"_X\") rv-v (vlax-make-variant 5) rv-a (vlax-make-safearray vlax-vbdouble '(0 . 2)) rv-o (vlax-ename->vla-object rv-e))")
        (calls "(vle-vector-gettolerance) (vle-vector-isequal '(1.0 0.0 0.0) '(1.0 5e-11 0.0))
(vle-vector-isequal '(1.0 0.0 0.0) '(1.0 3.54e-11 3.54e-11)) (vle-vector-isequal '(100.0 0.0 0.0) '(100.0 5e-11 0.0))
(vle-vector-iszerolength '(5e-11 0.0 0.0)) (vle-vector-iszerolength '(3.54e-11 3.54e-11 0.0))
(vle-vector-isunitlength '(1.00000000005 0.0 0.0)) (vle-vector-isunitlength '(0.99999999995 0.0 0.0))
(vle-vector-isxaxis '(1.0 5e-11 0.0)) (vle-vector-isxaxis '(1.0 3.54e-11 3.54e-11))
(vle-vector-isyaxis '(0.0 1.00000000005 0.0)) (vle-vector-iszaxis '(5e-11 0.0 1.0))
(vle-vector-isparallel '(1.0 0.0 0.0) '(1.0 5e-11 0.0)) (vle-vector-isparallel '(1.0 0.0 0.0) '(-1.0 5e-11 0.0))
(vle-vector-isparallel '(10.0 0.0 0.0) '(1.0 5e-11 0.0)) (vle-vector-isparallel '(0.1 0.0 0.0) '(1.0 5e-11 0.0))
(vle-vector-iscodirectional '(1.0 0.0 0.0) '(1.0 5e-11 0.0)) (vle-vector-iscodirectional '(10.0 0.0 0.0) '(1.0 5e-11 0.0))
(vle-vector-isperpendicular '(1.0 0.0 0.0) '(5e-11 1.0 0.0)) (vle-vector-isperpendicular '(10.0 0.0 0.0) '(5e-11 1.0 0.0))
(vle-vector-isperpendicular '(0.1 0.0 0.0) '(5e-11 1.0 0.0)) (vle-vector-normalise '(5e-11 0.0 0.0))
(vle-vector-angleto '(5e-11 0.0 0.0) '(0.0 1.0 0.0)) (vle-vector-getperpvector '(5e-11 0.0 0.0))
(vle-vector-getperpvector '(5e-11 0.0 1.0)) (vle-vector-isequal '(1.0 0.0 0.0) '(1.0 9.5e-11 0.0))
(vle-vector-isequal '(1.0 0.0 0.0) '(1.0 6.72e-11 6.72e-11)) (vle-vector-isequal '(100.0 0.0 0.0) '(100.0 9.5e-11 0.0))
(vle-vector-iszerolength '(9.5e-11 0.0 0.0)) (vle-vector-iszerolength '(6.72e-11 6.72e-11 0.0))
(vle-vector-isunitlength '(1.000000000095 0.0 0.0)) (vle-vector-isunitlength '(0.99999999990499999 0.0 0.0))
(vle-vector-isxaxis '(1.0 9.5e-11 0.0)) (vle-vector-isxaxis '(1.0 6.72e-11 6.72e-11))
(vle-vector-isyaxis '(0.0 1.000000000095 0.0)) (vle-vector-iszaxis '(9.5e-11 0.0 1.0))
(vle-vector-isparallel '(1.0 0.0 0.0) '(1.0 9.5e-11 0.0)) (vle-vector-isparallel '(1.0 0.0 0.0) '(-1.0 9.5e-11 0.0))
(vle-vector-isparallel '(10.0 0.0 0.0) '(1.0 9.5e-11 0.0)) (vle-vector-isparallel '(0.1 0.0 0.0) '(1.0 9.5e-11 0.0))
(vle-vector-iscodirectional '(1.0 0.0 0.0) '(1.0 9.5e-11 0.0)) (vle-vector-iscodirectional '(10.0 0.0 0.0) '(1.0 9.5e-11 0.0))
(vle-vector-isperpendicular '(1.0 0.0 0.0) '(9.5e-11 1.0 0.0)) (vle-vector-isperpendicular '(10.0 0.0 0.0) '(9.5e-11 1.0 0.0))
(vle-vector-isperpendicular '(0.1 0.0 0.0) '(9.5e-11 1.0 0.0)) (vle-vector-normalise '(9.5e-11 0.0 0.0))
(vle-vector-angleto '(9.5e-11 0.0 0.0) '(0.0 1.0 0.0)) (vle-vector-getperpvector '(9.5e-11 0.0 0.0))
(vle-vector-getperpvector '(9.5e-11 0.0 1.0)) (vle-vector-isequal '(1.0 0.0 0.0) '(1.0 1.05e-10 0.0))
(vle-vector-isequal '(1.0 0.0 0.0) '(1.0 7.42e-11 7.42e-11)) (vle-vector-isequal '(100.0 0.0 0.0) '(100.0 1.05e-10 0.0))
(vle-vector-iszerolength '(1.05e-10 0.0 0.0)) (vle-vector-iszerolength '(7.42e-11 7.42e-11 0.0))
(vle-vector-isunitlength '(1.000000000105 0.0 0.0)) (vle-vector-isunitlength '(0.99999999989499999 0.0 0.0))
(vle-vector-isxaxis '(1.0 1.05e-10 0.0)) (vle-vector-isxaxis '(1.0 7.42e-11 7.42e-11))
(vle-vector-isyaxis '(0.0 1.000000000105 0.0)) (vle-vector-iszaxis '(1.05e-10 0.0 1.0))
(vle-vector-isparallel '(1.0 0.0 0.0) '(1.0 1.05e-10 0.0)) (vle-vector-isparallel '(1.0 0.0 0.0) '(-1.0 1.05e-10 0.0))
(vle-vector-isparallel '(10.0 0.0 0.0) '(1.0 1.05e-10 0.0)) (vle-vector-isparallel '(0.1 0.0 0.0) '(1.0 1.05e-10 0.0))
(vle-vector-iscodirectional '(1.0 0.0 0.0) '(1.0 1.05e-10 0.0)) (vle-vector-iscodirectional '(10.0 0.0 0.0) '(1.0 1.05e-10 0.0))
(vle-vector-isperpendicular '(1.0 0.0 0.0) '(1.05e-10 1.0 0.0)) (vle-vector-isperpendicular '(10.0 0.0 0.0) '(1.05e-10 1.0 0.0))
(vle-vector-isperpendicular '(0.1 0.0 0.0) '(1.05e-10 1.0 0.0)) (vle-vector-normalise '(1.05e-10 0.0 0.0))
(vle-vector-angleto '(1.05e-10 0.0 0.0) '(0.0 1.0 0.0)) (vle-vector-getperpvector '(1.05e-10 0.0 0.0))
(vle-vector-getperpvector '(1.05e-10 0.0 1.0)) (vle-vector-isequal '(1.0 0.0 0.0) '(1.0 2e-10 0.0))
(vle-vector-isequal '(1.0 0.0 0.0) '(1.0 1.41e-10 1.41e-10)) (vle-vector-isequal '(100.0 0.0 0.0) '(100.0 2e-10 0.0))
(vle-vector-iszerolength '(2e-10 0.0 0.0)) (vle-vector-iszerolength '(1.41e-10 1.41e-10 0.0))
(vle-vector-isunitlength '(1.0000000002 0.0 0.0)) (vle-vector-isunitlength '(0.99999999979999998 0.0 0.0))
(vle-vector-isxaxis '(1.0 2e-10 0.0)) (vle-vector-isxaxis '(1.0 1.41e-10 1.41e-10)) (vle-vector-isyaxis '(0.0 1.0000000002 0.0))
(vle-vector-iszaxis '(2e-10 0.0 1.0)) (vle-vector-isparallel '(1.0 0.0 0.0) '(1.0 2e-10 0.0))
(vle-vector-isparallel '(1.0 0.0 0.0) '(-1.0 2e-10 0.0)) (vle-vector-isparallel '(10.0 0.0 0.0) '(1.0 2e-10 0.0))
(vle-vector-isparallel '(0.1 0.0 0.0) '(1.0 2e-10 0.0)) (vle-vector-iscodirectional '(1.0 0.0 0.0) '(1.0 2e-10 0.0))
(vle-vector-iscodirectional '(10.0 0.0 0.0) '(1.0 2e-10 0.0)) (vle-vector-isperpendicular '(1.0 0.0 0.0) '(2e-10 1.0 0.0))
(vle-vector-isperpendicular '(10.0 0.0 0.0) '(2e-10 1.0 0.0)) (vle-vector-isperpendicular '(0.1 0.0 0.0) '(2e-10 1.0 0.0))
(vle-vector-normalise '(2e-10 0.0 0.0)) (vle-vector-angleto '(2e-10 0.0 0.0) '(0.0 1.0 0.0))
(vle-vector-getperpvector '(2e-10 0.0 0.0)) (vle-vector-getperpvector '(2e-10 0.0 1.0))
(vle-vector-isequal '(1.0 0.0 0.0) '(1.0 5e-13 0.0)) (vle-vector-isequal '(1.0 0.0 0.0) '(1.0 3.54e-13 3.54e-13))
(vle-vector-isequal '(100.0 0.0 0.0) '(100.0 5e-13 0.0)) (vle-vector-iszerolength '(5e-13 0.0 0.0))
(vle-vector-iszerolength '(3.54e-13 3.54e-13 0.0)) (vle-vector-isunitlength '(1.0000000000005 0.0 0.0))
(vle-vector-isunitlength '(0.99999999999949996 0.0 0.0)) (vle-vector-isxaxis '(1.0 5e-13 0.0))
(vle-vector-isxaxis '(1.0 3.54e-13 3.54e-13)) (vle-vector-isyaxis '(0.0 1.0000000000005 0.0))
(vle-vector-iszaxis '(5e-13 0.0 1.0)) (vle-vector-isparallel '(1.0 0.0 0.0) '(1.0 5e-13 0.0))
(vle-vector-isparallel '(1.0 0.0 0.0) '(-1.0 5e-13 0.0)) (vle-vector-isparallel '(10.0 0.0 0.0) '(1.0 5e-13 0.0))
(vle-vector-isparallel '(0.1 0.0 0.0) '(1.0 5e-13 0.0)) (vle-vector-iscodirectional '(1.0 0.0 0.0) '(1.0 5e-13 0.0))
(vle-vector-iscodirectional '(10.0 0.0 0.0) '(1.0 5e-13 0.0)) (vle-vector-isperpendicular '(1.0 0.0 0.0) '(5e-13 1.0 0.0))
(vle-vector-isperpendicular '(10.0 0.0 0.0) '(5e-13 1.0 0.0)) (vle-vector-isperpendicular '(0.1 0.0 0.0) '(5e-13 1.0 0.0))
(vle-vector-normalise '(5e-13 0.0 0.0)) (vle-vector-angleto '(5e-13 0.0 0.0) '(0.0 1.0 0.0))
(vle-vector-getperpvector '(5e-13 0.0 0.0)) (vle-vector-getperpvector '(5e-13 0.0 1.0))
(vle-vector-isequal '(1.0 0.0 0.0) '(1.0 9.5e-13 0.0)) (vle-vector-isequal '(1.0 0.0 0.0) '(1.0 6.72e-13 6.72e-13))
(vle-vector-isequal '(100.0 0.0 0.0) '(100.0 9.5e-13 0.0)) (vle-vector-iszerolength '(9.5e-13 0.0 0.0))
(vle-vector-iszerolength '(6.72e-13 6.72e-13 0.0)) (vle-vector-isunitlength '(1.0000000000009499 0.0 0.0))
(vle-vector-isunitlength '(0.99999999999904998 0.0 0.0)) (vle-vector-isxaxis '(1.0 9.5e-13 0.0))
(vle-vector-isxaxis '(1.0 6.72e-13 6.72e-13)) (vle-vector-isyaxis '(0.0 1.0000000000009499 0.0))
(vle-vector-iszaxis '(9.5e-13 0.0 1.0)) (vle-vector-isparallel '(1.0 0.0 0.0) '(1.0 9.5e-13 0.0))
(vle-vector-isparallel '(1.0 0.0 0.0) '(-1.0 9.5e-13 0.0)) (vle-vector-isparallel '(10.0 0.0 0.0) '(1.0 9.5e-13 0.0))
(vle-vector-isparallel '(0.1 0.0 0.0) '(1.0 9.5e-13 0.0)) (vle-vector-iscodirectional '(1.0 0.0 0.0) '(1.0 9.5e-13 0.0))
(vle-vector-iscodirectional '(10.0 0.0 0.0) '(1.0 9.5e-13 0.0)) (vle-vector-isperpendicular '(1.0 0.0 0.0) '(9.5e-13 1.0 0.0))
(vle-vector-isperpendicular '(10.0 0.0 0.0) '(9.5e-13 1.0 0.0)) (vle-vector-isperpendicular '(0.1 0.0 0.0) '(9.5e-13 1.0 0.0))
(vle-vector-normalise '(9.5e-13 0.0 0.0)) (vle-vector-angleto '(9.5e-13 0.0 0.0) '(0.0 1.0 0.0))
(vle-vector-getperpvector '(9.5e-13 0.0 0.0)) (vle-vector-getperpvector '(9.5e-13 0.0 1.0))
(vle-vector-isequal '(1.0 0.0 0.0) '(1.0 1.05e-12 0.0)) (vle-vector-isequal '(1.0 0.0 0.0) '(1.0 7.42e-13 7.42e-13))
(vle-vector-isequal '(100.0 0.0 0.0) '(100.0 1.05e-12 0.0)) (vle-vector-iszerolength '(1.05e-12 0.0 0.0))
(vle-vector-iszerolength '(7.42e-13 7.42e-13 0.0)) (vle-vector-isunitlength '(1.00000000000105 0.0 0.0))
(vle-vector-isunitlength '(0.99999999999894995 0.0 0.0)) (vle-vector-isxaxis '(1.0 1.05e-12 0.0))
(vle-vector-isxaxis '(1.0 7.42e-13 7.42e-13)) (vle-vector-isyaxis '(0.0 1.00000000000105 0.0))
(vle-vector-iszaxis '(1.05e-12 0.0 1.0)) (vle-vector-isparallel '(1.0 0.0 0.0) '(1.0 1.05e-12 0.0))
(vle-vector-isparallel '(1.0 0.0 0.0) '(-1.0 1.05e-12 0.0)) (vle-vector-isparallel '(10.0 0.0 0.0) '(1.0 1.05e-12 0.0))
(vle-vector-isparallel '(0.1 0.0 0.0) '(1.0 1.05e-12 0.0)) (vle-vector-iscodirectional '(1.0 0.0 0.0) '(1.0 1.05e-12 0.0))
(vle-vector-iscodirectional '(10.0 0.0 0.0) '(1.0 1.05e-12 0.0)) (vle-vector-isperpendicular '(1.0 0.0 0.0) '(1.05e-12 1.0 0.0))
(vle-vector-isperpendicular '(10.0 0.0 0.0) '(1.05e-12 1.0 0.0)) (vle-vector-isperpendicular '(0.1 0.0 0.0) '(1.05e-12 1.0 0.0))
(vle-vector-normalise '(1.05e-12 0.0 0.0)) (vle-vector-angleto '(1.05e-12 0.0 0.0) '(0.0 1.0 0.0))
(vle-vector-getperpvector '(1.05e-12 0.0 0.0)) (vle-vector-getperpvector '(1.05e-12 0.0 1.0))
(vle-vector-isequal '(1.0 0.0 0.0) '(1.0 2e-12 0.0)) (vle-vector-isequal '(1.0 0.0 0.0) '(1.0 1.41e-12 1.41e-12))
(vle-vector-isequal '(100.0 0.0 0.0) '(100.0 2e-12 0.0)) (vle-vector-iszerolength '(2e-12 0.0 0.0))
(vle-vector-iszerolength '(1.41e-12 1.41e-12 0.0)) (vle-vector-isunitlength '(1.000000000002 0.0 0.0))
(vle-vector-isunitlength '(0.99999999999800004 0.0 0.0)) (vle-vector-isxaxis '(1.0 2e-12 0.0))
(vle-vector-isxaxis '(1.0 1.41e-12 1.41e-12)) (vle-vector-isyaxis '(0.0 1.000000000002 0.0))
(vle-vector-iszaxis '(2e-12 0.0 1.0)) (vle-vector-isparallel '(1.0 0.0 0.0) '(1.0 2e-12 0.0))
(vle-vector-isparallel '(1.0 0.0 0.0) '(-1.0 2e-12 0.0)) (vle-vector-isparallel '(10.0 0.0 0.0) '(1.0 2e-12 0.0))
(vle-vector-isparallel '(0.1 0.0 0.0) '(1.0 2e-12 0.0)) (vle-vector-iscodirectional '(1.0 0.0 0.0) '(1.0 2e-12 0.0))
(vle-vector-iscodirectional '(10.0 0.0 0.0) '(1.0 2e-12 0.0)) (vle-vector-isperpendicular '(1.0 0.0 0.0) '(2e-12 1.0 0.0))
(vle-vector-isperpendicular '(10.0 0.0 0.0) '(2e-12 1.0 0.0)) (vle-vector-isperpendicular '(0.1 0.0 0.0) '(2e-12 1.0 0.0))
(vle-vector-normalise '(2e-12 0.0 0.0)) (vle-vector-angleto '(2e-12 0.0 0.0) '(0.0 1.0 0.0))
(vle-vector-getperpvector '(2e-12 0.0 0.0)) (vle-vector-getperpvector '(2e-12 0.0 1.0)) (vle-vector-settolerance 0.01)
(vle-vector-gettolerance) (vle-vector-isequal '(1.0 0.0 0.0) '(1.0 0.005 0.0))
(vle-vector-isequal '(1.0 0.0 0.0) '(1.0 0.00354 0.00354)) (vle-vector-isequal '(100.0 0.0 0.0) '(100.0 0.005 0.0))
(vle-vector-iszerolength '(0.005 0.0 0.0)) (vle-vector-iszerolength '(0.00354 0.00354 0.0))
(vle-vector-isunitlength '(1.0049999999999999 0.0 0.0)) (vle-vector-isunitlength '(0.995 0.0 0.0))
(vle-vector-isxaxis '(1.0 0.005 0.0)) (vle-vector-isxaxis '(1.0 0.00354 0.00354))
(vle-vector-isyaxis '(0.0 1.0049999999999999 0.0)) (vle-vector-iszaxis '(0.005 0.0 1.0))
(vle-vector-isparallel '(1.0 0.0 0.0) '(1.0 0.005 0.0)) (vle-vector-isparallel '(1.0 0.0 0.0) '(-1.0 0.005 0.0))
(vle-vector-isparallel '(10.0 0.0 0.0) '(1.0 0.005 0.0)) (vle-vector-isparallel '(0.1 0.0 0.0) '(1.0 0.005 0.0))
(vle-vector-iscodirectional '(1.0 0.0 0.0) '(1.0 0.005 0.0)) (vle-vector-iscodirectional '(10.0 0.0 0.0) '(1.0 0.005 0.0))
(vle-vector-isperpendicular '(1.0 0.0 0.0) '(0.005 1.0 0.0)) (vle-vector-isperpendicular '(10.0 0.0 0.0) '(0.005 1.0 0.0))
(vle-vector-isperpendicular '(0.1 0.0 0.0) '(0.005 1.0 0.0)) (vle-vector-normalise '(0.005 0.0 0.0))
(vle-vector-angleto '(0.005 0.0 0.0) '(0.0 1.0 0.0)) (vle-vector-getperpvector '(0.005 0.0 0.0))
(vle-vector-getperpvector '(0.005 0.0 1.0)) (vle-vector-isequal '(1.0 0.0 0.0) '(1.0 0.0095 0.0))
(vle-vector-isequal '(1.0 0.0 0.0) '(1.0 0.00672 0.00672)) (vle-vector-isequal '(100.0 0.0 0.0) '(100.0 0.0095 0.0))
(vle-vector-iszerolength '(0.0095 0.0 0.0)) (vle-vector-iszerolength '(0.00672 0.00672 0.0))
(vle-vector-isunitlength '(1.0095000000000001 0.0 0.0)) (vle-vector-isunitlength '(0.99050000000000005 0.0 0.0))
(vle-vector-isxaxis '(1.0 0.0095 0.0)) (vle-vector-isxaxis '(1.0 0.00672 0.00672))
(vle-vector-isyaxis '(0.0 1.0095000000000001 0.0)) (vle-vector-iszaxis '(0.0095 0.0 1.0))
(vle-vector-isparallel '(1.0 0.0 0.0) '(1.0 0.0095 0.0)) (vle-vector-isparallel '(1.0 0.0 0.0) '(-1.0 0.0095 0.0))
(vle-vector-isparallel '(10.0 0.0 0.0) '(1.0 0.0095 0.0)) (vle-vector-isparallel '(0.1 0.0 0.0) '(1.0 0.0095 0.0))
(vle-vector-iscodirectional '(1.0 0.0 0.0) '(1.0 0.0095 0.0)) (vle-vector-iscodirectional '(10.0 0.0 0.0) '(1.0 0.0095 0.0))
(vle-vector-isperpendicular '(1.0 0.0 0.0) '(0.0095 1.0 0.0)) (vle-vector-isperpendicular '(10.0 0.0 0.0) '(0.0095 1.0 0.0))
(vle-vector-isperpendicular '(0.1 0.0 0.0) '(0.0095 1.0 0.0)) (vle-vector-normalise '(0.0095 0.0 0.0))
(vle-vector-angleto '(0.0095 0.0 0.0) '(0.0 1.0 0.0)) (vle-vector-getperpvector '(0.0095 0.0 0.0))
(vle-vector-getperpvector '(0.0095 0.0 1.0)) (vle-vector-isequal '(1.0 0.0 0.0) '(1.0 0.0105 0.0))
(vle-vector-isequal '(1.0 0.0 0.0) '(1.0 0.00742 0.00742)) (vle-vector-isequal '(100.0 0.0 0.0) '(100.0 0.0105 0.0))
(vle-vector-iszerolength '(0.0105 0.0 0.0)) (vle-vector-iszerolength '(0.00742 0.00742 0.0))
(vle-vector-isunitlength '(1.0105 0.0 0.0)) (vle-vector-isunitlength '(0.98950000000000005 0.0 0.0))
(vle-vector-isxaxis '(1.0 0.0105 0.0)) (vle-vector-isxaxis '(1.0 0.00742 0.00742)) (vle-vector-isyaxis '(0.0 1.0105 0.0))
(vle-vector-iszaxis '(0.0105 0.0 1.0)) (vle-vector-isparallel '(1.0 0.0 0.0) '(1.0 0.0105 0.0))
(vle-vector-isparallel '(1.0 0.0 0.0) '(-1.0 0.0105 0.0)) (vle-vector-isparallel '(10.0 0.0 0.0) '(1.0 0.0105 0.0))
(vle-vector-isparallel '(0.1 0.0 0.0) '(1.0 0.0105 0.0)) (vle-vector-iscodirectional '(1.0 0.0 0.0) '(1.0 0.0105 0.0))
(vle-vector-iscodirectional '(10.0 0.0 0.0) '(1.0 0.0105 0.0)) (vle-vector-isperpendicular '(1.0 0.0 0.0) '(0.0105 1.0 0.0))
(vle-vector-isperpendicular '(10.0 0.0 0.0) '(0.0105 1.0 0.0)) (vle-vector-isperpendicular '(0.1 0.0 0.0) '(0.0105 1.0 0.0))
(vle-vector-normalise '(0.0105 0.0 0.0)) (vle-vector-angleto '(0.0105 0.0 0.0) '(0.0 1.0 0.0))
(vle-vector-getperpvector '(0.0105 0.0 0.0)) (vle-vector-getperpvector '(0.0105 0.0 1.0))
(vle-vector-isequal '(1.0 0.0 0.0) '(1.0 0.02 0.0)) (vle-vector-isequal '(1.0 0.0 0.0) '(1.0 0.0141 0.0141))
(vle-vector-isequal '(100.0 0.0 0.0) '(100.0 0.02 0.0)) (vle-vector-iszerolength '(0.02 0.0 0.0))
(vle-vector-iszerolength '(0.0141 0.0141 0.0)) (vle-vector-isunitlength '(1.02 0.0 0.0))
(vle-vector-isunitlength '(0.97999999999999998 0.0 0.0)) (vle-vector-isxaxis '(1.0 0.02 0.0))
(vle-vector-isxaxis '(1.0 0.0141 0.0141)) (vle-vector-isyaxis '(0.0 1.02 0.0)) (vle-vector-iszaxis '(0.02 0.0 1.0))
(vle-vector-isparallel '(1.0 0.0 0.0) '(1.0 0.02 0.0)) (vle-vector-isparallel '(1.0 0.0 0.0) '(-1.0 0.02 0.0))
(vle-vector-isparallel '(10.0 0.0 0.0) '(1.0 0.02 0.0)) (vle-vector-isparallel '(0.1 0.0 0.0) '(1.0 0.02 0.0))
(vle-vector-iscodirectional '(1.0 0.0 0.0) '(1.0 0.02 0.0)) (vle-vector-iscodirectional '(10.0 0.0 0.0) '(1.0 0.02 0.0))
(vle-vector-isperpendicular '(1.0 0.0 0.0) '(0.02 1.0 0.0)) (vle-vector-isperpendicular '(10.0 0.0 0.0) '(0.02 1.0 0.0))
(vle-vector-isperpendicular '(0.1 0.0 0.0) '(0.02 1.0 0.0)) (vle-vector-normalise '(0.02 0.0 0.0))
(vle-vector-angleto '(0.02 0.0 0.0) '(0.0 1.0 0.0)) (vle-vector-getperpvector '(0.02 0.0 0.0))
(vle-vector-getperpvector '(0.02 0.0 1.0)) (vle-vector-isperpendicular '(0.0 0.0 0.0) '(1.0 0.0 0.0))
(vle-vector-isparallel '(0.0 0.0 0.0) '(1.0 0.0 0.0)) (vle-vector-iscodirectional '(0.0 0.0 0.0) '(1.0 0.0 0.0))
(vle-vector-iscodirectional '(1.0 0.0 0.0) '(0.0 0.0 0.0)) (vle-vector-angletoref '(0.0 0.0 0.0) '(1.0 0.0 0.0) '(0.0 0.0 1.0))
(vle-vector-getucs '(0.005 0.0 0.0)) (vle-vector-getucs '(0.0 0.005 1.0)) (vle-vector-settolerance 0) (vle-vector-gettolerance)
(vle-vector-isequal '(1 0 0) '(1 0 0)) (vle-vector-isunitlength '(1 0 0)) (vle-vector-iszerolength '(0 0 0))
(vle-vector-isparallel '(1 0 0) '(2 0 0)) (vle-vector-isperpendicular '(1 0 0) '(0 1 0)) (vle-vector-settolerance -1.0)
(vle-vector-gettolerance) (vle-vector-isequal '(1 0 0) '(1 0 0)) (vle-vector-settolerance nil) (vle-vector-settolerance \"a\")
(vle-vector-settolerance) (vle-vector-settolerance 1e-10)"))
    (let ((clautolisp.autolisp-builtins-core::*vle-vector-tolerance* 1d-10) (clautolisp.autolisp-builtins-core::*vle-vector-equality* 1d-12))
      (%added-functions-give :bricscad-v25 setup calls
                    "\"0.00000000\" \"NIL\" \"NIL\" \"NIL\" \"T\" \"T\" \"T\" \"T\" \"NIL\" \"NIL\" \"NIL\" \"NIL\" \"T\" \"T\" \"NIL\" \"T\" \"NIL\" \"NIL\" \"T\" \"NIL\" \"T\"
\"(0.00000000 0.00000000 0.00000000 )\" \"1.57079633\" \"(0.00000000 1.00000000 0.00000000 )\" \"(1.00000000 0.00000000 0.00000000 )\"
\"NIL\" \"NIL\" \"NIL\" \"T\" \"T\" \"T\" \"T\" \"NIL\" \"NIL\" \"NIL\" \"NIL\" \"T\" \"T\" \"NIL\" \"T\" \"NIL\" \"NIL\" \"T\" \"NIL\" \"T\"
\"(0.00000000 0.00000000 0.00000000 )\" \"1.57079633\" \"(0.00000000 1.00000000 0.00000000 )\" \"(1.00000000 0.00000000 0.00000000 )\"
\"NIL\" \"NIL\" \"NIL\" \"NIL\" \"NIL\" \"NIL\" \"NIL\" \"NIL\" \"NIL\" \"NIL\" \"NIL\" \"NIL\" \"NIL\" \"NIL\" \"T\" \"NIL\" \"NIL\" \"NIL\" \"NIL\" \"T\"
\"(1.00000000 0.00000000 0.00000000 )\" \"1.57079633\" \"(0.00000000 1.00000000 0.00000000 )\" \"(0.00000000 1.00000000 0.00000000 )\"
\"NIL\" \"NIL\" \"NIL\" \"NIL\" \"NIL\" \"NIL\" \"NIL\" \"NIL\" \"NIL\" \"NIL\" \"NIL\" \"NIL\" \"NIL\" \"NIL\" \"T\" \"NIL\" \"NIL\" \"NIL\" \"NIL\" \"T\"
\"(1.00000000 0.00000000 0.00000000 )\" \"1.57079633\" \"(0.00000000 1.00000000 0.00000000 )\" \"(0.00000000 1.00000000 0.00000000 )\"
\"T\" \"T\" \"T\" \"T\" \"T\" \"T\" \"T\" \"T\" \"T\" \"T\" \"T\" \"T\" \"T\" \"T\" \"T\" \"T\" \"T\" \"T\" \"T\" \"T\" \"(0.00000000 0.00000000 0.00000000 )\"
\"1.57079633\" \"(0.00000000 0.00000000 0.00000000 )\" \"(1.00000000 0.00000000 0.00000000 )\" \"T\" \"T\" \"T\" \"T\" \"T\" \"T\" \"T\" \"T\" \"T\" \"T\"
\"T\" \"T\" \"T\" \"T\" \"T\" \"T\" \"T\" \"T\" \"T\" \"T\" \"(0.00000000 0.00000000 0.00000000 )\" \"1.57079633\" \"(0.00000000 0.00000000 0.00000000 )\"
\"(1.00000000 0.00000000 0.00000000 )\" \"NIL\" \"NIL\" \"NIL\" \"T\" \"T\" \"T\" \"T\" \"NIL\" \"NIL\" \"NIL\" \"NIL\" \"T\" \"T\" \"T\" \"T\" \"NIL\" \"NIL\" \"T\"
\"T\" \"T\" \"(0.00000000 0.00000000 0.00000000 )\" \"1.57079633\" \"(0.00000000 1.00000000 0.00000000 )\"
\"(1.00000000 0.00000000 0.00000000 )\" \"NIL\" \"NIL\" \"NIL\" \"T\" \"T\" \"T\" \"T\" \"NIL\" \"NIL\" \"NIL\" \"NIL\" \"T\" \"T\" \"T\" \"T\" \"NIL\" \"NIL\" \"T\"
\"T\" \"T\" \"(0.00000000 0.00000000 0.00000000 )\" \"1.57079633\" \"(0.00000000 1.00000000 0.00000000 )\"
\"(1.00000000 0.00000000 0.00000000 )\" \"T\" \"0.01000000\" \"T\" \"T\" \"T\" \"T\" \"T\" \"T\" \"T\" \"T\" \"T\" \"T\" \"T\" \"T\" \"T\" \"NIL\" \"T\" \"T\" \"T\" \"T\"
\"NIL\" \"T\" \"(0.00500000 0.00000000 0.00000000 )\" \"1.57079633\" \"(0.00000000 0.00500000 0.00000000 )\"
\"(1.00000000 0.00000000 0.00000000 )\" \"T\" \"T\" \"T\" \"T\" \"T\" \"T\" \"T\" \"T\" \"T\" \"T\" \"T\" \"T\" \"T\" \"NIL\" \"T\" \"T\" \"T\" \"T\" \"NIL\" \"T\"
\"(0.00950000 0.00000000 0.00000000 )\" \"1.57079633\" \"(0.00000000 0.00950000 0.00000000 )\" \"(1.00000000 0.00000000 0.00000000 )\"
\"NIL\" \"NIL\" \"NIL\" \"NIL\" \"NIL\" \"NIL\" \"NIL\" \"NIL\" \"NIL\" \"NIL\" \"NIL\" \"NIL\" \"NIL\" \"NIL\" \"T\" \"NIL\" \"NIL\" \"NIL\" \"NIL\" \"T\"
\"(1.00000000 0.00000000 0.00000000 )\" \"1.57079633\" \"(0.00000000 1.00000000 0.00000000 )\" \"(0.00000000 1.00000000 0.00000000 )\"
\"NIL\" \"NIL\" \"NIL\" \"NIL\" \"NIL\" \"NIL\" \"NIL\" \"NIL\" \"NIL\" \"NIL\" \"NIL\" \"NIL\" \"NIL\" \"NIL\" \"T\" \"NIL\" \"NIL\" \"NIL\" \"NIL\" \"T\"
\"(1.00000000 0.00000000 0.00000000 )\" \"1.57079633\" \"(0.00000000 1.00000000 0.00000000 )\" \"(0.00000000 1.00000000 0.00000000 )\"
\"T\" \"NIL\" \"NIL\" \"NIL\" \"0.00000000\" nil \"((1.00000000 0.00000000 0.00000000 ) (0.00000000 0.99998750 -0.00499994 ) )\" \"T\"
\"0.00000000\" \"T\" \"T\" \"T\" \"T\" \"T\" \"T\" \"-1.00000000\" \"T\" \"ERROR\" \"ERROR\" \"ERROR\" \"T\""))))

(test parts-of-file-names
  (let ((setup "(defun rf-p (rfp-x) (cond ((null rfp-x) \"nil\") ((= 'LIST (type rfp-x)) (rf-l rfp-x \"(\")) ((= 'ENAME (type rfp-x)) \"<ename>\") ((= 'VLA-OBJECT (type rfp-x)) (rf-v rfp-x))
  ((= 'variant (type rfp-x)) (strcat \"<v\" (itoa (vlax-variant-type rfp-x)) \" \" (rf-p (vlax-variant-value rfp-x)) \">\")) ((= 'safearray (type rfp-x)) (strcat \"<a \" (rf-p (vl-catch-all-apply 'vlax-safearray->list (cons rfp-x nil))) \">\"))
  ((vl-catch-all-error-p rfp-x) \"err\") ((= 'REAL (type rfp-x)) (rtos rfp-x 2 8)) (T (vl-prin1-to-string rfp-x))))
(defun rf-v (rfv-x / rfv-n) (setq rfv-n (vl-catch-all-apply 'vlax-get-property (list rfv-x 'ObjectName))) (if (vl-catch-all-error-p rfv-n) \"<vla>\" (strcat \"<\" rfv-n \">\")))
(defun rf-l (rfl-x rfl-s) (while (= 'LIST (type rfl-x)) (if rfl-x (setq rfl-s (strcat rfl-s (rf-p (car rfl-x)) \" \") rfl-x (cdr rfl-x)) (setq rfl-x 'rf-end))) (if (= rfl-x 'rf-end) (strcat rfl-s \")\") (if rfl-x (strcat rfl-s \". \" (rf-p rfl-x) \")\") (strcat rfl-s \")\"))))
(setvar \"CMDECHO\" 0) (setvar \"OSMODE\" 0) (setvar \"DIMZIN\" 0)

(entmake '((0 . \"LINE\") (8 . \"0\") (10 0.0 0.0 0.0) (11 3.0 4.0 0.0))) (setq rv-e (entlast) rv-s (ssget \"_X\") rv-v (vlax-make-variant 5) rv-a (vlax-make-safearray vlax-vbdouble '(0 . 2)) rv-o (vlax-ename->vla-object rv-e))")
        (calls "(fnsplitl \"\") (fnsplitl \"b\") (fnsplitl \"b.dwg\") (fnsplitl \".dwg\") (fnsplitl \"b.\") (fnsplitl \"b.c.d\") (fnsplitl \"c:\")
(fnsplitl \"c:b.dwg\") (fnsplitl \"c:\\\\\") (fnsplitl \"c:\\\\a\") (fnsplitl \"c:\\\\a\\\\\") (fnsplitl \"c:\\\\a\\\\b\") (fnsplitl \"c:\\\\a\\\\b.dwg\")
(fnsplitl \"c:\\\\a.x\\\\b\") (fnsplitl \"c:/a/b.dwg\") (fnsplitl \"c:/a\\\\b.dwg\") (fnsplitl \"c:\\\\a/b.dwg\") (fnsplitl \"/\") (fnsplitl \"\\\\\")
(fnsplitl \"/a\") (fnsplitl \"\\\\\\\\srv\\\\s\\\\b.dwg\") (fnsplitl \"a/\") (fnsplitl \"a.b/\") (fnsplitl \"..\") (fnsplitl \"..\\\\b.dwg\")
(fnsplitl \".\") (fnsplitl \"a\\\\..\") (fnsplitl \"c:\\\\a b\\\\c d.e f\") (fnsplitl \" b.dwg \") (fnsplitl \"B.DWG\") (fnsplitl \"c:\\\\a\\\\.b\")
(fnsplitl \"*.dwg\") (fnsplitl nil) (fnsplitl 5) (fnsplitl 'a) (fnsplitl) (fnsplitl \"a\" \"b\") (xstrcase \"aBc\") (xstrcase \"\")
(xstrcase \"a1 z\") (xstrcase \"ea.dwg\") (xstrcase \"aBc\" T) (xstrcase \"aBc\" nil) (xstrcase nil) (xstrcase 5) (xstrcase 'a)
(xstrcase) (xstrcase '(\"a\")) (vl-nanp 0) (vl-nanp 5) (vl-nanp 1.5) (vl-nanp nil) (vl-nanp \"a\") (vl-nanp 'a) (vl-nanp '(1.0))
(vl-nanp T) (vl-nanp rv-e) (vl-nanp (exp 1000.0)) (vl-nanp (- (exp 1000.0))) (vl-nanp (- (exp 1000.0) (exp 1000.0)))
(vl-nanp (sqrt -1.0)) (vl-nanp 1e308) (vl-nanp (* 1e308 10.0)) (vl-nanp) (vl-nanp 1.0 2.0) (vl-infp 0) (vl-infp 5) (vl-infp 1.5)
(vl-infp nil) (vl-infp \"a\") (vl-infp 'a) (vl-infp '(1.0)) (vl-infp T) (vl-infp rv-e) (vl-infp (exp 1000.0))
(vl-infp (- (exp 1000.0))) (vl-infp (- (exp 1000.0) (exp 1000.0))) (vl-infp (sqrt -1.0)) (vl-infp 1e308)
(vl-infp (* 1e308 10.0)) (vl-infp) (vl-infp 1.0 2.0)"))
    (%added-functions-give :autocad-2022 setup calls
                    "\"NIL\" \"(\\\"\\\" \\\"B\\\" \\\"\\\" )\" \"(\\\"\\\" \\\"B\\\" \\\".DWG\\\" )\" \"NIL\" \"(\\\"\\\" \\\"B\\\" \\\".\\\" )\" \"(\\\"\\\" \\\"B.C\\\" \\\".D\\\" )\" \"NIL\" nil \"NIL\"
\"(\\\"C:\\\\\\\\\\\" \\\"A\\\" \\\"\\\" )\" \"NIL\" \"(\\\"C:\\\\\\\\A\\\\\\\\\\\" \\\"B\\\" \\\"\\\" )\" \"(\\\"C:\\\\\\\\A\\\\\\\\\\\" \\\"B\\\" \\\".DWG\\\" )\"
\"(\\\"C:\\\\\\\\A.X\\\\\\\\\\\" \\\"B\\\" \\\"\\\" )\" \"(\\\"C:\\\\\\\\A\\\\\\\\\\\" \\\"B\\\" \\\".DWG\\\" )\" \"(\\\"C:\\\\\\\\A\\\\\\\\\\\" \\\"B\\\" \\\".DWG\\\" )\"
\"(\\\"C:\\\\\\\\A\\\\\\\\\\\" \\\"B\\\" \\\".DWG\\\" )\" \"NIL\" \"NIL\" nil \"(\\\"\\\\\\\\\\\\\\\\SRV\\\\\\\\S\\\\\\\\\\\" \\\"B\\\" \\\".DWG\\\" )\" \"NIL\" \"NIL\" \"NIL\" nil \"NIL\"
\"NIL\" \"(\\\"C:\\\\\\\\A B\\\\\\\\\\\" \\\"C D\\\" \\\".E F\\\" )\" \"(\\\"\\\" \\\"B\\\" \\\".DWG\\\" )\" \"(\\\"\\\" \\\"B\\\" \\\".DWG\\\" )\" \"NIL\" \"NIL\" \"ERROR\" \"ERROR\"
\"ERROR\" \"ERROR\" \"ERROR\" \"\\\"ABC\\\"\" \"\\\"\\\"\" \"\\\"A1 Z\\\"\" \"\\\"EA.DWG\\\"\" \"ERROR\" \"ERROR\" \"ERROR\" \"ERROR\" \"ERROR\" \"ERROR\" \"ERROR\" \"NIL\"
\"NIL\" \"NIL\" \"ERROR\" \"ERROR\" \"ERROR\" \"ERROR\" \"ERROR\" \"ERROR\" \"NIL\" \"NIL\" nil \"ERROR\" \"NIL\" \"NIL\" \"ERROR\" \"ERROR\" \"NIL\" \"NIL\"
\"NIL\" \"ERROR\" \"ERROR\" \"ERROR\" \"ERROR\" \"ERROR\" \"ERROR\" \"T\" \"T\" \"NIL\" \"ERROR\" \"NIL\" \"T\" \"ERROR\" \"ERROR\"")
    (%added-functions-give :bricscad-v25 setup calls
                    "\"NIL\" \"(\\\"\\\" \\\"B\\\" \\\"\\\" )\" \"(\\\"\\\" \\\"B\\\" \\\".DWG\\\" )\" \"(\\\"\\\" \\\"\\\" \\\".DWG\\\" )\" \"(\\\"\\\" \\\"B\\\" \\\".\\\" )\" \"(\\\"\\\" \\\"B.C\\\" \\\".D\\\" )\"
\"(\\\"C:\\\" \\\"\\\" \\\"\\\" )\" \"(\\\"C:\\\" \\\"B\\\" \\\".DWG\\\" )\" \"(\\\"C:\\\\\\\\\\\" \\\"\\\" \\\"\\\" )\" \"(\\\"C:\\\\\\\\\\\" \\\"A\\\" \\\"\\\" )\"
\"(\\\"C:\\\\\\\\A\\\\\\\\\\\" \\\"\\\" \\\"\\\" )\" \"(\\\"C:\\\\\\\\A\\\\\\\\\\\" \\\"B\\\" \\\"\\\" )\" \"(\\\"C:\\\\\\\\A\\\\\\\\\\\" \\\"B\\\" \\\".DWG\\\" )\"
\"(\\\"C:\\\\\\\\A.X\\\\\\\\\\\" \\\"B\\\" \\\"\\\" )\" \"(\\\"C:/A/\\\" \\\"B\\\" \\\".DWG\\\" )\" \"(\\\"C:/A\\\\\\\\\\\" \\\"B\\\" \\\".DWG\\\" )\"
\"(\\\"C:\\\\\\\\A/\\\" \\\"B\\\" \\\".DWG\\\" )\" \"(\\\"/\\\" \\\"\\\" \\\"\\\" )\" \"(\\\"\\\\\\\\\\\" \\\"\\\" \\\"\\\" )\" \"(\\\"/\\\" \\\"A\\\" \\\"\\\" )\"
\"(\\\"\\\\\\\\\\\\\\\\SRV\\\\\\\\S\\\\\\\\\\\" \\\"B\\\" \\\".DWG\\\" )\" \"(\\\"A/\\\" \\\"\\\" \\\"\\\" )\" \"(\\\"A.B/\\\" \\\"\\\" \\\"\\\" )\" \"(\\\"\\\" \\\".\\\" \\\".\\\" )\"
\"(\\\"..\\\\\\\\\\\" \\\"B\\\" \\\".DWG\\\" )\" \"(\\\"\\\" \\\"\\\" \\\".\\\" )\" \"(\\\"A\\\\\\\\\\\" \\\".\\\" \\\".\\\" )\" \"(\\\"C:\\\\\\\\A B\\\\\\\\\\\" \\\"C D\\\" \\\".E F\\\" )\"
\"(\\\"\\\" \\\" B\\\" \\\".DWG \\\" )\" \"(\\\"\\\" \\\"B\\\" \\\".DWG\\\" )\" \"(\\\"C:\\\\\\\\A\\\\\\\\\\\" \\\"\\\" \\\".B\\\" )\" \"(\\\"\\\" \\\"*\\\" \\\".DWG\\\" )\" \"ERROR\" \"ERROR\"
\"ERROR\" \"ERROR\" \"ERROR\" \"\\\"ABC\\\"\" \"\\\"\\\"\" \"\\\"A1 Z\\\"\" \"\\\"EA.DWG\\\"\" \"ERROR\" \"ERROR\" \"ERROR\" \"ERROR\" \"ERROR\" \"ERROR\" \"ERROR\" \"NIL\"
\"NIL\" \"NIL\" \"ERROR\" \"ERROR\" \"ERROR\" \"ERROR\" \"ERROR\" \"ERROR\" \"NIL\" \"NIL\" \"T\" \"ERROR\" \"NIL\" \"NIL\" \"ERROR\" \"ERROR\" \"NIL\" \"NIL\"
\"NIL\" \"ERROR\" \"ERROR\" \"ERROR\" \"ERROR\" \"ERROR\" \"ERROR\" \"T\" \"T\" \"NIL\" \"ERROR\" \"NIL\" \"T\" \"ERROR\" \"ERROR\"")))

(test search-without-the-third-argument
  "BricsCAD wants it; the other dialects of clautolisp do without."
  (is (string-equal "(2 3)" (%dialect-print :clautolisp "(vle-search 2 '(1 2 3))")))
  (is (string-equal "T" (%dialect-print :bricscad-v25 "(vl-catch-all-error-p (vl-catch-all-apply 'vle-search '(2 (1 2 3))))"))))
