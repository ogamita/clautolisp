;;;; section-settings.lisp -- the settings of a section plane in ActiveX: SectionSettings and SectionTypeSettings. Measured in
;;;; AutoCAD 2022, BricsCAD V25.2 and V27.1: probes/sunset/probe-sections-2.lsp, -3.lsp and -5.lsp.

(in-package #:clautolisp.cador)

;;; --- The groups of the settings -------------------------------------------------------------------------------------------

;; The object SECTION_SETTINGS has the current kind (90) and what was changed: for each kind of section -- 1 live, 2 in two
;; dimensions, 4 in three -- its options, sources, destination and geometries. A geometry is written when something of it is put.

(defstruct (section-type (:conc-name stype-))
  "What the settings have of the KIND of section. GEOMETRIES are lists of groups, from (90 . KIND) to the 43."
  kind (options 17) sources block (file "") geometries)

(eval-when (:compile-toplevel :load-toplevel :execute)
  (defparameter *section-type-progid* "AutoCAD.SectionTypeSettings")
  (defparameter *section-geometries*
    '(("IntersectionBoundary" . 1) ("IntersectionFill" . 2) ("BackgroundLines" . 4) ("ForegroundLines" . 8) ("CurveTangencyLines" . 16))))

(defun %section-types (data)
  "The kinds of section that DATA, the groups of a SECTION_SETTINGS, has something of."
  (let ((rest (rest (member 91 data :key #'car))) (types '()))
    (flet ((next (code) (when (eql code (car (first rest))) (cdr (pop rest)))))
      (loop while (equal '(1 . "SectionTypeSettings") (first rest))
            do (pop rest)
               (let ((type (make-section-type :kind (next 90) :options (next 91))))
                 (next 92)
                 (setf (stype-sources type) (loop while (eql 330 (car (first rest))) collect (cdr (pop rest)))
                       (stype-block type) (next 331)
                       (stype-file type) (next 1))
                 (next 93)
                 (setf (stype-geometries type)
                       (loop while (equal '(2 . "SectionGeometrySettings") (first rest))
                             do (pop rest)
                             collect (loop until (or (null rest) (eql 3 (car (first rest)))) collect (pop rest))
                             do (pop rest)))
                 (pop rest)
                 (push type types))))
    (nreverse types)))

(defun %section-type-groups (type)
  (append (list (cons 1 "SectionTypeSettings") (cons 90 (stype-kind type)) (cons 91 (stype-options type))
                (cons 92 (length (stype-sources type))))
          (mapcar (lambda (handle) (cons 330 handle)) (stype-sources type))
          ;; BricsCAD writes it only when there is one
          (cond ((stype-block type) (list (cons 331 (stype-block type)))) ((not (%bricscad-p)) (list (cons 331 "0"))))
          (list (cons 1 (stype-file type)) (cons 93 (length (stype-geometries type))))
          (loop for geometry in (stype-geometries type)
                append (append (list (cons 2 "SectionGeometrySettings")) geometry (list (cons 3 "SectionGeometrySettingsEnd"))))
          (list (cons 3 "SectionTypeSettingsEnd"))))

(defun %put-section-type (data type)
  "DATA, the groups of a SECTION_SETTINGS, with TYPE; the kinds are in order."
  (let ((types (sort (cons type (remove (stype-kind type) (%section-types data) :key #'stype-kind)) #'< :key #'stype-kind)))
    (append (ldiff data (member 91 data :key #'car)) (list (cons 91 (length types))) (mapcan #'%section-type-groups types))))

(defun %section-type-of (data kind)
  (or (find kind (%section-types data) :key #'stype-kind) (make-section-type :kind kind)))

(defparameter *section-defaults*
  ;; what stands only for AutoCAD or for BricsCAD is in a list (AUTOCAD BRICSCAD)
  '((1 (1 0 8 "" "Continuous" -3 0 0 0 "") (2 5 8 "" "Continuous" -3 0 0 1 "SOLID")
       (4 0 (nil 8) "0" "Continuous" -1 0 0 0 "SOLID") (8 0 1 "" "DASHED" -3 50 50 0 "")
       (16 0 (nil 8) "0" "Continuous" -1 0 0 0 "SOLID"))
    (2 (1 8 256 "0" "Continuous" -1 0 0 0 "") (2 5 8 "0" "Continuous" -1 0 0 1 ("SOLID" "ANSI31"))
       (4 3 256 "0" "Continuous" -1 0 0 0 "") (8 2 1 "0" "DASHED" -1 0 0 0 "") (16 1 1 "0" "DASHED" -1 0 0 0 ""))
    (4 (1 1 256 "0" "Continuous" -1 0 0 0 "") (2 5 8 "0" "Continuous" -1 0 0 1 "SOLID")
       (4 0 256 "0" "Continuous" -1 0 0 0 "") (8 0 1 "0" "DASHED" -1 0 0 0 "")
       (16 0 (nil 256) "0" "Continuous" -1 0 0 0 "")))
  "KIND -> (GEOMETRY FLAGS COLOUR LAYER LINETYPE LINEWEIGHT FACE-TRANSPARENCY EDGE-TRANSPARENCY PATTERN-TYPE PATTERN).")

(defun %section-geometry (type bit)
  "The groups of the geometry BIT of TYPE: those written, or those it has before anything was put."
  (or (find bit (stype-geometries type) :key (lambda (groups) (%group groups 91)))
      (destructuring-bind (flags colour layer linetype weight face edge pattern-type pattern)
          (or (rest (assoc bit (rest (assoc (stype-kind type) *section-defaults*))))
              '(8 256 "0" "Continuous" -1 0 0 0 ""))
        (flet ((own (value) (if (consp value) (if (%bricscad-p) (second value) (first value)) value)))
          (list (cons 90 (stype-kind type)) (cons 91 bit) (cons 92 flags) (cons 62 (own colour)) (cons 8 layer) (cons 6 linetype)
                (cons 40 1.0d0) (cons 1 "ByColor") (cons 370 weight) (cons 70 face) (cons 71 edge) (cons 72 pattern-type)
                (cons 2 (own pattern)) (cons 41 0.0d0) (cons 42 1.0d0) (cons 43 1.0d0))))))

(defun %put-section-geometry (type groups)
  "TYPE with the GROUPS of one of its geometries, which are in order."
  (let ((new (copy-section-type type)) (bit (%group groups 91)))
    (setf (stype-geometries new)
          (sort (cons groups (remove bit (stype-geometries type) :key (lambda (geometry) (%group geometry 91))))
                #'< :key (lambda (geometry) (%group geometry 91))))
    new))

;;; --- SectionSettings ------------------------------------------------------------------------------------------------------

(define-entity-property "Settings" (:sectionobject) :get (%handle->vla host (%group data 360)))

(defun %section-kind (value method)
  "The kind of section VALUE. There is a fourth one, for which AutoCAD hangs and BricsCAD has settings."
  (let ((kind (%com-plain value)))
    (cond ((member kind '(1 2 4)) kind)
          ((and (integerp kind) (%bricscad-p))
           (%report-member (format nil "~A of a kind of section that is none" method) "an error" "it is taken")
           kind)
          (t (%invalid-argument method "kind of section")))))

(define-entity-property "CurrentSectionType" (:section_settings)
  :get (%group data 90 2) :put (%put-group data 90 (%section-kind value name)))

(defun %section-type-settings (host entity kind)
  "GetSectionTypeSettings(secType)."
  (when (eql 8 (%com-plain kind))
    (clautolisp.autolisp-runtime:report-vendor-crash "GetSectionTypeSettings" "the kind 8" :autocad "AutoCAD hangs at a member of what it gives"))
  (let ((kind (%section-kind kind "GetSectionTypeSettings")) (handle (entity-handle-id entity)))
    (com-object->vla (%live-com-object host (format nil "SECTIONTYPE:~A:~D" handle kind)
                                       (lambda () (make-cador-com-object :progid *section-type-progid*
                                                                         :collection-kind (list :section-type handle kind)))))))

(push '("GetSectionTypeSettings" 1 %section-type-settings :section_settings) *entity-part-methods*)

;;; --- SectionTypeSettings --------------------------------------------------------------------------------------------------

(defun %section-type-place (host object)
  "(values SETTINGS TYPE) of the object that GetSectionTypeSettings gave."
  (destructuring-bind (handle kind) (rest (cador-com-object-collection-kind object))
    (let ((settings (%object-of host handle)))
      (unless settings (%automation-error "Automation Error. The section was erased"))
      (values settings (%section-type-of (entity-handle-data settings) kind)))))

(defun %store-section-type (host object type)
  (let ((settings (%section-type-place host object)))
    (%change-entity settings (%put-section-type (entity-handle-data settings) type))))

(defparameter *section-puts-refused*
  '((1 "GenerationOptions" "DestinationFile" (1 "Layer" "PlotStyleName" "DivisionLines" "Visible") (2 "Layer" "PlotStyleName")
       (4 t) (8 "Layer" "PlotStyleName" "HiddenLine") (16 t))
    (2 (1 "Visible") (2 "FaceTransparency") (8 "FaceTransparency" "EdgeTransparency"))
    (4 (1 "DivisionLines") (2 "FaceTransparency") (4 "HiddenLine" "Visible")
       (8 "FaceTransparency" "EdgeTransparency" "HiddenLine") (16 t)))
  "KIND -> what AutoCAD does not let put: properties, and (GEOMETRY PART ...), where T is every part.")

(defun %vet-section-put (type bit part name value)
  "Refuse what AutoCAD does not take for the kind of TYPE: PART of the geometry BIT, or the property NAME."
  (let ((refused (rest (assoc (stype-kind type) *section-puts-refused*))))
    (when (if bit
              (intersection (list t part) (rest (assoc bit (remove-if-not #'consp refused))) :test #'equal)
              (member name refused :test #'equal))
      (%report-member (format nil "~A of the settings for sections of the kind ~D put" name (stype-kind type)) "an error" "it is taken")
      (unless (%bricscad-p) (%refuse-value name value)))))

(defmacro define-section-part (part geometries &key get put)
  "The property PART of the GEOMETRIES of a kind of section; GROUPS, its groups, is bound, and PUT returns the new ones."
  `(progn
     ,@(loop for (prefix . bit) in *section-geometries*
             when (or (eq t geometries) (member bit geometries))
               collect `(define-table-property ,(concatenate 'string prefix part) ,*section-type-progid*
                          :get (let ((groups (%section-geometry (nth-value 1 (%section-type-place host object)) ,bit)))
                                 (declare (ignorable groups))
                                 ,get)
                          :put (let* ((type (nth-value 1 (%section-type-place host object))) (groups (%section-geometry type ,bit)))
                                 (declare (ignorable groups))
                                 (%vet-section-put type ,bit ,part name value)
                                 (let ((new ,put)) (%store-section-type host object (%put-section-geometry type new))))))))

(macrolet ((flag (part mask geometries)
             `(define-section-part ,part ,geometries
                :get (%vlax-boolean (logtest ,mask (%group groups 92)))
                :put (%put-group groups 92 (if (%com-true-p value) (logior ,mask (%group groups 92)) (logandc2 (%group groups 92) ,mask)))))
           (number (part code geometries)
             `(define-section-part ,part ,geometries
                :get (%num (%group groups ,code)) :put (%put-group groups ,code (%real-value value name))))
           (whole (part code geometries)
             `(define-section-part ,part ,geometries
                :get (%group groups ,code) :put (%put-group groups ,code (%integer-value value name)))))
  (flag "Visible" 1 (2 4 8 16))
  (flag "HiddenLine" 2 (4 8))
  (flag "DivisionLines" 8 (1))
  (number "LinetypeScale" 40 t)
  (number "HatchAngle" 41 (2))
  (whole "Lineweight" 370 t)
  (whole "FaceTransparency" 70 (2 8))
  (whole "EdgeTransparency" 71 (8))
  (whole "HatchPatternType" 72 (2)))

(define-section-part "Visible" (1)
  :get (progn (%report-member (format nil "~A of the settings of a section" name) "it is there" "an error: not available")
              (when (%bricscad-p) (%automation-error "Automation Error. Property [~:@(~A~)] not available" name))
              (%vlax-boolean (logtest 1 (%group groups 92))))
  :put (progn (when (%bricscad-p) (%automation-error "Automation Error. Property [~:@(~A~)] not available" name))
              (%put-group groups 92 (if (%com-true-p value) (logior 1 (%group groups 92)) (logandc2 (%group groups 92) 1)))))

(define-section-part "Color" t
  :get (let ((colour (%group groups 62)))
         (unless colour
           (%automation-error "Automation Error. ~A: these lines have no colour in this kind of section" name))
         (%color-object host colour))
  :put (%put-group groups 62 (%color-argument host value name)))

(define-section-part "Layer" t :get (%al-string (%group groups 8)) :put (%put-group groups 8 (%string-value value name)))

;; BricsCAD reads and writes the group of the layer for them
(macrolet ((name-or-layer (part code)
             `(define-section-part ,part t
                :get (progn (%report-member (format nil "~A of the settings of a section" name) "it" "the layer")
                            (%al-string (%group groups (if (%bricscad-p) 8 ,code))))
                :put (progn (%report-member (format nil "~A of the settings of a section put" name) "it is put" "the layer is put")
                            (%put-group groups (if (%bricscad-p) 8 ,code) (%string-value value name))))))
  (name-or-layer "Linetype" 6)
  (name-or-layer "PlotStyleName" 1))

(define-section-part "HatchPatternName" (2)
  :get (%al-string (%group groups 2)) :put (%put-group groups 2 (%string-value value name)))

;; the two groups are the other way round in BricsCAD
(define-section-part "HatchScale" (2)
  :get (%num (%group groups (if (%bricscad-p) 43 42)))
  :put (%put-group groups (if (%bricscad-p) 43 42) (%real-value value name)))
(define-section-part "HatchSpacing" (2)
  :get (%num (%group groups (if (%bricscad-p) 42 43)))
  :put (%put-group groups (if (%bricscad-p) 42 43) (%real-value value name)))

(defun %block-of-handle (host handle)
  "The object of the block whose record is HANDLE, or NIL."
  (loop for name in (%table-names-sorted host :block-record)
        when (equalp handle (%block-handle host name)) return (com-object->vla (%block-object host name))))

(defun %block-handle-of (host value name)
  "The handle of the block VALUE, an object or, on BricsCAD, an ename."
  (cond ((typep value 'clautolisp.autolisp-runtime:autolisp-ename)
         (%report-member "an ename as DestinationBlock of a section" "an error" "it is taken")
         (unless (%bricscad-p) (%refuse-value name value))
         (ename->handle value 'vlax-put-property host))
        (t (let ((object (resolve-vla-object host value 'vlax-put-property)))
             (unless (equal "AutoCAD.Block" (cador-com-object-progid object)) (%refuse-value name value))
             (when (%space-object-p object)
               (%report-member "the model space as DestinationBlock of a section" "an error" "it is taken")
               (unless (%bricscad-p) (%refuse-value name value)))
             (%block-handle host (%table-object-name object))))))

(macrolet ((of-type (name get put)
             `(define-table-property ,name ,*section-type-progid*
                :get (let ((type (nth-value 1 (%section-type-place host object)))) (declare (ignorable type)) ,get)
                :put (let ((type (copy-section-type (nth-value 1 (%section-type-place host object)))))
                       (%vet-section-put type nil nil name value)
                       ,put
                       (%store-section-type host object type)))))
  (of-type "GenerationOptions" (stype-options type) (setf (stype-options type) (%integer-value value name)))
  (of-type "DestinationFile" (%al-string (stype-file type)) (setf (stype-file type) (%string-value value name)))
  (of-type "SourceObjects"
           (let ((sources (loop for handle in (stype-sources type) for entity = (cador-find-entity-by-handle host handle) when entity collect entity)))
             (unless sources
               (%report-member "SourceObjects of a section without any" "an error" "nil")
               (unless (%bricscad-p) (%automation-error "Automation Error. ~A: there are none" name)))
             (and sources (%entities-variant host sources)))
           (setf (stype-sources type) (mapcar (lambda (vla) (%vla-handle host vla)) (%com-list value))))
  (of-type "DestinationBlock"
           (or (and (stype-block type) (%block-of-handle host (stype-block type))) (if (%bricscad-p) nil (%com-variant :empty nil)))
           (setf (stype-block type) (%block-handle-of host value name))))
