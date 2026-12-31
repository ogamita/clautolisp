(in-package #:clautolisp.cador)

;;;; Document.TextStyles (activex-emulation-1): a live collection over the STYLE
;;;; table, and its AutoCAD.TextStyle objects.
;;;;
;;;; Measured 2026-12-23 in GUI AutoCAD 2022, BricsCAD V25.2 and V27.1
;;;; (probes/sunset/probe-activex-step1.lsp and probe-activex-step1b.lsp):
;;;;   - each property is a DXF group of the record: a VLA-PUT and ENTGET /
;;;;     TBLSEARCH read back the same value;
;;;;   - Add makes a record with no font, the height 0.0 on AutoCAD, 0.2 on
;;;;     BricsCAD, the width 1.0; for a name there is, it answers that style;
;;;;   - AutoCAD refuses a width of zero or less, a negative height and an
;;;;     oblique angle of 2.0; BricsCAD takes them;
;;;;   - Delete refuses Standard, and on AutoCAD the current style and one in use.
;;;; Not reproduced: AutoCAD refuses a FontFile it does not find. cador has no
;;;; font folders to look in, so it keeps the name, as BricsCAD does.

(defparameter *textstyle-com-properties*
  '(("FontFile"           3  :string  "")
    ("BigFontFile"        4  :string  "")
    ("Height"             40 :real    0d0)
    ("Width"              41 :real    1d0)
    ("ObliqueAngle"       50 :real    0d0)
    ("TextGenerationFlag" 71 :integer 0)
    ("LastHeight"         42 :real    2.5d0))
  "The properties of an AutoCAD.TextStyle: (NAME GROUP TYPE DEFAULT).")

