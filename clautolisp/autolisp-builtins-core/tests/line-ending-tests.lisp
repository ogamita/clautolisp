(in-package #:clautolisp.autolisp-builtins-core.tests)

(in-suite autolisp-builtins-core-suite)

;;;; Line-ending conventions of text files (deferred-windows-text-files-crlf).
;;;;
;;;; The inputs are those of errno-eol-probe.lsp section I; the expected
;;;; :MSVCRT answers and the written bytes are what BricsCAD V25.2 and V27.1
;;;; Windows gave on 2026-12-14, the :LF / :CRLF / :CR ones pjb's
;;;; specification of the -unix / -dos / -mac suffixes.

(defparameter *line-ending-inputs*
  '((:crlf   97 13 10 98 13 10)
    (:cr     97 13 98 13)
    (:lf     97 10 98 10)
    (:crcrlf 97 13 13 10 98)
    (:mixed  97 10 98 13 10 99 13 100)))

(defun %le-input-stream (octets newline)
  "A NEWLINE stream over OCTETS (codes below 128, one character each)."
  (clautolisp.autolisp-reader.internal:wrap-line-ending-stream
   (make-string-input-stream (map 'string #'code-char octets)) :input newline))

(defun %le-codes (input newline)
  (let ((stream (%le-input-stream (rest (assoc input *line-ending-inputs*)) newline)))
    (loop for character = (read-char stream nil nil)
          while character collect (char-code character))))

(defun %le-lines (input newline)
  (let ((stream (%le-input-stream (rest (assoc input *line-ending-inputs*)) newline)))
    (loop for line = (read-line stream nil nil)
          while line collect (map 'list #'char-code line))))

