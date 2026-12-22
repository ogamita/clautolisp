(in-package #:clautolisp.autolisp-opendcl)

;;;; wire.lisp -- what clautolisp and an OpenDCL renderer say to each other.
;;;;
;;;; The messages are s-expressions, one a line, written and read as those of
;;;; DCL (autolisp-dcl/source/sexp-wire.lisp). They are described in
;;;; documentation/wire-protocol.org; the two tables below are the reference.
;;;;
;;;; Unlike DCL, both sides ask questions: clautolisp to close a form
;;;; and for where it was, the renderer for what an event handler returns. A WIRE-CHANNEL is
;;;; one end of the conversation. While it waits for an answer it goes on
;;;; answering the other side, which may need that before it can answer, and
;;;; keeps the other messages for later.

(defparameter *opendcl-protocol-version* 1)

(define-condition opendcl-wire-error (sexp-wire-error)
  ((code :initarg :code :reader opendcl-wire-error-code
         :documentation "A keyword: :bad-message, :closed, :silent or :version; or the
code the other side gave for refusing a request."))
  (:documentation "The conversation with a renderer went wrong.")
  (:report (lambda (condition stream)
             (format stream "OpenDCL renderer: ~A"
                     (sexp-wire-error-message condition)))))

(defun wire-error (code control &rest arguments)
  (error 'opendcl-wire-error
         :code code :message (apply #'format nil control arguments)))

;;; The messages. Each line: the name, the side that sends it (:runtime,
;;; :renderer), the kinds of its arguments.

(defparameter *wire-messages*
  '((:opendcl-hello :renderer :id :keywords)
    (:opendcl-hello :runtime  :id)
    (:project-load  :runtime  :string :project)
    (:project-unload :runtime :string)
    (:picture-set   :runtime  :string :id :value)
    (:form-open     :runtime  :id :string :id :position)
    (:form-show     :runtime  :id)
    (:property-set  :runtime  :id :id :string :value)
    (:draw          :runtime  :id :id :values)
    (:bye           :runtime)
    (:event         :renderer :id :id :string :values)
    (:property-changed :renderer :id :id :string :value)
    (:form-closed   :renderer :id :integer :position)
    (:error         :renderer :string)
    (:reply         :runtime  :id :answer)
    (:reply         :renderer :id :answer)))

(defparameter *wire-requests*
  '((:form-close    :runtime  :id :integer)
    (:call          :runtime  :id :id :string :values)
    (:ask           :runtime  :string :values)
    (:event         :renderer :id :id :string :values)
    (:cell-items    :renderer :id :id :id :id)
    (:pick          :renderer :keyword :values))
  "What follows (:request RID ...), in the same way.")

(defun wire-value-p (object)
  "Whether the wire can carry OBJECT, a value of a property or an argument."
  (typecase object
    ((or null (eql t) string integer float keyword) t)
    (cons (loop for rest = object then (cdr rest)
                while (consp rest)
                always (wire-value-p (car rest))
                finally (return (null rest))))))

(defun argument-of-kind-p (kind object)
  (ecase kind
    (:id (typep object '(integer 0)))
    (:integer (integerp object))
    (:string (stringp object))
    (:keyword (keywordp object))
    (:keywords (and (listp object) (wire-value-p object)
                    (every #'keywordp object)))
    (:value (wire-value-p object))
    (:values (and (listp object) (wire-value-p object)))
    (:position (or (null object)
                   (and (consp object) (wire-value-p object)
                        (= (length object) 2) (every #'integerp object))))
    (:project (and (consp object) (eq (first object) :project)
                   (wire-value-p object)))
    (:answer (and (consp object) (wire-value-p object)
                  (case (first object)
                    (:ok (= (length object) 2))
                    (:error (and (= (length object) 3)
                                 (keywordp (second object))
                                 (stringp (third object)))))))))

(defun check-wire-message (message sender)
  "Return MESSAGE, which SENDER (:runtime or :renderer) sends, when the protocol
has it; signal an OPENDCL-WIRE-ERROR of code :BAD-MESSAGE otherwise."
  (flet ((bad (why)
           (let ((text (let ((*print-length* 8) (*print-level* 3))
                         (prin1-to-string message))))
             (wire-error :bad-message "~A: ~A" why
                         (if (> (length text) 200)
                             (concatenate 'string (subseq text 0 200) "...")
                             text)))))
    (unless (and (consp message) (wire-value-p message))
      (bad "not a message"))
    (multiple-value-bind (table name arguments)
        (if (eq (first message) :request)
            (values *wire-requests* (third message) (cdddr message))
            (values *wire-messages* (first message) (rest message)))
      (when (and (eq table *wire-requests*)
                 (not (typep (second message) '(integer 0))))
        (bad "a request without a number"))
      (let ((entry (find-if (lambda (entry)
                              (and (eq (first entry) name)
                                   (eq (second entry) sender)))
                            table)))
        (cond ((null entry)
               (bad (format nil "the ~(~A~) does not send this" sender)))
              ((not (and (= (length arguments) (length (cddr entry)))
                         (every #'argument-of-kind-p
                                (cddr entry) arguments)))
               (bad (format nil "expected ~(~S~)" (cddr entry)))))))
    message))

;;; Channels

(defstruct (wire-channel (:constructor %make-wire-channel))
  "One end of the conversation."
  input output
  side                                  ; which end: :runtime or :renderer
  answer-function
  change-function
  (next-request 1)
  (waiting '())                         ; requests sent, not answered yet
  (answers (make-hash-table))           ; answers that came before their turn
  (kept '()))                           ; other messages, the last one first

(defun make-wire-channel (input output &key (side :runtime) answer-function
                                             change-function)
  "The end SIDE, :runtime or :renderer, of a conversation that reads from INPUT
and writes to OUTPUT. ANSWER-FUNCTION answers the requests of the other side: it
is called with the name and the arguments of each and returns its value.
CHANGE-FUNCTION is called with the arguments of each :PROPERTY-CHANGED as soon as
it is read: before any message that follows, and also while waiting for an
answer."
  (check-type side (member :runtime :renderer))
  (%make-wire-channel :input input :output output :side side
                      :answer-function answer-function
                      :change-function change-function))

(defun wire-send (channel message)
  "Send MESSAGE, a list, without waiting for anything."
  (check-wire-message message (wire-channel-side channel))
  ;; Whole or not at all: a value that cannot be written leaves no half line.
  (let ((line (with-output-to-string (out) (write-sexp-message message out)))
        (output (wire-channel-output channel)))
    (handler-case (progn (write-string line output)
                         (force-output output))
      (stream-error ()
        (wire-error :closed "it has ended."))))
  (values))

(defun answer-request (channel number name arguments)
  "Answer request NUMBER, always: also when the function that computes the
answer fails, or is left by a non-local exit."
  (let ((answer (list :error :aborted "The answer was given up.")))
    (unwind-protect
         (setf answer
               (handler-case
                   (let ((function (wire-channel-answer-function channel)))
                     (if function
                         (let ((value (apply function name arguments)))
                           (if (wire-value-p value)
                               (list :ok value)
                               (list :error :bad-value
                                     "The answer cannot be sent.")))
                         (list :error :unsupported
                               "Requests are not answered here.")))
                 (error (condition)
                   (list :error :failed
                         (remove #\Nul (princ-to-string condition))))))
      (wire-send channel (list :reply number answer)))))

(defun receive-message (channel)
  "Read one message. Deal with it when it is a request or an answer; otherwise
keep it. Return false at the end of the input."
  (let* ((message (handler-case (read-sexp-message (wire-channel-input channel))
                    (stream-error () :eof)))
         (other (if (eq (wire-channel-side channel) :runtime)
                    :renderer
                    :runtime)))
    (unless (eq message :eof)
      (check-wire-message message other)
      (case (first message)
        (:request
         (answer-request channel (second message) (third message)
                         (cdddr message)))
        (:reply
         (let ((number (second message)))
           (unless (member number (wire-channel-waiting channel))
             (wire-error :bad-message "an answer to request ~D, which is not ~
                                       waiting for one." number))
           (setf (wire-channel-waiting channel)
                 (remove number (wire-channel-waiting channel))
                 (gethash number (wire-channel-answers channel))
                 (third message))))
        (t (if (and (eq (first message) :property-changed)
                    (wire-channel-change-function channel))
               (apply (wire-channel-change-function channel) (rest message))
               (push message (wire-channel-kept channel)))))
      t)))

(defun wire-request (channel name &rest arguments)
  "Send the request NAME with ARGUMENTS and return the value answered.
Signals an OPENDCL-WIRE-ERROR when the other side refuses, with its code, or ends
first, with code :CLOSED."
  (let ((number (wire-channel-next-request channel))
        (answers (wire-channel-answers channel)))
    (check-wire-message (list* :request number name arguments)
                        (wire-channel-side channel))
    (incf (wire-channel-next-request channel))
    (push number (wire-channel-waiting channel))
    (wire-send channel (list* :request number name arguments))
    (loop
      (multiple-value-bind (answer found) (gethash number answers)
        (when found
          (remhash number answers)
          (return (if (eq (first answer) :ok)
                      (second answer)
                      (wire-error (second answer) "~A" (third answer))))))
      (unless (receive-message channel)
        (wire-error :closed "it has ended without answering.")))))

(defun oldest-kept-message (channel)
  "Take the oldest message kept in CHANNEL, or NIL."
  (let ((oldest (first (last (wire-channel-kept channel)))))
    (setf (wire-channel-kept channel) (butlast (wire-channel-kept channel)))
    oldest))

(defun wire-next-message (channel &key (wait t))
  "The next message that is neither a request nor an answer, the oldest kept
first; :EOF when the other side has ended. Requests are answered meanwhile.
Without WAIT, NIL as soon as there is nothing left to read."
  (loop
    (let ((message (oldest-kept-message channel)))
      (when message (return message)))
    ;; asked again each time: what comes may be dealt with in RECEIVE-MESSAGE
    (unless (or wait (wire-message-pending-p channel))
      (return nil))
    (unless (receive-message channel)
      (return :eof))))

(defun wire-message-pending-p (channel)
  "Whether WIRE-NEXT-MESSAGE has something to read without waiting."
  (or (wire-channel-kept channel)
      (let ((input (wire-channel-input channel)))
        ;; the end of the line after the last message is not a message
        (loop for character = (read-char-no-hang input nil :eof)
              while (member character '(#\Newline #\Return #\Space))
              finally (return (when character
                                (unless (eq character :eof)
                                  (unread-char character input))
                                t))))))

(defun wire-greet-renderer (channel &key limit)
  "Begin the conversation, from clautolisp's end. Return what the renderer can
show: a list of types of forms and controls. When it says nothing for LIMIT
seconds, signal an error of code :SILENT; without LIMIT, wait for ever."
  (handler-case
      (wire-send channel (list :opendcl-hello *opendcl-protocol-version*))
    ;; it may have ended already: what it said before, if anything, is read below
    (opendcl-wire-error (condition)
      (unless (eq :closed (opendcl-wire-error-code condition)) (error condition))))
  (when limit
    (loop with end = (+ (get-internal-real-time)
                        (* limit internal-time-units-per-second))
          until (wire-message-pending-p channel)
          do (when (> (get-internal-real-time) end)
               (wire-error :silent "it does not answer; it may know DCL only."))
             (sleep 1/50)))
  (let ((hello (wire-next-message channel)))
    (cond ((eq hello :eof)
           (wire-error :closed "it has ended without a word."))
          ((not (eq (first hello) :opendcl-hello))
           (wire-error :bad-message "it does not speak OpenDCL."))
          ((/= (second hello) *opendcl-protocol-version*)
           (wire-error :version "it speaks version ~D of the protocol, ~
                                 clautolisp version ~D."
                       (second hello) *opendcl-protocol-version*))
          (t (third hello)))))

;;; A project as the wire carries it: no pairs and no octets.

(defparameter *base64-digits*
  "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/")

(defun octets-to-base64 (octets)
  (with-output-to-string (out)
    (loop with end = (length octets)
          for i from 0 below end by 3
          for count = (min 3 (- end i))
          for group = (loop for j below 3
                            sum (if (< j count)
                                    (ash (aref octets (+ i j)) (* 8 (- 2 j)))
                                    0))
          do (dotimes (j 4)
               (write-char (if (<= j count)
                               (char *base64-digits*
                                     (ldb (byte 6 (* 6 (- 3 j))) group))
                               #\=)
                           out)))))

(defun base64-to-octets (text)
  "The octets TEXT stands for; whitespace is ignored."
  (let ((octets (make-array (floor (* 3 (length text)) 4)
                            :element-type 'octet))
        (fill 0) (buffer 0) (bits 0) (padding nil))
    (loop for character across text
          for digit = (position character *base64-digits*)
          do (cond ((member character '(#\Space #\Tab #\Newline #\Return)))
                   ((char= character #\=) (setf padding t))
                   ((or padding (null digit))
                    (wire-error :bad-message "~S is not base 64 there."
                                character))
                   (t (setf buffer (logior (ash (ldb (byte 6 0) buffer) 6)
                                           digit))
                      (incf bits 6)
                      (when (>= bits 8)
                        (decf bits 8)
                        (setf (aref octets fill) (ldb (byte 8 bits) buffer))
                        (incf fill)))))
    (subseq octets 0 fill)))

(defun map-project (tree octets-function pair-function)
  "A copy of TREE, a project, with OCTETS-FUNCTION applied to what is not a list
and PAIR-FUNCTION to each property and event."
  (labels ((walk (node)
             (cond ((atom node) (funcall octets-function node))
                   ((eq (first node) :octets) (funcall octets-function node))
                   ((member (first node) '(:form :control))
                    (cons (first node)
                          (loop for (key value) on (rest node) by #'cddr
                                collect key
                                collect (if (member key '(:properties :events))
                                            (mapcar pair-function value)
                                            (walk value)))))
                   (t (mapcar #'walk node)))))
    (walk tree)))

(defun project-to-wire (project)
  "PROJECT, as READ-OPENDCL-PROJECT gives it, in the form :PROJECT-LOAD sends."
  (map-project project
               (lambda (atom)
                 (if (and (vectorp atom) (not (stringp atom)))
                     (list :octets (octets-to-base64 atom))
                     atom))
               (lambda (pair) (list (car pair) (cdr pair)))))

(defun wire-to-project (form)
  "The project of which FORM is the PROJECT-TO-WIRE."
  (map-project form
               (lambda (node)
                 (if (consp node)
                     (base64-to-octets (second node))
                     node))
               (lambda (item) (cons (first item) (second item)))))
