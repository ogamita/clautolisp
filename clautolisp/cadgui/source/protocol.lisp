;;;; The cadgui protocol: the surface the embedded-ECL Qt6 shell calls.
;;;; cadgui-2-qt6-gui-host.issue slices C/E/F (CL side); slice D is input.lisp.
;;;;
;;;; The boundary is NARROW and crosses only on regen and input:
;;;;   cadgui-display-list / cadgui-extents  -- pull, once per regen (C/F)
;;;;   cadgui-eval-command                   -- run the command line (E); its
;;;;                                            getpoint/entsel read the canvas
;;;;                                            through the slice-D input stream
;;;; plus model builders so a demo / the shell can populate the drawing through
;;;; the real cador engine.

(in-package #:clautolisp.cadgui)

(declaim (inline %df))
(defun %df (x) (coerce x 'double-float))

;;; --- scene: what the shell pulls to paint (slices C/F) ----------------

(defun cadgui-display-list ()
  "The display list of the active session's drawing -- the surface the Qt shell
paints: a list of (:POLYLINE HANDLE LAYER ACI CLOSED (X0 Y0 X1 Y1 ...)) in world
coordinates. Crosses the ECL boundary once per regen, never per frame."
  (clautolisp.cador:cador-scene-display-list
   (cadgui-session-host (cadgui-session-or-start))))

(defun cadgui-extents ()
  "(XMIN YMIN XMAX YMAX) of the active drawing's geometry, or NIL when empty.
Drives zoom-extents."
  (clautolisp.cador:cador-scene-extents
   (cadgui-session-host (cadgui-session-or-start))))

(defun cadgui-entity-count ()
  "Number of drawable ENTITIES currently in the scene (a coarse regen signal).
Counts model-space graphical entities -- the per-entity peer of
cadgui-entity-kinds -- NOT display-list primitives: on master's cador one TEXT
renders as many glyph strokes (stroke font) and a dimension/leader as many
block-expansion strokes, so a stroke count is not an entity count. Was
(length (cadgui-display-list)), which only coincided with the entity count while
every entity rendered as a single stroke."
  (length (clautolisp.cador:cador-scene-entity-kinds
           (cadgui-session-host (cadgui-session-or-start)))))

(defun cadgui-entity-kinds ()
  "The model kind (:LINE :LWPOLYLINE :CIRCLE :ARC :POINT ...) of each entity in the
active drawing's display list, in the same order -- the KIND peer of
cadgui-display-list. The display list renders everything as a polyline, so it cannot
distinguish a LINE from an LWPOLYLINE; this reports what each displayed entity IS,
for commands that change an entity's kind (e.g. PEDIT turning a line into a
polyline)."
  (clautolisp.cador:cador-scene-entity-kinds
   (cadgui-session-host (cadgui-session-or-start))))

(defun cadgui-entity-z-values ()
  "The Z coordinates of each display-list entity's defining points, one sublist per
entity, in the same order -- the Z peer of cadgui-display-list. The display list
projects to XY and drops Z, so it cannot show a change in elevation; this reports each
entity's point Z values (and elevation), for commands that change only Z (e.g. FLATTEN
projecting everything onto Z = 0)."
  (clautolisp.cador:cador-scene-entity-z-values
   (cadgui-session-host (cadgui-session-or-start))))

(defun cadgui-entity-hatch-patterns ()
  "The hatch pattern name of each display-list entity, one entry per entity, in the same
order -- the PATTERN peer of cadgui-display-list. The display list renders a hatch as its
boundary polyline and cannot show the pattern; this reports each HATCH entity's pattern
name (e.g. \"ANSI31\", \"SOLID\") and NIL for any non-HATCH entity, for commands that
change a hatch's pattern (HATCHEDIT)."
  (clautolisp.cador:cador-scene-entity-hatch-patterns
   (cadgui-session-host (cadgui-session-or-start))))

(defun cadgui-regen-serial ()
  "The active drawing's monotonic modification serial (DRAWING-DBTICK): it
changes on EVERY database change and never resets. The shell reads it before
and after a command and regens (re-exports + repaints) only when it changed --
cheaper and more reliable than re-pulling the whole display list or than DBMOD
(a sticky bitfield whose value does not change on repeated same-kind edits).
Returns 0 when there is no active drawing."
  (let* ((host (cadgui-session-host (cadgui-session-or-start)))
         (drawing (clautolisp.cador:cador-active-drawing host)))
    (if drawing (clautolisp.drawing:drawing-dbtick drawing) 0)))

(defun cadgui-selection-geometry ()
  "The display-list item(s) of the current GUI selection -- the entity most
recently picked by (entsel) from the canvas -- for the shell to overdraw
HIGHLIGHTED, or NIL. Same (:POLYLINE HANDLE LAYER ACI CLOSED POINTS) format as
cadgui-display-list, so no handle correlation is needed: the shell draws this
geometry on top of the scene in the highlight style. A deleted selection yields
NIL."
  (let* ((host (cadgui-session-host (cadgui-session-or-start)))
         (entity (clautolisp.cador:cador-last-pick host)))
    (when entity
      (let ((item (clautolisp.cador:cador-entity-scene-item host entity)))
        (and item (list item))))))

(defun cadgui-selection ()
  "The handle string(s) of the current GUI selection, or NIL (the HANDLE fields
of cadgui-selection-geometry)."
  (mapcar #'second (cadgui-selection-geometry)))

(defun cadgui-grip-points ()
  "The grips of the current GUI selection (the entity last picked by entsel), as
a list of (ROLE X Y) -- ROLE one of :VERTEX, :MOVE, :RADIUS -- for the shell to
draw the grip handles, or NIL. The :grip-stretch action drags the grip nearest
the pick; this query is the matching read side (cador's entity-grip-points)."
  (let* ((host (cadgui-session-host (cadgui-session-or-start)))
         (entity (clautolisp.cador:cador-last-pick host)))
    (when entity (clautolisp.cador:entity-grip-points entity))))

(defun cadgui-dynamic-grip-points ()
  "The dynamic-block parameter grips of the current GUI selection, as a list of
(PARAM-NAME X Y) in world coordinates -- one per point parameter of a dynamic-block
reference -- for the shell to draw the parameter-grip handles, or NIL. The matching write
side is the CLAL-DYNGRIP command, which the shell drives as
(command \"CLAL-DYNGRIP\" (entsel) (getpoint)) to drag the grip nearest the pick."
  (let* ((host (cadgui-session-host (cadgui-session-or-start)))
         (entity (clautolisp.cador:cador-last-pick host)))
    (when entity (clautolisp.cador:cador-dynamic-parameter-grips host entity))))

(defun cadgui-dynamic-discrete-grips ()
  "The discrete-state grips of the current GUI selection, as a list of
(PARAM-NAME TYPE CURRENT-VALUE CHOICES X Y) -- one per flip / visibility / lookup parameter of
a dynamic-block reference -- for the shell to draw a flip arrow or a state dropdown, or NIL.
The matching write side is the CLAL-DYNSTATE command, which the shell drives as
(command \"CLAL-DYNSTATE\" (entsel) \"<param>\" \"<value>\") to pick a state."
  (let* ((host (cadgui-session-host (cadgui-session-or-start)))
         (entity (clautolisp.cador:cador-last-pick host)))
    (when entity (clautolisp.cador:cador-dynamic-discrete-grips host entity))))

;;; --- draw preview / rubber-band (cadgui-interactive-ux-pass1 B1) -------
;;; While a draw command reads its next point (a getpoint is blocked on the
;;; canvas), the command publishes the PENDING element to the AutoLISP global
;;; *CADGUI-PREVIEW* so the shell can draw a GHOST that follows the cursor. The
;;; published value is (KIND p0 p1 ...): KIND a string naming how to rubber-band
;;; to the cursor, p0.. the committed points so far (AutoLISP points -- plain CL
;;; lists of numbers). The draw forms (command-draw action strings) setq it right
;;; before each getpoint; NIL / unbound means no ghost. The shell pulls this once
;;; when the read blocks (same dynamic context as the getpoint) and, on each
;;; mouse-move, repaints the committed geometry plus the rubber element to the
;;; live cursor. g_awaiting gates display, so a stale value never shows.
;;;
;;; KINDs the shell understands:
;;;   SEGMENT  p0            -- a rubber line p0 -> cursor (LINE, the line chain)
;;;   POLYLINE p0 p1 ... pk  -- the committed chain p0..pk, plus pk -> cursor
;;;   CIRCLE   centre        -- a ghost circle, radius = distance centre -> cursor
;;;   ELLIPSE  a1 a2         -- a ghost ellipse on axis a1-a2, the other semi-axis
;;;                            = distance (midpoint a1 a2) -> cursor

(defparameter +cadgui-preview-symbol+ "*CADGUI-PREVIEW*"
  "The AutoLISP global the draw forms publish the pending-element preview to.")

(defun cadgui-preview (&optional context)
  "The pending-element preview the active draw command published to the AutoLISP
global *CADGUI-PREVIEW*, as (KIND (X0 Y0) (X1 Y1) ...) -- KIND a keyword, each
point a list of two CL doubles -- or NIL when no command is mid-read. The shell
pulls this when a getpoint blocks and draws the ghost to the cursor (B1).

CONTEXT, when given (an evaluation-context), reads the global in THAT document's
namespace. The draw form's (setq *CADGUI-PREVIEW* ...) runs in the current
document's namespace; the single-document shell reads it back in that same
(default) context, but the MDI driver thread's default context is NOT a
document's, so it must pass the document's context (see cadgui-doc-preview) --
without it the read found the variable unbound and the MDI ghost never showed."
  (let ((sym (clautolisp.autolisp-runtime:find-autolisp-symbol +cadgui-preview-symbol+)))
    (when sym
      (multiple-value-bind (val boundp)
          (if context
              (clautolisp.autolisp-runtime:lookup-variable sym context)
              (clautolisp.autolisp-runtime:lookup-variable sym))
       (when boundp
        (when (and (consp val) (rest val))
          (let ((kind (first val)))
            (cons (intern (string-upcase
                           (if (typep kind 'clautolisp.autolisp-runtime:autolisp-string)
                               (clautolisp.autolisp-runtime:autolisp-string-value kind)
                               (princ-to-string kind)))
                          :keyword)
                  (loop for p in (rest val)
                        when (and (consp p) (numberp (first p)) (numberp (second p)))
                          collect (list (%df (first p)) (%df (second p))))))))))))

(defparameter +cadgui-hover-infer-symbol+ "*CADGUI-HOVER-INFER*"
  "The AutoLISP global the general DIM command sets non-nil while it is picking the
object to dimension, so the shell shows the live entity hover-highlight during the
object pick (feat-cadgui-interactive-dim-command slice 5).")

(defun cadgui-hover-infer (&optional context)
  "T when a command (the general DIM) has published a non-nil *CADGUI-HOVER-INFER* in
CONTEXT's namespace -- it is picking an object and wants the live hover-highlight shown
during the pick (the shell suppresses the idle hover-highlight while a command is
reading, so this flag re-enables it for the duration of the DIM object pick) -- else
NIL. The MDI peer is cadgui-doc-hover-infer; see cadgui-preview for why the MDI driver
thread must read the global through the document's own context."
  (let ((sym (clautolisp.autolisp-runtime:find-autolisp-symbol +cadgui-hover-infer-symbol+)))
    (when sym
      (multiple-value-bind (val boundp)
          (if context
              (clautolisp.autolisp-runtime:lookup-variable sym context)
              (clautolisp.autolisp-runtime:lookup-variable sym))
        (and boundp (clautolisp.autolisp-runtime:autolisp-true-p val) t)))))

(defun cadgui-infer-dim-type (host handle)
  "The dimension type the general DIM command infers for HOST's entity named by the
display-list HANDLE (a string): \"LINEAR\" for a LINE, \"DIAMETER\" for a CIRCLE,
\"RADIUS\" for an ARC, else \"\" (no inference). The shell shows this as a short hint
beside the object hover-highlighted during the DIM object pick (slice 5); it is the
single source of the inference the DIM action form's cond also follows. A missing or
non-dimensionable entity yields \"\", never an error (the shell reads it per hover)."
  (let ((entity (and (stringp handle) (plusp (length handle))
                     (ignore-errors
                       (clautolisp.cador:cador-find-entity-by-handle host handle)))))
    (if entity
        (case (clautolisp.cador:entity-handle-kind entity)
          (:line "LINEAR")
          (:circle "DIAMETER")
          (:arc "RADIUS")
          (t ""))
        "")))

;;; --- model builders: populate the model via the REAL cador HAL --------

(defun cadgui-add-line (x1 y1 x2 y2 &key (layer "0") color)
  "Add a LINE to the active drawing through the cador HAL. Returns its ename."
  (let ((host (cadgui-session-host (cadgui-session-or-start))))
    (clautolisp.autolisp-host:host-entmake
     host
     (append (list (cons 0 "LINE") (cons 8 layer))
             (when color (list (cons 62 color)))
             (list (cons 10 (list (%df x1) (%df y1) 0d0))
                   (cons 11 (list (%df x2) (%df y2) 0d0)))))))

(defun cadgui-add-circle (cx cy r &key (layer "0") color)
  "Add a CIRCLE to the active drawing through the cador HAL. Returns its ename."
  (let ((host (cadgui-session-host (cadgui-session-or-start))))
    (clautolisp.autolisp-host:host-entmake
     host
     (append (list (cons 0 "CIRCLE") (cons 8 layer))
             (when color (list (cons 62 color)))
             (list (cons 10 (list (%df cx) (%df cy) 0d0)) (cons 40 (%df r)))))))

;;; --- system variables: the sysvar-set surface -------------------------
;;; get-state already REPORTS the sysvar table (cadgui-workspace-sysvars); these
;;; are the write side, so a GUI settings widget / an AI driver SETS a system
;;; variable through the one action layer (the :set-sysvar action) rather than
;;; touching the host. host-setvar validates + coerces the value to the sysvar's
;;; kind and signals on an unknown or read-only name.

(defun cadgui-get-sysvar (name)
  "The current value of system variable NAME on the active drawing (getvar), or
NIL for an unknown name. A string sysvar is returned as a plain CL string --
getvar wraps strings in an autolisp-string for AutoLISP consumption; this read
side unwraps it, so the value is in the same native form get-state reports
(cadgui-workspace-sysvars) and is directly usable by a GUI / AI / test driver."
  (let* ((host (cadgui-session-host (cadgui-session-or-start)))
         (value (clautolisp.autolisp-host:host-getvar host name)))
    (if (typep value 'clautolisp.autolisp-runtime:autolisp-string)
        (clautolisp.autolisp-runtime:autolisp-string-value value)
        value)))

(defun cadgui-set-sysvar (name value)
  "Set system variable NAME to VALUE on the active drawing (setvar) through the
cador HAL; returns the coerced value stored. Signals on an unknown or read-only
sysvar."
  (let ((host (cadgui-session-host (cadgui-session-or-start))))
    (clautolisp.autolisp-host:host-setvar host name value)))

(defun %cadgui-autolisp-literal (value)
  "Render VALUE as an AutoLISP literal for a (setvar NAME <literal>) command
string -- strings quoted, integers/reals printed, anything else via ~A."
  (typecase value
    (string  (format nil "~S" value))   ; "foo" -> the AutoLISP string literal "foo"
    (integer (format nil "~D" value))
    (real    (format nil "~F" value))
    (t       (format nil "~A" value))))

;;; --- command evaluation (slice E) -------------------------------------
;;; cadgui-eval-command evaluates an AutoLISP string against the active drawing
;;; through the REAL engine (run-autolisp-string + the core builtins, with the
;;; session host bound to our cador document). So a typed LISP C: command, or
;;; (command ...) / (entmake ...), runs and DRAWS; and any getpoint/entsel it
;;; performs reads the canvas through the slice-D input stream. Returns the new
;;; scene entity count, so the shell knows a regen (repaint) is due.

(defun %cadgui-setup-context (context host)
  "run-autolisp-string setup-fn: install the core builtins and bind the fresh
session's host to our persistent cador document, so commands draw on it."
  (clautolisp.autolisp-builtins-core:install-core-builtins)
  (clautolisp.autolisp-runtime:set-runtime-session-host
   (clautolisp.autolisp-runtime:evaluation-context-session context)
   host))

(defun cadgui-eval-command* (string)
  "Evaluate STRING as AutoLISP against the active drawing and return the FORM's
value (the value of the last form) -- for a REPL that echoes result:."
  (let ((host (cadgui-session-host (cadgui-session-or-start))))
    (clautolisp.autolisp-runtime:run-autolisp-string
     string
     :setup-fn (lambda (context) (%cadgui-setup-context context host)))))

(defun cadgui-eval-command (string)
  "Evaluate STRING as AutoLISP against the active drawing and return the new
scene entity count (the regen signal)."
  (cadgui-eval-command* string)
  (cadgui-entity-count))

;;; --- command-line REPL transcript (cadgui-interactive-ux-pass1 A3) ----------
;;; The command line is a REPL: a typed form echoes `command: <input>', then the
;;; command's printed output (princ/print, captured off *standard-output*), then
;;; `result: <value>' (the AutoLISP prin1 of the form's value), the whole block
;;; framed with a leading and trailing newline. The transcript goes to the GUI
;;; console through *cadgui-console-hook* (set by the shell), or to
;;; *standard-output* when there is no hook (tests / terminal).

(defvar *cadgui-console-hook* nil
  "NIL, or a function of one STRING appending text to the GUI console. When set,
the command-line REPL transcript is routed through it; otherwise to
*standard-output*.")

(defun cadgui-console-emit (text)
  "Append TEXT to the GUI console (via *cadgui-console-hook*), or, with no hook,
to *standard-output*."
  (if *cadgui-console-hook*
      (funcall *cadgui-console-hook* text)
      (write-string text *standard-output*))
  (values))

(defun cadgui-result-string (value)
  "The AutoLISP prin1 representation of VALUE, for the result: line."
  (handler-case
      (clautolisp.autolisp-builtins-core:autolisp-value->string value nil)
    (error () (princ-to-string value))))

(defun cadgui-repl-transcript (input printed value)
  "The REPL transcript block for INPUT: the echoed command, the PRINTED output (if
any), and the result, newline-framed (a leading and trailing newline whether or
not the command printed them)."
  (with-output-to-string (s)
    (terpri s)
    (format s "command: ~A~%" input)
    (when (plusp (length printed))
      (write-string printed s)
      (unless (char= (char printed (1- (length printed))) #\Newline) (terpri s)))
    (format s "result: ~A~%" (cadgui-result-string value))))

(defun cadgui-run-command-line (input thunk)
  "Run a command line as a REPL step: evaluate THUNK capturing its AutoLISP printed
output, then emit the transcript for INPUT to the console. Returns THUNK's value."
  (let (value printed)
    (let ((out (make-string-output-stream)))
      (let ((*standard-output* out)) (setf value (funcall thunk)))
      (setf printed (get-output-stream-string out)))
    (cadgui-console-emit (cadgui-repl-transcript input printed value))
    value))

(defun cadgui-report-unknown-command (input name)
  "Emit an `Unknown command' transcript for INPUT (whose command NAME is not known)
to the console."
  (cadgui-console-emit
   (format nil "~%command: ~A~%Unknown command \"~A\".~%" input name))
  (values))
