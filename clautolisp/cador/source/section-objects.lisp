;;;; section-objects.lisp -- the section planes (SECTIONOBJECT) of ActiveX: AddSection, the members of a Section and the
;;;; SectionManager of a document. Measured in AutoCAD 2022, BricsCAD V25.2 and V27.1: probes/sunset/probe-sections.lsp and
;;;; -2.lsp to -7.lsp.

(in-package #:clautolisp.cador)

;;; --- The groups of a section ----------------------------------------------------------------------------------------------

;; Its line is in the groups 11 after their number 92; the groups 12 after 93 are the corners behind it, in a boundary or a volume.

(defun %section-points (data code) (loop for (key . value) in data when (eql key code) collect (%3d value)))

(defun %put-section-points (data points back)
  "DATA of a section with its line through POINTS, and the corners BACK."
  (let ((head (ldiff data (member 92 data :key #'car))) (tail (rest (member 93 data :key #'car))))
    (append head (list (cons 92 (length points))) (mapcar (lambda (point) (cons 11 point)) points)
            (list (cons 93 (length back))) (mapcar (lambda (point) (cons 12 point)) back)
            (remove 12 tail :key #'car))))

(defun %section-frame (data)
  "(values UP ALONG VIEW): the unit vectors of the height of a section, of the first part of its line and of what is seen."
  (let* ((up (%vunit (%3d (%group data 10)))) (points (%section-points data 11))
         (along (if (rest points) (%v- (second points) (first points)) (list 1.0d0 0.0d0 0.0d0)))
         (across (%cross-product up along))
         (normal (if (< (%vlen across) 1d-12) (list 0.0d0 1.0d0 0.0d0) (%vunit across))))
    (values up (if (< (%vlen along) 1d-12) (list 1.0d0 0.0d0 0.0d0) (%vunit along))
            (if (logtest 4 (%group data 91 0)) normal (%v* -1 normal)))))

(defun %section-extent (data)
  "How far the line of a section goes, measured along its first part."
  (let ((points (%section-points data 11)))
    (abs (%dot-product (nth-value 1 (%section-frame data)) (%v- (first (last points)) (first points))))))

(defun %section-corners (data &optional (depth (%section-extent data)))
  "The two corners behind the ends of the line: they are as far behind its first point as the line is long, or DEPTH."
  (let* ((points (%section-points data 11)) (view (nth-value 2 (%section-frame data))))
    (flet ((behind (point) (%v+ point (%v* (- depth (%dot-product view (%v- point (first points)))) view))))
      (list (behind (first (last points))) (behind (first points))))))

;;; --- The names, and the sections of a drawing -----------------------------------------------------------------------------

(defun %all-sections (host)
  "The sections of the drawing, in the order they were made."
  (let ((sections '()))
    (clautolisp.drawing:do-entities (entity (cador-active-drawing host))
      (when (and (eq :sectionobject (entity-handle-kind entity)) (not (entity-handle-deleted-p entity)))
        (push entity sections)))
    (sort sections #'< :key (lambda (entity) (parse-integer (entity-handle-id entity) :radix 16)))))

(defun %section-name (entity) (or (%com-string (%entity-group-value entity 1)) ""))

(defun %section-named (host name &key except)
  "The section NAME, on AutoCAD in any case."
  (find-if (lambda (entity)
             (and (not (eq entity except)) (funcall (if (%bricscad-p) #'string= #'string-equal) name (%section-name entity))))
           (%all-sections host)))

(defparameter *section-base-name* "Section Plane" "AutoCAD numbers the sections; its other languages have a name of their own.")

(defun %name-and-number (name)
  "(values BASE NUMBER) of NAME, that has a number like (2) at its end or not."
  (let ((open (position #\( name :from-end t)) (end (1- (length name))))
    (if (and open (plusp open) (char= #\Space (char name (1- open))) (< (1+ open) end) (char= #\) (char name end))
             (every #'digit-char-p (subseq name (1+ open) end)))
        (values (subseq name 0 (1- open)) (parse-integer name :start (1+ open) :end end))
        (values name 1))))

(defun %unique-section-name (host name &key except (numbered (not (%bricscad-p))))
  "NAME, or NAME with the first number after its own that no section has. NUMBERED: a section without a name gets the usual one."
  (flet ((next-name (base from)
           (loop for number from from for name = (format nil "~A (~D)" base number)
                 unless (%section-named host name :except except) return name)))
    (cond ((and (string= name "") numbered) (next-name *section-base-name* 1))
          ((%section-named host name :except except) (multiple-value-bind (base number) (%name-and-number name) (next-name base (1+ number))))
          (t name))))

;;; --- AddSection -----------------------------------------------------------------------------------------------------------

(defun %new-section-settings (host section)
  "Give SECTION the object of its settings."
  (let ((settings (%new-object host (list (cons 0 "SECTION_SETTINGS") (cons 330 (entity-handle-id section))
                                          (cons 100 "AcDbSectionSettings") (cons 90 2) (cons 91 0)))))
    (setf (entity-handle-data section) (append (remove 360 (entity-handle-data section) :key #'car) (list (cons 360 settings))))))

(defun %note-section (host section)
  "The manager of the sections is in the dictionary of the drawing from the first section on. BricsCAD lists them in it."
  (%ensure-root-dictionary host)
  (let* ((root (%named-object-handle host))
         (handle (%ensure-dictionary-entry host root "ACAD_SECTION_MANAGER"
                                           (append (list (cons 0 "SECTION_MANAGER") (cons 102 "{ACAD_REACTORS") (cons 330 root)
                                                         (cons 102 "}") (cons 330 root) (cons 100 "AcDbSectionManager"))
                                                   (if (%bricscad-p) (list (cons 70 0) (cons 90 0)) (list (cons 70 1))))))
         (manager (%object-of host handle)))
    (when (and manager (%bricscad-p))
      (let ((data (entity-handle-data manager)))
        (setf (entity-handle-data manager)
              (append (%put-group data 90 (1+ (%group data 90 0))) (list (cons 330 (entity-handle-id section)))))))))

;; AutoCAD has the colour of the indicator in a second group 62, among those of the class. BricsCAD has no group for it: it is
;; kept for the session there.

(defun %own-section-groups (data) (member-if (lambda (pair) (and (eql 100 (car pair)) (equal "AcDbSection" (%com-string (cdr pair))))) data))

(defun %put-indicator-colour (data index)
  (let* ((own (%own-section-groups data)) (rest (remove 62 own :key #'car)) (at (member 92 rest :key #'car)))
    (append (ldiff data own) (ldiff rest at) (list (cons 62 index)) at)))

(defun %section-erased (entity erased-p)
  "The manager of BricsCAD no longer lists the section ENTITY that is erased, and lists again one that comes back."
  (let* ((host (clautolisp.autolisp-runtime:current-evaluation-host))
         (manager (and (%bricscad-p) (typep host 'cador) (%object-of host (%named-object-handle host "ACAD_SECTION_MANAGER")))))
    (when manager
      (let* ((data (entity-handle-data manager)) (head (ldiff data (member 90 data :key #'car))) (id (entity-handle-id entity))
             (others (remove (cons 330 id) (rest (member 90 data :key #'car)) :test #'equal))
             (listed (if erased-p others (append others (list (cons 330 id))))))
        (setf (entity-handle-data manager) (append head (list (cons 90 (length listed))) listed))))))

(defun %complete-section (host section)
  "SECTION, that was just made, gets its colour, its settings and its place in the manager."
  (unless (%bricscad-p) (setf (entity-handle-data section) (%put-indicator-colour (entity-handle-data section) 9)))
  (%new-section-settings host section)
  (%note-section host section))

(defun %add-section (host owner from to up)
  "AddSection(FromPoint, ToPoint, planeVector)."
  (let* ((from (%point-argument from "AddSection")) (to (%point-argument to "AddSection")) (up (%point-argument up "AddSection"))
         (flat (< (%vlen (%cross-product up (%v- to from))) 1d-9)))
    (when flat
      (%report-member "AddSection of a line without a length, or along the direction of its height" "an error" "a section")
      (unless (%bricscad-p) (%invalid-argument "AddSection" "points")))
    (let* ((name (%unique-section-name host ""))
           (ename (%create-entity host owner
                                  (append (%entity-head host "SECTIONOBJECT" "AcDbSection")
                                          (list (cons 90 1) (cons 91 4) (cons 1 name)
                                                (cons 10 (if (< (%vlen up) 1d-12) (list 0.0d0 0.0d0 1.0d0) (%vunit up)))
                                                (cons 40 5.0d0) (cons 41 5.0d0) (cons 70 70))
                                          (list (cons 92 2) (cons 11 from) (cons 11 to) (cons 93 0)))
                                  "AddSection"))
           (section (cador-find-entity-by-handle host (ename->handle ename "AddSection" host))))
      (%complete-section host section)
      ename)))

(setf *creation-methods* (append *creation-methods* '(("AddSection" 3 3 %add-section))))

(defun %section-copied (host entity new)
  "NEW, the copy of the section ENTITY, gets a name and settings of its own."
  (let ((settings (%object-of host (%entity-group-value entity 360))))
    (setf (entity-handle-data new) (%put-group (entity-handle-data new) 1 (%unique-section-name host (%section-name entity) :except new)))
    (%new-section-settings host new)
    (when settings
      (let ((own (%object-of host (%entity-group-value new 360))))
        (setf (entity-handle-data own) (append (ldiff (entity-handle-data own) (member 90 (entity-handle-data own) :key #'car))
                                               (copy-tree (member 90 (entity-handle-data settings) :key #'car))))))
    (when (funcall '%section-slice-p host entity) (funcall '%note-slice host new t))
    (%note-section host new)))

(defun %section-box-points (entity)
  "The points of the line and of the corners behind it; BricsCAD has a volume with its heights."
  (let* ((data (entity-handle-data entity)) (points (append (%section-points data 11) (%section-points data 12))))
    (if (and (%bricscad-p) (eql 4 (%group data 90)))
        (let ((up (%section-frame data)))
          (loop for point in points
                collect (%v+ point (%v* (%num (%group data 40)) up)) collect (%v- point (%v* (%num (%group data 41)) up))))
        points)))

(defun %moved-section (data motion)
  (%map-groups (lambda (code value)
                 (case code
                   (10 (%tidy (%move-vector motion (%3d value))))   ; a scale makes it longer
                   ((11 12) (%move-point motion (%3d value)))
                   ;; BricsCAD leaves the heights
                   ((40 41) (if (%bricscad-p) value (* (motion-scale motion) (%num value))))))
               data))

;;; --- The members of a section ---------------------------------------------------------------------------------------------

(define-entity-property "Name" (:sectionobject)
  :get (%al-string (%section-name entity))
  :put (let* ((new (%string-value value name)) (used (%section-named host new :except entity)))
         (when (or used (string= "" new))
           (%report-member "a name of a section that is empty or that another one has" "an error" "it is not taken")
           (unless (%bricscad-p) (%refuse-value name value)))
         (and (not used) (%put-group data 1 new))))

(defun %section-note-key (entity what) (format nil "SECTION:~A:~A" (entity-handle-id entity) what))

(defun %section-has-corners-p (data) (member (%group data 90) '(2 4)))

(defun %put-section-state (data state)
  "DATA of a section in STATE; a boundary and a volume have corners behind the line. Those of a plane that was one before stay on
AutoCAD."
  (let ((back (and (or (not (%bricscad-p)) (%section-has-corners-p data)) (%section-points data 12))) (data (%put-group data 90 state)))
    (if (or (eql 1 state) back)
        data
        (%put-section-points data (%section-points data 11) (%section-corners data)))))

(define-entity-property "State" (:sectionobject)
  :get (%group data 90 1) :put (progn (%note-slice host entity nil) (%put-section-state data (%integer-value value name))))

(macrolet ((height (name code)
             `(define-entity-property ,name (:sectionobject)
                :get (%num (%group data ,code 5.0d0))
                :put (let ((height (%real-value value name)))
                       (if (minusp height)
                           (progn (%report-member "a negative height of a section" "an error" "nothing is done")
                                  (if (%bricscad-p) nil (%refuse-value name value)))
                           (%put-group data ,code height))))))
  (height "TopHeight" 40)
  (height "BottomHeight" 41))

(defun %shifted-section (data shift)
  (%map-groups (lambda (code value) (case code ((11 12) (%v+ (%3d value) shift)))) data))

(define-entity-property "Elevation" (:sectionobject)
  :get (third (first (%section-points data 11)))
  :put (%shifted-section data (list 0.0d0 0.0d0 (- (%real-value value name) (third (first (%section-points data 11)))))))

(define-entity-property "IndicatorTransparency" (:sectionobject)
  :get (%group data 70 70)
  :put (let ((number (%integer-value value name)))
         (unless (<= 0 number 100)
           (%report-member "a transparency that is not from 0 to 100" "an error" "it is taken")
           (unless (%bricscad-p) (%refuse-value name value)))
         (%put-group data 70 number)))

(define-entity-property "IndicatorFillColor" (:sectionobject)
  :get (%color-object host (or (%group (%own-section-groups data) 62)
                               (gethash (%section-note-key entity "COLOR") (cador-live-collection-ids host)) 9))
  :put (let ((index (%color-argument host value name)))
         (if (%bricscad-p)
             (progn (setf (gethash (%section-note-key entity "COLOR") (cador-live-collection-ids host)) index) nil)
             (%put-indicator-colour data index))))

(define-entity-property "Color" (:sectionobject)
  :get (%group (ldiff data (%own-section-groups data)) 62 256)
  :put (let ((own (%own-section-groups data)))
         ;; BricsCAD writes the indicator's colour, 9, with it
         (when (and (%bricscad-p) (not (assoc 62 own))) (setf own (%own-section-groups (%put-indicator-colour data 9))))
         (append (%put-group (ldiff data own) 62 (%integer-value value name 0 256)) own)))

(defun %live-section-groups (host section live)
  "The groups of SECTION with its live section on when LIVE. One at a time is: that of the others goes off."
  (when live
    (dolist (other (%all-sections host))
      (when (and (not (eq other section)) (logtest 1 (%entity-group-value other 91)))
        (%change-entity other (%put-group (entity-handle-data other) 91 (logandc2 (%entity-group-value other 91) 1))))))
  (let ((data (entity-handle-data section)))
    (%put-group data 91 (if live (logior (%group data 91 0) 1) (logandc2 (%group data 91 0) 1)))))

(define-entity-property "LiveSectionEnabled" (:sectionobject)
  :get (%vlax-boolean (logtest 1 (%group data 91 0)))
  :put (%live-section-groups host entity (%com-true-p value)))

(define-entity-property "Normal" (:sectionobject)
  :get (multiple-value-bind (up along) (%section-frame data) (%wrap-com-point (%vunit (%cross-product up along)))))

(define-entity-property "ViewingDirection" (:sectionobject)
  :get (%wrap-com-point (nth-value 2 (%section-frame data)))
  :put (let* ((way (%point-value value name)) (length (%vlen way)) (same (%dot-product way (nth-value 2 (%section-frame data)))))
         (when (< (abs same) (* (- 1 1d-9) length))
           (%report-member "a direction of view that is not square to the section" "an error" "the side nearest to it is taken")
           (unless (%bricscad-p) (%refuse-value name value)))
         (if (< same -1d-9) (%put-group data 91 (logxor (%group data 91 0) 4)) data)))

(define-entity-property "VerticalDirection" (:sectionobject)
  :get (%wrap-com-point (%3d (%group data 10)))
  :put (let* ((up (%point-value value name)) (along (nth-value 1 (%section-frame data))) (length (%vlen up))
              (part (if (< length 1d-12) 1 (abs (/ (%dot-product up along) length)))))
         (when (> part 1d-9)
           (%report-member "a vertical direction that is not square to the section" "an error" "it is taken, but not one along the line")
           (unless (%bricscad-p) (%refuse-value name value)))
         (if (> part (- 1 1d-9)) nil (%put-group data 10 (%vunit up)))))

;;; --- State2: a slice is a boundary that AutoCAD knows as one ---------------------------------------------------------------

(defun %only-for-autocad (name)
  (%report-member (format nil "~A of a section" name) "it is there" "an error: there is none")
  (when (%bricscad-p) (%automation-error "Automation Error. ~A: unknown name" name)))

(defun %section-depth (data)
  "How far the corners of a section are behind its first point."
  (let ((back (%section-points data 12)))
    (if back
        (%dot-product (nth-value 2 (%section-frame data)) (%v- (first (last back)) (first (%section-points data 11))))
        0.0d0)))

(defun %section-slice-p (host entity)
  (and (eql 2 (%entity-group-value entity 90)) (gethash (%section-note-key entity "SLICE") (cador-live-collection-ids host)) t))

(defun %note-slice (host entity slice)
  (if slice
      (setf (gethash (%section-note-key entity "SLICE") (cador-live-collection-ids host)) t)
      (remhash (%section-note-key entity "SLICE") (cador-live-collection-ids host))))

(define-entity-property "State2" (:sectionobject)
  :get (progn (%only-for-autocad name)
              (if (%section-slice-p host entity) 2 (case (%group data 90) (2 4) (4 8) (t (%group data 90)))))
  :put (let* ((state (progn (%only-for-autocad name) (%integer-value value name))) (new (cdr (assoc state '((1 . 1) (2 . 2) (4 . 2) (8 . 4)))))
              (was-slice (%section-slice-p host entity)))
         (when new
           (%note-slice host entity (eql 2 state))
           (cond ((eql 2 state)
                  (%put-section-points (%put-group data 90 2) (%section-points data 11) (%section-corners data (* 0.04d0 (%section-extent data)))))
                 (was-slice (%put-section-points (%put-group data 90 new) (%section-points data 11) (%section-corners data)))
                 (t (%put-section-state data new))))))

(define-entity-property "SliceDepth" (:sectionobject)
  :get (progn (%only-for-autocad name) (if (%section-slice-p host entity) (%section-depth data) 0.0d0))
  :put (let ((depth (progn (%only-for-autocad name) (%real-value value name))))
         (unless (%section-slice-p host entity) (%refuse-value name value))
         (and (plusp depth) (%put-section-points data (%section-points data 11) (%section-corners data depth)))))

(define-entity-property "SectionPlaneOffset" (:sectionobject)
  :get (progn (%only-for-autocad name) (- (%dot-product (nth-value 2 (%section-frame data)) (first (%section-points data 11)))))
  :put (let ((view (progn (%only-for-autocad name) (nth-value 2 (%section-frame data)))))
         (%shifted-section data (%v* (- (+ (%real-value value name) (%dot-product view (first (%section-points data 11))))) view))))

(setf *autocad-only-properties* (append '("State2" "SliceDepth" "SectionPlaneOffset") *autocad-only-properties*))

;;; --- Its points -----------------------------------------------------------------------------------------------------------

(defun %section-vertices (host entity &aux (data (entity-handle-data entity)))
  "The points of the line, and in a boundary or a volume the corners behind it; not in a slice, and on BricsCAD in any state."
  (append (%section-points data 11)
          (when (or (%bricscad-p) (and (%section-has-corners-p data) (not (%section-slice-p host entity)))) (%section-points data 12))))

(define-entity-property "NumVertices" (:sectionobject) :get (length (%section-vertices host entity)))

(define-entity-property "Vertices" (:sectionobject)
  :get (%wrap-com-point (apply #'append (%section-vertices host entity)))
  :put (let* ((points (mapcar #'%3d (%point-values value name 3))) (count (length points)))
         (if (%section-has-corners-p data)
             (cond ((>= count 4) (%put-section-points data (butlast points 2) (last points 2)))
                   (t (%report-member "less than four vertices of a boundary" "an error" "nothing is done")
                      (unless (%bricscad-p) (%refuse-value name value))
                      nil))
             (progn (when (< count 2) (%refuse-value name value))
                    (%put-section-points data points (%section-points data 12))))))

(defun %turned-tail (points old new)
  "POINTS, what follows a vertex that moved, on AutoCAD: they turn with the part before it, from OLD (FROM TO) to NEW, about the
axis square to both."
  (destructuring-bind ((from to) (new-from new-to)) (list old new)
    (let* ((a (%vunit (%v- to from))) (b (%vunit (%v- new-to new-from))) (axis (%cross-product a b)) (sine (%vlen axis))
           (cosine (%dot-product a b)))
      (if (< sine 1d-12)
          (mapcar (lambda (point) (%v+ new-to (%v- point to))) points)
          (let ((motion (%rotation to (%vunit axis) (atan sine cosine))))
            (mapcar (lambda (point) (%v+ (%move-point motion point) (%v- new-to to))) points))))))

(defun %put-section-coordinate (entity index point)
  (let* ((data (entity-handle-data entity)) (points (%section-points data 11)) (back (%section-points data 12))
         (index (%index-argument index (length points) "Coordinate")) (point (%point-value point "Coordinate"))
         (shift (%v- point (nth index points))))
    (%change-entity
     entity
     (if (zerop index)
         (%shifted-section data shift)
         (let ((before (subseq points 0 index)) (after (nthcdr (1+ index) points)))
           (when after (%report-member "Coordinate of a vertex in the middle of a section" "what follows is turned too" "it is moved"))
           (%put-section-points data
                                (append before (list point)
                                        (if (%bricscad-p)
                                            (mapcar (lambda (one) (%v+ one shift)) after)
                                            (%turned-tail after (list (first (last before)) (nth index points))
                                                          (list (first (last before)) point))))
                                back))))))

(defun %section-coordinate (host entity index &optional (new nil new-p))
  "Coordinate(Index); what follows it goes with NEW, and on AutoCAD turns."
  (if new-p
      (progn (%put-section-coordinate entity index new) new)
      (let ((vertices (%section-vertices host entity)))
        (%wrap-com-point (nth (%index-argument index (length vertices) "Coordinate") vertices)))))

(defun %section-add-vertex (host entity index point)
  "AddVertex(Index, Point): with an index past the end, it is the last one on AutoCAD."
  (declare (ignore host))
  (let* ((data (entity-handle-data entity)) (points (%section-points data 11)) (index (%com-integer-argument index "AddVertex")))
    (when (minusp index) (%index-error "AddVertex" index))
    (when (> index (length points)) (%report-member "AddVertex past the end of a section" "a vertex at the end" "nothing is done"))
    (unless (and (%bricscad-p) (> index (length points)))
      (%change-entity entity (%put-section-points data (%insert-at points (min index (length points)) (%point-argument point "AddVertex"))
                                                  (%section-points data 12))))))

(defun %section-place (data point)
  "The number of the part of the line of a section on which POINT is, or NIL."
  (loop for (from to) on (%section-points data 11) for number from 0
        while to
        when (let* ((way (%v- to from)) (length (%vlen way)))
               (and (plusp length)
                    (let ((part (/ (%dot-product way (%v- point from)) (* length length))))
                      (and (<= -1d-9 part (+ 1 1d-9)) (< (%vlen (%v- point (%v+ from (%v* part way)))) 1d-6)))))
          return number))

(defun %jog-section (entity point place)
  "The line of the section ENTITY goes on a quarter of its extent behind, from POINT on, that is on its part PLACE."
  (let* ((data (entity-handle-data entity)) (points (%section-points data 11)))
    (flet ((behind (point) (%v+ point (%v* (/ (%section-extent data) 4) (nth-value 2 (%section-frame data))))))
      (%change-entity entity (%put-section-points data
                                                  (append (subseq points 0 (1+ place)) (list point (behind point))
                                                          (mapcar #'behind (nthcdr (1+ place) points)))
                                                  (%section-points data 12))))))

(defun %section-create-jog (host entity point)
  "CreateJog(JogPoint)."
  (declare (ignore host))
  (let* ((point (%point-argument point "CreateJog")) (place (%section-place (entity-handle-data entity) point)))
    (cond (place (%jog-section entity point place))
          (t (%report-member "CreateJog at a point that is not on the section" "an error" "nothing is done")
             (unless (%bricscad-p) (%invalid-argument "CreateJog" "point"))))))

(defun %section-hit-test (host entity point)
  "HitTest(Point, Hit, SegmentIndex, PtOnSegment, SubItem)."
  (declare (ignore host))
  (%report-member "HitTest of a section" "it is there" "an error")
  (let* ((point (%point-argument point "HitTest")) (place (%section-place (entity-handle-data entity) point)))
    (when (%bricscad-p) (%automation-error "Automation Error DISP_E_TYPEMISMATCH; [IAcadSection] [HITTEST]"))
    (if place
        (list (%vlax-boolean t) place (%wrap-com-point point) 1)
        (list (%vlax-boolean nil) -1 (%wrap-com-point (list 0.0d0 0.0d0 0.0d0)) 0))))

(setf *entity-part-methods*
      (append '(("AddVertex" 2 %section-add-vertex :sectionobject) ("Coordinate" nil %section-coordinate :sectionobject)
                ("CreateJog" 1 %section-create-jog :sectionobject)
                ("HitTest" 1 %section-hit-test :sectionobject))
              *entity-part-methods*))

;;; --- The manager ----------------------------------------------------------------------------------------------------------

(defun %section-manager (host)
  "Document.SectionManager, once the drawing had a section."
  (let ((handle (%named-object-handle host "ACAD_SECTION_MANAGER")))
    (cond ((and handle (%live-handle-p host handle))
           (com-object->vla (%live-com-object host "SECTIONMANAGER"
                                              (lambda () (make-cador-com-object :progid "AutoCAD.SectionManager" :collection-p t
                                                                                :collection-kind :sections)))))
          ((%bricscad-p) nil)
          (t (%automation-error "Automation Error. The drawing has no section manager")))))

(define-table-property "ObjectName" "AutoCAD.SectionManager" :get (%al-string "AcDbSectionManager"))

(defun %section-vlas (host) (mapcar (lambda (entity) (%entity-vla host entity)) (%all-sections host)))

(defun %sections-item (host object args)
  "Item(Index): AutoCAD takes a number or a name, BricsCAD the exact name alone."
  (declare (ignore object))
  (let* ((key (%com-key (first args))) (sections (%all-sections host)))
    (when (integerp key) (%report-member "Item of a SectionManager with a number" "the section" "an error"))
    (cond ((%bricscad-p)
           (if (integerp key)
               (%automation-error "Automation Error 8020001c; [IAcadSectionManager] Error accessing [ITEM] method. Invalid index")
               (let ((section (find key sections :key #'%section-name :test #'string=))) (and section (%entity-vla host section)))))
          ((integerp key)
           (if (< -1 key (length sections)) (%entity-vla host (nth key sections)) (%automation-error "Automation Error. Invalid index: ~D" key)))
          (t (let ((section (%section-named host key)))
               (if section (%entity-vla host section) (%missing-key-error "section" key)))))))

(defun %live-section (host object args)
  "GetLiveSection()."
  (declare (ignore object args))
  (let ((section (find-if (lambda (entity) (logtest 1 (%entity-group-value entity 91))) (%all-sections host))))
    (cond (section (%entity-vla host section))
          (t (%report-member "GetLiveSection of a drawing without one" "an error" "nil")
             (unless (%bricscad-p) (%automation-error "Automation Error. The drawing has no live section"))))))

(push (list :sections
            (cons "Item" '%sections-item)
            (cons "GetLiveSection" '%live-section)
            (cons "GetUniqueSectionName"
                  (lambda (host object args)
                    (declare (ignore object))
                    (%al-string (%unique-section-name host (%string-argument (first args)))))))
      *collection-methods*)
