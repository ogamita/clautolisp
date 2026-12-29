(in-package #:clautolisp.autolisp-reader.internal)

(defconstant +int32-min+ -2147483648)
(defconstant +int32-max+ 2147483647)

(defvar *integer-bits-resolver* nil
  "NIL, or a function of no argument returning 32 or 64: the integer width
a reader-options without an explicit INTEGER-BITS reads literals with. The
runtime installs one answering the current dialect.")

(defun reader-integer-bits (options)
  "The integer width (32 or 64) OPTIONS reads integer literals with."
  (or (reader-options-integer-bits options)
      (and *integer-bits-resolver*
           (let ((bits (ignore-errors (funcall *integer-bits-resolver*))))
             (and (member bits '(32 64)) bits)))
      32))

(defvar *dialect-resolver* nil
  "NIL, or a function of no argument returning the active AUTOLISP-DIALECT
descriptor (or NIL). The runtime installs one answering the current
dialect, so that READ, LOAD and the CLI's entry file all read string
literals the way the dialect's product does (READER-DIALECT-FEATURE).")

(defun reader-dialect-feature (feature)
  "The value of FEATURE in *AUTOLISP-FEATURE-MATRIX* for the dialect
*DIALECT-RESOLVER* answers, or NIL when there is no resolver, no dialect,
or no matching row (the vendor-neutral :strict / :clautolisp / :lax
profiles have no product, hence no row: they keep clautolisp's reading)."
  (let ((dialect (and *dialect-resolver*
                      (ignore-errors (funcall *dialect-resolver*)))))
    (and dialect
         (autolisp-dialect-p dialect)
         (values (dialect-feature-for dialect feature)))))

(defun integer-literal-in-range-p (value bits)
  "Whether an integer literal VALUE is read as an integer under BITS.
32: the signed 32-bit range. 64: magnitude at most 2^63-1 -- BricsCAD V25
(Windows) and V26 (macOS) read 9223372036854775807 as an integer but both
9223372036854775808 and -9223372036854775808 as reals (probe-int64,
2026-12-10): the literal's magnitude is read, then negated."
  ;; 32 bits too: the magnitude is read, then negated -- AutoCAD 2022
  ;; reads -2147483648 as a REAL ((gcd -2147483648 6) is "fixnump:
  ;; -2.14748e+09", probe numeric-edges 2026-12-11).
  (if (= bits 64)
      (<= (abs value) (1- (ash 1 63)))
      (<= (abs value) +int32-max+)))

(defun line-break-char-p (ch)
  "LF, or a lone CR: NORMALIZE-LINE-ENDINGS has already turned every CR LF
into LF, and keeps a lone CR for SCAN-STRING-LITERAL to decide on."
  (or (char= ch #\Newline)
      (char= ch #\Return)))

(defun whitespace-char-p (ch)
  (or (char= ch #\Space)
      (char= ch #\Tab)
      (char= ch #\Page)
      (line-break-char-p ch)))

(defun delimiter-char-p (ch)
  (or (whitespace-char-p ch)
      (member ch '(#\( #\) #\' #\" #\;))))

(defun canonicalize-symbol-name (name options)
  (ecase (reader-options-canonical-case options)
    (:upcase (string-upcase name))
    (:downcase (string-downcase name))
    (:preserve name)))

(defun digit-char-10-p (ch)
  (and ch (digit-char-p ch 10)))

(defun strict-integer-lexeme-p (lexeme)
  (let* ((length (length lexeme))
         (start (if (and (> length 0)
                         (member (char lexeme 0) '(#\+ #\-)))
                    1
                    0)))
    (and (> length start)
         (loop for index from start below length
               always (digit-char-10-p (char lexeme index))))))

(defun exponent-part-valid-p (lexeme exp-pos)
  (let* ((length (length lexeme))
         (exp-start (1+ exp-pos)))
    (when (and (< exp-start length)
               (member (char lexeme exp-start) '(#\+ #\-)))
      (incf exp-start))
    (and (< exp-start length)
         (loop for index from exp-start below length
               always (digit-char-10-p (char lexeme index))))))

(defun exponent-only-real-lexeme-p (lexeme)
  "LEXEME is [sign] digits, an e or E, and a valid exponent: \"1e3\"."
  (let* ((length (length lexeme))
         (start (if (and (> length 0) (member (char lexeme 0) '(#\+ #\-))) 1 0))
         (exp-pos (or (position #\e lexeme) (position #\E lexeme))))
    (and exp-pos
         (not (position #\. lexeme))
         (> exp-pos start)
         (loop for index from start below exp-pos
               always (digit-char-10-p (char lexeme index)))
         (exponent-part-valid-p lexeme exp-pos))))

(defun strict-real-lexeme-p (lexeme)
  ;; AutoLISP real literals accept "42." and "5." -- at least one digit
  ;; on *some* side of the dot is enough; Common Lisp differs (CL reads
  ;; "42." as the integer 42). An exponent needs no dot: "1e3" and
  ;; "1E+03" are 1000.0 on AutoCAD 2022 and BricsCAD V25 / V26 (probe
  ;; reader-printer, sunset campaign B3, 2026-10-28), where clautolisp
  ;; read them as symbols. ".5" is accepted here; the vendor dialects refuse
  ;; it, as both products do (CLASSIFY-LEXEME-TOKEN,
  ;; issues/closed/reader-printer-vendor-divergences.issue).
  (when (exponent-only-real-lexeme-p lexeme)
    (return-from strict-real-lexeme-p t))
  (let* ((length (length lexeme))
         (start (if (and (> length 0)
                         (member (char lexeme 0) '(#\+ #\-)))
                    1
                    0))
         (dot-pos (position #\. lexeme))
         (exp-pos (or (position #\e lexeme) (position #\E lexeme)))
         (fraction-end (or exp-pos length)))
    (and dot-pos
         (or (> dot-pos start)
             (> fraction-end (1+ dot-pos)))
         (or (null exp-pos) (< dot-pos exp-pos))
         (loop for index from start below dot-pos
               always (digit-char-10-p (char lexeme index)))
         (loop for index from (1+ dot-pos) below fraction-end
               always (digit-char-10-p (char lexeme index)))
         (if exp-pos
             (exponent-part-valid-p lexeme exp-pos)
             t))))

(defun lax-real-lexeme-p (lexeme)
  (let* ((length (length lexeme))
         (start (if (and (> length 0)
                         (member (char lexeme 0) '(#\+ #\-)))
                    1
                    0))
         (dot-pos (position #\. lexeme))
         (exp-pos (or (position #\e lexeme) (position #\E lexeme))))
    (cond
      ((strict-real-lexeme-p lexeme) t)
      ((and dot-pos
            (or (null exp-pos) (< dot-pos exp-pos)))
       (let ((fraction-end (or exp-pos length)))
         (and (or (> dot-pos start)
                  (> fraction-end (1+ dot-pos)))
              (loop for index from start below dot-pos
                    always (digit-char-10-p (char lexeme index)))
              (loop for index from (1+ dot-pos) below fraction-end
                    always (digit-char-10-p (char lexeme index)))
              (if exp-pos
                  (exponent-part-valid-p lexeme exp-pos)
                  t))))
      ((and exp-pos
            (> exp-pos start)
            (loop for index from start below exp-pos
                  always (digit-char-10-p (char lexeme index))))
       (exponent-part-valid-p lexeme exp-pos))
      (t nil))))

;;; IEEE infinities (deferred-error-catalogue-strings-numbers, lot B): a real
;;; that overflows is inf.0 / -inf.0 on AutoCAD 2022 and BricsCAD V25 / V26 /
;;; V27 -- (exp 1000), (atof "1e999"), (read "1e999") -- not an error.

;;; The infinities are held in variables, not written as constants in the
;;; functions below: from a constant SBCL 2.2 derives the type
;;; (DOUBLE-FLOAT +inf +inf), which its own type check then refuses the
;;; infinity itself ("+inf is not of type (OR (DOUBLE-FLOAT -inf -inf)
;;; (DOUBLE-FLOAT +inf +inf))"; the CI image's SBCL 2.2.9).
(defvar *autolisp-positive-infinity*
  #+sbcl sb-ext:double-float-positive-infinity
  #+ccl ccl::double-float-positive-infinity
  #+ecl ext:double-float-positive-infinity
  #-(or sbcl ccl ecl) nil)

(defvar *autolisp-negative-infinity*
  #+sbcl sb-ext:double-float-negative-infinity
  #+ccl ccl::double-float-negative-infinity
  #+ecl ext:double-float-negative-infinity
  #-(or sbcl ccl ecl) nil)

(defun autolisp-infinity (&optional negativep)
  "The double-float infinity, negative when NEGATIVEP."
  (or (if negativep *autolisp-negative-infinity* *autolisp-positive-infinity*)
      (error "No double-float infinity on this implementation.")))

(defun autolisp-infinity-p (object)
  "True when OBJECT is a double-float infinity. EQL, not =: = traps on a NaN
\(SBCL, CCL signal FLOATING-POINT-INVALID-OPERATION)."
  (and (typep object 'double-float)
       *autolisp-positive-infinity*
       (or (eql object *autolisp-positive-infinity*)
           (eql object *autolisp-negative-infinity*))))

;;; NaN (deferred-error-catalogue-strings-numbers). The products compute with
;;; the IEEE quiet NaN: inf - inf, (* inf 0), (/ inf inf) are the NEGATIVE
;;; quiet NaN (bits FFF8000000000000, printed -nan(ind).0 on Windows), ABS and
;;; (atof "nan") the positive one (7FF8000000000000, nan.0) -- BricsCAD
;;; V25.2.05 fr_FR and V27.1.07 en_US, 2026-12-13. Built from its bits: the
;;; host Lisps trap on the operations that would produce it.
(defun autolisp-nan (&optional positivep)
  "The quiet double-float NaN: negative (the one the products' arithmetic
produces) unless POSITIVEP."
  (let ((high (if positivep #x7FF80000 #xFFF80000)))
    #+sbcl (sb-kernel:make-double-float (if (logbitp 31 high) (- high (ash 1 32)) high) 0)
    #+ccl (ccl::double-float-from-bits high 0)
    #+ecl (si:bits-double-float (ash high 32))
    #-(or sbcl ccl ecl) (error "No double-float NaN on this implementation.")))

(defun autolisp-nan-p (object)
  "True when OBJECT is a double-float NaN. Never traps."
  (and (typep object 'double-float)
       #+sbcl (sb-ext:float-nan-p object)
       #+ccl (and (ccl::nan-or-infinity-p object)
                  (not (autolisp-infinity-p object)))
       #+ecl (ext:float-nan-p object)
       #-(or sbcl ccl ecl) nil))

(defun autolisp-nan-negative-p (object)
  "True when the NaN OBJECT has its sign bit set."
  (minusp (float-sign object)))

(defun %overflowed-real-lexeme (lexeme)
  "The value of the real LEXEME the host could not represent: an infinity of
the mantissa's sign when its exponent is positive, 0.0 when it is negative."
  (let* ((negativep (and (plusp (length lexeme)) (char= #\- (char lexeme 0))))
         (marker (position-if (lambda (c) (find c "eEdD")) lexeme))
         (exponent-negative-p (and marker
                                   (< (1+ marker) (length lexeme))
                                   (char= #\- (char lexeme (1+ marker))))))
    (if exponent-negative-p
        (if negativep -0.0d0 0.0d0)
        (autolisp-infinity negativep))))

(defun parse-real-lexeme (lexeme)
  (handler-case
      (with-safe-io-syntax ()
        (let ((value (read-from-string lexeme)))
          (coerce value 'double-float)))
    ;; SBCL: a reader-impossible-number error, CCL: impossible-number, ECL:
    ;; floating-point-overflow -- the real is out of the double range.
    (error () (%overflowed-real-lexeme lexeme))))

(defun make-span (options start-line start-column end-line end-column)
  (make-source-span
   :source-name (reader-options-source-name options)
   :start-line start-line
   :start-column start-column
   :end-line end-line
   :end-column end-column))

(defun hex-digit-p (ch)
  (and ch (digit-char-p ch 16)))

(defun recover-after-string-error (text index line column)
  (let ((length (length text)))
    (loop while (< index length)
          for ch = (char text index)
          do (cond
               ((line-break-char-p ch)
                (incf index)
                (incf line)
                (setf column 1))
               ((char= ch #\")
                (return-from recover-after-string-error (values (1+ index) line (1+ column))))
               (t
                (incf index)
                (incf column))))
    (values index line column)))

(defun unicode-escape-at-p (text index)
  "Whether TEXT has \\U+ or \\u+ and four hexadecimal digits at INDEX."
  (and (<= (+ index 7) (length text))
       (char= #\\ (char text index))
       (char-equal #\u (char text (1+ index)))
       (char= #\+ (char text (+ index 2)))
       (loop for i from (+ index 3) below (+ index 7)
             always (hex-digit-p (char text i)))))

(defun scan-unicode-escape (text backslash-index line column options)
  (let* ((length (length text))
         (u-index (1+ backslash-index))
         (plus-index (1+ u-index))
         (digit-start (1+ plus-index)))
    (unless (and (< plus-index length)
                 (char-equal (char text u-index) #\u)
                 (char= (char text plus-index) #\+))
      (return-from scan-unicode-escape
        (values nil backslash-index line column nil)))
    (let ((digit-end (+ digit-start 4)))
      (unless (and (<= digit-end length)
                   (loop for index from digit-start below digit-end
                         always (hex-digit-p (char text index))))
        (let ((end-column (+ column (- digit-end backslash-index))))
          (return-from scan-unicode-escape
            ;; what follows may end the string
            (values nil
                    digit-start
                    line
                    (+ column (- digit-start backslash-index))
                    (list
                     (make-diagnostic
                      :severity :error
                      :code :invalid-unicode-escape
                      :message "Unicode escape must use \\u+ followed by at least four hexadecimal digits."
                      :span (make-span options line column line end-column)))))))
      (let* ((digits (subseq text digit-start digit-end))
             (code (parse-integer digits :radix 16))
             (character (code-char code))
             (next-column (+ column (- digit-end backslash-index))))
        (unless character
          (return-from scan-unicode-escape
            (values nil
                    digit-end
                    line
                    next-column
                    (list
                     (make-diagnostic
                      :severity :error
                      :code :invalid-unicode-codepoint
                      :message "Unicode escape does not designate a valid character."
                      :span (make-span options line column line next-column))))))
        (values character digit-end line next-column '())))))

(defun apply-string-nul-policy (value)
  "VALUE, a string literal's content, as the dialect's product stores it
when it holds a NUL (made by an escape: \\0, \\00, \\000). Both products
keep string literals as C strings (probe reader-printer, 2026-11-17 /
2026-12-10, (read \"\\\"A\\\\0B\\\"\")):
  :truncate  -- AutoCAD 2022: the string ends at the NUL (\"A\").
  :zero-fill -- BricsCAD V25 / V26 / V27: the length is kept, but only
                what precedes the NUL is copied (\"A\" NUL NUL).
clautolisp (no product) keeps every character (\"A\" NUL \"B\")."
  (let ((nul (position (code-char 0) value)))
    (if (null nul)
        value
        (case (reader-dialect-feature :string-nul)
          (:truncate (subseq value 0 nul))
          (:zero-fill (concatenate 'string
                                   (subseq value 0 nul)
                                   (make-string (- (length value) nul)
                                                :initial-element (code-char 0))))
          (otherwise value)))))

(defun scan-string-literal (text start-index line column options)
  (let ((length (length text))
        (index (1+ start-index))
        (value-out (make-string-output-stream))
        (line0 line)
        (col0 column))
    (loop
      (when (>= index length)
        (return (values nil
                        index
                        line
                        column
                        (list
                         (make-diagnostic
                          :severity :error
                          :code :unterminated-string
                          :message "Unterminated string literal."
                          :span (make-span
                                 options line0 col0 line column))))))
      (let ((ch (char text index)))
        (cond
          ((char= ch #\")
           ;; "a""b" is two strings on AutoCAD 2022 and BricsCAD V25 (probe-read-of-bad-texts.lsp)
           (let* ((end-index (1+ index))
                  (end-column (1+ column))
                  (lexeme (subseq text start-index end-index)))
             (return
               (values
                (make-token
                 :kind :string
                 :lexeme lexeme
                 :value (apply-string-nul-policy
                         (get-output-stream-string value-out))
                 :span (make-span options line0 col0 line end-column)
                 :acceptance-mode :strict)
                end-index
                line
                end-column
                '()))))
          ;; An octal escape: \ and one to three octal digits, the character
          ;; of that code ("\101" is "A", "\377" code 255) on AutoCAD 2022
          ;; and BricsCAD V25 / V26 (probe reader-printer, 2026-10-28).
          ;; "\0" alone is code 0 (as before).
          ;; A bare \u (no + after it: not a \U+XXXX escape) is read
          ;; differently by each product (probe reader-printer, 2026-11-17 /
          ;; 2026-12-10): AutoCAD 2022 makes it "uu", BricsCAD V25 / V26 /
          ;; V27 "U" -- "A\u0041B" is "Auu0041B" / "AU0041B". clautolisp
          ;; (no product) keeps the u, like any other unknown escape.
          ((and (char= ch #\\)
                (< (1+ index) length)
                (char= (char text (1+ index)) #\u)
                (not (and (< (+ index 2) length)
                          (char= (char text (+ index 2)) #\+)))
                (reader-dialect-feature :string-escape-bare-u))
           (write-string (ecase (reader-dialect-feature :string-escape-bare-u)
                           (:doubled "uu")
                           (:upcase "U"))
                         value-out)
           (incf index 2)
           (incf column 2))
          ;; the products differ on \U, so the caller is told; what it becomes is seen below
          ((when (and (char= ch #\\)
                      (< (1+ index) length)
                      (char-equal (char text (1+ index)) #\u))
             (signal 'clautolisp.autolisp-reader:unicode-escape-in-string-literal
                     :source-name (reader-options-source-name options)
                     :line line
                     :escape (subseq text index (+ index (if (unicode-escape-at-p text index) 7 2))))
             nil))
          ;; \U+XXXX stays as it is on AutoCAD; another \U there is "UU"
          ((and (char= ch #\\)
                (< (1+ index) length)
                (char-equal (char text (1+ index)) #\u)
                (reader-dialect-feature :string-escape-unicode-kept))
           (cond ((unicode-escape-at-p text index)
                  (write-string text value-out :start index :end (+ index 7))
                  (incf index 7)
                  (incf column 7))
                 (t
                  (write-char (char text (1+ index)) value-out)
                  (write-char (char text (1+ index)) value-out)
                  (incf index 2)
                  (incf column 2))))
          ((and (char= ch #\\)
                (< (1+ index) length)
                (digit-char-p (char text (1+ index)) 8))
           (let* ((end (loop for i from (1+ index) below (min length (+ index 4))
                             while (digit-char-p (char text i) 8)
                             finally (return i)))
                  (code (parse-integer text :start (1+ index) :end end :radix 8)))
             (write-char (code-char code) value-out)
             (incf column (- end index))
             (setf index end)))
          ;; Universal AutoLISP / Visual LISP single-character string
          ;; escapes. These are recognised in every dialect, not only
          ;; under extended-string-escapes-p; vendor reference pages
          ;; for PRINC, PRIN1, and string syntax document them as the
          ;; baseline.
          ((and (char= ch #\\)
                (< (1+ index) length)
                (member (char text (1+ index))
                        '(#\\ #\" #\n #\t #\r #\e #\0)))
           (let ((escape (char text (1+ index))))
             (write-char (case escape
                           (#\n #\Newline)
                           (#\t #\Tab)
                           (#\r #\Return)
                           (#\e (code-char 27))
                           (#\0 (code-char 0))
                           (otherwise escape))
                         value-out))
           (incf index 2)
           (incf column 2))
          ((and (char= ch #\\)
                (reader-options-extended-string-escapes-p options))
           (when (>= (1+ index) length)
             (return
               (values nil
                       (1+ index)
                       line
                       (1+ column)
                       (list
                        (make-diagnostic
                         :severity :error
                         :code :dangling-string-escape
                         :message "Dangling escape at end of string literal."
                         :span (make-span options line column line (1+ column)))))))
           (multiple-value-bind (unicode-char next-index next-line next-column diags)
               (scan-unicode-escape text index line column options)
             (cond
               (diags
                (multiple-value-bind (recovered-index recovered-line recovered-column)
                    (recover-after-string-error text next-index next-line next-column)
                  (return (values nil
                                  recovered-index
                                  recovered-line
                                  recovered-column
                                  diags))))
               (unicode-char
                (write-char unicode-char value-out)
                (setf index next-index
                      line next-line
                      column next-column))
               (t
                (write-char (char text (1+ index)) value-out)
                (incf index 2)
                (incf column 2)))))
          ;; Any other escape: AutoCAD 2022 and BricsCAD V25 / V26 drop the
          ;; backslash and keep the character ("\x41" is "x41", "\q" is
          ;; "q": the classic "C:\dir" -> "C:dir"), whatever the token mode
          ;; (the BricsCAD dialects tokenize in :lax mode, and BricsCAD drops
          ;; it too). clautolisp used to keep the backslash.
          ((and (char= ch #\\)
                (< (1+ index) length))
           (incf index)
           (incf column))
          ((char= ch #\Newline)
           (write-char ch value-out)
           (incf index)
           (incf line)
           (setf column 1))
          ((char= ch #\Return)
           ;; A LONE CR (a CR LF was already turned into LF): engines
           ;; disagree on what it becomes, so the caller is told.
           (signal 'clautolisp.autolisp-reader:lone-cr-in-string-literal
                   :source-name (reader-options-source-name options)
                   :line line
                   :column column)
           (write-char (if (eq (reader-options-lone-cr-in-string options) :newline)
                           #\Newline
                           #\Return)
                       value-out)
           (incf index)
           (incf line)
           (setf column 1))
          (t
           (write-char ch value-out)
           (incf index)
           (incf column)))))))

(defun block-comment-token-p (token)
  "T iff TOKEN is a :COMMENT token spelt ;| ... |; — the AutoLISP
block-comment form. Used by the tokenizer to keep block comments
in the stream even when RETAIN-COMMENTS-P is nil so the parser
can capture them as doc-strings for the next form."
  (and (eq (token-kind token) :comment)
       (let ((lex (token-lexeme token)))
         (and (>= (length lex) 2)
              (string= ";|" lex :end2 2)))))

(defun scan-comment (text start-index line column options)
  (let ((length (length text)))
    (if (and (< (1+ start-index) length)
             (char= (char text (1+ start-index)) #\|))
        (scan-block-comment text start-index line column options)
        (scan-line-comment text start-index line column options))))

(defun scan-line-comment (text start-index line column options)
  (let ((length (length text))
        (index start-index)
        (column0 column))
    (loop while (and (< index length)
                     (not (line-break-char-p (char text index))))
          do (incf index)
             (incf column))
    (values
     (make-token
      :kind :comment
      :lexeme (subseq text start-index index)
      :value (subseq text start-index index)
      :span (make-span options line column0 line column)
      :acceptance-mode :strict)
     index
     line
     column
     '())))

(defun scan-block-comment (text start-index line column options)
  (let ((length (length text))
        (index (+ start-index 2))
        (line0 line)
        (column0 column))
    (incf column 2)
    (loop
      (when (>= index length)
        (return
          (values nil
                  index
                  line
                  column
                  (list
                   (make-diagnostic
                    :severity :error
                    :code :unterminated-block-comment
                    :message "Unterminated block comment."
                    :span (make-span options line0 column0 line column))))))
      (let ((ch (char text index)))
        (cond
          ((and (char= ch #\|)
                (< (1+ index) length)
                (char= (char text (1+ index)) #\;))
           (let ((end-index (+ index 2))
                 (end-column (+ column 2)))
             (return
               (values
                (make-token
                 :kind :comment
                 :lexeme (subseq text start-index end-index)
                 :value (subseq text start-index end-index)
                 :span (make-span options line0 column0 line end-column)
                 :acceptance-mode :strict)
                end-index
                line
                end-column
                '()))))
          ((line-break-char-p ch)
           (incf index)
           (incf line)
           (setf column 1))
          (t
           (incf index)
           (incf column)))))))

(defun leading-dot-real-lexeme-p (lexeme)
  "T iff LEXEME is a real spelt with no digit before its dot: .5, +.5,
-.5e3 -- what both products refuse to read as a real (probe
reader-printer, 2026-11-17 / 2026-12-10)."
  (let ((start (if (and (> (length lexeme) 0)
                        (member (char lexeme 0) '(#\+ #\-)))
                   1
                   0)))
    (and (< (1+ start) (length lexeme))
         (char= (char lexeme start) #\.)
         (digit-char-10-p (char lexeme (1+ start)))
         (lax-real-lexeme-p lexeme))))

(defun classify-lexeme-token (lexeme span options)
  (let* ((strictp (eq (reader-options-token-mode options) :strict))
         (acceptance-mode (if strictp :strict :lax))
         (vendor-reals-p (and (leading-dot-real-lexeme-p lexeme)
                              (reader-dialect-feature :real-needs-integer-part))))
    ;; Under a vendor dialect, .5 is a read error ("misplaced dot" on
    ;; AutoCAD 2022, "syntax-error" on BricsCAD V25 / V26 / V27) and +.5 /
    ;; -.5 are symbols, not reals. clautolisp (no product) still reads them
    ;; as reals, the lenient reading SCHMS sources were written against.
    (when (and vendor-reals-p
               (not (member (char lexeme 0) '(#\+ #\-))))
      ;; Signalled, like a parser error (PARSER-ERROR): READ and LOAD fail.
      (error 'simple-error
             :format-control "Misplaced dot in ~A~@[ (line ~D)~]: a real needs a digit before its dot (0~A)."
             :format-arguments
             (list lexeme
                   (and span (source-span-start-line span))
                   lexeme)))
    (cond
      (vendor-reals-p
       (make-symbol-lexeme-token lexeme span options acceptance-mode))
      ((strict-integer-lexeme-p lexeme)
       (let ((integer-value (parse-integer lexeme)))
         (if (integer-literal-in-range-p integer-value
                                         (reader-integer-bits options))
             (values
              (make-token
               :kind :integer
               :lexeme lexeme
               :value integer-value
               :span span
               :acceptance-mode :strict)
              '())
             (values
              (make-token
               :kind :real
               :lexeme lexeme
               :value (coerce integer-value 'double-float)
               :span span
               :acceptance-mode :strict
               :overflowed-integer-p t)
              (if (reader-options-warn-on-integer-overflow-p options)
                  (list
                   (make-diagnostic
                    :severity :warning
                    :code :integer-overflow-read-as-real
                    :message
                    (format nil "Integer-shaped token is outside the signed ~D-bit range and was read as a real."
                            (reader-integer-bits options))
                    :span span))
                  '())))))
      ((strict-real-lexeme-p lexeme)
       (values
        (make-token
         :kind :real
         :lexeme lexeme
         :value (parse-real-lexeme lexeme)
         :span span
         :acceptance-mode :strict)
        '()))
      ((and (not strictp)
            (lax-real-lexeme-p lexeme))
       (values
        (make-token
         :kind :real
         :lexeme lexeme
         :value (parse-real-lexeme lexeme)
         :span span
         :acceptance-mode :lax)
        '()))
      (t
       (make-symbol-lexeme-token lexeme span options acceptance-mode)))))

(defun make-symbol-lexeme-token (lexeme span options acceptance-mode)
  "(values TOKEN DIAGNOSTICS) for LEXEME read as a symbol. AutoCAD 2022
ends a symbol's name at its first dot and drops the rest of the token
(probe reader-printer, 2026-11-17): a.b is A, (a.b) is (A), 1.5.2 is the
symbol 1, +.5 the symbol +. BricsCAD keeps the dots (A.B, 1.5.2, +.5)."
  ;; No symbol begins with a dot: .b, a list (a .b) too, is an error on both products (probe-evaluation-2.lsp, 2026-12-30).
  (when (and (char= #\. (char lexeme 0)) (reader-dialect-feature :real-needs-integer-part))
    (error 'simple-error
           :format-control "Misplaced dot in ~A~@[ (line ~D)~]."
           :format-arguments (list lexeme (and span (source-span-start-line span)))))
  (let* ((dot (position #\. lexeme))
         (name (if (and dot (> dot 0)
                        (reader-dialect-feature :symbol-ends-at-dot))
                   (subseq lexeme 0 dot)
                   lexeme)))
    (values
     (make-token
      :kind :symbol
      :lexeme name
      :value (canonicalize-symbol-name name options)
      :span span
      :acceptance-mode acceptance-mode)
     '())))

(defun scan-bare-token (text start-index line column options)
  (let ((length (length text))
        (index start-index)
        (line0 line)
        (col0 column))
    (loop while (and (< index length)
                     (not (delimiter-char-p (char text index)))
                     (not (member (char text index) '(#\( #\) #\'))))
          do (incf index)
             (incf column))
    (let* ((lexeme (subseq text start-index index))
           (span (make-span options line0 col0 line column)))
      (if (string= lexeme ".")
          (values
           (make-token
            :kind :dot
            :lexeme lexeme
            :value lexeme
            :span span
            :acceptance-mode :strict)
           index
           line
           column
           '())
          (multiple-value-bind (token diagnostics)
              (classify-lexeme-token lexeme span options)
            (values token index line column diagnostics))))))

(defvar *bad-strings-as-tokens* nil
  "True when a string literal that is not valid makes a token :BAD-STRING, whose value is the diagnostic: the parser
signals it when it comes to it.")

(defun scan-tokens (text options)
  (let ((tokens '())
        (diagnostics '())
        (length (length text))
        (index 0)
        (line 1)
        (column 1))
    (labels ((emit (token)
               (push token tokens))
             (emit-diagnostics (items)
               (setf diagnostics (nconc diagnostics items))))
      (loop while (< index length)
            do (let ((ch (char text index)))
                 (cond
                   ((whitespace-char-p ch)
                    (if (line-break-char-p ch)
                        (progn
                          (incf index)
                          (incf line)
                          (setf column 1))
                        (progn
                          (incf index)
                          (incf column))))
                   ((char= ch #\;)
                    (multiple-value-bind (token next-index next-line next-column diags)
                        (scan-comment text index line column options)
                      ;; Block comments (;| ... |;) are always emitted so
                      ;; the parser can consume them as the doc-carrying
                      ;; tokens of source-aware-defun-documentation. Line
                      ;; comments stay gated on RETAIN-COMMENTS-P because
                      ;; they never carry documentation and dropping them
                      ;; cheapens the token stream for the common case
                      ;; (concrete-syntax tooling overrides via the flag).
                      (when (or (reader-options-retain-comments-p options)
                                (and token
                                     (block-comment-token-p token)))
                        (emit token))
                      (emit-diagnostics diags)
                      (setf index next-index
                            line next-line
                            column next-column)))
                   ((char= ch #\()
                    (emit (make-token :kind :left-paren
                                      :lexeme "("
                                      :value "("
                                      :span (make-span options line column line (1+ column))
                                      :acceptance-mode :strict))
                    (incf index)
                    (incf column))
                   ((char= ch #\))
                    (emit (make-token :kind :right-paren
                                      :lexeme ")"
                                      :value ")"
                                      :span (make-span options line column line (1+ column))
                                      :acceptance-mode :strict))
                    (incf index)
                    (incf column))
                   ((char= ch #\')
                    (emit (make-token :kind :quote
                                      :lexeme "'"
                                      :value "'"
                                      :span (make-span options line column line (1+ column))
                                      :acceptance-mode :strict))
                    (incf index)
                    (incf column))
                   ((char= ch #\")
                    (multiple-value-bind (token next-index next-line next-column diags)
                        (scan-string-literal text index line column options)
                      (cond (token (emit token))
                            (*bad-strings-as-tokens*
                             (emit (make-token :kind :bad-string
                                               :lexeme (subseq text index next-index)
                                               :value (first diags)
                                               :span (make-span options line column next-line next-column)
                                               :acceptance-mode :strict))))
                      (emit-diagnostics diags)
                      (setf index next-index
                            line next-line
                            column next-column)))
                   (t
                    (multiple-value-bind (token next-index next-line next-column diags)
                        (scan-bare-token text index line column options)
                      (emit token)
                      (emit-diagnostics diags)
                      (setf index next-index
                            line next-line
                            column next-column))))))
      (emit (make-token :kind :eof
                        :lexeme ""
                        :value nil
                        :span (make-span options line column line column)
                        :acceptance-mode :strict)))
    (values (nreverse tokens) diagnostics)))
