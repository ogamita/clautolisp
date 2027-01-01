;;;; cadgui-support.lisp -- cador-side support API for the cadgui GUI layer.
;;;;
;;;; The qt6-gui epic's cadgui system drives cador through a small public API
;;;; that cador's command surface did not need before the GUI: the per-document
;;;; last-pick / pick-tolerance state a pointer UX keeps, the pick-first
;;;; (noun-verb) selection seam, the entity grip geometry, and the command
;;;; name / known-command predicates a command line uses to tell a command from
;;;; a typed lisp value.  On the pre-GUI cador these lived in the command /
;;;; model / prompt files; on master's cador base they are gathered here as the
;;;; cadgui port (master base + port cadgui), so master's own files stay
;;;; untouched.  The functions are thin and delegate to the master cador API
;;;; (%command-name, *cador-commands*, %pick-entity, the entity accessors).
;;;;
;;;; Per-document GUI state (last pick, pick tolerance) is held in side tables
;;;; keyed by the document key rather than on master's DOC-SESSION struct, so
;;;; the port adds no slot to master's model.
;;;;
;;;; SPEC-UNCERTAIN: the keyed pick tolerance is consulted on the active
;;;; document at pick time (cador-pick-first-entity binds *pick-tolerance*).
;;;; The original per-doc-session design (HEAD model.lisp) let a driver thread
;;;; set the tolerance of a not-yet-active document; the headless build/tests
;;;; exercise a single active document, where active-key lookup is equivalent.
;;;; See issues/open/deferred-cadgui-port-onto-master-cador.issue.

(in-package #:clautolisp.cador)

;;; --- command name / known-command predicates (was command-api) ---------

(defun cador-command-name (token)
  "The normalized (upcased, \"_\"/\".\"-stripped) command name of TOKEN, or NIL
when TOKEN reads as data (a number, a point, RETURN, PAUSE) rather than a
command name.  The public face of %command-name, for a command-line front end
that must tell a command name from a typed lisp value."
  (%command-name token))

(defun cador-known-command-p (token)
  "True when TOKEN names a command the engine knows (so a command-line front
end should dispatch it as a command, not evaluate it as a lisp symbol)."
  (let ((name (%command-name token)))
    (and name (gethash name *cador-commands*) t)))

;;; --- per-document GUI pick state (DOC-SESSION slots) --------------------
;;;
;;; The GUI last-pick and pick tolerance live on master's DOC-SESSION struct
;;; (model.lisp slots last-pick / pick-tolerance), reached by document key
;;; through cador-document-session. The session is per host and per document
;;; key, so a driver thread can set a not-yet-active document's tolerance and
;;; the owning thread picks with it later -- thread-exact, unlike the earlier
;;; global side tables keyed only by (reused) document key.

(defun cador-last-pick (host &optional (key (cador-active-document-key host)))
  "The entity the GUI last picked in document KEY of HOST, or NIL. KEY defaults
to the active document; an MDI reader passes a specific document's key so it
reports THAT document's pick rather than whichever document is active."
  (doc-session-last-pick (cador-document-session host key)))

(defun (setf cador-last-pick) (entity host &optional (key (cador-active-document-key host)))
  (setf (doc-session-last-pick (cador-document-session host key)) entity))

(defun clear-cador-last-pick (host key)
  "Drop the GUI last-pick of document KEY (so the grip/selection readers report
nothing there), as when a fresh document is created: it has nothing picked yet.
KEY is a cador document key, which need not be the active one -- so a document
can be cleared at open time, before it is activated."
  (setf (doc-session-last-pick (cador-document-session host key)) nil))

;; Route cador's pick-notification hook (typed-input.lisp %ask-pick) to the GUI
;; last-pick table, so an entsel/nentsel during a command -- the verb-noun pick --
;; records the entity the GUI then highlights, the peer of cador-pick-first-entity's
;; noun-verb idle-click pick. master's host-entsel does not know this side table;
;; this is the seam. (headless cador installs the hook too and writes the table;
;; nothing reads it there, so it is a harmless per-pick hash write.)
(setf clautolisp.cador::*cador-note-pick*
      (lambda (host entity) (setf (cador-last-pick host) entity)))

