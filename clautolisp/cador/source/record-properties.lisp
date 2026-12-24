(in-package #:clautolisp.cador)

;;;; The ActiveX properties of layers, linetypes, blocks and layouts, and the materials
;;;; (activex-emulation-2, slice 7). Measured 2026-12-23 in GUI AutoCAD 2022, BricsCAD V25.2 and
;;;; V27.1 (probes/sunset/probe-activex-step2m.lsp).

(defvar *table-properties* (make-hash-table :test 'equalp)
  "(PROGID . NAME) -> (GETTER PUTTER), functions of the host, the object and the name of its
record, and the new value.")

(defmacro define-table-property (name progid &key get put)
  "The property NAME of the objects of PROGID. HOST, OBJECT, RECORD, the name of the record,
NAME and, in PUT, VALUE are bound."
  `(setf (gethash (cons ,progid ,name) *table-properties*)
         (list (lambda (host object record &aux (name ,name))
                 (declare (ignorable host object record name))
                 ,get)
               ,(and put `(lambda (host object record value &aux (name ,name))
                            (declare (ignorable host object record value name))
                            ,put)))))

(defun %table-property (object name)
  (values (gethash (cons (cador-com-object-progid object) name) *table-properties*)))

(defun %get-table-property (host object row)
  (funcall (first row) host object (%table-object-name object)))

(defun %put-table-property (host object row name value)
  (unless (second row)
    (clautolisp.autolisp-runtime:signal-autolisp-runtime-error
     :com-read-only-property "VLA-OBJECT property ~A is read-only." name))
  (funcall (second row) host object (%table-object-name object) value)
  (clautolisp.drawing:note-drawing-modified (cador-active-drawing host))
  nil)

(defparameter *read-only-table-properties*
  '(("AutoCAD.Block" "IsLayout" "IsDynamicBlock")
    ("AutoCAD.Layout" "ModelType"))
  "ProgID -> the properties its objects keep themselves that cannot be set.")

