(in-package #:clautolisp.cador)

;;;; LAYOUT / -LAYOUT -- the paper-space layout table commands.
;;;;
;;;; deferred-cadgui-layouts-plotting item 2, on the live layout table (model.lisp
;;;; %layout-records and the document-session LAYOUTS slot). LAYOUT manages the table and
;;;; the paper-space block records together, one option per invocation:
;;;;   ?                    list the layouts (via (layoutlist); no console surface here)
;;;;   New <name>           add a paper layout (a fresh *Paper_Space<n> block + a record)
;;;;   Set <name>           make a layout current (CTAB)
;;;;   Rename <old> <new>   rename a layout (not Model, not onto an existing name)
;;;;   Delete <name>        remove a layout (not Model) and its paper-space block
;;;;
;;;; A NEW layout gets a live ACAD_LAYOUT dictionary object too (the paper-layout template
;;;; from default-objects.lisp Layout2, with the layout's name, tab order and owning block
;;;; record), so its BLOCK_RECORD hard-pointer, DXF group 340, resolves on entget exactly as
;;;; Model / Layout1 do. Deferred (see the issue): Copy, Template / SAveas (file I/O).

(defun %layout-ensure-table (host)
  "Promote the (possibly default) layout records into the document-session slot so later
mutations persist. Returns the records now in the slot."
  (unless (cador-layouts host)
    (setf (cador-layouts host) (%default-layout-records)))
  (cador-layouts host))

(defun %layout-activate (host name)
  "Make layout NAME the current one and set the active space consistently: the Model tab
\(TILEMODE 1) for \"Model\", else a paper-space layout (TILEMODE 0, paper space active --
PSPACE). CTAB names the layout in both cases. Returns NAME."
  (cador-set-sysvar host "CTAB" name)
  (cond ((string-equal name "Model")
         (cador-set-sysvar host "TILEMODE" 1))
        (t
         (cador-set-sysvar host "TILEMODE" 0)
         (setf (cador-paper-space-active host) t)))
  name)

(defun %layout-create-paper-block (host block-name)
  "Create an empty paper-space BLOCK record named BLOCK-NAME (a LAYOUT's owner), unless it
already exists."
  (unless (cador-find-table-record host :block-record block-name)
    (let ((drawing (cador-active-drawing host))
          (header (list (cons 0 "BLOCK") (cons 2 block-name) (cons 70 0)
                        (cons 10 (list 0.0d0 0.0d0 0.0d0)))))
      (cador-add-table-record host (make-symbol-table-record
                                    :kind :block-record :name block-name :data header))
      (clautolisp.drawing:add-block drawing block-name header))))

(defun %new-paper-layout-body (name tab-order block-record-handle)
  "The entget body of a fresh paper-space LAYOUT object: the AcDbPlotSettings +
AcDbLayout groups of the default Layout2 template (default-objects.lisp), with NAME, TAB-ORDER
and the owning paper-space BLOCK_RECORD-HANDLE substituted."
  (list (cons 100 "AcDbPlotSettings")
        (cons 1 "") (cons 2 "None") (cons 4 "")
        (cons 40 0.0d0) (cons 41 0.0d0) (cons 42 0.0d0) (cons 43 0.0d0)
        (cons 44 0.0d0) (cons 45 0.0d0) (cons 46 0.0d0) (cons 47 0.0d0)
        (cons 48 0.0d0) (cons 49 0.0d0) (cons 140 0.0d0) (cons 141 0.0d0)
        (cons 142 1.0d0) (cons 143 1.0d0)
        (cons 70 688) (cons 72 0) (cons 73 0) (cons 74 5)
        (cons 7 "") (cons 75 16) (cons 147 1.0d0) (cons 76 0) (cons 77 2) (cons 78 300)
        (cons 148 0.0d0) (cons 149 0.0d0)
        (cons 100 "AcDbLayout")
        (cons 1 name) (cons 70 1) (cons 71 tab-order)
        (list 10 0.0d0 0.0d0 0.0d0) (list 11 12.0d0 9.0d0 0.0d0)
        (list 12 0.0d0 0.0d0 0.0d0) (list 14 0.0d0 0.0d0 0.0d0) (list 15 0.0d0 0.0d0 0.0d0)
        (cons 146 0.0d0)
        (list 13 0.0d0 0.0d0 0.0d0) (list 16 1.0d0 0.0d0 0.0d0) (list 17 0.0d0 1.0d0 0.0d0)
        (cons 76 0)
        (cons 330 block-record-handle)))

(defun %layout-install-layout-object (host name body)
  "Create a live LAYOUT object for layout NAME with the AcDbPlotSettings..AcDbLayout group
list BODY and file it in the ACAD_LAYOUT dictionary, so the owning BLOCK_RECORD's 340
resolves on entget. Mirrors the default-object population path (dictionary-api.lisp):
add-entity, file in the dictionary, then append the body. Returns the new object's handle,
or NIL when the ACAD_LAYOUT dictionary is absent."
  (let ((dict-handle (%named-object-handle host "ACAD_LAYOUT")))
    (when dict-handle
      (let* ((drawing (cador-active-drawing host))
             (object (clautolisp.drawing:add-entity drawing (list (cons 0 "LAYOUT"))))
             (handle (clautolisp.drawing:entity-handle-id object)))
        (clautolisp.drawing:dictionary-add-entry drawing dict-handle name handle)
        (setf (clautolisp.drawing:entity-handle-data object)
              (append (clautolisp.drawing:entity-handle-data object) body))
        handle))))

(defun %layout-create-layout-object (host name tab-order block-record-handle)
  "Create a live LAYOUT object for layout NAME from the default paper template. Returns the
new object's handle, or NIL when the ACAD_LAYOUT dictionary is absent."
  (%layout-install-layout-object
   host name (%new-paper-layout-body name tab-order block-record-handle)))

(defun %layout-new (host name)
  "Add a paper layout named NAME: allocate a fresh *Paper_Space<n> block, a live ACAD_LAYOUT
object, and append a layout record at the last tab order. Returns NAME, or NIL when NAME is
empty or already a layout."
  (when (and (stringp name) (plusp (length name))
             (not (%layout-record-for-name host name)))
    (%layout-ensure-table host)
    (let ((block (%next-paper-space-block-name host))
          (tab (%next-layout-tab-order host)))
      (%layout-create-paper-block host block)
      (let ((record (cador-find-table-record host :block-record block)))
        (%layout-create-layout-object host name tab (and record (symbol-table-record-id record))))
      (setf (cador-layouts host)
            (append (cador-layouts host)
                    (list (list :name name :tab-order tab :block block))))
      name)))

