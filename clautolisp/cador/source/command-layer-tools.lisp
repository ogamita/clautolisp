;;;; command-layer-tools.lisp -- the commands that change layers by picks: LAYOFF, LAYFRZ, LAYLCK, LAYULK,
;;;; LAYMCUR, LAYCUR, LAYON, LAYTHW, LAYISO and LAYUNISO, and -LAYMRG and -LAYDEL, which only AutoCAD has.
;;;; Measured in AutoCAD 2022, BricsCAD V25.2 and V27: probes/sunset/probe-more-commands.lsp and -3.lsp.

(in-package #:clautolisp.cador)

(defun %entity-layer-name (entity)
  (or (%entity-group-value entity 8) "0"))

(defun %set-layer-off (host name off)
  (let ((color (abs (or (%layer-record-group host name 62) 7))))
    (%set-layer-record-group host name 62 (if off (- color) color))))

(defun %take-picked-entity (host tokens)
  "(values ENTITY REST PICKED) of the first of TOKENS, a pick or an ename. REST is :NONE when it is neither;
PICKED is whether there is a point."
  (let ((token (first tokens)))
    (cond ((%entsel-token-p token) (values (%entsel-entity host token) (rest tokens) t))
          ((%command-token-point token)
           (values (%pick-entity host (%command-token-point token)) (rest tokens) t))
          ((typep token 'clautolisp.autolisp-runtime:autolisp-ename)
           (values (cador-find-entity-by-handle host (clautolisp.autolisp-runtime:autolisp-ename-value token))
                   (rest tokens) nil))
          ((and (stringp token) (safe-find-entity (cador-active-drawing host) token))
           (values (safe-find-entity (cador-active-drawing host) token) (rest tokens) nil))
          (t (values nil :none nil)))))

(defun %turn-picked-layers (host tokens turn off-p)
  "Call TURN with the layer of each pick, until RETURN, and T; Undo calls it with the last one and NIL. OFF-P:
the current layer is asked about, otherwise it is refused."
  (let ((turned '()))
    (loop
      (let ((token (first tokens)))
        (cond
          ((or (null tokens) (%note-input-end token)) (return))
          ((equal token "") (pop tokens) (return))
          ((%command-option-p token "u" "undo")
           (pop tokens)
           (when turned (funcall turn (pop turned) nil)))
          (t
           (multiple-value-bind (entity rest picked) (%take-picked-entity host tokens)
             (when (eq rest :none) (return))
             (setf tokens rest)
             (unless picked
               (%report-edit-option "LAYOFF or LAYFRZ of an entity without a point" "it is refused" "it is taken")
               (unless (%command-bricscad-p) (return)))
             (when entity
               (let ((name (%entity-layer-name entity)))
                 (when (or (not (string-equal name (%layer-current host)))
                           ;; "is current, turn it off?" No is what RETURN means
                           (and off-p
                                (not (null tokens))
                                (not (%note-input-end (first tokens)))
                                (%yes-answer-p (pop tokens))))
                   (funcall turn name t)
                   (push name turned)))))))))
    tokens))

(defun %cmd-layoff (host tokens)
  (%turn-picked-layers host tokens (lambda (name on) (%set-layer-off host name on)) t))

(defun %cmd-layfrz (host tokens)
  (%turn-picked-layers host tokens (lambda (name on) (%set-layer-flag host name 1 on)) nil))

(defun %with-one-picked-layer (host tokens function)
  "Call FUNCTION with the layer of the first pick on something."
  (loop
    (when (or (null tokens) (%note-input-end (first tokens))) (return tokens))
    (when (equal (first tokens) "") (return (rest tokens)))
    (multiple-value-bind (entity rest) (%take-picked-entity host tokens)
      (when (eq rest :none) (return tokens))
      (setf tokens rest)
      (when entity
        (funcall function (%entity-layer-name entity))
        (return tokens)))))

(defun %cmd-laylck (host tokens)
  (%with-one-picked-layer host tokens (lambda (name) (%set-layer-flag host name 4 t))))

(defun %cmd-layulk (host tokens)
  (%with-one-picked-layer host tokens (lambda (name) (%set-layer-flag host name 4 nil))))

(defun %cmd-laymcur (host tokens)
  (%with-one-picked-layer host tokens (lambda (name)
                                        (unless (%layer-frozen-p host name)
                                          (cador-set-sysvar host "CLAYER" name)))))

(defun %put-on-layer (host entity name)
  (dolist (one (cons entity (and (eq :polyline (entity-handle-kind entity)) (%entity-parts host entity))))
    (%entity-set-group one 8 name))
  (%note-entity-modified entity))

(defun %cmd-laycur (host tokens)
  "LAYCUR: the entities selected go to the current layer."
  (multiple-value-bind (entities tokens) (%command-selection host tokens)
    (dolist (entity entities) (%put-on-layer host entity (%layer-current host)))
    tokens))

(defun %cmd-laymch (host tokens)
  "LAYMCH: a selection, and a pick or Name and a name: the entities go to that layer. (AutoCAD 2022; BricsCAD V27 hangs)"
  (multiple-value-bind (entities tokens) (%command-selection host tokens)
    (when entities
      (loop
        (when (or (null tokens) (%note-input-end (first tokens))) (return))
        (when (equal (first tokens) "") (pop tokens) (return))
        (multiple-value-bind (name rest) (%take-layer-choice host tokens)
          (when (eq rest :none) (return))
          (setf tokens rest)
          (when name
            (dolist (entity entities) (%put-on-layer host entity name))
            (return)))))
    tokens))

(defun %cmd-layon (host tokens)
  (dolist (name (%table-names-sorted host :layer) tokens) (%set-layer-off host name nil)))

(defun %cmd-laythw (host tokens)
  (dolist (name (%table-names-sorted host :layer) tokens)
    (when (%layer-frozen-p host name) (%set-layer-flag host name 1 nil))))

;;; --- LAYISO --------------------------------------------------------------------------------------------
;;;
;;; What it does to the other layers is a setting of the user's, which stays in the profile: they are locked,
;;; as the products do until it is changed, or turned off.

(defvar *layer-isolation-mode* :lock ":LOCK or :OFF: what LAYISO does to the other layers.")

(defun %layiso-settings (host tokens)
  "The option Settings: Off, then Vpfreeze or Off for the viewports, or Lock and fade, then how much."
  (cond ((%command-option-p (first tokens) "o" "off")
         (setf *layer-isolation-mode* :off)
         (pop tokens)
         (when (%command-option-p (first tokens) "v" "vpfreeze" "o" "off") (pop tokens)))
        ((%command-option-p (first tokens) "l" "lock")
         (setf *layer-isolation-mode* :lock)
         (pop tokens)
         (let ((fade (%command-token-number (first tokens))))
           (cond ((and fade (<= 0 fade 90)) (host-setvar host "LAYLOCKFADECTL" (round fade)) (pop tokens))
                 ((equal (first tokens) "") (pop tokens))))))
  tokens)

(defun %cmd-layiso (host tokens)
  "LAYISO: the layers of the entities selected stay; the first one is current unless the current one is among them."
  (loop while (and (stringp (first tokens)) (%command-option-p (first tokens) "s" "settings"))
        do (setf tokens (%layiso-settings host (rest tokens))))
  (multiple-value-bind (entities tokens) (%command-selection host tokens)
    (when entities
      (let ((kept (remove-duplicates (mapcar #'%entity-layer-name entities) :test #'string-equal :from-end t))
            (names (%table-names-sorted host :layer)))
        (setf (cador-layer-isolation host)
              (cons (%layer-current host)
                    (loop for name in names
                          collect (list name (or (%layer-record-group host name 62) 7)
                                        (or (%layer-record-group host name 70) 0)))))
        (unless (member (%layer-current host) kept :test #'string-equal)
          (cador-set-sysvar host "CLAYER" (first kept)))
        (dolist (name names)
          (unless (member name kept :test #'string-equal)
            (if (eq *layer-isolation-mode* :off)
                (%set-layer-off host name t)
                (%set-layer-flag host name 4 t))))))
    tokens))

(defun %cmd-layuniso (host tokens)
  "LAYUNISO: the layers are as they were before the last LAYISO."
  (let ((state (cador-layer-isolation host)))
    (when state
      (setf (cador-layer-isolation host) nil)
      (loop for (name color flags) in (rest state)
            when (cador-find-table-record host :layer name)
              do (%set-layer-off host name (minusp color))
                 (%set-layer-flag host name 4 (logtest 4 flags)))
      (when (cador-find-table-record host :layer (first state))
        (cador-set-sysvar host "CLAYER" (first state)))))
  tokens)

;;; --- -LAYMRG and -LAYDEL -------------------------------------------------------------------------------

(defun %take-layer-choice (host tokens)
  "(values NAME REST) of the layer that a pick or the option Name gives; NAME is NIL for one that is not there,
and REST :NONE when it is neither."
  (cond ((%command-option-p (first tokens) "n" "name")
         (let* ((name (and (%text-token (second tokens)) (second tokens)))
                (record (and name (cador-find-table-record host :layer name))))
           (values (and record (symbol-table-record-name record)) (cddr tokens))))
        (t (multiple-value-bind (entity rest) (%take-picked-entity host tokens)
             (values (and entity (%entity-layer-name entity)) rest)))))

(defun %take-layers-to-remove (host tokens)
  "(values NAMES REST): the layers chosen until RETURN; the current one and 0 are refused."
  (let ((names '()))
    (loop
      (cond ((or (null tokens) (%note-input-end (first tokens))) (return (values '() tokens)))
            ((equal (first tokens) "") (return (values (reverse names) (rest tokens))))
            ((%command-option-p (first tokens) "u" "undo") (pop tokens) (pop names))
            (t (multiple-value-bind (name rest) (%take-layer-choice host tokens)
                 (when (eq rest :none) (return (values '() tokens)))
                 (setf tokens rest)
                 (when (and name (string/= name "0") (not (string-equal name (%layer-current host))))
                   (pushnew name names :test #'string-equal))))))))

(defun %entities-on-layers (host names)
  "Every entity on one of the layers NAMES, also those in blocks and the parts of others."
  (let ((entities '()) (drawing (cador-active-drawing host)))
    (clautolisp.drawing:do-entities (entity drawing)
      (when (and (clautolisp.drawing:graphical-entity-p entity)
                 (member (%entity-layer-name entity) names :test #'string-equal))
        (push entity entities)))
    (nreverse entities)))

(defun %cmd-laymrg (host tokens)
  "-LAYMRG: layers until RETURN, then the one their entities go to, then Yes; the layers go."
  (multiple-value-bind (names tokens) (%take-layers-to-remove host tokens)
    (when names
      (let ((target (loop
                      (when (or (null tokens) (%note-input-end (first tokens))) (return nil))
                      (multiple-value-bind (name rest) (%take-layer-choice host tokens)
                        (when (eq rest :none) (return nil))
                        (setf tokens rest)
                        (when name (return name))))))
        (when (and target (not (%note-input-end (first tokens))) (%yes-answer-p (pop tokens)))
          (setf names (remove target names :test #'string-equal))
          (dolist (entity (%entities-on-layers host names))
            (%entity-set-group entity 8 target)
            (%note-entity-modified entity))
          (dolist (name names) (remhash name (cador-table host :layer))))))
    tokens))

(defun %cmd-laydel (host tokens)
  "-LAYDEL: layers until RETURN, then Yes; they go, and the entities on them."
  (multiple-value-bind (names tokens) (%take-layers-to-remove host tokens)
    (when (and names (not (%note-input-end (first tokens))) (%yes-answer-p (pop tokens)))
      (dolist (entity (%entities-on-layers host names))
        (unless (entity-handle-deleted-p entity)
          (%erase-entity-and-run host entity)))
      (dolist (name names) (remhash name (cador-table host :layer))))
    tokens))

(define-cador-command "LAYOFF" '%cmd-layoff)
(define-cador-command "LAYFRZ" '%cmd-layfrz)
(define-cador-command "LAYLCK" '%cmd-laylck)
(define-cador-command "LAYULK" '%cmd-layulk)
(define-cador-command "LAYMCUR" '%cmd-laymcur)
(define-cador-command "LAYCUR" '%cmd-laycur)
(define-cador-command "LAYMCH" '%cmd-laymch)
(define-cador-command "LAYON" '%cmd-layon)
(define-cador-command "LAYTHW" '%cmd-laythw)
(define-cador-command "LAYISO" '%cmd-layiso)
(define-cador-command "LAYUNISO" '%cmd-layuniso)
(define-cador-command "-LAYMRG" '%cmd-laymrg)
(define-cador-command "-LAYDEL" '%cmd-laydel)

;;; --- LAYERP --------------------------------------------------------------------------------------------
;;;
;;; The layers as they were before each command that changed one, and each SETVAR of CLAYER. Layers that a
;;; command made stay (probes/sunset/probe-xref-command-3.lsp and -4.lsp).

(defparameter *layer-state-groups* '(62 420 430 6 370 290 390 1001 1071))

(defun %layer-state (host)
  "(CURRENT ((NAME . HANDLE) FLAGS . GROUPS) ...) of the layers of the drawing."
  (let ((layers '()))
    (clautolisp.drawing:map-table-records
     (lambda (record)
       (let ((data (symbol-table-record-data record)))
         (push (list* (cons (symbol-table-record-name record) (symbol-table-record-id record))
                      (logand 5 (or (cdr (assoc 70 data)) 0))
                      (loop for pair in data
                            when (member (car pair) *layer-state-groups*) collect (cons (car pair) (cdr pair))))
               layers)))
     (cador-active-drawing host) :layer)
    (cons (%layer-current host) layers)))

(defun %layer-in-state (layer state)
  "The row of STATE for LAYER, (NAME . HANDLE): by the name on AutoCAD, on BricsCAD by the handle, so that a layer
is found that has a new name since."
  (let ((key (if (and (cdr layer) (%command-bricscad-p)) #'cdr #'car)))
    (find (funcall key layer) (rest state) :key (lambda (row) (funcall key (first row))) :test #'equalp)))

(defun %note-layer-state (host command before)
  "COMMAND has run; the layers were BEFORE then. Keep that for LAYERP when it changed one."
  (unless (or (getf (cador-edit-choices host) :layerp-off)
              (member command '("LAYERP" "UNDO" "U" "REDO" "MREDO" "OPEN" "NEW") :test #'string-equal))
    (let ((after (%layer-state host)))
      ;; a layer that -LAYER made has what New gives it
      (when (member command '("LAYER" "-LAYER") :test #'string-equal)
        (setf before (append before
                             (loop for (layer) in (rest after)
                                   unless (find (cdr layer) (rest before) :key #'cdar :test #'equalp)
                                     collect (list layer 0 (cons 62 7) (cons 6 "Continuous"))))))
      (unless (and (string-equal (first before) (first after))
                   (every (lambda (row)
                            (let ((now (%layer-in-state (first row) after)))
                              (or (null now) (equalp (rest now) (rest row)))))
                          (rest before)))
        (let ((states (cons before (cador-layer-states host))))
          (setf (cador-layer-states host) (subseq states 0 (min 50 (length states)))))))))

(defun %call-noting-layers (host function)
  "What FUNCTION, which changes a layer and is no command, returns; LAYERP takes that change back too."
  (if (plusp *cador-command-nesting*)
      (funcall function)
      (let ((before (%layer-state host)))
        (multiple-value-prog1 (funcall function) (%note-layer-state host "" before)))))

(defun %cmd-layerp (host tokens)
  "LAYERP: the layers are as they were before the last command that changed one, unless LAYERPMODE is off."
  (let ((state (unless (getf (cador-edit-choices host) :layerp-off) (pop (cador-layer-states host)))))
    (when state
      (clautolisp.drawing:map-table-records
       (lambda (record)
         (let ((row (%layer-in-state (cons (symbol-table-record-name record) (symbol-table-record-id record)) state)))
           (when row
             (destructuring-bind (flags . groups) (rest row)
               (setf (symbol-table-record-data record)
                     (append (loop for pair in (symbol-table-record-data record)
                                   unless (member (car pair) *layer-state-groups*)
                                     collect (if (and (eql 70 (car pair)) (integerp (cdr pair)))
                                                 (cons 70 (logior flags (logandc2 (cdr pair) 5)))
                                                 pair))
                             (mapcar (lambda (pair) (cons (car pair) (cdr pair))) groups)))))))
       (cador-active-drawing host) :layer)
      (clautolisp.drawing:note-drawing-modified (cador-active-drawing host))
      (when (cador-find-table-record host :layer (first state))
        (cador-set-sysvar host "CLAYER" (first state)))))
  tokens)

(define-cador-command "LAYERP" '%cmd-layerp)