(defun %textstyle-object (host name)
  "The identity-stable AutoCAD.TextStyle COM object for text style NAME."
  (%live-com-object
   host (concatenate 'string "STYLE:" (string-upcase name))
   (lambda ()
     (let* ((object (make-cador-com-object :progid "AutoCAD.TextStyle"))
            (props (cador-com-object-properties object)))
       (setf (gethash "Name" props)       (%al-string name)
             (gethash "ObjectName" props) (%al-string "AcDbTextStyleTableRecord"))
       object))))

(defun %textstyles-collection (host)
  "The document's live TextStyles collection object."
  (%live-com-object
   host "TEXTSTYLES"
   (lambda () (make-cador-com-object :progid "AutoCAD.TextStyles"
                                     :collection-p t
                                     :collection-kind :textstyles))))

(defun %textstyle-object-p (object)
  (string-equal (cador-com-object-progid object) "AutoCAD.TextStyle"))

(defun %textstyles-add (host args)
  "TextStyles.Add(Name): the text style NAME, made when there is none."
  (let ((name (%require-record-name
               (%require-com-string-argument args "TextStyles.Add") "TextStyles.Add")))
    (unless (cador-find-table-record host :style name)
      (cador-add-table-record
       host (make-symbol-table-record
             :kind :style :name name
             :data (list* (cons 0 "STYLE") (cons 2 name)
                          (copy-alist
                           (if (eq :bricscad (%current-product))
                               (cdr (assoc :style *entmake-table-record-defaults*))
                               (%autocad-table-record-defaults host :style)))))))
    (com-object->vla (%textstyle-object host name))))

(defun %current-textstyle-name (host)
  (or (%com-string (ignore-errors (host-getvar host "TEXTSTYLE"))) "Standard"))

(defun %textstyle-com-property (name)
  (assoc name *textstyle-com-properties* :test #'string-equal))

(defun %textstyle-com-property-get (host object name)
  "Read property NAME of a TextStyle from its record. Returns (values VALUE T)
when handled."
  (let ((style (and (%textstyle-object-p object) (%table-object-name object))))
    (cond
      ((null style) (values nil nil))
      ((string-equal name "Handle")
       (let ((record (cador-find-table-record host :style style)))
         (values (%al-string (princ-to-string (and record (symbol-table-record-id record))))
                 t)))
      ((%textstyle-com-property name)
       (destructuring-bind (group type default) (rest (%textstyle-com-property name))
         (let ((value (or (%table-record-group host :style style group) default)))
           (values (ecase type
                     (:string (%al-string value))
                     (:real (coerce value 'double-float))
                     (:integer value))
                   t))))
      (t (values nil nil)))))

(defun %textstyle-com-property-put (host object name value)
  "Write property NAME of a TextStyle into its record. Returns (values VALUE T)
when handled."
  (let ((style (and (%textstyle-object-p object) (%table-object-name object)))
        (property (%textstyle-com-property name)))
    (flet ((refuse ()
             (clautolisp.autolisp-runtime:signal-autolisp-runtime-error
              :invalid-com-property-value
              "Automation Error. Invalid input: TextStyle.~A does not take ~S." name value)))
      (cond
        ((null style) (values nil nil))
        ((string-equal name "Handle")
         (clautolisp.autolisp-runtime:signal-autolisp-runtime-error
          :com-read-only-property "VLA-OBJECT property ~A is read-only." name))
        ((null property) (values nil nil))
        (t
         (destructuring-bind (group type default) (rest property)
           (declare (ignore default))
           (%set-table-record-group
            host :style style group
            (ecase type
              (:string (or (%com-string value) (refuse)))
              (:real (unless (realp value) (refuse))
               (unless (case group
                         (40 (or (%bricscad-p) (not (minusp value))))
                         (41 (or (%bricscad-p) (<= 0.01d0 value 100)))
                         (42 (plusp value))
                         (50 (or (%bricscad-p) (funcall '%inclination value)))
                         (t t))
                 (when (member group '(41 50))
                   (%report-property-value name "a number out of range" "an error" "1.0 for a width of 0 or less, 0 for an angle"))
                 (refuse))
               (when (or (and (= group 41) (not (<= 0.01d0 value 100)))
                         (and (= group 50) (not (funcall '%inclination value))))
                 (%report-property-value name "a number out of range" "an error" "1.0 for a width of 0 or less, 0 for an angle"))
               (coerce (case group
                         ;; out of range on BricsCAD: the default
                         (41 (if (plusp value) value 1))
                         (50 (if (funcall '%inclination value) (funcall '%turn value) 0))
                         (t value))
                       'double-float))
              (:integer (cond ((not (integerp value)) (refuse))
                              ((%bricscad-p) (logand value 6))
                              ((<= 0 value 255) value)
                              (t (refuse))))))
           ;; another file is no more the font SetFont gave
           (when (eql group 3)
             (let ((record (cador-find-table-record host :style style)))
               (when (%application-xdata (symbol-table-record-data record) "ACAD")
                 (setf (symbol-table-record-data record) (%put-xdata host (symbol-table-record-data record) "ACAD" nil))))))
         (values value t))))))

(defun %textstyle-used-p (host name)
  "True when an entity of the drawing is written in the text style NAME."
  (let ((used nil))
    (clautolisp.drawing:map-entities
     (lambda (entity)
       (let ((style (and (not (entity-handle-deleted-p entity))
                         (member (entity-handle-kind entity) '(:text :mtext :attrib :attdef))
                         (or (%entity-group-value entity 7) "Standard"))))
         (when (and (stringp style) (string-equal style name)) (setf used t))))
     (cador-active-drawing host))
    used))

(defun %textstyle-delete (host object)
  "TextStyle.Delete: drop the record, unless the style is Standard, the current one
or, but on BricsCAD, in use."
  (let ((name (%table-object-name object)))
    (when (or (string-equal name "Standard")
              (string-equal name (%current-textstyle-name host))
              (and (not (eq :bricscad (%current-product)))
                   (%textstyle-used-p host name)))
      (%automation-error "Automation Error. Object is referenced by other object(s): ~A" name))
    (remhash name (cador-table host :style))
    (setf (cador-com-object-released-p object) t)
    nil))

(defvar *command-renames-p* nil
  "True while -RENAME renames an object: it may do what ActiveX refuses on AutoCAD.")

(defun %rename-table-object (host object new-name)
  "Rename the text style or layer OBJECT is, and its record, to NEW-NAME, before
its Name property is stored. The current one stays current; the layer 0 and the
style Standard keep their names (probe-activex-step1b.lsp)."
  (let* ((layer-p (%layer-object-p object))
         (kind (if layer-p :layer :style))
         (sysvar (if layer-p "CLAYER" "TEXTSTYLE"))
         (old (%table-object-name object))
         (new (%com-string new-name))
         (record (cador-find-table-record host kind old))
         (current-p (string-equal old (if layer-p
                                          (%current-layer-name host)
                                          (%current-textstyle-name host)))))
    ;; AutoCAD: a text style's Name is read-only
    (when (and (not layer-p) (not *command-renames-p*) (eq :autocad (%current-product)))
      (%automation-error "ActiveX Server returned an error: Type mismatch"))
    (when (or (null new) (%refused-record-name-p new :bar (not *command-renames-p*))
              (and (char= #\* (char new 0)) (or *command-renames-p* (not (and layer-p (%bricscad-p)))))
              (string-equal old (if layer-p "0" "Standard")))
      (%automation-error "Automation Error. Invalid input: ~A cannot be renamed to ~S." old new-name))
    (when (and (cador-find-table-record host kind new) (not (string-equal old new)))
      (%automation-error "Automation Error. Duplicate record name: ~A" new))
    (when record
      (let ((ids (cador-live-collection-ids host))
            (prefix (if layer-p "LAYER:" "STYLE:")))
        (remhash old (cador-table host kind))
        (setf (symbol-table-record-name record) new
              (gethash new (cador-table host kind)) record)
        (%set-table-record-group host kind new 2 new)
        (remhash (concatenate 'string prefix (string-upcase old)) ids)
        (setf (gethash (concatenate 'string prefix (string-upcase new)) ids)
              (cador-com-object-id object)))
      ;; the entities follow, with no event: a vendor entity refers to the record,
      ;; not to its name
      (let ((group (if layer-p 8 7)))
        (clautolisp.drawing:map-entities
         (lambda (entity)
           (let ((pair (assoc group (entity-handle-data entity))))
             (when (and pair (stringp (cdr pair)) (string-equal (cdr pair) old))
               (setf (cdr pair) new))))
         (cador-active-drawing host)))
      (when current-p (cador-set-sysvar host sysvar new)))))
