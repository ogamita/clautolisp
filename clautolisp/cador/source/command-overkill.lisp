;;;; command-overkill.lisp -- the command -OVERKILL: equal objects, and lines, arcs and sides of polylines that lie on each other.
;;;;
;;;; Measured 2026-12-26 in AutoCAD 2022 (probes/sunset/probe-overkill.lsp and overkill-options.lsp, in the core console).
;;;; Of equal objects the first stays, or the one that a dimension, a hatch or a group knows. Then the lines, arcs and sides that
;;;; have the same support are taken in the order in which they begin: the first one takes those that lie on it, and is
;;;; lengthened to the end of those that go on from it. A polyline that loses a side in its middle becomes several.
;;;;
;;;; BricsCAD V25 and V27 (the same probes, with the options as they are at first): of those that begin together the first made
;;;; stays; closed outlines are equal whatever their first vertex and their way round; a lengthened side stays in its polyline,
;;;; or becomes a polyline; a donut becomes a circle; objects held by others are neither lengthened nor taken for lengthening.

(in-package #:clautolisp.cador)

(defstruct (overkill-answers (:conc-name ok-))
  "What -OVERKILL was told last. IGNORED is a key of *OVERKILL-PROPERTIES*, or :NONE or :ALL."
  (tolerance 1d-6) (ignored :none) (polylines t) (any-width nil) (break t) (overlaps t) (ends t) (associative t))

(defparameter *overkill-properties*
  '((:color "c" "color" (62 . 256) (420) (430)) (:layer "la" "layer" (8 . "0")) (:linetype "l" "ltype" (6 . "BYLAYER"))
    (:scale "s" "ltscale" (48 . 1)) (:weight "lw" "lweight" (370 . -1)) (:thickness "t" "thickness" (39 . 0))
    (:transparency "tr" "transparency" (440)) (:plot-style "st" "plotstyle" (380) (390)) (:material "m" "material" (347) (348)))
  "The properties that are compared: a key, how the option is written, and the groups with their defaults.")

;;; --- Equal objects ------------------------------------------------------------------------------------------------

