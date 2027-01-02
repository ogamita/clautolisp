(in-package #:clautolisp.autolisp-dcl)

;;;; DCL runtime: loaded sources, dialog instances, action dispatch.
;;;;
;;;; The renderer (terminal, GUI subprocess, McCLIM, etc.) is
;;;; pluggable via `*dcl-renderer*` — a generic-function-style
;;;; dispatch object that responds to a small message protocol.
;;;; A no-op renderer ships by default; the terminal renderer
;;;; lives in terminal.lisp; future GUI backends drop in via
;;;; (install-default-renderer ...).

;;; --- Predefined tile registry ------------------------------------

(defparameter *predefined-tiles*
  (make-hash-table :test #'equalp)
  "Registry of predefined DCL tile classes (the ones AutoCAD
ships in `base.dcl`). Each entry maps a class-name string to a
function (lambda () -> dcl-tile) that constructs a fresh
instance. Examples: ok_only, ok_cancel, ok_cancel_help,
errtile, retirement_button, …")

(defun register-predefined-tile (name builder)
  (setf (gethash name *predefined-tiles*) builder)
  name)

(defun predefined-tile-name (tile)
  "The registry key for TILE's class. The parser turns the DCL class
name `ok_cancel' into the keyword :OK-CANCEL (underscores → dashes,
upcased); the registry is keyed by the original underscore spelling
(\"ok_cancel\"). Undo the transform so the lookup matches: downcase and
map dashes back to underscores. (The registry is EQUALP, so case is
already folded, but dash vs. underscore is not.)"
  (substitute #\_ #\-
              (string-downcase (string (dcl-tile-type tile)))))

(defun expand-predefined-tile (tile)
  "If TILE is a reference to a predefined class (no children, no
local attributes), expand it into the registered template. Recurses so
a cluster whose template itself contains predefined references expands
fully. Predefined buttons (ok_button/cancel_button/help_button) and
clusters (ok_only/ok_cancel/ok_cancel_help/…) become real :button and
:row tiles that BOTH renderers walk — no more <ok-cancel> placeholder."
  (let ((builder (gethash (predefined-tile-name tile) *predefined-tiles*)))
    (cond
      ((and builder
            (null (dcl-tile-children tile))
            (null (dcl-tile-attributes tile)))
       (let ((expanded (funcall builder)))
         ;; The template's children may themselves be predefined
         ;; references (a cluster built from ok_button etc.); expand
         ;; them too so nothing predefined survives into the instance.
         (setf (dcl-tile-children expanded)
               (mapcar #'expand-predefined-tile (dcl-tile-children expanded)))
         expanded))
      (t tile))))

;;; --- Renderer protocol ------------------------------------------

(defparameter *dcl-renderer* nil
  "Process-wide DCL renderer object. The runtime sends it the
following messages via funcall on the appropriate slot:

  :open-dialog DIALOG
  :close-dialog DIALOG
  :set-tile DIALOG KEY VALUE
  :focus-tile DIALOG KEY
  :update-mode DIALOG KEY MODE
  :run DIALOG -> integer status

Renderers are responsible for delivering action events back into
the dialog via dcl-runtime-fire-action; the runtime is a passive
state machine.")

(defstruct dcl-renderer
  (open-fn       (lambda (d) (declare (ignore d)) nil))
  (close-fn      (lambda (d) (declare (ignore d)) nil))
  (set-tile-fn   (lambda (d k v) (declare (ignore d k v)) nil))
  (focus-fn      (lambda (d k) (declare (ignore d k)) nil))
  (mode-fn       (lambda (d k m) (declare (ignore d k m)) nil))
  ;; Populate-list-fn delivers a complete list_box / popup_list
  ;; payload to the renderer. ITEMS is a Common Lisp list of
  ;; strings, OPERATION is 1 (replace single at INDEX), 2 (append),
  ;; or 3 (clear-and-replace, the default).
  (populate-list-fn (lambda (d k op idx items)
                      (declare (ignore d k op idx items))
                      nil))
  ;; Image-paint-fn delivers a batch of image primitives to the
  ;; renderer. PRIMITIVES is a list of (:fill X Y W H COLOUR),
  ;; (:vector X1 Y1 X2 Y2 COLOUR), (:slide X Y W H PATH) entries
  ;; in the order they were drawn between start_image and
  ;; end_image.
  (image-paint-fn  (lambda (d k primitives)
                     (declare (ignore d k primitives))
                     nil))
  ;; Run-fn returns the dialog's terminal status integer (1 = OK,
  ;; 0 = Cancel, anything else = user-supplied done_dialog status).
  ;; The runtime calls run-fn from inside dcl-runtime-start-dialog
  ;; and uses the return value as the dialog's exit status.
  (run-fn        (lambda (d) (declare (ignore d)) 0)))

(defun current-dcl-renderer ()
  (or *dcl-renderer* (make-noop-renderer)))

(defun install-default-renderer (renderer)
  (setf *dcl-renderer* renderer))

(defun make-noop-renderer ()
  (make-dcl-renderer))

;;; --- Source / dialog tables ------------------------------------

(defparameter *next-dcl-id* 1
  "The next DCL handle. Starts at 1: Autodesk documents load_dialog as
returning \"a positive integer value (dcl_id) if successful, or a negative
integer\" on failure, so 0 must never be a handle
(clautolisp-load-dialog-first-id-is-zero.issue).")
(defparameter *loaded-sources* (make-hash-table :test #'eql))
(defparameter *active-dialogs* (make-hash-table :test #'eql))

(defparameter *current-dialog-id* nil
  "ID of the most recently started dialog instance — the implicit
target of (set_tile), (get_tile), (action_tile), etc. Real
AutoLISP's tile-manipulation functions all act on whichever
dialog is currently active.")

(defparameter *dialogs-of-start-dialog* '()
  "The ids of the dialogs whose START_DIALOG runs, the innermost first: an
action of a dialog may open another one.")

(defparameter *current-list-operation* nil
  "Active (start_list ... add_list* ... end_list) batch state, or
nil. While non-nil it's a property list:
  (:dialog-id INT :key STRING :operation INT :index INT :items LIST)
Items accumulate in reverse order; end_list flushes and reverses.")

(defparameter *current-image-operation* nil
  "Active (start_image ... vector_image|fill_image|slide_image* ...
end_image) batch state, or nil. Property list:
  (:dialog-id INT :key STRING :primitives LIST)
Primitives accumulate in reverse order; end_image reverses and
flushes them via the renderer's image-paint-fn.")

(defun current-dialog-id ()
  *current-dialog-id*)

(defun require-current-dialog-id (operator)
  (or *current-dialog-id*
      (clautolisp.autolisp-runtime:signal-autolisp-runtime-error
       :no-active-dialog
       "~A: no DCL dialog is currently active." operator)))

(defun fresh-dcl-id ()
  (let ((n *next-dcl-id*))
    (incf *next-dcl-id*)
    n))

;;; --- Public API ------------------------------------------------

(defun dcl-runtime-load-dialog (path)
  "Parse PATH and return the integer handle assigned to the
loaded source. Returns nil on parse error."
  (handler-case
      (let* ((tiles (parse-dcl-from-file path))
             (id (fresh-dcl-id))
             (source (make-dcl-source :id id :path path :tiles tiles)))
        (setf (gethash id *loaded-sources*) source)
        id)
    (dcl-parse-error () nil)
    (file-error () nil)))

(defun dcl-runtime-unload-dialog (id)
  (remhash id *loaded-sources*)
  nil)

(defun find-loaded-source (id)
  (or (gethash id *loaded-sources*)
      (clautolisp.autolisp-runtime:signal-autolisp-runtime-error
       :unknown-dcl-handle
       "No DCL source is loaded under handle ~A." id)))

(defun dcl-runtime-source-loaded-p (id &optional name)
  "True when a DCL source is loaded under the handle ID -- and, NAME given,
defines the dialog NAME."
  (let ((source (gethash id *loaded-sources*)))
    (and source
         (or (null name) (lookup-tile-class source name))
         t)))

(defun lookup-tile-class (source name)
  (cdr (assoc name (dcl-source-tiles source) :test #'string-equal)))

(defun dcl-runtime-new-dialog (source-id name &key (key nil))
  "Construct a dialog instance from SOURCE-ID's tile class NAME.
Returns the dialog's id. KEY is currently ignored (Phase 15a
does not implement nested dialogs)."
  (declare (ignore key))
  (let* ((source (find-loaded-source source-id))
         (tile (lookup-tile-class source name))
         (id (fresh-dcl-id)))
    (unless tile
      (clautolisp.autolisp-runtime:signal-autolisp-runtime-error
       :unknown-dcl-tile
       "DCL source ~A has no tile class named ~A." source-id name))
    (let ((dialog (make-dcl-dialog :id id :source source
                                   :tile (deep-copy-tile tile)
                                   :focus nil)))
      (initialise-dialog-state dialog)
      (setf (gethash id *active-dialogs*) dialog)
      (setf *current-dialog-id* id)
      (funcall (dcl-renderer-open-fn (current-dcl-renderer)) dialog)
      id)))

(defun deep-copy-tile (tile)
  (make-dcl-tile :type (dcl-tile-type tile)
                 :key (dcl-tile-key tile)
                 :attributes (mapcar (lambda (entry) (cons (car entry) (cdr entry)))
                                     (dcl-tile-attributes tile))
                 :children (mapcar #'deep-copy-tile
                                    (mapcar #'expand-predefined-tile
                                            (dcl-tile-children tile)))
                 :source (dcl-tile-source tile)))

(defun initialise-dialog-state (dialog)
  (let ((state (dcl-dialog-state dialog)))
    (labels ((walk (tile)
               (let ((key (or (dcl-tile-key tile)
                              (tile-attribute tile "key"))))
                 (when key
                   (setf (gethash key state)
                         (or (tile-attribute tile "value") "")))
                 (dolist (child (dcl-tile-children tile)) (walk child)))))
      (walk (dcl-dialog-tile dialog))))
  (%first-values dialog))

(defun find-active-dialog (id)
  (or (gethash id *active-dialogs*)
      (clautolisp.autolisp-runtime:signal-autolisp-runtime-error
       :unknown-dialog-handle
       "No active DCL dialog under handle ~A." id)))

(defun dcl-runtime-start-dialog (dialog-id)
  "Ask the active renderer to drive DIALOG-ID's interaction loop.
Blocks until the renderer signals done_dialog (or its equivalent
exit). Returns the dialog's terminal status integer."
  (let* ((dialog (find-active-dialog dialog-id))
         (renderer (current-dcl-renderer))
         (status (let ((*dialogs-of-start-dialog* (cons dialog-id *dialogs-of-start-dialog*)))
                   (funcall (dcl-renderer-run-fn renderer) dialog))))
    ;; Done — close out and return the recorded status.
    (unless (dcl-dialog-finished-p dialog)
      (setf (dcl-dialog-status dialog) status))
    (funcall (dcl-renderer-close-fn renderer) dialog)
    (remhash dialog-id *active-dialogs*)
    ;; the dialog whose action opened this one is the current one again
    (when (eql *current-dialog-id* dialog-id)
      (setf *current-dialog-id* (find-if (lambda (id) (gethash id *active-dialogs*)) *dialogs-of-start-dialog*)))
    (dcl-dialog-status dialog)))

(defun dcl-runtime-done-dialog (dialog-id &optional (status 1))
  (let ((dialog (find-active-dialog dialog-id)))
    (setf (dcl-dialog-status dialog) status
          (dcl-dialog-finished-p dialog) t)
    status))

(defun dcl-runtime-action-tile (dialog-id key callback)
  (let ((dialog (find-active-dialog dialog-id)))
    (setf (gethash key (dcl-dialog-actions dialog)) callback)
    callback))

(defun dcl-runtime-find-tile (dialog key)
  "Locate the tile with KEY in DIALOG's tile tree, or nil."
  (labels ((walk (tile)
             (cond
               ((or (and (dcl-tile-key tile) (string= (dcl-tile-key tile) key))
                    (let ((k (tile-attribute tile "key")))
                      (and k (string= k key))))
                tile)
               (t (some #'walk (dcl-tile-children tile))))))
    (walk (dcl-dialog-tile dialog))))

(defun dcl-runtime-tile-key-p (dialog-id key)
  "True when the dialog DIALOG-ID has a tile whose key is KEY."
  (and (dcl-runtime-find-tile (find-active-dialog dialog-id) key) t))

(defun dcl-runtime-tile-attribute-text (dialog-id key attribute)
  "The DCL attribute ATTRIBUTE of the tile KEY of the dialog DIALOG-ID, as the
text the DCL source gives it (get_attr): a string as written, a number in
decimal, true / false, a keyword value in lower case; NIL when there is no
such tile or attribute. It is the source's value, not the tile's current one
(set_tile does not change it: BricsCAD V25 / V27)."
  (let ((tile (dcl-runtime-find-tile (find-active-dialog dialog-id) key)))
    (when tile
      (let ((entry (or (assoc attribute (dcl-tile-attributes tile) :test #'string-equal)
                       (and (string-equal attribute "key") (dcl-tile-key tile) (cons "key" (dcl-tile-key tile))))))
        (when entry
          (let ((value (cdr entry)))
            (typecase value
              (string value)
              ((eql t) "true")
              (null "false")
              (keyword (string-downcase (symbol-name value)))
              (t (princ-to-string value)))))))))

(defun dcl-runtime-list-operation-p ()
  "True while a start_list ... end_list batch is open."
  (and *current-list-operation* t))

(defun dcl-runtime-set-tile (dialog-id key value)
  "Put the text VALUE in the tile KEY. The value that it has then, or NIL when it does not take this one."
  (let* ((dialog (find-active-dialog dialog-id)) (tile (dcl-runtime-find-tile dialog key))
         (accepted (if tile (dcl-accepted-value dialog tile value) value)))
    (when accepted
      (if tile
          (%put-tile-value dialog tile accepted)
          (setf (gethash key (dcl-dialog-state dialog)) accepted))
      (funcall (dcl-renderer-set-tile-fn (current-dcl-renderer))
               dialog key accepted))
    accepted))

(defun dcl-runtime-get-tile (dialog-id key)
  (let* ((dialog (find-active-dialog dialog-id)) (tile (dcl-runtime-find-tile dialog key)))
    (if tile (dcl-tile-answer dialog tile) (gethash key (dcl-dialog-state dialog) ""))))

(defun dcl-runtime-tile-type (dialog-id key)
  "The kind of the tile KEY, or NIL."
  (let ((tile (dcl-runtime-find-tile (find-active-dialog dialog-id) key))) (and tile (dcl-tile-type tile))))

(defun dcl-runtime-mode-tile (dialog-id key mode)
  (let ((dialog (find-active-dialog dialog-id)))
    (setf (gethash key (dcl-dialog-modes dialog)) mode)
    (funcall (dcl-renderer-mode-fn (current-dcl-renderer)) dialog key mode)
    nil))

(defun dcl-runtime-client-data (dialog-id key)
  (gethash key (dcl-dialog-client (find-active-dialog dialog-id))))

(defun dcl-runtime-set-client-data (dialog-id key value)
  (setf (gethash key
                 (dcl-dialog-client (find-active-dialog dialog-id)))
        value))

(defun dcl-runtime-start-list (key &optional (operation 3) (index 0))
  "Open a list-update batch on KEY. OPERATION is 1 (replace one
item at INDEX), 2 (append), or 3 (clear-and-replace, default).
Subsequent (add_list ...) calls accumulate items; (end_list)
flushes them to the renderer and the dialog state. Returns KEY."
  (let ((dialog-id (require-current-dialog-id "START_LIST")))
    (setf *current-list-operation*
          (list :dialog-id dialog-id
                :key key
                :operation operation
                :index index
                :items '())))
  key)

(defun dcl-runtime-add-list (text)
  "Append TEXT to the active list-update batch. Returns TEXT.
Silently no-ops outside of a start_list/end_list pair, matching
real AutoLISP's permissive contract."
  (when *current-list-operation*
    (setf (getf *current-list-operation* :items)
          (cons text (getf *current-list-operation* :items))))
  text)

(defun dcl-runtime-start-image (key)
  "Open an image-paint batch on KEY. Subsequent (vector_image ...),
(fill_image ...), (slide_image ...) calls accumulate primitives;
(end_image) flushes them. Returns KEY."
  (let ((dialog-id (require-current-dialog-id "START_IMAGE")))
    (setf *current-image-operation*
          (list :dialog-id dialog-id
                :key key
                :primitives '())))
  key)

(defun dcl-runtime-image-vector (x1 y1 x2 y2 colour)
  (when *current-image-operation*
    (setf (getf *current-image-operation* :primitives)
          (cons (list :vector x1 y1 x2 y2 colour)
                (getf *current-image-operation* :primitives)))
    colour))

(defun dcl-runtime-image-fill (x y width height colour)
  (when *current-image-operation*
    (setf (getf *current-image-operation* :primitives)
          (cons (list :fill x y width height colour)
                (getf *current-image-operation* :primitives)))
    colour))

(defun dcl-runtime-image-slide (x y width height path)
  (when *current-image-operation*
    (setf (getf *current-image-operation* :primitives)
          (cons (list :slide x y width height path)
                (getf *current-image-operation* :primitives))))
  nil)

(defun dcl-runtime-end-image ()
  "Close the active image batch and deliver the primitives to the
renderer. Returns nil."
  (let ((batch *current-image-operation*))
    (when batch
      (let* ((dialog-id (getf batch :dialog-id))
             (key (getf batch :key))
             (primitives (nreverse (getf batch :primitives)))
             (dialog (find-active-dialog dialog-id)))
        (funcall (dcl-renderer-image-paint-fn (current-dcl-renderer))
                 dialog key primitives))
      (setf *current-image-operation* nil)))
  nil)

(defun dcl-runtime-end-list ()
  "Close the active batch: deliver the accumulated items to the
renderer, store them in the dialog state under KEY:items, and
clear the batch state. Returns nil."
  (let ((batch *current-list-operation*))
    (when batch
      (let* ((dialog-id (getf batch :dialog-id))
             (key (getf batch :key))
             (operation (getf batch :operation))
             (index (getf batch :index))
             (items (nreverse (getf batch :items)))
             (dialog (find-active-dialog dialog-id)))
        ;; Persist in the dialog's state map under "KEY:items"
        ;; so list_box / popup_list reads via get_tile-style
        ;; helpers can query the populated list.
        (let ((tile (dcl-runtime-find-tile dialog key)))
          (when tile
            (let ((all (%merged-items (%tile-items dialog tile) operation index items)))
              (setf (gethash (concatenate 'string key ":items") (dcl-dialog-state dialog)) all)
              ;; a new list has nothing chosen; BricsCAD chooses the last item that is put at the end
              (cond ((not (member operation '(1 2))) (setf (gethash key (dcl-dialog-state dialog)) ""))
                    ((and (eql 2 operation) all (%dcl-bricscad-p) (eq :popup-list (dcl-tile-type tile))
                          (equal "" (gethash key (dcl-dialog-state dialog))))
                     (setf (gethash key (dcl-dialog-state dialog)) (princ-to-string (1- (length all)))))))))
        (funcall (dcl-renderer-populate-list-fn (current-dcl-renderer))
                 dialog key operation index items))
      (setf *current-list-operation* nil)))
  nil)

(defun dcl-reason-code (reason)
  "Map a renderer REASON keyword to the AutoLISP $reason integer code:
1 = tile selected, or RETURN in an edit box; 2 = an edit box is left after a
change; 3 = a slider is being dragged; 4 = double-click. An integer passes
through; anything else defaults to 1. (AutoCAD 2022, BricsCAD V25, but 3, which
is from Autodesk's documentation.)"
  (case reason
    (:reason-selected     1)
    (:reason-changed      2)
    (:reason-lost-focus   2)
    (:reason-dragging     3)
    (:reason-double-click 4)
    (t (if (integerp reason) reason 1))))

(defun dcl-runtime-fire-double-click (dialog key value)
  "A double click in the list KEY: its action is called for the first click,
then for the double one, unless the first call has ended the dialog."
  (dcl-runtime-fire-action dialog key value :reason-selected)
  (unless (dcl-dialog-finished-p dialog)
    (dcl-runtime-fire-action dialog key value :reason-double-click)))

(defun dcl-runtime-fire-action (dialog key value reason &optional x y)
  "Invoked by the renderer when a tile fires its action. Looks up
the registered AutoLISP callback (a list of forms or a callable)
and invokes it. Binds the DCL reserved variables $key / $value /
$reason / $data per the AutoLISP DCL contract, and $x / $y to X and Y, where
an image button was picked. Records VALUE in the
dialog's state map so that subsequent (get_tile KEY) returns what the
user just entered. The callback may call done_dialog; afterwards
`dcl-dialog-finished-p` is t.

NB the reserved names have NO trailing `$' — the reader upcases the
source `$value' to the symbol $VALUE. They were interned as \"$VALUE$\"
etc., which no user source ever reads, so `$value' came back nil and
every action that consulted it (the greet example) lost the tile value."
  ;; Update the value state before firing the callback so that
  ;; (get_tile key) inside the callback observes the new value.
  (when (stringp value)
    (let ((tile (dcl-runtime-find-tile dialog key)))
      (if (and tile (string= value "1") (eq :radio-button (dcl-tile-type tile)))
          (%put-tile-value dialog tile value) ; the others of its cluster go off
          (setf (gethash key (dcl-dialog-state dialog)) value))))
  ;; a radio button: AutoCAD calls its own action, or that of its cluster when it has none, BricsCAD both, the cluster's first
  (let* ((tile (dcl-runtime-find-tile dialog key))
         (cluster (and tile (eq :radio-button (dcl-tile-type tile)) (%cluster-of dialog tile)))
         (cluster-key (and cluster (%tile-key cluster))))
    (when (and cluster-key (gethash cluster-key (dcl-dialog-actions dialog))
               (or (%dcl-bricscad-p) (null (gethash key (dcl-dialog-actions dialog)))))
      (dcl-runtime-fire-action dialog cluster-key key reason)))
  (let* ((callback (gethash key (dcl-dialog-actions dialog)))
         (tile (dcl-runtime-find-tile dialog key))
         ;; the $value of a pressed button is "1"
         (value (if (and tile (eq :button (dcl-tile-type tile)) (equal "" (or value ""))) "1" value))
         (key-symbol (clautolisp.autolisp-runtime:intern-autolisp-symbol "$KEY"))
         (value-symbol (clautolisp.autolisp-runtime:intern-autolisp-symbol "$VALUE"))
         (reason-symbol (clautolisp.autolisp-runtime:intern-autolisp-symbol "$REASON"))
         (data-symbol (clautolisp.autolisp-runtime:intern-autolisp-symbol "$DATA")))
    (when callback
      (clautolisp.autolisp-runtime:set-variable
       key-symbol (clautolisp.autolisp-runtime:make-autolisp-string key))
      (clautolisp.autolisp-runtime:set-variable
       value-symbol (clautolisp.autolisp-runtime:make-autolisp-string (or value "")))
      (clautolisp.autolisp-runtime:set-variable
       reason-symbol (dcl-reason-code reason))
      (when (and x y)
        (clautolisp.autolisp-runtime:set-variable (clautolisp.autolisp-runtime:intern-autolisp-symbol "$X") x)
        (clautolisp.autolisp-runtime:set-variable (clautolisp.autolisp-runtime:intern-autolisp-symbol "$Y") y))
      (clautolisp.autolisp-runtime:set-variable
       data-symbol (or (gethash key (dcl-dialog-client dialog)) nil))
      (cond
        ;; A string callback: parse and evaluate as a sequence of
        ;; AutoLISP forms (this is how AutoCAD's action_tile is
        ;; documented — the second argument is a *string* of code).
        ((typep callback 'clautolisp.autolisp-runtime:autolisp-string)
         (let* ((source (clautolisp.autolisp-runtime:autolisp-string-value callback))
                (forms (clautolisp.autolisp-runtime:read-runtime-from-string
                        source :source-name "<dcl-action>")))
           (clautolisp.autolisp-runtime:autolisp-eval-progn forms)))
        ;; Already a callable subr / usubr / lambda form.
        (t
         (clautolisp.autolisp-runtime:call-autolisp-function callback))))))

;;; --- Predefined tiles registry seed ----------------------------

(defun register-predefined-button (name &key label is-cancel is-default
                                              is-help mnemonic key)
  (register-predefined-tile name
   (lambda ()
     (make-dcl-tile :type :button
                    :key (or key name)
                    :attributes (list (cons "label" (or label name))
                                      (cons "is_cancel" is-cancel)
                                      (cons "is_default" is-default)
                                      (cons "is_help" is-help)
                                      (cons "mnemonic" mnemonic))))))

(defun register-predefined-row (name children)
  (register-predefined-tile name
   (lambda ()
     (make-dcl-tile :type :row
                    :children (mapcar (lambda (c) (funcall c)) children)))))

(defun register-predefined-column (name children)
  (register-predefined-tile name
   (lambda ()
     (make-dcl-tile :type :column
                    :children (mapcar (lambda (c) (funcall c)) children)))))

(defun %predefined (name)
  "A thunk that instantiates the predefined tile NAME (used to compose
clusters out of other predefined tiles)."
  (lambda () (funcall (gethash name *predefined-tiles*))))

(defun register-predefined-errtile (name)
  "The errtile: a text tile keyed \"error\" that dialogs write messages
into via (set_tile \"error\" \"...\"). BASE.DCL flags it is_error_tile."
  (register-predefined-tile name
   (lambda ()
     (make-dcl-tile :type :text
                    :key "error"
                    :attributes (list (cons "label" "")
                                      (cons "is_error_tile" t))))))

;; Real DCL ships these in BASE.DCL; we hard-code the canonical set:
;; the three buttons, the errtile, and the ok_* clusters composed of
;; them. Every one expands into real :button / :text / :row / :column
;; tiles at dialog-load time, so both the terminal and the Qt renderer
;; see actual accept / cancel / help / error tiles.
(eval-when (:load-toplevel :execute)
  (register-predefined-button "ok_button"
                               :label "OK" :is-default t :key "accept")
  (register-predefined-button "cancel_button"
                               :label "Cancel" :is-cancel t :key "cancel")
  (register-predefined-button "help_button"
                               :label "Help" :is-help t :key "help")
  (register-predefined-errtile "errtile")
  (register-predefined-row "ok_only"
                            (list (%predefined "ok_button")))
  (register-predefined-row "ok_cancel"
                            (list (%predefined "ok_button")
                                  (%predefined "cancel_button")))
  (register-predefined-row "ok_cancel_help"
                            (list (%predefined "ok_button")
                                  (%predefined "cancel_button")
                                  (%predefined "help_button")))
  (register-predefined-column "ok_cancel_err"
                            (list (%predefined "ok_cancel")
                                  (%predefined "errtile")))
  (register-predefined-column "ok_cancel_help_errtile"
                            (list (%predefined "ok_cancel_help")
                                  (%predefined "errtile"))))
