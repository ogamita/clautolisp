(in-package #:clautolisp.cador)

;;;; The current properties that a new entity takes: CECOLOR, CELTYPE, CELTSCALE, CELWEIGHT,
;;;; CETRANSPARENCY and THICKNESS, each for the group that its data do not have. BricsCAD V26, on
;;;; 2026-12-24 (probes/sunset/probe-current-properties*.lsp):
;;;;
;;;; - ENTMAKE and ENTMAKEX: every entity, the VERTEXes and ATTRIBs too; the thickness, but for a POINT;
;;;; - ActiveX: without the thickness; and the commands that draw, with it. The ATTRIBs of a block that
;;;;   these insert do not take them;
;;;; - the commands that copy or edit keep the properties of the entities; the arc of FILLET takes the
;;;;   current transparency when its lines have none.
;;;;
;;;; BricsCAD V25 and V27 do the same. AutoCAD 2022 (the same day): ENTMAKE gives the thickness to TEXT, POINT,
;;;; ATTDEF and ATTRIB too, but an LWPOLYLINE takes neither it nor the linetype scale, an MTEXT and an ELLIPSE
;;;; not that scale, and a SEQEND no transparency; DONUT gives the thickness, RECTANG does not. Any other new entity, a copy or an ATTRIB of an
;;;; INSERT, takes the current transparency when it has none.

(defparameter *types-with-thickness*
  '("LINE" "POINT" "CIRCLE" "ARC" "SOLID" "TRACE" "LWPOLYLINE" "POLYLINE" "SHAPE"))

(defparameter *commands-that-take-the-current-properties*
  '("LINE" "CIRCLE" "TEXT" "-TEXT" "DTEXT" "ATTDEF" "-ATTDEF" "3DFACE" "DONUT" "SOLID" "ARC" "PLINE" "MTEXT" "-MTEXT" "INSERT" "-INSERT" "POINT"
    "RAY" "XLINE" "ELLIPSE" "POLYGON" "RECTANG" "TRACE" "3DPOLY" "SPLINE" "MLINE" "SHAPE" "HATCH"
    "-HATCH" "BOUNDARY" "-BOUNDARY" "HELIX" "3DMESH" "PFACE" "RULESURF" "TABSURF" "REVSURF" "EDGESURF" "MINSERT" "REVCLOUD" "WIPEOUT" "DIVIDE" "MEASURE"
    "DIMLINEAR" "DIMALIGNED" "DIMRADIUS" "DIMDIAMETER" "DIMJOGGED" "DIMARC" "DIMCENTER"
    "DIMANGULAR" "DIMORDINATE" "DIMCONTINUE" "DIMBASELINE" "LEADER" "MLEADER" "-TABLE" "REGION"
    "BOX" "WEDGE" "CYLINDER" "CONE" "SPHERE" "TORUS" "PYRAMID" "EXTRUDE" "REVOLVE" "PRESSPULL" "SURFOFFSET" "SURFPATCH" "SURFSCULPT"
    "POLYSOLID" "SWEEP" "ARRAYRECT" "ARRAYPOLAR" "ARRAYPATH" "ARRAY" "SECTIONPLANE" "XEDGES" "DIMROTATED" "BHATCH" "-BHATCH" "-GRADIENT" "PLANESURF"
    "3D" "AI_BOX" "AI_WEDGE" "AI_PYRAMID" "AI_CONE" "AI_CYLINDER" "AI_SPHERE" "AI_DISH" "AI_DOME" "AI_TORUS" "DISH" "DOME"
    "MESH" "AI_RULESURF" "AI_TABSURF" "AI_REVSURF" "AI_EDGESURF" "FITLINE" "FITARC" "XFACES" "DIMLEADER" "DMEXTRUDE" "DMREVOLVE" "INSERTALIGNED"))

(defparameter *mesh-object-commands*
  '("3D" "AI_BOX" "AI_WEDGE" "AI_PYRAMID" "AI_CONE" "AI_CYLINDER" "AI_SPHERE" "AI_DISH" "AI_DOME" "AI_TORUS" "DISH" "DOME")
  "The 3D objects of BricsCAD, which take the current properties but the thickness.")

(defparameter *autocad-types-with-thickness* '("TEXT" "POINT" "ATTRIB" "ATTDEF")
  "Those that take the thickness in ENTMAKE on AutoCAD alone.")

(defun %command-takes-current-properties (name)
  "What the entities of the command NAME take: T, :NO-THICKNESS or NIL."
  (cond ((string-equal name (if (%command-bricscad-p) "DONUT" "RECTANG")) :no-thickness)
        ((member name *mesh-object-commands* :test #'string-equal) :no-thickness)
        ((member name *commands-that-take-the-current-properties* :test #'string-equal) t)))

(defun %entmake-takes-current-properties (host type)
  "What an entity of TYPE takes in ENTMAKE, as %TAKES-CURRENT-PROPERTIES, where the products differ."
  (let ((autocad (eq (%current-product) :autocad))
        (thick (/= 0 (%num (%sysvar-value host "THICKNESS" 0.0d0)))))
    (flet ((differ (when given in-autocad other)
             (when when (%report-entity-group type given in-autocad other))))
      (cond ((member type *autocad-types-with-thickness* :test #'equalp)
             (differ thick "while THICKNESS is not 0" "it takes this thickness" "it takes none")
             (if autocad t :no-thickness))
            ((member type '("LWPOLYLINE" "MTEXT" "ELLIPSE") :test #'equalp)
             (differ (or (and thick (equalp type "LWPOLYLINE")) (/= 1 (%num (%sysvar-value host "CELTSCALE" 1.0d0))))
                     "while THICKNESS or CELTSCALE is set" "it takes neither" "it takes them")
             (if autocad :flat t))
            ((equalp type "SEQEND")
             (differ (%current-transparency-groups host) "while CETRANSPARENCY is set" "it takes none"
                     "it takes this transparency")
             (if autocad :opaque t))
            (t t)))))

(defun %takes-current-properties (host operator data)
  "What the new entity of the groups DATA takes, made by OPERATOR: T, :NO-THICKNESS, :FLAT for all but the
thickness and the linetype scale, :OPAQUE for all but the transparency, :TRANSPARENCY for it alone, or NIL."
  (let ((type (%data-type-string data)))
    (or (%operator-takes-current-properties host operator data type)
        (and (eq (%current-product) :autocad) (not (%object-data-p data)) :transparency))))

(defun %operator-takes-current-properties (host operator data type)
  (case operator
    ((entmake entmakex)
     (cond ((%object-data-p data) nil)
           ;; a mesh or a 3D polyline has none
           ((and (equalp type "POLYLINE")
                 (logtest (+ 8 16 64) (or (cdr (assoc 70 data)) 0)))
            :no-thickness)
           (t (%entmake-takes-current-properties host type))))
    (command (cond ((not *command-takes-current-properties*) nil)
                   ((or (equalp type "POLYLINE") (eq *command-takes-current-properties* :no-thickness))
                    :no-thickness)
                   (t t)))
    ((add-entity add-line add-arc add-circle add-lwpolyline add-attribute) :no-thickness)
    (insert-block (and (not (equalp type "ATTRIB")) :no-thickness))))

(defun %current-color-groups (host) (%color-text-groups (%getvar-string host "CECOLOR" "BYLAYER")))

(defun %color-text-groups (color)
  "The groups of the COLOR that CECOLOR or HPCOLOR names."
  (cond ((string-equal color "BYLAYER") '())
        ((string-equal color "BYBLOCK") (list (cons 62 0)))
        ((and (< 4 (length color)) (string-equal "RGB:" color :end2 4))
         (let ((true (%layer-true-color-number (subseq color 4))))
           (and true
                (list (cons 62 (clautolisp.autolisp-runtime:aci-nearest-index
                                (ldb (byte 8 16) true) (ldb (byte 8 8) true) (ldb (byte 8 0) true)))
                      (cons 420 true)))))
        (t (let ((index (ignore-errors (parse-integer color))))
             (and index (list (cons 62 index)))))))

(defun %current-transparency-groups (host)
  (let ((percent (%sysvar-value host "CETRANSPARENCY" -1)))
    (case percent
      (-1 '())
      (-2 (list (cons 440 +transparency-by-block+)))
      (t (when (and (integerp percent) (<= 0 percent 90))
           (list (cons 440 (%transparency-group percent))))))))

(defun %default-common-group-p (pair)
  "Whether the group PAIR has the value that an entity does not list: by layer, the scale 1, visible."
  (destructuring-bind (code . value) pair
    (case code
      (62 (eql 256 value))
      (60 (eql 0 value))
      (6 (and (stringp value) (string-equal value "ByLayer")))
      (48 (and (realp value) (= 1 value)))
      (370 (eql -1 value))
      (440 (eql 0 value)))))

(defun %of-a-sweep-p (pair data)
  "Whether PAIR is one of the own groups of the surface of DATA that was swept: its 48 is no scale of a linetype."
  (and (eql 48 (car pair))
       (member pair (member-if (lambda (group) (and (consp group) (member (%com-string (cdr group)) '("AcDbExtrudedSurface" "AcDbSweptSurface") :test #'equal))) data)
               :test #'eq)))

(defun %with-true-color-index (data)
  "The groups DATA with the nearest index, 62, when they have a true colour, 420, and no index."
  (let ((true (find 420 data :key #'car)))
    (if (and true (integerp (cdr true)) (not (%data-has-code-p data 62)))
        (loop for pair in data
              when (eq pair true)
                collect (cons 62 (clautolisp.autolisp-runtime:aci-nearest-index
                                  (ldb (byte 8 16) (cdr true)) (ldb (byte 8 8) (cdr true))
                                  (ldb (byte 8 0) (cdr true))))
              collect pair)
        data)))

(defun %colors-in-order (data)
  "The groups DATA with the last colour they give: a true one, 420, takes the place of the index, 62, before it,
and an index that of the true one. Alike on AutoCAD 2022, BricsCAD V25 and V26
(probe-express-drawing-3.lsp)."
  (flet ((place (code) (position-if (lambda (pair) (and (consp pair) (eql code (car pair)))) data :from-end t))
         (without (code) (remove-if (lambda (pair) (and (consp pair) (eql code (car pair)))) data)))
    (let ((index (place 62)) (true (place 420)))
      (cond ((not (and index true (integerp (cdr (nth true data))))) data)
            ((< true index) (without 420))
            (t (let ((new (cons 62 (cdr (find 62 (%with-true-color-index (without 62)) :key #'%pair-code)))))
                 (substitute-if new (lambda (pair) (eql 62 (%pair-code pair))) data)))))))

(defun %pair-code (pair) (and (consp pair) (car pair)))

(defun %copied-data (host data)
  "The groups DATA of an entity for its copy, without its reactors: on AutoCAD it takes the current transparency
when it has none. A region gets a name of its own."
  (append (let ((copy (funcall '%without-reactor (copy-tree data))))
            (when (equal "REGION" (cdr (assoc 0 copy)))
              (let ((name (assoc 2 copy))) (when name (setf (cdr name) (funcall '%region-guid)))))
            copy)
          (and (eq (%current-product) :autocad) (not (%data-has-code-p data 440))
               (%current-transparency-groups host))))

(defun %with-current-properties (host data &optional (takes t))
  "The groups DATA of a new entity with those of the current properties that they do not have, as
%TAKES-CURRENT-PROPERTIES says."
  (let ((new '()) (type (%data-type-string data)))
    (flet ((has (&rest codes)
             (or (and (eq takes :transparency) (not (equal codes '(440))))
                 (some (lambda (code) (%data-has-code-p data code)) codes)))
           (add (code value) (push (cons code value) new)))
      (unless (has 62 420 430)
        (loop for (code . value) in (%current-color-groups host) do (add code value)))
      (unless (has 6)
        (let ((linetype (%getvar-string host "CELTYPE" "ByLayer")))
          (unless (string-equal linetype "ByLayer") (add 6 linetype))))
      (unless (or (has 48) (eq takes :flat))
        (let ((scale (%num (%sysvar-value host "CELTSCALE" 1.0d0))))
          (unless (= 1 scale) (add 48 scale))))
      (unless (has 370)
        (let ((weight (%sysvar-value host "CELWEIGHT" -1)))
          (when (and (integerp weight) (/= -1 weight)) (add 370 weight))))
      (unless (or (has 440) (eq takes :opaque))
        (loop for (code . value) in (%current-transparency-groups host) do (add code value)))
      (when (and (eq takes t) (not (has 39))
                 (or (member type *types-with-thickness* :test #'equalp)
                     (and (not *command-takes-current-properties*)
                          (member type *autocad-types-with-thickness* :test #'equalp))))
        (let ((thickness (%num (%sysvar-value host "THICKNESS" 0.0d0))))
          (unless (zerop thickness) (add 39 thickness)))))
    (setf data (%with-true-color-index
                (remove-if (lambda (pair)
                             (or (and (%default-common-group-p pair) (not (%of-a-sweep-p pair data)))
                                 ;; only an LWPOLYLINE lists the thickness 0
                                 (and (eql 39 (car pair)) (realp (cdr pair)) (zerop (cdr pair))
                                      (not (equalp type "LWPOLYLINE")))))
                           (%colors-in-order data))))
    (if (null new)
        data
        ;; before the points of a polyline, which repeat
        (let ((at (or (position-if (lambda (pair) (and (consp pair) (eql 10 (car pair)))) data)
                      (length data))))
          (append (subseq data 0 at) (nreverse new) (nthcdr at data))))))
