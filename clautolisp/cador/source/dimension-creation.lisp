;;;; dimension-creation.lisp -- the AddDim... methods of a block, the model space or the
;;;; paper space (activex-emulation-2, slice 4), and the table of all the Add... methods.
;;;; Measured in AutoCAD 2022, BricsCAD V25.2 and V27.1:
;;;; probes/sunset/probe-activex-step2e.lsp and -step2f.lsp.

(in-package #:clautolisp.cador)

;;; --- What a dimension shows -------------------------------------------------------

(defun %decimal-text (host value digits zeros)
  "VALUE with DIGITS decimals, without its leading zero if ZEROS has 4, its trailing ones if
it has 8, and with the separator DIMDSEP."
  (let ((text (if (eql 1 (%dimension-setting host "DIMLUNIT" 2))
                  (%scientific-text value digits)
                  (format nil "~,vF" digits value)))
        (zeros (if (integerp zeros) zeros 0)))
    (when (and (find #\. text) (not (find #\E text)))
      (when (logtest 8 zeros) (setf text (string-right-trim "0" text)))
      (setf text (string-right-trim "." text))
      (when (or (string= text "") (char= #\. (char text 0)))
        (setf text (concatenate 'string "0" text)))
      (when (and (logtest 4 zeros) (< 2 (length text)) (string= "0." text :end2 2))
        (setf text (subseq text 1))))
    (if (find #\E text)
        text
        (substitute (%separator-character (%dimension-setting host "DIMDSEP" ".")) #\. text))))

(defun %scientific-text (value digits)
  (let* ((size (abs value)) (exponent (if (zerop size) 0 (floor (log size 10))))
         (mantissa (/ size (expt 10d0 exponent))))
    (when (>= (+ mantissa (/ 0.5d0 (expt 10 digits))) 10) (setf mantissa (/ mantissa 10)) (incf exponent))
    (format nil "~:[~;-~]~,vFE~:[+~;-~]~2,'0D" (minusp value) digits mantissa
            (minusp exponent) (abs exponent))))

(defun %dimension-number (host value)
  "VALUE as a dimension text: rounded to DIMRND, with DIMDEC decimals and DIMZIN."
  (let ((step (%dimension-setting host "DIMRND" 0.0d0)))
    (%decimal-text host (if (plusp step) (* step (fround value step)) value)
                   (%dimension-setting host "DIMDEC" 2) (%dimension-setting host "DIMZIN" 8))))

(defun %scaled-measure (host length)
  "The LENGTH a dimension says: DIMLFAC times the one in the drawing."
  (* length (abs (%num (%dimension-setting host "DIMLFAC" 1.0d0)))))

(defun %smaller-text (host text)
  "TEXT, a tolerance or two limits, in its own height: DIMTFAC times that of the measure."
  (let ((factor (%num (%dimension-setting host "DIMTFAC" 1.0d0))))
    (if (or (string= text "") (not (plusp factor)) (= factor 1))
        text
        (let ((height (* factor (%dimension-variable host "DIMTXT" 2.5d0))))
          (format nil "{\\H~A;~A}"
                  (if (%bricscad-p)
                      (format nil "~,6F" height)
                      (string-right-trim "." (string-right-trim "0" (format nil "~,6F" height))))
                  text)))))

(defun %tolerance-text (host)
  "What DIMTOL adds to the measure: one number when the two are the same."
  (let ((plus (%num (%dimension-setting host "DIMTP" 0.0d0)))
        (minus (%num (%dimension-setting host "DIMTM" 0.0d0))))
    (flet ((text (value) (%decimal-text host value (%dimension-setting host "DIMTDEC" 2)
                                        (%dimension-setting host "DIMTZIN" 0))))
      (%smaller-text
       host
       (cond ((not (eql 1 (%dimension-setting host "DIMTOL" 0))) "")
             ((= plus minus) (if (zerop plus) "" (format nil "~C~A" (code-char 177) (text plus))))
             (t (format nil "\\S+~A^~:[-~A~; 0~];" (text plus) (and (%bricscad-p) (zerop minus))
                        (text minus))))))))

(defun %measure-text (host value)
  "VALUE with its tolerance, or its two limits."
  (if (eql 1 (%dimension-setting host "DIMLIM" 0))
      (%smaller-text
       host
       (format nil "\\S~A^~A;"
               (%dimension-number host (+ value (%num (%dimension-setting host "DIMTP" 0.0d0))))
               (%dimension-number host (- value (%num (%dimension-setting host "DIMTM" 0.0d0))))))
      (concatenate 'string (%dimension-number host value) (%tolerance-text host))))

(defun %marked-text (pattern mark text &optional (before ""))
  "TEXT in the place of MARK in PATTERN; after BEFORE, and before PATTERN, without MARK."
  (let ((at (search mark pattern)))
    (if at
        (concatenate 'string (subseq pattern 0 at) text (subseq pattern (+ at (length mark))))
        (concatenate 'string before text pattern))))

(defun %overridden-text (text)
  "TEXT, or what the entity that is drawn again says instead, \"<>\" standing for it."
  (let ((override (and *dimension-data* (%com-string (%group *dimension-data* 1)))))
    (cond ((member override '(nil "") :test #'equal) text)
          ((search "<>" override) (%marked-text override "<>" text))
          (t override))))

(defun %dimension-text (host value &optional (sign ""))
  "The text of a dimension of the measure VALUE, after the SIGN of its kind."
  (let ((text (%marked-text (or (%com-string (%dimension-setting host "DIMPOST" "")) "") "<>"
                            (%measure-text host value) sign)))
    (when (eql 1 (%dimension-setting host "DIMALT" 0))
      (setf text
            (format nil "~A [~A]" text
                    (%marked-text
                     (or (%com-string (%dimension-setting host "DIMAPOST" "")) "") "[]"
                     (%decimal-text host
                                    (* value (%num (%dimension-setting host "DIMALTF" 25.4d0)))
                                    (%dimension-setting host "DIMALTD" 2)
                                    (%dimension-setting host "DIMALTZ" 0))))))
    (%overridden-text text)))

(defun %dimension-text-extents (host text)
  "(values WIDTH HEIGHT) of TEXT."
  (let ((size (%dimension-variable host "DIMTXT" 2.5d0)))
    (multiple-value-bind (width height) (%mtext-extents text size)
      (values (or width 0.0d0) (or height size)))))

(defun %dimension-gap (host)
  "The distance between the text and the line; a negative DIMGAP is that of a frame around
the text, on both of its sides."
  (let ((gap (%dimension-variable host "DIMGAP" 0.625d0))) (if (minusp gap) (* -2 gap) gap)))

;;; --- The block of a dimension -------------------------------------------------------

(defun %dimension-block-name (host &optional (prefix "*D"))
  (loop for n from 1
        for name = (format nil "~A~D" prefix n)
        unless (cador-find-table-record host :block-record name) return name))

(defun %new-dimension-block (host &optional name (prefix "*D"))
  "An empty block, NAME or an anonymous one, PREFIX and a number; its name."
  (let* ((flags (if name 0 1)) (name (or name (%dimension-block-name host prefix))))
    (cador-add-table-record
     host (make-symbol-table-record
           :kind :block-record :name name
           :data (list (cons 0 "BLOCK") (cons 2 name) (cons 70 flags)
                       (cons 10 (list 0.0d0 0.0d0 0.0d0)))))
    (clautolisp.drawing:add-block (cador-active-drawing host) name
                                  (list (cons 0 "BLOCK") (cons 2 name) (cons 70 flags)
                                        (cons 10 (list 0.0d0 0.0d0 0.0d0))))
    name))

(defun %dimension-block-entities (host name)
  (loop for handle in (%block-entity-handles host name)
        collect (cador-find-entity-by-handle host handle)))

(defun %copied-dimension-block (host old)
  "The name of a copy of the block OLD of a dimension."
  (let ((new (%new-dimension-block host)))
    (dolist (part (%dimension-block-entities host old))
      (clautolisp.drawing:add-entity (cador-active-drawing host)
                                     (copy-tree (entity-handle-data part)) :block new))
    new))

(defun %copy-dimension-block (host entity)
  "Give the dimension ENTITY, a copy, a block of its own, and one for each of its annotation scales."
  (let ((old (%entity-group-value entity 2)))
    (when (and (stringp old) (cador-find-table-record host :block-record old))
      (setf (entity-handle-data entity)
            (%put-group (entity-handle-data entity) 2 (%copied-dimension-block host old)))
      (funcall '%own-context-blocks host entity old))))

(defparameter *definition-points-layer* "Defpoints"
  "The layer of the points a dimension is made of: the first dimension makes it.")

(defun %draw-dimension (host name look)
  "Draw LOOK in the block NAME, instead of what is in it; NAME."
  (dolist (part (%dimension-block-entities host name))
    (setf (entity-handle-deleted-p part) t))
  (let* ((breaks (funcall '%dimension-breaks host *dimension-data*))
         (size (%dimension-variable host "DIMASZ" 2.5d0))
         (line-color (%dimension-setting host "DIMCLRD" 0))
         (extension-color (%dimension-setting host "DIMCLRE" 0))
         (text-color (%dimension-setting host "DIMCLRT" 0))
         (layer (or (%com-string (%group *dimension-data* 8)) (%current-layer-name host)))
         (height (%dimension-variable host "DIMTXT" 2.5d0)))
    (labels ((draw (type marker color &rest groups)
               ;; quietly: the reactors hear of the dimension, not of its picture
               (clautolisp.drawing:add-entity
                (cador-active-drawing host)
                (append (list (cons 0 type) (cons 100 "AcDbEntity") (cons 8 layer) (cons 62 color))
                        ;; the transparency of the block
                        (and (not (%bricscad-p)) (list (cons 440 16777216)))
                        (list (cons 100 marker))
                        groups)
                :block name))
             (draw-arrow (tip direction arrowhead side)
               (let ((back (%v- tip (%v* size direction)))
                     (side (%v* (* side (/ size 6)) (%left-of direction))))
                 (cond ((member arrowhead '(nil "") :test #'equal)
                        (draw "SOLID" "AcDbTrace" line-color
                              (cons 10 (%spatial (%v+ back side))) (cons 11 (%spatial (%v- back side)))
                              (cons 12 (%spatial tip)) (cons 13 (%spatial tip))))
                       ((string-equal arrowhead "_None"))
                       (t (draw "INSERT" "AcDbBlockReference" line-color (cons 2 arrowhead)
                                (cons 10 (%spatial tip)) (cons 41 size) (cons 42 size)
                                (cons 43 size) (cons 50 (%angle-of direction)))))))
             (draw-text (&optional (at (look-at look)) (text (look-text look)))
               (draw "MTEXT" "AcDbMText" text-color (cons 10 (copy-list at))
                     (cons 40 height) (cons 41 0.0d0) (cons 71 5) (cons 72 1)
                     (cons 1 text) (cons 7 "Standard")
                     (cons 11 (let ((turned (%num (%group *dimension-data* 53 0))))
                                (%spatial (%direction (if (/= 0 turned) turned (look-angle look))))))))
             (draw-inspected (inspection)
               (multiple-value-bind (place parts)
                   (funcall '%inspection-parts host inspection (look-text look) (look-at look) (look-angle look))
                 (draw-text place)
                 (loop for (what . arguments) in parts
                       do (ecase what
                            (:line (draw "LINE" "AcDbLine" line-color (cons 10 (%spatial (first arguments)))
                                         (cons 11 (%spatial (second arguments)))))
                            (:arc (destructuring-bind (center radius from to) arguments
                                    (draw "ARC" "AcDbCircle" line-color (cons 10 (%spatial center)) (cons 40 radius)
                                          (cons 100 "AcDbArc") (cons 50 from) (cons 51 to))))
                            (:text (draw-text (second arguments) (first arguments))))))))
      (loop for (what . arguments) in (if *dimension-data*
                                          (funcall '%parts-with-jog host *dimension-data* (look-parts look))
                                          (look-parts look))
            do (ecase what
                 (:line (destructuring-bind (p q &optional extension) arguments
                          (loop for (p q) in (if breaks (funcall '%broken-line host breaks p q) (list (list p q)))
                                do (draw "LINE" "AcDbLine" (if extension extension-color line-color)
                                         (cons 10 (%spatial p)) (cons 11 (%spatial q))))))
                 (:arc (destructuring-bind (center radius from to &optional text) arguments
                         (loop for (from to) in (if (and breaks (not text))
                                                    (funcall '%broken-arc host breaks center radius from to)
                                                    (list (list from to)))
                               do (draw "ARC" "AcDbCircle" (if text text-color line-color)
                                        (cons 10 (%spatial center)) (cons 40 radius)
                                        (cons 100 "AcDbArc") (cons 50 from) (cons 51 to)))))
                 (:arrow (apply #'draw-arrow arguments))
                 (:text (let ((inspection (funcall '%inspection-now)))
                          (if inspection (draw-inspected inspection) (draw-text))))))
      (%ensure-layer host *definition-points-layer*)
      (setf layer *definition-points-layer*)
      (dolist (point (look-points look))
        ;; BricsCAD draws them in the plane of the dimension
        (draw "POINT" "AcDbPoint" 0
              (cons 10 (if (%bricscad-p) (%spatial point) (copy-list point))))))
    name))

(defun %dimension-on-layer (host data)
  "Draw what the dimension DATA shows on its layer; the points stay where they are. DATA."
  (let ((block (%com-string (%group data 2))) (layer (%com-string (%group data 8))))
    (when (and block layer (cador-find-table-record host :block-record block))
      (dolist (part (%dimension-block-entities host block))
        (let ((groups (entity-handle-data part)))
          (unless (equal (%com-string (%group groups 0)) "POINT")
            (setf (entity-handle-data part) (%put-group groups 8 layer))))))
    data))

;;; --- The entity --------------------------------------------------------------------

(defvar *redrawn-dimension-block* nil
  "The name of the block to draw a dimension in, when it is there already.")

(defun %dimension-groups (host look marker flags measure &key (at-10 nil) (at-13 nil) (at-14 nil)
                                                           (at-15 nil) (at-16 nil) (angle 0.0d0)
                                                           (type "DIMENSION") more points)
  "The groups of a dimension of the class MARKER, whose block draws LOOK and POINTS."
  (let ((zero (list 0.0d0 0.0d0 0.0d0)))
    (setf (look-points look) points)
    (flet ((at (code point) (cons code (copy-list (or point zero)))))
      (append (%entity-head host type "AcDbDimension")
              (list (cons 280 0) (cons 2 (%draw-dimension host
                                               (or *redrawn-dimension-block*
                                                   (%new-dimension-block host))
                                               look))
                    (at 10 at-10) (at 11 (or (look-place look) (look-at look))) (at 12 nil) (cons 70 flags) (cons 1 "")
                    (cons 71 5) (cons 72 1) (cons 41 1.0d0) (cons 42 measure) (cons 73 0)
                    (cons 74 0) (cons 75 0) (cons 52 0.0d0) (cons 53 0.0d0) (cons 54 0.0d0)
                    (cons 51 0.0d0) (cons 210 (list 0.0d0 0.0d0 1.0d0))
                    (cons 3 (or (%sysvar-value host "DIMSTYLE" nil) "Standard"))
                    (cons 100 marker) (at 13 at-13) (at 14 at-14) (at 15 at-15))
              (cond
                ((string= type "DIMENSION")
                 (list* (at 16 at-16)
                        (if (and (%bricscad-p) (string= marker "AcDbDiametricDimension"))
                            (list* (cons 50 angle) (cons 40 0.0d0) more)
                            (list* (cons 40 0.0d0) (cons 50 angle) more))))
                ((string= type "LARGE_RADIAL_DIMENSION") (list (at 16 at-16) (cons 40 0.0d0)))
                (t (append (list (cons 70 0) (cons 40 0.0d0) (cons 41 0.0d0) (cons 71 0)
                                 (at 16 at-16) (at 17 nil))
                           more)))))))

(defun %add-dim-aligned (host owner from to text-point)
  (declare (ignore owner))
  (let* ((method "AddDimAligned")
         (from (%point-argument from method)) (to (%point-argument to method))
         ;; in the plane of the dimension
         (length (%vlen (%v- (%flat to) (%flat from))))
         (angle (if (< length 1d-10) 0.0d0 (%angle-of (%v- to from))))
         (text-point (%point-argument text-point method)))
    (multiple-value-bind (look end)
        (%linear-look host from to angle text-point
                      (%dimension-text host (%scaled-measure host length)))
      ;; BricsCAD: between two points at one place
      (when (and (%bricscad-p) (< length 1d-10)) (setf end text-point))
      (%dimension-groups host look "AcDbAlignedDimension" 33 (%scaled-measure host length)
                         :at-10 end :at-13 from :at-14 to :points (list from to end)))))

(defun %add-dim-rotated (host owner from to line-point angle)
  (declare (ignore owner))
  (let* ((method "AddDimRotated")
         (from (%point-argument from method)) (to (%point-argument to method))
         (angle (let ((angle (%number-argument angle method)))
                  (unless (<= 0 angle (* 2 pi)) (%report-member "the angle of a dimension of more than a turn, or less than 0" "within a turn" "as it is"))
                  (if (%bricscad-p) angle (mod angle (* 2 pi)))))
         (length (abs (reduce #'+ (mapcar #'* (%flat (%v- to from)) (%direction angle))))))
    (multiple-value-bind (look end)
        (%linear-look host from to angle (%point-argument line-point method)
                      (%dimension-text host (%scaled-measure host length)))
      (%dimension-groups host look "AcDbAlignedDimension" 32 (%scaled-measure host length)
                         :at-10 end :at-13 from :at-14 to :angle angle
                         :points (list from to end)
                         :more (list (cons 100 "AcDbRotatedDimension"))))))

(defun %add-dim-ordinate (host owner point end x-axis &optional (origin '(0.0d0 0.0d0 0.0d0)))
  "The distance of POINT from ORIGIN, that of the drawing, along x when X-AXIS is true."
  (declare (ignore owner))
  (let* ((method "AddDimOrdinate")
         (point (%point-argument point method)) (end (%point-argument end method))
         (x-p (%truth-argument x-axis method))
         (measure (%scaled-measure host (let ((v (%v- point origin))) (abs (if x-p (first v) (second v))))))
         (text (%dimension-text host measure)))
    (%dimension-groups
     host (%ordinate-look host (%flat point) (%flat end) x-p text)
     "AcDbOrdinateDimension" (if x-p 102 38) measure :at-13 point :at-14 end
     :at-10 origin :points (list point end origin))))

(defun %add-dim-radial (host owner center chord leader)
  (declare (ignore owner))
  (let* ((method "AddDimRadial")
         (center (%point-argument center method)) (chord (%point-argument chord method))
         ;; BricsCAD: in the plane of the center
         (chord (if (%bricscad-p) (%spatial chord (third center)) chord))
         (leader (%number-argument leader method))
         (measure (%scaled-measure host (%vlen (%v- chord center)))))
    (multiple-value-bind (look placed)
        (%round-look host (%flat center) (%flat chord) nil leader (%dimension-text host measure "R"))
      (%dimension-groups host look "AcDbRadialDimension" (if placed 164 36) measure
                         :at-10 center :at-15 chord :points (list chord center)))))

(defun %add-dim-diametric (host owner chord far-chord leader)
  (declare (ignore owner))
  (let* ((method "AddDimDiametric")
         (chord (%point-argument chord method)) (far-chord (%point-argument far-chord method))
         (leader (%number-argument leader method))
         ;; BricsCAD: what it is in the plane
         (measure (%scaled-measure host (%vlen (if (%bricscad-p) (%flat (%v- chord far-chord)) (%v- chord far-chord)))))
         ;; the character of a diameter
         (sign (if (%bricscad-p) "%%c" "\\U+2205")))
    (multiple-value-bind (look placed)
        (%round-look host (%v* 0.5d0 (%v+ (%flat chord) (%flat far-chord))) (%flat chord)
                     (%flat far-chord) leader (%dimension-text host measure sign))
      (%dimension-groups host look "AcDbDiametricDimension" (if placed 163 35) measure
                         :at-10 far-chord :at-15 chord :points (list chord far-chord)))))

(defun %add-dim-radial-large (host owner center chord override jog angle)
  "AddDimRadialLarge(Center, ChordPoint, OverrideCenter, JogPoint, JogAngle)."
  (declare (ignore owner))
  (let* ((method "AddDimRadialLarge")
         (center (%point-argument center method)) (chord (%point-argument chord method))
         (override (%point-argument override method)) (jog (%point-argument jog method))
         (angle (%number-argument angle method))
         (valid (<= +smallest-jog-angle+ angle +largest-jog-angle+))
         (measure (%scaled-measure host (%vlen (%v- chord center)))))
    (unless (or valid (not (%bricscad-p))) (%invalid-argument method "jog angle"))
    (multiple-value-bind (look jog)
        (%jogged-look host (%flat center) (%flat chord) (%flat override) (%flat jog)
                      (if valid angle (%num (%dimension-setting host "DIMJOGANG" (/ pi 4))))
                      (%dimension-text host measure "R"))
      (let ((groups (%dimension-groups host look "AcDbRadialDimensionLarge" 41 measure
                                       :at-10 center :at-13 override :at-14 jog :at-15 chord
                                       :points (list chord override jog)
                                       :type "LARGE_RADIAL_DIMENSION")))
        ;; the angle is a variable of the entity
        (if valid (%put-dimension-variables host groups "DIMJOGANG" angle) groups)))))

;;; --- Angles ----------------------------------------------------------------------------

(defun %angle-text (host angle)
  "ANGLE as the text of a dimension: DIMAUNIT, 0 for degrees, with DIMADEC decimals."
  (let ((digits (%dimension-setting host "DIMADEC" 0))
        (zeros (or (%dimension-setting host "DIMAZIN" 0) 0)))
    (when (or (not (integerp digits)) (minusp digits))
      (setf digits (%dimension-setting host "DIMDEC" 2)))
    (multiple-value-bind (factor unit)
        (case (%dimension-setting host "DIMAUNIT" 0)
          (2 (values (/ 200 pi) "g"))
          (3 (values 1 "r"))
          (t (values (/ 180 pi) (if (%bricscad-p) "%%d" "\\U+00B0"))))
      (concatenate 'string
                   (%decimal-text host (* factor angle) digits
                                  ;; DIMAZIN: 1 the leading zeros, 2 the trailing ones
                                  (+ (if (logtest 1 zeros) 4 0) (if (logtest 2 zeros) 8 0)))
                   unit))))

(defun %sector (angles at)
  "(values START SWEEP) of the sector between two neighbours of ANGLES in which the angle AT is."
  (let ((sorted (sort (mapcar (lambda (a) (mod a (* 2 pi))) angles) #'<)))
    (loop for (a b) on (append sorted (list (+ (first sorted) (* 2 pi))))
          while b
          when (or (<= a at b) (<= a (+ at (* 2 pi)) b))
            do (return (values a (- b a)))
          finally (return (values (first sorted) 0.0d0)))))

(defun %angle-extension (host low high tip direction)
  "The extension line along DIRECTION to TIP, from what is there between the points LOW and
HIGH, or NIL when it reaches TIP or is not wanted."
  (let* ((offset (%dimension-variable host "DIMEXO" 0.625d0))
         (beyond (%dimension-variable host "DIMEXE" 1.25d0))
         (after (%dot-product (%v- tip high) direction))
         (before (%dot-product (%v- tip low) direction)))
    (cond ((> after 1d-9) (list :line (%along high offset direction) (%along tip beyond direction)
                                :extension))
          ((< before -1d-9) (list :line (%along low (- offset) direction)
                                  (%along tip (- beyond) direction) :extension)))))

(defun %angular-parts (host method center first-end second-end text-point rays arc
                       &optional first-start second-start)
  "(values GROUP-POINTS LOOK MEASURE POINT): what the angular dimensions share. The dimension
line goes through TEXT-POINT, in the sector of RAYS (2 or 4) that has it; POINT is a third
of the way on it, or two when the text is outside. With 4, the sides are the lines from FIRST-START and SECOND-START to the ends."
  (let* ((center (%point-argument center method)) (a (%point-argument first-end method))
         (b (%point-argument second-end method)) (at (%point-argument text-point method))
         (c (%flat center)) (radius (%vlen (%v- (%flat at) c)))
         ;; a text at the center: probe-odd-method-arguments.lsp and -2.lsp, 2026-12-30
         (toward (if (plusp radius) (%v- (%flat at) c) (list 1.0d0 (if (and (= rays 4) (%bricscad-p)) 1d-6 -1d-6))))
         (first-angle (%angle-of (%v- (%flat a) c))) (second-angle (%angle-of (%v- (%flat b) c)))
         (angles (if (= rays 4)
                     (list first-angle second-angle (+ first-angle pi) (+ second-angle pi))
                     (list first-angle second-angle))))
    (when (zerop radius) (setf radius 1d-6))
    (multiple-value-bind (start sweep) (%sector angles (%angle-of toward))
      (let* ((measure (if arc (* sweep (%vlen (%v- (%flat a) c))) sweep))
             (text (if arc
                       (%dimension-text host measure)
                       (%overridden-text (%angle-text host sweep))))
             (in-order (< (abs (sin (/ (- first-angle start) (if (= rays 4) 1 2)))) 1d-9))
             (ends (if in-order (list (%flat a) (%flat b)) (list (%flat b) (%flat a))))
             (starts (let ((starts (list (%flat (or first-start center)) (%flat (or second-start center)))))
                       (if in-order starts (reverse starts))))
             (stop (+ start sweep)) (from start) (to stop)
             (extensions '()))
        (loop for end in ends for side-start in starts for angle in (list start stop) for variable in '("DIMSE1" "DIMSE2")
              for direction = (%direction angle)
              do (when (and arc (< sweep (- (/ pi 2) 1d-9)))
                   ;; the lines of a short arc are parallel
                   (setf direction (%direction (+ start (/ sweep 2))))
                   (let* ((v (%v- end c)) (dot (%dot-product v direction))
                          (reach (- (* radius radius) (- (%dot-product v v) (* dot dot)))))
                     (when (plusp reach)
                       (let ((turned (%angle-of (%v- (%along end (- (sqrt reach) dot) direction) c))))
                         (if (= angle start) (setf from turned) (setf to turned))))))
                 (unless (%setting-on-p host variable)
                   (let* ((tip (%along c radius (%direction (if (= angle start) from to))))
                          (extension
                            (if (= rays 4)
                                ;; a side is a line, between the center and its end for the method
                                (let ((s (%dot-product (%v- end c) direction))
                                      (r (%dot-product (%v- side-start c) direction)))
                                  (%angle-extension host (%along c (min r s) direction)
                                                    (%along c (max r s) direction) tip direction))
                                (%angle-extension host end end tip direction))))
                     (when extension (push extension extensions)))))
        (let ((sweep (mod (- to from) (* 2 pi))))
          (multiple-value-bind (look text-inside)
              (%angular-look host c (nreverse extensions) from sweep radius text arc)
            (values (list center a b) look measure
                    (%spatial (%along c radius
                                      (%direction (+ from (* (if text-inside 1/3 2/3) sweep))))))))))))

(defun %add-dim-angular (host owner center first-end second-end text-point)
  "Between two lines: the text can be in any of the four sectors they make."
  (declare (ignore owner))
  (multiple-value-bind (points look measure point)
      (%angular-parts host "AddDimAngular" center first-end second-end text-point 4 nil)
    (destructuring-bind (center a b) points
      ;; a side of no length has no angle
      (when (some (lambda (end) (< (%vlen (%v- end center)) 1d-10)) (list a b)) (setf measure (if (%bricscad-p) 0.0d0 -1.0d0)))
      (%dimension-groups host look "AcDb2LineAngularDimension" 34 measure
                         :at-10 b :at-13 center :at-14 a :at-15 center :at-16 point
                         :points (list point center center a b)))))

(defun %add-dim-2-line-angular (host first-start first-end second-start second-end text-point)
  "Between the line from FIRST-START to FIRST-END and the one from SECOND-START to SECOND-END; an
error when they do not meet."
  (let* ((u (%flat (%v- first-end first-start))) (v (%flat (%v- second-end second-start)))
         (cross (- (* (first u) (second v)) (* (second u) (first v)))))
    (when (< (abs cross) (* 1d-10 (%vlen u) (%vlen v))) (setf cross 0))
    (when (zerop cross) (%invalid-argument "AddDimAngular" "lines"))
    (let* ((between (%flat (%v- second-start first-start)))
           (center (%along first-start (/ (- (* (first between) (second v))
                                             (* (second between) (first v)))
                                          cross)
                           (append u (list 0.0d0))))
           ;; a side that starts beyond the center goes away from it
           (first-far (if (%nearer-p center first-end first-start) first-start first-end))
           (second-far (if (%nearer-p center second-end second-start) second-start second-end)))
      (multiple-value-bind (points look measure point)
          (%angular-parts host "AddDimAngular" center first-far second-far text-point 4 nil
                          (if (eq first-far first-end) first-start first-end)
                          (if (eq second-far second-end) second-start second-end))
        (declare (ignore points))
        (%dimension-groups host look "AcDb2LineAngularDimension" 34 measure
                           :at-10 second-end :at-13 first-start :at-14 first-end
                           :at-15 second-start :at-16 point
                           :points (list point first-start second-start first-end second-end))))))

(defun %nearer-p (point a b)
  "Whether A is nearer to POINT than B."
  (< (%vlen (%flat (%v- a point))) (%vlen (%flat (%v- b point)))))

(defun %add-dim-3-point-angular (host owner center first-end second-end text-point)
  (declare (ignore owner))
  (multiple-value-bind (points look measure point)
      (%angular-parts host "AddDim3PointAngular" center first-end second-end text-point 2 nil)
    (destructuring-bind (center a b) points
      (%dimension-groups host look "AcDb3PointAngularDimension" 37 measure
                         :at-10 point :at-13 a :at-14 b :at-15 center
                         :points (list center a b point)))))

(defun %add-dim-arc (host owner center first-end second-end arc-point)
  (declare (ignore owner))
  (multiple-value-bind (points look measure point)
      (%angular-parts host "AddDimArc" center first-end second-end arc-point 2 t)
    (destructuring-bind (center a b) points
      (%dimension-groups host look "AcDbArcDimension" (if (%bricscad-p) 40 37) measure
                         :at-10 point :at-13 a :at-14 b :at-15 center :type "ARC_DIMENSION"
                         ;; AutoCAD's command gives the start here, its method nothing
                         :at-16 (and *command-place-p* (not (%bricscad-p)) a)
                         :points (list center a b point)
                         :more (and (not (%bricscad-p))
                                    (list (cons 18 (list 0.0d0 0.0d0 0.0d0)) (cons 42 0.0d0)
                                          (cons 50 0.0d0)))))))

;;; --- The Add... methods ------------------------------------------------------------------

(defparameter *creation-methods*
  `(("AddText" 3 3 %add-text)
    ("AddMText" 3 3 %add-mtext)
    ("AddPoint" 1 1 ,(lambda (host owner point)
                       (declare (ignore owner))
                       (append (%entity-head host "POINT" "AcDbPoint")
                               (list (cons 10 (%point-argument point "AddPoint"))))))
    ("AddPolyline" 1 1 ,(lambda (host owner points)
                          (%add-polyline-vertices
                           host owner (%points-argument points "AddPolyline") "AddPolyline")))
    ("Add3DPoly" 1 1 ,(lambda (host owner points)
                        (%add-polyline-vertices
                         host owner (%points-argument points "Add3DPoly") "Add3DPoly" :three-d t)))
    ("AddRay" 2 2 ,(lambda (host owner from to)
                     (declare (ignore owner))
                     (%add-half-line host "RAY" "AcDbRay" "AddRay" from to)))
    ("AddXline" 2 2 ,(lambda (host owner from to)
                       (declare (ignore owner))
                       (%add-half-line host "XLINE" "AcDbXline" "AddXline" from to)))
    ("AddEllipse" 3 3 %add-ellipse)
    ("AddSpline" 3 3 %add-spline)
    ("AddSolid" 4 4 ,(lambda (host owner &rest points)
                       (declare (ignore owner))
                       (%add-four-corners
                        host "SOLID"
                        (mapcar (lambda (point) (%point-argument point "AddSolid")) points))))
    ("AddTrace" 1 1 ,(lambda (host owner points)
                       (declare (ignore owner))
                       (%add-four-corners host "TRACE"
                                          (%points-argument points "AddTrace" :exactly 4))))
    ("Add3DFace" 4 4 ,(lambda (host owner &rest points)
                        (declare (ignore owner))
                        (append (%entity-head host "3DFACE" "AcDbFace")
                                (loop for code from 10 for point in points
                                      ;; BricsCAD: the last corner can lack
                                      collect (cons code (if (and (= code 13) (null point) (%bricscad-p))
                                                             (list 0.0d0 0.0d0 0.0d0)
                                                             (%point-argument point "Add3DFace"))))
                                (list (cons 70 0)))))
    ("AddShape" 4 4 %add-shape)
    ("AddMInsertBlock" 10 11 ,(lambda (host owner &rest args)
                                (apply #'%add-minsert-block host owner (subseq args 0 10))))
    ("AddHatch" 3 4 %add-hatch)
    ("AddLeader" 3 3 %add-leader)
    ("AddDimAligned" 3 3 %add-dim-aligned)
    ("AddDimRotated" 4 4 %add-dim-rotated)
    ("AddDimRadial" 3 3 %add-dim-radial)
    ("AddDimRadialLarge" 5 5 %add-dim-radial-large)
    ("AddDimDiametric" 3 3 %add-dim-diametric)
    ("AddDimOrdinate" 3 3 %add-dim-ordinate)
    ("AddDimAngular" 4 4 %add-dim-angular)
    ("AddDim3PointAngular" 4 4 %add-dim-3-point-angular)
    ("AddDimArc" 4 4 %add-dim-arc)
    ("AddMLine" 1 1 %add-mline)
    ("Add3DMesh" 3 3 %add-3d-mesh)
    ("AddPolyfaceMesh" 2 2 %add-polyface-mesh)
    ("AddTolerance" 3 3 %add-tolerance)
    ("AddRaster" 4 4 %add-raster)
    ("AddMLeader" 2 2 %add-mleader)
    ("AddTable" 5 5 %add-table)
    ("AddRegion" 1 1 %add-region)
    ("AddBox" 4 4 %add-box) ("AddWedge" 4 4 %add-wedge) ("AddCylinder" 3 3 %add-cylinder) ("AddCone" 3 3 %add-cone)
    ("AddSphere" 2 2 %add-sphere) ("AddTorus" 3 3 %add-torus) ("AddEllipticalCylinder" 4 4 %add-elliptical-cylinder)
    ("AddEllipticalCone" 4 4 %add-elliptical-cone) ("AddExtrudedSolid" 3 3 %add-extruded-solid)
    ("AddRevolvedSolid" 4 4 %add-revolved-solid)
    ("AddExtrudedSolidAlongPath" 2 2 %add-extruded-solid-along-path)
    ("AddPViewport" 3 3 %add-paper-viewport))
  "(METHOD FEWEST MOST FUNCTION): FUNCTION takes the host, the block that owns the entity, and
the arguments, and returns the groups of the entity, or its ename when it made it.")

(defun %creation-method (host object name)
  "The function (HOST OBJECT ARGS) of the method NAME of OBJECT, which makes an entity in a
block or adds a loop to a hatch, or NIL."
  (let ((kind (cador-com-object-collection-kind object)))
    (if (and (consp kind) (eq :block-entities (car kind)))
        (let ((entry (assoc name *creation-methods* :test #'string-equal)))
          (and entry
               ;; a viewport is of the space of a layout alone
               (or (string-not-equal name "AddPViewport") (%paper-block-name-p (%space-owner-name kind)))
               (destructuring-bind (method fewest most function) entry
                 (lambda (host object args)
                   (declare (ignore object))
                   (unless (<= fewest (length args) most)
                     (%invalid-argument method "number of arguments"))
                   (block add (let* ((owner (%space-owner-name kind))
                          (dimension-p (eql 0 (search "AddDim" method)))
                          ;; on AutoCAD what the variables say, other than the style, is not in a new dimension
                          (*dimension-data* (when (and dimension-p (not (%bricscad-p)))
                                              (list (cons 3 (%current-dimstyle-name host)) (cons 70 0))))
                          (made (apply function host owner args)))
                     ;; probe-dimension-commands-2.lsp, for the dimensions; SPEC-UNCERTAIN for AddLeader
                     (when (and (consp made) (%bricscad-p)
                                (or dimension-p (string= method "AddLeader")))
                       (setf made (funcall '%with-style-differences host made)))
                     ;; the array of the regions
                     (when (string= method "AddRegion") (return-from add made))
                     (when (listp made) (setf made (%create-entity host owner made method)))
                     (when dimension-p
                       (funcall '%annotate-new-entity host
                                (cador-find-entity-by-handle host (ename->handle made method host))))
                     ;; AddText keeps the height that is given, though it gets the scale: probe-annotative-objects-4.lsp
                     (when (member method '("AddText" "AddMText" "AddMLeader") :test #'string=)
                       (funcall '%annotate-new-entity host
                                (cador-find-entity-by-handle host (ename->handle made method host))
                                (string= method "AddText")))
                     (%of-current-material host (host-vlax-ename->vla-object host made))))))))
        (%hatch-method host object name))))
