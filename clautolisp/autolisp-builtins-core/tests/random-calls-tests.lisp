(in-package #:clautolisp.autolisp-builtins-core.tests)

(in-suite autolisp-builtins-core-suite)

;;;; Calls of functions of strings, numbers and lists with arguments taken at random, and more on what they showed, with the answers of
;;;; AutoCAD 2022 and BricsCAD V25, 2026-12-29: probe-random-calls-2.lsp and probe-order-of-sorting.lsp

(defun %random-calls-give (dialect setup calls answers)
  "CALLS one after the other, after SETUP; ANSWERS are their texts, nil where clautolisp does not follow the product."
  (let ((got (%dialect-print
              dialect
              (format nil "(progn (vl-load-com) ~A (setq rf-wrong nil rf-answers '(~A))
(foreach rf-x '(~A) (setq rf-1r (vl-catch-all-apply 'eval (list rf-x)) rf-1r (if (vl-catch-all-error-p rf-1r) \"ERROR\" (strcase (rf-p rf-1r))))
 (if (and (car rf-answers) (/= rf-1r (car rf-answers))) (setq rf-wrong (cons (list rf-x rf-1r (car rf-answers)) rf-wrong))) (setq rf-answers (cdr rf-answers)))
 rf-wrong)" setup answers calls))))
    (is (string-equal "nil" got) "~A: ~A" dialect got)))

(test random-calls
  (let ((setup "(defun rf-p (rfp-x) (cond ((null rfp-x) \"nil\") ((= 'LIST (type rfp-x)) (rf-l rfp-x \"(\")) ((= 'ENAME (type rfp-x)) \"<ename>\") ((= 'VLA-OBJECT (type rfp-x)) (rf-v rfp-x))
  ((= 'variant (type rfp-x)) (strcat \"<v\" (itoa (vlax-variant-type rfp-x)) \" \" (rf-p (vlax-variant-value rfp-x)) \">\")) ((= 'safearray (type rfp-x)) (strcat \"<a \" (rf-p (vl-catch-all-apply 'vlax-safearray->list (cons rfp-x nil))) \">\"))
  ((vl-catch-all-error-p rfp-x) \"err\") ((= 'REAL (type rfp-x)) (rtos rfp-x 2 8)) (T (vl-prin1-to-string rfp-x))))
(defun rf-v (rfv-x / rfv-n) (setq rfv-n (vl-catch-all-apply 'vlax-get-property (list rfv-x 'ObjectName))) (if (vl-catch-all-error-p rfv-n) \"<vla>\" (strcat \"<\" rfv-n \">\")))
(defun rf-l (rfl-x rfl-s) (while (= 'LIST (type rfl-x)) (if rfl-x (setq rfl-s (strcat rfl-s (rf-p (car rfl-x)) \" \") rfl-x (cdr rfl-x)) (setq rfl-x 'rf-end))) (if (= rfl-x 'rf-end) (strcat rfl-s \")\") (if rfl-x (strcat rfl-s \". \" (rf-p rfl-x) \")\") (strcat rfl-s \")\"))))
(setvar \"CMDECHO\" 0) (setvar \"OSMODE\" 0) (setvar \"DIMZIN\" 0)

")
        (calls "(vl-string-trim 'foo \"abc\") (vl-string-trim T \"abc\") (vl-string-trim nil \"abc\") (vl-string-trim \"abc\" 'foo)
(vl-string-trim \"abc\" T) (vl-string-trim \"abc\" nil) (vl-string-left-trim 'foo \"abc\") (vl-string-left-trim T \"abc\")
(vl-string-left-trim nil \"abc\") (vl-string-left-trim \"F\" 'foo) (vl-string-left-trim \"F\" T) (vl-string-left-trim \"F\" nil)
(vl-string-right-trim 'foo \"abc\") (vl-string-right-trim T \"abc\") (vl-string-right-trim nil \"abc\")
(vl-string-right-trim \"O\" 'foo) (vl-string-right-trim \"O\" T) (vl-string-right-trim \"O\" nil)
(vl-string-translate 'foo \"ab\" \"abc\") (vl-string-translate T \"ab\" \"abc\") (vl-string-translate nil \"ab\" \"abc\")
(vl-string-translate \"FO\" 'foo \"FOO\") (vl-string-translate \"FO\" T \"FOO\") (vl-string-translate \"FO\" nil \"FOO\")
(vl-string-translate \"FO\" \"ab\" 'foo) (vl-string-translate \"FO\" \"ab\" T) (vl-string-translate \"FO\" \"ab\" nil)
(vl-string-mismatch 'foo \"FO\") (vl-string-mismatch T \"FO\") (vl-string-mismatch nil \"FO\") (vl-string-mismatch \"FO\" 'foo)
(vl-string-mismatch \"FO\" T) (vl-string-mismatch \"FO\" nil) (vl-string-search 'foo \"XFOOD\") (vl-string-search T \"XFOOD\")
(vl-string-search nil \"XFOOD\") (vl-string-search \"O\" 'foo) (vl-string-search \"O\" T) (vl-string-search \"O\" nil)
(vl-string-subst 'foo \"b\" \"abc\") (vl-string-subst T \"b\" \"abc\") (vl-string-subst nil \"b\" \"abc\")
(vl-string-subst \"x\" 'foo \"aFOOb\") (vl-string-subst \"x\" T \"aFOOb\") (vl-string-subst \"x\" \"O\" 'foo) (vl-string-subst \"x\" \"O\" T)
(vl-string-subst \"x\" \"O\" nil) (vl-string-elt 'foo 1) (vl-string-elt T 1) (vl-string-elt nil 1) (vl-string->list 'foo)
(vl-string->list T) (vl-string->list nil) (vl-string-position 79 'foo) (vl-string-position 79 T) (vl-string-position 79 nil)
(strlen 'foo) (strlen T) (strlen nil) (strcase 'foo) (strcase T) (strcase nil) (ascii 'foo) (ascii T) (ascii nil)
(substr 'foo 2) (substr T 2) (substr nil 2) (wcmatch 'foo \"*\") (wcmatch T \"*\") (wcmatch nil \"*\") (strcat 'foo \"a\")
(strcat T \"a\") (strcat nil \"a\") (atoi 'foo) (atoi T) (atoi nil) (vl-filename-base 'foo) (vl-filename-base T)
(vl-filename-base nil) (vl-filename-extension 'foo) (vl-filename-extension T) (vl-filename-extension nil)
(vl-filename-directory 'foo) (vl-filename-directory T) (vl-filename-directory nil) (read 'foo) (read T) (read nil)
(vl-symbol-name 'foo) (vl-symbol-name T) (vl-symbol-name nil) (snvalid 'foo) (snvalid T) (snvalid nil) (distof 'foo) (distof T)
(distof nil) (vl-string-position 0 \"xabca\") (vl-string-position 0 \"xabca\" 0 T) (vl-string-position 0 \"\")
(vl-string-position 97 \"xabca\") (vl-string-position 97 \"xabca\" 0 T) (vl-string-position 97 \"\") (vl-string-position 256 \"xabca\")
(vl-string-position 256 \"xabca\" 0 T) (vl-string-position 256 \"\") (vl-string-position 257 \"xabca\")
(vl-string-position 257 \"xabca\" 0 T) (vl-string-position 257 \"\") (vl-string-position 353 \"xabca\")
(vl-string-position 353 \"xabca\" 0 T) (vl-string-position 353 \"\") (vl-string-position -159 \"xabca\")
(vl-string-position -159 \"xabca\" 0 T) (vl-string-position -159 \"\") (vl-string-position 65535 \"xabca\")
(vl-string-position 65535 \"xabca\" 0 T) (vl-string-position 65535 \"\") (vl-string-position 65536 \"xabca\")
(vl-string-position 65536 \"xabca\" 0 T) (vl-string-position 65536 \"\") (vl-string-position 65633 \"xabca\")
(vl-string-position 65633 \"xabca\" 0 T) (vl-string-position 65633 \"\") (vl-string-position 2147483647 \"xabca\")
(vl-string-position 2147483647 \"xabca\" 0 T) (vl-string-position 2147483647 \"\") (vl-string-position -2147483648 \"xabca\")
(vl-string-position -2147483648 \"xabca\" 0 T) (vl-string-position -2147483648 \"\") (vl-string-position -1 \"xabca\")
(vl-string-position -1 \"xabca\" 0 T) (vl-string-position -1 \"\") (vl-string-position 99 \"xabca\")
(vl-string-position 99 \"xabca\" 0 T) (vl-string-position 99 \"\") (vl-string-position 97.0 \"xabca\")
(vl-string-position 97.6 \"xabca\") (vl-string-position nil \"xabca\") (vl-string-position \"a\" \"xabca\") (rem -2147483648 0.1)
(rem -2147483648 0.1 7) (rem 1e20 7) (rem 1e20 0.1) (rem 1e10 0.3) (rem 5.3 0.1) (rem -5.3 0.1) (rem 5.3 -0.1) (rem 1e300 3.7)
(rem 7 0.0) (rem 7.5 0) (rem 1.5 1e20) (rem 1e-10 1e10) (rem 100 0.1) (rtos (exp 100000.0) 1 4) (rtos (- (exp 100000.0)) 1 0)
(rtos (- (exp 100000.0) (exp 100000.0)) 1 3) (rtos 1e99 1 2) (rtos 1e100 1 2) (rtos 1e20 1 2) (angtos (exp 100000.0) 0 2)
(angtos (- (exp 100000.0)) 0 2) (rtos (exp 100000.0) 2 4) (rtos (- (exp 100000.0)) 2 0)
(rtos (- (exp 100000.0) (exp 100000.0)) 2 3) (rtos 1e99 2 2) (rtos 1e100 2 2) (rtos 1e20 2 2) (angtos (exp 100000.0) 1 2)
(angtos (- (exp 100000.0)) 1 2) (rtos (exp 100000.0) 3 4) (rtos (- (exp 100000.0)) 3 0)
(rtos (- (exp 100000.0) (exp 100000.0)) 3 3) (rtos 1e99 3 2) (rtos 1e100 3 2) (rtos 1e20 3 2) (angtos (exp 100000.0) 2 2)
(angtos (- (exp 100000.0)) 2 2) (rtos (exp 100000.0) 4 4) (rtos (- (exp 100000.0)) 4 0)
(rtos (- (exp 100000.0) (exp 100000.0)) 4 3) (rtos 1e99 4 2) (rtos 1e100 4 2) (rtos 1e20 4 2) (angtos (exp 100000.0) 3 2)
(angtos (- (exp 100000.0)) 3 2) (rtos (exp 100000.0) 5 4) (rtos (- (exp 100000.0)) 5 0)
(rtos (- (exp 100000.0) (exp 100000.0)) 5 3) (rtos 1e99 5 2) (rtos 1e100 5 2) (rtos 1e20 5 2) (angtos (exp 100000.0) 4 2)
(angtos (- (exp 100000.0)) 4 2) (angtos 1e8 0 4) (angtos 1e8 3 4) (angtos 1e9 0 4) (angtos 1e9 3 4) (angtos 1e10 0 4)
(angtos 1e10 3 4) (angtos 2e10 0 4) (angtos 2e10 3 4) (angtos 1e11 0 4) (angtos 1e11 3 4) (angtos 1e12 0 4) (angtos 1e12 3 4)
(angtos 1e13 0 4) (angtos 1e13 3 4) (angtos 1e14 0 4) (angtos 1e14 3 4) (angtos 1e15 0 4) (angtos 1e15 3 4) (angtos 1e16 0 4)
(angtos 1e16 3 4) (angtos 1e17 0 4) (angtos 1e17 3 4) (angtos 1e18 0 4) (angtos 1e18 3 4) (angtos 1e19 0 4) (angtos 1e19 3 4)
(angtos 1e20 0 4) (angtos 1e20 3 4) (angtos 1e25 0 4) (angtos 1e25 3 4) (angtos -1e15 0 4) (angtos -1e15 3 4) (angtos -1e20 0 4)
(angtos -1e20 3 4) (angtos 1e300 0 4) (angtos 1e300 3 4) (chr 0) (chr 256) (chr 1) (strcat \"a\" (chr 256) \"b\")
(vl-string->list (chr 256)) (strlen (chr 256)) (vl-prin1-to-string (chr 256)) (vl-princ-to-string (chr 256)) (ascii (chr 256))
(= \"\" (chr 256)) (chr 127) (chr 27) (chr 160) (chr 512) (chr -256) (chr -1) (chr 97.5) (exp 100000.0) (- (exp 100000.0))
(vl-prin1-to-string (exp 100000.0)) (itoa (fix (exp 100000.0))) (fix 1e20) (fix -1e20) (fix 3e9) (vl-sort-i '(1 1 1) '=)
(vl-sort '(1 1 1) '=) (vl-sort-i '(1 1 1) 'eq) (vl-sort '(1 1 1) 'eq) (vl-sort-i '(1 1 1) '<) (vl-sort '(1 1 1) '<)
(vl-sort-i '(1 1 1) '<=) (vl-sort '(1 1 1) '<=) (vl-sort-i '(1 1 1) '/=) (vl-sort '(1 1 1) '/=)
(vl-sort-i '(1 1 1) '(lambda (rgx rgy) nil)) (vl-sort '(1 1 1) '(lambda (rgx rgy) nil))
(vl-sort-i '(1 1 1) '(lambda (rgx rgy) T)) (vl-sort '(1 1 1) '(lambda (rgx rgy) T)) (vl-sort-i '(1 1 1) 'equal)
(vl-sort '(1 1 1) 'equal) (vl-sort-i '(3 1 2 1 3 2) '=) (vl-sort '(3 1 2 1 3 2) '=) (vl-sort-i '(3 1 2 1 3 2) 'eq)
(vl-sort '(3 1 2 1 3 2) 'eq) (vl-sort-i '(3 1 2 1 3 2) '<) (vl-sort '(3 1 2 1 3 2) '<) (vl-sort-i '(3 1 2 1 3 2) '<=)
(vl-sort '(3 1 2 1 3 2) '<=) (vl-sort-i '(3 1 2 1 3 2) '/=) (vl-sort '(3 1 2 1 3 2) '/=)
(vl-sort-i '(3 1 2 1 3 2) '(lambda (rgx rgy) nil)) (vl-sort '(3 1 2 1 3 2) '(lambda (rgx rgy) nil))
(vl-sort-i '(3 1 2 1 3 2) '(lambda (rgx rgy) T)) (vl-sort '(3 1 2 1 3 2) '(lambda (rgx rgy) T))
(vl-sort-i '(3 1 2 1 3 2) 'equal) (vl-sort '(3 1 2 1 3 2) 'equal) (vl-sort-i '(1 2 3 4 5) '=) (vl-sort '(1 2 3 4 5) '=)
(vl-sort-i '(1 2 3 4 5) 'eq) (vl-sort '(1 2 3 4 5) 'eq) (vl-sort-i '(1 2 3 4 5) '<) (vl-sort '(1 2 3 4 5) '<)
(vl-sort-i '(1 2 3 4 5) '<=) (vl-sort '(1 2 3 4 5) '<=) (vl-sort-i '(1 2 3 4 5) '/=) (vl-sort '(1 2 3 4 5) '/=)
(vl-sort-i '(1 2 3 4 5) '(lambda (rgx rgy) nil)) (vl-sort '(1 2 3 4 5) '(lambda (rgx rgy) nil))
(vl-sort-i '(1 2 3 4 5) '(lambda (rgx rgy) T)) (vl-sort '(1 2 3 4 5) '(lambda (rgx rgy) T)) (vl-sort-i '(1 2 3 4 5) 'equal)
(vl-sort '(1 2 3 4 5) 'equal) (vl-sort-i '(5 4 3 2 1) '=) (vl-sort '(5 4 3 2 1) '=) (vl-sort-i '(5 4 3 2 1) 'eq)
(vl-sort '(5 4 3 2 1) 'eq) (vl-sort-i '(5 4 3 2 1) '<) (vl-sort '(5 4 3 2 1) '<) (vl-sort-i '(5 4 3 2 1) '<=)
(vl-sort '(5 4 3 2 1) '<=) (vl-sort-i '(5 4 3 2 1) '/=) (vl-sort '(5 4 3 2 1) '/=)
(vl-sort-i '(5 4 3 2 1) '(lambda (rgx rgy) nil)) (vl-sort '(5 4 3 2 1) '(lambda (rgx rgy) nil))
(vl-sort-i '(5 4 3 2 1) '(lambda (rgx rgy) T)) (vl-sort '(5 4 3 2 1) '(lambda (rgx rgy) T)) (vl-sort-i '(5 4 3 2 1) 'equal)
(vl-sort '(5 4 3 2 1) 'equal) (vl-sort-i '(1 2) '=) (vl-sort '(1 2) '=) (vl-sort-i '(1 2) 'eq) (vl-sort '(1 2) 'eq)
(vl-sort-i '(1 2) '<) (vl-sort '(1 2) '<) (vl-sort-i '(1 2) '<=) (vl-sort '(1 2) '<=) (vl-sort-i '(1 2) '/=)
(vl-sort '(1 2) '/=) (vl-sort-i '(1 2) '(lambda (rgx rgy) nil)) (vl-sort '(1 2) '(lambda (rgx rgy) nil))
(vl-sort-i '(1 2) '(lambda (rgx rgy) T)) (vl-sort '(1 2) '(lambda (rgx rgy) T)) (vl-sort-i '(1 2) 'equal)
(vl-sort '(1 2) 'equal) (vl-sort-i '(2 1) '=) (vl-sort '(2 1) '=) (vl-sort-i '(2 1) 'eq) (vl-sort '(2 1) 'eq)
(vl-sort-i '(2 1) '<) (vl-sort '(2 1) '<) (vl-sort-i '(2 1) '<=) (vl-sort '(2 1) '<=) (vl-sort-i '(2 1) '/=)
(vl-sort '(2 1) '/=) (vl-sort-i '(2 1) '(lambda (rgx rgy) nil)) (vl-sort '(2 1) '(lambda (rgx rgy) nil))
(vl-sort-i '(2 1) '(lambda (rgx rgy) T)) (vl-sort '(2 1) '(lambda (rgx rgy) T)) (vl-sort-i '(2 1) 'equal)
(vl-sort '(2 1) 'equal) (vl-sort-i '(1 2 3) '=) (vl-sort '(1 2 3) '=) (vl-sort-i '(1 2 3) 'eq) (vl-sort '(1 2 3) 'eq)
(vl-sort-i '(1 2 3) '<) (vl-sort '(1 2 3) '<) (vl-sort-i '(1 2 3) '<=) (vl-sort '(1 2 3) '<=) (vl-sort-i '(1 2 3) '/=)
(vl-sort '(1 2 3) '/=) (vl-sort-i '(1 2 3) '(lambda (rgx rgy) nil)) (vl-sort '(1 2 3) '(lambda (rgx rgy) nil))
(vl-sort-i '(1 2 3) '(lambda (rgx rgy) T)) (vl-sort '(1 2 3) '(lambda (rgx rgy) T)) (vl-sort-i '(1 2 3) 'equal)
(vl-sort '(1 2 3) 'equal) (vl-sort-i '(1 1 2 2) '=) (vl-sort '(1 1 2 2) '=) (vl-sort-i '(1 1 2 2) 'eq) (vl-sort '(1 1 2 2) 'eq)
(vl-sort-i '(1 1 2 2) '<) (vl-sort '(1 1 2 2) '<) (vl-sort-i '(1 1 2 2) '<=) (vl-sort '(1 1 2 2) '<=) (vl-sort-i '(1 1 2 2) '/=)
(vl-sort '(1 1 2 2) '/=) (vl-sort-i '(1 1 2 2) '(lambda (rgx rgy) nil)) (vl-sort '(1 1 2 2) '(lambda (rgx rgy) nil))
(vl-sort-i '(1 1 2 2) '(lambda (rgx rgy) T)) (vl-sort '(1 1 2 2) '(lambda (rgx rgy) T)) (vl-sort-i '(1 1 2 2) 'equal)
(vl-sort '(1 1 2 2) 'equal) (cons \"a\" \"1e3\") (zerop -2) (distof \"-3\" 3) (* -32768 65536)
(vl-string-translate \"\\t x\\n\" 1.5 \"45d\") (vl-consp 0.0) (<= 0 32767) (atan 1e20) (nth 100 '(1 2.0 \"x\" y nil)) (zerop 0.0)
(mapcar 'eq '(1 2.0 \"x\" y nil) '(3 1 2 1)) (<= 123.456 \"12\") (- 2147483647) (append '(1 (2 (3))) '(1 2.0 \"x\" y nil))
(rtos -7.0 2) (subst 2 \"abc\" '(1 2 . 3)) (apply '+ '(1 (2 (3)))) (vl-string-right-trim \"0x10\" \"#\")
(vl-string-search \"1e3\" \" 42 \" 3) (mapcar '= '((a . 1) (b . 2) (a . 3)) '(\"b\" \"a\" \"c\" \"a\")) (vl-member-if 'car '(1 . 2))
(abs 2147483647) (vl-member-if 'zerop '(3 1 2 1)) (rtos 2.5 5) (atom nil) (angtof \"1.5\") (vl-prin1-to-string '(1 2.0 \"x\" y nil))
(vl-string-mismatch \"\\t x\\n\" \"1.5\" 2 3 'a) (vl-string-position nil \"-3\") (snvalid \"c:/dir/file.ext\" -2147483648)
(atof '(65 66 67)) (<= 0.1 nil) (max 10 -2147483648 T) (mapcar '+ '(3 4) '(1 . 2)) (1+ 2.5) (vl-string-trim \"\\t x\\n\" \"*b*\")
(vl-string-search \"aBc12\" \"a,b,c\") (cos \"~a*\") (car '(1 2 3)) (abs -1) (length '(0.0 0.0))
(append '(3 4) '(1 . 2) '((0 . \"LINE\") (8 . \"0\"))) (apply 'max '(3 1 2 1)) (fix 65536) (/ 0.1 -1) (= 3 0 1e10)
(vl-some '< 65536 '(65 66 67)) (- 65536 2147483647) (rtos -1.5) (< -32768 -1.5 1e10) (distof \"c:/dir/file.ext\") (> 65 -1.5 -1.5)
(append '(1 (2 (3))) 10) (vl-remove-if-not 'type '(1.0 2.0 3.0)) (vl-string-position 10 \"c:/dir/file.ext\" 3) (logand 2 3)
(distof \"#\") (vl-consp \"c:/dir/file.ext\") (1- \"a,b,c\") (vl-filename-extension \"@@@\") (min 123.456 65536 -2)
(vl-string-position \" 42 \" \"abc\") (vl-remove-if-not 'listp '(nil)) (vl-filename-base \"c:/dir/file.ext\") (cos 3) (= 3 0)
(vl-string-left-trim \"\" \"a,b,c\") (eq \"1'-6\\\"\" \"[a-c]*\") (vl-member-if 'zerop '(1 (2 (3)))) (atof \"~a*\") (+ 123.456 0.0)
(cddr '(1 2 3)) (vl-string-left-trim \"~a*\" \"1'-6\\\"\") (vl-some 'zerop '(1 2.0 \"x\" y nil)) (vl-filename-base \"*b*\") (cos 0)
(float 3.14159) (~ -1) (mapcar '= '(1 2.0 \"x\" y nil) '(1 2 3)) (* T 32767 1e20) (vl-string-trim \"1e3\" \"N45dE\") (min 10 1 0)
(min 256 1.5 1.0) (angtos '(\"b\" \"a\" \"c\" \"a\") 1) (list 65536 'type) (vl-sort-i '(1 2.0 \"x\" y nil) 0.1) (angtof \"abc\")
(vl-string-mismatch \"a,b,c\" \"@@@\") (strcase \"1.5\" 2147483647) (<= 256 123.456) (strcat \" 42 \" \"\") (max 1e10 -2)
(vl-string-left-trim \"#\" \"aBc12\") (vl-string-left-trim \"foo.lsp\" \"(1 2 3)\") (log 1.5) (vl-member-if-not 'strcase 'car)
(boole 65536 0 256) (cddr '(1 2 . 3)) (vl-member-if 'null '(1 (2 (3)))) (max 1.0 -32768) (itoa -2) (strcase \"[a-c]*\") (- 1 255)
(append '(\"b\" \"a\" \"c\" \"a\") 1e-10 '(nil)) (< '(1 2 3) \"\\t x\\n\") (vl-some 'eq '(1 2.0 \"x\" y nil) '(3 1 2 1))
(append '(1 . 2) '(3 1 2 1) \" 42 \") (equal 1e20 -1.5 -32768) (read \"c:/dir/file.ext\") (read \"#\") (cons 1e-10 'type)
(list 'foo 'foo) (equal 'foo '(\"b\" \"a\" \"c\" \"a\")) (vl-string-left-trim \"1.5\" \"1'-6\\\"\") (listp '(0.0 0.0))
(vl-filename-extension \"45d\") (sqrt 10) (= \"-3\" \"ABC\") (>= \"1'-6\\\"\" \" 42 \") (ascii \"-3\")
(vl-string-mismatch -1 \"N45dE\" 0 2 'type) (member '(nil) \"\\t x\\n\") (apply 'append '(1 (2 (3)))) (<= 65536 100) (angtos 2 5)
(* 2147483647 '(3 1 2 1) -2147483648) (- 0.1) (caddr '(1 2.0 \"x\" y nil)) (angtos 3 5 0) (vl-filename-base \" 42 \") (atoi \"abc\")
(rem \"1'-6\\\"\" 10 1.0) (strlen \"1.5\" \"-3\") (wcmatch \"[a-c]*\" \"ABC\") (list 10 123.456) (atoi \"N45dE\") (type 'foo)
(vl-string-search \"~a*\" \"abc\" 2) (snvalid \"foo.lsp\") (rem \"\\t x\\n\" -32768 1e20) (vl-remove \"a,b,c\" '(1 (2 (3)))) (angtof \"1e3\")
(boundp 'type) (vl-string-search \"a\" \" 42 \") (+ 123.456 1e20 0.1) (atan -32768 1.5) (rtos 'type 4 4) (substr \"12\" -2)
(vl-member-if-not 'null '((0 . \"LINE\") (8 . \"0\"))) (inters '(1 . 2) '(1 2 3) '(1 2.0 \"x\" y nil) 'foo) (type '(1.0 2.0 3.0))
(vl-consp '(0.0 0.0)) (< 3.14159 \"0x10\") (lsh 32767 255) (/= 0.1 'a 0.1) (inters '(0.0 0.0) '(0.0 0.0) '(a b c) '(1 (2 (3))))
(vl-member-if 'atom '(0.0 0.0)) (subst 0.0 '(3 1 2 1) '(1 2 . 3)) (angtos 123.456 3 2)
(vl-string-search \"c:/dir/file.ext\" 1e20 1) (~ 65) (vl-filename-extension \"ABC\") (/= 256 0) (>= \"#\" \"abc\") (1- -2147483648)
(fix \"0x10\") (< -32768 -2147483648) (minusp -1) (atoi \"(1 2 3)\") (cos 256) (rtos 1) (eq 1.5 \"#\") (= '(nil) '(1 . 2))
(logand -32768 \"a\") (< 1e20 1 1) (<= 256 1e20) (vl-string-trim 0.1 \"#\") (equal \"*b*\" \"12\") (atoi \"1e3\")
(vl-list* 2.5 -1.5 '(65 66 67)) (listp 'type) (list \"1.5\" '(3 4)) (read \"\") (strcase 1e10 'foo) (/= 32767 -2)
(minusp 2147483647) (sqrt 1) (cddr '(\"b\" \"a\" \"c\" \"a\")) (polar '(1 2 . 3) 65536 2147483647) (vl-string-mismatch \"~a*\" 3)
(zerop 65) (= -2 256 65536) (vl-member-if-not 'car '(0.0 0.0)) (* 1.0 -1) (vl-string-translate \"abc\" \"1'-6\\\"\" \"\") (- 255 -32768)
(strlen \"45d\") (append '(a b c) 1) (float \"[a-c]*\") (equal -7.0 '(1.0 2.0 3.0) 0) (- 7 100 7) (distof \"*b*\") (substr \"-3\" 256 0)
(1- 32767) (>= \"c:/dir/file.ext\" 1e10) (boole 255 -2147483648 10) (- 65536 '(1 . 2) '(nil)) (rtos '(1 . 2) 5) (rtos 1.0)
(strcase \" 42 \") (/= 2147483647 '(1 2 3) '(1.0 2.0 3.0)) (rtos -1 4 0) (1+ 123.456)
(vl-string-mismatch \"45d\" '(1 (2 (3))) 0 3 'a) (1- 1.0) (angle '(1 2 3) '(0.0 0.0)) (exp 3.14159) (/= 3.14159 100)
(+ -2147483648 1e10 1.0) (vl-sort 'a '=) (= -7.0 256 1e20) (strlen \" 42 \" \"N45dE\") (nth 7 '(65 66 67))
(equal '(1 2 3) '(3 1 2 1) 32767) (equal '(65 66 67) \"1.5\" 1e10) (atom 2.5) (apply '+ '(nil)) (vl-filename-base \"foo.lsp\")
(/ 1.5 -32768) (cddr '(1 (2 (3)))) (vl-some T '(1 . 2) '(0.0 0.0)) (vl-string-mismatch \"abc\" \"a\" 2 3 nil) (angtof \" 42 \")
(- 123.456 -7.0 65) (cos 0.0) (apply 'strcat '(3 1 2 1)) (angtos 2147483647) (vl-string-mismatch \"45d\" \" 42 \" 2 3 'type)
(gcd 7 65) (< 3.14159 100) (max -7.0 255) (/= '(3 4) 1e10 '(1.0 2.0 3.0)) (equal 'type 'car) (mapcar 'equal -2 '(65 66 67))
(log 65) (= 1.5 0.0) (/ nil 2 -2) (vl-string-position 3 \"1'-6\\\"\") (vl-some '< '(0.0 0.0) 0) (zerop 'car)
(vl-every 'equal -0.5 '(1 . 2)) (< 1e-10 1e10 '(1 (2 (3)))) (/= 10 65536) (vl-string-position 0 \"1e3\")
(vl-list* 255 'foo '(1 (2 (3)))) (vl-symbolp 0.1) (/= 65536 1e20) (vl-filename-base \"\") (+ \" 42 \" 255) (not 'foo)
(vl-filename-extension \"foo.lsp\") (car '(1 . 2)) (vl-list* 10 \"abc\") (vl-string-translate \"@@@\" \"1e3\" \"aBc12\") (/= -1 \" 42 \" -1)
(vl-sort-i '((0 . \"LINE\") (8 . \"0\")) 'eq) (numberp \"-3\") (< -2 123.456 255) (/= 0.0 1) (vl-remove '(0.0 0.0) '(3 4))
(itoa -32768) (vl-every 'type '(\"b\" \"a\" \"c\" \"a\")) (vl-string-translate \" 42 \" \"(1 2 3)\" \"\\t x\\n\")
(member 10 '((0 . \"LINE\") (8 . \"0\"))) (vl-string-elt \"N45dE\" 2) (vl-every 'null '(nil)) (chr -2147483648)
(inters '(1 2.0 \"x\" y nil) '(0.0 0.0) '(nil) '(1 (2 (3)))) (vl-string-trim 256 \"1e3\") (member \"*b*\" 0.0) (1+ 0.0)
(vl-filename-extension \"(1 2 3)\") (vl-member-if-not 'minusp '((a . 1) (b . 2) (a . 3))) (> 1e-10 3.14159 256) (boole 65 65536 2)
(cons \"(1 2 3)\" 1e20) (last '(0.0 0.0)) (vl-filename-directory \"1.5\") (vl-symbol-name 'foo) (ascii \"a\") (> -0.5 'type 32767)
(logand 32767 7) (vl-princ-to-string -0.5) (vl-consp 32767) (subst 'a \"abc\" '(1 (2 (3)))) (null 10) (> 32767 2147483647 1.0)
(vl-string-search \"@@@\" \"ABC\") (vl-string-mismatch \"\" \"ABC\" 2 1 '(1.0 2.0 3.0)) (last '(1.0 2.0 3.0))
(equal '((0 . \"LINE\") (8 . \"0\")) 65 2.5) (log 123.456) (eq '(a b c) nil) (angtos 2.5 3 1) (append '(1 (2 (3))) 0.0)
(boole 2 65 100) (car '(3 4)) (vl-string-search \"[a-c]*\" \"1.5\") (polar '((a . 1) (b . 2) (a . 3)) 100 3.14159)
(subst \"*b*\" T \"-3\") (mapcar 'list '(1 (2 (3))) '(1.0 2.0 3.0)) (strcase \"45d\" 65) (strcase \"1e3\")
(vl-position 256 '(1 (2 (3)))) (rtos 65536) (vl-member-if-not 'strcase '(65 66 67)) (vl-string-left-trim \"#\" \"a\")
(vl-symbolp 1.5) (vl-string-elt \"\" 0) (distof \"N45dE\") (/ -2 '(1 2.0 \"x\" y nil) -2) (caddr '(1 2 . 3)) (>= \"aBc12\" \"-3\")
(< 100 2147483647 32767) (apply '+ '(1 2 3)) (vl-consp 2) (listp '(1 . 2)) (last '((0 . \"LINE\") (8 . \"0\")))
(angle T '((a . 1) (b . 2) (a . 3))) (~ 100) (atan 1) (/= 0.0 -1.5 '(1 2 3)) (append '(1 . 2) 1e-10) (float 65)
(length '(a b c)) (vl-some 'minusp -1) (substr \"hello world\" 256 2) (zerop -2147483648) (mapcar \"foo.lsp\" '(3 4) '(3 4))
(>= \"abc\" \"-3\") (fix '(nil)) (vl-every 'strcase '(1 (2 (3)))) (list \"12\" 3.14159) (eq \" 42 \" -0.5) (ascii \"[a-c]*\")
(vl-symbolp 100) (vl-filename-base \"1.5\") (vl-consp -2) (vl-member-if-not 'null '(1 (2 (3)))) (exp -1) (itoa 10)
(atoi \"c:/dir/file.ext\") (vl-prin1-to-string 'type) (angtos 0.1 1) (vl-some 'car '(65 66 67)) (rtos 255 2 6) (zerop 1.5)
(ascii \"ABC\") (eq 'foo \"a,b,c\") (fix 2) (logior 10 7 -2) (boole -2147483648 10 -2) (log 10) (vl-consp '((0 . \"LINE\") (8 . \"0\")))
(ascii \"c:/dir/file.ext\") (equal '((0 . \"LINE\") (8 . \"0\")) '(\"b\" \"a\" \"c\" \"a\") -32768) (rtos 1.5 2) (/ 2.5 1e-10 1e-10) (~ 1)
(listp -1) (vl-filename-directory \" 42 \") (vl-symbolp '(1 2 3)) (min -1.5 0 -1) (/= 0 -2) (vl-string-search -1 '(1.0 2.0 3.0))
(reverse '(1 (2 (3)))) (strcase \"-3\" \"#\") (logior 100 7 65536) (distof \"hello world\") (vl-list* \"1.5\" nil '(\"b\" \"a\" \"c\" \"a\"))
(chr -1) (not 1e-10) (= 0 1e10) (vl-remove-if 'minusp '(1 2 . 3)) (/ 7 -2 0) (rtos -32768) (/ -2) (cos '(1 2 . 3))
(= 2 '(a b c)) (/ 2) (polar '(1 2 . 3) -2 3.14159) (listp '(nil)) (/ '((0 . \"LINE\") (8 . \"0\"))) (cvunit 2 \"foot\" \"foot\")
(apply 'max '(3 4)) (vl-filename-base \"45d\") (mapcar 'equal 'type '(1 2.0 \"x\" y nil)) (cdr '(1 . 2))
(vl-string-search \"@@@\" \"45d\" 2) (atom 1e-10) (= 1e20 -1.5) (sqrt 255) (cos 1e-10) (- 2) (1+ 10) (vl-filename-base \"~a*\")
(vl-string-search \"N45dE\" \"1e3\" 2) (subst 3.14159 'a '(0.0 0.0)) (vl-list* 123.456 T '(1 2.0 \"x\" y nil)) (expt 1e10 -1)
(equal 1.5 3.14159 1) (wcmatch \"a\" \"12\") (= 1 -2147483648) (vl-prin1-to-string nil) (log nil) (expt 1e-10 256)
(rem -2147483648 1.5 0.1) (expt 0.0 256) (vl-list->string '(0.0 0.0)) (boole 2 0 100) (vl-string-mismatch \"0x10\" \"\" 0 2 'a)
(abs 1e20) (subst 'type '(3 1 2 1) '(a b c)) (apply 'max '(0.0 0.0)) (vl-symbolp 'foo) (reverse '(1 . 2)) (boundp nil)
(last '(1 . 2)) (logand 0 100) (rem -0.5 1) (vl-remove 1 '(3 1 2 1)) (cadr '(nil)) (rtos 2147483647 5 1) (atan 65536)
(strlen \"*b*\" \"1'-6\\\"\") (vl-string-position 0 \" 42 \" 1) (mapcar '+ '(\"b\" \"a\" \"c\" \"a\") '(0.0 0.0)) (vl-filename-extension \"-3\")
(listp 'a) (rtos 7 2 1) (list \" 42 \" 65536) (angtos 1e-10) (member 'foo '(1 2 . 3)) (reverse '(1.0 2.0 3.0)) (angtos 65536 2)
(logand 2147483647 1.5) (<= 3.14159 0.0) (vl-string-elt \"aBc12\" 1) (ascii \"1e3\") (mapcar '+ '(a b c) '((0 . \"LINE\") (8 . \"0\")))
(wcmatch \"45d\" \"#\") (- 1e10) (ascii \"45d\") (listp \"1'-6\\\"\") (vl-some 'numberp '((a . 1) (b . 2) (a . 3))) (chr 256)
(* -2147483648 65) (append '(nil) 'foo) (vl-symbolp 2) (* -32768 0 -32768) (vl-string-position 3 \"#\") (/= 1e-10 -1.5)
(vl-string-position 1 \"@@@\") (max 3 2 2) (assoc 3.14159 '(3 4)) (+ 1 256 '(1 . 2)) (vl-remove 256 '(1 2.0 \"x\" y nil))
(vl-every '> '(1.0 2.0 3.0) '(1 2 3)) (= -2 3.14159) (vl-string-position -2 \"1e3\" 1)
(mapcar 'list '(1 2.0 \"x\" y nil) '(65 66 67)) (logand 2147483647 32767) (eq \"~a*\" -32768) (< \"(1 2 3)\" \"c:/dir/file.ext\")
(minusp 0) (abs 32767) (read \"a\") (strcat \"45d\" \"ABC\") (atan -32768 -1) (atom T) (assoc '(1 2 3) '(1 (2 (3))))
(strcat \"#\" \"a\" \"[a-c]*\") (/ -2147483648) (type '(1 2 . 3)) (equal -2 \"[a-c]*\" -2) (vl-sort '(65 66 67) 2147483647)
(mapcar 'strcase '(65 66 67)) (mapcar 'list '(\"b\" \"a\" \"c\" \"a\") 2) (ascii \"aBc12\") (null 2.5) (list 3 T) (+ 1.5 1e20 2)
(= \"foo.lsp\" \"\") (reverse '((a . 1) (b . 2) (a . 3))) (< 1 0) (substr \"1e3\" '(1 2.0 \"x\" y nil) 3)
(append 3 '(\"b\" \"a\" \"c\" \"a\") '((a . 1) (b . 2) (a . 3))) (vl-symbol-name T) (angtos 0.0 2) (vl-string-right-trim \"abc\" 'foo)
(/ 2147483647) (+ -1 0.1) (vl-filename-base \"-3\") (apply 'strcat '((0 . \"LINE\") (8 . \"0\"))) (vl-sort-i '(1 2 3) 'eq)
(vl-list* \"c:/dir/file.ext\" 1e-10) (min 10 '(1 . 2) 123.456) (boole 7 '(\"b\" \"a\" \"c\" \"a\") 1) (strcase \"ABC\" \"1e3\") (exp 65)
(= 65 123.456 7) (- 1e20 -2147483648) (equal 0 65536 0) (atan 65) (- -0.5 0.0 256) (vl-every '< '((a . 1) (b . 2) (a . 3)) 0.1)
(vl-remove-if-not 'listp '(1 2 . 3)) (vl-string-translate \"1'-6\\\"\" \"[a-c]*\" \"1'-6\\\"\") (/= \"N45dE\" 'foo 65)
(mapcar 'equal '(nil) '((0 . \"LINE\") (8 . \"0\"))) (vl-string-translate \"1'-6\\\"\" \"\\t x\\n\" \"aBc12\") (type '(0.0 0.0))
(vl-princ-to-string '(1 2 . 3)) (rtos 0 2 0) (append '((0 . \"LINE\") (8 . \"0\")) '(\"b\" \"a\" \"c\" \"a\")) (vl-princ-to-string 1e-10)
(vl-filename-directory \"a,b,c\") (append '((0 . \"LINE\") (8 . \"0\")) 1e10) (vl-string-mismatch \"1.5\" \"*b*\") (vl-string-elt \"*b*\" 0)
(type 65536) (>= \"*b*\" \"12\") (vl-princ-to-string 0.0) (equal '(nil) 'car) (vl-list-length 65536) (angtos 0.0)
(snvalid \"(1 2 3)\" -1.5) (cddr '(0.0 0.0)) (ascii 0) (not T) (append '(3 1 2 1) '(1.0 2.0 3.0) '(1 2 . 3)) (>= \"@@@\" \"*b*\")
(distof \"\") (1+ 2) (1+ -7.0) (log -7.0) (vl-string-mismatch \"aBc12\" \"1.5\" 3 0 'foo) (vl-every 'equal '(0.0 0.0) 'a)
(inters '(0.0 0.0) '(1.0 2.0 3.0) '(1 2.0 \"x\" y nil) '((a . 1) (b . 2) (a . 3))) (float 7) (- 255 100) (read \"45d\")
(numberp '(nil)) (rtos 'a) (/ -1 65) (log 1) (mapcar 'type '((a . 1) (b . 2) (a . 3))) (distance '(1.0 2.0 3.0) '(nil))
(vl-position \"a,b,c\" '(a b c)) (vl-member-if-not '(1 (2 (3))) '(1 (2 (3)))) (equal 0.1 1e10 0.0) (rtos 3 2 1)
(reverse '(1 2 . 3)) (vl-prin1-to-string \"N45dE\") (mapcar '= '(1 2 . 3) '(1 2 3)) (cdr '(0.0 0.0)) (sin -1) (fix 1.0)
(+ 65 0.0 123.456) (not \"hello world\") (vl-princ-to-string 'car) (rem -2147483648 256 '(\"b\" \"a\" \"c\" \"a\")) (strcase \"a\")
(/= 255 -32768) (equal '(65 66 67) '(3 1 2 1) 65) (cadr '(1 2 3)) (rtos 256)
(inters '(a b c) '(1 2 3) '((a . 1) (b . 2) (a . 3)) '((a . 1) (b . 2) (a . 3))) (boole -2 3 -1)
(vl-string-mismatch \"N45dE\" \"hello world\" 1 1 2) (mapcar 'list '((0 . \"LINE\") (8 . \"0\")) '((0 . \"LINE\") (8 . \"0\")))
(mapcar '+ \"*b*\" '(1 . 2)) (- \"\") (/ 3 1e10 0.1) (distof \"45d\") (null '(nil)) (vl-string-trim \"45d\" \"\") (vl-symbol-name \"#\")
(< \"\\t x\\n\" \"1'-6\\\"\") (max 3 65536 1.0) (mapcar 'eq '(1 2 3) '(1 (2 (3)))) (min 0.0 2147483647 256)
(mapcar '< '(\"b\" \"a\" \"c\" \"a\") '((0 . \"LINE\") (8 . \"0\"))) (/= 123.456 'type 10) (cadr '(1 2.0 \"x\" y nil))
(inters '(1 . 2) '(1.0 2.0 3.0) '(1 2 3) '(3 1 2 1)) (sqrt -0.5) (vl-string-trim \"(1 2 3)\" \"@@@\")
(vl-member-if-not 'numberp '(nil)) (lsh 2 65536) (vl-list* \" 42 \" 1e-10 '(1 2 3)) (strcat '(1.0 2.0 3.0) \"~a*\")
(assoc 'type '(1 2.0 \"x\" y nil)) (substr \"N45dE\" 3) (mapcar 'minusp '(1 2 . 3)) (1+ 1.0) (itoa 2147483647) (= 'foo 65)
(vl-remove-if 'zerop '(1 2 3)) (cos 123.456) (vl-string-mismatch \"aBc12\" \"\") (vl-member-if 'listp '(\"b\" \"a\" \"c\" \"a\"))
(append '(1 2 . 3) '(0.0 0.0)) (distof \" 42 \") (read \"0x10\") (vl-filename-directory \"foo.lsp\") (last 1e20) (1- 0.1)
(logior 3 65 -2) (assoc 255 '(3 1 2 1)) (1- 65536) (vl-filename-base \"@@@\") (= 1.5 -2 -1.5)
(vl-string-mismatch \"*b*\" \"1.5\" 0 0 nil) (read \"-3\") (last '(1 (2 (3)))) (vl-string-mismatch \"abc\" \"-3\" 2 0 'foo)
(apply 'max '(nil)) (vl-sort '(3 1 2 1) '=) (= \"@@@\" 0) (subst \"c:/dir/file.ext\" \"45d\" '(a b c)) (angtos 32767 5 0) (gcd 255 7)
(vl-symbol-name nil) (polar '((a . 1) (b . 2) (a . 3)) 2 123.456) (append '(a b c) '(65 66 67)) (vl-list->string '(a b c))
(subst \"1.5\" -1 '(1 2 . 3)) (equal 'foo 'foo) (vl-some 'eq '(1 . 2) '(1 . 2)) (>= -1.5 \"@@@\") (listp nil) (strlen \"a\" \"[a-c]*\")
(= \"*b*\" 1.0) (log '(65 66 67)) (vl-string-translate \"1e3\" \"1.5\" \"c:/dir/file.ext\") (distof \"1.5\" 1) (= '(a b c) 123.456)
(vl-filename-directory \"0x10\") (vl-every \"-3\" '(1.0 2.0 3.0)) (member '(1 . 2) '(a b c))
(inters '(1.0 2.0 3.0) 1 255 '((0 . \"LINE\") (8 . \"0\"))) (vl-princ-to-string -2) (vl-string->list \"ABC\") (numberp \"~a*\")
(- 255 32767) (strcase \"(1 2 3)\") (vl-remove-if 'minusp '(1.0 2.0 3.0)) (itoa 0) (/= '(1 2.0 \"x\" y nil) 'type 'type)
(listp 1e20) (vl-string-mismatch \"@@@\" \"12\") (vl-string-left-trim \"\\t x\\n\" \"0x10\") (angtos 0) (strlen \"abc\" \" 42 \")
(distof \"@@@\" 3) (/= '(0.0 0.0) '(\"b\" \"a\" \"c\" \"a\") 2) (null \"hello world\") (vl-position 256 '(1 2.0 \"x\" y nil))
(apply 'strcat '(1 2 . 3)) (abs 1) (boole 0 -32768 2) (vl-consp 1e20) (- \"*b*\" 2147483647 65) (strcase 256 \"\\t x\\n\")
(vl-position nil '(1 2 . 3)) (listp 1e10) (wcmatch \"~a*\" \"1.5\") (vl-sort '((a . 1) (b . 2) (a . 3)) '<) (length '(3 4))
(= 100 1.0) (mapcar '+ '((0 . \"LINE\") (8 . \"0\")) '(0.0 0.0)) (vl-string-trim \"(1 2 3)\" \"c:/dir/file.ext\")
(cddr '((0 . \"LINE\") (8 . \"0\"))) (= \"c:/dir/file.ext\" \"12\") (equal -0.5 7 65536) (>= \"#\" \"a\") (vl-sort-i '(1.0 2.0 3.0) '>)
(= 7 65536) (angtos -1 1 4) (list T 123.456) (= 'a \"c:/dir/file.ext\") (vl-string-left-trim \"[a-c]*\" \"*b*\") (1+ 256)
(zerop 65536) (substr \"a,b,c\" -1 0) (* 1e20 1e20) (vl-every 'eq '(3 1 2 1) '(a b c)) (length \"1e3\") (equal '(1.0 2.0 3.0) 1.0)
(vl-remove-if 1e10 3.14159) (apply 'append '(3 1 2 1)) (angtos 3 3) (boundp \"*b*\") (< 65 '(0.0 0.0) -32768)
(vl-remove-if-not 'atom '(1 2.0 \"x\" y nil)) (atof \"1e3\") (* 65536 'a 0.0) (strcat '(65 66 67) \"0x10\" \"foo.lsp\")
(vl-prin1-to-string 0) (listp -0.5) (snvalid \"aBc12\" 2) (polar '(a b c) 2.5 65536) (vl-list->string \"45d\")
(vl-every 'type '(1 2 3)) (vl-sort-i '(1 2.0 \"x\" y nil) '>) (strlen \"*b*\" \"hello world\") (vl-every 'strcase '(a b c))
(vl-string-right-trim \"N45dE\" \"@@@\") (vl-string-right-trim \"~a*\" 0.1) (type \" 42 \")
(append '(1 2 . 3) '(3 1 2 1) '((0 . \"LINE\") (8 . \"0\"))) (zerop -7.0) (vl-string-position 65536 \"*b*\") (apply '+ '(65 66 67))
(type 1.5) (rtos 0.0 1 0) (+ -2 256 2147483647) (polar \"1'-6\\\"\" 1.0 123.456) (polar \"~a*\" -1 'foo) (logior -2 65536 -2)
(max 2 3 -32768) (angtof 1e10) (angtos 0.0 3) (length '(1 (2 (3)))) (eq 1e20 1e10) (- 1e10 1e20 65536) (angtos 'type)
(vl-string-search \"~a*\" \"\\t x\\n\") (angtos 3) (rtos 0.1 4 6) (vl-list-length 1e-10) (= 0 2147483647) (angtof \"c:/dir/file.ext\")
(vl-string-elt \"#\" 2) (vl-string-search \" 42 \" \"abc\") (vl-position \"12\" '(1.0 2.0 3.0)) (vl-member-if-not 'zerop '(3 1 2 1))
(vl-every 'car '(1 2 . 3)) (mapcar '< '(1 . 2) '(65 66 67)) (strlen \"1e3\" \"0x10\") (vl-every 'eq '(1 . 2) '(1 2 . 3))
(vl-string-translate \"foo.lsp\" \"\\t x\\n\" \"ABC\") (vl-symbolp nil) (zerop 255) (type 3) (distance '(3 4) '(1 2 . 3))
(member 'car '(1 2 3)) (snvalid \"-3\" 256) (vl-member-if-not 'strcase '(1 2 3)) (snvalid \"\\t x\\n\") (strcase \"1'-6\\\"\" -1.5)
(- 1.5 '(0.0 0.0) 1.0) (caddr '((0 . \"LINE\") (8 . \"0\"))) (vl-symbol-name 'type) (strcase \"c:/dir/file.ext\" 3.14159)
(vl-string-position -2 \"hello world\" 3) (vl-filename-base \"1e3\") (eq -7.0 nil) (= -2147483648 \"abc\") (vl-remove-if 'type '(nil))
(vl-string-elt \"ABC\" 1) (listp T) (angtos 255 2 0) (max -0.5 255 2147483647) (boole 10 256 255) (angtof \"0x10\")
(vl-list-length nil) (vl-princ-to-string 123.456) (assoc 2.5 '(1 2 3)) (vl-string-mismatch \"@@@\" \"1.5\") (/= 100 0.0)
(apply 'strcat '(0.0 0.0)) (snvalid \"N45dE\" -2147483648) (atoi \"\\t x\\n\") (strcase \"aBc12\" \"[a-c]*\")
(vl-sort-i '((0 . \"LINE\") (8 . \"0\")) '<) (vl-filename-base 'car) (vl-some '< '(65 66 67) '(1.0 2.0 3.0))
(vl-sort-i '(0.0 0.0) '=) (nth 32767 '(\"b\" \"a\" \"c\" \"a\")) (expt 255 1) (equal 0 T) (rem 10 1.5) (vl-member-if 'atom 2.5)
(car 'type) (append '(a b c) '(1 2.0 \"x\" y nil) '((0 . \"LINE\") (8 . \"0\"))) (angtof \"#\") (eq \"1'-6\\\"\" \"\")
(vl-some '> '(3 4) '(\"b\" \"a\" \"c\" \"a\")) (> \"hello world\" 0.0 65) (reverse '(0.0 0.0)) (boole 100 T 255) (distof \"[a-c]*\" 2)
(distof \"*b*\" 3) (rem 1e20 1) (1- 2.5) (vl-position '(65 66 67) '(0.0 0.0)) (< \" 42 \" 123.456) (wcmatch \"foo.lsp\" \"45d\")
(sin 1e-10) (/ 0) (vl-string-elt \"-3\" 2) (mapcar '< '(3 4) '(1 . 2)) (snvalid \"#\") (append '((a . 1) (b . 2) (a . 3)) 2.5)
(strlen \"abc\" \"\") (fix 1e20) (vl-string-mismatch \"(1 2 3)\" \"1e3\") (substr \"abc\" 256) (mapcar '= '(1 2 3) '(1 . 2))
(rem -32768 123.456 2) (angtof \"\\t x\\n\") (angle '(1 . 2) '(0.0 0.0)) (1- 2147483647) (vl-prin1-to-string 123.456) (gcd 256 -7.0)
(rem 32767 \"*b*\") (vl-list* 0.0 'car '(3 1 2 1)) (- 1e10 -2) (null -0.5) (mapcar '< '(1 2 . 3) '(1.0 2.0 3.0))
(wcmatch \"1'-6\\\"\" 'foo) (reverse '(3 4)) (rem -7.0 -1 32767) (vl-remove-if 'type '(1 . 2)) (vl-string-search \"ABC\" \"(1 2 3)\")
(wcmatch \"1.5\" \"c:/dir/file.ext\") (nth 65536 '(1 2 3)) (mapcar '+ '(3 1 2 1) '(3 4)) (mapcar '= 'foo '(65 66 67))
(numberp \"hello world\") (vl-list->string '(65 66 67)) (vl-string-trim \"aBc12\" '((0 . \"LINE\") (8 . \"0\")))
(assoc 'a '((a . 1) (b . 2) (a . 3))) (lsh 32767 -1) (cons 'foo 'a) (= \"-3\" 100)
(vl-string-right-trim '((a . 1) (b . 2) (a . 3)) \"1.5\") (cos 255) (atan -2 123.456) (lsh 2 65) (apply '+ '(3 1 2 1))
(distof \"c:/dir/file.ext\" 1) (- 100) (list '(1 . 2) \"~a*\") (vl-filename-base \"(1 2 3)\") (- '(0.0 0.0) -2 -32768)
(vl-remove '(0.0 0.0) '(1 2 . 3)) (vl-every '> '(1.0 2.0 3.0) '(a b c)) (vl-sort-i '(nil) 'eq)
(vl-string-right-trim \"1.5\" \"a,b,c\") (angle '(1 2.0 \"x\" y nil) 256) (inters '(1 2 . 3) '(1 2 3) '(3 1 2 1) '(1 2.0 \"x\" y nil))
(cadr '((0 . \"LINE\") (8 . \"0\"))) (equal 1e20 -1.5) (wcmatch \"foo.lsp\" \" 42 \") (float 256) (apply '+ '(a b c)) (cdr '(3 4))
(distance '(0.0 0.0) '(1 2 3)) (equal '(1 (2 (3))) '(1 . 2) 255) (- -1 65) (= 32767 -2) (log 100) (angtof \"1'-6\\\"\" 4)
(apply 'strcat '(\"b\" \"a\" \"c\" \"a\")) (inters '(0.0 0.0) '(1 2 . 3) '(1 . 2) '(\"b\" \"a\" \"c\" \"a\")) (* 2.5 2.5 -1.5)
(vl-string-translate \"aBc12\" \"foo.lsp\" 'foo) (strcase T) (<= 255 123.456) (apply 'strcat '(1.0 2.0 3.0)) (/ 10 1e10 -1.5) (- 1)
(= -2147483648 100 255) (rem 123.456 32767) (vl-some 'zerop '(\"b\" \"a\" \"c\" \"a\")) (max 3.14159 -32768)
(vl-member-if-not 'car 1e-10) (zerop 0.1) (vl-string-trim \"aBc12\" \"aBc12\") (append '(65 66 67) 'car)
(cdr '((a . 1) (b . 2) (a . 3))) (null '(1 (2 (3)))) (strcat \" 42 \" \" 42 \") (type \"N45dE\") (vl-filename-directory \"hello world\")
(atan \"1.5\" 256) (cos 32767) (subst '((0 . \"LINE\") (8 . \"0\")) '(3 4) '(3 1 2 1)) (cdr '(1 (2 (3)))) (vl-sort '(1 (2 (3))) '<)
(inters '(\"b\" \"a\" \"c\" \"a\") '(1 2.0 \"x\" y nil) '(3 1 2 1) '(1.0 2.0 3.0)) (snvalid \" 42 \" 2147483647) (vl-sort-i -0.5 '<)
(car '(0.0 0.0)) (snvalid \"\" 1) (substr \"aBc12\" -2147483648 2) (angtos \"0x10\") (car '((0 . \"LINE\") (8 . \"0\")))
(strlen \"foo.lsp\" \"ABC\") (zerop 2.5) (vl-string-right-trim \"1'-6\\\"\" \"1.5\") (strcase \"ABC\") (sin -0.5)
(cvunit 123.456 \"kg\" \"inch\") (vl-remove-if '1+ '(65 66 67)) (angle 123.456 '(1 2 3)) (vl-string-trim \"0x10\" \"0x10\")
(wcmatch \"aBc12\" \"1'-6\\\"\") (vl-string-elt '(0.0 0.0) 3) (eq 'car 'a) (cadr '(65 66 67)) (max 10 1e10)
(vl-string-mismatch \"aBc12\" \"foo.lsp\") (vl-sort-i \"ABC\" 'type) (vl-every 'eq '(1 . 2) '(3 4)) (vl-every 'strcase '(nil))
(angtos 3 2 1) (/ \"~a*\") (rtos 32767 3 4) (/ 256) (vl-string-translate \"ABC\" \"~a*\" \"abc\") (caddr '(0.0 0.0))
(/= 2147483647 '(3 4)) (equal '(1 2 . 3) '(3 4) 0) (vl-string-position 10 \"*b*\" 3) (mapcar 'equal '(1 (2 (3))) '(1.0 2.0 3.0))
(vl-sort-i '(a b c) 'equal) (1+ 0) (rem 0.1 'car 0) (vl-prin1-to-string -1) (angtos '(nil)) (angtos 65 5 1) (cos -2)
(listp 1e-10) (atom '((0 . \"LINE\") (8 . \"0\"))) (vl-string-position 'car \"ABC\") (> 2147483647 2147483647 -1)
(mapcar '+ '(0.0 0.0) '(1.0 2.0 3.0)) (atan -1.5 10) (vl-symbol-name 'car) (snvalid \"N45dE\") (/ 65536)
(apply 'append '(1.0 2.0 3.0)) (sqrt 1e20) (< \"1'-6\\\"\" \"*b*\") (strcat \"#\" \"0x10\") (lsh 'a 255) (vl-sort-i '(1 2 3) '=) (sqrt 65)
(substr \"\" 65) (strcase \"0x10\") (vl-princ-to-string '(\"b\" \"a\" \"c\" \"a\")) (rtos '(3 1 2 1) 4) (caddr 10)
(vl-remove 123.456 '(a b c)) (log -2147483648) (expt 2147483647 2) (vl-string-translate \"0x10\" \"#\" \"a\")
(vl-remove \"~a*\" '((a . 1) (b . 2) (a . 3))) (< 256 1e10 10) (zerop 100) (logand 10 -1) (snvalid \"abc\" -2147483648)
(vl-remove '(a b c) '(1 . 2)) (vl-member-if 'atom '(1.0 2.0 3.0)) (member \"hello world\" '(\"b\" \"a\" \"c\" \"a\"))
(vl-every 'numberp '(1 . 2)) (cdr '(1.0 2.0 3.0)) (< \"ABC\" 1e10) (vl-list-length '(nil)) (atan 1.0) (strlen \"@@@\")
(nth 255 '(1 2 3)) (cvunit 1e20 \"cm\" \"mm\") (rtos -2147483648) (atan 1e20 255) (vl-remove-if 'strcase '(nil)) (substr \"\" \"#\")
(* -1 1.0) (strcat \"-3\" \"N45dE\") (listp 3.14159) (vl-filename-directory 123.456) (strcat \"~a*\" \"@@@\" \"\\t x\\n\") (rtos 3)
(vl-every 'car '(1 . 2)) (vl-string-trim '(1.0 2.0 3.0) \"~a*\") (subst \"aBc12\" 2147483647 '(3 1 2 1))
(boole 2147483647 65536 65536) (logand \"-3\" '(1 (2 (3)))) (boole 100 \"@@@\" 65536) (snvalid \"-3\" 1) (1+ 65) (snvalid \"1e3\")
(- 65536 123.456) (vl-string-search \"\" \"@@@\" 3) (= \"[a-c]*\" -2) (vl-some 'type 'foo) (angtos \"1e3\" 5 6) (/= 10 2 \"ABC\")
(vl-string-translate \" 42 \" \"(1 2 3)\" \"(1 2 3)\") (vl-string-mismatch \"12\" \"foo.lsp\") (vl-string-search \"foo.lsp\" \"[a-c]*\")
(vl-list* \"1.5\" '(1 2 3)) (mapcar '+ '((0 . \"LINE\") (8 . \"0\")) '(65 66 67)) (- 7) (vl-string-mismatch \"\" \"0x10\" 3 1 T)
(type '(\"b\" \"a\" \"c\" \"a\")) (vl-string-search \" 42 \" \"1.5\") (- 7 256) (strcat \"aBc12\" \"abc\") (cons \"a,b,c\" -2) (- 32767)
(expt 2147483647 1e10) (wcmatch \"foo.lsp\" \"a\") (assoc 'a '(1 2.0 \"x\" y nil)) (+ 2 0.1) (apply 'append '(3 4))
(logior 10 -1 -32768) (strcase \"#\" -7.0) (vl-symbol-name 2147483647) (vl-string-translate \"(1 2 3)\" \"foo.lsp\" \" 42 \")
(vl-some 'equal '((a . 1) (b . 2) (a . 3)) '(\"b\" \"a\" \"c\" \"a\")) (member nil '((a . 1) (b . 2) (a . 3)))
(vl-every '> '(65 66 67) -7.0) (zerop -1.5) (> 2 -1 256) (vl-string-mismatch \"c:/dir/file.ext\" \"a,b,c\")
(vl-string-trim \"(1 2 3)\" \"-3\") (mapcar '+ '(nil) '(\"b\" \"a\" \"c\" \"a\")) (caddr '(nil)) (substr \"(1 2 3)\" 256 1)
(mapcar 'list '(65 66 67) '(1 2 3)) (caddr '(65 66 67)) (apply 'max '(1 2 . 3)) (wcmatch \"*b*\" \"\\t x\\n\") (max 256 -2147483648)
(strcase 2147483647 'car) (read \"~a*\") (vl-list* 255 'type) (max 255 1e-10) (strcase \"-3\") (vl-symbolp \"c:/dir/file.ext\")
(append '(1 2.0 \"x\" y nil) '(a b c)) (- \"-3\") (mapcar '= '(1 2.0 \"x\" y nil) '(3 1 2 1)) (vl-remove-if-not 'numberp '(nil))
(vl-string-elt \"@@@\" 2) (= -32768 -0.5 1e10) (length '(3 1 2 1)) (logior -32768 1 '(1 (2 (3)))) (not \"ABC\") (max 'foo -1 256)
(vl-prin1-to-string -7.0) (not \"\") (apply '+ '(\"b\" \"a\" \"c\" \"a\")) (listp 2147483647) (zerop 3) (vl-consp 1) (atan 0.0 3)
(nth 255 '(1 2 . 3)) (caddr '(1 2 3)) (cdr '(nil)) (vl-string-mismatch \"-3\" \"1'-6\\\"\" 1 3 T) (gcd 10 65) (= 2 65 65)
(vl-string-translate \"(1 2 3)\" \"-3\" \"1'-6\\\"\") (atoi \"\") (substr \"-3\" 2147483647) (polar '(0.0 0.0) 3 2147483647)
(subst \"1'-6\\\"\" 1.0 '(1 2 . 3)) (expt 1 7) (vl-some '= '(1 2 3) '(1 2 3)) (zerop 10) (read \"ABC\") (/ 10 \"hello world\" 32767)
(car '(nil)) (distof \"~a*\" 5) (chr 7) (< \"[a-c]*\" \"*b*\") (vl-string-search \"0x10\" \"(1 2 3)\") (polar '(0.0 0.0) -1 0.0)
(subst '(3 4) 2.5 -1) (/= 123.456 -2147483648) (vl-some '= '(1 . 2) '(1 . 2)) (vl-string-translate \"@@@\" \"[a-c]*\" -7.0)
(vl-string-search \"\\t x\\n\" \"1.5\" 1) (inters '(1.0 2.0 3.0) '((0 . \"LINE\") (8 . \"0\")) '(3 1 2 1) \"\")
(vl-string-position 7 \"a,b,c\") (vl-filename-extension \"a,b,c\") (rtos -0.5) (vl-filename-base \"0x10\") (< 2.5 -0.5 3)
(length '(65 66 67)) (max 0.0 2 -1) (atof \"foo.lsp\") (cddr '(a b c)) (angtof \"N45dE\" 3) (strlen \"*b*\" \"0x10\") (cons 1.5 1.0)
(vl-filename-directory \"(1 2 3)\") (ascii \"(1 2 3)\") (1+ 1) (= 65536 32767) (substr \"1'-6\\\"\" 2147483647)
(vl-every 'minusp '(1 (2 (3)))) (apply 'strcat '(a b c)) (+ 2147483647 -1.5) (mapcar '+ '(0.0 0.0) '(1 2 . 3)) (max 256 32767)
(= 0.0 -32768 32767) (cadr '(0.0 0.0)) (sqrt 2147483647) (strlen \"a\" 1) (/ 2.5 '(1 . 2)) (subst -32768 100 \"foo.lsp\")
(wcmatch \"1'-6\\\"\" \"1'-6\\\"\") (zerop T) (vl-list* 'a T '(1 . 2)) (- -2 \"N45dE\") (vl-list-length '(0.0 0.0)) (list 'a \"a\")
(minusp 1e20) (<= 2.5 65) (max 2147483647 256) (atan -32768 1) (vl-string-right-trim \"*b*\" \"@@@\") (atom '(3 1 2 1)) (type 1e20)
(nth 1.0 '(nil)) (cos 0.1) (strlen \"N45dE\") (snvalid \"-3\") (cvunit 0.1 \"xx\" \"mm\") (vl-remove-if '1+ '((a . 1) (b . 2) (a . 3)))
(vl-remove-if-not 'atom '(3 1 2 1)) (vl-remove-if 'car nil) (- 0.0) (mapcar '+ '((0 . \"LINE\") (8 . \"0\")) '(nil))
(apply 'max '(1.0 2.0 3.0)) (vl-string-left-trim \"(1 2 3)\" -1.5) (not '(1 2.0 \"x\" y nil)) (> -2 -7.0 -1) (/ 100 0.1)
(substr \"[a-c]*\" 2 0) (mapcar \"a\" '(nil) '(nil)) (nth 32767 '(1.0 2.0 3.0)) (>= \"aBc12\" \"\") (strcase \" 42 \" '(nil))
(member \"\\t x\\n\" '(1 2 . 3)) (exp T) (mapcar 'zerop '(nil)) (vl-string-left-trim \"#\" \"1e3\") (* 3 -7.0 7) (* 123.456 1 -0.5)
(strlen \"-3\" \"c:/dir/file.ext\") (= -2 65) (vl-princ-to-string 1.0) (* -32768 0) (* 3 1e10 7)
(mapcar 'list '(nil) '(\"b\" \"a\" \"c\" \"a\")) (append '(\"b\" \"a\" \"c\" \"a\") '(1 2 3)) (>= \"*b*\" \"-3\") (vl-string-search \"~a*\" \"N45dE\" 1)
(null '(1 2.0 \"x\" y nil)) (- 1.0 -1 -1.5) (atan -32768 3.14159) (append '(\"b\" \"a\" \"c\" \"a\") '(3 4)) (= 2.5 7 1)
(length '((0 . \"LINE\") (8 . \"0\"))) (rem 1.5 2.5) (assoc T '((0 . \"LINE\") (8 . \"0\"))) (atom 1) (+ 123.456 \"-3\")
(strcase \"1.5\" -7.0) (vl-string-translate \"c:/dir/file.ext\" \"foo.lsp\" \"N45dE\") (angtof \"[a-c]*\" 2)
(vl-string-translate \"N45dE\" \"\" \"\") (strlen \" 42 \" \"~a*\") (equal 100 '(a b c) -1) (* 1e20 1.5 100)
(mapcar 'list '(a b c) '(65 66 67)) (max 1e-10 65536 0.0) (rem 256 1e20) (- 2 3) (snvalid \"hello world\" 255)
(inters '(3 1 2 1) '(3 4) '(a b c) '(1 2 . 3)) (/ 'a 0.0) (strcase \"@@@\" 3.14159) (zerop 2) (append '(3 1 2 1) 255)
(angle '(a b c) '((a . 1) (b . 2) (a . 3))) (vl-list-length '(1 . 2)) (min 100 '(65 66 67) 2) (boole 10 2 100)
(> '(0.0 0.0) 65 1) (exp -1.5) (/= 100 65536) (logior 2147483647 32767 256) (sin 3.14159) (vl-remove-if '1+ '(0.0 0.0)) (log 7)
(max 1e-10 -2) (angtof \"*b*\") (itoa 32767) (distof \"1'-6\\\"\") (vl-string-position -2 \"0x10\") (strlen \"1e3\" \"(1 2 3)\")
(vl-string->list '(65 66 67)) (atof \" 42 \") (> 256 -32768 -2147483648) (vl-remove-if 'listp '((0 . \"LINE\") (8 . \"0\")))
(distof \"1e3\") (~ 65536) (cadr '(1 2 . 3)) (fix 1e10) (angtos \"@@@\") (vl-string-elt \"foo.lsp\" 3) (caddr -7.0)
(mapcar '+ '(a b c) '(65 66 67)) (vl-string-trim \" 42 \" \"aBc12\") (logior 10 3 2147483647) (lsh -1 256)
(vl-list* '(\"b\" \"a\" \"c\" \"a\") 'foo '(1 2 3)) (numberp 0.0) (equal -0.5 0.0 256) (rtos 100 1) (null \"12\")
(/= '(3 4) \"c:/dir/file.ext\" \"a,b,c\") (snvalid \"foo.lsp\" 2) (strcat \"\" \"aBc12\") (vl-consp \"0x10\") (vl-string-elt \"~a*\" 3)
(vl-string->list \"\\t x\\n\") (inters '(1 2 . 3) '(1.0 2.0 3.0) '(65 66 67) '((a . 1) (b . 2) (a . 3)))
(vl-position '(0.0 0.0) '(a b c)) (angtos -2 2 0) (assoc 100 '(3 1 2 1)) (minusp -2147483648) (/= 1.5 255) (vl-sort '(1 . 2) '=)
(log 'type) (distof \"a\") (nth 100 '(3 4)) (minusp 65) (angle '(nil) '(nil)) (log 1.0) (/ 1e20 -2) (rem 65 123.456 3)
(vl-remove T '((a . 1) (b . 2) (a . 3))) (- 0.1 1.0) (equal '(1 2 3) '(3 4) 1.0) (member '(3 1 2 1) '((0 . \"LINE\") (8 . \"0\")))
(+ 0.0 -2147483648 7) (vl-list* '(a b c) 65536 '(3 1 2 1)) (inters '(a b c) '(1.0 2.0 3.0) '(1 (2 (3))) '(3 4))
(vl-some '((0 . \"LINE\") (8 . \"0\")) '(1.0 2.0 3.0) '(1 2 3)) (vl-string-position 256 \" 42 \" 1) (exp 2147483647)
(rem -2147483648 1) (vl-sort-i '((a . 1) (b . 2) (a . 3)) '<) (cvunit 3.14159 \"foot\" \"acre\") (equal '(1.0 2.0 3.0) '(1 2 3) -1)
(vl-string-elt \"abc\" 2) (max \"abc\" 2 -1) (substr \"[a-c]*\" 2 3) (/= 256 65536) (angtos 0.0 3 6) (length '(\"b\" \"a\" \"c\" \"a\"))
(vl-list* \"\\t x\\n\" 2 '(nil)) (boole '(0.0 0.0) 3 0) (>= \"foo.lsp\" \"@@@\") (= -1 3) (eq -2 'type) (~ 10) (minusp \"[a-c]*\")
(vl-remove \"@@@\" '(nil)) (<= 10 1e10) (atan 2147483647 256) (substr 'car -2) (max 0.1 0.0 0) (vl-symbol-name 'a)
(assoc 1e-10 '(1 2 . 3)) (mapcar '+ '((a . 1) (b . 2) (a . 3)) 1.5) (equal '(65 66 67) '(1 2 3) 1.0) (zerop -32768)
(vl-remove-if-not 'numberp \"aBc12\") (substr \"hello world\" 32767 2) (logand 256 3) (/= 2 123.456 1e10)
(= 3.14159 \"c:/dir/file.ext\") (/= 'a 1e-10 -1) (car '(65 66 67)) (cvunit -2147483648 \"foot\" \"acre\") (strcat \"(1 2 3)\" \"~a*\")
(mapcar '+ '((a . 1) (b . 2) (a . 3)) '(3 4)) (vl-remove 1 '(\"b\" \"a\" \"c\" \"a\")) (max 0.1 1e20) (angtof \"@@@\" 3) (cons T \"~a*\")
(cvunit 0 \"cm\" \"mm\") (>= \"N45dE\" \"(1 2 3)\") (assoc nil '(3 4)) (vl-string->list \"12\") (sqrt -1.5)
(vl-string-right-trim \"*b*\" \"\") (length \"abc\") (log 65536) (apply 'max '((a . 1) (b . 2) (a . 3))) (mapcar 'eq \"abc\" '(nil))
(length 65) (strcase \" 42 \" '(1 2.0 \"x\" y nil)) (chr 2) (= 2 1e10 1) (= -32768 123.456 '(\"b\" \"a\" \"c\" \"a\")) (null 123.456)
(log 1e-10) (strcat \"1.5\" \"@@@\") (> 1 65536 \"\") (vl-string-mismatch \"foo.lsp\" \"aBc12\") (float 255) (min -2 10 2)
(vl-list* \"#\" 0.0) (vl-string-elt \"45d\" 3) (vl-member-if-not '(1 (2 (3))) '(\"b\" \"a\" \"c\" \"a\"))
(vl-string-mismatch -32768 \"hello world\" 1 1 nil) (vl-string-left-trim \"abc\" 0.0) (append '(1 2 . 3) '(\"b\" \"a\" \"c\" \"a\"))
(1+ 3.14159) (vl-string->list \" 42 \") (equal 0 '(0.0 0.0)) (append '((a . 1) (b . 2) (a . 3)) 32767) (fix -32768)
(distance '(1 2 . 3) -0.5) (equal 'type -2) (strlen \"\\t x\\n\") (list 'type 'type) (vl-string-search \" 42 \" \" 42 \") (= 1e10 65 -2)
(strcase \"@@@\") (vl-every '< '(3 1 2 1) '(1 . 2)) (angtos 65536 5) (strcat \"1'-6\\\"\" \"hello world\" \"*b*\")
(vl-filename-base \"abc\") (strlen \"*b*\" \"-3\") (< 256 32767) (vl-some 'equal '(3 1 2 1) '(\"b\" \"a\" \"c\" \"a\")) (min 1 32767 255)
(rtos 1.0 5 1) (vl-consp '(65 66 67)) (chr 1) (apply 'max '(1 2 3)) (member 2.5 '(\"b\" \"a\" \"c\" \"a\")) (atom 'type)
(strlen \"hello world\") (strlen \"abc\" \"a\") (list 1e20 \"45d\") (nth 256 '(1 . 2)) (assoc \"foo.lsp\" '(1 (2 (3))))
(max 2147483647 0.0 1) (angtof \"-3\") (subst \"\\t x\\n\" '(3 1 2 1) '(1 2 3)) (apply 'strcat '(1 2.0 \"x\" y nil))
(caddr '(1.0 2.0 3.0)) (equal '(1.0 2.0 3.0) 256) (mapcar '1+ '(65 66 67)) (atan 7 -2)
(vl-list* '(a b c) '(1 2.0 \"x\" y nil) '(1.0 2.0 3.0)) (vl-sort-i '(1 2.0 \"x\" y nil) '<) (1+ 1e10) (rtos 2.5 3 0)
(vl-string-search \"*b*\" \"-3\") (vl-consp \"@@@\") (min 65536 32767 65) (angtos 1.5 4) (mapcar '+ '(1.0 2.0 3.0) '(\"b\" \"a\" \"c\" \"a\"))
(vl-list* T 0.1) (logand 3 -1) (angtos \"@@@\" 4 4) (minusp 1e10) (max 7 '(1 2 3)) (not \"45d\") (* 10 2) (> 255 10 2147483647)
(rtos 0.0) (abs 255) (distance '((a . 1) (b . 2) (a . 3)) '(3 1 2 1)) (angtof \"1e3\" 3) (apply 'append 65536)
(assoc 65 '(1 2.0 \"x\" y nil)) (rem 1e10 '((0 . \"LINE\") (8 . \"0\")) nil) (snvalid \"@@@\" 2147483647) (atan -0.5) (listp \"[a-c]*\")
(reverse '(65 66 67)) (numberp 0.1) (cvunit 10 \"mm\" \"acre\") (angle '(1 2.0 \"x\" y nil) '(\"b\" \"a\" \"c\" \"a\"))
(equal '(1 2 . 3) '(1 (2 (3))) 1e10) (caddr '(3 4)) (equal '(a b c) '(1 2.0 \"x\" y nil) 32767) (vl-list-length 3) (fix 1e-10)
(list '(1 2 . 3) \"1e3\") (/ -2147483648 -1.5) (cddr '(nil)) (apply 'append '(\"b\" \"a\" \"c\" \"a\"))
(append '((0 . \"LINE\") (8 . \"0\")) '(65 66 67) '(3 1 2 1)) (mapcar '+ '(1 (2 (3))) '(1.0 2.0 3.0)) (strcat \"1.5\" -7.0 \"a\")
(rem 2 65536) (vl-member-if-not 'car '(1 (2 (3)))) (append \"(1 2 3)\" '(1 (2 (3)))) (itoa 1.5) (vl-symbolp 'car)
(vl-position '(\"b\" \"a\" \"c\" \"a\") '(1 2 . 3)) (vl-string-trim \"1e3\" \"(1 2 3)\") (angtos -32768) (strlen \"1.5\" \"0x10\")
(max 32767 100 -7.0) (vl-sort '(1 (2 (3))) 'equal) (rtos 32767 3 0) (numberp 'a) (vl-string-elt \"*b*\" 1) (* 2.5 1 -2147483648)
(max -32768 1.5 -2147483648) (member 65536 '((0 . \"LINE\") (8 . \"0\"))) (vl-every '1+ '(a b c))
(vl-string-translate \"1'-6\\\"\" \"1'-6\\\"\" 2.5) (rtos -2) (apply 'strcat '(nil)) (strcase \"\") (boundp 'car)
(<= '((0 . \"LINE\") (8 . \"0\")) 0.1) (min -2147483648 123.456 \"hello world\") (vl-string-position 10 \"1e3\" 0)
(+ '((0 . \"LINE\") (8 . \"0\")) 1e-10) (atom '(nil)) (vl-symbolp -0.5) (gcd -2147483648 -32768) (/ -7.0 0) (assoc nil 'car)
(assoc 0 '(nil)) (distance '(65 66 67) '(1 (2 (3)))) (float 0.0) (append '(1 2 . 3) '(1 2 3)) (vl-filename-extension \"1e3\")
(rem 1.0 -2147483648) (inters '((a . 1) (b . 2) (a . 3)) '((a . 1) (b . 2) (a . 3)) '(3 4) '(nil)) (vl-string-search 2 \"45d\" 2)
(boundp T) (+ 1 3) (vl-string-translate \"@@@\" \"\\t x\\n\" \" 42 \") (snvalid \"~a*\") (mapcar 'list '(a b c) '(0.0 0.0))
(rem 10 -1 '(nil)) (caddr \"\\t x\\n\") (< 10 -2) (last \"c:/dir/file.ext\") (vl-member-if '1+ '(1 (2 (3)))) (sin 3) (strcase 256)
(gcd 255 2) (vl-string-elt 0.0 1) (vl-princ-to-string '(1 (2 (3)))) (reverse '(1 2 3)) (ascii 1) (nth 32767 '(65 66 67))
(* 0.1 100 256) (car '((a . 1) (b . 2) (a . 3))) (= 3 3.14159 10) (fix 65) (not '(nil)) (vl-remove-if '1+ '(3 4))
(cvunit 2 \"cm\" \"acre\") (itoa 2) (vl-string-position 2 \"a,b,c\") (/ 10 -2147483648) (* 7 32767) (* 256 -1.5 7) (< \"N45dE\" \"~a*\")
(vl-string-translate \"12\" \"12\" \"aBc12\") (distance '((0 . \"LINE\") (8 . \"0\")) 1e20) (= 32767 'a 10) (logand 255 -32768)
(rem 100 -32768 1e20) (1- 1) (= 2 2147483647 3)"))
    (%random-calls-give :autocad-2022 setup calls
                    "\"\\\"ABC\\\"\" \"\\\"ABC\\\"\" \"ERROR\" \"\\\"FOO\\\"\" \"\\\"T\\\"\" \"ERROR\" \"\\\"ABC\\\"\" \"\\\"ABC\\\"\" \"ERROR\" \"\\\"OO\\\"\" \"\\\"T\\\"\" \"ERROR\" \"\\\"ABC\\\"\" \"\\\"ABC\\\"\"
\"ERROR\" \"\\\"F\\\"\" \"\\\"T\\\"\" \"ERROR\" \"\\\"ABC\\\"\" \"\\\"ABC\\\"\" \"ERROR\" \"\\\"FOO\\\"\" \"\\\"TOO\\\"\" \"ERROR\" \"\\\"ABB\\\"\" \"\\\"T\\\"\" \"ERROR\" \"2\" \"0\"
\"ERROR\" \"2\" \"0\" \"ERROR\" \"1\" \"NIL\" \"ERROR\" \"1\" \"NIL\" \"ERROR\" \"\\\"AFOOC\\\"\" \"\\\"ATC\\\"\" \"ERROR\" \"\\\"AXB\\\"\" \"\\\"AFOOB\\\"\" \"\\\"FXO\\\"\"
\"\\\"T\\\"\" \"ERROR\" \"ERROR\" \"ERROR\" \"ERROR\" \"(70 79 79 )\" \"(84 )\" \"ERROR\" \"1\" \"NIL\" \"ERROR\" \"ERROR\" \"ERROR\" \"ERROR\" \"ERROR\" \"ERROR\"
\"ERROR\" \"ERROR\" \"ERROR\" \"ERROR\" \"ERROR\" \"ERROR\" \"ERROR\" \"ERROR\" \"ERROR\" \"ERROR\" \"ERROR\" \"ERROR\" \"ERROR\" \"ERROR\" \"ERROR\" \"ERROR\"
\"ERROR\" \"ERROR\" \"ERROR\" \"ERROR\" \"ERROR\" \"ERROR\" \"ERROR\" \"ERROR\" \"ERROR\" \"ERROR\" \"ERROR\" \"ERROR\" \"\\\"FOO\\\"\" \"\\\"T\\\"\" \"ERROR\"
\"ERROR\" \"ERROR\" \"ERROR\" \"ERROR\" \"ERROR\" \"ERROR\" \"NIL\" \"NIL\" \"NIL\" \"1\" \"4\" \"NIL\" \"NIL\" \"NIL\" \"NIL\" \"NIL\" \"NIL\" \"NIL\" nil nil
\"NIL\" nil nil \"NIL\" \"NIL\" \"NIL\" \"NIL\" \"NIL\" \"NIL\" \"NIL\" nil nil \"NIL\" \"NIL\" \"NIL\" \"NIL\" \"ERROR\" \"ERROR\" \"ERROR\" \"NIL\" \"NIL\"
\"NIL\" \"3\" \"3\" \"NIL\" \"ERROR\" \"ERROR\" \"ERROR\" \"ERROR\" \"-0.09999988\" \"-0.09999988\" \"2.00000000\" \"0.08487687\" \"0.10000037\"
\"0.10000000\" \"-0.10000000\" \"0.10000000\" \"1.76576163\" \"ERROR\" \"ERROR\" \"1.50000000\" \"0.00000000\" \"0.10000000\" \"\\\"0.0000E+99\\\"\"
\"\\\"0E+99\\\"\" nil \"\\\"1.00E+99\\\"\" \"\\\"1.00E+99\\\"\" \"\\\"1.00E+20\\\"\" \"\\\"0.00\\\"\" \"\\\"0.00\\\"\" \"\\\"0.0000E+99\\\"\" \"\\\"0E+99\\\"\" nil
\"\\\"1.00E+99\\\"\" \"\\\"1.00E+99\\\"\" \"\\\"1.00E+20\\\"\" \"\\\"0D0'\\\"\" \"\\\"0D0'\\\"\" \"\\\"0.0000E+99\\\"\" \"\\\"0E+99\\\"\" nil \"\\\"1.00E+99\\\"\"
\"\\\"1.00E+99\\\"\" \"\\\"1.00E+20\\\"\" \"\\\"0.00G\\\"\" \"\\\"0.00G\\\"\" \"\\\"0.0000E+99\\\"\" \"\\\"0E+99\\\"\" nil \"\\\"1.00E+99\\\"\" \"\\\"1.00E+99\\\"\"
\"\\\"1.00E+20\\\"\" \"\\\"0.00R\\\"\" \"\\\"0.00R\\\"\" \"\\\"0.0000E+99\\\"\" \"\\\"0E+99\\\"\" nil \"\\\"1.00E+99\\\"\" \"\\\"1.00E+99\\\"\" \"\\\"1.00E+20\\\"\" \"\\\"E\\\"\"
\"\\\"E\\\"\" \"\\\"111.3082\\\"\" \"\\\"1.9427R\\\"\" \"\\\"33.0823\\\"\" \"\\\"0.5774R\\\"\" \"\\\"330.8232\\\"\" \"\\\"5.7740R\\\"\" \"\\\"301.6465\\\"\" \"\\\"5.2647R\\\"\"
\"\\\"68.2327\\\"\" \"\\\"1.1909R\\\"\" \"\\\"322.3279\\\"\" \"\\\"5.6257R\\\"\" \"\\\"343.2129\\\"\" \"\\\"5.9902R\\\"\" \"\\\"192.6563\\\"\" \"\\\"3.3625R\\\"\"
\"\\\"123.7500\\\"\" \"\\\"2.1598R\\\"\" \"\\\"0.0000\\\"\" \"\\\"0.0000R\\\"\" \"\\\"0.0000\\\"\" \"\\\"0.0000R\\\"\" \"\\\"0.0000\\\"\" \"\\\"0.0000R\\\"\" \"\\\"0.0000\\\"\"
\"\\\"0.0000R\\\"\" \"\\\"0.0000\\\"\" \"\\\"0.0000R\\\"\" \"\\\"0.0000\\\"\" \"\\\"0.0000R\\\"\" \"\\\"236.2500\\\"\" \"\\\"4.1233R\\\"\" \"\\\"0.0000\\\"\" \"\\\"0.0000R\\\"\"
\"\\\"0.0000\\\"\" \"\\\"0.0000R\\\"\" \"\\\"\\\"\" nil \"\\\"\\\\001\\\"\" nil nil nil nil nil nil nil nil \"\\\"\\\\E\\\"\" nil nil nil nil \"ERROR\"
\"0.00000000E+99\" \"0.00000000E+99\" \"\\\"INF.0\\\"\" \"ERROR\" \"1.00000000E+20\" \"-1.00000000E+20\" \"3000000000.000000\" \"(0 1 2 )\" \"(1 )\"
\"(0 1 2 )\" \"(1 )\" \"(2 1 0 )\" \"(1 )\" \"(0 1 2 )\" \"(1 )\" \"(2 1 0 )\" \"(1 )\" \"(2 1 0 )\" \"(1 )\" \"(0 1 2 )\" \"(1 )\" \"(0 1 2 )\" \"(1 )\"
\"(2 5 4 1 3 0 )\" \"(3 2 1 3 2 )\" \"(2 5 4 1 3 0 )\" \"(3 2 1 3 2 )\" \"(3 1 5 2 4 0 )\" \"(1 2 3 )\" \"(1 3 2 5 0 4 )\" \"(1 2 3 )\"
\"(0 3 1 2 4 5 )\" \"(2 3 1 3 )\" \"(5 4 3 2 1 0 )\" \"(3 2 1 3 2 )\" \"(0 1 2 3 4 5 )\" \"(2 3 1 3 )\" \"(2 5 4 1 3 0 )\" \"(3 2 1 3 2 )\"
\"(4 3 2 1 0 )\" \"(1 2 3 4 5 )\" \"(4 3 2 1 0 )\" \"(1 2 3 4 5 )\" \"(0 1 2 3 4 )\" \"(1 2 3 4 5 )\" \"(0 1 2 3 4 )\" \"(1 2 3 4 5 )\"
\"(0 1 2 3 4 )\" \"(5 4 3 2 1 )\" \"(4 3 2 1 0 )\" \"(1 2 3 4 5 )\" \"(0 1 2 3 4 )\" \"(5 4 3 2 1 )\" \"(4 3 2 1 0 )\" \"(1 2 3 4 5 )\"
\"(4 3 2 1 0 )\" \"(5 4 3 2 1 )\" \"(4 3 2 1 0 )\" \"(5 4 3 2 1 )\" \"(4 3 2 1 0 )\" \"(1 2 3 4 5 )\" \"(4 3 2 1 0 )\" \"(1 2 3 4 5 )\"
\"(0 1 2 3 4 )\" \"(1 2 3 4 5 )\" \"(4 3 2 1 0 )\" \"(5 4 3 2 1 )\" \"(0 1 2 3 4 )\" \"(1 2 3 4 5 )\" \"(4 3 2 1 0 )\" \"(5 4 3 2 1 )\" \"(1 0 )\"
\"(1 2 )\" \"(1 0 )\" \"(1 2 )\" \"(0 1 )\" \"(1 2 )\" \"(0 1 )\" \"(1 2 )\" \"(0 1 )\" \"(2 1 )\" \"(1 0 )\" \"(1 2 )\" \"(0 1 )\" \"(2 1 )\" \"(1 0 )\"
\"(1 2 )\" \"(1 0 )\" \"(2 1 )\" \"(1 0 )\" \"(2 1 )\" \"(1 0 )\" \"(1 2 )\" \"(1 0 )\" \"(1 2 )\" \"(0 1 )\" \"(1 2 )\" \"(1 0 )\" \"(2 1 )\" \"(0 1 )\"
\"(1 2 )\" \"(1 0 )\" \"(2 1 )\" \"(2 1 0 )\" \"(1 2 3 )\" \"(2 1 0 )\" \"(1 2 3 )\" \"(0 1 2 )\" \"(1 2 3 )\" \"(0 1 2 )\" \"(1 2 3 )\" \"(0 1 2 )\"
\"(3 2 1 )\" \"(2 1 0 )\" \"(1 2 3 )\" \"(0 1 2 )\" \"(3 2 1 )\" \"(2 1 0 )\" \"(1 2 3 )\" \"(2 3 0 1 )\" \"(1 2 )\" \"(2 3 0 1 )\" \"(1 2 )\"
\"(1 0 3 2 )\" \"(1 2 )\" \"(0 1 2 3 )\" \"(1 2 )\" \"(1 0 3 2 )\" \"(2 1 )\" \"(3 2 1 0 )\" \"(1 2 )\" \"(0 1 2 3 )\" \"(2 1 )\" \"(2 3 0 1 )\"
\"(1 2 )\" \"(\\\"A\\\" . \\\"1E3\\\")\" \"NIL\" \"-3.00000000\" \"-2147483648\" \"ERROR\" \"NIL\" \"T\" \"1.57079633\" \"NIL\" \"T\" \"(NIL NIL NIL NIL )\"
\"ERROR\" \"-2147483647\" \"(1 (2 (3 ) ) 1 2.00000000 \\\"X\\\" Y NIL )\" \"\\\"-7.0000\\\"\" \"ERROR\" \"ERROR\" \"\\\"#\\\"\" \"NIL\" \"(NIL NIL NIL )\"
\"ERROR\" \"2147483647\" \"NIL\" \"\\\"2 1/2\\\"\" \"T\" \"0.02617994\" \"\\\"(1 2.0 \\\\\\\"X\\\\\\\" Y NIL)\\\"\" \"0\" \"ERROR\" \"ERROR\" \"ERROR\" \"NIL\" \"ERROR\"
\"ERROR\" \"3.50000000\" \"\\\"*B*\\\"\" \"NIL\" \"ERROR\" \"1\" \"1\" \"2\" \"ERROR\" \"3\" \"65536\" \"-0.10000000\" \"NIL\" \"ERROR\" \"-2147418111\"
\"\\\"-1.5000\\\"\" \"T\" \"NIL\" \"NIL\" \"ERROR\" \"(1.00000000 2.00000000 3.00000000 )\" \"NIL\" \"2\" \"NIL\" \"NIL\" \"ERROR\" \"NIL\" \"-2.00000000\"
\"ERROR\" \"(NIL )\" \"\\\"FILE\\\"\" \"-0.98999250\" \"NIL\" \"\\\"A,B,C\\\"\" \"NIL\" \"ERROR\" \"0.00000000\" \"123.45600000\" \"(3 )\" \"\\\"1'-6\\\\\\\"\\\"\"
\"ERROR\" \"\\\"*B*\\\"\" \"1.00000000\" \"3.14159000\" \"0\" \"(T T NIL )\" \"ERROR\" \"\\\"N45DE\\\"\" \"0\" \"1.00000000\" \"ERROR\" \"(65536 TYPE )\"
\"ERROR\" \"NIL\" \"0\" \"\\\"1.5\\\"\" \"NIL\" \"\\\" 42 \\\"\" \"10000000000.00000\" \"\\\"ABC12\\\"\" \"\\\"(1 2 3)\\\"\" \"0.40546511\" \"ERROR\" \"ERROR\" \"3\"
\"NIL\" \"1.00000000\" \"\\\"-2\\\"\" \"\\\"[A-C]*\\\"\" \"-254\" \"ERROR\" \"ERROR\" \"NIL\" \"ERROR\" \"NIL\" \"C:/DIR/FILE\" \"#\" \"(0.00000000 . TYPE)\"
\"(FOO FOO )\" \"NIL\" \"\\\"'-6\\\\\\\"\\\"\" \"T\" \"NIL\" \"3.16227766\" \"NIL\" \"T\" \"45\" \"ERROR\" \"ERROR\" \"ERROR\" \"NIL\" \"ERROR\" \"ERROR\"
\"-0.10000000\" \"\\\"X\\\"\" \"ERROR\" \"\\\" 42 \\\"\" \"0\" \"ERROR\" \"5\" \"NIL\" \"(10 123.45600000 )\" \"0\" \"SYM\" \"NIL\" \"T\" \"ERROR\" \"(1 (2 (3 ) ) )\"
\"4.88692191\" \"T\" \"NIL\" \"1.00000000E+20\" \"-1.57075055\" \"ERROR\" \"ERROR\" \"((0 . \\\"LINE\\\") (8 . \\\"0\\\") )\" \"ERROR\" \"LIST\" \"T\" \"ERROR\"
\"-2147483648\" \"T\" \"ERROR\" \"(0.00000000 0.00000000 )\" \"ERROR\" \"\\\"4.08R\\\"\" \"ERROR\" \"-66\" \"NIL\" \"T\" \"NIL\" \"-2147483649.000000\"
\"ERROR\" \"NIL\" \"T\" \"0\" \"-0.03979076\" \"\\\"1.0000\\\"\" \"NIL\" \"NIL\" \"ERROR\" \"NIL\" \"T\" \"ERROR\" \"NIL\" \"1\"
\"(2.50000000 -1.50000000 65 66 67 )\" \"NIL\" \"(\\\"1.5\\\" (3 4 ) )\" \"NIL\" \"ERROR\" \"T\" \"NIL\" \"1.00000000\" \"(\\\"C\\\" \\\"A\\\" )\" \"ERROR\"
\"ERROR\" \"NIL\" \"NIL\" \"ERROR\" \"-1.00000000\" \"\\\"\\\"\" \"33023\" \"3\" \"ERROR\" \"ERROR\" \"NIL\" \"-100\" \"NIL\" \"\\\"\\\"\" \"32766\" \"ERROR\" \"ERROR\"
\"ERROR\" \"ERROR\" \"\\\"1.0000\\\"\" \"\\\" 42 \\\"\" \"T\" \"\\\"-1\\\\\\\"\\\"\" \"124.45600000\" \"ERROR\" \"0.00000000\" \"4.24874137\" \"23.14063123\" \"T\"
\"7852516353.000000\" \"ERROR\" \"NIL\" \"9\" \"NIL\" \"NIL\" \"NIL\" \"T\" \"ERROR\" \"\\\"FOO\\\"\" \"-0.00004578\" \"NIL\" \"ERROR\" \"ERROR\" \"0.73303829\"
\"65.45600000\" \"1.00000000\" \"ERROR\" \"\\\"226\\\"\" \"0\" \"1\" \"T\" \"255.00000000\" \"T\" \"NIL\" \"ERROR\" \"4.17438727\" \"NIL\" \"ERROR\" \"NIL\"
\"ERROR\" \"ERROR\" \"ERROR\" \"ERROR\" \"T\" \"NIL\" \"(255 FOO 1 (2 (3 ) ) )\" \"NIL\" \"T\" \"\\\"\\\"\" \"ERROR\" \"NIL\" \"\\\".LSP\\\"\" \"1\"
\"(10 . \\\"ABC\\\")\" \"\\\"ABC12\\\"\" \"T\" \"(1 0 )\" \"NIL\" \"T\" \"T\" \"(3 4 )\" \"\\\"-32768\\\"\" \"T\" \"\\\"\\\\T2X\\\\N\\\"\" \"NIL\" \"53\" \"T\" nil \"ERROR\"
\"ERROR\" \"ERROR\" \"1.00000000\" \"NIL\" \"ERROR\" \"NIL\" \"ERROR\" \"(\\\"(1 2 3)\\\" . 1.00000000E+20)\" \"0.00000000\" \"\\\"\\\"\" \"\\\"FOO\\\"\" \"97\"
\"ERROR\" \"7\" \"\\\"-0.5\\\"\" \"NIL\" \"(1 (2 (3 ) ) )\" \"NIL\" \"NIL\" \"NIL\" \"ERROR\" \"3.00000000\" \"NIL\" \"4.81588482\" \"NIL\" \"\\\"2.5R\\\"\" \"ERROR\"
\"1\" \"3\" \"NIL\" \"ERROR\" \"ERROR\" \"((1 1.00000000 ) ((2 (3 ) ) 2.00000000 ) )\" \"\\\"45D\\\"\" \"\\\"1E3\\\"\" \"NIL\" \"\\\"65536.0000\\\"\" \"ERROR\"
\"\\\"A\\\"\" \"NIL\" \"ERROR\" \"NIL\" \"ERROR\" \"ERROR\" \"T\" \"NIL\" \"6\" \"NIL\" \"T\" \"(8 . \\\"0\\\")\" \"ERROR\" \"-101\" \"0.78539816\" \"T\" \"ERROR\"
\"65.00000000\" \"3\" \"ERROR\" \"\\\"\\\"\" \"NIL\" \"ERROR\" \"T\" \"ERROR\" \"ERROR\" \"(\\\"12\\\" 3.14159000 )\" \"NIL\" \"91\" \"NIL\" \"\\\"1\\\"\" \"NIL\"
\"(1 (2 (3 ) ) )\" \"0.36787944\" \"\\\"10\\\"\" \"0\" \"\\\"TYPE\\\"\" \"\\\"6D\\\"\" \"ERROR\" \"\\\"255.000000\\\"\" \"NIL\" \"65\" \"NIL\" \"2\" \"-1\" \"ERROR\"
\"2.30258509\" \"T\" \"99\" \"NIL\" \"\\\"1.5000\\\"\" \"2.50000000E+20\" \"-2\" \"NIL\" \"\\\"\\\"\" \"NIL\" \"-1.50000000\" \"T\" \"ERROR\" \"((2 (3 ) ) 1 )\"
\"\\\"-3\\\"\" \"65639\" \"NIL\" \"(\\\"1.5\\\" NIL \\\"B\\\" \\\"A\\\" \\\"C\\\" \\\"A\\\" )\" nil \"NIL\" \"NIL\" \"ERROR\" \"ERROR\" \"\\\"-32768.0000\\\"\" \"-2\" \"ERROR\"
\"NIL\" \"2\" \"ERROR\" \"T\" \"ERROR\" \"2.00000000\" \"4\" \"\\\"45D\\\"\" \"ERROR\" \"2\" \"NIL\" \"T\" \"NIL\" \"15.96871942\" \"1.00000000\" \"-2\" \"11\"
\"\\\"~A*\\\"\" \"NIL\" \"(0.00000000 0.00000000 )\" \"(123.45600000 T 1 2.00000000 \\\"X\\\" Y NIL )\" \"0.00000000\" \"NIL\" \"NIL\" \"NIL\" \"\\\"NIL\\\"\"
\"ERROR\" \"0.00000000\" \"-0.10000000\" \"0.00000000\" \"ERROR\" \"0\" \"ERROR\" \"1.00000000E+20\" \"(A B C )\" \"0.00000000\" \"T\" \"ERROR\" \"NIL\"
\"ERROR\" \"0\" \"-0.50000000\" \"(3 2 )\" \"NIL\" \"\\\"2147483647\\\"\" \"1.57078107\" \"8\" \"NIL\" \"ERROR\" \"NIL\" \"NIL\" \"\\\"7.0\\\"\"
\"(\\\" 42 \\\" 65536 )\" \"\\\"0\\\"\" \"ERROR\" \"(3.00000000 2.00000000 1.00000000 )\" \"\\\"151G\\\"\" \"ERROR\" \"NIL\" \"66\" \"49\" \"ERROR\" \"NIL\"
\"-10000000000.00000\" \"52\" \"NIL\" \"NIL\" nil \"-139586437120.0000\" \"ERROR\" \"NIL\" \"0\" \"NIL\" \"T\" \"NIL\" \"3\" \"ERROR\" \"ERROR\"
\"(1 2.00000000 \\\"X\\\" Y NIL )\" \"NIL\" \"NIL\" \"NIL\" \"((1 65 ) (2.00000000 66 ) (\\\"X\\\" 67 ) )\" \"32767\" \"NIL\" \"T\" \"NIL\" \"32767\" \"A\"
\"\\\"45DABC\\\"\" \"-1.57082684\" \"T\" \"ERROR\" \"\\\"#A[A-C]*\\\"\" \"-2147483648.000000\" \"LIST\" \"NIL\" \"ERROR\" \"ERROR\" \"ERROR\" \"97\" \"NIL\"
\"(3 T )\" \"1.00000000E+20\" \"NIL\" \"((A . 3) (B . 2) (A . 1) )\" \"NIL\" \"ERROR\" \"ERROR\" \"\\\"T\\\"\" \"\\\"0G\\\"\" \"\\\"FOO\\\"\" \"2147483647\"
\"-0.90000000\" \"\\\"-3\\\"\" \"ERROR\" \"(2 1 0 )\" \"(\\\"C:/DIR/FILE.EXT\\\" . 0.00000000)\" \"ERROR\" \"ERROR\" \"\\\"ABC\\\"\" \"1.69488924E+28\" \"NIL\"
\"1.00000000E+20\" \"NIL\" \"1.55541293\" \"-256.50000000\" \"ERROR\" \"ERROR\" \"\\\"[A-C]\\\"\" \"T\" \"(NIL )\" \"\\\"ABC\\\\T2\\\"\" \"LIST\"
\"\\\"(1 2 . 3)\\\"\" \"\\\"0\\\"\" \"((0 . \\\"LINE\\\") (8 . \\\"0\\\") \\\"B\\\" \\\"A\\\" \\\"C\\\" \\\"A\\\" )\" \"\\\"1.0E-10\\\"\" \"\\\"\\\"\" \"ERROR\" \"0\" \"42\" \"INT\"
\"NIL\" \"\\\"0.0\\\"\" \"NIL\" \"ERROR\" \"\\\"0\\\"\" \"ERROR\" \"NIL\" \"ERROR\" \"NIL\" \"ERROR\" \"T\" \"NIL\" \"3\" \"-6.00000000\" \"ERROR\" \"1\" \"ERROR\"
\"ERROR\" \"7.00000000\" \"155\" \"45D\" \"NIL\" \"ERROR\" \"0\" \"0.00000000\" \"(LIST LIST LIST )\" \"ERROR\" \"NIL\" \"ERROR\" \"NIL\" \"\\\"3.0\\\"\"
\"ERROR\" \"\\\"\\\\\\\"N45DE\\\\\\\"\\\"\" \"ERROR\" \"(0.00000000 )\" \"-0.84147098\" \"1\" \"188.45600000\" \"NIL\" \"\\\"CAR\\\"\" \"ERROR\" \"\\\"A\\\"\" \"T\" \"NIL\"
\"2\" \"\\\"256.0000\\\"\" \"ERROR\" \"ERROR\" \"0\" \"(((0 . \\\"LINE\\\") (0 . \\\"LINE\\\") ) ((8 . \\\"0\\\") (8 . \\\"0\\\") ) )\" \"ERROR\" \"ERROR\"
\"0.00000000\" \"NIL\" \"NIL\" \"\\\"\\\"\" \"ERROR\" \"T\" \"65536.00000000\" \"(T NIL )\" \"0.00000000\" \"ERROR\" \"T\" \"2.00000000\" \"ERROR\" \"ERROR\"
\"\\\"@@@\\\"\" \"(NIL )\" \"2\" \"(\\\" 42 \\\" 0.00000000 1 2 3 )\" \"ERROR\" \"ERROR\" \"\\\"5DE\\\"\" \"ERROR\" \"2.00000000\" \"\\\"2147483647\\\"\" \"NIL\"
\"(1 2 3 )\" \"-0.59471397\" \"0\" \"NIL\" \"ERROR\" \"42.00000000\" \"0X10\" \"\\\"\\\"\" \"ERROR\" \"-0.90000000\" \"-1\" \"ERROR\" \"65535\" \"\\\"@@@\\\"\"
\"NIL\" \"0\" \"-3\" \"(2 (3 ) )\" \"0\" \"ERROR\" \"(3 1 2 1 )\" \"NIL\" \"(A B C )\" \"ERROR\" \"1\" \"ERROR\" \"ERROR\" \"(A B C 65 66 67 )\" \"ERROR\"
\"ERROR\" \"T\" \"T\" \"ERROR\" \"T\" \"7\" \"NIL\" \"ERROR\" \"\\\"C:/DIR/FIL...XT\\\"\" \"1.50000000\" \"NIL\" \"\\\"\\\"\" \"ERROR\" \"NIL\" \"ERROR\" \"\\\"-2\\\"\"
\"(65 66 67 )\" \"NIL\" \"-32512\" \"\\\"(1 2 3)\\\"\" \"(1.00000000 2.00000000 3.00000000 )\" \"\\\"0\\\"\" \"NIL\" \"NIL\" \"0\" \"\\\"0X10\\\"\" \"\\\"0\\\"\" \"7\"
\"NIL\" \"T\" \"NIL\" \"NIL\" \"ERROR\" \"1\" \"0\" \"NIL\" \"ERROR\" \"ERROR\" \"ERROR\" \"NIL\" \"NIL\" \"ERROR\" \"2\" \"NIL\" \"ERROR\" \"\\\"C:/DIR/FILE.EXT\\\"\"
\"NIL\" \"NIL\" \"T\" \"NIL\" \"(2 1 0 )\" \"NIL\" \"\\\"302D42'15\\\\\\\"\\\"\" \"(T 123.45600000 )\" \"NIL\" \"\\\"B*\\\"\" \"257\" \"NIL\" \"ERROR\"
\"1.00000000E+40\" \"NIL\" \"ERROR\" \"NIL\" \"ERROR\" \"ERROR\" \"\\\"3R\\\"\" \"NIL\" \"ERROR\" \"(1 2.00000000 \\\"X\\\" Y NIL )\" \"1000.00000000\"
\"ERROR\" \"ERROR\" \"\\\"0\\\"\" \"NIL\" \"T\" \"ERROR\" \"ERROR\" \"T\" \"ERROR\" \"14\" \"ERROR\" \"\\\"@@@\\\"\" \"ERROR\" \"STR\" \"ERROR\" \"NIL\" \"NIL\" \"198\"
\"REAL\" \"\\\"0E+00\\\"\" \"-2147483395\" \"ERROR\" \"ERROR\" \"-2\" \"3\" \"ERROR\" \"\\\"0R\\\"\" \"2\" \"NIL\" \"-1.00000000E+20\" \"ERROR\" \"NIL\" \"\\\"172\\\"\"
\"\\\"3/32\\\\\\\"\\\"\" \"ERROR\" \"NIL\" \"NIL\" \"ERROR\" \"NIL\" \"NIL\" \"(3 1 2 1 )\" \"ERROR\" \"ERROR\" \"7\" \"ERROR\" \"\\\"ABC\\\"\" \"NIL\" \"NIL\" \"INT\"
\"ERROR\" \"NIL\" \"T\" \"ERROR\" \"NIL\" \"\\\"1'-6\\\\\\\"\\\"\" \"ERROR\" \"NIL\" \"\\\"TYPE\\\"\" \"\\\"C:/DIR/FILE.EXT\\\"\" \"NIL\" \"\\\"1E3\\\"\" \"NIL\" \"NIL\"
\"(NIL )\" \"66\" \"NIL\" \"\\\"234G\\\"\" \"2147483647.000000\" \"-256\" \"NIL\" \"0\" \"\\\"123.456\\\"\" \"ERROR\" \"0\" \"T\" \"ERROR\" \"ERROR\" \"0\"
\"\\\"ABC12\\\"\" \"ERROR\" \"ERROR\" \"NIL\" \"(0 1 )\" \"NIL\" \"255\" \"NIL\" \"1.00000000\" \"ERROR\" \"ERROR\"
\"(A B C 1 2.00000000 \\\"X\\\" Y NIL (0 . \\\"LINE\\\") (8 . \\\"0\\\") )\" \"NIL\" \"NIL\" \"ERROR\" \"ERROR\" \"(0.00000000 0.00000000 )\" \"ERROR\"
\"NIL\" \"NIL\" \"0.00000000\" \"1.50000000\" \"NIL\" \"ERROR\" \"NIL\" \"0.00000000\" \"0\" \"ERROR\" \"ERROR\" \"T\" \"ERROR\" \"3\" \"1.00000000E+20\" \"0\"
\"\\\"\\\"\" \"ERROR\" \"-0.16000000\" \"NIL\" \"ERROR\" \"2147483646\" \"\\\"123.456\\\"\" \"ERROR\" \"ERROR\" \"(0.00000000 CAR 3 1 2 1 )\"
\"10000000002.00000\" \"NIL\" \"ERROR\" \"ERROR\" \"(4 3 )\" \"0.00000000\" \"ERROR\" \"NIL\" \"NIL\" \"NIL\" \"(6 5 )\" \"ERROR\" \"NIL\" \"\\\"ABC\\\"\"
\"ERROR\" \"(A . 1)\" \"16383\" \"(FOO . A)\" \"NIL\" \"ERROR\" \"-0.86230361\" \"-0.01619869\" \"4\" \"7\" \"NIL\" \"-100\" \"((1 . 2) \\\"~A*\\\" )\"
\"\\\"(1 2 3)\\\"\" \"ERROR\" \"ERROR\" \"ERROR\" \"(0 )\" \"\\\"A,B,C\\\"\" \"ERROR\" \"ERROR\" \"(8 . \\\"0\\\")\" \"NIL\" \"NIL\" \"256.00000000\" \"ERROR\" \"(4 )\"
\"2.23606798\" \"NIL\" \"-66\" \"NIL\" \"4.60517019\" \"0.00026180\" \"\\\"BACA\\\"\" \"ERROR\" \"-9.37500000\" \"\\\"FOO\\\"\" \"ERROR\" \"NIL\" \"ERROR\"
\"0.00000000\" \"-1\" \"NIL\" \"123.45600000\" \"ERROR\" \"3.14159000\" \"ERROR\" \"NIL\" \"\\\"\\\"\" \"ERROR\" \"((B . 2) (A . 3) )\" \"NIL\"
\"\\\" 42  42 \\\"\" \"STR\" \"\\\"\\\"\" \"ERROR\" \"0.98226335\" \"(3 1 2 1 )\" \"((2 (3 ) ) )\" \"ERROR\" \"ERROR\" \"NIL\" \"ERROR\" \"0.00000000\" \"NIL\"
\"ERROR\" \"ERROR\" \"(0 . \\\"LINE\\\")\" \"10\" \"NIL\" \"\\\"1.5\\\"\" \"\\\"ABC\\\"\" \"-0.47942554\" \"NIL\" \"NIL\" \"ERROR\" \"\\\"\\\"\" \"NIL\" \"ERROR\" \"NIL\"
\"66\" \"10000000000.00000\" \"0\" \"ERROR\" \"NIL\" \"ERROR\" \"\\\"191.0G\\\"\" \"ERROR\" \"\\\"2730'-7.0000\\\\\\\"\\\"\" \"256\" \"\\\"ABC\\\"\" \"NIL\" \"T\" \"NIL\"
\"NIL\" \"(T NIL )\" \"(2 1 0 )\" \"1\" \"ERROR\" \"\\\"-1\\\"\" \"ERROR\" \"ERROR\" \"-0.41614684\" \"NIL\" \"NIL\" \"ERROR\" \"NIL\"
\"(1.00000000 2.00000000 )\" \"-0.14888995\" \"\\\"CAR\\\"\" \"T\" \"65536\" \"ERROR\" \"10000000000.00000\" \"NIL\" \"\\\"#0X10\\\"\" \"ERROR\" \"(2 1 0 )\"
\"8.06225775\" \"\\\"\\\"\" \"\\\"0X10\\\"\" \"\\\"(B A C A)\\\"\" \"ERROR\" \"ERROR\" \"(A B C )\" \"ERROR\" \"1\" \"\\\"A\\\"\" \"((A . 1) (B . 2) (A . 3) )\" \"NIL\"
\"NIL\" \"10\" \"ERROR\" \"ERROR\" \"(1.00000000 2.00000000 3.00000000 )\" \"NIL\" \"ERROR\" \"(2.00000000 3.00000000 )\" \"ERROR\" \"1\"
\"0.78539816\" \"3\" \"NIL\" \"1.00000000E+21\" \"\\\"-2147483648.0000\\\"\" \"1.57079633\" \"ERROR\" \"ERROR\" \"-1.00000000\" \"\\\"-3N45DE\\\"\" \"NIL\"
\"ERROR\" \"\\\"~A*@@@\\\\T X\\\\N\\\"\" \"\\\"3.0000\\\"\" \"ERROR\" \"ERROR\" \"(3 1 2 1 )\" \"ERROR\" \"ERROR\" \"ERROR\" \"T\" \"66\" \"T\" \"65412.54400000\" \"3\"
\"NIL\" \"ERROR\" \"ERROR\" \"T\" \"\\\"(12 23)\\\"\" \"0\" \"NIL\" \"(\\\"1.5\\\" 1 2 3 )\" \"ERROR\" \"-7\" \"ERROR\" \"LIST\" \"NIL\" \"-249\" \"\\\"ABC12ABC\\\"\"
\"(\\\"A,B,C\\\" . -2)\" \"-32767\" \"0.00000000E+99\" \"NIL\" \"ERROR\" \"2.10000000\" \"ERROR\" \"-1\" \"\\\"#\\\"\" \"ERROR\" \"\\\"L4.L\\\"\" \"NIL\" \"NIL\"
\"ERROR\" \"NIL\" \"NIL\" \"0\" \"\\\"-\\\"\" \"ERROR\" \"NIL\" \"\\\"\\\"\" \"((65 1 ) (66 2 ) (67 3 ) )\" \"67\" \"ERROR\" \"NIL\" \"256.00000000\" \"ERROR\"
\"~A*\" \"(255 . TYPE)\" \"255.00000000\" \"\\\"-3\\\"\" \"NIL\" \"(1 2.00000000 \\\"X\\\" Y NIL A B C )\" \"ERROR\" \"(NIL NIL NIL NIL )\" \"NIL\" \"64\"
\"NIL\" \"4\" \"ERROR\" \"NIL\" \"ERROR\" \"\\\"-7.0\\\"\" \"NIL\" \"ERROR\" \"NIL\" \"NIL\" \"NIL\" \"0.00000000\" \"ERROR\" \"3\" \"NIL\" \"0\" \"5\" \"NIL\"
\"\\\"3'-6\\\\\\\"\\\"\" \"0\" \"\\\"\\\"\" \"(-2125992697.102160 303052909.5730730 )\" \"ERROR\" \"1\" \"T\" \"NIL\" \"ABC\" \"ERROR\" \"NIL\" \"NIL\" \"\\\"\\\\007\\\"\"
\"NIL\" \"NIL\" \"(0.00000000 0.00000000 )\" \"ERROR\" \"T\" \"T\" \"ERROR\" \"NIL\" \"ERROR\" \"NIL\" \"NIL\" \"\\\"-0.5000\\\"\" \"\\\"0X10\\\"\" \"NIL\" \"3\"
\"2.00000000\" \"0.00000000\" \"(C )\" \"0.78539816\" \"7\" \"(1.50000000 . 1.00000000)\" \"\\\"\\\"\" \"40\" \"2\" \"NIL\" \"\\\"\\\"\" \"NIL\" \"ERROR\"
\"2147483645.500000\" \"(1.00000000 2.00000000 )\" \"32767\" \"NIL\" \"0.00000000\" \"46340.95000105\" \"ERROR\" \"ERROR\" \"ERROR\" \"T\" \"ERROR\"
\"(A T 1 . 2)\" \"ERROR\" \"2\" \"(A \\\"A\\\" )\" \"NIL\" \"T\" \"2147483647\" \"-1.57076581\" \"\\\"@@@\\\"\" \"NIL\" \"REAL\" \"ERROR\" \"0.99500417\" \"5\" \"T\"
\"NIL\" \"ERROR\" \"(3 1 2 1 )\" \"NIL\" \"0.00000000\" \"ERROR\" \"3.00000000\" \"ERROR\" \"NIL\" \"NIL\" \"1000.00000000\" \"\\\"\\\"\" \"ERROR\" \"NIL\" \"T\"
\"\\\" 42 \\\"\" \"ERROR\" \"ERROR\" \"ERROR\" \"\\\"1E3\\\"\" \"-147.00000000\" \"-61.72800000\" \"17\" \"NIL\" \"\\\"1.0\\\"\" \"0\" \"210000000000.0000\"
\"((NIL \\\"B\\\" ) )\" \"(\\\"B\\\" \\\"A\\\" \\\"C\\\" \\\"A\\\" 1 2 3 )\" \"NIL\" \"NIL\" \"NIL\" \"3.50000000\" \"-1.57070045\"
\"(\\\"B\\\" \\\"A\\\" \\\"C\\\" \\\"A\\\" 3 4 )\" \"NIL\" \"2\" \"1.50000000\" \"NIL\" \"T\" \"ERROR\" \"\\\"1.5\\\"\" \"\\\"N45.E\\\"\" \"NIL\" \"\\\"\\\"\" \"7\" \"NIL\"
\"1.50000000E+22\" \"((A 65 ) (B 66 ) (C 67 ) )\" \"65536.00000000\" \"256.00000000\" \"-1\" \"T\" \"ERROR\" \"ERROR\" \"\\\"@@@\\\"\" \"NIL\" \"ERROR\"
\"ERROR\" \"NIL\" \"ERROR\" \"-101\" \"ERROR\" \"0.22313016\" \"T\" \"2147483647\" \"0.00000265\" \"NIL\" \"1.94591015\" \"0.00000000\" \"NIL\"
\"\\\"32767\\\"\" \"NIL\" \"NIL\" \"10\" \"ERROR\" \"42.00000000\" \"T\" \"NIL\" \"1000.00000000\" \"-65537\" \"2\" \"10000000000.00000\" \"ERROR\" \"46\"
\"ERROR\" \"ERROR\" \"\\\"ABC1\\\"\" \"2147483647\" \"-1\" \"((\\\"B\\\" \\\"A\\\" \\\"C\\\" \\\"A\\\" ) FOO 1 2 3 )\" \"T\" \"T\" \"\\\"1.0000E+02\\\"\" \"NIL\" \"T\" \"T\"
\"\\\"ABC12\\\"\" \"NIL\" \"ERROR\" \"(9 32 120 10 )\" \"ERROR\" \"NIL\" \"\\\"273G\\\"\" \"ERROR\" \"T\" \"T\" \"ERROR\" \"ERROR\" \"NIL\" \"NIL\" \"NIL\" \"ERROR\"
\"0.00000000\" \"-5.00000000E+19\" \"2.00000000\" \"((A . 1) (B . 2) (A . 3) )\" \"-0.90000000\" \"NIL\" \"NIL\" \"-2147483641.000000\"
\"((A B C ) 65536 3 1 2 1 )\" \"ERROR\" \"ERROR\" \"NIL\" \"0.00000000E+99\" \"0.00000000\" \"ERROR\" \"NIL\" \"T\" \"99\" \"ERROR\" \"\\\"A-C\\\"\" \"T\"
\"\\\"0.000000R\\\"\" \"4\" \"(\\\"\\\\T X\\\\N\\\" 2 NIL )\" \"ERROR\" \"T\" \"NIL\" \"NIL\" \"-11\" \"ERROR\" \"(NIL )\" \"T\" \"1.57079621\" \"ERROR\" \"0.10000000\"
\"\\\"A\\\"\" \"ERROR\" \"ERROR\" \"NIL\" \"NIL\" \"ERROR\" \"\\\"\\\"\" \"0\" \"T\" \"NIL\" \"T\" \"65\" \"NIL\" \"\\\"(1 2 3)~A*\\\"\" \"ERROR\"
\"(\\\"B\\\" \\\"A\\\" \\\"C\\\" \\\"A\\\" )\" \"1.00000000E+20\" \"NIL\" \"(T . \\\"~A*\\\")\" \"0.00000000\" \"T\" \"ERROR\" \"(49 50 )\" \"ERROR\" \"\\\"\\\"\" \"ERROR\"
\"11.09035489\" \"ERROR\" \"ERROR\" \"ERROR\" \"\\\" 42 \\\"\" \"\\\"\\\\002\\\"\" \"NIL\" \"NIL\" \"NIL\" \"-23.02585093\" \"\\\"1.5@@@\\\"\" \"NIL\" \"0\"
\"255.00000000\" \"-2\" \"(\\\"#\\\" . 0.00000000)\" \"ERROR\" \"ERROR\" \"ERROR\" \"ERROR\" \"ERROR\" \"4.14159000\" \"(32 52 50 32 )\" \"NIL\" \"ERROR\"
\"-32768\" \"ERROR\" \"NIL\" \"4\" \"(TYPE TYPE )\" \"0\" \"NIL\" \"\\\"@@@\\\"\" \"NIL\" \"ERROR\" \"\\\"1'-6\\\\\\\"HELLO WORLD*B*\\\"\" \"\\\"ABC\\\"\" \"5\" \"T\" \"NIL\"
\"1\" \"\\\"1\\\"\" \"T\" \"\\\"\\\\001\\\"\" \"3\" \"NIL\" \"T\" \"11\" \"4\" \"(1.00000000E+20 \\\"45D\\\" )\" \"ERROR\" \"ERROR\" \"2147483647.000000\" \"6.23082543\"
\"(1 2 3 )\" \"ERROR\" \"3.00000000\" \"NIL\" \"(66 67 68 )\" \"1.84909599\"
\"((A B C ) (1 2.00000000 \\\"X\\\" Y NIL ) 1.00000000 2.00000000 3.00000000 )\" \"ERROR\" \"10000000001.00000\" \"\\\"3\\\\\\\"\\\"\" \"NIL\" \"NIL\"
\"65\" \"\\\"N 4D E\\\"\" \"ERROR\" \"(T . 0.10000000)\" \"3\" \"ERROR\" \"NIL\" \"ERROR\" \"NIL\" \"20\" \"NIL\" \"\\\"0.0000\\\"\" \"255\" \"ERROR\" \"0.97353616\"
\"ERROR\" \"ERROR\" \"ERROR\" \"T\" \"-0.46364761\" \"NIL\" \"(67 66 65 )\" \"T\" \"NIL\" \"ERROR\" \"NIL\" \"NIL\" \"NIL\" \"ERROR\" \"0\"
\"((1 2 . 3) \\\"1E3\\\" )\" \"1431655765.333333\" \"NIL\" \"ERROR\" \"((0 . \\\"LINE\\\") (8 . \\\"0\\\") 65 66 67 3 1 2 1 )\" \"ERROR\" \"ERROR\" \"2\"
\"ERROR\" \"ERROR\" \"ERROR\" \"T\" \"ERROR\" \"\\\"(1 2 3)\\\"\" \"\\\"292\\\"\" \"7\" \"32767.00000000\" \"(1 (2 (3 ) ) )\" \"\\\"2730'-7\\\\\\\"\\\"\" \"NIL\" \"98\"
\"-5368709120.000000\" \"1.50000000\" \"NIL\" \"ERROR\" \"ERROR\" \"\\\"-2.0000\\\"\" \"ERROR\" \"\\\"\\\"\" \"T\" \"ERROR\" \"ERROR\" \"NIL\" \"ERROR\" \"NIL\"
\"NIL\" \"ERROR\" \"ERROR\" \"ERROR\" \"ERROR\" \"ERROR\" \"0.00000000\" \"ERROR\" \"NIL\" \"1.00000000\" \"ERROR\" \"ERROR\" \"T\" \"4\" \"\\\" 42 \\\"\" \"NIL\"
\"((A 0.00000000 ) (B 0.00000000 ) )\" \"ERROR\" \"ERROR\" \"NIL\" \"ERROR\" \"(1 (2 (3 ) ) )\" \"0.14112001\" \"ERROR\" \"1\" \"ERROR\"
\"\\\"(1 (2 (3)))\\\"\" \"(3 2 1 )\" \"ERROR\" \"NIL\" \"2560.00000000\" \"(A . 1)\" \"NIL\" \"65\" \"NIL\" \"NIL\" \"NIL\" \"\\\"2\\\"\" \"NIL\" \"0.00000000\"
\"229369\" \"-2688.00000000\" \"T\" \"\\\"ABC12\\\"\" \"ERROR\" \"NIL\" \"0\" \"100.00000000\" \"0\" \"NIL\"")
    (%random-calls-give :bricscad-v25 setup calls
                    "\"ERROR\" \"ERROR\" \"ERROR\" \"ERROR\" \"ERROR\" \"ERROR\" \"ERROR\" \"ERROR\" \"ERROR\" \"ERROR\" \"ERROR\" \"ERROR\" \"ERROR\" \"ERROR\" \"ERROR\" \"ERROR\"
\"ERROR\" \"ERROR\" \"ERROR\" \"ERROR\" \"ERROR\" \"ERROR\" \"ERROR\" \"ERROR\" \"ERROR\" \"ERROR\" \"ERROR\" \"ERROR\" \"ERROR\" \"ERROR\" \"ERROR\" \"ERROR\"
\"ERROR\" \"ERROR\" \"ERROR\" \"ERROR\" \"ERROR\" \"ERROR\" \"ERROR\" \"ERROR\" \"ERROR\" \"ERROR\" \"ERROR\" \"ERROR\" \"ERROR\" \"ERROR\" \"ERROR\" \"ERROR\"
\"ERROR\" \"ERROR\" \"ERROR\" \"ERROR\" \"ERROR\" \"ERROR\" \"ERROR\" \"ERROR\" \"ERROR\" \"ERROR\" \"ERROR\" \"ERROR\" \"ERROR\" \"ERROR\" \"ERROR\" \"ERROR\"
\"ERROR\" \"ERROR\" \"ERROR\" \"ERROR\" \"ERROR\" \"ERROR\" \"ERROR\" \"ERROR\" \"ERROR\" \"ERROR\" \"ERROR\" \"ERROR\" \"ERROR\" \"ERROR\" \"ERROR\" \"ERROR\"
\"ERROR\" \"ERROR\" \"ERROR\" \"ERROR\" \"ERROR\" \"ERROR\" \"ERROR\" \"ERROR\" \"ERROR\" \"\\\"FOO\\\"\" \"\\\"T\\\"\" \"\\\"NIL\\\"\" \"ERROR\" \"ERROR\" \"ERROR\"
\"ERROR\" \"ERROR\" \"ERROR\" \"5\" \"5\" \"0\" \"1\" \"4\" \"NIL\" \"NIL\" \"NIL\" \"NIL\" \"NIL\" \"NIL\" \"NIL\" \"NIL\" \"NIL\" \"NIL\" \"NIL\" \"NIL\" \"NIL\" \"NIL\"
\"NIL\" \"NIL\" \"5\" \"5\" \"0\" \"1\" \"4\" \"NIL\" \"NIL\" \"NIL\" \"NIL\" \"5\" \"5\" \"0\" \"NIL\" \"NIL\" \"NIL\" \"3\" \"3\" \"NIL\" \"ERROR\" \"ERROR\" \"ERROR\"
\"ERROR\" \"-0.09999988\" \"-0.09999988\" \"2.00000000\" \"0.08487687\" \"0.10000037\" \"0.10000000\" \"-0.10000000\" \"0.10000000\" \"1.76576163\"
\"ERROR\" \"ERROR\" \"1.50000000\" \"0.00000000\" \"0.10000000\" \"\\\"INFINITY\\\"\" \"\\\"-INFINITY\\\"\" \"\\\"-NAN\\\"\" \"\\\"1.00E+99\\\"\" \"\\\"1.00E+100\\\"\"
\"\\\"1.00E+20\\\"\" \"\\\"NAN\\\"\" \"\\\"NAN\\\"\" \"\\\"INFINITY\\\"\" \"\\\"-INFINITY\\\"\" \"\\\"NAN\\\"\" \"\\\"1.00E+99\\\"\" \"\\\"1.00E+100\\\"\" \"\\\"1.00E+20\\\"\" nil
nil \"\\\"INFINITY\\\"\" \"\\\"-INFINITY\\\"\" nil \"\\\"1.00E+99\\\"\" \"\\\"1.00E+100\\\"\" \"\\\"1.00E+20\\\"\" \"\\\"NANG\\\"\" \"\\\"NANG\\\"\" \"\\\"INFINITY\\\"\"
\"\\\"-INFINITY\\\"\" nil \"\\\"1.00E+99\\\"\" \"\\\"1.00E+100\\\"\" \"\\\"1.00E+20\\\"\" \"\\\"NANR\\\"\" \"\\\"NANR\\\"\" \"\\\"INFINITY\\\"\" \"\\\"-INFINITY\\\"\" nil
\"\\\"1.00E+99\\\"\" \"\\\"1.00E+100\\\"\" \"\\\"1.00E+20\\\"\" \"\\\"W\\\"\" \"\\\"W\\\"\" \"\\\"111.3082\\\"\" \"\\\"1.9427R\\\"\" \"\\\"33.0823\\\"\" \"\\\"0.5774R\\\"\"
\"\\\"330.8232\\\"\" \"\\\"5.7740R\\\"\" \"\\\"301.6465\\\"\" \"\\\"5.2647R\\\"\" \"\\\"68.2323\\\"\" \"\\\"1.1909R\\\"\" \"\\\"322.3231\\\"\" \"\\\"5.6256R\\\"\"
\"\\\"343.2311\\\"\" \"\\\"5.9905R\\\"\" \"\\\"192.3110\\\"\" \"\\\"3.3565R\\\"\" \"\\\"123.1103\\\"\" \"\\\"2.1487R\\\"\" \"\\\"151.1029\\\"\" \"\\\"2.6372R\\\"\"
\"\\\"71.0286\\\"\" \"\\\"1.2397R\\\"\" \"\\\"350.2861\\\"\" \"\\\"6.1136R\\\"\" \"\\\"262.8609\\\"\" \"\\\"4.5878R\\\"\" \"\\\"108.6093\\\"\" \"\\\"1.8956R\\\"\"
\"\\\"204.2401\\\"\" \"\\\"3.5647R\\\"\" \"\\\"236.8897\\\"\" \"\\\"4.1345R\\\"\" \"\\\"251.3907\\\"\" \"\\\"4.3876R\\\"\" \"\\\"318.5507\\\"\" \"\\\"5.5598R\\\"\" \"\\\"\\\"\" nil
\"\\\"\\\\001\\\"\" nil nil nil nil nil nil nil nil \"\\\"\\\\E\\\"\" nil nil nil nil \"\\\"A\\\"\" \"INFINITY\" \"-INFINITY\" \"\\\"INF.0\\\"\" \"ERROR\"
\"1.00000000E+20\" \"-1.00000000E+20\" \"3000000000.000000\" \"(2 1 0 )\" \"(1 )\" \"(2 1 0 )\" \"(1 )\" \"(2 1 0 )\" \"(1 )\" \"(2 1 0 )\" \"(1 )\"
nil \"(1 )\" nil \"(1 )\" \"(2 1 0 )\" \"(1 )\" \"(2 1 0 )\" \"(1 )\" \"(4 0 1 2 3 5 )\" \"(3 1 2 1 2 )\" \"(4 0 1 2 3 5 )\" \"(3 1 2 1 2 )\"
\"(3 1 5 2 4 0 )\" \"(1 2 3 )\" \"(3 1 5 2 4 0 )\" \"(1 2 3 )\" nil \"(2 3 1 2 1 3 )\" nil \"(3 1 2 1 3 2 )\" \"(5 4 3 2 1 0 )\"
\"(2 3 1 2 1 3 )\" \"(4 0 1 2 3 5 )\" \"(3 1 2 1 2 )\" \"(0 1 2 3 4 )\" \"(1 2 3 4 5 )\" \"(0 1 2 3 4 )\" \"(1 2 3 4 5 )\" \"(0 1 2 3 4 )\"
\"(1 2 3 4 5 )\" \"(0 1 2 3 4 )\" \"(1 2 3 4 5 )\" nil \"(5 4 3 2 1 )\" nil \"(1 2 3 4 5 )\" \"(4 3 2 1 0 )\" \"(5 4 3 2 1 )\" \"(0 1 2 3 4 )\"
\"(1 2 3 4 5 )\" \"(0 1 2 3 4 )\" \"(5 4 3 2 1 )\" \"(0 1 2 3 4 )\" \"(5 4 3 2 1 )\" \"(4 3 2 1 0 )\" \"(1 2 3 4 5 )\" \"(4 3 2 1 0 )\"
\"(1 2 3 4 5 )\" nil \"(1 2 3 4 5 )\" nil \"(5 4 3 2 1 )\" \"(4 3 2 1 0 )\" \"(1 2 3 4 5 )\" \"(0 1 2 3 4 )\" \"(5 4 3 2 1 )\" \"(0 1 )\"
\"(1 2 )\" \"(0 1 )\" \"(1 2 )\" \"(0 1 )\" \"(1 2 )\" \"(0 1 )\" \"(1 2 )\" nil \"(2 1 )\" nil \"(1 2 )\" \"(1 0 )\" \"(2 1 )\" \"(0 1 )\" \"(1 2 )\"
\"(0 1 )\" \"(2 1 )\" \"(0 1 )\" \"(2 1 )\" \"(1 0 )\" \"(1 2 )\" \"(1 0 )\" \"(1 2 )\" nil \"(1 2 )\" nil \"(2 1 )\" \"(1 0 )\" \"(1 2 )\" \"(0 1 )\"
\"(2 1 )\" \"(0 1 2 )\" \"(1 2 3 )\" \"(0 1 2 )\" \"(1 2 3 )\" \"(0 1 2 )\" \"(1 2 3 )\" \"(0 1 2 )\" \"(1 2 3 )\" nil \"(3 2 1 )\" nil \"(1 2 3 )\"
\"(2 1 0 )\" \"(3 2 1 )\" \"(0 1 2 )\" \"(1 2 3 )\" \"(1 0 3 2 )\" \"(1 2 )\" \"(1 0 3 2 )\" \"(1 2 )\" \"(1 0 3 2 )\" \"(1 2 )\" \"(1 0 3 2 )\"
\"(1 2 )\" nil \"(2 1 )\" nil \"(1 2 )\" \"(3 2 1 0 )\" \"(2 1 )\" \"(1 0 3 2 )\" \"(1 2 )\" \"(\\\"A\\\" . \\\"1E3\\\")\" \"NIL\" \"-3.00000000\"
\"-2147483648\" \"ERROR\" \"NIL\" \"T\" \"1.57079633\" \"NIL\" \"T\" \"(NIL NIL NIL NIL )\" \"ERROR\" \"-2147483647\"
\"(1 (2 (3 ) ) 1 2.00000000 \\\"X\\\" Y NIL )\" \"\\\"-7.0000\\\"\" \"(1 2 )\" \"ERROR\" \"\\\"#\\\"\" \"NIL\" \"(NIL NIL NIL )\" \"ERROR\" \"2147483647\"
\"NIL\" \"\\\"2 1/2\\\"\" \"T\" \"0.02617994\" \"\\\"(1 2.0 \\\\\\\"X\\\\\\\" Y NIL)\\\"\" \"0\" \"ERROR\" \"NIL\" \"ERROR\" \"NIL\" \"ERROR\" \"(4 )\" \"3.50000000\"
\"\\\"*B*\\\"\" \"NIL\" \"ERROR\" \"1\" \"1\" \"2\" \"(3 4 1 (0 . \\\"LINE\\\") (8 . \\\"0\\\") )\" \"3\" \"65536\" \"-0.10000000\" \"NIL\" \"ERROR\" \"-2147418111\"
\"\\\"-1.5000\\\"\" \"T\" \"NIL\" \"NIL\" \"ERROR\" \"(1.00000000 2.00000000 3.00000000 )\" \"NIL\" \"2\" \"NIL\" \"NIL\" \"ERROR\" \"NIL\" \"-2\" \"ERROR\"
\"(NIL )\" \"\\\"FILE\\\"\" \"-0.98999250\" \"NIL\" \"\\\"A,B,C\\\"\" \"NIL\" \"ERROR\" \"0.00000000\" \"123.45600000\" \"(3 )\" \"\\\"1'-6\\\\\\\"\\\"\" \"ERROR\"
\"\\\"*B*\\\"\" \"1.00000000\" \"3.14159000\" \"0\" \"(T T NIL )\" \"ERROR\" \"\\\"N45DE\\\"\" \"0\" \"1.00000000\" \"ERROR\" \"(65536 TYPE )\" \"ERROR\" \"NIL\"
\"0\" \"\\\"1.5\\\"\" \"NIL\" \"\\\" 42 \\\"\" \"10000000000.00000\" \"\\\"ABC12\\\"\" \"\\\"(1 2 3)\\\"\" \"0.40546511\" \"ERROR\" \"ERROR\" \"3\" \"NIL\" \"1.00000000\"
\"\\\"-2\\\"\" \"\\\"[A-C]*\\\"\" \"-254\" \"ERROR\" \"ERROR\" \"NIL\" \"ERROR\" \"NIL\" \"C:/DIR/FILE.EXT\" \"#\" \"(0.00000000 . TYPE)\" \"(FOO FOO )\" \"NIL\"
\"\\\"'-6\\\\\\\"\\\"\" \"T\" \"NIL\" \"3.16227766\" \"NIL\" \"T\" \"45\" \"ERROR\" \"ERROR\" \"ERROR\" \"NIL\" \"ERROR\" \"ERROR\" \"-0.10000000\" \"\\\"X\\\"\" \"ERROR\"
\"\\\" 42 \\\"\" \"0\" \"ERROR\" \"5\" \"NIL\" \"(10 123.45600000 )\" \"0\" \"SYM\" \"NIL\" \"T\" \"ERROR\" \"(1 (2 (3 ) ) )\" \"4.88692191\" \"T\" \"NIL\"
\"1.00000000E+20\" \"-1.57075055\" \"ERROR\" \"ERROR\" \"((0 . \\\"LINE\\\") (8 . \\\"0\\\") )\" \"ERROR\" \"LIST\" \"T\" \"ERROR\" \"-2147483648\" \"T\"
\"ERROR\" \"(0.00000000 0.00000000 )\" \"(1 2 )\" \"\\\"4.08R\\\"\" \"ERROR\" \"-66\" \"NIL\" \"T\" \"NIL\" \"-2147483649\" \"ERROR\" \"NIL\" \"T\" \"0\"
\"-0.03979076\" \"\\\"1.0000\\\"\" \"NIL\" \"NIL\" \"ERROR\" \"NIL\" \"T\" \"ERROR\" \"NIL\" \"1\" \"(2.50000000 -1.50000000 65 66 67 )\" \"NIL\"
\"(\\\"1.5\\\" (3 4 ) )\" \"NIL\" \"ERROR\" \"T\" \"NIL\" \"1.00000000\" \"(\\\"C\\\" \\\"A\\\" )\" \"ERROR\" \"ERROR\" \"NIL\" \"NIL\" \"ERROR\" \"-1.00000000\"
\"\\\"\\\"\" \"33023\" \"3\" \"ERROR\" \"ERROR\" \"NIL\" \"-100\" \"NIL\" \"\\\"\\\"\" \"32766\" \"ERROR\" \"ERROR\" \"ERROR\" \"ERROR\" \"\\\"1.0000\\\"\" \"\\\" 42 \\\"\" \"T\"
\"\\\"-1\\\\\\\"\\\"\" \"124.45600000\" \"ERROR\" \"0.00000000\" \"4.24874137\" \"23.14063123\" \"T\" \"7852516353.000000\" \"ERROR\" \"NIL\" \"9\" \"NIL\"
\"NIL\" \"NIL\" \"T\" \"NIL\" \"\\\"FOO\\\"\" \"-0.00004578\" \"NIL\" \"ERROR\" \"0\" \"0.73303829\" \"65.45600000\" \"1.00000000\" \"ERROR\" nil \"0\" \"1\" \"T\"
\"255\" \"T\" \"NIL\" \"ERROR\" \"4.17438727\" \"NIL\" \"ERROR\" \"NIL\" \"ERROR\" \"ERROR\" \"ERROR\" \"ERROR\" \"T\" \"3\" \"(255 FOO 1 (2 (3 ) ) )\" \"NIL\"
\"T\" \"\\\"\\\"\" \"ERROR\" \"NIL\" \"\\\".LSP\\\"\" \"1\" \"(10 . \\\"ABC\\\")\" \"\\\"ABC12\\\"\" \"T\" \"(0 1 )\" \"NIL\" \"T\" \"T\" \"(3 4 )\" \"\\\"-32768\\\"\" \"T\"
\"\\\"\\\\T(X\\\\N\\\"\" \"NIL\" \"53\" \"T\" nil \"ERROR\" \"ERROR\" \"ERROR\" \"1.00000000\" \"NIL\" \"ERROR\" \"NIL\" \"ERROR\"
\"(\\\"(1 2 3)\\\" . 1.00000000E+20)\" \"0.00000000\" \"\\\"\\\"\" \"\\\"FOO\\\"\" \"97\" \"ERROR\" \"7\" \"\\\"-0.5\\\"\" \"NIL\" \"(1 (2 (3 ) ) )\" \"NIL\" \"NIL\"
\"NIL\" \"0\" \"3.00000000\" \"NIL\" \"4.81588482\" \"NIL\" \"\\\"2.5R\\\"\" \"ERROR\" \"1\" \"3\" \"NIL\" \"ERROR\" \"\\\"-3\\\"\"
\"((1 1.00000000 ) ((2 (3 ) ) 2.00000000 ) )\" \"\\\"45D\\\"\" \"\\\"1E3\\\"\" \"NIL\" \"\\\"65536.0000\\\"\" \"ERROR\" \"\\\"A\\\"\" \"NIL\" \"ERROR\" \"NIL\"
\"ERROR\" \"ERROR\" \"T\" \"NIL\" \"6\" \"NIL\" \"T\" \"(8 . \\\"0\\\")\" \"ERROR\" \"-101\" \"0.78539816\" \"T\" \"ERROR\" \"65.00000000\" \"3\" \"ERROR\" \"\\\"\\\"\"
\"NIL\" \"ERROR\" \"T\" \"ERROR\" \"ERROR\" \"(\\\"12\\\" 3.14159000 )\" \"NIL\" \"91\" \"NIL\" \"\\\"1\\\"\" \"NIL\" \"(1 (2 (3 ) ) )\" \"0.36787944\" \"\\\"10\\\"\"
\"0\" \"\\\"TYPE\\\"\" nil \"ERROR\" \"\\\"255.000000\\\"\" \"NIL\" \"65\" \"NIL\" \"2\" \"-1\" \"ERROR\" \"2.30258509\" \"T\" \"99\" \"NIL\" \"\\\"1.5000\\\"\"
\"2.50000000E+20\" \"-2\" \"NIL\" \"\\\"\\\"\" \"NIL\" \"-1.50000000\" \"T\" \"ERROR\" \"((2 (3 ) ) 1 )\" \"\\\"-3\\\"\" \"65639\" \"NIL\"
\"(\\\"1.5\\\" NIL \\\"B\\\" \\\"A\\\" \\\"C\\\" \\\"A\\\" )\" nil \"NIL\" \"NIL\" \"(1 2 . 3)\" \"ERROR\" \"\\\"-32768.0000\\\"\" \"-2\" \"ERROR\" \"NIL\" \"2\" \"ERROR\"
\"T\" \"((0 . \\\"LINE\\\") (8 . \\\"0\\\") )\" nil \"4\" \"\\\"45D\\\"\" \"ERROR\" \"2\" \"NIL\" \"T\" \"NIL\" \"15.96871942\" \"1.00000000\" \"-2\" \"11\" \"\\\"~A*\\\"\"
\"NIL\" \"(0.00000000 0.00000000 )\" \"(123.45600000 T 1 2.00000000 \\\"X\\\" Y NIL )\" \"0.00000000\" \"NIL\" \"NIL\" \"NIL\" \"\\\"NIL\\\"\" \"ERROR\"
\"0.00000000\" \"-0.10000000\" \"0.00000000\" \"ERROR\" \"0\" \"0\" \"1.00000000E+20\" \"(A B C )\" \"0.00000000\" \"T\" \"ERROR\" \"NIL\" \"1\" \"0\"
\"-0.50000000\" \"(3 2 )\" \"NIL\" \"\\\"2147483647\\\"\" \"1.57078107\" \"8\" \"4\" \"ERROR\" \"NIL\" \"NIL\" \"\\\"7.0\\\"\" \"(\\\" 42 \\\" 65536 )\" nil \"NIL\"
\"(3.00000000 2.00000000 1.00000000 )\" nil \"ERROR\" \"NIL\" \"66\" \"49\" \"ERROR\" \"NIL\" \"-10000000000.00000\" \"52\" \"NIL\" \"NIL\" nil
\"-139586437120\" \"ERROR\" \"NIL\" \"0\" \"NIL\" \"T\" \"NIL\" \"3\" \"ERROR\" \"ERROR\" \"(1 2.00000000 \\\"X\\\" Y NIL )\" \"NIL\" \"NIL\" \"NIL\"
\"((1 65 ) (2.00000000 66 ) (\\\"X\\\" 67 ) )\" \"32767\" \"NIL\" \"T\" \"NIL\" \"32767\" \"A\" \"\\\"45DABC\\\"\" \"-1.57082684\" \"T\" \"ERROR\"
\"\\\"#A[A-C]*\\\"\" \"-2147483648\" \"LIST\" \"NIL\" \"ERROR\" \"ERROR\" \"ERROR\" \"97\" \"NIL\" \"(3 T )\" \"1.00000000E+20\" \"NIL\"
\"((A . 3) (B . 2) (A . 1) )\" \"NIL\" \"ERROR\" \"ERROR\" \"\\\"T\\\"\" nil \"ERROR\" \"2147483647\" \"-0.90000000\" \"\\\"-3\\\"\" \"ERROR\" \"(0 1 2 )\"
\"(\\\"C:/DIR/FILE.EXT\\\" . 0.00000000)\" \"ERROR\" \"ERROR\" \"\\\"ABC\\\"\" \"1.69488924E+28\" \"NIL\" \"1.00000000E+20\" \"NIL\" \"1.55541293\"
\"-256.50000000\" \"ERROR\" \"(3 )\" \"\\\"[A-C]\\\"\" \"T\" \"(NIL )\" \"\\\"ABC\\\\T2\\\"\" \"LIST\" \"\\\"(1 2 . 3)\\\"\" \"\\\"0\\\"\"
\"((0 . \\\"LINE\\\") (8 . \\\"0\\\") \\\"B\\\" \\\"A\\\" \\\"C\\\" \\\"A\\\" )\" \"\\\"1E-10\\\"\" \"\\\"\\\"\" \"ERROR\" \"0\" \"42\" \"INT\" \"NIL\" \"\\\"0.0\\\"\" \"NIL\" \"ERROR\"
nil \"T\" \"NIL\" \"ERROR\" \"NIL\" \"(3 1 2 1 1.00000000 2.00000000 3.00000000 1 2 . 3)\" \"T\" \"NIL\" \"3\" \"-6.00000000\" \"ERROR\" \"1\" \"ERROR\"
\"ERROR\" \"7.00000000\" \"155\" \"45D\" \"NIL\" \"ERROR\" \"0\" \"0.00000000\" \"(LIST LIST LIST )\" \"ERROR\" \"NIL\" \"ERROR\" \"NIL\" \"\\\"3.0\\\"\"
\"ERROR\" \"\\\"\\\\\\\"N45DE\\\\\\\"\\\"\" \"(T T )\" \"(0.00000000 )\" \"-0.84147098\" \"1\" \"188.45600000\" \"NIL\" \"\\\"CAR\\\"\" \"ERROR\" \"\\\"A\\\"\" \"T\" \"NIL\"
\"2\" \"\\\"256.0000\\\"\" \"ERROR\" \"ERROR\" \"0\" \"(((0 . \\\"LINE\\\") (0 . \\\"LINE\\\") ) ((8 . \\\"0\\\") (8 . \\\"0\\\") ) )\" \"ERROR\" \"ERROR\"
\"0.00000000\" \"NIL\" \"NIL\" \"\\\"\\\"\" \"ERROR\" \"T\" \"65536\" \"(T NIL )\" \"0.00000000\" \"ERROR\" \"T\" \"2.00000000\" \"ERROR\" \"ERROR\" \"\\\"@@@\\\"\"
\"(NIL )\" \"2\" \"(\\\" 42 \\\" 0.00000000 1 2 3 )\" \"ERROR\" \"ERROR\" \"\\\"5DE\\\"\" \"(NIL NIL )\" \"2.00000000\" \"\\\"2147483647\\\"\" \"NIL\"
\"(1 2 3 )\" \"-0.59471397\" \"0\" \"NIL\" \"(1 2 0.00000000 0.00000000 )\" \"42.00000000\" \"0X10\" \"\\\"\\\"\" \"ERROR\" \"-0.90000000\" \"-1\" \"ERROR\"
\"65535\" \"\\\"@@@\\\"\" \"NIL\" \"0\" \"-3\" \"(2 (3 ) )\" \"0\" \"NIL\" \"(3 1 2 1 )\" \"NIL\" \"(A B C )\" \"ERROR\" \"1\" \"\\\"NIL\\\"\" \"ERROR\"
\"(A B C 65 66 67 )\" \"ERROR\" \"(1 2 )\" \"T\" \"T\" \"ERROR\" \"T\" \"7\" \"NIL\" \"ERROR\" \"\\\"C:/DIR/FIL...XT\\\"\" \"1.50000000\" \"NIL\" \"\\\"\\\"\"
\"ERROR\" \"NIL\" \"ERROR\" \"\\\"-2\\\"\" \"(65 66 67 )\" \"NIL\" \"-32512\" \"\\\"(1 2 3)\\\"\" \"(1.00000000 2.00000000 3.00000000 )\" \"\\\"0\\\"\" \"NIL\"
\"NIL\" \"0\" \"\\\"0X10\\\"\" nil \"7\" \"NIL\" \"T\" \"NIL\" \"NIL\" \"ERROR\" \"1\" \"0\" \"NIL\" \"ERROR\" \"ERROR\" \"NIL\" \"NIL\" \"NIL\" \"ERROR\" \"2\" \"NIL\"
\"ERROR\" \"\\\"C:/DIR/FILE.EXT\\\"\" \"NIL\" \"NIL\" \"T\" \"NIL\" \"(2 1 0 )\" \"NIL\" \"\\\"302D42'15\\\\\\\"\\\"\" \"(T 123.45600000 )\" \"NIL\" \"\\\"B*\\\"\"
\"257\" \"NIL\" \"\\\"\\\"\" \"1.00000000E+40\" \"NIL\" \"ERROR\" \"NIL\" \"ERROR\" \"ERROR\" nil \"NIL\" \"ERROR\" \"(1 2.00000000 \\\"X\\\" Y NIL )\"
\"1000.00000000\" \"ERROR\" \"ERROR\" \"\\\"0\\\"\" \"NIL\" \"T\" \"ERROR\" \"ERROR\" \"T\" \"ERROR\" \"14\" \"ERROR\" \"\\\"@@@\\\"\" \"ERROR\" \"STR\"
\"(1 2 3 1 2 1 (0 . \\\"LINE\\\") (8 . \\\"0\\\") )\" \"NIL\" \"3\" \"198\" \"REAL\" \"\\\"0E+00\\\"\" \"2147483901\" \"ERROR\" \"ERROR\" \"-2\" \"3\" \"ERROR\" nil
\"2\" \"NIL\" \"-1.00000000E+20\" \"ERROR\" \"NIL\" nil \"\\\"3/32\\\\\\\"\\\"\" \"ERROR\" \"NIL\" \"NIL\" \"ERROR\" \"NIL\" \"NIL\" \"(3 1 2 1 )\" \"ERROR\" \"(T )\"
\"7\" \"T\" \"\\\"ABC\\\"\" \"NIL\" \"NIL\" \"INT\" \"ERROR\" \"NIL\" \"T\" \"ERROR\" \"NIL\" \"\\\"1'-6\\\\\\\"\\\"\" \"ERROR\" \"NIL\" \"\\\"TYPE\\\"\"
\"\\\"C:/DIR/FILE.EXT\\\"\" \"NIL\" \"\\\"1E3\\\"\" \"NIL\" \"NIL\" \"(NIL )\" \"66\" \"NIL\" \"\\\"234G\\\"\" \"2147483647\" \"-256\" \"NIL\" \"0\" \"\\\"123.456\\\"\"
\"ERROR\" \"0\" \"T\" \"ERROR\" \"T\" \"0\" \"\\\"ABC12\\\"\" \"ERROR\" \"ERROR\" \"NIL\" \"(1 0 )\" \"NIL\" \"255\" \"NIL\" \"1.00000000\" \"ERROR\" \"ERROR\"
\"(A B C 1 2.00000000 \\\"X\\\" Y NIL (0 . \\\"LINE\\\") (8 . \\\"0\\\") )\" \"NIL\" \"NIL\" \"ERROR\" \"ERROR\" \"(0.00000000 0.00000000 )\" \"ERROR\"
\"NIL\" \"NIL\" \"0.00000000\" \"1.50000000\" \"NIL\" \"ERROR\" \"NIL\" \"0.00000000\" \"0\" \"ERROR\" \"(NIL )\" \"T\" \"ERROR\" \"3\" \"1.00000000E+20\" \"0\"
\"\\\"\\\"\" \"(T )\" \"-0.16000000\" \"NIL\" \"ERROR\" \"2147483646\" \"\\\"123.456\\\"\" \"ERROR\" \"ERROR\" \"(0.00000000 CAR 3 1 2 1 )\"
\"10000000002.00000\" \"NIL\" \"(NIL NIL )\" \"ERROR\" \"(4 3 )\" \"0.00000000\" \"(2 )\" \"NIL\" \"NIL\" \"NIL\" \"(6 5 )\" \"ERROR\" \"NIL\" \"\\\"ABC\\\"\"
\"ERROR\" \"(A . 1)\" \"16383\" \"(FOO . A)\" \"NIL\" \"ERROR\" \"-0.86230361\" \"-0.01619869\" \"4\" \"7\" \"NIL\" \"-100\" \"((1 . 2) \\\"~A*\\\" )\"
\"\\\"(1 2 3)\\\"\" \"ERROR\" \"(1 2 . 3)\" \"ERROR\" \"(0 )\" \"\\\"A,B,C\\\"\" \"ERROR\" \"ERROR\" \"(8 . \\\"0\\\")\" \"NIL\" \"NIL\" \"256.00000000\" \"ERROR\"
\"(4 )\" \"2.23606798\" \"NIL\" \"-66\" \"NIL\" \"4.60517019\" \"NIL\" \"\\\"BACA\\\"\" \"ERROR\" \"-9.37500000\" \"ERROR\" \"ERROR\" \"NIL\" \"ERROR\"
\"0.00000000\" \"-1\" \"NIL\" \"123.45600000\" \"ERROR\" \"3.14159000\" \"ERROR\" \"NIL\" \"\\\"\\\"\" \"ERROR\" \"((B . 2) (A . 3) )\" \"NIL\"
\"\\\" 42  42 \\\"\" \"STR\" \"\\\"\\\"\" \"ERROR\" \"0.98226335\" \"(3 1 2 1 )\" \"((2 (3 ) ) )\" \"ERROR\" \"ERROR\" \"NIL\" \"ERROR\" \"0.00000000\" \"NIL\"
\"ERROR\" \"ERROR\" \"(0 . \\\"LINE\\\")\" \"10\" \"NIL\" \"\\\"1.5\\\"\" \"\\\"ABC\\\"\" \"-0.47942554\" \"NIL\" \"NIL\" \"ERROR\" \"\\\"\\\"\" \"NIL\" \"ERROR\" \"NIL\"
\"66\" \"10000000000.00000\" \"0\" \"ERROR\" \"NIL\" \"ERROR\" \"\\\"191.0G\\\"\" \"\\\"~A*\\\"\" \"\\\"2730'-7.0000\\\\\\\"\\\"\" \"256\" \"\\\"ABC\\\"\" \"NIL\" \"T\" \"NIL\"
\"NIL\" \"(T NIL )\" \"(0 1 2 )\" \"1\" \"ERROR\" \"\\\"-1\\\"\" \"ERROR\" \"ERROR\" \"-0.41614684\" \"NIL\" \"NIL\" \"ERROR\" \"NIL\"
\"(1.00000000 2.00000000 )\" \"-0.14888995\" \"\\\"CAR\\\"\" \"T\" \"65536\" \"ERROR\" \"10000000000.00000\" \"NIL\" \"\\\"#0X10\\\"\" \"ERROR\" \"(0 1 2 )\"
\"8.06225775\" \"\\\"\\\"\" \"\\\"0X10\\\"\" \"\\\"(B A C A)\\\"\" \"ERROR\" \"ERROR\" \"(A B C )\" \"ERROR\" \"4.61168601E+18\" \"\\\"A\\\"\"
\"((A . 1) (B . 2) (A . 3) )\" \"NIL\" \"NIL\" \"10\" \"T\" \"(1 . 2)\" \"(1.00000000 2.00000000 3.00000000 )\" \"NIL\" \"T\"
\"(2.00000000 3.00000000 )\" \"ERROR\" \"1\" \"0.78539816\" \"3\" \"NIL\" nil \"\\\"-2147483648.0000\\\"\" \"1.57079633\" \"ERROR\" \"ERROR\"
\"-1.00000000\" \"\\\"-3N45DE\\\"\" \"NIL\" \"ERROR\" \"\\\"~A*@@@\\\\T X\\\\N\\\"\" \"\\\"3.0000\\\"\" \"ERROR\" \"ERROR\" \"(3 1 2 1 )\" \"ERROR\" \"ERROR\" \"ERROR\"
\"T\" \"66\" \"T\" \"65412.54400000\" \"3\" \"NIL\" \"ERROR\" \"ERROR\" \"T\" \"\\\"(1( (3)\\\"\" \"0\" \"NIL\" \"(\\\"1.5\\\" 1 2 3 )\" \"ERROR\" \"-7\" \"0\" \"LIST\"
\"NIL\" \"-249\" \"\\\"ABC12ABC\\\"\" \"(\\\"A,B,C\\\" . -2)\" \"-32767\" \"INFINITY\" \"NIL\" \"ERROR\" \"2.10000000\" \"ERROR\" \"-1\" \"\\\"#\\\"\" \"ERROR\"
\"\\\"O4.O\\\"\" \"NIL\" \"NIL\" \"ERROR\" \"NIL\" \"NIL\" \"0\" \"\\\"-\\\"\" \"ERROR\" \"NIL\" \"\\\"\\\"\" \"((65 1 ) (66 2 ) (67 3 ) )\" \"67\" \"2\" \"NIL\" \"256\"
\"ERROR\" \"~A*\" \"(255 . TYPE)\" \"255\" \"\\\"-3\\\"\" \"NIL\" \"(1 2.00000000 \\\"X\\\" Y NIL A B C )\" \"ERROR\" \"(NIL NIL NIL NIL )\" \"NIL\" \"64\"
\"NIL\" \"4\" \"ERROR\" \"NIL\" \"ERROR\" \"\\\"-7.0\\\"\" \"NIL\" \"ERROR\" \"NIL\" \"NIL\" \"NIL\" \"0.00000000\" \"ERROR\" \"3\" \"NIL\" \"0\" \"5\" \"NIL\"
\"\\\"3'-6\\\\\\\"\\\"\" \"0\" \"\\\"\\\"\" \"(-2125992697.102160 303052909.5730730 )\" \"(1 2 )\" \"1\" \"T\" \"NIL\" \"ABC\" \"ERROR\" \"NIL\" \"NIL\" \"\\\"\\\\007\\\"\"
\"NIL\" \"NIL\" \"(0.00000000 0.00000000 )\" \"-1\" \"T\" \"T\" \"ERROR\" \"NIL\" \"ERROR\" \"NIL\" \"NIL\" \"\\\"-0.5000\\\"\" \"\\\"0X10\\\"\" \"NIL\" \"3\" \"2\"
\"0.00000000\" \"(C )\" \"0.78539816\" \"7\" \"(1.50000000 . 1.00000000)\" \"\\\"\\\"\" \"40\" \"2\" \"NIL\" \"\\\"\\\"\" \"NIL\" \"ERROR\" \"2147483645.500000\"
\"(1.00000000 2.00000000 )\" \"32767\" \"NIL\" \"0.00000000\" \"46340.95000105\" \"ERROR\" \"ERROR\" \"\\\"FOO.LSP\\\"\" \"T\" \"ERROR\" \"(A T 1 . 2)\"
\"ERROR\" \"2\" \"(A \\\"A\\\" )\" \"NIL\" \"T\" \"2147483647\" \"-1.57076581\" \"\\\"@@@\\\"\" \"NIL\" \"REAL\" \"NIL\" \"0.99500417\" \"5\" \"T\" \"NIL\" \"ERROR\"
\"(3 1 2 1 )\" \"NIL\" \"0.00000000\" \"ERROR\" \"3.00000000\" \"ERROR\" \"NIL\" \"NIL\" \"1000.00000000\" \"\\\"\\\"\" \"ERROR\" \"NIL\" \"T\" \"\\\" 42 \\\"\"
\"NIL\" \"ERROR\" \"ERROR\" \"\\\"1E3\\\"\" \"-147.00000000\" \"-61.72800000\" \"17\" \"NIL\" \"\\\"1.0\\\"\" \"0\" \"210000000000.0000\" \"((NIL \\\"B\\\" ) )\"
\"(\\\"B\\\" \\\"A\\\" \\\"C\\\" \\\"A\\\" 1 2 3 )\" \"NIL\" \"NIL\" \"NIL\" \"3.50000000\" \"-1.57070045\" \"(\\\"B\\\" \\\"A\\\" \\\"C\\\" \\\"A\\\" 3 4 )\" \"NIL\" \"2\"
\"1.50000000\" \"NIL\" \"T\" \"ERROR\" \"\\\"1.5\\\"\" \"\\\"N45.E\\\"\" \"NIL\" \"\\\"\\\"\" \"7\" \"NIL\" \"1.50000000E+22\" \"((A 65 ) (B 66 ) (C 67 ) )\"
\"65536\" \"256.00000000\" \"-1\" \"T\" \"ERROR\" \"ERROR\" \"\\\"@@@\\\"\" \"NIL\" \"ERROR\" \"ERROR\" \"NIL\" \"ERROR\" \"-101\" \"ERROR\" \"0.22313016\" \"T\"
\"2147483647\" \"0.00000265\" \"NIL\" \"1.94591015\" \"0.00000000\" \"NIL\" \"\\\"32767\\\"\" \"18.00000000\" \"NIL\" \"10\" \"ERROR\" \"42.00000000\" \"T\"
\"NIL\" \"1000.00000000\" \"-65537\" \"2\" \"10000000000.00000\" \"ERROR\" \"46\" \"ERROR\" \"ERROR\" \"\\\"ABC1\\\"\" \"2147483647\" \"-1\"
\"((\\\"B\\\" \\\"A\\\" \\\"C\\\" \\\"A\\\" ) FOO 1 2 3 )\" \"T\" \"T\" \"\\\"1.0000E+02\\\"\" \"NIL\" \"T\" \"T\" \"\\\"ABC12\\\"\" \"NIL\" \"ERROR\" \"(9 32 120 10 )\"
\"ERROR\" \"NIL\" \"\\\"273G\\\"\" \"ERROR\" \"T\" \"T\" \"(1 . 2)\" \"ERROR\" \"NIL\" \"NIL\" \"NIL\" \"ERROR\" \"0.00000000\" \"-5.00000000E+19\" \"2.00000000\"
\"((A . 1) (B . 2) (A . 3) )\" \"-0.90000000\" \"NIL\" \"NIL\" \"-2147483641.000000\" \"((A B C ) 65536 3 1 2 1 )\" \"ERROR\" \"ERROR\" \"NIL\"
\"INFINITY\" \"0\" \"ERROR\" \"NIL\" \"T\" \"99\" \"ERROR\" \"\\\"A-C\\\"\" \"T\" \"\\\"0.000000R\\\"\" \"4\" \"(\\\"\\\\T X\\\\N\\\" 2 NIL )\" \"ERROR\" \"T\" \"NIL\" \"NIL\"
\"-11\" \"ERROR\" \"(NIL )\" \"T\" \"1.57079621\" \"ERROR\" \"0.10000000\" \"\\\"A\\\"\" \"ERROR\" \"ERROR\" \"NIL\" \"NIL\" \"ERROR\" \"\\\"\\\"\" \"0\" \"T\" \"NIL\"
\"T\" \"65\" \"NIL\" \"\\\"(1 2 3)~A*\\\"\" \"ERROR\" \"(\\\"B\\\" \\\"A\\\" \\\"C\\\" \\\"A\\\" )\" \"1.00000000E+20\" \"NIL\" \"(T . \\\"~A*\\\")\" nil \"T\" \"ERROR\"
\"(49 50 )\" \"ERROR\" \"\\\"\\\"\" \"ERROR\" \"11.09035489\" \"ERROR\" \"ERROR\" \"ERROR\" \"\\\" 42 \\\"\" \"\\\"\\\\002\\\"\" \"NIL\" \"NIL\" \"NIL\" \"-23.02585093\"
\"\\\"1.5@@@\\\"\" \"ERROR\" \"0\" \"255.00000000\" \"-2\" \"(\\\"#\\\" . 0.00000000)\" \"ERROR\" \"ERROR\" \"ERROR\" \"ERROR\"
\"(1 2 \\\"B\\\" \\\"A\\\" \\\"C\\\" \\\"A\\\" )\" \"4.14159000\" \"(32 52 50 32 )\" \"NIL\" \"ERROR\" \"-32768\" \"ERROR\" \"NIL\" \"4\" \"(TYPE TYPE )\" \"0\" \"NIL\"
\"\\\"@@@\\\"\" \"NIL\" \"ERROR\" \"\\\"1'-6\\\\\\\"HELLO WORLD*B*\\\"\" \"\\\"ABC\\\"\" \"5\" \"T\" \"NIL\" \"1\" \"\\\"1\\\"\" \"T\" \"\\\"\\\\001\\\"\" \"3\" \"NIL\" \"T\" \"11\" \"4\"
\"(1.00000000E+20 \\\"45D\\\" )\" \"ERROR\" \"ERROR\" \"2147483647\" \"6.23082543\" \"(1 2 3 )\" \"ERROR\" \"3.00000000\" \"NIL\" \"(66 67 68 )\"
\"1.84909599\" \"((A B C ) (1 2.00000000 \\\"X\\\" Y NIL ) 1.00000000 2.00000000 3.00000000 )\" \"ERROR\" \"10000000001.00000\" \"\\\"3\\\\\\\"\\\"\"
\"NIL\" \"NIL\" \"65\" nil \"ERROR\" \"(T . 0.10000000)\" \"3\" \"ERROR\" \"NIL\" \"ERROR\" \"NIL\" \"20\" \"NIL\" \"\\\"0.0000\\\"\" \"255\" \"ERROR\"
\"0.97353616\" \"ERROR\" \"ERROR\" \"ERROR\" \"T\" \"-0.46364761\" \"NIL\" \"(67 66 65 )\" \"T\" \"NIL\" \"ERROR\" \"NIL\" \"NIL\" \"NIL\" \"ERROR\" \"0\"
\"((1 2 . 3) \\\"1E3\\\" )\" \"1431655765.333333\" \"NIL\" \"ERROR\" \"((0 . \\\"LINE\\\") (8 . \\\"0\\\") 65 66 67 3 1 2 1 )\" \"ERROR\" \"ERROR\" \"2\"
\"ERROR\" \"ERROR\" \"ERROR\" \"T\" \"NIL\" \"\\\"(1 2 3)\\\"\" nil \"7\" \"32767\" \"(1 (2 (3 ) ) )\" \"\\\"2730'-7\\\\\\\"\\\"\" \"NIL\" \"98\"
\"-5368709120.000000\" \"1.50000000\" \"NIL\" \"ERROR\" \"ERROR\" \"\\\"-2.0000\\\"\" \"NIL\" \"\\\"\\\"\" \"T\" \"ERROR\" \"ERROR\" \"NIL\" \"ERROR\" \"NIL\" \"NIL\"
\"ERROR\" \"ERROR\" \"ERROR\" \"ERROR\" \"ERROR\" \"0.00000000\" \"(1 2 1 2 3 )\" \"NIL\" \"1.00000000\" \"ERROR\" \"ERROR\" \"T\" \"4\" \"\\\" 42 \\\"\" \"NIL\"
\"((A 0.00000000 ) (B 0.00000000 ) )\" \"ERROR\" \"ERROR\" \"NIL\" \"ERROR\" \"(1 (2 (3 ) ) )\" \"0.14112001\" \"ERROR\" \"1\" \"ERROR\"
\"\\\"(1 (2 (3)))\\\"\" \"(3 2 1 )\" \"ERROR\" \"NIL\" \"2560.00000000\" \"(A . 1)\" \"NIL\" \"65\" \"NIL\" \"NIL\" \"NIL\" \"\\\"2\\\"\" \"NIL\" \"0\" \"229369\"
\"-2688.00000000\" \"T\" \"\\\"ABC12\\\"\" \"ERROR\" \"NIL\" \"0\" \"100.00000000\" \"0\" \"NIL\"")))

(test order-of-sorting
  (let ((setup "(defun rf-p (rfp-x) (cond ((null rfp-x) \"nil\") ((= 'LIST (type rfp-x)) (rf-l rfp-x \"(\")) ((= 'ENAME (type rfp-x)) \"<ename>\") ((= 'VLA-OBJECT (type rfp-x)) (rf-v rfp-x))
  ((= 'variant (type rfp-x)) (strcat \"<v\" (itoa (vlax-variant-type rfp-x)) \" \" (rf-p (vlax-variant-value rfp-x)) \">\")) ((= 'safearray (type rfp-x)) (strcat \"<a \" (rf-p (vl-catch-all-apply 'vlax-safearray->list (cons rfp-x nil))) \">\"))
  ((vl-catch-all-error-p rfp-x) \"err\") ((= 'REAL (type rfp-x)) (rtos rfp-x 2 8)) (T (vl-prin1-to-string rfp-x))))
(defun rf-v (rfv-x / rfv-n) (setq rfv-n (vl-catch-all-apply 'vlax-get-property (list rfv-x 'ObjectName))) (if (vl-catch-all-error-p rfv-n) \"<vla>\" (strcat \"<\" rfv-n \">\")))
(defun rf-l (rfl-x rfl-s) (while (= 'LIST (type rfl-x)) (if rfl-x (setq rfl-s (strcat rfl-s (rf-p (car rfl-x)) \" \") rfl-x (cdr rfl-x)) (setq rfl-x 'rf-end))) (if (= rfl-x 'rf-end) (strcat rfl-s \")\") (if rfl-x (strcat rfl-s \". \" (rf-p rfl-x) \")\") (strcat rfl-s \")\"))))
(setvar \"CMDECHO\" 0) (setvar \"OSMODE\" 0) (setvar \"DIMZIN\" 0)

(defun rg-less (rgx rgy) (< rgx rgy))
")
        (calls "(vl-sort-i '(1 1 1) '<) (vl-sort '(1 1 1) '<) (vl-sort-i '(1 1 1) '>) (vl-sort '(1 1 1) '>) (vl-sort-i '(1 1 1) '<=)
(vl-sort '(1 1 1) '<=) (vl-sort-i '(1 1 1) '>=) (vl-sort '(1 1 1) '>=) (vl-sort-i '(1 1 1) '(lambda (rgx rgy) (< rgx rgy)))
(vl-sort '(1 1 1) '(lambda (rgx rgy) (< rgx rgy))) (vl-sort-i '(1 1 1) '(lambda (rgx rgy) (> rgx rgy)))
(vl-sort '(1 1 1) '(lambda (rgx rgy) (> rgx rgy))) (vl-sort-i '(1 1 1) '(lambda (rgx rgy) (<= rgx rgy)))
(vl-sort '(1 1 1) '(lambda (rgx rgy) (<= rgx rgy))) (vl-sort-i '(1 1 1) 'rg-less) (vl-sort '(1 1 1) 'rg-less)
(vl-sort-i '(1 1.0 1) '<) (vl-sort '(1 1.0 1) '<) (vl-sort-i '(1 1.0 1) '>) (vl-sort '(1 1.0 1) '>) (vl-sort-i '(1 1.0 1) '<=)
(vl-sort '(1 1.0 1) '<=) (vl-sort-i '(1 1.0 1) '>=) (vl-sort '(1 1.0 1) '>=)
(vl-sort-i '(1 1.0 1) '(lambda (rgx rgy) (< rgx rgy))) (vl-sort '(1 1.0 1) '(lambda (rgx rgy) (< rgx rgy)))
(vl-sort-i '(1 1.0 1) '(lambda (rgx rgy) (> rgx rgy))) (vl-sort '(1 1.0 1) '(lambda (rgx rgy) (> rgx rgy)))
(vl-sort-i '(1 1.0 1) '(lambda (rgx rgy) (<= rgx rgy))) (vl-sort '(1 1.0 1) '(lambda (rgx rgy) (<= rgx rgy)))
(vl-sort-i '(1 1.0 1) 'rg-less) (vl-sort '(1 1.0 1) 'rg-less) (vl-sort-i '(1.0 1 1.0) '<) (vl-sort '(1.0 1 1.0) '<)
(vl-sort-i '(1.0 1 1.0) '>) (vl-sort '(1.0 1 1.0) '>) (vl-sort-i '(1.0 1 1.0) '<=) (vl-sort '(1.0 1 1.0) '<=)
(vl-sort-i '(1.0 1 1.0) '>=) (vl-sort '(1.0 1 1.0) '>=) (vl-sort-i '(1.0 1 1.0) '(lambda (rgx rgy) (< rgx rgy)))
(vl-sort '(1.0 1 1.0) '(lambda (rgx rgy) (< rgx rgy))) (vl-sort-i '(1.0 1 1.0) '(lambda (rgx rgy) (> rgx rgy)))
(vl-sort '(1.0 1 1.0) '(lambda (rgx rgy) (> rgx rgy))) (vl-sort-i '(1.0 1 1.0) '(lambda (rgx rgy) (<= rgx rgy)))
(vl-sort '(1.0 1 1.0) '(lambda (rgx rgy) (<= rgx rgy))) (vl-sort-i '(1.0 1 1.0) 'rg-less) (vl-sort '(1.0 1 1.0) 'rg-less)
(vl-sort-i '(2 1.0 1 2.0) '<) (vl-sort '(2 1.0 1 2.0) '<) (vl-sort-i '(2 1.0 1 2.0) '>) (vl-sort '(2 1.0 1 2.0) '>)
(vl-sort-i '(2 1.0 1 2.0) '<=) (vl-sort '(2 1.0 1 2.0) '<=) (vl-sort-i '(2 1.0 1 2.0) '>=) (vl-sort '(2 1.0 1 2.0) '>=)
(vl-sort-i '(2 1.0 1 2.0) '(lambda (rgx rgy) (< rgx rgy))) (vl-sort '(2 1.0 1 2.0) '(lambda (rgx rgy) (< rgx rgy)))
(vl-sort-i '(2 1.0 1 2.0) '(lambda (rgx rgy) (> rgx rgy))) (vl-sort '(2 1.0 1 2.0) '(lambda (rgx rgy) (> rgx rgy)))
(vl-sort-i '(2 1.0 1 2.0) '(lambda (rgx rgy) (<= rgx rgy))) (vl-sort '(2 1.0 1 2.0) '(lambda (rgx rgy) (<= rgx rgy)))
(vl-sort-i '(2 1.0 1 2.0) 'rg-less) (vl-sort '(2 1.0 1 2.0) 'rg-less) (vl-sort-i '(1 2 1 2) '<) (vl-sort '(1 2 1 2) '<)
(vl-sort-i '(1 2 1 2) '>) (vl-sort '(1 2 1 2) '>) (vl-sort-i '(1 2 1 2) '<=) (vl-sort '(1 2 1 2) '<=) (vl-sort-i '(1 2 1 2) '>=)
(vl-sort '(1 2 1 2) '>=) (vl-sort-i '(1 2 1 2) '(lambda (rgx rgy) (< rgx rgy)))
(vl-sort '(1 2 1 2) '(lambda (rgx rgy) (< rgx rgy))) (vl-sort-i '(1 2 1 2) '(lambda (rgx rgy) (> rgx rgy)))
(vl-sort '(1 2 1 2) '(lambda (rgx rgy) (> rgx rgy))) (vl-sort-i '(1 2 1 2) '(lambda (rgx rgy) (<= rgx rgy)))
(vl-sort '(1 2 1 2) '(lambda (rgx rgy) (<= rgx rgy))) (vl-sort-i '(1 2 1 2) 'rg-less) (vl-sort '(1 2 1 2) 'rg-less)
(vl-sort-i '(2 2 1 1) '<) (vl-sort '(2 2 1 1) '<) (vl-sort-i '(2 2 1 1) '>) (vl-sort '(2 2 1 1) '>) (vl-sort-i '(2 2 1 1) '<=)
(vl-sort '(2 2 1 1) '<=) (vl-sort-i '(2 2 1 1) '>=) (vl-sort '(2 2 1 1) '>=)
(vl-sort-i '(2 2 1 1) '(lambda (rgx rgy) (< rgx rgy))) (vl-sort '(2 2 1 1) '(lambda (rgx rgy) (< rgx rgy)))
(vl-sort-i '(2 2 1 1) '(lambda (rgx rgy) (> rgx rgy))) (vl-sort '(2 2 1 1) '(lambda (rgx rgy) (> rgx rgy)))
(vl-sort-i '(2 2 1 1) '(lambda (rgx rgy) (<= rgx rgy))) (vl-sort '(2 2 1 1) '(lambda (rgx rgy) (<= rgx rgy)))
(vl-sort-i '(2 2 1 1) 'rg-less) (vl-sort '(2 2 1 1) 'rg-less) (vl-sort-i '(\"a\" \"a\" \"b\" \"a\") '<) (vl-sort '(\"a\" \"a\" \"b\" \"a\") '<)
(vl-sort-i '(\"a\" \"a\" \"b\" \"a\") '>) (vl-sort '(\"a\" \"a\" \"b\" \"a\") '>) (vl-sort-i '(\"a\" \"a\" \"b\" \"a\") '<=)
(vl-sort '(\"a\" \"a\" \"b\" \"a\") '<=) (vl-sort-i '(\"a\" \"a\" \"b\" \"a\") '>=) (vl-sort '(\"a\" \"a\" \"b\" \"a\") '>=)
(vl-sort-i '(\"a\" \"a\" \"b\" \"a\") '(lambda (rgx rgy) (< rgx rgy))) (vl-sort '(\"a\" \"a\" \"b\" \"a\") '(lambda (rgx rgy) (< rgx rgy)))
(vl-sort-i '(\"a\" \"a\" \"b\" \"a\") '(lambda (rgx rgy) (> rgx rgy))) (vl-sort '(\"a\" \"a\" \"b\" \"a\") '(lambda (rgx rgy) (> rgx rgy)))
(vl-sort-i '(\"a\" \"a\" \"b\" \"a\") '(lambda (rgx rgy) (<= rgx rgy))) (vl-sort '(\"a\" \"a\" \"b\" \"a\") '(lambda (rgx rgy) (<= rgx rgy)))
(vl-sort-i '(\"a\" \"a\" \"b\" \"a\") 'rg-less) (vl-sort '(\"a\" \"a\" \"b\" \"a\") 'rg-less) (vl-sort-i '(2.0 2.0 1) '<)
(vl-sort '(2.0 2.0 1) '<) (vl-sort-i '(2.0 2.0 1) '>) (vl-sort '(2.0 2.0 1) '>) (vl-sort-i '(2.0 2.0 1) '<=)
(vl-sort '(2.0 2.0 1) '<=) (vl-sort-i '(2.0 2.0 1) '>=) (vl-sort '(2.0 2.0 1) '>=)
(vl-sort-i '(2.0 2.0 1) '(lambda (rgx rgy) (< rgx rgy))) (vl-sort '(2.0 2.0 1) '(lambda (rgx rgy) (< rgx rgy)))
(vl-sort-i '(2.0 2.0 1) '(lambda (rgx rgy) (> rgx rgy))) (vl-sort '(2.0 2.0 1) '(lambda (rgx rgy) (> rgx rgy)))
(vl-sort-i '(2.0 2.0 1) '(lambda (rgx rgy) (<= rgx rgy))) (vl-sort '(2.0 2.0 1) '(lambda (rgx rgy) (<= rgx rgy)))
(vl-sort-i '(2.0 2.0 1) 'rg-less) (vl-sort '(2.0 2.0 1) 'rg-less)
(vl-sort-i '(9 4 11 5 11 11 10 8 0 7 3 10 0 2 1 5 7 3 6 8 1 9 3 0 11 3 6 4 2 6 2 1 2 9 9 7 2 2 0 0) '<)
(vl-sort '(9 4 11 5 11 11 10 8 0 7 3 10 0 2 1 5 7 3 6 8 1 9 3 0 11 3 6 4 2 6 2 1 2 9 9 7 2 2 0 0) '<)
(vl-sort-i '(9 4 11 5 11 11 10 8 0 7 3 10 0 2 1 5 7 3 6 8 1 9 3 0 11 3 6 4 2 6 2 1 2 9 9 7 2 2 0 0) '>)
(vl-sort '(9 4 11 5 11 11 10 8 0 7 3 10 0 2 1 5 7 3 6 8 1 9 3 0 11 3 6 4 2 6 2 1 2 9 9 7 2 2 0 0) '>)
(vl-sort-i '(9 4 11 5 11 11 10 8 0 7 3 10 0 2 1 5 7 3 6 8 1 9 3 0 11 3 6 4 2 6 2 1 2 9 9 7 2 2 0 0) '<=)
(vl-sort '(9 4 11 5 11 11 10 8 0 7 3 10 0 2 1 5 7 3 6 8 1 9 3 0 11 3 6 4 2 6 2 1 2 9 9 7 2 2 0 0) '<=)
(vl-sort-i '(9 4 11 5 11 11 10 8 0 7 3 10 0 2 1 5 7 3 6 8 1 9 3 0 11 3 6 4 2 6 2 1 2 9 9 7 2 2 0 0) '>=)
(vl-sort '(9 4 11 5 11 11 10 8 0 7 3 10 0 2 1 5 7 3 6 8 1 9 3 0 11 3 6 4 2 6 2 1 2 9 9 7 2 2 0 0) '>=)
(vl-sort-i '(9 4 11 5 11 11 10 8 0 7 3 10 0 2 1 5 7 3 6 8 1 9 3 0 11 3 6 4 2 6 2 1 2 9 9 7 2 2 0 0) '(lambda (rgx rgy) (< rgx rgy)))
(vl-sort '(9 4 11 5 11 11 10 8 0 7 3 10 0 2 1 5 7 3 6 8 1 9 3 0 11 3 6 4 2 6 2 1 2 9 9 7 2 2 0 0) '(lambda (rgx rgy) (< rgx rgy)))
(vl-sort-i '(9 4 11 5 11 11 10 8 0 7 3 10 0 2 1 5 7 3 6 8 1 9 3 0 11 3 6 4 2 6 2 1 2 9 9 7 2 2 0 0) '(lambda (rgx rgy) (> rgx rgy)))
(vl-sort '(9 4 11 5 11 11 10 8 0 7 3 10 0 2 1 5 7 3 6 8 1 9 3 0 11 3 6 4 2 6 2 1 2 9 9 7 2 2 0 0) '(lambda (rgx rgy) (> rgx rgy)))
(vl-sort-i '(9 4 11 5 11 11 10 8 0 7 3 10 0 2 1 5 7 3 6 8 1 9 3 0 11 3 6 4 2 6 2 1 2 9 9 7 2 2 0 0) '(lambda (rgx rgy) (<= rgx rgy)))
(vl-sort '(9 4 11 5 11 11 10 8 0 7 3 10 0 2 1 5 7 3 6 8 1 9 3 0 11 3 6 4 2 6 2 1 2 9 9 7 2 2 0 0) '(lambda (rgx rgy) (<= rgx rgy)))
(vl-sort-i '(9 4 11 5 11 11 10 8 0 7 3 10 0 2 1 5 7 3 6 8 1 9 3 0 11 3 6 4 2 6 2 1 2 9 9 7 2 2 0 0) 'rg-less)
(vl-sort '(9 4 11 5 11 11 10 8 0 7 3 10 0 2 1 5 7 3 6 8 1 9 3 0 11 3 6 4 2 6 2 1 2 9 9 7 2 2 0 0) 'rg-less)
(vl-sort-i '(9 4 11 5 11 11 10 8 0 7 3 10 0 2 1 5 7 3 6 8 1 9 3 0 11 3 6 4 2 6 2 1 2 9 9 7 2 2 0 0) '=)
(vl-sort '(9 4 11 5 11 11 10 8 0 7 3 10 0 2 1 5 7 3 6 8 1 9 3 0 11 3 6 4 2 6 2 1 2 9 9 7 2 2 0 0) '=)
(vl-sort-i '(9 4 11 5 11 11 10 8 0 7 3 10 0 2 1 5 7 3 6 8 1 9 3 0 11 3 6 4 2 6 2 1 2 9 9 7 2 2 0 0) '/=)
(vl-sort '(9 4 11 5 11 11 10 8 0 7 3 10 0 2 1 5 7 3 6 8 1 9 3 0 11 3 6 4 2 6 2 1 2 9 9 7 2 2 0 0) '/=)
(vl-sort-i '(9 4 11 5 11 11 10 8 0 7 3 10 0 2 1 5 7 3 6 8 1 9 3 0 11 3 6 4 2 6 2 1 2 9 9 7 2 2 0 0) '(lambda (rgx rgy) nil))
(vl-sort '(9 4 11 5 11 11 10 8 0 7 3 10 0 2 1 5 7 3 6 8 1 9 3 0 11 3 6 4 2 6 2 1 2 9 9 7 2 2 0 0) '(lambda (rgx rgy) nil))
(vl-sort-i '(9 4 11 5 11 11 10 8 0 7 3 10 0 2 1 5 7 3 6 8 1 9 3 0 11 3 6 4 2 6 2 1 2 9 9 7 2 2 0 0) '(lambda (rgx rgy) T))
(vl-sort '(9 4 11 5 11 11 10 8 0 7 3 10 0 2 1 5 7 3 6 8 1 9 3 0 11 3 6 4 2 6 2 1 2 9 9 7 2 2 0 0) '(lambda (rgx rgy) T))
(vl-sort-i '(3 3 2 2 4 5 3 8 3 2 3 6 4 0 5 6 2 2 4 1 5 4 0 5 1 4 5 4 7 5 2 7 7 2 0 4 0 5 6 0 8 6 5 6 0 7 0 2 3 1 3 7 5 8 5 8 4 7 1 5 4 0 6 1 3 5 8 5 2 5) '<)
(vl-sort '(3 3 2 2 4 5 3 8 3 2 3 6 4 0 5 6 2 2 4 1 5 4 0 5 1 4 5 4 7 5 2 7 7 2 0 4 0 5 6 0 8 6 5 6 0 7 0 2 3 1 3 7 5 8 5 8 4 7 1 5 4 0 6 1 3 5 8 5 2 5) '<)
(vl-sort-i '(3 3 2 2 4 5 3 8 3 2 3 6 4 0 5 6 2 2 4 1 5 4 0 5 1 4 5 4 7 5 2 7 7 2 0 4 0 5 6 0 8 6 5 6 0 7 0 2 3 1 3 7 5 8 5 8 4 7 1 5 4 0 6 1 3 5 8 5 2 5) '>)
(vl-sort '(3 3 2 2 4 5 3 8 3 2 3 6 4 0 5 6 2 2 4 1 5 4 0 5 1 4 5 4 7 5 2 7 7 2 0 4 0 5 6 0 8 6 5 6 0 7 0 2 3 1 3 7 5 8 5 8 4 7 1 5 4 0 6 1 3 5 8 5 2 5) '>)
(vl-sort-i '(3 3 2 2 4 5 3 8 3 2 3 6 4 0 5 6 2 2 4 1 5 4 0 5 1 4 5 4 7 5 2 7 7 2 0 4 0 5 6 0 8 6 5 6 0 7 0 2 3 1 3 7 5 8 5 8 4 7 1 5 4 0 6 1 3 5 8 5 2 5) '<=)
(vl-sort '(3 3 2 2 4 5 3 8 3 2 3 6 4 0 5 6 2 2 4 1 5 4 0 5 1 4 5 4 7 5 2 7 7 2 0 4 0 5 6 0 8 6 5 6 0 7 0 2 3 1 3 7 5 8 5 8 4 7 1 5 4 0 6 1 3 5 8 5 2 5) '<=)
(vl-sort-i '(3 3 2 2 4 5 3 8 3 2 3 6 4 0 5 6 2 2 4 1 5 4 0 5 1 4 5 4 7 5 2 7 7 2 0 4 0 5 6 0 8 6 5 6 0 7 0 2 3 1 3 7 5 8 5 8 4 7 1 5 4 0 6 1 3 5 8 5 2 5) '>=)
(vl-sort '(3 3 2 2 4 5 3 8 3 2 3 6 4 0 5 6 2 2 4 1 5 4 0 5 1 4 5 4 7 5 2 7 7 2 0 4 0 5 6 0 8 6 5 6 0 7 0 2 3 1 3 7 5 8 5 8 4 7 1 5 4 0 6 1 3 5 8 5 2 5) '>=)
(vl-sort-i '(3 3 2 2 4 5 3 8 3 2 3 6 4 0 5 6 2 2 4 1 5 4 0 5 1 4 5 4 7 5 2 7 7 2 0 4 0 5 6 0 8 6 5 6 0 7 0 2 3 1 3 7 5 8 5 8 4 7 1 5 4 0 6 1 3 5 8 5 2 5) '(lambda (rgx rgy) (< rgx rgy)))
(vl-sort '(3 3 2 2 4 5 3 8 3 2 3 6 4 0 5 6 2 2 4 1 5 4 0 5 1 4 5 4 7 5 2 7 7 2 0 4 0 5 6 0 8 6 5 6 0 7 0 2 3 1 3 7 5 8 5 8 4 7 1 5 4 0 6 1 3 5 8 5 2 5) '(lambda (rgx rgy) (< rgx rgy)))
(vl-sort-i '(3 3 2 2 4 5 3 8 3 2 3 6 4 0 5 6 2 2 4 1 5 4 0 5 1 4 5 4 7 5 2 7 7 2 0 4 0 5 6 0 8 6 5 6 0 7 0 2 3 1 3 7 5 8 5 8 4 7 1 5 4 0 6 1 3 5 8 5 2 5) '(lambda (rgx rgy) (> rgx rgy)))
(vl-sort '(3 3 2 2 4 5 3 8 3 2 3 6 4 0 5 6 2 2 4 1 5 4 0 5 1 4 5 4 7 5 2 7 7 2 0 4 0 5 6 0 8 6 5 6 0 7 0 2 3 1 3 7 5 8 5 8 4 7 1 5 4 0 6 1 3 5 8 5 2 5) '(lambda (rgx rgy) (> rgx rgy)))
(vl-sort-i '(3 3 2 2 4 5 3 8 3 2 3 6 4 0 5 6 2 2 4 1 5 4 0 5 1 4 5 4 7 5 2 7 7 2 0 4 0 5 6 0 8 6 5 6 0 7 0 2 3 1 3 7 5 8 5 8 4 7 1 5 4 0 6 1 3 5 8 5 2 5) '(lambda (rgx rgy) (<= rgx rgy)))
(vl-sort '(3 3 2 2 4 5 3 8 3 2 3 6 4 0 5 6 2 2 4 1 5 4 0 5 1 4 5 4 7 5 2 7 7 2 0 4 0 5 6 0 8 6 5 6 0 7 0 2 3 1 3 7 5 8 5 8 4 7 1 5 4 0 6 1 3 5 8 5 2 5) '(lambda (rgx rgy) (<= rgx rgy)))
(vl-sort-i '(3 3 2 2 4 5 3 8 3 2 3 6 4 0 5 6 2 2 4 1 5 4 0 5 1 4 5 4 7 5 2 7 7 2 0 4 0 5 6 0 8 6 5 6 0 7 0 2 3 1 3 7 5 8 5 8 4 7 1 5 4 0 6 1 3 5 8 5 2 5) 'rg-less)
(vl-sort '(3 3 2 2 4 5 3 8 3 2 3 6 4 0 5 6 2 2 4 1 5 4 0 5 1 4 5 4 7 5 2 7 7 2 0 4 0 5 6 0 8 6 5 6 0 7 0 2 3 1 3 7 5 8 5 8 4 7 1 5 4 0 6 1 3 5 8 5 2 5) 'rg-less)
(vl-sort-i '(3 3 2 2 4 5 3 8 3 2 3 6 4 0 5 6 2 2 4 1 5 4 0 5 1 4 5 4 7 5 2 7 7 2 0 4 0 5 6 0 8 6 5 6 0 7 0 2 3 1 3 7 5 8 5 8 4 7 1 5 4 0 6 1 3 5 8 5 2 5) '=)
(vl-sort '(3 3 2 2 4 5 3 8 3 2 3 6 4 0 5 6 2 2 4 1 5 4 0 5 1 4 5 4 7 5 2 7 7 2 0 4 0 5 6 0 8 6 5 6 0 7 0 2 3 1 3 7 5 8 5 8 4 7 1 5 4 0 6 1 3 5 8 5 2 5) '=)
(vl-sort-i '(3 3 2 2 4 5 3 8 3 2 3 6 4 0 5 6 2 2 4 1 5 4 0 5 1 4 5 4 7 5 2 7 7 2 0 4 0 5 6 0 8 6 5 6 0 7 0 2 3 1 3 7 5 8 5 8 4 7 1 5 4 0 6 1 3 5 8 5 2 5) '/=)
(vl-sort '(3 3 2 2 4 5 3 8 3 2 3 6 4 0 5 6 2 2 4 1 5 4 0 5 1 4 5 4 7 5 2 7 7 2 0 4 0 5 6 0 8 6 5 6 0 7 0 2 3 1 3 7 5 8 5 8 4 7 1 5 4 0 6 1 3 5 8 5 2 5) '/=)
(vl-sort-i '(3 3 2 2 4 5 3 8 3 2 3 6 4 0 5 6 2 2 4 1 5 4 0 5 1 4 5 4 7 5 2 7 7 2 0 4 0 5 6 0 8 6 5 6 0 7 0 2 3 1 3 7 5 8 5 8 4 7 1 5 4 0 6 1 3 5 8 5 2 5) '(lambda (rgx rgy) nil))
(vl-sort '(3 3 2 2 4 5 3 8 3 2 3 6 4 0 5 6 2 2 4 1 5 4 0 5 1 4 5 4 7 5 2 7 7 2 0 4 0 5 6 0 8 6 5 6 0 7 0 2 3 1 3 7 5 8 5 8 4 7 1 5 4 0 6 1 3 5 8 5 2 5) '(lambda (rgx rgy) nil))
(vl-sort-i '(3 3 2 2 4 5 3 8 3 2 3 6 4 0 5 6 2 2 4 1 5 4 0 5 1 4 5 4 7 5 2 7 7 2 0 4 0 5 6 0 8 6 5 6 0 7 0 2 3 1 3 7 5 8 5 8 4 7 1 5 4 0 6 1 3 5 8 5 2 5) '(lambda (rgx rgy) T))
(vl-sort '(3 3 2 2 4 5 3 8 3 2 3 6 4 0 5 6 2 2 4 1 5 4 0 5 1 4 5 4 7 5 2 7 7 2 0 4 0 5 6 0 8 6 5 6 0 7 0 2 3 1 3 7 5 8 5 8 4 7 1 5 4 0 6 1 3 5 8 5 2 5) '(lambda (rgx rgy) T))
(progn (setq rg-l nil) (vl-sort '(3 1 2) '(lambda (rgx rgy) (setq rg-l (cons (list rgx rgy) rg-l)) (< rgx rgy))) (reverse rg-l))
(progn (setq rg-l nil) (vl-sort-i '(3 1 2) '(lambda (rgx rgy) (setq rg-l (cons (list rgx rgy) rg-l)) (< rgx rgy))) (reverse rg-l))
(progn (setq rg-l nil) (vl-sort '(2 1 3 1) '(lambda (rgx rgy) (setq rg-l (cons (list rgx rgy) rg-l)) (< rgx rgy))) (reverse rg-l))
(progn (setq rg-l nil) (vl-sort-i '(2 1 3 1) '(lambda (rgx rgy) (setq rg-l (cons (list rgx rgy) rg-l)) (< rgx rgy))) (reverse rg-l))
(progn (setq rg-l nil) (vl-sort '(1 2 3 4) '(lambda (rgx rgy) (setq rg-l (cons (list rgx rgy) rg-l)) (< rgx rgy))) (reverse rg-l))
(progn (setq rg-l nil) (vl-sort-i '(1 2 3 4) '(lambda (rgx rgy) (setq rg-l (cons (list rgx rgy) rg-l)) (< rgx rgy))) (reverse rg-l))
(progn (setq rg-l nil) (vl-sort '(4 3 2 1) '(lambda (rgx rgy) (setq rg-l (cons (list rgx rgy) rg-l)) (< rgx rgy))) (reverse rg-l))
(progn (setq rg-l nil) (vl-sort-i '(4 3 2 1) '(lambda (rgx rgy) (setq rg-l (cons (list rgx rgy) rg-l)) (< rgx rgy))) (reverse rg-l))
(progn (setq rg-l nil) (vl-sort '(1 1) '(lambda (rgx rgy) (setq rg-l (cons (list rgx rgy) rg-l)) (< rgx rgy))) (reverse rg-l))
(progn (setq rg-l nil) (vl-sort-i '(1 1) '(lambda (rgx rgy) (setq rg-l (cons (list rgx rgy) rg-l)) (< rgx rgy))) (reverse rg-l))
(vl-sort '(1 . 2) '<) (vl-sort '(2 1 . 3) '<) (vl-sort-i '(1 . 2) '<) (vl-sort-i '(2 1 . 3) '<) (vl-sort-i nil '<)
(vl-sort-i '(1) 'rg-none) (vl-sort-i '(2 1) '\"<\") (vl-string->list (chr 353)) (ascii (chr 353)) (vl-string->list (chr 65633))
(ascii (chr 65633)) (vl-string->list (chr -159)) (ascii (chr -159)) (vl-string->list (chr 300)) (ascii (chr 300))
(vl-string->list (chr 257)) (ascii (chr 257)) (vl-string->list (chr 511)) (ascii (chr 511)) (vl-string->list (chr -255))
(ascii (chr -255)) (vl-string->list (chr 65535)) (ascii (chr 65535)) (vl-string->list (chr 65536)) (ascii (chr 65536))
(vl-string->list (chr 97)) (ascii (chr 97)) (vl-string->list (chr -32769)) (ascii (chr -32769))
(vl-string->list (chr 2147483647)) (ascii (chr 2147483647)) (vl-string->list (chr -2147483648)) (ascii (chr -2147483648))
(angtos 1.1e15 0 6) (angtos 1.1e15 1 6) (angtos 2e15 0 6) (angtos 2e15 1 6) (angtos 3e15 0 6) (angtos 3e15 1 6)
(angtos 4e15 0 6) (angtos 4e15 1 6) (angtos 5e15 0 6) (angtos 5e15 1 6) (angtos 6e15 0 6) (angtos 6e15 1 6) (angtos 6.2e15 0 6)
(angtos 6.2e15 1 6) (angtos 6.3e15 0 6) (angtos 6.3e15 1 6) (angtos 6.5e15 0 6) (angtos 6.5e15 1 6) (angtos 7e15 0 6)
(angtos 7e15 1 6) (angtos 7.1e15 0 6) (angtos 7.1e15 1 6) (angtos 8e15 0 6) (angtos 8e15 1 6) (angtos 9e15 0 6)
(angtos 9e15 1 6) (angtos -6e15 0 6) (angtos -6e15 1 6) (angtos -9e15 0 6) (angtos -9e15 1 6) (angtos 1.00001e10 0 6)
(angtos 1.00001e10 1 6) (angtos 12345678901.5 0 6) (angtos 12345678901.5 1 6) (mapcar '+ '(1 2) '(1 2 . 3))
(mapcar '+ '(1 2 3) '(1 2 . 3)) (mapcar '+ '(1 2 . 3) '(1 2)) (mapcar '+ '(1 2 . 3) '(1 2 3)) (mapcar '+ '(1 2 . 3) '(1 . 3))
(mapcar '+ '(1) '(1 2 . 3)) (mapcar '1+ '(1 2 . 3)) (mapcar 'list nil '(1 . 2)) (mapcar 'list '(1 . 2) nil)
(mapcar 'list '(1) 5) (mapcar 'list nil 5) (= \"\" (chr 0)) (= \"a\" (strcat \"a\" (chr 0))) (= \"a\" (strcat \"a\" (chr 0) \"b\"))
(equal \"a\" (strcat \"a\" (chr 0) \"b\")) (strlen (strcat \"a\" (chr 0) \"b\")) (< \"a\" (strcat \"a\" (chr 0) \"b\"))
(rtos (exp 100000.0) 1 0) (rtos (exp 100000.0) 1 1) (rtos (exp 100000.0) 1 3) (rtos (exp 100000.0) 1 8)
(rtos (exp 100000.0) 2 0) (rtos (exp 100000.0) 2 1) (rtos (exp 100000.0) 2 3) (rtos (exp 100000.0) 2 8)
(rtos (exp 100000.0) 3 0) (rtos (exp 100000.0) 3 1) (rtos (exp 100000.0) 3 3) (rtos (exp 100000.0) 3 8)
(rtos (exp 100000.0) 4 0) (rtos (exp 100000.0) 4 1) (rtos (exp 100000.0) 4 3) (rtos (exp 100000.0) 4 8)
(rtos (exp 100000.0) 5 0) (rtos (exp 100000.0) 5 1) (rtos (exp 100000.0) 5 3) (rtos (exp 100000.0) 5 8) (rtos 1e98 1 3)
(rtos -1e98 1 3) (rtos 9.99e98 1 3) (rtos -9.99e98 1 3) (rtos 1e99 1 3) (rtos -1e99 1 3) (rtos 1e100 1 3) (rtos -1e100 1 3)
(rtos 1e200 1 3) (rtos -1e200 1 3) (rtos 1e308 1 3) (rtos -1e308 1 3) (rtos 1e-98 1 3) (rtos -1e-98 1 3) (rtos 1e-99 1 3)
(rtos -1e-99 1 3) (rtos 1e-100 1 3) (rtos -1e-100 1 3) (rtos 1e-200 1 3) (rtos -1e-200 1 3) (rtos 1e-307 1 3) (rtos -1e-307 1 3)"))
    (%random-calls-give :autocad-2022 setup calls
                    "\"(2 1 0 )\" \"(1 )\" \"(2 1 0 )\" \"(1 )\" \"(0 1 2 )\" \"(1 )\" \"(0 1 2 )\" \"(1 )\" \"(2 1 0 )\" \"(1 )\" \"(2 1 0 )\" \"(1 )\" \"(0 1 2 )\" \"(1 )\"
\"(2 1 0 )\" \"(1 )\" \"(2 1 0 )\" \"(1 1.00000000 1 )\" \"(2 1 0 )\" \"(1 1.00000000 1 )\" \"(0 1 2 )\" \"(1 1.00000000 )\" \"(0 1 2 )\"
\"(1 1.00000000 )\" \"(2 1 0 )\" \"(1 1.00000000 1 )\" \"(2 1 0 )\" \"(1 1.00000000 1 )\" \"(0 1 2 )\" \"(1 1.00000000 )\" \"(2 1 0 )\"
\"(1 1.00000000 1 )\" \"(2 1 0 )\" \"(1.00000000 1 1.00000000 )\" \"(2 1 0 )\" \"(1.00000000 1 1.00000000 )\" \"(0 1 2 )\"
\"(1.00000000 1 1.00000000 )\" \"(0 1 2 )\" \"(1.00000000 1 1.00000000 )\" \"(2 1 0 )\" \"(1.00000000 1 1.00000000 )\" \"(2 1 0 )\"
\"(1.00000000 1 1.00000000 )\" \"(0 1 2 )\" \"(1.00000000 1 1.00000000 )\" \"(2 1 0 )\" \"(1.00000000 1 1.00000000 )\" \"(2 1 3 0 )\"
\"(1.00000000 1 2 2.00000000 )\" \"(3 0 2 1 )\" \"(2 2.00000000 1.00000000 1 )\" \"(1 2 0 3 )\" \"(1 1.00000000 2.00000000 2 )\"
\"(0 3 1 2 )\" \"(2.00000000 2 1 1.00000000 )\" \"(2 1 3 0 )\" \"(1.00000000 1 2 2.00000000 )\" \"(3 0 2 1 )\"
\"(2 2.00000000 1.00000000 1 )\" \"(1 2 0 3 )\" \"(1 1.00000000 2.00000000 2 )\" \"(2 1 3 0 )\" \"(1.00000000 1 2 2.00000000 )\"
\"(2 0 3 1 )\" \"(1 2 )\" \"(3 1 2 0 )\" \"(2 1 )\" \"(0 2 1 3 )\" \"(1 2 )\" \"(1 3 0 2 )\" \"(2 1 )\" \"(2 0 3 1 )\" \"(1 2 )\" \"(3 1 2 0 )\"
\"(2 1 )\" \"(0 2 1 3 )\" \"(1 2 )\" \"(2 0 3 1 )\" \"(1 2 )\" \"(3 2 1 0 )\" \"(1 2 )\" \"(1 0 3 2 )\" \"(2 1 )\" \"(2 3 0 1 )\" \"(1 2 )\"
\"(0 1 2 3 )\" \"(2 1 )\" \"(3 2 1 0 )\" \"(1 2 )\" \"(1 0 3 2 )\" \"(2 1 )\" \"(2 3 0 1 )\" \"(1 2 )\" \"(3 2 1 0 )\" \"(1 2 )\" \"(3 1 0 2 )\"
\"(\\\"A\\\" \\\"A\\\" \\\"A\\\" \\\"B\\\" )\" \"(2 3 1 0 )\" \"(\\\"B\\\" \\\"A\\\" \\\"A\\\" \\\"A\\\" )\" \"(0 1 3 2 )\" \"(\\\"A\\\" \\\"A\\\" \\\"A\\\" \\\"B\\\" )\" \"(2 0 1 3 )\"
\"(\\\"B\\\" \\\"A\\\" \\\"A\\\" \\\"A\\\" )\" \"(3 1 0 2 )\" \"(\\\"A\\\" \\\"A\\\" \\\"A\\\" \\\"B\\\" )\" \"(2 3 1 0 )\" \"(\\\"B\\\" \\\"A\\\" \\\"A\\\" \\\"A\\\" )\" \"(0 1 3 2 )\"
\"(\\\"A\\\" \\\"A\\\" \\\"A\\\" \\\"B\\\" )\" \"(3 1 0 2 )\" \"(\\\"A\\\" \\\"A\\\" \\\"A\\\" \\\"B\\\" )\" \"(2 1 0 )\" \"(1 2.00000000 2.00000000 )\" \"(1 0 2 )\"
\"(2.00000000 2.00000000 1 )\" \"(2 0 1 )\" \"(1 2.00000000 2.00000000 )\" \"(0 1 2 )\" \"(2.00000000 2.00000000 1 )\" \"(2 1 0 )\"
\"(1 2.00000000 2.00000000 )\" \"(1 0 2 )\" \"(2.00000000 2.00000000 1 )\" \"(2 0 1 )\" \"(1 2.00000000 2.00000000 )\" \"(2 1 0 )\"
\"(1 2.00000000 2.00000000 )\"
\"(39 38 23 12 8 31 20 14 37 36 32 30 28 13 25 22 17 10 27 1 15 3 29 26 18 35 16 9 19 7 34 33 21 0 11 6 24 5 4 2 )\"
\"(0 1 2 3 4 5 6 7 8 9 10 11 )\"
\"(24 5 4 2 11 6 34 33 21 0 19 7 35 16 9 29 26 18 15 3 27 1 25 22 17 10 37 36 32 30 28 13 31 20 14 39 38 23 12 8 )\"
\"(11 10 9 8 7 6 5 4 3 2 1 0 )\"
\"(8 12 23 38 39 14 20 31 13 28 30 32 36 37 10 17 22 25 1 27 3 15 18 26 29 9 16 35 7 19 0 21 33 34 6 11 2 4 5 24 )\"
\"(0 1 2 3 4 5 6 7 8 9 10 11 )\"
\"(2 4 5 24 6 11 0 21 33 34 7 19 9 16 35 18 26 29 3 15 1 27 10 17 22 25 13 28 30 32 36 37 14 20 31 8 12 23 38 39 )\"
\"(11 10 9 8 7 6 5 4 3 2 1 0 )\"
\"(39 38 23 12 8 31 20 14 37 36 32 30 28 13 25 22 17 10 27 1 15 3 29 26 18 35 16 9 19 7 34 33 21 0 11 6 24 5 4 2 )\"
\"(0 1 2 3 4 5 6 7 8 9 10 11 )\"
\"(24 5 4 2 11 6 34 33 21 0 19 7 35 16 9 29 26 18 15 3 27 1 25 22 17 10 37 36 32 30 28 13 31 20 14 39 38 23 12 8 )\"
\"(11 10 9 8 7 6 5 4 3 2 1 0 )\"
\"(8 12 23 38 39 14 20 31 13 28 30 32 36 37 10 17 22 25 1 27 3 15 18 26 29 9 16 35 7 19 0 21 33 34 6 11 2 4 5 24 )\"
\"(0 1 2 3 4 5 6 7 8 9 10 11 )\"
\"(39 38 23 12 8 31 20 14 37 36 32 30 28 13 25 22 17 10 27 1 15 3 29 26 18 35 16 9 19 7 34 33 21 0 11 6 24 5 4 2 )\"
\"(0 1 2 3 4 5 6 7 8 9 10 11 )\"
\"(38 39 36 37 35 33 34 32 31 30 29 28 27 26 25 24 23 22 21 20 19 18 17 9 16 15 14 13 8 12 11 10 7 6 2 4 5 3 1 0 )\"
\"(4 5 11 10 8 0 7 3 10 0 2 1 5 7 3 6 8 9 0 11 3 6 4 2 6 1 2 9 7 2 0 )\"
\"(0 1 5 2 3 4 6 7 8 9 10 11 12 13 20 14 15 16 17 18 19 21 25 22 23 24 26 27 32 30 28 29 31 34 33 35 37 36 39 38 )\"
\"(0 2 7 9 2 1 2 6 2 4 3 11 0 3 9 1 8 6 3 7 5 1 2 0 10 3 8 10 11 5 4 9 )\"
\"(39 38 37 36 35 34 33 32 31 30 29 28 27 26 25 24 23 22 21 20 19 18 17 16 15 14 13 12 11 10 9 8 7 6 5 4 3 2 1 0 )\"
\"(4 5 11 10 8 0 7 3 10 0 2 1 5 7 3 6 8 9 0 11 3 6 4 2 6 1 2 9 7 2 0 )\"
\"(0 1 2 3 4 5 6 7 8 9 10 11 12 13 14 15 16 17 18 19 20 21 22 23 24 25 26 27 28 29 30 31 32 33 34 35 36 37 38 39 )\"
\"(0 2 7 9 2 1 2 6 2 4 3 11 0 3 9 1 8 6 3 7 5 1 2 0 10 3 8 10 11 5 4 9 )\"
\"(61 46 44 39 36 34 22 13 63 58 49 24 19 68 47 33 30 17 16 9 3 2 64 50 48 10 8 6 1 0 60 56 35 27 25 21 18 12 4 69 67 65 59 54 52 42 37 29 26 23 20 14 5 62 43 41 38 15 11 57 51 45 32 31 28 66 55 53 40 7 )\"
\"(0 1 2 3 4 5 6 7 8 )\"
\"(66 55 53 40 7 57 51 45 32 31 28 62 43 41 38 15 11 69 67 65 59 54 52 42 37 29 26 23 20 14 5 60 56 35 27 25 21 18 12 4 64 50 48 10 8 6 1 0 68 47 33 30 17 16 9 3 2 63 58 49 24 19 61 46 44 39 36 34 22 13 )\"
\"(8 7 6 5 4 3 2 1 0 )\"
\"(13 22 34 36 39 44 46 61 19 24 49 58 63 2 3 9 16 17 30 33 47 68 0 1 6 8 10 48 50 64 4 12 18 21 25 27 35 56 60 5 14 20 23 26 29 37 42 52 54 59 65 67 69 11 15 38 41 43 62 28 31 32 45 51 57 7 40 53 55 66 )\"
\"(0 1 2 3 4 5 6 7 8 )\"
\"(7 40 53 55 66 28 31 32 45 51 57 11 15 38 41 43 62 5 14 20 23 26 29 37 42 52 54 59 65 67 69 4 12 18 21 25 27 35 56 60 0 1 6 8 10 48 50 64 2 3 9 16 17 30 33 47 68 19 24 49 58 63 13 22 34 36 39 44 46 61 )\"
\"(8 7 6 5 4 3 2 1 0 )\"
\"(61 46 44 39 36 34 22 13 63 58 49 24 19 68 47 33 30 17 16 9 3 2 64 50 48 10 8 6 1 0 60 56 35 27 25 21 18 12 4 69 67 65 59 54 52 42 37 29 26 23 20 14 5 62 43 41 38 15 11 57 51 45 32 31 28 66 55 53 40 7 )\"
\"(0 1 2 3 4 5 6 7 8 )\"
\"(66 55 53 40 7 57 51 45 32 31 28 62 43 41 38 15 11 69 67 65 59 54 52 42 37 29 26 23 20 14 5 60 56 35 27 25 21 18 12 4 64 50 48 10 8 6 1 0 68 47 33 30 17 16 9 3 2 63 58 49 24 19 61 46 44 39 36 34 22 13 )\"
\"(8 7 6 5 4 3 2 1 0 )\"
\"(13 22 34 36 39 44 46 61 19 24 49 58 63 2 3 9 16 17 30 33 47 68 0 1 6 8 10 48 50 64 4 12 18 21 25 27 35 56 60 5 14 20 23 26 29 37 42 52 54 59 65 67 69 11 15 38 41 43 62 28 31 32 45 51 57 7 40 53 55 66 )\"
\"(0 1 2 3 4 5 6 7 8 )\"
\"(61 46 44 39 36 34 22 13 63 58 49 24 19 68 47 33 30 17 16 9 3 2 64 50 48 10 8 6 1 0 60 56 35 27 25 21 18 12 4 69 67 65 59 54 52 42 37 29 26 23 20 14 5 62 43 41 38 15 11 57 51 45 32 31 28 66 55 53 40 7 )\"
\"(0 1 2 3 4 5 6 7 8 )\"
\"(52 65 67 69 68 66 64 63 62 34 61 60 59 58 51 57 56 55 54 53 48 50 49 16 17 30 33 47 46 31 32 45 44 41 43 26 29 42 40 39 38 37 36 35 28 25 27 24 23 22 21 20 19 18 15 14 13 12 11 6 8 10 9 7 5 4 2 3 0 1 )\"
\"(3 5 3 8 3 6 0 5 6 2 1 0 1 5 7 5 2 7 2 0 4 5 0 5 6 0 7 0 2 3 1 3 7 8 5 8 4 7 1 5 4 0 6 1 3 8 5 2 5 )\"
\"(1 0 9 3 2 35 27 21 18 4 5 10 6 7 8 11 12 46 44 36 13 37 14 38 15 17 16 19 23 20 39 22 24 25 26 32 31 28 29 33 30 34 55 53 40 41 54 42 43 45 47 48 49 50 51 52 56 57 58 59 60 61 62 63 64 65 66 67 68 69 )\"
\"(5 2 8 5 3 1 6 0 4 5 1 7 4 8 5 3 1 2 0 7 6 5 6 8 0 5 0 4 2 5 7 4 5 1 5 0 4 1 4 2 6 5 0 4 3 2 3 8 3 5 4 2 3 )\"
\"(69 68 67 66 65 64 63 62 61 60 59 58 57 56 55 54 53 52 51 50 49 48 47 46 45 44 43 42 41 40 39 38 37 36 35 34 33 32 31 30 29 28 27 26 25 24 23 22 21 20 19 18 17 16 15 14 13 12 11 10 9 8 7 6 5 4 3 2 1 0 )\"
\"(3 5 3 8 3 6 0 5 6 2 1 0 1 5 7 5 2 7 2 0 4 5 0 5 6 0 7 0 2 3 1 3 7 8 5 8 4 7 1 5 4 0 6 1 3 8 5 2 5 )\"
\"(0 1 2 3 4 5 6 7 8 9 10 11 12 13 14 15 16 17 18 19 20 21 22 23 24 25 26 27 28 29 30 31 32 33 34 35 36 37 38 39 40 41 42 43 44 45 46 47 48 49 50 51 52 53 54 55 56 57 58 59 60 61 62 63 64 65 66 67 68 69 )\"
\"(5 2 8 5 3 1 6 0 4 5 1 7 4 8 5 3 1 2 0 7 6 5 6 8 0 5 0 4 2 5 7 4 5 1 5 0 4 1 4 2 6 5 0 4 3 2 3 8 3 5 4 2 3 )\"
\"((2 1 ) (1 3 ) (2 3 ) )\" \"((3 1 ) (1 2 ) (3 2 ) )\" \"((1 2 ) (1 3 ) (1 2 ) (3 2 ) )\" \"((3 1 ) (2 1 ) (1 1 ) (1 3 ) (2 3 ) )\"
\"((2 1 ) (4 3 ) (3 1 ) (3 2 ) )\" \"((3 4 ) (1 2 ) (1 3 ) (2 3 ) )\" \"((3 4 ) (1 2 ) (1 3 ) (2 3 ) )\"
\"((2 1 ) (4 3 ) (3 1 ) (3 2 ) )\" \"NIL\" \"((1 1 ) )\" \"ERROR\" \"ERROR\" \"ERROR\" \"ERROR\" \"NIL\" \"ERROR\" \"ERROR\" nil nil nil nil nil nil
nil nil nil nil nil nil nil nil nil nil nil nil \"(97 )\" \"97\" nil nil nil nil nil nil \"\\\"315.000000\\\"\" \"\\\"315D0'0.00\\\\\\\"\\\"\"
\"\\\"247.500000\\\"\" \"\\\"247D30'0.00\\\\\\\"\\\"\" \"\\\"0.000000\\\"\" \"\\\"0D0'0.00\\\\\\\"\\\"\" \"\\\"135.000000\\\"\" \"\\\"135D0'0.00\\\\\\\"\\\"\" \"\\\"270.000000\\\"\"
\"\\\"270D0'0.00\\\\\\\"\\\"\" \"\\\"0.000000\\\"\" \"\\\"0D0'0.00\\\\\\\"\\\"\" \"\\\"45.000000\\\"\" \"\\\"45D0'0.00\\\\\\\"\\\"\" \"\\\"225.000000\\\"\" \"\\\"225D0'0.00\\\\\\\"\\\"\"
\"\\\"270.000000\\\"\" \"\\\"270D0'0.00\\\\\\\"\\\"\" \"\\\"135.000000\\\"\" \"\\\"135D0'0.00\\\\\\\"\\\"\" \"\\\"0.000000\\\"\" \"\\\"0D0'0.00\\\\\\\"\\\"\" \"\\\"270.000000\\\"\"
\"\\\"270D0'0.00\\\\\\\"\\\"\" \"\\\"0.000000\\\"\" \"\\\"0D0'0.00\\\\\\\"\\\"\" \"\\\"0.000000\\\"\" \"\\\"0D0'0.00\\\\\\\"\\\"\" \"\\\"0.000000\\\"\" \"\\\"0D0'0.00\\\\\\\"\\\"\"
\"\\\"148.774538\\\"\" \"\\\"148D46'28.34\\\\\\\"\\\"\" \"\\\"359.656420\\\"\" \"\\\"359D39'23.11\\\\\\\"\\\"\" \"(2 4 )\" \"ERROR\" \"ERROR\" \"ERROR\" \"ERROR\" \"(2 )\"
\"ERROR\" \"NIL\" \"NIL\" \"ERROR\" \"NIL\" \"T\" \"T\" \"NIL\" \"NIL\" \"2\" \"T\" \"\\\"0E+99\\\"\" \"\\\"0.0E+99\\\"\" \"\\\"0.000E+99\\\"\" \"\\\"0.00000000E+99\\\"\"
\"\\\"0E+99\\\"\" \"\\\"0.0E+99\\\"\" \"\\\"0.000E+99\\\"\" \"\\\"0.00000000E+99\\\"\" \"\\\"0E+99\\\"\" \"\\\"0.0E+99\\\"\" \"\\\"0.000E+99\\\"\" \"\\\"0.00000000E+99\\\"\"
\"\\\"0E+99\\\"\" \"\\\"0.0E+99\\\"\" \"\\\"0.000E+99\\\"\" \"\\\"0.00000000E+99\\\"\" \"\\\"0E+99\\\"\" \"\\\"0.0E+99\\\"\" \"\\\"0.000E+99\\\"\" \"\\\"0.00000000E+99\\\"\"
\"\\\"1.000E+98\\\"\" \"\\\"-1.000E+98\\\"\" \"\\\"9.990E+98\\\"\" \"\\\"-9.990E+98\\\"\" \"\\\"1.000E+99\\\"\" \"\\\"-1.000E+99\\\"\" \"\\\"1.000E+99\\\"\"
\"\\\"-1.000E+99\\\"\" \"\\\"1.000E+99\\\"\" \"\\\"-1.000E+99\\\"\" \"\\\"1.000E+99\\\"\" \"\\\"-1.000E+99\\\"\" \"\\\"1.000E-98\\\"\" \"\\\"-1.000E-98\\\"\"
\"\\\"1.000E-99\\\"\" \"\\\"-1.000E-99\\\"\" \"\\\"1.000E-99\\\"\" \"\\\"-1.000E-99\\\"\" \"\\\"1.000E-99\\\"\" \"\\\"-1.000E-99\\\"\" \"\\\"1.000E-99\\\"\"
\"\\\"-1.000E-99\\\"\"")
    (%random-calls-give :bricscad-v25 setup calls
                    "\"(2 1 0 )\" \"(1 )\" \"(2 1 0 )\" \"(1 )\" \"(2 1 0 )\" \"(1 )\" \"(2 1 0 )\" \"(1 )\" \"(2 1 0 )\" \"(1 )\" \"(2 1 0 )\" \"(1 )\" \"(2 1 0 )\" \"(1 )\"
\"(2 1 0 )\" \"(1 )\" \"(2 1 0 )\" \"(1 1.00000000 1 )\" \"(2 1 0 )\" \"(1 1.00000000 1 )\" \"(2 1 0 )\" \"(1 1.00000000 1 )\" \"(2 1 0 )\"
\"(1 1.00000000 1 )\" \"(2 1 0 )\" \"(1 1.00000000 1 )\" \"(2 1 0 )\" \"(1 1.00000000 1 )\" \"(2 1 0 )\" \"(1 1.00000000 1 )\" \"(2 1 0 )\"
\"(1 1.00000000 1 )\" \"(2 1 0 )\" \"(1.00000000 1 1.00000000 )\" \"(2 1 0 )\" \"(1.00000000 1 1.00000000 )\" \"(2 1 0 )\"
\"(1.00000000 1 1.00000000 )\" \"(2 1 0 )\" \"(1.00000000 1 1.00000000 )\" \"(2 1 0 )\" \"(1.00000000 1 1.00000000 )\" \"(2 1 0 )\"
\"(1.00000000 1 1.00000000 )\" \"(2 1 0 )\" \"(1.00000000 1 1.00000000 )\" \"(2 1 0 )\" \"(1.00000000 1 1.00000000 )\" \"(2 1 3 0 )\"
\"(1.00000000 1 2 2.00000000 )\" \"(3 0 2 1 )\" \"(2 2.00000000 1.00000000 1 )\" \"(2 1 3 0 )\" \"(1 1.00000000 2.00000000 2 )\"
\"(3 0 2 1 )\" \"(2.00000000 2 1 1.00000000 )\" \"(2 1 3 0 )\" \"(1.00000000 1 2 2.00000000 )\" \"(3 0 2 1 )\"
\"(2 2.00000000 1.00000000 1 )\" \"(2 1 3 0 )\" \"(1 1.00000000 2.00000000 2 )\" \"(2 1 3 0 )\" \"(1.00000000 1 2 2.00000000 )\"
\"(2 0 3 1 )\" \"(1 2 )\" \"(3 1 2 0 )\" \"(2 1 )\" \"(2 0 3 1 )\" \"(1 2 )\" \"(3 1 2 0 )\" \"(2 1 )\" \"(2 0 3 1 )\" \"(1 2 )\" \"(3 1 2 0 )\"
\"(2 1 )\" \"(2 0 3 1 )\" \"(1 2 )\" \"(2 0 3 1 )\" \"(1 2 )\" \"(3 2 1 0 )\" \"(1 2 )\" \"(1 0 3 2 )\" \"(2 1 )\" \"(3 2 1 0 )\" \"(1 2 )\"
\"(1 0 3 2 )\" \"(2 1 )\" \"(3 2 1 0 )\" \"(1 2 )\" \"(1 0 3 2 )\" \"(2 1 )\" \"(3 2 1 0 )\" \"(1 2 )\" \"(3 2 1 0 )\" \"(1 2 )\" \"(3 1 0 2 )\"
\"(\\\"A\\\" \\\"A\\\" \\\"A\\\" \\\"B\\\" )\" \"(2 3 1 0 )\" \"(\\\"B\\\" \\\"A\\\" \\\"A\\\" \\\"A\\\" )\" \"(3 1 0 2 )\" \"(\\\"A\\\" \\\"A\\\" \\\"A\\\" \\\"B\\\" )\" \"(2 3 1 0 )\"
\"(\\\"B\\\" \\\"A\\\" \\\"A\\\" \\\"A\\\" )\" \"(3 1 0 2 )\" \"(\\\"A\\\" \\\"A\\\" \\\"A\\\" \\\"B\\\" )\" \"(2 3 1 0 )\" \"(\\\"B\\\" \\\"A\\\" \\\"A\\\" \\\"A\\\" )\" \"(3 1 0 2 )\"
\"(\\\"A\\\" \\\"A\\\" \\\"A\\\" \\\"B\\\" )\" \"(3 1 0 2 )\" \"(\\\"A\\\" \\\"A\\\" \\\"A\\\" \\\"B\\\" )\" \"(2 1 0 )\" \"(1 2.00000000 2.00000000 )\" \"(1 0 2 )\"
\"(2.00000000 2.00000000 1 )\" \"(2 1 0 )\" \"(1 2.00000000 2.00000000 )\" \"(1 0 2 )\" \"(2.00000000 2.00000000 1 )\" \"(2 1 0 )\"
\"(1 2.00000000 2.00000000 )\" \"(1 0 2 )\" \"(2.00000000 2.00000000 1 )\" \"(2 1 0 )\" \"(1 2.00000000 2.00000000 )\" \"(2 1 0 )\"
\"(1 2.00000000 2.00000000 )\"
\"(39 38 23 12 8 31 20 14 37 36 32 30 28 13 25 22 17 10 27 1 15 3 29 26 18 35 16 9 19 7 34 33 21 0 11 6 24 5 4 2 )\"
\"(0 1 2 3 4 5 6 7 8 9 10 11 )\"
\"(24 5 4 2 11 6 34 33 21 0 19 7 35 16 9 29 26 18 15 3 27 1 25 22 17 10 37 36 32 30 28 13 31 20 14 39 38 23 12 8 )\"
\"(11 10 9 8 7 6 5 4 3 2 1 0 )\"
\"(39 38 23 12 8 31 20 14 37 36 32 30 28 13 25 22 17 10 27 1 15 3 29 26 18 35 16 9 19 7 34 33 21 0 11 6 24 5 4 2 )\"
\"(0 1 2 3 4 5 6 7 8 9 10 11 )\"
\"(24 5 4 2 11 6 34 33 21 0 19 7 35 16 9 29 26 18 15 3 27 1 25 22 17 10 37 36 32 30 28 13 31 20 14 39 38 23 12 8 )\"
\"(11 10 9 8 7 6 5 4 3 2 1 0 )\"
\"(39 38 23 12 8 31 20 14 37 36 32 30 28 13 25 22 17 10 27 1 15 3 29 26 18 35 16 9 19 7 34 33 21 0 11 6 24 5 4 2 )\"
\"(0 1 2 3 4 5 6 7 8 9 10 11 )\"
\"(24 5 4 2 11 6 34 33 21 0 19 7 35 16 9 29 26 18 15 3 27 1 25 22 17 10 37 36 32 30 28 13 31 20 14 39 38 23 12 8 )\"
\"(11 10 9 8 7 6 5 4 3 2 1 0 )\"
\"(39 38 23 12 8 31 20 14 37 36 32 30 28 13 25 22 17 10 27 1 15 3 29 26 18 35 16 9 19 7 34 33 21 0 11 6 24 5 4 2 )\"
\"(0 1 2 3 4 5 6 7 8 9 10 11 )\"
\"(39 38 23 12 8 31 20 14 37 36 32 30 28 13 25 22 17 10 27 1 15 3 29 26 18 35 16 9 19 7 34 33 21 0 11 6 24 5 4 2 )\"
\"(0 1 2 3 4 5 6 7 8 9 10 11 )\" nil nil nil nil nil
\"(9 4 11 5 11 10 8 0 7 3 10 0 2 1 5 7 3 6 8 1 9 3 0 11 3 6 4 2 6 2 1 2 9 7 2 0 )\"
\"(39 38 37 36 35 34 33 32 31 30 29 28 27 26 25 24 23 22 21 20 19 18 17 16 15 14 13 12 11 10 9 8 7 6 5 4 3 2 1 0 )\"
\"(0 2 7 9 2 1 2 6 2 4 6 3 11 0 3 9 1 8 6 3 7 5 1 2 0 10 3 7 0 8 10 11 5 11 4 9 )\"
\"(61 46 44 39 36 34 22 13 63 58 49 24 19 68 47 33 30 17 16 9 3 2 64 50 48 10 8 6 1 0 60 56 35 27 25 21 18 12 4 69 67 65 59 54 52 42 37 29 26 23 20 14 5 62 43 41 38 15 11 57 51 45 32 31 28 66 55 53 40 7 )\"
\"(0 1 2 3 4 5 6 7 8 )\"
\"(66 55 53 40 7 57 51 45 32 31 28 62 43 41 38 15 11 69 67 65 59 54 52 42 37 29 26 23 20 14 5 60 56 35 27 25 21 18 12 4 64 50 48 10 8 6 1 0 68 47 33 30 17 16 9 3 2 63 58 49 24 19 61 46 44 39 36 34 22 13 )\"
\"(8 7 6 5 4 3 2 1 0 )\"
\"(61 46 44 39 36 34 22 13 63 58 49 24 19 68 47 33 30 17 16 9 3 2 64 50 48 10 8 6 1 0 60 56 35 27 25 21 18 12 4 69 67 65 59 54 52 42 37 29 26 23 20 14 5 62 43 41 38 15 11 57 51 45 32 31 28 66 55 53 40 7 )\"
\"(0 1 2 3 4 5 6 7 8 )\"
\"(66 55 53 40 7 57 51 45 32 31 28 62 43 41 38 15 11 69 67 65 59 54 52 42 37 29 26 23 20 14 5 60 56 35 27 25 21 18 12 4 64 50 48 10 8 6 1 0 68 47 33 30 17 16 9 3 2 63 58 49 24 19 61 46 44 39 36 34 22 13 )\"
\"(8 7 6 5 4 3 2 1 0 )\"
\"(61 46 44 39 36 34 22 13 63 58 49 24 19 68 47 33 30 17 16 9 3 2 64 50 48 10 8 6 1 0 60 56 35 27 25 21 18 12 4 69 67 65 59 54 52 42 37 29 26 23 20 14 5 62 43 41 38 15 11 57 51 45 32 31 28 66 55 53 40 7 )\"
\"(0 1 2 3 4 5 6 7 8 )\"
\"(66 55 53 40 7 57 51 45 32 31 28 62 43 41 38 15 11 69 67 65 59 54 52 42 37 29 26 23 20 14 5 60 56 35 27 25 21 18 12 4 64 50 48 10 8 6 1 0 68 47 33 30 17 16 9 3 2 63 58 49 24 19 61 46 44 39 36 34 22 13 )\"
\"(8 7 6 5 4 3 2 1 0 )\"
\"(61 46 44 39 36 34 22 13 63 58 49 24 19 68 47 33 30 17 16 9 3 2 64 50 48 10 8 6 1 0 60 56 35 27 25 21 18 12 4 69 67 65 59 54 52 42 37 29 26 23 20 14 5 62 43 41 38 15 11 57 51 45 32 31 28 66 55 53 40 7 )\"
\"(0 1 2 3 4 5 6 7 8 )\"
\"(61 46 44 39 36 34 22 13 63 58 49 24 19 68 47 33 30 17 16 9 3 2 64 50 48 10 8 6 1 0 60 56 35 27 25 21 18 12 4 69 67 65 59 54 52 42 37 29 26 23 20 14 5 62 43 41 38 15 11 57 51 45 32 31 28 66 55 53 40 7 )\"
\"(0 1 2 3 4 5 6 7 8 )\" nil nil nil nil nil
\"(3 2 4 5 3 8 3 2 3 6 4 0 5 6 2 4 1 5 4 0 5 1 4 5 4 7 5 2 7 2 0 4 0 5 6 0 8 6 5 6 0 7 0 2 3 1 3 7 5 8 5 8 4 7 1 5 4 0 6 1 3 5 8 5 2 5 )\"
\"(69 68 67 66 65 64 63 62 61 60 59 58 57 56 55 54 53 52 51 50 49 48 47 46 45 44 43 42 41 40 39 38 37 36 35 34 33 32 31 30 29 28 27 26 25 24 23 22 21 20 19 18 17 16 15 14 13 12 11 10 9 8 7 6 5 4 3 2 1 0 )\"
\"(5 2 5 8 5 3 1 6 0 4 5 1 7 4 8 5 8 5 7 3 1 3 2 0 7 0 6 5 6 8 0 6 5 0 4 0 2 7 2 5 7 4 5 4 1 5 0 4 5 1 4 2 6 5 0 4 6 3 2 3 8 3 5 4 2 3 )\"
\"((1 3 ) (2 1 ) (2 3 ) (2 1 ) )\" nil \"((1 2 ) (3 1 ) (3 2 ) (1 1 ) (1 3 ) (1 2 ) (1 1 ) )\" nil
\"((2 1 ) (2 1 ) (3 1 ) (3 2 ) (4 1 ) (4 3 ) )\" nil \"((3 4 ) (2 3 ) (1 2 ) )\" nil \"((1 1 ) (1 1 ) )\" nil \"(1 . 2)\" \"(1 2 )\"
\"(0 )\" \"(1 0 )\" \"NIL\" \"ERROR\" \"ERROR\" nil nil nil nil nil nil nil nil nil nil nil nil nil nil nil nil nil nil \"(97 )\" \"97\" nil
nil nil nil nil nil \"\\\"315.421315\\\"\" \"\\\"315D25'16.73\\\\\\\"\\\"\" \"\\\"246.220572\\\"\" \"\\\"246D13'14.06\\\\\\\"\\\"\" \"\\\"9.330858\\\"\"
\"\\\"9D19'51.09\\\\\\\"\\\"\" \"\\\"132.441144\\\"\" \"\\\"132D26'28.12\\\\\\\"\\\"\" \"\\\"255.551430\\\"\" \"\\\"255D33'5.15\\\\\\\"\\\"\" \"\\\"18.661717\\\"\"
\"\\\"18D39'42.18\\\\\\\"\\\"\" \"\\\"43.283774\\\"\" \"\\\"43D17'1.59\\\\\\\"\\\"\" \"\\\"235.594802\\\"\" \"\\\"235D35'41.29\\\\\\\"\\\"\" \"\\\"260.216860\\\"\"
\"\\\"260D13'0.69\\\\\\\"\\\"\" \"\\\"141.772003\\\"\" \"\\\"141D46'19.21\\\\\\\"\\\"\" \"\\\"334.083031\\\"\" \"\\\"334D4'58.91\\\\\\\"\\\"\" \"\\\"264.882289\\\"\"
\"\\\"264D52'56.24\\\\\\\"\\\"\" \"\\\"27.992575\\\"\" \"\\\"27D59'33.27\\\\\\\"\\\"\" \"\\\"341.338283\\\"\" \"\\\"341D20'17.82\\\\\\\"\\\"\" \"\\\"332.007425\\\"\"
\"\\\"332D0'26.73\\\\\\\"\\\"\" \"\\\"148.774539\\\"\" \"\\\"148D46'28.34\\\\\\\"\\\"\" \"\\\"359.656380\\\"\" \"\\\"359D39'22.97\\\\\\\"\\\"\" \"(2 4 )\" \"(2 4 )\" \"(2 4 )\"
\"(2 4 )\" \"(2 )\" \"(2 )\" \"(2 3 )\" \"NIL\" \"NIL\" \"ERROR\" \"ERROR\" \"T\" \"T\" \"NIL\" \"NIL\" \"2\" \"T\" \"\\\"INFINITY\\\"\" \"\\\"INFINITY\\\"\"
\"\\\"INFINITY\\\"\" \"\\\"INFINITY\\\"\" \"\\\"INFINITY\\\"\" \"\\\"INFINITY\\\"\" \"\\\"INFINITY\\\"\" \"\\\"INFINITY\\\"\" \"\\\"INFINITY\\\"\" \"\\\"INFINITY\\\"\"
\"\\\"INFINITY\\\"\" \"\\\"INFINITY\\\"\" \"\\\"INFINITY\\\"\" \"\\\"INFINITY\\\"\" \"\\\"INFINITY\\\"\" \"\\\"INFINITY\\\"\" \"\\\"INFINITY\\\"\" \"\\\"INFINITY\\\"\"
\"\\\"INFINITY\\\"\" \"\\\"INFINITY\\\"\" \"\\\"1.000E+98\\\"\" \"\\\"-1.000E+98\\\"\" \"\\\"9.990E+98\\\"\" \"\\\"-9.990E+98\\\"\" \"\\\"1.000E+99\\\"\" \"\\\"-1.000E+99\\\"\"
\"\\\"1.000E+100\\\"\" \"\\\"-1.000E+100\\\"\" \"\\\"1.000E+200\\\"\" \"\\\"-1.000E+200\\\"\" \"\\\"1.000E+308\\\"\" \"\\\"-1.000E+308\\\"\" \"\\\"1.000E-98\\\"\"
\"\\\"-1.000E-98\\\"\" \"\\\"1.000E-99\\\"\" \"\\\"-1.000E-99\\\"\" \"\\\"1.000E-100\\\"\" \"\\\"-1.000E-100\\\"\" \"\\\"1.000E-200\\\"\" \"\\\"-1.000E-200\\\"\"
\"\\\"1.000E-307\\\"\" \"\\\"-1.000E-307\\\"\"")))
