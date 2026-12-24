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

(defun %image-size (host own)
  "The size in pixels of the image of the groups OWN: that of its definition, or of a wipeout."
  (let* ((handle (%com-string (%group own 340)))
         (definition (and handle (safe-find-entity (cador-active-drawing host) handle))))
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
                (unless bricscad (list (%given-or own 290 0) (cons 360 "0")))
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

(defparameter *types-autocad-never-makes*
  '("VIEWPORT" "ACDBPLACEHOLDER" "OBJECT_PTR")
  "Whatever their data; BricsCAD makes them.")

(defparameter *types-without-defaults*
  '("GEOPOSITIONMARKER" "ACAD_TABLE" "ACAD_PROXY_ENTITY" "ACAD_PROXY_OBJECT" "SPATIAL_INDEX" "GEODATA"
    "SUNSTUDY")
  "The types neither product makes from data that have no group of their class.")

(defun %never-made-p (data)
  "Whether the product makes nothing of the DATA because of their type."
  (let ((type (%data-type-string data)))
    (flet ((is-in (types) (member type types :test #'equalp)))
      (cond ((is-in *types-autocad-never-makes*)
             (%report-entity-group type "any groups" "nil, nothing made" "accepted")
             (eq (%current-product) :autocad))
            ((is-in *types-without-defaults*)
             (and (%current-product)
                  (null (nth-value 1 (%split-common-groups data)))))))))

(defun %with-object-groups (host data)
  "The object or entity DATA of an ENTMAKE as the product writes it, or NIL when it makes none."
  (let ((type (%data-type-string data)))
    (flet ((parts (table) (rest (assoc type table :test #'equalp))))
      (cond ((%never-made-p data) (%refused-entity :unknown-type))
            ((equalp type "WIPEOUT") (%entmade-image host data "AcDbWipeout"))
            ((equalp type "IMAGE") (%entmade-image host data "AcDbRasterImage"))
            ((equalp type "SHAPE") (%entmade-shape host data))
            ((equalp type "VIEWPORT") (%entmade-viewport host data))
            ((parts *entity-groups*) (%entmade-by-parts data (parts *entity-groups*)))
            ((parts *object-groups*)
             (let ((data (%entmade-particular-object data)))
               (and data (%entmade-object data (parts *object-groups*)))))
            ((equalp type "ACDBPLACEHOLDER") (remove 100 data :key #'car))
            (t (multiple-value-bind (made known) (%with-solid-groups data)
                 (if known made data)))))))
