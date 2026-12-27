(in-package #:clautolisp.drawing)

;;;; dxf-release-12.lisp -- the DXF files of release 12 and before.
;;;;
;;;; They have no owners, no class markers, no groups in braces, no BLOCK_RECORDs and no OBJECTS; the names are in capitals,
;;;; of letters, digits, $, - and _, and have at most 26 characters. AutoCAD refuses a file that says it is of release 12
;;;; and has any of what came later. As AutoCAD 2022 and BricsCAD V27 write them (probe-release-12, 2026-12-26).

(defvar *release-12-drawing* nil
  "What gives, for a drawing, one that shows the same with the types of entities of release 12 only; NIL without a host.")

(defparameter +release-12-name-length+ 26 "The characters that both products leave of a name.")

(defparameter *release-12-header*
  '("INSBASE" "EXTMIN" "EXTMAX" "LIMMIN" "LIMMAX" "ORTHOMODE" "REGENMODE" "FILLMODE" "QTEXTMODE" "MIRRTEXT" "DRAGMODE" "LTSCALE"
    "OSMODE" "ATTMODE" "TEXTSIZE" "TRACEWID" "TEXTSTYLE" "CLAYER" "CELTYPE" "CECOLOR" "DIMSCALE" "DIMASZ" "DIMEXO" "DIMDLI"
    "DIMRND" "DIMDLE" "DIMEXE" "DIMTP" "DIMTM" "DIMTXT" "DIMCEN" "DIMTSZ" "DIMTOL" "DIMLIM" "DIMTIH" "DIMTOH" "DIMSE1" "DIMSE2"
    "DIMTAD" "DIMZIN" "DIMBLK" "DIMASO" "DIMSHO" "DIMPOST" "DIMAPOST" "DIMALT" "DIMALTD" "DIMALTF" "DIMLFAC" "DIMTOFL" "DIMTVP"
    "DIMTIX" "DIMSOXD" "DIMSAH" "DIMBLK1" "DIMBLK2" "DIMSTYLE" "DIMCLRD" "DIMCLRE" "DIMCLRT" "DIMTFAC" "DIMGAP" "LUNITS" "LUPREC"
    "SKETCHINC" "FILLETRAD" "AUNITS" "AUPREC" "MENU" "ELEVATION" "PELEVATION" "THICKNESS" "LIMCHECK" "BLIPMODE" "CHAMFERA"
    "CHAMFERB" "SKPOLY" "TDCREATE" "TDUPDATE" "TDINDWG" "TDUSRTIMER" "USRTIMER" "ANGBASE" "ANGDIR" "PDMODE" "PDSIZE" "PLINEWID"
    "COORDS" "SPLFRAME" "SPLINETYPE" "SPLINESEGS" "ATTDIA" "ATTREQ" "SURFTAB1" "SURFTAB2" "SURFTYPE" "SURFU" "SURFV" "UCSNAME"
    "UCSORG" "UCSXDIR" "UCSYDIR" "PUCSNAME" "PUCSORG" "PUCSXDIR" "PUCSYDIR" "USERI1" "USERI2" "USERI3" "USERI4" "USERI5" "USERR1"
    "USERR2" "USERR3" "USERR4" "USERR5" "WORLDVIEW" "SHADEDGE" "SHADEDIF" "TILEMODE" "MAXACTVP" "PLIMCHECK" "PEXTMIN" "PEXTMAX"
    "PLIMMIN" "PLIMMAX" "UNITMODE" "VISRETAIN" "PLINEGEN" "PSLTSCALE")
  "The variables in the header of a file of release 12, but ACADVER, HANDLING and HANDSEED.")

(defparameter *release-12-record-codes*
  '((:vport "VPORT" 10 11 12 13 14 15 16 17 40 41 42 43 44 50 51 71 72 73 74 75 76 77 78)
    (:ltype "LTYPE" 3 72 73 40 49)
    (:layer "LAYER" 62 6)
    (:style "STYLE" 40 41 50 71 42 3 4)
    (:view "VIEW" 40 10 41 11 12 42 43 44 50 71)
    (:ucs "UCS" 10 11 12)
    (:appid "APPID")
    (:dimstyle "DIMSTYLE" 3 4 5 6 7 40 41 42 43 44 45 46 47 48 140 141 142 143 144 145 146 147 71 72 73 74 75 76 77 78
     170 171 172 173 174 175 176 177 178))
  "The tables of a file of release 12 in its order, with the groups of their records after 2 and 70.")

