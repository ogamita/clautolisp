(in-package #:clautolisp.cador)

;;;; dictionary-variables.lisp -- the system variables that a drawing keeps in its
;;;; dictionary AcDbVariableDictionary, as the header of a DXF file has no place for them.
;;;; See deferred-dxf-variable-dictionary-sysvars.
;;;;
;;;; Measured in AutoCAD 2022 (accoreconsole, 2026-12-22): each variable that is saved in
;;;; the drawing was changed, and the DXF file read. A DICTIONARYVAR has the value as text:
;;;; an integer in decimal, a real with six decimals, a point as "1.000000;2.000000". Only
;;;; the variables that were set once are there. BricsCAD V26 has the same objects.

(defparameter *dictionary-variables*
  '("ANNOALLVISIBLE" "ANNOMONITOR" "ANNOTATIVEDWG" "CANNOSCALE" "CENTERCROSSGAP"
    "CENTERCROSSSIZE" "CENTEREXE" "CENTERLAYER" "CENTERLTSCALE" "CENTERLTYPE"
    "CENTERLTYPEFILE" "CENTERMARKEXE" "CETRANSPARENCY" "CMLEADERSTYLE" "COMPAREFRONT"
    "COMPAREHATCH" "COMPARERCMARGIN" "COMPARERCSHAPE" "COMPARESHOW1" "COMPARESHOW2"
    "COMPARESHOWCOMMON" "COMPARESHOWCONTEXT" "COMPARESHOWRC" "COMPARETEXT"
    "COMPARETOLERANCE" "CTABLESTYLE" "CVIEWDETAILSTYLE" "CVIEWSECTIONSTYLE" "DIMASSOC"
    "DIMLAYER" "DRAWORDERCTL" "DXEVAL" "EXPORTMODELSPACE" "EXPORTPAGESETUP"
    "EXPORTPAPERSPACE" "FIELDEVAL" "GEOMARKERVISIBILITY" "GEOMARKPOSITIONSIZE" "HIDETEXT"
    "HPBACKGROUNDCOLOR" "HPCOLOR" "HPLAYER" "HPORIGIN" "HPTRANSPARENCY" "LAYEREVAL"
    "LAYERNOTIFY" "LIGHTINGUNITS" "MESHTYPE" "MIRRHATCH" "MLEADERSCALE" "MSLTSCALE"
    "MSOLESCALE" "OLEFRAME" "POINTCLOUDCLIPFRAME" "POINTCLOUDLIGHTING"
    "POINTCLOUDLIGHTSOURCE" "POINTCLOUDLOD" "POINTCLOUDPOINTSIZE" "POINTCLOUDSHADING"
    "POINTCLOUDVISRETAIN" "PREVIEWTYPE" "RENDERLEVEL" "RENDERLIGHTCALC" "RENDERTARGET"
    "RENDERTIME" "SECTIONOFFSETINC" "SECTIONTHICKNESSINC" "TEXTJUSTIFY" "TEXTLAYER"
    "UPDATETHUMBNAIL" "VIEWUPDATEAUTO" "VSACURVATUREHIGH" "VSACURVATURELOW"
    "VSACURVATURETYPE" "VSADRAFTANGLEHIGH" "VSAZEBRADIRECTION" "VSAZEBRASIZE"
    "VSAZEBRATYPE" "XREFLAYER" "XREFOVERRIDE")
  "The system variables that AutoCAD 2022 keeps in AcDbVariableDictionary.")

