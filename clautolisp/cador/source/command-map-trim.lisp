;;;; command-map-trim.lisp -- MAPTRIM and DIMSTYLESET of BricsCAD; NCOPY, VIEWGO and BREP of AutoCAD.
;;;; Measured in AutoCAD 2022, BricsCAD V25 and V27: probes/sunset/probe-trim-commands.lsp and -2.lsp.

(in-package #:clautolisp.cador)

;;; --- MAPTRIM ------------------------------------------------------------------------------------------------------

(defun %at-place (form place)
  "The 2D point at PLACE, a number as in command-trim.lisp, on the curve FORM."
  (flet ((group (code) (%entity-group-value form code)))
    (let ((point
            (ecase (entity-handle-kind form)
              (:line (%between-points (%xy (group 10)) (%xy (group 11)) place))
              ((:ray :xline) (%v+ (%xy (group 10)) (%v* place (%xy (group 11)))))
              ((:arc :circle)
               (let ((angle (+ place (if (eq :arc (entity-handle-kind form)) (%num (group 50)) 0))) (radius (%num (group 40))))
                 (%v+ (%xy (group 10)) (list (* radius (cos angle)) (* radius (sin angle))))))
              (:ellipse
               (let* ((major (%3d (group 11))) (angle (+ place (%ellipse-angles form)))
                      (minor (%v* (%num (group 40)) (%cross-product (%vunit (%3d (or (group 210) '(0 0 1)))) major))))
                 (%xy (%v+ (%3d (group 10)) (%v+ (%v* (cos angle) major) (%v* (sin angle) minor))))))
              (:lwpolyline
               (let* ((spans (%spans-of form)) (index (min (floor place) (1- (length spans)))))
                 (%point-of-span (aref spans index) (- place index))))
              (:spline (%xy (%spline-point (%spline-form form) place))))))
      (if (%mirrored-p form) (list (- (first point)) (second point)) point))))

(defun %between-points (a b part) (%v+ a (%v* part (%v- b a))))

(defun %trim-outline (host entity)
  "The spans around the closed curve ENTITY, as in command-trim-hatch.lisp; NIL when it is none."
  (let ((form (%cut-form host entity)))
    (multiple-value-bind (low high closed) (%path-range form)
      (cond
        ((eq :none closed) nil)
        ((and (eq :lwpolyline (entity-handle-kind form)) closed (not (%mirrored-p form))) (coerce (%spans-of form) 'list))
        ((and low high (or closed (and (eq :spline (entity-handle-kind form)) (%spline-closed-p (%spline-form form)))))
         (let ((points (loop for place in (if (eq :lwpolyline (entity-handle-kind form))
                                              (loop for i from 0 below (* 64 high) collect (/ i 64))
                                              (%samples low high 720))
                             collect (%at-place form place))))
           (loop for (a b) on points collect (list nil a (or b (first points)) 0.0d0))))))))

(defun %outline-side (outline point)
  "Where POINT is: :INSIDE the OUTLINE, :OUTSIDE or :ON it."
  (cond ((some (lambda (span) (< (nth-value 1 (%place-on-span span point)) 1d-6)) outline) :on)
        ((%inside-loops-p (list outline) point) :inside)
        (t :outside)))

(defun %trim-places (host entity form boundary)
  "The places where ENTITY meets BOUNDARY, without its ends, in order."
  (multiple-value-bind (low high closed) (%path-range form)
    (sort (remove-duplicates
           (loop for point in (%meeting-points host entity (list boundary) nil)
                 for place = (%place-of form point)
                 when (or closed (and (or (null low) (< (+ low 1d-9) place)) (or (null high) (< place (- high 1d-9)))))
                   collect place)
           :test (lambda (a b) (< (abs (- a b)) 1d-9)))
          #'<)))

(defun %pieces-that-stay (form places side outline)
  "(values STATE PIECES) of FORM, which touches the boundary at PLACES: :CUT and the pieces (FROM TO) that stay; :WHOLE when it is
not cut; :GONE when all of it is on SIDE; :STUCK when all would go, but it touches the boundary. As in BricsCAD each touch cuts, and
what lies on the boundary goes from both sides."
  (multiple-value-bind (low high closed) (%path-range form)
    (let* ((cuts (if (and closed (null (rest places))) '() places)) (around (and closed cuts))
           (ends (if around (append cuts (list (+ high (first cuts)))) (append (list low) cuts (list high))))
           (on nil)
           (pieces (loop for (from . (to . more)) on ends
                         for middle = (cond ((and from to) (/ (+ from to) 2)) (from (+ from 1)) (to (- to 1)) (t 0))
                         for where = (%outline-side outline (%at-place form (if around (mod middle high) middle)))
                         when (eq :on where) do (setf on t)
                         unless (or (eq :on where) (eq side where))
                           collect (list from to)
                         while more)))
      (cond ((null pieces) (if (or places on) :stuck :gone))
            ((null cuts) :whole)
            (t (values :cut pieces))))))

(defun %map-trim (host entity boundary outline side delete)
  "Take what of ENTITY is on SIDE of BOUNDARY away. DELETE takes one away that crosses it and cannot be cut."
  (let ((form (%cut-form host entity)) (*cutting-curves* (%curves-that-cut host entity (list boundary))))
    (multiple-value-bind (state pieces)
        (if (eq :none (nth-value 2 (%path-range form)))
            (let ((box (%sides-of-box host entity outline))) (cond ((eq side box) :gone) ((eq :both box) :stuck) (t :whole)))
            (%pieces-that-stay form (%trim-places host entity form boundary) side outline))
      (case state
        (:gone (%erase-entity-and-run host entity))
        (:stuck (when delete (%erase-entity-and-run host entity)))
        (:cut (loop for (from to) in (rest pieces)
                    do (let ((new (%clone-entity-with-run host entity))) (%put-part host new new from to)))
         (%put-part host entity entity (first (first pieces)) (second (first pieces))))))))

(defun %sides-of-box (host entity outline)
  "The side of BOUNDARY on which the box around ENTITY is, or :BOTH."
  (destructuring-bind (&optional low high) (%entity-bounding-box host entity)
    (if (null low)
        :on
        (let* ((corners (list (%xy low) (list (first high) (second low)) (%xy high) (list (first low) (second high))))
               (sides (remove :on (remove-duplicates (mapcar (lambda (corner) (%outline-side outline corner)) corners))))
               (frame (loop for (a b) on corners collect (list nil a (or b (first corners)) 0.0d0))))
          (cond ((every (lambda (corner) (< (%distance-2d corner (first corners)) 1d-9)) corners) (or (first sides) :on))
                ((or (rest sides)
                     ;; the boundary goes through the box, or is in it
                     (loop for one in outline thereis (loop for side in frame thereis (%crosses-inside-p one side)))
                     (and (eq :outside (first sides)) (eq :inside (%outline-side frame (second (first outline))))))
                 (%report-edit-option "MAPTRIM of an entity that cannot be cut" "an unknown command" "Ignore or Delete")
                 :both)
                (t (or (first sides) :on)))))))

(defun %crosses-inside-p (one other)
  "Whether two spans meet at another place than an end."
  (some (lambda (point) (notany (lambda (end) (< (%distance-2d point end) 1d-6))
                                (list (second one) (third one) (second other) (third other))))
        (%spans-meet one other)))

(defun %answer-boundary (host)
  "(values ENTITY OUTLINE): the closed curve that MAPTRIM cuts at, picked, or defined by points, which leaves nothing."
  (when (and (%command-option-p (first *answers*) "d" "define") (not (%take-pick host *answers*)))
    (pop *answers*)
    (let ((points '()))
      (loop
        (multiple-value-bind (point key) (%answer '(:point) '(:undo "u" "undo"))
          (cond (point (push (%xy point) points)) ((eq :undo key) (pop points)) (t (return)))))
      (unless (<= 3 (length points)) (throw 'no-more-answers t))
      (let ((made (make-entity-handle
                   :id "0" :kind :lwpolyline
                   :data (list* '(0 . "LWPOLYLINE") (cons 90 (length points)) '(70 . 1) '(38 . 0.0d0)
                                (loop for point in (reverse points) append (list (cons 10 point) (cons 42 0.0d0)))))))
        (return-from %answer-boundary (values made (%trim-outline host made))))))
  (let* ((entity (%next-pick host #'identity)) (outline (%trim-outline host entity)))
    (unless outline
      (%command-notice host "MAPTRIM: the boundary is not closed")
      (throw 'no-more-answers t))
    (values entity outline)))

(defun %cmd-maptrim (host tokens)
  "MAPTRIM: a closed curve, or Define and points; the entities, or Automatic or RETURN for all; the side, Inside or
Outside, that goes; Ignore or Delete, for what crosses the boundary and cannot be cut."
  (let ((*answers* tokens))
    (catch 'no-more-answers
      (multiple-value-bind (boundary outline) (%answer-boundary host)
        (let* ((entities (if (or (equal "" (first *answers*)) (%command-option-p (first *answers*) "a" "automatic"))
                             (progn (pop *answers*) (%entities-of-space host))
                             (%answer-selection host)))
               (side (if (eq :inside (nth-value 1 (%answer '() '(:inside "i" "inside") '(:outside "o" "outside")))) :inside :outside))
               (delete (eq :delete (nth-value 1 (%answer '() '(:ignore "i" "ignore") '(:delete "d" "delete"))))))
          (dolist (entity entities)
            (unless (or (equal (entity-handle-id entity) (entity-handle-id boundary)) (%on-locked-layer-p host entity)
                        (equal "VIEWPORT" (%entity-type entity)))
              (%map-trim host entity boundary outline side delete))))))
    *answers*))

(defun %cmd-dimstyleset (host tokens)
  "DIMSTYLESET tells the name of the current dimension style."
  (%say "Current dimension style: ~A" (%com-string (%sysvar-value host "DIMSTYLE" "")))
  tokens)

;;; --- NCOPY --------------------------------------------------------------------------------------------------------

(defun %nested-pick (host token)
  "(PART . INSERTS), the innermost first, that the point TOKEN hits; NIL when it hits nothing."
  (multiple-value-bind (entity point) (%take-pick-as-given host (list token))
    (when (and entity point)
      (if (eq :insert (entity-handle-kind entity))
          (multiple-value-bind (distance part inserts) (%nested-part host entity point)
            (and distance (cons part (if (eq :attrib (entity-handle-kind part)) (list :attribute) inserts))))
          (list entity)))))

(defun %copy-of-nested (host nested vector)
  "A copy of the part NESTED of a block, where it is seen, moved by VECTOR. It keeps its layer and what it has by block."
  (destructuring-bind (part . inserts) nested
    (let ((new part) (between '()))
      (if (or (null inserts) (eq :attribute (first inserts)))
          (%copy-moved host part (apply #'%translation vector) :in-command t)
          (progn
            (dolist (insert inserts)
              (multiple-value-bind (motion similar) (%insert-motion host (entity-handle-data insert))
                (setf new (%exploded-part host insert new motion similar t))
                (push new between)))
            (%move-entity host new (apply #'%translation vector))
            (dolist (one (rest between)) (%erase-entity-and-run host one))
            new)))))

(defvar *nested-copy-step* '(0.0d0 0.0d0 0.0d0) "The last displacement of NCOPY, which RETURN gives.")

(defun %cmd-ncopy (host tokens)
  "NCOPY: points on parts of blocks, or on entities; Settings (Insert, Bind); then as COPY: Displacement, Multiple, a base point and
a second one, or Array."
  (let ((*answers* tokens) (picked '()) (step *nested-copy-step*) (steps '()))
    (catch 'no-more-answers
      (loop
        (let ((token (first *answers*)))
          (cond
            ((or (null token) (%note-input-end token)) (setf *answers* '()) (throw 'no-more-answers t))
            ((equal "" token) (pop *answers*) (return))
            ((and (%command-option-p token "s" "settings") (not (%command-token-point token)))
             (pop *answers*)
             (%answer '() '(:insert "i" "insert") '(:bind "b" "bind")))
            (t (pop *answers*)
               (let ((nested (%nested-pick host token)))
                 (cond (nested (pushnew nested picked :test #'equal))
                       ;; a whole insert ends it
                       ((%take-pick host (list token)) (when (null picked) (return)))))))))
      (when (null picked)
        (%command-notice host "NCOPY: no valid objects are selected")
        (throw 'no-more-answers t))
      (setf picked (nreverse picked))
      (flet ((copy (vector) (setf step vector) (loop for nested in picked collect (%copy-of-nested host nested vector)))
             (undo () (dolist (new (pop steps)) (%erase-entity-and-run host new)))
             (displacement ()
               (let ((point (%answer '(:point)))) (if point (%v- (%3d point) (%ucs-origin)) step))))
        (let ((multiple nil) (base nil))
          (loop until base
                do (multiple-value-bind (point key) (%answer '(:point) '(:displacement "d" "displacement") '(:multiple "m" "multiple"))
                     (cond (point (setf base (%3d point)))
                           ((eq :multiple key) (setf multiple t))
                           (t (copy (displacement)) (throw 'no-more-answers t)))))
          (loop
            (multiple-value-bind (point key)
                (%answer '(:point) '(:array "a" "array") '(:undo "u" "undo") '(:exit "e" "exit"))
              (cond
                (point (push (copy (%v- (%3d point) base)) steps))
                ((eq :undo key) (undo))
                ((eq :array key)
                 (let* ((count (max 2 (or (%answer '(:count)) 2))) (fit nil)
                        (to (loop (multiple-value-bind (point key) (%answer '(:point) '(:fit "f" "fit"))
                                    (cond (point (return (%3d point))) ((eq :fit key) (setf fit t))))))
                        (vector (%v* (/ 1 (if fit (1- count) 1)) (%v- to base))))
                   (push (loop for i from 1 below count append (copy (%v* i vector))) steps)
                   (setf step vector)))
                (t (when (and (null steps) (null key)) (copy (%v- base (%ucs-origin)))) (return))))
            (unless (or multiple (null steps)) (return))))))
    (unless (%input-ended-early-p) (setf *nested-copy-step* step))
    *answers*))

(defun %ucs-origin () (if *command-ucs* (first *command-ucs*) (list 0.0d0 0.0d0 0.0d0)))

;;; --- VIEWGO and BREP ----------------------------------------------------------------------------------------------

(defun %cmd-viewgo (host tokens)
  "VIEWGO: the name of a view, which is shown."
  (let ((name (pop tokens)))
    (when (stringp name)
      (if (cador-find-table-record host :view name)
          (%restore-view host name)
          (%command-notice host "VIEWGO: the view ~S is not found" name)))
    tokens))

(defun %cmd-brep (host tokens)
  "BREP: solids and surfaces, which forget how they were made; nothing here remembers it."
  (nth-value 1 (%command-selection host tokens)))

(define-cador-command "MAPTRIM" '%cmd-maptrim)
(define-cador-command "DIMSTYLESET" '%cmd-dimstyleset)
(define-cador-command "DIMLEADER" '%cmd-leader)
(define-cador-command "NCOPY" '%cmd-ncopy)
(define-cador-command "VIEWGO" '%cmd-viewgo)
(define-cador-command "BREP" '%cmd-brep)
