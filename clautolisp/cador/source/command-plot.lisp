;;;; command-plot.lisp -- -PLOT: a layout, or the model, in a PDF file.
;;;;
;;;; AutoCAD 2022 (its core console): probes/sunset/plot-command-1.scr and the following. BricsCAD V25 and V27 ask the same
;;;; questions in the same order (probe-plot-prompts.lsp, which plotted nothing); what their files look like was not measured.

(in-package #:clautolisp.cador)

(defparameter *pdf-plotters*
  '((:autocad "DWG To PDF.pc3" "AutoCAD PDF (General Documentation).pc3" "AutoCAD PDF (High Quality Print).pc3"
     "AutoCAD PDF (Smallest File).pc3" "AutoCAD PDF (Web and Mobile).pc3")
    (:bricscad "Print As PDF.pc3"))
  "The plotters of each product that write PDF files.")

(defun %pdf-plotters () (rest (assoc (if (%bricscad-p) :bricscad :autocad) *pdf-plotters*)))

;;; --- The sizes of paper ------------------------------------------------------------------------------------------------------

;;; The papers and their margins: probes/sunset/probe-plot-activex.lsp and the three that follow it.

(defparameter *paper-sizes*
  '(("ISO" "B5" 176 250 :full-bleed) ("ISO" "B4" 250 353 :full-bleed) ("ISO" "B3" 353 500 :full-bleed) ("ISO" "B2" 500 707 :full-bleed)
    ("ISO" "B1" 707 1000 :full-bleed) ("ISO" "B0" 1000 1414 :full-bleed) ("ISO" "A5" 148 210 :full-bleed)
    ("ISO" "2A0" 1189 1682 :full-bleed :upright) ("ISO" "4A0" 1682 2378 :full-bleed :upright)
    ("ISO" "A4" 210 297) ("ISO" "A3" 297 420) ("ISO" "A2" 420 594) ("ISO" "A1" 594 841) ("ISO" "A0" 841 1189 :upright)
    ("ARCH" "E1" 30 42 :upright) ("ARCH" "E" 36 48 :upright) ("ARCH" "D" 24 36) ("ARCH" "C" 18 24) ("ARCH" "B" 12 18 :full-bleed)
    ("ARCH" "A" 9 12 :full-bleed) ("ANSI" "F" 28 40 :full-bleed :upright) ("ANSI" "E" 34 44 :upright) ("ANSI" "D" 22 34)
    ("ANSI" "C" 17 22) ("ANSI" "B" 11 17) ("ANSI" "A" 8.5d0 11))
  "(STANDARD SIZE WIDTH HEIGHT [:FULL-BLEED] [:UPRIGHT]) of the papers of DWG To PDF.pc3, upright: in mm, or in inches for ARCH and
ANSI. FULL-BLEED: only without margins; UPRIGHT: only in that direction.")

(defparameter *other-papers*
  '(("Letter" 8.5d0 11 t 6.35d0) ("Legal" 8.5d0 14 t 6.35d0) ("ISO B5" 182 237 nil 20.0d0) ("ISO B5" 237 182 nil 20.0d0)
    ("ISO B4" 250 354 nil 20.0d0) ("ISO B4" 354 250 nil 20.0d0) ("ISO B2" 500 707 nil 20.0d0) ("ISO B2" 707 500 nil 20.0d0)
    ("ISO B1" 707 1000 nil 20.0d0) ("ISO B1" 1000 707 nil 20.0d0) ("ISO C5" 229 162 nil 20.0d0) ("700mm" 700 1000 nil 20.0d0)
    ("ISO A0" 1189 841 nil 20.0d0) ("ANSI E" 44 34 t 19.05d0) ("ARCH E" 48 36 t 19.05d0) ("ARCH E1" 42 30 t 19.05d0))
  "(NAME WIDTH HEIGHT INCHES MARGIN) of the papers that BricsCAD has without a plotter, besides the plain ones; those in pixels left out.")