(defparameter *release-12-entity-codes*
  '(("LINE" 10 11) ("POINT" 10 50) ("CIRCLE" 10 40) ("ARC" 10 40 50 51) ("SOLID" 10 11 12 13) ("TRACE" 10 11 12 13)
    ("3DFACE" 10 11 12 13 70) ("TEXT" 10 40 1 50 41 51 7 71 72 11 73) ("SHAPE" 10 40 2 50 41 51)
    ("ATTDEF" 10 40 1 3 2 70 73 50 41 51 7 71 72 11 74) ("ATTRIB" 10 40 1 2 70 73 50 41 51 7 71 72 11 74)
    ("INSERT" 66 2 10 41 42 43 50 70 71 44 45) ("POLYLINE" 66 10 70 40 41 71 72 73 74 75)
    ("VERTEX" 10 40 41 42 70 50 71 72 73 74) ("SEQEND") ("VIEWPORT" 10 40 41 68 69)
    ("DIMENSION" 2 10 11 12 70 1 3 13 14 15 16 40 50 51 52 53))
  "The entities of release 12, with their groups after 5, 67, 8, 6, 62 and 39; 210 ends them.")

;;; --- Names ------------------------------------------------------------------------------------------------------------

(defvar *release-12-names* nil "(KIND . name) of the drawing, in capitals -> the name in the file.")

