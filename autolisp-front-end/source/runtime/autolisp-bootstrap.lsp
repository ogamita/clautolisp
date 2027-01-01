(setq *AUTOLISP_SRCHPATH_RESTORED* nil)

(defun autolisp-bootstrap-append-line (alfe--path alfe--text / alfe--f)
  (if (and (= (type alfe--path) 'STR)
           (/= alfe--path ""))
    (progn
      (setq alfe--f (open alfe--path "a"))
      (if alfe--f
        (progn
          (write-line alfe--text alfe--f)
          (close alfe--f))))))

(defun autolisp-bootstrap-write-line (alfe--path alfe--text / alfe--f)
  (if (and (= (type alfe--path) 'STR)
           (/= alfe--path ""))
    (progn
      (setq alfe--f (open alfe--path "w"))
      (if alfe--f
        (progn
          (write-line alfe--text alfe--f)
          (close alfe--f))))))

(defun autolisp-bootstrap-render-error (alfe--err / alfe--msg)
  (cond
    ((and (= (type alfe--err) 'STR)
          (/= alfe--err ""))
     alfe--err)
    ((and (not (vl-catch-all-error-p
                 (setq alfe--msg (vl-catch-all-apply 'vl-catch-all-error-message
                                               (list alfe--err)))))
          ;; AutoCAD answers NIL for some caught errors (BricsCAD ""):
          ;; neither may reach the strcat in autolisp-bootstrap-mark-fatal.
          (= (type alfe--msg) 'STR)
          (/= alfe--msg ""))
     alfe--msg)
    (T
     "<bootstrap failure>")))

;; (alfe-catch-all-message E) -- the message of the caught error object E
;; (a vl-catch-all-apply result that satisfied vl-catch-all-error-p), or
;; the fixed text "the engine supplied no message" when the host has none.
;;
;; AutoCAD 2022 answers NIL from vl-catch-all-error-message for some
;; caught errors (vl-exit-with-error / vl-exit-with-value outside a VLX,
;; jobs 17398575920 / 17398575921); BricsCAD answers "". A NIL there made
;; the request evaluator report a FAILED request as DONE OK, and made
;; every (strcat "ERROR ..." message) fail inside its own error path.
;; Every site that needs the message as a string goes through here; the
;; empty string is mapped to the same text, which is what autolisp-raise
;; and autolisp-request-failure-text already showed for it, and that text
;; is one autolisp-vague-error-message-p recognises, so a failed request
;; still names its form. Defined here, in the first file loaded on the
;; CAD; run-common.lsp emits the same defun before it loads this file,
;; for its own bootstrap-load diagnostics. See
;; issues/open/alfe-cad-nil-catch-all-message.issue.
(defun alfe-catch-all-message (alfe--e / alfe--m)
  (setq alfe--m (vl-catch-all-error-message alfe--e))
  (if (and (= (type alfe--m) 'STR) (/= alfe--m ""))
    alfe--m
    "the engine supplied no message"))

(defun autolisp-bootstrap-mark-fatal (alfe--phase alfe--err / alfe--msg)
  (setq alfe--msg (autolisp-bootstrap-render-error alfe--err))
  (autolisp-bootstrap-append-line *AUTOLISP_ERRFILE*
                                  (strcat "ERROR " alfe--phase ": " alfe--msg))
  (autolisp-bootstrap-write-line *AUTOLISP_STATUSFILE* "1")
  (autolisp-bootstrap-write-line *AUTOLISP_PROTOCOL_STATUSFILE*
                                 (strcat "FAILED " alfe--phase))
  ;; Quit WITHOUT SAVING, as autolisp-host-quit does -- written out here
  ;; because this runs when the bootstrap failed, maybe before that
  ;; function was even defined. Answering QUIT's "Save changes?" with Y
  ;; (as this did) saved what the failed run had modified, or opened the
  ;; Save As dialog on an unattended runner.
  (if *AUTOLISP_QUIT_ON_FINISH*
    (progn
      (vl-catch-all-apply 'setvar (list "FILEDIA" 0))
      ;; A lambda: (vl-catch-all-apply 'command ...) is an error on BricsCAD,
      ;; and one that is not even caught on AutoCAD.
      (vl-catch-all-apply
        '(lambda ()
           (if (= 0 (getvar "DBMOD"))
             (command "_.QUIT")
             (command "_.QUIT" "_N")))
        nil)))
  1)

(defun autolisp-write-line (alfe--path alfe--text / alfe--f)
  (setq alfe--f (open alfe--path "a"))
  (if alfe--f
    (progn
      (write-line alfe--text alfe--f)
      (close alfe--f))))

(defun autolisp-reset-file (alfe--path / alfe--f)
  (setq alfe--f (open alfe--path "w"))
  (if alfe--f (close alfe--f)))

(defun autolisp-slurp-file (alfe--path / alfe--f alfe--line alfe--acc)
  (setq alfe--f (open alfe--path "r"))
  (if (not alfe--f)
    ""
    (progn
      (setq alfe--acc "")
      (while (setq alfe--line (read-line alfe--f))
        (setq alfe--line (vl-string-translate "\r" "" alfe--line))
        (if (= alfe--acc "")
          (setq alfe--acc alfe--line)
          (setq alfe--acc (strcat alfe--acc "\n" alfe--line))))
      (close alfe--f)
      alfe--acc)))

(defun autolisp-str (alfe--obj)
  (if (= (type alfe--obj) 'STR)
    alfe--obj
    (autolisp-render alfe--obj)))

(defun autolisp-render (alfe--obj / alfe--rendered)
  (setq alfe--rendered (vl-catch-all-apply 'vl-princ-to-string (list alfe--obj)))
  (if (vl-catch-all-error-p alfe--rendered)
    "<unprintable>"
    alfe--rendered))

(defun autolisp-set-status (alfe--code / alfe--f)
  (setq alfe--f (open *AUTOLISP_STATUSFILE* "w"))
  (if alfe--f
    (progn
      (write-line (itoa alfe--code) alfe--f)
      (close alfe--f)))
  alfe--code)

(defun autolisp-set-status-text (alfe--text / alfe--f)
  (setq alfe--f (open *AUTOLISP_STATUSFILE* "w"))
  (if alfe--f
    (progn
      (write-line alfe--text alfe--f)
      (close alfe--f)))
  alfe--text)

(defun autolisp-log-out (alfe--text)
  (autolisp-write-line *AUTOLISP_OUTFILE* alfe--text))

(defun autolisp-log-err (alfe--text)
  (autolisp-write-line *AUTOLISP_ERRFILE* alfe--text))

(defun autolisp-safe-getvar (alfe--name / alfe--value)
  (setq alfe--value (vl-catch-all-apply 'getvar (list alfe--name)))
  (if (vl-catch-all-error-p alfe--value)
    ""
    (autolisp-str alfe--value)))

(defun autolisp-write-runtime-info (/ alfe--f)
  (setq alfe--f (open *AUTOLISP_PROTOCOL_INFOFILE* "w"))
  (if alfe--f
    (progn
      (write-line (autolisp-safe-getvar "PRODUCT") alfe--f)
      (write-line (autolisp-safe-getvar "ACADVER") alfe--f)
      (write-line (autolisp-safe-getvar "PROGRAM") alfe--f)
      (close alfe--f)))
  nil)

(defun autolisp-stdout-prefix ()
  "<<<AUTOLISP-STDOUT>>>")

(defun autolisp-escape-string (alfe--text / alfe--idx alfe--len alfe--ch alfe--acc)
  (setq alfe--idx 1)
  (setq alfe--len (strlen alfe--text))
  (setq alfe--acc "")
  (while (<= alfe--idx alfe--len)
    (setq alfe--ch (substr alfe--text alfe--idx 1))
    (if (= alfe--ch "\\")
      (setq alfe--acc (strcat alfe--acc "\\\\"))
      (if (= alfe--ch "\"")
        (setq alfe--acc (strcat alfe--acc "\\\""))
        (setq alfe--acc (strcat alfe--acc alfe--ch))))
    (setq alfe--idx (+ alfe--idx 1)))
  alfe--acc)

(defun autolisp-readable-text (alfe--obj / alfe--acc alfe--first alfe--tail alfe--rest)
  (cond
    ((null alfe--obj)
     "nil")
    ((= (type alfe--obj) 'STR)
     (strcat "\"" (autolisp-escape-string alfe--obj) "\""))
    ((listp alfe--obj)
     ;; Walk the list with an improper-tail guard. A proper list
     ;; ends with NIL, terminator stays a plain closing paren; a
     ;; dotted pair like `[1 . 2]' or improper tail like
     ;; `[1 2 . 3]' ends with a non-NIL non-cons, and we emit a
     ;; ` . X' before the closing paren so the rendered text is
     ;; read-equal to the original. Without this guard the loop
     ;; tried CAR on a tail integer and signalled `bad argument
     ;; type', which became user-visible after alfe 1.1.13 routed
     ;; eval through the file-load path -- mapcar+lambda bodies
     ;; returning cons cells via cons of two atoms produce dotted
     ;; pairs that the printer crashed on.
     (setq alfe--acc "(")
     (setq alfe--first T)
     (setq alfe--tail alfe--obj)
     (while alfe--tail
       (if alfe--first
         (setq alfe--first nil)
         (setq alfe--acc (strcat alfe--acc " ")))
       (setq alfe--acc (strcat alfe--acc (autolisp-readable-text (car alfe--tail))))
       (setq alfe--rest (cdr alfe--tail))
       (cond
         ((null alfe--rest)
           (setq alfe--tail nil))
         ((listp alfe--rest)
           (setq alfe--tail alfe--rest))
         (T
           (setq alfe--acc (strcat alfe--acc " . " (autolisp-readable-text alfe--rest)))
           (setq alfe--tail nil))))
     (strcat alfe--acc ")"))
    (T
     (autolisp-render alfe--obj))))

(defun autolisp-stdout-text (alfe--obj)
  (autolisp-readable-text alfe--obj))

;; --- Printing a form back as SOURCE, losslessly ---------------------------
;;
;; alfe-cad-transport-rounds-reals: autolisp-readable-text renders an atom
;; with vl-princ-to-string, which is right for what a program PRINTS (the
;; user sees the digits the CAD's own princ would show) and wrong for SOURCE
;; that the CAD will read again: PRINC of a REAL keeps 6 significant digits on
;; AutoCAD (1.5707963267948966 -> 1.5708) and 14 on BricsCAD. A form that has
;; to be written back as text (alfe-eval.lsp, when a normaliser rewrote it)
;; goes through autolisp-form-source-text instead, which prints every REAL
;; with as many digits as it takes to read back to the SAME double.
;;
;; The candidates are tried shortest first, and each is CHECKED in the CAD
;; itself by reading it back -- the CAD's reader is the one that will read the
;; file, so its verdict is the one that counts:
;;   1. the plain princ text (3.0, 0.5: kept as the user would write them);
;;   2. (rtos x 1 16): scientific. Every CAD stops at 16 significant digits
;;      here, whatever the precision asked (measured on AutoCAD 2022,
;;      BricsCAD V25 and V27), and many doubles need 17. AutoCAD's is also
;;      off by a few units of the 16th digit, and stops at the exponent 99;
;;   3. (rtos x 2 16): decimal, for a CAD whose reader would not take 2;
;;   4. 17 digits computed from the value and corrected with what the reader
;;      makes of them (autolisp-real-17-digits-text): any magnitude.
;; RTOS output depends on DIMZIN (its zero-suppression bits can drop the
;; leading zero, ".5", or the trailing ones, "3" for 3.0), so it is normalised
;; to always carry a digit before and after the point; a REAL stays a REAL.
;; When no candidate reads back exactly, the readable one with the most
;; digits is used, and failing that the plain text: never worse than before.

;; The REAL that TEXT reads as, or NIL when it reads as anything else or
;; does not read at all.
(defun autolisp-real-text-value (alfe--text / alfe--r)
  (setq alfe--r (vl-catch-all-apply 'read (list alfe--text)))
  (if (and (not (vl-catch-all-error-p alfe--r)) (= (type alfe--r) 'REAL))
    alfe--r
    nil))

(defun autolisp-real-text-reads-back-p (alfe--text alfe--x / alfe--r)
  (setq alfe--r (autolisp-real-text-value alfe--text))
  (and alfe--r (= alfe--r alfe--x)))

;; Undo what DIMZIN's zero suppression does to RTOS output: ".5" -> "0.5",
;; "-.5" -> "-0.5", "3" -> "3.0", "3." -> "3.0", "1E+00" -> "1.0E+00".
(defun autolisp-real-text-normalize (alfe--text / alfe--epos alfe--mant alfe--expo)
  (cond
    ((= (substr alfe--text 1 1) ".") (setq alfe--text (strcat "0" alfe--text)))
    ((= (substr alfe--text 1 2) "-.") (setq alfe--text (strcat "-0" (substr alfe--text 2)))))
  (setq alfe--epos (vl-string-search "E" (strcase alfe--text)))
  (if alfe--epos
    (progn
      (setq alfe--mant (substr alfe--text 1 alfe--epos))
      (setq alfe--expo (substr alfe--text (+ alfe--epos 1))))
    (progn
      (setq alfe--mant alfe--text)
      (setq alfe--expo "")))
  (cond
    ((not (vl-string-search "." alfe--mant)) (setq alfe--mant (strcat alfe--mant ".0")))
    ((= (substr alfe--mant (strlen alfe--mant)) ".") (setq alfe--mant (strcat alfe--mant "0"))))
  (strcat alfe--mant alfe--expo))

;; (rtos X MODE 16), normalised, or NIL when RTOS refuses.
(defun autolisp-real-rtos-text (alfe--x alfe--mode / alfe--s)
  (setq alfe--s (vl-catch-all-apply 'rtos (list alfe--x alfe--mode 16)))
  (if (or (vl-catch-all-error-p alfe--s) (/= (type alfe--s) 'STR) (= alfe--s ""))
    nil
    (autolisp-real-text-normalize alfe--s)))

;; N, a non-negative integer, in WIDTH digits.
(defun autolisp-zero-padded (alfe--n alfe--width / alfe--s)
  (setq alfe--s (itoa alfe--n))
  (while (< (strlen alfe--s) alfe--width)
    (setq alfe--s (strcat "0" alfe--s)))
  alfe--s)

;; Scientific text with 17 significant digits that reads back to the REAL X
;; (not zero), or NIL when none is found. The digits are held as two integers,
;; HI (8 digits) and LO (9 digits), since AutoLISP integers have 32 bits. The
;; first ones come from dividing X by its power of ten, which may be off by a
;; few units; the difference between X and what the text reads as then tells
;; by how many, and the next text is right.
(defun autolisp-real-17-digits-text (alfe--x / alfe--abs alfe--e alfe--m alfe--hi alfe--lo
                                     alfe--k alfe--text alfe--y alfe--try alfe--res)
  (setq alfe--abs (abs alfe--x))
  (setq alfe--e (fix (/ (log alfe--abs) (log 10.0))))
  (setq alfe--m (/ alfe--abs (expt 10.0 alfe--e)))
  (cond
    ((< alfe--m 1.0) (setq alfe--e (- alfe--e 1)) (setq alfe--m (* alfe--m 10.0)))
    ((>= alfe--m 10.0) (setq alfe--e (+ alfe--e 1)) (setq alfe--m (/ alfe--m 10.0))))
  (setq alfe--hi (fix (* alfe--m 1.0e7)))
  (setq alfe--lo (fix (* (- (* alfe--m 1.0e7) alfe--hi) 1.0e9)))
  (setq alfe--try 0)
  (while (and (null alfe--res) (< alfe--try 6))
    (cond
      ((< alfe--lo 0) (setq alfe--lo (+ alfe--lo 1000000000)) (setq alfe--hi (- alfe--hi 1)))
      ((>= alfe--lo 1000000000) (setq alfe--lo (- alfe--lo 1000000000)) (setq alfe--hi (+ alfe--hi 1))))
    (cond
      ((>= alfe--hi 100000000)
       ;; 9.99... rounded up to 10: the digits after the first are zeros.
       (setq alfe--hi 10000000)
       (setq alfe--lo 0)
       (setq alfe--e (+ alfe--e 1)))
      ((< alfe--hi 10000000)
       (setq alfe--hi 99999999)
       (setq alfe--lo 999999999)
       (setq alfe--e (- alfe--e 1))))
    (setq alfe--text (strcat (if (minusp alfe--x) "-" "")
                             (substr (itoa alfe--hi) 1 1) "." (substr (itoa alfe--hi) 2)
                             (autolisp-zero-padded alfe--lo 9)
                             "E" (if (minusp alfe--e) "-" "+")
                             (autolisp-zero-padded (abs alfe--e) 2)))
    (setq alfe--y (autolisp-real-text-value alfe--text))
    (cond
      ((null alfe--y) (setq alfe--try 6))
      ((= alfe--y alfe--x) (setq alfe--res alfe--text))
      (T
       ;; In units of the 17th digit.
       (setq alfe--k (* (/ (- (abs alfe--x) (abs alfe--y)) alfe--abs) alfe--m 1.0e16))
       (cond
         ((> (abs alfe--k) 9.0e8) (setq alfe--try 6))
         ((< (abs alfe--k) 1.0) (setq alfe--k (if (minusp alfe--k) -1 1)))
         (T (setq alfe--k (fix alfe--k))))
       (if (< alfe--try 6) (setq alfe--lo (+ alfe--lo alfe--k)))))
    (setq alfe--try (+ alfe--try 1)))
  alfe--res)

;; T when the REAL X is a negative zero. = cannot tell -0.0 from 0.0, but
;; ATAN (atan2) can: (atan -0.0 -1.0) is -pi, (atan 0.0 -1.0) is +pi.
(defun autolisp-real-negative-zero-p (alfe--x / alfe--r)
  (and (= alfe--x 0.0)
       (progn
         (setq alfe--r (vl-catch-all-apply 'atan (list alfe--x -1.0)))
         (and (not (vl-catch-all-error-p alfe--r)) (minusp alfe--r)))))

;; Source text for the REAL X that reads back to X itself.
(defun autolisp-real-source-text (alfe--x / alfe--plain alfe--sci alfe--dec alfe--fine)
  (setq alfe--plain (autolisp-render alfe--x))
  (cond
    ;; Zero: every candidate reads back = to it whatever its sign, so the
    ;; sign is decided here (RTOS drops it on some hosts).
    ((= alfe--x 0.0) (if (autolisp-real-negative-zero-p alfe--x) "-0.0" "0.0"))
    ((autolisp-real-text-reads-back-p alfe--plain alfe--x) alfe--plain)
    ((and (setq alfe--sci (autolisp-real-rtos-text alfe--x 1))
          (autolisp-real-text-reads-back-p alfe--sci alfe--x))
     alfe--sci)
    ((and (setq alfe--dec (autolisp-real-rtos-text alfe--x 2))
          (autolisp-real-text-reads-back-p alfe--dec alfe--x))
     alfe--dec)
    ((progn
       (setq alfe--fine (vl-catch-all-apply 'autolisp-real-17-digits-text (list alfe--x)))
       (= (type alfe--fine) 'STR))
     alfe--fine)
    ((and alfe--sci (autolisp-real-text-value alfe--sci)) alfe--sci)
    ((and alfe--dec (autolisp-real-text-value alfe--dec)) alfe--dec)
    (T alfe--plain)))

;; autolisp-readable-text for SOURCE: the same rendering (strings quoted and
;; escaped, dotted tails kept, symbols and integers as princ shows them)
;; except that a REAL keeps all its digits.
(defun autolisp-form-source-text (alfe--obj / alfe--acc alfe--first alfe--tail alfe--rest)
  (cond
    ((null alfe--obj)
     "nil")
    ((= (type alfe--obj) 'STR)
     (strcat "\"" (autolisp-escape-string alfe--obj) "\""))
    ((= (type alfe--obj) 'REAL)
     (autolisp-real-source-text alfe--obj))
    ((listp alfe--obj)
     (setq alfe--acc "(")
     (setq alfe--first T)
     (setq alfe--tail alfe--obj)
     (while alfe--tail
       (if alfe--first
         (setq alfe--first nil)
         (setq alfe--acc (strcat alfe--acc " ")))
       (setq alfe--acc (strcat alfe--acc (autolisp-form-source-text (car alfe--tail))))
       (setq alfe--rest (cdr alfe--tail))
       (cond
         ((null alfe--rest)
           (setq alfe--tail nil))
         ((listp alfe--rest)
           (setq alfe--tail alfe--rest))
         (T
           (setq alfe--acc (strcat alfe--acc " . " (autolisp-form-source-text alfe--rest)))
           (setq alfe--tail nil))))
     (strcat alfe--acc ")"))
    (T
     (autolisp-render alfe--obj))))

(defun autolisp-emit-user-out (alfe--obj)
  (if *AUTOLISP_CAPTURE_STDOUT*
    (autolisp-write-line *AUTOLISP_OUTFILE*
                         (strcat (autolisp-stdout-prefix)
                                 (autolisp-stdout-text alfe--obj))))
  alfe--obj)

(defun autolisp-emit-user-line (alfe--text)
  (if *AUTOLISP_CAPTURE_STDOUT*
    (autolisp-write-line *AUTOLISP_OUTFILE*
                         (strcat (autolisp-stdout-prefix) alfe--text))
    alfe--text)
  alfe--text)

;; Fallback for BricsCAD builds where the project-specific LispFunction is not
;; loaded yet. The real EPURELIB.dll definition can still replace this later.
(defun get_new_guid (/ alfe--stamp)
  (if (not (boundp '*AUTOLISP_GUID_SEQ*))
    (setq *AUTOLISP_GUID_SEQ* 0))
  (setq *AUTOLISP_GUID_SEQ* (+ *AUTOLISP_GUID_SEQ* 1))
  (setq alfe--stamp (rtos (getvar "DATE") 2 8))
  (strcat "AUTO-" alfe--stamp "-" (itoa *AUTOLISP_GUID_SEQ*)))

(defun autolisp-mark-begin (alfe--kind alfe--idx)
  nil)

(defun autolisp-mark-end (alfe--kind alfe--idx alfe--rc)
  nil)

(defun autolisp-restore-session ()
  ;; Restore while the protocol is still live; do not erase the test result.
  ;; Direct SETVAR calls are intentional: a failed restore must not be ACKed.
  (if *AUTOLISP_LOG_STATE*
    (progn
      (setvar "LOGFILEMODE" 0)
      (if (nth 1 *AUTOLISP_LOG_STATE*)
        (setvar "LOGFILEPATH" (nth 1 *AUTOLISP_LOG_STATE*)))
      (if (nth 0 *AUTOLISP_LOG_STATE*)
        (setvar "LOGFILEMODE" (nth 0 *AUTOLISP_LOG_STATE*)))
      (setq *AUTOLISP_LOG_STATE* nil)))
  (if (and _autolisp_old_srchpath (not *AUTOLISP_SRCHPATH_RESTORED*))
    (progn
      (setvar "SRCHPATH" _autolisp_old_srchpath)
      (setq *AUTOLISP_SRCHPATH_RESTORED* T)))
  T)

(defun autolisp-finish (alfe--code)
  (autolisp-restore-session)
  (autolisp-set-status alfe--code)
  (if *AUTOLISP_QUIT_ON_FINISH*
    (autolisp-host-quit))
  alfe--code)

;; AutoLISP has two comment forms: a semicolon comments out the rest of
;; its line, and ;| opens a BLOCK comment that runs, across lines, to the
;; next |; -- the documentation blocks of SCHMS and outils-autolisp are
;; written that way. Every scanner below tracks both, so that the prose
;; of a block comment -- parentheses, quotes and semicolons included --
;; is never taken for code (alfe-cad-source-loader-evaluates-block-
;; comments: `no function definition: SYMBOLE' was the word after a
;; parenthesis in such a block). Delimiters inside a string are text.
(defun autolisp-source-block-open-p (alfe--text alfe--idx)
  (and (= (substr alfe--text alfe--idx 1) ";")
       (= (substr alfe--text (+ alfe--idx 1) 1) "|")))

(defun autolisp-source-block-close-p (alfe--text alfe--idx)
  (and (= (substr alfe--text alfe--idx 1) "|")
       (= (substr alfe--text (+ alfe--idx 1) 1) ";")))

;; TEXT as it is given to the CAD's READ: the same forms, with no
;; semicolon left in it. A block comment becomes one space, a line comment
;; goes up to its newline, and a ; inside a string becomes the octal escape
;; \073, which reads back as the same character. BricsCAD V27's READ takes a
;; ; inside a string for a comment once a \" (27.1.05) or a \\ (27.1.07) has
;; occurred before it, and then drops the rest of the line
;; (alfe-bricscad-v27-read-semicolon-in-string). An escaped semicolon, \; ,
;; reads as ; everywhere: its backslash already there takes the 073. TEXT is
;; returned as is when it holds no ; at all.
(defun autolisp-source-text-for-read (alfe--text / alfe--idx alfe--len alfe--ch alfe--in-string alfe--escape alfe--acc alfe--seg)
  (if (not (vl-string-search ";" alfe--text))
    alfe--text
    (progn
      (setq alfe--idx 1)
      (setq alfe--len (strlen alfe--text))
      (setq alfe--in-string nil)
      (setq alfe--escape nil)
      (setq alfe--acc '())
      (setq alfe--seg 1)
      (while (<= alfe--idx alfe--len)
        (setq alfe--ch (substr alfe--text alfe--idx 1))
        (cond
          (alfe--in-string
           (cond
             ((= alfe--ch ";")
              (setq alfe--acc (cons (if alfe--escape "073" "\\073")
                                    (cons (substr alfe--text alfe--seg (- alfe--idx alfe--seg)) alfe--acc)))
              (setq alfe--seg (+ alfe--idx 1))
              (setq alfe--escape nil))
             (alfe--escape (setq alfe--escape nil))
             ((= alfe--ch "\\") (setq alfe--escape T))
             ((= alfe--ch "\"") (setq alfe--in-string nil))))
          ((= alfe--ch "\"") (setq alfe--in-string T))
          ((autolisp-source-block-open-p alfe--text alfe--idx)
           (setq alfe--acc (cons " " (cons (substr alfe--text alfe--seg (- alfe--idx alfe--seg)) alfe--acc)))
           (setq alfe--idx (+ alfe--idx 2))
           (while (and (<= alfe--idx alfe--len)
                       (not (autolisp-source-block-close-p alfe--text alfe--idx)))
             (setq alfe--idx (+ alfe--idx 1)))
           ;; idx is on the | of |; (or past the end): skip that |, the
           ;; loop step skips the ;.
           (setq alfe--idx (+ alfe--idx 1))
           (setq alfe--seg (+ alfe--idx 1)))
          ((= alfe--ch ";")
           (setq alfe--acc (cons (substr alfe--text alfe--seg (- alfe--idx alfe--seg)) alfe--acc))
           (while (and (<= alfe--idx alfe--len)
                       (/= (substr alfe--text alfe--idx 1) "\n"))
             (setq alfe--idx (+ alfe--idx 1)))
           ;; idx is on the newline (or past the end), which is kept.
           (setq alfe--seg alfe--idx)))
        (setq alfe--idx (+ alfe--idx 1)))
      (if (<= alfe--seg alfe--len)
        (setq alfe--acc (cons (substr alfe--text alfe--seg) alfe--acc)))
      (apply 'strcat (reverse alfe--acc)))))

;; READ for text a user wrote: every READ of such text goes through here.
(defun autolisp-read-source-text (alfe--text)
  (read (autolisp-source-text-for-read alfe--text)))

(defun autolisp-source-scan-text (alfe--text / alfe--idx alfe--len alfe--depth alfe--in-string alfe--escape alfe--in-comment alfe--ch alfe--line alfe--col alfe--open-stack alfe--started alfe--top alfe--block-line alfe--block-col)
  (setq *AUTOLISP_SOURCE_SCAN_STATE* 'empty)
  (setq *AUTOLISP_SOURCE_SCAN_LINE* 1)
  (setq *AUTOLISP_SOURCE_SCAN_COL* 1)
  (setq alfe--idx 1)
  (setq alfe--len (strlen alfe--text))
  (setq alfe--depth 0)
  (setq alfe--in-string nil)
  (setq alfe--escape nil)
  (setq alfe--in-comment nil)
  (setq alfe--line 1)
  (setq alfe--col 0)
  (setq alfe--open-stack nil)
  (setq alfe--started nil)
  (while (and (<= alfe--idx alfe--len)
              (/= *AUTOLISP_SOURCE_SCAN_STATE* 'extra))
    (setq alfe--ch (substr alfe--text alfe--idx 1))
    (cond
      ((= alfe--ch "\n")
       (setq alfe--line (+ alfe--line 1))
       (setq alfe--col 0)
       (if (eq alfe--in-comment 'line)
         (setq alfe--in-comment nil)))
      (T
       (setq alfe--col (+ alfe--col 1))
       (cond
         ((eq alfe--in-comment 'block)
          (if (autolisp-source-block-close-p alfe--text alfe--idx)
            (progn
              (setq alfe--in-comment nil)
              (setq alfe--idx (+ alfe--idx 1))
              (setq alfe--col (+ alfe--col 1)))))
         (alfe--in-comment
          nil)
         (alfe--in-string
          (cond
            (alfe--escape
             (setq alfe--escape nil))
            ((= alfe--ch "\\")
             (setq alfe--escape T))
            ((= alfe--ch "\"")
             (setq alfe--in-string nil))))
         ((autolisp-source-block-open-p alfe--text alfe--idx)
          (setq alfe--in-comment 'block)
          (setq alfe--block-line alfe--line)
          (setq alfe--block-col alfe--col)
          (setq alfe--idx (+ alfe--idx 1))
          (setq alfe--col (+ alfe--col 1)))
         ((= alfe--ch ";")
          (setq alfe--in-comment 'line))
         ((member alfe--ch '(" " "\t" "\r"))
          nil)
         (T
          (setq alfe--started T)
          (cond
            ((= alfe--ch "\"")
             (setq alfe--in-string T))
            ((= alfe--ch "(")
             (setq alfe--depth (+ alfe--depth 1))
             (setq alfe--open-stack (cons (list alfe--line alfe--col) alfe--open-stack)))
            ((= alfe--ch ")")
             (if (> alfe--depth 0)
               (progn
                 (setq alfe--depth (- alfe--depth 1))
                 (setq alfe--open-stack (cdr alfe--open-stack)))
               (progn
                 (setq *AUTOLISP_SOURCE_SCAN_STATE* 'extra)
                 (setq *AUTOLISP_SOURCE_SCAN_LINE* alfe--line)
                 (setq *AUTOLISP_SOURCE_SCAN_COL* alfe--col)))))))))
    (setq alfe--idx (+ alfe--idx 1)))
  (if (/= *AUTOLISP_SOURCE_SCAN_STATE* 'extra)
    ;; in-string and open-stack imply started. A block comment still
    ;; open at the end needs more lines even when no form has begun --
    ;; 'empty would let the loader drop the text, and the comment's next
    ;; line would then be read as code.
    (cond
      (alfe--in-string
       (setq *AUTOLISP_SOURCE_SCAN_STATE* 'incomplete-string)
       (setq *AUTOLISP_SOURCE_SCAN_LINE* alfe--line)
       (setq *AUTOLISP_SOURCE_SCAN_COL* (max 1 alfe--col)))
      (alfe--open-stack
       (setq alfe--top (car alfe--open-stack))
       (setq *AUTOLISP_SOURCE_SCAN_STATE* 'incomplete)
       (setq *AUTOLISP_SOURCE_SCAN_LINE* (car alfe--top))
       (setq *AUTOLISP_SOURCE_SCAN_COL* (cadr alfe--top)))
      ((eq alfe--in-comment 'block)
       (setq *AUTOLISP_SOURCE_SCAN_STATE* 'incomplete-comment)
       (setq *AUTOLISP_SOURCE_SCAN_LINE* alfe--block-line)
       (setq *AUTOLISP_SOURCE_SCAN_COL* alfe--block-col))
      ((not alfe--started)
       (setq *AUTOLISP_SOURCE_SCAN_STATE* 'empty))
      (T
       (setq *AUTOLISP_SOURCE_SCAN_STATE* 'complete)
       (setq *AUTOLISP_SOURCE_SCAN_LINE* alfe--line)
       (setq *AUTOLISP_SOURCE_SCAN_COL* (max 1 alfe--col)))))
  *AUTOLISP_SOURCE_SCAN_STATE*)

(defun autolisp-source-leading-symbols (alfe--text alfe--count / alfe--idx alfe--len alfe--ch alfe--in-comment alfe--token alfe--start alfe--tokens)
  (setq alfe--idx 1)
  (setq alfe--len (strlen alfe--text))
  (setq alfe--in-comment nil)
  (setq alfe--tokens '())
  (while (and (<= alfe--idx alfe--len)
              (< (length alfe--tokens) alfe--count))
    (setq alfe--ch (substr alfe--text alfe--idx 1))
    (cond
      ((eq alfe--in-comment 'block)
       (if (autolisp-source-block-close-p alfe--text alfe--idx)
         (progn
           (setq alfe--in-comment nil)
           (setq alfe--idx (+ alfe--idx 2)))
         (setq alfe--idx (+ alfe--idx 1))))
      (alfe--in-comment
       (if (= alfe--ch "\n")
         (setq alfe--in-comment nil))
       (setq alfe--idx (+ alfe--idx 1)))
      ((autolisp-source-block-open-p alfe--text alfe--idx)
       (setq alfe--in-comment 'block)
       (setq alfe--idx (+ alfe--idx 2)))
      ((= alfe--ch ";")
       (setq alfe--in-comment 'line)
       (setq alfe--idx (+ alfe--idx 1)))
      ((member alfe--ch '(" " "\t" "\r" "\n" "(" ")"))
       (setq alfe--idx (+ alfe--idx 1)))
      (T
       (setq alfe--start alfe--idx)
       (while (and (<= alfe--idx alfe--len)
                   (not (member (substr alfe--text alfe--idx 1)
                                '(" " "\t" "\r" "\n" "(" ")" "\"" ";"))))
         (setq alfe--idx (+ alfe--idx 1)))
       (setq alfe--token (substr alfe--text alfe--start (- alfe--idx alfe--start)))
       (setq alfe--tokens (append alfe--tokens (list alfe--token))))))
  alfe--tokens)

(defun autolisp-source-leading-defun-name (alfe--text / alfe--tokens)
  (setq alfe--tokens (autolisp-source-leading-symbols alfe--text 2))
  (if (and (= (length alfe--tokens) 2)
           (= (strcase (car alfe--tokens)) "DEFUN"))
    (cadr alfe--tokens)
    nil))

(defun autolisp-source-trim-leading-junk (alfe--text / alfe--idx alfe--len alfe--ch alfe--in-comment alfe--done)
  ;; READ on BricsCAD can return NIL when the input string starts with
  ;; comment-only lines. Strip leading spaces/comments before READ so the
  ;; first real top-level form is what gets parsed.
  (setq alfe--idx 1)
  (setq alfe--len (strlen alfe--text))
  (setq alfe--in-comment nil)
  (setq alfe--done nil)
  (while (and (<= alfe--idx alfe--len) (not alfe--done))
    (setq alfe--ch (substr alfe--text alfe--idx 1))
    (cond
      ((eq alfe--in-comment 'block)
       (if (autolisp-source-block-close-p alfe--text alfe--idx)
         (progn
           (setq alfe--in-comment nil)
           (setq alfe--idx (+ alfe--idx 2)))
         (setq alfe--idx (+ alfe--idx 1))))
      (alfe--in-comment
       (if (= alfe--ch "\n")
         (setq alfe--in-comment nil))
       (setq alfe--idx (+ alfe--idx 1)))
      ((autolisp-source-block-open-p alfe--text alfe--idx)
       (setq alfe--in-comment 'block)
       (setq alfe--idx (+ alfe--idx 2)))
      ((= alfe--ch ";")
       (setq alfe--in-comment 'line)
       (setq alfe--idx (+ alfe--idx 1)))
      ((member alfe--ch '(" " "\t" "\r" "\n"))
       (setq alfe--idx (+ alfe--idx 1)))
      (T
       (setq alfe--done T))))
  (if (> alfe--idx alfe--len)
    ""
    (substr alfe--text alfe--idx)))

(defun autolisp-source-stack-text (/ alfe--paths alfe--acc)
  (setq alfe--paths (reverse *AUTOLISP_LOAD_STACK*))
  (setq alfe--acc "")
  (while alfe--paths
    (if (= alfe--acc "")
      (setq alfe--acc (car alfe--paths))
      (setq alfe--acc (strcat alfe--acc " -> " (car alfe--paths))))
    (setq alfe--paths (cdr alfe--paths)))
  alfe--acc)

(defun autolisp-source-format-error (alfe--path alfe--detail alfe--line alfe--col alfe--form-start alfe--defun-name / alfe--msg alfe--stack)
  (setq alfe--msg (strcat "while loading " alfe--path))
  (if alfe--form-start
    (setq alfe--msg (strcat alfe--msg " (form starting at line " (itoa alfe--form-start) ")")))
  (if alfe--line
    (setq alfe--msg (strcat alfe--msg " at line " (itoa alfe--line))))
  (if alfe--col
    (setq alfe--msg (strcat alfe--msg ", column " (itoa alfe--col))))
  (if (and alfe--defun-name (/= alfe--defun-name ""))
    (setq alfe--msg (strcat alfe--msg " in defun " alfe--defun-name)))
  (setq alfe--msg (strcat alfe--msg ": " alfe--detail))
  (setq alfe--stack (autolisp-source-stack-text))
  (if (and alfe--stack (/= alfe--stack "") (> (length *AUTOLISP_LOAD_STACK*) 1))
    (setq alfe--msg (strcat alfe--msg " [load stack: " alfe--stack "]")))
  alfe--msg)

;;; Raising an error WITHOUT the `error' function.
;;;
;;; alfe-autocad-error-primitive-masks-load-failure. `error' is NOT an
;;; AutoLISP function: the autolisp-spec documents none (only
;;; vl-exit-with-error, which is VLX-scoped). BricsCAD and clautolisp
;;; provide one as an extension; AutoCAD does not. So on AutoCAD every
;;; rethrow in this runtime failed with "no function definition: ERROR",
;;; which REPLACED the diagnostic the source loader had just assembled --
;;; and since an undefined-function error is signalled while RESOLVING
;;; the symbol, it escapes vl-catch-all-apply, so a failed nested load
;;; could even be published as a success.
;;;
;;; The runtime therefore raises with arithmetic: (/ 1 0) fails on every
;;; supported host and IS trappable. The message travels the way the
;;; source loader's own diagnostic already travelled, in
;;; *AUTOLISP_LAST_ERROR_CONTEXT*, which autolisp-effective-error-message
;;; prefers over whatever text the host produced for the arithmetic --
;;; so the inner pathname, line, column, form start and nested load stack
;;; all survive.
;;;
;;; The abort also CARRIES the message, so that a USER handler -- a
;;; vl-catch-all-apply around alfe-load, a *error* function, the clautolisp
;;; debugger -- sees what went wrong instead of "divide by zero"
;;; (alfe-runtime-raise-says-division-by-zero). That is ALFE-ERROR, below.

;;; (alfe-error MSG) -- signal an AutoLISP error whose message is MSG, on
;;; every host alfe drives. It is what alfe's own CAD-side code raises with,
;;; and what portable user code can raise with, instead of ERROR:
;;;
;;; - ERROR is a BricsCAD operator (undocumented) that clautolisp provides
;;;   too, but BricsCAD V25 / V26 / V27 DROP its message: every handler gets
;;;   the bare word "error" (error-processing-per-dialect, 2026-12-11), and
;;;   clautolisp --dialect bricscad does the same. So alfe-error calls ERROR
;;;   on MSG only where (type error) is SUBR AND a trial call keeps its
;;;   message (clautolisp outside --dialect bricscad); there every handler
;;;   gets MSG verbatim. Elsewhere it takes the AutoCAD way below. Tested by
;;;   TYPE, not by atoms-family, so a user's (defun error ...) is never
;;;   called, and an AutoCAD without ERROR never resolves the symbol as a
;;;   function (reading an unbound variable is nil, not an error).
;;; - AutoCAD has no ERROR, and alfe does NOT define one there: other code
;;;   may test for it, and AutoCAD code must keep seeing AutoCAD. The
;;;   equivalent there is (itoa MSG), which fails with a trappable
;;;   bad-argument error whose text quotes MSG -- the nearest AutoCAD has to
;;;   an error carrying a message of one's choosing.
;;;   SPEC-UNCERTAIN: that AutoCAD traps (itoa "...") in vl-catch-all-apply
;;;   and quotes the string in the message is expected, not yet measured on
;;;   AutoCAD (issues/open/deferred-spec-research.issue, ITOA).
;;;
;;; Under --strict a clautolisp engine has no ERROR, as AutoCAD; under
;;; --dialect autocad it gives a [vendor-operator] notice for it. alfe-error's call is the RUNTIME's
;;; portable raise, not a use of ERROR by the user, so it must not earn that
;;; notice: the local *AUTOLISP-WARN-OUT-OF-DIALECT* (nil, dynamically
;;; bound) silences it for this call only (clautolisp-error-silent-under-autocad).
;;; Elsewhere it is an ordinary unused local.
;;;
;;; The statements after make the abort certain even on a host that would
;;; tolerate all of the above: the last is an undefined function, which no
;;; host survives. They are unreachable on every host we know. alfe-error
;;; never returns.
(defun alfe-error (alfe--msg / *AUTOLISP-WARN-OUT-OF-DIALECT*)
  (setq alfe--msg (autolisp-str alfe--msg))
  (if (and (= (type error) 'SUBR)
           (= (vl-catch-all-error-message
               (vl-catch-all-apply 'error (list "alfe-error-keeps-message")))
              "alfe-error-keeps-message"))
    (error alfe--msg))
  (itoa alfe--msg)
  (/ 1 0)
  (car 0)
  (__alfe-error-no-such-function))

(defun autolisp-raise (alfe--msg)
  (if (autolisp-quit-signal-p alfe--msg)
    ;; A quit is a control signal, not a diagnostic: do not put it in
    ;; the error context (it would be reported as an error message).
    ;; The protocol loop and the batch paths recognise a quit by
    ;; *AUTOLISP_QUIT_REQUESTED*, which they test BEFORE the message.
    (setq *AUTOLISP_QUIT_REQUESTED* T)
    ;; A caller that already assembled a context (the source loader)
    ;; keeps it; a bare raise becomes the context itself.
    (if (or (not (boundp '*AUTOLISP_LAST_ERROR_CONTEXT*))
            (null *AUTOLISP_LAST_ERROR_CONTEXT*)
            (= *AUTOLISP_LAST_ERROR_CONTEXT* ""))
      ;; An EMPTY message must still win over the arithmetic used to
      ;; raise: an empty context loses to the host's "divide by zero",
      ;; and the user would be told something this runtime did, not what
      ;; happened. Say plainly that there was no message; the loop then
      ;; adds the form (alfe-cad-load-error-message-says-only-error).
      (setq *AUTOLISP_LAST_ERROR_CONTEXT*
            (if (or (null alfe--msg) (/= (type alfe--msg) 'STR) (= (autolisp-str alfe--msg) ""))
                "the engine supplied no message"
                (autolisp-str alfe--msg)))))
  ;; The abort carries the message a handler should show: the quit signal
  ;; itself for a quit, otherwise the context -- the source loader's
  ;; full diagnostic when it assembled one, this message when not.
  (alfe-error
    (if (autolisp-quit-signal-p alfe--msg)
      (autolisp-str alfe--msg)
      *AUTOLISP_LAST_ERROR_CONTEXT*)))

(defun autolisp-effective-error-message (alfe--fallback)
  (if (and (boundp '*AUTOLISP_LAST_ERROR_CONTEXT*)
           *AUTOLISP_LAST_ERROR_CONTEXT*
           (/= *AUTOLISP_LAST_ERROR_CONTEXT* ""))
    *AUTOLISP_LAST_ERROR_CONTEXT*
    alfe--fallback))

(defun autolisp-clear-last-error-context ()
  (setq *AUTOLISP_LAST_ERROR_CONTEXT* nil))

(defun autolisp-source-pop-stack ()
  (if *AUTOLISP_LOAD_STACK*
    (setq *AUTOLISP_LOAD_STACK* (cdr *AUTOLISP_LOAD_STACK*)))
  nil)

(defun autolisp-source-raise (alfe--path alfe--detail alfe--line alfe--col alfe--form-start alfe--defun-name / alfe--msg)
  (setq alfe--msg (autolisp-source-format-error alfe--path alfe--detail alfe--line alfe--col alfe--form-start alfe--defun-name))
  (setq *AUTOLISP_LAST_ERROR_CONTEXT* alfe--msg)
  (autolisp-source-pop-stack)
  (autolisp-raise alfe--msg))

(defun autolisp-source-load-failure (alfe--onfailure)
  (if (= (type alfe--onfailure) 'SYM)
    (eval alfe--onfailure)
    alfe--onfailure))

;; T when PATH names a file that opens for reading. findfile searches the
;; CAD Support File Search Path, NOT the current directory -- on AutoCAD
;; accoreconsole a bare relative name of a file in the cwd is not found by
;; findfile, though native (open)/(load) resolve it (and BricsCAD's findfile
;; does search the cwd). So the resolver below falls back to a direct open
;; test. accoreconsole-deported-load-highbyte.
(defun autolisp-source-file-openable-p (alfe--path / alfe--f)
  (setq alfe--f (open alfe--path "r"))
  (if alfe--f
    (progn (close alfe--f) T)
    nil))

(defun autolisp-source-resolve-load-path (alfe--path / alfe--found alfe--home)
  (setq alfe--found (findfile alfe--path))
  (if (not alfe--found)
    (setq alfe--found (findfile (strcat alfe--path ".lsp"))))
  ;; cwd-relative / absolute paths findfile's support-path search misses:
  ;; accept the path as given (then +".lsp") when it actually opens.
  (if (not alfe--found)
    (if (autolisp-source-file-openable-p alfe--path)
      (setq alfe--found alfe--path)))
  (if (not alfe--found)
    (if (autolisp-source-file-openable-p (strcat alfe--path ".lsp"))
      (setq alfe--found (strcat alfe--path ".lsp"))))
  (if (not alfe--found)
    (if (and (> (strlen alfe--path) 1)
             (= (substr alfe--path 1 2) "~/"))
      (progn
        (setq alfe--home (getenv "HOME"))
        (if alfe--home
          (progn
            (setq alfe--found (findfile (strcat alfe--home (substr alfe--path 2))))
            (if (not alfe--found)
              (setq alfe--found (findfile (strcat alfe--home (substr alfe--path 2) ".lsp")))))))))
  alfe--found)

;; Run the loaded-file's read+eval loop. Extracted from
;; `autolisp-source-load-core-impl' so the outer function can wrap
;; this body in a `vl-catch-all-apply' and reliably restore
;; *AUTOLISP-LOAD-PATHNAME* on the way out, even when the loaded
;; file errors part-way through. See
;; `issues/closed/autolisp-load-pathname.issue'.
(defun autolisp-source-load-run-body (alfe--resolved /)
  (setq *AUTOLISP_LOAD_STACK* (cons alfe--resolved *AUTOLISP_LOAD_STACK*))
  (autolisp-source-load-run-body-impl alfe--resolved))

(defun autolisp-source-load-core-impl (alfe--path alfe--has-onfailure alfe--onfailure / alfe--resolved alfe--prev-load-pathname alfe--catch-result)
  (setq alfe--resolved (autolisp-source-resolve-load-path alfe--path))
  (if (not alfe--resolved)
    (if alfe--has-onfailure
      (autolisp-source-load-failure alfe--onfailure)
      (autolisp-raise (strcat "LOAD failed: \"" alfe--path "\"")))
    (progn
      ;; Bind *AUTOLISP-LOAD-PATHNAME* (both hyphen and underscore
      ;; spellings, per the project's convention) to the absolute
      ;; resolved pathname. autolisp-source-resolve-load-path delegates
      ;; to `findfile' which returns the absolute path for any matched
      ;; candidate, so `resolved' is already absolute. We save the
      ;; prior value and restore it on the way out (or clear to nil at
      ;; top level), so nested loads compose correctly and an error
      ;; in the loaded file doesn't leak a stale value back to the
      ;; caller. See `issues/closed/autolisp-load-pathname.issue'.
      (setq alfe--prev-load-pathname
        (if (boundp '*AUTOLISP-LOAD-PATHNAME*) *AUTOLISP-LOAD-PATHNAME* nil))
      (setq *AUTOLISP-LOAD-PATHNAME* alfe--resolved)
      (setq *AUTOLISP_LOAD_PATHNAME* alfe--resolved)
      (setq alfe--catch-result
        (vl-catch-all-apply 'autolisp-source-load-run-body
                            (list alfe--resolved)))
      (setq *AUTOLISP-LOAD-PATHNAME* alfe--prev-load-pathname)
      (setq *AUTOLISP_LOAD_PATHNAME* alfe--prev-load-pathname)
      (if (vl-catch-all-error-p alfe--catch-result)
        (autolisp-raise (alfe-catch-all-message alfe--catch-result))
        alfe--catch-result))))

;; --- G3: native (load) honours the resolved `source' encoding -------------
;;
;; The front-end publishes the EXPLICITLY-requested source encoding as
;; *AUTOLISP-CAD-LOAD-ENCODING* (empty when the user did not pass -Esource).
;; When set, open the source file the way THIS backend understands
;; (*AUTOLISP-BACKEND*): BricsCAD "r,ccs=ENC"; clautolisp reads
;; *AUTOLISP-FILE-ENCODING* itself so a bare open suffices; and AutoCAD a
;; bare open too. AutoCAD 2022's OPEN, measured (E1, job 16980926802): at
;; LISPSYS 0 any third argument is an error; at LISPSYS 1 / 2 a plain "r"
;; decodes UTF-8 -- BOM skipped -- and falls back to cp1252 on a byte that is
;; not UTF-8, while "r" "utf8" returns the BOM as a character (65279) and
;; stops reading at the first such byte. So the third argument is never
;; better than the plain read, and is worse at LISPSYS 1 / 2.
;; ANY failure -- an unsupported 3rd arg at AutoCAD LISPSYS 0, an unknown ccs
;; -- falls back to the bare "r" open, so a load can NEVER break because of
;; this. Empty encoding => bare open => the pre-G3 behaviour, unchanged.
;;
;; NB: THIS file (and the rest of the vendored runtime) still must stay pure
;; ASCII -- it is sourced by the CAD to BOOTSTRAP the encoding machinery,
;; before *AUTOLISP-CAD-LOAD-ENCODING* exists. G3 governs the USER files the
;; shim loads, not the runtime itself, so the ASCII-only rule below stands.

(defun autolisp-source-enc-canon (alfe--s / alfe--out alfe--i alfe--c)
  ;; upcase and drop "-"/"_" so "utf-8" "UTF8" "utf_8" all fold to "UTF8".
  (setq alfe--out "" alfe--i 1)
  (while (<= alfe--i (strlen alfe--s))
    (setq alfe--c (substr alfe--s alfe--i 1))
    (if (and (/= alfe--c "-") (/= alfe--c "_"))
      (setq alfe--out (strcat alfe--out (strcase alfe--c))))
    (setq alfe--i (1+ alfe--i)))
  alfe--out)

(defun autolisp-source-open-encoded-try (alfe--path alfe--enc alfe--backend / alfe--u)
  (setq alfe--u (autolisp-source-enc-canon alfe--enc))
  (cond
    ((= alfe--backend "BRICSCAD")
     (cond ((= alfe--u "UTF8")    (open alfe--path "r,ccs=UTF-8"))
           ((= alfe--u "UTF16LE") (open alfe--path "r,ccs=UTF-16LE"))
           (T               (open alfe--path "r"))))    ; ANSI default handles latin-1
    ((= alfe--backend "AUTOCAD")
     (open alfe--path "r"))                              ; LISPSYS decides (see above)
    (T                      (open alfe--path "r"))))     ; clautolisp reads the var itself

(defun autolisp-source-open-encoded (alfe--path / alfe--enc alfe--backend alfe--f)
  (setq alfe--enc (if (boundp '*AUTOLISP-CAD-LOAD-ENCODING*) *AUTOLISP-CAD-LOAD-ENCODING* nil))
  (setq alfe--backend (if (boundp '*AUTOLISP-BACKEND*) *AUTOLISP-BACKEND* nil))
  (if (or (null alfe--enc) (= alfe--enc "") (null alfe--backend))
    (open alfe--path "r")                                ; behaviour-preserving default
    (progn
      (setq alfe--f (vl-catch-all-apply 'autolisp-source-open-encoded-try
                                  (list alfe--path alfe--enc alfe--backend)))
      (if (or (vl-catch-all-error-p alfe--f) (null alfe--f))
        (open alfe--path "r")                            ; robust fallback on any failure
        alfe--f))))

;; Where the FIRST top-level form in TEXT ends, as a 1-based index, or
;; NIL when TEXT holds no complete form.
;;
;; alfe-cad-source-loader-drops-a-second-form-on-a-line: the read loop
;; accumulates lines until the text scans as balanced, then called READ on
;; the whole of it. READ returns the FIRST form only, and the buffer was
;; then cleared -- so every later form on the same line was thrown away,
;; silently. (princ "x")(princ "y") printed only x; (setq a 1)(setq b 2)
;; left b unbound; no diagnostic anywhere. Two forms on one line is
;; ordinary AutoLISP (clautolisp's own loader runs both), so the loop
;; takes them one at a time, and that needs to know where the first ends.
;;
;; The conventions are autolisp-source-scan-text's: a string runs to its
;; unescaped closing quote, a semicolon comments out the rest of its line,
;; ;| comments out everything up to the next |;, everything else is
;; structure. A form is a parenthesised list -- ending
;; at the paren that brings the depth back to zero -- or a bare atom,
;; which ends before the first whitespace after it, or at end of text.
(defun autolisp-source-first-form-end
       (alfe--text / alfe--idx alfe--len alfe--ch alfe--depth alfe--in-string alfe--escape alfe--in-comment alfe--started alfe--found)
  (setq alfe--idx 1)
  (setq alfe--len (strlen alfe--text))
  (setq alfe--depth 0)
  (setq alfe--in-string nil)
  (setq alfe--escape nil)
  (setq alfe--in-comment nil)
  (setq alfe--started nil)
  (setq alfe--found nil)
  (while (and (<= alfe--idx alfe--len) (not alfe--found))
    (setq alfe--ch (substr alfe--text alfe--idx 1))
    (cond
      ((eq alfe--in-comment 'block)
       (if (autolisp-source-block-close-p alfe--text alfe--idx)
         (progn
           (setq alfe--in-comment nil)
           (setq alfe--idx (+ alfe--idx 1)))))
      (alfe--in-comment
       (if (= alfe--ch "\n") (setq alfe--in-comment nil)))
      (alfe--in-string
       (cond
         (alfe--escape (setq alfe--escape nil))
         ((= alfe--ch "\\") (setq alfe--escape T))
         ((= alfe--ch "\"")
          (setq alfe--in-string nil)
          ;; A string at top level is a complete form by itself.
          (if (= alfe--depth 0) (setq alfe--found alfe--idx)))))
      ((and alfe--started (= alfe--depth 0) (= alfe--ch ";"))
       ;; A comment ends a bare atom begun at top level.
       (setq alfe--found (- alfe--idx 1)))
      ((autolisp-source-block-open-p alfe--text alfe--idx)
       (setq alfe--in-comment 'block)
       (setq alfe--idx (+ alfe--idx 1)))
      ((= alfe--ch ";") (setq alfe--in-comment 'line))
      ((= alfe--ch "\"")
       (setq alfe--in-string T)
       (setq alfe--started T))
      ((= alfe--ch "(")
       (setq alfe--depth (+ alfe--depth 1))
       (setq alfe--started T))
      ((= alfe--ch ")")
       (setq alfe--depth (- alfe--depth 1))
       (if (<= alfe--depth 0) (setq alfe--found alfe--idx)))
      ((member alfe--ch (list " " "\t" "\r" "\n"))
       ;; Whitespace ends a bare atom begun at top level.
       (if (and alfe--started (= alfe--depth 0)) (setq alfe--found (- alfe--idx 1))))
      (T (setq alfe--started T)))
    (if (not alfe--found) (setq alfe--idx (+ alfe--idx 1))))
  ;; A bare atom that runs to the end of TEXT ends there.
  (if (and (not alfe--found) alfe--started (= alfe--depth 0)) (setq alfe--found alfe--len))
  alfe--found)

(defun autolisp-source-load-run-body-impl (alfe--resolved / alfe--f alfe--line alfe--line-no alfe--form-text alfe--form-start-line alfe--result alfe--form-read alfe--defun-name alfe--eval-result alfe--capture-old alfe--piece alfe--piece-end)
  (progn
      (setq alfe--f (autolisp-source-open-encoded alfe--resolved))
      (if (not alfe--f)
        (autolisp-source-raise alfe--resolved "unable to open source file" nil nil nil nil))
      (setq alfe--line-no 0)
      (setq alfe--form-text "")
      (setq alfe--form-start-line nil)
      (setq alfe--result nil)
      (while (setq alfe--line (read-line alfe--f))
        (setq alfe--line (vl-string-translate "\r" "" alfe--line))
        (setq alfe--line-no (+ alfe--line-no 1))
        (if (= alfe--form-text "")
          (setq alfe--form-start-line alfe--line-no))
        (if (= alfe--form-text "")
          (setq alfe--form-text alfe--line)
          (setq alfe--form-text (strcat alfe--form-text "\n" alfe--line)))
        (autolisp-source-scan-text alfe--form-text)
        (cond
          ((= *AUTOLISP_SOURCE_SCAN_STATE* 'extra)
           (close alfe--f)
           (autolisp-source-raise alfe--resolved
                                  "extra right parenthesis on input"
                                  *AUTOLISP_SOURCE_SCAN_LINE*
                                  *AUTOLISP_SOURCE_SCAN_COL*
                                  alfe--form-start-line
                                  (autolisp-source-leading-defun-name alfe--form-text)))
          ((= *AUTOLISP_SOURCE_SCAN_STATE* 'complete)
           ;; form-text can hold MORE THAN ONE form -- two forms on a line
           ;; is ordinary AutoLISP -- and READ returns only the first, so
           ;; take them one at a time and keep the remainder. Clearing the
           ;; buffer after the first is what silently discarded the rest
           ;; (alfe-cad-source-loader-drops-a-second-form-on-a-line).
           (setq alfe--piece-end (autolisp-source-first-form-end alfe--form-text))
           (while alfe--piece-end
           (setq alfe--piece (substr alfe--form-text 1 alfe--piece-end))
           (setq alfe--form-text (substr alfe--form-text (+ alfe--piece-end 1)))
           (setq alfe--defun-name (autolisp-source-leading-defun-name alfe--piece))
           (setq alfe--form-read
                 (vl-catch-all-apply 'autolisp-read-source-text
                                     (list (autolisp-source-trim-leading-junk alfe--piece))))
           (if (vl-catch-all-error-p alfe--form-read)
             (progn
               (close alfe--f)
               (autolisp-source-raise alfe--resolved
                                      (autolisp-effective-error-message
                                        (alfe-catch-all-message alfe--form-read))
                                      alfe--line-no
                                      1
                                      alfe--form-start-line
                                      alfe--defun-name))
             (progn
               (if (and (boundp '*load-verbose*) *load-verbose*)
                 (autolisp-emit-user-line
                   (strcat "LOADFORM " (autolisp-str alfe--form-read))))
               (setq alfe--capture-old *AUTOLISP_CAPTURE_STDOUT*)
               (setq *AUTOLISP_CAPTURE_STDOUT* T)
               ;; alfe-load drives this loop with *alfe-load-rewrite* set: it
               ;; rewrites native ops to alfe-* and evaluates DIRECTLY, so the
               ;; form is never re-serialised to alfe-eval.lsp and native-loaded
               ;; (which re-introduces a high byte that chokes AutoCAD). The
               ;; default protocol path keeps going through eval-request-form,
               ;; WITH the form's own text: on a CAD that text is what reaches
               ;; the native LOAD, so a real literal keeps every digit the
               ;; file gave it (alfe-cad-transport-rounds-reals).
               (setq alfe--eval-result
                 (if (and (boundp '*alfe-load-rewrite*) *alfe-load-rewrite*)
                   (vl-catch-all-apply 'alfe-eval-rewritten-form
                                       (list alfe--form-read))
                   (vl-catch-all-apply 'autolisp-eval-request-source
                                       (list alfe--form-read
                                             (autolisp-first-form-text alfe--piece)))))
               (setq *AUTOLISP_CAPTURE_STDOUT* alfe--capture-old)
               (if (vl-catch-all-error-p alfe--eval-result)
                 (if (or *AUTOLISP_QUIT_REQUESTED*
                         (autolisp-quit-signal-p
                           (vl-catch-all-error-message alfe--eval-result)))
                   (progn
                     (close alfe--f)
                     (autolisp-source-pop-stack)
                     (autolisp-raise *AUTOLISP_QUIT_SIGNAL*))
                   (progn
                     (close alfe--f)
                     (autolisp-source-raise alfe--resolved
                                            (autolisp-effective-error-message
                                              (alfe-catch-all-message alfe--eval-result))
                                            alfe--form-start-line
                                            1
                                            alfe--form-start-line
                                            alfe--defun-name)))
                 (setq alfe--result alfe--eval-result))))
           ;; Another form on the same line?
           (autolisp-source-scan-text alfe--form-text)
           (if (= *AUTOLISP_SOURCE_SCAN_STATE* 'complete)
             (setq alfe--piece-end (autolisp-source-first-form-end alfe--form-text))
             (setq alfe--piece-end nil)))
           ;; What is left is either nothing of substance -- whitespace or
           ;; a trailing comment -- or the start of a form the next lines
           ;; continue -- or a block comment they continue. Keep the latter,
           ;; and let it own the current line.
           (if (member *AUTOLISP_SOURCE_SCAN_STATE* '(incomplete incomplete-comment))
             (setq alfe--form-start-line alfe--line-no)
             (progn
               (setq alfe--form-text "")
               (setq alfe--form-start-line nil))))))
      (close alfe--f)
      (if (/= alfe--form-text "")
        (progn
          (autolisp-source-scan-text alfe--form-text)
          ;; A non-empty form-text whose scan state is 'empty contains
          ;; only whitespace and/or comments -- not an unclosed form.
          ;; That happens whenever the source file's last non-blank
          ;; line is a comment. Treat it as benign EOF (the comment
          ;; is silently discarded, just like comments encountered
          ;; mid-file) rather than raising "unexpected end of file".
          ;; Keep this file ASCII-only: every byte > 127 has caused a
          ;; BricsCAD / clautolisp LOAD failure ("ASCII stream decoding
          ;; error on octet sequence #(226)") -- the em-dash that used
          ;; to live in this comment was exactly such a byte. G3 makes the
          ;; shim honour the encoding for USER files (autolisp-source-open-
          ;; encoded above), but the vendored runtime+bootstrap themselves
          ;; still stay pure ASCII: they are sourced by the CAD to BOOTSTRAP
          ;; the encoding machinery, before *AUTOLISP-CAD-LOAD-ENCODING* even
          ;; exists, so they cannot rely on it for their own decode.
          (if (/= *AUTOLISP_SOURCE_SCAN_STATE* 'empty)
            (autolisp-source-raise alfe--resolved
                                   (cond
                                     ((= *AUTOLISP_SOURCE_SCAN_STATE* 'incomplete-string)
                                      "unexpected end of file while reading string")
                                     ((= *AUTOLISP_SOURCE_SCAN_STATE* 'incomplete-comment)
                                      "unexpected end of file in a ;| block comment")
                                     (T
                                      "unexpected end of file while reading form"))
                                   alfe--line-no
                                   1
                                   alfe--form-start-line
                                   (autolisp-source-leading-defun-name alfe--form-text)))))
      ;; The documented LOAD contract is to return the loaded filename on
      ;; success, not the last evaluated form.
      (setq alfe--result alfe--resolved)
      (autolisp-source-pop-stack)
      alfe--result))

(defun autolisp-source-load (alfe--path /)
  (autolisp-source-load-core-impl alfe--path nil nil))

(defun autolisp-source-load-with-onfailure (alfe--path alfe--onfailure /)
  (autolisp-source-load-core-impl alfe--path T alfe--onfailure))

;; --- alfe-* interface operators (fixed arity) -----------------------------
;;
;; accoreconsole-deported-load-highbyte: AutoCAD's native (load) chokes on a
;; high byte, and we cannot fix that by SHADOWING (load)/(princ)/... --
;; AutoCAD has no variadic user functions, so a shadow must be fixed-arity,
;; and re-routing every (load) through the deporting shim re-enters the
;; protocol server loop. Instead we expose fixed-arity alfe-* operators and
;; have alfe-load REWRITE the calls in the code it loads: (princ a b) becomes
;; (alfe-princ* (list a b)), (load p) becomes (alfe-load* (list p)), etc. The
;; star forms take exactly ONE argument -- the argument LIST -- so any arity
;; maps to a fixed-arity call, no &rest needed on any host. Ordinary user code
;; that alfe does NOT load keeps calling the native operators (losing the
;; deportation/redirection, which is fine since alfe owns the code that needs
;; it -- test scenarios and the REPL).
;;
;; alfe-load also evaluates the rewritten forms DIRECTLY (not via the emitted
;; autolisp-eval-request-form, which re-serialises each form to alfe-eval.lsp
;; and native-loads it -- re-introducing the very high byte that chokes
;; AutoCAD). Direct eval keeps the byte-decoded string in memory.

(setq *alfe-load-rewrite* nil)   ; T only while alfe-load drives the read loop

;; Output operators: one argument, the arg list, mirroring the runtime's
;; princ/print/prin1 framing. A file descriptor in the second slot writes
;; there; otherwise output goes to the captured user stream.
(defun alfe-princ* (alfe--args)
  (cond
    ((null alfe--args) (autolisp-princ-newline))
    ((cadr alfe--args)
     (autolisp-write-string-to-file (autolisp-str (car alfe--args)) (cadr alfe--args))
     (car alfe--args))
    (T (autolisp-emit-user-line (autolisp-str (car alfe--args))) (car alfe--args))))

(defun alfe-print* (alfe--args)
  (cond
    ((null alfe--args) (autolisp-princ-newline))
    ((cadr alfe--args)
     (autolisp-write-string-to-file
       (strcat "\n" (autolisp-stdout-text (car alfe--args)) " ") (cadr alfe--args))
     (car alfe--args))
    (T (autolisp-princ-newline) (autolisp-emit-user-out (car alfe--args)))))

(defun alfe-prin1* (alfe--args)
  (cond
    ((null alfe--args) (autolisp-emit-user-out nil))
    ((cadr alfe--args)
     (autolisp-write-string-to-file (autolisp-stdout-text (car alfe--args)) (cadr alfe--args))
     (car alfe--args))
    (T (autolisp-emit-user-out (car alfe--args)))))

;; One-argument conveniences for hand-written alfe-owned code.
(defun alfe-princ (alfe--obj) (alfe-princ* (list alfe--obj)))
(defun alfe-print (alfe--obj) (alfe-print* (list alfe--obj)))
(defun alfe-prin1 (alfe--obj) (alfe-prin1* (list alfe--obj)))

;; Deporting byte-safe loader. alfe-load / alfe-load-onfailure are the
;; fixed-arity entry points; alfe-load* takes the arg list (what the rewriter
;; emits). autolisp-source-load reads the file honouring its encoding
;; (autolisp-source-open-encoded) via read-line, and -- with *alfe-load-rewrite*
;; set -- the read loop evaluates each form through alfe-eval-rewritten-form.
(defun alfe-load (alfe--path / alfe--prev alfe--result)
  (setq alfe--prev (if (boundp '*alfe-load-rewrite*) *alfe-load-rewrite* nil))
  (setq *alfe-load-rewrite* T)
  (setq alfe--result (vl-catch-all-apply 'autolisp-source-load (list alfe--path)))
  (setq *alfe-load-rewrite* alfe--prev)
  (if (vl-catch-all-error-p alfe--result)
    (autolisp-raise (alfe-catch-all-message alfe--result))
    alfe--result))

(defun alfe-load-onfailure (alfe--path alfe--onfailure / alfe--prev alfe--result)
  (setq alfe--prev (if (boundp '*alfe-load-rewrite*) *alfe-load-rewrite* nil))
  (setq *alfe-load-rewrite* T)
  (setq alfe--result
        (vl-catch-all-apply 'autolisp-source-load-with-onfailure
                            (list alfe--path alfe--onfailure)))
  (setq *alfe-load-rewrite* alfe--prev)
  (if (vl-catch-all-error-p alfe--result)
    (autolisp-raise (alfe-catch-all-message alfe--result))
    alfe--result))

(defun alfe-load* (alfe--args)
  (if (cdr alfe--args)
    (alfe-load-onfailure (car alfe--args) (cadr alfe--args))
    (alfe-load (car alfe--args))))

;; -Efile-write forwarded to the CAD's OPEN (encoding-situations-cli-options
;; section 6 point 5). alfe sets, in run-common.lsp, ONLY where the CAD
;; honours it (measured):
;;   *ALFE-OPEN-WRITE-CCS* -- BricsCAD on Windows: "w,ccs=UTF-8" (UTF-8 with a
;;     BOM) and "w,ccs=UTF-16LE" (with a BOM);
;;   *ALFE-OPEN-WRITE-ARG* -- AutoCAD: (open f "w" "utf8") writes UTF-8 without
;;     a BOM at LISPSYS 1 / 2, and (open f "a" "utf8") appends UTF-8 (measured
;;     2026-10-08: no BOM, and "utf8-bom" on an append adds no second one);
;;     at LISPSYS 0 any third argument is an error.
;; AutoCAD 2022 at LISPSYS 0 and BricsCAD on macOS ignore any encoding. With
;; neither set, OPEN calls are never rewritten (see alfe-form-needs-rewrite-p).
(defun alfe-open-ccs-active-p ()
  (and (boundp '*ALFE-OPEN-WRITE-CCS*)
       (= (type *ALFE-OPEN-WRITE-CCS*) 'STR)
       (> (strlen *ALFE-OPEN-WRITE-CCS*) 0)))

(defun alfe-open-arg-active-p ()
  (and (boundp '*ALFE-OPEN-WRITE-ARG*)
       (= (type *ALFE-OPEN-WRITE-ARG*) 'STR)
       (> (strlen *ALFE-OPEN-WRITE-ARG*) 0)))

(defun alfe-open-rewrite-p ()
  (or (alfe-open-ccs-active-p) (alfe-open-arg-active-p)))

;; T when AutoLISP is Unicode (LISPSYS 1 or 2), where AutoCAD's OPEN takes
;; its third argument. LISPSYS is read when AutoCAD starts; a CAD without it
;; (before 2021) is the ANSI case.
(defun alfe-lispsys-unicode-p ( / alfe--v)
  (setq alfe--v (vl-catch-all-apply 'getvar (list "LISPSYS")))
  (and (not (vl-catch-all-error-p alfe--v))
       (member alfe--v '(1 2))))

;; One warning per distinct text and run, on alfe's error channel.
(setq *alfe-open-warned* nil)
(defun alfe-open-warn (alfe--text)
  (if (not (member alfe--text *alfe-open-warned*))
    (progn
      (setq *alfe-open-warned* (cons alfe--text *alfe-open-warned*))
      (autolisp-log-err (strcat "WARN " alfe--text))))
  nil)

;; T iff ARGS is (path mode) with a plain "w" or "a" mode.
(defun alfe-open-plain-write-p (alfe--args)
  (and (= (length alfe--args) 2)
       (= (type (cadr alfe--args)) 'STR)
       (member (strcase (cadr alfe--args)) '("W" "A"))))

;; (open path mode [enc]) with its arguments as ONE list. A plain "w" / "a"
;; mode (no ",ccs=" of its own, no third argument) gets ",ccs=<ccs>"
;; appended, or the third argument <arg> when LISPSYS is 1 or 2. If the CAD
;; refuses either, the plain mode is used. Every other call is passed to OPEN
;; unchanged.
(defun alfe-open* (alfe--args / alfe--f)
  (cond
    ((and (alfe-open-ccs-active-p) (alfe-open-plain-write-p alfe--args))
     (setq alfe--f (vl-catch-all-apply
                     'open
                     (list (car alfe--args)
                           (strcat (cadr alfe--args) ",ccs=" *ALFE-OPEN-WRITE-CCS*))))
     (if (or (null alfe--f) (vl-catch-all-error-p alfe--f))
       (open (car alfe--args) (cadr alfe--args))
       alfe--f))
    ((and (alfe-open-arg-active-p) (alfe-open-plain-write-p alfe--args))
     (cond
       ((not (alfe-lispsys-unicode-p))
        (alfe-open-warn
          (strcat "-Efile-write: not forwarded, LISPSYS is "
                  (vl-prin1-to-string (getvar "LISPSYS"))
                  ": AutoCAD's OPEN takes an encoding only at LISPSYS 1 or 2"
                  " (measured, AutoCAD 2022); files are written in cp1252."))
        (open (car alfe--args) (cadr alfe--args)))
       (T
        (setq alfe--f (vl-catch-all-apply
                        'open
                        (list (car alfe--args) (cadr alfe--args)
                              *ALFE-OPEN-WRITE-ARG*)))
        (if (or (null alfe--f) (vl-catch-all-error-p alfe--f))
          (open (car alfe--args) (cadr alfe--args))
          alfe--f))))
    (T (apply 'open alfe--args))))

;; T iff FORM contains a native princ/print/prin1/load CALL that needs
;; rewriting. Walks without consing; stops at QUOTE / FUNCTION so quoted
;; data never false-positives. This is the CONS-IDENTITY GUARD: unless a
;; form actually contains one of these calls, alfe-rewrite-form must return
;; it UNTOUCHED. Re-consing a form and then eval'ing it breaks on the CAD
;; backends -- the reader attaches per-cell metadata that a rebuilt cons
;; lacks, and AutoCAD then fails eval'ing it (observed as "division par
;; zero" on accoreconsole for EVERY alfe-load, ASCII or not). The princ
;; normalizer (autolisp-normalize-princ-call) is written the same way for
;; the same reason. OPEN counts only while *ALFE-OPEN-WRITE-CCS* or
;; *ALFE-OPEN-WRITE-ARG* is set (alfe-open-rewrite-p), so without a forwarded
;; -Efile-write nothing more is rebuilt.
(defun alfe-form-needs-rewrite-p (alfe--form / alfe--head alfe--s)
  (cond
    ((atom alfe--form) nil)
    ((not (listp alfe--form)) nil)
    ((null alfe--form) nil)
    (T
     (setq alfe--head (car alfe--form))
     (cond
       ((and (= (type alfe--head) 'SYM)
             (progn (setq alfe--s (strcase (vl-symbol-name alfe--head)))
                    (or (= alfe--s "QUOTE") (= alfe--s "FUNCTION"))))
        nil)
       ((and (= (type alfe--head) 'SYM)
             (or (= alfe--s "PRINC") (= alfe--s "PRINT") (= alfe--s "PRIN1") (= alfe--s "LOAD")
                 (and (= alfe--s "PROMPT") (= (length alfe--form) 2))
                 (and (= alfe--s "TERPRI") (= (length alfe--form) 1))
                 (and (= alfe--s "OPEN") (alfe-open-rewrite-p))))
        T)
       (T
        (cond
          ((alfe-form-needs-rewrite-p (car alfe--form)) T)
          ((alfe-form-needs-rewrite-p (cdr alfe--form)) T)
          (T nil)))))))

;; Rewrite a form's native operator calls into alfe-* calls. The star forms
;; take the arg list, so a variadic call maps to a fixed-arity one. Only
;; called (via alfe-rewrite-form) when the pre-check found a call to rewrite,
;; so a form with none keeps its reader-built cons cells intact.
(defun alfe-rewrite-form-impl (alfe--form / alfe--head alfe--s)
  (cond
    ((atom alfe--form) alfe--form)
    ((not (listp alfe--form)) alfe--form)
    ((null alfe--form) alfe--form)
    (T
     (setq alfe--head (car alfe--form))
     (cond
       ((and (= (type alfe--head) 'SYM)
             (progn (setq alfe--s (strcase (vl-symbol-name alfe--head)))
                    (or (= alfe--s "QUOTE") (= alfe--s "FUNCTION"))))
        alfe--form)
       ((and (= (type alfe--head) 'SYM) (= alfe--s "PRINC"))
        (list 'alfe-princ* (cons 'list (mapcar 'alfe-rewrite-form (cdr alfe--form)))))
       ((and (= (type alfe--head) 'SYM) (= alfe--s "PRINT"))
        (list 'alfe-print* (cons 'list (mapcar 'alfe-rewrite-form (cdr alfe--form)))))
       ((and (= (type alfe--head) 'SYM) (= alfe--s "PRIN1"))
        (list 'alfe-prin1* (cons 'list (mapcar 'alfe-rewrite-form (cdr alfe--form)))))
       ((and (= (type alfe--head) 'SYM) (= alfe--s "LOAD"))
        (list 'alfe-load* (cons 'list (mapcar 'alfe-rewrite-form (cdr alfe--form)))))
       ;; prompt / terpri: alfe leaves the primitives alone on a host
       ;; without &rest (alfe-autocad-fixed-arity-output-shadows), so their
       ;; output reaches alfe's stream only through these rewrites.
       ((and (= (type alfe--head) 'SYM) (= alfe--s "PROMPT") (= (length alfe--form) 2))
        (list 'autolisp-emit-prompt (alfe-rewrite-form (cadr alfe--form))))
       ((and (= (type alfe--head) 'SYM) (= alfe--s "TERPRI") (= (length alfe--form) 1))
        (list 'autolisp-princ-newline))
       ((and (= (type alfe--head) 'SYM) (= alfe--s "OPEN") (alfe-open-rewrite-p))
        (list 'alfe-open* (cons 'list (mapcar 'alfe-rewrite-form (cdr alfe--form)))))
       (T
        (mapcar 'alfe-rewrite-form alfe--form))))))

;; Cons-identity-preserving entry point: an untouched form is returned as-is
;; (same cons cells), so only forms that really carry a native operator call
;; are rebuilt. See alfe-form-needs-rewrite-p.
(defun alfe-rewrite-form (alfe--form)
  (if (alfe-form-needs-rewrite-p alfe--form)
    (alfe-rewrite-form-impl alfe--form)
    alfe--form))

(defun alfe-eval-rewritten-form (alfe--form)
  (eval (alfe-rewrite-form alfe--form)))

;; --- -Efile-write on EVERY action, not only in alfe-loaded code ----------
;;
;; alfe-efile-write-not-applied-to-l-file (pjb 2026-10-08: "apply
;; -Efile-write to -l and -x too"). The -l file, -x forms, --main, REPL input
;; and every other protocol request reach the CAD through
;; autolisp-eval-request-source, which hands the request's own TEXT to the
;; CAD's native LOAD (alfe-cad-transport-rounds-reals: a re-print loses the
;; digits of a real). So OPEN is rewritten there IN THE TEXT: each OPEN call
;; "(open a b)" becomes "(alfe-open* (list a b))", and every other character
;; of the source is kept as written. Shadowing OPEN itself cannot do it:
;; AutoCAD has no &rest, and OPEN takes two or three arguments.
;;
;; Only OPEN, and only while -Efile-write is forwarded (alfe-open-rewrite-p):
;; without it nothing here runs and no request changes. princ/print/prin1/
;; load keep their own (request-path) handling -- unlike alfe-load, which
;; rewrites them too.

;; T iff FORM contains an OPEN call, outside QUOTE / FUNCTION. Walks without
;; consing, like alfe-form-needs-rewrite-p, but for OPEN alone.
(defun alfe-form-has-open-call-p (alfe--form / alfe--head alfe--s)
  (cond
    ((atom alfe--form) nil)
    ((not (listp alfe--form)) nil)
    ((null alfe--form) nil)
    (T
     (setq alfe--head (car alfe--form))
     (cond
       ((and (= (type alfe--head) 'SYM)
             (progn (setq alfe--s (strcase (vl-symbol-name alfe--head)))
                    (or (= alfe--s "QUOTE") (= alfe--s "FUNCTION"))))
        nil)
       ((and (= (type alfe--head) 'SYM) (= alfe--s "OPEN")) T)
       ((alfe-form-has-open-call-p (car alfe--form)) T)
       ((alfe-form-has-open-call-p (cdr alfe--form)) T)
       (T nil)))))

(defun alfe-rewrite-open-calls-impl (alfe--form / alfe--head alfe--s)
  (cond
    ((atom alfe--form) alfe--form)
    ((not (listp alfe--form)) alfe--form)
    ((null alfe--form) alfe--form)
    (T
     (setq alfe--head (car alfe--form))
     (cond
       ((and (= (type alfe--head) 'SYM)
             (progn (setq alfe--s (strcase (vl-symbol-name alfe--head)))
                    (or (= alfe--s "QUOTE") (= alfe--s "FUNCTION"))))
        alfe--form)
       ((and (= (type alfe--head) 'SYM) (= alfe--s "OPEN"))
        (list 'alfe-open* (cons 'list (mapcar 'alfe-rewrite-open-calls (cdr alfe--form)))))
       (T
        (mapcar 'alfe-rewrite-open-calls alfe--form))))))

;; FORM with its OPEN calls turned into alfe-open* calls -- the SAME conses
;; when it has none (the cons-identity guard of alfe-rewrite-form).
(defun alfe-rewrite-open-calls (alfe--form)
  (if (alfe-form-has-open-call-p alfe--form)
    (alfe-rewrite-open-calls-impl alfe--form)
    alfe--form))

;; T iff a request FORM must have its OPEN calls rewritten: -Efile-write is
;; forwarded AND the form calls OPEN.
(defun alfe-open-request-p (alfe--form)
  (and (alfe-open-rewrite-p) (alfe-form-has-open-call-p alfe--form)))

(defun alfe-open-text-delimiter-p (alfe--ch)
  (member alfe--ch '(" " "\t" "\r" "\n" "(" ")" "'" "\"" ";")))

;; The token heading the list whose open paren is at IDX of TEXT, as
;; (START . TOKEN), or NIL when the list starts with no token.
(defun alfe-open-text-head (alfe--text alfe--idx alfe--len / alfe--j alfe--start)
  (setq alfe--j (+ alfe--idx 1))
  (while (and (<= alfe--j alfe--len) (member (substr alfe--text alfe--j 1) '(" " "\t" "\r" "\n")))
    (setq alfe--j (+ alfe--j 1)))
  (setq alfe--start alfe--j)
  (while (and (<= alfe--j alfe--len) (not (alfe-open-text-delimiter-p (substr alfe--text alfe--j 1))))
    (setq alfe--j (+ alfe--j 1)))
  (if (> alfe--j alfe--start) (cons alfe--start (substr alfe--text alfe--start (- alfe--j alfe--start))) nil))

;; TEXT, the source of one form, with every OPEN call "(open ARGS)" written
;; "(alfe-open* (list ARGS))" -- the textual twin of alfe-rewrite-open-calls:
;; a list quoted by ' or headed by QUOTE / FUNCTION is left alone, strings and
;; comments (; and ;| |;) are skipped. Nothing else of TEXT changes, so a real
;; literal keeps every digit it was written with.
(defun alfe-open-rewrite-text (alfe--text / alfe--idx alfe--len alfe--ch alfe--nx alfe--stack alfe--quoted alfe--pending alfe--in-string alfe--escape alfe--in-comment alfe--in-block alfe--head alfe--s alfe--child-quoted alfe--open-p alfe--edits)
  (setq alfe--idx 1)
  (setq alfe--len (strlen alfe--text))
  (setq alfe--stack nil)
  (setq alfe--pending nil)
  (setq alfe--in-string nil)
  (setq alfe--escape nil)
  (setq alfe--in-comment nil)
  (setq alfe--in-block nil)
  (setq alfe--edits nil)
  (while (<= alfe--idx alfe--len)
    (setq alfe--ch (substr alfe--text alfe--idx 1))
    (setq alfe--nx (if (< alfe--idx alfe--len) (substr alfe--text (+ alfe--idx 1) 1) ""))
    (cond
      (alfe--in-block
       (if (and (= alfe--ch "|") (= alfe--nx ";"))
         (progn (setq alfe--in-block nil) (setq alfe--idx (+ alfe--idx 1)))))
      (alfe--in-comment
       (if (= alfe--ch "\n") (setq alfe--in-comment nil)))
      (alfe--in-string
       (cond
         (alfe--escape (setq alfe--escape nil))
         ((= alfe--ch "\\") (setq alfe--escape T))
         ((= alfe--ch "\"") (setq alfe--in-string nil))))
      ((= alfe--ch ";")
       (if (= alfe--nx "|")
         (progn (setq alfe--in-block T) (setq alfe--idx (+ alfe--idx 1)))
         (setq alfe--in-comment T)))
      ((= alfe--ch "\"")
       (setq alfe--in-string T)
       (setq alfe--pending nil))
      ((= alfe--ch "'")
       (setq alfe--pending T))
      ((= alfe--ch "(")
       (setq alfe--quoted (or alfe--pending (and alfe--stack (car (car alfe--stack)))))
       (setq alfe--pending nil)
       (setq alfe--child-quoted alfe--quoted)
       (setq alfe--open-p nil)
       (if (not alfe--quoted)
         (progn
           (setq alfe--head (alfe-open-text-head alfe--text alfe--idx alfe--len))
           (if alfe--head
             (progn
               (setq alfe--s (strcase (cdr alfe--head)))
               (cond
                 ((= alfe--s "OPEN")
                  (setq alfe--open-p T)
                  (setq alfe--edits (cons (list (car alfe--head) (strlen (cdr alfe--head))
                                          "alfe-open* (list")
                                    alfe--edits)))
                 ((or (= alfe--s "QUOTE") (= alfe--s "FUNCTION"))
                  (setq alfe--child-quoted T)))))))
       (setq alfe--stack (cons (list alfe--child-quoted alfe--open-p) alfe--stack)))
      ((= alfe--ch ")")
       (if alfe--stack
         (progn
           (if (cadr (car alfe--stack))
             (setq alfe--edits (cons (list alfe--idx 0 ")") alfe--edits)))
           (setq alfe--stack (cdr alfe--stack)))))
      ((member alfe--ch '(" " "\t" "\r" "\n")) nil)
      (T (setq alfe--pending nil)))
    (setq alfe--idx (+ alfe--idx 1)))
  ;; The edits were collected left to right; splice them in.
  (alfe-text-splice-edits alfe--text alfe--edits))

;; --- the princ/load normaliser, applied to the TEXT --------------------
;;
;; alfe-normalised-form-reals-autocad. On a host without &rest (AutoCAD),
;; autolisp-normalize-princ-call rewrites the princ/print/prin1/prompt/
;; terpri calls onto alfe-owned functions and pads a 1-argument load (see
;; the table above autolisp-output-call-target). That rebuilt FORM used to be PRINTED back
;; for the CAD with autolisp-form-source-text, and AutoCAD's rtos cannot
;; render 17 significant digits nor a 3-digit exponent: pi/2 lost its
;; last digit. alfe-normalize-princ-text makes the same rewrite IN THE
;; SOURCE TEXT -- "(princ X)" becomes "(autolisp-princ-to X nil)" -- and leaves every
;; other character as written, real literals included. Its result is used
;; only when it reads back EQUAL to the normalised form
;; (alfe-normalized-source-text); otherwise the form is printed as before.

;; Splice EDITS into TEXT. EDITS is a list of (POS LEN NEW), most recent
;; first, whose positions grow in discovery order: the LEN characters of
;; TEXT at POS (1-based) are replaced by NEW.
(defun alfe-text-splice-edits (alfe--text alfe--edits / alfe--out alfe--pos alfe--len alfe--e)
  (setq alfe--len (strlen alfe--text))
  (setq alfe--out "")
  (setq alfe--pos 1)
  (foreach alfe--e (reverse alfe--edits)
    (if (> (car alfe--e) alfe--pos)
      (setq alfe--out (strcat alfe--out (substr alfe--text alfe--pos (- (car alfe--e) alfe--pos)))))
    (setq alfe--out (strcat alfe--out (caddr alfe--e)))
    (setq alfe--pos (+ (car alfe--e) (cadr alfe--e))))
  (if (<= alfe--pos alfe--len)
    (strcat alfe--out (substr alfe--text alfe--pos))
    alfe--out))

;; EDITS with the edit E inserted where its position belongs. EDITS is most
;; recent first, so positions never increase along it; an edit at the same
;; position as an earlier one goes in front of it (applied after it).
(defun alfe-text-edit-insert (alfe--e alfe--edits)
  (cond
    ((null alfe--edits) (list alfe--e))
    ((>= (car alfe--e) (car (car alfe--edits))) (cons alfe--e alfe--edits))
    (T (cons (car alfe--edits) (alfe-text-edit-insert alfe--e (cdr alfe--edits))))))

;; STACK with the element count of its top frame incremented. A frame is
;; (QUOTED KIND COUNT HEAD-POS HEAD-LEN); see alfe-normalize-princ-text.
(defun alfe-normalize-text-count (alfe--stack / alfe--f)
  (if alfe--stack
    (progn
      (setq alfe--f (car alfe--stack))
      (cons (list (nth 0 alfe--f) (nth 1 alfe--f) (+ 1 (nth 2 alfe--f))
                  (nth 3 alfe--f) (nth 4 alfe--f))
            (cdr alfe--stack)))
    alfe--stack))

;; TEXT, the source of one form, with the rewrite of
;; autolisp-normalize-princ-call-impl made textually (the table above
;; autolisp-output-call-target): (princ X) -> (autolisp-princ-to X nil),
;; (princ X F) -> (autolisp-princ-to-file X F), (princ) / (terpri) ->
;; (autolisp-princ-newline), (prompt X) -> (autolisp-emit-prompt X),
;; (load X) -> (load X nil); print / prin1 likewise.
;; Like the form walker, it leaves alone a list quoted by ' or headed by
;; QUOTE / FUNCTION, and a list in the HEAD position of another list (the
;; walker never descends into a head). Strings and comments (; and ;| |;)
;; are skipped. The elements of each list are counted as the reader would
;; see them ('X is one element). Anything this scan gets wrong (a dotted
;; list, a reader syntax it does not know) is caught by the read-back check
;; of alfe-normalized-source-text.
(defun alfe-normalize-princ-text (alfe--text / alfe--idx alfe--len alfe--ch alfe--nx alfe--stack alfe--pending alfe--in-string alfe--escape alfe--in-comment alfe--in-block alfe--in-atom alfe--quoted alfe--child-quoted alfe--is-head alfe--kind alfe--head alfe--s alfe--f alfe--edits)
  (setq alfe--idx 1)
  (setq alfe--len (strlen alfe--text))
  (setq alfe--stack nil)
  (setq alfe--pending nil)
  (setq alfe--in-string nil)
  (setq alfe--escape nil)
  (setq alfe--in-comment nil)
  (setq alfe--in-block nil)
  (setq alfe--in-atom nil)
  (setq alfe--edits nil)
  (while (<= alfe--idx alfe--len)
    (setq alfe--ch (substr alfe--text alfe--idx 1))
    (setq alfe--nx (if (< alfe--idx alfe--len) (substr alfe--text (+ alfe--idx 1) 1) ""))
    (cond
      (alfe--in-block
       (if (and (= alfe--ch "|") (= alfe--nx ";"))
         (progn (setq alfe--in-block nil) (setq alfe--idx (+ alfe--idx 1)))))
      (alfe--in-comment
       (if (= alfe--ch "\n") (setq alfe--in-comment nil)))
      (alfe--in-string
       (cond
         (alfe--escape (setq alfe--escape nil))
         ((= alfe--ch "\\") (setq alfe--escape T))
         ((= alfe--ch "\"") (setq alfe--in-string nil))))
      ((= alfe--ch ";")
       (setq alfe--in-atom nil)
       (if (= alfe--nx "|")
         (progn (setq alfe--in-block T) (setq alfe--idx (+ alfe--idx 1)))
         (setq alfe--in-comment T)))
      ((= alfe--ch "\"")
       (setq alfe--in-atom nil)
       (if (not alfe--pending) (setq alfe--stack (alfe-normalize-text-count alfe--stack)))
       (setq alfe--pending nil)
       (setq alfe--in-string T))
      ((= alfe--ch "'")
       (setq alfe--in-atom nil)
       (if (not alfe--pending) (setq alfe--stack (alfe-normalize-text-count alfe--stack)))
       (setq alfe--pending T))
      ((= alfe--ch "(")
       (setq alfe--in-atom nil)
       (setq alfe--is-head nil)
       (if (not alfe--pending)
         (progn
           (setq alfe--stack (alfe-normalize-text-count alfe--stack))
           (if (and alfe--stack (= (nth 2 (car alfe--stack)) 1))
             (setq alfe--is-head T))))
       (setq alfe--quoted (or alfe--pending alfe--is-head
                              (and alfe--stack (car (car alfe--stack)))))
       (setq alfe--pending nil)
       (setq alfe--child-quoted alfe--quoted)
       (setq alfe--kind nil)
       (setq alfe--head nil)
       (if (not alfe--quoted)
         (progn
           (setq alfe--head (alfe-open-text-head alfe--text alfe--idx alfe--len))
           (if alfe--head
             (progn
               (setq alfe--s (strcase (cdr alfe--head)))
               (cond
                 ((member alfe--s '("PRINC" "PRINT" "PRIN1" "LOAD" "PROMPT" "TERPRI"))
                  (setq alfe--kind alfe--s))
                 ((or (= alfe--s "QUOTE") (= alfe--s "FUNCTION"))
                  (setq alfe--child-quoted T)))))))
       (setq alfe--stack
             (cons (list alfe--child-quoted alfe--kind 0
                         (if alfe--head (car alfe--head) 0)
                         (if alfe--head (strlen (cdr alfe--head)) 0))
                   alfe--stack)))
      ((= alfe--ch ")")
       (setq alfe--in-atom nil)
       (setq alfe--pending nil)
       (if alfe--stack
         (progn
           (setq alfe--f (car alfe--stack))
           (setq alfe--kind (nth 1 alfe--f))
           ;; The element count includes the head. A head is replaced only
           ;; here, at the closing parenthesis, after the edits of the
           ;; calls nested in it: alfe-text-edit-insert keeps the edit list
           ;; ordered by position.
           (cond
             ((null alfe--kind) nil)
             ((and (member alfe--kind '("PRINC" "TERPRI")) (= (nth 2 alfe--f) 1))
              (setq alfe--edits (alfe-text-edit-insert
                                  (list (nth 3 alfe--f) (nth 4 alfe--f) "autolisp-princ-newline")
                                  alfe--edits)))
             ((= alfe--kind "TERPRI") nil)
             ((and (= alfe--kind "LOAD") (= (nth 2 alfe--f) 2))
              (setq alfe--edits (alfe-text-edit-insert (list alfe--idx 0 " nil") alfe--edits)))
             ((= alfe--kind "LOAD") nil)
             ((and (= alfe--kind "PROMPT") (= (nth 2 alfe--f) 2))
              (setq alfe--edits (alfe-text-edit-insert
                                  (list (nth 3 alfe--f) (nth 4 alfe--f) "autolisp-emit-prompt")
                                  alfe--edits)))
             ((= alfe--kind "PROMPT") nil)
             ((> (nth 2 alfe--f) 3) nil)
             (T
              (setq alfe--edits (alfe-text-edit-insert
                                  (list (nth 3 alfe--f) (nth 4 alfe--f)
                                        (strcase (vl-symbol-name (autolisp-output-call-target
                                                                  alfe--kind (= (nth 2 alfe--f) 3)))
                                                 T))
                                  alfe--edits))
              (cond
                ((= (nth 2 alfe--f) 1)
                 (setq alfe--edits (alfe-text-edit-insert (list alfe--idx 0 " \"\" nil") alfe--edits)))
                ((= (nth 2 alfe--f) 2)
                 (setq alfe--edits (alfe-text-edit-insert (list alfe--idx 0 " nil") alfe--edits))))))
           (setq alfe--stack (cdr alfe--stack)))))
      ((member alfe--ch '(" " "\t" "\r" "\n"))
       (setq alfe--in-atom nil))
      (T
       (if (not alfe--in-atom)
         (progn
           (if (not alfe--pending) (setq alfe--stack (alfe-normalize-text-count alfe--stack)))
           (setq alfe--pending nil)
           (setq alfe--in-atom T)))))
    (setq alfe--idx (+ alfe--idx 1)))
  (alfe-text-splice-edits alfe--text alfe--edits))

;; Source text for NORMALIZED -- FORM after autolisp-normalize-princ-call --
;; made from SOURCE, the text FORM was read from, or NIL when there is none
;; that can be trusted. When the normaliser left FORM alone (EQ), SOURCE
;; itself, provided it reads back EQUAL to FORM. When it rebuilt FORM,
;; SOURCE rewritten by alfe-normalize-princ-text, provided THAT reads back
;; EQUAL to NORMALIZED: the CAD then evaluates exactly the normalised form,
;; with every real literal as the user wrote it. NIL sends the caller to
;; the printer (autolisp-form-source-text).
(defun alfe-normalized-source-text (alfe--form alfe--normalized alfe--source / alfe--text alfe--back)
  (cond
    ((/= (type alfe--source) 'STR) nil)
    ((eq alfe--normalized alfe--form)
     (setq alfe--back (vl-catch-all-apply 'autolisp-read-source-text (list alfe--source)))
     (if (and (not (vl-catch-all-error-p alfe--back)) (equal alfe--back alfe--form))
       alfe--source
       nil))
    (T
     (setq alfe--text (vl-catch-all-apply 'alfe-normalize-princ-text (list alfe--source)))
     (if (vl-catch-all-error-p alfe--text)
       (setq alfe--text nil))
     (if alfe--text
       (setq alfe--back (vl-catch-all-apply 'autolisp-read-source-text (list alfe--text))))
     (if (and alfe--text (not (vl-catch-all-error-p alfe--back)) (equal alfe--back alfe--normalized))
       alfe--text
       nil))))

;; The text the CAD is given for a request FORM that calls OPEN while
;; -Efile-write is forwarded. NORMALIZED is FORM after the princ normaliser,
;; SOURCE the text FORM was read from (or NIL). When a text for NORMALIZED
;; can be made from SOURCE (alfe-normalized-source-text: SOURCE itself, or
;; SOURCE with its princ calls padded), its OPEN calls are rewritten
;; textually -- and the result used only if it reads back EQUAL to the
;; form-walk rewrite, so the CAD evaluates exactly what alfe-load would have.
;; Otherwise the rewritten form is printed with autolisp-form-source-text,
;; reals at full precision.
(defun alfe-open-request-text (alfe--form alfe--normalized alfe--source / alfe--rewritten alfe--base alfe--text alfe--back)
  (setq alfe--rewritten (alfe-rewrite-open-calls alfe--normalized))
  (setq alfe--base (alfe-normalized-source-text alfe--form alfe--normalized alfe--source))
  (if alfe--base
    (progn
      (setq alfe--text (vl-catch-all-apply 'alfe-open-rewrite-text (list alfe--base)))
      (if (vl-catch-all-error-p alfe--text)
        (setq alfe--text nil))
      (if alfe--text
        (setq alfe--back (vl-catch-all-apply 'autolisp-read-source-text (list alfe--text))))
      (if (and alfe--text (not (vl-catch-all-error-p alfe--back)) (equal alfe--back alfe--rewritten))
        alfe--text
        (autolisp-form-source-text alfe--rewritten)))
    (autolisp-form-source-text alfe--rewritten)))

(defun autolisp-internal-protocol-load-p (alfe--path)
  (and (= (type alfe--path) 'STR)
       (wcmatch alfe--path "*protocol-request-*.lsp")))

(defun autolisp-load-form-p (alfe--form)
  (and (listp alfe--form)
       alfe--form
       (= (type (car alfe--form)) 'SYM)
       (= (strcase (vl-symbol-name (car alfe--form))) "LOAD")))

;; --- the output normaliser (hosts without &rest: AutoCAD) ---------------
;;
;; alfe-autocad-fixed-arity-output-shadows. On a host whose defun has no
;; &rest, alfe leaves princ / print / prin1 / prompt / terpri ALONE -- a
;; fixed-arity redefinition broke every caller alfe does not rewrite (VLX,
;; FAS, natively loaded files, reactors: "too few arguments") -- and instead
;; rewrites the calls of the code IT evaluates onto alfe-owned fixed-arity
;; functions, whose output reaches alfe's stream:
;;   (princ)                     -> (autolisp-princ-newline)
;;   (princ X)    / (princ X F)  -> (autolisp-princ-to X nil) / (autolisp-princ-to-file X F)
;;   (print)      / (prin1)      -> (autolisp-print-to "" nil) / (autolisp-prin1-to "" nil)
;;   (print X ..) / (prin1 X ..) -> (autolisp-print-to X nil)  / (autolisp-prin1-to X nil), ...
;;                                  and the *-to-file ones with a FILE argument
;;   (prompt X)                  -> (autolisp-emit-prompt X)
;;   (terpri)                    -> (autolisp-princ-newline)
;;   (load X)                    -> (load X nil)
;; A call with more arguments than the primitive takes is left as written,
;; so the CAD reports the arity error itself. load keeps its own head: a 1-arg
;; (load X) is padded because a vertical application may shadow load with a
;; fixed (file onfailure) arity -- a padded native load is the same call.
;; (On &rest hosts autolisp-normalize-princ-call is the identity, so none of
;; this runs -- BricsCAD is unaffected.)

;; The alfe-owned function a call headed by S ("PRINC" / "PRINT" / "PRIN1")
;; is rewritten onto: the *-to-file one when the call has its FILE argument
;; (FILE-P), which leaves a NIL file to the CAD's own primitive.
(defun autolisp-output-call-target (alfe--s alfe--file-p)
  (cond
    ((= alfe--s "PRINC") (if alfe--file-p 'autolisp-princ-to-file 'autolisp-princ-to))
    ((= alfe--s "PRINT") (if alfe--file-p 'autolisp-print-to-file 'autolisp-print-to))
    (T (if alfe--file-p 'autolisp-prin1-to-file 'autolisp-prin1-to))))

;; Cheap-walk pre-check: T iff FORM contains a call the normaliser rewrites
;; (see the table above). Walks the tree without consing. Stops at QUOTE /
;; FUNCTION exactly like the rewriter, so quoted data doesn't false-positive.
(defun autolisp-form-has-output-call-p (alfe--form / alfe--head alfe--s)
  (cond
    ((atom alfe--form) nil)
    ((not (listp alfe--form)) nil)
    ((null alfe--form) nil)
    (T
      (setq alfe--head (car alfe--form))
      (cond
        ((and (= (type alfe--head) 'SYM)
              (progn (setq alfe--s (strcase (vl-symbol-name alfe--head)))
                     (or (= alfe--s "QUOTE") (= alfe--s "FUNCTION"))))
          nil)
        ((and (= (type alfe--head) 'SYM)
              (or (= alfe--s "PRINC") (= alfe--s "PRINT") (= alfe--s "PRIN1"))
              (< (length alfe--form) 4))          ; 0, 1 or 2 arguments
          T)
        ((and (= (type alfe--head) 'SYM)
              (= alfe--s "PROMPT")
              (= (length alfe--form) 2))
          T)
        ((and (= (type alfe--head) 'SYM)
              (= alfe--s "TERPRI")
              (= (length alfe--form) 1))
          T)
        ((and (= (type alfe--head) 'SYM)
              (= alfe--s "LOAD")
              (= (length alfe--form) 2))          ; 1-arg (load X)
          T)
        (T
          (cond
            ((autolisp-form-has-output-call-p (car alfe--form)) T)
            ((autolisp-form-has-output-call-p (cdr alfe--form)) T)
            (T nil)))))))

;; The actual rewriter -- only called from `autolisp-normalize-princ-call'
;; when the pre-check confirmed there IS at least one call to rewrite.
;; Rebuilds cons cells (necessary to inject the rewrite); see the comment on
;; autolisp-normalize-princ-call about why we don't want this to run
;; otherwise. The value contract is preserved: the alfe-owned functions
;; return what the primitives return.
(defun autolisp-normalize-princ-call-impl (alfe--form / alfe--head alfe--s)
  (cond
    ((atom alfe--form)
     alfe--form)
    ((and (listp alfe--form) alfe--form)
     (setq alfe--head (car alfe--form))
     (cond
       ((and (= (type alfe--head) 'SYM)
             (progn (setq alfe--s (strcase (vl-symbol-name alfe--head)))
                    (or (= alfe--s "QUOTE") (= alfe--s "FUNCTION"))))
        alfe--form)
       ((and (= (type alfe--head) 'SYM)
             (or (= alfe--s "PRINC") (= alfe--s "PRINT") (= alfe--s "PRIN1"))
             (< (length alfe--form) 4))
        (cond
          ((= (length alfe--form) 1)
           (if (= alfe--s "PRINC")
             (list 'autolisp-princ-newline)
             (list (autolisp-output-call-target alfe--s nil) "" nil)))
          ((= (length alfe--form) 2)
           (list (autolisp-output-call-target alfe--s nil)
                 (autolisp-normalize-princ-call-impl (cadr alfe--form))
                 nil))
          (T
           (list (autolisp-output-call-target alfe--s T)
                 (autolisp-normalize-princ-call-impl (cadr alfe--form))
                 (autolisp-normalize-princ-call-impl (caddr alfe--form))))))
       ((and (= (type alfe--head) 'SYM)
             (= alfe--s "PROMPT")
             (= (length alfe--form) 2))
        (list 'autolisp-emit-prompt
              (autolisp-normalize-princ-call-impl (cadr alfe--form))))
       ((and (= (type alfe--head) 'SYM)
             (= alfe--s "TERPRI")
             (= (length alfe--form) 1))
        (list 'autolisp-princ-newline))
       ((and (= (type alfe--head) 'SYM)
             (= alfe--s "LOAD")
             (= (length alfe--form) 2))
        (list alfe--head
              (autolisp-normalize-princ-call-impl (cadr alfe--form))
              nil))
       (T
        (cons alfe--head (mapcar 'autolisp-normalize-princ-call-impl (cdr alfe--form))))))
    (T
     alfe--form)))

;; Rewrite the output calls of FORM onto the alfe-owned functions (table
;; above), on a host without &rest.
;;
;; CONS-IDENTITY-PRESERVING: when the form contains no such call, we return
;; FORM untouched. The previous version recursively rebuilt every cons cell
;; unconditionally; under BricsCAD V26 that destroyed the read-time per-cell
;; metadata that the runtime's `mapcar' walker consults to recognise an
;; embedded `(lambda ...)' as a function literal -- and so a form like
;;   (mapcar (lambda (x) (cons x x)) '(1 2 3))
;; came out of `(eval form)' fine on the raw command line but failed with
;; `bad argument type <1>; expected <CONS> at [car]' when sent through the
;; alfe protocol bridge (which had wrapped the form in `(print ...)' and
;; re-cons'd it via normalize before eval'ing). The cheap pre-check avoids
;; the rebuild entirely for every form that has no output call.
(defun autolisp-normalize-princ-call (alfe--form)
  (if (autolisp-form-has-output-call-p alfe--form)
    (autolisp-normalize-princ-call-impl alfe--form)
    alfe--form))

(defun autolisp-eval-load-form (alfe--form)
  ;; The LOAD argument must be EVALUATED before it reaches the source loader:
  ;; (load p) / (load (strcat dir "f.lsp")) are as valid as (load "f.lsp").
  ;; Passing (cadr form) raw made findfile see the unevaluated expression and
  ;; fail with "bad argument type <P>; expected <STRING>" for anything but a
  ;; string literal (alfe-load-form-argument-not-evaluated). (eval x) on a
  ;; string literal is the string itself, so literals keep working.
  (cond
    ((and (= (length alfe--form) 2)
          (autolisp-internal-protocol-load-p (cadr alfe--form)))
     (eval alfe--form))
    ((= (length alfe--form) 2)
     (autolisp-source-load (eval (cadr alfe--form))))
    ((and (= (length alfe--form) 3)
          (autolisp-internal-protocol-load-p (cadr alfe--form)))
     (eval alfe--form))
    ((= (length alfe--form) 3)
     (autolisp-source-load-with-onfailure (eval (cadr alfe--form)) (eval (caddr alfe--form))))
    (T
     (eval alfe--form))))

(defun autolisp-eval-request-form (alfe--form)
  (setq alfe--form (autolisp-normalize-princ-call alfe--form))
  (if (autolisp-load-form-p alfe--form)
    (autolisp-eval-load-form alfe--form)
    ;; -Efile-write reaches the OPEN calls of every request
    ;; (alfe-efile-write-not-applied-to-l-file); the form is untouched
    ;; unless it is forwarded and the form calls OPEN.
    (eval (if (alfe-open-request-p alfe--form)
            (alfe-rewrite-open-calls alfe--form)
            alfe--form))))

;; The same request, with the SOURCE TEXT the form was read from (or NIL
;; when there is none). Every caller that read the form from text passes
;; that text along: alfe's run-common.lsp redefines this function to hand
;; the TEXT itself to the CAD's native LOAD instead of printing the form
;; back, which lost the digits of every real literal
;; (alfe-cad-transport-rounds-reals). Here, with no such override, the
;; text is not needed and the form is evaluated as before.
(defun autolisp-eval-request-source (alfe--form alfe--text)
  (autolisp-eval-request-form alfe--form))

;; The text of the FIRST form in TEXT -- leading blanks and comments
;; dropped, nothing after the form kept -- i.e. exactly what READ consumed
;; from it. NIL when TEXT is not a string or holds no complete form.
(defun autolisp-first-form-text (alfe--text / alfe--trimmed alfe--end)
  (if (= (type alfe--text) 'STR)
    (progn
      (setq alfe--trimmed (autolisp-source-trim-leading-junk alfe--text))
      (setq alfe--end (autolisp-source-first-form-end alfe--trimmed))
      (if alfe--end
        (substr alfe--trimmed 1 alfe--end)
        nil))
    nil))

(defun autolisp-run-load (alfe--idx alfe--path / alfe--r alfe--olderr)
  (autolisp-mark-begin "LOAD" alfe--idx)
  (autolisp-log-out (strcat "LOAD " alfe--path))
  (setq *AUTOLISP_CAPTURE_STDOUT* T)
  (setq *AUTOLISP_ERROR_MSG* nil)
  (setq alfe--olderr *error*)
  (setq *error* autolisp-trap-error)
  (setq alfe--r (autolisp-source-load alfe--path))
  (setq *error* alfe--olderr)
  (setq *AUTOLISP_CAPTURE_STDOUT* nil)
  (if *AUTOLISP_QUIT_REQUESTED*
    (autolisp-raise *AUTOLISP_QUIT_SIGNAL*)
    (if (autolisp-quit-signal-p *AUTOLISP_ERROR_MSG*)
      (autolisp-raise *AUTOLISP_QUIT_SIGNAL*)
    (if *AUTOLISP_ERROR_MSG*
      (progn
        (autolisp-log-err
          (strcat "ERROR load " alfe--path ": "
                  (autolisp-effective-error-message *AUTOLISP_ERROR_MSG*)))
        (autolisp-clear-last-error-context)
        (autolisp-mark-end "LOAD" alfe--idx 1)
        nil)
      (progn
        (autolisp-log-out (strcat "LOADED " alfe--path))
        (autolisp-mark-end "LOAD" alfe--idx 0)
        T)))))

(defun autolisp-trap-error (alfe--msg)
  (setq *AUTOLISP_ERROR_MSG* (autolisp-effective-error-message alfe--msg))
  (if (autolisp-quit-signal-p alfe--msg)
    (setq *AUTOLISP_QUIT_REQUESTED* T))
  nil)

(defun autolisp-run-eval-file (alfe--idx alfe--path / alfe--form-text alfe--form-read alfe--r alfe--olderr alfe--ok)
  (autolisp-mark-begin "EXPR" alfe--idx)
  (setq alfe--ok nil)
  (setq alfe--form-text (autolisp-slurp-file alfe--path))
  (if (null alfe--form-text)
    (progn
      (autolisp-log-err (strcat "ERROR read-file " alfe--path ": unable to open expression file"))
      (autolisp-mark-end "EXPR" alfe--idx 1))
    (progn
      (autolisp-log-out (strcat "EVAL " alfe--form-text))
      (setq *AUTOLISP_ERROR_MSG* nil)
      (setq alfe--olderr *error*)
      (setq *error* autolisp-trap-error)
      (setq alfe--form-read (autolisp-read-source-text alfe--form-text))
      (setq *error* alfe--olderr)
      (if *AUTOLISP_QUIT_REQUESTED*
        (autolisp-raise *AUTOLISP_QUIT_SIGNAL*)
        (if (autolisp-quit-signal-p *AUTOLISP_ERROR_MSG*)
          (autolisp-raise *AUTOLISP_QUIT_SIGNAL*)
        (if *AUTOLISP_ERROR_MSG*
          (progn
            (autolisp-log-err (strcat "ERROR read " alfe--form-text ": " *AUTOLISP_ERROR_MSG*))
            (autolisp-mark-end "EXPR" alfe--idx 1))
          (progn
            (setq *AUTOLISP_CAPTURE_STDOUT* T)
            (setq *AUTOLISP_ERROR_MSG* nil)
            (setq alfe--olderr *error*)
            (setq *error* autolisp-trap-error)
            (setq alfe--r (autolisp-eval-request-source
                            alfe--form-read
                            (autolisp-first-form-text alfe--form-text)))
            (setq *error* alfe--olderr)
            (setq *AUTOLISP_CAPTURE_STDOUT* nil)
            (if *AUTOLISP_QUIT_REQUESTED*
              (autolisp-raise *AUTOLISP_QUIT_SIGNAL*)
              (if (autolisp-quit-signal-p *AUTOLISP_ERROR_MSG*)
                (autolisp-raise *AUTOLISP_QUIT_SIGNAL*)
              (if *AUTOLISP_ERROR_MSG*
                (progn
                  (autolisp-log-err (strcat "ERROR eval " alfe--form-text ": " *AUTOLISP_ERROR_MSG*))
                  (autolisp-mark-end "EXPR" alfe--idx 1))
                (progn
                  (autolisp-log-out (strcat "RESULT " (autolisp-stdout-text alfe--r)))
                  (autolisp-mark-end "EXPR" alfe--idx 0)
                  (setq alfe--ok T)))))))))))
  alfe--ok)

(defun autolisp-run-main (alfe--idx alfe--main-name / alfe--sym-read alfe--r alfe--olderr)
  (autolisp-mark-begin "MAIN" alfe--idx)
  (autolisp-log-out (strcat "MAIN " alfe--main-name))
  (setq *AUTOLISP_ERROR_MSG* nil)
  (setq alfe--olderr *error*)
  (setq *error* autolisp-trap-error)
  (setq alfe--sym-read (read alfe--main-name))
  (setq *error* alfe--olderr)
  (if *AUTOLISP_QUIT_REQUESTED*
    (autolisp-raise *AUTOLISP_QUIT_SIGNAL*)
    (if (autolisp-quit-signal-p *AUTOLISP_ERROR_MSG*)
      (autolisp-raise *AUTOLISP_QUIT_SIGNAL*)
    (if *AUTOLISP_ERROR_MSG*
      (progn
        (autolisp-log-err (strcat "ERROR read-main " alfe--main-name ": " *AUTOLISP_ERROR_MSG*))
        (autolisp-mark-end "MAIN" alfe--idx 1)
        nil)
      (progn
        (setq *AUTOLISP_CAPTURE_STDOUT* T)
        (setq *AUTOLISP_ERROR_MSG* nil)
        (setq alfe--olderr *error*)
        (setq *error* autolisp-trap-error)
        (setq alfe--r (eval (list alfe--sym-read)))
        (setq *error* alfe--olderr)
        (setq *AUTOLISP_CAPTURE_STDOUT* nil)
        (if *AUTOLISP_QUIT_REQUESTED*
          (autolisp-raise *AUTOLISP_QUIT_SIGNAL*)
          (if (autolisp-quit-signal-p *AUTOLISP_ERROR_MSG*)
            (autolisp-raise *AUTOLISP_QUIT_SIGNAL*)
          (if *AUTOLISP_ERROR_MSG*
            (progn
              (autolisp-log-err (strcat "ERROR main " alfe--main-name ": " *AUTOLISP_ERROR_MSG*))
              (autolisp-mark-end "MAIN" alfe--idx 1)
              nil)
            (progn
              (autolisp-log-out (strcat "MAIN-RESULT " (autolisp-stdout-text alfe--r)))
              (autolisp-mark-end "MAIN" alfe--idx 0)
              T)))))))))

;; Quit the CAD WITHOUT SAVING, and without a prompt left unanswered. This
;; is alfe ending an unattended session (*AUTOLISP_QUIT_ON_FINISH*): it used
;; to answer QUIT's "Save changes?" with Y, and a drawing the run had
;; modified was then SAVED -- under the name of whatever the run last saved
;; it as, or through the Save As dialog for an unnamed drawing (FILEDIA 1):
;; a modal dialog nobody answers. The dxf-angles probe left AutoCAD stuck
;; exactly so, on its renamed dxf-angles-probe.dxf (2026-10-23). QUIT asks
;; only when there is something to save (DBMOD non-zero), so the answer is
;; given only then: No -- discard.
(defun autolisp-host-quit ()
  (if (getvar "FILEDIA") (setvar "FILEDIA" 0))
  (if (= 0 (getvar "DBMOD"))
    (command "_.QUIT")
    (command "_.QUIT" "_N")))

(setq *AUTOLISP_QUIT_SIGNAL* "__AUTOLISP_QUIT_SIGNAL__")
(setq *AUTOLISP_QUIT_REQUESTED* nil)
(setq *AUTOLISP_LOAD_STACK* nil)
(setq *AUTOLISP_LAST_ERROR_CONTEXT* nil)
(setq *CLLOAD_DEFAULT_LOADER* 'autolisp-source-load)

(defun autolisp-quit-signal-p (alfe--msg)
  (and (= (type alfe--msg) 'STR)
       (= alfe--msg *AUTOLISP_QUIT_SIGNAL*)))

;; Keep the vendor's own QUIT and EXIT before redefining them (once: a
;; second load of this file must not keep the redefinitions instead), so
;; that --script-line lines, run at the CAD's top level after the session,
;; get them back (see script-lines-scr-text in backend-cad-common.lisp).
(if (not *AUTOLISP_VENDOR_QUIT*) (setq *AUTOLISP_VENDOR_QUIT* quit))
(if (not *AUTOLISP_VENDOR_EXIT*) (setq *AUTOLISP_VENDOR_EXIT* exit))

(defun quit ()
  (setq *AUTOLISP_QUIT_REQUESTED* T)
  (autolisp-raise *AUTOLISP_QUIT_SIGNAL*))

(defun exit ()
  (quit))

(setq *AUTOLISP_TOTAL* 0)
(setq *AUTOLISP_OK* 0)
(setq *AUTOLISP_FAIL* 0)
(setq *AUTOLISP_ERROR* 0)
(setq *AUTOLISP_CAPTURE_STDOUT* nil)
(setq *AUTOLISP_ERROR_MSG* nil)
(setq *load-verbose* nil)

(defun autolisp-note-ok ()
  (setq *AUTOLISP_TOTAL* (+ *AUTOLISP_TOTAL* 1))
  (setq *AUTOLISP_OK* (+ *AUTOLISP_OK* 1)))

(defun autolisp-note-fail ()
  (setq *AUTOLISP_TOTAL* (+ *AUTOLISP_TOTAL* 1))
  (setq *AUTOLISP_FAIL* (+ *AUTOLISP_FAIL* 1)))

(defun autolisp-summary-line ()
  (strcat "TOTAL=" (itoa *AUTOLISP_TOTAL*)
          " OK=" (itoa *AUTOLISP_OK*)
          " FAIL=" (itoa *AUTOLISP_FAIL*)
          " ERROR=" (itoa *AUTOLISP_ERROR*)))

(autolisp-reset-file *AUTOLISP_OUTFILE*)
(autolisp-reset-file *AUTOLISP_ERRFILE*)
(autolisp-set-status 99)
(setq *AUTOLISP_LOG_STATE* nil)
(defun autolisp-safe-getvar (alfe--name / alfe--r)
  (setq alfe--r (vl-catch-all-apply 'getvar (list alfe--name)))
  (if (vl-catch-all-error-p alfe--r) nil alfe--r))

;; Actually safe: some sysvars are read-only on some hosts (LOGFILENAME is
;; read-only on both AutoCAD and BricsCAD -- only LOGFILEPATH is settable),
;; and a bare (setvar) on such a var SIGNALS, which previously aborted the
;; whole log-setup mid-way and surfaced as an error. Swallow the rejection
;; and return T only when the set took.
(defun autolisp-safe-setvar (alfe--name alfe--value / alfe--r)
  (setq alfe--r (vl-catch-all-apply 'setvar (list alfe--name alfe--value)))
  (not (vl-catch-all-error-p alfe--r)))

(defun autolisp-log-setup (/ alfe--old-mode alfe--old-path)
  ;; Direct the session log into our workdir via LOGFILEPATH -- the one
  ;; log sysvar that is writable on the real CAD hosts. LOGFILENAME is
  ;; read-only there, so we do NOT try to set it (the host keeps its
  ;; default log name in our directory, which is all we need). Every set
  ;; goes through autolisp-safe-setvar, so a host that also locks
  ;; LOGFILEPATH/LOGFILEMODE degrades quietly instead of erroring.
  (setq alfe--old-mode (autolisp-safe-getvar "LOGFILEMODE"))
  (setq alfe--old-path (autolisp-safe-getvar "LOGFILEPATH"))
  (autolisp-safe-setvar "LOGFILEPATH" *AUTOLISP_LOGDIR*)
  (autolisp-safe-setvar "LOGFILEMODE" 1)
  (list alfe--old-mode alfe--old-path))

(defun autolisp-log-restore (alfe--state / alfe--old-mode alfe--old-path)
  (if alfe--state
    (progn
      (setq alfe--old-mode (nth 0 alfe--state))
      (setq alfe--old-path (nth 1 alfe--state))
      (if alfe--old-path (autolisp-safe-setvar "LOGFILEPATH" alfe--old-path))
      (if alfe--old-mode (autolisp-safe-setvar "LOGFILEMODE" alfe--old-mode)))))

(setq _autolisp_log_setup_result (vl-catch-all-apply 'autolisp-log-setup nil))
(if (vl-catch-all-error-p _autolisp_log_setup_result)
  (progn
    (setq *AUTOLISP_LOG_STATE* nil)
    (autolisp-log-err
      (strcat "WARN log-setup: "
              (alfe-catch-all-message _autolisp_log_setup_result))))
  (setq *AUTOLISP_LOG_STATE* _autolisp_log_setup_result))
;; Write TEXT verbatim to an already-open file descriptor FILE, one
;; character at a time. write-char is NOT shadowed by the bootstrap, so
;; this reaches the genuine file. Used by the file-bound branch of the
;; output functions below (and of the &rest hosts' shadows): when the user passes a descriptor
;; opened with (open path "w"|"a"), the output must land in that file,
;; not in the captured-stdout / protocol slot. Going through
;; (ascii (substr ...)) avoids needing the original (now-shadowed)
;; printer to reach the file. Keep ASCII-only (see the note in
;; autolisp-source-load-run-body-impl): every byte > 127 has tripped a
;; BricsCAD / clautolisp LOAD failure.
(defun autolisp-write-string-to-file (alfe--text alfe--file / alfe--idx alfe--len)
  (setq alfe--idx 1)
  (setq alfe--len (strlen alfe--text))
  (while (<= alfe--idx alfe--len)
    (write-char (ascii (substr alfe--text alfe--idx 1)) alfe--file)
    (setq alfe--idx (+ alfe--idx 1)))
  nil)

;; alfe-autocad-fixed-arity-output-shadows: the bootstrap does NOT redefine
;; princ / print / prin1 / prompt. On a host without &rest (AutoCAD) a
;; redefinition can only be fixed-arity, and every caller alfe does not
;; rewrite -- a VLX / FAS, a file loaded with the native LOAD, a reactor --
;; then broke on it with "too few arguments". Instead the output goes through
;; these alfe-owned FIXED-ARITY functions, and the normaliser
;; (autolisp-normalize-princ-call / alfe-normalize-princ-text) rewrites the
;; HEADS of the calls in the text alfe loads: (princ X) becomes
;; (autolisp-princ-to X nil), (princ X F) (autolisp-princ-to X F), and so on.
;; Code that bypasses the normaliser calls the native primitives, which take
;; every documented arity: its output reaches the CAD's command line (and its
;; log, --cad-log) instead of alfe's stream, but it never breaks. On a host
;; WITH &rest, alfe's bridge (run-common.lsp) still installs variadic shadows
;; of the primitives themselves, which accept every arity too.
;;
;; All three honour AutoLISP's optional file-descriptor argument: a non-nil
;; FILE (a descriptor from (open path "w"|"a")) writes there instead of the
;; captured-stdout slot -- otherwise output destined for a user-opened file
;; leaks onto stdout. See issues/closed/alfe-bricscad-open.issue. FILE is nil
;; for the common no-descriptor call. The bridge redefines the three to frame
;; their output exactly as the variadic shadows do.
(defun autolisp-print-to (alfe--obj alfe--file)
  (if alfe--file
    (progn
      (autolisp-write-string-to-file
        (strcat "\n" (autolisp-stdout-text alfe--obj) " ") alfe--file)
      alfe--obj)
    (progn
      (autolisp-princ-newline)
      (autolisp-emit-user-out alfe--obj))))

(defun autolisp-princ-to (alfe--obj alfe--file)
  (if alfe--file
    (progn
      (autolisp-write-string-to-file (autolisp-str alfe--obj) alfe--file)
      alfe--obj)
    (progn
      (autolisp-emit-user-line (autolisp-str alfe--obj))
      alfe--obj)))

(defun autolisp-prin1-to (alfe--obj alfe--file)
  (if alfe--file
    (progn
      (autolisp-write-string-to-file (autolisp-stdout-text alfe--obj) alfe--file)
      alfe--obj)
    (autolisp-emit-user-out alfe--obj)))

(defun autolisp-princ-newline ()
  (if *AUTOLISP_CAPTURE_STDOUT*
    (autolisp-emit-user-line "")
    (terpri))
  nil)

;; (princ X F) / (print X F) / (prin1 X F) as written in the code alfe
;; evaluates: a file descriptor F writes there; a NIL F is handed to the CAD's
;; OWN primitive, so the CAD judges it -- AutoCAD 2022 rejects an explicit nil
;; ("bad argument type: FILE nil", measured), BricsCAD prints to its command
;; line -- and alfe-evaluated code behaves as the same code compiled into a
;; VLX (autocad-output-explicit-nil-file-rejected). Only the no-&rest
;; normaliser emits these; the primitives are not shadowed there.
(defun autolisp-princ-to-file (alfe--obj alfe--file)
  (if alfe--file (autolisp-princ-to alfe--obj alfe--file) (princ alfe--obj alfe--file)))

(defun autolisp-print-to-file (alfe--obj alfe--file)
  (if alfe--file (autolisp-print-to alfe--obj alfe--file) (print alfe--obj alfe--file)))

(defun autolisp-prin1-to-file (alfe--obj alfe--file)
  (if alfe--file (autolisp-prin1-to alfe--obj alfe--file) (prin1 alfe--obj alfe--file)))

;; (prompt MSG), rewritten by the normaliser like princ. prompt takes exactly
;; one argument on every CAD, so this is not about arity but about leaving
;; the primitive alone: native code keeps the CAD's own.
(defun autolisp-emit-prompt (alfe--msg)
  (if alfe--msg
    (progn
      (autolisp-emit-user-line (autolisp-str alfe--msg))
      alfe--msg)
    alfe--msg))

(defun autolisp-slurp-lines (alfe--path / alfe--f alfe--line alfe--acc)
  (setq alfe--f (open alfe--path "r"))
  (if (not alfe--f)
    nil
    (progn
      (setq alfe--acc '())
      (while (setq alfe--line (read-line alfe--f))
        (setq alfe--line (vl-string-translate "\r" "" alfe--line))
        (setq alfe--acc (cons alfe--line alfe--acc)))
      (close alfe--f)
      (reverse alfe--acc))))

(defun autolisp-lines->text (alfe--lines / alfe--acc)
  (setq alfe--acc "")
  (while alfe--lines
    (if (= alfe--acc "")
      (setq alfe--acc (car alfe--lines))
      (setq alfe--acc (strcat alfe--acc "\n" (car alfe--lines))))
    (setq alfe--lines (cdr alfe--lines)))
  alfe--acc)

;; Probe whether a function NAME (a string) is actually bound on this host.
;; vl-catch-all-apply CANNOT trap the error raised when a symbol has no
;; function definition at all: that error is signalled while resolving the
;; symbol to an applicable subr, before the guard is established, so it
;; escapes the guard (this is why calling an undefined vlax-sleep through
;; vl-catch-all-apply let "fonction incorrecte: VLAX-SLEEP" propagate on
;; AutoCAD's accoreconsole). atoms-family probes the symbol table directly:
;; given a symlist it returns the supplied names that exist, nil in the slot
;; for those that do not.
(defun autolisp-host-has-fn (alfe--name / alfe--hit)
  (setq alfe--hit (atoms-family 1 (list (strcase alfe--name))))
  (if (and alfe--hit (car alfe--hit)) T nil))

;; Real-time yield of about MS milliseconds using ONLY (getvar "DATE") -- a
;; monotonic-enough wall clock every AutoCAD/BricsCAD provides, read without
;; any command context, that never signals. DATE is the Julian day number
;; plus fraction-of-day, so one day = 86400000 ms.
;;
;; We deliberately do NOT use (command "_DELAY" ms) here: on AutoCAD's
;; accoreconsole that raises "fonction d'ordre incorrecte: COMMAND", and --
;; like an undefined vlax-sleep -- that error is signalled while resolving
;; `command' for the call, BEFORE any vl-catch-all-apply guard is
;; established, so it escapes the guard and aborts the protocol read loop.
;; A clock spin takes a whole core, so it is the last resort: see
;; autolisp-sleep-ms. DATE is the local time: when it goes back (the end of
;; the summer time) the wait ends instead of lasting for an hour.
(defun autolisp-busy-wait-ms (alfe--ms / alfe--start alfe--target)
  (setq alfe--start (getvar "DATE"))
  (setq alfe--target (+ alfe--start (/ (float alfe--ms) 86400000.0)))
  (while (and (>= (getvar "DATE") alfe--start) (< (getvar "DATE") alfe--target))
    (setq alfe--target alfe--target)))

(defun autolisp-delay-ms (alfe--ms)
  (autolisp-busy-wait-ms alfe--ms)
  nil)

;; The functions that really sleep: ACET-SYS-SLEEP (Express Tools), which both
;; products and clautolisp have, and SLEEP, which BricsCAD and clautolisp have.
;; There is no vlax-sleep in any of them: looked for alone, it left every
;; waiting engine spinning on the clock (deferred-idle-hosted-engine-cpu).
(defun autolisp-sleep-ms (alfe--ms / alfe--r)
  (setq alfe--r
    (cond
      ((autolisp-host-has-fn "ACET-SYS-SLEEP")
        (vl-catch-all-apply 'acet-sys-sleep (list alfe--ms)))
      ((autolisp-host-has-fn "SLEEP")
        (vl-catch-all-apply 'sleep (list alfe--ms)))
      (T (autolisp-delay-ms alfe--ms))))
  (if (vl-catch-all-error-p alfe--r)
    (autolisp-delay-ms alfe--ms))
  nil)

(defun autolisp-repl-reset-counters ()
  (setq *AUTOLISP_TOTAL* 0)
  (setq *AUTOLISP_OK* 0)
  (setq *AUTOLISP_FAIL* 0)
  (setq *AUTOLISP_ERROR* 0))

(defun autolisp-request-reset ()
  (autolisp-reset-file *AUTOLISP_OUTFILE*)
  (autolisp-reset-file *AUTOLISP_ERRFILE*)
  (autolisp-repl-reset-counters)
  (setq *AUTOLISP_CAPTURE_STDOUT* nil)
  (setq *AUTOLISP_ERROR_MSG* nil)
  (setq *AUTOLISP_QUIT_REQUESTED* nil)
  (autolisp-clear-last-error-context)
  nil)

(defun autolisp-request-exit-code ()
  (autolisp-log-out (autolisp-summary-line))
  (if (> *AUTOLISP_FAIL* 0)
    1
    0))

(defun autolisp-run-repl-request (/ alfe--lines alfe--req-id alfe--form-text alfe--f alfe--form-read alfe--r)
  (setq alfe--lines (autolisp-slurp-lines *AUTOLISP_INPFILE*))
  (if (null alfe--lines)
    nil
    (progn
      (setq alfe--req-id "0")
      (if (and alfe--lines (wcmatch (car alfe--lines) ";REQ *"))
        (setq alfe--req-id (substr (car alfe--lines) 6)))
      (setq alfe--form-text (autolisp-lines->text (cdr alfe--lines)))
      (autolisp-reset-file *AUTOLISP_OUTFILE*)
      (autolisp-reset-file *AUTOLISP_ERRFILE*)
      (autolisp-repl-reset-counters)
      (if (= alfe--form-text "")
        (progn
          (autolisp-log-err "ERROR read repl request: empty input")
          (autolisp-note-fail)
          (autolisp-log-out (autolisp-summary-line))
          (autolisp-set-status-text (strcat "READY " alfe--req-id))
          T)
        (progn
          (setq alfe--form-read (vl-catch-all-apply 'autolisp-read-source-text (list alfe--form-text)))
          (vl-file-delete *AUTOLISP_INPFILE*)
          (if (vl-catch-all-error-p alfe--form-read)
            (progn
              (autolisp-log-err (strcat "ERROR read repl request: " (alfe-catch-all-message alfe--form-read)))
              (autolisp-note-fail)
              (autolisp-log-out (autolisp-summary-line))
              (autolisp-set-status-text (strcat "READY " alfe--req-id))
              T)
            (if (equal alfe--form-read '__AUTOLISP_QUIT__)
              (progn
                (autolisp-set-status-text (strcat "STOP " alfe--req-id))
                nil)
              (progn
                (autolisp-log-out (strcat "EVAL " alfe--form-text))
                (setq *AUTOLISP_CAPTURE_STDOUT* T)
                (setq alfe--r (vl-catch-all-apply 'autolisp-eval-request-source
                                                  (list alfe--form-read
                                                        (autolisp-first-form-text alfe--form-text))))
                (setq *AUTOLISP_CAPTURE_STDOUT* nil)
                (if (vl-catch-all-error-p alfe--r)
                  (progn
                    (autolisp-log-err (strcat "ERROR eval " alfe--form-text ": " (alfe-catch-all-message alfe--r)))
                    (autolisp-note-fail))
                  (progn
                    (autolisp-log-out (strcat "RESULT " (autolisp-stdout-text alfe--r)))
                    (autolisp-note-ok)))
                (autolisp-log-out (autolisp-summary-line))
                (autolisp-set-status-text (strcat "READY " alfe--req-id))
                T))))))))

(defun autolisp-repl-loop (/ alfe--keep-going)
  (autolisp-set-status-text "READY 0")
  (setq alfe--keep-going T)
  (while alfe--keep-going
    (while (not (findfile *AUTOLISP_INPFILE*))
      (autolisp-sleep-ms 100))
    (if (not (autolisp-run-repl-request))
      (setq alfe--keep-going nil)))
  ;; BricsCAD macOS batch quit can crash inside its own _QUIT handler.
  ;; Let the wrapper stop the launched process instead.
  (if *AUTOLISP_QUIT_ON_FINISH*
    (autolisp-host-quit)))
(autolisp-write-runtime-info)
