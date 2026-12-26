(in-package #:clautolisp.drawing.tests)

(in-suite drawing-suite)

;;;; VALIDATE-ENTITY-DXF (the ENTMAKE/ENTMAKEX family registry) and the
;;;; xdata-aware MODIFY-ENTITY (schms-parity, entity-mutation-parity).

;;; --- Registry ---------------------------------------------------

(test entity-family-registry-covers-the-core-families
  (dolist (name '("LINE" "POINT" "CIRCLE" "ARC" "ELLIPSE" "LWPOLYLINE"
                  "POLYLINE" "VERTEX" "SEQEND" "SPLINE" "TEXT" "MTEXT"
                  "ATTDEF" "ATTRIB" "INSERT" "3DFACE" "SOLID" "TRACE"
                  "SHAPE" "VIEWPORT" "IMAGE" "WIPEOUT" "OLE2FRAME"
                  "IMAGEDEF" "IMAGEDEF_REACTOR" "RAY" "XLINE" "XRECORD"))
    (is (not (null (find-entity-family name)))
        "family ~A should be registered" name))
  ;; Case-insensitive lookup.
  (is (eq (find-entity-family "line") (find-entity-family "LINE")))
  ;; An unknown type has no descriptor.
  (is (null (find-entity-family "NO-SUCH-ENTITY"))))

(test entity-family-flags
  (is (entity-family-complex-p (find-entity-family "POLYLINE")))
  (is (entity-family-complex-p (find-entity-family "INSERT")))
  (is (entity-family-subentity-p (find-entity-family "VERTEX")))
  (is (entity-family-subentity-p (find-entity-family "ATTRIB")))
  (is (entity-family-subentity-p (find-entity-family "SEQEND")))
  (is (not (entity-family-graphical-p (find-entity-family "XRECORD"))))
  (is (entity-family-graphical-p (find-entity-family "LINE"))))

;;; --- Validation -------------------------------------------------

