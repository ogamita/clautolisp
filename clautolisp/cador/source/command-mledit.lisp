;;;; command-mledit.lisp -- -MLEDIT: crossings, tees, corners, vertices and cuts of multilines.
;;;; Measured on AutoCAD 2022, which alone has it: probes/sunset/probe-mledit.lsp and -2.lsp. Cut Single, Cut All and
;;;; Weld All changed nothing there, where nothing is displayed: they are from the documentation.

(in-package #:clautolisp.cador)

(defstruct (mline-vertex (:conc-name mlv-))
  "A vertex: where it is, the direction of its segment, that of its joint, and for each line (DISTANCE . PLACES), the
distance on the joint and the places along the segment where the line starts, stops, starts again...; FILLS are the
groups 75 and 42 of each line."
  point way joint lines fills)

(defun %mline-read (data)
  "(values HEAD VERTICES) of the groups of an MLINE."
  (let* ((start (position 11 data :key #'car)) (vertices '()) (current nil) (line nil))
    (flet ((end-line ()
             (when line
               (push (cons (first (car line)) (rest (car line))) (mlv-lines current))
               (push (reverse (cdr line)) (mlv-fills current))
               (setf line nil)))
           (end-vertex ()
             (when current
               (setf (mlv-lines current) (reverse (mlv-lines current))
                     (mlv-fills current) (reverse (mlv-fills current)))
               (push current vertices))))
      (dolist (pair (and start (nthcdr start data)))
        (case (car pair)
          (11 (end-line) (end-vertex) (setf current (make-mline-vertex :point (%3d (cdr pair)))))
          (12 (setf (mlv-way current) (%3d (cdr pair))))
          (13 (setf (mlv-joint current) (%3d (cdr pair))))
          (74 (end-line) (setf line (list '())))
          (41 (setf (car line) (append (car line) (list (cdr pair)))))
          ((75 42) (when line (push pair (cdr line))))))
      (end-line) (end-vertex))
    (values (subseq data 0 (or start (length data))) (reverse vertices))))

(defun %mline-written (head vertices flags)
  "The groups of an MLINE with HEAD, but for its flags, and VERTICES."
  (append (loop for pair in head
                collect (case (car pair)
                          (71 (cons 71 flags))
                          (72 (cons 72 (length vertices)))
                          (10 (cons 10 (copy-list (mlv-point (first vertices)))))
                          (t pair)))
          (loop for vertex in vertices
                append (list (cons 11 (mlv-point vertex)) (cons 12 (mlv-way vertex)) (cons 13 (mlv-joint vertex)))
                append (loop for line in (mlv-lines vertex)
                             for fill = (or (nth (position line (mlv-lines vertex)) (mlv-fills vertex)) (list (cons 75 0)))
                             collect (cons 74 (length line))
                             append (loop for x in line collect (cons 41 (float x 1.0d0)))
                             append fill))))

(defun %mline-start (vertex line)
  "Where the line number LINE of the segment of VERTEX starts."
  (%v+ (mlv-point vertex) (%v* (first (nth line (mlv-lines vertex))) (mlv-joint vertex))))

(defun %mline-left (vertex)
  (destructuring-bind (x y &rest more) (mlv-way vertex)
    (declare (ignore more))
    (list (- y) x 0.0d0)))

(defun %mline-offset (vertex line)
  "How far on the left of the points of the multiline its line number LINE is."
  (* (first (nth line (mlv-lines vertex))) (%dot-product (mlv-joint vertex) (%mline-left vertex))))

(defun %mline-meeting (point way other other-way)
  "How far along WAY from POINT the line through OTHER, along OTHER-WAY, is crossed; NIL when they are parallel."
  (flet ((cross (a b) (- (* (first a) (second b)) (* (second a) (first b)))))
    (let ((turn (cross way other-way)))
      (when (< 1d-9 (abs turn))
        (/ (cross (%v- other point) other-way) turn)))))

(defun %mline-segment-at (vertices pick)
  "(values NUMBER PLACE) of the segment of VERTICES nearest to the point PICK, and of PICK along it."
  (let ((best nil) (number 0) (place 0.0d0) (pick (%3d pick)))
    (loop for (a b) on vertices while b
          for i from 0
          for length = (%distance-2d (mlv-point a) (mlv-point b))
          for along = (%dot-product (%v- pick (mlv-point a)) (mlv-way a))
          for near = (%v+ (mlv-point a) (%v* (min length (max 0 along)) (mlv-way a)))
          for distance = (%distance-2d pick near)
          when (or (null best) (< distance best))
            do (setf best distance number i place along))
    (values number place)))

;;; --- The places where a line is drawn --------------------------------------------------------------------

(defun %places-without (places from to)
  "PLACES, start, stop, start..., of a line that is not drawn between FROM and TO any more."
  (let ((parts '()))
    (loop for (start stop) on places by #'cddr
          do (when (< start from) (push (list start (if stop (min stop from) from)) parts))
             (cond ((null stop) (push (list (max start to)) parts))
                   ((< to stop) (push (list (max start to) stop) parts))))
    (loop for part in (reverse parts) append part)))

(defun %places-with (places from to)
  "PLACES of a line that is drawn between FROM and TO too."
  (loop with result = (list (first places))
        for (stop start) on (rest places) by #'cddr
        do (cond ((null start) (setf result (append result (list stop))))
                 ((or (<= to stop) (<= start from)) (setf result (append result (list stop start))))
                 (t (when (< stop from) (setf result (append result (list stop from))))
                    (when (< to start) (setf result (append result (list to start))))))
        finally (return result)))

(defun %cut-mline (vertex line from to)
  (when (and from to)
    (let ((pair (nthcdr line (mlv-lines vertex))))
      (setf (car pair) (cons (first (car pair)) (%places-without (rest (car pair)) (min from to) (max from to)))))))

;;; --- Two multilines --------------------------------------------------------------------------------------

(defstruct (mline-side (:conc-name mls-))
  "One of two multilines: its entity, the groups before its vertices, its vertices, the number of the segment that was
picked, the place of the pick and that of the crossing along it."
  entity head vertices number pick crossing)

(defun %mline-side (entity pick)
  (multiple-value-bind (head vertices) (%mline-read (entity-handle-data entity))
    (when (rest vertices)
      (multiple-value-bind (number place) (%mline-segment-at vertices pick)
        (make-mline-side :entity entity :head head :vertices vertices :number number :pick place)))))

(defun %mls-vertex (side) (nth (mls-number side) (mls-vertices side)))
(defun %mls-count (side) (length (mlv-lines (%mls-vertex side))))
(defun %mls-keeps-start-p (side) (< (mls-pick side) (mls-crossing side)))
(defun %mls-closed-p (side) (logtest 2 (%group (mls-head side) 71 0)))

(defun %mls-place (side line other other-line)
  "Where the line number LINE of SIDE crosses the line OTHER-LINE of OTHER."
  (let ((a (%mls-vertex side)) (b (%mls-vertex other)))
    (%mline-meeting (%mline-start a line) (mlv-way a) (%mline-start b other-line) (mlv-way b))))

(defun %mls-write (side &optional (flags (%group (mls-head side) 71 1)))
  (%change-entity (mls-entity side) (%mline-written (mls-head side) (mls-vertices side) flags)))

(defun %mls-cut-between (side line other one two)
  "Cut the line LINE of SIDE between the lines ONE and TWO of OTHER, when that is on its segment."
  (let* ((a (%mls-place side line other one)) (b (%mls-place side line other two))
         (vertex (%mls-vertex side)) (next (nth (1+ (mls-number side)) (mls-vertices side)))
         (length (%dot-product (%v- (%mline-start next line) (%mline-start vertex line)) (mlv-way vertex))))
    (when (and a b (< (min a b) length) (< 0 (max a b)))
      (%cut-mline vertex line a b))))

(defun %mls-partners (side other line merged)
  "The two lines of OTHER between which the line LINE of SIDE is cut: the outer ones or, MERGED, those as far from
the outside as it is. NIL when that is only one."
  (let* ((level (if merged (min line (- (%mls-count side) 1 line)) 0)) (last (- (%mls-count other) 1 level)))
    (and (< level last) (list level last))))

(defun %mls-cross (first second way)
  "WAY is :CLOSED, :OPEN or :MERGED."
  (let ((cuts '()))
    (flet ((note (side other lines)
             (dolist (line lines)
               (let ((partners (%mls-partners side other line (eq way :merged))))
                 (when partners (push (list* side line other partners) cuts))))))
      (note first second (loop for i below (%mls-count first) collect i))
      (case way
        (:open (note second first (list 0 (1- (%mls-count second)))))
        (:merged (note second first (loop for i below (%mls-count second) collect i))))
      (dolist (cut cuts) (apply #'%mls-cut-between cut))
      (%mls-write first)
      (unless (eq way :closed) (%mls-write second)))))

(defun %mls-end-at-crossing (side stops)
  "Make SIDE end where it crosses the other one, on the side of its pick. STOPS has for each line its place there, or NIL
for a line that goes to the new vertex."
  (let* ((vertex (%mls-vertex side)) (number (mls-number side)) (start (%mls-keeps-start-p side))
         (point (%v+ (mlv-point vertex) (%v* (mls-crossing side) (mlv-way vertex))))
         (left (%mline-left vertex)) (flags (%group (mls-head side) 71 1))
         (lines (loop for line below (%mls-count side)
                      for offset = (%mline-offset vertex line)
                      for stop in stops
                      for old = (nth line (mlv-lines vertex))
                      ;; from the place of the line on its segment to that from the new vertex
                      for shift = (%dot-product (%v- (%v+ point (%v* offset left)) (%mline-start vertex line)) (mlv-way vertex))
                      for past = (and stop (- stop shift))
                      collect (cond ((not start)
                                     (let ((places (if stop
                                                       (let ((rest (%places-without (rest old) (- (min stop (second old)) 1) stop)))
                                                         (if (< stop (second old)) (cons stop (rest rest)) rest))
                                                       (cons shift (rest (%places-without (rest old) (second old) shift))))))
                                       (cons offset (mapcar (lambda (x) (- x shift)) places))))
                                    ;; the line goes on after the vertex
                                    ((and past (< 1d-9 past)) (list offset 0.0d0 past))
                                    (t (list offset)))
                      when (and start past (< past -1d-9))
                        do (setf (nth line (mlv-lines vertex))
                                 (cons (first old)
                                       (let ((places (%places-without (rest old) stop 1d300))) (butlast places)))))) 
         (new (make-mline-vertex :point point :way (mlv-way vertex) :joint left :lines lines :fills nil)))
    (setf (mls-vertices side)
          (if start
              (append (subseq (mls-vertices side) 0 (1+ number)) (list new))
              (cons new (nthcdr (1+ number) (mls-vertices side)))))
    (%mls-write side (logior flags (if start 8 4)))))

(defun %mls-tee (first second way)
  "The first multiline ends at the second one; WAY is :CLOSED, :OPEN or :MERGED."
  (let* ((merged (eq way :merged)) (near (if (%mls-keeps-start-p first) #'min #'max))
         (stops (loop for line below (%mls-count first)
                      for partners = (%mls-partners first second line merged)
                      collect (and partners
                                   (funcall near (%mls-place first line second (first partners))
                                            (%mls-place first line second (second partners))))))
         (last (1- (%mls-count second)))
         ;; the lines of the second one on the side of the first
         (from-start (eq (%mls-keeps-start-p first)
                         (< (%mls-place first 0 second 0) (%mls-place first 0 second last))))
         (levels (case way (:open 1) (:merged (ceiling last 2)) (t 0)))
         (cuts (loop for level below levels
                     for line = (if from-start level (- last level))
                     for partners = (%mls-partners second first line merged)
                     when partners collect (list* second line first partners))))
    (dolist (cut cuts) (apply #'%mls-cut-between cut))
    (%mls-end-at-crossing first stops)
    (when cuts (%mls-write second))))

(defun %mls-corner (first second)
  "Both end where they cross, each line at its partner, counted from the inside."
  (flet ((from-inside (side other)
           ;; the lines of SIDE, that on the side where OTHER stays first
           (let ((lines (loop for i below (%mls-count side) collect i)))
             (if (eq (%mls-keeps-start-p other)
                     (< (%mls-place other 0 side 0) (%mls-place other 0 side (1- (%mls-count side)))))
                 lines
                 (reverse lines)))))
    (let ((ones (from-inside first second)) (others (from-inside second first)))
      (flet ((stops (side other mine partners)
               (loop for line below (%mls-count side)
                     for partner = (nth (position line mine) partners)
                     collect (and partner (%mls-place side line other partner)))))
        (let ((one (stops first second ones others)) (two (stops second first others ones)))
          (%mls-end-at-crossing first one)
          (%mls-end-at-crossing second two))))))

(defun %mledit-two (option e1 p1 e2 p2)
  (let ((first (%mline-side e1 p1)) (second (%mline-side e2 p2)))
    (when (and first second (not (eq e1 e2)))
      (let ((a (%mls-vertex first)) (b (%mls-vertex second)))
        (setf (mls-crossing first) (%mline-meeting (mlv-point a) (mlv-way a) (mlv-point b) (mlv-way b))
              (mls-crossing second) (%mline-meeting (mlv-point b) (mlv-way b) (mlv-point a) (mlv-way a)))
        (when (and (mls-crossing first) (mls-crossing second)
                   (or (member option '(:cc :oc :mc))
                       (not (or (%mls-closed-p first) (and (eq option :cj) (%mls-closed-p second))))))
          (ecase option
            (:cc (%mls-cross first second :closed))
            (:oc (%mls-cross first second :open))
            (:mc (%mls-cross first second :merged))
            (:ct (%mls-tee first second :closed))
            (:ot (%mls-tee first second :open))
            (:mt (%mls-tee first second :merged))
            (:cj (%mls-corner first second))))))))

;;; --- One multiline --------------------------------------------------------------------------------------

(defun %mledit-add-vertex (entity pick)
  (let ((side (%mline-side entity pick)))
    (when side
      (let* ((vertex (%mls-vertex side)) (place (mls-pick side)) (left (%mline-left vertex))
             (point (%v+ (mlv-point vertex) (%v* place (mlv-way vertex))))
             (next (nth (1+ (mls-number side)) (mls-vertices side))))
        (when (< 0 place (%distance-2d (mlv-point vertex) (mlv-point next)))
          (let ((new (make-mline-vertex :point point :way (mlv-way vertex) :joint left :fills (mlv-fills vertex)
                                        :lines (loop for line below (%mls-count side)
                                                     collect (list (%mline-offset vertex line) 0.0d0)))))
            ;; the cuts after the new vertex are lost
            (setf (mlv-lines vertex)
                  (loop for line in (mlv-lines vertex)
                        collect (list* (first line) (second line)
                                       (loop for (stop start) on (cddr line) by #'cddr
                                             while (and start (<= start place)) append (list stop start)))))
            (push new (rest (nthcdr (mls-number side) (mls-vertices side))))
            (%mls-write side)))))))

(defun %mledit-delete-vertex (host entity pick)
  (multiple-value-bind (head vertices) (%mline-read (entity-handle-data entity))
    (when (< 2 (length vertices))
      (let* ((gone (reduce (lambda (a b)
                             (if (< (%distance-2d pick (mlv-point b)) (%distance-2d pick (mlv-point a))) b a))
                           vertices))
             (left (remove gone vertices)) (vertex (first vertices))
             (offsets (loop for line below (length (mlv-lines vertex)) collect (%mline-offset vertex line)))
             (angles (nth-value 2 (%mline-style-groups host (%group head 2))))
             (new (nth-value 1 (%mline-read (%mline-vertices (mapcar #'mlv-point left) offsets
                                                             (logtest 2 (%group head 71 0)) nil angles)))))
        (loop for made in new
              for old in left
              do (setf (mlv-fills made) (mlv-fills old)
                       (mlv-lines made) (loop for a in (mlv-lines made)
                                              for b in (mlv-lines old)
                                              collect (cons (first a) (rest b)))))
        (%change-entity entity (%mline-written head new (%group head 71 1)))))))

(defun %mledit-cut (option entity from to)
  "Cut or weld between the points FROM and TO, on the segment of FROM."
  (let ((side (%mline-side entity from)))
    (when side
      (let* ((vertex (%mls-vertex side)) (lines (loop for i below (%mls-count side) collect i))
             (away (%dot-product (%v- (%3d from) (mlv-point vertex)) (%mline-left vertex)))
             (chosen (if (eq option :cs)
                         (list (reduce (lambda (a b)
                                         (if (< (abs (- away (%mline-offset vertex b))) (abs (- away (%mline-offset vertex a))))
                                             b
                                             a))
                                       lines))
                         lines)))
        (dolist (line chosen)
          (let ((start (%mline-start vertex line)) (cell (nthcdr line (mlv-lines vertex))))
            (flet ((place (point) (%dot-product (%v- (%3d point) start) (mlv-way vertex))))
              (let ((a (min (place from) (place to))) (b (max (place from) (place to))))
                (setf (car cell) (cons (first (car cell))
                                       (funcall (if (eq option :wa) #'%places-with #'%places-without) (rest (car cell)) a b)))))))
        (%mls-write side)))))

(defun %cmd-mledit (host tokens)
  "-MLEDIT: an option, then picks until RETURN; Undo takes the last change back."
  (let ((option (loop for (key short long) in '((:av "av" "addvertex") (:dv "dv" "deletevertex") (:cc "cc" "closedcross")
                                                (:oc "oc" "opencross") (:mc "mc" "mergedcross") (:ct "ct" "closedtee")
                                                (:ot "ot" "opentee") (:mt "mt" "mergedtee") (:cj "cj" "cornerjoint")
                                                (:cs "cs" "cutsingle") (:ca "ca" "cutall") (:wa "wa" "weldall"))
                      when (%command-option-p (first tokens) short long) return key))
        (undo '()))
    (unless option (return-from %cmd-mledit tokens))
    (pop tokens)
    (flet ((mline-p (entity) (and entity (equalp "MLINE" (%entity-group-value entity 0))))
           (keep (&rest entities)
             (push (loop for entity in entities collect (cons entity (copy-tree (entity-handle-data entity)))) undo)))
      (loop
        (when (null tokens) (return nil))
        (when (equal "" (first tokens)) (return (rest tokens)))
        (if (%command-option-p (first tokens) "u" "undo")
            (progn (pop tokens)
                   (loop for (entity . data) in (pop undo) do (%change-entity entity data)))
            (multiple-value-bind (entity point rest) (%take-pick host tokens)
              (unless (mline-p entity) (return tokens))
              (setf tokens rest)
              (case option
                (:av (keep entity) (%mledit-add-vertex entity point))
                (:dv (keep entity) (%mledit-delete-vertex host entity point))
                ((:cs :ca :wa)
                 (let ((to (%command-token-point (first tokens))))
                   (unless to (return tokens))
                   (pop tokens) (keep entity) (%mledit-cut option entity point to)))
                (t (multiple-value-bind (other place rest) (%take-pick host tokens)
                     (unless (mline-p other) (return tokens))
                     (setf tokens rest) (keep entity other)
                     (%mledit-two option entity point other place))))))))))

(define-cador-command "-MLEDIT" '%cmd-mledit)