(defparameter *dictionary-variable-names*
  '(("CTABLESTYLE" . "ACAD_TABLESTYLE") ("CMLEADERSTYLE" . "ACAD_MLEADERSTYLE"))
  "Variables whose text is in capitals in the file: the dictionary where the name is as
GETVAR gives it.")

(defun %transparency-group (percent)
  "The group 440 of a transparency of PERCENT: its opacity in 255ths, after a 2."
  (logior #x2000000 (floor (* 255 (- 100 percent)) 100)))

(defun %transparency->text (value)
  "The text of CETRANSPARENCY: by layer 0, by block, or the opacity of 255 after a 2, as in
the group 440. Measured: -2 16777216, 0 33554687, 20 33554636, 45 33554572, 90 33554457."
  (princ-to-string (case value
                     (-1 0)
                     (-2 #x1000000)
                     (t (%transparency-group value)))))

(defun %text->transparency (number)
  (case (ash number -24)
    (0 -1)
    (1 -2)
    (t (round (* 100 (- 255 (logand number 255))) 255))))

(defun %dictionary-variable-text (name value)
  "VALUE of the variable NAME as a DICTIONARYVAR has it, or NIL."
  (flet ((real-text (number) (format nil "~,6F" (coerce number 'double-float))))
    (cond ((and (string-equal name "CETRANSPARENCY") (integerp value))
           (%transparency->text value))
          ((integerp value) (princ-to-string value))
          ((realp value) (real-text value))
          ((stringp value) value)
          ((and (consp value) (every #'realp value))
           (format nil "~{~A~^;~}" (mapcar #'real-text value))))))

(defun %split-at-semicolons (text)
  (loop with start = 0
        for end = (position #\; text :start start)
        collect (subseq text start end)
        while end do (setf start (1+ end))))

(defun %parse-real-text (text)
  "The number that TEXT, of a file, is; NIL when it is none."
  (let ((value (and (plusp (length text))
                    (every (lambda (char) (find char "0123456789.+-eE")) text)
                    (some #'digit-char-p text)
                    (ignore-errors
                     (let ((*read-eval* nil) (*read-default-float-format* 'double-float))
                       (read-from-string text))))))
    (and (realp value) (coerce value 'double-float))))

(defun %dictionary-variable-value (name text like)
  "What TEXT says of the variable NAME, of the type of LIKE, its value in a new drawing;
NIL when it is not of that type."
  (cond ((integerp like)
         (let ((number (ignore-errors (parse-integer text))))
           (if (and number (string-equal name "CETRANSPARENCY"))
               (%text->transparency number)
               number)))
        ((realp like) (%parse-real-text text))
        ((consp like)
         (let ((numbers (mapcar #'%parse-real-text (%split-at-semicolons text))))
           (and (every #'identity numbers) numbers)))
        ((stringp like) text)))

(defun %variable-dictionary (drawing)
  "The handle of AcDbVariableDictionary in DRAWING, or NIL."
  (let ((root (clautolisp.drawing:drawing-root-dictionary-handle drawing)))
    (and root (clautolisp.drawing:dictionary-member-handle
               drawing root "AcDbVariableDictionary"))))

(defun %dictionary-variable-entity (drawing name)
  (let* ((dictionary (%variable-dictionary drawing))
         (handle (and dictionary (clautolisp.drawing:dictionary-member-handle
                                  drawing dictionary name))))
    (and handle (clautolisp.drawing:find-entity drawing handle))))

(defun %name-in-dictionary (drawing name text)
  "TEXT as the dictionary of the styles of the variable NAME spells it."
  (let* ((key (cdr (assoc name *dictionary-variable-names* :test #'string-equal)))
         (root (and key (clautolisp.drawing:drawing-root-dictionary-handle drawing)))
         (styles (and root (clautolisp.drawing:dictionary-member-handle drawing root key))))
    (or (and styles
             (car (assoc text (clautolisp.drawing:dictionary-object-entries drawing styles)
                         :test #'string-equal)))
        text)))

(defun %load-dictionary-variables (host drawing)
  "Give the variables of DRAWING, the active one of HOST, the values of its dictionary."
  (when (%variable-dictionary drawing)
    (dolist (name *dictionary-variables*)
      (let* ((entity (%dictionary-variable-entity drawing name))
             (text (and entity (cdr (assoc 1 (clautolisp.drawing:entity-handle-data entity)))))
             (cell (gethash name (cador-sysvars host)))
             (value (and cell (stringp text)
                         ;; the header has these two as well
                         (not (member name '("DIMASSOC" "HIDETEXT") :test #'string-equal))
                         (%dictionary-variable-value name text (sysvar-cell-value cell)))))
        (when value
          (setf (sysvar-cell-value cell)
                (if (stringp value) (%name-in-dictionary drawing name value) value)))))))

(defun %default-sysvar-values (host)
  "Name -> cell, the system variables of a new drawing."
  (let ((active (cador-active-drawing host))
        (new (clautolisp.drawing:make-drawing)))
    (unwind-protect
         (progn (setf (cador-active-drawing host) new)
                (populate-default-sysvars host)
                (cador-sysvars host))
      (setf (cador-active-drawing host) active))))

(defun %store-dictionary-variables (host drawing)
  "Write the variables of DRAWING, the active one of HOST, in its dictionary: those that are
there, and those that have not the value of a new drawing."
  (let ((defaults (%default-sysvar-values host))
        (clautolisp.drawing:*drawing-modification-hook* nil))
    (dolist (name *dictionary-variables*)
      (let* ((cell (gethash name (cador-sysvars host)))
             (default (gethash name defaults))
             (entity (%dictionary-variable-entity drawing name))
             (text (and cell (%dictionary-variable-text name (sysvar-cell-value cell)))))
        (cond ((null text))
              (entity
               (let ((pair (assoc 1 (clautolisp.drawing:entity-handle-data entity))))
                 (unless (and pair (equalp (cdr pair) text))
                   (setf (clautolisp.drawing:entity-handle-data entity)
                         (append (remove pair (clautolisp.drawing:entity-handle-data entity)
                                         :test #'eq)
                                 (list (cons 1 text)))))))
              ((and default (not (equalp (sysvar-cell-value default)
                                         (sysvar-cell-value cell))))
               (%add-dictionary-variable drawing name text)))))))

(defun %add-dictionary-variable (drawing name text)
  (flet ((add (dictionary key data)
           (let ((entity (clautolisp.drawing:add-entity drawing (list (first data)))))
             ;; filed first: that gives it its owner
             (clautolisp.drawing:dictionary-add-entry
              drawing dictionary key (clautolisp.drawing:entity-handle-id entity))
             (setf (clautolisp.drawing:entity-handle-data entity)
                   (append (clautolisp.drawing:entity-handle-data entity) (rest data)))
             (clautolisp.drawing:entity-handle-id entity))))
    (add (or (%variable-dictionary drawing)
             (add (clautolisp.drawing:drawing-root-dictionary-handle drawing)
                  "AcDbVariableDictionary"
                  (list (cons 0 "DICTIONARY") (cons 100 "AcDbDictionary") (cons 281 1))))
         name
         (list (cons 0 "DICTIONARYVAR") (cons 100 "DictionaryVariables") (cons 280 0)
               (cons 1 text)))))
