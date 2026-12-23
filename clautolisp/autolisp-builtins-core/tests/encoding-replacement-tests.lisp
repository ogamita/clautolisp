(in-package #:clautolisp.autolisp-builtins-core.tests)

(in-suite autolisp-builtins-core-suite)

;;;; encoding-replacement-character-option.issue: what a write does with a
;;;; character the target encoding cannot hold.
;;;;
;;;; Measured (error-processing catalogue, cases 535-545, 2026-11-03): no
;;;; vendor signals. AutoCAD 2022 keeps the low byte (U+012C -> ",", U+4E2D
;;;; -> "-"); BricsCAD V25 Windows best-fits ("I", "?"); BricsCAD V26 macOS
;;;; writes \U+XXXX. clautolisp used to let the host signal (SBCL) or
;;;; substitute silently (CCL). pjb's rule (error-processing-per-dialect.issue,
;;;; section 7): each vendor dialect does as its product; clautolisp, strict
;;;; and lax write the V26 escape; every dialect but lax warns, once per
;;;; calling function. Every test writes through a windows-1252 file, the
;;;; vendors' default write encoding, so the case is the probe's.

(defparameter *er-chr-300* (string (code-char 300))
  "LATIN CAPITAL LETTER I WITH BREVE, absent from windows-1252.")

