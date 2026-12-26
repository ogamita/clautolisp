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
    (is (find 3 data :key #'car))
    (is (equal (list "700 0 1 0 " long) (acis-lines data)))))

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
