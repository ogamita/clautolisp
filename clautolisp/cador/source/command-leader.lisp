;;;; command-leader.lisp -- LEADER and QLEADER.
;;;;
;;;; Measured on AutoCAD 2022, BricsCAD V25 and V27: probes/sunset/probe-dimension-commands*.lsp.

(in-package #:clautolisp.cador)

;;; --- The leader and its annotation ---------------------------------------------------------------------

(defun %add-leader-entity (host points note &key (arrow t) spline hooked left (kind 3) (tall 0.0d0) (width 0.0d0)
                                              (block-offset '(0.0d0 0.0d0 0.0d0)) (offset '(0.0d0 0.0d0 0.0d0)))
  "Make the leader through POINTS, then what the function NOTE makes, its annotation: KIND is 0 for a text,
2 for a block, 3 for none. LEFT is the group 74."
  (%command-entity
   host (%with-style-differences
         host
         (append (%entity-head host "LEADER" "AcDbLeader")
                 (list (cons 3 (%current-dimstyle-name host))
                       (cons 71 (if arrow 1 0)) (cons 72 (if spline 1 0)) (cons 73 kind)
                       (cons 74 (if left 1 0)) (cons 75 (if hooked 1 0))
                       (cons 40 tall) (cons 41 width) (cons 76 (length points)))
                 (mapcar (lambda (point) (cons 10 (copy-list point))) points)
                 (list (cons 211 (list 1.0d0 0.0d0 0.0d0)) (cons 210 (list 0.0d0 0.0d0 1.0d0))
                       (cons 212 (copy-list block-offset)) (cons 213 (copy-list offset))))))
  (funcall '%tie-new-dimension host (%newest-entity host) (%point-ties host (first points)))
  (when note
    (let ((leader (%newest-entity host)))
      (funcall note)
      ;; the leader comes first, and knows its annotation
      (let ((annotation (%newest-entity host)))
        (unless (eq annotation leader)
          (let* ((data (entity-handle-data leader)) (at (member 211 data :key #'car)))
            (setf (entity-handle-data leader)
                  (append (ldiff data at) (list (cons 340 (entity-handle-id annotation))) at))))))))

(defun %add-leader-text (host text height at attachment anchor &optional (width 0.0d0))
  "The MTEXT of a leader: ATTACHMENT is its group 71, ANCHOR its group 72."
  (%command-entity
   host (list (cons 0 "MTEXT") (cons 100 "AcDbEntity") (cons 100 "AcDbMText")
              (cons 8 (%current-layer-name host)) (cons 10 at) (cons 40 height) (cons 41 width)
              (cons 71 attachment) (cons 72 anchor) (cons 1 text)
              (cons 7 (or (and *made-for-a-leader* (%com-string (%dimension-setting host "DIMTXSTY" "Standard")))
                          (%current-text-style-name host))))))

(defun %leftward-p (points)
  "Whether the last piece through POINTS goes to the left: the annotation is there then."
  (< (first (car (last points))) (first (car (last points 2)))))

(defmacro %with-leader-units ((host units) &body body)
  "BODY makes a leader on BricsCAD with UNITS bound to those of the annotation scale, 1 when the style of dimensions is
not annotative. BricsCAD V26, probe-annotative-objects-4.lsp and -5.lsp: the text is of the text style of the dimensions,
and is enlarged, the gap is not. SPEC-UNCERTAIN for AutoCAD: as before."
  `(let* ((*made-for-a-leader* (and (%bricscad-p) (funcall '%leader-annotation-units ,host)))
          (,units (if (and *made-for-a-leader* (plusp *made-for-a-leader*)) *made-for-a-leader* 1)))
     ,@body))

(defun %add-command-leader (host points arrow spline text
                            &key copied (height (%dimension-variable host "DIMTXT" 2.5d0)))
  "%ADD-SIZED-LEADER with the text at the annotation scale."
  (%with-leader-units (host units)
    (%add-sized-leader host points arrow spline text (if copied height (* units height)) copied)))

(defun %add-sized-leader (host points arrow spline text height copied)
  "Make the leader through POINTS and, when there is a TEXT, the MTEXT at its end. AutoCAD puts the end of the
leader under a text that is COPIED."
  (let* ((left (%leftward-p points)) (end (car (last points))) (spline (and spline (nthcdr 2 points) t))
         (over (not (eql 0 (%dimension-setting host "DIMTAD" 1))))
         (gap (%dimension-variable host "DIMGAP" 0.625d0))
         (lowered (and copied (eq (%current-product) :autocad))))
    (if (null text)
        (%add-leader-entity host points nil :arrow arrow :spline spline :left t)
        (multiple-value-bind (width tall) (%mtext-extents text height)
          (multiple-value-bind (vertices hooked)
              (%leader-vertices host (if spline 1 0) points
                                (if (and lowered over) (%v- end (list 0.0d0 (/ tall 2) 0.0d0)) end) left)
            (%add-leader-entity
             host vertices
             (lambda ()
               (%add-leader-text host text height
                                 (%v+ end (list (if left (- gap) gap) (if over gap 0.0d0) 0.0d0))
                                 (cond ((or lowered (not over)) (if left 6 4)) (left 9) (t 7))
                                 (if lowered 5 1)))
             :arrow arrow :spline spline :hooked hooked :left left :kind 0 :tall tall :width width))))))

(defun %add-block-leader (host points arrow spline note &optional at)
  "Make the leader through POINTS to the block that NOTE inserts, AT a point of its own or at the end."
  (let ((left (%leftward-p points)))
    (%add-leader-entity host points note
                        :arrow arrow :spline (and spline (nthcdr 2 points) t) :kind 2
                        :left (if (eq (%current-product) :autocad) left (not left))
                        :block-offset (if at (%v- (car (last points)) at) '(0.0d0 0.0d0 0.0d0)))))

;;; --- LEADER --------------------------------------------------------------------------------------------

(defun %take-lines (tokens)
  "(values TEXT REST) of the lines of a text up to RETURN; NIL when there is none."
  (let ((lines '()))
    (loop
      (let ((token (first tokens)))
        (when (or (null tokens) (and (not (%line-token token)) (%note-input-end token))) (return))
        (pop tokens)
        (if (equal token "") (return) (when (%text-token token) (push token lines)))))
    (values (and lines (format nil "~{~A~^\\P~}" (nreverse lines))) tokens)))

(defun %text-of-entity (entity)
  "The string of a TEXT or an MTEXT."
  (format nil "~{~A~}" (loop for pair in (entity-handle-data entity)
                             when (and (consp pair) (member (car pair) '(1 3)) (stringp (cdr pair)))
                               collect (cdr pair))))

(defun %leader-of-a-copy (host tokens points arrow spline)
  "The option Copy: a text, or a block. TOKENS after it."
  (multiple-value-bind (entity at rest) (%take-dimension-pick host tokens)
    (declare (ignore at))
    (case (and entity (entity-handle-kind entity))
      ((:text :mtext)
       (%add-command-leader host points arrow spline (%text-of-entity entity)
                            :height (%num (%entity-group-value entity 40)) :copied t))
      (:insert
       (%add-block-leader host points arrow spline
                          (lambda ()
                            (let ((copy (%clone-entity-with-run host entity :signal nil)))
                              (%entity-set-group copy 10 (copy-list (car (last points))))))))
      (t (%note-refused-input "~A, which is no annotation to copy" "an entity")
         (%add-command-leader host points arrow spline nil)
         (setf rest '())))
    rest))

(defun %leader-of-a-block (host tokens points arrow spline)
  "The option Block: the input of -INSERT. TOKENS after it."
  (let ((name (%plain-string-token (first tokens))))
    (cond ((and name (cador-find-table-record host :block-record name))
           (%add-block-leader host points arrow spline
                              (lambda () (setf tokens (%cmd-insert host tokens)))
                              (%command-token-point (second tokens)))
           tokens)
          (t (%note-refused-input "~A, a block that is not there" (first tokens))
             (%add-command-leader host points arrow spline nil)
             '()))))

(defun %cmd-leader (host tokens)
  "LEADER: points, Undo, Format (Spline, STraight, Arrow, None, until RETURN), then RETURN or Annotation:
the lines of a text, or RETURN and Copy, Block, None or Mtext."
  (let ((points '()) (arrow t) (spline nil) (text nil) (annotated nil))
    (loop
      (let ((token (first tokens)))
        (cond ((or (null tokens) (%note-input-end token)) (return))
              ((%command-token-point token) (push (%command-token-point token) points) (pop tokens))
              ((null (rest points)) (pop tokens) (when (equal token "") (return)))
              ((or (equal token "") (%command-option-p token "a" "annotation"))
               (pop tokens) (setf annotated t) (return))
              ((%command-option-p token "u" "undo") (pop tokens) (when (nthcdr 2 points) (pop points)))
              ((%command-option-p token "f" "format")
               (pop tokens)
               (loop
                 (let ((token (first tokens)))
                   (when (or (null tokens) (%note-input-end token)) (return))
                   (pop tokens)
                   (cond ((or (equal token "") (%command-option-p token "x" "exit")) (return))
                         ((%command-option-p token "s" "spline") (setf spline t))
                         ((%command-option-p token "st" "straight") (setf spline nil))
                         ((%command-option-p token "a" "arrow") (setf arrow t))
                         ((%command-option-p token "n" "none") (setf arrow nil)))
                   ;; AutoCAD takes one, BricsCAD goes on asking
                   (when (eq (%current-product) :autocad) (return)))))
              (t (pop tokens)))))
    (unless (rest points) (return-from %cmd-leader tokens))
    (setf points (reverse points))
    (when annotated
      (cond ((equal (first tokens) "")
             (pop tokens)
             (let ((option (first tokens)))
               (cond ((or (null tokens) (%note-input-end option)))
                     ((or (equal option "") (%command-option-p option "m" "mtext"))
                      (multiple-value-setq (text tokens) (%take-lines (rest tokens))))
                     ((%command-option-p option "n" "none") (pop tokens))
                     ((%command-option-p option "c" "copy")
                      (return-from %cmd-leader (%leader-of-a-copy host (rest tokens) points arrow spline)))
                     ((%command-option-p option "b" "block")
                      (return-from %cmd-leader (%leader-of-a-block host (rest tokens) points arrow spline)))
                     (t (%note-refused-input "~A, an annotation of LEADER that is not made" option)
                        (setf tokens '())))))
            (t (multiple-value-setq (text tokens) (%take-lines tokens)))))
    (%add-command-leader host points arrow spline text)
    tokens))

;;; --- QLEADER -------------------------------------------------------------------------------------------

(defun %cmd-qleader (host tokens)
  "QLEADER with the settings it starts with: up to three points, the width of the text, or RETURN, and its
lines. The middle of the first line is at the end of the leader, that of the last one when it goes to the left."
  (let ((points '()) (width 0.0d0) (text nil))
    (loop until (nthcdr 2 points)
          do (multiple-value-bind (point rest) (%take-point tokens)
               (setf tokens rest)
               (unless (consp point) (return))
               (push point points)))
    (unless (or (null tokens) (%note-input-end (first tokens)))
      (setf width (max 0.0d0 (%num (or (%command-token-number (first tokens)) 0))))
      (pop tokens))
    (multiple-value-setq (text tokens) (%take-lines tokens))
    (when (and text (rest points))
     (%with-leader-units (host units)
      (let* ((points (reverse points)) (end (car (last points))) (left (%leftward-p points))
             (height (* units (%dimension-variable host "DIMTXT" 2.5d0))) (gap (%dimension-variable host "DIMGAP" 0.625d0))
             (up (if left (/ height -2) (/ height 2))))
        (multiple-value-bind (wide tall) (%mtext-extents text height)
          (multiple-value-bind (vertices hooked) (%leader-vertices host 0 points end left)
            (%add-leader-entity
             host vertices
             (lambda ()
               (%add-leader-text host text height (%v+ end (list (if left (- gap) gap) up 0.0d0))
                                 (if left 9 1) 1 width))
             :hooked hooked :left left :kind 0 :tall tall :width wide
             :offset (list 0.0d0 (- up) 0.0d0)))))))
    tokens))

(define-cador-command "LEADER" '%cmd-leader)
(define-cador-command "QLEADER" '%cmd-qleader)
