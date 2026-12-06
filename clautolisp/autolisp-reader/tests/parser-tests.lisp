(in-package #:clautolisp.autolisp-reader.tests)

(in-suite autolisp-reader-suite)

(test read-dotted-pair
  (let* ((result (read-forms-from-string "(a . c)"))
         (object (first (read-result-objects result))))
    (is (typep object 'cons-object))
    (is (cons-object-dotted-p object))
    (is (= 1 (length (cons-object-elements object))))
    (is (typep (first (cons-object-elements object)) 'symbol-object))
    (is (typep (cons-object-tail object) 'symbol-object))))

(test read-symbol-form
  (let* ((result (read-forms-from-string "y"))
         (object (first (read-result-objects result))))
    (is (typep object 'symbol-object))))

(test read-quote-form
  (let* ((result (read-forms-from-string "'x"))
         (object (first (read-result-objects result))))
    (is (typep object 'quote-object))
    (is (typep (quote-object-object object) 'symbol-object))))

(test read-concrete-comments-and-dot
  (let* ((result
           (read-concrete-from-string
            "( a ; comment 1
  . ; comment 2
  c ; comment 3
)
"))
         (object (first (read-result-objects result)))
         (items (concrete-list-object-items object)))
    (is (typep object 'concrete-list-object))
    (is (= 6 (length items)))
    (is (typep (first items) 'symbol-object))
    (is (typep (second items) 'comment-object))
    (is (typep (third items) 'dot-object))
    (is (typep (fourth items) 'comment-object))
    (is (typep (fifth items) 'symbol-object))
    (is (typep (sixth items) 'comment-object))))

(test read-block-comments
  (let* ((result (read-forms-from-string "(a ;| block
comment |; b)"))
         (object (first (read-result-objects result))))
    (is (typep object 'cons-object))
    (is (= 2 (length (cons-object-elements object))))))

(test read-concrete-block-comments
  (let* ((result (read-concrete-from-string "(a ;| block
comment |; b)"))
         (object (first (read-result-objects result)))
         (items (concrete-list-object-items object)))
    (is (typep object 'concrete-list-object))
    (is (= 3 (length items)))
    (is (typep (second items) 'comment-object))
    (is (eq :block-comment (comment-object-kind (second items))))))

(test read-string-with-extended-escapes
  (let* ((result (read-forms-from-string
                  "\"Erreur d\\u+00E9tect\\u+00E9e \\#ok\\\".\""
                  :extended-string-escapes-p t))
         (object (first (read-result-objects result))))
    (is (typep object 'string-object))
    (is (string= "Erreur détectée #ok\"."
                 (string-object-value object)))))

(test read-string-with-default-quote-and-backslash-escapes
  (let* ((result (read-forms-from-string "\"a\\\\b\\\"c\""))
         (object (first (read-result-objects result))))
    (is (typep object 'string-object))
    (is (string= "a\\b\"c"
                 (string-object-value object)))))

(test normalized-line-endings
  (let* ((result
           (read-forms-from-string
            (format nil "(\"a\")~C~C(\"b\")~C(\"c\")"
                    #\Return
                    #\Newline
                    #\Return)))
         (objects (read-result-objects result)))
    (is (= 3 (length objects)))))

(test read-forms-from-file-with-default-external-format
  (let* ((path (merge-pathnames
                #P"autolisp-reader-default-external-format.lsp"
                (uiop:temporary-directory))))
    (unwind-protect
         (progn
           (with-open-file (stream path
                                   :direction :output
                                   :if-exists :supersede
                                   :if-does-not-exist :create)
             (write-string "(abc 42)" stream))
           (let* ((result (read-forms-from-file path))
                  (objects (read-result-objects result)))
             (is (= 1 (length objects)))
             (is (typep (first objects) 'cons-object))))
      (when (probe-file path)
        (delete-file path)))))

(test read-file-with-invalid-utf-8-signals-on-every-host
  "A default-encoding (UTF-8) source holding a lone latin-1 byte is an error on
every host: SBCL's stream signals, CCL's substitutes U+FFFD, which the reader
turns into SOURCE-DECODING-ERROR. A U+FFFD the file really contains is kept."
  (let ((path (merge-pathnames #P"autolisp-reader-invalid-utf-8.lsp"
                               (uiop:temporary-directory))))
    (flet ((write-octets (octets)
             (with-open-file (stream path :direction :output :if-exists :supersede
                                          :element-type '(unsigned-byte 8))
               (write-sequence (coerce octets '(vector (unsigned-byte 8))) stream))))
      (unwind-protect
           (progn
             (write-octets '(40 112 114 105 110 99 32 34 #xE9 34 41))  ; (princ "<e9>")
             (is (eq :error
                     (handler-case (progn (read-forms-from-file path) :read)
                       (error () :error))))
             (write-octets '(40 112 114 105 110 99 32 34 #xEF #xBF #xBD 34 41))
             (is (= 1 (length (read-result-objects (read-forms-from-file path))))))
        (when (probe-file path)
          (delete-file path))))))

(test read-file-as-cp1252-decodes-every-byte-like-windows
  "windows-1252 leaves 0x81 0x8D 0x8F 0x90 0x9D unassigned, but Windows'
own decoder (MultiByteToWideChar, which BricsCAD and AutoCAD use to read an
ANSI source) maps them to the C1 controls U+0081 ... U+009D instead of
refusing them: a UTF-8 file read as windows-1252 -- the closing quote U+201D
is E2 80 9D -- must load as it does in the CAD, not stop on the 0x9D byte
(cp1252-unassigned-bytes.issue). Every host, every line-ending variant."
  (let ((path (merge-pathnames #P"autolisp-reader-cp1252-unassigned.lsp"
                               (uiop:temporary-directory))))
    (unwind-protect
         (progn
           (with-open-file (stream path :direction :output :if-exists :supersede
                                        :element-type '(unsigned-byte 8))
             ;; ; <81 8D 8F 90 9D> CR LF (princ "<E2 80 9D>")
             (write-sequence
              (coerce '(59 32 #x81 #x8D #x8F #x90 #x9D 13 10
                        40 112 114 105 110 99 32 34 #xE2 #x80 #x9D 34 41)
                      '(vector (unsigned-byte 8)))
              stream))
           (dolist (external-format '(:cp1252 (:cp1252 :newline :crlf)))
             (let ((text (clautolisp.autolisp-reader.internal:decode-and-normalize-file
                          path :external-format external-format)))
               (is (equal (list #x81 #x8D #x8F #x90 #x9D)
                          (map 'list #'char-code (subseq text 2 7)))
                   "~S: unassigned bytes decoded as ~S" external-format
                   (map 'list #'char-code (subseq text 2 7)))
               (is (equal (list #xE2 #x20AC #x9D)
                          (map 'list #'char-code
                               (subseq text (- (length text) 5) (- (length text) 2))))
                   "~S: UTF-8 U+201D decoded as ~S" external-format text))
             (is (= 1 (length (read-result-objects
                               (read-forms-from-file
                                path :external-format external-format)))))))
      (when (probe-file path)
        (delete-file path)))))

(test decode-octets-with-replacement-per-byte
  "The -Ereplacement-in decoder: each byte the encoding cannot decode becomes
the replacement character, or under :LOW-BYTE its own code point; the rest
decodes as usual. NIL for an encoding it does not know."
  (flet ((decode (octets format replacement)
           (multiple-value-list
            (clautolisp.autolisp-reader.internal:decode-octets-with-replacement
             (coerce octets '(vector (unsigned-byte 8))) format replacement))))
    ;; a <E9> b: E9 opens a sequence b does not continue
    (is (equal (list "a?b" 1) (decode '(97 #xE9 98) :utf-8 #\?)))
    (is (equal (list (coerce (list #\a (code-char #xE9) #\b) 'string) 1)
               (decode '(97 #xE9 98) :utf-8 :low-byte)))
    ;; a truncated sequence at the end: each of its bytes is replaced
    (is (equal (list "a??" 2) (decode '(97 #xE2 #x80) :utf-8 #\?)))
    ;; valid multi-byte text is untouched
    (is (equal (list (string (code-char #x201D)) 0) (decode '(#xE2 #x80 #x9D) :utf-8 #\?)))
    ;; a single-octet code page with holes (cp1250 leaves 0x81 unassigned)
    (is (equal (list "x?" 1) (decode '(120 #x81) :cp1250 #\?)))
    ;; windows-1252 has none left: 0x9D decodes as Windows does
    (is (equal (list (string (code-char #x9D)) 0) (decode '(#x9D) :cp1252 #\?)))
    (is (equal '(nil) (decode '(97) :no-such-codec-xyzzy #\?)))))

(test read-file-with-input-replacement
  "decode-and-normalize-file honours :INPUT-REPLACEMENT, and signals
INPUT-BYTES-REPLACED with the count; without it the file is refused."
  (let ((path (merge-pathnames #P"autolisp-reader-input-replacement.lsp"
                               (uiop:temporary-directory))))
    (unwind-protect
         (progn
           (with-open-file (stream path :direction :output :if-exists :supersede
                                        :element-type '(unsigned-byte 8))
             (write-sequence (coerce '(40 112 114 105 110 99 32 34 #xE9 34 41)
                                     '(vector (unsigned-byte 8)))
                             stream))
           (is (eq :error
                   (handler-case (progn (read-forms-from-file path :external-format :utf-8)
                                        :read)
                     (error () :error))))
           (let ((count nil))
             (handler-bind ((clautolisp.autolisp-reader:input-bytes-replaced
                              (lambda (condition)
                                (setf count (clautolisp.autolisp-reader:input-bytes-replaced-count condition)))))
               (is (equal "(princ \"?\")"
                          (clautolisp.autolisp-reader.internal:decode-and-normalize-file
                           path :external-format :utf-8 :input-replacement #\?))))
             (is (eql 1 count))))
      (when (probe-file path)
        (delete-file path)))))

;;; --- preceding-doc (source-aware-defun-documentation) -------------

(test preceding-doc-attaches-to-following-cons-form
  ;; A ;| block |; immediately before a (form) lands in the
  ;; cons-object's preceding-doc slot, delimiters stripped, internal
  ;; whitespace preserved verbatim.
  (let* ((result (read-forms-from-string ";| hello |;
(defun foo () 1)"))
         (object (first (read-result-objects result))))
    (is (typep object 'cons-object))
    (is (string= " hello " (cons-object-preceding-doc object)))))

(test preceding-doc-line-comments-between-block-and-form
  ;; Plain ; line comments between the block and the next form do
  ;; not clear the pending-doc — the block still attaches.
  (let* ((result (read-forms-from-string ";| doc |;
; line one
; line two
(defun foo () 1)"))
         (object (first (read-result-objects result))))
    (is (typep object 'cons-object))
    (is (string= " doc " (cons-object-preceding-doc object)))))

(test preceding-doc-second-block-clobbers-first
  ;; Two block comments before any form: the SECOND one wins
  ;; (matches Common Lisp / Emacs Lisp doc-string semantics).
  (let* ((result (read-forms-from-string ";| first |;
;| second |;
(defun foo () 1)"))
         (object (first (read-result-objects result))))
    (is (typep object 'cons-object))
    (is (string= " second " (cons-object-preceding-doc object)))))

(test preceding-doc-absent-when-no-block
  ;; A bare (defun ...) with no preceding block has nil for
  ;; preceding-doc — distinguishable from the empty string.
  (let* ((result (read-forms-from-string "(defun foo () 1)"))
         (object (first (read-result-objects result))))
    (is (typep object 'cons-object))
    (is (null (cons-object-preceding-doc object)))))

(test preceding-doc-nested-form
  ;; The pending-doc threading operates at any nesting depth, not
  ;; just top-level — an inner (defun ...) preceded by a block
  ;; comment inside an outer form gets its own preceding-doc.
  (let* ((result (read-forms-from-string
                  "(progn
                     ;| inner |;
                     (defun foo () 1))"))
         (outer (first (read-result-objects result)))
         (inner (second (cons-object-elements outer))))
    (is (typep outer 'cons-object))
    (is (null (cons-object-preceding-doc outer)))
    (is (typep inner 'cons-object))
    (is (string= " inner " (cons-object-preceding-doc inner)))))

(test preceding-doc-dropped-on-atom
  ;; An atom (symbol, string, number, quote) cannot carry doc —
  ;; the pending-doc is silently dropped so it does not bleed onto
  ;; a later form.
  (let* ((result (read-forms-from-string ";| dropped |;
foo
(defun bar () 1)"))
         (objects (read-result-objects result))
         (atom (first objects))
         (form (second objects)))
    (is (typep atom 'symbol-object))
    (is (typep form 'cons-object))
    (is (null (cons-object-preceding-doc form)))))

(test preceding-doc-preserves-internal-whitespace
  ;; Internal newlines and indentation between ;| and |; are kept
  ;; verbatim so multi-line doc blocks survive the round trip.
  (let* ((result (read-forms-from-string ";|
  line one
  line two
|;
(defun foo () 1)"))
         (object (first (read-result-objects result))))
    (is (typep object 'cons-object))
    (is (string= (format nil "~%  line one~%  line two~%")
                 (cons-object-preceding-doc object)))))

(test preceding-doc-at-file-start-attaches-to-first-form
  ;; A block comment at the very start of input (no prior whitespace)
  ;; attaches to the first form that follows.
  (let* ((result (read-forms-from-string ";|head|;(defun foo () 1)"))
         (object (first (read-result-objects result))))
    (is (typep object 'cons-object))
    (is (string= "head" (cons-object-preceding-doc object)))))

(test preceding-doc-trailing-block-is-dropped
  ;; A block comment at end-of-file with no following form is
  ;; silently discarded — there is no form to attach it to.
  (let* ((result (read-forms-from-string "(defun foo () 1)
;| trailing |;"))
         (objects (read-result-objects result))
         (object (first objects)))
    (is (= 1 (length objects)))
    (is (typep object 'cons-object))
    (is (null (cons-object-preceding-doc object)))))