(test line-ending-reading-conventions
  ;; -dos: only CR LF ends a line; a lone CR or LF is kept.
  (is (equal '(97 10 98 10 99 13 100) (%le-codes :mixed :crlf)))
  (is (equal '((97 10 98) (99 13 100)) (%le-lines :mixed :crlf)))
  (is (equal '((97 13 98 13)) (%le-lines :cr :crlf)))
  (is (equal '((97 13) (98)) (%le-lines :crcrlf :crlf)))
  ;; -mac: only CR ends a line; a LF is kept.
  (is (equal '((97 10 98) (10 99) (100)) (%le-lines :mixed :cr)))
  (is (equal '((97) (98)) (%le-lines :cr :cr)))
  ;; the C runtime's text mode: CR LF and LF end a line, a lone CR is kept.
  (is (equal '(97 10 98 10) (%le-codes :crlf :msvcrt)))
  (is (equal '(97 13 98 13) (%le-codes :cr :msvcrt)))
  (is (equal '(97 13 10 98) (%le-codes :crcrlf :msvcrt)))
  (is (equal '(97 10 98 10 99 13 100) (%le-codes :mixed :msvcrt)))
  (is (equal '((97) (98) (99 13 100)) (%le-lines :mixed :msvcrt)))
  ;; -unix is the host stream itself: lines end at LF, a CR is kept.
  (is (eq *standard-input*
          (clautolisp.autolisp-reader.internal:wrap-line-ending-stream
           *standard-input* :input :lf))))

(test line-ending-unread-char-gives-back-the-line-end
  (let ((stream (%le-input-stream '(97 13 10 98) :crlf)))
    (is (char= #\a (read-char stream)))
    (is (char= #\Newline (read-char stream)))
    (unread-char #\Newline stream)
    (is (equal '("" "b") (list (read-line stream) (read-line stream))))))

(test line-ending-suffixes-name-a-convention
  (flet ((split (name)
           (multiple-value-list (clautolisp.autolisp-runtime:split-line-ending-suffix name))))
    (is (equal '("UTF-8" :crlf) (split "UTF-8-dos")))
    (is (equal '("UTF-8" :crlf) (split "UTF-8-CRLF")))
    (is (equal '("cp1252" :lf) (split "cp1252-unix")))
    (is (equal '("cp1252" :lf) (split "cp1252-lf")))
    (is (equal '("UTF-8" :cr) (split "UTF-8-mac")))
    (is (equal '("UTF-8" :cr) (split "UTF-8-cr")))
    (is (equal '("MAC-ROMAN" nil) (split "MAC-ROMAN")))
    (is (equal '("-dos" nil) (split "-dos"))))
  (is (equal '(:utf-8 :newline :crlf)
             (clautolisp.autolisp-builtins-core::normalize-encoding-name "utf8-dos")))
  (is (equal '(:utf-8 :newline :cr)
             (clautolisp.autolisp-runtime:parse-locale-encoding-string "UTF-8-mac"))))

(defun %le-temp-path ()
  (namestring (merge-pathnames (format nil "clautolisp-le-~D.txt" (random 1000000))
                               (uiop:temporary-directory))))

(defun %le-write-octets (path octets)
  (with-open-file (out path :direction :output :element-type '(unsigned-byte 8)
                            :if-exists :supersede)
    (write-sequence (coerce octets '(vector (unsigned-byte 8))) out)))

(defun %le-file-octets (path)
  (with-open-file (in path :element-type '(unsigned-byte 8))
    (loop for byte = (read-byte in nil nil) while byte collect byte)))

(defun %le-al (dialect form)
  (let ((clautolisp.autolisp-runtime:*enc-diagnostic-stream* (make-broadcast-stream))
        (*error-output* (make-broadcast-stream)))
    (reset-autolisp-symbol-table)
    (%al (format nil "(progn (setq *AUTOLISP-DIALECT* '~A) ~A)" dialect form))))

(defun %le-read-lines (dialect octets &optional (mode "r") encoding)
  "The lines (as lists of codes) READ-LINE gives on a file of OCTETS opened
with MODE [and ENCODING] under DIALECT."
  (let ((path (%le-temp-path)))
    (unwind-protect
         (progn
           (%le-write-octets path octets)
           (let ((lines (%le-al dialect
                                (format nil "(setq f (open ~S ~S~@[ ~S~]) l nil)
                                             (while (setq x (read-line f)) (setq l (cons x l)))
                                             (close f) (reverse l)"
                                        path mode encoding))))
             (mapcar (lambda (line) (map 'list #'char-code (autolisp-string-value line)))
                     lines)))
      (ignore-errors (delete-file path)))))

(defun %le-written-octets (dialect body &optional (mode "w") encoding)
  "The octets a file opened with MODE [and ENCODING] under DIALECT holds after
BODY (AutoLISP text writing to F)."
  (let ((path (%le-temp-path)))
    (unwind-protect
         (progn
           (%le-al dialect (format nil "(setq f (open ~S ~S~@[ ~S~])) ~A (close f)"
                                   path mode encoding body))
           (%le-file-octets path))
      (ignore-errors (delete-file path)))))

(test bricscad-windows-reads-and-writes-text-files-as-the-c-runtime
  "BricsCAD V25.2 / V27.1 Windows, errno-eol-probe.lsp sections I and J
\(2026-12-14): CR LF and LF end a line, READ-LINE cuts its line at the first
CR, and a newline is written CR LF."
  (is (equal '((97) (98)) (%le-read-lines "bricscad-v27" '(97 13 10 98 13 10))))
  (is (equal '((97)) (%le-read-lines "bricscad-v27" '(97 13 98 13))))
  (is (equal '((97) (98) (99)) (%le-read-lines "bricscad-v27" '(97 10 98 13 10 99 13 100))))
  (is (equal '((97) (98) (99))
             (%le-read-lines "bricscad-v25" '(97 10 98 13 10 99 13 100) "r,ccs=UTF-8")))
  (is (equal '(97 13 10 98 13 99)
             (%le-written-octets "bricscad-v27"
                                 "(write-char 97 f) (write-char 10 f) (write-char 98 f)
                                  (write-char 13 f) (write-char 99 f)")))
  (is (equal '(120 13 10 121 13 10)
             (%le-written-octets "bricscad-v27" "(write-line \"x\" f) (write-line \"y\" f)")))
  (is (equal '(#xEF #xBB #xBF 13 10 34 97 34 32 122)
             (%le-written-octets "bricscad-v27" "(print \"a\" f) (princ \"z\" f)" "w,ccs=UTF-8")))
  ;; a binary mode translates nothing
  (is (equal '(120 10)
             (%le-written-octets "bricscad-v27" "(write-line \"x\" f)" "wb"))))

(test clautolisp-line-endings-follow-the-platform-or-the-suffix
  "The clautolisp dialect writes the platform's line end, and a -dos / -mac /
-unix suffix on the encoding forces one, reading as writing."
  (is (equal (if (uiop:os-windows-p) '(120 13 10) '(120 10))
             (%le-written-octets "clautolisp" "(write-line \"x\" f)")))
  (is (equal '(120 13 10)
             (%le-written-octets "clautolisp" "(write-line \"x\" f)" "w" "UTF-8-dos")))
  (is (equal '(120 13)
             (%le-written-octets "clautolisp" "(write-line \"x\" f)" "w" "UTF-8-mac")))
  (is (equal '(120 10)
             (%le-written-octets "clautolisp" "(write-line \"x\" f)" "w" "UTF-8-unix")))
  (is (equal '((97 10 98) (99 13 100))
             (%le-read-lines "clautolisp" '(97 10 98 13 10 99 13 100) "r" "UTF-8-dos")))
  (is (equal '((97 10 98) (10 99) (100))
             (%le-read-lines "clautolisp" '(97 10 98 13 10 99 13 100) "r" "UTF-8-mac")))
  (is (equal '((97) (98 13) (99 13 100))
             (%le-read-lines "clautolisp" '(97 10 98 13 10 99 13 100) "r" "UTF-8-unix"))))
