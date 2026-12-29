(in-package #:clautolisp.autolisp-builtins-core.tests)

(in-suite autolisp-builtins-core-suite)

;;;; How a quoted form is printed, and \U+XXXX in the strings of a program
;;;; (probe-quote-and-unicode.lsp, probe-quote-and-unicode-2.lsp: AutoCAD 2022, BricsCAD V25)

(defun %printed-as (dialect cases)
  "Each of CASES is (SOURCE VALUE); VALUE is what PRINC writes of what VL-PRIN1-TO-STRING gives for SOURCE."
  (loop for (source value) in cases
        for got = (%dialect-print dialect (format nil "(= (vl-prin1-to-string ~A) ~A)" source
                                                  (clautolisp.autolisp-builtins-core::autolisp-value->string
                                                   (make-autolisp-string value) nil)))
        do (is (string-equal "T" got) "~A SOURCE ~A WANTS ~A" dialect source value)))

(test a-quoted-form-as-printed
  (%printed-as :bricscad-v25
               '(("''a" "'A") ("(read \"'a\")" "'A") ("(list 'quote 'a)" "'A")
                 ("'(1 'a (b '(c d)) ''e)" "(1 'A (B '(C D)) ''E)")
                 ("''\"s\"" "'\"s\"") ("''nil" "'NIL")
                 ("'(quote a b)" "(QUOTE A B)") ("'(quote)" "(QUOTE)") ("'(quote . a)" "(QUOTE . A)")
                 ("'(1 quote a)" "(1 QUOTE A)") ("'(1 2 quote a)" "(1 2 QUOTE A)")
                 ("'(function a)" "#'A") ("'(lambda (x) (setq y 'b))" "(LAMBDA (X) (SETQ Y 'B))")))
  (%printed-as :autocad-2022
               '(("''a" "(QUOTE A)") ("'(1 'a (b '(c d)) ''e)" "(1 (QUOTE A) (B (QUOTE (C D))) (QUOTE (QUOTE E)))")
                 ("''nil" "(QUOTE nil)") ("'(function a)" "(FUNCTION A)")
                 ("'(quote a b)" "(QUOTE A B)") ("'(1 quote a)" "(1 QUOTE A)"))))

(defun %codes-read (dialect text)
  "What READ gives for a string literal with TEXT, where / stands for the backslash: its codes."
  (%dialect-print dialect (format nil "(vl-string->list (read (strcat \"\\\"\" (vl-string-translate \"/\" (chr 92) \"~A\") \"\\\"\")))"
                                  text)))

(test unicode-escapes-in-strings
  (loop for (text autocad bricscad)
          in '(("/U+00E9" "(92 85 43 48 48 69 57)" "(233)")
               ("/u+00e9" "(92 117 43 48 48 101 57)" "(233)")
               ("a/U+0041b" "(97 92 85 43 48 48 52 49 98)" "(97 65 98)")
               ("/U+00E90" "(92 85 43 48 48 69 57 48)" "(233 48)")
               ("/Uab" "(85 85 97 98)" "(85 97 98)")
               ("/M+18140" "(77 43 49 56 49 52 48)" "(77 43 49 56 49 52 48)"))
        do (is (string-equal autocad (%codes-read :autocad-2022 text)) "AUTOCAD ~A" text)
           (is (string-equal bricscad (%codes-read :bricscad-v25 text)) "BRICSCAD ~A" text))
  (is (string-equal "(85 85 43 49 50)" (%codes-read :autocad-2022 "/U+12")))
  (is (string-equal "T" (%dialect-print :bricscad-v25 "(vl-catch-all-error-p (vl-catch-all-apply 'read (list (strcat \"\\\"\" (chr 92) \"U+12\\\"\"))))"))))

(test the-backslash-of-a-unicode-escape-as-printed
  ;; AutoCAD doesn't double it, BricsCAD does
  (loop for (dialect length) in '((:autocad-2022 "9") (:bricscad-v25 "10"))
        do (is (equal length (%dialect-print dialect "(strlen (vl-prin1-to-string (strcat (chr 92) \"U+00E9\")))")) "~A" dialect)
           (is (equal "7" (%dialect-print dialect "(strlen (vl-princ-to-string (strcat (chr 92) \"U+00E9\")))")) "~A" dialect)))

(defun %read-of (dialect text)
  "What READ gives for TEXT, where ' stands for the double quote and / for the backslash; the word error for an error."
  (%dialect-print dialect (format nil "((lambda (r) (if (vl-catch-all-error-p r) 'error r)) (vl-catch-all-apply 'read (list (vl-string-translate \"'/\" (strcat (chr 34) (chr 92)) \"~A\"))))"
                                  text)))

(test strings-that-do-not-end
  ;; probe-read-of-bad-texts.lsp
  (dolist (dialect '(:autocad-2022 :bricscad-v25))
    (loop for (text value)
            in '(("'abc" "error") ("'" "error") ("'ab/" "error") ("'ab/'" "error") ("(a 'abc)" "error") ("('a' 'b)" "error")
                 ("3 'abc" "3") ("a 'abc" "A") ("'x' 'abc" "\"x\"")
                 ("'a'b" "\"a\"") ("'a''b'" "\"a\"") ("(a 'x''y')" "(A \"x\" \"y\")") ("(a'b')" "(A \"b\")") ("('')" "(\"\")"))
          for got = (%read-of dialect text)
          do (is (string-equal value got) "~A ~A GIVES ~A" dialect text got)))
  (loop for (text value) in '(("'/U+12'" "error") ("'a/U+zz' 'b'" "error") ("3 '/U+12'" "3") ("('/U+12')" "error"))
        for got = (%read-of :bricscad-v25 text)
        do (is (string-equal value got) "~A GIVES ~A" text got)))
