(in-package #:clautolisp.cador)

;;;; The commands that make and edit dimensions: DIMLINEAR, DIMALIGNED, DIMRADIUS, DIMDIAMETER,
;;;; DIMANGULAR, DIMARC, DIMJOGGED, DIMORDINATE, DIMCONTINUE, DIMBASELINE, DIMCENTER, LEADER, DIMEDIT,
;;;; DIMTEDIT, DIMOVERRIDE and -DIMSTYLE. As BricsCAD V26 answered on 2026-12-24
;;;; (probes/sunset/probe-dimension-commands.lsp, -2 and -3). The pictures are those of the AddDim...
;;;; methods (dimension-creation.lisp).

;;; --- The variables that are not as in the style ------------------------------------------

(defun %dimstyle-value (host style name)
  "The variable NAME in the dimension style STYLE; the handle of a block, a text style or a linetype."
  (let ((code (second (assoc name *dimension-variables* :test #'equal)))
        (record (cador-find-table-record host :dimstyle style)))
    (or (and record (%group (symbol-table-record-data record) code))
        (%style-default style name code))))

(defun %dimension-handle-table (name)
  "The table of the record whose handle the variable NAME has."
  (cond ((string= name "DIMTXSTY") :style)
        ((member name '("DIMLTYPE" "DIMLTEX1" "DIMLTEX2") :test #'string=) :ltype)
        (t :block-record)))

(defun %dimension-name-of-handle (host name value)
  "What the system variable NAME says for VALUE, the handle its style has."
  (or (%record-name-of-handle host (%dimension-handle-table name) value) ""))

(defun %dimension-group-value (host name value)
  "VALUE, of the system variable NAME, as a style or the extended data have it; NIL for none."
  (let ((group (third (assoc name *dimension-variables* :test #'equal)))
        (value (if (stringp value) value (or (%com-string value) value))))
    (cond ((string= name "DIMDSEP") (char-code (%separator-character value)))
          ((eql group 1005)
           (let ((table (%dimension-handle-table name)))
             (cond ((not (stringp value)) nil)
                   ((eq table :block-record) (%arrowhead-handle host value))
                   (t (let ((record (cador-find-table-record host table value)))
                        (and record (symbol-table-record-id record)))))))
          ((eql group 1040) (and (realp value) (%num value)))
          ((eql group 1070) (and (integerp value) value))
          (t (and (stringp value) value)))))

(defun %as-in-style-p (host style name value)
  "Whether VALUE, of the system variable NAME, is the one of STYLE."
  (let ((old (%dimstyle-value host style name))
        (group (third (assoc name *dimension-variables* :test #'equal)))
        (value (or (%com-string value) value)))
    (cond ((null value) t)
          ((string= name "DIMDSEP") (eql (%separator-character value) (%separator-character old)))
          ((eql group 1005)
           (let ((old (%dimension-name-of-handle host name old)))
             (or (equalp old value)
                 (and (string= old "")
                      (member value '("" "Standard" "ByBlock" "_ClosedFilled" "ClosedFilled")
                              :test #'equalp)
                      t))))
          ((null old) t)
          ((and (realp old) (realp value)) (< (abs (- old value)) 1d-9))
          (t (equal old value)))))

(defun %style-differences (host)
  "The (CODE . (XDATA-GROUP . VALUE)) of the dimension variables that are not as in the current
style, in the order of their names."
  (let ((style (%current-dimstyle-name host)))
    (loop for (name code group) in (sort (copy-list *dimension-variables*) #'string< :key #'first)
          for value = (%sysvar-value host name nil)
          for new = (and (not (%as-in-style-p host style name value))
                         (%dimension-group-value host name value))
          when new collect (cons code (cons group new)))))

(defun %overrides-by-name (overrides)
  "The (CODE . (XDATA-GROUP . VALUE)) of OVERRIDES in the order of the names of the variables."
  (stable-sort (copy-list overrides) #'string<
               :key (lambda (pair)
                      (or (first (find (car pair) *dimension-variables* :key #'second)) ""))))

(defun %with-style-differences (host data)
  "The new dimension or leader DATA with the variables that are not as in the style, but for those it has."
  (let* ((own (%dimension-overrides data))
         (more (remove-if (lambda (pair) (assoc (car pair) own)) (%style-differences host))))
    (if more
        (%put-dimension-overrides host data (%overrides-by-name (append own more)))
        data)))

(defun %put-overrides-by-name (host data names-and-values)
  "DATA with these variables set in it, among the others by their names."
  (let ((overrides (%dimension-overrides data)))
    (loop for (name value) on names-and-values by #'cddr
          do (destructuring-bind (code group) (rest (assoc name *dimension-variables* :test #'equal))
               (setf overrides (acons code (cons group value)
                                      (remove code overrides :key #'car)))))
    (%put-dimension-overrides host data (%overrides-by-name overrides))))

;;; --- What the commands read -------------------------------------------------------------------

(defun %into-ucs (point)
  "POINT, of the world, in the UCS of the command."
  (if (and point *command-ucs*) (%move-point (%frame-inverse *command-ucs*) (%3d point)) point))

(defun %take-point (tokens)
  "(values POINT REST) of the first of TOKENS that is a point; :RETURN, or NIL at their end."
  (loop
    (let ((token (first tokens)))
      (cond ((or (null tokens) (%note-input-end token)) (return (values nil tokens)))
            ((equal token "") (return (values :return (rest tokens))))
            ((%command-token-point token)
             (return (values (%command-token-point token) (rest tokens))))
            (t (pop tokens))))))

(defun %take-point-or-pick (host tokens)
  "(values POINT ENTITY REST PICK): a point, or after a RETURN the entity that is picked, and where."
  (multiple-value-bind (point rest) (%take-point tokens)
    (if (eq point :return)
        (multiple-value-bind (entity at rest) (%take-dimension-pick host rest)
          (values nil entity rest at))
        (values point nil rest nil))))

(defun %take-dimension-pick (host tokens)
  "(values ENTITY POINT REST), POINT in the UCS."
  (cond ((or (null tokens) (%note-input-end (first tokens))) (values nil nil tokens))
        ((and (stringp (first tokens)) (%command-token-point (first tokens)))
         (let ((point (%command-token-point (first tokens))))
           (values (%pick-entity host (%xy (if *command-ucs*
                                               (%move-point (%frame-motion *command-ucs*) point)
                                               point)))
                   point (rest tokens))))
        (t (multiple-value-bind (entity point rest) (%take-pick host tokens)
             (values entity point (if entity rest (rest tokens)))))))

(defun %take-angle (tokens)
  "(values ANGLE REST), in radians."
  (%take-layer-value tokens (lambda (token)
                              (let ((n (%command-token-number token))) (and n (* n (/ pi 180)))))
                     nil))

(defun %take-line-place (tokens &optional options)
  "(values POINT ANSWERS REST): where the line or the text goes, after the options Mtext, Text and
Angle, and those of OPTIONS, (KEY . SPELLINGS). ANSWERS is a list (KEY VALUE ...); without a point
there is no dimension."
  (let ((answers '()))
    (flet ((store (key value) (setf (getf answers key) value)))
      (loop
        (let* ((token (first tokens))
               (option (find-if (lambda (option) (apply #'%command-option-p token (rest option)))
                                options)))
          (cond ((or (null tokens) (%note-input-end token)) (return (values nil answers tokens)))
                ((equal token "") (return (values nil answers (rest tokens))))
                ((%command-token-point token)
                 (return (values (%command-token-point token) answers (rest tokens))))
                (option
                 (pop tokens)
                 (store (first option) t)
                 (when (eq (first option) :rotated)
                   (multiple-value-bind (angle rest) (%take-angle tokens)
                     (setf tokens rest)
                     (store :rotated angle))))
                ((%command-option-p token "t" "text")
                 (pop tokens)
                 (unless (%note-input-end (first tokens))
                   (when (%text-token (first tokens)) (store :text (first tokens)))
                   (pop tokens)))
                ;; the editor: AutoCAD takes the next string for its text, BricsCAD does not read it
                ((%command-option-p token "m" "mtext")
                 (pop tokens)
                 (unless (%note-input-end (first tokens))
                   (when (and (eq (%current-product) :autocad) (%text-token (first tokens)))
                     (store :text (first tokens)))
                   (pop tokens)))
                ((%command-option-p token "a" "angle")
                 (multiple-value-bind (angle rest) (%take-angle (rest tokens))
                   (setf tokens rest)
                   (store :angle angle)))
                (t (pop tokens))))))))

(defun %add-command-dimension (host answers function &optional place)
  "Make the dimension whose groups FUNCTION returns, with the :TEXT and the :ANGLE of ANSWERS and its
text at PLACE; its entity."
  (let* ((text (getf answers :text)) (angle (getf answers :angle)) (*command-place-p* t)
         (*dimension-data* (append (list (cons 3 (%current-dimstyle-name host))
                                         (cons 70 (if place 128 0)))
                                   (and place (list (cons 11 place)))
                                   (and text (list (cons 1 text)))
                                   (and angle (list (cons 53 angle)))))
         (groups (handler-case (funcall function)
                   (clautolisp.autolisp-runtime:autolisp-runtime-error ()
                     (%note-refused-input "~A, from which no dimension can be made" "the points")
                     nil))))
    (when groups
      (when text (setf groups (%put-group groups 1 text)))
      (when angle (setf groups (%put-group groups 53 angle)))
      (%command-entity host (%with-style-differences host groups))
      (%newest-entity host))))

(defun %newest-entity (host)
  (let ((ename (host-entlast host)))
    (and ename (cador-find-entity-by-handle
                host (clautolisp.autolisp-runtime:autolisp-ename-value ename)))))

;;; --- DIMLINEAR and DIMALIGNED ----------------------------------------------------------------------

(defun %round-geometry (entity)
  "(values CENTER RADIUS START STOP) of a circle or an arc in the UCS; START is NIL for a circle."
  (let* ((data (entity-handle-data entity))
         (center (%into-ucs (%3d (%group data 10))))
         (turn (if *command-ucs*
                   (plane-turn (%plane-motion (%frame-inverse *command-ucs*) '(0 0 1)))
                   0)))
    (values center (%num (%group data 40))
            (and (eq :arc (entity-handle-kind entity)) (+ turn (%num (%group data 50))))
            (and (eq :arc (entity-handle-kind entity)) (+ turn (%num (%group data 51)))))))

(defun %on-circle (center radius angle)
  (%spatial (%along (%flat center) radius (%direction angle)) (third center)))

(defun %linear-angle (from to place answers)
  "The angle of the line of DIMLINEAR: upright when PLACE is beside the box of FROM and TO, not over
or under it."
  (flet ((within-p (value a b)
           ;; AutoCAD: on the edge is not beside
           (funcall (if (eq (%current-product) :autocad) #'< #'<=) (min a b) value (max a b))))
    (cond ((getf answers :horizontal) 0.0d0)
          ((getf answers :vertical) (/ pi 2))
          ((getf answers :rotated))
          ((and (within-p (second place) (second from) (second to))
                (not (within-p (first place) (first from) (first to))))
           (/ pi 2))
          (t 0.0d0))))

(defun %linear-dimension (host tokens aligned)
  (multiple-value-bind (from entity tokens pick) (%take-point-or-pick host tokens)
    (let ((to nil) (center nil) (radius nil))
      (if from
          (multiple-value-setq (to tokens) (%take-point tokens))
          (case (and entity (entity-handle-kind entity))
            (:line (setf from (%into-ucs (%3d (%entity-group-value entity 10)))
                         to (%into-ucs (%3d (%entity-group-value entity 11)))))
            (:arc (multiple-value-bind (center radius start stop) (%round-geometry entity)
                    (setf from (%on-circle center radius start) to (%on-circle center radius stop))))
            (:circle (multiple-value-setq (center radius) (%round-geometry entity)))))
      (multiple-value-bind (place answers tokens)
          (%take-line-place tokens (unless aligned '((:horizontal "h" "horizontal") (:vertical "v" "vertical")
                                                     (:rotated "r" "rotated"))))
        (when (and place (or center (and (consp from) (consp to))))
          (let ((angle (if center
                           (if aligned
                               (if pick (%angle-of (%v- (%flat pick) (%flat center))) 0.0d0)
                               (%linear-angle (%v- center (list radius radius 0)) (%v+ center (list radius radius 0))
                                              place answers))
                           (unless aligned (%linear-angle from to place answers)))))
            (when center
              (setf from (%on-circle center radius angle) to (%on-circle center radius (+ angle pi))))
            (%add-command-dimension
             host answers (lambda ()
                            (if aligned
                                (%add-dim-aligned host nil from to place)
                                (%add-dim-rotated host nil from to place angle))))))
        tokens))))

(defun %cmd-dimlinear (host tokens) (%linear-dimension host tokens nil))
(defun %cmd-dimaligned (host tokens) (%linear-dimension host tokens t))

;;; --- DIMRADIUS, DIMDIAMETER, DIMJOGGED, DIMARC, DIMCENTER ----------------------------------------------

(defun %take-round (host tokens &optional (kinds '(:circle :arc)))
  "(values ENTITY REST) of the first picked circle or arc."
  (loop
    (when (or (null tokens) (equal (first tokens) "") (%note-input-end (first tokens)))
      (return (values nil tokens)))
    (multiple-value-bind (entity at rest) (%take-dimension-pick host tokens)
      (declare (ignore at))
      (setf tokens rest)
      (when (and entity (member (entity-handle-kind entity) kinds)) (return (values entity tokens))))))

(defun %arc-to-chord (host radius start stop angle)
  "The (FROM TO) of the arc that goes from the one between START and STOP to the chord point at ANGLE
out of it, or NIL when it is on it."
  (let* ((circle (* 2 pi)) (sweep (mod (- stop start) circle)) (at (mod (- angle start) circle))
         (gap (/ (%dimension-variable host "DIMEXO" 0.625d0) radius))
         (beyond (/ (%dimension-variable host "DIMEXE" 1.25d0) radius)))
    (cond ((<= at sweep) nil)
          ((<= (- at sweep) (- circle at))
           (list (mod (+ stop gap) circle) (mod (+ angle beyond) circle)))
          (t (list (mod (- angle beyond) circle) (mod (- start gap) circle))))))

(defun %round-dimension (host tokens diameter)
  (multiple-value-bind (entity tokens) (%take-round host tokens)
    (unless entity (return-from %round-dimension tokens))
    (multiple-value-bind (place answers tokens) (%take-line-place tokens)
      (when place
        (multiple-value-bind (center radius start stop) (%round-geometry entity)
          (let* ((way (%v- (%flat place) (%flat center)))
                 (angle (if (< (%vlen way) 1d-10) 0.0d0 (%angle-of way)))
                 (chord (%on-circle center radius angle))
                 (*arc-to-chord* (and start
                                      (let ((arc (%arc-to-chord host radius start stop angle)))
                                        (and arc (list* (%flat center) radius arc))))))
            (%add-command-dimension
             host answers
             (lambda ()
               (if diameter
                   (%add-dim-diametric host nil chord (%on-circle center radius (+ angle pi)) 1.0d0)
                   (%add-dim-radial host nil center chord 1.0d0)))
             (%spatial place)))))
      tokens)))

(defun %cmd-dimradius (host tokens) (%round-dimension host tokens nil))
(defun %cmd-dimdiameter (host tokens) (%round-dimension host tokens t))

(defun %cmd-dimjogged (host tokens)
  "DIMJOGGED: a circle or an arc, the center instead of its own, the place of the line, that of the jog."
  (multiple-value-bind (entity tokens) (%take-round host tokens)
    (unless entity (return-from %cmd-dimjogged tokens))
    (multiple-value-bind (override tokens) (%take-point tokens)
      (multiple-value-bind (place answers tokens) (%take-line-place tokens)
        (multiple-value-bind (jog tokens) (if place (%take-point tokens) (values nil tokens))
          (when (and (consp override) place (consp jog))
            (multiple-value-bind (center radius) (%round-geometry entity)
              (let* ((angle (%angle-of (%v- (%flat place) (%flat center)))) (out (%direction angle))
                     (arm (%v- (%flat override) (%flat center)))
                     (across (%v- arm (%v* (%dot-product arm out) out)))
                     ;; the middle of the jog is as far as the point, between the two lines
                     (jog (%spatial (%along (%along (%flat center) 0.5d0 across)
                                            (%dot-product (%v- (%flat jog) (%flat center)) out) out)
                                    (third center))))
                (%add-command-dimension
                 host answers
                 (lambda ()
                   ;; the text is one that was placed
                   (let ((groups (%add-dim-radial-large
                                  host nil center (%on-circle center radius angle) override jog
                                  (%num (%dimension-setting host "DIMJOGANG" (/ pi 4))))))
                     (%put-group groups 70 (logior 128 (%group groups 70 0)))))))))
          tokens)))))

(defun %cmd-dimarc (host tokens)
  "DIMARC: an arc, the place of the line."
  (multiple-value-bind (entity tokens) (%take-round host tokens '(:arc))
    (unless entity (return-from %cmd-dimarc tokens))
    (multiple-value-bind (place answers tokens) (%take-line-place tokens)
      (when place
        (multiple-value-bind (center radius start stop) (%round-geometry entity)
          (%add-command-dimension
           host answers
           (lambda ()
             (%add-dim-arc host nil center (%on-circle center radius start)
                           (%on-circle center radius stop) place)))))
      tokens)))

(defun %cmd-dimcenter (host tokens)
  "DIMCENTER: DIMCEN is the half of the mark; a negative one adds the lines of the axes."
  (multiple-value-bind (entity tokens) (%take-round host tokens)
    (let ((size (%dimension-variable host "DIMCEN" 2.5d0)))
      (when (and entity (/= 0 size))
        (multiple-value-bind (center radius) (%round-geometry entity)
          (destructuring-bind (x y z) center
            (flet ((line (dx0 dy0 dx1 dy1)
                     (%command-entity host (list (cons 0 "LINE") (cons 8 (%current-layer-name host))
                                                 (cons 10 (list (+ x dx0) (+ y dy0) z))
                                                 (cons 11 (list (+ x dx1) (+ y dy1) z))))))
              (let* ((mark (abs size)) (from (* 2 mark)) (to (+ radius mark)))
                (line (- mark) 0 mark 0)
                (line 0 (- mark) 0 mark)
                (when (and (minusp size) (< from to))
                  (line (- from) 0 (- to) 0) (line from 0 to 0)
                  (line 0 (- from) 0 (- to)) (line 0 from 0 to)))))))
      tokens)))

;;; --- DIMANGULAR and DIMORDINATE ---------------------------------------------------------------------------

(defun %cmd-dimangular (host tokens)
  "DIMANGULAR: an arc; a circle and a point; two lines; or RETURN, the vertex and two points."
  (let ((maker nil))
    (if (equal (first tokens) "")
        (let ((points '()))
          (pop tokens)
          (loop repeat 3
                do (multiple-value-bind (point rest) (%take-point tokens)
                     (setf tokens rest)
                     (if (consp point) (push point points) (return))))
          (when (= 3 (length points))
            (destructuring-bind (b a center) points
              (setf maker (lambda (place) (%add-dim-3-point-angular host nil center a b place))))))
        (multiple-value-bind (entity pick rest) (%take-dimension-pick host tokens)
          (setf tokens rest)
          (case (and entity (entity-handle-kind entity))
            (:arc (multiple-value-bind (center radius start stop) (%round-geometry entity)
                    (setf maker (lambda (place)
                                  (%add-dim-3-point-angular host nil center (%on-circle center radius start)
                                                            (%on-circle center radius stop) place)))))
            (:circle (multiple-value-bind (point rest) (%take-point tokens)
                       (setf tokens rest)
                       (when (and (consp point) pick)
                         (multiple-value-bind (center radius) (%round-geometry entity)
                           (let ((a (%on-circle center radius (%angle-of (%v- (%flat pick) (%flat center))))))
                             (setf maker (lambda (place)
                                           (%add-dim-3-point-angular host nil center a point place))))))))
            (:line (multiple-value-bind (other rest) (%take-round host tokens '(:line))
                     (setf tokens rest)
                     (when other
                       (flet ((end (entity code) (%into-ucs (%3d (%entity-group-value entity code)))))
                         ;; the line that is picked last is the first one on AutoCAD
                         (when (eq (%current-product) :autocad) (rotatef entity other))
                         (setf maker (lambda (place)
                                       (%add-dim-2-line-angular host (end entity 10) (end entity 11)
                                                                (end other 10) (end other 11) place))))))))))
    (when maker
      (multiple-value-bind (place answers rest) (%take-line-place tokens)
        (setf tokens rest)
        (when place (%add-command-dimension host answers (lambda () (funcall maker place))))))
    tokens))

(defun %cmd-dimordinate (host tokens)
  "DIMORDINATE: a point and the end of the line: the x when that is more over than beside it."
  (multiple-value-bind (point tokens) (%take-point tokens)
    (unless (consp point) (return-from %cmd-dimordinate tokens))
    (multiple-value-bind (end answers tokens) (%take-line-place tokens '((:x "x" "xdatum") (:y "y" "ydatum")))
      (when end
        (let* ((way (%v- end point))
               (x-p (cond ((getf answers :x) t)
                          ((getf answers :y) nil)
                          ;; as far over as beside: x on BricsCAD, y on AutoCAD
                          (t (funcall (if (eq (%current-product) :autocad) #'> #'>=)
                                      (abs (second way)) (abs (first way)))))))
          (%add-command-dimension
           host answers (lambda () (%add-dim-ordinate host nil point end (if x-p -1 0))))))
      tokens)))

;;; --- DIMCONTINUE and DIMBASELINE ------------------------------------------------------------------------------

(defun %series-kind (entity)
  "What sort of dimension can go on from ENTITY, or NIL."
  (and entity (eq :dimension (entity-handle-kind entity)) (not (entity-handle-deleted-p entity))
       (let ((class (%dimension-class (entity-handle-data entity))))
         (cond ((member class *linear-dimensions* :test #'equal) :linear)
               ((member class '("AcDb2LineAngularDimension" "AcDb3PointAngularDimension") :test #'equal)
                :angular)
               ((equal class "AcDbOrdinateDimension") :ordinate)))))

(defun %newest-series-dimension (host)
  (let ((newest nil))
    (clautolisp.drawing:map-entities (lambda (entity) (when (%series-kind entity) (setf newest entity)))
                                     (cador-active-drawing host))
    newest))

(defun %angular-ends (data)
  "(values CENTER FIRST SECOND AT) of the angular dimension DATA."
  (flet ((at (code) (%into-ucs (%3d (%group data code)))))
    (if (equal "AcDb3PointAngularDimension" (%dimension-class data))
        (values (at 15) (at 13) (at 14) (at 10))
        (let* ((a (at 13)) (b (at 14)) (c (at 15)) (d (at 10))
               (u (%v- (%flat b) (%flat a))) (v (%v- (%flat d) (%flat c))) (w (%v- (%flat c) (%flat a)))
               (cross (- (* (first u) (second v)) (* (second u) (first v))))
               (center (%spatial (%along (%flat a) (/ (- (* (first w) (second v)) (* (second w) (first v))) cross)
                                         u))))
          (values center (if (%nearer-p center b a) a b) (if (%nearer-p center d c) c d) (at 16))))))

(defun %linear-series-angle (data)
  (if (equal "AcDbRotatedDimension" (%dimension-class data))
      (%num (%group data 50 0.0d0))
      ;; AutoCAD goes on the other way
      (mod (+ (%angle-of (%v- (%flat (%3d (%group data 14))) (%flat (%3d (%group data 13)))))
              (if (eq (%current-product) :autocad) pi 0.0d0))
           (* 2 pi))))

(defun %next-dimension (host entity base baseline point)
  "Go on from the dimension ENTITY to POINT: from its extension line BASE, 13 or 14, or by default the
first one for a BASELINE and the second one otherwise. The new entity."
  (let* ((data (entity-handle-data entity)) (step (%dimension-variable host "DIMDLI" 3.75d0)))
    (flet ((at (code) (%into-ucs (%3d (%group data code)))))
      (ecase (%series-kind entity)
        (:linear
         (let* ((angle (%linear-series-angle data)) (n (%left-of (%direction angle)))
                (from (at (or base (if baseline 13 14)))) (line (at 10))
                (away (if (minusp (%dot-product (%v- (%flat line) (%flat from)) n)) -1 1))
                (place (if baseline (%along line (* away step) (append n (list 0.0d0))) line)))
           (%add-command-dimension
            host '() (lambda () (%add-dim-rotated host nil from point place angle)))))
        (:angular
         (multiple-value-bind (center first second place) (%angular-ends data)
           (flet ((turn (p) (%angle-of (%v- (%flat p) (%flat center))))
                  (between (a b) (let ((turn (mod (- b a) (* 2 pi)))) (min turn (- (* 2 pi) turn)))))
             (let* ((from (cond (base (if (eql base 13) first second))
                                (baseline first)
                                ((< (between (turn first) (turn point)) (between (turn second) (turn point)))
                                 first)
                                (t second)))
                    (start (turn from)) (sweep (mod (- (turn point) start) (* 2 pi)))
                    (middle (if (<= sweep pi) (+ start (/ sweep 2)) (- start (/ (- (* 2 pi) sweep) 2))))
                    (radius (+ (%vlen (%v- (%flat place) (%flat center))) (if baseline step 0))))
               (%add-command-dimension
                host '() (lambda ()
                           (%add-dim-3-point-angular host nil center from point
                                                     (%on-circle center radius middle))))))))
        (:ordinate
         (let* ((x-p (logtest 64 (%group data 70 0))) (across (if x-p #'first #'second))
                (old-end (at 14)) (place (funcall across point)) (old (funcall across old-end)))
           ;; not on the text before it
           (when (< (abs (- place old)) step)
             (setf place (if (minusp (- place (funcall across (at 13)))) (- old step) (+ old step))))
           (%add-command-dimension
            host '() (lambda ()
                       (%add-dim-ordinate host nil point
                                          (if x-p (list place (second old-end) 0.0d0)
                                              (list (first old-end) place 0.0d0))
                                          (if x-p -1 0))))))))))

(defun %dimension-series (host tokens baseline)
  "DIMCONTINUE and DIMBASELINE: points, Undo, Select; RETURN asks for a dimension, and a second one ends."
  (let ((entity (%newest-series-dimension host)) (base nil) (made '()))
    (flet ((select ()
             (multiple-value-bind (picked at rest) (%take-dimension-pick host tokens)
               (setf tokens rest)
               (when (%series-kind picked)
                 (setf entity picked base nil made '())
                 (when at
                   (let ((data (entity-handle-data picked)))
                     (flet ((away (code) (%vlen (%v- (%flat at) (%flat (%into-ucs (%3d (%group data code))))))))
                       (setf base (if (< (away 13) (away 14)) 13 14)))))))))
      (loop
        (let ((token (first tokens)))
          (cond ((or (null tokens) (%note-input-end token)) (return))
                ((equal token "")
                 (pop tokens)
                 (cond ((equal (first tokens) "") (pop tokens) (return))
                       ((or (null tokens) (%note-input-end (first tokens))) (return))
                       (t (select))))
                ((%command-option-p token "s" "select") (pop tokens) (select))
                ((%command-option-p token "u" "undo")
                 (pop tokens)
                 (when made
                   (destructuring-bind (new old old-base) (pop made)
                     (%erase-entity-and-run host new)
                     (setf entity old base old-base))))
                ((not entity) (select) (unless entity (return)))
                ((%command-token-point token)
                 (pop tokens)
                 (let ((new (%next-dimension host entity base baseline (%command-token-point token))))
                   (when new
                     (push (list new entity base) made)
                     (setf entity new base nil))))
                (t (pop tokens))))))
    tokens))

(defun %cmd-dimcontinue (host tokens) (%dimension-series host tokens nil))
(defun %cmd-dimbaseline (host tokens) (%dimension-series host tokens t))

;;; --- LEADER --------------------------------------------------------------------------------------------------------

(defun %add-command-leader (host points arrow spline lines)
  "Make the leader through POINTS and, for the text LINES, the MTEXT at its end."
  (let* ((end (car (last points))) (before (car (last points 2)))
         (left (< (first end) (first before)))
         (over (not (eql 0 (%dimension-setting host "DIMTAD" 1))))
         (gap (%dimension-variable host "DIMGAP" 0.625d0))
         (height (%dimension-variable host "DIMTXT" 2.5d0))
         (text (format nil "~{~A~^\\P~}" lines))
         (spline (and spline (nthcdr 2 points)))
         (vertices points) (hooked nil) (width nil) (tall nil) (leader nil))
    (when lines
      (multiple-value-setq (width tall) (%mtext-extents text height))
      (multiple-value-setq (vertices hooked) (%leader-vertices host (if spline 1 0) points end left)))
    (flet ((groups (note)
             (%with-style-differences
              host
              (append (%entity-head host "LEADER" "AcDbLeader")
                      (list (cons 3 (%current-dimstyle-name host))
                            (cons 71 (if arrow 1 0)) (cons 72 (if spline 1 0)) (cons 73 (if lines 0 3))
                            (cons 74 (if (or left (null lines)) 1 0)) (cons 75 (if hooked 1 0))
                            (cons 40 (or tall 0.0d0)) (cons 41 (or width 0.0d0)) (cons 76 (length vertices)))
                      (mapcar (lambda (point) (cons 10 (copy-list point))) vertices)
                      (and note (list (cons 340 (entity-handle-id note))))
                      (list (cons 211 (list 1.0d0 0.0d0 0.0d0)) (cons 210 (list 0.0d0 0.0d0 1.0d0))
                            (cons 212 (list 0.0d0 0.0d0 0.0d0)) (cons 213 (list 0.0d0 0.0d0 0.0d0)))))))
      (%command-entity host (groups nil))
      (when lines
        (setf leader (%newest-entity host))
        (%command-entity
         host (list (cons 0 "MTEXT") (cons 100 "AcDbEntity") (cons 100 "AcDbMText")
                    (cons 8 (%current-layer-name host))
                    (cons 10 (%v+ end (list (if left (- gap) gap) (if over gap 0.0d0) 0.0d0)))
                    (cons 40 height) (cons 41 0.0d0)
                    (cons 71 (if over (if left 9 7) (if left 6 4)))
                    (cons 72 1) (cons 1 text) (cons 7 (%current-text-style-name host))))
        ;; the leader comes first, and knows its text
        (let* ((data (entity-handle-data leader)) (at (member 210 data :key #'car))
               (at (or (member 211 data :key #'car) at)))
          (setf (entity-handle-data leader)
                (append (ldiff data at)
                        (list (cons 340 (entity-handle-id (%newest-entity host)))) at)))))))

(defun %cmd-leader (host tokens)
  "LEADER: points, Undo, Format (Spline, STraight, Arrow, None, until RETURN), then RETURN or Annotation:
the lines of a text, or RETURN and None."
  (let ((points '()) (arrow t) (spline nil) (lines '()) (annotated nil))
    (loop
      (let ((token (first tokens)))
        (cond ((or (null tokens) (%note-input-end token)) (return))
              ((%command-token-point token) (push (%command-token-point token) points) (pop tokens))
              ((null (rest points)) (pop tokens) (when (equal token "") (return)))
              ((or (equal token "") (%command-option-p token "a" "annotation"))
               (pop tokens) (setf annotated t) (return))
              ((%command-option-p token "u" "undo") (pop tokens) (when (nthcdr 2 points) (pop points)))
              ((%command-option-p token "f" "format")
               (pop tokens)
               (loop
                 (let ((token (first tokens)))
                   (when (or (null tokens) (%note-input-end token)) (return))
                   (pop tokens)
                   (cond ((or (equal token "") (%command-option-p token "x" "exit")) (return))
                         ((%command-option-p token "s" "spline") (setf spline t))
                         ((%command-option-p token "st" "straight") (setf spline nil))
                         ((%command-option-p token "a" "arrow") (setf arrow t))
                         ((%command-option-p token "n" "none") (setf arrow nil)))
                   ;; AutoCAD takes one, BricsCAD goes on asking
                   (when (eq (%current-product) :autocad) (return)))))
              (t (pop tokens)))))
    (flet ((read-lines ()
             (loop
               (let ((token (first tokens)))
                 (when (or (null tokens) (%note-input-end token)) (return))
                 (pop tokens)
                 (if (equal token "") (return) (when (%text-token token) (push token lines)))))))
      (when annotated
        (cond ((equal (first tokens) "")
               (pop tokens)
               (cond ((or (null tokens) (%note-input-end (first tokens))))
                     ((or (equal (first tokens) "") (%command-option-p (first tokens) "m" "mtext"))
                      (pop tokens) (read-lines))
                     ((%command-option-p (first tokens) "n" "none") (pop tokens))
                     (t (%note-refused-input "~A, an annotation of LEADER that is not made" (first tokens))
                        (setf tokens '()))))
              (t (read-lines)))))
    (when (rest points)
      (%add-command-leader host (reverse points) arrow spline (nreverse lines)))
    tokens))

;;; --- DIMEDIT, DIMTEDIT, DIMOVERRIDE -----------------------------------------------------------------------------------

(defun %dimension-p (entity)
  (and entity (member (entity-handle-kind entity) *all-dimensions*) t))

(defun %edit-dimensions (host entities function)
  "Give the dimensions of ENTITIES the groups FUNCTION makes of theirs, and draw them again."
  (dolist (entity entities)
    (when (%dimension-p entity)
      (setf (entity-handle-data entity)
            (%drawn-again host (funcall function (entity-handle-data entity)))))))

(defun %text-at-home (data)
  (%put-groups data 53 0.0d0 70 (logandc2 (%group data 70 0) 128)))

(defun %cmd-dimedit (host tokens)
  "DIMEDIT: Home (RETURN), New and the text, Rotate and the angle, or Oblique and, after the dimensions, the
angle."
  (let ((option (if (%note-input-end (first tokens)) nil (pop tokens))) (editor nil) (oblique nil))
    (cond ((null option))
          ((or (equal option "") (%command-option-p option "h" "home")) (setf editor #'%text-at-home))
          ((%command-option-p option "n" "new")
           (unless (or (null tokens) (%note-input-end (first tokens)))
             (let ((text (pop tokens)))
               (when (stringp text) (setf editor (lambda (data) (%put-group data 1 text)))))))
          ((%command-option-p option "r" "rotate")
           (multiple-value-bind (angle rest) (%take-angle tokens)
             (setf tokens rest)
             (when angle (setf editor (lambda (data) (%put-group data 53 angle))))))
          ((%command-option-p option "o" "oblique") (setf oblique t)))
    (when (or editor oblique)
      (multiple-value-bind (entities rest) (%command-selection host tokens)
        (setf tokens rest)
        (when oblique
          (multiple-value-bind (angle rest) (if (equal (first tokens) "")
                                                (values 0.0d0 (rest tokens))
                                                (%take-angle tokens))
            (setf tokens rest)
            (when angle
              (setf editor (lambda (data)
                             (if (member (%dimension-class data) *linear-dimensions* :test #'equal)
                                 (%put-group data 52 angle)
                                 data))))))
        (when editor (%edit-dimensions host entities editor))))
    tokens))

(defun %cmd-dimtedit (host tokens)
  "DIMTEDIT: a dimension, then the place of its text: a point, Left, Right, Center, Home, or Angle."
  (multiple-value-bind (entity at tokens) (%take-dimension-pick host tokens)
    (declare (ignore at))
    (unless (%dimension-p entity) (return-from %cmd-dimtedit tokens))
    (flet ((edit (function) (%edit-dimensions host (list entity) function)))
      (loop
        (let ((token (first tokens)))
          (when (or (null tokens) (%note-input-end token)) (return))
          (pop tokens)
          (let ((side (cond ((%command-option-p token "l" "left") 1)
                            ((%command-option-p token "r" "right") 2)
                            ((%command-option-p token "c" "center") 0))))
            (cond ((equal token "") (return))
                  (side (edit (lambda (data)
                                (let ((data (%put-group data 70 (logandc2 (%group data 70 0) 128))))
                                  ;; AutoCAD keeps no override that is as in the style
                                  (if (and (eql 0 side) (eq (%current-product) :autocad)
                                           (eql 0 (%dimstyle-value host (%group data 3) "DIMJUST")))
                                      (%put-dimension-overrides
                                       host data (remove 280 (%dimension-overrides data) :key #'first))
                                      (%put-overrides-by-name host data (list "DIMJUST" side))))))
                        (return))
                  ((%command-option-p token "h" "home") (edit #'%text-at-home) (return))
                  ((%command-option-p token "a" "angle")
                   (multiple-value-bind (angle rest) (%take-angle tokens)
                     (setf tokens rest)
                     (when angle (edit (lambda (data) (%put-group data 53 angle)))))
                   (return))
                  ((%command-token-point token)
                   (let ((place (%command-token-point token)))
                     (edit (lambda (data)
                             (let ((new (%put-groups data 11 place 70 (logior 128 (%group data 70 0)))))
                               ;; the dimension line goes with the text
                               (if (and (member (%dimension-class data) *linear-dimensions* :test #'equal)
                                        (eql 0 (%dimension-value host data "DIMTMOVE")))
                                   (%put-group new 10 place)
                                   new)))))
                   (return)))))))
    tokens))

(defun %cmd-dimoverride (host tokens)
  "DIMOVERRIDE: names of dimension variables and values until RETURN, or Clear; then the dimensions."
  (let ((settings '()) (clear nil))
    (loop
      (let ((token (first tokens)))
        (when (or (null tokens) (%note-input-end token)) (return))
        (pop tokens)
        (let ((row (and (%text-token token) (assoc token *dimension-variables* :test #'string-equal))))
          (cond ((equal token "") (return))
                ((and (null settings) (%command-option-p token "c" "clear")) (setf clear t) (return))
                (row
                 (let ((kind (sysvar-cell-kind (cador-sysvar host (first row)))))
                   (multiple-value-bind (value rest)
                       (%take-layer-value tokens
                                          (lambda (token)
                                            (let ((value (%sysvar-of-token kind token)))
                                              (and value (list (%dimension-group-value host (first row) value)))))
                                          nil)
                     (setf tokens rest)
                     (when (first value)
                       (setf settings (append settings (list (first row) (first value))))))))))))
    (when (or clear settings)
      (multiple-value-bind (entities rest) (%command-selection host tokens)
        (setf tokens rest)
        (%edit-dimensions host entities
                          (lambda (data)
                            (if clear
                                (%put-dimension-overrides host data '())
                                (%put-overrides-by-name host data settings))))))
    tokens))

;;; --- -DIMSTYLE -----------------------------------------------------------------------------------------------------------

(defun %save-dimension-style (host name)
  "Give the style NAME the dimension variables as they are, and make it current."
  (let* ((record (cador-find-table-record host :dimstyle name))
         (groups (loop for (variable code) in *dimension-variables*
                       for value = (%dimension-group-value host variable (%sysvar-value host variable nil))
                       ;; the filled arrowhead and no linetype are not written
                       unless (or (null value) (equal value "0")) collect (cons code value))))
    (unless record
      (%dimstyles-add host (list (%al-string name)))
      (setf record (cador-find-table-record host :dimstyle name)))
    (setf name (symbol-table-record-name record))
    (loop for (code . value) in groups do (%set-table-record-group host :dimstyle name code value))
    (host-set-derived-sysvar host "DIMSTYLE" name)))

(defun %restore-dimension-style (host name)
  "Make the style NAME current, and its variables those of the drawing."
  (loop for (variable nil group) in *dimension-variables*
        for value = (%dimstyle-value host name variable)
        for new = (cond ((eql group 1005) (%dimension-name-of-handle host variable value))
                        ((string= variable "DIMDSEP") (string (%separator-character value)))
                        (t value))
        do (when (and new (not (and (string= variable "DIMTXSTY") (equal new ""))))
             (ignore-errors (host-setvar host variable new))))
  (host-set-derived-sysvar host "DIMSTYLE" name))

(defun %cmd-dimstyle (host tokens)
  "-DIMSTYLE: Save and Restore with a name, Apply and the dimensions; STatus, Variables and ? only show."
  (flet ((style-named (token)
           (let ((record (and (%text-token token) (cador-find-table-record host :dimstyle token))))
             (and record (symbol-table-record-name record)))))
    (with-answers (tokens)
      (let ((option (answer (lambda (token)
                              (cond ((%command-option-p token "s" "save") :save)
                                    ((%command-option-p token "r" "restore") :restore)
                                    ((%command-option-p token "a" "apply") :apply)
                                    ((%command-option-p token "v" "variables") :variables)
                                    ((%command-option-p token "st" "status") :status)
                                    ((string= token "?") :list))))))
        (case option
          (:save
           (loop
             (let* ((name (answer #'%answer-text)) (old (and name (style-named name))))
               (cond ((null name) (return))
                     ((or (null old)
                          (eq :yes (answer (lambda (token) (cond ((%command-option-p token "y" "yes") :yes)
                                                                 ((%command-option-p token "n" "no") :no))))))
                      (%save-dimension-style host (or old name))
                      (return))
                     ((%input-ended-early-p) (return))))))
          ;; AutoCAD ends the command after a name that it does not know
          (:restore (let ((name (answer (lambda (token)
                                          (or (style-named token)
                                              (and (eq (%current-product) :autocad) (%text-token token)
                                                   (string/= token "") :unknown))))))
                      (case name
                        ((nil))
                        (:unknown (%note-refused-input "~A, a dimension style" "the name"))
                        (t (%restore-dimension-style host name)))))
          (:variables (answer #'style-named))
          (:list (answer #'%answer-text))
          (:apply
           (multiple-value-bind (entities rest) (%command-selection host tokens)
             (setf tokens rest)
             (let ((style (%current-dimstyle-name host)) (differences (%style-differences host)))
               (%edit-dimensions host entities
                                 (lambda (data)
                                   (%put-dimension-overrides host (%put-group data 3 style) differences))))))))))
  tokens)

(define-cador-command "DIMLINEAR" '%cmd-dimlinear)
(define-cador-command "DIMALIGNED" '%cmd-dimaligned)
(define-cador-command "DIMRADIUS" '%cmd-dimradius)
(define-cador-command "DIMDIAMETER" '%cmd-dimdiameter)
(define-cador-command "DIMJOGGED" '%cmd-dimjogged)
(define-cador-command "DIMARC" '%cmd-dimarc)
(define-cador-command "DIMCENTER" '%cmd-dimcenter)
(define-cador-command "DIMANGULAR" '%cmd-dimangular)
(define-cador-command "DIMORDINATE" '%cmd-dimordinate)
(define-cador-command "DIMCONTINUE" '%cmd-dimcontinue)
(define-cador-command "DIMBASELINE" '%cmd-dimbaseline)
(define-cador-command "LEADER" '%cmd-leader)
(define-cador-command "DIMEDIT" '%cmd-dimedit)
(define-cador-command "DIMTEDIT" '%cmd-dimtedit)
(define-cador-command "DIMOVERRIDE" '%cmd-dimoverride)
(define-cador-command "-DIMSTYLE" '%cmd-dimstyle)
