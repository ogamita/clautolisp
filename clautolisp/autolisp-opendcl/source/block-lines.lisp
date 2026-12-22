(in-package #:clautolisp.autolisp-opendcl)

;;;; block-lines.lisp -- the lines, the areas and the texts a block is made of.
;;;;
;;;; This is what a renderer needs to show a block from any side. SCENE-OF walks
;;;; the entities of a block, and of the blocks inserted in it, and gives simple
;;;; items whose points are in the space of the block:
;;;;
;;;;   (:line COLOUR POINT...)            a chain of segments, a dot for one point
;;;;   (:fill COLOUR (POINT...)...)       what is inside an odd number of loops
;;;;   (:face COLOUR HIDDEN POINT...)     a face of a surface, the bits of HIDDEN
;;;;                                      say which of its edges are not drawn
;;;;   (:text COLOUR TEXT ORIGIN ALONG UP)  ALONG is as long as the text, UP as
;;;;                                      high as a capital letter
;;;;
;;;; Linetypes, lineweights, thicknesses and shapes are not shown, nor are solids
;;;; and regions, whose geometry only a modeller can read.

(defparameter *steps-per-turn* 72)
(defparameter *largest-scene* 400000
  "The points after which the rest of a block is left out.")
(defparameter *largest-pattern* 20000
  "The segments after which the rest of a hatch pattern is left out.")

;;; Vectors are lists of three double floats.

(defun number-or (value default)
  (if (realp value) (coerce value 'double-float) (coerce default 'double-float)))

(defun vector-of (value &optional (z 0))
  "The point VALUE, whose third coordinate is Z when it has none."
  (if (consp value)
      (list (number-or (first value) 0)
            (number-or (second value) 0)
            (number-or (third value) z))
      (list 0d0 0d0 (number-or z 0))))

(defun vector+ (a b) (mapcar #'+ a b))
(defun vector- (a b) (mapcar #'- a b))
(defun vector* (a k) (mapcar (lambda (x) (* x k)) a))
(defun dot (a b) (reduce #'+ (mapcar #'* a b)))
(defun vector-length (a) (sqrt (dot a a)))

(defun cross (a b)
  (destructuring-bind (ax ay az) a
    (destructuring-bind (bx by bz) b
      (list (- (* ay bz) (* az by))
            (- (* az bx) (* ax bz))
            (- (* ax by) (* ay bx))))))

(defun unit-vector (a)
  "A made one unit long; the Z axis when A has no length."
  (let ((length (vector-length a)))
    (if (zerop length) (list 0d0 0d0 1d0) (vector* a (/ length)))))

;;; Frames: where the axes and the origin of a block, or of an entity, are.

(defstruct (frame (:constructor make-frame (x y z origin)))
  x y z origin)

(defparameter *world* (make-frame '(1d0 0d0 0d0) '(0d0 1d0 0d0) '(0d0 0d0 1d0)
                                  '(0d0 0d0 0d0)))

(defun direction-in (frame vector)
  (destructuring-bind (x y z) vector
    (vector+ (vector+ (vector* (frame-x frame) x) (vector* (frame-y frame) y))
             (vector* (frame-z frame) z))))

(defun point-in (frame point)
  (vector+ (frame-origin frame) (direction-in frame point)))

(defun frame-in (outer inner)
  "INNER, which is given in OUTER, in the space OUTER is in."
  (if (eq outer *world*)
      inner
      (make-frame (direction-in outer (frame-x inner))
                  (direction-in outer (frame-y inner))
                  (direction-in outer (frame-z inner))
                  (point-in outer (frame-origin inner)))))

(defun axes-of-normal (normal)
  "The frame in which the entities extruded along NORMAL have their points."
  (let* ((z (unit-vector normal))
         (x (unit-vector (cross (if (and (< (abs (first z)) 1/64)
                                         (< (abs (second z)) 1/64))
                                    '(0d0 1d0 0d0)
                                    '(0d0 0d0 1d0))
                                z))))
    (make-frame x (cross z x) z '(0d0 0d0 0d0))))

;;; Entities

(defun same-code-p (code other)
  (and (realp code) (= code other)))

(defun group (data code &optional default)
  (let ((pair (find-if (lambda (pair)
                         (and (consp pair) (same-code-p (car pair) code)))
                       data)))
    (if pair (cdr pair) default)))

(defun real-group (data code default)
  (number-or (group data code) default))
(defun integer-group (data code default)
  (let ((value (group data code)))
    (if (integerp value) value default)))
(defun text-group (data code)
  (let ((value (group data code)))
    (cond ((stringp value) value)
          ((typep value 'autolisp-string) (autolisp-string-value value))
          (t ""))))

(defun groups (data code)
  (loop for pair in data
        when (and (consp pair) (same-code-p (car pair) code))
          collect (cdr pair)))

(defun entity-space (entity)
  "The name of the block ENTITY is in."
  (or (clautolisp.drawing:entity-handle-block entity)
      (if (eql 1 (group (clautolisp.drawing:entity-dxf entity) 67))
          "*Paper_Space"
          "*Model_Space")))

(defun entities-by-block (drawing)
  "Name of a block -> its entities, in order."
  (let ((table (make-hash-table :test #'equalp)))
    (clautolisp.drawing:map-entities
     (lambda (entity)
       (when (clautolisp.drawing:graphical-entity-p entity)
         (push entity (gethash (entity-space entity) table))))
     drawing)
    (loop for name being the hash-keys of table using (hash-value entities)
          do (setf (gethash name table) (nreverse entities)))
    table))

;;; Colours and layers

(defstruct (look (:constructor make-look (by-block layer)))
  "What the entities of an inserted block take from the insertion: the colour of
those that are ByBlock, the layer of those on layer 0."
  (by-block 7) (layer "0"))

(defvar *drawing*)
(defvar *blocks*)                       ; as ENTITIES-BY-BLOCK gives them
(defvar *items*)
(defvar *point-count*)

(defun layer-data (name)
  (let ((record (clautolisp.drawing:find-table-record *drawing* :layer name)))
    (and record (clautolisp.drawing:table-record-dxf record))))

(defun true-colour (data)
  "The colour in the group 420 of DATA, or NIL."
  (let ((value (group data 420)))
    (and (integerp value)
         (list (ldb (byte 8 16) value) (ldb (byte 8 8) value)
               (ldb (byte 8 0) value)))))

(defun entity-layer (data look)
  (let ((name (text-group data 8)))
    (if (member name '("" "0") :test #'string=) (look-layer look) name)))

(defun entity-colour (data look)
  (or (true-colour data)
      (let ((number (integer-group data 62 256)))
        (case number
          (0 (look-by-block look))
          (256 (let ((layer (layer-data (entity-layer data look))))
                 (or (true-colour layer)
                     (let ((number (abs (integer-group layer 62 7))))
                       (if (<= 1 number 255) number 7)))))
          (t (if (<= 1 number 255) number 7))))))

(defun shown-p (data look)
  "Whether the entity is visible, and its layer on and thawed."
  (let ((layer (layer-data (entity-layer data look))))
    (and (/= 1 (integer-group data 60 0))
         (not (minusp (integer-group layer 62 7)))
         (not (logtest 1 (integer-group layer 70 0))))))

;;; Items

(defun add-item (count item)
  "Keep ITEM, which has COUNT points, unless there are too many already."
  (when (<= (incf *point-count* count) *largest-scene*)
    (push item *items*)))

(defun add-chain (frame colour points)
  (when points
    (add-item (length points)
              (list* :line colour (mapcar (lambda (point) (point-in frame point))
                                          points)))))

(defun add-area (frame colour loops)
  (let ((loops (remove-if-not #'cddr loops)))
    (when loops
      (add-item (reduce #'+ loops :key #'length)
                (list* :fill colour
                       (loop for points in loops
                             collect (mapcar (lambda (point) (point-in frame point))
                                             points)))))))

(defun add-face (frame colour hidden points)
  "HIDDEN has the bit N when the edge from the point N is not drawn."
  (add-item (length points)
            (list* :face colour hidden
                   (mapcar (lambda (point) (point-in frame point)) points))))

(defun add-text (frame colour text origin along up)
  (unless (string= "" (string-trim " " text))
    (add-item 1 (list :text colour text (point-in frame origin)
                      (direction-in frame along) (direction-in frame up)))))

;;; Curves

(defun sweep-steps (sweep)
  (max 2 (ceiling (* *steps-per-turn* (abs sweep)) (* 2 pi))))

(defun arc-points (centre from sweep along across)
  "The points of the arc that begins at the angle FROM: CENTRE + cos ALONG +
sin ACROSS."
  (loop with steps = (sweep-steps sweep)
        for i from 0 to steps
        for angle = (+ from (/ (* sweep i) steps))
        collect (vector+ centre (vector+ (vector* along (cos angle))
                                         (vector* across (sin angle))))))

(defun counter-clockwise-sweep (from to)
  (let ((sweep (mod (- to from) (* 2 pi))))
    (if (< sweep 1d-9) (* 2 pi) sweep)))

(defun circle-points (centre radius &optional (from 0d0) (sweep (* 2 pi)))
  (arc-points centre from sweep (list radius 0d0 0d0) (list 0d0 radius 0d0)))

(defun bulge-points (from to bulge)
  "The points from FROM to TO, without FROM: an arc when BULGE is not 0."
  (let ((chord (vector- to from)))
    (if (or (< (abs bulge) 1d-9) (zerop (vector-length chord)))
        (list to)
        (let* ((sweep (* 4 (atan bulge)))
               ;; from the middle of the chord to the centre
               (away (/ (- 1 (* bulge bulge)) (* 4 bulge)))
               (centre (vector+ (vector* (vector+ from to) 0.5d0)
                                (list (- (* away (second chord)))
                                      (* away (first chord))
                                      0d0)))
               (spoke (vector- from centre))
               (across (list (- (second spoke)) (first spoke) 0d0)))
          (append (butlast (rest (arc-points (list (first centre) (second centre)
                                                   (third from))
                                             0d0 sweep
                                             (list (first spoke) (second spoke) 0d0)
                                             across)))
                  (list to))))))

(defun outline-points (vertices closed)
  "VERTICES is ((POINT . BULGE)...)."
  (when vertices
    (cons (car (first vertices))
          (loop for ((from . bulge) . next) on vertices
                for to = (cond (next (car (first next)))
                               (closed (car (first vertices))))
                when to append (bulge-points from to bulge)))))

(defun spline-points (degree knots controls weights)
  "The points of a B-spline, by the algorithm of de Boor."
  (let* ((count (length controls))
         (knots (coerce knots 'vector))
         (steps 8)
         (controls (coerce (loop for point in controls
                                 for weight = (number-or (pop weights) 1)
                                 collect (append (vector* point weight)
                                                 (list weight)))
                           'vector)))
    (when (and (<= 1 degree) (< degree count)
               (<= (+ count degree 1) (length knots)))
      (flet ((at (parameter span)
               (let ((points (coerce (loop for i from (- span degree) to span
                                           collect (aref controls i))
                                     'vector)))
                 (loop for level from 1 to degree
                       do (loop for j from degree downto level
                                for i = (+ (- span degree) j)
                                for low = (aref knots i)
                                for high = (aref knots (+ i 1 (- degree level)))
                                for part = (if (= low high)
                                               0
                                               (/ (- parameter low) (- high low)))
                                do (setf (aref points j)
                                         (vector+ (vector* (aref points (1- j))
                                                           (- 1 part))
                                                  (vector* (aref points j) part)))))
                 (let ((point (aref points degree)))
                   (vector* (subseq point 0 3)
                            (/ (if (zerop (fourth point)) 1 (fourth point))))))))
        (loop for span from degree below count
              for low = (aref knots span)
              for high = (aref knots (1+ span))
              when (< low high)
                append (loop for i from (if points 1 0) to steps
                             collect (at (+ low (/ (* (- high low) i) steps)) span))
                  into points
              finally (return points))))))

(defun numbers-in (values)
  (mapcar (lambda (value) (number-or value 0)) values))

;;; Polylines

(defun light-vertices (data)
  "((POINT . BULGE)...) and ((WIDTH . WIDTH)...) of the LWPOLYLINE DATA."
  (let ((elevation (real-group data 38 0))
        (width (real-group data 43 0))
        (vertices '())
        (widths '()))
    (dolist (pair data)
      (when (and (consp pair) (realp (car pair)))
        (cond ((and (= (car pair) 10) (consp (cdr pair)))
               (push (cons (list (number-or (second pair) 0)
                                 (number-or (third pair) 0)
                                 elevation)
                           0d0)
                     vertices)
               (push (cons width width) widths))
              ((null vertices))
              ((= (car pair) 42)
               (setf (cdr (first vertices)) (number-or (cdr pair) 0)))
              ((= (car pair) 40)
               (setf (car (first widths)) (number-or (cdr pair) 0)))
              ((= (car pair) 41)
               (setf (cdr (first widths)) (number-or (cdr pair) 0))))))
    (values (nreverse vertices) (nreverse widths))))

(defun add-wide-segments (frame colour vertices widths closed)
  "Areas for the segments that have a width."
  (loop for ((from . bulge) . next) on vertices
        for (start . end) in widths
        for to = (cond (next (car (first next))) (closed (car (first vertices))))
        when (and to (or (plusp start) (plusp end)))
          do (let* ((points (cons from (bulge-points from to bulge)))
                    (steps (max 1 (1- (length points))))
                    (left '())
                    (right '()))
               (loop for (point . after) on points
                     for before = nil then previous
                     for previous = point
                     for i from 0
                     for ahead = (vector- (if after (first after) point)
                                          (or before point))
                     for side = (unit-vector (list (- (second ahead)) (first ahead)
                                                   0d0))
                     for half = (/ (+ start (/ (* (- end start) i) steps)) 2)
                     do (push (vector+ point (vector* side half)) left)
                        (push (vector- point (vector* side half)) right))
               (add-area frame colour (list (append left (reverse right)))))))

(defun add-outline (frame colour vertices widths closed)
  (if (some (lambda (width) (or (plusp (car width)) (plusp (cdr width)))) widths)
      (add-wide-segments frame colour vertices widths closed)
      (add-chain frame colour (outline-points vertices closed))))

(defun add-mesh (frame colour points rows columns closed-down closed-across)
  (let ((points (coerce points 'vector)))
    (when (and (< 1 rows) (< 1 columns) (<= (* rows columns) (length points)))
      (flet ((at (row column)
               (aref points (+ (* (mod row rows) columns) (mod column columns)))))
        (loop for row below (if closed-down rows (1- rows))
              do (loop for column below (if closed-across columns (1- columns))
                       do (add-face frame colour 0
                                    (list (at row column) (at row (1+ column))
                                          (at (1+ row) (1+ column))
                                          (at (1+ row) column)))))))))

(defun add-polyline (frame look data vertices)
  "The POLYLINE DATA; VERTICES are the data of its vertices."
  (let* ((colour (entity-colour data look))
         (flags (integer-group data 70 0))
         (closed (logtest 1 flags))
         ;; not the frame of a curve
         (vertices (remove-if (lambda (vertex)
                                (logtest 16 (integer-group vertex 70 0)))
                              vertices)))
    (flet ((place (vertex) (vector-of (group vertex 10))))
      (cond
        ((logtest 16 flags)
         (let ((smoothp (logtest 4 flags)))
           (add-mesh frame colour (mapcar #'place vertices)
                     (integer-group data (if smoothp 73 71) 0)
                     (integer-group data (if smoothp 74 72) 0)
                     closed (logtest 32 flags))))
        ((logtest 64 flags)
         (let ((places (coerce (loop for vertex in vertices
                                     when (logtest 64 (integer-group vertex 70 0))
                                       collect (place vertex))
                               'vector)))
           (dolist (vertex vertices)
             (unless (logtest 64 (integer-group vertex 70 0))
               (let ((corners '()) (hidden 0))
                 (loop for code from 71 to 74
                       for number = (integer-group vertex code 0)
                       when (<= 1 (abs number) (length places))
                         do (when (minusp number)
                              (setf hidden (logior hidden (ash 1 (length corners)))))
                            (push (aref places (1- (abs number))) corners))
                 (when (rest corners)
                   (add-face frame colour hidden (reverse corners))))))))
        ((logtest 8 flags)
         (let ((points (mapcar #'place vertices)))
           (add-chain frame colour
                      (if closed (append points (list (first points))) points))))
        (t
         (let ((start (real-group data 40 0)) (end (real-group data 41 0)))
           (add-outline (extruded frame data) colour
                        (loop for vertex in vertices
                              collect (cons (place vertex)
                                            (real-group vertex 42 0)))
                        (loop for vertex in vertices
                              collect (cons (real-group vertex 40 start)
                                            (real-group vertex 41 end)))
                        closed)))))))

(defun extruded (frame data)
  "The frame in which the points of an entity with an extrusion are."
  (let ((normal (group data 210)))
    (if (or (null normal) (equalp (vector-of normal) '(0d0 0d0 1d0)))
        frame
        (frame-in frame (axes-of-normal (vector-of normal))))))

;;; Texts

(defun character-of-digits (text start end radix)
  "The character whose code TEXT has from START to END, or NIL."
  (let ((code (and (<= end (length text))
                   (loop for i from start below end
                         always (digit-char-p (char text i) radix))
                   (parse-integer text :start start :end end :radix radix))))
    (and code (< code char-code-limit) (code-char code))))

(defun decoded-text (text)
  "TEXT, with the characters that %%c, %%nnn and \\U+XXXX stand for."
  (with-output-to-string (out)
    (loop with i = 0
          while (< i (length text))
          do (let* ((next (and (< (+ i 2) (length text))
                               (char= #\% (char text i) (char text (1+ i)))
                               (char-downcase (char text (+ i 2)))))
                    (number (and next (character-of-digits text (+ i 2) (+ i 5) 10)))
                    (unicode (and (string-equal "\\U+" text :start2 i
                                                            :end2 (min (length text)
                                                                       (+ i 3)))
                                  (character-of-digits text (+ i 3) (+ i 7) 16))))
               (cond
                 ((and next (find next "cdp%uok"))
                  (let ((character (cdr (assoc next '((#\c . #.(code-char 8960))
                                                      (#\d . #.(code-char 176))
                                                      (#\p . #.(code-char 177))
                                                      (#\% . #\%))))))
                    (when character (write-char character out)))
                  (incf i 3))
                 (number (write-char number out) (incf i 5))
                 (unicode (write-char unicode out) (incf i 7))
                 (t (write-char (char text i) out)
                    (incf i)))))))

(defun text-advance (text height width-factor)
  (nth-value 4 (clautolisp.autolisp-runtime:text-ink-box
                text height :width-factor width-factor)))

(defun add-line-of-text (frame look data vertical-code &optional (code 1))
  "The TEXT, ATTRIB or ATTDEF DATA, whose text is in the group CODE."
  (let* ((frame (extruded frame data))
         (text (decoded-text (text-group data code)))
         (height (real-group data 40 1))
         (first (vector-of (group data 10)))
         (second (vector-of (or (group data 11) (group data 10))))
         (horizontal (integer-group data 72 0))
         (vertical (integer-group data vertical-code 0))
         (between (vector- second first))
         (fittedp (and (member horizontal '(3 5)) (zerop vertical)
                       (plusp (vector-length between))))
         (advance (text-advance text height (real-group data 41 1)))
         (rotation (if fittedp
                       (atan (second between) (first between))
                       (real-group data 50 0)))
         (oblique (real-group data 51 0))
         (backwards (if (logtest 2 (integer-group data 71 0)) -1 1))
         (upside-down (if (logtest 4 (integer-group data 71 0)) -1 1))
         (length (if fittedp (vector-length between) advance)))
    (when (and (= horizontal 3) fittedp (plusp advance))
      (setf height (* height (/ length advance))))
    (flet ((turned (x y)
             (list (- (* x (cos rotation)) (* y (sin rotation)))
                   (+ (* x (sin rotation)) (* y (cos rotation)))
                   0d0)))
      (let* ((along (turned (* backwards length) 0d0))
             (up (turned (* upside-down height (tan oblique)) (* upside-down height)))
             (origin (if (or fittedp (and (zerop horizontal) (zerop vertical)))
                         first
                         (vector- (vector- second
                                           (vector* along
                                                    (case horizontal
                                                      ((1 4) 1/2) (2 1) (t 0))))
                                  (vector* up (if (= horizontal 4)
                                                  1/2
                                                  (case vertical
                                                    (3 1) (2 1/2) (t 0))))))))
        (add-text frame (entity-colour data look) text origin along up)))))

(defun paragraph-lines (text)
  "The lines of an MTEXT without its formats."
  (let ((lines '())
        (line (make-string-output-stream))
        (i 0))
    (flet ((end-line () (push (get-output-stream-string line) lines))
           (after-semicolon ()
             (setf i (1+ (or (position #\; text :start i) (1- (length text)))))))
      (loop while (< i (length text))
            do (let ((character (char text i))
                     (next (and (< (1+ i) (length text)) (char text (1+ i)))))
                 (cond
                   ((find character "{}") (incf i))
                   ((char= character #\Newline) (end-line) (incf i))
                   ((or (char/= character #\\) (null next))
                    (write-char character line)
                    (incf i))
                   ((find next "PNX") (end-line) (incf i 2))
                   ((char= next #\~) (write-char #\Space line) (incf i 2))
                   ((find next "\\{}") (write-char next line) (incf i 2))
                   ((find next "LlOoKk") (incf i 2))
                   ((char= next #\S)
                    (let* ((start (+ i 2)))
                      (after-semicolon)
                      (write-string (string-right-trim
                                     " " (substitute #\/ #\#
                                                     (substitute
                                                      #\/ #\^
                                                      (string-right-trim
                                                       ";" (subseq text start i)))))
                                    line)))
                   ((find next "ACcfFHQTWp") (after-semicolon))
                   (t (write-char character line) (incf i))))))
    (push (get-output-stream-string line) lines)
    (mapcar #'decoded-text (nreverse lines))))

(defun wrapped-lines (text height width)
  "The words of the line TEXT, in as many lines as WIDTH needs; 0 for no limit."
  (if (or (<= width 0) (<= (text-advance text height 1) width))
      (list text)
      (let ((lines '()) (line nil))
        (dolist (word (uiop:split-string text :separator " "))
          (let ((longer (if line (concatenate 'string line " " word) word)))
            (cond ((or (null line) (<= (text-advance longer height 1) width))
                   (setf line longer))
                  (t (push line lines)
                     (setf line word)))))
        (nreverse (if line (cons line lines) lines)))))

(defun add-paragraphs (frame look data)
  (let* ((text (apply #'concatenate 'string
                      (append (loop for value in (groups data 3)
                                    collect (text-group (list (cons 3 value)) 3))
                              (list (text-group data 1)))))
         (height (real-group data 40 1))
         (width (real-group data 41 0))
         (lines (loop for line in (paragraph-lines text)
                      append (wrapped-lines line height width)))
         (place (integer-group data 71 1))
         (column (mod (1- place) 3))
         (normal (vector-of (group data 210 '(0 0 1))))
         (axes (axes-of-normal normal))
         (x (if (group data 11)
                (unit-vector (vector-of (group data 11)))
                (let ((angle (real-group data 50 0)))
                  (direction-in axes (list (cos angle) (sin angle) 0d0)))))
         (y (unit-vector (cross (unit-vector normal) x)))
         (step (* 5/3 height (real-group data 44 1)))
         (all (+ height (* step (1- (length lines)))))
         ;; the base of the first line
         (top (- (case (floor (1- place) 3)
                   (0 0) (1 (/ all 2)) (t all))
                 height)))
    (loop for line in lines
          for base from 0
          for advance = (text-advance line height 1)
          do (add-text frame (entity-colour data look) line
                       (vector+ (vector-of (group data 10))
                                (vector+ (vector* x (* advance column -1/2))
                                         (vector* y (- top (* base step)))))
                       (vector* x advance) (vector* y height)))))

;;; Hatches

(defun take-hatch-edges (pairs count)
  "The points of a boundary of COUNT edges, and the groups after it."
  (let ((points '()))
    (labels ((next (code)
               ;; the value of the next group CODE
               (loop until (or (null pairs) (same-code-p (car (first pairs)) code))
                     do (pop pairs))
               (cdr (pop pairs)))
             (next-number (code) (number-or (next code) 0))
             (add-points (new) (setf points (append points new)))
             (sweep (from to counter-clockwise-p)
               ;; the angles of an edge that goes clockwise are those of its image
               (let ((sweep (counter-clockwise-sweep from to)))
                 (if counter-clockwise-p
                     (values from sweep)
                     (values (- from) (- sweep))))))
      (loop repeat count
            while pairs
            do (case (next 72)
                 (1 (add-points (list (vector-of (next 10)) (vector-of (next 11)))))
                 (2 (let* ((centre (vector-of (next 10)))
                           (radius (next-number 40)) (from (next-number 50)) (to (next-number 51)))
                      (multiple-value-bind (from sweep)
                          (sweep from to (eql 1 (next 73)))
                        (add-points (circle-points centre radius from sweep)))))
                 (3 (let* ((centre (vector-of (next 10)))
                           (along (vector-of (next 11)))
                           (across (vector* (cross '(0d0 0d0 1d0) along) (next-number 40)))
                           (from (next-number 50)) (to (next-number 51)))
                      (multiple-value-bind (from sweep)
                          (sweep from to (eql 1 (next 73)))
                        (add-points (arc-points centre from sweep along across)))))
                 (4 (let* ((degree (next 94))
                           (knot-count (next 95)) (control-count (next 96))
                           (knots '()) (controls '()) (weights '()))
                      (loop repeat (if (integerp knot-count) knot-count 0)
                            do (push (next-number 40) knots))
                      (loop repeat (if (integerp control-count) control-count 0)
                            do (push (vector-of (next 10)) controls)
                               (when (same-code-p (car (first pairs)) 42)
                                 (push (next-number 42) weights)))
                      (add-points (spline-points (if (integerp degree) degree 0)
                                          (nreverse knots) (nreverse controls)
                                          (nreverse weights))))))))
    (values points pairs)))

(defun hatch-loops (data)
  "The boundaries of the HATCH DATA, each a list of points."
  (let ((pairs (member 91 data :key #'car :test #'eql))
        (loops '()))
    (loop repeat (let ((count (cdr (pop pairs)))) (if (integerp count) count 0))
          do (setf pairs (member 92 pairs :key #'car :test #'eql))
          while pairs
          do (let ((type (cdr (pop pairs))))
               (if (logtest 2 type)
                   (let* ((closed-and-count
                            (loop until (or (null pairs) (eql 93 (car (first pairs))))
                                  do (pop pairs)
                                  finally (return (cdr (pop pairs)))))
                          (vertices '()))
                     (loop repeat (if (integerp closed-and-count) closed-and-count 0)
                           do (loop until (or (null pairs)
                                              (eql 10 (car (first pairs))))
                                    do (pop pairs))
                              (when pairs
                                (push (cons (vector-of (cdr (pop pairs))) 0d0)
                                      vertices)
                                (when (eql 42 (car (first pairs)))
                                  (setf (cdr (first vertices))
                                        (number-or (cdr (pop pairs)) 0)))))
                     (push (outline-points (nreverse vertices) t) loops))
                   (let ((count (cdr (find 93 pairs :key #'car :test #'eql))))
                     (multiple-value-bind (points rest)
                         (take-hatch-edges (member 93 pairs :key #'car :test #'eql)
                                           (if (integerp count) count 0))
                       (setf pairs rest)
                       (push points loops))))))
    (nreverse loops)))

(defun pattern-lines (data)
  "((ANGLE BASE OFFSET DASH...)...) of the HATCH DATA, as large as they are in it."
  (let ((lines '()) (angle 0) (x 0) (y 0) (along 0))
    (dolist (pair (member 78 data :key #'car :test #'eql))
      (let ((value (number-or (cdr pair) 0)))
        (case (car pair)
          (53 (setf angle value))
          (43 (setf x value))
          (44 (setf y value))
          (45 (setf along value))
          ;; the last before the dashes
          (46 (push (list angle (list x y 0d0) (list along value 0d0)) lines))
          (49 (when lines
                (setf (first lines) (append (first lines) (list value)))))
          (98 (return)))))
    (nreverse lines)))

(defun inside-parts (loops direction side height)
  "((FROM . TO)...): where the line at HEIGHT along SIDE, which goes in DIRECTION,
is inside LOOPS."
  (let ((crossings '()))
    (dolist (points loops)
      (loop for (from . next) on points
            for to = (if next (first next) (first points))
            for a = (- (dot from side) height)
            for b = (- (dot to side) height)
            unless (eq (minusp a) (minusp b))
              do (let ((part (/ a (- a b))))
                   (push (+ (* (- 1 part) (dot from direction))
                            (* part (dot to direction)))
                         crossings))))
    (loop for (from to) on (sort crossings #'<) by #'cddr
          when to collect (cons from to))))

(defun add-pattern (frame colour loops line)
  (destructuring-bind (angle base offset &rest dashes) line
    (let* ((direction (list (cos angle) (sin angle) 0d0))
           (side (list (- (sin angle)) (cos angle) 0d0))
           (heights (loop for points in loops
                          append (mapcar (lambda (point) (dot point side)) points)))
           (beside (dot offset side))
           (first (dot base side))
           (period (reduce #'+ dashes :key #'abs))
           (z (third (or (first (first loops)) '(0 0 0))))
           (count 0))
      (when (and heights (/= beside 0)
                 (< (/ (- (reduce #'max heights) (reduce #'min heights))
                       (abs beside))
                    *largest-pattern*))
        (flet ((add (from to height)
                 (when (<= (incf count) *largest-pattern*)
                   (flet ((at (along)
                            (let ((point (vector+ (vector* direction along)
                                                  (vector* side height))))
                              (list (first point) (second point) z))))
                     (add-chain frame colour (if (= from to)
                                                 (list (at from))
                                                 (list (at from) (at to))))))))
          (let ((one (/ (- (reduce #'min heights) first) beside))
                (other (/ (- (reduce #'max heights) first) beside)))
            (loop for number from (ceiling (min one other)) to (floor (max one other))
                  ;; not exactly on a side of the boundary
                  for height = (+ first (* number beside))
                  for start = (+ (dot base direction)
                                 (* number (dot offset direction)))
                  while (<= count *largest-pattern*)
                  do (loop for (from . to) in (inside-parts loops direction side
                                                            (+ height 1d-9))
                           do (if (or (null dashes) (<= period 0)
                                      (< *largest-pattern* (/ (- to from) period)))
                                  (add from to height)
                                  (loop with at = (+ start
                                                     (* period
                                                        (floor (- from start)
                                                               period)))
                                        while (< at to)
                                        do (dolist (dash dashes)
                                             (let ((end (+ at (abs dash))))
                                               (when (and (<= 0 dash) (< from end)
                                                          (< at to))
                                                 (add (max at from) (min end to)
                                                      height))
                                               (setf at end)))))))))))))

(defun add-hatch (frame look data)
  (let* ((frame (extruded frame data))
         (z (third (vector-of (group data 10))))
         (loops (loop for points in (hatch-loops data)
                      when points
                        collect (loop for (x y) in points collect (list x y z))))
         (colour (entity-colour data look)))
    (if (eql 1 (group data 70))
        (add-area frame colour loops)
        (dolist (line (pattern-lines data))
          (add-pattern frame colour loops line)))))

;;; Insertions

(defun block-base (name)
  (vector-of (group (clautolisp.drawing:find-block *drawing* name) 10)))

(defun add-insertion (frame look data inside)
  "The block that DATA inserts, as many times as it says."
  (let* ((name (text-group data 2))
         (outer (extruded frame data))
         (angle (real-group data 50 0))
         (c (cos angle)) (s (sin angle))
         (x (list c s 0d0)) (y (list (- s) c 0d0))
         (scale (real-group data 41 1))
         (look (make-look (entity-colour data look) (entity-layer data look))))
    (loop for column below (max 1 (integer-group data 70 1))
          do (loop for row below (max 1 (integer-group data 71 1))
                   while (<= *point-count* *largest-scene*)
                   do (let* ((at (vector+ (vector-of (group data 10))
                                          (vector+ (vector* x (* column (real-group
                                                                         data 44 0)))
                                                   (vector* y (* row (real-group
                                                                      data 45 0))))))
                             (inner (make-frame
                                     (vector* x scale)
                                     (vector* y (real-group data 42 scale))
                                     (list 0d0 0d0 (real-group data 43 scale))
                                     at)))
                        (setf (frame-origin inner)
                              (point-in inner (vector* (block-base name) -1)))
                        (add-block (frame-in outer inner) look name inside))))))

(defun add-table (frame look data inside)
  "The picture of a table is a block, at the point and in the direction of it."
  (let* ((x (unit-vector (vector-of (group data 11 '(1 0 0)))))
         (z (vector-of (group data 210 '(0 0 1)))))
    (add-block (frame-in frame (make-frame x (cross z x) z
                                           (vector-of (group data 10))))
               look (text-group data 2) inside)))

(defun add-entity-lines (frame look kind data inside)
  (let ((colour (entity-colour data look)))
    (flet ((corner (code) (vector-of (group data code)))
           (closed (points) (append points (list (first points)))))
      (case kind
        (:line (add-chain frame colour (list (corner 10) (corner 11))))
        (:point (add-chain frame colour (list (corner 10))))
        (:circle (add-chain (extruded frame data) colour
                            (circle-points (corner 10) (real-group data 40 0))))
        (:arc
         (let ((from (real-group data 50 0)))
           (add-chain (extruded frame data) colour
                      (circle-points (corner 10) (real-group data 40 0) from
                                     (counter-clockwise-sweep
                                      from (real-group data 51 0))))))
        (:ellipse
         (let* ((along (corner 11))
                (normal (unit-vector (vector-of (group data 210 '(0 0 1)))))
                (from (real-group data 41 0))
                (to (real-group data 42 (* 2 pi))))
           (add-chain frame colour
                      (arc-points (corner 10) from (counter-clockwise-sweep from to)
                                  along
                                  (vector* (cross normal along)
                                           (real-group data 40 1))))))
        (:lwpolyline
         (multiple-value-bind (vertices widths) (light-vertices data)
           (add-outline (extruded frame data) colour vertices widths
                        (logtest 1 (integer-group data 70 0)))))
        ((:solid :trace)
         (add-area (extruded frame data) colour
                   (list (list (corner 10) (corner 11)
                               (vector-of (group data 13 (group data 12)))
                               (corner 12)))))
        (:3dface
         (let* ((corners (list (corner 10) (corner 11) (corner 12)))
                (fourth (and (group data 13) (corner 13)))
                (hidden (integer-group data 70 0)))
           (if (or (null fourth) (equal fourth (third corners)))
               (add-face frame colour
                         ;; the fourth edge goes back to the first corner
                         (logior (logand hidden 3) (ash (logand hidden 8) -1))
                         corners)
               (add-face frame colour hidden (append corners (list fourth))))))
        ((:spline :helix)
         (add-chain frame colour
                    (or (spline-points (integer-group data 71 3)
                                       (numbers-in (groups data 40))
                                       (mapcar #'vector-of (groups data 10))
                                       (numbers-in (groups data 41)))
                        (mapcar #'vector-of (groups data 11)))))
        (:leader
         (add-chain frame colour (mapcar #'vector-of (groups data 10))))
        (:mline
         (let ((points (mapcar #'vector-of (groups data 11))))
           (add-chain frame colour (if (logtest 2 (integer-group data 71 0))
                                       (closed points)
                                       points))))
        (:text (add-line-of-text frame look data 73))
        (:attrib (unless (logtest 1 (integer-group data 70 0))
                   (add-line-of-text frame look data 74)))
        ;; the block itself shows the tags, an insertion only what is constant
        (:attdef (cond ((null (rest inside)) (add-line-of-text frame look data 74 2))
                       ((logtest 2 (integer-group data 70 0))
                        (add-line-of-text frame look data 74))))
        (:mtext (add-paragraphs frame look data))
        (:hatch (add-hatch frame look data))
        (:insert (add-insertion frame look data inside))
        (:dimension
         (add-block frame (make-look colour (entity-layer data look))
                    (text-group data 2) inside))
        (:acad_table (add-table frame (make-look colour (entity-layer data look))
                                data inside))))))

(defun add-block (frame look name inside)
  "What is in the block NAME; INSIDE are the names of those it is in."
  (unless (member name inside :test #'string-equal)
    (loop with inside = (cons name inside)
          with entities = (gethash name *blocks*)
          while (and entities (<= *point-count* *largest-scene*))
          do (let* ((entity (pop entities))
                    (kind (clautolisp.drawing:entity-kind entity))
                    (data (clautolisp.drawing:entity-dxf entity))
                    (vertices
                      (and (eq kind :polyline)
                           (loop while (and entities
                                            (eq :vertex (clautolisp.drawing:entity-kind
                                                         (first entities))))
                                 collect (clautolisp.drawing:entity-dxf
                                          (pop entities))))))
               (when (shown-p data look)
                 (if (eq kind :polyline)
                     (add-polyline frame look data vertices)
                     (add-entity-lines frame look kind data inside)))))))

;;; Scenes

(defstruct scene
  "What is in a block, on a grid of STEP around CENTRE: the points of ITEMS are
three integers. SIZE is that of the box around it, along each axis."
  (centre '(0d0 0d0 0d0)) (size '(0d0 0d0 0d0)) (step 1d0) (items '()))

(defun map-item-points (function item)
  "ITEM with what FUNCTION returns for each of its points."
  (flet ((all (points) (mapcar function points)))
    (destructuring-bind (kind colour &rest rest) item
      (list* kind colour
             (ecase kind
               (:line (all rest))
               (:fill (mapcar #'all rest))
               (:face (cons (first rest) (all (rest rest)))))))))

(defun item-points (item)
  (destructuring-bind (kind colour &rest rest) item
    (declare (ignore colour))
    (ecase kind
      (:line rest)
      (:fill (reduce #'append rest))
      (:face (rest rest))
      (:text (destructuring-bind (text origin along up) rest
               (declare (ignore text))
               (list origin (vector+ origin along) (vector+ origin up)
                     (vector+ origin (vector+ along up))))))))

(defun items-to-scene (items)
  (if (null items)
      (make-scene)
      (let ((low (copy-list (first (item-points (first items)))))
            (high (copy-list (first (item-points (first items))))))
        (dolist (item items)
          (dolist (point (item-points item))
            (setf low (mapcar #'min low point)
                  high (mapcar #'max high point))))
        (let* ((centre (vector* (vector+ low high) 1/2))
               (size (vector- high low))
               (largest (reduce #'max size))
               (step (if (plusp largest) (/ largest 1d8) 1d0)))
          (flet ((on-grid (vector)
                   (mapcar (lambda (x) (round x step)) vector)))
            (flet ((place (point) (on-grid (vector- point centre))))
              (make-scene
               :centre centre :size size :step step
               :items (loop for item in items
                            collect (if (eq (first item) :text)
                                        (destructuring-bind (colour text origin
                                                             along up)
                                            (rest item)
                                          (list :text colour text (place origin)
                                                (on-grid along) (on-grid up)))
                                        (map-item-points #'place item))))))))))

(defun scene-of (drawing name &key (blocks (entities-by-block drawing)) quietp)
  "The SCENE of the block NAME of DRAWING, and the number of its points. The user
is told when it is not whole, unless QUIETP."
  (let ((*drawing* drawing)
        (*blocks* blocks)
        (*items* '())
        (*point-count* 0))
    (add-block *world* (make-look 7 "0") name '())
    (when (and (< *largest-scene* *point-count*) (not quietp))
      (notice "~A is too large to be shown whole." name))
    (values (items-to-scene (nreverse *items*)) *point-count*)))

(defun scene-to-wire (scene)
  (and scene
       (list (scene-centre scene) (scene-size scene) (scene-step scene)
             (loop for item in (scene-items scene)
                   collect (flat-item item)))))

(defun flat-item (item)
  "ITEM with the numbers of its points one after the other."
  (flet ((flat (points) (loop for point in points append point)))
    (destructuring-bind (kind colour &rest rest) item
      (list* kind colour
             (ecase kind
               (:line (flat rest))
               (:fill (mapcar #'flat rest))
               (:face (cons (first rest) (flat (rest rest))))
               (:text (cons (first rest) (flat (rest rest)))))))))
