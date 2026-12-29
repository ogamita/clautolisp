(in-package #:clautolisp.cador)

;;;; -VIEW and REVERSE. As BricsCAD V26 answered on 2026-12-24
;;;; (probes/sunset/probe-dimension-commands.lsp and -2).

(defparameter *orthographic-views*
  '(((0 0 1) "top" "t") ((0 0 -1) "bottom" "b") ((0 -1 0) "front" "f") ((0 1 0) "back" "ba")
    ((-1 0 0) "left" "l") ((1 0 0) "right" "r"))
  "(VIEWDIR NAME ABBREVIATION); -VIEW takes the names, its option Orthographic the abbreviations too.")

(defparameter *isometric-views*
  '(((-1 -1 1) "swiso") ((1 -1 1) "seiso") ((1 1 1) "neiso") ((-1 1 1) "nwiso")))

(defun %view-direction (token views)
  (first (find-if (lambda (view) (apply #'%command-option-p token (rest view))) views)))

(defun %save-view (host name centre height width &optional window-p)
  "Make the view NAME, or give it these CENTRE, HEIGHT and WIDTH; WINDOW-P when two points gave them."
  (let ((groups (list (cons 40 height) (cons 10 centre) (cons 41 width)
                      (cons 11 (%3d (host-getvar host "VIEWDIR")))
                      (cons 12 (%3d (host-getvar host "TARGET")))
                      (cons 42 (%num (host-getvar host "LENSLENGTH")))
                      (cons 43 0.0d0) (cons 44 0.0d0)
                      (cons 50 (%num (host-getvar host "VIEWTWIST"))) (cons 71 0)
                      ;; AutoCAD: no UCS icon in the view of a window
                      (cons 72 (if (and window-p (eq (%current-product) :autocad)) 0 1))))
        (record (cador-find-table-record host :view name)))
    (if record
        (loop for (code . value) in groups do (%set-table-record-group host :view name code value))
        (cador-add-table-record
         host (make-symbol-table-record
               :kind :view :name name
               :data (append (list (cons 0 "VIEW") (cons 2 name) (cons 70 0)) groups
                             ;; those of the UCS; ENTGET adds them on AutoCAD
                             (unless (eq (%current-product) :autocad)
                               (list (list 110 0.0d0 0.0d0 0.0d0) (list 111 1.0d0 0.0d0 0.0d0)
                                     (list 112 0.0d0 1.0d0 0.0d0) (cons 79 0) (cons 79 0) (cons 146 0)))))))))

(defun %restore-view (host name)
  "Show the view NAME, whole in the window."
  (let ((data (symbol-table-record-data (cador-find-table-record host :view name))))
    (flet ((number (code) (%num (or (cdr (assoc code data)) 0))))
      (funcall '%put-view-variable host "VIEWDIR" (%3d (or (cdr (assoc 11 data)) '(0 0 1))))
      (funcall '%put-view-variable host "VIEWTWIST" (number 50))
      (%set-view host (%flat (cdr (assoc 10 data))) (max (number 40) (/ (number 41) *zoom-aspect*))))))

(defun %cmd-view (host tokens)
  "-VIEW: Save and Window with a name, Restore, Delete with names, Orthographic, or the name of a
standard view."
  (with-answers (tokens)
    (flet ((look-from (direction)
             (funcall '%put-view-variable host "VIEWDIR" (%3d direction))
             (funcall '%put-view-variable host "VIEWTWIST" 0.0d0)))
      (let ((option (answer (lambda (token)
                              (cond ((%command-option-p token "s" "save") :save)
                                    ((%command-option-p token "w" "window") :window)
                                    ((%command-option-p token "r" "restore") :restore)
                                    ((%command-option-p token "d" "delete") :delete)
                                    ((%command-option-p token "o" "orthographic") :orthographic)
                                    ((string= token "?") :list)
                                    ((%view-direction token (append (mapcar #'butlast *orthographic-views*)
                                                                    *isometric-views*))))))))
        (case option
          ((nil))
          (:save (let ((name (answer #'%answer-text)))
                   (when name
                     (multiple-value-bind (centre height) (%view host)
                       (%save-view host name centre height (* height *zoom-aspect*))))))
          (:window (let* ((name (answer #'%answer-text))
                          (from (and name (answer #'%command-token-point)))
                          (to (and from (answer #'%command-token-point))))
                     (when to
                       (%save-view host name (%flat (%v* 0.5d0 (%v+ from to)))
                                   (abs (- (second to) (second from))) (abs (- (first to) (first from))) t))))
          (:restore (let ((name (answer (lambda (token) (and (cador-find-table-record host :view token) token)))))
                      (when name (%restore-view host name))))
          (:delete (let ((names (answer #'%answer-text)))
                     (when names
                       (dolist (view (%table-names-sorted host :view))
                         (when (some (lambda (pattern) (simple-wildcard-match-p view pattern))
                                     (%split-string-on #\, names))
                           (remhash (symbol-table-record-name (cador-find-table-record host :view view))
                                    (cador-table host :view)))))))
          (:orthographic (let ((direction (answer (lambda (token) (%view-direction token *orthographic-views*)))))
                           (when direction (look-from direction))))
          (:list (funcall '%list-views host (answer #'%answer-text)))
          (t (look-from option))))))
  tokens)

(defun %cmd-reverse (host tokens)
  "REVERSE: lines, polylines and splines go the other way round; the others stay."
  (multiple-value-bind (entities tokens) (%command-selection host tokens)
    (dolist (entity entities)
      (when (member (entity-handle-kind entity) '(:line :spline :lwpolyline :polyline))
        (%note-entity-modified entity))
      (case (entity-handle-kind entity)
        (:line (let ((from (%entity-group-value entity 10)) (to (%entity-group-value entity 11)))
                 (%entity-set-group entity 10 (copy-list to))
                 (%entity-set-group entity 11 (copy-list from))))
        (:spline (%spline-reverse entity))
        ((:lwpolyline :polyline)
         (when (%pedit-class entity) (%pedit-reverse host entity)))))
    tokens))

(defun %look-along (host direction twist)
  "Look from DIRECTION with TWIST, at the whole drawing, without perspective. BricsCAD puts the target back in the origin, AutoCAD
takes the clipping planes away (probe-dview, 2026-12-27)."
  (let ((mode (host-getvar host "VIEWMODE")) (bricscad (%command-bricscad-p)))
    (when (logtest 23 mode)
      (funcall '%put-view-variable host "VIEWMODE" (logandc2 mode (if bricscad 1 23))))
    (if bricscad
        (funcall '%put-view-variable host "TARGET" (list 0d0 0d0 0d0))
        (dolist (name '("FRONTZ" "BACKZ"))
          (unless (zerop (host-getvar host name)) (funcall '%put-view-variable host name 0d0)))))
  (funcall '%put-view-variable host "VIEWDIR" (%3d direction))
  (funcall '%put-view-variable host "VIEWTWIST" twist)
  (%zoom-extents host))

(defun %cmd-vpoint (host tokens)
  "VPOINT: the direction, a point, or Rotate with the angle in the plane XY and that from it. It is one of the world, unless
WORLDVIEW is 0 (probe-solid-profiles-2, 2026-12-27)."
  (let ((token (and tokens (not (%note-input-end (first tokens))) (pop tokens)))
        (*command-ucs* (if (eql 0 (%sysvar-value host "WORLDVIEW" 1)) *command-ucs* nil)))
    (cond ((null token))
          ((%command-option-p token "r" "rotate")
           (let ((turn (%command-token-number (pop tokens))) (rise (%command-token-number (pop tokens))))
             (when (and turn rise)
               (let ((turn (* turn (/ pi 180))) (rise (* rise (/ pi 180))))
                 (%look-along host (list (* (cos turn) (cos rise)) (* (sin turn) (cos rise)) (sin rise)) 0.0d0)))))
          (t (let ((point (%command-token-point token)))
               (when point (%look-along host point 0.0d0)))))
    tokens))

(defun %look-from-above (host frame)
  "The plan view of the UCS FRAME, (ORIGIN X Y)."
  (destructuring-bind (origin x y) frame
    (declare (ignore origin))
    (let* ((normal (%cross-product x y))
           ;; the X axis of a view without twist
           (across (if (< (abs (- 1 (abs (third normal)))) 1d-10)
                       '(1d0 0d0 0d0)
                       (%vunit (%cross-product '(0d0 0d0 1d0) normal))))
           (twist (- (atan (%dot-product x (%cross-product normal across)) (%dot-product x across)))))
      (%look-along host normal (if (< (abs twist) 1d-12) 0.0d0 (mod twist (* 2 pi)))))))

(defun %cmd-plan (host tokens)
  "PLAN: the plan view of the Current UCS, which RETURN means, of a Ucs with a name, or of the World. The view of a locked viewport stays."
  (let ((option (and tokens (not (%note-input-end (first tokens))) (pop tokens)))
        (viewport (%current-view-viewport host)))
    (cond ((null option))
          ((and viewport (logtest #x4000 (or (%entity-group-value viewport 90) 0)))
           (when (%command-option-p option "u" "ucs") (pop tokens)))
          ((or (equal option "") (%command-option-p option "c" "current")) (%look-from-above host (%ucs-frame host)))
          ((%command-option-p option "w" "world") (%look-from-above host '((0d0 0d0 0d0) (1d0 0d0 0d0) (0d0 1d0 0d0))))
          ((%command-option-p option "u" "ucs")
           (loop for name = (and tokens (%text-token (first tokens)) (pop tokens))
                 while name
                 do (when (cador-find-table-record host :ucs name)
                      (%look-from-above host (mapcar #'%3d (multiple-value-list (%ucs-axes host name))))
                      (return))
                    (%note-refused-input "~A, no UCS of the drawing" name))))
    tokens))

(define-cador-command "-VIEW" '%cmd-view)
(define-cador-command '("VPOINT" "-VPOINT") '%cmd-vpoint)
(define-cador-command "PLAN" '%cmd-plan)
(define-cador-command '("LAYOUT" "-LAYOUT") '%cmd-layout)
(define-cador-command "REVERSE" '%cmd-reverse)