(defun set-cador-pick-tolerance (host key tolerance)
  "Set the GUI pick tolerance (drawing units, or NIL for the exact headless
value) of document KEY, on its DOC-SESSION.  The cadgui driver thread sets it
from the view scale for the document it is about to feed a pick to, even when
that document is not the host's active one."
  (setf (doc-session-pick-tolerance (cador-document-session host key)) tolerance))

;;; --- pick-first (noun-verb) selection (was command-geometry) ------------

(defun cador-pick-first-entity (host point &optional (key (cador-active-document-key host)))
  "Pick-first (noun-verb) selection in document KEY (default the active one): the
entity under POINT (within KEY's GUI pick tolerance) becomes that document's
current pick -- so the grip readers for KEY then return its grips -- and is
returned; NIL when nothing is hit, which also clears KEY's pick. An MDI caller
passes the specific document's key so the pick and the readers agree on it even
when that document is not the host's active one."
  (let* ((tol (doc-session-pick-tolerance (cador-document-session host key)))
         (*pick-tolerance* (or tol *pick-tolerance*))
         (entity (and (consp point) (%pick-entity host point))))
    (setf (cador-last-pick host key) entity)
    entity))

;;; --- entity grip geometry (was command-grip) ---------------------------

(defun entity-grip-points (entity)
  "The grips of ENTITY as a list of (ROLE X Y): ROLE is :VERTEX, :EDGE, :MOVE
or :RADIUS.  NIL when ENTITY has no grips."
  (let ((kind (entity-handle-kind entity)))
    (case kind
      (:line
       (let ((a (%entity-group-value entity 10)) (b (%entity-group-value entity 11)))
         (when (and (consp a) (consp b))
           (let ((ax (%num (first a))) (ay (%num (second a)))
                 (bx (%num (first b))) (by (%num (second b))))
             (list (list :vertex ax ay)
                   (list :vertex bx by)
                   (list :move (* 0.5d0 (+ ax bx)) (* 0.5d0 (+ ay by))))))))
      (:lwpolyline
       ;; A :VERTEX grip on every vertex (a square), plus an :EDGE grip at every
       ;; segment midpoint (a triangle) -- dragging the edge grip translates both
       ;; its incident vertices.  A CLOSED polyline also gets the wrap edge
       ;; (last vertex -> first).
       (let ((verts (loop for pair in (entity-handle-data entity)
                          when (and (consp pair) (group-code-equal-p (car pair) 10)
                                    (consp (cdr pair)))
                            collect (list (%num (first (cdr pair))) (%num (second (cdr pair))))))
             (closed (logtest 1 (or (%entity-group-value entity 70) 0))))
         (flet ((edge (a b) (list :edge (* 0.5d0 (+ (first a) (first b)))
                                       (* 0.5d0 (+ (second a) (second b))))))
           (append
            (loop for v in verts collect (list :vertex (first v) (second v)))
            (loop for (a b) on verts when b collect (edge a b))
            (when (and closed (>= (length verts) 2))
              (list (edge (car (last verts)) (first verts))))))))
      (:circle
       (let ((c (%entity-group-value entity 10))
             (r (%num (or (%entity-group-value entity 40) 0.0d0))))
         (when (consp c)
           (let ((cx (%num (first c))) (cy (%num (second c))))
             (list (list :move cx cy)
                   (list :radius (+ cx r) cy)
                   (list :radius cx (+ cy r))
                   (list :radius (- cx r) cy)
                   (list :radius cx (- cy r)))))))
      (:arc
       (let ((c (%entity-group-value entity 10))
             (r (%num (or (%entity-group-value entity 40) 0.0d0))))
         (when (consp c)
           (let ((cx (%num (first c))) (cy (%num (second c))))
             (list (list :move cx cy)
                   (list :radius (+ cx r) cy))))))
      (:point
       (let ((p (%entity-group-value entity 10)))
         (when (consp p) (list (list :vertex (%num (first p)) (%num (second p)))))))
      ((:text :mtext :attrib :attdef :insert)
       (let ((p (%entity-group-value entity 10)))
         (when (consp p) (list (list :move (%num (first p)) (%num (second p)))))))
      (t
       (let ((p (%entity-group-value entity 10)))
         (when (consp p) (list (list :move (%num (first p)) (%num (second p))))))))))

(defparameter *osnap-type-bits*
  '((:endpoint . 1) (:midpoint . 2) (:center . 4) (:node . 8)
    (:quadrant . 16) (:insertion . 64))
  "Object-snap TYPE keyword -> its OSMODE bit (AutoCAD's OSMODE encoding:
endpoint 1, midpoint 2, centre 4, node 8, quadrant 16, insertion 64). The
intersection/perpendicular/tangent/nearest/extension snaps are not computed
from the grip model and are deferred.")

