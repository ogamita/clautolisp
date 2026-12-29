(in-package #:clautolisp.drawing.tests)

(in-suite drawing-suite)

;;; --- Group-code typing -------------------------------------------

(test dxf-code-typing
  (is (eq :string  (dxf-code-type 0)))
  (is (eq :string  (dxf-code-type 8)))
  (is (eq :double  (dxf-code-type 10)))
  (is (eq :double  (dxf-code-type 40)))
  (is (eq :integer (dxf-code-type 62)))
  (is (eq :integer (dxf-code-type 90)))
  (is (eq :string  (dxf-code-type 330))))   ; handle reference

;;; --- Parsing a hand-written DXF ----------------------------------

(defparameter +sample-dxf+
  (format nil "~{~A~%~}"
          '("0" "SECTION" "2" "HEADER"
            "9" "$ACADVER" "1" "AC1027"
            "9" "$HANDSEED" "5" "64"
            "9" "$CLAYER" "1" "WALLS"
            "0" "ENDSEC"
            "0" "SECTION" "2" "TABLES"
            "0" "TABLE" "2" "LAYER" "70" "1"
            "0" "LAYER" "5" "10" "2" "WALLS" "70" "0" "62" "7"
            "0" "ENDTAB"
            "0" "ENDSEC"
            "0" "SECTION" "2" "ENTITIES"
            "0" "LINE" "5" "20" "8" "WALLS"
            "10" "1.0" "20" "2.0" "30" "0.0"
            "11" "3.0" "21" "4.0" "31" "0.0"
            "0" "ENDSEC"
            "0" "EOF")))

