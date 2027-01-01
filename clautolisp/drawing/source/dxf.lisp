(in-package #:clautolisp.drawing)

;;;; ASCII DXF codec (Phase 17c).
;;;;
;;;; A pure-Common-Lisp reader and writer for ASCII DXF, registered
;;;; against READ-DRAWING / WRITE-DRAWING for the :DXF-ASCII format.
;;;; DXF is the documented interchange format; it maps almost 1:1 onto
;;;; the drawing's group-code lists. SCHMS-family drawings are ordinary
;;;; DXF/DWG, so a faithful reader handles them.
;;;;
;;;; Scope of this phase: the HEADER, TABLES and ENTITIES sections —
;;;; the core the introspection tools (Phase 17d) need. BLOCKS and
;;;; OBJECTS are skipped on read and not emitted on write yet; binary
;;;; DXF and DWG come later (17e). The reader tolerates and skips any
;;;; section it does not model.
;;;;
;;;; Two representational conversions bridge DXF and the drawing's
;;;; entget-style group-code lists:
;;;;
;;;;   * Value typing. DXF is untyped on the wire; each group code has
;;;;     a documented value type (string / integer / double). The
;;;;     reader parses accordingly; the writer prints accordingly.
;;;;   * Points. DXF stores a point as separate X/Y/Z group codes
;;;;     (10, 20, 30). entget groups them into one pair (10 x y z).
;;;;     The reader coalesces; the writer expands.
;;;;   * Angles. DXF stores entity angles in degrees, entget in radians;
;;;;     per-type tables (*DXF-DEGREE-GROUPS*, *DXF-REPEATED-DEGREE-GROUPS*)
;;;;     drive the conversion in the entity and table-record loaders and
;;;;     writers.

;;; --- Group-code value typing ------------------------------------

(defun dxf-code-type (code)
  "The value type of DXF group CODE: :string, :integer or :double."
  (cond
    ((or (<= 0 code 9) (= code 100) (= code 102) (= code 105)
         (<= 300 code 309) (<= 320 code 369) (<= 390 code 399)
         (<= 410 code 419) (<= 430 code 439) (<= 470 code 481)
         (<= 999 code 1009))
     :string)
    ((or (<= 10 code 59) (<= 110 code 149) (<= 210 code 239)
         (<= 460 code 469) (<= 1010 code 1059))
     :double)
    ((or (<= 60 code 79) (<= 90 code 99) (<= 160 code 179)
         (<= 270 code 289) (<= 290 code 299) (<= 370 code 389)
         (<= 400 code 409) (<= 420 code 429) (<= 440 code 459)
         (<= 1060 code 1071))
     :integer)
    (t :string)))

(defun dxf-x-coordinate-code-p (code)
  "True if CODE is the X of a DXF point triple (its Y is CODE+10, its
Z is CODE+20)."
  (or (<= 10 code 18) (<= 210 code 213)      ; a LEADER has all four
      (<= 110 code 112) (<= 1010 code 1013)))

;;; --- Reader: tokeniser ------------------------------------------

