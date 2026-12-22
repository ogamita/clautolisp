(in-package #:clautolisp.autolisp-opendcl)

;;;; runtime.lisp -- the OpenDCL functions an AutoLISP program calls: load a
;;;; project, show and close its forms, read and set properties.
;;;;
;;;; clautolisp holds the projects and the values of all the properties. A
;;;; renderer, reached through a WIRE-CHANNEL, shows the forms and reports what
;;;; the user changes and does. So a property has a value whether its form is
;;;; shown or not, and keeps it when the form is closed, as in OpenDCL.
;;;;
;;;; The functions do not exist until the command OPENDCL is run, which is how
;;;; programs load OpenDCL in a CAD: (command "_OPENDCL").

;;; Objects

(defstruct (loaded-project (:conc-name project-))
  key
  tree                                  ; as READ-OPENDCL-PROJECT gives it
  octets                                ; of its .odcl file
  (password nil)                        ; when dcl-Project-Import gave it one
  (new-pictures '())                    ; numbers of those the program has set
  (source-file nil)                     ; that dcl-Project-Load has read
  (forms '()))

(defstruct (control (:constructor %make-control))
  form id type name variable
  (properties '())                      ; (NAME . VALUE), the current values
  (events '())                          ; (NAME . HANDLER)
  (changed '())                         ; names whose value is not the project's
  (selection '())                       ; of a list: the indices, in order
  (unsent '())                          ; names whose value the renderer lacks
  (entries '())                         ; of an image combo box: its items
  (file "")                             ; the folder or the drawing it shows
  (list-view nil)                       ; what a list view shows, a LIST-VIEW
  (source nil)                          ; the drawing whose blocks it shows
  (scene nil)                           ; of a block, or those of a list of them
  (view nil)                            ; from where the scene is seen
  (grid nil)                            ; what a grid shows, a GRID
  (tree nil)                            ; what a tree shows, a TREE
  (images nil)                          ; its (:image-list ...), then its IMAGES
  (start nil)                           ; of a file explorer: (PATH EXTENSION)
  (chosen '())                          ; and the files the user has taken
  handle)                               ; the AutoLISP value that stands for it

(defstruct (entry (:constructor make-entry
                      (text &optional (image -1) (selected image) (indent 0)
                                      (data 0))))
  "An item of a combo box with images: its text, the numbers of its images when
it is not selected and when it is, its distance from the edge, its data."
  text image selected indent data)

(defstruct list-view
  (rows '())
  (columns '())
  (mark -1))                            ; the row the user was last on

(defstruct (row (:constructor make-row (cells &optional (data 0))))
  "CELLS is ((TEXT . IMAGE)...), without those at the end that were given nothing."
  cells data)

(defstruct (column (:constructor make-column
                       (caption justification width image)))
  "WIDTH is NIL for that of the caption, -1 for that of the cells."
  caption justification width image)

(defstruct grid
  (rows '())
  (columns '())                         ; as those of a list view
  (current (list -1 -1))                ; the row and the column of a cell
  (touched '()))                        ; (ROW COLUMN) of those to send again

(defstruct grid-row
  "CELLS does not have those at the end that were given nothing. The OWNED first
ones do not take their images from the properties of their columns."
  (cells '())
  (owned 0)
  (data 0))

(defstruct grid-cell
  "OTHER is the image of a cell of style 3 when it is checked, whose STATE is then
the number of that image plus one, as in OpenDCL. ITEMS are the texts the user can
choose from, ITEM-IMAGES their images."
  (text "") (style -1) (image -1) (other -1) (state 0) (items '())
  (item-images '()))

(defstruct tree-item
  "IMAGE is that of an item that is neither selected nor open. OPENED is true once
it has been open."
  id parent (children '()) (text "") (key "") (image -1) (selected-image -1)
  (open-image -1) (open nil) (opened nil) (data 0))

(defstruct (tree (:copier nil))         ; COPY-TREE is taken
  (top (make-tree-item :id 0))          ; what the items without a parent are in
  (items (make-hash-table))             ; by handle
  (keys (make-hash-table :test #'equalp)) ; those that have a key
  (selected nil)
  (changes '())                         ; what the renderer lacks, the last first
  (edited nil)                          ; what the user has typed, for EndLabelEdit
  (relabelled nil))                     ; the program has set a label since then

(defun image-combo-p (control)
  (eq (control-type control) :image-combo-box))

(defstruct form
  project type name id parent
  (controls '())                        ; the first is the form itself
  (number nil)                          ; its FID while it is active
  (shown nil)                           ; whether it is on the screen
  (status nil)                          ; what it was closed with
  (closing nil))                        ; what Form-Close gave while it was closing

(defmethod print-object ((object loaded-project) stream)
  (print-unreadable-object (object stream :type t)
    (prin1 (project-key object) stream)))
(defmethod print-object ((object form) stream)
  (print-unreadable-object (object stream :type t)
    (prin1 (form-path object) stream)))
(defmethod print-object ((object control) stream)
  (print-unreadable-object (object stream :type t)
    (prin1 (control-path object) stream)))

(defun form-itself (form)
  "The control that holds the properties of FORM."
  (first (form-controls form)))

(defun form-path (form)
  (format nil "~A/~A" (project-key (form-project form)) (form-name form)))

(defun control-path (control)
  (let ((form (control-form control)))
    (if (eq control (form-itself form))
        (form-path form)
        (format nil "~A/~A" (form-path form) (control-name control)))))

(defvar *projects* '() "The loaded projects, the last one first.")
(defvar *handles* (make-hash-table :test #'equal)
  "The value of the entity name that stands for a control -> the control.")
(defvar *handle-count* 0)
(defvar *active-forms* '() "The forms shown, the last one first.")
(defvar *form-count* 0 "The number of the last form shown.")
(defvar *channel* nil "The conversation with the renderer, or NIL.")
(defvar *renderer-projects* '() "The projects the renderer was given.")

(defvar *unsent-controls* '()
  "The controls of active forms with UNSENT values.")

(defvar *renderer-end-function* nil
  "Called without argument once the conversation with the renderer is over.")

(defvar *opendcl-renderer-function* nil
  "A function of no argument that starts a renderer and returns two streams, one
to read from it and one to write to it, and a function of no argument to call
when they are closed, or NIL. NIL when there is no renderer.")

(defparameter *renderer-patience* 15
  "The seconds a renderer has to say its first word: it is a program that may
have to be read from a slow disk.")

(defun new-handle (object)
  "A new AutoLISP value that stands for OBJECT."
  (let ((value (format nil "OpenDCL-~D" (incf *handle-count*))))
    (setf (gethash value *handles*) object)
    (make-autolisp-ename :value value)))

(defun make-control-of (form tree)
  "The control of FORM that TREE, from the project, describes."
  (let* ((parts (rest tree))
         (properties (getf parts :properties))
         (control
           (%make-control
            :form form :id (or (getf parts :id) 0) :name (getf parts :name)
            :type (if (eq (first tree) :form) :form (getf parts :type))
            :properties (copy-alist properties)
            :events (getf parts :events)
            :images (getf parts :image-list)
            :variable (cdr (assoc "VarName" properties :test #'string=)))))
    (setf (control-handle control) (new-handle control))
    control))

(defun make-loaded-project-of (tree key)
  (let ((project (make-loaded-project :key key :tree tree)))
    (dolist (part (getf (rest tree) :forms))
      (destructuring-bind (&key type name id parent controls &allow-other-keys)
          (rest part)
        (let ((form (make-form :project project :type type :name name :id id
                               :parent parent)))
          (setf (form-controls form)
                (cons (make-control-of form part)
                      (mapcar (lambda (control) (make-control-of form control))
                              controls)))
          (push form (project-forms project)))))
    (setf (project-forms project) (nreverse (project-forms project)))
    ;; A tab page has no name: it goes by that of the form it is in.
    (dolist (form (project-forms project))
      (unless (form-name form)
        (setf (form-name form)
              (or (loop for parent = (form-parent-form form)
                          then (form-parent-form parent)
                        while parent
                        when (form-name parent) return it)
                  (form-id form)))))
    project))

(defun form-own-id (form)
  "The :id of FORM, or NIL when it only repeats that of its parent, as the tab
pages of the projects OpenDCL saves do."
  (unless (equal (form-id form) (form-parent form))
    (form-id form)))

(defun form-parent-form (form)
  "The form of which FORM is a tab page, or NIL."
  (and (form-parent form)
       (find (form-parent form) (project-forms (form-project form))
             :key #'form-own-id :test #'equal)))

(defun form-pages (form)
  "The tab pages of FORM."
  (and (form-own-id form)
       (remove (form-own-id form) (project-forms (form-project form))
               :key #'form-parent :test-not #'equal)))

(defun form-and-pages (form)
  "FORM, its tab pages, the tab pages in these, and so on."
  (let ((found '()))
    (labels ((visit (form)
               (unless (member form found)
                 (push form found)
                 (mapc #'visit (form-pages form)))))
      (visit form))
    (nreverse found)))

(defun find-project (key)
  (find key *projects* :key #'project-key :test #'string-equal))

(defun find-form (project-key name)
  (let ((project (find-project project-key)))
    (and project
         (find name (stable-sort (copy-list (project-forms project))
                                 (lambda (a b)
                                   (and (null (form-parent a)) (form-parent b))))
               :key #'form-name :test #'equalp))))

(defun find-control (form name)
  "The control NAME of FORM or of its tab pages."
  (loop for part in (form-and-pages form)
          thereis (find name (rest (form-controls part))
                        :key #'control-name :test #'equalp)))

;;; The AutoLISP variables that hold the handles: that of a form as long as its
;;; project is loaded, those of the controls as long as the form is active. The
;;; names with _ instead of / are those of old versions.

(defun symbol-named (name)
  "The AutoLISP symbol that programs write as NAME."
  (intern-autolisp-symbol (string-upcase name) :original-name name))

(defun control-variables (control)
  (let ((name (or (text-or-nil (or (control-variable control) ""))
                  (control-path control))))
    (remove-duplicates (list name (substitute #\_ #\/ name))
                       :test #'string-equal)))

(defun set-variables (control value)
  (dolist (name (control-variables control))
    (set-autolisp-symbol-value (symbol-named name) value)))

(defun set-form-variables (project setp)
  (dolist (form (project-forms project))
    (unless (form-parent form)
      (let ((control (form-itself form)))
        (set-variables control (and setp (control-handle control)))))))

(defun set-control-variables (form setp)
  (dolist (control (rest (form-controls form)))
    (when (or (control-name control)
              (text-or-nil (or (control-variable control) "")))
      (set-variables control (and setp (control-handle control))))))

;;; Values

(defun to-autolisp (value)
  "The AutoLISP value of a property or of an argument of an event."
  (typecase value
    (string (make-autolisp-string value))
    ((eql t) (autolisp-true-symbol))
    ;; colours are unsigned in the file, LONG in AutoLISP
    (integer (if (<= #x80000000 value #xFFFFFFFF) (- value (ash 1 32)) value))
    (float (coerce value 'double-float))
    (cons (mapcar #'to-autolisp value))
    (t nil)))

(defun from-autolisp (value)
  "The value the wire carries for an AutoLISP VALUE; second value false when
there is none."
  (cond ((null value) (values nil t))
        ((typep value 'autolisp-string) (values (autolisp-string-value value) t))
        ((eq value (autolisp-true-symbol)) (values t t))
        ((or (integerp value) (floatp value)) (values value t))
        ((consp value)
         (loop with result = '()
               for rest = value then (cdr rest)
               while (consp rest)
               do (multiple-value-bind (item okp) (from-autolisp (car rest))
                    (unless okp (return (values nil nil)))
                    (push item result))
               finally (return (if (null rest)
                                   (values (nreverse result) t)
                                   (values nil nil)))))
        (t (values nil nil))))

(defun true-value (generalized-boolean)
  (and generalized-boolean (autolisp-true-symbol)))

;;; Arguments. Each function gets the list of its arguments in *ARGUMENTS* and
;;; takes them one by one, since a control is one argument or several.

(defvar *function-name*)
(defvar *arguments*)
(defvar *argument-count*)

(defun argument-error (control &rest arguments)
  (signal-autolisp-runtime-error
   :type-error "~A: argument ~D: ~?"
   *function-name* (- *argument-count* (length *arguments*)) control arguments))

(defun string-next-p ()
  (typep (first *arguments*) 'autolisp-string))

(defun need-argument ()
  (unless *arguments*
    (signal-autolisp-runtime-error :wrong-number-of-arguments
                                   "~A: too few arguments" *function-name*)))

(defun take-string ()
  (need-argument)
  (unless (string-next-p) (argument-error "a string is expected"))
  (autolisp-string-value (pop *arguments*)))

(defun take-integer ()
  (need-argument)
  (unless (integerp (first *arguments*))
    (argument-error "an integer is expected"))
  (pop *arguments*))

(defun take-optional-flag (default)
  "T or NIL when that is what comes next; DEFAULT otherwise."
  (cond ((null *arguments*) default)
        ((null (first *arguments*)) (pop *arguments*) nil)
        ((eq (first *arguments*) (autolisp-true-symbol)) (pop *arguments*) t)
        (t default)))

(defun no-more-arguments ()
  (when *arguments*
    (signal-autolisp-runtime-error :wrong-number-of-arguments
                                   "~A: too many arguments" *function-name*)))

(defun take-control ()
  "A control: its handle, or the names of its project, its form and itself. The
form itself, when the third string is missing or names no control."
  (need-argument)
  (let ((argument (first *arguments*)))
    (cond
      ((typep argument 'autolisp-ename)
       (let* ((value (autolisp-ename-value argument))
              (control (and (stringp value) (gethash value *handles*))))
         (unless (control-p control)
           (argument-error "this is not an OpenDCL form or control"))
         (pop *arguments*)
         control))
      ((string-next-p)
       (let* ((project (take-string))
              (name (take-string))
              (form (or (find-form project name)
                        (argument-error "there is no form ~A/~A" project name)))
              (control (and (string-next-p)
                            (find-control form (autolisp-string-value
                                                (first *arguments*))))))
         (cond (control (pop *arguments*) control)
               (t (form-itself form)))))
      ((null argument) (argument-error "the form or control is nil"))
      (t (argument-error "a form or a control is expected")))))

(defun take-form ()
  (let ((control (take-control)))
    (unless (eq control (form-itself (control-form control)))
      (argument-error "a form is expected, not a control"))
    (control-form control)))

(defun take-active-form ()
  (let ((form (take-form)))
    (unless (form-number form)
      (argument-error "the form ~A is not active" (form-path form)))
    form))

(defun take-project ()
  (let ((key (take-string)))
    (or (find-project key) (argument-error "no project ~A is loaded" key))))

;;; The conversation with the renderer

(defvar *messages-suppressed-p* nil "What dcl-SuppressMessages has said.")

(defun notice (control &rest arguments)
  (unless *messages-suppressed-p*
    (format *standard-output* "~&; OpenDCL: ~?~%" control arguments)
    (finish-output *standard-output*)))

(defun find-active-form (number)
  (find number *active-forms* :key #'form-number))

(defun find-control-by-id (form id)
  (if (eql id 0)
      (form-itself form)
      (find id (rest (form-controls form)) :key #'control-id)))

(defun forget-form (form status)
  "FORM is closed, and its tab pages with it."
  (dolist (part (form-and-pages form))
    (when (form-number part)
      (setf *active-forms* (remove part *active-forms*)
            (form-number part) nil
            (form-shown part) nil
            (form-status part) status
            (form-closing part) nil)
      (dolist (control (form-controls part))
        (setf (control-unsent control) '()))
      (set-control-variables part nil))))

(defun end-channel (channel end-function)
  (ignore-errors (wire-send channel '(:bye)))
  (ignore-errors (close (wire-channel-output channel)))
  (ignore-errors (close (wire-channel-input channel)))
  (when end-function
    (ignore-errors (funcall end-function))))

(defun disconnect-renderer ()
  "Forget the renderer; the forms it showed are closed."
  (when *channel*
    (let ((channel *channel*)
          (end *renderer-end-function*))
      (setf *channel* nil
            *renderer-end-function* nil
            *renderer-projects* '())
      (end-channel channel end))
    (loop while *active-forms*
          do (forget-form (first *active-forms*) nil))))

(defun connect-renderer ()
  "The channel to the renderer, started if need be; NIL when there is none."
  (or *channel*
      (when *opendcl-renderer-function*
        (multiple-value-bind (input output end)
            (funcall *opendcl-renderer-function*)
          (let ((channel (make-wire-channel input output
                                            :answer-function 'answer-renderer
                                            :change-function 'note-change))
                (greeted nil))
            (unwind-protect
                 (progn
                   (wire-greet-renderer channel :limit *renderer-patience*)
                   (setf greeted t))
              (unless greeted (end-channel channel end)))
            (setf *renderer-end-function* end
                  *channel* channel))))))

(defun make-opendcl-renderer-function (command)
  "A function for *OPENDCL-RENDERER-FUNCTION* that starts the program COMMAND, a
string for the shell or a list (PROGRAM ARGUMENT...)."
  (lambda ()
    (let ((process (handler-case (launch-gui-driver command)
                     (error (condition)
                       (wire-error :closed "it cannot be started: ~A"
                                   condition)))))
      (values (uiop:process-info-output process)
              (uiop:process-info-input process)
              (lambda ()
                ;; It ends by itself after :BYE, unless something is wrong.
                (loop repeat 100
                      while (uiop:process-alive-p process)
                      do (sleep 1/50))
                (when (uiop:process-alive-p process)
                  (uiop:terminate-process process))
                (uiop:wait-process process))))))

(defmacro with-renderer-errors (&body body)
  "The values of BODY; NIL, after a word to the user, if the renderer is lost or
says nonsense. A request it refuses leaves it as it is."
  `(call-with-renderer-errors (lambda () ,@body)))

(defun call-with-renderer-errors (function)
  (handler-case (funcall function)
    (opendcl-wire-error (condition)
      (notice "~A" (sexp-wire-error-message condition))
      (when (member (opendcl-wire-error-code condition)
                    '(:closed :bad-message :version :silent))
        (disconnect-renderer))
      nil)
    (sexp-wire-error (condition)
      (notice "~A" (sexp-wire-error-message condition))
      (disconnect-renderer)
      nil)))

(defun note-change (number id name value)
  "The user has changed a property."
  (let* ((form (find-active-form number))
         (control (and form (find-control-by-id form id)))
         (property (and control
                        (assoc name (control-properties control)
                               :test #'string-equal))))
    (cond ((null control))
          ((string= name "Selection") (setf (control-selection control) value))
          ((string= name "Folder") (folder-opened control value))
          ((string= name "Files") (setf (control-chosen control) value))
          (property
           (setf (cdr property) value)
           (pushnew (car property) (control-changed control)
                    :test #'string=)
           (list-property-changed control (car property)))
          ((control-list-view control) (list-view-changed control name value))
          ((control-grid control) (grid-changed control name value))
          ((control-tree control) (tree-changed control name value)))))

(defvar *later-calls* '()
  "The handlers to call once clautolisp waits for a command, with their arguments,
the last one first. A Lisp symbol is a function of ours.")

(defvar *delayed-calls* '()
  "(TIME . NAME): the functions to call at TIME, in internal real time, the next one
first.")

(defun call-later (function &rest arguments)
  (push (cons function arguments) *later-calls*))

(defun call-after (milliseconds name)
  "Call the function NAME in MILLISECONDS or a little later."
  (setf *delayed-calls*
        (merge 'list *delayed-calls*
               (list (cons (+ (get-internal-real-time)
                              (ceiling (* milliseconds internal-time-units-per-second)
                                       1000))
                           name))
               #'< :key #'car)))

(defun make-delayed-calls ()
  "Call the functions whose time has come, not those that these delay."
  (loop with now = (get-internal-real-time)
        with due = (loop while (and *delayed-calls*
                                    (<= (car (first *delayed-calls*)) now))
                         collect (cdr (pop *delayed-calls*)))
        while due
        do (call-handler-function (pop due) '())))

(defvar *answer-expected-p* nil
  "Whether the renderer waits for what the handler returns.")

(defun form-of-window (form)
  "FORM, or the one whose tab page it is."
  (loop for parent = (form-parent-form form)
        while parent do (setf form parent)
        finally (return form)))

(defun modal-p (form)
  "Whether dcl-Form-Show waits until FORM is closed."
  (member (form-type form) '(:modal :file-dialog)))

(defun later-p (control event)
  "Whether the handler of EVENT is called when clautolisp is ready for a command: the
property EventInvoke asks for it, which modal forms ignore."
  (and (not *answer-expected-p*)
       (string-not-equal event "Initialize")
       (eql 1 (cdr (assoc "EventInvoke" (control-properties control)
                          :test #'string=)))
       (not (modal-p (form-of-window (control-form control))))))

(defun call-handler-function (handler arguments)
  "Call the function HANDLER. An error in it is reported and does not close the
form."
  (handler-case
      (apply #'call-autolisp-function
             (resolve-autolisp-function-designator (symbol-named handler))
             (mapcar #'to-autolisp arguments))
    (autolisp-runtime-error (condition)
      (notice "~A: error: ~A" handler
              (autolisp-runtime-error-message condition))
      nil)))

(defun call-handler (control event arguments)
  "Call the function that handles EVENT, a name, of CONTROL, now or later."
  (let ((handler (cdr (assoc event (control-events control)
                             :test #'string-equal))))
    (cond ((null handler) nil)
          ((later-p control event)
           (apply #'call-later handler arguments)
           nil)
          (t (call-handler-function handler arguments)))))

(defun make-later-calls ()
  "Call the handlers that wait, not those that these make wait."
  (loop for (handler . arguments) in (reverse (shiftf *later-calls* '()))
        do (if (symbolp handler)
               (apply handler arguments)
               (call-handler-function handler arguments))))

(defun handle-event (number id name arguments)
  (let* ((form (find-active-form number))
         (control (and form (find-control-by-id form id))))
    ;; A form closed meanwhile has no events any more.
    (when control
      (prog1 (cond ((drag-event-p name) (drag-event control name arguments))
                   ((control-tree control) (tree-event control name arguments))
                   (t (call-handler control name arguments)))
        (when *channel* (send-changes))))))

(defun answer-renderer (request &rest arguments)
  (ecase request
    (:event (multiple-value-bind (value okp)
                (from-autolisp (let ((*answer-expected-p* t))
                                 (apply #'handle-event arguments)))
              ;; anything that is not nil is true, an entity name too
              (if okp value t)))
    (:cell-items (apply #'cell-items arguments))))

(defun handle-message (message)
  (ecase (first message)
    (:event (apply #'handle-event (rest message)))
    (:form-closed
     (destructuring-bind (number status position) (rest message)
       (let ((form (find-active-form number)))
         (when form
           (finish-form form (or (form-closing form) status) position)))))
    (:error (notice "~A" (second message)))
    (:opendcl-hello)))

(defun finish-form (form status position)
  "FORM has disappeared from the screen: its last event, then forget it."
  (dolist (part (form-and-pages form))
    (call-handler (form-itself part) "Close" (or position '(0 0))))
  (forget-form form status))

(defun wait-for-form (form number)
  "Deal with what the renderer says until FORM, shown as NUMBER, is closed."
  (loop while (eql (form-number form) number)
        do (send-changes)
           (let ((message (wire-next-message *channel* :wait (null *delayed-calls*))))
             (case message
               (:eof (wire-error :closed "it has ended."))
               ((nil) (sleep 1/50))
               (t (handle-message message))))
           (make-delayed-calls)))

(defun opendcl-handle-pending-messages ()
  "Deal with what the renderer has said about the modeless forms, without
waiting for more."
  (with-renderer-errors
    (when *channel* (send-changes))
    (loop for message = (and *channel*
                             (wire-next-message *channel* :wait nil))
          while message
          do (when (eq message :eof)
               (wire-error :closed "it has ended."))
             (handle-message message)))
  ;; even when the renderer has just been lost
  (make-later-calls)
  (make-delayed-calls)
  (with-renderer-errors (when *channel* (send-changes))))

(defun input-state (stream)
  "Whether STREAM has something to read: :READY, :EOF at its end, or NIL."
  (if (typep stream 'concatenated-stream)
      ;; SBCL says nothing of the end of the last part.
      (loop for part in (concatenated-stream-streams stream)
            for state = (input-state part)
            unless (eq state :eof)
              return state
            finally (return :eof))
      ;; Not LISTEN: with SBCL it takes the end of the input of a terminal,
      ;; Control-D, and says nothing of it.
      (let ((character (read-char-no-hang stream nil :eof)))
        (case character
          ((nil) nil)
          (:eof :eof)
          (t (unread-char character stream)
             :ready)))))

(defun opendcl-wait-for-input (stream)
  "Deal with the modeless forms until STREAM, where the user types, has something
to read. Return :EOF at its end, another value otherwise; at once when no form is
active and nothing is to be done later."
  (when *later-calls* (opendcl-handle-pending-messages))
  (loop while (or *later-calls* *delayed-calls* (and *channel* *active-forms*))
        do (let ((state (input-state stream)))
             (when state (return state)))
           (opendcl-handle-pending-messages)
           (sleep 1/50)))

;;; Showing and closing

(defun send-property (control name)
  (let ((form (control-form control)))
    (wire-send *channel*
               (list :property-set (form-number form)
                     (if (eq control (form-itself form)) 0 (control-id control))
                     name
                     (cond ((string= name "Selection")
                            (control-selection control))
                           ((string= name "ItemImages") (entry-images control))
                           ((string= name "LayerStates") (layer-states control))
                           ((string= name "Start") (control-start control))
                           ((string= name "ImageList") (image-list-to-wire control))
                           ((string= name "List") (items control))
                           ((member name '("Folder" "DwgName") :test #'string=)
                            (control-file control))
                           ((member name '("Scene" "View" "BlockScenes")
                                    :test #'string=)
                            (block-to-wire control name))
                           ((and (control-list-view control)
                                 (member name '("Rows" "Columns" "SelectionMark")
                                         :test #'string=))
                            (list-view-to-wire control name))
                           ((and (control-grid control)
                                 (member name '("Rows" "Columns" "Cells"
                                                "CurrentCell")
                                         :test #'string=))
                            (grid-to-wire control name))
                           ((string= name "Changes") (tree-to-wire control))
                           (t (cdr (assoc name (control-properties control)
                                          :test #'string=))))))))

;;; A program fills a list item by item. The renderer gets the whole of it, once,
;;; when clautolisp next waits for it or asks it something.

(defun changed-later (control name)
  "Have SEND-CHANGES send the value of the property NAME of CONTROL, if its form
is active."
  (when (form-number (control-form control))
    (pushnew name (control-unsent control) :test #'string=)
    (pushnew control *unsent-controls*)))

(defun send-changes ()
  "Send the values CHANGED-LATER has noted."
  (loop while *unsent-controls*
        do (let* ((control (pop *unsent-controls*))
                  (names (shiftf (control-unsent control) '())))
             ;; the items before what is selected among them
             (dolist (name '("ImageList" "Start" "Picture" "DwgName" "Folder" "List" "ItemImages" "ItemData" "LayerStates"
                             "Scene" "View" "BlockScenes" "Rows" "Columns" "Changes" "Cells" "CurrentCell" "Selection"
                             "SelectionMark" "Text" "Value"
                             "TabCaptionList" "ButtonCaptionList"
                             "ButtonToolTipList" "CurrentSelection"))
               (when (member name names :test #'string=)
                 (send-property control name))))))

(defun open-form (form position)
  "Have the renderer make FORM, let its Initialize handler prepare it, then show
it. Return its number, or NIL when it was closed at once."
  (let ((project (form-project form))
        (number (1+ *form-count*)))
    (unless (member project *renderer-projects*)
      (wire-send *channel* (list :project-load (project-key project)
                                 (project-to-wire (project-tree project))))
      (push project *renderer-projects*))
    (dolist (part (form-and-pages form))
      (setf (form-number part) (incf *form-count*)
            (form-status part) nil)
      (push part *active-forms*)
      (wire-send *channel* (list :form-open (form-number part)
                                 (project-key project)
                                 (position part (project-forms project))
                                 (and (eq part form) position)))
      (mapc #'prepare-list-control (form-controls part))
      (mapc #'prepare-drawing-control (form-controls part))
      (mapc #'prepare-list-view (form-controls part))
      (mapc #'prepare-block-control (form-controls part))
      (mapc #'prepare-grid (form-controls part))
      (mapc #'prepare-tree (form-controls part))
      (mapc #'prepare-file-explorer (form-controls part))
      (dolist (control (form-controls part))
        (dolist (name (reverse (control-changed control)))
          (send-property control name)
          (setf (control-unsent control)
                (remove name (control-unsent control) :test #'string=))))
      (set-control-variables part t))
    (dolist (part (form-and-pages form))
      (when (eql (form-number form) number)
        (call-handler (form-itself part) "Initialize" '())))
    (when (eql (form-number form) number)
      (send-changes)
      (wire-send *channel* (list :form-show number))
      (dolist (part (form-and-pages form))
        (setf (form-shown part) t))
      number)))

(defun show-form (form position)
  "What dcl-Form-Show returns for FORM."
  (cond
    ;; a tab page is shown with the form that has it
    ((or (form-parent form) (eq (form-type form) :options-tab)) nil)
    ((form-number form)
     (wire-send *channel* (list :form-show (form-number form)))
     (form-number form))
    ((not (connect-renderer))
     (notice "~A cannot be shown: there is no program to show OpenDCL forms."
             (form-path form))
     nil)
    ((not (modal-p form))
     (open-form form position))
    (t
     (let ((number (open-form form position)))
       (unwind-protect
            (when number
              (wait-for-form form number))
         ;; left by a non-local exit, or by the loss of the renderer
         (when (and number *channel* (eql (form-number form) number))
           (ignore-errors
            (wire-request *channel* :form-close number 2))
           (forget-form form 2)))
       (form-status form)))))

(defun close-form (form status)
  "Close FORM and return where it was."
  (let ((number (form-number form)))
    (handler-case
        (let ((position (wire-request *channel* :form-close number status)))
          (unless (argument-of-kind-p :position position)
            (wire-error :bad-message "the position of a form is not one."))
          (when (eql (form-number form) number)
            (finish-form form status position))
          (or position (list 0 0)))
      (opendcl-wire-error (condition)
        ;; The user has just closed it: the message that says so is on its way.
        ;; This is so in the handlers of Ok and Cancel, where the status that
        ;; Form-Close gives replaces 1 and 2.
        (unless (eq (opendcl-wire-error-code condition) :no-such-form)
          (error condition))
        (setf (form-closing form) status)
        nil))))

;;; Projects

(defun project-file (name)
  "The file of the project NAME, looked for as LOAD does, or NIL."
  (let ((file (substitute #\/ #\\ name)))
    (flet ((look (name) (resolve-load-pathname name)))
      (or (and (find #\. file :start (1+ (or (position #\/ file :from-end t) -1)))
               (look file))
          (look (concatenate 'string file ".odcl"))))))

(defun project-text-octets (text)
  "The octets of the .odcl file that TEXT holds in base 64, whatever is around the
digits: a .lsp file is a quoted list of strings."
  (handler-case
      (base64-to-octets
       (remove-if-not (lambda (character)
                        (or (find character *base64-digits*)
                            (char= character #\=)))
                      text))
    (opendcl-wire-error ()
      (project-error :not-a-project 0 "This is not an OpenDCL project."))))

(defun read-project-file (file)
  "The tree of the project in FILE, and the octets of the .odcl file: a file .lsp
holds them in base 64."
  (let ((octets (file-octets file)))
    (when (string-equal (pathname-type file) "lsp")
      ;; in UTF-16 too: its other octets are not digits
      (setf octets (project-text-octets (map 'string #'code-char octets))))
    (values (parse-opendcl-project octets) octets)))

(defun add-project (tree octets key)
  (let ((project (make-loaded-project-of tree key)))
    (setf (project-octets project) octets)
    (push project *projects*)
    (set-form-variables project t)
    project))

(defun load-project (name reload key)
  "The project in the file NAME, loaded unless it is already; NIL if it cannot
be."
  (let ((expected (substitute #\_ #\Space
                              (or key
                                  (let ((start (position-if
                                                (lambda (c) (find c "/\\:"))
                                                name :from-end t)))
                                    (let ((base (subseq name
                                                        (if start (1+ start) 0))))
                                      (subseq base 0 (position #\. base))))))))
    (or (and (not reload) (find-project expected))
        (let ((file (project-file name)))
          (if (null file)
              (progn (notice "~A: there is no such project file." name) nil)
              (handler-case
                  (multiple-value-bind (tree octets) (read-project-file file)
                    (let* ((key (or key (getf (rest tree) :name)))
                           (loaded (find-project key)))
                      (cond
                        ((and loaded (not reload)) loaded)
                        (t
                         (when loaded (unload-project loaded t))
                         (let ((project (add-project tree octets key)))
                           (setf (project-source-file project) file)
                           project)))))
                (opendcl-project-error (condition)
                  (notice "~A: ~A" name condition)
                  nil)))))))

(defun unload-project (project force)
  "Forget PROJECT. Return false when a form is active, unless FORCE."
  (let ((active (remove-if #'form-parent
                           (intersection *active-forms*
                                         (project-forms project)))))
    (when (or force (null active))
      (dolist (form active)
        ;; a Close handler may have closed the next one
        (when (form-number form)
          (with-renderer-errors (close-form form 0)))
        (forget-form form 0))
      (set-form-variables project nil)
      (dolist (form (project-forms project))
        (dolist (control (form-controls form))
          (remhash (autolisp-ename-value (control-handle control)) *handles*)))
      (setf *projects* (remove project *projects*))
      (dolist (form (project-forms project))
        (forget-images (form-controls form)))
      (when (and *channel* (member project *renderer-projects*))
        (setf *renderer-projects* (remove project *renderer-projects*))
        (with-renderer-errors
          (wire-send *channel* (list :project-unload (project-key project)))
          t))
      t)))

;;; Properties

(defun find-property (control name)
  "The (NAME . VALUE) of CONTROL; an AutoLISP error when it has none."
  (cond ((string-equal name "(Name)")
         (cons "(Name)" (control-name control)))
        ((assoc name (control-properties control) :test #'string-equal))
        ((let ((event (assoc name (control-events control) :test #'string-equal)))
           event))
        (t (argument-error "~A is not a property of ~A"
                           name (control-path control)))))

(defun property-value-accepted-p (old new)
  "Whether a property whose value is OLD can have the value NEW."
  (typecase old
    (string (stringp new))
    (integer (integerp new))
    (float (realp new))
    (cons (listp new))
    ;; nil: false, an empty list, or no value
    (t (or (typep new 'boolean) (and (null old) (listp new))))))

(defun property-of (control name)
  "The AutoLISP value of the property NAME of CONTROL."
  (let ((property (find-property control name)))
    (if (string= (car property) "ImageList")
        (images-handle (image-list-of control))
        (to-autolisp (cdr property)))))

(defun set-property (control name value)
  "Give the property NAME of CONTROL the AutoLISP VALUE."
  (let ((property (find-property control name)))
    (when (string= (car property) "ImageList")
      ;; the caller takes the argument
      (let ((*arguments* (list value)))
        (set-image-list control (or (take-images)
                                    (argument-error "the image list is nil"))))
      (return-from set-property))
    (multiple-value-bind (new okp) (from-autolisp value)
      (unless (and okp
                   (member property (control-properties control))
                   (property-value-accepted-p (cdr property) new)
                   (or (string/= (car property) "List") (every #'stringp new)))
        (argument-error "this is not a value for ~A" (car property)))
      (setf (cdr property)
            (if (and (floatp (cdr property)) (integerp new))
                (coerce new 'double-float)
                new)))
    (pushnew (car property) (control-changed control) :test #'string=)
    (when (form-number (control-form control))
      (with-renderer-errors
        (send-changes)
        (send-property control (car property))))
    (list-property-set control (car property))
    (block-property-set control (car property))
    (grid-property-set control (car property))))

(defun control-class-name (control)
  "The type of CONTROL as OpenDCL names it: TextButton for :TEXT-BUTTON."
  (case (control-type control)
    (:active-x "AxControl")
    (t (if (symbolp (control-type control))
           (remove #\- (string-capitalize (control-type control)))
           "Custom"))))

;;; The functions

(defparameter *opendcl-functions* '()
  "The name of each function -> what it does, once its arguments are set.")

(defparameter *opendcl-function-aliases*
  '(("Control-ForceUpdateNow" . "Control-Redraw")
    ("Control-GetCurPos" . "Control-GetPos")
    ("Control-TabOrder" . "Control-ZOrder")
    ("Form-GetHWND" . "Control-GetHWND")
    ("Form-GetRectangle" . "Control-GetPos")
    ("Form-SetDialogMinMaxSizes" . "Form-SetMinMaxSizes")
    ("Form-SetFocus" . "Control-SetFocus")
    ("Form-SetPos" . "Control-SetPos")
    ("ComboBox-DeleteString" . "ComboBox-DeleteItem")
    ("ComboBox-GetTBText" . "ComboBox-GetEBText")
    ("ImageComboBox-DeleteString" . "ImageComboBox-DeleteItem")
    ("ImageComboBox-GetTBText" . "ImageComboBox-GetEBText")
    ("TextBox-GetModify" . "TextBox-IsModified")
    ("InvokeFunc" . "Invoke")
    ("Insert" . "InsertBlock")
    ("LoadXref" . "AttachXref")
    ("GetPictureSize" . "Project-GetPictureSize")
    ("LoadProject" . "Project-Load")
    ("Load_Dialog" . "Project-Load")
    ("Unload_Dialog" . "Project-Unload")
    ("GetLineType" . "SelectLineType")
    ("GetLineWeight" . "SelectLineWeight")
    ("BrowseFolder" . "SelectFolder")
    ("MultiFileDialog" . "SelectFiles")
    ("CheckBin" . "BinFile-Check")
    ("CloseBin" . "BinFile-Close")
    ("OpenBin" . "BinFile-Open")
    ("ReadBin" . "BinFile-Read")
    ("WriteBin" . "BinFile-Write")
    ("FileDlg-GetFileExt" . "FileExplorer-GetFileExt")
    ("FileDlg-GetFileName" . "FileExplorer-GetFileName")
    ("FileDlg-GetFileNameList" . "FileExplorer-GetFileNameList")
    ("FileDlg-GetFileTitle" . "FileExplorer-GetFileTitle")
    ("FileDlg-GetFolderName" . "FileExplorer-GetFolderName")
    ("FileDlg-GetFolderPath" . "FileExplorer-GetFolderPath")
    ("FileDlg-GetPathName" . "FileExplorer-GetPathName")
    ("FileDlg-GetSelectionCount" . "FileExplorer-GetSelCount")
    ("FileDlg-SetOkButtonText" . "FileExplorer-SetOkButtonText")
    ("ConfigTab-IsApplyEnabled" . "Form-IsApplyEnabled")
    ("ConfigTab-SetApplyEnabled" . "Form-SetApplyEnabled")
    ("FlushGraphicButtons" . "Form-RecalcLayout")
    ("PictureBox-DrawFillRect" . "PictureBox-DrawSolidRect")
    ("ListBox-DeleteString" . "ListBox-DeleteItem")
    ("ListBox-GetSel" . "ListBox-IsItemSelected")
    ("ListBox-GetText" . "ListBox-GetItemText")
    ("ListBox-SetSel" . "ListBox-SelectItem")
    ("Animate-Close" . "Animation-Close")
    ("Animate-Load" . "Animation-Load")
    ("Animate-Play" . "Animation-Play")
    ("Animate-Seek" . "Animation-Seek")
    ("Animate-Stop" . "Animation-Stop")
    ("BlockView-LoadDwg" . "BlockView-DisplayDwg")
    ("BlockView-LoadDwgToScale" . "BlockView-DisplayDwgToScale")
    ("DwgList-DeleteString" . "DwgList-DeleteItem")
    ("DwgList-GetSel" . "DwgList-IsItemSelected")
    ("DwgList-SetSel" . "DwgList-SelectItem")
    ("ListView-CalcColWidth" . "ListView-CalcColumnWidth")
    ("ListView-CountItems" . "ListView-GetCount")
    ("ListView-GetColWidth" . "ListView-GetColumnWidth")
    ("ListView-SetColWidth" . "ListView-SetColumnWidth")
    ("Grid-CalcColWidth" . "Grid-CalcColumnWidth")
    ("Grid-CancelItemEdit" . "Grid-CancelCellEdit")
    ("Grid-GetColCount" . "Grid-GetColumnCount")
    ("Grid-GetColImage" . "Grid-GetColumnImage")
    ("Grid-GetColItems" . "Grid-GetColumnCells")
    ("Grid-GetColWidth" . "Grid-GetColumnWidth")
    ("Grid-GetCurSel" . "Grid-GetCurCell")
    ("Grid-GetItemCheck" . "Grid-GetCellCheckState")
    ("Grid-GetItemData" . "Grid-GetRowData")
    ("Grid-GetItemDropList" . "Grid-GetCellDropList")
    ("Grid-GetItemImage" . "Grid-GetCellImages")
    ("Grid-GetItemText" . "Grid-GetCellText")
    ("Grid-GetRowItems" . "Grid-GetRowCells")
    ("Grid-SelCurCell" . "Grid-SetCurCell")
    ("Grid-SelCurRow" . "Grid-SetCurCell")
    ("Grid-SetColImage" . "Grid-SetColumnImage")
    ("Grid-SetColWidth" . "Grid-SetColumnWidth")
    ("Grid-SetItemCheck" . "Grid-SetCellCheckState")
    ("Grid-SetItemData" . "Grid-SetRowData")
    ("Grid-SetItemDropList" . "Grid-SetCellDropList")
    ("Grid-SetItemImage" . "Grid-SetCellImages")
    ("Grid-SetItemStyle" . "Grid-SetCellStyle")
    ("Grid-SetItemText" . "Grid-SetCellText")
    ("Grid-SortNumericItems" . "Grid-SortNumericCells")
    ("Grid-SortTextItems" . "Grid-SortTextCells")
    ("Grid-StartItemEdit" . "Grid-StartCellEdit")
    ("Tree-CancelEditLabel" . "Tree-CancelLabelEdit")
    ("Tree-CountItems" . "Tree-GetCount")
    ("Tree-EditLabel" . "Tree-StartLabelEdit")
    ("Tree-GetItemText" . "Tree-GetItemLabel")
    ("Tree-GetParent" . "Tree-GetParentItem")
    ("Tree-InsertAfter" . "Tree-AddSibling")
    ("Tree-SetItemText" . "Tree-SetItemLabel")
    ("Month-GetCurSel" . "Calendar-GetCurSel")
    ("Month-GetMonthRangeEnd" . "Calendar-GetMonthRangeEnd")
    ("Month-GetMonthRangeStart" . "Calendar-GetMonthRangeStart")
    ("Month-GetRangeEnd" . "Calendar-GetRangeEnd")
    ("Month-GetRangeStart" . "Calendar-GetRangeStart")
    ("Month-GetSelRangeEnd" . "Calendar-GetSelRangeEnd")
    ("Month-GetSelRangeStart" . "Calendar-GetSelRangeStart")
    ("Month-GetToday" . "Calendar-GetToday")
    ("Month-SetCurSel" . "Calendar-SetCurSel")
    ("Month-SetRange" . "Calendar-SetRange")
    ("Month-SetSelRange" . "Calendar-SetSelRange")
    ("OptionList-AddList" . "OptionList-AddButton")
    ("OptionList-AddString" . "OptionList-AddButton")
    ("OptionList-DeleteString" . "OptionList-DeleteButton")
    ("OptionList-GetText" . "OptionList-GetButtonCaption")
    ("OptionList-InsertString" . "OptionList-InsertButton")
    ("OptionList-SetEnabled" . "OptionList-SetButtonEnabled")
    ("OptionList-SetTttTitle" . "OptionList-SetButtonTooltip")
    ("Tab-GetControlArea" . "TabStrip-GetControlArea")
    ("Tab-GetCurSel" . "TabStrip-GetCurSel")
    ("Tab-GetRowCount" . "TabStrip-GetRowCount")
    ("Tab-HideTab" . "TabStrip-HideTab")
    ("Tab-SetCurSel" . "TabStrip-SetCurSel")
    ("Tab-ShowTab" . "TabStrip-ShowTab")
    ("Tab-SetTabText" . "TabStrip-SetTabCaption"))
  "Another name of a function -> its name.")

(defparameter *property-function-aliases*
  '(("Control" "AlternateColor" . "AlternatingColor")
    ("Control" "EditLabel" . "EditLabels")
    ("Control" "LimitText" . "TextLimit")
    ("Control" "SingleExpanded" . "SingleClickExpand")
    ("Control" "URLAddress" . "Hyperlink")
    ("Form" "TitleBarText" . "TitleBarText"))
  "Old names, as dcl-Control-GetLimitText -> the property.")

(defun set-opendcl-function (name body)
  "Have the function BODY do what the AutoLISP function dcl-NAME does. It takes
the arguments with the TAKE- functions; NO-MORE-ARGUMENTS says that all are taken."
  (setf *opendcl-functions*
        (acons name body
               (remove name *opendcl-functions* :key #'car :test #'string=)))
  name)

(defmacro define-opendcl-function (name &body body)
  "Define the AutoLISP function dcl-NAME: see SET-OPENDCL-FUNCTION."
  `(set-opendcl-function ,name (lambda () ,@body)))

(define-opendcl-function "GetProjects"
  (no-more-arguments)
  (mapcar (lambda (project) (make-autolisp-string (project-key project)))
          (reverse *projects*)))

(define-opendcl-function "Project-Load"
  (let* ((name (take-string))
         (reload (take-optional-flag nil))
         (key (cond ((string-next-p) (text-or-nil (take-string)))
                    (t (take-optional-flag nil) nil))))
    (no-more-arguments)
    (when (string= name "") (argument-error "the name of a file is expected"))
    (let ((project (load-project name reload key)))
      (and project (make-autolisp-string (project-key project))))))

(define-opendcl-function "Project-Unload"
  (let ((project (take-project))
        (force (take-optional-flag nil)))
    (no-more-arguments)
    (true-value (unload-project project force))))

(define-opendcl-function "Form-Show"
  (let ((form (take-form)))
    (if (eq (form-type form) :file-dialog)
        (with-renderer-errors (show-file-dialog form))
        (let ((position (when (integerp (first *arguments*))
                          (list (take-integer) (take-integer)))))
          (no-more-arguments)
          (with-renderer-errors (show-form form position))))))

(define-opendcl-function "Form-Close"
  (let* ((form (take-active-form))
         (status (if (integerp (first *arguments*)) (take-integer) 0)))
    (no-more-arguments)
    (when (form-parent form)
      (argument-error "a tab page cannot be closed by itself"))
    (let ((position (with-renderer-errors (close-form form status))))
      ;; OpenDCL gives a point: reals
      (mapcar (lambda (coordinate) (coerce coordinate 'double-float))
              position))))

(define-opendcl-function "Form-IsActive"
  (cond ((and *arguments* (null (first *arguments*))) nil)
        (t (let ((form (take-form)))
             (no-more-arguments)
             (true-value (form-number form))))))

(define-opendcl-function "Form-GetControls"
  (let ((form (take-form)))
    (no-more-arguments)
    (loop for member in (cons form (form-pages form))
          append (mapcar #'control-handle (rest (form-controls member))))))

(define-opendcl-function "Form-GetUUID"
  (let ((form (take-form)))
    (no-more-arguments)
    (make-autolisp-string (form-id form))))

(define-opendcl-function "Control-GetName"
  (let ((control (take-control)))
    (no-more-arguments)
    (to-autolisp (control-name control))))

(define-opendcl-function "Control-GetControlType"
  (let ((control (take-control)))
    (no-more-arguments)
    (make-autolisp-string (control-class-name control))))

(define-opendcl-function "Control-GetProperties"
  (let ((control (take-control)))
    (no-more-arguments)
    (cons (make-autolisp-string "(Name)")
          (loop for (name) in (append (control-properties control)
                                      (control-events control))
                collect (make-autolisp-string name)))))

(define-opendcl-function "Control-GetProperty"
  (let* ((control (take-control))
         (name (take-string)))
    (no-more-arguments)
    (property-of control name)))

(define-opendcl-function "Control-SetProperty"
  (let ((control (take-control)))
    (need-argument)
    (cond
      ((string-next-p)
       (let ((name (take-string)))
         (need-argument)
         (set-property control name (first *arguments*))
         (pop *arguments*)))
      ((null (first *arguments*)) (pop *arguments*))
      (t (loop while *arguments*
               do (let ((pair (first *arguments*)))
                    (unless (and (consp pair) (consp (cdr pair))
                                 (null (cddr pair))
                                 (typep (first pair) 'autolisp-string))
                      (argument-error "a list of a name and a value is expected"))
                    (set-property control (autolisp-string-value (first pair))
                                  (second pair))
                    (pop *arguments*)))))
    (no-more-arguments)
    (autolisp-true-symbol)))

(defun property-function-names ()
  "The names of the properties, for dcl-Control-GetCaption and the like."
  (loop for name being the hash-values of *opendcl-property-names*
        unless (char= (char name 0) #\()
          collect name))

(defun install-function (name body)
  "Define dcl-NAME, and dcl_NAME with only underscores as old programs call it."
  (let* ((full-name (concatenate 'string "dcl-" name))
         (subr (make-autolisp-subr
                (string-upcase full-name)
                (lambda (&rest arguments)
                  (let ((*function-name* full-name)
                        (*arguments* arguments)
                        (*argument-count* (length arguments)))
                    (funcall body))))))
    (set-autolisp-symbol-function (symbol-named full-name) subr)
    (set-autolisp-symbol-function
     (symbol-named (substitute #\_ #\- full-name)) subr)))

(defun install-property-functions (class name property)
  "Define dcl-CLASS-GetNAME and dcl-CLASS-SetNAME, for PROPERTY."
  (install-function
   (concatenate 'string class "-Get" name)
   (lambda ()
     (let ((control (take-control)))
       (no-more-arguments)
       (property-of control property))))
  (install-function
   (concatenate 'string class "-Set" name)
   (lambda ()
     (let ((control (take-control)))
       (need-argument)
       (set-property control property (first *arguments*))
       (pop *arguments*)
       (no-more-arguments)
       (autolisp-true-symbol)))))

(defun install-opendcl-functions ()
  "Define the dcl-* functions in the current drawing's namespace, and the
variables of the forms of the projects already loaded."
  (loop for (name . body) in *opendcl-functions*
        do (install-function name body))
  (loop for (alias . name) in *opendcl-function-aliases*
        do (install-function alias (cdr (assoc name *opendcl-functions*
                                               :test #'string=))))
  (dolist (property (property-function-names))
    (install-property-functions "Control" property property))
  (loop for (class name . property) in *property-function-aliases*
        do (install-property-functions class name property))
  (dolist (project *projects*)
    (set-form-variables project t))
  (values))

(clautolisp.cador:define-cador-command
 "OPENDCL"
 (lambda (host tokens)
   (declare (ignore host))
   (install-opendcl-functions)
   tokens))
