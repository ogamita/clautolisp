(in-package #:clautolisp.cador)

;;;; ENTMAKE of dimensions, leaders, tolerances and multilines: the groups the products need, those
;;;; they fill in, the order they write them in, and the picture of a dimension, which they draw
;;;; from its points whatever the data say. Measured 2026-12-24 in AutoCAD 2022, BricsCAD V25.2 and
;;;; V27.1 (probes/sunset/probe-entmake-annotation.lsp and -2.lsp).

(defun %given-or (data code default)
  "The group CODE of DATA as a pair, or that of the value DEFAULT."
  (let ((value (%group data code)))
    (cons code (cond ((null value) (if (consp default) (copy-list default) default))
                     ((consp default) (%3d value))
                     ((floatp default) (%num value))
                     (t value)))))

(defparameter *origin* '(0.0d0 0.0d0 0.0d0))

(defun %split-common-groups (data)
  "(values HEAD OWN XDATA): HEAD the type, the marker AcDbEntity and the common groups, OWN those of
the class, without its markers."
  (loop for pair in data
        for code = (and (consp pair) (car pair))
        if (xdata-cell-p pair) collect pair into xdata
        else if (eql code 0) collect pair into type
        else if (or (member code '(5 102 330 360)) (member code +entity-common-groups+))
               collect pair into common
        else unless (eql code 100) collect pair into own
        finally (return (values (append type (list (cons 100 "AcDbEntity")) common) own xdata))))

(defun %entmade-style-name (host data)
  "The name of the dimension style of DATA, as its record writes it."
  (let* ((given (%com-string (%group data 3)))
         (record (and given (cador-find-table-record host :dimstyle given))))
    (cond (record (symbol-table-record-name record))
          (t (%current-dimstyle-name host)))))

;;; --- Dimensions --------------------------------------------------------------------------

(defun %without-a-measure (data)
  "The dimension DATA, whose points make none."
  (let ((data (%put-group data 42 (if (%bricscad-p) 0.0d0 -1.0d0))))
    (%put-group data 11 (copy-list (if (%bricscad-p) *origin* (%group data 16 *origin*))))))

(defun %laid-out-dimension (host data class)
  "The dimension DATA, which has all its groups, with the block that shows it."
  (let* ((axes (%own-axes data))
         (points '(10 13 14 15 16))
         ;; laid out in its own plane
         (flat (if axes
                   (%map-groups (lambda (code value)
                                  (and (member code points) (%tidy (%world->plane axes value))))
                                data)
                   data))
         (*dimension-data* flat)
         (fresh (handler-case (%fresh-dimension host flat class)
                  (clautolisp.autolisp-runtime:autolisp-runtime-error () nil))))
    (cond
      ((null fresh)
       (%put-group (%without-a-measure data) 2 (or (%group data 2) (%new-dimension-block host))))
      (t
       (dolist (code (append
                      (if (member class *linear-dimensions* :test #'string=) '(10 11 42) '(11 42))
                      ;; the products write where they put the point that places the line
                      (cdr (assoc class '(("AcDb2LineAngularDimension" 16)
                                          ("AcDb3PointAngularDimension" 10))
                                  :test #'string=))
                      '(2)))
         (let ((value (%group fresh code)) (given (%group data code)))
           ;; the point of the text keeps its height
           (when (and (= code 11) (consp value) (consp given) (realp (third given)) (/= 0 (third given)))
             (setf value (list (first value) (second value) (third given))))
           (setf data (%put-group data code
                                  (if (and axes (member code points))
                                      (%tidy (%plane->world axes value))
                                      value)))))
       (when axes
         (let ((motion (make-motion :linear (apply #'mapcar #'list axes))))
           (dolist (part (%dimension-block-entities host (%group data 2)))
             (setf (entity-handle-data part)
                   (%moved-groups host (entity-handle-data part) motion :mirror-text nil)))))
       (%put-group data 70 (logior 32 (%group data 70) (logand 128 (%group fresh 70 0))))))))

(defun %own-block-name (host data)
  "The block DATA names, when it is there: the products draw the dimension in it."
  (let ((name (%com-string (%group data 2))))
    (and name (cador-find-table-record host :block-record name) name)))

(defun %missing-record (host data)
  "What an ENTMAKE of the DIMENSION DATA names that is not there, in words, or NIL."
  (let ((block (%com-string (%group data 2))) (style (%com-string (%group data 3))))
    (cond ((and block (null (%own-block-name host data)))
           "for a DIMENSION a block that is not there")
          ((and style (null (cador-find-table-record host :dimstyle style)))
           "for a DIMENSION a dimension style that is not there"))))

(defun %entmade-dimension (host data)
  "The groups DATA of an ENTMAKE of a DIMENSION, all of them, and its block; NIL when the product
makes none."
  (let ((missing (%missing-record host data)))
    (when missing
      (clautolisp.autolisp-runtime:report-vendor-divergence
       "entity-group" nil missing "nil, nothing made" "a new block, the current style")
      (unless (%bricscad-p) (return-from %entmade-dimension nil))))
  (multiple-value-bind (head own xdata) (%split-common-groups data)
    (let* ((markers (clautolisp.drawing:dimension-class-markers (%group data 70)))
           (class (car (last markers)))
           (origin *origin*)
           (body (append
                  (list (cons 280 0) (cons 2 (%own-block-name host own)))
                  (loop for (code . default)
                          in `((10 ,@origin) (11 ,@origin) (12 ,@origin) (70 . 0) (1 . "") (71 . 5)
                               (72 . 1) (41 . 1.0d0) (42 . 0.0d0) (73 . 0) (74 . 0) (75 . 0)
                               (52 . 0.0d0) (53 . 0.0d0) (54 . 0.0d0) (51 . 0.0d0)
                               (210 0.0d0 0.0d0 1.0d0))
                        collect (%given-or own code default))
                  (list (cons 3 (%entmade-style-name host own)) (cons 100 (first markers)))
                  (loop for code in '(13 14 15 16) collect (%given-or own code origin))
                  (let ((groups (list (%given-or own 40 0.0d0) (%given-or own 50 0.0d0))))
                    (if (and (%bricscad-p) (string= class "AcDbDiametricDimension"))
                        (reverse groups)
                        groups))
                  (when (rest markers) (list (cons 100 (second markers))))))
           (data (%laid-out-dimension
                  host (append head (list (cons 100 "AcDbDimension")) body xdata) class)))
      ;; the length of the leader has been used
      (%put-group data 40 0.0d0))))

(defun %entmodded-dimension (host entity data)
  "The groups DATA that ENTMOD gives the dimension ENTITY, drawn again when more than its common
groups changed; NIL when it names a dimension style that is not there."
  (let* ((old (entity-handle-data entity))
         (own (nth-value 1 (%split-common-groups data)))
         (style (%com-string (%group own 3)))
         (given-xdata (find-if #'xdata-cell-p data)))
    (cond ((and style (null (cador-find-table-record host :dimstyle style))
                (not (equalp style (%com-string (%group old 3)))))
           nil)
          ((and (equalp own (nth-value 1 (%split-common-groups old))) (null given-xdata)) data)
          ((null (%own-block-name host own)) data)
          (t (let ((new (%entmade-dimension
                         host (if given-xdata
                                  data
                                  (append data (remove-if-not #'xdata-cell-p old))))))
               (if given-xdata new (remove-if #'xdata-cell-p new)))))))

;;; --- Leaders, tolerances, multilines ---------------------------------------------------------

(defun %direction-group (own code default)
  "The group CODE of OWN, a direction, which AutoCAD makes one unit long."
  (destructuring-bind (code . vector) (%given-or own code default)
    (cons code (if (or (%bricscad-p) (< (%vlen vector) 1d-12)) vector (%tidy (%vunit vector))))))

(defun %leader-note (host data)
  "The text the leader DATA points to, or NIL."
  (let* ((handle (%com-string (%group data 340)))
         (note (and handle (safe-find-entity (cador-active-drawing host) handle))))
    (and note (eq :mtext (entity-handle-kind note)) note)))

(defun %entmade-leader (host data)
  "The horizontal piece at the end of the line (75) is there when the leader has a text."
  (multiple-value-bind (head own xdata) (%split-common-groups data)
    (let* ((note (%leader-note host own))
           ;; without its text, the leader loses the corner before its last point
           (points (%leader-points own))
           (data
             (append head (list (cons 100 "AcDbLeader") (cons 3 (%entmade-style-name host own)))
                     (loop for (code . default) in '((71 . 1) (72 . 0) (73 . 3) (74 . 1))
                           collect (%given-or own code default))
                     (list (cons 75 0) (%given-or own 40 0.0d0) (%given-or own 41 0.0d0)
                           (cons 76 (length points)))
                     (loop for point in points collect (cons 10 (%3d point)))
                     (cond ((%data-has-code-p own 340) (list (cons 340 (%group own 340))))
                           ((not (%bricscad-p)) (list (cons 340 "0"))))
                     (loop for (code . default) in '((211 1.0d0 0.0d0 0.0d0) (210 0.0d0 0.0d0 1.0d0)
                                                     (212 0.0d0 0.0d0 0.0d0) (213 0.0d0 0.0d0 0.0d0))
                           collect (%direction-group own code default))
                     xdata)))
      (when note (setf data (%leader-again host data)))
      ;; AutoCAD measures the text
      (unless (%bricscad-p)
        (multiple-value-bind (width height)
            (and note (%mtext-extents (%entity-group-value note 1)
                                      (%num (%entity-group-value note 40))))
          (setf data (%put-groups data 40 (or height 0.0d0) 41 (or width 0.0d0)))))
      data)))

;;; A leader whose note is erased (probe-object-snaps.lsp): it loses the note, its kind (73 becomes 3) and the horizontal
;;; piece; after ENTDEL AutoCAD keeps all but the size of the note. The note brings it back when it comes back.

(defvar *leaders-in* '(nil) "(ORDER LEADER ...): the leaders in the last creation order that was looked through.")

(defun %leaders-in (drawing)
  "The leaders of DRAWING, erased ones too."
  (let ((order (clautolisp.drawing:drawing-creation-order drawing)))
    (rest (if (eq order (first *leaders-in*))
              *leaders-in*
              (setf *leaders-in*
                    (cons order (loop for handle in order
                                      for entity = (clautolisp.drawing:find-entity drawing handle :include-deleted t)
                                      when (and entity (eq :leader (entity-handle-kind entity))) collect entity)))))))

(defun %leaders-of-note (host note erased &optional entdel)
  "NOTE is about to be ERASED, or is back: its leaders lose it, or have it again."
  (when (member (entity-handle-kind note) '(:mtext :tolerance :insert))
    (let ((id (entity-handle-id note)) (drawing (cador-active-drawing host)))
      (if erased
          (loop for leader in (%leaders-in drawing)
                when (and (not (entity-handle-deleted-p leader))
                          (equalp id (%com-string (%group (entity-handle-data leader) 340))))
                  do (%free-leader host leader id entdel))
          (loop for row in (copy-list (cador-freed-leaders host))
                for (leader note-id before after) = row
                when (equalp id note-id)
                  do (setf (cador-freed-leaders host) (remove row (cador-freed-leaders host) :test #'eq))
                     (when (and (eq after (entity-handle-data leader)) (not (entity-handle-deleted-p leader)))
                       (setf (entity-handle-data leader) before)
                       (%note-entity-modified leader)))))))

(defun %free-leader (host leader id entdel)
  (let* ((before (entity-handle-data leader)) (points (%leader-points before))
         (after (cond
                  ((and entdel (not (%bricscad-p))) (%put-groups before 40 0.0d0 41 0.0d0))
                  (t (let ((data (%put-groups (%put-leader-points before points nil) 73 3)))
                       (if (%bricscad-p)
                           (%drop-groups data 340)
                           (%put-groups data 40 0.0d0 41 0.0d0 340 "0")))))))
    (when entdel
      (clautolisp.autolisp-runtime:report-vendor-divergence
       "entity-group" "ENTDEL" "the note of a leader" "the leader keeps its groups 73, 75 and 340" "the leader loses its note"))
    (setf (entity-handle-data leader) after)
    (push (list leader id before after) (cador-freed-leaders host))
    (%note-entity-modified leader)))

(defun %entmade-tolerance (host data)
  (multiple-value-bind (head own xdata) (%split-common-groups data)
    (let ((given (%com-string (%group own 3))))
      (append head
              (list (cons 100 "AcDbFcf")
                    ;; BricsCAD: no name for a style that is not there
                    (cons 3 (if (and given (%bricscad-p)
                                     (null (cador-find-table-record host :dimstyle given)))
                                ""
                                (%entmade-style-name host own))))
              (loop for (code . default) in '((10 0.0d0 0.0d0 0.0d0) (1 . "") (210 0.0d0 0.0d0 1.0d0))
                    collect (%given-or own code default))
              (list (%direction-group own 11 '(1.0d0 0.0d0 0.0d0)))
              xdata))))

(defun %entmade-multiline (host data)
  "BricsCAD counts the points, and finds the directions when they are not given; AutoCAD takes
everything as given."
  (multiple-value-bind (head own xdata) (%split-common-groups data)
    (let* ((from (member 11 own :key #'car))
           (vertices (remove 210 from :key #'car))
           (points (%group-points own 11))
           (bricscad (%bricscad-p))
           (head
             (append
              head (list (cons 100 "AcDbMline"))
              (remove-if-not (lambda (pair) (member (car pair) '(2 340))) own)
              (loop for (code . default)
                      in `((40 . ,(if bricscad (%num (%sysvar-value host "CMLSCALE" 1.0d0)) 1.0d0))
                           (70 . 0) (71 . ,(if bricscad 1 0)) (72 . 0) (73 . 0) (10 ,@*origin*)
                           (210 ,@(if bricscad '(0.0d0 0.0d0 1.0d0) *origin*)))
                    collect (%given-or own code default)))))
      (append
       (cond (bricscad
              (if (= (length points) (count 12 vertices :key #'car) (count 13 vertices :key #'car))
                  (append (%put-group head 72 (length points)) vertices)
                  (%put-mline host (append head (list (cons 11 (first points)))) points)))
             ((eql 0 (%group head 72)) (%put-group head 73 0))
             ;; without the number of the lines, their distances are not read
             ((eql 0 (%group head 73))
              (append head (remove-if (lambda (pair) (member (car pair) '(74 41 75))) vertices)))
             (t (append head vertices)))
       xdata))))

(defun %entmade-half-line (data marker)
  "A RAY or an XLINE: from the origin, along z, when the data do not say."
  (multiple-value-bind (head own xdata) (%split-common-groups data)
    (append head (list (cons 100 marker)
                       (%given-or own 10 '(0.0d0 0.0d0 0.0d0)) (%direction-group own 11 '(0.0d0 0.0d0 1.0d0)))
            xdata)))

(defun %with-annotation-groups (host data)
  "The groups DATA of an ENTMAKE, those of the kinds above as the product
writes them."
  (let ((type (%data-type-string data)))
    (cond ((equalp type "DIMENSION") (%entmade-dimension host data))
          ((equalp type "LEADER") (%entmade-leader host data))
          ((equalp type "TOLERANCE") (%entmade-tolerance host data))
          ((equalp type "MLINE") (%entmade-multiline host data))
          ((equalp type "RAY") (%entmade-half-line data "AcDbRay"))
          ((equalp type "XLINE") (%entmade-half-line data "AcDbXline"))
          ((equalp type "HATCH") (%entmade-hatch host data))
          ((equalp type "ACAD_TABLE") (funcall '%entmade-table host data))
          (t (%with-object-groups host data)))))
