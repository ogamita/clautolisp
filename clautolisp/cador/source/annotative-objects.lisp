(in-package #:clautolisp.cador)

;;;; annotative-objects.lisp -- the annotation scales of objects, as BricsCAD V25 and V27 keep them
;;;; (probe-undo-annotative.lsp, probe-annotative-objects.lsp).
;;;;
;;;; An object with scales has, in its extension dictionary, AcDbContextDataManager, there ACDB_ANNOTATIONSCALES,
;;;; and there one context for each scale: what the object is at that scale, where that differs. The object shows the
;;;; context of the current scale (CANNOSCALE), or else the default one, and its own groups are those of what it shows.
;;;;
;;;; So a context and the groups of the entity are two views of one thing: %GROUPS-IN-CONTEXT gives the groups that
;;;; the entity would have at a scale, %CONTEXT-GROUPS the context of such groups. All that is done to an entity is
;;;; done to these groups, for each of its scales.

(defstruct (annotation-context (:conc-name context-))
  key object scale)                     ; *A1, its ENTITY-HANDLE, the handle of the SCALE

(defparameter *context-classes*
  '(("TEXT" . "ACDB_TEXTOBJECTCONTEXTDATA_CLASS") ("ATTDEF" . "ACDB_MTEXTATTRIBUTEOBJECTCONTEXTDATA_CLASS")
    ("MTEXT" . "ACDB_MTEXTOBJECTCONTEXTDATA_CLASS") ("INSERT" . "ACDB_BLKREFOBJECTCONTEXTDATA_CLASS")
    ("TOLERANCE" . "ACDB_FCFOBJECTCONTEXTDATA_CLASS") ("HATCH" . "ACDB_HATCHSCALECONTEXTDATA_CLASS")
    ("AcDbAlignedDimension" . "ACDB_ALDIMOBJECTCONTEXTDATA_CLASS")
    ("AcDbRotatedDimension" . "ACDB_ALDIMOBJECTCONTEXTDATA_CLASS")
    ("AcDbRadialDimension" . "ACDB_RADIMOBJECTCONTEXTDATA_CLASS"))
  "The type of the entity, or the class of the dimension, and the class of its contexts. The other dimensions, LEADER
and MULTILEADER were not measured.")

(defun %context-class (data)
  (let ((type (string-upcase (or (%data-type-string data) ""))))
    (cdr (assoc (if (string= type "DIMENSION") (%dimension-class data) type) *context-classes* :test #'equal))))

;;; --- The objects of the drawing ----------------------------------------------------------------------------------

(defun %dictionary-entry (host dictionary key)
  (and dictionary (%live-handle-p host dictionary)
       (cdr (assoc key (%dictionary-entries host dictionary) :test #'string-equal))))

(defun %data-extension-dictionary (host data)
  (let ((handle (loop for (pair next) on data when (equal pair '(102 . "{ACAD_XDICTIONARY")) return (cdr next))))
    (and handle (%live-handle-p host handle) handle)))

(defun %context-dictionary (host data)
  "The handle of ACDB_ANNOTATIONSCALES of the entity of the groups DATA, or NIL."
  (let ((dictionary (%data-extension-dictionary host data)))
    (and dictionary
         (%dictionary-entry host (%dictionary-entry host dictionary "AcDbContextDataManager")
                            "ACDB_ANNOTATIONSCALES"))))

(defun %context-number (key)
  "The 12 of *A12, or 0."
  (or (and (< 2 (length key)) (string-equal "*A" key :end2 2) (ignore-errors (parse-integer key :start 2))) 0))

(defun %annotation-contexts (host data)
  "The contexts of the entity of the groups DATA whose scale is there, by their number."
  (let ((dictionary (%context-dictionary host data)))
    (and dictionary (%live-handle-p host dictionary)
         (sort (loop for (key . handle) in (%dictionary-entries host dictionary)
                     for object = (safe-find-entity (cador-active-drawing host) handle)
                     for scale = (and object (%entity-group-value object 340))
                     when (and scale (%scale-name host scale))
                       collect (make-annotation-context :key key :object object :scale scale))
               #'< :key (lambda (context) (%context-number (context-key context)))))))

(defun %annotation-scale-names (host data)
  (mapcar (lambda (context) (%scale-name host (context-scale context))) (%annotation-contexts host data)))

(defun %current-annotation-scale (host)
  "The handle of the SCALE that CANNOSCALE names, or NIL."
  (cdr (assoc (%text-sysvar host "CANNOSCALE") (%annotation-scales host) :test #'equalp)))

(defun %scale-units (host scale)
  "The units of the drawing for one of the paper at the SCALE, a handle: 2 for 1:2."
  (let* ((object (and scale (safe-find-entity (cador-active-drawing host) scale)))
         (paper (and object (%entity-group-value object 140))) (drawing (and object (%entity-group-value object 141))))
    (if (and (realp paper) (realp drawing) (plusp paper) (plusp drawing)) (/ (%num drawing) (%num paper)) 1.0d0)))

(defun %default-context-p (context) (eql 1 (%entity-group-value (context-object context) 290)))

(defun %shown-context (contexts current)
  "The one of CONTEXTS that is shown while CURRENT is the current scale."
  (or (and current (find current contexts :key #'context-scale :test #'equalp))
      (find-if #'%default-context-p contexts)
      (first contexts)))

;;; --- The size of dimensions ---------------------------------------------------------------------------------------

(defvar *dimension-annotation-units* nil
  "The units of the scale at which a dimension is drawn, or NIL for the one that it shows.")

(defun %dimension-annotation-units (host data)
  "What the sizes of the dimension DATA are multiplied by for its annotation scale.
SPEC-UNCERTAIN: measured for dimensions that got their scales while 1:1 was the current one."
  (cond (*dimension-annotation-units*)
        ((and data (%data-extension-dictionary host data))
         (let ((contexts (%annotation-contexts host data)))
           (if contexts
               (%scale-units host (context-scale (%shown-context contexts (%current-annotation-scale host))))
               1.0d0)))
        (t 1.0d0)))

(defun %dimension-at-units (host data units)
  "The groups of the dimension DATA with the sizes for UNITS, drawn in its block."
  (let ((*dimension-annotation-units* units) (*dimension-data* data))
    (or (%redrawn-dimension host data (%dimension-class data)) data)))

;;; --- The two views ------------------------------------------------------------------------------------------------

(defun %text-direction-of (data)
  "The direction of the MTEXT DATA."
  (or (and (%group data 11) (%3d (%group data 11)))
      (%plane->world (%plane-axes (%3d (%group data 210 '(0 0 1))))
                     (%spatial (%direction (%num (%group data 50 0.0d0)))))))

(defun %pattern-lines (data)
  "The groups of the lines of the pattern of the HATCH DATA, after its 78."
  (let* ((lines (rest (member-if (lambda (pair) (and (consp pair) (eql 78 (car pair)))) data)))
         (end (member-if-not (lambda (pair) (and (consp pair) (member (car pair) '(53 43 44 45 46 79 49)))) lines)))
    (ldiff lines end)))

(defun %put-pattern-lines (data lines)
  (loop with skipping = nil
        for pair in data for code = (and (consp pair) (car pair))
        do (when (and skipping (not (member code '(53 43 44 45 46 79 49)))) (setf skipping nil))
        unless skipping
          append (if (eql code 78)
                     (progn (setf skipping t) (list* (cons 78 (count 53 lines :key #'car)) lines))
                     (list pair))))

(defun %scaled-pattern-lines (lines ratio)
  "The LINES of a pattern RATIO times larger, from the start of the first."
  (let ((x (%num (or (cdr (assoc 43 lines)) 0))) (y (%num (or (cdr (assoc 44 lines)) 0))))
    (flet ((from (start value) (+ start (* ratio (- (%num value) start)))))
      (loop for (code . value) in lines
            collect (cons code (case code
                                 (43 (from x value))
                                 (44 (from y value))
                                 ((45 46 49) (* ratio (%num value)))
                                 (t value)))))))

(defun %solid-pattern-lines (units)
  "The line that the context of a SOLID hatch has at UNITS."
  (let ((step (* units (/ (sqrt 2.0d0) 16))))
    (list (cons 53 (/ pi 4)) (cons 43 0.0d0) (cons 44 0.0d0) (cons 45 (- step)) (cons 46 step) (cons 79 0))))

(defun %context-groups (host data units)
  "The groups of the kind of the entity, those after the 340, of the context that shows DATA at UNITS."
  (let ((type (string-upcase (%data-type-string data))) (zero (list 0.0d0 0.0d0 0.0d0)))
    (labels ((at (code &optional (default zero)) (copy-list (%3d (%group data code default))))
             (number (code &optional (default 0.0d0)) (%num (%group data code default)))
             (text () (list (cons 70 (%group data 72 0)) (cons 50 (number 50)) (cons 10 (at 10)) (cons 11 (at 11)))))
      (cond
        ((string= type "TEXT") (text))
        ((string= type "ATTDEF") (append (text) (list (cons 290 0))))
        ((string= type "INSERT")
         (list (cons 50 (number 50)) (cons 10 (at 10))
               (cons 41 (number 41 1)) (cons 42 (number 42 1)) (cons 43 (number 43 1))))
        ((string= type "TOLERANCE") (list (cons 10 (at 10)) (cons 11 (at 11 '(1 0 0)))))
        ((string= type "MTEXT")
         (let ((size (%mtext-data-extents data)))
           (list (cons 70 (%group data 71 1)) (cons 10 (copy-list (%text-direction-of data))) (cons 11 (at 10))
                 (cons 40 (number 41)) (cons 41 (number 46))
                 (cons 42 (or (cdr (assoc 42 size)) (number 42))) (cons 43 (or (cdr (assoc 43 size)) (number 43)))
                 (cons 71 0))))
        ((string= type "HATCH")
         (let ((lines (or (copy-tree (%pattern-lines data)) (%solid-pattern-lines units))))
           (append (list (cons 100 "AcDbHatchObjectContextData") (cons 78 (count 53 lines :key #'car)))
                   lines
                   (list (cons 40 1.0d0) (cons 10 (list 1.0d0 0.0d0 0.0d0)) (cons 90 0)))))
        (t
         (let ((radial (string= "AcDbRadialDimension" (%dimension-class data))))
           (append (list (cons 100 "AcDbDimensionObjectContextData") (cons 2 (%group data 2)) (cons 293 0)
                         (cons 10 (at 11)) (cons 294 (if (logtest 128 (%group data 70 0)) 0 1)) (cons 140 (number 53))
                         (cons 298 0) (cons 291 0) (cons 70 0) (cons 292 0) (cons 71 0) (cons 280 0) (cons 295 0)
                         (cons 296 0) (cons 297 0)
                         (cons 100 (if radial "AcDbRadialDimensionObjectContextData"
                                       "AcDbAlignedDimensionObjectContextData"))
                         (cons 11 (at (if radial 15 10)))))))))))

(defun %groups-in-context (data context ratio)
  "The groups DATA of an entity as CONTEXT has it, RATIO times as large as DATA."
  (let* ((type (string-upcase (%data-type-string data)))
         (own (rest (member-if (lambda (pair) (and (consp pair) (eql 340 (car pair))))
                               (entity-handle-data (context-object context))))))
    (labels ((own (code) (copy-list-if (%group own code)))
             (copy-list-if (value) (if (consp value) (copy-list value) value))
             (put (data &rest pairs)
               (loop for (code value) on pairs by #'cddr
                     when value do (setf data (%put-group data code value)))
               data)
             (times (data &rest codes)
               (%map-groups (lambda (code value) (and (member code codes) (realp value) (* ratio (%num value)))) data)))
      (cond
        ((member type '("TEXT" "ATTDEF") :test #'string=)
         (put (times data 40) 50 (own 50) 10 (own 10) 11 (and (%group data 11) (own 11))))
        ((string= type "INSERT") (put data 50 (own 50) 10 (own 10) 41 (own 41) 42 (own 42) 43 (own 43)))
        ((string= type "TOLERANCE") (put data 10 (own 10) 11 (own 11)))
        ((string= type "MTEXT")
         (put (times data 40 42 43) 71 (own 70) 10 (own 11) 41 (own 40)
              46 (and (%group data 46) (own 41))
              11 (and (%group data 11) (own 10))))
        ((string= type "HATCH")           ; its 41 stays
         (if (%pattern-lines data)
             (%put-pattern-lines data (copy-tree (%pattern-lines own)))
             data))
        (t (put data 2 (own 2) 11 (own 10)
                (if (string= "AcDbRadialDimension" (%dimension-class data)) 15 10) (own 11)))))))

(defun %enlarged-groups (host data ratio units)
  "The groups DATA of an entity that is RATIO times as large, in its place, at UNITS. A dimension gets a new block."
  (let ((type (string-upcase (%data-type-string data))))
    (labels ((times (data &rest codes)
               (%map-groups (lambda (code value) (and (member code codes) (realp value) (* ratio (%num value)))) data)))
      (cond
        ((member type '("TEXT" "ATTDEF") :test #'string=)
         (let ((from (%group data 11)) (at (%3d (%group data 10))))
           (setf data (times data 40))
           (if (and from (not (and (eql 0 (%group data 72 0)) (eql 0 (%group data (if (string= type "TEXT") 73 74) 0)))))
               (%put-group data 10 (%v+ (%3d from) (%v* ratio (%v- at (%3d from)))))
               data)))
        ((string= type "INSERT")
         (let ((data (copy-list data)))
           (dolist (code '(41 42 43) data)
             (setf data (%put-group data code (* ratio (%num (%group data code 1))))))))
        ((string= type "TOLERANCE") data)
        ((string= type "MTEXT") (times data 40 41 42 43 46))
        ((string= type "HATCH")           ; its 41 stays
         (if (%pattern-lines data)
             (%put-pattern-lines data (%scaled-pattern-lines (%pattern-lines data) ratio))
             data))
        (t
         (let ((data (%put-group data 2 (%new-dimension-block host))))
           (when (string= "AcDbRadialDimension" (%dimension-class data))
             (let ((from (%3d (%group data 15))))
               (setf data (%put-group data 11 (%v+ from (%v* ratio (%v- (%3d (%group data 11)) from)))))))
           (%dimension-at-units host data units)))))))

;;; --- Contexts -----------------------------------------------------------------------------------------------------

(defun %put-context (host context data)
  "Have CONTEXT show the groups DATA."
  (let* ((object (context-object context)) (groups (entity-handle-data object))
         (from (member-if (lambda (pair) (and (consp pair) (eql 340 (car pair)))) groups)))
    (setf (entity-handle-data object)
          (append (ldiff groups from) (list (first from))
                  (%context-groups host data (%scale-units host (context-scale context)))))))

(defun %put-default-context (context default-p)
  (let ((object (context-object context)))
    (setf (entity-handle-data object) (%put-group (entity-handle-data object) 290 (if default-p 1 0)))))

(defun %context-dictionary-for (host entity)
  "The handle of ACDB_ANNOTATIONSCALES of ENTITY, made if there is none."
  (flet ((in (dictionary key)
           (or (%dictionary-entry host dictionary key)
               (progn (%add-dictionary-object host dictionary key
                                              (list (cons 0 "DICTIONARY") (cons 330 dictionary)
                                                    (cons 100 "AcDbDictionary") (cons 281 1)))
                      (%dictionary-entry host dictionary key)))))
    (in (in (%ensure-entity-dictionary host entity) "AcDbContextDataManager") "ACDB_ANNOTATIONSCALES")))

(defun %next-context-key (host dictionary)
  "The key after the last one."
  (format nil "*A~D" (1+ (reduce #'max (%dictionary-entries host dictionary)
                                 :key (lambda (entry) (%context-number (car entry))) :initial-value 0))))

(defun %add-context (host entity scale data default-p)
  "Give ENTITY a context for SCALE, a handle, that shows DATA."
  (let* ((dictionary (%context-dictionary-for host entity)) (key (%next-context-key host dictionary)))
    (%add-dictionary-object
     host dictionary key
     (append (list (cons 0 (%context-class data)) (cons 330 dictionary) (cons 100 "AcDbObjectContextData") (cons 70 4)
                   (cons 290 (if default-p 1 0)) (cons 100 "AcDbAnnotScaleObjectContextData") (cons 340 scale))
             (%context-groups host data (%scale-units host scale))))))

(defun %annotative-mark (scales-p)
  (list (cons 1000 "AnnotativeData") (cons 1002 "{") (cons 1070 1) (cons 1070 (if scales-p 1 0)) (cons 1002 "}")))

(defun %insert-p (entity) (eq :insert (entity-handle-kind entity)))

(defun %put-annotative-mark (host entity scales-p)
  "Say in the extended data of ENTITY that it is annotative, and whether it has scales. For an INSERT it is the block
that is annotative, and stays so."
  (if (%insert-p entity)
      (let* ((name (%com-string (%entity-group-value entity 2)))
             (record (and name (cador-find-table-record host :block-record name))))
        (when (and record scales-p (not (%application-xdata (symbol-table-record-data record) "AcadAnnotative")))
          (setf (symbol-table-record-data record)
                (%put-xdata host (symbol-table-record-data record) "AcadAnnotative" (%annotative-mark t)))))
      (setf (entity-handle-data entity)
            (%put-xdata host (entity-handle-data entity) "AcadAnnotative" (%annotative-mark scales-p)))))

;;; --- What the entity shows ----------------------------------------------------------------------------------------

(defun %show-context (host entity from to)
  "ENTITY showed the context FROM, or was as large as at the scale FROM, a handle; show the context TO."
  (let* ((from (if (annotation-context-p from) (context-scale from) from))
         (ratio (/ (%scale-units host (context-scale to)) (%scale-units host from)))
         (parts (and (/= 1 ratio) (%entity-parts host entity))))
    (setf (entity-handle-data entity) (%groups-in-context (entity-handle-data entity) to ratio))
    ;; SPEC-UNCERTAIN: the attributes of an INSERT were not measured
    (when parts
      (let ((motion (%scaling (%group (entity-handle-data entity) 10) ratio)))
        (dolist (part parts)
          (setf (entity-handle-data part) (%moved-groups host (entity-handle-data part) motion)))))
    (%note-entity-modified entity)))

(defun %keep-shown-context (host entity contexts current)
  "Have the context that ENTITY shows say what ENTITY is now: ENTMOD changes the entity only. That context."
  (let ((shown (%shown-context contexts current)))
    (when shown (%put-context host shown (entity-handle-data entity)))
    shown))

(defun %show-annotation-scale (host old new)
  "The current scale was OLD, a handle or NIL, and is NEW: the objects show their contexts of it."
  (unless (equalp old new)
    (let ((entities '()))
      (clautolisp.drawing:map-entities
       (lambda (entity)
         (when (and (not (entity-handle-deleted-p entity))
                    (%data-extension-dictionary host (entity-handle-data entity)))
           (push entity entities)))
       (cador-active-drawing host))
      (dolist (entity (nreverse entities))
        (let* ((contexts (and (%context-class (entity-handle-data entity))
                              (%annotation-contexts host (entity-handle-data entity))))
               (to (%shown-context contexts new)))
          (when (and contexts (not (eq to (%shown-context contexts old))))
            (%show-context host entity (%keep-shown-context host entity contexts old) to)))))))

(defun %note-current-scale (host old)
  "CANNOSCALE was set; OLD is the scale that was current."
  (let ((new (%current-annotation-scale host)))
    (host-set-derived-sysvar host "CANNOSCALEVALUE" (/ 1.0d0 (%scale-units host new)))
    (%show-annotation-scale host old new)))

;;; --- Moves and copies ---------------------------------------------------------------------------------------------

(defun %moved-contexts (host entity motion mirror-text)
  "Move the contexts of ENTITY, that is not moved yet. A function to call when it is."
  (let* ((data (entity-handle-data entity)) (contexts (and (%context-class data) (%annotation-contexts host data))))
    (when contexts
      (let* ((shown (%shown-context contexts (%current-annotation-scale host)))
             (units (%scale-units host (context-scale shown))))
        (dolist (context contexts)
          (unless (eq context shown)
            (let* ((own (%scale-units host (context-scale context))) (*dimension-annotation-units* own))
              (%put-context host context
                            (%moved-groups host (%groups-in-context data context (/ own units)) motion
                                           :mirror-text mirror-text)))))
        (lambda () (%put-context host shown (entity-handle-data entity)))))))

(defun %own-context-blocks (host dimension old)
  "The DIMENSION, a copy whose block was OLD and is its own now: a block of its own too for each of its contexts."
  (dolist (context (%annotation-contexts host (entity-handle-data dimension)))
    (let* ((object (context-object context)) (block (%entity-group-value object 2)))
      (setf (entity-handle-data object)
            (%put-group (entity-handle-data object) 2
                        (cond ((equalp block old) (%entity-group-value dimension 2))
                              ((and (stringp block) (cador-find-table-record host :block-record block))
                               (%copied-dimension-block host block))
                              (t block)))))))

;;; --- What programs ask --------------------------------------------------------------------------------------------

(defun %annotative-entity (host ename)
  "The entity ENAME when it can have scales here, or NIL."
  (let ((entity (%object-of-ename host ename)))
    (and (typep entity 'entity-handle) (%context-class (entity-handle-data entity)) entity)))

(defmethod clautolisp.autolisp-host:host-annotate-object ((host cador) ename names)
  (let* ((entity (%annotative-entity host ename)) (scales (%annotation-scales host))
         (current (%current-annotation-scale host))
         (given (loop for name in names
                      for scale = (cdr (assoc name scales :test #'string-equal)) when scale collect scale)))
    (when (and entity (or given (null names)))
      (let* ((contexts (%annotation-contexts host (entity-handle-data entity)))
             (shown (if contexts (%keep-shown-context host entity contexts current)))
             (from (if shown (context-scale shown) current))
             ;; an INSERT gets the scales given only
             (wanted (if (or (null names) (and (null contexts) (not (%insert-p entity)))) (cons current given) given)))
        (dolist (scale (remove-duplicates (remove nil wanted) :test #'equalp :from-end t))
          (unless (find scale contexts :key #'context-scale :test #'equalp)
            (let* ((data (entity-handle-data entity)) (units (%scale-units host scale))
                   (ratio (/ units (%scale-units host from))))
              (%add-context host entity scale
                            (if (equalp scale from) data (%enlarged-groups host data ratio units))
                            (null contexts))
              (setf contexts (%annotation-contexts host (entity-handle-data entity))))))
        (when contexts
          (%put-annotative-mark host entity t)
          (let ((to (%shown-context contexts current)))
            (unless (equalp from (context-scale to)) (%show-context host entity from to)))
          (%note-entity-modified entity)))
      t)))

(defmethod clautolisp.autolisp-host:host-deannotate-object ((host cador) ename names)
  (let* ((entity (%annotative-entity host ename)) (scales (%annotation-scales host))
         (current (%current-annotation-scale host))
         (contexts (and entity (%annotation-contexts host (entity-handle-data entity)))))
    (when contexts
      (let* ((shown (%keep-shown-context host entity contexts current))
             (gone (if (eq names :all)
                       contexts
                       (loop for name in (or names (list (%text-sysvar host "CANNOSCALE")))
                             for scale = (cdr (assoc name scales :test #'equalp))
                             for context = (and scale (find scale contexts :key #'context-scale :test #'equalp))
                             when context collect context)))
             (left (set-difference contexts gone)))
        (dolist (context gone) (%erase-dictionary-object host (entity-handle-id (context-object context))))
        (when gone
          (setf left (sort left #'< :key (lambda (context) (%context-number (context-key context)))))
          (when (and left (notany #'%default-context-p left)) (%put-default-context (first left) t))
          (when (null left) (%put-annotative-mark host entity nil))
          (let ((to (%shown-context left current)))
            (when (and to (not (eq to shown))) (%show-context host entity shown to)))
          (%note-entity-modified entity)))
      t)))

(defmethod clautolisp.autolisp-host:host-reset-annotations ((host cador) ename)
  (let ((entity (%annotative-entity host ename)))
    (when (and entity (not (%insert-p entity)))
      (clautolisp.autolisp-host:host-deannotate-object host ename :all))
    t))
