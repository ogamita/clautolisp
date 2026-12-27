(in-package #:clautolisp.drawing.tests)

(in-suite drawing-suite)

;;;; What a DXF file of 2000 to 2013 lacks, or says in another way, compared with files that AutoCAD 2022 saved in these
;;;; formats: one group that is newer than the format, and AutoCAD refuses the whole file.

(defun %for-format (data &rest formats)
  (mapcar (lambda (format) (clautolisp.drawing::groups-for-format data format)) formats))

(defun %codes-of (data) (mapcar #'car data))

(test groups-newer-than-the-format-are-left-out
  (let ((dimension '((0 . "DIMENSION") (5 . "1F") (100 . "AcDbEntity") (8 . "0") (420 . 255) (440 . 33554559) (100 . "AcDbDimension") (280 . 0)
                     (2 . "*D1") (70 . 32) (73 . 0) (74 . 0) (75 . 0) (3 . "Standard") (100 . "AcDbAlignedDimension") (73 . 5)
                     (-3 ("A" (280 . 1) (1070 . 73))))))
    (destructuring-bind (now since-2010 since-2007 since-2004 since-2000) (%for-format dimension "AC1032" "AC1024" "AC1021" "AC1018" "AC1015")
      (is (equal dimension now))
      (is (equal dimension since-2010))
      (is (equal (remove '(280 . 0) dimension :test #'equal) since-2007))
      ;; the 73 of another class stays, and so do extended data
      (is (equal '(0 5 100 8 420 440 100 2 70 3 100 73 -3) (%codes-of since-2004)))
      (is (equal '(0 5 100 8 100 2 70 3 100 73 -3) (%codes-of since-2000)))
      (is (equal (last dimension 2) (last since-2000 2)))))
  (let ((hatch '((0 . "HATCH") (100 . "AcDbEntity") (100 . "AcDbHatch") (2 . "SOLID") (98 . 0) (450 . 0) (451 . 0) (460 . 0.0d0) (470 . ""))))
    (is (equal (list hatch (subseq hatch 0 5)) (%for-format hatch "AC1018" "AC1015"))))
  ;; a picture of a proxy
  (let ((wipeout '((0 . "WIPEOUT") (100 . "AcDbEntity") (160 . 2) (310 . "0102") (100 . "AcDbWipeout") (290 . 0))))
    (is (equal '((0 . "WIPEOUT") (100 . "AcDbEntity") (92 . 2) (310 . "0102") (100 . "AcDbWipeout"))
               (first (%for-format wipeout "AC1021")))))
  ;; the last 295 of a multileader, not that of its context
  (let ((leader '((0 . "MULTILEADER") (100 . "AcDbMLeader") (270 . 2) (300 . "CONTEXT_DATA{") (295 . 0) (272 . 9) (301 . "}") (45 . 1.0d0) (271 . 0) (295 . 0))))
    (is (equal (butlast leader) (first (%for-format leader "AC1024"))))
    (is (equal '(0 100 300 295 301 45 1001 1070) (%codes-of (first (%for-format leader "AC1021"))))))
  (let ((style '((0 . "TABLESTYLE") (100 . "AcDbTableStyle") (280 . 0) (3 . "S") (70 . 0) (280 . 1) (281 . 0) (7 . "Standard") (90 . 512) (91 . 0) (1 . ""))))
    (is (equal '(0 100 3 70 280 281 7 90 91 1) (%codes-of (first (%for-format style "AC1021")))))
    (is (equal '(0 100 3 70 280 281 7) (%codes-of (first (%for-format style "AC1018")))))))

(defparameter *a-visual-style*
  (append '((0 . "VISUALSTYLE") (5 . "2F") (100 . "AcDbVisualStyle") (2 . "Dim") (70 . 27) (177 . 3) (291 . 1) (70 . 58))
          (loop for (code . value) in '((90 . 1) (90 . 2) (90 . 3) (90 . 0) (40 . 0.6d0) (40 . 30.0d0) (62 . 7) (90 . 4) (90 . 5) (62 . 8) (62 . 257)
                                        (90 . 6) (90 . 7) (40 . 1.5d0) (90 . 8) (62 . 9) (40 . 2.5d0) (90 . 9) (90 . 10) (90 . 11) (62 . 12) (90 . 13)
                                        (90 . 14) (90 . 15) (290 . 1) (90 . 16) (40 . -50.0d0) (90 . 17) (290 . 0) (290 . 1))
                collect (cons code value)
                when (and (eql code 62) (eql value 9)) append '((420 . 255))
                collect (cons 176 1)))
  "A visual style as in a file of 2018: 58 values, of which these are the first 30.")

(test visual-styles-of-older-formats
  (destructuring-bind (since-2010 since-2004)
      ;; the note of the version is another test's
      (mapcar #'clautolisp.drawing::%without-version-note (%for-format *a-visual-style* "AC1024" "AC1018"))
    (is (equal '((70 . 27) (177 . 2) (291 . 1) (71 . 1) (176 . 1) (72 . 2) (176 . 1) (73 . 3) (176 . 1) (90 . 0) (176 . 1) (40 . 0.6d0) (176 . 1)
                 (41 . 30.0d0) (176 . 1) (63 . 7) (176 . 1))
               (subseq since-2010 4 21)))
    (is (equal '((173 . 17) (176 . 1)) (last since-2010 2)))
    (is (equal '((66 . 9) (424 . 255) (176 . 1)) (subseq (member 66 since-2010 :key #'car) 0 3)))
    (is (equal '((0 . "VISUALSTYLE") (5 . "2F") (100 . "AcDbVisualStyle") (2 . "Dim") (70 . 27) (71 . 1) (72 . 2) (73 . 3) (90 . 0) (40 . -0.6d0)
                 (41 . -30.0d0) (62 . 5) (63 . 7) (74 . 4) (91 . 5) (64 . 8) (65 . 257) (75 . 6) (175 . 7) (42 . 1.5d0) (92 . 8) (66 . 9)
                 (424 . 255) (43 . 2.5d0) (76 . 9) (77 . 10) (78 . 11) (67 . 12) (79 . 13) (170 . 14) (171 . 15) (290 . 1) (174 . 0) (93 . 16)
                 (44 . -50.0d0) (173 . 17) (291 . 1) (45 . 0.0d0))
               since-2004))
    ;; read again: the rest as AutoCAD 2022 fills it in
    (dolist (old (list since-2010 since-2004))
      (let ((now (clautolisp.drawing::groups-as-now old)))
        (is (equal (subseq *a-visual-style* 0 65)
                   (subseq now 0 65)))
        (is (= 58 (count 176 now :key #'car)))
        (is (equal '((62 . 256) (176 . 0) (40 . 1.0d0) (176 . 0) (90 . 2) (176 . 1) (1 . "strokes_ogs.tif") (176 . 1) (290 . 0) (176 . 1)
                     (40 . 1.0d0) (176 . 1) (40 . 1.0d0) (176 . 1))
                   (last now 14)))
        (is (equal old (clautolisp.drawing::%without-version-note
                        (first (%for-format now (if (eq old since-2010) "AC1024" "AC1018"))))))))
    ;; one that has that form already stays
    (is (equal since-2010 (clautolisp.drawing::%without-version-note (first (%for-format since-2010 "AC1024")))))))

(test versions-of-objects-are-noted-in-older-formats
  (let ((note '((1001 . "ACAD") (1000 . "AcDbSavedByObjectVersion") (1070 . 0))))
    (destructuring-bind (now since-2013 since-2000) (%for-format *a-visual-style* "AC1032" "AC1027" "AC1015")
      (is (null (member 1001 now :key #'car)))
      (is (equal note (last since-2013 3)))
      (is (equal note (last since-2000 3)))
      ;; said once, and not kept on reading
      (is (= 1 (count 1001 (first (%for-format since-2013 "AC1027")) :key #'car)))
      (is (null (member 1001 (clautolisp.drawing::groups-as-now since-2013) :key #'car)))))
  ;; Two steps in the history of a solid and the surfaces that they make have it before 2007, the other steps never; a light and a sun as long as a visual style.
  ;; Measured in files that AutoCAD 2022 saved as 2000 and 2018; without the first two it refuses the DWG file of 2000.
  (loop for (type . noted) in '(("ACSH_SWEEP_CLASS" t nil nil nil) ("ACSH_EXTRUSION_CLASS" t nil nil nil) ("ACSH_LOFT_CLASS" nil nil nil nil)
                                ("EXTRUDEDSURFACE" t nil nil nil) ("REVOLVEDSURFACE" t nil nil nil) ("SWEPTSURFACE" t nil nil nil)
                                ("ACSH_REVOLVE_CLASS" nil nil nil nil) ("LIGHT" t t t nil) ("SUN" t t t nil))
        for made = (%for-format `((0 . ,type) (5 . "2F")) "AC1015" "AC1021" "AC1027" "AC1032")
        do (is (equal noted (mapcar (lambda (data) (and (member 1001 data :key #'car) t)) made)) "~A" type)
           (is (null (member 1001 (clautolisp.drawing::groups-as-now (first made)) :key #'car)) "~A" type))
  (dolist (type '("MLEADERSTYLE" "MULTILEADER"))
    (destructuring-bind (since-2010 since-2007) (%for-format `((0 . ,type) (5 . "2F")) "AC1024" "AC1021")
      (is (null (member 1001 since-2010 :key #'car)))
      (is (equal '((1001 . "ACAD_MLEADERVER") (1070 . 2)) (last since-2007 2)))))
  ;; beside extended data of its own
  (is (equal '((0 . "MULTILEADER") (-3 ("A" (1070 . 1)) ("ACAD_MLEADERVER" (1070 . 2))))
             (first (%for-format '((0 . "MULTILEADER") (-3 ("A" (1070 . 1)))) "AC1018"))))
  ;; the application is registered in the file, and not in the drawing
  (let ((d (clautolisp.drawing:make-drawing-from-template :name "T.dwg"))
        (path (format nil "~Aclal-version-notes-~D.dxf" (namestring (uiop:temporary-directory)) (get-internal-real-time))))
    (flet ((places (version)
             (unwind-protect
                  (progn (clautolisp.drawing:write-drawing d path :format :dxf-ascii :version version)
                         ;; the code before the name
                         (loop for (code value) on (mapcar (lambda (line) (string-trim " " line)) (uiop:read-file-lines path :external-format :latin-1))
                               when (equal value "ACAD_MLEADERVER") collect code))
               (ignore-errors (delete-file path)))))
      (is (equal '() (places :ac1018)))
      (clautolisp.drawing:add-entity d '((0 . "MULTILEADER") (100 . "AcDbEntity") (8 . "0") (100 . "AcDbMLeader")))
      (clautolisp.drawing:add-entity d '((0 . "MLEADERSTYLE") (100 . "AcDbMLeaderStyle")))
      (is (null (clautolisp.drawing:find-table-record d :appid "ACAD_MLEADERVER")))
      (is (equal '("2" "1001" "1001") (places :ac1018)))
      (is (equal '() (places :ac1032)))
      (is (null (clautolisp.drawing:find-table-record d :appid "ACAD_MLEADERVER"))))))

(defun %a-value (kind type text &rest value)
  (append (list (cons 301 "CELL_VALUE") (cons 93 kind) (cons 90 type)) value
          (list (cons 94 0) (cons 300 "") (cons 302 text) (cons 304 "ACVALUE_END"))))

(defparameter *a-table*
  (flet ((cell (kind flags &rest more) (append (list (cons 171 kind) (cons 172 0) (cons 175 1) (cons 91 flags) (cons 178 0) (cons 145 0.0d0)) more)))
    (append '((0 . "ACAD_TABLE") (100 . "AcDbEntity") (100 . "AcDbTable") (280 . 0) (342 . "64") (90 . 22) (91 . 1) (92 . 5) (93 . 1) (280 . 1) (141 . 9.0d0) (142 . 40.0d0))
            (apply #'cell 1 262144 (cons 92 0) (%a-value 6 4 "Title" (cons 1 "Title")))
            (apply #'cell 1 454336 (cons 279 50) (cons 69 3) (cons 288 1) (cons 92 0) (%a-value 6 4 "grid" (cons 1 "grid")))
            (apply #'cell 1 0 (cons 92 0) (cons 344 "BB") (%a-value 1 4 ""))
            (apply #'cell 2 0 (cons 340 "1A") (cons 144 4.4d0) (cons 92 0) (%a-value 1 4 ""))
            (apply #'cell 1 0 (cons 92 0) (%a-value 7 0 ""))
            '((-3 ("A" (1070 . 1))))))
  "One row of five cells: a text, one with its own settings, a field, a block, nothing.")

(test cells-of-tables-before-2007
  (let ((old (first (%for-format *a-table* "AC1018"))))
    (is (equal '((0 . "ACAD_TABLE") (100 . "AcDbEntity") (100 . "AcDbTable") (342 . "64") (90 . 22) (91 . 1) (92 . 5) (93 . 1) (280 . 1) (141 . 9.0d0) (142 . 40.0d0)
                 (171 . 1) (172 . 0) (175 . 1) (177 . 0) (178 . 0) (145 . 0.0d0) (1 . "Title")
                 (171 . 1) (172 . 0) (175 . 1) (177 . -4416) (178 . 0) (145 . 0.0d0) (1 . "grid") (279 . 50) (69 . 3) (288 . 1)
                 (171 . 1) (172 . 0) (175 . 1) (177 . 0) (178 . 0) (145 . 0.0d0) (344 . "BB")
                 (171 . 2) (172 . 0) (175 . 1) (177 . 0) (178 . 0) (145 . 0.0d0) (340 . "1A") (144 . 4.4d0)
                 (171 . 1) (172 . 0) (175 . 1) (177 . 0) (178 . 0) (145 . 0.0d0) (1 . "")
                 (-3 ("A" (1070 . 1))))
               old))
    ;; and back, but for the first group
    (is (equal (remove '(280 . 0) *a-table* :test #'equal) (clautolisp.drawing::groups-as-now old))))
  (is (equal *a-table* (clautolisp.drawing::groups-as-now *a-table*)))
  ;; a long text is in groups 2 and 1
  (let* ((text (make-string 600 :initial-element #\x))
         (old (first (%for-format `((0 . "ACAD_TABLE") (100 . "AcDbTable") (171 . 1) (91 . 262144) (145 . 0.0d0) (92 . 0) ,@(%a-value 6 4 text (cons 1 text)))
                                  "AC1015"))))
    (is (equal '((2 . 250) (2 . 250) (1 . 100)) (loop for (code . value) in old when (member code '(1 2)) collect (cons code (length value)))))
    (is (equal text (cdr (assoc 302 (clautolisp.drawing::groups-as-now old)))))))

(test fields-before-2007
  (let* ((field '((0 . "FIELD") (100 . "AcDbField") (1 . "AcExpr") (2 . "\\AcExpr (1+2)") (90 . 0) (97 . 0) (91 . 0) (92 . 0) (94 . 59) (95 . 2) (96 . 0)
                  (300 . "") (93 . 1) (6 . "OPTION") (93 . 0) (90 . 2) (140 . 63.0d0) (94 . 0) (300 . "") (302 . "") (304 . "ACVALUE_END")
                  (7 . "ACFD_FIELD_VALUE") (93 . 0) (90 . 0) (94 . 0) (300 . "") (302 . "") (304 . "ACVALUE_END") (301 . "") (98 . 0)))
         (old (first (%for-format field "AC1018"))))
    (is (equal (list field) (%for-format field "AC1021")))
    (is (equal '((0 . "FIELD") (100 . "AcDbField") (1 . "AcExpr") (2 . "\\AcExpr (1+2)") (90 . 0) (97 . 0) (4 . "") (91 . 0) (92 . 0) (94 . 59) (95 . 2)
                 (96 . 0) (300 . "") (93 . 1) (6 . "OPTION") (90 . 2) (140 . 63.0d0) (7 . "ACFD_FIELD_VALUE") (90 . 0) (91 . 0) (301 . "") (98 . 0))
               old))
    (is (equal field (remove '(4 . "") (clautolisp.drawing::groups-as-now old) :test #'equal)))))

(test a-saved-file-follows-its-format
  ;; the drawing itself keeps what the file can't have
  (let ((drawing (make-drawing :version :ac1032)))
    (add-entity drawing *a-table*)
    (add-entity drawing '((0 . "LINE") (100 . "AcDbEntity") (8 . "0") (62 . 1) (420 . 255) (100 . "AcDbLine") (10 0.0d0 0.0d0 0.0d0) (11 1.0d0 0.0d0 0.0d0)))
    (uiop:with-temporary-file (:pathname file :type "dxf")
      (write-drawing drawing file :format :dxf-ascii :version :ac1015)
      (let ((back (read-drawing file)) (types '()))
        (do-entities (entity back)
          (let ((data (entity-handle-data entity)))
            (push (cdr (assoc 0 data)) types)
            (is (null (assoc 420 data)))
            (when (equal "ACAD_TABLE" (cdr (assoc 0 data)))
              (is (equal '("Title" "grid" "" "" "") (loop for (code . value) in data when (eql code 302) collect value))))))
        (is (equal '("ACAD_TABLE" "LINE") (sort types #'string<)))))
    (let ((kept 0))
      (do-entities (entity drawing) (when (assoc 420 (entity-handle-data entity)) (incf kept)))
      (is (= 1 kept)))))

(test the-contents-of-tables-stay-out-of-old-files
  ;; AutoCAD 2022 refuses a file of 2004 with a TABLECONTENT.
  (let ((drawing (make-drawing :version :ac1032)))
    (flet ((object (handle &rest data) (add-entity drawing data :handle handle :object-p t)))
      (object "1A0" '(0 . "DICTIONARY") '(330 . "0") '(100 . "AcDbDictionary") '(281 . 1) '(3 . "LOST") '(360 . "1A1") '(3 . "KEPT") '(360 . "1A3")
              '(3 . "STYLES") '(360 . "1A4"))
      (object "1A1" '(0 . "XRECORD") '(330 . "1A0") '(100 . "AcDbXrecord") '(280 . 1) '(360 . "1A2"))
      (object "1A2" '(0 . "TABLECONTENT") '(330 . "1A1") '(100 . "AcDbLinkedData"))
      (object "1A3" '(0 . "XRECORD") '(330 . "1A0") '(100 . "AcDbXrecord") '(280 . 1) '(330 . "1A2"))
      (setf (clautolisp.drawing:drawing-root-dictionary-handle drawing) "1A0")
      (object "1A4" '(0 . "CELLSTYLEMAP") '(330 . "1A0") '(100 . "AcDbCellStyleMap") '(90 . 0)))
    (flet ((saved (version)
             (uiop:with-temporary-file (:pathname file :type "dxf")
               (write-drawing drawing file :format :dxf-ascii :version version)
               (let ((back (read-drawing file)))
                 (lambda (handle) (let ((entity (find-entity back handle))) (and entity (entity-handle-data entity))))))))
      (let ((new (saved :ac1021)) (old (saved :ac1018)))
        (is (equal '(t t t t t) (mapcar (lambda (handle) (and (funcall new handle) t)) '("1A0" "1A1" "1A2" "1A3" "1A4"))))
        (is (equal '(t nil nil t nil) (mapcar (lambda (handle) (and (funcall old handle) t)) '("1A0" "1A1" "1A2" "1A3" "1A4"))))
        (is (equal '("KEPT") (loop for (code . value) in (funcall old "1A0") when (and (eql code 3) (not (equal value "ACAD_PLOTSTYLENAME"))) collect value)))
        (is (equal "0" (cdr (first (last (funcall old "1A3"))))))))))

(test spline-edges-of-hatches-before-2010
  ;; They have no number of fit points: AutoCAD 2022 refused a file of 2007 that had it.
  (let* ((spline '((72 . 4) (94 . 2) (73 . 0) (74 . 0) (95 . 6) (96 . 3) (40 . 0.0d0) (40 . 1.0d0) (10 0.0d0 0.0d0) (10 1.0d0 1.0d0) (10 2.0d0 0.0d0)))
         (head '((0 . "HATCH") (100 . "AcDbEntity") (100 . "AcDbHatch") (2 . "ANSI31") (91 . 2)))
         (box '((92 . 7) (72 . 0) (73 . 1) (93 . 2) (10 0.0d0 0.0d0) (10 9.0d0 9.0d0) (97 . 0)))
         (end '((75 . 0) (76 . 1) (98 . 1) (10 0.0d0 0.0d0)))
         (line '((72 . 1) (10 2.0d0 0.0d0) (11 0.0d0 0.0d0)))
         (now (append head '((92 . 1) (93 . 3)) spline '((97 . 0)) line spline '((97 . 0)) '((97 . 1) (330 . "1F")) box end))
         (old (append head '((92 . 1) (93 . 3)) spline line spline '((97 . 1) (330 . "1F")) box end)))
    (is (equal (list now old old) (%for-format now "AC1024" "AC1021" "AC1015")))
    (is (equal now (clautolisp.drawing::groups-as-now now)))
    (is (equal now (clautolisp.drawing::groups-as-now old)))
    ;; with fit points, which are lost
    (let ((fitted (append head '((92 . 1) (93 . 1)) spline '((97 . 2) (11 0.0d0 0.0d0) (11 2.0d0 0.0d0) (12 1.0d0 1.0d0) (13 1.0d0 -1.0d0)) '((97 . 0)) end)))
      (is (equal fitted (clautolisp.drawing::groups-as-now fitted)))
      (is (equal (append head '((92 . 1) (93 . 1)) spline '((97 . 0)) end) (first (%for-format fitted "AC1021")))))))

(test names-of-data-tables
  "A file of 2000 names a data table, its class and its marker otherwise than a newer one; AutoCAD refuses the wrong marker."
  (let ((new '((0 . "DATATABLE") (100 . "AcDbDataTable") (70 . 0))) (old '((0 . "ACDBDATATABLE") (100 . "ACDBDATATABLE") (70 . 0))))
    (is (equal old (clautolisp.drawing::groups-for-format new "AC1015")))
    (is (equal new (clautolisp.drawing::groups-for-format old "AC1032")))
    (is (equal new (clautolisp.drawing::groups-as-now old)))
    (is (equal '((0 . "CLASS") (1 . "ACDBDATATABLE") (2 . "AcDbDataTable"))
               (clautolisp.drawing::data-table-for-format '((0 . "CLASS") (1 . "DATATABLE") (2 . "AcDbDataTable")) "AC1015")))))

(defun %proxy (&key (data '((161 . 0))) (strings '((162 . 0))))
  (append '((0 . "ACAD_PROXY_OBJECT") (5 . "A1") (100 . "AcDbProxyObject") (90 . 499) (91 . 500) (71 . 31) (97 . 105) (70 . 0))
          strings data '((330 . "1F") (94 . 0))))

(test proxies-of-older-formats
  "The version of a proxy is one number before 2018, and its strings come after its data, in the same bits, before 2007."
  (let ((proxy (%proxy :strings '((162 . 12) (311 . "ABC0")) :data '((161 . 5) (310 . "F8")))))
    (flet ((old (format) (clautolisp.drawing::groups-for-format proxy format))
           (own (groups) (remove-if-not (lambda (pair) (member (car pair) '(71 95 97 162 161 96 93 311 310))) groups)))
      (is (equal '((95 . 6881311) (162 . 12) (311 . "ABC0") (161 . 5) (310 . "F8")) (own (old "AC1024"))))
      (is (equal '((95 . 6881311) (96 . 12) (311 . "ABC0") (93 . 5) (310 . "F8")) (own (old "AC1021"))))
      ;; 11111 101010111100 00001100 00000000 1
      (is (equal '((95 . 6881311) (93 . 34) (310 . "FD5E060040")) (own (old "AC1018"))))
      (dolist (format '("AC1015" "AC1018" "AC1021" "AC1024" "AC1027"))
        (is (equal proxy (clautolisp.drawing::groups-as-now (old format))) "~A" format))))
  ;; Without strings one bit follows, 0.
  (let ((proxy (%proxy)))
    (is (member '(93 . 1) (clautolisp.drawing::groups-for-format proxy "AC1015") :test #'equal))
    (is (equal proxy (clautolisp.drawing::groups-as-now (clautolisp.drawing::groups-for-format proxy "AC1024")))))
  ;; Long data are in several groups, and come back whole.
  (let* ((digits (make-string 254 :initial-element #\7))
         (proxy (%proxy :strings `((162 . ,(+ 1016 3)) (311 . ,digits) (311 . "A0"))
                        :data `((161 . ,(+ 2032 7)) (310 . ,digits) (310 . ,digits) (310 . "36")))))
    (is (equal proxy (clautolisp.drawing::groups-as-now (clautolisp.drawing::groups-for-format proxy "AC1015"))))))

(test attributes-of-several-lines-in-files
  (let* ((own '((0 . "ATTRIB") (5 . "A1") (100 . "AcDbEntity") (8 . "0") (100 . "AcDbText") (10 1d0 2d0 0d0) (40 . 1d0) (1 . "x") (11 1d0 3d0 0d0)
                (100 . "AcDbAttribute") (2 . "T") (70 . 0) (74 . 3)))
         (lines '((101 . "Embedded Object") (10 1d0 3d0 0d0) (71 . 1) (72 . 5) (1 . "a\\P{\\fArial|b0;b}\\~c") (42 . 2d0) (43 . 3d0) (50 . 0d0)))
         (data (joined-attribute own lines)))
    (is (equal '((71 . 2) (72 . 0) (11 1d0 3d0 0d0)) (subseq data (length own) (+ 3 (length own)))))
    ;; what libredwg writes before the 101, and a group given later
    (multiple-value-bind (first rest) (attribute-parts (append own '((71 . 2) (48 . 0d0) (284 . 0) (60 . 0) (370 . 0) (8 . "")) lines '((62 . 1))))
      (is (equal (append own '((62 . 1))) first))
      (is (equal (cons '(71 . 2) lines) rest)))
    (is (equal (list own nil) (multiple-value-list (attribute-parts own))))
    (let ((clautolisp.drawing::*dxf-output-version* :ac1032))
      (is (equal (joined-attribute own (butlast lines 3)) (clautolisp.drawing::%attribute-for-file data))))
    ;; an older format has one line
    (let ((clautolisp.drawing::*dxf-output-version* :ac1024))
      (is (equal (substitute (cons 1 (format nil "a b~Cc" (code-char 160))) '(1 . "x") own :test #'equal)
                 (clautolisp.drawing::%attribute-for-file data)))))
  (is (equal "1/2 {a} \\Qz" (plain-mtext "\\S1^2; \\{\\La\\} \\\\Qz"))))

(test objects-left-out-leave-no-trace
  "A name with a * at its end stands for all that begin so; a reactor that is gone is not written as 0, nor an empty group of them."
  (is (clautolisp.drawing:type-listed-p "ACDBASSOCNETWORK" '("X" "ACDBASSOC*")))
  (is (clautolisp.drawing:type-listed-p "AcDbAssocAction" '("ACDBASSOC*")))
  (is (not (clautolisp.drawing:type-listed-p "ACDBASSO" '("ACDBASSOC*"))))
  (is (not (clautolisp.drawing:type-listed-p "XY" '("X"))))
  (is (not (clautolisp.drawing:type-listed-p nil '("X"))))
  (let ((clautolisp.drawing::*dxf-left-out* (make-hash-table :test #'equalp)))
    (setf (gethash "2A" clautolisp.drawing::*dxf-left-out*) t)
    (flet ((left (&rest data) (clautolisp.drawing::%without-left-out data)))
      (is (equal '((0 . "LINE") (102 . "{ACAD_REACTORS") (330 . "2B") (102 . "}") (330 . "1F"))
                 (left '(0 . "LINE") '(102 . "{ACAD_REACTORS") '(330 . "2A") '(330 . "2B") '(102 . "}") '(330 . "1F"))))
      (is (equal '((0 . "LINE") (330 . "1F")) (left '(0 . "LINE") '(102 . "{ACAD_REACTORS") '(330 . "2A") '(102 . "}") '(330 . "1F"))))
      (is (equal '((0 . "XRECORD") (340 . "0")) (left '(0 . "XRECORD") '(340 . "2A"))))
      (is (equal '((0 . "DICTIONARY") (3 . "B") (350 . "2B")) (left '(0 . "DICTIONARY") '(3 . "A") '(350 . "2A") '(3 . "B") '(350 . "2B")))))))
