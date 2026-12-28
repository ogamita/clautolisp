;;;; command-solid-profiles.lisp -- SOLPROF, which draws the edges of solids as they are seen in a viewport of a layout, and
;;;; -FLATSHOT of BricsCAD, which lays them flat as a block. UNDOENT, -3DOSNAP and the commands of BricsCAD for the 3D object snaps.
;;;;
;;;; Measured on 2026-12-27 on AutoCAD 2022, BricsCAD V25 and V27: probes/sunset/probe-solid-profiles.lsp, -2.lsp, -3.lsp and
;;;; probe-more-commands-34.lsp.

(in-package #:clautolisp.cador)

;;; --- SOLPROF -------------------------------------------------------------------------------------------------------

(defun %report-profile (given autocad bricscad)
  (clautolisp.autolisp-runtime:report-vendor-divergence "solid" "COMMAND" given autocad bricscad))

(defun %profile-layer (host prefix viewport)
  "The layer of the lines that are seen, PV, or hidden, PH, in VIEWPORT, by its handle."
  (let ((name (format nil "~A-~:@(~A~)" prefix (entity-handle-id viewport))) (bricscad (%command-bricscad-p)))
    (unless (cador-find-table-record host :layer name)
      (%report-profile "the layer that SOLPROF makes" "it is frozen in new viewports, the lines of the block are on it"
                       "the lines of the block are on the layer 0, the hidden ones have the linetype HIDDEN by their layer")
      (%ensure-layer host name)
      (if bricscad
          (when (string= "PH" prefix)
            (%ensure-linetype host "HIDDEN")
            (%set-layer-record-group host name 6 "HIDDEN"))
          (%set-layer-record-group host name 70 2)))
    name))

(defun %profile-line-groups (edge toward flat layer)
  "The groups of the entity for EDGE of a profile; FLAT when it is on the plane of the view."
  (let* ((axis (redge-axis edge))
         (normal (cond ((null axis) toward)
                       ((%bricscad-p) axis)
                       ;; the side of the viewer, or upward
                       ((minusp (if flat (%dot-product axis toward) (or (find-if (lambda (x) (< 1d-9 (abs x))) (reverse axis)) 1)))
                        (%v* -1 axis))
                       (t axis)))
         (groups (%redge-groups (if (redge-turned edge) (let ((new (copy-region-edge edge))) (setf (redge-turned new) nil) new) edge) normal)))
    (list* (first groups) (cons 100 "AcDbEntity") (cons 8 layer)
           (if (and (null axis) (not flat) (%bricscad-p)) (%put-group (rest groups) 210 toward) (rest groups)))))

(defun %block-of-lines (host name groups)
  "Put GROUPS, those of entities, into the block NAME."
  (dolist (one groups) (clautolisp.drawing:add-entity (cador-active-drawing host) one :block name)))

(defun %insert-of-block (host name layer &key (point '(0.0d0 0.0d0 0.0d0)) (scales '(1.0d0 1.0d0 1.0d0)) (angle 0.0d0))
  (let ((*command-ucs* nil))
    (%host-add-entity host (append (list (cons 0 "INSERT") (cons 100 "AcDbEntity") (cons 8 layer) (cons 100 "AcDbBlockReference")
                                         (cons 2 name) (cons 10 (%3d point)))
                                   (loop for code from 41 for scale in scales collect (cons code (%num scale)))
                                   (list (cons 50 (%num angle))))
                      'command)))

(defun %draw-profile (host entities viewport apart project smooth)
  "The blocks of the lines that show the solids ENTITIES in VIEWPORT."
  (multiple-value-bind (target direction) (%viewport-look viewport)
    (let* ((toward (%vunit direction)) (solids (loop for entity in entities for faces = (%solid-faces (entity-handle-data entity) t)
                                                     if faces collect faces
                                                       else do (%region-notice host "SOLPROF: clautolisp cannot read one of the solids.")))
           (bricscad (%command-bricscad-p)))
      (when solids
        (with-solid-sides (host "SOLPROF")
          (multiple-value-bind (seen hidden) (%profile-of-solids solids toward smooth)
            (flet ((draw (prefix edges)
                     (let* ((layer (%profile-layer host prefix viewport)) (name (%new-dimension-block host nil "*U")))
                       (%block-of-lines
                        host name
                        (loop for edge in edges
                              append (loop for piece in (if (and project (%edge-on-p edge toward)) (%one-way-pieces edge toward) (list edge))
                                           collect (%profile-line-groups
                                                    (cond ((not project) piece)
                                                          ((%edge-on-p piece toward)
                                                           (%line-redge (%point-onto (redge-from piece) toward target) (%point-onto (redge-to piece) toward target)))
                                                          (t (let ((flat (%redge-onto piece toward target toward))) (if (redge-curve flat) (%flat-curve flat) flat))))
                                                    toward project (if bricscad "0" layer)))))
                       (%insert-of-block host name layer))))
              (draw "PV" (if (or apart (not bricscad)) seen (append seen hidden)))
              ;; AutoCAD makes that of the hidden lines also when there are none
              (when (and apart (or hidden (not bricscad))) (draw "PH" hidden)))))))))

(defun %point-onto (point way place)
  (%v+ point (%v* (/ (%dot-product (%v- place point) way) (%dot-product way way)) way)))

(defun %cmd-solprof (host tokens)
  "SOLPROF: solids; whether the hidden lines go on a layer of their own, the lines on a plane, and the smooth edges away."
  (let ((viewport (%current-view-viewport host)) (choices (cador-edit-choices host)))
    (if (null viewport)
        (progn (%region-notice host "SOLPROF works in a viewport of a layout, after MSPACE.") tokens)
        (let ((*answers* tokens))
          (catch 'no-more-answers
            (let ((solids (remove-if-not #'%solid-p (%answer-selection host))))
              (if (null solids)
                  (%say "No solid selected.")
                  (let ((answers (loop for key in '(:profile-apart :profile-flat :profile-smooth-away)
                                       collect (list key (%answer-yes-p (or (not (%command-bricscad-p)) (getf choices key t)))))))
                    (when (some (lambda (answer) (not (second answer))) answers)
                      (%report-profile "No as an answer of SOLPROF" "the default is Yes the next time too" "it is the default the next time"))
                    (unless (%input-ended-early-p)
                      (loop for (key value) in answers do (setf (getf (cador-edit-choices host) key) value))
                      (destructuring-bind ((k1 apart) (k2 flat) (k3 away)) answers
                        (declare (ignore k1 k2 k3))
                        (unless apart
                          (%report-profile "SOLPROF without a layer for the hidden lines" "they are left out" "they are drawn with the others"))
                        (%draw-profile host solids viewport apart flat (not away))
                        (%say "~D solid~:P selected." (length solids))))))
              nil))
          *answers*))))

(define-cador-command "SOLPROF" '%cmd-solprof)

;;; --- -FLATSHOT -----------------------------------------------------------------------------------------------------

(defun %answer-line-color ()
  "The groups of the colour of lines, or T when the one of before stays."
  (loop
    (let ((token (first *answers*)))
      (when (or (null token) (%note-input-end token)) (setf *answers* '()) (throw 'no-more-answers t))
      (pop *answers*)
      (cond ((equal "" token) (return t))
            ((not (stringp token)))
            ((%command-option-p token "byl" "bylayer") (return '()))
            ((%command-option-p token "byb" "byblock") (return (list (cons 62 0))))
            ((%command-option-p token "t" "truecolor")
             (let ((true (%layer-true-color-number (or (pop *answers*) ""))))
               (when true (return (%with-true-color-index (list (cons 420 true)))))))
            (t (let ((index (%layer-color-number token))) (when index (return (list (cons 62 index))))))))))

(defun %answer-line-type (host)
  "The groups of the linetype of lines, or T when the one of before stays. It must be in the drawing."
  (loop
    (let ((token (first *answers*)))
      (when (or (null token) (%note-input-end token)) (setf *answers* '()) (throw 'no-more-answers t))
      (pop *answers*)
      (cond ((equal "" token) (return t))
            ((not (stringp token)))
            ((%command-option-p token "byl" "bylayer") (return '()))
            ((%command-option-p token "byb" "byblock") (return (list (cons 6 "ByBlock"))))
            (t (let ((record (cador-find-table-record host :ltype token)))
                 (if record
                     (return (list (cons 6 (symbol-table-record-name record))))
                     (%note-refused-input "Linetype ~A not found" token))))))))

(defun %flat-lines-options (host choices)
  "The advanced options of -FLATSHOT: CHOICES with what the answers change."
  (flet ((lines (kind)
           (let ((type (%answer-line-type host)) (color (%answer-line-color)) (old (getf choices kind)))
             (setf (getf choices kind)
                   (append (if (eq t type) (remove-if-not (lambda (group) (eql 6 (car group))) old) type)
                           (if (eq t color) (remove 6 old :key #'car) color))))))
    (loop
      (case (nth-value 1 (%answer '() '(:seen "v" "visible") '(:hidden "h" "hidden") '(:fine "r" "resolution")
                                  '(:smooth "t" "tangential") '(:layer "l" "layer")))
        (:seen (lines :seen))
        (:hidden (when (setf (getf choices :show-hidden) (%answer-yes-p (getf choices :show-hidden t))) (lines :hidden)))
        (:fine (let ((number (%answer '(:number)))) (when number (host-setvar host "ACISHLRRESOLUTION" (%num number)))))
        (:smooth (setf (getf choices :smooth) (%answer-yes-p (getf choices :smooth))))
        (:layer (setf (getf choices :keep-layer) (%answer-yes-p (getf choices :keep-layer))))
        (t (return choices))))))

(defun %flat-lines (host choices)
  "The groups of the lines that show the solids, surfaces and regions of the current space, in the axes of the view."
  (let* ((entities (remove-if-not (lambda (entity) (or (%solid-p entity) (%surface-p entity) (%region-p entity))) (%selectable-entities host)))
         (toward (%vunit (%3d (host-getvar host "VIEWDIR")))) (across (%screen-axes toward (%num (host-getvar host "VIEWTWIST"))))
         (axes (append across (list toward))) (up (%world->plane axes '(0.0d0 0.0d0 1.0d0))) (found '()) (solids '()))
    (dolist (entity (remove-if-not (lambda (entity) (%in-active-space-p host entity)) entities))
      (let ((faces (%faces-to-draw-on entity t))) (when faces (push faces solids) (push entity found))))
    (setf solids (nreverse solids) found (nreverse found))
    (when solids
      (multiple-value-bind (seen hidden) (%profile-of-solids solids toward (getf choices :smooth))
        (flet ((groups (edge kind)
                 (let ((layer (if (getf choices :keep-layer) (%layer-of-edge edge solids found) (%current-layer-name host))))
                   (loop for piece in (if (%edge-on-p edge toward) (%one-way-pieces edge toward) (list edge))
                         for line = (%profile-line-groups (%flat-redge piece toward axes) '(0.0d0 0.0d0 1.0d0) t layer)
                         collect (append (subseq line 0 3) (getf choices kind)
                                         (if (string= "LINE" (cdr (first line))) (%put-group (nthcdr 3 line) 210 up) (nthcdr 3 line)))))))
          (append (loop for edge in seen append (groups edge :seen))
                  (when (getf choices :show-hidden t) (loop for edge in hidden append (groups edge :hidden)))))))))

(defun %layer-of-edge (edge solids entities)
  "The layer of the one of ENTITIES, with the sides SOLIDS, that EDGE is on."
  (let ((middle (%redge-at edge 0.4637d0)))
    (or (loop for faces in solids for entity in entities
              when (some (lambda (face) (and (< (abs (%surface-distance face middle)) 1d-6) (%on-face-p face middle))) faces)
                return (%entity-group-value entity 8))
        "0")))

(defun %cmd-flatshot (host tokens)
  "-FLATSHOT: Insert a new block of the lines that show the solids, Replace the block of an insert, or the Advanced options first."
  (let ((*answers* tokens) (choices (copy-list (getf (cador-edit-choices host) :flatshot))))
    (catch 'no-more-answers
      (loop
        (let ((key (nth-value 1 (%answer '() '(:insert "i" "insert") '(:replace "r" "replace") '(:export "e" "export") '(:options "a" "advanced")))))
          (ecase key
            ((nil))
            (:options (setf choices (%flat-lines-options host choices))
             (unless (%input-ended-early-p) (setf (getf (cador-edit-choices host) :flatshot) choices)))
            (:export (%region-notice host "-FLATSHOT: clautolisp does not write the lines to a file; insert them as a block.") (return))
            (:replace
             (let* ((insert (%next-pick host (lambda (entity) (eq :insert (entity-handle-kind entity))))) (name (%entity-group-value insert 2))
                    (lines (%flat-lines host choices)))
               (when lines
                 (dolist (entity (%dimension-block-entities host name)) (when entity (setf (entity-handle-deleted-p entity) t)))
                 (%block-of-lines host name lines))
               (return)))
            (:insert
             (let ((lines (%flat-lines host choices)))
               (when lines
                 (let ((name (%new-dimension-block host (format nil "A$CFLATSHOT_~X" (clautolisp.drawing:drawing-handle-seed (cador-active-drawing host))))))
                   (%block-of-lines host name lines)
                   (setf *answers* (%insert-named-block host name *answers*))))
               (return))))))
      nil)
    *answers*))

(define-cador-command "-FLATSHOT" '%cmd-flatshot)

;;; --- UNDOENT ---------------------------------------------------------------------------------------------------------

(defun %revisions-of (host entity)
  "What the groups of ENTITY were before each of the last commands that changed it, the newest first; now first of all."
  (let ((revisions (list (entity-handle-data entity))))
    (loop for (nil . drawing) in (undo-state-entries (%undo-state host))
          for before = (safe-find-entity drawing (entity-handle-id entity))
          while before
          do (unless (equalp (entity-handle-data before) (first revisions)) (push (entity-handle-data before) revisions)))
    (nreverse revisions)))

(defun %cmd-undoent (host tokens)
  "UNDOENT of BricsCAD: an object, and how many of its changes to take back; rEvisions tells how many there are, Redo brings one back."
  (let ((*answers* tokens))
    (catch 'no-more-answers
      (let* ((entity (%next-pick host (constantly t))) (revisions (%revisions-of host entity)) (count (length revisions)) (at 0))
        (loop
          (multiple-value-bind (number key) (%answer '(:count) '(:count "e" "revisions") '(:redo "r" "redo") '(:exit "x" "exit"))
            (case key
              (:exit (return))
              (:count (%say "The entity has ~D revision~:P" count))
              (t (let ((to (if key (1- at) (+ at (or number 1)))))
                   (if (< -1 to count)
                       (progn (setf at to (entity-handle-data entity) (copy-tree (nth at revisions)))
                              (%note-entity-modified entity))
                       (%say "Only ~D revision~:P are available in stack" count))))))))
      nil)
    *answers*))

(define-cador-command "UNDOENT" '%cmd-undoent)

;;; --- the 3D object snaps ---------------------------------------------------------------------------------------------

(defparameter *solid-snap-bits*
  '(("ZNONE" . 1) ("ZVERTEX" . 2) ("ZMIDPOINT" . 4) ("ZCENTER" . 8) ("ZKNOT" . 16) ("ZPERPENDICULAR" . 32) ("ZNEAREST" . 64)))

(defun %solid-snap-number (token)
  "The value of 3DOSMODE for the list TOKEN of 3D object snaps, or NIL."
  (let ((number 0))
    (dolist (name (%split-string-on #\, token) number)
      (let ((name (string-upcase (string-left-trim "_" (string-trim " " name)))))
        (cond ((member name '("NON" "NONE") :test #'string=) (setf number 0))
              ((member name '("OF" "OFF") :test #'string=)
               (%report-edit-option "OFF of -3DOSNAP" "3DOSMODE is 0" "3DOSMODE is 1")
               (setf number (if (%command-bricscad-p) 1 0)))
              (t (let ((entry (and (<= 3 (length name))
                                   (find-if (lambda (entry) (let ((end (mismatch name (car entry)))) (or (null end) (= end (length name))))) *solid-snap-bits*))))
                   (cond ((null entry) (return nil))
                         ((equal "ZNONE" (car entry))
                          (%report-edit-option "ZNONe of -3DOSNAP" "3DOSMODE is 1" "3DOSMODE is 0")
                          (unless (%command-bricscad-p) (setf number 1)))
                         (t (setf number (logior number (cdr entry))))))))))))

(defun %cmd-solid-snaps (host tokens)
  "-3DOSNAP: the 3D object snaps, in 3DOSMODE. RETURN, for none, switches them off."
  (let ((*answers* tokens))
    (catch 'no-more-answers
      (loop
        (let* ((token (first *answers*)) (number (and (stringp token) (string/= "" token) (%solid-snap-number token))))
          (when (or (null token) (%note-input-end token)) (setf *answers* '()) (throw 'no-more-answers t))
          (pop *answers*)
          (cond (number (host-setvar host "3DOSMODE" number) (return))
                ((equal "" token)
                 (%report-edit-option "RETURN at -3DOSNAP" "3DOSMODE is 0" "3DOSMODE is 1")
                 (host-setvar host "3DOSMODE" (if (%command-bricscad-p) 1 0))
                 (return))
                (t (%note-refused-input "-3DOSNAP does not know the 3D object snap ~A" token)))))
      nil)
    *answers*))

(define-cador-command "-3DOSNAP" '%cmd-solid-snaps)

(defun %switch-solid-snap (host bit)
  (host-setvar host "3DOSMODE" (logxor bit (logandc2 (host-getvar host "3DOSMODE") 1))))

(define-cador-command "ZVERTEX" (lambda (host tokens) (%switch-solid-snap host 2) tokens))
(define-cador-command "ZMIDPOINT" (lambda (host tokens) (%switch-solid-snap host 4) tokens))
(define-cador-command "ZCENTER" (lambda (host tokens) (%switch-solid-snap host 8) tokens))
(define-cador-command "ZKNOT" (lambda (host tokens) (%switch-solid-snap host 16) tokens))
(define-cador-command "ZPERPENDICULAR" (lambda (host tokens) (%switch-solid-snap host 32) tokens))
(define-cador-command "ZNEAREST" (lambda (host tokens) (%switch-solid-snap host 64) tokens))
(define-cador-command "ZNONE" (lambda (host tokens) (host-setvar host "3DOSMODE" 0) tokens))

;;; --- APERTURE and BLIPMODE -------------------------------------------------------------------------------------------

(defun %cmd-aperture (host tokens)
  "APERTURE: the size of the target of the object snaps, a whole number from 1 to 50."
  (let ((*answers* tokens))
    (catch 'no-more-answers
      (let ((size (loop for size = (%answer '(:count)) when (or (null size) (<= size 50)) return size)))
        (when size (host-setvar host "APERTURE" size)))
      nil)
    *answers*))

(define-cador-command "APERTURE" '%cmd-aperture)

(defun %cmd-blipmode (host tokens)
  "BLIPMODE of AutoCAD: ON or OFF."
  (let ((*answers* tokens))
    (catch 'no-more-answers
      (let ((key (nth-value 1 (%answer '() '(:on "on") '(:off "of" "off"))))) (when key (host-setvar host "BLIPMODE" (if (eq :on key) 1 0))))
      nil)
    *answers*))

(define-cador-command "BLIPMODE" '%cmd-blipmode)