(defun %snap-type-for-grip (role kind)
  "The object-snap TYPE a grip ROLE denotes, given the entity KIND. A :VERTEX is
an endpoint (a POINT entity's is a node); a :MOVE grip is a line's midpoint, a
circle/arc centre, or a text/insert insertion; a :RADIUS grip is a quadrant; an
:EDGE grip is a polyline segment midpoint."
  (case role
    (:vertex (if (eq kind :point) :node :endpoint))
    (:edge   :midpoint)
    (:radius :quadrant)
    (:move   (case kind
               (:line :midpoint)
               ((:circle :arc) :center)
               ((:text :mtext :attrib :attdef :insert) :insertion)
               (t :insertion)))
    (t :endpoint)))

(defun cador-entity-snap-points (entity osmode)
  "The object-snap points of ENTITY as (TYPE X Y), each kept only when its TYPE's
OSMODE bit is set in OSMODE. Reuses the grip-point geometry (entity-grip-points),
re-labelling each grip with the snap TYPE it denotes (see %snap-type-for-grip)."
  (let ((kind (entity-handle-kind entity)))
    (loop for (role x y) in (entity-grip-points entity)
          for type = (%snap-type-for-grip role kind)
          for bit = (cdr (assoc type *osnap-type-bits*))
          when (and bit (logtest bit osmode))
            collect (list type x y))))

(defun grip-at-point (entity px py tolerance)
  "The (ROLE X Y) grip of ENTITY whose handle is within TOLERANCE world units of
the point (PX PY), the nearest such, or NIL when no grip is within TOLERANCE."
  (let ((grips (entity-grip-points entity))
        (px (%num px)) (py (%num py))
        (tol2 (let ((tt (%num tolerance))) (* tt tt)))
        (best nil) (bestd nil))
    (dolist (g grips best)
      (let ((d (+ (expt (- (second g) px) 2) (expt (- (third g) py) 2))))
        (when (and (<= d tol2) (or (null bestd) (< d bestd)))
          (setf best g bestd d))))))

;;; --- grip editing: the CLAL-GRIPEDIT command (was command-grip) --------
;;;
;;; Dragging a grip to change geometry. The epic's command-grip.lisp was dropped
;;; in the master merge -- only entity-grip-points + the snap helpers above were
;;; recovered -- so this ports %cmd-gripedit onto MASTER's entity-mutation API:
;;; %apply-grip no longer mutates (cdr pair) in place (the epic's form, which is
;;; not how master commits a change) but moves a LINE endpoint with the entmod
;;; %entity-set-group, rebuilds a LWPOLYLINE's group-10 run with %replace-run +
;;; (setf (entity-handle-data ...)) (as %cmd-stretch does, 2D/flat vertices), and
;;; handles the :EDGE grip role -- a polyline segment midpoint whose drag moves
;;; both incident vertices -- that the recovered entity-grip-points now emits.

(defun %grip-nearest (entity pick)
  "The (ROLE X Y) grip of ENTITY nearest the picked point PICK, or NIL."
  (let ((grips (entity-grip-points entity)))
    (when (and grips (consp pick))
      (let ((px (%num (first pick))) (py (%num (second pick)))
            (best nil) (bestd nil))
        (dolist (g grips best)
          (let ((d (+ (expt (- (second g) px) 2) (expt (- (third g) py) 2))))
            (when (or (null bestd) (< d bestd)) (setf best g bestd d))))))))

(defun %lwpolyline-xy-vertices (entity)
  "ENTITY's LWPOLYLINE vertices as a list of (X Y) 2D doubles (master stores the
group-10 run flat)."
  (mapcar (lambda (p) (list (%num (first p)) (%num (second p))))
          (%group-points (entity-handle-data entity) 10)))

