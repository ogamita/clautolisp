(in-package #:clautolisp.autolisp-builtins-core)

;;;; Functions of BricsCAD that AutoCAD has not: the properties of a layer in one viewport
;;;; (VL-VPLAYER-...), and the VLE functions on entities, tables, dictionaries, curves and
;;;; transactions. Measured in BricsCAD V25.2 and V27, which answer the same:
;;;; probes/sunset/probe-vl-vplayer.lsp and probe-vle-entities.lsp.

;;; --- VL-VPLAYER-GET-... and VL-VPLAYER-SET-... --------------------------------------

(defun %vplayer-layer-name (object)
  "The name of the layer that OBJECT, a string or an ENAME, designates; NIL when it is none."
  (let ((host (current-evaluation-host)))
    (cond ((typep object 'autolisp-string)
           (and (host-tblobjname host "LAYER" object) (autolisp-string-value object)))
          ((typep object 'autolisp-ename)
           (let ((data (host-entget host object nil)))
             (and (equalp "LAYER" (%vplayer-text (cdr (assoc 0 data)))) (%vplayer-text (cdr (assoc 2 data)))))))))

(defun %vplayer-text (value) (if (typep value 'autolisp-string) (autolisp-string-value value) value))

(defun %vplayer-layers (object operator-name)
  "The names of the layers OBJECT, one or a list. Those of a list that are not there are left out, unless none is."
  (let ((names (remove nil (mapcar #'%vplayer-layer-name (if (consp object) object (list object))))))
    (or names
        (signal-builtin-argument-error :invalid-string-argument operator-name
                                       "~A expects a layer, got ~S." operator-name object))))

(defun %vplayer-viewports (object operator-name)
  "The ENAMEs of the viewports OBJECT: an ENAME, the CVPORT of one of the current layout, or a list of them."
  (let ((host (current-evaluation-host)))
    (mapcar (lambda (viewport)
              (or (cond ((integerp viewport) (clautolisp.autolisp-host:host-layout-viewport host viewport))
                        ((and (typep viewport 'autolisp-ename)
                              (equalp "VIEWPORT" (%vplayer-text (cdr (assoc 0 (host-entget host viewport nil))))))
                         viewport))
                  (signal-builtin-argument-error :invalid-ename operator-name
                                                 "~A expects a viewport, got ~S." operator-name viewport)))
            (if (consp object) object (list object)))))

(defun %vplayer-get (layer viewport property operator-name)
  (let ((layers (%vplayer-layers layer operator-name)))
    (multiple-value-bind (value own)
        (clautolisp.autolisp-host:host-viewport-layer-property
         (current-evaluation-host) (first layers) (first (%vplayer-viewports viewport operator-name)) property)
      (values value (if own (autolisp-true) nil)))))

(defun %vplayer-set (layers viewports property value operator-name reader)
  "READER gives what the host takes of VALUE, or NIL when it is out of range; VALUE nil removes the property."
  (let ((layers (%vplayer-layers layers operator-name)) (viewports (%vplayer-viewports viewports operator-name))
        (new (and value (funcall reader value))))
    (when (or new (null value))
      (clautolisp.autolisp-host:host-put-viewport-layer-property
       (current-evaluation-host) layers viewports property new)
      (autolisp-true))))

(defun builtin-vl-vplayer-get-color (layer viewport)
  "(vl-vplayer-get-color layer viewport): (62 index own) or (420 rgb own)."
  (multiple-value-bind (color own) (%vplayer-get layer viewport :color "VL-VPLAYER-GET-COLOR")
    (list (car color) (cdr color) own)))

(defun builtin-vl-vplayer-get-linetype (layer viewport)
  (multiple-value-bind (name own) (%vplayer-get layer viewport :ltype "VL-VPLAYER-GET-LINETYPE")
    (list (make-autolisp-string (%vplayer-text name)) own)))

(defun builtin-vl-vplayer-get-lineweight (layer viewport)
  (multiple-value-list (%vplayer-get layer viewport :lweight "VL-VPLAYER-GET-LINEWEIGHT")))

(defun builtin-vl-vplayer-get-transparency (layer viewport)
  "(vl-vplayer-get-transparency layer viewport): the opacity, 255 when nothing shines through."
  (multiple-value-list (%vplayer-get layer viewport :transparency "VL-VPLAYER-GET-TRANSPARENCY")))

(defun %vplayer-integer (value operator-name)
  (truncate (if (realp value) value (require-int32 value operator-name))))

;;; An index of 0 hangs BricsCAD V25 and V27, and what is out of range was not probed further: nil here.

(defun builtin-vl-vplayer-set-color (layers viewports color)
  (%vplayer-set layers viewports :color color "VL-VPLAYER-SET-COLOR"
                (lambda (color) (let ((index (%vplayer-integer color "VL-VPLAYER-SET-COLOR")))
                                  (and (<= 1 index 255) (cons 62 index))))))

(defun builtin-vl-vplayer-set-truecolor (layers viewports color)
  (%vplayer-set layers viewports :color color "VL-VPLAYER-SET-TRUECOLOR"
                (lambda (color) (let ((rgb (%vplayer-integer color "VL-VPLAYER-SET-TRUECOLOR")))
                                  (and (<= 0 rgb #xFFFFFF) (cons 420 rgb))))))

(defun builtin-vl-vplayer-set-linetype (layers viewports linetype)
  "(vl-vplayer-set-linetype layers viewports linetype): LINETYPE a loaded one, by its name or its ENAME."
  (%vplayer-set layers viewports :ltype linetype "VL-VPLAYER-SET-LINETYPE"
                (lambda (linetype)
                  (let* ((host (current-evaluation-host))
                         (ename (if (typep linetype 'autolisp-string)
                                    (host-tblobjname host "LTYPE" linetype)
                                    linetype))
                         (data (and (typep ename 'autolisp-ename) (host-entget host ename nil))))
                    (if (equalp "LTYPE" (%vplayer-text (cdr (assoc 0 data))))
                        (%vplayer-text (cdr (assoc 2 data)))
                        (signal-builtin-argument-error
                         :invalid-string-argument "VL-VPLAYER-SET-LINETYPE"
                         "VL-VPLAYER-SET-LINETYPE expects a linetype, got ~S." linetype))))))

(defun builtin-vl-vplayer-set-lineweight (layers viewports weight)
  (%vplayer-set layers viewports :lweight weight "VL-VPLAYER-SET-LINEWEIGHT"
                (lambda (weight) (let ((weight (%vplayer-integer weight "VL-VPLAYER-SET-LINEWEIGHT")))
                                   (and (<= -3 weight 211) weight)))))

(defun builtin-vl-vplayer-set-transparency (layers viewports opacity)
  "(vl-vplayer-set-transparency layers viewports opacity): an integer from 0 to 255, or a real from 0 to 1."
  (%vplayer-set layers viewports :transparency opacity "VL-VPLAYER-SET-TRANSPARENCY"
                (lambda (opacity)
                  (let* ((number (require-number opacity "VL-VPLAYER-SET-TRANSPARENCY"))
                         (opacity (if (integerp number) number (floor (* 255 number)))))
                    (and (<= 0 opacity 255) opacity)))))

;;; --- entities -----------------------------------------------------------------------

(defun %vle-data (ename operator-name)
  "The groups of the entity ENAME, NIL when it is erased; anything but an ENAME is an error."
  (host-entget (current-evaluation-host) (require-ename ename operator-name) nil))

(defun %vle-kind (data) (%vplayer-text (cdr (assoc 0 data))))

(defun %vle-code= (wanted key) (and (realp key) (= wanted key)))

(defun %vle-group (code data)
  "The first group CODE of DATA, or what an entity has when ENTGET leaves it out; else NIL."
  (or (assoc code data :test #'%vle-code=)
      (and (some (lambda (group) (and (eql 100 (car group)) (equal "AcDbEntity" (%vplayer-text (cdr group))))) data)
           (let ((value (case (truncate code)
                          (6 (make-autolisp-string "ByLayer"))
                          (62 256)
                          (370 -1)
                          (48 1.0d0)
                          ((60 67 440) 0)
                          (410 (make-autolisp-string "Model"))
                          (39 (and (member (%vle-kind data)
                                           '("LINE" "CIRCLE" "ARC" "LWPOLYLINE" "POLYLINE" "TEXT" "POINT" "SOLID"
                                             "TRACE" "SHAPE" "ATTRIB" "ATTDEF")
                                           :test #'equal)
                                   0.0d0))
                          (210 (and (not (member (%vle-kind data) '("RAY" "XLINE" "3DFACE" "SPLINE" "VIEWPORT")
                                                 :test #'equal))
                                    (list 0.0d0 0.0d0 1.0d0))))))
             (and value (cons (truncate code) value))))))

(defun builtin-vle-ename-valid (object)
  (if (and (typep object 'autolisp-ename) (host-entget (current-evaluation-host) object nil)) (autolisp-true) nil))

(defun builtin-vle-entget (code ename)
  "(vle-entget code ename), and VLE-ENTGETOLD: the value of the first group CODE, an integer or a real, of an entity;
its default for one that ENTGET leaves out: 256 for 62 (BricsCAD V25 / V27, probe-vle-entget.lsp)."
  (unless (realp code)
    (signal-builtin-argument-error :invalid-integer-argument "VLE-ENTGET"
                                   "VLE-ENTGET expects an integer group code, got ~S." code))
  (let ((data (%vle-data ename "VLE-ENTGET")))
    (and data (cdr (%vle-group code data)))))

(defun %vle-list (object operator-name)
  "OBJECT, which must be a list with something in it."
  (if (consp object)
      (require-proper-list object operator-name)
      (signal-builtin-argument-error :invalid-list-argument operator-name
                                     "~A expects a list, got ~S." operator-name object)))

(defun builtin-vle-entget-m (codes ename)
  "(vle-entget-m codes ename): ((code . value) ...), as VLE-ENTGET has them, without those the entity has not."
  (dolist (code (%vle-list codes "VLE-ENTGET-M")) (require-int32 code "VLE-ENTGET-M"))
  (let ((data (%vle-data ename "VLE-ENTGET-M")))
    (and data (loop for code in codes for group = (%vle-group code data) when group collect group))))

(defun builtin-vle-entget-massoc (code ename)
  "(vle-entget-massoc code ename): the values of all the groups CODE that ENTGET gives."
  (unless (realp code)
    (signal-builtin-argument-error :invalid-integer-argument "VLE-ENTGET-MASSOC"
                                   "VLE-ENTGET-MASSOC expects an integer group code, got ~S." code))
  (loop for (key . value) in (%vle-data ename "VLE-ENTGET-MASSOC") when (%vle-code= code key) collect value))

(defun %vle-entmod (code ename value operator-name)
  "Give the first group CODE of ENAME the VALUE. True also when the value is refused, as on BricsCAD; NIL for a group
the entity cannot have, and for VALUE nil."
  (let* ((data (%vle-data ename operator-name)) (group (and data (%vle-group code data))))
    (when (and group value)
      (when (or (and (realp (cdr group)) (not (realp value)))
                (and (typep (cdr group) 'autolisp-string) (not (typep value 'autolisp-string)))
                (and (consp (cdr group)) (not (consp value))))
        (signal-builtin-argument-error :invalid-number-argument operator-name
                                       "~A expects another type of value for the group ~D, got ~S."
                                       operator-name code value))
      ;; the type of an entity stays
      (unless (member (car group) '(0 -1 5 100 330))
        (let ((new (cons (car group) (cond ((and (floatp (cdr group)) (integerp value)) (float value 1d0))
                                            ((and (consp value) (= 2 (length value)) (= 3 (length (cdr group))))
                                             (append value (list 0.0d0)))
                                            (t value))))
              (old (assoc (car group) data)))
          (host-entmod (current-evaluation-host) (if old (substitute new old data :count 1) (append data (list new))))))
      t)))

(defun builtin-vle-entmod (code ename value)
  "(vle-entmod code ename value)"
  (if (%vle-entmod (require-int32 code "VLE-ENTMOD") ename value "VLE-ENTMOD") (autolisp-true) nil))

(defun builtin-vle-entmod-m (groups ename)
  "(vle-entmod-m ((code . value) ...) ename): those that the entity cannot have are passed over."
  (%vle-list groups "VLE-ENTMOD-M")
  (when (%vle-data ename "VLE-ENTMOD-M")
    (dolist (group groups)
      (unless (and (consp group) (integerp (car group)))
        (signal-builtin-argument-error :invalid-list-argument "VLE-ENTMOD-M"
                                       "VLE-ENTMOD-M expects groups, got ~S." group))
      (%vle-entmod (car group) ename (cdr group) "VLE-ENTMOD-M"))
    (autolisp-true)))

;;; --- curves -------------------------------------------------------------------------

(defun builtin-vle-is-curve (object)
  (let* ((ename (if (typep object 'autolisp-vla-object)
                    (host-vlax-vla-object->ename (current-evaluation-host) object)
                    (require-ename object "VLE-IS-CURVE")))
         (data (and ename (host-entget (current-evaluation-host) ename nil)))
         (kind (%vle-kind data)))
    (if (or (member kind '("LINE" "LWPOLYLINE" "ARC" "CIRCLE" "ELLIPSE" "SPLINE" "HELIX" "LEADER" "RAY" "XLINE")
                    :test #'equal)
            ;; a mesh is none
            (and (equal kind "POLYLINE") (not (logtest 80 (or (cdr (assoc 70 data)) 0)))))
        (autolisp-true)
        nil)))

(defun builtin-vle-curve-getperimeter (object)
  "(vle-curve-getperimeter curve): its length; nil for a ray and an xline."
  (let ((curve (%curve object "VLE-CURVE-GETPERIMETER")))
    (and curve
         (let ((end (clautolisp.autolisp-host:curve-end-param curve)))
           (and end (clautolisp.autolisp-host:curve-dist-at-param curve end))))))

;;; --- tables -------------------------------------------------------------------------

(defun %vle-table-list (table names-p operator-name anonymous)
  (loop for (name . ename) in (clautolisp.autolisp-host:host-table-records
                               (current-evaluation-host) (require-symbol-table-name table operator-name))
        when (or anonymous (not (eql 0 (position #\* name))))
          collect (if names-p (make-autolisp-string name) ename)))

(defun builtin-vle-table-list (table names-p)
  "(vle-table-list table names-p): the names of the records, or their ENAMEs (those of a block are its BLOCK_RECORD),
without the anonymous ones."
  (%vle-table-list table names-p "VLE-TABLE-LIST" nil))

(defun builtin-vle-table-list-all (table names-p)
  "(vle-table-list-all table names-p): with the anonymous ones."
  (%vle-table-list table names-p "VLE-TABLE-LIST-ALL" t))

(defun builtin-vle-tblsearch (table name)
  "(vle-tblsearch table name): T when the record is there, where TBLSEARCH gives its groups."
  (let ((table (autolisp-string-value (require-string table "VLE-TBLSEARCH"))))
    (require-string name "VLE-TBLSEARCH")
    (if (and (member table +symbol-table-names+ :test #'string-equal)
             (host-tblobjname (current-evaluation-host) table name))
        (autolisp-true)
        nil)))

;;; --- dictionaries -------------------------------------------------------------------

(defun %vle-dictionary-entries (ename)
  "((NAME . ENAME) ...) of the dictionary ENAME; :NONE when it is none."
  (let ((data (host-entget (current-evaluation-host) ename nil)))
    (if (member (%vle-kind data) '("DICTIONARY" "ACDBDICTIONARYWDFLT") :test #'equalp)
        (loop for ((code . name) (nil . entry)) on data
              when (eql 3 code) collect (cons (%vplayer-text name) entry))
        :none)))

(defun %vle-entry (name dictionary)
  (let ((entries (%vle-dictionary-entries dictionary)))
    (and (consp entries) (cdr (assoc (autolisp-string-value name) entries :test #'string-equal)))))

(defun %vle-dictionary (object operator-name)
  "The dictionary OBJECT, an ENAME or the name of one of the drawing, or NIL."
  (if (typep object 'autolisp-string)
      (%vle-entry object (host-namedobjdict (current-evaluation-host)))
      (require-ename object operator-name)))

(defun builtin-vle-dictionary-list (dictionary subdictionary names-p)
  "(vle-dictionary-list dictionary subdictionary names-p): the keys of a dictionary, or the ENAMEs of its objects."
  (let* ((name "VLE-DICTIONARY-LIST")
         (ename (%vle-dictionary dictionary name))
         (ename (if (and ename subdictionary)
                    (or (%vle-entry (require-string subdictionary name) ename)
                        (signal-builtin-argument-error :invalid-string-argument name
                                                       "~A expects the name of a dictionary, got ~S." name subdictionary))
                    ename))
         (entries (and ename (%vle-dictionary-entries ename))))
    (when (eq :none entries)
      (signal-builtin-argument-error :invalid-ename name "~A expects a dictionary, got ~S." name dictionary))
    (mapcar (lambda (entry) (if names-p (make-autolisp-string (car entry)) (cdr entry))) entries)))

(defun builtin-vle-dictsearch (dictionary name)
  "(vle-dictsearch dictionary name): T when the entry is there, where DICTSEARCH gives the groups of its object."
  (if (%vle-entry (require-string name "VLE-DICTSEARCH") (require-ename dictionary "VLE-DICTSEARCH"))
      (autolisp-true)
      nil))

(defun builtin-vle-dictobjname (dictionary name)
  (let ((ename (%vle-dictionary dictionary "VLE-DICTOBJNAME")))
    (and ename (%vle-entry (require-string name "VLE-DICTOBJNAME") ename))))

;;; --- selection sets and transactions ------------------------------------------------

(defun builtin-vle-selectionset->list (pickset)
  (and pickset
       (let ((host (current-evaluation-host)) (pickset (require-pickset pickset "VLE-SELECTIONSET->LIST")))
         (loop for index below (host-sslength host pickset) collect (host-ssname host pickset index)))))

(defun builtin-vle-start-transaction ()
  "What is changed is there at once here, so a transaction has nothing to put off: T, as when one is active."
  (autolisp-true))

(defun builtin-vle-end-transaction () nil)

;;; --- variables ----------------------------------------------------------------------

(defun resolve-variable-of-product (symbol context)
  "Runtime hook (*RESOLVE-UNBOUND-VARIABLE-HOOK*): the value of a SYMBOL without one that the product gives it.
VLE-EXTENSIONS-ACTIVE is a variable of BricsCAD, no function (probe-vle-entities-2.lsp)."
  (if (string= "VLE-EXTENSIONS-ACTIVE" (autolisp-symbol-name symbol))
      (and (not (eq :autocad (%vendor-product))) (autolisp-true))
      (resolve-vla-accessor-value symbol context)))

;;; --- VL-LOCAL-UNDO-..., VL-ANNOTATIVE-... and projection: probe-undo-annotative.lsp --

(defun %local-undo (operation)
  (let ((result (clautolisp.autolisp-host:host-local-undo (current-evaluation-host) operation)))
    (if (eq t result) (autolisp-true) result)))

(defun builtin-vl-local-undo-push (&optional entity)
  "(vl-local-undo-push [entity]): keep the state of the drawing; with an entity too, for BricsCAD then takes back
what was changed elsewhere as well."
  (when entity (require-ename entity "VL-LOCAL-UNDO-PUSH"))
  (%local-undo :push))

(defun builtin-vl-local-undo-pop () (%local-undo :pop))
(defun builtin-vl-local-undo-steps () (%local-undo :steps))
(defun builtin-vl-local-undo-reset () (%local-undo :reset))
(defun builtin-vl-local-undo-clear () (%local-undo :clear))

(defun %annotative-object (object operator-name)
  "(values NAMES SUPPORTED-P) of the ENAME or VLA-object OBJECT."
  (let ((host (current-evaluation-host)))
    (clautolisp.autolisp-host:host-object-annotation-scales
     host (if (typep object 'autolisp-vla-object)
              (host-vlax-vla-object->ename host object)
              (require-ename object operator-name)))))

(defun builtin-vl-annotative-supported (object)
  (if (nth-value 1 (%annotative-object object "VL-ANNOTATIVE-SUPPORTED")) (autolisp-true) nil))

(defun builtin-vl-annotative-getscales (object)
  (mapcar #'make-autolisp-string (%annotative-object object "VL-ANNOTATIVE-GETSCALES")))

(defun builtin-vl-annotative-get (object &optional scale)
  "(vl-annotative-get object [scale]): whether OBJECT has the SCALE, by default the current one."
  (let ((name (if scale
                  (require-string scale "VL-ANNOTATIVE-GET")
                  (host-getvar (current-evaluation-host) "CANNOSCALE"))))
    (if (member (%vplayer-text name) (%annotative-object object "VL-ANNOTATIVE-GET") :test #'equalp)
        (autolisp-true)
        nil)))

(defun builtin-vl-annotative-scalelist ()
  "The names of the scales of the drawing, the last in the order of the characters first."
  (mapcar #'make-autolisp-string
          (sort (copy-list (clautolisp.autolisp-host:host-annotation-scales (current-evaluation-host))) #'string>)))

(defun builtin-vl-annotative-addscale (name paper drawing)
  "(vl-annotative-addscale name paper drawing): PAPER units of the paper for DRAWING units; T also when it is there."
  (let ((name (autolisp-string-value (require-string name "VL-ANNOTATIVE-ADDSCALE"))))
    (dolist (units (list paper drawing))
      (when (zerop (require-number units "VL-ANNOTATIVE-ADDSCALE"))
        (signal-builtin-argument-error :invalid-number-argument "VL-ANNOTATIVE-ADDSCALE"
                                       "VL-ANNOTATIVE-ADDSCALE expects a number that is not 0, got ~S." units)))
    (if (clautolisp.autolisp-host:host-add-annotation-scale (current-evaluation-host) name paper drawing)
        (autolisp-true)
        nil)))

(defun builtin-vl-annotative-removescale (name)
  "(vl-annotative-removescale name): T also when there is no such scale."
  (clautolisp.autolisp-host:host-remove-annotation-scale
   (current-evaluation-host) (autolisp-string-value (require-string name "VL-ANNOTATIVE-REMOVESCALE")))
  (autolisp-true))

(defun %annotative-ename (object operator-name)
  (if (typep object 'autolisp-vla-object)
      (host-vlax-vla-object->ename (current-evaluation-host) object)
      (require-ename object operator-name)))

(defun %annotative-change (function object names operator-name)
  (if (funcall function (current-evaluation-host) (%annotative-ename object operator-name) names)
      (autolisp-true)
      nil))

(defun %one-scale (scale operator-name)
  (and scale (list (autolisp-string-value (require-string scale operator-name)))))

(defun builtin-vl-annotative-set (object &optional scale)
  "(vl-annotative-set object [scale]): give OBJECT the SCALE, by default the current one, and the current one first when
it has none. T, or nil when that cannot be."
  (%annotative-change #'clautolisp.autolisp-host:host-annotate-object object (%one-scale scale "VL-ANNOTATIVE-SET")
                      "VL-ANNOTATIVE-SET"))

(defun builtin-vl-annotative-setscales (object &optional scales)
  "(vl-annotative-setscales object [scales]): give OBJECT the SCALES too; without them take all away."
  (let ((name "VL-ANNOTATIVE-SETSCALES"))
    (if scales
        (%annotative-change #'clautolisp.autolisp-host:host-annotate-object object
                            (mapcar (lambda (scale) (autolisp-string-value (require-string scale name)))
                                    (require-proper-list scales name))
                            name)
        (%annotative-change #'clautolisp.autolisp-host:host-deannotate-object object :all name))))

(defun builtin-vl-annotative-remove (object &optional scale)
  "(vl-annotative-remove object [scale]): take the SCALE, by default the current one, from OBJECT. nil when it has none."
  (%annotative-change #'clautolisp.autolisp-host:host-deannotate-object object
                      (%one-scale scale "VL-ANNOTATIVE-REMOVE") "VL-ANNOTATIVE-REMOVE"))

(defun builtin-vl-annotative-reset (object)
  "(vl-annotative-reset object): take all scales from OBJECT, but from an insert. T."
  (clautolisp.autolisp-host:host-reset-annotations
   (current-evaluation-host) (%annotative-ename object "VL-ANNOTATIVE-RESET"))
  (autolisp-true))

(defun builtin-vl-vector-project-pointtoentity (point direction object)
  "(vl-vector-project-pointtoentity point direction object): where the line through POINT, both ways, meets the area of
a circle, a closed polyline or a 3DFACE; nil elsewhere."
  (let ((name "VL-VECTOR-PROJECT-POINTTOENTITY") (host (current-evaluation-host)))
    (flet ((xyz (point)
             (let ((point (%curve-point-arg point name)))
               (list (float (first point) 1d0) (float (second point) 1d0) (float (or (third point) 0) 1d0)))))
      (clautolisp.autolisp-host:host-project-to-entity
       host (xyz point) (xyz direction)
       (if (typep object 'autolisp-vla-object)
           (host-vlax-vla-object->ename host object)
           (require-ename object name))))))

;;; --- VL-SUBENT-... --------------------------------------------------------------------------------------------------

;;; BricsCAD V25 and V27: probes/sunset/probe-subentities.lsp and -2.lsp. A definition is (TYPE INDEX ENAME ...): TYPE is
;;; 1 a face, 2 an edge, 4 a vertex, 16 the entity itself.

(defun %subentity-types (types name)
  "The bits TYPES; nil stands for all."
  (cond ((null types) 23)
        ((and (integerp (require-int32 types name)) (plusp types)) types)
        (t (signal-builtin-argument-error :invalid-argument name "~A expects a positive INTEGER, got ~S." name types))))

(defun %subentities-at (point types)
  "(POINT DEFINITION ...) or nil. Any of 1, 2 and 4 asks for all the parts, 16 for the entity."
  (let ((found (remove-if-not (lambda (definition) (logtest types (if (eql 16 (first definition)) 16 7)))
                              (clautolisp.autolisp-host:host-subentities-at (current-evaluation-host) point))))
    (and found
         (cons (list (float (first point) 1d0) (float (second point) 1d0) (float (or (third point) 0) 1d0)) found))))

(defun builtin-vl-subent-atpoint (first &optional (second nil two-p))
  "(vl-subent-atpoint point) or (vl-subent-atpoint types point): with two arguments the types come first, unlike in
BricsCAD's documentation."
  (let ((name "VL-SUBENT-ATPOINT"))
    (if two-p
        (let ((types (%subentity-types first name))) (%subentities-at (%curve-point-arg second name) types))
        (%subentities-at (%curve-point-arg first name) 23))))

(defun builtin-vl-subent-select (&optional prompt types osmode)
  "(vl-subent-select [prompt] [types [osmode]]): the same at a point that the user gives; OSMODE has no use here."
  (declare (ignore osmode))
  (let* ((name "VL-SUBENT-SELECT")
         (prompt (if prompt (autolisp-string-value (require-string prompt name)) "Select entity:"))
         (types (%subentity-types types name))
         (point (host-getpoint (current-evaluation-host) prompt)))
    (and (consp point) (%subentities-at point types))))

(defun %subentity-definition (object name)
  "OBJECT as (TYPE INDEX ENAME), or NIL when it is a list of something else."
  (require-proper-list object name)
  (unless object
    (signal-builtin-argument-error :invalid-list-argument name "~A expects a LIST, got nil." name))
  (and (<= 3 (length object)) (integerp (first object)) (integerp (second object)) (typep (third object) 'autolisp-ename)
       (subseq object 0 3)))

(defun %same-subentity-p (one other)
  (and (eql (first one) (first other)) (eql (second one) (second other))
       (equal (autolisp-ename-value (third one)) (autolisp-ename-value (third other)))))

(defun %drop-subentities (ename pickset)
  "Forget the parts of ENAME that PICKSET has."
  (when (and (typep pickset 'autolisp-pickset) (typep ename 'autolisp-ename))
    (setf (autolisp-pickset-subentities pickset)
          (remove (autolisp-ename-value ename) (autolisp-pickset-subentities pickset)
                  :key (lambda (definition) (autolisp-ename-value (third definition))) :test #'equal))))

(defun builtin-vl-subent-ssadd (&optional definition pickset)
  "Put a part in PICKSET. As on BricsCAD a new set stays empty: only a set that is given gets the part."
  (let ((name "VL-SUBENT-SSADD") (host (current-evaluation-host)))
    (if (null pickset)
        (host-ssadd host nil nil)
        (let ((definition (%subentity-definition definition name)) (pickset (require-pickset pickset name)))
          (when definition
            (unless (member definition (autolisp-pickset-subentities pickset) :test #'%same-subentity-p)
              (host-ssadd host pickset (third definition))
              (push definition (autolisp-pickset-subentities pickset))))
          pickset))))

(defun builtin-vl-subent-ssdel (definition pickset)
  "Take a part out of PICKSET, and with its last part the entity."
  (let* ((name "VL-SUBENT-SSDEL") (pickset (require-pickset pickset name))
         (definition (%subentity-definition definition name)) (parts (autolisp-pickset-subentities pickset)))
    (when (and definition (member definition parts :test #'%same-subentity-p))
      (let ((left (remove definition parts :test #'%same-subentity-p)) (value (autolisp-ename-value (third definition))))
        (setf (autolisp-pickset-subentities pickset) left)
        (unless (find value left :key (lambda (part) (autolisp-ename-value (third part))) :test #'equal)
          (host-ssdel (current-evaluation-host) pickset (third definition)))))
    pickset))

(defun builtin-vl-subent-ssmemb (definition pickset)
  "T when the part was put in PICKSET; an entity that SSADD put in has none."
  (let* ((name "VL-SUBENT-SSMEMB") (pickset (require-pickset pickset name))
         (definition (%subentity-definition definition name)))
    (if (and definition (member definition (autolisp-pickset-subentities pickset) :test #'%same-subentity-p))
        (autolisp-true)
        nil)))
