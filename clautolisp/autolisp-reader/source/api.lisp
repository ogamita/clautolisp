(in-package #:clautolisp.autolisp-reader.internal)

(defun ensure-reader-options (options &rest initargs)
  (if options
      (apply #'clone-reader-options options initargs)
      (apply #'make-reader-options initargs)))

(defun tokenize-normalized-text (text options)
  (multiple-value-bind (tokens diagnostics)
      (scan-tokens text options)
    (make-read-result :objects tokens :diagnostics diagnostics)))

(defun parse-normalized-text (text options parser)
  (multiple-value-bind (tokens diagnostics)
      (let ((*bad-strings-as-tokens* (eq parser #'parse-form-tokens)))
        (scan-tokens text options))
    (make-read-result
     ;; an open string swallows the rest: that is what to say, and not what is missing at the end
     :objects (handler-bind ((syntax-error
                               (lambda (condition)
                                 (let ((open (find :unterminated-string diagnostics :key #'diagnostic-code)))
                                   (when open (setf (first (simple-condition-format-arguments condition)) open))))))
                (funcall parser tokens options))
     :diagnostics diagnostics)))

(in-package #:clautolisp.autolisp-reader)

(deftype reader-options ()
  'clautolisp.autolisp-reader.internal::reader-options)

(deftype source-span ()
  'clautolisp.autolisp-reader.internal::source-span)

(deftype diagnostic ()
  'clautolisp.autolisp-reader.internal::diagnostic)

(deftype syntax-error ()
  'clautolisp.autolisp-reader.internal::syntax-error)

(defun syntax-error-objects-before (condition)
  "The top-level forms that were read before the one that CONDITION is about."
  (clautolisp.autolisp-reader.internal::syntax-error-objects-before condition))

(defun call-reading-the-first-form-only (thunk)
  "Call THUNK, in which a text is read up to the end of its first form: what follows is not looked at, whatever it is."
  (let ((clautolisp.autolisp-reader.internal::*first-form-only* t)) (funcall thunk)))

(deftype token ()
  'clautolisp.autolisp-reader.internal::token)

(deftype comment-object ()
  'clautolisp.autolisp-reader.internal::comment-object)

(deftype dot-object ()
  'clautolisp.autolisp-reader.internal::dot-object)

(deftype symbol-object ()
  'clautolisp.autolisp-reader.internal::symbol-object)

(deftype string-object ()
  'clautolisp.autolisp-reader.internal::string-object)

(deftype integer-object ()
  'clautolisp.autolisp-reader.internal::integer-object)

(deftype real-object ()
  'clautolisp.autolisp-reader.internal::real-object)

(deftype cons-object ()
  'clautolisp.autolisp-reader.internal::cons-object)

(deftype quote-object ()
  'clautolisp.autolisp-reader.internal::quote-object)

(deftype concrete-list-object ()
  'clautolisp.autolisp-reader.internal::concrete-list-object)

(deftype read-result ()
  'clautolisp.autolisp-reader.internal::read-result)

(deftype autolisp-dialect ()
  'clautolisp.autolisp-reader.internal::autolisp-dialect)

(defun make-reader-options (&rest args)
  (apply #'clautolisp.autolisp-reader.internal:make-reader-options args))

;;; --- Dialect descriptor (Phase 6) -----------------------------------
(defun make-autolisp-dialect (&rest args)
  (apply #'clautolisp.autolisp-reader.internal:make-autolisp-dialect args))

(defun autolisp-dialect-name (dialect)
  (clautolisp.autolisp-reader.internal::autolisp-dialect-name dialect))

(defun autolisp-dialect-product (dialect)
  (clautolisp.autolisp-reader.internal::autolisp-dialect-product dialect))

(defun autolisp-dialect-platform (dialect)
  (clautolisp.autolisp-reader.internal::autolisp-dialect-platform dialect))

(defun autolisp-dialect-version (dialect)
  (clautolisp.autolisp-reader.internal::autolisp-dialect-version dialect))

(defun autolisp-dialect-token-mode (dialect)
  (clautolisp.autolisp-reader.internal::autolisp-dialect-token-mode dialect))

(defun autolisp-dialect-extended-string-escapes-p (dialect)
  (clautolisp.autolisp-reader.internal::autolisp-dialect-extended-string-escapes-p dialect))

(defun autolisp-dialect-warn-on-integer-overflow-p (dialect)
  (clautolisp.autolisp-reader.internal::autolisp-dialect-warn-on-integer-overflow-p dialect))

(defun autolisp-dialect-canonical-case (dialect)
  (clautolisp.autolisp-reader.internal::autolisp-dialect-canonical-case dialect))

(defun autolisp-dialect-hex-float-atof-p (dialect)
  (clautolisp.autolisp-reader.internal::autolisp-dialect-hex-float-atof-p dialect))

(defun autolisp-dialect-open-ccs-mode-p (dialect)
  (clautolisp.autolisp-reader.internal::autolisp-dialect-open-ccs-mode-p dialect))

(defun autolisp-dialect-unbound-variable-mode (dialect)
  (clautolisp.autolisp-reader.internal::autolisp-dialect-unbound-variable-mode dialect))

(defun autolisp-dialect-portability-warning-mode (dialect)
  (clautolisp.autolisp-reader.internal::autolisp-dialect-portability-warning-mode dialect))

(defun autolisp-dialect-default-source-encoding (dialect)
  (clautolisp.autolisp-reader.internal::autolisp-dialect-default-source-encoding dialect))

(defun autolisp-dialect-default-file-encoding (dialect)
  (clautolisp.autolisp-reader.internal::autolisp-dialect-default-file-encoding dialect))

(defun autolisp-infinity (&optional negativep)
  "The double-float infinity, negative when NEGATIVEP: what an overflowing real
is on the products (inf.0 / -inf.0)."
  (clautolisp.autolisp-reader.internal:autolisp-infinity negativep))

(defun autolisp-infinity-p (object)
  "True when OBJECT is a double-float infinity."
  (clautolisp.autolisp-reader.internal:autolisp-infinity-p object))

(defun autolisp-nan (&optional positivep)
  "The quiet double-float NaN, negative unless POSITIVEP: what inf - inf is on
the products (-nan(ind).0 on Windows)."
  (clautolisp.autolisp-reader.internal:autolisp-nan positivep))

(defun autolisp-nan-p (object)
  "True when OBJECT is a double-float NaN."
  (clautolisp.autolisp-reader.internal:autolisp-nan-p object))

(defun autolisp-nan-negative-p (object)
  "True when the NaN OBJECT has its sign bit set."
  (clautolisp.autolisp-reader.internal:autolisp-nan-negative-p object))

(defun find-autolisp-dialect (name)
  (clautolisp.autolisp-reader.internal::find-autolisp-dialect name))

(defun autolisp-dialect-template-name (dialect-or-name)
  "The name behaviour should dispatch on: any spelling of a vendor product
-- :bricscad-mac, :bricscad-linux, :bricscad-v25, :autocad-mac,
:autocad-2022 ... -- folds onto that product's template keyword
(:bricscad-v26 / :autocad-2026); every other dialect keeps its own name.
DIALECT-OR-NAME is a descriptor, a keyword or a string. Dispatching on
AUTOLISP-DIALECT-NAME with EQ missed every derived spelling, so
--dialect bricscad-mac behaved like AutoCAD for sysvars, SECURELOAD and
the dialect warnings (2026-10-03)."
  (let* ((dialect (if (or (keywordp dialect-or-name) (stringp dialect-or-name))
                      (ignore-errors (find-autolisp-dialect dialect-or-name))
                      dialect-or-name))
         (product (and dialect (autolisp-dialect-product dialect))))
    (case product
      (:bricscad :bricscad-v26)
      (:autocad  :autocad-2026)
      (t (cond (dialect (autolisp-dialect-name dialect))
               ((stringp dialect-or-name)
                (intern (string-upcase dialect-or-name) "KEYWORD"))
               (t dialect-or-name))))))

(defun autolisp-dialect-names ()
  "Ordered list of selectable dialect-name strings (strict first, lax
last); drives --list-dialects and validates --dialect."
  (clautolisp.autolisp-reader.internal::autolisp-dialect-names))

(defun dialect-feature (feature product platform version)
  "Look up FEATURE in the incremental feature/version matrix for
PRODUCT/PLATFORM/VERSION; returns (values VALUE FOUNDP)."
  (clautolisp.autolisp-reader.internal::dialect-feature
   feature product platform version))

(defun autolisp-dialect-integer-bits (dialect)
  (clautolisp.autolisp-reader.internal::autolisp-dialect-integer-bits dialect))

(defun reader-options-integer-bits (options)
  (clautolisp.autolisp-reader.internal::reader-options-integer-bits options))

(defun install-reader-integer-bits-resolver (function)
  "Make FUNCTION (no argument -> 32 or 64) the integer width of every read
whose options leave INTEGER-BITS unset. NIL restores the 32-bit default."
  (setf clautolisp.autolisp-reader.internal::*integer-bits-resolver* function))

(defun install-reader-dialect-resolver (function)
  "Make FUNCTION (no argument -> the active AUTOLISP-DIALECT, or NIL) the
dialect whose product's string-literal reading every read follows (the
NUL and bare-\\u escape rows of the feature matrix). NIL restores
clautolisp's own reading."
  (setf clautolisp.autolisp-reader.internal::*dialect-resolver* function))

(defun dialect-feature-for (dialect feature)
  "DIALECT-FEATURE keyed off a DIALECT descriptor's facets."
  (clautolisp.autolisp-reader.internal::dialect-feature-for dialect feature))

(defun reader-options-from-dialect (dialect &rest args)
  (apply #'clautolisp.autolisp-reader.internal::reader-options-from-dialect
         dialect args))

(defun autolisp-dialect-strict ()
  (symbol-value 'clautolisp.autolisp-reader.internal::*autolisp-dialect-strict*))

(defun autolisp-dialect-autocad-2026 ()
  (symbol-value 'clautolisp.autolisp-reader.internal::*autolisp-dialect-autocad-2026*))

(defun autolisp-dialect-bricscad-v26 ()
  (symbol-value 'clautolisp.autolisp-reader.internal::*autolisp-dialect-bricscad-v26*))

(defun autolisp-dialect-bricscad-v27 ()
  (symbol-value 'clautolisp.autolisp-reader.internal::*autolisp-dialect-bricscad-v27*))

(defun autolisp-dialect-clautolisp ()
  (symbol-value 'clautolisp.autolisp-reader.internal::*autolisp-dialect-clautolisp*))

(defun autolisp-dialect-lax ()
  (symbol-value 'clautolisp.autolisp-reader.internal::*autolisp-dialect-lax*))

(defun reader-options-token-mode (options)
  (clautolisp.autolisp-reader.internal::reader-options-token-mode options))

(defun reader-options-retain-comments-p (options)
  (clautolisp.autolisp-reader.internal::reader-options-retain-comments-p options))

(defun reader-options-recover-malformed-p (options)
  (clautolisp.autolisp-reader.internal::reader-options-recover-malformed-p options))

(defun reader-options-warn-on-integer-overflow-p (options)
  (clautolisp.autolisp-reader.internal::reader-options-warn-on-integer-overflow-p options))

(defun reader-options-extended-string-escapes-p (options)
  (clautolisp.autolisp-reader.internal::reader-options-extended-string-escapes-p options))

(defun reader-options-canonical-case (options)
  (clautolisp.autolisp-reader.internal::reader-options-canonical-case options))

(defun reader-options-source-name (options)
  (clautolisp.autolisp-reader.internal::reader-options-source-name options))

(defun source-span-source-name (span)
  (clautolisp.autolisp-reader.internal::source-span-source-name span))

(defun source-span-start-line (span)
  (clautolisp.autolisp-reader.internal::source-span-start-line span))

(defun source-span-start-column (span)
  (clautolisp.autolisp-reader.internal::source-span-start-column span))

(defun source-span-end-line (span)
  (clautolisp.autolisp-reader.internal::source-span-end-line span))

(defun source-span-end-column (span)
  (clautolisp.autolisp-reader.internal::source-span-end-column span))

(defun diagnostic-severity (diagnostic)
  (clautolisp.autolisp-reader.internal::diagnostic-severity diagnostic))

(defun diagnostic-code (diagnostic)
  (clautolisp.autolisp-reader.internal::diagnostic-code diagnostic))

(defun diagnostic-message (diagnostic)
  (clautolisp.autolisp-reader.internal::diagnostic-message diagnostic))

(defun diagnostic-span (diagnostic)
  (clautolisp.autolisp-reader.internal::diagnostic-span diagnostic))

(defun token-kind (token)
  (clautolisp.autolisp-reader.internal::token-kind token))

(defun token-lexeme (token)
  (clautolisp.autolisp-reader.internal::token-lexeme token))

(defun token-value (token)
  (clautolisp.autolisp-reader.internal::token-value token))

(defun token-span (token)
  (clautolisp.autolisp-reader.internal::token-span token))

(defun token-acceptance-mode (token)
  (clautolisp.autolisp-reader.internal::token-acceptance-mode token))

(defun token-overflowed-integer-p (token)
  (clautolisp.autolisp-reader.internal::token-overflowed-integer-p token))

(defun comment-object-text (object)
  (clautolisp.autolisp-reader.internal::comment-object-text object))

(defun comment-object-span (object)
  (clautolisp.autolisp-reader.internal::comment-object-span object))

(defun comment-object-kind (object)
  (clautolisp.autolisp-reader.internal::comment-object-kind object))

(defun dot-object-lexeme (object)
  (clautolisp.autolisp-reader.internal::dot-object-lexeme object))

(defun dot-object-span (object)
  (clautolisp.autolisp-reader.internal::dot-object-span object))

(defun symbol-object-original-name (object)
  (clautolisp.autolisp-reader.internal::symbol-object-original-name object))

(defun symbol-object-canonical-name (object)
  (clautolisp.autolisp-reader.internal::symbol-object-canonical-name object))

(defun symbol-object-span (object)
  (clautolisp.autolisp-reader.internal::symbol-object-span object))

(defun symbol-object-acceptance-mode (object)
  (clautolisp.autolisp-reader.internal::symbol-object-acceptance-mode object))

(defun string-object-value (object)
  (clautolisp.autolisp-reader.internal::string-object-value object))

(defun string-object-lexeme (object)
  (clautolisp.autolisp-reader.internal::string-object-lexeme object))

(defun string-object-span (object)
  (clautolisp.autolisp-reader.internal::string-object-span object))

(defun string-object-acceptance-mode (object)
  (clautolisp.autolisp-reader.internal::string-object-acceptance-mode object))

(defun integer-object-value (object)
  (clautolisp.autolisp-reader.internal::integer-object-value object))

(defun integer-object-lexeme (object)
  (clautolisp.autolisp-reader.internal::integer-object-lexeme object))

(defun integer-object-span (object)
  (clautolisp.autolisp-reader.internal::integer-object-span object))

(defun integer-object-acceptance-mode (object)
  (clautolisp.autolisp-reader.internal::integer-object-acceptance-mode object))

(defun real-object-value (object)
  (clautolisp.autolisp-reader.internal::real-object-value object))

(defun real-object-lexeme (object)
  (clautolisp.autolisp-reader.internal::real-object-lexeme object))

(defun real-object-span (object)
  (clautolisp.autolisp-reader.internal::real-object-span object))

(defun real-object-acceptance-mode (object)
  (clautolisp.autolisp-reader.internal::real-object-acceptance-mode object))

(defun real-object-overflowed-integer-p (object)
  (clautolisp.autolisp-reader.internal::real-object-overflowed-integer-p object))

(defun cons-object-elements (object)
  (clautolisp.autolisp-reader.internal::cons-object-elements object))

(defun cons-object-tail (object)
  (clautolisp.autolisp-reader.internal::cons-object-tail object))

(defun cons-object-dotted-p (object)
  (clautolisp.autolisp-reader.internal::cons-object-dotted-p object))

(defun cons-object-span (object)
  (clautolisp.autolisp-reader.internal::cons-object-span object))

(defun cons-object-preceding-doc (object)
  (clautolisp.autolisp-reader.internal::cons-object-preceding-doc object))

(defun quote-object-object (object)
  (clautolisp.autolisp-reader.internal::quote-object-object object))

(defun quote-object-span (object)
  (clautolisp.autolisp-reader.internal::quote-object-span object))

(defun concrete-list-object-items (object)
  (clautolisp.autolisp-reader.internal::concrete-list-object-items object))

(defun concrete-list-object-span (object)
  (clautolisp.autolisp-reader.internal::concrete-list-object-span object))

(defun read-result-objects (result)
  (clautolisp.autolisp-reader.internal::read-result-objects result))

(defun read-result-diagnostics (result)
  (clautolisp.autolisp-reader.internal::read-result-diagnostics result))

(defun tokenize-string (text &key options (token-mode :strict) retain-comments-p
                               warn-on-integer-overflow-p
                               extended-string-escapes-p lone-cr-in-string
                               source-name)
  (let* ((effective-options
           (apply #'clautolisp.autolisp-reader.internal::ensure-reader-options
            options
            :token-mode token-mode
            :retain-comments-p retain-comments-p
            :warn-on-integer-overflow-p warn-on-integer-overflow-p
            :extended-string-escapes-p extended-string-escapes-p
            :source-name source-name
            (and lone-cr-in-string (list :lone-cr-in-string lone-cr-in-string))))
         (normalized
           (clautolisp.autolisp-reader.internal:normalize-line-endings text)))
    (clautolisp.autolisp-reader.internal::tokenize-normalized-text
     normalized effective-options)))

(defun tokenize-stream (stream &key options (token-mode :strict) retain-comments-p
                                 warn-on-integer-overflow-p
                                 extended-string-escapes-p lone-cr-in-string
                                 source-name)
  (tokenize-string
   (clautolisp.autolisp-reader.internal:decode-and-normalize-stream stream)
   :options options
   :token-mode token-mode
   :retain-comments-p retain-comments-p
   :warn-on-integer-overflow-p warn-on-integer-overflow-p
   :extended-string-escapes-p extended-string-escapes-p
   :lone-cr-in-string lone-cr-in-string
   :source-name source-name))

(defun tokenize-file (path &key options (token-mode :strict) retain-comments-p
                               warn-on-integer-overflow-p source-name
                               extended-string-escapes-p lone-cr-in-string
                               external-format)
  (tokenize-string
   (if external-format
       (clautolisp.autolisp-reader.internal:decode-and-normalize-file
        path :external-format external-format)
       (clautolisp.autolisp-reader.internal:decode-and-normalize-file path))
   :options options
   :token-mode token-mode
   :retain-comments-p retain-comments-p
   :warn-on-integer-overflow-p warn-on-integer-overflow-p
   :extended-string-escapes-p extended-string-escapes-p
   :lone-cr-in-string lone-cr-in-string
   :source-name (or source-name (namestring path))))

(defun read-forms-from-string (text &key options (token-mode :strict)
                                    warn-on-integer-overflow-p
                                    extended-string-escapes-p lone-cr-in-string
                                    source-name)
  (let ((effective-options
          (apply #'clautolisp.autolisp-reader.internal::ensure-reader-options
           options
           :token-mode token-mode
           :retain-comments-p nil
           :warn-on-integer-overflow-p warn-on-integer-overflow-p
           :extended-string-escapes-p extended-string-escapes-p
           :source-name source-name
            (and lone-cr-in-string (list :lone-cr-in-string lone-cr-in-string)))))
    (clautolisp.autolisp-reader.internal::parse-normalized-text
     (clautolisp.autolisp-reader.internal:normalize-line-endings text)
     effective-options
     #'clautolisp.autolisp-reader.internal:parse-form-tokens)))

(defun read-forms-from-stream (stream &key options (token-mode :strict)
                                      warn-on-integer-overflow-p
                                      extended-string-escapes-p lone-cr-in-string
                                      source-name)
  (read-forms-from-string
   (clautolisp.autolisp-reader.internal:decode-and-normalize-stream stream)
   :options options
   :token-mode token-mode
   :warn-on-integer-overflow-p warn-on-integer-overflow-p
   :extended-string-escapes-p extended-string-escapes-p
   :lone-cr-in-string lone-cr-in-string
   :source-name source-name))

(defun read-forms-from-file (path &key options (token-mode :strict)
                                       warn-on-integer-overflow-p source-name
                                       extended-string-escapes-p lone-cr-in-string
                                       external-format
                                       source-policy
                                       input-replacement)
  (read-forms-from-string
   ;; SOURCE-POLICY is AutoCAD's own decoding rule (LISPSYS 0 / 1-2): see
   ;; DECODE-AUTOCAD-SOURCE-OCTETS. INPUT-REPLACEMENT is -Ereplacement-in.
   (clautolisp.autolisp-reader.internal:decode-and-normalize-file
    path :source-policy source-policy
         :external-format (and (null source-policy) external-format)
         :input-replacement input-replacement)
   :options options
   :token-mode token-mode
   :warn-on-integer-overflow-p warn-on-integer-overflow-p
   :extended-string-escapes-p extended-string-escapes-p
   :lone-cr-in-string lone-cr-in-string
   :source-name (or source-name (namestring path))))

(defun read-concrete-from-string (text &key options (token-mode :strict)
                                       warn-on-integer-overflow-p
                                       extended-string-escapes-p lone-cr-in-string
                                       source-name)
  (let ((effective-options
          (apply #'clautolisp.autolisp-reader.internal::ensure-reader-options
           options
           :token-mode token-mode
           :retain-comments-p t
           :warn-on-integer-overflow-p warn-on-integer-overflow-p
           :extended-string-escapes-p extended-string-escapes-p
           :source-name source-name
            (and lone-cr-in-string (list :lone-cr-in-string lone-cr-in-string)))))
    (clautolisp.autolisp-reader.internal::parse-normalized-text
     (clautolisp.autolisp-reader.internal:normalize-line-endings text)
     effective-options
     #'clautolisp.autolisp-reader.internal:parse-concrete-tokens)))

(defun read-concrete-from-stream (stream &key options (token-mode :strict)
                                         warn-on-integer-overflow-p
                                         extended-string-escapes-p lone-cr-in-string
                                         source-name)
  (read-concrete-from-string
   (clautolisp.autolisp-reader.internal:decode-and-normalize-stream stream)
   :options options
   :token-mode token-mode
   :warn-on-integer-overflow-p warn-on-integer-overflow-p
   :extended-string-escapes-p extended-string-escapes-p
   :lone-cr-in-string lone-cr-in-string
   :source-name source-name))

(defun read-concrete-from-file (path &key options (token-mode :strict)
                                          warn-on-integer-overflow-p source-name
                                          extended-string-escapes-p lone-cr-in-string
                                          external-format)
  (read-concrete-from-string
   (if external-format
       (clautolisp.autolisp-reader.internal:decode-and-normalize-file
        path :external-format external-format)
       (clautolisp.autolisp-reader.internal:decode-and-normalize-file path))
   :options options
   :token-mode token-mode
   :warn-on-integer-overflow-p warn-on-integer-overflow-p
   :extended-string-escapes-p extended-string-escapes-p
   :lone-cr-in-string lone-cr-in-string
   :source-name (or source-name (namestring path))))

;;; --- Host-independent external formats -------------------------------
;;;
;;; Thin re-exports of the codec in external-format.lisp. Every caller in
;;; the tree that needs to open a file under a named encoding, or to ask
;;; whether a named encoding is usable at all, goes through these rather
;;; than through the host CL's registry directly — see the commentary at
;;; the head of external-format.lisp for why the two answers differ.

(defun open-with-external-format (path &rest open-args
                                  &key direction external-format
                                  &allow-other-keys)
  (declare (ignore direction external-format))
  (apply #'clautolisp.autolisp-reader.internal:open-with-external-format
         path open-args))

(defun external-format-available-p (external-format)
  (clautolisp.autolisp-reader.internal:external-format-available-p
   external-format))

(defun external-format-base (external-format)
  (clautolisp.autolisp-reader.internal:external-format-base external-format))

(defun host-external-format-supported-p (external-format)
  (clautolisp.autolisp-reader.internal:host-external-format-supported-p
   external-format))

(deftype unencodable-character-error ()
  'clautolisp.autolisp-reader.internal:unencodable-character-error)

(defun character-encodable-p (character external-format)
  (clautolisp.autolisp-reader.internal:character-encodable-p
   character external-format))

(defun string-encodable-p (string external-format)
  (clautolisp.autolisp-reader.internal:string-encodable-p
   string external-format))

(defun encoding-replacement-text (character external-format policy)
  (clautolisp.autolisp-reader.internal:encoding-replacement-text
   character external-format policy))
