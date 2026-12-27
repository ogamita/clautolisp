(in-package #:clautolisp.drawing)

;;;; code-pages.lisp -- the texts of DXF files before release 2007.
;;;;
;;;; $DWGCODEPAGE names the page that the bytes of such a file are to be read by; \U+XXXX is a character that the page
;;;; lacks, \M+NXXXX one of a page of two bytes. AutoCAD 2022 reads a file of any page, takes the page of the system for a
;;;; name it does not know or that is missing, and writes them all in the page of the system, ANSI_1252 for a western one;
;;;; BricsCAD V27 reads them alike, and writes them in the page that the drawing came in (probe-code-pages, 2026-12-26).
;;;; The tables are in code-page-tables.lisp.

(defvar *dxf-code-page* nil
  "The page, as CODE-PAGE-NAMED gives it, of the DXF file being read; NIL for a file in UTF-8 and outside of one.")

(defparameter +default-code-page+ "ANSI_1252")

(defvar *read-as-autocad-p* (constantly nil)
  "Tells whether files are to be read as AutoCAD does, the host asking its dialect: without the pages that only BricsCAD
knows, and with the escapes \\U+XXXX also in files of 2007 and later, where BricsCAD leaves them as they are.")

(defparameter *code-page-synonyms*
  '(("DOS932" . "ANSI_932") ("BIG5" . "ANSI_950") ("GB2312" . "ANSI_936") ("KSC5601" . "ANSI_949") ("JOHAB" . "ANSI_1361"))
  "Other names of pages.")

(defun %code-page-entry (name)
  "The entry of the page NAME in its table, and whether it is one of two bytes."
  (let* ((name (if (stringp name) (string-trim " " name) ""))
         (name (or (cdr (assoc name *code-page-synonyms* :test #'string-equal)) name))
         (single (or (assoc name *single-byte-pages* :test #'string-equal)
                     (and (not (funcall *read-as-autocad-p*)) (assoc name *other-single-byte-pages* :test #'string-equal)))))
    (if single
        (values single nil)
        (values (assoc name *double-byte-pages* :test #'string-equal) t))))

(defun code-page-p (name)
  "Whether NAME is the name of a page of the tables."
  (and (%code-page-entry name) t))

(defun code-page-named (name)
  "The page NAME: its name, its characters for the bytes from 128 on, NIL for a page of two bytes, and the rows of these
by their first byte. ANSI_1252 for a name that says nothing."
  (multiple-value-bind (entry doublep) (%code-page-entry name)
    (cond ((null entry) (code-page-named +default-code-page+))
          (doublep (list (first entry) nil (rest entry)))
          (t (list (first entry) (cdr entry) nil)))))

(defun %code-page-character (row index code)
  "The character at INDEX of ROW, NIL for none, or the one of the number CODE where the page has none, as BricsCAD V27
reads it (AutoCAD 2022 makes a question mark of those above 159)."
  (let ((char (and row (< -1 index (length row)) (char row index))))
    (if (and char (char/= char (code-char #xFFFD))) char (code-char code))))

(defun %lone-byte-character (name code)
  "The character of a byte alone in the page of two bytes NAME."
  (code-char (cond ((and (equal name "ANSI_932") (<= #xA1 code #xDF)) (+ code (- #xFF61 #xA1)))
                   ((and (equal name "ANSI_936") (= code #x80)) #x20AC)
                   (t code))))

(defun %plain-text-p (string)
  (every (lambda (char) (< (char-code char) 128)) string))

(defun %lead-byte-p (name code)
  "Whether the byte CODE begins a pair in the page NAME."
  (cond ((equal name "ANSI_932") (or (<= #x81 code #x9F) (<= #xE0 code #xFC)))
        ((equal name "ANSI_1361") (or (<= #x84 code #xD3) (<= #xD8 code #xDE) (<= #xE0 code #xF9)))
        (t (<= #x81 code #xFE))))

(defun %paired-character (page lead trail)
  "The character that the bytes LEAD and TRAIL are in PAGE, one of two bytes, or NIL."
  (let ((char (and (<= #x31 trail) (%code-page-character (cdr (assoc lead (third page))) (- trail #x31) #xFFFD))))
    (and char (char/= char (code-char #xFFFD)) char)))

(defparameter *escaped-pages* '("ANSI_932" "ANSI_950" "ANSI_949" "ANSI_1361" "ANSI_936")
  "The pages of \\M+1XXXX to \\M+5XXXX.")

(defun decode-code-page (string page)
  "The text that STRING, whose characters are the bytes of a file, is in PAGE. Two bytes that are no character stay as
\\M+NXXXX, as on BricsCAD V27."
  (destructuring-bind (name single) (subseq page 0 2)
    (cond ((%plain-text-p string) string)
          (single
           (map 'string (lambda (char &aux (code (char-code char)))
                          (if (<= 128 code 255) (%code-page-character single (- code 128) code) char))
                string))
          (t (with-output-to-string (out)
               (loop with at = 0
                     while (< at (length string))
                     do (let* ((code (char-code (char string at)))
                               (next (and (%lead-byte-p name code) (< (1+ at) (length string)) (char-code (char string (1+ at)))))
                               (char (and next (%paired-character page code next))))
                          (cond (char (write-char char out))
                                ((and next (<= 128 next))
                                 (format out "\\M+~D~2,'0X~2,'0X" (1+ (position name *escaped-pages* :test #'equal)) code next))
                                (t (write-char (if (< code 128) (code-char code) (%lone-byte-character name code)) out)
                                   (setf next nil)))
                          (incf at (if next 2 1)))))))))

(defvar *double-byte-codes* '()
  "By name of a page of two bytes, a table of the bytes of its characters, made at the first use.")

(defun %double-byte-codes (page)
  (destructuring-bind (name single rows) page
    (declare (ignore single))
    (or (cdr (assoc name *double-byte-codes* :test #'equal))
        (let ((codes (make-hash-table)))
          ;; two rows of the Japanese page and two characters of the one of Taiwan repeat others, which Windows writes
          (flet ((late-p (lead trail)
                   (if (equal name "ANSI_932")
                       (<= #xED lead #xEE)
                       (and (equal name "ANSI_950") (= lead #xA2) (or (= trail #xCC) (= trail #xCE))))))
            (dolist (latep '(nil t))
              (loop for (lead . row) in rows
                    do (loop for char across row and trail from #x31
                               unless (or (not (eq latep (late-p lead trail))) (char= char (code-char #xFFFD)) (gethash char codes))
                               do (setf (gethash char codes) (+ (ash lead 8) trail))))))
          (loop for code from 128 to 255
                for char = (%lone-byte-character name code)
                unless (= code (char-code char)) do (setf (gethash char codes) code))
          (push (cons name codes) *double-byte-codes*)
          codes))))

(defun %code-page-bytes (char page)
  "The bytes of CHAR, not one of ASCII, in PAGE, as a number; NIL when it has none."
  (let ((single (second page)) (code (char-code char)))
    (cond ((= code #xFFFD) nil)
          ((null single) (or (gethash char (%double-byte-codes page)) (and (< code #xA0) code)))
          (t (let ((at (position char single)))
               (cond (at (+ 128 at))
                     ;; a byte that has no character stood for its number
                     ((and (<= code 255) (char= (char single (- code 128)) (code-char #xFFFD))) code)))))))

(defun encode-code-page (string page)
  "STRING with the bytes, each a character, that stand for it in PAGE, and \\U+XXXX for what the page lacks."
  (if (%plain-text-p string)
      string
      (with-output-to-string (out)
        (loop for char across string
              for code = (char-code char)
              for bytes = (and (<= 128 code) (%code-page-bytes char page))
              do (flet ((escape (code) (format out "\\U+~4,'0X" code)))
                   (cond ((< code 128) (write-char char out))
                         ((null bytes)
                          (if (< code #x10000)
                              (escape code)
                              ;; two halves, as in UTF-16
                              (let ((rest (- code #x10000)))
                                (escape (+ #xD800 (ash rest -10)))
                                (escape (+ #xDC00 (logand rest #x3FF))))))
                         (t (when (< 255 bytes) (write-char (code-char (ash bytes -8)) out))
                            (write-char (code-char (logand bytes #xFF)) out))))))))

(defun %hexadecimal-at (string at)
  "The number that the four characters at AT of STRING say in hexadecimal, or NIL."
  (and (<= (+ at 4) (length string))
       (loop for i from at below (+ at 4) always (digit-char-p (char string i) 16))
       (parse-integer string :start at :end (+ at 4) :radix 16)))

(defun %escaped-character (string at)
  "The character that a \\U+XXXX or \\M+NXXXX at AT of STRING stands for, and the place after it; NIL when there is none."
  (flet ((says (text) (string= text string :start2 at :end2 (min (length string) (+ at (length text))))))
    (cond ((says "\\U+")
           (let* ((code (%hexadecimal-at string (+ at 3)))
                  (end (+ at 7))
                  (low (and code (<= #xD800 code #xDBFF) (< (+ end 6) (length string))
                            (string= "\\U+" string :start2 end :end2 (+ end 3))
                            (%hexadecimal-at string (+ end 3)))))
             (cond ((null code) nil)
                   ((and low (<= #xDC00 low #xDFFF))
                    (values (code-char (+ #x10000 (ash (- code #xD800) 10) (- low #xDC00))) (+ end 7)))
                   ((<= #xD800 code #xDFFF) (values (code-char #xFFFD) end))
                   (t (values (or (code-char code) (code-char #xFFFD)) end)))))
          ((and (says "\\M+") (< (+ at 7) (length string)))
           (let* ((at-page (position (char string (+ at 3)) "12345"))
                  (code (and at-page (%hexadecimal-at string (+ at 4))))
                  (page (and code (code-page-named (nth at-page *escaped-pages*))))
                  (char (cond ((null code) nil)
                              ((< code 128) (code-char code))
                              ((< code 256) (%lone-byte-character (first page) code))
                              (t (%paired-character page (ash code -8) (logand code #xFF))))))
             (and char (values char (+ at 8))))))))

(defun decode-character-escapes (string)
  "STRING with the character for each \\U+XXXX and \\M+NXXXX."
  (if (not (or (search "\\U+" string) (search "\\M+" string)))
      string
      (with-output-to-string (out)
        (loop with at = 0
              while (< at (length string))
              do (multiple-value-bind (char end) (and (char= #\\ (char string at)) (%escaped-character string at))
                   (write-char (or char (char string at)) out)
                   (setf at (or end (1+ at))))))))