(defun %layout-rename-dict-object (host old new)
  "Re-key the ACAD_LAYOUT dictionary entry from OLD to NEW (same object) and update the LAYOUT
object's own AcDbLayout name (group 1 after the AcDbLayout subclass marker), so the owning
block record's 340 still resolves and the object reads back the new name."
  (let ((dict-handle (%named-object-handle host "ACAD_LAYOUT"))
        (obj-handle (%named-object-handle host "ACAD_LAYOUT" old))
        (drawing (cador-active-drawing host)))
    (when (and dict-handle obj-handle)
      (clautolisp.drawing:dictionary-remove-entry drawing dict-handle old)
      (clautolisp.drawing:dictionary-add-entry drawing dict-handle new obj-handle)
      (let ((object (clautolisp.drawing:find-entity drawing obj-handle)))
        (when object
          (let ((data (clautolisp.drawing:entity-handle-data object))
                (in-layout nil))
            (dolist (pair data)
              (cond ((and (eql (car pair) 100) (equal (cdr pair) "AcDbLayout"))
                     (setf in-layout t))
                    ((and in-layout (eql (car pair) 1))
                     (setf (cdr pair) new)
                     (return))))))))))

(defun %layout-rename (host old new)
  "Rename layout OLD to NEW. Refuses Model, an empty NEW, or a NEW that already names a
layout. Keeps CTAB and the ACAD_LAYOUT dictionary object in step. Returns NEW or NIL."
  (when (and (stringp new) (plusp (length new))
             (not (string-equal old "Model")))
    (%layout-ensure-table host)
    (let ((record (%layout-record-for-name host old)))
      (when (and record (not (%layout-record-for-name host new)))
        (%layout-rename-dict-object host old new)
        (setf (getf record :name) new)
        (when (string-equal (%layout-ctab host) old) (cador-set-sysvar host "CTAB" new))
        new))))

(defun %layout-delete (host name)
  "Delete layout NAME and its paper-space block. Refuses Model and the unknown. If the
current layout was deleted, CTAB falls back to Model. Returns NAME or NIL."
  (when (and (stringp name) (not (string-equal name "Model")))
    (%layout-ensure-table host)
    (let ((record (%layout-record-for-name host name)))
      (when record
        (let ((block (getf record :block))
              (dict-handle (%named-object-handle host "ACAD_LAYOUT")))
          (setf (cador-layouts host) (remove record (cador-layouts host)))
          (when dict-handle
            (clautolisp.drawing:dictionary-remove-entry
             (cador-active-drawing host) dict-handle name))
          (when (and (stringp block) (not (string-equal block "*Model_Space")))
            (cador-remove-table-record host :block-record block)
            (remhash block (clautolisp.drawing:drawing-blocks (cador-active-drawing host))))
          (when (string-equal (%layout-ctab host) name) (%layout-activate host "Model"))
          name)))))

(defun %layout-set (host name)
  "Make layout NAME current and active (CTAB + TILEMODE). Returns NAME, or NIL when NAME is
not a layout."
  (let ((record (%layout-record-for-name host name)))
    (when record
      (%layout-activate host (getf record :name))
      name)))

