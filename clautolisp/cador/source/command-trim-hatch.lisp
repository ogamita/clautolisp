;;;; command-trim-hatch.lisp -- TRIM of a hatch: the cell of it that the edges leave around the pick goes away.
;;;; Measured in AutoCAD 2022, BricsCAD V25.2 and V27: probes/sunset/probe-hatches-frames-overrides.lsp and -2.lsp.
;;;;
;;;; The loops of the hatch and the edges become spans (SOURCE FROM TO BULGE), as in command-fillet.lisp; SOURCE is
;;;; (:LOOP loop part) or (:EDGE edge part). They are split where an edge meets something; what an edge has outside
;;;; of the hatch, or with a loose end in it, is dropped. The pieces bound cells: walking them with the inside at the
;;;; left gives a cycle for each, and one that turns clockwise for each island in it.

(in-package #:clautolisp.cador)

(defstruct (piece (:conc-name piece-)) source from to bulge from-node to-node)

(defun %piece-span (piece) (list nil (piece-from piece) (piece-to piece) (piece-bulge piece)))

(defun %turned-piece (piece)
  (make-piece :source (piece-source piece) :from (piece-to piece) :to (piece-from piece) :bulge (- (piece-bulge piece))
              :from-node (piece-to-node piece) :to-node (piece-from-node piece)))

;;; --- the loops and the edges as spans ------------------------------------------------------------------------

(defun %arc-spans (centre radius from sweep)
  "(FROM TO BULGE) of an arc, two of them for more than half a turn."
  (let ((count (if (< (abs sweep) (+ pi 1d-9)) 1 2)))
    (flet ((at (part) (let ((angle (+ from (* part (/ sweep count)))))
                        (list (+ (first centre) (* radius (cos angle))) (+ (second centre) (* radius (sin angle)))))))
      (loop for k from 0 below count collect (list (at k) (at (1+ k)) (tan (/ sweep count 4)))))))

(defun %hatch-loop-spans (groups)
  "((PART FROM TO BULGE) ...) of one loop, or NIL when it has an ellipse or a spline; an arc of more than half a turn
is one part in two spans."
  (if (logtest 2 (%group groups 92 0))
      (let ((pairs (%loop-vertices groups)))
        (loop for ((from . bulge) . more) on pairs for part from 0
              for to = (car (or (first more) (first pairs)))
              unless (< (%distance-2d from to) 1d-9) collect (list part from to bulge)))
      (loop with spans = '() with part = -1
            for ((code . value) . more) on groups
            when (eql code 72)
              do (incf part)
                 (case value
                   (1 (push (list part (%xy (%group more 10)) (%xy (%group more 11)) 0.0d0) spans))
                   (2 (let* ((edge (subseq more 0 (position 72 more :key #'car)))
                             (start (%num (%group edge 50 0.0d0))) (end (%num (%group edge 51 (* 2 pi))))
                             (sweep (- end start))
                             (sweep (if (< 1d-9 sweep) (min sweep (* 2 pi)) (+ sweep (* 2 pi))))
                             ;; the angles of an edge that turns clockwise go the other way
                             (sign (if (eql 0 (%group edge 73 1)) -1 1)))
                        (dolist (span (%arc-spans (%xy (%group edge 10)) (%num (%group edge 40)) (* sign start) (* sign sweep)))
                          (push (cons part span) spans))))
                   (t (return nil)))
            finally (return (nreverse spans)))))

;;; AutoCAD cuts a hatch by lines in the place of an ellipse, 34 for a whole one, and of a
;;; spline, 43 for one of three pieces, all of the same step of the parameter. What these numbers depend on is not
;;; measured (SPEC-UNCERTAIN). BricsCAD writes edges
;;; that are ellipses and splines; here it gets the lines too, closer to the curve.

(defun %curve-samples (entity &optional finer)
  "Points of the ELLIPSE or the SPLINE ENTITY, ((X Y) ...), FINER times as many, by default as TRIM of a hatch has them."
  (unless finer
    (%report-edit-option "TRIM of a hatch by an ellipse or a spline" "the hatch gets short lines in its place"
                         "the hatch gets the curve"))
  (let ((data (entity-handle-data entity)) (finer (or finer (if (%command-bricscad-p) 8 1))))
    (if (eq :ellipse (entity-handle-kind entity))
        (let* ((from (%num (%group data 41 0))) (turn (* 2 pi))
               (sweep (- (%num (%group data 42 turn)) from)) (sweep (if (< sweep 1d-9) (+ sweep turn) sweep)))
          (loop for u in (%samples from (+ from sweep) (* finer (max 2 (ceiling (- (* 34 (/ sweep turn)) 1d-6)))))
                collect (%xy (%ellipse-point data u))))
        (let ((form (%spline-form entity)))
          (and form
               (multiple-value-bind (from to) (%spline-ends form)
                 (let ((pieces (1- (length (remove-duplicates (remove-if-not (lambda (knot) (<= from knot to))
                                                                             (sf-knots form)))))))
                   (loop for u in (%samples from to (* finer (round (* 43 pieces) 3)))
                         collect (%xy (%spline-point form u))))))))))

(defun %chords (points)
  "The spans of the lines from one of POINTS to the next, each a part of its own."
  (loop for (from to) on points for part from 0 while to collect (list part from to 0.0d0)))

(defun %edge-spans (entity reach &optional finer)
  "((PART FROM TO BULGE) ...) of the edge ENTITY; an ellipse and a spline are short lines, see %CURVE-SAMPLES, a ray and
an xline have the length REACH."
  (flet ((groups (code) (%entity-group-value entity code))
         (one-part (spans) (mapcar (lambda (span) (cons 0 span)) spans)))
    (let ((spans (case (entity-handle-kind entity)
                   (:line (one-part (list (list (%xy (groups 10)) (%xy (groups 11)) 0.0d0))))
                   ((:ray :xline)
                    (let ((at (%xy (groups 10))) (way (%v* reach (%vunit (%xy (groups 11))))))
                      (one-part (list (list (if (eq :ray (entity-handle-kind entity)) at (%v- at way)) (%v+ at way) 0.0d0)))))
                   ((:ellipse :spline) (%chords (%curve-samples entity finer)))
                   (:lwpolyline (loop for (nil . span) across (%spans-of entity) for part from 0 collect (cons part span)))
                   (:circle (one-part (%arc-spans (%xy (groups 10)) (%num (groups 40)) 0.0d0 (* 2 pi))))
                   (:arc (let ((start (%num (groups 50))))
                           (one-part (%arc-spans (%xy (groups 10)) (%num (groups 40)) start
                                                 (mod (- (%num (groups 51)) start) (* 2 pi)))))))))
      (remove-if (lambda (span) (< (%distance-2d (second span) (third span)) 1d-9))
                 (if (%mirrored-p entity)
                     (loop for (part (x1 y1) (x2 y2) bulge) in spans
                           collect (list part (list (- x1) y1) (list (- x2) y2) (- bulge)))
                     spans)))))

;;; --- where two spans meet ---------------------------------------------------------------------------------------

(defun %points-with-circle (span centre radius)
  "The points of the line of SPAN, or of its circle, on a circle."
  (destructuring-bind (source from to bulge) span
    (declare (ignore source))
    (if (zerop bulge)
        (let* ((way (%vunit (%v- to from))) (along (%dot-product (%v- centre from) way))
               (foot (%v+ from (%v* along way))) (square (- (* radius radius) (expt (%distance-2d foot centre) 2))))
          (cond ((< square (- (* 1d-9 radius))) '())
                ((< square 0) (list foot))
                (t (let ((half (%v* (sqrt square) way))) (list (%v- foot half) (%v+ foot half))))))
        (let* ((own (%span-centre from to bulge)) (own-radius (%distance-2d own from)) (far (%distance-2d own centre)))
          (when (< 1d-9 far)
            (let* ((along (/ (+ (* far far) (* own-radius own-radius) (- (* radius radius))) (* 2 far)))
                   (square (- (* own-radius own-radius) (* along along)))
                   (way (%v* (/ far) (%v- centre own))) (foot (%v+ own (%v* along way))))
              (cond ((< square (- (* 1d-9 radius))) '())
                    ((< square 0) (list foot))
                    (t (let ((half (%v* (sqrt square) (list (- (second way)) (first way)))))
                         (list (%v- foot half) (%v+ foot half)))))))))))

(defun %spans-meet (one other)
  "The points that the spans ONE and OTHER have in common."
  (remove-if-not
   (lambda (point) (and (< (nth-value 1 (%place-on-span one point)) 1d-7) (< (nth-value 1 (%place-on-span other point)) 1d-7)))
   (append
    ;; an end of one on the other, also when they lie on each other
    (list (second one) (third one) (second other) (third other))
    (cond ((/= 0 (fourth other))
           (let ((centre (%span-centre (second other) (third other) (fourth other))))
             (%points-with-circle one centre (%distance-2d centre (second other)))))
          ((/= 0 (fourth one)) (%spans-meet other one))
          (t (let* ((a (second one)) (u (%v- (third one) a)) (b (second other)) (v (%v- (third other) b))
                    (cross (- (* (first u) (second v)) (* (second u) (first v)))) (way (%v- b a)))
               (unless (< (abs cross) (* 1d-12 (%vlen u) (%vlen v)))
                 (list (%v+ a (%v* (/ (- (* (first way) (second v)) (* (second way) (first v))) cross) u))))))))))

(defun %split-span (span points)
  "SPAN in pieces, split at POINTS."
  (destructuring-bind (source from to bulge) span
    (declare (ignore from to))
    (loop with sweep = (atan bulge)
          for (low high) on (append '(0) (sort (remove-if-not (lambda (part) (< 1d-9 part (- 1 1d-9)))
                                                              (mapcar (lambda (point) (%span-part span point)) points))
                                               #'<)
                                    '(1))
          while high
          for start = (%point-of-span span low) for end = (%point-of-span span high)
          unless (< (%distance-2d start end) 1d-7)
            collect (make-piece :source source :from start :to end :bulge (if (zerop bulge) 0.0d0 (tan (* sweep (- high low))))))))

;;; --- inside and outside -------------------------------------------------------------------------------------------

(defun %span-winding (from to bulge point)
  "The angle under which POINT sees the span go by."
  (let* ((a (%v- from point)) (b (%v- to point))
         (cross (- (* (first a) (second b)) (* (second a) (first b)))) (angle (atan cross (%dot-product a b))))
    (if (zerop bulge)
        angle
        (let* ((centre (%span-centre from to bulge)) (chord (%v- to from)) (way (%v- point from))
               (side (- (* (first chord) (second way)) (* (second chord) (first way)))))
          ;; between the chord and the arc, which is at the right of the chord when it turns to the left
          (if (and (< (%distance-2d centre point) (%distance-2d centre from)) (minusp (* side bulge)))
              (+ angle (* 2 pi (signum bulge)))
              angle)))))

(defun %inside-pieces-p (pieces point)
  "Whether the closed cycle PIECES goes around POINT."
  (oddp (round (loop for piece in pieces
                     sum (%span-winding (piece-from piece) (piece-to piece) (piece-bulge piece) point))
               (* 2 pi))))

(defun %signed-area (pieces)
  (/ (loop for piece in pieces
           for (x1 y1) = (piece-from piece) for (x2 y2) = (piece-to piece) for sweep = (* 4 (atan (piece-bulge piece)))
           sum (- (* x1 y2) (* x2 y1))
           unless (zerop sweep)
             sum (let ((radius (%distance-2d (piece-from piece) (%span-centre (piece-from piece) (piece-to piece) (piece-bulge piece)))))
                   (* radius radius (- sweep (sin sweep)))))
     2))

(defun %inside-loops-p (loops point)
  "Whether POINT is in the hatch of the LOOPS, lists of spans."
  (oddp (loop for spans in loops
              sum (round (loop for (nil from to bulge) in spans sum (%span-winding from to bulge point)) (* 2 pi)))))

(defun %hole-of-hatch-p (loop loops)
  "Whether LOOP, its groups, begins inside an odd number of the other LOOPS of a hatch."
  (let* ((spans (%hatch-loop-spans loop)) (others (mapcar #'%hatch-loop-spans (remove loop loops :test #'eq))))
    (and spans (notany #'null others)
         (destructuring-bind (part from to bulge) (first spans)
           (declare (ignore part))
           (%inside-loops-p others (%point-of-span (list nil from to bulge) 1/2))))))

;;; --- cells --------------------------------------------------------------------------------------------------------

(defun %number-the-ends (pieces)
  "Give the ends of PIECES numbers, the same for the same point."
  (let ((nodes (make-hash-table :test #'equal)) (count 0))
    (flet ((node (point)
             (let ((x (floor (first point) 1d-5)) (y (floor (second point) 1d-5)))
               (or (loop for i from -1 to 1
                           thereis (loop for j from -1 to 1
                                           thereis (cdr (find-if (lambda (known) (< (%distance-2d (car known) point) 1d-6))
                                                                 (gethash (list (+ x i) (+ y j)) nodes)))))
                   (progn (push (cons point count) (gethash (list x y) nodes))
                          (1- (incf count)))))))
      (dolist (piece pieces count)
        (setf (piece-from-node piece) (node (piece-from piece)) (piece-to-node piece) (node (piece-to piece)))))))

(defun %without-loose-ends (pieces)
  "PIECES without those of edges that end where nothing goes on."
  (loop
    (let ((ends (make-hash-table)))
      (dolist (piece pieces) (incf (gethash (piece-from-node piece) ends 0)) (incf (gethash (piece-to-node piece) ends 0)))
      (let ((kept (remove-if (lambda (piece)
                               (and (eq :edge (first (piece-source piece)))
                                    (or (= 1 (gethash (piece-from-node piece) ends)) (= 1 (gethash (piece-to-node piece) ends)))))
                             pieces)))
        (when (= (length kept) (length pieces)) (return kept))
        (setf pieces kept)))))

(defun %leaving-angle (piece)
  "Where PIECE goes from its start; of two arcs that start alike the one that turns more to the left is further on."
  (let ((span (%piece-span piece)))
    (+ (%point-angle '(0 0) (%span-way span (piece-from piece)))
       (if (zerop (piece-bulge piece))
           0
           (/ (* 1d-7 (signum (piece-bulge piece)))
              (%distance-2d (piece-from piece) (%span-centre (piece-from piece) (piece-to piece) (piece-bulge piece))))))))

(defun %cycles (pieces)
  "PIECES in both directions, as cycles that have their cell at the left. (values CYCLES TWINS): TWINS is a table of
the other direction of each."
  (let ((leaving (make-hash-table)) (next (make-hash-table)) (seen (make-hash-table)) (twins (make-hash-table)) (halves '()))
    (dolist (piece pieces)
      (let ((back (%turned-piece piece)))
        (setf (gethash piece twins) back (gethash back twins) piece halves (list* back piece halves))))
    (dolist (half halves)
      (push (cons (mod (%leaving-angle half) (* 2 pi)) half) (gethash (piece-from-node half) leaving)))
    ;; after coming in by a piece, the way out that is next to the way back, clockwise
    (loop for around being the hash-values of leaving
          for ways = (mapcar #'cdr (sort (copy-list around) #'< :key #'car))
          do (loop for before = (first (last ways)) then half for half in ways do (setf (gethash half next) before)))
    (values (loop for half in (nreverse halves)
                  unless (gethash half seen)
                    collect (loop for at = half then (gethash (gethash at twins) next)
                                  until (gethash at seen)
                                  collect at do (setf (gethash at seen) t)))
            twins)))

(defun %cell-at (cycles point)
  "The cycles around the cell of POINT: the smallest around it, and the islands in this one; or NIL."
  (flet ((smallest-around (point node)
           (let ((best nil) (least nil))
             (dolist (cycle cycles best)
               (let ((area (%signed-area cycle)))
                 (when (and (plusp area) (or (null least) (< area least))
                            (not (and node (find node cycle :key #'piece-from-node)))
                            (%inside-pieces-p cycle point))
                   (setf best cycle least area)))))))
    (let ((outer (smallest-around point nil)))
      (when outer
        (cons outer
              (remove-if-not (lambda (cycle)
                               (and (minusp (%signed-area cycle))
                                    (eq outer (smallest-around (piece-from (first cycle)) (piece-from-node (first cycle))))))
                             cycles))))))

;;; --- the loops again -----------------------------------------------------------------------------------------------

(defun %joined-hatch-pieces (pieces)
  "The cycle PIECES with the pieces of one span that follow each other as one; a full circle stays two arcs."
  (flet ((join (one other)
           (when (and (equal (piece-source one) (piece-source other))
                      (eql (signum (piece-bulge one)) (signum (piece-bulge other)))
                      (< (%distance-2d (piece-to one) (piece-from other)) 1d-6))
             (let ((sweep (+ (atan (piece-bulge one)) (atan (piece-bulge other)))))
               (when (< (abs sweep) (* 1/2 pi 0.999d0))
                 (make-piece :source (piece-source one) :from (piece-from one) :to (piece-to other) :bulge (tan sweep)
                             :from-node (piece-from-node one) :to-node (piece-to-node other)))))))
    (let ((joined '()))
      (dolist (piece pieces)
        (let ((one (and joined (join (first joined) piece))))
          (if one (setf (first joined) one) (push piece joined))))
      (let ((around (and (rest joined) (join (first joined) (first (last joined))))))
        (when around (setf joined (append (butlast (rest joined)) (list around)))))
      (nreverse joined))))

(defun %chain-pieces (pieces)
  "PIECES as closed cycles, each piece followed by one that starts where it ends; where cells touch at a point, by
the one that is next to the way back."
  (flet ((after (piece ways)
           (let ((back (%leaving-angle (%turned-piece piece))) (best nil) (most nil))
             (dolist (way ways best)
               (when (eql (piece-to-node piece) (piece-from-node way))
                 (let ((turn (mod (- (%leaving-angle way) back) (* 2 pi))))
                   (when (or (null most) (< most turn)) (setf best way most turn))))))))
    (loop while pieces
          collect (loop with start = (pop pieces) with cycle = (list start)
                        for next = (after (first cycle) (cons start pieces))
                        until (or (null next) (eq next start))
                        do (setf pieces (remove next pieces)) (push next cycle)
                        finally (return (%joined-hatch-pieces (nreverse cycle)))))))

(defun %from-piece (cycle test)
  "CYCLE from the first piece that TEST takes."
  (let ((at (position-if test cycle))) (if at (append (nthcdr at cycle) (subseq cycle 0 at)) cycle)))

(defun %source-before-p (one other)
  "Whether the source ONE, of two of the same kind, comes before OTHER."
  (or (< (second one) (second other)) (and (= (second one) (second other)) (< (third one) (third other)))))

(defun %first-by-source (pieces kind last)
  "The piece of PIECES whose source, of KIND, is the first one, or the LAST."
  (let ((of-kind (remove kind pieces :key (lambda (piece) (first (piece-source piece))) :test-not #'eq)))
    (first (sort (copy-list of-kind) (if last (lambda (one other) (%source-before-p other one)) #'%source-before-p) :key #'piece-source))))

(defun %polyline-loop-groups (cycle flags)
  "The groups of a loop as BricsCAD has it, a polyline."
  (let ((bulged (some (lambda (piece) (/= 0 (piece-bulge piece))) cycle)))
    (list* (cons 92 (logior 2 flags)) (cons 72 (if bulged 1 0)) (cons 73 1) (cons 93 (length cycle))
           (loop for piece in cycle
                 collect (cons 10 (%xyz (piece-from piece)))
                 when bulged collect (cons 42 (%num (piece-bulge piece)))))))

(defun %edge-loop-groups (cycle flags)
  "The groups of a loop as AutoCAD has it, edges."
  (let ((round (and (= 2 (length cycle)) (equal (piece-source (first cycle)) (piece-source (second cycle)))
                    (/= 0 (piece-bulge (first cycle)))
                    (first cycle))))
    (if round
        (let ((centre (%span-centre (piece-from round) (piece-to round) (piece-bulge round))))
          (list (cons 92 flags) (cons 93 1) (cons 72 2) (cons 10 (%xyz centre))
                (cons 40 (%num (%distance-2d centre (piece-from round)))) (cons 50 0.0d0) (cons 51 (* 2 pi)) (cons 73 1)))
        (list* (cons 92 flags) (cons 93 (length cycle))
               (loop for piece in cycle append (%span-edge (piece-from piece) (piece-to piece) (piece-bulge piece)))))))

;;; --- TRIM of a hatch -----------------------------------------------------------------------------------------------

(defun %trimmed-loops (loops edges pick)
  "What stays of a hatch when the cell of PICK goes. LOOPS and EDGES are lists of spans (PART FROM TO BULGE), one for
each loop and each edge. (values CUT WHOLE): CUT are the new cycles, those that go around the cell in the order in
which it has them, WHOLE the indices of the loops that stay as they are; :NONE when nothing is cut."
  (flet ((sourced (kind lists)
           (loop for spans in lists for i from 0
                 collect (loop for (part . span) in spans collect (cons (list kind i part) span)))))
    (let* ((own (sourced :loop loops)) (cutting (apply #'append (sourced :edge edges))) (all-own (apply #'append own)))
      (unless (%inside-loops-p loops pick) (return-from %trimmed-loops :none))
      (flet ((pieces-of (span others)
               (%split-span span (loop for other in others
                                       unless (eq other span) append (%spans-meet span other)))))
        (let* ((own-pieces (loop for span in all-own append (pieces-of span cutting)))
               (edge-pieces
                 (loop with kept = '()
                       for span in cutting
                       do (dolist (piece (pieces-of span (append all-own cutting)))
                            (let ((middle (%point-of-span (%piece-span piece) 1/2)))
                              (flet ((on-p (span) (< (nth-value 1 (%place-on-span span middle)) 1d-7)))
                                (when (and (%inside-loops-p loops middle) (notany #'on-p all-own)
                                           (notany (lambda (piece) (on-p (%piece-span piece))) kept))
                                  (push piece kept)))))
                       finally (return (nreverse kept))))
               (pieces (append own-pieces edge-pieces)))
          (%number-the-ends pieces)
          (setf pieces (%without-loose-ends pieces))
          (unless (find :edge pieces :key (lambda (piece) (first (piece-source piece)))) (return-from %trimmed-loops :none))
          (multiple-value-bind (cycles twins) (%cycles pieces)
            (let* ((cell (%cell-at cycles pick)) (gone (make-hash-table)) (order '()))
              ;; AutoCAD does not take a cell with an island out
              (when (or (null cell) (and (rest cell) (not (%command-bricscad-p)))) (return-from %trimmed-loops :none))
              (dolist (cycle cell)
                ;; from its first piece of a loop on
                (let ((first (%first-by-source cycle :loop nil)))
                  (dolist (half (%from-piece cycle (lambda (piece) (eq piece first))))
                    (setf (gethash half gone) t) (push half order))))
              (setf order (nreverse order))
              (let* ((bounds (loop for half in order
                                   for twin = (gethash half twins)
                                   ;; what has the cell at one side only, seen from the other one
                                   when (and (eq :edge (first (piece-source half))) (not (gethash twin gone)))
                                     collect twin))
                     (stay (loop for piece in own-pieces
                                 unless (or (gethash piece gone) (gethash (gethash piece twins) gone)) collect piece))
                     (touched (remove-duplicates
                               (loop for piece in own-pieces
                                     when (or (gethash piece gone) (gethash (gethash piece twins) gone))
                                       collect (second (piece-source piece))))))
                (if (null bounds)
                    :none
                    (values
                     ;; the loops go with the hatch at their left, as the bounds do
                     (%chain-pieces
                      (append bounds
                              (loop for piece in stay
                                    when (member (second (piece-source piece)) touched)
                                      collect (if (%hatch-at-left-p loops piece) piece (gethash piece twins)))))
                     (loop for i from 0 below (length loops) unless (member i touched) collect i)))))))))))

(defun %hatch-at-left-p (loops piece)
  (let* ((span (%piece-span piece)) (middle (%point-of-span span 1/2)) (way (%span-way span middle))
         (step (* 1d-4 (%distance-2d (piece-from piece) (piece-to piece)))))
    (%inside-loops-p loops (list (- (first middle) (* step (second way))) (+ (second middle) (* step (first way)))))))

(defun %turned-cycle (cycle) (reverse (mapcar #'%turned-piece cycle)))

(defun %trim-hatch-at (host entity pick edges)
  "Take the cell of the hatch ENTITY at PICK out, between EDGES: :NONE when they leave no cell, else NIL."
  (let* ((data (entity-handle-data entity)) (loops (%hatch-loops data))
         (associative (eql 1 (%group data 71 0))) (bricscad (%command-bricscad-p))
         (island-p (lambda (groups) (logtest 16 (%group groups 92 0))))
         ;; AutoCAD leaves the islands as they are, also where the hatch around them goes
         (still (if bricscad '() (remove-if-not island-p loops)))
         (loops (if bricscad loops (remove-if island-p loops)))
         (spans (mapcar #'%hatch-loop-spans loops))
         (points (loop for span in (apply #'append spans) collect (second span) collect (third span)))
         (edges (remove (entity-handle-id entity) edges :key #'entity-handle-id :test #'equal)))
    (if (or (null pick) (null points) (some #'null spans))
        :none
        (let* ((middle (first points)) (reach (+ 1 (* 4 (reduce #'max (mapcar (lambda (point) (%distance-2d middle point)) points)))))
               (curves (loop for edge in edges
                             append (loop for curve in (%edge-curves host edge)
                                          for spans = (%edge-spans curve (+ reach (%vlen (%v- (%xy (or (%entity-group-value curve 10) '(0 0)))
                                                                                             middle))))
                                          when spans collect (cons (entity-handle-id edge) spans)))))
          (when still
            (%report-edit-option "TRIM of a hatch with islands" "the islands stay as they are" "they are cut too"))
          (multiple-value-bind (cut whole) (%trimmed-loops spans (mapcar #'rest curves) (%xy pick))
            (if (eq :none cut)
                :none
                (progn
                  (%report-edit-option "TRIM of a hatch" "its loops that are cut become edges" "they are polylines")
                  (funcall '%set-hatch-data host entity
                           (%with-hatch-loops data
                                              (append still (%loops-in-order loops spans cut whole curves associative))
                                              associative))
                  (%note-entity-modified entity)
                  nil)))))))

(defun %loops-in-order (loops spans cut whole curves associative)
  "The groups of the loops of a hatch that is cut, as the product orders and writes them."
  (let ((bricscad (%command-bricscad-p)))
    (labels ((edge-only-p (cycle) (every (lambda (piece) (eq :edge (first (piece-source piece)))) cycle))
             (sources (cycle)
               ;; the entities a loop comes from: those of the loops, then the edges
               (if associative
                   (let ((handles (remove-duplicates
                                   (loop for kind in '(:loop :edge)
                                         append (loop for piece in cycle for (of index) = (piece-source piece)
                                                      when (eq of kind)
                                                        append (if (eq kind :loop)
                                                                   (loop for (code . value) in (nth index loops)
                                                                         when (eql code 330) collect value)
                                                                   (list (first (nth index curves))))))
                                   :test #'equal :from-end t)))
                     (cons (cons 97 (length handles)) (mapcar (lambda (handle) (cons 330 handle)) handles)))
                   (list (cons 97 0))))
             (flags (island) (logior (if island (if bricscad 16 1) 1) (if associative 4 0)))
             (written (cycle island)
               (append (funcall (if bricscad #'%polyline-loop-groups #'%edge-loop-groups) cycle
                                (if (and island bricscad) (logandc2 (flags t) 1) (flags island)))
                       (sources cycle)))
             (place (cycle)
               (let ((first (if (and bricscad (edge-only-p cycle))
                                (first (sort (copy-list cycle) #'> :key (lambda (piece) (first (piece-from piece)))))
                                (start-of cycle))))
                 (cond ((null first) cycle)
                       ;; AutoCAD goes along an arc of an edge counter-clockwise, and the loop with it
                       ((and (not bricscad) (eq :edge (first (piece-source first))) (minusp (piece-bulge first)))
                        (let ((turned (%turned-cycle cycle)))
                          (%from-piece turned (lambda (piece) (and (equal (piece-source piece) (piece-source first))
                                                                   (equal (piece-to piece) (piece-from first)))))))
                       (t (%from-piece cycle (lambda (piece) (eq piece first)))))))
             (start-of (cycle)
               (if bricscad
                   ;; the first corner that was there
                   (or (%first-by-source (remove-if-not #'corner-p cycle) :loop nil) (%first-by-source cycle :loop nil))
                   (%first-by-source cycle :edge t)))
             (corner-p (piece)
               (destructuring-bind (kind index part) (piece-source piece)
                 (and (eq :loop kind) (equal (piece-from piece) (second (find part (nth index spans) :key #'first))))))
             (whole-cycle (index)
               (loop for (part from to bulge) in (nth index spans)
                     collect (make-piece :source (list :loop index part) :from from :to to :bulge bulge))))
      (let* ((new (loop for cycle in cut
                        for island = (and (edge-only-p cycle) (minusp (%signed-area cycle)))
                        ;; both write an island that an edge makes counter-clockwise
                        for placed = (place (if island (%turned-cycle cycle) cycle))
                        collect (list* island placed (written placed island))))
             (kept (loop for index in whole
                         for groups = (nth index loops)
                         collect (cons index
                                       ;; AutoCAD writes the one around a new island as edges too
                                       (if (and (not bricscad)
                                                (some (lambda (loop)
                                                        (and (first loop)
                                                             (%inside-pieces-p (whole-cycle index)
                                                                               (piece-from (first (second loop))))))
                                                      new))
                                           (cons :after (written (whole-cycle index) nil))
                                           (cons :before groups))))))
        (if bricscad
            ;; as the loops were, then the new islands
            (flet ((index (loop) (let ((source (piece-source (first (second loop))))) (and (eq :loop (first source)) source))))
              (append (mapcar #'cdr
                              (sort (append (loop for (index nil . groups) in kept collect (cons (list :loop index 0) groups))
                                            (loop for loop in new when (index loop) collect (cons (index loop) (cddr loop))))
                                    #'%source-before-p :key #'car))
                      (loop for loop in new unless (index loop) collect (cddr loop))))
            (append (loop for (nil when . groups) in kept when (eq when :before) collect groups)
                    (mapcar #'cddr new)
                    (loop for (nil when . groups) in kept when (eq when :after) collect groups)))))))

(defun %with-hatch-loops (data loops associative)
  "The DATA of a hatch with other LOOPS. BricsCAD forgets its seed points; an associative one gets a new one."
  (let* ((start (position 91 data :key #'car)) (end (position 75 data :key #'car :start start))
         (tail (subseq data end)) (seeds (position 98 tail :key #'car))
         (points (loop for groups in loops
                       append (loop for (code . value) in groups when (member code '(10 11)) collect value))))
    (append (subseq data 0 start) (list (cons 91 (length loops))) (apply #'append loops)
            (cond ((not (and seeds (or associative (%command-bricscad-p)))) tail)
                  (t (append (subseq tail 0 seeds)
                             (if associative
                                 (flet ((middle (key) (/ (+ (reduce #'min points :key key) (reduce #'max points :key key)) 2)))
                                   (list (cons 98 1) (cons 10 (%xyz (list (middle #'first) (middle #'second))))))
                                 (list (cons 98 0)))
                             ;; what comes after the seed points
                             (member-if-not (lambda (pair) (eql 10 (car pair))) (nthcdr (1+ seeds) tail))))))))
