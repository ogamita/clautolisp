;;;; cador scene view -- the DRAWABLE view of the model, the render peer of the
;;;; selection view (selection-api.lisp). Walks the current (model) space and
;;;; tessellates each graphical entity to a world-space polyline, producing a
;;;; DISPLAY LIST a GUI canvas (the cadgui host) paints. Host-agnostic: it reads
;;;; the cador model only, no Qt, so it is unit-tested headless.
;;;;
;;;; cadgui-2-qt6-gui-host.issue slice B.

(in-package #:clautolisp.cador)

(defun %scene-df (x) (coerce (%ss-num x) 'double-float))

(defun %scene-flatten (points)
  "A list of (X Y) pairs -> a flat (X0 Y0 X1 Y1 ...) of double-floats."
  (loop for (x y) in points collect (%scene-df x) collect (%scene-df y)))

;;;; ---- slice 3g: resolved visual style (colour / lineweight / linetype) ----
;;;;
;;;; Each display primitive carries, appended after its coordinate list, three
;;;; resolved fields the GUI paints directly, so the shell needs no model
;;;; knowledge: RGB a (R G B) 0..255, LWEIGHT the effective lineweight in 1/100
;;;; mm (or -1 for the default width), DASHES a world-unit dash/gap length list
;;;; (or NIL for a solid line). BYLAYER colour / lineweight / linetype resolve
;;;; against the entity's layer record; LWEIGHT honours LWDISPLAY and DASHES
;;;; honour the per-entity (48) and global (LTSCALE) linetype scales, exactly as
;;;; the vendors render them.

(defun %scene-layer-of (entity)
  (let ((layer (%entity-group-value entity 8)))
    (if (stringp layer) layer "0")))

(defun %scene-truecolor-rgb (value)
  "Decode a DXF 420 true-colour integer VALUE to (R G B), or NIL when VALUE is
not an integer true colour."
  (when (integerp value)
    (list (ldb (byte 8 16) value) (ldb (byte 8 8) value) (ldb (byte 8 0) value))))

(defun %scene-aci-rgb (aci)
  "The (R G B) for an ACI index 1..255 from the authoritative palette, or NIL
for 0/256/out-of-range (the caller resolves BYLAYER/BYBLOCK)."
  (when (and (integerp aci) (<= 1 aci 255))
    (clautolisp.autolisp-runtime:aci-palette-lookup aci)))

(defun %scene-resolve-rgb (host entity)
  "ENTITY's display colour as (R G B): entity true colour (420) first, else
entity ACI (62); ACI 256 (BYLAYER) resolves against the entity's layer record
(its 420 then 62); anything still unresolved falls back to white so the entity
stays visible on the dark canvas."
  (or (%scene-truecolor-rgb (%entity-group-value entity 420))
      (%scene-aci-rgb (%entity-group-value entity 62))
      (let ((aci (%entity-group-value entity 62)))
        (when (or (null aci) (eql aci 256))        ; BYLAYER
          (let ((layer (%scene-layer-of entity)))
            (or (%scene-truecolor-rgb (%layer-record-group host layer 420))
                (%scene-aci-rgb (%layer-record-group host layer 62))))))
      (list 255 255 255)))

(defun %scene-resolve-lineweight (host entity)
  "ENTITY's effective lineweight in 1/100 mm for display, or -1 for the default
width. Always -1 unless LWDISPLAY is on. A BYLAYER (-1) lineweight resolves
against the layer record."
  (if (let ((lwd (%sysvar-value host "LWDISPLAY" 0))) (and (realp lwd) (/= lwd 0)))
      (let ((lw (%entity-group-value entity 370)))
        (cond ((and (integerp lw) (> lw 0)) lw)
              ((eql lw -1)                         ; BYLAYER
               (let ((llw (%layer-record-group host (%scene-layer-of entity) 370)))
                 (if (and (integerp llw) (> llw 0)) llw -1)))
              (t -1)))
      -1))

;;; Standard AutoCAD acad.lin dash patterns: name -> signed segment lengths in
;;; drawing units (positive = dash, negative = gap, 0 = dot). Resolved to
;;; absolute positive lengths and scaled at display time.
(defparameter *scene-linetype-patterns*
  '(("DASHED"     0.5 -0.25)                  ("DASHED2"    0.25 -0.125)   ("DASHEDX2"   1.0 -0.5)
    ("HIDDEN"     0.25 -0.125)                ("HIDDEN2"    0.125 -0.0625) ("HIDDENX2"   0.5 -0.25)
    ("CENTER"     1.25 -0.25 0.25 -0.25)      ("CENTER2"    0.75 -0.125 0.125 -0.125)
    ("CENTERX2"   2.5 -0.5 0.5 -0.5)
    ("DOT"        0.0 -0.25)                  ("DOT2"       0.0 -0.125)    ("DOTX2"      0.0 -0.5)
    ("DASHDOT"    0.5 -0.25 0.0 -0.25)        ("DASHDOT2"   0.25 -0.125 0.0 -0.125)
    ("DASHDOTX2"  1.0 -0.5 0.0 -0.5)
    ("PHANTOM"    1.25 -0.25 0.25 -0.25 0.25 -0.25)
    ("PHANTOM2"   0.625 -0.125 0.125 -0.125 0.125 -0.125)
    ("PHANTOMX2"  2.5 -0.5 0.5 -0.5 0.5 -0.5)
    ("BORDER"     0.5 -0.25 0.5 -0.25 0.0 -0.25)
    ("BORDER2"    0.25 -0.125 0.25 -0.125 0.0 -0.125)
    ("BORDERX2"   1.0 -0.5 1.0 -0.5 0.0 -0.5)
    ("DIVIDE"     0.5 -0.25 0.0 -0.25 0.0 -0.25)
    ("DIVIDE2"    0.25 -0.125 0.0 -0.125 0.0 -0.125)
    ("DIVIDEX2"   1.0 -0.5 0.0 -0.5 0.0 -0.5))
  "Mapping of upcased linetype name to its acad.lin segment pattern.")

(defun %scene-linetype-dashes (name scale)
  "A list of positive dash/gap lengths (world units) for linetype NAME scaled by
SCALE, or NIL for a continuous or unknown linetype (drawn solid). A zero-length
dot becomes a tiny positive length so the renderer still marks it."
  (let* ((key (and (stringp name) (string-upcase (string-trim " " name))))
         (pattern (and key (cdr (assoc key *scene-linetype-patterns* :test #'string=)))))
    (when (and pattern (> scale 0))
      (loop for v in pattern
            collect (max 1d-3 (* (abs (coerce v 'double-float)) scale))))))

(defun %scene-resolve-dashes (host entity)
  "ENTITY's linetype dash/gap pattern in world units, or NIL for a solid line.
A BYLAYER linetype (6 = \"BYLAYER\" or absent) resolves against the layer
record; BYBLOCK draws solid. Scaled by the per-entity (48) and global (LTSCALE)
linetype scales."
  (let* ((raw (%entity-group-value entity 6))
         (name (cond ((and (stringp raw)
                           (not (string-equal raw "BYLAYER"))
                           (not (string-equal raw "BYBLOCK")))
                      raw)
                     ((or (null raw) (and (stringp raw) (string-equal raw "BYLAYER")))
                      (%layer-record-group host (%scene-layer-of entity) 6))
                     (t nil)))
         (ascale (let ((s (%entity-group-value entity 48)))
                   (if (and (realp s) (> s 0)) (coerce s 'double-float) 1.0d0)))
         (gscale (let ((s (%sysvar-value host "LTSCALE" 1.0d0)))
                   (if (and (realp s) (> s 0)) (coerce s 'double-float) 1.0d0))))
    (%scene-linetype-dashes name (* ascale gscale))))

(defun %scene-entity-style (host entity)
  "The appended display-style fields (RGB LWEIGHT DASHES) for ENTITY."
  (list (%scene-resolve-rgb host entity)
        (%scene-resolve-lineweight host entity)
        (%scene-resolve-dashes host entity)))

(defun %scene-make-polyline (handle layer aci closed flat style)
  "Assemble a display primitive, STYLE (RGB LWEIGHT DASHES) appended after the
coordinate list."
  (list* :polyline handle layer aci closed flat style))

(defun %scene-entity-points (host entity)
  "(values FLAT-POINTS CLOSED-P) tracing ENTITY as a world-space polyline, or
(values NIL NIL) when it has no drawable geometry. CIRCLE is sampled to a
closed polyline; LINE/ARC/LWPOLYLINE/POINT use the exact outline; anything else
(TEXT/MTEXT/INSERT/...) falls back to its bounding-box rectangle placeholder."
  (case (entity-handle-kind entity)
    (:circle
     (let ((c (%entity-group-value entity 10)) (r (%entity-group-value entity 40)))
       (if (and c (realp r))
           (values (%scene-flatten (%ss-arc-points (%ss-num (first c)) (%ss-num (second c))
                                                   (%ss-num r) 0d0 (coerce (* 2 pi) 'double-float)))
                   t)
           (values nil nil))))
    (t
     (multiple-value-bind (points closed) (%ss-entity-outline entity)
       (if points
           (values (%scene-flatten points) (and closed t))
           (let ((box (%ss-entity-box host entity)))
             (if box
                 (destructuring-bind (x0 y0 x1 y1) box
                   (values (list (%scene-df x0) (%scene-df y0) (%scene-df x1) (%scene-df y0)
                                 (%scene-df x1) (%scene-df y1) (%scene-df x0) (%scene-df y1))
                           t))
                 (values nil nil))))))))

(defun %scene-entity-display-item (host handle entity)
  "The (:POLYLINE HANDLE LAYER ACI CLOSED POINTS RGB LWEIGHT DASHES) display item
for ENTITY under HANDLE (a string), or NIL when ENTITY has no drawable geometry."
  (multiple-value-bind (points closed) (%scene-entity-points host entity)
    (when points
      (%scene-make-polyline
       handle
       (%scene-layer-of entity)
       (let ((aci (%entity-group-value entity 62))) (if (integerp aci) aci 256))
       closed
       points
       (%scene-entity-style host entity)))))

(defun %scene-text-item (host handle entity)
  "The (:TEXT HANDLE LAYER ACI CLOSED BOX RGB LWEIGHT DASHES TX TY HEIGHT ROT-DEG
OBLIQUE-DEG WFACTOR HALIGN VALIGN STRING) display item for a single-line TEXT
entity. The leading nine fields match the :POLYLINE contract -- BOX is the ink
bounding box, kept so pick / hover / extents keep working on the entity -- and the
trailing fields describe the glyphs the shell paints in place of the box
placeholder: the baseline anchor (group 11 when the text is justified, else group
10), the text height (group 40), the rotation in DEGREES (group 50 is stored in
radians), the oblique angle in degrees (group 51), the width factor (group 41),
and the DXF 72 / 73 horizontal and vertical justification codes. NIL when ENTITY
is not a TEXT or carries no string -- the caller then keeps the bounding-box
placeholder (MTEXT, SHX stroke fonts and the inline formatting codes are the
heavier follow-ons tracked by deferred-cadgui-text-hatch-rendering)."
  (let ((string (%entity-group-value entity 1)))
    (when (and (eq (entity-handle-kind entity) :text)
               (stringp string) (plusp (length string)))
      (multiple-value-bind (points closed) (%scene-entity-points host entity)
        (when points
          (let* ((h (let ((v (%entity-group-value entity 72))) (if (integerp v) v 0)))
                 (v (let ((v (%entity-group-value entity 73))) (if (integerp v) v 0)))
                 (anchor (if (and (zerop h) (zerop v))
                             (%entity-group-value entity 10)
                             (or (%entity-group-value entity 11)
                                 (%entity-group-value entity 10))))
                 (height (%scene-df (or (%entity-group-value entity 40) 1.0d0)))
                 (rot-deg (%scene-df (* (or (%entity-group-value entity 50) 0.0d0)
                                        (/ 180.0d0 pi))))
                 (obl-deg (%scene-df (or (%entity-group-value entity 51) 0.0d0)))
                 (wfactor (%scene-df (or (%entity-group-value entity 41) 1.0d0))))
            (when anchor
              (list* :text handle (%scene-layer-of entity)
                     (let ((aci (%entity-group-value entity 62)))
                       (if (integerp aci) aci 256))
                     closed points
                     (append (%scene-entity-style host entity)
                             (list (%scene-df (first anchor)) (%scene-df (second anchor))
                                   height rot-deg obl-deg wfactor h v string))))))))))

(defun %scene-empty-text-box-item (host handle entity)
  "A box placeholder for an empty-string TEXT entity: one closed :POLYLINE, one em
tall and one em wide, at the baseline anchor (group 11 when justified, else group
10). Master's %entity-bounding-box gives empty text no ink box -- an empty string
has no glyphs, so pick / extents stay vendor-faithful -- but a GUI still wants to
show WHERE the empty text sits, so the scene keeps a visible placeholder here
(deferred-cadgui-port-onto-master-cador). NIL unless ENTITY is a TEXT carrying the
empty string."
  (when (and (eq (entity-handle-kind entity) :text)
             (let ((s (%entity-group-value entity 1)))
               (and (stringp s) (zerop (length s)))))
    (let* ((h (let ((v (%entity-group-value entity 72))) (if (integerp v) v 0)))
           (v (let ((v (%entity-group-value entity 73))) (if (integerp v) v 0)))
           (anchor (if (and (zerop h) (zerop v))
                       (%entity-group-value entity 10)
                       (or (%entity-group-value entity 11)
                           (%entity-group-value entity 10)))))
      (when anchor
        (let* ((ax (%scene-df (first anchor))) (ay (%scene-df (second anchor)))
               (ht (%scene-df (or (%entity-group-value entity 40) 1.0d0)))
               (wf (%scene-df (or (%entity-group-value entity 41) 1.0d0)))
               (w (* ht wf)))
          (%scene-make-polyline
           handle (%scene-layer-of entity)
           (let ((aci (%entity-group-value entity 62))) (if (integerp aci) aci 256))
           t                                     ; a closed loop
           (list ax ay (+ ax w) ay (+ ax w) (+ ay ht) ax (+ ay ht))
           (%scene-entity-style host entity)))))))

;;; MTEXT inline formatting -> per-span display model.
;;;
;;; An MTEXT content string carries inline codes that change the appearance of the
;;; runs that follow. %scene-mtext-spans parses it into display LINES (split on \P),
;;; each a list of SPANS the shell lays out left to right. A span is a flat list
;;;   (TEXT HFAC WFAC OBL ACI FLAGS KIND NUM DEN BAR)
;;; TEXT  the run text ("" for a stacked fraction)
;;; HFAC  height factor relative to the entity char height (\H, group 40)
;;; WFAC  width factor (\W)
;;; OBL   oblique angle in degrees (\Q)
;;; ACI   colour index for this run, or -1 to inherit the entity colour (\C)
;;; FLAGS bitmask 1 underline 2 overline 4 strike 8 bold 16 italic (\L \O \K \f)
;;; KIND  "run" or "stack"
;;; NUM DEN  numerator / denominator text of a stacked fraction (\S), else ""
;;; BAR   stack separator: 0 none (^ tolerance) 1 bar (/ fraction) 2 diagonal (#)
;;; The font-family part of \f, tracking (\T), alignment (\A) and paragraph props
;;; (\p) are parsed and dropped (the bold / italic flags of \f are kept); \~ -> a
;;; space, \\ \{ \} -> the literal characters, {} group formatting changes locally.

(defun %mtext-span (text state)
  "A run span built from the accumulated TEXT and STATE (hfac wfac obl aci flags)."
  (destructuring-bind (hfac wfac obl aci flags) state
    (list text (%scene-df hfac) (%scene-df wfac) (%scene-df obl) aci flags "run" "" "" 0)))

(defun %mtext-stack-span (num den bar state)
  "A stacked-fraction span (NUM over DEN, separator BAR) in the current STATE."
  (destructuring-bind (hfac wfac obl aci flags) state
    (list "" (%scene-df hfac) (%scene-df wfac) (%scene-df obl) aci flags "stack" num den bar)))

(defun %mtext-value (str)
  "Parse an MTEXT numeric code value STR (\"2.5\" or \"1.5x\"); returns
(values NUMBER RELATIVE-P), NUMBER NIL when STR is not a number."
  (let* ((rel (and (plusp (length str)) (char-equal (char str (1- (length str))) #\x)))
         (body (string-trim " " (if rel (subseq str 0 (1- (length str))) str)))
         (v (ignore-errors (let ((*read-default-float-format* 'double-float))
                             (read-from-string body nil nil)))))
    (values (and (realp v) (coerce v 'double-float)) rel)))

(defun %mtext-font-flags (spec flags)
  "Update the bold (8) / italic (16) FLAGS bits from a \\f font SPEC's |b1 |i1
sub-fields (family and the rest are dropped)."
  (let ((f flags))
    (when (search "|b1" spec) (setf f (logior f 8)))
    (when (search "|b0" spec) (setf f (logandc2 f 8)))
    (when (search "|i1" spec) (setf f (logior f 16)))
    (when (search "|i0" spec) (setf f (logandc2 f 16)))
    f))

(defun %scene-mtext-spans (s base)
  "Parse MTEXT content string S (entity char height BASE in drawing units) into
display lines, each a list of spans -- see the span contract above."
  (let ((lines '()) (spans '()) (acc (make-string-output-stream))
        (hfac 1.0d0) (wfac 1.0d0) (obl 0.0d0) (aci -1) (flags 0)
        (gstack '()) (i 0) (n (length s)))
    (labels ((state () (list hfac wfac obl aci flags))
             (flush ()
               (let ((txt (get-output-stream-string acc)))
                 (when (plusp (length txt)) (push (%mtext-span txt (state)) spans))))
             (endline () (flush) (push (nreverse spans) lines) (setf spans '()))
             (until-semi ()
               (let ((start i))
                 (loop while (and (< i n) (char/= (char s i) #\;)) do (incf i))
                 (prog1 (subseq s start i) (when (< i n) (incf i))))))
      (loop while (< i n) do
        (let ((c (char s i)))
          (cond
            ((and (char= c #\\) (< (1+ i) n))
             (let ((d (char s (1+ i))))
               (case d
                 (#\P (incf i 2) (endline))
                 (#\\ (incf i 2) (write-char #\\ acc))
                 (#\{ (incf i 2) (write-char #\{ acc))
                 (#\} (incf i 2) (write-char #\} acc))
                 (#\~ (incf i 2) (write-char #\Space acc))
                 (#\L (incf i 2) (flush) (setf flags (logior flags 1)))
                 (#\l (incf i 2) (flush) (setf flags (logandc2 flags 1)))
                 (#\O (incf i 2) (flush) (setf flags (logior flags 2)))
                 (#\o (incf i 2) (flush) (setf flags (logandc2 flags 2)))
                 (#\K (incf i 2) (flush) (setf flags (logior flags 4)))
                 (#\k (incf i 2) (flush) (setf flags (logandc2 flags 4)))
                 (#\H (incf i 2) (flush)
                      (multiple-value-bind (v rel) (%mtext-value (until-semi))
                        (when v (setf hfac (if rel (* hfac v)
                                               (if (plusp base) (/ v base) v))))))
                 (#\W (incf i 2) (flush)
                      (multiple-value-bind (v rel) (%mtext-value (until-semi))
                        (when v (setf wfac (if rel (* wfac v) v)))))
                 (#\Q (incf i 2) (flush)
                      (let ((v (%mtext-value (until-semi)))) (when v (setf obl v))))
                 (#\C (incf i 2) (flush)
                      (let ((v (%mtext-value (until-semi))))
                        (when v (setf aci (max 0 (min 256 (truncate v)))))))
                 (#\c (incf i 2) (flush) (until-semi))   ; \c true colour: inherit for now
                 (#\f (incf i 2) (flush) (setf flags (%mtext-font-flags (until-semi) flags)))
                 (#\F (incf i 2) (flush) (until-semi))
                 (#\S (incf i 2) (flush)
                      (let ((start i) (barpos nil) (bartype 0))
                        (loop while (and (< i n) (char/= (char s i) #\;) (not barpos)) do
                              (let ((cc (char s i)))
                                (cond ((char= cc #\^) (setf barpos i bartype 0))
                                      ((char= cc #\/) (setf barpos i bartype 1))
                                      ((char= cc #\#) (setf barpos i bartype 2))
                                      (t (incf i)))))
                        (let ((num (subseq s start (or barpos i))))
                          (when barpos (setf i (1+ barpos)))
                          (let ((dstart i))
                            (loop while (and (< i n) (char/= (char s i) #\;)) do (incf i))
                            (let ((den (subseq s dstart i)))
                              (when (< i n) (incf i))
                              (push (%mtext-stack-span (string-trim " " num)
                                                       (string-trim " " den)
                                                       bartype (state))
                                    spans))))))
                 ((#\T #\A #\p) (incf i 2) (flush) (until-semi))  ; tracking/align/para: dropped
                 (t (incf i 2) (write-char d acc)))))             ; unknown code: keep the char
            ((char= c #\{) (incf i) (flush) (push (state) gstack))
            ((char= c #\})
             (incf i) (flush)
             (when gstack
               (destructuring-bind (h w o a fl) (pop gstack)
                 (setf hfac h wfac w obl o aci a flags fl))))
            (t (incf i) (write-char c acc)))))
      (endline))
    (nreverse lines)))

(defun %scene-mtext-lines (s)
  "Plain-text lines of MTEXT content S: the spans of %scene-mtext-spans flattened
(a run contributes its text, a stacked fraction its NUM SEP DEN). Used for the
pick / extents box estimate and as a plain-text view of the content."
  (mapcar (lambda (spanline)
            (with-output-to-string (o)
              (dolist (sp spanline)
                (destructuring-bind (text hfac wfac obl aci flags kind num den bar) sp
                  (declare (ignore hfac wfac obl aci flags))
                  (if (string= kind "stack")
                      (format o "~A~A~A" num (if (zerop bar) " " "/") den)
                      (write-string text o))))))
          (%scene-mtext-spans s 1.0d0)))

(defun %scene-mtext-box (ix iy w h attach)
  "An approximate axis-aligned bounding box (flat closed 4-point chain) for an
MTEXT block of width W and height H anchored at (IX IY) by ATTACH (1-9). Rotation
is ignored -- this is a zoom-extents / pick estimate; the shell lays out the exact
glyphs."
  (let* ((hcol (mod (- attach 1) 3))            ; 0 left, 1 centre, 2 right
         (vrow (floor (- attach 1) 3))          ; 0 top, 1 middle, 2 bottom
         (left (case hcol (1 (- ix (/ w 2))) (2 (- ix w)) (t ix)))
         (top (case vrow (1 (+ iy (/ h 2))) (2 (+ iy h)) (t iy)))
         (right (+ left w))
         (bottom (- top h)))
    (mapcar #'%scene-df (list left bottom right bottom right top left top))))

(defun %scene-mtext-item (host handle entity)
  "The (:MTEXT HANDLE LAYER ACI CLOSED BOX RGB LWEIGHT DASHES IX IY HEIGHT ROT-DEG
REFWIDTH ATTACH SPACING (SPAN-LINE…)) display item for an MTEXT entity. Leading
nine fields are the :POLYLINE contract (BOX an approximate block box so pick /
extents work); the trailing fields let the shell lay out the paragraph: insertion
point (group 10), char height (40), rotation in DEGREES (50 is radians), reference
width (41, 0 = none), attachment point (71, 1-9), line-spacing factor (44), and the
\\P-split display lines, each a list of formatted spans (see %scene-mtext-spans:
per-run height / width / oblique / colour / bold / italic / under-over-strike and
stacked fractions). NIL when ENTITY is not an MTEXT or has no content -- the caller
then keeps the bounding-box placeholder."
  (let ((raw (%entity-group-value entity 1)))
    (when (and (eq (entity-handle-kind entity) :mtext) (stringp raw) (plusp (length raw)))
      (let* ((height (%scene-df (or (%entity-group-value entity 40) 1.0d0)))
             (spanlines (%scene-mtext-spans raw height))
             (plain (%scene-mtext-lines raw))
             (ins (%entity-group-value entity 10)))
        (when (and spanlines ins)
          (let* ((attach (let ((a (%entity-group-value entity 71))) (if (integerp a) a 1)))
                 (refw (%scene-df (or (%entity-group-value entity 41) 0.0d0)))
                 (spacing (let ((v (%entity-group-value entity 44)))
                            (%scene-df (if (and (realp v) (plusp v)) v 1.0d0))))
                 (rot-deg (%scene-df (* (or (%entity-group-value entity 50) 0.0d0)
                                        (/ 180.0d0 pi))))
                 (ix (%scene-df (first ins))) (iy (%scene-df (second ins)))
                 (w (if (plusp refw) refw
                        (* height 0.6d0 (reduce #'max (mapcar #'length plain) :initial-value 1))))
                 (h (* height 5/3 spacing (max 1 (length spanlines))))
                 (box (%scene-mtext-box ix iy w h attach))
                 (aci (let ((a (%entity-group-value entity 62))) (if (integerp a) a 256))))
            (list* :mtext handle (%scene-layer-of entity) aci
                   t box
                   (append (%scene-entity-style host entity)
                           (list ix iy height rot-deg refw attach spacing spanlines)))))))))

(defun %scene-fill-item (host handle entity)
  "The (:FILL HANDLE LAYER ACI CLOSED OUTER-LOOP RGB LWEIGHT DASHES (LOOP…)) display
item for a SOLID HATCH -- the fill peer of the boundary-outline placeholder. The
leading nine fields are the :POLYLINE contract (OUTER-LOOP, the outer boundary flat
chain, kept so pick / hover / extents keep working); the trailing field is the list
of boundary loops, each a flat (X0 Y0 X1 Y1 …) point chain with bulged edges
tessellated, that the shell fills with an even-odd rule so inner loops punch islands.
NIL unless ENTITY is a SOLID HATCH with at least one drawable loop -- a pattern
(non-SOLID) hatch keeps the boundary-outline placeholder (its pattern-line generation
is the follow-on in deferred-cadgui-text-hatch-rendering)."
  (when (and (eq (entity-handle-kind entity) :hatch)
             (let ((name (%entity-group-value entity 2)))
               (and (stringp name) (string-equal name "SOLID"))))
    (let ((loops (loop for lg in (%hatch-loops (entity-handle-data entity))
                       for pairs = (%loop-vertices lg)
                       for pts = (and pairs (%polyline-outline-points pairs t))
                       when (and pts (cddr pts))
                         collect (%scene-flatten pts))))
      (when loops
        (list* :fill handle (%scene-layer-of entity)
               (let ((aci (%entity-group-value entity 62))) (if (integerp aci) aci 256))
               t (first loops)
               (append (%scene-entity-style host entity)
                       (list loops)))))))

(defun %scene-pattern-families (data)
  "Parse a HATCH entity DATA's stored pattern-line families into a list of
(ANGLE BASE-X BASE-Y OFF-X OFF-Y DASH…): the DXF 53 line angle (radians), the
43 / 44 base point, the 45 / 46 offset vector between successive parallel lines,
and the 79 dash lengths (empty for a continuous family). Empty when 78 = 0 (an
unknown / unsupported pattern), in which case the hatch keeps its boundary
placeholder."
  (let* ((start (position 78 data :key #'car :test #'eql))
         (groups (and start (nthcdr (1+ start) data)))
         (families '()))
    (loop
      (let ((g (first groups)))
        (unless (and g (eql (car g) 53)) (return))
        (let* ((angle (cdr (pop groups)))
               (bx (cdr (pop groups))) (by (cdr (pop groups)))
               (ox (cdr (pop groups))) (oy (cdr (pop groups)))
               (nd (cdr (pop groups)))
               (dashes (loop repeat (if (integerp nd) nd 0)
                             while (and (first groups) (eql (caar groups) 49))
                             collect (cdr (pop groups)))))
          (push (list* angle bx by ox oy dashes) families))))
    (nreverse families)))

(defun %scene-line-seg-cross (px py dx dy ax ay bx by)
  "The line parameter T where the infinite line (PX PY) + T (DX DY) (DX DY a unit
vector) crosses the segment A-B, or NIL when it does not. T is a signed world
distance along the line."
  (let* ((ex (- bx ax)) (ey (- by ay))
         (den (- (* dx ey) (* dy ex))))
    (when (> (abs den) 1d-12)
      (let* ((qx (- ax px)) (qy (- ay py))
             (s (/ (- (* dy qx) (* dx qy)) den)))
        (when (and (<= -1d-9 s) (<= s (+ 1d0 1d-9)))
          (/ (- (* qx ey) (* ex qy)) den))))))

(defun %scene-clip-line-to-loops (px py dx dy loops)
  "The inside intervals (T0 . T1) of the infinite line (PX PY) + T (DX DY) within
the region bounded by LOOPS (each a closed list of (X Y) points), using the
even-odd rule so inner loops are islands. Degenerate (near-zero) intervals are
dropped."
  (let ((ts '()))
    (dolist (pts loops)
      (loop for (a b) on pts while b
            for tt = (%scene-line-seg-cross px py dx dy
                                            (first a) (second a) (first b) (second b))
            when tt do (push tt ts)))
    (setf ts (sort ts #'<))
    (loop for (t0 t1) on ts by #'cddr
          when (and t1 (> (- t1 t0) 1d-9)) collect (cons t0 t1))))

(defun %scene-dash-runs (t0 t1 pattern)
  "The pen-down sub-intervals (A . B) of the line interval [T0 T1] under the dash
PATTERN (world lengths: >0 dash, <0 gap, 0 dot), the pattern repeating from phase 0
at the line's anchor (T = 0). A dot renders as a short mark. An empty or zero-length
PATTERN gives the whole interval (a solid line).
;;; SPEC-UNCERTAIN: the phase ORIGIN is taken to be the family's stored base point
;;; (T = 0 at the line anchor, which also carries the acad.pat along-line stagger);
;;; whether a vendor anchors the dash sequence at exactly that point is unverified
;;; (the ANSI33 / ANSI35 cases in probes/sources/probe-commands.lsp,
;;; deferred-cadgui-text-hatch-rendering)."
  (let ((period (reduce #'+ pattern :key (lambda (d) (abs (%scene-df d))) :initial-value 0d0)))
    (if (or (null pattern) (<= period 1d-9))
        (list (cons t0 t1))
        (let* ((runs '())
               (dot (* period 0.03d0))
               (pos (* (ffloor (/ t0 period)) period)))
          (loop while (< pos t1) do
            (dolist (raw pattern)
              (let* ((d (%scene-df raw))
                     (len (abs d))
                     (seg-end (+ pos (if (zerop d) dot len))))
                (when (>= d 0d0)                       ; dash (>0) or dot (0): drawn
                  (let ((a (max pos t0)) (b (min seg-end t1)))
                    (when (> (- b a) 1d-9) (push (cons a b) runs))))
                (incf pos len))))                      ; a dot adds 0 to the period
          (nreverse runs)))))

(defun %scene-hatch-pattern-items (host handle entity)
  "The list of (:POLYLINE …) display items for a pattern (non-SOLID) HATCH: each
of the hatch's stored pattern-line families is expanded into parallel lines
across the boundary bounding box and clipped to the boundary loops (even-odd, so
islands stay empty); each visible run is then broken by the family's dash pattern
(continuous when the family has no dashes), one 2-point :POLYLINE segment per
drawn run, in the hatch's colour. NIL when the hatch has no boundary loops or no
supported pattern families (78 = 0) -- then the hatch keeps its boundary-outline
placeholder."
  (let* ((data (entity-handle-data entity))
         (loops (loop for lg in (%hatch-loops data)
                      for pairs = (%loop-vertices lg)
                      for pts = (and pairs (%polyline-outline-points pairs t))
                      when (and pts (cddr pts)) collect pts))
         (families (%scene-pattern-families data)))
    (when (and loops families)
      (let* ((style (%scene-entity-style host entity))
             (aci (let ((a (%entity-group-value entity 62))) (if (integerp a) a 256)))
             (layer (%scene-layer-of entity))
             (xs (loop for pts in loops append (mapcar #'first pts)))
             (ys (loop for pts in loops append (mapcar #'second pts)))
             (x0 (reduce #'min xs)) (x1 (reduce #'max xs))
             (y0 (reduce #'min ys)) (y1 (reduce #'max ys))
             (corners (list (list x0 y0) (list x1 y0) (list x1 y1) (list x0 y1)))
             (items '()))
        (dolist (fam families)
          (destructuring-bind (angle bx by ox oy &rest dashes) fam
            (let* ((ang (%scene-df angle))
                   (dx (cos ang)) (dy (sin ang))
                   (bx (%scene-df bx)) (by (%scene-df by))
                   (ox (%scene-df ox)) (oy (%scene-df oy))
                   (olen (sqrt (+ (* ox ox) (* oy oy)))))
              (when (> olen 1d-9)
                (let* ((ux (/ ox olen)) (uy (/ oy olen))
                       (p0 (+ (* bx ux) (* by uy)))
                       (projs (mapcar (lambda (c) (- (+ (* (first c) ux) (* (second c) uy)) p0))
                                      corners))
                       (kmin (1- (floor (/ (reduce #'min projs) olen))))
                       (kmax (1+ (ceiling (/ (reduce #'max projs) olen)))))
                  (loop for k from kmin to kmax
                        ;; the family base offset by k perpendicular steps; T measured
                        ;; from this anchor, so the dash phase carries the stagger.
                        for lx = (+ bx (* k ox))
                        for ly = (+ by (* k oy))
                        do (dolist (iv (%scene-clip-line-to-loops lx ly dx dy loops))
                             (dolist (run (%scene-dash-runs (car iv) (cdr iv) dashes))
                               (let ((t0 (car run)) (t1 (cdr run)))
                                 (push (list* :polyline handle layer aci nil
                                              (list (%scene-df (+ lx (* t0 dx)))
                                                    (%scene-df (+ ly (* t0 dy)))
                                                    (%scene-df (+ lx (* t1 dx)))
                                                    (%scene-df (+ ly (* t1 dy))))
                                              style)
                                       items))))))))))
        (nreverse items)))))

(defun %scene-transform-flat (flat fn)
  "Map the point-transform FN over each (X Y) pair of the flat coordinate list
FLAT (X0 Y0 X1 Y1 ...), returning a new flat list of double-floats. FN takes a
3D point (X Y Z) and returns a transformed 3D point; Z is carried as 0."
  (loop for (x y) on flat by #'cddr
        for p = (funcall fn (list (%scene-df x) (%scene-df y) 0.0d0))
        collect (%scene-df (first p))
        collect (%scene-df (second p))))

(defun %scene-xform-text-item (item transform)
  "ITEM (a :TEXT / :MTEXT display item) with its BOX (field 5, the bounding-box
points) and its anchor (fields 9 and 10 -- TX/TY for :TEXT, IX/IY for :MTEXT)
mapped through TRANSFORM. The glyph height, rotation and span contents are left
as they are: exact for an identity or pure-translation TRANSFORM (the dimension
block draws in place, and most block text sits at a translation), approximate
under a scaling or rotating block insert -- the latter is a follow-on."
  (let ((v (coerce item 'vector)))
    (setf (aref v 5) (%scene-transform-flat (aref v 5) transform))
    (let ((a (funcall transform (list (%scene-df (aref v 9)) (%scene-df (aref v 10)) 0.0d0))))
      (setf (aref v 9) (%scene-df (first a))
            (aref v 10) (%scene-df (second a))))
    (coerce v 'list)))

(defun %scene-block-items (host owner-handle name transform)
  "Display items for the members of block NAME, each coordinate mapped through
TRANSFORM (a function of a 3D point), every item tagged with OWNER-HANDLE (the
referencing INSERT's handle, for pick correlation). A member that is itself an
INSERT recurses with a COMPOSED transform, so nested blocks expand too. A TEXT /
MTEXT member is emitted as its GLYPHS (the dimension text, block attribute text,
etc.), not a bounding-box placeholder -- else a dimension's measurement shows as
an empty box (the block expands through here, identity transform). Members keep
their own layer and colour. This is the block-expansion peer of the INSERT arm of
%ENTITY-BOUNDING-BOX: the renderer draws a block reference as its members' real
geometry, not a bounding-box placeholder."
  (labels ((member-polyline (member)
             (multiple-value-bind (pts closed) (%scene-entity-points host member)
               (when pts
                 (list (%scene-make-polyline
                        owner-handle (%scene-layer-of member)
                        (let ((aci (%entity-group-value member 62)))
                          (if (integerp aci) aci 256))
                        closed (%scene-transform-flat pts transform)
                        (%scene-entity-style host member)))))))
    (loop for mh in (%block-entity-handles host name)
          for member = (cador-find-entity-by-handle host mh)
          when (and member
                    (not (entity-handle-deleted-p member))
                    (clautolisp.drawing:graphical-entity-p member))
            append (case (entity-handle-kind member)
                     (:insert
                      (let ((nm (%entity-group-value member 2)))
                        (if nm
                            (let ((ip (or (%entity-group-value member 10) '(0.0d0 0.0d0 0.0d0)))
                                  (xs (coerce (or (%entity-group-value member 41) 1.0d0) 'double-float))
                                  (ys (coerce (or (%entity-group-value member 42) 1.0d0) 'double-float))
                                  (zs (coerce (or (%entity-group-value member 43) 1.0d0) 'double-float))
                                  (rot (coerce (or (%entity-group-value member 50) 0.0d0) 'double-float)))
                              (%scene-block-items
                               host owner-handle nm
                               (lambda (p)
                                 (funcall transform (%transform-block-point p ip xs ys zs rot)))))
                            '())))
                     ((:text :mtext)
                      ;; the member's glyphs, tagged with OWNER-HANDLE, mapped through
                      ;; TRANSFORM; keep the box only when it has no renderable text.
                      (let ((item (if (eq (entity-handle-kind member) :mtext)
                                      (%scene-mtext-item host owner-handle member)
                                      (%scene-text-item host owner-handle member))))
                        (if item
                            (list (%scene-xform-text-item item transform))
                            (member-polyline member))))
                     (t (member-polyline member))))))

(defun %scene-insert-items (host owner-handle entity)
  "Expand INSERT ENTITY into display items for its block members at the insert's
placement (10 insertion point, 41/42/43 scale, 50 rotation), each tagged with
OWNER-HANDLE. A MINSERT (group 70 columns / 71 rows above 1, with 44 column
spacing and 45 row spacing) repeats the block at each grid cell, the grid laid
out in the block's own rotated frame. NIL when the insert names no block (then
the caller keeps the bounding-box placeholder)."
  (let ((name (%entity-group-value entity 2)))
    (when name
      (let* ((ip (or (%entity-group-value entity 10) '(0.0d0 0.0d0 0.0d0)))
             (xs (coerce (or (%entity-group-value entity 41) 1.0d0) 'double-float))
             (ys (coerce (or (%entity-group-value entity 42) 1.0d0) 'double-float))
             (zs (coerce (or (%entity-group-value entity 43) 1.0d0) 'double-float))
             (rot (coerce (or (%entity-group-value entity 50) 0.0d0) 'double-float))
             (cols (max 1 (round (or (%entity-group-value entity 70) 1))))
             (rows (max 1 (round (or (%entity-group-value entity 71) 1))))
             (col-sp (coerce (or (%entity-group-value entity 44) 0.0d0) 'double-float))
             (row-sp (coerce (or (%entity-group-value entity 45) 0.0d0) 'double-float)))
        (if (and (= cols 1) (= rows 1))
            (%scene-block-items host owner-handle name
                                (lambda (p) (%transform-block-point p ip xs ys zs rot)))
            ;; MINSERT: one copy per grid cell, each cell's insertion point
            ;; offset by (col*col-spacing, row*row-spacing) rotated into the
            ;; block's frame.
            (let ((ix (%scene-df (first ip)))
                  (iy (%scene-df (second ip)))
                  (iz (%scene-df (or (third ip) 0.0d0)))
                  (cos-r (cos rot)) (sin-r (sin rot)))
              (loop for r from 0 below rows
                    append (loop for c from 0 below cols
                                 for ox = (* c col-sp) for oy = (* r row-sp)
                                 for cell-ip = (list (+ ix (- (* ox cos-r) (* oy sin-r)))
                                                     (+ iy (+ (* ox sin-r) (* oy cos-r)))
                                                     iz)
                                 append (let ((here cell-ip))
                                          (%scene-block-items
                                           host owner-handle name
                                           (lambda (p)
                                             (%transform-block-point p here xs ys zs rot))))))))))))

(defun %scene-leader-vertices (entity)
  "The group-10 vertices of a LEADER ENTITY as a list of (X Y) double-float pairs.
Named with the scene- prefix to avoid colliding with cador's own
%LEADER-VERTICES (entity-creation.lisp), which computes a leader's geometry
during creation from a different argument list."
  (loop for pair in (entity-handle-data entity)
        when (and (consp pair) (group-code-equal-p (car pair) 10) (consp (cdr pair)))
          collect (list (%scene-df (first (cdr pair))) (%scene-df (second (cdr pair))))))

(defun %scene-leader-items (host handle entity)
  "Display items for a LEADER: its vertex polyline (open) plus a synthesized
arrowhead triangle at the first vertex, pointing back along the first segment and
DIMASZ*DIMSCALE long (the drawn representation the vendors keep inside the entity).
NIL when the LEADER has fewer than two vertices. The arrowhead is a second stroke
tagged with the same handle -- the 'one entity, N strokes' decoupling dimensions
use -- so a LEADER draws as its real geometry, not a bounding-box placeholder."
  (let ((verts (%scene-leader-vertices entity)))
    (when (>= (length verts) 2)
      (let* ((layer (%scene-layer-of entity))
             (aci (let ((a (%entity-group-value entity 62))) (if (integerp a) a 256)))
             (style (%scene-entity-style host entity))
             (flat (loop for (x y) in verts collect x collect y))
             (v0 (first verts)) (v1 (second verts))
             (dx (- (first v0) (first v1))) (dy (- (second v0) (second v1)))
             (len (max 1d-9 (sqrt (+ (* dx dx) (* dy dy)))))
             (ux (/ dx len)) (uy (/ dy len))     ; unit from v1 toward v0 (arrow direction)
             (asz (let ((v (* (%scene-df (%sysvar-value host "DIMASZ" 0.18d0))
                              (%scene-df (%sysvar-value host "DIMSCALE" 1.0d0)))))
                    (if (< (abs v) 1d-9) 0.18d0 v)))
             (bx (- (first v0) (* asz ux))) (by (- (second v0) (* asz uy)))
             (half (/ asz 6.0d0))
             (px (- uy)) (py ux))
        (list (%scene-make-polyline handle layer aci nil flat style)
              (%scene-make-polyline handle layer aci t
                    (list (%scene-df (first v0)) (%scene-df (second v0))
                          (%scene-df (+ bx (* half px))) (%scene-df (+ by (* half py)))
                          (%scene-df (- bx (* half px))) (%scene-df (- by (* half py))))
                    style))))))

(defun %scene-arrowhead-flat (host tip dir)
  "A flat (TIPX TIPY C1X C1Y C2X C2Y) closed-triangle arrowhead at 2D TIP pointing
along unit 2D DIR, DIMASZ*DIMSCALE long with base width DIMASZ/3."
  (let* ((asz (let ((v (* (%scene-df (%sysvar-value host "DIMASZ" 0.18d0))
                          (%scene-df (%sysvar-value host "DIMSCALE" 1.0d0)))))
                (if (< (abs v) 1d-9) 0.18d0 v)))
         (ux (first dir)) (uy (second dir))
         (bx (- (first tip) (* asz ux))) (by (- (second tip) (* asz uy)))
         (half (/ asz 6.0d0))
         (px (- uy)) (py ux))
    (list (%scene-df (first tip)) (%scene-df (second tip))
          (%scene-df (+ bx (* half px))) (%scene-df (+ by (* half py)))
          (%scene-df (- bx (* half px))) (%scene-df (- by (* half py))))))

(defun %mleader-geometry (entity)
  "Walk a MULTILEADER's nested CONTEXT_DATA{ LEADER{ LEADER_LINE{} } } to extract
its drawn geometry. Returns (values VERTICES LANDING CONTENT-BASE TEXT-POS TEXT-STRING
TEXT-HEIGHT): VERTICES the LEADER_LINE group-10 points (arrowhead at the first),
LANDING the LEADER group-10 point, CONTENT-BASE and TEXT-POS the CONTEXT_DATA group-10
and group-12 points, TEXT-STRING the group-304 content, TEXT-HEIGHT the group-41. The
same code (10, 304, 41) means different things per block, so a state machine keyed on
the 300/302/304/305/303/301 markers disambiguates them."
  (let ((state nil) (vertices '()) landing content-base text-pos text-string text-height)
    (dolist (pair (entity-handle-data entity))
      (when (consp pair)
        (let ((code (car pair)) (val (cdr pair)))
          (cond
            ((and (eql code 300) (equal val "CONTEXT_DATA{")) (setf state :ctx))
            ((and (eql code 302) (equal val "LEADER{"))       (setf state :leader))
            ((and (eql code 304) (equal val "LEADER_LINE{"))  (setf state :line))
            ((eql code 305) (setf state :leader))
            ((eql code 303) (setf state :ctx))
            ((eql code 301) (setf state nil))
            ((and (eql code 10) (eq state :line) (consp val))
             (push (list (%scene-df (first val)) (%scene-df (second val))) vertices))
            ((and (eql code 10) (eq state :leader) (consp val))
             (setf landing (list (%scene-df (first val)) (%scene-df (second val)))))
            ((and (eql code 10) (eq state :ctx) (consp val) (null content-base))
             (setf content-base (list (%scene-df (first val)) (%scene-df (second val)))))
            ((and (eql code 12) (eq state :ctx) (consp val))
             (setf text-pos (list (%scene-df (first val)) (%scene-df (second val)))))
            ((and (eql code 304) (eq state :ctx) (stringp val))
             (setf text-string val))
            ((and (eql code 41) (eq state :ctx) (null text-height) (realp val))
             (setf text-height (%scene-df val)))))))
    (values (nreverse vertices) landing content-base text-pos text-string
            (or text-height 1.0d0))))

(defun %scene-mleader-items (host handle entity)
  "Display items for a MULTILEADER: the leader polyline (vertices -> landing ->
content base), an arrowhead at the first vertex, and a placeholder box for the
MTEXT content. NIL when the leader has no vertices or landing."
  (multiple-value-bind (vertices landing content-base text-pos text-string text-height)
      (%mleader-geometry entity)
    (when (and vertices landing)
      (let* ((layer (%scene-layer-of entity))
             (aci (let ((a (%entity-group-value entity 62))) (if (integerp a) a 256)))
             (style (%scene-entity-style host entity))
             (path (append vertices (list landing)
                           (when content-base (list content-base))))
             (flat (loop for (x y) in path collect x collect y))
             (v0 (first vertices)) (v1 (or (second vertices) landing))
             (dx (- (first v0) (first v1))) (dy (- (second v0) (second v1)))
             (len (max 1d-9 (sqrt (+ (* dx dx) (* dy dy)))))
             (dir (list (/ dx len) (/ dy len)))
             (items (list (%scene-make-polyline handle layer aci nil flat style)
                          (%scene-make-polyline handle layer aci t
                                (%scene-arrowhead-flat host v0 dir) style))))
        ;; placeholder box for the MTEXT content, if any
        (when (and text-pos text-string (plusp (length text-string)))
          (let* ((h (max 1d-6 text-height))
                 (w (max h (* (length text-string) h 0.6d0)))
                 (x0 (first text-pos)) (y0 (second text-pos)))
            (setf items
                  (append items
                          (list (%scene-make-polyline handle layer aci t
                                      (list (%scene-df x0) (%scene-df y0)
                                            (%scene-df (+ x0 w)) (%scene-df y0)
                                            (%scene-df (+ x0 w)) (%scene-df (+ y0 h))
                                            (%scene-df x0) (%scene-df (+ y0 h)))
                                      style))))))
        items))))

;;; SHX stroke-font text (deferred-cadgui-text-hatch-rendering). A TEXT whose style
;;; uses an SHX (stroke) font is drawn as glyph strokes -- the built-in single-stroke
;;; font (stroke-font.lisp) -- emitted as (:POLYLINE ...) items so they inherit the
;;; colour / lineweight / linetype plumbing.
;;;
;;; The trigger is an explicit ".shx" font file in the style's group 3. The
;;; AutoCAD / BricsCAD default style "Standard" stores its font bare as "txt"
;;; (meaning txt.shx, a stroke font), so to be fully faithful the default text would
;;; stroke as well -- but that sweeping a default change (and leaving MTEXT, still
;;; TTF here, inconsistent with TEXT for the same style) is a pjb-decision; for now a
;;; bare / extensionless or .ttf font keeps the TTF :TEXT primitive, and only a
;;; style whose font ends ".shx" (romans.shx, iso.shx, ...) strokes. Flipping the
;;; predicate to also treat a bare name as SHX is the one-line change that enables
;;; the vendor-default behaviour once decided.

(defun %scene-text-style-font (host entity)
  "The primary font file (STYLE record group 3) of ENTITY's text style (group 7,
defaulting to \"Standard\"), or NIL when the style / font cannot be resolved."
  (let* ((style (or (%entity-group-value entity 7) "Standard"))
         (rec (and (stringp style)
                   (ignore-errors (cador-find-table-record host :style style)))))
    (when rec
      (let ((font (cdr (assoc 3 (symbol-table-record-data rec) :test #'eql))))
        (and (stringp font) font)))))

(defun %scene-shx-style-p (host entity)
  "True when ENTITY's text style uses an SHX (stroke) font, so the text is drawn as
strokes rather than TTF glyphs. The STYLE's primary font file (group 3) names a stroke
font when it ends in \".shx\" OR carries no extension at all -- a bare name such as
\"txt\" (the default Standard style's font, i.e. txt.shx), \"romans\" or \"simplex\" is
an SHX font, exactly as AutoCAD / BricsCAD resolve it. Only an explicit TrueType
extension (.ttf / .ttc / .otf) keeps the TTF glyph path. This makes the cadgui default
(Standard = txt) stroke, matching the vendors (deferred-cadgui-mtext-shx-and-default-stroke
item 2)."
  (let ((font (%scene-text-style-font host entity)))
    (and (stringp font) (plusp (length font))
         (let* ((n (string-downcase font))
                (dot (position #\. n :from-end t)))
           (if dot
               (not (member (subseq n dot) '(".ttf" ".ttc" ".otf") :test #'string=))
               t)))))   ; a bare font name (no extension) is an SHX font

(defun %stroke-string-advance (string height wf)
  "Total advance width of STRING stroked at HEIGHT with width factor WF in the built-in
single-stroke font."
  (let ((a 0d0))
    (loop for ch across string
          do (incf a (* (nth-value 1 (%stroke-char-glyph ch)) height wf)))
    a))

(defun %scene-stroke-text-primitives (host handle entity string ax ay height rot obl wf
                                      halign valign &optional aci-override bold)
  "The (:POLYLINE ...) stroke items tracing STRING with the built-in single-stroke
font: baseline anchor (AX AY), text HEIGHT, rotation ROT (radians), oblique OBL
(degrees -- a positive angle slants the glyphs forward, as italic / \\Q do), width
factor WF, and the DXF 72 / 73 justification. Each glyph stroke is one open polyline
in the entity's colour / lineweight -- or in ACI-OVERRIDE when that is a colour index
(an MTEXT span carries its own colour). When BOLD, each stroke is emitted TWICE, the
second copy shifted by a small local-x delta -- a single-stroke-font approximation of
a heavier weight (there is no outline to fill)."
  (let* ((layer (%scene-layer-of entity))
         (aci (or aci-override
                  (let ((a (%entity-group-value entity 62))) (if (integerp a) a 256))))
         (style (%scene-entity-style host entity))
         (tanobl (tan (* obl (/ pi 180.0d0))))
         (cosr (cos rot)) (sinr (sin rot))
         (s height)
         (bw (if bold (* s 0.045d0) 0d0))      ; bold double-strike local-x offset
         (adv (%stroke-string-advance string s wf))
         (hoff (cond ((member halign '(1 4)) (- (/ adv 2d0)))
                     ((member halign '(2 5)) (- adv))
                     (t 0d0)))
         (voff (cond ((eql valign 2) (- (/ height 2d0)))
                     ((eql valign 3) (- height))
                     ((eql halign 4) (- (/ height 2d0)))   ; 72=4 (middle) also centres vertically
                     (t 0d0)))
         (penx 0d0)
         (items '()))
    (flet ((emit (pts)
             (when (cdr pts)
               (dotimes (pass (if bold 2 1))
                 (let ((dx (if (= pass 1) bw 0d0)) (flat '()))
                   (dolist (p pts)
                     (let* ((lx (+ penx hoff (* (car p) s wf) (* (cdr p) s tanobl) dx))
                            (ly (+ (* (cdr p) s) voff)))
                       (push (%scene-df (+ ax (- (* lx cosr) (* ly sinr)))) flat)
                       (push (%scene-df (+ ay (* lx sinr) (* ly cosr))) flat)))
                   (push (list* :polyline handle layer aci nil (nreverse flat) style) items))))))
      (loop for ch across string
            do (multiple-value-bind (strokes gadv) (%stroke-char-glyph ch)
                 (dolist (stroke strokes) (emit stroke))
                 (incf penx (* gadv s wf)))))
    (nreverse items)))

(defun %scene-text-stroke-items (host handle entity)
  "The list of (:POLYLINE ...) stroke items for a TEXT entity whose style uses an SHX
font, or NIL when the style is TTF / the text is empty (then the caller keeps the TTF
:TEXT item)."
  (let ((string (%entity-group-value entity 1)))
    (when (and (eq (entity-handle-kind entity) :text)
               (stringp string) (plusp (length string))
               (%scene-shx-style-p host entity))
      (let* ((h (let ((v (%entity-group-value entity 72))) (if (integerp v) v 0)))
             (v (let ((v (%entity-group-value entity 73))) (if (integerp v) v 0)))
             (anchor (if (and (zerop h) (zerop v))
                         (%entity-group-value entity 10)
                         (or (%entity-group-value entity 11) (%entity-group-value entity 10))))
             (height (%scene-df (or (%entity-group-value entity 40) 1.0d0)))
             (rot (%scene-df (or (%entity-group-value entity 50) 0.0d0)))
             (obl (%scene-df (or (%entity-group-value entity 51) 0.0d0)))
             (wf (%scene-df (or (%entity-group-value entity 41) 1.0d0))))
        (when (and anchor (> height 1d-9))
          (%scene-stroke-text-primitives host handle entity string
                                         (%scene-df (first anchor)) (%scene-df (second anchor))
                                         height rot obl wf h v))))))

(defun %scene-mtext-stroke-stack (host handle entity num den bar
                                  ix iy penx basey sh wf aci rot cosr sinr)
  "Stroke a stacked fraction of an SHX MTEXT: NUMerator over DENominator at 0.6x the span
height SH, the numerator raised a fraction-height above the denominator (which sits on the
line baseline), with a separator per BAR -- 0 none (^ tolerance), 1 a horizontal bar
(/ fraction), 2 a diagonal slash (#). PENX / BASEY are the local pen position, rotated
about the insertion point (IX IY) by (COSR SINR) exactly as the run path does, so the
fraction follows the MTEXT rotation ROT. Each part is centred in the fraction column.
Returns (values ITEMS ADVANCE), ADVANCE the local x the pen moves by.
clautolisp geometry (vendor layout not probed): the 0.6 height, the bar position and the
side padding are clautolisp's, not measured from AutoCAD / BricsCAD."
  (let* ((fh (* sh 0.6d0))
         (pad (* fh 0.15d0))
         (numw (%stroke-string-advance num fh wf))
         (denw (%stroke-string-advance den fh wf))
         (fracw (max numw denw 1d-6))
         (x-left (+ penx pad))
         (num-ly (+ basey (* fh 1.05d0)))     ; numerator baseline, raised above the bar
         (den-ly basey)                        ; denominator on the line baseline
         (bar-ly (+ basey (* fh 0.95d0)))      ; separator just under the numerator
         (layer (%scene-layer-of entity))
         (caci (or (and (integerp aci) (>= aci 0) aci)
                   (let ((a (%entity-group-value entity 62))) (if (integerp a) a 256))))
         (style (%scene-entity-style host entity))
         (items '()))
    (flet ((world (lx ly) (values (%scene-df (+ ix (- (* lx cosr) (* ly sinr))))
                                   (%scene-df (+ iy (* lx sinr) (* ly cosr))))))
      ;; numerator and denominator, each centred in the fraction column
      (when (plusp (length num))
        (multiple-value-bind (nx ny) (world (+ x-left (/ (- fracw numw) 2d0)) num-ly)
          (setf items (nconc items (%scene-stroke-text-primitives
                                    host handle entity num nx ny fh rot 0d0 wf 0 0 caci nil)))))
      (when (plusp (length den))
        (multiple-value-bind (dx dy) (world (+ x-left (/ (- fracw denw) 2d0)) den-ly)
          (setf items (nconc items (%scene-stroke-text-primitives
                                    host handle entity den dx dy fh rot 0d0 wf 0 0 caci nil)))))
      ;; separator: a horizontal bar (/) or a diagonal slash (#); none for a tolerance (^)
      (when (plusp bar)
        (multiple-value-bind (bx0 by0) (world x-left (if (= bar 2) den-ly bar-ly))
          (multiple-value-bind (bx1 by1)
              (world (+ x-left fracw) (if (= bar 2) (+ basey (* fh 1.6d0)) bar-ly))
            (push (list* :polyline handle layer caci nil (list bx0 by0 bx1 by1) style) items))))
      (values items (+ fracw (* 2d0 pad))))))

(defun %scene-mtext-stroke-items (host handle entity)
  "The list of (:POLYLINE ...) stroke items for an MTEXT entity whose style uses an SHX
font. Each \\P-split display line is laid out top-to-bottom from the block's attachment
point (DXF 71), and each span within a line is stroked left-to-right honouring its own
char height, colour, WIDTH factor (\\W), OBLIQUE angle (\\Q, plus a fixed slant for an
italic \\f run) and WEIGHT (a bold \\f run double-strikes). A stacked fraction (\\S) is
stroked with true stacked geometry (%scene-mtext-stroke-stack): numerator over denominator
with a bar / diagonal / no separator.
NIL when the style is TTF or there is no content (the caller then keeps the :MTEXT item)."
  (let ((raw (%entity-group-value entity 1)))
    (when (and (eq (entity-handle-kind entity) :mtext)
               (stringp raw) (plusp (length raw))
               (%scene-shx-style-p host entity))
      (let ((base (%scene-df (or (%entity-group-value entity 40) 1.0d0)))
            (ins (%entity-group-value entity 10)))
        (when (and ins (> base 1d-9))
          (let* ((spanlines (%scene-mtext-spans raw base))
                 (plain (%scene-mtext-lines raw))
                 (attach (let ((a (%entity-group-value entity 71))) (if (integerp a) a 1)))
                 (refw (%scene-df (or (%entity-group-value entity 41) 0.0d0)))
                 (spacing (let ((v (%entity-group-value entity 44)))
                            (%scene-df (if (and (realp v) (plusp v)) v 1.0d0))))
                 (rot (%scene-df (or (%entity-group-value entity 50) 0.0d0)))  ; radians
                 (nlines (max 1 (length spanlines)))
                 (line-adv (* base 5/3 spacing))
                 (blockw (if (plusp refw) refw
                             (* base 0.6d0 (reduce #'max (mapcar #'length plain)
                                                   :initial-value 1))))
                 (blockh (* line-adv nlines))
                 (ix (%scene-df (first ins))) (iy (%scene-df (second ins)))
                 (hcol (mod (- attach 1) 3))        ; 0 left, 1 centre, 2 right
                 (vrow (floor (- attach 1) 3))      ; 0 top, 1 middle, 2 bottom
                 (x0 (case hcol (1 (- (/ blockw 2d0))) (2 (- blockw)) (t 0d0)))
                 (ytop (case vrow (1 (/ blockh 2d0)) (2 blockh) (t 0d0)))
                 (cosr (cos rot)) (sinr (sin rot))
                 (items '()))
            (loop for spanline in spanlines
                  for li from 0
                  ;; baseline of line LI: the first line's caps touch the top edge
                  for basey = (- ytop base (* li line-adv))
                  do (let ((penx x0))
                       (dolist (sp spanline)
                         (destructuring-bind (text hfac wfac obl aci flags kind num den bar) sp
                           (let* ((sh (* base hfac))
                                  (wf (if (and (realp wfac) (plusp wfac)) wfac 1.0d0))
                                  (saci (and (integerp aci) (>= aci 0) aci)))
                             (if (string= kind "stack")
                                 ;; true stacked-fraction geometry (numerator over denominator)
                                 (when (> sh 1d-9)
                                   (multiple-value-bind (sitems sadv)
                                       (%scene-mtext-stroke-stack host handle entity num den bar
                                                                  ix iy penx basey sh wf saci
                                                                  rot cosr sinr)
                                     (setf items (nconc items sitems))
                                     (incf penx sadv)))
                                 (let* (;; \Q oblique, plus a fixed forward slant for an italic run
                                        (obl-eff (+ (if (realp obl) obl 0.0d0)
                                                    (if (logtest flags 16) 15.0d0 0.0d0)))
                                        (bold (logtest flags 8)))
                                   (when (and (plusp (length text)) (> sh 1d-9))
                                     (let ((ax (+ ix (- (* penx cosr) (* basey sinr))))
                                           (ay (+ iy (* penx sinr) (* basey cosr))))
                                       (setf items
                                             (nconc items
                                                    (%scene-stroke-text-primitives
                                                     host handle entity text ax ay sh rot
                                                     obl-eff wf 0 0 saci bold))))
                                     (incf penx (%stroke-string-advance text sh wf))))))))))
            items))))))

(defun %scene-entity-items (host handle entity)
  "The display item(s) for ENTITY under HANDLE. A block reference expands to its
member strokes: an INSERT at its placement, a DIMENSION at its anonymous *D block
in world coordinates (identity transform). A LEADER draws as its vertex polyline
plus an arrowhead; a MULTILEADER as its leader path, arrowhead and a text box.
Every other entity yields its single display item. A block reference whose block
is missing/empty falls back to the entity's own bounding-box placeholder. NIL when
nothing is drawable."
  (flet ((single ()
           (let ((item (%scene-entity-display-item host handle entity)))
             (and item (list item)))))
    (cond
      ((eq (entity-handle-kind entity) :insert)
       (or (%scene-insert-items host handle entity) (single)))
      ((and (eq (entity-handle-kind entity) :dimension)
            (stringp (%entity-group-value entity 2)))
       (or (%scene-block-items host handle (%entity-group-value entity 2)
                               (lambda (p) p))
           (single)))
      ((eq (entity-handle-kind entity) :text)
       (or (%scene-text-stroke-items host handle entity)   ; SHX style -> glyph strokes
           (let ((item (%scene-text-item host handle entity)))
             (and item (list item)))
           (let ((item (%scene-empty-text-box-item host handle entity)))
             (and item (list item)))            ; empty string -> box placeholder
           (single)))
      ((eq (entity-handle-kind entity) :mtext)
       (or (%scene-mtext-stroke-items host handle entity)   ; SHX style -> glyph strokes
           (let ((item (%scene-mtext-item host handle entity)))
             (and item (list item)))
           (single)))
      ((eq (entity-handle-kind entity) :hatch)
       (or (let ((item (%scene-fill-item host handle entity)))
             (and item (list item)))
           (%scene-hatch-pattern-items host handle entity)
           (single)))
      ((eq (entity-handle-kind entity) :leader)
       (or (%scene-leader-items host handle entity) (single)))
      ((eq (entity-handle-kind entity) :multileader)
       (or (%scene-mleader-items host handle entity) (single)))
      (t (single)))))

(defun cador-scene-display-list (host &optional (drawing (cador-active-drawing host)))
  "The display list of DRAWING's (model) space graphical entities: a list of
  (:POLYLINE HANDLE LAYER ACI CLOSED (X0 Y0 X1 Y1 ...) RGB LWEIGHT DASHES)
in world coordinates, in creation order (back to front). HANDLE is the entity's
creation-order handle as a string (for pick correlation/highlight), LAYER its
layer name, ACI its colour index (256 = BYLAYER, 0 = BYBLOCK), CLOSED whether
the polyline closes, and the sixth element the flat double-float coordinates.
The trailing three fields are the resolved paint style: RGB a (R G B) 0..255
(true colour, else the ACI palette, BYLAYER resolved against the layer record);
LWEIGHT the effective lineweight in 1/100 mm, or -1 for the default width (and
always -1 while LWDISPLAY is off); DASHES a world-unit dash/gap length list, or
NIL for a solid line (linetype 6 resolved through the acad.lin pattern table and
scaled by the entity 48 and global LTSCALE). Appending these after the
coordinate list keeps the historical SIXTH = coordinates contract.
The render peer of HOST-SSGET \"X\"; the whole surface the cadgui canvas needs.
DRAWING defaults to the active one; pass a specific open document's drawing to
render it without making it current (a multi-document GUI renders each window's
own drawing while another document is active).

A block reference (INSERT) is EXPANDED into one item per member stroke, each
transformed by the insert placement and tagged with the INSERT's own handle, so
a block -- and a dimension's anonymous *D block -- draws as its real geometry.
An INSERT that names no (or an empty) block keeps the bounding-box placeholder.
The KIND peer (CADOR-SCENE-ENTITY-KINDS) still reports one entry per ENTITY, so
counts there stay entity-based while the display list carries the strokes."
  (let ((prims '()))
    (dolist (handle (reverse (clautolisp.drawing:drawing-creation-order drawing)))
      (let ((entity (clautolisp.drawing:find-entity drawing handle)))
        (when (and entity
                   (not (entity-handle-deleted-p entity))
                   (main-space-entity-p entity)
                   (clautolisp.drawing:graphical-entity-p entity))
          (dolist (it (%scene-entity-items host (princ-to-string handle) entity))
            (push it prims)))))
    (nreverse prims)))

(defun cador-scene-snap-points (host &optional (drawing (cador-active-drawing host)))
  "The object-snap candidate points of DRAWING's model-space graphical entities,
a list of (TYPE X Y) (TYPE one of :ENDPOINT :MIDPOINT :CENTER :NODE :QUADRANT
:INSERTION), filtered by the current OSMODE. The cadgui canvas snaps the picked
point to the nearest of these within the aperture (cadgui-3 slice 3d). Empty
when OSMODE has no snap bits set or disables snapping (bit 16384). Same
model-space iteration and filtering as CADOR-SCENE-DISPLAY-LIST; the geometry is
the grip model's, re-labelled with snap types (CADOR-ENTITY-SNAP-POINTS)."
  (when drawing
    (let ((osmode (or (ignore-errors
                        (clautolisp.autolisp-host:host-getvar host "OSMODE"))
                      0))
          (snaps '()))
      (when (and (integerp osmode) (plusp osmode) (not (logtest 16384 osmode)))
        (dolist (handle (reverse (clautolisp.drawing:drawing-creation-order drawing)))
          (let ((entity (clautolisp.drawing:find-entity drawing handle)))
            (when (and entity
                       (not (entity-handle-deleted-p entity))
                       (main-space-entity-p entity)
                       (clautolisp.drawing:graphical-entity-p entity))
              (dolist (s (cador-entity-snap-points entity osmode)) (push s snaps))))))
      (nreverse snaps))))

(defparameter *osnap-mode-name-bits*
  '(("end" . 1) ("endp" . 1) ("endpoint" . 1)
    ("mid" . 2) ("midp" . 2) ("midpoint" . 2)
    ("cen" . 4) ("center" . 4) ("centre" . 4)
    ("nod" . 8) ("node" . 8)
    ("qua" . 16) ("quad" . 16) ("quadrant" . 16)
    ("ins" . 64) ("insert" . 64) ("insertion" . 64)
    ("nea" . 512) ("near" . 512) ("nearest" . 512)
    ("int" . 32) ("inter" . 32) ("intersection" . 32))
  "OSNAP-function mode-string token -> OSMODE bit. The DISCRETE snaps cador computes from
the grip model are endpoint 1, midpoint 2, centre 4, node 8, quadrant 16, insertion 64.
Nearest (512) is the nearest point on any curve entity (shared curve-geometry model) and
intersection (32) the nearest crossing of two entities (the IntersectWith solver). The
remaining pick-point-relative modes -- perpendicular (128), tangent (256) and the
extension/parallel tracking snaps -- need a base point and are not yet supported (they
return no candidate).")

(defun %osnap-mode-bits (mode)
  "The OR of the OSMODE bits named in MODE, a string of comma/space-separated osnap mode
names (case-insensitive, leading '_' tolerated). Unknown or not-yet-supported names
contribute 0, so a string of only those yields 0."
  (let ((bits 0)
        (start 0)
        (len (length mode)))
    (flet ((flush (lo hi)
             (when (< lo hi)
               (let ((tok (string-left-trim "_" (subseq mode lo hi))))
                 (let ((cell (assoc tok *osnap-mode-name-bits* :test #'string-equal)))
                   (when cell (setf bits (logior bits (cdr cell)))))))))
      (dotimes (i len)
        (when (member (char mode i) '(#\, #\Space #\Tab))
          (flush start i)
          (setf start (1+ i))))
      (flush start len))
    bits))

(defun %osnap-candidates (host bits &optional (drawing (cador-active-drawing host)))
  "The object-snap (TYPE X Y) candidates of DRAWING's main-space graphical entities whose
TYPE bit is set in BITS -- like CADOR-SCENE-SNAP-POINTS, but filtered by an explicit mask
(the OSNAP function's mode argument) rather than the OSMODE sysvar."
  (when drawing
    (let ((snaps '()))
      (dolist (handle (reverse (clautolisp.drawing:drawing-creation-order drawing)))
        (let ((entity (clautolisp.drawing:find-entity drawing handle)))
          (when (and entity
                     (not (entity-handle-deleted-p entity))
                     (main-space-entity-p entity)
                     (clautolisp.drawing:graphical-entity-p entity))
            (dolist (s (cador-entity-snap-points entity bits)) (push s snaps)))))
      (nreverse snaps))))

(defun %osnap-nearest-curve-point (host point &optional (drawing (cador-active-drawing host)))
  "The point on any main-space CURVE entity of DRAWING nearest POINT (the 'nearest' osnap
mode), as (X Y), or NIL when no curve entity offers one. Uses the shared curve-geometry
model (host-curve-descriptor + curve-closest-point); non-curve entities (TEXT, INSERT, ...)
yield no descriptor and are skipped."
  (when drawing
    (let ((px (first point)) (py (second point))
          (best nil) (best-d nil))
      (dolist (handle (clautolisp.drawing:drawing-creation-order drawing))
        (let ((entity (clautolisp.drawing:find-entity drawing handle)))
          (when (and entity
                     (not (entity-handle-deleted-p entity))
                     (main-space-entity-p entity)
                     (clautolisp.drawing:graphical-entity-p entity))
            (let* ((ename (handle->ename host handle))
                   (curve (ignore-errors
                            (clautolisp.autolisp-host:host-curve-descriptor host ename)))
                   (cp (and curve
                            (ignore-errors
                              (clautolisp.autolisp-host:curve-closest-point curve point)))))
              (when (and cp (first cp) (second cp))
                (let ((d (+ (expt (- (first cp) px) 2) (expt (- (second cp) py) 2))))
                  (when (or (null best-d) (< d best-d))
                    (setf best-d d best (list (first cp) (second cp))))))))))
      best)))

(defun %osnap-nearest-intersection (host point &optional (drawing (cador-active-drawing host)))
  "The intersection of two main-space curve entities of DRAWING nearest POINT (the
'intersection' osnap mode), as (X Y), or NIL when no two entities cross. Reuses the
IntersectWith solver (entity-intersect-with, option 0 = no extension) over each unordered
pair; non-curve entities raise there and are skipped (ignore-errors)."
  (when drawing
    (let* ((px (first point)) (py (second point))
           (entities (loop for h in (clautolisp.drawing:drawing-creation-order drawing)
                           for e = (clautolisp.drawing:find-entity drawing h)
                           when (and e (not (entity-handle-deleted-p e))
                                     (main-space-entity-p e)
                                     (clautolisp.drawing:graphical-entity-p e))
                             collect e))
           (best nil) (best-d nil))
      (loop for (a . rest) on entities do
        (dolist (b rest)
          (let ((flat (ignore-errors (entity-intersect-with host a b 0))))
            (loop for (x y) on flat by #'cdddr
                  while (and (numberp x) (numberp y)) do
                  (let ((d (+ (expt (- x px) 2) (expt (- y py) 2))))
                    (when (or (null best-d) (< d best-d))
                      (setf best-d d best (list x y))))))))
      best)))

;;; The grip-model HOST-OSNAP method the cadgui epic added here is intentionally
;;; NOT defined: cador's own HOST-OSNAP (command-snaps.lisp) is the authoritative
;;; implementation the OSNAP builtin and its vendor-measured tests expect, and a
;;; second method on (CADOR) loaded after it would silently shadow it. The cadgui
;;; canvas does not go through HOST-OSNAP -- it calls CADOR-SCENE-SNAP-POINTS
;;; directly (multidoc.lisp) -- so dropping the override costs the canvas nothing.
;;; The grip-model snap helpers below (%OSNAP-CANDIDATES, %OSNAP-NEAREST-*) remain
;;; for CADOR-SCENE-SNAP-POINTS and a future canvas-side revisit.
;;; See issues/open/deferred-cadgui-port-onto-master-cador.issue.

(defun cador-scene-entity-kinds (host &optional (drawing (cador-active-drawing host)))
  "The ENTITY-HANDLE-KIND (:LINE :LWPOLYLINE :CIRCLE :ARC :POINT ...) of each
model-space graphical entity of DRAWING, in the same order and with the same
filtering as CADOR-SCENE-DISPLAY-LIST. The KIND peer of the display list: the
display item renders every entity as a polyline, so it cannot tell a LINE from an
LWPOLYLINE -- this reports what each displayed entity actually IS, which the GUI and
tests need for commands that change an entity's kind (PEDIT, CONVERTPOLY)."
  (let ((kinds '()))
    (dolist (handle (reverse (clautolisp.drawing:drawing-creation-order drawing)))
      (let ((entity (clautolisp.drawing:find-entity drawing handle)))
        (when (and entity
                   (not (entity-handle-deleted-p entity))
                   (main-space-entity-p entity)
                   (clautolisp.drawing:graphical-entity-p entity))
          (push (entity-handle-kind entity) kinds))))
    (nreverse kinds)))

(defun cador-scene-entity-z-values (host &optional (drawing (cador-active-drawing host)))
  "The Z coordinates of each model-space graphical entity's defining points, one
sublist per entity, in the same order and with the same filtering as
CADOR-SCENE-DISPLAY-LIST. The Z peer of the display list: the display item projects
to XY and drops Z, so it cannot show a change in elevation -- this reports the Z of
every 3D point group (codes 10-18) plus the elevation (group 38), which the GUI and
tests need for commands that change only Z (FLATTEN). An entity whose points are all
2D contributes an empty sublist."
  (let ((rows '()))
    (dolist (handle (reverse (clautolisp.drawing:drawing-creation-order drawing)))
      (let ((entity (clautolisp.drawing:find-entity drawing handle)))
        (when (and entity
                   (not (entity-handle-deleted-p entity))
                   (main-space-entity-p entity)
                   (clautolisp.drawing:graphical-entity-p entity))
          (let ((zs '()))
            (dolist (pair (entity-handle-data entity))
              (when (and (consp pair) (integerp (car pair)) (<= 10 (car pair) 18)
                         (consp (cdr pair)) (= 3 (length (cdr pair))))
                (push (%num (third (cdr pair))) zs)))
            (let ((elev (%entity-group-value entity 38)))
              (when elev (push (%num elev) zs)))
            (push (nreverse zs) rows)))))
    (nreverse rows)))

(defun cador-scene-entity-hatch-patterns (host &optional (drawing (cador-active-drawing host)))
  "The hatch pattern name (DXF group 2) of each model-space graphical entity, one
entry per entity, in the same order and with the same filtering as
CADOR-SCENE-DISPLAY-LIST. The PATTERN peer of the display list: the display item
renders a hatch as its boundary polyline and cannot show the pattern, so this reports
the pattern name of every HATCH (the string cador stored, e.g. \"ANSI31\" or \"SOLID\")
and NIL for any non-HATCH entity -- which the GUI and tests need for commands that
change a hatch's pattern (HATCHEDIT)."
  (let ((names '()))
    (dolist (handle (reverse (clautolisp.drawing:drawing-creation-order drawing)))
      (let ((entity (clautolisp.drawing:find-entity drawing handle)))
        (when (and entity
                   (not (entity-handle-deleted-p entity))
                   (main-space-entity-p entity)
                   (clautolisp.drawing:graphical-entity-p entity))
          (push (when (eq (entity-handle-kind entity) :hatch)
                  (let ((name (%entity-group-value entity 2)))
                    (and (stringp name) name)))
                names))))
    (nreverse names)))

(defun cador-entity-scene-item (host entity)
  "The display-list item (:POLYLINE ...) for a single live graphical ENTITY --
the selection-highlight peer of CADOR-SCENE-DISPLAY-LIST -- or NIL. Same
tessellation, so the shell overdraws the exact same outline, highlighted."
  (when (and entity
             (not (entity-handle-deleted-p entity))
             (clautolisp.drawing:graphical-entity-p entity))
    (%scene-entity-display-item host (clautolisp.drawing:entity-handle-string entity) entity)))

(defun cador-scene-extents (host &optional (drawing (cador-active-drawing host)))
  "(XMIN YMIN XMAX YMAX) of DRAWING's model-space graphical geometry as
double-floats, or NIL when the space is empty. Drives zoom-extents. DRAWING
defaults to the active one; pass a specific open document's drawing to measure
it without making it current."
  (let (xmin ymin xmax ymax)
    (dolist (handle (clautolisp.drawing:drawing-creation-order drawing))
      (let ((entity (clautolisp.drawing:find-entity drawing handle)))
        (when (and entity
                   (not (entity-handle-deleted-p entity))
                   (main-space-entity-p entity)
                   (clautolisp.drawing:graphical-entity-p entity))
          (let ((box (%ss-entity-box host entity)))
            (when box
              (destructuring-bind (x0 y0 x1 y1) box
                (setf xmin (if xmin (min xmin x0) x0)
                      ymin (if ymin (min ymin y0) y0)
                      xmax (if xmax (max xmax x1) x1)
                      ymax (if ymax (max ymax y1) y1))))))))
    (and xmin (list (coerce xmin 'double-float) (coerce ymin 'double-float)
                    (coerce xmax 'double-float) (coerce ymax 'double-float)))))
