(in-package #:clautolisp.autolisp-builtins-core.tests)

(in-suite autolisp-builtins-core-suite)

;;;; The rules of issues/closed/deferred-dialect-warning-rules-section-7.issue:
;;;; strict prints the line and signals, the other dialects but lax print it
;;;; once per (caller, function, tag); --portability-warning-mode chooses
;;;; between the two.

(defun %rules-run (dialect-name source &optional mode)
  "SOURCE under DIALECT-NAME, in the --portability-warning-mode MODE when one
is given: (values RESULT STDERR), RESULT (:ERROR CODE) for an error."
  (reset-autolisp-symbol-table)
  (let ((*error-output* (make-string-output-stream)))
    (values (handler-case
                (run-autolisp-string
                 source
                 :setup-fn (lambda (context)
                             (%install-cador-and-core context)
                             (when mode
                               (clautolisp.autolisp-runtime:set-portability-warning-mode
                                context mode)))
                 :dialect (clautolisp.autolisp-reader:find-autolisp-dialect dialect-name))
              (autolisp-runtime-error (condition)
                (list :error (clautolisp.autolisp-runtime:autolisp-runtime-error-code
                              condition))))
            (get-output-stream-string *error-output*))))

(defparameter +rules-divergence+ "(>= nil 1 \"a\")"
  "A comparison the two products answer differently.")

(test strict-prints-the-line-then-signals
  (multiple-value-bind (result stderr)
      (%rules-run :strict +rules-divergence+)
    (is (equal '(:error :non-portable-construct) result))
    (is (= 1 (%occurrences "[comparison-divergence]" stderr)) "~S" stderr))
  ;; every evaluation, not once
  (multiple-value-bind (result stderr)
      (%rules-run :strict (format nil "(setq n 0)
        (repeat 3 (if (vl-catch-all-error-p (vl-catch-all-apply '(lambda () ~A) nil)) (setq n (1+ n))))
        n" +rules-divergence+))
    (is (eql 3 result))
    (is (= 3 (%occurrences "[comparison-divergence]" stderr)) "~S" stderr)))

(test strict-signals-before-any-side-effect
  ;; the file OPEN was asked for with a non-portable encoding is not made
  (let ((path (namestring (merge-pathnames
                           (format nil "clautolisp-rules-~D.txt" (random 1000000))
                           (uiop:temporary-directory)))))
    (unwind-protect
         (progn
           (is (equal '(:error :non-portable-construct)
                      (%rules-run :strict (format nil "(open ~S \"w\" \"utf8\")" path))))
           (is (not (probe-file path))))
      (ignore-errors (delete-file path)))))

(test the-warn-mode-gives-strict-its-warnings-back
  (multiple-value-bind (result stderr)
      (%rules-run :strict (format nil "(repeat 3 ~A) (list (type vle-nth0) (let ((x 1)) x))"
                                  +rules-divergence+)
                  :warn)
    (is (equal 1 (second result)) "~S" result)
    (is (not (null (first result))))
    (is (= 1 (%occurrences "[comparison-divergence]" stderr)) "~S" stderr)
    (is (= 1 (%occurrences "[ext-bricscad-undocumented]" stderr)) "~S" stderr))
  ;; LISPSYS is back too
  (is (not (null (%rules-run :strict "(getvar \"LISPSYS\")" :warn)))))

(test the-error-mode-works-under-any-dialect-but-lax
  (dolist (dialect '(:autocad-2022 :bricscad-v26 :clautolisp))
    (is (equal '(:error :non-portable-construct)
               (%rules-run dialect +rules-divergence+ :error))
        "~S" dialect)
    ;; the operators of the other vendor stay: only strict is their absence
    (is (equal '(:error :non-portable-construct)
               (if (eq dialect :bricscad-v26)
                   (%rules-run dialect "(gc)" :error)
                   (%rules-run dialect "(vle-nth0 '(1))" :error)))
        "~S" dialect))
  (multiple-value-bind (result stderr) (%rules-run :lax +rules-divergence+ :error)
    (is (null result))
    (is (string= "" stderr))))

(test the-variable-silences-warnings-never-errors
  (let ((source (format nil "(setq *AUTOLISP-WARN-OUT-OF-DIALECT* nil) ~A"
                        +rules-divergence+)))
    (multiple-value-bind (result stderr) (%rules-run :clautolisp source)
      (is (null result))
      (is (string= "" stderr) "~S" stderr))
    (multiple-value-bind (result stderr) (%rules-run :strict source)
      (is (equal '(:error :non-portable-construct) result))
      (is (search "[comparison-divergence]" stderr) "~S" stderr))))

(test a-warning-is-printed-once-per-caller-function-and-tag
  (flet ((lines (source)
           (%occurrences "[comparison-divergence]"
                         (nth-value 1 (%rules-run :clautolisp source)))))
    ;; the same caller, two places, many turns
    (is (= 1 (lines "(defun f () (>= nil 1 \"a\") (>= nil 2 \"b\")) (repeat 5 (f))")))
    ;; two callers
    (is (= 2 (lines "(defun f () (>= nil 1 \"a\")) (defun g () (>= nil 1 \"a\")) (f) (g) (f) (g)")))
    ;; two functions
    (is (= 2 (lines "(defun f () (>= nil 1 \"a\") (> nil 1 \"a\")) (f) (f)")))
    ;; a LAMBDA is no caller: the DEFUN around it is
    (is (= 1 (lines "(defun f () (mapcar '(lambda (x) (>= nil x \"a\")) '(1 2)) (>= nil 1 \"a\")) (f)")))
    ;; the top level, outside any DEFUN
    (is (= 1 (lines "(>= nil 1 \"a\") (>= nil 1 \"a\")")))))

(test lispsys-does-not-exist-under-strict
  (multiple-value-bind (result stderr) (%rules-run :strict "(getvar \"LISPSYS\")")
    (is (null result))
    (is (string= "" stderr) "~S" stderr))
  (is (eq :error (first (%rules-run :strict "(setvar \"LISPSYS\" 1)"))))
  (is (not (null (%rules-run :clautolisp "(getvar \"LISPSYS\")")))))

(test warnings-about-a-result-never-signal
  ;; [encoding-replacement] reports what is lost, not a non-portable form
  (let ((path (namestring (merge-pathnames
                           (format nil "clautolisp-rules-~D.txt" (random 1000000))
                           (uiop:temporary-directory)))))
    (unwind-protect
         (multiple-value-bind (result stderr)
             (%rules-run :strict
                         (format nil "(setq *AUTOLISP-FILE-WRITE-ENCODING* \"windows-1252\" f (open ~S \"w\"))
                                      (write-line (chr 300) f) (close f) 7" path))
           (is (eql 7 result) "~S" result)
           (is (search "[encoding-replacement]" stderr) "~S" stderr))
      (ignore-errors (delete-file path)))))

(test the-lint-reports-everything-and-never-signals
  (let ((sink (make-string-output-stream)))
    (let ((clautolisp.autolisp-runtime:*enc-diagnostic-stream* sink))
      (is (not (consp (%rules-run :strict "(clal-lint-encoding-extensions
         '(progn (load \"a\" nil \"UTF-8\") (load \"b\" nil \"UTF-8\")))")))))
    (is (= 2 (%occurrences "[enc-extension-used]" (get-output-stream-string sink))))))

;;;; The families of the error catalogue (REPORT-VENDOR-DIVERGENCE). The rows of
;;;; the catalogue themselves are checked by %EDGE-ROWS; these are the tags.

(defparameter +catalogue-divergence-sources+
  '(("improper-list"       "(last '(1 . 2))")
    ("improper-list"       "(append '(1 . 2) '(3))")
    ("improper-list"       "(apply 'list '(1 . 2))")
    ("improper-list"       "(subst 1 2 '(2 . 3))")
    ("improper-list"       "(foreach x '(1 . 2) x)")
    ("improper-list"       "(foreach x 7 x)")
    ("improper-list"       "(vl-list->string '(97 . 98))")
    ("improper-list"       "(grvecs '(1 (0 0)))")
    ("real-for-integer"    "(nth 1.9 '(1 2))")
    ("real-for-integer"    "(substr \"abc\" 1.5)")
    ("real-for-integer"    "(rtos 1.0 2.0 2)")
    ("real-for-integer"    "(trans '(1 2 3) 0 1.0)")
    ("real-for-integer"    "(entmake '((0 . \"POINT\") (62 . 1.5) (10 0.0 0.0 0.0)))")
    ("only-argument"       "(+ nil)")
    ("only-argument"       "(strcat 1)")
    ("only-argument"       "(boole 0 5)")
    ("start-beyond-end"    "(vl-string-search \"a\" \"abc\" 4)")
    ("non-string-argument" "(vl-string-search 'b \"ABC\")")
    ("non-string-argument" "(vl-string-subst nil \"a\" \"b\")")
    ("repeated-character"  "(vl-string-translate \"aa\" \"xy\" \"a\")")
    ("unit-mode"           "(rtos 1.0 0 2)")
    ("unit-mode"           "(angtos 1.0 0 -1)")
    ("unit-mode"           "(distof \"1\" 9)")
    ("unit-mode"           "(distof \"1'\" 2)")
    ("nil-argument"        "(getvar nil)")
    ("nil-argument"        "(vl-symbol-value nil)")
    ("nil-argument"        "(vl-bb-ref nil)")
    ("nil-argument"        "(vl-doc-ref nil)")
    ("nil-argument"        "(startapp nil)")
    ("nil-argument"        "(setview nil)")
    ("integer-overflow"    "(* 65536 65536)")
    ("integer-overflow"    "(1+ 2147483647)")
    ("integer-overflow"    "(expt 2 31)")
    ("expt-domain"         "(expt 0 0)")
    ("expt-domain"         "(expt 2 -1)")
    ("expt-domain"         "(expt -8.0 0.5)")
    ("unknown-mode"        "(ssget \"BOGUS\")")
    ("unknown-mode"        "(osnap '(0 0) \"_bogus\")")
    ("trans-space"         "(trans '(1 2 3) 0 99)")
    ("trans-space"         "(trans '(1 2 3) 0 '(0 0 0))")
    ("command-alias"       "(command \"_L\" '(0 0) '(1 1) \"\")")
    ("command-refused"     "(command-s \"_NOSUCHCMD\")")
    ("entity-group"        "(entmake '((0 . \"POINT\") (62 . 999) (10 0.0 0.0 0.0)))")
    ("vl-exit-message"     "(vl-catch-all-apply 'vl-exit-with-error '(\"x\"))")
    ("result-order"        "(progn (vl-load-com) (vla-add (vla-get-layouts (vla-get-activedocument (vlax-get-acad-object))) \"AA\") (layoutlist) 1)")
    ("number-text"         "(angtof \"<45\" 0)")
    ("number-type"         "(max 3 2.0)")
    ("selection-filter"    "(ssget \"_X\" '((62 1)))")
    ("linetype-file"       "(vl-load-com) (setq n (vl-filename-mktemp \"lt\" nil \".lin\") f (open n \"w\")) (write-line \"*ONE,one dash\" f) (write-line \"A,1\" f) (close f) (vl-catch-all-apply 'vla-load (list (vla-get-linetypes (vla-get-activedocument (vlax-get-acad-object))) \"ONE\" n)) (vl-file-delete n)")
    ("curve-answer"        "(progn (entmake (list (cons 0 \"RAY\") (cons 100 \"AcDbEntity\") (cons 100 \"AcDbRay\") (list 10 1.0 1.0 0.0) (list 11 1.0 0.0 0.0))) (vlax-curve-getpointatparam (entlast) -1))")
    ("reactor-answer"      "(vlr-command-reactor nil nil)")
    ("namespace-answer"    "(vl-bb-set 'ns-x 'abc)")
    ("diesel-answer"       "(menucmd \"M=$(strlen,a,b)\")")
    ("member-value"        "(vlax-create-object nil)")
    ("automation-value"    "(vlax-variant-change-type (vlax-make-variant \"a\") 5)")
    ("file-answer"         "(open \"x\" \"\")")
    ("function-definition" "(defun f-without-body ())")
    ("string-place"        "(vl-filename-extension \".x\")")
    ("host-answer"         "(setcfg \"NoSuchSection/x\" \"v\")")
    ("host-answer"         "(cvunit 0 \"celsius\" \"kelvin\")")
    ("host-answer"         "(vl-registry-read \"NoRoot\\\\x\")")
    ("host-answer"         "(arxload \"nosuch\" 5)")
    ("host-answer"         "(vl-vbarun \"m\")")
    ("host-answer"         "(grtext 1 \"a\")")
    ("host-answer"         "(alloc 0)"))
  "(TAG SOURCE): what the two products answer differently.")

(test each-catalogue-family-is-reported
  (loop for (tag source) in +catalogue-divergence-sources+
        for bracketed = (format nil "[~A]" tag)
        for signals = (eq :error (clautolisp.autolisp-runtime:dialect-warning-severity
                                  (clautolisp.autolisp-runtime:find-dialect-warning tag)))
        do (dolist (dialect '(:clautolisp :autocad-2022 :bricscad-v27))
             (let ((stderr (nth-value 1 (%rules-run dialect source))))
               (is (= 1 (%occurrences bracketed stderr)) "~S ~A: ~S" dialect source stderr)))
           (is (= 0 (%occurrences "[" (nth-value 1 (%rules-run :lax source)))) "lax ~A" source)
           (multiple-value-bind (result stderr) (%rules-run :strict source)
             (is (= 1 (%occurrences bracketed stderr)) "strict ~A: ~S" source stderr)
             (is (eq signals (equal '(:error :non-portable-construct) result))
                 "strict ~A: ~S" source result))))

(test what-both-products-answer-alike-is-not-reported
  (dolist (source '("(last '(1 2))" "(append '(1) nil '(2))" "(foreach x nil x)"
                    "(subst 1 2 '(2 (2)))" "(nth 1 '(1 2 . 3))" "(+ 1.5)" "(boole 1 5)"
                    "(boole 0 1 2)" "(vl-string-search \"a\" \"abc\" 3)"
                    "(vl-string-subst \"x\" \"a\" \"abc\" 0)" "(rtos 1.5 2 2)"
                    "(angtos 1.0 0 2)" "(distof \"1.5\")" "(distof \"1'\" 4)" "(distof \"x\")"
                    "(expt 2 30)" "(expt 2 -2.0)" "(expt 0 1)" "(fix 3e9)" "(* 65536 65536.0)"
                    "(lsh 1 31)" "(max 1 2)" "(trans '(1 2 3) 0 1)" "(getvar \"CLAYER\")"
                    "(osnap '(0 0) \"_end\")" "(acad_strlsort '(\"b\" \"a\"))"
                    "(vl-string-translate \"aa\" \"xx\" \"a\")" "(alloc 5)"
                    "(vl-registry-read \"HKEY_CURRENT_USER\\\\Software\\\\none\")"
                    "(cvunit 1 \"inch\" \"mm\")" "(ssget \"_X\")"
                    "(progn (setq e (entmakex '((0 . \"LINE\") (10 0.0 0.0 0.0) (11 1.0 0.0 0.0))))
                            (setq d (entget e))
                            (entmod (subst '(10 5.0 5.0 0.0) (assoc 10 d) d))
                            (entmod (list (cons -1 e) '(62 . 3))))"))
    (multiple-value-bind (result stderr) (%rules-run :clautolisp source)
      (declare (ignore result))
      (is (string= "" stderr) "~A: ~S" source stderr))))

;;;; [vendor-crash]: what kills a CAD (B.4). Never run on a CAD again.

(defparameter +vendor-crash-sources+
  '(("(reverse '(1 . 2))" :bricscad-v27 (1))
    ("(command \"_LINE\" '(0 0) nil '(5 5) \"\")" :bricscad-v27 nil)
    ("(command-s \"_LINE\" \"pas-un-point\" \"\")" :autocad-2022 nil)
    ("(command-s \"_LAYER\" \"_S\" \"PCAT_NOPE_LAYER\" \"\")" :autocad-2022 nil)
    ("(command-s \"_CIRCLE\" '(0 0) -5)" :autocad-2022 nil)
    ("(progn (vl-load-com) (vla-objectidtoobject (vla-get-activedocument (vlax-get-acad-object)) 999999) nil)"
     :autocad-2022 (:error :automation-error))
    ("(progn (vl-load-com) (setq ms (vla-get-modelspace (vla-get-activedocument (vlax-get-acad-object))) o (vla-addpoint ms (vlax-3d-point 0.0 0.0 0.0))) (vla-swaporder (vla-addobject (vla-getextensiondictionary ms) \"ACAD_SORTENTS\" \"AcDbSortentsTable\") o o) nil)"
     :bricscad-v27 nil)
    ("(progn (vl-load-com) (setq d (vla-get-dimstyles (vla-get-activedocument (vlax-get-acad-object)))) (vla-copyfrom (vla-add d \"DVD\") (vla-add d \"DVE\")))"
     :bricscad-v27 nil))
  "(SOURCE DIALECT VALUE): SOURCE kills the product of DIALECT; VALUE is what it
gives there when only warnings are asked for.")

(test a-crash-of-the-product-is-an-error-under-its-dialect
  (loop for (source dialect value) in +vendor-crash-sources+
        do (dolist (name (list dialect :strict))
             (multiple-value-bind (result stderr) (%rules-run name source)
               (is (equal '(:error :non-portable-construct) result) "~S ~A: ~S" name source result)
               (is (= 1 (%occurrences "[vendor-crash]" stderr)) "~S ~A: ~S" name source stderr)))
           ;; the mode :warn goes on
           (multiple-value-bind (result stderr) (%rules-run dialect source :warn)
             (is (equal value result) "~A: ~S" source result)
             (is (= 1 (%occurrences "[vendor-crash]" stderr)) "~A: ~S" source stderr))
           ;; the variable does not cancel the error
           (is (equal '(:error :non-portable-construct)
                      (%rules-run dialect (format nil "(setq *AUTOLISP-WARN-OUT-OF-DIALECT* nil) ~A"
                                                  source))))
           ;; elsewhere: the line, and what the dialect does
           (dolist (name (list :clautolisp (if (eq dialect :autocad-2022) :bricscad-v27 :autocad-2022)))
             (multiple-value-bind (result stderr) (%rules-run name source)
               (is (not (equal '(:error :non-portable-construct) result)) "~S ~A" name source)
               (is (= 1 (%occurrences "[vendor-crash]" stderr)) "~S ~A: ~S" name source stderr)))
           (is (not (search "[vendor-crash]" (nth-value 1 (%rules-run :lax source)))))))

(test what-does-not-kill-a-cad-is-not-reported-as-a-crash
  (dolist (source '("(reverse '(1 2))" "(reverse nil)"
                    "(command nil)" "(command \"_LINE\" '(0 0) '(1 1) \"\")"
                    "(command \"_LINE\" \"pas-un-point\" \"\")"
                    "(command-s \"_LINE\" '(0 0) '(1 1) '(2 0) \"_C\")"
                    "(command-s \"_LINE\" '(0 0) '(1 1) \"_U\" \"\")"
                    "(command-s \"_LINE\" \"_end\" '(1 1) \"\")"
                    "(command-s \"_LINE\" '(0 0) \"@1<45\" \"\")"
                    "(command-s \"_CIRCLE\" '(0 0) 5)"
                    "(command-s \"_CIRCLE\" \"_3P\" '(0 0) '(1 1) '(2 0))"
                    "(command-s \"_LAYER\" \"_S\" \"0\" \"\")"))
    (dolist (dialect '(:autocad-2022 :bricscad-v27))
      (is (not (search "[vendor-crash]" (nth-value 1 (%rules-run dialect source))))
          "~S ~A" dialect source))))

(test a-circle-of-a-negative-radius-is-not-drawn
  (is (null (%rules-run :clautolisp "(command \"_CIRCLE\" '(0 0) -5) (entlast)")))
  (is (not (null (%rules-run :clautolisp "(command \"_CIRCLE\" '(0 0) 5) (entlast)")))))

(test a-load-that-ends-in-a-read-error-may-kill-bricscad-later
  (let ((path (namestring (merge-pathnames
                           (format nil "clautolisp-rules-~D.lsp" (random 1000000))
                           (uiop:temporary-directory)))))
    (unwind-protect
         (progn
           (with-open-file (out path :direction :output :if-exists :supersede)
             (write-string "(setq v 1" out))
           (dolist (dialect '(:bricscad-v27 :autocad-2022 :clautolisp :strict))
             (multiple-value-bind (result stderr)
                 (%rules-run dialect (format nil "(load ~S)" path))
               ;; its own error, not the one of the warning
               (is (eq :error (first result)) "~S" result)
               (is (not (eq :non-portable-construct (second result))))
               (is (= (if (eq dialect :bricscad-v27) 1 0)
                      (%occurrences "[vendor-crash]" stderr))
                   "~S: ~S" dialect stderr))))
      (ignore-errors (delete-file path)))))

;;;; [character-code] (A.1).

(defparameter +measured-character-codes+
  ;; probe-chr-codes.lsp, LISPSYS 0, 2026-12-23
  '((128 128 128) (150 150 150) (255 255 255) (256 0 65) (257 1 97) (300 44 73)
    (321 65 76) (338 82 140) (352 96 138) (376 120 159) (402 146 131) (512 0 512)
    (913 145 913) (945 177 97) (1046 22 1046) (1078 54 1078) (8211 19 150)
    (8217 25 146) (8364 172 128) (8482 34 153) (9608 136 166) (12354 66 12354)
    (20013 45 20013) (65279 255 65279) (65535 255 65535) (65536 0 0) (65537 1 1)
    (65601 65 65) (65836 44 73) (128512 0 62976) (-1 255 65535) (-200 56 88)
    (-256 0 65280) (-300 212 65236) (-65536 0 0) (-65471 65 65))
  "(CODE AUTOCAD BRICSCAD): (ascii (chr CODE)) on AutoCAD 2022 and on BricsCAD
V25 and V27 for Windows; VL-LIST->STRING signals on AutoCAD past 255.")

(test character-codes-as-measured-and-reported
  (loop for (code autocad bricscad) in +measured-character-codes+
        do (loop for (dialect . value) in `((:autocad-2022 . ,autocad) (:bricscad-v27 . ,bricscad))
                 do (multiple-value-bind (result stderr)
                        (%rules-run dialect (format nil "(setvar \"LISPSYS\" 0) (ascii (chr ~D))" code))
                      (is (eql value result) "~S ~D: ~S" dialect code result)
                      (is (eq (/= autocad bricscad)
                              (not (null (search "[character-code]" stderr))))
                          "~S ~D: ~S" dialect code stderr))
                    (multiple-value-bind (result stderr)
                        (%rules-run dialect (format nil "(setvar \"LISPSYS\" 0) (vl-string->list (vl-list->string '(~D)))" code))
                      (if (and (eq dialect :autocad-2022) (not (<= 0 code 255)))
                          (is (eq :error (first result)) "~D: ~S" code result)
                          (is (equal (list value) result) "~S ~D: ~S" dialect code result))
                      (is (eq (not (<= 0 code 255))
                              (not (null (search "[character-code]" stderr))))
                          "~S ~D: ~S" dialect code stderr)))))

(test a-character-code-is-data-for-strict
  (multiple-value-bind (result stderr) (%rules-run :strict "(ascii (chr 300))")
    (is (eql 300 result))
    (is (search "a character of code 44 on AutoCAD, a character of code 73 on BricsCAD" stderr)
        "~S" stderr))
  (is (string= "" (nth-value 1 (%rules-run :strict "(ascii (chr 233))"))))
  (is (search "[character-code]" (nth-value 1 (%rules-run :clautolisp "(chr 65601)"))))
  (is (string= "" (nth-value 1 (%rules-run :lax "(chr 300)")))))
