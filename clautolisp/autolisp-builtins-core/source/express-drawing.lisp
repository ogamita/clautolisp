(in-package #:clautolisp.autolisp-builtins-core)

;;;; The functions of the Express Tools (ACET-...) on the objects of the drawing: selection sets, tables, dictionaries,
;;;; properties, attributes, extended data, polylines, places. They do what BricsCAD V26 (macOS) does, measured 2026-12-25:
;;;; probes/sunset/probe-express-drawing.lsp and -2.lsp.

(defun %express-group (code data) (cdr (assoc code data)))

(defun %express-kind (data)
  (let ((kind (%express-group 0 data))) (if (typep kind 'autolisp-string) (autolisp-string-value kind) "")))

(defun %express-data (object operator)
  "The groups of OBJECT, an entity name or the list itself."
  (if (typep object 'autolisp-ename) (builtin-entget object) (require-proper-list object operator)))

(defun %express-members (set operator)
  (when set (loop for i from 0 below (builtin-sslength (require-pickset set operator)) collect (builtin-ssname set i))))

(defun %express-set (enames)
  (let ((set (builtin-ssadd))) (dolist (ename enames set) (setf set (builtin-ssadd ename set)))))

(defun %express-set-or-nil (enames) (and enames (%express-set enames)))

(defun %express-sysvar (name) (builtin-getvar (make-autolisp-string name)))

(defun %express-command (name &rest answers)
  (apply #'builtin-command-function (make-autolisp-string name)
         (mapcar (lambda (answer) (if (stringp answer) (make-autolisp-string answer) answer)) answers)))

(defun %express-void () (builtin-princ))

(defun %express-nothing ()
  "What a function gives that has nothing to give: nil on AutoCAD, no value on BricsCAD."
  (if (%bricscad-product-p) (%express-void) nil))

(defun %express-normal (data) (or (%express-group 210 data) (list 0d0 0d0 1d0)))

(defun %express-matches-p (data filter)
  "Whether DATA has a group for each of FILTER: a string is a pattern, without its case."
  (every (lambda (wanted)
           (some (lambda (group)
                   (and (consp group) (eql (car group) (car wanted))
                        (if (and (typep (cdr wanted) 'autolisp-string) (typep (cdr group) 'autolisp-string))
                            (wcmatch-pattern-p (string-upcase (autolisp-string-value (cdr group)))
                                               (string-upcase (autolisp-string-value (cdr wanted))))
                            (%express-equal-p (cdr group) (cdr wanted)))))
                 data))
         filter))

;;; Tables and dictionaries

(defun %express-records (table)
  (loop for record = (builtin-tblnext table (autolisp-true)) then (builtin-tblnext table) while record collect record))

(defun %express-layer (name operator)
  (or (builtin-tblsearch (make-autolisp-string "LAYER") name)
      (signal-builtin-argument-error :invalid-string-argument operator "~A: there is no layer ~S." operator name)))

(defun %express-dictionary (object operator)
  "The dictionary OBJECT: its entity name, or its name in the dictionary of the drawing; nil when there is none."
  (if (typep object 'autolisp-ename)
      object
      (%express-group -1 (builtin-dictsearch (builtin-namedobjdict) (require-string object operator)))))

(defun %express-entries (dictionary)
  "(NAME . ENAME) for each entry."
  (loop with name = nil
        for (code . value) in (builtin-entget dictionary)
        when (eql code 3) do (setf name value)
        when (and name (member code '(350 360))) collect (cons name value) and do (setf name nil)))

;;; Vertices

(defun %express-vertices (data)
  "The corners of the polyline DATA in its own coordinates, their bulges, and whether it is closed."
  (if (string= "LWPOLYLINE" (%express-kind data))
      (let ((z (or (%express-group 38 data) 0d0)) (points '()) (bulges '()))
        (loop for (code . value) in data
              do (case code
                   (10 (push (list (first value) (second value) z) points) (push 0d0 bulges))
                   (42 (setf (first bulges) value))))
        (values (nreverse points) (nreverse bulges) (logtest 1 (%express-group 70 data))))
      (loop for ename = (builtin-entnext (%express-group -1 data)) then (builtin-entnext ename)
            for vertex = (and ename (builtin-entget ename))
            while (string= "VERTEX" (%express-kind vertex))
            unless (logtest 16 (or (%express-group 70 vertex) 0))
              collect (%express-group 10 vertex) into points and collect (or (%express-group 42 vertex) 0d0) into bulges
            finally (return (values points bulges (logtest 1 (or (%express-group 70 data) 0)))))))

(defun %express-3d-polyline-p (data) (and (string= "POLYLINE" (%express-kind data)) (logtest 8 (or (%express-group 70 data) 0))))

(defun %express-polyline-p (data) (member (%express-kind data) '("POLYLINE" "LWPOLYLINE") :test #'string=))

(defun %express-polyline (object operator)
  (let* ((ename (if (typep object 'autolisp-ename) object (%express-group -1 (require-proper-list object operator))))
         (data (and ename (builtin-entget ename))))
    (unless (%express-polyline-p data)
      (signal-builtin-argument-error :invalid-ename operator "~A expects a polyline, got ~S." operator object))
    (values data ename)))

(defun %express-text-corners (data offset)
  "The corners of the text DATA, OFFSET heights around it, in the coordinates of its plane."
  (let* ((height (or (%express-group 40 data) 1d0)) (around (* height offset)))
    (multiple-value-bind (left bottom right top)
        (if (string= "MTEXT" (%express-kind data))
            (let ((width (or (%express-group 42 data) 0d0)) (tall (or (%express-group 43 data) height)))
              (multiple-value-bind (row column) (floor (1- (or (%express-group 71 data) 1)) 3)
                (let ((left (- (* width column 0.5d0))) (bottom (* tall 0.5d0 (- row 2))))
                  (values left bottom (+ left width) (+ bottom tall)))))
            ;; from its origin to where its last character ends, as high as its letters
            (values 0d0 0d0 (first (second (builtin-textbox data))) height))
      (destructuring-bind (x y &optional (z 0d0)) (%express-group 10 data)
        (let* ((turn (or (%express-group 50 data) 0d0)) (c (cos turn)) (s (sin turn))
               (left (- left around)) (bottom (- bottom around)) (right (+ right around)) (top (+ top around)))
          (loop for (u v) in (list (list left bottom) (list right bottom) (list right top) (list left top))
                collect (list (+ x (- (* u c) (* v s))) (+ y (* u s) (* v c)) z)))))))

(defparameter +express-justifications+
  '((0 0 "START") (1 0 "CENTER") (2 0 "RIGHT") (3 0 "ALIGNED") (4 0 "MIDDLE") (5 0 "FIT")
    (0 1 "BL") (1 1 "BC") (2 1 "BR") (0 2 "ML") (1 2 "MC") (2 2 "MR") (0 3 "TL") (1 3 "TC") (2 3 "TR"))
  "(72 73 NAME)")

(defun %express-names-and-values (object operator)
  "((NAME . VALUE) ...) of a flat list NAME VALUE ..."
  (loop for (name value) on (require-proper-list object operator) by #'cddr
        collect (cons (make-autolisp-string (string-upcase (%express-text name operator))) value)))

(defun %express-saved-sysvars () (intern-autolisp-symbol "*CLAL-EXPRESS-SYSVARS*"))

(%define-express-functions
 ;; selection sets
 (("ACET-SS-TO-LIST") (set) (%express-members set operator))
 (("ACET-LIST-TO-SS") (enames) (%express-set-or-nil (require-proper-list enames operator)))
 (("ACET-SS-NEW") (ename)
  ;; what comes after ENAME, or everything; not the vertices of polylines
  (when ename (require-ename ename operator))
  (%express-set (loop for next = (if ename (builtin-entnext ename) (builtin-entnext)) then (builtin-entnext next)
                      while next
                      unless (member (%express-kind (builtin-entget next)) '("VERTEX" "SEQEND") :test #'string=) collect next)))
 (("ACET-SS-UNION") (sets)
  (%express-set (loop for set in (require-proper-list sets operator) append (%express-members set operator))))
 (("ACET-SS-INTERSECTION") (set master)
  (when (and set master)
    (%express-set-or-nil (remove-if-not (lambda (ename) (builtin-ssmemb ename master)) (%express-members set operator)))))
 (("ACET-SS-REMOVE") (set master)
  (when master
    (let ((members (%express-members set operator)))
      (if (and members
               (%express-autocad-does-p operator "two sets" "a new set, or nil when nothing is left"
                                        "the second set, changed"))
          (let ((members (mapcar #'autolisp-ename-value members)))
            (%express-set-or-nil (remove-if (lambda (ename) (member (autolisp-ename-value ename) members :test #'equal))
                                            (%express-members master operator))))
          (dolist (ename members master)
            (when (builtin-ssmemb ename master) (builtin-ssdel ename master)))))))
 (("ACET-SS-SSGET-FILTER") (set filter)
  (when set
    (let ((matching (if filter
                        (builtin-ssget (make-autolisp-string "_X") (require-proper-list filter operator))
                        set)))
      (and matching
           (%express-set-or-nil (remove-if-not (lambda (ename) (builtin-ssmemb ename matching)) (%express-members set operator)))))))
 (("ACET-SS-FILTER-CURRENT-UCS") (set message)
  ;; those whose plane is parallel to that of the coordinate system
  (declare (ignore message))
  (let ((z (builtin-trans '(0d0 0d0 1d0) 1 0 (autolisp-true))))
    (%express-set-or-nil (remove-if-not (lambda (ename) (%express-same-direction-p z (%express-normal (builtin-entget ename))))
                                        (%express-members set operator)))))
 (("ACET-SS-ANNOTATION-FILTER" "ACET-ANNOTATION-SS") (set)
  ;; the attributes of the inserts in their place
  (%express-set
   (loop for ename in (%express-members set operator)
         append (if (string= "INSERT" (%express-kind (builtin-entget ename))) (%express-attributes ename) (list ename)))))
 (("ACET-SS-MOD") (set flags message)
  ;; 1: not those on locked layers; 2: not those of the other layouts; 4: no meshes
  (declare (ignore message))
  (let ((flags (require-int32 flags operator)) (here (%express-sysvar "CTAB")))
    (list (%express-set-or-nil
           (remove-if (lambda (ename)
                        (let ((data (builtin-entget ename)))
                          (or (and (logtest 1 flags) (%express-locked-p (%express-group 8 data) operator))
                              (and (logtest 2 flags) (%express-group 410 data)
                                   (not (%express-equal-p here (%express-group 410 data))))
                              (and (logtest 4 flags) (string= "POLYLINE" (%express-kind data))
                                   (logtest 80 (or (%express-group 70 data) 0))))))
                      (%express-members set operator)))
          0 0 0)))
 (("ACET-SS-SORT") (set key)
  (require-pickset set operator)
  (let ((function (%applied-function key operator)))
    (%express-set
     (mapcar #'cdr (%express-sort (mapcar (lambda (ename) (cons (call-autolisp-function function (builtin-entget ename)) ename))
                                          (%express-members set operator))
                                  #'car operator)))))
 (("ACET-SS-VISIBLE") (set flag)
  (let ((flag (require-int32 flag operator)) (enames (%express-members set operator)))
    (dolist (ename enames (if (and (null set) (%express-autocad-does-p operator "nil for the set" "nil" "0")) nil (length enames)))
      (let ((data (builtin-entget ename)))
        (builtin-entmod (append (remove 60 data :key #'%express-key) (list (cons 60 flag))))))))
 (("ACET-SS-ENTDEL") (set)
  (let ((enames (%express-members set operator))) (dolist (ename enames (length enames)) (builtin-entdel ename))))
 (("ACET-GEOM-SS-EXTENTS") (set scale)
  (declare (ignore scale))
  (builtin-vl-getgeomextents (require-pickset set operator)))
 (("ACET-ENT-GEOMEXTENTS") (ename)
  ;; nil: a box with nothing in it
  (if ename (builtin-vl-getgeomextents (require-ename ename operator)) (list (list 1d80 1d80 1d80) (list -1d80 -1d80 -1d80))))
 ;; tables
 (("ACET-TABLE-NAME-LIST") (table)
  ;; a list: the table, and the bits of the flags that leave an entry out
  (let ((bits (and (consp table) (reduce #'logior (rest table)))))
    (loop for record in (%express-records (require-string (if (consp table) (first table) table) operator))
          unless (and bits (logtest bits (or (%express-group 70 record) 0))) collect (%express-group 2 record))))
 (("ACET-TBL-MATCH") (table filter)
  (reverse (loop for record in (%express-records (require-string table operator))
                 for data = (builtin-entget (builtin-tblobjname table (%express-group 2 record)))
                 when (%express-matches-p data (require-proper-list filter operator)) collect data)))
 (("ACET-LAYER-LOCKED") (name) (%express-truth (%express-locked-p (require-string name operator) operator)))
 (("ACET-LAYER-OFF") (name)
  (%express-truth (minusp (%express-group 62 (%express-layer (require-string name operator) operator)))))
 (("ACET-DICT-NAME-LIST") (dictionary)
  (let ((dictionary (%express-dictionary dictionary operator))) (and dictionary (mapcar #'car (%express-entries dictionary)))))
 (("ACET-DICT-ENAME") (dictionary entry)
  (let ((dictionary (%express-dictionary dictionary operator)))
    (and dictionary (%express-group -1 (builtin-dictsearch dictionary (require-string entry operator))))))
 ;; properties
 (("ACET-GENERAL-PROPS-GET-PAIRS") (object)
  (let ((data (%express-data object operator)))
    (loop for (code default) in (list '(8 nil) '(62 256) (list 6 (make-autolisp-string "BYLAYER")) '(48 1d0) '(370 -1))
          collect (cons code (or (%express-group code data) default)))))
 (("ACET-GENERAL-PROPS-GET") (object)
  ;; as the CHPROP command takes them; what the entity lists stays as it is
  (let ((data (and object (%express-data object operator))))
    (loop for (name code default) in '(("_layer" 8 nil) ("_color" 62 "_bylayer") ("_ltype" 6 "_bylayer")
                                       ("_ltscale" 48 1d0) ("_lweight" 370 "_bylayer"))
          for value = (or (%express-group code data) default)
          append (list (make-autolisp-string name)
                       (cond ((stringp value) (make-autolisp-string value))
                             ((and (eql code 62) (eql value 256)) (make-autolisp-string "_bylayer"))
                             (t value))))))
 (("ACET-GENERAL-PROPS-SET") (set properties)
  (let ((autocad (and (or (typep set 'autolisp-ename) (typep set 'autolisp-pickset))
                      (%express-autocad-does-p operator "a selection" "gives T, and takes an entity name too" "gives nil"))))
    (apply #'%express-command "_.CHPROP" (if (and autocad (typep set 'autolisp-ename)) set (require-pickset set operator)) ""
           (append (require-proper-list properties operator) (list "")))
    (%express-truth autocad)))
 (("ACET-GENERAL-PROPS-SET-PAIRS") (object properties)
  ;; the list alone changes on BricsCAD V26, against its documentation
  (let ((data (%express-data object operator)))
    (dolist (pair (require-proper-list properties operator) data)
      (setf data (if (assoc (car pair) data) (subst pair (assoc (car pair) data) data) (append data (list pair)))))))
 ;; attributes
 (("ACET-INSERT-ATTRIB-GET" "ACET-GET-ATT") (object)
  (destructuring-bind (ename &optional (mode 1)) (if (listp object) object (list object))
    (loop for attribute in (%express-attributes (require-ename ename operator))
          for data = (builtin-entget attribute)
          for tag = (%express-group 2 data)
          for value = (%express-group 1 data)
          collect (case mode (2 tag) (3 value) (4 (list tag attribute)) (t (list tag value))))))
 (("ACET-INSERT-ATTRIB-MOD" "ACET-INSERT-ATTRIB-SET") (ename values silent)
  (declare (ignore silent))
  (%express-put-attributes ename values operator))
 (("ACET-MOD-ATT") (ename values) (%express-put-attributes ename values operator))
 (("ACET-ATT-SUBSCRIPT-DUPLICATES") (values)
  (let ((seen '()))
    (loop for (tag . rest) in (require-proper-list values operator)
          for text = (%express-text tag operator)
          for count = (count text seen :test #'string-equal)
          do (push text seen)
          collect (cons (if (zerop count) tag (make-autolisp-string (format nil "~A(~D)" text count))) rest))))
 ;; polylines
 (("ACET-PLINE-IS-2D") (data)
  (let ((data (require-proper-list data operator)))
    (%express-truth (and (%express-polyline-p data) (not (logtest 88 (or (%express-group 70 data) 0)))))))
 (("ACET-LWPLINE-MAKE") (definition)
  (destructuring-bind (properties points) (require-proper-list definition operator)
    (let* ((polyline '(70 38 39 43))
           (new
      (builtin-entmakex
       (append (list (cons 0 (make-autolisp-string "LWPOLYLINE")) (cons 100 (make-autolisp-string "AcDbEntity")))
               (remove-if (lambda (pair) (member (car pair) polyline)) properties)
               (list (cons 100 (make-autolisp-string "AcDbPolyline")) (cons 90 (length points)))
               (remove-if-not (lambda (pair) (member (car pair) polyline)) properties)
               (mapcar (lambda (point) (list 10 (first point) (second point))) points)))))
      (if (%express-autocad-does-p operator "a polyline" "gives nothing" "gives its entity name") (%express-void) new))))
 (("ACET-GEOM-VERTEX-LIST") (object)
  ;; in the current coordinate system, or that of (ENAME SYSTEM); the first again at the end of a closed one
  (let ((to (if (and (consp object) (numberp (second object))) (second object) 1)))
    (multiple-value-bind (data ename) (%express-polyline (if (consp object) (first object) object) operator)
      (multiple-value-bind (points bulges closed) (%express-vertices data)
        (declare (ignore bulges))
        (mapcar (lambda (point) (builtin-trans point (if (%express-3d-polyline-p data) 0 ename) to))
                (if closed (append points (list (first points))) points))))))
 (("ACET::PL-POINT-LIST") (object count)
  ;; COUNT parts for an arc
  (let* ((ename (if (typep object 'autolisp-ename) object (builtin-vlax-vla-object->ename object)))
         (data (builtin-entget ename)) (count (require-int32 count operator)))
    (when (and (%express-polyline-p data) (not (%express-3d-polyline-p data)))
      (when (zerop count) (signal-builtin-argument-error :divide-by-zero operator "~A: divide by zero" operator))
      (multiple-value-bind (points bulges closed) (%express-vertices data)
        ;; the first is not given again at the end of a closed one
        (let* ((ring (if closed (append points (list (first points))) points))
               (all (cons (first ring)
                          (loop for (a b) on ring for bulge in bulges while b
                                append (if (zerop bulge) (list b) (%express-arc-points a b bulge count))))))
          (mapcar (lambda (point) (builtin-trans point ename 0)) (if closed (butlast all) all)))))))
 (("ACET-ENT-CURVEPOINTS") (ename reach)
  (let ((reach (%express-real reach operator)) (kind (%express-kind (builtin-entget (require-ename ename operator)))))
    (when (and (plusp reach) (member kind '("LINE" "ARC" "CIRCLE" "ELLIPSE" "SPLINE" "LWPOLYLINE" "POLYLINE") :test #'string=))
      (%express-halved-curve ename reach))))
 (("ACET-GEOM-OBJECT-FUZ") (object)
  (if (and (%bricscad-product-p) (string= "CIRCLE" (%express-kind (%express-data object operator)))) 1d-8 0d0))
 (("ACET-GEOM-OBJECT-POINT-LIST") (ename reach)
  (let* ((data (builtin-entget (require-ename ename operator))) (kind (%express-kind data))
         (reach (and reach (%express-real reach operator))))
    (flet ((kind-p (&rest kinds) (member kind kinds :test #'string=))
           (closed (points) (append points (list (first points)))))
      (cond ((kind-p "CIRCLE")
             (mapcar (lambda (part) (%express-curve-place ename (* 2 pi part)))
                     (%express-steps (* 2 pi) (%express-turn-step (%express-group 40 data) reach))))
            ((and (kind-p "LWPOLYLINE" "POLYLINE") (not (%express-3d-polyline-p data))) (%express-polyline-places ename data reach))
            ((kind-p "POLYLINE") (builtin-acet-geom-vertex-list ename))
            ((kind-p "LINE" "ARC" "ELLIPSE" "SPLINE") (%express-halved-curve ename (if (and reach (plusp reach)) reach 0.1d0)))
            ((kind-p "TEXT" "MTEXT" "ATTRIB" "ATTDEF") (closed (%express-text-corners data 0.2d0)))
            ((kind-p "POINT") (list (builtin-trans (%express-group 10 data) 0 1)))
            ((and (kind-p "INSERT") (%express-autocad-does-p operator "an insert" "the corners of its box" "nil"))
             (let ((box (builtin-vl-getgeomextents (%express-set (list ename)))))
               (when box
                 (destructuring-bind ((ax ay az) (bx by bz)) box
                   (declare (ignore bz))
                   (closed (list (list ax ay az) (list bx ay az) (list bx by az) (list ax by az)))))))))))
 ;; extended data: { KEY VALUE } for each key of an application
 (("ACET-XDATA-GET") (what)
  (destructuring-bind (&optional ename application key) (require-proper-list what operator)
    (when (and (null key) (%express-autocad-does-p operator "nil for the key" "an error" "nil"))
      (require-string key operator))
    (and key (cdr (third (find-if (lambda (block) (%express-equal-p key (cdr (second block))))
                                  (%express-xdata-blocks (require-ename ename operator) application)))))))
 (("ACET-XDATA-SET") (what)
  (destructuring-bind (&optional ename application values) (require-proper-list what operator)
    (let* ((blocks (%express-xdata-blocks (require-ename ename operator) (require-string application operator)))
           (old-p blocks) (new '()))
      (loop for entry in (require-proper-list values operator)
            do (destructuring-bind (key value code) (require-proper-list entry operator)
                 (let ((block (list (cons 1002 (make-autolisp-string "{")) (cons 1000 (require-string key operator))
                                    (cons (require-int32 code operator) value) (cons 1002 (make-autolisp-string "}"))))
                       (old (position-if (lambda (block) (%express-equal-p key (cdr (second block)))) blocks)))
                   (if old (setf (nth old blocks) block) (push block new)))))
      (setf blocks (append blocks
                           (if (and (rest new) (%express-autocad-does-p operator "several new keys" "the last comes first"
                                                                        "in their order"))
                               new
                               (reverse new))))
      (builtin-regapp application)
      (let ((data (cons application (apply #'append blocks))))
        (builtin-entmod (list (cons -1 ename) (list -3 data)))
        (if (and old-p (%express-autocad-does-p operator "an entity that has data of the application"
                                                "gives the groups without the application" "gives them with it"))
            (rest data)
            data)))))
 ;; layers, groups, blocks
 (("ACET-LAYER-UNLOCK-ALL") ()
  ;; the names of those that were locked, with commas
  (let ((names (loop for record in (%express-records (make-autolisp-string "LAYER"))
                     when (logtest 4 (%express-group 70 record)) collect (%express-group 2 record))))
    (dolist (name names)
      (let ((data (builtin-entget (builtin-tblobjname (make-autolisp-string "LAYER") name))))
        (builtin-entmod (subst (cons 70 (logandc2 (%express-group 70 data) 4)) (assoc 70 data) data))))
    (and names (make-autolisp-string (format nil "~{~A~^,~}" (mapcar #'autolisp-string-value names))))))
 (("ACET-GROUP-MAKE-ANON") (enames description)
  (%express-command "_.-GROUP" "_C" "*" (if description (require-string description operator) "")
                    (%express-set (require-proper-list enames operator)) "")
  (%express-truth (%bricscad-product-p)))
 (("ACET-GROUPS-SEL") (groups)
  (dolist (group (require-proper-list groups operator) (autolisp-true)) (%express-make-group-selectable group 1 operator)))
 (("ACET-GROUPS-UNSEL") ()
  (let ((dictionary (%express-dictionary (make-autolisp-string "ACAD_GROUP") operator)))
    (loop for (nil . group) in (and dictionary (%express-entries dictionary))
          when (eql 1 (%express-group 71 (builtin-entget group)))
            do (%express-make-group-selectable group 0 operator) and collect group)))
 (("ACET-BLOCK-PURGE") (name)
  ;; BricsCAD keeps a block without a name of its own (probe-express-drawing-3.lsp)
  (unless (and (%bricscad-product-p) (eql 0 (position #\* (autolisp-string-value (require-string name operator)))))
    (%express-purge "_B" (require-string name operator)))
  (if (%bricscad-product-p) (%express-void) (%express-truth (not (builtin-tblsearch (make-autolisp-string "BLOCK") name)))))
 (("ACET-TABLE-PURGE") (table entry flag)
  (declare (ignore flag))
  (%express-purge (concatenate 'string "_" (%express-text table operator)) (require-string entry operator))
  ;; on AutoCAD whether it is gone; a table that there is not is an error of TBLSEARCH
  (%express-truth (or (not (%express-outcome #'builtin-tblsearch (list table entry)))
                      (not (%express-autocad-does-p operator "an entry that stays" "nil" "T")))))
 (("ACET-SET-CMDECHO") (value)
  (let ((new (cond ((%express-autocad-does-p operator (lambda () (autolisp-value->string value nil))
                                             "the value of CMDECHO, a number" "whether to be silent, T or nil")
                    (require-int32 value operator))
                   ((null value) 1)
                   ((eq value (autolisp-true)) 0))))
    ;; BricsCAD answers nil for a number
    (and new (builtin-setvar (make-autolisp-string "CMDECHO") new))))
 ;; texts
 (("ACET-TEXT2MTEXT") (ename)
  ;; its upper left corner where that of the text was; the text stays
  (let* ((data (builtin-entget (require-ename ename operator))) (corner (and data (nth 3 (%express-text-corners data 0d0)))))
    (when (member (%express-kind data) '("TEXT" "ATTRIB" "ATTDEF") :test #'string=)
      (let ((turn (or (%express-group 50 data) 0d0)))
        (builtin-entmakex
         (append (list (cons 0 (make-autolisp-string "MTEXT")) (cons 100 (make-autolisp-string "AcDbEntity")))
                 (loop for code in '(8 6 62 420 370 48) when (assoc code data) collect (assoc code data))
                 (list (cons 100 (make-autolisp-string "AcDbMText")) (cons 10 corner) (cons 40 (%express-group 40 data))
                       (cons 41 0d0) (cons 71 1) (cons 72 1) (assoc 1 data) (or (assoc 7 data) (cons 7 (make-autolisp-string "Standard")))
                       (list 210 0d0 0d0 1d0) (list 11 (cos turn) (sin turn) 0d0))))))))
 (("ACET-TJUST") (set justification)
  ;; the texts change, then what is none is an error
  (let ((name (%express-text justification operator)) (enames (%express-members set operator)))
    (when (and enames
               (or (string-equal name "ALIGNED") (not (find name +express-justifications+ :key #'third :test #'string-equal)))
               (some (lambda (ename) (string/= "MTEXT" (%express-kind (builtin-entget ename)))) enames)
               (%express-autocad-does-p operator (format nil "~S for a text" name) "an error" "their number"))
      (signal-builtin-argument-error :invalid-string-argument operator "~A does not know the justification ~S." operator name))
    (dolist (ename enames (length enames))
      (let ((data (builtin-entget ename)))
        (cond ((member (%express-kind data) '("TEXT" "MTEXT" "ATTRIB" "ATTDEF") :test #'string=)
               (%express-justify ename data name))
              ((not (%express-autocad-does-p operator "what is no text" "leaves it" "is an error"))
               (signal-builtin-argument-error :invalid-ename operator "~A expects texts, got ~S." operator ename)))))))
 (("ACET-ELIST-ADD-DEFAULTS") (data)
  ;; after the layer, or after the colour
  (let ((data (require-proper-list data operator)))
    (flet ((missing (&rest groups) (remove-if (lambda (group) (assoc (car group) data)) groups)))
      (loop with layer = (assoc 8 data) and color = (assoc 62 data)
            with weight = (missing (cons 370 -1))
            for pair in data
            collect pair
            when (eq pair layer)
              append (append (missing (cons 6 (make-autolisp-string "ByLayer")) (cons 62 256)) (unless color weight))
            when (and color (eq pair color)) append weight))))
 ;; the view
 (("ACET-SS-REDRAW") (set mode)
  (declare (ignore mode))
  (when set (require-pickset set operator))
  (if (or (null set) (%bricscad-product-p)) (%express-nothing) (length (%express-members set operator))))
 (("ACET-SS-ZOOM-EXTENTS") (set)
  (let ((box (builtin-vl-getgeomextents (require-pickset set operator))))
    (when box (%express-zoom (first box) (second box) 1.05d0))
    ;; on AutoCAD what is shown, or nil when it has no size
    (cond ((and box (%express-autocad-does-p operator "a set" "gives the box that is shown, a little larger" "gives that of the set"))
           (let* ((size (%express-minus (second box) (first box))) (edge (%express-times size 0.025d0)))
             (unless (every #'zerop (subseq size 0 2))
               (list (%express-minus (first box) edge) (%express-plus (second box) edge)))))
          (t box))))
 (("ACET-SS-SCALE-TO-FIT") (set low high margin)
  ;; (POINT FACTOR) of the scale that brings the set in the box of LOW and HIGH, with a margin
  (let* ((box (builtin-vl-getgeomextents (require-pickset set operator))) (margin (%express-real margin operator))
         (low (%express-reals low operator)) (high (%express-reals high operator)))
    (when (and box (%express-autocad-does-p operator "a set and a box" "scales the set" "changes nothing"))
      (let* ((sizes (%express-minus (second box) (first box))) (middle (%express-times (%express-plus (first box) (second box)) 0.5d0))
             (factor (loop for size in (subseq sizes 0 2) for wanted in (%express-minus high low)
                           unless (zerop size) minimize (/ wanted size (1+ (/ margin 2))))))
        (when (and factor (plusp factor) (/= 1 factor))
          (let ((from (%express-times (%express-minus (%express-times (%express-plus low high) 0.5d0) (%express-times middle factor))
                                      (/ (- 1 factor)))))
            (setf from (list (first from) (second from) 0d0))
            (dolist (ename (%express-members set operator))
              (builtin-vlax-invoke (builtin-vlax-ename->vla-object ename) (make-autolisp-string "ScaleEntity") from factor))
            (list from factor)))))))
 (("ACET-GEOM-ZOOM-FOR-SELECT") (points)
  ;; nil when they are all seen, or the corners of the view and of them
  (let ((view (%express-view-corners)) (points (require-proper-list points operator)))
    (flet ((corner (least points)
             (loop for i below 3 collect (reduce least points :key (lambda (point) (or (nth i point) 0d0))))))
      (let ((low (corner #'min (append view points))) (high (corner #'max (append view points))))
        (unless (and (every #'= (subseq low 0 2) (first view)) (every #'= (subseq high 0 2) (second view))) (list low high))))))
 (("ACET-GEOM-PIXEL-UNIT") () (/ (%express-sysvar "VIEWSIZE") (second (%express-screen))))
 (("ACET-GEOM-VIEW-POINTS") () (%express-view-corners))
 ;; viewports
 (("ACET-CURRENTVIEWPORT-ENAME") ()
  (when (eql 0 (%express-sysvar "TILEMODE")) (%express-viewport (%express-sysvar "CVPORT"))))
 (("ACET-VIEWPORT-NEXT-PICKABLE") ()
  ;; (NUMBER nil), or (nil MESSAGE)
  (if (eql 0 (%express-sysvar "TILEMODE"))
      (let ((number (loop for ename in (%express-members
                                        (builtin-ssget (make-autolisp-string "_X")
                                                       (list (cons 0 (make-autolisp-string "VIEWPORT")) (cons 410 (%express-sysvar "CTAB"))))
                                        operator)
                          for number = (%express-group 69 (builtin-entget ename))
                          when (and number (< 1 number)) minimize number)))
        (if (and number (< 1 number)) (list number nil) (list nil (make-autolisp-string "No viewport to select in."))))
      (list (%express-sysvar "CVPORT") nil)))
 (("ACET-VIEWPORT-FROZEN-LAYER-LIST") (viewport)
  (loop for (code . value) in (builtin-entget (require-ename viewport operator))
        when (eql code 331) collect (%express-group 2 (builtin-entget value))))
 (("ACET-VIEWPORT-LOCK-SET") (viewport locked)
  (let* ((data (builtin-entget (require-ename viewport operator))) (flags (%express-group 90 data)))
    (when (and flags (string= "VIEWPORT" (%express-kind data)) (not (eq (logtest #x4000 flags) (and locked t))))
      ;; ENTMOD changes nothing of a viewport
      (builtin-vlax-put-property (builtin-vlax-ename->vla-object viewport) (make-autolisp-string "DisplayLocked")
                                 (intern-autolisp-symbol (if locked ":VLAX-TRUE" ":VLAX-FALSE")))
      viewport)))
 ;; variables saved in the drawing (1), the registry (2) and the environment (4)
 (("ACET-VAR-SETVAR") (name value mode) (%express-save-variable name value mode operator))
 (("ACET-VAR-GETVAR") (name mode) (%express-saved-variable name mode operator))
 (("ACET-SETVAR") (values)
  (loop for (name value mode) on (require-proper-list values operator) by #'cdddr
        do (%express-save-variable name value mode operator))
  (if (%express-autocad-does-p operator "variables" "nil" "T") nil (autolisp-true)))
 (("ACET-GETVAR") (values)
  (loop for (name mode) on (require-proper-list values operator) by #'cddr
        for value = (%express-saved-variable name mode operator)
        when value return value))
 (("ACET-BLOCK-MAKE-ANON") (set name)
  (let ((enames (%express-members (require-pickset set operator) operator)))
    (builtin-entmake (list (cons 0 (make-autolisp-string "BLOCK")) (cons 2 (or name (make-autolisp-string "*U")))
                           (cons 70 (if name 0 1)) (list 10 0d0 0d0 0d0)))
    (dolist (ename enames)
      ;; with its vertices or its attributes
      (let ((data (builtin-entget ename)))
        (builtin-entmake data)
        (when (eql 1 (%express-group 66 data))
          (loop for part = (builtin-entnext ename) then (builtin-entnext part)
                do (builtin-entmake (builtin-entget part))
                until (string= "SEQEND" (%express-kind (builtin-entget part)))))))
    (builtin-entmake (list (cons 0 (make-autolisp-string "ENDBLK"))))))
 ;; places
 (("ACET-GEOM-OBJECT-END-POINTS") (ename)
  (let* ((data (builtin-entget (require-ename ename operator))) (kind (%express-kind data)))
    (flet ((ends (a b) (mapcar (lambda (point) (and point (builtin-trans point 0 1))) (list a b))))
      (cond ((string= kind "POINT") (ends (%express-group 10 data) (%express-group 10 data)))
            ((member kind '("TEXT" "MTEXT" "ATTRIB" "ATTDEF") :test #'string=)
             (let ((corner (first (%express-text-corners data 0.2d0))))
               (ends (builtin-trans corner ename 0) (builtin-trans corner ename 0))))
            ((string= kind "INSERT") (list nil nil))
            (t (ends (builtin-vlax-curve-getstartpoint ename) (builtin-vlax-curve-getendpoint ename)))))))
 (("ACET-GEOM-OBJECT-NORMAL-VECTOR" "ACET-GEOM-OBJECT-Z-AXIS") (object) (%express-normal (%express-data object operator)))
 (("ACET-GEOM-INTERSECTWITH") (a b flags)
  (let ((numbers (builtin-vlax-invoke (builtin-vlax-ename->vla-object (require-ename a operator))
                                      (make-autolisp-string "IntersectWith")
                                      (builtin-vlax-ename->vla-object (require-ename b operator))
                                      (logand 3 (require-int32 flags operator)))))
    (loop for (x y z) on numbers by #'cdddr collect (list x y z))))
 (("ACET-GEOM-TEXTBOX") (object offset)
  (let ((data (%express-data object operator)))
    (%express-text-corners data (%express-real offset operator))))
 (("ACET-TJUST-KEYWORD") (data)
  (let ((data (require-proper-list data operator)))
    (if (string= "MTEXT" (%express-kind data))
        (make-autolisp-string (nth (1- (or (%express-group 71 data) 1)) '("TL" "TC" "TR" "ML" "MC" "MR" "BL" "BC" "BR")))
        (let ((entry (find-if (lambda (entry) (and (eql (first entry) (or (%express-group 72 data) 0))
                                                   (or (< 2 (first entry))
                                                       (eql (second entry) (or (%express-group 73 data)
                                                                               (%express-group 74 data) 0)))))
                              +express-justifications+)))
          (make-autolisp-string (if entry (third entry) ""))))))
 ;; system variables
 (("ACET-SYSVAR-SET") (values)
  (let ((saved '()))
    (loop for (name . value) in (%express-names-and-values values operator)
          do (push (cons name (builtin-getvar name)) saved) (builtin-setvar name value))
    (let* ((stack (%express-saved-sysvars))
           (all (cons saved (and (clautolisp.autolisp-runtime:autolisp-symbol-value-bound-p stack)
                                 (clautolisp.autolisp-runtime:autolisp-symbol-value stack)))))
      (clautolisp.autolisp-runtime:set-autolisp-symbol-value stack all)
      (if (%express-autocad-does-p operator "variables" "gives all that is saved, the oldest first" "gives what it saved")
          (mapcar (lambda (saved) (mapcar (lambda (pair) (list (car pair) (cdr pair))) (reverse saved))) (reverse all))
          saved))))
 (("ACET-SYSVAR-RESTORE") ()
  (let ((stack (%express-saved-sysvars)))
    (when (and (clautolisp.autolisp-runtime:autolisp-symbol-value-bound-p stack) (clautolisp.autolisp-runtime:autolisp-symbol-value stack))
      (destructuring-bind (saved . rest) (clautolisp.autolisp-runtime:autolisp-symbol-value stack)
        (when (and rest (%express-autocad-does-p operator "variables saved several times" "all are put back" "the last ones are"))
          (setf saved (apply #'append saved rest) rest '()))
        (loop for (name . value) in saved do (builtin-setvar name value))
        (clautolisp.autolisp-runtime:set-autolisp-symbol-value stack rest)))
    (%express-nothing)))
 ;; coordinate systems
 (("ACET-UCS-GET") (&optional from)
  (when from (require-ename from operator))
  (if from
      (list (builtin-trans '(0d0 0d0 0d0) from 0) (builtin-trans '(1d0 0d0 0d0) from 0 (autolisp-true))
            (builtin-trans '(0d0 1d0 0d0) from 0 (autolisp-true)))
      (mapcar #'%express-sysvar '("UCSORG" "UCSXDIR" "UCSYDIR"))))
 (("ACET-UCS-SET") (points)
  (when points
    (destructuring-bind (&optional origin x y) (require-proper-list points operator)
      (%express-command "_.UCS" "_3" origin x y)))
  (%express-nothing))
 (("ACET-UCS-SET-Z") (z)
  ;; of the world, at its origin
  (%express-command "_.UCS" "_W")
  (%express-command "_.UCS" "_ZA" '(0d0 0d0 0d0) z)
  (%express-nothing))
 (("ACET-UCS-TO-OBJECT") (ename)
  (if (%express-autocad-does-p operator "an entity" "changes nothing; nil is an error" "sets the coordinate system of the entity")
      (require-ename ename operator)
      (when ename (%express-command "_.UCS" "_OB" ename)))
  (%express-nothing))
 (("ACET-UCS-CMD") (answers) (apply #'%express-command "_.UCS" (require-proper-list answers operator)) (%express-nothing))
 (("ACET-UNDO-BEGIN") () (%express-command "_.UNDO" "_Begin"))
 (("ACET-UNDO-END") () (%express-command "_.UNDO" "_End")))

;;; Found on AutoCAD 2022 only, and documented nowhere: probes/sunset/probe-express-measured.lsp

(%define-express-functions
 (("ACET-LIST-INSERT-NTH") (item list index)
  ;; before the element INDEX, with nil for those there are not
  (let ((list (require-proper-list list operator)) (index (require-int32 index operator)))
    (when (minusp index)
      (signal-builtin-argument-error :invalid-integer-argument operator "~A expects no negative index, got ~A." operator index))
    (if (<= index (length list))
        (append (subseq list 0 index) (list item) (nthcdr index list))
        (append list (make-list (- index (length list))) (list item)))))
 (("ACET-IS-SYMBOL-TABLE") (name)
  (%express-truth (member (%express-text name operator)
                          '("APPID" "BLOCK" "DIMSTYLE" "LAYER" "LTYPE" "STYLE" "UCS" "VIEW" "VPORT") :test #'string-equal)))
 (("ACET-STR-IS-PRINTABLE") (text)
  ;; "" is not, a text that ends with a control character is: it seems to look at the first one
  (let ((text (%express-text text operator))) (%express-truth (and (plusp (length text)) (graphic-char-p (char text 0))))))
 (("ACET-STR-ENV-EXPAND") (text)
  ;; in capitals; a variable that is not set gives its name
  (let ((text (%express-text text operator)))
    (make-autolisp-string
     (string-upcase
      (with-output-to-string (out)
        (loop with start = 0
              for from = (position #\% text :start start)
              for to = (and from (position #\% text :start (1+ from)))
              do (write-string text out :start start :end (if to from (length text)))
              while to
              do (let ((name (subseq text (1+ from) to))) (write-string (or (uiop:getenv name) name) out))
                 (setf start (1+ to))))))))
 (("ACET-GEOM-ARC-DELTA-ANGLE") (radius rise)
  ;; the angle of the arc of RADIUS that rises by RISE over its chord
  (let ((radius (%express-real radius operator)) (rise (%express-real rise operator)))
    (unless (plusp radius)
      (signal-builtin-argument-error :invalid-number-argument operator "~A expects a radius, got ~A." operator radius))
    (* 2 (acos (max -1d0 (min 1d0 (- 1 (/ rise radius))))))))
 (("ACET-TJUST-GROUP-CODES") (keyword)
  ;; those of a TEXT, and that of an MTEXT
  (let ((entry (find (%express-text keyword operator) +express-justifications+ :key #'third :test #'string-equal)))
    (when entry
      (destructuring-bind (across up name) entry
        (list (cons 72 across) (cons 73 up)
              (cons 71 (cond ((string= name "MIDDLE") 5)
                             ((< 2 across) 1)
                             (t (+ 1 across (* 3 (nth up '(0 2 1 0)))))))))))))

(defun %express-same-direction-p (a b)
  (< (%express-length (%express-minus (%express-unit a) (%express-unit b))) 1d-9))

(defun %express-locked-p (name operator) (logtest 4 (or (%express-group 70 (%express-layer name operator)) 0)))

(defun %express-attributes (ename)
  (when (eql 1 (%express-group 66 (builtin-entget ename)))
    (loop for next = (builtin-entnext ename) then (builtin-entnext next)
          while (and next (string= "ATTRIB" (%express-kind (builtin-entget next)))) collect next)))

(defun %express-put-attributes (ename values operator)
  "Whether an attribute of ENAME got its value of VALUES, ((TAG VALUE) ...)."
  (let ((done nil))
    (dolist (attribute (%express-attributes (require-ename ename operator)) (%express-truth done))
      (let* ((data (builtin-entget attribute)) (tag (autolisp-string-value (%express-group 2 data)))
             (entry (find tag (require-proper-list values operator)
                          :key (lambda (entry) (%express-text (first entry) operator)) :test #'string-equal)))
        (when entry
          (setf done t)
          (builtin-entmod (subst (cons 1 (require-string (second entry) operator)) (assoc 1 data) data)))))))

(defun %express-arc-points (from to bulge count)
  "The COUNT points of the arc after FROM, the last of them TO."
  (let* ((aside (/ (- 1 (* bulge bulge)) (* 4 bulge))) (along (%express-minus to from))
         (cx (- (/ (+ (first from) (first to)) 2) (* aside (second along))))
         (cy (+ (/ (+ (second from) (second to)) 2) (* aside (first along))))
         (radius (sqrt (+ (expt (- (first from) cx) 2) (expt (- (second from) cy) 2))))
         (start (atan (- (second from) cy) (- (first from) cx))) (angle (* 4 (atan bulge))))
    (append (loop for i from 1 below count
                  collect (let ((at (+ start (* angle (/ i count)))))
                            (list (+ cx (* radius (cos at))) (+ cy (* radius (sin at))) (third from))))
            (list to))))

;;; Curves as points, by the rules of AutoCAD 2022 (probe-express-drawing.lsp); BricsCAD has others, which are not known

(defun %express-curve-place (ename param)
  (builtin-trans (builtin-vlax-curve-getpointatparam ename param) 0 1))

(defun %express-halved-curve (ename reach)
  "Points of the curve ENAME, in as many equal parts, 1, 2, 4..., that it is within REACH of the lines between them."
  (let* ((start (builtin-vlax-curve-getstartparam ename)) (length (- (builtin-vlax-curve-getendparam ename) start)))
    (flet ((place (part) (%express-curve-place ename (+ start (* length part)))))
      (loop for count = (if (string= "LINE" (%express-kind (builtin-entget ename))) 1 2) then (* 2 count)
            for points = (loop for i from 0 to count collect (place (/ i count)))
            when (or (<= 4096 count) (= 1 count)
                     (loop for (a b) on points for i from 0 while b
                           always (<= (builtin-distance (%express-times (%express-plus a b) 0.5d0) (place (/ (+ i 1/2) count)))
                                      reach)))
              return points))))

(defun %express-turn-step (radius reach)
  "The angle of a side: 40 degrees, or what keeps the arc of RADIUS within REACH of it."
  (if (and reach (< 0 reach radius)) (* 2 (acos (- 1 (/ reach radius)))) (* 2 pi 1/9)))

(defun %express-steps (total step)
  "0, STEP, 2 STEP... to TOTAL, as parts of it."
  (append (loop for i from 0 for at = (* i step) while (< at (- total 1d-6)) collect (/ at total)) (list 1)))

(defun %express-polyline-places (ename data reach)
  (multiple-value-bind (points bulges closed) (%express-vertices data)
    (let ((ring (if closed (append points (list (first points))) points)))
      (cons (%express-curve-place ename 0)
            (loop for (a b) on ring for bulge in bulges for i from 0
                  while b
                  append (if (zerop bulge)
                             (list (%express-curve-place ename (1+ i)))
                             (let* ((turn (* 4 (atan (abs bulge)))) (radius (/ (builtin-distance a b) 2 (sin (/ turn 2)))))
                               (mapcar (lambda (part) (%express-curve-place ename (+ i part)))
                                       (%express-steps turn (%express-turn-step radius reach))))))))))

(defun %express-xdata-blocks (ename application)
  "The extended data of APPLICATION on ENAME, one list for each { KEY VALUE }."
  (let ((groups (and application
                     (cdr (second (assoc -3 (builtin-entget ename (list application))))))) (blocks '()))
    (loop while groups
          do (let ((end (position-if (lambda (group) (and (eql 1002 (car group)) (string= "}" (autolisp-string-value (cdr group)))))
                                     groups)))
               (push (subseq groups 0 (and end (1+ end))) blocks)
               (setf groups (and end (nthcdr (1+ end) groups)))))
    (nreverse blocks)))

(defun %express-make-group-selectable (group flag operator)
  (let ((data (builtin-entget (require-ename group operator))))
    (builtin-entmod (subst (cons 71 flag) (assoc 71 data) data))))

(defun %express-purge (kind name) (%express-command "_.-PURGE" kind name "_N"))

(defun %express-screen ()
  "The size of the window in pixels; without one, that which the ZOOM command supposes."
  (let ((size (%express-sysvar "SCREENSIZE"))) (if (and (consp size) (every #'plusp size)) size (list 1024d0 768d0))))

(defun %express-justify (ename data name)
  "Give the text ENAME the justification NAME; it stays where it is."
  (flet ((put (&rest groups)
           (let ((data (builtin-entget ename)))
             (dolist (group groups) (setf data (if (assoc (car group) data) (subst group (assoc (car group) data) data) (append data (list group)))))
             (builtin-entmod data))))
    (if (string= "MTEXT" (%express-kind data))
        (let* ((name (or (second (assoc name '(("MIDDLE" "MC") ("START" "BL") ("CENTER" "BC") ("RIGHT" "BR")) :test #'string-equal)) name))
               (attachment (position name '("TL" "TC" "TR" "ML" "MC" "MR" "BL" "BC" "BR") :test #'string-equal)))
          (when attachment
            (let* ((new (cons 71 (1+ attachment)))
                   (before (first (%express-text-corners data 0d0)))
                   (after (first (%express-text-corners (subst new (assoc 71 data) data) 0d0))))
              (put new (cons 10 (mapcar #'- (mapcar #'+ (%express-group 10 data) before) after))))))
        (let ((entry (find name +express-justifications+ :key #'third :test #'string-equal))
              (from (%express-group 10 data)) (vertical (if (string= "TEXT" (%express-kind data)) 73 74)))
          (cond ((null entry))
                ((equal (subseq entry 0 2) '(0 0)) (put (cons 72 0) (cons vertical 0) (list 11 0d0 0d0 0d0)))
                ((member (first entry) '(3 5))
                 ;; between the ends of its line; V26 puts the second at 0,0,0 and so moves the text
                 (put (cons 72 (first entry)) (cons vertical 0) (cons 11 (second (%express-text-corners data 0d0)))))
                (t
                 ;; at the first point the text goes aside: that much further
                 (put (cons 72 (first entry)) (cons vertical (second entry)) (cons 11 from))
                 (let ((moved (%express-group 10 (builtin-entget ename))))
                   (put (cons 11 (mapcar #'- (mapcar #'+ from from) moved))))))))))

(defun %express-view-corners ()
  (destructuring-bind (x y &optional (z 0d0)) (%express-sysvar "VIEWCTR")
    (destructuring-bind (width height) (%express-screen)
      (let* ((up (/ (%express-sysvar "VIEWSIZE") 2)) (aside (* up (/ width height))))
        (list (list (- x aside) (- y up) z) (list (+ x aside) (+ y up) z))))))

(defun %express-zoom (low high factor)
  "Show the box of the corners LOW and HIGH, FACTOR times larger."
  (let* ((centre (%express-times (%express-plus low high) 1/2)) (half (%express-times (%express-minus high low) (/ factor 2))))
    (%express-command "_.ZOOM" "_W" (%express-minus centre half) (%express-plus centre half))))

(defun %express-viewport (number)
  "The viewport NUMBER of the current layout."
  (let ((set (builtin-ssget (make-autolisp-string "_X")
                            (list (cons 0 (make-autolisp-string "VIEWPORT")) (cons 69 number) (cons 410 (%express-sysvar "CTAB"))))))
    (and set (builtin-ssname set 0))))

(defun %express-registry-key ()
  (make-autolisp-string (concatenate 'string "HKEY_CURRENT_USER\\" (autolisp-string-value (builtin-vlax-product-key)) "\\Express Tools")))

(defun %express-save-variable (name value mode operator)
  "T, or nil for what is no string or number, which is not saved."
  (let ((name (make-autolisp-string (string-upcase (%express-text name operator)))) (mode (if mode (require-int32 mode operator) 3)))
    (when (or (realp value) (typep value 'autolisp-string))
      (when (logtest 1 mode) (builtin-vlax-ldata-put (make-autolisp-string "BNS_VARIABLES") name value))
      (when (logtest 6 mode)
        (let ((text (builtin-vl-prin1-to-string value)))
          (when (logtest 2 mode) (builtin-vl-registry-write (%express-registry-key) name text))
          (when (logtest 4 mode) (builtin-setenv name text))))
      (autolisp-true))))

(defun %express-saved-variable (name mode operator)
  (let ((name (make-autolisp-string (string-upcase (%express-text name operator)))) (mode (if mode (require-int32 mode operator) 3)))
    (flet ((value (text) (and (typep text 'autolisp-string) (builtin-read text))))
      (or (and (logtest 1 mode) (builtin-vlax-ldata-get (make-autolisp-string "BNS_VARIABLES") name))
          (and (logtest 2 mode) (value (builtin-vl-registry-read (%express-registry-key) name)))
          (and (logtest 4 mode) (value (builtin-getenv name)))))))
