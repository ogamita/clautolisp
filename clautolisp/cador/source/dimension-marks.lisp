;;;; dimension-marks.lisp -- what AutoCAD adds to a dimension: the jog in its line (DIMJOGLINE), and the inspection
;;;; data around its text (-DIMINSPECT).
;;;;
;;;; Both are in the extended data of the dimension, and are drawn in its block. Measured on AutoCAD 2022, 2026-12-26:
;;;; probes/sunset/dimension-marks-*.scr.

(in-package #:clautolisp.cador)

;;; --- The jog -------------------------------------------------------------------------------------------------------

(defparameter +jog-application+ "ACAD_DSTYLE_DIMJAG_POSITION")

(defun %numbered-values (pairs)
  "The extended data PAIRS, a number (1070) before each value, as an alist."
  (loop for (number value) on pairs by #'cddr when value collect (cons (cdr number) (cdr value))))

(defun %dimension-jog (data)
  "(values KIND POINT) of the jog of the dimension DATA: :GIVEN or :DEFAULT, NIL when there is none."
  (let* ((values (%numbered-values (%application-xdata data +jog-application+))) (flag (cdr (assoc 387 values))))
    (values (cond ((not (integerp flag)) nil) ((not (logtest 1 flag)) nil) ((logtest 2 flag) :given) (t :default))
            (cdr (assoc 389 values)))))

(defun %with-jog (host data flag point)
  (%put-xdata host data +jog-application+
              (list (cons 1070 387) (cons 1070 flag) (cons 1070 389) (cons 1010 (%3d point)))))

(defun %jog-height (host data)
  "The height of a jog: that of the text, times the factor of the style."
  (let* ((style (cador-find-table-record host :dimstyle (or (%com-string (%group data 3)) "Standard")))
         (factor (and style (cdr (assoc 388 (%numbered-values (%application-xdata (symbol-table-record-data style)
                                                                                   "ACAD_DSTYLE_DIMJAG")))))))
    (* (if (and (realp factor) (plusp factor)) factor 1.5d0) (%dimension-variable host "DIMTXT" 2.5d0))))

(defun %jog-lines (parts height)
  "Those of PARTS, the lines of a dimension, that are long enough for a jog of HEIGHT."
  (remove-if-not (lambda (part)
                   (and (eq :line (first part)) (null (fourth part))
                        (<= (- height 1d-9) (%vlen (%v- (third part) (second part))))))
                 parts))

(defun %line-goes-on-p (line parts)
  "Whether another of PARTS comes toward the end of LINE, from the other side of the text."
  (destructuring-bind (p q) (rest line)
    (let ((way (%vunit (%v- q p))))
      (some (lambda (part)
              (and (eq :line (first part)) (null (fourth part)) (not (eq part line))
                   (minusp (%dot-product way (%v- (third part) (second part))))
                   (plusp (%dot-product way (%v- (third part) q)))))
            parts))))

(defun %jog-on-lines (parts height point)
  "(values LINE AT PLACE) of a jog of HEIGHT asked for at POINT, or anywhere when that is NIL: the line of PARTS, how
far on it the jog is, NIL when it is not drawn, and the point that the dimension keeps."
  (let ((lines (%jog-lines parts height)) (half (/ height 2)))
    (labels ((way (line) (%vunit (%v- (third line) (second line))))
             (size (line) (%vlen (%v- (third line) (second line))))
             (place (line at) (%along (second line) at (way line)))
             (at (line) (%dot-product (way line) (%v- (%flat point) (second line)))))
      (cond
        ((and (null lines) (null point)) (values nil nil '(0.0d0 0.0d0)))
        ((null lines)
         (let ((line (find-if (lambda (part) (and (eq :line (first part)) (null (fourth part))
                                                  (plusp (%vlen (%v- (third part) (second part))))))
                              parts)))
           (values nil nil (if line (place line (at line)) (%flat point)))))
        ((null point)
         (let* ((line (first lines)) (at (/ (size line) (if (%line-goes-on-p line parts) 2 4))))
           (values line at (place line at))))
        (t (let* ((line (or (find-if (lambda (line) (<= (at line) (size line))) lines) (first lines)))
                  (at (at line)) (most (- (size line) half)))
             (cond ((< at half) (values line half (place line half)))
                   ((<= at (+ most 1d-9)) (values line at (place line at)))
                   ((%line-goes-on-p line parts) (values line most (place line at)))
                   (t (values line nil (place line at))))))))))

(defun %jogged-line (line at height)
  "The parts of LINE with a jog of HEIGHT at AT: it goes to the left of the line first."
  (destructuring-bind (p q) (rest line)
    (let* ((way (%vunit (%v- q p))) (left (%left-of way)) (half (/ height 2)))
      (flet ((corner (along aside) (%along (%along p (+ at along) way) aside left)))
        (let ((points (list p (corner (- half) 0) (corner (/ half -3) half) (corner (/ half 3) (- half)) (corner half 0) q)))
          (loop for (from to) on points while to append (%line-part from to)))))))

(defun %parts-with-jog (host data parts)
  "PARTS, what the dimension DATA draws, with its jog."
  (multiple-value-bind (kind point) (and (member (%dimension-class data) *linear-dimensions* :test #'equal)
                                         (%dimension-jog data))
    (if (null kind)
        parts
        (let ((height (%jog-height host data)))
          (multiple-value-bind (line at)
              (if (and (eq kind :default) point)
                  ;; where it was put, though it goes beyond an end
                  (let* ((lines (%jog-lines parts height)) (line (first lines)))
                    (values line (and line (%dot-product (%vunit (%v- (third line) (second line)))
                                                         (%v- (%flat (%3d point)) (second line))))))
                  (%jog-on-lines parts height (%3d point)))
            (if (and line at)
                (loop for part in parts
                      append (if (eq part line) (%jogged-line line at height) (list part)))
                parts))))))

(defun %jog-on-line (host data)
  "DATA, whose dimension line may have moved, with the place of its jog on it."
  (multiple-value-bind (kind point) (%dimension-jog data)
    (if (or (null kind) (not (member (%dimension-class data) *linear-dimensions* :test #'equal))
            ;; there was no room for one
            (and (eq kind :default) (every #'zerop (%3d point))))
        data
        (let* ((on (%flat (%3d (%group data 10)))) (point (%flat (%3d point)))
               (from (%flat (%3d (%group data 13)))) (to (%flat (%3d (%group data 14))))
               (angle (if (equal "AcDbRotatedDimension" (%dimension-class data))
                          (%num (%group data 50 0.0d0))
                          (if (< (%vlen (%v- to from)) 1d-10) 0.0d0 (%angle-of (%v- to from)))))
               (way (%direction angle)))
          (%with-jog host data (if (eq kind :given) 3 1)
                     (%spatial (%along on (%dot-product (%v- point on) way) way)))))))

(defun %jog-moved (host data motion)
  "DATA with its jog where MOTION takes it."
  (multiple-value-bind (kind point) (%dimension-jog data)
    (if kind (%with-jog host data (if (eq kind :given) 3 1) (%move-point motion (%3d point))) data)))

;;; --- The inspection data ----------------------------------------------------------------------------------------------

(defparameter +inspection-application+ "ACAD_DSTYLE_DIMINSPECT")

(defstruct (inspection (:conc-name insp-))
  "SHAPE is :ROUND, :ANGULAR or NIL for no frame; LABEL and RATE are texts or NIL."
  shape label rate)

(defun %dimension-inspection (data)
  "The inspection data of the dimension DATA, or NIL."
  (let* ((values (%numbered-values (%application-xdata data +inspection-application+)))
         (flags (cdr (assoc 394 values))))
    (flet ((text (number bit)
             (let ((text (%com-string (cdr (assoc number values)))))
               (and (integerp flags) (logtest bit flags) text (plusp (length text)) text))))
      (when (eql 1 (cdr (assoc 393 values)))
        (make-inspection :shape (cond ((not (integerp flags)) nil) ((logtest 1 flags) :round) ((logtest 2 flags) :angular))
                         :label (text 395 16) :rate (text 396 32))))))

(defun %framed-p (inspection) (and (insp-shape inspection) t))

(defun %inspection-now () (and *dimension-data* (%dimension-inspection *dimension-data*)))

(defun %inspection-widths (host inspection)
  "The widths of the label and of the rate, 0 for those that are not there."
  (flet ((width (text) (if text (or (%mtext-extents text (%dimension-variable host "DIMTXT" 2.5d0)) 0.0d0) 0.0d0)))
    (list (width (insp-label inspection)) (width (insp-rate inspection)))))

(defun %inspected-width (host inspection width height)
  "What a text of WIDTH and HEIGHT takes with the data of INSPECTION, but for the gaps at its ends."
  (let ((gap (%dimension-gap host)))
    (destructuring-bind (label rate) (%inspection-widths host inspection)
      (+ width
         (if (insp-label inspection) (+ label (* 2 gap)) 0)
         (if (insp-rate inspection) (+ rate (* 2 gap)) 0)
         ;; the ends of the frame
         (if (insp-shape inspection) height 0)))))

(defun %value-aside (host inspection)
  "How far the text of the value is after the middle of all."
  (let ((gap (%dimension-gap host)))
    (destructuring-bind (label rate) (%inspection-widths host inspection)
      (/ (- (if (insp-label inspection) (+ label (* 2 gap)) 0)
            (if (insp-rate inspection) (+ rate (* 2 gap)) 0))
         2))))

(defun %inspection-parts (host inspection text at angle)
  "(values PLACE PARTS): where the TEXT of the value goes when the middle of all is AT, along ANGLE; and what is drawn
around it, (:LINE P Q), (:ARC CENTER RADIUS FROM TO) or (:TEXT STRING PLACE)."
  (multiple-value-bind (width height) (%dimension-text-extents host text)
    (destructuring-bind (label rate) (%inspection-widths host inspection)
      (let* ((gap (%dimension-gap host)) (up (+ (/ height 2) gap)) (value (%value-aside host inspection))
             (right-of-value (+ value (/ width 2) gap)) (left-of-value (- value (/ width 2) gap))
             (right (if (insp-rate inspection) (+ right-of-value gap rate) (- right-of-value gap)))
             (left (if (insp-label inspection) (- left-of-value gap label) (+ left-of-value gap)))
             (along (%direction angle)) (across (%left-of along)) (parts '()))
        (labels ((place (x y) (%along (%along (%flat at) x along) y across))
                 (line (x1 y1 x2 y2) (push (list :line (place x1 y1) (place x2 y2)) parts))
                 (arc (x from to)
                   (push (list :arc (place x 0) up (mod (+ angle from) (* 2 pi)) (mod (+ angle to) (* 2 pi))) parts))
                 (text (string x) (push (list :text string (%spatial (place x 0))) parts)))
          (when (insp-shape inspection)
            (line left (- up) right (- up))
            (when (insp-rate inspection) (line right-of-value (- up) right-of-value up))
            (line right up left up)
            (when (insp-label inspection) (line left-of-value up left-of-value (- up)))
            (ecase (insp-shape inspection)
              (:round (arc right (* -1/2 pi) (/ pi 2))
               (arc left (/ pi 2) (* 3/2 pi)))
              (:angular (line right (- up) (+ right up) 0) (line (+ right up) 0 right up)
               (line left up (- left up) 0) (line (- left up) 0 left (- up)))))
          (when (insp-label inspection) (text (insp-label inspection) (+ left (/ label 2))))
          (when (insp-rate inspection) (text (insp-rate inspection) (- right (/ rate 2))))
          (values (%spatial (place value 0)) (nreverse parts)))))))

(defun %put-inspection (host entity shape label rate)
  "Give the dimension ENTITY inspection data, or take them away when SHAPE is NIL. A text that was put by hand stays."
  (let* ((data (entity-handle-data entity)) (values (%numbered-values (%application-xdata data +inspection-application+)))
         (old (%dimension-inspection data)))
    (flet ((pair (number code value) (list (cons 1070 number) (cons code value)))
           (aside (data)
             (let ((*dimension-data* data) (inspection (%dimension-inspection data)))
               (if inspection (%value-aside host inspection) 0.0d0))))
      (let ((new (cond
                   (shape (%put-xdata host data +inspection-application+
                                      (append (pair 396 1000 rate) (and label (pair 395 1000 label))
                                              (pair 394 1070 (+ (ecase shape (:round 1) (:angular 2) (:none 4))
                                                                (if label 16 0) 32))
                                              (pair 393 1070 1))))
                   (old (%put-xdata host data +inspection-application+
                                    (append (pair 393 1070 0)
                                            (loop for (number . value) in values
                                                  unless (eql number 393)
                                                    append (pair number (if (stringp value) 1000 1070) value)))))
                   (t data))))
        (unless (eq new data)
          (when (logtest 128 (%group data 70 0))
            (let* ((text (find :mtext (%dimension-block-entities host (%com-string (%group data 2)))
                               :key #'entity-handle-kind))
                   (along (if text (%vunit (%flat (%3d (%entity-group-value text 11)))) '(1.0d0 0.0d0))))
              (setf new (%put-group new 11 (%spatial (%along (%flat (%3d (%group data 11))) (- (aside data) (aside new)) along)
                                                     (third (%3d (%group data 11))))))))
          (setf (entity-handle-data entity) (%drawn-again host new))
          (%note-entity-modified entity)
          t)))))

;;; --- The commands ---------------------------------------------------------------------------------------------------

(defun %cmd-dimjogline (host tokens)
  "DIMJOGLINE: a linear dimension and the place of the jog, which RETURN leaves to the command; or Remove and the
dimension."
  (let ((remove nil))
    (loop
      (when (or (null tokens) (%note-input-end (first tokens))) (return))
      (if (and (not remove) (%command-option-p (first tokens) "r" "remove"))
          (setf remove t tokens (rest tokens))
          (multiple-value-bind (entity point rest) (%take-dimension-pick host tokens)
            (declare (ignore point))
            (setf tokens (if (eq rest tokens) (rest tokens) rest))
            (let ((data (and entity (entity-handle-data entity))))
              (cond
                ((not (and entity (%dimension-p entity)
                           (member (%dimension-class data) *linear-dimensions* :test #'equal))))
                (remove
                 (multiple-value-bind (kind point) (%dimension-jog data)
                   (when kind
                     (setf (entity-handle-data entity) (%drawn-again host (%with-jog host data 0 point)))
                     (%note-entity-modified entity)
                     (return))))
                (t
                 (let ((place (cond ((or (null tokens) (%note-input-end (first tokens))) :none)
                                    ((%command-token-point (first tokens)) (%out-of-ucs (%command-token-point (pop tokens))))
                                    (t (pop tokens) nil))))
                   (unless (eq place :none) (%put-jog host entity place)))
                 (return)))))))
    tokens))

(defun %put-jog (host entity place)
  "Give the linear dimension ENTITY a jog at PLACE, or at that of AutoCAD when it is NIL."
  (let* ((data (entity-handle-data entity)) (*dimension-data* data) (without (%put-xdata host data +jog-application+ '()))
         (parts '()))
    ;; the lines as they are without a jog
    (let ((*dimension-data* without))
      (setf data (%drawn-again host without))
      (dolist (part (%dimension-block-entities host (%com-string (%group data 2))))
        (when (eq :line (entity-handle-kind part))
          (push (list :line (%flat (%entity-group-value part 10)) (%flat (%entity-group-value part 11))) parts))))
    (let* ((way (let* ((class (%dimension-class data)) (from (%flat (%3d (%group data 13)))) (to (%flat (%3d (%group data 14)))))
                  (if (or (equal class "AcDbRotatedDimension") (< (%vlen (%v- to from)) 1d-10))
                      (%direction (%num (%group data 50 0.0d0)))
                      (%vunit (%v- to from)))))
           ;; not the extension lines
           (lines (remove-if-not (lambda (line)
                                   (let ((v (%v- (third line) (second line))))
                                     (and (plusp (%vlen v)) (< (abs (%dot-product (%left-of way) (%vunit v))) 1d-6)
                                          (< (abs (%dot-product (%left-of way) (%v- (second line) (%flat (%3d (%group data 10))))))
                                             1d-6))))
                                 (nreverse parts))))
      (multiple-value-bind (line at point) (%jog-on-lines lines (let ((*dimension-data* data)) (%jog-height host data))
                                                          (and place (%flat (%3d place))))
        (declare (ignore line at))
        (setf (entity-handle-data entity)
              (%drawn-again host (%with-jog host data (if place 3 1) (%spatial point))))
        (%note-entity-modified entity)))))

(defun %cmd-diminspect (host tokens)
  "-DIMINSPECT: Add, which RETURN means, the dimensions, the shape of the frame (Round, Angular or None), the label and
the rate; or Remove and the dimensions."
  (flet ((end-p () (or (null tokens) (%note-input-end (first tokens)))))
    (let ((remove nil) (dimensions '()) (shape nil) (label nil) (rate nil))
      (block command
        (cond ((end-p) (return-from command))
              ((%command-option-p (first tokens) "r" "remove") (setf remove t) (pop tokens))
              ((or (equal "" (first tokens)) (%command-option-p (first tokens) "a" "add")) (pop tokens)))
        (multiple-value-bind (entities rest) (%command-selection host tokens)
          (setf dimensions (remove-if-not #'%dimension-p entities) tokens rest))
        (when (null dimensions) (return-from command))
        (when remove
          (dolist (entity dimensions) (%put-inspection host entity nil nil nil))
          (return-from command))
        (loop until shape
              do (when (end-p) (return-from command))
                 (let ((token (pop tokens)))
                   (setf shape (cond ((or (equal "" token) (%command-option-p token "r" "round")) :round)
                                     ((%command-option-p token "a" "angular") :angular)
                                     ((%command-option-p token "n" "none") :none)))))
        (when (end-p) (return-from command))
        (setf label (%text-token (pop tokens)))
        (when (end-p) (return-from command))
        (setf rate (%text-token (pop tokens)))
        (dolist (entity dimensions)
          (%put-inspection host entity shape (and (plusp (length label)) label)
                           (if (plusp (length rate)) rate "100%")))))
    tokens))

(define-cador-command "DIMJOGLINE" '%cmd-dimjogline)
(define-cador-command "-DIMINSPECT" '%cmd-diminspect)
;; Bare DIMINSPECT opens the Inspection dialog in the products; clautolisp is
;; headless, so it runs the -DIMINSPECT command-line sequence, as VPORTS / QSELECT do.
(define-cador-command "DIMINSPECT" '%cmd-diminspect)
