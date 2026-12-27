;;;; application-members.lisp -- the windows, the menus and the profiles of the application in ActiveX; the files that a
;;;; document writes and reads (Wblock, Export, Import, LoadShapeFile), its transactions, and the usage of its layers.
;;;; Measured on 2026-12-27 in AutoCAD 2022, BricsCAD V25 and V27: probes/sunset/probe-application-members.lsp and
;;;; probe-application-members-2.lsp.
;;;;
;;;; clautolisp has no window of its own here: what is put in the size and the state of one is kept for the session.

(in-package #:clautolisp.cador)

(defun %report-member (given autocad bricscad)
  (clautolisp.autolisp-runtime:report-vendor-divergence "document-method" "vlax-invoke-method" given autocad bricscad))

(defun %has-bricscad-members-p () (not (eq :autocad (%current-product))))

;;; --- The windows ------------------------------------------------------------------------------------------------------

(defparameter *window-properties*
  '(("AutoCAD.Application" ("Height" 1024 :size) ("Width" 1280 :size) ("WindowLeft" 0 :place) ("WindowTop" 0 :place)
     ("WindowState" 1 :state) ("HWND" 0) ("LocaleId" 1033))
    ("AutoCAD.Document" ("Height" 768 :size) ("Width" 1024 :size) ("WindowState" 3 :state) ("HWND" 0)))
  "(PROGID (NAME DEFAULT [KIND])...): the integers that say where a window is. Without a KIND it is only read.")

