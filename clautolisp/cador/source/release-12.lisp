(in-package #:clautolisp.cador)

;;;; release-12.lisp -- what a drawing shows, with the types of entities that release 12 has: for its DXF files.
;;;;
;;;; Measured on AutoCAD 2022 and BricsCAD V27 (probe-release-12, 2026-12-26): a light polyline becomes an old one, a curve a
;;;; polyline of 128 segments, a construction line a line across the drawing, and what is made of several entities an INSERT
;;;; of an unnamed block with them. SPEC-UNCERTAIN: where the two differ -- BricsCAD writes flat polylines of 32 segments,
;;;; and puts these inserts on the layer of the entity, AutoCAD on 0 -- it is done in one way, that of the finer curves and
;;;; of the entity's layer, in every dialect.

(defparameter *release-12-curve-segments* 128 "The segments of the polyline that a curve becomes, as in AutoCAD.")

(defvar *release-12-followers* nil "Handle of a polyline -> those of its new vertices, in their order, in the copy.")

(defvar *release-12-box* nil "The lowest and the highest corner of what the drawing shows.")

(defvar *release-12-block-number* 0 "That of the last unnamed block made, whatever its first letter.")

(defun %release-12-block (host prefix)
  "The name of a new, empty, unnamed block of the copy."
  (let* ((name (loop for name = (format nil "~A~D" prefix (incf *release-12-block-number*))
                     unless (cador-find-table-record host :block-record name) return name))
         (groups (list (cons 0 "BLOCK") (cons 2 name) (cons 70 1) (cons 10 (list 0.0d0 0.0d0 0.0d0)))))
    (clautolisp.drawing:add-table-record (cador-active-drawing host)
                                         (make-symbol-table-record :kind :block-record :name name :data groups))
    (clautolisp.drawing:add-block (cador-active-drawing host) name (copy-tree groups))
    name))

(defun %release-12-become (entity groups)
  "ENTITY, of the copy, gets GROUPS and their type; it keeps its handle and its block."
  (setf (entity-handle-kind entity) (intern (string-upcase (cdr (assoc 0 groups))) "KEYWORD")
        (entity-handle-data entity) (list* (cons 5 (entity-handle-id entity)) (%drop-groups groups 5 330))))

(defun %release-12-look (entity)
  "The groups of the layer and of the look of ENTITY."
  (loop for code in '(8 6 62) for value = (%entity-group-value entity code) when value collect (cons code value)))

(defun %become-polyline (host entity groups vertices)
  "ENTITY becomes a POLYLINE with GROUPS and VERTICES, a list of groups for each."
  (let ((look (%release-12-look entity)))
    (flet ((follower (type groups)
             (entity-handle-id
              (clautolisp.drawing:add-entity (cador-active-drawing host)
                                             (append (list (cons 0 type)) look groups (list (cons 330 (entity-handle-id entity))))
                                             :block (entity-handle-block entity)))))
      (%release-12-become entity (append (list (cons 0 "POLYLINE")) look (list (cons 66 1)) groups))
      (setf (gethash (entity-handle-id entity) *release-12-followers*)
            (append (mapcar (lambda (groups) (follower "VERTEX" groups)) vertices) (list (follower "SEQEND" '())))))))

(defun %old-polyline (host entity)
  "The light polyline ENTITY becomes an old one."
  (let* ((data (entity-handle-data entity)) (elevation (%num (%group data 38 0.0d0))) (width (%group data 43))
         (vertices '()))
    (dolist (pair data)
      (when (consp pair)
        (case (car pair)
          (10 (push (list (cons 10 (list (%num (second pair)) (%num (third pair)) elevation))) vertices))
          ((40 41 42) (when vertices (push (cons (car pair) (%num (cdr pair))) (first vertices)))))))
    (%become-polyline
     host entity
     (append (list (cons 10 (list 0.0d0 0.0d0 elevation)))
             (loop for code in '(39 210) for value = (%group data code) when value collect (cons code value))
             (list (cons 70 (logand 129 (%group data 70 0))))
             (and (realp width) (/= 0 width) (list (cons 40 (%num width)) (cons 41 (%num width)))))
     (loop for vertex in (nreverse vertices)
           collect (loop for (code . value) in (reverse vertex)
                         when (or (consp value) (/= 0 value)) collect (cons code value))))))

(defun %curve-to-segments (host entity)
  "The curve ENTITY becomes a polyline in space. False without a curve."
  (let ((curve (ignore-errors (%curve-of host entity))))
    (when curve
      (let* ((start (clautolisp.autolisp-host:curve-start-param curve)) (end (clautolisp.autolisp-host:curve-end-param curve))
             (points (loop for i from 0 to *release-12-curve-segments*
                           collect (%3d (clautolisp.autolisp-host:curve-point-at-param
                                         curve (+ start (* (/ i *release-12-curve-segments*) (- end start))))))))
        (%become-polyline host entity (list (cons 10 (list 0.0d0 0.0d0 0.0d0)) (cons 70 8))
                          (loop for point in points collect (list (cons 10 (mapcar #'%num point)) (cons 70 32))))
        t))))

(defun %line-across (entity rayp)
  "The XLINE, or the RAY, ENTITY becomes a line across what the drawing shows; far from it, one as long beside it."
  (let* ((data (entity-handle-data entity)) (base (%3d (%group data 10 '(0 0 0)))) (way (%vunit (%3d (%group data 11 '(1 0 0)))))
         (low (first *release-12-box*)) (high (second *release-12-box*)) (from nil) (to nil))
    ;; where it is between each two planes of the box
    (loop for at in base for step in way for least in low for most in high
          unless (< (abs step) 1d-12)
            do (let* ((a (/ (- least at) step)) (b (/ (- most at) step)) (near (min a b)) (far (max a b)))
                 (setf from (if from (max from near) near) to (if to (min to far) far))))
    (when rayp (setf from (max 0 from)))
    (unless (< from to)
      (let ((middle (%dot-product (%v- (%v* 1/2 (%v+ low high)) base) way)) (half (* 1/2 (max 1 (%vlen (%v- high low))))))
        (setf from (- middle half) to (+ middle half))
        (when rayp (setf from (max 0 from) to (max to (+ from half))))))
    (flet ((at (distance) (mapcar #'%num (%v+ base (%v* distance way)))))
      (%release-12-become entity (append (list (cons 0 "LINE")) (%release-12-look entity) (list (cons 10 (at from)) (cons 11 (at to))))))))

(defun %become-insert (entity block &optional (at '(0.0d0 0.0d0 0.0d0)) (more '()))
  (%release-12-become entity (append (list (cons 0 "INSERT")) (%release-12-look entity) (list (cons 2 block) (cons 10 (mapcar #'%num at))) more
                          (remove-if-not (lambda (pair) (and (consp pair) (eql -3 (car pair)))) (entity-handle-data entity)))))

(defun %become-parts (host entity prefix parts)
  "ENTITY becomes its only part, or the insert of a new block with them. False without PARTS."
  (when parts
    (let* ((look (%release-12-look entity)) (block (and (rest parts) (%release-12-block host prefix)))
           (parts (loop for part in parts
                        ;; the fonts of release 12 have no other sign for a diameter
                        for text = (assoc 1 part)
                        when (and text (stringp (cdr text)))
                          do (setf part (substitute (cons 1 (substitute (code-char 216) (code-char 8709) (cdr text))) text part :test #'eq))
                        collect (cons (first part)
                                      (append (remove-if (lambda (pair) (assoc (car pair) (rest part))) look)
                                              (remove '(100 . "AcDbEntity") (rest part) :test #'equal))))))
      (cond (block (%become-insert entity block)
                   (dolist (part parts)
                     (%to-release-12 host (clautolisp.drawing:add-entity (cador-active-drawing host) part :block block))))
            (t (%release-12-become entity (first parts))
               (%to-release-12 host entity)))
      t)))

(defun %blank-text-p (part)
  "Whether PART is a TEXT of blanks: a run of them with a width of its own."
  (let ((text (cdr (assoc 1 part))))
    (and (stringp text) (every (lambda (char) (member char (list #\Space #\Tab (code-char 160)))) text))))

(defun %text-without-codes (host entity)
  "The part of an MTEXT whose codes are not known: its text, as it is."
  (declare (ignore host))
  (let ((data (entity-handle-data entity)))
    (list (list (cons 0 "TEXT") (cons 10 (%3d (%group data 10 '(0 0 0)))) (cons 40 (%num (%group data 40 1.0d0)))
                (cons 1 (format nil "~{~A~}" (mapcar #'%com-string (append (%entity-groups entity 3) (%entity-groups entity 1)))))
                (cons 50 (%num (%group data 50 0.0d0))) (cons 7 (or (%com-string (%group data 7)) "Standard"))))))

(defun %to-release-12 (host entity)
  "Give ENTITY, of the copy, a type of release 12. One that has none, as a solid or an image, stays, and is not written."
  (let ((data (entity-handle-data entity)))
    (case (entity-handle-kind entity)
      (:lwpolyline (%old-polyline host entity))
      ((:ellipse :spline :helix) (%curve-to-segments host entity))
      (:xline (%line-across entity nil))
      (:ray (%line-across entity t))
      (:mtext (%become-parts host entity "*U"
                             (remove-if #'%blank-text-p
                                        (handler-case (%mtext-parts host entity)
                                          (unknown-mtext-code () (%text-without-codes host entity))))))
      (:leader (%become-parts host entity "*U" (%leader-parts host data)))
      (:mline (%become-parts host entity "*U" (%mline-parts-lines host data)))
      (:hatch (if (eql 1 (%group data 70))
                  ;; the triangles of a solid one
                  (%become-parts host entity "*U" (let ((*hatch-chords* 64)) (%hatch-parts data)))
                  (%become-parts host entity "*X" (%hatch-parts data))))
      ;; AutoCAD leaves it out
      (:tolerance (when (%bricscad-p) (%become-parts host entity "*X" (funcall '%tolerance-parts host data))))
      (:region (%become-parts host entity "*U" (%region-parts host data)))
      (:multileader (%become-parts host entity "*U" (%multileader-parts host data)))
      ;; their block has what they show
      ((:arc_dimension :large_radial_dimension)
       (let ((block (%com-string (%group data 2)))) (when block (%become-insert entity block))))
      (:acad_table
       (let ((block (%com-string (%group data 2))) (way (%3d (%group data 11 '(1 0 0)))) (normal (%group data 210)))
         (when block
           (%become-insert entity block (%3d (%group data 10 '(0 0 0)))
                           (append (let ((axes (%plane-axes (%3d (or normal '(0 0 1))))))
                                     (list (cons 50 (atan (%dot-product way (second axes)) (%dot-product way (first axes))))))
                                   (and normal (list (cons 210 (copy-list normal))))))))))))

(defun %release-12-drawing (drawing)
  "A copy of DRAWING with the types of entities of release 12."
  (let ((host (clautolisp.autolisp-runtime:current-evaluation-host)))
    (if (not (typep host 'cador))
        drawing
        (let ((copy (clautolisp.drawing:copy-drawing drawing)) (*release-12-followers* (make-hash-table :test #'equal))
              (clautolisp.drawing:*handle-source* nil) (*release-12-block-number* 0))
          (%call-in-drawing
           host copy
           (lambda ()
             (let ((*release-12-box* (multiple-value-bind (low high) (%drawing-extents host)
                                       (cond ((< (first high) (first low))
                                              (list (list 0.0d0 0.0d0 0.0d0) (list 1.0d0 1.0d0 0.0d0)))
                                             (t (loop for (name corner) in (list (list "EXTMIN" low) (list "EXTMAX" high))
                                                      do (setf (sysvar-cell-value (clautolisp.drawing:ensure-drawing-variable
                                                                                   copy name :kind :point))
                                                               corner))
                                                (list low high)))))
                   (entities '()))
               (clautolisp.drawing:map-entities (lambda (entity) (push entity entities)) copy)
               (dolist (entity (nreverse entities)) (%to-release-12 host entity)))))
          ;; the vertices of a new polyline follow it; the newest is the first of the order
          (let ((followers (make-hash-table :test #'equal)))
            (maphash (lambda (key handles) (declare (ignore key)) (dolist (handle handles) (setf (gethash handle followers) t)))
                     *release-12-followers*)
            (setf (drawing-creation-order copy)
                  (loop for handle in (drawing-creation-order copy)
                        unless (gethash handle followers)
                          append (append (reverse (gethash handle *release-12-followers*)) (list handle)))))
          copy))))

(setf clautolisp.drawing:*release-12-drawing* '%release-12-drawing)
