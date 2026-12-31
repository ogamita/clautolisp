;;;; dimension-properties.lisp -- the ActiveX properties of the dimensions and the leaders
;;;; (activex-emulation-2, slice 6).
;;;; Measured in AutoCAD 2022, BricsCAD V25.2 and V27.1: probes/sunset/probe-activex-step2j.lsp,
;;;; -step2k.lsp and -step2l.lsp.
;;;;
;;;; A dimension has the variables of its style, but those set in the entity: they are in its
;;;; extended data, "ACAD" (1000 . "DSTYLE") (1002 . "{") (1070 . CODE) VALUE ... (1002 . "}").

(in-package #:clautolisp.cador)

;;; --- The variables --------------------------------------------------------------------

(defparameter *dimension-variables*
  '(("DIMPOST" 3 1000) ("DIMAPOST" 4 1000) ("DIMSCALE" 40 1040) ("DIMASZ" 41 1040)
    ("DIMEXO" 42 1040) ("DIMDLI" 43 1040) ("DIMEXE" 44 1040) ("DIMRND" 45 1040)
    ("DIMDLE" 46 1040) ("DIMTP" 47 1040) ("DIMTM" 48 1040) ("DIMFXL" 49 1040)
    ("DIMJOGANG" 50 1040) ("DIMTFILL" 69 1070) ("DIMTFILLCLR" 70 1070) ("DIMTOL" 71 1070)
    ("DIMLIM" 72 1070) ("DIMTIH" 73 1070) ("DIMTOH" 74 1070) ("DIMSE1" 75 1070)
    ("DIMSE2" 76 1070) ("DIMTAD" 77 1070) ("DIMZIN" 78 1070) ("DIMAZIN" 79 1070)
    ("DIMARCSYM" 90 1070) ("DIMTXT" 140 1040) ("DIMCEN" 141 1040) ("DIMTSZ" 142 1040)
    ("DIMALTF" 143 1040) ("DIMLFAC" 144 1040) ("DIMTVP" 145 1040) ("DIMTFAC" 146 1040)
    ("DIMGAP" 147 1040) ("DIMALTRND" 148 1040) ("DIMALT" 170 1070) ("DIMALTD" 171 1070)
    ("DIMTOFL" 172 1070) ("DIMSAH" 173 1070) ("DIMTIX" 174 1070) ("DIMSOXD" 175 1070)
    ("DIMCLRD" 176 1070) ("DIMCLRE" 177 1070) ("DIMCLRT" 178 1070) ("DIMADEC" 179 1070)
    ("DIMDEC" 271 1070) ("DIMTDEC" 272 1070) ("DIMALTU" 273 1070) ("DIMALTTD" 274 1070)
    ("DIMAUNIT" 275 1070) ("DIMFRAC" 276 1070) ("DIMLUNIT" 277 1070) ("DIMDSEP" 278 1070)
    ("DIMTMOVE" 279 1070) ("DIMJUST" 280 1070) ("DIMSD1" 281 1070) ("DIMSD2" 282 1070)
    ("DIMTOLJ" 283 1070) ("DIMTZIN" 284 1070) ("DIMALTZ" 285 1070) ("DIMALTTZ" 286 1070)
    ("DIMUPT" 288 1070) ("DIMATFIT" 289 1070) ("DIMFXLON" 290 1070) ("DIMTXTDIRECTION" 294 1070) ("DIMALTMZF" 295 1040)
    ("DIMALTMZS" 296 1000) ("DIMMZF" 297 1040) ("DIMMZS" 298 1000) ("DIMTXSTY" 340 1005)
    ("DIMLDRBLK" 341 1005) ("DIMBLK" 342 1005) ("DIMBLK1" 343 1005) ("DIMBLK2" 344 1005)
    ("DIMLTYPE" 345 1005) ("DIMLTEX1" 346 1005) ("DIMLTEX2" 347 1005) ("DIMLWD" 371 1070)
    ("DIMLWE" 372 1070))
  "(VARIABLE GROUP XDATA-GROUP): the group of a style, and the one of its value in the
extended data of an entity.")

(defun %dimension-overrides (data)
  "The (CODE . (XDATA-GROUP . VALUE)) pairs of the variables set in the entity DATA."
  (let ((from (member '(1000 . "DSTYLE") (%application-xdata data "ACAD") :test #'equal)))
    (loop for ((nil . code) value) on (cddr from) by #'cddr
          while value collect (cons code value))))

(defun %put-dimension-overrides (host data overrides)
  "DATA with the OVERRIDES instead of those it has."
  (let* ((pairs (%application-xdata data "ACAD"))
         (from (member '(1000 . "DSTYLE") pairs :test #'equal))
         (tail (rest (member '(1002 . "}") from :test #'equal))))
    (%put-xdata host data "ACAD"
                (append (ldiff pairs from)
                        (and overrides
                             (append (list (cons 1000 "DSTYLE") (cons 1002 "{"))
                                     (loop for (code . value) in overrides
                                           append (list (cons 1070 code) value))
                                     (list (cons 1002 "}"))))
                        tail))))

(defun %put-dimension-variables (host data &rest names-and-values)
  "DATA with these variables set, one after the other: a new one is put before the others."
  (let ((overrides (%dimension-overrides data)))
    (loop for (name value) on names-and-values by #'cddr
          do (destructuring-bind (code group) (rest (assoc name *dimension-variables* :test #'equal))
               (let ((old (assoc code overrides)) (new (cons code (cons group value))))
                 (setf overrides (if old
                                     (substitute new old overrides :test #'eq)
                                     (cons new overrides))))))
    (%put-dimension-overrides host data overrides)))

(defun %style-default (style name code)
  "The variable NAME of a STYLE that does not say: the metric one, or a new one."
  (cdr (or (assoc name '(("DIMMZF" . 100.0d0) ("DIMALTMZF" . 100.0d0) ("DIMMZS" . "") ("DIMALTMZS" . "")) :test #'equal)
           (and (string-equal style "ISO-25")
                (assoc name *metric-template-defaults* :test #'equal))
           (assoc name *imperial-template-defaults* :test #'equal)
           (assoc code (cdr (assoc :dimstyle *entmake-table-record-defaults*)))
           (assoc code (remove-if-not #'cdr (cdr (assoc :dimstyle *record-layouts*)))))))

(defvar *dimension-is-new* nil
  "Whether a command makes the dimension: what the system variables say, other than its style, is for new ones.")

(defun %dimension-value (host data name)
  "The dimension variable NAME of the entity DATA; the handle of a block, a text style or a
linetype set in it."
  (destructuring-bind (code group) (rest (assoc name *dimension-variables* :test #'equal))
    (declare (ignore group))
    (let ((override (assoc code (%dimension-overrides data)))
          (style (or (%com-string (%group data 3)) "Standard")))
      (cond (override (cddr override))
            ((and *dimension-is-new* (string-equal style (%current-dimstyle-name host))) (%sysvar-value host name nil))
            (t (let ((record (cador-find-table-record host :dimstyle style)))
                 (or (and record (%group (symbol-table-record-data record) code))
                     (%style-default style name code))))))))

(defun %overridden-p (data name)
  (assoc (second (assoc name *dimension-variables* :test #'equal)) (%dimension-overrides data)))

(defun %separator-character (value)
  "DIMDSEP, a character code or a string, as a character."
  (cond ((and (integerp value) (plusp value)) (code-char value))
        ((and (stringp value) (plusp (length value))) (char value 0))
        (t #\.)))

;;; --- Arrowheads ---------------------------------------------------------------------------

(defparameter *arrowheads*
  ;; the point is at the origin, the line comes from the left; the blocks are one unit long
  '(("" nil)
    ("_ClosedBlank" (:line -1 1/6 0 0 -1 -1/6 -1 1/6))
    ("_Closed" (:line -1 1/6 0 0 -1 -1/6 -1 1/6) (:line 0 0 -1 0))
    ("_Dot" (:disc 0 0 1/2) (:line -1/2 0 -1 0))
    ("_ArchTick" (:stroke -1/2 -1/2 1/2 1/2))
    ("_Oblique" (:line -1/2 -1/2 1/2 1/2))
    ("_Open" (:line -1 1/6 0 0 -1 -1/6) (:line 0 0 -1 0))
    ("_Origin" (:circle 0 0 1/2) (:line 0 0 -1 0))
    ("_Origin2" (:circle 0 0 1/2) (:circle 0 0 1/4) (:line -1/2 0 -1 0))
    ("_Open90" (:line -1/2 1/2 0 0 -1/2 -1/2) (:line 0 0 -1 0))
    ("_Open30" (:line -1 0.26794919d0 0 0 -1 -0.26794919d0) (:line 0 0 -1 0))
    ("_DotSmall" (:disc 0 0 1/16))
    ("_DotBlank" (:circle 0 0 1/2) (:line -1/2 0 -1 0))
    ("_Small" (:circle 0 0 1/4))
    ("_BoxBlank" (:line -1/2 -1/2 1/2 -1/2 1/2 1/2 -1/2 1/2 -1/2 -1/2) (:line -1/2 0 -1 0))
    ("_BoxFilled" (:solid -1/2 1/2 1/2 1/2 -1/2 -1/2 1/2 -1/2) (:line -1/2 0 -1 0))
    ("_DatumBlank" (:line 0 0.5773502d0 -1 0 0 -0.5773502d0 0 0.5773502d0))
    ("_DatumFilled" (:solid 0 0.5773502d0 -1 0 0 -0.5773502d0 0 -0.5773502d0))
    ("_Integral" (:arc 0.44488802d0 -0.09133463d0 0.45416667d0 1.78023584d0 2.93921529d0)
     (:arc -0.44488802d0 0.09133463d0 0.45416667d0 4.92182849d0 6.08080794d0))
    ("_None"))
  "The blocks of the arrowheads, in the order of AcDimArrowheadType, and what is in them.")

(defconstant +user-arrowhead+ 20)

(defparameter *flat-arrowheads*
  '("_ArchTick" "_Oblique" "_DotSmall" "_Small" "_Integral" "_None")
  "Those that take no place on the dimension line.")

(defun %arrowhead-entities (parts)
  "The groups of the entities PARTS, rows of *ARROWHEADS*, describe."
  (flet ((entity (type marker &rest groups)
           (append (list (cons 0 type) (cons 100 "AcDbEntity") (cons 8 "0") (cons 62 0)
                         (cons 100 marker))
                   groups))
         (at (x y) (list (%num x) (%num y) 0.0d0)))
    (loop for (what . numbers) in parts
          append
          (ecase what
            (:line (loop for (x0 y0 x1 y1) on numbers by #'cddr
                         while y1 collect (entity "LINE" "AcDbLine" (cons 10 (at x0 y0))
                                                  (cons 11 (at x1 y1)))))
            (:circle (destructuring-bind (x y radius) numbers
                       (list (entity "CIRCLE" "AcDbCircle" (cons 10 (at x y))
                                     (cons 40 (%num radius))))))
            (:arc (destructuring-bind (x y radius from to) numbers
                    (list (entity "ARC" "AcDbCircle" (cons 10 (at x y)) (cons 40 radius)
                                  (cons 100 "AcDbArc") (cons 50 from) (cons 51 to)))))
            (:solid (list (apply #'entity "SOLID" "AcDbTrace"
                                 (loop for code from 10 for (x y) on numbers by #'cddr
                                       collect (cons code (at x y))))))
            ;; a wide polyline: a stroke, or a ring that covers a disc
            ((:stroke :disc)
             (let* ((disc (eq what :disc))
                    (radius (if disc (%num (third numbers)) 0))
                    (width (if disc radius 0.15d0)) (bulge (if disc 1.0d0 0.0d0))
                    (points (if disc
                                (list (list (- (/ radius 2)) 0.0d0) (list (/ radius 2) 0.0d0))
                                (loop for (x y) on numbers by #'cddr
                                      collect (list (%num x) (%num y))))))
               (list (apply #'entity "LWPOLYLINE" "AcDbPolyline"
                            (list* (cons 90 2) (cons 70 (if disc 1 0)) (cons 43 width)
                                   (loop for point in points
                                         append (list (cons 10 point) (cons 40 width)
                                                      (cons 41 width) (cons 42 bulge))))))))))))

(defun %arrowhead-named (name)
  "The row of *ARROWHEADS* of NAME, which may be without its underscore."
  (and (string/= name "")
       (or (assoc name *arrowheads* :test #'string-equal)
           (assoc (concatenate 'string "_" name) *arrowheads* :test #'string-equal))))

(defun %block-handle (host name)
  (let ((record (cador-find-table-record host :block-record name)))
    (and record (symbol-table-record-id record))))

(defun %arrowhead-handle (host name)
  "The handle of the block of the arrowhead NAME, made when it is a standard one; \"0\" for
the filled one; NIL when there is no such block."
  (let ((row (%arrowhead-named name)))
    (cond ((or (string= name "") (string-equal name "_ClosedFilled")
               (string-equal name "ClosedFilled"))
           "0")
          ((null row) (%block-handle host name))
          (t (unless (cador-find-table-record host :block-record (first row))
               (%new-dimension-block host (first row))
               (dolist (data (%arrowhead-entities (rest row)))
                 (clautolisp.drawing:add-entity (cador-active-drawing host) data
                                                :block (first row))))
             (%block-handle host (first row))))))

(defun %record-name-of-handle (host table handle)
  "The name of the record HANDLE of TABLE, or NIL."
  (and (stringp handle)
       (loop for record being the hash-values of (cador-table host table)
             when (equalp handle (symbol-table-record-id record))
               return (symbol-table-record-name record))))

(defun %linetype-of-handle (host handle)
  "The name of the linetype HANDLE, or NIL; ByBlock and ByLayer in the products' letters, whatever the drawing has."
  (let ((name (%record-name-of-handle host :ltype handle)))
    (or (find name '("ByBlock" "ByLayer") :test #'equalp) name)))

(defun %arrowhead-of (host data variable)
  "The block of the arrowhead VARIABLE (DIMBLK1, DIMBLK2 or DIMLDRBLK) of DATA; \"\" for the
filled one."
  (let ((override (%overridden-p data variable)))
    (if override
        (or (%record-name-of-handle host :block-record (cddr override)) "")
        (let* ((variable (if (or (string= variable "DIMLDRBLK")
                                 (eql 1 (%dimension-value host data "DIMSAH")))
                             variable
                             "DIMBLK"))
               (value (%dimension-value host data variable)))
          (cond ((not (stringp value)) "")
                ((%record-name-of-handle host :block-record value))
                (t (or (first (%arrowhead-named value)) value)))))))

(defun %arrowhead (host variable)
  "The block of the arrowhead of what is drawn now: that of the entity, or the filled one."
  (if *dimension-data* (%arrowhead-of host *dimension-data* variable) ""))

(defun %arrowhead-length (host name)
  "The length of the dimension line the arrowhead NAME takes."
  (if (member name *flat-arrowheads* :test #'string-equal)
      0.0d0
      (%dimension-variable host "DIMASZ" 2.5d0)))

(defun %shown-block-name (name)
  "The name of an arrowhead the properties give: without the underscore of a standard one."
  (if (and (assoc name *arrowheads* :test #'string-equal) (plusp (length name)))
      (subseq name 1)
      name))

(defun %put-arrowheads (host data variable handle)
  "Set the arrowhead VARIABLE, and with it that the two are not the same."
  (let ((other (cdr (assoc variable '(("DIMBLK1" . "DIMBLK2") ("DIMBLK2" . "DIMBLK1"))
                           :test #'equal))))
    (cond ((null other) (%put-dimension-variables host data variable handle))
          ((%overridden-p data other)
           (%put-dimension-variables host data "DIMSAH" 1 variable handle))
          ((%bricscad-p)
           (%put-dimension-variables host data variable handle other "0" "DIMSAH" 1))
          (t (%put-dimension-variables host data other "0" "DIMSAH" 1 variable handle)))))

(defun %put-arrowhead-block (host data variable value name)
  (let ((handle (%arrowhead-handle host (%string-value value name))))
    (cond (handle
           (if (or (%bricscad-p) (string= variable "DIMLDRBLK"))
               (%put-arrowheads host data variable handle)
               (%put-dimension-variables host data "DIMSAH" 1 variable handle)))
          ((%bricscad-p) (%put-arrowheads host data variable "0"))
          (t (%refuse-value name value)))))

(defun %put-arrowhead-type (host data variable value name)
  (let ((type (%integer-value value name 0)))
    (when (>= type (length *arrowheads*))
      (if (%bricscad-p) (setf type 0) (%refuse-value name value)))
    (%put-arrowheads host data variable (%arrowhead-handle host (first (nth type *arrowheads*))))))

(defun %arrowhead-type (host data variable)
  (let ((block (%arrowhead-of host data variable)))
    (or (position block *arrowheads* :key #'first :test #'string-equal) +user-arrowhead+)))

;;; --- Drawing again ---------------------------------------------------------------------------

(defun %drawn-again (host data)
  "The dimension DATA, whose block shows it as it is now."
  (let ((block (%group data 2)) (data (funcall '%jog-on-line host data)))
    (or (and (stringp block) (cador-find-table-record host :block-record block)
             (null (%own-axes data))
             (let ((*dimension-data* data))
               (%redrawn-dimension host data (%dimension-class data))))
        data)))

(eval-when (:compile-toplevel :load-toplevel :execute)
  (defparameter *all-dimensions* '(:dimension :arc_dimension :large_radial_dimension)))

(defmacro define-dimension-property (name (&rest classes) &key get put again)
  "A property of the dimensions of CLASSES, all when there are none; AGAIN when it shows."
  `(define-entity-property ,name ,(or classes *all-dimensions*)
     :get ,get
     :put ,(if again
               `(let ((new ,put)) (and new (%drawn-again host new)))
               put)))

(eval-when (:compile-toplevel :load-toplevel :execute)
  (defparameter *linear* '("AcDbAlignedDimension" "AcDbRotatedDimension"))
  (defparameter *angular*
    '("AcDb2LineAngularDimension" "AcDb3PointAngularDimension" "AcDbArcDimension"))
  (defparameter *round* '("AcDbRadialDimension" "AcDbDiametricDimension"))
  (defparameter *two-arrows* (append *linear* *angular* '("AcDbDiametricDimension")))
  (defparameter *jogged* '("AcDbRadialDimensionLarge"))
  ;; those that measure a length, and not an angle
  (defparameter *lengths* (append *linear* *round* *jogged* '("AcDbOrdinateDimension" "AcDbArcDimension")))
  (defparameter *with-a-line* (append *linear* *angular* *round* *jogged*))
  (defparameter *with-leaders* '(:dimension :arc_dimension :large_radial_dimension :leader)))

;;; One variable, as it is: (PROPERTY VARIABLE CLASSES KIND . MORE). KIND, and what is refused:
;;; :REAL with the bounds of %REAL-VALUE, :INTEGER with its bounds, :FLAG, :COLOR, :WEIGHT.

(defun %put-variable (host data value name variable kind more)
  (flet ((put (new) (%put-dimension-variables host data variable new)))
    (ecase kind
      (:real (put (apply #'%real-value value name more)))
      (:integer (put (apply #'%integer-value value name more)))
      ;; an unknown value: nothing on AutoCAD
      (:choice (let ((choice (%integer-value value name)))
                 (cond ((<= (first more) choice (second more)) (put choice))
                       ((%bricscad-p) (%refuse-value name value)))))
      (:flag (put (if value 1 0)))
      (:fill (put (if value 2 0)))
      (:string (put (%string-value value name)))
      (:color (let ((color (%integer-value value name)))
                (cond ((<= 0 color 256) (put color))
                      ;; those beside the range, and all in a LEADER, are refused by AutoCAD, too
                      ((or (%bricscad-p) (member color '(-1 257)) (equalp "LEADER" (%com-string (%group data 0))))
                       (%refuse-value name value))
                      (t (put 0)))))
      (:weight (let ((weight (%integer-value value name)))
                 (if (member weight *line-weights*) (put weight) (%refuse-value name value)))))))

(defun %get-variable (host data variable kind)
  (let ((value (%dimension-value host data variable)))
    (case kind
      (:real (%num (or value 0)))
      ((:flag :fill) (not (member value '(0 nil))))
      (:string (%al-string (or (%com-string value) "")))
      (t (or value 0)))))

(macrolet
    ((variables (&rest rows)
       `(progn
          ,@(loop for (name variable classes kind . more) in rows
                  collect `(define-dimension-property ,name
                               ,(ecase classes
                                  ((nil) '()) (:linear *linear*) (:angular *angular*)
                                  (:two *two-arrows*) (:extended (append *linear* *angular*))
                                  (:measuring *with-a-line*)
                                  (:lengths *lengths*)
                                  (:angles (remove "AcDbArcDimension" *angular* :test #'equal))
                                  (:line-end (append *linear* '("AcDbArcDimension")))
                                  (:inside (append *linear* *angular*))
                                  (:fixed (append *linear* *angular* '("AcDbOrdinateDimension")))
                                  (:extending (append *linear* *angular* *jogged*))
                                  (:offset (append *linear* *angular* *jogged* '("AcDbOrdinateDimension")))
                                  (:every-one (append *lengths* *angular*))
                                  (:sub-units (append *linear* '("AcDbOrdinateDimension" "AcDbArcDimension"))))
                             :again t
                             :get (%get-variable host data ,variable ,kind)
                             :put (%put-variable host data value name ,variable ,kind
                                                 ',more))))))
  (variables
   ("AltRoundDistance" "DIMALTRND" :lengths :real :from 0)
   ("AltTolerancePrecision" "DIMALTTD" :lengths :integer 0 8)
   ("AltUnits" "DIMALT" :lengths :flag)
   ("AltUnitsFormat" "DIMALTU" :lengths :integer 1 8)
   ("AltUnitsPrecision" "DIMALTD" :lengths :integer 0 8)
   ("AltUnitsScale" "DIMALTF" :lengths :real)
   ("AngleFormat" "DIMAUNIT" :angles :integer 0 4)
   ("ArrowheadSize" "DIMASZ" nil :real :from 0)
   ("DimensionLineColor" "DIMCLRD" :measuring :color)
   ("DimensionLineExtend" "DIMDLE" :line-end :real :from 0)
   ("DimensionLineWeight" "DIMLWD" :measuring :weight)
   ("DimLine1Suppress" "DIMSD1" :two :flag)
   ("DimLine2Suppress" "DIMSD2" :two :flag)
   ("ExtensionLineColor" "DIMCLRE" :offset :color)
   ("ExtensionLineExtend" "DIMEXE" :extending :real :from 0)
   ("ExtensionLineOffset" "DIMEXO" :offset :real :from 0)
   ("ExtensionLineWeight" "DIMLWE" :offset :weight)
   ("ExtLine1Suppress" "DIMSE1" :extended :flag)
   ("ExtLine2Suppress" "DIMSE2" :extended :flag)
   ("DimLineInside" "DIMSOXD" :inside :flag)
   ("DimTxtDirection" "DIMTXTDIRECTION" :every-one :flag)
   ("SubUnitsFactor" "DIMMZF" :sub-units :real :from 0)
   ("AltSubUnitsFactor" "DIMALTMZF" :sub-units :real :from 0)
   ("SubUnitsSuffix" "DIMMZS" :sub-units :string)
   ("AltSubUnitsSuffix" "DIMALTMZS" :sub-units :string)
   ("ExtLineFixedLen" "DIMFXL" :extended :real :from 0)
   ("ExtLineFixedLenSuppress" "DIMFXLON" :fixed :flag)
   ("Fit" "DIMATFIT" :measuring :choice 0 3)
   ("ForceLineInside" "DIMTOFL" :measuring :flag)
   ("FractionFormat" "DIMFRAC" :lengths :integer 0 2)
   ("HorizontalTextPosition" "DIMJUST" :extended :integer 0 4)
   ("PrimaryUnitsPrecision" "DIMDEC" :lengths :integer 0 8)
   ("RoundDistance" "DIMRND" :lengths :real :from 0)
   ("TextColor" "DIMCLRT" nil :color)
   ("TextFill" "DIMTFILL" nil :fill)
   ("TextFillColor" "DIMTFILLCLR" nil :color)
   ("TextGap" "DIMGAP" nil :real)
   ("TextHeight" "DIMTXT" nil :real :above 0)
   ("TextInside" "DIMTIX" :measuring :flag)
   ("TextInsideAlign" "DIMTIH" :measuring :flag)
   ("TextMovement" "DIMTMOVE" nil :choice 0 2)
   ("TextOutsideAlign" "DIMTOH" :measuring :flag)
   ("TextPrecision" "DIMADEC" :angles :integer -1 8)
   ("ToleranceHeightScale" "DIMTFAC" nil :real :above 0)
   ("ToleranceJustification" "DIMTOLJ" nil :integer 0 2)
   ("ToleranceLowerLimit" "DIMTM" nil :real)
   ("TolerancePrecision" "DIMTDEC" nil :integer 0 8)
   ("ToleranceUpperLimit" "DIMTP" nil :real)
   ("UnitsFormat" "DIMLUNIT" :lengths :integer 1 6)
   ("VerticalTextPosition" "DIMTAD" nil :integer 0 4)))

(define-dimension-property "ScaleFactor" () :again t
  :get (%num (%dimension-value host data "DIMSCALE"))
  :put (let ((scale (%real-value value name :from 0)))
         (cond ((plusp scale) (%put-dimension-variables host data "DIMSCALE" scale))
               ((%bricscad-p) (%put-dimension-variables host data "DIMSCALE" 1.0d0)))))

(define-dimension-property "LinearScaleFactor" #.*lengths* :again t
  :get (%num (%dimension-value host data "DIMLFAC"))
  :put (let ((scale (%real-value value name)))
         (if (and (zerop scale) (not (%bricscad-p)))
             (%refuse-value name value)
             (%put-dimension-variables host data "DIMLFAC" scale))))

(define-dimension-property "DecimalSeparator" () :again t
  :get (%al-string (string (%separator-character (%dimension-value host data "DIMDSEP"))))
  :put (let ((text (%string-value value name)))
         (if (or (string= text "") (and (rest (coerce text 'list)) (not (%bricscad-p))))
             (%refuse-value name value)
             (%put-dimension-variables host data "DIMDSEP" (char-code (char text 0))))))

;;; The zeros that are not written: 4 leading, 8 trailing ones; the low bits, 0 to 3, the zero
;;; feet and inches: none written, both, the feet, the inches.

(defun %zero-suppressed-p (host data variable what primary)
  (let* ((bits (or (%dimension-value host data variable) 0)) (low (logand 3 bits)))
    (ecase what
      (:leading (logtest 4 bits))
      (:trailing (logtest 8 bits))
      (:feet (and (member low (if (and primary (%bricscad-p)) '(3) '(0 3))) t))
      (:inches (and (member low (if (and primary (%bricscad-p)) '(2) '(0 2))) t)))))

(defun %put-zero-suppression (host data variable what primary value)
  (let ((bits (or (%dimension-value host data variable) 0)))
    (flet ((other (what) (%zero-suppressed-p host data variable what primary))
           (low (feet inches) (if feet (if inches 0 3) (if inches 2 1))))
      (%put-dimension-variables
       host data variable
       (ecase what
         (:leading (if value (logior bits 4) (logandc2 bits 4)))
         (:trailing (if value (logior bits 8) (logandc2 bits 8)))
         ;; BricsCAD forgets the other bits
         ((:feet :inches)
          (logior (if (and primary (%bricscad-p)) 0 (logandc2 bits 3))
                  (if (eq what :feet) (low value (other :inches)) (low (other :feet) value)))))))))

(macrolet
    ((zeros (&rest rows)
       `(progn
          ,@(loop for (prefix variable) in rows
                  append (loop for (suffix what) in '(("SuppressLeadingZeros" :leading)
                                                      ("SuppressTrailingZeros" :trailing)
                                                      ("SuppressZeroFeet" :feet)
                                                      ("SuppressZeroInches" :inches))
                               for primary = (string= prefix "")
                               collect `(define-dimension-property
                                            ,(concatenate 'string prefix suffix)
                                            ;; an angle has no feet, and no alternate units
                                            ,(if (or (eql 0 (search "Alt" prefix)) (member what '(:feet :inches))) *lengths* '())
                                          :again t
                                          :get (%zero-suppressed-p host data ,variable ,what
                                                                   ,primary)
                                          :put (%put-zero-suppression host data ,variable ,what
                                                                      ,primary value)))))))
  (zeros ("" "DIMZIN") ("Alt" "DIMALTZ") ("Tolerance" "DIMTZIN") ("AltTolerance" "DIMALTTZ")))

;;; What is written before and after the measure: DIMPOST "before<>after", DIMAPOST with "[]".

(defun %text-around (host data variable mark)
  "(values BEFORE AFTER MARKED-P)."
  (let* ((text (or (%com-string (%dimension-value host data variable)) ""))
         (at (search mark text)))
    (if at
        (values (subseq text 0 at) (subseq text (+ at 2)) t)
        (values "" text nil))))

(defun %put-text-around (host data variable mark value name place)
  (multiple-value-bind (before after marked) (%text-around host data variable mark)
    (let ((text (%string-value value name)))
      (if (eq place :before) (setf before text marked t) (setf after text))
      (%put-dimension-variables
       host data variable
       (if (or (and (not marked) (string= before "")) (and (string= before "") (string= after "")))
           after
           (concatenate 'string before mark after))))))

(macrolet
    ((texts (&rest rows)
       `(progn
          ,@(loop for (name variable mark place) in rows
                  collect `(define-dimension-property ,name ,(if (eql 0 (search "Alt" name)) *lengths* '()) :again t
                             :get (%al-string (nth-value ,(if (eq place :before) 0 1)
                                                         (%text-around host data ,variable ,mark)))
                             :put (%put-text-around host data ,variable ,mark value name
                                                    ,place))))))
  (texts ("TextPrefix" "DIMPOST" "<>" :before) ("TextSuffix" "DIMPOST" "<>" :after)
         ("AltTextPrefix" "DIMAPOST" "[]" :before) ("AltTextSuffix" "DIMAPOST" "[]" :after)))

;;; ToleranceDisplay: DIMTOL, DIMLIM, and a negative DIMGAP for a frame around the text.

(define-dimension-property "ToleranceDisplay" () :again t
  :get (flet ((value (variable) (or (%dimension-value host data variable) 0)))
         (cond ((eql 1 (value "DIMLIM")) 3)
               ((eql 1 (value "DIMTOL"))
                (if (or (= (value "DIMTM") (value "DIMTP"))
                        (and (%bricscad-p) (zerop (value "DIMTM"))))
                    1 2))
               ((minusp (value "DIMGAP")) 4)
               (t 0)))
  :put (let* ((display (%integer-value value name 0 4))
              (gap (abs (%num (%dimension-value host data "DIMGAP"))))
              (gap (if (= display 4) (- gap) gap))
              (tolerance (if (<= 1 display 2) 1 0)) (limits (if (= display 3) 1 0))
              (plus (%num (%dimension-value host data "DIMTP")))
              (minus (%num (%dimension-value host data "DIMTM"))))
         (if (%bricscad-p)
             (apply #'%put-dimension-variables host data
                    `("DIMGAP" ,gap "DIMTOL" ,tolerance "DIMLIM" ,limits
                      ,@(and (= display 1) (list "DIMTM" 0.0d0))))
             (apply #'%put-dimension-variables host data
                    `("DIMTOL" ,tolerance "DIMLIM" ,limits
                      ,@(and (= display 1) (list "DIMTM" plus))
                      "DIMGAP" ,gap
                      ;; so that the two limits are not the same
                      ,@(and (= display 2) (= plus minus) (list "DIMTM" (+ plus 1d-9))))))))

;;; DIMCEN: the size of the mark at the centre, negative with lines, 0 for none.

(defun %center-size (host data) (%num (or (%dimension-value host data "DIMCEN") 0)))

(macrolet
    ((centers ()
       `(progn
          (define-dimension-property "CenterMarkSize" ,(append *round* *jogged*)
            :get (abs (%center-size host data))
            :put (let ((size (%real-value value name :from 0)))
                   (%put-dimension-variables
                    host data "DIMCEN" (if (minusp (%center-size host data)) (- size) size))))
          (define-dimension-property "CenterType" ,(append *round* *jogged*)
            :get (let ((size (%center-size host data)))
                   (cond ((plusp size) 0) ((minusp size) 1) (t 2)))
            :put (let ((type (%integer-value value name 0 2))
                       (size (if (%bricscad-p) (abs (%center-size host data)) 0.09d0)))
                   (%put-dimension-variables
                    host data "DIMCEN" (ecase type (0 size) (1 (- size)) (2 0.0d0)))))
          (define-dimension-property "LeaderLength" ,*round*
            :get (%automation-error "Automation Error. ~A can only be set" name)
            :put (%put-leader-length host data value name))
          (define-dimension-property "Arrowhead1Block" ,*two-arrows* :again t
            :get (%al-string (%shown-block-name (%arrowhead-of host data "DIMBLK1")))
            :put (%put-arrowhead-block host data "DIMBLK1" value name))
          (define-dimension-property "Arrowhead2Block" ,*two-arrows* :again t
            :get (%al-string (%shown-block-name (%arrowhead-of host data "DIMBLK2")))
            :put (%put-arrowhead-block host data "DIMBLK2" value name))
          (define-dimension-property "Arrowhead1Type" ,*two-arrows* :again t
            :get (%arrowhead-type host data "DIMBLK1")
            :put (%put-arrowhead-type host data "DIMBLK1" value name))
          (define-dimension-property "Arrowhead2Type" ,*two-arrows* :again t
            :get (%arrowhead-type host data "DIMBLK2")
            :put (%put-arrowhead-type host data "DIMBLK2" value name)))))
  (centers))

(defun %put-leader-length (host data value name)
  (let ((length (%real-value value name :above 0)))
    (if (%bricscad-p)
        (%put-group data 40 length)
        ;; the text goes to the end of the leader
        (let* ((chord (%3d (%group data 15))) (far (%3d (%group data 10)))
               (out (%vunit (%v- chord far))))
          (%drawn-again host
                        (%put-groups data 11 (%v+ chord (%v* length out))
                                     70 (logior 128 (%group data 70 0))))))))

(defun %put-only-arrowhead (host data handle)
  "The arrowhead of a radius: the second one."
  (if (%bricscad-p)
      (%put-dimension-variables host data "DIMLDRBLK" handle "DIMBLK2" handle "DIMBLK1" "0"
                                "DIMSAH" 1)
      (%put-dimension-variables host data "DIMSAH" 1 "DIMBLK2" handle)))

(define-dimension-property "ArrowheadType" ("AcDbRadialDimension" "AcDbRadialDimensionLarge")
  :again t
  :get (%arrowhead-type host data "DIMBLK2")
  :put (%put-only-arrowhead
        host data (%arrowhead-handle
                   host (first (nth (%integer-value value name 0 (1- (length *arrowheads*)))
                                    *arrowheads*)))))

(define-dimension-property "ArrowheadBlock" ("AcDbRadialDimension" "AcDbRadialDimensionLarge")
  :again t
  :get (%al-string (%shown-block-name (%arrowhead-of host data "DIMBLK2")))
  :put (%put-only-arrowhead host data (or (%arrowhead-handle host (%string-value value name))
                                          (%refuse-value name value))))

;;; A radius with a jog.

(macrolet
    ((points (&rest rows)
       `(progn
          ,@(loop for (name code) in rows
                  collect `(define-dimension-property ,name ,*jogged* :again t
                             :get (%point-variant (%group data ,code))
                             :put (%put-jogged-point data ,code (%point-value value name)))))))
  (points ("Center" 10) ("OverrideCenter" 13) ("JogLocation" 14) ("ChordPoint" 15)))

(defun %put-jogged-point (data code point)
  "DATA with the POINT of the group CODE. When the centre that is shown moves, AutoCAD puts the jog in the middle
between it and the circle (where a jog that is put goes, %JOG-PLACE says)."
  (if (and (eql code 13) (not (%bricscad-p)))
      (%put-groups data 13 point 14 (%v* 0.5d0 (%v+ point (%3d (%group data 15)))))
      (%put-group data code point)))

(define-dimension-property "JogAngle" ("AcDbRadialDimensionLarge") :again t
  :get (%num (or (%dimension-value host data "DIMJOGANG") (/ pi 4)))
  :put (let ((angle (%real-value value name)))
         (if (<= +smallest-jog-angle+ angle +largest-jog-angle+)
             (%put-dimension-variables host data "DIMJOGANG" angle)
             ;; AutoCAD says nothing
             (when (%bricscad-p) (%refuse-value name value)))))

;;; Text style and linetypes: the handle of a record.

(defun %dimension-text-style (host data)
  (let ((style (%dimension-value host data "DIMTXSTY")))
    (%al-string (cond ((%record-name-of-handle host :style style))
                      ((equal style "0") "")
                      (t (or (%com-string style) "Standard"))))))

(defun %put-dimension-text-style (host data value name)
  (let ((record (cador-find-table-record host :style (%string-value value name))))
    (cond (record (%put-dimension-variables host data "DIMTXSTY" (symbol-table-record-id record)))
          ((%bricscad-p) (%put-dimension-variables host data "DIMTXSTY" "0"))
          (t (%refuse-value name value)))))

(define-dimension-property "TextStyle" () :again t
  :get (%dimension-text-style host data)
  :put (%put-dimension-text-style host data value name))

(macrolet
    ((linetypes (&rest rows)
       `(progn
          ,@(loop for (name variable) in rows
                  collect `(define-dimension-property ,name ,(append *linear* *angular* (and (string= name "DimensionLinetype") (append *round* *jogged*)))
                             :get (%al-string
                                   (or (%linetype-of-handle host (%dimension-value host data ,variable))
                                       (if (%bricscad-p) "" "ByBlock")))
                             :put (let ((record (cador-find-table-record
                                                 host :ltype (%string-value value name))))
                                    (if record
                                        (%put-dimension-variables
                                         host data ,variable (symbol-table-record-id record))
                                        (%refuse-value name value))))))))
  (linetypes ("DimensionLinetype" "DIMLTYPE") ("ExtLine1Linetype" "DIMLTEX1")
             ("ExtLine2Linetype" "DIMLTEX2")))

;;; The whole line of a radius: AutoCAD does without its two halves.

(define-dimension-property "DimLineSuppress" ("AcDbRadialDimension" "AcDbRadialDimensionLarge") :again t
  :get (%get-variable host data "DIMSD2" :flag)
  :put (let ((new (if value 1 0)))
         (if (%bricscad-p)
             (%put-dimension-variables host data "DIMSD2" new)
             (%put-dimension-variables host data "DIMSD1" new "DIMSD2" new))))

;;; The parameters of a constraint, that a dimension has in AutoCAD only when it is one; here none is.

(macrolet
    ((constraint (&rest rows)
       `(progn
          ,@(loop for (name flag) in rows
                  collect `(define-dimension-property ,name ,(append *linear* *round* (remove "AcDbArcDimension" *angular* :test #'equal))
                             :get ,(if flag nil '(%automation-error "Automation Error. ~A: the dimension is no constraint" name))
                             :put (progn value nil))))))
  (constraint ("DimConstrDesc") ("DimConstrExpression") ("DimConstrName") ("DimConstrValue") ("DimConstrForm" t) ("DimConstrReference" t)))

;;; --- The groups of a dimension -----------------------------------------------------------------

(define-dimension-property "Measurement" () :get (%num (%group data 42 0.0d0)))

(define-dimension-property "Normal" ()
  :get (%point-variant (%group data 210 '(0 0 1)))
  :put (%points-in-plane data (%normal-value value name) '(11)))

(define-dimension-property "Rotation" ()
  ;; the group 51, not the angle of the dimension line
  :get (%num (%group data 51 0.0d0))
  :put (%put-group data 51 (%turn (%real-value value name))))

(define-dimension-property "TextRotation" () :again t
  :get (%num (%group data 53 0.0d0))
  :put (let ((angle (%real-value value name))) (%put-group data 53 (if (%bricscad-p) angle (%turn angle)))))

(define-dimension-property "TextOverride" () :again t
  :get (%al-string (or (%com-string (%group data 1)) ""))
  :put (%put-group data 1 (%string-value value name)))

(defun %put-dimension-style (host data value name)
  "DATA with another style; AutoCAD forgets the variables set in the entity."
  (let ((record (cador-find-table-record host :dimstyle (%string-value value name))))
    (if record
        (let ((new (%put-group data 3 (symbol-table-record-name record))))
          (if (%bricscad-p) new (%put-dimension-overrides host new nil)))
        (%refuse-unless-bricscad name value))))

(define-dimension-property "StyleName" () :again t
  :get (%al-string (or (%com-string (%group data 3)) "Standard"))
  :put (%put-dimension-style host data value name))

(define-dimension-property "TextPosition" ()
  :get (%wrap-com-point (%drawing-point data (%group data 11)))
  :put (let* ((at (%own-point data (%point-value value name)))
              (new (%put-groups data 11 at 70 (logior 128 (%group data 70 0)))))
         ;; the dimension line goes with the text
         (when (and (member (%dimension-class data) *linear* :test #'equal)
                    (eql 0 (%dimension-value host data "DIMTMOVE")))
           (setf new (%put-group new 10 at)))
         (%drawn-again host new)))

(define-dimension-property "ExtLine1Point" ("AcDbAlignedDimension") :again t
  :get (%point-variant (%group data 13)) :put (%put-group data 13 (%point-value value name)))

(define-dimension-property "ExtLine2Point" ("AcDbAlignedDimension")
  :get (%point-variant (%group data 14))
  :put (let* ((from (%3d (%group data 13))) (old (%3d (%group data 14)))
              (at (%point-value value name))
              ;; the line stays as far from the points
              (across (lambda (p q) (%left-of (%vunit (%flat (%v- q p))))))
              (height (%dot-product (%flat (%v- (%3d (%group data 10)) from))
                                    (funcall across from old))))
         (%drawn-again host
                       (%put-groups data 14 at
                                    10 (%3d (%v+ (%flat at)
                                                 (%v* height (funcall across from at))))))))

;;; The points of an angle and of the length of an arc. The arc of the dimension keeps its radius, and passes at a third of
;;; the angle or at two.

(defun %lines-meet (p q r s)
  "Where the line from P to Q meets the one from R to S, or NIL."
  (let* ((u (%flat (%v- q p))) (v (%flat (%v- s r))) (cross (%plane-cross u v)))
    (and (> (abs cross) (* 1d-10 (%vlen (%3d u)) (%vlen (%3d v))))
         (%v+ (%3d p) (%v* (/ (%plane-cross (%flat (%v- r p)) v) cross) (%v- (%3d q) (%3d p)))))))

(defun %with-arc-point (host data &optional (at (%dimension-arc-point data)))
  "The angular dimension DATA with its arc through the place AutoCAD or BricsCAD gives it, as far from the centre as AT."
  (let* ((class (%dimension-class data)) (lines (equal class "AcDb2LineAngularDimension"))
         (code (if lines 16 10))
         (point (lambda (code) (%3d (%group data code '(0 0 0)))))
         (centre (if lines (%lines-meet (funcall point 13) (funcall point 14) (funcall point 15) (funcall point 10)) (funcall point 15))))
    (if (null centre)
        data
        (flet ((angle-of (point) (let ((way (%v- point centre))) (atan (second way) (first way)))))
          (let* ((from (angle-of (funcall point (if lines 14 13)))) (to (angle-of (funcall point (if lines 10 14))))
                 (now (angle-of at)) (sweep (mod (- to from) (* 2 pi))))
            ;; the other way round, when the arc is there
            (when (if lines (> sweep pi) (and (not (equal class "AcDbArcDimension")) (> (mod (- now from) (* 2 pi)) sweep)))
              (setf from to sweep (- (* 2 pi) sweep)))
            (let* ((part (cond ((equal class "AcDbArcDimension") (if (eql 0 (or (%dimension-value host data "DIMARCSYM") 0)) 2/3 1/3))
                               ((and lines (%bricscad-p)) 2/3)
                               (t 1/3)))
                   (angle (+ from (* part sweep))) (radius (%vlen (%flat (%v- at centre)))))
              (%put-group data code (%v+ centre (list (* radius (cos angle)) (* radius (sin angle)) 0.0d0)))))))))

(defun %dimension-arc-point (data)
  (%3d (%group data (if (equal (%dimension-class data) "AcDb2LineAngularDimension") 16 10) '(0 0 0))))

(macrolet
    ((points (class &rest rows)
       `(progn
          ,@(loop for (name code start) in rows
                  for new = `(%put-group data ,code (%point-value value name))
                  collect `(define-dimension-property ,name (,class) :again t
                             :get (%point-variant (%group data ,code))
                             :put ,(if start new `(%with-arc-point host ,new)))))))
  (points "AcDb2LineAngularDimension"
          ("ExtLine1StartPoint" 13 t) ("ExtLine1EndPoint" 14) ("ExtLine2StartPoint" 15 t) ("ExtLine2EndPoint" 10))
  (points "AcDb3PointAngularDimension" ("AngleVertex" 15) ("ExtLine1EndPoint" 13) ("ExtLine2EndPoint" 14))
  (points "AcDbArcDimension" ("CenterPoint" 15) ("ExtLine1Point" 13) ("ExtLine2Point" 14)))

(define-dimension-property "ArcPoint" ("AcDbArcDimension") :again t
  :get (%point-variant (%group data 10))
  :put (%with-arc-point host data (%point-value value name)))

(define-dimension-property "SymbolPosition" ("AcDbArcDimension") :again t
  :get (%get-variable host data "DIMARCSYM" :integer)
  :put (%with-arc-point host (%put-dimension-variables host data "DIMARCSYM" (%integer-value value name 0 2))))

;;; What only the length of an arc has comes after its own marker; some codes are those of every dimension.

(defun %arc-part (data) (member '(100 . "AcDbArcDimension") data :test #'equal))
(defun %put-arc-group (data code value)
  (let ((part (%arc-part data))) (append (ldiff data part) (%put-group part code value))))

(macrolet
    ((arc-properties (&rest rows)
       `(progn
          ,@(loop for (name code kind) in rows
                  collect
                  `(define-dimension-property ,name ("AcDbArcDimension") :again t
                     :get ,(ecase kind
                             (:real `(%num (%group (%arc-part data) ,code 0)))
                             (:flag `(eql 1 (%group (%arc-part data) ,code)))
                             (:point `(%point-variant (%group (%arc-part data) ,code))))
                     :put (%put-arc-group data ,code ,(ecase kind
                                                        (:real '(%real-value value name)) (:flag '(if value 1 0))
                                                        (:point '(%point-value value name)))))))))
  (arc-properties ("ArcStartParam" 40 :real) ("ArcEndParam" 41 :real) ("IsPartial" 70 :flag) ("HasLeader" 71 :flag)
                  ("Leader1Point" 16 :point) ("Leader2Point" 17 :point)))

(define-dimension-property "ExtLineFixedLen" ("AcDbOrdinateDimension") :again t
  :get (%get-variable host data "DIMFXL" :real)
  :put (%put-variable host data value name "DIMFXL" :real nil))

;;; --- Leaders --------------------------------------------------------------------------------------

(defun %leader-points (data)
  "The vertices of a leader but the one its horizontal piece adds."
  (let ((points (%group-points data 10)))
    (if (eql 1 (%group data 75)) (append (butlast points 2) (last points)) points)))

(defun %put-leader-points (data points hooked)
  (%put-groups (%replace-run data 10 points) 75 (if hooked 1 0) 76 (length points)))

(defun %leader-again (host data &key end)
  "The leader DATA with its horizontal piece as the variables say, and with END its last
point at the text."
  (let* ((*dimension-data* data) (points (%leader-points data))
         (handle (%group data 340))
         (note (and (stringp handle) (safe-find-entity (cador-active-drawing host) handle))))
    (if (not (and note (eq :mtext (entity-handle-kind note)) (rest points)))
        data
        (let ((at (car (last points))) (right (eql 1 (%group data 74))))
          (when end (setf at (or (%leader-hook host note points) at)))
          (multiple-value-bind (vertices hooked)
              (%leader-vertices host (%group data 72 0) points at right)
            (%put-leader-points data vertices hooked))))))

(defmacro define-leader-property (name &key get put (again nil) (autocad-again nil) end)
  "AGAIN: the horizontal piece changes; AUTOCAD-AGAIN: on AutoCAD only; END: and the end."
  `(define-entity-property ,name (:leader)
     :get ,get
     :put ,(cond (again `(let ((new ,put)) (and new (%leader-again host new))))
                 (autocad-again `(let ((new ,put))
                                   (and new (if (%bricscad-p)
                                                new
                                                (%leader-again host new :end ,end)))))
                 (t put))))

(define-leader-property "ArrowheadSize" :again t
  :get (%get-variable host data "DIMASZ" :real)
  :put (%put-variable host data value name "DIMASZ" :real '(:from 0)))
(define-leader-property "DimensionLineColor"
  :get (%get-variable host data "DIMCLRD" :color)
  :put (%put-variable host data value name "DIMCLRD" :color nil))
(define-leader-property "DimensionLineWeight"
  :get (%get-variable host data "DIMLWD" :weight)
  :put (%put-variable host data value name "DIMLWD" :weight nil))
(define-leader-property "ScaleFactor" :autocad-again t
  :get (%get-variable host data "DIMSCALE" :real)
  :put (if (member (%com-plain value) '(0 0d0)) nil (%put-variable host data value name "DIMSCALE" :real '(:above 0))))
(define-leader-property "TextGap" :autocad-again t :end t
  :get (%get-variable host data "DIMGAP" :real)
  :put (%put-variable host data value name "DIMGAP" :real nil))
(define-leader-property "VerticalTextPosition" :autocad-again t :end t
  :get (%get-variable host data "DIMTAD" :integer)
  :put (%put-variable host data value name "DIMTAD" :integer '(0 4)))
(define-leader-property "StyleName" :again t
  :get (%al-string (or (%com-string (%group data 3)) "Standard"))
  :put (%put-dimension-style host data value name))
(define-leader-property "ArrowheadBlock"
  :get (%al-string (%shown-block-name (%arrowhead-of host data "DIMLDRBLK")))
  :put (%put-arrowhead-block host data "DIMLDRBLK" value name))
(define-leader-property "ArrowheadType"
  :get (%arrowhead-type host data "DIMLDRBLK")
  :put (%put-arrowhead-type host data "DIMLDRBLK" value name))
(define-leader-property "Normal" :get (%point-variant (%group data 210 '(0 0 1))))

(define-leader-property "Type"
  ;; 0 and 2 a line, 1 and 3 a spline; 2 and 3 with an arrowhead: the property does not say
  :get (%group data 72 0)
  :put (let ((type (%integer-value value name 0 (if (%bricscad-p) nil 3))))
         (let* ((points (%leader-points data))
                (new (%put-groups data 71 (if (logtest 2 type) 1 0) 72 (if (oddp type) 1 0))))
           (cond ((eql (%group data 72 0) (%group new 72)) new)
                 ((oddp type) (%put-leader-points new points nil))
                 (t (%leader-again host new))))))

(define-leader-property "Coordinates"
  :get (%points-variant (let ((points (%group-points data 10)))
                          ;; without the point of the horizontal piece
                          (if (eql 1 (%group data 75)) (%leader-points data) points)))
  :put (let ((points (%point-values value name 3)))
         (unless (or (rest points) (%bricscad-p)) (%refuse-value name value))
         (%put-leader-points data points nil)))

(define-leader-property "Annotation"
  :get (let ((handle (%group data 340)))
         (and (stringp handle) (%live-handle-p host handle) (%handle->vla host handle)))
  :put (let* ((handle (%vla-handle host value))
              (note (safe-find-entity (cador-active-drawing host) handle))
              (kind (and note (position (entity-handle-kind note) '(:mtext :tolerance :insert)))))
         (unless kind (%refuse-value name value))
         (%leader-again host (%put-groups data 340 handle 73 kind) :end t)))
