;;;; dimension-creation.lisp -- the AddDim... methods of a block, the model space or the
;;;; paper space (activex-emulation-2, slice 4), and the table of all the Add... methods.
;;;; Measured in AutoCAD 2022, BricsCAD V25.2 and V27.1:
;;;; probes/sunset/probe-activex-step2e.lsp and -step2f.lsp.

(in-package #:clautolisp.cador)

;;; --- What a dimension shows -------------------------------------------------------

(defstruct (dimension-look (:conc-name look-))
  "What the block of a dimension draws: LINES ((P Q [:EXTENSION])...), ARCS ((CENTER RADIUS
A0 A1)...), ARROWS ((TIP DIRECTION [BLOCK])...), BLOCK that of an arrowhead, and TEXT in the middle of AT, turned by ANGLE."
  (lines '()) (arcs '()) (arrows '()) (text "") (at (list 0.0d0 0.0d0 0.0d0)) (angle 0.0d0))

(defun %flat (point) (list (first point) (second point)))

(defun %spatial (point &optional (z 0.0d0)) (list (first point) (second point) z))

(defun %direction (angle) (list (cos angle) (sin angle)))

(defun %left-of (direction) (list (- (second direction)) (first direction)))

(defun %angle-of (vector) (mod (atan (second vector) (first vector)) (* 2 pi)))

(defun %readable-angle (angle)
  "ANGLE, or the opposite one, so that a text is not upside down."
  (let ((a (mod angle pi))) (if (> a (+ (/ pi 2) 1d-9)) (+ a pi) a)))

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

(defun %tolerance-text (host)
  "What DIMTOL adds to the measure: one number when the two are the same."
  (let ((plus (%num (%dimension-setting host "DIMTP" 0.0d0)))
        (minus (%num (%dimension-setting host "DIMTM" 0.0d0))))
    (flet ((text (value) (%decimal-text host value (%dimension-setting host "DIMTDEC" 2)
                                        (%dimension-setting host "DIMTZIN" 0))))
      (cond ((not (eql 1 (%dimension-setting host "DIMTOL" 0))) "")
            ((= plus minus) (if (zerop plus) "" (format nil "~C~A" (code-char 177) (text plus))))
            (t (format nil "\\S+~A^~:[-~A~; 0~];" (text plus) (and (%bricscad-p) (zerop minus))
                       (text minus)))))))

(defun %measure-text (host value)
  "VALUE with its tolerance, or its two limits."
  (if (eql 1 (%dimension-setting host "DIMLIM" 0))
      (format nil "\\S~A^~A;"
              (%dimension-number host (+ value (%num (%dimension-setting host "DIMTP" 0.0d0))))
              (%dimension-number host (- value (%num (%dimension-setting host "DIMTM" 0.0d0)))))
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
  "(values WIDTH HEIGHT) of TEXT; of a stacked fraction, about those of its two lines."
  (let* ((size (%dimension-variable host "DIMTXT" 2.5d0)) (stack (search "\\S" text))
         (over (and stack (position #\^ text :start stack)))
         (end (and over (position #\; text :start over))))
    (flet ((width (text) (or (values (%mtext-extents text size)) 0.0d0)))
      (if end
          (values (+ (width (subseq text 0 stack)) (width (subseq text (1+ end)))
                     (max (width (subseq text (+ stack 2) over)) (width (subseq text (1+ over) end))))
                  (* 2.39d0 size))
          (multiple-value-bind (width height) (%mtext-extents text size)
            (values (or width 0.0d0) (or height size)))))))

(defun %dimension-gap (host)
  "The distance between the text and the line; a negative DIMGAP is that of a frame around
the text, on both of its sides."
  (let ((gap (%dimension-variable host "DIMGAP" 0.625d0))) (if (minusp gap) (* -2 gap) gap)))

(defun %text-above (host text)
  "The distance from a line to the middle of the TEXT over it, 0 when DIMTAD puts it in the
line, or when it is turned."
  (if (or (eql 0 (%dimension-setting host "DIMTAD" 1))
          (and *dimension-data* (/= 0 (%num (%group *dimension-data* 53 0)))))
      0.0d0
      (+ (%dimension-gap host) (/ (nth-value 1 (%dimension-text-extents host text)) 2))))

(defun %text-beyond (host text)
  "The distance from the end of a line to the middle of the TEXT after it."
  (+ (%dimension-gap host) (/ (values (%dimension-text-extents host text)) 2)))

;;; --- The block of a dimension -------------------------------------------------------

(defun %dimension-block-name (host)
  (loop for n from 1
        for name = (format nil "*D~D" n)
        unless (cador-find-table-record host :block-record name) return name))

(defun %new-dimension-block (host &optional name)
  "An empty block, NAME or an anonymous one; its name."
  (let* ((flags (if name 0 1)) (name (or name (%dimension-block-name host))))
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

(defun %copy-dimension-block (host entity)
  "Give the dimension ENTITY, a copy, a block of its own."
  (let ((old (%entity-group-value entity 2)))
    (when (and (stringp old) (cador-find-table-record host :block-record old))
      (let ((new (%new-dimension-block host)))
        (dolist (part (%dimension-block-entities host old))
          (clautolisp.drawing:add-entity (cador-active-drawing host)
                                         (copy-tree (entity-handle-data part)) :block new))
        (setf (entity-handle-data entity) (%put-group (entity-handle-data entity) 2 new))))))

(defun %draw-dimension (host name look)
  "Draw LOOK in the block NAME, instead of what is in it; NAME."
  (dolist (part (%dimension-block-entities host name))
    (setf (entity-handle-deleted-p part) t))
  (let* ((size (%dimension-variable host "DIMASZ" 2.5d0))
         (line-color (%dimension-setting host "DIMCLRD" 0))
         (extension-color (%dimension-setting host "DIMCLRE" 0))
         (color line-color)
         (turned (and *dimension-data* (%num (%group *dimension-data* 53 0)))))
    (flet ((draw (type marker &rest groups)
             ;; quietly: the reactors hear of the dimension, not of its picture
             (clautolisp.drawing:add-entity
              (cador-active-drawing host)
              (append (list (cons 0 type) (cons 100 "AcDbEntity") (cons 8 "0") (cons 62 color)
                            (cons 100 marker))
                      groups)
              :block name)))
      (loop for (p q what) in (look-lines look)
            do (setf color (if (eq what :extension) extension-color line-color))
            unless (< (%vlen (%v- p q)) 1d-10)
              do (draw "LINE" "AcDbLine" (cons 10 (%spatial p)) (cons 11 (%spatial q))))
      (setf color line-color)
      (loop for (center radius a0 a1) in (look-arcs look)
            do (draw "ARC" "AcDbCircle" (cons 10 (%spatial center)) (cons 40 radius)
                     (cons 100 "AcDbArc") (cons 50 a0) (cons 51 a1)))
      (loop for (tip direction arrowhead) in (look-arrows look)
            for back = (%v- tip (%v* size direction))
            for side = (%v* (/ size 6) (%left-of direction))
            do (if (member arrowhead '(nil "") :test #'equal)
                   (draw "SOLID" "AcDbTrace" (cons 10 (%spatial (%v+ back side)))
                         (cons 11 (%spatial (%v- back side))) (cons 12 (%spatial tip))
                         (cons 13 (%spatial tip)))
                   (draw "INSERT" "AcDbBlockReference" (cons 2 arrowhead) (cons 10 (%spatial tip))
                         (cons 41 size) (cons 42 size) (cons 43 size)
                         (cons 50 (%angle-of direction)))))
      (setf color (%dimension-setting host "DIMCLRT" 0))
      (draw "MTEXT" "AcDbMText" (cons 10 (copy-list (look-at look)))
            (cons 40 (%dimension-variable host "DIMTXT" 2.5d0)) (cons 41 0.0d0) (cons 71 5)
            (cons 72 1) (cons 1 (look-text look)) (cons 7 "Standard")
            (cons 11 (cond ((and turned (/= 0 turned)) (%spatial (%direction turned)))
                           ;; DIMTIH: always horizontal
                           ((eql 1 (%dimension-setting host "DIMTIH" 0)) (list 1.0d0 0.0d0 0.0d0))
                           (t (%spatial (%direction (look-angle look))))))))
    name))

;;; --- The entity --------------------------------------------------------------------

(defvar *redrawn-dimension-block* nil
  "The name of the block to draw a dimension in, when it is there already.")

(defun %dimension-groups (host look marker flags measure &key (at-10 nil) (at-13 nil) (at-14 nil)
                                                           (at-15 nil) (at-16 nil) (angle 0.0d0)
                                                           (type "DIMENSION") more)
  "The groups of a dimension of the class MARKER, whose block draws LOOK."
  (let ((zero (list 0.0d0 0.0d0 0.0d0)))
    (flet ((at (code point) (cons code (copy-list (or point zero)))))
      (append (%entity-head host type "AcDbDimension")
              (list (cons 280 0) (cons 2 (%draw-dimension host
                                               (or *redrawn-dimension-block*
                                                   (%new-dimension-block host))
                                               look))
                    (at 10 at-10) (at 11 (look-at look)) (at 12 nil) (cons 70 flags) (cons 1 "")
                    (cons 71 5) (cons 72 1) (cons 41 1.0d0) (cons 42 measure) (cons 73 0)
                    (cons 74 0) (cons 75 0) (cons 52 0.0d0) (cons 53 0.0d0) (cons 54 0.0d0)
                    (cons 51 0.0d0) (cons 210 (list 0.0d0 0.0d0 1.0d0))
                    (cons 3 (or (%sysvar-value host "DIMSTYLE" nil) "Standard"))
                    (cons 100 marker) (at 13 at-13) (at 14 at-14) (at 15 at-15))
              (cond
                ((string= type "DIMENSION")
                 (list* (at 16 at-16) (cons 40 0.0d0) (cons 50 angle) more))
                ((string= type "LARGE_RADIAL_DIMENSION") (list (at 16 at-16) (cons 40 0.0d0)))
                (t (append (list (cons 70 0) (cons 40 0.0d0) (cons 41 0.0d0) (cons 71 0)
                                 (at 16 nil) (at 17 nil))
                           more)))))))

(defun %placed-text ()
  "Where the text of the entity that is drawn again was put by hand, or NIL."
  (and *dimension-data* (logtest 128 (%group *dimension-data* 70 0))
       (%3d (%group *dimension-data* 11))))

(defun %linear-look (host from to angle line-point text)
  "(values LOOK END) of a dimension between FROM and TO, its line at ANGLE through LINE-POINT;
END is where the line meets the extension of TO."
  (let* ((u (%direction angle)) (n (%left-of u))
         (dot (lambda (a b) (reduce #'+ (mapcar #'* a b))))
         (height (funcall dot (%flat line-point) n))
         (beyond (%dimension-variable host "DIMEXE" 1.25d0))
         (one (%arrowhead host "DIMBLK1")) (two (%arrowhead host "DIMBLK2")))
    (flet ((foot (p) (%v+ (%v* (funcall dot p u) u) (%v* height n)))
           (away (p foot) (let ((v (%v- foot p))) (if (< (%vlen v) 1d-10) n (%vunit v))))
           (on (variable) (eql 1 (%dimension-setting host variable 0))))
      (let* ((a (foot (%flat from))) (b (foot (%flat to)))
             (reading (%readable-angle angle))
             (toward (if (< (%vlen (%v- b a)) 1d-10) u (%vunit (%v- b a))))
             (above (%text-above host text))
             ;; the arrowheads take a part of the line: the text is in the middle of the rest
             (first-end (%v+ a (%v* (%arrowhead-length host one) toward)))
             (second-end (%v- b (%v* (%arrowhead-length host two) toward)))
             (justification (%dimension-setting host "DIMJUST" 0))
             (middle (case justification
                       (1 (%v+ first-end (%v* (+ (%dimension-gap host) (%text-beyond host text)) toward)))
                       (2 (%v- second-end (%v* (+ (%dimension-gap host) (%text-beyond host text)) toward)))
                       (t (%v* 0.5d0 (%v+ first-end second-end))))))
        (flet ((extension (p foot)
                 (let ((d (away p foot)))
                   (if (< (%vlen (%v- foot p)) 1d-10)
                       (list p p :extension)
                       (list (%v+ p (%v* (%dimension-variable host "DIMEXO" 0.625d0) d))
                             (%v+ foot (%v* beyond d)) :extension)))))
          (when (member justification '(3 4))
            ;; along the extension line
            (destructuring-bind (p foot) (if (eql justification 3)
                                             (list (%flat from) a)
                                             (list (%flat to) b))
              (let ((d (away p foot)))
                (setf reading (%readable-angle (%angle-of d))
                      middle (%v+ foot (%v* (+ beyond (%text-beyond host text))
                                            d))))))
          (values (make-dimension-look
                   :lines (append (unless (on "DIMSE1") (list (extension (%flat from) a)))
                                  (unless (on "DIMSE2") (list (extension (%flat to) b)))
                                  (list (list (if (on "DIMSD1") middle a) (if (on "DIMSD2") middle b))))
                   :arrows (append (unless (on "DIMSD1") (list (list a (%v* -1 toward) one)))
                                   (unless (on "DIMSD2") (list (list b toward two))))
                   :text text :angle reading
                   :at (or (%placed-text)
                           (%spatial (%v+ middle (%v* above (%left-of (%direction reading))))
                                     (third line-point))))
                  (%spatial b (third line-point))))))))

(defun %add-dim-aligned (host owner from to text-point)
  (declare (ignore owner))
  (let* ((method "AddDimAligned")
         (from (%point-argument from method)) (to (%point-argument to method))
         (length (%vlen (%v- to from)))
         (angle (if (< length 1d-10) 0.0d0 (%angle-of (%v- to from)))))
    (multiple-value-bind (look end)
        (%linear-look host from to angle (%point-argument text-point method)
                      (%dimension-text host (%scaled-measure host length)))
      (%dimension-groups host look "AcDbAlignedDimension" 33 (%scaled-measure host length)
                         :at-10 end :at-13 from :at-14 to))))

(defun %add-dim-rotated (host owner from to line-point angle)
  (declare (ignore owner))
  (let* ((method "AddDimRotated")
         (from (%point-argument from method)) (to (%point-argument to method))
         (angle (%number-argument angle method))
         (length (abs (reduce #'+ (mapcar #'* (%flat (%v- to from)) (%direction angle))))))
    (multiple-value-bind (look end)
        (%linear-look host from to angle (%point-argument line-point method)
                      (%dimension-text host (%scaled-measure host length)))
      (%dimension-groups host look "AcDbAlignedDimension" 32 (%scaled-measure host length)
                         :at-10 end :at-13 from :at-14 to :angle angle
                         :more (list (cons 100 "AcDbRotatedDimension"))))))

(defun %add-dim-ordinate (host owner point end x-axis)
  "The distance of POINT from the origin of the drawing, along x when X-AXIS is true."
  (declare (ignore owner))
  (let* ((method "AddDimOrdinate")
         (point (%point-argument point method)) (end (%point-argument end method))
         (x-p (%com-true-p x-axis))
         (measure (%scaled-measure host (abs (if x-p (first point) (second point)))))
         (text (%dimension-text host measure))
         (away (if x-p (- (second end) (second point)) (- (first end) (first point))))
         (beyond (* (if (minusp away) -1 1) (%text-beyond host text)))
         (above (%text-above host text)))
    (%dimension-groups
     host
     (make-dimension-look
      :lines (list (list (%flat point) (%flat end))) :text text
      :angle (if x-p (/ pi 2) 0.0d0)
      :at (if x-p
              (list (- (first end) above) (+ (second end) beyond) 0.0d0)
              (list (+ (first end) beyond) (+ (second end) above) 0.0d0)))
     "AcDbOrdinateDimension" (if x-p 102 38) measure :at-13 point :at-14 end)))

(defun %round-look (host center chord leader text over)
  "The look of a radius or a diameter: a line out of the circle at CHORD, the TEXT at the end
of LEADER, or after two arrows when it is shorter; OVER the line or in it."
  (let* ((radius (%vlen (%v- chord center)))
         (out (if (plusp radius) (%vunit (%v- chord center)) (list 1.0d0 0.0d0)))
         (arrows (* 2 (%dimension-variable host "DIMASZ" 2.5d0)))
         (reading (%readable-angle (%angle-of out)))
         (distance (if (< leader arrows) (+ arrows (%text-beyond host text)) leader))
         (middle (%v+ chord (%v* distance out))))
    (make-dimension-look
     :lines (list (list chord (%v+ chord (%v* (max arrows (if over distance leader)) out))))
     :arrows (list (list chord (%v* -1 out) (%arrowhead host "DIMBLK2")))
     :text text :angle reading
     :at (or (%placed-text) (%spatial (if over
                       (%v+ middle (%v* (%text-above host text) (%left-of (%direction reading))))
                       middle))))))

(defun %add-dim-radial (host owner center chord leader)
  (declare (ignore owner))
  (let* ((method "AddDimRadial")
         (center (%point-argument center method)) (chord (%point-argument chord method))
         (leader (%number-argument leader method)) (radius (%vlen (%v- chord center)))
         (measure (%scaled-measure host radius)) (text (%dimension-text host measure "R"))
         ;; a text that was given its place: BricsCAD for any leader
         (placed (if (%bricscad-p)
                     (plusp leader)
                     (>= leader (* 2 (%dimension-variable host "DIMASZ" 2.5d0))))))
    (%dimension-groups host (%round-look host (%flat center) (%flat chord) leader text (not placed))
                       "AcDbRadialDimension" (if placed 164 36) measure
                       :at-10 center :at-15 chord)))

(defun %add-dim-diametric (host owner chord far-chord leader)
  (declare (ignore owner))
  (let* ((method "AddDimDiametric")
         (chord (%point-argument chord method)) (far-chord (%point-argument far-chord method))
         (leader (%number-argument leader method)) (diameter (%vlen (%v- chord far-chord)))
         (measure (%scaled-measure host diameter))
         (text (%dimension-text host measure (string (code-char 216))))
         (placed (plusp leader)))
    (%dimension-groups host
                       (%round-look host (%v* 0.5d0 (%v+ (%flat chord) (%flat far-chord)))
                                    (%flat chord) leader text (not placed))
                       "AcDbDiametricDimension" (if placed 163 35) measure
                       :at-10 far-chord :at-15 chord)))

;;; --- A radius with a jog ------------------------------------------------------------------
;;;
;;; The dimension line starts at the override center, parallel to the radius of the chord
;;; point, crosses to that radius at the jog, and goes on it to the chord point.

(defconstant +smallest-jog-angle+ 0.08726d0 "5 degrees, but for what is lost in writing it.")
(defconstant +largest-jog-angle+ 1.5709d0 "90 degrees.")

(defun %jog-place (jog middle out override radius away)
  "How far on the line through MIDDLE, along OUT, the jog is that is asked for at JOG; OVERRIDE
is how far the override center is, along OUT and from the line, RADIUS how far the chord point.
BricsCAD draws the jog through the point: AWAY, times how far that is from the line, is what
the jog moves back by. AutoCAD turns the point onto the line, about the one as far before the
override center as the line is from it; a jog that would not be between the override center
and the chord point goes in the middle."
  (let ((along (%dot-product (%v- jog middle) out)))
    (if (%bricscad-p)
        (- along (%dot-product (%v- jog middle) away))
        (destructuring-bind (override gap) override
          (let* ((base (- override gap))
                 (place (+ base (%vlen (%v- jog (%v+ middle (%v* base out)))))))
            (if (or (< along base) (> place radius)) (/ (+ override radius) 2) place))))))

(defun %jogged-look (host center chord override jog angle text)
  "(values LOOK JOG) for the points in the plane of the dimension; JOG is where it is."
  (let* ((radius (%vlen (%v- chord center)))
         (out (if (plusp radius) (%vunit (%v- chord center)) (list 1.0d0 0.0d0)))
         (arm (%v- override center))
         (across (%v- arm (%v* (%dot-product arm out) out)))
         (middle (%v+ center (%v* 0.5d0 across)))
         (place (%jog-place jog middle out
                            (list (%dot-product arm out) (/ (%vlen across) 2)) radius
                            (%v* (/ (tan angle)) (%vunit across))))
         (half (/ (%vlen across) 2 (tan angle)))
         (far (%v+ (%v+ center across) (%v* (+ place half) out)))
         (near (%v+ center (%v* (- place half) out)))
         (arrow (%dimension-variable host "DIMASZ" 2.5d0))
         (back (- radius arrow)) (reading (%readable-angle (%angle-of out)))
         ;; AutoCAD: beyond the chord when there is no room
         (at (if (and (not (%bricscad-p)) (<= (- back (- place half)) arrow))
                 (+ radius arrow (%text-beyond host text))
                 (/ (+ (- place half) back) 2))))
    (values
     (make-dimension-look
      :lines (list (list override far)
                   (if (%bricscad-p) (list near far) (list far near))
                   (list near (%v+ center (%v* back out))))
      :arrows (list (list chord out (%arrowhead host "DIMBLK2")))
      :text text :angle reading
      :at (or (%placed-text)
              (%spatial (%v+ (%v+ center (%v* at out))
                             (%v* (%text-above host text) (%left-of (%direction reading)))))))
     (%spatial (if (%bricscad-p) jog (%v+ middle (%v* place out)))))))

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
          (t (values (/ 180 pi) (string (code-char 176)))))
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

(defun %angular-look (host center ends start sweep radius text)
  (let* ((middle (+ start (/ sweep 2))) (stop (+ start sweep))
         (reading (%readable-angle (- middle (/ pi 2)))))
    (flet ((at (r a) (%v+ center (%v* r (%direction a)))))
      (make-dimension-look
       :lines (loop for end in ends for a in (list start stop) for variable in '("DIMSE1" "DIMSE2")
                    unless (eql 1 (%dimension-setting host variable 0))
                      collect (list end (at (+ radius (%dimension-variable host "DIMEXE" 1.25d0)) a)
                                    :extension))
       :arcs (list (list (%spatial center) radius (mod start (* 2 pi)) (mod stop (* 2 pi))))
       :arrows (list (list (at radius start) (%direction (- start (/ pi 2)))
                           (%arrowhead host "DIMBLK1"))
                     (list (at radius stop) (%direction (+ stop (/ pi 2)))
                           (%arrowhead host "DIMBLK2")))
       :text text :angle reading
       :at (or (%placed-text)
               (%spatial (%v+ (at radius middle)
                              (%v* (%text-above host text)
                                   (%left-of (%direction reading))))))))))

(defun %angular-parts (host method center first-end second-end text-point rays arc)
  "(values GROUP-POINTS LOOK MEASURE POINT): what the angular dimensions share. The dimension
line goes through TEXT-POINT, in the sector of RAYS (2 or 4) that has it; POINT is a third
of the way on it."
  (let* ((center (%point-argument center method)) (a (%point-argument first-end method))
         (b (%point-argument second-end method)) (at (%point-argument text-point method))
         (c (%flat center)) (toward (%v- (%flat at) c)) (radius (%vlen toward))
         (first-angle (%angle-of (%v- (%flat a) c))) (second-angle (%angle-of (%v- (%flat b) c)))
         (angles (if (= rays 4)
                     (list first-angle second-angle (+ first-angle pi) (+ second-angle pi))
                     (list first-angle second-angle))))
    (when (zerop radius) (%invalid-argument method "text point"))
    (multiple-value-bind (start sweep) (%sector angles (%angle-of toward))
      (let* ((measure (if arc (* sweep (%vlen (%v- (%flat a) c))) sweep))
             (text (if arc
                       (%dimension-text host measure)
                       (%overridden-text (%angle-text host sweep))))
             (ends (if (< (abs (sin (/ (- first-angle start) 2))) 1d-9)
                       (list (%flat a) (%flat b))
                       (list (%flat b) (%flat a)))))
        (values (list center a b)
                (%angular-look host c ends start sweep radius text)
                measure
                (%spatial (%v+ c (%v* radius (%direction (+ start (/ sweep 3)))))))))))

(defun %add-dim-angular (host owner center first-end second-end text-point)
  "Between two lines: the text can be in any of the four sectors they make."
  (declare (ignore owner))
  (multiple-value-bind (points look measure point)
      (%angular-parts host "AddDimAngular" center first-end second-end text-point 4 nil)
    (destructuring-bind (center a b) points
      (%dimension-groups host look "AcDb2LineAngularDimension" 34 measure
                         :at-10 b :at-13 center :at-14 a :at-15 center :at-16 point))))

(defun %add-dim-3-point-angular (host owner center first-end second-end text-point)
  (declare (ignore owner))
  (multiple-value-bind (points look measure point)
      (%angular-parts host "AddDim3PointAngular" center first-end second-end text-point 2 nil)
    (destructuring-bind (center a b) points
      (%dimension-groups host look "AcDb3PointAngularDimension" 37 measure
                         :at-10 point :at-13 a :at-14 b :at-15 center))))

(defun %add-dim-arc (host owner center first-end second-end arc-point)
  (declare (ignore owner))
  (multiple-value-bind (points look measure point)
      (%angular-parts host "AddDimArc" center first-end second-end arc-point 2 t)
    (destructuring-bind (center a b) points
      (%dimension-groups host look "AcDbArcDimension" (if (%bricscad-p) 40 37) measure
                         :at-10 point :at-13 a :at-14 b :at-15 center :type "ARC_DIMENSION"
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
                                      collect (cons code (%point-argument point "Add3DFace")))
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
    ("AddTolerance" 3 3 %add-tolerance))
  "(METHOD FEWEST MOST FUNCTION): FUNCTION takes the host, the block that owns the entity, and
the arguments, and returns the groups of the entity, or its ename when it made it.")

(defun %creation-method (host object name)
  "The function (HOST OBJECT ARGS) of the method NAME of OBJECT, which makes an entity in a
block or adds a loop to a hatch, or NIL."
  (let ((kind (cador-com-object-collection-kind object)))
    (if (and (consp kind) (eq :block-entities (car kind)))
        (let ((entry (assoc name *creation-methods* :test #'string-equal)))
          (and entry
               (destructuring-bind (method fewest most function) entry
                 (lambda (host object args)
                   (declare (ignore object))
                   (unless (<= fewest (length args) most)
                     (%invalid-argument method "number of arguments"))
                   (let* ((owner (%space-owner-name kind))
                          (made (apply function host owner args)))
                     (%of-current-material
                      host
                      (host-vlax-ename->vla-object
                       host (if (listp made) (%create-entity host owner made method) made))))))))
        (%hatch-method host object name))))
