(in-package #:clautolisp.cador)

;;;; Arrays, DIVIDE / MEASURE, ADDSELECTED and JOIN (alref Phase 4 S2 / S4).
;;;;
;;;; Built against probes/sources/probe-commands.lsp (BricsCAD V26, job
;;;; 16914406700; AutoCAD 2022 alongside). The ORDER copies are created in
;;;; is part of what was measured -- ENTNEXT walks it:
;;;;   -ARRAY rectangular  column by column on AutoCAD (0,0) (0,2) (3,0) ...
;;;;                       (job 16915375455), row by row on BricsCAD
;;;;                       (0,0) (3,0) (6,0) (0,2) ...
;;;;   3DARRAY            levels innermost; then rows, columns outermost on
;;;;                       AutoCAD (its 3darray.lsp add-on, job 16915676646);
;;;;                       columns, rows outermost on BricsCAD
;;;;   polar              counter-clockwise from the original
;;;; The original stays the first item. ARRAYRECT, ARRAYPOLAR, ARRAYPATH and
;;;; ARRAYEDIT are in associative-arrays.lisp.

(defun %copy-translated (host entity dx dy &optional (dz 0.0d0))
  (%copy-moved host entity (%translation dx dy dz) :in-command t))

(defun %copy-rotated (host entity center angle rotate-items)
  "A copy of ENTITY turned by ANGLE about CENTER: moved along the circle,
and itself rotated when ROTATE-ITEMS."
  (let ((turn (%rotation center (%command-direction '(0.0d0 0.0d0 1.0d0)) angle)))
    (if rotate-items
        (%copy-moved host entity turn :in-command t)
        ;; Move the item's reference point only, keeping its orientation.
        (let* ((p (%3d (%entity-group-value entity 10)))
               (p (if *command-ucs*
                      (%plane->world (%plane-axes (%3d (or (%entity-group-value entity 210) '(0 0 1)))) p)
                      p))
               (way (%v- (%move-point turn p) p)))
          (%copy-translated host entity (first way) (second way) (third way))))))

(defun %copy-along-ucs (host entity dx dy &optional (dz 0.0d0))
  "A copy of ENTITY moved by (DX DY DZ) in the UCS."
  (destructuring-bind (x y z) (%command-direction (list dx dy dz))
    (%copy-translated host entity x y z)))

(defun %rect-array (host entities rows cols row-gap col-gap &key column-major)
  (let ((cells (if column-major
                   (loop for c below cols append (loop for r below rows collect (list r c)))
                   (loop for r below rows append (loop for c below cols collect (list r c))))))
    (dolist (cell cells)
      (destructuring-bind (r c) cell
        (unless (and (zerop r) (zerop c))
          (dolist (e entities)
            (%copy-along-ucs host e (* c col-gap) (* r row-gap))))))))

(defun %polar-array (host entities center items fill rotate)
  (let ((step (if (>= (abs fill) 360) (/ fill items) (/ fill (max 1 (1- items))))))
    (loop for i from 1 below items
          for angle = (* i step (/ pi 180))
          do (dolist (e entities)
               (%copy-rotated host e center angle rotate)))))

;;; 3DARRAY _Rectangular: rows columns levels, then the three distances.
(defun %cmd-3darray (host tokens)
  (multiple-value-bind (entities rest) (%command-selection host tokens)
    (when (%command-option-p (first rest) "r" "rectangular")
      (pop rest)
      (let* ((rows (round (or (%command-token-number (pop rest)) 1)))
             (cols (round (or (%command-token-number (pop rest)) 1)))
             (levels (round (or (%command-token-number (pop rest)) 1)))
             (dy (if (> rows 1) (or (%command-token-number (pop rest)) 0) 0))
             (dx (if (> cols 1) (or (%command-token-number (pop rest)) 0) 0))
             (dz (if (> levels 1) (or (%command-token-number (pop rest)) 0) 0)))
        ;; Levels innermost on both; AutoCAD's 3darray.lsp goes column by
        ;; column (columns outermost), BricsCAD row by row.
        (flet ((cell (r c)
                 (loop for l below levels
                       unless (= 0 r c l)
                         do (dolist (e entities)
                              (%copy-along-ucs host e (* c dx) (* r dy) (* l dz))))))
          (if (%command-bricscad-p)
              (loop for r below rows do (loop for c below cols do (cell r c)))
              (loop for c below cols do (loop for r below rows do (cell r c)))))))
    rest))

;;; --- ADDSELECTED: a new object of the selected one's kind --------------
;;; Measured: a circle selected, then "5,5" "2" -> a CIRCLE at (5,5) r 2,
;;; with the selected object's layer and properties.
(defun %cmd-addselected (host tokens)
  (multiple-value-bind (entities rest) (%command-selection host (list (first tokens)) :groups nil)
    (declare (ignore rest))
    (let ((source (first entities)))
      (if (null source)
          tokens
          (let* ((command (case (entity-handle-kind source)
                            (:circle "CIRCLE") (:line "LINE") (:arc "ARC")
                            (:lwpolyline "PLINE") (:point "POINT") (:text "TEXT")
                            (:ellipse "ELLIPSE") (:spline "SPLINE")))
                 (handler (and command (gethash command *cador-commands*))))
            (if (null handler)
                (rest tokens)
                (let ((before (%selectable-entities host))
                      (remaining (funcall handler host (rest tokens))))
                  ;; The new object takes the source's layer and properties.
                  (dolist (e (set-difference (%selectable-entities host) before))
                    (%entity-set-group e 8 (%entity-group-value source 8))
                    (dolist (code *property-codes*)
                      (let ((v (%entity-group-value source code)))
                        (when v (%entity-set-property e code v)))))
                  remaining)))))))

(define-cador-command "3DARRAY"     '%cmd-3darray)
(define-cador-command "ADDSELECTED" '%cmd-addselected)

;;; --- FLATTEN (Express Tools): every point onto Z = 0 ------------------
;;; Measured on BricsCAD: (0,0,1)-(2,0,3) -> (0,0,0)-(2,0,0). (A headless
;;; AutoCAD has no Express Tools; a full install flattens the same way.)
(defun %cmd-flatten (host tokens)
  (multiple-value-bind (entities rest) (%command-selection host tokens)
    (when (%command-option-p (first rest) "y" "yes" "n" "no") (pop rest))
    (dolist (e entities)
      (%entity-map-point-groups
       e (lambda (p) (if (cddr p) (list (first p) (second p) 0.0d0) p)))
      (when (%entity-group-value e 38) (%entity-set-group e 38 0.0d0)))
    rest))

(define-cador-command "FLATTEN" '%cmd-flatten)