(defun %set-lwpolyline-xy-vertices (entity verts)
  "Set ENTITY's LWPOLYLINE vertices to VERTS (each (X Y), in group-10 order) and
note it modified, so the scene regenerates. Replaces each group-10 value in
place, preserving the per-vertex width/bulge/id groups (40/41/42/91) interleaved
between them -- the group-10 run is NOT contiguous, so %replace-run cannot be
used (it would leave the later vertices stranded in the tail). Vertices are
written flat (2D), as master stores them."
  (let ((xy (mapcar (lambda (v) (list (%num (first v)) (%num (second v)))) verts)))
    (setf (entity-handle-data entity)
          (mapcar (lambda (pair)
                    (if (and (consp pair) (group-code-equal-p (car pair) 10) xy)
                        (cons (car pair) (pop xy))
                        pair))
                  (entity-handle-data entity)))
    (%note-entity-modified entity)))

(defun %apply-grip (host entity grip dest)
  "Move GRIP (ROLE X Y) of ENTITY to DEST (a point), by GRIP's role, through
master's entity-mutation API."
  (let* ((role (first grip)) (gx (second grip)) (gy (third grip))
         (dp (%3d dest)) (dx (%num (first dp))) (dy (%num (second dp)))
         (kind (entity-handle-kind entity)))
    (ecase role
      (:move (%entity-translate host entity (- dx gx) (- dy gy) 0.0d0))
      (:radius
       (let ((c (%entity-group-value entity 10)))
         (when (consp c)
           (%entity-set-group entity 40
                              (%vlen (list (- dx (%num (first c))) (- dy (%num (second c))))))
           (%note-entity-modified entity))))
      (:vertex
       (case kind
         (:lwpolyline
          ;; the single group-10 vertex nearest the grip moves to the destination
          (let ((verts (%lwpolyline-xy-vertices entity)) (best nil) (bestd nil))
            (loop for v in verts for i from 0
                  for d = (+ (expt (- (first v) gx) 2) (expt (- (second v) gy) 2))
                  when (or (null bestd) (< d bestd)) do (setf best i bestd d))
            (when best
              (setf (nth best verts) (list dx dy))
              (%set-lwpolyline-xy-vertices entity verts))))
         (t
          ;; LINE (groups 10 and 11) or POINT (group 10): move the nearer defining point
          (let ((bestc nil) (bestd nil))
            (dolist (code '(10 11))
              (let ((p (%entity-group-value entity code)))
                (when (consp p)
                  (let ((d (+ (expt (- (%num (first p)) gx) 2) (expt (- (%num (second p)) gy) 2))))
                    (when (or (null bestd) (< d bestd)) (setf bestc code bestd d))))))
            (when bestc
              (let* ((old (%entity-group-value entity bestc))
                     (z (if (and (consp old) (third old)) (%num (third old)) 0.0d0)))
                (%entity-set-group entity bestc (list dx dy z))
                (%note-entity-modified entity)))))))
      (:edge
       ;; a polyline segment midpoint: both incident vertices move by the delta
       (when (eq kind :lwpolyline)
         (let* ((verts (%lwpolyline-xy-vertices entity))
                (closed (logtest 1 (or (%entity-group-value entity 70) 0)))
                (segs (append (loop for i from 0 below (1- (length verts)) collect (cons i (1+ i)))
                              (when (and closed (>= (length verts) 2))
                                (list (cons (1- (length verts)) 0)))))
                (ddx (- dx gx)) (ddy (- dy gy)) (best nil) (bestd nil))
           (dolist (s segs)
             (let* ((a (nth (car s) verts)) (b (nth (cdr s) verts))
                    (mx (* 0.5d0 (+ (first a) (first b)))) (my (* 0.5d0 (+ (second a) (second b))))
                    (d (+ (expt (- mx gx) 2) (expt (- my gy) 2))))
               (when (or (null bestd) (< d bestd)) (setf best s bestd d))))
           (when best
             (let ((a (nth (car best) verts)) (b (nth (cdr best) verts)))
               (setf (nth (car best) verts) (list (+ (first a) ddx) (+ (second a) ddy)))
               (setf (nth (cdr best) verts) (list (+ (first b) ddx) (+ (second b) ddy))))
             (%set-lwpolyline-xy-vertices entity verts))))))))

(defun %cmd-gripedit (host tokens)
  "CLAL-GRIPEDIT <entity> <destination>: stretch the entity's grip nearest the
ENTSEL pick to the destination. A clautolisp extension (the :grip-stretch action
drives it as (command \"CLAL-GRIPEDIT\" (entsel) (getpoint)))."
  (multiple-value-bind (entity pick)
      (if (%entsel-token-p (first tokens))
          (%entsel-entity host (first tokens))
          (let ((p (%command-token-point (first tokens))))
            ;; The grab point is a GRIP location, which need not lie on the
            ;; entity's geometry: a circle's / block's MOVE grip is its centre,
            ;; 5+ units from the edge, so %pick-entity there hits nothing. Fall
            ;; back to the document's current pick-first entity -- the one whose
            ;; grips are showing and being dragged -- so its centre grip moves it
            ;; (deferred-cadgui-move-grip-off-geometry).
            (values (and p (or (%pick-entity host p)
                               (cador-last-pick host (cador-active-document-key host))))
                    p)))
    (when (and entity pick)
      (pop tokens)
      (let ((dest (%command-token-point (first tokens))))
        (when dest
          (pop tokens)
          (let ((grip (%grip-nearest entity pick)))
            (when grip (%apply-grip host entity grip dest)))))))
  tokens)

(define-cador-command "CLAL-GRIPEDIT" '%cmd-gripedit)

(defun %cmd-clal-pick (host tokens)
  "CLAL-PICK <point>: pick-first (noun-verb) selection -- the entity under the
world POINT becomes the active document's current pick, so the grip and
selection readers then return its grips; a pick that hits nothing clears the
document's pick. A clautolisp extension the GUI pointer layer drives on an idle
click (the shell feeds (command \"CLAL-PICK\" \"X,Y\") from MdiCanvas::pickFirstAt)."
  (let ((p (%command-token-point (first tokens))))
    (when p
      (pop tokens)
      (cador-pick-first-entity host p)))
  tokens)

(define-cador-command "CLAL-PICK" '%cmd-clal-pick)
;; A noun-first pick changes only the selection, no drawing geometry, so it must
;; not make an undo step -- else a click sits on the undo stack and the next U
;; undoes the click, not the last real edit (moving / resizing an entity then U
;; "did nothing"; deferred-cadgui-undo-selection-noise).
(pushnew "CLAL-PICK" *cador-non-undoable-commands* :test #'string-equal)

;;; The get-family read-descriptor dynamic vars (*cador-ui-projection*,
;;; *cador-read-input-kind*, *cador-read-file*) and the park-META helpers that
;;; consult them now live in prompt-api.lisp -- the earliest cador file on the
;;; read path, so the typed readers bind them per read and %cador-maybe-park-read
;;; threads the descriptor to the cadgui driver. (They were port stubs here.)