(defstruct paper name (width 0) (height 0) (inches nil) (margins '(0 0)))

(defun %named-paper (name width height inches margins)
  (make-paper :name (format nil "~A (~A x ~A ~A)" name (%fixed-text width 2)
                            ;; as BricsCAD writes it
                            (if (string= name "Legal") "14.0" (%fixed-text height 2)) (if inches "Inches" "MM"))
              :width width :height height :inches inches :margins margins))

(defun %papers-of-sizes (kinds margins)
  "The papers of *PAPER-SIZES* of the KINDS :FULL-BLEED, :EXPAND and :PLAIN; MARGINS is called with the kind and whether it is in inches."
  (loop for (standard size width height . marks) in *paper-sizes*
        for inches = (string/= standard "ISO")
        append (loop for kind in (if (member :full-bleed marks) '(:full-bleed) '(:full-bleed :expand :plain))
                     when (member kind kinds)
                       append (loop for (w h) in (if (member :upright marks)
                                                     (list (list width height))
                                                     (list (list height width) (list width height)))
                                    collect (%named-paper (format nil "~A ~A~A" standard
                                                                  (ecase kind (:full-bleed "full bleed ") (:expand "expand ") (:plain ""))
                                                                  size)
                                                          w h inches (funcall margins kind inches))))))

(defun %all-papers ()
  "Every paper of the plotters of PDF files, with its margins at the sides and above and below, in mm."
  (append
   (when (%bricscad-p)
     (loop for (standard names) in '(("ISO" ("A0" "A1" "A2" "A3" "A4" "A5" "B0" "B1" "B2" "B3" "B4" "B5"))
                                     ("ANSI" ("A" "B" "C" "D" "E")) ("ARCH" ("A" "B" "C" "D" "E")))
           append (loop for size in names
                        for (nil nil width height) = (find-if (lambda (row) (and (string= standard (first row)) (string= size (second row))))
                                                              *paper-sizes*)
                        collect (make-paper :name (cond ((string= standard "ISO") size)
                                                        (t (format nil "~A ~A" (if (string= standard "ARCH") "Arch" standard) size)))
                                            :width width :height height :inches (string/= standard "ISO")))))
   (%papers-of-sizes '(:full-bleed :expand :plain)
                     (lambda (kind inches)
                       (declare (ignore inches))
                       ;; BricsCAD adds a line of its own: 1/32 of an inch
                       (mapcar (lambda (margin) (if (%bricscad-p) (+ margin 0.79375d0) margin))
                               (ecase kind (:full-bleed '(0 0)) (:expand '(5 10)) (:plain '(5 17))))))))

(defun %papers-without-plotter ()
  (append (when (%bricscad-p)
            (loop for (name width height inches margin) in *other-papers*
                  collect (%named-paper name width height inches (list (if inches 6.35d0 7.5d0) margin))))
          (%papers-of-sizes '(:plain) (lambda (kind inches) (declare (ignore kind)) (if inches '(6.35d0 19.05d0) '(7.5d0 20.0d0))))))

(defun %plain-paper-name (name)
  "NAME without what differs between the name that is shown, in English or in French, and the one that is kept."
  (let ((name (string-upcase (substitute #\Space #\_ name))))
    (flet ((changed (from to name)
             (let ((at (search from name))) (if at (concatenate 'string (subseq name 0 at) to (subseq name (+ at (length from)))) name))))
      (changed "POUCES" "INCHES" name))))

(defun %find-paper (name papers)
  (find (%plain-paper-name name) papers :key (lambda (paper) (%plain-paper-name (paper-name paper))) :test #'string=))

(defun %lone-size-p (name)
  "Whether NAME is a size without its standard."
  (or (find name *paper-sizes* :key #'second :test #'string-equal :end 14) (string-equal name "Letter")))

(defun %paper-named (name &key asked)
  "The paper NAME of the plotters of PDF files; ASKED: an answer to -PLOT."
  (when (and asked (%lone-size-p name))
    (%report-drawing-option (format nil "the paper ~A of -PLOT" name) "it wants the whole name" "a size will do"))
  (or (%find-paper name (%all-papers))
      (and (%bricscad-p) (string-equal name "Letter") (%find-paper "ANSI A" (%all-papers)))))

(defun %kept-paper-name (paper) (substitute #\_ #\Space (paper-name paper)))

(defun %paper-unit (paper) (if (paper-inches paper) 25.4d0 1.0d0))

;;; --- What a layout says --------------------------------------------------------------------------------------------------------

(defstruct plot
  "How to plot: AREA is :DISPLAY, :EXTENTS, :LIMITS, :VIEW, :WINDOW or :LAYOUT, BOX the low and the high corner of a window, RATIO
the units of paper for one of the drawing or :FIT, OFFSET a list of two or :CENTER."
  layout device paper inches landscape upside-down (area :display) (view "") (box '((0.0d0 0.0d0) (0.0d0 0.0d0))) (ratio :fit)
  (terms '(1.0d0 1.0d0)) (offset '(0.0d0 0.0d0)) (styles t) (table "") (weights t) (scale-weights nil) file)

(defparameter *plot-areas* '(:display :extents :limits :view :window :layout) "In the order of the group 74.")

(defparameter *plot-scales*
  '((16 1 1) (17 1 2) (18 1 4) (19 1 5) (20 1 8) (21 1 10) (22 1 16) (23 1 20) (24 1 30) (25 1 40) (26 1 50) (27 1 100) (28 2 1)
    (29 4 1) (30 8 1) (31 10 1) (32 100 1) (33 1000 1) (1 1 1536) (2 1 768) (3 1 384) (4 1 192) (5 1 128) (6 1 96) (7 1 64) (8 1 48)
    (9 1 32) (10 1 24) (11 1 16) (12 1 12) (13 1 4) (14 1 2) (15 1 1))
  "The group 75 of the scales that have one, the decimal ones first.")

(defun %plot-settings (layout)
  "The groups of LAYOUT before its marker AcDbLayout."
  (let ((entity (layout-entity layout))) (and entity (ldiff (entity-handle-data entity) (%layout-groups entity)))))

(defun %shown-settings (host layout)
  "The settings of LAYOUT; of one that was never shown, those that it gets then."
  (let ((settings (%plot-settings layout)) (block (layout-block layout)))
    (if (or (not (%paper-block-name-p block)) (%sheet-viewports host block))
        settings
        (%first-settings host settings (%drawn-order host block)))))

(defun %turned-p (paper landscape)
  "Whether the drawing is turned on PAPER by a quarter, clockwise."
  (if landscape (< (paper-width paper) (paper-height paper)) (< (paper-height paper) (paper-width paper))))

(defun %landscape-p (paper turned)
  "Whether the drawing lies on PAPER when it is TURNED or not."
  (if (< (paper-width paper) (paper-height paper)) turned (not turned)))

(defun %plot-of-layout (host layout)
  "What -PLOT proposes for LAYOUT."
  (let* ((data (%shown-settings host layout)) (model (string-equal "Model" (layout-name layout))) (flags (%group data 70 0))
         (device (or (%com-string (%group data 2)) "")) (known (find device (%pdf-plotters) :test #'string-equal))
         (name (or (%com-string (%group data 4)) ""))
         ;; AutoCAD keeps the paper only with its plotter: another one proposes its own first paper
         (paper (or (and (or known (%bricscad-p)) (%paper-named name)) (%paper-named "ANSI A (11.00 x 8.50 Inches)")))
         ;; a layout that has no paper yet is turned
         (turns (if (or (null data) (string= "" name)) 1 (%group data 73 0))) (turned (oddp turns))
         (top (%num (%group data 142 1.0d0))) (bottom (%num (%group data 143 1.0d0))) (unit (if (eql 0 (%group data 72 0)) 25.4d0 1.0d0))
         (x (/ (%num (%group data 46 0.0d0)) unit)) (y (/ (%num (%group data 47 0.0d0)) unit)))
    (make-plot :layout layout :device (or known "") :paper paper
               :inches (eql 0 (%group data 72 0))
               :landscape (%landscape-p paper turned)
               :upside-down (<= 2 turns)
               :area (cond ((null data) (if model :display :layout)) (t (or (nth (%group data 74 0) *plot-areas*) :display)))
               :view (or (%com-string (%group data 6)) "")
               :box (list (list (%num (%group data 48 0.0d0)) (%num (%group data 49 0.0d0)))
                          (list (%num (%group data 140 0.0d0)) (%num (%group data 141 0.0d0))))
               ;; a standard scale that is no scale: it fits
               :ratio (cond ((null data) (if model :fit 1.0d0))
                            ((and (logtest 16 flags) (eql 0 (%group data 75 0))) :fit)
                            ((plusp bottom) (/ top bottom))
                            (t 1.0d0))
               :terms (list top bottom)
               :offset (cond ((logtest 4 flags) :center) (turned (list y x)) (t (list x y)))
               :table (or (%com-string (%group data 7)) "") :weights (or (null data) (logtest 128 flags))
               :scale-weights (logtest 64 flags))))

(defun %keep-plot (plot)
  "Give the layout of PLOT its settings."
  (let* ((entity (layout-entity (plot-layout plot))) (data (and entity (entity-handle-data entity)))
         (rest (and entity (%layout-groups entity))) (paper (plot-paper plot)) (unit (if (plot-inches plot) 25.4d0 1.0d0))
         (turned (%turned-p paper (plot-landscape plot))) (fit (eq :fit (plot-ratio plot)))
         (offset (if (consp (plot-offset plot)) (mapcar (lambda (length) (* unit length)) (plot-offset plot)) '(0.0d0 0.0d0)))
         (standard (if fit 0 (first (find-if (lambda (row) (< (abs (- (plot-ratio plot) (/ (second row) (third row)))) 1d-12)) *plot-scales*))))
         (settings (ldiff data rest)) (side (%num (first (paper-margins paper)))) (end (%num (second (paper-margins paper))))
         (keep (%paper-unit paper)))
    (when entity
      (flet ((put (code value) (setf settings (%put-group settings code value))))
        (put 2 (plot-device plot)) (put 4 (%kept-paper-name paper))
        (put 40 side) (put 41 end) (put 42 side) (put 43 end)
        (put 44 (* keep (%num (paper-width paper)))) (put 45 (* keep (%num (paper-height paper))))
        (put 46 (%num (if turned (second offset) (first offset)))) (put 47 (%num (if turned (first offset) (second offset))))
        (destructuring-bind ((x0 y0) (x1 y1)) (plot-box plot) (put 48 x0) (put 49 y0) (put 140 x1) (put 141 y1))
        (put 142 (%num (first (plot-terms plot)))) (put 143 (%num (second (plot-terms plot))))
        (put 72 (if (plot-inches plot) 0 1)) (put 73 (+ (if turned 1 0) (if (plot-upside-down plot) 2 0)))
        (put 74 (position (plot-area plot) *plot-areas*)) (put 6 (plot-view plot)) (put 7 (plot-table plot))
        (put 75 (or standard 0))
        (put 147 (/ (%num (first (plot-terms plot))) (%num (second (plot-terms plot)))))
        (put 70 (logior (logandc2 (%group settings 70 0) (+ 4 16 32 64 128))
                        (if (eq :center (plot-offset plot)) 4 0) (if standard 16 0) (if (plot-styles plot) 32 0)
                        (if (plot-scale-weights plot) 64 0) (if (plot-weights plot) 128 0))))
      (setf (entity-handle-data entity) (append settings rest)))))

;;; --- The page ----------------------------------------------------------------------------------------------------------------------

(defun %plotted-box (host plot)
  "The low and the high corner of what PLOT shows of its layout."
  (let ((model (string-equal "Model" (layout-name (plot-layout plot)))) (block (layout-block (plot-layout plot))))
    (flet ((around (centre height width)
             (list (list (- (first centre) (/ width 2)) (- (second centre) (/ height 2)))
                   (list (+ (first centre) (/ width 2)) (+ (second centre) (/ height 2))))))
      (ecase (plot-area plot)
        (:window (destructuring-bind ((x0 y0) (x1 y1)) (plot-box plot)
                   (list (list (min x0 x1) (min y0 y1)) (list (max x0 x1) (max y0 y1)))))
        (:limits (list (%xy (%sysvar-value host "LIMMIN" '(0 0))) (%xy (%sysvar-value host "LIMMAX" '(12 9)))))
        ((:display :layout)
         (let ((height (%num (%sysvar-value host "VIEWSIZE" 0.0d0))))
           (if (and model (eq :display (plot-area plot)) (plusp height))
               (around (%xy (%sysvar-value host "VIEWCTR" '(0 0))) height (* 4/3 height))
               (%extents-of-block host block))))
        (:view (let* ((record (cador-find-table-record host :view (plot-view plot))) (data (symbol-table-record-data record)))
                 (around (%xy (%group data 10)) (%num (%group data 40)) (%num (%group data 41)))))
        (:extents (%extents-of-block host block))))))

(defun %extents-of-block (host block)
  "The low and the high corner of what is drawn in BLOCK, or of the limits when that is nothing."
  (let ((boxes (with-block-boxes ()
                 (loop for entity in (%drawn-order host block)
                       for box = (and entity (not (and (%sheet-viewport-p entity)))
                                      (not (eq :frozen (%plotted-layer-p (make-sheet :host host)
                                                                         (or (%com-string (%entity-group-value entity 8)) "0"))))
                                      (ignore-errors (%entity-bounding-box host entity)))
                       when box collect box))))
    (if boxes
        (list (list (%num (reduce #'min boxes :key #'caar)) (%num (reduce #'min boxes :key #'cadar)))
              (list (%num (reduce #'max boxes :key #'caadr)) (%num (reduce #'max boxes :key #'cadadr))))
        (list (%xy (%sysvar-value host "LIMMIN" '(0 0))) (%xy (%sysvar-value host "LIMMAX" '(12 9)))))))

(defun %cut-box (box other)
  "What BOX and OTHER, lists of two corners, have in common."
  (destructuring-bind ((x0 y0) (x1 y1)) box
    (destructuring-bind ((u0 v0) (u1 v1)) other
      (list (list (max x0 u0) (max y0 v0)) (list (min x1 u1) (min y1 v1))))))

(defun %fitted-plot (host plot)
  "Values: the width and the height of what can be printed, as the drawing of PLOT sees it, in mm; the mm of one unit of the drawing;
the box that is plotted, or NIL for a layout, its width and its height."
  (let* ((paper (plot-paper plot)) (unit (%paper-unit paper)) (turned (%turned-p paper (plot-landscape plot)))
         (page-x (- (* unit (paper-width paper)) (* 2 (first (paper-margins paper)))))
         (page-y (- (* unit (paper-height paper)) (* 2 (second (paper-margins paper)))))
         (across (if turned page-y page-x)) (up (if turned page-x page-y))
         (length (if (plot-inches plot) 25.4d0 1.0d0)) (layout (eq :layout (plot-area plot)))
         (box (if layout nil (%plotted-box host plot)))
         (wide (if layout nil (max 1d-9 (- (caadr box) (caar box))))) (tall (if layout nil (max 1d-9 (- (cadadr box) (cadar box))))))
    (values across up
            (cond ((not (eq :fit (plot-ratio plot))) (* length (plot-ratio plot)))
                  (layout length)
                  (t (min (/ across wide) (/ up tall))))
            box wide tall)))

(defun %write-plot (host plot)
  "Write the file of PLOT. Return the width and the height of what it shows, in the units of its paper."
  (funcall '%regenerate-fields host 4)
  (let* ((paper (plot-paper plot)) (unit (%paper-unit paper)) (turned (%turned-p paper (plot-landscape plot)))
         (width (* unit (paper-width paper))) (height (* unit (paper-height paper)))
         (side (first (paper-margins paper))) (end (second (paper-margins paper)))
         (page-x (- width (* 2 side))) (page-y (- height (* 2 end))) ; what can be printed
         (length (if (plot-inches plot) 25.4d0 1.0d0)) (layout (eq :layout (plot-area plot)))
         (fit (multiple-value-list (%fitted-plot host plot)))
         (across (first fit)) (up (second fit)) (scale (third fit)) (box (fourth fit))
         (x0 (if layout 0 (caar box))) (y0 (if layout 0 (cadar box))) (wide (fifth fit)) (tall (sixth fit))
         (offset (cond ((consp (plot-offset plot)) (mapcar (lambda (number) (* length number)) (plot-offset plot)))
                       (layout '(0 0))
                       (t (list (/ (- across (* scale wide)) 2) (/ (- up (* scale tall)) 2))))))
    (flet ((on-paper (u v)
             ;; from the lower left corner of what can be printed, in mm
             (let ((u (if (plot-upside-down plot) (- across u) u)) (v (if (plot-upside-down plot) (- up v) v)))
               (if turned (list v (- page-y u)) (list u v))))
           (points (place) (list (* +points-per-mm+ (+ side (first place))) (* +points-per-mm+ (+ end (second place))))))
      (let* ((low (on-paper (first offset) (second offset)))
             (high (if layout
                       (on-paper across up)
                       (on-paper (+ (first offset) (* scale wide)) (+ (second offset) (* scale tall)))))
             (shown (%cut-box (list (mapcar #'min low high) (mapcar #'max low high)) (list '(0 0) (list page-x page-y))))
             (pictures (make-array 0 :adjustable t :fill-pointer t))
             (alphas (make-array 0 :adjustable t :fill-pointer t)) (shades (make-array 0 :adjustable t :fill-pointer t))
             (content
               (with-output-to-string (out)
                 (let ((sheet (make-sheet
                               :host host :out out :pictures pictures :alphas alphas :shades shades
                               :transparent (funcall '%transparency-plotted-p host (plot-layout plot))
                               :scale (* scale +points-per-mm+) :dash-scale (* scale +points-per-mm+)
                               :weights (plot-weights plot) :weight-scale (if (plot-scale-weights plot) (plot-ratio-number plot) 1)
                               :styles (and (plot-styles plot) (%plot-table-named (plot-table plot)))
                               :place (lambda (point)
                                        (points (on-paper (+ (first offset) (* scale (- (first point) x0)))
                                                          (+ (second offset) (* scale (- (second point) y0)))))))))
                   (destructuring-bind ((a b) (c d)) shown
                     (when (and (< a c) (< b d))
                       (%write-clip sheet (mapcar #'points (list (list a b) (list c b) (list c d) (list a d))))
                       (%plot-space sheet (layout-block (plot-layout plot)))))))))
        (%write-pdf (plot-file plot) (* +points-per-mm+ width) (* +points-per-mm+ height)
                    ;; what was drawn upright is seen upright
                    (mod (+ (if turned 270 0) (if (plot-upside-down plot) 180 0)) 360)
                    (layout-name (plot-layout plot)) content pictures alphas shades)
        (destructuring-bind ((a b) (c d)) shown (values (max 0 (/ (- c a) unit)) (max 0 (/ (- d b) unit))))))))

(defun plot-ratio-number (plot) (if (realp (plot-ratio plot)) (plot-ratio plot) 1))

;;; --- The command ------------------------------------------------------------------------------------------------------------------------

(defun %plot-file-name (host plot)
  "The file that -PLOT proposes."
  (let* ((drawing (%drawing-current-path (cador-active-drawing host))))
    (namestring (make-pathname :name (format nil "~A-~A" (or (pathname-name drawing) "Drawing1") (layout-name (plot-layout plot)))
                               :type "pdf" :version nil :defaults drawing))))

(defun %number-pair (token separators)
  "The two numbers of TOKEN, on both sides of one of SEPARATORS."
  (let ((at (and (stringp token) (position-if (lambda (character) (find character separators)) token))))
    (when at
      (let ((one (%command-token-number (subseq token 0 at))) (two (%command-token-number (subseq token (1+ at)))))
        (and one two (list (%num one) (%num two)))))))

(defun %cmd-plot (host tokens)
  "-PLOT. The layout that it plots is shown meanwhile, and gets its viewport when it never was."
  (let ((name (%current-layout-name host)))
    (unwind-protect (%take-plot host tokens)
      (unless (string-equal name (%current-layout-name host)) (%make-layout-current host name)))))

(defun %take-plot (host tokens)
  "-PLOT. An answer that a question does not take ends the command on AutoCAD; BricsCAD asks again."
  (let ((plot nil) (page-setup ""))
    (labels ((ask (default reader)
               (loop
                 (let ((token (first tokens)))
                   (when (or (null tokens) (%note-input-end token)) (return-from %take-plot tokens))
                   (pop tokens)
                   (when (equal "" token) (if (eq default :none) (refuse token) (return default)))
                   (unless (equal "" token)
                     (let ((value (funcall reader token)))
                       (cond ((eq value :again))
                             (value (return (if (eq value :no) nil value)))
                             (t (refuse token))))))))
             (refuse (token)
               (%note-refused-input "the answer ~S, for -PLOT" token)
               (unless (%bricscad-p) (return-from %take-plot tokens)))
             (yes-or-no (default)
               (ask default (lambda (token) (cond ((%command-option-p token "y" "yes") t) ((%command-option-p token "n" "no") :no)))))
             (listed (title names) (%say "~A" title) (dolist (name names) (%say "  ~S" name)) :again)
             (question-p (token) (equal "?" token)))
      (let* ((detailed (yes-or-no nil))
             (layouts (%layouts host))
             (layout (ask (%find-layout host (%current-layout-name host))
                          (lambda (token)
                            (if (question-p token) (listed "Layouts:" (mapcar #'layout-name layouts)) (%find-layout host token))))))
        (setf plot (%plot-of-layout host layout))
        (unless detailed (setf page-setup (ask "" (lambda (token) (and (%page-setup host layout token) token)))))
        (unless (string= "" page-setup)
          (setf plot (%plot-of-layout host (%layout (layout-name layout) (%page-setup host layout page-setup) (layout-block layout) 0))
                (plot-layout plot) layout))
        (setf (plot-device plot)
              (ask (if (string= "" (plot-device plot)) :none (plot-device plot))
                   (lambda (token)
                     (if (question-p token)
                         (listed "Available plot devices:" (%pdf-plotters))
                         (find token (%pdf-plotters) :test #'string-equal)))))
        (when detailed (%ask-plot-details host plot #'ask #'yes-or-no #'listed))
        (let* ((file (ask (%plot-file-name host plot) (lambda (token)
                                                              (cond ((not (%file-answer-p token)) nil)
                                                                    ;; the question comes again
                                                                    ((probe-file (uiop:pathname-directory-pathname
                                                                                  (merge-pathnames token (uiop:getcwd))))
                                                                     token)
                                                                    (t :again)))))
               (file (if (pathname-type (pathname file)) file (concatenate 'string file ".pdf")))
               (keep (yes-or-no nil)) (go (yes-or-no t)))
          (setf (plot-file plot) file)
          (when (%input-ended-early-p) (return-from %take-plot tokens))
          (unless (string-equal (layout-name layout) (%current-layout-name host))
            (setf (plot-layout plot) (%make-layout-current host (layout-name layout))))
          (when keep (%keep-plot plot))
          (when go
            (handler-case
                (multiple-value-bind (width height) (%write-plot host plot)
                  (when (%cador-cmdecho-on-p host)
                    (%say "Effective plotting area:  ~A wide by ~A high" (%fixed-text width 2) (%fixed-text height 2))))
              (file-error () (%say "The file ~A can't be written." file)))))))
    tokens))

(defun %page-setup (host layout name)
  "The PLOTSETTINGS NAME of the drawing, for LAYOUT, or NIL."
  (declare (ignorable layout))
  (let* ((dictionary (%named-object-handle host "ACAD_PLOTSETTINGS"))
         (handle (and dictionary (stringp name) (cdr (assoc name (%dictionary-entries host dictionary) :test #'string-equal)))))
    (and handle (safe-find-entity (cador-active-drawing host) handle))))

(defun %ask-plot-details (host plot ask yes-or-no listed)
  (let ((model (string-equal "Model" (layout-name (plot-layout plot)))))
    (flet ((ask (default reader) (funcall ask default reader)) (yes-or-no (default) (funcall yes-or-no default)))
      (macrolet ((options (default &rest rows)
                   `(ask ,default (lambda (token) (cond ,@(loop for (value . words) in rows collect `((%command-option-p token ,@words) ,value)))))))
        (let ((turned (%turned-p (plot-paper plot) (plot-landscape plot))))
          (setf (plot-paper plot) (ask (plot-paper plot)
                                       (lambda (token)
                                         (if (equal "?" token)
                                             (funcall listed "Available media sizes:" (mapcar #'paper-name (%all-papers)))
                                             (and (stringp token) (%paper-named token :asked t)))))
                ;; the quarter turn stays, so the orientation proposed depends on the paper
                (plot-landscape plot) (%landscape-p (plot-paper plot) turned)))
        (setf (plot-inches plot) (eq :inches (options (if (plot-inches plot) :inches :mm) (:inches "i" "inches") (:mm "m" "millimeters")))
              (plot-landscape plot) (eq :landscape (options (if (plot-landscape plot) :landscape :portrait)
                                                            (:portrait "p" "portrait") (:landscape "l" "landscape")))
              (plot-upside-down plot) (yes-or-no (plot-upside-down plot))
              (plot-area plot) (if model
                                   (options (if (eq :layout (plot-area plot)) :limits (plot-area plot))
                                            (:display "d" "display") (:extents "e" "extents") (:limits "l" "limits") (:view "v" "view")
                                            (:window "w" "window"))
                                   (options (if (eq :limits (plot-area plot)) :layout (plot-area plot))
                                            (:display "d" "display") (:extents "e" "extents") (:layout "l" "layout") (:view "v" "view")
                                            (:window "w" "window"))))
        (when (eq :view (plot-area plot))
          (setf (plot-view plot) (ask (if (string= "" (plot-view plot)) :none (plot-view plot))
                                      (lambda (token) (and (stringp token) (cador-find-table-record host :view token) token)))))
        (when (eq :window (plot-area plot))
          (setf (plot-box plot)
                (loop for corner in (plot-box plot)
                      collect (ask corner (lambda (token) (let ((point (%command-token-point token))) (and point (%xy point))))))))
        (let ((ratio (ask (if (eq :fit (plot-ratio plot)) :fit (plot-terms plot))
                          (lambda (token)
                            (let ((pair (%number-pair token "=:")) (number (%command-token-number token)))
                              (cond ((%command-option-p token "f" "fit") :fit)
                                    ((and pair (plusp (first pair)) (plusp (second pair))) pair)
                                    ((and number (plusp number)) (list (%num number) 1.0d0))))))))
          (setf (plot-ratio plot) (if (eq :fit ratio) :fit (/ (first ratio) (second ratio))))
          (unless (eq :fit ratio) (setf (plot-terms plot) ratio)))
        (setf (plot-offset plot) (ask (plot-offset plot)
                                      (lambda (token)
                                        (if (and (%command-option-p token "c" "center")
                                                 ;; a layout has its place
                                                 (or (not (eq :layout (plot-area plot))) (%bricscad-p)))
                                            :center
                                            (let ((point (nth-value 0 (%token-coordinates token)))) (and point (%xy point))))))
              (plot-styles plot) (yes-or-no (plot-styles plot))
              (plot-table plot) (ask (plot-table plot) (lambda (token)
                                                       (cond ((equal "." token) "")
                                                             ;; AutoCAD takes only those that are there: which that is, is not known here
                                                             ((and (stringp token)
                                                                   (member (pathname-type (pathname token)) '("ctb" "stb") :test #'equalp))
                                                              token))))
              (plot-weights plot) (yes-or-no (plot-weights plot)))
        (if model
            ;; the shade plot changes nothing here
            (options :displayed (:displayed "a" "as displayed") (:wireframe "w" "wireframe") (:hidden "h" "hidden") (:visual "v" "visual styles")
                     (:rendered "r" "rendered"))
            (progn (setf (plot-scale-weights plot) (yes-or-no (plot-scale-weights plot)))
                   (yes-or-no nil)
                   (yes-or-no nil)))))))

(define-cador-command "-PLOT" '%cmd-plot)
;; Bare PLOT opens the Plot dialog in the products; clautolisp is headless, so it
;; runs the -PLOT command-line sequence (which writes a PDF), as VPORTS / QSELECT do.
(define-cador-command "PLOT" '%cmd-plot)

(defun %cmd-exportpdf (host tokens)
  "EXPORTPDF: write the current layout (or the model) to a PDF file. A dialog in
the products; clautolisp is headless, so EXPORTPDF takes the output path on the
command line -- defaulting to <drawing>-<layout>.pdf, as -PLOT proposes -- and
writes it through the same PDF path as -PLOT, with that layout's stored (or
default ANSI A, fit-to-paper) settings. The effective plotting area is echoed
under CMDECHO."
  (let* ((layout (%find-layout host (%current-layout-name host)))
         (plot (%plot-of-layout host layout))
         (default (%plot-file-name host plot))
         (token (first tokens))
         (file (cond ((or (null token) (%note-input-end token)) default)
                     ((equal "" token) (pop tokens) default)
                     ((%file-answer-p token) (pop tokens) token)
                     (t default))))
    (setf file (if (pathname-type (pathname file)) file (concatenate 'string file ".pdf")))
    (setf (plot-file plot) file)
    (handler-case
        (multiple-value-bind (width height) (%write-plot host plot)
          (when (%cador-cmdecho-on-p host)
            (%say "Effective plotting area:  ~A wide by ~A high"
                  (%fixed-text width 2) (%fixed-text height 2))))
      (file-error () (%say "The file ~A can't be written." file))))
  tokens)

(define-cador-command "EXPORTPDF" '%cmd-exportpdf)
