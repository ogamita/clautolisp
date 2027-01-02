(in-package #:clautolisp.cador)

;;;; The undo subsystem (cador-undo-subsystem.issue).
;;;;
;;;; Each document keeps an undo history, newest entry first. An entry is
;;;; (KIND . SNAPSHOT), SNAPSHOT a COPY-DRAWING of the document's drawing
;;;; taken when the entry was made:
;;;;
;;;;   :COMMAND  before a top-level engine command ran outside a group;
;;;;   :BEGIN    when the outermost group opened (still open);
;;;;   :GROUP    a closed group: its :BEGIN once the outermost group ends;
;;;;   :MARK     UNDO Mark.
;;;;
;;;; U (UNDO 1) puts the drawing back to the newest :COMMAND / :GROUP /
;;;; :BEGIN entry, dropping it and every mark above it; UNDO Back to the
;;;; newest :MARK (everything, when there is none). A restore is
;;;; RESTORE-DRAWING: the drawing object, and the entities, records and cells
;;;; that survive, keep their identity, so enames, selection sets and COM
;;;; wrappers stay valid; an entity created since reads as erased.
;;;;
;;;; Groups -- Document.StartUndoMark / EndUndoMark, UNDO BEgin / End -- do not
;;;; nest: a second Begin ends the open group and opens another, and one End is
;;;; enough (AutoCAD 2022, BricsCAD V25 and V27, both ways:
;;;; probes/sunset/probe-marked-questions-2.lsp and -3.lsp, 2026-12-25). Until
;;;; 2.6.178 they nested here by count. UNDOCTL bit 8 is set while one is open.
;;;; Inside a group no :COMMAND entry is made.
;;;;
;;;; The marks inside a group disappear when it closes, U skips over marks, and
;;;; a LISP expression's changes outside any command or group belong to the step
;;;; before them, as measured there. Not looked at: the handle seed is not
;;;; rolled back, the application's (non-drawing) system variables are not
;;;; restored.

(defparameter *cador-undo-step-limit* 50
  "How many :COMMAND / :GROUP steps a document keeps (each holds a copy of
the drawing); the oldest are forgotten beyond it. Marks and the open group
are always kept.")

(defstruct undo-state
  (drawing nil)            ; the drawing the history belongs to
  (entries '())            ; newest first, (KIND . SNAPSHOT)
  (redos '())              ; what REDO brings back, the next one first: see %NOTE-REDO
  (redo-mark nil)          ; the drawing after the last of them: %REDO-MARK
  (depth 0)                ; 1 while a group is open
  (enabled t)              ; UNDO Control All/One (UNDOCTL bit 1)
  (one nil)                ; UNDO Control One (UNDOCTL bit 2)
  (auto t)                 ; UNDO Auto (UNDOCTL bit 4)
  (other-bits 48))         ; the UNDOCTL bits cador does not model (16, 32)

(defun %stored-undoctl (host)
  (let* ((cell (ignore-errors (cador-sysvar host "UNDOCTL")))
         (value (and cell (sysvar-cell-value cell))))
    (if (integerp value) value 53)))

(defun %fresh-undo-state (host)
  (let ((bits (%stored-undoctl host)))
    (make-undo-state :drawing (cador-active-drawing host)
                     :enabled (logtest bits 1)
                     :one (logtest bits 2)
                     :auto (logtest bits 4)
                     :other-bits (logand bits (lognot 15)))))

(defun %undo-state (host)
  "The current document's UNDO-STATE. A history recorded against another
drawing object (the document's drawing was replaced) is dropped."
  (let* ((session (cador-document-session host))
         (state (doc-session-undo session)))
    (if (and state (eq (undo-state-drawing state) (cador-active-drawing host)))
        state
        (setf (doc-session-undo session) (%fresh-undo-state host)))))

(defun %undo-step-entry-p (entry)
  (member (car entry) '(:command :group :begin)))

(defun %undo-trim (state)
  "Forget the oldest :COMMAND / :GROUP entries beyond the step limit."
  (let ((steps (count-if (lambda (entry) (member (car entry) '(:command :group)))
                         (undo-state-entries state))))
    (when (> steps *cador-undo-step-limit*)
      (let ((excess (- steps *cador-undo-step-limit*)))
        (setf (undo-state-entries state)
              (nreverse
               (remove-if (lambda (entry)
                            (and (plusp excess)
                                 (member (car entry) '(:command :group))
                                 (decf excess)
                                 t))
                          (reverse (undo-state-entries state)))))))))

(defun %undo-push (host state kind)
  (push (cons kind (clautolisp.drawing:copy-drawing (cador-active-drawing host)))
        (undo-state-entries state))
  (%undo-trim state))

(defun %match-block-names (host snapshot)
  "Before the active drawing of HOST goes back to the state of SNAPSHOT: the paper layout that is current has the block
*Paper_Space, so the blocks get the names that they had, and everything stays in its layout."
  (let ((records (cador-table host :block-record)))
    (loop for then being the hash-values of (or (gethash :block-record (drawing-tables snapshot)) (make-hash-table))
          for name = (symbol-table-record-name then)
          for now = (and (%paper-block-name-p name)
                         (loop for record being the hash-values of records
                               when (equalp (symbol-table-record-id record) (symbol-table-record-id then)) return record))
          for other = (and now (symbol-table-record-name now))
          unless (or (null other) (string-equal name other))
            do (%exchange-block-names host other name))))

(defun %undo-restore-to (host state position)
  "Restore the snapshot of entry POSITION and drop it and every newer entry;
an open group among them is closed."
  (let* ((entries (undo-state-entries state))
         (entry (nth position entries)))
    (when (find :begin entries :key #'car :end (1+ position))
      (setf (undo-state-depth state) 0))
    (setf (undo-state-entries state) (nthcdr (1+ position) entries))
    ;; a copy, for REDO keeps the entries
    (%match-block-names host (cdr entry))
    (clautolisp.drawing:restore-drawing (cador-active-drawing host) (clautolisp.drawing:copy-drawing (cdr entry))
                                        :header-variable-p #'drawing-saved-sysvar-p)
    (funcall '%note-refedit host)
    (funcall '%note-block-editor host)
    t))

;;; --- The operations ---------------------------------------------------

(defparameter *cador-non-undoable-commands* '()
  "Names of top-level commands that do NOT make an undo step (besides UNDO / U /
REDO), because they change no drawing geometry -- a pure selection or view
command. A GUI layer registers its own here: cadgui adds CLAL-PICK (noun-first
pick), so a click does not sit on the undo stack and a later U undoes the last
real edit, not the click (deferred-cadgui-undo-selection-noise).")

(defun cador-undo-record-command (host name)
  "Record the undo step of the top-level engine command NAME, about to run.
UNDO and U are not steps; nothing is recorded inside a group or with UNDO
disabled, nor for a command registered in *CADOR-NON-UNDOABLE-COMMANDS*."
  (let ((state (%undo-state host)))
    (when (and (undo-state-enabled state)
               (zerop (undo-state-depth state))
               (not (member name '("UNDO" "U" "REDO") :test #'string-equal))
               (not (member name *cador-non-undoable-commands* :test #'string-equal)))
      (when (undo-state-one state)
        (setf (undo-state-entries state) '()))
      (setf (undo-state-redos state) '())
      (%undo-push host state :command))))

(defun cador-undo-begin (host)
  "Open an undo group (Document.StartUndoMark, UNDO BEgin); one that is open ends there."
  (let ((state (%undo-state host)))
    (when (undo-state-enabled state)
      (cador-undo-end host)
      (%undo-push host state :begin)
      (setf (undo-state-depth state) 1))
    nil))

(defun cador-undo-end (host)
  "Close the undo group (Document.EndUndoMark, UNDO End), which becomes one step. Without an
open group, nothing happens."
  (let ((state (%undo-state host)))
    (when (plusp (undo-state-depth state))
      (when (zerop (decf (undo-state-depth state)))
        (let* ((entries (undo-state-entries state))
               (position (position :begin entries :key #'car)))
          (when position
            (setf (undo-state-entries state)
                  (cons (cons :group (cdr (nth position entries)))
                        (nthcdr (1+ position) entries)))
            (%undo-trim state)))))
    nil))

(defun cador-undo-mark (host)
  "UNDO Mark."
  (let ((state (%undo-state host)))
    (when (undo-state-enabled state)
      (%undo-push host state :mark))
    nil))

(defun cador-undo-marks (host)
  "The number of marks (UNDOMARKS)."
  (count :mark (undo-state-entries (%undo-state host)) :key #'car))

;;; REDO (probes/sunset/probe-more-commands-2.lsp and -3.lsp): on AutoCAD 2022 it takes the whole last
;;; U or UNDO back, and only that one; on BricsCAD V25 and V27 one step after the other, up to all of
;;; them. A command, ENTMAKE or SETVAR of a variable of the drawing after the undo leaves nothing to redo.

(defun %redo-mark (host)
  (let ((values (%header-values (cador-active-drawing host))))
    (maphash (lambda (name value)
               (declare (ignore value))
               (unless (drawing-saved-sysvar-p name) (remhash name values)))
             values)
    (cons clautolisp.drawing:*drawing-modification-count* values)))

(defun %redo-valid-p (host state)
  (and (undo-state-redos state) (equalp (undo-state-redo-mark state) (%redo-mark host))))

(defun %call-noting-redo (host state function)
  "Call FUNCTION, an undo command, which calls the function it gets before each step that it takes back."
  (let ((noted nil) (redos (and (%command-bricscad-p) (%redo-valid-p host state) (undo-state-redos state))))
    (prog1 (funcall function
                    (lambda ()
                      (unless noted (setf (undo-state-redos state) redos))
                      (when (or (not noted) (%command-bricscad-p))
                        (push (list* (undo-state-depth state) (undo-state-entries state)
                                     (clautolisp.drawing:copy-drawing (cador-active-drawing host)))
                              (undo-state-redos state)))
                      (setf noted t)))
      (when noted (setf (undo-state-redo-mark state) (%redo-mark host))))))

(defun cador-redo (host)
  "REDO: bring back what the last U or UNDO took away. NIL when there is nothing."
  (let ((state (%undo-state host)))
    (cond ((%redo-valid-p host state)
           (when (rest (undo-state-redos state))
             (%report-edit-option "REDO after several undone steps" "the last U or UNDO" "one step"))
           (destructuring-bind (depth entries . snapshot) (pop (undo-state-redos state))
             (%match-block-names host snapshot)
             (clautolisp.drawing:restore-drawing (cador-active-drawing host) snapshot
                                                 :header-variable-p #'drawing-saved-sysvar-p)
             (funcall '%note-refedit host)
             (funcall '%note-block-editor host)
             (setf (undo-state-depth state) depth
                   (undo-state-entries state) entries
                   (undo-state-redo-mark state) (%redo-mark host)))
           t)
          (t (setf (undo-state-redos state) '()) nil))))

(defun cador-undo-steps (host &optional (count 1))
  "U / UNDO COUNT: undo the COUNT newest steps. Returns how many were undone."
  (let ((state (%undo-state host)))
    (%call-noting-redo host state (lambda (note) (%undo-steps host state count note)))))

(defun %undo-steps (host state count note)
  (let ((done 0))
    (loop repeat count
          for position = (position-if #'%undo-step-entry-p (undo-state-entries state))
          while position
          do (funcall note)
             (%undo-restore-to host state position)
             (incf done))
    done))

(defun cador-undo-back (host)
  "UNDO Back: undo back to the newest mark, which goes too; with no mark,
everything recorded. Returns :MARK, :EVERYTHING, or NIL with nothing to undo."
  (let* ((state (%undo-state host))
         (entries (undo-state-entries state))
         (position (position :mark entries :key #'car)))
    (when entries
      (%call-noting-redo host state
                         (lambda (note)
                           (funcall note)
                           (%undo-restore-to host state (or position (1- (length entries))))
                           (if position :mark :everything))))))

(defun cador-undo-control (host mode)
  "UNDO Control: MODE :ALL, :NONE or :ONE."
  (let ((state (%undo-state host)))
    (ecase mode
      (:all (setf (undo-state-enabled state) t (undo-state-one state) nil))
      (:one (setf (undo-state-enabled state) t (undo-state-one state) t
                  (undo-state-entries state) '() (undo-state-depth state) 0))
      (:none (setf (undo-state-enabled state) nil (undo-state-one state) nil
                   (undo-state-entries state) '() (undo-state-depth state) 0)))
    nil))

(defun cador-undoctl (host)
  "The live UNDOCTL: 1 enabled, 2 one-step, 4 auto, 8 a group is open, plus the stored bits cador does not model,
which BricsCAD does not have. With Control One, AutoCAD has no 4 (probe-more-commands-4.lsp)."
  (let ((state (%undo-state host)))
    (logior (if (%bricscad-p) 0 (undo-state-other-bits state))
            (if (undo-state-enabled state) 1 0)
            (if (undo-state-one state) 2 0)
            (if (and (undo-state-auto state) (or (not (undo-state-one state)) (%bricscad-p))) 4 0)
            (if (plusp (undo-state-depth state)) 8 0))))

;;; --- The UNDO and U commands ------------------------------------------

(defun %undo-yes-no-token-p (token)
  (and (stringp token)
       (or (string= token "")
           (%command-option-p token "y" "yes" "n" "no"))))

;;; The undo reactor's events, measured 2026-12-23 on AutoCAD 2022, BricsCAD
;;; V25.2 and V27.1 (probe-activex-step1.lsp): between commandWillStart and
;;; commandEnded, BEgin / End / Mark / Back give theirs with (0), a number and
;;; U undoSubcommandNumber with (0 COUNT); Auto gives undoSubcommandAuto with
;;; (4 T) or (4 nil), Control undoSubcommandControl with (4 OPTION), 0 None, 1 One, 2
;;; All (probe-activex-step1b.lsp). AutoCAD gives those of
;;; Document.StartUndoMark and EndUndoMark too, BricsCAD not.

(defun %signal-undo-event (reaction &rest args)
  (apply #'%signal-reaction :undo reaction 0 args))

(defun %signal-undo-option (reaction option)
  (%signal-reaction :undo reaction 4 option))

(defun %cmd-undo (host tokens)
  "UNDO: Enter the number of operations to undo or
[Auto/Control/BEgin/End/Mark/Back] <1>."
  (let ((token (first tokens)))
    (cond
      ;; No count typed yet: emit the "<1>" prompt and wait for the next call.
      ((null tokens) tokens)
      ;; RETURN at the prompt, or the input ended right after UNDO (a GUI command
      ;; line sends UNDO then end-of-input, with no second RETURN to spare): take
      ;; the advertised default <1> and undo one step, rather than end having
      ;; undone nothing (deferred-cadgui-undo-typed-undo-default: pjb's "_UNDO
      ;; does nothing" on thalassa -- UNDO ignored its own <1> on end-of-input).
      ((or (equal token "") (%note-input-end token))
       (%signal-undo-event :vlr-undosubcommandnumber 1)
       (cador-undo-steps host 1)
       (rest tokens))
      ((or (realp token) (%command-token-number token))
       (let ((count (round (if (realp token) token (%command-token-number token)))))
         (cond ((plusp count)
                (%signal-undo-event :vlr-undosubcommandnumber count)
                (cador-undo-steps host count)
                (rest tokens))
               ;; asked again
               (t (%note-refused-input "~A, the number of steps of UNDO" token)
                  (%cmd-undo host (rest tokens))))))
      ((%command-option-p token "be" "begin")
       (%signal-undo-event :vlr-undosubcommandbegin)
       (cador-undo-begin host) (rest tokens))
      ((%command-option-p token "e" "end")
       (%signal-undo-event :vlr-undosubcommandend)
       (cador-undo-end host) (rest tokens))
      ((%command-option-p token "m" "mark")
       (%signal-undo-event :vlr-undosubcommandmark)
       (cador-undo-mark host) (rest tokens))
      ((%command-option-p token "b" "back")
       (let ((rest (rest tokens)))
         (if (plusp (cador-undo-marks host))
             (progn (%signal-undo-event :vlr-undosubcommandback)
                    (cador-undo-back host)
                    rest)
             ;; "This will undo everything. OK? <Y>"
             (let ((answer (and (%undo-yes-no-token-p (first rest)) (pop rest))))
               (unless (and answer (%command-option-p answer "n" "no"))
                 (%signal-undo-event :vlr-undosubcommandback)
                 (cador-undo-back host))
               rest))))
      ((%command-option-p token "a" "auto")
       (let ((rest (rest tokens))
             (state (%undo-state host)))
         (cond ((%command-option-p (first rest) "on")
                (%signal-undo-option :vlr-undosubcommandauto (clautolisp.autolisp-runtime:autolisp-true-symbol))
                (setf (undo-state-auto state) t) (rest rest))
               ((%command-option-p (first rest) "off")
                (%signal-undo-option :vlr-undosubcommandauto nil)
                (setf (undo-state-auto state) nil) (rest rest))
               (t (when (equal (first rest) "") (pop rest)) rest))))
      ((%command-option-p token "c" "control")
       (let ((rest (rest tokens)))
         (cond ((%command-option-p (first rest) "a" "all")
                (%signal-undo-option :vlr-undosubcommandcontrol 2)
                (cador-undo-control host :all) (rest rest))
               ((%command-option-p (first rest) "n" "none")
                (%signal-undo-option :vlr-undosubcommandcontrol 0)
                (cador-undo-control host :none) (rest rest))
               ((%command-option-p (first rest) "o" "one")
                (%signal-undo-option :vlr-undosubcommandcontrol 1)
                (cador-undo-control host :one) (rest rest))
               (t (when (equal (first rest) "") (pop rest)) rest))))
      (t (error "invalid option ~S" token)))))

(defun %cmd-u (host tokens)
  "U: undo the last step."
  (%signal-undo-event :vlr-undosubcommandnumber 1)
  (cador-undo-steps host 1)
  tokens)

(define-cador-command "UNDO" '%cmd-undo)
(define-cador-command "U" '%cmd-u)

(defun %cmd-redo (host tokens)
  (cador-redo host)
  tokens)

(define-cador-command "REDO" '%cmd-redo)
