(in-package #:clautolisp.alv)

;; Only choices offered at the first prompt. In particular _LINE Close,
;; _CIRCLE Diameter, _UNDO All and _OFFSET Source belong to later prompts.
;; See probes/optkw via probe-results/optkw/fr_FR/*-paired.sexp.
(defparameter *initial-option-choices*
  '(("_ZOOM" "ALL" "CENTER" "DYNAMIC" "EXTENTS" "PREVIOUS" "SCALE" "WINDOW" "OBJECT"
     "IN" "OUT" "LEFT" "RIGHT" "ENTITY")
    ("_-LAYER" "MAKE" "SET" "NEW" "RENAME" "ON" "OFF" "COLOR" "LTYPE" "LINETYPE"
     "LWEIGHT" "LINEWEIGHT" "TRANSPARENCY" "MATERIAL" "PLOT" "FREEZE" "THAW" "LOCK"
     "UNLOCK" "STATE" "DESCRIPTION" "RECONCILE" "XREF")
    ("_-LINETYPE" "CREATE" "LOAD" "SET")
    ("_-VIEW" "DELETE" "ORTHOGRAPHIC" "RESTORE" "SAVE" "WINDOW")
    ("_-DIMSTYLE" "ANNOTATIVE" "APPLY" "SAVE" "STATUS" "VARIABLES" "RESTORE")
    ("_-VPORTS" "SAVE" "RESTORE" "DELETE" "JOIN" "SINGLE" "TOGGLE")
    ("_-PURGE" "ALL" "BLOCKS" "GROUPS" "LAYERS" "LTYPES" "LINETYPES" "DIMSTYLES"
     "REGAPPS" "MATERIALS" "SHAPES" "TEXTSTYLES" "TABLESTYLES" "VISUALSTYLES")
    ("_-COLOR" "RED" "YELLOW" "GREEN" "CYAN" "BLUE" "MAGENTA" "WHITE" "BYLAYER" "BYBLOCK")
    ("_-OSNAP" "NEAREST" "ENDPOINT" "MIDPOINT" "CENTER" "PERPENDICULAR" "TANGENT"
     "QUADRANT" "EXTENSION" "PARALLEL" "INTERSECTION" "APPARENT" "ON" "OFF")
    ("_ARC" "CENTER")
    ("_AREA" "OBJECT" "ADD" "SUBTRACT")
    ("_BOX" "CENTER")
    ("_CHAMFER" "UNDO" "POLYLINE" "DISTANCE" "ANGLE" "TRIM" "METHOD" "MULTIPLE")
    ("_CIRCLE" "2P" "3P" "TTR" "TTT")
    ("_ELLIPSE" "ARC" "CENTER")
    ("_FILLET" "UNDO" "POLYLINE" "RADIUS" "TRIM" "MULTIPLE")
    ("_FILL" "ON" "OFF")
    ("_GRID" "ON" "OFF" "SNAP" "MAJOR" "ADAPTIVE" "LIMITS" "FOLLOW" "ASPECT")
    ("_LAYOUT" "COPY" "DELETE" "NEW" "RENAME" "SAVE" "SET" "TEMPLATE" "NEXT" "PREVIOUS")
    ("_LENGTHEN" "DYNAMIC" "INCREMENT" "PERCENT" "TOTAL" "DELTA")
    ("_LIMITS" "ON" "OFF")
    ("_LINE" "FOLLOW")
    ("_MLINE" "JUSTIFICATION" "SCALE" "STYLE" "FOLLOW")
    ("_OFFSET" "THROUGH" "ERASE" "LAYER")
    ("_ORTHO" "ON" "OFF")
    ("_PEDIT" "MULTIPLE")
    ("_PLINE" "FOLLOW")
    ("_RECTANG" "CHAMFER" "FILLET" "ROTATED" "SQUARE" "ELEVATION" "THICKNESS" "WIDTH")
    ("_REVCLOUD" "ENTITY" "RECTANGULAR" "POLYGONAL" "FREEHAND" "STYLE")
    ("_SNAP" "ON" "OFF" "ROTATE" "STYLE" "ASPECT" "TYPE")
    ("_SPLINE" "ENTITY" "OBJECT" "METHOD")
    ("_TEXT" "JUSTIFY" "STYLE")
    ("_UCS" "FACE" "NAMED" "ENTITY" "OBJECT" "PREVIOUS" "VIEW" "MOVE" "WORLD" "ORIGIN")
    ("_UNDO" "MARK" "BACK" "BEGIN" "END" "CONTROL" "AUTO")
    ("_WEDGE" "CENTER")
    ("_WIPEOUT" "POLYLINE" "FRAMES")
    ("_XLINE" "HORIZONTAL" "VERTICAL" "HOR" "VER" "ANGLE" "ANG" "BISECT" "PARALLEL" "OFFSET")))

(defun option-command (token translated)
  (let ((name (string-left-trim ".'" (or translated token))))
    (when (uiop:string-prefix-p "_" name)
      (concatenate 'string "_" (string-upcase (string-left-trim "." (subseq name 1)))))))

(defun check-option-token (analysis driver command locale arg token choices)
  (let ((dialect (analysis-dialect analysis)))
    (multiple-value-bind (choice source) (resolve-option dialect locale command token choices)
      (cond ((eq source :ambiguous)
             (coverage-gap analysis "Ambiguous localized option at command prompt"))
            (choice
             (let* ((span (object-span arg))
                    (replacement (concatenate 'string "_" choice)))
               (add-finding
                analysis "ALV-CMD-002"
                (format nil "Use international option ~S instead of ~S for ~A" replacement token command)
                :severity :warning :span span
                :suggestions
                (list (append
                       (list :id "INTERNATIONAL-OPTION" :driver driver :command command
                             :expression (format nil "~S" replacement)
                             :target (string-downcase (clautolisp.autolisp-reader:autolisp-dialect-name dialect))
                             :evidence (list "cador/data/option-keywords.sexp" locale (string-downcase source))
                             :assumptions (list "standard command" "option prompt"))
                       (migration-location span span)))))))
      choice)))

(defun check-command-options (analysis driver command locale args values)
  (let ((choices (cdr (assoc command *initial-option-choices* :test #'equal)))
        (arg (first args)))
    (when (and choices arg)
      (check-option-token analysis driver command locale arg
                          (or (string-literal arg)
                              (and (name-of arg) (string-literal (first values))))
                          choices))))
