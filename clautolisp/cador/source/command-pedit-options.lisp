;;;; command-pedit-options.lisp -- the command PEDIT: its loop, with Multiple, Join over gaps, Undo and
;;;; Edit vertex. What the other options do is in command-pedit.lisp.
;;;; Measured 2026-12-24 in AutoCAD 2022, BricsCAD V25.2 and V27: probes/sunset/probe-pedit-options.lsp.

(in-package #:clautolisp.cador)

;;; --- Undo ---------------------------------------------------------------------------------------------

(defun %pedit-state (host entities)
  "A function that brings ENTITIES back to what they are now, and takes out what is made after now."
  (let ((before (first (cador-creation-order host)))
        (states (loop for entity in entities
                      append (loop for part in (cons entity (%entity-parts host entity))
                                   collect (list part (entity-handle-kind part) (copy-tree (entity-handle-data part))
                                                 (entity-handle-deleted-p part))))))
    (lambda ()
      (loop for handle in (cador-creation-order host)
            until (equal handle before)
            do (let ((entity (cador-find-entity-by-handle host handle)))
                 (when entity (setf (entity-handle-deleted-p entity) t))))
      (loop for (part kind data deleted) in states
            do (setf (entity-handle-kind part) kind (entity-handle-data part) data
                     (entity-handle-deleted-p part) deleted)))))

;;; --- Join of several polylines, over gaps -----------------------------------------------------------------

(defun %turned-vertices (vertices)
  "VERTICES, as in command-pedit.lisp, the other way round; the last has no width of its own."
  (append (butlast (%reversed-segments vertices)) (list (list (first (first vertices)) 0.0d0 0.0d0 0.0d0))))

(defun %linked-vertices (left right fuzz type)
  "LEFT, then RIGHT, whose start is within FUZZ from the end of LEFT, or NIL. TYPE is how a gap goes: :EXTEND
makes the segments beside it longer or shorter, up to where they meet; :ADD puts one in; :BOTH does what it can."
  (let* ((end (car (last left))) (start (first right)) (before (car (last left 2)))
         (gap (%distance-2d (first end) (first start))))
    (flet ((merged (point)
             (append (butlast left) (list (cons point (rest start))) (rest right))))
      (cond ((< gap 1d-10) (merged (first end)))
            ((< fuzz gap) nil)
            (t (let ((x (and (member type '(:extend :both)) (rest left) (rest right)
                             (zerop (fourth before)) (zerop (fourth start))
                             (%line-intersection-point (first before) (first end) (first start) (first (second right))))))
                 (cond (x (merged x))
                       ((eq type :extend) nil)
                       (t (append (butlast left)
                                  (list (list (first end) (third before) (second start) 0.0d0))
                                  right)))))))))

(defun %nearest-link (one other fuzz type)
  "The vertices of ONE and OTHER as one polyline, by the ends that are the nearest, or NIL."
  (let ((best nil) (least nil))
    (flet ((try (gap function)
             (when (and (or (null least) (< gap (- least 1d-10))) (<= gap (max fuzz 1d-10)))
               (let ((linked (funcall function))) (when linked (setf best linked least gap)))))
           (start (vertices) (first (first vertices)))
           (end (vertices) (first (car (last vertices)))))
      (try (%distance-2d (end one) (start other)) (lambda () (%linked-vertices one other fuzz type)))
      (try (%distance-2d (end one) (end other)) (lambda () (%linked-vertices one (%turned-vertices other) fuzz type)))
      (try (%distance-2d (start one) (end other)) (lambda () (%linked-vertices other one fuzz type)))
      (try (%distance-2d (start one) (start other))
           (lambda () (%linked-vertices (%turned-vertices other) one fuzz type))))
    best))

(defun %join-polylines (host entities fuzz type)
  "Join those of the polylines ENTITIES that meet, or have FUZZ between them; the first of each run stays.
The value is those that are left."
  (let ((left (copy-list entities)) (kept '()))
    (flet ((joinable-p (entity)
             (and (member (%pedit-class entity) '(:lwpolyline :polyline-2d))
                  (not (logtest 1 (%group (entity-handle-data entity) 70 0)))
                  (not (%polyline-curve (entity-handle-data entity)))))
           (level-p (one other)
             (let ((one (entity-handle-data one)) (other (entity-handle-data other)))
               (and (< (abs (- (%pedit-elevation one) (%pedit-elevation other))) 1d-10)
                    (< (%vlen (%v- (%3d (%group one 210 '(0 0 1))) (%3d (%group other 210 '(0 0 1))))) 1d-10)))))
      (loop while left
            do (let ((entity (pop left)))
                 (push entity kept)
                 (when (joinable-p entity)
                   (let ((vertices (%pedit-vertices host entity)) (closed nil) (changed nil))
                     (loop
                       (let ((more nil))
                         (unless closed
                           (dolist (other left)
                             (when (and (joinable-p other) (level-p entity other)
                                        (setf more (%nearest-link vertices (%pedit-vertices host other) fuzz type)))
                               (%erase-entity-and-run host other)
                               (setf left (remove other left) vertices more changed t)
                               (return))))
                         (unless more (return))
                         (when (and (nthcdr 3 vertices)
                                    (< (%distance-2d (first (first vertices)) (first (car (last vertices)))) 1d-10))
                           (setf vertices (butlast vertices) closed t))))
                     (when changed (%make-light host entity vertices closed)))))))
    (nreverse kept)))

(defvar *pedit-join-type* :extend "The Jointype given last to PEDIT Multiple Join.")

(defun %pedit-join-many (host entities tokens)
  "Join of PEDIT Multiple: Jointype, then the fuzz distance. (values ENTITIES TOKENS)."
  (when (%command-option-p (first tokens) "j" "jointype")
    (pop tokens)
    (loop for (type . spellings) in '((:extend "e" "extend") (:add "a" "add") (:both "b" "both"))
          when (apply #'%command-option-p (first tokens) spellings)
            do (setf *pedit-join-type* type) (pop tokens) (return)))
  (multiple-value-bind (fuzz rest) (%take-length tokens)
    (cond (fuzz (setf tokens rest))
          ((equal "" (first tokens)) (pop tokens)))
    (values (%join-polylines host entities (or fuzz 0) *pedit-join-type*) tokens)))

;;; --- Edit vertex --------------------------------------------------------------------------------------------

(defun %pedit-vertex-loop (host entity tokens)
  "The options of Edit vertex until eXit, on a polyline without a curve. The value is the TOKENS left."
  (let* ((vertices (%pedit-vertices host entity)) (closed (logtest 1 (%group (entity-handle-data entity) 70 0)))
         (at 0) (from nil) (then nil) (tangents '()) (elevation (%pedit-elevation (entity-handle-data entity))))
    (labels ((store () (%make-light host entity vertices closed))
             (option-p (&rest spellings) (when (apply #'%command-option-p (first tokens) spellings) (pop tokens) t))
             (take-point () (let ((point (%command-token-point (first tokens)))) (when point (pop tokens) (%xy point))))
             (note (point) (setf *command-last-point* (append (%xy point) (list elevation))))
             (go-on ()
               ;; G after Straighten or Break
               (let ((low (min from at)) (high (max from at)))
                 (ecase then
                   (:straighten
                    (let ((first (copy-list (nth low vertices))))
                      (setf (fourth first) 0.0d0
                            vertices (append (subseq vertices 0 low) (list first)
                                             (nthcdr (if (= low high) (1+ low) high) vertices))
                            at low)
                      (store)))
                   (:break
                    (let ((before (subseq vertices 0 (1+ low))) (after (nthcdr high vertices)))
                      (when closed (setf after (append after (list (first vertices))) closed nil))
                      (when (rest after)
                        (cond ((rest before)
                               (let ((second (%clone-entity-with-run host entity)))
                                 (setf vertices before at (1- (length before)))
                                 (store)
                                 (%make-light host second after nil)))
                              (t (setf vertices after at 0) (store)))))))
                 (setf from nil then nil))))
      (loop
        (let ((token (first tokens)))
          (cond ((or (null tokens) (%note-input-end token)) (return))
                ((or (equal token "") (option-p "n" "next"))
                 (when (equal token "") (pop tokens))
                 (setf at (min (1+ at) (1- (length vertices)))))
                ((option-p "p" "previous") (setf at (max 0 (1- at))))
                ((option-p "x" "exit") (if then (setf from nil then nil) (return)))
                (then (if (option-p "g" "go") (go-on) (return)))
                ((option-p "s" "straighten") (setf from at then :straighten))
                ((option-p "b" "break") (setf from at then :break))
                ((option-p "m" "move")
                 (let ((point (take-point)))
                   (when point
                     (setf vertices (loop for vertex in vertices for i from 0
                                          collect (if (= i at) (cons point (rest vertex)) vertex)))
                     (store))))
                ((option-p "i" "insert")
                 (let ((point (take-point)))
                   (when point
                     (let ((width (third (nth at vertices))))
                       (setf vertices (append (subseq vertices 0 (1+ at)) (list (list point width width 0.0d0))
                                              (nthcdr (1+ at) vertices))
                             at (1+ at)))
                     (store))))
                ((option-p "w" "width")
                 (note (first (nth at vertices)))
                 (multiple-value-bind (start rest) (%take-length tokens)
                   (when start
                     (setf tokens rest)
                     (multiple-value-bind (end rest) (%take-length tokens)
                       (cond (end (setf tokens rest))
                             ((equal "" (first tokens))
                              (pop tokens)
                              (%report-edit-option "RETURN for the ending width of PEDIT Edit vertex"
                                                   "the starting width" "the width it had")
                              (when (%command-bricscad-p) (setf end (third (nth at vertices))))))
                       (setf vertices (loop for vertex in vertices for i from 0
                                            collect (if (= i at)
                                                        (list (first vertex) start (or end start) (fourth vertex))
                                                        vertex)))
                       (store)))))
                ((option-p "t" "tangent")
                 (note (first (nth at vertices)))
                 (let ((angle (%command-token-number (first tokens))) (toward (%command-token-point (first tokens))))
                   (when (or angle toward)
                     (pop tokens)
                     (%report-edit-option "PEDIT Edit vertex Tangent" "the polyline stays a light one, without the direction"
                                          "a polyline with vertices that have it")
                     (push (cons at (if angle (* angle (/ pi 180)) (%point-angle (first (nth at vertices)) toward)))
                           tangents))))
                ((option-p "r" "regen"))
                (t (return)))))
      (when (and tangents (%command-bricscad-p))
        (when (eq :lwpolyline (entity-handle-kind entity)) (%make-heavy host entity))
        (loop for vertex in (%own-vertices host entity) for i from 0
              for angle = (cdr (assoc i tangents))
              when angle
                do (setf (entity-handle-data vertex)
                         (%put-group (%put-flag (entity-handle-data vertex) 70 2 t) 50 (%num (mod angle (* 2 pi))))))))
    tokens))

;;; --- The command ----------------------------------------------------------------------------------------------

(defun %pedit-options (host entities tokens &optional multiple)
  "Do what TOKENS ask of the polylines ENTITIES, MULTIPLE when the option was given. The value is the tokens
after the end of the command."
  (let ((steps '()) (all entities))
    (flet ((each (function &optional flat)
             (dolist (entity entities)
               (unless (and flat (eq :polyline-3d (%pedit-class entity))) (funcall function entity)))))
      (loop
        (let ((token (first tokens)) (flat (notevery (lambda (entity) (eq :polyline-3d (%pedit-class entity))) entities)))
          (labels ((option-p (&rest spellings)
                     (when (apply #'%command-option-p token spellings) (pop tokens) t))
                   (change-p (&rest spellings)
                     ;; what follows can be taken back
                     (when (apply #'option-p spellings)
                       (let ((entities entities) (back (%pedit-state host all)))
                         (push (cons back entities) steps))
                       t)))
            (cond ((or (null tokens) (%note-input-end token)) (return))
                  ((or (equal token "") (option-p "x" "exit"))
                   (when (equal token "") (pop tokens))
                   (return))
                  ((and flat (change-p "w" "width"))
                   (let ((width (%command-token-number (pop tokens))))
                     (when width (each (lambda (entity) (%pedit-width host entity width)) t))))
                  ((change-p "c" "close") (each (lambda (entity) (%pedit-close host entity t))))
                  ((change-p "o" "open") (each (lambda (entity) (%pedit-close host entity nil))))
                  ((and flat (change-p "f" "fit")) (each (lambda (entity) (%pedit-curve host entity :fit)) t))
                  ((change-p "s" "spline")
                   (each (lambda (entity)
                           (%pedit-curve host entity (if (eql 5 (%sysvar-value host "SPLINETYPE" 6)) 2 3)))))
                  ((change-p "d" "decurve") (each (lambda (entity) (%pedit-curve host entity nil))))
                  ((and flat (change-p "l" "ltype" "ltype gen"))
                   (let ((on (pop tokens)))
                     (when (%command-option-p on "on" "off")
                       (each (lambda (entity)
                               (setf (entity-handle-data entity)
                                     (%put-flag (entity-handle-data entity) 70 128 (%command-option-p on "on"))))
                             t))))
                  ((change-p "r" "reverse") (each (lambda (entity) (%pedit-reverse host entity))))
                  ((and multiple (change-p "j" "join"))
                   (multiple-value-setq (entities tokens) (%pedit-join-many host entities tokens)))
                  ((and (not multiple) (option-p "j" "join"))
                   (multiple-value-bind (others rest) (%command-selection host tokens)
                     (setf tokens rest)
                     (push (cons (%pedit-state host (append all others)) entities) steps)
                     (%pedit-join host (first entities) others)))
                  ((and (not multiple) (change-p "e" "edit" "edit vertex"))
                   (let ((entity (first entities)))
                     (if (or (eq :polyline-3d (%pedit-class entity)) (%polyline-curve (entity-handle-data entity)))
                         (return)
                         (setf tokens (%pedit-vertex-loop host entity tokens)))))
                  ((option-p "u" "undo")
                   (when steps
                     (destructuring-bind (back . before) (pop steps) (funcall back) (setf entities before))
                     (when (and steps (%command-option-p (first tokens) "u" "undo"))
                       (%report-edit-option "PEDIT Undo a second time" "one more option is taken back" "nothing"))
                     (when (%command-bricscad-p) (setf steps '()))))
                  (t (return)))))))
    (dolist (entity entities)
      ;; AutoCAD: a 2D polyline without a curve is made light again
      (when (and (not (%bricscad-p))
                 (eq :polyline-2d (%pedit-class entity))
                 (null (%polyline-curve (entity-handle-data entity)))
                 (not (eql 0 (%sysvar-value host "PLINETYPE" 2))))
        (%make-light host entity (%pedit-vertices host entity)
                     (logtest 1 (%group (entity-handle-data entity) 70 0))))
      (%note-entity-modified entity))
    tokens))

(defun %polyline-of-circle (host circle)
  "The closed light polyline of CIRCLE, which is erased: two half circles, as BricsCAD makes them."
  (let* ((data (entity-handle-data circle)) (centre (%3d (%group data 10))) (radius (%num (%group data 40))))
    (prog1 (%command-entity
            host
            (%light-groups (append (%entity-head host "POLYLINE" "AcDb2dPolyline")
                                   (loop for code in *property-codes*
                                         for value = (%group data code)
                                         when value collect (cons code value))
                                   (list (cons 10 (list 0.0d0 0.0d0 (third centre)))
                                         (cons 210 (%3d (%group data 210 '(0.0d0 0.0d0 1.0d0))))))
                           (loop for side in '(1 -1)
                                 collect (list (list (+ (first centre) (* side radius)) (second centre)) 0.0d0 0.0d0 1.0d0))
                           t))
      (%erase-entity-and-run host circle))))

(defun %pedit-many (host tokens)
  "PEDIT Multiple: a selection, whether its lines and arcs become polylines, then the options."
  (multiple-value-bind (selected tokens) (%command-selection host tokens)
    (let* ((others (remove-if #'%pedit-class selected))
           (plain (remove-if-not (lambda (entity) (member (entity-handle-kind entity) (if (%command-bricscad-p) '(:line :arc :circle) '(:line :arc))))
                                 others))
           (asked (and plain (eql 0 (%sysvar-value host "PEDITACCEPT" 0))))
           (no (and asked (%command-option-p (first tokens) "n" "no"))))
      (when (or no (and asked (or (equal "" (first tokens)) (%command-option-p (first tokens) "y" "yes"))))
        (pop tokens))
      (when (find :circle others :key #'entity-handle-kind)
        (%report-edit-option "PEDIT Multiple of a circle" "it stays" "a closed polyline"))
      (let ((entities (loop for entity in selected
                            for polyline = (cond ((%pedit-class entity) entity)
                                                 ((and (member entity plain) (not no))
                                                  (let ((layer (%entity-group-value entity 8))
                                                        (new (if (eq :circle (entity-handle-kind entity))
                                                                 (%polyline-of-circle host entity)
                                                                 (%polyline-of-curve host entity))))
                                                    (when (and new layer) (%entity-set-group new 8 layer))
                                                    new)))
                            when polyline collect polyline)))
        (if entities
            (%pedit-options host entities tokens t)
            (%consume-through-return tokens))))))

(defun %cmd-pedit (host tokens) (funcall '%call-in-its-plane host "PEDIT" tokens '%pedit-objects))

(defun %pedit-objects (host tokens)
  (if (%command-option-p (first tokens) "m" "multiple")
      (%pedit-many host (rest tokens))
      (multiple-value-bind (entity pick rest) (%take-pick host tokens)
        (declare (ignore pick))
        (cond ((null entity) (%consume-through-return tokens))
              ((%pedit-class entity) (%pedit-options host (list entity) rest))
              (t (multiple-value-bind (new rest) (%pedit-turned-into-one host entity rest)
                   (if new (%pedit-options host (list new) rest) rest)))))))

(define-cador-command "PEDIT" '%cmd-pedit)
