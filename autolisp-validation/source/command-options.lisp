(in-package #:clautolisp.alv)

;; Only choices offered at the first prompt. In particular _LINE Close,
;; _CIRCLE Diameter, _UNDO All and _OFFSET Source belong to later prompts.
;; See probe-results/optkw/fr_FR/*-paired.sexp.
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

(defun text-initial-option-p (analysis token)
  (when (stringp token)
    (let ((choices (cdr (assoc "_TEXT" *initial-option-choices* :test #'equal))))
      (or (and (uiop:string-prefix-p "_" token)
               (member (string-upcase (subseq token 1)) choices :test #'equal))
          (and (eq (command-target analysis) :bricscad-v27)
               (prompt-choice (analysis-dialect analysis) "fr_FR" "_TEXT" "_TEXT"
                              token choices t))))))

(defun option-command (token translated)
  (let ((name (string-left-trim ".'" (or translated token))))
    (when (uiop:string-prefix-p "_" name)
      (concatenate 'string "_" (string-upcase (string-left-trim "." (subseq name 1)))))))

(defun check-option-token (analysis driver command locale arg token choices dictionary first-p)
  (let ((dialect (analysis-dialect analysis)))
    (multiple-value-bind (choice source) (prompt-choice dialect locale command dictionary token choices first-p)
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
                             :evidence (list (if (eq source :paired) *first-prompt-file*
                                                 "cador/data/option-keywords.sexp")
                                             locale (string-downcase source))
                             :assumptions (list "standard command" "option prompt"))
                       (migration-location span span)))))))
      choice)))

(defun option-number-p (x)
  (typep x '(or clautolisp.autolisp-reader:integer-object
                clautolisp.autolisp-reader:real-object)))

(defun coordinate-text-p (text)
  ;; Restrict string coordinates to the fixed decimal syntax in the probes.
  (let ((parts (uiop:split-string text :separator ",")))
    (and (<= 2 (length parts) 3)
         (every (lambda (s)
                  (let ((start (if (and (plusp (length s)) (find (char s 0) "+-")) 1 0)))
                    (and (some #'digit-char-p s) (<= (count #\. s) 1)
                         (loop for i from start below (length s)
                               always (or (digit-char-p (char s i)) (char= #\. (char s i)))))))
                parts))))

(defun option-argument (arg value)
  (let* ((x (if (name-of arg) value arg))
         (data (if (typep x 'clautolisp.autolisp-reader:quote-object)
                   (clautolisp.autolisp-reader:quote-object-object x) x)))
    (cond ((string-literal x))
          ((option-number-p x) :number)
          ((and (proper-form-p data) (or (not (eq x data)) (name-of arg))
                (<= 2 (length (form-items data)) 3)
                (every #'option-number-p (form-items data))) :point))))

(defparameter *selection-commands*
  '("_SELECT" "_ERASE" "_MOVE" "_COPY" "_ROTATE" "_SCALE" "_CHPROP" "_MIRROR" "_EXPLODE"))

(defun check-command-options (analysis driver command locale args values)
  ;; Consume a known prompt at a time. Never search ahead for a plausible
  ;; keyword after an unknown argument, interactive selection or branch.
  (let ((start args)
        (initial (cdr (assoc command *initial-option-choices* :test #'equal)))
        (words (loop for arg in args for tail = values then (rest tail)
                     collect (option-argument arg (first tail)))))
    (labels ((take ()
               (pop args)
               (pop words))
             (point-p ()
               (or (eq (first words) :point)
                   (and (stringp (first words)) (coordinate-text-p (first words)))))
             (data-p ()
               (and (stringp (first words)) (plusp (length (first words)))))
             (keyword-at (choices &optional (dictionary command) abbreviations)
               (let ((first-p (eq start args)) (arg (first args)) (token (take)))
                 (when (stringp token)
                   (if (uiop:string-prefix-p "_" token)
                       (let ((key (string-upcase (subseq token 1))))
                         (or (find key choices :test #'equal)
                             (cdr (assoc key abbreviations :test #'equal))))
                       (check-option-token analysis driver command locale arg token choices dictionary first-p)))))
             (layers ()
               (loop while words
                     for option = (keyword-at initial command
                                              '(("M" . "MAKE") ("S" . "SET") ("N" . "NEW")
                                                ("R" . "RENAME") ("C" . "COLOR")))
                     do (cond
                          ((equal option "COLOR")
                           (cond ((or (eq (first words) :number)
                                      (and (data-p) (every #'digit-char-p (first words)))) (take))
                                 ((not (keyword-at '("RED" "YELLOW" "GREEN" "CYAN" "BLUE"
                                                     "MAGENTA" "WHITE"))) (return))))
                          ((equal option "RENAME") (unless (data-p) (return)) (take))
                          ((not (member option '("MAKE" "SET" "NEW" "ON" "OFF" "FREEZE"
                                                 "THAW" "LOCK" "UNLOCK") :test #'equal)) (return)))
                        ;; One layer name or pattern, even if it spells a keyword.
                        (unless (data-p) (return))
                        (take)))
             (vertices ()
               (loop with count = 0 while words
                     do (cond ((point-p) (take) (incf count))
                              ((zerop count) (keyword-at initial) (return))
                              (t
                               (let* ((pline (equal command "_PLINE"))
                                      (choices (append '("UNDO") (when (>= count 2) '("CLOSE"))
                                                       (when pline '("ARC" "HALFWIDTH" "WIDTH" "LENGTH"))))
                                      (choice (keyword-at choices command '(("A" . "ARC")))))
                                 (when (and pline (equal choice "ARC"))
                                   (keyword-at (append '("ANGLE" "CENTER" "DIRECTION" "LINE"
                                                         "RADIUS" "UNDO" "WIDTH" "HALFWIDTH")
                                                       (when (>= count 2) '("CLOSE")))))
                                 (return))))))
             (selection ()
               (let ((choice (keyword-at '("ALL" "LAST" "PREVIOUS" "WINDOW" "CROSSING"
                                           "BOX" "FENCE" "WPOLYGON" "CPOLYGON" "GROUP" "ADD"
                                           "REMOVE" "UNDO" "SINGLE" "MULTIPLE" "AUTO")
                                         "_SELECT" '(("L" . "LAST") ("P" . "PREVIOUS")))))
                 (when (and (member choice '("ALL" "LAST" "PREVIOUS") :test #'equal)
                            (equal (take) ""))
                   (cond
                     ((equal command "_CHPROP")
                      (keyword-at '("COLOR" "LAYER" "LTYPE" "LTSCALE" "LWEIGHT"
                                    "THICKNESS" "TRANSPARENCY" "MATERIAL" "ANNOTATIVE")))
                     ((and (member command '("_ROTATE" "_SCALE") :test #'equal) (point-p))
                      (take) (keyword-at '("COPY" "REFERENCE")))
                     ((equal command "_COPY") (keyword-at '("DISPLACEMENT" "MODE"))))))))
      (cond ((null args) nil)
            ((member command *selection-commands* :test #'equal) (selection))
            ((equal command "_-LAYER") (layers))
            ((member command '("_LINE" "_PLINE") :test #'equal) (vertices))
            ((and (equal command "_CIRCLE") (point-p)) (take) (keyword-at '("DIAMETER")))
            ((equal command "_OFFSET")
             (when (equal "LAYER" (keyword-at initial command '(("L" . "LAYER"))))
               (keyword-at '("CURRENT" "SOURCE"))))
            ((equal command "_UNDO")
             (when (equal "CONTROL" (keyword-at initial command '(("C" . "CONTROL"))))
               (keyword-at '("ALL" "NONE" "ONE" "COMBINE" "LAYER"))))
            ((equal command "_TEXT")
             (when (equal "JUSTIFY" (keyword-at initial command '(("J" . "JUSTIFY"))))
               (keyword-at '("LEFT" "CENTER" "RIGHT" "ALIGN" "MIDDLE" "FIT" "TL" "TC" "TR"
                             "ML" "MC" "MR" "BL" "BC" "BR"))))
            (t (keyword-at initial))))))
