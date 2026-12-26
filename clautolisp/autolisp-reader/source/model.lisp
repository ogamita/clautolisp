(in-package #:clautolisp.autolisp-reader.internal)

(defstruct source-span
  (source-name nil :type (or null string))
  (start-line 1 :type fixnum)
  (start-column 1 :type fixnum)
  (end-line 1 :type fixnum)
  (end-column 1 :type fixnum))

(defstruct diagnostic
  (severity :error :type keyword)
  (code :unknown :type keyword)
  (message "" :type string)
  (span nil :type (or null source-span)))

(defmethod print-object ((diagnostic diagnostic) stream)
  "With PRINC, as in the message of an error: the text and the place. With PRIN1 the structure."
  (if *print-escape*
      (call-next-method)
      (let ((span (diagnostic-span diagnostic)))
        (write-string (string-right-trim "." (diagnostic-message diagnostic)) stream)
        (when span
          (format stream ", at line ~D, column ~D~@[ of ~A~]"
                  (source-span-start-line span) (source-span-start-column span) (source-span-source-name span))))))

(defstruct (reader-options
            (:constructor make-reader-options
                (&key
                 (token-mode :strict)
                 (retain-comments-p nil)
                 (recover-malformed-p nil)
                 (warn-on-integer-overflow-p nil)
                 (extended-string-escapes-p nil)
                 (canonical-case :upcase)
                 (lone-cr-in-string :keep)
                 (integer-bits nil)
                 source-name)))
  (token-mode :strict :type keyword)
  (retain-comments-p nil :type boolean)
  (recover-malformed-p nil :type boolean)
  (warn-on-integer-overflow-p nil :type boolean)
  (extended-string-escapes-p nil :type boolean)
  (canonical-case :upcase :type keyword)
  ;; What a lone CR (code 13, not followed by LF) written literally inside
  ;; a string literal becomes: :keep (the CR, as READ does in every vendor
  ;; and LOAD does in AutoCAD) or :newline (an LF, as LOAD does in
  ;; BricsCAD). issues/closed/lone-cr-in-string-literal.issue.
  (lone-cr-in-string :keep :type (member :keep :newline))
  ;; The width of an integer literal: 32 (AutoCAD) or 64 (BricsCAD x64,
  ;; deferred-bricscad-64-bit-integers). NIL: ask *INTEGER-BITS-RESOLVER*,
  ;; which the runtime points at the current dialect, so READ, LOAD and the
  ;; CLI's entry file all follow (setq *AUTOLISP-DIALECT* ...).
  (integer-bits nil :type (member nil 32 64))
  (source-name nil :type (or null string)))

(defstruct token
  (kind :eof :type keyword)
  (lexeme "" :type string)
  (value nil)
  (span nil :type (or null source-span))
  (acceptance-mode :strict :type keyword)
  (overflowed-integer-p nil :type boolean))

(defstruct comment-object
  (text "" :type string)
  (span nil :type (or null source-span))
  (kind :line-comment :type keyword))

(defstruct dot-object
  (lexeme "." :type string)
  (span nil :type (or null source-span)))

(defstruct symbol-object
  (original-name "" :type string)
  (canonical-name "" :type string)
  (span nil :type (or null source-span))
  (acceptance-mode :strict :type keyword))

(defstruct string-object
  (value "" :type string)
  (lexeme "" :type string)
  (span nil :type (or null source-span))
  (acceptance-mode :strict :type keyword))

(defstruct integer-object
  (value 0 :type integer)
  (lexeme "" :type string)
  (span nil :type (or null source-span))
  (acceptance-mode :strict :type keyword))

(defstruct real-object
  (value 0d0 :type double-float)
  (lexeme "" :type string)
  (span nil :type (or null source-span))
  (acceptance-mode :strict :type keyword)
  (overflowed-integer-p nil :type boolean))

(defstruct cons-object
  (elements '() :type list)
  (tail nil)
  (dotted-p nil :type boolean)
  (span nil :type (or null source-span))
  ;; Text of the ;| ... |; block comment immediately preceding this
  ;; form in the source (delimiters stripped, internal indentation
  ;; preserved). Threaded through the parser's pending-doc slot and
  ;; consumed by the runtime's defun / setq handlers as documentation
  ;; attached to the binding being created or modified. nil when no
  ;; block comment preceded the form. See
  ;; issues/closed/source-aware-defun-documentation.issue for the
  ;; design and the read-time / eval-time split.
  (preceding-doc nil :type (or null string)))

(defstruct quote-object
  object
  (span nil :type (or null source-span)))

(defstruct concrete-list-object
  (items '() :type list)
  (span nil :type (or null source-span)))

(defstruct read-result
  (objects '() :type list)
  (diagnostics '() :type list))

(defun clone-reader-options (options &rest initargs)
  (apply #'make-reader-options
         :token-mode (reader-options-token-mode options)
         :retain-comments-p (reader-options-retain-comments-p options)
         :recover-malformed-p (reader-options-recover-malformed-p options)
         :warn-on-integer-overflow-p
         (reader-options-warn-on-integer-overflow-p options)
         :extended-string-escapes-p
         (reader-options-extended-string-escapes-p options)
         :canonical-case (reader-options-canonical-case options)
         :lone-cr-in-string (reader-options-lone-cr-in-string options)
         :integer-bits (reader-options-integer-bits options)
         :source-name (reader-options-source-name options)
         initargs))

(defun combine-spans (start-span end-span)
  (make-source-span
   :source-name (or (and start-span (source-span-source-name start-span))
                    (and end-span (source-span-source-name end-span)))
   :start-line (if start-span (source-span-start-line start-span) 1)
   :start-column (if start-span (source-span-start-column start-span) 1)
   :end-line (if end-span (source-span-end-line end-span) 1)
   :end-column (if end-span (source-span-end-column end-span) 1)))
