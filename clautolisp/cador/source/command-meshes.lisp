;;;; command-meshes.lisp -- PFACE, and the meshes between curves: RULESURF, TABSURF, REVSURF, EDGESURF.
;;;;
;;;; Measured on BricsCAD V26 (macOS), 2026-12-25: probes/sunset/probe-more-commands-6.lsp and -7.lsp, and
;;;; on AutoCAD 2022, BricsCAD V25 and V27 the same day.

(in-package #:clautolisp.cador)

;;; --- The mesh --------------------------------------------------------------------------------------------------------

(defun %faces-of-grid (rows columns closed-m closed-n)
  "The numbers of the four corners of each face of ROWS times COLUMNS vertices, in the order of AutoCAD."
  (loop for m below (if closed-m rows (1- rows)) for below = (* columns (mod (1+ m) rows))
        append (loop for n below (if closed-n columns (1- columns)) for next = (mod (1+ n) columns)
                     collect (list (+ (* columns m) n) (+ below n) (+ below next) (+ (* columns m) next)))))

(defun %merged-vertices (points faces)
  "(values POINTS FACES) with one vertex where several are at the same place; a face without three corners is no face."
  (let ((kept '()) (count 0) (numbers (make-hash-table)))
    (loop for point in points for i from 0
          for at = (position-if (lambda (other) (> 1d-9 (%vlen (%v- point other)))) kept)
          do (if at
                 (setf (gethash i numbers) (- count 1 at))
                 (progn (push point kept) (setf (gethash i numbers) count) (incf count))))
    (values (reverse kept)
            (loop for face in faces
                  for corners = (remove-duplicates (loop for number in face collect (gethash number numbers)) :from-end t)
                  when (<= 3 (length corners)) collect corners))))

(defun %mesh-of-faces (points faces)
  "The groups of a MESH with the vertices POINTS, its edges all without a crease."
  (multiple-value-setq (points faces) (%merged-vertices points faces))
  (let ((edges (%face-edges faces)))
    (append (list (cons 100 "AcDbSubDMesh") (cons 71 2) (cons 72 0) (cons 91 0) (cons 92 (length points)))
            (loop for point in points collect (cons 10 (copy-list point)))
            (list (cons 93 (loop for face in faces sum (1+ (length face)))))
            (loop for face in faces collect (cons 90 (length face)) append (loop for number in face collect (cons 90 number)))
            (list (cons 94 (length edges)))
            (loop for (one other) in edges collect (cons 90 one) collect (cons 90 other))
            (list (cons 95 (length edges)))
            (loop repeat (length edges) collect (cons 140 0.0d0))
            (list (cons 90 0)))))

(defun %draws-mesh-objects-p (host)
  "The commands of surfaces make a MESH on AutoCAD while MESHTYPE is 1, a polygon mesh on BricsCAD."
  (and (eql 1 (%sysvar-value host "MESHTYPE" 1))
       (progn (%report-edit-option "RULESURF, TABSURF, REVSURF or EDGESURF, while MESHTYPE is 1" "a MESH is made" "a POLYLINE is made")
              (not (%command-bricscad-p)))))

(defun %draw-mesh (host rows columns points &key closed-m closed-n)
  "The mesh of the POINTS of the world, row after row."
  (let ((layer (%current-layer-name host)) (*command-draws* nil))
    (when (%draws-mesh-objects-p host)
      (return-from %draw-mesh
        (%command-entity host (list* (cons 0 "MESH") (cons 100 "AcDbEntity") (cons 8 layer)
                                     (%mesh-of-faces points (%faces-of-grid rows columns closed-m closed-n))))))
    (%command-entity host (list (cons 0 "POLYLINE") (cons 8 layer) (cons 66 1) (cons 10 (list 0.0d0 0.0d0 0.0d0))
                                (cons 70 (+ 16 (if closed-m 1 0) (if closed-n 32 0))) (cons 71 rows) (cons 72 columns)))
    (dolist (point points)
      (%command-entity host (list (cons 0 "VERTEX") (cons 8 layer) (cons 10 (copy-list point)) (cons 70 64))))
    (%command-entity host (list (cons 0 "SEQEND") (cons 8 layer)))))

(defun %surface-tab (host name) (max 2 (round (%num (%sysvar-value host name 6)))))

(defun %take-curve-pick (host tokens)
  "(values ENTITY PICK REST) of the first of TOKENS, PICK a point with its height or NIL; REST is :NONE for no pick."
  (let ((token (first tokens)))
    (multiple-value-bind (entity rest) (%take-picked-entity host tokens)
      (values entity
              (cond ((%entsel-token-p token) (and (second token) (%3d (second token))))
                    ((%command-token-point token) (%3d (%command-token-point token))))
              rest))))

(defun %with-curve-picks (host tokens count function)
  "Call FUNCTION with COUNT entities and their picks, lists, and return the tokens after them."
  (let ((entities '()) (picks '()))
    (loop repeat count
          do (multiple-value-bind (entity pick rest) (%take-curve-pick host tokens)
               (when (eq rest :none) (return-from %with-curve-picks tokens))
               (setf tokens rest)
               ;; nothing there: the command ends
               (unless entity (return-from %with-curve-picks tokens))
               (push entity entities) (push pick picks)))
    (funcall function (reverse entities) (reverse picks) tokens)))

;;; --- Points along a curve --------------------------------------------------------------------------------------------

(defun %pick-near-end-p (curve pick)
  "Whether PICK is nearer to the end of the open CURVE than to its start."
  (and pick (not (clautolisp.autolisp-host:curve-closed-p curve))
       (let ((pick (clautolisp.autolisp-host:curve-closest-point curve pick)))
         (< (%vlen (%v- pick (%3d (clautolisp.autolisp-host:curve-end-point curve))))
            (%vlen (%v- pick (%3d (clautolisp.autolisp-host:curve-start-point curve))))))))

(defun %even-points (curve count)
  "COUNT + 1 points of CURVE at equal distances, or, of a closed one, COUNT: its start is the last of them on BricsCAD,
as with DIVIDE, and the first on AutoCAD (documented for neither)."
  (let* ((length (clautolisp.autolisp-host:curve-length curve))
         (closed (%profile-closed-p curve))
         (from (if (and closed (%command-bricscad-p)) 1 0)) (to (if (and closed (not (%command-bricscad-p))) (1- count) count)))
    (loop for i from from to to
          collect (%3d (if (= i count)
                           (if closed
                               (clautolisp.autolisp-host:curve-start-point curve)
                               (clautolisp.autolisp-host:curve-end-point curve))
                           (clautolisp.autolisp-host:curve-point-at-dist curve (/ (* length i) count)))))))

(defun %profile-closed-p (curve)
  "Whether CURVE makes a mesh that is closed across. A whole ellipse makes an open one that ends where it starts on
BricsCAD."
  (and (clautolisp.autolisp-host:curve-closed-p curve)
       (member (clautolisp.autolisp-host:curve-type curve)
               (if (%command-bricscad-p) '(:circle :polyline) '(:circle :polyline :ellipse)))
       t))

(defun %profile-points (curve count)
  "The points of the profile CURVE: the corners of a polyline, each of its arcs in COUNT pieces; COUNT pieces of another.
AutoCAD goes round a closed polyline from its second corner."
  (if (eq :polyline (clautolisp.autolisp-host:curve-type curve))
      (flet ((at (param) (%3d (clautolisp.autolisp-host:curve-point-at-param curve param))))
        (let* ((last (round (clautolisp.autolisp-host:curve-end-param curve))) (closed (%profile-closed-p curve)))
          (append (loop for segment below last
                        for i = (if (and closed (not (%command-bricscad-p))) (mod (1+ segment) last) segment)
                        for from = (at i) for to = (at (1+ i))
                        for straight = (> 1d-9 (%vlen (%v- (at (+ i 0.5d0)) (%v* 0.5d0 (%v+ from to)))))
                        append (if straight (list from) (loop for k below count collect (at (+ i (/ (float k 1d0) count))))))
                  (unless closed (list (at last))))))
      (%even-points curve count)))

;;; --- TABSURF, REVSURF ------------------------------------------------------------------------------------------------

(defun %axis-of (host entity)
  "(values FROM TO) of the line or the open polyline ENTITY, or NIL."
  (let ((curve (and (member (entity-handle-kind entity) '(:line :lwpolyline :polyline)) (%curve-of host entity))))
    (when (and curve (not (clautolisp.autolisp-host:curve-closed-p curve)))
      (values (%3d (clautolisp.autolisp-host:curve-start-point curve)) (%3d (clautolisp.autolisp-host:curve-end-point curve))))))

(defun %oriented-profile (curve pick count)
  (let ((points (%profile-points curve count))) (if (%pick-near-end-p curve pick) (reverse points) points)))

(defun %nearer-point-p (point one other) (< (%vlen (%v- point one)) (%vlen (%v- point other))))

(defun %cmd-tabsurf (host tokens)
  "TABSURF: a profile, and the line whose length and direction it is moved by. AutoCAD goes from the end that is nearest
to the pick (its documentation), BricsCAD V26 from the start."
  (%with-curve-picks host tokens 2
    (lambda (entities picks rest)
      (let ((curve (%curve-of host (first entities))))
        (multiple-value-bind (from to) (%axis-of host (second entities))
          (when (and curve from)
            (when (and (second picks) (%nearer-point-p (second picks) to from))
              (%report-edit-option "a direction of TABSURF picked near its end" "from there to the start" "from the start to the end")
              (unless (%command-bricscad-p) (rotatef from to)))
            (let ((points (%oriented-profile curve (first picks) (%surface-tab host "SURFTAB1"))) (way (%v- to from)))
              (%draw-mesh host 2 (length points) (append points (loop for p in points collect (%v+ p way)))
                          :closed-n (%profile-closed-p curve))))))
      rest)))

(defun %turned-about (point base axis angle)
  "POINT turned by ANGLE about the unit vector AXIS through BASE."
  (let* ((way (%v- point base)) (along (%v* (%dot-product way axis) axis)) (across (%v- way along)))
    (%tidy (%v+ base (%v+ along (%v+ (%v* (cos angle) across) (%v* (sin angle) (%cross-product axis across))))))))

(defun %cmd-revsurf (host tokens)
  "REVSURF: a profile and an axis, whose direction is away from the pick; the start angle, 0, and the included one, 360."
  (%with-curve-picks host tokens 2
    (lambda (entities picks rest)
      (flet ((angle (default)
               (cond ((equal (first rest) "") (pop rest) default)
                     ((%command-token-number (first rest)) (%command-token-number (pop rest)))
                     (t default))))
        (let* ((start (angle 0.0d0)) (included (angle 360.0d0)) (whole (<= 360.0d0 (+ (abs included) 1d-9)))
               (curve (%curve-of host (first entities))) (tab (%surface-tab host "SURFTAB1")))
          (multiple-value-bind (from to) (%axis-of host (second entities))
            (when (and curve from (/= 0 included))
              (when (and (second picks) (%nearer-point-p (second picks) to from)) (rotatef from to))
              (let* ((axis (%vunit (%v- to from))) (rows (if whole tab (1+ tab)))
                     (included (if whole (* 360.0d0 (signum included)) included))
                     (points (%oriented-profile curve (first picks) (%surface-tab host "SURFTAB2"))))
                (%draw-mesh host rows (length points)
                            (loop for m below rows
                                  for angle = (* (/ pi 180.0d0) (+ start (/ (* m included) tab)))
                                  append (loop for p in points collect (%turned-about p from axis angle)))
                            :closed-m whole :closed-n (%profile-closed-p curve)))))
          rest)))))

;;; --- RULESURF, EDGESURF ----------------------------------------------------------------------------------------------

(defun %cmd-rulesurf (host tokens)
  "RULESURF: two curves, both open or both closed, or one and a point; open ones from the ends that are nearest to the
picks. It goes backwards along a closed polyline."
  (%with-curve-picks host tokens 2
    (lambda (entities picks rest)
      (let* ((tab (%surface-tab host "SURFTAB1"))
             (curves (loop for e in entities collect (if (eq :point (entity-handle-kind e)) :point (%curve-of host e))))
             (closed (loop for c in curves unless (eq c :point) collect (and c (%profile-closed-p c)))))
        (when (and (notany #'null curves) closed (or (every #'identity closed) (notany #'identity closed)))
          (let ((sides (loop for curve in curves for entity in entities for pick in picks
                             collect (cond ((eq curve :point)
                                            (loop repeat (if (first closed) tab (1+ tab)) collect (%3d (%entity-group-value entity 10))))
                                           (t (let ((points (%even-points curve tab)))
                                                (cond ((%pick-near-end-p curve pick) (reverse points))
                                                      ((and (first closed)
                                                            (eq :polyline (clautolisp.autolisp-host:curve-type curve)))
                                                       (reverse points))
                                                      (t points))))))))
            (%draw-mesh host 2 (length (first sides)) (append (first sides) (second sides)) :closed-n (first closed)))))
      rest)))

(defun %same-place-p (one other) (> 1d-6 (%vlen (%v- one other))))

(defun %cmd-edgesurf (host tokens)
  "EDGESURF: four curves that touch, in any order; SURFTAB1 pieces along the first one, from its start, on AutoCAD from the end
that is nearest to the pick; SURFTAB2 across. Between them the surface of Coons."
  (%with-curve-picks host tokens 4
    (lambda (entities picks rest)
      (let ((curves (loop for e in entities collect (%curve-of host e))) (m (%surface-tab host "SURFTAB1")) (n (%surface-tab host "SURFTAB2")))
        (when (and (notany #'null curves) (notany #'clautolisp.autolisp-host:curve-closed-p curves))
          (let* ((sides (loop for curve in curves for first = t then nil collect (%even-points curve (if first m n))))
                 (bottom (if (and (not (%command-bricscad-p)) (%pick-near-end-p (first curves) (first picks)))
                             (reverse (first sides))
                             (first sides))))
            (labels ((blend (i count)
                       ;; AutoCAD blends the sides by a cubic, BricsCAD by a line
                       (let ((part (/ (float i 1d0) count)))
                         (if (%command-bricscad-p) part (* part part (- 3 (* 2 part))))))
                     (side-from (corner sides)
                       ;; the side that touches CORNER, from there, and the others
                       (dolist (side sides nil)
                         (cond ((%same-place-p corner (first side)) (return (values side (remove side sides))))
                               ((%same-place-p corner (first (last side)))
                                (return (values (reverse side) (remove side sides))))))))
              (multiple-value-bind (left others) (side-from (first bottom) (rest sides))
                (multiple-value-bind (right others) (and left (side-from (first (last bottom)) others))
                  (let ((top (and right (side-from (first (last left)) others))))
                    (when (and top (%same-place-p (first (last top)) (first (last right))))
                      ;; the side across was cut as the ones between
                      (let* ((curve (nth (position-if (lambda (side) (or (equal side top) (equal side (reverse top)))) sides) curves))
                             (evenly (%even-points curve m))
                             (top (if (%same-place-p (first evenly) (first top)) evenly (reverse evenly)))
                             (p00 (first bottom)) (p10 (first (last bottom))) (p01 (first top)) (p11 (first (last top))))
                        (%draw-mesh host (1+ m) (1+ n)
                                    (loop for b in bottom for a in top for i from 0 for u = (blend i m)
                                          append (loop for l in left for r in right for j from 0 for v = (blend j n)
                                                       collect (%tidy
                                                                (%v- (%v+ (%v+ (%v* (- 1 v) b) (%v* v a)) (%v+ (%v* (- 1 u) l) (%v* u r)))
                                                                     (%v+ (%v+ (%v* (* (- 1 u) (- 1 v)) p00) (%v* (* u (- 1 v)) p10))
                                                                          (%v+ (%v* (* (- 1 u) v) p01) (%v* (* u v) p11))))))))))))))))
        rest))))

;;; --- PFACE -----------------------------------------------------------------------------------------------------------

(defun %face-records (corners)
  "The groups 71 to 74 of the faces of the numbers CORNERS; more than four are several, and the edges between them do not
show."
  (if (<= (length corners) 4)
      (list corners)
      (destructuring-bind (a b c d . more) corners
        (cons (list a b c (- (abs d)))
              (loop with rest = (cons d more)
                    while (rest rest)
                    collect (let ((three (subseq rest 0 (min 3 (length rest)))))
                              (setf rest (nthcdr (1- (length three)) rest))
                              (append (list (- (abs a)) (first three))
                                      (butlast (rest three))
                                      (list (if (rest rest)
                                                (- (abs (first (last three))))
                                                (first (last three)))))))))))

(defun %cmd-pface (host tokens)
  "PFACE: the corners, RETURN; then for each face the numbers of its corners, less than 0 before an edge that does not
show, and RETURN; RETURN again ends. Color and Layer are for the next faces."
  (let ((points '()) (faces '()) (color nil) (layer (%current-layer-name host)))
    (loop for point = (%command-token-point (first tokens))
          while point do (push point points) (pop tokens))
    (unless (equal (first tokens) "") (return-from %cmd-pface tokens))
    (pop tokens)
    (let ((face '()) (count (length points)))
      (loop
        (let* ((token (first tokens)) (number (%command-token-number token)))
          (cond ((or (null tokens) (%note-input-end token)) (return))
                ((equal token "")
                 (pop tokens)
                 (when (null face) (return))
                 (when (<= 3 (length face))
                   (dolist (record (%face-records (reverse face))) (push (list record color layer) faces)))
                 (setf face '()))
                ((and number (<= 1 (abs (round number)) count)) (push (round number) face) (pop tokens))
                (number (%note-refused-input "the corner ~A of a face, for PFACE" token) (pop tokens))
                ((and (%command-option-p token "c" "color") (%command-token-number (second tokens)))
                 (setf color (round (%command-token-number (second tokens))) tokens (cddr tokens)))
                ((and (%command-option-p token "l" "layer") (%plain-string-token (second tokens)))
                 (setf layer (%ensure-layer host (%plain-string-token (second tokens))) tokens (cddr tokens)))
                (t (return)))))
      (when (and faces (<= 3 count))
        (let ((current (%current-layer-name host)) (origin (list 0.0d0 0.0d0 0.0d0)))
          (%command-entity host (list (cons 0 "POLYLINE") (cons 8 current) (cons 66 1) (cons 10 (copy-list origin)) (cons 70 64)
                                      (cons 71 count) (cons 72 (length faces))))
          (dolist (point (reverse points))
            (%command-entity host (list (cons 0 "VERTEX") (cons 8 current) (cons 10 (%3d point)) (cons 70 192))))
          (let ((*command-draws* nil))
            (loop for (corners color layer) in (reverse faces)
                  do (%command-entity
                      host (append (list (cons 0 "VERTEX") (cons 8 layer)) (and color (list (cons 62 color)))
                                   (list (cons 10 (copy-list origin)) (cons 70 128))
                                   (loop for code from 71 for corner in corners collect (cons code corner))
                                   (when (and (= 3 (length corners)) (not (%command-bricscad-p))) (list (cons 74 0))))))
            (%command-entity host (list (cons 0 "SEQEND") (cons 8 current)))))))
    tokens))

(define-cador-command "PFACE" '%cmd-pface)
(define-cador-command "RULESURF" '%cmd-rulesurf)
(define-cador-command "TABSURF" '%cmd-tabsurf)
(define-cador-command "REVSURF" '%cmd-revsurf)
(define-cador-command "EDGESURF" '%cmd-edgesurf)
