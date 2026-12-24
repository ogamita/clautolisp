(in-package #:clautolisp.cador)

;;;; Headless interaction-channel HAL methods on cador (Phase 12).
;;;;
;;;; Implements host-prompt, host-initget, host-getstring,
;;;; host-getint, host-getreal, host-getpoint, host-getcorner,
;;;; host-getdist, host-getangle, host-getorient, host-getkword.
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

(defvar *cador-read-input-kind* :input
  "The get-family KIND the current prompt read expects, as a keyword -- :point,
:string, :integer, :real, :distance, :angle, :keyword or :entity -- or the
neutral :input when a read is not tied to a specific get* (e.g. grread). Each
host-get* method BINDS it around its READ-PROMPT-LINE call; %CADOR-MAYBE-PARK-READ
forwards it as the opaque META of the scheduler park, so a GUI / AI driver learns
the precise expected input type of a parked request instead of a generic :input.
It is advisory metadata only: the resumed read still returns a line that the
get* method parses -- binding it never changes what is read.")

(defvar *cador-read-prompt* nil
  "The prompt text (a CL string) of the current get-family read, or NIL. Each
get* method that can render as a GUI dialog BINDS it around its READ-PROMPT-LINE
so the park descriptor can carry the prompt to the driver and a dialog can show
it as its caption / message. Advisory only (slice 4b).")

(defvar *cador-read-keywords* nil
  "The INITGET keyword list (CL strings) in force for the current HOST-GETKWORD
read, or NIL. Bound by HOST-GETKWORD around its READ-PROMPT-LINE so the park
descriptor can carry the choices to the driver, which renders one button per
keyword (QMessageBox). Advisory only (slice 4b).")

(defvar *cador-read-file* nil
  "Non-NIL when the current read asks for a file PATH (e.g. the untitled
save-on-quit \"Save drawing as:\" prompt) rather than free text. A caller BINDS
it T around a HOST-GETSTRING call it means as a filename query; the park
descriptor then marks the request :FILE so the GUI renders a QFileDialog (gated
by FILEDIA). Advisory only (slice 4b).")

(defvar *cador-ui-projection* nil
  "The user-interface projection requested for the current command, or NIL for
the host default. :CONSOLE means \"keep every get-family interaction on the
command line\" -- it is bound by the GUI when a command was invoked with the
dash projection (\"-QUIT\"), so its confirmations are typed, not clicked. When
:CONSOLE no get* read is ever marked for a dialog, whatever FILEDIA / CMDDIA say.
Advisory only (slice 4b); see [[cadgui-shell-ecl-c-function-gotchas]].")

(defun %cador-read-sysvar-int (host name default)
  "The integer value of sysvar NAME on HOST, or DEFAULT when it is absent or not
an integer. Used to read FILEDIA / CMDDIA when deciding whether a parked read is
to be rendered as a GUI dialog."
  (let ((cell (ignore-errors (cador-sysvar host name))))
    (if (and cell (integerp (sysvar-cell-value cell)))
        (sysvar-cell-value cell)
        default)))

(defun %cador-park-dialog-kind (host)
  "Whether -- and as what -- the current parked get-family read is to be rendered
as a modal GUI dialog, given the publication specials and HOST's FILEDIA / CMDDIA.
Returns :FILE (a QFileDialog), :KEYWORD (a QMessageBox of the keyword choices), or
NIL (keep it on the command line). A :CONSOLE projection forces NIL; so does a
zeroed FILEDIA / CMDDIA. The driver reads this off the park descriptor; a headless
or console host simply ignores it and serves the read as a line as before."
  (cond
    ((eq *cador-ui-projection* :console) nil)
    (*cador-read-file*
     (when (/= 0 (%cador-read-sysvar-int host "FILEDIA" 1)) :file))
    ((and (eq *cador-read-input-kind* :keyword) *cador-read-keywords*)
     (when (/= 0 (%cador-read-sysvar-int host "CMDDIA" 1)) :keyword))
    (t nil)))

(defun %cador-maybe-park-read (host reader)
  "Bridge a cador prompt read to the runtime scheduler when -- and only when --
the caller runs on a parking-capable context thread (slice 3f). When the active
session has a scheduler and this thread IS its running context, yield to the
driver via SCHEDULER-PARK: the driver performs the blocking READER on its own
thread and resumes us with the value (D1 §13.1 -- a host request does not block
the runner). Otherwise (no scheduler, or the single-document REPL driver thread)
just call READER synchronously, so single-document behaviour is unchanged. HOST
is used to read FILEDIA / CMDDIA for the dialog decision; the scheduler is reached
through the per-thread active evaluation context, not a host back-pointer (one
cador host is shared across all documents).

The park META is a PLIST describing the read -- :KIND (the get-family kind, as
before), :PROMPT, :KEYWORDS, :FILE and :DIALOG (:keyword / :file / nil, from
%CADOR-PARK-DIALOG-KIND). It is built HERE, on the parking context thread where
the publication specials are bound, and carried verbatim to the driver (specials
bound on this thread are not visible on the driver thread, so the values must
travel in the META -- see [[cadgui-shell-ecl-c-function-gotchas]]). A driver that
does not inspect it (CLI / headless) is unaffected: it still serves the reader as
a line."
  (let* ((ctx (clautolisp.autolisp-runtime:current-evaluation-context))
         (session (and ctx (clautolisp.autolisp-runtime:evaluation-context-session
                            ctx)))
         (scheduler (and session
                         (clautolisp.autolisp-runtime:session-scheduler session)))
         (sc (and scheduler
                  (clautolisp.autolisp-runtime:scheduler-current-context scheduler))))
    (if (and scheduler sc
             (clautolisp.autolisp-runtime:scheduler-on-context-thread-p scheduler))
        (clautolisp.autolisp-runtime:scheduler-park
         scheduler sc reader
         (list :kind *cador-read-input-kind*
               :prompt (%cador-prompt-as-cl-string *cador-read-prompt*)
               :keywords *cador-read-keywords*
               :file (and *cador-read-file* t)
               :dialog (%cador-park-dialog-kind host)))
        (funcall reader))))

(defun %cador-prompt-as-cl-string (prompt)
  "PROMPT as a plain CL string for the driver META. A get* called from AutoLISP
(a form typed on the MDI command line) binds *cador-read-prompt* to an
AUTOLISP-STRING; a direct host caller binds a CL string; an unprompted read
leaves NIL. The driver hands :prompt straight to the shell's CADGUI-GUI-AWAIT /
CADGUI-REQUEST-DIALOG C functions, which convert it with ecl_to_string and need
a real CL string -- an AUTOLISP-STRING struct converts to empty, which is why
the dynamic-input box showed the generic prompt for a typed get*
(deferred-mdi-park-prompt-text). NIL stays NIL."
  (cond ((null prompt) nil)
        ((stringp prompt) prompt)
        (t (clautolisp.autolisp-runtime:autolisp-string-value prompt))))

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

(defun read-prompt-line (host)
  "Read one line from HOST's prompt-stream, returning the line as a CL string or
:eof on end of stream / when no input was configured. At a real park point -- an
interactive stream with no input available yet -- yield to the scheduler driver
(slice 3f); a scripted/batch string stream never blocks, so it is read
synchronously exactly as before."
  (let ((stream (cador-prompt-stream host)))
    (cond
      ;; A LISP command run by COMMAND reads the rest of COMMAND's input first.
      ((cador-pending-input host) (%pending-input-line host))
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

(defun parse-real (text)
  (let ((trimmed (string-trim '(#\Space #\Tab #\Return) text)))
    (handler-case
        (let ((value (with-input-from-string (s trimmed)
                       (read s nil nil))))
          (and (numberp value) (coerce value 'double-float)))
      (error () nil))))

(defun parse-integer-token (text)
  (let ((trimmed (string-trim '(#\Space #\Tab #\Return) text)))
    (handler-case (parse-integer trimmed) (error () nil))))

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

(defun parse-coordinate-list (text)
  "Parse a whitespace-separated list of numbers from TEXT. Returns
nil if fewer than 2 valid numbers are present or any token is
non-numeric."
  (let ((coords '())
        (failed nil))
    ;; "3,4" (the way a point is typed at the command line) as "3 4".
    (with-input-from-string (s (substitute #\Space #\, (string-trim '(#\Space #\Tab #\Return) text)))
      (loop for token = (read s nil nil)
            while token
            do (cond
                 ((numberp token)
                  (push (coerce token 'double-float) coords))
                 (t (setf failed t) (loop-finish)))))
    (let ((result (nreverse coords)))
      (cond
        (failed nil)
        ((< (length result) 2) nil)
        ((= (length result) 2) (append result (list 0.0d0)))
        ((= (length result) 3) result)
        (t (subseq result 0 3))))))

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
  (declare (ignore controls))
  (multiple-value-bind (bits kwords) (cador-take-initget host)
    (declare (ignore bits kwords))
    (when prompt (host-prompt host prompt))
    (let ((line (let ((*cador-read-input-kind* :string)
                      (*cador-read-prompt* prompt))
                  (read-prompt-line host))))
      (cond
        ((eq line :eof) nil)
        (t (clautolisp.autolisp-runtime:make-autolisp-string line))))))

(defmethod host-getint ((host cador) prompt &key controls)
  (declare (ignore controls))
  (multiple-value-bind (bits kwords) (cador-take-initget host)
    (declare (ignore bits))
    (when prompt (host-prompt host prompt))
    (let ((line (let ((*cador-read-input-kind* :integer)
                      (*cador-read-prompt* prompt)
                      (*cador-read-keywords* kwords))
                  (read-prompt-line host))))
      (cond
        ((eq line :eof) nil)
        (t (or (%cador-matched-initget-keyword line kwords)
               (parse-integer-token line)))))))

(defmethod host-getreal ((host cador) prompt &key controls)
  (declare (ignore controls))
  (multiple-value-bind (bits kwords) (cador-take-initget host)
    (declare (ignore bits))
    (when prompt (host-prompt host prompt))
    (let ((line (let ((*cador-read-input-kind* :real)
                      (*cador-read-prompt* prompt)
                      (*cador-read-keywords* kwords))
                  (read-prompt-line host))))
      (cond
        ((eq line :eof) nil)
        (t (or (%cador-matched-initget-keyword line kwords)
               (parse-real line)))))))

(defmethod host-getpoint ((host cador) prompt &key base controls)
  (declare (ignore base controls))
  (multiple-value-bind (bits kwords) (cador-take-initget host)
    (declare (ignore bits))
    (when prompt (host-prompt host prompt))
    (let ((line (let ((*cador-read-input-kind* :point)
                      (*cador-read-prompt* prompt)
                      (*cador-read-keywords* kwords))
                  (read-prompt-line host))))
      (cond
        ((eq line :eof) nil)
        (t
         ;; INITGET keywords (e.g. LINE's Close / Undo): a matching answer comes
         ;; back as its keyword STRING -- exactly like getkword -- so a caller can
         ;; offer in-prompt options "[Close/Undo]" and branch on the result;
         ;; anything else is parsed as a point. Only consulted when initget set
         ;; keywords, so a plain getpoint is unchanged. (getpoint-keywords)
         (let ((kw (and kwords
                        (let ((trimmed (string-trim '(#\Space #\Tab #\Return) line)))
                          (loop for keyword in kwords
                                when (%keyword-input-matches-p trimmed keyword)
                                  return keyword)))))
           (if kw
               (clautolisp.autolisp-runtime:make-autolisp-string kw)
               (parse-coordinate-list line))))))))

(defmethod host-getcorner ((host cador) prompt &key base controls)
  (declare (ignore base))
  (host-getpoint host prompt :controls controls))

(defmethod host-getdist ((host cador) prompt &key base controls)
  ;; (getdist [BASE]): the user answers with a typed magnitude OR a
  ;; point. A coordinate -- a GUI pick, or "x,y[,z]" typed at the
  ;; prompt -- is told from a magnitude by its comma; "17", "17 1/2"
  ;; and "1'-6\"" carry none. With a BASE a single point yields
  ;; distance(BASE,point); with no base the first point is followed by
  ;; a second and the distance between the two is returned (spec,
  ;; getdist). Before this, BASE was ignored and a picked "x,y" was
  ;; number-parsed to its X -- cadgui CIRCLE radius was wrong.
  (declare (ignore controls))
  (multiple-value-bind (bits kwords) (cador-take-initget host)
    (declare (ignore bits))
    (when prompt (host-prompt host prompt))
    (let ((line (let ((*cador-read-input-kind* :distance)
                      (*cador-read-prompt* prompt)
                      (*cador-read-keywords* kwords))
                  (read-prompt-line host))))
      (cond
        ((eq line :eof) nil)
        ((%cador-matched-initget-keyword line kwords))
        (t
         (let ((point (%distance-input-point line)))
           (cond
             ((null point) (%parse-distance-input host line))
             (base (%distance-between base point))
             (t
              (let ((line2 (let ((*cador-read-input-kind* :distance)
                                 (*cador-read-prompt* prompt))
                             (read-prompt-line host))))
                (cond
                  ((eq line2 :eof) nil)
                  (t (let ((point2 (%distance-input-point line2)))
                       (if point2
                           (%distance-between point point2)
                           (%parse-distance-input host line2))))))))))))))

(defun %parse-distance-input (host line)
  "A typed distance, in the current linear units: under LUNITS 3/4 (feet and
inches, either form) or 5 (fractional) it may be written as RTOS prints it
-- 1'-6\", 1'-5 1/2\", 17 1/2 -- and DISTOF's parser reads it; a plain
number is accepted in every unit. The result is always a real (spec,
getdist Notes). system-variables.issue."
  (let* ((cell (cador-sysvar host "LUNITS"))
         (lunits (and cell (sysvar-cell-value cell))))
    (or (and (member lunits '(3 4 5))
             (clautolisp.autolisp-runtime:parse-autolisp-distance line lunits))
        (parse-real line))))

(defun %distance-input-point (line)
  "Return LINE as a parsed coordinate when it is a point entry (a pick,
or \"x,y[,z]\" typed at the prompt -- recognised by its comma), else NIL
so the caller reads LINE as a typed distance magnitude (\"17\",
\"17 1/2\", \"1'-6\\\"\")."
  (and (find #\, line) (parse-coordinate-list line)))

(defun %distance-between (a b)
  "3D Euclidean distance between two coordinate lists, each of 2 or 3
reals; a missing component counts as 0."
  (flet ((c (p i) (let ((v (nth i p)))
                    (if (realp v) (coerce v 'double-float) 0.0d0))))
    (let ((dx (- (c a 0) (c b 0)))
          (dy (- (c a 1) (c b 1)))
          (dz (- (c a 2) (c b 2))))
      (sqrt (+ (* dx dx) (* dy dy) (* dz dz))))))

(defmethod host-getangle ((host cador) prompt &key base controls)
  ;; Parse the entered angle and return it in RADIANS. A bare number is
  ;; radians (cador's dialect-neutral default); an explicit unit
  ;; (deg / rd) or a D-M-S expression is honored -- see PARSE-ANGLE.
  (declare (ignore base controls))
  (multiple-value-bind (bits kwords) (cador-take-initget host)
    (declare (ignore bits))
    (when prompt (host-prompt host prompt))
    (let ((line (let ((*cador-read-input-kind* :angle)
                      (*cador-read-prompt* prompt)
                      (*cador-read-keywords* kwords))
                  (read-prompt-line host))))
      (cond
        ((eq line :eof) nil)
        (t (or (%cador-matched-initget-keyword line kwords)
               (parse-angle line)))))))

(defmethod host-getorient ((host cador) prompt &key base controls)
  (host-getangle host prompt :base base :controls controls))

(defmethod host-getkword ((host cador) prompt &key controls)
  (declare (ignore controls))
  (multiple-value-bind (bits kwords) (cador-take-initget host)
    (declare (ignore bits))
    (when prompt (host-prompt host prompt))
    (let ((line (let ((*cador-read-input-kind* :keyword)
                      (*cador-read-prompt* prompt)
                      (*cador-read-keywords* kwords))
                  (read-prompt-line host))))
      (cond
        ((eq line :eof) nil)
        (t
         (let ((trimmed (string-trim '(#\Space #\Tab #\Return) line)))
           (cond
             ((null kwords)
              (clautolisp.autolisp-runtime:make-autolisp-string trimmed))
             (t
              (loop for keyword in kwords
                    when (%keyword-input-matches-p trimmed keyword)
                      return (clautolisp.autolisp-runtime:make-autolisp-string keyword)
                    finally (return nil))))))))))

(defun %keyword-input-matches-p (input keyword)
  "Whether INPUT names KEYWORD the way the vendors accept a keyword: the
whole keyword, or its abbreviation -- at least its leading capitals
(\"R\" for Rectangular, \"LT\" for LType) -- with an optional \"_\"
(language-independent) prefix."
  (let* ((input (string-left-trim "_" input))
         (capitals (or (position-if-not #'upper-case-p keyword) (length keyword))))
    (and (plusp (length input))
         (<= (length input) (length keyword))
         (>= (length input) (max 1 capitals))
         (string-equal input keyword :end2 (length input)))))

(defun %cador-matched-initget-keyword (line kwords)
  "When INITGET set KWORDS and LINE names one (whole word or vendor
abbreviation, optional \"_\" prefix), return that keyword as an AutoLISP
string, else NIL. Lets the numeric get* family (getint / getreal /
getdist / getangle) return an option keyword the way getpoint and
getkword do, so a caller can offer e.g. \"[Diameter]\" on a radius read
and branch on the result -- as AutoCAD/BricsCAD getdist etc. do."
  (and kwords
       (let ((trimmed (string-trim '(#\Space #\Tab #\Return) line)))
         (loop for keyword in kwords
               when (%keyword-input-matches-p trimmed keyword)
                 return (clautolisp.autolisp-runtime:make-autolisp-string keyword)))))

;;; --- ENTSEL ------------------------------------------------------------

(defmethod host-entsel ((host cador) prompt)
  "Pick one object: from the input a LISP command was given by COMMAND
(an (ename point) pick, an ename, or a point on an object), else from a
typed point. Returns (ENAME POINT) or NIL; RETURN gives NIL."
  (when prompt (host-prompt host prompt))
  (flet ((result (entity point)
           (setf (cador-last-pick host) entity)   ; GUI selection highlight
           (list (handle->ename host (entity-handle-id entity))
                 (if point
                     (list (%num (first point)) (%num (second point))
                           (%num (or (third point) 0.0d0)))
                     (list 0.0d0 0.0d0 0.0d0)))))
    (if (cador-pending-input host)
        (multiple-value-bind (entity point rest) (%take-pick host (cador-pending-input host))
          (cond (entity (setf (cador-pending-input host) rest) (result entity point))
                (t (pop (cador-pending-input host)) nil)))
        (let* ((line (let ((*cador-read-input-kind* :entity))
                       (read-prompt-line host)))
               (point (and (stringp line) (parse-coordinate-list line)))
               (entity (and point (%pick-entity host (%xy point)))))
          (cond (entity (result entity point))
                ;; A click that hit nothing clears the pick-first selection and
                ;; its grips -- an empty-space click deselects, as the vendors
                ;; do (MINOR 1: a missed pick used to leave the previous pick's
                ;; grips drawn). A RETURN (no point) leaves the selection alone.
                (point (setf (cador-last-pick host) nil) nil)
                (t nil))))))

(defmethod host-nentselp ((host cador) prompt pt)
  "NENTSELP: pick a (nested) object. With PT supplied the pick is
NON-INTERACTIVE (as the vendors document for a supplied point): the top-level
entity whose outline passes within the pick tolerance of PT, returned as
\(ENAME (X Y Z)), or NIL when nothing is there -- so it works headless and in a
script, not only under a GUI. Without PT it is an interactive pick, delegated to
HOST-ENTSEL.

clautolisp deviation: clautolisp returns the TOP-LEVEL (ename point) form only.
The nested-entity transformation matrix and the parent list that AutoCAD adds
for a selection inside a block reference are not modelled (see the NENTSELP
clautolisp deviation note in autolisp-spec)."
  (if pt
      (let* ((point (%xy pt))
             (entity (and point (%pick-entity host point))))
        (when entity
          (setf (cador-last-pick host) entity)
          (list (handle->ename host (entity-handle-id entity))
                (list (%num (first point)) (%num (second point))
                      (%num (if (and (consp pt) (realp (third pt))) (third pt) 0.0d0))))))
      (host-entsel host prompt)))