(defvar *dxf-output-page* nil
  "The page, as CODE-PAGE-NAMED gives it, in which the texts of a DXF file before AC1021 are written; NIL for a later
file, in UTF-8.")

(defun %page-of-files (drawing)
  "The name of the page that DRAWING is written in before AC1021: the one of the file it was read from."
  (let ((name (drawing-codepage drawing))) (if (code-page-p name) (string-upcase name) +default-code-page+)))

(defvar *dxf-carets* :all
  "How the control characters of texts travel in a DXF file. :ALL, as the CADs do: a tab as ^I, a new line as ^J, and
a caret as a caret and a space. :LINES, for libredwg, which knows only ^J and ^M.")

(defun %dxf-caret-code (string at)
  "The code of the character that a caret at AT of STRING, a text of a file, stands for with the next one; NIL when it
stands for itself."
  (let ((next (and (< (1+ at) (length string)) (char string (1+ at)))))
    (cond ((null next) nil)
          ((eq *dxf-carets* :lines) (case next (#\J 10) (#\M 13)))
          ((char= next #\Space) 94)
          ((char<= #\@ next #\_) (- (char-code next) 64)))))

(defun dxf-text-from-file (string)
  "STRING, a text of a DXF file, with its control characters and its carets."
  (if (not (find #\^ string))
      string
      (with-output-to-string (out)
        (loop with at = 0
              while (< at (length string))
              do (let ((code (and (char= #\^ (char string at)) (%dxf-caret-code string at))))
                   (write-char (if code (code-char code) (char string at)) out)
                   (incf at (if code 2 1)))))))

(defun dxf-text-for-file (string)
  "The contrary of DXF-TEXT-FROM-FILE."
  (flet ((plain-p (char) (and (<= 32 (char-code char)) (or (char/= #\^ char) (eq *dxf-carets* :lines)))))
    (if (every #'plain-p string)
        string
        (with-output-to-string (out)
          (loop for char across string
                do (cond ((plain-p char) (write-char char out))
                         ((char= #\^ char) (write-string "^ " out))
                         (t (write-char #\^ out) (write-char (code-char (+ 64 (char-code char))) out))))))))

(defvar *dxf-new-file* nil
  "True while reading a DXF file of AC1021 or later.")

(defun %text-in-code-page (raw)
  "RAW, a text of a file, as it is to be read."
  (let ((text (if *dxf-code-page* (decode-code-page raw *dxf-code-page*) raw)))
    (if (if *dxf-new-file* (funcall *read-as-autocad-p*) *dxf-code-page*)
        (decode-character-escapes text)
        text)))

(defun dxf-code-line-p (line)
  "True if LINE is a bare DXF group code — a trimmed (optionally
signed) integer. Used to detect when a string value has spilled onto
following physical lines."
  (let ((s (string-trim '(#\Space #\Tab #\Return) line)))
    (and (plusp (length s))
         (multiple-value-bind (value end)
             (ignore-errors (parse-integer s :junk-allowed nil))
           (and value end t)))))

(defun dxf-parse-real (raw)
  "The double that RAW, the text of a number of a file, says; 0 for what is no number: AutoCAD 2022 writes NAN in files
of release 12. Not the reader of Lisp, which would run a program found in the file (#.)."
  (let ((at 0) (end (length raw)) (digits 0) (scale 0) (minusp nil) (anyp nil))
    (declare (type fixnum at end scale))
    (labels ((next () (and (< at end) (char raw at)))
             (sign () (case (next) (#\- (incf at) t) (#\+ (incf at) nil)))
             (digit () (let ((char (next))) (and char (digit-char-p char)))))
      (loop while (member (next) '(#\Space #\Tab)) do (incf at))
      (setf minusp (sign))
      (loop for digit = (digit) while digit do (setf digits (+ (* 10 digits) digit) anyp t) (incf at))
      (when (eql #\. (next))
        (incf at)
        (loop for digit = (digit) while digit do (setf digits (+ (* 10 digits) digit) anyp t) (incf at) (decf scale)))
      (when (and anyp (member (next) '(#\e #\E #\d #\D)))
        (incf at)
        (let ((negative (sign)) (exponent 0))
          (loop for digit = (digit) while digit do (setf exponent (min 9999 (+ (* 10 exponent) digit))) (incf at))
          (setf scale (+ scale (if negative (- exponent) exponent)))))
      (let ((value (if (zerop digits)
                       0d0
                       ;; the place of the first digit tells what no double can be
                       (let ((size (+ scale (floor (integer-length digits) 3.3219281))))
                         (flet ((scaled () (coerce (* digits (expt 10 scale)) 'double-float)))
                           (cond ((< size -330) 0d0)
                                 ((< size -300) (or (ignore-errors (scaled)) 0d0))
                                 ((< 340 size) most-positive-double-float)
                                 ((< 300 size) (or (ignore-errors (scaled)) most-positive-double-float))
                                 (t (scaled))))))))
        (if minusp (- value) value)))))

(defun dxf-parse-value (code raw)
  "Convert the RAW string value of group CODE to its typed CL value."
  (ecase (dxf-code-type code)
    (:string (dxf-text-from-file (%text-in-code-page raw)))
    (:integer (values (parse-integer raw :junk-allowed t)))
    (:double (dxf-parse-real raw))))

(defun dxf-read-typed-pairs (stream)
  "Read STREAM fully into a list of (CODE . TYPED-VALUE) pairs, stopping
after the terminating (0 . \"EOF\"). Comments (999) are dropped.

Robust against string values that contain embedded newlines: some
writers (e.g. libredwg's DXF output of MTEXT) emit a string value
spanning several physical lines instead of escaping the breaks. A line
following a *string* value that is not itself a bare group code is
treated as a continuation of that value (re-joined with newlines)."
  (let ((pairs '())
        (pending nil))                  ; one-line lookahead buffer
    (flet ((next-line ()
             (if pending (prog1 pending (setf pending nil))
                 (read-line stream nil :eof))))
      (loop
        (let ((code-line (next-line)))
          (when (eq code-line :eof) (return))
          (let ((code (parse-integer code-line :junk-allowed nil))
                (value-line (next-line)))
            (when (eq value-line :eof)
              (error 'drawing-error
                     :format-control "truncated DXF: group code ~S without a value"
                     :format-arguments (list code)))
            (let ((raw (string-right-trim '(#\Return) value-line)))
              ;; Re-join a string value that spilled onto later lines.
              (when (eq (dxf-code-type code) :string)
                (loop for la = (read-line stream nil :eof)
                      until (eq la :eof)
                      do (if (dxf-code-line-p la)
                             (progn (setf pending la) (loop-finish))
                             (setf raw (concatenate 'string raw
                                                    (string #\Newline)
                                                    (string-right-trim '(#\Return) la))))))
              ;; the spaces around a text are part of it
              (let ((value (if (or (member code '(1 3 1000)) (<= 300 code 309)) raw (string-trim '(#\Space #\Tab) raw))))
                (unless (= code 999)
                  (push (cons code (dxf-parse-value code value)) pairs))
                (when (and (= code 0) (string-equal value "EOF"))
                  (return))))))))
    (nreverse pairs)))

;;; --- Reader: point coalescing -----------------------------------

(defun dxf-coalesce-points (pairs)
  "Fold consecutive X/Y/Z coordinate pairs (10,20,30 / 11,21,31 / …)
into single entget-style point pairs (10 x y z)."
  (let ((out '()))
    (loop with rest = pairs
          while rest
          for pair = (car rest)
          do (let ((code (car pair)))
               (cond
                 ((and (dxf-x-coordinate-code-p code)
                       (cdr rest)
                       (eql (car (cadr rest)) (+ code 10)))
                  (let* ((x (cdr pair))
                         (y (cdr (cadr rest)))
                         (zcell (caddr rest))
                         (has-z (and zcell (eql (car zcell) (+ code 20)))))
                    (push (cons code (if has-z
                                         (list x y (cdr zcell))
                                         (list x y)))
                          out)
                    (setf rest (if has-z (cdddr rest) (cddr rest)))))
                 (t
                  (push pair out)
                  (setf rest (cdr rest))))))
    (nreverse out)))

;;; --- Angle units: degrees in the file, radians in entget ---------
;;;
;;; A DXF file stores most entity angles in DEGREES; entget (and so the
;;; drawing's entity data, which every consumer -- vlax-curve-*, ActiveX,
;;; the commands -- reads as entget) carries them in RADIANS. Which real
;;; groups are angles depends on the entity type: ELLIPSE 41/42 are
;;; parameters already in radians, LWPOLYLINE / VERTEX 42 is a bulge, an
;;; MTEXT 50 after its column data is a column height. So the conversion
;;; is driven by a per-type table, applied by the entity / block loaders
;;; (degrees -> radians) and by the entity writer (radians -> degrees),
;;; and to the symbol-table records (VPORT, VIEW, STYLE) by the TABLES
;;; loader and writer, since tblsearch shows them as stored. Block
;;; headers, OBJECTS and HEADER variables are not converted (cador's
;;; getvar does not read the DXF header variables).
;;;
;;; Only the FIRST occurrence of each listed code is converted, and the
;;; scan stops at a STOP code (an MTEXT 75/76 column section, a 101
;;; embedded object, a 1001 XDATA application), so a later group that
;;; reuses the code for something else is left alone. The DWG codec goes
;;; through this DXF codec (libredwg's DXF is degree-valued too), so it
;;; is converted by the same code. HATCH repeats its angle groups
;;; (boundary edges, pattern lines): every occurrence is converted.
;;; See issues/open/dxf-file-angle-units.issue and
;;; issues/open/dxf-angle-units-hatch-viewport-tables.issue.

(defparameter *dxf-degree-groups*
  '(("ARC"       50 51)          ; start angle, end angle
    ("TEXT"      50 51)          ; rotation, oblique angle
    ("ATTRIB"    50 51)          ; rotation, oblique angle
    ("ATTDEF"    50 51)          ; rotation, oblique angle
    ("SHAPE"     50 51)          ; rotation, oblique angle
    ("MTEXT"     50)             ; rotation (when written instead of 11)
    ("INSERT"    50)             ; rotation
    ("PDFUNDERLAY" 50) ("PDFREFERENCE" 50) ("DWFUNDERLAY" 50) ("DGNUNDERLAY" 50) ; rotation
    ("DIMENSION" 50 51 52 53)    ; rotation, horizontal dir, oblique, text rotation
    ("VERTEX"    50)             ; curve-fit tangent direction
    ("VIEWPORT"  50 51)          ; snap angle, view twist angle
    ("MLINESTYLE" 51 52)         ; start angle, end angle
    ;; what an object is at an annotation scale: rotation
    ("ACDB_TEXTOBJECTCONTEXTDATA_CLASS" 50)
    ("ACDB_MTEXTATTRIBUTEOBJECTCONTEXTDATA_CLASS" 50)
    ("ACDB_BLKREFOBJECTCONTEXTDATA_CLASS" 50)
    ;; Symbol-table records (TABLES section), shown as stored by
    ;; tblsearch / tblnext:
    ("VPORT"     50 51)          ; snap rotation angle, view twist angle
    ("VIEW"      50)             ; twist angle
    ("STYLE"     50))            ; oblique angle
  "Entity / table-record type -> the real group codes a DXF file stores in
degrees and entget / tblsearch report in radians (DXF reference: group
codes 50-58 are angles, \"output in degrees to DXF files and radians
through AutoLISP and ObjectARX applications\"). Deliberately absent:
ELLIPSE 41/42 (parameters, radians in the file too) and the 42 bulge of
LWPOLYLINE / VERTEX. HATCH is in *DXF-REPEATED-DEGREE-GROUPS*.")

(defparameter *dxf-repeated-degree-groups*
  '(("HATCH" 50 51 52 53) ("ACDB_HATCHSCALECONTEXTDATA_CLASS" 53)
    ;; the turns of the texts and the shapes of a linetype (probe-linetype-files-4.lsp)
    ("LTYPE" 50))
  "Types whose degree-valued groups REPEAT, so EVERY occurrence (up to a
101 embedded object or 1001 XDATA) is converted. HATCH (DXF reference):
52 pattern angle; 53 pattern line angle, once per pattern line (78
lines); 50 / 51 start / end angle of each circular-arc (72 = 2) and
elliptic-arc (72 = 3) boundary edge. No other HATCH group uses these
codes (the polyline-path 72 / 73 flags, the spline-edge groups, the
gradient 450-470 groups -- whose 460 angle is radians -- are distinct
codes), and HATCH's own 75 / 76 come before 52 / 53, so the first
occurrence / 75-76 stop rule of *DXF-DEGREE-GROUPS* does not fit it.")

(defparameter *dxf-repeated-degree-scan-stop-codes* '(101 1001)
  "Stop codes for *DXF-REPEATED-DEGREE-GROUPS* types (embedded object,
XDATA).")

(defparameter *dxf-degree-scan-stop-codes* '(75 76 101 1001)
  "Group codes after which no angle conversion is done in an entity (MTEXT
column data, embedded object, XDATA).")

(defun dxf-convert-entity-angles (data function)
  "DATA (an entity's group-code list, ENTGET shaped) with FUNCTION applied
to the value of each degree-valued group of its type, first occurrence
only (every occurrence for a *DXF-REPEATED-DEGREE-GROUPS* type), up to
the first stop code. DATA is not modified. Also used for symbol-table
records, whose (0 . TYPE) names the record type."
  (let* ((type (cdr (assoc 0 data)))
         (repeated (and (stringp type)
                        (rest (assoc type *dxf-repeated-degree-groups*
                                     :test #'string-equal))))
         (codes (or repeated
                    (and (stringp type)
                         (rest (assoc type *dxf-degree-groups* :test #'string-equal)))))
         ;; 75 / 76 stop the scan only in an MTEXT, where they open its
         ;; column section (column heights reuse 50). A DIMENSION has a
         ;; 75 (text-placement flag) BEFORE its 53 and 50 -- measured in
         ;; AutoCAD's and BricsCAD's DXFOUT (dxf-angles probe, MR !472) --
         ;; and the general stop left both in degrees on load.
         (stop-codes (cond (repeated *dxf-repeated-degree-scan-stop-codes*)
                           ((string-equal type "MTEXT") *dxf-degree-scan-stop-codes*)
                           (t (remove-if (lambda (c) (member c '(75 76)))
                                         *dxf-degree-scan-stop-codes*)))))
    (if (null codes)
        data
        (let ((pending (copy-list codes)) (stopped nil))
          (mapcar (lambda (pair)
                    (cond
                      ((or stopped (not (consp pair))) pair)
                      ((member (car pair) stop-codes)
                       (setf stopped t)
                       pair)
                      ((and (member (car pair) pending) (realp (cdr pair)))
                       (unless repeated
                         (setf pending (remove (car pair) pending)))
                       (cons (car pair) (funcall function (cdr pair))))
                      (t pair)))
                  data)))))

;;; --- What an object is at an annotation scale ---
;;;
;;; The file that BricsCAD V26 writes (probe-annotative-objects-file.lsp) has some of the points of these objects
;;; without the third number, which ENTGET shows, and a CLASS for each kind of them.

(defparameter *dxf-context-classes*
  '(("ACDB_TEXTOBJECTCONTEXTDATA_CLASS" "AcDbTextObjectContextData" 10 11)
    ("ACDB_MTEXTATTRIBUTEOBJECTCONTEXTDATA_CLASS" "AcDbMTextAttributeObjectContextData" 10 11)
    ("ACDB_MTEXTOBJECTCONTEXTDATA_CLASS" "AcDbMTextObjectContextData")
    ("ACDB_BLKREFOBJECTCONTEXTDATA_CLASS" "AcDbBlkRefObjectContextData")
    ("ACDB_FCFOBJECTCONTEXTDATA_CLASS" "AcDbFcfObjectContextData")
    ("ACDB_HATCHSCALECONTEXTDATA_CLASS" "AcDbHatchScaleContextData")
    ("ACDB_ALDIMOBJECTCONTEXTDATA_CLASS" "AcDbAlignedDimensionObjectContextData" 10)
    ("ACDB_RADIMOBJECTCONTEXTDATA_CLASS" "AcDbRadialDimensionObjectContextData" 10)
    ("ACDB_RADIMLGOBJECTCONTEXTDATA_CLASS" "AcDbRadialDimensionLargeObjectContextData" 10)
    ("ACDB_DMDIMOBJECTCONTEXTDATA_CLASS" "AcDbDiametricDimensionObjectContextData" 10)
    ("ACDB_ORDDIMOBJECTCONTEXTDATA_CLASS" "AcDbOrdinateDimensionObjectContextData" 10)
    ("ACDB_ANGDIMOBJECTCONTEXTDATA_CLASS" "AcDbAngularDimensionObjectContextData" 10)
    ("ACDB_LEADEROBJECTCONTEXTDATA_CLASS" "AcDbLeaderObjectContextData")
    ("BREAKDATA" "AcDbBreakData"))
  "(TYPE CLASS . CODES): CODES of the points that a file has with two numbers.")

(defun %dxf-context-class (data)
  (let ((type (cdr (assoc 0 data))))
    (and (stringp type) (assoc type *dxf-context-classes* :test #'string-equal))))

(defun %dxf-context-points (data function)
  "DATA with FUNCTION of each point that a file has with two numbers."
  (let ((codes (cddr (%dxf-context-class data))))
    (if codes
        (mapcar (lambda (pair)
                  (if (and (consp pair) (member (car pair) codes) (consp (cdr pair)))
                      (cons (car pair) (funcall function (cdr pair)))
                      pair))
                data)
        data)))

;;; The other types that are not among the first ones of the DXF format, as the files of BricsCAD V26 have them (the
;;; images, wipeouts, underlays, meshes, helices, tables and lights: the DXF reference and AutoCAD 2022, which opens
;;; them so). Without its class AutoCAD 2022 leaves out an image or a wipeout without a word, and AUDIT calls the
;;; variables of the images and the render settings erased (2026-12-25).

(defparameter *dxf-classes*
  '(("ACDBDETAILVIEWSTYLE" "AcDbDetailViewStyle" nil 1025)
    ("ACDBDICTIONARYWDFLT" "AcDbDictionaryWithDefault" nil 0)
    ("ACDBSECTIONVIEWSTYLE" "AcDbSectionViewStyle" nil 1025)
    ("ACAD_TABLE" "AcDbTable" nil 1025 t)
    ("ACAD_EVALUATION_GRAPH" "AcDbEvalGraph" nil 1153)
    ("ACDBASSOCNETWORK" "AcDbAssocNetwork" nil 1025)
    ("ACDBASSOCACTION" "AcDbAssocAction" nil 1025)
    ("ACDBASSOCDEPENDENCY" "AcDbAssocDependency" nil 1025)
    ("ACDBASSOCGEOMDEPENDENCY" "AcDbAssocGeomDependency" nil 1025)
    ("ACDBASSOCEDGEACTIONPARAM" "AcDbAssocEdgeActionParam" nil 1025)
    ("AcDbCenterMarkActionBody" "AcDbCenterMarkActionBody" "AcDbSmartCenter" 1153)
    ("AcDbCenterLineActionBody" "AcDbCenterLineActionBody" "AcDbSmartCenter" 1153)
    ("ARC_DIMENSION" "AcDbArcDimension" nil 1025 t)
    ("CELLSTYLEMAP" "AcDbCellStyleMap" nil 1152)
    ("DICTIONARYVAR" "AcDbDictionaryVar" nil 0)
    ("DIMASSOC" "AcDbDimAssoc"
     "\"AcDbDimAssoc|Product Desc:     AcDim ARX App For Dimension|Company:          Autodesk, Inc.|WEB Address:      www.autodesk.com\""
     0)
    ("DGNDEFINITION" "AcDbDgnDefinition" nil 1153)
    ("DGNUNDERLAY" "AcDbDgnReference" nil 1153 t)
    ("DWFDEFINITION" "AcDbDwfDefinition" nil 1153)
    ("DWFUNDERLAY" "AcDbDwfReference" nil 1153 t)
    ("EXTRUDEDSURFACE" "AcDbExtrudedSurface" nil 0 t)
    ("FIELD" "AcDbField" nil 1152)
    ("FIELDLIST" "AcDbFieldList" nil 1152)
    ("HELIX" "AcDbHelix" nil 4095 t)
    ("IMAGE" "AcDbRasterImage" "ISM" 2175 t)
    ("IMAGEDEF" "AcDbRasterImageDef" "ISM" 0)
    ("IMAGEDEF_REACTOR" "AcDbRasterImageDefReactor" "ISM" 1)
    ("LARGE_RADIAL_DIMENSION" "AcDbRadialDimensionLarge" nil 1025 t)
    ("LIGHT" "AcDbLight" "SCENEOE" 1153 t)
    ("LOFTEDSURFACE" "AcDbLoftedSurface" nil 0 t)
    ("MATERIAL" "AcDbMaterial" nil 1153)
    ("MENTALRAYRENDERSETTINGS" "AcDbMentalRayRenderSettings" "SCENEOE" 1024)
    ("MESH" "AcDbSubDMesh" nil 0 t)
    ("MLEADERSTYLE" "AcDbMLeaderStyle" "ACDB_MLEADERSTYLE_CLASS" 4095)
    ("MULTILEADER" "AcDbMLeader" "ACDB_MLEADER_CLASS" 1025 t)
    ("PDFDEFINITION" "AcDbPdfDefinition" nil 1153)
    ("PDFUNDERLAY" "AcDbPdfReference" nil 1153 t)
    ;; its name in the files of BricsCAD
    ("PDFREFERENCE" "AcDbPdfReference" nil 1153 t)
    ("PLANESURFACE" "AcDbPlaneSurface" nil 4095 t)
    ("PLOTSETTINGS" "AcDbPlotSettings" nil 0)
    ("RASTERVARIABLES" "AcDbRasterVariables" "ISM" 0)
    ("REVOLVEDSURFACE" "AcDbRevolvedSurface" nil 0 t)
    ("SCALE" "AcDbScale" nil 1153)
    ("SECTIONOBJECT" "AcDbSection" nil 1025 t)
    ("SECTION_MANAGER" "AcDbSectionManager" nil 1024)
    ("SECTION_SETTINGS" "AcDbSectionSettings" nil 1024)
    ("SORTENTSTABLE" "AcDbSortentsTable" nil 0)
    ("SPATIAL_FILTER" "AcDbSpatialFilter" nil 0)
    ("SWEPTSURFACE" "AcDbSweptSurface" nil 0 t)
    ("SUN" "AcDbSun" "SCENEOE" 1153)
    ("SURFACE" "AcDbSurface" nil 4095 t)
    ("TABLECONTENT" "AcDbTableContent" nil 1152)
    ("TABLEGEOMETRY" "AcDbTableGeometry" nil 1152)
    ("TABLESTYLE" "AcDbTableStyle" nil 4095)
    ("VISUALSTYLE" "AcDbVisualStyle" nil 4095)
    ("VLO-VL" "vlo_VL" "VL|AutoLISP based application" 129)
    ("WIPEOUT" "AcDbWipeout" "WipeOut" 127 t)
    ("WIPEOUTVARIABLES" "AcDbWipeoutVariables" "WipeOut" 0))
  "(TYPE CLASS APPLICATION FLAGS GRAPHICAL): APPLICATION is NIL for ObjectDBX Classes.")

(defun %dxf-class (data)
  "The entry like those of *DXF-CLASSES* for an object of DATA, or NIL."
  (let ((type (cdr (assoc 0 data))))
    (and (stringp type)
         (or (assoc type *dxf-classes* :test #'string-equal)
             (let ((context (assoc type *dxf-context-classes* :test #'string-equal)))
               (and context
                    (list (first context) (second context) nil
                          (if (equal "BREAKDATA" (first context)) 1024 1153))))))))

(defvar *dxf-surfaces-as-bodies* nil
  "True while the surfaces of the types *SURFACES-WITHOUT-DWG* shall be written as a BODY of the same faces, for a reader that does not know them.")

(defparameter *surfaces-without-dwg* '("SURFACE" "LOFTEDSURFACE")
  "The types of surfaces that LibreDWG 0.15 does not write to a DWG file, nor reads.")

(defun %surface-as-body (data)
  "The groups DATA of an entity; when *DXF-SURFACES-AS-BODIES* is true those of a surface that LibreDWG does not know as of a BODY, and those of
a PDFREFERENCE, the name of BricsCAD, as of a PDFUNDERLAY."
  (cond ((not *dxf-surfaces-as-bodies*) data)
        ((equalp "PDFREFERENCE" (cdr (assoc 0 data))) (cons (cons 0 "PDFUNDERLAY") (remove 0 data :key #'car :count 1)))
        ((member (cdr (assoc 0 data)) *surfaces-without-dwg* :test #'equalp)
         (let ((own (member "AcDbSurface" data :key (lambda (pair) (and (eql 100 (car pair)) (cdr pair))) :test #'equal)))
           (append (list (cons 0 "BODY")) (remove 0 (ldiff data own) :key #'car) (remove -3 own :key #'car :test-not #'eql))))
        (t data)))

(defun dxf-missing-classes (drawing)
  "The CLASS objects of the types that DRAWING has objects of, and not the CLASS."
  (let ((counts '()))
    (map-entities (lambda (entity)
                    (let* ((data (entity-handle-data entity))
                           (class (%dxf-class (if (equalp "PDFREFERENCE" (cdr (assoc 0 data))) (%surface-as-body data) data))))
                      (when (and class (not (left-out-p (entity-handle-id entity)))
                                 (not (and *dxf-surfaces-as-bodies* (member (first class) *surfaces-without-dwg* :test #'equal))))
                        (let ((count (assoc (first class) counts :key #'first :test #'string=)))
                          (if count
                              (incf (cdr count))
                              (push (cons class 1) counts))))))
                  drawing)
    ;; the dictionary of plot styles that the writer adds (DXF-FIND-LINKS)
    (when (and *dxf-links* (dxf-links-plot-styles *dxf-links*)
               (not (assoc "ACDBDICTIONARYWDFLT" counts :key #'first :test #'string=)))
      (setf counts (append counts (list (cons (assoc "ACDBDICTIONARYWDFLT" *dxf-classes* :test #'string=) 1)))))
    (loop for ((type class application flags graphical) . count) in (reverse counts)
          unless (find type (drawing-classes drawing)
                       :key (lambda (object) (cdr (assoc 1 object))) :test #'equalp)
            collect (list (cons 0 "CLASS") (cons 1 type) (cons 2 class)
                          (cons 3 (or application "ObjectDBX Classes")) (cons 90 flags) (cons 91 count)
                          (cons 280 0) (cons 281 (if graphical 1 0))))))

(defun %class-for-file (class)
  "The groups of a CLASS as the file that is written has them: the number of its objects came with the format of 2004. AutoCAD
refuses an older file that has it, and a newer one that does not."
  (when (member (cdr (assoc 1 class)) '("DATATABLE" "ACDBDATATABLE") :test #'equal)
    (setf class (data-table-for-format class (%dxf-acadver-string *dxf-output-version*))))
  (cond ((string< (%dxf-acadver-string *dxf-output-version*) "AC1018") (remove 91 class :key #'car))
        ((or (assoc 91 class) (not (assoc 90 class))) class)
        (t (loop for pair in class
                 collect pair
                 when (eql 90 (car pair)) collect (cons 91 0)))))

(defun dxf-degrees->radians (degrees)
  (* (coerce degrees 'double-float) (/ pi 180d0)))

(defun dxf-radians->degrees (radians)
  (* (coerce radians 'double-float) (/ 180d0 pi)))

;;; An MTEXT's rotation travels as its X-axis DIRECTION (11 / 21 / 31) in
;;; the files AutoCAD 2022 and BricsCAD V25 / V26 write -- they write no 50
;;; -- while their entget of the same MTEXT reports (50 . angle) in radians
;;; (dxf-angles probe, MR !472: an MTEXT rotated 60 degrees is 11 = 0.5,
;;; 21 = 0.866 in the file, (50 . 1.0472) in entget). So the loader derives
;;; 50 from the direction when the file gives none, and the writer leaves
;;; 50 out when the direction is there, as the vendors do.

(defun %mtext-p (data)
  (let ((type (cdr (assoc 0 data))))
    (and (stringp type) (string-equal type "MTEXT"))))

(defun %mtext-direction-angle (data)
  "The rotation (radians) of the MTEXT DATA's 11 direction, or NIL."
  (let ((dir (cdr (assoc 11 data))))
    (and (consp dir) (realp (first dir)) (realp (second dir))
         (not (and (zerop (first dir)) (zerop (second dir))))
         (let ((a (atan (coerce (second dir) 'double-float)
                        (coerce (first dir) 'double-float))))
           (if (minusp a) (+ a (* 2 pi)) a)))))

;;; --- XData: flat 1001 groups in the file, one -3 cell in entget ---
;;;
;;; A DXF file (and so a DWG: libredwg's DXF goes through this codec)
;;; stores an object's XData as a flat run of groups at its end: a
;;; (1001 . "APP") opening each application, then that application's
;;; 1000-1071 groups. ENTGET reports it as ONE trailing cell
;;;   (-3 ("APP" (1000 . ...) ...) ("APP2" ...))
;;; and that cell is what the drawing stores: ENTMOD merges it per
;;; application, the ENTGET application filter and SSGET's (-3 ...) test
;;; read it. So the reader folds the run into the cell and the writer
;;; (DXF-WRITE-OBJECT) expands it back.
;;; See issues/closed/dxf-import-xdata-not-folded-into-minus-3-cell.issue.

(defun dxf-xdata-code-p (code)
  "True iff CODE is an XData group code (1000-1071)."
  (and (integerp code) (<= 1000 code 1071)))

(defun dxf-xdata-cell-p (pair)
  "True iff PAIR is the (-3 . groups) XData cell of an object's data."
  (and (consp pair) (eql (car pair) -3)))

(defun dxf-fold-xdata (data)
  "DATA (an object's group list, points already coalesced) with its flat
XData run -- from the first (1001 . APP) on, while the codes are XData
codes -- replaced by one trailing (-3 (APP . pairs) ...) cell. DATA
without a 1001 group is returned as is; DATA is not modified."
  (let ((start (position-if (lambda (pair) (and (consp pair) (eql (car pair) 1001)))
                            data)))
    (if (null start)
        data
        (let ((groups '()) (rest (nthcdr start data)))
          (loop while (and rest (consp (first rest))
                           (dxf-xdata-code-p (car (first rest))))
                do (let ((pair (pop rest)))
                     (if (eql (car pair) 1001)
                         (push (list (cdr pair)) groups)
                         (push pair (cdr (first groups))))))
          (append (subseq data 0 start)
                  rest
                  (list (cons -3 (nreverse (mapcar (lambda (group)
                                                     (cons (car group)
                                                           (reverse (cdr group))))
                                                   groups)))))))))

(defun dxf-expand-xdata (data)
  "DATA with its (-3 (APP . pairs) ...) XData cell, if any, replaced at
the end by the file's flat run: (1001 . APP) then the pairs, per
application. The inverse of DXF-FOLD-XDATA."
  (let ((cell (find-if #'dxf-xdata-cell-p data)))
    (if (null cell)
        data
        (append (remove cell data :test #'eq)
                (loop for group in (cdr cell)
                      when (and (consp group) (stringp (car group)))
                        collect (cons 1001 (car group))
                        and append (remove-if-not #'consp (cdr group)))))))

(defparameter *underlay-groups*
  '((41 . 1.0d0) (42 . 1.0d0) (43 . 1.0d0) (50 . 0.0d0) (210 0.0d0 0.0d0 1.0d0) (280 . 11) (281 . 100) (282 . 0))
  "The groups of an underlay after its place, in their order, with the values with which AutoCAD leaves them out of a file (2026-12-29).")

(defun %with-underlay-groups (data)
  "DATA; those of an underlay with the groups that the file has not."
  (if (not (member (cdr (assoc 0 data)) '("PDFUNDERLAY" "PDFREFERENCE" "DWFUNDERLAY" "DGNUNDERLAY") :test #'equalp))
      data
      (let ((at (position 10 data :key (lambda (pair) (and (consp pair) (car pair))))))
        (if (or (null at) (every (lambda (group) (assoc (car group) data)) *underlay-groups*))
            data
            (append (subseq data 0 (1+ at))
                    (loop for group in *underlay-groups* collect (or (assoc (car group) data) (copy-tree group)))
                    (remove-if (lambda (pair) (assoc (car pair) *underlay-groups*)) (subseq data (1+ at))))))))

(defun dxf-entity-from-file (data)
  "Entity DATA as read from a DXF file -> entget units (radians); an MTEXT
without 50 gets the rotation of its 11 direction; the XData groups are
folded into the trailing (-3 ...) cell (DXF-FOLD-XDATA) -- after the
angle conversion, whose scan stops at the first 1001."
  (dxf-fold-xdata
   (let ((data (%dxf-context-points (dxf-convert-entity-angles (%with-underlay-groups (groups-as-now data)) #'dxf-degrees->radians)
                                    (lambda (point) (if (cddr point) point (append point (list 0.0d0)))))))
     (if (and (%mtext-p data) (not (assoc 50 data)))
         (let ((angle (%mtext-direction-angle data)))
           (if angle (append data (list (cons 50 angle))) data))
         data))))

;;; ENTGET of a MATERIAL shows more on BricsCAD than a file has: V26 writes only the groups that say something else
;;; than usual, and does not open a drawing whose materials have them all (2026-12-24). The materials of AutoCAD, with
;;; the matrices 43 of their maps, are the same in both.

(defparameter *dxf-usual-material-groups*
  '((2 "") (70 0) (40 1) (71 0) (41 1) (42 1) (3 "") (73 1) (74 1 1) (75 1) (44 1/2) (76 0) (45 1) (46 1) (77 1) (4 "")
    (78 1) (79 1 1) (170 1) (48 1) (171 1) (6 "") (172 1) (173 1 1) (174 1) (140 1) (141 1) (175 1) (7 "") (176 1)
    (177 1 1) (178 1) (143 1) (179 1) (8 "") (270 1 0) (271 1 1) (272 1 3) (145 1) (146 1) (273 0 3) (9 "") (274 1)
    (275 1 1) (276 1) (148 0) (149 0) (468 0) (93 0) (282 0) (291 0) (460 100) (461 100) (462 100) (463 100) (290 1)
    (464 0) (293 0))
  "The groups that a BricsCAD file leaves out, each with its values in the order in which it comes.")

(defparameter *dxf-usual-dimension-groups*
  '((210 (0 0 1)) (12 (0 0 0)) (1 "") (72 1) (41 1) (52 0) (53 0) (54 0) (51 0) (15 (0 0 0)) (16 (0 0 0)) (40 0) (50 0))
  "The groups with these values that the files of both products leave out of a dimension. With them, libredwg writes no
DWG (2026-12-24).")

(defun %dxf-same-value-p (value usual)
  (if (consp usual)
      (and (consp value) (= (length value) (length usual)) (every #'%dxf-same-value-p value usual))
      (if (realp usual) (and (realp value) (= value usual)) (equal value usual))))

(defun %dxf-view-style-pointers (data)
  "DATA, with the null pointers of the first part of a detail or section view style, which the
ENTGET of BricsCAD leaves out: AutoCAD 2022 refuses every file without them."
  (let* ((missing (cond ((equalp "ACDBDETAILVIEWSTYLE" (cdr (assoc 0 data))) 1)
                        ((equalp "ACDBSECTIONVIEWSTYLE" (cdr (assoc 0 data))) 2)))
         ;; 71 = 1, then the style, the colour and the height of the identifier's text
         (part (and missing (member '(71 . 1) data :test #'equal)))
         (place (and part (nthcdr 4 part))))
    (if (and place
             (equal '(71 340 62 40 62) (mapcar #'car (subseq part 0 (min 5 (length part))))))
        (append (ldiff data place) (make-list missing :initial-element (cons 340 "0")) place)
        data)))

(defun %dxf-without-usual-groups (data)
  "DATA for a file: a dimension without its *DXF-USUAL-DIMENSION-GROUPS*, a TOLERANCE without the normal (0 0 1). What
is in the other classes of an ARC_DIMENSION stays, but for what is after its 17: the ENTGET of AutoCAD shows an 18, a 42
and a 50 there, and AutoCAD 2022 refuses a file that has them."
  (let* ((type (cdr (assoc 0 data)))
         (last (and (equalp type "ARC_DIMENSION")
                    (rest (member 17 (member '(100 . "AcDbArcDimension") data :test #'equal)
                                  :key (lambda (pair) (and (consp pair) (car pair)))))))
         (data (if last
                   (append (ldiff data last)
                           (remove-if (lambda (pair) (and (consp pair) (member (car pair) '(18 42 50)))) last))
                   data))
         (usual (cond ((equalp type "DIMENSION")
                       (if (intersection '((100 . "AcDbRadialDimension") (100 . "AcDbDiametricDimension")) data
                                         :test #'equal)
                           (list* '(13 (0 0 0)) '(14 (0 0 0)) *dxf-usual-dimension-groups*)
                           *dxf-usual-dimension-groups*))
                      ((member type '("TOLERANCE" "ARC_DIMENSION" "LARGE_RADIAL_DIMENSION") :test #'equalp)
                       '((210 (0 0 1)))))))
    (if usual
        (remove-if (lambda (pair)
                     (let ((entry (and (consp pair) (assoc (car pair) usual))))
                       (and entry (%dxf-same-value-p (cdr pair) (second entry)))))
                   data)
        data)))

(defun %dxf-material-for-file (data)
  (if (or (not (equalp "MATERIAL" (cdr (assoc 0 data)))) (assoc 43 data))
      data
      (let ((usual (mapcar #'copy-list *dxf-usual-material-groups*)))
        (remove-if (lambda (pair)
                     (let ((entry (and (consp pair) (assoc (car pair) usual))))
                       (and entry (rest entry) (%dxf-same-value-p (cdr pair) (pop (rest entry))))))
                   data))))

(defun mtext-parts (text)
  "TEXT, that of an MTEXT, in the parts of a list or a file: 250 characters each, and what is left, never empty."
  (loop for start from 0 by 250
        collect (subseq text start (min (length text) (+ start 250)))
        while (< (+ start 250) (length text))))

(defun with-one-text (data)
  "The groups DATA of an MTEXT with its text, the groups 3 and 1 in their order, in one group 1; others as they are."
  (flet ((part-p (pair) (and (consp pair) (member (car pair) '(1 3)) (stringp (cdr pair)))))
    (let ((parts (and (%mtext-p data) (remove-if-not #'part-p data))))
      (if (or (null parts) (and (null (rest parts)) (eql 1 (car (first parts)))))
          data
          (loop with one = (cons 1 (format nil "~{~A~}" (mapcar #'cdr parts)))
                for pair in data
                if (not (part-p pair)) collect pair
                else if one collect (shiftf one nil))))))

(defun with-text-parts (data)
  "The groups DATA of an MTEXT with a long text in groups 3 and, the last part, 1."
  (if (not (%mtext-p data))
      data
      (loop for pair in data
            if (and (consp pair) (eql 1 (car pair)) (stringp (cdr pair)) (< 250 (length (cdr pair))))
              append (loop for (part . more) on (mtext-parts (cdr pair))
                           collect (cons (if more 3 1) part))
            else collect pair)))

;;; AutoCAD 2022 refuses the file when the loops of a hatch come from a point (4 in a 92) and no group 47 follows.
(defun %with-hatch-pixel (data)
  "The groups DATA of an entity, with the size of a pixel (47) that a hatch made from a point must have."
  (flet ((code (pair) (and (consp pair) (car pair))))
    (if (and (equal "HATCH" (cdr (assoc 0 data)))
             (notany (lambda (pair) (eql 47 (code pair))) data)
             (some (lambda (pair) (and (eql 92 (code pair)) (integerp (cdr pair)) (logtest 4 (cdr pair)))) data))
        (loop for pair in data
              when (eql 98 (code pair)) collect (cons 47 0.0d0)
              collect pair)
        data)))

(defun dxf-entity-for-file (data)
  "Entity DATA in entget units -> DXF file units (degrees); an MTEXT that
has an 11 direction is written without its 50."
  (let ((data (%dxf-context-points (dxf-convert-entity-angles (%dxf-without-usual-groups (%dxf-material-for-file (%dxf-view-style-pointers (%acis-for-file (with-text-parts (%surface-as-body data))))))
                                                               #'dxf-radians->degrees)
                                   (lambda (point) (list (first point) (second point))))))
    (when *dxf-output-version* (setf data (groups-for-format data (%dxf-acadver-string *dxf-output-version*))))
    (if (and (%mtext-p data) (assoc 11 data))
        (remove 50 data :key (lambda (p) (and (consp p) (car p))))
        (%with-hatch-pixel data))))

;;; --- Reader: section splitting ----------------------------------

(defun dxf-split-objects (pairs starter-codes)
  "Split a flat PAIRS list into sublists, each beginning at a pair
whose code is in STARTER-CODES (typically (0)). Pairs before the
first starter are dropped."
  (let ((groups '()) (current nil))
    (dolist (pair pairs)
      (if (member (car pair) starter-codes)
          (progn (when current (push (nreverse current) groups))
                 (setf current (list pair)))
          (when current (push pair current))))
    (when current (push (nreverse current) groups))
    (nreverse groups)))

(defparameter *dxf-table-kinds*
  '(("LAYER" . :layer) ("LTYPE" . :ltype) ("STYLE" . :style)
    ("VIEW" . :view) ("UCS" . :ucs) ("VPORT" . :vport)
    ("DIMSTYLE" . :dimstyle) ("APPID" . :appid)
    ("BLOCK_RECORD" . :block-record))
  "DXF table name <-> drawing table-kind keyword.")

(defun dxf-table-kind (name)
  (or (cdr (assoc name *dxf-table-kinds* :test #'string-equal))
      (intern (string-downcase name) "KEYWORD")))

(defun dxf-table-name (kind)
  (or (car (rassoc kind *dxf-table-kinds*))
      (string-upcase (symbol-name kind))))

;;; --- Reader: driver ---------------------------------------------

(defun dxf-section-bodies (pairs)
  "Return an alist of section-name -> body-pairs (between each
(2 . NAME) after (0 . \"SECTION\") and the matching (0 . \"ENDSEC\"))."
  (let ((sections '()) (i 0) (n (length pairs)) (vec (coerce pairs 'vector)))
    (loop while (< i n)
          for pair = (aref vec i)
          do (if (and (= (car pair) 0) (string-equal (cdr pair) "SECTION"))
                 (let ((name (and (< (1+ i) n)
                                  (= (car (aref vec (1+ i))) 2)
                                  (cdr (aref vec (1+ i)))))
                       (body '())
                       (j (+ i 2)))
                   (loop while (and (< j n)
                                    (not (and (= (car (aref vec j)) 0)
                                              (string-equal (cdr (aref vec j)) "ENDSEC"))))
                         do (push (aref vec j) body) (incf j))
                   (push (cons name (nreverse body)) sections)
                   (setf i (1+ j)))
                 (incf i)))
    (nreverse sections)))

(defparameter *drawing-property-names*
  '("TITLE" "SUBJECT" "AUTHOR" "KEYWORDS" "COMMENTS" "LASTSAVEDBY" "REVISIONNUMBER")
  "The properties of a drawing that the header of a DXF file has, in the order of the CADs. They are not system
variables.")

(defun drawing-property (drawing name)
  "The property NAME of DRAWING, a string, empty when it has none."
  (or (cdr (assoc name (drawing-properties drawing) :test #'string-equal)) ""))

(defun (setf drawing-property) (value drawing name)
  (setf (drawing-properties drawing)
        (append (remove name (drawing-properties drawing) :key #'car :test #'string-equal)
                (and (string/= "" value) (list (cons (string-upcase name) value)))))
  value)

(defun %load-drawing-property (drawing name value)
  "Take VALUE when the header variable NAME is one of the properties of DRAWING; else NIL."
  (cond ((member name *drawing-property-names* :test #'string-equal)
         (setf (drawing-property drawing name) (if (stringp value) value ""))
         t)
        ((string-equal name "CUSTOMPROPERTYTAG")
         (setf (drawing-custom-properties drawing)
               (append (drawing-custom-properties drawing) (list (list value ""))))
         t)
        ((string-equal name "CUSTOMPROPERTY")
         (let ((entry (first (last (drawing-custom-properties drawing)))))
           (when entry (setf (second entry) value)))
         t)))

(defun dxf-load-header (drawing body)
  "Populate DRAWING's header variables (and handle-seed) from a
HEADER section body: a sequence of (9 . \"$NAME\") followed by the
variable's value group(s)."
  (let ((groups (dxf-split-objects (dxf-coalesce-points body) '(9))))
    (dolist (group groups)
      (let* ((name (string-left-trim "$" (cdr (first group))))
             (value-pair (second group)))
        (when value-pair
          (let* ((code (car value-pair))
                 (raw (cdr value-pair))
                 ;; DXF-HEADER-PAIR does the contrary
                 (value (cond ((and (eql code 50) (realp raw)) (dxf-degrees->radians raw))
                              ((and (eql code 62) (integerp raw))
                               (case raw
                                 (256 "BYLAYER")
                                 (0 "BYBLOCK")
                                 (t (princ-to-string raw))))
                              (t raw))))
            (cond
              ((string-equal name "HANDSEED")
               (setf (drawing-handle-seed drawing)
                     (handle->integer value)))
              ((string-equal name "ACADVER")
               (setf (drawing-version drawing)
                     (intern (string-upcase value) "KEYWORD")))
              ((%load-drawing-property drawing name value))
              (t
               (when (string-equal name "DWGCODEPAGE") 
                 (setf value (if (code-page-p value) (string-upcase value) +default-code-page+)
                       (drawing-codepage drawing) value))
               (ensure-drawing-variable
                drawing name
                :kind (case (if (stringp value) :string (dxf-code-type code))
                        (:string (if (consp value) :point :string))
                        (:integer :integer)
                        (:double (if (consp value) :point :real)))
                :value value)))))))))

;; The name that our library gives the styles without one on the way from a DWG file (name_shape_files in clal_dwg.c).
(defparameter +shape-file-prefix+ "CLAL-SHAPE-FILE-")

(defun dxf-load-tables (drawing body)
  ;; The TABLES body is a flat sequence of 0-started objects: a
  ;; (0 . "TABLE") header (carrying 2 KINDNAME), then the record
  ;; objects of that kind, then (0 . "ENDTAB"), repeating. Walk them
  ;; linearly, tracking the current table kind.
  (let ((current-kind nil))
    (dolist (group (dxf-split-objects (dxf-coalesce-points body) '(0)))
      (let* ((head (first group))
             (tag (and (= (car head) 0) (cdr head))))
        (cond
          ((string-equal tag "TABLE")
           (let ((name-pair (find 2 (rest group) :key #'car)))
             (setf current-kind (and name-pair (dxf-table-kind (cdr name-pair))))))
          ((string-equal tag "ENDTAB")
           (setf current-kind nil))
          (current-kind
           (let ((rname (cdr (find 2 group :key #'car))))
             (when (and rname (eq current-kind :style) (eql 0 (search +shape-file-prefix+ rname)))
               (setf rname "" group (substitute-if (cons 2 "") (lambda (pair) (eql 2 (car pair))) group :count 1)))
             (when rname
               (add-table-record
                drawing
                (make-symbol-table-record
                 :kind current-kind :name rname
                 ;; Degrees -> radians (VPORT, VIEW, STYLE angles).
                 :data (dxf-entity-from-file group)))))))))))

(defun dxf-load-entities (drawing body &optional block)
  "Add the entities in a flat BODY (the ENTITIES section, or the entity
run inside a block) to DRAWING, owned by BLOCK (NIL = model space)."
  (dolist (entity (dxf-split-objects (dxf-coalesce-points body) '(0)))
    (let ((handle-pair (find 5 entity :key #'car)))
      (add-entity drawing (dxf-entity-from-file entity)
                  :handle (and handle-pair (cdr handle-pair))
                  :block (or block (%paper-space-of drawing entity))))))

(defun %owner-of (groups)
  "The group 330 of GROUPS, of a file, that says the owner: not one of those in braces, as the reactors are, nor of a class."
  (let ((bracep nil))
    (loop for (code . value) in groups
          do (case code
               (102 (setf bracep (and (stringp value) (string= "{" value :end2 (min 1 (length value))))))
               (100 (return nil))
               (330 (unless bracep (return value)))))))

(defun %paper-space-of (drawing groups)
  "The paper space that has the entity GROUPS of the ENTITIES section, NIL for the model: its 67 says so. The files of
release 12 have no owners, and that of a vertex or of an attribute is its polyline or its insert."
  (when (eql 1 (cdr (assoc 67 groups)))
    (let* ((owner (%owner-of groups)) (record (and (stringp owner) (find-table-record-by-handle drawing owner))))
      (if (and record (eq :block-record (symbol-table-record-kind record))
               (not (string-equal "*Model_Space" (symbol-table-record-name record))))
          (symbol-table-record-name record)
          "*Paper_Space"))))

(defun dxf-load-blocks (drawing body)
  "Load BLOCK definitions. The BLOCKS body is a flat run of 0-started
objects: (0 . \"BLOCK\") header, the block's owned entities, then
(0 . \"ENDBLK\"), repeating. The header is registered with ADD-BLOCK;
the entities are added with their :block owner set."
  (let ((current-block nil))
    (dolist (group (dxf-split-objects (dxf-coalesce-points body) '(0)))
      (let* ((head (first group))
             (tag (and (= (car head) 0) (cdr head))))
        (cond
          ((string-equal tag "BLOCK")
           (let ((name (cdr (find 2 group :key #'car))))
             ;; as release 12 calls them
             (setf name (cond ((equalp name "$MODEL_SPACE") "*Model_Space") ((equalp name "$PAPER_SPACE") "*Paper_Space") (t name))
                   group (loop for pair in group
                               collect (if (and (member (car pair) '(2 3)) (stringp name) (stringp (cdr pair))
                                                (string= "$" (cdr pair) :end2 (min 1 (length (cdr pair)))) (char= #\* (char name 0)))
                                           (cons (car pair) name)
                                           pair))
                   current-block name)
             (when name (add-block drawing name (dxf-fold-xdata group)))))
          ((string-equal tag "ENDBLK")
           (setf current-block nil))
          (current-block
           (let ((handle-pair (find 5 group :key #'car)))
             (add-entity drawing (dxf-entity-from-file group)
                         :handle (and handle-pair (cdr handle-pair))
                         :block current-block))))))))

(defun dxf-object-handle (obj)
  (cdr (find 5 obj :key #'car)))

(defun dxf-dictionary-object-p (obj)
  (and obj (consp (first obj)) (= (car (first obj)) 0)
       (string-equal (cdr (first obj)) "DICTIONARY")))

(defun dxf-load-objects (drawing body)
  "Load the OBJECTS section. The root DICTIONARY is rebuilt into the
drawing's named-object-dictionary tree, following (3 key)(350|360
handle) links: a link to another DICTIONARY nests a sub-dictionary; a
link to any other object keeps the handle string. Every non-dictionary
object (xrecords and the rest) is stored in DRAWING-OBJECTS by handle so
the section round-trips losslessly."
  (let* ((objs (dxf-split-objects (dxf-coalesce-points body) '(0)))
         (by-handle (make-hash-table :test #'equalp))
         (visited (make-hash-table :test #'equalp))
         (root nil))
    (dolist (obj objs)
      (let ((h (dxf-object-handle obj)))
        (when h (setf (gethash h by-handle) obj)))
      (when (and (null root) (dxf-dictionary-object-p obj))
        (setf root obj)))
    (labels ((build (obj)
               (let ((d (make-dictionary)) (pending nil)
                     (h (dxf-object-handle obj)))
                 (when h (setf (gethash h visited) t))
                 (dolist (pair (rest obj))
                   (case (car pair)
                     (3 (setf pending (cdr pair)))
                     ((350 360)
                      (when pending
                        (let* ((target-handle (cdr pair))
                               (target (gethash target-handle by-handle)))
                          (if (and (dxf-dictionary-object-p target)
                                   (not (gethash target-handle visited)))
                              (dictionary-put d pending (build target))
                              (dictionary-put d pending target-handle)))
                        (setf pending nil)))))
                 d)))
      (when root
        (setf (drawing-named-object-dictionary drawing) (build root))))
    ;; Store every non-dictionary object for lossless round-trip.
    (dolist (obj objs)
      (let ((h (dxf-object-handle obj)))
        (when (and h (not (dxf-dictionary-object-p obj)))
          (add-object drawing h obj))))
    ;; ... and every object, dictionaries included, as a handle-addressed
    ;; object -- what (namedobjdict) / entget / dictsearch reach and the
    ;; writer writes back (deferred-nod-default-contents, item 4). The root
    ;; is the section's first dictionary.
    (dolist (obj objs)
      (let ((h (dxf-object-handle obj)))
        (when (and h (not (find-entity drawing h :include-deleted t)))
          (add-entity drawing (dxf-entity-from-file obj) :handle h :object-p t))))
    (when root
      (let ((h (dxf-object-handle root)))
        (when (and h (find-entity drawing h))
          (setf (drawing-root-dictionary-handle drawing)
                (entity-handle-id (find-entity drawing h))))))))

(defun dxf-build-drawing (typed-pairs)
  "Build a DRAWING from a flat list of (CODE . TYPED-VALUE) pairs,
whatever tokeniser (ASCII or binary) produced them."
  (let ((drawing (make-drawing))
        (sections (dxf-section-bodies typed-pairs)))
    (flet ((section (name) (cdr (assoc name sections :test #'string-equal))))
      (let ((b (section "HEADER")))   (when b (dxf-load-header   drawing b)))
      (setf (drawing-classes drawing) (dxf-split-objects (section "CLASSES") '(0)))
      (let ((b (section "TABLES")))   (when b (dxf-load-tables   drawing b)))
      (let ((b (section "BLOCKS")))   (when b (dxf-load-blocks   drawing b)))
      (let ((b (section "ENTITIES"))) (when b (dxf-load-entities drawing b)))
      (let ((b (section "OBJECTS")))  (when b (dxf-load-objects  drawing b)))
      (%load-acis-data drawing (section "ACDSDATA"))
      (map-entities (lambda (entity)
                      (case (entity-handle-kind entity)
                        (:mtext (setf (entity-handle-data entity) (with-one-text (entity-handle-data entity))))
                        (:viewport (setf (entity-handle-data entity)
                                         (funcall '%viewport-from-view drawing (entity-handle-data entity))))))
                    drawing))
    drawing))

(defun dxf-read-drawing-from-stream (stream)
  "Parse an ASCII DXF STREAM into a fresh DRAWING."
  (dxf-build-drawing (dxf-read-typed-pairs stream)))

;;; --- Writer: pluggable pair emitter -----------------------------
;;;
;;; The structural writers below emit *every* group pair — including
;;; the (0 . "SECTION") / (2 . name) markers — through DXF-EMIT, which
;;; dispatches to the format-specific emitter bound in *DXF-EMIT-PAIR*.
;;; ASCII and binary therefore share all of the section / table / block
;;; / entity / object structure; only the per-pair encoding differs.

(defvar *dxf-out* nil  "Stream the current writer emits to.")
(defvar *dxf-emit-pair* nil  "Function (stream code value) for one pair.")

(declaim (inline dxf-emit))
(defun dxf-emit (code value)
  (funcall *dxf-emit-pair* *dxf-out* code value))

(defun dxf-format-double (x)
  "Print a double in DXF's plain decimal style (fixed-point, no
exponent marker)."
  (let ((*read-default-float-format* 'double-float))
    (if (and (realp x) (>= (abs x) 1d16))
        ;; as the products write it; ~F would give all the digits
        (loop for exponent from 16
              for digits = (coerce (/ (rational x) (expt 10 exponent)) 'double-float)
              when (< (abs digits) 10)
                return (format nil "~,15FE+~2,'0D" digits exponent))
        (format nil "~F" (coerce x 'double-float)))))

(defun dxf-ascii-emit-pair (stream code value)
  (format stream "~D~%" code)
  (ecase (dxf-code-type code)
    (:string  (let ((text (dxf-text-for-file (princ-to-string value))))
                (format stream "~A~%" (if *dxf-output-page* (encode-code-page text *dxf-output-page*) text))))
    (:integer (format stream "~D~%" value))
    (:double  (format stream "~A~%" (dxf-format-double value)))))

(defun dxf-write-data-pair (pair)
  "Emit one entget-style PAIR, expanding a point value into its X/Y/Z
group codes."
  (let ((code (car pair)) (value (cdr pair)))
    (if (and (dxf-x-coordinate-code-p code)
             (consp value) (every #'numberp value))
        (loop for component in value
              for sub from code by 10
              do (dxf-emit sub (coerce component 'double-float)))
        (dxf-emit code value))))

(defvar *dxf-defaults-written* nil
  "True for a file that libredwg reads: it takes 0 for most of the groups that a DXF file may leave out, where a CAD takes the
default, so that these are written.")

(defparameter *dxf-defaults*
  '(("DIMSTYLE" "AC1012"
     (40 . 1d0) (41 . 0.18d0) (42 . 0.0625d0) (43 . 0.38d0) (44 . 0.18d0) (140 . 0.18d0) (141 . 0.09d0) (143 . 25.4d0) (144 . 1d0)
     (146 . 1d0) (147 . 0.09d0) (73 . 1) (74 . 1) (171 . 2) (271 . 4) (272 . 4) (273 . 2) (274 . 2) (283 . 1))
    ("DIMSTYLE" "AC1015" (277 . 2) (278 . 46) (289 . 3) (371 . -2) (372 . -2))
    ("DIMSTYLE" "AC1021" (49 . 1d0) (50 . 45d0))
    ("VPORT" "AC1015" (110 0d0 0d0 0d0) (111 1d0 0d0 0d0) (112 0d0 1d0 0d0))
    ("VIEWPORT" "AC1015" (110 0d0 0d0 0d0) (111 1d0 0d0 0d0) (112 0d0 1d0 0d0))
    ("MTEXT" "AC1012" (71 . 1) (72 . 1)))
  "The groups with a default that is not 0 and what they are then: the kind, the first format that has them, and they.")

(defun %attribute-for-file (data)
  "The groups DATA of an attribute as in a file, which has several lines from the format of 2018 on; an older one has their
text in one line, where the products write an attribute for each line."
  (multiple-value-bind (own lines) (attribute-parts data)
    (cond ((null lines) data)
          ((string< (%dxf-acadver-string (or *dxf-output-version* :ac1032)) "AC1032")
           (substitute (cons 1 (plain-mtext (or (cdr (assoc 1 (member 101 lines :key #'%dxf-code))) ""))) 1 own :key #'%dxf-code))
          (t (let ((unwritten (if *dxf-defaults-written* '(50) '(42 43 50))))
               (joined-attribute own (remove-if (lambda (pair) (or (member (%dxf-code pair) unwritten) (equal pair '(75 . 0)))) lines)))))))

(defun %with-dxf-defaults (pairs)
  "PAIRS with the groups of *DXF-DEFAULTS* that they lack, behind the last subclass marker before any embedded object."
  (let* ((kind (cdr (find-if (lambda (pair) (and (consp pair) (eql 0 (car pair)))) pairs)))
         (version (%dxf-acadver-string *dxf-output-version*))
         (own (subseq pairs 0 (position-if (lambda (pair) (and (consp pair) (eql 101 (car pair)))) pairs)))
         (more (loop for (name since . groups) in *dxf-defaults*
                     when (and (equal name kind) (string<= since version))
                       append (remove-if (lambda (group) (find-if (lambda (pair) (and (consp pair) (eql (car group) (car pair)))) own))
                                         groups)))
         (at (and more (position-if (lambda (pair) (and (consp pair) (eql 100 (car pair)))) own :from-end t))))
    (cond ((null more) pairs)
          (at (append (subseq pairs 0 (1+ at)) more (subseq pairs (1+ at))))
          (t (append pairs more)))))

(defun dxf-write-object (pairs)
  "Emit one object's PAIRS; its (-3 ...) XData cell, wherever the pairs
come from (entity, table record, block header, object), is written as
the file's flat 1001 run (DXF-EXPAND-XDATA)."
  (dolist (pair (dxf-expand-xdata (if *dxf-defaults-written* (%with-dxf-defaults pairs) pairs)))
    (when (consp pair) (dxf-write-data-pair pair))))

(defun dxf-write-section (name body-thunk)
  (dxf-emit 0 "SECTION")
  (dxf-emit 2 name)
  (funcall body-thunk)
  (dxf-emit 0 "ENDSEC"))

(defparameter +dxf-acadver-versions+
  '(:ac1004 :ac1006 :ac1009 :ac1012 :ac1014 :ac1015 :ac1018 :ac1021 :ac1024
    :ac1027 :ac1032)
  "The DXF $ACADVER version keywords the writer accepts (R9 .. R2018). The
keyword name is the literal $ACADVER string, e.g. :ac1032 -> \"AC1032\".")

(defun %dxf-acadver-string (version)
  "The $ACADVER string for VERSION: an accepted version keyword's name, a
string used as-is (upcased), or the R2013 default (\"AC1027\") otherwise."
  (cond
    ((and (keywordp version) (member version +dxf-acadver-versions+))
     (string-upcase (symbol-name version)))
    ((stringp version) (string-upcase version))
    (t "AC1027")))

(defparameter *dxf-header-variables*
  '((90 "ACADMAINTVER")
    (3 "DWGCODEPAGE")
    (1 "DIMBLK" "DIMPOST" "DIMAPOST" "DIMBLK1" "DIMBLK2" "DIMLDRBLK" "MENU"
     "HYPERLINKBASE" "STYLESHEET" "PROJECTNAME")
    (160 "REQUIREDVERSIONS")
    ((10 3) "INSBASE" "EXTMIN" "EXTMAX" "UCSORG" "UCSXDIR" "UCSYDIR" "UCSORGTOP"
     "UCSORGBOTTOM" "UCSORGLEFT" "UCSORGRIGHT" "UCSORGFRONT" "UCSORGBACK" "PUCSORG"
     "PUCSXDIR" "PUCSYDIR" "PUCSORGTOP" "PUCSORGBOTTOM" "PUCSORGLEFT" "PUCSORGRIGHT"
     "PUCSORGFRONT" "PUCSORGBACK" "PINSBASE" "PEXTMIN" "PEXTMAX")
    ((10 2) "LIMMIN" "LIMMAX" "PLIMMIN" "PLIMMAX")
    (70 "ORTHOMODE" "REGENMODE" "FILLMODE" "QTEXTMODE" "MIRRTEXT" "ATTMODE" "DISPSILH"
     "DIMTOL" "DIMLIM" "DIMTIH" "DIMTOH" "DIMSE1" "DIMSE2" "DIMTAD" "DIMZIN" "DIMASO"
     "DIMSHO" "DIMALT" "DIMALTD" "DIMTOFL" "DIMTIX" "DIMSOXD" "DIMSAH" "DIMCLRD"
     "DIMCLRE" "DIMCLRT" "DIMJUST" "DIMSD1" "DIMSD2" "DIMTOLJ" "DIMTZIN" "DIMALTZ"
     "DIMALTTZ" "DIMUPT" "DIMDEC" "DIMTDEC" "DIMALTU" "DIMALTTD" "DIMAUNIT" "DIMADEC"
     "DIMAZIN" "DIMDSEP" "DIMATFIT" "DIMFRAC" "DIMLUNIT" "DIMLWD" "DIMLWE" "DIMTMOVE"
     "DIMFXLON" "DIMTFILL" "DIMTFILLCLR" "DIMARCSYM" "DIMTXTDIRECTION" "LUNITS" "LUPREC"
     "AUNITS" "AUPREC" "LIMCHECK" "SKPOLY" "USRTIMER" "ANGDIR" "PDMODE" "SPLFRAME"
     "SPLINETYPE" "SPLINESEGS" "SURFTAB1" "SURFTAB2" "SURFTYPE" "SURFU" "SURFV"
     "UCSORTHOVIEW" "PUCSORTHOVIEW" "USERI1" "USERI2" "USERI3" "USERI4" "USERI5"
     "WORLDVIEW" "SHADEDGE" "SHADEDIF" "TILEMODE" "MAXACTVP" "PLIMCHECK" "UNITMODE"
     "VISRETAIN" "PLINEGEN" "PSLTSCALE" "TREEDEPTH" "CMLJUST" "PROXYGRAPHICS"
     "MEASUREMENT" "INSUNITS" "OBSCOLOR" "INTERSECTIONCOLOR" "LOFTPARAM" "TIMEZONE")
    (40 "LTSCALE" "TEXTSIZE" "TRACEWID" "CELTSCALE" "DIMSCALE" "DIMASZ" "DIMEXO" "DIMDLI"
     "DIMRND" "DIMDLE" "DIMEXE" "DIMTP" "DIMTM" "DIMTXT" "DIMCEN" "DIMTSZ" "DIMALTF"
     "DIMLFAC" "DIMTVP" "DIMTFAC" "DIMGAP" "DIMALTRND" "DIMFXL" "DIMJOGANG" "SKETCHINC"
     "FILLETRAD" "ELEVATION" "PELEVATION" "THICKNESS" "CHAMFERA" "CHAMFERB" "CHAMFERC"
     "CHAMFERD" "TDCREATE" "TDUCREATE" "TDUPDATE" "TDUUPDATE" "TDINDWG" "TDUSRTIMER"
     "PDSIZE" "PLINEWID" "USERR1" "USERR2" "USERR3" "USERR4" "USERR5" "CMLSCALE"
     "PSVPSCALE" "LENSLENGTH" "CAMERAHEIGHT" "STEPSPERSEC" "STEPSIZE" "3DDWFPREC"
     "PSOLWIDTH" "PSOLHEIGHT" "LOFTANG1" "LOFTANG2" "LOFTMAG1" "LOFTMAG2" "LATITUDE"
     "LONGITUDE" "NORTHDIRECTION" "SHADOWPLANELOCATION")
    (7 "TEXTSTYLE" "DIMTXSTY")
    (8 "CLAYER")
    (6 "CELTYPE" "DIMLTYPE" "DIMLTEX1" "DIMLTEX2")
    (62 "CECOLOR" "INTERFERECOLOR")
    (2 "DIMSTYLE" "UCSBASE" "UCSNAME" "UCSORTHOREF" "PUCSBASE" "PUCSNAME" "PUCSORTHOREF"
     "CMLSTYLE" "FINGERPRINTGUID" "VERSIONGUID")
    (50 "ANGBASE")
    (370 "CELWEIGHT")
    (280 "ENDCAPS" "JOINSTYLE" "SORTENTS" "INDEXCTL" "HIDETEXT" "XCLIPFRAME" "HALOGAP"
     "OBSLTYPE" "INTERSECTIONDISPLAY" "DIMASSOC" "LOFTNORMALS" "LIGHTGLYPHDISPLAY"
     "TILEMODELIGHTSYNCH" "SOLIDHIST" "SHOWHIST" "DWFFRAME" "DGNFRAME" "CSHADOW")
    (290 "LWDISPLAY" "XEDIT" "PSTYLEMODE" "EXTNAMES" "OLESTARTUP" "CAMERADISPLAY"
     "REALWORLDSCALE")
    (380 "CEPSNTYPE")
    (347 "CMATERIAL")
    (345 "INTERFEREOBJVS")
    (346 "INTERFEREVPVS"))
  "The variables of a DXF header, by their group code -- or (10 N), a point of N
coordinates --, as AutoCAD 2022 and BricsCAD V26 write them.")

(defvar *dxf-header-codes*
  (let ((codes (make-hash-table :test #'equal)))
    (loop for (code . names) in *dxf-header-variables*
          do (dolist (name names) (setf (gethash name codes) code)))
    codes)
  "Name of a header variable -> its group code, as in *DXF-HEADER-VARIABLES*.")

(defun dxf-header-pair (name value)
  "The group of the header variable NAME for VALUE; NIL when it is not a variable of a
DXF header, or VALUE is not of its type: AutoCAD refuses a file where one is wrong."
  (let ((code (gethash (string-upcase name) *dxf-header-codes*)))
    (cond ((null code) nil)
          ;; a visual style is there by its handle, not by its name
          ((and (member code '(345 346 347)) (not (and (stringp value) (ignore-errors (parse-integer value :radix 16))))) nil)
          ((consp code)
           (let ((point (and (consp value) (every #'realp value) (<= 2 (length value) 3)
                             (append value (list 0d0)))))
             (and point (cons 10 (subseq point 0 (second code))))))
          (t (let ((value (cond ((eq value t) 1)
                                ;; GETVAR of UCSBASE is "." on BricsCAD for no UCS; AutoCAD opens no DWG file with a UCS of that name
                                ((and (member name '("UCSBASE" "PUCSBASE") :test #'string-equal) (equal value ".")) "")
                                ;; a colour is a number there, 256 when by layer
                                ((and (eql code 62) (stringp value))
                                 (cond ((string-equal value "BYLAYER") 256)
                                       ((string-equal value "BYBLOCK") 0)
                                       (t (ignore-errors (parse-integer value)))))
                                ;; the only angle: NORTHDIRECTION, 40, is in radians
                                ((and (eql code 50) (realp value))
                                 (dxf-radians->degrees value))
                                (t value))))
               (ecase (dxf-code-type code)
                 (:string (and (stringp value)
                               (or (< code 320) (string/= value ""))
                               (cons code value)))
                 (:integer (and (integerp value)
                                (or (not (<= 60 code 79)) (typep value '(signed-byte 16)))
                                (cons code value)))
                 (:double (and (realp value) (cons code value)))))))))

(defun %write-drawing-properties (drawing)
  "The properties of DRAWING, in the header of a file of 2013 or later: AutoCAD 2022 does not know them in one of 2010."
  (flet ((put (name value) (dxf-emit 9 (concatenate 'string "$" name)) (dxf-emit 1 value)))
    (loop for name in *drawing-property-names*
          for value = (drawing-property drawing name)
          unless (string= "" value) do (put name value))
    (loop for (key value) in (drawing-custom-properties drawing)
          do (put "CUSTOMPROPERTYTAG" key) (put "CUSTOMPROPERTY" value))))

(defun dxf-write-header (drawing)
  (dxf-write-section
   "HEADER"
   (lambda (&aux (version (%dxf-acadver-string (or *dxf-output-version* (drawing-version drawing)))))
     (dxf-emit 9 "$ACADVER")
     (dxf-emit 1 version)
     (dxf-emit 9 "$HANDSEED")
     (dxf-emit 5 (format nil "~X" (drawing-handle-seed drawing)))
     (when (and (plusp (length (drawing-codepage drawing))) (not (drawing-variable-cell drawing "DWGCODEPAGE")))
       (dxf-emit 9 "$DWGCODEPAGE")
       (dxf-emit 3 (%page-of-files drawing)))
     (when (string<= "AC1018" version) (%write-drawing-properties drawing))
     ;; In the header ACADVER is the version of the format, as a sysvar that of
     ;; the program, and the last one written wins: neither it nor HANDSEED is
     ;; written again (dwg-write-rejects-a-drawing-built-in-memory).
     (map-variables
      (lambda (cell)
        (let* ((name (sysvar-cell-name cell))
               (value (sysvar-cell-value cell))
               (pair (dxf-header-pair name
                                      (cond ((not (string-equal name "DWGCODEPAGE")) value)
                                            ;; the page of the file it was read from
                                            ((code-page-p (drawing-codepage drawing)) (%page-of-files drawing))
                                            ((or *dxf-output-page* (equal value "")) +default-code-page+)
                                            (t value)))))
          ;; a number of 32 bits only in the files of 2018
          (when (and pair (string-equal name "ACADMAINTVER") (string< version "AC1032"))
            (setf pair (and (typep (cdr pair) '(signed-byte 16)) (cons 70 (cdr pair)))))
          (when pair
            (dxf-emit 9 (format nil "$~A" (string-upcase name)))
            (dxf-write-data-pair pair))))
      drawing)
     (when (and *dxf-defaults-written* (string<= "AC1015" version))
       ;; the axes of the UCS, of which 0 is no value
       (loop for (name . pair) in '(("UCSXDIR" 10 1d0 0d0 0d0) ("UCSYDIR" 10 0d0 1d0 0d0)
                                    ("PUCSXDIR" 10 1d0 0d0 0d0) ("PUCSYDIR" 10 0d0 1d0 0d0))
             unless (drawing-variable-cell drawing name)
               do (dxf-emit 9 (concatenate 'string "$" name))
                  (dxf-write-data-pair pair))))))

(defun dxf-table-handles (drawing)
  "Kind -> the handle of its TABLE, an object clautolisp does not keep: that of a new
drawing, unless something of DRAWING has it."
  (loop for (kind nil handle) in *dxf-tables*
        collect (cons kind
                      (if (or (find-entity drawing handle)
                              (find-table-record-by-handle drawing handle)
                              (block-with-handle-p drawing handle))
                          (handle->string (allocate-handle drawing))
                          handle))))

(defun block-with-handle-p (drawing handle)
  (map-blocks (lambda (name header)
                (declare (ignore name))
                (when (equalp handle (cdr (assoc 5 header)))
                  (return-from block-with-handle-p t)))
              drawing)
  nil)

(defvar *dxf-added-applications* '()
  "(NAME . HANDLE) of the applications that the file being written has and the drawing has not.")

(defun dxf-write-tables (drawing)
  "Emit the TABLES section: all the tables, empty or not, as the CADs have them."
  (dxf-write-section
   "TABLES"
   (lambda ()
     (loop for (kind name nil class) in *dxf-tables*
           for handle = (cdr (assoc kind *dxf-table-handles*))
           for table = (gethash kind (drawing-tables drawing))
           do (dxf-emit 0 "TABLE")
              (dxf-emit 2 name)
              (dxf-emit 5 handle)
              (mapc #'dxf-write-data-pair (dxf-extension-dictionary-groups handle))
              (dxf-emit 330 "0")
              (dxf-emit 100 "AcDbSymbolTable")
              (dxf-emit 70 (+ (if table (hash-table-count table) 0) (if (eq kind :appid) (length *dxf-added-applications*) 0)))
              (when (eq kind :dimstyle)
                (dxf-emit 100 "AcDbDimStyleTable")
                (dxf-emit 71 0))
              (when table
                (maphash (lambda (key record)
                           (declare (ignore key))
                           ;; Radians -> degrees, on a copy; with the record's
                           ;; handle, so a reload gives it the same one.
                           (dxf-write-object
                            (dxf-entity-for-file
                             (dxf-linked-record-groups
                              kind
                              (dxf-record-groups (dxf-record-data record)
                                                 (dxf-record-handle record)
                                                 handle class
                                                 (symbol-table-record-name record))))))
                         table))
              (when (eq kind :appid)
                (loop for (name . record-handle) in *dxf-added-applications*
                      do (dxf-write-object (dxf-record-groups (list (cons 0 "APPID") (cons 2 name) (cons 70 0)) record-handle handle class name))))
              (dxf-emit 0 "ENDTAB")))))

(defun dxf-record-handle (record)
  (or (cdr (assoc 5 (symbol-table-record-data record)))
      (cdr (assoc 105 (symbol-table-record-data record)))
      (symbol-table-record-id record)))

(defun dxf-record-data (record)
  "The groups of RECORD for a file. A block made by a command or by ENTMAKE has those of
its BLOCK, but the table has BLOCK_RECORDs, whose 70 is the units: 0, none. AutoCAD refuses
a file with a dash of a linetype that has no kind, 74."
  (let ((data (symbol-table-record-data record)))
    (when (eq (symbol-table-record-kind record) :ltype)
      (setf data (loop for (pair next) on data
                       collect pair
                       when (and (eql 49 (car pair)) (not (eql 74 (car next)))) collect (cons 74 0))))
    (if (and (eq (symbol-table-record-kind record) :block-record)
             (equalp "BLOCK" (cdr (assoc 0 data))))
        (append (list (cons 0 "BLOCK_RECORD"))
                (remove 5 data :key #'car :test-not #'eql)
                (list (cons 100 "AcDbSymbolTableRecord")
                      (cons 100 "AcDbBlockTableRecord")
                      (cons 2 (symbol-table-record-name record))
                      (cons 70 0) (cons 280 1) (cons 281 0))
                ;; that the block is annotative
                (let ((mark (assoc "AcadAnnotative" (rest (assoc -3 (remove-if-not #'consp data))) :test #'equalp)))
                  (and mark (list (list -3 mark)))))
        (let ((zero (cons 0 (dxf-table-name (symbol-table-record-kind record)))))
          (if (assoc 0 data) data (cons zero data))))))

(defun dxf-ordered-entity-data (data)
  "Return DATA with its (0 . TYPE) pair first: a DXF entity must begin
with group code 0, but the drawing stores (5 . handle) first."
  (let ((zero (assoc 0 data)))
    (if zero (cons zero (remove zero data :test #'eq)) data)))

(defun dxf-owner-handle (drawing owner-name)
  "The handle of the BLOCK_RECORD named OWNER-NAME, allocating one if the
record has none, or NIL when there is no such record.

Every entity in a DXF belongs to a block record -- model space is the
record named \"*Model_Space\" -- and says so with group 330. libredwg
SILENTLY DROPS an entity that does not: a LINE written without it came
back from a DWG round trip as nothing at all, with rc 0
(dwg-round-trip-loses-entities). The 100 AcDbEntity / AcDbLine subclass
markers, by contrast, turned out not to matter.

A record with no handle gets one here: a DXF handle is not optional, and
a writer assigning the missing ones is what AutoCAD does too. That is why
this takes the DRAWING -- the seed lives there."
  (let ((record (find-table-record drawing :block-record owner-name)))
    (when record
      (let* ((data (symbol-table-record-data record))
             (existing (cdr (assoc 5 data))))
        (or existing
            ;; The record's own handle (ADD-TABLE-RECORD gives every record
            ;; one), so TBLOBJNAME, HANDENT and the file agree.
            (let ((handle (let ((id (symbol-table-record-id record)))
                            (if (stringp id)
                                id
                                (format nil "~X" (allocate-handle drawing)))))
                  (zero (assoc 0 data)))
              ;; AFTER the (0 . type) pair: a DXF object must begin with
              ;; its type marker, and a table record is written in the
              ;; order it is stored (only ENTITIES get reordered). Putting
              ;; the handle first emitted `5 <h>' before
              ;; `0 BLOCK_RECORD', which breaks the table.
              (setf (symbol-table-record-data record)
                    (if zero
                        (cons zero (cons (cons 5 handle)
                                         (remove zero data :test #'eq)))
                        (cons (cons 5 handle) data)))
              handle))))))

(defun dxf-entity-data-with-owner (drawing entity)
  "ENTITY's groups for a file (DXF-ENTITY-GROUPS), with its owner, group 330, when it has
none: its block, or the model space."
  (let* ((data (entity-handle-data entity))
         (block (entity-handle-block entity))
         (data (dxf-entity-groups
                (dxf-entity-for-file
                 (if (and block (string-equal block "*Paper_Space") (not (assoc 67 data)))
                     (append data (list (cons 67 1)))
                     data)))))
    ;; past its first class the 330 of an entity that is no part of another is no owner, but
    ;; one of the entities a hatch was made from
    (if (assoc 330 (if (member (cdr (assoc 0 data)) '("ATTRIB" "VERTEX" "SEQEND") :test #'equalp)
                       data
                       (ldiff data (member 100 data :key #'car))))
        data
        (let ((handle (dxf-owner-handle
                       drawing
                       (or (entity-handle-block entity) "*Model_Space"))))
          (if (null handle)
              data
              ;; before the first class
              (let ((at (or (position 100 data :key #'car) (length data))))
                (append (subseq data 0 at) (list (cons 330 handle)) (subseq data at))))))))

(defun %space-block-p (block)
  "Whether the entities of BLOCK, a name or NIL, go to the ENTITIES section: those of the
model space and of the paper space."
  (or (null block) (string-equal block "*Model_Space") (string-equal block "*Paper_Space")))

(defun dxf-write-entities (drawing)
  "Emit the ENTITIES section: the entities of the model space and those of the paper
space, which say so with 67. Those of a block are in BLOCKS."
  (dxf-write-section
   "ENTITIES"
   (lambda ()
     (map-entities (lambda (entity)
                     ;; the objects go to OBJECTS
                     (when (and (%space-block-p (entity-handle-block entity))
                                (graphical-entity-p entity) (not (left-out-p (entity-handle-id entity))))
                       (dxf-write-object
                        (dxf-entity-data-with-owner drawing entity))))
                   drawing))))

(defun dxf-block-names (drawing)
  "The blocks of DRAWING: those of the BLOCK_RECORD table, as each needs a BLOCK, then
those without a record."
  (let ((names '()))
    (map-table-records (lambda (record) (push (symbol-table-record-name record) names))
                       drawing :block-record)
    (map-blocks (lambda (name header)
                  (declare (ignore header))
                  (pushnew name names :test #'string-equal))
                drawing)
    (nreverse names)))

(defun dxf-block-groups (drawing name handle)
  "The groups of the BLOCK of the block NAME: its header, or what a CAD writes for a
block that has none, as *Model_Space, with HANDLE."
  (let* ((header (or (find-block drawing name)
                     (list (cons 0 "BLOCK") (cons 5 handle)
                           (cons 330 (dxf-owner-handle drawing name)))))
         (paperp (and (< 11 (length name)) (string-equal "*Paper_Space" name
                                                          :end2 (min 12 (length name)))))
         (missing (loop for (code . value)
                          in (list (cons 67 (and paperp 1)) (cons 2 name) (cons 70 0)
                                   (cons 10 (list 0d0 0d0 0d0)) (cons 3 name) (cons 1 ""))
                        when (and value (not (assoc code header)))
                          collect (cons code value))))
    (dxf-entity-groups (append header missing))))

(defun dxf-write-blocks (drawing)
  "Emit the BLOCKS section: for each block its BLOCK, then its entities, unless they are
those of a space, then its ENDBLK."
  (dxf-write-section
   "BLOCKS"
   (lambda ()
     (dolist (name (dxf-block-names drawing))
       (destructuring-bind (begin . end) (gethash name *dxf-block-handles*)
         (let ((block (dxf-block-groups drawing name begin)))
           (dxf-write-object block)
           (unless (%space-block-p name)
             (dolist (entity (block-entities drawing name))
               (when (and (graphical-entity-p entity) (not (left-out-p (entity-handle-id entity))))
                 ;; Same owner rule inside a block: the entity belongs to that
                 ;; block's record, and without group 330 libredwg drops it.
                 (dxf-write-object (dxf-entity-data-with-owner drawing entity)))))
           (dxf-emit 0 "ENDBLK")
           (dxf-emit 5 end)
           (let ((owner (dxf-owner-handle drawing name)))
             (when owner (dxf-emit 330 owner)))
           (dxf-emit 100 "AcDbEntity")
           (when (eql 1 (cdr (assoc 67 block))) (dxf-emit 67 1))
           (dxf-emit 8 (or (cdr (assoc 8 block)) "0"))
           (dxf-emit 100 "AcDbBlockEnd")))))))

(defun dxf-assign-dictionary-handles (drawing root)
  "A handle of DRAWING for each dictionary of the tree under ROOT, as an EQ table."
  (let ((handles (make-hash-table :test #'eq)))
    (labels ((assign (d)
               (unless (gethash d handles)
                 (setf (gethash d handles) (handle->string (allocate-handle drawing)))
                 (map-dictionary (lambda (k v)
                                   (declare (ignore k))
                                   (when (dictionary-p v) (assign v)))
                                 d))))
      (assign root))
    handles))

(defun dxf-emit-dictionary (handle owner entries)
  "A DICTIONARY with ENTRIES, a list of (KEY . HANDLE)."
  (dxf-emit 0 "DICTIONARY")
  (dxf-emit 5 handle)
  (dxf-emit 330 owner)
  (dxf-emit 100 "AcDbDictionary")
  (dxf-emit 281 1)
  (loop for (key . member) in entries
        do (dxf-emit 3 key)
           (dxf-emit 350 member)))

(defun dxf-write-dictionary-tree (dict handles owner)
  "Emit DICT, whose owner is OWNER, as a DICTIONARY object (using its assigned handle),
then its sub-dictionaries. Entry links: a sub-dictionary uses its assigned handle; any
other value is emitted as its handle string."
  (let ((entries '()))
    (map-dictionary
     (lambda (key value)
       (push (cons key (cond ((dictionary-p value) (gethash value handles))
                             ((stringp value) value)
                             (t (princ-to-string value))))
             entries))
     dict)
    (dxf-emit-dictionary (gethash dict handles) owner
                         (nreverse entries)))
  (map-dictionary (lambda (key value)
                    (declare (ignore key))
                    (when (dictionary-p value)
                      (dxf-write-dictionary-tree value handles (gethash dict handles))))
                  dict))

(defun dxf-added-entries ()
  "What the root dictionary of the file has and that of the drawing has not."
  (and (dxf-links-plot-styles *dxf-links*)
       (list (cons "ACAD_PLOTSTYLENAME" (dxf-links-plot-styles *dxf-links*)))))

(defun dxf-write-added-objects (root)
  "The dictionary of the plot styles and its Normal, for a drawing without them."
  (let ((dictionary (dxf-links-plot-styles *dxf-links*))
        (normal (dxf-links-plot-style *dxf-links*)))
    (when dictionary
      (dxf-emit 0 "ACDBDICTIONARYWDFLT")
      (dxf-emit 5 dictionary)
      (dxf-emit 330 root)
      (dxf-emit 100 "AcDbDictionary")
      (dxf-emit 281 1)
      (dxf-emit 3 "Normal")
      (dxf-emit 350 normal)
      (dxf-emit 100 "AcDbDictionaryWithDefault")
      (dxf-emit 340 normal)
      (dxf-emit 0 "ACDBPLACEHOLDER")
      (dxf-emit 5 normal)
      (dxf-emit 330 dictionary))))

;;; --- The formulas of tables -------------------------------------
;;;
;;; The table evaluates the formulas in its cells: in a file the option of such a FIELD, its group 91, is 0, and what it
;;; was, 63, is kept under a name. AutoCAD otherwise evaluates "A3*2" by itself, without the cells, and shows ########.

(defparameter +kept-field-option+ "ACAD_ROUNDTRIP_2008_FIELD_EVALOPTION")

(defun %table-formulas (drawing)
  "A table of the handles of the FIELDs that are formulas in cells of tables of DRAWING."
  (let ((found (make-hash-table :test #'equalp)))
    (do-entities (entity drawing)
      (let ((data (entity-handle-data entity)))
        (when (equalp "ACAD_TABLE" (cdr (assoc 0 data)))
          (loop for (code . handle) in (remove-if-not #'consp data)
                for field = (and (eql code 344) (stringp handle) (find-entity drawing handle))
                when field
                  do (loop for (code . child) in (entity-handle-data field)
                           when (and (eql code 360) (stringp child)) do (setf (gethash child found) t))))))
    found))

(defun %formula-for-file (data)
  "The groups DATA of a FIELD that is a formula in a table, as in a file."
  (let* ((option (assoc 91 data)) (facts (member 93 data :key #'car)))
    (if (and (equal "AcExpr" (cdr (assoc 1 data))) option facts (integerp (cdr option)) (plusp (cdr option))
             (not (rassoc +kept-field-option+ data :test #'equal)))
        (append (substitute (cons 91 0) option (ldiff data facts) :test #'eq)
                (list (cons 93 (1+ (cdr (first facts)))) (cons 6 +kept-field-option+) (cons 93 2) (cons 90 1) option
                      (cons 94 0) (cons 300 "") (cons 302 "") (cons 304 "ACVALUE_END"))
                (rest facts))
        data)))

(defun %formula-from-file (data)
  "The groups DATA of a FIELD with the option that its file kept under a name."
  (let* ((kept (member +kept-field-option+ data :key #'cdr :test #'equal))
         (end (and kept (member "ACVALUE_END" kept :key #'cdr :test #'equal)))
         (option (and end (assoc 91 (ldiff kept end))))
         (facts (member 93 data :key #'car)))
    (if (and option facts (tailp kept facts) (integerp (cdr (first facts))))
        (append (substitute option (assoc 91 data) (ldiff data facts) :test #'eq)
                (list (cons 93 (1- (cdr (first facts)))))
                (ldiff (rest facts) kept)
                (rest end))
        data)))

(defun %without-erased-in-order (drawing data)
  "The DATA of a SORTENTSTABLE without the entities of DRAWING that are erased, each 331 with the 5 after it."
  (if (equalp "SORTENTSTABLE" (cdr (assoc 0 data)))
      (loop while data
            for pair = (pop data)
            if (and (consp pair) (eql 331 (car pair)) (not (find-entity drawing (princ-to-string (cdr pair)))))
              do (when (eql 5 (car (first data))) (pop data))
            else collect pair)
      data))

(defun dxf-write-handle-addressed-objects (drawing)
  "Emit the OBJECTS section from the handle-addressed objects: the root
dictionary first (a reader takes the first DICTIONARY for the NOD), then
every other non-graphical object in creation order, each as stored (its
owner and entries are handles already); then the stored OBJECTS-section
objects no handle-addressed one replaced."
  (let* ((handle (drawing-root-dictionary-handle drawing))
         (root (find-entity drawing handle))
         (formulas (%table-formulas drawing)))
    (dxf-write-section
     "OBJECTS"
     (lambda ()
       (when root
         (dxf-write-object
          (append (dxf-object-groups (dxf-entity-for-file (entity-handle-data root)))
                  (loop for (key . member) in (dxf-added-entries)
                        collect (cons 3 key) collect (cons 350 member)))))
       (map-entities (lambda (entity)
                       (unless (or (eq entity root) (graphical-entity-p entity) (left-out-p (entity-handle-id entity)))
                         (let ((data (entity-handle-data entity)))
                           (when (gethash (entity-handle-id entity) formulas) (setf data (%formula-for-file data)))
                           (dxf-write-object
                            (dxf-object-groups (dxf-entity-for-file (%without-erased-in-order drawing data)))))))
                     drawing)
       (maphash (lambda (handle obj)
                  (unless (find-entity drawing handle :include-deleted t)
                    (dxf-write-object (dxf-object-groups obj))))
                (drawing-objects drawing))
       (dxf-write-added-objects handle)))))

(defun dxf-write-objects (drawing)
  "Emit the OBJECTS section: the handle-addressed objects when the drawing
has its root dictionary as one (DXF-WRITE-HANDLE-ADDRESSED-OBJECTS), else
the legacy named-object dictionary tree (handle-linked) followed by the
standalone non-graphical objects (xrecords)."
  (when (drawing-root-dictionary-handle drawing)
    (return-from dxf-write-objects (dxf-write-handle-addressed-objects drawing)))
  (when (dxf-links-dictionaries *dxf-links*)
    (dxf-write-section
     "OBJECTS"
     (lambda ()
       (dxf-write-dictionary-tree (drawing-named-object-dictionary drawing)
                                  (dxf-links-dictionaries *dxf-links*) "0")
       (maphash (lambda (handle obj)
                  (declare (ignore handle))
                  (dxf-write-object (dxf-object-groups obj)))
                (drawing-objects drawing))))))

(defun dxf-find-links (drawing)
  "The DXF-LINKS of DRAWING, the handles for what it has not allocated."
  (let* ((root (drawing-root-dictionary-handle drawing))
         (tree (drawing-named-object-dictionary drawing))
         (links (make-dxf-links
                 :dictionaries (and (null root)
                                    (or (plusp (hash-table-count (dictionary-entries tree)))
                                        (plusp (hash-table-count (drawing-objects drawing))))
                                    (dxf-assign-dictionary-handles drawing tree)))))
    (flet ((named (dictionary key)
             (let ((found (and root (dictionary-member-handle drawing root dictionary))))
               (and found (dictionary-member-handle drawing found key)))))
      (setf (dxf-links-plot-style links) (named "ACAD_PLOTSTYLENAME" "Normal")
            (dxf-links-material links) (named "ACAD_MATERIAL" "Global"))
      (unless (or (null root) (dxf-links-plot-style links))
        (setf (dxf-links-plot-styles links) (handle->string (allocate-handle drawing))
              (dxf-links-plot-style links) (handle->string (allocate-handle drawing)))))
    (map-entities (lambda (entity)
                    (let ((data (entity-handle-data entity)))
                      (when (equalp "DICTIONARY" (cdr (assoc 0 data)))
                        (let ((owner (cdr (assoc 330 data))))
                          (when (stringp owner)
                            (setf (gethash owner (dxf-links-extensions links))
                                  (entity-handle-id entity)))))))
                  drawing)
    links))

(defun dxf-complete-block-header (drawing name header)
  "HEADER with what libredwg needs in order to RECOGNISE a block: its own
handle, its block record as owner (330), and the AcDbEntity /
AcDbBlockBegin subclass markers. Pairs already present are left alone.

A resolving owner on the entity is necessary but not sufficient: with a
bare `(0 . BLOCK) (2 . name)' header -- which is what a drawing built in
this process has -- libredwg still drops every entity of that block, and
with the header below it keeps them. Measured both ways
(dwg-round-trip-loses-entities)."
  (let ((record-handle (dxf-owner-handle drawing name)))
    (if (or (null record-handle) (assoc 330 header))
        header
        (let* ((zero (assoc 0 header))
               (rest (remove zero header :test #'eq))
               (handle (or (cdr (assoc 5 header))
                           (format nil "~X" (allocate-handle drawing)))))
          (append (when zero (list zero))
                  (list (cons 5 handle)
                        (cons 330 record-handle)
                        (cons 100 "AcDbEntity")
                        (cons 8 (or (cdr (assoc 8 rest)) "0"))
                        (cons 100 "AcDbBlockBegin"))
                  (remove-if (lambda (pair) (member (car pair) '(5 8))) rest))))))

(defun dxf-ensure-write-handles (drawing)
  "Assign, BEFORE any section is written, the handles the later sections
must agree on: a handle on every block record an entity names as its
owner, and the identity pairs on every block header. The ENTITIES and
BLOCKS sections are written after TABLES, so a handle allocated while
writing them would name a record that had already gone out without it."
  (map-entities (lambda (entity)
                  (dxf-owner-handle drawing
                                    (or (entity-handle-block entity)
                                        "*Model_Space")))
                drawing)
  (let ((names '()))
    (map-blocks (lambda (name header) (declare (ignore header))
                  (push name names))
                drawing)
    (dolist (name names)
      (let ((header (find-block drawing name)))
        (when header
          (setf (gethash name (drawing-blocks drawing))
                (dxf-complete-block-header drawing name header))))))
  nil)

(defun dxf-write-drawing-body (drawing)
  "Write DRAWING: a file of release 12 or before has another form."
  (if (string<= (%dxf-acadver-string (or *dxf-output-version* (drawing-version drawing))) "AC1009")
      (funcall 'dxf-write-release-12 drawing)
      (%dxf-write-body drawing)))

(defun %dxf-write-body (drawing)
  (dxf-ensure-write-handles drawing)
  (let* ((*dxf-output-version* (or *dxf-output-version* (drawing-version drawing)))
         (*dxf-left-out* (left-out-objects drawing (%dxf-acadver-string *dxf-output-version*)))
         (*dxf-table-handles* (dxf-table-handles drawing))
         (*dxf-links* (dxf-find-links drawing))
         (*dxf-block-handles* (make-hash-table :test #'equalp))
         (*dxf-added-applications* (loop for name in (version-note-applications drawing (%dxf-acadver-string *dxf-output-version*))
                                         collect (cons name (handle->string (allocate-handle drawing))))))
    ;; before the header, which says what the next handle is
    (dolist (name (dxf-block-names drawing))
      (setf (gethash name *dxf-block-handles*)
            (cons (if (find-block drawing name) nil (handle->string (allocate-handle drawing)))
                  (handle->string (allocate-handle drawing)))))
    (dxf-write-sections drawing)))

(defun dxf-write-sections (drawing)
  (dxf-write-header drawing)
  ;; without them AutoCAD drops the objects of the less usual classes
  (let ((classes (append (drawing-classes drawing) (dxf-missing-classes drawing))))
    (when classes
      (dxf-write-section "CLASSES" (lambda () (dolist (class classes) (dxf-write-object (%class-for-file class)))))))
  (dxf-write-tables drawing)
  (dxf-write-blocks drawing)
  (dxf-write-entities drawing)
  (dxf-write-objects drawing)
  (when (%acis-in-section-p)
    (let ((bodies (%acis-bodies-of drawing)))
      (when bodies (dxf-write-section "ACDSDATA" (lambda () (dxf-write-object (acds-records bodies)))))))
  (dxf-emit 0 "EOF"))

(defun dxf-write-drawing-to-stream (drawing stream)
  "Write DRAWING to a character STREAM as ASCII DXF."
  (let ((*dxf-out* stream)
        (*dxf-emit-pair* #'dxf-ascii-emit-pair))
    (dxf-write-drawing-body drawing))
  drawing)

;;; --- Binary DXF -------------------------------------------------
;;;
;;; The R13+ binary DXF variant: a 22-byte sentinel, then group codes
;;; as 2-byte little-endian shorts and values encoded per the group
;;; code's type. Reader and writer here are mutually consistent and
;;; read/write that variant. (Binary extended-data chunks (310/1004)
;;; and non-ASCII codepage strings are out of scope; strings are
;;; treated as null-terminated Latin-1.)

(defparameter +dxf-binary-sentinel+ "AutoCAD Binary DXF")

(defun dxf-binary-value-kind (code)
  "Refine DXF-CODE-TYPE to a binary width: :string, :double, :bool
(1 byte), :int16, :int32 or :int64."
  (case (dxf-code-type code)
    (:string :string)
    (:double :double)
    (t (cond
         ((<= 290 code 299) :bool)
         ((<= 160 code 169) :int64)
         ((or (<= 90 code 99) (<= 420 code 429) (<= 440 code 459) (= code 1071))
          :int32)
         (t :int16)))))

(defun dxf-write-uint (stream value n)
  (dotimes (i n) (write-byte (ldb (byte 8 (* 8 i)) value) stream)))

(defun dxf-read-uint (stream n)
  (let ((v 0))
    (dotimes (i n v)
      (let ((b (read-byte stream nil :eof)))
        (when (eq b :eof) (return-from dxf-read-uint nil))
        (setf v (logior v (ash b (* 8 i))))))))

(defun dxf-sign-extend (v bits)
  (if (and v (logbitp (1- bits) v)) (- v (ash 1 bits)) v))

(defun %dxf-binary-text (string)
  "The bytes of STRING in a binary file: of 2007 or later, in UTF-8, as AutoCAD 2022 writes it; before, one for each
character, as its page has them."
  (if *dxf-output-page*
      (map 'list (lambda (char) (logand (char-code char) #xFF)) (encode-code-page string *dxf-output-page*))
      (loop for char across string
            for code = (char-code char)
            append (flet ((tail (shift) (logior #x80 (ldb (byte 6 shift) code))))
                     (cond ((< code #x80) (list code))
                           ((< code #x800) (list (logior #xC0 (ash code -6)) (tail 0)))
                           ((< code #x10000) (list (logior #xE0 (ash code -12)) (tail 6) (tail 0)))
                           (t (list (logior #xF0 (ash code -18)) (tail 12) (tail 6) (tail 0))))))))

(defun %dxf-utf-8-text (bytes)
  "The text that BYTES, a list, are in UTF-8, or NIL when they are not."
  (with-output-to-string (out)
    (loop while bytes
          do (let* ((first (pop bytes))
                    (count (cond ((< first #x80) 0) ((<= #xC2 first #xDF) 1) ((<= #xE0 first #xEF) 2)
                                 ((<= #xF0 first #xF4) 3) (t (return-from %dxf-utf-8-text nil))))
                    (code (if (zerop count) first (ldb (byte (- 6 count) 0) first))))
               (loop repeat count
                     do (unless (and bytes (= #x80 (logand #xC0 (first bytes)))) (return-from %dxf-utf-8-text nil))
                        (setf code (logior (ash code 6) (logand #x3F (pop bytes)))))
               (write-char (code-char code) out)))))

(defun %dxf-text-of-bytes (bytes)
  "The contrary of %DXF-BINARY-TEXT. A text of a file of 2007 that is not in UTF-8 has one byte for each character: so
clautolisp wrote them."
  (flet ((plain () (map 'string #'code-char bytes)))
    (if *dxf-code-page*
        (%text-in-code-page (plain))
        (%text-in-code-page (or (%dxf-utf-8-text bytes) (plain))))))

(defun dxf-binary-emit-pair (stream code value)
  (dxf-write-uint stream code 2)
  (ecase (dxf-binary-value-kind code)
    (:string (loop for byte in (%dxf-binary-text (string value)) do (write-byte byte stream))
             (write-byte 0 stream))
    (:double (dxf-write-uint stream (double->bits value) 8))
    (:bool   (write-byte (if (and value (not (eql value 0))) 1 0) stream))
    (:int16  (dxf-write-uint stream (ldb (byte 16 0) value) 2))
    (:int32  (dxf-write-uint stream (ldb (byte 32 0) value) 4))
    (:int64  (dxf-write-uint stream (ldb (byte 64 0) value) 8))))

(defun dxf-read-binary-string (stream)
  (%dxf-text-of-bytes (loop for b = (read-byte stream nil 0) until (eql b 0) collect b)))

(defun dxf-read-binary-pairs (stream)
  "Tokenise a binary DXF STREAM (sentinel already consumed) into a list
of (CODE . TYPED-VALUE) pairs."
  (let ((pairs '()) (*dxf-code-page* nil) (*dxf-new-file* nil) (oldp nil))
    (loop
      (let ((code (dxf-read-uint stream 2)))
        (when (null code) (return))
        (let ((value
               (ecase (dxf-binary-value-kind code)
                 (:string (dxf-read-binary-string stream))
                 (:double (bits->double (dxf-read-uint stream 8)))
                 (:bool   (read-byte stream nil 0))
                 (:int16  (dxf-sign-extend (dxf-read-uint stream 2) 16))
                 (:int32  (dxf-sign-extend (dxf-read-uint stream 4) 32))
                 (:int64  (dxf-sign-extend (dxf-read-uint stream 8) 64)))))
          (when (and (= code 1) (equalp '(9 . "$ACADVER") (first pairs)))
            (setf *dxf-new-file* (%dxf-utf-8-version-p value)
                  oldp (not *dxf-new-file*)
                  *dxf-code-page* (and oldp (code-page-named +default-code-page+))))
          (when (and oldp (= code 3) (equalp '(9 . "$DWGCODEPAGE") (first pairs)))
            (setf *dxf-code-page* (code-page-named value)))
          (unless (= code 999) (push (cons code value) pairs))
          (when (and (= code 0) (stringp value) (string-equal value "EOF"))
            (return)))))
    (nreverse pairs)))

(defun dxf-write-binary-drawing-to-stream (drawing stream)
  "Write DRAWING to a byte STREAM as R13+ binary DXF."
  (loop for c across +dxf-binary-sentinel+ do (write-byte (char-code c) stream))
  (write-byte 13 stream) (write-byte 10 stream)   ; CR LF
  (write-byte 26 stream) (write-byte 0 stream)    ; SUB NUL
  (let ((*dxf-out* stream)
        (*dxf-emit-pair* #'dxf-binary-emit-pair))
    (dxf-write-drawing-body drawing))
  drawing)

(defun dxf-read-binary-drawing-from-stream (stream)
  "Parse a binary DXF byte STREAM (positioned at the start) into a
DRAWING. Consumes and ignores the 22-byte sentinel."
  (dotimes (i 22) (read-byte stream nil :eof))
  (dxf-build-drawing (dxf-read-binary-pairs stream)))

(defun dxf-binary-file-p (source)
  "True if the file SOURCE begins with the binary DXF sentinel."
  (and (probe-file source)
       (with-open-file (s source :element-type '(unsigned-byte 8))
         (let* ((len (length +dxf-binary-sentinel+))
                (buf (make-array len :element-type '(unsigned-byte 8))))
           (and (= len (read-sequence buf s))
                (string= +dxf-binary-sentinel+ (map 'string #'code-char buf)))))))

;;; --- Codec registration -----------------------------------------

;;; An ASCII DXF of AC1021 (2007) or later is UTF-8. Before AC1021 its
;;; texts are in a code page (code-pages.lisp): such a file is read and
;;; written as ISO-8859-1, a character for each byte, and its texts are
;;; decoded one by one, as the second byte of a pair may be a backslash.
(defparameter +dxf-external-format+ :iso-8859-1
  "The external format of an ASCII DXF before AC1021: its bytes.")

(defun %dxf-utf-8-version-p (acadver)
  "True when ACADVER (a $ACADVER string such as \"AC1027\") is AC1021 or
later, the versions whose ASCII DXF is UTF-8."
  (let ((number (and (stringp acadver) (> (length acadver) 2)
                     (string-equal "AC" acadver :end2 2)
                     (parse-integer acadver :start 2 :junk-allowed t))))
    (and number (>= number 1021))))

(defun %dxf-sniff-header (source)
  "The $ACADVER and the $DWGCODEPAGE of the ASCII DXF SOURCE, NIL for one that the head of its header does not give."
  (with-open-file (s source :external-format +dxf-external-format+)
    (flet ((next () (let ((line (read-line s nil nil))) (and line (string-trim '(#\Space #\Tab #\Return) line)))))
      (loop with version = nil and page = nil
            repeat 2000
            for text = (next)
            until (or (null text) (string-equal text "ENDSEC") (and version page))
            do (cond ((string-equal text "$ACADVER") (next) (setf version (next)))
                     ((string-equal text "$DWGCODEPAGE") (next) (setf page (next))))
            finally (return (values version page))))))

(defun %dxf-valid-utf-8-p (source)
  "True when the bytes of SOURCE are well-formed UTF-8. Checked on the bytes
rather than by catching a decoding error: CCL's UTF-8 decoder substitutes
U+FFFD for a bad byte where SBCL's signals."
  (with-open-file (s source :element-type '(unsigned-byte 8))
    (let ((pending 0))                  ; continuation bytes still expected
      (loop for b = (read-byte s nil nil)
            while b
            do (cond ((plusp pending)
                      (if (= (logand b #xC0) #x80)
                          (decf pending)
                          (return-from %dxf-valid-utf-8-p nil)))
                     ((< b #x80))
                     ((<= #xC2 b #xDF) (setf pending 1))
                     ((<= #xE0 b #xEF) (setf pending 2))
                     ((<= #xF0 b #xF4) (setf pending 3))
                     (t (return-from %dxf-valid-utf-8-p nil))))
      (zerop pending))))

(defun %dxf-read-ascii (source external-format page)
  (let ((*dxf-code-page* page))
    (with-open-file (s source :external-format external-format)
      (dxf-read-drawing-from-stream s))))

(defun %dxf-complete-parts (drawing)
  "Give the vertices and attributes of DRAWING, and the SEQEND after them, the POLYLINE or INSERT they follow as their
owner, group 330, where the file names none, as those of release 12 do."
  (let ((head nil))
    (do-entities (entity drawing)
      (let* ((data (entity-handle-data entity)) (type (cdr (assoc 0 data))) (owner (cdr (assoc 330 data))))
        (cond ((member type '("POLYLINE" "INSERT") :test #'equalp) (setf head entity))
              ((not (member type '("VERTEX" "ATTRIB" "SEQEND") :test #'equalp))
               (when (graphical-entity-p entity) (setf head nil)))
              ((and head (not (and (stringp owner) (find-entity drawing owner))))
               (let* ((data (remove 330 data :key #'car :test #'eql))
                      (at (or (position-if-not (lambda (pair) (member (car pair) '(-1 0 5))) data) (length data))))
                 (setf (entity-handle-data entity)
                       (append (subseq data 0 at) (list (cons 330 (entity-handle-id head))) (subseq data at))))))
        (when (equalp type "SEQEND") (setf head nil))))))

(defun %dxf-complete-formulas (drawing)
  "Give the formulas in the tables of DRAWING the option that the file kept under a name."
  (do-entities (entity drawing)
    (let ((data (entity-handle-data entity)))
      (when (equalp "FIELD" (cdr (assoc 0 data)))
        (let ((formula (%formula-from-file data)))
          (unless (eq formula data) (setf (entity-handle-data entity) formula)))))))

(defun %dxf-complete-layers (drawing)
  "Make the layers that entities of DRAWING are on and that its table lacks: white, Continuous. Every drawing has 0 anyway."
  (do-entities (entity drawing)
    (let ((name (cdr (assoc 8 (entity-handle-data entity)))))
      (when (and (graphical-entity-p entity)
                 (stringp name) (not (member name '("" "0") :test #'string=))
                 (not (find-table-record drawing :layer name)))
        (add-table-record drawing
                          (make-symbol-table-record
                           :kind :layer :name name
                           :data (list (cons 0 "LAYER") (cons 2 name) (cons 70 0) (cons 62 7) (cons 6 "Continuous"))))))))

(defun dxf-read-drawing (source)
  "Read SOURCE as DXF, auto-detecting ASCII vs binary by its sentinel.
Sets DRAWING-FORMAT precisely (READ-DRAWING leaves it as set). An ASCII
DXF of AC1021 or later is read as UTF-8, an earlier one, or one that is
not valid UTF-8, in the code page it names, with its \\U+XXXX and
\\M+NXXXX decoded. What a short or old file leaves out is completed."
  (let ((drawing (%dxf-read-file source)))
    (%dxf-complete-parts drawing)
    (%dxf-complete-layers drawing)
    (%dxf-complete-formulas drawing)
    (when (and (zerop (length (drawing-codepage drawing))) (not (%dxf-utf-8-version-p (string (drawing-version drawing)))))
      (setf (drawing-codepage drawing) +default-code-page+))
    drawing))

(defun %dxf-read-file (source)
  (if (dxf-binary-file-p source)
      (let ((drawing (with-open-file (s source :element-type '(unsigned-byte 8))
                       (dxf-read-binary-drawing-from-stream s))))
        (setf (drawing-format drawing) :dxf-binary)
        drawing)
      (let ((drawing (multiple-value-bind (version page) (%dxf-sniff-header source)
                       (let ((*dxf-new-file* (%dxf-utf-8-version-p version)))
                         ;; AutoCAD 2022 refuses a new one that is not in UTF-8, BricsCAD V27 reads it in its page
                         (if (and *dxf-new-file* (%dxf-valid-utf-8-p source))
                             (%dxf-read-ascii source :utf-8 nil)
                             (%dxf-read-ascii source +dxf-external-format+ (code-page-named page)))))))
        (setf (drawing-format drawing) :dxf-ascii)
        drawing)))

(defun dxf-write-drawing (drawing destination &key version)
  "Write DRAWING to DESTINATION as ASCII DXF. VERSION (a $ACADVER keyword
such as :ac1032) sets the emitted $ACADVER; NIL uses the drawing's own
version, then the R2013 default. AC1021 and later are written as UTF-8,
earlier versions in the page of the drawing, ANSI_1252 without one, with
\\U+XXXX for the characters that it lacks."
  (let* ((*dxf-output-version* (or version (drawing-version drawing)))
         (utf-8 (%dxf-utf-8-version-p (%dxf-acadver-string *dxf-output-version*)))
         (*dxf-output-page* (and (not utf-8) (code-page-named (%page-of-files drawing)))))
    (with-open-file (stream destination :direction :output
                                        :if-exists :supersede
                                        :if-does-not-exist :create
                                        :external-format (if utf-8
                                                             :utf-8
                                                             +dxf-external-format+))
      (dxf-write-drawing-to-stream drawing stream))))

(defun dxf-write-binary-drawing (drawing destination &key version)
  "Write DRAWING to DESTINATION as Binary DXF. VERSION sets $ACADVER as in
DXF-WRITE-DRAWING."
  (let* ((*dxf-output-version* (or version (drawing-version drawing)))
         (*dxf-output-page* (and (not (%dxf-utf-8-version-p (%dxf-acadver-string *dxf-output-version*)))
                                 (code-page-named (%page-of-files drawing)))))
    (with-open-file (stream destination :direction :output
                                        :if-exists :supersede
                                        :if-does-not-exist :create
                                        :element-type '(unsigned-byte 8))
      (dxf-write-binary-drawing-to-stream drawing stream))))

(register-drawing-codec :dxf-ascii
                        :reader #'dxf-read-drawing
                        :writer #'dxf-write-drawing)

(register-drawing-codec :dxf-binary
                        :reader #'dxf-read-drawing
                        :writer #'dxf-write-binary-drawing)
