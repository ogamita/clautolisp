;;;; command-pedit.lisp -- the command PEDIT: Width, Close, Open, Join, Fit, Spline, Decurve,
;;;; Ltype gen and Reverse of light, 2D and 3D polylines; a line or an arc becomes one.
;;;; Measured 2026-12-23 in AutoCAD 2022, BricsCAD V25.2 and V27.1:
;;;; probes/sunset/probe-pedit-curves.lsp, -2.lsp and -3.lsp.

(in-package #:clautolisp.cador)

;;; --- The vertices, as lists (POINT START-WIDTH END-WIDTH BULGE) -----------------------------------

(defun %pedit-vertex (groups point width)
  (list point (%num (%group groups 40 width)) (%num (%group groups 41 width))
        (%num (%group groups 42 0.0d0))))

(defun %pedit-vertices (host entity)
  "The vertices of a light or a 2D polyline, their points in its plane; straight when it has a
curve."
  (let ((data (entity-handle-data entity)))
    (if (eq :lwpolyline (entity-handle-kind entity))
        (multiple-value-bind (head vertices) (%split-lwpolyline data)
          (loop for vertex in vertices
                collect (%pedit-vertex vertex (%flat (mapcar #'%num (cdr (first vertex))))
                                       (%group head 43 0.0d0))))
        (loop for vertex in (%own-vertices host entity)
              for groups = (entity-handle-data vertex)
              for (point start end bulge) = (%pedit-vertex groups (%flat (%3d (%group groups 10)))
                                                           0.0d0)
              collect (list point start end (if (%polyline-curve data) 0.0d0 bulge))))))

(defun %reversed-segments (vertices)
  "VERTICES the other way round: each segment keeps its widths and its arc."
  (loop with last = (car (last vertices))
        for ((point) . more) on (reverse vertices)
        for (nil start end bulge) = (or (first more) last)
        collect (list point end start (- 0.0d0 bulge))))

(defun %pedit-elevation (data)
  (%num (if (equalp "LWPOLYLINE" (%data-type-string data))
            (%group data 38 0.0d0)
            (third (%3d (%group data 10 '(0 0 0)))))))

;;; --- Light and heavy ------------------------------------------------------------------------------

(defparameter *polyline-shape-codes* '(66 10 39 70 71 72 73 74 75 90 43 38 40 41 42 91)
  "The groups a light and a 2D polyline do not have in common.")

(defun %polyline-groups (data type marker shape)
  "DATA, those of the other sort of polyline, with TYPE, MARKER and the groups SHAPE."
  (let* ((common (apply #'%drop-groups data *polyline-shape-codes*))
         (tail (member-if (lambda (pair) (or (eql 210 (car pair)) (minusp (car pair)))) (rest common)))
         (head (ldiff common tail)))
    (append (loop for (code . value) in head
                  collect (cond ((eql 0 code) (cons 0 type))
                                ((and (eql 100 code) (not (equalp "AcDbEntity" value)))
                                 (cons 100 marker))
                                (t (cons code value))))
            shape tail)))

(defun %light-groups (data vertices closed)
  "The groups of the light polyline of VERTICES; DATA are those of a polyline."
  (let* ((width (second (first vertices)))
         (constant (loop for (nil start end) in vertices always (= width start end))))
    (%polyline-groups data "LWPOLYLINE" "AcDbPolyline"
                      (append (list (cons 90 (length vertices))
                                    (cons 70 (logior (logand 128 (%group data 70 0)) (if closed 1 0))))
                              (and constant (list (cons 43 width)))
                              (list (cons 38 (%pedit-elevation data))
                                    (cons 39 (%num (%group data 39 0.0d0))))
                              (loop for (point start end bulge) in vertices
                                    append (list (cons 10 point) (cons 40 start) (cons 41 end)
                                                 (cons 42 bulge) (cons 91 0)))))))

(defun %make-light (host entity vertices closed)
  "ENTITY becomes the light polyline of VERTICES; it keeps its handle."
  (let ((data (%light-groups (entity-handle-data entity) vertices closed)))
    (dolist (part (%entity-parts host entity)) (setf (entity-handle-deleted-p part) t))
    (setf (entity-handle-kind entity) :lwpolyline (entity-handle-data entity) data)))

(defun %make-heavy (host entity)
  "The light polyline ENTITY becomes a 2D one; it keeps its handle."
  (let* ((data (entity-handle-data entity)) (vertices (%pedit-vertices host entity))
         (elevation (%pedit-elevation data)) (thickness (%num (%group data 39 0.0d0)))
         ;; BricsCAD: only a width that is the same everywhere
         (widths (if (and (%bricscad-p) (not (loop with width = (second (first vertices))
                                                   for (nil start end) in vertices
                                                   always (= width start end))))
                     '(0.0d0 0.0d0)
                     (rest (first vertices))))
         (owner (cons 330 (entity-handle-id entity)))
         (common (cons (cons 100 "AcDbEntity")
                       (loop for code in (cons 8 (remove 39 *property-codes*))
                             for value = (%group data code)
                             when value collect (cons code value)))))
    (setf (entity-handle-kind entity) :polyline
          (entity-handle-data entity)
          (%polyline-groups data "POLYLINE" "AcDb2dPolyline"
                            (append (list (cons 66 1) (cons 10 (list 0.0d0 0.0d0 elevation)))
                                    (unless (zerop thickness) (list (cons 39 thickness)))
                                    (list (cons 70 (logand 129 (%group data 70 0)))
                                          (cons 40 (first widths)) (cons 41 (second widths))
                                          (cons 71 0) (cons 72 0) (cons 73 0) (cons 74 0) (cons 75 0)))))
    (%set-polyline-run
     host entity
     (append (loop for (point start end bulge) in vertices
                   collect (append (list (cons 0 "VERTEX")) common
                                   (list (cons 100 "AcDbVertex") (cons 100 "AcDb2dVertex")
                                         (cons 10 (append point (list elevation)))
                                         (cons 40 start) (cons 41 end) (cons 42 bulge) (cons 70 0) (cons 50 0.0d0) owner)))
             (list (append (list (cons 0 "SEQEND")) common (list owner)))))))

;;; --- The options ----------------------------------------------------------------------------------

(defun %pedit-class (entity)
  (first (intersection '(:lwpolyline :polyline-2d :polyline-3d) (%entity-classes entity))))

(defun %pedit-width (host entity width)
  (flet ((wide (data) (%put-groups data 40 width 41 width)))
    (if (eq :lwpolyline (entity-handle-kind entity))
        (%make-light host entity
                     (loop for (point nil nil bulge) in (%pedit-vertices host entity)
                           collect (list point width width bulge))
                     (logtest 1 (%group (entity-handle-data entity) 70 0)))
        (dolist (part (cons entity (%polyline-vertices host entity)))
          (setf (entity-handle-data part) (wide (entity-handle-data part)))))))

(defun %closing-bulge (vertices)
  "The bulge of the arc from the last of VERTICES to the first that goes on with the arc
before it; 0 after a straight segment."
  (destructuring-bind (&optional before last) (last vertices 2)
    (if (or (null last) (zerop (fourth before)) (not (rest (rest vertices))))
        0.0d0
        (let ((chord (%v- (first last) (first before))) (closing (%v- (first (first vertices)) (first last))))
          (tan (/ (%signed-angle (%rotate chord (* 2 (atan (fourth before)))) closing) 2))))))

(defun %pedit-close (host entity closed)
  (let* ((data (entity-handle-data entity)) (class (%pedit-class entity))
         (changes (not (eq closed (logtest 1 (%group data 70 0))))))
    (when changes
      ;; an arc goes on
      (when (and closed (not (eq class :polyline-3d)) (not (%polyline-curve data)))
        (let* ((vertices (%pedit-vertices host entity)) (bulge (%closing-bulge vertices)))
          (unless (or (zerop bulge) (/= 0 (fourth (car (last vertices)))))
            (if (eq class :lwpolyline)
                (%make-light host entity
                             (append (butlast vertices)
                                     (list (append (butlast (car (last vertices))) (list bulge))))
                             nil)
                (let ((last (car (last (%own-vertices host entity)))))
                  (setf (entity-handle-data last) (%put-group (entity-handle-data last) 42 bulge)))))))
      (setf (entity-handle-data entity) (%put-flag (entity-handle-data entity) 70 1 closed))
      (unless (eq class :lwpolyline)
        (setf (entity-handle-data entity) (%fitted-again host entity))))))

(defun %pedit-curve (host entity type)
  "Fit, Spline or Decurve: TYPE is that of %FIT-POLYLINE. No arc stays."
  (let ((light (eq :lwpolyline (entity-handle-kind entity)))
        (three-d (eq :polyline-3d (%pedit-class entity))))
    (labels ((straighten ()
               (unless three-d
                 (dolist (vertex (%own-vertices host entity))
                   (unless (zerop (%group (entity-handle-data vertex) 42 0))
                     (setf (entity-handle-data vertex)
                           (%put-group (entity-handle-data vertex) 42 0.0d0))))))
             (fit () (setf (entity-handle-data entity) (%fit-polyline host entity type))))
      (cond ((and light (null type))
             (%make-light host entity
                          (loop for (point start end) in (%pedit-vertices host entity)
                                collect (list point start end 0.0d0))
                          (logtest 1 (%group (entity-handle-data entity) 70 0))))
            ((null type) (fit) (straighten))
            ;; no spline of two points
            ((and (integerp type)
                  (null (nthcdr 2 (if light
                                      (%pedit-vertices host entity)
                                      (%own-vertices host entity))))))
            (t (when light (%make-heavy host entity))
               (straighten)
               (fit))))))

(defun %reverse-in-place (vertices)
  "Give the VERTEX entities the groups of the same vertices the other way round."
  (let* ((groups (mapcar #'entity-handle-data vertices))
         (points (reverse groups))
         (segments (%reversed-segments (loop for vertex in groups
                                             collect (%pedit-vertex vertex nil 0.0d0)))))
    (loop for vertex in vertices
          for data in points
          for (nil start end bulge) in segments
          do (setf (entity-handle-data vertex)
                   (%vertex-with (entity-handle-data vertex) (%group data 70 0)
                                 10 (%group data 10) 40 start 41 end 42 bulge)))))

(defun %pedit-reverse (host entity)
  (let* ((data (entity-handle-data entity)) (closed (logtest 1 (%group data 70 0)))
         (curve (%polyline-curve data)))
    (flet ((unused-kept (vertices reversed)
             ;; AutoCAD: the bulge of the last vertex of an open one is no segment
             (if (or closed (%bricscad-p))
                 reversed
                 (append (butlast reversed)
                         (list (append (butlast (car (last reversed)))
                                       (last (car (last vertices)))))))))
      (cond ((eq :lwpolyline (entity-handle-kind entity))
             (let ((vertices (%pedit-vertices host entity)))
               (%make-light host entity (unused-kept vertices (%reversed-segments vertices)) closed)))
            ;; BricsCAD: the curve it has, the other way round
            ((and curve (%bricscad-p))
             (let ((all (%polyline-vertices host entity)))
               (flet ((frame-p (vertex) (logtest 16 (%group (entity-handle-data vertex) 70 0))))
                 (%reverse-in-place (remove-if #'frame-p all))
                 (%reverse-in-place (remove-if-not #'frame-p all)))))
            (t (when curve (setf (entity-handle-data entity) (%fit-polyline host entity nil)))
               (let* ((own (%own-vertices host entity)) (last (car (last own)))
                      (bulge (%group (entity-handle-data last) 42)))
                 (%reverse-in-place own)
                 (when (and bulge (not closed) (not (%bricscad-p)))
                   (setf (entity-handle-data last) (%put-group (entity-handle-data last) 42 bulge))))
               (when curve
                 (setf (entity-handle-data entity) (%fit-polyline host entity curve))))))))

;;; --- Join -------------------------------------------------------------------------------------------

(defun %joinable-vertices (host entity normal elevation)
  "The vertices of what can be joined to a polyline in the plane of NORMAL and ELEVATION, or NIL;
the widths of a line or an arc are NIL."
  (let ((data (entity-handle-data entity)))
    (flet ((level-p (z) (< (abs (- elevation z)) 1d-10))
           (same-plane-p () (< (%vlen (%v- normal (%3d (%group data 210 '(0 0 1))))) 1d-10)))
      (case (entity-handle-kind entity)
        (:line (let ((from (%3d (%group data 10))) (to (%3d (%group data 11))))
                 (when (and (< (%vlen (%v- normal '(0 0 1))) 1d-10) (level-p (third from)) (level-p (third to)))
                   (list (list (%flat from) nil nil 0.0d0) (list (%flat to) nil nil 0.0d0)))))
        (:arc (when (and (same-plane-p) (level-p (third (%3d (%group data 10)))))
                (%arc-vertices data)))
        ((:lwpolyline :polyline)
         (when (and (member (%pedit-class entity) '(:lwpolyline :polyline-2d))
                    (not (logtest 1 (%group data 70 0)))
                    (not (%polyline-curve data))
                    (same-plane-p) (level-p (%pedit-elevation data)))
           (%pedit-vertices host entity)))))))

(defun %arc-vertices (data)
  "The two vertices of the arc of the groups DATA."
  (let* ((centre (%flat (%3d (%group data 10)))) (radius (%num (%group data 40)))
         (from (%num (%group data 50 0.0d0))) (to (%num (%group data 51 0.0d0))))
    (flet ((at (angle) (%v+ centre (list (* radius (cos angle)) (* radius (sin angle))))))
      (list (list (at from) nil nil (tan (/ (mod (- to from) (* 2 pi)) 4)))
            (list (at to) nil nil 0.0d0)))))

(defun %joined-vertices (vertices piece same-p)
  "VERTICES with those of PIECE at their end or their start, or NIL when they do not meet."
  (let* ((first (first vertices)) (last (car (last vertices)))
         (plain (null (second (first piece))))
         (piece (if plain
                    ;; AutoCAD: a line or an arc is as wide as the vertex it is joined to
                    (let ((at-end (or (funcall same-p (first last) (first (first piece)))
                                      (funcall same-p (first last) (first (car (last piece)))))))
                      (loop for (point nil nil bulge) in piece
                            collect (list* point (append (if (%bricscad-p)
                                                             (list 0.0d0 0.0d0)
                                                             (subseq (if at-end last first) 1 3))
                                                         (list bulge)))))
                    (append (butlast piece)
                            (list (list (first (car (last piece))) 0.0d0 0.0d0 0.0d0)))))
         (turned (if plain
                     (loop for (point start end) in (reverse piece)
                           for (nil nil nil bulge) = (first piece) then '(nil nil nil 0.0d0)
                           collect (list point start end (- 0.0d0 bulge)))
                     (append (butlast (%reversed-segments piece))
                             (list (list (first (first piece)) 0.0d0 0.0d0 0.0d0))))))
    (flet ((after (piece)
             (append (butlast vertices)
                     (list (if plain
                               (list (first last) (second last) (third last) (fourth (first piece)))
                               (cons (first last) (rest (first piece)))))
                     (rest piece)))
           (before (piece) (append (butlast piece) vertices))
           (meets-p (vertex other) (funcall same-p (first vertex) (first other))))
      (cond ((meets-p last (first piece)) (after piece))
            ((meets-p last (first turned)) (after turned))
            ((meets-p first (first turned)) (before piece))
            ((meets-p first (first piece)) (before turned))))))

(defun %pedit-join (host entity others)
  (let* ((data (entity-handle-data entity)) (others (remove entity others))
         (tolerance (if (%bricscad-p) 1d-6 1d-10)))
    (flet ((same-p (a b) (< (%vlen (%v- a b)) tolerance)))
      (cond ((logtest 1 (%group data 70 0)) nil)
            ((eq :polyline-3d (%pedit-class entity))
             (when (and (%bricscad-p) (not (%polyline-curve data)))
               (%join-in-space host entity others #'same-p)))
            (t (let ((vertices (%pedit-vertices host entity)) (joined '()) (closed nil)
                     (pieces (loop for other in others
                                   for piece = (%joinable-vertices host other
                                                                   (%3d (%group data 210 '(0 0 1)))
                                                                   (%pedit-elevation data))
                                   when piece collect (cons other piece))))
                 (loop for (found . more) = (unless closed
                                              (loop for (other . piece) in pieces
                                                    for more = (%joined-vertices vertices piece #'same-p)
                                                    when more return (cons other more)))
                       while found
                       do (push found joined)
                          (setf pieces (remove found pieces :key #'car) vertices more)
                          (when (and (nthcdr 3 vertices)
                                     (same-p (first (first vertices)) (first (car (last vertices)))))
                            (setf vertices (butlast vertices) closed t)))
                 (when joined
                   (%make-light host entity vertices closed)
                   (dolist (other joined) (%erase-entity-and-run host other)))))))))

(defun %join-in-space (host entity others same-p)
  "Join lines to the ends of the 3D polyline ENTITY, as BricsCAD does."
  (let ((points (loop for vertex in (%own-vertices host entity)
                      collect (%3d (%entity-group-value vertex 10))))
        (lines (remove :line others :key #'entity-handle-kind :test-not #'eq))
        (joined '()))
    (loop
      (let ((found (dolist (line lines)
                     (let ((from (%3d (%entity-group-value line 10)))
                           (to (%3d (%entity-group-value line 11))) (last (car (last points))))
                       (flet ((meets-p (a b) (funcall same-p a b)))
                         (let ((more (cond ((meets-p last from) (append points (list to)))
                                           ((meets-p last to) (append points (list from)))
                                           ((meets-p (first points) to) (cons from points))
                                           ((meets-p (first points) from) (cons to points)))))
                           (when more (setf points more) (return line))))))))
        (unless found (return))
        (push found joined)
        (setf lines (remove found lines))))
    (when joined
      (setf (entity-handle-data entity) (%put-vertices host entity points))
      (dolist (line joined) (%erase-entity-and-run host line)))))

;;; --- The command ------------------------------------------------------------------------------------

(defun %polyline-of-curve (host entity)
  "The new light polyline of the line or the arc ENTITY, which is erased; NIL for a line that is
not at one height."
  (let* ((data (entity-handle-data entity)) (line (eq :line (entity-handle-kind entity)))
         (from (%3d (%group data 10))) (to (%3d (%group data (if line 11 10))))
         (vertices (if line
                       (list (list (%flat from) 0.0d0 0.0d0 0.0d0) (list (%flat to) 0.0d0 0.0d0 0.0d0))
                       (loop for (point nil nil bulge) in (%arc-vertices data)
                             collect (list point 0.0d0 0.0d0 bulge)))))
    (when (< (abs (- (third from) (third to))) 1d-10)
      (prog1 (%command-entity
              host
              (%light-groups (append (%entity-head host "POLYLINE" "AcDb2dPolyline")
                                     (loop for code in *property-codes*
                                           for value = (%group data code)
                                           when value collect (cons code value))
                                     (list (cons 10 (list 0.0d0 0.0d0 (third from))))
                                     (unless line
                                       (list (cons 210 (%3d (%group data 210 '(0.0d0 0.0d0 1.0d0)))))))
                             vertices nil))
        (%erase-entity-and-run host entity)))))

(defun %pedit-turned-into-one (host entity tokens)
  "Object selected is not a polyline: (values POLYLINE TOKENS), the polyline NIL when it stays."
  (cond ((not (or (eq :arc (entity-handle-kind entity)) (eq :line (entity-handle-kind entity))))
         (values nil tokens))
        ;; "Do you want to turn it into one?"
        ((and (eql 0 (%sysvar-value host "PEDITACCEPT" 0))
              (%command-option-p (first tokens) "n" "no"))
         (values nil (rest tokens)))
        (t (when (and (eql 0 (%sysvar-value host "PEDITACCEPT" 0))
                      (or (equal "" (first tokens)) (%command-option-p (first tokens) "y" "yes")))
             (pop tokens))
           (let ((layer (%entity-group-value entity 8)) (new (%polyline-of-curve host entity)))
             (when (and new layer) (%entity-set-group new 8 layer))
             (values new tokens)))))

(defun %pedit-options (host entity tokens)
  "Do what TOKENS ask; the ones after the end of the command."
  (loop
    (let ((token (first tokens)) (flat (not (eq :polyline-3d (%pedit-class entity)))))
      (flet ((option-p (&rest spellings)
               (when (apply #'%command-option-p token spellings) (pop tokens) t)))
        (cond ((null tokens) (return))
              ((or (equal token "") (option-p "x" "exit"))
               (when (equal token "") (pop tokens))
               (return))
              ((and flat (option-p "w" "width"))
               (let ((width (%command-token-number (pop tokens))))
                 (when width (%pedit-width host entity width))))
              ((option-p "c" "close") (%pedit-close host entity t))
              ((option-p "o" "open") (%pedit-close host entity nil))
              ((and flat (option-p "f" "fit")) (%pedit-curve host entity :fit))
              ((option-p "s" "spline")
               (%pedit-curve host entity (if (eql 5 (%sysvar-value host "SPLINETYPE" 6)) 2 3)))
              ((option-p "d" "decurve") (%pedit-curve host entity nil))
              ((and flat (option-p "l" "ltype" "ltype gen"))
               (let ((on (pop tokens)))
                 (when (%command-option-p on "on" "off")
                   (setf (entity-handle-data entity)
                         (%put-flag (entity-handle-data entity) 70 128 (%command-option-p on "on"))))))
              ((option-p "r" "reverse") (%pedit-reverse host entity))
              ((option-p "j" "join")
               (multiple-value-bind (others rest) (%command-selection host tokens)
                 (setf tokens rest)
                 (%pedit-join host entity others)))
              (t (return))))))
  ;; AutoCAD: a 2D polyline without a curve is made light again
  (when (and (not (%bricscad-p))
             (eq :polyline-2d (%pedit-class entity))
             (null (%polyline-curve (entity-handle-data entity)))
             (not (eql 0 (%sysvar-value host "PLINETYPE" 2))))
    (%make-light host entity (%pedit-vertices host entity)
                 (logtest 1 (%group (entity-handle-data entity) 70 0))))
  (%note-entity-modified entity)
  tokens)

(defun %cmd-pedit (host tokens)
  (multiple-value-bind (entity pick rest) (%take-pick host tokens)
    (declare (ignore pick))
    (cond ((null entity) (%consume-through-return tokens))
          ((%pedit-class entity) (%pedit-options host entity rest))
          (t (multiple-value-bind (new rest) (%pedit-turned-into-one host entity rest)
               (if new (%pedit-options host new rest) rest))))))

(define-cador-command "PEDIT" '%cmd-pedit)
