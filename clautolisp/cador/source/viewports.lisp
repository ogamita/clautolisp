;;;; cador/source/viewports.lisp
;;;;
;;;; Viewports: VPORTS, CVPORT and the -VPORTS command, as measured by
;;;; probes/sources/probe-viewports.lsp -- suite vports (MR !417; AutoCAD 2022
;;;; job 16937174509, BricsCAD V25 Windows job 16937174513, BricsCAD V26
;;;; macOS job 16937174510) and suite vports-options (MR !418; jobs
;;;; 16941077236, 16941077240, 16941077237):
;;;;
;;;;   - a drawing starts with ONE tiled viewport, number 2 (CVPORT 2):
;;;;     (vports) => ((2 (0.0 0.0) (1.0 1.0))) on both products -- not the
;;;;     ((1 ...)) of the documentation's example;
;;;;   - (vports) lists the current viewport first, then the others by number;
;;;;   - -VPORTS 2 / 3 / 4 divide the CURRENT viewport into pieces (the
;;;;     tables below, per product and orientation): the current viewport
;;;;     takes the first piece, the others the smallest unused numbers (>= 2)
;;;;     in piece order. AutoCAD keeps the right / top / bottom-right piece
;;;;     for the current viewport, BricsCAD the left / bottom / bottom-left;
;;;;     the default orientation is Vertical for 2 and Right for 3 on both;
;;;;   - SIngle leaves one viewport over the whole screen: AutoCAD keeps the
;;;;     LOWEST-NUMBERED viewport OTHER than the current one (so a split then
;;;;     SIngle moves CVPORT), BricsCAD the lowest-numbered one;
;;;;   - Toggle maximises the current viewport, a second Toggle restores the
;;;;     layout; (setvar "CVPORT" n) makes tiled viewport n current;
;;;;   - Save NAME records the layout (a VPORT table record NAME); Restore NAME
;;;;     rebuilds it, the current viewport's number on the saved current piece
;;;;     and the smallest unused numbers on the rest; Delete NAME removes it;
;;;;   - TILEMODE 0: CVPORT 1, and (vports) is the sheet, viewport 1, then the
;;;;     layout's floating viewport 2 at (25.7 19.5) (231.3 175.5) on both;
;;;;     viewport 1's corners are the products' own display extents, kept as
;;;;     measured: AutoCAD (0.0 0.0) (15.8893 9.0), BricsCAD (-28.613 -13.59)
;;;;     (285.613 208.59). MVIEW-created floating viewports are numbered from
;;;;     3 (%layout-floating-viewports), each (id (cx-w/2 cy-h/2) (cx+w/2 cy+h/2))
;;;;     from its entity center (10) and size (40/41) -- common to both vendors
;;;;     (AutoCAD 2022 pfenny + BricsCAD V26 thalassa, 2026-12-23). The (vports)
;;;;     ORDER diverges: after the sheet (1), BricsCAD lists the floating
;;;;     viewports ASCENDING ((1)(2)(3)), AutoCAD newest-first / DESCENDING
;;;;     ((1)(3)(2)). AutoCAD 2022 is normative, so clautolisp / strict descend.
;;;;     The viewport entity's 68 / 90 groups diverge too (command-layout.lisp).
;;;; Join was not measured (it picks viewports) and changes nothing.

