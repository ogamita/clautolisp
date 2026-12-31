(defpackage #:clautolisp.alv.tests
  (:use #:cl #:clautolisp.alv)
  (:export #:run-tests))
(in-package #:clautolisp.alv.tests)

(defun check (truth description)
  (unless truth (error "ALV test failed: ~A" description)))

(defun refs (analysis name kind)
  (remove-if-not (lambda (occurrence)
                   (and (string-equal name (occurrence-name occurrence))
                        (eq kind (occurrence-kind occurrence))))
                 (analysis-occurrences analysis)))

(defun test-report-order ()
  (let* ((index (analyze-string "(if t 1 2 3) )" :path "shapes.lsp"))
         (report (with-output-to-string (out) (write-unix-report index out))))
    (check (< (search "ALV-SYN-003" report) (search "ALV-READ-105" report))
           "report orders parsed-prefix findings before the later reader error"))
  (let* ((dir (asdf:system-source-directory "autolisp-validation"))
         (a (merge-pathnames "tests/absent-a.lsp" dir))
         (z (merge-pathnames "tests/absent-z.lsp" dir))
         (index (analyze-files (list z a)))
         (report (with-output-to-string (out) (write-unix-report index out))))
    (check (equal (analysis-units index) (mapcar #'namestring (list z a)))
           "report sorting preserves input order")
    (check (< (search (namestring a) report) (search (namestring z) report))
           "file diagnostics sorted by source path")
    (check (search "[ALV-INPUT]" report) "missing input has an operational finding")))

(defun test-source-decoding ()
  (uiop:with-temporary-file (:pathname path :stream stream :direction :output
                             :element-type '(unsigned-byte 8))
    ;; BOM, comment with a literal replacement character, then CRLF.
    (write-sequence #(239 187 191 59 239 191 189 13 10) stream)
    (finish-output stream)
    (check (null (analysis-diagnostics (analyze-files (list path))))
           "valid UTF-8 including a literal replacement character")
    (write-sequence #(59 32 255) stream)
    (finish-output stream)
    (let* ((index (analyze-files (list path path)))
           (report (with-output-to-string (out) (write-unix-report index out))))
      (check (= 2 (length (analysis-units index))) "preserve repeated source units")
      (check (= 2 (length (analysis-diagnostics index))) "retain raw findings")
      (check (= 1 (count #\Newline report)) "report identical findings once")
      (check (and (search "UTF-8" report) (search "byte offset 11" report))
             "decode error identifies the encoding and zero-based offset")
      (check (= 2 (exit-status index :profile "syntax-preview"))
             "a decoding failure makes the preview incomplete"))))

(defun test-direct-calls ()
  (flet ((ids (text &optional (dialect "strict"))
           (mapcar #'finding-id (analysis-diagnostics (analyze-string text :dialect dialect)))))
    (dolist (text '("(defun f (a / x) a) (F)"
                    "(defun f () nil) (f 1)"
                    "(defun f (x) x) (defun g () (f)) (g)"
                    "(defun f (x) x) (defun f () nil) (f 1)"
                    "(defun f (x) x) (f (sqrt 1 2))"
                    "(cons 1)"
                    "(list (car) 2)"
                    "(defun f (a) a) (defun h (/ f) (setq f nil)) (h) (f)"
                    "(sqrt 1 2)"))
      (check (equal (ids text) '("ALV-CALL-002")) text))
    (dolist (text '("(defun f (x / tmp) x) (f 1)"
                    "(defun f (x) x) (setq f nil) (f)"
                    "(defun f (x) x) (defun g (/ f) (setq f nil) (h)) (defun h () (f)) (g)"
                    "(defun f (x) x) (defun g (f) (f)) (g nil)"
                    "(defun f (x) x) (defun unused () (f))"
                    "(f) (defun f (x) x)"
                    "(defun f (x) x) (unknown (f)) (f)"
                    "(defun f (x) x) (if flag (setq f nil)) (f)"
                    "(defun f (x) x) '(f) (quote (f))"
                    "(defun f () (f)) (f)"
                    "(defun g (/ sqrt) (h)) (defun h () (sqrt)) (g)"
                    "(list (car nil) (cdr nil) (cons 1 nil) (strlen) (sqrt 4))"
                    "(defun sqrt () 1) (sqrt)"))
      (check (null (ids text)) text))
    (check (null (ids "(sqrt 1 2)" "autocad-2022")) "no unverified vendor builtin"))
  (let* ((index (analyze-string "(defun h () (setq x nil) x) (defun g (/ x) (h) x) (g) (g)"))
         (cells (loop for use in (analysis-resolutions index)
                      when (string= "X" (occurrence-name (resolution-occurrence use)))
                        collect (resolution-cell use))))
    (check (= 6 (length cells)) "callee writes, callee and caller reads for two invocations")
    (check (and (first cells) (eq (first cells) (second cells)) (eq (first cells) (third cells))
                (not (eq (first cells) (fourth cells))))
           "NIL write stays in caller frame, invocations have distinct cells"))
  (let* ((index (analyze-string "(defun h () x) (defun g (x) (h)) (setq x nil) (g 1) (h)"))
         (uses (remove-if-not (lambda (use)
                                (string= "X" (occurrence-name (resolution-occurrence use))))
                              (analysis-resolutions index))))
    (check (equal (mapcar #'resolution-origin uses) '(:namespace :frame :namespace))
           "caller parameter shadows namespace only for the dynamic extent")
    (check (eq (resolution-cell (first uses)) (resolution-cell (third uses)))
           "return restores the outer cell")
    (check (eq :parameter (binding-kind (abstract-cell-declaration (resolution-cell (second uses)))))
           "free read resolves to caller parameter"))
  (let* ((paths (loop for name in '("tests/phase1-a.lsp" "tests/phase1-b.lsp")
                      collect (asdf:system-relative-pathname "autolisp-validation" name)))
         (index (analyze-files paths)))
    (check (null (analysis-resolutions index)) "definitions alone do not invoke their bodies")))

(defun test-branch-calls ()
  (flet ((findings (source)
           (mapcar #'finding-id (analysis-diagnostics (analyze-string source)))))
    (dolist (text '("(if flag (sqrt) (sqrt 1))"
                    "(if nil (car) (cons 1))"
                    "(defun f (x) x) (if (> x 0) (f) (f 1))"
                    "(if (not nil) (car) (sqrt))"
                    "(if flag (setq x 0) (setq x 1)) (if x (car) (sqrt))"
                    "(if flag (setq other 1)) (sqrt)"
                    "(if flag (defun f (x) x) (defun f (y / tmp) y)) (f)"
                    "(cond (nil (sqrt)) (flag (car)) (t (cons 1 nil)))"
                    "(cond ((setq x nil) (car)) (t (setq y 1) (sqrt)))"
                    "(cond (flag (defun f (x) x)) (t (defun f (y) y))) (f)"
                    "(defun h () (if x (sqrt) (car))) (defun g (/ x) (h)) (g)"
                    "(defun g (/ x) (if flag (setq x 1)) (if x (car))) (g)"
                    "(defun g (/ x) (cond (flag (setq x 1)) (t (if x (sqrt)))) (car)) (g)"))
      (check (equal (findings text) '("ALV-CALL-002")) text))
    (dolist (text '("(if nil (sqrt)) (if 0 1 (car))"
                    "(cond (nil (car)) (t) ((sqrt) (cons)))"
                    "(if (null nil) 1 (sqrt))"
                    "(if (cond (flag 0) (t 1)) 1 (car))"
                    "(if (cond (flag) (t 1)) 1 (car))"
                    "(defun g (x) (if x (if (not x) (car)) (if x (sqrt)))) (g flag)"
                    "(defun g (x) (cond (x 1) (x (car)))) (g flag)"
                    "(if (quote nil) (car)) (if '() (sqrt))"
                    "(defun g (/ x) (if (not x) 1 (car))) (g)"
                    "(if flag (defun f (x) x) (defun f () 1)) (f 1 2)"
                    "(cond (flag (defun f (x) x))) (f)"
                    "(defun f (x) x) (cond (flag (setq f nil))) (f)"
                    "(defun h () (if x (sqrt))) (defun g (/ x) (h)) (g)"
                    "(defun h () (cond (x (sqrt)))) (defun g (x) (h)) (g nil)"
                    "(defun g (/ x) (if flag (setq x nil) (setq x nil)) (if x (car))) (g)"
                    "(defun g (/ sqrt) (if flag (sqrt) (cond (t (sqrt))))) (g)"
                    "(defun g (/ x) (if flag (setq x 1) (if x (car)))) (g)"
                    "(if flag (unknown) 1) (sqrt)"))
      (check (null (findings text)) text)))
  (let* ((index (analyze-string
                 "(defun h () (cond (flag (setq x nil)) (t x))) (defun g (/ x) (h) x) (g)"))
         (cells (loop for use in (analysis-resolutions index)
                      when (string= "X" (occurrence-name (resolution-occurrence use)))
                        collect (resolution-cell use))))
    (check (and (= 3 (length cells)) (first cells)
                (every (lambda (cell) (eq cell (first cells))) cells))
           "both branch paths and the caller retain the same dynamic cell")))

(defun test-loop-calls ()
  (flet ((ids (text)
           (mapcar #'finding-id (analysis-diagnostics (analyze-string text)))))
    (dolist (text '("(repeat)" "(while)" "(foreach x)" "(foreach)"))
      (check (equal (ids text) '("ALV-SYN-003")) text))
    (dolist (text '("(while flag (sqrt))"
                    "(while (cons 1) nil)"
                    "(setq x t) (while x (setq x nil)) (if x nil (car))"
                    "(while flag (setq other 1)) (sqrt)"
                    "(repeat 2 (car))"
                    "(repeat n (cons))"
                    "(repeat (sqrt) nil)"
                    "(defun f (x) x) (repeat 1 (defun f () nil)) (f 1)"
                    "(defun g (/ x) (repeat 2 (if x (car)) (setq x t))) (g)"
                    "(foreach x '(nil 1) (if x (sqrt)))"
                    "(foreach x (list nil 1) (if x (sqrt)))"
                    "(foreach x items (car))"
                    "(foreach x (cons) nil)"
                    "(defun h () (if x (car))) (defun g (/ x) (foreach x '(1) (h)) (h)) (g)"
                    "(defun f (x) x) (foreach f '(1) (setq f nil)) (f)"
                    "(defun h () (setq x t)) (defun g (/ x) (repeat 1 (h)) (if x (car))) (g)"
                    "(repeat 1000000000 (setq x 1)) (sqrt)"))
      (check (equal (ids text) '("ALV-CALL-002")) text))
    (dolist (text '("(while nil (car)) (repeat 0 (car)) (foreach x nil (car))"
                    "(while flag (setq flag nil)) (if flag (car))"
                    "(while (setq flag nil) (car)) (if flag (sqrt))"
                    "(defun g (x) (while x (setq x nil)) (if x (car))) (g flag)"
                    "(defun f (x) x) (while flag (setq f nil)) (f)"
                    "(defun f (x) x) (repeat n (setq f nil)) (f)"
                    "(defun f (x) x) (foreach x items (setq f nil)) (f)"
                    "(defun f (x) x) (foreach f '(nil) (f))"
                    "(defun h () (setq x t)) (defun g (/ x) (foreach x '(nil) (h)) (if x (car))) (g)"
                    "(setq x nil) (foreach x (list x) (if x (sqrt)))"
                    "(if (repeat 1 nil) (car)) (if (foreach i '(1 nil) i) (sqrt))"
                    "(foreach x (list) (car))"
                    "(foreach x '(nil) (foreach x '(1) (if x nil (car))) (if x (sqrt)))"
                    "(foreach i '((car) (sqrt)) i)"))
      (check (null (ids text)) text)))
  (let ((index (analyze-string "(setq x nil) (repeat 1000000 (setq x (not x)))")))
    (check (and (analysis-incomplete-p index)
                (= 2 (exit-status index :profile "calls-preview")))
           "a non-stabilizing loop cannot report a clean preview"))
  (let* ((index (analyze-string "(foreach x (list x) (foreach x (list x) x) x)"))
         (bindings (mapcar #'occurrence-binding (refs index "X" :read))))
    (check (and (= 4 (length bindings)) (null (first bindings))
                (eq :iteration (binding-kind (second bindings)))
                (not (eq (second bindings) (third bindings)))
                (eq (second bindings) (fourth bindings)))
           "nested FOREACH sequence precedes its binding and restores the outer one"))
  (let ((text "(defun f (x) x) (if (foreach i '(1)) (f))"))
    (check (null (analysis-diagnostics (analyze-string text :dialect "autocad-2022")))
           "bodyless FOREACH is NIL on AutoCAD")
    (check (equal '("ALV-CALL-002")
                  (mapcar #'finding-id
                          (analysis-diagnostics (analyze-string text :dialect "bricscad-v26"))))
           "bodyless FOREACH returns its nonempty list on BricsCAD"))
  (let* ((index (analyze-string
                 "(defun h () x) (defun g (/ x) x (foreach x '(1) (h) (setq x nil)) x) (g)"))
         (cells (loop for use in (analysis-resolutions index)
                      when (string= "X" (occurrence-name (resolution-occurrence use)))
                        collect (resolution-cell use))))
    (check (and (= 5 (length cells)) (first cells) (second cells)
                (eq (first cells) (fifth cells)) (not (eq (first cells) (second cells)))
                (eq (second cells) (third cells)) (eq (second cells) (fourth cells)))
           "FOREACH binds a temporary cell shared by the body and callees")))

(defun run-tests ()
  (dolist (text '("(defun f (x) (if x (f nil) (sqrt))) (f t)"
                  "(defun a (x) (if x (b) (car))) (defun b () (a nil)) (a t)"
                  "(defun f (x) (if x (f x)) (sqrt)) (f flag)"))
    (check (equal '("ALV-CALL-002") (mapcar #'finding-id (analysis-diagnostics (analyze-string text))))
           "recursive calls preserve unrelated signatures and explore base cases"))
  (check (null (analysis-diagnostics
                (analyze-string "(defun f (x) (if x (f nil) (setq sqrt nil))) (f t) (sqrt)")))
         "recursive global write invalidates a signature")
  (flet ((ids (text dialect)
           (mapcar #'finding-id (analysis-diagnostics (analyze-string text :dialect dialect)))))
    (check (equal '("ALV-CALL-002") (ids "(defun f (a &rest r / x) r) (f)" "bricscad-v26"))
           "mandatory parameters precede rest")
    (check (null (ids "(defun f (a &rest r / x) r) (f 1) (f 1 2 3)" "clautolisp"))
           "rest accepts any excess")
    (check (equal '("ALV-SYN-002") (ids "(defun f (&rest a b) a)" "lax")) "extra rest parameter")
    (check (equal '("ALV-DIA-103") (ids "(defun f (&rest a) a)" "autocad-2022")) "rest portability")
    (check (equal '("ALV-CALL-002")
                  (ids "(defun h (x) x) (defun f (&rest r) (if r (h))) (f) (f 1)" "clautolisp"))
           "empty rest is NIL and extra arguments form a list"))
  (dolist (case '(("autocad-2026" "(sqrt 1 2)" 1)
                  ("bricscad-v26" "(terpri stream)" 1)
                  ("clautolisp" "(terpri stream)" 0)
                  ("lax" "(terpri stream other)" 1)
                  ("strict" "(substr s 1 2 3)" 1)
                  ("strict" "(substr s 1) (substr s 1 2)" 0)
                  ("strict" "(defun substr () 1) (substr)" 0)
                  ("strict" "(defun g (/ substr) (substr)) (g)" 0)))
    (destructuring-bind (dialect text expected) case
      (check (= expected (length (analysis-diagnostics (analyze-string text :dialect dialect))))
             text)))
  (let ((text "(defun h () (setq result x)) (defun g (/ x) (h)) (g) missing"))
    (check (null (analysis-diagnostics (analyze-string text))) "declaration policy is opt-in")
    (check (equal '("ALV-BIND-002" "ALV-BIND-001")
                  (mapcar #'finding-id (analysis-diagnostics
                                        (analyze-string text :require-declarations t))))
           "only namespace writes and unsupplied reads need declarations")
    (check (null (analysis-diagnostics (analyze-string text :require-declarations t
                                                      :globals '("result" "Missing"))))
           "declared globals and caller locals are accepted"))
  (dolist (case '(("(" "ALV-READ-003") ("'" "ALV-READ-107") (";| open" "ALV-READ-108")
                  ("(1 x)" "ALV-SYN-001") ("(f . 1)" "ALV-SYN-101")
                  ("(defun f (x / X) x)" "ALV-SYN-103") ("(defun f (x / / y) x)" "ALV-SYN-102")
                  ("(foreach 3 nil)" "ALV-SYN-104") ("(setq a)" "ALV-SYN-106")
                  ("(cond 3)" "ALV-SYN-107") ("(cond ())" "ALV-SYN-107")))
    (check (equal (list (second case))
                  (mapcar #'finding-id (analysis-diagnostics (analyze-string (first case)))))
           (first case)))
  (uiop:with-temporary-file (:pathname path :stream stream :direction :output
                             :element-type '(unsigned-byte 8))
    (write-sequence #(239 187 191 59 195 169 13 10 40 99 97 114 41) stream)
    (finish-output stream)
    (let ((finding (first (analysis-diagnostics (analyze-files (list path))))))
      (check (and (= 8 (finding-byte-start finding)) (= 13 (finding-byte-end finding)))
             "byte span counts BOM, CRLF and multibyte characters")))
  (uiop:with-temporary-file (:pathname path :stream stream :direction :output
                             :element-type '(unsigned-byte 8))
    (write-sequence #(255 254 40 0 99 0 97 0 114 0 41 0) stream)
    (finish-output stream)
    (let ((finding (first (analysis-diagnostics (analyze-files (list path))))))
      (check (and (= 2 (finding-byte-start finding)) (= 12 (finding-byte-end finding)))
             "UTF-16LE BOM selects the encoding"))
    (check (equal "ALV-READ-101"
                  (finding-id (first (analysis-diagnostics
                                      (analyze-files (list path) :external-format :utf-8)))))
           "explicit encoding conflict"))
  (check (equal "0.565" (registry-revision)) "embedded registry revision")
  (check (= 2 (rule-revision "ALV-CALL-002")) "signature rule revision")
  (dolist (text '("#.(error 1)" "(alv-policy :schema 1 :schema 1)"
                  "(alv-policy :schema 1 :rules ((\"UNKNOWN\" :level :off)))"
                  "(alv-policy :schema 1 :rules ((\"ALV-CALL-002\" :level :bogus)))"
                  "(alv-policy :schema 1 :rules ((\"ALV-CALL-002\" :level :off) (\"ALV-CALL-002\" :level :off)))"))
    (check (handler-case (progn (parse-policy text) nil) (error () t)) "invalid policy rejected"))
  (check (parse-policy "(alv-policy :schema 1 :globals (\"foo\") :rules ((\"ALV-CALL-002\" :level :warning)))")
         "valid policy")
  (dolist (case '(("(setq x 1)" 0) ("(car)" 1) ("(vendor-call)" 2)
                  ("(defun id (x) x) (id 1)" 0)
                  ("(defun f () (f)) (f)" 2) ("(if nil (unknown) 1)" 0)))
    (check (= (second case) (exit-status (analyze-string (first case)))) (first case)))
  (check (= 2 (exit-status (analyze-string "(car)" :check-calls nil)))
         "syntax-only index cannot pass correctness")
  (dolist (case '(("9223372036854775808" "ALV-READ-004") ("." "ALV-READ-106")
                  ("\"abc" "ALV-READ-104") ("\"x\\u+12\"" "ALV-READ-103")))
    (check (find (second case) (analysis-diagnostics
                                (analyze-string (first case) :dialect "bricscad-v26"))
                 :key #'finding-id :test #'equal) (second case)))
  (let ((index (analyze-string "")))
    (clautolisp.alv::reader-finding
     index (clautolisp.autolisp-reader.internal:make-diagnostic
            :code :unexpected-token :severity :error :message "Unexpected token") "test")
    (check (equal "ALV-READ-002" (finding-id (first (analysis-diagnostics index))))
           "unexpected token adapter"))
  (test-loop-calls)
  (test-branch-calls)
  (test-direct-calls)
  (test-report-order)
  ;; Force an internal reporting error without adding a test option to the CLI.
  (let ((path (namestring (asdf:system-relative-pathname
                            "autolisp-validation" "tests/phase1-a.lsp"))))
    (dolist (debug '(t nil))
      (let* ((clautolisp.alv::*phase-rules* 1)
             (*standard-output* (make-broadcast-stream))
             (log (with-output-to-string (*error-output*)
                    (check (= 2 (main (append (when debug '("--debug"))
                                             (list "--format" "json" path))))
                           "internal error status"))))
        (check (search "alva: error:" log) "internal failure reported")
        (check (eq debug (not (null (search "Backtrace:" log)))) "opt-in backtrace")
        (when debug
          (check (search "SELECTED-RULES" log :test #'char-equal) "stack before unwind")))))
  (test-source-decoding)
  (let* ((index (analyze-string
                 "(defun helper () offset) (defun caller (offset) (helper))"))
         (read-reference (first (refs index "OFFSET" :read))))
    (check (= 2 (length (analysis-definitions index))) "two definitions")
    (check (eq :dynamic-or-global (occurrence-resolution read-reference)) "free read remains dynamic")
    (check (not (occurrence-binding read-reference)) "no lexical capture")
    (check (null (analysis-diagnostics index)) "no false finding"))
  (let* ((index (analyze-string
                 "(defun child () (setq scratch 7)) (defun main (/ scratch) (child) scratch)"))
         (write-reference (first (refs index "SCRATCH" :write)))
         (read-reference (first (refs index "SCRATCH" :read))))
    (check (eq :dynamic-or-global (occurrence-resolution write-reference)) "free write not assumed global")
    (check (eq :current-frame-candidate (occurrence-resolution read-reference)) "local read")
    (check (eq :local (binding-kind (occurrence-binding read-reference))) "slash local"))
  (let* ((index (analyze-string "(defun f (/ op) (setq op '((x) (+ x 1))) (op 4))"))
         (write-reference (first (refs index "OP" :write))) (call-reference (first (refs index "OP" :call))))
    (check (eq (occurrence-binding write-reference) (occurrence-binding call-reference)) "one Lisp-1 binding candidate")
    (check (eq (occurrence-symbol-record write-reference) (occurrence-symbol-record call-reference))
           "read/write/call share a name record")
    (check (null (refs index "+" :call)) "quoted callable list is inert until flow resolves it"))
  (let ((index (analyze-string "(defun f (offset) (quote offset) 'offset \"offset\")")))
    (check (null (refs index "OFFSET" :read)) "quote and string are not reads"))
  (let ((index (analyze-string "(defun outer (/ x) (defun inner () x))")))
    (check (eq :dynamic-or-global (occurrence-resolution (first (refs index "X" :read))))
           "nested function has no lexical capture"))
  (let ((index (analyze-string "(if t 4 5 6) (setq 2 3) (defun f 9 2)" :path "fixture.lsp")))
    (check (equal (mapcar #'finding-id (analysis-diagnostics index))
                  '("ALV-SYN-003" "ALV-SYN-004" "ALV-SYN-002")) "three shape findings")
    (check (= 1 (exit-status index :profile "syntax-preview")) "syntax failure")
    (check (= 1 (exit-status index)) "syntax error blocks invocation analysis")
    (let ((report (with-output-to-string (out) (write-unix-report index out))))
      (check (search "fixture.lsp:1:1: error:" report) "Unix span")))
  (let ((index (analyze-string "(if t 4) (quote (if t 1 2 3)) (unknown (if t 1 2 3))")))
    (check (null (analysis-diagnostics index)) "optional else, data and unknown macro context")
    (check (= 0 (exit-status index :profile "syntax-preview")) "explicit bounded preview")
    (check (= 2 (exit-status index)) "no false full-profile pass"))
  (let ((index (analyze-string "(setq x 1) )")))
    (check (find "ALV-READ-105" (analysis-diagnostics index) :key #'finding-id :test #'string=)
           "reader error mapped")
    (check (refs index "X" :write) "parsed prefix retained"))
  (let* ((index (analyze-string "(defun f (x) x) (setq f 9) (f 1)"))
         (definition (first (refs index "F" :definition-write)))
         (write-reference (first (refs index "F" :write)))
         (call-reference (first (refs index "F" :call))))
    (check (eq (occurrence-symbol-record definition) (occurrence-symbol-record write-reference))
           "DEFUN and SETQ target same name record")
    (check (eq (occurrence-symbol-record write-reference) (occurrence-symbol-record call-reference))
           "no separate function namespace"))
  (let ((index (analyze-string "(unknown (setq x 1))")))
    (check (eq :unknown-syntax-context
               (occurrence-certainty (first (refs index "X" :write))))
           "unresolved macro argument remains syntactic candidate"))
  (let* ((first-path (asdf:system-relative-pathname "autolisp-validation" "tests/phase1-a.lsp"))
         (second-path (asdf:system-relative-pathname "autolisp-validation" "tests/phase1-b.lsp"))
         (index (analyze-files (list first-path second-path))))
    (check (= 2 (length (analysis-units index))) "ordered two-file inputs")
    (check (equal (mapcar #'definition-name (analysis-definitions index)) '("HELPER" "CALLER"))
           "definitions retained in file order")
    (check (null (analysis-diagnostics index)) "multi-file syntax"))
  (let* ((index (analyze-string "(defun helper () x) (defun caller (/ x) (helper))"))
         (helper (make-frame-for-definition (first (analysis-definitions index))))
         (caller (make-frame-for-definition (second (analysis-definitions index))))
         (namespace (make-hash-table :test 'equal))
         (outer (make-abstract-cell :value 42 :value-known-p t)))
    (setf (gethash "X" namespace) outer)
    (multiple-value-bind (cell origin)
        (resolve-dynamic-cell "X" (list helper caller) namespace :complete-chain-p t)
      (check (eq origin :frame) "inherited dynamic local")
      (check (and (abstract-cell-value-known-p cell) (null (abstract-cell-value cell)))
             "slash local starts as known NIL")
      (write-abstract-cell-value cell 7)
      (check (eq cell (resolve-dynamic-cell "X" (list caller) namespace :complete-chain-p t))
             "callee write and caller read are the same cell")
      (check (= 42 (abstract-cell-value outer)) "outer value not modified"))
    (check (eq outer (resolve-dynamic-cell "X" nil namespace :complete-chain-p t))
           "popping frame exposes prior namespace value")
    (check (eq :unknown (nth-value 1 (resolve-dynamic-cell "X" (list helper) namespace)))
           "unseen caller can shadow known namespace name")
    (check (eq :absent (nth-value 1 (resolve-dynamic-cell
                                   "MISSING" nil namespace :complete-chain-p t
                                   :complete-namespace-p t)))
           "known absence is internal provenance")
    (multiple-value-bind (cell origin)
        (resolve-dynamic-cell "X" (list caller) namespace :complete-chain-p t)
      (check (eq origin :frame) "caller cell before NIL write")
      (write-abstract-cell-value cell nil)
      (check (equal (multiple-value-list
                     (read-dynamic-value "X" (list helper caller) namespace
                                         :complete-chain-p t))
                    '(nil t :frame))
             "writing NIL retains the shadowing frame")
      (check (equal (multiple-value-list
                     (read-dynamic-value "MISSING" nil namespace
                                         :complete-chain-p t :complete-namespace-p t))
                    '(nil t :absent))
             "missing name and NIL local have identical value projections")
      (check (equal (multiple-value-list
                     (abstract-boundp-result "X" (list helper caller) namespace
                                            :complete-chain-p t))
                    '(nil t))
             "BOUNDP false for a NIL-valued local")
      (check (equal (multiple-value-list
                     (abstract-boundp-result "MISSING" nil namespace
                                            :complete-chain-p t :complete-namespace-p t))
                    '(nil t))
             "BOUNDP false for absent name")
      (check (equal (multiple-value-list
                     (abstract-boundp-result nil nil namespace))
                    '(nil t))
             "distinguished NIL is not a symbol")
      (check (equal (multiple-value-list
                     (abstract-boundp-result "X" nil namespace :complete-chain-p t))
                    '(t t))
             "popping frame exposes non-NIL global")
      (check (equal (multiple-value-list
                     (read-dynamic-value "X" (list helper) namespace))
                    '(nil nil :unknown))
             "unknown caller does not become known NIL")
      (check (equal (multiple-value-list
                     (abstract-boundp-result "X" (list helper) namespace))
                    '(nil nil))
             "unknown value does not prove BOUNDP false")))
  (let ((index (analyze-string "(defun f (/ x) (setq x nil) (list nil 'nil x))")))
    (check (not (gethash "NIL" (analysis-symbols index)))
           "distinguished NIL has no ordinary binding record"))
  (let* ((path (namestring (asdf:system-relative-pathname
                            "autolisp-validation" "tests/phase1-a.lsp")))
         (log (with-output-to-string (stream)
                (let ((*error-output* stream))
                  (check (= 0 (main (list "--profile" "syntax-preview" path)))
                         "explicit preview CLI exit")
                  (check (= 2 (main (list path))) "default CLI incomplete")
                  (check (= 2 (main (list "--unsupported" path))) "unsupported option")))))
    (check (search "syntax-preview" log) "preview coverage explicit")
    (check (search "required correctness coverage" log) "full profile error visible"))
  (let ((index (analyze-string "(defun f (if) (if 1))")))
    (check (null (analysis-diagnostics index))
           "possible local shadow prevents built-in arity verdict"))
  (let ((index (analyze-string "(defun if (x) x) (if 1)")))
    (check (null (analysis-diagnostics index))
           "known possible redefinition prevents built-in arity verdict"))
  (format t "ALV phase 1 tests passed.~%")
  t)
