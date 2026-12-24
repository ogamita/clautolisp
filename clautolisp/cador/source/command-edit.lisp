(in-package #:clautolisp.cador)

;;;; Geometry-editing commands (alref Phase 4 S5): TRIM, EXTEND, OFFSET,
;;;; BREAK, FILLET, CHAMFER.
;;;;
;;;; Implemented from the commands' geometry -- each result is determined
;;;; by the inputs (where two lines meet, which side a point is on) -- and
;;;; to be CONFIRMED against probes/sources/probe-commands.lsp's S5 cases
;;;; (TRIM, EXTEND, FILLET, CHAMFER, OFFSET, BREAK, PEDIT), which await the
;;;; CAD runners. Scope: LINEs as the objects edited, LINEs and circles /
;;;; arcs as cutting edges and boundaries; OFFSET also of circles and arcs;
;;;; BREAK of circles. PEDIT is in command-pedit.lisp.

;;; --- Picks: (ename point), a point on an object, or a bare ename -------

(defun %take-pick (host tokens)
  "One object pick from TOKENS: (values ENTITY PICK-POINT REMAINING), or
NIL when the first token is not a pick."
  (let ((token (first tokens)))
    (cond ((%entsel-token-p token)
           (multiple-value-bind (e p) (%entsel-entity host token)
             (values e (and p (%xy p)) (rest tokens))))
          ((typep token 'clautolisp.autolisp-runtime:autolisp-ename)
           (let ((e (cador-find-entity-by-handle
                     host (clautolisp.autolisp-runtime:autolisp-ename-value token))))
             (values e nil (rest tokens))))
          ((%command-token-point token)
           (let ((p (%xy (%command-token-point token))))
             (values (%pick-entity host p) p (rest tokens))))
          ((and (stringp token) (safe-find-entity (cador-active-drawing host) token))
           (values (safe-find-entity (cador-active-drawing host) token) nil (rest tokens)))
          (t nil))))

(defun %line-ends (e)
  (values (%xy (%entity-group-value e 10)) (%xy (%entity-group-value e 11))))

(defun %set-line-ends (e a b)
  (let ((z (or (third (%entity-group-value e 10)) 0.0d0)))
    (%entity-set-group e 10 (list (first a) (second a) z))
    (%entity-set-group e 11 (list (first b) (second b) z))))

(defun %line-param (a b p)
  "The parameter of P's projection on the line A + t (B - A)."
  (let ((d (%v- b a)))
    (/ (reduce #'+ (mapcar #'* (%v- p a) d))
       (max 1d-300 (reduce #'+ (mapcar #'* d d))))))

(defun %intersections-with (host a b edge)
  "Parameters t (on the infinite line A + t (B - A)) where it meets EDGE."
  (let ((d (%v- b a)))
    (case (entity-handle-kind edge)
      (:line
       (multiple-value-bind (c e) (%line-ends edge)
         (let* ((f (%v- e c))
                (den (- (* (first d) (second f)) (* (second d) (first f)))))
           (unless (< (abs den) 1d-12)
             (let ((tt (/ (- (* (- (first c) (first a)) (second f))
                             (* (- (second c) (second a)) (first f)))
                          den))
                   (u (/ (- (* (- (first c) (first a)) (second d))
                            (* (- (second c) (second a)) (first d)))
                         den)))
               ;; on the edge segment itself
               (when (<= -1d-9 u (+ 1 1d-9)) (list tt)))))))
      ((:circle :arc)
       (let* ((c (%xy (%entity-group-value edge 10)))
              (r (%num (%entity-group-value edge 40)))
              (f (%v- a c))
              (qa (reduce #'+ (mapcar #'* d d)))
              (qb (* 2 (reduce #'+ (mapcar #'* f d))))
              (qc (- (reduce #'+ (mapcar #'* f f)) (* r r)))
              (disc (- (* qb qb) (* 4 qa qc))))
         (when (>= disc 0)
           (let ((ts (list (/ (- (- qb) (sqrt disc)) (* 2 qa))
                           (/ (+ (- qb) (sqrt disc)) (* 2 qa)))))
             (if (eq (entity-handle-kind edge) :arc)
                 (remove-if-not
                  (lambda (tt)
                    (let* ((p (%v+ a (%v* tt d)))
                           (ang (atan (- (second p) (second c)) (- (first p) (first c))))
                           (a0 (%num (%entity-group-value edge 50)))
                           (a1 (%num (%entity-group-value edge 51))))
                      (<= (mod (- ang a0) (* 2 pi)) (mod (- a1 a0) (* 2 pi)))))
                  ts)
                 ts)))))
      (t nil))))

(defun %edges-for (host entity edges)
  (remove entity (or edges (%selectable-entities host))))

;;; --- TRIM / EXTEND ---------------------------------------------------
;;; TRIMEXTENDMODE 1 (the vendors' current default): every object is an
;;; edge and picks come at once; 0: edges first, RETURN, then the picks.

(defun %trim-line (host e pick edges)
  (multiple-value-bind (a b) (%line-ends e)
    (let* ((cuts (sort (remove-if-not (lambda (tt) (< 1d-9 tt (- 1 1d-9)))
                                      (loop for edge in (%edges-for host e edges)
                                            append (%intersections-with host a b edge)))
                       #'<))
           (tp (if pick (%line-param a b pick) 0.5d0))
           (lo (or (find-if (lambda (tt) (< tt tp)) cuts :from-end t) 0.0d0))
           (hi (or (find-if (lambda (tt) (> tt tp)) cuts) 1.0d0))
           (d (%v- b a)))
      (cond ((null cuts) nil)
            ((and (= lo 0) (= hi 1)) nil)
            ((= lo 0) (%set-line-ends e (%v+ a (%v* hi d)) b))
            ((= hi 1) (%set-line-ends e a (%v+ a (%v* lo d))))
            (t ;; the picked piece is in the middle: keep both outer parts
             (let ((second (%clone-entity-with-run host e)))
               (%set-line-ends e a (%v+ a (%v* lo d)))
               (%set-line-ends second (%v+ a (%v* hi d)) b)))))))

(defun %extend-line (host e pick edges)
  (multiple-value-bind (a b) (%line-ends e)
    (let* ((tp (if pick (%line-param a b pick) 1.0d0))
           (at-end (>= tp 0.5d0))
           (hits (loop for edge in (%edges-for host e edges)
                       append (%intersections-with host a b edge))))
      (if at-end
          (let ((tt (reduce #'min (remove-if-not (lambda (x) (> x (+ 1 1d-9))) hits)
                            :initial-value most-positive-double-float)))
            (when (< tt most-positive-double-float)
              (%set-line-ends e a (%v+ a (%v* tt (%v- b a))))))
          (let ((tt (reduce #'max (remove-if-not (lambda (x) (< x -1d-9)) hits)
                            :initial-value most-negative-double-float)))
            (when (> tt most-negative-double-float)
              (%set-line-ends e (%v+ a (%v* tt (%v- b a))) b)))))))

(defun %trim-or-extend (host tokens operation)
  (let ((quick (eql 1 (%sysvar-value host "TRIMEXTENDMODE" 1)))
        (edges nil))
    (unless quick
      (multiple-value-bind (selected rest) (%command-selection host tokens)
        (setf edges selected tokens rest)))
    (loop
      (cond ((null tokens) (return))
            ((equal (first tokens) "") (pop tokens) (return))
            (t (multiple-value-bind (e pick rest) (%take-pick host tokens)
                 (unless e (return))
                 (setf tokens rest)
                 (when (eq (entity-handle-kind e) :line)
                   (funcall operation host e pick edges))))))
    tokens))

(defun %cmd-trim (host tokens) (%trim-or-extend host tokens #'%trim-line))
(defun %cmd-extend (host tokens) (%trim-or-extend host tokens #'%extend-line))

;;; --- OFFSET: distance, then (object, side point) pairs until RETURN ---

;;; --- BREAK: object (the pick is the first point), second point --------

(defun %cmd-break (host tokens)
  (multiple-value-bind (e pick rest) (%take-pick host tokens)
    (unless e (return-from %cmd-break tokens))
    (setf tokens rest)
    (let ((p1 pick))
      (when (%command-option-p (first tokens) "f" "first")
        (pop tokens)
        (setf p1 (and (%command-token-point (first tokens))
                      (%xy (%command-token-point (pop tokens))))))
      ;; an entity given without a point asks for the first one
      (when (and (null p1) (%command-token-point (first tokens)))
        (setf p1 (%xy (%command-token-point (pop tokens)))))
      (let ((p2 (and (%command-token-point (first tokens))
                     (%xy (%command-token-point (pop tokens))))))
        (when (and p1 p2)
          (case (entity-handle-kind e)
            (:line
             (multiple-value-bind (a b) (%line-ends e)
               (let* ((t1 (max 0 (min 1 (%line-param a b p1))))
                      (t2 (max 0 (min 1 (%line-param a b p2))))
                      (lo (min t1 t2)) (hi (max t1 t2))
                      (d (%v- b a)))
                 (cond ((and (<= lo 0) (>= hi 1)) (%erase-entity-and-run host e))
                       ((<= lo 0) (%set-line-ends e (%v+ a (%v* hi d)) b))
                       ((>= hi 1) (%set-line-ends e a (%v+ a (%v* lo d))))
                       (t (let ((second (%clone-entity-with-run host e)))
                            (%set-line-ends e a (%v+ a (%v* lo d)))
                            (%set-line-ends second (%v+ a (%v* hi d)) b)))))))
            (:arc
             ;; What is between the two points goes.
             (let* ((c (%xy (%entity-group-value e 10)))
                    (from (%num (%entity-group-value e 50))) (to (%num (%entity-group-value e 51)))
                    (sweep (mod (- to from) (* 2 pi)))
                    (at (lambda (p) (let ((turn (mod (- (%point-angle c p) from) (* 2 pi))))
                                      ;; past an end is that end
                                      (cond ((<= turn sweep) turn)
                                            ((< (- turn sweep) (- (* 2 pi) turn)) sweep)
                                            (t 0)))))
                    (one (funcall at p1)) (two (funcall at p2))
                    (lo (min one two)) (hi (max one two))
                    (angle (lambda (turn) (mod (+ from turn) (* 2 pi)))))
               (cond ((and (<= lo 0) (>= hi sweep)) (%erase-entity-and-run host e))
                     ((<= lo 0) (%entity-set-group e 50 (funcall angle hi)))
                     ((>= hi sweep) (%entity-set-group e 51 (funcall angle lo)))
                     (t (let ((second (%clone-entity-with-run host e)))
                          (%entity-set-group e 51 (funcall angle lo))
                          (%entity-set-group second 50 (funcall angle hi)))))))
            (:circle
             ;; The run counter-clockwise from the first point to the second
             ;; goes; the circle becomes the ARC from the second to the first.
             (let* ((c (%xy (%entity-group-value e 10)))
                    (ang (lambda (p) (mod (atan (- (second p) (second c)) (- (first p) (first c)))
                                          (* 2 pi))))
                    (data (list (cons 0 "ARC")
                                (cons 8 (%entity-group-value e 8))
                                (cons 10 (%entity-group-value e 10))
                                (cons 40 (%entity-group-value e 40))
                                (cons 50 (funcall ang p2))
                                (cons 51 (funcall ang p1)))))
               (%command-entity host data)
               (%erase-entity-and-run host e)))))))
    tokens))

(define-cador-command "TRIM"    '%cmd-trim)
(define-cador-command "EXTEND"  '%cmd-extend)
(define-cador-command "BREAK"   '%cmd-break)

;;; --- -OVERKILL (Express Tools): exact duplicates erased -----------------
;;; Selection, RETURN, then the options line (RETURN for the defaults).
;;; Two objects are duplicates when kind, layer and every geometry group
;;; agree; the first created is kept.
(defun %entity-signature (e)
  (cons (entity-handle-kind e)
        (loop for pair in (entity-handle-data e)
              when (and (consp pair) (integerp (car pair))
                        (or (member (car pair) '(8 62 6 40 41 42 50 51 70 90))
                            (<= 10 (car pair) 18)))
                collect (cons (car pair)
                              (if (consp (cdr pair))
                                  (mapcar (lambda (x) (if (realp x) (/ (round (* x 1d6)) 1d6) x))
                                          (cdr pair))
                                  (cdr pair))))))

(defun %cmd-overkill (host tokens)
  (multiple-value-bind (entities rest) (%command-selection host tokens)
    (loop while (equal (first rest) "") do (pop rest) (return))
    (let ((seen (make-hash-table :test #'equal)))
      (dolist (e (sort (copy-list entities) #'<
                       :key (lambda (e) (or (position (entity-handle-id e)
                                                      (reverse (clautolisp.drawing:drawing-creation-order
                                                                (cador-active-drawing host)))
                                                      :test #'equal)
                                            0))))
        (let ((sig (%entity-signature e)))
          (if (gethash sig seen)
              (%erase-entity-and-run host e)
              (setf (gethash sig seen) t)))))
    rest))

(define-cador-command '("-OVERKILL" "OVERKILL") '%cmd-overkill)
