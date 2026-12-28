(in-package #:clautolisp.drawing.tests)

(in-suite drawing-suite)

;;;; The ACIS data of regions, solids and surfaces: enciphered text, plain text, and the bytes of the section ACDSDATA.

(defparameter *a-disc*
  '("700 0 1 0 " "@10 clautolisp @14 ACIS 35.0.1 NT @24 Fri Jan  1 00:00:00 2027 " "1 9.9999999999999995e-007 1e-010 "
    "body $-1 -1 $-1 $1 $-1 $-1 #" "lump $-1 -1 $-1 $-1 $2 $0 #" "shell $-1 -1 $-1 $-1 $-1 $3 $-1 $1 #"
    "face $-1 -1 $-1 $-1 $4 $2 $-1 $5 forward double out #" "loop $-1 -1 $-1 $-1 $6 $3 #"
    "plane-surface $-1 -1 $-1 1.5 0 0 0 0 1 1 0 0 forward_v I I I I #" "coedge $-1 -1 $-1 $6 $6 $-1 $7 forward $4 $-1 #"
    "edge $-1 -1 $-1 $8 0 $8 6.2831853071795862 $6 $9 forward @7 unknown #" "vertex $-1 -1 $-1 $7 $10 #"
    "ellipse-curve $-1 -1 $-1 1.5 0 0 0 0 1 2 0 0 1 I I #" "point $-1 -1 $-1 3.5 0 0 #" "End-of-ACIS-data ")
  "A circle of radius 2 round (1.5 0 0), written by hand as our own command REGION writes it.")

(defun %region-with (lines &rest groups)
  (append (list (cons 0 "REGION") (cons 100 "AcDbEntity") (cons 8 "0") (cons 100 "AcDbModelerGeometry") (cons 70 1)) (acis-groups lines) groups))

(test acis-text-is-enciphered-and-read-back
  (is (equal "mmloo nl m k " (acis-turned-line "22300 13 2 4 ")))
  (is (equal "body $-1 -1 $-1 #" (acis-turned-line (acis-turned-line "body $-1 -1 $-1 #"))))
  (is (acis-plain-p *a-disc*))
  (let ((turned (mapcar #'acis-turned-line *a-disc*)))
    (is (not (acis-plain-p turned)))
    (is (equal *a-disc* (acis-plain-lines turned)))))

(test acis-lines-longer-than-a-group-go-on-in-groups-3
  (let* ((long (format nil "~{~A ~}#" (loop for i from 1000 to 1200 collect i))) (data (%region-with (list "700 0 1 0 " long))))
    (is (every (lambda (pair) (or (not (stringp (cdr pair))) (<= (length (cdr pair)) 255))) data))
    ;; AutoCAD 2022 writes the beginning in groups 3 and the end in a group 1, like the text of an MTEXT.
    (is (equal '(1 3 3 3 1) (loop for (code . value) in data when (and (member code '(1 3)) (stringp value)) collect code)))
    (is (equal (list "700 0 1 0 " long) (acis-lines data)))
    ;; The other order, that of the DXF reference, is read too.
    (is (equal (list "700 0 1 0 " long)
               (acis-lines (list (cons 1 "700 0 1 0 ") (cons 1 (subseq long 0 255)) (cons 3 (subseq long 255 510))
                                 (cons 3 (subseq long 510 765)) (cons 3 (subseq long 765))))))))

