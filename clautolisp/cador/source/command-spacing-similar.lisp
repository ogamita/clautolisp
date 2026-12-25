;;;; command-spacing-similar.lisp -- DIMSPACE, DIMDISASSOCIATE, SELECTSIMILAR, -OBJECTSCALE, ISOPLANE and VIEWRES.
;;;;
;;;; Measured on BricsCAD V26 (macOS), 2026-12-25: probes/sunset/probe-more-commands-11.lsp, -15.lsp and -16.lsp, and
;;;; on AutoCAD 2022, BricsCAD V25 and V27: those, and probe-autocad-leftovers.lsp.

(in-package #:clautolisp.cador)

;;; --- DIMSPACE ----------------------------------------------------------------------------------------------------------

(defun %angular-dimension-p (data)
  (member (%dimension-class data) '("AcDb2LineAngularDimension" "AcDb3PointAngularDimension") :test #'equal))

(defun %angular-corner (data)
  "The corner of the angle of the angular dimension DATA, flat."
  (flet ((at (code) (%flat (%3d (%group data code '(0 0 0))))))
    (if (equal "AcDb3PointAngularDimension" (%dimension-class data))
        (at 15)
        (%lines-crossing (at 13) (at 14) (at 15) (at 10)))))

(defun %lines-crossing (a b c d)
  "Where the lines through A and B, and through C and D, cross, flat; NIL for parallel ones."
  (let* ((v (%v- b a)) (w (%v- d c)) (cross (- (* (first v) (second w)) (* (second v) (first w)))))
    (unless (> 1d-12 (abs cross))
      (%v+ a (%v* (/ (- (* (- (first c) (first a)) (second w)) (* (- (second c) (second a)) (first w))) cross) v)))))

(defun %space-dimensions (host base others step)
  "Put the dimension lines of OTHERS at STEP, twice STEP and so on from that of BASE, in their order on each side of it.
STEP is NIL for twice the text height."
  (let* ((data (entity-handle-data base)) (at (%flat (%3d (%group data 10 '(0 0 0)))))
         (step (or step (* 2 (%num (%dimension-value host data "DIMTXT")) (%dimension-factor host data)))))
    (multiple-value-bind (distance place)
        (if (%angular-dimension-p data)
            (let* ((corner (%angular-corner data)) (radius (and corner (%vlen (%v- at corner)))))
              (when (null radius) (return-from %space-dimensions nil))
              (values (lambda (point) (- (%vlen (%v- point corner)) radius))
                      (lambda (point way) (%v+ corner (%v* (/ (+ radius way) (%vlen (%v- point corner))) (%v- point corner))))))
            (let* ((angle (%linear-series-angle data)) (across (list (- (sin angle)) (cos angle) 0.0d0)))
              (flet ((off (point) (%dot-product across (%v- point at))))
                (values #'off (lambda (point way) (%v+ point (%v* (- way (off point)) across)))))))
      (flet ((line-of (entity) (%flat (%3d (%group (entity-handle-data entity) 10 '(0 0 0))))))
        (dolist (side '(1 -1))
          (loop for entity in (stable-sort (remove-if-not (lambda (entity)
                                                            (let ((way (funcall distance (line-of entity))))
                                                              (if (= side 1) (<= 0 way) (minusp way))))
                                                          others)
                                           #'< :key (lambda (entity) (abs (funcall distance (line-of entity)))))
                for i from 1
                do (let ((point (%tidy (funcall place (line-of entity) (* side i step)))))
                     (%edit-dimensions host (list entity)
                                       (lambda (data)
                                         (if (or (%command-bricscad-p) (%angular-dimension-p data))
                                             (%put-group data 10 (list (first point) (second point) (third (%3d (%group data 10)))))
                                             (%with-text-on-row data (lambda (at) (funcall place at (* side i step)))))))
                     (%note-entity-modified entity))))))))

(defun %with-text-on-row (data place)
  "The linear dimension DATA as AutoCAD spaces it: PLACE moves its text point on the row, and its dimension line goes
through there, whatever its direction."
  (let* ((text (%3d (%group data 11 '(0 0 0)))) (at (%3d (%group data 10))) (angle (%linear-series-angle data))
         (across (list (- (sin angle)) (cos angle) 0.0d0)) (new (%tidy (funcall place (%flat text)))))
    (%put-groups data 11 (list (first new) (second new) (third text))
                      10 (%tidy (%v+ at (%v* (%dot-product across (%v- new (%flat at))) across)))
                      70 (logior 128 (%group data 70 0)))))

(defun %dimension-factor (host data)
  "What the sizes of the dimension DATA are multiplied by."
  (let ((scale (%num (or (%dimension-value host data "DIMSCALE") 1))))
    (if (plusp scale) scale 1)))

(defun %spaced-with-p (base entity)
  "Whether DIMSPACE takes the dimension ENTITY with BASE: linear ones that are parallel, or angular ones with one corner."
  (let ((one (entity-handle-data base)) (other (entity-handle-data entity)))
    (flet ((linear-p (data) (member (%dimension-class data) *linear-dimensions* :test #'equal)))
      (cond ((eq base entity) nil)
            ((and (linear-p one) (linear-p other))
             (or (> 1d-6 (abs (sin (- (%linear-series-angle one) (%linear-series-angle other)))))
                 (progn (%report-edit-option "a dimension that is not parallel to the first, for DIMSPACE" "moved" "refused")
                        (not (%command-bricscad-p)))))
            ((and (%angular-dimension-p one) (%angular-dimension-p other))
             (let ((a (%angular-corner one)) (b (%angular-corner other)))
               (and a b (> 1d-6 (%vlen (%v- a b))))))))))

(defun %cmd-dimspace (host tokens)
  "DIMSPACE: the dimension that stays, those that move, and the distance between them, 0 to put them on one line; Auto and
RETURN take twice the text height. On BricsCAD a dimension that is not parallel is not taken, nor a negative distance."
  (multiple-value-bind (base at rest) (%take-dimension-pick host tokens)
    (declare (ignore at))
    (if (not (and (%dimension-p base) (or (%angular-dimension-p (entity-handle-data base))
                                          (member (%dimension-class (entity-handle-data base)) *linear-dimensions* :test #'equal))))
        rest
        (loop
          (multiple-value-bind (entities after) (%command-selection host rest)
            (let ((others (remove base entities)) (number (%command-token-number (first after))))
              (cond ((or (null others) (null after) (%note-input-end (first after))) (return after))
                    ;; the selection is asked again
                    ((notevery (lambda (entity) (and (%dimension-p entity) (%spaced-with-p base entity))) others)
                     (%note-refused-input "a dimension that is not parallel to the first, for DIMSPACE") (setf rest after))
                    ((or (equal (first after) "") (%command-option-p (first after) "a" "auto"))
                     (%space-dimensions host base others nil) (return (rest after)))
                    ((and number (<= 0 number)) (%space-dimensions host base others number) (return (rest after)))
                    (t (%note-refused-input "~A, for DIMSPACE" (first after)) (return after)))))))))

;;; --- DIMDISASSOCIATE ---------------------------------------------------------------------------------------------------

(defun %cmd-dimdisassociate (host tokens)
  "DIMDISASSOCIATE: a selection. No dimension made here follows an object, so there is nothing to undo."
  (nth-value 1 (%command-selection host tokens)))

;;; --- SELECTSIMILAR -----------------------------------------------------------------------------------------------------

(defparameter *similar-groups*
  '((1 (62 256) (420 nil)) (2 (8 "0")) (4 (6 "ByLayer")) (8 (48 1.0d0)) (16 (370 -1)) (32 (390 nil))
    (64 (7 "Standard") (3 "Standard")) (128 (2 nil)))
  "The bits of SELECTSIMILARMODE, and the groups, with their defaults, that are the same in similar objects.")

(defun %similar-p (one other mode)
  "Objects of one type are similar when what MODE says is the same."
  (and (eq (entity-handle-kind one) (entity-handle-kind other))
       (loop for (bit . groups) in *similar-groups*
             always (or (not (logtest bit mode))
                        (and (eql bit 64) (not (member (entity-handle-kind one) '(:text :mtext :attdef :dimension))))
                        (and (eql bit 128) (not (eq (entity-handle-kind one) :insert)))
                        (loop for (code default) in groups
                              always (equalp (or (%entity-group-value one code) default)
                                             (or (%entity-group-value other code) default)))))))

(defun %cmd-selectsimilar (host tokens)
  "SELECTSIMILAR: a selection; what is similar to one of it, as SELECTSIMILARMODE says, is the implied
selection then. What SEttings asks is a dialog."
  (multiple-value-bind (entities rest) (%command-selection host tokens)
    (when entities
      (let* ((mode (round (%num (%sysvar-value host "SELECTSIMILARMODE" 130))))
             (found (remove-if-not (lambda (entity)
                                     (and (%in-active-space-p host entity)
                                          (some (lambda (one) (%similar-p one entity mode)) entities)))
                                   (reverse (%selectable-entities host)))))
        (setf (cador-pickfirst host) (make-pickset :members found))
        ;; on BricsCAD V27 it is the previous selection too, before anything uses it
        (when (and (%command-bricscad-p) (<= 27 (or (%current-dialect-version) 27)))
          (setf (cador-previous-selection host) (copy-list found)))))
    rest))

;;; --- -OBJECTSCALE ------------------------------------------------------------------------------------------------------

(defun %cmd-objectscale (host tokens)
  "-OBJECTSCALE: annotative objects; Add (RETURN), or Delete; then names of scales until RETURN. ? lists them."
  (multiple-value-bind (entities rest) (%command-selection host tokens)
    (let ((entities (remove-if-not (lambda (entity)
                                     (and (%context-class (entity-handle-data entity))
                                          (%annotation-contexts host (entity-handle-data entity))))
                                   entities))
          (delete nil) (names '()))
      (when entities
        (cond ((%command-option-p (first rest) "d" "delete") (pop rest) (setf delete t))
              ((or (equal (first rest) "") (%command-option-p (first rest) "a" "add")) (pop rest))
              (t (return-from %cmd-objectscale rest)))
        (loop
          (let ((token (first rest)))
            (cond ((or (null rest) (%note-input-end token)) (return))
                  ((equal token "") (pop rest) (return))
                  ((equal token "?") (pop rest))
                  ((and (stringp token) (assoc token (%annotation-scales host) :test #'string-equal))
                   (push (pop rest) names))
                  (t (%note-refused-input "the scale ~A, for -OBJECTSCALE" token) (return)))))
        (when (and names (not (%input-ended-early-p)))
          (dolist (entity entities)
            (funcall (if delete
                         #'clautolisp.autolisp-host:host-deannotate-object
                         #'clautolisp.autolisp-host:host-annotate-object)
                     host (handle->ename host (entity-handle-id entity)) (reverse names))))))
    rest))

;;; --- ISOPLANE, VIEWRES -------------------------------------------------------------------------------------------------

(defun %cmd-isoplane (host tokens)
  "ISOPLANE: Left, Top or Right, or Toggle (RETURN) for the next one, in SNAPISOPAIR."
  (let* ((token (first tokens)) (now (round (%num (%sysvar-value host "SNAPISOPAIR" 0))))
         (new (cond ((%command-option-p token "l" "left") 0)
                    ((%command-option-p token "t" "top") 1)
                    ((%command-option-p token "r" "right") 2)
                    ((or (equal token "") (%command-option-p token "toggle")) (mod (1+ now) 3)))))
    (cond ((%note-input-end token) tokens)
          (new (cador-set-sysvar host "SNAPISOPAIR" new) (rest tokens))
          (t tokens))))

(defun %cmd-viewres (host tokens)
  "VIEWRES: fast zooms, Yes or No, and a percentage. Nothing is drawn by it here."
  (declare (ignore host))
  (when (or (equal (first tokens) "") (%command-option-p (first tokens) "y" "yes" "n" "no"))
    (pop tokens)
    (when (or (equal (first tokens) "") (%command-token-number (first tokens))) (pop tokens)))
  tokens)

(define-cador-command "DIMSPACE" '%cmd-dimspace)
(define-cador-command "DIMDISASSOCIATE" '%cmd-dimdisassociate)
(define-cador-command "SELECTSIMILAR" '%cmd-selectsimilar)
(define-cador-command "-OBJECTSCALE" '%cmd-objectscale)
(define-cador-command "ISOPLANE" '%cmd-isoplane)
(define-cador-command "VIEWRES" '%cmd-viewres)
