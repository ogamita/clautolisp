;;;; command-hatch-edges.lisp -- HATCHSETBOUNDARY, HATCHSETORIGIN, BREAKATPOINT, XEDGES.
;;;; Measured on 2026-12-27 on AutoCAD 2022, BricsCAD V25.2 and V27.1: probes/sunset/probe-more-commands-28.lsp and -29.lsp.

(in-package #:clautolisp.cador)

;;; --- Hatches (AutoCAD) --------------------------------------------------------------------------------------------------

(defun %next-pick (host wanted-p)
  "The entity of the first answer that is one for which WANTED-P is true; the products ask again after the others."
  (loop
    (when (or (null *answers*) (equal "" (first *answers*)) (%note-input-end (first *answers*)))
      (when (equal "" (first *answers*)) (pop *answers*))
      (throw 'no-more-answers t))
    (let ((entity (%take-pick host *answers*)))
      (pop *answers*)
      (when (and entity (funcall wanted-p entity)) (return entity)))))

(defun %answer-selection (host)
  (multiple-value-bind (entities rest) (%command-selection host *answers*)
    (setf *answers* rest)
    entities))

(defun %hatch-entity-p (entity) (eq :hatch (entity-handle-kind entity)))

(defun %cmd-hatchsetboundary (host tokens)
  "HATCHSETBOUNDARY: a hatch, the objects that go around it from now on, and a RETURN. It has the loops of an area then: a polyline
where it is associative, else edges."
  (let ((*answers* tokens))
    (catch 'no-more-answers
      (let* ((hatch (%next-pick host #'%hatch-entity-p))
             (loops (remove-if-not #'object-loop-closed (%loops-with-depths (%object-loops host (%answer-selection host))))))
        (when loops
          ;; nothing is changed before that RETURN
          (%answer '(:point))
          (let* ((associative (%associative-hatch-p hatch)) (pixel (%pixel-size host))
                 (data (%with-loops (entity-handle-data hatch)
                                    (loop for loop in loops for sources = (object-loop-sources loop)
                                          collect (append (%object-loop-groups loop (+ 4 (%loop-flags loop)) associative)
                                                          (if associative
                                                              (cons (cons 97 (length sources))
                                                                    (loop for source in sources collect (cons 330 (entity-handle-id source))))
                                                              (list (cons 97 0)))))))
                 (at (position 98 data :key #'%code)))
            (when associative (%forget-hatch host hatch))
            (setf (entity-handle-data hatch)
                  (if (and pixel at (not (find 47 data :key #'%code)))
                      (append (subseq data 0 at) (list (cons 47 pixel)) (nthcdr at data))
                      data))
            (%associate host hatch)))))
    *answers*))

(defun %cmd-hatchsetorigin (host tokens)
  "HATCHSETORIGIN: hatches, and the point where their patterns begin; the one before is in the extended data. In a UCS AutoCAD takes the point out of it twice."
  (let ((*answers* tokens))
    (catch 'no-more-answers
      (let ((hatches (remove-if-not #'%hatch-entity-p (%answer-selection host))))
        (when hatches
          (let ((origin (%xy (%out-of-ucs (or (%answer '(:point)) (throw 'no-more-answers t))))))
            (dolist (hatch hatches)
              (let* ((data (entity-handle-data hatch))
                     ;; it is in the UCS that the hatch was made in, taken for the current one
                     (own (%out-of-ucs (or (cdr (assoc 1010 (%application-xdata data "ACAD"))) (list 0.0d0 0.0d0 0.0d0)))))
                (when (find 53 data :key #'%code)
                  (%change-entity hatch (%put-xdata host (%moved-pattern data own origin) "ACAD" (list (cons 1010 (%xyz origin))))))))))))
    *answers*))

(defun %moved-pattern (data from to)
  "DATA of a hatch with all the lines of its pattern moved by the way between the origins FROM and TO."
  (let ((in-pattern nil) (dx (- (%num (first to)) (first from))) (dy (- (%num (second to)) (second from))))
    (loop for pair in data for code = (%code pair)
          when (eql 53 code) do (setf in-pattern t)
            collect (cond ((and in-pattern (eql 43 code)) (cons 43 (+ (cdr pair) dx)))
                          ((and in-pattern (eql 44 code)) (setf in-pattern nil) (cons 44 (+ (cdr pair) dy)))
                          (t pair)))))

;;; --- BREAKATPOINT (AutoCAD) ---------------------------------------------------------------------------------------------

(defun %breakable-p (host entity)
  (and (not (eq :mline (entity-handle-kind entity))) (not (eq :none (nth-value 2 (%path-range (%cut-form host entity)))))))

(defun %polyline-opened (data)
  "The groups of a closed LWPOLYLINE as those of an open one that ends where it begins."
  (let* ((start (position 10 data :key #'%code)) (next (position 10 data :key #'%code :start (1+ start)))
         (end (1+ (position-if (lambda (pair) (member (%code pair) '(10 40 41 42 91))) data :from-end t)))
         (first (mapcar (lambda (pair) (if (eql 42 (car pair)) (cons 42 0.0d0) pair)) (subseq data start (or next end))))
         (opened (append (subseq data 0 end) (copy-tree first) (nthcdr end data))))
    (%put-group (%put-group opened 70 (logandc2 (%group data 70 0) 1)) 90 (1+ (%group data 90)))))

(defun %cmd-breakatpoint (host tokens)
  "BREAKATPOINT: an object and a point, where it falls into two. A closed polyline does too, but not at its start; a circle and an
ellipse stay."
  (let ((*answers* tokens))
    (catch 'no-more-answers
      (let* ((entity (%next-pick host (lambda (entity) (%breakable-p host entity)))) (point (%xy (%answer-point))) (form (%cut-form host entity))
             (place (%place-of form point)))
        (multiple-value-bind (low high closed) (%path-range form)
          (let ((inside (and (or (null low) (< (+ low 1d-9) place)) (or (null high) (< place (- high 1d-9))))))
            (cond ((not inside))
                  ((not closed) (%take-out host entity place place))
                  ((eq :lwpolyline (entity-handle-kind entity))
                   (%change-entity entity (%polyline-opened (entity-handle-data entity)))
                   (%take-out host entity place place)))))))
    *answers*))

;;; --- XEDGES -------------------------------------------------------------------------------------------------------------

(defun %same-redge-p (a b)
  (flet ((near (p q) (< (%vlen (%v- p q)) +region-gap+)))
    (and (near (%redge-at a 0.5d0) (%redge-at b 0.5d0))
         (or (%whole-redge-p a)
             (and (near (redge-from a) (redge-from b)) (near (redge-to a) (redge-to b)))
             (and (near (redge-from a) (redge-to b)) (near (redge-to a) (redge-from b)))))))

(defun %edges-of-loops (loops)
  "The edges of LOOPS, each once, as they go in the text of the body."
  (let ((edges '()))
    (dolist (loop loops (nreverse edges))
      (dolist (edge loop)
        (unless (member edge edges :test #'%same-redge-p) (push edge edges))))))

(defun %curves-of-edges (loops)
  "The groups of the curves on the edges of LOOPS. BricsCAD makes a POINT of the top of a cone."
  (loop for edge in (%edges-of-loops loops)
        if (%point-loop-p (list edge))
          when (%bricscad-p) collect (list (cons 0 "POINT") (cons 100 "AcDbPoint") (cons 10 (redge-from edge))) end
        else collect (let ((edge (if (redge-turned edge) (%reversed-redge edge) edge)))
                       (loop for pair in (%redge-groups edge (or (redge-axis edge) (list 0.0d0 0.0d0 1.0d0)))
                             ;; an arc never ends at a whole turn
                             collect (if (and (eql 51 (%code pair)) (> 1d-9 (abs (- (cdr pair) (* 2 pi))))) (cons 51 0.0d0) pair)))))

(defun %mesh-sides (data)
  "The sides of the faces of a MESH, each once, as pairs of points."
  (let* ((points (coerce (loop for pair in data when (eql 10 (%code pair)) collect (cdr pair)) 'vector)) (seen (make-hash-table :test #'equal))
         (numbers (loop for (pair . more) on data when (eql 93 (%code pair)) return (loop repeat (cdr pair) for pair in more collect (cdr pair)))))
    (loop while numbers
          append (let* ((count (pop numbers)) (face (loop repeat count while numbers collect (pop numbers))))
                   (loop for (from . more) on face
                         for to = (or (first more) (first face)) for side = (list (min from to) (max from to))
                         unless (gethash side seen)
                           collect (progn (setf (gethash side seen) t) (list (aref points (first side)) (aref points (second side)))))))))

(defun %cmd-xedges (host tokens)
  "XEDGES: a curve on each edge of the solids and regions, and on AutoCAD of the meshes, that are selected. They stay."
  (let ((*answers* tokens))
    (dolist (entity (%answer-selection host))
      (let ((data (entity-handle-data entity)))
        (flet ((draw (groups)
                 (%command-entity host (list* (first groups) (cons 100 "AcDbEntity") (cons 8 (%current-layer-name host)) (rest groups)))))
          (let ((kind (%com-string (cdr (assoc 0 data)))))
            (cond ((member kind '("3DSOLID" "SURFACE" "PLANESURFACE" "EXTRUDEDSURFACE" "REVOLVEDSURFACE" "SWEPTSURFACE" "LOFTEDSURFACE") :test #'equalp)
                    (mapc #'draw (%curves-of-edges (loop for face in (%solid-faces data t) append (sface-loops face)))))
                  ((equalp kind "REGION") (mapc #'draw (%curves-of-edges (loop for face in (%region-faces data t) append (rface-loops face)))))
                  ((and (equalp kind "MESH") (not (%bricscad-p)))
                   (loop for side in (%mesh-sides data) do (%draw-3dpoly host side))))))))
    *answers*))

(define-cador-command "HATCHSETBOUNDARY" '%cmd-hatchsetboundary)
(define-cador-command "HATCHSETORIGIN" '%cmd-hatchsetorigin)
(define-cador-command "BREAKATPOINT" '%cmd-breakatpoint)
(define-cador-command "XEDGES" '%cmd-xedges)