(defun %layout-settings-body (src-data new tab-order block-record-handle)
  "The AcDbPlotSettings..AcDbLayout body of a source LAYOUT object's data SRC-DATA -- the
slice from the first (100 . \"AcDbPlotSettings\") onward, which excludes the structural
handle / owner groups -- copied with the AcDbLayout name (group 1 after the AcDbLayout
marker) set to NEW, the tab order (group 71) to TAB-ORDER, and the owning paper-space
block reference (the trailing group 330) to BLOCK-RECORD-HANDLE. NIL when SRC-DATA carries
no plot-settings section."
  (let ((start (position-if (lambda (p) (and (consp p) (eql (car p) 100)
                                             (equal (cdr p) "AcDbPlotSettings")))
                            src-data)))
    (when start
      (let ((body (copy-tree (subseq src-data start)))
            (in-layout nil))
        (dolist (pair body)
          (when (consp pair)
            (cond ((and (eql (car pair) 100) (equal (cdr pair) "AcDbLayout"))
                   (setf in-layout t))
                  ((and in-layout (eql (car pair) 1)) (setf (cdr pair) new))
                  ((and in-layout (eql (car pair) 71)) (setf (cdr pair) tab-order)))))
        ;; the trailing 330 in the AcDbLayout section is the owning block_record
        (let ((owner (find 330 (reverse body)
                           :key (lambda (p) (and (consp p) (car p))))))
          (when owner (setf (cdr owner) block-record-handle)))
        body))))

(defun %layout-copy-block-entities (host src-block dest-block)
  "Copy every entity of paper-space block SRC-BLOCK into DEST-BLOCK (owner handle group 330
stripped, as the xref splice does). Returns the number copied."
  (if (and (stringp src-block) (stringp dest-block))
      (let ((drawing (cador-active-drawing host)) (n 0))
        (dolist (e (clautolisp.drawing:block-entities drawing src-block) n)
          (clautolisp.drawing:add-entity
           drawing (remove 330 (clautolisp.drawing:entity-handle-data e) :key #'car)
           :block dest-block)
          (incf n)))
      0))

(defun %layout-copy (host source new)
  "Copy paper layout SOURCE to a new layout NEW: allocate a fresh paper-space block, a live
ACAD_LAYOUT object carrying SOURCE's plot / page settings (name / tab / owning block
substituted, falling back to the default template when SOURCE's object is absent), a layout
record at the last tab order, and a copy of SOURCE's paper-space geometry. Refuses Model,
an empty NEW, an unknown SOURCE, or a NEW that already names a layout. Returns NEW or NIL."
  (when (and (stringp new) (plusp (length new))
             (not (%layout-record-for-name host new)))
    (let ((src (%layout-record-for-name host source)))
      (when (and src (not (string-equal source "Model")))
        (%layout-ensure-table host)
        (let ((block (%next-paper-space-block-name host))
              (tab (%next-layout-tab-order host))
              (src-block (getf src :block))
              (src-handle (%named-object-handle host "ACAD_LAYOUT" source)))
          (%layout-create-paper-block host block)
          (let* ((record (cador-find-table-record host :block-record block))
                 (block-handle (and record (symbol-table-record-id record)))
                 (drawing (cador-active-drawing host))
                 (src-obj (and src-handle (clautolisp.drawing:find-entity drawing src-handle)))
                 (settings (and src-obj
                                (%layout-settings-body
                                 (clautolisp.drawing:entity-handle-data src-obj)
                                 new tab block-handle))))
            (if settings
                (%layout-install-layout-object host new settings)
                (%layout-create-layout-object host new tab block-handle)))
          (%layout-copy-block-entities host src-block block)
          (setf (cador-layouts host)
                (append (cador-layouts host)
                        (list (list :name new :tab-order tab :block block))))
          new)))))

(defun %cmd-layout (host tokens)
  "LAYOUT / -LAYOUT: manage the drawing's paper-space layouts (the layout table). One option
per invocation: ? / List, New, Set, Rename, Delete, Copy (duplicate a layout's settings and
paper-space geometry under a new name); Template / SAveas are accepted but deferred (drawing-
template file I/O; their tokens are consumed). Returns the unconsumed tokens."
  (let ((token (first tokens)))
    (cond
      ((null tokens))
      ((%command-option-p token "?" "l" "list")
       (pop tokens))
      ((%command-option-p token "n" "new")
       (pop tokens)
       (when (%plain-string-token (first tokens)) (%layout-new host (pop tokens))))
      ((%command-option-p token "s" "set")
       (pop tokens)
       (when (%plain-string-token (first tokens)) (%layout-set host (pop tokens))))
      ((%command-option-p token "r" "rename")
       (pop tokens)
       (let ((old (and (%plain-string-token (first tokens)) (pop tokens)))
             (new (and (%plain-string-token (first tokens)) (pop tokens))))
         (when (and old new) (%layout-rename host old new))))
      ((%command-option-p token "d" "delete")
       (pop tokens)
       (when (%plain-string-token (first tokens)) (%layout-delete host (pop tokens))))
      ((%command-option-p token "c" "copy")
       (pop tokens)
       (let ((source (and (%plain-string-token (first tokens)) (pop tokens)))
             (new (and (%plain-string-token (first tokens)) (pop tokens))))
         (when (and source new) (%layout-copy host source new))))
      ((%command-option-p token "t" "template" "sa" "saveas")
       (pop tokens)
       (when (%plain-string-token (first tokens)) (pop tokens))))
    tokens))

(define-cador-command '("LAYOUT" "-LAYOUT") '%cmd-layout)

;;;; MODEL / MSPACE / PSPACE -- the active-space commands.
;;;;
;;;; deferred-cadgui-layouts-plotting item 3. These choose where new entities land
;;;; (through %current-space-block, consulted by %host-add-entity) rather than merely
;;;; toggling a sysvar: PSPACE draws into the current layout's paper-space block, MSPACE
;;;; and the Model tab draw into model space. The floating-viewport entity MSPACE works
;;;; through (item 4) is still deferred; MSPACE here only marks model space active.

(defun %cmd-model (host tokens)
  "MODEL: switch from a layout to the Model tab (TILEMODE 1, CTAB Model). New entities then
land in model space."
  (%layout-activate host "Model")
  tokens)

(defun %cmd-mspace (host tokens)
  "MSPACE: in a paper-space layout, make model space the active space (draw into model space
through the layout's floating viewport). A no-op on the Model tab, as in the vendors."
  (when (zerop (cador-tilemode host))
    (setf (cador-paper-space-active host) nil))
  tokens)

(defun %cmd-pspace (host tokens)
  "PSPACE: in a paper-space layout, make paper space the active space (draw into the layout's
paper-space block). A no-op on the Model tab, as in the vendors."
  (when (zerop (cador-tilemode host))
    (setf (cador-paper-space-active host) t))
  tokens)

(define-cador-command '("MODEL") '%cmd-model)
(define-cador-command '("MSPACE" "MS") '%cmd-mspace)
(define-cador-command '("PSPACE" "PS") '%cmd-pspace)

;;;; MVIEW -- floating viewports (deferred-cadgui-layouts-plotting item 4).
;;;;
;;;; MVIEW with two corner points creates one rectangular AcDbViewport entity (group 69
;;;; viewport number) in the current layout's paper-space block. The entity round-trips
;;;; through entget / ssget like any other, and host-viewports (viewports.lisp) lists it in
;;;; (vports) alongside the sheet (1) and the layout's auto floating viewport (2), so the
;;;; paper-space enumeration and the real viewport entities agree. Measured on AutoCAD 2022
;;;; (pfenny accoreconsole) and BricsCAD V26 (thalassa), 2026-12-23. MVIEW 10,10 110,70 on a
;;;; fresh layout produces viewport 69=3 with 10=(60 40) (corner midpoint), 40=100 41=60
;;;; (width/height) on BOTH, and (vports) gains (3 (10 10) (110 70)) -- each entry
;;;; (id (cx-w/2 cy-h/2) (cx+w/2 cy+h/2)). The STATUS group (68) DIVERGES and AutoCAD 2022 (the
;;;; normative template) is adopted: 68 = the layout's active floating viewport, 2 (BricsCAD:
;;;; own id). The base flag (90) is COMMON = 819296 (grid off, both products); see
;;;; %mview-create-viewport. The (vports) ORDER also diverges and is handled in viewports.lisp.
;;;; The remaining MVIEW options (Fit, LAyer) remain deferred.
;;;;
;;;; MVIEW 2 / 3 / 4 tile a given region into that many viewports (%mview-create-tiled /
;;;; %mview-arrangement / %mview-piece), with the optional arrangement keyword for 2
;;;; (Horizontal/Vertical) and 3 (Horizontal/Vertical/Above/Below/Left/Right; default Right).
;;;; Measured on AutoCAD 2022 (pfenny) + BricsCAD V26 (thalassa), 2026-12-23: the piece
;;;; geometry is COMMON, but the numbering ORDER (which consecutive viewport gets which piece)
;;;; diverges for 3 Left/Above/Below and for 4 -- AutoCAD is normative, BricsCAD reproduced
;;;; under its dialect.

