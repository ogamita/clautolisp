;;;; command-list.lisp -- what LIST and DBLIST write of the objects.
;;;; The lines, their order and their columns are those of AutoCAD 2022, measured in its core console
;;;; (probes/sunset/list-command-1.scr and -2.scr), which was a French one: the words are those of the English product.

(in-package #:clautolisp.cador)

(defvar *report-host* nil "The host whose objects are written.")

;;; --- Numbers and points -----------------------------------------------------------------------------------------------

(defun %length-text (value &optional (host *report-host*))
  "VALUE in the units LUNITS, LUPREC of the drawing."
  (let ((mode (%sysvar-value host "LUNITS" 2)) (precision (%sysvar-value host "LUPREC" 4)))
    (or (and (/= mode 2) (clautolisp.autolisp-host:linear-text value mode precision))
        (%fixed-text value precision))))

(defun %listed-angle (radians &optional (host *report-host*))
  "The angle RADIANS in the units AUNITS, AUPREC of the drawing."
  (let ((mode (%sysvar-value host "AUNITS" 0)) (precision (%sysvar-value host "AUPREC" 0)))
    (or (and (/= mode 0) (clautolisp.autolisp-host:angular-text radians mode precision))
        (let ((text (%fixed-text (* (mod radians (* 2 pi)) (/ 180 pi)) precision)))
          (if (eql 0 (search "360" text)) (%fixed-text 0 precision) text)))))

(defun %length-field (value &optional (width 9)) (format nil "~v@A" width (%length-text value)))
(defun %angle-field (value &optional (width 7)) (format nil "~v@A" width (%listed-angle value)))

(defun %point-field (point)
  (format nil "X=~A  Y=~A  Z=~A" (%length-field (first point)) (%length-field (second point)) (%length-field (third point))))

(defun %loose-point-field (point)
  (format nil "~{~A = ~9A~^, ~}" (loop for axis in '("X" "Y" "Z") for value in point
                                       collect axis collect (%length-text value))))

(defun %in-ucs (point) (%move-point (%frame-inverse (%ucs-frame *report-host*)) (%3d point)))
(defun %vector-in-ucs (vector) (%move-vector (%frame-inverse (%ucs-frame *report-host*)) (%3d vector)))

(defun %from-plane (data point)
  "POINT, in the plane of the entity DATA, in the UCS."
  (%in-ucs (%plane->world (%plane-axes (%vunit (%3d (%group data 210 '(0 0 1))))) (%3d point))))

(defun %angle-from-plane (data angle)
  "ANGLE, in the plane of the entity DATA, from the x axis of the UCS."
  (let ((way (%vector-in-ucs (%plane->world (%plane-axes (%vunit (%3d (%group data 210 '(0 0 1)))))
                                            (list (cos angle) (sin angle) 0.0d0)))))
    (atan (second way) (first way))))

(defun %say-point (label point) (%say "~24@A ~A" (concatenate 'string label " point,") (%point-field point)))
(defun %say-number (label value) (%say "~18@A~A" label (%length-field value 10)))
(defun %say-angle (label value) (%say "~24@A~A" label (%angle-field value)))
(defun %say-item (label value) (%say "~33@A ~A" (concatenate 'string label ":") value))

(defun %lies-in-ucs-p (data)
  "Whether the plane of the entity DATA is one of the plane XY of the UCS."
  (< (%vlen (%v- (%vector-in-ucs (%vunit (%3d (%group data 210 '(0 0 1))))) '(0 0 1))) 1d-9))

(defun %say-extrusion (data)
  (unless (%lies-in-ucs-p data)
    (%say "Extrusion direction relative to UCS:")
    (%say "~19T~A" (%point-field (%vector-in-ucs (%group data 210 '(0 0 1)))))))

;;; --- What every object has --------------------------------------------------------------------------------------------

(defparameter *listed-types*
  '(("INSERT" . "BLOCK REFERENCE") ("ATTRIB" . "ATTRIBUTE") ("ATTDEF" . "ATTRIBUTE DEFINITION")
    ("SEQEND" . "END SEQUENCE") ("3DFACE" . "3D FACE") ("ARC_DIMENSION" . "DIMENSION")
    ("LARGE_RADIAL_DIMENSION" . "DIMENSION"))
  "The types that LIST names otherwise than group 0.")

(defparameter *color-names* #("BYBLOCK" "red" "yellow" "green" "cyan" "blue" "magenta" "white"))

(defun %listed-color (index &optional true)
  "The colour INDEX, or the number TRUE of a true colour, as LIST writes it."
  (cond (true (format nil "~D,~D,~D" (ldb (byte 8 16) true) (ldb (byte 8 8) true) (ldb (byte 8 0) true)))
        ((eql index 0) "BYBLOCK")
        ((eql index 256) "BYLAYER")
        ((<= 1 index 7) (format nil "~D (~A)" index (aref *color-names* index)))
        (t (format nil "~D" index))))

(defun %listed-lineweight (value)
  (case value
    (-1 "BYLAYER") (-2 "BYBLOCK") (-3 "Default")
    (t (format nil "~A mm" (%fixed-text (/ value 100) 2)))))

(defun %listed-linetype (name)
  (if (member name '("ByLayer" "ByBlock") :test #'string-equal) (string-upcase name) name))

(defun %say-common (entity data)
  (let* ((type (string-upcase (%data-type-string data))) (paper (eql 1 (%group data 67 0)))
         (color (%group data 62 256)) (true (%group data 420)) (linetype (%com-string (%group data 6 "ByLayer")))
         (weight (%group data 370 -1)) (transparency (%group data 440)) (scale (%num (%group data 48 1)))
         (handle (string-downcase (princ-to-string (entity-handle-id entity)))))
    (let ((name (or (cdr (assoc type *listed-types* :test #'string=)) type)))
      (%say "~18T~vALayer: \"~A\"" (max 10 (+ 2 (length name))) name (%com-string (%group data 8 "0"))))
    (%say "~28TSpace: ~:[Model~;Paper~] space" paper)
    (when paper (%say "~27TLayout: ~A" (%com-string (or (%entity-layout-name entity) "Layout1"))))
    (when (or true (/= color 256) (string-not-equal linetype "ByLayer"))
      (%say "~19TColor: ~A    Linetype: \"~A\"" (%listed-color color true) (%listed-linetype linetype)))
    (when (/= weight -1) (%say "~19TLineWeight: ~A" (%listed-lineweight weight)))
    (when (and (integerp transparency) (logtest #x2000000 transparency))
      (%say "~19TTransparency: ~D" (round (* 100 (- 255 (logand 255 transparency))) 255)))
    (unless (= scale 1) (%say "Linetype scale = ~A" (%length-field scale)))
    (unless (or (zerop (%num (%group data 39 0))) (member type '("VIEWPORT" "DIMENSION") :test #'string=))
      (%say "~19TThickness = ~A" (%length-field (%group data 39))))
    (when (string= type "SEQEND") (%say "~20TMaterial: ByLayer"))
    (%say "~19THandle = ~A" handle)
    (loop for (name . group) in (%groups *report-host*)
          when (member entity (%group-entities *report-host* group)) do (%say "~19TGroup = ~A" name))))

(defun %listed-area (entity)
  "The area of ENTITY: that of its property, or of its curve closed by its chord; 0 when it is not known."
  (let ((row (%entity-property entity "Area")) (curve (ignore-errors (%curve-of *report-host* entity))))
    (or (and row (ignore-errors (%get-entity-property *report-host* entity row)))
        (and curve (logtest 8 (%group (entity-handle-data entity) 70 0)) (eq :polyline (entity-handle-kind entity))
             (%area-of-points (loop for param from 0 to (clautolisp.autolisp-host:curve-end-param curve)
                                    collect (%3d (clautolisp.autolisp-host:curve-point-at-param curve param)))))
        (and curve (ignore-errors (clautolisp.autolisp-host:curve-area curve)))
        0)))

(defun %listed-curve-length (entity)
  (let ((curve (ignore-errors (%curve-of *report-host* entity))))
    (if curve (%num (clautolisp.autolisp-host:curve-length curve)) 0)))

;;; --- The kinds of objects ---------------------------------------------------------------------------------------------

(defvar *listers* (make-hash-table :test 'equal) "Type -> the function of the entity and its groups that writes the rest.")

(defmacro define-lister (types (entity data) &body body)
  `(dolist (type ',types)
     (setf (gethash type *listers*) (lambda (,entity ,data) (declare (ignorable ,entity ,data)) ,@body))))

(define-lister ("LINE") (entity data)
  (let* ((from (%in-ucs (%group data 10))) (to (%in-ucs (%group data 11))) (way (%v- to from))
         (flat (%vlen (list (first way) (second way) 0))) (angle (atan (second way) (first way)))
         (same-height (< (abs (third way)) 1d-9)))
    (%say-point "from" from)
    (%say-point "to" to)
    (%say "~10T~:[In current UCS, ~;~]Length =~A~:[,  Angle in XY Plane =~A~;~]" same-height (%length-field flat)
          (< flat 1d-9) (%angle-field angle))
    (unless same-height
      (%say "~18T3D Length = ~A,  Angle from XY Plane =~A" (%length-field (%vlen way)) (%angle-field (atan (third way) flat))))
    (%say "~18TDelta X =~A, Delta Y =~A, Delta Z =~A" (%length-field (first way)) (%length-field (second way) 10)
          (%length-field (third way)))))

(define-lister ("CIRCLE") (entity data)
  (let ((radius (%num (%group data 40))))
    (%say-point "center" (%from-plane data (%group data 10)))
    (%say-number "radius" radius)
    (%say-extrusion data)
    (%say-number "circumference" (* 2 pi radius))
    (%say-number "area" (* pi radius radius))))

(define-lister ("ARC") (entity data)
  (let ((radius (%num (%group data 40))) (from (%num (%group data 50))) (to (%num (%group data 51))))
    (%say-point "center" (%from-plane data (%group data 10)))
    (%say-number "radius" radius)
    (%say-extrusion data)
    (%say "~24@A~A" "start angle" (%angle-field (if (%lies-in-ucs-p data) (%angle-from-plane data from) from)))
    (%say "~24@A~A" "end angle" (%angle-field (if (%lies-in-ucs-p data) (%angle-from-plane data to) to)))
    (%say-number "length" (* radius (mod (- to from) (* 2 pi))))))

(define-lister ("POINT") (entity data)
  (%say-point "at" (%in-ucs (%group data 10)))
  (%say-extrusion data))

(defun %say-annotative (entity &optional (column 8))
  (let ((scales (%annotation-scale-names *report-host* (entity-handle-data entity))))
    (%say "~vTAnnotative: ~:[No~;Yes~]" column scales)
    (when scales (%say "~vTAnnotative scale: ~{~A~^, ~}" column scales))))

(defun %say-style (entity data)
  (let* ((name (%com-string (%group data 7 "Standard"))) (record (cador-find-table-record *report-host* :style name))
         (font (or (%com-string (and record (cdr (assoc 3 (symbol-table-record-data record))))) "")))
    (%say "~13TStyle = \"~A\"" name)
    (%say-annotative entity)
    (when (member (string-upcase (%data-type-string data)) '("TEXT" "ATTRIB" "ATTDEF") :test #'string=)
      (let ((dot (position #\. font :from-end t)))
        (if (search ".tt" (string-downcase font))
            (%say "~13TTypeface = ~A" (subseq font 0 dot))
            (%say "~13TFont file = ~A" (if (eql dot (search ".shx" (string-downcase font))) (subseq font 0 dot) font)))))))

(defun %say-text-place (data vertical)
  "The points of a text, by its alignment (72 and VERTICAL)."
  (let ((across (%group data 72 0)) (insertion (%from-plane data (%group data 10)))
        (alignment (%from-plane data (%group data 11 '(0 0 0)))))
    (cond ((and (eql across 0) (eql vertical 0)) (%say-point "start" insertion))
          ((and (member across '(3 5)) (eql vertical 0))
           (%say-point (if (eql across 3) "aligned between" "fit between") insertion)
           (%say-point "and" alignment))
          (t (%say-point (if (eql vertical 0)
                             (case across (1 "center") (2 "end") (t "middle"))
                             (let ((up (aref #("" "bottom" "middle" "top") vertical)))
                               (cond ((and (eql across 1) (eql vertical 2)) "middle")
                                     (t (format nil "~A/~A" up (case across (0 "left") (1 "center") (t "right")))))))
                         alignment)))))

(defun %say-text-shape (data)
  (when (%lies-in-ucs-p data) (%say-angle "rotation angle" (%angle-from-plane data (%num (%group data 50 0)))))
  (%say "~18@A scale factor~A" "width" (%length-field (%group data 41 1) 10))
  (%say-angle "obliquing angle" (%num (%group data 51 0)))
  (%say-extrusion data))

(defun %flag-words (flags words &optional (none "normal"))
  (or (loop for (bit . word) in words when (logtest bit flags) collect word) (list none)))

(defun %say-generation (data)
  (%say "~18@A ~{~A~^  ~}" "generation" (%flag-words (%group data 71 0) '((2 . "backwards") (4 . "upside-down")))))

(define-lister ("TEXT") (entity data)
  (%say-style entity data)
  (%say-text-place data (%group data 73 0))
  (%say-number "height" (%group data 40))
  (%say "~18@A ~A" "text" (%com-string (%group data 1 "")))
  (%say-text-shape data)
  (%say-generation data))

(define-lister ("ATTRIB" "ATTDEF") (entity data)
  (let ((definition (string-equal "ATTDEF" (%data-type-string data))))
    (%say-style entity data)
    (%say-text-place data (%group data 74 0))
    (%say-number "height" (%group data 40))
    (%say "~18@A ~A" (if definition "default" "value") (%com-string (%group data 1 "")))
    (when definition (%say "~18@A ~A" "prompt" (%com-string (%group data 3 ""))))
    (%say "~18@A ~A" "tag" (%com-string (%group data 2 "")))
    (%say-text-shape data)
    (%say "~18@A ~{~A~^  ~}" "flags"
          (%flag-words (%group data 70 0) '((1 . "invisible") (2 . "constant") (4 . "verify") (8 . "preset"))))
    (%say-generation data)))

(define-lister ("MTEXT") (entity data)
  (let ((factor (%num (%group data 44 1))) (place (1- (%group data 71 1))))
    (%say-style entity data)
    (%say "Location:~28T~A" (%point-field (%in-ucs (%group data 10))))
    (%say "~25A~A" "Width:" (%length-field (%num (%group data 41 0))))
    (%say "Normal:~28T~A" (%point-field (%vector-in-ucs (%group data 210 '(0 0 1)))))
    (%say "~21A~A" "Rotation:" (%angle-field (let ((way (%vector-in-ucs (%text-direction-of data)))) (atan (second way) (first way)))))
    (%say "~25A~A" "Text height:" (%length-field (%group data 40)))
    (%say "Line spacing:    ~:[Multiple~;Exactly~] (~Ax = ~A)" (eql 2 (%group data 73 1)) (%rounded-text factor 6)
          (%length-field (* 5/3 factor (%num (%group data 40)))))
    (%say "Attachment:~28T~A~A" (aref #("Top" "Middle" "Bottom") (mod (floor place 3) 3)) (aref #("Left" "Center" "Right") (mod place 3)))
    (%say "Flow direction:~28T~A" (case (%group data 72 1) (1 "LeftToRight") (3 "TopToBottom") (t "ByStyle")))
    (%say "Contents:~28T~{~A~}" (mapcar #'%com-string (append (%group-values data 3) (%group-values data 1))))))

(defun %bulge-arc (from to bulge)
  "(values CENTRE RADIUS START END) of the arc of BULGE between two points of a plane."
  (let* ((way (%v- to from)) (height (third from)) (k (/ (- 1 (* bulge bulge)) (* 4 bulge)))
         (centre (list (+ (/ (+ (first from) (first to)) 2) (* -1 k (second way)))
                       (+ (/ (+ (second from) (second to)) 2) (* k (first way))) height)))
    (flet ((angle (point) (atan (- (second point) (second centre)) (- (first point) (first centre)))))
      (values centre (%vlen (%v- from centre)) (angle from) (angle to)))))

(defun %lwpolyline-corners (data)
  "The (POINT START-WIDTH END-WIDTH BULGE) of the vertices of an LWPOLYLINE."
  (let ((corners '()) (width (%num (%group data 43 0))) (height (%num (%group data 38 0))))
    (dolist (pair data (nreverse corners))
      (when (and (consp pair) (integerp (car pair)))
        (case (car pair)
          (10 (push (list (list (%num (second pair)) (%num (third pair)) height) width width 0.0d0) corners))
          (40 (when corners (setf (second (first corners)) (%num (cdr pair)))))
          (41 (when corners (setf (third (first corners)) (%num (cdr pair)))))
          (42 (when corners (setf (fourth (first corners)) (%num (cdr pair))))))))))

(define-lister ("LWPOLYLINE") (entity data)
  (let* ((corners (%lwpolyline-corners data)) (closed (logtest 1 (%group data 70 0)))
         (widths (loop for (nil from to) in corners collect from collect to))
         (same (every (lambda (width) (= width (first widths))) widths)))
    (%say "~18@A" (if closed "Closed" "Open"))
    (if same
        (%say-number "Constant width" (or (first widths) 0))
        (unless (zerop (%num (%group data 39 0))) (%say-number "Thickness" (%group data 39))))
    (%say-number "area" (%listed-area entity))
    (%say-number (if closed "perimeter" "length") (%listed-curve-length entity))
    (loop for ((point from to bulge) . more) on corners
          for next = (or (first (first more)) (and closed (first (first corners))))
          do (%say "~18@A  ~A" "at point" (%point-field (%from-plane data point)))
             (unless same
               (%say-number "starting width" from)
               (%say-number "ending width" to))
             (when (and next (/= bulge 0) (> (%vlen (%v- next point)) 1d-12))
               (multiple-value-bind (centre radius start end) (%bulge-arc point next bulge)
                 (%say-number "bulge" bulge)
                 (%say "~18@A  ~A" "center" (%point-field (%from-plane data centre)))
                 (%say-number "radius" radius)
                 (%say "~18@A~A" "start angle" (%angle-field start 10))
                 (%say "~18@A~A" "end angle" (%angle-field end 10)))))
    (%say-extrusion data)))

(defun %say-vertex (vertex next polyline)
  "The VERTEX of the POLYLINE, before the vertex NEXT."
  (let* ((data (entity-handle-data vertex)) (flags (%group polyline 70 0)) (point (%3d (%group data 10))))
    (%say-common vertex data)
    (cond
      ((logtest 88 flags)
       (%say "~12T~A" (cond ((logtest 8 flags) "space") ((logtest 16 flags) "mesh") (t "polyface")))
       (if (and (logtest 64 flags) (not (logtest 64 (%group data 70 0))))
           (%say "~24@A~{ ~D~}" "face" (loop for code from 71 to 74 for index = (%group data code) when index collect index))
           (%say-point "at" (%in-ucs point))))
      (t
       (let ((bulge (%num (%group data 42 0))))
         (%say-point "at" (%from-plane polyline point))
         (%say-number "starting width" (%num (%group data 40 (%group polyline 40 0))))
         (%say-number "ending width" (%num (%group data 41 (%group polyline 41 0))))
         (when (and next (/= bulge 0) (> (%vlen (%v- (%3d (%entity-group-value next 10)) point)) 1d-12))
           (multiple-value-bind (centre radius start end) (%bulge-arc point (%3d (%entity-group-value next 10)) bulge)
             (%say-number "bulge" bulge)
             (%say "~18@A ~A" "center" (%point-field (%from-plane polyline centre)))
             (%say-number "radius" radius)
             (%say "~18@A~A" "start angle" (%angle-field start))
             (%say "~18@A~A" "end angle" (%angle-field end)))))))))

(define-lister ("POLYLINE") (entity data)
  (let* ((flags (%group data 70 0)) (closed (logtest 1 flags)) (parts (%entity-parts *report-host* entity))
         (vertices (remove :vertex parts :key #'entity-handle-kind :test-not #'eq)))
    (cond
      ((logtest 16 flags) (%say "~19T~Dx~D mesh" (%group data 71 0) (%group data 72 0)))
      ((logtest 64 flags) (%say "~19Tpolyface mesh"))
      (t (%say "~18@A" (format nil "~:[Open~;Closed~]~:[~; space~]" closed (logtest 8 flags)))
         (unless (logtest 8 flags)
           (%say-number "Starting width" (%num (%group data 40 0)))
           (%say-number "Ending width" (%num (%group data 41 0))))
         (%say-number "area" (%listed-area entity))
         (%say-number (if closed "perimeter" "length") (%listed-curve-length entity))))
    (loop for (vertex next) on vertices
          do (%say-vertex vertex (or next (and closed (first vertices))) data))
    (%say-sequence-end parts)))

(defun %say-sequence-end (parts)
  (let ((end (find "SEQEND" parts :key (lambda (part) (%data-type-string (entity-handle-data part))) :test #'equalp)))
    (when end (%say-common end (entity-handle-data end)))))

(define-lister ("ELLIPSE") (entity data)
  (let* ((from (%num (%group data 41 0))) (to (%num (%group data 42 (* 2 pi)))) (ratio (%num (%group data 40)))
         (major (%3d (%group data 11))) (normal (%vunit (%3d (%group data 210 '(0 0 1)))))
         (minor (%v* ratio (%cross-product normal major))) (centre (%3d (%group data 10)))
         (whole (< (abs (- (abs (- to from)) (* 2 pi))) 1d-9)) (size (%vlen major)))
    (cond (whole (%say-item "Area" (%length-text (* pi size size ratio)))
                 (%say-item "Circumference" (%length-text (%listed-curve-length entity))))
          (t (%say-item "Length" (%length-text (%listed-curve-length entity)))))
    (%say-item "Center" (%loose-point-field (%in-ucs centre)))
    (%say-item "Major Axis" (%loose-point-field (%vector-in-ucs major)))
    (%say-item "Minor Axis" (%loose-point-field (%vector-in-ucs minor)))
    (unless whole
      (flet ((at (angle) (%v+ centre (%v+ (%v* (cos angle) major) (%v* (sin angle) minor))))
             (turn (angle) (%listed-angle (atan (* ratio (sin angle)) (cos angle)))))
        (%say-item "Start Point" (%loose-point-field (%in-ucs (at from))))
        (%say-item "End Point" (%loose-point-field (%in-ucs (at to))))
        (%say-item "Start Angle" (turn from))
        (%say-item "End Angle" (turn to))))
    (%say-item "Radius Ratio" (%length-text ratio))))

(defun %exponent-text (value)
  "VALUE as 1.0000E-10."
  (if (zerop value)
      (%length-text 0)
      (let* ((exponent (floor (log (abs value) 10))) (mantissa (/ (rational value) (expt 10 exponent))))
        (when (>= (abs mantissa) 199999/20000) (setf mantissa (/ mantissa 10)) (incf exponent))
        (when (< (abs mantissa) 1) (setf mantissa (* mantissa 10)) (decf exponent))
        (format nil "~AE~:[+~;-~]~2,'0D" (%fixed-text mantissa 4) (minusp exponent) (abs exponent)))))

(define-lister ("SPLINE") (entity data)
  (let ((flags (%group data 70 0)) (knots (%group-values data 40)) (points (%group-points data 10)) (fit (%group-points data 11))
        (weights (%group-values data 41)) (degree (%group data 71 3)))
    (flet ((points (label points &optional weights)
             (loop for point in points for first = t then nil
                   for text = (%loose-point-field (%in-ucs point))
                   do (if (and first label) (%say-item label text) (%say "~35T~A" text))
                      (when weights (%say "~35TWeight ~A" (%length-field (pop weights)))))))
      (%say-item "Length" (%length-text (%listed-curve-length entity)))
      (%say-item "Order" (1+ degree))
      (%say-item "Properties"
                 (format nil "~:[Non-Planar~;Planar~], ~:[Non-Rational~;Rational~], ~:[Non-Periodic~;Periodic~]~:[~;, Closed~]"
                         (logtest 24 flags) weights (logtest 2 flags) (logtest 1 flags)))
      (when knots
        (%say-item "Parametric Range" (format nil "Start~A" (%length-field (nth (min degree (1- (length knots))) knots))))
        (%say "~40@A~A" "End" (%length-field (nth (max 0 (- (length knots) degree 1)) knots))))
      (%say-item "Number of control points" (length points))
      (points "Control Points" points weights)
      (when fit
        (%say-item "Number of fit points" (length fit))
        (%say-item "User Data" "Fit Points")
        (points nil fit)
        (%say-item "Fit point tolerance" (%exponent-text (%num (%group data 44 0))))
        (loop for code in '(12 13) for label in '("Start Tangent" "End Tangent")
              for way = (%group data code)
              when way do (%say "~35T~A" label) (points nil (list (%vector-in-ucs way))))))))

(define-lister ("RAY" "XLINE") (entity data)
  (let ((way (%vector-in-ucs (%group data 11))))
    (%say "~19Tbase point, ~A" (%point-field (%in-ucs (%group data 10))))
    (%say "~19Tunit direction, ~A" (%point-field way))
    (%say "~19Tangle in XY plane =~A" (%angle-field (atan (second way) (first way)) 10))))

(define-lister ("SOLID" "TRACE") (entity data)
  (loop for code from 10 to 13 for label in '("from" "and" "to" "and")
        do (%say-point label (%from-plane data (%group data code (%group data 12)))))
  (%say-extrusion data))

(define-lister ("3DFACE") (entity data)
  (loop for code from 10 to 13 for label in '("first" "second" "third" "fourth")
        do (%say-point label (%in-ucs (%group data code (%group data 12))))))

(define-lister ("INSERT") (entity data)
  (let* ((name (%com-string (%group data 2 ""))) (columns (%group data 70 1)) (rows (%group data 71 1))
         (block-record (cador-find-table-record *report-host* :block-record name))
         (groups (and block-record (symbol-table-record-data block-record))))
    (%say "~6TBlock Name: \"~A\"" name)
    (%say-point "at" (%from-plane data (%group data 10)))
    (%say "X scale factor: ~A" (%length-field (%group data 41 1)))
    (%say "Y scale factor: ~A" (%length-field (%group data 42 1)))
    (%say "rotation angle:~A" (%angle-field (%angle-from-plane data (%num (%group data 50 0)))))
    (%say "Z scale factor: ~A" (%length-field (%group data 43 1)))
    (%say-extrusion data)
    (%say "Scale uniformly: ~:[No~;Yes~]" (eql 1 (cdr (assoc 281 groups))))
    (%say "Allow exploding: ~:[Yes~;No~]" (eql 0 (cdr (assoc 280 groups))))
    (when (%minsert-p entity)
      (%say "~18@A ~D" "# columns" columns)
      (%say "~18@A~A" "column spacing" (%length-field (%group data 44 0) 10))
      (%say "~18@A ~D" "# rows" rows)
      (%say "~18@A~A" "row spacing" (%length-field (%group data 45 0) 10)))
    (let ((parts (%entity-parts *report-host* entity)))
      (dolist (part parts)
        (when (string-equal "ATTRIB" (%data-type-string (entity-handle-data part))) (%say-object part)))
      (%say-sequence-end parts))))

(defparameter *switch-variables*
  '("DIMTOL" "DIMLIM" "DIMTIH" "DIMTOH" "DIMSE1" "DIMSE2" "DIMALT" "DIMTOFL" "DIMSAH" "DIMTIX" "DIMSOXD" "DIMSD1" "DIMSD2"
    "DIMUPT" "DIMFXLON")
  "The dimension variables that are On or Off.")

(defun %say-dimension-style (data)
  "The style of a dimension, a leader or a tolerance, with the variables set in the object."
  (%say "Dimension style: \"~A\"" (%com-string (%group data 3 "Standard")))
  (let ((rows (loop for (code . (group . value)) in (%dimension-overrides data)
                    for row = (find code *dimension-variables* :key #'second)
                    when row collect (list (first row) group value))))
    (when rows
      (%say "Dimension style overrides:")
      (loop for (name group value) in (sort rows #'string< :key #'first)
            do (%say " ~11A ~A" name
                     (cond ((member name *switch-variables* :test #'string=) (if (eql value 1) "On" "Off"))
                           ((eql 0 (search "DIMCLR" name)) (%listed-color value))
                           ((eql 0 (search "DIMLW" name)) (%listed-lineweight value))
                           ((eql group 1040) (%length-text (%num value)))
                           ((eql group 1005)
                            (or (%record-name-of-handle *report-host* (cond ((string= name "DIMTXSTY") :style)
                                                                            ((search "LT" name) :ltype)
                                                                            (t :block-record))
                                                        value)
                                ""))
                           (t (or (%com-string value) value))))))))

(defun %associative-dimension-p (host data)
  "Whether the extension dictionary of the dimension DATA says what it follows."
  (let ((dictionary (%data-extension-dictionary host data)))
    (and dictionary (%dictionary-entry host dictionary "ACAD_DIMASSOC") t)))

(define-lister ("DIMENSION" "ARC_DIMENSION" "LARGE_RADIAL_DIMENSION") (entity data)
  (let ((class (%dimension-class data)) (text (%com-string (%group data 1 ""))))
    (labels ((is (&rest names) (member class names :test #'equal))
             (at (code) (%point-field (%in-ucs (%group data code '(0 0 0)))))
             (point (label code) (%say "~A defining point: ~A" label (at code))))
      (%say "associative: ~:[no~;yes~]" (%associative-dimension-p *report-host* data))
      (let ((angle (mod (%num (%group data 50 0)) pi)))
        (cond
          ((is "AcDbRotatedDimension")
           (let ((flat (or (< angle 1d-9) (< (- pi angle) 1d-9))) (upright (< (abs (- angle (/ pi 2))) 1d-9)))
             (%say "type: ~A" (cond (flat "horizontal") (upright "vertical") (t "rotated")))
             (unless (or flat upright) (%say " rotation:~A" (%angle-field (%num (%group data 50 0)))))))
          (t (%say "type: ~A" (cond ((is "AcDbAlignedDimension") "aligned") ((is "AcDbRadialDimension") "radius")
                                    ((is "AcDbDiametricDimension") "diameter") ((is "AcDbRadialDimensionLarge") "jogged")
                                    ((is "AcDbOrdinateDimension") (if (logtest 64 (%group data 70 0)) "X-ordinate" "Y-ordinate"))
                                    ((is "AcDbArcDimension") "arc length") (t "angular"))))))
      (cond
        ((is "AcDbRotatedDimension" "AcDbAlignedDimension")
         (point "1st extension " 13) (point "2nd extension " 14) (point "dimension line" 10))
        ((is "AcDbRadialDimension" "AcDbRadialDimensionLarge")
         (point "center" 10) (%say "defining point:        ~A" (at 15)))
        ((is "AcDbDiametricDimension")
         (%say "       defining point: ~A" (at 10)) (%say "defining point:        ~A" (at 15)))
        ((is "AcDbOrdinateDimension")
         (point "feature     " 13) (point "leader      " 14) (point "UCS origin  " 10))
        ((is "AcDb2LineAngularDimension")
         (point "1st extension " 13) (point "1st extension " 14) (point "2nd extension " 15) (point "2nd extension " 10)
         (point "dimension arc " 16))
        (t (point "1st extension " 13) (point "2nd extension " 14) (point "arc center    " 15) (point "dimension arc " 10)))
      (%say "~:[default~;user-specified~] text position: ~A" (logtest 128 (%group data 70 0)) (at 11))
      (if (string= text "") (%say "default text") (%say "dimension text modifier: ~A" text))
      (%say-dimension-style data)
      (%say-annotative entity 0))))

(define-lister ("LEADER") (entity data)
  (let ((note (%leader-note *report-host* data)))
    (%say "associative: no")
    (%say "Normal:~22T~A" (%point-field (%vector-in-ucs (%group data 210 '(0 0 1)))))
    (%say "Horizontal direction: ~A" (%point-field (%vector-in-ucs (%group data 211 '(1 0 0)))))
    (dolist (point (%group-points data 10)) (%say "Vertex:~15T~A" (%point-field (%in-ucs point))))
    (%say "Hook line: ~:[Off~;On~]" (eql 1 (%group data 75 0)))
    (%say "Arrowhead: ~:[Off~;On~]" (eql 1 (%group data 71 1)))
    (%say "Path type: ~:[Straight~;Spline~]" (eql 1 (%group data 72 0)))
    (when note
      (%say "Associated with: ~A    Handle = ~A" (%data-type-string (entity-handle-data note))
            (princ-to-string (entity-handle-id note))))
    (%say-dimension-style data)
    (%say-annotative entity)))

(define-lister ("MLINE") (entity data)
  (%say "Justification = ~A, Scale = ~A, Style = ~A" (case (%group data 70 0) (0 "Top") (1 "Zero") (t "Bottom"))
        (%fixed-text (%num (%group data 40 1)) 2) (%com-string (%group data 2 "STANDARD")))
  (loop for point in (%group-points data 11) for number from 0
        do (%say "Vertex ~D: ~A" number (%point-field (%in-ucs point)))))

(define-lister ("HATCH") (entity data)
  (let ((solid (eql 1 (%group data 70 0))) (area (%listed-area entity)))
    (%say "~17THatch pattern ~A" (%com-string (%group data 2 "")))
    (unless solid
      (%say-annotative entity 17)
      (%say "~17THatch scale ~A" (%length-field (%num (%group data 41 1))))
      (%say "~17THatch angle~A" (%angle-field (%num (%group data 52 0)))))
    (%say "~17T~:[Non-associative~;Associative~]" (eql 1 (%group data 71 0)))
    (%say "~17TArea ~A" (%length-field area 12))
    (%say "~17TOrigin    ~A" (%point-field (%from-plane data (or (cdr (assoc 1010 (%application-xdata data "ACAD"))) '(0 0 0)))))))

(define-lister ("TOLERANCE") (entity data)
  (%say "~19Tlocation  ~A" (%point-field (%in-ucs (%group data 10))))
  (%say "~19Ttext ~A" (%com-string (%group data 1 "")))
  (%say-dimension-style data)
  (%say-annotative entity 19))

(define-lister ("MULTILEADER") (entity data)
  (%say "Leader line type:        ~A" (case (%part-group data :entity 170 1) (0 "None") (2 "Spline") (t "Straight")))
  (%say "Content type:       ~A" (case (%part-group data :entity 172 2) (0 "None") (1 "Block") (t "Mtext")))
  (%say "Landing:           ~:[Off~;On~]" (eql 1 (%part-group data :entity 290 1)))
  (loop for (nil . leader) in (%leaders-of data)
        do (loop for (index . line) in (%lines-of leader)
                 do (%say "Leader line number:      ~D" index)
                    (loop for point in (append (%group-points line 10) (list (%group leader 10)))
                          when point
                            do (%say "Vertex:             ~{~A = ~A~^, ~}"
                                     (loop for axis in '("X" "Y" "Z") for value in (%in-ucs point)
                                           collect axis collect (%length-field value))))))
  (%say "Multileader style:  ~A" (or (%leader-style-name *report-host* (%leader-style-of data)) "Standard"))
  (%say "Annotative:        ~:[NO~;YES~]" (%annotation-scale-names *report-host* data)))

(define-lister ("VIEWPORT") (entity data)
  (let ((height (%num (%group data 41 1))) (seen (%num (%group data 45 1))) (flags (%group data 90 0)))
    (%say "~28TVisual Style: 2D Wireframe")
    (%say "~28TStatus: ~A" (cond ((logtest #x20000 flags) "Off") ((eql 0 (%group data 68 0)) "On but Inactive") (t "On and Active")))
    (%say "~28TScale relative to Paper space: ~Axp" (%length-field (if (zerop seen) 1 (/ height seen))))
    (%say "~28TAnnotation scale: ~A" (or (%com-string (%sysvar-value *report-host* "CANNOSCALE" "1:1")) "1:1"))
    (when (logtest #x4000 flags) (%say "~38ALocked" "View"))
    (%say-point "center" (%group data 10))
    (%say-number "width" (%num (%group data 40 1)))
    (%say-number "height" height)))

;;; --- The commands -----------------------------------------------------------------------------------------------------

(defun %say-object (entity)
  "What LIST writes of ENTITY."
  (let* ((data (entity-handle-data entity)) (lister (gethash (string-upcase (%data-type-string data)) *listers*)))
    (%say-common entity data)
    (when lister (funcall lister entity data))))

(defun %say-objects (host entities)
  (let ((*report-host* host))
    (dolist (entity entities)
      (handler-case (%say-object entity)
        (error (condition) (%say "; cador: LIST cannot write the rest of this object: ~A" condition))))))

(defun %cmd-list (host tokens)
  "LIST: a selection, whose objects are written in the text window, whatever CMDECHO is."
  (multiple-value-bind (entities rest) (%command-selection host tokens)
    (%say-objects host entities)
    rest))

(defun %cmd-dblist (host tokens)
  "DBLIST: every object of the drawing."
  (%say-objects host (%selectable-entities host))
  tokens)

(define-cador-command "LIST" '%cmd-list)
(define-cador-command "DBLIST" '%cmd-dblist)
