(in-package #:clautolisp.autolisp-reader.internal)

;;;; Host-independent single-octet external formats.
;;;;
;;;; Motivation (cp1252-codec-host-independent.issue): the codec set a
;;;; Common Lisp implementation ships is its own business, and the two
;;;; hosts clautolisp supports disagree badly. Measured on this tree:
;;;;
;;;;   encoding      SBCL 2.x   CCL 1.13
;;;;   CP-1252         yes        NO
;;;;   CP-1250/51/53/54 yes       NO
;;;;   KOI8-R          yes        NO
;;;;   CP-932          yes        yes
;;;;
;;;; So `(open f "w" "CP-1252")' — a perfectly ordinary AutoLISP call,
;;;; and the historic Windows ANSI code page at that — worked on SBCL
;;;; and signalled on CCL. That is a host artefact leaking into the
;;;; language, which is exactly what an AutoLISP implementation must
;;;; not do.
;;;;
;;;; The fix is a codec of our own, used ONLY where the host has no
;;;; codec of its own: the native path stays native (same performance,
;;;; same line-ending machinery, same error signalling) on the host
;;;; that ships the encoding, and the fallback fills the hole on the
;;;; host that doesn't.
;;;;
;;;; The tables are BUILT FROM BABEL rather than typed in by hand.
;;;; babel is already a dependency of this repository (alfe transcodes
;;;; -Esource code pages with it) and already ships identical CP-125x
;;;; tables on SBCL and CCL, so hand-maintaining a 256-entry table here
;;;; would only add a second source of truth that could drift from the
;;;; first. We ask babel once per encoding, cache the resulting 256-entry
;;;; vector, and from then on transcoding is a table index — babel is
;;;; not on the per-character path.
;;;;
;;;; Deliberately limited to SINGLE-OCTET encodings (babel's
;;;; ENC-MAX-UNITS-PER-CHAR = 1 and ENC-CODE-UNIT-SIZE = 8). That is not
;;;; a shortcut: it covers 100% of the measured gap (every encoding the
;;;; table above shows CCL missing is single-octet), and it is the range
;;;; over which a byte offset and a character offset coincide, so the
;;;; wrapper needs no decoder state and FILE-POSITION stays exact. A
;;;; multi-byte encoding the host lacks (CP-950, say — which neither
;;;; host nor babel ships) still fails the way it does today, rather
;;;; than half-working through an unstated approximation.

;;; --- external-format designator accessors ---------------------------

(defun external-format-base (external-format)
  "Return the base encoding keyword of EXTERNAL-FORMAT, or NIL.

A CL external-format designator is either a bare keyword (:CP1252) or a
list whose first element is the keyword and whose tail carries options
\(:CP1252 :NEWLINE :CRLF). RESOLVE-ENCODING-NAME produces the compound
form for the -e UTF-8-dos family, so both shapes reach OPEN."
  (cond
    ((keywordp external-format) external-format)
    ((and (consp external-format) (keywordp (first external-format)))
     (first external-format))
    (t nil)))

(defun external-format-newline (external-format)
  "Return the :NEWLINE option of EXTERNAL-FORMAT (:LF / :CR / :CRLF), or
NIL when it carries none."
  (when (consp external-format)
    (let ((tail (rest external-format)))
      ;; Our convention is a plist tail: (BASE :newline X ...). A host may
      ;; instead hand back a (ENCODING EOL) pair -- ECL's
      ;; STREAM-EXTERNAL-FORMAT returns e.g. (:UTF-8 :LF) -- whose tail is not
      ;; a plist; GETF errors on that odd-length list under ECL, so read
      ;; :newline only from a well-formed (even-length) plist tail.
      (when (evenp (length tail))
        (getf tail :newline)))))

(defun external-format-replacement (external-format)
  "Return the :REPLACEMENT option of EXTERNAL-FORMAT (a character or a
string, as SBCL takes it: \(:CP1252 :REPLACEMENT #\\?)), or NIL when it
carries none."
  (when (consp external-format)
    (let ((tail (rest external-format)))
      ;; Same well-formed-plist guard as EXTERNAL-FORMAT-NEWLINE.
      (when (evenp (length tail))
        (getf tail :replacement)))))

(defun host-external-format-supported-p (external-format)
  "True when the running Common Lisp accepts EXTERNAL-FORMAT's base
encoding as an :EXTERNAL-FORMAT of its own.

SBCL and CCL expose introspectable registries. On any other host we
answer T, which keeps today's behaviour there: the native OPEN runs and
signals for itself if the encoding turns out to be unknown. We would
rather a new host inherit the status quo than have this file silently
take over its codec set on the strength of a probe we have not tested."
  (let ((base (external-format-base external-format)))
    (and base
         (progn
           #+sbcl
           (not (null (ignore-errors (sb-impl::get-external-format base))))
           #+ccl
           (not (null (ignore-errors (ccl:lookup-character-encoding base))))
           #+ecl
           ;; ECL exposes its codec registry; names that miss (e.g. clautolisp's
           ;; :cp1252 vs ECL's :windows-1252) correctly route to the babel
           ;; single-octet fallback rather than ECL's native codec.
           (not (null (ignore-errors (member base (ext:all-encodings)))))
           #-(or sbcl ccl ecl)
           t))))

;;; --- single-octet tables, built from babel --------------------------

(defvar *single-octet-tables* (make-hash-table :test #'eq)
  "Cache of ENCODING-KEYWORD -> (DECODE-VECTOR . ENCODE-TABLE), or
\(NIL . NIL) for an encoding that is not single-octet. Populated lazily
by SINGLE-OCTET-TABLES. A race between two threads first-touching the
same encoding is benign: both compute the same tables from the same
babel data and the loser's copy is simply dropped.")

(defparameter *builtin-single-octet-maps*
  '((:mac-roman
     ;; byte . codepoint for 0x80..0xFF (0x00..0x7F are ASCII == Unicode).
     ;; babel ships no Mac Roman table and ECL has no Mac Roman codec at all
     ;; (macroman-encoding-name.issue); shipping it here makes :mac-roman
     ;; available on every host via the single-octet fallback, the same way
     ;; babel covers cp1252. Generated from the Mac OS Roman mapping.
     (#x80 . #x00C4) (#x81 . #x00C5) (#x82 . #x00C7) (#x83 . #x00C9) (#x84 . #x00D1) (#x85 . #x00D6)
     (#x86 . #x00DC) (#x87 . #x00E1) (#x88 . #x00E0) (#x89 . #x00E2) (#x8A . #x00E4) (#x8B . #x00E3)
     (#x8C . #x00E5) (#x8D . #x00E7) (#x8E . #x00E9) (#x8F . #x00E8) (#x90 . #x00EA) (#x91 . #x00EB)
     (#x92 . #x00ED) (#x93 . #x00EC) (#x94 . #x00EE) (#x95 . #x00EF) (#x96 . #x00F1) (#x97 . #x00F3)
     (#x98 . #x00F2) (#x99 . #x00F4) (#x9A . #x00F6) (#x9B . #x00F5) (#x9C . #x00FA) (#x9D . #x00F9)
     (#x9E . #x00FB) (#x9F . #x00FC) (#xA0 . #x2020) (#xA1 . #x00B0) (#xA2 . #x00A2) (#xA3 . #x00A3)
     (#xA4 . #x00A7) (#xA5 . #x2022) (#xA6 . #x00B6) (#xA7 . #x00DF) (#xA8 . #x00AE) (#xA9 . #x00A9)
     (#xAA . #x2122) (#xAB . #x00B4) (#xAC . #x00A8) (#xAD . #x2260) (#xAE . #x00C6) (#xAF . #x00D8)
     (#xB0 . #x221E) (#xB1 . #x00B1) (#xB2 . #x2264) (#xB3 . #x2265) (#xB4 . #x00A5) (#xB5 . #x00B5)
     (#xB6 . #x2202) (#xB7 . #x2211) (#xB8 . #x220F) (#xB9 . #x03C0) (#xBA . #x222B) (#xBB . #x00AA)
     (#xBC . #x00BA) (#xBD . #x03A9) (#xBE . #x00E6) (#xBF . #x00F8) (#xC0 . #x00BF) (#xC1 . #x00A1)
     (#xC2 . #x00AC) (#xC3 . #x221A) (#xC4 . #x0192) (#xC5 . #x2248) (#xC6 . #x2206) (#xC7 . #x00AB)
     (#xC8 . #x00BB) (#xC9 . #x2026) (#xCA . #x00A0) (#xCB . #x00C0) (#xCC . #x00C3) (#xCD . #x00D5)
     (#xCE . #x0152) (#xCF . #x0153) (#xD0 . #x2013) (#xD1 . #x2014) (#xD2 . #x201C) (#xD3 . #x201D)
     (#xD4 . #x2018) (#xD5 . #x2019) (#xD6 . #x00F7) (#xD7 . #x25CA) (#xD8 . #x00FF) (#xD9 . #x0178)
     (#xDA . #x2044) (#xDB . #x20AC) (#xDC . #x2039) (#xDD . #x203A) (#xDE . #xFB01) (#xDF . #xFB02)
     (#xE0 . #x2021) (#xE1 . #x00B7) (#xE2 . #x201A) (#xE3 . #x201E) (#xE4 . #x2030) (#xE5 . #x00C2)
     (#xE6 . #x00CA) (#xE7 . #x00C1) (#xE8 . #x00CB) (#xE9 . #x00C8) (#xEA . #x00CD) (#xEB . #x00CE)
     (#xEC . #x00CF) (#xED . #x00CC) (#xEE . #x00D3) (#xEF . #x00D4) (#xF0 . #xF8FF) (#xF1 . #x00D2)
     (#xF2 . #x00DA) (#xF3 . #x00DB) (#xF4 . #x00D9) (#xF5 . #x0131) (#xF6 . #x02C6) (#xF7 . #x02DC)
     (#xF8 . #x00AF) (#xF9 . #x02D8) (#xFA . #x02D9) (#xFB . #x02DA) (#xFC . #x00B8) (#xFD . #x02DD)
     (#xFE . #x02DB) (#xFF . #x02C7)))
  "byte->codepoint high halves for single-octet encodings neither the host CL
nor babel provides. Consulted by SINGLE-OCTET-TABLES when the babel builder
finds nothing. Keyed by the canonical keyword the alias table resolves to.")

(defun %builtin-single-octet-tables (keyword)
  "Build (values DECODE ENCODE) from *BUILTIN-SINGLE-OCTET-MAPS*, or
(values NIL NIL) when KEYWORD has no built-in table. Same shape as
%BUILD-SINGLE-OCTET-TABLES: DECODE a 256-char vector, ENCODE an EQL hash of
char-code -> byte."
  (let ((high (cdr (assoc keyword *builtin-single-octet-maps*))))
    (if (null high)
        (values nil nil)
        (let ((decode (make-array 256 :initial-element nil))
              (encode (make-hash-table :test #'eql)))
          (dotimes (byte 128)           ; ASCII is identity on code point
            (setf (aref decode byte) (code-char byte))
            (setf (gethash byte encode) byte))
          (loop for (b . cp) in high do
            (setf (aref decode b) (code-char cp))
            (unless (gethash cp encode)
              (setf (gethash cp encode) b)))
          (values decode encode)))))

(defun %build-single-octet-tables (keyword)
  "Ask babel for KEYWORD's 256-entry mapping. Returns (values DECODE
ENCODE) — DECODE a 256-element vector of characters (NIL for a byte the
encoding leaves unmapped), ENCODE an EQL hash of char-code -> byte — or
\(values NIL NIL) when babel does not know KEYWORD or KEYWORD is not a
single-octet encoding."
  (let ((encoding (ignore-errors
                   (babel-encodings:get-character-encoding keyword))))
    (when (and encoding
               (eql 1 (babel-encodings:enc-max-units-per-char encoding))
               (eql 8 (babel-encodings:enc-code-unit-size encoding)))
      (let ((decode (make-array 256 :initial-element nil))
            (encode (make-hash-table :test #'eql))
            (buffer (make-array 1 :element-type '(unsigned-byte 8))))
        (dotimes (byte 256)
          (setf (aref buffer 0) byte)
          (let ((text (ignore-errors
                       (babel:octets-to-string buffer :encoding keyword
                                                      :errorp nil))))
            ;; A single octet of a single-octet encoding decodes to
            ;; exactly one character or to nothing at all; anything else
            ;; means we mis-classified the encoding, so leave the slot
            ;; unmapped rather than guess.
            (when (and text (= 1 (length text)))
              (let ((code (char-code (char text 0))))
                (setf (aref decode byte) (char text 0))
                ;; First byte wins: a well-formed single-octet encoding
                ;; is injective, but do not let a duplicate silently
                ;; redefine an earlier, lower-numbered mapping.
                (unless (gethash code encode)
                  (setf (gethash code encode) byte))))))
        (values decode encode)))))

(defun single-octet-tables (keyword)
  "Return (values DECODE ENCODE) for KEYWORD, or (values NIL NIL) when
KEYWORD is not a single-octet encoding babel knows. Memoised."
  (let ((entry (gethash keyword *single-octet-tables*)))
    (unless entry
      (setf entry (multiple-value-bind (decode encode)
                      (%build-single-octet-tables keyword)
                    (if decode
                        (cons decode encode)
                        ;; babel did not know it -- try a built-in table
                        ;; (e.g. Mac Roman, which no host and no babel ships).
                        (multiple-value-bind (d e)
                            (%builtin-single-octet-tables keyword)
                          (cons d e))))
            (gethash keyword *single-octet-tables*) entry))
    (values (car entry) (cdr entry))))

(defparameter *host-codec-overridden-encodings* '(:cp1252 :windows-1252)
  "Encodings opened through our single-octet codec even on a host that
ships one of its own, because the host's codec is not the vendor's.

windows-1252 leaves 0x81 0x8D 0x8F 0x90 0x9D unassigned. Windows itself
(MultiByteToWideChar / WideCharToMultiByte, which BricsCAD and AutoCAD read
and write ANSI files with) maps them to and from the C1 controls U+0081 ...
U+009D, and so do babel's tables; SBCL's :CP1252 signals a decoding error
instead, so a UTF-8 source loaded as windows-1252 -- the right quote U+201D
is E2 80 9D -- stopped clautolisp where the CAD loads it
\(cp1252-unassigned-bytes.issue). Only windows-1252 is listed: it is the
code page measured, and the other Windows code pages do not all fill their
holes with C1 controls.")

(defun external-format-fallback (external-format)
  "Decide how EXTERNAL-FORMAT must be opened.

Returns (values DECODE ENCODE NEWLINE REPLACEMENT) when the host has no codec for it
but we can supply one, and (values NIL NIL NIL) when the native OPEN
should be used — either because the host ships the encoding (the common
case, and the one we leave strictly alone) or because we cannot supply
it either, in which case the caller gets the host's own error rather
than a substitute of ours. The encodings of
*HOST-CODEC-OVERRIDDEN-ENCODINGS* are the exception: ours is used even
where the host has one."
  (let ((base (external-format-base external-format)))
    (if (or (null base)
            (and (host-external-format-supported-p base)
                 (not (member base *host-codec-overridden-encodings*))))
        (values nil nil nil)
        (multiple-value-bind (decode encode) (single-octet-tables base)
          (if decode
              (values decode encode (external-format-newline external-format)
                      (external-format-replacement external-format))
              (values nil nil nil))))))

(defun external-format-available-p (external-format)
  "True when clautolisp can actually open a stream in EXTERNAL-FORMAT —
whether the host CL provides the codec or this file does.

This is the predicate every `can we do this encoding?' question in the
tree should ask. Asking the host directly (the shape this code had
before) reported CP-1252 as unavailable on CCL even once the fallback
made it work, which would have surfaced as a spurious CLI rejection of
`-e cp1252' and a spurious ENC-UNSUPPORTED-TARGET diagnostic."
  (let ((base (external-format-base external-format)))
    (and base
         (or (host-external-format-supported-p base)
             (not (null (single-octet-tables base))))
         t)))

;;; --- decoding with an input replacement (-Ereplacement-in) ----------
;;;
;;; The host codecs disagree on undecodable bytes: SBCL's signal (or, given
;;; (:ENC :REPLACEMENT C), substitute per malformed SEQUENCE), CCL's quietly
;;; substitute U+FFFD. A replacement policy is therefore applied by one
;;; host-independent decoder of our own, and only when the user asked for one:
;;; the default path stays the host's native stream.

(defun %host-default-external-format (path)
  "The external format the host opens PATH with when none is given, as a
keyword (:UTF-8 when it cannot tell)."
  (let ((format (ignore-errors
                 (with-open-file (stream path :direction :input)
                   (stream-external-format stream)))))
    #+ccl
    (when (and format (not (or (keywordp format) (consp format))))
      (setf format (ignore-errors (ccl::external-format-character-encoding format))))
    (or (external-format-base format) :utf-8)))

(defun %replacement-for-octet (replacement octet)
  (if (characterp replacement) replacement (code-char octet)))

(defun decode-octets-with-replacement (octets external-format replacement)
  "Decode OCTETS (a vector of (UNSIGNED-BYTE 8)) in EXTERNAL-FORMAT's
encoding, each byte that cannot be decoded read as REPLACEMENT (a character)
or, for :LOW-BYTE, as the code point of the same value. Returns (values TEXT
COUNT), COUNT the bytes replaced, or NIL when the encoding is one this
decoder does not know -- the caller then keeps the host's own decoding. Line
endings are left as they are."
  (let ((base (or (external-format-base external-format) :utf-8))
        (count 0))
    (let ((decode (single-octet-tables base)))
      (when decode
        ;; A single-octet table: NIL, or babel's U+FFFD, marks a byte the
        ;; encoding leaves unassigned (cp1250's 0x81, ...).
        (return-from decode-octets-with-replacement
          (values (map 'string
                       (lambda (octet)
                         (let ((character (aref decode octet)))
                           (if (or (null character) (= (char-code character) #xFFFD))
                               (progn (incf count)
                                      (%replacement-for-octet replacement octet))
                               character)))
                       octets)
                  count))))
    (unless (ignore-errors (babel-encodings:get-character-encoding base))
      (return-from decode-octets-with-replacement nil))
    (let ((end (length octets))
          (start 0))
      (values
       (with-output-to-string (out)
         (loop
           (handler-case
               (progn
                 (write-string (babel:octets-to-string octets :start start :end end
                                                              :encoding base :errorp t)
                               out)
                 (return))
             (babel-encodings:character-decoding-error (condition)
               ;; babel reports the absolute index of the first byte it could
               ;; not decode: decode what precedes it, replace that one byte,
               ;; and go on after it.
               (let ((position (babel-encodings:character-coding-error-position condition)))
                 (unless (and (integerp position) (<= start position) (< position end))
                   (error condition))
                 (write-string (babel:octets-to-string octets :start start :end position
                                                              :encoding base :errorp t)
                               out)
                 (write-char (%replacement-for-octet replacement (aref octets position)) out)
                 (incf count)
                 (setf start (1+ position)))))))
       count))))

(defun %crlf-to-newline (text)
  (with-output-to-string (out)
    (loop with length = (length text)
          for i from 0 below length
          for character = (char text i)
          unless (and (char= character #\Return)
                      (< (1+ i) length)
                      (char= (char text (1+ i)) #\Newline))
            do (write-char character out))))

(defun %input-replacement-stream (path open-args external-format replacement)
  "A string input stream over the text of PATH decoded with REPLACEMENT (see
DECODE-OCTETS-WITH-REPLACEMENT), the line-ending option of EXTERNAL-FORMAT
applied; NIL when PATH cannot be opened and OPEN-ARGS say so; :NATIVE when the
decoder does not know the encoding."
  (let* ((binary-args (%remove-from-plist open-args :external-format :element-type
                                          :direction))
         (octets-stream (apply #'open path :direction :input
                               :element-type '(unsigned-byte 8) binary-args)))
    (when octets-stream
      (let ((octets (unwind-protect
                         (let ((buffer (make-array (file-length octets-stream)
                                                   :element-type '(unsigned-byte 8))))
                           (subseq buffer 0 (read-sequence buffer octets-stream)))
                      (close octets-stream))))
        (multiple-value-bind (text count)
            (decode-octets-with-replacement octets external-format replacement)
          (cond
            ((null text) :native)
            (t
             (%signal-input-bytes-replaced path count external-format replacement)
             (make-string-input-stream
              (case (external-format-newline external-format)
                (:crlf (%crlf-to-newline text))
                (:cr (substitute #\Newline #\Return text))
                (t text))))))))))

;;; --- the transcoding streams ----------------------------------------

(define-condition unencodable-character-error (stream-error)
  ((character :initarg :character :reader unencodable-character-error-character)
   (external-format :initarg :external-format
                    :reader unencodable-character-error-external-format))
  (:report
   (lambda (condition stream)
     (format stream "Character ~S (U+~4,'0X) has no representation in ~A."
             (unencodable-character-error-character condition)
             (char-code (unencodable-character-error-character condition))
             (unencodable-character-error-external-format condition))))
  (:documentation
   "Signalled when a character written to a single-octet fallback stream
is outside the encoding's repertoire — the counterpart of the host's own
encoding error (SB-INT:STREAM-ENCODING-ERROR on SBCL), and a STREAM-ERROR
for the same reason, so callers that already handle one handle both."))

(defclass single-octet-stream ()
  ((octets :initarg :octets :reader single-octet-stream-octets)
   (encoding :initarg :encoding :reader single-octet-stream-encoding)
   (newline :initarg :newline :initform nil :reader single-octet-stream-newline)
   (replacement :initarg :replacement :initform nil
                :reader single-octet-stream-replacement
                :documentation "The designator's :REPLACEMENT (a character
or a string), written for a character the encoding cannot hold and read for
a byte it leaves unmapped; NIL to signal / pass the byte through.")
   (openp :initform t :accessor single-octet-stream-open-p))
  (:documentation
   "Slots shared by the input and output halves: the underlying
\(UNSIGNED-BYTE 8) stream, the encoding keyword (for error reports), and
the :NEWLINE translation mode."))

(defclass single-octet-input-stream
    (single-octet-stream
     trivial-gray-streams:fundamental-character-input-stream)
  ((decode :initarg :decode :reader single-octet-stream-decode)
   (pushback :initform nil :accessor single-octet-stream-pushback)
   (byte-pushback :initform nil :accessor single-octet-stream-byte-pushback)))

(defclass single-octet-output-stream
    (single-octet-stream
     trivial-gray-streams:fundamental-character-output-stream)
  ((encode :initarg :encode :reader single-octet-stream-encode)
   (column :initform 0 :accessor single-octet-stream-column)))

(defmethod stream-element-type ((stream single-octet-stream))
  'character)

(defmethod close ((stream single-octet-stream) &key abort)
  (when (single-octet-stream-open-p stream)
    (setf (single-octet-stream-open-p stream) nil)
    (close (single-octet-stream-octets stream) :abort abort))
  t)

(defmethod open-stream-p ((stream single-octet-stream))
  (single-octet-stream-open-p stream))

;;; input

(defun %next-byte (stream)
  (let ((pushed (single-octet-stream-byte-pushback stream)))
    (cond
      (pushed (setf (single-octet-stream-byte-pushback stream) nil) pushed)
      (t (read-byte (single-octet-stream-octets stream) nil nil)))))

(defmethod trivial-gray-streams:stream-read-char
    ((stream single-octet-input-stream))
  (let ((pushed (single-octet-stream-pushback stream)))
    (cond
      (pushed
       (setf (single-octet-stream-pushback stream) nil)
       pushed)
      (t
       (let ((byte (%next-byte stream)))
         (cond
           ((null byte) :eof)
           (t
            ;; A byte the encoding leaves unmapped is passed through as
            ;; its own code point rather than dropped or rejected: the
            ;; Windows code pages define the C1 block that way in
            ;; practice, and silently losing a byte would corrupt a
            ;; round-trip the user has every right to expect.
            (let ((character (or (aref (single-octet-stream-decode stream) byte)
                                 (let ((replacement (single-octet-stream-replacement stream)))
                                   (and replacement
                                        (plusp (length (string replacement)))
                                        (char (string replacement) 0)))
                                 (code-char byte))))
              (case (single-octet-stream-newline stream)
                (:crlf
                 (if (char= character #\Return)
                     (let ((next (%next-byte stream)))
                       (cond
                         ((eql next 10) #\Newline)
                         (t (when next
                              (setf (single-octet-stream-byte-pushback stream)
                                    next))
                            character)))
                     character))
                (:cr
                 (if (char= character #\Return) #\Newline character))
                (t character))))))))))

(defmethod trivial-gray-streams:stream-unread-char
    ((stream single-octet-input-stream) character)
  (setf (single-octet-stream-pushback stream) character)
  nil)

(defmethod trivial-gray-streams:stream-listen
    ((stream single-octet-input-stream))
  (or (single-octet-stream-pushback stream)
      (single-octet-stream-byte-pushback stream)
      (listen (single-octet-stream-octets stream))))

(defmethod trivial-gray-streams:stream-clear-input
    ((stream single-octet-input-stream))
  (setf (single-octet-stream-pushback stream) nil
        (single-octet-stream-byte-pushback stream) nil)
  (clear-input (single-octet-stream-octets stream))
  nil)

;;; output

(defun %encode-character (stream character)
  "The bytes CHARACTER is written as on STREAM: a list of one byte, or the
bytes of the stream's :REPLACEMENT when the encoding cannot hold it."
  (let ((byte (gethash (char-code character) (single-octet-stream-encode stream)))
        (replacement (single-octet-stream-replacement stream)))
    (cond
      (byte (list byte))
      (replacement
       (map 'list (lambda (substitute)
                    (or (gethash (char-code substitute)
                                 (single-octet-stream-encode stream))
                        (error 'unencodable-character-error
                               :stream stream
                               :character substitute
                               :external-format (single-octet-stream-encoding stream))))
            (string replacement)))
      (t
       (error 'unencodable-character-error
              :stream stream
              :character character
              :external-format (single-octet-stream-encoding stream))))))

(defmethod trivial-gray-streams:stream-write-char
    ((stream single-octet-output-stream) character)
  (let ((octets (single-octet-stream-octets stream)))
    (cond
      ((and (char= character #\Newline)
            (eq (single-octet-stream-newline stream) :crlf))
       (write-byte 13 octets)
       (write-byte 10 octets)
       (setf (single-octet-stream-column stream) 0))
      ((and (char= character #\Newline)
            (eq (single-octet-stream-newline stream) :cr))
       (write-byte 13 octets)
       (setf (single-octet-stream-column stream) 0))
      (t
       (dolist (byte (%encode-character stream character))
         (write-byte byte octets))
       (if (char= character #\Newline)
           (setf (single-octet-stream-column stream) 0)
           (incf (single-octet-stream-column stream))))))
  character)

(defmethod trivial-gray-streams:stream-line-column
    ((stream single-octet-output-stream))
  (single-octet-stream-column stream))

(defmethod trivial-gray-streams:stream-start-line-p
    ((stream single-octet-output-stream))
  (zerop (single-octet-stream-column stream)))

(defmethod trivial-gray-streams:stream-force-output
    ((stream single-octet-output-stream))
  (force-output (single-octet-stream-octets stream))
  nil)

(defmethod trivial-gray-streams:stream-finish-output
    ((stream single-octet-output-stream))
  (finish-output (single-octet-stream-octets stream))
  nil)

;;; --- line endings -----------------------------------------------------
;;;
;;; deferred-windows-text-files-crlf. The line-ending convention of a text
;;; file is the :NEWLINE option of its external format, and is applied HERE,
;;; on top of a stream that translates nothing -- the host's own newline
;;; machinery is not used, because none of SBCL, CCL and ECL can say "a lone
;;; LF is an ordinary character" (CL's #\Newline IS code 10), and that is the
;;; whole point of -dos. The conventions (pjb, 2026-12-14):
;;;
;;;   :LF     (-unix, -lf)  lines end at LF; a CR is an ordinary character.
;;;   :CRLF   (-dos, -crlf) lines end at CR LF only; a lone CR or LF is an
;;;                         ordinary character.
;;;   :CR     (-mac, -cr)   lines end at CR only; a LF is an ordinary
;;;                         character.
;;;   :MSVCRT               the Microsoft C runtime's text mode, which the
;;;                         Windows CAD products read through: CR LF and a lone
;;;                         LF both end a line, a lone CR is an ordinary
;;;                         character. Measured on BricsCAD V25.2 / V27.1
;;;                         Windows (errno-eol-probe.lsp section I, 2026-12-14).
;;;
;;; READ-CHAR answers #\Newline (10) for a line end, whatever its bytes, and
;;; the character's own code for an ordinary CR or LF; READ-LINE splits at
;;; line ends only. On output a #\Newline is the convention's line end (CR LF
;;; for :CRLF and :MSVCRT), every other character -- a CR included -- itself.

(defparameter +line-ending-conventions+ '(:lf :crlf :cr :msvcrt))

(defun external-format-without-newline (external-format)
  "EXTERNAL-FORMAT without its :NEWLINE option: the base keyword alone when
nothing else is left."
  (if (and (consp external-format) (external-format-newline external-format))
      (let ((options (%remove-from-plist (rest external-format) :newline)))
        (if options
            (cons (first external-format) options)
            (first external-format)))
      external-format))

(defclass line-ending-stream ()
  ((inner :initarg :inner :reader line-ending-stream-inner
          :documentation "The character stream underneath, which translates
no line ending.")
   (newline :initarg :newline :reader line-ending-stream-newline)))

(defclass line-ending-input-stream
    (line-ending-stream trivial-gray-streams:fundamental-character-input-stream)
  ((pushback :initform nil :accessor line-ending-stream-pushback
             :documentation "A unit given back by UNREAD-CHAR: (CHARACTER . LINE-END-P).")
   (last-unit :initform nil :accessor line-ending-stream-last-unit)))

(defclass line-ending-output-stream
    (line-ending-stream trivial-gray-streams:fundamental-character-output-stream)
  ((column :initform 0 :accessor line-ending-stream-column)
   (after-cr :initform nil :accessor line-ending-stream-after-cr
             :documentation "When the last character written is a CR, the
*CR-LF-OUTPUT-TOKEN* it was written under (:NONE for NIL), else NIL.")))

(defvar *cr-lf-output-token* nil
  "Whether a LF that follows a CR already written completes that CR LF instead
of making another: \"\\r\\n\" printed to a Windows text file is CR LF, not
CR CR LF. NIL: never (each LF is written CR LF). T: always. Another value: only
after a CR written under the same (EQ) value, i.e. in the same output call.
See the AutoLISP printers' use of it, which has the products' rules.")

(defun wrap-line-ending-stream (stream direction newline)
  "STREAM -- a character stream translating no line ending -- read or written
with the NEWLINE convention. :LF, or a DIRECTION other than :INPUT / :OUTPUT,
needs no wrapper: STREAM itself."
  (cond
    ((or (null newline) (eq newline :lf)) stream)
    ((not (member newline +line-ending-conventions+))
     (error "Unknown line-ending convention ~S." newline))
    ((eq direction :input)
     (make-instance 'line-ending-input-stream :inner stream :newline newline))
    ((eq direction :output)
     (make-instance 'line-ending-output-stream :inner stream :newline newline))
    (t stream)))

(defmethod stream-element-type ((stream line-ending-stream))
  'character)

(defmethod close ((stream line-ending-stream) &key abort)
  (close (line-ending-stream-inner stream) :abort abort))

(defmethod open-stream-p ((stream line-ending-stream))
  (open-stream-p (line-ending-stream-inner stream)))

(defun %read-line-ending-unit (stream)
  "The next unit of STREAM: (values CHARACTER LINE-END-P), or NIL at end of
file. A line end is answered as #\\Newline."
  (let ((pushed (line-ending-stream-pushback stream)))
    (when pushed
      (setf (line-ending-stream-pushback stream) nil)
      (setf (line-ending-stream-last-unit stream) pushed)
      (return-from %read-line-ending-unit (values (car pushed) (cdr pushed)))))
  (let* ((inner (line-ending-stream-inner stream))
         (character (read-char inner nil nil)))
    (when character
      (flet ((cr-lf-p ()
               (and (char= character #\Return)
                    (eql (peek-char nil inner nil nil) #\Newline)
                    (read-char inner nil nil))))
        (multiple-value-bind (result line-end-p)
            (ecase (line-ending-stream-newline stream)
              (:crlf (if (cr-lf-p) (values #\Newline t) (values character nil)))
              (:cr (if (char= character #\Return) (values #\Newline t) (values character nil)))
              (:msvcrt (cond ((cr-lf-p) (values #\Newline t))
                             ((char= character #\Newline) (values #\Newline t))
                             (t (values character nil)))))
          (setf (line-ending-stream-last-unit stream) (cons result line-end-p))
          (values result line-end-p))))))

(defmethod trivial-gray-streams:stream-read-char ((stream line-ending-input-stream))
  (or (%read-line-ending-unit stream) :eof))

(defmethod trivial-gray-streams:stream-unread-char ((stream line-ending-input-stream) character)
  (declare (ignore character))
  (setf (line-ending-stream-pushback stream) (line-ending-stream-last-unit stream))
  nil)

(defmethod trivial-gray-streams:stream-read-line ((stream line-ending-input-stream))
  (let ((line (make-string-output-stream)))
    (loop
      (multiple-value-bind (character line-end-p) (%read-line-ending-unit stream)
        (cond
          ((null character) (return (values (get-output-stream-string line) t)))
          (line-end-p (return (values (get-output-stream-string line) nil)))
          (t (write-char character line)))))))

(defmethod trivial-gray-streams:stream-listen ((stream line-ending-input-stream))
  (or (and (line-ending-stream-pushback stream) t)
      (listen (line-ending-stream-inner stream))))

(defmethod trivial-gray-streams:stream-clear-input ((stream line-ending-input-stream))
  (setf (line-ending-stream-pushback stream) nil)
  (clear-input (line-ending-stream-inner stream))
  nil)

(defmethod trivial-gray-streams:stream-write-char ((stream line-ending-output-stream) character)
  (let ((inner (line-ending-stream-inner stream)))
    (cond
      ((char= character #\Newline)
       (ecase (line-ending-stream-newline stream)
         ((:crlf :msvcrt)
          (unless (and *cr-lf-output-token*
                       (line-ending-stream-after-cr stream)
                       (or (eq t *cr-lf-output-token*)
                           (eq (line-ending-stream-after-cr stream) *cr-lf-output-token*)))
            (write-char #\Return inner))
          (write-char #\Newline inner))
         (:cr (write-char #\Return inner)))
       (setf (line-ending-stream-after-cr stream) nil
             (line-ending-stream-column stream) 0))
      (t
       (write-char character inner)
       (setf (line-ending-stream-after-cr stream)
             (and (char= character #\Return) (or *cr-lf-output-token* :none)))
       (incf (line-ending-stream-column stream)))))
  character)

(defmethod trivial-gray-streams:stream-line-column ((stream line-ending-output-stream))
  (line-ending-stream-column stream))

(defmethod trivial-gray-streams:stream-start-line-p ((stream line-ending-output-stream))
  (zerop (line-ending-stream-column stream)))

(defmethod trivial-gray-streams:stream-force-output ((stream line-ending-output-stream))
  (force-output (line-ending-stream-inner stream))
  nil)

(defmethod trivial-gray-streams:stream-finish-output ((stream line-ending-output-stream))
  (finish-output (line-ending-stream-inner stream))
  nil)

;;; --- OPEN ------------------------------------------------------------

(defun %remove-from-plist (plist &rest keys)
  (loop for (key value) on plist by #'cddr
        unless (member key keys :test #'eq)
          collect key and collect value))

(defun open-with-external-format (path &rest open-args
                                  &key (direction :input) external-format
                                       input-replacement
                                  &allow-other-keys)
  "CL:OPEN, with the single-octet fallback spliced in.

When the host ships EXTERNAL-FORMAT's codec — or when we have no codec
to offer either — this is CL:OPEN verbatim, including its NIL return for
a missing file under :IF-DOES-NOT-EXIST NIL. Otherwise the file is
opened as (UNSIGNED-BYTE 8) with the same options and wrapped in a
transcoding character stream, so callers see one behaviour on every
host and need not know which path they got.

INPUT-REPLACEMENT (a character or :LOW-BYTE; NIL, the default, to keep the
host's decoding) reads an :INPUT file whole through
DECODE-OCTETS-WITH-REPLACEMENT instead (-Ereplacement-in), unless
EXTERNAL-FORMAT carries a :REPLACEMENT of its own, which keeps its
precedence.

A :NEWLINE option of EXTERNAL-FORMAT is applied by WRAP-LINE-ENDING-STREAM
over a stream opened without it."
  (let ((newline (external-format-newline external-format)))
    (when (and newline (member direction '(:input :output)))
      (let ((inner (apply #'open-with-external-format path
                          :external-format (external-format-without-newline external-format)
                          open-args)))
        (return-from open-with-external-format
          (and inner (wrap-line-ending-stream inner direction newline))))))
  (setf open-args (%remove-from-plist open-args :input-replacement))
  (when (and input-replacement
             (eq direction :input)
             (null (external-format-replacement external-format)))
    (let ((stream (%input-replacement-stream
                   path open-args
                   (or external-format (%host-default-external-format path))
                   input-replacement)))
      (unless (eq stream :native)
        (return-from open-with-external-format stream))))
  (multiple-value-bind (decode encode newline replacement)
      (external-format-fallback external-format)
    (cond
      ((null decode)
       (apply #'open path open-args))
      (t
       (let* ((binary-args (%remove-from-plist open-args :external-format
                                                         :element-type))
              (octets (apply #'open path
                             :element-type '(unsigned-byte 8)
                             binary-args))
              (base (external-format-base external-format)))
         (when octets
           (case direction
             (:input (make-instance 'single-octet-input-stream
                                    :octets octets :decode decode
                                    :encoding base :newline newline
                                    :replacement replacement))
             (:output (make-instance 'single-octet-output-stream
                                     :octets octets :encode encode
                                     :encoding base :newline newline
                                     :replacement replacement))
             ;; :IO would need one object that is both halves at once.
             ;; AutoLISP OPEN has no bidirectional mode, so rather than
             ;; ship an untested half-duplex wrapper we close the file
             ;; and say plainly that this combination is not provided.
             (t
              (close octets)
              (error "~S: :DIRECTION ~S is not supported by the built-in ~
~A codec (the host CL provides no ~:*~A codec of its own)."
                     'open-with-external-format direction base)))))))))

;;; --- encodability and the replacement policies -----------------------
;;;
;;; encoding-replacement-character-option.issue. What to WRITE in place of a
;;; character the target encoding cannot hold. The policy is decided by the
;;; runtime (the dialect default, the -Ereplacement-out option, the
;;; *AUTOLISP-ENCODING-REPLACEMENT-OUT* global); this part only knows encodings:
;;; whether a character fits one, and what each policy turns it into.
;;;
;;; The check is done HERE rather than left to the stream for two reasons.
;;; Portability: SBCL signals on an unencodable character, while CCL writes a
;;; substitute of its own, so the same program would abort on one host and
;;; silently lose data on the other. And the error: deciding before anything
;;; is written lets the caller signal an ordinary AutoLISP error, with no
;;; half-written line and no host condition in sight.

(defparameter *unicode-complete-encodings*
  '(:utf-8 :utf8 :utf-16 :utf-16le :utf-16be :utf-32 :utf-32le :utf-32be
    :ucs-4 :ucs-4le :ucs-4be :utf-8b)
  "Encodings that can represent every character: no check needed.")

(defvar *encodable-cache* (make-hash-table :test #'equal)
  "(BASE . CODE) -> T / NIL, for the encodings babel answers for.")

(defun character-encodable-p (character external-format)
  "True when CHARACTER can be written in EXTERNAL-FORMAT (a keyword or a
\(KEYWORD . OPTIONS) designator). Answers T for an encoding we cannot
introspect -- neither single-octet nor known to babel -- so such a stream
keeps the host's own behaviour rather than a guess of ours."
  (let ((base (external-format-base external-format))
        (code (char-code character)))
    (cond
      ((null base) t)
      ((< code 128)
       ;; ASCII fits every encoding clautolisp opens (all ASCII-compatible
       ;; but UTF-16/32, which are complete anyway).
       t)
      ((member base *unicode-complete-encodings*) t)
      ((member base '(:latin-1 :latin1 :iso-8859-1 :iso8859-1)) (< code 256))
      ((member base '(:ascii :us-ascii)) nil)
      (t
       (multiple-value-bind (decode encode) (single-octet-tables base)
         (if decode
             (not (null (gethash code encode)))
             (let ((key (cons base code)))
               (multiple-value-bind (known foundp) (gethash key *encodable-cache*)
                 (if foundp
                     known
                     (setf (gethash key *encodable-cache*)
                           (handler-case
                               (progn
                                 (babel:string-to-octets (string character)
                                                         :encoding base :errorp t)
                                 t)
                             (babel-encodings:character-encoding-error () nil)
                             ;; babel does not know BASE: say yes, see above.
                             (error () t))))))))))))

(defun string-encodable-p (string external-format)
  "True when every character of STRING can be written in EXTERNAL-FORMAT."
  (every (lambda (character) (character-encodable-p character external-format))
         string))

(defparameter +windows-1252-best-fits+
  '((#x0100 . #x41) (#x0101 . #x61) (#x0102 . #x41) (#x0103 . #x61) (#x0104 . #x41)
    (#x0105 . #x61) (#x0106 . #x43) (#x0107 . #x63) (#x0108 . #x43) (#x0109 . #x63)
    (#x010A . #x43) (#x010B . #x63) (#x010C . #x43) (#x010D . #x63) (#x010E . #x44)
    (#x010F . #x64) (#x0110 . #xD0) (#x0111 . #x64) (#x0112 . #x45) (#x0113 . #x65)
    (#x0114 . #x45) (#x0115 . #x65) (#x0116 . #x45) (#x0117 . #x65) (#x0118 . #x45)
    (#x0119 . #x65) (#x011A . #x45) (#x011B . #x65) (#x011C . #x47) (#x011D . #x67)
    (#x011E . #x47) (#x011F . #x67) (#x0120 . #x47) (#x0121 . #x67) (#x0122 . #x47)
    (#x0123 . #x67) (#x0124 . #x48) (#x0125 . #x68) (#x0126 . #x48) (#x0127 . #x68)
    (#x0128 . #x49) (#x0129 . #x69) (#x012A . #x49) (#x012B . #x69) (#x012C . #x49)
    (#x012D . #x69) (#x012E . #x49) (#x012F . #x69) (#x0130 . #x49) (#x0131 . #x69)
    (#x0134 . #x4A) (#x0135 . #x6A) (#x0136 . #x4B) (#x0137 . #x6B) (#x0139 . #x4C)
    (#x013A . #x6C) (#x013B . #x4C) (#x013C . #x6C) (#x013D . #x4C) (#x013E . #x6C)
    (#x0141 . #x4C) (#x0142 . #x6C) (#x0143 . #x4E) (#x0144 . #x6E) (#x0145 . #x4E)
    (#x0146 . #x6E) (#x0147 . #x4E) (#x0148 . #x6E) (#x014C . #x4F) (#x014D . #x6F)
    (#x014E . #x4F) (#x014F . #x6F) (#x0150 . #x4F) (#x0151 . #x6F) (#x0154 . #x52)
    (#x0155 . #x72) (#x0156 . #x52) (#x0157 . #x72) (#x0158 . #x52) (#x0159 . #x72)
    (#x015A . #x53) (#x015B . #x73) (#x015C . #x53) (#x015D . #x73) (#x015E . #x53)
    (#x015F . #x73) (#x0162 . #x54) (#x0163 . #x74) (#x0164 . #x54) (#x0165 . #x74)
    (#x0166 . #x54) (#x0167 . #x74) (#x0168 . #x55) (#x0169 . #x75) (#x016A . #x55)
    (#x016B . #x75) (#x016C . #x55) (#x016D . #x75) (#x016E . #x55) (#x016F . #x75)
    (#x0170 . #x55) (#x0171 . #x75) (#x0172 . #x55) (#x0173 . #x75) (#x0174 . #x57)
    (#x0175 . #x77) (#x0176 . #x59) (#x0177 . #x79) (#x0179 . #x5A) (#x017A . #x7A)
    (#x017B . #x5A) (#x017C . #x7A) (#x0180 . #x62) (#x0189 . #xD0) (#x0191 . #x192)
    (#x0197 . #x49) (#x019A . #x6C) (#x019F . #x4F) (#x01A0 . #x4F) (#x01A1 . #x6F)
    (#x01AB . #x74) (#x01AE . #x54) (#x01AF . #x55) (#x01B0 . #x75) (#x01B6 . #x7A)
    (#x01C0 . #x7C) (#x01C3 . #x21) (#x01CD . #x41) (#x01CE . #x61) (#x01CF . #x49)
    (#x01D0 . #x69) (#x01D1 . #x4F) (#x01D2 . #x6F) (#x01D3 . #x55) (#x01D4 . #x75)
    (#x01D5 . #x55) (#x01D6 . #x75) (#x01D7 . #x55) (#x01D8 . #x75) (#x01D9 . #x55)
    (#x01DA . #x75) (#x01DB . #x55) (#x01DC . #x75) (#x01DE . #x41) (#x01DF . #x61)
    (#x01E4 . #x47) (#x01E5 . #x67) (#x01E6 . #x47) (#x01E7 . #x67) (#x01E8 . #x4B)
    (#x01E9 . #x6B) (#x01EA . #x4F) (#x01EB . #x6F) (#x01EC . #x4F) (#x01ED . #x6F)
    (#x01F0 . #x6A) (#x0261 . #x67) (#x02B9 . #x27) (#x02BA . #x22) (#x02BC . #x27)
    (#x02C4 . #x5E) (#x02C8 . #x27) (#x02C9 . #xAF) (#x02CA . #xB4) (#x02CB . #x60)
    (#x02CD . #x5F) (#x02DA . #xB0) (#x0300 . #x60) (#x0301 . #xB4) (#x0302 . #x5E)
    (#x0303 . #x7E) (#x0304 . #xAF) (#x0305 . #xAF) (#x0308 . #xA8) (#x030A . #xB0)
    (#x030E . #x22) (#x0327 . #xB8) (#x0331 . #x5F) (#x0332 . #x5F) (#x037E . #x3B)
    (#x0393 . #x47) (#x0398 . #x54) (#x03A3 . #x53) (#x03A6 . #x46) (#x03A9 . #x4F)
    (#x03B1 . #x61) (#x03B2 . #xDF) (#x03B4 . #x64) (#x03B5 . #x65) (#x03BC . #xB5)
    (#x03C0 . #x70) (#x03C3 . #x73) (#x03C4 . #x74) (#x03C6 . #x66) (#x04BB . #x68)
    (#x0589 . #x3A) (#x066A . #x25) (#x2000 . #x20) (#x2001 . #x20) (#x2002 . #x20)
    (#x2003 . #x20) (#x2004 . #x20) (#x2005 . #x20) (#x2006 . #x20) (#x2007 . #xA0)
    (#x2008 . #x20) (#x2009 . #x20) (#x200A . #x20) (#x2010 . #x2D) (#x2011 . #x2D)
    (#x2012 . #x2D) (#x2015 . #x2D) (#x2017 . #x3D) (#x201B . #x27) (#x201F . #x22)
    (#x2024 . #xB7) (#x202F . #xA0) (#x2032 . #x27) (#x2033 . #x22) (#x2035 . #x60)
    (#x2036 . #x22) (#x2044 . #x2F) (#x2070 . #xB0) (#x2074 . #x34) (#x2075 . #x35)
    (#x2076 . #x36) (#x2077 . #x37) (#x2078 . #x38) (#x207F . #x6E) (#x2080 . #x30)
    (#x2081 . #x31) (#x2082 . #x32) (#x2083 . #x33) (#x2084 . #x34) (#x2085 . #x35)
    (#x2086 . #x36) (#x2087 . #x37) (#x2088 . #x38) (#x2089 . #x39) (#x20A1 . #xA2)
    (#x20A4 . #xA3) (#x20A7 . #x50) (#x2102 . #x43) (#x2107 . #x45) (#x210A . #x67)
    (#x210B . #x48) (#x210C . #x48) (#x210D . #x48) (#x210E . #x68) (#x2110 . #x49)
    (#x2111 . #x49) (#x2112 . #x4C) (#x2113 . #x6C) (#x2115 . #x4E) (#x2118 . #x50)
    (#x2119 . #x50) (#x211A . #x51) (#x211B . #x52) (#x211C . #x52) (#x211D . #x52)
    (#x2124 . #x5A) (#x2128 . #x5A) (#x212A . #x4B) (#x212B . #xC5) (#x212C . #x42)
    (#x212D . #x43) (#x212E . #x65) (#x212F . #x65) (#x2130 . #x45) (#x2131 . #x46)
    (#x2133 . #x4D) (#x2134 . #x6F) (#x2205 . #xD8) (#x2212 . #x2D) (#x2213 . #xB1)
    (#x2215 . #x2F) (#x2216 . #x5C) (#x2217 . #x2A) (#x2218 . #xB0) (#x2219 . #xB7)
    (#x221A . #x76) (#x221E . #x38) (#x2223 . #x7C) (#x2229 . #x6E) (#x2236 . #x3A)
    (#x223C . #x7E) (#x2248 . #x2DC) (#x2261 . #x3D) (#x2264 . #x3D) (#x2265 . #x3D)
    (#x226A . #xAB) (#x226B . #xBB) (#x22C5 . #xB7) (#x2302 . #xA6) (#x2303 . #x5E)
    (#x2310 . #xAC) (#x2320 . #x28) (#x2321 . #x29) (#x2329 . #x3C) (#x232A . #x3E)
    (#x2500 . #x2D) (#x2502 . #xA6) (#x250C . #x2B) (#x2510 . #x2B) (#x2514 . #x2B)
    (#x2518 . #x2B) (#x251C . #x2B) (#x2524 . #xA6) (#x252C . #x2D) (#x2534 . #x2D)
    (#x253C . #x2B) (#x2550 . #x2D) (#x2551 . #xA6) (#x2552 . #x2B) (#x2553 . #x2B)
    (#x2554 . #x2B) (#x2555 . #x2B) (#x2556 . #x2B) (#x2557 . #x2B) (#x2558 . #x2B)
    (#x2559 . #x2B) (#x255A . #x2B) (#x255B . #x2B) (#x255C . #x2B) (#x255D . #x2B)
    (#x255E . #xA6) (#x255F . #xA6) (#x2560 . #xA6) (#x2561 . #xA6) (#x2562 . #xA6)
    (#x2563 . #xA6) (#x2564 . #x2D) (#x2565 . #x2D) (#x2566 . #x2D) (#x2567 . #x2D)
    (#x2568 . #x2D) (#x2569 . #x2D) (#x256A . #x2B) (#x256B . #x2B) (#x256C . #x2B)
    (#x2580 . #xAF) (#x2584 . #x5F) (#x2588 . #xA6) (#x258C . #xA6) (#x2590 . #xA6)
    (#x2591 . #xA6) (#x2592 . #xA6) (#x2593 . #xA6) (#x25A0 . #xA6) (#x263C . #xA4)
    (#x2758 . #x7C) (#x3000 . #x20) (#x3008 . #x3C) (#x3009 . #x3E) (#x300A . #xAB)
    (#x300B . #xBB) (#x301A . #x5B) (#x301B . #x5D) (#x30FB . #xB7))
  "CHARACTER . BEST FIT, as Unicode codes: the characters that windows-1252 lacks and for
which Windows has a best fit in it, but the fullwidth forms U+FF01 to U+FF5E. The
whole table, from 256 to 65535: what (ascii (chr CODE)) gives on BricsCAD V25.2 and
V27.1 for Windows at LISPSYS 0 (probe-best-fit-table.lsp, 2026-12-23).")

(defparameter *windows-1252-best-fits*
  (let ((table (make-hash-table)))
    (loop for (code . fit) in +windows-1252-best-fits+
          do (setf (gethash code table) fit))
    (loop for code from #xFF01 to #xFF5E
          unless (= code #xFF1F)        ; the question mark: as without a fit
          do (setf (gethash code table) (- code #xFEE0)))
    table)
  "+WINDOWS-1252-BEST-FITS+ and the fullwidth forms, by code.")

(defun %windows-1252-best-fit (character)
  "The character of windows-1252 that Windows writes for CHARACTER, which
windows-1252 lacks; NIL when it has none (Windows writes \"?\")."
  (let ((fit (gethash (char-code character) *windows-1252-best-fits*)))
    (and fit (code-char fit))))

(defparameter +no-best-fit+ '(#x013F #x0140)
  "Characters the letter rule would fit, which the products write \"?\"
(probe-catalogue-gaps-3.lsp, 2026-12-22).")

(defun %best-fit-base-letter (character)
  "The unaccented letter CHARACTER is built on: its best fit in windows-1252, or
from its Unicode name (\"LATIN CAPITAL LETTER I WITH BREVE\" -> #\\I), or NIL. For
the encodings but windows-1252, whose tables are not measured, and for the
collation. Both SBCL and CCL name characters after Unicode, with underscores or
spaces."
  (let ((name (ignore-errors (char-name character)))
        (fit (%windows-1252-best-fit character)))
    (when fit
      (return-from %best-fit-base-letter fit))
    (when (member (char-code character) +no-best-fit+)
      (return-from %best-fit-base-letter nil))
    (when name
      (let* ((words (uiop:split-string (substitute #\Space #\_ (string-upcase name))
                                       :separator " "))
             (letter (position "LETTER" words :test #'string=)))
        (when (and letter
                   (string= (first words) "LATIN")
                   (< (1+ letter) (length words))
                   (= 1 (length (nth (1+ letter) words)))
                   (member "WITH" words :test #'string=))
          (let ((base (char (nth (1+ letter) words) 0)))
            (if (member "SMALL" words :test #'string=)
                (char-downcase base)
                base)))))))

(defun encoding-replacement-text (character external-format policy)
  "The text written in place of CHARACTER, which EXTERNAL-FORMAT cannot hold,
under POLICY:

  a CHARACTER   that character;
  :LOW-BYTE     the character whose code is the low byte of CHARACTER's code
                (AutoCAD 2022: U+012C -> \",\", U+4E2D -> \"-\"), or \"?\"
                when the target has none;
  :BEST-FIT     the unaccented base letter when the target has it (BricsCAD
                V25 on Windows: U+012C -> \"I\"), else \"?\";
  :ESCAPE       the eight-or-more characters \\U+XXXX (BricsCAD V26 macOS).

Returns a string; NIL when POLICY's substitute does not fit the target either
\(a replacement character the encoding lacks), for the caller to signal."
  (flet ((fits (text) (and (string-encodable-p text external-format) text)))
    (etypecase policy
      (character (fits (string policy)))
      (keyword
       (ecase policy
         (:low-byte
          (let* ((byte (logand (char-code character) #xFF))
                 (decode (single-octet-tables (external-format-base external-format)))
                 (candidate (if decode
                                (aref decode byte)
                                (code-char byte))))
            (or (and candidate (fits (string candidate)))
                "?")))
         (:best-fit
          (let ((base (if (eq :cp1252 (external-format-base external-format))
                          (%windows-1252-best-fit character)
                          (%best-fit-base-letter character))))
            (or (and base (fits (string base)))
                "?")))
         (:escape
          (format nil "\\U+~4,'0X" (char-code character))))))))