(defparameter *er-a-zhong-b* (coerce (list #\a (code-char #x4E2D) #\b) 'string)
  "a, CJK U+4E2D, b -- the catalogue's case 538.")

(defun %er-octets (path)
  (with-open-file (in path :element-type '(unsigned-byte 8))
    (loop :for b := (read-byte in nil) :while b :collect b)))

(defun %er-text (path)
  "The file's octets as a string of Latin-1 characters, line ends stripped."
  (string-right-trim '(#\Newline #\Return)
                     (map 'string #'code-char (%er-octets path))))

(defun %er-write (dialect text &key (prelude "") (open-arguments "\"w\"")
                                    (writer "write-line"))
  "Write TEXT with WRITER through (open PATH OPEN-ARGUMENTS) under DIALECT,
the file encoding forced to windows-1252, after PRELUDE. Returns (values
FILE-TEXT RESULT WARNINGS): the file as Latin-1 text, the AutoLISP result of
the evaluation, and what went to *ERROR-OUTPUT*."
  (let ((path (namestring (merge-pathnames (format nil "clautolisp-er-~D.txt" (random 1000000))
                                           (uiop:temporary-directory))))
        (errors (make-string-output-stream)))
    (unwind-protect
         (let ((clautolisp.autolisp-runtime:*enc-diagnostic-stream* (make-broadcast-stream))
               (*error-output* errors))
           (reset-autolisp-symbol-table)
           (clautolisp.autolisp-runtime:forget-dialect-warnings)
           (let ((result
                   (%al (format nil "(progn (setq *AUTOLISP-DIALECT* '~A)
                                       (setq *AUTOLISP-FILE-WRITE-ENCODING* \"windows-1252\")
                                       ~A
                                       (setq f (open ~S ~A))
                                       (setq r (vl-catch-all-apply '~A (list ~S f)))
                                       (close f)
                                       (if (vl-catch-all-error-p r)
                                           (strcat \"ERROR: \" (vl-catch-all-error-message r))
                                           \"OK\"))"
                                dialect prelude path open-arguments writer text))))
             (values (%er-text path)
                     (if (typep result 'clautolisp.autolisp-runtime:autolisp-string)
                         (clautolisp.autolisp-runtime:autolisp-string-value result)
                         result)
                     (get-output-stream-string errors))))
      (ignore-errors (delete-file path)))))

;;; --- the codec part ------------------------------------------------

(test encoding-replacement-text-policies
  (let ((i-breve (code-char 300))
        (zhong (code-char #x4E2D)))
    (is (clautolisp.autolisp-reader:character-encodable-p #\e :cp1252))
    (is (clautolisp.autolisp-reader:character-encodable-p (code-char 233) :cp1252))
    (is (clautolisp.autolisp-reader:character-encodable-p (code-char 8364) :cp1252)
        "the euro sign is in windows-1252 (0x80)")
    (is (not (clautolisp.autolisp-reader:character-encodable-p i-breve :cp1252)))
    (is (clautolisp.autolisp-reader:character-encodable-p i-breve :utf-8))
    (is (not (clautolisp.autolisp-reader:character-encodable-p i-breve :iso-8859-1)))
    (is (string= "," (clautolisp.autolisp-reader:encoding-replacement-text i-breve :cp1252 :low-byte)))
    (is (string= "-" (clautolisp.autolisp-reader:encoding-replacement-text zhong :cp1252 :low-byte)))
    (is (string= "I" (clautolisp.autolisp-reader:encoding-replacement-text i-breve :cp1252 :best-fit)))
    (is (string= "?" (clautolisp.autolisp-reader:encoding-replacement-text zhong :cp1252 :best-fit)))
    (is (string= "\\U+012C" (clautolisp.autolisp-reader:encoding-replacement-text i-breve :cp1252 :escape)))
    (is (string= "\\U+4E2D" (clautolisp.autolisp-reader:encoding-replacement-text zhong :cp1252 :escape)))
    (is (string= "#" (clautolisp.autolisp-reader:encoding-replacement-text i-breve :cp1252 #\#)))
    (is (null (clautolisp.autolisp-reader:encoding-replacement-text i-breve :cp1252 zhong))
        "a replacement the encoding cannot hold either is NIL, for the caller to signal")))

(test encoding-replacement-dialect-defaults
  (flet ((default (name)
           (clautolisp.autolisp-runtime:dialect-encoding-replacement-default
            (%test-dialect name))))
    (is (eq :escape (default :strict)))
    (is (eq :escape (default :clautolisp)))
    (is (eq :escape (default :lax)))
    (is (eq :low-byte (default :autocad-2022)))
    (is (eq :low-byte (default :autocad)))
    (is (eq :best-fit (default :bricscad-v25)))
    ;; V27 on Windows escapes where V25 best-fits (sr-probe.lsp section D,
    ;; 2026-12-14); bare bricscad is the latest, V27
    (is (eq :escape (default :bricscad-v27)))
    (is (eq :escape (default :bricscad)))
    (is (eq :escape (default :bricscad-mac)))))

(test encoding-replacement-parse
  (is (eql #\? (clautolisp.autolisp-runtime:parse-encoding-replacement "?")))
  (is (eq :error (clautolisp.autolisp-runtime:parse-encoding-replacement "ERROR")))
  (is (eq :low-byte (clautolisp.autolisp-runtime:parse-encoding-replacement "low-byte")))
  (is (eq :best-fit (clautolisp.autolisp-runtime:parse-encoding-replacement "best-fit")))
  (is (eq :escape (clautolisp.autolisp-runtime:parse-encoding-replacement "escape")))
  (is (null (clautolisp.autolisp-runtime:parse-encoding-replacement "")))
  (is (eq :invalid (clautolisp.autolisp-runtime:parse-encoding-replacement "question"))))

;;; --- the per-dialect defaults, through WRITE-LINE --------------------

(test encoding-replacement-clautolisp-and-strict-escape-and-warn
  ;; Section 7: the clautolisp behaviour is BricsCAD V26 macOS's, and --strict
  ;; returns what --dialect clautolisp returns -- warning, both.
  (dolist (dialect '("strict" "clautolisp"))
    (multiple-value-bind (file result warnings) (%er-write dialect *er-a-zhong-b*)
      (is (equal "OK" result) "~A: ~S" dialect result)
      (is (string= "a\\U+4E2Db" file) "~A: ~S" dialect file)
      (is (search "[encoding-replacement]" warnings) "~A: ~S" dialect warnings))))

(test encoding-replacement-error-policy-is-a-catchable-autolisp-error
  ;; The issue's "Also": the failure is an ordinary AutoLISP error that
  ;; vl-catch-all-apply catches -- and nothing of the line was written.
  (dolist (dialect '("strict" "autocad-2022" "lax"))
    (multiple-value-bind (file result)
        (%er-write dialect *er-chr-300* :prelude "(setq *AUTOLISP-ENCODING-REPLACEMENT-OUT* \"error\")")
      (is (and (stringp result) (search "ERROR:" result) (search "U+012C" result))
          "~A: expected a caught AutoLISP error naming U+012C, got ~S" dialect result)
      (is (string= "" file) "~A: nothing may be written, got ~S" dialect file))))

(test encoding-replacement-autocad-keeps-the-low-byte
  (multiple-value-bind (file result warnings) (%er-write "autocad-2022" *er-chr-300*)
    (is (equal "OK" result))
    (is (string= "," file))
    (is (search "[encoding-replacement]" warnings)
        "the substitution is a divergence: warned, got ~S" warnings))
  (is (string= "a-b" (%er-write "autocad-2022" *er-a-zhong-b*))))

(test encoding-replacement-bricscad-best-fit-and-escape
  (is (string= "I" (%er-write "bricscad-v25" *er-chr-300*)))
  (is (string= "a?b" (%er-write "bricscad-v25" *er-a-zhong-b*)))
  (is (string= "\\U+012C" (%er-write "bricscad-mac" *er-chr-300*)))
  (is (string= "a\\U+4E2Db" (%er-write "bricscad-mac" *er-a-zhong-b*))))

(test encoding-replacement-lax-is-silent
  (multiple-value-bind (file result warnings) (%er-write "lax" *er-a-zhong-b*)
    (is (equal "OK" result))
    (is (string= "a\\U+4E2Db" file))
    (is (not (search "[encoding-replacement]" warnings)))))

(test encoding-replacement-warns-once-per-caller
  ;; "the first time the caller called the function in question": two
  ;; substitutions from one caller give one notice, from two callers two.
  (multiple-value-bind (file result warnings)
      (%er-write "autocad-2022" *er-a-zhong-b*
                 :writer "(lambda (s f) (write-line s f) (write-line s f))")
    (declare (ignore file))
    (is (equal "OK" result))
    (is (= 1 (count-substrings "[encoding-replacement]" warnings))
        "one caller, one notice: ~S" warnings))
  (multiple-value-bind (file result warnings)
      (%er-write "autocad-2022" *er-a-zhong-b*
                 :prelude "(defun er-one (s f) (write-line s f)) (defun er-two (s f) (write-line s f))"
                 :writer "(lambda (s f) (er-one s f) (er-two s f) (er-one s f))")
    (declare (ignore file))
    (is (equal "OK" result))
    (is (= 2 (count-substrings "[encoding-replacement]" warnings))
        "two callers, two notices: ~S" warnings)))

(defun count-substrings (needle haystack)
  (loop with start = 0
        for hit = (search needle haystack :start2 start)
        while hit
        count t
        do (setf start (1+ hit))))

;;; --- the globals the option seeds ---------------------------------------

(test encoding-replacement-global-overrides-the-dialect
  (is (string= "a#b" (%er-write "strict" *er-a-zhong-b*
                                :prelude "(setq *AUTOLISP-ENCODING-REPLACEMENT-OUT* \"#\")")))
  (is (string= "a\\U+4E2Db" (%er-write "autocad-2022" *er-a-zhong-b*
                                       :prelude "(setq *AUTOLISP-ENCODING-REPLACEMENT-OUT* \"escape\")")))
  ;; A symbol works as well as a string.
  (is (string= "aIb" (%er-write "strict" (coerce (list #\a (code-char 300) #\b) 'string)
                                :prelude "(setq *AUTOLISP-ENCODING-REPLACEMENT-OUT* 'best-fit)")))
  ;; "error" makes a vendor dialect signal.
  (multiple-value-bind (file result)
      (%er-write "autocad-2022" *er-chr-300*
                 :prelude "(setq *AUTOLISP-ENCODING-REPLACEMENT-OUT* \"error\")")
    (is (string= "" file))
    (is (search "ERROR:" result))))

(test encoding-replacement-per-situation-global-wins
  (is (string= "a*b" (%er-write "strict" *er-a-zhong-b*
                                :prelude "(setq *AUTOLISP-ENCODING-REPLACEMENT-OUT* \"#\"
                                                *AUTOLISP-FILE-WRITE-ENCODING-REPLACEMENT* \"*\")")))
  ;; The terminal one does not reach a file.
  (is (string= "a#b" (%er-write "strict" *er-a-zhong-b*
                                :prelude "(setq *AUTOLISP-ENCODING-REPLACEMENT-OUT* \"#\"
                                                *AUTOLISP-TERMINAL-ENCODING-REPLACEMENT* \"*\")"))))

(test encoding-replacement-invalid-global-is-an-autolisp-error
  (multiple-value-bind (file result)
      (%er-write "lax" *er-chr-300* :prelude "(setq *AUTOLISP-ENCODING-REPLACEMENT-OUT* \"question\")")
    (is (string= "" file))
    (is (and (stringp result) (search "*AUTOLISP-ENCODING-REPLACEMENT-OUT*" result))
        "got ~S" result)))

(test encoding-replacement-applies-to-every-writer
  (dolist (writer '("princ" "prin1" "print"))
    (is (search "a-b" (%er-write "autocad-2022" *er-a-zhong-b* :writer writer))
        "~A" writer))
  (is (string= "-" (%er-write "autocad-2022" (string (code-char #x4E2D))
                               :writer "(lambda (s f) (write-char (ascii s) f))"))))

(test encoding-replacement-explicit-encoding-argument
  ;; A named encoding without a :REPLACEMENT says nothing about replacement:
  ;; the policy applies to it too.
  (is (string= "," (%er-write "autocad-2022" *er-chr-300* :open-arguments "\"w\" \"cp1252\"")))
  ;; A UTF-8 file holds everything: nothing to replace.
  (is (equal '(#xC4 #xAC)
             (let ((path (namestring (merge-pathnames "clautolisp-er-utf8.txt"
                                                      (uiop:temporary-directory)))))
               (unwind-protect
                    (let ((clautolisp.autolisp-runtime:*enc-diagnostic-stream* (make-broadcast-stream)))
                      (reset-autolisp-symbol-table)
                      (clautolisp.autolisp-runtime:forget-dialect-warnings)
                      (%al (format nil "(progn (setq f (open ~S \"w\" \":utf-8\")) (princ ~S f) (close f))"
                                   path *er-chr-300*))
                      (%er-octets path))
                 (ignore-errors (delete-file path)))))))

#+sbcl
(test encoding-replacement-explicit-replacement-keeps-its-precedence
  ;; (open f "w" "(:cp1252 :replacement #\?)") is left to the designator,
  ;; whatever the policy says -- even "error" under --strict.
  (with-strict-warnings
  (is (string= "?" (%er-write "strict" *er-chr-300*
                              :prelude "(setq *AUTOLISP-ENCODING-REPLACEMENT-OUT* \"error\")"
                              :open-arguments "\"w\" \"(:cp1252 :replacement #\\\\?)\"")))))

(test encoding-replacement-terminal
  ;; The terminal path: *STANDARD-OUTPUT* a windows-1252 stream.
  (let ((path (namestring (merge-pathnames (format nil "clautolisp-er-term-~D.txt" (random 1000000))
                                           (uiop:temporary-directory)))))
    (unwind-protect
         (let ((clautolisp.autolisp-runtime:*enc-diagnostic-stream* (make-broadcast-stream))
               (*error-output* (make-broadcast-stream)))
           (with-open-stream (out (clautolisp.autolisp-reader:open-with-external-format
                                   path :direction :output :if-exists :supersede
                                        :external-format :cp1252))
             (let ((*standard-output* out))
               (reset-autolisp-symbol-table)
               (clautolisp.autolisp-runtime:forget-dialect-warnings)
               (%al (format nil "(progn (setq *AUTOLISP-DIALECT* 'autocad-2022) (princ ~S) (prompt ~S) nil)"
                            *er-a-zhong-b* *er-chr-300*))))
           (is (string= "a-b," (%er-text path)))
           ;; and the terminal-only global
           (with-open-stream (out (clautolisp.autolisp-reader:open-with-external-format
                                   path :direction :output :if-exists :supersede
                                        :external-format :cp1252))
             (let ((*standard-output* out))
               (reset-autolisp-symbol-table)
               (clautolisp.autolisp-runtime:forget-dialect-warnings)
               (%al (format nil "(progn (setq *AUTOLISP-TERMINAL-ENCODING-REPLACEMENT* \"~~\") (princ ~S) nil)"
                            *er-a-zhong-b*))))
           (is (string= "a~b" (%er-text path))))
      (ignore-errors (delete-file path)))))

;;; --- the clautolisp system variable / environment variable ----------------

(test encoding-replacement-sysvar
  ;; CLAUTOLISPENCODINGREPLACEMENTOUT decides when no global does ...
  (with-strict-warnings
  (is (string= "a+b" (%er-write "strict" *er-a-zhong-b*
                                :prelude "(setvar \"CLAUTOLISPENCODINGREPLACEMENTOUT\" \"+\")")))
  (is (string= "aIb" (%er-write "clautolisp" (coerce (list #\a (code-char 300) #\b) 'string)
                                :prelude "(setvar \"CLAUTOLISPENCODINGREPLACEMENTOUT\" \"best-fit\")")))
  ;; ... the -Ereplacement-out global wins over it ...
  (is (string= "a#b" (%er-write "strict" *er-a-zhong-b*
                                :prelude "(setvar \"CLAUTOLISPENCODINGREPLACEMENTOUT\" \"+\")
                                          (setq *AUTOLISP-ENCODING-REPLACEMENT-OUT* \"#\")")))
  ;; ... a value naming no policy is an AutoLISP error at the write ...
  (multiple-value-bind (file result)
      (%er-write "lax" *er-chr-300* :prelude "(setvar \"CLAUTOLISPENCODINGREPLACEMENTOUT\" \"question\")")
    (is (string= "" file))
    (is (and (stringp result) (search "CLAUTOLISPENCODINGREPLACEMENTOUT" result)) "got ~S" result))
  ;; ... and reading it for the write is not the program's use of it: no
  ;; [clautolisp-sysvar] notice under a vendor dialect.
  (multiple-value-bind (file result warnings)
      (progn
        (clautolisp.autolisp-runtime:forget-dialect-warnings)
        (%er-write "autocad-2022" *er-chr-300*))
    (declare (ignore result))
    (is (string= "," file))
    (is (not (search "[clautolisp-sysvar]" warnings)) "got ~S" warnings))))

(test encoding-replacement-sysvar-seeded-from-environment
  (flet ((seeded (value)
           (let ((name clautolisp.autolisp-runtime:+encoding-replacement-sysvar+)
                 (old (uiop:getenv clautolisp.autolisp-runtime:+encoding-replacement-sysvar+)))
             (unwind-protect
                  (progn
                    (setf (uiop:getenv name) value)
                    (clautolisp.cador::%encoding-replacement-initial-value))
               ;; "" reads as unset, so restoring to it is harmless.
               (setf (uiop:getenv name) (or old ""))))))
    (is (string= "?" (seeded "?")))
    (is (string= "escape" (seeded " ESCAPE ")))
    (is (string= "" (seeded "question")))
    (is (string= "" (seeded "")))))

;;;; --- the input replacement (encoding-replacement-in-option.issue) -----
;;;;
;;;; -Ereplacement-in / *AUTOLISP-ENCODING-REPLACEMENT-IN* /
;;;; CLAUTOLISPENCODINGREPLACEMENTIN: what LOAD and OPEN make of bytes their
;;;; encoding cannot decode. Default: error, as before. The file holds
;;;; a <E9> b -- E9 starts a UTF-8 sequence that b does not continue.

(defparameter *eri-bad-utf-8* '(97 #xE9 98)
  "a, a lone E9, b: not UTF-8.")

(defun %eri-run (octets expression &key (dialect "clautolisp") (prelude ""))
  "Write OCTETS to a file, then evaluate EXPRESSION -- a format control taking
the file's name -- under DIALECT after PRELUDE, through vl-catch-all-apply.
Returns (values RESULT WARNINGS): the value as a CL string (\"ERROR: ...\" for
an AutoLISP error) and what went to *ERROR-OUTPUT*."
  (let ((path (namestring (merge-pathnames (format nil "clautolisp-eri-~D.lsp" (random 1000000))
                                           (uiop:temporary-directory))))
        (errors (make-string-output-stream)))
    (with-open-file (out path :direction :output :if-exists :supersede
                              :element-type '(unsigned-byte 8))
      (write-sequence (coerce octets '(vector (unsigned-byte 8))) out))
    (unwind-protect
         (let ((clautolisp.autolisp-runtime:*enc-diagnostic-stream* (make-broadcast-stream))
               (*error-output* errors))
           (reset-autolisp-symbol-table)
           (clautolisp.autolisp-runtime:forget-dialect-warnings)
           (let ((result
                   (%al (format nil "(progn (setq *AUTOLISP-DIALECT* '~A)
                                       ~A
                                       (setq r (vl-catch-all-apply
                                                 (function (lambda () ~A))))
                                       (if (vl-catch-all-error-p r)
                                           (strcat \"ERROR: \" (vl-catch-all-error-message r))
                                           r))"
                                dialect prelude (format nil expression path)))))
             (values (if (typep result 'clautolisp.autolisp-runtime:autolisp-string)
                         (clautolisp.autolisp-runtime:autolisp-string-value result)
                         result)
                     (get-output-stream-string errors))))
      (ignore-errors (delete-file path)))))

(defparameter *eri-read-line*
  "(progn (setq f (open ~S \"r\" \"UTF-8\")) (setq l (read-line f)) (close f) l)")

(defparameter *eri-load*
  "(progn (load ~S) eri-v)")

(defun %eri-source (octets)
  "(setq eri-v \"<OCTETS>\") as bytes."
  (append (map 'list #'char-code "(setq eri-v \"") octets (map 'list #'char-code "\")")))

(test encoding-replacement-in-default-is-an-error
  ;; OPEN under the error policy is the host's stream: CCL's UTF-8 decoder
  ;; never signals (it reads a bad byte as U+FFFD), so there is no error for
  ;; the policy to leave alone. LOAD decodes through babel on every host.
  #-ccl
  (is (eql 0 (search "ERROR: " (%eri-run *eri-bad-utf-8* *eri-read-line*))))
  (is (eql 0 (search "ERROR: " (%eri-run (%eri-source *eri-bad-utf-8*) *eri-load*))))
  #-ccl
  (is (eql 0 (search "ERROR: " (%eri-run *eri-bad-utf-8* *eri-read-line*
                                          :prelude "(setq *AUTOLISP-ENCODING-REPLACEMENT-IN* \"error\")")))))

(test encoding-replacement-in-character-and-low-byte
  (is (equal "a?b" (%eri-run *eri-bad-utf-8* *eri-read-line*
                             :prelude "(setq *AUTOLISP-ENCODING-REPLACEMENT-IN* \"?\")")))
  (is (equal (coerce (list #\a (code-char #xE9) #\b) 'string)
             (%eri-run *eri-bad-utf-8* *eri-read-line*
                       :prelude "(setq *AUTOLISP-ENCODING-REPLACEMENT-IN* 'low-byte)")))
  (is (equal "a#b" (%eri-run (%eri-source *eri-bad-utf-8*) *eri-load*
                             :prelude "(setq *AUTOLISP-ENCODING-REPLACEMENT-IN* \"#\")")))
  ;; a valid file reads as it always did
  (is (equal "aeb" (%eri-run '(97 101 98) *eri-read-line*
                             :prelude "(setq *AUTOLISP-ENCODING-REPLACEMENT-IN* \"?\")"))))

(test encoding-replacement-in-sysvar
  (is (equal "a+b" (%eri-run *eri-bad-utf-8* *eri-read-line*
                             :prelude "(setvar \"CLAUTOLISPENCODINGREPLACEMENTIN\" \"+\")")))
  ;; the global wins over the system variable
  (is (equal "a#b" (%eri-run *eri-bad-utf-8* *eri-read-line*
                             :prelude "(setvar \"CLAUTOLISPENCODINGREPLACEMENTIN\" \"+\")
                                       (setq *AUTOLISP-ENCODING-REPLACEMENT-IN* \"#\")")))
  ;; an output-only policy is refused, naming the variable
  (let ((result (%eri-run *eri-bad-utf-8* *eri-read-line*
                          :prelude "(setq *AUTOLISP-ENCODING-REPLACEMENT-IN* \"escape\")")))
    (is (and (stringp result) (search "*AUTOLISP-ENCODING-REPLACEMENT-IN*" result))
        "got ~S" result)))

(test encoding-replacement-in-warns-once-per-file-but-not-under-lax
  (multiple-value-bind (result warnings)
      (%eri-run *eri-bad-utf-8*
                "(progn (setq f (open ~S \"r\" \"UTF-8\")) (read-line f) (close f) 1)"
                :prelude "(setq *AUTOLISP-ENCODING-REPLACEMENT-IN* \"?\")")
    (declare (ignore result))
    (is (search "[encoding-replacement-in]" warnings) "got ~S" warnings)
    (is (search "OPEN: 1 byte" warnings) "got ~S" warnings))
  (multiple-value-bind (result warnings)
      (%eri-run *eri-bad-utf-8* *eri-read-line* :dialect "lax"
                :prelude "(setq *AUTOLISP-ENCODING-REPLACEMENT-IN* \"?\")")
    (is (equal "a?b" result))
    (is (not (search "[encoding-replacement-in]" warnings)) "got ~S" warnings)))

(test encoding-replacement-in-leaves-the-autocad-decodings-alone
  ;; Under the AutoCAD dialects at LISPSYS 1 / 2 a source that is not UTF-8
  ;; is reread as windows-1252 (measured): the policy, which applies only
  ;; where a read would signal, does not turn E9 into "?" there.
  (is (equal (coerce (list #\a (code-char #xE9) #\b) 'string)
             (%eri-run (%eri-source *eri-bad-utf-8*) *eri-load*
                       :dialect "autocad-2026"
                       :prelude "(setq *AUTOLISP-ENCODING-REPLACEMENT-IN* \"?\")"))))

;;; --- BricsCAD on Windows: the default write, and best fit in codes ----

(defun %er-default-write-octets (dialect text &optional (writer "(write-line ~S f)"))
  "The octets (write-line TEXT f), or WRITER, a control string for TEXT, leaves in a file opened \"w\" with no
encoding asked for, under DIALECT."
  (let ((path (namestring (merge-pathnames (format nil "clautolisp-erd-~D.txt" (random 1000000))
                                           (uiop:temporary-directory)))))
    (unwind-protect
         (let ((clautolisp.autolisp-runtime:*enc-diagnostic-stream* (make-broadcast-stream))
               (*error-output* (make-broadcast-stream)))
           (reset-autolisp-symbol-table)
           (clautolisp.autolisp-runtime:forget-dialect-warnings)
           (%al (format nil "(progn (setq *AUTOLISP-DIALECT* '~A)
                                    (setq f (open ~S \"w\")) ~@? (close f))"
                        dialect path writer text))
           (%er-octets path))
      (ignore-errors (delete-file path)))))

(test bricscad-windows-default-write-is-ansi-with-the-version-s-replacement
  "BricsCAD V25.2 / V27.1 on Windows write the ANSI code page by default --
the euro sign as 128 -- and what it cannot hold best-fitted (V25: alpha -> a,
the rest ?) or escaped (V27: \\U+0436). sr-probe.lsp section D, 2026-12-14.
clautolisp's own dialect keeps UTF-8. The line ends in CR LF, as on Windows
\(deferred-windows-text-files-crlf)."
  (let ((euro-zhe (coerce (list #\< (code-char 8364) (code-char 1078) #\>) 'string))
        (alpha (coerce (list #\< (code-char 945) #\>) 'string)))
    (is (equal '(60 128 92 85 43 48 52 51 54 62 13 10)
               (%er-default-write-octets "bricscad-v27" euro-zhe)))
    (is (equal '(60 128 63 62 13 10) (%er-default-write-octets "bricscad-v25" euro-zhe)))
    (is (equal '(60 97 62 13 10) (%er-default-write-octets "bricscad-v25" alpha)))
    ;; clautolisp's dialect ends a line as the running system does
    ;; (deferred-windows-text-files-crlf): CR LF on a Windows host
    (is (equal (append '(60 226 130 172 208 182 62) (if (uiop:os-windows-p) '(13 10) '(10)))
               (%er-default-write-octets "clautolisp" euro-zhe)))))

(test bricscad-windows-printers-replace-as-measured
  "PRINC, PRIN1 and PRINT best-fit on V25 and V27, where V27's WRITE-LINE escapes;
WRITE-CHAR writes the low byte (probe-write-replacement.lsp, 2026-12-22)."
  (let ((zhe (string (code-char 1078))) (alpha (string (code-char 945)))
        (d-stroke (string (code-char 272))))
    (dolist (dialect '("bricscad-v25" "bricscad-v27"))
      (is (equal '(63) (%er-default-write-octets dialect zhe "(princ ~S f)")))
      (is (equal '(97) (%er-default-write-octets dialect alpha "(princ ~S f)")))
      (is (equal '(208) (%er-default-write-octets dialect d-stroke "(princ ~S f)")))
      (is (equal '(34 97 34) (%er-default-write-octets dialect alpha "(prin1 ~S f)")))
      (is (equal '(54) (%er-default-write-octets dialect 1078 "(write-char ~D f)"))))
    (is (equal '(208 13 10) (%er-default-write-octets "bricscad-v25" d-stroke)))))

(test the-measured-best-fits
  (flet ((fit (code)
           (let ((c (clautolisp.autolisp-reader.internal::%best-fit-base-letter (code-char code))))
             (and c (char-code c)))))
    (loop for (code expected) in '((272 #xD0) (305 105) (915 71) (946 #xDF) (960 112) (8199 160)
                                   (8242 39) (8359 80) (8477 82) (8722 45) (8734 56) (65281 33)
                                   (257 97) (319 nil) (320 nil) (1078 nil) (64257 nil))
          do (is (eql expected (fit code)) "~D" code))))

(test the-best-fits-of-windows-1252-are-the-whole-table
  ;; probe-best-fit-table.lsp: 479 of the codes from 256 to 65535 read as another
  ;; code on BricsCAD V25.2 / V27.1, the 27 characters windows-1252 has included.
  (flet ((code (code)
           (clautolisp.autolisp-builtins-core::%character->code (code-char code) :cp1252)))
    (is (= 479 (loop for code from 256 below 65536
                     count (and (not (<= #xD800 code #xDFFF)) (/= code (code code))))))
    (loop for (code expected) in '((512 512) (7683 7683) (393 208) (768 96) (8776 152) (9484 43)
                                   (9608 166) (12288 32) (65373 125) (65374 126) (65311 65311) (1211 104))
          do (is (eql expected (code code)) "~D" code))))

(test bricscad-windows-character-codes-best-fit
  "In the :CP1252 code mode (BricsCAD on Windows at LISPSYS 0) a character
windows-1252 lacks gets the code of its best fit when it has one (ā and α
give 97) and keeps its Unicode code otherwise (ж 1078): V25.2 / V27.1,
sr-probe.lsp section D, 2026-12-14. Unicode mode is untouched."
  (flet ((code (c mode)
           (clautolisp.autolisp-builtins-core::%character->code (code-char c) mode)))
    (is (eql 97 (code 257 :cp1252)))
    (is (eql 97 (code 945 :cp1252)))
    (is (eql 73 (code 300 :cp1252)))
    (is (eql 1078 (code 1078 :cp1252)))
    (is (eql 128 (code 8364 :cp1252)))
    (is (eql 257 (code 257 nil)))))
