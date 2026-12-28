;;;; command-imprint.lisp -- IMPRINT and the option Imprint of SOLIDEDIT, MREDO, GROUPEDIT and LAYERPMODE of AutoCAD, IMAGEQUALITY,
;;;; RESETBLOCK and SHADE.
;;;; Measured in AutoCAD 2022, BricsCAD V25 and V27: probes/sunset/probe-more-commands-32.lsp and -33.lsp.

(in-package #:clautolisp.cador)

;;; --- imprints -----------------------------------------------------------------------------------------------------

(defun %lies-on-p (edge face)
  "Whether the whole EDGE is on the surface of FACE."
  (loop for part in '(0.0d0 0.29d0 0.5d0 0.83d0 1.0d0) always (< (abs (%surface-distance face (%redge-at edge part))) 1d-6)))

(defun %touches-face-p (edge face)
  "Whether EDGE has a point on FACE."
  (flet ((height (part) (%surface-distance face (%redge-at edge part)))
         (here-p (part)
           (multiple-value-bind (inside distance) (%in-face-p face (%redge-at edge part)) (or inside (and distance (< distance 1d-6))))))
    (loop with count = 64 with last = nil
          for i from 0 to count for part = (/ (float i 1.0d0) count) for height = (height part)
          thereis (or (and (< (abs height) 1d-6) (here-p part))
                      (and last (minusp (* last height))
                           (let ((low (/ (1- i) (float count 1.0d0))) (high part))
                             (loop repeat 50 for middle = (/ (+ low high) 2)
                                   do (if (minusp (* last (height middle))) (setf high middle) (setf low middle)))
                             (here-p low))))
          do (setf last height))))

(defun %without-hanging (pieces border)
  "PIECES without those that end where no other one and none of the edges BORDER is: they divide nothing."
  (flet ((held-p (point piece)
           (or (some (lambda (edge) (< (nth-value 1 (%nearest-part edge point)) (* 100 +region-gap+))) border)
               (some (lambda (other)
                       (and (not (eq other piece))
                            (or (< (%vlen (%v- point (redge-from other))) (* 100 +region-gap+))
                                (< (%vlen (%v- point (redge-to other))) (* 100 +region-gap+)))))
                     pieces))))
    (loop
      (let ((left (remove-if-not (lambda (piece)
                                   (or (%whole-redge-p piece) (and (held-p (redge-from piece) piece) (held-p (redge-to piece) piece))))
                                 pieces)))
        (when (= (length left) (length pieces)) (return pieces))
        (setf pieces left)))))

(defun %divided-face (face edges)
  "(values FACES PIECES): what FACE becomes when EDGES are drawn on it, the new faces first, and the parts of EDGES that divide it."
  (let* ((border (loop for loop in (sface-loops face) unless (%point-loop-p loop) append loop))
         (lying (remove-if-not (lambda (edge) (%lies-on-p edge face)) edges))
         (pieces (and lying border
                      (%without-hanging
                       (remove-if-not (lambda (piece)
                                        (multiple-value-bind (inside distance) (%in-face-p face (%redge-at piece 1/2))
                                          (and inside distance (< 1d-6 distance))))
                                      (%distinct-pieces
                                       (loop for edge in lying
                                             append (%redge-pieces edge (loop for other in (append border lying)
                                                                              unless (eq other edge) append (%redges-cross edge other))))))
                       border))))
    (if (null pieces)
        (values (list face) '())
        (let* ((ends (loop for piece in pieces collect (redge-from piece) collect (redge-to piece)))
               (around (loop for edge in border append (%redge-pieces edge ends)))
               (loops (%chained-on-surface (append around pieces (mapcar #'%reversed-redge pieces))
                                           (lambda (place) (%surface-normal face place))))
               (faces (and loops (%faces-on-surface face loops))))
          (unless faces (error 'unknown-meeting))
          ;; the old one is that at the left of the curve; when the border does not reach it, one that has a part of the border
          (flet ((has-p (face edges) (some (lambda (loop) (intersection loop edges :test #'eq)) (sface-loops face))))
            (let ((old (or (find-if (lambda (one) (and (has-p one (list (first pieces))) (has-p one around))) faces)
                           (find-if (lambda (one) (has-p one around)) faces)
                           (first faces))))
              (values (append (remove old faces :test #'eq) (list old)) pieces)))))))

(defun %imprinted-solid (faces edges)
  "FACES of a solid with EDGES drawn on them; what is new comes first."
  (let ((front '()) (kept '()) (points '()))
    (dolist (face faces)
      (multiple-value-bind (parts pieces) (%divided-face face edges)
        (dolist (piece pieces) (unless (%whole-redge-p piece) (push (redge-from piece) points) (push (redge-to piece) points)))
        (setf front (append (butlast parts) front))
        (push (first (last parts)) kept)))
    (let ((all (append front (nreverse kept))))
      ;; an edge that the drawing cuts is cut on both of its sides
      (loop for face in all
            collect (let ((new (copy-solid-face face)))
                      (setf (sface-loops new)
                            (loop for loop in (sface-loops face)
                                  collect (if (%point-loop-p loop) loop (loop for edge in loop append (%redge-pieces edge points)))))
                      new)))))

(defun %reach-of (faces edges)
  "How large what FACES and EDGES take up together is at most."
  (let ((points (append (loop for face in faces append (%sface-box-points face)) (loop for edge in edges append (%redge-box-points edge)))))
    (loop for point in points maximize (%vlen (%v- point (first points))))))

(defun %edges-of-curve-in-space (host entity)
  "The edges of the curve ENTITY, a spline or a helix that is in no plane too; NIL for what cannot be read."
  (case (entity-handle-kind entity)
    ((:spline :helix)
     (let* ((data (entity-handle-data entity)) (own (or (rest (member '(100 . "AcDbSpline") data :test #'equalp)) data))
            ;; what comes after that is of the helix
            (form (%data-spline-form (ldiff own (member 100 own :key #'%code)))))
       (when form (mapcar #'%curve-redge (%scurves-of-form form)))))
    (:polyline (or (values (%path-edges host entity)) (values (%redges-of-curve host entity))))
    (t (values (%redges-of-curve host entity)))))

(defun %edges-to-imprint (host entity faces)
  "The edges that ENTITY draws on the solid of FACES, or NIL for what cannot be read."
  (cond ((%region-p entity) (loop for face in (%region-faces (entity-handle-data entity) t) append (reduce #'append (rface-loops face))))
        ((or (%solid-p entity) (%surface-p entity))
         (let* ((sides (%solid-faces (entity-handle-data entity) t)) (*solid-size* (%reach-of (append sides faces) '())))
           (append
            (loop for side in sides append (loop for loop in (sface-loops side) unless (%point-loop-p loop) append loop))
            ;; where its sides go through those of the solid
            (loop for side in sides
                  for border = (loop for loop in (sface-loops side) unless (%point-loop-p loop) append loop)
                  append (loop for face in faces
                               unless (or (%same-surface-p side face) (%apart-p side face))
                                 append (loop for curve in (%surfaces-meet side face)
                                              append (remove-if-not (lambda (piece) (%in-face-p side (%redge-at piece 1/2)))
                                                                    (%redge-pieces curve (loop for edge in border append (%redges-cross curve edge))))))))))
        (t (%edges-of-curve-in-space host entity))))

(defun %imprint-objects (host name solid change)
  "Objects drawn on SOLID, until RETURN; each one goes away when the answer after it says so. CHANGE puts the new faces."
  (let ((erase nil))
    (loop
      (let ((token (first *answers*)))
        (when (or (null token) (%note-input-end token)) (setf *answers* '()) (throw 'no-more-answers t))
        (let ((entity (and (not (equal "" token)) (%take-pick host *answers*))))
          (pop *answers*)
          (cond ((equal "" token) (return))
                ((null entity))
                ((eq entity solid) (%region-notice host "A different object must be selected for the imprint."))
                (t (let* ((faces (%solid-faces (entity-handle-data solid) t)) (*follow-meetings* t) (edges (with-solid-sides (host name) (%edges-to-imprint host entity faces))))
                     (cond ((null edges) (%region-notice host "~A: clautolisp makes no imprint of this object." name))
                           ((notany (lambda (edge) (some (lambda (face) (%touches-face-p edge face)) faces)) edges)
                            (%region-notice host "The selected object must intersect the faces of the solid.")
                            (%report-edit-option "IMPRINT of an object that does not touch the solid" "it asks for another one" "it ends")
                            (when (%command-bricscad-p) (throw 'no-more-answers t)))
                           (t (setf erase (%answer-yes-p erase))
                              (let ((made (with-solid-sides (host name)
                                            (let ((made (%imprinted-solid faces edges))) (if (%closed-faces-p made) made (error 'unknown-meeting))))))
                                (when made
                                  (funcall change made)
                                  (when erase (%erase-entity-and-run host entity))))))))))))))

(defun %cmd-imprint (host tokens)
  "IMPRINT: a solid, then objects whose edges divide its faces, each with whether it goes away."
  (let ((*answers* tokens))
    (catch 'no-more-answers
      (let ((solid (loop (let ((token (first *answers*)))
                           (when (or (null token) (equal "" token) (%note-input-end token))
                             (when (equal "" token) (pop *answers*))
                             (throw 'no-more-answers t))
                           (pop *answers*)
                           (let ((solid (%picked-solid host token))) (when solid (return solid)))))))
        (unless (%solid-faces (entity-handle-data solid) t)
          (%region-notice host "IMPRINT: clautolisp cannot read this solid.")
          (throw 'no-more-answers t))
        (%imprint-objects host "IMPRINT" solid (lambda (faces) (%change-solid solid faces)))))
    *answers*))

;;; --- MREDO --------------------------------------------------------------------------------------------------------

(defun %cmd-mredo (host tokens)
  "MREDO: how many steps come back, All, or Last."
  (let ((*answers* tokens))
    (catch 'no-more-answers
      (loop
        (let ((token (first *answers*)))
          (when (or (null token) (%note-input-end token)) (setf *answers* '()) (throw 'no-more-answers t))
          (pop *answers*)
          (let* ((number (%command-token-number token))
                 (count (cond ((or (equal "" token) (%command-option-p token "l" "last")) 1)
                              ((%command-option-p token "a" "all") most-positive-fixnum)
                              ((and number (= number (round number)) (<= 1 number 32767)) (round number)))))
            (when count
              (unless (cador-redo-steps host count) (%command-notice host "MREDO: nothing to redo"))
              (return))))))
    *answers*))

;;; --- GROUPEDIT ----------------------------------------------------------------------------------------------------

(defun %groups-of-entity (host entity)
  "The handles of the groups that ENTITY is in, the last one made first."
  (sort (loop for (nil . handle) in (%groups host) when (member entity (%group-entities host handle)) collect handle)
        #'> :key (lambda (handle) (parse-integer handle :radix 16))))

(defun %cmd-groupedit (host tokens)
  "GROUPEDIT: an entity of a group, or Name and its name; then Add objects, Remove objects or REName."
  (let ((*answers* tokens) (group nil))
    (catch 'no-more-answers
      (flet ((next ()
               (let ((token (first *answers*)))
                 (when (or (null token) (%note-input-end token)) (setf *answers* '()) (throw 'no-more-answers t))
                 (pop *answers*)
                 token)))
        (loop until group
              do (let* ((kept *answers*) (token (next)))
                   (cond ((equal "" token) (throw 'no-more-answers t))
                         ((%command-option-p token "n" "name")
                          (loop until group
                                do (let ((name (next)))
                                     (when (equal "" name) (throw 'no-more-answers t))
                                     (setf group (and (stringp name) (cdr (assoc name (%groups host) :test #'string-equal)))))))
                         (t (let ((entity (%take-pick host kept))) (setf group (and entity (first (%groups-of-entity host entity)))))))))
        (let ((key (nth-value 1 (%answer '() '(:add "a" "add" "add objects") '(:remove "r" "remove" "remove objects") '(:rename "ren" "rename")))))
          (case key
            ((:add :remove)
             (multiple-value-bind (entities rest) (%command-selection host *answers* :groups (eq key :add))
               (setf *answers* rest)
               (let ((present (%group-handles host group)) (chosen (mapcar #'entity-handle-id entities)))
                 (%set-group-handles host group
                                     (if (eq key :add)
                                         (append present (remove-if (lambda (id) (member id present :test #'equalp)) chosen))
                                         (remove-if (lambda (id) (member id chosen :test #'equalp)) present))))))
            (:rename
             (loop
               (let ((name (next)))
                 (cond ((equal "" name) (return))
                       ((and (stringp name) (not (%refused-group-name-p name)) (not (assoc name (%groups host) :test #'string-equal)))
                        (%rename-dictionary-entry host (%named-object-handle host "ACAD_GROUP") (car (rassoc group (%groups host) :test #'equalp))
                                                  (string-upcase name))
                        (return))))))))))
    *answers*))

;;; --- LAYERPMODE, IMAGEQUALITY, RESETBLOCK, SHADE ------------------------------------------------------------------

(defun %cmd-layerpmode (host tokens)
  "LAYERPMODE of AutoCAD: ON or OFF, whether LAYERP takes changes of layers back. In BricsCAD it is a system variable."
  (if (eq :bricscad (%current-product))
      (funcall (funcall '%sysvar-command host "LAYERPMODE") host tokens)
      (let ((*answers* tokens))
        (catch 'no-more-answers
          (case (nth-value 1 (%answer '() '(:on "on") '(:off "off")))
            (:on (setf (getf (cador-edit-choices host) :layerp-off) nil))
            (:off (setf (getf (cador-edit-choices host) :layerp-off) t))))
        *answers*)))

(defun %cmd-imagequality (host tokens)
  "IMAGEQUALITY: High or Draft, for all the images of the drawing."
  (let ((*answers* tokens))
    (catch 'no-more-answers
      (let ((key (nth-value 1 (%answer '() '(:high "h" "high") '(:draft "d" "draft")))))
        (when key
          (%ensure-raster-variables host :image)
          (%entity-set-group (safe-find-entity (cador-active-drawing host) (%named-object-handle host "ACAD_IMAGE_VARS")) 71 (if (eq key :high) 1 0)))))
    *answers*))

(defun %cmd-resetblock (host tokens)
  "RESETBLOCK: inserts; those of a block without parameters stay as they are."
  (multiple-value-bind (entities rest) (%command-selection host tokens)
    (unless (%input-ended-early-p)
      (%command-notice host "RESETBLOCK: ~D block~:P reset" (count :insert entities :key #'entity-handle-kind)))
    rest))

(define-cador-command "IMPRINT" '%cmd-imprint)
(define-cador-command "MREDO" '%cmd-mredo)
(define-cador-command "GROUPEDIT" '%cmd-groupedit)
(define-cador-command "LAYERPMODE" '%cmd-layerpmode)
(define-cador-command "IMAGEQUALITY" '%cmd-imagequality)
(define-cador-command "RESETBLOCK" '%cmd-resetblock)
(define-cador-command "SHADE" '%cmd-recognised-noop)
