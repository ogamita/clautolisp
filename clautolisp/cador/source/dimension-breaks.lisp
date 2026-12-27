;;;; dimension-breaks.lisp -- DIMBREAK: the lines of a dimension are cut where other objects cross them.
;;;;
;;;; Measured on BricsCAD V26 (macOS), 2026-12-25: probes/sunset/probe-more-commands-22.lsp to -25.lsp. The objects are
;;;; in a BREAKDATA in the extension dictionary of the dimension, which is among their reactors: when one of them
;;;; changes, the dimension is drawn again. A cut goes from half the size (3.75, 0.125 in an imperial drawing, times
;;;; DIMSCALE) before the first crossing to as much after it, along the line or the arc.

(in-package #:clautolisp.cador)

(defun %break-data (host data)
  "The BREAKDATA of the dimension of the groups DATA, or NIL."
  (let* ((dictionary (%data-extension-dictionary host data))
         (handle (and dictionary (%dictionary-entry host dictionary "ACAD_BREAKDATA"))))
    (and handle (safe-find-entity (cador-active-drawing host) handle))))

(defun %break-references (break-data)
  "The references of BREAK-DATA, each the list of its groups."
  (let ((references '()))
    (dolist (pair (rest (member '(100 . "AcDbBreakData") (entity-handle-data break-data) :test #'equal))
                  (mapcar #'reverse (nreverse references)))
      (cond ((equal pair '(100 . "AcDbBreakPointRef")) (push (list pair) references))
            (references (push pair (first references)))))))

(defun %object-reference (handle)
  (let ((zero '(0.0d0 0.0d0 0.0d0)))
    (list (cons 100 "AcDbBreakPointRef") (cons 71 0) (cons 72 0) (cons 91 -1) (cons 10 zero) (cons 11 zero)
          (cons 331 handle) (cons 73 2) (cons 92 0))))

(defun %manual-reference (index from to)
  (list (cons 100 "AcDbBreakPointRef") (cons 71 2) (cons 72 0) (cons 91 index) (cons 10 from) (cons 11 to)))

(defun %put-break-references (host entity references)
  "Make REFERENCES those of the dimension ENTITY, and draw it again. Without any, it has no BREAKDATA."
  (let* ((drawing (cador-active-drawing host)) (there (%break-data host (entity-handle-data entity))))
    (cond (references
           (unless there
             (let ((dictionary (%ensure-entity-dictionary host entity)))
               (%add-dictionary-object host dictionary "ACAD_BREAKDATA"
                                       (list (cons 0 "BREAKDATA") (cons 330 dictionary) (cons 100 "AcDbBreakData")))
               (setf there (%break-data host (entity-handle-data entity)))))
           (let ((data (entity-handle-data there)))
             (setf (entity-handle-data there)
                   (append (ldiff data (member '(100 . "AcDbBreakData") data :test #'equal))
                           (list (cons 100 "AcDbBreakData") (cons 70 0) (cons 330 (entity-handle-id entity))
                                 (cons 90 (length references)))
                           (apply #'append references))))
           (dolist (reference references)
             (let ((object (%referenced-object drawing reference)))
               (when object
                 (%put-reactors object (adjoin (entity-handle-id there) (%reactors-of object) :test #'equalp))))))
          (there
           (dolist (reference (%break-references there))
             (let ((object (%referenced-object drawing reference)))
               (when object
                 (setf (entity-handle-data object)
                       (%without-only-reactor object (entity-handle-id there))))))
           (%erase-dictionary-object host (entity-handle-id there))))
    (setf (entity-handle-data entity) (%drawn-again host (entity-handle-data entity)))))

(defun %without-only-reactor (object handle)
  "The groups of OBJECT without HANDLE among its reactors."
  (let ((others (remove handle (%reactors-of object) :test #'equalp)))
    (if others
        (progn (%put-reactors object others) (entity-handle-data object))
        (%without-reactor (entity-handle-data object)))))

(defun %referenced-object (drawing reference)
  "The object of REFERENCE, when it is still there."
  (let ((handle (%group reference 331)))
    (and handle (safe-find-entity drawing (princ-to-string handle)))))

;;; --- What is left of a line or an arc ------------------------------------------------------------------------------

(defun %dimension-breaks (host data)
  "What cuts the lines of the dimension of the groups DATA: entities, and (FROM TO) of the manual breaks."
  (let ((there (%break-data host data)))
    (when there
      (loop for reference in (%break-references there)
            for cut = (if (%group reference 331)
                          (%referenced-object (cador-active-drawing host) reference)
                          (list (%group reference 10) (%group reference 11)))
            when cut collect cut))))

(defun %half-break (host)
  (/ (* (if (eql 0 (%sysvar-value host "MEASUREMENT" 1)) 0.125d0 3.75d0)
        (let ((scale (%num (%dimension-setting host "DIMSCALE" 1.0d0)))) (if (plusp scale) scale 1.0d0)))
     2))

(defun %cutting-curves (host entity)
  "The curves of ENTITY that cut a dimension: the lines of another one, those in an insert; none of a text."
  (cond ((%dimension-p entity) (%dimension-lines host entity))
        ((member (entity-handle-kind entity) '(:text :mtext :attdef :solid :trace)) '())
        ((eq :insert (entity-handle-kind entity)) (%insert-edges host entity))
        (t (%edge-curves host entity))))

(defun %lies-along-p (at curve)
  "Whether CURVE is a line on which the function AT stays: it then crosses it nowhere."
  (when (eq :line (entity-handle-kind curve))
    (let* ((p (%xy (%entity-group-value curve 10))) (way (%v- (%xy (%entity-group-value curve 11)) p)) (length (%vlen way)))
      (and (plusp length)
           (loop for u in '(0.0d0 0.5d0 1.0d0)
                 for v = (%v- (%xy (funcall at u)) p)
                 always (< (abs (/ (- (* (first way) (second v)) (* (second way) (first v))) length)) 1d-6))))))

(defun %crossings-with (host at entity)
  "The numbers from 0 to 1 where the function AT meets ENTITY."
  (loop for curve in (%cutting-curves host entity)
        unless (%lies-along-p at curve)
          append (%crossings host at (loop for i from 0 to 64 collect (/ i 64.0d0)) curve nil)))

(defun %pieces-left (host breaks at place length)
  "((U V) ...), what BREAKS leave of 0 to 1. AT gives the point at a number, PLACE the number of a point that is there or
NIL; LENGTH is that of the whole."
  (let ((half (/ (%half-break host) (max length 1d-9))) (cuts '()) (left '()) (from 0.0d0))
    (dolist (break breaks)
      (if (consp break)
          (let ((u (funcall place (first break))) (v (funcall place (second break))))
            (when (and u v) (push (list (min u v) (max u v)) cuts)))
          (dolist (u (%crossings-with host at break))
            (push (list (- u half) (+ u half)) cuts))))
    (loop for (u v) in (sort cuts #'< :key #'first)
          do (when (> (- (min u 1.0d0) from) 1d-9) (push (list from (min u 1.0d0)) left))
             (setf from (max from v)))
    (when (> (- 1.0d0 from) 1d-9) (push (list from 1.0d0) left))
    (nreverse left)))

(defun %broken-line (host breaks p q)
  "((P Q) ...), what BREAKS leave of the line from P to Q."
  (let* ((p (%xy p)) (way (%v- (%xy q) p)) (length (%vlen way)))
    (if (< length 1d-9)
        (list (list p q))
        (flet ((at (u) (%v+ p (%v* u way))))
          (loop for (u v) in (%pieces-left host breaks #'at
                                           (lambda (point)
                                             (let ((u (/ (reduce #'+ (mapcar #'* (%v- (%xy point) p) way)) (* length length))))
                                               (and (<= -1d-9 u (+ 1 1d-9)) (< (%vlen (%v- (%xy point) (at u))) 1d-6) u)))
                                           length)
                collect (list (at u) (at v)))))))

(defun %broken-arc (host breaks center radius from to)
  "((FROM TO) ...), what BREAKS leave of the arc."
  (let* ((turn (let ((turn (mod (- to from) (* 2 pi)))) (if (zerop turn) (* 2 pi) turn))) (center (%xy center)))
    (flet ((at (u) (let ((angle (+ from (* u turn)))) (%v+ center (list (* radius (cos angle)) (* radius (sin angle)))))))
      (loop for (u v) in (%pieces-left host breaks #'at
                                       (lambda (point)
                                         (let* ((way (%v- (%xy point) center))
                                                (u (/ (mod (- (atan (second way) (first way)) from) (* 2 pi)) turn)))
                                           (and (<= u (+ 1 1d-9)) (< (abs (- (%vlen way) radius)) 1d-6) u)))
                                       (* radius turn))
            collect (list (+ from (* u turn)) (+ from (* v turn)))))))

;;; --- What follows ---------------------------------------------------------------------------------------------------

(defun %follow-breaks (entity)
  "ENTITY changed, or is erased: draw the dimensions that it cuts again."
  (let ((host (clautolisp.autolisp-runtime:current-evaluation-host)))
    (when (typep host 'cador)
      (dolist (handle (%reactors-of entity))
        (let ((data (safe-find-entity (cador-active-drawing host) handle)))
          (when (and data (equalp "BREAKDATA" (%data-type-string (entity-handle-data data))))
            (let ((dimension (safe-find-entity
                              (cador-active-drawing host)
                              (princ-to-string
                               (cdr (assoc 330 (member '(100 . "AcDbBreakData") (entity-handle-data data) :test #'equal)))))))
              (when dimension
                (setf (entity-handle-data dimension) (%drawn-again host (entity-handle-data dimension)))))))))))

(defun %own-breaks (host copy)
  "The BREAKDATA of COPY, a copy of a dimension, is that of its own."
  (let ((there (%break-data host (entity-handle-data copy))))
    (when there (%put-break-references host copy (%break-references there)))))

(defun %move-breaks (host entity motion)
  "ENTITY has moved: so do its manual breaks, and what crosses it now cuts it."
  (let ((there (and (%dimension-p entity) (%break-data host (entity-handle-data entity)))))
    (when there
      (%put-break-references
       host entity
       (loop for reference in (%break-references there)
             collect (if (%group reference 331)
                         reference
                         (let ((moved (%moved-groups host (list (cons 0 "LINE") (cons 100 "AcDbLine")
                                                                (cons 10 (%group reference 10)) (cons 11 (%group reference 11)))
                                                     motion)))
                           (%manual-reference (%group reference 91) (%group moved 10) (%group moved 11)))))))))

;;; --- The command ----------------------------------------------------------------------------------------------------

(defun %dimension-lines (host entity)
  "The lines and the arcs that ENTITY shows, as entities."
  (loop for part in (%dimension-block-entities host (%com-string (%entity-group-value entity 2)))
        when (and part (member (entity-handle-kind part) '(:line :arc))) collect part))

(defun %break-by-all (host entity)
  "The option Auto: every curve of the space of ENTITY that crosses it."
  (let* ((there (%break-data host (entity-handle-data entity)))
         (references (and there (%break-references there)))
         (lines (%dimension-lines host entity)) (new '()))
    (clautolisp.drawing:do-entities (other (cador-active-drawing host))
      (when (and (not (eq other entity))
                 (equalp (entity-handle-block other) (entity-handle-block entity))
                 (not (find (entity-handle-id other) references
                            :key (lambda (reference) (princ-to-string (%group reference 331))) :test #'equalp))
                 (some (lambda (line) (%entity-crossed-by-p host line other)) lines))
        (push (%object-reference (entity-handle-id other)) new)))
    (when new (%put-break-references host entity (append references (nreverse new))))))

(defun %entity-crossed-by-p (host line other)
  (flet ((crosses-p (at)
           (%crossings-with host at other)))
    (if (eq :line (entity-handle-kind line))
        (let* ((p (%xy (%entity-group-value line 10))) (way (%v- (%xy (%entity-group-value line 11)) p)))
          (and (plusp (%vlen way)) (crosses-p (lambda (u) (%v+ p (%v* u way))))))
        (let* ((center (%xy (%entity-group-value line 10))) (radius (%num (%entity-group-value line 40)))
               (from (%num (%entity-group-value line 50)))
               (turn (mod (- (%num (%entity-group-value line 51)) from) (* 2 pi))))
          (crosses-p (lambda (u)
                       (let ((angle (+ from (* u turn))))
                         (%v+ center (list (* radius (cos angle)) (* radius (sin angle)))))))))))

(defun %break-manually (host entity from to)
  (let* ((there (%break-data host (entity-handle-data entity)))
         (index (position-if (lambda (line)
                               (and (eq :line (entity-handle-kind line))
                                    (let* ((p (%xy (%entity-group-value line 10))) (way (%v- (%xy (%entity-group-value line 11)) p))
                                           (length (%vlen way)))
                                      (and (plusp length)
                                           (> 1d-6 (/ (abs (%iw-cross2 way (%v- (%xy from) p))) length))))))
                             (%dimension-lines host entity))))
    (%put-break-references host entity
                           (append (and there (%break-references there))
                                   (list (%manual-reference (or index 0) (%3d from) (%3d to)))))))

(defun %cmd-dimbreak (host tokens)
  "DIMBREAK: a dimension, then the objects that cut it up to RETURN; or Auto, which RETURN means at first, Remove, or
Manual and two points. Multiple: several dimensions, then Auto or Remove."
  (flet ((end-p () (or (null tokens) (%note-input-end (first tokens))))
         (option-p (&rest names) (when (apply #'%command-option-p (first tokens) names) (pop tokens) t)))
    (cond
      ((end-p))
      ((option-p "m" "multiple")
       (multiple-value-bind (entities rest) (%command-selection host tokens)
         (setf tokens rest)
         (unless (end-p)
           (let ((dimensions (remove-if-not #'%dimension-p entities)))
             (cond ((option-p "r" "remove") (dolist (entity dimensions) (%put-break-references host entity '())))
                   ((or (option-p "a" "auto") (equal "" (first tokens)))
                    (when (equal "" (first tokens)) (pop tokens))
                    (dolist (entity dimensions) (%break-by-all host entity))))))))
      (t
       (multiple-value-bind (entity point rest) (%take-dimension-pick host tokens)
         (declare (ignore point))
         (setf tokens rest)
         (when (and entity (%dimension-p entity))
           (loop
             with chosen = nil
             do (cond
                  ((end-p) (return))
                  ((equal "" (first tokens)) (pop tokens) (unless chosen (%break-by-all host entity)) (return))
                  ((option-p "a" "auto") (%break-by-all host entity) (return))
                  ((option-p "r" "remove") (%put-break-references host entity '()) (return))
                  ((option-p "m" "manual")
                   (let ((points '()))
                     (loop until (or (= 2 (length points)) (end-p))
                           do (let ((point (%command-token-point (pop tokens))))
                                (when point (push (%out-of-ucs point) points))))
                     (when (rest points) (%break-manually host entity (second points) (first points)))
                     (return)))
                  (t (multiple-value-bind (other point rest) (%take-dimension-pick host tokens)
                       (declare (ignore point))
                       (setf tokens rest)
                       (when (and other (not (eq other entity)))
                         (setf chosen t)
                         (let* ((there (%break-data host (entity-handle-data entity)))
                                (references (and there (%break-references there))))
                           (unless (find (entity-handle-id other) references
                                         :key (lambda (reference) (princ-to-string (%group reference 331))) :test #'equalp)
                             (%put-break-references
                              host entity (append references (list (%object-reference (entity-handle-id other)))))))))))))))))
  tokens)

(define-cador-command "DIMBREAK" '%cmd-dimbreak)
