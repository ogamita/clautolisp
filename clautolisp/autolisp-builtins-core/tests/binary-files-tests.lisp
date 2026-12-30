(in-package #:clautolisp.autolisp-builtins-core.tests)

(in-suite autolisp-builtins-core-suite)

;;;; The functions of BricsCAD for binary files, VLE-FILE->LIST, and functions of the environment, with the answers of AutoCAD 2022 and
;;;; BricsCAD V25, 2026-12-29: probe-binary-files.lsp and probe-lists-of-files-and-settings.lsp

(defun %binary-files-give (dialect setup calls answers)
  "CALLS one after the other, after SETUP, with the paths of two files in rv-p and rv-t; ANSWERS are their texts, nil where
clautolisp does not follow the product."
  (uiop:with-temporary-file (:pathname data :type "dat")
    (uiop:with-temporary-file (:pathname text :type "txt")
      (let ((got (%dialect-print
                  dialect
                  (format nil "(progn (vl-load-com) ~A (setq rv-p \"~A\" rv-t \"~A\")
(if rv-text (rv-text '(\"; first\" \"a line\" \"\" \"  ; blanks before\" \"b ; after\" \"#c\" \"\\t;tab\" \" last \")))
(setq rf-wrong nil rf-answers '(~A))
(foreach rf-x '(~A) (setq rf-1r (vl-catch-all-apply 'eval (list rf-x)) rf-1r (if (vl-catch-all-error-p rf-1r) \"ERROR\" (strcase (rf-p rf-1r))))
 (if (and (car rf-answers) (/= rf-1r (car rf-answers))) (setq rf-wrong (cons (list rf-x rf-1r (car rf-answers)) rf-wrong))) (setq rf-answers (cdr rf-answers)))
 rf-wrong)" setup (%lisp-path data) (%lisp-path text) answers calls))))
        (is (string-equal "nil" got) "~A: ~A" dialect got)))))

(test binary-files-of-bricscad
  (let ((setup "(entmake '((0 . \"LINE\") (8 . \"0\") (10 0.0 0.0 0.0) (11 3.0 4.0 0.0))) (setq rv-text nil rv-e (entlast) rv-s (ssget \"_X\") rv-o (vlax-ename->vla-object rv-e))
(defun rf-p (rfp-x) (cond ((null rfp-x) \"nil\") ((= 'LIST (type rfp-x)) (rf-l rfp-x \"(\")) ((= 'ENAME (type rfp-x)) \"<ename>\") ((= 'VLA-OBJECT (type rfp-x)) (rf-v rfp-x))
  ((= 'variant (type rfp-x)) (strcat \"<v\" (itoa (vlax-variant-type rfp-x)) \" \" (rf-p (vlax-variant-value rfp-x)) \">\")) ((= 'safearray (type rfp-x)) (strcat \"<a \" (rf-p (vl-catch-all-apply 'vlax-safearray->list (cons rfp-x nil))) \">\"))
  ((vl-catch-all-error-p rfp-x) \"err\") ((= 'REAL (type rfp-x)) (rtos rfp-x 2 8)) (T (vl-prin1-to-string rfp-x))))
(defun rf-v (rfv-x / rfv-n) (setq rfv-n (vl-catch-all-apply 'vlax-get-property (list rfv-x 'ObjectName))) (if (vl-catch-all-error-p rfv-n) \"<vla>\" (strcat \"<\" rfv-n \">\")))
(defun rf-l (rfl-x rfl-s) (while (= 'LIST (type rfl-x)) (if rfl-x (setq rfl-s (strcat rfl-s (rf-p (car rfl-x)) \" \") rfl-x (cdr rfl-x)) (setq rfl-x 'rf-end))) (if (= rfl-x 'rf-end) (strcat rfl-s \")\") (if rfl-x (strcat rfl-s \". \" (rf-p rfl-x) \")\") (strcat rfl-s \")\"))))
(setvar \"CMDECHO\" 0) (setvar \"OSMODE\" 0) (setvar \"DIMZIN\" 0)
(defun rv-w (rvw-f rvw-x / rvw-h rvw-r rvw-s) (setq rvw-h (open rv-p \"wb\") rvw-r (vl-catch-all-apply 'eval (list (list rvw-f 'rvw-h rvw-x)))) (close rvw-h) (setq rvw-s (vl-file-size rv-p)) (list (if (vl-catch-all-error-p rvw-r) \"error\" rvw-r) rvw-s (rv-b)))
(defun rv-b (/ rvb-h rvb-n rvb-l) (setq rvb-h (open rv-p \"rb\") rvb-n (vl-file-size rv-p)) (repeat (min 20 rvb-n) (setq rvb-l (cons (vl-catch-all-apply 'eval (list '(vle-read-uint8 rvb-h))) rvb-l))) (close rvb-h) (reverse rvb-l))
(defun rv-r (rvr-f rvr-l / rvr-h rvr-r rvr-o) (setq rvr-h (open rv-p \"wb\")) (foreach rvr-x rvr-l (vl-catch-all-apply 'eval (list (list 'vle-write-uint8 'rvr-h rvr-x)))) (close rvr-h) (setq rvr-h (open rv-p \"rb\"))
  (repeat 3 (setq rvr-r (vl-catch-all-apply 'eval (list (list rvr-f 'rvr-h))) rvr-o (cons (if (vl-catch-all-error-p rvr-r) \"error\" rvr-r) rvr-o))) (close rvr-h) (reverse rvr-o))
")
        (calls "(rv-w 'vle-write-int8 0) (rv-w 'vle-write-int8 1) (rv-w 'vle-write-int8 -1) (rv-w 'vle-write-int8 127)
(rv-w 'vle-write-int8 128) (rv-w 'vle-write-int8 255) (rv-w 'vle-write-int8 256) (rv-w 'vle-write-int8 -129)
(rv-w 'vle-write-int8 32768) (rv-w 'vle-write-int8 65535) (rv-w 'vle-write-int8 65536) (rv-w 'vle-write-int8 2147483647)
(rv-w 'vle-write-int8 -2147483648) (rv-w 'vle-write-int8 1.5) (rv-w 'vle-write-int8 300.7) (rv-w 'vle-write-int8 3e9)
(rv-w 'vle-write-int8 nil) (rv-w 'vle-write-int8 \"a\") (rv-w 'vle-write-uint8 0) (rv-w 'vle-write-uint8 1)
(rv-w 'vle-write-uint8 -1) (rv-w 'vle-write-uint8 127) (rv-w 'vle-write-uint8 128) (rv-w 'vle-write-uint8 255)
(rv-w 'vle-write-uint8 256) (rv-w 'vle-write-uint8 -129) (rv-w 'vle-write-uint8 32768) (rv-w 'vle-write-uint8 65535)
(rv-w 'vle-write-uint8 65536) (rv-w 'vle-write-uint8 2147483647) (rv-w 'vle-write-uint8 -2147483648) (rv-w 'vle-write-uint8 1.5)
(rv-w 'vle-write-uint8 300.7) (rv-w 'vle-write-uint8 3e9) (rv-w 'vle-write-uint8 nil) (rv-w 'vle-write-uint8 \"a\")
(rv-w 'vle-write-int16 0) (rv-w 'vle-write-int16 1) (rv-w 'vle-write-int16 -1) (rv-w 'vle-write-int16 127)
(rv-w 'vle-write-int16 128) (rv-w 'vle-write-int16 255) (rv-w 'vle-write-int16 256) (rv-w 'vle-write-int16 -129)
(rv-w 'vle-write-int16 32768) (rv-w 'vle-write-int16 65535) (rv-w 'vle-write-int16 65536) (rv-w 'vle-write-int16 2147483647)
(rv-w 'vle-write-int16 -2147483648) (rv-w 'vle-write-int16 1.5) (rv-w 'vle-write-int16 300.7) (rv-w 'vle-write-int16 3e9)
(rv-w 'vle-write-int16 nil) (rv-w 'vle-write-int16 \"a\") (rv-w 'vle-write-uint16 0) (rv-w 'vle-write-uint16 1)
(rv-w 'vle-write-uint16 -1) (rv-w 'vle-write-uint16 127) (rv-w 'vle-write-uint16 128) (rv-w 'vle-write-uint16 255)
(rv-w 'vle-write-uint16 256) (rv-w 'vle-write-uint16 -129) (rv-w 'vle-write-uint16 32768) (rv-w 'vle-write-uint16 65535)
(rv-w 'vle-write-uint16 65536) (rv-w 'vle-write-uint16 2147483647) (rv-w 'vle-write-uint16 -2147483648)
(rv-w 'vle-write-uint16 1.5) (rv-w 'vle-write-uint16 300.7) (rv-w 'vle-write-uint16 3e9) (rv-w 'vle-write-uint16 nil)
(rv-w 'vle-write-uint16 \"a\") (rv-w 'vle-write-int32 0) (rv-w 'vle-write-int32 1) (rv-w 'vle-write-int32 -1)
(rv-w 'vle-write-int32 127) (rv-w 'vle-write-int32 128) (rv-w 'vle-write-int32 255) (rv-w 'vle-write-int32 256)
(rv-w 'vle-write-int32 -129) (rv-w 'vle-write-int32 32768) (rv-w 'vle-write-int32 65535) (rv-w 'vle-write-int32 65536)
(rv-w 'vle-write-int32 2147483647) (rv-w 'vle-write-int32 -2147483648) (rv-w 'vle-write-int32 1.5) (rv-w 'vle-write-int32 300.7)
(rv-w 'vle-write-int32 3e9) (rv-w 'vle-write-int32 nil) (rv-w 'vle-write-int32 \"a\") (rv-w 'vle-write-uint32 0)
(rv-w 'vle-write-uint32 1) (rv-w 'vle-write-uint32 -1) (rv-w 'vle-write-uint32 127) (rv-w 'vle-write-uint32 128)
(rv-w 'vle-write-uint32 255) (rv-w 'vle-write-uint32 256) (rv-w 'vle-write-uint32 -129) (rv-w 'vle-write-uint32 32768)
(rv-w 'vle-write-uint32 65535) (rv-w 'vle-write-uint32 65536) (rv-w 'vle-write-uint32 2147483647)
(rv-w 'vle-write-uint32 -2147483648) (rv-w 'vle-write-uint32 1.5) (rv-w 'vle-write-uint32 300.7) (rv-w 'vle-write-uint32 3e9)
(rv-w 'vle-write-uint32 nil) (rv-w 'vle-write-uint32 \"a\") (rv-w 'vle-write-int64 0) (rv-w 'vle-write-int64 1)
(rv-w 'vle-write-int64 -1) (rv-w 'vle-write-int64 127) (rv-w 'vle-write-int64 128) (rv-w 'vle-write-int64 255)
(rv-w 'vle-write-int64 256) (rv-w 'vle-write-int64 -129) (rv-w 'vle-write-int64 32768) (rv-w 'vle-write-int64 65535)
(rv-w 'vle-write-int64 65536) (rv-w 'vle-write-int64 2147483647) (rv-w 'vle-write-int64 -2147483648) (rv-w 'vle-write-int64 1.5)
(rv-w 'vle-write-int64 300.7) (rv-w 'vle-write-int64 3e9) (rv-w 'vle-write-int64 nil) (rv-w 'vle-write-int64 \"a\")
(rv-w 'vle-write-uint64 0) (rv-w 'vle-write-uint64 1) (rv-w 'vle-write-uint64 -1) (rv-w 'vle-write-uint64 127)
(rv-w 'vle-write-uint64 128) (rv-w 'vle-write-uint64 255) (rv-w 'vle-write-uint64 256) (rv-w 'vle-write-uint64 -129)
(rv-w 'vle-write-uint64 32768) (rv-w 'vle-write-uint64 65535) (rv-w 'vle-write-uint64 65536) (rv-w 'vle-write-uint64 2147483647)
(rv-w 'vle-write-uint64 -2147483648) (rv-w 'vle-write-uint64 1.5) (rv-w 'vle-write-uint64 300.7) (rv-w 'vle-write-uint64 3e9)
(rv-w 'vle-write-uint64 nil) (rv-w 'vle-write-uint64 \"a\") (rv-w 'vle-write-float 0) (rv-w 'vle-write-float 1)
(rv-w 'vle-write-float -1.5) (rv-w 'vle-write-float 0.1) (rv-w 'vle-write-float 1e300) (rv-w 'vle-write-float nil)
(rv-w 'vle-write-float \"a\") (rv-w 'vle-write-double 0) (rv-w 'vle-write-double 1) (rv-w 'vle-write-double -1.5)
(rv-w 'vle-write-double 0.1) (rv-w 'vle-write-double 1e300) (rv-w 'vle-write-double nil) (rv-w 'vle-write-double \"a\")
(rv-r 'vle-read-int8 '(1 2 3 4 5 6 7 8 9 10 11 12 13 14 15 16 17 18 19 20 21 22 23 24))
(rv-r 'vle-read-int8 '(255 255 255 255 255 255 255 255 255 255)) (rv-r 'vle-read-int8 '(1 2 3)) (rv-r 'vle-read-int8 '())
(rv-r 'vle-read-int8 '(0 0 192 63 0 0 0 0 0 0 240 63)) (rv-r 'vle-read-int8 '(0 0 128 127 0 0 0 0 0 0 240 127))
(rv-r 'vle-read-uint8 '(1 2 3 4 5 6 7 8 9 10 11 12 13 14 15 16 17 18 19 20 21 22 23 24))
(rv-r 'vle-read-uint8 '(255 255 255 255 255 255 255 255 255 255)) (rv-r 'vle-read-uint8 '(1 2 3)) (rv-r 'vle-read-uint8 '())
(rv-r 'vle-read-uint8 '(0 0 192 63 0 0 0 0 0 0 240 63)) (rv-r 'vle-read-uint8 '(0 0 128 127 0 0 0 0 0 0 240 127))
(rv-r 'vle-read-int16 '(1 2 3 4 5 6 7 8 9 10 11 12 13 14 15 16 17 18 19 20 21 22 23 24))
(rv-r 'vle-read-int16 '(255 255 255 255 255 255 255 255 255 255)) (rv-r 'vle-read-int16 '(1 2 3)) (rv-r 'vle-read-int16 '())
(rv-r 'vle-read-int16 '(0 0 192 63 0 0 0 0 0 0 240 63)) (rv-r 'vle-read-int16 '(0 0 128 127 0 0 0 0 0 0 240 127))
(rv-r 'vle-read-uint16 '(1 2 3 4 5 6 7 8 9 10 11 12 13 14 15 16 17 18 19 20 21 22 23 24))
(rv-r 'vle-read-uint16 '(255 255 255 255 255 255 255 255 255 255)) (rv-r 'vle-read-uint16 '(1 2 3)) (rv-r 'vle-read-uint16 '())
(rv-r 'vle-read-uint16 '(0 0 192 63 0 0 0 0 0 0 240 63)) (rv-r 'vle-read-uint16 '(0 0 128 127 0 0 0 0 0 0 240 127))
(rv-r 'vle-read-int32 '(1 2 3 4 5 6 7 8 9 10 11 12 13 14 15 16 17 18 19 20 21 22 23 24))
(rv-r 'vle-read-int32 '(255 255 255 255 255 255 255 255 255 255)) (rv-r 'vle-read-int32 '(1 2 3)) (rv-r 'vle-read-int32 '())
(rv-r 'vle-read-int32 '(0 0 192 63 0 0 0 0 0 0 240 63)) (rv-r 'vle-read-int32 '(0 0 128 127 0 0 0 0 0 0 240 127))
(rv-r 'vle-read-uint32 '(1 2 3 4 5 6 7 8 9 10 11 12 13 14 15 16 17 18 19 20 21 22 23 24))
(rv-r 'vle-read-uint32 '(255 255 255 255 255 255 255 255 255 255)) (rv-r 'vle-read-uint32 '(1 2 3)) (rv-r 'vle-read-uint32 '())
(rv-r 'vle-read-uint32 '(0 0 192 63 0 0 0 0 0 0 240 63)) (rv-r 'vle-read-uint32 '(0 0 128 127 0 0 0 0 0 0 240 127))
(rv-r 'vle-read-int64 '(1 2 3 4 5 6 7 8 9 10 11 12 13 14 15 16 17 18 19 20 21 22 23 24))
(rv-r 'vle-read-int64 '(255 255 255 255 255 255 255 255 255 255)) (rv-r 'vle-read-int64 '(1 2 3)) (rv-r 'vle-read-int64 '())
(rv-r 'vle-read-int64 '(0 0 192 63 0 0 0 0 0 0 240 63)) (rv-r 'vle-read-int64 '(0 0 128 127 0 0 0 0 0 0 240 127))
(rv-r 'vle-read-uint64 '(1 2 3 4 5 6 7 8 9 10 11 12 13 14 15 16 17 18 19 20 21 22 23 24))
(rv-r 'vle-read-uint64 '(255 255 255 255 255 255 255 255 255 255)) (rv-r 'vle-read-uint64 '(1 2 3)) (rv-r 'vle-read-uint64 '())
(rv-r 'vle-read-uint64 '(0 0 192 63 0 0 0 0 0 0 240 63)) (rv-r 'vle-read-uint64 '(0 0 128 127 0 0 0 0 0 0 240 127))
(rv-r 'vle-read-float '(1 2 3 4 5 6 7 8 9 10 11 12 13 14 15 16 17 18 19 20 21 22 23 24))
(rv-r 'vle-read-float '(255 255 255 255 255 255 255 255 255 255)) (rv-r 'vle-read-float '(1 2 3)) (rv-r 'vle-read-float '())
(rv-r 'vle-read-float '(0 0 192 63 0 0 0 0 0 0 240 63)) (rv-r 'vle-read-float '(0 0 128 127 0 0 0 0 0 0 240 127))
(rv-r 'vle-read-double '(1 2 3 4 5 6 7 8 9 10 11 12 13 14 15 16 17 18 19 20 21 22 23 24))
(rv-r 'vle-read-double '(255 255 255 255 255 255 255 255 255 255)) (rv-r 'vle-read-double '(1 2 3)) (rv-r 'vle-read-double '())
(rv-r 'vle-read-double '(0 0 192 63 0 0 0 0 0 0 240 63)) (rv-r 'vle-read-double '(0 0 128 127 0 0 0 0 0 0 240 127))
(vle-read-uint8 nil) (vle-read-uint8 5) (vle-read-uint8) (vle-write-uint8 nil 5) (vle-write-uint8)
(progn (setq rv-h (open rv-p \"wb\") rv-1 (vl-catch-all-apply 'eval '((vle-write-string rv-h \"abc\" 0)))) (close rv-h) (list (if (vl-catch-all-error-p rv-1) \"error\" rv-1) (rv-b)))
(progn (setq rv-h (open rv-p \"wb\") rv-1 (vl-catch-all-apply 'eval '((vle-write-string rv-h \"abc\" 2)))) (close rv-h) (list (if (vl-catch-all-error-p rv-1) \"error\" rv-1) (rv-b)))
(progn (setq rv-h (open rv-p \"wb\") rv-1 (vl-catch-all-apply 'eval '((vle-write-string rv-h \"abc\" 3)))) (close rv-h) (list (if (vl-catch-all-error-p rv-1) \"error\" rv-1) (rv-b)))
(progn (setq rv-h (open rv-p \"wb\") rv-1 (vl-catch-all-apply 'eval '((vle-write-string rv-h \"abc\" 4)))) (close rv-h) (list (if (vl-catch-all-error-p rv-1) \"error\" rv-1) (rv-b)))
(progn (setq rv-h (open rv-p \"wb\") rv-1 (vl-catch-all-apply 'eval '((vle-write-string rv-h \"abc\" -1)))) (close rv-h) (list (if (vl-catch-all-error-p rv-1) \"error\" rv-1) (rv-b)))
(progn (setq rv-h (open rv-p \"wb\") rv-1 (vl-catch-all-apply 'eval '((vle-write-string rv-h \"\" 0)))) (close rv-h) (list (if (vl-catch-all-error-p rv-1) \"error\" rv-1) (rv-b)))
(progn (setq rv-h (open rv-p \"wb\") rv-1 (vl-catch-all-apply 'eval '((vle-write-string rv-h \"\" 1)))) (close rv-h) (list (if (vl-catch-all-error-p rv-1) \"error\" rv-1) (rv-b)))
(progn (setq rv-h (open rv-p \"wb\") rv-1 (vl-catch-all-apply 'eval '((vle-write-string rv-h \"a\\tb\" 0)))) (close rv-h) (list (if (vl-catch-all-error-p rv-1) \"error\" rv-1) (rv-b)))
(progn (setq rv-h (open rv-p \"wb\") rv-1 (vl-catch-all-apply 'eval '((vle-write-string rv-h nil 0)))) (close rv-h) (list (if (vl-catch-all-error-p rv-1) \"error\" rv-1) (rv-b)))
(progn (setq rv-h (open rv-p \"wb\") rv-1 (vl-catch-all-apply 'eval '((vle-write-string rv-h \"abc\" nil)))) (close rv-h) (list (if (vl-catch-all-error-p rv-1) \"error\" rv-1) (rv-b)))
(progn (setq rv-h (open rv-p \"wb\") rv-1 (vl-catch-all-apply 'eval '((vle-write-string rv-h \"abc\" 1.5)))) (close rv-h) (list (if (vl-catch-all-error-p rv-1) \"error\" rv-1) (rv-b)))
(progn (setq rv-h (open rv-p \"wb\") rv-1 (vl-catch-all-apply 'eval '((vle-write-string rv-h 5 0)))) (close rv-h) (list (if (vl-catch-all-error-p rv-1) \"error\" rv-1) (rv-b)))
(rv-r '(lambda (rv-g) (vle-read-string rv-g 0)) '(97 98 0 99 100 0))
(rv-r '(lambda (rv-g) (vle-read-string rv-g 4)) '(97 98 0 99 100 0))
(rv-r '(lambda (rv-g) (vle-read-string rv-g 2)) '(97 98 0 99 100 0)) (rv-r '(lambda (rv-g) (vle-read-string rv-g 5)) '(97 98))
(rv-r '(lambda (rv-g) (vle-read-string rv-g 0)) '(97 98)) (rv-r '(lambda (rv-g) (vle-read-string rv-g 0)) '())
(rv-r '(lambda (rv-g) (vle-read-string rv-g 3)) '()) (rv-r '(lambda (rv-g) (vle-read-string rv-g -1)) '(97 98 13 10 99))
(rv-r '(lambda (rv-g) (vle-read-string rv-g nil)) '(97 98 0 99))
(rv-r '(lambda (rv-g) (vle-read-string rv-g 1.0)) '(97 98 0 99)) (rv-r '(lambda (rv-g) (vle-read-string rv-g 3)) '(97 233 98))"))
    (%binary-files-give :bricscad-v25 setup calls
                    "\"(0 1 (0 ) )\" \"(1 1 (1 ) )\" \"(-1 1 (255 ) )\" \"(127 1 (127 ) )\" \"(128 1 (128 ) )\" \"(255 1 (255 ) )\" \"(256 1 (0 ) )\"
\"(-129 1 (127 ) )\" \"(32768 1 (0 ) )\" \"(65535 1 (255 ) )\" \"(65536 1 (0 ) )\" \"(2147483647 1 (255 ) )\" \"(-2147483648 1 (0 ) )\"
\"(\\\"ERROR\\\" 0 NIL )\" \"(\\\"ERROR\\\" 0 NIL )\" \"(\\\"ERROR\\\" 0 NIL )\" \"(\\\"ERROR\\\" 0 NIL )\" \"(\\\"ERROR\\\" 0 NIL )\" \"(0 1 (0 ) )\"
\"(1 1 (1 ) )\" \"(-1 1 (255 ) )\" \"(127 1 (127 ) )\" \"(128 1 (128 ) )\" \"(255 1 (255 ) )\" \"(256 1 (0 ) )\" \"(-129 1 (127 ) )\"
\"(32768 1 (0 ) )\" \"(65535 1 (255 ) )\" \"(65536 1 (0 ) )\" \"(2147483647 1 (255 ) )\" \"(-2147483648 1 (0 ) )\" \"(\\\"ERROR\\\" 0 NIL )\"
\"(\\\"ERROR\\\" 0 NIL )\" \"(\\\"ERROR\\\" 0 NIL )\" \"(\\\"ERROR\\\" 0 NIL )\" \"(\\\"ERROR\\\" 0 NIL )\" \"(0 2 (0 0 ) )\" \"(1 2 (1 0 ) )\"
\"(-1 2 (255 255 ) )\" \"(127 2 (127 0 ) )\" \"(128 2 (128 0 ) )\" \"(255 2 (255 0 ) )\" \"(256 2 (0 1 ) )\" \"(-129 2 (127 255 ) )\"
\"(32768 2 (0 128 ) )\" \"(65535 2 (255 255 ) )\" \"(65536 2 (0 0 ) )\" \"(2147483647 2 (255 255 ) )\" \"(-2147483648 2 (0 0 ) )\"
\"(\\\"ERROR\\\" 0 NIL )\" \"(\\\"ERROR\\\" 0 NIL )\" \"(\\\"ERROR\\\" 0 NIL )\" \"(\\\"ERROR\\\" 0 NIL )\" \"(\\\"ERROR\\\" 0 NIL )\" \"(0 2 (0 0 ) )\"
\"(1 2 (1 0 ) )\" \"(-1 2 (255 255 ) )\" \"(127 2 (127 0 ) )\" \"(128 2 (128 0 ) )\" \"(255 2 (255 0 ) )\" \"(256 2 (0 1 ) )\"
\"(-129 2 (127 255 ) )\" \"(32768 2 (0 128 ) )\" \"(65535 2 (255 255 ) )\" \"(65536 2 (0 0 ) )\" \"(2147483647 2 (255 255 ) )\"
\"(-2147483648 2 (0 0 ) )\" \"(\\\"ERROR\\\" 0 NIL )\" \"(\\\"ERROR\\\" 0 NIL )\" \"(\\\"ERROR\\\" 0 NIL )\" \"(\\\"ERROR\\\" 0 NIL )\"
\"(\\\"ERROR\\\" 0 NIL )\" \"(0 4 (0 0 0 0 ) )\" \"(1 4 (1 0 0 0 ) )\" \"(-1 4 (255 255 255 255 ) )\" \"(127 4 (127 0 0 0 ) )\"
\"(128 4 (128 0 0 0 ) )\" \"(255 4 (255 0 0 0 ) )\" \"(256 4 (0 1 0 0 ) )\" \"(-129 4 (127 255 255 255 ) )\" \"(32768 4 (0 128 0 0 ) )\"
\"(65535 4 (255 255 0 0 ) )\" \"(65536 4 (0 0 1 0 ) )\" \"(2147483647 4 (255 255 255 127 ) )\" \"(-2147483648 4 (0 0 0 128 ) )\"
\"(1.50000000 4 (1 0 0 0 ) )\" \"(300.70000000 4 (44 1 0 0 ) )\" \"(3000000000.000000 4 (0 0 0 128 ) )\" \"(\\\"ERROR\\\" 0 NIL )\"
\"(\\\"ERROR\\\" 0 NIL )\" \"(0 4 (0 0 0 0 ) )\" \"(1 4 (1 0 0 0 ) )\" \"(-1 4 (255 255 255 255 ) )\" \"(127 4 (127 0 0 0 ) )\"
\"(128 4 (128 0 0 0 ) )\" \"(255 4 (255 0 0 0 ) )\" \"(256 4 (0 1 0 0 ) )\" \"(-129 4 (127 255 255 255 ) )\" \"(32768 4 (0 128 0 0 ) )\"
\"(65535 4 (255 255 0 0 ) )\" \"(65536 4 (0 0 1 0 ) )\" \"(2147483647 4 (255 255 255 127 ) )\" \"(-2147483648 4 (0 0 0 128 ) )\"
\"(1.50000000 4 (1 0 0 0 ) )\" \"(300.70000000 4 (44 1 0 0 ) )\" \"(3000000000.000000 4 (0 0 0 128 ) )\" \"(\\\"ERROR\\\" 0 NIL )\"
\"(\\\"ERROR\\\" 0 NIL )\" \"(0 8 (0 0 0 0 0 0 0 0 ) )\" \"(1 8 (1 0 0 0 0 0 0 0 ) )\" \"(-1 8 (255 255 255 255 255 255 255 255 ) )\"
\"(127 8 (127 0 0 0 0 0 0 0 ) )\" \"(128 8 (128 0 0 0 0 0 0 0 ) )\" \"(255 8 (255 0 0 0 0 0 0 0 ) )\" \"(256 8 (0 1 0 0 0 0 0 0 ) )\"
\"(-129 8 (127 255 255 255 255 255 255 255 ) )\" \"(32768 8 (0 128 0 0 0 0 0 0 ) )\" \"(65535 8 (255 255 0 0 0 0 0 0 ) )\"
\"(65536 8 (0 0 1 0 0 0 0 0 ) )\" \"(2147483647 8 (255 255 255 127 0 0 0 0 ) )\" \"(-2147483648 8 (0 0 0 128 255 255 255 255 ) )\"
\"(1.50000000 8 (1 0 0 0 0 0 0 0 ) )\" \"(300.70000000 8 (44 1 0 0 0 0 0 0 ) )\" \"(3000000000.000000 8 (0 94 208 178 0 0 0 0 ) )\"
\"(\\\"ERROR\\\" 0 NIL )\" \"(\\\"ERROR\\\" 0 NIL )\" \"(0 8 (0 0 0 0 0 0 0 0 ) )\" \"(1 8 (1 0 0 0 0 0 0 0 ) )\"
\"(-1 8 (255 255 255 255 255 255 255 255 ) )\" \"(127 8 (127 0 0 0 0 0 0 0 ) )\" \"(128 8 (128 0 0 0 0 0 0 0 ) )\"
\"(255 8 (255 0 0 0 0 0 0 0 ) )\" \"(256 8 (0 1 0 0 0 0 0 0 ) )\" \"(-129 8 (127 255 255 255 255 255 255 255 ) )\"
\"(32768 8 (0 128 0 0 0 0 0 0 ) )\" \"(65535 8 (255 255 0 0 0 0 0 0 ) )\" \"(65536 8 (0 0 1 0 0 0 0 0 ) )\"
\"(2147483647 8 (255 255 255 127 0 0 0 0 ) )\" \"(-2147483648 8 (0 0 0 128 255 255 255 255 ) )\"
\"(1.50000000 8 (1 0 0 0 0 0 0 0 ) )\" \"(300.70000000 8 (44 1 0 0 0 0 0 0 ) )\" \"(3000000000.000000 8 (0 94 208 178 0 0 0 0 ) )\"
\"(\\\"ERROR\\\" 0 NIL )\" \"(\\\"ERROR\\\" 0 NIL )\" \"(0 4 (0 0 0 0 ) )\" \"(1 4 (0 0 128 63 ) )\" \"(-1.50000000 4 (0 0 192 191 ) )\"
\"(0.10000000 4 (205 204 204 61 ) )\" \"(1.00000000E+300 4 (0 0 128 127 ) )\" \"(\\\"ERROR\\\" 0 NIL )\" \"(\\\"ERROR\\\" 0 NIL )\"
\"(0 8 (0 0 0 0 0 0 0 0 ) )\" \"(1 8 (0 0 0 0 0 0 240 63 ) )\" \"(-1.50000000 8 (0 0 0 0 0 0 248 191 ) )\"
\"(0.10000000 8 (154 153 153 153 153 153 185 63 ) )\" \"(1.00000000E+300 8 (156 117 0 136 60 228 55 126 ) )\" \"(\\\"ERROR\\\" 0 NIL )\"
\"(\\\"ERROR\\\" 0 NIL )\" \"(1 2 3 )\" \"(-1 -1 -1 )\" \"(1 2 3 )\" \"(NIL NIL NIL )\" \"(0 0 -64 )\" \"(0 0 -128 )\" \"(1 2 3 )\" \"(255 255 255 )\"
\"(1 2 3 )\" \"(NIL NIL NIL )\" \"(0 0 192 )\" \"(0 0 128 )\" \"(513 1027 1541 )\" \"(-1 -1 -1 )\" \"(513 NIL NIL )\" \"(NIL NIL NIL )\"
\"(0 16320 0 )\" \"(0 32640 0 )\" \"(513 1027 1541 )\" \"(65535 65535 65535 )\" \"(513 NIL NIL )\" \"(NIL NIL NIL )\" \"(0 16320 0 )\"
\"(0 32640 0 )\" \"(67305985 134678021 202050057 )\" \"(-1 -1 NIL )\" \"(NIL NIL NIL )\" \"(NIL NIL NIL )\" \"(1069547520 0 1072693248 )\"
\"(2139095040 0 2146435072 )\" \"(67305985 134678021 202050057 )\" \"(4294967295 4294967295 NIL )\" \"(NIL NIL NIL )\" \"(NIL NIL NIL )\"
\"(1069547520 0 1072693248 )\" \"(2139095040 0 2146435072 )\" \"(578437695752307201 1157159078456920585 1735880461161533969 )\"
\"(-1 NIL NIL )\" \"(NIL NIL NIL )\" \"(NIL NIL NIL )\" \"(1069547520 NIL NIL )\" \"(2139095040 NIL NIL )\"
\"(578437695752307201 1157159078456920585 1735880461161533969 )\" \"(-1 NIL NIL )\" \"(NIL NIL NIL )\" \"(NIL NIL NIL )\"
\"(1069547520 NIL NIL )\" \"(2139095040 NIL NIL )\" \"(0.00000000 0.00000000 0.00000000 )\" \"(NAN NAN NIL )\" \"(NIL NIL NIL )\"
\"(NIL NIL NIL )\" \"(1.50000000 0.00000000 1.87500000 )\" \"(INFINITY 0.00000000 NAN )\" \"(0.00000000 0.00000000 0.00000000 )\"
\"(NAN NIL NIL )\" \"(NIL NIL NIL )\" \"(NIL NIL NIL )\" \"(0.00000000 NIL NIL )\" \"(0.00000000 NIL NIL )\" \"ERROR\" \"ERROR\" \"ERROR\"
\"ERROR\" \"ERROR\" \"(\\\"ABC\\\" (97 98 99 0 ) )\" \"(\\\"ABC\\\" (97 98 ) )\" \"(\\\"ABC\\\" (97 98 99 ) )\" \"(\\\"ERROR\\\" NIL )\"
\"(\\\"ABC\\\" (97 98 99 0 ) )\" \"(\\\"\\\" (0 ) )\" \"(\\\"ERROR\\\" NIL )\" \"(\\\"A\\\\TB\\\" (97 9 98 0 ) )\" \"(\\\"ERROR\\\" NIL )\" \"(\\\"ERROR\\\" NIL )\"
\"(\\\"ERROR\\\" NIL )\" \"(\\\"ERROR\\\" NIL )\" \"(\\\"AB\\\" \\\"CD\\\" \\\"\\\" )\" \"(\\\"AB\\\\000C\\\" \\\"D\\\\000\\\" \\\"\\\" )\"
\"(\\\"AB\\\" \\\"\\\\000C\\\" \\\"D\\\\000\\\" )\" \"(\\\"AB\\\" \\\"\\\" \\\"\\\" )\" nil \"(\\\"\\\" \\\"\\\" \\\"\\\" )\" \"(\\\"\\\" \\\"\\\" \\\"\\\" )\" nil
\"(\\\"ERROR\\\" \\\"ERROR\\\" \\\"ERROR\\\" )\" \"(\\\"ERROR\\\" \\\"ERROR\\\" \\\"ERROR\\\" )\" nil")))

(test lists-of-files-and-settings
  (let ((setup "(entmake '((0 . \"LINE\") (8 . \"0\") (10 0.0 0.0 0.0) (11 3.0 4.0 0.0))) (setq rv-text nil rv-e (entlast) rv-s (ssget \"_X\") rv-o (vlax-ename->vla-object rv-e))
(defun rf-p (rfp-x) (cond ((null rfp-x) \"nil\") ((= 'LIST (type rfp-x)) (rf-l rfp-x \"(\")) ((= 'ENAME (type rfp-x)) \"<ename>\") ((= 'VLA-OBJECT (type rfp-x)) (rf-v rfp-x))
  ((= 'variant (type rfp-x)) (strcat \"<v\" (itoa (vlax-variant-type rfp-x)) \" \" (rf-p (vlax-variant-value rfp-x)) \">\")) ((= 'safearray (type rfp-x)) (strcat \"<a \" (rf-p (vl-catch-all-apply 'vlax-safearray->list (cons rfp-x nil))) \">\"))
  ((vl-catch-all-error-p rfp-x) \"err\") ((= 'REAL (type rfp-x)) (rtos rfp-x 2 8)) (T (vl-prin1-to-string rfp-x))))
(defun rf-v (rfv-x / rfv-n) (setq rfv-n (vl-catch-all-apply 'vlax-get-property (list rfv-x 'ObjectName))) (if (vl-catch-all-error-p rfv-n) \"<vla>\" (strcat \"<\" rfv-n \">\")))
(defun rf-l (rfl-x rfl-s) (while (= 'LIST (type rfl-x)) (if rfl-x (setq rfl-s (strcat rfl-s (rf-p (car rfl-x)) \" \") rfl-x (cdr rfl-x)) (setq rfl-x 'rf-end))) (if (= rfl-x 'rf-end) (strcat rfl-s \")\") (if rfl-x (strcat rfl-s \". \" (rf-p rfl-x) \")\") (strcat rfl-s \")\"))))
(setvar \"CMDECHO\" 0) (setvar \"OSMODE\" 0) (setvar \"DIMZIN\" 0)
(defun rv-text (rvt-l / rvt-h) (setq rvt-h (open rv-t \"w\")) (foreach rvt-x rvt-l (write-line rvt-x rvt-h)) (close rvt-h))
")
        (calls "(vle-file->list rv-t nil) (vle-file->list rv-t \";\") (vle-file->list rv-t \"#\") (vle-file->list rv-t \"\")
(vle-file->list rv-t \";#\") (vle-file->list rv-t 59) (vle-file->list rv-t \"a\") (vle-file->list rv-t) (vle-file->list nil nil)
(vle-file->list 5 nil) (vle-file->list \"rv-none.txt\" nil) (vle-file->list \"rv-none.txt\" \";\") (vle-file->list \"rv-text.txt\" nil)
(progn (rv-text nil) (vle-file->list rv-t nil)) (progn (rv-text '(\"\")) (vle-file->list rv-t nil))
(progn (rv-text '(\";\")) (vle-file->list rv-t \";\")) (setq rv-o1 (vle-optimizer T)) (vle-optimizer T) (vle-optimizer nil)
(vle-optimizer nil) (vle-optimizer T) (vle-optimizer 5) (vle-optimizer) (vle-optimizer rv-o1) (setq rv-o2 (vle-fastcom T))
(vle-fastcom T) (vle-fastcom nil) (vle-fastcom nil) (vle-fastcom T) (vle-fastcom) (vle-fastcom rv-o2) (vle-ping-alive)
(vle-ping-alive 1) (vle-lispversion) (vle-lispversion 1) (type (vl-list-loaded-lisp)) (type (car (vl-list-loaded-lisp)))
(vl-list-loaded-lisp 1) (type (vl-list-loaded-vlx)) (setq rv-1 11 rv-2 22) (vlisp-export-symbol 'rv-1)
(vlisp-export-symbol '(rv-1 rv-2)) (vlisp-export-symbol \"rv-1\") (vlisp-export-symbol nil) (vlisp-export-symbol 5)
(vlisp-export-symbol 'rv-none) (vlisp-import-symbol 'rv-1) (vlisp-import-symbol '(rv-1 rv-2)) (vlisp-import-symbol \"rv-2\")
(vlisp-import-symbol nil) (vlisp-import-symbol 5) (vlisp-import-symbol 'rv-none) (vle-getboundingbox rv-e)
(vle-getboundingbox nil) (vle-getboundingbox rv-o) (vle-getboundingbox 5) (vle-getboundingbox rv-s) (vle-getboundingbox)
(defun rv-q () 5) (vlax-add-cmd \"rv-cmd\" 'rv-q) (vlax-add-cmd \"rv-cmd\" 'rv-q) (vlax-remove-cmd \"rv-cmd\")
(vlax-remove-cmd \"rv-cmd\") (vlax-add-cmd \"rv-cmd\" 'rv-q \"rv-loc\") (vlax-remove-cmd \"RV-CMD\")
(vlax-add-cmd \"rv-cmd\" 'rv-q \"rv-loc\" 1) (vlax-remove-cmd \"rv-loc\") (vlax-remove-cmd \"rv-cmd\") (vlax-remove-cmd nil)
(vlax-remove-cmd 5) (vlax-remove-cmd \"rv-nosuch\") (vlax-add-cmd \"rv-cmd\" 'rv-nofunction) (vlax-remove-cmd \"rv-cmd\")
(vlax-add-cmd nil 'rv-q) (vlax-add-cmd 'rv-cmd 'rv-q) (vlax-add-cmd \"rv-cmd\" \"rv-q\") (vlax-remove-cmd \"rv-cmd\")
(vlax-add-cmd \"rv-cmd\" '(lambda () 5)) (vlax-remove-cmd \"rv-cmd\") (vlax-add-cmd \"rv-cmd\" nil) (vlax-add-cmd \"\" 'rv-q)
(vlax-add-cmd \"rv cmd\" 'rv-q) (vlax-remove-cmd \"rv cmd\") (vlax-remove-cmd \"\") (vlax-add-cmd \"line\" 'rv-nofunction)
(vlax-remove-cmd \"line\") (vlax-remove-cmd)"))
    (%binary-files-give :autocad-2022 setup calls
                    "nil nil nil nil nil nil nil nil nil nil nil nil nil nil nil nil nil nil nil nil nil nil nil nil nil nil nil nil nil nil nil nil
nil nil nil nil nil nil \"NIL\" \"22\" \"11\" \"22\" \"11\" \"ERROR\" \"ERROR\" \"NIL\" \"11\" \"22\" \"22\" \"ERROR\" \"ERROR\" \"NIL\" nil nil nil nil nil
nil \"RV-Q\" \"\\\"RV-CMD\\\"\" \"NIL\" \"T\" \"NIL\" \"\\\"RV-CMD\\\"\" \"T\" \"\\\"RV-CMD\\\"\" \"NIL\" \"T\" \"ERROR\" \"ERROR\" \"NIL\" \"\\\"RV-CMD\\\"\" \"T\" \"ERROR\"
\"\\\"RV-CMD\\\"\" \"NIL\" \"T\" \"ERROR\" \"NIL\" \"ERROR\" \"NIL\" \"\\\"RV CMD\\\"\" \"T\" \"NIL\" \"\\\"LINE\\\"\" \"T\" \"ERROR\"")
    (%binary-files-give :bricscad-v25 setup calls
                    "\"(\\\"; FIRST\\\" \\\"A LINE\\\" \\\"\\\" \\\"  ; BLANKS BEFORE\\\" \\\"B ; AFTER\\\" \\\"#C\\\" \\\"\\\\T;TAB\\\" \\\" LAST \\\" )\"
\"(\\\"A LINE\\\" \\\"\\\" \\\"  ; BLANKS BEFORE\\\" \\\"B ; AFTER\\\" \\\"#C\\\" \\\"\\\\T;TAB\\\" \\\" LAST \\\" )\"
\"(\\\"; FIRST\\\" \\\"A LINE\\\" \\\"\\\" \\\"  ; BLANKS BEFORE\\\" \\\"B ; AFTER\\\" \\\"\\\\T;TAB\\\" \\\" LAST \\\" )\"
\"(\\\"; FIRST\\\" \\\"A LINE\\\" \\\"  ; BLANKS BEFORE\\\" \\\"B ; AFTER\\\" \\\"#C\\\" \\\"\\\\T;TAB\\\" \\\" LAST \\\" )\"
\"(\\\"A LINE\\\" \\\"\\\" \\\"  ; BLANKS BEFORE\\\" \\\"B ; AFTER\\\" \\\"#C\\\" \\\"\\\\T;TAB\\\" \\\" LAST \\\" )\" \"ERROR\"
\"(\\\"; FIRST\\\" \\\"\\\" \\\"  ; BLANKS BEFORE\\\" \\\"B ; AFTER\\\" \\\"#C\\\" \\\"\\\\T;TAB\\\" \\\" LAST \\\" )\" \"ERROR\" \"ERROR\" \"ERROR\" \"NIL\" \"NIL\" nil
\"NIL\" \"(\\\"\\\" )\" \"NIL\" \"T\" \"T\" \"NIL\" \"NIL\" \"T\" \"T\" \"ERROR\" \"T\" \"T\" \"T\" \"NIL\" \"NIL\" \"T\" \"ERROR\" \"T\" \"T\" \"ERROR\" nil nil nil nil
nil \"NIL\" \"22\" \"11\" \"22\" \"11\" \"NIL\" \"ERROR\" \"NIL\" \"11\" \"22\" \"22\" \"NIL\" \"ERROR\" \"NIL\"
\"((0.00000000 0.00000000 0.00000000 ) (3.00000000 4.00000000 0.00000000 ) )\"
\"((1.00000000E+80 1.00000000E+80 1.00000000E+80 ) (-1.00000000E+80 -1.00000000E+80 -1.00000000E+80 ) )\" \"ERROR\" \"ERROR\"
\"((0.00000000 0.00000000 0.00000000 ) (3.00000000 4.00000000 0.00000000 ) )\" \"ERROR\" \"RV-Q\" \"\\\"RV-CMD\\\"\" \"\\\"RV-CMD\\\"\" \"NIL\"
\"NIL\" \"\\\"RV-CMD\\\"\" \"NIL\" \"\\\"RV-CMD\\\"\" \"NIL\" \"NIL\" \"ERROR\" \"ERROR\" \"NIL\" \"\\\"RV-CMD\\\"\" \"NIL\" \"ERROR\" \"ERROR\" \"\\\"RV-CMD\\\"\" \"NIL\"
\"ERROR\" \"NIL\" \"ERROR\" \"\\\"\\\"\" \"\\\"RV CMD\\\"\" \"NIL\" \"NIL\" \"\\\"LINE\\\"\" \"NIL\" \"ERROR\"")))

(test nul-characters-in-strings-read
  "Kept by BricsCAD V25; the string ends at the first on V27."
  (uiop:with-temporary-file (:pathname data :type "dat")
    (loop for (dialect length) in '((:bricscad-v25 4) (:bricscad-v27 2))
          do (is (string= (format nil "(~D 100)" length)
                          (%dialect-print dialect (format nil "(progn (setq p \"~A\" h (open p \"wb\")) (foreach x '(97 98 0 99 100) (vle-write-uint8 h x)) (close h)
 (setq h (open p \"rb\") s (vle-read-string h 4) n (vle-read-uint8 h)) (close h) (list (length (vl-string->list s)) n))" (%lisp-path data))))
                 "~A" dialect))))

(test list-of-loaded-files
  "The newest first, each once; a file with an error counts."
  (uiop:with-temporary-file (:stream one :pathname one-path :type "lsp")
    (write-line "(setq n (1+ n))" one) :close-stream
    (uiop:with-temporary-file (:stream two :pathname two-path :type "lsp")
      (write-line "(setq n (car 5))" two) :close-stream
      (is (string-equal "((0 nil 2) nil T)"
                        (%dialect-print :bricscad-v25 (format nil "(progn (setq n 0 a \"~A\" b \"~A\") (load a)
 (vl-catch-all-apply 'load (list b)) (load a) (setq l (mapcar 'vl-filename-base (vl-list-loaded-lisp)))
 (list (list (vl-position (vl-filename-base b) l) nil n) (vl-list-loaded-lisp 1) (= (length l) (1+ (vl-position (vl-filename-base a) l)) 2)))"
                                                              (%lisp-path one-path) (%lisp-path two-path))))))))
