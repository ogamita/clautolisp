;;;; plot-page.lisp -- what a drawing looks like on a sheet of paper, as a PDF file of one page.
;;;;
;;;; Every entity becomes lines, filled areas and texts. The curves are cut in short lines. The texts are written in
;;;; Helvetica, whose letters are as wide as those of the metrics of text-metrics.lisp. The margins, the widths of the lines
;;;; and the colours are those of AutoCAD 2022: probes/sunset/plot-command-1.scr and the following.

(in-package #:clautolisp.cador)

(defconstant +points-per-mm+ (/ 72 25.4d0))

(defstruct pen
  "What an entity in a block takes from the insert."
  (color 7) (weight -3) (linetype "Continuous") (layer nil) (alpha 255))

(defstruct plot-style
  "COLOR is NIL for that of the entity, or (RED GREEN BLUE); SCREEN is from 0 to 100; LINETYPE is NIL for that of the entity, or a
number for *PLOT-LINETYPES*; WEIGHT is NIL, or in millimeters; FILL is NIL, or from 64 to 72; END and JOIN are those of the PDF
operators J and j."
  (color nil) (gray nil) (screen 100) (linetype nil) (adaptive t) (weight nil) (fill nil) (end 1) (join 1))

(defstruct style-table
  "The styles of a file: BY-COLOR is a vector for the colours from 1, or BY-NAME a list of (NAME . STYLE)."
  (by-color nil) (by-name '()) (scale 1.0d0))

(defstruct sheet
  "Where the entities go: OUT gets the operators, PLACE gives the point of the page for one of the world, SCALE the points of
the page for a unit."
  host out place (scale 1.0d0)
  (dash-scale 1.0d0)     ; the points of the page for a unit of the linetypes
  (weights t)            ; whether the lines have their widths
  (weight-scale 1.0d0)
  (styles nil)           ; the STYLE-TABLE, see plot-styles.lisp
  (fill nil)             ; the pattern of the areas, from 65 to 72
  (frozen '())           ; the handles of the layers that a viewport does not show
  (state '())            ; what was written last for the colour and the like
  ;; ((FILE SETTINGS INK) ENTRIES OCTETS MASK) for each picture, the one of all the sheets of the page
  (pictures (make-array 0 :adjustable t :fill-pointer t))
  (transparent nil)      ; whether what is transparent is so on the page
  ;; the transparencies and the gradients, (TYPE COLOURS), of all the sheets of the page too: see plot-gradients.lisp
  (alphas (make-array 0 :adjustable t :fill-pointer t))
  (shades (make-array 0 :adjustable t :fill-pointer t)))

;;; --- The operators -----------------------------------------------------------------------------------------------------

(defun %pdf-number (number)
  "NUMBER with at most three decimals; the same on every Lisp."
  (multiple-value-bind (whole part) (floor (abs (round (* 1000 (rational number)))) 1000)
    (format nil "~:[~;-~]~D~:[.~A~;~]" (and (minusp number) (or (plusp whole) (plusp part))) whole (zerop part)
            (string-right-trim "0" (format nil "~3,'0D" part)))))

(defun %write-operator (sheet operator &rest operands)
  (format (sheet-out sheet) "~{~A ~}~A~%" (mapcar (lambda (operand) (if (realp operand) (%pdf-number operand) operand)) operands)
          operator))

(defun %write-state (sheet key operator &rest operands)
  "Write OPERATOR unless it was the last one of KEY with the same OPERANDS."
  (let ((there (assoc key (sheet-state sheet))))
    (unless (and there (equal operands (cdr there)))
      (setf (sheet-state sheet) (acons key operands (remove key (sheet-state sheet) :key #'car)))
      (apply #'%write-operator sheet operator operands))))

(defun %page-point (sheet point) (funcall (sheet-place sheet) (%3d point)))

(defun %write-path (sheet points &optional (operator "S"))
  "A line through POINTS of the world."
  (loop for point in points for first = t then nil
        for (x y) = (%page-point sheet point)
        do (%write-operator sheet (if first "m" "l") x y))
  (%write-operator sheet operator))

(defmacro with-saved-state ((sheet) &body body)
  "Do BODY; what it changes of the clipping, the colour and the like is as before then."
  (let ((name (gensym)) (state (gensym)))
    `(let* ((,name ,sheet) (,state (sheet-state ,name)))
       (%write-operator ,name "q")
       (multiple-value-prog1 (progn ,@body)
         (%write-operator ,name "Q")
         (setf (sheet-state ,name) ,state)))))

(defun %write-clip (sheet polygon)
  "Show only what is in POLYGON, points of the page."
  (loop for (x y) in polygon for first = t then nil do (%write-operator sheet (if first "m" "l") x y))
  (%write-operator sheet "h W n"))

;;; --- The look of an entity -----------------------------------------------------------------------------------------------

(defun %plotted-color (host data pen layer)
  "The colour of the entity DATA: an index, or (RED GREEN BLUE)."
  (let ((true (%group data 420)) (index (%group data 62 256)))
    (flet ((parts (number) (list (ldb (byte 8 16) number) (ldb (byte 8 8) number) (ldb (byte 8 0) number))))
      (cond ((integerp true) (parts true))
            ((eql 0 index) (pen-color pen))
            ((eql 256 index)
             (let ((true (%layer-record-group host layer 420)))
               (if (integerp true) (parts true) (abs (or (%layer-record-group host layer 62) 7)))))
            (t index)))))

(defparameter *plotted-shades*
  #((0 63 127 191 255) (127 159 191 223 255) (0 55 110 165 221) (110 138 165 193 221) (0 46 92 138 184)
    (92 115 138 161 184) (0 37 74 112 149) (74 93 112 131 149) (0 28 57 86 114) (57 71 86 100 114))
  "The five values that the red, the green and the blue have in the ten shades of every hue.")

(defun %plotted-index-rgb (index)
  "(RED GREEN BLUE) of the colour INDEX on paper, where the dark shades are lighter than on the screen; 7 is black there.
Measured in AutoCAD 2022: probes/sunset/plot-styles-3.scr."
  (cond ((<= 10 index 249)
         (multiple-value-bind (hue shade) (floor (- index 10) 10)
           (multiple-value-bind (sixth step) (floor hue 4)
             (let ((values (aref *plotted-shades* shade)) (up step) (down (- 4 step)))
               (mapcar (lambda (place) (nth place values))
                       (ecase sixth
                         (0 (list 4 up 0)) (1 (list down 4 0)) (2 (list 0 4 up)) (3 (list 0 down 4)) (4 (list up 0 4))
                         (5 (list 4 0 down))))))))
        ((<= 250 index 255) (make-list 3 :initial-element (nth (- index 250) '(84 118 152 186 219 250))))
        (t (case index
             (1 '(255 0 0)) (2 '(255 255 0)) (3 '(0 255 0)) (4 '(0 255 255)) (5 '(0 0 255)) (6 '(255 0 255))
             (8 '(128 128 128)) (9 '(220 220 220)) (t '(0 0 0))))))

(defun %color-parts (color)
  "The red, the green and the blue of COLOR, from 0 to 1. The colour 7 is black on paper."
  (mapcar (lambda (part) (/ part 255))
          (if (consp color) color (%plotted-index-rgb color))))

(defun %set-ink (sheet color)
  "The lines and the areas that follow are in COLOR."
  (let ((parts (%color-parts color)))
    (apply #'%write-state sheet :stroke "RG" parts)
    (apply #'%write-state sheet :fill "rg" parts)))

(defun %plotted-weight (host data pen layer)
  (let ((weight (%group data 370 -1)))
    (case weight
      (-2 (pen-weight pen))
      (-1 (or (%layer-record-group host layer 370) -3))
      (t weight))))

(defun %weight-width (sheet weight)
  "The width of the lines of WEIGHT, in points."
  (if (sheet-weights sheet)
      (let ((weight (if (or (not (realp weight)) (minusp weight)) (%sysvar-value (sheet-host sheet) "LWDEFAULT" 25) weight)))
        (* 1/100 +points-per-mm+ (sheet-weight-scale sheet) (max 0 (if (realp weight) weight 25))))
      0))

(defun %plotted-linetype (host data pen layer)
  (let ((name (%com-string (%group data 6 "ByLayer"))))
    (cond ((string-equal name "ByBlock") (pen-linetype pen))
          ((string-equal name "ByLayer") (or (%com-string (%layer-record-group host layer 6)) "Continuous"))
          (t name))))

(defun %dash-array (sheet linetype scale)
  "The lengths of the dashes and of the gaps between them of LINETYPE, in points; NIL for a line without gaps."
  (let* ((record (and (string-not-equal linetype "Continuous") (cador-find-table-record (sheet-host sheet) :ltype linetype)))
         (lengths (and record (loop for pair in (symbol-table-record-data record)
                                    when (and (consp pair) (eql 49 (car pair))) collect (%num (cdr pair)))))
         (factor (* scale (%num (%sysvar-value (sheet-host sheet) "LTSCALE" 1.0d0)) (sheet-dash-scale sheet))) (runs '()))
    ;; one that begins with a gap begins with its first dash
    (loop repeat (length lengths) while (minusp (first lengths)) do (setf lengths (append (rest lengths) (list (first lengths)))))
    (dolist (length lengths)
      (let ((ink (not (minusp length))) (length (* factor (abs length))))
        (if (and runs (eq ink (car (first runs))))
            (incf (cdr (first runs)) length)
            (push (cons ink length) runs))))
    (setf runs (nreverse runs))
    (and (evenp (length runs)) (< 0.2d0 (reduce #'+ runs :key #'cdr)) (mapcar #'cdr runs))))

(defun %fitted-dashes (dashes length closed)
  "(values DASHES PHASE) for a line of LENGTH: it begins and ends with a dash, both as long, and DASHES are between them. Those of
a CLOSED one are stretched, a whole number of times; those of a closed polyline, :POLYLINE, begin in the middle of a gap. NIL for a line shorter than DASHES."
  (let ((pattern (reduce #'+ dashes)) (dash (first dashes)))
    (if closed
        (let ((times (ceiling (- (/ length pattern) 1/2 1d-9))))
          (if (plusp times)
              (let ((dashes (mapcar (lambda (part) (* part (/ length (* times pattern)))) dashes)))
                (values dashes (if (eq :polyline closed) (- (/ length times) (/ (car (last dashes)) 2)) 0)))
              (values '() 0)))
        (let* ((times (floor (+ 1d-6 (/ length pattern)))) (rest (max 0 (- length (* times pattern)))) (end (/ (+ dash rest) 2)))
          (cond ((zerop times) (values '() 0))
                ;; dots stay dots
                ((zerop dash) (values dashes (- pattern (/ rest 2))))
                ((<= end dash) (values dashes (- dash end)))
                ;; the first and the last dash are longer than the others
                ((<= times 500)
                 (values (append (list end) (rest dashes) (loop repeat (1- times) append dashes) (list end 1)) 0))
                (t (values dashes 0)))))))

(defun %page-length (sheet path)
  (loop for (from to) on (mapcar (lambda (point) (%page-point sheet point)) path) while to
        sum (sqrt (+ (expt (- (first to) (first from)) 2) (expt (- (second to) (second from)) 2)))))

(defun %set-line (sheet width &optional dashes (phase 0))
  (%write-state sheet :width "w" width)
  (%write-state sheet :dash "d" (format nil "[~{~A~^ ~}]" (mapcar #'%pdf-number dashes)) phase))

(defun %write-line (sheet path width dashes &optional (closed t))
  "The line through PATH, with DASHES that fit its length."
  (cond ((eq :style (first dashes)) (funcall '%write-patterned-line sheet path width dashes))
        ((null dashes) (%set-line sheet width) (%write-path sheet path))
        (t (multiple-value-bind (dashes phase)
               (%fitted-dashes dashes (%page-length sheet path)
                               (and closed (cddr path) (> 1d-9 (%vlen (%v- (%3d (first path)) (%3d (car (last path))))))
                                    closed))
             (%set-line sheet width dashes phase))
           (%write-path sheet path))))

;;; --- Texts ----------------------------------------------------------------------------------------------------------------

(defparameter *cp1252-extras*
  '((8364 . 128) (8218 . 130) (402 . 131) (8222 . 132) (8230 . 133) (8224 . 134) (8225 . 135) (710 . 136) (8240 . 137)
    (352 . 138) (8249 . 139) (338 . 140) (381 . 142) (8216 . 145) (8217 . 146) (8220 . 147) (8221 . 148) (8226 . 149)
    (8211 . 150) (8212 . 151) (732 . 152) (8482 . 153) (353 . 154) (8250 . 155) (339 . 156) (382 . 158) (376 . 159)
    ;; the sign of a diameter
    (8709 . 216) (8960 . 216))
  "The characters of the encoding of the PDF fonts that have another number there.")

(defun %pdf-string (text)
  "TEXT as a string of a PDF file, in ASCII. A character the font does not have is a question mark."
  (with-output-to-string (out)
    (write-char #\( out)
    (loop for character across text
          for code = (char-code character)
          for byte = (cond ((<= 32 code 126) code) ((<= 160 code 255) code) (t (or (cdr (assoc code *cp1252-extras*)) 63)))
          do (cond ((find (code-char byte) "()\\") (write-char #\\ out) (write-char (code-char byte) out))
                   ((<= 32 byte 126) (write-char (code-char byte) out))
                   (t (format out "\\~3,'0O" byte))))
    (write-char #\) out)))

(defun %text-letters (text)
  "(values STRING LINES): the characters that the TEXT of an entity shows, and ((HEIGHT FROM TO) ...) for the lines under, over
and through those between FROM and TO, at HEIGHT for letters of the height 1."
  (let ((text (%without-percent-codes text)) (shown '()) (open '()) (lines '()) (heights '((#\U . -0.2d0) (#\O . 1.2d0) (#\K . 0.5d0))))
    (flet ((switch (height)
             (let ((there (assoc height open)) (now (length shown)))
               (cond ((null there) (push (list height now) open))
                     (t (setf open (remove there open)) (when (< (second there) now) (push (list height (second there) now) lines)))))))
      (loop with i = 0
            while (< i (length text))
            do (let ((code (and (<= (+ i 7) (length text)) (string-equal "\\U+" text :start2 i :end2 (+ i 3))
                                (parse-integer text :start (+ i 3) :end (+ i 7) :radix 16 :junk-allowed t)))
                     (line (and (<= (+ i 3) (length text)) (string= "%%" text :start2 i :end2 (+ i 2))
                                (cdr (assoc (char-upcase (char text (+ i 2))) heights)))))
                 (cond (code (push (code-char code) shown) (incf i 7))
                       (line (switch line) (incf i 3))
                       (t (push (char text i) shown) (incf i)))))
      (dolist (one (copy-list open)) (switch (first one))))
    (values (coerce (reverse shown) 'string) lines)))

(defparameter *cap-height* 1466/2048 "The height of a capital of the font, for its size.")

(defun %plot-text (sheet data color)
  "The TEXT or the attribute DATA."
  (multiple-value-bind (text lines) (%text-letters (or (%com-string (%group data 1)) ""))
    (%plot-letters sheet data color text lines)))

(defun %plot-letters (sheet data color text lines)
  "The letters TEXT of DATA, and the LINES along them."
  (let* ((axes (%plane-axes (%3d (%group data 210 '(0 0 1))))) (at (%3d (%group data 10 '(0 0 0))))
         (height (/ (%num (%group data 40 1.0d0)) *cap-height*)) (angle (%num (%group data 50 0.0d0)))
         (width (%num (%group data 41 1.0d0))) (slant (%num (%group data 51 0.0d0))) (flags (%group data 71 0))
         (along (if (logtest 2 flags) -1 1)) (up (if (logtest 4 flags) -1 1)))
    (unless (or (string= "" (string-trim " " text)) (<= height 0))
      (flet ((page (x y)
               ;; a point of the text, in its own directions
               (let ((x (* along x)) (y (* up y)))
                 (%page-point sheet (%plane->world axes (%v+ at (list (- (* x (cos angle)) (* y (sin angle)))
                                                                      (+ (* x (sin angle)) (* y (cos angle))) 0.0d0)))))))
        (let ((start (page 0 0)) (right (page (* width height) 0)) (top (page (* height (tan slant)) height)))
          (%set-ink sheet color)
          (%write-operator sheet "BT")
          (%write-operator sheet "Tf" "/F1" 1)
          (%write-operator sheet "Tm" (- (first right) (first start)) (- (second right) (second start))
                           (- (first top) (first start)) (- (second top) (second start)) (first start) (second start))
          (%write-operator sheet "Tj" (%pdf-string text))
          (%write-operator sheet "ET")
          (when lines
            (%set-line sheet (%weight-width sheet (%group data 370 -3)))
            (flet ((place (index) (* width (nth-value 0 (%run-measures (* height *cap-height*) (subseq text 0 index) nil)))))
              (loop for (at from to) in lines
                    do (loop for x in (list (place from) (place to)) for operator in '("m" "l")
                             for (u v) = (page x (* at height *cap-height*)) do (%write-operator sheet operator u v))
                       (%write-operator sheet "S")))))))))

;;; --- Lines and areas --------------------------------------------------------------------------------------------------------

(defun %joined-segments (segments)
  "The lines through several points that SEGMENTS make."
  (let ((paths '()))
    (loop for (from to) in segments
          do (if (and paths (equal from (first (first paths))))
                 (push to (first paths))
                 (push (list to from) paths)))
    (nreverse (mapcar #'nreverse paths))))

(defun %fill-polygons (sheet polygons color &optional (operator "f*"))
  "Fill POLYGONS, lists of points of the world; one in another is a hole, but not with the OPERATOR \"f\"."
  (when polygons
    (let ((areas (mapcar (lambda (polygon) (mapcar (lambda (point) (%page-point sheet point)) polygon)) polygons)))
      (flet ((areas ()
               (dolist (area areas)
                 (loop for (x y) in area for first = t then nil do (%write-operator sheet (if first "m" "l") x y))
                 (%write-operator sheet "h"))))
        (cond ((sheet-fill sheet)
               (with-saved-state (sheet)
                 (areas)
                 (%write-operator sheet (if (string= operator "f") "W n" "W* n"))
                 (funcall '%write-fill-pattern sheet (%corners-of-points (apply #'append areas)) (sheet-fill sheet)
                          (mapcar (lambda (part) (* 255 part)) (%color-parts color)))))
              (t (%set-ink sheet color) (areas) (%write-operator sheet operator)))))))

(defun %corners-of-points (points)
  (list (list (reduce #'min points :key #'first) (reduce #'min points :key #'second))
        (list (reduce #'max points :key #'first) (reduce #'max points :key #'second))))

(defun %spans-of-polyline (host entity)
  "((FROM TO BULGE WIDTH-THERE WIDTH-HERE) ...) of the light, or of the 2D, polyline ENTITY, in its plane."
  (let* ((data (entity-handle-data entity)) (vertices '()) (same (%num (%group data 43 0.0d0))))
    (if (eq :lwpolyline (entity-handle-kind entity))
        (dolist (pair data)
          (when (consp pair)
            (case (car pair)
              (10 (push (list (%xy (cdr pair)) 0.0d0 same same) vertices))
              (40 (when vertices (setf (third (first vertices)) (%num (cdr pair)))))
              (41 (when vertices (setf (fourth (first vertices)) (%num (cdr pair)))))
              (42 (when vertices (setf (second (first vertices)) (%num (cdr pair))))))))
        (dolist (vertex (funcall '%shown-vertices host entity))
          (let ((groups (entity-handle-data vertex)))
            (push (list (%xy (%group groups 10)) (%num (%group groups 42 0.0d0)) (%num (%group groups 40 (%group data 40 0.0d0)))
                        (%num (%group groups 41 (%group data 41 0.0d0))))
                  vertices))))
    (setf vertices (nreverse vertices))
    (loop for (vertex next) on vertices
          for to = (or next (and (logtest 1 (%group data 70 0)) (first vertices)))
          when (and to (< 1d-12 (%vlen (%v- (%3d (first to)) (%3d (first vertex))))))
            collect (destructuring-bind (from bulge start end) vertex (list from (first to) bulge start end)))))

(defun %crossing (a b c d)
  "Where the line through A and B crosses that through C and D, or NIL."
  (destructuring-bind ((ax ay) (bx by) (cx cy) (dx dy)) (list a b c d)
    (let* ((ux (- bx ax)) (uy (- by ay)) (vx (- dx cx)) (vy (- dy cy)) (cross (- (* ux vy) (* uy vx))))
      (when (< 1d-9 (abs cross))
        (let ((s (/ (- (* (- cx ax) vy) (* (- cy ay) vx)) cross))) (list (+ ax (* s ux)) (+ ay (* s uy))))))))

(defun %span-sides (span)
  "(LEFT RIGHT) of the wide SPAN: the points of its two sides, from its beginning."
  (destructuring-bind (from to bulge start end) span
    (let* ((chord (atan (- (second to) (second from)) (- (first to) (first from)))) (sweep (* 4 (atan bulge)))
           (points (%bulge-points from to bulge)) (count (1- (length points))) (left '()) (right '()))
      (loop for (x y) in points for i from 0
            for angle = (+ chord (* sweep (- (/ i count) 1/2))) for half = (/ (+ start (* (- end start) (/ i count))) 2)
            for dx = (* half (- (sin angle))) for dy = (* half (cos angle))
            do (push (list (+ x dx) (+ y dy)) left) (push (list (- x dx) (- y dy)) right))
      (list (nreverse left) (nreverse right)))))

(defun %wide-areas (spans closed)
  "The polygons of the wide SPANS. Two straight ones meet in a point, unless that is more than four times as far as wide."
  (let ((sides (mapcar #'%span-sides spans)))
    (loop for (span next) on spans for (here there) on sides
          do (unless next (when (and closed (cdr spans)) (setf next (first spans) there (first sides))))
             (when next
               (destructuring-bind (from to bulge start end) span
                 (declare (ignore start))
                 (destructuring-bind (from-2 to-2 bulge-2 start-2 end-2) next
                   (declare (ignore end-2))
                   (when (and (plusp end) (plusp start-2) (zerop bulge) (zerop bulge-2) (> 1d-9 (%vlen (%v- (%3d from-2) (%3d to)))))
                     (let* ((u (%vunit (%v- (%3d to) (%3d from)))) (v (%vunit (%v- (%3d to-2) (%3d from-2))))
                            (cosine (reduce #'+ (mapcar #'* u v))))
                       (when (<= 1/16 (/ (1+ cosine) 2))
                         (loop for line in here for other in there
                               for point = (%crossing (first line) (second line) (first other) (second other))
                               when point do (setf (second line) point (first other) point)))))))))
    (loop for (left right) in sides collect (append left (reverse right)))))

(defun %plot-polyline (sheet entity color width dashes)
  "The light or 2D polyline ENTITY: a line, or an area when it has widths."
  (let* ((host (sheet-host sheet)) (data (entity-handle-data entity)) (spans (%spans-of-polyline host entity))
         (axes (%plane-axes (%3d (%group data 210 '(0 0 1))))) (closed (logtest 1 (%group data 70 0)))
         (z (%num (or (%group data 38) (and (eq :polyline (entity-handle-kind entity)) (third (%3d (%group data 10 '(0 0 0))))) 0.0d0))))
    (labels ((world (point) (%plane->world axes (list (first point) (second point) z)))
             (path (spans)
               (mapcar #'world (loop for (from to bulge) in spans for first = t then nil
                                     for points = (%bulge-points from to bulge) append (if first points (rest points)))))
             (wide-p (span) (or (plusp (fourth span)) (plusp (fifth span))))
             (lines (width)
               ;; the dashes fit every part, unless the polyline says that they go on
               (if (and dashes (not (logtest 128 (%group data 70 0))) (not (logtest (+ 2 4) (if (%group data 90) 0 (%group data 70 0)))))
                   (dolist (span spans) (%write-line sheet (path (list span)) width dashes))
                   (%write-line sheet (path spans) width dashes :polyline))))
      (when spans
        (let ((same (and (every (lambda (span) (= (fourth span) (fifth span) (fourth (first spans)))) spans) (fourth (first spans)))))
          (%set-ink sheet color)
          (cond ((notany #'wide-p spans) (lines width))
                ((and dashes same (not (eq :style (first dashes))))
                 (%write-state sheet :cap "J" 0)
                 (setf dashes (mapcar (lambda (length) (max length 0.1d0)) dashes))
                 (lines (* same (sheet-scale sheet)))
                 (%write-state sheet :cap "J" 1))
                (t (%fill-polygons sheet (mapcar (lambda (area) (mapcar #'world area)) (%wide-areas (remove-if-not #'wide-p spans) closed))
                                   color "f")
                   (dolist (span (remove-if #'wide-p spans)) (%write-line sheet (path (list span)) width dashes)))))))))

(defun %seen-edges (data)
  "The edges of the 3DFACE DATA that are seen, as paths."
  (let* ((corners (%plot-corners data)) (hidden (%group data 70 0)))
    (if (eql 0 hidden)
        (list (append corners (list (first corners))))
        (loop for (from to) on corners for i from 0
              unless (logbitp i hidden) collect (list from (or to (first corners)))))))

;;; --- The entities -----------------------------------------------------------------------------------------------------------

(defun %plotted-layer-p (sheet layer)
  "Whether what is on LAYER is seen on the paper: :FROZEN, NIL or true."
  (let* ((host (sheet-host sheet)) (record (cador-find-table-record host :layer layer)))
    (cond ((null record) t)
          ((or (%layer-frozen-p host layer) (member (symbol-table-record-id record) (sheet-frozen sheet) :test #'equalp)) :frozen)
          ((string-equal layer "Defpoints") nil)
          ((minusp (or (%layer-record-group host layer 62) 7)) nil)
          (t (not (eql 0 (%layer-record-group host layer 290)))))))

(defun %part-entity (groups)
  "An entity that is not in the drawing, of GROUPS."
  (make-entity-handle :id "0" :kind (intern (string-upcase (%com-string (%group groups 0))) "KEYWORD") :data groups))

(defun %with-own-look (groups data)
  "GROUPS of a part of the entity DATA; what they do not say of its look is as the entity has it."
  (flet ((missing (code) (null (assoc code groups))))
    (cons (first groups)
          (append (when (and (missing 62) (missing 420)) (list (cons 62 0)))
                  (when (missing 370) (list (cons 370 -2)))
                  (when (missing 440) (list (cons 440 #x1000000)))
                  (when (missing 6) (list (cons 6 "ByBlock")))
                  (when (and (missing 390) (%group data 390)) (list (cons 390 (%group data 390))))
                  (rest groups)))))

(defun %moved-sheet (sheet motion)
  "SHEET for the entities of a block that MOTION puts in the drawing."
  (let ((new (copy-sheet sheet)) (place (sheet-place sheet)))
    (setf (sheet-place new) (lambda (point) (funcall place (%move-point motion point))))
    new))

(defun %plot-part (sheet entity pen depth)
  "Like %PLOT-ENTITY, for a part of an entity: SHEET may be one of its own, whose last state goes back."
  (%plot-entity sheet entity pen (1+ depth)))

(defun %plot-block (sheet name motion pen depth)
  "The entities of the block NAME, where MOTION, or NIL, puts them."
  (let ((there (if motion (%moved-sheet sheet motion) sheet)))
    (dolist (part (%drawn-order (sheet-host sheet) name))
      (when (and part (not (eq :attdef (entity-handle-kind part))))
        (%plot-part there part pen depth)))
    (setf (sheet-state sheet) (sheet-state there))))

(defun %plot-insert (sheet entity pen depth)
  "The insert ENTITY, or what its boundary of XCLIP leaves of it."
  (let ((host (sheet-host sheet)))
    (multiple-value-bind (boundary inverted) (funcall '%insert-boundary host entity)
      (cond
        ((null boundary) (%plot-insert-parts sheet entity pen depth))
        (t
         (with-saved-state (sheet)
           (funcall '%write-boundary-clip sheet boundary inverted)
           (%plot-insert-parts sheet entity pen depth))
         (when (funcall '%framed-inserts-p host)
           (%set-ink sheet (pen-color pen))
           (%set-line sheet (%weight-width sheet (pen-weight pen)) '())
           (%write-path sheet (append boundary (list (first boundary))))))))))

(defun %plot-insert-parts (sheet entity pen depth)
  (let* ((host (sheet-host sheet)) (data (entity-handle-data entity)) (name (%com-string (%group data 2)))
         (columns (max 1 (or (%group data 70) 1))) (rows (max 1 (or (%group data 71) 1)))
         (axes (%plane-axes (%3d (%group data 210 '(0 0 1))))) (angle (%num (%group data 50 0.0d0))))
    (when (cador-find-table-record host :block-record name)
      (let ((motion (%insert-motion host data)))
        (dotimes (row rows)
          (dotimes (column columns)
            (let* ((x (* column (%num (%group data 44 0.0d0)))) (y (* row (%num (%group data 45 0.0d0)))) (copy (copy-motion motion)))
              (setf (motion-target copy)
                    (%v+ (motion-target motion)
                         (%plane->world axes (list (- (* x (cos angle)) (* y (sin angle))) (+ (* x (sin angle)) (* y (cos angle))) 0.0d0))))
              (%plot-block sheet name copy pen depth))))))
    (dolist (handle (%entity-subentity-handles host entity))
      (let ((part (cador-find-entity-by-handle host handle)))
        (when (and part (eq :attrib (entity-handle-kind part)) (not (logtest 1 (or (%entity-group-value part 70) 0))))
          (%plot-part sheet part pen depth))))))

(defun %plot-hatch (sheet data color)
  "The hatch DATA: filled, or the lines of its pattern."
  (let* ((polygons (funcall '%hatch-polygons data)) (axes (%plane-axes (%3d (%group data 210 '(0 0 1)))))
         (z (third (%3d (%group data 10 '(0 0 0))))))
    (flet ((world (point) (%plane->world axes (list (first point) (second point) z))))
      (when polygons
        (if (eql 1 (%group data 70 0))
            (let ((polygons (mapcar (lambda (polygon) (mapcar #'world polygon)) polygons)))
              (if (%gradient-p data) (funcall '%plot-gradient sheet data polygons) (%fill-polygons sheet polygons color)))
            (progn (%write-state sheet :dash "d" "[]" 0)
                   (loop for (from to) in (funcall '%hatch-strokes data polygons)
                         do (%write-path sheet (list (world from) (world to))))))))))

(defun %plot-corners (data)
  "The corners of the SOLID, TRACE or 3DFACE DATA, around it."
  (let* ((face (equalp "3DFACE" (%com-string (%group data 0)))) (axes (%plane-axes (%3d (%group data 210 '(0 0 1)))))
         (corners (loop for code in (if face '(10 11 12 13) '(10 11 13 12))
                        for point = (%group data code) when point collect (%3d point))))
    (if face corners (mapcar (lambda (point) (%plane->world axes point)) corners))))

(defun %plot-wipeout (sheet entity)
  "What is behind a wipeout is covered."
  (%write-state sheet :fill "rg" 1 1 1)
  (dolist (path (%joined-segments (%entity-outline (sheet-host sheet) entity))) (%write-path sheet path "h f")))

(defun %plot-entity (sheet entity pen &optional (depth 0))
  "Write what ENTITY shows. PEN is what it takes when it has a property by block, or is on the layer 0 of a block."
  (let* ((host (sheet-host sheet)) (data (entity-handle-data entity)) (kind (entity-handle-kind entity))
         (own-layer (or (%com-string (%group data 8)) "0"))
         (layer (if (and (string= "0" own-layer) (pen-layer pen)) (pen-layer pen) own-layer)) (shown (%plotted-layer-p sheet layer)))
    (unless (or (eq shown :frozen) (eql 1 (%group data 60 0)) (< 20 depth)
                ;; in a block that is on a layer turned off, the other layers are seen
                (and (not shown) (not (eq kind :insert))))
      (let* ((color (%plotted-color host data pen layer)) (weight (%plotted-weight host data pen layer))
             (linetype (%plotted-linetype host data pen layer))
             (alpha (if (sheet-transparent sheet) (funcall '%plotted-alpha host data pen layer) 255))
             (own (make-pen :color color :weight weight :linetype linetype :layer layer :alpha alpha))
             ;; the parts of the entity have their own styles
             (style (and (sheet-styles sheet) (funcall '%plot-style-for sheet data layer color)))
             (width (%weight-width sheet (or (and style (plot-style-weight style) (* 100 (plot-style-weight style))) weight))))
        ;; the parts of an insert have their own
        (cond ((eq kind :insert))
              ((eql 0 alpha) (return-from %plot-entity nil))
              (t (funcall '%write-alpha sheet alpha)))
        (when (sheet-styles sheet)
          (when style (setf color (funcall '%styled-color style color)))
          (setf (sheet-fill sheet) (and style (plot-style-fill style) (/= 64 (plot-style-fill style)) (plot-style-fill style)))
          (%write-state sheet :cap "J" (if style (plot-style-end style) 1))
          (%write-state sheet :join "j" (if style (plot-style-join style) 1)))
        (labels ((lines (paths)
                 (when paths
                   (%set-ink sheet color)
                   (let ((dashes (dashes)))
                     (dolist (path paths) (%write-line sheet path width dashes)))))
               (dashes () (if (and style (plot-style-linetype style))
                              (funcall '%style-dashes sheet style)
                              (%dash-array sheet linetype (%num (%group data 48 1.0d0)))))
               (parts (list) (dolist (groups list) (%plot-part sheet (%part-entity (%with-own-look groups data)) own depth))))
          (case kind
            (:insert (%plot-insert sheet entity own depth))
            ((:dimension :arc_dimension :large_radial_dimension) (%plot-block sheet (%com-string (%group data 2)) nil own depth))
            (:acad_table (%plot-block sheet (%com-string (%group data 2)) (funcall '%table-motion host data) own depth))
            ((:text :attrib :attdef :mtext)
             (let ((lines (case kind (:mtext entity) (:text nil) (t (%lines-of-attribute entity)))))
               (if lines
                   (parts (handler-case (%mtext-parts host lines) (unknown-mtext-code () '())))
                   (%plot-text sheet data color))))
            (:leader (parts (%leader-parts host data)))
            (:multileader (parts (%multileader-parts host data)))
            (:tolerance (parts (funcall '%tolerance-parts host data)))
            (:region (parts (funcall '%region-curves data)))
            ((:3dsolid :body :surface :planesurface :extrudedsurface :revolvedsurface :sweptsurface :loftedsurface) (parts (funcall '%solid-lines host data)))
            (:mline (parts (%mline-parts-lines host data)))
            (:hatch (%set-ink sheet color)
             (%set-line sheet width '())
             (%plot-hatch sheet data color))
            ((:solid :trace) (if (eql 0 (%sysvar-value host "FILLMODE" 1))
                                 (let ((corners (%plot-corners data))) (lines (list (append corners (list (first corners))))))
                                 (%fill-polygons sheet (list (%plot-corners data)) color)))
            (:3dface (lines (%seen-edges data)))
            (:wipeout (%plot-wipeout sheet entity))
            (:image (funcall '%plot-image sheet entity color width))
            (:point (lines (list (list (%3d (%group data 10)) (%3d (%group data 10))))))
            (:polyline (cond ((logtest (+ 16 64) (%group data 70 0)) (parts (%mesh-faces host entity)))
                             ((logtest 8 (%group data 70 0)) (lines (%joined-segments (funcall '%lines-in-space host entity))))
                             (t (%plot-polyline sheet entity color width (dashes)))))
            (:lwpolyline (%plot-polyline sheet entity color width (dashes)))
            ;; in space: a viewport can show them from a side
            ((:line :ray :xline :circle :arc :ellipse :spline :helix)
             (lines (%joined-segments (funcall '%lines-in-space host entity))))))))))

;;; --- The viewports of a sheet ---------------------------------------------------------------------------------------------------

(defun %viewport-place-function (viewport)
  "The point of the sheet for a point of the model, as VIEWPORT shows it."
  (let* ((data (entity-handle-data viewport)) (centre (%3d (%group data 10))) (view (%3d (%group data 12 '(0 0 0))))
         (target (%3d (%group data 17 '(0 0 0)))) (axes (%plane-axes (%vunit (%3d (%group data 16 '(0 0 1))))))
         (scale (/ (%num (%group data 41)) (%num (%group data 45)))) (twist (%num (%group data 51 0.0d0))) (c (cos twist)) (s (sin twist)))
    (values (lambda (point)
              (destructuring-bind (x y z) (%world->plane axes (%v- point target))
                (declare (ignore z))
                (%v+ centre (list (* scale (- (- (* c x) (* s y)) (first view))) (* scale (- (+ (* s x) (* c y)) (second view))) 0.0d0))))
            scale)))

(defun %viewport-frame (viewport)
  (destructuring-bind ((x0 y0) (x1 y1)) (%viewport-corners viewport)
    (list (list x0 y0) (list x1 y0) (list x1 y1) (list x0 y1))))

(defun %plot-viewport (sheet viewport model)
  "What VIEWPORT shows of the entities MODEL, on SHEET."
  (let* ((host (sheet-host sheet)) (data (entity-handle-data viewport)) (boundary (%boundary-of host viewport)))
    (when (and (plusp (%viewport-place viewport)) (plusp (%num (%group data 45 0.0d0))) (plusp (%num (%group data 41 0.0d0))))
      (multiple-value-bind (place scale) (%viewport-place-function viewport)
        (let ((polygon (or (and boundary (first (%joined-segments (%entity-outline host boundary))))
                           (%viewport-frame viewport)))
              (outer (sheet-place sheet)) (inner (copy-sheet sheet)))
          (setf (sheet-place inner) (lambda (point) (funcall outer (funcall place point)))
                (sheet-scale inner) (* scale (sheet-scale sheet))
                (sheet-frozen inner) (%frozen-layer-handles viewport))
          (when (eql 0 (%sysvar-value host "PSLTSCALE" 1)) (setf (sheet-dash-scale inner) (sheet-scale inner)))
          (with-saved-state (inner)
            (%write-clip inner (mapcar (lambda (point) (%page-point sheet point)) polygon))
            (dolist (entity model) (%plot-entity inner entity (make-pen))))))
      (unless boundary
        (when (eq t (%plotted-layer-p sheet (or (%com-string (%group data 8)) "0")))
          (let ((corners (%viewport-frame viewport)) (layer (or (%com-string (%group data 8)) "0")))
            (%plot-entity sheet (%part-entity (list (cons 0 "LWPOLYLINE") (cons 8 layer) (cons 62 (%group data 62 256))
                                                    (cons 370 (%group data 370 -1)) (cons 390 (%group data 390)) (cons 90 4) (cons 70 1)
                                                    (cons 10 (first corners)) (cons 10 (second corners)) (cons 10 (third corners))
                                                    (cons 10 (fourth corners))))
                          (make-pen))))))))

(defun %plot-space (sheet block)
  "What the layout of BLOCK shows: its viewports, and its entities."
  (let ((host (sheet-host sheet)) (*outline-arc-steps* 180))
    (%write-state sheet :cap "J" 1)
    (%write-state sheet :join "j" 1)
    (when (%paper-block-name-p block)
      (let ((model (%drawn-order host "*Model_Space")))
        (dolist (viewport (%sheet-viewports host block))
          (unless (or (%sheet-p viewport) (eq :frozen (%plotted-layer-p sheet (or (%com-string (%entity-group-value viewport 8)) "0"))))
            (%plot-viewport sheet viewport model)))))
    (dolist (entity (%drawn-order host block))
      (when entity (%plot-entity sheet entity (make-pen))))))

;;; --- The file ---------------------------------------------------------------------------------------------------------------------

(defstruct page
  "A page of a PDF file, WIDTH by HEIGHT points, that shows CONTENT, operators in ASCII. It is shown turned clockwise by TURN
degrees. PICTURES, ALPHAS and SHADES are the vectors of a sheet."
  width height (turn 0) content (pictures #()) (alphas #()) (shades #()))

(defun %objects-of-page (page)
  "How many objects of a PDF file PAGE takes: itself, its content, the pictures, each before its mask, and the shades with their
colours."
  (+ 2 (loop for (nil . picture) across (page-pictures page) when picture sum (if (third picture) 2 1))
     (* 2 (length (page-shades page)))))

(defun %write-pdf (path title pages)
  "Write the PDF file PATH of PAGES."
  (let ((offsets '()) (place 0)
        ;; the first four objects are the catalog, the pages, the font and the title
        (starts (loop for page in pages for start = 5 then (+ start size) for size = (%objects-of-page page) collect start)))
    (with-open-file (out path :direction :output :if-exists :supersede :element-type '(unsigned-byte 8))
      (labels ((put (control &rest arguments)
                 (let ((text (apply #'format nil control arguments)))
                   (incf place (length text))
                   (write-sequence (map '(vector (unsigned-byte 8)) #'char-code text) out)))
               (object (control &rest arguments)
                 (push place offsets)
                 (put "~D 0 obj~%~?~%endobj~%" (length offsets) control arguments))
               (picture (entries octets mask)
                 (push place offsets)
                 (put "~D 0 obj~%<< /Type /XObject /Subtype /Image ~A~@[ /SMask ~D 0 R~] /Length ~D >>~%stream~%"
                      (length offsets) entries (and mask (1+ (length offsets))) (length octets))
                 (incf place (length octets))
                 (write-sequence octets out)
                 (put "~%endstream~%endobj~%")
                 (when mask (picture (first mask) (second mask) nil)))
               (page (page start)
                 (let* ((next (+ 2 start))
                        (names (loop for (nil . picture) across (page-pictures page) for index from 0
                                     when picture collect (format nil "/Im~D ~D 0 R" index next)
                                       and do (incf next (if (third picture) 2 1)))))
                   (object "<< /Type /Page /Parent 2 0 R /MediaBox [0 0 ~D ~D] /Rotate ~D /Resources << /Font << /F1 3 0 R >>~@[ /XObject <<~{ ~A~} >>~]~@[ /ExtGState <<~{ ~A~} >>~]~@[ /Shading <<~{ ~A~} >>~] >> /Contents ~D 0 R >>"
                           (round (page-width page)) (round (page-height page)) (page-turn page) names
                           (loop for alpha across (page-alphas page)
                                 collect (format nil "/A~D << /ca ~A /CA ~:*~A >>" alpha (%pdf-number (/ alpha 255))))
                           ;; after the pictures, each after its colours
                           (loop for nil across (page-shades page) for index from 0
                                 collect (format nil "/Sh~D ~D 0 R" index (+ next 1 (* 2 index))))
                           (1+ start))
                   (object "<< /Length ~D >>~%stream~%~A~%endstream" (length (page-content page)) (page-content page))
                   (loop for (nil . it) across (page-pictures page) when it do (apply #'picture it))
                   (loop for (type colors) across (page-shades page)
                         do (object "<< /FunctionType 0 /Domain [0 1] /Range [0 1 0 1 0 1] /Size [65] /BitsPerSample 8 /Filter /ASCIIHexDecode /Length ~D >>~%stream~%~A>~%endstream"
                                    (1+ (length colors)) colors)
                            (object "<< /ShadingType ~D /ColorSpace /DeviceRGB /Coords ~A /Extend [true true] /Function ~D 0 R >>"
                                    type (if (= 2 type) "[0 0 1 0]" "[0 0 0 0 0 1]") (length offsets))))))
        (put "%PDF-1.4~%")
        (object "<< /Type /Catalog /Pages 2 0 R >>")
        (object "<< /Type /Pages /Kids [~{~D 0 R~^ ~}] /Count ~D >>" starts (length pages))
        (object "<< /Type /Font /Subtype /Type1 /BaseFont /Helvetica /Encoding /WinAnsiEncoding >>")
        (object "<< /Title ~A /Producer (clautolisp) >>" (%pdf-string title))
        (mapc #'page pages starts)
        (let ((table place))
          (put "xref~%0 ~D~%0000000000 65535 f ~%" (1+ (length offsets)))
          (dolist (offset (reverse offsets)) (put "~10,'0D 00000 n ~%" offset))
          (put "trailer~%<< /Size ~D /Root 1 0 R /Info 4 0 R >>~%startxref~%~D~%%%EOF~%" (1+ (length offsets)) table))))
    path))
