;;;; explode.lisp -- the commands EXPLODE and XPLODE: what each kind of entity becomes.
;;;;
;;;; Inserts and polylines are those of the ActiveX method Explode (entity-methods.lisp), which keeps the entity; the
;;;; commands take it away.

(in-package #:clautolisp.cador)

(defun %face-between (corners &optional (hidden 0))
  "The groups of the 3DFACE between CORNERS; HIDDEN has the bits of the edges not seen."
  (let ((corners (if (fourth corners) corners (append corners (last corners)))))
    (append (list (cons 0 "3DFACE") (cons 100 "AcDbFace"))
            (loop for code from 10 for corner in corners collect (cons code (%3d corner)))
            (list (cons 70 hidden)))))

(defun %mesh-faces (host entity)
  "The groups of the 3DFACEs of ENTITY, a mesh or a polyface mesh."
  (let* ((data (entity-handle-data entity)) (flags (%group data 70 0))
         (vertices (mapcar #'entity-handle-data (%polyline-vertices host entity))))
    (if (logtest 64 flags)
        (let ((points (loop for v in vertices when (logtest 64 (%group v 70 0)) collect (%group v 10))))
          (loop for v in vertices
                unless (logtest 64 (%group v 70 0))
                  collect (let ((edges (loop for code from 71 to 74 for n = (%group v code 0) unless (eql 0 n) collect n)))
                            (%face-between (loop for n in edges collect (nth (1- (abs n)) points))
                                           (loop for n in edges for bit = 1 then (* 2 bit) when (minusp n) sum bit)))))
        (let* ((shown (if (plusp (%group data 75 0))
                          (remove-if-not (lambda (v) (logtest 8 (%group v 70 0))) vertices)
                          vertices))
               (points (map 'vector (lambda (v) (%group v 10)) shown))
               (rows (if (plusp (%group data 75 0)) (%group data 73 0) (%group data 71 0)))
               (columns (if (plusp (%group data 75 0)) (%group data 74 0) (%group data 72 0))))
          (flet ((at (m n) (aref points (+ (* columns (mod m rows)) (mod n columns)))))
            (when (= (length points) (* rows columns))
              (loop for m below (if (logtest 1 flags) rows (1- rows))
                    append (loop for n below (if (logtest 32 flags) columns (1- columns))
                                 collect (%face-between (list (at m n) (at m (1+ n)) (at (1+ m) (1+ n))
                                                                     (at (1+ m) n)))))))))))

(defun %explode-dimension (host entity)
  "The entities of the block of the dimension ENTITY, beside it, but the points it was made from."
  (loop for part in (%dimension-block-entities host (%com-string (%entity-group-value entity 2)))
        when (and part (not (eq :point (entity-handle-kind part))))
          collect (let ((new (%clone-entity-with-run host part :signal nil :block (entity-handle-block entity))))
                    (%inherit-from-insert new entity)
                    ;; on AutoCAD they lose the transparency by block
                    (unless (%bricscad-p)
                      (setf (entity-handle-data new) (remove '(440 . #x1000000) (entity-handle-data new) :test #'equal)))
                    (%signal-entity-appended new)
                    new)))

(defun %look-of (entity)
  "The groups of the layer, the colour and the like of ENTITY."
  (loop for code in (cons 8 *property-codes*)
        for value = (%entity-group-value entity code)
        when (and value (/= code 39)) collect (cons code value)))

(defun %add-parts (host entity parts)
  "Add the entities whose groups are PARTS beside ENTITY, with its look where they have none of their own. True."
  (dolist (part parts t)
    (let ((look (remove-if (lambda (pair) (assoc (car pair) (rest part))) (%look-of entity))))
      (%host-add-entity host (list* (first part) (cons 100 "AcDbEntity")
                                    (remove '(62 . 256) (append look (rest part)) :test #'equal))
                        'command (entity-handle-block entity)))))

(defun %spline-through (points normal)
  "The groups of the SPLINE through POINTS that begins and ends along the first and the last piece between them."
  (flet ((way (from to) (%vunit (%v- to from))))
    (multiple-value-bind (knots controls)
        (%fit-spline points :start-tangent (way (first points) (second points))
                            :end-tangent (apply #'way (last points 2)))
      ;; AutoCAD keeps the points and the tangents
      (let ((fit (not (%bricscad-p))))
        (append (list (cons 0 "SPLINE") (cons 100 "AcDbSpline") (cons 210 (copy-list normal))
                      ;; plane, and straight
                      (cons 70 (+ (if (cddr points) 8 24) (if fit 1056 0))) (cons 71 3)
                      (cons 72 (length knots)) (cons 73 (length controls)) (cons 74 (if fit (length points) 0))
                      (cons 42 0.0d0) (cons 43 0.0d0))
                (when fit
                  (list (cons 44 0.0d0) (cons 12 (way (first points) (second points)))
                        (cons 13 (apply #'way (last points 2)))))
                (map 'list (lambda (knot) (cons 40 knot)) knots)
                (mapcar (lambda (point) (cons 10 (copy-list point))) controls)
                (when fit (mapcar (lambda (point) (cons 11 (copy-list point))) points)))))))

(defun %flat-polyline (points normal)
  "The groups of the LWPOLYLINE through the points of the world POINTS, all in a plane of NORMAL; NIL when they are not."
  (let* ((axes (%plane-axes normal)) (places (mapcar (lambda (point) (%world->plane axes point)) points))
         (z (third (first places))))
    (when (every (lambda (place) (< (abs (- (third place) z)) 1d-8)) places)
      (list* (cons 0 "LWPOLYLINE") (cons 100 "AcDbPolyline") (cons 90 (length places)) (cons 70 0) (cons 43 0.0d0) (cons 38 z)
             (cons 39 0.0d0)
             (append (loop for (x y) in places collect (list 10 x y)) (list (cons 210 (copy-list normal))))))))

(defun %leader-under-text (host data points)
  "Where the last line of the LEADER DATA through POINTS ends under its text, when the text is over the line; or NIL."
  (let* ((handle (%group data 340)) (note (and (stringp handle) (safe-find-entity (cador-active-drawing host) handle))))
    (when (and note (eq :mtext (entity-handle-kind note)) (eql 1 (%group data 75 0))
               (not (eql 0 (%dimension-setting host "DIMTAD" 0))))
      (let* ((end (car (last points))) (way (%vunit (%v- end (car (last points 2)))))
             (width (%mtext-extents (%text-of-entity note) (%num (%entity-group-value note 40)))))
        (and width (%v+ end (%v* (+ width (abs (%num (%dimension-variable host "DIMGAP" 0.625d0)))) way)))))))

(defun %leader-parts (host data)
  "The groups of the arrowhead and of the lines, or of the spline, of the LEADER DATA."
  (let* ((*dimension-data* data) (points (mapcar #'%3d (%group-points data 10)))
         (size (%num (%dimension-variable host "DIMASZ" 2.5d0))) (arrowhead (%arrowhead-of host data "DIMLDRBLK"))
         (color (%dimension-setting host "DIMCLRD" 0)) (own (and (integerp color) (/= 0 color) (list (cons 62 color))))
         (normal (%3d (%group data 210 '(0 0 1)))) (parts '()))
    (when (rest points)
      (let ((under (%leader-under-text host data points)))
        (when under (setf points (append (butlast points) (list under)))))
      (let* ((tip (first points)) (way (%v- (second points) tip)) (reach (%vlen way)))
        (when (and (eql 1 (%group data 71 1)) (plusp size) (<= (* 2 size) reach) (string-not-equal arrowhead "_None"))
          (let ((way (%v* (/ reach) way)))
            (push (%arrowhead-groups arrowhead tip way size normal) parts)
            (unless (member arrowhead *flat-arrowheads* :test #'string-equal)
              (setf points (cons (%v+ tip (%v* size way)) (rest points)))))))
      (let ((whole (cond ((eql 1 (%group data 72 0)) (%spline-through points normal))
                         ;; AutoCAD: one polyline
                         ((not (%bricscad-p)) (%flat-polyline points normal)))))
        (if whole
            (push whole parts)
            (loop for (from to) on points while to
                  do (push (list (cons 0 "LINE") (cons 100 "AcDbLine") (cons 10 (copy-list from)) (cons 11 (copy-list to)))
                           parts))))
      (mapcar (lambda (part) (cons (first part) (append own (rest part)))) (nreverse parts)))))

(defun %mline-style-looks (host data)
  "(values FLAGS LOOKS) of the style of the MLINE DATA: the colour and linetype groups of its lines, the highest first."
  (let* ((name (or (%com-string (%group data 2)) "Standard"))
         (handle (or (%mline-style host name :own t) (%group data 340)))
         (style (and (stringp handle) (safe-find-entity (cador-active-drawing host) handle)))
         (groups (and style (entity-handle-data style))) (elements '()))
    (loop for (code . value) in (member 49 groups :key #'car)
          do (cond ((eql code 49) (push (list (%num value)) elements))
                   ;; what is by layer is as in the multiline
                   ((or (and (eql code 62) (integerp value) (< 0 value 256))
                        (and (eql code 6) (not (string-equal "BYLAYER" (or (%com-string value) "BYLAYER")))))
                    (push (cons code value) (rest (first elements))))))
    (values (%group groups 70 0)
            (mapcar #'rest (stable-sort (nreverse elements) #'> :key #'first)))))

(defun %cap-arc (middle end outward)
  "The groups of the quarter of a circle around MIDDLE, from its OUTWARD side to END."
  (let* ((radius (%vlen (%v- end middle))) (up (%vunit (%v- end middle)))
         (outward (%vunit (%v- outward (%v* (%dot-product outward up) up))))
         (axes (%plane-axes (%cross-product outward up))))
    (flet ((angle (way)
             (let ((way (%world->plane axes way))) (mod (atan (second way) (first way)) (* 2 pi)))))
      (list (cons 0 "ARC") (cons 100 "AcDbCircle") (cons 10 (%tidy (%world->plane axes middle))) (cons 40 radius)
            (cons 210 (%tidy (third axes))) (cons 100 "AcDbArc") (cons 50 (angle outward)) (cons 51 (angle up))))))

(defun %whole-cap (row index outward part continuous)
  "The two quarters of the cap between the lines INDEX and the one as far from the end, as AutoCAD makes them: both
counterclockwise, the half on the side of the first line with its look at the start, that of the last at the end."
  (let* ((other (- (length row) 1 index)) (top (nth index row)) (bottom (nth other row))
         (middle (%v* 0.5d0 (%v+ top bottom))) (radius (%vlen (%v- top middle))) (up (%vunit (%v- top middle)))
         (outward (%vunit (%v- outward (%v* (%dot-product outward up) up))))
         (normal (let ((cross (%cross-product outward up))) (if (minusp (third cross)) (%v* -1.0d0 cross) cross)))
         (axes (%plane-axes normal)))
    (flet ((angle (way)
             (let ((way (%world->plane axes way))) (mod (atan (second way) (first way)) (* 2 pi)))))
      (let* ((out (angle outward))
             ;; whether it goes from the first line to the last
             (down-p (< (abs (- (mod (- out (angle up)) (* 2 pi)) (/ pi 2))) 1d-6)))
        (loop for (from to look) in (if down-p
                                        (list (list up outward index) (list outward (%v* -1.0d0 up) other))
                                        (list (list (%v* -1.0d0 up) outward other) (list outward up other)))
              collect (funcall continuous
                               (funcall part look "ARC" (cons 100 "AcDbCircle") (cons 10 (%tidy (%world->plane axes middle)))
                                        (cons 40 radius) (cons 210 (%tidy (third axes))) (cons 100 "AcDbArc")
                                        (cons 50 (angle from)) (cons 51 (angle to)))))))))

(defun %mline-parts-lines (host data)
  "The groups of what the MLINE DATA is made of: its caps and joints from the first vertex to the last, then all of the
first line of its style, those of the next one... Half of a cap or a joint has the look of the line where it ends.
BricsCAD and AutoCAD 2022: probes/sunset/probe-dimension-variables-and-mlines.lsp. SPEC-UNCERTAIN: caps of several kinds at one end, and
joints between more than two lines."
  (multiple-value-bind (flags looks) (%mline-style-looks host data)
    (let* ((closed (logtest 2 (%group data 71 0))) (vertices (nth-value 1 (%mline-parts data)))
           (rows (loop for vertex in vertices
                       collect (loop for distance in (%mline-distances vertex)
                                     collect (%v+ (%3d (%group vertex 11)) (%v* distance (%3d (%group vertex 13)))))))
           (count (length (first rows))) (bricscad-p (%bricscad-p)))
      (labels ((part (index kind &rest groups) (list* (cons 0 kind) (append (copy-alist (nth index looks)) groups)))
               (line (index from to)
                 (part index "LINE" (cons 100 "AcDbLine") (cons 10 (copy-list from)) (cons 11 (copy-list to))))
               (middle (row index) (%v* 0.5d0 (%v+ (nth index row) (nth (- count 1 index) row))))
               ;; AutoCAD: continuous, from the first line to the last
               (continuous (groups)
                 (if bricscad-p
                     groups
                     (let ((own (member 100 groups :key #'car)))
                       (append (remove 6 (ldiff groups own) :key #'car) (list (cons 6 "Continuous")) own))))
               (straight (row)
                 (loop with middle = (middle row 0) and last = (1- count)
                       for index in (list 0 last) for end = (nth index row)
                       collect (continuous (if (or bricscad-p (eql index 0)) (line index end middle) (line index middle end)))))
               (rounded (row index outward)
                 (if bricscad-p
                     (loop for index in (list index (- count 1 index))
                           for arc = (%cap-arc (middle row index) (nth index row) outward)
                           collect (apply #'part index "ARC" (rest arc)))
                     (%whole-cap row index outward #'part #'continuous)))
               (cap (row outward square inner outer)
                 (append (when (logtest square flags) (straight row))
                         (when (logtest outer flags) (rounded row 0 outward))
                         (when (logtest inner flags)
                           (loop for index from 1 below (floor count 2) append (rounded row index outward))))))
        (append
         (when (and (< 1 count) (rest rows))
           (loop for (row . more) on rows
                 for vertex in vertices
                 for first = t then nil
                 append (cond ((and first (not closed)) (cap row (%v* -1.0d0 (%3d (%group vertex 12))) 16 32 64))
                              ((or more closed) (when (logtest 2 flags) (straight row)))
                              (t (cap row (%3d (%group vertex 12)) 256 512 1024)))))
         (loop for index from 0
               for line in (and rows (apply #'mapcar #'list rows))
               append (loop for (from to) on (if closed (append line (list (first line))) line)
                            while to collect (line index from to))))))))

;;; --- MTEXT ---------------------------------------------------------------------------------------------------------
;;; Measured on BricsCAD V25, V26, V27 and AutoCAD 2022: probes/sunset/probe-explode-command.lsp and -2.lsp. A text goes from the ink of its
;;; first letter; a line of text is a third of the height of the one before and a third of the height of the MTEXT under
;;; it; the highest letter of a line counts when it is higher than the text height.

(defun %run-measures (height string look)
  "(values ADVANCE LOW HIGH LEFT RIGHT) of a run that is not a stack."
  (let ((wide (getf look :width 1.0d0)) (slant (getf look :slant)))
    (multiple-value-bind (width low high left right advance) (%ink string height)
      (declare (ignore width))
      (let ((lean (if slant (* (tan slant) height) 0.0d0)))
        (values (+ (* wide advance) lean) low (if (getf look :over) (max high (* 1.2d0 height)) high)
                (cond ((not slant) (* wide left))
                      ((%bricscad-p) 0.0d0)
                      ;; AutoCAD: where the slanted letter begins
                      (t (+ (* wide left) (* (tan slant) low))))
                (+ (* wide right) lean))))))

(defun %stack-pieces (height upper mark lower look pen)
  "The pieces of a stacked fraction from PEN on, on the base line 0."
  (multiple-value-bind (width low high left) (%ink upper height)
    (declare (ignore high))
    (multiple-value-bind (width-2 low-2 high-2 left-2) (%ink lower height)
      (declare (ignore low-2))
      (let* ((widest (max width width-2)) (diagonal (char= mark #\#)) (bar (char= mark #\/))
             (whole (values (%stack-ink height upper mark lower))) (up (- (+ high-2 (if diagonal 0 (/ height 3))) low))
             (gap (- whole width width-2)) (at (+ pen width (/ gap 2))) (turn (* 55 (/ pi 180))))
        (flet ((centred (width) (if bar (/ (- widest width) 2) 0)))
          (remove nil
                  (list (list :text (- (+ pen (centred width)) left) up height upper look)
                        (cond (bar (let ((y (- up (/ height 6)))) (list :line pen y (+ pen widest) y look)))
                              (diagonal
                               (let ((x (* height (cos turn))) (y (* height (sin turn))))
                                 (list :line (- at x) (- high-2 y) (+ at x) (+ high-2 y) look))))
                        (list :text (- (+ pen (if diagonal (+ width gap) (centred width-2))) left-2) 0.0d0
                              height lower look))))))))

(defun %line-pieces (runs height)
  "(values PIECES LOW HIGH SIZE) of a line of text: its ink begins at 0, and its base line is 0."
  (let ((pen 0.0d0) (from nil) (to 0.0d0) (low 0.0d0) (high 0.0d0) (pieces '()) (bricscad-p (%bricscad-p))
        (size (reduce #'max runs :key #'first :initial-value (if runs 0.0d0 height))))
    (loop for (tall upper mark lower look) in runs
          do (if mark
                 (multiple-value-bind (width top advance) (%stack-ink tall upper mark lower)
                   (setf pieces (append pieces (%stack-pieces tall upper mark lower look pen))
                         from (or from pen) to (+ pen width) high (max high top))
                   (incf pen advance))
                 (multiple-value-bind (advance y0 y1 left right) (%run-measures tall upper look)
                   (setf pieces (append pieces
                                        ;; AutoCAD writes the codes of a TEXT
                                        (list (list :text pen 0.0d0 tall
                                                    (if bricscad-p
                                                        upper
                                                        (format nil "~:[~;%%U~]~:[~;%%O~]~:[~;%%K~]~A" (getf look :under)
                                                                (getf look :over) (getf look :struck) upper))
                                                    look))
                                        ;; how far from the base line, for a height of 1 (on Windows)
                                        (loop for (property place) in '((:under -0.296d0) (:over 1.265d0) (:struck 0.5d0))
                                              for y = (* place tall)
                                              when (and bricscad-p (getf look property))
                                                collect (list :line pen y (+ pen advance) y look)))
                         from (or from (+ pen left)) to (+ pen right) low (min low y0) high (max high y1))
                   (incf pen advance))))
    (let ((from (or from 0.0d0)))
      (values (loop for (what x y . more) in pieces
                    collect (if (eq what :line)
                                (list* what (- x from) y (- (first more) from) (rest more))
                                (list* what (- x from) y more)))
              low (max high size) size (- to from)))))

(defun %mtext-pieces (text height width attachment)
  "What the MTEXT contents TEXT shows: (:TEXT X Y HEIGHT STRING LOOK) and (:LINE X Y X2 Y2 LOOK), from its point. Signals
UNKNOWN-MTEXT-CODE."
  (unless (string= text "")
    (multiple-value-bind (row column) (floor (1- (if (<= 1 attachment 9) attachment 1)) 3)
      (let* ((*mtext-looks* t) (y 0.0d0) (last nil) (below 0.0d0) (all '()))
        (dolist (runs (loop for runs in (%mtext-runs text height)
                            append (or (and (plusp width) runs
                                            (handler-case (%wrapped-line runs height width) (unknown-mtext-code () nil)))
                                       (list runs))))
          (multiple-value-bind (pieces low high size across) (%line-pieces runs height)
            (decf y (+ high (if last (/ (+ last height) 3) 0)))
            (setf last size below (- low))
            (let ((x (- (* across (/ column 2)))))
              (loop for (what px py . more) in pieces
                    do (push (if (eq what :line)
                                 (list* what (+ x px) (+ y py) (+ x (first more)) (+ y (second more)) (cddr more))
                                 (list* what (+ x px) (+ y py) more))
                             all)))))
        (let ((up (* (- below y) (/ row 2))))
          (loop for (what x y . more) in (nreverse all)
                collect (if (eq what :line)
                            (list* what x (+ y up) (first more) (+ (second more) up) (cddr more))
                            (list* what x (+ y up) more))))))))

(defun %look-groups (look)
  "The colour groups of a run."
  (let ((true (getf look :true-color)) (color (getf look :color)))
    (cond (true
           ;; the code has blue first
           (let ((red (ldb (byte 8 0) true)) (green (ldb (byte 8 8) true)) (blue (ldb (byte 8 16) true)))
             (list (cons 62 (clautolisp.autolisp-runtime:aci-nearest-index red green blue))
                   (cons 420 (logior (ash red 16) (ash green 8) blue)))))
          (color (list (cons 62 color))))))

(defun %font-style (host code)
  "The name of the text style for the font CODE of an MTEXT, such as Arial|b1|i0|c0|p34 or txt.shx; EXPLODE makes one
for each: the names of a second Arial, a bold one, are MtXpl_Arial1 and so on."
  (let* ((fields (loop for from = 0 then (1+ to) for to = (position #\| code :start from)
                       collect (subseq code from to) while to))
         (font (first fields)) (file (search ".shx" font :test #'char-equal))
         (number (loop for field in (rest fields)
                       when (plusp (length field))
                         sum (let ((n (or (parse-integer field :start 1 :junk-allowed t) 0)))
                               (case (char-downcase (char field 0))
                                 (#\b (if (eql n 1) #x2000000 0)) (#\i (if (eql n 1) #x1000000 0)) (#\p n) (t 0)))))
         (extended (if file '() (list (list -3 (list "ACAD" (cons 1000 font) (cons 1071 number))))))
         (whole (format nil "MtXpl_~A" (substitute-if-not #\_ #'alphanumericp font)))
         ;; AutoCAD 2022 keeps twenty letters: MtXpl_Times_New_Roma
         (base (if (%bricscad-p) whole (subseq whole 0 (min 20 (length whole))))))
    (loop for n from 0
          for name = (if (zerop n) base (format nil "~A~D" base n))
          for record = (cador-find-table-record host :style name)
          do (cond ((null record)
                    (cador-add-table-record
                     host (make-symbol-table-record
                           :kind :style :name name
                           :data (append (list (cons 0 "STYLE") (cons 2 name) (cons 70 0) (cons 40 0.2d0) (cons 41 1.0d0)
                                               (cons 50 0.0d0) (cons 71 0)
                                               (cons 42 (%num (%sysvar-value host "TEXTSIZE" 0.2d0)))
                                               (cons 3 (if file font "")) (cons 4 ""))
                                         extended)))
                    (return name))
                   ((let ((data (%record-table-data host record)))
                      (if file
                          (equalp font (%com-string (%group data 3)))
                          (equalp extended (remove -3 data :key (lambda (pair) (and (consp pair) (car pair))) :test-not #'eql))))
                    (return name))))))

(defun %mtext-parts (host entity)
  "The groups of the TEXTs and the LINEs that the MTEXT ENTITY shows. Signals UNKNOWN-MTEXT-CODE."
  (let* ((data (entity-handle-data entity)) (at (%3d (%group data 10 '(0 0 0)))) (normal (%3d (%group data 210 '(0 0 1))))
         (axes (%plane-axes normal)) (axis (%group data 11)) (turn (%num (%group data 50 0.0d0)))
         (u (if (and (consp axis) (plusp (%vlen (%3d axis))))
                (%vunit (%3d axis))
                (%plane->world axes (list (cos turn) (sin turn) 0.0d0))))
         (v (%cross-product normal u))
         (angle (mod (atan (%dot-product u (second axes)) (%dot-product u (first axes))) (* 2 pi)))
         (style (or (%com-string (%group data 7)) "Standard"))
         (text (format nil "~{~A~}" (mapcar #'%com-string (append (%entity-groups entity 3) (%entity-groups entity 1))))))
    (flet ((place (x y) (%v+ at (%v+ (%v* x u) (%v* y v)))))
      (loop for (what x y . more) in (%mtext-pieces text (%num (%group data 40 1.0d0)) (%num (%group data 41 0.0d0))
                                                    (%group data 71 1))
            collect (if (eq what :line)
                        (destructuring-bind (x2 y2 look) more
                          (append (list* (cons 0 "LINE") (and (%bricscad-p) (list (cons 6 "Continuous")))) (%look-groups look)
                                  (list (cons 100 "AcDbLine") (cons 10 (place x y)) (cons 11 (place x2 y2)))))
                        (destructuring-bind (height string look) more
                          (append (list (cons 0 "TEXT")) (%look-groups look)
                                  (list (cons 100 "AcDbText")
                                        (cons 10 (let ((p (place x y))) (mapcar (lambda (axis) (%dot-product p axis)) axes)))
                                        (cons 40 height)
                                        ;; BricsCAD writes %%c as an O with a stroke, not as the sign for a diameter
                                        (cons 1 (if (%bricscad-p) (substitute (code-char 216) (code-char 8709) string) string))
                                        (cons 50 angle)
                                        (cons 41 (getf look :width 1.0d0)) (cons 51 (getf look :slant 0.0d0)) (cons 7 (if (getf look :font) (%font-style host (getf look :font)) style))
                                        (cons 210 (copy-list normal))))))))))

(defun %on-locked-layer-p (host entity)
  (let ((layer (cador-find-table-record host :layer (or (%com-string (%entity-group-value entity 8)) "0"))))
    (and layer (logtest 4 (%group (%record-table-data host layer) 70 0)))))

(defun %explode-selection (host tokens)
  "Explode what is selected; the new entities are the previous selection then. BricsCAD takes one step of a
selection, which can be a selection set or a window, without a RETURN; AutoCAD too, but it explodes only the last
entity of that, unless QAFLAGS has the bit 1: then it takes a selection up to its RETURN (from its documentation)."
  (multiple-value-bind (entities rest)
      (%command-selection host tokens :single (or (%command-bricscad-p) (not (logtest 1 (%sysvar-value host "QAFLAGS" 0)))))
    (when (and (rest entities) (not (logtest 1 (%sysvar-value host "QAFLAGS" 0))))
      (%report-edit-option "several entities for EXPLODE" "explodes the last one, unless QAFLAGS is 1" "explodes them all")
      (unless (%command-bricscad-p) (setf entities (last entities))))
    (let ((before (length (cador-creation-order host))))
      (dolist (entity entities) (%explode-entity host entity))
      (let ((new (loop for handle in (reverse (butlast (cador-creation-order host) before))
                       for entity = (cador-find-entity-by-handle host handle)
                       when (and entity (main-space-entity-p entity)) collect entity)))
        (when new (setf (cador-previous-selection host) new))))
    rest))

(defun %explode-entity (host entity)
  "Put what ENTITY is made of in its place. False for one that is not made of others, or on a locked layer."
  (flet ((replaced (parts) (when parts (%erase-entity-and-run host entity) t)))
    (unless (%on-locked-layer-p host entity)
      (case (entity-handle-kind entity)
        (:lwpolyline (%explode-lwpolyline host entity) t)
        (:polyline
         (replaced (if (logtest (+ 16 64) (or (%entity-group-value entity 70) 0))
                       (let ((faces (%mesh-faces host entity))) (and faces (%add-parts host entity faces)))
                       (%explode-polyline host entity))))
        (:insert (unless (or (%minsert-p entity)
                             (and (eql 0 (%sysvar-value host "EXPLMODE" 1))
                                  (not (nth-value 1 (%insert-motion host (entity-handle-data entity))))))
                   (replaced (%explode-insert host entity :command t))))
        ((:dimension :arc_dimension :large_radial_dimension) (replaced (%explode-dimension host entity)))
        (:leader (let ((parts (%leader-parts host (entity-handle-data entity))))
                   (replaced (and parts (%add-parts host entity parts)))))
        ;; AutoCAD leaves a solid one
        (:hatch (let ((parts (and (or (%bricscad-p) (not (eql 1 (%entity-group-value entity 70))))
                                  (funcall '%hatch-parts (entity-handle-data entity)))))
                  (replaced (and parts (%add-parts host entity parts)))))
        (:mline (let ((parts (%mline-parts-lines host (entity-handle-data entity))))
                  (replaced (and parts (%add-parts host entity parts)))))
        (:mtext (handler-case (let ((parts (%mtext-parts host entity)))
                                ;; one without a text goes too
                                (%add-parts host entity parts)
                                (replaced t))
                  (unknown-mtext-code () nil)))
        (:region (let ((parts (funcall '%region-parts host (entity-handle-data entity))))
                   (replaced (and parts (%add-parts host entity parts)))))
        ((:3dsolid :surface :planesurface :extrudedsurface :revolvedsurface :sweptsurface :loftedsurface)
         (let ((parts (funcall '%solid-parts host (entity-handle-data entity))))
           (replaced (and parts (%add-parts host entity parts)))))
        (:mesh (replaced (let ((parts (funcall '%faces-of-exploded-mesh (entity-handle-data entity)))) (and parts (%add-parts host entity parts)))))
        (:acad_table (replaced (funcall '%explode-table host entity)))
        (:multileader (%explode-multileader host entity) t)))))