(defun %mview-create-viewport (host paper-block p1 p2 &optional boundary-handle)
  "Create one AcDbViewport entity spanning corner points P1 and P2 (paper-space XY) in
PAPER-BLOCK, numbered with the drawing's next floating-viewport id (group 69). Returns the
viewport's ename. When BOUNDARY-HANDLE is given (a hex handle string), the viewport is
NON-RECTANGULAR: the group-90 flag gains the non-rectangular-clip bit #x10000 (65536), a
group 340 hard-pointer to the clip-boundary entity is emitted, and -- measured on AutoCAD
2022 (pfenny, 2026-12-25) -- AutoCAD additionally CLEARS the UCS-icon bit #x20 for a
non-rectangular viewport while BricsCAD V26 (thalassa, same day) keeps it. #x10000 is the
standard DXF VIEWPORT non-rectangular-clipping flag; both vendors set it (BricsCAD rect
819296 -> 884832, delta #x10000; AutoCAD rect 819296 -> 884800, delta #x10000 with #x20
cleared). A fresh cador viewport reports the grid-off base 819296 (cador does not model
per-viewport grid / snap display state), so these flags are deterministic: rectangular 819296,
Object / Polygonal 884800 (AutoCAD) or 884832 (BricsCAD)."
  (let* ((x1 (float (first p1) 1.0d0)) (y1 (float (second p1) 1.0d0))
         (x2 (float (first p2) 1.0d0)) (y2 (float (second p2) 1.0d0))
         (cx (/ (+ x1 x2) 2.0d0)) (cy (/ (+ y1 y2) 2.0d0))
         (w (abs (- x2 x1))) (h (abs (- y2 y1)))
         ;; Numbering from 3 (sheet 1, auto floating 2 reserved) is COMMON to both
         ;; vendors -- measured AutoCAD 2022 (pfenny accoreconsole) + BricsCAD V26
         ;; (thalassa), 2026-12-23. The STATUS group (68) DIVERGES: AutoCAD keeps 68 = the
         ;; layout's active floating viewport (2); BricsCAD sets 68 = the viewport's own id.
         ;; AutoCAD 2022 is the normative template (clautolisp / strict follow it); the
         ;; BricsCAD dialect reproduces BricsCAD's value. (%viewport-product folds the dialect
         ;; to a vendor.) The base flag (90) is COMMON = 819296 (both products, grid off --
         ;; measured 2026-12-25): the earlier per-vendor split (AutoCAD 819808 / BricsCAD
         ;; 819296) was a GRIDMODE session artifact -- a probe (thalassa, 2026-12-25) showed
         ;; GRIDMODE toggles bit #x200 (819296 <-> 819808) and SNAPMODE bit #x100, so 819808
         ;; was simply 819296 measured with the grid on. cador does not model per-viewport
         ;; grid / snap display state, so a fresh viewport reports the grid-off 819296.
         (bricscad-p (eq (%viewport-product) :bricscad))
         (id (cador-next-floating-viewport-id host))
         (status (if bricscad-p id 2))
         (flags (let ((f (logior 819296 (if boundary-handle #x10000 0))))
                  ;; AutoCAD clears the UCS-icon bit #x20 for a non-rectangular viewport
                  ;; (measured 2026-12-25: 819296 -> 884800); BricsCAD keeps it (-> 884832).
                  (if (and boundary-handle (not bricscad-p)) (logandc2 f #x20) f))))
    (setf (cador-next-floating-viewport-id host) (1+ id))
    (nth-value 1
      (%host-add-entity
       host
       (append
        (list (cons 0 "VIEWPORT") (cons 8 (%current-layer-name host))
              (list 10 cx cy 0.0d0)
              (cons 40 w) (cons 41 h)
              (cons 68 status) (cons 69 id)
              (list 12 0.0d0 0.0d0)            ; view center (DCS)
              (list 13 0.0d0 0.0d0)            ; snap base
              (list 14 1.0d0 1.0d0)            ; snap spacing
              (list 15 1.0d0 1.0d0)            ; grid spacing
              (list 16 0.0d0 0.0d0 1.0d0)      ; view direction
              (list 17 0.0d0 0.0d0 0.0d0)      ; view target
              (cons 42 50.0d0)                 ; lens length
              (cons 43 0.0d0) (cons 44 0.0d0)  ; front / back clip
              (cons 45 h)                      ; view height
              (cons 50 0.0d0) (cons 51 0.0d0)  ; snap / twist angle
              (cons 72 100) (cons 90 flags)
              (cons 170 0))                    ; shade-plot = As-displayed (both vendors carry it)
        (when boundary-handle (list (cons 340 boundary-handle))))
       'command paper-block))))

(defun %mview-object-boundary-eligible-p (entity)
  "True when ENTITY may serve as a non-rectangular viewport clip boundary: a closed planar
object. The vendors accept circle / ellipse / closed polyline / region / spline; cador's
first increment covers the kinds whose extents %entity-bounding-box measures exactly --
CIRCLE, ELLIPSE and a closed LWPOLYLINE / POLYLINE (group-70 bit 1)."
  (and entity
       (case (entity-handle-kind entity)
         ((:circle :ellipse) t)
         ((:lwpolyline :polyline)
          (let ((flag (%entity-group-value entity 70)))
            (and (integerp flag) (logtest flag 1))))
         (t nil))))

(defun %mview-create-clipped-viewport (host paper-block boundary)
  "Create a non-rectangular floating viewport clipped to BOUNDARY (any entity): the viewport
spans BOUNDARY's bounding box (group 10 = box centre, 40 / 41 = box width / height) and
hard-points BOUNDARY through group 340 with the non-rectangular-clip flag set. Returns the
viewport's ename."
  (destructuring-bind ((minx miny &rest r1) (maxx maxy &rest r2))
      (%entity-bounding-box host boundary)
    (declare (ignore r1 r2))
    (%mview-create-viewport host paper-block
                            (list minx miny) (list maxx maxy)
                            (entity-handle-id boundary))))

(defun %mview-create-object-viewport (host paper-block boundary)
  "MVIEW Object: clip a floating viewport to the closed BOUNDARY entity (which is kept).
Returns the viewport's ename, or NIL when BOUNDARY is ineligible. Measured on BricsCAD V26
(thalassa) + AutoCAD 2022 (pfenny), 2026-12-25: MVIEW Object on a circle r3 at (14,8) gave a
viewport 10=(14,8) 40=41=6 (centre +/- radius) with the non-rectangular-clip bit set and 340
-> the kept circle (which also gains an ACAD_REACTORS back-pointer, deferred here)."
  (when (%mview-object-boundary-eligible-p boundary)
    (%mview-create-clipped-viewport host paper-block boundary)))

(defun %mview-create-polygonal-viewport (host paper-block points)
  "MVIEW Polygonal: build a closed LWPOLYLINE boundary through POINTS (>= 3 paper-space
vertices) in PAPER-BLOCK and clip a viewport to it. Returns the viewport's ename, or NIL for
fewer than three points. Measured on AutoCAD 2022 (pfenny, 2026-12-25): the boundary is a
closed LWPOLYLINE (group 70 bit 1) on the current layer carrying the picked vertices, and the
viewport's 340 hard-points it (same non-rectangular-clip flag as Object)."
  (when (>= (length points) 3)
    (let ((boundary (nth-value 0 (%host-add-entity
                                  host (%lwpolyline-data host points :closed t)
                                  'command paper-block))))
      (when boundary
        (%mview-create-clipped-viewport host paper-block boundary)))))

(defun %mview-restore-config (host paper-block name p1 p2)
  "MVIEW Restore <name>: recreate the saved viewport configuration NAME (from VPORTS Save) as
floating viewports in PAPER-BLOCK -- each saved tile's normalised [0,1] rectangle scaled into
the region between corner points P1 and P2. Returns the number of viewports created, or NIL
when no configuration NAME exists. The saved-config model (normalised tile rectangles) and the
floating-viewport primitive are both measured (viewports.lisp / %mview-create-viewport); the
normalised-rect-into-region mapping is the documented Restore geometry (an end-to-end vendor
confirmation of Restore is noted in deferred-cadgui-layouts-plotting item 4)."
  (let ((saved (gethash name (%cador-viewport-configurations host))))
    (when saved
      (let* ((x0 (min (float (first p1) 1.0d0) (float (first p2) 1.0d0)))
             (x1 (max (float (first p1) 1.0d0) (float (first p2) 1.0d0)))
             (y0 (min (float (second p1) 1.0d0) (float (second p2) 1.0d0)))
             (y1 (max (float (second p1) 1.0d0) (float (second p2) 1.0d0)))
             (w (- x1 x0)) (h (- y1 y0)) (n 0))
        (dolist (tile saved n)
          (destructuring-bind (id llx lly urx ury) tile
            (declare (ignore id))
            (%mview-create-viewport host paper-block
                                    (list (+ x0 (* llx w)) (+ y0 (* lly h)))
                                    (list (+ x0 (* urx w)) (+ y0 (* ury h))))
            (incf n)))))))

(defun %viewport-set-on (host entity on-p)
  "Turn AcDbViewport ENTITY on (ON-P true) or off. MVIEW ON / OFF toggles the group-90 OFF
bit (#x20000 = 131072) and the group-68 status: OFF sets the bit and 68 = 0 (and the
viewport drops out of (vports)); ON clears the bit and restores the active status -- 68 = 2
under AutoCAD, the viewport's own id under BricsCAD (%viewport-product). The OFF bit is
identical on AutoCAD 2022 and BricsCAD V26 (measured 2026-12-23)."
  (let ((flags (or (%entity-group-value entity 90) 0))
        (id (or (%entity-group-value entity 69) 0)))
    (if on-p
        (progn (%entity-set-group entity 90 (logandc2 flags #x20000))
               (%entity-set-group entity 68 (if (eq (%viewport-product) :bricscad) id 2)))
        (progn (%entity-set-group entity 90 (logior flags #x20000))
               (%entity-set-group entity 68 0)))))

(defun %viewport-set-lock (entity lock-p)
  "Set (LOCK-P true) or clear AcDbViewport ENTITY's display-lock: group-90 bit #x4000
(16384) -- identical on AutoCAD 2022 and BricsCAD V26 (measured 2026-12-23). Does not change
the (vports) listing."
  (let ((flags (or (%entity-group-value entity 90) 0)))
    (%entity-set-group entity 90 (if lock-p (logior flags #x4000) (logandc2 flags #x4000)))))

(defun %mview-shadeplot-mode (token)
  "Map a MVIEW Shadeplot mode TOKEN (As-displayed / Wireframe / Hidden / Rendered, any case,
with or without a leading _ or ._) to the ACSHADEPLOT* enum used by group 170 -- As-displayed
0, Wireframe 1, Hidden 2, Rendered 3 (the ActiveX acShadePlot* constants). Returns NIL for an
unrecognised token. Visual-styles / Rendering-presets (which carry extra group codes) are not
modelled."
  (cond ((%command-option-p token "a" "as" "asdisplayed" "as-displayed" "displayed") 0)
        ((%command-option-p token "w" "wireframe") 1)
        ((%command-option-p token "h" "hidden") 2)
        ((%command-option-p token "r" "rendered") 3)
        (t nil)))

(defun %viewport-set-shadeplot (entity mode)
  "Set AcDbViewport ENTITY's shade-plot mode: group 170 = the ACSHADEPLOT enum (As-displayed
0, Wireframe 1, Hidden 2, Rendered 3). Group 170 = ShadePlot mode is the standard AcDbViewport
DXF code: measured on AutoCAD 2022 (pfenny, 2026-12-25 -- MVIEW Shadeplot Hidden set 170 = 2)
and carried by BricsCAD V26 (thalassa, 2026-12-25 -- a fresh viewport reports (170 . 0),
As-displayed); the stored value is common to both vendors."
  (%entity-set-group entity 170 mode))

(defun %mview-piece (kw x0 y0 x1 y1)
  "Corners (LLX LLY URX URY) of piece KW within the region (X0 Y0)-(X1 Y1), X0<=X1, Y0<=Y1:
halves :LEFT :RIGHT :BOTTOM :TOP, quadrants :TL :TR :BL :BR, horizontal thirds :H1 (bottom)
:H2 (middle) :H3 (top) and vertical thirds :V1 (left) :V2 (middle) :V3 (right)."
  (let* ((mx (/ (+ x0 x1) 2.0d0)) (my (/ (+ y0 y1) 2.0d0))
         (w3 (/ (- x1 x0) 3.0d0)) (h3 (/ (- y1 y0) 3.0d0))
         (tx1 (+ x0 w3)) (tx2 (+ x0 w3 w3))
         (ty1 (+ y0 h3)) (ty2 (+ y0 h3 h3)))
    (ecase kw
      (:left   (list x0 y0 mx y1))
      (:right  (list mx y0 x1 y1))
      (:bottom (list x0 y0 x1 my))
      (:top    (list x0 my x1 y1))
      (:tl (list x0 my mx y1)) (:tr (list mx my x1 y1))
      (:bl (list x0 y0 mx my)) (:br (list mx y0 x1 my))
      (:h1 (list x0 y0 x1 ty1)) (:h2 (list x0 ty1 x1 ty2)) (:h3 (list x0 ty2 x1 y1))
      (:v1 (list x0 y0 tx1 y1)) (:v2 (list tx1 y0 tx2 y1)) (:v3 (list tx2 y0 x1 y1)))))

(defun %mview-parse-arrangement (token)
  "Map a MVIEW arrangement TOKEN (Horizontal/Vertical/Above/Below/Left/Right, any case, with
or without a leading _ or ._) to a keyword (:H :V :A :B :L :R), or NIL when TOKEN names no
arrangement."
  (when (stringp token)
    (let ((s (string-downcase (string-left-trim "._" token))))
      (cond ((zerop (length s)) nil)
            ((or (string= s "h") (eql 0 (search "hor" s))) :h)
            ((or (string= s "v") (eql 0 (search "ver" s))) :v)
            ((or (string= s "a") (eql 0 (search "ab" s))) :a)
            ((or (string= s "b") (eql 0 (search "be" s))) :b)
            ((or (string= s "l") (eql 0 (search "le" s))) :l)
            ((or (string= s "r") (eql 0 (search "ri" s))) :r)
            (t nil)))))

(defun %mview-arrangement (count arr product)
  "Ordered list of %mview-piece keywords for COUNT (2/3/4) viewports with arrangement ARR
(:H :V :A :B :L :R, or NIL = the vendor default: 2 -> Vertical, 3 -> Right) under PRODUCT
(:autocad or :bricscad). The pieces are COMMON to both vendors; the ORDER -- which consecutive
viewport number gets which piece -- diverges for 3 Left/Above/Below and for 4. Measured on
AutoCAD 2022 (pfenny) and BricsCAD V26 (thalassa), 2026-12-23. NIL when (COUNT, ARR) is not a
recognised tiling."
  (let ((bricscad (eq product :bricscad)))
    (case count
      (2 (case (or arr :v)
           (:v '(:left :right))
           (:h '(:bottom :top))
           (t nil)))
      (3 (case (or arr :r)
           (:r '(:tl :bl :right))
           (:l (if bricscad '(:left :tr :br) '(:tr :br :left)))
           (:a (if bricscad '(:top :bl :br) '(:bl :br :top)))
           (:b (if bricscad '(:tl :tr :bottom) '(:tr :tl :bottom)))
           (:h '(:h1 :h2 :h3))
           (:v '(:v1 :v2 :v3))
           (t nil)))
      (4 (if bricscad '(:tl :tr :bl :br) '(:tr :tl :bl :br)))
      (t nil))))

(defun %mview-create-tiled (host paper-block count arr p1 p2)
  "Tile the region between corner points P1 and P2 into COUNT (2/3/4) floating viewports with
arrangement ARR, creating each with %mview-create-viewport in the vendor's numbering order
(%mview-arrangement). Returns the list of viewport enames; NIL (nothing created) when
(COUNT, ARR) is not a recognised tiling."
  (let* ((x0 (min (float (first p1) 1.0d0) (float (first p2) 1.0d0)))
         (x1 (max (float (first p1) 1.0d0) (float (first p2) 1.0d0)))
         (y0 (min (float (second p1) 1.0d0) (float (second p2) 1.0d0)))
         (y1 (max (float (second p1) 1.0d0) (float (second p2) 1.0d0)))
         (product (if (eq (%viewport-product) :bricscad) :bricscad :autocad))
         (pieces (%mview-arrangement count arr product)))
    (mapcar (lambda (kw)
              (destructuring-bind (llx lly urx ury) (%mview-piece kw x0 y0 x1 y1)
                (%mview-create-viewport host paper-block (list llx lly) (list urx ury))))
            pieces)))

(defun %mview-fit (host paper-block layout-name)
  "MVIEW Fit: one floating viewport covering the current layout's PRINTABLE AREA -- the
paper size (AcDbPlotSettings groups 44 / 45) inset by the unprintable margins (40 left,
41 bottom, 42 right, 43 top), i.e. the paper-space rectangle (40 41)-(44-42 45-43), as
AutoCAD / BricsCAD's Fit does (both measured 2026-12-23: the Fit viewport is the printable
area). Returns the viewport's ename, or NIL when the layout has no usable plot settings
(paper width / height absent or zero -- item 6 PAGESETUP populates them)."
  (let ((ps (%layout-plot-settings host layout-name)))
    (when ps
      (flet ((g (code) (let ((c (assoc code ps :test #'eql))) (and c (%num (cdr c))))))
        (let ((ml (or (g 40) 0d0)) (mb (or (g 41) 0d0))
              (mr (or (g 42) 0d0)) (mt (or (g 43) 0d0))
              (pw (or (g 44) 0d0)) (ph (or (g 45) 0d0)))
          (when (and (> pw 1d-6) (> ph 1d-6))
            (%mview-create-viewport host paper-block
                                    (list ml mb) (list (- pw mr) (- ph mt)))))))))

(defun %cmd-mview (host tokens)
  "MVIEW: create and control floating viewport(s) in the current layout's paper space. Two
corner points make one rectangular viewport. A 2 / 3 / 4 option -- optionally followed, for 2
and 3, by an arrangement keyword (2: Horizontal/Vertical; 3: Horizontal/Vertical/Above/Below/
Left/Right) -- and then two corner points defining a region, tiles that region into that many
viewports (%mview-create-tiled). ON / OFF <selection> turn the selected viewports' model-space
display on / off (group-90 OFF bit + group 68; an off viewport drops out of (vports)); Lock
ON / OFF <selection> set / clear their display lock (group-90 lock bit). Object <closed
entity> converts a picked closed object (circle / ellipse / closed polyline) into a
non-rectangular viewport clipped to it; Polygonal <points...> [Close] builds a closed
LWPOLYLINE boundary through the picked points and clips a viewport to it; Shadeplot <mode>
<selection> sets the selected viewports' shade-plot mode (group 170 = the ACSHADEPLOT enum:
As-displayed / Wireframe / Hidden / Rendered); Restore <config-name> <corner1> <corner2>
recreates a saved VPORTS configuration as floating viewports scaled into the region. Fit
creates one viewport covering the current layout's printable area (the paper size inset by
the unprintable margins, from the layout's page setup -- %mview-fit).
Meaningful only in a layout (TILEMODE 0); a no-op on the Model tab. The remaining option
(LAyer, per-viewport layer overrides) is accepted but deferred (consumed). Returns the
unconsumed tokens."
  (when (zerop (cador-tilemode host))
    (let ((paper (%current-paper-space-block host))
          (count nil) (arr nil) (p1 nil) (p2 nil))
      (loop
        (let ((token (first tokens)))
          (cond
            ((null tokens) (return))
            ((equal token "") (pop tokens) (return))
            ((%command-token-point token)
             (let ((pt (%command-token-point token)))
               (pop tokens)
               (if p1 (progn (setf p2 pt) (return)) (setf p1 pt))))
            ((and (null count) (%command-option-p token "2" "3" "4"))
             (setf count (parse-integer (string-left-trim "._" token)))
             (pop tokens))
            ((and count (null arr) (null p1) (%mview-parse-arrangement token))
             (setf arr (%mview-parse-arrangement token))
             (pop tokens))
            ;; ON / OFF <selection>: toggle the selected viewports' display.
            ((and (null count) (%command-option-p token "on" "off"))
             (let ((on-p (%command-option-p token "on")))
               (pop tokens)
               (multiple-value-bind (ents rest) (%command-selection host tokens)
                 (setf tokens rest)
                 (dolist (e ents)
                   (when (eq (entity-handle-kind e) :viewport)
                     (%viewport-set-on host e on-p)))))
             (return))
            ;; Lock [ON/OFF] <selection>: set / clear the selected viewports' display lock
            ;; (default ON when no ON/OFF keyword follows).
            ((and (null count) (%command-option-p token "l" "lock"))
             (pop tokens)
             (let ((lock-p (cond ((and (stringp (first tokens))
                                       (%command-option-p (first tokens) "off"))
                                  (pop tokens) nil)
                                 ((and (stringp (first tokens))
                                       (%command-option-p (first tokens) "on"))
                                  (pop tokens) t)
                                 (t t))))
               (multiple-value-bind (ents rest) (%command-selection host tokens)
                 (setf tokens rest)
                 (dolist (e ents)
                   (when (eq (entity-handle-kind e) :viewport)
                     (%viewport-set-lock e lock-p)))))
             (return))
            ;; Object <closed entity>: convert the picked closed object into a
            ;; non-rectangular viewport clipped to it (first eligible entity wins).
            ((and (null count) (%command-option-p token "o" "object"))
             (pop tokens)
             (multiple-value-bind (ents rest) (%command-selection host tokens)
               (setf tokens rest)
               (when paper
                 (let ((bnd (find-if #'%mview-object-boundary-eligible-p ents)))
                   (when bnd (%mview-create-object-viewport host paper bnd)))))
             (return))
            ;; Polygonal <points...> [Close]: build a closed LWPOLYLINE boundary through the
            ;; picked points and clip a viewport to it.
            ((and (null count) (%command-option-p token "p" "polygonal"))
             (pop tokens)
             (multiple-value-bind (pts rest) (%take-points tokens)
               (setf tokens rest)
               (when (and (stringp (first tokens))
                          (or (equal (first tokens) "")
                              (%command-option-p (first tokens) "c" "close")))
                 (pop tokens))
               (when (and paper (>= (length pts) 3))
                 (%mview-create-polygonal-viewport host paper pts)))
             (return))
            ;; Shadeplot <mode> <selection>: set the selected floating viewports' shade-plot
            ;; mode -- group 170 = the ACSHADEPLOT enum (As-displayed / Wireframe / Hidden /
            ;; Rendered). Mode first, then the selection (AutoCAD order).
            ((and (null count) (%command-option-p token "s" "shadeplot"))
             (pop tokens)
             (let ((mode (and (stringp (first tokens))
                              (%mview-shadeplot-mode (first tokens)))))
               (when mode (pop tokens))
               (multiple-value-bind (ents rest) (%command-selection host tokens)
                 (setf tokens rest)
                 (when mode
                   (dolist (e ents)
                     (when (eq (entity-handle-kind e) :viewport)
                       (%viewport-set-shadeplot e mode))))))
             (return))
            ;; Restore <config-name> <corner1> <corner2>: recreate a saved VPORTS
            ;; configuration as floating viewports scaled into the region.
            ((and (null count) (%command-option-p token "r" "restore"))
             (pop tokens)
             (let* ((name (when (and (stringp (first tokens))
                                     (not (equal (first tokens) ""))
                                     (not (%command-token-point (first tokens))))
                            (pop tokens)))
                    (rp1 (when (and (stringp (first tokens))
                                    (%command-token-point (first tokens)))
                           (%command-token-point (pop tokens))))
                    (rp2 (when (and (stringp (first tokens))
                                    (%command-token-point (first tokens)))
                           (%command-token-point (pop tokens)))))
               (when (and paper name rp1 rp2)
                 (%mview-restore-config host paper name rp1 rp2)))
             (return))
            ;; Fit: one viewport covering the current layout's printable area.
            ((%command-option-p token "f" "fit")
             (pop tokens)
             (when paper (%mview-fit host paper (%layout-ctab host)))
             (return))
            ;; LAyer (per-viewport layer overrides) stays deferred (consumed).
            ((%command-option-p token "la" "layer")
             (pop tokens) (return))
            (t (return)))))
      (when (and paper p1 p2)
        (if count
            (%mview-create-tiled host paper count arr p1 p2)
            (%mview-create-viewport host paper p1 p2)))))
  tokens)

(define-cador-command '("MVIEW" "MV") '%cmd-mview)

;;;; PAGESETUP / -PAGESETUP -- a layout's page setup (AcDbPlotSettings), live model.
;;;;
;;;; deferred-cadgui-layouts-plotting item 6 (the plot pipeline), bounded headless
;;;; increment. A layout's live ACAD_LAYOUT object already carries the AcDbPlotSettings
;;;; group slice (%new-paper-layout-body); PAGESETUP reads and writes it in place, so a
;;;; layout's page setup is a live, round-tripping model (not static default data) that
;;;; entget and LAYOUT Copy observe. The vendor PAGESETUP opens the Page Setup Manager
;;;; dialog and -PAGESETUP walks a fixed prompt sequence; clautolisp is headless and
;;;; takes a keyword form -- the same convention as TABLE / QSELECT / TABLEDIT. PLOT /
;;;; EXPORTPDF / PREVIEW and a real vector backend stay deferred (they need an output
;;;; subsystem, not a cador increment).

(defun %layout-plot-settings-object (host name)
  "Layout NAME's live ACAD_LAYOUT object (an ENTITY-HANDLE), or NIL."
  (let ((h (%named-object-handle host "ACAD_LAYOUT" name)))
    (and h (clautolisp.drawing:find-entity (cador-active-drawing host) h))))

(defun %layout-plot-settings (host name)
  "The AcDbPlotSettings group codes of layout NAME's live ACAD_LAYOUT object: the slice from
the first (100 . \"AcDbPlotSettings\") up to the (100 . \"AcDbLayout\") marker, or NIL when
the object is absent."
  (let ((object (%layout-plot-settings-object host name)))
    (when object
      (let ((in nil) (out '()))
        (dolist (p (clautolisp.drawing:entity-handle-data object) (nreverse out))
          (cond ((not (consp p)))
                ((and (eql (car p) 100) (equal (cdr p) "AcDbPlotSettings")) (setf in t))
                ((and (eql (car p) 100) (equal (cdr p) "AcDbLayout")) (return (nreverse out)))
                (in (push p out))))))))

(defun %layout-set-plot-setting (host name code value)
  "Set AcDbPlotSettings group CODE to VALUE on layout NAME's live ACAD_LAYOUT object, within
the AcDbPlotSettings slice (before the AcDbLayout marker). Updates the pair in place, or
inserts it just before the AcDbLayout marker when absent. Returns VALUE, or NIL when the
object is absent."
  (let ((object (%layout-plot-settings-object host name)))
    (when object
      (let ((data (clautolisp.drawing:entity-handle-data object))
            (in nil))
        ;; update in place within the slice
        (dolist (p data)
          (cond ((not (consp p)))
                ((and (eql (car p) 100) (equal (cdr p) "AcDbPlotSettings")) (setf in t))
                ((and (eql (car p) 100) (equal (cdr p) "AcDbLayout")) (return))
                ((and in (eql (car p) code))
                 (setf (cdr p) value)
                 (return-from %layout-set-plot-setting value))))
        ;; absent in the slice: insert just before the AcDbLayout marker
        (setf (clautolisp.drawing:entity-handle-data object)
              (loop with done = nil
                    for p in data
                    when (and (not done) (consp p) (eql (car p) 100)
                              (equal (cdr p) "AcDbLayout"))
                      append (prog1 (list (cons code value) p) (setf done t))
                    else
                      collect p))
        value))))

(defun %pagesetup-units-code (token)
  "The PlotPaperUnits (group 72) code for a PAGESETUP units TOKEN: Inches 0, Millimeters 1,
Pixels 2, or a literal integer; NIL when unrecognised."
  (cond ((%command-option-p token "i" "inches") 0)
        ((%command-option-p token "m" "millimeters") 1)
        ((%command-option-p token "p" "pixels") 2)
        ((%command-token-number token) (truncate (%command-token-number token)))
        (t nil)))

(defun %pagesetup-rotation-code (token)
  "The PlotRotation (group 73) code for a PAGESETUP rotation TOKEN in degrees: 0/90/180/270
-> 0/1/2/3, or a literal 0..3; NIL when unrecognised."
  (let ((n (%command-token-number token)))
    (and n (let ((d (mod (truncate n) 360)))
             (case d (0 0) (90 1) (180 2) (270 3)
               (t (and (<= 0 (truncate n) 3) (truncate n))))))))

(defun %cmd-pagesetup (host tokens)
  "PAGESETUP / -PAGESETUP <layout> [field value ...]: edit a layout's page setup. <layout>
is a layout name, or \".\" / \"\" for the current layout (CTAB). Fields, each consuming its
value(s): Device <name> (group 2, plot device / config), Paper <name> (group 4, paper size),
Units Inches|Millimeters|Pixels (group 72), Rotation 0|90|180|270 (group 73), Scale <num>
<den> (groups 142/143, custom print scale), Name <setup-name> (group 1). The edits write the
live AcDbPlotSettings model of the layout's ACAD_LAYOUT object, so entget observes them.
Headless: the vendor dialog / fixed prompt sequence is replaced by this keyword form."
  (let ((first-tok (first tokens)))
    (when (stringp first-tok)
      (pop tokens)
      (let ((name (if (or (equal first-tok ".") (equal first-tok ""))
                      (%layout-ctab host)
                      first-tok)))
        (when (%layout-plot-settings host name)
          (loop for token = (first tokens)
                while (stringp token)
                do (cond
                     ((%command-option-p token "d" "device")
                      (pop tokens)
                      (%layout-set-plot-setting host name 2 (or (%plain-string-token (pop tokens)) "")))
                     ((%command-option-p token "p" "paper")
                      (pop tokens)
                      (%layout-set-plot-setting host name 4 (or (%plain-string-token (pop tokens)) "")))
                     ((%command-option-p token "u" "units")
                      (pop tokens)
                      (let ((c (%pagesetup-units-code (pop tokens))))
                        (when c (%layout-set-plot-setting host name 72 c))))
                     ((%command-option-p token "r" "rotation")
                      (pop tokens)
                      (let ((c (%pagesetup-rotation-code (pop tokens))))
                        (when c (%layout-set-plot-setting host name 73 c))))
                     ((%command-option-p token "s" "scale")
                      (pop tokens)
                      (let ((num (%command-token-number (pop tokens)))
                            (den (%command-token-number (pop tokens))))
                        (when (and num den (not (zerop den)))
                          (%layout-set-plot-setting host name 142 (coerce num 'double-float))
                          (%layout-set-plot-setting host name 143 (coerce den 'double-float)))))
                     ((%command-option-p token "n" "name")
                      (pop tokens)
                      (%layout-set-plot-setting host name 1 (or (%plain-string-token (pop tokens)) "")))
                     (t (return))))))))
  tokens)

(define-cador-command '("PAGESETUP" "-PAGESETUP") '%cmd-pagesetup)
