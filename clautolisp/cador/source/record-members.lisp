;;;; record-members.lisp -- ActiveX members of the records and of a dictionary: GetFont and SetFont of a text style, CopyFrom of
;;;; a dimension style, Replace of a dictionary, and more of a view and of a viewport of the model.
;;;; Measured in AutoCAD 2022, BricsCAD V25.2 and V27.1: probes/sunset/probe-record-members.lsp.

(in-package #:clautolisp.cador)

;;; --- The font of a text style ------------------------------------------------------------------------------------

(defparameter *font-files*
  '(("Arial" "arial" "arialbd" "ariali" "arialbi") ("Arial Black" "ariblk") ("Arial Narrow" "arialn" "arialnb" "arialni" "arialnbi")
    ("Calibri" "calibri" "calibrib" "calibrii" "calibriz") ("Candara" "candara" "candarab" "candarai" "candaraz")
    ("Comic Sans MS" "comic" "comicbd" "comici" "comicz") ("Consolas" "consola" "consolab" "consolai" "consolaz")
    ("Constantia" "constan" "constanb" "constani" "constanz") ("Corbel" "corbel" "corbelb" "corbeli" "corbelz")
    ("Courier New" "cour" "courbd" "couri" "courbi") ("Georgia" "georgia" "georgiab" "georgiai" "georgiaz") ("Impact" "impact")
    ("Lucida Console" "lucon") ("Microsoft Sans Serif" "micross") ("Segoe UI" "segoeui" "segoeuib" "segoeuii" "segoeuiz")
    ("Symbol" "symbol") ("Tahoma" "tahoma" "tahomabd") ("Times New Roman" "times" "timesbd" "timesi" "timesbi")
    ("Trebuchet MS" "trebuc" "trebucbd" "trebucit" "trebucbi") ("Verdana" "verdana" "verdanab" "verdanai" "verdanaz")
    ("Webdings" "webdings") ("Wingdings" "wingding"))
  "The fonts of Windows: the name, and the files of the plain, bold, italic, and bold italic ones.")

