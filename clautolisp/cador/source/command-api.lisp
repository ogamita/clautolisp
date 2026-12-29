(in-package #:clautolisp.cador)

;;;; Command-dispatch HAL methods on cador
;;;; (deferred-command-special-form issue).
;;;;
;;;; cador's semantics of an AutoLISP (command ...) call:
;;;;
;;;;   * the normalized token-string list the runtime routed here is
;;;;     recorded on the host's COMMAND-LOG (newest first, matching
;;;;     the DISPLAY-LOG convention),
;;;;   * a human-readable one-line echo is written to PROMPT-OUTPUT,
;;;;     so an interactive REPL shows that the command was "typed",
;;;;   * and — since the SCHMS corpus DRAWS through the command
;;;;     channel (its block factories run ._LINE / ._TEXT / ._DONUT /
;;;;     ._SOLID and then clone entlast..entnext into a block pair) —
;;;;     a small COMMAND ENGINE executes the model-only drawing and
;;;;     editing commands the corpus uses: LINE, CIRCLE, TEXT, DONUT,
;;;;     SOLID, ERASE, MOVE, COPY (see %EXECUTE-COMMAND-TOKENS
;;;;     below). Anything else stays record-only, and malformed input
;;;;     degrades to record-only — the engine never signals.
;;;;
;;;; The call returns nil — the documented COMMAND return-value rule.
;;;; Tests and the CLAL-COMMAND-LOG extension read the log back
;;;; oldest-first through HOST-COMMAND-LOG.

(defun render-command-token (token)
  "Echo spelling for TOKEN: the RETURN token \"\" prints as <RETURN>,
the PAUSE token \"\\\\\" as <PAUSE>, a non-string token (a live
selection set) as its printed form, anything else verbatim."
  (cond
    ((not (stringp token)) (princ-to-string token))
    ((string= token "")   "<RETURN>")
    ((string= token "\\") "<PAUSE>")
    (t token)))

