(in-package #:clautolisp.cador)

;;;; viewport-clip.lisp -- the viewports of a layout with a boundary: the options Object and Polygonal of MVIEW,
;;;; and how a viewport and its boundary follow each other.
;;;; Measured on 2026-12-24 in AutoCAD 2022, BricsCAD V25 and V27: probes/sunset/probe-mview-options.lsp and -2.
;;;;
;;;; The viewport has the boundary in its group 340 and #x10000 in its flags, the boundary has the viewport among
;;;; its reactors. The viewport is as large as the box around the boundary, at any time.

(defparameter *clipped-flag* #x10000)

(defun %reactors-of (entity)
  "The handles in the group {ACAD_REACTORS of ENTITY."
  (loop with inside = nil
        for pair in (entity-handle-data entity)
        for code = (and (consp pair) (car pair))
        until (eql 100 code)
        when (eql 102 code) do (setf inside (equal "{ACAD_REACTORS" (cdr pair)))
        when (and inside (eql 330 code)) collect (princ-to-string (cdr pair))))

(defun %without-reactor (data &optional handle)
  "The groups DATA without the reactor HANDLE, or without any; an empty group {ACAD_REACTORS goes too."
  (let ((inside nil) (kept '()) (others '()))
    (dolist (pair data (nreverse kept))
      (let ((code (and (consp pair) (car pair))))
        (cond ((and (eql 102 code) (equal "{ACAD_REACTORS" (cdr pair))) (setf inside t others '()))
              ((not inside) (push pair kept))
              ((eql 102 code)
               (setf inside nil)
               (when others
                 (push (cons 102 "{ACAD_REACTORS") kept)
                 (dolist (other (nreverse others)) (push other kept))
                 (push (cons 102 "}") kept)))
              ((and handle (not (equalp handle (princ-to-string (cdr pair))))) (push pair others)))))))

(defun %put-reactors (entity handles)
  "Make HANDLES the reactors of ENTITY."
  (let* ((data (%without-reactor (entity-handle-data entity)))
         (body (member 100 data :key (lambda (pair) (and (consp pair) (car pair))))))
    (setf (entity-handle-data entity)
          (append (ldiff data body) (list (cons 102 "{ACAD_REACTORS"))
                  (loop for handle in handles collect (cons 330 handle))
                  (list (cons 102 "}")) body))))

(defun %boundary-of (host viewport)
  "The boundary of VIEWPORT, or NIL."
  (let ((handle (%entity-group-value viewport 340)))
    (and handle (logtest *clipped-flag* (or (%entity-group-value viewport 90) 0))
         (safe-find-entity (cador-active-drawing host) (princ-to-string handle) :include-deleted t))))

(defun %viewport-of-boundary (host entity)
  "The viewport that has ENTITY for its boundary, or NIL."
  (loop for handle in (%reactors-of entity)
        for viewport = (safe-find-entity (cador-active-drawing host) handle :include-deleted t)
        when (and viewport (equalp "VIEWPORT" (%data-type-string (entity-handle-data viewport)))
                  (eq entity (%boundary-of host viewport)))
          return viewport))

(defun %box-of-spline (host entity)
  "The corners of the box around the curve of ENTITY itself, not around its control points."
  (let* ((curve (%curve-of host entity))
         (start (clautolisp.autolisp-host:curve-start-param curve))
         (end (clautolisp.autolisp-host:curve-end-param curve))
         (points (loop for i from 0 to 512
                       collect (clautolisp.autolisp-host:curve-point-at-param
                                curve (+ start (* (/ i 512) (- end start)))))))
    (list (list (reduce #'min points :key #'first) (reduce #'min points :key #'second))
          (list (reduce #'max points :key #'first) (reduce #'max points :key #'second)))))

(defun %box-of (host entity)
  "(values CENTRE WIDTH HEIGHT) of the box around ENTITY."
  (destructuring-bind (low high)
      (if (eq :spline (entity-handle-kind entity)) (%box-of-spline host entity) (%entity-bounding-box host entity))
    (values (list (/ (+ (first low) (first high)) 2) (/ (+ (second low) (second high)) 2) 0.0d0)
            (- (first high) (first low)) (- (second high) (second low)))))

(defun %fit-viewport (host viewport boundary &key still)
  "Give VIEWPORT the size and the place of BOUNDARY; the scale stays, and when STILL what is seen stays where it
is on the sheet."
  (multiple-value-bind (centre width height) (%box-of host boundary)
    (when (and (plusp width) (plusp height))
      (let ((before (%num (%entity-group-value viewport 41))))
        (when (and still (plusp before))
          (let ((seen (%v+ (%3d (%entity-group-value viewport 12))
                           (%v* (/ (%num (%entity-group-value viewport 45)) before)
                                (%v- centre (%3d (%entity-group-value viewport 10)))))))
            ;; BricsCAD has it in the target
            (cond ((%bricscad-p)
                   (%entity-set-group viewport 17 (%v+ seen (%3d (%entity-group-value viewport 17))))
                   (%entity-set-group viewport 12 (list 0.0d0 0.0d0 0.0d0)))
                  (t (%entity-set-group viewport 12 seen)))))
        ;; a boundary that gets another size: BricsCAD puts the view in the target then too
        (when (and (not still) (plusp before) (%bricscad-p) (> (abs (- height before)) 1d-9))
          (%entity-set-group viewport 17 (%v+ (%3d (%entity-group-value viewport 12))
                                              (%3d (%entity-group-value viewport 17))))
          (%entity-set-group viewport 12 (list 0.0d0 0.0d0 0.0d0)))
        (%entity-set-group viewport 10 centre)
        (%entity-set-group viewport 40 (%num width))
        (%entity-set-group viewport 41 (%num height))
        (when (plusp before)
          (%entity-set-group viewport 45 (* (%num (%entity-group-value viewport 45)) (/ height before))))))))

(defun %unclip (host viewport)
  "Take the boundary from VIEWPORT. Return it."
  (let ((boundary (%boundary-of host viewport)))
    (when boundary
      (setf (entity-handle-data boundary)
            (%without-reactor (entity-handle-data boundary) (entity-handle-id viewport))))
    (setf (entity-handle-data viewport) (remove 340 (entity-handle-data viewport) :key (lambda (p) (and (consp p) (car p)))))
    (%entity-set-group viewport 90 (logandc2 (or (%entity-group-value viewport 90) 0) *clipped-flag*))
    boundary))

(defun %clip (host viewport boundary)
  "Give VIEWPORT the BOUNDARY."
  (let ((data (entity-handle-data viewport)) (id (entity-handle-id boundary)))
    (setf (entity-handle-data viewport)
          (loop for pair in data
                collect pair
                when (and (consp pair) (eql 90 (car pair))) collect (cons 340 id)))
    (let ((flags (logior *clipped-flag* (%entity-group-value viewport 90))))
      ;; AutoCAD shows no icon of the UCS in it
      (%entity-set-group viewport 90 (if (%bricscad-p) flags (logandc2 flags #x20)))))
  (%put-reactors boundary (append (remove (entity-handle-id viewport) (%reactors-of boundary) :test #'equalp)
                                  (list (entity-handle-id viewport))))
  viewport)

;;; --- They follow each other --------------------------------------------------------------------------

(defvar *following-boundary* nil "Whether a viewport or a boundary is changing because the other one did.")

(defun %follow-boundary (entity change)
  "ENTITY changed, as CHANGE says: :MODIFIED, :ERASED or :UNERASED. When it is the boundary of a viewport, that
one follows, and when it is a viewport with a boundary it goes back to that; both are erased together."
  (let ((viewportp (eq :viewport (entity-handle-kind entity))))
    (when (and (not *following-boundary*)
               (if viewportp (%entity-group-value entity 340) (%reactors-of entity)))
      (let* ((host (ignore-errors (clautolisp.autolisp-runtime:current-evaluation-host)))
             (other (and (typep host 'cador)
                         (if viewportp (%boundary-of host entity) (%viewport-of-boundary host entity))))
             (*following-boundary* t))
        (when other
          (ecase change
            (:modified
             (cond ((entity-handle-deleted-p other))
                   ((not viewportp) (%fit-viewport host other entity))
                   (t (%fit-viewport host entity other))))
            (:erased (unless (entity-handle-deleted-p other) (%erase-entity-and-run host other)))
            (:unerased (when (entity-handle-deleted-p other) (%set-entity-erased other nil)))))))))

(defun %with-boundaries (host entities)
  "ENTITIES, with the boundary of each viewport among them on BricsCAD: there a command works on both."
  (let ((boundaries (loop for entity in entities
                          for boundary = (and (eq :viewport (entity-handle-kind entity)) (%boundary-of host entity))
                          when (and boundary (not (member boundary entities)))
                            collect boundary)))
    (when boundaries
      (%report-layout-divergence "COMMAND" "a viewport with a boundary, selected without that"
                                 "the viewport alone, which stays at the boundary" "both"))
    (if (and boundaries (%command-bricscad-p)) (append entities boundaries) entities)))

;;; --- MVIEW -------------------------------------------------------------------------------------------

(defun %boundary-refused (host entity)
  "Why ENTITY cannot be the boundary of a viewport, or NIL."
  (cond ((null entity) "nothing")
        ((not (member (entity-handle-kind entity) '(:circle :ellipse :spline :lwpolyline :polyline :region)))
         "an object that is no closed curve")
        ((%viewport-of-boundary host entity) "the boundary of another viewport")
        ((eq :region (entity-handle-kind entity)) nil)
        ((clautolisp.autolisp-host:curve-closed-p (%curve-of host entity)) nil)
        ((eq :ellipse (entity-handle-kind entity)) "an arc of an ellipse")
        (t (%report-layout-divergence "COMMAND" "an open polyline or spline for the boundary of a viewport"
                                      "refused" "taken")
           (if (%command-bricscad-p) nil "an object that is not closed"))))

(defun %mview-boundary (host boundary)
  "Make a viewport on the sheet with BOUNDARY, that shows the whole model."
  (multiple-value-bind (centre width height) (%box-of host boundary)
    (multiple-value-bind (view-centre view-height) (%fitted-view host width height)
      (let ((viewport (%add-sheet-viewport host centre width height view-centre view-height)))
        (when viewport (%clip host viewport boundary))))))

(defun %take-boundary (host tokens)
  "(values ENTITY TOKENS): the object that is picked for a boundary, or NIL. One that cannot be is asked for
again. An old polyline becomes a light one, but on BricsCAD."
  (loop until (or (null tokens) (%note-input-end (first tokens)) (equal "" (first tokens)))
        do (multiple-value-bind (entity place rest) (%take-pick host tokens)
             (declare (ignore place))
             (let ((why (%boundary-refused host entity)))
               (cond (why (%note-refused-input "~A, for the boundary of a viewport" why) (pop tokens))
                     (t (when (and (eq :polyline (entity-handle-kind entity)) (not (%command-bricscad-p)))
                          (%make-light host entity (%pedit-vertices host entity)
                                       (logtest 1 (%group (entity-handle-data entity) 70 0))))
                        (return (values entity rest))))))
        finally (return (values nil tokens))))

(defun %draw-boundary (host tokens)
  "(values ENTITY TOKENS): the closed polyline that the points and the options of PLINE draw, or NIL."
  (let ((before (%newest-entity host)) (width (%sysvar-value host "PLINEWID" 0)))
    (cador-set-sysvar host "PLINEWID" 0.0d0)
    (unwind-protect (setf tokens (%cmd-pline host tokens))
      (cador-set-sysvar host "PLINEWID" width))
    (let ((new (%newest-entity host)))
      (cond ((or (null new) (eq new before)) (values nil tokens))
            ((< (or (%entity-group-value new 90) 0) 3)
             (%erase-entity-and-run host new)
             (values nil tokens))
            (t (%entity-set-group new 70 (logior 1 (or (%entity-group-value new 70) 0)))
               (values new tokens))))))

(defun %mview-object (host tokens)
  (multiple-value-bind (boundary tokens) (%take-boundary host tokens)
    (when boundary (%mview-boundary host boundary))
    tokens))

(defun %mview-polygonal (host tokens)
  (multiple-value-bind (boundary tokens) (%draw-boundary host tokens)
    (when boundary (%mview-boundary host boundary))
    tokens))

;;; --- VPCLIP ------------------------------------------------------------------------------------------

(defun %cmd-vpclip (host tokens)
  "VPCLIP: a viewport, then the object that is its new boundary, Polygonal to draw one, or Delete. The scale and
what is seen stay."
  (when (eql 1 (cador-tilemode host))
    (%note-refused-input "VPCLIP in the model")
    (return-from %cmd-vpclip '()))
  (multiple-value-bind (viewport place tokens) (%take-pick host tokens)
    (declare (ignore place))
    (when (eq viewport nil) (return-from %cmd-vpclip tokens))
    ;; the pick of a boundary is one of its viewport
    (let ((viewport (or (%viewport-of-boundary host viewport) viewport)) (boundary nil))
      (cond ((or (not (eq :viewport (entity-handle-kind viewport))) (%sheet-p viewport))
             (%note-refused-input "an object that is no viewport, for VPCLIP"))
            ((%command-option-p (first tokens) "d" "delete")
             (pop tokens)
             (if (%boundary-of host viewport)
                 (let ((old (%unclip host viewport)))
                   (%erase-entity-and-run host old)
                   (%note-entity-modified viewport))
                 (%note-refused-input "Delete of VPCLIP for a viewport without a boundary")))
            (t (if (or (equal "" (first tokens)) (%command-option-p (first tokens) "p" "polygonal"))
                   (setf (values boundary tokens) (%draw-boundary host (rest tokens)))
                   (setf (values boundary tokens) (%take-boundary host tokens)))
               (when boundary
                 (when (%boundary-of host viewport)
                   (%report-layout-divergence "COMMAND" "VPCLIP and a viewport that has a boundary"
                                              "the old boundary stays, without the viewport" "it is erased")
                   (let ((old (%unclip host viewport)))
                     (when (%command-bricscad-p) (%erase-entity-and-run host old))))
                 (%fit-viewport host viewport boundary :still t)
                 (%clip host viewport boundary)
                 (%note-entity-modified viewport))))
      tokens)))

(define-cador-command "VPCLIP" '%cmd-vpclip)

;;; --- Copies ------------------------------------------------------------------------------------------

(defun %clip-copies (host copies)
  "Give the viewports among COPIES, a list of (ENTITY . COPY), the copy of the boundary for theirs; none when that
was not copied."
  (loop for (entity . copy) in copies
        when (and (eq :viewport (entity-handle-kind copy)) (%entity-group-value copy 340))
          do (let* ((boundary (%boundary-of host entity)) (other (cdr (assoc boundary copies))))
               (setf (entity-handle-data copy)
                     (remove 340 (entity-handle-data copy) :key (lambda (pair) (and (consp pair) (car pair)))))
               (%entity-set-group copy 90 (logandc2 (%entity-group-value copy 90) *clipped-flag*))
               (when other (%clip host copy other)))))
