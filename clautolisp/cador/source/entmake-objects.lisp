(in-package #:clautolisp.cador)

;;;; ENTMAKEX of the objects of the dictionaries, and ENTMAKE of images, wipeouts, shapes, lights and
;;;; viewports: the groups the products need and those they fill in. Measured 2026-12-24 in AutoCAD 2022, BricsCAD V25.2 and V27.1
;;;; (probes/sunset/probe-entmake-objects.lsp and -2.lsp,
;;;; probe-entmake-raster.lsp).

(defun %split-object-groups (data)
  "(values HEAD OWN XDATA): HEAD what comes before the groups of the class, OWN these, without the
markers."
  (let* ((from (member-if-not (lambda (code) (member code '(0 5 102 330 360))) data :key #'car))
         (rest (remove 100 from :key #'car)))
    (values (ldiff data from) (remove-if #'xdata-cell-p rest) (remove-if-not #'xdata-cell-p rest))))

(defun %refused-by-autocad (errno)
  "Nothing, with the ERRNO of AutoCAD; that of BricsCAD is 0."
  (%refused-entity (if (eq (%current-product) :autocad) errno 0)))

(defun %refused-entity (reason)
  (setf clautolisp.autolisp-runtime:*entmake-failure-reason* reason)
  nil)

(defun %report-entity-group (type given autocad bricscad)
  "An ENTMAKE of a TYPE GIVEN something, that the products answer differently."
  (clautolisp.autolisp-runtime:report-vendor-divergence
   "entity-group" nil (format nil "for ~A ~A ~A" (if (find (char type 0) "AEIO") "an" "a") type given)
   autocad bricscad))

(defun %written-parts (type own parts)
  "The PARTS of a TYPE from its groups OWN, in the order of the products, or :REFUSED."
  (let ((bricscad (%bricscad-p)) (product (%current-product)))
    (flet ((answer (default)
             (case default
               (:needed "nil, nothing made")
               (:none "no such group")
               (t (format nil "the group is ~S" default)))))
      (loop for part in parts
            append
            (if (stringp part)
                (list (cons 100 part))
                (destructuring-bind (code autocad other) part
                  (let ((given (%data-has-code-p own code))
                        (default (if (or bricscad (and (null product) (member autocad '(:needed :unknown))))
                                     other
                                     autocad)))
                    (unless (or given (equal autocad other) (eq autocad :unknown))
                      (%report-entity-group type (format nil "without its group ~D" code)
                                            (answer autocad) (answer other)))
                    (cond (given (list (%given-or own code (if (keywordp other) autocad other))))
                          ((eq default :needed)
                           (if (equalp type "SCALE")
                               (%refused-by-autocad 1048)
                               (%refused-entity :missing-group))
                           (return :refused))
                          ((keywordp default) '())
                          (t (list (cons code (if (consp default) (copy-list default) default))))))))))))

(defun %besides-parts (own parts)
  "The groups OWN that are in none of the PARTS."
  (remove-if (lambda (pair) (find (car pair) parts :key (lambda (part) (and (consp part) (car part)))))
             own))

(defun %entmade-object (data parts)
  "The object DATA with the PARTS of its type, or NIL."
  (multiple-value-bind (head own xdata) (%split-object-groups data)
    (let ((written (%written-parts (%data-type-string data) own parts)))
      (unless (eq written :refused)
        (append head written (%besides-parts own parts) xdata)))))

;;; --- Entities -------------------------------------------------------------------------------

(defun %entmade-by-parts (data parts)
  "The entity DATA with the PARTS of its type, or NIL."
  (multiple-value-bind (head own xdata) (%split-common-groups data)
    (let ((written (%written-parts (%data-type-string data) own parts)))
      (unless (eq written :refused)
        (append head written (%besides-parts own parts) xdata)))))

(defun %definition-of-image-data (host own)
  "The IMAGEDEF of the image of the groups OWN, or NIL."
  (let ((handle (%com-string (%group own 340))))
    (and handle (safe-find-entity (cador-active-drawing host) handle))))

(defun %image-size (host own)
  "The size in pixels of the image of the groups OWN: that of its definition, or of a wipeout."
  (let ((definition (%definition-of-image-data host own)))
    (or (and definition (%entity-group-value definition 10)) '(1.0d0 1.0d0 0.0d0))))

(defun %image-boundary (type own size)
  "The groups 71, 91 and 14 of an image or a wipeout, or :REFUSED. AutoCAD wants a polygon closed, and
its kind; BricsCAD finds the kind, and the corners of an image without a boundary."
  (let* ((points (loop for (x y) in (%group-points own 14) collect (list x y 0.0d0)))
         (kind (%group own 71))
         (open-p (and (eql kind 2) points
                      (< 1d-9 (%vlen (%v- (first points) (car (last points))))))))
    (when open-p
      (%report-entity-group type "a polygon that is not closed" "nil, nothing made" "accepted"))
    (cond
      ((and open-p (eq (%current-product) :autocad))
       (%refused-by-autocad 1000)
       (return-from %image-boundary :refused))
      ((%bricscad-p)
       (when (null (rest points))
         (setf points (list (list -0.5d0 -0.5d0 0.0d0)
                            (list (- (%num (first size)) 0.5d0) (- (%num (second size)) 0.5d0) 0.0d0))))
       (setf kind (or kind (if (rest (rest points)) 2 1))))
      ((null kind) (setf kind 0 points '()))
      ((eql kind 1)
       (setf points (append points (loop repeat (- 2 (length points)) collect (list 0.0d0 0.0d0 0.0d0))))))
    (list* (cons 71 kind) (cons 91 (length points)) (loop for point in points collect (cons 14 point)))))

(defun %entmade-image (host data marker)
  "An IMAGE or a WIPEOUT."
  (multiple-value-bind (head own xdata) (%split-common-groups data)
    (let* ((type (%data-type-string data)) (size (%image-size host own))
           (boundary (%image-boundary type own size)) (bricscad (%bricscad-p)))
      (unless (eq boundary :refused)
        (append (remove 360 head :key #'car)
                (list (cons 100 marker))
                (loop for (code . default) in `((90 . 0) (10 0.0d0 0.0d0 0.0d0) (11 1.0d0 0.0d0 0.0d0)
                                                (12 0.0d0 1.0d0 0.0d0) (13 ,@(%3d size)))
                      collect (%given-or own code default))
                (cond ((%data-has-code-p own 340) (list (cons 340 (%group own 340))))
                      ((not bricscad) (list (cons 340 "0"))))
                (loop for (code . default) in '((70 . 7) (280 . 0) (281 . 50) (282 . 50) (283 . 0))
                      collect (%given-or own code default))
                (if bricscad
                    ;; its IMAGEDEF_REACTOR, made after it (%NOTE-COPIED-IMAGE)
                    (when (and (equalp type "IMAGE") (%definition-of-image-data host own)) (list (cons 360 "0")))
                    (list (%given-or own 290 0) (cons 360 "0")))
                boundary
                (when bricscad (list (%given-or own 290 0)))
                xdata)))))

(defun %entmade-shape (host data)
  "AutoCAD makes no shape that the shape files of the drawing do not have; without one, it has none."
  (let ((files (or (cador-shape-files host)
                   (loop for record being the hash-values of (cador-table host :style)
                         thereis (logtest 1 (%group (symbol-table-record-data record) 70 0))))))
    (unless files
      (%report-entity-group "SHAPE" "that no shape file of the drawing has" "nil, nothing made" "accepted"))
    (if (and (null files) (eq (%current-product) :autocad))
        (%refused-entity :missing-group)
        (%entmade-by-parts (remove-if (lambda (pair) (and (eql 39 (car pair)) (zerop (cdr pair)))) data)
                           (rest (assoc "SHAPE" *entity-groups* :test #'string=))))))

(defun %entmade-viewport (host data)
  "BricsCAD gives a viewport of a layout its number."
  (flet ((of-layout-p (groups)
           (let ((layout (%com-string (%group groups 410))))
             (if layout (string-not-equal layout "Model") (eql 1 (%group groups 67 0))))))
    (let ((id (if (of-layout-p data)
                  (1+ (loop with last = 0
                            for entity being the hash-values of (cador-entities host)
                            when (and (not (entity-handle-deleted-p entity))
                                      (equalp "VIEWPORT" (%data-type-string (entity-handle-data entity))))
                              do (setf last (max last (or (%entity-group-value entity 69) 0)))
                            finally (return last)))
                  nil))
          (data (remove-if (lambda (pair) (member (car pair) '(68 69))) data)))
      (%entmade-by-parts (if id (append data (list (cons 68 id) (cons 69 id))) data)
                         (rest (assoc "VIEWPORT" *entity-groups* :test #'string=))))))

(defun %without-its-markers-p (data &rest markers)
  (notevery (lambda (marker) (%marked-p data marker)) markers))

(defun %entmade-particular-object (data)
  "DATA with what the products do beyond filling in, or NIL when they make nothing."
  (let* ((type (%data-type-string data)) (bricscad (%bricscad-p))
         (autocad (eq (%current-product) :autocad)))
    (flet ((is (name) (equalp type name))
           (report (given autocad other) (%report-entity-group type given autocad other)))
      (cond
        ((is "DICTIONARY")
         ;; the entries of a dictionary that owns them hard (280 not 0) are 360
         (let ((hard (not (eql 0 (%group data 280 0)))))
           (loop for pair in data
                 collect (if (and hard (eql 350 (car pair))) (cons 360 (cdr pair)) pair) into entries
                 finally (return (if (and bricscad (not hard)) (remove 280 entries :key #'car) entries)))))
        ((is "DICTIONARYVAR")
         (when (or (not (equal "" (%com-string (%group data 1 "")))) (not (eql 0 (%group data 280 0))))
           (report "its value" "the value is kept" "the value is empty; ENTMOD can set it"))
         (if bricscad
             (remove-if (lambda (pair) (member (car pair) '(280 1))) data)
             data))
        ((and (is "LAYER_INDEX") (%data-has-code-p data 8)
              (progn (report "a layer (8)" "nil, nothing made" "accepted") autocad))
         (%refused-entity :missing-group))
        ;; the groups of a class whose marker lacks are not read
        ((and (is "LAYER_INDEX") bricscad (%without-its-markers-p data "AcDbIndex" "AcDbLayerIndex"))
         (remove 40 data :key #'car))
        ((and (is "LAYER_FILTER") (%without-its-markers-p data "AcDbLayerFilter"))
         (remove 8 data :key #'car))
        ((and (is "LAYER_FILTER") (%without-its-markers-p data "AcDbFilter"))
         (report "the layers without the marker AcDbFilter" "the layers are lost" "accepted")
         (if bricscad data (remove 8 data :key #'car)))
        ((is "RASTERVARIABLES")
         (let ((version (not (eql 0 (%group data 90 0)))))
           (when version
             (report "a version (90) that is not 0" "nil, nothing made" "accepted"))
           (when (and (%data-has-code-p data 72) (not (eql 1 (%group data 72))))
             (report "its units (72)" "the units are 1" "the units are kept"))
           (cond ((not autocad) data)
                 (version (%refused-entity :missing-group))
                 (t (remove 72 data :key #'car)))))
        ((and (is "WIPEOUTVARIABLES") (eql 0 (%group data 70)))
         (report "its frame (70) 0" "the frame is 1" "the frame is 0")
         (if autocad (remove 70 data :key #'car) data))
        (t data)))))

;;; --- What BricsCAD writes for the groups that are not given --------------------------------
;;;
;;; BricsCAD V25 to V27 (probe-entmake-raster.lsp, probe-bare-objects.lsp). AutoCAD 2022 makes nothing of these
;;; types without any of their groups; for some of them see *AUTOCAD-WHOLE-OBJECTS*.

(defparameter *bricscad-whole-objects*
  '(
    ("SECTIONOBJECT" "AcDbSection" (90 . 1) (91 . 4) (1 . "") (10 0.0d0 0.0d0 0.0d0) (40 . 5.0d0) (41 . 5.0d0)
     (70 . 70) (92 . 0) (93 . 0))
    ("LAYOUT" "AcDbPlotSettings" (1 . "") (2 . "none_device") (4 . "") (6 . "") (40 . 0.0d0) (41 . 0.0d0)
     (42 . 0.0d0) (43 . 0.0d0) (44 . 0.0d0) (45 . 0.0d0) (46 . 0.0d0) (47 . 0.0d0) (48 . 0.0d0) (49 . 0.0d0)
     (140 . 0.0d0) (141 . 0.0d0) (142 . 1.0d0) (143 . 1.0d0) (70 . 688) (72 . 0) (73 . 0) (74 . 5) (7 . "")
     (75 . 16) (76 . 0) (77 . 2) (78 . 300) (147 . 1.0d0) (148 . 0.0d0) (149 . 0.0d0) "AcDbLayout" (1 . "")
     (70 . 1) (71 . 0) (10 0.0d0 0.0d0 0.0d0) (11 0.0d0 0.0d0 0.0d0) (12 0.0d0 0.0d0 0.0d0)
     (14 0.0d0 0.0d0 0.0d0) (15 0.0d0 0.0d0 0.0d0) (146 . 0.0d0) (13 0.0d0 0.0d0 0.0d0) (16 1.0d0 0.0d0 0.0d0)
     (17 0.0d0 1.0d0 0.0d0) (76 . 0))
    ("PLOTSETTINGS" "AcDbPlotSettings" (1 . "") (2 . "none_device") (4 . "") (6 . "") (40 . 0.0d0) (41 . 0.0d0)
     (42 . 0.0d0) (43 . 0.0d0) (44 . 0.0d0) (45 . 0.0d0) (46 . 0.0d0) (47 . 0.0d0) (48 . 0.0d0) (49 . 0.0d0)
     (140 . 0.0d0) (141 . 0.0d0) (142 . 1.0d0) (143 . 1.0d0) (70 . 688) (72 . 0) (73 . 0) (74 . 5) (7 . "")
     (75 . 16) (76 . 0) (77 . 2) (78 . 300) (147 . 1.0d0) (148 . 0.0d0) (149 . 0.0d0))
    ("MATERIAL" "AcDbMaterial" (1 . "") (2 . "") (70 . 0) (40 . 1.0d0) (71 . 0) (41 . 1.0d0) (42 . 1.0d0)
     (72 . 1) (3 . "") (73 . 1) (74 . 1) (74 . 1) (75 . 1) (44 . 0.5d0) (76 . 0) (45 . 1.0d0) (46 . 1.0d0)
     (77 . 1) (4 . "") (78 . 1) (79 . 1) (79 . 1) (170 . 1) (48 . 1.0d0) (171 . 1) (6 . "") (172 . 1) (173 . 1)
     (173 . 1) (174 . 1) (140 . 1.0d0) (141 . 1.0d0) (175 . 1) (7 . "") (176 . 1) (177 . 1) (177 . 1) (178 . 1)
     (143 . 1.0d0) (179 . 1) (8 . "") (270 . 1) (271 . 1) (271 . 1) (272 . 1) (145 . 1.0d0) (146 . 1.0d0) (273 . 0)
     (9 . "") (274 . 1) (275 . 1) (275 . 1) (276 . 1) (148 . 0.0d0) (149 . 0.0d0) (468 . 0.0d0) (93 . 0)
     (94 . 127) (282 . 0) (291 . 0) (460 . 100.0d0) (461 . 100.0d0) (462 . 100.0d0) (463 . 100.0d0) (290 . 1)
     (270 . 0) (464 . 0.0d0) (293 . 0) (272 . 3) (273 . 3))
    ("VISUALSTYLE" "AcDbVisualStyle" (2 . "") (70 . 10) (177 . 3) (291 . 0) (70 . 58) (90 . 2) (176 . 1)
     (90 . 2) (176 . 1) (90 . 0) (176 . 1) (90 . 0) (176 . 1) (40 . 0.6d0) (176 . 1) (40 . 30.0d0) (176 . 1)
     (62 . 7) (420 . 16777215) (176 . 1) (90 . 1) (176 . 1) (90 . 4) (176 . 1) (62 . 7) (176 . 1) (62 . 257)
     (176 . 1) (90 . 1) (176 . 1) (90 . 1) (176 . 1) (40 . 1.0d0) (176 . 1) (90 . 8) (176 . 1) (62 . 7)
     (176 . 1) (40 . 1.0d0) (176 . 1) (90 . 1) (176 . 1) (90 . 6) (176 . 1) (90 . 2) (176 . 1) (62 . 7)
     (176 . 1) (90 . 5) (176 . 1) (90 . 0) (176 . 1) (90 . 0) (176 . 1) (290 . 0) (176 . 1) (90 . 1) (176 . 1)
     (40 . 0.0d0) (176 . 1) (90 . 0) (176 . 1) (290 . 0) (176 . 1) (290 . 1) (176 . 1) (290 . 1) (176 . 1)
     (290 . 0) (176 . 1) (290 . 0) (176 . 1) (290 . 0) (176 . 1) (290 . 0) (176 . 1) (290 . 0) (176 . 1)
     (290 . 0) (176 . 1) (90 . 50) (176 . 1) (40 . 0.0d0) (176 . 1) (40 . 1.0d0) (176 . 1) (90 . 0) (176 . 1)
     (62 . 18) (420 . 0) (176 . 1) (90 . 50) (176 . 1) (90 . 3) (176 . 1) (62 . 5) (420 . 255) (176 . 1)
     (290 . 0) (176 . 1) (90 . 50) (176 . 1) (90 . 50) (176 . 1) (90 . 50) (176 . 1) (290 . 0) (176 . 1)
     (90 . 50) (176 . 1) (62 . 256) (176 . 0) (40 . 1.0d0) (176 . 0) (90 . 2) (176 . 1) (1 . "strokes_ogs.tif")
     (176 . 1) (290 . 0) (176 . 1) (40 . 1.0d0) (176 . 1) (40 . 1.0d0) (176 . 1))
    ("MLEADERSTYLE" "AcDbMLeaderStyle" (179 . 2) (170 . 2) (171 . 1) (172 . 0) (90 . 2) (40 . 0.0d0)
     (41 . 0.0d0) (173 . 1) (91 . -1073741824) (92 . -2) (290 . 1) (42 . 0.4d0) (291 . 1) (43 . 2.0d0) (3 . "")
     (44 . 0.18d0) (300 . "") (174 . 7) (178 . 6) (175 . 1) (176 . 0) (93 . -1073741824) (45 . 0.2d0) (292 . 0)
     (297 . 0) (46 . 5.0d0) (94 . -1056964608) (47 . 1.0d0) (49 . 1.0d0) (140 . 1.0d0) (293 . 1) (141 . 0.0d0)
     (294 . 1) (177 . 0) (142 . 1.0d0) (295 . 0) (296 . 0) (143 . 0.125d0) (271 . 0) (272 . 9) (273 . 9)
     (298 . 0))
    ("TABLESTYLE" "AcDbTableStyle" (3 . "") (70 . 0) (71 . 0) (40 . 0.06d0) (41 . 0.06d0) (280 . 0) (281 . 0)
     (7 . "") (140 . 0.18d0) (170 . 2) (62 . 0) (63 . 257) (283 . 0) (90 . 4) (91 . 0) (1 . "") (274 . -2)
     (284 . 1) (64 . 0) (275 . -2) (285 . 1) (65 . 0) (276 . -2) (286 . 1) (66 . 0) (277 . -2) (287 . 1) (67 . 0)
     (278 . -2) (288 . 1) (68 . 0) (279 . -2) (289 . 1) (69 . 0) (7 . "") (140 . 0.25d0) (170 . 1) (62 . 0)
     (63 . 257) (283 . 0) (90 . 4) (91 . 0) (1 . "") (274 . -2) (284 . 1) (64 . 0) (275 . -2) (285 . 1) (65 . 0)
     (276 . -2) (286 . 1) (66 . 0) (277 . -2) (287 . 1) (67 . 0) (278 . -2) (288 . 1) (68 . 0) (279 . -2) (289 . 1)
     (69 . 0) (7 . "") (140 . 0.18d0) (170 . 1) (62 . 0) (63 . 257) (283 . 0) (90 . 4) (91 . 0) (1 . "")
     (274 . -2) (284 . 1) (64 . 0) (275 . -2) (285 . 1) (65 . 0) (276 . -2) (286 . 1) (66 . 0) (277 . -2)
     (287 . 1) (67 . 0) (278 . -2) (288 . 1) (68 . 0) (279 . -2) (289 . 1) (69 . 0))
    ("FIELD" "AcDbField" (1 . "") (2 . "") (90 . 0) (97 . 0) (91 . 0) (92 . 0) (94 . 4) (95 . 1) (96 . 0)
     (300 . "") (93 . 0) (7 . "ACFD_FIELD_VALUE") (93 . 3) (90 . 0) (91 . 0) (94 . 0) (300 . "") (302 . "")
     (304 . "ACVALUE_END") (301 . "") (98 . 0))
    ("FIELDLIST" "AcDbIdSet" (90 . 0) "AcDbFieldList")
    ("SPATIAL_FILTER" "AcDbFilter" "AcDbSpatialFilter" (70 . 0) (210 0.0d0 0.0d0 0.0d0) (11 0.0d0 0.0d0 0.0d0)
     (71 . 1) (72 . 0) (73 . 0) (40 . 1.0d0) (40 . 0.0d0) (40 . 0.0d0) (40 . 0.0d0) (40 . 0.0d0) (40 . 1.0d0)
     (40 . 0.0d0) (40 . 0.0d0) (40 . 0.0d0) (40 . 0.0d0) (40 . 1.0d0) (40 . 0.0d0) (40 . 1.0d0) (40 . 0.0d0)
     (40 . 0.0d0) (40 . 0.0d0) (40 . 0.0d0) (40 . 1.0d0) (40 . 0.0d0) (40 . 0.0d0) (40 . 0.0d0) (40 . 0.0d0)
     (40 . 1.0d0) (40 . 0.0d0) (290 . 0))
    ("ACDBDICTIONARYWDFLT" "AcDbDictionary" (281 . 1) "AcDbDictionaryWithDefault"))
  "(TYPE MARKER-OR-GROUP...): an object BricsCAD makes from its type alone.")

(defparameter *autocad-whole-objects*
  '(
    ("SECTIONOBJECT" "AcDbSection" (90 . 1) (91 . 4) (1 . "") (10 0.0d0 0.0d0 0.0d0) (40 . 5.0d0) (41 . 5.0d0)
     (70 . 70) (62 . 9) (92 . 0) (93 . 0))
    ("PLOTSETTINGS" "AcDbPlotSettings" (1 . "") (2 . "none_device") (4 . "") (40 . 0.0d0) (41 . 0.0d0) (42 . 0.0d0)
     (43 . 0.0d0) (44 . 0.0d0) (45 . 0.0d0) (46 . 0.0d0) (47 . 0.0d0) (48 . 0.0d0) (49 . 0.0d0) (140 . 0.0d0)
     (141 . 0.0d0) (142 . 1.0d0) (143 . 1.0d0) (70 . 688) (72 . 0) (73 . 0) (74 . 5) (7 . "") (75 . 16)
     (147 . 1.0d0) (76 . 0) (77 . 2) (78 . 300) (148 . 0.0d0) (149 . 0.0d0))
    ("MATERIAL" "AcDbMaterial" (1 . "") (2 . "") (70 . 0) (40 . 1.0d0) (90 . -1040187392) (71 . 0) (41 . 1.0d0)
     (91 . -1040187392) (42 . 1.0d0) (72 . 1) (3 . "") (73 . 2) (74 . 1) (75 . 1) (43 . 1.0d0) (43 . 0.0d0)
     (43 . 0.0d0) (43 . 0.0d0) (43 . 0.0d0) (43 . 1.0d0) (43 . 0.0d0) (43 . 0.0d0) (43 . 0.0d0) (43 . 0.0d0)
     (43 . 1.0d0) (43 . 0.0d0) (43 . 0.0d0) (43 . 0.0d0) (43 . 0.0d0) (43 . 1.0d0) (44 . 0.5d0) (76 . 0)
     (45 . 1.0d0) (92 . -1040187392) (46 . 1.0d0) (77 . 1) (4 . "") (78 . 2) (79 . 1) (170 . 1) (47 . 1.0d0)
     (47 . 0.0d0) (47 . 0.0d0) (47 . 0.0d0) (47 . 0.0d0) (47 . 1.0d0) (47 . 0.0d0) (47 . 0.0d0) (47 . 0.0d0)
     (47 . 0.0d0) (47 . 1.0d0) (47 . 0.0d0) (47 . 0.0d0) (47 . 0.0d0) (47 . 0.0d0) (47 . 1.0d0) (48 . 1.0d0)
     (171 . 1) (6 . "") (172 . 2) (173 . 1) (174 . 1) (49 . 1.0d0) (49 . 0.0d0) (49 . 0.0d0) (49 . 0.0d0)
     (49 . 0.0d0) (49 . 1.0d0) (49 . 0.0d0) (49 . 0.0d0) (49 . 0.0d0) (49 . 0.0d0) (49 . 1.0d0) (49 . 0.0d0)
     (49 . 0.0d0) (49 . 0.0d0) (49 . 0.0d0) (49 . 1.0d0) (140 . 1.0d0) (141 . 1.0d0) (175 . 1) (7 . "") (176 . 2)
     (177 . 1) (178 . 1) (142 . 1.0d0) (142 . 0.0d0) (142 . 0.0d0) (142 . 0.0d0) (142 . 0.0d0) (142 . 1.0d0)
     (142 . 0.0d0) (142 . 0.0d0) (142 . 0.0d0) (142 . 0.0d0) (142 . 1.0d0) (142 . 0.0d0) (142 . 0.0d0) (142 . 0.0d0)
     (142 . 0.0d0) (142 . 1.0d0) (143 . 1.0d0) (179 . 1) (8 . "") (270 . 2) (271 . 1) (272 . 1) (144 . 1.0d0) (144 . 0.0d0)
     (144 . 0.0d0) (144 . 0.0d0) (144 . 0.0d0) (144 . 1.0d0) (144 . 0.0d0) (144 . 0.0d0) (144 . 0.0d0) (144 . 0.0d0)
     (144 . 1.0d0) (144 . 0.0d0) (144 . 0.0d0) (144 . 0.0d0) (144 . 0.0d0) (144 . 1.0d0) (145 . 1.0d0) (146 . 1.0d0)
     (273 . 0) (9 . "") (274 . 2) (275 . 1) (276 . 1) (147 . 1.0d0) (147 . 0.0d0) (147 . 0.0d0) (147 . 0.0d0)
     (147 . 0.0d0) (147 . 1.0d0) (147 . 0.0d0) (147 . 0.0d0) (147 . 0.0d0) (147 . 0.0d0) (147 . 1.0d0) (147 . 0.0d0)
     (147 . 0.0d0) (147 . 0.0d0) (147 . 0.0d0) (147 . 1.0d0) (148 . 0.0d0) (149 . 0.0d0) (468 . 0.0d0) (93 . 0)
     (94 . 127) (282 . 0))
    ("VISUALSTYLE" "AcDbVisualStyle" (2 . "") (70 . 10) (177 . 3) (291 . 0) (70 . 58) (90 . 2) (176 . 1) (90 . 2)
     (176 . 1) (90 . 0) (176 . 1) (90 . 0) (176 . 1) (40 . 0.6d0) (176 . 1) (40 . 30.0d0) (176 . 1) (62 . 7)
     (420 . 16777215) (176 . 1) (90 . 1) (176 . 1) (90 . 4) (176 . 1) (62 . 7) (176 . 1) (62 . 257) (176 . 1)
     (90 . 1) (176 . 1) (90 . 1) (176 . 1) (40 . 1.0d0) (176 . 1) (90 . 8) (176 . 1) (62 . 7) (176 . 1) (40 . 1.0d0)
     (176 . 1) (90 . 1) (176 . 1) (90 . 6) (176 . 1) (90 . 2) (176 . 1) (62 . 7) (176 . 1) (90 . 5) (176 . 1)
     (90 . 0) (176 . 1) (90 . 0) (176 . 1) (290 . 0) (176 . 1) (90 . 1) (176 . 1) (40 . 0.0d0) (176 . 1) (90 . 0)
     (176 . 1) (290 . 0) (176 . 1) (290 . 1) (176 . 1) (290 . 1) (176 . 1) (290 . 0) (176 . 1) (290 . 0) (176 . 1)
     (290 . 0) (176 . 1) (290 . 0) (176 . 1) (290 . 0) (176 . 1) (290 . 0) (176 . 1) (90 . 50) (176 . 1)
     (40 . 0.0d0) (176 . 1) (40 . 1.0d0) (176 . 1) (90 . 0) (176 . 1) (62 . 18) (420 . 0) (176 . 1) (90 . 50)
     (176 . 1) (90 . 3) (176 . 1) (62 . 5) (420 . 255) (176 . 1) (290 . 0) (176 . 1) (90 . 50) (176 . 1) (90 . 50)
     (176 . 1) (90 . 50) (176 . 1) (290 . 0) (176 . 1) (90 . 50) (176 . 1) (62 . 256) (176 . 0) (40 . 1.0d0)
     (176 . 0) (90 . 2) (176 . 1) (1 . "strokes_ogs.tif") (176 . 1) (290 . 0) (176 . 1) (40 . 1.0d0) (176 . 1)
     (40 . 1.0d0) (176 . 1))
    ("MLEADERSTYLE" "AcDbMLeaderStyle" (179 . 2) (170 . 2) (171 . 1) (172 . 0) (90 . 2) (40 . 0.0d0) (41 . 0.0d0)
     (173 . 1) (91 . -1073741824) (340 . "0") (92 . -2) (290 . 1) (42 . 0.4d0) (291 . 1) (43 . 2.0d0) (3 . "")
     (341 . "0") (44 . 0.18d0) (300 . "") (342 . "0") (174 . 7) (178 . 6) (175 . 0) (176 . 0) (93 . -1073741824)
     (45 . 0.2d0) (292 . 0) (297 . 0) (46 . 5.0d0) (343 . "0") (94 . -1073741824) (47 . 1.0d0) (49 . 1.0d0)
     (140 . 1.0d0) (293 . 1) (141 . 0.0d0) (294 . 1) (177 . 0) (142 . 1.0d0) (295 . 1) (296 . 0) (143 . 0.125d0)
     (271 . 0) (272 . 9) (273 . 9) (298 . 1))
    ("TABLESTYLE" "AcDbTableStyle" (280 . 0) (3 . "") (70 . 0) (71 . 8) (40 . 0.06d0) (41 . 0.06d0) (280 . 0)
     (281 . 0) (7 . :absent) (140 . 0.18d0) (170 . 2) (62 . 0) (63 . 7) (283 . 0) (90 . 512) (91 . 0) (1 . "")
     (274 . -2) (284 . 1) (64 . 0) (275 . -2) (285 . 1) (65 . 0) (276 . -2) (286 . 1) (66 . 0) (277 . -2) (287 . 1) (67 . 0)
     (278 . -2) (288 . 1) (68 . 0) (279 . -2) (289 . 1) (69 . 0) (7 . :absent) (140 . 0.25d0) (170 . 5) (62 . 0)
     (63 . 7) (283 . 0) (90 . 512) (91 . 0) (1 . "") (274 . -2) (284 . 1) (64 . 0) (275 . -2) (285 . 1) (65 . 0)
     (276 . -2) (286 . 1) (66 . 0) (277 . -2) (287 . 1) (67 . 0) (278 . -2) (288 . 1) (68 . 0) (279 . -2) (289 . 1) (69 . 0)
     (7 . :absent) (140 . 0.18d0) (170 . 5) (62 . 0) (63 . 7) (283 . 0) (90 . 512) (91 . 0) (1 . "") (274 . -2)
     (284 . 1) (64 . 0) (275 . -2) (285 . 1) (65 . 0) (276 . -2) (286 . 1) (66 . 0) (277 . -2) (287 . 1) (67 . 0) (278 . -2)
     (288 . 1) (68 . 0) (279 . -2) (289 . 1) (69 . 0))
    ("FIELD" "AcDbField" (1 . "") (2 . "") (90 . 0) (97 . 0) (91 . 63) (92 . 0) (94 . 0) (95 . 1) (96 . 0)
     (300 . "") (93 . 0) (7 . "ACFD_FIELD_VALUE") (93 . 3) (90 . 0) (94 . 0) (300 . "") (302 . "")
     (304 . "ACVALUE_END") (301 . "") (98 . 0)))
  "(TYPE MARKER-OR-GROUP...): what AutoCAD 2022 makes of some groups of these types (probe-bare-objects.lsp and -2.lsp);
a group whose value is :ABSENT is only there when it is given. The device of a PLOTSETTINGS is that of the user there.")

(defun %whole-object-groups (own whole)
  "The groups WHOLE of a type, markers as strings, with the values of the groups OWN in their places; a group OWN that
WHOLE does not have comes after the one before it. OWN as it is, its marks too, when it has more groups of a code
than WHOLE, or some of a run."
  (flet ((times (code groups) (count-if (lambda (part) (and (consp part) (eql code (car part)))) groups)))
    (unless (every (lambda (pair)
                     (or (eql 100 (car pair))
                         (let ((given (times (car pair) own)) (known (times (car pair) whole)))
                           (or (= 1 given) (zerop known) (= given known)))))
                   own)
      (return-from %whole-object-groups own))
    ;; the subclasses are read apart when they are marked
    (let ((slots (mapcar #'list whole)) (at -1) (from 0) (seen '()) (first '()))
      (dolist (pair own)
        (let ((code (car pair)))
          (if (eql 100 code)
              (let ((place (position (cdr pair) whole :test #'equalp)))
                (when place (setf at place from place seen '())))
              (let* ((nth (getf seen code 0))
                     (place (loop for part in (nthcdr from whole)
                                  for i from from
                                  when (and (consp part) (eql code (car part)) (minusp (decf nth))) return i)))
                (incf (getf seen code 0))
                (cond (place (setf (first (nth place slots)) pair at place))
                      ((minusp at) (push pair first))
                      (t (setf (rest (last (nth at slots))) (list pair))))))))
      (loop for slot in (cons (nreverse first) slots)
            append (loop for part in slot
                         unless (and (consp part) (eq :absent (cdr part)))
                         collect (if (stringp part) (cons 100 part)
                                     (cons (car part) (if (consp (cdr part)) (%3d (cdr part)) (cdr part)))))))))

(defun %entmade-whole-object (data whole)
  "The object or entity DATA, of the type that has the groups WHOLE, as the product writes it, or NIL."
  (if whole
      (if (%object-data-p data)
          (let ((from (member-if-not (lambda (code) (member code '(0 5 102 330 360))) data :key #'car)))
            (append (ldiff data from)
                    (%whole-object-groups (remove-if #'xdata-cell-p from) whole)
                    (remove-if-not #'xdata-cell-p from)))
          (multiple-value-bind (head own xdata) (%split-common-groups data)
            (append head (%whole-object-groups own whole) xdata)))
      data))

(defun %object-as-kept (data)
  "The object DATA of an ENTMAKEX without what the products do not keep of it (probe-entmake-objects.lsp)."
  (let ((type (%data-type-string data)))
    (flet ((is (name) (equalp type name)))
      (cond ((null (%current-product)) data)
            ((is "MATERIAL")
             ;; the matrices are read whole
             (remove-if (lambda (pair)
                          (and (member (car pair) '(43 47 49 142 144 147)) (> 16 (count (car pair) data :key #'car))))
                        (substitute '(273 . 1) '(273 . 0) data :test #'equal)))
            ((is "TABLESTYLE")
             (let ((data (remove 67 data :key #'car)))
               ;; a row of the table begins with its text style
               (if (and (eq (%current-product) :autocad) (not (%data-has-code-p data 7)))
                   (remove-if (lambda (pair) (member (car pair) '(140 170 62 63 283 90 91))) data)
                   data)))
            ((and (is "FIELD") (%bricscad-p) (%data-has-code-p data 301) (not (%data-has-code-p data 98)))
             (append data (list (cons 98 (length (%com-string (%group data 301)))))))
            ((and (is "PLOTSETTINGS") (not (eql 4 (%group data 74))))
             ;; the view belongs to a plot of a view
             (loop for pair in data
                   unless (eql 6 (car pair)) collect pair
                   else when (%bricscad-p) collect (cons 6 "")))
            ((is "VISUALSTYLE")
             (let ((data (substitute-if '(177 . 3) (lambda (pair) (eql 177 (car pair))) data)))
               (if (eq (%current-product) :autocad) (remove '(420 . 0) data :test #'equal) data)))
            (t data)))))

(defparameter *types-autocad-never-makes*
  '("VIEWPORT" "ACDBPLACEHOLDER" "OBJECT_PTR")
  "Whatever their data; BricsCAD makes them.")

(defparameter *types-without-defaults*
  '("GEOPOSITIONMARKER" "ACAD_TABLE" "ACAD_PROXY_ENTITY" "ACAD_PROXY_OBJECT" "SPATIAL_INDEX" "GEODATA"
    "SUNSTUDY")
  "The types neither product makes from data that have no group of their class.")

(defparameter *types-autocad-makes-with-groups*
  '("SUN" "CAMERA" "SECTIONOBJECT" "OLE2FRAME" "LAYOUT" "PLOTSETTINGS" "MATERIAL" "VISUALSTYLE" "MLEADERSTYLE"
    "TABLESTYLE" "MLINESTYLE" "FIELD" "FIELDLIST" "SPATIAL_FILTER" "ACDBDICTIONARYWDFLT" "DATATABLE" "VBA_PROJECT")
  "The types AutoCAD makes nothing of without any group of their class; BricsCAD does.")

(defun %never-made-p (data)
  "Whether the product makes nothing of the DATA because of their type."
  (let ((type (%data-type-string data)))
    (flet ((is-in (types) (member type types :test #'equalp)))
      (cond ((is-in *types-autocad-never-makes*)
             (%report-entity-group type "any groups" "nil, nothing made" "accepted")
             (eq (%current-product) :autocad))
            ((and (is-in *types-autocad-makes-with-groups*) (null (nth-value 1 (%split-common-groups data))))
             (%report-entity-group type "none of its groups" "nil, nothing made" "the groups are filled in")
             (eq (%current-product) :autocad))
            ((is-in *types-without-defaults*)
             (and (%current-product)
                  (null (nth-value 1 (%split-common-groups data)))))))))

(defun %with-object-groups (host data)
  "The object or entity DATA of an ENTMAKE as the product writes it, or NIL when it makes none."
  (let ((type (%data-type-string data)))
    (flet ((parts (table) (rest (assoc type table :test #'equalp))))
      (cond ((%never-made-p data) (%refused-entity (if (equalp type "VIEWPORT") 54 :unknown-type)))
            ((equalp type "WIPEOUT") (%entmade-image host data "AcDbWipeout"))
            ((equalp type "IMAGE") (%entmade-image host data "AcDbRasterImage"))
            ((or (equalp type "PDFUNDERLAY") (equalp type "PDFREFERENCE")) (funcall '%entmade-underlay host data))
            ((equalp type "SHAPE") (%entmade-shape host data))
            ((equalp type "VIEWPORT") (%entmade-viewport host data))
            ((parts *entity-groups*) (%entmade-by-parts data (parts *entity-groups*)))
            ((and (equalp type "MLINESTYLE") (null (nth-value 1 (%split-object-groups data))))
             (%entmade-whole-object data '("AcDbMlineStyle" (2 . "") (70 . 0) (3 . "") (62 . 256) (51 . #.(/ pi 2))
                                           (52 . #.(/ pi 2)) (71 . 0))))
            ((parts *object-groups*)
             (let ((data (%entmade-particular-object data)))
               (and data (%entmade-object data (parts *object-groups*)))))
            ((equalp type "ACDBPLACEHOLDER") (remove 100 data :key #'car))
            ((and (eq (%current-product) :autocad)
                  (or (and (equalp type "FIELDLIST") (not (member "AcDbFieldList" data :key #'cdr :test #'equalp)))
                      (and (equalp type "SPATIAL_FILTER") (> 24 (count 40 data :key #'car)))))
             (%report-entity-group type "without all of its class" "nil, nothing made" "the groups are filled in")
             (%refused-entity :missing-group))
            ((parts *bricscad-whole-objects*)
             (%entmade-whole-object (%object-as-kept data)
                                    (parts (if (eq (%current-product) :autocad)
                                               *autocad-whole-objects*
                                               *bricscad-whole-objects*))))
            (t (multiple-value-bind (made known) (%with-solid-groups data)
                 (if known made data)))))))