(defun %overkill-value (value)
  "VALUE of a group in a form to compare with EQUAL."
  (cond ((realp value) (/ (round (* value 1d9)) 1d9))
        ((consp value) (mapcar #'%overkill-value value))
        (t (or (%com-string value) (princ-to-string value)))))

(defun %overkill-look (entity answers)
  "The properties of ENTITY that ANSWERS want compared, and where it is."
  (let ((data (entity-handle-data entity)))
    (cons (entity-handle-block entity)
          (loop for (key nil nil . groups) in *overkill-properties*
                unless (or (eq :all (ok-ignored answers)) (eq key (ok-ignored answers)))
                  append (loop for (code . default) in groups
                               for value = (%overkill-value (%group data code default))
                               collect (if (stringp value) (string-upcase value) value))))))

(defun %overkill-shape (data)
  "The groups of DATA but its properties and what names or belongs to this very object."
  (let ((line (equalp "LINE" (%data-type-string data))) (dimension (equalp "DIMENSION" (%data-type-string data)))
        (shape '()) (inside nil))
    (loop for (code . value) in data
          do (cond ((eql code 102) (setf inside (not inside)))
                   (inside)
                   ((or (member code '(5 100 330 360 410 67)) (minusp code) (and dimension (eql code 2)) (and line (<= 10 code 11))
                        (loop for (nil nil nil . groups) in *overkill-properties* thereis (assoc code groups))
                        ;; what is not given is so
                        (and (realp value) (zerop value))
                        (and (eql code 210) (equal '(0.0d0 0.0d0 1.0d0) (%3d value)))))
                   (t (push (cons code (%overkill-value value)) shape))))
    (when line
      ;; either way round
      (push (sort (loop for code in '(10 11) collect (%overkill-value (%3d (%group data code)))) #'string< :key #'princ-to-string)
            shape))
    (nreverse shape)))

(defun %overkill-parts (host entity)
  (and (member (entity-handle-kind entity) '(:polyline :insert)) (%entity-parts host entity)))

(defun %in-order-of-making (entities)
  (flet ((place (entity) (or (parse-integer (princ-to-string (entity-handle-id entity)) :radix 16 :junk-allowed t) 0)))
    (sort (copy-list entities) #'< :key #'place)))

(defun %held-entities (answers)
  "A function that says whether an entity is held by another object: a dimension, a hatch, a group."
  (if (ok-associative answers) (lambda (entity) (and (%reactors-of entity) t)) (constantly nil)))

(defun %outline-key (host entity)
  "The vertices of a polyline in a form that is the same for equal outlines, whatever their way round and, for closed ones, their
first vertex."
  (let* ((closed (logtest 1 (%group (entity-handle-data entity) 70 0)))
         (vertices (loop for (point start end bulge) in (%pedit-vertices host entity)
                         collect (mapcar #'%overkill-value (list (float (first point) 1d0) (float (second point) 1d0)
                                                                 (float start 1d0) (float end 1d0) (float bulge 1d0)))))
         (count (length vertices)))
    (labels ((before-p (a b)
               (loop for x in a for y in b do (cond ((< x y) (return t)) ((> x y) (return nil)))))
             (least (a b) (if (before-p (reduce #'append a) (reduce #'append b)) a b))
             (backwards (list)
               ;; the values of a side stand at its first vertex
               (let ((turned (reverse list)))
                 (loop for ((x y) . more) on turned
                       for (nil nil start end bulge) = (or (first more) (first turned))
                       collect (if (or more closed) (list x y end start (- bulge)) (list x y 0 0 0)))))
             (from-its-least (list)
               (if closed
                   (let* ((first (reduce (lambda (a b) (if (before-p b a) b a)) (mapcar (lambda (v) (subseq v 0 2)) list)))
                          (round (append list list)) (best nil))
                     (loop for rest on round repeat count
                           when (equal first (subseq (first rest) 0 2))
                             do (let ((this (subseq rest 0 count))) (setf best (if best (least this best) this))))
                     best)
                   (append (butlast list) (list (append (subseq (first (last list)) 0 2) '(0 0 0)))))))
      (and vertices (least (from-its-least vertices) (from-its-least (backwards vertices)))))))

(defun %overkill-key (host entity)
  "What is compared of ENTITY itself."
  (let ((shape (%overkill-shape (entity-handle-data entity))))
    (if (and (eq :lwpolyline (entity-handle-kind entity)) (%command-bricscad-p))
        (cons (%outline-key host entity) (remove-if (lambda (part) (member (first part) '(10 40 41 42))) shape))
        shape)))

(defun %erase-equal-objects (host entities answers held)
  "(values THOSE-LEFT NUMBER-ERASED)."
  (let ((rows (make-hash-table :test #'equal)) (erased 0))
    (dolist (entity entities)
      (push entity (gethash (list* (entity-handle-kind entity) (%overkill-look entity answers)
                                   (%overkill-key host entity)
                                   (loop for part in (%overkill-parts host entity)
                                         collect (%overkill-shape (entity-handle-data part))))
                            rows)))
    (loop for backwards being the hash-values of rows
          do (when (rest backwards)
               (let* ((row (reverse backwards)) (kept (or (find-if held row) (first row))))
                 (dolist (entity row)
                   (unless (or (eq entity kept) (funcall held entity))
                     (incf erased)
                     (%erase-entity-and-run host entity))))))
    (values (remove-if #'entity-handle-deleted-p entities) erased)))

;;; --- Lines, arcs and sides ----------------------------------------------------------------------------------------

(defstruct (overlay (:conc-name pc-))
  "A line, an arc, a circle or the side INDEX of a polyline. LOOK is what is compared, SUPPORT the numbers of the infinite line or
of the circle it lies on; it goes from LOW, at the point FROM, to HIGH, at the point TO, or the other way when it is TURNED."
  entity index closing curve look support low high from to turned widths held order (live t) (longer nil))

(defun %line-piece (entity look from to origin &rest more)
  "The piece between two points, or NIL when they are one."
  (let* ((way (%v- to from)) (length (%vlen way)))
    (when (> length 1d-9)
      (let* ((way (%v* (/ 1 length) way)) (first (find-if (lambda (x) (> (abs x) 1d-9)) way)) (turned (minusp first))
             (way (if turned (%v* -1 way) way)) (a (%v- from origin)) (low (%dot-product a way)) (foot (%v- a (%v* low way)))
             (high (%dot-product (%v- to origin) way)))
        (when turned (rotatef low high) (rotatef from to))
        (apply #'make-overlay :entity entity :curve :line :look look :support (append way foot)
                            :low low :high high :from from :to to :turned turned more)))))

(defun %arc-piece (entity look centre radius normal start end from to origin &rest more)
  "The piece of a circle from the angle START to END, counterclockwise about NORMAL."
  (let* ((turn (* 2 pi)) (low (mod start turn)) (span (mod (- end start) turn)))
    (when (< (- turn low) 1d-9) (setf low 0.0d0))
    (when (< span 1d-9) (setf span turn))
    (apply #'make-overlay :entity entity :curve :arc :look look :support (append (%v- centre origin) (list radius) normal)
                        :low low :high (+ low span) :from from :to to more)))


(defun %place-on-arc (axes centre radius angle)
  "The point of the world at ANGLE on the circle about CENTRE, a point of the plane."
  (%plane->world axes (list (+ (first centre) (* radius (cos angle))) (+ (second centre) (* radius (sin angle))) (third centre))))

(defun %sides (host entity)
  "The sides of a polyline: lists (FROM TO BULGE WIDTHS), points of its plane; those without a length are left out."
  (let* ((data (entity-handle-data entity)) (z (%pedit-elevation data)) (vertices (%pedit-vertices host entity))
         (closed (logtest 1 (%group data 70 0))))
    (flet ((lifted (point) (append (%xy point) (list z))))
      (loop for ((from start end bulge) . more) on vertices
            for next = (or (first more) (and closed (first vertices)))
            when (and next (> (%vlen (%v- (lifted (first next)) (lifted from))) 1d-9))
              collect (list (lifted from) (lifted (first next)) bulge (list start end) (null more))))))

(defun %polyline-pieces (host entity answers origin held)
  (let* ((data (entity-handle-data entity)) (axes (%full-axes data)) (look (%overkill-look entity answers)))
    (loop for (from to bulge widths closing) in (%sides host entity) for index from 0
          for tapered = (/= (first widths) (second widths))
          for own-look = (append look
                                 (cond (tapered (list entity index))
                                       ((ok-any-width answers) '(0.0d0))
                                       (t (list (%overkill-value (first widths)))))
                                 ;; with its own sides only
                                 (unless (ok-break answers) (list entity)))
          collect (if (zerop bulge)
                      (%line-piece entity own-look (%plane->world axes from) (%plane->world axes to) origin
                                   :index index :closing closing :widths widths :held held)
                      (multiple-value-bind (centre radius start end) (%bulge-arc from to bulge)
                        (let ((turned (minusp bulge)) (from (%plane->world axes from)) (to (%plane->world axes to)))
                          (when turned (rotatef start end) (rotatef from to))
                          (%arc-piece entity own-look (%plane->world axes centre) radius (third axes) start end from to origin
                                      :turned turned :index index :closing closing :widths widths :held held)))))))

(defun %simple-piece (entity answers origin held)
  "The list of the piece that a line, an arc or a circle is."
  (let ((data (entity-handle-data entity)) (look (append (%overkill-look entity answers) '(0.0d0))))
    (flet ((point (code) (mapcar #'%num (%3d (%group data code)))))
      (remove nil
              (list (if (eq :line (entity-handle-kind entity))
                        (%line-piece entity look (point 10) (point 11) origin :held held)
                        (let* ((axes (%full-axes data)) (centre (point 10)) (radius (%num (%group data 40)))
                               (whole (eq :circle (entity-handle-kind entity)))
                               (start (if whole 0.0d0 (%num (%group data 50)))) (end (if whole 0.0d0 (%num (%group data 51)))))
                          (%arc-piece entity look (%plane->world axes centre) radius (third axes) start end
                                      (%place-on-arc axes centre radius start) (%place-on-arc axes centre radius end) origin
                                      :held held))))))))

(defun %full-axes (data)
  "The axes of the plane of DATA, also when it is that of the drawing."
  (%plane-axes (%vunit (%3d (%group data 210 '(0 0 1))))))

(defun %with-the-same-support (pieces)
  "PIECES, all of one look, in lists of those that lie on the same line or circle. They are sorted by a mix of the numbers of the
support, so that only neighbours have to be compared."
  (labels ((mix (piece)
             (loop for x in (pc-support piece)
                   for k in '(0.754877d0 0.569840d0 0.430160d0 0.819173d0 0.671044d0 0.549700d0 0.450300d0)
                   sum (* x k)))
           (same (a b) (loop for x in (pc-support a) for y in (pc-support b) always (< (abs (- x y)) 1d-7)))
           (on-line (a b)
             ;; the ends say more than the direction of a short line
             (let ((way (subseq (pc-support a) 0 3)))
               (flet ((off (point) (let ((d (%v- point (pc-from a)))) (%vlen (%v- d (%v* (%dot-product d way) way))))))
                 (and (< (off (pc-from b)) 1d-7) (< (off (pc-to b)) 1d-7))))))
    (let ((rows '()) (sorted (sort (loop for piece in pieces collect (cons (mix piece) piece)) #'< :key #'car)))
      (loop for (mix . piece) in sorted
            for row = (loop for row in rows
                            ;; ROWS are (MIX . PIECES), the last one first
                            until (> (- mix (car row)) 1d-4)
                            when (if (eq :line (pc-curve piece)) (on-line (second row) piece) (same (second row) piece))
                              return row)
            do (if row (progn (push piece (cddr row)) (setf rows (cons row (delete row rows :test #'eq :count 1)) (car row) mix))
                   (push (list mix piece) rows)))
      (mapcar #'rest rows))))

(defun %piece-before-p (a b)
  "The order in which pieces are taken: the lowest beginning, then the longest."
  (flet ((rank (x) (round (* x 1d7))))
    (let ((low-a (rank (pc-low a))) (low-b (rank (pc-low b))) (high-a (rank (pc-high a))) (high-b (rank (pc-high b))))
      (when (and (= low-a low-b) (/= high-a high-b))
        (%report-edit-option "-OVERKILL of objects that begin at one point" "the longest stays" "the first made stays, lengthened"))
      (cond ((/= low-a low-b) (< low-a low-b))
            ((%command-bricscad-p)
             (or (< (pc-order a) (pc-order b)) (and (= (pc-order a) (pc-order b)) (< (or (pc-index a) 0) (or (pc-index b) 0)))))
            ((/= high-a high-b) (> high-a high-b))
            ((not (eq (null (pc-held a)) (null (pc-held b)))) (pc-held a))
            ((not (eq (null (pc-index a)) (null (pc-index b)))) (pc-index a))
            ((not (eq (null (pc-closing a)) (null (pc-closing b)))) (pc-closing b))
            (t (< (pc-order a) (pc-order b)))))))

(defun %take-piece (keeper piece answers only-inside)
  "Let KEEPER, which begins first, take PIECE. Returns true when it did."
  (let* ((tiny 1d-7) (inside (<= (pc-high piece) (+ (pc-high keeper) tiny))) (own (eq (pc-entity keeper) (pc-entity piece)))
         (gap (- (pc-low piece) (pc-high keeper))) (overlap (< gap (- tiny)))
         (touch (<= gap (if (eq :arc (pc-curve piece)) (max 1d-9 (ok-tolerance answers)) tiny))))
    (when (and (or own (and (ok-overlaps answers) (or overlap (ok-ends answers))))
               (if only-inside (and inside overlap) (or overlap touch))
               (or inside (not (or (pc-held keeper) (and (pc-held piece) (%command-bricscad-p))))))
      (unless inside
        (setf (pc-high keeper) (pc-high piece) (pc-to keeper) (pc-to piece) (pc-longer keeper) t))
      (unless (pc-held piece) (setf (pc-live piece) nil))
      t)))

(defun %join-pieces (pieces answers &optional only-inside)
  "Join PIECES of one support. Returns the circle that arcs make together, as the first of them, or NIL."
  (let* ((turn (* 2 pi)) (arcs (eq :arc (pc-curve (first pieces)))) (pieces (sort (copy-list pieces) #'%piece-before-p))
         (whole (and arcs (find-if (lambda (piece) (and (eq :circle (entity-handle-kind (pc-entity piece))))) pieces)))
         (keepers '()))
    (cond
      (whole
       (when (ok-overlaps answers)
         (dolist (piece pieces) (unless (or (eq piece whole) (pc-held piece)) (setf (pc-live piece) nil))))
       nil)
      (t
       (dolist (piece pieces)
         (unless (and keepers (%take-piece (first keepers) piece answers only-inside)) (push piece keepers)))
       (when arcs
         ;; the last one may go over the zero
         (let ((last (first keepers)) (others (reverse (rest keepers))))
           (dolist (first others)
             (incf (pc-low first) turn) (incf (pc-high first) turn)
             (unless (%take-piece last first answers only-inside)
               (decf (pc-low first) turn) (decf (pc-high first) turn)
               (return)))
           (and (not (pc-held last)) (pc-longer last) (>= (- (pc-high last) (pc-low last)) (- turn 1d-7)) last)))))))

(defun %join-pieces-with-one-support (pieces answers)
  "As %JOIN-PIECES. Sides of polylines are not made into circles, which would take a donut apart: they take what is inside them."
  (let* ((before (mapcar #'copy-overlay pieces)) (circle (%join-pieces pieces answers)))
    (when (and circle (some #'pc-index pieces))
      (%report-edit-option "-OVERKILL of a donut" "it stays a polyline" "it becomes a circle"))
    (cond ((and circle (some #'pc-index pieces) (not (%command-bricscad-p)))
           (loop for piece in pieces for old in before
                 do (setf (pc-live piece) t (pc-longer piece) nil (pc-low piece) (pc-low old) (pc-high piece) (pc-high old)
                          (pc-from piece) (pc-from old) (pc-to piece) (pc-to old)))
           (%join-pieces pieces answers t)
           nil)
          (t circle))))

;;; --- What is left -------------------------------------------------------------------------------------------------

(defun %property-groups (data)
  "The groups of the properties of DATA, for a new object."
  (loop for (code . value) in data
        when (or (member code '(67 410)) (loop for (nil nil nil . groups) in *overkill-properties* thereis (assoc code groups)))
          collect (cons code value)))

(defun %piece-groups (piece)
  "The groups with the place of PIECE as a line or an arc of its own, in the plane of its entity."
  (let* ((data (entity-handle-data (pc-entity piece))))
    (if (eq :line (pc-curve piece))
        (let ((from (pc-from piece)) (to (pc-to piece)))
          (when (pc-turned piece) (rotatef from to))
          (list (cons 10 from) (cons 11 to)))
        (let* ((axes (%full-axes data)) (turn (* 2 pi)) (polyline (pc-index piece)))
          (append (and polyline
                       (multiple-value-bind (centre radius) (%piece-circle piece axes) (list (cons 10 centre) (cons 40 radius))))
                  (list (cons 50 (mod (pc-low piece) turn)) (cons 51 (mod (pc-high piece) turn))))))))

(defun %piece-circle (piece axes)
  "(values CENTRE RADIUS) of the arc PIECE in the plane of AXES."
  (let* ((from (%world->plane axes (pc-from piece))) (radius (fourth (pc-support piece))) (low (pc-low piece)))
    (values (list (- (first from) (* radius (cos low))) (- (second from) (* radius (sin low))) (third from)) radius)))

(defun %piece-ends (piece)
  (if (pc-turned piece) (values (pc-to piece) (pc-from piece)) (values (pc-from piece) (pc-to piece))))

(defun %stands-alone-p (chain)
  (when (and (null (rest chain)) (pc-longer (first chain)))
    (%report-edit-option "-OVERKILL that lengthens a side of a polyline" "the side becomes a line or an arc" "it stays a polyline")
    (not (%command-bricscad-p))))

(defun %follows-p (chain next)
  "Whether the first side of the chain NEXT begins where CHAIN ends."
  (< (%vlen (%v- (nth-value 1 (%piece-ends (first (last chain)))) (%piece-ends (first next)))) 1d-6))

(defun %chains (sides closed)
  "SIDES, the pieces of a polyline that are left, in lists of those that follow each other. The last one goes on over the first
vertex of a CLOSED polyline."
  (let ((chains '()))
    (dolist (side sides)
      (if (and chains (%follows-p (list (first (first chains))) (list side))) (push side (first chains)) (push (list side) chains)))
    (setf chains (reverse (mapcar #'reverse chains)))
    (let ((first (first chains)) (last (first (last chains))))
      (if (and closed (rest chains) (%follows-p last first) (not (%stands-alone-p first)))
          (append (rest (butlast chains)) (list (append last first)))
          chains))))

(defun %side-bulge (side)
  (if (eq :line (pc-curve side))
      0.0d0
      (* (if (pc-turned side) -1 1) (tan (/ (- (pc-high side) (pc-low side)) 4)))))

(defun %chain-vertices (chain axes closed)
  "The vertices, as those of PEDIT, of CHAIN."
  (flet ((flat (point) (%xy (%world->plane axes point))))
    (append (loop for side in chain
                  collect (list* (flat (%piece-ends side)) (append (pc-widths side) (list (%side-bulge side)))))
            (unless closed
              (let ((side (first (last chain))))
                (list (list* (flat (nth-value 1 (%piece-ends side))) (append (if (%command-bricscad-p) '(0.0d0 0.0d0) (pc-widths side)) '(0.0d0)))))))))

(defun %put-chain (host entity chain axes closed)
  (let ((heavy (eq :polyline (entity-handle-kind entity))))
    (%make-light host entity (%chain-vertices chain axes closed) closed)
    (when heavy (%make-heavy host entity))
    (%note-entity-modified entity)))

(defun %normal-groups (entity)
  (let ((normal (assoc 210 (entity-handle-data entity)))) (and normal (list normal))))

(defun %own-object (piece)
  "The groups of the line or arc that PIECE of a polyline becomes."
  (let ((entity (pc-entity piece)))
    (append (list (cons 0 (if (eq :line (pc-curve piece)) "LINE" "ARC")))
            (%property-groups (entity-handle-data entity)) (%piece-groups piece) (%normal-groups entity))))

(defun %settle-sides (host entity sides answers)
  "Make the polyline ENTITY what its SIDES, which changed, say. Returns the groups of what is to stand alone."
  (let* ((data (entity-handle-data entity)) (axes (%full-axes data)) (closed (logtest 1 (%group data 70 0)))
         (left (remove-if-not #'pc-live sides)) (chains (%chains left closed)) (last (first (last chains))))
    (cond ((null sides) '())
          ((null left) (%erase-entity-and-run host entity) '())
          ((and (rest chains) (not (ok-break answers))) '())
          (t (let ((alone (loop for chain in (butlast chains) when (%stands-alone-p chain) collect (%own-object (first chain))))
                   (whole (and closed (null (rest chains)) (eq (first left) (first sides)) (%follows-p last last))))
               (dolist (chain (butlast chains))
                 (unless (%stands-alone-p chain) (%put-chain host (%clone-entity-with-run host entity) chain axes nil)))
               (%put-chain host entity last axes whole)
               alone)))))

(defun %sides-without-length (host entity sides)
  "How many of the polyline ENTITY are not in SIDES."
  (let ((vertices (length (%pedit-vertices host entity))))
    (- (if (logtest 1 (%group (entity-handle-data entity) 70 0)) vertices (1- vertices)) (length sides))))

(defun %join-overlaps (host entities answers held)
  "Join the lines, arcs and sides of ENTITIES. Returns how many were taken away."
  (let* ((polylines (and (ok-polylines answers)
                         (remove-if-not (lambda (entity) (and (intersection '(:lwpolyline :polyline-2d) (%entity-classes entity))
                                                              (not (%polyline-curve (entity-handle-data entity)))
                                                              (not (funcall held entity))))
                                        entities)))
         (simple (remove-if-not (lambda (entity) (member (entity-handle-kind entity) '(:line :arc :circle))) entities))
         (first (find-if #'%3d (append simple polylines) :key (lambda (entity) (%group (entity-handle-data entity) 10))))
         (origin (if first (mapcar #'%num (%3d (%group (entity-handle-data first) 10))) '(0.0d0 0.0d0 0.0d0)))
         (sides (loop for entity in polylines collect (cons entity (%polyline-pieces host entity answers origin nil))))
         (pieces (append (loop for entity in simple append (%simple-piece entity answers origin (funcall held entity)))
                         (loop for (nil . list) in sides append list)))
         (rows (make-hash-table :test #'equal)) (circles '()) (gone 0) (order (make-hash-table :test #'eq)))
    (loop for entity in entities for n from 0 do (setf (gethash entity order) n))
    (dolist (piece pieces)
      (setf (pc-order piece) (gethash (pc-entity piece) order))
      (push piece (gethash (list (pc-curve piece) (pc-look piece) (if (ok-overlaps answers) nil (pc-entity piece))) rows)))
    (loop for row being the hash-values of rows
          do (dolist (same (%with-the-same-support row))
               (when (rest same)
                 (let ((circle (%join-pieces-with-one-support same answers))) (when circle
                                 (when (pc-index circle) (setf (pc-live circle) nil))
                                 (push circle circles))))))
    ;; what lies on a side of a polyline that is not to be broken
    (when (and (ok-overlaps answers) (not (ok-break answers)))
      (%take-what-lies-on-sides pieces))
    (dolist (piece pieces) (unless (pc-live piece) (incf gone)))
    (let ((alone '()))
      (loop for (entity . list) in sides
            for short = (%sides-without-length host entity list)
            do (when (or (plusp short) (some (lambda (piece) (or (pc-longer piece) (not (pc-live piece)))) list))
                 (setf alone (append alone (%settle-sides host entity list answers))))
               (incf gone short))
      (dolist (piece pieces)
        (let ((entity (pc-entity piece)))
          (cond ((pc-index piece))
                ((or (not (pc-live piece)) (member piece circles)) (%erase-entity-and-run host entity))
                ((pc-longer piece)
                 (loop for (code . value) in (%piece-groups piece) do (%entity-set-group entity code value))
                 (%note-entity-modified entity)))))
      (dolist (groups alone) (%host-add-entity host groups 'command))
      (dolist (circle circles)
        (let* ((entity (pc-entity circle)) (data (entity-handle-data entity)))
          (multiple-value-bind (centre radius)
              (if (pc-index circle) (%piece-circle circle (%full-axes data)) (values (%group data 10) (%group data 40)))
            (%host-add-entity host
                              (append (list (cons 0 "CIRCLE")) (%property-groups data)
                                      (list (cons 10 (%tidy (mapcar #'%num (%3d centre)))) (cons 40 radius)) (%normal-groups entity))
                              'command)))))
    (when (%command-bricscad-p) (incf gone (%erase-points-on-lines host simple answers pieces held)))
    gone))

(defun %erase-points-on-lines (host entities answers pieces held)
  "Erase those lines among ENTITIES that have no length and lie on one of PIECES, as BricsCAD does. Returns how many."
  (loop for entity in entities
        for data = (entity-handle-data entity)
        count (and (eq :line (entity-handle-kind entity)) (not (entity-handle-deleted-p entity)) (not (funcall held entity))
                   (let ((at (%3d (%group data 10))) (look (append (%overkill-look entity answers) '(0.0d0))))
                     (and (< (%vlen (%v- at (%3d (%group data 11)))) 1d-9)
                          (some (lambda (piece)
                                  (and (pc-live piece) (eq :line (pc-curve piece)) (equal look (pc-look piece))
                                       (let* ((way (%v- (pc-to piece) (pc-from piece))) (long (%vlen way)) (u (%vunit way))
                                              (d (%v- at (pc-from piece))) (along (%dot-product d u)))
                                         (and (<= -1d-7 along (+ long 1d-7)) (< (%vlen (%v- d (%v* along u))) 1d-7)))))
                                pieces)))
                   (progn (%erase-entity-and-run host entity) t))))

(defun %take-what-lies-on-sides (pieces)
  "Lines and arcs inside a side of a polyline go; the sides stay as they are."
  (let ((rows (make-hash-table :test #'equal)))
    (dolist (piece pieces)
      (when (pc-live piece)
        ;; not of one polyline only here
        (let ((look (remove-if #'entity-handle-p (pc-look piece)))) (push piece (gethash (cons (pc-curve piece) look) rows)))))
    (loop for row being the hash-values of rows
          do (dolist (same (%with-the-same-support row))
               (let ((sides (remove-if-not #'pc-index same)))
                 (flet ((covered-p (piece)
                          (loop for turn in (if (eq :arc (pc-curve piece)) (list 0 (* 2 pi)) '(0))
                                for low = (+ turn (pc-low piece) 1d-7) for high = (+ turn (pc-high piece) -1d-7)
                                thereis (loop for side in sides thereis (<= (pc-low side) low high (pc-high side))))))
                   (dolist (piece same)
                     (when (and (not (pc-index piece)) (not (pc-held piece)) (covered-p piece))
                       (setf (pc-live piece) nil)))))))))

;;; --- The command --------------------------------------------------------------------------------------------------

(defun %yes-or-no (token) (cond ((%command-option-p token "y" "yes") :yes) ((%command-option-p token "n" "no") :no)))

(defun %take-overkill-options (tokens answers)
  "Read the options into ANSWERS. Returns (values TOKENS RUN-P)."
  (with-answers (tokens)
    (flet ((chosen (old) (let ((new (answer #'%yes-or-no))) (if new (eq new :yes) old))))
      (loop
        (let ((token (first tokens)))
          (cond ((or (null tokens) (%note-input-end token)) (return (values tokens nil)))
                ((or (equal "" token) (%command-option-p token "d" "done")) (return (values (rest tokens) t)))
                ((%command-option-p token "i" "ignore")
                 (pop tokens)
                 (let ((new (answer (lambda (token)
                                      (cond ((%command-option-p token "n" "none") :none)
                                            ((%command-option-p token "a" "all") :all)
                                            (t (loop for (key short long) in *overkill-properties*
                                                     when (%command-option-p token short long) return key)))))))
                   (when new (setf (ok-ignored answers) new))))
                ((%command-option-p token "o" "tolerance")
                 (pop tokens)
                 (let ((new (answer (lambda (token)
                                      (let ((number (%command-token-number token))) (and number (not (minusp number)) number))))))
                   (when new (setf (ok-tolerance answers) new))))
                ((%command-option-p token "p" "polylines")
                 (pop tokens)
                 (loop
                   (let ((new (answer (lambda (token)
                                        (cond ((%command-option-p token "d" "width") :width)
                                              ((%command-option-p token "b" "break") :break)
                                              (t (%yes-or-no token)))))))
                     (case new
                       (:width (setf (ok-any-width answers) (chosen (ok-any-width answers))))
                       (:break (setf (ok-break answers) (chosen (ok-break answers))))
                       (t (when new (setf (ok-polylines answers) (eq new :yes)))
                          (return))))))
                ((%command-option-p token "t" "partial") (pop tokens) (setf (ok-overlaps answers) (chosen (ok-overlaps answers))))
                ((%command-option-p token "e" "endtoend") (pop tokens) (setf (ok-ends answers) (chosen (ok-ends answers))))
                ((%command-option-p token "a" "associativity")
                 (pop tokens) (setf (ok-associative answers) (chosen (ok-associative answers))))
                (t (%note-refused-input "~A, for -OVERKILL" token) (return (values tokens nil)))))))))

(defun %cmd-overkill (host tokens)
  "-OVERKILL: a selection, the options, and RETURN or Done. The options are kept for the next time."
  (multiple-value-bind (entities tokens) (%command-selection host tokens)
    (let ((answers (copy-overkill-answers (or (cador-overkill-answers host) (make-overkill-answers)))))
      (multiple-value-bind (tokens run) (%take-overkill-options tokens answers)
        (when run
          (setf (cador-overkill-answers host) answers)
          (let ((held (%held-entities answers)))
            (multiple-value-bind (left erased) (%erase-equal-objects host (%in-order-of-making entities) answers held)
              (%say "~D duplicate(s) deleted" erased)
              (%say "~D overlapping object(s) or segment(s) deleted" (%join-overlaps host left answers held)))))
        tokens))))

(define-cador-command '("-OVERKILL" "OVERKILL") '%cmd-overkill)
