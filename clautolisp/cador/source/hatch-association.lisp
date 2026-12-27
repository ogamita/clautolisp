;;;; hatch-association.lisp -- the loops that whole objects make for a hatch, and how an associative hatch and the
;;;; objects around it follow each other. Measured on 2026-12-25 in AutoCAD 2022, BricsCAD V25 and V27:
;;;; probes/sunset/probe-hatch-reactors.lsp, -2, probe-hatch-follows.lsp and probe-hatch-loops.lsp.
;;;;
;;;; The hatch names its objects in the groups 330 after the 97 of each loop, and they have the hatch among their
;;;; reactors. At the end of a command that changed one of them the hatch has its loops made again; ENTMOD and ActiveX
;;;; do not do that, but the next command shows what they changed.
;;;;
;;;; Not followed: AutoCAD drops the island of a hatch made from a point when the object of that moves, and names the
;;;; object of a loop that is not closed ten times.

(in-package #:clautolisp.cador)

;;; --- The loops of whole objects ------------------------------------------------------------------------

(defstruct (object-loop (:conc-name object-loop-))
  "EDGES are (FROM TO BULGE), or (FROM TO NIL ELLIPSE START SWEEP) for a part of an ellipse; CIRCLE when it is one;
SOURCES are the entities; DEPTH says how many others are around it, and IN-CIRCLE that one of them is a circle."
  edges closed circle sources (depth 0) in-circle)

(defun %turned-edge (edge)
  (destructuring-bind (from to bulge &optional ellipse start sweep) edge
    (if ellipse
        (list to from nil ellipse (+ start sweep) (- sweep))
        (list to from (- bulge)))))

(defun %ellipse-place (ellipse parameter)
  (let ((axis (%xy (%entity-group-value ellipse 11))) (ratio (%num (%entity-group-value ellipse 40))))
    (%v+ (%xy (%entity-group-value ellipse 10))
         (%v+ (%v* (cos parameter) axis)
              (%v* (* ratio (sin parameter)) (list (- (second axis)) (first axis)))))))

(defun %near-ends-p (a b) (< (%distance-2d a b) 1d-6))

(defun %object-edges (host entity)
  "The edges of ENTITY in a loop, in its own direction; NIL for a kind that bounds no hatch here."
  (case (entity-handle-kind entity)
    (:line (list (list (%xy (%entity-group-value entity 10)) (%xy (%entity-group-value entity 11)) 0.0d0)))
    (:arc (let* ((centre (%xy (%entity-group-value entity 10))) (radius (%num (%entity-group-value entity 40)))
                 (from (%num (%entity-group-value entity 50))) (to (%num (%entity-group-value entity 51))))
            (flet ((at (angle) (%v+ centre (list (* radius (cos angle)) (* radius (sin angle))))))
              (list (list (at from) (at to) (tan (/ (mod (- to from) (* 2 pi)) 4)))))))
    (:ellipse (let* ((from (%num (or (%entity-group-value entity 41) 0)))
                     (to (%num (or (%entity-group-value entity 42) (* 2 pi)))) (sweep (- to from)))
                (when (<= sweep 0) (incf sweep (* 2 pi)))
                (list (list (%ellipse-place entity from) (%ellipse-place entity to) nil entity from sweep))))
    ((:circle :lwpolyline)
     (let ((pairs (%boundary-vertices entity)))
       (loop for ((from . bulge) next) on (if (%closed-boundary-p entity) (append pairs (list (first pairs))) pairs)
             while next
             unless (and (%near-ends-p from (car next)) (zerop bulge)) collect (list from (car next) bulge))))
    (:polyline (let ((twin (first (%edge-curves host entity))))
                 (and twin (%object-edges host twin))))
    (t nil)))

(defun %edges-on-the-plane (entity edges)
  "EDGES, those of ENTITY in its own plane, on the plane of the hatch: turned over where it is seen from below, else as the
products see it from above (probe-hatches-in-a-ucs.lsp). NIL for an arc that would be a part of an ellipse."
  (let ((normal (%3d (or (%entity-group-value entity 210) '(0 0 1)))))
    (flet ((near-p (other) (< (%vlen (%v- normal other)) 1d-9)))
      (cond ((or (not (member (entity-handle-kind entity) '(:arc :circle :lwpolyline))) (near-p '(0 0 1))) edges)
            ((near-p '(0 0 -1))
             (loop for ((x1 y1) (x2 y2) bulge) in edges collect (list (list (- x1) y1) (list (- x2) y2) (- bulge))))
            ((every (lambda (edge) (zerop (third edge))) edges)
             (let ((axes (%plane-axes normal)) (height (%num (or (%entity-group-value entity 38) 0))))
               (flet ((seen (point) (%xy (%plane->world axes (list (first point) (second point) height)))))
                 (loop for (from to) in edges for a = (seen from) for b = (seen to)
                       unless (%near-ends-p a b) collect (list a b 0.0d0)))))))))

(defun %circle-from-above (circle)
  (if (%mirrored-p circle)
      (let* ((data (entity-handle-data circle)) (centre (%3d (%entity-group-value circle 10))))
        (make-entity-handle :id (entity-handle-id circle) :kind :circle
                            :data (%put-group data 10 (cons (- (first centre)) (rest centre)))))
      circle))

(defun %edges-closed-p (edges) (%near-ends-p (first (first edges)) (second (first (last edges)))))

(defun %object-loops (host entities)
  "The loops that ENTITIES make, those that are open joined at their ends; in the order of the first one of each."
  (let ((left (loop for entity in entities
                    for seen = (%seen-entity host entity)
                    for edges = (%edges-on-the-plane seen (%object-edges host seen)) when edges collect (cons entity edges)))
        (loops '()))
    (loop while left
          do (let* ((first (pop left)) (sources (list (car first))) (edges (cdr first))
                    (single (%edges-closed-p edges)))
               (unless single
                 (loop until (%edges-closed-p edges)
                       do (let* ((end (second (first (last edges))))
                                 (next (find-if (lambda (one)
                                                  (and (not (%edges-closed-p (cdr one)))
                                                       (or (%near-ends-p end (first (second one)))
                                                           (%near-ends-p end (second (first (last one)))))))
                                                left)))
                            (unless next (return))
                            (setf left (remove next left :test #'eq)
                                  sources (append sources (list (car next)))
                                  edges (append edges
                                                (if (%near-ends-p end (first (second next)))
                                                    (cdr next)
                                                    (reverse (mapcar #'%turned-edge (cdr next)))))))))
               (push (make-object-loop :edges edges :closed (%edges-closed-p edges) :sources sources
                                       :circle (and single (eq :circle (entity-handle-kind (car first))) (%circle-from-above (%seen-entity host (car first)))))
                     loops)))
    (nreverse loops)))

(defun %edge-spans-of (edges)
  "EDGES as spans (NIL FROM TO BULGE), the curves in short lines."
  (flet ((lines (place start sweep)
           (loop for step below 64
                 collect (list nil (funcall place (+ start (* sweep (/ step 64))))
                               (funcall place (+ start (* sweep (/ (1+ step) 64)))) 0.0d0))))
    (loop for (from to bulge ellipse start sweep) in edges
          append (cond (ellipse (lines (lambda (at) (%ellipse-place ellipse at)) start sweep))
                       ((zerop bulge) (list (list nil from to bulge)))
                       (t (let* ((centre (%span-centre from to bulge)) (radius (%distance-2d centre from)))
                            (lines (lambda (at) (list (+ (first centre) (* radius (cos at))) (+ (second centre) (* radius (sin at)))))
                                   (%point-angle centre from) (* 4 (atan bulge)))))))))

(defun %loops-with-depths (loops)
  "Say in each of LOOPS how many of the others are around it; BricsCAD has the outer ones first."
  (let ((spans (mapcar (lambda (loop) (cons loop (%edge-spans-of (object-loop-edges loop)))) loops)))
    (dolist (loop loops)
      (setf (object-loop-depth loop)
            (count-if (lambda (other)
                        (and (not (eq loop (car other))) (object-loop-closed (car other))
                             (%inside-loops-p (list (cdr other)) (first (first (object-loop-edges loop))))
                             (progn (when (object-loop-circle (car other)) (setf (object-loop-in-circle loop) t))
                                    t)))
                      spans)))
    (if (%command-bricscad-p) (stable-sort (copy-list loops) #'< :key #'object-loop-depth) loops)))

(defun %loop-flags (loop)
  "The kind 92 of LOOP, without what its form adds."
  (let ((depth (object-loop-depth loop)))
    (cond ((zerop depth) 1)
          ((%command-bricscad-p) (if (= 1 depth) 16 0))
          ((and (= 1 depth) (object-loop-circle loop) (object-loop-in-circle loop)) 17)
          (t 16))))

(defun %oriented-edges (loop counter-clockwise)
  "The edges of the closed LOOP in the direction that BricsCAD writes: from its second corner when they are turned."
  (let* ((edges (object-loop-edges loop))
         (area (%signed-area (loop for (from to bulge) in edges collect (make-piece :from from :to to :bulge bulge)))))
    (cond ((eq counter-clockwise (plusp area)) edges)
          ((object-loop-circle loop) (loop for (from to bulge) in edges collect (list from to (- bulge))))
          (t (mapcar #'%turned-edge (cons (first edges) (reverse (rest edges))))))))

(defun %object-loop-groups (loop &optional (flags (%loop-flags loop)) polyline)
  "The groups of LOOP in a hatch, of the kind FLAGS. BricsCAD writes a polyline when it can, outer loops
counter-clockwise and the others clockwise; AutoCAD edges, or a POLYLINE where one was."
  (let* ((bricscad (%command-bricscad-p)) (edges (object-loop-edges loop)) (closed (object-loop-closed loop))
         (flags (logandc2 flags 34))
         (polyline (and closed (or bricscad polyline) (notany #'fourth edges))))
    (when (and polyline (or bricscad (object-loop-circle loop))) (setf edges (%oriented-edges loop (logtest 1 flags))))
    (cons (cons 92 (logior flags (if polyline 2 0) (if closed 0 32)))
          (if polyline
              (let ((bulged (notevery (lambda (edge) (zerop (third edge))) edges)))
                (list* (cons 72 (if bulged 1 0)) (cons 73 1) (cons 93 (length edges))
                       (loop for (from nil bulge) in edges
                             collect (cons 10 (%xyz from)) when bulged collect (cons 42 (%num bulge)))))
              (if (object-loop-circle loop)
                  (let ((circle (object-loop-circle loop)))
                    (list (cons 93 1) (cons 72 2) (cons 10 (%xyz (%entity-group-value circle 10)))
                          (cons 40 (%num (%entity-group-value circle 40)))
                          (cons 50 0.0d0) (cons 51 (* 2 pi)) (cons 73 1)))
                  (cons (cons 93 (length edges))
                        (loop for (from to bulge ellipse start sweep) in edges
                              append (if ellipse
                                         (let ((start (if (minusp sweep) (mod (- start) (* 2 pi)) start)))
                                           (list (cons 72 3) (cons 10 (%xyz (%entity-group-value ellipse 10)))
                                                 (cons 11 (%xyz (%entity-group-value ellipse 11)))
                                                 (cons 40 (%num (%entity-group-value ellipse 40)))
                                                 (cons 50 (%num start)) (cons 51 (%num (+ start (abs sweep))))
                                                 (cons 73 (if (minusp sweep) 0 1))))
                                         (%span-edge from to bulge)))))))))

;;; --- A hatch and its objects ---------------------------------------------------------------------------

(defun %associative-hatch-p (entity)
  (and (eq :hatch (entity-handle-kind entity)) (eql 1 (%group (entity-handle-data entity) 71 0))))

(defun %loop-sources (groups)
  "The handles in the GROUPS of a loop."
  (loop for pair in groups when (eql 330 (car pair)) collect (princ-to-string (cdr pair))))

(defun %hatch-sources (hatch)
  "The handles of the objects around HATCH."
  (let ((data (entity-handle-data hatch)))
    (and (find 91 data :key #'%code) (find 75 data :key #'%code)
         (remove-duplicates (loop for groups in (%hatch-loops data) append (%loop-sources groups))
                            :test #'equalp :from-end t))))

(defun %code (pair) (and (consp pair) (car pair)))

(defun %source-entity (host handle)
  (safe-find-entity (cador-active-drawing host) handle :include-deleted t))

(defun %add-reactor (entity handle)
  (unless (member handle (%reactors-of entity) :test #'equalp)
    (%put-reactors entity (append (%reactors-of entity) (list handle)))))

(defun %associate (host hatch)
  "Put HATCH among the reactors of the objects that it names, when it is associative."
  (when (%associative-hatch-p hatch)
    (dolist (handle (%hatch-sources hatch))
      (let ((source (%source-entity host handle)))
        (when source (%add-reactor source (entity-handle-id hatch))))))
  hatch)

(defun %forget-hatch (host hatch)
  "Take HATCH from the reactors of the objects that it names, but for those that are erased."
  (dolist (handle (%hatch-sources hatch))
    (let ((source (%source-entity host handle)))
      (when (and source (not (entity-handle-deleted-p source)))
        (setf (entity-handle-data source) (%without-reactor (entity-handle-data source) (entity-handle-id hatch)))))))

(defun %with-loops (data loops)
  "The DATA of a hatch with other LOOPS, lists of groups."
  (let* ((start (position 91 data :key #'%code)) (end (position 75 data :key #'%code :start start)))
    (append (subseq data 0 start) (list (cons 91 (length loops))) (apply #'append loops) (nthcdr end data))))

(defun %without-sources (data)
  "The DATA of a hatch that follows nothing."
  (%put-group (%with-loops data (loop for groups in (%hatch-loops data)
                                      collect (loop for pair in groups
                                                    unless (eql 330 (car pair))
                                                      collect (if (eql 97 (car pair)) (cons 97 0) pair))))
              71 0))

(defun %set-hatch-data (host hatch data)
  "Give HATCH the DATA, and tell the objects that it names now and those that it does not name any more."
  (%forget-hatch host hatch)
  (setf (entity-handle-data hatch) data)
  (%associate host hatch))

(defun %dissociate (host hatch)
  "HATCH follows nothing any more."
  (when (%associative-hatch-p hatch)
    (%set-hatch-data host hatch (%without-sources (entity-handle-data hatch)))
    (%note-entity-modified hatch)))

(defun %hatches-of (host entity)
  "The associative hatches that have ENTITY around them and are there."
  (loop for handle in (%reactors-of entity)
        for hatch = (%source-entity host handle)
        when (and hatch (not (entity-handle-deleted-p hatch)) (%associative-hatch-p hatch)
                  (member (entity-handle-id entity) (%hatch-sources hatch) :test #'equalp))
          collect hatch))

;;; --- The loops made again ------------------------------------------------------------------------------

(defun %plain-normal-p (entity)
  (let ((normal (%3d (or (%entity-group-value entity 210) '(0 0 1)))))
    (< (%vlen (%v- normal '(0 0 1))) 1d-9)))

(defun %seeds (data)
  (let ((tail (member 98 data :key #'%code)))
    (loop for pair in (rest tail) while (eql 10 (%code pair)) collect (%xy (cdr pair)))))

(defun %area-made-again (host sources seeds)
  "The loop of the area around one of SEEDS that all of SOURCES bound, or NIL."
  (let ((*area-entities* sources))
    (loop for seed in seeds
            thereis (find-if (lambda (loop)
                               (null (set-exclusive-or sources (area-loop-sources loop))))
                             (%area-loops host seed)))))

(defun %loop-made-again (host groups data)
  "The GROUPS of a loop of a hatch with DATA, from its objects as they are now; NIL when the hatch does not follow."
  (let* ((flags (%group groups 92 0))
         (sources (loop for handle in (%loop-sources groups) collect (%source-entity host handle)))
         (new
           (cond
             ((or (null sources) (member nil sources) (some #'entity-handle-deleted-p sources)
                  (notevery #'%plain-normal-p sources))
              (return-from %loop-made-again groups))
             ((logtest 8 flags)
              ;; the text itself, or that of a dimension or an insert; one of several texts is not found again
               (let ((texts (%texts-of host (first sources))))
                 (when (rest texts) (return-from %loop-made-again groups))
                 (let ((loop (and texts (%text-loop (first texts) (first sources)))))
                   (when loop
                     (setf (area-loop-text loop)
                           (cond ((logtest 1 flags) :across) ((logtest 16 flags) :inside) (t :island)))
                     (%area-loop-groups loop)))))
             ((and (logtest 4 flags) (rest sources))
              (%report-edit-option "a hatch in an area that several objects bound, when one changes"
                                   "it stays and is not associative any more" "it follows")
              (and (%command-bricscad-p)
                   (let ((loop (%area-made-again host sources (%seeds data)))) (and loop (%area-loop-groups loop)))))
             (t (let* ((loops (%object-loops host sources)) (first (first loops)))
                  (cond ((null loops) (return-from %loop-made-again groups))
                        ((or (null (rest sources)) (and (null (rest loops)) (object-loop-closed first)))
                         (%object-loop-groups first flags (logtest 2 flags)))
                        (t
                         (%report-edit-option "a hatch whose objects do not meet any more"
                                              "it stays and is not associative any more"
                                              "it follows with a loop that is not closed")
                         (and (%command-bricscad-p)
                              (%object-loop-groups
                               (make-object-loop :edges (loop for loop in loops append (object-loop-edges loop)))
                               flags)))))))))
    (and new (append new (member 97 groups :key #'car)))))

(defun %refit-hatch (host hatch changed)
  "Make the loops of HATCH again that have one of the entities CHANGED."
  (let ((data (entity-handle-data hatch)) (handles (mapcar #'entity-handle-id changed)))
    (when (%plain-normal-p hatch)
      (let ((loops (loop for groups in (%hatch-loops data)
                         collect (if (intersection handles (%loop-sources groups) :test #'equalp)
                                     (or (%loop-made-again host groups data)
                                         (return-from %refit-hatch (%dissociate host hatch)))
                                     groups))))
        (let ((new (%with-loops data loops)))
          (unless (equal new data)
            (setf (entity-handle-data hatch) new)
            (%note-entity-modified hatch)))))))

;;; --- What is erased ------------------------------------------------------------------------------------

(defun %lose-sources (host hatch)
  "Some objects of HATCH were erased. BricsCAD drops a loop without objects when there are others."
  (let* ((data (entity-handle-data hatch)) (loops (%hatch-loops data)))
    (flet ((lost (handle) (let ((source (%source-entity host handle))) (or (null source) (entity-handle-deleted-p source)))))
      (let ((left (remove-if (lambda (groups) (and (%loop-sources groups) (every #'lost (%loop-sources groups)))) loops)))
        (cond ((and left (< (length left) (length loops))
                    (notany (lambda (groups) (some #'lost (%loop-sources groups))) left)
                    (progn (%report-edit-option "the object of one loop of a hatch erased"
                                                "the hatch stays and is not associative any more" "the loop goes")
                           (%command-bricscad-p)))
               (setf (entity-handle-data hatch) (%with-loops data left))
               (%note-entity-modified hatch))
              (t
               ;; AutoCAD's OOPS brings that back too
               (push (cons hatch data) (cador-loosened-hatches host))
               (%dissociate host hatch)))))))

(defun %hatches-after-erase (host erased)
  "The entities ERASED are gone: what follows them does not, and they are no reactors any more."
  (let ((hatches '()))
    (dolist (entity erased)
      (cond ((not (entity-handle-deleted-p entity)))
            ((%associative-hatch-p entity) (%forget-hatch host entity))
            (t (dolist (hatch (%hatches-of host entity)) (pushnew hatch hatches)))))
    (dolist (hatch (nreverse hatches)) (%lose-sources host hatch))))

(defun %hatches-after-oops (host entities)
  "ENTITIES are back."
  (dolist (entity entities)
    (cond ((%associative-hatch-p entity) (%associate host entity))
          ((not (%command-bricscad-p))
           (loop for (hatch . data) in (cador-loosened-hatches host)
                 when (and (not (entity-handle-deleted-p hatch))
                           (loop for groups in (%hatch-loops data)
                                   thereis (member (entity-handle-id entity) (%loop-sources groups) :test #'equalp)))
                   do (%set-hatch-data host hatch data)))))
  (setf (cador-loosened-hatches host) '()))

(defun %hatch-after-entdel (host entity)
  "ENTDEL erased ENTITY: on AutoCAD a hatch and its objects know each other still."
  (when (or (%associative-hatch-p entity) (%hatches-of host entity))
    (%divergence-of-entdel)
    (when (%bricscad-p) (%hatches-after-erase host (list entity)))))

(defun %divergence-of-entdel ()
  (clautolisp.autolisp-runtime:report-vendor-divergence
   "entity-group" "ENTDEL" "an associative hatch or an object around it"
   "they stay associated" "the association ends"))

;;; --- Copies --------------------------------------------------------------------------------------------

(defun %hatches-first (entities)
  "ENTITIES in the order in which both products copy them: a hatch before the first of its objects."
  (let ((result '()))
    (dolist (entity entities (nreverse result))
      (unless (member entity result)
        (dolist (hatch entities)
          (when (and (%associative-hatch-p hatch) (not (member hatch result))
                     (member (entity-handle-id entity) (%hatch-sources hatch) :test #'equalp))
            (push hatch result)))
        (push entity result)))))

(defun %copied-without-hatch (host entity copy)
  "COPY of ENTITY, whose hatches were not copied, has them among its reactors."
  (dolist (hatch (%hatches-of host entity)) (%add-reactor copy (entity-handle-id hatch))))

(defun %hatch-copies (host copies)
  "COPIES are (ENTITY . COPY): the copy of a hatch follows the copies of its objects, or nothing."
  (funcall '%center-copies host copies)
  (funcall '%array-copies host copies)
  (funcall '%followed-copies host copies)
  (dolist (round (%copy-rounds copies))
    (flet ((copy-of (handle)
             (cdr (assoc handle round :key #'entity-handle-id :test #'equalp))))
      (loop for (entity . copy) in round
            do (if (%associative-hatch-p copy)
                   (let ((data (entity-handle-data copy)))
                     (setf (entity-handle-data copy)
                           (if (every #'copy-of (%hatch-sources copy))
                               (%with-loops data
                                            (loop for groups in (%hatch-loops data)
                                                  collect (loop for pair in groups
                                                                collect (if (eql 330 (car pair))
                                                                            (cons 330 (entity-handle-id
                                                                                       (copy-of (princ-to-string (cdr pair)))))
                                                                            pair))))
                               (%without-sources data)))
                     (%associate host copy))
                   (when (notany (lambda (hatch) (assoc hatch round)) (%hatches-of host entity))
                     (when (%hatches-of host entity)
                       (%report-edit-option "a copy of an object around a hatch without the hatch"
                                            "the hatch is not among its reactors" "the hatch is among its reactors")
                       (when (%bricscad-p) (%copied-without-hatch host entity copy)))))))))

(defun %hatch-copied-alone (host entity copy)
  "ActiveX made COPY of ENTITY."
  (funcall '%center-copied host entity copy '())
  (funcall '%array-copied host entity copy '())
  (funcall '%followed-copy host entity copy)
  (cond ((%associative-hatch-p copy)
         (clautolisp.autolisp-runtime:report-vendor-divergence
          "entity-group" "Copy" "an associative hatch" "the copy names the objects of the original"
          "the copy is not associative")
         (when (%bricscad-p) (setf (entity-handle-data copy) (%without-sources (entity-handle-data copy)))))
        (t (%copied-without-hatch host entity copy))))

;;; --- The end of a command ------------------------------------------------------------------------------

(defparameter *commands-without-geometry*
  '("CHPROP" "CHANGE" "SETBYLAYER" "MATCHPROP" "LAYCUR" "LAYMCH" "LAYMRG" "COPYTOLAYER" "DRAWORDER" "HATCHTOBACK")
  "After these AutoCAD does not make loops again.")

(defun %settle-hatches (host name)
  "The command NAME has done its work: the hatches follow."
  (when *command-copies* (%hatch-copies host (reverse *command-copies*)))
  (%hatches-after-erase host (reverse *command-erased*))
  (let ((changed (remove-if #'entity-handle-deleted-p *pending-modified-entities*)) (hatches '()))
    ;; one that was moved without its objects
    (dolist (hatch *command-moved-hatches*)
      (unless (or (member hatch *command-clones*) (entity-handle-deleted-p hatch) (not (%associative-hatch-p hatch))
                  (every (lambda (handle) (find handle changed :key #'entity-handle-id :test #'equalp))
                         (%hatch-sources hatch)))
        (%dissociate host hatch)))
    (when (or (%command-bricscad-p) (not (member name *commands-without-geometry* :test #'string-equal)))
      (dolist (entity changed)
        (dolist (hatch (%hatches-of host entity)) (pushnew hatch hatches)))
      (dolist (hatch (nreverse hatches)) (%refit-hatch host hatch changed))))
  (funcall '%settle-associations host)
  (funcall '%settle-centers host)
  (funcall '%settle-grids host))
