;;;; command-connect.lisp -- CONNECT and LCONNECT of BricsCAD; ISODRAFT, CVADD and CVREMOVE of AutoCAD.
;;;; Measured in AutoCAD 2022, BricsCAD V25 and V27: probes/sunset/probe-more-commands-38.lsp and -39.lsp.

(in-package #:clautolisp.cador)

;;; --- CONNECT --------------------------------------------------------------------------------------------------------
;;;
;;; Each free end of the curves goes with the nearest end of another one, when it is the nearest for that one too. The two curves are
;;; made longer or shorter up to the point where they, going on, meet, and become one polyline; two lines on one line become one line.

(defstruct (chain (:conc-name chain-))
  "Curves that are put together: the ENTITY that stays, its KIND, their VERTICES, as in command-pedit.lisp, the MEMBERS from the start on,
and the ends, (NUMBER . :START) or (NUMBER . :END) of the curves, that START and END are."
  entity kind vertices members start end closed changed)

(defun %chain-of (host entity number)
  "The chain of a line, an arc or an open polyline, or NIL."
  (let* ((kind (entity-handle-kind entity)) (data (entity-handle-data entity)) (normal (%3d (%group data 210 '(0 0 1))))
         (vertices (and (member kind '(:line :arc :lwpolyline :polyline))
                        (%joinable-vertices host entity normal (%curve-elevation entity)))))
    (when (rest vertices)
      (make-chain :entity entity :kind kind :members (list entity) :start (cons number :start) :end (cons number :end)
                  :vertices (loop for (point from to bulge) in vertices
                                  collect (list point (or from 0.0d0) (or to 0.0d0) bulge))))))

(defun %curve-elevation (entity)
  (let ((data (entity-handle-data entity)))
    (if (member (entity-handle-kind entity) '(:line :arc)) (third (%3d (%group data 10))) (%pedit-elevation data))))

(defun %same-plane-p (one other)
  (and (< (abs (- (%curve-elevation one) (%curve-elevation other))) 1d-9)
       (< (%vlen (%v- (%3d (%group (entity-handle-data one) 210 '(0 0 1))) (%3d (%group (entity-handle-data other) 210 '(0 0 1))))) 1d-9)))

(defun %chain-end (chain end) (first (if (eq :start end) (first (chain-vertices chain)) (car (last (chain-vertices chain))))))

(defun %linked-ends (chains)
  "The pairs of ends that are the nearest to each other, the shortest distance first: ((NUMBER . END) (NUMBER . END))."
  (let ((pairs '()) (nearest (make-hash-table :test 'equal)))
    (loop for (one . others) on chains
          do (dolist (other (reverse others))
               (when (%same-plane-p (chain-entity one) (chain-entity other))
                 (dolist (there '(:end :start))
                   (dolist (here '(:end :start))
                     (push (list (%vlen (%v- (%chain-end one here) (%chain-end other there)))
                                 (if (eq :start here) (chain-start one) (chain-end one))
                                 (if (eq :start there) (chain-start other) (chain-end other)))
                           pairs))))))
    ;; one of two that are as near as each other is the first one
    (setf pairs (stable-sort (nreverse pairs) (lambda (a b) (< a (- b 1d-9))) :key #'first))
    (dolist (pair pairs)
      (dolist (end (rest pair)) (unless (gethash end nearest) (setf (gethash end nearest) pair))))
    (loop for pair in pairs
          when (every (lambda (end) (eq pair (gethash end nearest))) (rest pair)) collect (rest pair))))

(defun %segments-meet (one other near)
  "Where the lines or the circles of two segments, (FROM TO BULGE), meet: the point nearest to NEAR, or NIL."
  (destructuring-bind ((a b p) (c d q)) (list one other)
    (flet ((circle (from to bulge) (multiple-value-bind (centre radius) (%bulge-arc (%3d from) (%3d to) bulge) (list centre radius)))
           (line-and-circle (a b centre radius)
             (let* ((way (%vunit (%v- (%xy b) (%xy a)))) (from (%v- (%xy centre) (%xy a)))
                    (along (%dot-product from way)) (foot (%v+ (%xy a) (%v* along way)))
                    (rest (- (* radius radius) (expt (%vlen (%v- (%xy centre) foot)) 2))))
               (cond ((< (abs rest) 1d-9) (list foot))
                     ((minusp rest) '())
                     (t (list (%v+ foot (%v* (sqrt rest) way)) (%v- foot (%v* (sqrt rest) way))))))))
      (%nearest-of near
                   (cond ((and (zerop p) (zerop q))
                          (let ((point (%line-intersection-point (%xy a) (%xy b) (%xy c) (%xy d)))) (and point (list point))))
                         ((zerop p) (apply #'line-and-circle a b (circle c d q)))
                         ((zerop q) (apply #'line-and-circle c d (circle a b p)))
                         (t (destructuring-bind (((x y &rest h) r) ((u v &rest i) s)) (list (circle a b p) (circle c d q))
                              (declare (ignore h i))
                              (mapcar #'%xy (%circles-meet x y r u v s)))))))))

(defun %segments-on-one-carrier-p (one other)
  "Whether two segments are on one line or on one circle."
  (destructuring-bind ((a b p) (c d q)) (list one other)
    (cond ((and (zerop p) (zerop q))
           (let ((way (%vunit (%v- (%xy b) (%xy a)))))
             (every (lambda (point) (let ((to (%v- (%xy point) (%xy a))))
                                      (< (abs (- (* (first way) (second to)) (* (second way) (first to)))) 1d-9)))
                    (list c d))))
          ((or (zerop p) (zerop q)) nil)
          (t (multiple-value-bind (centre radius) (%bulge-arc (%3d a) (%3d b) p)
               (multiple-value-bind (other-centre other-radius) (%bulge-arc (%3d c) (%3d d) q)
                 (and (< (%vlen (%v- centre other-centre)) 1d-9) (< (abs (- radius other-radius)) 1d-9)
                      (eq (plusp p) (plusp q)))))))))

(defun %bulge-between (segment from to)
  "The bulge of the arc on the circle of SEGMENT, in its direction, between two points of it; 0 for a line."
  (destructuring-bind (a b bulge) segment
    (if (zerop bulge)
        0.0d0
        (let ((centre (%bulge-arc (%3d a) (%3d b) bulge)))
          (flet ((angle (point) (atan (- (second point) (second centre)) (- (first point) (first centre)))))
            (let ((turn (mod (* (signum bulge) (- (angle to) (angle from))) (* 2 pi))))
              (* (signum bulge) (tan (/ (if (< (- (* 2 pi) turn) 1d-9) 0 turn) 4)))))))))

(defun %end-segment (chain end)
  "The first or the last segment of CHAIN: (FROM TO BULGE)."
  (destructuring-bind (one other) (if (eq :start end) (subseq (chain-vertices chain) 0 2) (last (chain-vertices chain) 2))
    (list (first one) (first other) (fourth one))))

(defun %move-chain-end (chain end point)
  "The first or the last segment of CHAIN goes to POINT now."
  (let* ((segment (%end-segment chain end)) (vertices (mapcar #'copy-list (chain-vertices chain)))
         (part (if (eq :start end) vertices (last vertices 2))))
    (setf (fourth (first part)) (if (eq :start end)
                                    (%bulge-between segment point (second segment))
                                    (%bulge-between segment (first segment) point))
          (first (if (eq :start end) (first part) (second part))) point
          (chain-vertices chain) vertices)))

(defun %turned-chain (chain)
  (setf (chain-vertices chain) (%turned-vertices (chain-vertices chain)) (chain-members chain) (reverse (chain-members chain)))
  (rotatef (chain-start chain) (chain-end chain))
  chain)

(defun %swap-line-ends-p (chain end point)
  "Whether the part of a line that stays begins with the other end: it is the longer one."
  (and (eq :line (chain-kind chain)) (null (rest (chain-members chain)))
       (< (%vlen (%v- point (%chain-end chain (if (eq :start end) :end :start)))) (- (%vlen (%v- point (%chain-end chain end))) 1d-9))))

(defun %joined-chain (one one-end other other-end)
  "The chain of ONE, which comes first in the list, and OTHER, whose ends go to each other, or NIL when they do not meet."
  (let* ((here (%end-segment one one-end)) (there (%end-segment other other-end))
         (a (%chain-end one one-end)) (b (%chain-end other other-end)) (gap (%vlen (%v- a b)))
         (straight (%segments-on-one-carrier-p here there))
         (point (cond (straight nil) ((< gap 1d-9) a) (t (%segments-meet here there (%v* 0.5d0 (%v+ a b)))))))
    (when (and straight (not (zerop (third here))))
      (%report-edit-option "CONNECT of two arcs of one circle" "an unknown command" "one arc in V27, nothing in V25")
      (when (< (or (%current-dialect-version) 27) 26) (return-from %joined-chain nil)))
    (when (or straight point)
      (unless straight
        (when (%swap-line-ends-p one one-end point)
          (setf one-end (if (eq :start one-end) :end :start)))
        (when (%swap-line-ends-p other other-end point)
          (setf other-end (if (eq :start other-end) :end :start)))
        (%move-chain-end one one-end point)
        (%move-chain-end other other-end point))
      ;; what comes first keeps its direction, or ONE does when both have the same end there
      (multiple-value-bind (before after)
          (cond ((and (eq :end one-end) (eq :start other-end)) (values one other))
                ((and (eq :start one-end) (eq :end other-end)) (values other one))
                ((eq :start one-end) (values (%turned-chain other) one))
                (t (values one (%turned-chain other))))
        (let* ((both-lines (and straight (eq :line (chain-kind one)) (eq :line (chain-kind other))))
               (both-arcs (and straight (eq :arc (chain-kind one)) (eq :arc (chain-kind other))))
               (keeper (cond (both-lines other) (both-arcs one)
                             ((member (chain-kind one) '(:lwpolyline :polyline)) one)
                             ((member (chain-kind other) '(:lwpolyline :polyline)) other)))
               (left (chain-vertices before)) (right (chain-vertices after)))
          (make-chain :entity (if keeper (chain-entity keeper) (first (chain-members before)))
                      :kind (if keeper (chain-kind keeper) :new) :changed t
                      :members (append (chain-members before) (chain-members after))
                      :start (chain-start before) :end (chain-end after)
                      :vertices (if straight
                                    (let ((from (first (car (last left 2)))) (to (first (second right))))
                                      (append (butlast left 2)
                                              (list (append (list from) (subseq (car (last left 2)) 1 3)
                                                            (list (%bulge-between (%end-segment before :end) from to))))
                                              (rest right)))
                                    (append (butlast left) right))))))))

(defun %close-chain (chain)
  "The ends of CHAIN go to each other."
  (let ((a (%chain-end chain :start)) (b (%chain-end chain :end)))
    (when (nthcdr 2 (chain-vertices chain))
      (let ((point (if (< (%vlen (%v- a b)) 1d-9)
                       a
                       (%segments-meet (%end-segment chain :start) (%end-segment chain :end) (%v* 0.5d0 (%v+ a b))))))
        (when point
          (%move-chain-end chain :start point)
          (%move-chain-end chain :end point)
          (setf (chain-vertices chain) (butlast (chain-vertices chain)) (chain-closed chain) t (chain-changed chain) t))))))

(defun %put-connected-chain (host chain)
  "Make the entity of CHAIN; its other members go away."
  (let ((entity (chain-entity chain)) (vertices (chain-vertices chain)) (gone (chain-members chain)))
    (case (chain-kind chain)
      (:line (let ((height (%curve-elevation entity)))
               (loop for code in '(10 11) for (point) in vertices
                     do (%entity-set-group entity code (append (%xy point) (list height))))
               (%note-entity-modified entity)))
      (:arc (multiple-value-bind (centre radius from to)
                (%bulge-arc (%3d (first (first vertices))) (%3d (first (second vertices))) (fourth (first vertices)))
              (declare (ignore centre radius))
              (flet ((angle (angle) (let ((angle (mod angle (* 2 pi)))) (if (< (- (* 2 pi) angle) 1d-9) 0.0d0 angle))))
                (%entity-set-group entity 50 (angle from))
                (%entity-set-group entity 51 (angle to)))
              (%note-entity-modified entity)))
      (:new (%polyline-of-curve host entity)
       (setf gone (remove entity gone) entity (%last-entity host))
       (%make-light host entity vertices (chain-closed chain)))
      (t (%make-light host entity vertices (chain-closed chain))
         (%note-entity-modified entity)))
    (dolist (member (remove entity gone)) (%erase-entity-and-run host member))))

(defun %connect (host entities)
  (let* ((chains (loop for entity in entities for number from 0
                       for chain = (%chain-of host entity number) when chain collect chain))
         (pairs (%linked-ends chains)))
    (flet ((with-end (end)
             (dolist (chain chains)
               (cond ((equal end (chain-start chain)) (return (values chain :start)))
                     ((equal end (chain-end chain)) (return (values chain :end)))))))
      (loop for (a b) in pairs
            do (multiple-value-bind (one one-end) (with-end a)
                 (multiple-value-bind (other other-end) (with-end b)
                   (cond ((or (null one) (null other) (chain-closed one)))
                         ((eq one other) (%close-chain one))
                         (t (when (< (position other chains) (position one chains))
                              (rotatef one other) (rotatef one-end other-end))
                            (let ((new (%joined-chain one one-end other other-end)))
                              (when new
                                ;; a new polyline is the last one
                                (setf chains
                                      (if (eq :new (chain-kind new))
                                          (append (remove one (remove other chains)) (list new))
                                          (let ((place (if (eq (chain-entity new) (chain-entity one)) one other)))
                                            (substitute new place (remove (if (eq place one) other one) chains)))))))))))))
    (dolist (chain chains) (when (chain-changed chain) (%put-connected-chain host chain)))))

(defun %cmd-connect (host tokens)
  "CONNECT: lines, arcs and open polylines, or Entire drawing, which RETURN means."
  (cond ((or (null tokens) (%note-input-end (first tokens))) '())
        ((or (equal "" (first tokens)) (%command-option-p (first tokens) "e" "entire"))
         (%connect host (reverse (%selectable-entities host)))
         (rest tokens))
        (t (multiple-value-bind (entities rest) (%command-selection host tokens)
             (%connect host entities)
             rest))))

(define-cador-command "CONNECT" '%cmd-connect)

;;; --- LCONNECT -------------------------------------------------------------------------------------------------------

(defstruct wall "An upright solid on a rectangle: its AXIS from START to END, half its WIDTH, and its heights."
  start end width low high)

(defun %wall-of (faces)
  "The WALL that the solid of FACES is, or NIL."
  (when (and (= 6 (length faces)) (every (lambda (face) (eq :plane (sface-kind face))) faces))
    (let* ((corners (%corners-of-faces faces)) (heights (mapcar #'third corners))
           (low (and heights (reduce #'min heights))) (high (and heights (reduce #'max heights)))
           (base (remove-duplicates (loop for corner in corners when (< (abs (- (third corner) low)) 1d-9) collect (%xy corner))
                                    :test (lambda (p q) (< (%vlen (%v- p q)) 1d-9)) :from-end t)))
      (when (and (= 4 (length base)) (every (lambda (z) (or (< (abs (- z low)) 1d-9) (< (abs (- z high)) 1d-9))) heights))
        ;; from the first corner: the nearest one across, the next one along
        (destructuring-bind (corner across along far)
            (cons (first base) (sort (copy-list (rest base)) #'< :key (lambda (p) (%vlen (%v- p (first base))))))
          (when (and (< (abs (%dot-product (%v- across corner) (%v- along corner))) 1d-9)
                     (< (%vlen (%v- far (%v- (%v+ across along) corner))) 1d-9)
                     (< (+ 1d-9 (%vlen (%v- across corner))) (%vlen (%v- along corner))))
            (make-wall :start (%v* 0.5d0 (%v+ corner across)) :end (%v* 0.5d0 (%v+ along far))
                       :width (/ (%vlen (%v- across corner)) 2) :low low :high high)))))))

(defun %walls-meeting (one other how)
  "The faces of the two walls with the corner HOW: 0 mitred, 1 the second goes through, 2 the first does, 3 they only touch; or NIL."
  (let ((point (%line-intersection-point (wall-start one) (wall-end one) (wall-start other) (wall-end other))))
    (when (and point (< (abs (- (wall-low one) (wall-low other))) 1d-9) (< (abs (- (wall-high one) (wall-high other))) 1d-9))
      (flet ((far (wall)
               ;; the end that stays: the farther one, the last one when they are as far
               (if (< (+ 1d-9 (%vlen (%v- (wall-end wall) point))) (%vlen (%v- (wall-start wall) point))) (wall-start wall) (wall-end wall)))
             (side (wall far sign)
               ;; the line of a long side, from the corner on: (POINT WAY)
               (let ((way (%vunit (%v- far point))))
                 (list (%v+ far (%v* (* sign (wall-width wall)) (list (- (second way)) (first way)))) way)))
             (cross (a b) (%line-intersection-point (first a) (%v+ (first a) (second a)) (first b) (%v+ (first b) (second b)))))
        (let* ((far-one (far one)) (far-other (far other)) (way (%v- far-one point)) (to (%v- far-other point))
               ;; the side of each that looks at the other one is inside
               (turn (if (plusp (- (* (first way) (second to)) (* (second way) (first to)))) 1 -1))
               (inner-one (side one far-one turn)) (outer-one (side one far-one (- turn)))
               (inner-other (side other far-other (- turn))) (outer-other (side other far-other turn)))
          (flet ((faces (wall inner outer inner-end outer-end)
                   (let* ((ring (list (first outer) (first inner) inner-end outer-end))
                          (area (loop for (p q) on (append ring (list (first ring))) while q
                                      sum (- (* (first p) (second q)) (* (second p) (first q)))))
                          (ring (if (plusp area) ring (reverse ring))))
                     (%between-polygons (mapcar (lambda (p) (append (%xy p) (list (wall-low wall)))) ring)
                                        (mapcar (lambda (p) (append (%xy p) (list (wall-high wall)))) ring)))))
            (destructuring-bind (one-stop other-stop)
                (ecase how (0 '(:corner :corner)) (1 '(:inner :outer)) (2 '(:outer :inner)) (3 '(:inner :inner)))
              (flet ((ends (inner outer inner-across outer-across stop)
                       (ecase stop
                         (:corner (list (cross inner inner-across) (cross outer outer-across)))
                         (:inner (list (cross inner inner-across) (cross outer inner-across)))
                         (:outer (list (cross inner outer-across) (cross outer outer-across))))))
                (values (apply #'faces one inner-one outer-one (ends inner-one outer-one inner-other outer-other one-stop))
                        (apply #'faces other inner-other outer-other
                               (ends inner-other outer-other inner-one outer-one other-stop)))))))))))

(defun %cmd-lconnect (host tokens)
  "LCONNECT: two solids, then Switch for the next kind of corner until RETURN."
  (let ((*answers* tokens) (how 0))
    (catch 'no-more-answers
      (let* ((one (%next-pick host #'%solid-p)) (other (%next-pick host (lambda (entity) (and (%solid-p entity) (not (eq entity one)))))))
        (loop
          (multiple-value-bind (answer key) (%answer '() '(:switch "s" "switch"))
            (declare (ignore answer))
            (if (eq key :switch) (setf how (mod (1+ how) 4)) (return))))
        (let ((walls (mapcar (lambda (solid) (%wall-of (%solid-faces (entity-handle-data solid)))) (list one other))))
          (multiple-value-bind (first second) (and (every #'identity walls) (%walls-meeting (first walls) (second walls) how))
            (cond (first (%change-solid one first) (%change-solid other second))
                  (t (%command-notice host "LCONNECT: clautolisp connects two upright solids on rectangles, at one height, that are not parallel")))))))
    *answers*))

(define-cador-command "LCONNECT" '%cmd-lconnect)

;;; --- ISODRAFT -------------------------------------------------------------------------------------------------------

(defun %cmd-isodraft (host tokens)
  "ISODRAFT: Orthographic, or the isometric plane Left, Top or Right, in SNAPSTYL and SNAPISOPAIR; RETURN leaves them."
  (let* ((token (first tokens))
         (plane (cond ((%command-option-p token "l" "left") 0) ((%command-option-p token "t" "top") 1) ((%command-option-p token "r" "right") 2))))
    (cond ((or (null tokens) (%note-input-end token)) '())
          ((equal "" token) (rest tokens))
          (plane (cador-set-sysvar host "SNAPSTYL" 1)
                 (cador-set-sysvar host "SNAPISOPAIR" plane)
                 (rest tokens))
          ((%command-option-p token "o" "orthographic") (cador-set-sysvar host "SNAPSTYL" 0) (rest tokens))
          (t (%cmd-isodraft host (rest tokens))))))

(define-cador-command "ISODRAFT" '%cmd-isodraft)

;;; --- CVADD and CVREMOVE ---------------------------------------------------------------------------------------------

(defun %vertex-parameters (form)
  "The parameter that belongs to each control vertex: the mean of the knots it is made with."
  (let ((degree (sf-degree form)))
    (loop for i from 0 below (length (sf-controls form))
          collect (/ (loop for k from 1 to degree sum (aref (sf-knots form) (+ i k))) degree))))

(defun %put-spline-form (entity degree knots controls)
  "The SPLINE has these KNOTS and CONTROLS, (X Y Z W), and no fit points any more."
  (let* ((points (mapcar (lambda (control) (mapcar (lambda (x) (/ x (fourth control))) (subseq control 0 3))) controls))
         (weights (and (%group (entity-handle-data entity) 41) (mapcar #'fourth controls)))
         (data (remove-if (lambda (pair) (and (consp pair) (member (car pair) '(11 12 13)))) (entity-handle-data entity)))
         (flags (%group data 70 8)))
    (setf (entity-handle-data entity)
          (%put-groups (%with-spline-lists data knots points weights)
                       71 degree 74 0 70 (logior (logandc2 flags 24) (%spline-plane-flags points))))
    (%note-entity-modified entity)))

(defun %spline-to-edit-p (entity) (and (eq :spline (entity-handle-kind entity)) (%spline-form entity) t))

(defun %cmd-cvadd (host tokens)
  "CVADD: a spline and a point. The new control vertex is on the polygon of the others, at the parameter of the point of the spline that is
nearest; after insert Edit point it is the knot alone that is new, and the spline keeps its shape."
  (let ((*answers* tokens) (kink nil))
    (catch 'no-more-answers
      (let* ((entity (%next-pick host #'%spline-to-edit-p)) (form (%spline-form entity)) (point nil))
        (loop until point
              do (multiple-value-bind (answer key) (%answer '(:point) '(:edit "e" "editpoint"))
                   (cond (key (setf kink (not kink))) (answer (setf point answer)) (t (throw 'no-more-answers t)))))
        (let* ((u (%spline-place entity point)) (degree (sf-degree form)) (knots (coerce (sf-knots form) 'list))
               (controls (coerce (sf-controls form) 'list)) (places (%vertex-parameters form)) (after (position-if (lambda (k) (< u k)) knots)))
          (multiple-value-bind (from to) (%spline-ends form)
            (when (and after (< from u to))
              (let ((new-knots (append (subseq knots 0 after) (list u) (nthcdr after knots))) (i (position-if (lambda (g) (< u g)) places)))
                (cond (kink
                       (let ((all (coerce new-knots 'vector)))
                         (%put-spline-form entity degree new-knots
                                           (loop for i from 0 to (length controls)
                                                 for k = (loop for k from i to (+ i degree) when (< (aref all k) (aref all (1+ k))) return k)
                                                 for middle = (/ (+ (aref all k) (aref all (1+ k))) 2)
                                                 collect (%blossom form (%spline-span form middle)
                                                                   (loop for j from 1 to degree collect (aref all (+ i j))))))))
                      (i
                       (let* ((g (nth (1- i) places)) (h (nth i places)) (part (/ (- u g) (- h g))))
                         (%put-spline-form entity degree new-knots
                                           (append (subseq controls 0 i)
                                                   (list (mapcar (lambda (a b) (+ (* (- 1 part) a) (* part b))) (nth (1- i) controls) (nth i controls)))
                                                   (nthcdr i controls))))))))))))
    *answers*))

(defun %cmd-cvremove (host tokens)
  "CVREMOVE: a spline and a point. The control vertex that belongs to it goes away, and the inner knot nearest to its parameter; without an
inner knot the degree gets lower."
  (let ((*answers* tokens))
    (catch 'no-more-answers
      (let* ((entity (%next-pick host #'%spline-to-edit-p)) (form (%spline-form entity)) (point (%answer '(:point))))
        (when point
          (let* ((u (%spline-place entity point)) (degree (sf-degree form)) (controls (coerce (sf-controls form) 'list))
                 (places (%vertex-parameters form)) (knots (coerce (sf-knots form) 'list)))
            (flet ((nearest (u numbers) (let ((least (reduce #'min (mapcar (lambda (n) (abs (- n u))) numbers))))
                                          (position-if (lambda (n) (<= (abs (- n u)) (+ least 1d-12))) numbers))))
              (let* ((i (nearest u places)) (left (append (subseq controls 0 i) (nthcdr (1+ i) controls)))
                     (inner (subseq knots (1+ degree) (length controls))))
                (cond ((null (rest left)) (%note-refused-input "the last two control vertices, for CVREMOVE"))
                      (inner (let ((k (+ 1 degree (nearest (nth i places) inner))))
                               (%put-spline-form entity degree (append (subseq knots 0 k) (nthcdr (1+ k) knots)) left)))
                      (t (%put-spline-form entity (1- degree) (butlast (rest knots)) left)))))))))
    *answers*))

(define-cador-command "CVADD" '%cmd-cvadd)
(define-cador-command "CVREMOVE" '%cmd-cvremove)
