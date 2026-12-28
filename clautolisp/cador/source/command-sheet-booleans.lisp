;;;; command-sheet-booleans.lisp -- surfaces in UNION, SUBTRACT, INTERSECT and SLICE.
;;;;
;;;; Measured on AutoCAD 2022, BricsCAD V25 and V27: probes/sunset/probe-surfaces-cut.lsp. A surface and a solid are never joined, and
;;;; a surface takes nothing off a solid. What comes of surfaces is a new one on the current layer; a plane one when all were in one
;;;; plane. Two surfaces have curves in common. Where nothing is left, nothing is changed.

(in-package #:clautolisp.cador)

(defun %sheets-in (entities)
  "((ENTITY . FACES) ...) of those of ENTITIES that are surfaces that can be read."
  (loop for entity in entities
        for faces = (and (%surface-p entity) (%solid-faces (entity-handle-data entity) t))
        when faces collect (cons entity faces)))

(defun %sheet-as-region (faces)
  "FACES of a region when they are all in one plane, or NIL."
  (when (every (lambda (face) (and (eq :plane (sface-kind face)) (%same-surface-p (first faces) face))) faces)
    (loop for face in faces
          collect (let ((face (if (plusp (%dot-product (sface-axis face) (sface-axis (first faces)))) face (%face-from-behind face))))
                    (make-region-face :normal (sface-axis face) :loops (sface-loops face))))))

(defun %in-one-plane-p (sheets)
  (let ((faces (loop for (nil . faces) in sheets append faces))) (and (%sheet-as-region faces) t)))

(defun %draw-sheet (host type faces &optional source)
  "Draw a surface of TYPE and FACES, on the current layer or with the look of SOURCE."
  (let ((data (%surface-data host type faces)) (*command-ucs* nil))
    (%command-entity host (if source (%with-look-of source data) data))))

(defun %put-sheets (host entities type faces)
  (dolist (entity entities) (%erase-entity-and-run host entity))
  (%draw-sheet host type faces))

(defun %regions-of-sheets (sheets) (loop for (nil . faces) in sheets collect (%sheet-as-region faces)))

(defun %join-sheets (host sheets)
  (%put-sheets host (mapcar #'first sheets) (if (%in-one-plane-p sheets) "PLANESURFACE" "SURFACE")
               (if (%in-one-plane-p sheets)
                   (%faces-of-region (reduce (lambda (one other) (%combined-faces one other :union)) (%regions-of-sheets sheets)))
                   (%sheets-joined (mapcar #'rest sheets)))))

(defun %cross-sheets (host sheets)
  "What the first two surfaces have in common, and what the others have of that."
  (cond ((%in-one-plane-p sheets)
         (let ((faces (reduce (lambda (one other) (and one (%combined-faces one other :intersect))) (%regions-of-sheets sheets))))
           (when faces
             (clautolisp.autolisp-runtime:report-vendor-divergence
              "solid" "COMMAND" "INTERSECT of surfaces in one plane" "a PLANESURFACE" "a SURFACE")
             (%put-sheets host (mapcar #'first sheets) (if (%command-bricscad-p) "SURFACE" "PLANESURFACE") (%faces-of-region faces)))
           (and faces t)))
        ((rest (rest sheets)) (error 'unknown-meeting))
        (t (let ((curves (%sheets-crossing (rest (first sheets)) (rest (second sheets)))))
             (when curves
               (loop for (entity) in sheets do (%erase-entity-and-run host entity))
               (let ((*command-ucs* nil))
                 (dolist (groups (%curves-of-edges (list curves)))
                   (%command-entity host (list* (first groups) (cons 100 "AcDbEntity") (cons 8 (%current-layer-name host)) (rest groups)))))
               t)))))

(defun %one-solid (solids operation)
  "The faces of SOLIDS together, or NIL."
  (reduce (lambda (one other) (and one (%solids-together one other operation))) (mapcar #'rest solids)))

(defun %combine-sheets (host solids sheets operation)
  "UNION and INTERSECT with SHEETS; true when SOLIDS were used up by it."
  (flet ((nothing () (%region-notice host "The surfaces have nothing in common: nothing is changed.") nil))
    (cond ((eq operation :union)
           (if (rest sheets) (%join-sheets host sheets) (unless (rest solids) (%region-notice host "At least 2 solids, surfaces, or coplanar regions must be selected.")))
           nil)
          ((rest sheets) (or (%cross-sheets host sheets) (nothing)) nil)
          (solids
           (let* ((solid (%one-solid solids :intersect)) (left (and solid (%sheet-in-solid (rest (first sheets)) solid t))))
             (if left (%put-sheets host (mapcar #'first (append sheets solids)) "SURFACE" left) (nothing))
             t)))))

(defun %subtract-from-sheets (host sheets solids others)
  "What SOLIDS and the surfaces OTHERS leave of SHEETS, which become one."
  (if (and (null solids) (%in-one-plane-p (append sheets others)))
      (let ((left (reduce (lambda (one other) (and one (%combined-faces one other :subtract)))
                          (cons (reduce (lambda (one other) (%combined-faces one other :union)) (%regions-of-sheets sheets)) (%regions-of-sheets others)))))
        (if left
            (%put-sheets host (mapcar #'first (append sheets others)) "PLANESURFACE" (%faces-of-region left))
            (%region-notice host "Nothing would be left: nothing is changed.")))
      (let ((left (if (rest sheets) (%sheets-joined (mapcar #'rest sheets)) (rest (first sheets)))))
        ;; another surface has no inside: it only goes away
        (loop for (nil . solid) in solids while left do (setf left (%sheet-in-solid left solid nil)))
        (if left
            (%put-sheets host (mapcar #'first (append sheets solids others)) "SURFACE" left)
            (%region-notice host "Nothing would be left: nothing is changed.")))))

;;; --- SLICE --------------------------------------------------------------------------------------------------------------

(defun %slice-sheet (host entity faces origin normal side)
  "Cut a surface by a plane; true when the plane cuts it. A plane surface stays the same object."
  (let ((above (%sheet-beside-plane faces origin normal)) (below (%sheet-beside-plane faces origin (%v* -1 normal))))
    (when (and above below)
      (%put-sheet-parts host entity
                        (case side (:above (list above)) (:below (list below))
                          (t (if (and (%command-bricscad-p) (not (eq :planesurface (entity-handle-kind entity)))) (list below above) (list above below)))))
      t)))

(defun %put-sheet-parts (host entity parts)
  "PARTS, lists of faces, instead of the surface ENTITY; a plane surface stays the same object with the first of them."
  (cond ((eq :planesurface (entity-handle-kind entity))
         (%change-solid-faces entity (first parts) "double out")
         (dolist (part (rest parts)) (%draw-sheet host "SURFACE" part entity)))
        (t (dolist (part parts) (%draw-sheet host "SURFACE" part entity))
           (%erase-entity-and-run host entity))))

(defun %change-solid-faces (entity faces sides)
  (setf (entity-handle-data entity) (clautolisp.drawing:with-acis-lines (entity-handle-data entity) (%body-lines faces sides)))
  (%note-entity-modified entity))