(defun %release-12-spelling (name)
  "NAME in capitals, with _ for what is no letter, digit, $, - or _; the star of an unnamed block stays, as does the bar in
the name of what comes from an external reference."
  (let ((name (map 'string (lambda (char) (if (or (alphanumericp char) (find char "$-_|")) (char-upcase char) #\_)) name)))
    (subseq name 0 (min (length name) +release-12-name-length+))))

(defun %release-12-name (kind name)
  "The name that the file has for the KIND of record NAME. Two that would be the same get a number."
  (cond ((or (not (stringp name)) (string= "" name)) name)
        ((char= #\* (char name 0)) (string-upcase name))
        ((and (eq kind :ltype) (member name '("BYLAYER" "BYBLOCK" "CONTINUOUS") :test #'string-equal)) (string-upcase name))
        (t (let ((key (cons kind (string-upcase name))))
             (or (gethash key *release-12-names*)
                 (let ((spelling (%release-12-spelling name)))
                   (flet ((taken-p (name) (gethash (list kind name) *release-12-names*)))
                     (when (taken-p spelling)
                       (setf spelling (loop for number from 1
                                            for end = (format nil "_~D" number)
                                            for new = (concatenate 'string
                                                                   (subseq spelling 0 (min (length spelling)
                                                                                           (- +release-12-name-length+ (length end))))
                                                                   end)
                                            unless (taken-p new) return new)))
                     (setf (gethash (list kind spelling) *release-12-names*) t
                           (gethash key *release-12-names*) spelling))))))))

(defun %release-12-arrow (name)
  "The name of an arrow as a value: that of the standard ones without its _."
  (if (stringp name) (string-left-trim "_" (%release-12-name :block-record name)) ""))

;;; --- The groups ---------------------------------------------------------------------------------------------------------

(defun %release-12-xdata (data)
  "The flat run of the xdata of DATA, its names as in the file."
  (loop for (code . value) in (dxf-expand-xdata (remove-if-not #'dxf-xdata-cell-p data))
        collect (cons code (case code
                             (1001 (%release-12-name :appid value))
                             (1003 (%release-12-name :layer value))
                             (t value)))))

(defun %release-12-groups (data codes)
  "The groups of DATA with one of CODES, in the order of CODES when each is there once, else in its own."
  (let ((own (loop for pair in data
                   ;; what follows is of an MTEXT in an attribute
                   until (eql 101 (car pair))
                   when (member (car pair) codes) collect pair)))
    (if (= (length own) (length (remove-duplicates own :key #'car)))
        (loop for code in codes for pair = (assoc code own) when pair collect pair)
        own)))

(defun %release-12-entity-groups (drawing entity)
  "The groups of ENTITY in a file; NIL for one of a type that came later."
  (let* ((data (remove-if-not #'consp (dxf-entity-for-file (entity-handle-data entity)))) (type (cdr (assoc 0 data)))
         (codes (assoc type *release-12-entity-codes* :test #'equalp)))
    (flet ((group (code usual) (let ((pair (assoc code data))) (and pair (not (equalp usual (cdr pair))) (list pair))))
           (named (code kind) (let ((name (cdr (assoc code data)))) (and name (list (cons code (%release-12-name kind name)))))))
      (when codes
        (append (list (cons 0 (first codes)))
                (list (cons 5 (entity-handle-id entity)))
                (when (equalp "*Paper_Space" (entity-handle-block entity)) (list (cons 67 1)))
                (or (named 8 :layer) (list (cons 8 "0")))
                (named 6 :ltype)
                (let ((color (cdr (assoc 62 data)))) (and (integerp color) (/= 256 color) (list (cons 62 color))))
                (group 39 0)
                (loop for (code . value) in (%release-12-groups data (rest codes))
                      collect (cons code
                                    (cond ((eql 7 code) (%release-12-name :style value))
                                          ((and (eql 2 code) (member type '("INSERT" "DIMENSION") :test #'equalp))
                                           (%release-12-name :block-record value))
                                          ((and (eql 2 code) (member type '("ATTRIB" "ATTDEF") :test #'equalp))
                                           (%release-12-name :tag value))
                                          ((and (eql 3 code) (equalp type "DIMENSION")) (%release-12-name :dimstyle value))
                                          ;; that no other object has the block
                                          ((and (eql 70 code) (equalp type "DIMENSION") (integerp value)) (logandc2 value 32))
                                          (t value))))
                (group 210 '(0 0 1))
                (if (equalp type "VIEWPORT")
                    (%view-of-viewport drawing (entity-handle-data entity))
                    (%release-12-xdata data)))))))

;;; What a viewport shows is in xdata of the application ACAD, in a list MVIEW: 24 values in this order, then the frozen layers.

(defun %view-of-viewport (drawing data)
  (let ((flags (or (cdr (assoc 90 data)) 0)))
    (flet ((value (code default) (let ((value (cdr (assoc code data)))) (if (realp value) value default)))
           (point (code default) (let ((value (cdr (assoc code data)))) (if (consp value) (append value (nthcdr (length value) (list 0d0 0d0 0d0))) default)))
           (flag (bit) (if (logtest bit flags) 1 0)))
      (let ((center (point 12 '(0d0 0d0))) (base (point 13 '(0d0 0d0))) (snap (point 14 '(10d0 10d0))) (grid (point 15 '(10d0 10d0))))
        (append (list (cons 1001 "ACAD") (cons 1000 "MVIEW") (cons 1002 "{") (cons 1070 16)
                      (cons 1010 (point 17 '(0d0 0d0 0d0))) (cons 1010 (point 16 '(0d0 0d0 1d0))))
                (loop for value in (list (value 51 0d0) (value 45 (value 41 1d0)) (first center) (second center) (value 42 50d0)
                                         (value 43 0d0) (value 44 0d0))
                      collect (cons 1040 value))
                (loop for value in (list (logand 31 flags) (round (value 72 100)) (flag 128) (+ (flag 32) (* 2 (flag 64)))
                                         (flag 256) (flag 512) (flag 1024) 0)
                      collect (cons 1070 value))
                (loop for value in (list (value 50 0d0) (first base) (second base) (first snap) (second snap)
                                         (first grid) (second grid))
                      collect (cons 1040 value))
                (list (cons 1070 (flag 2048)) (cons 1002 "{"))
                (loop for (code . handle) in data
                      for layer = (and (member code '(331 341)) (stringp handle) (find-table-record-by-handle drawing handle))
                      when layer collect (cons 1003 (%release-12-name :layer (symbol-table-record-name layer))))
                (list (cons 1002 "}") (cons 1002 "}")))))))

(defun %viewport-from-view (drawing data)
  "The groups DATA of a VIEWPORT of a file of release 12 with those that its list MVIEW is for."
  (let* ((cell (find-if #'dxf-xdata-cell-p data)) (application (assoc "ACAD" (rest cell) :test #'equalp))
         (values (rest (member '(1000 . "MVIEW") (rest application) :test #'equalp)))
         (points (loop for (code . value) in values when (eql 1010 code) collect value))
         (reals (loop for (code . value) in values when (eql 1040 code) collect value))
         (integers (loop for (code . value) in values when (eql 1070 code) collect value)))
    (if (or (assoc 17 data) (/= 2 (length points)) (/= 14 (length reals)) (/= 10 (length integers)))
        data
        (destructuring-bind (twist height x y lens front back angle base-x base-y snap-x snap-y grid-x grid-y) reals
          (destructuring-bind (version mode zoom fast icon snap grid style pair hidden) integers
            (declare (ignore version pair))
            (flet ((bit-of (bit value) (if (logtest 1 value) bit 0)))
              (let ((others (remove application (rest cell) :test #'eq)))
                (append (remove cell data :test #'eq)
                        (list (cons 12 (list x y)) (cons 13 (list base-x base-y)) (cons 14 (list snap-x snap-y))
                              (cons 15 (list grid-x grid-y)) (cons 16 (second points)) (cons 17 (first points))
                              (cons 42 lens) (cons 43 front) (cons 44 back) (cons 45 height) (cons 50 angle) (cons 51 twist)
                              (cons 72 zoom))
                        (loop for (code . name) in values
                              for layer = (and (eql 1003 code) (find-table-record drawing :layer name))
                              when layer collect (cons 331 (symbol-table-record-id layer)))
                        (list (cons 90 (+ (logand 31 mode) (bit-of 32 icon) (bit-of 64 (ash icon -1)) (bit-of 128 fast)
                                          (bit-of 256 snap) (bit-of 512 grid) (bit-of 1024 style) (bit-of 2048 hidden))))
                        (and others (list (cons -3 others)))))))))))

;;; --- The sections ---------------------------------------------------------------------------------------------------------

(defun %write-release-12-header (drawing)
  (dxf-write-section
   "HEADER"
   (lambda ()
     (dxf-emit 9 "$ACADVER")
     (dxf-emit 1 (%dxf-acadver-string (or *dxf-output-version* (drawing-version drawing))))
     ;; AutoCAD names none; BricsCAD does, in small letters
     (unless (string= +default-code-page+ (%page-of-files drawing))
       (dxf-emit 9 "$DWGCODEPAGE")
       (dxf-emit 3 (string-downcase (%page-of-files drawing))))
     (dolist (name *release-12-header*)
       (let* ((cell (drawing-variable-cell drawing name)) (pair (and cell (dxf-header-pair name (sysvar-cell-value cell))))
              (kind (cdr (assoc name '(("TEXTSTYLE" . :style) ("CLAYER" . :layer) ("CELTYPE" . :ltype) ("DIMSTYLE" . :dimstyle)
                                       ("UCSNAME" . :ucs) ("PUCSNAME" . :ucs))
                                :test #'equal))))
         (when pair
           (dxf-emit 9 (concatenate 'string "$" name))
           (dxf-write-data-pair
            (cond (kind (cons (car pair) (%release-12-name kind (cdr pair))))
                  ((member name '("DIMBLK" "DIMBLK1" "DIMBLK2") :test #'equal) (cons 1 (%release-12-arrow (cdr pair))))
                  (t pair))))))
     (dxf-emit 9 "$HANDLING")
     (dxf-emit 70 1)
     (dxf-emit 9 "$HANDSEED")
     (dxf-emit 5 (handle->string (drawing-handle-seed drawing))))))

(defparameter *release-12-dimension-style*
  '((3 . "") (4 . "") (5 . "") (6 . "") (7 . "") (40 . 1d0) (41 . 0.18d0) (42 . 0.0625d0) (43 . 0.38d0) (44 . 0.18d0) (45 . 0d0)
    (46 . 0d0) (47 . 0d0) (48 . 0d0) (140 . 0.18d0) (141 . 0.09d0) (142 . 0d0) (143 . 25.4d0) (144 . 1d0) (145 . 0d0) (146 . 1d0)
    (147 . 0.09d0) (71 . 0) (72 . 0) (73 . 1) (74 . 1) (75 . 0) (76 . 0) (77 . 0) (78 . 0) (170 . 0) (171 . 2) (172 . 0) (173 . 0)
    (174 . 0) (175 . 0) (176 . 0) (177 . 0) (178 . 0))
  "What a DIMSTYLE that lacks a group has for it. Later files leave these out; one of release 12 needs them all.")

(defun %release-12-record (drawing kind record codes)
  "The groups of a RECORD of the table KIND."
  (let ((data (remove-if-not #'consp (dxf-entity-for-file (symbol-table-record-data record)))))
    (when (eq kind :dimstyle)
      ;; an arrow is there by the handle of its block, and here by its name
      (loop for (old new) in '((342 5) (343 6) (344 7))
            for block = (let ((handle (cdr (assoc old data)))) (and (stringp handle) (find-table-record-by-handle drawing handle)))
            do (setf data (acons new (if block (%release-12-arrow (symbol-table-record-name block)) "")
                                 (remove new data :key #'car))))
      (setf data (append data (remove-if (lambda (pair) (assoc (car pair) data)) *release-12-dimension-style*))))
    (list* (cons 0 (string-upcase (dxf-table-name kind)))
           (cons 2 (%release-12-name kind (symbol-table-record-name record)))
           (cons 70 (let ((flags (cdr (assoc 70 data)))) (if (integerp flags) flags 0)))
           (loop for (code . value) in (%release-12-groups data codes)
                 collect (cons code (if (and (eq kind :layer) (eql 6 code)) (%release-12-name :ltype value) value))))))

(defun %write-release-12-tables (drawing)
  (dxf-write-section
   "TABLES"
   (lambda ()
     (loop for (kind name . codes) in *release-12-record-codes*
           for records = (let ((records '()))
                           (map-table-records
                            (lambda (record)
                              (unless (and (eq kind :ltype)
                                           (member (symbol-table-record-name record) '("ByLayer" "ByBlock") :test #'string-equal))
                                (push record records)))
                            drawing kind)
                           (nreverse records))
           do (dxf-emit 0 "TABLE")
              (dxf-emit 2 name)
              (dxf-emit 70 (length records))
              (dolist (record records) (mapc #'dxf-write-data-pair (%release-12-record drawing kind record codes)))
              (dxf-emit 0 "ENDTAB")))))

(defun %other-paper-space-p (name)
  "Whether the block NAME is of a layout that is not the current one: release 12 has one sheet."
  (and (< 12 (length name)) (string-equal "*Paper_Space" name :end2 12)))

(defun %release-12-contents (drawing)
  "Name of a block -> its entities, the newest first."
  (let ((blocks (make-hash-table :test #'equalp)))
    (do-entities (entity drawing)
      (when (entity-handle-block entity) (push entity (gethash (entity-handle-block entity) blocks))))
    blocks))

(defun %write-release-12-blocks (drawing &aux (contents (%release-12-contents drawing)))
  (dxf-write-section
   "BLOCKS"
   (lambda ()
     (dolist (name (append '("*Model_Space" "*Paper_Space")
                           (remove-if (lambda (name) (or (%space-block-p name) (%other-paper-space-p name)))
                                      (dxf-block-names drawing))))
       (let* ((header (find-block drawing name)) (paperp (string-equal name "*Paper_Space"))
              (flags (let ((flags (cdr (assoc 70 header)))) (if (integerp flags) (logand 127 flags) 0)))
              (written (if (%space-block-p name)
                           (concatenate 'string "$" (string-upcase (subseq name 1)))
                           (%release-12-name :block-record name)))
              (layer (%release-12-name :layer (or (cdr (assoc 8 header)) "0"))))
         (dxf-emit 0 "BLOCK")
         (when paperp (dxf-emit 67 1))
         (dxf-emit 8 layer)
         (dxf-emit 2 written)
         (dxf-emit 70 flags)
         (dxf-write-data-pair (cons 10 (or (cdr (assoc 10 header)) (list 0d0 0d0 0d0))))
         (dxf-emit 3 written)
         ;; the path of an external reference
         (dxf-emit 1 (or (and (logtest 4 flags) (cdr (assoc 1 header))) ""))
         (unless (%space-block-p name) (dolist (entity (reverse (gethash name contents)))
                                          (%write-release-12-entity drawing entity)))
         (dxf-emit 0 "ENDBLK")
         (dxf-emit 5 (handle->string (allocate-handle drawing)))
         (when paperp (dxf-emit 67 1))
         (dxf-emit 8 layer))))))

(defun %write-release-12-entity (drawing entity)
  (when (graphical-entity-p entity)
    (mapc #'dxf-write-data-pair (%release-12-entity-groups drawing entity))))

(defun dxf-write-release-12 (drawing)
  "Write DRAWING, with the host's help, as a file of release 12."
  (let ((*handle-source* nil) (drawing (if *release-12-drawing* (funcall *release-12-drawing* drawing) drawing))
        (*release-12-names* (make-hash-table :test #'equalp)))
    ;; the ENDBLKs take handles after the header has said which is the next
    (let ((seed (drawing-handle-seed drawing)))
      (incf (drawing-handle-seed drawing) (+ 2 (length (dxf-block-names drawing))))
      (%write-release-12-header drawing)
      (setf (drawing-handle-seed drawing) seed))
    (%write-release-12-tables drawing)
    (%write-release-12-blocks drawing)
    (dxf-write-section
     "ENTITIES"
     (lambda ()
       (do-entities (entity drawing)
         (when (%space-block-p (entity-handle-block entity)) (%write-release-12-entity drawing entity)))))
    (dxf-emit 0 "EOF")))
