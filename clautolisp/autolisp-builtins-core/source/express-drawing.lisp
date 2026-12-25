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
    (dolist (ename (%express-members set operator) master)
      (when (builtin-ssmemb ename master) (builtin-ssdel ename master)))))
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
  (let ((function (if (typep key 'autolisp-symbol) key (builtin-eval key))))
    (%express-set
     (mapcar #'cdr (%express-sort (mapcar (lambda (ename) (cons (call-autolisp-function function (builtin-entget ename)) ename))
                                          (%express-members set operator))
                                  #'car operator)))))
 (("ACET-SS-VISIBLE") (set flag)
  (let ((flag (require-int32 flag operator)) (enames (%express-members set operator)))
    (dolist (ename enames (length enames))
      (let ((data (builtin-entget ename)))
        (builtin-entmod (append (remove 60 data :key #'%express-key) (list (cons 60 flag))))))))
 (("ACET-SS-ENTDEL") (set)
  (let ((enames (%express-members set operator))) (dolist (ename enames (length enames)) (builtin-entdel ename))))
 (("ACET-GEOM-SS-EXTENTS") (set scale)
  (declare (ignore scale))
  (builtin-vl-getgeomextents (require-pickset set operator)))
 (("ACET-ENT-GEOMEXTENTS") (ename) (builtin-vl-getgeomextents (require-ename ename operator)))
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
  ;; as the CHPROP command takes them
  (let ((data (and object (%express-data object operator))))
    (flet ((by-name (value) (case value (256 "_bylayer") (0 "_byblock") (t value))))
      (loop for (name value) in (list (list "_layer" (%express-group 8 data))
                                      (list "_color" (by-name (or (%express-group 62 data) 256)))
                                      (list "_ltype" (or (%express-group 6 data) "_bylayer"))
                                      (list "_ltscale" (or (%express-group 48 data) 1d0))
                                      (list "_lweight" (case (or (%express-group 370 data) -1)
                                                         (-1 "_bylayer") (-2 "_byblock") (-3 "_default")
                                                         (t (/ (%express-group 370 data) 100d0)))))
            append (list (make-autolisp-string name) (if (stringp value) (make-autolisp-string value) value))))))
 (("ACET-GENERAL-PROPS-SET") (set properties)
  (apply #'%express-command "_.CHPROP" (require-pickset set operator) ""
         (append (require-proper-list properties operator) (list ""))))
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
    (let ((polyline '(70 38 39 43)))
      (builtin-entmakex
       (append (list (cons 0 (make-autolisp-string "LWPOLYLINE")) (cons 100 (make-autolisp-string "AcDbEntity")))
               (remove-if (lambda (pair) (member (car pair) polyline)) properties)
               (list (cons 100 (make-autolisp-string "AcDbPolyline")) (cons 90 (length points)))
               (remove-if-not (lambda (pair) (member (car pair) polyline)) properties)
               (mapcar (lambda (point) (list 10 (first point) (second point))) points))))))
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
        (let ((ring (if closed (append points (list (first points))) points)))
          (mapcar (lambda (point) (builtin-trans point ename 0))
                  (cons (first ring)
                        (loop for (a b) on ring for bulge in bulges while b
                              append (if (zerop bulge) (list b) (%express-arc-points a b bulge count))))))))))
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
    (let ((stack (%express-saved-sysvars)))
      (clautolisp.autolisp-runtime:set-autolisp-symbol-value stack (cons saved (and (clautolisp.autolisp-runtime:autolisp-symbol-value-bound-p stack) (clautolisp.autolisp-runtime:autolisp-symbol-value stack)))))
    saved))
 (("ACET-SYSVAR-RESTORE") ()
  (let ((stack (%express-saved-sysvars)))
    (when (and (clautolisp.autolisp-runtime:autolisp-symbol-value-bound-p stack) (clautolisp.autolisp-runtime:autolisp-symbol-value stack))
      (destructuring-bind (saved . rest) (clautolisp.autolisp-runtime:autolisp-symbol-value stack)
        (loop for (name . value) in saved do (builtin-setvar name value))
        (clautolisp.autolisp-runtime:set-autolisp-symbol-value stack rest)))
    (%express-void)))
 ;; coordinate systems
 (("ACET-UCS-GET") (&optional from)
  (when from (require-ename from operator))
  (if from
      (list (builtin-trans '(0d0 0d0 0d0) from 0) (builtin-trans '(1d0 0d0 0d0) from 0 (autolisp-true))
            (builtin-trans '(0d0 1d0 0d0) from 0 (autolisp-true)))
      (mapcar #'%express-sysvar '("UCSORG" "UCSXDIR" "UCSYDIR"))))
 (("ACET-UCS-SET") (points)
  (destructuring-bind (&optional origin x y) (require-proper-list points operator)
    (%express-command "_.UCS" "_3" origin x y)
    (%express-void)))
 (("ACET-UCS-SET-Z") (z)
  ;; of the world, at its origin
  (%express-command "_.UCS" "_W")
  (%express-command "_.UCS" "_ZA" '(0d0 0d0 0d0) z)
  (%express-void))
 (("ACET-UCS-TO-OBJECT") (ename) (%express-command "_.UCS" "_OB" ename) (%express-void))
 (("ACET-UCS-CMD") (answers) (apply #'%express-command "_.UCS" (require-proper-list answers operator)) (%express-void))
 (("ACET-UNDO-BEGIN") () (%express-command "_.UNDO" "_Begin"))
 (("ACET-UNDO-END") () (%express-command "_.UNDO" "_End")))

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
