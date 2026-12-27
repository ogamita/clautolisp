;;;; layout-viewports.lisp -- the viewports of the paper layouts: the two that a layout gets when it is first
;;;; current, the one that is current, MVIEW, MSPACE, PSPACE, CHSPACE and their ActiveX side
;;;; (deferred-layout-leftovers).
;;;; Measured in AutoCAD 2022, BricsCAD V25.2 and V27: probes/sunset/probe-layout-viewports.lsp and -2.lsp.
;;;;
;;;; A viewport is a VIEWPORT: 10 is its centre on the sheet, 40 and 41 its width and height, 12 and 45 the centre
;;;; and the height of what it shows, 69 its number and 68 its place among those that are on: 1 for the current
;;;; one, 0 for one that is off. Number 1 is the sheet itself. So the drawing holds what is current.

(in-package #:clautolisp.cador)

;;; --- Which there are ---------------------------------------------------------------------------

(defun %all-viewports (host)
  "Every VIEWPORT made in the drawing. The scan goes on from where the last one ended."
  (let* ((order (cador-creation-order host))
         (cache (cador-live-collection-ids host))
         (known (gethash :viewport-handles cache))
         (new (loop for rest on order
                    until (and known (eq rest (car known)))
                    for entity = (gethash (car rest) (cador-entities host))
                    when (and entity (equalp "VIEWPORT" (%data-type-string (entity-handle-data entity))))
                      collect (car rest) into handles
                    finally (return (if (and rest known) (append handles (cdr known)) handles)))))
    (setf (gethash :viewport-handles cache) (cons order new))
    (loop for handle in new
          for entity = (gethash handle (cador-entities host))
          when entity collect entity)))

(defun %sheet-viewports (host &optional (block "*Paper_Space"))
  "The viewports of the paper layout of BLOCK, the oldest first."
  (reverse (remove-if-not (lambda (entity)
                            (and (not (entity-handle-deleted-p entity))
                                 (equalp block (entity-handle-block entity))))
                          (%all-viewports host))))

(defun %viewport-number (entity) (or (%entity-group-value entity 69) 0))
(defun %viewport-place (entity) (or (%entity-group-value entity 68) 0))
(defun %sheet-p (entity) (eql 1 (%viewport-number entity)))

(defun %sheet-viewport-p (entity)
  "Whether ENTITY is the viewport of a sheet, which no selection of a command takes."
  (and (%paper-block-name-p (entity-handle-block entity))
       (equalp "VIEWPORT" (%data-type-string (entity-handle-data entity)))
       (%sheet-p entity)))

(defun %shown-viewports (host)
  "The viewports of the current paper layout that are on, the current one first."
  (sort (remove-if-not (lambda (entity) (plusp (%viewport-place entity))) (%sheet-viewports host))
        #'< :key #'%viewport-place))

(defun %paper-viewport-id (host)
  "CVPORT in a paper layout."
  (let ((current (first (%shown-viewports host))))
    (if current (%viewport-number current) 1)))

(defun %in-model-space-p (host)
  "Whether what is drawn goes to the model: its tab is current, or a viewport of the sheet is."
  (or (eql 1 (cador-tilemode host)) (/= 1 (%paper-viewport-id host))))

(defun %place-viewports (viewports)
  "Give VIEWPORTS their places, the current one first."
  (loop for entity in viewports for place from 1
        do (unless (eql place (%viewport-place entity)) (%entity-set-group entity 68 place))))

(defun %make-viewport-current (host entity)
  (unless (%sheet-p entity) (setf (doc-session-last-viewport (cador-document-session host)) entity))
  (%place-viewports (cons entity (remove entity (%shown-viewports host)))))

(defun %go-to-sheet (host)
  (let ((sheet (find-if #'%sheet-p (%sheet-viewports host))))
    (when sheet (%make-viewport-current host sheet))))

(defun %last-viewport (host)
  "The viewport of the sheet that is current, or was the last to be or to be made; NIL when none is on."
  (let ((shown (%shown-viewports host)))
    (cond ((and shown (not (%sheet-p (first shown)))) (first shown))
          ((and (%bricscad-p) (find (doc-session-last-viewport (cador-document-session host)) shown)))
          (t (find-if-not #'%sheet-p shown)))))

(defun %go-to-model (host)
  "Make current the viewport of the sheet that was the last to be; NIL when none is on."
  (let ((entity (%last-viewport host)))
    (when entity (%make-viewport-current host entity) entity)))

(defun %viewport-corners (entity)
  "The lower left and the upper right corner of a viewport on its sheet."
  (let ((centre (%3d (%entity-group-value entity 10)))
        (w (/ (%num (%entity-group-value entity 40)) 2)) (h (/ (%num (%entity-group-value entity 41)) 2)))
    (list (list (- (first centre) w) (- (second centre) h))
          (list (+ (first centre) w) (+ (second centre) h)))))

(defun %paper-viewports (host)
  "What (vports) returns in a paper layout."
  (loop for entity in (%shown-viewports host)
        collect (cons (%viewport-number entity)
                      ;; AutoCAD gives the window of the sheet, at first
                      (if (and (%sheet-p entity) (not (%bricscad-p)))
                          (rest (%paper-sheet-viewport))
                          (%viewport-corners entity)))))

;;; --- The sheet ------------------------------------------------------------------------------------

(defun %metric-drawing-p (host) (eql 1 (%sysvar-value host "MEASUREMENT" 0)))

(defun %page (host layout)
  "The width and the height of the sheet of LAYOUT and its margins, left, bottom, right and top, in its units.
Without a page, that which the products give it: A4 or Letter, lying."
  (let* ((entity (layout-entity layout)) (data (and entity (entity-handle-data entity)))
         (settings (ldiff data (and entity (%layout-groups entity)))))
    (flet ((size (code) (%num (%group settings code 0.0d0))))
      (if (and (plusp (size 44)) (plusp (size 45)))
          (let ((unit (if (eql 0 (%group settings 72 0)) 25.4d0 1.0d0))
                (page (if (oddp (%group settings 73 0)) '(45 44 41 40 43 42) '(44 45 40 41 42 43))))
            (mapcar (lambda (code) (/ (size code) unit)) page))
          (if (%metric-drawing-p host)
              (list 297.0d0 210.0d0 20.0d0 7.5d0 20.0d0 7.5d0)
              (list 11.0d0 8.5d0 0.75d0 0.25d0 0.75d0 0.25d0))))))

(defparameter *sheet-margin* 1.058d0
  "The height of what the viewport of the sheet shows, for that of the sheet.")

(defparameter *window-aspect* (/ 15.8893d0 9)
  "The width of the window AutoCAD's sheet is in, for its height: that of its (vports).")

(defparameter *window-pixels* 817 "The height of that window.")

;;; --- Making them ------------------------------------------------------------------------------------

(defun %model-box (host)
  "The low and the high corner (X Y Z) of what is in the model, or those (X Y) of its limits when nothing is."
  (let ((boxes (with-block-boxes ()
                 (loop for entity in (%selectable-entities host)
                       for box = (and (not (%ss-paper-space-entity-p entity))
                                      (ignore-errors (%entity-bounding-box host entity)))
                       when box collect box))))
    (flet ((corner (least part i) (%num (reduce least boxes :key (lambda (box) (nth i (funcall part box))))))
           (limit (name) (mapcar #'%num (subseq (sysvar-cell-value (cador-sysvar host name)) 0 2))))
      (let ((low (and boxes (list (corner #'min #'first 0) (corner #'min #'first 1) (corner #'min #'first 2))))
            (high (and boxes (list (corner #'max #'second 0) (corner #'max #'second 1) (corner #'max #'second 2)))))
        (if (and boxes (not (and (eql (first low) (first high)) (eql (second low) (second high)))))
            (values low high)
            (values (limit "LIMMIN") (limit "LIMMAX")))))))

(defun %pixels (host length)
  "How many pixels of AutoCAD's window LENGTH on the sheet has."
  (* (%num length) (/ *window-pixels* *sheet-margin* (second (%page host (%last-paper-layout host))))))

(defun %too-small-to-show-p (host length) (< (%pixels host length) 10))

(defun %viewport-margin (host width)
  "What AutoCAD leaves around the extents in a viewport of that WIDTH: 6 pixels of its window."
  (let ((pixels (max 16 (%pixels host width))))
    (/ pixels (- pixels 6))))

(defun %fitted-view (host width height &optional look)
  "The centre on the screen and the height of the view of a viewport WIDTH by HEIGHT that shows the whole model: with 2 %
more on BricsCAD, with 6 pixels of its window on AutoCAD. Then its LOOK, (TARGET DIRECTION TWIST), or that of the model."
  (multiple-value-bind (low high) (%model-box host)
    (destructuring-bind (target direction twist)
        (or look
            (funcall '%look-of-new-viewport host
                     (list (/ (+ (first low) (first high)) 2) (/ (+ (second low) (second high)) 2) 0.0d0)))
      (let* ((places (loop for x in (list (first low) (first high))
                           append (loop for y in (list (second low) (second high))
                                        append (loop for z in (remove-duplicates (list (%num (or (third low) 0)) (%num (or (third high) 0))))
                                                     collect (funcall '%on-screen (list x y z) target direction twist)))))
             (left (reduce #'min places :key #'first)) (right (reduce #'max places :key #'first))
             (bottom (reduce #'min places :key #'second)) (top (reduce #'max places :key #'second))
             (margin (if (%bricscad-p) (constantly 1.02d0) (lambda (size) (%viewport-margin host size)))))
        (values (list (/ (+ left right) 2) (/ (+ bottom top) 2) 0.0d0)
                (max (* (- top bottom) (funcall margin height)) (* (- right left) (funcall margin width) (/ height width)))
                (list target direction twist))))))

(defun %viewport-data (layer centre width height number place view-centre view-height kind &optional look)
  "The groups of a viewport. KIND is :SHEET for that of a sheet, :MADE for one that ActiveX made, :VIEW for another.
LOOK is its (TARGET DIRECTION TWIST), if it is no plan view from the origin."
  (let ((bricscad (%bricscad-p)) (zero (list 0.0d0 0.0d0 0.0d0)) (look (or look '((0 0 0) (0 0 1) 0))))
    (append
     (list (cons 0 "VIEWPORT") (cons 100 "AcDbEntity") (cons 8 layer) (cons 100 "AcDbViewport")
           (cons 10 (%3d centre)) (cons 40 (%num width)) (cons 41 (%num height)) (cons 68 place) (cons 69 number)
           (cons 12 (%3d view-centre)) (cons 13 zero) (list 14 10.0d0 10.0d0 0.0d0) (list 15 10.0d0 10.0d0 0.0d0)
           (cons 16 (%3d (second look))) (cons 17 (%3d (first look))) (cons 42 50.0d0) (cons 43 0.0d0) (cons 44 0.0d0)
           (cons 45 (%num view-height)) (cons 50 0.0d0) (cons 51 (%num (third look))) (cons 72 (if bricscad 100 1000))
           (cons 90 (cond ((eq kind :view) (if bricscad 819296 819808)) (bricscad 557152) (t 819232)))
           (cons 1 "") (cons 281 0) (cons 71 1) (cons 74 (if (and (eq kind :made) (not bricscad)) 1 0))
           (cons 110 (copy-list zero)) (list 111 1.0d0 0.0d0 0.0d0) (list 112 0.0d0 1.0d0 0.0d0) (cons 79 0)
           (cons 146 0.0d0) (cons 170 0) (cons 61 5) (cons 292 (if bricscad 0 1)) (cons 282 1) (cons 141 0.0d0)
           (cons 142 0.0d0) (cons 63 (if (and bricscad (not (eq kind :view))) 256 250)))
     (unless bricscad (list (cons 421 3355443))))))

(defun %number-viewports (host)
  "Number the viewports of the current paper layout, when none has a number: the first is that of the sheet."
  (let ((viewports (%sheet-viewports host)))
    (when (and viewports (every (lambda (entity) (zerop (%viewport-number entity))) viewports))
      (loop for entity in viewports for number from 1
            do (%entity-set-group entity 69 number))
      (%place-viewports (remove-if (lambda (entity) (logtest #x20000 (or (%entity-group-value entity 90) 0)))
                                   viewports)))))

(defun %first-settings (host settings filled)
  "SETTINGS, the groups of a layout, as the products write them when it is shown for the first time; FILLED: there is something in
it. Measured by probes/sunset/probe-layout-first-shown.lsp, and in the core console of AutoCAD (plot-command-5.scr)."
  (loop for (code value) in (cond ((null settings) '())
                                  ((and (%bricscad-p) (%metric-drawing-p host) (zerop (%num (%group settings 44 0.0d0))))
                                   ;; A4, lying
                                   '((4 "ISO_A4_(210.00_x_297.00_MM)") (40 7.5d0) (41 20.0d0) (42 7.5d0) (43 20.0d0) (44 210.0d0)
                                     (45 297.0d0) (73 1)))
                                  ;; the extents, which fit
                                  ((and filled (not (%bricscad-p)) (%group settings 74)) '((74 1) (75 0))))
        do (setf settings (%put-group settings code value)))
  settings)

(defun %put-first-settings (host layout filled)
  (let* ((entity (layout-entity layout)) (rest (and entity (%layout-groups entity))))
    (when entity
      (setf (entity-handle-data entity) (append (%first-settings host (ldiff (entity-handle-data entity) rest) filled) rest)))))

(defun %show-layout (host)
  "The paper layout that gets current for the first time gets two viewports: that of the sheet, and one that shows
the model on 80 % of what can be printed. AutoCAD makes only the first when something is in the layout."
  (%number-viewports host)
  (let ((layout (%layout-of-block host "*Paper_Space")) (filled (funcall '%drawn-order host "*Paper_Space")))
    (when (and layout (null (%sheet-viewports host)))
      (when filled
        (%report-layout-divergence "CTAB" (format nil "~A, shown for the first time, with something in it" (layout-name layout))
                                   "it gets no viewport of the model, and its plot shows the extents" "it gets one, like an empty one"))
      (%put-first-settings host layout filled)
      (destructuring-bind (width height left bottom right top) (%page host layout)
        (let* ((centre (list (- (/ width 2) left) (- (/ height 2) bottom) 0.0d0))
               (shown (* *sheet-margin* height))
               (sheet-width (if (%bricscad-p) (* *sheet-margin* width) (* *window-aspect* shown)))
               (w (* 0.8d0 (- width left right))) (h (* 0.8d0 (- height bottom top)))
               (at (list (/ (- width left right) 2) (/ (- height bottom top) 2) 0.0d0)))
          (flet ((add (data) (clautolisp.drawing:add-entity (cador-active-drawing host) data :block "*Paper_Space")))
            (multiple-value-bind (view-centre view-height look) (%fitted-view host w h)
              (let ((sheet (add (%viewport-data "0" centre sheet-width shown 1 1 centre shown :sheet)))
                    (entity (layout-entity layout)))
                (when (or (%bricscad-p) (not filled))
                  (add (%new-viewport-layers host (funcall '%with-model-ucs host (%viewport-data "0" at w h 2 2 view-centre view-height :view look)))))
                (when entity
                  (flet ((put (code x y) (%put-layout-group entity code (list (%num x) (%num y) 0.0d0))))
                    (put 10 (- left) (- bottom))
                    (put 11 (- width left) (- height bottom))
                    (put 14 (- (first at) (/ w 2)) (- (second at) (/ h 2)))
                    (put 15 (+ (first at) (/ w 2)) (+ (second at) (/ h 2))))
                  (setf (entity-handle-data entity)
                        (append (remove-if (lambda (pair) (and (consp pair) (eql 331 (car pair))))
                                           (entity-handle-data entity))
                                (list (cons 331 (entity-handle-id sheet))))))))))))))

(defun %next-viewport-number (host entity)
  "The number of the viewport ENTITY, which has none: those of the erased ones are not used again."
  (let ((others (remove-if-not (lambda (other)
                                 (and (not (eq other entity)) (equalp "*Paper_Space" (entity-handle-block other))))
                               (%all-viewports host))))
    (1+ (reduce #'max others :key #'%viewport-number :initial-value (max 1 (length others))))))

(defun %place-new-viewport (host entity)
  "Give the new viewport ENTITY, which is on, its number and its place: the next to the current one on AutoCAD, the
last one on BricsCAD."
  (let ((others (remove entity (%shown-viewports host))))
    (%entity-set-group entity 69 (let ((number (%viewport-number entity)))
                                   (if (plusp number) number (%next-viewport-number host entity))))
    (%place-viewports (if (%bricscad-p)
                          (append others (list entity))
                          (append (list (or (first others) entity)) (and others (list entity)) (rest others))))
    entity))

(defun %number-copied-viewport (host entity)
  "Give ENTITY, a copy in the same layout, a number of its own. It has no boundary."
  (funcall '%clip-copies host (list (cons entity entity)))
  (let ((on (plusp (%viewport-place entity))))
    (%entity-set-group entity 68 0)
    (%entity-set-group entity 69 0)
    (if on
        (%place-new-viewport host entity)
        (%entity-set-group entity 69 (if (%bricscad-p) -1 (%next-viewport-number host entity))))))

(defun %turn-viewport (host entity on)
  "Show what is in the viewport ENTITY, or not. One that is off has no number on BricsCAD."
  (let ((flags (or (%entity-group-value entity 90) 0)))
    (unless (or (%sheet-p entity) (eq (and on t) (plusp (%viewport-place entity))))
      (%entity-set-group entity 90 (if on (logandc2 flags #x20000) (logior flags #x20000)))
      (cond (on (%place-new-viewport host entity))
            (t (when (eql 1 (%viewport-place entity)) (%go-to-sheet host))
               (%entity-set-group entity 68 0)
               (when (%bricscad-p) (%entity-set-group entity 69 -1))
               (%place-viewports (%shown-viewports host))))
      (%note-entity-modified entity))))

(defun %add-sheet-viewport (host centre width height view-centre view-height look)
  "A new viewport on the current sheet, on the current layer."
  (let ((entity (%host-add-entity host (%new-viewport-layers
                                        host (funcall '%with-model-ucs host
                                                      (%viewport-data (%current-layer-name host) centre width height 0 0
                                                                      view-centre view-height :view look)))
                                  'command "*Paper_Space")))
    (when entity
      (setf (doc-session-last-viewport (cador-document-session host)) entity)
      (%place-new-viewport host entity))))

;;; --- The commands --------------------------------------------------------------------------------------

(defun %cmd-mspace (host tokens)
  "MSPACE: what is drawn goes to the model, through the viewport that was the last to be current."
  (when (eql 0 (cador-tilemode host)) (%go-to-model host))
  tokens)

(defun %cmd-pspace (host tokens)
  "PSPACE: back to the sheet."
  (when (eql 0 (cador-tilemode host)) (%go-to-sheet host))
  tokens)

(defun %printable-corners (host)
  (destructuring-bind (width height left bottom right top) (%page host (%last-paper-layout host))
    (values (list 0.0d0 0.0d0 0.0d0) (list (- width left right) (- height bottom top) 0.0d0))))

(defvar *last-restored-viewports* nil "The name MVIEW Restore had last, which RETURN gives again.")

(defun %cmd-mview (host tokens)
  "MVIEW: two corners, or Fit; 2, 3 or 4, how they lie, and two corners or Fit; ON, OFF, Lock and Shadeplot of the
viewports that are selected; Object and Polygonal (viewport-clip.lisp); on AutoCAD, Restore of tiled viewports
that have a name."
  (when (eql 1 (cador-tilemode host))
    (%note-refused-input "MVIEW in the model")
    (return-from %cmd-mview '()))
  (%go-to-sheet host)
  (let ((option (pop tokens)))
    (labels ((selected ()
               (multiple-value-bind (entities rest) (%command-selection host tokens)
                 (setf tokens rest)
                 (remove-if-not (lambda (entity) (equalp "VIEWPORT" (%data-type-string (entity-handle-data entity))))
                                entities)))
             (corners (first-token)
               ;; the corners of the place of the new viewports
               (if (or (equal first-token "") (%command-option-p first-token "f" "fit"))
                   (multiple-value-bind (a b) (%printable-corners host) (list a b))
                   (let ((a (%command-token-point first-token)) (b (%command-token-point (first tokens))))
                     (when (and a b) (pop tokens) (list a b)))))
             (add (corners piece fitted)
               (destructuring-bind ((ax ay &rest az) (bx by &rest bz)) corners
                 (declare (ignore az bz))
                 (destructuring-bind (x0 y0 x1 y1) piece
                   (let* ((left (min ax bx)) (bottom (min ay by)) (width (abs (- bx ax))) (height (abs (- by ay)))
                          (w (* width (- x1 x0))) (h (* height (- y1 y0)))
                          (last (and (not fitted) (not (%bricscad-p)) (%too-small-to-show-p host (min w h))
                                     (find-if-not #'%sheet-p (%shown-viewports host)))))
                     (when (and (plusp w) (plusp h))
                       (multiple-value-bind (centre view look)
                           ;; two corners alone: one that is too small to be shown has the view of the last one, but its twist
                           (if last
                               (values (%entity-group-value last 12) (%entity-group-value last 45)
                                       (append (butlast (multiple-value-list (funcall '%viewport-look last))) '(0)))
                               (%fitted-view host w h))
                         (%add-sheet-viewport host (list (+ left (* width (/ (+ x0 x1) 2)))
                                                         (+ bottom (* height (/ (+ y0 y1) 2))) 0.0d0)
                                              w h centre view look)))))))
             (several (count)
               (let* ((turn (and (< count 4) (not (%command-token-point (first tokens)))
                                 (not (%command-option-p (first tokens) "f" "fit"))
                                 (pop tokens)))
                      (pieces (if (= count 4) :4 (%vports-orientation-option count turn)))
                      (corners (and pieces tokens (corners (pop tokens)))))
                 (when corners
                   (dolist (piece (cddr (find-if (lambda (row) (and (eq :bricscad (first row)) (eq pieces (second row))))
                                                 *viewport-pieces*)))
                     (add corners piece t)))))
             (restore ()
               ;; the pieces of the viewports that -VPORTS saved
               (loop
                 (let* ((name (pop tokens))
                        (name (if (equal name "") *last-restored-viewports* (and (%text-token name) name)))
                        (saved (and name (gethash name (%cador-viewport-configurations host)))))
                   (cond ((or saved (null name) (string-equal name "*Active"))
                          (when saved (setf *last-restored-viewports* name))
                          (let ((corners (and tokens (corners (pop tokens)))))
                            (when (and corners saved) (dolist (piece saved) (add corners (rest piece) t))))
                          (return))
                         (t (%note-refused-input "~A, no viewports of that name" name))))))
             (shade ()
               (loop until (or (null tokens) (%note-input-end (first tokens)))
                     do (let* ((word (pop tokens))
                               (kind (cond ((or (equal word "") (%command-option-p word "a" "as")) 0)
                                           ((%command-option-p word "w" "wireframe") 1)
                                           ((%command-option-p word "h" "hidden") 2))))
                          (cond (kind (dolist (entity (selected)) (put-shade entity kind)) (return))
                                (t (%note-refused-input "~A, for Shadeplot of MVIEW" word))))))
             (only-autocad (name)
               (%report-layout-divergence "COMMAND" (format nil "the option ~A of MVIEW" name) "there" "refused")
               (not (%command-bricscad-p)))
             (put-shade (entity kind)
               (let ((flags (or (%entity-group-value entity 90) 0)))
                 (%entity-set-group entity 170 kind)
                 (%entity-set-group entity 90 (if (= kind 2) (logior flags #x800) (logandc2 flags #x800))))))
      (cond ((or (null option) (%note-input-end option)) nil)
            ((%command-option-p option "on") (dolist (entity (selected)) (%turn-viewport host entity t)))
            ((%command-option-p option "off") (dolist (entity (selected)) (%turn-viewport host entity nil)))
            ((%command-option-p option "l" "lock")
             (let ((on (%command-option-p (pop tokens) "on")))
               (dolist (entity (selected))
                 (let ((flags (or (%entity-group-value entity 90) 0)))
                   (%entity-set-group entity 90 (if on (logior flags #x4000) (logandc2 flags #x4000)))))))
            ((%command-option-p option "2") (several 2))
            ((%command-option-p option "3") (several 3))
            ((%command-option-p option "4") (several 4))
            ((%command-option-p option "o" "object") (setf tokens (funcall '%mview-object host tokens)))
            ((%command-option-p option "p" "polygonal") (setf tokens (funcall '%mview-polygonal host tokens)))
            ((and (%command-option-p option "r" "restore") (only-autocad "Restore")) (restore))
            ((and (%command-option-p option "la" "layer") (only-autocad "LAyer"))
             ;; no layer has properties of its own in a viewport here: nothing to take away
             (when (or (equal (first tokens) "") (%command-option-p (first tokens) "y" "yes" "n" "no")) (pop tokens))
             (selected))
            ((and (%command-option-p option "s" "shadeplot") (only-autocad "Shadeplot")) (shade))
            ((and (%command-option-p option "h" "hideplot") (only-autocad "Hideplot"))
             (let ((on (%command-option-p (pop tokens) "on"))) (dolist (entity (selected)) (put-shade entity (if on 2 1)))))
            (t (let ((corners (corners option)))
                 (cond (corners (add corners '(0 0 1 1) (not (%command-token-point option))))
                       ((%command-token-point option) nil)
                       ;; a word that is no option: the products ask again
                       (t (%note-refused-input "~A, for MVIEW" option)
                          (when tokens
                            (setf tokens (if (and (%command-bricscad-p) (equal "" (first tokens)))
                                             (rest tokens)
                                             (%cmd-mview host tokens)))))))))
      tokens)))

(defun %through-viewport (entity to-model)
  "The motion from the sheet to the model TO-MODEL through the viewport ENTITY, or the one back: what is moved looks the same,
also when the view is turned (probe-sheet-commands.lsp)."
  (multiple-value-bind (target direction twist) (funcall '%viewport-look entity)
    (let* ((rows (append (funcall '%screen-axes direction twist) (list (%vunit direction))))
           (scale (/ (%num (%entity-group-value entity 41)) (%num (%entity-group-value entity 45))))
           ;; where the target is on the sheet
           (place (%v- (%3d (%entity-group-value entity 10)) (%v* scale (%3d (%entity-group-value entity 12))))))
      (if to-model
          (make-motion :linear (mapcar (lambda (row) (%v* (/ scale) row)) (apply #'mapcar #'list rows))
                       :base place :target target :scale (/ scale))
          (make-motion :linear (mapcar (lambda (row) (%v* scale row)) rows) :base target :target place :scale scale)))))

(defun %cmd-chspace (host tokens)
  "CHSPACE: what is selected goes from the sheet to the model through the viewport that was the last to be
current, or back, and looks the same on the sheet."
  (multiple-value-bind (entities tokens) (%command-selection host tokens)
    (let* ((to-model (not (%in-model-space-p host)))
           (viewport (and (eql 0 (cador-tilemode host))
                          (if (and to-model (%command-bricscad-p))
                              ;; the first of the sheet, whichever was current before
                              (first (sort (remove-if #'%sheet-p (%shown-viewports host)) #'< :key #'%viewport-number))
                              (%last-viewport host))))
           (entities (remove-if-not (lambda (entity)
                                      (and (%in-active-space-p host entity)
                                           (not (equalp "VIEWPORT" (%data-type-string (entity-handle-data entity))))))
                                    entities)))
      (when (and viewport entities)
        (%report-layout-divergence "COMMAND" "what CHSPACE moves" "the entity stays the same"
                                   "it is erased and there is a new one")
        (let ((motion (%through-viewport viewport to-model)) (block (if to-model nil "*Paper_Space")))
          (dolist (entity entities)
            (if (%command-bricscad-p)
                (let ((new (%clone-entity-with-run host entity :block block)))
                  (%move-entity host new motion)
                  (%erase-entity-and-run host entity))
                (progn
                  (dolist (one (cons entity (mapcar (lambda (handle) (cador-find-entity-by-handle host handle))
                                                    (%entity-subentity-handles host entity))))
                    (when one (setf (entity-handle-block one) block)))
                  (%move-entity host entity motion)))))
        ;; where they went to is current now; BricsCAD stays in the model
        (cond (to-model (%make-viewport-current host viewport))
              ((not (%command-bricscad-p)) (%go-to-sheet host)))))
    tokens))

(define-cador-command "MVIEW" '%cmd-mview)
(define-cador-command "MSPACE" '%cmd-mspace)
(define-cador-command "PSPACE" '%cmd-pspace)
(define-cador-command "CHSPACE" '%cmd-chspace)

;;; --- System variables ------------------------------------------------------------------------------------

(defun %set-paper-viewport (host id name value)
  "(setvar \"CVPORT\" ID) in a paper layout."
  (let ((entity (find id (%shown-viewports host) :key #'%viewport-number)))
    (unless entity (%setvar-refuse 0 name value))
    (when (and (/= 1 id) (not (%in-model-space-p host)))
      (%report-layout-divergence "SETVAR" "CVPORT of a viewport while the sheet is current" "an error"
                                 "the viewport is current")
      (unless (%bricscad-p) (%setvar-refuse 0 name value)))
    (%make-viewport-current host entity)))

(defun %paper-sysvar (host name)
  "The value of the system variable NAME that a paper layout has for itself, or NIL when it is the drawing's."
  (when (eql 0 (cador-tilemode host))
    (let ((current (first (%shown-viewports host))) (layout (%layout-of-block host "*Paper_Space")))
      (flet ((limit (code)
               (and (or (null current) (%sheet-p current)) layout (layout-entity layout)
                    (let ((value (cdr (assoc code (rest (%layout-groups (layout-entity layout)))))))
                      (and value (list (%num (first value)) (%num (second value))))))))
        (cond ((string-equal name "LIMMIN") (limit 10))
              ((string-equal name "LIMMAX") (limit 11))
              ((null current) nil)
              ((string-equal name "VIEWCTR") (funcall '%viewport-centre current))
              ((string-equal name "VIEWSIZE") (%entity-group-value current 45))
              (t (funcall '%viewport-variable current name)))))))

(defun %put-paper-limit (host name value)
  "Set LIMMIN or LIMMAX of the sheet that is current; NIL when the model is."
  (when (and (%paper-sysvar host name) (member name '("LIMMIN" "LIMMAX") :test #'string-equal))
    (%put-layout-group (layout-entity (%layout-of-block host "*Paper_Space"))
                       (if (string-equal name "LIMMIN") 10 11)
                       (list (%num (first value)) (%num (second value)) 0.0d0))
    t))

(defun %store-paper-view (host centre height)
  "Show HEIGHT around CENTRE in the current viewport of a paper layout; NIL when the model's tab is current."
  (let ((current (and (eql 0 (cador-tilemode host)) (first (%shown-viewports host)))))
    (when current
      (multiple-value-bind (target direction twist) (funcall '%viewport-look current)
        (%entity-set-group current 12 (append (funcall '%on-screen centre target direction twist) (list 0.0d0))))
      (%entity-set-group current 45 (%num height))
      t)))

;;; --- ActiveX -----------------------------------------------------------------------------------------------

(defun %put-model-space (host value)
  "Document.MSpace: true for the last viewport, false for the sheet."
  (cond ((eql 1 (cador-tilemode host))
         (unless (%bricscad-p)
           (%automation-error "Automation Error. Invalid mode: MSpace needs a paper layout.")))
        ((or (eq value t) (%com-true-p value)) (%go-to-model host))
        (t (%go-to-sheet host))))

(defun %active-paper-viewport (host)
  "Document.ActivePViewport."
  (let* ((shown (%shown-viewports host)) (entity (or (find-if-not #'%sheet-p shown) (first shown))))
    (unless entity (%automation-error "Automation Error. ActivePViewport: no viewport."))
    (host-vlax-ename->vla-object host (handle->ename host (entity-handle-id entity)))))

(defun %put-active-paper-viewport (host entity)
  (%report-layout-divergence "VLAX-PUT-PROPERTY" "ActivePViewport while the sheet is current" "an error"
                             "the viewport is current")
  (if (or (null entity) (not (member entity (%shown-viewports host)))
          (and (not (%bricscad-p)) (not (%in-model-space-p host))))
      (%automation-error "Automation Error. The viewport cannot be the active one.")
      (%make-viewport-current host entity)))

(defun %add-paper-viewport (host owner centre width height)
  "PaperSpace.AddPViewport: off on AutoCAD, with the view of the sheet."
  (unless (%paper-block-name-p owner) (%invalid-argument "AddPViewport" "block"))
  (%report-layout-divergence "VLAX-INVOKE-METHOD" "AddPViewport" "the viewport is off until Display"
                             "the viewport is on")
  (let* ((width (%num width)) (height (%num height)) (centre (%point-argument centre "AddPViewport"))
         (sheet (find-if #'%sheet-p (%sheet-viewports host owner))) (bricscad (%bricscad-p)))
    (unless (and (plusp width) (plusp height)) (%invalid-argument "AddPViewport" "size"))
    (let* ((number (1+ (reduce #'max (%sheet-viewports host owner) :key #'%viewport-number :initial-value 1)))
           (data (%viewport-data (%current-layer-name host) centre width height number
                                 (if bricscad (1+ (length (%shown-viewports host))) 0)
                                 (if (and sheet (not bricscad)) (%entity-group-value sheet 12) (list 0.0d0 0.0d0 0.0d0))
                                 (if (and sheet (not bricscad)) (%entity-group-value sheet 45) height)
                                 :made)))
      ;; one of BricsCAD has a visual style from the start
      (let ((style (and bricscad (cdr (assoc "2dWireframe" (funcall '%styles-of-view host) :test #'string-equal)))))
        (when style (setf data (funcall '%put-group-after data 348 style 61))))
      (%new-viewport-layers host data))))

(define-entity-property "Center" (:viewport)
  :get (%point-variant (%group data 10)) :put (%put-group data 10 (%point-value value name)))
(define-entity-property "Width" (:viewport)
  :get (%num (%group data 40)) :put (%put-group data 40 (%real-value value name :above 0)))
(define-entity-property "Height" (:viewport)
  :get (%num (%group data 41)) :put (%put-group data 41 (%real-value value name :above 0)))
(define-entity-property "Direction" (:viewport)
  :get (%point-variant (%group data 16)) :put (%put-group data 16 (%point-value value name)))
(define-entity-property "Target" (:viewport)
  :get (%point-variant (%group data 17)) :put (%put-group data 17 (%point-value value name)))
(define-entity-property "TwistAngle" (:viewport)
  :get (%num (%group data 51 0.0d0)) :put (%put-group data 51 (%real-value value name)))
(define-entity-property "LensLength" (:viewport)
  :get (%num (%group data 42 50.0d0)) :put (%put-group data 42 (%real-value value name :above 0)))
(define-entity-property "SnapRotationAngle" (:viewport)
  :get (%num (%group data 50 0.0d0)) :put (%put-group data 50 (%real-value value name)))
(define-entity-property "SnapBasePoint" (:viewport)
  :get (%wrap-com-point (subseq (%3d (%group data 13)) 0 2))
  :put (let ((point (%unwrap-com-point value name)))
         (unless (= 2 (length point))
           (%report-member "SnapBasePoint of three numbers" "an error" "the first two are taken")
           (unless (%bricscad-p) (%refuse-value name value)))
         (%put-group data 13 (append (%doubles (subseq point 0 2)) (list 0.0d0)))))
(define-entity-property "StyleSheet" (:viewport)
  :get (progn (funcall '%only-on-bricscad name) (%al-string (or (%com-string (%group data 1)) "")))
  :put (progn (funcall '%only-on-bricscad name) (%put-group data 1 (%string-value value name))))
(define-entity-property "ArcSmoothness" (:viewport)
  :get (%group data 72 100) :put (%put-group data 72 (%integer-value value name 1 20000)))
(define-entity-property "ShadePlot" (:viewport)
  :get (%group data 170 0) :put (%put-group data 170 (%integer-value value name 0 3)))
(define-entity-property "UCSPerViewport" (:viewport)
  :get (%vlax-boolean (eql 1 (%group data 71 1))) :put (%put-group data 71 (if (%com-true-p value) 1 0)))
(define-entity-property "Clipped" (:viewport) :get (%vlax-boolean (%flag-value data 90 #x10000)))

(macrolet ((flags (&rest rows)
             `(progn ,@(loop for (name bit) in rows
                             collect `(define-entity-property ,name (:viewport)
                                        :get (%vlax-boolean (%flag-value data 90 ,bit))
                                        :put (%put-flag data 90 ,bit (%com-true-p value)))))))
  (flags ("DisplayLocked" #x4000) ("SnapOn" #x100) ("GridOn" #x200) ("UCSIconOn" #x20) ("UCSIconAtOrigin" #x40)
         ("RemoveHiddenLines" #x800)))

(define-entity-property "ViewportOn" (:viewport)
  :get (%vlax-boolean (/= 0 (%group data 68 0)))
  :put (progn (%turn-viewport host entity (%com-true-p value)) nil))

(define-entity-property "CustomScale" (:viewport)
  :get (/ (%num (%group data 41)) (%num (%group data 45)))
  :put (%put-group data 45 (/ (%num (%group data 41)) (%real-value value name :above 0))))

(defparameter *standard-scales*
  (let ((foot 1/12))
    `((2 . 1) (3 . 1/2) (4 . 1/4) (5 . 1/8) (6 . 1/10) (7 . 1/16) (8 . 1/20) (9 . 1/30) (10 . 1/40) (11 . 1/50)
      (12 . 1/100) (13 . 2) (14 . 4) (15 . 8) (16 . 10) (17 . 100)
      ,@(loop for inches in '(1/128 1/64 1/32 1/16 3/32 1/8 3/16 1/4 3/8 1/2 3/4 1 3/2 3 6 12)
              for number from 18
              collect (cons number (* inches foot)))))
  "AcViewportScale -> the scale; 0 is to fit, 1 is another one.")

(defun %standard-scale (data)
  (let ((scale (/ (%num (%group data 41)) (%num (%group data 45)))))
    (or (car (find-if (lambda (row) (< (abs (- scale (cdr row))) (* 1d-9 scale))) *standard-scales*)) 1)))

(defun %put-standard-scale (host data value name)
  (let* ((number (%integer-value value name 0 33)) (scale (cdr (assoc number *standard-scales*))))
    (cond (scale (%put-group data 45 (%num (/ (%num (%group data 41)) scale))))
          ((eql 0 number)
           (multiple-value-bind (centre height) (%fitted-view host (%group data 40) (%group data 41)
                                                            (list (%3d (%group data 17 '(0 0 0))) (%3d (%group data 16 '(0 0 1)))
                                                                  (%num (%group data 51 0))))
             (%put-groups data 12 centre 45 height)))
          (t nil))))

(define-entity-property "StandardScale" (:viewport)
  :get (%standard-scale data) :put (%put-standard-scale host data value name))
(define-entity-property "StandardScale2" (:viewport)
  :get (%standard-scale data) :put (%put-standard-scale host data value name))

(defun %viewport-display (host entity on)
  "Viewport.Display: turn it on or off."
  (%turn-viewport host entity (or (eq on t) (%com-true-p on)))
  nil)