(test acis-text-becomes-bytes-and-comes-back
  (let* ((bytes (acis-bytes *a-disc*)) (lines (acis-lines-of-bytes bytes)))
    (is (equal "ASM BinaryFile4" (map 'string #'code-char (subseq bytes 0 15))))
    ;; the lines of the bytes are those of AutoCAD, with one record more; their bytes are the same again
    (is (equalp bytes (acis-bytes lines)))
    (is (equal '("asmheader" "body" "lump" "shell" "face" "loop" "plane-surface" "coedge" "edge" "vertex" "ellipse-curve" "point")
               (remove "End-of-ASM-data" (mapcar (lambda (line) (subseq line 0 (position #\Space line))) (nthcdr 3 lines))
                       :test (lambda (end name) (eql 0 (search (subseq end 0 6) name))))))
    (is (equalp bytes (acis-bytes (mapcar #'acis-turned-line *a-disc*))))))

(defun %saved-and-read (data version)
  (let ((drawing (make-drawing :version version)) (path (merge-pathnames (format nil "acis-~36R.dxf" (random (expt 36 8))) (uiop:temporary-directory))))
    (add-entity drawing data)
    (unwind-protect
         (progn
           (dxf-write-drawing drawing path)
           (values (dxf-read-drawing path) (uiop:read-file-string path :external-format :latin-1)))
      (uiop:delete-file-if-exists path))))

(defun %only-region (drawing)
  (let ((found '())) (map-entities (lambda (entity) (when (equal "REGION" (cdr (assoc 0 (entity-handle-data entity)))) (push entity found))) drawing)
    (is (= 1 (length found))) (entity-handle-data (first found))))

(test regions-are-kept-in-dxf-files
  ;; from 2013 on the file has the bytes in a section of its own; an older one the enciphered text
  (dolist (version '(:ac1032 :ac1024))
    (multiple-value-bind (drawing text) (%saved-and-read (%region-with *a-disc* '(290 . 1) '(2 . "{00000000-0000-4000-8000-000000000001}")) version)
      (is (eq (eq version :ac1032) (and (search "ACDSDATA" text) t)))
      (is (null (search "plane-surface" text)))
      (is (equalp (acis-bytes *a-disc*) (acis-bytes (acis-lines (%only-region drawing)))))
      ;; and saved again
      (is (equalp (acis-bytes *a-disc*)
                  (acis-bytes (acis-lines (%only-region (%saved-and-read (entity-handle-data (let (found) (map-entities (lambda (entity) (setf found entity)) drawing) found)) :ac1032)))))))))

;;;; What AutoCAD could not open: the files of 2010 that clautolisp opened and saved again.

(defun %text-round-trip (drawing)
  "The DXF text of DRAWING, and the drawing read from it."
  (let ((text (with-output-to-string (stream) (dxf-write-drawing-to-stream drawing stream))))
    (values text (with-input-from-string (stream text) (dxf-read-drawing-from-stream stream)))))

(test braces-in-the-data-of-an-xrecord-stay-in-their-place
  (let ((data '((0 . "XRECORD") (102 . "{ACAD_REACTORS") (330 . "C") (102 . "}") (330 . "C") (100 . "AcDbXrecord") (280 . 1)
                (1 . "ASM") (102 . "{ATTRRECORD") (341 . "10E") (102 . "ATTRRECORD}") (2 . "ID") (102 . "{MINE") (1 . "x") (102 . "}") (90 . 5))))
    (multiple-value-bind (zero five braces owner rest) (clautolisp.drawing::%split-dxf-header data)
      (declare (ignore zero five))
      (is (equal (subseq data 1 4) braces))
      (is (equal '(330 . "C") owner))
      (is (equal (nthcdr 5 data) rest)))))

(test texts-keep-the-spaces-around-them
  (let ((drawing (make-drawing :version :ac1032)) (long (format nil "~{~A ~}" (loop repeat 50 collect "word"))) (found '()))
    (add-entity drawing (list '(0 . "MTEXT") '(100 . "AcDbEntity") '(8 . "0") '(100 . "AcDbMText") '(10 0.0d0 0.0d0 0.0d0) '(40 . 2.5d0)
                              (cons 3 long) '(1 . " end ")))
    (map-entities (lambda (entity) (push (entity-handle-data entity) found)) (nth-value 1 (%text-round-trip drawing)))
    (is (equal (concatenate 'string long " end ") (cdr (assoc 1 (first found)))))))

(test the-header-suits-the-version
  (loop for (version code) in '((:ac1024 70) (:ac1032 90))
        do (let ((drawing (make-drawing :version version)))
             (ensure-drawing-variable drawing "ACADMAINTVER" :kind :integer :value 50)
             (ensure-drawing-variable drawing "DWGCODEPAGE" :kind :string :value "")
             (let ((text (%text-round-trip drawing)))
               (flet ((after (name count)
                        (let ((lines (uiop:split-string (remove #\Return text) :separator '(#\Newline))))
                          (mapcar (lambda (line) (string-trim " " line)) (subseq (member name lines :test #'equal) 1 (1+ count))))))
                 (is (equal (list (format nil "~D" code) "50") (after "$ACADMAINTVER" 2)))
                 (is (equal '("3" "ANSI_1252") (after "$DWGCODEPAGE" 2))))))))

(test a-long-mtext-is-one-text-in-parts-in-the-file
  (let ((drawing (make-drawing :version :ac1032)) (text (format nil "~{~A ~}" (loop for i from 1000 to 1123 collect i))) (found '()))
    (is (equal '(250 250 120) (mapcar #'length (mtext-parts text))))
    (is (equal '(250) (mapcar #'length (mtext-parts (subseq text 0 250)))))
    (is (equal '("") (mtext-parts "")))
    (add-entity drawing (list '(0 . "MTEXT") '(100 . "AcDbEntity") '(8 . "0") '(100 . "AcDbMText") '(10 0.0d0 0.0d0 0.0d0) '(40 . 2.5d0) (cons 1 text)))
    (multiple-value-bind (file read) (%text-round-trip drawing)
      (is (every (lambda (line) (<= (length line) 251)) (uiop:split-string file :separator '(#\Newline))))
      (map-entities (lambda (entity) (push (entity-handle-data entity) found)) read)
      (is (equal text (cdr (assoc 1 (first found)))))
      (is (null (assoc 3 (first found)))))))

(test control-characters-are-written-with-a-caret
  "A tab is ^I in a DXF file, and a caret a caret and a space, as AutoCAD 2022 and BricsCAD V27 write them; a binary
file has them as they are (2026-12-26)."
  (is (equal "a^Ib^ c^M^J" (clautolisp.drawing::dxf-text-for-file (format nil "a~Cb^c~C~C" #\Tab #\Return #\Newline))))
  (loop for (text in-file) in '(("a^b" "a^ b") ("a^ b" "a^  b") ("a^Ib" "a^ Ib") ("a^^b" "a^ ^ b") ("a^" "a^ "))
        do (is (equal in-file (clautolisp.drawing::dxf-text-for-file text)))
           (is (equal text (clautolisp.drawing::dxf-text-from-file in-file))))
  ;; what stands for nothing stays
  (is (equal "a^b" (clautolisp.drawing::dxf-text-from-file "a^b")))
  (is (equal "a^" (clautolisp.drawing::dxf-text-from-file "a^")))
  ;; libredwg knows only the ends of lines
  (let ((clautolisp.drawing::*dxf-carets* :lines))
    (is (equal "a^b^J" (clautolisp.drawing::dxf-text-for-file (format nil "a^b~C" #\Newline))))
    (is (equal (format nil "a^ b~C^I" #\Newline) (clautolisp.drawing::dxf-text-from-file "a^ b^J^I"))))
  (dolist (format '(:dxf-ascii :dxf-binary))
    (let ((drawing (make-drawing :version :ac1032)) (text (format nil "1~C2^3~C4" #\Tab #\Newline)))
      (add-entity drawing (list (cons 0 "TEXT") (cons 100 "AcDbEntity") (cons 8 "0") (cons 100 "AcDbText")
                                (list 10 0d0 0d0 0d0) (cons 40 1d0) (cons 1 text)))
      (uiop:with-temporary-file (:pathname file :type "dxf")
        (write-drawing drawing file :format format)
        (let ((texts '()))
          (map-entities (lambda (entity)
                          (let ((data (entity-handle-data entity)))
                            (when (equal "TEXT" (cdr (assoc 0 data))) (push (cdr (assoc 1 data)) texts))))
                        (read-drawing file))
          (is (equal (list text) texts)))))))

(test the-properties-of-a-drawing-are-in-its-file
  (let ((drawing (make-drawing :version :ac1032)))
    (setf (clautolisp.drawing:drawing-property drawing "Title") "The title"
          (clautolisp.drawing:drawing-property drawing "Comments") (format nil "One~C~Ctwo" #\Return #\Newline)
          (clautolisp.drawing:drawing-custom-properties drawing) (list (list "Zone" "North") (list "Area" "")))
    (flet ((saved (version)
             (uiop:with-temporary-file (:pathname file :type "dxf")
               (write-drawing drawing file :format :dxf-ascii :version version)
               (read-drawing file))))
      (let ((read (saved :ac1032)))
        (is (equal "The title" (clautolisp.drawing:drawing-property read "TITLE")))
        (is (equal (format nil "One~C~Ctwo" #\Return #\Newline) (clautolisp.drawing:drawing-property read "COMMENTS")))
        (is (equal "" (clautolisp.drawing:drawing-property read "AUTHOR")))
        (is (equal '(("Zone" "North") ("Area" "")) (clautolisp.drawing:drawing-custom-properties read)))
        ;; they are no system variables
        (is (null (clautolisp.drawing:drawing-variable-cell read "TITLE")))
        (is (equal "The title" (clautolisp.drawing:drawing-property (copy-drawing read) "TITLE"))))
      ;; files of 2000 have none
      (is (equal "The title" (clautolisp.drawing:drawing-property (saved :ac1027) "TITLE")))
      (is (equal "The title" (clautolisp.drawing:drawing-property (saved :ac1018) "TITLE")))
      (is (equal "" (clautolisp.drawing:drawing-property (saved :ac1015) "TITLE"))))))

(test the-handles-of-a-sortentstable-are-kept
  "Its groups 5 say in which order the entities are drawn: they were taken for its own handle, and lost."
  (let* ((drawing (make-drawing :version :ac1032))
         (data '((0 . "SORTENTSTABLE") (5 . "ABC") (330 . "1F") (100 . "AcDbSortentsTable") (330 . "1F")
                 (331 . "20") (5 . "21") (331 . "21") (5 . "20")))
         (table (add-entity drawing data :handle "ABC" :object-p t)))
    (flet ((handles () (loop for (code . value) in (entity-handle-data table) when (eql code 5) collect value)))
      (is (equal '("ABC" "21" "20") (handles)))
      (modify-entity drawing "ABC" (subst '(331 . "22") '(331 . "20") data :test #'equal))
      (is (equal '("ABC" "21" "20") (handles))))))

(test texts-of-a-binary-file-are-in-utf-8
  "From 2007 on, as AutoCAD 2022 writes them (2026-12-26); before, with \\U+XXXX."
  (let ((text (map 'string #'code-char '(97 #xE9 #x416 #x20AC 98))))
    (loop for (version bytes) in '((:ac1032 (97 #xC3 #xA9 #xD0 #x96 #xE2 #x82 #xAC 98 0))
                                   (:ac1015 (97 #xE9 92 85 43 48 52 49 54 128 98 0)))
          do (let ((drawing (make-drawing :version version)))
               (add-entity drawing (list (cons 0 "TEXT") (cons 100 "AcDbEntity") (cons 8 "0") (cons 100 "AcDbText")
                                         (list 10 0d0 0d0 0d0) (cons 40 1d0) (cons 1 text)))
               (uiop:with-temporary-file (:pathname file :type "dxf")
                 (write-drawing drawing file :format :dxf-binary)
                 (with-open-file (stream file :element-type '(unsigned-byte 8))
                   (let ((all (make-array (file-length stream) :element-type '(unsigned-byte 8))))
                     (read-sequence all stream)
                     (is (search bytes all))))
                 (let ((texts '()))
                   (map-entities (lambda (entity)
                                   (let ((data (entity-handle-data entity)))
                                     (when (equal "TEXT" (cdr (assoc 0 data))) (push (cdr (assoc 1 data)) texts))))
                                 (read-drawing file))
                   (is (equal (list text) texts))))))
    ;; what is not in UTF-8 has one byte for each character
    (is (equal (map 'string #'code-char '(97 #xE9 98)) (clautolisp.drawing::%dxf-text-of-bytes '(97 #xE9 98))))))

(test a-number-of-a-file-is-not-read-as-a-program
  "The Lisp reader read the numbers of a DXF file: #.( ... ) in the place of one was run."
  (flet ((value (text) (clautolisp.drawing::dxf-parse-real text)))
    (loop for (text expected) in '(("1.5" 1.5d0) ("  -12" -12d0) ("+.25" 0.25d0) ("1e3" 1000d0) ("2.5E-2" 0.025d0) ("7." 7d0)
                                   ("0.1" 0.1d0) ("3.141592653589793" 3.141592653589793d0) ("1.0000000000000002" 1.0000000000000002d0)
                                   ("NAN" 0d0) ("-nan(ind)" 0d0) ("" 0d0) ("e5" 0d0) ("1e-9999" 0d0) ("0e9999" 0d0)
                                   ("1e99999" #.most-positive-double-float) ("-1e400" #.most-negative-double-float))
          do (is (= expected (value text)) "~S is ~S" text (value text)))
    (is (= 0d0 (value "#.(setf (get 'dxf-parse-real 'run) t)")))
    (uiop:with-temporary-file (:stream stream :pathname file :type "dxf" :direction :output)
      (format stream "~{~A~%~}"
              '("0" "SECTION" "2" "ENTITIES" "0" "CIRCLE" "8" "0" "10"
                "#.(cl:setf (cl:get 'cl-user::dxf-number 'cl-user::run) cl:t)" "20" "NAN" "30" "0.0" "40" "2.0" "0" "ENDSEC" "0" "EOF"))
      :close-stream
      (let ((radii '()))
        (map-entities (lambda (entity) (push (cdr (assoc 40 (entity-handle-data entity))) radii)) (read-drawing file))
        (is (equal '(2d0) radii))))
    (is (null (get 'cl-user::dxf-number 'cl-user::run)))))

(test what-the-header-of-a-file-says-of-its-text-is-kept
  "The code page it names, and no name of a visual style where a handle belongs."
  (let ((drawing (make-drawing :version :ac1032)))
    (setf (clautolisp.drawing:drawing-codepage drawing) "ANSI_1251")
    (ensure-drawing-variable drawing "INTERFEREOBJVS" :kind :string :value "Realistic")
    (is (null (clautolisp.drawing::dxf-header-pair "INTERFEREOBJVS" "Realistic")))
    (is (consp (clautolisp.drawing::dxf-header-pair "INTERFEREOBJVS" "9C")))
    (uiop:with-temporary-file (:pathname file :type "dxf")
      (write-drawing drawing file :format :dxf-ascii)
      (is (equal "ANSI_1251" (clautolisp.drawing:drawing-codepage (read-drawing file)))))))

(test only-what-is-drawn-makes-a-layer
  "A group 8 of an object is no layer; the table got one of its name."
  (uiop:with-temporary-file (:stream stream :pathname file :type "dxf" :direction :output)
    (format stream "~{~A~%~}"
            '("0" "SECTION" "2" "ENTITIES" "0" "CIRCLE" "5" "AA" "8" "Drawn" "10" "0.0" "20" "0.0" "30" "0.0" "40" "2.0"
              "0" "ENDSEC" "0" "SECTION" "2" "OBJECTS" "0" "BMDBOBJECT" "5" "AB" "100" "BmDbObject" "5" "77" "8" "Autodesk"
              "5" "78" "0" "ENDSEC" "0" "EOF"))
    :close-stream
    (let ((read (read-drawing file)))
      (is (not (null (find-table-record read :layer "Drawn"))))
      (is (null (find-table-record read :layer "Autodesk")))
      ;; nor are the groups 5 of its data its handle
      (is (equal '("AB" "77" "78")
                 (loop for (code . value) in (entity-handle-data (find-entity read "AB")) when (eql code 5) collect value))))))

(defun %release-12-text (drawing)
  "The lines of DRAWING saved as a file of release 12, and the drawing read from it."
  (uiop:with-temporary-file (:pathname file :type "dxf")
    (write-drawing drawing file :format :dxf-ascii :version :ac1009)
    (values (uiop:read-file-lines file :external-format :latin-1) (read-drawing file))))

(test a-file-of-release-12-has-its-form
  "AutoCAD 2022 refused the ones of before 2.6.198: owners, class markers, BLOCK_RECORDs, names with spaces."
  (let ((drawing (make-drawing :version :ac1032)) (long "a layer whose name is longer than "))
    (flet ((layer (name)
             (add-table-record drawing (clautolisp.drawing:make-symbol-table-record
                                        :kind :layer :name name
                                        :data (list (cons 0 "LAYER") (cons 2 name) (cons 70 0) (cons 62 3) (cons 6 "Continuous")
                                                    (cons 370 30))))
             (add-entity drawing (list (cons 0 "LINE") (cons 330 "1F") (cons 100 "AcDbEntity") (cons 8 name) (cons 370 30)
                                       (cons 100 "AcDbLine") (list 10 0d0 0d0 0d0) (list 11 1d0 1d0 0d0) (list 210 0d0 0d0 1d0)))))
      (mapc #'layer (list (concatenate 'string long "one") (concatenate 'string long "two") "a & b")))
    (add-entity drawing (list (cons 0 "HATCH") (cons 100 "AcDbEntity") (cons 8 "0")))
    (multiple-value-bind (lines read) (%release-12-text drawing)
      (is (null (intersection '("BLOCK_RECORD" "OBJECTS" "CLASSES" "HATCH" "AcDbEntity" "AcDbLine" "370" "330" "100") lines :test #'string=)))
      (is (= 1 (count "$MODEL_SPACE" (remove "$MODEL_SPACE" lines :count 1 :test #'string=) :test #'string=)))
      (is (equal '("A_LAYER_WHOSE_NAME_IS_LONG" "A_LAYER_WHOSE_NAME_IS_LO_1" "A___B")
                 (let ((layers '()))
                   (map-entities (lambda (entity) (push (cdr (assoc 8 (entity-handle-data entity))) layers)) read)
                   (nreverse layers))))
      (is (null (gethash "$MODEL_SPACE" (clautolisp.drawing:drawing-blocks read))))
      ;; the drawing has what it had
      (is (not (null (find-table-record drawing :layer "a & b")))))))

(test what-a-viewport-shows-is-in-its-xdata-in-release-12
  (let ((drawing (make-drawing :version :ac1032)))
    (add-table-record drawing (clautolisp.drawing:make-symbol-table-record
                               :kind :layer :name "Frozen" :data (list (cons 0 "LAYER") (cons 5 "77") (cons 2 "Frozen") (cons 70 0))))
    (let* ((data (list (cons 0 "VIEWPORT") (cons 100 "AcDbEntity") (cons 8 "0") (cons 100 "AcDbViewport") (list 10 5d0 5d0 0d0)
                       (cons 40 10d0) (cons 41 8d0) (cons 68 2) (cons 69 2) (list 12 3d0 4d0) (list 13 0d0 0d0) (list 14 1d0 2d0)
                       (list 15 3d0 4d0) (list 16 0d0 0d0 1d0) (list 17 7d0 8d0 9d0) (cons 42 50d0) (cons 43 0d0) (cons 44 0d0)
                       (cons 45 25d0) (cons 50 0.5d0) (cons 51 0.25d0) (cons 72 100) (cons 331 "77") (cons 90 (+ 32 128 512)))))
      (add-entity drawing data :block "*Paper_Space")
      (let ((read (nth-value 1 (%release-12-text drawing))) (found nil))
        (map-entities (lambda (entity) (setf found entity)) read)
        (let ((new (entity-handle-data found)))
          (loop for code in '(10 40 41 68 69 12 13 14 15 16 17 42 43 44 45 50 51 72 90)
                do (is (equalp (assoc code data) (assoc code new)) "~A: ~S" code (assoc code new)))
          (is (equal "FROZEN" (clautolisp.drawing:symbol-table-record-name
                               (clautolisp.drawing:find-table-record-by-handle read (cdr (assoc 331 new)))))))))))

(test what-is-on-the-sheet-is-not-in-the-model
  "An entity with a reactor, whose handle is its first 330, and one of a file of release 12, without an owner, were."
  (flet ((blocks (&rest entity)
           (uiop:with-temporary-file (:stream stream :pathname file :type "dxf" :direction :output)
             (format stream "~{~A~%~}"
                     (append '("0" "SECTION" "2" "TABLES" "0" "TABLE" "2" "BLOCK_RECORD" "5" "1" "70" "2"
                               "0" "BLOCK_RECORD" "5" "10" "2" "*Model_Space" "0" "BLOCK_RECORD" "5" "11" "2" "*Paper_Space"
                               "0" "ENDTAB" "0" "ENDSEC" "0" "SECTION" "2" "ENTITIES" "0" "CIRCLE" "5" "AA")
                             entity '("10" "0.0" "20" "0.0" "30" "0.0" "40" "2.0" "0" "ENDSEC" "0" "EOF")))
             :close-stream
             (entity-handle-block (find-entity (read-drawing file) "AA")))))
    (is (equal "*Paper_Space" (blocks "102" "{ACAD_REACTORS" "330" "99" "102" "}" "330" "11" "100" "AcDbEntity" "67" "1" "8" "0"
                                      "100" "AcDbCircle")))
    (is (equal "*Paper_Space" (blocks "67" "1" "8" "0")))
    (is (member (blocks "330" "10" "100" "AcDbEntity" "8" "0" "100" "AcDbCircle") '(nil "*Model_Space") :test #'equal))))

;;;; A body that was moved has a record "transform".

(defparameter *turned-and-moved* '(((0 1 0) (-1 0 0) (0 0 1)) (10 20 30) 2))

(defun %transform-numbers (lines)
  (multiple-value-bind (rows place scale) (acis-transform lines) (mapcar #'round (append (reduce #'append rows) place (list scale)))))

(test acis-data-get-a-transform
  (let ((moved (apply #'acis-with-transform *a-disc* *turned-and-moved*)) (numbers '(0 1 0 -1 0 0 0 0 1 10 20 30 2)))
    (is (= 1 (count-if (lambda (line) (search "transform $-1" line)) moved)))
    (is (search " rotate no_reflect no_shear #" (find-if (lambda (line) (search "transform $-1" line)) moved)))
    (is (equal numbers (%transform-numbers moved)))
    ;; a second one takes its place
    (let ((again (acis-with-transform moved '((1 0 0) (0 1 0) (0 0 -1)) '(0 0 5) 1)))
      (is (= (length moved) (length again)))
      (is (search " reflect no_shear #" (find-if (lambda (line) (search "transform $-1" line)) again)))
      (is (equal '(1 0 0 0 1 0 0 0 -1 0 0 5 1) (%transform-numbers again))))
    (is (equal numbers (%transform-numbers (acis-lines-of-bytes (acis-bytes moved)))))))

(test the-transform-of-bricscad-is-read
  ;; BricsCAD V25 and V27 write all numbers and words of the record as one string, with the tag 18 and a length of 4 bytes.
  (let* ((bytes (acis-bytes (apply #'acis-with-transform *a-disc* *turned-and-moved*)))
         (from (+ (search (map 'vector #'char-code "transform") bytes) 9 10))
         (to (+ from (* 4 25) 9 3))
         (text (map 'vector #'char-code "0 1 0 -1 0 0 0 0 1 10 20 30 2 rotate no_reflect no_shear "))
         (theirs (concatenate '(vector (unsigned-byte 8)) (subseq bytes 0 from) (vector 18 (length text) 0 0 0) text (subseq bytes to))))
    (is (= 17 (aref bytes to)))
    (is (equal '(0 1 0 -1 0 0 0 0 1 10 20 30 2) (%transform-numbers (acis-lines-of-bytes theirs))))))

(test a-solid-has-its-history-pointer-in-the-file
  ;; AutoCAD 2022 refuses a file of 2007 or later with a 3DSOLID without its group 350.
  (flet ((pointers (version &rest groups)
           (let ((drawing (make-drawing :version version)))
             (add-entity drawing (append (list (cons 0 "3DSOLID") (cons 100 "AcDbEntity") (cons 8 "0") (cons 100 "AcDbModelerGeometry") (cons 70 1))
                                         (acis-groups *a-disc*) (list (cons 100 "AcDb3dSolid")) groups))
             (let ((text (%text-round-trip drawing)) (start 0))
               (setf start (search "AcDb3dSolid" text))
               (and start (let ((lines (uiop:split-string (subseq text start) :separator '(#\Newline #\Return))))
                            (mapcar (lambda (line) (string-trim " " line)) (subseq (remove "" lines :test #'equal) 1 3))))))))
    (is (equal '("350" "0") (pointers :ac1032)))
    (is (equal '("350" "0") (pointers :ac1024)))
    (is (equal '("350" "0") (pointers :ac1024 (cons 350 "0"))))
    (is (not (equal '("350" "0") (pointers :ac1018))))))

;; LibreDWG says 400 in the first line of any text that it writes as a DWG file, so the text must be of ACIS 4: AutoCAD 2022
;; refuses the file of another one.
(test solids-on-their-way-to-a-dwg-file-are-of-acis-4
  (let ((data (append (list (cons 0 "3DSOLID") (cons 100 "AcDbEntity") (cons 8 "0") (cons 100 "AcDbModelerGeometry") (cons 70 1))
                      (acis-groups (acis-lines-of-bytes (acis-bytes *a-disc*))) (list (cons 100 "AcDb3dSolid")))))
    (flet ((first-line (for-dwg version)
             (let* ((clautolisp.drawing::*dxf-defaults-written* for-dwg) (clautolisp.drawing::*dxf-output-version* version)
                    (line (cdr (assoc 1 (clautolisp.drawing::%acis-for-file data)))))
               (subseq (clautolisp.drawing::acis-turned-line line) 0 4))))
      (is (equal '("400 " "400 " "400 ") (mapcar (lambda (version) (first-line t version)) '(:ac1015 :ac1018 :ac1024))))
      (is (equal '("400 " "2080" "2150") (mapcar (lambda (version) (first-line nil version)) '(:ac1015 :ac1018 :ac1024)))))))

(test acis-text-of-older-formats
  ;; Measured: DXFOUT of AutoCAD 2022 as 2010, 2007, 2004 and 2000.
  (let ((lines (acis-lines-of-bytes (acis-bytes (apply #'acis-with-transform *a-disc* *turned-and-moved*)))))
    (flet ((record (name lines) (find-if (lambda (line) (eql 0 (search name line))) lines)))
      (loop for (format header vertex edge) in '(("AC1024" "21500 13 2 24" "vertex $-1 -1 $-1 $8 2 $11 #" " @7 unknown #")
                                                 ("AC1021" "21200 13 2 26" "vertex $-1 -1 $-1 $8 2 $11 #" " @7 unknown #")
                                                 ("AC1018" "20800 13 2 0" "vertex $-1 -1 $-1 $8 $11 #" " @7 unknown #")
                                                 ("AC1015" "400 12 1 0" "vertex $-1 $7 $10 #" "edge $-1 $8 $8 $6 $9 forward #"))
            for old = (clautolisp.drawing::acis-lines-for-format lines format)
            do (is (string= header (string-right-trim " " (first old))))
               (is (string= vertex (string-trim " " (record "vertex " old))) "~A: ~A" format (record "vertex " old))
               (is (search edge (record "edge " old)) "~A: ~A" format (record "edge " old))
               (is (eq (string= format "AC1015") (null (record "asmheader " old)))))
      ;; what is old enough stays as it is
      (is (equal *a-disc* (clautolisp.drawing::acis-lines-for-format *a-disc* "AC1018")))
      (is (search "forward #" (record "edge " (clautolisp.drawing::acis-lines-for-format *a-disc* "AC1015")))))))

(defun %references-moved (line)
  "The record LINE with its references to the records after the first one more."
  (format nil "~{~A~^ ~}"
          (loop for token in (uiop:split-string line :separator " ")
                for to = (and (< 1 (length token)) (char= #\$ (char token 0)) (parse-integer token :start 1 :junk-allowed t))
                collect (if (and to (<= 1 to)) (format nil "$~D" (1+ to)) token))))

(test attributes-of-a-body-are-left-out-of-older-formats
  "The settings that only a program's attributes point to go with them, and the numbers of the records that stay follow."
  (let* ((plain (acis-lines-of-bytes (acis-bytes *a-disc*)))
         (more (append (subseq plain 0 4) (list "eye_refinement $-1 -1 @5 grid  1 #") (mapcar #'%references-moved (nthcdr 4 plain)))))
    (is (eql 0 (search "asmheader" (fourth plain))))
    (dolist (format '("AC1024" "AC1018" "AC1015"))
      (is (equal (nthcdr 3 (clautolisp.drawing::acis-lines-for-format plain format))
                 (nthcdr 3 (clautolisp.drawing::acis-lines-for-format more format)))
          "~A" format))))

(test acis-4-text-is-read-as-the-newest
  "Before version 7 a record began with its attribute only and an edge had no parameters: they are of its vertices and its curve.
Checked against the same solids saved by AutoCAD 2022 as 2018 and as 2000."
  (flet ((edges (lines) (remove "edge " lines :test-not (lambda (name line) (eql 0 (search name line)))))
         (back (lines) (acis-lines-as-now (clautolisp.drawing::acis-lines-for-format lines "AC1015"))))
    (let* ((now (acis-lines-of-bytes (acis-bytes *a-disc*))) (again (back now)))
      (is (equal "22300" (subseq (first again) 0 5)))
      (is (equal (nthcdr 4 now) (nthcdr 4 again))))
    ;; a quarter against its ellipse and a segment, in a body of no meaning
    (let* ((now (acis-lines-of-bytes
                 (acis-bytes '("700 0 1 0 " "@1 a @1 b @1 c " "1 1e-6 1e-10 "
                               "edge $-1 -1 $-1 $2 -3.1415926535897931 $1 -1.5707963267948966 $-1 $3 reversed @7 unknown #"
                               "vertex $-1 -1 $-1 $0 $4 #" "vertex $-1 -1 $-1 $0 $5 #"
                               "ellipse-curve $-1 -1 $-1 10 0 0 0 0 1 4 0 0 0.5 I I #"
                               "point $-1 -1 $-1 10 2 0 #" "point $-1 -1 $-1 6 0 0 #"
                               "edge $-1 -1 $-1 $1 0 $2 4.4721359549995796 $-1 $7 forward @7 unknown #"
                               "straight-curve $-1 -1 $-1 10 2 0 -0.89442719099991586 -0.44721359549995793 0 I I #" "End-of-ACIS-data "))))
           (again (back now)))
      (is (= 2 (length (edges again))))
      (loop for mine in (edges again) for theirs in (edges now)
            do (is (every (lambda (a b) (let ((x (clautolisp.drawing::acis-text-number a)) (y (clautolisp.drawing::acis-text-number b)))
                                          (if (and x y) (< (abs (- x y)) 1d-12) (equal a b))))
                          (uiop:split-string mine :separator " ") (uiop:split-string theirs :separator " "))
                   "~A~%~A" mine theirs)))
    ;; such a body can be moved
    (let ((moved (acis-with-transform (clautolisp.drawing::acis-lines-for-format *a-disc* "AC1015") '((1 0 0) (0 1 0) (0 0 1)) '(5 6 7) 1)))
      (is (equal '(1 0 0 0 1 0 0 0 1 5 6 7 1) (%transform-numbers moved))))
    ;; on a curve that nobody here knows an edge has no parameters
    (is (null (clautolisp.drawing:acis-typed-records
               '("400 0 1 0 " "" "" "edge $-1 $1 $1 $-1 $3 forward #" "vertex $-1 $0 $2 #" "point $-1 1 2 3 #" "point $-1 1 2 3 #"))))))

(test a-coedge-has-its-integer-from-version-218-on
  ;; Measured: the solids of a file of AutoCAD 2013. The references count the header that these lines do not have.
  (flet ((coedge (version line)
           (first (last (clautolisp.drawing:acis-typed-records (list (format nil "~D 1 2 4 " version) "" "" line))))))
    (is (equal '((:integer . 0) (:ref . 4)) (last (coedge 21500 "coedge $-1 -1 $-1 $0 $0 $-1 $1 forward $2 $3 #") 2)))
    (is (equal '((:integer . 5) (:ref . 4)) (last (coedge 21800 "coedge $-1 -1 $-1 $0 $0 $-1 $1 forward $2 5 $3 #") 2)))))

;; Measured: the solids of LOFT of AutoCAD 2022 with splines have edges of this kind, in text and in bytes.
(test edges-with-a-tolerance-are-read-as-plain-ones
  (flet ((told (line)
           (loop for (name more) in '(("coedge" "0 6.2831853071795862 $-1 0 -1 $-1 0 F") ("edge" "0.00034 0") ("vertex" "0.00034"))
                 when (eql 0 (search (format nil "~A " name) line))
                   return (format nil "t~A-~A~A~A #" name name (subseq line (length name) (position #\# line :from-end t)) more)
                 finally (return line)))
         (records (lines) (clautolisp.drawing:acis-typed-records lines)))
    (let* ((plain (acis-lines-of-bytes (acis-bytes *a-disc*))) (with (mapcar #'told plain)))
      (is (= 3 (count-if (lambda (line) (eql 0 (search "t" line :end2 1))) (remove "tr" with :test (lambda (a b) (eql 0 (search a b)))))))
      (is (equalp (records plain) (records with)))
      ;; in bytes the name has two parts
      (let ((bytes (acis-bytes *a-disc*)))
        (loop for name in '("coedge" "edge" "vertex")
              for word = (concatenate 'vector (list 13 (length name)) (map 'vector #'char-code name)) for at = (search word bytes)
              do (setf bytes (concatenate '(vector (unsigned-byte 8)) (subseq bytes 0 at) (list 14 (1+ (length name)) (char-code #\t))
                                          (map 'vector #'char-code name) (subseq bytes at))))
        (is (equalp (records plain) (records (acis-lines-of-bytes bytes))))))))

;; Measured: a taper or a loft of splines is an exactsur in the older files of AutoCAD 2022, a sweep_sur or a loft_spl_sur in those of 2018,
;; and a sweepsur or a skinsur in all those of BricsCAD V25. What they were made of comes first, and then the whole surface.
(test a-surface-with-its-points-after-what-it-was-made-of
  (flet ((sheet (text)
           (let ((tokens (uiop:split-string text :separator " "))) (clautolisp.drawing::%sheet-of-tokens (lambda () (pop tokens)))))
         (net (middle)
           (format nil "nubs 1 2 open open none none 2 2 0 1 4 1 0 2 1 2 0 0 0 4 0 0 ~A 0 1 3 4 1 3 0 0 0 0 0 }" middle)))
    (let* ((net (net "0 0.5 1.5 4 0.5 1.5")) (plain (sheet (format nil "{ exactsur full ~A" net))))
      (is (eq :ruled (first plain)))
      (is (equal '((0.0d0 1.0d0 3.0d0) (4.0d0 1.0d0 3.0d0)) (fifth plain)))
      (dolist (before '("{ exact_spl_sur 20900 full" "{ sweepsur normal intcurve forward { exactcur nubs 1 open 2 0 1 4 1 0 0 0 4 0 0 0 } I I 0 0 1"
                        "{ skinsur FALSE ISO SKIN 2 { exactcur nubs 1 open 2 0 1 4 1 0 0 0 4 0 0 0 } 0 full" "{ loft_spl_sur 21500 2 0 full"))
        (is (equal plain (sheet (format nil "~A ~A" before net))) "~A" before)))
    ;; one that is not made of lines, and one without its points
    (is (null (sheet (format nil "{ exactsur full ~A" (net "0 0.5 2 4 0.5 2")))))
    (is (null (sheet "{ skinsur FALSE ISO SKIN 2 { exactcur nubs 1 open 2 0 1 4 1 0 0 0 4 0 0 0 } 0 none }")))))

(test no-ucs-is-written-as-an-empty-name
  ;; GETVAR of UCSBASE is "." on BricsCAD; AutoCAD 2022 refused each DWG file with that name in it.
  (dolist (name '("UCSBASE" "PUCSBASE"))
    (is (equal '(2 . "") (clautolisp.drawing::dxf-header-pair name ".")) "~A" name)
    (is (equal '(2 . "MINE") (clautolisp.drawing::dxf-header-pair name "MINE")) "~A" name)))

(test classes-of-the-format-of-2000-have-no-count
  ;; AutoCAD 2022 refuses a file of 2000 with a group 91 in a CLASS.
  (dolist (case '((:ac1015 nil) (:ac1018 t)))
    (let ((drawing (make-drawing :version (first case))))
      (add-entity drawing (list (cons 0 "WIPEOUT") (cons 100 "AcDbEntity") (cons 8 "0") (cons 100 "AcDbWipeout")))
      (let* ((text (%text-round-trip drawing)) (from (search "CLASSES" text)) (class (and from (subseq text from (search "ENDSEC" text :start2 from)))))
        (is (not (null class)))
        (is (eq (second case) (and class (search "AcDbWipeout" class) (find "91" (uiop:split-string class :separator '(#\Space #\Return #\Newline)) :test #'equal) t)))))))
