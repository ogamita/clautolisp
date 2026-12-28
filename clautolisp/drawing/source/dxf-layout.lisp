(in-package #:clautolisp.drawing)

;;;; dxf-layout.lisp -- the order of what a DXF file says, which AutoCAD wants: each
;;;; group after the marker of its class, a handle and an owner for each table and
;;;; record. BricsCAD and libredwg read files that are less strict. See
;;;; deferred-dxf-header-only-header-variables.

(defparameter *dxf-tables*
  '((:vport "VPORT" "8" "AcDbViewportTableRecord")
    (:ltype "LTYPE" "5" "AcDbLinetypeTableRecord")
    (:layer "LAYER" "2" "AcDbLayerTableRecord")
    (:style "STYLE" "3" "AcDbTextStyleTableRecord")
    (:view "VIEW" "6" "AcDbViewTableRecord")
    (:ucs "UCS" "7" "AcDbUCSTableRecord")
    (:appid "APPID" "9" "AcDbRegAppTableRecord")
    (:dimstyle "DIMSTYLE" "A" "AcDbDimStyleTableRecord")
    (:block-record "BLOCK_RECORD" "1" "AcDbBlockTableRecord"))
  "The tables in the order of the CADs' files: kind, name, handle in a new drawing, and
class of the records.")

(defvar *dxf-table-handles* '()
  "What DXF-TABLE-HANDLES gives for the drawing being written.")

(defvar *dxf-block-handles* (make-hash-table :test #'equalp)
  "Name of a block -> (BEGIN . END), the handles of its BLOCK, NIL when it has one, and of
its ENDBLK, in the drawing being written.")

;;; What the records of the tables point at.

(defstruct dxf-links
  "PLOT-STYLE and MATERIAL, the handles of what each layer points at; PLOT-STYLES, that of
the dictionary of the first when the file has it and the drawing has not; DICTIONARIES,
those of the dictionaries that are not entities; EXTENSIONS, owner -> its DICTIONARY."
  plot-style material plot-styles dictionaries
  (extensions (make-hash-table :test #'equalp)))

(defvar *dxf-links* nil "The DXF-LINKS of the drawing being written.")

(defun dxf-extension-dictionary-groups (handle)
  "The groups of the extension dictionary of the record or table HANDLE, or NIL."
  (let ((dictionary (gethash handle (dxf-links-extensions *dxf-links*))))
    (and dictionary
         (list (cons 102 "{ACAD_XDICTIONARY") (cons 360 dictionary) (cons 102 "}")))))

(defun %dxf-unplotted-definition-points (kind data)
  "DATA, but the layer Defpoints is never plotted: AutoCAD 2022 refuses a file where its 290 is 1 or left out."
  (if (and (eq kind :layer) (equalp "Defpoints" (cdr (assoc 2 data))))
      (let* ((data (remove 290 data :key #'car))
             (own (or (member "AcDbLayerTableRecord" data :key #'cdr :test #'equal) data))
             ;; after what a layer has before it: its owner is a 330 too
             (rest (member-if (lambda (pair) (or (eql -3 (car pair)) (and (realp (car pair)) (<= 300 (car pair)))))
                              own)))
        (append (ldiff data rest) (list (cons 290 0)) rest))
      data))

(defun dxf-linked-record-groups (kind data)
  "DATA, the groups of a record in the order of a file, with its extension dictionary and,
for a layer, its plot style and its material: AutoCAD refuses a layer without the first."
  (let* ((data (%dxf-unplotted-definition-points kind data))
         (extension (and (not (find "{ACAD_XDICTIONARY" data :key #'cdr :test #'equal))
                         (dxf-extension-dictionary-groups (cdr (second data)))))
         (pointers (and (eq kind :layer)
                        (loop for (code . handle)
                                in (list (cons 390 (dxf-links-plot-style *dxf-links*))
                                         (cons 347 (dxf-links-material *dxf-links*)))
                              when (and handle (not (assoc code data)))
                                collect (cons code handle))))
         (xdata (member-if (lambda (pair) (or (eql -3 (car pair))
                                              (and (realp (car pair)) (<= 1000 (car pair)))))
                           data)))
    (append (subseq data 0 2) extension (ldiff (cddr data) xdata) pointers xdata)))

(defparameter *dxf-common-codes*
  '(67 410 8 6 62 370 48 60)
  "Groups that only AcDbEntity has, in their order.")

(defparameter *dxf-shared-codes* '(420 430 440 390 284 347 92 160 310)
  "Groups that AcDbEntity has and a class may have too, as the 92 of a HATCH: common only
before the first class.")

(defparameter *dxf-class-codes*
  '(("BLOCK" ("AcDbBlockBegin" 2 70 10 3 1))
    ("ARC" ("AcDbCircle" 39 10 40 210) ("AcDbArc"))
    ("TEXT" ("AcDbText" 39 10 40 1 50 41 51 7 71 72 11 210) ("AcDbText"))
    ("ATTDEF" ("AcDbText" 39 10 40 1 50 41 51 7 71 72 11 210)
     ("AcDbAttributeDefinition" 280 3 2 70 73 74))
    ("ATTRIB" ("AcDbText" 39 10 40 1 50 41 51 7 71 72 11 210)
     ("AcDbAttribute" 280 2 70 73 74))
    ("INSERT" ("AcDbBlockReference" 66 2 10 41 42 43 50 70 71 44 45 210)))
  "Type of entity -> its classes, each with its groups in order; what is not listed goes
to the last class. A type that is not here has all its groups in its last class.")

(defun %dxf-code (pair)
  (and (consp pair) (realp (car pair)) (= (car pair) (floor (car pair)))
       (floor (car pair))))

(defun %dxf-marker-p (pair)
  (eql 100 (%dxf-code pair)))

;;; An attribute of several lines has after its own groups (101 . "Embedded Object") and those of an MTEXT, whose codes
;;; are also codes of the attribute; before the 101 AutoCAD has a 71, 4 in an ATTDEF and 2 in an ATTRIB, a 72 and a 11
;;; (probes/sunset/probe-entity-members-2.lsp).

(defparameter *codes-of-lines* '(1 3 7 10 11 40 41 42 43 44 45 46 48 49 50 63 71 72 73 75 76 78 79 90 101 210 420 421 430 431 441)
  "Those of the embedded MTEXT; another one that comes after them is of the attribute, given to it later.")

(defun attribute-parts (pairs)
  "(values OWN LINES) of the PAIRS of an attribute: LINES, from the 71 or the 101 on, is NIL when it has one line."
  (let ((from (position 101 pairs :key #'%dxf-code)))
    (if (null from)
        (values pairs nil)
        ;; between the 71 and the 101 libredwg writes what the MTEXT has as an entity, its layer among them: no groups of the attribute
        (let* ((kind (position 71 pairs :key #'%dxf-code :end from :from-end t))
               (start (if (and kind (loop for pair in (subseq pairs (1+ kind) from)
                                          always (member (%dxf-code pair) '(72 11 8 48 60 284 370))))
                          kind
                          from))
               (rest (nthcdr from pairs)))
          (values (append (subseq pairs 0 start) (remove-if (lambda (pair) (member (%dxf-code pair) *codes-of-lines*)) rest))
                  (append (remove-if-not (lambda (pair) (member (%dxf-code pair) '(71 72 11))) (subseq pairs start from))
                          (remove-if-not (lambda (pair) (member (%dxf-code pair) *codes-of-lines*)) rest)))))))

(defun joined-attribute (own lines)
  "The groups of an attribute with LINES, behind the groups that say so; its extended data comes last."
  (if (null lines)
      own
      (flet ((extended-p (pair) (let ((code (%dxf-code pair))) (and code (or (= code -3) (<= 1000 code))))))
        (append (remove-if #'extended-p own)
                (list (cons 71 (if (equalp "ATTDEF" (cdr (assoc 0 own))) 4 2)) (cons 72 0)
                      (cons 11 (copy-list (or (cdr (assoc 11 own)) '(0.0d0 0.0d0 0.0d0)))))
                (member 101 lines :key #'%dxf-code)
                (remove-if-not #'extended-p own)))))

(defun plain-mtext (text &key (newline " ") (space (string (code-char 160))))
  "The TEXT of an MTEXT without its formats: NEWLINE is for its line ends, SPACE for its \\~."
  (with-output-to-string (out)
    (loop with at = 0 with end = (length text)
          while (< at end)
          do (let ((char (char text at)) (next (and (< (1+ at) end) (char text (1+ at)))))
               (cond ((find char "{}") (incf at))
                     ((or (char/= char #\\) (null next)) (write-char char out) (incf at))
                     ((find next "PN") (write-string newline out) (incf at 2))
                     ((char= next #\~) (write-string space out) (incf at 2))
                     ((find next "\\{}") (write-char next out) (incf at 2))
                     ((find next "LlOoKkX") (incf at 2))
                     ((find next "fFHCcTQWApS")
                      (let ((stop (or (position #\; text :start at) end)))
                        (when (char= next #\S) (write-string (substitute-if #\/ (lambda (c) (find c "^#")) (subseq text (+ at 2) stop)) out))
                        (setf at (min end (1+ stop)))))
                     (t (write-char char out) (incf at)))))))

(defun %split-dxf-header (data)
  "The groups of DATA before the classes -- 0, 5, those in braces, 330 --, and the others.
A 330 before the first group of a class is the owner; in what is part of another entity,
any 330 is. Braces of another kind after the marker of a class are among its data, like all
those of an XRECORD."
  (let ((zero nil) (five nil) (braces '()) (owner nil) (rest '()) (insidep nil) (markerp nil) (classp nil)
        (partp (member (cdr (assoc 0 data)) '("ATTRIB" "VERTEX" "SEQEND") :test #'equalp)))
    (dolist (pair data)
      (let ((code (%dxf-code pair)))
        (cond (insidep
               (push pair braces)
               (when (and (eql code 102) (equal (cdr pair) "}")) (setf insidep nil)))
              ((and (eql code 0) (null zero)) (setf zero pair))
              ((and (eql code 5) (null five)) (setf five pair))
              ((and (eql code 102) (stringp (cdr pair)) (< 1 (length (cdr pair)))
                    (char= #\{ (char (cdr pair) 0))
                    (or (not markerp)
                        (and (not (equalp "XRECORD" (cdr zero)))
                             (member (cdr pair) '("{ACAD_REACTORS" "{ACAD_XDICTIONARY" "{BLKREFS") :test #'string-equal))))
               (setf insidep t)
               (push pair braces))
              ((and (eql code 330) (null owner) (or partp (not classp))) (setf owner pair))
              (t (cond ((not (eql code 100)) (setf classp markerp))
                       ((not (equal "AcDbEntity" (cdr pair))) (setf markerp t)))
                 (push pair rest)))))
    (values zero five (nreverse braces) owner (nreverse rest))))

(defun %dxf-laid-out-p (groups classes layout)
  "Whether GROUPS, without those of AcDbEntity, are those of CLASSES, each after the
marker of its class. LAYOUT is what *DXF-CLASS-CODES* says of the type: entities made
by a command or by ENTMAKE may have all their markers first."
  (and classes
       (%dxf-marker-p (first groups))
       (equal classes (loop for pair in groups
                            when (%dxf-marker-p pair) collect (cdr pair)))
       (or (null layout)
           (loop for (pair next) on groups
                 never (and next (%dxf-marker-p pair) (%dxf-marker-p next))))))

(defun %polyline-classes (data)
  "The classes of a POLYLINE or VERTEX that says nothing but its flags."
  (let ((flags (or (cdr (assoc 70 data)) 0)))
    (if (equalp "POLYLINE" (cdr (assoc 0 data)))
        (cond ((logtest 8 flags) '("AcDb3dPolyline"))
              ((logtest 16 flags) '("AcDbPolygonMesh"))
              ((logtest 64 flags) '("AcDbPolyFaceMesh"))
              (t '("AcDb2dPolyline")))
        (cond ((logtest 32 flags) '("AcDbVertex" "AcDb3dPolylineVertex"))
              ((= 192 (logand 192 flags)) '("AcDbVertex" "AcDbPolyFaceMeshVertex"))
              ((logtest 64 flags) '("AcDbVertex" "AcDbPolygonMeshVertex"))
              ((logtest 128 flags) '("AcDbFaceRecord"))
              (t '("AcDbVertex" "AcDb2dVertex"))))))

(defun %dxf-entity-classes (type data given)
  "The classes of an entity of TYPE whose data have the markers GIVEN."
  (let ((layout (rest (assoc type *dxf-class-codes* :test #'equalp)))
        (family (and type (find-entity-family type))))
    (cond ((and (equalp type "INSERT") (equal given '("AcDbMInsertBlock"))) given)
          (layout (mapcar #'first layout))
          ;; ENTMAKE gives them those of a 2D one, whatever they are
          ((member type '("POLYLINE" "VERTEX") :test #'equalp) (%polyline-classes data))
          (given given)
          (family (entity-family-subclasses family)))))

(defun %dxf-laid-out-groups (groups classes layout)
  "GROUPS, without markers, after those of CLASSES: in the order of LAYOUT, and what it
does not say after the last one."
  (append
   (loop for (class . more) on classes
         for codes = (rest (pop layout))
         append (cons (cons 100 class)
                      (loop for code in codes
                            append (remove code groups :key #'%dxf-code :test-not #'eql)
                            do (setf groups (remove code groups :key #'%dxf-code))))
         unless more append groups)
   (and (null classes) groups)))

(defun dxf-entity-groups (data)
  "DATA, the groups of a graphical entity, in the order of a file; the lines of an attribute come after its own groups."
  (if (member (cdr (assoc 0 data)) '("ATTDEF" "ATTRIB") :test #'equalp)
      (multiple-value-bind (own lines) (attribute-parts (funcall '%attribute-for-file data))
        (joined-attribute (%dxf-class-groups own) lines))
      (%dxf-class-groups data)))

(defun %dxf-class-groups (data)
  "DATA, the groups of a graphical entity, in the order of a file: 0, 5, the groups in
braces, 330, AcDbEntity and its groups, then each class and its groups. The markers that
are missing are added. The XDATA cell (-3 ...) stays last."
  (let ((xdata (remove -3 data :key #'%dxf-code :test-not #'eql))
        (type (cdr (assoc 0 data))))
    (multiple-value-bind (zero five braces owner rest)
        (%split-dxf-header (remove -3 data :key #'%dxf-code))
      (let* ((start (or (position-if (lambda (pair)
                                       (and (%dxf-marker-p pair)
                                            (not (equal "AcDbEntity" (cdr pair)))))
                                     rest)
                        0))
             (given (loop for pair in (nthcdr start rest)
                          when (and (%dxf-marker-p pair) (not (equal "AcDbEntity" (cdr pair))))
                            collect (cdr pair)))
             (layout (rest (assoc type *dxf-class-codes* :test #'equalp)))
             (classes (%dxf-entity-classes type data given))
             (common (loop for pair in rest
                           for position from 0
                           for code = (%dxf-code pair)
                           when (or (and (member code *dxf-common-codes*)
                                         ;; after its marker a section has the colour of its indicator, and a surface how much its profile grows
                                         (not (and (<= start position)
                                                   (case code
                                                     (62 (equalp type "SECTIONOBJECT"))
                                                     (48 (member type '("SWEPTSURFACE" "EXTRUDEDSURFACE") :test #'equalp))))))
                                    (and (< position start) (member code *dxf-shared-codes*)))
                             collect pair))
             (own (remove-if (lambda (pair)
                               (or (member pair common :test #'eq)
                                   (equal pair '(100 . "AcDbEntity"))))
                             rest)))
        (append (and zero (list zero)) (and five (list five)) braces (and owner (list owner))
                (list (cons 100 "AcDbEntity"))
                (if (assoc 8 common) nil (list (cons 8 "0")))
                (stable-sort (copy-list common) #'<
                             :key (lambda (pair)
                                    (or (position (%dxf-code pair) *dxf-common-codes*) 99)))
                (if (%dxf-laid-out-p own classes layout)
                    own
                    (%dxf-laid-out-groups (remove-if #'%dxf-marker-p own) classes layout))
                xdata)))))

(defun dxf-record-groups (data id owner class name)
  "DATA, the groups of a table record, in the order of a file, with its handle ID, the
handle OWNER of its table, its CLASS and its NAME."
  (multiple-value-bind (zero five braces old-owner rest) (%split-dxf-header data)
    (declare (ignore five old-owner))
    (let* ((dimstylep (equalp "DIMSTYLE" (cdr zero)))
           (rest (remove-if (lambda (pair)
                              (or (%dxf-marker-p pair) (member (%dxf-code pair) '(2 70 105))))
                            rest))
           ;; a view has a height and a width: AutoCAD refuses 0
           (rest (if (equalp "VPORT" (cdr zero))
                     (mapcar (lambda (pair)
                               (if (and (member (%dxf-code pair) '(40 41))
                                        (realp (cdr pair)) (<= (cdr pair) 0))
                                   (cons (car pair) 1d0)
                                   pair))
                             rest)
                     rest))
           (flags (or (cdr (assoc 70 data)) 0)))
      (append (list zero (cons (if dimstylep 105 5) id))
              braces
              (list (cons 330 owner) (cons 100 "AcDbSymbolTableRecord") (cons 100 class))
              ;; the units of a BLOCK_RECORD come after its layout
              (if (equalp "BLOCK_RECORD" (cdr zero))
                  (list* (cons 2 name)
                         (append (remove 340 rest :key #'%dxf-code :test-not #'eql)
                                 (list (cons 70 flags))
                                 (remove 340 rest :key #'%dxf-code)))
                  (list* (cons 2 name) (cons 70 flags) rest))))))

(defun dxf-object-groups (data)
  "DATA, the groups of an object of the OBJECTS section, in the order of a file."
  (multiple-value-bind (zero five braces owner rest) (%split-dxf-header data)
    (append (and zero (list zero)) (and five (list five)) braces (and owner (list owner))
            (remove-if (lambda (pair)
                         (and (%dxf-marker-p pair) (equal "AcDbObject" (cdr pair))))
                       rest))))
