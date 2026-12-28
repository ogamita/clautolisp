;;;; command-loft.lisp -- LOFT through outlines whose sides stay flat, and through circles on one axis.
;;;; Measured on 2026-12-27 on AutoCAD 2022, BricsCAD V25.2 and V27.1: probes/sunset/probe-loft.lsp.

(in-package #:clautolisp.cador)

;;; A section is (:circle CENTRE RADIUS NORMAL) or (:corners POINT...).

(defun %loft-section (face)
  "The section that the region FACE is, or NIL for one with other sides or with a hole."
  (let ((edges (first (rface-loops face))))
    (cond ((rest (rface-loops face)) nil)
          ((every #'%straight-p edges) (cons :corners (mapcar #'redge-from edges)))
          ((and (null (rest edges)) (redge-centre (first edges)) (%whole-redge-p (first edges)) (< (abs (- 1 (redge-ratio (first edges)))) 1d-9))
           (list :circle (redge-centre (first edges)) (%vlen (redge-major (first edges))) (rface-normal face))))))

(defun %loft-middle (section)
  (if (eq :circle (first section))
      (second section)
      (%v* (/ 1.0d0 (length (rest section))) (reduce #'%v+ (rest section)))))

(defun %corners-in-step (corners before)
  "CORNERS turned round and begun elsewhere so that they are the least turned from BEFORE, those of the section before."
  (let* ((middle (%loft-middle (cons :corners corners))) (move (%v- middle (%loft-middle (cons :corners before)))) (best nil) (least nil))
    (dolist (candidate (list corners (reverse corners)) best)
      (loop repeat (length corners)
            do (let ((way (loop for a in candidate for b in before
                                for d = (%v- (%v- a b) move) sum (%dot-product d d))))
                 (when (or (null least) (< way (- least 1d-9))) (setf least way best candidate)))
               (setf candidate (append (rest candidate) (list (first candidate))))))))

(defun %flat-corners-p (points)
  (destructuring-bind (a b c &rest more) points
    (let ((normal (%cross-product (%v- b a) (%v- c a))))
      (and (> (%vlen normal) 1d-9)
           (let ((unit (%vunit normal)))
             (every (lambda (point) (< (abs (%dot-product unit (%v- point a))) 1d-7)) more))))))

(defun %sections-in-step (sections)
  "SECTIONS with their corners in the same order, to the left seen from the last one; NIL and why when they are not all alike."
  (let* ((kind (first (first sections))) (way (%v- (%loft-middle (second sections)) (%loft-middle (first sections)))))
    (cond ((or (notevery (lambda (section) (and section (eq kind (first section)))) sections)
               (and (eq kind :corners) (notevery (lambda (section) (= (length section) (length (first sections)))) sections)))
           (values nil :ruled))
          ((eq kind :circle) sections)
          (t (let* ((first (rest (first sections)))
                    (normal (loop with sum = '(0.0d0 0.0d0 0.0d0) for (a b) on (append first (list (first first)))
                                  while b do (setf sum (%v+ sum (%cross-product (%v- a (first first)) (%v- b (first first)))))
                                  finally (return sum)))
                    (before (if (minusp (%dot-product normal way)) (reverse first) first)))
               (cons (cons :corners before)
                     (loop for (nil . corners) in (rest sections)
                           do (setf before (%corners-in-step corners before))
                           collect (cons :corners before))))))))

(defun %section-numbers (section)
  "What changes from section to section: points."
  (if (eq :circle (first section)) (list (second section) (list (third section) 0.0d0 0.0d0)) (rest section)))

(defun %straight-loft-p (sections)
  "Whether the sections between lie on the straight way from the first one to the last one."
  (let* ((from (%section-numbers (first sections))) (to (%section-numbers (first (last sections))))
         (way (%v- (%loft-middle (first (last sections))) (%loft-middle (first sections)))) (square (%dot-product way way)))
    (and (plusp square)
         (loop for section in (butlast (rest sections))
               always (let ((part (/ (%dot-product way (%v- (%loft-middle section) (%loft-middle (first sections)))) square)))
                        (loop for a in from for b in to for p in (%section-numbers section)
                              always (< (%vlen (%v- p (%v+ a (%v* part (%v- b a))))) 1d-7)))))))

(defun %upright-loft-p (sections)
  "Whether the outline goes straight up, the same all the way: then its sides are square to the sections."
  (let ((first (first sections)) (way (%v- (%loft-middle (first (last sections))) (%loft-middle (first sections)))))
    (and (every (lambda (section)
                  (let ((move (%v- (%loft-middle section) (%loft-middle first))))
                    (if (eq :circle (first section))
                        (< (abs (- (third section) (third first))) 1d-7)
                        (loop for a in (rest first) for b in (rest section) always (< (%vlen (%v- (%v- b a) move)) 1d-7)))))
                sections)
         (if (eq :circle (first first))
             (< (%vlen (%cross-product way (fourth first))) 1d-7)
             (every (lambda (corner) (< (abs (%dot-product way (%v- corner (second first)))) 1d-7)) (rest first))))))

(defun %loft-step (one other)
  "(values SIDES BOTTOM TOP) between two sections, or NIL when a side is neither flat nor a part of a cone."
  (if (eq :circle (first one))
      (destructuring-bind ((from radius normal) (to end other-normal)) (list (rest one) (rest other))
        (let* ((way (%v- to from)) (height (%vlen way)))
          (when (and (> height 1d-9) (< (%vlen (%cross-product way normal)) (* 1d-7 height)) (< (%vlen (%cross-product normal other-normal)) 1d-7))
            (let ((axis (%vunit way)))
              (destructuring-bind (side bottom top) (%cone-faces from (%v* radius (%plane-u axis)) 1.0d0 axis height (/ end radius))
                (values (list side) bottom top))))))
      (let ((low (rest one)) (high (rest other)))
        (when (loop for (a b) on (append low (list (first low))) for (c d) on (append high (list (first high)))
                    while b always (%flat-corners-p (list a b d c)))
          (destructuring-bind (bottom top &rest sides) (%between-polygons low high) (values sides bottom top))))))

(defun %lofted-faces (sections normals)
  "The faces of the solid through SECTIONS, with the LOFTNORMALS that is NORMALS; or NIL and why there is none."
  (multiple-value-bind (sections why) (%sections-in-step sections)
    (cond ((null sections) (values nil why))
          ((and (< 1 normals) (not (%upright-loft-p sections))) (values nil :normals))
          ((and (rest (rest sections)) (/= 0 normals) (not (%straight-loft-p sections))) (values nil :smooth))
          (t (let ((all '()) (bottom nil) (top nil))
               ;; what is smooth and straight is one piece
               (loop for (one other) on (if (/= 0 normals) (list (first sections) (first (last sections))) sections)
                     while other
                     do (multiple-value-bind (sides low high) (%loft-step one other)
                          (unless sides (return-from %lofted-faces (values nil :ruled)))
                          (unless bottom (setf bottom low))
                          (setf top high all (append all sides))))
               (append (list top bottom) all))))))

(defun %same-outline-moved (faces)
  "How far the last one of the regions FACES is from the first one when every one is the same outline with a spline in it, and those between are
on the way; or NIL."
  (flet ((edges (face) (reduce #'append (rface-loops face)))
         (middle (face) (let ((points (loop for loop in (rface-loops face) append (loop for edge in loop append (list (redge-from edge) (%redge-at edge 1/2)))))) (%v* (/ (length points)) (reduce #'%v+ points)))))
    (let* ((first (first faces)) (way (%v- (middle (first (last faces))) (middle first))))
      (and (some #'redge-curve (edges first)) (< 1d-9 (%vlen way))
           (loop for (one face) on faces while face
                 always (let ((move (%v- (middle face) (middle one))))
                          (and (= (length (edges face)) (length (edges first))) (plusp (%dot-product move way)) (< (%vlen (%cross-product move (%vunit way))) 1d-7)
                               (loop for edge in (edges one)
                                     always (loop for part in '(0 0.2d0 0.5d0 0.7d0)
                                                  always (let ((point (%v+ move (%redge-at edge part))))
                                                           (some (lambda (other) (< (nth-value 1 (%nearest-part other point)) 1d-6)) (edges face))))))))
           way))))

(defun %why-no-loft (why)
  (ecase why
    (:ruled "clautolisp lofts only outlines with as many lines whose sides stay flat, and circles on one axis")
    (:smooth "clautolisp goes smoothly only through sections on one straight way; LOFTNORMALS 0 goes straight from each to the next")
    (:normals "clautolisp does not bend the sides towards the sections, as LOFTNORMALS says")
    (:path "clautolisp lofts only along a line on the way from the first section to the last one")))

(defun %straight-path-p (edges sections)
  (let ((way (%v- (%loft-middle (first (last sections))) (%loft-middle (first sections)))))
    (and edges (null (rest edges)) (null (redge-centre (first edges)))
         (< (%vlen (%cross-product (%vunit way) (%redge-direction (first edges) 0))) 1d-7)
         (%straight-loft-p sections))))

(defun %cmd-loft (host tokens)
  "LOFT: outlines one after the other, then RETURN, or Path and a line. Mode comes before the outlines."
  (multiple-value-bind (mode tokens) (%take-solid-mode host tokens "LOFT" nil)
    (multiple-value-bind (entities rest) (%command-selection host tokens :groups nil)
      (multiple-value-bind (outlines others) (%outlines host entities)
        (cond ((%input-ended-early-p) rest)
              ((or (null (rest entities)) (and outlines others))
               (%command-notice host "LOFT: at least two outlines are needed, all closed or all open")
               rest)
              ((or (eq mode :surface) others)
               (unless (eq mode :surface) (%command-notice host "LOFT: clautolisp makes no surfaces, which open outlines give"))
               ;; what the products ask next
               (let ((*answers* rest)) (catch 'no-more-answers (%answer-loft-option)) *answers*))
              (t (%loft-outlines host outlines rest)))))))

(defun %answer-loft-option ()
  "NIL for RETURN."
  (nth-value 1 (%answer '() '(:sections "c" "cross") '(:path "p" "path") '(:guides "g" "guides") '(:settings "s" "settings"))))

(defun %loft-outlines (host outlines tokens)
  (let ((*answers* tokens) (sections (loop for (nil face) in outlines collect (%loft-section face)))
        (normals (%sysvar-value host "LOFTNORMALS" 1)) (keep (%sysvar-value host "DELOBJ" 3)) (path nil))
    (catch 'no-more-answers
      (let ((key (%answer-loft-option)) (why nil))
        (case key
          ((:guides :settings)
           (%command-notice host "LOFT: the option ~:[Settings~;Guides~] is not supported" (eq key :guides))
           (throw 'no-more-answers t))
          (:path
           (multiple-value-bind (entity edges closed rest) (%take-path host *answers* "LOFT")
             (declare (ignore closed))
             (setf *answers* rest path entity)
             (unless entity (throw 'no-more-answers t))
             (unless (and (notany #'null sections) (%straight-path-p edges sections)) (setf why :path)))))
        (multiple-value-bind (faces reason)
            (let* ((regions (mapcar #'second outlines)) (way (and (null path) (%same-outline-moved regions))))
              (cond (why (values nil why))
                    ((and way (or (< normals 2) (< (%vlen (%cross-product (%vunit way) (rface-normal (first regions)))) 1d-7))) (%extruded-faces (first regions) way))
                    (t (%lofted-faces sections normals))))
          (cond ((null faces) (%command-notice host "LOFT: ~A" (%why-no-loft reason)))
                (t (unless (eql 0 keep) (loop for (entity) in outlines do (%erase-entity-and-run host entity)))
                   (when (and path (integerp keep) (<= 2 (abs keep))) (%erase-entity-and-run host path))
                   (%host-add-entity host (%solid-data host faces) 'command))))))
    *answers*))

(define-cador-command "LOFT" '%cmd-loft)
