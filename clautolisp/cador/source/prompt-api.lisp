(in-package #:clautolisp.cador)

;;;; Headless interaction-channel HAL methods on cador (Phase 12).
;;;;
;;;; Implements host-prompt, host-initget, host-getstring; the
;;;; other host-get* are in typed-input.lisp.
;;;;
;;;; Input model
;;;;   The host's PROMPT-STREAM slot is a CL input stream supplied by
;;;;   the test harness or the CLI's --mock-input flag. Each get*
;;;;   call reads one logical line and parses it according to the
;;;;   target type. EOF returns nil (matching AutoLISP's cancellation
;;;;   convention).
;;;;
;;;; Output model
;;;;   The PROMPT and PROMPT-prefixing of get* writes to PROMPT-OUTPUT.
;;;;   Tests inspect that stream's contents.
;;;;
;;;; initget state
;;;;   AutoLISP's initget controls the *next* get* call only; it is
;;;;   reset after consumption. We model that with two slots stored
;;;;   on the host: pending-initget-bits and pending-initget-keywords.

;;; --- Helpers ----------------------------------------------------

(defclass initget-state ()
  ((bits     :initarg :bits     :initform 0   :accessor initget-bits)
   (keywords :initarg :keywords :initform '() :accessor initget-keywords))
  (:documentation "Captured INITGET arguments awaiting consumption
by the next get* call."))

(defun cador-take-initget (host)
  "Pop the pending initget state off HOST, returning its bits and
keyword list. Subsequent calls return defaults until another
initget is issued."
  (let ((state (cador-pending-initget host)))
    (setf (cador-pending-initget host) nil)
    (values (if state (initget-bits state) 0)
            (if state (initget-keywords state) '()))))

;;; --- get-family read descriptor: the park META the cadgui GUI reads --------
;;;
;;; When an interactive get* (getpoint / getstring / getkword / ... / entsel)
;;; blocks a scheduler context, %cador-maybe-park-read threads a read-descriptor
;;; plist to the driver as the park notification's META (its 4th element). The
;;; cadgui multiplexing driver (clautolisp/cadgui/source/multidoc.lisp) surfaces
;;; it to the GUI / an AI driver as a typed, prompted, optionally dialog-bound
;;; pending request; the headless and cadtui drivers ignore META. The typed
;;; readers (typed-input.lisp) and host-getstring bind *CADOR-READ-META* around
;;; their read via %CADOR-READ-META below. (These defvars live here, the earliest
;;; cador file on the read path, so the readers downstream can bind them.)

(defvar *cador-read-meta* nil
  "NIL, or the get-family read-descriptor plist (:KIND K [:PROMPT P] [:KEYWORDS
KW] [:DIALOG D :FILE F]) the readers bind around the read a context is about to
block on. %CADOR-MAYBE-PARK-READ passes it to the scheduler as the park META.
NIL (the default) parks with no descriptor -- a read untied to any get*.")

(defvar *cador-read-input-kind* nil
  "The get-family kind (:POINT :STRING :INTEGER :REAL :ANGLE :DISTANCE :KEYWORD
:ENTITY) a read is currently blocked on, or NIL when none is in flight. Bound by
the typed readers alongside *CADOR-READ-META*; the cadgui input stream
(clautolisp/cadgui/source/input.lisp) publishes it so its echo matches the read.")

(defvar *cador-read-file* nil
  "True while a get* read is asking for a FILE PATH (the untitled save-on-quit
\"Save drawing as:\" read, say). A caller binds it around host-getstring so the
read's park META is marked :DIALOG :FILE (when FILEDIA is on), and the cadgui
driver pops a file dialog. Headless / cadtui ignore it.")

(defvar *cador-ui-projection* nil
  "NIL, or :CONSOLE when a command was dash-projected (-QUIT etc.) so its reads
stay on the command line. When non-NIL, %CADOR-READ-META suppresses the :DIALOG
disposition regardless of FILEDIA / CMDDIA, matching the vendors' dash-command
convention. Bound by the cadgui workspace per command (multidoc.lisp).")

(defun %cador-prompt-string (prompt)
  "PROMPT (an AutoLISP string, a CL string, or NIL) as a plain CL string, or NIL.
The get* builtins pass an AUTOLISP-STRING; the cadgui driver needs a CL string in
the META so ecl_to_string on the C side does not collapse it to \"\"."
  (typecase prompt
    (null nil)
    (string prompt)
    (clautolisp.autolisp-runtime:autolisp-string
     (clautolisp.autolisp-runtime:autolisp-string-value prompt))
    (t (princ-to-string prompt))))

(defun %cador-dialog-sysvar-on-p (host name)
  "True unless the dialog-toggle sysvar NAME (CMDDIA / FILEDIA, default 1) reads
as exactly 0. An unreadable or non-numeric value counts as on."
  (let ((v (ignore-errors (host-getvar host name))))
    (not (and (realp v) (zerop v)))))

(defun %cador-read-meta (host &key (kind :input) prompt keywords)
  "The get-family read-descriptor plist for a read of KIND, with PROMPT and
INITGET KEYWORDS, to bind to *CADOR-READ-META*. Carries :PROMPT (coerced to a CL
string) and :KEYWORDS only when supplied, and :DIALOG (:keyword / :file) + :FILE
only when the read should drive a GUI modal: :file for a file read
(*CADOR-READ-FILE*) with FILEDIA on, :keyword for a KEYWORD read with INITGET
options and CMDDIA on, and never when *CADOR-UI-PROJECTION* forces the read onto
the command line."
  (let* ((cl-prompt (%cador-prompt-string prompt))
         (file-read (and *cador-read-file* t))
         (dialog (cond (*cador-ui-projection* nil)
                       ((and file-read (%cador-dialog-sysvar-on-p host "FILEDIA")) :file)
                       ((and (eq kind :keyword) keywords
                             (%cador-dialog-sysvar-on-p host "CMDDIA")) :keyword)
                       (t nil))))
    (append (list :kind (or kind :input))
            (when cl-prompt (list :prompt cl-prompt))
            (when keywords (list :keywords keywords))
            (when dialog (list :dialog dialog :file file-read)))))

(defun cador-write-prompt (host string)
  ;; CADOR-CONSOLE-WRITE finishes the output: when the sink is a live
  ;; terminal (interactive REPL) the prompt must reach the screen before the
  ;; following blocking read; on a string-output-stream (the deterministic
  ;; test path) that is a harmless no-op. It also logs the prompt
  ;; (command-log.lisp).
  (when string
    (cador-console-write host (cador-prompt-output host) string)))

(defun %prompt-input-status (stream)
  "Classify STREAM for a prompt read WITHOUT consuming a usable character:
:EOF at end of stream, :READY when a character is available now, :WOULD-BLOCK
when the stream is open but no character is available yet.

Uses READ-CHAR-NO-HANG: per ANSI, on a non-interactive stream (a string or file
stream -- every scripted/batch/--mock-input source) it returns a character or
:EOF and NEVER NIL, so such streams classify :READY or :EOF only and never
:WOULD-BLOCK. That is the CI-determinism guard (slice 3f): a batch cador run
parks nowhere. A character peeked on the :READY branch is unread, so no input is
lost."
  (let ((ch (read-char-no-hang stream nil :eof)))
    (cond
      ((eq ch :eof) :eof)
      ((null ch) :would-block)
      (t (unread-char ch stream) :ready))))

(defun %cador-maybe-park-read (host reader)
  "Bridge a cador prompt read to the runtime scheduler when -- and only when --
the caller runs on a parking-capable context thread (slice 3f). When the active
session has a scheduler and this thread IS its running context, yield to the
driver via SCHEDULER-PARK: the driver performs the blocking READER on its own
thread and resumes us with the value (D1 §13.1 -- a host request does not block
the runner). Otherwise (no scheduler, or the single-document REPL driver thread)
just call READER synchronously, so single-document behaviour is unchanged. HOST
is accepted for symmetry with the readers; the scheduler is reached through the
per-thread active evaluation context, not a host back-pointer (one cador host is
shared across all documents)."
  (declare (ignore host))
  (let* ((ctx (clautolisp.autolisp-runtime:current-evaluation-context))
         (session (and ctx (clautolisp.autolisp-runtime:evaluation-context-session
                            ctx)))
         (scheduler (and session
                         (clautolisp.autolisp-runtime:session-scheduler session)))
         (sc (and scheduler
                  (clautolisp.autolisp-runtime:scheduler-current-context scheduler))))
    (if (and scheduler sc
             (clautolisp.autolisp-runtime:scheduler-on-context-thread-p scheduler))
        (clautolisp.autolisp-runtime:scheduler-park scheduler sc reader
                                                    *cador-read-meta*)
        (funcall reader))))

(defun %pending-input-line (host)
  "Pop the next pending COMMAND token (cador-pending-input) as the line a
get* call would have read: RETURN as \"\", a number or point as text."
  (let ((token (pop (cador-pending-input host))))
    (flet ((num (x) (if (integerp x) (princ-to-string x) (format nil "~F" x))))
      (cond ((or (null token) (equal token "")) "")
            ((stringp token) token)
            ((realp token) (num token))
            ((and (consp token) (every #'realp token))
             (format nil "~{~A~^ ~}" (mapcar #'num token)))
            (t (princ-to-string token))))))

(defun read-prompt-line (host &key line)
  "Read one line from HOST's prompt-stream, returning the line as a CL string or
:eof on end of stream / when no input was configured. At a real park point -- an
interactive stream with no input available yet -- yield to the scheduler driver
(slice 3f); a scripted/batch string stream never blocks, so it is read
synchronously exactly as before."
  (let ((stream (cador-prompt-stream host)) (typed nil))
    (cond
      ;; A LISP command run by COMMAND reads the rest of COMMAND's input first.
      ((cador-pending-input host) (%pending-input-line host))
      ;; one that a script runs, what follows in the script; LINE: with its spaces
      ((setf typed (clautolisp.autolisp-runtime:command-line-answer :line line)) typed)
      ((null stream) :eof)
      (t
       ;; The answer goes to the log after its prompt, as on AutoCAD and
       ;; BricsCAD ("prompt: input"); bound so the REPL's input echo does
       ;; not log the same line a second time.
       (let* ((*command-log-channel-active* t)
              (line (ecase (%prompt-input-status stream)
                      (:eof :eof)
                      (:ready (read-line stream nil :eof))
                      (:would-block
                       (%cador-maybe-park-read host
                                               (lambda () (read-line stream nil :eof)))))))
         (when (stringp line)
           (command-log-channel-text host (format nil "~A~%" line)))
         line)))))

(defmethod host-grread ((host cador) track key-press cursor)
  "clautolisp keyboard grread (grread-keyboard-event-is-a-list-not-a-dotted-pair
.issue): read ONE character from the prompt-stream and return the documented
proper list (2 CHAR-CODE) — a two-element list, never a dotted pair. No
configured input stream, or end of stream, returns nil. Mouse / point / tablet
event codes need a real drawing editor and are not produced here.
TRACK/KEY-PRESS/CURSOR are inert in a terminal."
  (declare (ignore track key-press cursor))
  (let ((stream (cador-prompt-stream host)))
    (when stream
      (let ((ch (ecase (%prompt-input-status stream)
                  (:eof :eof)
                  (:ready (read-char stream nil :eof))
                  (:would-block
                   (%cador-maybe-park-read
                    host (lambda () (read-char stream nil :eof)))))))
        (unless (eql ch :eof)
          (list 2 (char-code ch)))))))

(defun %angle-number-char-p (c)
  "True for the characters that make up a numeric magnitude in an
angle expression: digits, a decimal point, and a rational slash. The
CL reader turns \"4/3\" straight into the ratio 4/3, so we let those
tokens flow through unchanged."
  (or (digit-char-p c) (char= c #\.) (char= c #\/)))

(defun parse-angle (text)
  "Parse an angle from TEXT and return its value in RADIANS as a
double-float, or NIL when TEXT is not a recognizable angle.

Accepted forms (case-insensitive, whitespace-flexible):
  - a bare number            -> taken as radians (\"0.5\", back-compat)
  - radians  rd|rad|radian(s) -> \"2.34 rd\", \"pi rd\", \"2pi rd\",
                                 \"4/3 pi rd\", \"-3/2 pi rd\"
  - degrees  deg|degree(s)    -> \"45 deg\", \"45.3321 degree\"
  - D-M-S    ' = minutes, \" = seconds, summed with the degrees:
                                 \"43 deg 23' 15\\\"\" (markers in any order)

A magnitude may be an integer, decimal, or rational (a/b), optionally
followed by PI (\"pi\", \"2pi\", \"4/3 pi\") which multiplies it by pi and
makes the term a radian term. Degree, minute and second terms are
summed as degrees; radian and pi terms are summed as radians; the two
running totals are combined at the end."
  (let ((s (string-downcase
            (string-trim '(#\Space #\Tab #\Return #\Newline) text))))
    (when (plusp (length s))
      (let ((i 0) (n (length s))
            (components '()) (pending nil) (bad nil))
        (loop while (and (< i n) (not bad)) do
          (let ((c (char s i)))
            (cond
              ((member c '(#\Space #\Tab)) (incf i))
              ;; numeric magnitude, with an optional leading sign
              ((or (%angle-number-char-p c)
                   (and (member c '(#\+ #\-))
                        (< (1+ i) n)
                        (%angle-number-char-p (char s (1+ i)))))
               (let ((start i))
                 (when (member c '(#\+ #\-)) (incf i))
                 (loop while (and (< i n) (%angle-number-char-p (char s i)))
                       do (incf i))
                 (let ((value (ignore-errors
                               ;; read decimals as double-float so
                               ;; "45.3321" keeps full precision.
                               (let ((*read-default-float-format* 'double-float))
                                 (read-from-string (subseq s start i) nil nil)))))
                   (if (realp value) (setf pending value) (setf bad t)))))
              ;; minute / second markers
              ((char= c #\') (push (cons (or pending 1) :min) components)
                             (setf pending nil) (incf i))
              ((char= c #\") (push (cons (or pending 1) :sec) components)
                             (setf pending nil) (incf i))
              ;; alphabetic unit word
              ((alpha-char-p c)
               (let ((start i))
                 (loop while (and (< i n) (alpha-char-p (char s i))) do (incf i))
                 (let ((word (subseq s start i)))
                   (cond
                     ((member word '("deg" "degree" "degrees" "d") :test #'string=)
                      (push (cons (or pending 1) :deg) components) (setf pending nil))
                     ((member word '("rad" "radian" "radians" "rd" "r") :test #'string=)
                      ;; A magnitude before rd/rad IS the radian value; a
                      ;; bare rd/rad after a pi term just confirms the unit.
                      (when pending
                        (push (cons pending :rad) components) (setf pending nil)))
                     ((string= word "pi")
                      (push (cons (or pending 1) :pi) components) (setf pending nil))
                     (t (setf bad t))))))
              (t (setf bad t)))))
        (cond
          (bad nil)
          ;; a lone number with no unit: radians, preserving the old
          ;; cador contract.
          ((and (null components) pending) (coerce pending 'double-float))
          ((null components) nil)
          ;; a number left dangling with no unit alongside united terms
          ;; is ambiguous -> reject rather than guess.
          (pending nil)
          (t (let ((total-deg 0) (total-rad 0))
               (dolist (comp components)
                 (destructuring-bind (mag . unit) comp
                   (ecase unit
                     (:deg (incf total-deg mag))
                     (:min (incf total-deg (/ mag 60)))
                     (:sec (incf total-deg (/ mag 3600)))
                     (:rad (incf total-rad mag))
                     (:pi  (incf total-rad (* mag pi))))))
               (coerce (+ total-rad (* total-deg (/ pi 180))) 'double-float))))))))

;;; --- Method definitions -----------------------------------------

(defmethod host-prompt ((host cador) string)
  (let ((text (etypecase string
                (clautolisp.autolisp-runtime:autolisp-string
                 (clautolisp.autolisp-runtime:autolisp-string-value string))
                (string string))))
    (cador-write-prompt host text)
    nil))

(defmethod host-initget ((host cador) bits keywords)
  (setf (cador-pending-initget host)
        (make-instance 'initget-state
                       :bits (or bits 0)
                       :keywords (or keywords '())))
  nil)

(defmethod host-getstring ((host cador) prompt &key controls)
  (multiple-value-bind (bits kwords) (cador-take-initget host)
    (declare (ignore bits kwords))
    (when prompt (host-prompt host prompt))
    ;; thread the get-family descriptor to the (cadgui) driver through the park
    ;; META: a :STRING read, with the prompt as a CL string and -- when the
    ;; caller marked a file read (*CADOR-READ-FILE*) -- a :FILE dialog.
    (let* ((*cador-read-input-kind* :string)
           (*cador-read-meta* (%cador-read-meta host :kind :string :prompt prompt))
           (line (read-prompt-line host :line (getf controls :read-spaces))))
      (cond
        ((eq line :eof) nil)
        (t (clautolisp.autolisp-runtime:make-autolisp-string line))))))