(in-package #:clautolisp.cador)

(defun %viewport-product ()
  "The product whose measured viewport behaviour applies: :BRICSCAD under a
BricsCAD dialect, :AUTOCAD otherwise (strict / clautolisp follow AutoCAD)."
  (let ((dialect (ignore-errors (clautolisp.autolisp-runtime:current-evaluation-dialect))))
    (if (and dialect (eq :bricscad (clautolisp.autolisp-reader:autolisp-dialect-product dialect)))
        :bricscad
        :autocad)))

(defun cador-model-viewports (host)
  "HOST's current document's tiled viewports, (ID LLX LLY URX URY), the
current one first."
  (or (%cador-model-viewports host)
      (setf (%cador-model-viewports host) (list (list 2 0d0 0d0 1d0 1d0)))))

(defun cador-tilemode (host)
  (let ((cell (ignore-errors (cador-sysvar host "TILEMODE"))))
    (if (and cell (eql 0 (sysvar-cell-value cell))) 0 1)))

(defun cador-current-viewport-id (host)
  "CVPORT: in a layout (TILEMODE 0), 1 when paper space is active (PSPACE) and the floating
viewport (2) when model space is active through it (MSPACE); on the Model tab, the current
tiled viewport."
  (if (zerop (cador-tilemode host))
      (if (cador-paper-space-active host) 1 2)
      (first (first (cador-model-viewports host)))))

(defun %paper-sheet-viewport ()
  (if (eq (%viewport-product) :bricscad)
      (list 1 (list -28.613d0 -13.59d0) (list 285.613d0 208.59d0))
      (list 1 (list 0d0 0d0) (list 15.8893d0 9d0))))

(defun %layout-floating-viewports (host)
  "The MVIEW-created AcDbViewport entities in HOST's current paper-space block, each as
(ID (LLX LLY) (URX URY)) with the corners derived from the entity's center (group 10) and
size (groups 40 / 41) -- the box is CENTER +/- half the width / height, exactly as (vports)
reports it (measured AutoCAD 2022 + BricsCAD V26, 2026-12-23). Unsorted; the caller orders.
Empty on the Model tab or when the layout holds no MVIEW viewport."
  (let ((block (ignore-errors (%current-paper-space-block host))))
    (when block
      (let ((vps '()))
        (dolist (handle (%block-entity-handles host block))
          (let ((entity (cador-find-entity-by-handle host handle)))
            ;; A viewport turned OFF (MVIEW OFF: group-90 bit #x20000 set, group 68 = 0)
            ;; drops out of (vports) -- measured identical on AutoCAD 2022 + BricsCAD V26,
            ;; 2026-12-23.
            (when (and entity (eq (entity-handle-kind entity) :viewport)
                       (not (logtest (or (%entity-group-value entity 90) 0) #x20000)))
              (let* ((center (%entity-group-value entity 10))
                     (cx (float (or (first center) 0) 1d0))
                     (cy (float (or (second center) 0) 1d0))
                     (w (float (or (%entity-group-value entity 40) 0) 1d0))
                     (h (float (or (%entity-group-value entity 41) 0) 1d0))
                     (id (or (%entity-group-value entity 69) 0)))
                (push (list id
                            (list (- cx (/ w 2d0)) (- cy (/ h 2d0)))
                            (list (+ cx (/ w 2d0)) (+ cy (/ h 2d0))))
                      vps)))))
        vps))))

(defmethod host-viewports ((host cador))
  (if (zerop (cador-tilemode host))
      ;; The paper sheet (viewport 1) always comes first. The floating viewports -- the
      ;; layout's auto viewport (2) plus any MVIEW-created ones (3 ...) -- follow, ordered
      ;; per the measured vendor: BricsCAD lists them ASCENDING by number ((1)(2)(3)...),
      ;; AutoCAD newest-first, i.e. DESCENDING ((1)(3)(2), (1)(7)(6)(5)(4)(3)(2)). AutoCAD
      ;; 2022 is the normative template, so clautolisp / strict follow it.
      (let* ((floating (cons (list 2 (list 25.7d0 19.5d0) (list 231.3d0 175.5d0))
                             (%layout-floating-viewports host)))
             (ordered (if (eq (%viewport-product) :bricscad)
                          (sort (copy-list floating) #'< :key #'first)
                          (sort (copy-list floating) #'> :key #'first))))
        (cons (%paper-sheet-viewport) ordered))
      (mapcar (lambda (v)
                (destructuring-bind (id llx lly urx ury) v
                  (list id (list llx lly) (list urx ury))))
              (cador-model-viewports host))))

(defparameter *viewport-pieces*
  ;; (PRODUCT OPTION . PIECES): each piece (FX0 FY0 FX1 FY1) is a fraction of
  ;; the current viewport; the first is the current viewport's.
  (let ((a 1/3) (b 2/3) (h 1/2))
    `((:autocad :2v (,h 0 1 1) (0 0 ,h 1))
      (:autocad :2h (0 ,h 1 1) (0 0 1 ,h))
      (:autocad :3v (,b 0 1 1) (0 0 ,a 1) (,a 0 ,b 1))
      (:autocad :3h (0 ,b 1 1) (0 0 1 ,a) (0 ,a 1 ,b))
      (:autocad :3a (0 ,h 1 1) (0 0 ,h ,h) (,h 0 1 ,h))
      (:autocad :3b (0 0 1 ,h) (,h ,h 1 1) (0 ,h ,h 1))
      (:autocad :3l (0 0 ,h 1) (,h ,h 1 1) (,h 0 1 ,h))
      (:autocad :3r (,h 0 1 1) (0 ,h ,h 1) (0 0 ,h ,h))
      (:autocad :4 (,h 0 1 ,h) (,h ,h 1 1) (0 ,h ,h 1) (0 0 ,h ,h))
      (:bricscad :2v (0 0 ,h 1) (,h 0 1 1))
      (:bricscad :2h (0 0 1 ,h) (0 ,h 1 1))
      (:bricscad :3v (0 0 ,a 1) (,a 0 ,b 1) (,b 0 1 1))
      (:bricscad :3h (0 0 1 ,a) (0 ,a 1 ,b) (0 ,b 1 1))
      (:bricscad :3a (0 ,h 1 1) (0 0 ,h ,h) (,h 0 1 ,h))
      (:bricscad :3b (0 0 1 ,h) (0 ,h ,h 1) (,h ,h 1 1))
      (:bricscad :3l (0 0 ,h 1) (,h 0 1 ,h) (,h ,h 1 1))
      (:bricscad :3r (,h 0 1 1) (0 0 ,h ,h) (0 ,h ,h 1))
      (:bricscad :4 (0 0 ,h ,h) (,h 0 1 ,h) (0 ,h ,h 1) (,h ,h 1 1)))))

(defun %sort-viewports (viewports)
  "VIEWPORTS with the first (the current one) kept first, the rest by number."
  (cons (first viewports) (sort (copy-list (rest viewports)) #'< :key #'first)))

(defun %unused-viewport-ids (count used)
  "COUNT smallest viewport numbers >= 2 not in USED."
  (loop for id from 2
        unless (member id used) collect id into ids
        until (= (length ids) count)
        finally (return ids)))

(defun %number-pieces (current-id rectangles others)
  "Viewports for RECTANGLES (LLX LLY URX URY): the first gets CURRENT-ID, the
rest the smallest numbers unused by CURRENT-ID and OTHERS (viewports)."
  (let ((ids (cons current-id
                   (%unused-viewport-ids (1- (length rectangles))
                                         (cons current-id (mapcar #'first others))))))
    (mapcar #'cons ids rectangles)))

(defun %vports-divide (host option)
  (let ((pieces (cddr (find-if (lambda (row) (and (eq (first row) (%viewport-product))
                                                  (eq (second row) option)))
                                *viewport-pieces*))))
    (when pieces
      (destructuring-bind ((id llx lly urx ury) &rest others) (cador-model-viewports host)
        (let* ((w (- urx llx)) (h (- ury lly))
               (rectangles (mapcar (lambda (piece)
                                     (destructuring-bind (fx0 fy0 fx1 fy1) piece
                                       (list (+ llx (* w (float fx0 1d0))) (+ lly (* h (float fy0 1d0)))
                                             (+ llx (* w (float fx1 1d0))) (+ lly (* h (float fy1 1d0))))))
                                   pieces)))
          (setf (%cador-viewport-toggle host) nil
                (%cador-model-viewports host)
                (%sort-viewports (append (%number-pieces id rectangles others) others))))))))

(defun %vports-single (host)
  (let* ((viewports (cador-model-viewports host))
         ;; AutoCAD: the lowest-numbered viewport other than the current one;
         ;; BricsCAD: the lowest-numbered one (probe-viewports).
         (id (if (and (eq (%viewport-product) :autocad) (rest viewports))
                 (reduce #'min (mapcar #'first (rest viewports)))
                 (reduce #'min (mapcar #'first viewports)))))
    (setf (%cador-viewport-toggle host) nil
          (%cador-model-viewports host) (list (list id 0d0 0d0 1d0 1d0)))))

(defun %vports-toggle (host)
  (let ((saved (%cador-viewport-toggle host)))
    (if saved
        (setf (%cador-model-viewports host) saved
              (%cador-viewport-toggle host) nil)
        (let ((viewports (cador-model-viewports host)))
          (when (rest viewports)
            (setf (%cador-viewport-toggle host) viewports
                  (%cador-model-viewports host)
                  (list (list (first (first viewports)) 0d0 0d0 1d0 1d0))))))))

(defun %vports-save (host name)
  (let ((viewports (cador-model-viewports host)))
    (setf (gethash name (%cador-viewport-configurations host)) (copy-tree viewports))
    (destructuring-bind (id llx lly urx ury) (first viewports)
      (declare (ignore id))
      (cador-add-table-record
       host (make-symbol-table-record
             :kind :vport :name name
             :data (list (cons 0 "VPORT") (cons 2 name) (cons 70 0)
                         (list 10 llx lly) (list 11 urx ury)))))))

(defun %vports-restore (host name)
  (let ((saved (gethash name (%cador-viewport-configurations host))))
    (when saved
      (let ((id (first (first (cador-model-viewports host)))))
        (setf (%cador-viewport-toggle host) nil
              (%cador-model-viewports host)
              (%sort-viewports (%number-pieces id (mapcar #'rest saved) '())))))))

(defun %vports-delete (host name)
  (remhash name (%cador-viewport-configurations host))
  (remhash name (cador-table host :vport)))

(defun cador-set-current-viewport (host id)
  "Make tiled viewport ID current, as (setvar \"CVPORT\" ID) does; T if it is
one of the current layout's."
  (let* ((viewports (cador-model-viewports host))
         (viewport (find id viewports :key #'first)))
    (when (and viewport (= 1 (cador-tilemode host)))
      (setf (%cador-model-viewports host)
            (%sort-viewports (cons viewport (remove viewport viewports))))
      t)))

(defun %vports-orientation-option (count token)
  "The piece-table key for COUNT viewports and orientation TOKEN (\"\" or
absent: the default -- Vertical for 2, Right for 3)."
  (let ((default (or (null token) (equal token ""))))
    (ecase count
      (2 (cond ((or default (%command-option-p token "V" "VERTICAL")) :2v)
               ((%command-option-p token "H" "HORIZONTAL") :2h)))
      (3 (cond ((or default (%command-option-p token "R" "RIGHT")) :3r)
               ((%command-option-p token "V" "VERTICAL") :3v)
               ((%command-option-p token "H" "HORIZONTAL") :3h)
               ((%command-option-p token "A" "ABOVE") :3a)
               ((%command-option-p token "B" "BELOW") :3b)
               ((%command-option-p token "L" "LEFT") :3l))))))

;;; -VPORTS in model space: 2 [orientation], 3 [orientation], 4, SIngle,
;;; Toggle, Save NAME, Restore NAME, Delete NAME (measured); Join is not.
(defun %cmd-vports (host tokens)
  (let ((option (pop tokens)))
    (flet ((count-option (n) (or (eql option n) (%command-option-p option (princ-to-string n)))))
      (when (= 1 (cador-tilemode host))
        (cond ((or (count-option 2) (count-option 3))
               (let ((orientation (%vports-orientation-option
                                   (if (count-option 2) 2 3) (first tokens))))
                 (when tokens (pop tokens))
                 (when orientation (%vports-divide host orientation))))
              ((count-option 4) (%vports-divide host :4))
              ((%command-option-p option "SI" "SINGLE") (%vports-single host))
              ((%command-option-p option "T" "TOGGLE") (%vports-toggle host))
              ((%command-option-p option "S" "SAVE")
               (let ((name (pop tokens))) (when (stringp name) (%vports-save host name))))
              ((%command-option-p option "R" "RESTORE")
               (let ((name (pop tokens))) (when (stringp name) (%vports-restore host name))))
              ((%command-option-p option "D" "DELETE")
               (let ((name (pop tokens))) (when (stringp name) (%vports-delete host name))))))))
  tokens)

;; VPORTS (no dash) is the dialog form in the vendors; clautolisp, being
;; headless / TUI, maps it onto the same command-line grammar as -VPORTS (the
;; convention used elsewhere, e.g. the get* family and DCL --dcl tui). The
;; paper-space floating-viewport form of VPORTS is deferred with MVIEW (see
;; deferred-cadgui-layouts-plotting.issue).
(define-cador-command "-VPORTS" '%cmd-vports)
(define-cador-command "VPORTS"  '%cmd-vports)

;;; --- The VPORT *Active record and the viewport sysvars ---------------
;;;
;;; vport-active-snapang-and-handle. Measured by the dxf-angles probe
;;; ((setvar "SNAPANG" (/ pi 9)), then entget of (tblobjname "VPORT"
;;; "*Active"), then SaveAs DXF): BricsCAD V25 / V26 show the new value in
;;; the record at once (50 0.349066, its DXF 50 20.0); AutoCAD 2022 keeps
;;; the record as it was (50 0) until it saves -- its DXF has 50 20.0 too.
;;; So a group of *Active shows its stored value, else the sysvar's; a
;;; setvar stores the NEW value under BricsCAD, the OLD one (the first time)
;;; under AutoCAD; a save stores every current value (CADOR-SYNC-ACTIVE-VPORT).

(defparameter *vport-sysvars*
  ;; sysvar -> the *Active group code that mirrors it
  '(("VIEWCTR" . 12) ("SNAPBASE" . 13) ("SNAPUNIT" . 14) ("GRIDUNIT" . 15)
    ("VIEWDIR" . 16) ("TARGET" . 17) ("VIEWSIZE" . 40) ("LENSLENGTH" . 42)
    ("FRONTZ" . 43) ("BACKZ" . 44) ("SNAPANG" . 50) ("VIEWTWIST" . 51)
    ("VIEWMODE" . 71) ("UCSICON" . 74) ("SNAPMODE" . 75) ("GRIDMODE" . 76)
    ("SNAPSTYL" . 77) ("SNAPISOPAIR" . 78)))

(defun %vport-group (code value)
  "The *Active group CODE for the sysvar VALUE: a 2D point for 12-15, a 3D
point for 16 / 17, else the value."
  (flet ((point (n)
           (let ((v (if (listp value) value (list value))))
             (loop for i below n
                   collect (coerce (or (nth i v) 0) 'double-float)))))
    (cond ((<= 12 code 15) (cons code (point 2)))
          ((<= 16 code 17) (cons code (point 3)))
          (t (cons code value)))))

(defun vport-sysvar-pair (host code name)
  "The *Active group CODE from the current value of the sysvar NAME, or NIL
when HOST has no such sysvar."
  (let ((cell (ignore-errors (cador-sysvar host name))))
    (and cell (%vport-group code (sysvar-cell-value cell)))))

(defun %active-vport-record (host)
  (ignore-errors (cador-find-table-record host :vport "*Active")))

(defun %store-vport-group (record pair)
  "Replace (or add) RECORD's group (CAR PAIR) with PAIR."
  (let* ((data (symbol-table-record-data record))
         (old (find (car pair) data :key (lambda (p) (and (consp p) (car p))))))
    (setf (symbol-table-record-data record)
          (if old
              (substitute pair old data :test #'eq)
              (append data (list pair))))))

(defun cador-vport-before-setvar (host name new-value)
  "Before the sysvar NAME takes NEW-VALUE: keep the *Active record as the
product does (see above)."
  (let ((code (cdr (assoc name *vport-sysvars* :test #'string-equal)))
        (record (%active-vport-record host)))
    (when (and code record)
      (if (eq :bricscad (%viewport-product))
          (%store-vport-group record (%vport-group code new-value))
          (unless (find code (symbol-table-record-data record)
                        :key (lambda (p) (and (consp p) (car p))))
            (let ((old (vport-sysvar-pair host code name)))
              (when old (%store-vport-group record old))))))))

(defun cador-sync-active-vport (host)
  "Store every viewport sysvar's current value in the *Active record, as
both products do when they save: the record's own groups become the
layout's, in the vendors' order (*RECORD-LAYOUTS*), then any others."
  (let ((record (%active-vport-record host)))
    (when record
      (loop for (name . code) in *vport-sysvars*
            for pair = (vport-sysvar-pair host code name)
            when pair do (%store-vport-group record pair))
      (let* ((data (symbol-table-record-data record))
             (body (%record-body data))
             (header (remove-if (lambda (p) (member p body :test #'eq)) data))
             (used '())
             (ordered
               (loop for (code . default) in (cdr (assoc :vport *record-layouts*))
                     for pair = (or (let ((p (find code body
                                                   :key (lambda (p) (and (consp p) (car p))))))
                                      (when p (push p used))
                                      p)
                                    (and default (%record-default host code default)))
                     when pair collect pair)))
        (setf (symbol-table-record-data record)
              (append header ordered
                      (remove-if (lambda (p) (member p used :test #'eq)) body)))))))