(defun %table-property-read-only-p (object name)
  (let ((row (%table-property object name)))
    (if row
        (null (second row))
        (and (member name (cdr (assoc (cador-com-object-progid object) *read-only-table-properties*
                                      :test #'string-equal))
                     :test #'string-equal)
             t))))

;;; --- Layers and linetypes --------------------------------------------------------------------

(defparameter *layer-description-application* "AcAecLayerStandard")

(define-table-property "Description" "AutoCAD.Layer"
  :get (let ((record (cador-find-table-record host :layer record)))
         (%al-string
          (or (cdr (second (remove 1000 (%application-xdata (symbol-table-record-data record)
                                                            *layer-description-application*)
                                   :key #'car :test-not #'eql)))
              "")))
  :put (let ((text (%string-value value name))
             (record (cador-find-table-record host :layer record)))
         (setf (symbol-table-record-data record)
               (%put-xdata host (symbol-table-record-data record) *layer-description-application*
                           (list (cons 1000 "") (cons 1000 text))))))

(define-table-property "Lineweight" "AutoCAD.Layer"
  :get (or (%layer-record-group host record 370) -3)
  :put (let ((weight (%integer-value value name)))
         (unless (or (eql weight -3) (member weight *line-weights*)) (%refuse-value name value))
         (%set-layer-record-group host record 370 weight)))

(define-table-property "Material" "AutoCAD.Layer"
  :get (%al-string (or (car (rassoc (%layer-record-group host record 347) (%materials host)
                                    :test #'equalp))
                       "Global"))
  :put (let ((entry (assoc (%string-value value name) (%materials host) :test #'string-equal)))
         (unless entry (%refuse-value name value))
         (%set-layer-record-group host record 347 (cdr entry))))

(define-table-property "PlotStyleName" "AutoCAD.Layer"
  ;; the drawings here have colour-dependent plot styles
  :get (%al-string (format nil "Color_~D" (abs (or (%layer-record-group host record 62) 7))))
  :put (%refuse-value name value))

(define-table-property "Used" "AutoCAD.Layer"
  :get (gethash (cons :layer (string-upcase record)) (%names-in-use host)))

(define-table-property "ViewportDefault" "AutoCAD.Layer"
  :get (logtest 2 (or (%layer-record-group host record 70) 0))
  :put (let ((flags (or (%layer-record-group host record 70) 0)))
         (%set-layer-record-group host record 70
                                  (if value (logior flags 2) (logandc2 flags 2)))))

(define-table-property "Description" "AutoCAD.Linetype"
  :get (%al-string (or (%table-record-group host :ltype record 3)
                       (if (string-equal record "Continuous") "Solid line" "")))
  :put (%set-table-record-group host :ltype record 3 (%string-value value name)))

;;; --- Blocks ------------------------------------------------------------------------------------

;;; A block made here has the groups of its BLOCK in its record; one read from a file has a
;;; BLOCK_RECORD, whose 70 is the units, and its BLOCK beside. Setting a property makes the
;;; second of the first.

(defun %block-record-p (record)
  (equalp "BLOCK_RECORD" (cdr (assoc 0 (symbol-table-record-data record)))))

(defun %separate-block-record (host name)
  "The BLOCK_RECORD of the block NAME, its BLOCK kept in the drawing."
  (let ((record (or (cador-find-table-record host :block-record name)
                    (%automation-error "Automation Error. The block ~A has no record here" name)))
        (drawing (cador-active-drawing host)))
    (unless (%block-record-p record)
      (let ((data (symbol-table-record-data record)))
        (unless (clautolisp.drawing:find-block drawing name)
          (clautolisp.drawing:add-block drawing name
                                        (if (assoc 0 data) data (list* (cons 0 "BLOCK") data))))
        (setf (symbol-table-record-data record)
              (append (list (cons 0 "BLOCK_RECORD"))
                      (remove-if-not (lambda (pair) (member (car pair) '(5 330))) data)
                      (list (cons 100 "AcDbSymbolTableRecord") (cons 100 "AcDbBlockTableRecord")
                            (cons 2 name) (cons 70 0) (cons 280 1) (cons 281 0))))))
    record))

(defun %block-header-group (host name code)
  "The group CODE of the BLOCK of the block NAME."
  (let ((record (cador-find-table-record host :block-record name)))
    (cdr (assoc code (or (clautolisp.drawing:find-block (cador-active-drawing host) name)
                         (and record (not (%block-record-p record))
                              (symbol-table-record-data record)))))))

(defun %put-block-header-group (host name code value)
  (%separate-block-record host name)
  (let ((drawing (cador-active-drawing host)))
    (clautolisp.drawing:add-block
     drawing name
     (%put-group (or (clautolisp.drawing:find-block drawing name)
                     (list (cons 0 "BLOCK") (cons 2 name) (cons 70 0)))
                 code value))))

(defun %block-record-group (host name code)
  "The group CODE of the BLOCK_RECORD of the block NAME."
  (let ((record (cador-find-table-record host :block-record name)))
    (and record (%block-record-p record) (cdr (assoc code (symbol-table-record-data record))))))

(defun %put-block-record-group (host name code value)
  (%separate-block-record host name)
  (%set-table-record-group host :block-record name code value))

(define-table-property "Origin" "AutoCAD.Block"
  :get (%point-variant (%block-header-group host record 10))
  :put (%put-block-header-group host record 10 (%point-value value name)))

(define-table-property "Comments" "AutoCAD.Block"
  :get (%al-string (or (%block-header-group host record 4) ""))
  :put (%put-block-header-group host record 4 (%string-value value name)))

(define-table-property "Explodable" "AutoCAD.Block"
  :get (not (eql 0 (%block-record-group host record 280)))
  :put (%put-block-record-group host record 280 (if value 1 0)))

(define-table-property "BlockScaling" "AutoCAD.Block"
  :get (or (%block-record-group host record 281) 0)
  :put (%put-block-record-group host record 281 (%integer-value value name 0 1)))

(define-table-property "Units" "AutoCAD.Block"
  :get (or (%block-record-group host record 70) 0)
  :put (%put-block-record-group host record 70 (%integer-value value name 0 24)))

(define-table-property "Path" "AutoCAD.Block"
  :get (cond ((logtest 4 (or (%block-header-group host record 70) 0))
              (%al-string (or (%block-header-group host record 1) "")))
             ((%bricscad-p) (%al-string ""))
             (t (%automation-error "Automation Error. The block is no external reference")))
  :put (if (logtest 4 (or (%block-header-group host record 70) 0))
           (%put-block-header-group host record 1 (%string-value value name))
           (%automation-error "Automation Error. The block is no external reference")))

(define-table-property "IsXRef" "AutoCAD.Block"
  :get (%external-reference-p host record))

(define-table-property "XRefDatabase" "AutoCAD.Block"
  :get (cond ((%loaded-reference-p host record) (%reference-database host record))
             ((%bricscad-p) nil)
             (t (%automation-error "Automation Error. The block has no database of its own"))))

(define-table-property "Layout" "AutoCAD.Block"
  :get (cond ((%layout-block-name-p record) (com-object->vla (%layout-object host (%layout-name host record))))
             ((%bricscad-p) nil)
             (t (%automation-error "Automation Error. The block is not a layout"))))

;;; --- Layouts -------------------------------------------------------------------------------------

(define-table-property "Block" "AutoCAD.Layout"
  :get (com-object->vla (%block-object host (layout-block (%find-layout host record)))))

(define-table-property "TabOrder" "AutoCAD.Layout"
  :get (layout-order (%find-layout host record))
  :put (%put-tab-order host record (%integer-value value name most-negative-fixnum most-positive-fixnum)))

(defun %layout-entity (host record)
  "The LAYOUT object of the layout RECORD."
  (let ((handle (progn (%ensure-root-dictionary host)
                       (%named-object-handle host "ACAD_LAYOUT" record))))
    (or (and handle (safe-find-entity (cador-active-drawing host) handle))
        (%automation-error "Automation Error. The layout ~A has no plot settings here" record))))

(defun %plot-group (host record code)
  "The group CODE of the plot settings, the first part of a LAYOUT."
  (%group (entity-handle-data (%layout-entity host record)) code))

(defun %put-plot-group (host record code value)
  (let ((entity (%layout-entity host record)))
    (setf (entity-handle-data entity)
          (substitute-if (cons code value) (lambda (pair) (eql code (car pair)))
                         (entity-handle-data entity) :count 1))))

(define-table-property "ConfigName" "AutoCAD.Layout"
  :get (let ((device (or (%plot-group host record 2) "none_device")))
         (%al-string (if (string-equal device "none_device") "None" device)))
  :put (let ((device (%string-value value name)))
         (%put-plot-group host record 2 (if (string-equal device "None") "none_device" device))))

(macrolet
    ((strings (&rest rows)
       `(progn ,@(loop for (name code) in rows
                       collect `(define-table-property ,name "AutoCAD.Layout"
                                  :get (%al-string (or (%plot-group host record ,code) ""))
                                  :put (%put-plot-group host record ,code
                                                        (%string-value value name))))))
     (numbers (&rest rows)
       `(progn ,@(loop for (name code most) in rows
                       collect `(define-table-property ,name "AutoCAD.Layout"
                                  :get (or (%plot-group host record ,code) 0)
                                  :put (%put-plot-group host record ,code
                                                        (%integer-value value name 0 ,most))))))
     (flags (&rest rows)
       `(progn ,@(loop for (name bit) in rows
                       collect `(define-table-property ,name "AutoCAD.Layout"
                                  :get (logtest ,bit (or (%plot-group host record 70) 0))
                                  :put (let ((flags (or (%plot-group host record 70) 0)))
                                         (%put-plot-group host record 70
                                                          (if value
                                                              (logior flags ,bit)
                                                              (logandc2 flags ,bit)))))))))
  (strings ("CanonicalMediaName" 4) ("StyleSheet" 7))
  (numbers ("PaperUnits" 72 2) ("PlotRotation" 73 3) ("PlotType" 74 5) ("StandardScale" 75 32))
  (flags ("PlotViewportBorders" 1) ("ShowPlotStyles" 2) ("CenterPlot" 4) ("PlotHidden" 8)
         ("UseStandardScale" 16) ("PlotWithPlotStyles" 32) ("ScaleLineweights" 64)
         ("PlotViewportsFirst" 512)))

;;; --- Materials --------------------------------------------------------------------------------------

(defun %material-dxf (host name)
  "The groups of a new material NAME: those of Global."
  (let ((global (safe-find-entity (cador-active-drawing host)
                                  (cdr (assoc "Global" (%materials host) :test #'string-equal)))))
    (%put-group (list* (cons 0 "MATERIAL") (cons 330 "0")
                       (copy-tree (member 100 (entity-handle-data global) :key #'car)))
                1 name)))

(defun %materials-add (host object args)
  (let ((name (%require-com-string-argument args "Add")))
    (%add-dictionary-object host (%object-handle-of-kind object) name (%material-dxf host name))))

(define-entity-property "Name" (:material)
  :get (%al-string (%group data 1 ""))
  :put (let ((new (%string-value value name)))
         (multiple-value-bind (owner key) (%owning-dictionary host (entity-handle-id entity))
           (when owner (%rename-dictionary-entry host owner key new)))
         (%put-group data 1 new)))

(define-entity-property "Description" (:material)
  :get (%al-string (%group data 2 ""))
  :put (%put-group data 2 (%string-value value name)))

(defun %active-material (host)
  (let ((entry (assoc (%getvar-string host "CMATERIAL" "ByLayer") (%materials host)
                      :test #'string-equal)))
    (if entry
        (%handle->vla host (cdr entry))
        (%automation-error "Automation Error. There is no current material"))))