(defun %window-property (object name)
  (assoc name (rest (assoc (cador-com-object-progid object) *window-properties* :test #'string-equal)) :test #'string-equal))

(defun %window-key (object name) (format nil "WINDOW:~A.~A" (cador-com-object-progid object) name))

(defun %window-notes (host object)
  (if (%application-object-p object) (cador-kept-preferences host) (cador-live-collection-ids host)))

(defun %put-window-property (host object name value)
  (let* ((kind (third (%window-property object name))) (value (%com-integer-argument (%com-plain value) name))
         (refused (case kind (:state (not (<= 1 value 3))) (:size (minusp value)))))
    (cond ((and refused (eq kind :size) (%bricscad-p)))
          (refused (%automation-error "Automation Error E_INVALIDARG; invalid argument for [~A] property: ~D" name value))
          (t (setf (gethash (%window-key object name) (%window-notes host object)) value)))))

;;; --- The menus --------------------------------------------------------------------------------------------------------

(defun %empty-collection (host progid)
  "The collection PROGID, which has nothing: clautolisp reads no menu file."
  (com-object->vla (%live-com-object host (concatenate 'string "EMPTY:" progid)
                                     (lambda () (make-cador-com-object :progid progid :collection-p t)))))

(defun %menu-groups (host)
  "Application.MenuGroups: the main group of the product, without menus and toolbars."
  (com-object->vla
   (%live-com-object
    host "MENUGROUPS"
    (lambda ()
      (let* ((group (%register-cador-com-object host (make-cador-com-object :progid "AutoCAD.MenuGroup")))
             (properties (cador-com-object-properties group)))
        (setf (gethash "Name" properties) (%al-string (if (%bricscad-p) "BRICSCAD" "ACAD"))
              (gethash "Type" properties) 0
              (gethash "MenuFileName" properties) (%al-string (if (%bricscad-p) "default.cui" "acad.cuix"))
              (gethash "Menus" properties) (%empty-collection host "AutoCAD.PopupMenus")
              (gethash "Toolbars" properties) (%empty-collection host "AutoCAD.Toolbars"))
        (make-cador-com-object :progid "AutoCAD.MenuGroups" :collection-p t
                               :collection-members (list (com-object->vla group))))))))

;;; --- The properties, for document-services.lisp -----------------------------------------------------------------------

(defun %extra-property-p (object name)
  "Whether NAME is a property of this file of the application or a document."
  (or (and (%window-property object name) t)
      (if (%application-object-p object)
          (and (member name '("MenuBar" "MenuGroups" "Application") :test #'string-equal) t)
          (or (string-equal name "SectionManager")
              (and (string-equal name "NumTransactions") (%has-bricscad-members-p))))))

(defun %extra-property-get (host object name)
  (let ((window (%window-property object name)))
    (cond (window (values (gethash (%window-key object name) (%window-notes host object)
                                   ;; the window of BricsCAD is maximized
                                   (if (and (eq :state (third window)) (%bricscad-p)) 3 (second window)))))
          ((string-equal name "Application") (host-vlax-get-acad-object host))
          ((string-equal name "MenuBar") (%empty-collection host "AutoCAD.MenuBar"))
          ((string-equal name "MenuGroups") (%menu-groups host))
          ((string-equal name "NumTransactions") (length (%transactions host)))
          ;; a drawing without sections has none
          ((%bricscad-p) nil)
          (t (%automation-error "Automation Error. The drawing has no section manager")))))

(defun %extra-property-read-only-p (object name)
  (null (third (%window-property object name))))

(defun %extra-property-put (host object name value)
  (when (%extra-property-read-only-p object name)
    (clautolisp.autolisp-runtime:signal-autolisp-runtime-error
     :com-read-only-property "VLA-OBJECT property ~A is read-only." name))
  (%put-window-property host object name value))

(macrolet ((of-menus (&rest names)
             `(progn ,@(loop for progid in '("AutoCAD.MenuBar" "AutoCAD.MenuGroups")
                             append (loop for name in names
                                          collect `(define-table-property ,name ,progid :get (host-vlax-get-acad-object host)))))))
  (of-menus "Application" "Parent"))

;;; --- The application --------------------------------------------------------------------------------------------------

(defun %application-arx (host args)
  "LoadArx and UnloadArx: clautolisp has no ObjectARX applications, so that none is there."
  (declare (ignore host))
  (let ((file (%require-com-string-argument args "LoadArx")))
    (%report-member "an ObjectARX application that is not there" "an error" "nil")
    (unless (%bricscad-p) (%automation-error "Automation Error. The ARX application ~A cannot be loaded or unloaded" file))))

(setf *application-methods*
      (append (list (cons "StatusId" (lambda (host args) (declare (ignore host args)) (%vlax-boolean nil)))
                    (cons "LoadArx" '%application-arx)
                    (cons "UnloadArx" '%application-arx))
              *application-methods*))

;;; --- Files ------------------------------------------------------------------------------------------------------------

(defun %selection-entities (host vla method)
  "The entities of the selection set VLA."
  (let ((object (and (%com-plain vla) (resolve-vla-object host vla method))))
    (unless (and object (eq :selection-set (%collection-type object))) (%invalid-argument method "selection set"))
    (loop for handle in (%selection-handles host object)
          for entity = (cador-find-entity-by-handle host handle)
          when entity collect entity)))

(defun %directory-there-p (path)
  (let ((directory (uiop:pathname-directory-pathname (uiop:parse-native-namestring path))))
    (or (equal directory #p"") (uiop:directory-exists-p directory))))

(defun %path-argument (value method)
  (let ((path (%string-argument value)))
    (when (string= "" path) (%invalid-argument method "file name"))
    (substitute #\/ #\\ path)))

(defun %document-wblock (host args)
  "Wblock(FileName, SelectionSet): a drawing with the entities of the set, where they are. They stay in this one, and in the
set. A file that is there is written again."
  (let ((path (%path-argument (first args) "Wblock")) (entities (%selection-entities host (second args) "Wblock")))
    (flet ((failed (why)
             (%report-member (format nil "Wblock and ~A" why) "nil, without a file" "an error")
             (when (%bricscad-p)
               (%automation-error "Automation Error E_FAIL; [IAcadDocument] function [WBLOCK] unspecified error"))))
      (cond ((null entities) (failed "an empty selection set"))
            ((not (%directory-there-p path)) (failed "a directory that is not there"))
            (t (%write-block-file host path (%selected-only host entities)
                                  (if (%in-model-space-p host) "*Model_Space" "*Paper_Space")
                                  (%translation 0.0d0 0.0d0 0.0d0))))
      nil)))

(defun %document-export (host args)
  "Export(FileName, Extension, SelectionSet). DXF: the whole drawing, whatever the set has; SAT: the solids and regions of
the set. The extension is always put after the name."
  (let* ((name (%path-argument (first args) "Export")) (type (string-downcase (%string-argument (second args))))
         (path (concatenate 'string name "." type)))
    (flet ((is (string) (string= type string))
           (failed () (%automation-error "Automation Error E_FAIL; [IAcadDocument] function [EXPORT] unspecified error")))
      (cond ((is "dxf") (when (%directory-there-p path) (%write-dxf-copy host path)))
            ((is "sat")
             (let ((entities (%selection-entities host (third args) "Export")))
               (unless (and (%directory-there-p path) (%write-acis-file host entities path))
                 (%report-member "Export of a SAT file without solids" "nil, without a file" "an error")
                 (when (%bricscad-p) (failed)))))
            ((member type '("wmf" "bmp" "eps") :test #'string=)
             (%automation-error "Automation Error. Export: clautolisp does not write ~A files" (string-upcase type)))
            ((%bricscad-p) (failed))
            (t (%invalid-argument "Export" "extension")))
      nil)))

(defun %entities-since (host mark)
  "The entities made after the one of the creation key MARK."
  (let ((keys (cador-creation-order host)))
    (loop for handle in (ldiff keys (member mark keys :test #'equal))
          for entity = (cador-find-entity-by-handle host handle)
          when entity collect entity)))

(defun %document-import (host args)
  "Import(FileName, InsertionPoint, ScaleFactor): what is in the model space of a DXF file, or the bodies of a SAT file. The
origin goes to the point."
  (let* ((path (%path-argument (first args) "Import")) (point (%point-argument (second args) "Import"))
         (factor (%number-argument (third args) "Import")) (type (string-downcase (or (pathname-type (pathname path)) "")))
         (found (%find-support-file (list path))) (mark (first (cador-creation-order host))))
    (flet ((refused () (%automation-error "Automation Error E_INVALIDARG; [IAcadDocument] invalid argument for [IMPORT] method.")))
      (when (or (null found) (not (plusp factor))) (refused))
      (cond ((or (string= type "dxf") (and (string= type "dwg") (%bricscad-p)))
             (let ((source (ignore-errors (clautolisp.drawing:read-drawing found))))
               (unless source (refused))
               (when (%block-entity-handles host "*Model_Space")
                 (%report-member "Import of a DXF file into a drawing that is not empty" "an error" "it is added")
                 (when (eq :autocad (%current-product)) (%automation-error "Automation Error. Invalid DXF file")))
               (%copy-block-contents host "*Model_Space" source "*Model_Space")))
            ((string= type "sat") (funcall '%cmd-acisin host (list (namestring found))))
            (t (refused)))
      (let ((*pending-modified-entities* '()) (scaling (%scaling '(0 0 0) factor)) (move (apply #'%translation point)))
        (dolist (entity (%entities-since host mark))
          ;; the parts of an entity move with it, and those of a block not at all
          (when (and (equalp "*Model_Space" (or (entity-handle-block entity) "*Model_Space"))
                     (clautolisp.drawing:graphical-entity-p entity)
                     (not (member (entity-handle-kind entity) '(:attrib :vertex :seqend))))
            (%move-entity host entity scaling)
            (%move-entity host entity move))))
      nil)))

(defun %font-file-p (path)
  "Whether the SHX file PATH is that of a font, which has no shapes."
  (with-open-file (stream path :element-type '(unsigned-byte 8))
    (let* ((bytes (make-array 40 :element-type '(unsigned-byte 8) :initial-element 0)) (count (read-sequence bytes stream))
           (head (map 'string #'code-char (subseq bytes 0 count))))
      (and (or (search "unifont" head) (search "bigfont" head)) t))))

(defun %add-shape-style (host name)
  "The record without a name that the shape file NAME has in the table of the text styles."
  (unless (cador-find-table-record host :style "")
    (let ((height (%table-record-group host :style "Standard" 42)))
      (cador-add-table-record
       host (make-symbol-table-record
             :kind :style :name ""
             :data (list (cons 0 "STYLE") (cons 2 "") (cons 70 1) (cons 40 0.0d0) (cons 41 1.0d0) (cons 50 0.0d0) (cons 71 0)
                         (cons 42 (or height 2.5d0)) (cons 3 name) (cons 4 "")))))))

(defun %document-load-shape-file (host args)
  "LoadShapeFile(FullName). AutoCAD wants the whole path."
  (let* ((name (%path-argument (first args) "LoadShapeFile")) (path (%find-shape-file name)) (base (%file-base name))
         (record (cador-find-table-record host :style "")))
    (flet ((refused (why bricscad)
             (%report-member (format nil "LoadShapeFile and ~A" why) "an error" bricscad)
             (unless (%bricscad-p) (%automation-error "Automation Error. Invalid argument ~A in LoadShapeFile" name))))
      (cond ((null path) (refused "a file that is not there" "nil"))
            ((%font-file-p path) (refused "the file of a font" "nil"))
            ((and (eq :autocad (%current-product)) (not (%file-name-p name))) (refused "a name without a directory" "it is loaded"))
            ((and record (string-equal base (or (%table-record-group host :style "" 3) "")))
             (%report-member "LoadShapeFile and a file that is loaded" "nil" "an error")
             (when (%bricscad-p)
               (%automation-error "Automation Error; [IAcadDocument] Error accessing [LOADSHAPEFILE] method. Duplicate Record name")))
            (t (pushnew (namestring path) (cador-shape-files host) :test #'string=)
               (%add-shape-style host base)))
      nil)))

;;; --- Transactions, of BricsCAD ----------------------------------------------------------------------------------------

(defun %transactions (host)
  "The copies of the drawing that the open transactions of the document made, the last one first."
  (values (gethash "TRANSACTIONS" (cador-live-collection-ids host))))

(defun (setf %transactions) (value host)
  (setf (gethash "TRANSACTIONS" (cador-live-collection-ids host)) value))

(defun %start-transaction (host args)
  (declare (ignore args))
  (push (clautolisp.drawing:copy-drawing (cador-active-drawing host)) (%transactions host))
  nil)

(defun %end-transaction (host args)
  (declare (ignore args))
  (pop (%transactions host))
  nil)

(defun %abort-transaction (host args)
  "The drawing is again what it was when the last transaction began."
  (declare (ignore args))
  (let ((state (pop (%transactions host))))
    (when state
      (%match-block-names host state)
      (clautolisp.drawing:restore-drawing (cador-active-drawing host) state :header-variable-p #'drawing-saved-sysvar-p)
      (funcall '%note-refedit host)
      (funcall '%note-block-editor host))
    nil))

(defparameter *bricscad-only-document-methods* '("StartTransaction" "EndTransaction" "AbortTransaction" "ObjectIdToObject32"))

(setf *document-methods*
      (append (list (cons "Wblock" '%document-wblock)
                    (cons "Export" '%document-export)
                    (cons "Import" '%document-import)
                    (cons "LoadShapeFile" '%document-load-shape-file)
                    (cons "StartTransaction" '%start-transaction)
                    (cons "EndTransaction" '%end-transaction)
                    (cons "AbortTransaction" '%abort-transaction)
                    (cons "ObjectIdToObject32" '%document-object-id-to-object))
              *document-methods*))

;;; --- Layers -----------------------------------------------------------------------------------------------------------

(defun %generate-usage-data (host object args)
  "Layers.GenerateUsageData: Used says from now on which layers were used at this moment."
  (declare (ignore object args))
  (let ((used (%names-in-use host)))
    (setf (gethash "LAYER-USAGE" (cador-live-collection-ids host))
          (loop for layer in (%table-names-sorted host :layer)
                collect (cons layer (and (gethash (cons :layer (string-upcase layer)) used) t))))
    nil))

(push (list :layers (cons "GenerateUsageData" '%generate-usage-data)) *collection-methods*)

(define-table-property "Used" "AutoCAD.Layer"
  :get (let ((entry (assoc record (gethash "LAYER-USAGE" (cador-live-collection-ids host)) :test #'string-equal)))
         (cond (entry (cdr entry))
               ((string= record "0") t)
               (t (%report-member "Used of a layer before GenerateUsageData" "false" "true")
                  (%bricscad-p)))))

;;; --- Blocks, on BricsCAD ----------------------------------------------------------------------------------------------

(define-table-property "IsDependent" "AutoCAD.Block" :get (and (find #\| record) t))
(define-table-property "IsFromOverlayReference" "AutoCAD.Block"
  :get (and (%external-reference-p host record) (logtest 8 (%block-flags host record))))
(define-table-property "IsResolved" "AutoCAD.Block" :get (%loaded-reference-p host record))
(define-table-property "IsUnloaded" "AutoCAD.Block"
  :get (and (%external-reference-p host record) (not (%loaded-reference-p host record))))

(defparameter *bricscad-only-block-properties* '("IsDependent" "IsFromOverlayReference" "IsResolved" "IsUnloaded"))

(defun %block-get-references (host object args)
  "GetReferences: the inserts of the block, a list."
  (declare (ignore args))
  (loop for insert in (%inserts-of host (%table-object-name object))
        unless (entity-handle-deleted-p insert) collect (%handle->vla host (entity-handle-id insert))))

;;; --- Profiles and projects --------------------------------------------------------------------------------------------

(defun %all-profile-names (host object args)
  "GetAllProfileNames: an array, in a list for the variable that is given. There is the current one."
  (declare (ignore object args))
  (let ((array clautolisp.autolisp-runtime:*com-array-wrap-hook*) (names (list (%getvar-string host "CPROFILE" "clautolisp"))))
    (list (if array (funcall array :string (mapcar #'%al-string names)) names))))

(defun %delete-profile (host object args)
  (declare (ignore object))
  (let ((name (%require-com-string-argument args "DeleteProfile")))
    (cond ((string-equal name (%getvar-string host "CPROFILE" "clautolisp"))
           (%automation-error "Automation Error. The profile ~A is the current one" name))
          (t (%report-member "DeleteProfile and a profile that is not there" "an error" "nil")
             (unless (%bricscad-p) (%automation-error "Automation Error. There is no profile ~A" name))))))

(defun %project-key (name) (concatenate 'string "PROJECT:" (string-upcase name)))

(defun %get-project-file-path (host object args)
  (declare (ignore object))
  (let* ((name (%require-com-string-argument args "GetProjectFilePath"))
         (path (gethash (%project-key name) (cador-kept-preferences host))))
    (cond (path (%al-string path))
          (t (%report-member "GetProjectFilePath and a project that is not there" "an error" "\"\"")
             (if (%bricscad-p) (%al-string "") (%automation-error "Automation Error. There is no project ~A" name))))))

(defun %set-project-file-path (host object args)
  (declare (ignore object))
  (setf (gethash (%project-key (%string-argument (first args))) (cador-kept-preferences host)) (%string-argument (second args)))
  nil)

(defun %extra-method (object name)
  "The function (HOST OBJECT ARGS) of a method of this file that a block or an object of the preferences has, or NIL."
  (flet ((is (progid method) (and (string-equal progid (cador-com-object-progid object)) (string-equal method name))))
    (cond ((is "AutoCAD.Block" "GetReferences")
           (and (%has-bricscad-members-p) (not (%space-object-p object)) '%block-get-references))
          ((is "AutoCAD.PreferencesProfiles" "GetAllProfileNames") '%all-profile-names)
          ((is "AutoCAD.PreferencesProfiles" "DeleteProfile") '%delete-profile)
          ((is "AutoCAD.PreferencesFiles" "GetProjectFilePath") '%get-project-file-path)
          ((is "AutoCAD.PreferencesFiles" "SetProjectFilePath") '%set-project-file-path))))
