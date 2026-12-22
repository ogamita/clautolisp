(in-package #:clautolisp.autolisp-opendcl)

;;;; general-functions.lisp -- the functions that are for no form: messages, the
;;;; choice of files, folders and linetypes, the screen, what is done later.
;;;;
;;;; What the user sees and what only the screen knows are asked of the renderer
;;;; with :ASK. It is started when a function needs it, even if no form is shown.

(defparameter *opendcl-version* '(10 1 2 3)
  "The version of OpenDCL whose functions are these.")

(defun ask-screen (function &rest arguments)
  "What the renderer returns for FUNCTION, which is for no form. Second value:
whether it has answered."
  (with-renderer-errors
    (cond ((connect-renderer)
           (send-changes)
           (values (wire-request *channel* :ask function arguments) t))
          (t (notice "~A is not possible: there is no program to show windows."
                     *function-name*)
             (values nil nil)))))

(defun take-optional-string (default)
  (if (string-next-p) (take-string) default))

(defun take-text ()
  "A string that is not empty."
  (when (and (string-next-p)
             (string= "" (autolisp-string-value (first *arguments*))))
    (argument-error "the string is empty"))
  (take-string))

;;; Messages

(defparameter *message-buttons*
  '((0 1) (1 3 4 5) (3 1 2) (4 4 2) (5 6 7) (6 6 7 2))
  "The style of a message box, then its buttons, each by what it returns: 1 OK, 2
Cancel, 3 Abort, 4 Retry, 5 Ignore, 6 Yes, 7 No.")

(defun message-buttons (style)
  "The buttons for STYLE and the index of the one that Enter presses; NIL when there
is no such style."
  (if (member style '(-1 0 2))
      (values '(1) 0)
      (multiple-value-bind (default kind) (floor style 10)
        (let ((buttons (and (plusp kind)
                            (rest (assoc kind *message-buttons*)))))
          (and (< -1 default (length buttons))
               (values buttons default))))))

(define-opendcl-function "MessageBox"
  (let* ((text (take-string))
         (title (take-optional-string "OpenDCL"))
         (style 0) (icon 0) (helpp nil))
    (when (integerp (first *arguments*))
      (setf style (first *arguments*))
      (unless (message-buttons style) (argument-error "there is no such style"))
      (pop *arguments*)
      (when (integerp (first *arguments*))
        (setf icon (first *arguments*))
        (unless (<= 0 icon 4) (argument-error "there is no such icon"))
        (pop *arguments*)
        (when (or (null (first *arguments*))
                  (eq (first *arguments*) (autolisp-true-symbol)))
          (setf helpp (take-optional-flag nil))
          (take-optional-integer 0))))    ; the language
    (no-more-arguments)
    (multiple-value-bind (buttons default) (message-buttons style)
      (cond (*opendcl-renderer-function*
             (values (ask-screen "MessageBox" title text buttons default icon helpp)))
            (t
             ;; the user can read it, but not choose
             (format *standard-output* "~&~A: ~A~%" title text)
             (finish-output *standard-output*)
             (and (null (rest buttons)) 1))))))

(define-opendcl-function "SuppressMessages"
  (let ((suppressp (take-optional-flag t)))
    (no-more-arguments)
    (setf *messages-suppressed-p* suppressp)
    (autolisp-true-symbol)))

(define-opendcl-function "HideErrorMsgBox"
  (no-more-arguments)
  (setf *messages-suppressed-p* t)
  (autolisp-true-symbol))

(define-opendcl-function "ShowErrorMsgBox"
  (no-more-arguments)
  (setf *messages-suppressed-p* nil)
  (autolisp-true-symbol))

;;; Files and folders

(defun file-types (texts)
  "TEXTS are \"Name|*.ext;*.ext\"; a text with one part is both. Return them as the
property Filter has them, in one string."
  (format nil "~{~A|~A~^|~}"
          (loop for text in texts
                for parts = (remove "" (uiop:split-string text :separator "|")
                                    :test #'string=)
                when parts
                  append (list (first parts) (or (second parts) (first parts))))))

(define-opendcl-function "SelectFiles"
  (let* ((types (cond ((string-next-p) (list (take-string)))
                      ((and (consp (first *arguments*))
                            (every (lambda (text) (typep text 'autolisp-string))
                                   (first *arguments*)))
                       (mapcar #'autolisp-string-value (pop *arguments*)))
                      (t '("All Files (*.*)|*.*"))))
         (title (take-optional-string ""))
         (start (take-optional-string "")))
    (no-more-arguments)
    (to-autolisp (ask-screen "SelectFiles" (file-types types) title start))))

(define-opendcl-function "SelectFolder"
  (let* ((title (take-text))
         (start (take-optional-string ""))
         (root (take-optional-string "")))
    (take-optional-integer 1)            ; how Windows shows them
    (no-more-arguments)
    (to-autolisp (ask-screen "SelectFolder" title
                             (if (string= start "") root start)))))

(define-opendcl-function "DirFiles"
  (let ((folder (take-string))
        (filter (take-optional-string "*.*")))
    (no-more-arguments)
    (loop for name in (directory-names (if (string= folder "") "." folder) filter 0)
          unless (member name '("." "..") :test #'string=)
            collect (make-autolisp-string name))))

(define-opendcl-function "GetHardDriveSize"
  (let ((drive (take-text)))
    (no-more-arguments)
    (when (= (length drive) 1)
      (setf drive (if (alpha-char-p (char drive 0))
                      (concatenate 'string drive ":/")
                      drive)))
    (when (char= (char drive (1- (length drive))) #\:)
      (setf drive (concatenate 'string drive "/")))
    (let ((size (ask-screen "GetFreeSpace" drive)))
      (and size (coerce size 'double-float)))))

;;; Linetypes and lineweights

(defun choose-item (title items index)
  "The index of the one of ITEMS, lists of texts, that the user chooses; NIL when
there is none. INDEX is that of the one selected first, or NIL."
  (values (ask-screen "SelectItem" title items (or index -1))))

(defun linetypes ()
  "(NAME DESCRIPTION) for each linetype of the drawing, ByLayer and ByBlock first."
  (let ((host (current-evaluation-host))
        (names (table-names :ltype)))
    (append '(("ByLayer" "") ("ByBlock" ""))
            (loop for name in (or (sort (copy-list names) #'string-lessp)
                                  '("Continuous"))
                  for record = (and names
                                    (clautolisp.cador:cador-find-table-record
                                     host :ltype name))
                  unless (member name '("ByLayer" "ByBlock") :test #'string-equal)
                    collect (list name
                                  (or (and record
                                           (text-group
                                            (clautolisp.drawing:symbol-table-record-data
                                             record)
                                            3))
                                      ""))))))

(define-opendcl-function "SelectLineType"
  (let ((by-names-p (take-optional-flag t)))
    (no-more-arguments)
    (let* ((items (if by-names-p (linetypes) (cddr (linetypes))))
           (index (choose-item "Select Linetype" items nil)))
      (and index (make-autolisp-string (first (nth index items)))))))

(define-opendcl-function "SelectLineWeight"
  (let* ((present (take-optional-integer -3))
         (by-names-p (take-optional-flag t)))
    (no-more-arguments)
    (let* ((items (if by-names-p *lineweight-items* (cddr *lineweight-items*)))
           (index (choose-item "Select Lineweight"
                               (loop for (name) in items collect (list name))
                               (position present items :key #'cdr))))
      (and index (cdr (nth index items))))))

;;; The screen

(define-opendcl-function "GetScreenSize"
  (no-more-arguments)
  (values (ask-screen "GetScreenSize")))

(define-opendcl-function "GetMouseCoords"
  (no-more-arguments)
  (mapcar (lambda (x) (coerce x 'double-float)) (ask-screen "GetMouseCoords")))

(define-opendcl-function "GetDwgMouseCoords"
  (no-more-arguments)
  (notice "~A is not possible: the drawing is in no window." *function-name*)
  nil)

(define-opendcl-function "GetFocus"
  (no-more-arguments)
  ;; without a renderer nothing has it
  (destructuring-bind (&optional number id) (and *channel* (ask-screen "GetFocus"))
    (let* ((form (and number (find-active-form number)))
           (control (and form (find-control-by-id form id))))
      (when form
        (mapcar #'make-autolisp-string
                (list* (project-key (form-project form))
                       (form-name form)
                       (and control
                            (not (eq control (form-itself form)))
                            (control-name control)
                            (list (control-name control)))))))))

(define-opendcl-function "ForceDwgRedraw"
  (no-more-arguments)
  (handler-case (clautolisp.autolisp-host:host-redraw (current-evaluation-host) nil nil)
    (error () nil))                      ; no drawing on a screen
  (autolisp-true-symbol))

(define-opendcl-function "SetCmdBarFocus"
  (no-more-arguments)
  nil)                                   ; that of a terminal is not ours to give

(define-opendcl-function "GetOLEColorValue"
  (flet ((next ()
           (let ((part (take-integer)))
             (unless (<= 0 part 255)
               (argument-error "a number from 0 to 255 is expected"))
             part))
         (colour (red green blue) (+ red (ash green 8) (ash blue 16))))
    (let ((first (first *arguments*)))
      (cond ((consp first)
             (unless (and (= (length first) 3)
                          (every (lambda (part) (and (realp part) (<= 0 part 255)))
                                 first))
               (argument-error "three numbers from 0 to 255 are expected"))
             (pop *arguments*)
             (no-more-arguments)
             (apply #'colour (mapcar #'truncate first)))
            ((integerp (second *arguments*))
             (let ((colour (colour (next) (next) (next))))
               (no-more-arguments)
               colour))
            (t (let ((number (take-integer)))
                 (no-more-arguments)
                 (values (ask-screen "GetColor" number))))))))

(macrolet ((define-conversion (name numerator denominator)
             `(define-opendcl-function ,name
                (let ((number (take-integer)))
                  (no-more-arguments)
                  ;; as Windows does: a half goes away from zero
                  (* (signum number)
                     (floor (+ (* (abs number) ,numerator) ,(floor denominator 2))
                            ,denominator))))))
  ;; there are 96 pixels and 1440 twips in an inch
  (define-conversion "XPixelsToTwips" 1440 96)
  (define-conversion "YPixelsToTwips" 1440 96)
  (define-conversion "XTwipsToPixels" 96 1440)
  (define-conversion "YTwipsToPixels" 96 1440))

(define-opendcl-function "GetBlockSize"
  (let ((name (take-text)))
    (no-more-arguments)
    (let* ((drawing (current-drawing))
           (found (and drawing (block-in drawing name)))
           (scene (and found (scene-of drawing found :quietp t))))
      (when (and scene (scene-items scene))
        (loop for length in (scene-size scene)
              repeat 2
              collect (coerce length 'double-float))))))

;;; Other programs

(define-opendcl-function "NavigateToURL"
  (let ((url (take-text)))
    (no-more-arguments)
    (to-autolisp (ask-screen "OpenURL" url))))

(defun mail-url (address parameters)
  (let ((parameters (string-left-trim "?" parameters)))
    (with-output-to-string (out)
      (format out "mailto:~A" address)
      (unless (string= parameters "")
        (format out "?~:[subject=~;~]" (find #\= parameters))
        (loop for character across parameters
              do (case character
                   (#\Space (write-string "%20" out))
                   (#\Return (write-string "%0D" out))
                   (#\Newline (write-string "%0A" out))
                   (t (write-char character out))))))))

(define-opendcl-function "ActivateEmail"
  (let* ((address (take-text))
         (parameters (take-optional-string "")))
    (no-more-arguments)
    (to-autolisp (ask-screen "OpenURL" (mail-url address parameters)))))

(define-opendcl-function "RegisterActiveXCtrl"
  (take-string)
  (no-more-arguments)
  (notice "~A: there are no ActiveX controls here." *function-name*)
  nil)

;;; Functions called now or later

(define-opendcl-function "Invoke"
  (let ((name (take-text)))
    (no-more-arguments)
    (call-autolisp-function
     (resolve-autolisp-function-designator (symbol-named name)))))

(define-opendcl-function "DelayedInvoke"
  (let ((delay (take-integer)))
    (when (minusp delay) (argument-error "the delay is negative"))
    (let ((name (take-text)))
      (no-more-arguments)
      (call-after delay name)
      (autolisp-true-symbol))))

(defvar *command-text* ""
  "What dcl-SendString has written on the command line and is not complete yet.")

(defun expression-end (text)
  "The index after the expression that begins TEXT with a parenthesis, or NIL when it
is not complete."
  (let ((depth 0) (index 0) (end (length text)))
    (loop while (< index end)
          do (case (char text index)
               (#\( (incf depth))
               (#\) (when (zerop (decf depth))
                      (return (1+ index))))
               (#\; (setf index (or (position #\Newline text :start index) end)))
               (#\" (incf index)
                (loop until (or (<= end index) (char= (char text index) #\"))
                      do (incf index (if (char= (char text index) #\\) 2 1)))))
             (incf index))))

(defun next-command-part (text)
  "What is to be done first of TEXT, typed on a command line: (:EVAL STRING) or
(:ENTER STRING), what is typed before a blank; NIL when nothing is complete. Second
value: the rest of TEXT."
  (cond ((string= text "") nil)
        ((char= (char text 0) #\()
         (let ((end (expression-end text)))
           (when end
             ;; the end of the line after it belongs to it
             (values (list :eval (subseq text 0 end))
                     (subseq text (if (and (< end (length text))
                                           (find (char text end) '(#\Space #\Newline)))
                                      (1+ end)
                                      end))))))
        (t (let ((end (position-if (lambda (character)
                                     (find character '(#\Space #\Newline)))
                                   text)))
             (when end
               (values (list :enter (subseq text 0 end)) (subseq text (1+ end))))))))

(defvar *command-values* '()
  "What was typed for a command that is not run yet, the last one first.")

(defun run-typed-command ()
  "Run the command in *COMMAND-VALUES*."
  (let ((values (member-if-not #'enter-p (reverse (shiftf *command-values* '())))))
    ;; Enter alone, when no command waits for it, is nothing here
    (when values
      (dispatch-autolisp-command values))))

(defun enter-p (value)
  "Whether VALUE is what Enter alone gives."
  (and (typep value 'autolisp-string)
       (string= "" (autolisp-string-value value))))

(defun evaluate-text (text)
  (autolisp-eval-progn (read-runtime-from-string text) (current-evaluation-context)))

(defun do-command-text ()
  "Do what *COMMAND-TEXT* says, but for the end when it is not complete."
  (let ((cancel (position (code-char 3) *command-text* :from-end t)))
    (when cancel                         ; Esc: what comes before it is lost
      (setf *command-text* (subseq *command-text* (1+ cancel))
            *command-values* '())))
  (loop
    (multiple-value-bind (part rest) (next-command-part *command-text*)
      (when (null part) (return))
      (setf *command-text* rest)
      (ecase (first part)
        (:enter (push (make-autolisp-string (second part)) *command-values*))
        (:eval (when (and *command-values* (enter-p (first *command-values*)))
                 (run-typed-command))    ; Enter has most often ended it
               (if *command-values*
                   ;; its value is what the command gets
                   (push (evaluate-text (second part)) *command-values*)
                   (evaluate-text (second part)))))))
  (when (string= *command-text* "")
    (run-typed-command)))

(defun type-command-text ()
  "DO-COMMAND-TEXT, whose errors are reported."
  (handler-case (do-command-text)
    (autolisp-runtime-error (condition)
      (setf *command-text* ""
            *command-values* '())
      (notice "error: ~A" (autolisp-runtime-error-message condition)))))

(define-opendcl-function "SendString"
  (let ((text (take-string)))
    (no-more-arguments)
    (setf *command-text*
          ;; one end of line, not two
          (concatenate 'string *command-text* (remove #\Return text)))
    ;; a command can be sent in several times
    (unless (member '(type-command-text) *later-calls* :test #'equal)
      (call-later 'type-command-text))
    (autolisp-true-symbol)))

;;; OpenDCL itself

(define-opendcl-function "GetVersion"
  (no-more-arguments)
  (destructuring-bind (major minor &rest more) *opendcl-version*
    (declare (ignore more))
    (coerce (+ major (/ minor 10)) 'double-float)))

(define-opendcl-function "GetVersionEx"
  (no-more-arguments)
  (make-autolisp-string (format nil "~{~D~^.~}" *opendcl-version*)))

(define-opendcl-function "UpdateVarNames"
  (no-more-arguments)
  (dolist (project *projects*)
    (set-form-variables project t))
  (dolist (form *active-forms*)
    (set-control-variables form t))
  (autolisp-true-symbol))

;;; clautolisp asks no site whether there is a new version.

(define-opendcl-function "UpdateCheck"
  (no-more-arguments)
  nil)

(define-opendcl-function "SetAutoUpdateCheck"
  (let ((enablep (take-optional-flag t)))
    (no-more-arguments)
    (true-value (not enablep))))