(defvar *command-text* '()
  "The lines that the command that runs writes, the last one first. They are written when it has ended: a command given
over several calls is run again from its start each time.")

(defun %say (control &rest arguments)
  "A line of the text of the command that runs."
  (push (apply #'format nil control arguments) *command-text*))

(defun %write-command-text (host)
  (let ((lines (reverse (shiftf *command-text* '()))))
    (when lines
      (cador-console-write host (cador-prompt-output host) (format nil "~{~A~%~}" lines) :fresh-line t))))

(defun %cador-cmdecho-on-p (host)
  "True unless CMDECHO is 0. CMDECHO governs whether (command ...) echoes
the command line to the prompt output — its documented coupling (spec
§CMDECHO, whose Read/Written-By list names the command engine). An
absent or non-integer cell is treated as ON (the vendor default of 1),
so a host that never sets CMDECHO keeps echoing. system-variables.issue
'Coupling'."
  (let ((cell (ignore-errors (cador-sysvar host "CMDECHO"))))
    (or (null cell)
        (not (eql (sysvar-cell-value cell) 0)))))

(defmethod host-command ((host cador) arguments)
  ;; NB (slice 3f): host-command never reads cador-prompt-stream -- every %cmd-*
  ;; consumes only its token arguments and degrades to record-only on missing
  ;; data, so no "prompting host-command" park point exists yet. D1 §13.5 lists
  ;; it as a FUTURE park point; when a command is made to prompt for missing
  ;; input it must route through read-prompt-line / %cador-maybe-park-read, so
  ;; the parking seam is already in place and no work is owed here now.
  (push arguments (cador-command-log host))
  ;; The command log is always recorded (so CLAL-COMMAND-LOG and tests
  ;; can see what was "typed"); only the human-readable echo obeys
  ;; CMDECHO, matching AutoCAD where CMDECHO=0 silences the prompt echo
  ;; without disabling the command itself.
  (let ((sink (cador-prompt-output host)))
    (when (%cador-cmdecho-on-p host)
      (cador-console-write
       host sink
       (if arguments
           (format nil "Command:~{ ~A~}~%"
                   (mapcar #'render-command-token arguments))
           ;; (command) with no arguments — the vendor-documented
           ;; "cancel the current command" call.
           (format nil "Command: *Cancel*~%"))
       :fresh-line t)))
  (%execute-command-tokens host arguments)
  nil)

;;; --- The drawing-command engine ----------------------------------
;;;
;;; Executes the model-only drawing commands the SCHMS corpus routes
;;; through (command ...): LINE, CIRCLE, TEXT (with the _Justify
;;; option), DONUT and SOLID. Entities land in model space on the
;;; current layer, through the same %HOST-ADD-ENTITY path as entmake,
;;; so entlast / entnext / reactors see them. Unknown commands and
;;; malformed input degrade to record-only — never a signal.

;;; --- A command over several calls of COMMAND ------------------------------
;;;
;;; (command "_.PLINE") (foreach p points (command p)) (command "")
;;;
;;; The command functions take the tokens of one call. After the last one they find +INPUT-END+:
;;; one that looks at it wanted more, and the command stays open (CMDACTIVE 1). It has done what
;;; it can with the input so far, as it always did for a call that ends early. When the next call
;;; goes on, the drawing is put back as it was before the command, which runs again with the input
;;; of all the calls. (COMMAND) and a command name after a dot end it.
;;;
;;; For the program it is one command: what is made again has the handles and the names it had,
;;; what the program changed between the calls (DRAWING-CHANGES) is made again too, the reactors
;;; hear of each thing once, and U takes everything back since the command began
;;; (probes/sunset/probe-command-over-calls-2.lsp).

(defconstant +input-end+ :input-end)

(defvar *command-run* nil "The COMMAND-RUN of the running top-level command.")
(defvar *options-taken* '() "The tokens the running command took as an option, a name or a text.")
(defvar *continued-tokens* nil "The tokens that go on with an open command, while it runs again.")
(defvar *run-again* nil "The COMMAND-RUN of the open command that is about to run again.")
(defvar *settle-own* '() "What %NOTE-PROGRAM-CHANGES gave, for the command that runs again.")
(defvar *made-again* '() "The entities that a command made again: the reactors know them.")

(defstruct (command-run (:conc-name run-))
  name
  tokens                ; from its name on, without the mark of the end
  drawing
  (snapshot nil)        ; the drawing before it: a COPY-DRAWING
  (undo-entry nil)      ; or the entry of the undo history that holds it
  (count 0)             ; *DRAWING-MODIFICATION-COUNT* when it started
  (mark nil)            ; the drawing when it ended: a DRAWING-MARK
  (handles '())         ; the handles it gave, in order: (INTEGER . ENTITY-P)
  (objects '())         ; the entities it made: (INTEGER . ENTITY-HANDLE)
  (changes '())         ; the changes of the program since it started
  (variables '())       ; the names of the variables that the program set since
  (again-p nil)         ; whether it ran before
  (header nil)          ; the variables of the drawing when it ended
  (last-point nil)      ; LASTPOINT, LASTANGLE and CADOR-LAST-POINTS before it, then what it left
  (left-point nil)
  (previous-ucss '())
  (previous-selection '())
  (layer-states '())
  (version nil)         ; what INITCOMMANDVERSION said for it
  (on-sheet nil)        ; whether the sheet was current when it began, for *COMMANDS-THROUGH-VIEWPORTS*
  (viewports '())       ; (INDEX . HANDLE): the viewport that was current when the tokens from INDEX on came, the last first
  (wants-more nil)
  (wants-line nil))     ; a text, with its spaces

(defun %note-input-end (token)
  "Whether TOKEN is the end of the input; the command wants more then."
  (when (eq token +input-end+)
    (let ((run *command-run*))
      (when run
        ;; without an undo step, there is still time to copy a drawing that did not change
        (when (and (not (run-snapshot run)) (not (run-undo-entry run))
                   (null *pending-modified-entities*)
                   (eql (run-count run) clautolisp.drawing:*drawing-modification-count*))
          (setf (run-snapshot run) (clautolisp.drawing:copy-drawing (run-drawing run))))
        (setf (run-wants-more run) t)))
    t))

(defun %rest-after-command (rest)
  "REST, what a command left of its tokens, without the mark of the end. One that took the mark
wanted more input."
  (when (and *command-run* (not (member +input-end+ rest)) (not (run-wants-more *command-run*)))
    (%note-input-end +input-end+))
  (remove +input-end+ rest))

(defun %text-token (token)
  "TOKEN when it is a string, which the command takes as a name or a text even when a command has
that name; NIL otherwise."
  (when (and (not (%note-input-end token)) (stringp token))
    (push token *options-taken*)
    token))

(defun %line-token (token)
  "%TEXT-TOKEN at a prompt that takes a whole line."
  (when (and (eq token +input-end+) *command-run*) (setf (run-wants-line *command-run*) t))
  (%text-token token))

(defparameter *commands-of-one-call*
  '("NEW" "CLOSEALL" "LOAD" "MENULOAD" "CUILOAD" "U" "REDO" "MREDO")
  "The commands that are never open: running them again is no way to go on.")

;;; A script answers these from one viewport of a sheet and then from another (command-align-space.lisp).
(defparameter *commands-through-viewports* '("ALIGNSPACE" "MVSETUP") "The commands whose answers depend on the viewport that is current then.")

(defun %viewport-now (host)
  "The handle of the current viewport of the sheet, or in the sheet of the one that was the last to be current; NIL in the model."
  (when (eql 0 (cador-tilemode host))
    (let ((viewport (funcall '%last-viewport host))) (and viewport (entity-handle-id viewport)))))

(defun %back-where-it-began (host run)
  "RUN, a command that is cancelled, leaves the viewport in which it waits for a point."
  (when (and (run-viewports run) (eql 0 (cador-tilemode host)))
    (let* ((handle (cdr (first (last (run-viewports run))))) (viewport (and handle (cador-find-entity-by-handle host handle))))
      (cond ((run-on-sheet run) (funcall '%go-to-sheet host))
            (viewport (funcall '%make-viewport-current host viewport))))))

(defun %only-another-place-p (change mark)
  "Whether CHANGE is that a viewport became current, or no longer is."
  (and (eq :entity (clautolisp.drawing:change-what change))
       (let ((data (first (clautolisp.drawing:change-value change))) (before (clautolisp.drawing:marked-entity-data mark (clautolisp.drawing:change-key change))))
         (flet ((without (groups) (remove 68 groups :key #'car)))
           (and before (equalp "VIEWPORT" (%data-type-string data)) (equalp (without data) (without before)))))))

(defun %header-values (drawing)
  (let ((values (make-hash-table :test #'equalp)))
    (maphash (lambda (name cell) (setf (gethash name values) (sysvar-cell-value cell)))
             (clautolisp.drawing:drawing-header-variables drawing))
    values))

(defun %run-stays-open-p (host run)
  "Whether RUN, which just ended, wants more and can be run again."
  (and run (run-wants-more run) (run-base run) (eq (run-drawing run) (cador-active-drawing host))))

(defun %close-run (host run)
  "Keep the RUN that just ended as the open command, when it wants more and can be run again."
  (when (%run-stays-open-p host run)
    (setf (run-mark run) (clautolisp.drawing:mark-drawing (run-drawing run))
          (run-header run) (%header-values (run-drawing run))
          (run-left-point run) (%last-point-state host)
          (cador-open-command host) run)))

(defun run-base (run)
  "The drawing before RUN."
  (or (run-snapshot run) (cdr (run-undo-entry run))))

(defun %run-can-go-on-p (host run)
  "Whether the open command can run again: not after an undo, or in another drawing."
  (and (eq (run-drawing run) (cador-active-drawing host))
       (or (run-snapshot run)
           (eq (run-undo-entry run) (first (funcall 'undo-state-entries (funcall '%undo-state host)))))))

(defun %note-program-changes (run)
  "Add to RUN, the open command, what the program changed since its last call. (KEY DATA DELETED-P) of each of the
entities that the command itself made, as they are now."
  (let* ((drawing (run-drawing run)) (mark (run-mark run)) (before (clautolisp.drawing:drawing-entities (run-base run)))
         (own '()))
    (maphash (lambda (name cell)
               (when (and (run-header run) (drawing-saved-sysvar-p name)
                          (not (equalp (sysvar-cell-value cell) (gethash name (run-header run)))))
                 (pushnew name (run-variables run) :test #'string-equal)))
             (clautolisp.drawing:drawing-header-variables drawing))
    (when mark
      (flet ((own-p (key)
               (and (nth-value 2 (clautolisp.drawing:marked-entity-data mark key))
                    (not (nth-value 1 (gethash key before)))
                    (notany (lambda (change) (and (eq :entity (clautolisp.drawing:change-what change))
                                                  (equal key (clautolisp.drawing:change-key change))))
                            (run-changes run)))))
        (loop for (integer . entity-p) in (run-handles run)
              for key = (and entity-p (clautolisp.drawing:handle->string integer))
              for entity = (and key (own-p key) (gethash key (clautolisp.drawing:drawing-entities drawing)))
              when entity
                do (push (list key (entity-handle-data entity) (entity-handle-deleted-p entity)) own))
        (setf (run-changes run)
              (append (run-changes run)
                      (remove-if (lambda (change) (or (and (eq :entity (clautolisp.drawing:change-what change))
                                                           (own-p (clautolisp.drawing:change-key change)))
                                                      (and (run-viewports run) (%only-another-place-p change mark))))
                                 (clautolisp.drawing:drawing-changes drawing mark))))))
    (nreverse own)))

(defun %take-run-back (host run)
  "Put the drawing back as it was before RUN; what the program changed and set since stays."
  (flet ((restored-p (name)
           (and (drawing-saved-sysvar-p name)
                (not (member name (run-variables run) :test #'string-equal)))))
    (funcall '%match-block-names host (run-base run))
    (clautolisp.drawing:restore-drawing (run-drawing run) (clautolisp.drawing:copy-drawing (run-base run))
                                        :header-variable-p #'restored-p)
    (dolist (change (run-changes run))
      (clautolisp.drawing:make-change-again (run-drawing run) change)))
  (%put-last-point-state host (run-last-point run))
  (setf (gethash host *ucs-previous-stacks*) (run-previous-ucss run)
        (cador-previous-selection host) (run-previous-selection run)
        (cador-layer-states host) (run-layer-states run)))

(defun %put-last-point-state (host state)
  (destructuring-bind (point angle kept) state
    (host-set-derived-sysvar host "LASTPOINT" point)
    (host-set-derived-sysvar host "LASTANGLE" angle)
    (setf (cador-last-points host) (copy-list kept))))

(defun %last-point-state (host)
  (list (copy-list (%sysvar-value host "LASTPOINT" '(0 0 0))) (%sysvar-value host "LASTANGLE" 0)
        (copy-list (cador-last-points host))))

(defun %same-thing-again-p (mark key dxf)
  "Whether the entity of the groups DXF is the one that had the handle KEY when MARK was made. A curve can be longer."
  (let ((data (clautolisp.drawing:marked-entity-data mark key)))
    (flet ((places (data) (loop for pair in data when (member (car pair) '(10 11)) collect (cdr pair))))
      (and data
           (equalp (%data-type-string data) (%data-type-string dxf))
           (or (member (%data-type-string dxf) '("LINE" "POINT" "INSERT" "TEXT" "CIRCLE") :test-not #'equalp)
               (equalp (places data) (places dxf)))))))

(defun %handles-again (run)
  "The *HANDLE-SOURCE* for RUN, which runs again: the handles it gave before, as long as it makes the same things.
An entity it made keeps its ENTITY-HANDLE."
  (let ((handles (run-handles run)) (mark (run-mark run)) (objects (run-objects run)))
    (lambda (dxf)
      (loop while (and handles (if dxf (not (cdr (first handles))) nil)) do (pop handles))
      (let ((next (first handles)))
        (cond ((null next) nil)
              ((eq :reserved (cdr next)) (car (pop handles)))
              ((not (eq (and dxf t) (and (cdr next) t))) nil)
              ((null dxf) (car (pop handles)))
              ((and mark (%same-thing-again-p mark (clautolisp.drawing:handle->string (car next)) dxf))
               (pop handles)
               (let ((object (cdr (assoc (car next) objects))))
                 (when object (push object *made-again*))
                 (values (car next) object)))
              (t (setf handles '()) nil))))))

(defun %settle-own-entities (run own)
  "Give the entities that RUN made again the properties, and what the program changed of them: OWN, of
%NOTE-PROGRAM-CHANGES."
  (let ((drawing (run-drawing run)) (codes (cons 8 (symbol-value '*property-codes*))))
    (flet ((plain (data) (remove-if (lambda (pair) (member (car pair) codes)) data))
           (properties (data) (remove-if-not (lambda (pair) (member (car pair) codes)) data)))
      (loop for (key data deleted-p) in own
            for entity = (gethash key (clautolisp.drawing:drawing-entities drawing))
            for before = (clautolisp.drawing:marked-entity-data (run-mark run) key)
            when (and entity (member entity *made-again*))
              do (let ((now (entity-handle-data entity)))
                   (setf (entity-handle-data entity)
                         (if (equalp (plain now) (plain before))
                             data
                             (let ((at (or (position-if (lambda (pair) (member (car pair) codes)) now) 1)))
                               (append (plain (subseq now 0 at)) (properties data) (plain (nthcdr at now))))))
                   (when (and deleted-p (not (nth-value 1 (clautolisp.drawing:marked-entity-data (run-mark run) key))))
                     (setf (entity-handle-deleted-p entity) t)))))
    (when (loop for change in (run-changes run)
                thereis (and (eq :entity (clautolisp.drawing:change-what change))
                             (not (nth-value 1 (gethash (clautolisp.drawing:change-key change)
                                                        (clautolisp.drawing:drawing-entities (run-base run)))))))
      (clautolisp.drawing:order-new-entities drawing (run-base run)))))

(defun %note-made (run log)
  "Keep in RUN the handles of LOG, a *HANDLE-LOG*, and the entities that have them."
  (let ((entities (clautolisp.drawing:drawing-entities (run-drawing run))))
    (setf (run-handles run) (reverse (cdr log))
          (run-objects run)
          (loop for (integer . entity-p) in (run-handles run)
                for entity = (and entity-p (gethash (clautolisp.drawing:handle->string integer) entities))
                when entity collect (cons integer entity)))))

(defun %settle-polyline (host run)
  "What the products do with the polyline of PLINE while the command is open. On AutoCAD it is there from its first
point on; on BricsCAD the last call makes another one in its place."
  (when (string-equal "PLINE" (run-name run))
    (let* ((drawing (run-drawing run)) (stays (%run-stays-open-p host run))
           ;; the command can make other objects after it, for a variable that the drawing keeps
           (key (loop for (integer . entity-p) in (cdr clautolisp.drawing:*handle-log*)
                      for name = (and entity-p (clautolisp.drawing:handle->string integer))
                      for entity = (and name (gethash name (clautolisp.drawing:drawing-entities drawing)))
                      when (and entity (member (%data-type-string (entity-handle-data entity))
                                               '("LWPOLYLINE" "POLYLINE") :test #'equal))
                        return name))
           (old (and key (gethash key (clautolisp.drawing:drawing-entities drawing)))))
      (cond ((and stays (null key) (not (%bricscad-p)))
             (push (cons (clautolisp.drawing:allocate-handle drawing) :reserved)
                   (cdr clautolisp.drawing:*handle-log*)))
            ((and old (run-again-p run) (not stays) (member old *made-again*))
             (when (intersection '("CLAYER" "CECOLOR" "CELTYPE" "CELTSCALE" "CELWEIGHT" "CETRANSPARENCY" "THICKNESS")
                                 (run-variables run) :test #'string-equal)
               (clautolisp.autolisp-runtime:report-vendor-divergence
                "open-command" "COMMAND" "a current property that is set while PLINE is open"
                "the polyline keeps the former one" "the polyline gets the new one"))
             (when (%bricscad-p)
               ;; The reactors can still read the old one, as on V25 and V27.
               (%signal-entity-changed old :erased)
               (setf (entity-handle-deleted-p old) t)
               (let ((new (let ((clautolisp.drawing:*handle-source* nil))
                            (clautolisp.drawing:add-entity drawing (entity-handle-data old)
                                                           :block (entity-handle-block old)))))
                 (remhash key (clautolisp.drawing:drawing-entities drawing))
                 (setf (clautolisp.drawing:drawing-creation-order drawing)
                       (remove key (clautolisp.drawing:drawing-creation-order drawing) :test #'equal))
                 (%signal-entity-appended new))))))))

(defun %leave-open-command (host event)
  "The open command, if there is one, ends, and the reactors hear of the EVENT."
  (let ((run (shiftf (cador-open-command host) nil)))
    (when run
      (%back-where-it-began host run)
      (%signal-command-event event (run-name run)))
    run))

(defvar *command-version* nil "What INITCOMMANDVERSION said for the running command.")

(defvar *next-command-version* nil "What INITCOMMANDVERSION said for the next command.")

(defmethod host-initcommandversion ((host cador) version)
  (setf *next-command-version* (cond ((null version) 2) ((< version 2) 1) (t 2)))
  t)

(defun %version-for (run)
  "The version that INITCOMMANDVERSION said for the command that starts, or goes on with RUN."
  (if (and run (run-again-p run))
      (run-version run)
      (let ((version (shiftf *next-command-version* nil)))
        (when run (setf (run-version run) version))
        version)))

(defun %start-run (host name tokens lisp)
  "Record the undo step of the top-level command NAME (undo.lisp). Its COMMAND-RUN, or NIL when it
cannot stay open."
  (when *run-again*
    (let ((run (copy-command-run (shiftf *run-again* nil))))
      (setf (run-tokens run) tokens (run-wants-more run) nil (run-wants-line run) nil (run-again-p run) t
            (run-count run) clautolisp.drawing:*drawing-modification-count*)
      (return-from %start-run run)))
  ;; the dictionary of names is not to be made by the command: what the program puts in it meanwhile would be lost
  (unless (or lisp (member name *commands-of-one-call* :test #'string-equal)
              clautolisp.autolisp-runtime:*command-synchronous-p*)
    (funcall '%ensure-root-dictionary host))
  (let ((before (first (funcall 'undo-state-entries (funcall '%undo-state host)))))
    (funcall 'cador-undo-record-command host name)
    (unless (or lisp (member name *commands-of-one-call* :test #'string-equal)
                clautolisp.autolisp-runtime:*command-synchronous-p*)
      (let ((entry (first (funcall 'undo-state-entries (funcall '%undo-state host)))))
        (make-command-run :name name :tokens tokens :drawing (cador-active-drawing host)
                          :undo-entry (and (not (eq entry before)) entry)
                          :last-point (%last-point-state host)
                          :viewports (and (member name *commands-through-viewports* :test #'string-equal) (list (cons 0 (%viewport-now host))))
                          :on-sheet (not (funcall '%in-model-space-p host))
                          :count clautolisp.drawing:*drawing-modification-count*
                          :previous-ucss (gethash host *ucs-previous-stacks*)
                          :previous-selection (cador-previous-selection host)
                          :layer-states (cador-layer-states host))))))

(defun %command-alias-p (host name)
  (and (assoc name (ignore-errors (host-command-aliases host)) :test #'string-equal) t))

(defun %known-command-token-p (host token)
  "Whether TOKEN is the name of a command. A keyboard alias is not: C, T or LA answer the open command."
  (let ((name (and (stringp token) (%command-name token))))
    (and name
         ;; .x of a point is no command X
         (not (funcall '%coordinate-filter token))
         ;; nor _none the command NONE of BricsCAD, but an object snap
         (not (funcall '%snap-word token "LINE"))
         (or (find #\. token)
             (%command-handler host name)
             (not (%command-alias-p host name)))
         (%command-handler host (%resolve-command-name host name))
         t)))

(defun %go-on-with-command (host run new)
  "Run the open command RUN again with the tokens NEW after its own. When it takes none of them,
they are a command of their own when they start with one, and so when it only has no such option;
otherwise the first of them is refused, and it stays open."
  (let ((old (run-tokens run)) (own (%note-program-changes run))
        ;; LASTPOINT when the program set it since: for the next command
        (given (let ((state (%last-point-state host)))
                 (and (not (equal state (run-left-point run))) state))))
    (when (run-viewports run) (push (cons (length old) (%viewport-now host)) (run-viewports run)))
    (labels ((run-again (tokens)
               (%take-run-back host run)
               (let ((*run-again* run) (*made-again* '()) (*settle-own* own)
                     (clautolisp.drawing:*handle-source* (%handles-again run)))
                 (%execute-token-list host tokens))))
      (when (catch 'not-continued
              (let ((*continued-tokens* new)) (run-again (append old new)))
              nil)
        (run-again old)
        (when given (%put-last-point-state host given))
        (cond ((or (equal (first new) "") (%known-command-token-p host (first new)))
               (%leave-open-command host (if (equal (first new) "") :vlr-commandended :vlr-commandcancelled))
               (%execute-token-list host new))
              ;; what it refuses changes nothing
              ((rest new) (%execute-command-tokens host (rest new))))))))

(defun %split-string-on (character string)
  (loop with start = 0
        for pos = (position character string :start start)
        collect (subseq string start (or pos (length string)))
        while pos
        do (setf start (1+ pos))))

(defun %numeric-token-p (token)
  (and (stringp token)
       (plusp (length token))
       (every (lambda (c) (find c "0123456789.+-eE")) token)
       (some #'digit-char-p token)))

(defun %command-token-number (token)
  "The double-float value of a numeric command TOKEN, or NIL."
  (%note-input-end token)
  (when (%numeric-token-p token)
    (let ((value (ignore-errors
                   (let ((*read-eval* nil) (*read-default-float-format* 'double-float))
                     (with-input-from-string (stream token)
                       (read stream))))))
      (and (realp value) (coerce value 'double-float)))))

;;; The points of a command (command-ucs.lisp binds these around it). They are given in the UCS
;;; *COMMAND-UCS* (ORIGIN X Y), NIL for the world; the entities of a command that draws are
;;; carried to the world when they are made, the points of another one when they are read.

(defvar *command-ucs* nil "(ORIGIN X Y) of the current UCS, NIL for the world.")
(defvar *laid-down* nil "(ORIGIN X Y) in the world of the frame in whose coordinates the objects are now; NIL: the world. See command-planes.lisp.")
(defvar *cutting-way* nil "Where TRIM and EXTEND look for meetings, when not by PROJMODE: how far the way of the projection goes in X and Y for each
unit of height, (X Y).")
(defvar *command-draws* nil "Whether the command makes its entities in the UCS.")
(defvar *command-elevation* 0.0d0 "The Z of a point given without one.")
(defvar *command-points* nil "A hash table, token -> its point: @ is read once.")
(defvar *command-last-point* nil "The last point read, from which @ goes.")
(defvar *command-first-point* nil "The first point read.")
(defvar *command-host* nil "The host of the command.")
(defvar *command-start-point* nil "LASTPOINT when the command started, from which its first @ goes.")
(defvar *command-later-points* nil "Whether it read more than one.")
(defvar *command-point-differs* nil "What made *COMMAND-LAST-POINT* another one than on the other product.")
(defvar *command-point-before* nil "The one read before the last one.")
(defvar *command-keeps-point* nil "@ goes from the first point (:FIRST), or when no option came before it (:START).")
(defvar *command-first-options* '() "*OPTIONS-TAKEN* when the command started.")
(defvar *command-drawn* nil "The last entity the command made, in the UCS.")
(defvar *command-takes-current-properties* nil)
(defvar *command-angles* '(0 . 1) "ANGBASE, and 1 or -1 by ANGDIR: the angle of distance<angle.")
(defvar *command-polyline* nil "The groups of the POLYLINE whose VERTEXes come next.")

(defun %token-coordinates (token)
  "(values POINT KIND) of the TOKEN x,y[,z] or distance<angle, after a * (KIND :WORLD) or an @
(KIND :RELATIVE); NIL for another one."
  (let* ((mark (and (plusp (length token)) (find (char token 0) "*@")))
         (text (if mark (subseq token 1) token)))
    (flet ((numbers (separator)
             (let ((numbers (mapcar #'%command-token-number (%split-string-on separator text))))
               (and (every #'identity numbers) numbers))))
      (let ((point (cond ((find #\, text)
                          (let ((numbers (numbers #\,)))
                            (and (<= 2 (length numbers) 3) numbers)))
                         ((find #\< text)
                          (let ((numbers (numbers #\<)))
                            (when (= 2 (length numbers))
                              (let ((angle (+ (car *command-angles*)
                                              (* (cdr *command-angles*) (second numbers) (/ pi 180)))))
                                (list (* (first numbers) (cos angle))
                                      (* (first numbers) (sin angle)))))))
                         ((and (eql mark #\@) (string= text "")) (list 0.0d0 0.0d0)))))
        (when point
          (values point (case mark (#\* :world) (#\@ :relative))))))))

(defun %command-token-point (token)
  "The 3D doubles list of a command TOKEN that is a point, or NIL. In the UCS for a command that
draws, in the world for another one."
  (%note-input-end token)
  (when (stringp token)
    (or (and *command-points* (copy-list (gethash token *command-points*)))
        (multiple-value-bind (given kind) (%token-coordinates token)
          (when given
            (when (and (eq kind :relative) *command-start-point* (eq *command-start-point* *command-last-point*))
              (%report-last-point *command-host* "COMMAND"))
            (let* ((x (first given)) (y (second given)) (z (third given))
                   (point (if (eq kind :relative)
                              (%v+ (or *command-last-point* (list 0.0d0 0.0d0 0.0d0))
                                   (list x y (or z 0.0d0)))
                              (list x y (or z (if (eq kind :world) 0.0d0 *command-elevation*))))))
              (when *command-ucs*
                (cond ((eq kind :world)
                       (when *command-draws*
                         (setf point (%move-point (funcall '%frame-inverse *command-ucs*) point))))
                      ((or *command-draws* (eq kind :relative)))
                      (t (setf point (%move-point (funcall '%frame-motion *command-ucs*) point))))
                (when (and (eq kind :relative) (not *command-draws*))
                  ;; the last point is in the world, the way from it in the UCS
                  (setf point (%v+ (or *command-last-point* (list 0.0d0 0.0d0 0.0d0))
                                   (%command-direction (list x y (or z 0.0d0)))))))
              (when *command-points*
                (setf (gethash token *command-points*) point)
                (%note-point-read point))
              (copy-list point)))))))

(defun %note-point-read (point)
  "POINT was read: @ goes from it, unless it goes from the first one."
  (setf *command-point-differs* nil
        *command-later-points* (and *command-first-point* t))
  (cond (*command-first-point*
         (unless (eq *command-keeps-point* :first)
           (setf *command-point-before* *command-last-point* *command-last-point* point)))
        (t (setf *command-first-point* point *command-last-point* point)
           (when (eq *command-keeps-point* :start)
             (setf *command-keeps-point* (and (eq *options-taken* *command-first-options*) :first))))))

(defun %command-direction (vector)
  "The direction in the world of VECTOR, in the UCS of the command."
  (if *command-ucs*
      (%move-vector (funcall '%frame-motion *command-ucs*) vector)
      vector))

(defun %command-name (token)
  "The upcased command name of TOKEN with the \".\" (English) and \"_\"
\(non-localized) prefix modifiers stripped; NIL for tokens that read as
data (numbers, points, RETURN, PAUSE). A leading \"-\" is NOT a
modifier — \"-FOO\" is a distinct, explicitly-defined command whose
user interface is projected on the console TUI — so it stays part of
the name and each dash form is registered explicitly in the dispatch."
  (and (stringp token)
       (plusp (length token))
       (not (string= token "\\"))
       (not (%command-token-point token))
       (not (%command-token-number token))
       (let ((name (string-left-trim "._" token)))
         (and (plusp (length name)) (string-upcase name)))))

(defvar *command-in-words* nil
  "The name of the command whose words the session's language has: bound while a command runs (option-keywords.lisp).")

;; the words of values, ByLayer or red, stand with the options of -COLOR in the tables
(defun %value-word (token)
  "The international word, without a _, for TOKEN, a word that gives a colour, a linetype or a lineweight."
  (string-left-trim "_" (cond ((null *command-in-words*) token)
                              ((funcall '%refused-color-p token) "")
                              (t (funcall '%international-word token "-COLOR")))))

(defun %spells-option-p (token spellings)
  "Whether TOKEN is one of the international SPELLINGS, or the beginning of one: CO for Color. Without a _ and of
hexadecimal digits that could be the handle of an entity."
  (or (member (string-left-trim "_" token) spellings :test #'string-equal)
      (and (< 1 (length token))
           (or (char= #\_ (char token 0)) (notevery (lambda (c) (digit-char-p c 16)) token))
           (let ((word (string-left-trim "_" token)))
             (flet ((starts-p (start whole) (eql (length start) (or (mismatch start whole :test #'char-equal)
                                                                    (length start)))))
               (and (starts-p (reduce (lambda (a b) (if (< (length b) (length a)) b a)) spellings) word)
                    (some (lambda (spelling) (starts-p word spelling)) spellings)))))))

(defun %command-option-p (token &rest spellings)
  "True when TOKEN spells one of the command-option SPELLINGS,
tolerating the \"_\" non-localized prefix. A word can be cut, not shorter than the
shortest spelling: _CO for Color. Without the prefix, a word is one of the session's language: CO, for COuleur, is Color in
-LAYER under fr_FR."
  (%note-input-end token)
  (when (and (stringp token)
             (if (and *command-in-words* (plusp (length token)) (char/= #\_ (char token 0)))
                 (funcall '%local-option-p token spellings)
                 (%spells-option-p token spellings)))
    (push token *options-taken*)
    t))

(defun %current-layer-name (host)
  (let ((cell (ignore-errors (cador-sysvar host "CLAYER"))))
    (or (and cell (stringp (sysvar-cell-value cell))
             (sysvar-cell-value cell))
        "0")))

(defun %current-text-style-name (host)
  (let ((cell (ignore-errors (cador-sysvar host "TEXTSTYLE"))))
    (or (and cell (stringp (sysvar-cell-value cell))
             (sysvar-cell-value cell))
        "Standard")))

(defvar *made-for-a-leader* nil
  "While LEADER or QLEADER makes a leader and its text: the units of the annotation scale, or 0 when the style of
dimensions is not annotative. Its own sizes count them already.")

(defun %command-entity (host data)
  (setf *command-drawn* data)
  (multiple-value-bind (entity ename)
      (%host-add-entity host (if (and *command-ucs* *command-draws*)
                                 (funcall '%entity-in-ucs host data)
                                 data)
                        'command)
    (when (and entity (or *command-takes-current-properties* *made-for-a-leader*)) (funcall '%annotate-new-entity host entity))
    (values entity ename)))

(defvar *command-input-refused* nil
  "What the running command refused of its input -- a string, the first refusal
--, or NIL. AutoCAD 2022 dies when that happens in a COMMAND-S; see
%EXECUTE-COMMAND-TOKENS.")

(defun %note-refused-input (control &rest arguments)
  "Record that a CAD refuses the input described by CONTROL and ARGUMENTS. Only
for what the products are known to refuse: a command option that cador does not
have is not one."
  (unless *command-input-refused*
    (setf *command-input-refused* (apply #'format nil control arguments))))

(defparameter *point-prompt-words*
  '("ENDPOINT" "MIDPOINT" "MIDDLE" "CENTER" "CENTRE" "GCENTER" "NODE" "QUADRANT"
    "INTERSECTION" "INSERTION" "PERPENDICULAR" "TANGENT" "NEAREST" "NONE" "NON"
    "APPINT" "APPARENT" "EXTENSION" "PARALLEL" "QUICK" "FROM" "TT" "TK" "TRACKING"
    "M2P" "MTP" "FROMPOINT"
    "EXTREMITE" "MILIEU" "CENTRE" "NODAL" "QUADRANT" "INTERSECTION" "PROCHE"
    "TANGENTE" "RAPIDE" "AUCUN" "DEPUIS" "REPERAGE")
  "Words that a point prompt accepts, object snaps and point modifiers, English
and French. Any beginning of one is accepted here.")

(defun %refused-point-token-p (token &rest options)
  "True when TOKEN, no point for cador, is certainly refused at a point prompt:
a word that begins neither one of *POINT-PROMPT-WORDS* nor one of OPTIONS. A
token with a digit or another sign may be a point cador does not read (@1<45, .x)."
  (and (stringp token)
       (let ((word (string-upcase (string-left-trim "_" token))))
         (and (< 1 (length word))
              (alpha-char-p (char word 0))
              (every (lambda (c) (or (alpha-char-p c) (find c "-_"))) word)
              (notany (lambda (known) (let ((end (mismatch word known)))
                                        (or (null end) (= end (length word)))))
                      (append options *point-prompt-words*))))))

(defun %note-pick (point)
  "POINT picked an entity: on BricsCAD it is a last point like another."
  (when (and *command-points* (consp point))
    (setf *command-point-differs* "a selection"))
  (when (and *command-points* (%command-bricscad-p) (consp point))
    (setf *command-last-point* (if (and *command-ucs* (not *command-draws*))
                                   (%move-point (funcall '%frame-motion *command-ucs*) (%3d point))
                                   (%3d point)))))

(defun %cmd-line (host tokens)
  "LINE: points until RETURN (or Close). Consecutive points become
LINE entities; Close appends the closing segment. RETURN for the first point goes on
from the end of the last line or arc, and after an arc a length goes straight on."
  (let ((points '()) (closed nil))
    (when (equal (first tokens) "")
      (multiple-value-bind (start way arc) (%end-to-go-on-from host)
        (cond ((null start) (return-from %cmd-line (rest tokens)))
              (t (pop tokens)
                 (push start points)
                 (%note-point-read start)
                 (let ((length (and arc (%command-token-number (first tokens)))))
                   (when length
                     (pop tokens)
                     (push (%v+ start (%v* length way)) points)
                     (%note-point-read (first points))))))))
    (loop
      (let ((token (first tokens)))
        (cond
          ((null tokens) (return))
          ((equal token "") (pop tokens) (return))
          ((%command-token-point token)
           (push (%command-token-point token) points)
           (pop tokens))
          ((%command-option-p token "c" "close")
           (setf closed t)
           (pop tokens)
           (return))
          ((%command-option-p token "u" "undo")
           (pop points) (pop tokens)
           (when points (setf *command-last-point* (first points))))
          (t
           (when (%refused-point-token-p token "UNDO" "CLOSE" "ANNULER" "CLORE")
             (%note-refused-input "~A, which LINE refuses" token))
           (return)))))
    (let ((points (nreverse points))
          (layer (%current-layer-name host)))
      (loop for (a b) on points
            while b
            do (%command-entity host
                                (list (cons 0 "LINE") (cons 8 layer)
                                      (cons 10 (copy-list a))
                                      (cons 11 (copy-list b)))))
      (when (and closed (<= 3 (length points)))
        (when (%command-bricscad-p) (setf *command-last-point* (first points)))
        (setf *command-point-differs* "LINE Close")
        (%command-entity host
                         (list (cons 0 "LINE") (cons 8 layer)
                               (cons 10 (copy-list (first (last points))))
                               (cons 11 (copy-list (first points)))))))
    tokens))

(defun %cmd-circle (host tokens)
  "CIRCLE: center point, then radius or Diameter and its length; 2P and the ends of a diameter;
3P and three points; Ttr, two objects that it touches and its radius."
  (let ((center (%command-token-point (first tokens)))
        (count (cond ((%command-option-p (first tokens) "2p" "2point") 2)
                     ((%command-option-p (first tokens) "3p" "3point") 3))))
    (when (%command-option-p (first tokens) "t" "ttr")
      (return-from %cmd-circle (funcall '%call-in-its-plane host "CIRCLE" (rest tokens) '%circle-touching)))
    (when count
      (let ((points (loop for token in (rest tokens) repeat count
                          collect (%command-token-point token))))
        (when (and (= count (length points)) (every #'identity points))
          (setf tokens (nthcdr (1+ count) tokens))
          (multiple-value-bind (center radius)
              (if (= count 2)
                  (values (%v* 1/2 (%v+ (first points) (second points)))
                          (/ (%vlen (%v- (second points) (first points))) 2))
                  (apply #'%circumscribe points))
            (when (and center (plusp radius))
              (%command-entity host (list (cons 0 "CIRCLE")
                                          (cons 8 (%current-layer-name host))
                                          (cons 10 (list (first center) (second center)
                                                         (third (first points))))
                                          (cons 40 radius)))))))
      (return-from %cmd-circle tokens))
    (when center
      (pop tokens)
      (let* ((diameter (when (%command-option-p (first tokens) "d" "diameter") (pop tokens) t))
             (through (and (not (%command-token-number (first tokens))) (%command-token-point (first tokens))))
             (radius (if through
                         (%vlen (%v- through center))
                         (%command-token-number (first tokens)))))
        (when radius
          (pop tokens)
          (when diameter (setf radius (/ radius 2)))
          ;; Neither product draws a circle of a negative radius (case 399).
          (if (plusp radius)
              (%command-entity host
                               (list (cons 0 "CIRCLE")
                                     (cons 8 (%current-layer-name host))
                                     (cons 10 center) (cons 40 radius)))
              (%note-refused-input "the radius ~F, which CIRCLE refuses" radius))))))
  tokens)

(defparameter *text-justifications*
  ;; option -> (72-horizontal . 73-vertical)
  '(("L" . (0 . 0)) ("C" . (1 . 0)) ("R" . (2 . 0))
    ("A" . (3 . 0)) ("M" . (4 . 0)) ("F" . (5 . 0))
    ("TL" . (0 . 3)) ("TC" . (1 . 3)) ("TR" . (2 . 3))
    ("ML" . (0 . 2)) ("MC" . (1 . 2)) ("MR" . (2 . 2))
    ("BL" . (0 . 1)) ("BC" . (1 . 1)) ("BR" . (2 . 1)))
  "The TEXT command's justification options mapped onto the DXF
72 (horizontal) and 73 (vertical) group values.")

(defun %text-justification (token)
  "The justification that TOKEN names, a word or the beginning of one, or NIL."
  (let ((word (and (stringp token) (string-left-trim "_" (funcall '%international-word token)))))
    (and word (plusp (length word))
         (cdr (or (assoc word *text-justifications* :test #'string-equal)
                  (loop for (name . option) in '(("LEFT" . "L") ("CENTER" . "C") ("RIGHT" . "R") ("ALIGNED" . "A")
                                                 ("MIDDLE" . "M") ("FIT" . "F"))
                        when (eql 0 (search word name :test #'char-equal))
                          return (assoc option *text-justifications* :test #'string=)))))))

(defvar *text-second-point* nil "The other end of a text that is Aligned or Fit.")

(defun %fitted-text (host string height style aligned)
  "(values HEIGHT WIDTH-FACTOR) of STRING between its two points."
  (declare (ignore style))
  (let* ((from (first (cador-last-text host)))
         (distance (%distance-2d from *text-second-point*))
         (width (multiple-value-bind (x0 y0 x1 y1 advance)
                    (clautolisp.autolisp-runtime:text-ink-box string 1.0d0 :bricscad (%command-bricscad-p))
                  (declare (ignore x0 y0 y1))
                  (if (%command-bricscad-p) advance (max advance x1)))))
    (cond ((or (null width) (zerop width) (zerop distance)) (values height 1.0d0))
          (aligned (values (%num (/ distance width)) 1.0d0))
          (t (values height (%num (/ distance (* height width))))))))

(defun %text-place (host tokens)
  "(values PLACE REST) of a new text: its place (POINT HEIGHT ROTATION STYLE H . V) from the options
Justify and Style, the point -- RETURN is the line below the last text --, the height, unless the style
has one, and the rotation in degrees. RETURN is the last height and rotation; a point gives the distance
and the angle from the start. PLACE is NIL when the input ends before.
SPEC-UNCERTAIN: AUNITS/ANGDIR-sensitive angular input is not modelled (deferred-spec-research.issue)."
  (let ((justification '(0 . 0)) (style nil) (last (cador-last-text host)) (point nil))
    (loop
      (let ((token (first tokens)))
        (cond
          ((or (null tokens) (%note-input-end token))
           (return-from %text-place (values nil tokens)))
          ((%command-option-p token "j" "justify")
           (pop tokens)
           ;; BricsCAD takes a point there for that of the text
           (when (and (stringp (first tokens)) (not (%command-token-point (first tokens))))
             (setf justification (or (%text-justification (pop tokens)) '(0 . 0)))))
          ((%command-option-p token "s" "style")
           (pop tokens)
           (when (%text-token (first tokens)) (setf style (pop tokens))))
          ((%command-token-point token)
           (setf point (%command-token-point (pop tokens)))
           (when (member justification '((3 . 0) (5 . 0)) :test #'equal)
             (setf *text-second-point* (%command-token-point (first tokens)))
             (unless *text-second-point* (return-from %text-place (values nil tokens)))
             (pop tokens))
           (return))
          ((and last (equal token ""))
           (pop tokens)
           (destructuring-bind ((x y z) height rotation style . justification) last
             (let ((down (* 5/3 height)))
               (return-from %text-place
                 (values (list* (list (+ x (* down (sin rotation))) (- y (* down (cos rotation))) z)
                                height rotation style justification)
                         tokens)))))
          ;; without Justify before it
          ((%text-justification token) (setf justification (%text-justification (pop tokens))))
          ((%explicit-command-token-p token) (return-from %text-place (values nil tokens)))
          (t (pop tokens)))))
    (let* ((style (or style (%current-text-style-name host)))
           (record (cador-find-table-record host :style style))
           (fixed (and record (cdr (assoc 40 (symbol-table-record-data record)))))
           (starved nil))
      (flet ((ask (from-number from-point default)
               (loop
                 (let ((token (first tokens)))
                   (cond ((or (null tokens) (%note-input-end token)) (setf starved t) (return default))
                         ((equal token "") (pop tokens) (return default))
                         ((%command-token-number token)
                          (return (funcall from-number (%command-token-number (pop tokens)))))
                         ((%command-token-point token)
                          (return (funcall from-point (%v- (%command-token-point (pop tokens)) point))))
                         (t (pop tokens)))))))
        (when *text-second-point*
          (return-from %text-place
            (let ((height (cond ((and (realp fixed) (plusp fixed)) fixed)
                                ((eql 5 (first justification))
                                 (ask #'identity #'%vlen (%num (%sysvar-value host "TEXTSIZE" 2.5d0))))
                                (t (%num (%sysvar-value host "TEXTSIZE" 2.5d0))))))
              (values (and (not starved)
                           (list* point height (%norm-angle (%point-angle point *text-second-point*))
                                  style justification))
                      tokens))))
        (let* ((height (if (and (realp fixed) (plusp fixed))
                           fixed
                           (ask #'identity #'%vlen (%num (%sysvar-value host "TEXTSIZE" 2.5d0)))))
               (rotation (ask (lambda (degrees) (* degrees (/ pi 180.0d0)))
                              (lambda (way) (%norm-angle (atan (second way) (first way))))
                              (if last (third last) 0.0d0))))
          (values (and (not starved) (list* point height rotation style justification)) tokens))))))

(defun %place-text (host place groups vertical-code)
  "Make the text at PLACE, with the GROUPS of its own, which the next one goes below."
  (destructuring-bind (point height rotation style h . v) place
    (setf (cador-last-text host) place)
    (when *text-second-point*
      (multiple-value-bind (fitted factor)
          (%fitted-text host (cdr (find 1 groups :key #'car)) height style (eql h 3))
        (setf height fitted)
        (setf groups (append groups (list (cons 41 factor)))))
      (when (and (%command-bricscad-p) (eql h 5)) (setf *command-last-point* point)))
    (unless (and *text-second-point* (eql h 3)) (cador-set-sysvar host "TEXTSIZE" height))
    (%command-entity
     host
     (append (list (first groups) (cons 8 (%current-layer-name host)) (cons 10 (copy-list point))
                   (cons 40 height) (cons 50 rotation) (cons 7 style) (cons 72 h) (cons vertical-code v))
             (rest groups)
             ;; A non-default justification aligns on group 11.
             (unless (and (zerop h) (zerop v)) (list (cons 11 (copy-list (or *text-second-point* point)))))))))

(defun %cmd-text (host tokens)
  "TEXT: the place, then the text."
  (let ((*text-second-point* nil))
    (multiple-value-bind (place tokens) (%text-place host tokens)
      (cond ((null place) tokens)
            ((or (null tokens) (and (not (%line-token (first tokens))) (%note-input-end (first tokens)))) tokens)
            (t (when (%text-token (first tokens))
                 (%place-text host place (list (cons 0 "TEXT") (cons 1 (pop tokens))) 73))
               tokens)))))

(defun %cmd-attdef (host tokens)
  "-ATTDEF: the modes Invisible, Constant, Verify, Preset, Lock position and Multiple lines until RETURN,
which AFLAGS keeps; the tag; the prompt, unless it is constant; the value; the place as for TEXT."
  (let ((modes (%sysvar-value host "AFLAGS" 16)) (prompt nil) (*text-second-point* nil))
    (loop
      (let ((token (first tokens)))
        (cond ((or (null tokens) (%note-input-end token)) (return-from %cmd-attdef tokens))
              ((equal token "") (pop tokens) (return))
              (t (let ((bit (loop for (bit . names) in '((1 "i" "invisible") (2 "c" "constant") (4 "v" "verify")
                                                         (8 "p" "preset") (16 "l" "lock") (32 "m" "multiple"))
                                  when (apply #'%command-option-p token names) return bit)))
                   (pop tokens)
                   (when bit (setf modes (logxor modes bit))))))))
    (host-setvar host "AFLAGS" modes)
    (flet ((ask (&optional (reader #'%line-token))
             (if (funcall reader (first tokens)) (pop tokens) (return-from %cmd-attdef tokens))))
      (let ((tag (loop for tag = (ask #'%text-token) unless (string= tag "") return (string-upcase tag))))
        (unless (logtest 2 modes)
          (setf prompt (ask))
          (when (and (string= prompt "") (%command-bricscad-p)) (setf prompt tag)))
        (let ((value (ask)))
          (multiple-value-bind (place tokens) (%text-place host tokens)
            (when place
              (%place-text host place
                           (append (list (cons 0 "ATTDEF") (cons 1 value))
                                   ;; AutoCAD lists a version first
                                   (when (eq (%current-product) :autocad) (list (cons 280 0)))
                                   (list (cons 3 (or prompt "")) (cons 2 tag) (cons 70 (logand 15 modes))
                                         (cons 280 (if (logtest 16 modes) 1 0))))
                           74))
            tokens))))))

(defun %cmd-donut (host tokens)
  "DONUT: inside diameter, outside diameter, then center points until
RETURN. Each donut is the vendors' closed two-arc LWPOLYLINE with
constant width."
  (let ((inside (%command-token-number (first tokens))))
    (unless inside (return-from %cmd-donut tokens))
    (pop tokens)
    (let ((outside (%command-token-number (first tokens))))
      (unless outside (return-from %cmd-donut tokens))
      (pop tokens)
      (let ((radius (/ (+ inside outside) 4.0d0))
            (width (/ (- outside inside) 2.0d0))
            (layer (%current-layer-name host))
            ;; the two vertices are on the x axis of the plane, not on that of the UCS
            (across (if *command-ucs*
                        (%move-vector (funcall '%frame-inverse *command-ucs*)
                                      (first (%plane-axes (%command-direction '(0.0d0 0.0d0 1.0d0)))))
                        (list 1.0d0 0.0d0 0.0d0))))
        (loop
          (let ((token (first tokens)))
            (cond
              ((null tokens) (return))
              ((equal token "") (pop tokens) (return))
              ((%command-token-point token)
               (let ((center (%command-token-point token)))
                 (pop tokens)
                 (%command-entity
                  host
                  (list (cons 0 "LWPOLYLINE")
                        (cons 100 "AcDbEntity") (cons 100 "AcDbPolyline")
                        (cons 8 layer)
                        (cons 90 2) (cons 70 1) (cons 43 width) (cons 38 (third center))
                        (cons 10 (%xy (%v- center (%v* radius across))))
                        (cons 42 1.0d0)
                        (cons 10 (%xy (%v+ center (%v* radius across))))
                        (cons 42 1.0d0)))))
              (t (return))))))))
  tokens)

(defun %cmd-quads (host tokens type)
  "The corners of a SOLID or of 3DFACEs: four, then two for each next one, which starts from the last
two. RETURN for the fourth corner is the third one again, for the third one the end. Invisible, before
a corner of a 3DFACE, is for the edge that starts there. (BricsCAD V26, probe-everyday-commands*.lsp)"
  (let ((corners '()) (hidden '()) (hide nil) (face-p (string= type "3DFACE")))
    (flet ((corner (point)
             (push point corners) (push hide hidden) (setf hide nil)
             (when (= 4 (length corners))
               (destructuring-bind (p4 p3 p2 p1) corners
                 (%command-entity
                  host (append (list (cons 0 type) (cons 8 (%current-layer-name host))
                                     (cons 10 p1) (cons 11 p2) (cons 12 p3) (cons 13 p4))
                               (when face-p
                                 (list (cons 70 (loop for hidden-p in (reverse hidden) for bit = 1 then (* 2 bit)
                                                      when hidden-p sum bit))))))
                 (setf corners (list (copy-list p4) (copy-list p3))
                       hidden (list nil (second hidden)))))))
      (loop
        (let ((token (first tokens)))
          (cond
            ((or (null tokens) (%note-input-end token)) (return))
            ((equal token "")
             (pop tokens)
             (if (= 3 (length corners)) (corner (copy-list (first corners))) (return)))
            ((%command-token-point token) (corner (%command-token-point (pop tokens))))
            ((and face-p (%command-option-p token "i" "invisible")) (pop tokens) (setf hide t))
            (t (return)))))))
  tokens)

(defun %cmd-solid (host tokens) (%cmd-quads host tokens "SOLID"))
(defun %cmd-3dface (host tokens) (%cmd-quads host tokens "3DFACE"))

(defun %entsel-token-p (token)
  "Whether TOKEN is the ENTSEL form (ename point) COMMAND passes live."
  (and (consp token)
       (typep (first token) 'clautolisp.autolisp-runtime:autolisp-ename)))

(defun %entsel-entity (host token)
  "The entity of an ENTSEL-form TOKEN (and, second value, its pick point)."
  (%note-pick (second token))
  (when (and *command-ucs* (not *command-draws*) (consp (second token)))
    (setf token (list (first token) (%move-point (funcall '%frame-motion *command-ucs*) (%3d (second token))))))
  (values (cador-find-entity-by-handle
           host (clautolisp.autolisp-runtime:autolisp-ename-value (first token)))
          (second token)))

(defvar *selection-ways* nil
  "While STRETCH selects, a list whose rest has what was selected and how: :WHOLE for what was picked, (:WINDOW CORNER CORNER)
or (:POLYGON . POINTS), and :NONE for the last entity and for all of them, which AutoCAD leaves where they are.")

(defun %note-selection-ways (entities way)
  "The first window counts; what was selected without one can still get one."
  (dolist (entity entities)
    (let ((known (assoc entity (rest *selection-ways*))))
      (cond ((null known) (push (cons entity way) (rest *selection-ways*)))
            ((eq :none (cdr known)) (setf (cdr known) way))))))

(defun %command-selection (host tokens &key (groups t) single)
  "Consume object-selection input: live selection sets, entity-handle tokens, points and the
options, up to the closing RETURN. With GROUPS, what selects an entity selects its groups
\(command-group.lisp). With SINGLE, one step ends it, as after the option SIngle. It is the previous selection for the next one, when there is something in it.
Returns \(values ENTITY-HANDLES REMAINING-TOKENS).
What each option takes: probes/sunset/probe-more-commands-2.lsp, the same on the three products but
for what is reported."
  (let ((entities '()) (kept '()) (removing nil) (multiple nil)
        ;; KEPT before each step, for Undo
        (history '())
        ;; whether a point on nothing starts a window
        (automatic (%command-bricscad-p)) (asked nil)
        ;; how the last token selected
        (way :whole)
        (before *command-last-point*)
        (*command-first-point* *command-first-point*) (*command-keeps-point* nil)
        (*command-in-words* (and *command-in-words* "SELECT")))
    (loop
      ;; ENTITIES is what the last token gave, KEPT what is selected, both the newest first
      (when entities
        (let ((given (reverse entities)))
          (when groups (setf given (funcall '%with-boundaries host (funcall '%with-groups host given))))
          (setf given (remove-if '%sheet-viewport-p given))
          (setf entities '())
          (when *selection-ways* (%note-selection-ways given way))
          (push kept history)
          (if removing
              (setf kept (remove-if (lambda (entity) (member entity given)) kept))
              (dolist (entity given) (pushnew entity kept)))
          (when single (return))))
      (setf way :whole)
      (let ((token (first tokens)))
        (cond
          ((null tokens) (return))
          ((%note-input-end token) (return))
          ((%entsel-token-p token)
           (let ((entity (%entsel-entity host token)))
             (when entity (pushnew entity entities)))
           (pop tokens))
          ;; A raw ename (a host caller handing one straight in; COMMAND
          ;; itself spells an ename as its handle string).
          ((typep token 'clautolisp.autolisp-runtime:autolisp-ename)
           (let ((entity (cador-find-entity-by-handle
                          host (clautolisp.autolisp-runtime:autolisp-ename-value token))))
             (when entity (pushnew entity entities)))
           (pop tokens))
          ((typep token 'clautolisp.autolisp-runtime:autolisp-pickset)
           (let ((set (ignore-errors (ap->pickset host token 'command))))
             (when set
               (dolist (entity (pickset-members set))
                 (when (and entity (not (entity-handle-deleted-p entity)))
                   (push entity entities)))))
           (pop tokens))
          ((not (stringp token)) (return))
          ;; COMMAND gives an entity as its handle: DE is an entity before it is DErniere
          ((and *command-in-words* (string/= token "") (every (lambda (c) (digit-char-p c 16)) token)
                (let ((entity (safe-find-entity (cador-active-drawing host) token)))
                  (when entity (push entity entities) t)))
           (pop tokens))
          ((equal token "")
           (pop tokens)
           (when multiple
             (%report-edit-option "RETURN after the points of Multiple" "the selection goes on" "it ends"))
           (if (and multiple (not (%command-bricscad-p)))
               (setf multiple nil)
               (return)))
          ((%command-option-p token "g" "group")
           (multiple-value-setq (entities tokens)
             (funcall '%take-group-selection host (rest tokens)))
           (setf entities (reverse entities)))
          ((%command-option-p token "r" "remove") (setf removing t) (pop tokens))
          ;; what is in the current space, also what is not on the screen
          ((%command-option-p token "all")
           (setf way :none
                 entities (remove-if-not (lambda (entity) (%in-active-space-p host entity))
                                         (%selectable-entities host)))
           (%report-edit-option "All in a selection" "the newest entity first" "the oldest first")
           (unless (%command-bricscad-p) (setf entities (reverse entities)))
           (pop tokens))
          ;; without the "_", A and ADD are handles
          ((member token '("_A" "_ADD") :test #'string-equal) (setf removing nil) (pop tokens))
          ((%command-option-p token "p" "previous")
           (setf entities (reverse (remove-if-not (lambda (entity)
                                                    (and (not (entity-handle-deleted-p entity))
                                                         (%in-active-space-p host entity)))
                                                  (cador-previous-selection host))))
           (pop tokens))
          ((%command-option-p token "si" "single") (setf single t) (pop tokens))
          ((%command-option-p token "au" "auto") (setf automatic t asked t) (pop tokens))
          ((%command-option-p token "m" "multiple")
           (setf multiple t)
           (pop tokens))
          ((%command-option-p token "u" "undo")
           (when history (setf kept (pop history)))
           (pop tokens))
          ;; two corners: the entities wholly inside, or inside or crossing; for BOX it is where the
          ;; second one is that tells
          ((and (%command-option-p token "w" "window" "c" "crossing" "box")
                (%command-token-point (second tokens))
                (%command-token-point (third tokens)))
           (let ((from (%command-token-point (second tokens))) (to (%command-token-point (third tokens))))
             (setf entities (%window-selection host from to
                                               (or (%command-option-p token "c" "crossing")
                                                   (and (%command-option-p token "box")
                                                        (%leftwards-p host from to))))
                   way (list :window from to)
                   tokens (cdddr tokens))))
          ;; the corners of a polygon, or of a fence, until RETURN
          ((and (or (%command-option-p token "wp" "wpolygon" "cp" "cpolygon")
                    ;; F alone can be a handle
                    (and (%command-option-p token "f" "fence")
                         (or (%note-input-end (second tokens)) (%command-token-point (second tokens)))))
                (rest tokens))
           (let ((points (progn (pop tokens)
                                (loop while (%command-token-point (first tokens))
                                      collect (%command-token-point (pop tokens))))))
             (when (equal (first tokens) "") (pop tokens))
             (when (rest points)
               (unless (%command-option-p token "f" "fence") (setf way (cons :polygon points)))
               (setf entities (%chain-selection host points
                                                (cond ((%command-option-p token "wp" "wpolygon") "WP")
                                                      ((%command-option-p token "cp" "cpolygon") "CP")
                                                      (t "F")))))))
          ;; A point picks the object under it (the newest, as the vendors
          ;; pick the topmost); one on nothing is the first corner of a window on BricsCAD.
          ((%command-token-point token)
           (let* ((from (%command-token-point (pop tokens)))
                  (entity (%pick-entity host from)))
             (cond (entity (push entity entities))
                   (t
                    (unless (or asked multiple)
                      (%report-edit-option "a point on nothing in a selection" "nothing" "the first corner of a window"))
                    (when (and automatic (not multiple) (%command-token-point (first tokens)))
                      (let ((to (%command-token-point (pop tokens))))
                        (setf way (list :window from to)
                              entities (%window-selection host from to (%leftwards-p host from to)))))))))
          ((%command-option-p token "l" "last")
           (setf way :none)
           (let* ((ename (host-entlast host))
                  (entity
                    (and ename
                         (cador-find-entity-by-handle
                          host
                          (clautolisp.autolisp-runtime:autolisp-ename-value
                           ename)))))
             (when entity (push entity entities)))
           (pop tokens))
          ((let ((entity (safe-find-entity (cador-active-drawing host)
                                           token)))
             (when entity (push entity entities) t))
           (pop tokens))
          (t (return)))))
    ;; on AutoCAD the points of a selection are not the last point of the command
    (unless (equal before *command-last-point*) (setf *command-point-differs* "a selection"))
    (unless (%command-bricscad-p) (setf *command-last-point* before))
    (setf kept (nreverse kept))
    (when kept (setf (cador-previous-selection host) (copy-list kept)))
    (values kept tokens)))

(defun %leftwards-p (host from to)
  "Whether the corner TO is on the left of FROM, on the screen: the window is a crossing one then."
  (let ((way (%v- (%3d to) (%3d from))) (place (funcall '%screen-place host)))
    (cond (place (setf way (%v- (funcall place to) (funcall place from))))
          (*command-ucs* (setf way (%move-vector (funcall '%frame-inverse *command-ucs*) way))))
    (minusp (first way))))

(defun %chain-selection (host points method)
  "What the polygon or the fence POINTS takes, by METHOD: \"WP\", \"CP\" or \"F\"."
  (remove-if-not (lambda (entity) (%in-active-space-p host entity))
                 (reverse (%ss-chain-members host (%selectable-entities host) (%ss-places host points) method))))

(defun %note-erased-entities (host entities)
  "Remember ENTITIES and their parts, which a command is about to erase, for OOPS."
  (when entities
    (setf (cador-oops-handles host)
          (loop for entity in entities
                collect (entity-handle-id entity)
                append (%entity-subentity-handles host entity)))))

(defun %erase-entity-and-run (host entity)
  "Mark ENTITY and its subentity run (330-owned ATTRIBs / VERTEXes /
SEQEND) deleted."
  (dolist (handle (%entity-subentity-handles host entity))
    (let ((sub (cador-find-entity-by-handle host handle)))
      (when sub (setf (entity-handle-deleted-p sub) t))))
  (funcall '%leaders-of-note host entity t)
  (%set-entity-erased entity t))

(defun %cmd-erase (host tokens)
  "ERASE: object selection, then RETURN, before which nothing is erased."
  (multiple-value-bind (entities tokens) (%command-selection host tokens)
    (unless (funcall '%input-ended-early-p)
      (%note-erased-entities host entities)
      (dolist (entity entities)
        (%erase-entity-and-run host entity)))
    tokens))

(defun %take-displacement (tokens &optional last)
  "(values VECTOR REST ALONE): two points, or one that is the displacement, then RETURN, or after Displacement or RETURN; NIL
without. ALONE is true for a displacement; RETURN for it gives LAST."
  (let* ((alone (when (or (%command-option-p (first tokens) "d" "displacement")
                          (and (equal (first tokens) "")
                               (or (%command-token-point (second tokens)) (and last (equal (second tokens) "")))))
                  (pop tokens) t))
         (from (%command-token-point (first tokens)))
         (to (and from (not alone) (%command-token-point (second tokens)))))
    (cond (to (values (%v- to from) (cddr tokens)))
          ((and alone last (equal (first tokens) "")) (values last (rest tokens) t))
          ((and from (or alone (equal (second tokens) "")))
           ;; its coordinates, in the UCS
           (values (%v- from (if *command-ucs* (first *command-ucs*) (list 0.0d0 0.0d0 0.0d0)))
                   (if alone (rest tokens) (cddr tokens))
                   t))
          (t (values nil (if from (rest tokens) tokens))))))

(defun %take-kept-displacement (host command tokens)
  "%TAKE-DISPLACEMENT with the last displacement of COMMAND, a keyword, for RETURN; 0,0,0 at first."
  (multiple-value-bind (vector rest alone)
      (%take-displacement tokens (getf (cador-edit-choices host) command (list 0.0d0 0.0d0 0.0d0)))
    (when (and vector alone) (setf (getf (cador-edit-choices host) command) vector))
    (values vector rest)))

(defun %cmd-move (host tokens)
  "MOVE: object selection, RETURN, base point, second point; with RETURN for the second one, or after Displacement or
RETURN, the first is the displacement, and RETURN the last one."
  (multiple-value-bind (entities tokens) (%command-selection host tokens)
    (multiple-value-bind (vector tokens) (%take-kept-displacement host :displacement tokens)
      (when vector
        (dolist (entity entities)
          (%move-entity host entity (apply #'%translation vector))))
      tokens)))

(defun %reference-angle (base tokens)
  "(values DEGREES REST) from an angle to another one: a number, or two points for the first one and
a point for the second. NIL when the input ends before."
  (flet ((way (from to)
           (let ((d (%v- to from)))
             ;; the points of these commands are in the world, the angles in the UCS
             (when (and *command-ucs* (not *command-draws*))
               (setf d (%move-vector (funcall '%frame-inverse *command-ucs*) (%3d d))))
             (* (atan (second d) (first d)) (/ 180 pi)))))
    (let* ((given (first tokens)) (from (%command-token-point given)) (old nil))
      (cond ((equal given "") (setf old 0.0d0))
            (from (let ((to (%command-token-point (second tokens))))
                    (when to (pop tokens) (setf old (way from to)))))
            (t (setf old (%command-token-number given))))
      (let* ((next (second tokens)) (point (and old (%command-token-point next)))
             (new (and old (if point (way base point) (%command-token-number next)))))
        (if new
            (values (- new old) (cddr tokens))
            (values nil tokens))))))

(defun %define-block-of (host name base entities &key definitions-last)
  "Make the block NAME of ENTITIES, which leave the drawing, with BASE as its origin; with DEFINITIONS-LAST its attribute
definitions come after the rest."
  ;; Redefinition: the previous contents are erased.
  (when (cador-find-table-record host :block-record name)
    (loop for handle in (cador-creation-order host)
          for entity = (gethash handle (cador-entities host))
          when (and entity
                    (entity-handle-block entity)
                    (string-equal (entity-handle-block entity) name))
            do (setf (entity-handle-deleted-p entity) t)))
  (let ((header (list (cons 0 "BLOCK") (cons 2 name) (cons 70 0)
                      (cons 10 (list 0.0d0 0.0d0 0.0d0)))))
    (cador-add-table-record
     host (make-symbol-table-record :kind :block-record
                                    :name name :data header))
    (clautolisp.drawing:add-block (cador-active-drawing host)
                                  name header))
  (let ((motion (if *command-ucs*
                    ;; the axes of the UCS are those of the block
                    (funcall '%frame-inverse (cons base (rest *command-ucs*)))
                    (%translation (- (first base)) (- (second base)) (- (third base))))))
    (%note-erased-entities host entities)
    ;; the entities of the block are new ones, in the order of those selected, which are erased
    (let ((copies '()))
      (dolist (entity (funcall '%hatches-first
                               (stable-sort (sort (copy-list entities) #'<
                                                  :key (lambda (entity)
                                                         (parse-integer (entity-handle-id entity) :radix 16)))
                                            (lambda (a b)
                                              (and definitions-last (not (eq :attdef (entity-handle-kind a)))
                                                   (eq :attdef (entity-handle-kind b)))))))
        (let ((copy (%clone-entity-with-run host entity :signal nil :block name)))
          (push (cons entity copy) copies)
          (%move-entity host copy motion)))
      (funcall '%hatch-copies host (reverse copies))
      (loop for (entity) in (reverse copies) do (%erase-entity-and-run host entity)))))

(defun %cmd-block (host tokens)
  "-BLOCK: block name, base point, object selection, RETURN. Registers
the definition and ABSORBS the selected entities into it — translated
so the base point becomes the definition origin, leaving model space —
the vendor command contract. A same-name definition is redefined (its
previous contents erased), which the SCHMS factory guarantees never
happens (it purges beforehand)."
  (let ((name (first tokens)))
    (when (and (equal name "?") (%text-token (second tokens)))
      (funcall '%list-blocks host (second tokens))
      (return-from %cmd-block (cddr tokens)))
    (unless (and (%text-token name)
                 (plusp (length name))
                 (not (%command-token-point name))
                 (not (%command-token-number name))
                 (not (equal name "?")))
      (return-from %cmd-block tokens))
    (pop tokens)
    (setf name (or (%name-for-command name) (return-from %cmd-block nil)))
    (let ((base (%command-token-point (first tokens))))
      (unless base (return-from %cmd-block tokens))
      (pop tokens)
      (multiple-value-bind (entities tokens) (%command-selection host tokens)
        (%define-block-of host name base entities)
        tokens))))

;;; --- The 14 SCHMS-driven commands (schms-call-inventory §7/§9) ----
;;;
;;; The SCHMS+ corpus drives 21 vendor commands through (command ...); the 10
;;; above cover LINE/CIRCLE/TEXT/DONUT/SOLID/ERASE/MOVE/COPY/ROTATE/BLOCK. The
;;; handlers below add the remaining ones so a driven sequence keeps flowing
;;; (%EXECUTE-COMMAND-TOKENS stops at the first UNKNOWN name — a recognised
;;; no-op still consumes its tokens and lets the next command run). Geometry and
;;; table commands mutate the model; ZOOM/UCS/BROWSER/SHELL and the deferred
;;; edit paths (BREAK/PEDIT) are recognised token-consumers with no model effect
;;; (correct for the viewport/OS commands; a documented approximation for the
;;; edit ones). Malformed input still degrades to record-only — never a signal.

(defun %plain-string-token (token)
  "TOKEN as a name/value string: a non-empty string that is not the PAUSE
token and does not read as a coordinate point. Numbers pass (they are strings
here); callers that need a number use %COMMAND-TOKEN-NUMBER."
  (and (not (%note-input-end token))
       (stringp token)
       (plusp (length token))
       (not (string= token "\\"))
       (not (%command-token-point token))
       (%text-token token)))

(defun %explicit-command-token-p (token)
  "True when TOKEN is an explicit command invocation — the SCHMS idiom drives
commands DOT-prefixed (`._LINE', `.LINE'), and the console dash forms
(`-INSERT', `-LAYER') are dash+letter. An option like `_e' (underscore only)
is NOT one. Used to find where a following command begins amid free-text input
(a no-op's tail, INSERT attribute values), which a bare word cannot be told
apart from otherwise."
  (and (stringp token)
       (>= (length token) 2)
       (not (funcall '%coordinate-filter token))
       (or (char= (char token 0) #\.)                     ; ._CMD / .CMD
           (and (char= (char token 0) #\-)                ; -CMD dash form
                (< 2 (length token))                      ; -X is a direction
                (alpha-char-p (char token 1))))))

(defun %consume-through-return (tokens)
  "Drop a no-op command's remaining input: tokens up to and including the first
RETURN (\"\"), stopping early at the next EXPLICIT (dot/dash-prefixed) command
so a following `._LINE'/`-INSERT' still runs. Options like `_e' are consumed."
  (loop
    (cond ((null tokens) (return tokens))
          ((equal (first tokens) "") (return (rest tokens)))
          ((%explicit-command-token-p (first tokens)) (return tokens))
          (t (pop tokens)))))

(defun %collect-points (tokens &optional count)
  "Collect leading coordinate points, COUNT at most; returns (values POINTS REMAINING). A
Close/RETURN or any non-point ends collection (RETURN is consumed)."
  (let ((points '()) (closed nil))
    (loop
      (let ((token (first tokens)))
        (cond
          ((or (null tokens) (eql count (length points))) (return))
          ((equal token "") (pop tokens) (return))
          ((%command-token-point token)
           (push (%command-token-point token) points) (pop tokens))
          ((%command-option-p token "c" "close") (setf closed t) (pop tokens) (return))
          (t (return)))))
    (values (nreverse points) tokens closed)))

;;; ARC — 3-point (start, second-on-arc, end) circumscription.

(defun %circumscribe (p1 p2 p3)
  "Center (x y) and radius of the circle through three 2D points, or NIL when
they are collinear."
  (let* ((ax (first p1)) (ay (second p1))
         (bx (first p2)) (by (second p2))
         (cx (first p3)) (cy (second p3))
         (d (* 2.0d0 (+ (* ax (- by cy)) (* bx (- cy ay)) (* cx (- ay by))))))
    (when (> (abs d) 1d-9)
      (let* ((a2 (+ (* ax ax) (* ay ay)))
             (b2 (+ (* bx bx) (* by by)))
             (c2 (+ (* cx cx) (* cy cy)))
             (ux (/ (+ (* a2 (- by cy)) (* b2 (- cy ay)) (* c2 (- ay by))) d))
             (uy (/ (+ (* a2 (- cx bx)) (* b2 (- ax cx)) (* c2 (- bx ax))) d)))
        (values (list ux uy)
                (sqrt (+ (expt (- ax ux) 2) (expt (- ay uy) 2))))))))

(defun %ccw-between-p (a b x)
  "True when angle X lies on the CCW sweep from A to B (all radians)."
  (flet ((norm (v) (mod v (* 2.0d0 pi))))
    (<= (norm (- x a)) (norm (- b a)))))

(defun %norm-angle (a)
  "Angle A (radians) normalised into [0, 2pi), as entget reports an ARC's
50/51 groups."
  (let ((m (mod a (* 2.0d0 pi)))) (if (>= m (* 2.0d0 pi)) 0.0d0 m)))

(defun %arc-entity (host center radius start end)
  (%command-entity
   host
   (list (cons 0 "ARC") (cons 8 (%current-layer-name host))
         (cons 10 (list (first center) (second center) (or (third center) 0.0d0)))
         (cons 40 radius)
         (cons 50 (%norm-angle start)) (cons 51 (%norm-angle end)))))

(defun %point-angle (center p)
  (atan (- (second p) (second center)) (- (first p) (first center))))

(defun %arc-from-center (host center start-point tokens)
  "The Center forms after CENTER and START-POINT: an end point (it only
fixes the end angle; the arc runs CCW), or Angle DEGREES (included angle,
negative = clockwise). Returns the remaining tokens."
  (let ((radius (sqrt (+ (expt (- (first start-point) (first center)) 2)
                         (expt (- (second start-point) (second center)) 2))))
        (a1 (%point-angle center start-point))
        (token (first tokens)))
    (cond
      ((%command-token-point token)
       (pop tokens)
       (%arc-entity host center radius a1 (%point-angle center (%command-token-point token))))
      ((and (%command-option-p token "l" "length") (%command-token-distance (second tokens) start-point))
       (let ((angle (%angle-of-chord (%command-token-distance (second tokens) start-point) radius)))
         (setf tokens (cddr tokens) *command-last-point* start-point)
         (if angle
             (%arc-entity host center radius a1 (+ a1 angle))
             (%note-refused-input "the length of the chord, for ARC"))))
      ((and (%command-option-p token "a" "angle")
            (%command-token-number (second tokens)))
       (let ((included (* (/ pi 180d0) (%command-token-number (second tokens)))))
         (setf tokens (cddr tokens))
         (if (minusp included)
             (%arc-entity host center radius (+ a1 included) a1)
             (%arc-entity host center radius a1 (+ a1 included))))))
    tokens))

(defun %tangent-arc (host start way end)
  "The arc from START, where its direction is WAY, to END."
  (let* ((chord (%v- end start))
         (turn (- (atan (second chord) (first chord)) (atan (second way) (first way))))
         (half (- (mod (+ turn pi) (* 2 pi)) pi)))
    (setf *command-first-point* start)
    (if (or (< (abs (sin half)) 1d-12) (zerop (%vlen chord)))
        (%note-refused-input "an arc that goes straight on")
        (let* ((radius (/ (%vlen chord) (* 2 (sin half))))
               (centre (list (- (first start) (* radius (second way))) (+ (second start) (* radius (first way)))
                             (third start)))
               (from (%point-angle centre start)) (to (%point-angle centre end)))
          (%arc-entity host centre (abs radius) (if (plusp half) from to) (if (plusp half) to from))))))

(defun %cmd-arc (host tokens)
  "ARC: three points (start, a point on the arc, end) -> an ARC entity with
CCW start/end angles (group 50/51, radians in [0, 2pi)) oriented so the
middle point lies on it. The Center forms -- C center start end|Angle deg,
and start C center end|Angle deg -- are supported too; the other keyword
forms (End, chord Length, Direction, Radius) degrade to record-only."
  (cond
    ((%command-option-p (first tokens) "c" "center" "centre")
     (let ((center (%command-token-point (second tokens)))
           (start (%command-token-point (third tokens))))
       (if (and center start)
           (%arc-from-center host center start (cdddr tokens))
           (rest tokens))))
    ((and (%command-token-point (first tokens))
          (%command-option-p (second tokens) "c" "center" "centre"))
     (let ((start (%command-token-point (first tokens)))
           (center (%command-token-point (third tokens))))
       (if center
           (%arc-from-center host center start (cdddr tokens))
           (cddr tokens))))
    ((and (%command-token-point (first tokens)) (%command-option-p (second tokens) "e" "end"))
     (let ((start (%command-token-point (first tokens))))
       (%arc-from-ends host start (cddr tokens))))
    ((and (equal (first tokens) "") (%end-to-go-on-from host))
     (pop tokens)
     (multiple-value-bind (start way) (%end-to-go-on-from host)
       (let ((end (%command-token-point (first tokens))))
         (when end
           (pop tokens)
           (%tangent-arc host start way end))
         tokens)))
    (t
     (multiple-value-bind (points tokens) (%collect-points tokens 3)
       (when (= (length points) 3)
         (destructuring-bind (p1 p2 p3) points
           (multiple-value-bind (center radius) (%circumscribe p1 p2 p3)
             (when center
               (let* ((cx (first center)) (cy (second center))
                      (a1 (atan (- (second p1) cy) (- (first p1) cx)))
                      (a2 (atan (- (second p2) cy) (- (first p2) cx)))
                      (a3 (atan (- (second p3) cy) (- (first p3) cx))))
                 (multiple-value-bind (start end)
                     (if (%ccw-between-p a1 a3 a2) (values a1 a3) (values a3 a1))
                   (%arc-entity host (list cx cy (or (third p1) 0.0d0)) radius start end)))))))
       tokens))))

(defun %wipeout-data (host points)
  "The WIPEOUT with the corners POINTS: a square, from their lowest left corner, and the corners in
it, from its middle and downwards (AutoCAD 2022, BricsCAD V25 / V27, probe-entmake-raster-2.lsp)."
  (let* ((xs (mapcar (lambda (p) (%num (first p))) points))
         (ys (mapcar (lambda (p) (%num (second p))) points))
         (left (reduce #'min xs)) (low (reduce #'min ys))
         (size (max (- (reduce #'max xs) left) (- (reduce #'max ys) low))))
    (funcall '%entmade-image host
             (append (list (cons 0 "WIPEOUT") (cons 8 (%current-layer-name host))
                           (list 10 left low 0.0d0) (list 11 size 0.0d0 0.0d0) (list 12 0.0d0 size 0.0d0)
                           (cons 280 1) (cons 71 2))
                     (loop for (x y) in (append (mapcar #'list xs ys) (list (list (first xs) (first ys))))
                           collect (list 14 (- (/ (- x left) size) 0.5d0) (- 0.5d0 (/ (- y low) size)) 0.0d0)))
             "AcDbWipeout")))

(defun %cmd-wipeout (host tokens)
  "WIPEOUT: the corners until RETURN, or Polyline: a closed polyline of straight sides and whether
to erase it. The Frames form is consumed."
  (flet ((make (points)
           (when (and (<= 3 (length points))
                      (or (/= (first (first points)) (first (second points)))
                          (/= (second (first points)) (second (second points)))))
             ;; the command makes the settings, ENTMAKE only on AutoCAD (probe-bare-objects.lsp)
             (funcall '%ensure-raster-variables host :wipeout)
             (%command-entity host (%wipeout-data host points)))))
    (let ((token (first tokens)))
      (cond
        ((%command-option-p token "f" "frames")
         (pop tokens)
         (when (stringp (first tokens)) (pop tokens)) ; ON/OFF
         tokens)
        ((%command-option-p token "p" "polyline")
         (multiple-value-bind (polyline pick rest) (funcall '%take-pick host (rest tokens))
           (declare (ignore pick))
           (let* ((data (and polyline (entity-handle-data polyline)))
                  (erase (%command-option-p (first rest) "y" "yes")))
             (when (stringp (first rest)) (pop rest))
             (when (and polyline (eq :lwpolyline (entity-handle-kind polyline))
                        (logtest 1 (%group data 70 0))
                        (notany (lambda (pair) (and (eql 42 (car pair)) (/= 0 (cdr pair)))) data)
                        (make (%group-points data 10))
                        erase)
               (%erase-entity-and-run host polyline))
             rest)))
        (t (multiple-value-bind (points rest) (%collect-points tokens)
             (make points)
             rest))))))

;;; MIRROR — reflect a selection across a line; optionally erase the source.

(defun %cmd-mirror (host tokens)
  "MIRROR: object selection, RETURN, two mirror-line points, then the
Delete-source answer (Yes/No; RETURN is No). Clones the selection reflected
across the line, or moves it there when the source is deleted."
  (multiple-value-bind (entities tokens) (%command-selection host tokens)
    (let ((p1 (%command-token-point (first tokens))))
      (when p1
        (pop tokens)
        (let ((p2 (%command-token-point (first tokens))))
          (when p2
            (pop tokens)
            ;; nothing is made before the answer
            (when (%note-input-end (first tokens)) (return-from %cmd-mirror tokens))
            (let* ((delete-source
                     (and (%command-option-p (first tokens) "y" "yes")
                          (progn (pop tokens) t))))
              (when (and (not delete-source)
                         (or (equal (first tokens) "") (%command-option-p (first tokens) "n" "no")))
                (pop tokens))
              (let ((motion (%reflection p1 (%cross-product (%command-direction '(0 0 1)) (%v- p2 p1)))))
                (dolist (entity (if delete-source entities (funcall '%hatches-first entities)))
                  (if delete-source
                      ;; the same entities, on the other side
                      (%move-entity host entity motion :mirror-text (%mirror-text-p host))
                      (%copy-moved host entity motion :mirror-text (%mirror-text-p host) :in-command t)))))))))
    tokens))

;;; INSERT — a block reference.

(defun %cmd-insert (host tokens)
  "INSERT / -INSERT: block name or drawing file, insertion point, then optional X/Y/Z scale and
rotation numbers (RETURN-defaults skipped) -> an INSERT entity (group
2/10/41/42/43/50), whose scales are converted from the units of the block to
those of the drawing. A block with ATTDEFs gets its ATTRIBs, with one answer for
each when ATTREQ is on. For another block, unknown perhaps, the tokens that look
like attribute values are consumed so the driven sequence keeps flowing."
  (let ((name (%plain-string-token (first tokens))))
    (unless (and name (%command-name (first tokens))
                 (not (%command-option-p name "?")))
      (return-from %cmd-insert tokens))
    (pop tokens)
    ;; a file: its block is there even if the insertion is cancelled
    (setf name (%insert-command-block host name))
    (unless name (return-from %cmd-insert '()))
    (%insert-named-block host name tokens)))

(defvar *insert-in-rows* nil "Whether INSERT asks for rows and columns: MINSERT.")

(defun %take-rows-and-columns (tokens)
  "(values GROUPS TOKENS) of the rows and columns of MINSERT and their distances, or of the two corners of a cell. One row
and one column are an insert without any. (BricsCAD V26, probe-more-commands-6.lsp)"
  (flet ((number-or (default)
           (let ((number (%command-token-number (first tokens))))
             (cond (number (pop tokens) number)
                   ((equal (first tokens) "") (pop tokens) default)
                   (t default)))))
    (let* ((rows (max 1 (round (number-or 1)))) (columns (max 1 (round (number-or 1)))) (height 0.0d0) (width 0.0d0))
      (when (or (< 1 rows) (< 1 columns))
        (let ((from (and (< 1 rows) (< 1 columns) (not (%command-token-number (first tokens)))
                         (%command-token-point (first tokens)))))
          (if from
              (let ((to (%command-token-point (second tokens))))
                (setf tokens (cddr tokens))
                (when to (setf width (- (first to) (first from)) height (- (second to) (second from)))))
              (setf height (if (< 1 rows) (number-or 1.0d0) 0.0d0)
                    width (if (< 1 columns) (number-or 1.0d0) 0.0d0)))))
      (values (if (= 1 rows columns)
                  '()
                  (list (cons 70 columns) (cons 71 rows) (cons 44 (%num width)) (cons 45 (%num height))))
              tokens))))

(defun %cmd-minsert (host tokens)
  (let ((*insert-in-rows* t)) (%cmd-insert host tokens)))

(defun %insert-named-block (host name tokens)
  "What INSERT asks once it knows the block NAME."
  (progn
    (let ((point nil) (preset '()) (preset-rotation nil))
      ;; Scale, X, Y, Z and Rotate before the point
      (loop
        (let ((axes (cond ((%command-option-p (first tokens) "s" "scale") '(:x :y :z))
                          ((%command-option-p (first tokens) "x") '(:x))
                          ((%command-option-p (first tokens) "y") '(:y))
                          ((%command-option-p (first tokens) "z") '(:z)))))
          (cond ((and axes (%command-token-number (second tokens)))
                 (dolist (axis axes) (setf (getf preset axis) (%command-token-number (second tokens)))))
                ((and (%command-option-p (first tokens) "r" "rotate") (%command-token-number (second tokens)))
                 (setf preset-rotation (%command-token-number (second tokens))))
                (t (return)))
          (setf tokens (cddr tokens))))
      (setf point (%command-token-point (first tokens)))
      (unless point (return-from %insert-named-block tokens))
      (pop tokens)
      ;; optional scales + rotation: consume up to three leading numbers,
      ;; skipping RETURN defaults; stop at the first attribute value / command.
      (flet ((next-number (default)
               (cond ((and (stringp (first tokens)) (equal (first tokens) ""))
                      (pop tokens) default)
                     ((%command-token-number (first tokens))
                      (%command-token-number (pop tokens)))
                     (t default))))
        (let* ((corner (cond (preset nil)
                             ((%command-option-p (first tokens) "c" "corner")
                              (pop tokens) (%command-token-point (pop tokens)))
                             ((and (%command-token-point (first tokens))
                                   (find #\, (first tokens)))
                              (%command-token-point (pop tokens)))))
               (spatial (and (not preset) (not corner) (%command-option-p (first tokens) "xyz") (pop tokens) t))
               (way (and corner (%v- corner point)))
               (xscale (cond (way (if (zerop (first way)) 1.0d0 (first way)))
                             (preset (getf preset :x 1.0d0))
                             (t (next-number 1.0d0))))
               (yscale (cond (way (if (zerop (second way)) 1.0d0 (second way)))
                             (preset (getf preset :y 1.0d0))
                             (t (next-number xscale))))
               (zscale (cond (spatial (next-number xscale)) (preset (getf preset :z 1.0d0)) (t xscale)))
               (rotation (cond (preset-rotation)
                               ((and (not (%command-token-number (first tokens)))
                                     (%command-token-point (first tokens)))
                                (* (/ 180 pi) (%point-angle point (%command-token-point (pop tokens)))))
                               (t (next-number 0.0d0))))
               (attreq (let ((c (ignore-errors (cador-sysvar host "ATTREQ"))))
                         (or (null c) (not (eql (sysvar-cell-value c) 0)))))
               (grid (when *insert-in-rows*
                       (multiple-value-bind (groups rest) (%take-rows-and-columns tokens)
                         (setf tokens rest)
                         groups))))
          (let ((attdefs (%block-attdefs host name))
                ;; a corner is in the units of the drawing
                (factor (if corner 1 (%insertion-factor host name))))
            (when attdefs
              ;; as many answers as questions: the constant attributes and the
              ;; preset ones have none; an empty answer is the default value
              (return-from %insert-named-block
                (let ((texts (loop for attdef in attdefs
                                   for flags = (or (%entity-group-value attdef 70) 0)
                                   collect (and attreq
                                                (not (logtest 8 flags))
                                                (%line-token (first tokens))
                                                (not (%explicit-command-token-p
                                                      (first tokens)))
                                                (let ((answer (pop tokens)))
                                                  (and (string/= answer "") answer))))))
                  (let ((ename (%place-block host name point
                                             (* factor xscale) (* factor yscale) (* factor zscale)
                                             (* (coerce rotation 'double-float) (/ pi 180.0d0))
                                             :layer (%current-layer-name host) :texts texts)))
                    (when (and ename grid)
                      (let ((entity (cador-find-entity-by-handle host (ename->handle ename 'command host))))
                        (setf (entity-handle-data entity)
                              (append (substitute-if (cons 100 "AcDbMInsertBlock")
                                                     (lambda (pair) (equal pair '(100 . "AcDbBlockReference")))
                                                     (entity-handle-data entity))
                                      grid))))
                    (when (and ename *command-ucs*)
                      (%move-entity host (cador-find-entity-by-handle
                                          host (ename->handle ename 'command host))
                                    (funcall '%frame-motion *command-ucs*))))
                  tokens)))
            (%command-entity
             host
             ;; no 66: neither product lists one for an INSERT without attributes
             (list* (cons 0 "INSERT")
                   (cons 100 "AcDbEntity") (cons 100 (if grid "AcDbMInsertBlock" "AcDbBlockReference"))
                   (cons 8 (%current-layer-name host))
                   (cons 2 name) (cons 10 (copy-list point))
                   (cons 41 (* factor xscale)) (cons 42 (* factor yscale)) (cons 43 (* factor zscale))
                   (cons 50 (* (coerce rotation 'double-float) (/ pi 180.0d0)))
                   grid)))
          ;; consume trailing attribute values (up to RETURN / the next command)
          (when (and attreq (not *insert-in-rows*))
            (loop
              (let ((token (first tokens)))
                (cond ((or (null tokens) (eq token +input-end+)) (return))
                      ((equal token "") (pop tokens) (return))
                      ((%explicit-command-token-p token) (return))
                      ((%command-token-point token) (return))
                      ((%plain-string-token token) (pop tokens))
                      (t (return))))))))))
  tokens)

;;; LAYER / LINETYPE — symbol-table maintenance.

(defun %ensure-layer (host name)
  (unless (cador-find-table-record host :layer name)
    (cador-add-table-record
     host (make-symbol-table-record
           :kind :layer :name name
           :data (list* (cons 0 "LAYER") (cons 2 name) (cons 70 0)
                        (cons 62 7) (cons 6 "Continuous")
                        ;; the layer of the dimensions' points is never plotted
                        (when (equalp name "Defpoints") (list (cons 290 0)))))))
  name)

(defun %name-for-command (text &key trim)
  "The name TEXT that a command is given for a new record, or NIL, noted, when no record can have it. BricsCAD, or both with TRIM, leave
out the blanks around it (probe-valid-names.lsp and -2)."
  (let ((name (if (or trim (%bricscad-p)) (string-trim " " text) text)))
    (cond ((or (%refused-record-name-p name) (char= #\* (char name 0)) (and (< 255 (length name)) (eq :autocad (%current-product))))
           (%note-refused-input "~A, which cannot be a name" text)
           nil)
          (t name))))

(defun %layer-color-number (token)
  "The ACI number -LAYER's Color option TOKEN names (1-255, or a standard
colour name: red yellow green cyan blue magenta white), or NIL."
  (let ((n (ignore-errors (parse-integer token))))
    (if (and n (<= 1 n 255))
        n
        (let ((i (position (%value-word token)
                           '("red" "yellow" "green" "cyan" "blue" "magenta" "white")
                           :test #'string-equal)))
          (and i (1+ i))))))

(defun %ensure-linetype (host name)
  (unless (cador-find-table-record host :ltype name)
    (cador-add-table-record
     host (make-symbol-table-record
           :kind :ltype :name name
           :data (list (cons 0 "LTYPE") (cons 2 name) (cons 70 0)
                       (cons 3 "") (cons 72 65) (cons 73 0)
                       (cons 40 0.0d0)))))
  name)

(defun %cmd-linetype (host tokens)
  "LINETYPE / -LINETYPE: Load creates an :ltype record (its definition file is
ignored — cador has none); Set sets CELTYPE; Create is consumed. The loop
ends at RETURN."
  (loop
    (let ((token (first tokens)))
      (cond
        ((null tokens) (return))
        ((equal token "") (pop tokens) (return))
        ((%command-option-p token "l" "load")
         (pop tokens)
         (when (%plain-string-token (first tokens))
           (let ((n (pop tokens)))
             (%ensure-linetype host n)
             ;; its file; RETURN for the usual one
             (when (stringp (first tokens)) (pop tokens)))))
        ((%command-option-p token "s" "set")
         (pop tokens)
         (when (%plain-string-token (first tokens))
           (cador-set-sysvar host "CELTYPE" (pop tokens))))
        ((%command-option-p token "c" "create")
         (pop tokens)
         (when (%plain-string-token (first tokens)) (pop tokens)))
        (t (return)))))
  tokens)

(defun %cmd-recognised-noop (host tokens)
  "ZOOM / PEDIT / BREAK / BROWSER / SHELL: recognised so the dispatch
keeps flowing, but with no model-space effect. ZOOM is viewport
context (cador is model-only); BROWSER/SHELL launch external processes
(no-ops headless); PEDIT/BREAK are edit paths whose geometry is deferred
(schms-call-inventory §9). Swallows the command's remaining input line."
  (declare (ignore host))
  (%consume-through-return tokens))

;;; --- The command table --------------------------------------------
;;;
;;; Command name -> handler (HOST TOKENS) -> remaining TOKENS. Each
;;; spelling is registered explicitly: a leading "-" names a distinct
;;; console form, never a modifier (see %COMMAND-NAME). On this TUI-only
;;; host a dialog command and its "-" console form project onto the same
;;; console grammar, so both spellings run one handler.

(defvar *cador-commands* (make-hash-table :test #'equal)
  "Upcased command name -> handler function (HOST TOKENS) returning the
tokens it did not consume.")

(defun define-cador-command (names handler)
  "Register HANDLER under every spelling in NAMES (a string or a list)."
  (dolist (name (if (listp names) names (list names)))
    (setf (gethash (string-upcase name) *cador-commands*) handler))
  names)

(defparameter *autocad-commands* '("SCALETEXT" "JUSTIFYTEXT" "-LAYMRG" "-LAYDEL" "-IMAGE" "-IMAGEADJUST" "-LWEIGHT" "-ATTEDIT" "BLEND" "3DALIGN" "-MLEDIT" "BSAVE" "MEASUREGEOM" "DIMJOGLINE" "-DIMINSPECT" "SECTIONPLANEJOG"
    "HATCHSETBOUNDARY" "HATCHSETORIGIN" "BREAKATPOINT" "PLANESURF" "THICKEN" "FILLETEDGE"
    "CHAMFEREDGE" "OFFSETEDGE" "NCOPY" "VIEWGO" "BREP" "3DMOVE" "3DSCALE" "MREDO" "GROUPEDIT" "BLIPMODE"
    "ISODRAFT" "CVADD" "CVREMOVE" "PRESSPULL" "MESH" "MESHSMOOTH" "MESHSMOOTHMORE" "MESHSMOOTHLESS" "MESHREFINE" "MESHCREASE" "MESHUNCREASE" "MESHCAP" "MESHCOLLAPSE" "MESHEXTRUDE" "MESHMERGE" "MESHSPIN" "MESHSPLIT"
    "SURFOFFSET" "SURFTRIM" "SURFSCULPT" "SURFPATCH" "-EXPORT")
  "The commands of the engine that BricsCAD V25 and V27 do not know (probe-more-commands.lsp, probe-image-and-clip.lsp).")

(defparameter *bricscad-commands* '("-IMAGEATTACH" "CONNECT" "LCONNECT" "INSERTALIGNED"
    "DMSTRETCH" "DMTWIST" "TCONNECT" "SELECTALIGNEDSOLIDS" "SELECTALIGNEDFACES" "SELECTCONNECTEDSOLIDS" "SELECTCONNECTEDFACES" "DMSELECTEDGES"
    "DMREVOLVE" "WCLOSE" "CONVTOMESH" "-GRADIENT" "-BLOCKREPLACE" "-BLOCKTOXREF"
    "3D" "AI_BOX" "AI_WEDGE" "AI_PYRAMID" "AI_CONE" "AI_CYLINDER" "AI_SPHERE" "AI_DISH" "AI_DOME" "AI_TORUS" "DISH" "DOME"
    "AI_RULESURF" "AI_TABSURF" "AI_REVSURF" "AI_EDGESURF" "DELEDATA" "COPYEDATA" "MOVEEDATA"
    "FITLINE" "FITARC" "XFACES" "MAPTRIM" "DIMLEADER" "DIMSTYLESET"
    "DMEXTRUDE" "DMMOVE" "DMROTATE" "DMDELETE" "DMTHICKEN" "DMPUSHPULL" "DMFILLET" "DMCHAMFER" "DRAG"
    "ENDPOINT" "MIDPOINT" "CENTER" "NODE" "QUADRANT" "INTERSECTION" "3DINTERSECTION" "INSERTION" "PERPENDICULAR" "TANGENT"
    "NEAREST" "GCENTER" "APPARENT" "2DINTERSECTION" "EXTENSION" "PARALLEL" "NONE"
    "-FLATSHOT" "ALIGNSPACE" "MVSETUP" "UNDOENT" "ZVERTEX" "ZMIDPOINT" "ZCENTER" "ZKNOT" "ZPERPENDICULAR" "ZNEAREST" "ZNONE")
  "The commands of the engine that AutoCAD does not have.")

(defun %command-of-product-p (name)
  "Whether the product of the dialect has the command NAME of the engine. Reports one of a single product."
  (flet ((among (names) (member name names :test #'string-equal))
         (report (autocad bricscad)
           (%report-edit-option (concatenate 'string "the command " name) autocad bricscad)))
    (cond ((among *autocad-commands*)
           (report "it runs" "an unknown command")
           (not (eq :bricscad (%current-product))))
          ;; BricsCAD V25 has neither (probe-fit-commands.lsp, probe-solid-profiles-3.lsp)
          ((and (member name '("MODEL" "-FLATSHOT") :test #'string-equal)
                (eq :bricscad (%current-product)) (< (or (%current-dialect-version) 27) 26))
           nil)
          ((among *bricscad-commands*)
           (report "an unknown command" "it runs")
           (not (eq :autocad (%current-product))))
          (t t))))

(defun %command-handler (host name)
  "The function of the command NAME: one of the engine, or the one of a system variable."
  (or (gethash name *cador-commands*)
      (and (not (%registered-lisp-command host name)) (funcall '%sysvar-command host name))))

(defun cador-command-names ()
  "Every command name the engine runs or recognises, sorted."
  (sort (loop for name being the hash-keys of *cador-commands* collect name)
        #'string<))

(define-cador-command "LINE"   '%cmd-line)
(define-cador-command "CIRCLE" '%cmd-circle)
(define-cador-command '("TEXT" "-TEXT" "DTEXT") '%cmd-text)
(define-cador-command '("ATTDEF" "-ATTDEF") '%cmd-attdef)
(define-cador-command "3DFACE" '%cmd-3dface)
(define-cador-command "DONUT"  '%cmd-donut)
(define-cador-command "SOLID"  '%cmd-solid)
(define-cador-command "ERASE"  '%cmd-erase)
(define-cador-command "MOVE"   '%cmd-move)
(define-cador-command '("BLOCK" "-BLOCK") '%cmd-block)
;; The 14 SCHMS-driven commands (schms-call-inventory section 9).
(define-cador-command "ARC"     '%cmd-arc)
(define-cador-command "WIPEOUT" '%cmd-wipeout)
(define-cador-command "MIRROR"  '%cmd-mirror)
(define-cador-command '("INSERT" "-INSERT")     '%cmd-insert)
(define-cador-command "MINSERT" '%cmd-minsert)
(define-cador-command '("LAYER" "-LAYER")       '%cmd-layer)
(define-cador-command '("LINETYPE" "-LINETYPE") '%cmd-linetype)
;; Recognised, but model-only no-ops (coordinate context /
;; external process / deferred edit): consume the input line and keep
;; flowing.
(define-cador-command '("BROWSER" "SHELL")
                      '%cmd-recognised-noop)
;; Core-now commands (alref Phase 4 S1) whose subject the headless model
;; does not hold: a palette or dialog (PROPERTIES, MLSTYLE), raster /
;; PDF underlay / online-map / point-cloud data (IMAGE*, CLIPIT,
;; -PDFIMPORT, GEOMAPIMAGE*, POINTCLOUDCROP) and freehand pointer input
;; (SKETCH). Recognised, so a driven sequence keeps flowing.
(define-cador-command '("PROPERTIES" "MLSTYLE"
                        "IMAGEADJUST" "IMAGEEDIT" "CLIPIT"
                        "-PDFIMPORT"
                        "GEOMAPIMAGE" "GEOMAPIMAGEUPDATE" "POINTCLOUDCROP"
                        "SKETCH")
                      '%cmd-recognised-noop)
;; S2: CDORDER is not made (DRAWORDER, TEXTTOFRONT and HATCHTOBACK are, in command-draw-order.lisp).
(define-cador-command "CDORDER"
                      '%cmd-recognised-noop)

(defun %signal-command-event (reaction name)
  "Notify the command reactors (and editor reactors) of the current
document: REACTION with the argument list (\"NAME\"). Measured on AutoCAD
2022 (accoreconsole and GUI) and BricsCAD V25.2, 2026-12-18: a (command
\"_LINE\" ...) fires :vlr-commandWillStart then :vlr-commandEnded, each
with (\"LINE\"); cador signalled no command event before."
  (%signal-reaction :command reaction
                    (clautolisp.autolisp-runtime:make-autolisp-string name)))

(defun %reactors-listen-p (document kind)
  "True when a reactor of DOCUMENT, or of the application, takes events of KIND."
  (flet ((listens-p (reactor)
           (clautolisp.autolisp-runtime:reactor-receives-kind-p reactor kind)))
    (or (some #'listens-p (clautolisp.autolisp-runtime:all-document-reactors document))
        (let ((session (ignore-errors
                        (clautolisp.autolisp-runtime:evaluation-context-session
                         (clautolisp.autolisp-runtime:current-evaluation-context)))))
          (and session
               (some #'listens-p
                     (clautolisp.autolisp-runtime:all-application-reactors session)))))))

(defun %signal-reaction (kind reaction &rest args)
  "Notify the reactors of KIND of the current document: REACTION with ARGS."
  (let ((document (ignore-errors (current-document))))
    (when document
      (clautolisp.autolisp-runtime:signal-document-event document kind reaction args)))
  nil)

(defun %call-with-save-events (host drawing path function)
  "Call FUNCTION, which writes DRAWING to PATH, between :vlr-beginSave and
:vlr-saveComplete, each with (DATABASE PATH) -- when DRAWING is the current
document's. Measured 2026-12-23 on AutoCAD 2022, BricsCAD V25.2 and V27.1 for
QSAVE, Document.Save and Document.SaveAs (probe-activex-step1.lsp)."
  (let ((document (and (eq drawing (cador-active-drawing host))
                       (equal (cador-active-document-key host)
                              (cador-current-document-key host))
                       (ignore-errors (current-document)))))
    (flet ((note (reaction)
             (when document
               (%signal-reaction
                :dwg reaction (%database-argument host document t)
                (clautolisp.autolisp-runtime:make-autolisp-string
                 (namestring (merge-pathnames path (uiop:getcwd))))))))
      (note :vlr-beginsave)
      (multiple-value-prog1 (funcall function)
        (note :vlr-savecomplete)))))

(defmacro %embed-command-names (file)
  "The command names of FILE (relative to this source file), read at compile
time."
  (with-open-file (in (merge-pathnames file (or *compile-file-truename* *load-truename*))
                      :external-format :utf-8)
    (with-standard-io-syntax
      (let ((*read-eval* nil))
        `',(read in)))))

(defparameter *inventoried-commands*
  (let ((table (make-hash-table :test #'equal)))
    (dolist (name (%embed-command-names "../data/cad-commands.sexp") table)
      (setf (gethash name table) t)))
  "The names of the commands of the specification's inventory, most of which
cador does not have (scripts/command-names-to-cador.py).")

(defun %autocad-knows-command-p (host name)
  "True when NAME, a command name without its prefixes, may be a command of
AutoCAD: it is in the inventory, which does not tell reliably which product
has it, or GETCNAME answers for it, in either language."
  (or (gethash name *inventoried-commands*)
      (ignore-errors (host-getcname host name))
      (ignore-errors (host-getcname host (concatenate 'string "_" name)))))

(defun %refuse-unknown-command-s (host token name)
  "Under an AutoCAD dialect, the error of a COMMAND-S whose command TOKEN is
none of AutoCAD's: \"Erreur inconnue de (command-s).\" on AutoCAD 2022, where
COMMAND returns nil (deferred-error-catalogue-command, case 389). A command
that AutoCAD has and cador has not is no error: the notice says it."
  (when (and clautolisp.autolisp-runtime:*command-synchronous-p*
             (not (%autocad-knows-command-p host name))
             (progn
               (clautolisp.autolisp-runtime:report-vendor-divergence
                "command-refused" "COMMAND-S" "a name that is no command" "an error" "nil")
               (eq :autocad (%current-product))))
    (clautolisp.autolisp-runtime:signal-autolisp-runtime-error
     :invalid-command-argument
     "COMMAND-S: unknown command ~A."
     token)))

(defun %execute-command-tokens (host tokens)
  "Interpret TOKENS, which may go on with the command the last call left open."
  ;; each token its own object: see *COMMAND-POINTS*
  (setf tokens (mapcar (lambda (token) (if (stringp token) (copy-seq token) token)) tokens)
        *options-taken* '())
  (if (or (plusp *cador-command-nesting*)
          clautolisp.autolisp-runtime:*command-synchronous-p*)
      (%execute-token-list host tokens)
      (let ((open (shiftf (cador-open-command host) nil)))
        (if (and tokens open
                 (not (and (stringp (first tokens))
                           (%explicit-command-token-p (string-left-trim "_" (first tokens)))))
                 (%run-can-go-on-p host open))
            (%go-on-with-command host open tokens)
            (progn
              (when open
                (%back-where-it-began host open)
                (%signal-command-event :vlr-commandcancelled (run-name open)))
              (%execute-token-list host tokens)))))
  nil)

(defun %execute-token-list (host tokens)
  "Interpret TOKENS — one HOST-COMMAND call's normalized sequence —
executing the drawing commands the engine knows, and the LISP commands
registered with vlax-add-cmd; the first unknown command name stops
interpretation (the sequence stays recorded on the command log either way).
An engine command never signals (a CAD rejects bad input to COMMAND without a
LISP error), but for a COMMAND-S that starts with a name AutoCAD does not know
(%REFUSE-UNKNOWN-COMMAND-S); a LISP command's own errors propagate. An engine command that
fails, and an unknown command, are reported on the console with a `; cador:'
notice (subject to CMDECHO, as the echo is) instead of vanishing: either is
clautolisp declining what the program asked for (cador-4 slice 4)."
  (loop with first = tokens
        with continued = *continued-tokens*
        with *command-text* = '()
        while tokens
        do (let* ((refused (%bare-international-name host (first tokens)))
                  (name (%resolve-command-name host (%command-name (first tokens))))
                  (handler (and name (not refused) (not (funcall '%undefined-command-p host (first tokens) name))
                                (%command-handler host name)
                                (%command-of-product-p name) (%command-handler host name)))
                  (lisp (and name (not refused) (not handler)
                             (%registered-lisp-command host name)))
                  (run (and (or handler lisp) (zerop *cador-command-nesting*)
                            (%start-run host name tokens lisp)))
                  (layers (and handler (zerop *cador-command-nesting*) (funcall '%layer-state host))))
             (cond (handler
                    (unless (and run (run-again-p run)) (%signal-command-event :vlr-commandwillstart name))
                    (setf *command-text* '())
                    (multiple-value-bind (rest ok modified refused-input)
                        (let ((*pending-modified-entities* '())
                              (*command-run* run)
                              (*command-version* (if (zerop *cador-command-nesting*) (%version-for run) *command-version*))
                              (clautolisp.drawing:*handle-log* (if run (list :log) clautolisp.drawing:*handle-log*))
                              (*command-copies* '())
                              (*command-erased* '())
                              (*command-clones* '())
                              (*command-moved-hatches* '())
                              (*command-input-refused* nil)
                              (*command-in-words* (funcall '%command-in-words host name)))
                          (multiple-value-bind (rest ok)
                              (handler-case (values (let ((*cador-command-nesting*
                                                            (1+ *cador-command-nesting*)))
                                                      (funcall '%call-in-ucs host name
                                                               (lambda ()
                                                                 (prog1 (funcall '%call-without-snap-words host name (rest tokens)
                                                                                 (lambda (given)
                                                                                   (%rest-after-command
                                                                                    (funcall handler host
                                                                                             (if run
                                                                                                 (append given (list +input-end+))
                                                                                                 given)))))
                                                                   (when *command-copies*
                                                                     (funcall '%copy-groups host
                                                                              (reverse *command-copies*)))
                                                                   (funcall '%settle-hatches host name)))))
                                                    t)
                                (error (condition)
                                  (%command-notice host "~A failed: ~A" name condition)
                                  (values nil nil)))
                            (when run
                              (when (run-again-p run)
                                (%settle-own-entities run (unless (and (%bricscad-p) (string-equal "PLINE" name))
                                                            *settle-own*)))
                              (%settle-polyline host run)
                              (%note-made run clautolisp.drawing:*handle-log*))
                            (values rest ok *pending-modified-entities*
                                    *command-input-refused*)))
                      (when (and ok continued)
                        ;; the first command alone goes on
                        (let ((new (shiftf continued nil)))
                          (when (or (and (<= (length new) (length rest))
                                         (not (and run (run-wants-more run))))
                                    (and (%known-command-token-p host (first new))
                                         (not (member (first new) *options-taken*))
                                         ;; COMMAND gives an entity as its handle, such as 3D
                                         (not (and (stringp (first new)) (safe-find-entity (cador-active-drawing host) (first new))))))
                            (throw 'not-continued run))))
                      ;; each entity the command changed, once, before it ends
                      (dolist (entity (reverse modified))
                        (%signal-entity-modified entity))
                      (when layers (funcall '%note-layer-state host name layers))
                      (unless (and ok (%run-stays-open-p host run))
                        (%write-command-text host)
                        (%signal-command-event (if ok :vlr-commandended :vlr-commandfailed) name))
                      ;; Cases 392, 397, 399: BricsCAD goes on and returns nil.
                      (when (and refused-input
                                 clautolisp.autolisp-runtime:*command-synchronous-p*)
                        (clautolisp.autolisp-runtime:report-vendor-crash
                         "COMMAND-S" refused-input :autocad "AutoCAD crashes"))
                      (unless ok (return))
                      ;; it left what it took unread: it wants more after that
                      (when (and run (run-wants-more run)) (setf rest '()))
                      (when (and run (null rest)) (%close-run host run))
                      (setf tokens rest)))
                   ;; A LISP command: its own errors are the program's to see.
                   (lisp (%signal-command-event :vlr-commandwillstart name)
                         (setf tokens (let ((*cador-command-nesting*
                                              (1+ *cador-command-nesting*)))
                                        (%run-lisp-command host lisp (rest tokens))))
                         (%signal-command-event :vlr-commandended name))
                   (refused
                    (%command-notice host "unknown command ~A (its name here is ~A; ~
                                           _~A forces the international name)"
                                     name refused name)
                    (%unknown-command-errno)
                    (return))
                   (t
                    (when name
                      (%command-notice host "unknown command ~A" name)
                      (%unknown-command-errno)
                      (when (eq tokens first)
                        (%refuse-unknown-command-s host (first tokens) name)))
                    (return)))))
  nil)

(defun %unknown-command-errno ()
  "Under a BricsCAD dialect, ERRNO -2 for an unknown command name: COMMAND
and COMMAND-S of \"_NOSUCHCMD\" leave it on BricsCAD V27.1.07 en_US
(deferred-error-catalogue-command, cases 389 / 389b). AutoCAD unmeasured
there (COMMAND-S signals)."
  (when (eq :bricscad (%current-product))
    (ignore-errors (clautolisp.autolisp-runtime:set-autolisp-errno -2))))

(defun %bare-international-name (host token)
  "The local name of the engine command TOKEN names in its international
form WITHOUT the _ prefix, when the session's locale calls that command
otherwise (\"LINE\" under fr_FR -> \"LIGNE\"); NIL when TOKEN is accepted.

Measured on BricsCAD V27.1.05 fr_FR (2026-12-13,
deferred-aliases-more-locales): (command \"LINE\" ...) draws nothing
\(\"Impossible de reconnaître la commande\"), (command \"_LINE\" ...) and
\(command \"LIGNE\" ...) draw the line; on V27.1.07 en_US, LINE draws and
LIGNE does not. A bare name is read as a local name: an international one
is refused where its local name is another word (pjb, 2026-12-13: programs
use _LINE, not LINE, under fr_FR). Accepted: a _-prefixed token, a command
named alike in both languages (ZOOM), a command the locale's GETCNAME table
does not hold, a local name, a keyboard alias, a LISP command."
  (let ((name (%command-name token)))
    (and name
         (not (find #\_ token :end (or (position-if-not (lambda (c) (find c "._")) token)
                                       (length token))))
         (gethash name *cador-commands*)
         (not (%registered-lisp-command host name))
         ;; NAME is not itself the local name of some command
         (null (ignore-errors (host-getcname host name)))
         (let ((local (ignore-errors
                       (host-getcname host (concatenate 'string "_" name)))))
           (and (stringp local)
                (not (string-equal local name))
                local)))))

(defun %command-notice (host control &rest arguments)
  "Print `; cador: <message> -- the rest of the command sequence is ignored.'
on HOST's console when the command echo is on."
  (let ((sink (cador-prompt-output host)))
    (when (%cador-cmdecho-on-p host)
      (cador-console-write
       host sink
       (format nil "; cador: ~? -- the rest of the command sequence is ignored.~%"
               control arguments)
       :fresh-line t))))

(defun %resolve-command-name (host name)
  "NAME -- a command token's name, upcased, its . and _ prefixes stripped --
as the engine knows it: NAME itself when the engine or a LISP command has it;
else the command a keyboard alias of the session stands for
\(HOST-COMMAND-ALIASES: \"L\" -> \"LINE\", \"LIGNE\" under fr_FR); a local
command name, NAME or the alias's, goes to its international one through
GETCNAME (\"LIGNE\" -> \"LINE\"). NAME unchanged when none of them is a
command (the caller reports it unknown); NIL stays NIL.

Measured on BricsCAD V27.1.07 en_US and V27.1.05 fr_FR (2026-12-13,
deferred-aliases-more-locales): COMMAND, COMMAND-S and VL-CMDF accept a
keyboard alias as the command name, bare or prefixed (\"L\", \"_L\", \"._L\",
\"C\", \"REC\"), and the local name (\"LIGNE\" under fr_FR); an alias is not
a GETCNAME name (GETCNAME of \"L\" is nil).

AutoCAD 2022 fr in the GUI, its acad.pgp loaded (409 aliases, REC ->
RECTANG among them), refuses them (al-gui / al3 probes, 2026-12-21): COMMAND
and VL-CMDF of \"L\", \"_L\", \"._L\", \"C\", \"REC\" draw nothing, COMMAND-S
is the error \"Erreur inconnue de (command-s).\"; \"RECTANG\", \"_RECTANG\",
\"LIGNE\", \"_LINE\" draw. So under the AutoCAD dialects the alias step is
skipped: an alias is typed input only (the cadtui command line resolves it
itself, CAD-COMMAND-LINE-SOURCE)."
  (flet ((known-p (n)
           (or (%command-handler host n) (%registered-lisp-command host n)))
         (international (n)
           (let ((other (ignore-errors (host-getcname host n))))
             (and (stringp other)
                  (> (length other) 1)
                  (char= #\_ (char other 0))
                  (string-upcase (subseq other 1))))))
    (if (or (null name)
            (and (known-p name)
                 ;; PRESSPULL, a command of AutoCAD, is an alias on BricsCAD
                 (not (and (eq (%current-product) :bricscad) (member name *autocad-commands* :test #'string-equal)))))
        name
        (let* ((autocad (eq (%current-product) :autocad))
               (aliased (cdr (assoc name (ignore-errors (host-command-aliases host))
                                    :test #'string-equal)))
               (target (and (stringp aliased)
                            (string-upcase (string-left-trim "._" aliased))))
               (local (or target name))
               (international (international local)))
          (when (and target (known-p target))
            (clautolisp.autolisp-runtime:report-vendor-divergence
             "command-alias"
             (if clautolisp.autolisp-runtime:*command-synchronous-p* "COMMAND-S" "COMMAND")
             (format nil "~A, an alias of ~A" name target)
             (if (known-p name) "a command of its own" "no command") "the command"))
          (when autocad
            (setf target nil
                  local name
                  international (international name)))
          (cond ((and target (known-p target)) target)
                ((and international (known-p international)) international)
                (t name))))))

(defun %registered-lisp-command (host name)
  "The function of the LISP command NAME registered with vlax-add-cmd (by
its global or local name), or NIL. As on the vendors, a C: function is a
command for COMMAND only once registered."
  (loop for entry in (cador-registered-commands host)
        when (and (eq (first entry) :cmd)
                  (or (string-equal name (second entry))
                      (string-equal name (third entry))))
          return (fourth entry)))

(defun %run-lisp-command (host function tokens)
  "Run the LISP command FUNCTION with TOKENS as its pending input (its
get* / entsel / ssget calls consume them); return the tokens it left, which
go on as further commands."
  (let ((saved (cador-pending-input host))
        (*cador-in-lisp-command* t))
    (setf (cador-pending-input host) tokens)
    (unwind-protect
         (progn
           (clautolisp.autolisp-runtime:call-autolisp-function
            (clautolisp.autolisp-runtime:resolve-autolisp-function-designator function))
           (cador-pending-input host))
      (setf (cador-pending-input host) saved))))

(defmethod host-command-log ((host cador))
  (reverse (cador-command-log host)))
