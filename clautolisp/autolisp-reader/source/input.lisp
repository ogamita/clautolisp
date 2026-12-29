(in-package #:clautolisp.autolisp-reader.internal)

(defun normalize-line-endings (text)
  "TEXT with every CR LF turned into one LF. A LONE CR is left in place:
it is a line break for the tokenizer, except inside a string literal,
where what it becomes depends on the engine being imitated
 (READER-OPTIONS-LONE-CR-IN-STRING), so it cannot be decided here."
  (with-output-to-string (out)
    (loop
      with length = (length text)
      for index from 0 below length
      for ch = (char text index)
      do (cond
           ((and (char= ch #\Return)
                 (< (1+ index) length)
                 (char= (char text (1+ index)) #\Newline))
            (write-char #\Newline out)
            (incf index))
           (t
            (write-char ch out))))))

(define-condition clautolisp.autolisp-reader:lone-cr-in-string-literal (condition)
  ((source-name :initarg :source-name :initform nil
                :reader clautolisp.autolisp-reader:lone-cr-in-string-literal-source-name)
   (line :initarg :line
         :reader clautolisp.autolisp-reader:lone-cr-in-string-literal-line)
   (column :initarg :column
           :reader clautolisp.autolisp-reader:lone-cr-in-string-literal-column))
  (:documentation
   "SIGNALled (not warned: unhandled, it is silent) by the tokenizer for
each lone CR met inside a string literal, so that a caller that knows the
dialect -- the runtime's LOAD -- can issue the portability warning: the
engines disagree on what it becomes."))

(define-condition clautolisp.autolisp-reader:unicode-escape-in-string-literal (condition)
  ((source-name :initarg :source-name :initform nil
                :reader clautolisp.autolisp-reader:unicode-escape-in-string-literal-source-name)
   (line :initarg :line
         :reader clautolisp.autolisp-reader:unicode-escape-in-string-literal-line)
   (escape :initarg :escape
           :reader clautolisp.autolisp-reader:unicode-escape-in-string-literal-escape))
  (:documentation
   "SIGNALled (unhandled, it is silent) by the tokenizer for each \\U met in a
string literal: AutoCAD and BricsCAD make different strings of it. ESCAPE is
\\U+XXXX, or the backslash and the letter alone."))

(define-condition clautolisp.autolisp-reader:source-decoding-error (error)
  ((pathname :initarg :pathname
             :reader clautolisp.autolisp-reader:source-decoding-error-pathname)
   (encoding :initarg :encoding :initform nil
             :reader clautolisp.autolisp-reader:source-decoding-error-encoding)
   (offset :initarg :offset :initform nil
           :reader clautolisp.autolisp-reader:source-decoding-error-offset))
  (:report (lambda (condition stream)
             (format stream "~A: bytes that are not valid in ~:[the source encoding~;~:*~(~A~)~]~@[ (first at byte offset ~D)~]"
                     (clautolisp.autolisp-reader:source-decoding-error-pathname condition)
                     (clautolisp.autolisp-reader:source-decoding-error-encoding condition)
                     (clautolisp.autolisp-reader:source-decoding-error-offset condition))))
  (:documentation
   "A source file whose bytes are not valid in its encoding, detected after the
host decoded it leniently. CCL's file streams replace an invalid byte sequence
by U+FFFD instead of signalling, where SBCL's signal a STREAM-DECODING-ERROR;
this condition makes the two hosts agree (the class name ends in
DECODING-ERROR, so the engine maps it to EX_DATAERR like the host's own)."))

(define-condition clautolisp.autolisp-reader:input-bytes-replaced (condition)
  ((pathname :initarg :pathname
             :reader clautolisp.autolisp-reader:input-bytes-replaced-pathname)
   (count :initarg :count
          :reader clautolisp.autolisp-reader:input-bytes-replaced-count)
   (external-format :initarg :external-format
                    :reader clautolisp.autolisp-reader:input-bytes-replaced-external-format)
   (replacement :initarg :replacement
                :reader clautolisp.autolisp-reader:input-bytes-replaced-replacement))
  (:documentation
   "SIGNALled (unhandled, it is silent) when a read under an input replacement
policy (-Ereplacement-in) replaced COUNT bytes of PATHNAME that EXTERNAL-FORMAT
cannot decode, so that the runtime, which knows the dialect, can issue the
`[encoding-replacement-in]' notice."))

(defun %signal-input-bytes-replaced (path count external-format replacement)
  (when (plusp count)
    (signal 'clautolisp.autolisp-reader:input-bytes-replaced
            :pathname path :count count
            :external-format (or (external-format-base external-format) external-format)
            :replacement replacement)))

(defun %octets-contain-utf-8-replacement-p (octets)
  "True when OCTETS hold the UTF-8 encoding of U+FFFD (EF BF BD) literally."
  (loop for i from 0 below (- (length octets) 2)
        thereis (and (= (aref octets i) #xEF)
                     (= (aref octets (1+ i)) #xBF)
                     (= (aref octets (+ i 2)) #xBD))))

(defun %external-format-name (external-format)
  "The name (a keyword) of EXTERNAL-FORMAT, or NIL for the host default."
  (let ((base (if (consp external-format) (first external-format) external-format)))
    (and base (symbolp base) base)))

(defun %first-invalid-octet-offset (path external-format)
  "The byte offset of the first byte of PATH that EXTERNAL-FORMAT cannot
decode, when it can be computed (UTF-8, the host default here), else NIL."
  (let ((name (%external-format-name external-format))
        (octets (ignore-errors (%read-file-octets path))))
    (when (and octets
               (or (null name) (member (string name) '("UTF-8" "UTF8") :test #'string-equal)))
      (let ((end (utf-8-valid-prefix-length octets)))
        (and (< end (length octets)) end)))))

(defun %signal-source-decoding-error (path external-format)
  (error 'clautolisp.autolisp-reader:source-decoding-error
         :pathname path
         :encoding (or (%external-format-name external-format) :utf-8)
         :offset (%first-invalid-octet-offset path external-format)))

(defun %check-lenient-decoding (path text &optional external-format)
  "Signal SOURCE-DECODING-ERROR when the host decoded PATH into TEXT by
replacing invalid bytes with U+FFFD -- a U+FFFD the file does not literally
contain (CCL; see SOURCE-DECODING-ERROR). Returns TEXT."
  (when (and (find (code-char #xFFFD) text)
             (not (%octets-contain-utf-8-replacement-p (%read-file-octets path))))
    (%signal-source-decoding-error path external-format))
  text)

(defun %host-decoding-error-p (condition)
  "True when CONDITION is a host or library character DECODING error (SBCL's
SB-INT:STREAM-DECODING-ERROR, babel's CHARACTER-DECODING-ERROR, ...),
recognised by class name as the CLI does."
  (some (lambda (class)
          (search "DECODING-ERROR" (symbol-name (class-name class))))
        (ignore-errors
         (let ((class (class-of condition)))
           #+sbcl (sb-mop:class-precedence-list class)
           #+ccl (ccl:class-precedence-list class)
           #+ecl (clos:class-precedence-list class)
           #-(or sbcl ccl ecl) (list class)))))

(defun %strip-leading-bom-character (text)
  "TEXT without a leading U+FEFF: a UTF-8 file's byte-order mark is not
part of the source (BricsCAD's UTF-8-BOM files; encoding-utf-8-bom-name)."
  (if (and (plusp (length text)) (char= (char text 0) (code-char #xFEFF)))
      (subseq text 1)
      text))

;;; --- protected (encrypted) Lisp ---------------------------------------
;;; AutoCAD's PROTECT.EXE and BricsCAD's BWF encryption write a text magic
;;; line then encrypted bytes; neither engine-independent tool can read
;;; them, and decoding them as source text only gave an encoding error
;;; (protected-lisp-load-diagnostic).

(define-condition clautolisp.autolisp-reader:protected-lisp-source (error)
  ((pathname :initarg :pathname
             :reader clautolisp.autolisp-reader:protected-lisp-source-pathname)
   (kind :initarg :kind
         :reader clautolisp.autolisp-reader:protected-lisp-source-kind))
  (:report (lambda (condition stream)
             (format stream "~A is a protected (encrypted) Lisp file (~A); clautolisp cannot load it"
                     (clautolisp.autolisp-reader:protected-lisp-source-pathname condition)
                     (clautolisp.autolisp-reader:protected-lisp-source-kind condition))))
  (:documentation
   "PATH starts with a known protected-Lisp header: its body is encrypted,
not AutoLISP source."))

(defparameter *protected-lisp-magics*
  '("AutoCAD PROTECTED LISP" "BWF PROTECTED LISP")
  "The headers that open a protected (encrypted) Lisp file.")

(defun protected-lisp-file-kind (path)
  "The protected-Lisp header PATH starts with, or NIL."
  (let ((head (ignore-errors
               (with-open-file (in path :element-type '(unsigned-byte 8))
                 (let ((octets (make-array 32 :element-type '(unsigned-byte 8))))
                   (subseq octets 0 (read-sequence octets in)))))))
    (when head
      (let ((text (map 'string #'code-char head)))
        (find-if (lambda (magic)
                   (and (<= (length magic) (length text))
                        (string= magic text :end2 (length magic))))
                 *protected-lisp-magics*)))))

(defun decode-and-normalize-stream (stream)
  (normalize-line-endings
   (with-output-to-string (out)
     (loop for ch = (read-char stream nil nil)
           while ch
           do (write-char ch out)))))

(defun %read-file-octets (path)
  (with-open-file (in path :element-type '(unsigned-byte 8))
    (let ((octets (make-array (file-length in) :element-type '(unsigned-byte 8))))
      (subseq octets 0 (read-sequence octets in)))))

(defun %strip-utf-8-bom (octets)
  (if (and (>= (length octets) 3)
           (= (aref octets 0) #xEF) (= (aref octets 1) #xBB) (= (aref octets 2) #xBF))
      (subseq octets 3)
      octets))

(defun decode-autocad-source-octets (octets policy)
  "OCTETS of a source file decoded as AutoCAD 2022's native LOAD does
(encoding-situations-cli-options experiment E1, job 16931781178):
POLICY :ANSI (LISPSYS 0) -- windows-1252, a leading UTF-8 BOM SKIPPED and
otherwise ignored (the UTF-8 bytes after it still read as windows-1252);
POLICY :UNICODE (LISPSYS 1 / 2) -- UTF-8, BOM or not, and a file that is
not valid UTF-8 read as windows-1252 instead (a fallback, not an error).
POLICY (:UTF-8-OR ENCODING) -- the BricsCAD rule: UTF-8 when the file has a
BOM or is well-formed UTF-8, else ENCODING, the product's SYSCODEPAGE
(MacRoman on macOS, windows-1252 on Windows), which is how BricsCAD loads
its own vle-extension.lsp (bricscad-macos-source-encoding-macroman)."
  (when (consp policy)
    (destructuring-bind (kind fallback) policy
      (assert (eq kind :utf-8-or))
      (let ((body (%strip-utf-8-bom octets)))
        (return-from decode-autocad-source-octets
          (if (or (not (eq body octets))
                  (= (utf-8-valid-prefix-length body) (length body)))
              (babel:octets-to-string body :encoding :utf-8 :errorp nil)
              (or (decode-octets-with-replacement body fallback (code-char #xFFFD))
                  (babel:octets-to-string body :encoding :cp1252 :errorp nil)))))))
  (let ((body (%strip-utf-8-bom octets)))
    (ecase policy
      (:ansi (babel:octets-to-string body :encoding :cp1252 :errorp nil))
      (:unicode
       (handler-case (babel:octets-to-string body :encoding :utf-8 :errorp t)
         (babel-encodings:character-decoding-error ()
           (babel:octets-to-string body :encoding :cp1252 :errorp nil)))))))

;;; --- OPEN under the AutoCAD dialects (autocad-open-encoding-lispsys) ------
;;; Measured on AutoCAD 2022 (E1, job 16980926802): at LISPSYS 1 / 2 a
;;; default (open f "r") reads a windows-1252, a UTF-8 and a UTF-8+BOM file
;;; alike (the BOM is not returned); (open f "r" "utf8") returns the BOM as
;;; U+FEFF and stops -- end of data -- at the first byte that is not UTF-8.

(defun utf-8-valid-prefix-length (octets)
  "The length of the longest prefix of OCTETS that is well-formed UTF-8
(RFC 3629: no overlong forms, no surrogates, nothing above U+10FFFF). A
sequence cut short by the end of OCTETS is not part of the prefix."
  (let ((length (length octets))
        (i 0))
    (flet ((continuation-p (k &optional (low #x80) (high #xBF))
             (and (< k length) (<= low (aref octets k) high))))
      (loop
        (when (>= i length) (return i))
        (let ((b (aref octets i)))
          (cond
            ((< b #x80) (incf i))
            ((<= #xC2 b #xDF)
             (if (continuation-p (+ i 1)) (incf i 2) (return i)))
            ((<= #xE0 b #xEF)
             (if (and (continuation-p (+ i 1)
                                      (if (= b #xE0) #xA0 #x80)
                                      (if (= b #xED) #x9F #xBF))
                      (continuation-p (+ i 2)))
                 (incf i 3)
                 (return i)))
            ((<= #xF0 b #xF4)
             (if (and (continuation-p (+ i 1)
                                      (if (= b #xF0) #x90 #x80)
                                      (if (= b #xF4) #x8F #xBF))
                      (continuation-p (+ i 2))
                      (continuation-p (+ i 3)))
                 (incf i 4)
                 (return i)))
            (t (return i))))))))

(defun autocad-open-read-encoding (path)
  "How AutoCAD 2022 at LISPSYS 1 / 2 decodes PATH for a default (open f
\"r\"): (values EXTERNAL-FORMAT SKIP-BOM-P). A UTF-8 BOM -> :UTF-8, the BOM
skipped; well-formed UTF-8 -> :UTF-8; anything else -> :CP1252 (the same
rule as its LOAD, DECODE-AUTOCAD-SOURCE-OCTETS :UNICODE). An unreadable
PATH -> :UTF-8 (the open that follows reports the failure)."
  (let ((octets (ignore-errors (%read-file-octets path))))
    (cond
      ((null octets) (values :utf-8 nil))
      ((and (>= (length octets) 3)
            (= (aref octets 0) #xEF) (= (aref octets 1) #xBB) (= (aref octets 2) #xBF))
       (values :utf-8 t))
      ((= (utf-8-valid-prefix-length octets) (length octets))
       (values :utf-8 nil))
      (t (values :cp1252 nil)))))

(defun autocad-strict-utf-8-text (path)
  "For AutoCAD's (open f \"r\" \"utf8\"): NIL when PATH is well-formed
UTF-8 (or unreadable) -- a plain :UTF-8 stream then does what AutoCAD does,
U+FEFF included -- else the text of its well-formed prefix, where AutoCAD's
reading stops."
  (let ((octets (ignore-errors (%read-file-octets path))))
    (when octets
      (let ((end (utf-8-valid-prefix-length octets)))
        (when (< end (length octets))
          (babel:octets-to-string octets :end end :encoding :utf-8))))))

(define-condition clautolisp.autolisp-reader:source-is-a-directory (file-error)
  ()
  (:report (lambda (condition stream)
             (format stream "~A is a directory, not a source file"
                     (file-error-pathname condition))))
  (:documentation
   "PATH names a directory. Signalled before opening it: SBCL on Linux opens
a directory without complaint and only fails on the first read, with a
STREAM-ERROR rather than a FILE-ERROR, so a -l DIRECTORY exited EX_IOERR (74)
there instead of EX_NOINPUT (66) (exit-status-directory-load-file-is-noinput,
added by clautolisp 2.2.224)."))

(defun %utf-16-bom-encoding (path)
  "The UTF-16 encoding PATH's byte-order mark names -- :UTF-16LE for FF FE,
:UTF-16BE for FE FF -- or NIL."
  (ignore-errors
   (with-open-file (in path :element-type '(unsigned-byte 8))
     (let ((a (read-byte in nil)) (b (read-byte in nil)))
       (cond ((and (eql a #xFF) (eql b #xFE)) :utf-16le)
             ((and (eql a #xFE) (eql b #xFF)) :utf-16be))))))

(defun decode-and-normalize-file (path &key external-format source-policy
                                            input-replacement)
  "The text of the source file PATH, line endings normalised. A UTF-16
byte-order mark decides the encoding; else SOURCE-POLICY (:ANSI / :UNICODE)
decodes it as AutoCAD does; else EXTERNAL-FORMAT, or the host's default.
INPUT-REPLACEMENT (a character, or :LOW-BYTE; NIL to signal) reads the bytes
the encoding cannot decode as that instead of signalling (-Ereplacement-in),
and signals INPUT-BYTES-REPLACED when it did; it yields to SOURCE-POLICY,
which never signals."
  (when (ignore-errors (uiop:directory-exists-p path))
    (error 'clautolisp.autolisp-reader:source-is-a-directory :pathname path))
  (let ((kind (protected-lisp-file-kind path)))
    (when kind
      (error 'clautolisp.autolisp-reader:protected-lisp-source
             :pathname path :kind kind)))
  ;; A UTF-16 source with its byte-order mark loads on AutoCAD 2022 and
  ;; BricsCAD alike, whatever the default encoding (sunset campaign B6,
  ;; probe-load-encoding.lsp, 2026-11-17: BricsCAD's ",ccs=UTF-16LE" file
  ;; read back as written); it failed here with the host Lisp's decoding
  ;; error. The mark decides; the decoded text drops it.
  (let ((utf-16 (%utf-16-bom-encoding path)))
    (when utf-16
      (return-from decode-and-normalize-file
        (normalize-line-endings
         (if input-replacement
             (multiple-value-bind (text count)
                 (decode-octets-with-replacement (subseq (%read-file-octets path) 2)
                                                 utf-16 input-replacement)
               (%signal-input-bytes-replaced path count utf-16 input-replacement)
               text)
             (babel:octets-to-string (%read-file-octets path) :start 2 :encoding utf-16))))))
  (when source-policy
    (return-from decode-and-normalize-file
      (normalize-line-endings
       (decode-autocad-source-octets (%read-file-octets path) source-policy))))
  (when input-replacement
    (let ((format (or external-format (%host-default-external-format path))))
      (multiple-value-bind (text count)
          (decode-octets-with-replacement (%read-file-octets path) format
                                          input-replacement)
        (when text
          (%signal-input-bytes-replaced path count format input-replacement)
          (return-from decode-and-normalize-file
            (normalize-line-endings text))))))
  ;; Goes through OPEN-WITH-EXTERNAL-FORMAT rather than WITH-OPEN-FILE so
  ;; that (load "f" "cp1252") reads the same bytes on every host — the
  ;; same hole OPEN had, and it would have been odd to close one and not
  ;; the other. WITH-OPEN-FILE would do here too, but it expands into
  ;; CL:OPEN by definition, so the fallback has to be spliced in by hand.
  ;; A host decoding error (SBCL signals one on the first invalid byte)
  ;; becomes SOURCE-DECODING-ERROR, naming the file, the encoding and the
  ;; offset rather than the host's stream object
  ;; (encoding-utf-8-bom-name-and-cl-error-leaks).
  (%strip-leading-bom-character
   (handler-bind
       ((error (lambda (condition)
                 (when (and (%host-decoding-error-p condition)
                            (not (typep condition
                                        'clautolisp.autolisp-reader:source-decoding-error)))
                   (%signal-source-decoding-error path external-format)))))
     (if external-format
         (let ((stream (open-with-external-format path
                                                  :direction :input
                                                  :external-format external-format)))
           (%check-lenient-decoding
            path (unwind-protect (decode-and-normalize-stream stream)
                   (close stream))
            external-format))
         (%check-lenient-decoding
          path (with-open-file (stream path
                                       :direction :input)
                 (decode-and-normalize-stream stream)))))))