(defconstant +font-bold+ #x2000000)
(defconstant +font-italic+ #x1000000)

(defun %font-file (face bold italic)
  "The file of the font FACE, or NIL. BricsCAD names that of the plain one."
  (let ((files (rest (assoc face *font-files* :test #'string-equal))))
    (and files
         (concatenate 'string (or (and (not (%bricscad-p)) (nth (+ (if bold 1 0) (if italic 2 0)) files)) (first files)) ".ttf"))))

(defun %textstyle-get-font (host object args)
  "The values of GetFont: the typeface, bold, italic, the character set, the pitch and family."
  (declare (ignore args))
  (let* ((data (symbol-table-record-data (%object-record host object))) (pairs (%application-xdata data "ACAD"))
         (face (or (%com-string (cdr (assoc 1000 pairs))) "")) (look (cdr (assoc 1071 pairs)))
         ;; AutoCAD: the default character set for a font of shapes
         (file (or (%com-string (%group data 3)) "")) (shapes (not (search ".tt" file :test #'char-equal))))
    (if look
        (list (%al-string face) (%vlax-boolean (logtest +font-bold+ look)) (%vlax-boolean (logtest +font-italic+ look))
              (ldb (byte 16 8) look) (ldb (byte 8 0) look))
        (list (%al-string "") (%vlax-boolean nil) (%vlax-boolean nil) (if (and shapes (not (%bricscad-p))) 1 0) 0))))

(defun %textstyle-set-font (host object args)
  "SetFont(Typeface, Bold, Italic, Charset, PitchAndFamily)."
  (destructuring-bind (&optional face bold italic (charset 0) (pitch 0)) args
    (unless (and bold italic) (%refuse-value "Bold" nil))
    (let* ((name "Typeface") (face (%string-value face name)) (bold (%com-boolean-in bold "Bold")) (italic (%com-boolean-in italic "Italic"))
           (file (%font-file face bold italic)) (record (%object-record host object))
           (charset (%integer-value charset "Charset")) (pitch (%integer-value pitch "PitchAndFamily")))
      (unless (or file (string= face "") (%bricscad-p)) (%refuse-value name (first args)))
      (unless (and (string= face "") (null file) (not (%bricscad-p)))
        (%set-table-record-group host :style (symbol-table-record-name record) 3 (or file "")))
      (setf (symbol-table-record-data record)
            (%put-xdata host (symbol-table-record-data record) "ACAD"
                        (and (string/= face "")
                             (list (cons 1000 face)
                                   (cons 1071 (logior (if bold +font-bold+ 0) (if italic +font-italic+ 0)
                                                      (ash (ldb (byte (if (%bricscad-p) 8 16) 0) charset) 8) (ldb (byte 8 0) pitch)))))))
      nil)))

;;; --- CopyFrom of a dimension style ---------------------------------------------------------------------------------

(defun %put-style-variables (host name value-of)
  "Give the dimension style NAME the values VALUE-OF returns for the variable, its code and its group, NIL for the default."
  (let* ((record (cador-find-table-record host :dimstyle name)) (codes (mapcar #'second *dimension-variables*))
         (new (loop for (variable code group) in *dimension-variables*
                    for value = (funcall value-of variable code group)
                    ;; a style says nothing of what is as in a new one
                    unless (or (null value) (equal value "0")
                               (let ((default (or (%style-default "" variable code) (if (eql code 50) (/ pi 4) 0))))
                                 (if (and (realp value) (realp default)) (< (abs (- value default)) 1d-9) (equalp value default))))
                      collect (cons code value))))
    (setf (symbol-table-record-data record)
          (append (remove-if (lambda (pair) (and (consp pair) (member (car pair) codes))) (symbol-table-record-data record)) new))
    (funcall '%redraw-dimensions host name)
    (clautolisp.drawing:note-drawing-modified (cador-active-drawing host))
    nil))

(defun %dimstyle-copy-from (host object args)
  "CopyFrom(StyleSource): the variables of the drawing, of a dimension or of another style."
  (unless (first args) (%automation-error "Automation Error. CopyFrom: the source is missing"))
  (let* ((name (symbol-table-record-name (%object-record host object)))
         (source (resolve-vla-object host (first args) 'vlax-invoke-method))
         (entity (%resolve-backing-entity host source)) (progid (cador-com-object-progid source)))
    (cond ((string-equal progid "AutoCAD.Document")
           (%put-style-variables host name (lambda (variable code group)
                                             (declare (ignore code group))
                                             (%dimension-group-value host variable (%sysvar-value host variable nil)))))
          ((eq :dimstyle (%object-table-kind source))
           (clautolisp.autolisp-runtime:report-vendor-crash "DimStyle.CopyFrom" "another style" :bricscad "BricsCAD ends")
           (let ((other (symbol-table-record-data (%object-record host source))))
             (%put-style-variables host name (lambda (variable code group) (declare (ignore variable group)) (%group other code)))))
          ((and entity (member (entity-handle-kind entity) '(:dimension :arc_dimension :large_radial_dimension :leader :tolerance)))
           (let* ((data (entity-handle-data entity)) (own (%dimension-overrides data))
                  (record (cador-find-table-record host :dimstyle (or (%com-string (%group data 3)) "Standard"))))
             (%put-style-variables host name (lambda (variable code group)
                                               (declare (ignore variable group))
                                               (let ((pair (assoc code own)))
                                                 (if pair (cddr pair) (and record (%group (symbol-table-record-data record) code))))))))
          ;; nothing to copy
          (t nil))))

;;; --- Replace of a dictionary ----------------------------------------------------------------------------------------

(defun %dictionary-replace (host object args)
  "Replace(OldName, Object): the entry has the other object, and what it had is erased. AutoCAD and BricsCAD V27 make an entry
that is not there."
  (let* ((dictionary (%object-handle-of-kind object)) (drawing (cador-active-drawing host))
         (key (%require-com-string-argument args "Replace")) (new (%vla-handle host (second args)))
         (old (cdr (assoc key (%dictionary-entries host dictionary) :test #'string-equal)))
         (entity (safe-find-entity drawing new)))
    (cond ((and entity (%graphical-object-p entity))
           (unless (%bricscad-p) (%automation-error "Automation Error. Invalid input: an entity cannot be in a dictionary.")))
          ((equalp old new) nil)
          (t (clautolisp.drawing:dictionary-remove-entry drawing dictionary key)
             (clautolisp.drawing:dictionary-add-entry drawing dictionary key new)
             (when (and old (safe-find-entity drawing old)) (%erase-entity-of-entry host old))))
    nil))

(defun %erase-entity-of-entry (host handle)
  (%forget-extension-dictionary host handle)
  (%entity-delete host (safe-find-entity (cador-active-drawing host) handle)))

;;; --- A viewport of the model -----------------------------------------------------------------------------------------

(defun %viewport-value (host object record code variable)
  "The group CODE of the viewport; of the active one what the system VARIABLE says."
  (or (and variable (%active-viewport-p object) (ignore-errors (host-getvar host variable)))
      (%group (symbol-table-record-data (cador-find-table-record host :vport record)) code)))

(defun %put-viewport-value (host object record code variable value)
  (if (and variable (%active-viewport-p object))
      (host-setvar host variable value)
      (%set-table-record-group host :vport record code value)))

(define-table-property "ArcSmoothness" "AutoCAD.Viewport"
  :get (or (%viewport-value host object record 72 nil) 100)
  ;; 0 and more than 20000 only in BricsCAD V27
  :put (%set-table-record-group host :vport record 72 (%integer-value value name 1 20000)))

(define-table-property "SnapBasePoint" "AutoCAD.Viewport"
  :get (%wrap-com-point (%doubles (subseq (or (%viewport-value host object record 13 "SNAPBASE") '(0 0)) 0 2)))
  :put (let ((point (%unwrap-com-point value name)))
         (unless (or (= 2 (length point)) (%bricscad-p)) (%refuse-value name value))
         (%put-viewport-value host object record 13 "SNAPBASE" (%doubles (subseq point 0 2)))))

(define-table-property "UCSIconAtOrigin" "AutoCAD.Viewport"
  :get (logtest 2 (or (%viewport-value host object record 74 "UCSICON") 0))
  :put (let ((flags (or (%viewport-value host object record 74 "UCSICON") 0)))
         (%put-viewport-value host object record 74 "UCSICON" (if value (logior flags 2) (logandc2 flags 2)))))

(defun %viewport-height (host object record) (%num (or (%viewport-value host object record 40 "VIEWSIZE") 1)))

(define-table-property "Width" "AutoCAD.Viewport"
  :get (* (%viewport-height host object record) (%num (or (%viewport-value host object record 41 nil) 1)))
  :put (let ((width (%real-value value name :from 0)) (height (%viewport-height host object record)))
         (when (and (zerop width) (not (%bricscad-p))) (%refuse-value name value))
         (%set-table-record-group host :vport record 41 (/ width height))))

(defun %viewport-spacing (code variable)
  "(values GETTER SETTER): the methods of the two distances of the snap or of the grid."
  (values
   (lambda (host object args)
     (declare (ignore args))
     (let ((pair (%viewport-value host object (%table-object-name object) code variable)))
       (list (%num (or (first pair) 0)) (%num (or (second pair) 0)))))
   (lambda (host object args)
     (let ((x (%real-value (first args) "XSpacing")) (y (%real-value (second args) "YSpacing")))
       (%put-viewport-value host object (%table-object-name object) code variable (list x y))
       nil))))

(defun %viewport-set-view (host object args)
  "SetView(View): what the view shows."
  (let* ((view (%object-record host (resolve-vla-object host (first args) 'vlax-invoke-method))) (record (%table-object-name object)))
    (unless (and view (eq :view (symbol-table-record-kind view))) (%automation-error "Automation Error. SetView needs a view."))
    (let* ((data (symbol-table-record-data view)) (height (%num (or (%group data 40) 1))) (width (%num (or (%group data 41) 1)))
           (centre (%doubles (subseq (or (%group data 10) '(0 0)) 0 2))))
      (if (%active-viewport-p object)
          (progn (host-set-derived-sysvar host "VIEWDIR" (%3d (or (%group data 11) '(0 0 1))))
                 (host-set-derived-sysvar host "TARGET" (%3d (or (%group data 12) '(0 0 0))))
                 (%store-view host centre height))
          (loop for (code value) in (list (list 12 centre) (list 40 height) (list 41 (/ width height))
                                          (list 16 (%3d (or (%group data 11) '(0 0 1)))) (list 17 (%3d (or (%group data 12) '(0 0 0)))))
                do (%set-table-record-group host :vport record code value)))
      nil)))

(defparameter *viewport-splits*
  (let ((a 1/3) (b 2/3) (h 1/2))
    `(((0 ,h 1 1) (0 0 1 ,h))
      ((,h 0 1 1) (0 0 ,h 1))
      ((,h 0 1 1) (0 ,h ,h 1) (0 0 ,h ,h))
      ((,h ,h 1 1) (0 0 ,h 1) (,h 0 1 ,h))
      ((0 ,b 1 1) (0 0 1 ,a) (0 ,a 1 ,b))
      ((,b 0 1 1) (0 0 ,a 1) (,a 0 ,b 1))
      ((0 ,h 1 1) (,h 0 1 ,h) (0 0 ,h ,h))
      ((,h ,h 1 1) (0 0 1 ,h) (0 ,h ,h 1))
      ((,h ,h 1 1) (,h 0 1 ,h) (0 ,h ,h 1) (0 0 ,h ,h))))
  "For each of the constants acViewport2Horizontal... (0 to 8) the parts (X0 Y0 X1 Y1) of a viewport on AutoCAD; the viewport
becomes the first: probe-last-members-3.lsp.")

(defun %viewport-corners-of (host object record)
  "(X0 Y0 X1 Y1) of the viewport of RECORD on the screen, from 0 to 1; of the active one those of the current viewport."
  (if (%active-viewport-p object)
      (rest (first (cador-model-viewports host)))
      (flet ((corner (code default) (%doubles (subseq (or (%group (symbol-table-record-data record) code) default) 0 2))))
        (append (corner 10 '(0 0)) (corner 11 '(1 1))))))

(define-table-property "LowerLeftCorner" "AutoCAD.Viewport"
  :get (%wrap-com-point (subseq (%viewport-corners-of host object (cador-find-table-record host :vport record)) 0 2)))
(define-table-property "UpperRightCorner" "AutoCAD.Viewport"
  :get (%wrap-com-point (subseq (%viewport-corners-of host object (cador-find-table-record host :vport record)) 2)))

(defun %viewport-split (host object args)
  "Split(NumWins): the configuration of the viewport has several; they are shown when it is made the active one. BricsCAD does
not have it."
  (%report-member "Split of a viewport" "the viewport is divided" "an error")
  (when (%bricscad-p) (%automation-error "Automation Error E_NOTIMPL; [Split] not implemented yet"))
  (let* ((kind (%com-integer-argument (first args) "Split")) (parts (and (<= 0 kind 8) (nth kind *viewport-splits*)))
         (name (%table-object-name object)) (record (cador-find-table-record host :vport name)))
    (unless parts (%invalid-argument "Split" "number of windows"))
    (destructuring-bind (x0 y0 x1 y1) (%viewport-corners-of host object record)
      (flet ((place (from to part) (+ from (* (- to from) (float part 1.0d0)))))
        (let ((places (loop for (left bottom right top) in parts
                            collect (list (place x0 x1 left) (place y0 y1 bottom) (place x0 x1 right) (place y0 y1 top)))))
          (setf (gethash name (%cador-viewport-configurations host)) (loop for place in places for id from 2 collect (cons id place)))
          (destructuring-bind (left bottom right top) (first places)
            (%set-table-record-group host :vport name 10 (list left bottom))
            (%set-table-record-group host :vport name 11 (list right top)))
          (when (%active-viewport-p object) (%vports-restore host name)))))
    nil))

;;; --- A view -------------------------------------------------------------------------------------------------------------

;;; What a view says for the sheets has no group in its record: it is kept for the session.

(defun %view-note (host record name)
  (gethash (format nil "VIEW:~A:~A" (string-upcase record) name) (cador-live-collection-ids host)))
(defun (setf %view-note) (value host record name)
  (setf (gethash (format nil "VIEW:~A:~A" (string-upcase record) name) (cador-live-collection-ids host)) value))

(define-table-property "CategoryName" "AutoCAD.View"
  :get (%al-string (or (%view-note host record name) "")) :put (setf (%view-note host record name) (%string-value value name)))
(define-table-property "LayerState" "AutoCAD.View"
  :get (%al-string (or (%view-note host record name) "")) :put (setf (%view-note host record name) (%string-value value name)))
(define-table-property "HasVpAssociation" "AutoCAD.View"
  :get (%view-note host record name) :put (setf (%view-note host record name) value))
(define-table-property "LayoutId" "AutoCAD.View"
  :get (or (%view-note host record name) 0) :put (setf (%view-note host record name) (%integer-value value name)))

;;; --- The methods ----------------------------------------------------------------------------------------------------------

(defparameter *record-methods*
  (multiple-value-bind (get-grid set-grid) (%viewport-spacing 15 "GRIDUNIT")
    (multiple-value-bind (get-snap set-snap) (%viewport-spacing 14 "SNAPUNIT")
      `((:style ("GetFont" . %textstyle-get-font) ("SetFont" . %textstyle-set-font))
        (:dimstyle ("CopyFrom" . %dimstyle-copy-from))
        (:vport ("GetGridSpacing" . ,get-grid) ("SetGridSpacing" . ,set-grid) ("GetSnapSpacing" . ,get-snap)
                ("SetSnapSpacing" . ,set-snap) ("SetView" . %viewport-set-view) ("Split" . %viewport-split)))))
  "Table -> (METHOD . FUNCTION (HOST OBJECT ARGS)) of its records.")

(defun %record-method (object name)
  (cdr (assoc name (cdr (assoc (%object-table-kind object) *record-methods*)) :test #'string-equal)))