(test validate-rejects-missing-type-marker
  (multiple-value-bind (data reason) (validate-entity-dxf '((8 . "0")))
    (is (null data))
    (is (stringp reason))))

(test validate-rejects-missing-required-code
  ;; CIRCLE needs 40 (radius).
  (is (null (validate-entity-dxf '((0 . "CIRCLE") (10 0.0d0 0.0d0 0.0d0)))))
  ;; ARC needs the two angles.
  (is (null (validate-entity-dxf '((0 . "ARC") (10 0.0d0 0.0d0 0.0d0) (40 . 1.0d0)))))
  ;; With every required code it validates.
  (is (not (null (validate-entity-dxf
                  '((0 . "ARC") (10 0.0d0 0.0d0 0.0d0) (40 . 1.0d0)
                    (50 . 0.0d0) (51 . 1.5d0)))))))

(test validate-shape-family
  ;; SHAPE (AcDbShape): a graphical entity requiring 10 insertion, 40 size,
  ;; 2 name. A complete create validates and is stamped with its subclass
  ;; markers; one missing the name is refused.
  (let ((family (find-entity-family "SHAPE")))
    (is (not (null family)))
    (is (entity-family-graphical-p family))
    (is (equal '(10 40 2) (entity-family-required family))))
  (is (null (validate-entity-dxf '((0 . "SHAPE") (10 0.0d0 0.0d0 0.0d0) (40 . 1.0d0)))))
  (multiple-value-bind (data reason)
      (validate-entity-dxf '((0 . "SHAPE") (10 0.0d0 0.0d0 0.0d0) (40 . 1.0d0) (2 . "CIRC1")))
    (is (null reason))
    (is (equal "0" (cdr (assoc 8 data))))
    (let ((markers (loop for (code . val) in data
                         when (and (numberp code) (= code 100)) collect val)))
      (is (member "AcDbEntity" markers :test #'string=))
      (is (member "AcDbShape" markers :test #'string=)))))

(test validate-raster-and-ole-families
  ;; IMAGE / WIPEOUT / OLE2FRAME are graphical; IMAGEDEF / IMAGEDEF_REACTOR
  ;; are the non-graphical dictionary objects an IMAGE references.
  (is (entity-family-graphical-p (find-entity-family "IMAGE")))
  (is (entity-family-graphical-p (find-entity-family "WIPEOUT")))
  (is (entity-family-graphical-p (find-entity-family "OLE2FRAME")))
  (is (not (entity-family-graphical-p (find-entity-family "IMAGEDEF"))))
  (is (not (entity-family-graphical-p (find-entity-family "IMAGEDEF_REACTOR"))))
  ;; IMAGE requires 10 insertion, 13 image size, 340 imagedef handle.
  (is (null (validate-entity-dxf '((0 . "IMAGE") (10 0.0d0 0.0d0 0.0d0) (13 640.0d0 480.0d0)))))
  (multiple-value-bind (data reason)
      (validate-entity-dxf '((0 . "IMAGE") (10 0.0d0 0.0d0 0.0d0)
                             (13 640.0d0 480.0d0) (340 . "2F")))
    (is (null reason))
    (is (member "AcDbRasterImage"
                (loop for (c . v) in data when (eql c 100) collect v)
                :test #'string=)))
  ;; A clautolisp WIPEOUT (boundary polygon): 90 count + 10 vertices.
  (multiple-value-bind (data reason)
      (validate-entity-dxf '((0 . "WIPEOUT") (90 . 3)
                             (10 0.0d0 0.0d0) (10 1.0d0 0.0d0) (10 0.0d0 1.0d0)))
    (is (null reason))
    (is (member "AcDbWipeout"
                (loop for (c . v) in data when (eql c 100) collect v)
                :test #'string=)))
  ;; A WIPEOUT with no vertices is refused (90 present, no 10).
  (is (null (validate-entity-dxf '((0 . "WIPEOUT") (90 . 0))))))

(test validate-defaults-layer-and-stamps-subclasses
  (multiple-value-bind (data reason)
      (validate-entity-dxf '((0 . "LINE") (10 0.0d0 0.0d0 0.0d0) (11 1.0d0 1.0d0 0.0d0)))
    (is (null reason))
    ;; Layer "0" injected.
    (is (equal "0" (cdr (assoc 8 data))))
    ;; Subclass markers present.
    (let ((markers (loop for (code . val) in data
                         when (and (numberp code) (= code 100)) collect val)))
      (is (member "AcDbEntity" markers :test #'string=))
      (is (member "AcDbLine" markers :test #'string=)))))

(test validate-adds-only-the-absent-subclass-markers
  ;; entmake-duplicates-subclass-markers: data that carries its markers
  ;; (a command-made LWPOLYLINE) must not get them a second time.
  (let ((data (validate-entity-dxf
               '((0 . "LWPOLYLINE") (100 . "AcDbEntity") (100 . "AcDbPolyline")
                 (8 . "0") (90 . 2) (70 . 0) (10 0.0d0 0.0d0) (10 1.0d0 0.0d0)))))
    (is (= 1 (count "AcDbEntity" data :key #'cdr :test #'equal)))
    (is (= 1 (count "AcDbPolyline" data :key #'cdr :test #'equal))))
  ;; Only the class marker supplied: the base marker is still added, once.
  (let ((data (validate-entity-dxf
               '((0 . "LINE") (100 . "AcDbLine") (10 0.0d0 0.0d0 0.0d0) (11 1.0d0 1.0d0 0.0d0)))))
    (is (= 1 (count "AcDbEntity" data :key #'cdr :test #'equal)))
    (is (= 1 (count "AcDbLine" data :key #'cdr :test #'equal)))))

(test validate-xrecord-puts-marker-and-280-before-the-data
  ;; ENTGET of an XRECORD reads (100 . "AcDbXrecord") (280 . 1) <data>:
  ;; the 280 cloning flag is supplied when absent, the marker precedes
  ;; the data, and no AcDbObject marker is added (measured 2026-10-08, see
  ;; cador-entget-pointer-codes-are-handle-strings.issue).
  (let ((data (validate-entity-dxf '((0 . "XRECORD") (100 . "AcDbXrecord")
                                     (1 . "Classe") (70 . 1)))))
    (is (equal '((0 . "XRECORD") (100 . "AcDbXrecord") (280 . 1)
                 (1 . "Classe") (70 . 1))
               data)))
  ;; An explicit 280 right after the marker is kept as the flag.
  (is (equal '((0 . "XRECORD") (100 . "AcDbXrecord") (280 . 0) (1 . "x"))
             (validate-entity-dxf '((0 . "XRECORD") (100 . "AcDbXrecord")
                                    (280 . 0) (1 . "x")))))
  ;; A marker-less create (lenient dialects) gets marker + flag up front.
  (is (equal '((0 . "XRECORD") (100 . "AcDbXrecord") (280 . 1) (1 . "x"))
             (validate-entity-dxf '((0 . "XRECORD") (1 . "x"))))))

(test validate-keeps-explicit-layer
  (multiple-value-bind (data reason)
      (validate-entity-dxf '((0 . "POINT") (8 . "MyLayer") (10 0.0d0 0.0d0 0.0d0)))
    (is (null reason))
    (is (equal "MyLayer" (cdr (assoc 8 data))))
    ;; Only one layer pair.
    (is (= 1 (count 8 data :key (lambda (p) (and (consp p) (car p))))))))

(test validate-passes-through-unknown-type
  ;; Permissive: an unregistered type is accepted unchanged. (MLINE is a real
  ;; DXF type not yet in the registry; WIPEOUT used to be the example here but
  ;; is registered since 2.5.309.)
  (multiple-value-bind (data reason)
      (validate-entity-dxf '((0 . "MLINE") (8 . "0") (90 . 5)))
    (is (null reason))
    (is (equal "MLINE" (cdr (assoc 0 data))))))

;;; --- Divergence D1: R13+ subclass-marker inspection -------------

(test entity-family-since-r13-p-classifies-r13-and-pre-r13
  ;; R13+ entities require their AcDb subclass markers on AutoCAD.
  (dolist (name '("ELLIPSE" "LWPOLYLINE" "RAY" "XLINE" "MTEXT" "SPLINE"))
    (is (entity-family-since-r13-p (find-entity-family name))
        "~A should be flagged R13+" name))
  ;; Pre-R13 entities are exempt.
  (dolist (name '("LINE" "POINT" "CIRCLE" "ARC" "TEXT" "SOLID" "3DFACE"
                  "POLYLINE" "INSERT"))
    (is (not (entity-family-since-r13-p (find-entity-family name)))
        "~A should NOT be flagged R13+" name)))

(test entity-family-expected-markers-lists-base-plus-subclasses
  (is (equal '("AcDbEntity" "AcDbEllipse")
             (entity-family-expected-markers (find-entity-family "ELLIPSE"))))
  ;; A non-graphical object has no base marker (no AcDbObject in DXF).
  (is (equal '("AcDbXrecord")
             (entity-family-expected-markers (find-entity-family "XRECORD")))))

(test entity-dxf-missing-markers-reports-absent-r13-markers
  ;; A marker-less ELLIPSE is missing both the base and per-class marker.
  (is (equal '("AcDbEntity" "AcDbEllipse")
             (entity-dxf-missing-markers
              '((0 . "ELLIPSE") (10 0.0d0 0.0d0 0.0d0) (11 1.0d0 0.0d0 0.0d0)
                (40 . 0.5d0) (41 . 0.0d0) (42 . 6.28d0)))))
  ;; With both markers present nothing is missing.
  (is (null (entity-dxf-missing-markers
             '((0 . "ELLIPSE") (100 . "AcDbEntity") (100 . "AcDbEllipse")
               (10 0.0d0 0.0d0 0.0d0) (11 1.0d0 0.0d0 0.0d0)
               (40 . 0.5d0) (41 . 0.0d0) (42 . 6.28d0)))))
  ;; Only the per-class marker supplied -> the base marker is still missing.
  (is (equal '("AcDbEntity")
             (entity-dxf-missing-markers
              '((0 . "ELLIPSE") (100 . "AcDbEllipse")
                (10 0.0d0 0.0d0 0.0d0) (11 1.0d0 0.0d0 0.0d0)
                (40 . 0.5d0) (41 . 0.0d0) (42 . 6.28d0)))))
  ;; A pre-R13 entity is never flagged, markers or not.
  (is (null (entity-dxf-missing-markers
             '((0 . "LINE") (10 0.0d0 0.0d0 0.0d0) (11 1.0d0 1.0d0 0.0d0)))))
  ;; An unknown type is not flagged (MLINE is unregistered; WIPEOUT was the
  ;; example before it became a registered R13+ family in 2.5.309).
  (is (null (entity-dxf-missing-markers '((0 . "MLINE") (90 . 5))))))

;;; --- XData-aware MODIFY-ENTITY -----------------------------------

(defun %make-circle (drawing)
  (add-entity drawing '((0 . "CIRCLE") (8 . "0")
                        (10 0.0d0 0.0d0 0.0d0) (40 . 1.0d0))))

(test modify-entity-preserves-xdata-when-none-supplied
  (let* ((d (make-drawing))
         (e (%make-circle d))
         (h (entity-handle-id e)))
    ;; Attach xdata via a modify that carries a -3 cell.
    (modify-entity d h '((0 . "CIRCLE") (10 0.0d0 0.0d0 0.0d0) (40 . 2.0d0)
                         (-3 ("MYAPP" (1000 . "hello") (1070 . 42)))))
    ;; A second modify with NO xdata cell must keep the xdata.
    (modify-entity d h '((0 . "CIRCLE") (10 1.0d0 1.0d0 0.0d0) (40 . 3.0d0)))
    (let* ((data (entity-handle-data (find-entity d h)))
           (xdata (find-if (lambda (p) (and (consp p) (eql -3 (car p)))) data)))
      (is (not (null xdata)))
      (is (equal "MYAPP" (car (first (cdr xdata)))))
      ;; Ordinary code updated (radius 3.0).
      (is (= 3.0d0 (cdr (assoc 40 data)))))))

(test modify-entity-merges-xdata-per-application
  (let* ((d (make-drawing))
         (e (%make-circle d))
         (h (entity-handle-id e)))
    (modify-entity d h '((0 . "CIRCLE") (10 0.0d0 0.0d0 0.0d0) (40 . 1.0d0)
                         (-3 ("APP-A" (1000 . "a"))
                             ("APP-B" (1000 . "b")))))
    ;; Replace APP-A, leave APP-B untouched, add APP-C.
    (modify-entity d h '((0 . "CIRCLE") (10 0.0d0 0.0d0 0.0d0) (40 . 1.0d0)
                         (-3 ("APP-A" (1000 . "a2"))
                             ("APP-C" (1000 . "c")))))
    (let* ((data (entity-handle-data (find-entity d h)))
           (groups (cdr (find-if (lambda (p) (and (consp p) (eql -3 (car p)))) data))))
      (is (equal "a2" (cdr (assoc 1000 (cdr (assoc "APP-A" groups :test #'string-equal))))))
      (is (equal "b"  (cdr (assoc 1000 (cdr (assoc "APP-B" groups :test #'string-equal))))))
      (is (equal "c"  (cdr (assoc 1000 (cdr (assoc "APP-C" groups :test #'string-equal)))))))))

(test modify-entity-removes-xdata-for-empty-application
  (let* ((d (make-drawing))
         (e (%make-circle d))
         (h (entity-handle-id e)))
    (modify-entity d h '((0 . "CIRCLE") (10 0.0d0 0.0d0 0.0d0) (40 . 1.0d0)
                         (-3 ("APP-A" (1000 . "a"))
                             ("APP-B" (1000 . "b")))))
    ;; An empty application group removes that application's xdata.
    (modify-entity d h '((0 . "CIRCLE") (10 0.0d0 0.0d0 0.0d0) (40 . 1.0d0)
                         (-3 ("APP-A"))))
    (let* ((data (entity-handle-data (find-entity d h)))
           (groups (cdr (find-if (lambda (p) (and (consp p) (eql -3 (car p)))) data))))
      (is (null (assoc "APP-A" groups :test #'string-equal)))
      (is (not (null (assoc "APP-B" groups :test #'string-equal)))))))
