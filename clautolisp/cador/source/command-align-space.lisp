;;;; command-align-space.lisp -- ALIGNSPACE and MVSETUP of BricsCAD, which place the views of a layout.
;;;; Measured in BricsCAD V25: probes/sunset/probe-align-space.lsp, -2, -3 and -4.lsp. On AutoCAD both are programs in LISP, which COMMAND
;;;; does not know.
;;;;
;;;; The centre of a view, group 12, is a place on the screen, so that a point P of the screen is on the sheet at
;;;;     group 10 + (P - group 12) * scale,    where the scale is group 41 / group 45.

(in-package #:clautolisp.cador)

;;; --- The viewport of an answer ---------------------------------------------------------------------------------------------------

;;; A script goes to another viewport between two answers with (setvar "CVPORT" ...). The command runs again for each call: its run
;;; keeps which viewport was current when each call came (command-api.lisp).

(defun %viewport-of-answer (host)
  "The viewport that was current when the answer just taken was given, or the one that is."
  (let* ((run *command-run*) (index (and run (- (length (run-tokens run)) (length *answers*))))
         (handle (cdr (find-if (lambda (entry) (<= (car entry) index)) (and run (run-viewports run)))))
         (entity (and handle (cador-find-entity-by-handle host handle))))
    (if (and entity (not (%sheet-p entity)) (member entity (%shown-viewports host)))
        entity
        (%last-viewport host))))

(defun %follow-ucs (host)
  "Points are read in the UCS of what is current now."
  (let ((frame (%ucs-frame host))) (setf *command-ucs* (and (not (%world-frame-p frame)) frame))))

(defun %into-viewport (host &optional entity)
  (if entity (%make-viewport-current host entity) (%go-to-model host))
  (%follow-ucs host))

(defun %onto-sheet (host) (%go-to-sheet host) (%follow-ucs host))

(defun %answer-in-viewport (host)
  "(values POINT VIEWPORT) of a point of the model, given through a viewport, which is current then; NIL for RETURN."
  (unless (%in-model-space-p host) (%into-viewport host))
  (let ((point (%answer '(:point))) (viewport (%viewport-of-answer host)))
    (%into-viewport host viewport)
    (values point viewport)))

(defmacro %with-layout-kept ((host) &body body)
  "The command ends in the viewport where it began, or on the sheet."
  (let ((began (gensym "BEGAN")))
    `(let ((,began (and (%in-model-space-p ,host) (%last-viewport ,host))))
       ,@body
       (unless (%input-ended-early-p)
         (if ,began (%into-viewport ,host ,began) (%onto-sheet ,host))))))

;;; --- The view of a viewport -------------------------------------------------------------------------------------------------------

(defun %put-view (viewport centre height twist)
  (loop for (code value) in (list (list 12 (list (%num (first centre)) (%num (second centre)) 0.0d0)) (list 45 (%num height)) (list 51 (%num twist)))
        do (%entity-set-group viewport code value)))

(defun %view-of (viewport)
  "Centre, height and twist, as %PUT-VIEW takes them."
  (list (copy-list (%entity-group-value viewport 12)) (%entity-group-value viewport 45) (or (%entity-group-value viewport 51) 0.0d0)))

(defun %seen-at (point viewport &optional (twist (nth-value 2 (%viewport-look viewport))))
  "The place of POINT on the screen of VIEWPORT, with another TWIST."
  (multiple-value-bind (target direction) (%viewport-look viewport) (%on-screen point target direction twist)))

(defun %view-scale (viewport)
  "How long a unit of the sheet is in the model."
  (/ (%num (%entity-group-value viewport 45)) (%num (%entity-group-value viewport 41))))

(defun %on-sheet (point viewport)
  "Where POINT of the model is seen on the sheet."
  (let ((middle (%entity-group-value viewport 10)) (centre (%entity-group-value viewport 12)) (scale (%view-scale viewport)))
    (mapcar (lambda (m p c) (+ m (/ (- p c) scale))) (%xy middle) (%seen-at point viewport) (%xy centre))))

(defun %show-point-at (viewport point place &key (scale (%view-scale viewport)) (twist (nth-value 2 (%viewport-look viewport))) (across t) (up t))
  "Move the view of VIEWPORT, so that POINT of the model is seen at PLACE of the sheet; only ACROSS, or only UP."
  (let* ((old (%entity-group-value viewport 12))
         (new (mapcar (lambda (p m s) (+ p (* scale (- m s)))) (%seen-at point viewport twist) (%xy (%entity-group-value viewport 10)) (%xy place))))
    (%put-view viewport (list (if across (first new) (first old)) (if up (second new) (second old)))
               (* scale (%num (%entity-group-value viewport 41))) twist)))

;;; --- ALIGNSPACE -------------------------------------------------------------------------------------------------------------------

(defun %answer-pair (reader &optional (pair t))
  "Two points that are not the same, the first of which READER gives, or that one and NIL when RETURN is given for the second or no PAIR is
asked for. The same point twice: both are asked for again."
  (loop
    (let* ((one (funcall reader)) (two (and one pair (%answer '(:point)))))
      (if (and two (< (%vlen (%v- (%3d two) (%3d one))) 1d-9))
          (%note-refused-input "the same point twice, for ALIGNSPACE")
          (return (values one two))))))

(defun %align-view (viewport one two at to)
  "The point ONE of the model is seen at AT of the sheet, and TWO at TO: that gives the scale and the twist too."
  (let* ((a (%seen-at one viewport 0)) (b (%seen-at (or two one) viewport 0))
         (seen (%v- (%3d b) (%3d a))) (wanted (and to (%v- (%3d (%xy to)) (%3d (%xy at))))))
    (flet ((way (vector) (atan (second vector) (first vector))))
      (if (and wanted (< 1d-9 (%vlen seen)) (< 1d-9 (%vlen wanted)))
          (%show-point-at viewport one at :scale (/ (%vlen seen) (%vlen wanted)) :twist (mod (- (way wanted) (way seen)) (* 2 pi)))
          (%show-point-at viewport one at)))))

(defun %cmd-alignspace (host tokens)
  "ALIGNSPACE: one or two points of the model, seen through the viewport that was the last to be current, and where they are to be on the
sheet. Two give the scale and the twist. Then it waits for RETURN. A locked viewport is aligned like another."
  (if (or (eql 1 (cador-tilemode host)) (null (%last-viewport host)))
      (progn (%command-notice host "ALIGNSPACE needs a viewport of a layout") tokens)
      (let ((*answers* tokens))
        (catch 'no-more-answers
          (%with-layout-kept (host)
            (let ((viewport nil))
              (multiple-value-bind (one two)
                  (%answer-pair (lambda () (multiple-value-bind (point entity) (%answer-in-viewport host) (setf viewport entity) point)))
                (%onto-sheet host)
                ;; RETURN for the first point is the origin, twice
                (let ((pair (or two (null one))))
                  (multiple-value-bind (at to) (%answer-pair (lambda () (%answer '(:point))) pair)
                    (when at
                      (when (or to (not pair)) (%align-view viewport (or one '(0 0 0)) two at to))
                      (%into-viewport host viewport)
                      ;; whatever is not RETURN is ignored
                      (loop while (%answer-anything)))))))))
        *answers*)))

(defun %answer-anything ()
  "Whether the next answer is another one than RETURN."
  (let ((token (first *answers*)))
    (when (or (null token) (%note-input-end token)) (setf *answers* '()) (throw 'no-more-answers nil))
    (not (equal "" (pop *answers*)))))

;;; --- MVSETUP ----------------------------------------------------------------------------------------------------------------------

(defvar *setup-steps* '() "What takes back each step of the running MVSETUP, the last one first.")

(defun %take-step-back ()
  (if *setup-steps* (funcall (pop *setup-steps*)) (%note-refused-input "Undo, for MVSETUP: nothing is left to be undone")))

(defun %note-views (viewports)
  "Undo gives VIEWPORTS the views that they have now."
  (let ((views (mapcar (lambda (viewport) (cons viewport (%view-of viewport))) viewports)))
    (push (lambda () (loop for (viewport . view) in views do (apply #'%put-view viewport view))) *setup-steps*)))

(defun %answer-measure ()
  "The distance of Angled: a number, or two points."
  (let ((answer (%answer '(:number :point))))
    (cond ((null answer) 0) ((consp answer) (let ((other (%answer '(:point)))) (if other (%vlen (%v- other answer)) 0))) (t answer))))

(defun %answer-turn-angle ()
  "The angle of Angled: a number of degrees, or two points."
  (let ((answer (%answer '(:number :point))))
    (cond ((null answer) 0)
          ((consp answer) (let ((way (%v- (or (%answer '(:point)) answer) answer))) (if (< (%vlen (%xy way)) 1d-9) 0 (atan (second way) (first way)))))
          (t (%angle-from-degrees answer)))))

(defun %align-with-other (host how)
  "Move the view of another viewport, so that a point of it is as high on the sheet as the base point, or as far across; or at a DISTANCE of it
in the model, in the direction of an angle."
  (multiple-value-bind (base first-viewport) (%answer-in-viewport host)
    (when base
      (multiple-value-bind (point viewport) (%answer-in-viewport host)
        (cond ((null point))
              ((eq viewport first-viewport) (%note-refused-input "a point of the same viewport, for MVSETUP"))
              (t (let ((goal base))
                   (when (eq :angled how)
                     (%into-viewport host first-viewport)
                     (let* ((distance (%answer-measure)) (angle (%answer-turn-angle)))
                       (setf goal (%v+ (%3d base) (%command-direction (list (* distance (cos angle)) (* distance (sin angle)) 0.0d0)))))
                     (%into-viewport host viewport))
                   (%note-views (list viewport))
                   (%show-point-at viewport point (%on-sheet goal first-viewport)
                                   :across (not (eq :horizontal how)) :up (not (eq :vertical how))))))))))

(defun %rotate-view (host)
  "Give a view a twist. It turns about its middle: the base point, which is asked for, only counts for an angle given by a point."
  (multiple-value-bind (base viewport) (%answer-in-viewport host)
    (when base
      (let* ((answer (%answer '(:number :point)))
             (twist (cond ((null answer) nil) ((consp answer) (let ((way (%v- answer base))) (atan (second way) (first way)))) (t (%angle-from-degrees answer)))))
        (when twist
          (destructuring-bind (centre height old) (%view-of viewport)
            (%note-views (list viewport))
            (let ((c (cos (- twist old))) (s (sin (- twist old))))
              (%put-view viewport (list (- (* c (first centre)) (* s (second centre))) (+ (* s (first centre)) (* c (second centre))))
                         height (mod twist (* 2 pi))))
            ;; the viewport gets the UCS of the world with it
            (when *command-ucs*
              (funcall (gethash "UCS" *cador-commands*) host (list "_W"))
              (%follow-ucs host))))))))

(defun %setup-align (host)
  (loop
    (let ((key (nth-value 1 (%answer-menu '(:angled "a" "angled") '(:horizontal "h" "horizontal") '(:vertical "v" "vertical")
                                          '(:rotate "r" "rotate") '(:undo "u" "undo")))))
      (unless (or (member key '(nil :undo)) (%last-viewport host))
        (%command-notice host "MVSETUP needs a viewport to align")
        (throw 'setup-ends nil))
      (case key
        ((nil) (return))
        (:undo (%take-step-back))
        (:rotate (%rotate-view host))
        (t (%align-with-other host key)))))
  (%onto-sheet host))

(defun %answer-menu (&rest options) (apply #'%answer '() options))

(defun %setup-scale (host)
  "Give viewports a scale: so many units of the sheet for so many of the model, the same for all or one after the other."
  (let ((viewports (remove-if-not (lambda (entity) (and (equalp "VIEWPORT" (%data-type-string (entity-handle-data entity))) (not (%sheet-p entity))))
                                  (%answer-selection host))))
    (flet ((ask ()
             (flet ((units () (let ((number (%answer '(:number)))) (or number 1.0d0))))
               (let* ((sheet (units)) (model (units)))
                 (unless (and (plusp sheet) (plusp model)) (%note-refused-input "a scale of ~A to ~A, for MVSETUP" sheet model))
                 (unless (plusp sheet) (throw 'setup-ends nil))
                 (/ model sheet))))
           (put (viewport scale)
             ;; BricsCAD makes the height of the view 0 for no units of the model
             (when (plusp scale)
               (destructuring-bind (centre height twist) (%view-of viewport)
                 (declare (ignore height))
                 (%put-view viewport centre (* scale (%num (%entity-group-value viewport 41))) twist)))))
      (cond ((%input-ended-early-p) (throw 'no-more-answers nil))
            ((null viewports) (%command-notice host "no viewport is selected"))
            (t (let ((alone (and (rest viewports) (eq :interactive (nth-value 1 (%answer-menu '(:uniform "u" "uniform") '(:interactive "i" "interactive")))))))
                 (%note-views viewports)
                 (if alone
                     (dolist (viewport viewports)
                       (%into-viewport host viewport)
                       (put viewport (ask)))
                     (progn (%into-viewport host (first viewports))
                            (let ((scale (ask))) (dolist (viewport viewports) (put viewport scale)))))
                 (%onto-sheet host)))))))

(defun %setup-delete (host)
  (let ((entities (%answer-selection host)))
    (when (%input-ended-early-p) (throw 'no-more-answers nil))
    (when entities
      (%note-erased-entities host entities)
      (let ((handles (cador-oops-handles host)))
        (push (lambda () (setf (cador-oops-handles host) handles) (%cmd-oops host '())) *setup-steps*))
      (dolist (entity entities) (%erase-entity-and-run host entity)))))

(defparameter *engineering-looks*
  (list '((0 -1 0) 0 0) '((1 0 0) 1 0) '((0 0 1) 0 1) '((0.6124d0 -0.6124d0 0.5d0) 1 1))
  "The views of MVSETUP's standard engineering layout: direction, column, row. The front, the right side, the top and one from the south-east.")

(defun %setup-viewports (host kind)
  "Fill a rectangle of the sheet with one viewport, with the four of *ENGINEERING-LOOKS*, or with rows of them."
  (let* ((one (%answer-point)) (other (%answer-point)) (columns (if (eql 2 kind) 2 1)) (rows columns) (dx 0) (dy 0) (made '()))
    (flet ((pieces () (loop (let ((number (%answer '(:number))))
                              (cond ((null number) (return 1))
                                    ((and (<= 1 number) (= number (round number))) (return (round number)))
                                    (t (%note-refused-input "~A, for the viewports of a row of MVSETUP" number)))))))
      (when (eql 3 kind) (setf columns (pieces) rows (pieces)))
      (unless (eql 1 kind) (setf dx (%answer-distance 0) dy (%answer-distance dx))))
    (let ((width (/ (- (abs (- (first other) (first one))) (* dx (1- columns))) columns))
          (height (/ (- (abs (- (second other) (second one))) (* dy (1- rows))) rows)))
      (unless (and (plusp width) (plusp height))
        (%note-refused-input "viewports without a size, for MVSETUP")
        (throw 'setup-ends nil))
      (dotimes (row rows)
        (dotimes (column columns)
          (let ((look (and (eql 2 kind) (list '(0 0 0) (first (find (list column row) *engineering-looks* :key #'rest :test #'equal)) 0))))
            (multiple-value-bind (centre view-height look) (%fitted-view host width height look)
              (push (%add-sheet-viewport host (list (+ (min (first one) (first other)) (* column (+ width dx)) (/ width 2))
                                                    (+ (min (second one) (second other)) (* row (+ height dy)) (/ height 2)) 0.0d0)
                                         width height centre view-height look)
                    made)))))
      (%onto-sheet host)
      (push (lambda () (dolist (viewport made) (when viewport (%erase-entity-and-run host viewport)))) *setup-steps*))))

(defun %setup-create (host)
  (loop
    (case (nth-value 1 (%answer-menu '(:delete "d" "delete") '(:create "c" "create") '(:undo "u" "undo")))
      (:delete (%setup-delete host))
      (:undo (%take-step-back))
      (t (let ((kind (loop (let ((number (or (%answer '(:number)) 0)))
                             (if (member number '(0 1 2 3) :test #'=) (return (round number)) (%note-refused-input "~A, for MVSETUP: 0 to 3" number))))))
           (unless (eql 0 kind) (%setup-viewports host kind)))
         (return)))))

(defun %setup-sheet-of-model (host)
  "The old way, in the model: the limits, and a rectangle around them, of a sheet at a scale."
  (flet ((size () (loop (let ((number (%answer '(:number))))
                          (if (and number (plusp number)) (return number) (%note-refused-input "~A, for a size of MVSETUP" (or number "RETURN")))))))
    (let* ((units (loop (let ((key (nth-value 1 (%answer-menu '(1 "s" "scientific") '(2 "d" "decimal") '(3 "e" "engineering") '(4 "a" "architectural")
                                                              '(:metric "m" "metric")))))
                          (if key (return key) (%note-refused-input "RETURN, for the units of MVSETUP")))))
           (scale (size)) (width (* scale (size))) (height (* scale (size))))
      (host-setvar host "LUNITS" (if (eq :metric units) 2 units))
      (host-setvar host "LIMMIN" (list 0.0d0 0.0d0))
      (host-setvar host "LIMMAX" (list (%num width) (%num height)))
      (%command-entity host (%pline-data host (loop for (x y) in (list (list 0 0) (list width 0) (list width height) (list 0 height))
                                                    collect (make-pline-vertex :point (list (%num x) (%num y)) :from-width 0.0d0 :to-width 0.0d0))
                                         t 0.0d0 0.0d0))
      (%cmd-zoom host (list "_A")))))

(defun %cmd-mvsetup (host tokens)
  "MVSETUP: on a sheet Align, Create, Scale viewports and Undo, again and again until RETURN; in the model it first asks whether to go to the
sheet."
  (let ((*answers* tokens) (*setup-steps* '()))
    (catch 'no-more-answers
      (catch 'setup-ends
        (when (eql 1 (cador-tilemode host))
          (if (%answer-yes-p t)
              (host-setvar host "TILEMODE" 0)
              (progn (%setup-sheet-of-model host) (throw 'setup-ends nil))))
        (%with-layout-kept (host)
          (catch 'setup-ends
            (%onto-sheet host)
            (loop
              (case (nth-value 1 (%answer-menu '(:align "a" "align") '(:create "c" "create") '(:scale "s" "scale") '(:undo "u" "undo")))
                ((nil) (return))
                (:align (%setup-align host))
                (:create (%setup-create host))
                (:scale (%setup-scale host))
                (:undo (%take-step-back))))))))
    *answers*))

(define-cador-command "ALIGNSPACE" '%cmd-alignspace)
(define-cador-command "MVSETUP" '%cmd-mvsetup)