(test dxf-reads-header-tables-entities
  (let ((d (with-input-from-string (s +sample-dxf+)
             (dxf-read-drawing-from-stream s))))
    ;; Header: $HANDSEED 0x64 = 100; $ACADVER -> version; $CLAYER var.
    (is (= 100 (drawing-handle-seed d)))
    (is (eq :ac1027 (drawing-version d)))
    (is (string= "WALLS" (drawing-variable d "CLAYER")))
    ;; Table: one LAYER record named WALLS.
    (let ((rec (find-table-record d :layer "WALLS")))
      (is (not (null rec)))
      (is (eql 7 (cdr (assoc 62 (table-record-dxf rec))))))
    ;; Entity: one LINE; points coalesced into (x y z).
    (is (= 1 (drawing-entity-count d)))
    (let* ((e (find-entity d "20"))
           (dxf (and e (entity-dxf e))))
      (is (not (null e)))
      (is (eq :line (entity-kind e)))
      (is (string= "WALLS" (cdr (assoc 8 dxf))))
      (is (equal '(1.0d0 2.0d0 0.0d0) (cdr (assoc 10 dxf))))
      (is (equal '(3.0d0 4.0d0 0.0d0) (cdr (assoc 11 dxf)))))))

;;; --- Round-trip through write then read --------------------------

(defun build-sample-drawing ()
  (let ((d (make-drawing :version :ac1027)))
    (ensure-drawing-variable d "CLAYER" :kind :string :value "0")
    (add-table-record d (make-symbol-table-record
                         :kind :layer :name "WALLS"
                         :data '((0 . "LAYER") (2 . "WALLS") (70 . 0) (62 . 1))))
    (add-entity d '((0 . "LINE") (8 . "0") (10 1.0d0 2.0d0 0.0d0)
                    (11 3.0d0 4.0d0 0.0d0)))
    (add-entity d '((0 . "CIRCLE") (8 . "WALLS") (10 5.0d0 6.0d0 0.0d0)
                    (40 . 2.5d0)))
    d))

(defun in-file-order (drawing)
  "The groups of the entities of DRAWING, as the writer puts them in a file."
  (let ((entities '()))
    (map-entities (lambda (entity)
                    (push (clautolisp.drawing::dxf-entity-groups (entity-dxf entity))
                          entities))
                  drawing)
    (nreverse entities)))

(test dxf-round-trip-preserves-entities-tables-seed
  (let* ((original (build-sample-drawing))
         (text (with-output-to-string (s)
                 (dxf-write-drawing-to-stream original s)))
         (restored (with-input-from-string (s text)
                     (dxf-read-drawing-from-stream s))))
    ;; Handle allocator preserved.
    (is (= (drawing-handle-seed original) (drawing-handle-seed restored)))
    ;; Entity count and per-entity data preserved (pure-form equalp).
    (is (= (drawing-entity-count original) (drawing-entity-count restored)))
    (is (equalp (in-file-order original) (in-file-order restored)))
    ;; Layer table record preserved.
    (let ((r (find-table-record restored :layer "WALLS")))
      (is (not (null r)))
      (is (eql 1 (cdr (assoc 62 (table-record-dxf r))))))
    ;; Header variable value preserved.
    (is (string= "0" (drawing-variable restored "CLAYER")))))

(test dxf-round-trip-keeps-handles-stable
  ;; The layer record added first takes handle 10 (table records share the
  ;; entities' handle space, cador-entget-subclass-layout-and-record-pointers
  ;; item 3); the entities follow.
  (let* ((original (build-sample-drawing))
         (e1 (entity-handle-string (find-entity original "11")))
         (text (with-output-to-string (s)
                 (dxf-write-drawing-to-stream original s)))
         (restored (with-input-from-string (s text)
                     (dxf-read-drawing-from-stream s))))
    (is (string= "11" e1))
    (is (equal "10" (symbol-table-record-id (find-table-record original :layer "WALLS"))))
    (is (equal "10" (symbol-table-record-id (find-table-record restored :layer "WALLS"))))
    (is (not (null (find-entity restored "11"))))     ; first entity
    (is (not (null (find-entity restored "12"))))))    ; second entity

;;; --- BLOCKS round-trip -------------------------------------------

(defun build-drawing-with-block ()
  (let ((d (make-drawing :version :ac1027)))
    (add-block d "MYBLOCK"
               '((0 . "BLOCK") (2 . "MYBLOCK") (70 . 0)
                 (10 0.0d0 0.0d0 0.0d0)))
    ;; one entity owned by the block, one in model space
    (add-entity d '((0 . "LINE") (8 . "0") (10 0.0d0 0.0d0 0.0d0)
                    (11 1.0d0 1.0d0 0.0d0))
                :block "MYBLOCK")
    (add-entity d '((0 . "CIRCLE") (8 . "0") (10 5.0d0 5.0d0 0.0d0)
                    (40 . 1.0d0)))
    d))

(test dxf-round-trip-preserves-blocks-and-ownership
  (let* ((original (build-drawing-with-block))
         (text (with-output-to-string (s)
                 (dxf-write-drawing-to-stream original s)))
         (restored (with-input-from-string (s text)
                     (dxf-read-drawing-from-stream s))))
    ;; The block definition survives.
    (is (not (null (find-block restored "MYBLOCK"))))
    (is (string= "MYBLOCK" (cdr (assoc 2 (find-block restored "MYBLOCK")))))
    ;; Exactly one entity is owned by the block; it is a LINE.
    (let ((owned (block-entities restored "MYBLOCK")))
      (is (= 1 (length owned)))
      (is (eq :line (entity-kind (first owned))))
      (is (string-equal "MYBLOCK" (entity-handle-block (first owned)))))
    ;; The model-space CIRCLE has no block owner.
    (is (= 2 (drawing-entity-count restored)))
    (let ((circle (find-if (lambda (e) (eq :circle (entity-kind e)))
                           (let (acc) (map-entities (lambda (e) (push e acc)) restored)
                                (nreverse acc)))))
      (is (not (null circle)))
      (is (null (entity-handle-block circle))))))

;;; --- OBJECTS (named-object dictionary) round-trip ----------------

(test dxf-round-trip-preserves-named-object-dictionary
  (let* ((original (make-drawing))
         (nod (drawing-dictionary original)))
    (dictionary-put nod "ACAD_GROUP" "2F")
    (dictionary-put nod "ACAD_LAYOUT" "1C")
    (let* ((text (with-output-to-string (s)
                   (dxf-write-drawing-to-stream original s)))
           (restored (with-input-from-string (s text)
                       (dxf-read-drawing-from-stream s)))
           (rnod (drawing-dictionary restored)))
      (is (string= "2F" (dictionary-get rnod "ACAD_GROUP")))
      (is (string= "1C" (dictionary-get rnod "ACAD_LAYOUT"))))))

(test dxf-reads-blocks-and-objects-from-literal
  (let* ((dxf (format nil "~{~A~%~}"
                      '("0" "SECTION" "2" "BLOCKS"
                        "0" "BLOCK" "5" "30" "2" "FRAME" "70" "0"
                        "10" "0.0" "20" "0.0" "30" "0.0"
                        "0" "LINE" "5" "31" "8" "0"
                        "10" "0.0" "20" "0.0" "30" "0.0"
                        "11" "1.0" "21" "0.0" "31" "0.0"
                        "0" "ENDBLK"
                        "0" "ENDSEC"
                        "0" "SECTION" "2" "OBJECTS"
                        "0" "DICTIONARY" "5" "C"
                        "3" "ACAD_MLINESTYLE" "350" "17"
                        "0" "ENDSEC"
                        "0" "EOF")))
         (d (with-input-from-string (s dxf) (dxf-read-drawing-from-stream s))))
    (is (not (null (find-block d "FRAME"))))
    (is (= 1 (length (block-entities d "FRAME"))))
    (is (string= "17" (dictionary-get (drawing-dictionary d) "ACAD_MLINESTYLE")))))

;;; --- Deep OBJECTS: nested dictionaries + xrecords ----------------

(test dxf-round-trip-preserves-nested-dictionaries
  (let* ((original (make-drawing))
         (nod (drawing-dictionary original))
         (sub (make-dictionary)))
    (dictionary-put sub "ENTRY1" "A1")
    (dictionary-put nod "ACAD_GROUP" "2F")    ; plain handle entry
    (dictionary-put nod "ACAD_LAYOUT" sub)    ; nested sub-dictionary
    (let* ((text (with-output-to-string (s) (dxf-write-drawing-to-stream original s)))
           (restored (with-input-from-string (s text) (dxf-read-drawing-from-stream s)))
           (rnod (drawing-dictionary restored)))
      (is (string= "2F" (dictionary-get rnod "ACAD_GROUP")))
      (let ((rsub (dictionary-get rnod "ACAD_LAYOUT")))
        (is (dictionary-p rsub))
        (is (string= "A1" (dictionary-get rsub "ENTRY1")))))))

(test dxf-round-trip-preserves-xrecords
  (let* ((original (make-drawing))
         (nod (drawing-dictionary original)))
    (add-object original "1A"
                '((0 . "XRECORD") (5 . "1A") (100 . "AcDbXrecord")
                  (1 . "schms-payload") (90 . 42)))
    (dictionary-put nod "SCHMS_DATA" "1A")
    (let* ((text (with-output-to-string (s) (dxf-write-drawing-to-stream original s)))
           (restored (with-input-from-string (s text) (dxf-read-drawing-from-stream s))))
      ;; The dictionary entry still points at the xrecord's handle.
      (is (string= "1A" (dictionary-get (drawing-dictionary restored) "SCHMS_DATA")))
      ;; The xrecord object itself round-trips, retrievable by handle.
      (let ((xr (find-object restored "1A")))
        (is (not (null xr)))
        (is (string= "schms-payload" (cdr (assoc 1 xr))))
        (is (eql 42 (cdr (assoc 90 xr))))))))

;;; --- Robustness: string values with embedded newlines ------------

(test dxf-reads-multiline-string-values
  ;; Some writers (e.g. libredwg's MTEXT output) emit a string value
  ;; that spans several physical lines instead of escaping the breaks.
  ;; The reader must re-join the continuation lines, not mistake them
  ;; for group codes.
  (let* ((dxf (format nil "~{~A~%~}"
                      '("0" "SECTION" "2" "ENTITIES"
                        "0" "MTEXT" "5" "2A"
                        "1" "first line"
                        "second line: reperes 1143, 1149"
                        "third line"
                        "8" "0"
                        "0" "ENDSEC" "0" "EOF")))
         (d (with-input-from-string (s dxf) (dxf-read-drawing-from-stream s)))
         (e (first (let (acc) (map-entities (lambda (x) (push x acc)) d) acc)))
         (text (cdr (assoc 1 (entity-dxf e)))))
    (is (eq :mtext (entity-kind e)))
    (is (search "first line" text))
    (is (search "second line: reperes 1143, 1149" text))
    (is (search "third line" text))
    ;; the group code 8 after the multiline value is still parsed
    (is (string= "0" (cdr (assoc 8 (entity-dxf e)))))))

;;; --- Binary DXF --------------------------------------------------

(test dxf-double-bit-codec-round-trips
  (dolist (x '(0.0d0 1.0d0 -1.0d0 2.5d0 0.5d0 100.0d0
               3.141592653589793d0 1234.5d0 1.0d300 -1.0d-300))
    (is (= x (bits->double (double->bits x))))))

(test the-parts-of-an-old-file-get-their-owner
  ;; release 12 names none, and a file may leave out the tables
  (uiop:with-temporary-file (:pathname p :type "dxf")
    (with-open-file (out p :direction :output :if-exists :supersede)
      (format out "~{~A~%~}"
              '("0" "SECTION" "2" "ENTITIES" "0" "POLYLINE" "8" "WALLS" "66" "1"
                "0" "VERTEX" "8" "WALLS" "10" "1.0" "20" "2.0" "0" "VERTEX" "8" "WALLS" "10" "3.0" "20" "2.0"
                "0" "SEQEND" "8" "WALLS" "0" "LINE" "8" "0" "10" "0.0" "20" "0.0" "11" "1.0" "21" "0.0"
                "0" "ENDSEC" "0" "EOF")))
    (let* ((drawing (read-drawing p)) (entities '()))
      (map-entities (lambda (entity) (push entity entities)) drawing)
      (destructuring-bind (head one two end line) (reverse entities)
        (dolist (part (list one two end))
          (is (equal (entity-handle-id head) (cdr (assoc 330 (entity-dxf part))))))
        (is (null (assoc 330 (entity-dxf line)))))
      (is (eql 7 (cdr (assoc 62 (symbol-table-record-data (find-table-record drawing :layer "WALLS")))))))))

(test dxf-binary-round-trip-via-file
  (uiop:with-temporary-file (:pathname p :type "dxf")
    (let ((original (build-drawing-with-block)))
      (write-drawing original p :format :dxf-binary)
      ;; The file is binary (begins with the sentinel) and reads back
      ;; with its format detected.
      (is (dxf-binary-file-p p))
      (let ((restored (read-drawing p)))
        (is (eq :dxf-binary (drawing-format restored)))
        (is (= (drawing-entity-count original) (drawing-entity-count restored)))
        (is (= (drawing-handle-seed original) (drawing-handle-seed restored)))
        (is (not (null (find-block restored "MYBLOCK"))))
        (is (= 1 (length (block-entities restored "MYBLOCK"))))
        ;; Entity data (incl. doubles and points) round-trips exactly.
        (is (equalp (in-file-order original) (in-file-order restored)))))))

(test dxf-ascii-and-binary-agree-on-content
  (uiop:with-temporary-file (:pathname pa :type "dxf")
    (uiop:with-temporary-file (:pathname pb :type "dxf")
      (let ((d (build-sample-drawing)))
        (write-drawing d pa :format :dxf-ascii)
        (write-drawing d pb :format :dxf-binary)
        (is (not (dxf-binary-file-p pa)))
        (is (dxf-binary-file-p pb))
        (let ((from-ascii (read-drawing pa))
              (from-binary (read-drawing pb))
              (entities (lambda (dr)
                          (let (acc) (map-entities (lambda (e) (push (entity-dxf e) acc)) dr)
                               (nreverse acc)))))
          (is (equalp (funcall entities from-ascii)
                      (funcall entities from-binary))))))))

;;; --- Dispatch integration (probe + read/write via the registry) --

(test dxf-registered-on-the-format-dispatch
  (is (eq :dxf-ascii (probe-drawing-format "/tmp/plan.dxf")))
  (is (not (null (find-drawing-codec :dxf-ascii)))))

;;; --- Header variables a reader can actually take -------------------
;;;
;;; dwg-write-rejects-a-drawing-built-in-memory. Two header defects made
;;; libredwg refuse every DXF a clautolisp session produced, while a
;;; drawing READ from a DWG round-tripped -- because a parsed drawing's
;;; sysvars come from the file, where they are already DXF-shaped.

(test dxf-header-writes-acadver-once-and-as-the-format-version
  "$ACADVER is the FILE FORMAT version in a DXF header. As a sysvar it is
the PRODUCT version -- \"24.1s (LMS Tech)\" on AutoCAD, clautolisp's own
version here -- so the sysvar pass must not emit it a second time: DXF
has one slot per variable and the last one wins, which replaced AC1027
with something no reader accepts (libredwg: DWG_ERR_INVALIDDWG)."
  (let ((d (make-drawing :version :ac1027)))
    (ensure-drawing-variable d "ACADVER" :kind :string :value "2.2.99")
    (ensure-drawing-variable d "HANDSEED" :kind :string :value "ZZZ")
    (let* ((text (with-output-to-string (s) (dxf-write-drawing-to-stream d s)))
           (count 0) (start 0))
      (loop for pos = (search "$ACADVER" text :start2 start)
            while pos do (incf count) (setf start (1+ pos)))
      (is (= 1 count) "exactly one $ACADVER, got ~D" count)
      (is (search "AC1027" text) "the format version must be written")
      (is (not (search "2.2.99" text))
          "the PRODUCT version must not reach the header")
      ;; Same reasoning for HANDSEED, which was already excluded.
      (let ((seeds 0) (from 0))
        (loop for pos = (search "$HANDSEED" text :start2 from)
              while pos do (incf seeds) (setf from (1+ pos)))
        (is (= 1 seeds) "exactly one $HANDSEED, got ~D" seeds)))))

(test dxf-header-has-only-header-variables
  "AutoCAD refuses a file whose header has a variable it does not know with a value it
does not expect, or a variable it knows with another group code. See
deferred-dxf-header-only-header-variables."
  (let ((d (make-drawing :version :ac1027)))
    (loop for (name kind value) in '(("CMPDIFFLIMIT" :integer 10000000)
                                     ("3DDWFPREC" :real 2.0d0)
                                     ("LTSCALE" :real 2.5d0)
                                     ("LUPREC" :short 4)
                                     ("LIMMAX" :point (12.0d0 9.0d0))
                                     ;; not of the type of the variable
                                     ("DIMSCALE" :string "one"))
          do (ensure-drawing-variable d name :kind kind :value value))
    (let ((text (with-output-to-string (s) (dxf-write-drawing-to-stream d s))))
      (is (not (search "$CMPDIFFLIMIT" text)))
      (is (not (search "$DIMSCALE" text)))
      (loop for expected in '("$3DDWFPREC~%40~%2.0" "$LTSCALE~%40~%2.5" "$LUPREC~%70~%4"
                              "$LIMMAX~%10~%12.0~%20~%9.0~%")
            do (is (search (format nil expected) text) "~A" expected)))))

;;; --- Entities name their owner -------------------------------------
;;;
;;; dwg-round-trip-loses-entities. An entity in a DXF belongs to a block
;;; record -- model space is the record named "*Model_Space" -- and says
;;; so with group 330. libredwg SILENTLY DROPS an entity that does not,
;;; or whose owner handle does not resolve: a LINE written without it came
;;; back from a DWG round trip as nothing, with rc 0. The 100 AcDbEntity /
;;; AcDbLine subclass markers turned out not to matter; the owner does.

(test dxf-entities-carry-their-owner-block-record
  "A model-space entity is written with (330 . H) where H is the handle of
the *Model_Space BLOCK_RECORD, and the record is written WITH that handle
-- so the reference resolves. The handle is allocated when the record has
none, which is what a from-scratch drawing has, and it lands AFTER the
record's (0 . \"BLOCK_RECORD\") marker, because a DXF object must begin
with its type."
  (let ((d (make-drawing :version :ac1027)))
    (add-table-record d (make-symbol-table-record
                         :kind :block-record :name "*Model_Space"
                         :data (list (cons 0 "BLOCK_RECORD")
                                     (cons 2 "*Model_Space"))))
    (add-entity d (list (cons 0 "LINE") (cons 8 "0")
                        (cons 10 0.0d0) (cons 20 0.0d0) (cons 30 0.0d0)
                        (cons 11 1.0d0) (cons 21 1.0d0) (cons 31 0.0d0)))
    (let* ((text (with-output-to-string (s) (dxf-write-drawing-to-stream d s)))
           (record (find-table-record d :block-record "*Model_Space"))
           (handle (cdr (assoc 5 (symbol-table-record-data record)))))
      (is (stringp handle) "the record must have been given a handle")
      ;; The record's data starts with its type, then the handle.
      (is (= 0 (car (first (symbol-table-record-data record))))
          "the (0 . type) pair must stay first: ~S"
          (subseq (symbol-table-record-data record) 0 2))
      (is (= 5 (car (second (symbol-table-record-data record)))))
      ;; The entity names it.
      (let* ((pos (search (format nil "~%LINE~%") text))
             (window (and pos (subseq text pos (min (length text) (+ pos 120))))))
        (is (not (null pos)) "the LINE must be written")
        (is (search (format nil "~%330~%~A~%" handle) window)
            "the entity must name the owner handle ~S: ~S" handle window))
      ;; And the record itself carries that handle, so the reference resolves.
      (is (search (format nil "~%5~%~A~%" handle) text)))))

(test dxf-writer-names-the-owner-of-a-hatch-made-from-an-entity
  "The 330 of the entity a boundary was made from is no owner."
  (let* ((drawing (make-drawing))
         (hatch (add-entity drawing (list (cons 0 "HATCH") (cons 100 "AcDbEntity") (cons 8 "0")
                                          (cons 100 "AcDbHatch") (cons 2 "SOLID") (cons 97 1)
                                          (cons 330 "1B")))))
    (add-table-record drawing (make-symbol-table-record
                               :kind :block-record :name "*Model_Space"
                               :data (list (cons 0 "BLOCK_RECORD") (cons 5 "1F")
                                           (cons 2 "*Model_Space"))))
    (let* ((data (clautolisp.drawing::dxf-entity-data-with-owner drawing hatch))
           (owners (remove 330 data :key #'car :test-not #'eql)))
      (is (= 2 (length owners)))
      (is (< (position (first owners) data) (position 100 data :key #'car)))
      (is (equal "1B" (cdr (second owners)))))))

(test dxf-entities-keep-an-owner-they-already-have
  "An entity that already carries a 330 keeps it: a drawing read from a
file has real owners, and the writer must not overwrite them with model
space."
  (let ((d (make-drawing :version :ac1027)))
    (add-table-record d (make-symbol-table-record
                         :kind :block-record :name "*Model_Space"
                         :data (list (cons 0 "BLOCK_RECORD") (cons 5 "1F")
                                     (cons 2 "*Model_Space"))))
    (add-entity d (list (cons 0 "LINE") (cons 8 "0") (cons 330 "ABC")
                        (cons 10 0.0d0) (cons 20 0.0d0) (cons 30 0.0d0)
                        (cons 11 1.0d0) (cons 21 1.0d0) (cons 31 0.0d0)))
    (let ((text (with-output-to-string (s) (dxf-write-drawing-to-stream d s))))
      (is (search (format nil "~%330~%ABC~%") text)
          "the entity's own owner must survive")
      ;; the BLOCK of the model space has it
      (is (not (search (format nil "~%330~%1F~%") text
                       :start2 (search (format nil "~%LINE~%") text)))
          "and must not be replaced by model space"))))

;;; --- The order that AutoCAD wants ----------------------------------
;;;
;;; deferred-dxf-header-only-header-variables: what a file needs for AutoCAD 2022 to
;;; open it, each found by one of its refusals.

(defun %file-objects (drawing)
  "What the file of DRAWING says after the header: lists of (CODE . TEXT)."
  (let ((objects '())
        (lines (with-input-from-string
                   (in (with-output-to-string (out) (dxf-write-drawing-to-stream drawing out)))
                 (loop for line = (read-line in nil) while line
                       collect (string-trim " " line)))))
    (loop for (code value) on lines by #'cddr
          do (when (equal code "0") (push '() objects))
             (push (cons (parse-integer code) value) (first objects)))
    (reverse (mapcar #'reverse objects))))

(defun %objects-of-type (type objects)
  (remove type objects :key #'cdar :test-not #'equal))

(defun %written (groups)
  (clautolisp.drawing::dxf-entity-groups groups))

(test dxf-groups-follow-the-marker-of-their-class
  ;; no marker
  (is (equal '((0 . "LINE") (5 . "1A") (330 . "10") (100 . "AcDbEntity") (8 . "0") (62 . 1)
               (100 . "AcDbLine") (10 0 0 0) (11 1 1 0) (-3 ("APP" (1000 . "x"))))
             (%written '((0 . "LINE") (5 . "1A") (10 0 0 0) (330 . "10") (11 1 1 0) (62 . 1)
                         (-3 ("APP" (1000 . "x")))))))
  ;; all the markers first, or last
  (dolist (data '(((0 . "ARC") (100 . "AcDbEntity") (100 . "AcDbCircle") (100 . "AcDbArc")
                   (8 . "A") (10 0 0 0) (40 . 2) (50 . 0) (51 . 1))
                  ((0 . "ARC") (8 . "A") (10 0 0 0) (40 . 2) (50 . 0) (51 . 1)
                   (100 . "AcDbEntity") (100 . "AcDbCircle") (100 . "AcDbArc"))))
    (is (equal '((0 . "ARC") (100 . "AcDbEntity") (8 . "A")
                 (100 . "AcDbCircle") (10 0 0 0) (40 . 2) (100 . "AcDbArc") (50 . 0) (51 . 1))
               (%written data))))
  ;; the markers in their place: only the layer moves; 92 is the hatch's
  (is (equal '((0 . "HATCH") (100 . "AcDbEntity") (8 . "A") (92 . 7)
               (100 . "AcDbHatch") (2 . "SOLID") (92 . 3) (330 . "1B"))
             (%written '((0 . "HATCH") (92 . 7) (100 . "AcDbEntity") (100 . "AcDbHatch") (8 . "A")
                         (2 . "SOLID") (92 . 3) (330 . "1B")))))
  ;; ENTMAKE says 2D of every vertex: the Z was lost
  (is (equal '((0 . "VERTEX") (100 . "AcDbEntity") (8 . "0") (100 . "AcDbVertex")
               (100 . "AcDb3dPolylineVertex") (10 4 0 5) (70 . 32))
             (%written '((0 . "VERTEX") (100 . "AcDbEntity") (100 . "AcDbVertex")
                         (100 . "AcDb2dVertex") (10 4 0 5) (70 . 32)))))
  ;; what is written once is left as it is
  (dolist (data '(((0 . "LINE") (10 0 0 0) (11 1 1 0) (39 . 2) (8 . "0"))
                  ((0 . "TEXT") (10 0 0 0) (40 . 2) (1 . "a") (72 . 1) (73 . 2) (11 1 1 0))
                  ((0 . "ATTRIB") (10 0 0 0) (40 . 2) (1 . "a") (2 . "T") (70 . 0) (330 . "9"))))
    (is (equal (%written data) (%written (%written data))))))

(test dxf-tables-and-blocks-as-autocad-wants-them
  (let ((d (make-drawing :version :ac1027)))
    (loop for (name handle) in '(("*Model_Space" "10") ("*Paper_Space" "11") ("Door" "12"))
          do (add-table-record
              d (make-symbol-table-record
                 :kind :block-record :name name
                 :data (list (cons 0 "BLOCK_RECORD") (cons 5 handle) (cons 2 name)))))
    (add-table-record d (make-symbol-table-record
                         :kind :layer :name "Walls"
                         :data '((0 . "LAYER") (2 . "Walls") (70 . 0) (62 . 1))))
    (add-entity d '((0 . "LINE") (10 0d0 0d0 0d0) (11 1d0 0d0 0d0)))
    (add-entity d '((0 . "CIRCLE") (10 0d0 0d0 0d0) (40 . 1d0)) :block "*Paper_Space")
    (add-entity d '((0 . "POINT") (10 0d0 0d0 0d0)) :block "Door")
    (clautolisp.drawing:ensure-root-dictionary d)
    (let* ((objects (%file-objects d))
           (tables (%objects-of-type "TABLE" objects))
           (handles (loop for object in objects
                          unless (equal "SECTION" (cdar object))
                            collect (cdr (or (assoc 105 object) (assoc 5 object))))))
      ;; every table, with a handle and an owner
      (is (equal '("VPORT" "LTYPE" "LAYER" "STYLE" "VIEW" "UCS" "APPID" "DIMSTYLE"
                   "BLOCK_RECORD")
                 (mapcar (lambda (table) (cdr (assoc 2 table))) tables)))
      (is (every (lambda (table) (and (assoc 5 table) (equal "0" (cdr (assoc 330 table)))))
                 tables))
      ;; no handle twice
      (let ((given (remove nil handles)))
        (is (= (length given) (length (remove-duplicates given :test #'equal)))))
      ;; a layer has a plot style, that is there
      (let* ((layer (first (%objects-of-type "LAYER" objects)))
             (style (cdr (assoc 390 layer))))
        (is (equal style (cdr (assoc 5 (first (%objects-of-type "ACDBPLACEHOLDER" objects)))))))
      ;; a BLOCK for each record, in the order of the table, and the entities of the
      ;; spaces out of them
      (let ((names (mapcar (lambda (record) (cdr (assoc 2 record)))
                           (%objects-of-type "BLOCK_RECORD" objects)))
            (types (mapcar #'cdar (member "BLOCK" objects :key #'cdar :test #'equal))))
        (is (null (set-exclusive-or names '("*Model_Space" "*Paper_Space" "Door")
                                    :test #'equal)))
        (is (equal names (mapcar (lambda (block) (cdr (assoc 2 block)))
                                 (%objects-of-type "BLOCK" objects))))
        (is (equal (append (loop for name in names
                                 append (if (equal name "Door")
                                            '("BLOCK" "POINT" "ENDBLK")
                                            '("BLOCK" "ENDBLK")))
                           '("ENDSEC" "SECTION" "LINE" "CIRCLE"))
                   (subseq types 0 11))))
      (let ((circle (first (%objects-of-type "CIRCLE" objects))))
        (is (equal "1" (cdr (assoc 67 circle))))
        (is (equal "11" (cdr (assoc 330 circle))))))
    ;; and the paper space keeps its entity
    (let ((restored (with-input-from-string
                        (in (with-output-to-string (out) (dxf-write-drawing-to-stream d out)))
                      (dxf-read-drawing-from-stream in))))
      (is (= 1 (length (block-entities restored "*Paper_Space"))))
      (is (= 1 (length (block-entities restored "Door"))))
      ;; written again, the file has the same objects
      (is (equal (mapcar #'cdar (%file-objects d)) (mapcar #'cdar (%file-objects restored)))))))

;;; Without its CLASS AutoCAD 2022 leaves an image or a wipeout out of the drawing (2026-12-25).
(test classes-of-images-and-wipeouts-are-in-a-dxf-file
  (let ((d (make-drawing :version :ac1027)))
    (dolist (type '("IMAGE" "WIPEOUT" "WIPEOUT" "LINE" "MULTILEADER"))
      (add-entity d (list (cons 0 type) (cons 10 (list 0d0 0d0 0d0)))))
    (let ((classes (%objects-of-type "CLASS" (%file-objects d))))
      (is (equal '(("IMAGE" "AcDbRasterImage" "ISM" "1" "1") ("MULTILEADER" "AcDbMLeader" "ACDB_MLEADER_CLASS" "1" "1")
                   ("WIPEOUT" "AcDbWipeout" "WipeOut" "2" "1"))
                 (sort (loop for class in classes
                             collect (mapcar (lambda (code) (cdr (assoc code class))) '(1 2 3 91 281)))
                       #'string< :key #'first))))))

;;; probes/sunset/probe-sections-8.lsp and a DXF file of AutoCAD 2022
(test sections-in-a-dxf-file
  (let ((d (make-drawing :version :ac1032)))
    (add-entity d '((0 . "SECTIONOBJECT") (62 . 3) (100 . "AcDbSection") (90 . 1) (91 . 4) (1 . "A") (10 0d0 0d0 1d0) (40 . 5d0) (41 . 5d0)
                    (70 . 70) (62 . 9) (92 . 2) (11 0d0 0d0 0d0) (11 9d0 0d0 0d0) (93 . 0)))
    (add-entity d '((0 . "LINE") (10 0d0 0d0 0d0) (11 1d0 0d0 0d0)))
    (let ((section (first (%objects-of-type "SECTIONOBJECT" (%file-objects d)))))
      ;; the colour of the section is with the common groups, that of its indicator in its class
      (is (equal '("8" "62" "100" "90") (let ((codes (mapcar #'princ-to-string (mapcar #'car section)))) (subseq (member "8" codes :test #'equal) 0 4))))
      (is (equal '("70" "62" "92") (let ((codes (mapcar #'princ-to-string (mapcar #'car section)))) (subseq (member "70" codes :test #'equal) 0 3)))))
    (is (equal '("AcDbSection") (loop for class in (%objects-of-type "CLASS" (%file-objects d))
                                      when (equal "SECTIONOBJECT" (cdr (assoc 1 class))) collect (cdr (assoc 2 class)))))
    ;; what the DWG converter does not know stays out, with its class
    (let* ((clautolisp.drawing:*dxf-types-left-out* '("SECTIONOBJECT")) (objects (%file-objects d)))
      (is (null (%objects-of-type "SECTIONOBJECT" objects)))
      (is (= 1 (length (%objects-of-type "LINE" objects))))
      (is (notany (lambda (class) (equal "SECTIONOBJECT" (cdr (assoc 1 class)))) (%objects-of-type "CLASS" objects))))))

;;; --- version output (drawing-codec-version-output.issue) ----------
;;; The writers honour the requested version: it becomes the file's
;;; $ACADVER, which a round-trip reads back into drawing-version.

(test dxf-write-honors-requested-version
  (let ((d (build-sample-drawing)))               ; own version :ac1027
    (uiop:with-temporary-file (:pathname p :type "dxf")
      (dxf-write-drawing d p :version :ac1032)     ; DWG 2018
      (is (eq :ac1032 (drawing-version (dxf-read-drawing p))))
      (is (search "AC1032" (uiop:read-file-string p))))
    ;; With no explicit version the drawing's own version is used.
    (uiop:with-temporary-file (:pathname p :type "dxf")
      (dxf-write-drawing d p)
      (is (eq :ac1027 (drawing-version (dxf-read-drawing p)))))))

(test dxf-binary-write-honors-requested-version
  (let ((d (build-sample-drawing)))
    (uiop:with-temporary-file (:pathname p :type "dxf")
      (dxf-write-binary-drawing d p :version :ac1024) ; DWG 2010
      (with-open-file (s p :element-type '(unsigned-byte 8))
        (is (eq :ac1024 (drawing-version (dxf-read-binary-drawing-from-stream s))))))))

(test dxf-acadver-string-validates-version
  ;; An accepted version keyword -> its $ACADVER string; a bad one and a
  ;; string are handled without erroring.
  (is (string= "AC1032" (clautolisp.drawing::%dxf-acadver-string :ac1032)))
  (is (string= "AC1027" (clautolisp.drawing::%dxf-acadver-string :ac1027)))
  (is (string= "AC1027" (clautolisp.drawing::%dxf-acadver-string :bogus)))
  (is (string= "AC1027" (clautolisp.drawing::%dxf-acadver-string nil)))
  (is (string= "AC1015" (clautolisp.drawing::%dxf-acadver-string "ac1015"))))

;;; --- Angle units (dxf-file-angle-units.issue) -----------------------
;;; A DXF file stores entity angles in DEGREES; entget reports them in
;;; RADIANS. The codec converts per entity type, on read and on write.

(defun %angle-close-p (a b)
  (and (realp a) (realp b) (< (abs (- a b)) 1d-9)))

(defun %entities-by-type (drawing)
  "Model-space entities of DRAWING as an alist type -> entity data."
  (let ((acc '()))
    (map-entities (lambda (e)
                    (unless (entity-handle-block e)
                      (push (cons (cdr (assoc 0 (entity-dxf e))) (entity-dxf e)) acc)))
                  drawing)
    (nreverse acc)))

(defparameter +angle-sample-dxf+
  (format nil "~{~A~%~}"
          '("0" "SECTION" "2" "BLOCKS"
            "0" "BLOCK" "5" "30" "2" "TAG" "70" "0"
            "10" "0.0" "20" "0.0" "30" "0.0"
            "0" "TEXT" "5" "31" "8" "0"
            "10" "0.0" "20" "0.0" "30" "0.0" "40" "1.0" "1" "IN-BLOCK"
            "50" "180.0"
            "0" "ENDBLK"
            "0" "ENDSEC"
            "0" "SECTION" "2" "ENTITIES"
            "0" "ARC" "5" "2A" "8" "0"
            "10" "0.0" "20" "0.0" "30" "0.0" "40" "10.0"
            "50" "0.0" "51" "90.0"
            "0" "TEXT" "5" "2B" "8" "0"
            "10" "1.0" "20" "2.0" "30" "0.0" "40" "2.5" "1" "HELLO"
            "50" "45.0" "51" "15.0"
            "0" "INSERT" "5" "2C" "8" "0" "2" "TAG"
            "10" "5.0" "20" "5.0" "30" "0.0"
            "50" "30.0"
            "0" "ELLIPSE" "5" "2D" "8" "0"
            "10" "0.0" "20" "0.0" "30" "0.0"
            "11" "4.0" "21" "0.0" "31" "0.0" "40" "0.5"
            "41" "0.0" "42" "3.141592653589793"
            "0" "ENDSEC"
            "0" "EOF")))

(test dxf-read-converts-file-degrees-to-radians
  "A vendor DXF says ARC 0..90, TEXT rotation 45 / oblique 15, INSERT
rotation 30 -- in DEGREES. entget must see radians. ELLIPSE 41/42 are
parameters (radians in the file too) and must not be touched."
  (let* ((d (with-input-from-string (s +angle-sample-dxf+)
              (dxf-read-drawing-from-stream s)))
         (by-type (%entities-by-type d))
         (arc (cdr (assoc "ARC" by-type :test #'equal)))
         (text (cdr (assoc "TEXT" by-type :test #'equal)))
         (insert (cdr (assoc "INSERT" by-type :test #'equal)))
         (ellipse (cdr (assoc "ELLIPSE" by-type :test #'equal))))
    (is (%angle-close-p 0d0 (cdr (assoc 50 arc))))
    (is (%angle-close-p (/ pi 2) (cdr (assoc 51 arc)))
        "ARC end angle 90 deg must read as pi/2, got ~S" (cdr (assoc 51 arc)))
    (is (%angle-close-p (/ pi 4) (cdr (assoc 50 text)))
        "TEXT rotation 45 deg must read as pi/4, got ~S" (cdr (assoc 50 text)))
    (is (%angle-close-p (/ pi 12) (cdr (assoc 51 text))))
    (is (%angle-close-p (/ pi 6) (cdr (assoc 50 insert)))
        "INSERT rotation 30 deg must read as pi/6, got ~S" (cdr (assoc 50 insert)))
    (is (%angle-close-p pi (cdr (assoc 42 ellipse)))
        "ELLIPSE 42 is a parameter, already radians: ~S" (cdr (assoc 42 ellipse)))
    ;; Block-owned entities are converted too.
    (let ((owned (first (block-entities d "TAG"))))
      (is (not (null owned)))
      (is (%angle-close-p pi (cdr (assoc 50 (entity-dxf owned))))))))

(defun %dxf-value-after (text code-line start-marker)
  "The value line following the first CODE-LINE group after START-MARKER
in the ASCII DXF TEXT, parsed as a double."
  (let* ((from (search start-marker text))
         (pos (and from (search (format nil "~%~A~%" code-line) text :start2 from))))
    (when pos
      (let* ((vstart (+ pos (length code-line) 2))
             (vend (position #\Newline text :start vstart)))
        (let ((*read-default-float-format* 'double-float))
          (coerce (read-from-string (subseq text vstart vend)) 'double-float))))))

(test dxf-write-emits-degrees
  "An ARC of 0..pi/2 in entget units is written as 0 and 90 in the file,
which is what AutoCAD / BricsCAD read; a lone LWPOLYLINE bulge 42 is not
an angle and is written unchanged."
  (let ((d (make-drawing :version :ac1027)))
    (add-entity d (list (cons 0 "ARC") (cons 8 "0") (list 10 0d0 0d0 0d0)
                        (cons 40 10d0) (cons 50 0d0) (cons 51 (/ pi 2))))
    (add-entity d (list (cons 0 "LWPOLYLINE") (cons 8 "0") (cons 90 2) (cons 70 0)
                        (list 10 0d0 0d0) (cons 42 1d0) (list 10 1d0 0d0)))
    (let ((text (with-output-to-string (s) (dxf-write-drawing-to-stream d s))))
      (let ((start (%dxf-value-after text "50" (format nil "~%ARC~%")))
            (end (%dxf-value-after text "51" (format nil "~%ARC~%"))))
        (is (%angle-close-p 0d0 start) "ARC 50 in the file: ~S" start)
        (is (%angle-close-p 90d0 end) "ARC 51 in the file must be 90: ~S" end))
      (is (%angle-close-p 1d0 (%dxf-value-after text "42" (format nil "~%LWPOLYLINE~%")))))))

(test dxf-mtext-rotation-is-the-direction-in-the-file
  "MTEXT, as AutoCAD 2022 and BricsCAD V25 / V26 do it (dxf-angles probe,
MR !472): the file carries the rotation as the 11 direction only, entget as
50. Reading an 11-only MTEXT derives 50; writing one with an 11 leaves 50 out."
  (let* ((text (format nil "0~%SECTION~%2~%ENTITIES~%0~%MTEXT~%5~%2A~%8~%0~%10~%0.0~%20~%0.0~%30~%0.0~%40~%1.0~%1~%x~%11~%0.5~%21~%0.8660254037844386~%31~%0.0~%0~%ENDSEC~%0~%EOF~%"))
         (d (with-input-from-string (s text) (dxf-read-drawing-from-stream s)))
         (mtext (cdr (assoc "MTEXT" (%entities-by-type d) :test #'equal))))
    (is (%angle-close-p (/ pi 3) (cdr (assoc 50 mtext)))
        "an 11-only MTEXT must load with (50 . pi/3): ~S" (assoc 50 mtext))
    (let ((out (with-output-to-string (s) (dxf-write-drawing-to-stream d s))))
      (let* ((from (search (format nil "~%MTEXT~%") out))
             (to (and from (search (format nil "~%0~%") out :start2 (1+ from))))
             (entity (and from (subseq out from to))))
        (is (and entity (not (search (format nil "~%50~%") entity)))
            "an MTEXT with an 11 direction is written without 50: ~S" entity))
      (is (%angle-close-p 0.5d0 (%dxf-value-after out "11" (format nil "~%MTEXT~%")))))))

(test dxf-angle-round-trip
  "Write then read: the entget angles come back (to rounding)."
  (let ((d (make-drawing :version :ac1027)))
    (add-entity d (list (cons 0 "ARC") (cons 8 "0") (list 10 0d0 0d0 0d0)
                        (cons 40 10d0) (cons 50 (/ pi 3)) (cons 51 (* 1.5d0 pi))))
    (add-entity d (list (cons 0 "INSERT") (cons 8 "0") (cons 2 "X")
                        (list 10 0d0 0d0 0d0) (cons 50 0.7d0)))
    (let* ((text (with-output-to-string (s) (dxf-write-drawing-to-stream d s)))
           (restored (with-input-from-string (s text) (dxf-read-drawing-from-stream s)))
           (by-type (%entities-by-type restored))
           (arc (cdr (assoc "ARC" by-type :test #'equal)))
           (insert (cdr (assoc "INSERT" by-type :test #'equal))))
      (is (%angle-close-p (/ pi 3) (cdr (assoc 50 arc))))
      (is (%angle-close-p (* 1.5d0 pi) (cdr (assoc 51 arc))))
      (is (%angle-close-p 0.7d0 (cdr (assoc 50 insert))))
      ;; The source drawing's data is not mutated by the writer.
      (let ((src (cdr (assoc "ARC" (%entities-by-type d) :test #'equal))))
        (is (%angle-close-p (* 1.5d0 pi) (cdr (assoc 51 src))))))))

(test dxf-mtext-column-heights-are-not-angles
  "MTEXT reuses 50 for column heights after its 75/76 column data; only a
rotation 50 BEFORE that is an angle."
  (let ((data '((0 . "MTEXT") (50 . 90d0) (75 . 2) (76 . 2) (50 . 3d0) (50 . 4d0))))
    (let ((out (clautolisp.drawing::dxf-entity-from-file data)))
      (is (%angle-close-p (/ pi 2) (cdr (second out))))
      (is (equal '((75 . 2) (76 . 2) (50 . 3d0) (50 . 4d0)) (cddr out))))))

;;; --- Angle units: HATCH, VIEWPORT, table records ------------------
;;; (dxf-angle-units-hatch-viewport-tables.issue) Group codes 50-58 are
;;; angles: degrees in the DXF file, radians through AutoLISP. HATCH
;;; repeats them (boundary arc / elliptic-arc edges 50/51, one 53 per
;;; pattern line), so every occurrence is converted there.

(defparameter +hatch-viewport-angle-dxf+
  (format nil "~{~A~%~}"
          '("0" "SECTION" "2" "TABLES"
            "0" "TABLE" "2" "VPORT" "70" "1"
            "0" "VPORT" "5" "40" "2" "*ACTIVE" "70" "0"
            "10" "0.0" "20" "0.0" "11" "1.0" "21" "1.0"
            "50" "15.0" "51" "30.0" "75" "0" "76" "0"
            "0" "ENDTAB"
            "0" "TABLE" "2" "VIEW" "70" "1"
            "0" "VIEW" "5" "41" "2" "V1" "70" "0" "40" "10.0"
            "10" "0.0" "20" "0.0" "41" "10.0"
            "50" "45.0"
            "0" "ENDTAB"
            "0" "TABLE" "2" "STYLE" "70" "1"
            "0" "STYLE" "5" "42" "2" "SLANT" "70" "0" "40" "0.0" "41" "1.0"
            "50" "15.0" "71" "0" "42" "2.5" "3" "txt"
            "0" "ENDTAB"
            "0" "ENDSEC"
            "0" "SECTION" "2" "ENTITIES"
            "0" "HATCH" "5" "50" "8" "0"
            "10" "0.0" "20" "0.0" "30" "0.0"
            "2" "ANSI31" "70" "0" "71" "0" "91" "1"
            "92" "1" "93" "3"
            "72" "1" "10" "0.0" "20" "0.0" "11" "10.0" "21" "0.0"
            "72" "2" "10" "0.0" "20" "0.0" "40" "10.0"
            "50" "0.0" "51" "90.0" "73" "1"
            "72" "3" "10" "0.0" "20" "0.0" "11" "10.0" "21" "0.0" "40" "0.5"
            "50" "90.0" "51" "180.0" "73" "1"
            "97" "0"
            "75" "0" "76" "1" "52" "30.0" "41" "1.0" "77" "0" "78" "2"
            "53" "75.0" "43" "0.0" "44" "0.0" "45" "-2.2" "46" "2.2" "79" "0"
            "53" "165.0" "43" "0.0" "44" "0.0" "45" "-2.2" "46" "2.2" "79" "2"
            "49" "1.0" "49" "-0.5"
            "98" "0"
            "0" "VIEWPORT" "5" "51" "8" "0"
            "10" "5.0" "20" "5.0" "30" "0.0" "40" "10.0" "41" "8.0"
            "68" "1" "69" "2" "45" "8.0"
            "50" "10.0" "51" "20.0" "72" "100"
            "0" "ENDSEC"
            "0" "EOF")))

(defun %all-values (code data)
  (loop for pair in data when (eql (car pair) code) collect (cdr pair)))

(test dxf-read-converts-hatch-and-viewport-angles
  "HATCH 52 (pattern angle), every 53 (pattern line angle) and the 50/51
of each arc / elliptic-arc boundary edge, VIEWPORT 50/51: degrees in the
file, radians in entget. Lengths (40 radius, 41 scale, 45/46 offsets,
49 dashes) are not touched."
  (let* ((d (with-input-from-string (s +hatch-viewport-angle-dxf+)
              (dxf-read-drawing-from-stream s)))
         (by-type (%entities-by-type d))
         (hatch (cdr (assoc "HATCH" by-type :test #'equal)))
         (viewport (cdr (assoc "VIEWPORT" by-type :test #'equal))))
    (is (%angle-close-p (/ pi 6) (cdr (assoc 52 hatch)))
        "HATCH 52 = 30 deg must read as pi/6, got ~S" (cdr (assoc 52 hatch)))
    (let ((l53 (%all-values 53 hatch)))
      (is (= 2 (length l53)))
      (is (%angle-close-p (* 5/12 pi) (first l53)) "first 53: ~S" (first l53))
      (is (%angle-close-p (* 11/12 pi) (second l53)) "second 53: ~S" (second l53)))
    (let ((l50 (%all-values 50 hatch))
          (l51 (%all-values 51 hatch)))
      (is (= 2 (length l50)))
      (is (%angle-close-p 0d0 (first l50)))
      (is (%angle-close-p (/ pi 2) (first l51))
          "arc edge end 90 deg must read as pi/2, got ~S" (first l51))
      (is (%angle-close-p (/ pi 2) (second l50))
          "elliptic edge start 90 deg must read as pi/2, got ~S" (second l50))
      (is (%angle-close-p pi (second l51))))
    (is (equal '(10.0d0 0.5d0) (mapcar (lambda (x) (coerce x 'double-float))
                                       (%all-values 40 hatch))))
    (is (%angle-close-p 1d0 (cdr (assoc 41 hatch))))
    (is (equal '(1.0d0 -0.5d0) (mapcar (lambda (x) (coerce x 'double-float))
                                        (%all-values 49 hatch))))
    (is (%angle-close-p (/ pi 18) (cdr (assoc 50 viewport))))
    (is (%angle-close-p (/ pi 9) (cdr (assoc 51 viewport)))
        "VIEWPORT 51 = 20 deg must read as pi/9, got ~S" (cdr (assoc 51 viewport)))))

(test dxf-read-converts-table-record-angles
  "tblsearch shows table records as stored: VPORT 50/51, VIEW 50 and
STYLE 50 must be radians there, as on the vendors."
  (let* ((d (with-input-from-string (s +hatch-viewport-angle-dxf+)
              (dxf-read-drawing-from-stream s)))
         (vport (symbol-table-record-data (find-table-record d :vport "*ACTIVE")))
         (view (symbol-table-record-data (find-table-record d :view "V1")))
         (style (symbol-table-record-data (find-table-record d :style "SLANT"))))
    (is (%angle-close-p (/ pi 12) (cdr (assoc 50 vport)))
        "VPORT 50 = 15 deg must read as pi/12, got ~S" (cdr (assoc 50 vport)))
    (is (%angle-close-p (/ pi 6) (cdr (assoc 51 vport))))
    (is (%angle-close-p (/ pi 4) (cdr (assoc 50 view))))
    (is (%angle-close-p (/ pi 12) (cdr (assoc 50 style))))
    (is (%angle-close-p 2.5d0 (cdr (assoc 42 style))))))

(defun %cador-like-hatch ()
  "A HATCH as cador's HATCH command builds it: every angle in radians."
  (list (cons 0 "HATCH") (cons 8 "0") (list 10 0d0 0d0 0d0)
        (cons 2 "ANSI31") (cons 70 0) (cons 71 0) (cons 91 1)
        (cons 92 1) (cons 93 1) (cons 72 2) (list 10 0d0 0d0 0d0) (cons 40 10d0)
        (cons 50 0d0) (cons 51 (/ pi 2)) (cons 73 1)
        (cons 97 0) (cons 75 0) (cons 76 1)
        (cons 52 (/ pi 6)) (cons 41 1d0) (cons 77 0) (cons 78 1)
        (cons 53 (* 5/12 pi)) (cons 43 0d0) (cons 44 0d0) (cons 45 -2.2d0)
        (cons 46 2.2d0) (cons 79 0) (cons 98 0)))

(test dxf-write-emits-hatch-and-viewport-degrees
  "HATCH and VIEWPORT angles in entget units are written in degrees."
  (let ((d (make-drawing :version :ac1027)))
    (add-entity d (%cador-like-hatch))
    (add-entity d (list (cons 0 "VIEWPORT") (cons 8 "0") (list 10 5d0 5d0 0d0)
                        (cons 40 10d0) (cons 41 8d0) (cons 68 1) (cons 69 2)
                        (cons 50 0d0) (cons 51 (/ pi 9))))
    (let ((text (with-output-to-string (s) (dxf-write-drawing-to-stream d s)))
          (hatch (format nil "~%HATCH~%"))
          (viewport (format nil "~%VIEWPORT~%")))
      (is (%angle-close-p 90d0 (%dxf-value-after text "51" hatch))
          "HATCH arc edge 51 in the file must be 90: ~S" (%dxf-value-after text "51" hatch))
      (is (%angle-close-p 30d0 (%dxf-value-after text "52" hatch))
          "HATCH 52 in the file must be 30: ~S" (%dxf-value-after text "52" hatch))
      (is (%angle-close-p 75d0 (%dxf-value-after text "53" hatch)))
      (is (%angle-close-p 10d0 (%dxf-value-after text "40" hatch)))
      (is (%angle-close-p 20d0 (%dxf-value-after text "51" viewport))
          "VIEWPORT 51 in the file must be 20: ~S" (%dxf-value-after text "51" viewport)))))

(test dxf-hatch-viewport-table-angle-round-trip
  "Write then read: HATCH, VIEWPORT and table-record angles come back."
  (let ((d (with-input-from-string (s +hatch-viewport-angle-dxf+)
             (dxf-read-drawing-from-stream s))))
    (add-entity d (%cador-like-hatch))
    (let* ((text (with-output-to-string (s) (dxf-write-drawing-to-stream d s)))
           (restored (with-input-from-string (s text) (dxf-read-drawing-from-stream s)))
           (hatches (loop for (type . data) in (%entities-by-type restored)
                          when (equal type "HATCH") collect data))
           (viewport (cdr (assoc "VIEWPORT" (%entities-by-type restored) :test #'equal)))
           (vport (symbol-table-record-data
                   (find-table-record restored :vport "*ACTIVE"))))
      (is (= 2 (length hatches)))
      (is (%angle-close-p (/ pi 6) (cdr (assoc 52 (first hatches)))))
      (is (%angle-close-p (* 11/12 pi) (second (%all-values 53 (first hatches)))))
      (is (%angle-close-p pi (second (%all-values 51 (first hatches)))))
      (is (%angle-close-p (/ pi 2) (cdr (assoc 51 (second hatches)))))
      (is (%angle-close-p (* 5/12 pi) (cdr (assoc 53 (second hatches)))))
      (is (%angle-close-p (/ pi 9) (cdr (assoc 51 viewport))))
      (is (%angle-close-p (/ pi 6) (cdr (assoc 51 vport))))
      ;; The source drawing is not mutated by the writer.
      (is (%angle-close-p (/ pi 6)
                          (cdr (assoc 51 (symbol-table-record-data
                                          (find-table-record d :vport "*ACTIVE")))))))))

;;; --- Vendor-written DXF fixtures (dxf-angles probe) ------------------
;;; scripts/run-dxf-angles-probe.{sh,ps1} make AutoCAD / BricsCAD write a
;;; DXF holding entities with known angles, all on layer DXFANG, plus the
;;; VPORT *Active (SNAPANG 20), STYLE DXFANG (oblique 10) and VIEW DXFANG
;;; (twist 45) records; the report beside it holds entget's values. Once
;;; such a pair is copied into fixtures/vendor-dxf/ (see the README.org
;;; there), this test checks that the codec turns what the VENDOR wrote
;;; into what the VENDOR's entget says. With no fixture it checks nothing.

(defparameter +vendor-dxf-claimed-degree-groups+
  '(("ARC" 50 51) ("TEXT" 50 51) ("ATTRIB" 50 51) ("ATTDEF" 50 51)
    ("SHAPE" 50 51) ("MTEXT" 50) ("INSERT" 50) ("DIMENSION" 50 51 52 53)
    ("VERTEX" 50) ("VIEWPORT" 50 51) ("HATCH" 50 51 52 53)
    ("VPORT" 50 51) ("VIEW" 50) ("STYLE" 50))
  "The claim under test, written out independently of the codec's tables:
type -> the groups a DXF file stores in degrees and entget reports in
radians. HATCH: every occurrence (pattern angle, pattern lines, arc and
elliptic-arc edges); the others: the first occurrence.")

(defun %vendor-dxf-fixture-directory ()
  (asdf:system-relative-pathname "clautolisp" "drawing/tests/fixtures/vendor-dxf/"))

(defun %vendor-dxf-raw-objects (path)
  "The objects of the ASCII DXF at PATH as a list of (TYPE . PAIRS), PAIRS
the (CODE . TEXT) groups after the 0 group, in file order. Read as
ISO-8859-1 so no byte can stop the scan."
  (let ((objects '()) (current nil))
    (with-open-file (s path :external-format :iso-8859-1)
      (loop for code-line = (read-line s nil nil)
            for value-line = (and code-line (read-line s nil ""))
            while code-line
            do (let ((code (parse-integer (string-trim '(#\Space #\Tab #\Return) code-line)
                                          :junk-allowed t))
                     (value (string-trim '(#\Space #\Tab #\Return) value-line)))
                 (cond
                   ((null code))
                   ((= code 0)
                    (when current (push (cons (car current) (nreverse (cdr current))) objects))
                    (setf current (list value)))
                   (current (push (cons code value) (cdr current)))))))
    (when current (push (cons (car current) (nreverse (cdr current))) objects))
    (nreverse objects)))

(defun %claimed-occurrences (type pairs)
  "The (CODE . VALUE) pairs of PAIRS the claim covers for TYPE, in order:
every one for HATCH (up to 101 / 1001), the first of each code for the
others (up to 75 / 76 / 101 / 1001)."
  (let* ((entry (assoc type +vendor-dxf-claimed-degree-groups+ :test #'string-equal))
         (repeated (string-equal type "HATCH"))
         (pending (copy-list (rest entry)))
         (stops (cond (repeated '(101 1001))
                      ((string-equal type "MTEXT") '(75 76 101 1001))
                      (t '(101 1001))))
         (acc '()))
    (dolist (pair pairs (nreverse acc))
      (when (and (consp pair) (member (car pair) stops)) (return (nreverse acc)))
      (when (and (consp pair) (member (car pair) pending))
        (unless repeated (setf pending (remove (car pair) pending)))
        (push pair acc)))))

(defun %raw-handle (pairs)
  (cdr (or (assoc 5 pairs) (assoc 105 pairs))))

(defun %vendor-probe-objects (raw-objects)
  "The probe's objects among RAW-OBJECTS: entities (ENTITIES or BLOCKS
section) on layer DXFANG of a claimed type, and the VPORT *Active, STYLE
DXFANG and VIEW DXFANG records of the TABLES section, as (TYPE HANDLE
NAME PAIRS)."
  (let ((section nil))
    (loop for (type . pairs) in raw-objects
          for name = (cdr (assoc 2 pairs))
          for table-record-p = (member type '("VPORT" "VIEW" "STYLE") :test #'string-equal)
          do (when (string-equal type "SECTION") (setf section name))
          when (and (assoc type +vendor-dxf-claimed-degree-groups+ :test #'string-equal)
                    (%raw-handle pairs)
                    (if table-record-p
                        (and (equalp section "TABLES")
                             (equalp name (if (string-equal type "VPORT") "*ACTIVE" "DXFANG")))
                        (and (member section '("ENTITIES" "BLOCKS") :test #'equalp)
                             (equalp (cdr (assoc 8 pairs)) "DXFANG"))))
            collect (list type (%raw-handle pairs) name pairs))))

(defun %split-words (string)
  (let ((words '()) (start nil))
    (loop for i from 0 to (length string)
          for c = (if (< i (length string)) (char string i) #\Space)
          do (if (char= c #\Space)
                 (when start (push (subseq string start i) words) (setf start nil))
                 (unless start (setf start i))))
    (nreverse words)))

(defun %vendor-report-entget (report-path)
  "From the probe report at REPORT-PATH: an alist HANDLE -> the (CODE .
REAL) ENTGET values of codes 50-53, in report order."
  (let ((case->handle '()) (case->values '()))
    (when (probe-file report-path)
      (with-open-file (s report-path :external-format :iso-8859-1)
        (loop for line = (read-line s nil nil)
              while line
              do (let ((words (%split-words (string-trim '(#\Return #\Space) line))))
                   (cond
                     ((and (>= (length words) 5) (equal (first words) "DXFANG")
                           (equal (second words) "HANDLE"))
                      (push (cons (third words) (fifth words)) case->handle))
                     ((and (= (length words) 5) (equal (first words) "DXFANG")
                           (equal (second words) "ENTGET"))
                      (let ((code (parse-integer (fourth words) :junk-allowed t))
                            (value (let ((*read-default-float-format* 'double-float))
                                     (ignore-errors (read-from-string (fifth words))))))
                        (when (and code (<= 50 code 53) (realp value))
                          (let ((cell (assoc (third words) case->values :test #'equal)))
                            (if cell
                                (push (cons code value) (cdr cell))
                                (push (list (third words) (cons code value)) case->values)))))))))))
    (loop for (case . handle) in case->handle
          for values = (cdr (assoc case case->values :test #'equal))
          collect (cons (string-upcase handle) (reverse values)))))

(defun %loaded-object-data (drawing type handle name)
  (cond
    ((string-equal type "VPORT")
     (let ((r (find-table-record drawing :vport name))) (and r (symbol-table-record-data r))))
    ((string-equal type "VIEW")
     (let ((r (find-table-record drawing :view name))) (and r (symbol-table-record-data r))))
    ((string-equal type "STYLE")
     (let ((r (find-table-record drawing :style name))) (and r (symbol-table-record-data r))))
    (t (let ((e (find-entity drawing handle))) (and e (entity-dxf e))))))

(defun %fixture-real (text)
  (let ((*read-default-float-format* 'double-float))
    (let ((v (ignore-errors (read-from-string text))))
      (and (realp v) v))))

(test dxf-vendor-fixtures-angle-units
  "Every vendor-written DXF under fixtures/vendor-dxf/: each probe object's
claimed angle groups load as (file degrees) * pi/180, and -- when the
probe report <name>.txt sits beside <name>.dxf -- as the vendor's entget
reported them."
  (let ((files (directory (merge-pathnames "*.dxf" (%vendor-dxf-fixture-directory)))))
    (is (listp files))
    (dolist (path files)
      (let* ((drawing (dxf-read-drawing path))
             (report (%vendor-report-entget (make-pathname :type "txt" :defaults path)))
             (objects (%vendor-probe-objects (%vendor-dxf-raw-objects path))))
        (is (not (null objects)) "~A: no probe object (layer DXFANG) found" (file-namestring path))
        (dolist (object objects)
          (destructuring-bind (type handle name pairs) object
            (let* ((loaded (%loaded-object-data drawing type handle name))
                   (raw (%claimed-occurrences type pairs))
                   (got-all (%claimed-occurrences type loaded))
                   ;; An MTEXT the file gives no 50 gets one DERIVED from its
                   ;; 11 direction on load (the vendors' entget lists it):
                   ;; not a file group -- the entget check below covers it.
                   (got (if (and (string-equal type "MTEXT") (not (assoc 50 raw)))
                            (remove 50 got-all :key #'car)
                            got-all)))
              (is (not (null loaded)) "~A: ~A ~A not loaded" (file-namestring path) type handle)
              (is (equal (mapcar #'car raw) (mapcar #'car got))
                  "~A: ~A ~A file groups ~S, loaded groups ~S"
                  (file-namestring path) type handle (mapcar #'car raw) (mapcar #'car got))
              (loop for (code . text) in raw
                    for (nil . value) in got
                    for degrees = (%fixture-real text)
                    do (is (and degrees
                                (%angle-close-p value (* degrees (/ pi 180d0))))
                           "~A: ~A ~A group ~D: file ~A deg, loaded ~S (want ~S)"
                           (file-namestring path) type handle code text value
                           (and degrees (* degrees (/ pi 180d0)))))
              ;; Against the vendor's own entget, code by code (first
              ;; occurrence; every occurrence, in order, for HATCH). A code
              ;; entget lists with value 0 that the file omits is a default
              ;; the CAD does not write (DIMENSION 51 / 52) -- loaded absent
              ;; is right. The VPORT *Active record is not compared: AutoCAD's
              ;; entget of it still showed 0 after SETVAR SNAPANG, while the
              ;; file it wrote holds the new angle (measured, job 17409369691).
              (let ((entget (cdr (assoc (string-upcase handle) report :test #'equal))))
                (when (and entget (not (string-equal type "VPORT")))
                  (let ((mine (remove-if-not (lambda (pair) (<= 50 (car pair) 53)) got-all))
                        (entget (%claimed-occurrences type entget)))
                    (if (string-equal type "HATCH")
                        (loop for (code . vendor) in entget
                              for (nil . value) in mine
                              do (is (and value (%angle-close-p value vendor))
                                     "~A: ~A ~A group ~D: vendor entget ~S, loaded ~S"
                                     (file-namestring path) type handle code vendor value))
                        (loop for (code . vendor) in entget
                              for value = (cdr (assoc code mine))
                              do (is (if value
                                         (%angle-close-p value vendor)
                                         (zerop vendor))
                                     "~A: ~A ~A group ~D: vendor entget ~S, loaded ~S"
                                     (file-namestring path) type handle code vendor value)))))))))))))

(test dxf-round-trip-keeps-handle-addressed-objects
  "deferred-nod-default-contents, item 4: the handle-addressed dictionaries
and xrecords are written to OBJECTS (the root first), not ENTITIES, and read
back as handle-addressed objects: the root is the drawing's NOD again, its
entry reaches the xrecord, and none of them counts as an entity."
  (let* ((d (build-sample-drawing))
         (root (ensure-root-dictionary d))
         (x (add-entity d '((0 . "XRECORD") (100 . "AcDbXrecord") (280 . 1) (1 . "kept"))))
         (text (progn
                 (dictionary-add-entry d (entity-handle-id root) "MYKEY" (entity-handle-id x))
                 (with-output-to-string (s) (dxf-write-drawing-to-stream d s))))
         (entities (subseq text (search "ENTITIES" text) (search "ENDSEC" text :start2 (search "ENTITIES" text))))
         (back (with-input-from-string (s text) (dxf-read-drawing-from-stream s))))
    (is (null (search "DICTIONARY" entities)) "no object in ENTITIES")
    (is (null (search "XRECORD" entities)))
    (is (equal (entity-handle-id root) (drawing-root-dictionary-handle back)))
    (let ((member (dictionary-member-handle back (drawing-root-dictionary-handle back) "MYKEY")))
      (is (equal (entity-handle-id x) member))
      (is (equal "kept" (cdr (assoc 1 (entity-handle-data (find-entity back member)))))))
    (is (= (drawing-entity-count d) (drawing-entity-count back)))
    (is (not (graphical-entity-p (find-entity back (drawing-root-dictionary-handle back)))))))

;;; --- Text encoding per $ACADVER -----------------------------------
;;;
;;; dxf-writer-header-not-utf8: an AC1021+ ASCII DXF is UTF-8; an earlier
;;; one is in a code page, with \U+XXXX for the characters outside it
;;; (code-page-tests.lisp).

(defparameter +dxf-non-ascii-text+
  (coerce (list #\5 #\Space (code-char #xB5) #\m #\, #\Space #\3 #\Space
                (code-char #x20AC) #\, #\Space (code-char #x3A9))
          'string)
  "\"5 µm, 3 €, Ω\": a Latin-1 character, then two outside Latin-1.")

(defun %dxf-octets (path)
  (with-open-file (s path :element-type '(unsigned-byte 8))
    (let ((v (make-array (file-length s) :element-type '(unsigned-byte 8))))
      (read-sequence v s)
      v)))

(defun %dxf-has-octets (octets &rest bytes)
  (search (coerce bytes '(vector (unsigned-byte 8))) octets))

(defun %dxf-text-of (drawing)
  (let (found)
    (map-entities (lambda (e)
                    (let ((v (cdr (assoc 1 (entity-dxf e)))))
                      (when v (setf found v))))
                  drawing)
    found))

(defun %dxf-text-drawing (version)
  (let ((d (make-drawing :version version)))
    (add-entity d (list '(0 . "TEXT") '(8 . "0") '(10 0.0d0 0.0d0 0.0d0)
                        '(40 . 1.0d0) (cons 1 +dxf-non-ascii-text+)))
    d))

(test dxf-ac1021-and-later-are-written-and-read-as-utf-8
  (uiop:with-temporary-file (:pathname p :type "dxf")
    (write-drawing (%dxf-text-drawing :ac1027) p :format :dxf-ascii)
    (let ((octets (%dxf-octets p)))
      (is (%dxf-has-octets octets #xC2 #xB5) "µ as UTF-8")
      (is (%dxf-has-octets octets #xE2 #x82 #xAC) "€ as UTF-8")
      (is (not (search "\\U+" (map 'string #'code-char octets)))))
    (is (string= +dxf-non-ascii-text+ (%dxf-text-of (read-drawing p))))))

(test dxf-before-ac1021-escapes-what-its-page-lacks
  (uiop:with-temporary-file (:pathname p :type "dxf")
    (let ((d (%dxf-text-drawing :ac1015)))
      (ensure-drawing-variable d "DWGCODEPAGE" :kind :string :value "UTF-8")
      (write-drawing d p :format :dxf-ascii))
    (let* ((octets (%dxf-octets p))
           (text (map 'string #'code-char octets)))
      (is (%dxf-has-octets octets #x20 #xB5 #x6D) "µ as the one byte #xB5")
      (is (%dxf-has-octets octets #x20 #x80 #x2C) "€ as the byte #x80 of ANSI_1252")
      (is (search "\\U+03A9" text))
      ;; the file is not UTF-8, and says so
      (is (search "ANSI_1252" text))
      (is (not (search "UTF-8" text))))
    (is (string= +dxf-non-ascii-text+ (%dxf-text-of (read-drawing p))))))

(test dxf-utf-8-version-falls-back-to-the-code-page-on-invalid-bytes
  ;; An AC1027 file holding the lone byte #xB5, as clautolisp wrote them
  ;; before: read in its code page. AutoCAD 2022 refuses such a file.
  (uiop:with-temporary-file (:pathname p :type "dxf")
    (write-drawing (%dxf-text-drawing :ac1015) p :format :dxf-ascii)
    (let* ((octets (%dxf-octets p))
           (patched (%dxf-replace-acadver octets "AC1015" "AC1027")))
      (with-open-file (s p :direction :output :if-exists :supersede
                           :element-type '(unsigned-byte 8))
        (write-sequence patched s)))
    ;; and no \U+ in such a file, on BricsCAD V27
    (is (string= (concatenate 'string (subseq +dxf-non-ascii-text+ 0 (1- (length +dxf-non-ascii-text+))) "\\U+03A9")
                 (%dxf-text-of (read-drawing p))))))

(defun %dxf-replace-acadver (octets from to)
  (let ((at (search (map '(vector (unsigned-byte 8)) #'char-code from) octets)))
    (assert at)
    (replace (copy-seq octets) (map '(vector (unsigned-byte 8)) #'char-code to) :start1 at)))

;;; --- XData: flat 1001 groups in the file, one (-3 ...) cell in entget ---
;;;
;;; dxf-import-xdata-not-folded-into-minus-3-cell: a DXF (and so a DWG,
;;; which goes through this codec) stores an object's XData as a flat run
;;; of 1001 / 10xx groups at its end. ENTGET reports it as ONE trailing
;;; (-3 ("APP" pairs...) ...) cell, and ENTMOD / SSGET (-3 ...) / the
;;; ENTGET application filter all work on that cell. The reader left the
;;; groups flat, so an entity loaded from a file had no XData at all as far
;;; as AutoLISP could see; the writer, given a -3 cell, emitted a group -3.

(defparameter +xdata-dxf+
  (format nil "~{~A~%~}"
          '("0" "SECTION" "2" "HEADER"
            "9" "$ACADVER" "1" "AC1027"
            "9" "$HANDSEED" "5" "64"
            "0" "ENDSEC"
            "0" "SECTION" "2" "TABLES"
            "0" "TABLE" "2" "APPID" "70" "1"
            "0" "APPID" "5" "12" "2" "TESTAPP" "70" "0"
            "0" "ENDTAB"
            "0" "TABLE" "2" "LAYER" "70" "1"
            "0" "LAYER" "5" "10" "2" "WALLS" "70" "0" "62" "7"
            "1001" "ACAD" "1000" "layer-note"
            "0" "ENDTAB"
            "0" "ENDSEC"
            "0" "SECTION" "2" "ENTITIES"
            "0" "INSERT" "5" "20" "8" "WALLS" "2" "BLK"
            "10" "1.0" "20" "2.0" "30" "0.0"
            "50" "90.0"
            "210" "0.0" "220" "0.0" "230" "1.0"
            "1001" "TESTAPP"
            "1000" "/a/b/c"
            "1070" "2"
            "1002" "{"
            "1010" "4.0" "1020" "5.0" "1030" "6.0"
            "1040" "0.5"
            "1002" "}"
            "1001" "ACAD"
            "1071" "-939524096"
            "0" "LINE" "5" "21" "8" "WALLS"
            "10" "0.0" "20" "0.0" "30" "0.0"
            "11" "1.0" "21" "1.0" "31" "0.0"
            "0" "ENDSEC"
            "0" "EOF")))

(defparameter +xdata-dxf-expected-cell+
  '(-3 ("TESTAPP" (1000 . "/a/b/c") (1070 . 2) (1002 . "{")
        (1010 4.0d0 5.0d0 6.0d0) (1040 . 0.5d0) (1002 . "}"))
       ("ACAD" (1071 . -939524096))))

(defun %flat-xdata-codes (data)
  "The top-level group codes of DATA that are XData codes (1000-1071)."
  (loop for pair in data
        when (and (consp pair) (integerp (car pair)) (<= 1000 (car pair) 1071))
          collect (car pair)))

(test dxf-read-folds-xdata-into-minus-3-cell
  (let* ((d (with-input-from-string (s +xdata-dxf+)
              (dxf-read-drawing-from-stream s)))
         (insert (entity-dxf (find-entity d "20")))
         (line (entity-dxf (find-entity d "21")))
         (layer (table-record-dxf (find-table-record d :layer "WALLS"))))
    ;; No XData group is left at top level...
    (is (null (%flat-xdata-codes insert)) "flat XData groups left: ~S" insert)
    ;; ... it is ONE trailing -3 cell, applications in file order, values typed.
    (is (equalp +xdata-dxf-expected-cell+ (car (last insert))))
    (is (= 1 (count -3 insert :key #'car)))
    ;; The ordinary groups before it are untouched (the 50 still converted).
    (is (equal '(1.0d0 2.0d0 0.0d0) (cdr (assoc 10 insert))))
    (is (< (abs (- (/ pi 2) (cdr (assoc 50 insert)))) 1d-9))
    ;; An object without XData gets no -3 cell.
    (is (null (assoc -3 line)))
    ;; A symbol-table record's XData is folded too.
    (is (equalp '(-3 ("ACAD" (1000 . "layer-note"))) (assoc -3 layer)))
    (is (null (%flat-xdata-codes layer)))))

(test dxf-write-expands-minus-3-cell-and-round-trips
  (let* ((original (with-input-from-string (s +xdata-dxf+)
                     (dxf-read-drawing-from-stream s)))
         (text (with-output-to-string (s)
                 (dxf-write-drawing-to-stream original s)))
         (restored (with-input-from-string (s text)
                     (dxf-read-drawing-from-stream s)))
         (lines (with-input-from-string (s text)
                  (loop for line = (read-line s nil nil)
                        while line
                        collect (string-trim " " line)))))
    ;; No group -3 in the file: the cell is written as 1001 + its pairs.
    (is (null (loop for (code value) on lines by #'cddr
                    when (string= code "-3") collect value)))
    (is (search '("1001" "TESTAPP" "1000" "/a/b/c" "1070" "2") lines :test #'string=))
    (is (equalp +xdata-dxf-expected-cell+
                (assoc -3 (entity-dxf (find-entity restored "20")))))
    (is (equalp '(-3 ("ACAD" (1000 . "layer-note")))
                (assoc -3 (table-record-dxf (find-table-record restored :layer "WALLS")))))))

(test dxf-write-expands-xdata-attached-at-runtime
  ;; XData ENTMOD attaches lives in the entity as a -3 cell; saving must
  ;; write it as file groups, not as a (-3 . list) pair.
  (let ((d (make-drawing :version :ac1027)))
    (add-entity d '((0 . "LINE") (8 . "0") (10 0.0d0 0.0d0 0.0d0)
                    (11 1.0d0 1.0d0 0.0d0)
                    (-3 ("TESTAPP" (1000 . "v") (1070 . 7)))))
    (let* ((text (with-output-to-string (s) (dxf-write-drawing-to-stream d s)))
           (restored (with-input-from-string (s text) (dxf-read-drawing-from-stream s)))
           (data nil))
      (map-entities (lambda (e) (when (eq :line (entity-kind e)) (setf data (entity-dxf e))))
                    restored)
      (is (equalp '(-3 ("TESTAPP" (1000 . "v") (1070 . 7))) (car (last data)))))))

(test dxf-header-units-and-classes-survive-a-round-trip
  ;; $ANGBASE is in degrees in a file (measured: AutoCAD 2022 writes 68.7549... for 1.2),
  ;; $CECOLOR is a number; the CLASSES are those of the file read.
  (flet ((again (drawing)
           (with-input-from-string
               (in (with-output-to-string (out) (dxf-write-drawing-to-stream drawing out)))
             (dxf-read-drawing-from-stream in))))
    (let ((d (make-drawing :version :ac1027))
          (class '((0 . "CLASS") (1 . "RASTERVARIABLES") (2 . "AcDbRasterVariables")
                   (3 . "ISM") (90 . 0) (91 . 1) (280 . 0) (281 . 0))))
      (ensure-drawing-variable d "ANGBASE" :kind :real :value 1.2d0)
      (ensure-drawing-variable d "CECOLOR" :kind :string :value "BYLAYER")
      (setf (clautolisp.drawing:drawing-classes d) (list class))
      (is (search (format nil "$ANGBASE~%50~%68.7549")
                  (with-output-to-string (out) (dxf-write-drawing-to-stream d out))))
      (let ((restored (again d)))
        (is (< (abs (- 1.2d0 (drawing-variable restored "ANGBASE"))) 1d-9))
        (is (equal "BYLAYER" (drawing-variable restored "CECOLOR")))
        (is (equal (list class) (clautolisp.drawing:drawing-classes restored))))
      (dolist (color '("3" "BYBLOCK"))
        (let ((d (make-drawing :version :ac1027)))
          (ensure-drawing-variable d "CECOLOR" :kind :string :value color)
          (is (equal color (drawing-variable (again d) "CECOLOR"))))))))

(defun %written-and-read (&rest objects)
  "(values DATA-LISTS LINES) of the non-graphical OBJECTS, groups, that were written to DXF: those of their types read
back, and the file."
  (let ((drawing (make-drawing)))
    (setf (clautolisp.drawing:drawing-root-dictionary-handle drawing)
          (entity-handle-id (add-entity drawing (list (cons 0 "DICTIONARY") (cons 330 "0") (cons 100 "AcDbDictionary"))
                                        :object-p t)))
    (dolist (object objects) (add-entity drawing (copy-tree object) :object-p t))
    (let* ((text (with-output-to-string (s) (dxf-write-drawing-to-stream drawing s)))
           (back (with-input-from-string (s text) (dxf-read-drawing-from-stream s)))
           (found '()))
      (map-entities (lambda (entity) (push (entity-handle-data entity) found)) back)
      (values (loop for object in objects
                    collect (find (cdr (assoc 0 object)) found :key (lambda (data) (cdr (assoc 0 data))) :test #'equal))
              (split-dxf-lines text)))))

(defun split-dxf-lines (text)
  (with-input-from-string (s text)
    (loop for line = (read-line s nil) while line collect (string-trim '(#\Space #\Return) line))))

(test annotation-contexts-in-a-dxf-file
  ;; as BricsCAD V26 writes them: angles in degrees, two numbers for some points, and a CLASS
  (multiple-value-bind (objects lines)
      (%written-and-read
       '((0 . "ACDB_TEXTOBJECTCONTEXTDATA_CLASS") (100 . "AcDbObjectContextData") (70 . 4) (290 . 1)
         (100 . "AcDbAnnotScaleObjectContextData") (340 . "0") (70 . 1) (50 . 0.5d0) (10 1.0d0 2.0d0 0.0d0)
         (11 5.0d0 3.0d0 0.0d0))
       '((0 . "ACDB_HATCHSCALECONTEXTDATA_CLASS") (100 . "AcDbObjectContextData") (70 . 4) (290 . 1) (340 . "0")
         (78 . 2) (53 . 0.5d0) (43 . 0.0d0) (53 . 1.0d0) (43 . 1.0d0)))
    (destructuring-bind (text hatch) objects
      (is (< (abs (- 0.5d0 (cdr (assoc 50 text)))) 1d-9))
      (is (equalp '(1.0d0 2.0d0 0.0d0) (cdr (assoc 10 text))))
      (is (= 2 (count 53 hatch :key #'car)))
      (is (every (lambda (pair wanted) (< (abs (- wanted (cdr pair))) 1d-9))
                 (remove 53 hatch :key #'car :test-not #'eql) '(0.5d0 1.0d0))))
    (is (= 1 (count "AcDbTextObjectContextData" lines :test #'string=)))
    (is (= 1 (count "AcDbHatchScaleContextData" lines :test #'string=)))
    ;; and that of the dictionary of plot styles
    (is (= 3 (count "CLASS" lines :test #'string=)))
    (let ((from (member "ACDB_TEXTOBJECTCONTEXTDATA_CLASS" (rest (member "OBJECTS" lines :test #'string=)) :test #'string=)))
      (is (not (member "30" (subseq from 0 (min 24 (length from))) :test #'string=))))))

(test definition-points-are-not-plotted-in-a-dxf-file
  ;; AutoCAD 2022 refuses the whole file when the 290 of the layer Defpoints is 1 or left out
  (let ((clautolisp.drawing::*dxf-links* (clautolisp.drawing::make-dxf-links :plot-style "2F" :material "28")))
    (flet ((written (&rest groups)
             (clautolisp.drawing::dxf-linked-record-groups
              :layer (list* '(0 . "LAYER") '(5 . "7E") '(330 . "2") '(100 . "AcDbSymbolTableRecord")
                            '(100 . "AcDbLayerTableRecord") '(2 . "DEFPOINTS") '(70 . 0) '(62 . 7) groups))))
      (dolist (groups (list '() '((290 . 1)) '((290 . 1) (370 . -3)) '((370 . -3) (-3 ("A")))))
        (let ((data (apply #'written groups)))
          (is (= 1 (count 290 data :key #'car)))
          (is (eql 0 (cdr (assoc 290 data))))
          (is (< (position 62 data :key #'car) (position 290 data :key #'car)))
          (is (null (assoc 390 (ldiff data (member 290 data :key #'car)))))))
      (is (null (assoc 290 (clautolisp.drawing::dxf-linked-record-groups
                            :layer '((0 . "LAYER") (5 . "7E") (2 . "0") (70 . 0)))))))))

(test null-pointers-of-view-styles-are-in-a-dxf-file
  ;; AutoCAD 2022 refuses the whole file, "GroupTable" not found, when the detail view style lacks its 340 = 0
  (loop for (type class count) in '(("ACDBDETAILVIEWSTYLE" "AcDbDetailViewStyle" 1)
                                    ("ACDBSECTIONVIEWSTYLE" "AcDbSectionViewStyle" 2))
        for head = (list (cons 0 type) (cons 100 class) '(70 . 0) '(71 . 0) '(90 . 3) '(71 . 1)
                         '(340 . "11") '(62 . 256) '(40 . 0.24d0))
        for tail = '((62 . 256) (40 . 0.24d0) (300 . "") (71 . 2) (340 . "15"))
        for whole = (append head (make-list count :initial-element '(340 . "0")) tail)
        do (is (equal whole (clautolisp.drawing::%dxf-view-style-pointers (append head tail))))
           (is (equal whole (clautolisp.drawing::%dxf-view-style-pointers whole)))))

(test points-of-a-leader-in-a-dxf-file
  ;; the 211, 212 and 213 are points too: a drawing with a leader could not be written
  (let ((leader '((0 . "ACDB_LEADEROBJECTCONTEXTDATA_CLASS") (70 . 2) (10 1.0d0 1.0d0 0.0d0) (10 3.0d0 4.0d0 0.0d0)
                  (211 1.0d0 0.0d0 0.0d0) (212 0.0d0 2.0d0 0.0d0) (213 0.0d0 0.0d0 3.0d0))))
    (multiple-value-bind (objects lines) (%written-and-read leader)
      (is (= 1 (count "AcDbLeaderObjectContextData" lines :test #'string=)))
      (dolist (code '(211 212 213))
        (is (equalp (cdr (assoc code leader)) (cdr (assoc code (first objects)))))))))

(test large-reals-and-dashes-in-a-dxf-file
  ;; AutoCAD writes 1.000000000000000E+60, and refuses a linetype whose dashes have no 74
  (is (equal '("1.000000000000000E+60" "-2.500000000000000E+16" "1000000000000000.0" "0.1")
             (mapcar #'clautolisp.drawing::dxf-format-double '(1d60 -2.5d16 1d15 0.1d0))))
  (is (equal '((0 . "LTYPE") (49 . 1.0d0) (74 . 0) (49 . -1.0d0) (74 . 2) (340 . "A"))
             (clautolisp.drawing::dxf-record-data
              (make-symbol-table-record :kind :ltype :name "D"
                                        :data (list (cons 0 "LTYPE") (cons 49 1.0d0) (cons 49 -1.0d0) (cons 74 2) (cons 340 "A")))))))

(test formulas-of-tables-in-a-dxf-file
  ;; AutoCAD shows ######## for a formula of a table whose option is not 0; ENTGET shows 63
  (let* ((drawing (make-drawing))
         (expression (lambda (owner)
                       (list (cons 0 "FIELD") (cons 330 owner) (cons 100 "AcDbField") (cons 1 "AcExpr") (cons 2 "\\AcExpr (A3*2)")
                             (cons 90 0) (cons 97 0) (cons 91 63) (cons 92 0) (cons 94 59) (cons 95 2) (cons 96 0) (cons 300 "")
                             (cons 93 0) (cons 7 "ACFD_FIELD_VALUE") (cons 93 4) (cons 90 2) (cons 140 8.0d0) (cons 94 0)
                             (cons 300 "") (cons 302 "8.0") (cons 304 "ACVALUE_END") (cons 301 "8.0") (cons 98 4))))
         (root (add-entity drawing (list (cons 0 "DICTIONARY") (cons 330 "0") (cons 100 "AcDbDictionary")) :object-p t))
         (root-handle (entity-handle-id root)))
    (setf (clautolisp.drawing:drawing-root-dictionary-handle drawing) root-handle)
    (let* ((in-table (entity-handle-id (add-entity drawing (funcall expression root-handle) :object-p t)))
           (alone (entity-handle-id (add-entity drawing (funcall expression root-handle) :object-p t)))
           (text (entity-handle-id
                  (add-entity drawing (list (cons 0 "FIELD") (cons 330 root-handle) (cons 100 "AcDbField") (cons 1 "_text")
                                            (cons 2 "%<\\_FldIdx 0>%") (cons 90 1) (cons 360 in-table) (cons 97 0) (cons 91 63))
                              :object-p t))))
      (add-entity drawing (list (cons 0 "ACAD_TABLE") (cons 100 "AcDbEntity") (cons 8 "0") (cons 100 "AcDbTable")
                                (cons 171 1) (cons 344 text)))
      (uiop:with-temporary-file (:pathname file :type "dxf")
        (dxf-write-drawing drawing file)
        (let ((lines (split-dxf-lines (uiop:read-file-string file)))
              (back (dxf-read-drawing file)))
          (is (= 1 (count "ACAD_ROUNDTRIP_2008_FIELD_EVALOPTION" lines :test #'string=)))
          (dolist (handle (list in-table alone))
            (flet ((groups (drawing) (remove 5 (entity-handle-data (find-entity drawing handle)) :key #'car)))
              (is (equalp (groups drawing) (groups back))))))))))

(test the-end-of-a-length-of-arc-stays-out-of-a-dxf-file
  ;; AutoCAD 2022 refuses the 18, the 42 and the 50 that its ENTGET shows after the 17.
  (let ((data '((0 . "ARC_DIMENSION") (100 . "AcDbDimension") (42 . 3.0d0) (50 . 0.0d0) (100 . "AcDbArcDimension")
                (17 0.0d0 0.0d0 0.0d0) (18 0.0d0 0.0d0 0.0d0) (42 . 0.0d0) (50 . 0.0d0) (1001 . "APP"))))
    (is (equal '(0 100 42 50 100 17 1001) (mapcar #'car (clautolisp.drawing::dxf-entity-for-file data))))))

(test usual-groups-stay-out-of-a-dxf-file
  ;; BricsCAD V26 does not open a drawing whose materials have all that its own ENTGET shows of them; libredwg writes
  ;; no DWG with a dimension or a tolerance that says the usual things.
  (let* ((all '((0 . "MATERIAL") (100 . "AcDbMaterial") (1 . "M") (2 . "") (70 . 0) (40 . 1.0d0) (71 . 1) (41 . 0.5d0)
                (72 . 1) (74 . 1) (74 . 1) (270 . 1) (270 . 0) (272 . 1) (272 . 3) (94 . 127)))
         (codes (lambda (data) (mapcar #'car (remove-if (lambda (pair) (member (car pair) '(5 100 330))) data)))))
    (is (equal '(0 1 71 41 72 94) (funcall codes (clautolisp.drawing::dxf-entity-for-file all))))
    ;; those of AutoCAD, with the matrices, as they are
    (let ((matrix (append all '((43 . 1.0d0))))) (is (equal matrix (clautolisp.drawing::dxf-entity-for-file matrix)))))
  (flet ((written (type class &rest pairs)
           (mapcar #'car (clautolisp.drawing::dxf-entity-for-file (list* (cons 0 type) (cons 100 class) pairs))))
         (point (code &optional (x 0.0d0)) (list code x 0.0d0 0.0d0)))
    (is (equal '(0 100 42 10 13 14)
               (written "DIMENSION" "AcDbAlignedDimension" (point 12) '(1 . "") '(72 . 1) '(41 . 1.0d0) '(42 . 10.0d0)
                        '(210 0.0d0 0.0d0 1.0d0) (point 10 1.0d0) (point 13) (point 14) (point 15) (point 16)
                        '(40 . 0.0d0) '(50 . 0.0d0))))
    (is (equal '(0 100 1 210 15 50)
               (written "DIMENSION" "AcDbRadialDimension" '(1 . "R") '(210 0.0d0 0.0d0 -1.0d0) (point 13) (point 14)
                        (point 15 2.0d0) '(50 . 0.5d0))))
    (is (equal '(0 100 11) (written "TOLERANCE" "AcDbFcf" '(210 0.0d0 0.0d0 1.0d0) (point 11 1.0d0))))
    (is (equal '(0 100 210) (written "HATCH" "AcDbHatch" '(210 0.0d0 0.0d0 1.0d0))))))

(test underlays-in-a-dxf-file
  ;; AutoCAD 2022 writes the rotation in degrees and leaves out what is as usual (2026-12-29)
  (let* ((text (format nil "~{~A~%~}" '(0 "SECTION" 2 "ENTITIES" 0 "PDFUNDERLAY" 5 "2A" 100 "AcDbEntity" 8 "0" 100 "AcDbUnderlayReference" 340 "29"
                                        10 1.0 20 2.0 30 0.0 50 30.0 281 100 282 40 11 1.0 21 0.5 11 3.0 21 1.5 0 "ENDSEC" 0 "EOF")))
         (d (with-input-from-string (s text) (dxf-read-drawing-from-stream s)))
         (data (cdr (assoc "PDFUNDERLAY" (%entities-by-type d) :test #'equal))))
    (is (equal '(10 41 42 43 50 210 280 281 282 11 11) (mapcar #'car (rest (member 340 data :key #'car)))))
    (is (%angle-close-p (/ pi 6) (cdr (assoc 50 data))))
    (is (equal '(1.0d0 11 40) (list (cdr (assoc 41 data)) (cdr (assoc 280 data)) (cdr (assoc 282 data)))))
    (is (%angle-close-p 30d0 (cdr (assoc 50 (clautolisp.drawing::dxf-entity-for-file data)))))
    ;; LibreDWG does not know the name of BricsCAD
    (let ((other (cons '(0 . "PDFREFERENCE") (rest data))))
      (is (equal "PDFREFERENCE" (cdr (assoc 0 (clautolisp.drawing::dxf-entity-for-file other)))))
      (let ((clautolisp.drawing::*dxf-surfaces-as-bodies* t))
        (is (equal "PDFUNDERLAY" (cdr (assoc 0 (clautolisp.drawing::dxf-entity-for-file other)))))))))
