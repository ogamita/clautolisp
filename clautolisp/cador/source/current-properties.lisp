(in-package #:clautolisp.cador)

;;;; The current properties that a new entity takes: CECOLOR, CELTYPE, CELTSCALE, CELWEIGHT,
;;;; CETRANSPARENCY and THICKNESS, each for the group that its data do not have. BricsCAD V26, on
;;;; 2026-12-24 (probes/sunset/probe-current-properties*.lsp):
;;;;
;;;; - ENTMAKE and ENTMAKEX: every entity, the VERTEXes and ATTRIBs too; the thickness, but for a POINT;
;;;; - ActiveX: without the thickness; and the commands that draw, with it. The ATTRIBs of a block that
;;;;   these insert do not take them;
;;;; - the commands that copy or edit keep the properties of the entities.

(defparameter *types-with-thickness*
  '("LINE" "POINT" "CIRCLE" "ARC" "SOLID" "TRACE" "LWPOLYLINE" "POLYLINE" "SHAPE"))

(defparameter *commands-that-take-the-current-properties*
  '("LINE" "CIRCLE" "TEXT" "-TEXT" "DTEXT" "ATTDEF" "-ATTDEF" "3DFACE" "DONUT" "SOLID" "ARC" "PLINE" "MTEXT" "-MTEXT" "INSERT" "-INSERT" "POINT"
    "RAY" "XLINE" "ELLIPSE" "POLYGON" "RECTANG" "TRACE" "3DPOLY" "SPLINE" "MLINE" "SHAPE" "HATCH"
    "-HATCH" "BOUNDARY" "-BOUNDARY" "HELIX" "3DMESH" "WIPEOUT" "DIVIDE" "MEASURE"
    "DIMLINEAR" "DIMALIGNED" "DIMRADIUS" "DIMDIAMETER" "DIMJOGGED" "DIMARC" "DIMCENTER"
    "DIMANGULAR" "DIMORDINATE" "DIMCONTINUE" "DIMBASELINE" "LEADER"))

(defvar *command-takes-current-properties* nil)

(defun %takes-current-properties (operator data)
  "What the new entity of the groups DATA takes, made by OPERATOR: T, :NO-THICKNESS or NIL."
  (let ((type (%data-type-string data)))
    (case operator
      ((entmake entmakex)
       (cond ((%object-data-p data) nil)
             ((equalp type "POINT") :no-thickness)
             ;; a mesh or a 3D polyline has none
             ((and (equalp type "POLYLINE")
                   (logtest (+ 8 16 64) (or (cdr (assoc 70 data)) 0)))
              :no-thickness)
             (t t)))
      (command (cond ((not *command-takes-current-properties*) nil)
                     ((or (equalp type "POLYLINE") (eq *command-takes-current-properties* :no-thickness))
                      :no-thickness)
                     (t t)))
      ((add-entity add-line add-arc add-circle add-lwpolyline add-attribute) :no-thickness)
      (insert-block (and (not (equalp type "ATTRIB")) :no-thickness)))))

(defun %current-color-groups (host)
  (let ((color (%getvar-string host "CECOLOR" "BYLAYER")))
    (cond ((string-equal color "BYLAYER") '())
          ((string-equal color "BYBLOCK") (list (cons 62 0)))
          ((and (< 4 (length color)) (string-equal "RGB:" color :end2 4))
           (let ((true (%layer-true-color-number (subseq color 4))))
             (and true
                  (list (cons 62 (clautolisp.autolisp-runtime:aci-nearest-index
                                  (ldb (byte 8 16) true) (ldb (byte 8 8) true) (ldb (byte 8 0) true)))
                        (cons 420 true)))))
          (t (let ((index (ignore-errors (parse-integer color))))
               (and index (list (cons 62 index))))))))

(defun %default-common-group-p (pair)
  "Whether the group PAIR has the value that an entity does not list: by layer, the scale 1."
  (destructuring-bind (code . value) pair
    (case code
      (62 (eql 256 value))
      (6 (and (stringp value) (string-equal value "ByLayer")))
      (48 (and (realp value) (= 1 value)))
      (370 (eql -1 value))
      (440 (eql 0 value)))))

(defun %with-true-color-index (data)
  "The groups DATA with the nearest index, 62, when they have a true colour, 420, and no index."
  (let ((true (find 420 data :key #'car)))
    (if (and true (integerp (cdr true)) (not (%data-has-code-p data 62)))
        (loop for pair in data
              when (eq pair true)
                collect (cons 62 (clautolisp.autolisp-runtime:aci-nearest-index
                                  (ldb (byte 8 16) (cdr true)) (ldb (byte 8 8) (cdr true))
                                  (ldb (byte 8 0) (cdr true))))
              collect pair)
        data)))

(defun %with-current-properties (host data &optional (thickness-p t))
  "The groups DATA of a new entity with those of the current properties that they do not have."
  (let ((new '()) (type (%data-type-string data)))
    (flet ((has (&rest codes) (some (lambda (code) (%data-has-code-p data code)) codes))
           (add (code value) (push (cons code value) new)))
      (unless (has 62 420 430)
        (loop for (code . value) in (%current-color-groups host) do (add code value)))
      (unless (has 6)
        (let ((linetype (%getvar-string host "CELTYPE" "ByLayer")))
          (unless (string-equal linetype "ByLayer") (add 6 linetype))))
      (unless (has 48)
        (let ((scale (%num (%sysvar-value host "CELTSCALE" 1.0d0))))
          (unless (= 1 scale) (add 48 scale))))
      (unless (has 370)
        (let ((weight (%sysvar-value host "CELWEIGHT" -1)))
          (when (and (integerp weight) (/= -1 weight)) (add 370 weight))))
      (unless (has 440)
        (let ((percent (%sysvar-value host "CETRANSPARENCY" -1)))
          (case percent
            (-1)
            (-2 (add 440 +transparency-by-block+))
            (t (when (and (integerp percent) (<= 0 percent 90))
                 (add 440 (%transparency-group percent)))))))
      (when (and thickness-p (member type *types-with-thickness* :test #'equalp) (not (has 39)))
        (let ((thickness (%num (%sysvar-value host "THICKNESS" 0.0d0))))
          (unless (zerop thickness) (add 39 thickness)))))
    (setf data (%with-true-color-index (remove-if #'%default-common-group-p data)))
    (if (null new)
        data
        ;; before the points of a polyline, which repeat
        (let ((at (or (position-if (lambda (pair) (and (consp pair) (eql 10 (car pair)))) data)
                      (length data))))
          (append (subseq data 0 at) (nreverse new) (nthcdr at data))))))
