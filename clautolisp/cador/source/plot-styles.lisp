;;;; plot-styles.lisp -- the plot style tables (.ctb and .stb files): what the entities look like on paper.
;;;;
;;;; Measured in AutoCAD 2022 with tables made for it: probes/sunset/plot-styles-1.scr and the following. A .ctb has a style for
;;;; each of the 255 colours, a .stb has styles with names. The files are text, packed: "color=-1", "lineweight=14"... The tables
;;;; that come with every AutoCAD and only change the colours are known without their files.

(in-package #:clautolisp.cador)

(defvar *octets-unpacker* nil
  "A function of a vector of octets, the place where a zlib stream starts, and how many octets it gives. It returns them.")

;;; --- The files --------------------------------------------------------------------------------------------------------------

(defun %plot-table-text (octets)
  "The text in the plot style table that OCTETS are, or NIL."
  (let ((mark (search (map 'vector #'char-code "pmzlibcodec") octets)))
    (and mark *octets-unpacker*
         (flet ((number (at) (loop for i below 4 sum (ash (aref octets (+ at i)) (* 8 i)))))
           (let ((size (number (+ mark 15))))
             (and (< 0 size 20000000)
                  (map 'string #'code-char (funcall *octets-unpacker* octets (+ mark 23) size))))))))

(defun %plot-table-tree (text)
  "TEXT as a list of (KEY . VALUE), VALUE being a string or, for what is in braces, such a list."
  (with-input-from-string (in text)
    (labels ((entries ()
               (loop for line = (read-line in nil) while line
                     for whole = (string-trim '(#\Space #\Tab #\Return #\Nul) line)
                     for equal = (position #\= whole)
                     until (string= whole "}")
                     when (and (null equal) (plusp (length whole)) (char= #\{ (char whole (1- (length whole)))))
                       collect (cons (subseq whole 0 (1- (length whole))) (entries))
                     when equal
                       ;; a string begins with a quote, and has none at its end
                       collect (cons (subseq whole 0 equal) (string-left-trim "\"" (subseq whole (1+ equal)))))))
      (entries))))

(defun %plot-style-of (entries weights)
  (flet ((value (key default)
           (let ((text (cdr (assoc key entries :test #'string=)))) (or (and (stringp text) (parse-integer text :junk-allowed t)) default))))
    (let* ((color (ldb (byte 32 0) (value "color" -1))) (policy (value "color_policy" 1)) (weight (value "lineweight" 0))
           (rgb (list (ldb (byte 8 16) color) (ldb (byte 8 8) color) (ldb (byte 8 0) color)))
           ;; with 1, 6 or 7 the colour is that of the entity, whatever the colour is
           (own (or (= color #xFFFFFFFF) (member policy '(1 6 7)) (and (member policy '(2 3)) (equal rgb '(255 255 255)))))
           (linetype (value "linetype" 31)) (fill (value "fill_style" 73)))
      (make-plot-style
       :color (cond (own nil)
                    ;; an index of the palette
                    ((= #xC2 (ash color -24)) (%plotted-index-rgb (ldb (byte 8 0) color)))
                    (t rgb))
       :gray (and (member policy '(2 3)) t)
       :screen (max 0 (min 100 (value "screen" 100)))
       :linetype (and (<= 0 linetype 30) linetype)
       :adaptive (not (equalp "FALSE" (cdr (assoc "adaptive_linetype" entries :test #'string=))))
       :weight (and (plusp weight) (nth (1- weight) weights))
       :fill (and (<= 64 fill 72) fill)
       ;; butt, square, round, diamond, that of the entity
       :end (case (value "end_style" 4) (0 0) (1 2) (t 1))
       ;; miter, bevel, round, diamond, that of the entity
       :join (case (value "join_style" 5) (0 0) (1 2) (t 1))))))

(defun %plot-table-of-text (text)
  (let* ((tree (%plot-table-tree text)) (styles (cdr (assoc "plot_style" tree :test #'string=)))
         (weights (loop for (nil . value) in (cdr (assoc "custom_lineweight_table" tree :test #'string=)) collect (%decimal-of value)))
         (list (loop for (nil . entries) in styles
                     when (consp entries)
                       collect (cons (or (cdr (assoc "name" entries :test #'string=)) "") (%plot-style-of entries weights)))))
    (and list
         (make-style-table
          :scale (if (equalp "TRUE" (cdr (assoc "apply_factor" tree :test #'string=)))
                     (%decimal-of (cdr (assoc "scale_factor" tree :test #'string=)))
                     1.0d0)
          :by-color (and (equalp "TRUE" (cdr (assoc "aci_table_available" tree :test #'string=))) (map 'vector #'cdr list))
          :by-name list))))

(defun %decimal-of (text)
  "The number that TEXT, such as \"0.05\", begins with."
  (let* ((text (string-trim " " (or text ""))) (point (position #\. text))
         (whole (or (parse-integer text :end point :junk-allowed t) 0)) (digits (if point (subseq text (1+ point)) ""))
         (part (or (parse-integer digits :junk-allowed t) 0)))
    (%num (+ whole (/ part (expt 10 (or (position-if-not #'digit-char-p digits) (length digits))))))))

(defun %known-plot-table (name)
  "The table NAME, one of those that need no file."
  (flet ((all (&rest looks) (make-style-table :by-color (make-array 255 :initial-element (apply #'make-plot-style looks)))))
    (let ((name (string-downcase name)))
      (cond ((string= name "monochrome.ctb") (all :color '(0 0 0)))
            ((string= name "grayscale.ctb") (all :gray t))
            ((string= name "fill patterns.ctb")
             (let ((table (all)))
               (loop for i below 9 do (setf (aref (style-table-by-color table) i) (make-plot-style :fill (+ 64 i))))
               table))
            ((and (< 14 (length name)) (string= "screening " name :end2 10) (string= "%.ctb" name :start2 (- (length name) 5)))
             (let ((screen (parse-integer name :start 10 :junk-allowed t))) (and screen (<= 0 screen 100) (all :screen screen))))
            ((string= name "monochrome.stb")
             (make-style-table :by-name (list (cons "Normal" (make-plot-style)) (cons "Style 1" (make-plot-style :color '(0 0 0))))))))))

(defun %plot-table-named (name)
  "The plot style table in the file NAME, or one of those that need none; NIL when there is no such table."
  (and (stringp name) (string/= "" name)
       (or (let ((file (%find-support-file (list name (%file-base name)))))
             (and file (ignore-errors (%plot-table-of-text (%plot-table-text (%file-octets file))))))
           (%known-plot-table (%file-base name)))))

;;; --- The style of an entity -------------------------------------------------------------------------------------------------

(defun %plot-style-name (host data layer)
  "The name of the plot style of the entity DATA, in a drawing with names."
  (flet ((name (handle)
           (let ((dictionary (%named-object-handle host "ACAD_PLOTSTYLENAME")))
             (and dictionary (stringp handle) (car (rassoc handle (%dictionary-entries host dictionary) :test #'equalp))))))
    (or (name (%com-string (%group data 390)))
        (name (%com-string (%layer-record-group host layer 390)))
        "Normal")))

(defun %plot-style-for (sheet data layer color)
  "The style for the entity DATA of the COLOR, an index or a true colour, or NIL. A table by colours does not change what has a
true colour."
  (let ((table (sheet-styles sheet)))
    (cond ((null table) nil)
          ((style-table-by-color table)
           (and (integerp color) (<= 1 color (length (style-table-by-color table))) (aref (style-table-by-color table) (1- color))))
          (t (cdr (assoc (%plot-style-name (sheet-host sheet) data layer) (style-table-by-name table) :test #'string-equal))))))

(defun %styled-color (style color)
  "COLOR, an index or (RED GREEN BLUE), as STYLE has it on paper; always the latter."
  (let* ((rgb (or (plot-style-color style) (if (consp color) color (%plotted-index-rgb color))))
         (rgb (if (plot-style-gray style)
                  (let ((gray (/ (+ (* 299 (first rgb)) (* 587 (second rgb)) (* 114 (third rgb))) 1000))) (list gray gray gray))
                  rgb))
         (ink (/ (plot-style-screen style) 100)))
    (mapcar (lambda (part) (+ (* ink part) (* 255 (- 1 ink)))) rgb)))

;;; --- The line patterns ------------------------------------------------------------------------------------------------------

(defparameter *plot-linetypes*
  #(()                                                    ; solid
    (150 100) (0 100) (130 60 0 60)                       ; dashed, dotted, dash dot
    (125 375) (250 250) (375 125)                         ; short, medium, long dash
    (250 750) (500 500) (750 250)                         ; the same, twice as long
    (300 200) (200 60 60 60 60 60)                        ; medium long dash; medium dash and two short ones
    (350 50 50 50) (350 50 0 50 0 50)                     ; long dash and a short one; long dash and two dots
    (400 50 0 50) (250 50 0 50 50 50 0 50) (0 500)        ; long dash and a dot; medium, dot, short, dot; sparse dots
    ;; those of ISO
    (235 60) (235 355) (470 60 0 60) (470 60 0 60 0 60) (470 60 0 60 0 60 0 60) (0 395)
    (470 60 120 60) (470 60 120 60 120 60) (235 60 0 60) (235 60 235 60 0 60) (235 60 0 60 0 60)
    (235 60 235 60 0 60 0 60) (235 60 0 60 0 60 0 60) (235 60 235 60 0 60 0 60 0 60))
  "The dashes, 0 for a dot, and the gaps after them of the line patterns of plot styles, in thousandths of an inch on the paper.")

(defun %style-dashes (sheet style)
  "What stands for the dashes of a line in the line pattern of STYLE."
  (list :style (mapcar (lambda (length) (* length 72/1000 (style-table-scale (sheet-styles sheet))))
                       (aref *plot-linetypes* (plot-style-linetype style)))
        (and (plot-style-adaptive style) (if (< 16 (plot-style-linetype style)) 36 t))
        (plot-style-end style)))

(defun %write-patterned-line (sheet path width dashes)
  "The line through PATH, of WIDTH, with DASHES made by %STYLE-DASHES. An adaptive pattern is there a whole number of times, and
the line begins and ends in the middle of its first dash."
  (destructuring-bind (lengths adaptive end) (rest dashes)
    (let* ((length (%page-length sheet path)) (sum (reduce #'+ lengths)))
      (cond
        ((or (null lengths) (<= length 0)) (%set-line sheet width '()) (%write-path sheet path))
        (t
         (let* ((unit (if (realp adaptive) (* adaptive (style-table-scale (sheet-styles sheet))) sum))
                (factor (if adaptive (/ length (* unit (max 1 (floor (+ 1/2 (/ length unit)))))) 1))
                (lengths (mapcar (lambda (part) (* factor part)) lengths)) (sum (* factor sum))
                (phase (if adaptive (/ (first lengths) 2) 0)) (runs '()) (dots '()) (at 0))
           (loop for (ink gap) on lengths by #'cddr
                 do (cond ((plusp ink) (push ink runs) (push gap runs))
                          (runs (incf (first runs) gap)))
                    (when (zerop ink) (push at dots))
                    (incf at (+ ink gap)))
           (when runs
             (%write-state sheet :cap "J" 0)
             (%set-line sheet width (reverse runs) phase)
             (%write-path sheet path))
           (%write-state sheet :cap "J" 1)
           (dolist (dot (reverse dots))
             (%set-line sheet width (list 0 sum) (mod (- phase dot) sum))
             (%write-path sheet path))
           ;; the dashes have flat ends, the line has those of the style
           (when (and runs (eql 1 end) (< 0.5d0 width))
             (%set-line sheet width '())
             (dolist (point (list (first path) (car (last path)))) (%write-path sheet (list point point))))
           (%write-state sheet :cap "J" end)))))))

;;; --- The fill patterns ------------------------------------------------------------------------------------------------------

(defun %write-fill-pattern (sheet corners fill color)
  "The pattern FILL, from 65 to 72, over the box CORNERS, ((X Y) (X Y)) in points of the page, where the area is the clip."
  (destructuring-bind ((left low) (right high)) corners
    (let ((soft (mapcar (lambda (part) (/ (+ part 255) 2)) color)))
      (labels ((line (x y u v) (%write-operator sheet "m" x y) (%write-operator sheet "l" u v) (%write-operator sheet "S"))
               (steps (from to step function) (loop for i from (floor from step) to (ceiling to step) do (funcall function (* i step))))
               (across () (steps low high 36 (lambda (y) (line left y right y))))
               (up () (steps left right 36 (lambda (x) (line x low x high))))
               (rising (step) (steps (- left high) (- right low) step (lambda (d) (line (+ low d) low (+ high d) high))))
               (falling (step) (steps (+ left low) (+ right high) step (lambda (d) (line (- d low) low (- d high) high)))))
        (%set-ink sheet (if (member fill '(65 67 71)) soft color))
        (%set-line sheet (if (member fill '(65 67)) 1 0) '())
        (ecase fill
          (65 (steps left right 8 (lambda (x) (steps low high 8 (lambda (y) (%write-operator sheet "re" (1+ x) (1+ y) 4 4)))))
           (%write-operator sheet "S"))
          (66 (across) (up))
          (67 (rising 8) (falling 8))
          (68 (across))
          (69 (falling (* 36 (sqrt 2.0d0))))
          (70 (rising (* 36 (sqrt 2.0d0))))
          (71 (steps left right 4 (lambda (x) (steps low high 4 (lambda (y) (%write-operator sheet "re" (1+ x) (1+ y) 1 1)))))
           (%write-operator sheet "f"))
          (72 (up)))))))
