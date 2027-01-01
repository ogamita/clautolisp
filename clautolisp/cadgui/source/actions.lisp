;;;; cadgui action layer -- SLICE 1: a central action registry, one uniform
;;;; dispatch entry point, and an introspection API. cadgui-action-layer.issue.
;;;;
;;;; The point of the epic: the layer a TEST harness drives and the layer an AI
;;;; agent drives are the SAME layer. Every user-facing operation is registered
;;;; ONCE (stable id, typed params, docstring, category) and invoked through the
;;;; single entry point CADGUI-INVOKE-ACTION -- the GUI, the CLI, scripts and an
;;;; AI driver are all just callers; nothing mutates app state by another route.
;;;;
;;;; Slice 1 delivers the registry + dispatch + introspection and registers the
;;;; existing drawing / query / selection operations. OUT of slice 1 (later
;;;; slices): typed-arg coercion/validation, the structured interaction protocol
;;;; (typed input requests + event stream), menu/ribbon/dialog surfaces, and the
;;;; CI driveability guard that FAILS the build unless every action is
;;;; registered + reachable + headlessly tested.

(in-package #:clautolisp.cadgui)

(defstruct (cadgui-action (:conc-name action-))
  (id       nil :type symbol)     ; stable keyword id, e.g. :add-line
  (params   nil)                  ; ((NAME TYPE DOC) ...), for introspection
  (doc      ""  :type string)
  (category nil :type symbol)     ; :draw :edit :view :select :query :script ...
  (fn       nil)                  ; the SINGLE-SESSION implementation: (apply fn args)
  ;; GUI-COMMAND: NIL, or a function of the action's ARGS returning the AutoLISP
  ;; command TEXT the MDI workspace dispatch feeds to a document's command loop
  ;; (CADGUI-WORKSPACE-INVOKE-ACTION). An action is "document-feedable" iff this
  ;; is non-NIL -- i.e. it can run inside a scheduler document context (where its
  ;; getpoints park on that document's canvas), not only on the single session.
  (gui-command nil))

(defvar *cadgui-actions* (make-hash-table :test 'eq)
  "The action registry: ID -> CADGUI-ACTION. The single surface the GUI, the
-command CLI, scripts and an AI driver all invoke (CADGUI-INVOKE-ACTION) and
introspect (CADGUI-LIST-ACTIONS / CADGUI-DESCRIBE-ACTION).")

(define-condition cadgui-unknown-action (error)
  ((id :initarg :id :reader cadgui-unknown-action-id))
  (:report (lambda (c s) (format s "No cadgui action ~S." (cadgui-unknown-action-id c)))))

(define-condition cadgui-action-not-feedable (error)
  ((id :initarg :id :reader cadgui-action-not-feedable-id))
  (:report (lambda (c s)
             (format s "cadgui action ~S is not document-feedable (no GUI command ~
text); it cannot be invoked against an MDI document."
                     (cadgui-action-not-feedable-id c)))))

(defvar *cadgui-action-coverage* nil
  "NIL (off) or a hash-table that CADGUI-INVOKE-ACTION records each invoked action
ID into. The driveability guard (slice D) binds it while driving every action, so
coverage is tied to REAL dispatch through the single entry point, not a hand list.")

(defvar *cadgui-transcript* nil
  "NIL (off) or a header cons whose CDR accumulates (:invoke ID . ARGS) entries,
newest first -- the record/replay transcript (slice E). CADGUI-INVOKE-ACTION
pushes to it when it is non-nil; CADGUI-RECORDING-TRANSCRIPT binds and reads it.")

(defun cadgui-register-action (id &key params (doc "") category fn gui-command)
  "Register (or replace) the action ID (a keyword). PARAMS is a list of
(NAME TYPE DOC) for introspection; FN is the single-session implementation.
GUI-COMMAND, when supplied, is a function of the action's ARGS returning the
AutoLISP command text the MDI workspace dispatch feeds to a document (making the
action document-feedable). Returns ID."
  (check-type id keyword)
  (check-type fn (or function symbol))
  (check-type gui-command (or null function symbol))
  (setf (gethash id *cadgui-actions*)
        (make-cadgui-action :id id :params params :doc (or doc "")
                            :category category :fn fn :gui-command gui-command))
  id)

(defun cadgui-invoke-action (id &rest args)
  "Invoke the registered action ID with ARGS. THE single dispatch entry point --
the GUI, CLI, scripts and AI driver all call this; nothing mutates app state by
another route (the invariant a later driveability guard enforces). Signals
CADGUI-UNKNOWN-ACTION when ID is not registered."
  (let ((a (gethash id *cadgui-actions*)))
    (unless a (error 'cadgui-unknown-action :id id))
    ;; Record dispatch for the driveability guard (coverage) and record/replay
    ;; (transcript) -- both hang off THE single entry point, so nothing that
    ;; mutates app state escapes them.
    (when *cadgui-action-coverage* (setf (gethash id *cadgui-action-coverage*) t))
    (when *cadgui-transcript* (push (list* :invoke id args) (cdr *cadgui-transcript*)))
    (apply (action-fn a) args)))

(defun cadgui-list-actions (&optional category)
  "Ids of all registered actions (or those in CATEGORY), sorted by name."
  (sort (loop for a being the hash-values of *cadgui-actions*
              when (or (null category) (eq category (action-category a)))
                collect (action-id a))
        #'string< :key #'symbol-name))

(defun cadgui-describe-action (id)
  "A plist (:id :category :doc :params) describing action ID, or NIL -- the
structured self-description an AI driver reads to discover what is possible."
  (let ((a (gethash id *cadgui-actions*)))
    (when a
      (list :id (action-id a) :category (action-category a)
            :doc (action-doc a) :params (action-params a)))))

;;; --- command-line input translation (bare command names dispatch as commands) -
;;;
;;; A CAD command line is NOT a lisp REPL: typing LINE<Enter> must START the LINE
;;; command, not evaluate the symbol LINE. cador's (command ...) is token-based --
;;; (command "LINE") with no tokens draws nothing -- so a bare known DRAW command
;;; dispatches the INTERACTIVE action form (the one the menu feeds, which reads its
;;; points via getpoint and parks on the canvas). A line beginning with ( ' or ! is
;;; a lisp expression; a first token that is neither lisp nor a known command is an
;;; "unknown command". cadgui-2-qt6-gui-host / cadgui-interactive-ux-pass1 (A1).

(defparameter *cadgui-command-actions*
  '(("LINE" . :draw-lines) ("PLINE" . :draw-polyline) ("POLYLINE" . :draw-polyline)
    ("CIRCLE" . :draw-circle) ("ARC" . :draw-arc)
    ("RECTANG" . :draw-rectangle) ("RECTANGLE" . :draw-rectangle)
    ("POLYGON" . :draw-polygon) ("ELLIPSE" . :draw-ellipse) ("SPLINE" . :draw-spline)
    ("DONUT" . :draw-donut) ("DOUGHNUT" . :draw-donut) ("SOLID" . :draw-solid)
    ("MLINE" . :draw-mline) ("POINT" . :draw-point)
    ("TEXT" . :draw-text) ("DTEXT" . :draw-text) ("MTEXT" . :draw-mtext)
    ("HATCH" . :hatch) ("BHATCH" . :hatch) ("HATCHEDIT" . :hatchedit)
    ("BOUNDARY" . :boundary) ("BPOLY" . :boundary)
    ("DIM" . :dim) ("DIMENSION" . :dim)
    ("DIMLINEAR" . :dim-linear) ("DIMALIGNED" . :dim-aligned)
    ("DIMANGULAR" . :dim-angular) ("DIMRADIUS" . :dim-radius)
    ("DIMDIAMETER" . :dim-diameter) ("DIMCENTER" . :dim-center)
    ("DIMORDINATE" . :dim-ordinate) ("QDIM" . :qdim)
    ("LEADER" . :leader) ("QLEADER" . :qleader) ("MLEADER" . :mleader))
  "Command name (UPPERCASE) -> the cadgui action id whose interactive AutoLISP form
starts that command reading its input from the canvas. A bare command name on the
command line dispatches this form. The seed of the eventual PGP alias table.")

(defun %cadgui-split-tokens (string)
  "Whitespace-split STRING into its non-empty tokens."
  (let ((tokens '()) (start nil) (len (length string)))
    (dotimes (i len)
      (let ((ws (member (char string i) '(#\Space #\Tab #\Newline #\Return))))
        (cond ((and ws start) (push (subseq string start i) tokens) (setf start nil))
              ((and (not ws) (null start)) (setf start i)))))
    (when start (push (subseq string start) tokens))
    (nreverse tokens)))

(defun cadgui-translate-input-line (line)
  "Translate a raw command-line INPUT string into the AutoLISP SOURCE to evaluate.
Returns (values SOURCE KIND NAME PROJECTED):
 - :empty   -- blank line; SOURCE nil.
 - :lisp    -- a lisp expression (LINE began with ( ' or !); SOURCE is it (for !
   the bang is stripped), or a first token that reads as data (a number/point).
 - :command -- a command line; SOURCE is the AutoLISP that runs it: the interactive
   action form for a bare known draw command, else (command \"NAME\" arg ...). NAME
   is the command name.
 - :unknown -- a bare first token that is neither lisp nor a known command; SOURCE
   nil, NAME the normalised token.
PROJECTED is non-nil when the command carried a leading \"-\" asking for its user
interface to be projected onto the command prompt (BricsCAD/AutoCAD \"-COMMAND\"
convention): \"-LINE\" runs LINE, but its prompts/reads are meant to appear at and be
read from the command line rather than driven only through the GUI. A \"-FOO\" for
which a command literally named \"-FOO\" is registered is NOT projection -- that
explicit dash command wins and runs as itself (PROJECTED nil)."
  (let ((s (string-trim '(#\Space #\Tab #\Newline #\Return) line)))
    (cond
      ((zerop (length s)) (values nil :empty nil nil))
      ((find (char s 0) "('") (values s :lisp nil nil))
      ((char= (char s 0) #\!)
       (values (string-trim '(#\Space #\Tab) (subseq s 1)) :lisp nil nil))
      (t
       (let* ((tokens (%cadgui-split-tokens s))
              (raw (first tokens))
              ;; A leading "-" projects the command's UI onto the command prompt,
              ;; UNLESS a distinct command literally named "-FOO" is registered
              ;; (that explicit dash command takes precedence and runs as itself).
              (projected (and (stringp raw) (> (length raw) 1)
                              (char= (char raw 0) #\-)
                              (not (clautolisp.cador:cador-known-command-p raw))
                              (clautolisp.cador:cador-known-command-p (subseq raw 1))))
              (eff (if projected (subseq raw 1) raw))
              (name (clautolisp.cador:cador-command-name eff)))
         (cond
           ((null name) (values s :lisp nil nil)) ; a number / point / data token -> lisp
           ((clautolisp.cador:cador-known-command-p eff)
            (if (rest tokens)
                (values (format nil "(command ~S~{ ~S~})" name (rest tokens))
                        :command name projected)
                (let* ((id (cdr (assoc name *cadgui-command-actions* :test #'string=)))
                       (a (and id (gethash id *cadgui-actions*)))
                       (guicmd (and a (action-gui-command a))))
                  (if guicmd
                      (values (funcall guicmd) :command name projected)
                      (values (format nil "(command ~S)" name) :command name projected)))))
           (t (values nil :unknown name nil))))))))

;; cadgui-report-unknown-command lives in protocol.lisp (the REPL transcript).

;;; --- the built-in actions: the existing cadgui operations, registered once ---

;; The AutoLISP a Draw-menu action issues. Factored so the single-session fn and
;; the MDI command-text renderer stay the ONE source of truth. Both commands read
;; their geometry INTERACTIVELY: getpoint / getdist park on the active canvas (in
;; the single session, on the runner thread's input hook; in the MDI workspace, on
;; the document's scheduler context). NB cador's (command ...) is token-based --
;; (command "LINE") with no tokens draws nothing -- so the getpoints are what make
;; the menu interactive. The trailing "" is the RETURN that ends LINE after the one
;; segment: since cadgui-3 a LINE whose tokens run out without a terminator STAYS
;; ACTIVE and parks for more canvas points, so this discrete two-point form must end
;; itself explicitly (cadgui-3-2d-parity deliverable 1).
(defparameter +cadgui-draw-line-command+
  "(progn (setq *cadgui-preview* nil) (setq cadgui-ln-p0 (getpoint \"Specify first point: \")) (if cadgui-ln-p0 (progn (setq *cadgui-preview* (list \"SEGMENT\" cadgui-ln-p0)) (setq cadgui-ln-p1 (getpoint \"Specify next point: \")) (setq *cadgui-preview* nil) (if cadgui-ln-p1 (command \"LINE\" cadgui-ln-p0 cadgui-ln-p1 \"\")))))"
  "The :draw-line action's AutoLISP: LINE reading its two endpoints via getpoint. Before
the second read it publishes a SEGMENT preview anchored at the first point, so the shell
rubber-bands a ghost line from it to the cursor (cadgui-interactive-ux-pass1 B1).")
(defparameter +cadgui-draw-circle-command+
  "(progn
     (setq *cadgui-preview* nil)
     (initget \"2P 3P Ttr Ttt\")
     (setq cadgui-ci-c (getpoint \"Specify center point or [2P/3P/Ttr/Ttt]: \"))
     (cond
       ((null cadgui-ci-c) nil)
       ((= cadgui-ci-c \"Ttr\") (command \"CLAL-CIRCLE-TTR\"))
       ((= cadgui-ci-c \"Ttt\") (command \"CLAL-CIRCLE-TTT\"))
       ((= cadgui-ci-c \"2P\")
        (setq cadgui-ci-p1 (getpoint \"Specify first end of circle diameter: \"))
        (if cadgui-ci-p1
            (progn
              (setq *cadgui-preview* (list \"SEGMENT\" cadgui-ci-p1))
              (setq cadgui-ci-p2 (getpoint cadgui-ci-p1 \"Specify second end of circle diameter: \"))
              (setq *cadgui-preview* nil)
              (if cadgui-ci-p2
                  (command \"CIRCLE\"
                           (list (/ (+ (car cadgui-ci-p1) (car cadgui-ci-p2)) 2.0)
                                 (/ (+ (cadr cadgui-ci-p1) (cadr cadgui-ci-p2)) 2.0)
                                 0.0)
                           (/ (distance cadgui-ci-p1 cadgui-ci-p2) 2.0))))))
       ((= cadgui-ci-c \"3P\")
        (setq cadgui-ci-p1 (getpoint \"Specify first point on circle: \"))
        (setq cadgui-ci-p2 nil cadgui-ci-p3 nil)
        (if cadgui-ci-p1
            (setq cadgui-ci-p2 (getpoint \"Specify second point on circle: \")))
        (if cadgui-ci-p2
            (setq cadgui-ci-p3 (getpoint \"Specify third point on circle: \")))
        (if cadgui-ci-p3
            (progn
              (setq cadgui-ci-ax (car cadgui-ci-p1) cadgui-ci-ay (cadr cadgui-ci-p1))
              (setq cadgui-ci-bx (car cadgui-ci-p2) cadgui-ci-by (cadr cadgui-ci-p2))
              (setq cadgui-ci-dx (car cadgui-ci-p3) cadgui-ci-dy (cadr cadgui-ci-p3))
              (setq cadgui-ci-den
                    (* 2.0 (+ (* cadgui-ci-ax (- cadgui-ci-by cadgui-ci-dy))
                              (* cadgui-ci-bx (- cadgui-ci-dy cadgui-ci-ay))
                              (* cadgui-ci-dx (- cadgui-ci-ay cadgui-ci-by)))))
              (if (/= cadgui-ci-den 0.0)
                  (progn
                    (setq cadgui-ci-a2 (+ (* cadgui-ci-ax cadgui-ci-ax) (* cadgui-ci-ay cadgui-ci-ay)))
                    (setq cadgui-ci-b2 (+ (* cadgui-ci-bx cadgui-ci-bx) (* cadgui-ci-by cadgui-ci-by)))
                    (setq cadgui-ci-d2 (+ (* cadgui-ci-dx cadgui-ci-dx) (* cadgui-ci-dy cadgui-ci-dy)))
                    (setq cadgui-ci-ux
                          (/ (+ (* cadgui-ci-a2 (- cadgui-ci-by cadgui-ci-dy))
                                (* cadgui-ci-b2 (- cadgui-ci-dy cadgui-ci-ay))
                                (* cadgui-ci-d2 (- cadgui-ci-ay cadgui-ci-by)))
                             cadgui-ci-den))
                    (setq cadgui-ci-uy
                          (/ (+ (* cadgui-ci-a2 (- cadgui-ci-dx cadgui-ci-bx))
                                (* cadgui-ci-b2 (- cadgui-ci-ax cadgui-ci-dx))
                                (* cadgui-ci-d2 (- cadgui-ci-bx cadgui-ci-ax)))
                             cadgui-ci-den))
                    (setq cadgui-ci-ctr (list cadgui-ci-ux cadgui-ci-uy 0.0))
                    (command \"CIRCLE\" cadgui-ci-ctr (distance cadgui-ci-ctr cadgui-ci-p1)))))))
       (t
        (setq *cadgui-preview* (list \"CIRCLE\" cadgui-ci-c))
        (initget \"Diameter\")
        (setq cadgui-ci-r (getdist cadgui-ci-c \"Specify radius or [Diameter]: \"))
        (setq *cadgui-preview* nil)
        (cond
          ((null cadgui-ci-r) nil)
          ((= cadgui-ci-r \"Diameter\")
           (setq cadgui-ci-d (getdist cadgui-ci-c \"Specify diameter: \"))
           (if cadgui-ci-d (command \"CIRCLE\" cadgui-ci-c (/ cadgui-ci-d 2.0))))
          (t (command \"CIRCLE\" cadgui-ci-c cadgui-ci-r))))))"
  "The :draw-circle action's AutoLISP: CIRCLE with the BricsCAD geometry options. The
first read offers [2P/3P] (initget), so getpoint returns a centre point, nil, or a
keyword string:

 - a centre point : then read the radius with (getdist CENTRE ...), which offers
                    [Diameter] -- getdist based at the centre resolves on a single pick
                    (distance centre->rim), so the radius is click-drivable and a typed
                    radius still works; Diameter reads a distance and halves it. While
                    the radius is read a CIRCLE preview grows from the centre (B1);
 - \"2P\"           : two points on the diameter -> centre at their midpoint, radius half
                    their distance;
 - \"3P\"           : three points on the circle -> the circumcircle (centre from the
                    perpendicular-bisector intersection; collinear points, den = 0, draw
                    nothing).

The 2P/3P/Diameter/centre paths end in (command \"CIRCLE\" CENTRE RADIUS), the engine's
centre+radius form. Ttr (tangent-tangent-radius) and Ttt (tangent-tangent-tangent) are a
different KIND of construction -- they SELECT objects and solve a tangency constraint,
which this point-reading form cannot express -- so they dispatch to the engine commands
CLAL-CIRCLE-TTR / CLAL-CIRCLE-TTT (command-tangent.lisp), which do the selection, solve
(the solution nearest the pick points), and draw. This increment solves Ttr for
lines/circles and Ttt for three lines; curved-object Ttt is deferred
(deferred-cadgui-circle-tangent-curved).")
(defparameter +cadgui-draw-lines-command+
  "(progn
     (setq *cadgui-preview* nil)
     (setq cadgui-ls-first (getpoint \"Specify first point: \"))
     (if cadgui-ls-first
         (progn
           (setq cadgui-ls-pts (list cadgui-ls-first))
           (setq *cadgui-preview* (list \"SEGMENT\" cadgui-ls-first))
           (setq cadgui-ls-go t)
           (while cadgui-ls-go
             (setq cadgui-ls-cur (car cadgui-ls-pts))
             (setq cadgui-ls-n (length cadgui-ls-pts))
             (if (>= cadgui-ls-n 2)
                 (initget \"Close Undo Angle Length\")
                 (initget \"Angle\"))
             (setq cadgui-ls-in
                   (getpoint cadgui-ls-cur
                             (if (>= cadgui-ls-n 2)
                                 \"Specify next point or [Close/Undo/Angle/Length]: \"
                                 \"Specify next point or [Angle]: \")))
             (cond
               ((null cadgui-ls-in)
                (setq cadgui-ls-go nil))
               ((listp cadgui-ls-in)
                (command \"LINE\" cadgui-ls-cur cadgui-ls-in \"\")
                (setq cadgui-ls-pts (cons cadgui-ls-in cadgui-ls-pts))
                (setq *cadgui-preview* (list \"SEGMENT\" cadgui-ls-in)))
               ((= cadgui-ls-in \"Close\")
                (if (>= cadgui-ls-n 2)
                    (command \"LINE\" cadgui-ls-cur cadgui-ls-first \"\"))
                (setq cadgui-ls-go nil))
               ((= cadgui-ls-in \"Undo\")
                (if (>= cadgui-ls-n 2)
                    (progn
                      (entdel (entlast))
                      (setq cadgui-ls-pts (cdr cadgui-ls-pts))
                      (setq *cadgui-preview* (list \"SEGMENT\" (car cadgui-ls-pts))))))
               ((= cadgui-ls-in \"Angle\")
                (setq cadgui-ls-ang (getangle cadgui-ls-cur \"Specify angle: \"))
                (if cadgui-ls-ang
                    (progn
                      (setq cadgui-ls-len (getdist cadgui-ls-cur \"Specify length: \"))
                      (if cadgui-ls-len
                          (progn
                            (setq cadgui-ls-new (polar cadgui-ls-cur cadgui-ls-ang cadgui-ls-len))
                            (command \"LINE\" cadgui-ls-cur cadgui-ls-new \"\")
                            (setq cadgui-ls-pts (cons cadgui-ls-new cadgui-ls-pts))
                            (setq *cadgui-preview* (list \"SEGMENT\" cadgui-ls-new)))))))
               ((= cadgui-ls-in \"Length\")
                (if (>= cadgui-ls-n 2)
                    (progn
                      (setq cadgui-ls-dir (angle (cadr cadgui-ls-pts) cadgui-ls-cur))
                      (setq cadgui-ls-len (getdist cadgui-ls-cur \"Specify length: \"))
                      (if cadgui-ls-len
                          (progn
                            (setq cadgui-ls-new (polar cadgui-ls-cur cadgui-ls-dir cadgui-ls-len))
                            (command \"LINE\" cadgui-ls-cur cadgui-ls-new \"\")
                            (setq cadgui-ls-pts (cons cadgui-ls-new cadgui-ls-pts))
                            (setq *cadgui-preview* (list \"SEGMENT\" cadgui-ls-new)))))))
               (t nil)))))
     (setq *cadgui-preview* nil))"
  "The :draw-lines action's AutoLISP: the BricsCAD _LINE -- a VARIABLE-point line
chain with options. It reads a first point (remembered as cadgui-ls-first, for Close),
pushes it on the point stack cadgui-ls-pts (newest first), then LOOPS. Each turn it
offers Angle always, and Close/Undo/Length once at least one segment exists (>= 2 points,
matching BricsCAD), via initget + the prompt \"Specify next point or [...]\". getpoint
then returns either a POINT, nil (Enter/Escape -> end the chain, not the command loop),
or one of the keyword strings (host-getpoint honours initget keywords since 2.5.126):

 - a POINT       : draw a LINE from the current point to it, push it, continue;
 - \"Close\"       : draw a final LINE back to cadgui-ls-first and end;
 - \"Undo\"        : delete the last segment (entdel entlast) and pop the stack,
                   stepping the chain back one point;
 - \"Angle\"       : read an angle then a length and place the next point by polar
                   (direction fixed by the angle);
 - \"Length\"      : read a length and place the next point by polar along the SAME
                   direction as the previous segment (angle prev -> current).

Between picks it publishes a SEGMENT preview anchored at the current point, so the shell
rubber-bands a ghost segment to the cursor (cadgui-interactive-ux-pass1 B1). CIRCLE-style
Ttr/Ttt and other geometry are not part of LINE; LINE's option set is complete here.")
(defparameter +cadgui-draw-arc-command+
  "(command \"ARC\" (getpoint \"Specify start point of arc: \") (getpoint \"Specify second point on arc: \") (getpoint \"Specify end point of arc: \"))"
  "The :draw-arc action's AutoLISP: ARC in its three-point form -- a start point, a
point ON the arc, and an end point (all getpoint), producing an ARC through the three.
Reuses cador's %cmd-arc (the Center and other keyword forms are available by typing the
command directly).")
(defparameter +cadgui-draw-rectangle-command+
  "(command \"RECTANG\" (getpoint \"Specify first corner point: \") (getpoint \"Specify other corner point: \"))"
  "The :draw-rectangle action's AutoLISP: RECTANG reading two opposite corners
(getpoint); it draws a CLOSED 4-vertex LWPOLYLINE rectangle whose sides are parallel to
the axes. Reuses cador's %cmd-rectang.")
(defparameter +cadgui-draw-polygon-command+
  "(progn (setq cadgui-pg-n (getreal \"Enter number of sides: \")) (setq cadgui-pg-c (getpoint \"Specify center of polygon: \")) (if (and cadgui-pg-n cadgui-pg-c) (command \"POLYGON\" cadgui-pg-n cadgui-pg-c \"_I\" (getdist cadgui-pg-c \"Specify radius of circle: \"))))"
  "The :draw-polygon action's AutoLISP: POLYGON reading the number of sides (getreal, a
whole number >= 3), a centre point (getpoint), then _Inscribed and the circumradius. The
radius is read with (getdist CENTRE) -- getdist WITH the centre as its base resolves on a
SINGLE pick (distance centre->picked vertex), so the radius is click-drivable, not a
typed-number-only (getdist) that would stall waiting for a second point. A typed number
still works. It draws a CLOSED regular polygon (an LWPOLYLINE) with its vertices on the
circle of that radius about the centre. Reuses cador's %cmd-polygon (the Edge and
Circumscribed forms are available by typing the command directly).")
(defparameter +cadgui-draw-ellipse-command+
  "(progn (setq *cadgui-preview* nil) (setq cadgui-el-p1 (getpoint \"Specify first endpoint of axis: \")) (if cadgui-el-p1 (progn (setq *cadgui-preview* (list \"SEGMENT\" cadgui-el-p1)) (setq cadgui-el-p2 (getpoint \"Specify other endpoint of axis: \")) (if cadgui-el-p2 (progn (setq *cadgui-preview* (list \"ELLIPSE\" cadgui-el-p1 cadgui-el-p2)) (setq cadgui-el-p3 (getpoint \"Specify endpoint of other axis: \")) (setq *cadgui-preview* nil) (if cadgui-el-p3 (command \"ELLIPSE\" cadgui-el-p1 cadgui-el-p2 (distance (list (/ (+ (car cadgui-el-p1) (car cadgui-el-p2)) 2.0) (/ (+ (cadr cadgui-el-p1) (cadr cadgui-el-p2)) 2.0) 0.0) cadgui-el-p3))))))) (setq *cadgui-preview* nil))"
  "The :draw-ellipse action's AutoLISP: ELLIPSE reading THREE picks (getpoint x3) -- the
two endpoints of one axis, then a third point whose distance from that axis's midpoint
sets the half-length of the OTHER axis. The other-axis half-length is computed in lisp
with (distance MIDPOINT p3), so every input is an ordinary canvas pick: the command is
click-drivable with exactly three clicks. (The old form's bare (getdist) could not consume
a pick -- it stalled waiting for a second point -- which is the observed \"nothing happens
after 3 clicks\".) Previews: a SEGMENT anchored at the first axis endpoint while reading
the second, then an ELLIPSE on the fixed axis while reading the third, so the shell shows
a ghost ellipse growing with the cursor (cadgui-interactive-ux-pass1 B1). Reuses cador's
%cmd-ellipse (the Center form is available by typing the command directly).")
(defparameter +cadgui-draw-text-command+
  "(command \"TEXT\" (getpoint \"Specify start point of text: \") (getreal \"Specify height: \") (getreal \"Specify rotation angle of text: \") (getstring \"Enter text: \"))"
  "The :draw-text action's AutoLISP: TEXT reading its insertion point (getpoint), text
height (getreal), rotation in degrees (getreal) and the string (getstring); it draws a
single-line TEXT entity. Reuses cador's %cmd-text (the Justify and Style options are
available by typing the command directly).")
(defparameter +cadgui-draw-mtext-command+
  "(command \"MTEXT\" (getpoint \"Specify first corner: \") (getpoint \"Specify opposite corner: \") (getstring \"Enter text: \") \"\")"
  "The :draw-mtext action's AutoLISP: MTEXT reading the two opposite corners of its text
box (getpoint, getpoint -- the width is the corners' X span) then one line of text
(getstring), the trailing \"\" ending text entry; it draws a multiline MTEXT entity.
Reuses cador's %cmd-mtext (the Height / Justify / Rotation options are available by
typing the command directly).")
;; The dimension + leader actions (the :annotate category). Each reads its
;; geometry interactively: point-based dimensions via getpoint, radial/center
;; dimensions pick their circle/arc via entsel, leaders read a vertex run plus an
;; annotation string. Reuse cador's DIM*/LEADER commands (command-dimension.lisp);
;; the measured value, DIMSTYLE options and text overrides are available by typing
;; the command directly.
(defparameter +cadgui-dim-command+
  "(progn (defun cadgui-dim-kwset (ty) (cond ((= ty \"LINE\") \"Aligned Horizontal Vertical Rotated Text Angle\") ((= ty \"CIRCLE\") \"Radius Diameter Jogged Text Angle\") ((= ty \"ARC\") \"Radius Diameter Length Jogged Text Angle\") (T nil))) (defun cadgui-dim-read-overrides (kwset / tk tx an ro r) (setq tk nil tx nil an nil ro nil) (initget kwset) (setq r (getpoint \"Specify dimension line location or option: \")) (while (= (type r) (quote STR)) (cond ((= r \"Text\") (setq tx (getstring t \"Dimension text: \"))) ((= r \"Angle\") (setq an (getreal \"Dimension text angle (degrees): \"))) ((= r \"Rotated\") (setq tk \"Rotated\" ro (getreal \"Dimension line angle (degrees): \"))) (T (setq tk r))) (initget kwset) (setq r (getpoint \"Specify dimension line location or option: \"))) (list tk tx an ro r)) (defun cadgui-dim-opts (tx an / o) (setq o nil) (if tx (setq o (append o (list \"_T\" tx)))) (if an (setq o (append o (list \"_A\" an)))) o) (setq *cadgui-preview* nil) (setq cadgui-dim-go t) (while cadgui-dim-go (setq *cadgui-hover-infer* t) (setq cadgui-dim-p1 (getpoint \"Select object to dimension, or specify first extension line origin (RETURN to end): \")) (setq *cadgui-hover-infer* nil) (if cadgui-dim-p1 (progn (setq cadgui-dim-sel (nentselp cadgui-dim-p1)) (if cadgui-dim-sel (progn (setq cadgui-dim-dxf (entget (car cadgui-dim-sel))) (setq cadgui-dim-ty (cdr (assoc 0 cadgui-dim-dxf))) (setq cadgui-dim-kw (cadgui-dim-kwset cadgui-dim-ty)) (if cadgui-dim-kw (progn (if (= cadgui-dim-ty \"LINE\") (setq *cadgui-preview* (list \"POLYLINE\" (cdr (assoc 10 cadgui-dim-dxf)) (cdr (assoc 11 cadgui-dim-dxf)))) (setq *cadgui-preview* (list \"SEGMENT\" (cdr (assoc 10 cadgui-dim-dxf))))) (setq cadgui-dim-ov (cadgui-dim-read-overrides cadgui-dim-kw)) (setq cadgui-dim-tk (nth 0 cadgui-dim-ov)) (setq cadgui-dim-tx (nth 1 cadgui-dim-ov)) (setq cadgui-dim-an (nth 2 cadgui-dim-ov)) (setq cadgui-dim-ro (nth 3 cadgui-dim-ov)) (setq cadgui-dim-pl (nth 4 cadgui-dim-ov)) (setq *cadgui-preview* nil) (if cadgui-dim-pl (if (= cadgui-dim-ty \"LINE\") (progn (setq cadgui-dim-e1 (cdr (assoc 10 cadgui-dim-dxf))) (setq cadgui-dim-e2 (cdr (assoc 11 cadgui-dim-dxf))) (cond ((and cadgui-dim-tk (= cadgui-dim-tk \"Aligned\")) (apply (quote command) (append (list \"DIMALIGNED\" \"\" cadgui-dim-p1) (cadgui-dim-opts cadgui-dim-tx cadgui-dim-an) (list cadgui-dim-pl)))) ((and cadgui-dim-tk (= cadgui-dim-tk \"Horizontal\")) (apply (quote command) (append (list \"DIMLINEAR\" \"\" cadgui-dim-p1 \"_H\") (cadgui-dim-opts cadgui-dim-tx cadgui-dim-an) (list cadgui-dim-pl)))) ((and cadgui-dim-tk (= cadgui-dim-tk \"Vertical\")) (apply (quote command) (append (list \"DIMLINEAR\" \"\" cadgui-dim-p1 \"_V\") (cadgui-dim-opts cadgui-dim-tx cadgui-dim-an) (list cadgui-dim-pl)))) ((and cadgui-dim-tk (= cadgui-dim-tk \"Rotated\")) (apply (quote command) (append (list \"DIMLINEAR\" \"\" cadgui-dim-p1 \"_R\" cadgui-dim-ro) (cadgui-dim-opts cadgui-dim-tx cadgui-dim-an) (list cadgui-dim-pl)))) (T (apply (quote command) (append (list \"DIMLINEAR\" \"\" cadgui-dim-p1) (cadgui-dim-opts cadgui-dim-tx cadgui-dim-an) (list cadgui-dim-pl)))))) (cond ((and cadgui-dim-tk (= cadgui-dim-tk \"Jogged\")) (setq cadgui-dim-dl (getpoint cadgui-dim-pl \"Specify dimension line location: \")) (if cadgui-dim-dl (progn (setq cadgui-dim-jg (getpoint \"Specify jog location: \")) (if cadgui-dim-jg (command \"DIMJOGGED\" cadgui-dim-p1 cadgui-dim-pl cadgui-dim-dl cadgui-dim-jg))))) ((and cadgui-dim-tk (= cadgui-dim-tk \"Radius\")) (apply (quote command) (append (list \"DIMRADIUS\" cadgui-dim-p1) (cadgui-dim-opts cadgui-dim-tx cadgui-dim-an) (list cadgui-dim-pl)))) ((and cadgui-dim-tk (= cadgui-dim-tk \"Diameter\")) (apply (quote command) (append (list \"DIMDIAMETER\" cadgui-dim-p1) (cadgui-dim-opts cadgui-dim-tx cadgui-dim-an) (list cadgui-dim-pl)))) ((and cadgui-dim-tk (= cadgui-dim-tk \"Length\")) (apply (quote command) (append (list \"DIMARC\" cadgui-dim-p1) (cadgui-dim-opts cadgui-dim-tx cadgui-dim-an) (list cadgui-dim-pl)))) (T (if (= cadgui-dim-ty \"ARC\") (apply (quote command) (append (list \"DIMRADIUS\" cadgui-dim-p1) (cadgui-dim-opts cadgui-dim-tx cadgui-dim-an) (list cadgui-dim-pl))) (apply (quote command) (append (list \"DIMDIAMETER\" cadgui-dim-p1) (cadgui-dim-opts cadgui-dim-tx cadgui-dim-an) (list cadgui-dim-pl))))))))) (princ \"Object not valid for DIM; pick a line, circle or arc. \"))) (progn (setq cadgui-dim-p2 (getpoint cadgui-dim-p1 \"Specify second extension line origin: \")) (if cadgui-dim-p2 (progn (setq *cadgui-preview* (list \"POLYLINE\" cadgui-dim-p1 cadgui-dim-p2)) (setq cadgui-dim-p3 (getpoint \"Specify dimension line location: \")) (if cadgui-dim-p3 (command \"DIMLINEAR\" cadgui-dim-p1 cadgui-dim-p2 cadgui-dim-p3)) (setq *cadgui-preview* nil)))))) (setq cadgui-dim-go nil))))"
  "The :dim action's AutoLISP: the general DIM command (AutoCAD 2016+/BricsCAD model).
It loops reading a pick point (getpoint). If an object lies at that point (nentselp, a
non-interactive point pick) it INFERS the dimension type from the object's DXF type and
then reads the dimension-line location, accepting PER-OBJECT TYPE-OVERRIDE keywords first
(initget/getpoint): for a LINE, Aligned / Horizontal / Vertical / Rotated <deg>; for a
CIRCLE or ARC, Radius / Diameter / Jogged; for an ARC also Length (arc length); and
Text <string> / Angle <deg> for any. The inferred type (or the override) is dispatched to
the matching specific dimension command, which does its OWN object selection at the pick
point (the engine DIM mode is the classic word-based dimensioning mode and does not itself
select objects): a LINE default / Horizontal / Vertical / Rotated -> DIMLINEAR in
OBJECT-SELECT mode (a leading RETURN then the pick point), so the dimension is
ASSOCIATIVE -- tied to the line (dimension-associations.lisp), it follows when the
line is moved / stretched / rotated and re-measures -- rather than a
coordinate-only dimension standing still; Aligned -> DIMALIGNED likewise; a CIRCLE default -> DIMDIAMETER,
an ARC default -> DIMRADIUS, with Radius / Diameter / Length picking the named kind; Jogged
-> DIMJOGGED (the pick point, the centre override, the dimension-line location and the jog).
Text / Angle become the chosen command's Text / Angle options. If the pick point is in
EMPTY SPACE (no object there) it becomes the FIRST extension-line origin of a two-point
linear dimension (second origin + dimension-line location follow). RETURN / Escape at the
first prompt ends the loop; one DIM invocation dimensions many objects. Each case previews
the pending dimension via *cadgui-preview*; while reading the object pick it sets
*CADGUI-HOVER-INFER* so the shell shows the live hover-highlight and inferred-type hint
(cadgui-hover-infer, cadgui-infer-dim-type), cleared once past that read.")
(defparameter +cadgui-dim-linear-command+
  "(command \"DIMLINEAR\" (getpoint) (getpoint) (getpoint))"
  "The :dim-linear action's AutoLISP: DIMLINEAR reading the two extension-line origins
(getpoint x2) and the dimension-line location (getpoint); draws a horizontal or vertical
linear DIMENSION.")
(defparameter +cadgui-dim-aligned-command+
  "(command \"DIMALIGNED\" (getpoint) (getpoint) (getpoint))"
  "The :dim-aligned action's AutoLISP: DIMALIGNED reading the two extension-line origins
(getpoint x2) and the dimension-line location (getpoint); draws a DIMENSION parallel to
the two origins.")
(defparameter +cadgui-dim-angular-command+
  "(command \"DIMANGULAR\" \"\" (getpoint) (getpoint) (getpoint) (getpoint))"
  "The :dim-angular action's AutoLISP: DIMANGULAR (3-point) reading the vertex, the two
ray endpoints and the arc location (getpoint x4); draws an angular DIMENSION measuring the
angle between the rays. The leading \"\" is the RETURN that selects DIMANGULAR's
vertex-and-two-points mode (its first prompt offers an arc / circle / two lines, or RETURN
for the 3-point form); without it the engine reads the vertex as an object pick, finds
nothing, and makes no dimension.")
(defparameter +cadgui-dim-radius-command+
  "(command \"DIMRADIUS\" (entsel) (getpoint))"
  "The :dim-radius action's AutoLISP: DIMRADIUS picking a CIRCLE/ARC (entsel) and the text
location (getpoint); draws a radius DIMENSION.")
(defparameter +cadgui-dim-diameter-command+
  "(command \"DIMDIAMETER\" (entsel) (getpoint))"
  "The :dim-diameter action's AutoLISP: DIMDIAMETER picking a CIRCLE/ARC (entsel) and the
text location (getpoint); draws a diameter DIMENSION.")
(defparameter +cadgui-dim-ordinate-command+
  "(command \"DIMORDINATE\" (getpoint) (getpoint))"
  "The :dim-ordinate action's AutoLISP: DIMORDINATE reading the feature point and the
leader endpoint (getpoint x2); a near-vertical leader makes an X-datum, a near-horizontal
leader a Y-datum ordinate DIMENSION.")
(defparameter +cadgui-dim-center-command+
  "(command \"DIMCENTER\" (entsel))"
  "The :dim-center action's AutoLISP: DIMCENTER picking a CIRCLE/ARC (entsel); draws a
center-mark cross (two model-space LINEs, not an associative DIMENSION).")
(defparameter +cadgui-leader-command+
  "(command \"LEADER\" (getpoint) (getpoint) \"\" (getstring))"
  "The :leader action's AutoLISP: LEADER reading two vertex points (getpoint x2), the
trailing \"\" ending the vertex run, then the annotation string (getstring); draws a
LEADER with an MTEXT annotation at the last vertex.")
(defparameter +cadgui-qleader-command+
  "(command \"QLEADER\" (getpoint) (getpoint) (getpoint) \"\" (getstring))"
  "The :qleader action's AutoLISP: QLEADER reading three vertex points (getpoint x3), the
trailing \"\" ending the vertex run, then the annotation string (getstring); draws a
LEADER with an MTEXT annotation.")
(defparameter +cadgui-mleader-command+
  "(command \"MLEADER\" (getpoint) (getpoint) (getstring))"
  "The :mleader action's AutoLISP: MLEADER reading the arrowhead point and the landing
point (getpoint x2) then the annotation string (getstring); draws a MULTILEADER
(AcDbMLeader) with a straight leader, a horizontal dogleg and MTEXT content.")
(defparameter +cadgui-grip-stretch-command+
  "(command \"CLAL-GRIPEDIT\" (entsel) (getpoint))"
  "The :grip-stretch action's AutoLISP: CLAL-GRIPEDIT reads the picked entity
and the grip under the pick (entsel), then the destination (getpoint); it drags
that grip there -- an endpoint/vertex grip relocates the defining point, the
midpoint/centre grip translates the entity, a circle/arc quadrant grip resets the
radius. Reuses cador's %cmd-gripedit + entity-grip-points. The grip gesture needs
no new canvas machinery: entsel and getpoint are ordinary picks.")
(defparameter +cadgui-dynamic-grip-command+
  "(command \"CLAL-DYNGRIP\" (entsel) (getpoint))"
  "The :dynamic-grip action's AutoLISP: CLAL-DYNGRIP reads the picked dynamic-block
reference and the parameter grip under the pick (entsel), then the destination (getpoint);
it drags that grip there -- a point/linear/rotation/polar parameter grip sets its value and
re-instantiates the reference. Reuses cador's %cmd-dyngrip + cador-dynamic-parameter-grips.
Like :grip-stretch the gesture needs no new canvas machinery: entsel and getpoint are
ordinary picks; the shell reads cadgui-dynamic-grip-points to draw the handles.")
(defun %cadgui-dynamic-state-command (parameter value)
  "The :dynamic-state action's AutoLISP for discrete PARAMETER set to VALUE: CLAL-DYNSTATE
reads the picked dynamic-block reference (entsel), then sets PARAMETER (a flip, visibility or
lookup parameter) to VALUE and re-instantiates. VALUE is passed as an AutoLISP string (a flip
reads it back as 0/1, a visibility/lookup as the state/key). The shell reads
cadgui-dynamic-discrete-grips to offer a flip arrow or a state dropdown, then feeds the chosen
PARAMETER and VALUE here."
  (format nil "(command \"CLAL-DYNSTATE\" (entsel) ~S ~S)"
          (princ-to-string parameter) (princ-to-string value)))
(defparameter +cadgui-draw-point-command+
  "(command \"POINT\" (getpoint))"
  "The :draw-point action's AutoLISP: POINT reading one location (getpoint) and placing
a POINT entity there. Reuses cador's %cmd-point.")
(defparameter +cadgui-draw-spline-command+
  "(progn (setq cadgui-sp-pts nil) (while (setq cadgui-sp-p (getpoint)) (setq cadgui-sp-pts (cons cadgui-sp-p cadgui-sp-pts))) (if cadgui-sp-pts (apply (quote command) (append (list \"SPLINE\") (reverse cadgui-sp-pts) (list \"\" \"\" \"\")))))"
  "The :draw-spline action's AutoLISP: SPLINE reading an UNBOUNDED run of fit points --
it loops getpoint until nil (Enter / Escape) collecting them, then issues ONE
 (command \"SPLINE\" p1 ... \"\" \"\" \"\") (the first \"\" ends point entry, the next
two answer the start/end tangent prompts with defaults); it draws a SPLINE through the
fit points. Reuses cador's %cmd-spline.")
(defparameter +cadgui-draw-donut-command+
  "(progn (setq cadgui-do-i1 (getpoint)) (setq cadgui-do-i2 (getpoint)) (setq cadgui-do-o1 (getpoint)) (setq cadgui-do-o2 (getpoint)) (if (and cadgui-do-i1 cadgui-do-i2 cadgui-do-o1 cadgui-do-o2) (progn (setq cadgui-do-pts nil) (while (setq cadgui-do-p (getpoint)) (setq cadgui-do-pts (cons cadgui-do-p cadgui-do-pts))) (if cadgui-do-pts (apply (quote command) (append (list \"DONUT\" (distance cadgui-do-i1 cadgui-do-i2) (distance cadgui-do-o1 cadgui-do-o2)) (reverse cadgui-do-pts) (list \"\")))))))"
  "The :draw-donut action's AutoLISP: DONUT matching BricsCAD's model -- a SEGMENT giving
the inside diameter (two getpoints), a SEGMENT giving the outside diameter (two getpoints),
then an UNBOUNDED run of centre points (loop getpoint until nil = Enter / Escape). Each
diameter is computed in lisp as (distance p1 p2) of its segment, so every input is a canvas
pick. It issues ONE (command \"DONUT\" inside outside c1 c2 ... \"\") so every clicked centre
gets a donut from the one template (a closed, constant-width LWPOLYLINE). The old form read
2 typed reals + exactly one centre. Reuses cador's %cmd-donut.")
(defparameter +cadgui-draw-polyline-command+
  "(progn (setq cadgui-pl-pts nil) (while (progn (setq *cadgui-preview* (cons \"POLYLINE\" (reverse cadgui-pl-pts))) (setq cadgui-pl-p (getpoint))) (setq cadgui-pl-pts (cons cadgui-pl-p cadgui-pl-pts))) (setq *cadgui-preview* nil) (if cadgui-pl-pts (apply (quote command) (append (list \"PLINE\") (reverse cadgui-pl-pts) (list \"\")))))"
  "The :draw-polyline action's AutoLISP: PLINE reading an UNBOUNDED run of vertex points
-- it loops getpoint until nil (an empty input line / Enter / Escape) collecting the
vertices, then issues ONE (command \"PLINE\" v1 v2 ... \"\") so the whole run becomes a
single open LWPOLYLINE. Unlike :draw-lines (a chain of separate LINE entities), PLINE
yields one polyline. (COMMAND is an ordinary &rest subr, so apply builds the single call
from the collected points.) Before each pick it publishes a POLYLINE preview of the
committed vertices so the shell draws the chain plus a rubber segment from the last vertex
to the cursor (cadgui-interactive-ux-pass1 B1; the first pick has no committed vertices,
so the preview is empty and no ghost shows). Reuses cador's %cmd-pline (Close and the
Arc/Width sub-keywords are available by typing the command directly).")
(defparameter +cadgui-draw-solid-command+
  "(progn (setq cadgui-so-pts nil) (while (setq cadgui-so-p (getpoint)) (setq cadgui-so-pts (cons cadgui-so-p cadgui-so-pts))) (if (>= (length cadgui-so-pts) 3) (apply (quote command) (append (list \"SOLID\") (reverse cadgui-so-pts) (list \"\")))))"
  "The :draw-solid action's AutoLISP: SOLID reading an UNBOUNDED run of corner points in
the vendors' staggered (bowtie) order -- it loops getpoint until nil (Enter / Escape),
then issues ONE (command \"SOLID\" c1 c2 c3 [c4] \"\") once at least three corners are in.
Three corners draw a filled triangle, four a filled quadrilateral. The old form read
exactly four. Reuses cador's %cmd-solid.")
(defparameter +cadgui-draw-mline-command+
  "(progn (setq cadgui-ml-pts nil) (while (setq cadgui-ml-p (getpoint)) (setq cadgui-ml-pts (cons cadgui-ml-p cadgui-ml-pts))) (if cadgui-ml-pts (apply (quote command) (append (list \"MLINE\") (reverse cadgui-ml-pts) (list \"\")))))"
  "The :draw-mline action's AutoLISP: MLINE reading an UNBOUNDED run of vertex points --
it loops getpoint until nil (Enter / Escape), then issues ONE (command \"MLINE\" v1 ...
\"\") so the run becomes a single multiline (MLINE) -- parallel line elements at the
current CMLSTYLE / CMLSCALE / CMLJUST. Reuses cador's %cmd-mline (the Close option is
available by typing the command directly).")
;; The interactive OBJECT-SELECTION loop shared by every editing command (design
;; point 1 "window / crossing selection"). It builds the selection set SS by
;; reading selection GESTURES from the canvas until an empty line (Enter/Escape):
;;   "." then a point  -> entsel picks the entity under that point (a click)
;;   "W"/"C" then two corner points -> ssget window / crossing over the rectangle
;;                                     (a rubber-band box; direction chooses W vs C)
;;   "F"/"WP"/"CP" then N points, Enter -> ssget fence / window-polygon /
;;                                     crossing-polygon over a polyline the user
;;                                     clicks out (a lasso; Enter ends the vertices)
;;   "ALL"      (typed) -> ssget "_X": every graphical model-space entity
;;   "L"        (typed) -> ssget "_L": the last (newest) entity
;;   "P"/"PREVIOUS" (typed) -> ssget "_P": the previous selection set
;; Each gesture's / keyword's members are applied to SS honouring the current
;; add-vs-remove MODE. Three more typed KEYWORDS drive the working set (all
;; case-insensitive via strcase, none a gesture discriminator):
;;   "A"/"ADD"      -> subsequent gestures ADD to SS (the default)
;;   "R"/"REMOVE"   -> subsequent gestures REMOVE from SS (via ssdel)
;;   "U"/"UNDO"     -> reverse the last gesture's net change to SS
;; UNDO works off HIST, a stack of per-gesture deltas (ADDMODE . enames-actually-
;; changed): the helper cadgui-ss-apply adds only entities not already in SS and
;; removes only entities present, and returns exactly that delta, so UNDO restores
;; the prior SS faithfully. The single-pick gesture token is "." (NOT "P", which
;; is now the typed Previous keyword): the shell feeds "." then the pick point.
;; The leading discriminator is read
;; with getstring (cador binds *CADOR-READ-INPUT-KIND* :STRING, which the shell
;; reads to know it must feed a gesture, not a plain point). The polygon/fence
;; gesture then reads points with getpoint until one comes back nil (the shell
;; sends an empty line for the terminating Enter), builds the point list and hands
;; it to (ssget "_F"/"_WP"/"_CP" ptlist). The (AND K ...) guard makes it
;; END-OF-INPUT safe: getstring at EOF yields nil/"" and the loop exits, so the
;; driveability self-drive (which feeds nothing) terminates record-only.
;; This is the ONE source of truth for both shells and the headless tests.
(defparameter +cadgui-select-body+
  "(progn (defun cadgui-ss-apply (g ss addmode / i en delta) (setq i 0) (setq delta nil) (while (< i (sslength g)) (setq en (ssname g i)) (if addmode (if (not (ssmemb en ss)) (progn (ssadd en ss) (setq delta (cons en delta)))) (if (ssmemb en ss) (progn (ssdel en ss) (setq delta (cons en delta))))) (setq i (1+ i))) delta) (setq ss (ssadd)) (setq addmode t) (setq hist nil) (setq k (getstring)) (while (and k (> (strlen k) 0)) (cond ((= k \".\") (setq e (entsel)) (if e (progn (setq d (cadgui-ss-apply (ssadd (car e)) ss addmode)) (if d (setq hist (cons (cons addmode d) hist)))))) ((member (strcase k) '(\"A\" \"ADD\")) (setq addmode t)) ((member (strcase k) '(\"R\" \"REMOVE\")) (setq addmode nil)) ((member (strcase k) '(\"U\" \"UNDO\")) (if hist (progn (setq h (car hist)) (setq hist (cdr hist)) (setq d (cdr h)) (if (car h) (foreach en d (ssdel en ss)) (foreach en d (ssadd en ss)))))) ((member (strcase k) '(\"P\" \"PREVIOUS\")) (setq g (ssget \"_P\")) (if g (progn (setq d (cadgui-ss-apply g ss addmode)) (if d (setq hist (cons (cons addmode d) hist)))))) ((= (strcase k) \"ALL\") (setq g (ssget \"_X\")) (if g (progn (setq d (cadgui-ss-apply g ss addmode)) (if d (setq hist (cons (cons addmode d) hist)))))) ((= (strcase k) \"L\") (setq g (ssget \"_L\")) (if g (progn (setq d (cadgui-ss-apply g ss addmode)) (if d (setq hist (cons (cons addmode d) hist)))))) ((or (= k \"F\") (= k \"WP\") (= k \"CP\")) (setq pl nil) (setq p (getpoint)) (while p (setq pl (cons p pl)) (setq p (getpoint))) (setq g (ssget (strcat \"_\" k) (reverse pl))) (if g (progn (setq d (cadgui-ss-apply g ss addmode)) (if d (setq hist (cons (cons addmode d) hist)))))) (t (setq g (ssget (strcat \"_\" k) (getpoint) (getpoint))) (if g (progn (setq d (cadgui-ss-apply g ss addmode)) (if d (setq hist (cons (cons addmode d) hist))))))) (setq k (getstring))))"
  "AutoLISP that builds the object-selection set SS interactively from canvas
gestures (clicks, window/crossing boxes and fence/polygon lassos), END-OF-INPUT
safe. See the comment above; SS is left holding the selection for the enclosing
command.")

(defun %cadgui-select-then-command (cmd &rest trailing)
  "Compose the AutoLISP for an editing command CMD driven by the interactive
selection loop: build SS (+cadgui-select-body+), then (command CMD SS \"\" . TRAILING)
-- TRAILING are extra AutoLISP argument forms (e.g. \"(getpoint)\" base/destination,
\"(getreal)\" an angle/factor, or a literal keyword like \"\\\"_N\\\"\"). The \"\" ends
the command's object selection; SS supplies the picked / boxed entities."
  (format nil "(progn ~A (command ~S ss \"\"~{ ~A~}))" +cadgui-select-body+ cmd trailing))

(defparameter +cadgui-move-command+
  (%cadgui-select-then-command "MOVE" "(getpoint)" "(getpoint)")
  "The :move action's AutoLISP: the interactive selection loop builds SS (clicks
and/or window/crossing boxes), then MOVE translates it by a base point and a
destination (getpoint). Reuses cador's %cmd-move + %command-selection.")
(defparameter +cadgui-erase-command+
  (%cadgui-select-then-command "ERASE")
  "The :erase action's AutoLISP: the interactive selection loop builds SS, then
ERASE deletes it. Clicks pick one entity; a window/crossing box picks many.
Reuses cador's %cmd-erase.")
(defparameter +cadgui-copy-command+
  (%cadgui-select-then-command "COPY" "(getpoint)" "(getpoint)")
  "The :copy action's AutoLISP: the interactive selection loop builds SS, then
COPY clones it displaced by a base point and a destination (getpoint), leaving the
original. Reuses cador's %cmd-copy.")
(defparameter +cadgui-rotate-command+
  (%cadgui-select-then-command "ROTATE" "(getpoint)" "(getreal)")
  "The :rotate action's AutoLISP: the interactive selection loop builds SS, then
ROTATE turns it about a base point (getpoint) by an angle in decimal DEGREES
(getreal). Reuses cador's %cmd-rotate.")
(defparameter +cadgui-scale-command+
  (%cadgui-select-then-command "SCALE" "(getpoint)" "(getreal)")
  "The :scale action's AutoLISP: the interactive selection loop builds SS, then
SCALE scales it about a base point (getpoint) by a factor (getreal). Reuses
cador's %cmd-scale.")
(defparameter +cadgui-mirror-command+
  (%cadgui-select-then-command "MIRROR" "(getpoint)" "(getpoint)" "\"_N\"")
  "The :mirror action's AutoLISP: the interactive selection loop builds SS, then
MIRROR reflects it across the two mirror-line points (getpoint), answering the
delete-source prompt with _N (keep the original). Reuses cador's %cmd-mirror.")
(defparameter +cadgui-offset-command+
  "(command \"OFFSET\" (getdist) (entsel) (getpoint) \"\")"
  "The :offset action's AutoLISP. OFFSET is NOT selection-based: it reads a
distance (getdist), then one object to offset (entsel) and a side point (getpoint)
naming which side the parallel copy goes, then \"\" ends the object loop. Offsetting
a LINE places a parallel clone that distance away on the picked side (the original
is kept). Reuses cador's %cmd-offset + %offset-entity.")
(defparameter +cadgui-explode-command+
  (%cadgui-select-then-command "EXPLODE")
  "The :explode action's AutoLISP: the interactive selection loop builds SS, then
EXPLODE breaks each selected LWPOLYLINE into its per-span LINE segments (the
polyline itself is erased). Clicks pick one; a window/crossing box picks many.
Reuses cador's %cmd-explode + %explode-lwpolyline.")
(defparameter +cadgui-break-command+
  "(command \"BREAK\" (entsel) (getpoint))"
  "The :break action's AutoLISP. BREAK removes the span of a LINE between two
points: the object pick (entsel) IS the first break point, then a second point
(getpoint). Breaking a line between two interior points leaves two shorter
collinear lines (the gap is removed); a break that reaches an end just trims that
end. Reuses cador's %cmd-break.")
(defparameter +cadgui-fillet-command+
  "(command \"FILLET\" (entsel) (entsel))"
  "The :fillet action's AutoLISP. FILLET joins two picked LINEs with an arc of the
current FILLETRAD radius; each pick keeps the end on its side of the corner. With
FILLETRAD 0 (the default) it just trims/extends both lines to a clean corner at
their intersection. Set a non-zero radius first through :set-sysvar FILLETRAD (the
action layer composes). Reuses cador's %cmd-fillet + %fillet-lines.")
(defparameter +cadgui-chamfer-command+
  "(command \"CHAMFER\" (entsel) (entsel))"
  "The :chamfer action's AutoLISP. CHAMFER bevels the corner between two picked
LINEs by the current CHAMFERA / CHAMFERB distances; each pick keeps the end on its
side. With both distances 0 (the default) it trims/extends both lines to a clean
corner at their intersection. Set non-zero bevels first through :set-sysvar
CHAMFERA / CHAMFERB. Reuses cador's %cmd-chamfer + %chamfer-lines.")
(defparameter +cadgui-stretch-command+
  "(command \"STRETCH\" \"_C\" (getpoint) (getpoint) \"\" (getpoint) (getpoint))"
  "The :stretch action's AutoLISP. STRETCH drags the parts of objects that lie
within a CROSSING window: the two (getpoint) corners define the crossing window,
then a base point and a second point give the displacement. Object endpoints inside
the window move by that displacement; endpoints outside stay, so a line with one end
in the window is re-angled while an object wholly inside moves whole. Reuses cador's
%cmd-stretch.")
(defparameter +cadgui-lengthen-command+
  "(command \"LENGTHEN\" \"_DE\" (getreal) (entsel) \"\")"
  "The :lengthen action's AutoLISP, in Delta mode: a length delta (getreal), then a
picked LINE (entsel) grows (or shrinks, for a negative delta) by that amount at the
END NEAREST the pick -- the other end and the direction are unchanged. Reuses cador's
%cmd-lengthen.")
(defparameter +cadgui-matchprop-command+
  "(command \"MATCHPROP\" (entsel) (entsel) \"\")"
  "The :matchprop action's AutoLISP. MATCHPROP copies properties from a SOURCE
object (the first entsel) onto a picked TARGET object (the second entsel): the
target takes the source's layer, colour, linetype, lineweight and the other matched
properties. Reuses cador's %cmd-matchprop.")
(defparameter +cadgui-trim-command+
  "(command \"TRIM\" (entsel) \"\")"
  "The :trim action's AutoLISP. In the vendors' current quick mode (TRIMEXTENDMODE 1,
the default) every other object is a cutting edge, so TRIM takes just the object pick
(entsel): the picked LINE is cut back to the nearest intersections on either side of
the pick point, and the piece under the pick is removed. Reuses cador's %cmd-trim +
%trim-line.")
(defparameter +cadgui-extend-command+
  "(command \"EXTEND\" (entsel) \"\")"
  "The :extend action's AutoLISP. In quick mode (TRIMEXTENDMODE 1, the default) every
other object is a boundary, so EXTEND takes just the object pick (entsel): the END of
the picked LINE nearest the pick is lengthened until it meets the nearest boundary in
that direction. Reuses cador's %cmd-extend + %extend-line.")
(defparameter +cadgui-array-rect-command+
  (%cadgui-select-then-command "-ARRAY" "\"_R\"" "(getreal)" "(getreal)" "(getreal)" "(getreal)")
  "The :array-rect action's AutoLISP: the interactive selection loop builds SS, then
the classic -ARRAY makes a RECTANGULAR array of it -- _R then four (getreal) values:
the number of rows, the number of columns, the row spacing and the column spacing.
Copies fill the rows x columns grid (the original holds cell (0,0)); row spacing
offsets along +Y, column spacing along +X. Reuses cador's %cmd-classic-array +
%rect-array.")
(defparameter +cadgui-array-polar-command+
  (%cadgui-select-then-command "ARRAYPOLAR" "(getpoint)" "\"_I\"" "(getreal)" "\"_F\"" "(getreal)" "\"_X\"")
  "The :array-polar action's AutoLISP: the interactive selection loop builds SS, then
ARRAYPOLAR arrays it around a centre point (getpoint) -- _I the item count (getreal,
including the original) and _F the fill angle in degrees (getreal), then _X exits the
option loop. The original holds the first position; the remaining items are spaced
evenly around the centre (over the whole circle for a 360 fill). Reuses cador's
%cmd-arraypolar + %polar-array.")
(defparameter +cadgui-join-command+
  (%cadgui-select-then-command "JOIN")
  "The :join action's AutoLISP: the interactive selection loop builds SS, then JOIN
merges the selected COLLINEAR lines into a single line spanning them all (the first
selected line is grown to the full extent; the others are erased). Clicks pick the
lines; a window/crossing box picks many. Reuses cador's %cmd-join.")
(defparameter +cadgui-divide-command+
  "(command \"DIVIDE\" (entsel) (getreal))"
  "The :divide action's AutoLISP. DIVIDE marks a picked object (entsel) into N equal
segments (getreal) by placing N-1 POINT entities along it at the equal division
points; the object itself is unchanged. Reuses cador's %cmd-divide.")
(defparameter +cadgui-measure-command+
  "(command \"MEASURE\" (entsel) (getreal))"
  "The :measure action's AutoLISP. MEASURE marks a picked object (entsel) at a fixed
spacing (getreal) by placing POINT entities along it every that-many drawing units
from the start, up to its length; the object itself is unchanged. Reuses cador's
%cmd-measure.")
(defparameter +cadgui-setbylayer-command+
  (%cadgui-select-then-command "SETBYLAYER" "\"_Y\"" "\"_Y\"")
  "The :setbylayer action's AutoLISP: the interactive selection loop builds SS, then
SETBYLAYER clears each selected object's explicit colour / linetype / lineweight /
transparency overrides, so those properties revert to ByLayer (the two _Y answer the
include-blocks / keep-ByBlock prompts). Reuses cador's %cmd-setbylayer.")
(defparameter +cadgui-addselected-command+
  "(command \"ADDSELECTED\" (entsel) (getpoint) (getpoint) \"\")"
  "The :add-selected action's AutoLISP. ADDSELECTED starts a new object of the SAME
KIND as a picked source object (entsel), inheriting its layer and properties; the
two (getpoint) are the new object's defining points (for a line source: the two
endpoints of a new LINE). Reuses cador's %cmd-addselected, which dispatches the
source kind's own draw command.")
(defparameter +cadgui-pedit-command+
  "(command \"PEDIT\" (entsel) \"_Y\" \"\")"
  "The :pedit action's AutoLISP. PEDIT edits a polyline; picking a LINE (entsel) and
answering _Y to \"turn it into one?\" converts the line into a 2-vertex LWPOLYLINE (the
trailing \"\" exits the option loop). The geometry is unchanged -- only the entity KIND
changes (observe it with cadgui-entity-kinds, since a line and a polyline render
identically in the display list). Reuses cador's %cmd-pedit.")
(defparameter +cadgui-convertpoly-command+
  (format nil "(progn ~A (command \"CONVERTPOLY\" \"_H\" ss \"\"))" +cadgui-select-body+)
  "The :convertpoly action's AutoLISP. CONVERTPOLY _Heavy converts the selected
LWPOLYLINE(s) into the old-style heavy POLYLINE form (a POLYLINE header with one
VERTEX per vertex and a SEQEND); the geometry is kept, only the entity KIND changes
(observe it with cadgui-entity-kinds). The option _H must precede the selection, so
this is composed directly rather than through %cadgui-select-then-command. Reuses
cador's %cmd-convertpoly.")
(defparameter +cadgui-array-3d-command+
  (%cadgui-select-then-command "3DARRAY" "\"_R\"" "(getreal)" "(getreal)" "(getreal)"
                                         "(getreal)" "(getreal)" "(getreal)")
  "The :array-3d action's AutoLISP: the interactive selection loop builds SS, then
3DARRAY _Rectangular fills a 3-D grid of copies -- _R then six (getreal) values: the
number of rows, columns and levels, then the row spacing (+Y), column spacing (+X)
and level spacing (+Z). The original holds cell (0,0,0); the remaining cells are
filled with translated copies. Reuses cador's %cmd-3darray.")
(defparameter +cadgui-align-command+
  (%cadgui-select-then-command "ALIGN" "(getpoint)" "(getpoint)" "(getpoint)" "(getpoint)"
                                        "\"\"" "\"_N\"")
  "The :align action's AutoLISP: the interactive selection loop builds SS, then ALIGN
moves and rotates it onto two source/destination point pairs -- first source then
first destination (which sets the translation), second source then second destination
(which sets the rotation). The \"\" ends the point list and _N answers the scale prompt
with No (align by move + rotate, no scaling). Reuses cador's %cmd-align.")
(defparameter +cadgui-overkill-command+
  (%cadgui-select-then-command "OVERKILL" "\"\"")
  "The :overkill action's AutoLISP: the interactive selection loop builds SS, then
OVERKILL (Express Tools) erases exact DUPLICATES among the selection -- two objects
are duplicates when their kind, layer and every geometry group agree, and the
first-created of each duplicate set is kept. The trailing \"\" accepts the options
line (default tolerances). Reuses cador's %cmd-overkill.")
(defparameter +cadgui-xplode-command+
  (%cadgui-select-then-command "XPLODE" "\"_E\"")
  "The :xplode action's AutoLISP: the interactive selection loop builds SS, then XPLODE
breaks each selected polyline into its component LINE / ARC spans -- like EXPLODE but
with per-object control; _E picks the Explode (individual) choice. The polyline is
erased and replaced by its spans. Reuses cador's %cmd-xplode.")
(defparameter +cadgui-rotate3d-command+
  (%cadgui-select-then-command "ROTATE3D" "\"_Z\"" "(getpoint)" "(getreal)")
  "The :rotate3d action's AutoLISP: the interactive selection loop builds SS, then
ROTATE3D turns it about the Z axis (_Z) through a point (getpoint) by an angle in
degrees (getreal). About Z this follows ROTATE's 2-D turn (positive = counter-
clockwise); the general command also accepts the X / Y axes or a two-point axis.
Reuses cador's %cmd-rotate3d.")
(defparameter +cadgui-chprop-command+
  (%cadgui-select-then-command "CHPROP" "\"_C\"" "(getstring)" "\"\"")
  "The :chprop action's AutoLISP: the interactive selection loop builds SS, then CHPROP
changes the selection's COLOUR -- _C then a colour answer (getstring: an ACI number
1..255, or BYLAYER / BYBLOCK), the trailing \"\" ending the property loop. The general
command also changes layer, linetype, ltscale, thickness and lineweight the same way
(option then value). Reuses cador's %cmd-chprop.")
(defparameter +cadgui-change-command+
  (%cadgui-select-then-command "CHANGE" "(getpoint)")
  "The :change action's AutoLISP: the interactive selection loop builds SS, then CHANGE
takes a change point (getpoint): for a LINE the endpoint NEAREST the change point moves
to it; for a CIRCLE the distance from its centre to the change point becomes the new
radius. (The command's _Properties branch changes colour / layer / etc. like CHPROP.)
Reuses cador's %cmd-change.")
(defparameter +cadgui-flatten-command+
  (%cadgui-select-then-command "FLATTEN" "\"_Y\"")
  "The :flatten action's AutoLISP: the interactive selection loop builds SS, then
FLATTEN (Express Tools) projects every point of the selection onto Z = 0 -- each 3D
point group's Z becomes 0 and the elevation (group 38) is cleared; X and Y are
unchanged. _Y answers the \"remove hidden lines?\" prompt. The change is invisible in
the XY display list (which drops Z); observe it with cadgui-entity-z-values. Reuses
cador's %cmd-flatten.")
(defparameter +cadgui-array-path-command+
  (%cadgui-select-then-command "ARRAYPATH" "(entsel)" "\"_M\"" "\"_D\"" "\"_I\""
                                           "(getreal)" "\"_X\"")
  "The :array-path action's AutoLISP: the interactive selection loop builds SS, then
ARRAYPATH copies the selection along a PATH object picked with (entsel). _M _D sets the
Divide method and _I then a count (getreal) lays that many copies evenly along the path
(the first at its start, the last at its end); _X exits the option loop. The copies are
aligned to the path tangent, and the source objects are erased. Reuses cador's
%cmd-arraypath.")
(defparameter +cadgui-hatch-command+
  (format nil "(progn ~A (command \"HATCH\" \"_S\" ss \"\" \"\"))" +cadgui-select-body+)
  "The :hatch action's AutoLISP: the interactive selection loop builds SS, then HATCH
fills each CLOSED boundary in SS with the current pattern (HPNAME / HPSCALE / HPANG;
ANSI31 by default) -- \"_S\" enters select-objects mode, SS supplies the boundaries, the
first \"\" ends the selection and the second \"\" ends the command. Only closed boundaries
are hatched; open entities in SS are ignored. Reuses cador's %cmd-hatch +
%command-selection (seed points and the _Properties option are available by typing the
command directly).")
(defparameter +cadgui-boundary-command+
  "(command \"BOUNDARY\" (getpoint) \"\")"
  "The :boundary action's AutoLISP: BOUNDARY reading one internal seed point (getpoint)
and the \"\" ending point entry; it traces the smallest CLOSED boundary (closed
LWPOLYLINE / CIRCLE) enclosing that point and adds a new LWPOLYLINE following it, leaving
the source boundary in place. Reuses cador's %cmd-boundary + %enclosing-boundary.")
(defparameter +cadgui-hatchedit-command+
  "(command \"HATCHEDIT\" (entsel) \"_P\" (getstring) (getreal) (getreal))"
  "The :hatchedit action's AutoLISP: HATCHEDIT picking a HATCH entity (entsel), then _P
(Properties) a new pattern name (getstring), scale (getreal) and angle in degrees
(getreal); it replaces that hatch's pattern in place (the boundary loops are kept).
Reuses cador's %cmd-hatchedit + %take-pick + %take-pattern. The pick must land on a
hatch; _P then the three values restyle it.")

(defparameter +cadgui-qdim-command+
  (format nil "(progn ~A (progn (setq qdim-lst nil qdim-i 0) (if ss (while (< qdim-i (sslength ss)) (setq qdim-lst (cons (ssname ss qdim-i) qdim-lst) qdim-i (1+ qdim-i)))) (setq qdim-lst (reverse qdim-lst)) (if qdim-lst (progn (initget \"Continuous Staggered Baseline Ordinate Radius Diameter Edit\") (setq qdim-r (getpoint \"Specify dimension line position, or [Continuous/Staggered/Baseline/Ordinate/Radius/Diameter/Edit] <Continuous>: \")) (cond ((= (type qdim-r) (quote STR)) (if (= qdim-r \"Edit\") (progn (setq qdim-edit nil qdim-sub \"remove\" qdim-go t) (while qdim-go (initget \"Add Remove eXit\") (setq qdim-e (getpoint (if (= qdim-sub \"add\") \"Indicate dimension point to add, or [Remove/eXit] <eXit>: \" \"Indicate dimension point to remove, or [Add/eXit] <eXit>: \"))) (cond ((= (type qdim-e) (quote STR)) (cond ((= qdim-e \"Add\") (setq qdim-sub \"add\" qdim-edit (cons \"Add\" qdim-edit))) ((= qdim-e \"Remove\") (setq qdim-sub \"remove\" qdim-edit (cons \"Remove\" qdim-edit))) (t (setq qdim-go nil)))) (qdim-e (setq qdim-edit (cons qdim-e qdim-edit))) (t (setq qdim-go nil)))) (setq qdim-edit (reverse qdim-edit)) (initget \"Continuous Staggered Baseline Ordinate\") (setq qdim-r2 (getpoint \"Specify dimension line position, or [Continuous/Staggered/Baseline/Ordinate] <Continuous>: \")) (if (= (type qdim-r2) (quote STR)) (progn (setq qdim-pos (getpoint \"Specify dimension line position: \")) (if qdim-pos (apply (quote command) (append (list \"QDIM\") qdim-lst (list \"\" \"Edit\") qdim-edit (list \"eXit\" qdim-r2 qdim-pos))))) (if qdim-r2 (apply (quote command) (append (list \"QDIM\") qdim-lst (list \"\" \"Edit\") qdim-edit (list \"eXit\" qdim-r2)))))) (progn (setq qdim-pos (getpoint \"Specify dimension line position: \")) (if qdim-pos (apply (quote command) (append (list \"QDIM\") qdim-lst (list \"\" qdim-r qdim-pos))))))) (qdim-r (apply (quote command) (append (list \"QDIM\") qdim-lst (list \"\" qdim-r)))))))))"
          +cadgui-select-body+)
  "The :qdim action's AutoLISP: the QDIM (Quick Dimension) command. The interactive
selection loop (+cadgui-select-body+) builds SS, then SS is expanded to its enames and a
dimension-line position is read with a leading initget keyword list -- Continuous
(default) / Staggered / Baseline / Ordinate / Radius / Diameter / Edit. The enames, a \"\"
ending selection, the chosen mode keyword (if any) and the position point are delegated to
the engine QDIM command (apply command), which dimensions the whole set at once: a series
(Continuous / Staggered / Baseline / Ordinate) from the selection's stations, or one radial
dimension per circle/arc (Radius / Diameter). Staggered nests the dimensions, pairing the
stations centre-outward and stepping each dimension line one DIMDLI further out. Picking a
point rather than a keyword runs the default Continuous mode.

Edit runs an interactive add / remove sub-loop over the candidate dimension points before
dimensioning (as AutoCAD / BricsCAD do): in the default Remove sub-mode a pick drops the
station nearest it, Add switches to inserting picked points, Remove switches back, and eXit
(or Enter) ends the sub-loop; a fresh series mode (Continuous the default) and position then
dimension the surviving points. The edit picks are delegated as the engine's
QDIM ... Edit <picks> eXit <mode> <pos> token stream. The engine's datumPoint / seTtings
modifiers are reachable by typing QDIM directly.")

(defun cadgui-register-builtin-actions ()
  "Register cadgui's built-in actions. Idempotent (re-registration replaces)."
  (cadgui-register-action
   :add-line :category :draw
   :doc "Add a LINE from (X1 Y1) to (X2 Y2) on LAYER in COLOR. Returns its ename."
   :params '((x1 real "start X") (y1 real "start Y")
             (x2 real "end X") (y2 real "end Y")
             (layer string "layer name (default \"0\")")
             (color integer "ACI colour (optional)"))
   :fn (lambda (x1 y1 x2 y2 &key (layer "0") color)
         (cadgui-add-line x1 y1 x2 y2 :layer layer :color color))
   ;; feedable: exact (non-interactive) geometry as
   ;; (command "LINE" "x1,y1" "x2,y2" ""), so an MDI document can draw it
   ;; through the workspace route too. The trailing "" ends LINE after the
   ;; one segment; without it a cadgui-3 LINE stays active and parks for
   ;; more canvas points (cadgui-3-2d-parity deliverable 1).
   :gui-command (lambda (x1 y1 x2 y2 &key (layer "0") color)
                  (declare (ignore layer color))
                  (format nil "(command \"LINE\" \"~A,~A\" \"~A,~A\" \"\")" x1 y1 x2 y2)))
  (cadgui-register-action
   :add-circle :category :draw
   :doc "Add a CIRCLE centred (CX CY) with radius R. Returns its ename."
   :params '((cx real "centre X") (cy real "centre Y") (r real "radius")
             (layer string "layer name (default \"0\")")
             (color integer "ACI colour (optional)"))
   :fn (lambda (cx cy r &key (layer "0") color)
         (cadgui-add-circle cx cy r :layer layer :color color))
   ;; feedable: exact (non-interactive) geometry as (command "CIRCLE" "cx,cy" "r"),
   ;; so the MDI Add-Circle dialog draws into the target document's model.
   :gui-command (lambda (cx cy r &key (layer "0") color)
                  (declare (ignore layer color))
                  (format nil "(command \"CIRCLE\" \"~A,~A\" \"~A\")" cx cy r)))
  (cadgui-register-action
   :eval-command :category :script
   :doc "Evaluate STRING as a command line against the active drawing: a bare
command name (LINE) starts that command interactively, a lisp form is evaluated,
an unknown command is reported. Returns the new scene entity count."
   :params '((string string "a command name or an AutoLISP form"))
   :fn (lambda (string)
         (multiple-value-bind (source kind name)
             (cadgui-translate-input-line string)
           (case kind
             (:empty (cadgui-entity-count))
             (:unknown (cadgui-report-unknown-command string name) (cadgui-entity-count))
             (t (cadgui-run-command-line string (lambda () (cadgui-eval-command* source)))
                (cadgui-entity-count)))))
   ;; feedable: the command TEXT a document runs IS the string argument; the
   ;; document's own loop (cadgui-document-run-command) translates it there.
   :gui-command (lambda (string) string))
  (cadgui-register-action
   :entity-count :category :query
   :doc "Number of drawable primitives currently in the scene."
   :params '()
   :fn (lambda () (cadgui-entity-count)))
  (cadgui-register-action
   :selection :category :select
   :doc "Handle string(s) of the current entsel selection, or NIL."
   :params '()
   :fn (lambda () (cadgui-selection)))
  ;; --- named actions the live shell's menu bar dispatches (slice: GUI wiring) --
  ;; The File / Draw menus mutate model state, so each is a REGISTERED action the
  ;; shell invokes through CADGUI-INVOKE-ACTION (its binding declared in
  ;; driveability.lisp), never a direct eval. View-only operations (zoom-extents)
  ;; and Quit mutate no model state and stay in the shell, unbound.
  (cadgui-register-action
   :new-drawing :category :file
   :doc "Start a FRESH, EMPTY drawing (a new cador document) and make it active. Returns the new scene entity count (0)."
   :params '()
   :fn (lambda () (cadgui-start) (cadgui-entity-count)))
  (cadgui-register-action
   :draw-line :category :draw
   :doc "Start the interactive LINE command on the active drawing; it reads its two endpoints from the canvas (getpoint). Returns the new scene entity count."
   :params '()
   :fn (lambda () (cadgui-eval-command +cadgui-draw-line-command+))
   :gui-command (lambda () +cadgui-draw-line-command+))
  (cadgui-register-action
   :draw-circle :category :draw
   :doc "Start the interactive CIRCLE command on the active drawing; it reads centre (getpoint) + radius (getdist) from the canvas. Returns the new scene entity count."
   :params '()
   :fn (lambda () (cadgui-eval-command +cadgui-draw-circle-command+))
   :gui-command (lambda () +cadgui-draw-circle-command+))
  (cadgui-register-action
   :draw-lines :category :draw
   :doc "Start the interactive variable-point LINE command (BricsCAD _LINE) on the active drawing; it reads a first point then loops getpoint, drawing a segment from each point to the next, until getpoint returns nil (empty line / Enter / Escape). Returns the new scene entity count."
   :params '()
   :fn (lambda () (cadgui-eval-command +cadgui-draw-lines-command+))
   :gui-command (lambda () +cadgui-draw-lines-command+))
  (cadgui-register-action
   :draw-arc :category :draw
   :doc "Start the interactive three-point ARC command on the active drawing: a start point, a point on the arc, and an end point (getpoint) draw an ARC through the three. Returns the new scene entity count."
   :params '()
   :fn (lambda () (cadgui-eval-command +cadgui-draw-arc-command+))
   :gui-command (lambda () +cadgui-draw-arc-command+))
  (cadgui-register-action
   :draw-rectangle :category :draw
   :doc "Start the interactive RECTANG command on the active drawing: two opposite corner points (getpoint) draw a closed, axis-aligned rectangle (a 4-vertex LWPOLYLINE). Returns the new scene entity count."
   :params '()
   :fn (lambda () (cadgui-eval-command +cadgui-draw-rectangle-command+))
   :gui-command (lambda () +cadgui-draw-rectangle-command+))
  (cadgui-register-action
   :draw-polygon :category :draw
   :doc "Start the interactive POLYGON command on the active drawing: a number of sides (getreal, a whole number >= 3), a centre point (getpoint) and a circumradius (getdist, Inscribed) draw a closed regular polygon (an LWPOLYLINE) with its vertices on that circle. Returns the new scene entity count."
   :params '()
   :fn (lambda () (cadgui-eval-command +cadgui-draw-polygon-command+))
   :gui-command (lambda () +cadgui-draw-polygon-command+))
  (cadgui-register-action
   :draw-ellipse :category :draw
   :doc "Start the interactive ELLIPSE command on the active drawing: one axis's two endpoints (getpoint, getpoint) and the distance from the axis midpoint to the end of the other axis (getdist) draw an ELLIPSE. Returns the new scene entity count."
   :params '()
   :fn (lambda () (cadgui-eval-command +cadgui-draw-ellipse-command+))
   :gui-command (lambda () +cadgui-draw-ellipse-command+))
  (cadgui-register-action
   :draw-point :category :draw
   :doc "Start the interactive POINT command on the active drawing: one location (getpoint) places a POINT entity there. Returns the new scene entity count."
   :params '()
   :fn (lambda () (cadgui-eval-command +cadgui-draw-point-command+))
   :gui-command (lambda () +cadgui-draw-point-command+))
  (cadgui-register-action
   :draw-spline :category :draw
   :doc "Start the interactive SPLINE command on the active drawing: three fit points (getpoint) draw a SPLINE through them (the start/end tangent prompts take their defaults). Returns the new scene entity count."
   :params '()
   :fn (lambda () (cadgui-eval-command +cadgui-draw-spline-command+))
   :gui-command (lambda () +cadgui-draw-spline-command+))
  (cadgui-register-action
   :draw-donut :category :draw
   :doc "Start the interactive DONUT command on the active drawing: an inside diameter and an outside diameter (getreal), then one center point (getpoint) draw a donut as a closed, constant-width LWPOLYLINE. Returns the new scene entity count."
   :params '()
   :fn (lambda () (cadgui-eval-command +cadgui-draw-donut-command+))
   :gui-command (lambda () +cadgui-draw-donut-command+))
  (cadgui-register-action
   :draw-polyline :category :draw
   :doc "Start the interactive PLINE command on the active drawing: an unbounded run of vertex points (getpoint until Enter) draws one open LWPOLYLINE through them (unlike :draw-lines, which chains separate LINE entities). Returns the new scene entity count."
   :params '()
   :fn (lambda () (cadgui-eval-command +cadgui-draw-polyline-command+))
   :gui-command (lambda () +cadgui-draw-polyline-command+))
  (cadgui-register-action
   :draw-solid :category :draw
   :doc "Start the interactive SOLID command on the active drawing: four corner points (getpoint) in the staggered (bowtie) order draw one filled SOLID quadrilateral. Returns the new scene entity count."
   :params '()
   :fn (lambda () (cadgui-eval-command +cadgui-draw-solid-command+))
   :gui-command (lambda () +cadgui-draw-solid-command+))
  (cadgui-register-action
   :draw-mline :category :draw
   :doc "Start the interactive MLINE command on the active drawing: three vertex points (getpoint) draw one multiline (parallel line elements at the current CMLSTYLE/CMLSCALE/CMLJUST) through them. Returns the new scene entity count."
   :params '()
   :fn (lambda () (cadgui-eval-command +cadgui-draw-mline-command+))
   :gui-command (lambda () +cadgui-draw-mline-command+))
  (cadgui-register-action
   :hatch :category :draw
   :doc "Start the interactive HATCH command on the active drawing: the selection loop builds SS (clicks and/or window/crossing boxes), then HATCH fills each CLOSED boundary in SS with the current pattern (ANSI31 by default). Open entities are ignored. Returns the new scene entity count."
   :params '()
   :fn (lambda () (cadgui-eval-command +cadgui-hatch-command+))
   :gui-command (lambda () +cadgui-hatch-command+))
  (cadgui-register-action
   :boundary :category :draw
   :doc "Start the interactive BOUNDARY command on the active drawing: one internal seed point (getpoint) traces the smallest closed boundary enclosing it and adds a new LWPOLYLINE following that boundary (the source stays). Returns the new scene entity count."
   :params '()
   :fn (lambda () (cadgui-eval-command +cadgui-boundary-command+))
   :gui-command (lambda () +cadgui-boundary-command+))
  (cadgui-register-action
   :hatchedit :category :draw
   :doc "Start the interactive HATCHEDIT command on the active drawing: pick a HATCH entity (entsel), then a new pattern name (getstring), scale (getreal) and angle in degrees (getreal) restyle it in place (its boundary loops are kept). Returns the scene entity count (unchanged)."
   :params '()
   :fn (lambda () (cadgui-eval-command +cadgui-hatchedit-command+))
   :gui-command (lambda () +cadgui-hatchedit-command+))
  (cadgui-register-action
   :draw-text :category :annotate
   :doc "Start the interactive TEXT command on the active drawing: an insertion point (getpoint), text height (getreal), rotation in degrees (getreal) and a string (getstring) draw a single-line TEXT entity. Returns the new scene entity count."
   :params '()
   :fn (lambda () (cadgui-eval-command +cadgui-draw-text-command+))
   :gui-command (lambda () +cadgui-draw-text-command+))
  (cadgui-register-action
   :draw-mtext :category :annotate
   :doc "Start the interactive MTEXT command on the active drawing: two opposite corners of the text box (getpoint, getpoint) and a line of text (getstring) draw a multiline MTEXT entity. Returns the new scene entity count."
   :params '()
   :fn (lambda () (cadgui-eval-command +cadgui-draw-mtext-command+))
   :gui-command (lambda () +cadgui-draw-mtext-command+))
  (cadgui-register-action
   :dim :category :annotate
   :doc "Start the interactive general DIM command on the active drawing (AutoCAD 2016+/BricsCAD model): it loops picking an object (entsel) and infers the dimension type -- a LINE makes a linear dimension, a CIRCLE a diameter, an ARC a radius -- previewing the pending dimension while its dimension-line location is picked, and commits by delegating to the matching DIM* command. RETURN / Escape ends the loop. Returns the new scene entity count."
   :params '()
   :fn (lambda () (cadgui-eval-command +cadgui-dim-command+))
   :gui-command (lambda () +cadgui-dim-command+))
  (cadgui-register-action
   :dim-linear :category :annotate
   :doc "Start the interactive DIMLINEAR command on the active drawing: two extension-line origins (getpoint, getpoint) and the dimension-line location (getpoint) draw a horizontal or vertical linear dimension (an associative DIMENSION entity whose anonymous *D block holds the drawn extension lines, dimension line, arrowheads and measurement text). Returns the new scene entity count."
   :params '()
   :fn (lambda () (cadgui-eval-command +cadgui-dim-linear-command+))
   :gui-command (lambda () +cadgui-dim-linear-command+))
  (cadgui-register-action
   :dim-aligned :category :annotate
   :doc "Start the interactive DIMALIGNED command on the active drawing: two extension-line origins (getpoint, getpoint) and the dimension-line location (getpoint) draw a dimension parallel to the two origins, measuring their true distance. Returns the new scene entity count."
   :params '()
   :fn (lambda () (cadgui-eval-command +cadgui-dim-aligned-command+))
   :gui-command (lambda () +cadgui-dim-aligned-command+))
  (cadgui-register-action
   :dim-angular :category :annotate
   :doc "Start the interactive DIMANGULAR command on the active drawing (3-point form): the vertex, two ray endpoints and the arc location (getpoint x4) draw an angular dimension measuring the angle between the rays, with a dimension arc, arrowheads and the angle text in degrees. Returns the new scene entity count."
   :params '()
   :fn (lambda () (cadgui-eval-command +cadgui-dim-angular-command+))
   :gui-command (lambda () +cadgui-dim-angular-command+))
  (cadgui-register-action
   :dim-radius :category :annotate
   :doc "Start the interactive DIMRADIUS command on the active drawing: pick a CIRCLE or ARC (entsel), then the text location (getpoint); draws a radius dimension with a leader, one arrowhead to the curve and \"R\"-prefixed measurement text. Returns the new scene entity count."
   :params '()
   :fn (lambda () (cadgui-eval-command +cadgui-dim-radius-command+))
   :gui-command (lambda () +cadgui-dim-radius-command+))
  (cadgui-register-action
   :dim-diameter :category :annotate
   :doc "Start the interactive DIMDIAMETER command on the active drawing: pick a CIRCLE or ARC (entsel), then the text location (getpoint); draws a diameter dimension spanning both ends of the diameter with two arrowheads and diameter-symbol-prefixed measurement text. Returns the new scene entity count."
   :params '()
   :fn (lambda () (cadgui-eval-command +cadgui-dim-diameter-command+))
   :gui-command (lambda () +cadgui-dim-diameter-command+))
  (cadgui-register-action
   :dim-ordinate :category :annotate
   :doc "Start the interactive DIMORDINATE command on the active drawing: a feature point then the leader endpoint (getpoint, getpoint). A near-vertical leader makes an X-datum (the feature's X coordinate), a near-horizontal leader a Y-datum; draws an ordinate dimension with a leader line and the coordinate text. Returns the new scene entity count."
   :params '()
   :fn (lambda () (cadgui-eval-command +cadgui-dim-ordinate-command+))
   :gui-command (lambda () +cadgui-dim-ordinate-command+))
  (cadgui-register-action
   :dim-center :category :annotate
   :doc "Start the interactive DIMCENTER command on the active drawing: pick a CIRCLE or ARC (entsel); draws a center-mark cross (two model-space LINEs through the centre, of size DIMCEN*DIMSCALE) -- not an associative DIMENSION, matching the vendors' simple center mark. Returns the new scene entity count."
   :params '()
   :fn (lambda () (cadgui-eval-command +cadgui-dim-center-command+))
   :gui-command (lambda () +cadgui-dim-center-command+))
  (cadgui-register-action
   :qdim :category :annotate
   :doc "Start the interactive QDIM (Quick Dimension) command on the active drawing: the selection loop builds SS, then a dimension-line position is read with a mode keyword list -- Continuous (default) / Staggered / Baseline / Ordinate / Radius / Diameter. The whole set is dimensioned at once by delegating to the engine QDIM: a series from the selection's stations (Continuous chains consecutive stations; Baseline stacks from the first; Staggered nests them centre-outward stepping one DIMDLI apart; Ordinate reads each station's coordinate) or one radial dimension per circle/arc (Radius / Diameter). Returns the new scene entity count."
   :params '()
   :fn (lambda () (cadgui-eval-command +cadgui-qdim-command+))
   :gui-command (lambda () +cadgui-qdim-command+))
  (cadgui-register-action
   :leader :category :annotate
   :doc "Start the interactive LEADER command on the active drawing: two vertex points (getpoint, getpoint), the vertex run then ends, and an annotation string (getstring); draws a LEADER (vertex polyline plus an arrowhead at the first vertex) with an MTEXT annotation at the last vertex. Returns the new scene entity count."
   :params '()
   :fn (lambda () (cadgui-eval-command +cadgui-leader-command+))
   :gui-command (lambda () +cadgui-leader-command+))
  (cadgui-register-action
   :qleader :category :annotate
   :doc "Start the interactive QLEADER command on the active drawing: three vertex points (getpoint x3), the vertex run then ends, and an annotation string (getstring); draws a LEADER with an MTEXT annotation. A pragmatic subset of the vendor QLEADER (no settings dialog). Returns the new scene entity count."
   :params '()
   :fn (lambda () (cadgui-eval-command +cadgui-qleader-command+))
   :gui-command (lambda () +cadgui-qleader-command+))
  (cadgui-register-action
   :mleader :category :annotate
   :doc "Start the interactive MLEADER command on the active drawing: the arrowhead point and the landing point (getpoint x2) then an annotation string (getstring) draw a MULTILEADER (AcDbMLeader) -- a straight leader with an arrowhead, a horizontal dogleg and MTEXT content at the landing. A pragmatic subset of the vendor MLEADER (no in-place editor or options). Returns the new scene entity count."
   :params '()
   :fn (lambda () (cadgui-eval-command +cadgui-mleader-command+))
   :gui-command (lambda () +cadgui-mleader-command+))
  ;; The EDITING actions (design point 1 "grip ops / canvas interaction"): each
  ;; opens the interactive object-SELECTION loop (clicks pick one entity; a
  ;; window/crossing rubber-band box picks many), then applies its transform,
  ;; reusing cador's %cmd-* + %command-selection over the built selection set SS.
  (cadgui-register-action
   :grip-stretch :category :modify
   :doc "Start the interactive grip stretch on the active drawing: pick an entity near one of its grips (entsel), then a destination (getpoint). The grip nearest the pick is dragged there -- an endpoint/vertex grip relocates that defining point, the midpoint/centre grip translates the entity, a circle/arc quadrant grip resets the radius. Reuses cador's CLAL-GRIPEDIT. Returns the new scene entity count."
   :params '()
   :fn (lambda () (cadgui-eval-command +cadgui-grip-stretch-command+))
   :gui-command (lambda () +cadgui-grip-stretch-command+))
  ;; dynamic-block grips (the GUI chrome of the dynamic-block parameter grips): the shell
  ;; reads cadgui-dynamic-grip-points / cadgui-dynamic-discrete-grips to draw the handles,
  ;; arrows and dropdowns, and routes a gesture through these actions into CLAL-DYNGRIP /
  ;; CLAL-DYNSTATE.
  (cadgui-register-action
   :dynamic-grip :category :modify
   :doc "Drag a dynamic-block parameter grip on the active drawing: pick a dynamic-block reference near one of its parameter grips (entsel), then a destination (getpoint). The parameter grip nearest the pick is dragged there -- a point/linear/rotation/polar parameter sets its value from the destination and the reference re-instantiates, so its geometry follows. Reuses cador's CLAL-DYNGRIP. A non-dynamic reference, or one with no draggable parameter grip, is a no-op."
   :params '()
   :fn (lambda () (cadgui-eval-command +cadgui-dynamic-grip-command+))
   :gui-command (lambda () +cadgui-dynamic-grip-command+))
  (cadgui-register-action
   :dynamic-state :category :modify
   :doc "Set a dynamic-block discrete-state parameter on the active drawing: pick a dynamic-block reference (entsel), then set PARAMETER (a flip, visibility or lookup parameter) to VALUE and re-instantiate. A flip VALUE is 0 or 1 (mirroring its members), a visibility VALUE is one of the parameter's states (showing/hiding members), a lookup VALUE is one of the table keys (which drives the other parameters). Reuses cador's CLAL-DYNSTATE. A value outside the parameter's choices, a non-discrete or unknown parameter, or a non-dynamic reference is a no-op."
   :params '((parameter string "the discrete parameter's name")
             (value string "the flip value (0/1), visibility state, or lookup key to set"))
   :fn (lambda (parameter value)
         (cadgui-eval-command (%cadgui-dynamic-state-command parameter value)))
   :gui-command (lambda (parameter value) (%cadgui-dynamic-state-command parameter value)))
  (cadgui-register-action
   :move :category :modify
   :doc "Start the interactive MOVE command on the active drawing: select objects (click to pick, or drag a window/crossing box), then a base point and destination (getpoint) translate them by their displacement. Returns the new scene entity count."
   :params '()
   :fn (lambda () (cadgui-eval-command +cadgui-move-command+))
   :gui-command (lambda () +cadgui-move-command+))
  (cadgui-register-action
   :erase :category :modify
   :doc "Start the interactive ERASE command on the active drawing: select objects (click to pick, or drag a window/crossing box) and they are deleted. Returns the new scene entity count."
   :params '()
   :fn (lambda () (cadgui-eval-command +cadgui-erase-command+))
   :gui-command (lambda () +cadgui-erase-command+))
  (cadgui-register-action
   :copy :category :modify
   :doc "Start the interactive COPY command on the active drawing: select objects (click to pick, or drag a window/crossing box), then a base point and destination (getpoint) place copies displaced by their difference, leaving the originals. Returns the new scene entity count."
   :params '()
   :fn (lambda () (cadgui-eval-command +cadgui-copy-command+))
   :gui-command (lambda () +cadgui-copy-command+))
  (cadgui-register-action
   :rotate :category :modify
   :doc "Start the interactive ROTATE command on the active drawing: select objects (click to pick, or drag a window/crossing box), then a base point (getpoint) and a rotation angle in decimal degrees (getreal) turn them about the base. Returns the new scene entity count."
   :params '()
   :fn (lambda () (cadgui-eval-command +cadgui-rotate-command+))
   :gui-command (lambda () +cadgui-rotate-command+))
  (cadgui-register-action
   :scale :category :modify
   :doc "Start the interactive SCALE command on the active drawing: select objects (click to pick, or drag a window/crossing box), then a base point (getpoint) and a scale factor (getreal) scale them about the base. Returns the new scene entity count."
   :params '()
   :fn (lambda () (cadgui-eval-command +cadgui-scale-command+))
   :gui-command (lambda () +cadgui-scale-command+))
  (cadgui-register-action
   :mirror :category :modify
   :doc "Start the interactive MIRROR command on the active drawing: select objects (click to pick, or drag a window/crossing box), then the two points of the mirror line (getpoint) place a reflected clone, keeping the original. Returns the new scene entity count."
   :params '()
   :fn (lambda () (cadgui-eval-command +cadgui-mirror-command+))
   :gui-command (lambda () +cadgui-mirror-command+))
  (cadgui-register-action
   :offset :category :modify
   :doc "Start the interactive OFFSET command on the active drawing: a distance (getdist), then an object to offset (entsel) and a side point (getpoint) place a parallel copy that distance away on the picked side, keeping the original; repeats until Enter. Returns the new scene entity count."
   :params '()
   :fn (lambda () (cadgui-eval-command +cadgui-offset-command+))
   :gui-command (lambda () +cadgui-offset-command+))
  (cadgui-register-action
   :explode :category :modify
   :doc "Start the interactive EXPLODE command on the active drawing: select objects (click to pick, or drag a window/crossing box), then each selected polyline is broken into its line segments (the polyline is erased). Returns the new scene entity count."
   :params '()
   :fn (lambda () (cadgui-eval-command +cadgui-explode-command+))
   :gui-command (lambda () +cadgui-explode-command+))
  (cadgui-register-action
   :break :category :modify
   :doc "Start the interactive BREAK command on the active drawing: pick the object to break (entsel) -- the pick point is the first break point -- then a second point (getpoint); the span between them is removed, leaving two shorter lines (or trimming an end if the break reaches one). Returns the new scene entity count."
   :params '()
   :fn (lambda () (cadgui-eval-command +cadgui-break-command+))
   :gui-command (lambda () +cadgui-break-command+))
  (cadgui-register-action
   :fillet :category :modify
   :doc "Start the interactive FILLET command on the active drawing: pick two lines (entsel); they are joined by an arc of the current FILLETRAD radius (0 by default -- a clean corner at their intersection), each pick keeping the end on its side. Set FILLETRAD via :set-sysvar first for a rounded fillet. Returns the new scene entity count."
   :params '()
   :fn (lambda () (cadgui-eval-command +cadgui-fillet-command+))
   :gui-command (lambda () +cadgui-fillet-command+))
  (cadgui-register-action
   :chamfer :category :modify
   :doc "Start the interactive CHAMFER command on the active drawing: pick two lines (entsel); the corner between them is beveled by the current CHAMFERA / CHAMFERB distances (0 by default -- a clean corner at their intersection), each pick keeping the end on its side. Set CHAMFERA / CHAMFERB via :set-sysvar first for a bevel. Returns the new scene entity count."
   :params '()
   :fn (lambda () (cadgui-eval-command +cadgui-chamfer-command+))
   :gui-command (lambda () +cadgui-chamfer-command+))
  (cadgui-register-action
   :stretch :category :modify
   :doc "Start the interactive STRETCH command on the active drawing: two points (getpoint) define a crossing window, then a base point and a second point give the displacement. Object endpoints inside the window move by that displacement (endpoints outside stay; an object wholly inside moves whole). Returns the new scene entity count."
   :params '()
   :fn (lambda () (cadgui-eval-command +cadgui-stretch-command+))
   :gui-command (lambda () +cadgui-stretch-command+))
  (cadgui-register-action
   :lengthen :category :modify
   :doc "Start the interactive LENGTHEN command (Delta mode) on the active drawing: a length delta (getreal), then a picked line (entsel) grows by that amount (shrinks for a negative delta) at the end nearest the pick; the other end stays. Returns the new scene entity count."
   :params '()
   :fn (lambda () (cadgui-eval-command +cadgui-lengthen-command+))
   :gui-command (lambda () +cadgui-lengthen-command+))
  (cadgui-register-action
   :matchprop :category :modify
   :doc "Start the interactive MATCHPROP command on the active drawing: pick a source object (entsel), then a target object (entsel); the target takes the source's layer, colour, linetype and other matched properties. Returns the new scene entity count."
   :params '()
   :fn (lambda () (cadgui-eval-command +cadgui-matchprop-command+))
   :gui-command (lambda () +cadgui-matchprop-command+))
  (cadgui-register-action
   :trim :category :modify
   :doc "Start the interactive TRIM command on the active drawing: in quick mode (the default) every other object is a cutting edge, so just pick the object to trim (entsel); the picked line is cut back to the nearest intersections on either side of the pick, and the piece under the pick is removed. Returns the new scene entity count."
   :params '()
   :fn (lambda () (cadgui-eval-command +cadgui-trim-command+))
   :gui-command (lambda () +cadgui-trim-command+))
  (cadgui-register-action
   :extend :category :modify
   :doc "Start the interactive EXTEND command on the active drawing: in quick mode (the default) every other object is a boundary, so just pick the object to extend (entsel); the end of the picked line nearest the pick is lengthened until it meets the nearest boundary in that direction. Returns the new scene entity count."
   :params '()
   :fn (lambda () (cadgui-eval-command +cadgui-extend-command+))
   :gui-command (lambda () +cadgui-extend-command+))
  (cadgui-register-action
   :array-rect :category :modify
   :doc "Start the interactive rectangular ARRAY command on the active drawing: select objects (click to pick, or drag a window/crossing box), then four numbers (getreal) -- rows, columns, row spacing, column spacing -- fill a grid of copies (the original holds cell (0,0); rows offset along +Y, columns along +X). Returns the new scene entity count."
   :params '()
   :fn (lambda () (cadgui-eval-command +cadgui-array-rect-command+))
   :gui-command (lambda () +cadgui-array-rect-command+))
  (cadgui-register-action
   :array-polar :category :modify
   :doc "Start the interactive polar ARRAY command on the active drawing: select objects (click to pick, or drag a window/crossing box), then a centre point (getpoint), the item count (getreal, including the original) and the fill angle in degrees (getreal); the items are spaced evenly around the centre. Returns the new scene entity count."
   :params '()
   :fn (lambda () (cadgui-eval-command +cadgui-array-polar-command+))
   :gui-command (lambda () +cadgui-array-polar-command+))
  (cadgui-register-action
   :array-3d :category :modify
   :doc "Start the interactive 3-D rectangular ARRAY command on the active drawing: select objects (click to pick, or drag a window/crossing box), then six numbers (getreal) -- rows, columns, levels, then row spacing (+Y), column spacing (+X) and level spacing (+Z) -- fill a 3-D grid of copies (the original holds cell (0,0,0)). Returns the new scene entity count."
   :params '()
   :fn (lambda () (cadgui-eval-command +cadgui-array-3d-command+))
   :gui-command (lambda () +cadgui-array-3d-command+))
  (cadgui-register-action
   :align :category :modify
   :doc "Start the interactive ALIGN command on the active drawing: select objects (click to pick, or drag a window/crossing box), then two source/destination point pairs (getpoint) -- first source, first destination, second source, second destination; the objects are moved so the first source lands on the first destination and rotated so the source direction matches the destination direction (no scaling). Returns the new scene entity count."
   :params '()
   :fn (lambda () (cadgui-eval-command +cadgui-align-command+))
   :gui-command (lambda () +cadgui-align-command+))
  (cadgui-register-action
   :overkill :category :modify
   :doc "Start the interactive OVERKILL command on the active drawing: select objects (click to pick, or drag a window/crossing box); exact duplicates among them are erased (two objects are duplicates when their kind, layer and every geometry group agree; the first-created of each set is kept). Returns the new scene entity count."
   :params '()
   :fn (lambda () (cadgui-eval-command +cadgui-overkill-command+))
   :gui-command (lambda () +cadgui-overkill-command+))
  (cadgui-register-action
   :xplode :category :modify
   :doc "Start the interactive XPLODE command on the active drawing: select objects (click to pick, or drag a window/crossing box); each polyline is broken into its component LINE / ARC spans (like EXPLODE, with per-object control) and the polyline itself is erased. Returns the new scene entity count."
   :params '()
   :fn (lambda () (cadgui-eval-command +cadgui-xplode-command+))
   :gui-command (lambda () +cadgui-xplode-command+))
  (cadgui-register-action
   :rotate3d :category :modify
   :doc "Start the interactive ROTATE3D command on the active drawing: select objects (click to pick, or drag a window/crossing box), then a point on the Z axis (getpoint) and a rotation angle in decimal degrees (getreal); the objects turn about that Z axis (positive = counter-clockwise, following the 2-D ROTATE). Returns the new scene entity count."
   :params '()
   :fn (lambda () (cadgui-eval-command +cadgui-rotate3d-command+))
   :gui-command (lambda () +cadgui-rotate3d-command+))
  (cadgui-register-action
   :chprop :category :modify
   :doc "Start the interactive CHPROP command on the active drawing: select objects (click to pick, or drag a window/crossing box), then a colour answer (an ACI number 1..255, or BYLAYER / BYBLOCK); the selection's colour is changed. The general command also changes layer, linetype, ltscale, thickness and lineweight. Returns the new scene entity count."
   :params '()
   :fn (lambda () (cadgui-eval-command +cadgui-chprop-command+))
   :gui-command (lambda () +cadgui-chprop-command+))
  (cadgui-register-action
   :change :category :modify
   :doc "Start the interactive CHANGE command on the active drawing: select objects (click to pick, or drag a window/crossing box), then a change point (getpoint); a LINE's endpoint nearest the change point moves to it, and a CIRCLE's radius becomes the distance from its centre to the change point. Returns the new scene entity count."
   :params '()
   :fn (lambda () (cadgui-eval-command +cadgui-change-command+))
   :gui-command (lambda () +cadgui-change-command+))
  (cadgui-register-action
   :flatten :category :modify
   :doc "Start the interactive FLATTEN command on the active drawing: select objects (click to pick, or drag a window/crossing box); every point of the selection is projected onto Z = 0 (each 3D point's Z becomes 0 and the elevation is cleared; X and Y are unchanged). The change is invisible in the XY display list; query it with entity Z-values. Returns the new scene entity count."
   :params '()
   :fn (lambda () (cadgui-eval-command +cadgui-flatten-command+))
   :gui-command (lambda () +cadgui-flatten-command+))
  (cadgui-register-action
   :array-path :category :modify
   :doc "Start the interactive ARRAYPATH command on the active drawing: select objects (click to pick, or drag a window/crossing box), then pick a path object (entsel) and a count (getreal); that many copies are laid evenly along the path (Divide method), aligned to its tangent, and the source objects are erased. Returns the new scene entity count."
   :params '()
   :fn (lambda () (cadgui-eval-command +cadgui-array-path-command+))
   :gui-command (lambda () +cadgui-array-path-command+))
  (cadgui-register-action
   :join :category :modify
   :doc "Start the interactive JOIN command on the active drawing: select collinear lines (click to pick, or drag a window/crossing box); they merge into one line spanning them all (the first selected line is grown; the others are erased). Returns the new scene entity count."
   :params '()
   :fn (lambda () (cadgui-eval-command +cadgui-join-command+))
   :gui-command (lambda () +cadgui-join-command+))
  (cadgui-register-action
   :divide :category :modify
   :doc "Start the interactive DIVIDE command on the active drawing: pick an object (entsel) and a number N (getreal); N-1 POINT markers are placed along the object at the equal division points, splitting it into N equal segments (the object itself is unchanged). Returns the new scene entity count."
   :params '()
   :fn (lambda () (cadgui-eval-command +cadgui-divide-command+))
   :gui-command (lambda () +cadgui-divide-command+))
  (cadgui-register-action
   :measure :category :modify
   :doc "Start the interactive MEASURE command on the active drawing: pick an object (entsel) and a spacing (getreal); POINT markers are placed along the object every that-many units from the start, up to its length (the object itself is unchanged). Returns the new scene entity count."
   :params '()
   :fn (lambda () (cadgui-eval-command +cadgui-measure-command+))
   :gui-command (lambda () +cadgui-measure-command+))
  (cadgui-register-action
   :setbylayer :category :modify
   :doc "Start the interactive SETBYLAYER command on the active drawing: select objects (click to pick, or drag a window/crossing box); their explicit colour, linetype, lineweight and transparency overrides are cleared, reverting those properties to ByLayer. Returns the new scene entity count."
   :params '()
   :fn (lambda () (cadgui-eval-command +cadgui-setbylayer-command+))
   :gui-command (lambda () +cadgui-setbylayer-command+))
  (cadgui-register-action
   :add-selected :category :modify
   :doc "Start the interactive ADDSELECTED command on the active drawing: pick a source object (entsel) to clone the KIND of, then the new object's defining points (getpoint); a new object of the same kind is drawn, inheriting the source's layer and properties. Returns the new scene entity count."
   :params '()
   :fn (lambda () (cadgui-eval-command +cadgui-addselected-command+))
   :gui-command (lambda () +cadgui-addselected-command+))
  (cadgui-register-action
   :pedit :category :modify
   :doc "Start the interactive PEDIT command on the active drawing: pick a line (entsel); it is converted into a 2-vertex polyline (the geometry is unchanged -- only the entity kind). Query the result with get-state / entity kinds. Returns the new scene entity count."
   :params '()
   :fn (lambda () (cadgui-eval-command +cadgui-pedit-command+))
   :gui-command (lambda () +cadgui-pedit-command+))
  (cadgui-register-action
   :convertpoly :category :modify
   :doc "Start the interactive CONVERTPOLY command on the active drawing: select lightweight polylines (click to pick, or drag a window/crossing box); each is converted to the old-style heavy POLYLINE form (geometry kept -- only the entity kind). Returns the new scene entity count."
   :params '()
   :fn (lambda () (cadgui-eval-command +cadgui-convertpoly-command+))
   :gui-command (lambda () +cadgui-convertpoly-command+))
  ;; The SYSVAR-SET surface (design point 1): set a system variable through the one
  ;; action layer. get-state already REPORTS the sysvars; this is the write side.
  (cadgui-register-action
   :set-sysvar :category :settings
   :doc "Set system variable NAME to VALUE on the active drawing (setvar). Returns the coerced value stored. Signals on an unknown or read-only sysvar."
   :params '((name string "system variable name, e.g. \"USERI1\" or \"OSMODE\"")
             (value t "new value (coerced to the sysvar's type)"))
   :fn (lambda (name value) (cadgui-set-sysvar name value))
   ;; feedable: render (setvar "NAME" <literal>) so an MDI document sets the sysvar
   ;; on its OWN host through the workspace route.
   :gui-command (lambda (name value)
                  (format nil "(setvar ~S ~A)" name (%cadgui-autolisp-literal value)))))

(cadgui-register-builtin-actions)         ; populate the registry at load time

;;; --- the *cador-commands* adapter: every cador command is a cadgui action ----
;;;
;;; cadgui-action-layer acceptance criterion -- "every cadgui command is a
;;; registered action." cador already owns the command table (*cador-commands*,
;;; enumerable via CADOR-COMMAND-NAMES); rather than re-declare each by hand, adapt
;;; the whole table: ONE cadgui action per command name, dispatched through the
;;; SAME single entry point (CADGUI-INVOKE-ACTION) so the driveability guard covers
;;; them too. The action runs the command by name through AutoLISP's (command ...)
;;; -- the sanctioned path: it feeds ARGS to the command and logs / nests
;;; correctly -- against the active drawing. With the guard now live, registering
;;; the table here makes the "every command is an action" criterion MECHANICALLY
;;; enforced: a command the engine gains but does not expose would show up
;;; untested/unregistered.

(defun cadgui-cador-command-action-id (name)
  "The cadgui action id for cador command NAME (a string): the keyword :CMD-<NAME>
(upcased). Shared by the action registration and the guard's sample args."
  (intern (concatenate 'string "CMD-" (string-upcase name)) :keyword))

(defun %cador-command-text (name args)
  "The AutoLISP command text for cador command NAME with ARGS -- a string of
AutoLISP arguments appended to (command \"NAME\" ...). Empty ARGS just issues the
command. The ONE source of truth for both the single-session fn and the MDI
command-text renderer of a :cmd-<NAME> action."
  (if (and args (plusp (length args)))
      (format nil "(command ~S ~A)" name args)
      (format nil "(command ~S)" name)))

(defun %cadgui-run-cador-command (name args)
  "Run cador command NAME against the active drawing, feeding ARGS. Empty ARGS
just issues the command (it then reads from the active input channel, or cancels
at end of input). Returns the new scene entity count, like CADGUI-EVAL-COMMAND."
  (cadgui-eval-command (%cador-command-text name args)))

(defun cadgui-register-cador-command-actions ()
  "Register one cadgui action per cador command (CLAUTOLISP.CADOR:CADOR-COMMAND-NAMES),
so every engine command is reachable AND introspectable through the single action
layer. Idempotent (re-registration replaces). Returns the list of ids registered."
  (loop for name in (clautolisp.cador:cador-command-names)
        for id = (cadgui-cador-command-action-id name)
        do (cadgui-register-action
            id :category :command
            :doc (format nil "Run the cador ~A command against the active drawing. ~
ARGS is the command's input, as AutoLISP arguments fed to (command ~S ...)."
                         name name)
            :params '((args string
                       "the command's input, as AutoLISP args to (command ...); empty issues the command alone"))
            :fn (let ((cmd name))
                  (lambda (&optional (args "")) (%cadgui-run-cador-command cmd args)))
            ;; feedable in the MDI workspace too: the renderer returns the same
            ;; (command "NAME" ARGS) text, fed to the target document's loop.
            :gui-command (let ((cmd name))
                           (lambda (&optional (args "")) (%cador-command-text cmd args))))
        collect id))

(cadgui-register-cador-command-actions)   ; adapt the cador command table at load

;;; --- dialogs: typed parameter forms that submit ONE action ------------------
;;;
;;; cadgui-action-layer design point 1/3: a dialog's controls are part of the one
;;; action layer, and get-state reports "open dialogs + fields/values". A dialog
;;; is the GUI-shaped way to supply an action's args: its FIELDS are the action's
;;; typed (NAME TYPE DOC) params, so the SAME metadata drives the GUI's widgets,
;;; an AI / test driver's fill, and the introspection a get-state reports.
;;; Submitting a dialog is just INVOKE-ACTION with the collected values -- so a
;;; dialog mutates state only through the one entry point, inside the guard's
;;; no-back-door invariant. The Qt shell builds + shows the widgets; the model
;;; side is this registry plus CADGUI-SUBMIT-DIALOG, which is fully
;;; headless-testable (fill + submit, no Qt).

(defstruct (cadgui-dialog (:conc-name dialog-))
  (id     nil :type symbol)     ; stable keyword id, e.g. :add-circle-dialog
  (title  ""  :type string)
  (action nil :type symbol)     ; the action this dialog submits
  (fields nil))                 ; ((NAME TYPE DOC) ...), the typed fields to collect

(defvar *cadgui-dialogs* (make-hash-table :test 'eq)
  "The dialog registry: ID -> CADGUI-DIALOG. Typed parameter forms, each
submitting ONE registered action through CADGUI-INVOKE-ACTION.")

(define-condition cadgui-unknown-dialog (error)
  ((id :initarg :id :reader cadgui-unknown-dialog-id))
  (:report (lambda (c s) (format s "No cadgui dialog ~S." (cadgui-unknown-dialog-id c)))))

(defun cadgui-register-dialog (id &key title action fields)
  "Register (or replace) dialog ID submitting ACTION (a registered action id).
FIELDS is a list of (NAME TYPE DOC) the form collects; it defaults to ACTION's
own typed params -- a dialog is a form over the action's args. Returns ID."
  (check-type id keyword)
  (check-type action keyword)
  (let ((a (gethash action *cadgui-actions*)))
    (setf (gethash id *cadgui-dialogs*)
          (make-cadgui-dialog :id id :title (or title (string id)) :action action
                              :fields (or fields (and a (action-params a))))))
  id)

(defun cadgui-list-dialogs ()
  "Ids of all registered dialogs, sorted by name."
  (sort (loop for d being the hash-values of *cadgui-dialogs* collect (dialog-id d))
        #'string< :key #'symbol-name))

(defun cadgui-describe-dialog (id)
  "A plist (:id :title :action :fields) describing dialog ID, or NIL -- the
structured self-description the GUI builds its widgets from and an AI driver reads
(each field a (NAME TYPE DOC) triple, the same shape as an action's params)."
  (let ((d (gethash id *cadgui-dialogs*)))
    (when d (list :id (dialog-id d) :title (dialog-title d)
                  :action (dialog-action d) :fields (dialog-fields d)))))

(defun cadgui-submit-dialog (id values)
  "Submit dialog ID with VALUES (a list, one per field in order): invoke the
dialog's action with those values through the SINGLE entry point
(CADGUI-INVOKE-ACTION). THE route the GUI's OK button and an AI / test driver both
take, so a dialog never mutates state by another path. Signals
CADGUI-UNKNOWN-DIALOG for an unknown id."
  (let ((d (gethash id *cadgui-dialogs*)))
    (unless d (error 'cadgui-unknown-dialog :id id))
    (apply #'cadgui-invoke-action (dialog-action d) values)))

(defun cadgui-register-builtin-dialogs ()
  "Register cadgui's built-in dialogs. Idempotent (re-registration replaces)."
  ;; The Draw > Circle... dialog: centre X/Y + radius, submitting :add-circle --
  ;; exact parametric geometry, the dialog counterpart to the interactive
  ;; :draw-circle. Its fields are :add-circle's three required typed params.
  (cadgui-register-dialog
   :add-circle-dialog :title "Add Circle" :action :add-circle
   :fields '((cx real "centre X") (cy real "centre Y") (r real "radius")))
  ;; The Settings > Set Sysvar... dialog: a NAME + VALUE form submitting :set-sysvar
  ;; -- the typed-form counterpart of the action. Its two fields are :set-sysvar's
  ;; params (value as a string, which host-setvar coerces to the sysvar's kind).
  (cadgui-register-dialog
   :set-sysvar-dialog :title "Set Sysvar" :action :set-sysvar
   :fields '((name string "system variable name") (value string "new value"))))

(cadgui-register-builtin-dialogs)
