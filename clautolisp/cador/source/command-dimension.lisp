;;;; cador dimension + leader commands -- DIMLINEAR / DIMALIGNED / DIMRADIUS /
;;;; DIMDIAMETER / DIMCENTER / DIMANGULAR / DIMORDINATE / LEADER / QLEADER (and the
;;;; shared dimension geometry pipeline) for cador-dimension-leader-suite.issue.
;;;;
;;;; Angular measurement (group 42) is stored in DEGREES here, matching the number
;;;; shown in the dimension text, so cador keeps the invariant "group 42 == the
;;;; value in the text" for every dimension type. (SPEC-UNCERTAIN: a vendor probe
;;;; could confirm whether AutoCAD/BricsCAD store the angular 42 in radians; the
;;;; value round-trips verbatim either way, as 42 is not a DXF degree group.)
;;;;
;;;; A dimension is an associative DIMENSION entity that references an anonymous
;;;; *D<n> block holding its DRAWN representation (extension lines, dimension
;;;; line, arrowhead triangles, measurement text) in world coordinates, as the
;;;; vendors store it. The scene renderer (scene-view.lisp) expands that block,
;;;; so the dimension draws as its real geometry. DIMSTYLE values come straight
;;;; from the DIM* sysvars via %sysvar-value, scaled by DIMSCALE.
;;;;
;;;; Arrowheads are CLOSED LWPOLYLINE triangles (not SOLIDs): cador renders a
;;;; closed lwpolyline as its real outline, a SOLID only as a bounding box, so a
;;;; triangle reads faithfully in the GUI. Measurement text is an MTEXT (cador
;;;; renders text as its box, consistent with every other text entity).

(in-package #:clautolisp.cador)

;;; --- DIMSTYLE value helpers (all scaled by DIMSCALE where geometric) --------

(defun %dim-var (host name default)
  "A DIM* sysvar as a double-float."
  (coerce (%num (%sysvar-value host name default)) 'double-float))

(defun %dim-scale (host) (%dim-var host "DIMSCALE" 1.0d0))
(defun %dim-arrow-size (host) (* (%dim-var host "DIMASZ" 0.18d0) (%dim-scale host)))
(defun %dim-text-height (host) (* (%dim-var host "DIMTXT" 0.18d0) (%dim-scale host)))
(defun %dim-ext-beyond (host) (* (%dim-var host "DIMEXE" 0.18d0) (%dim-scale host)))
(defun %dim-ext-offset (host) (* (%dim-var host "DIMEXO" 0.0625d0) (%dim-scale host)))
(defun %dim-text-gap (host) (* (%dim-var host "DIMGAP" 0.09d0) (%dim-scale host)))

(defun %dim-decimals (host)
  (let ((v (%sysvar-value host "DIMDEC" 4))) (if (integerp v) v 4)))

(defun %dim-suppressed-p (host name)
  "Whether extension line NAME (DIMSE1 / DIMSE2) is suppressed."
  (let ((v (%sysvar-value host name 0))) (and v (not (eql v 0)))))

(defun %dim-format (host measurement)
  "The measurement text: MEASUREMENT to DIMDEC places (fixed)."
  (format nil "~,VF" (%dim-decimals host) (coerce measurement 'double-float)))

(defun %dim-zin (host)
  "The DIMZIN zero-suppression flags as an integer (0 when unset)."
  (let ((v (%sysvar-value host "DIMZIN" 0))) (if (integerp v) v 0)))

(defun %dim-post (host)
  "DIMPOST as a CL string (\"\" when unset), tolerating an autolisp-string value."
  (let ((v (%sysvar-value host "DIMPOST" "")))
    (or (and (stringp v) v)
        (and v (ignore-errors (clautolisp.autolisp-runtime:autolisp-string-value v)))
        "")))

(defun %dim-apply-dimzin (text dimzin)
  "Apply DIMZIN zero suppression to decimal measurement TEXT. Bit 8 drops trailing
zeros (and a then-bare decimal point); bit 4 drops a single leading zero before the
decimal point. The feet-inches bits (1, 2) do not apply to decimal text, and text
with no decimal point is left alone by the trailing-zero rule."
  (let ((s text))
    (when (and (logtest dimzin 8) (find #\. s))
      (setf s (string-right-trim "0" s))
      (setf s (string-right-trim "." s)))
    (when (logtest dimzin 4)
      (cond ((and (>= (length s) 2) (char= (char s 0) #\0) (char= (char s 1) #\.))
             (setf s (subseq s 1)))
            ((and (>= (length s) 3) (char= (char s 0) #\-)
                  (char= (char s 1) #\0) (char= (char s 2) #\.))
             (setf s (concatenate 'string "-" (subseq s 2))))))
    s))

(defun %dim-apply-dimpost (text dimpost)
  "Wrap measurement TEXT with DIMPOST: an empty DIMPOST leaves TEXT; a DIMPOST
containing \"<>\" substitutes TEXT for the \"<>\" (so \"[<>]\" -> \"[12.5]\");
otherwise DIMPOST is appended as a suffix (\"mm\" -> \"12.5mm\")."
  (let ((pos (and dimpost (search "<>" dimpost))))
    (cond ((or (null dimpost) (string= dimpost "")) text)
          (pos (concatenate 'string (subseq dimpost 0 pos) text (subseq dimpost (+ pos 2))))
          (t (concatenate 'string text dimpost)))))

(defun %dim-lunit (host)
  "The DIMLUNIT linear-unit mode: 1 scientific, 2 decimal (default), 3
engineering, 4 architectural, 5 fractional. 6 (Windows desktop) and any other
value are treated as decimal."
  (let ((v (%sysvar-value host "DIMLUNIT" 2))) (if (integerp v) v 2)))

(defun %dim-linear-value-text (host measurement)
  "The measurement text per DIMLUNIT, before DIMPOST. Decimal (2) keeps the
DIMDEC fixed-decimal value with DIMZIN suppression (the long-standing path).
Scientific (1), engineering (3), architectural (4) and fractional (5) use the
shared runtime formatters (number-format.lisp) with DIMDEC as the precision and
DIMZIN applied where those modes honour it -- the same formatters RTOS uses, so
a dimension and (rtos measurement DIMLUNIT DIMDEC) read alike. Engineering and
architectural read MEASUREMENT as inches (1 unit = 1 inch), as RTOS does. The
whole/fraction separator is a space (UNITMODE 0, the dimension-text convention)."
  (let ((m (coerce measurement 'double-float))
        (p (%dim-decimals host))
        (zin (%dim-zin host)))
    (case (%dim-lunit host)
      (1 (clautolisp.autolisp-runtime:%format-scientific-real m p))
      (3 (clautolisp.autolisp-runtime:%format-engineering-real m p 0 zin))
      (4 (clautolisp.autolisp-runtime:%format-architectural-real m p 0 zin))
      (5 (clautolisp.autolisp-runtime:%format-fractional-real m p 0))
      (t (%dim-apply-dimzin (%dim-format host measurement) zin)))))

(defun %dim-linear-text (host measurement)
  "The display text for a linear-unit MEASUREMENT: the DIMLUNIT-mode value
(%dim-linear-value-text -- decimal with DIMDEC/DIMZIN, or the scientific /
engineering / architectural / fractional formatter) with the DIMPOST
prefix/suffix applied. Used by the linear / aligned and ordinate dimension
builders. The angular DIMAUNIT modes are formatted separately (the angular
builder), and DIMPOST/DIMZIN on radial / diametric text is still deferred --
see deferred-cadgui-dimensioning-depth."
  (%dim-apply-dimpost (%dim-linear-value-text host measurement) (%dim-post host)))

(defun %dim-aunit (host)
  "The DIMAUNIT angular-unit mode: 0 decimal degrees (default), 1 degrees/
minutes/seconds, 2 gradians, 3 radians, 4 surveyor. Any other value is treated
as decimal degrees."
  (let ((v (%sysvar-value host "DIMAUNIT" 0))) (if (integerp v) v 0)))

(defun %dim-adec (host)
  "The angular precision: DIMADEC when it is non-negative, else DIMDEC -- the
vendor convention that DIMADEC -1 means 'follow DIMDEC'."
  (let ((v (%sysvar-value host "DIMADEC" -1)))
    (if (and (integerp v) (>= v 0)) v (%dim-decimals host))))

(defun %dim-apost (host)
  "DIMAPOST (the angular prefix/suffix mirroring DIMPOST) as a CL string
(\"\" when unset), tolerating an autolisp-string value."
  (let ((v (%sysvar-value host "DIMAPOST" "")))
    (or (and (stringp v) v)
        (and v (ignore-errors (clautolisp.autolisp-runtime:autolisp-string-value v)))
        "")))

(defun %dim-angular-value-text (host radians)
  "Angular measurement text for the swept angle RADIANS, honouring DIMAUNIT /
DIMADEC / DIMZIN via the shared runtime ANGTOS formatters -- so a dimension and
(angtos angle DIMAUNIT DIMADEC) read alike. Modes: 0 decimal degrees (a %%d
degree-glyph suffix, as the vendor angular dimension shows), 1 deg/min/sec (the
d ' \" form -- DIMZIN does not touch its zero minutes/seconds, matching ANGTOS),
2 gradians (g suffix), 3 radians (r suffix), 4 surveyor (an N/S..E/W bearing).
DIMZIN's decimal bits apply to the decimal modes (0, 2, 3). Mode 4 shares the
runtime surveyor core (%angtos-surveyor-core) so a dimension and (angtos angle 4
DIMADEC) read alike; the West letter follows the locale (%locale-west-letter)
and the BricsCAD zero-east rounding rule the current dialect
(%current-dialect-bricscad-p). The arc UNITMODE comes from the sysvar."
  (let* ((p (%dim-adec host))
         (zin (%dim-zin host))
         (deg (* (rational radians) (/ 180 (rational pi)))))
    (flet ((decimal (x suffix)
             (concatenate 'string
                          (clautolisp.autolisp-runtime:%apply-dimzin-decimal
                           (clautolisp.autolisp-runtime:%ticks-text
                            (clautolisp.autolisp-runtime:%fixed-ticks x p) p)
                           zin)
                          suffix)))
      (case (%dim-aunit host)
        (1 (multiple-value-call #'clautolisp.autolisp-runtime:%angtos-dms-text
             (clautolisp.autolisp-runtime:%angtos-dms-ticks deg p)))
        (2 (decimal (* deg 10/9) "g"))
        (3 (decimal (rational radians) "r"))
        (4 (clautolisp.autolisp-runtime:%angtos-surveyor-core
            radians p
            (let ((u (%sysvar-value host "UNITMODE" 0))) (if (integerp u) u 0))
            (clautolisp.autolisp-runtime:%locale-west-letter)
            (clautolisp.autolisp-runtime:%current-dialect-bricscad-p)))
        (t (decimal deg "%%d"))))))

(defun %dim-angular-text (host radians)
  "The display text for an angular MEASUREMENT (swept angle RADIANS): the
DIMAUNIT-mode value (%dim-angular-value-text) with the DIMAPOST prefix/suffix
applied. The angular companion of %dim-linear-text."
  (%dim-apply-dimpost (%dim-angular-value-text host radians) (%dim-apost host)))

(defun %dim-radial-text (host measurement prefix)
  "The display text for a radial / diametric MEASUREMENT: the DIMLUNIT-mode
value (DIMDEC / DIMZIN, via %dim-linear-value-text) with the automatic PREFIX
(\"R\" for a radius, the %%c diameter glyph for a diameter) and DIMPOST applied
as AutoCAD composes them. DIMPOST interacts with the automatic prefix in two
distinct ways:
  - DIMPOST with no \"<>\" (a plain suffix): the automatic prefix is KEPT and
    DIMPOST is appended -- R 12.5 under DIMPOST \"mm\" reads \"R12.5mm\".
  - DIMPOST containing \"<>\": the automatic prefix is SUPPRESSED and the
    measurement replaces \"<>\" -- DIMPOST \"[<>]\" reads \"[12.5]\" (not
    \"R[12.5]\"); the \"<>\" form takes full control of the text.
So the prefix is applied inside the suffix-wrap, but dropped when DIMPOST
substitutes. (%%c and the number are unchanged across either path.)"
  ;; Vendor: AutoCAD 2022, probe-dimpost-radial
  ;; (probe-results/autocad/ms-windows/20261221T204312Z): DIMRADIUS / DIMDIAMETER
  ;; of a radius-12.5 circle at DIMLUNIT 2 / DIMDEC 1 under DIMPOST "" -> "R12,5",
  ;; "mm" -> "R12,5mm", "<>" -> "12,5", "[<>]" -> "[12,5]", "pre<>post" ->
  ;; "pre12,5post" (and the diameter glyph behaves the same). BricsCAD
  ;; confirmation folds in from the probe:suite capture.
  (let ((value (%dim-linear-value-text host measurement))
        (dp (%dim-post host)))
    (if (and dp (search "<>" dp))
        (%dim-apply-dimpost value dp)
        (%dim-apply-dimpost (concatenate 'string prefix value) dp))))

;;; --- geometry primitives, as DXF alists owned by the dimension block --------

(defun %dim-line-member (a b layer)
  "A LINE member from 2D point A to 2D point B."
  (list (cons 0 "LINE") (cons 8 layer)
        (cons 10 (list (first a) (second a) 0.0d0))
        (cons 11 (list (first b) (second b) 0.0d0))))

(defun %dim-arrowhead-member (host tip dir layer)
  "A CLOSED LWPOLYLINE triangle arrowhead of length DIMASZ, tip at 2D point TIP,
pointing along unit 2D vector DIR (the direction the arrow points INTO). The base
straddles the shaft at width DIMASZ/3."
  (let* ((asz (%dim-arrow-size host))
         (back (list (- (first tip) (* asz (first dir)))
                     (- (second tip) (* asz (second dir)))))
         (perp (list (- (second dir)) (first dir)))
         (half (/ asz 6.0d0))
         (c1 (list (+ (first back) (* half (first perp)))
                   (+ (second back) (* half (second perp)))))
         (c2 (list (- (first back) (* half (first perp)))
                   (- (second back) (* half (second perp))))))
    (list (cons 0 "LWPOLYLINE") (cons 100 "AcDbEntity") (cons 100 "AcDbPolyline")
          (cons 8 layer) (cons 90 3) (cons 70 1)
          (cons 10 (list (first tip) (second tip)))
          (cons 10 (list (first c1) (second c1)))
          (cons 10 (list (first c2) (second c2))))))

(defun %dim-text-member (host pos string layer)
  "An MTEXT member of the measurement STRING, bottom-left near 2D point POS."
  (list (cons 0 "MTEXT") (cons 100 "AcDbEntity") (cons 100 "AcDbMText")
        (cons 8 layer)
        (cons 10 (list (first pos) (second pos) 0.0d0))
        (cons 40 (%dim-text-height host))
        (cons 1 string)))

(defun %dim-arc-member (center radius a0 a1 layer)
  "An ARC member, centre 2D CENTER, RADIUS, from angle A0 to A1 (RADIANS, CCW --
cador stores arc groups 50/51 in radians internally)."
  (list (cons 0 "ARC") (cons 8 layer)
        (cons 10 (list (first center) (second center) 0.0d0))
        (cons 40 radius)
        (cons 50 a0) (cons 51 a1)))

;;; --- anonymous *D block builder ---------------------------------------------

(defun %allocate-dimension-block-name (host)
  "A fresh unused *D<n> anonymous dimension-block name."
  (loop for n from 1
        for name = (format nil "*D~D" n)
        unless (cador-find-table-record host :block-record name)
          return name))

(defun %make-dimension-block (host members)
  "Create a fresh anonymous *D block holding MEMBERS (each a DXF alist), in world
coordinates, and return its name."
  (let* ((name (%allocate-dimension-block-name host))
         (header (list (cons 0 "BLOCK") (cons 2 name) (cons 70 1)
                       (cons 10 (list 0.0d0 0.0d0 0.0d0)))))
    (cador-add-table-record
     host (make-symbol-table-record :kind :block-record :name name :data header))
    (clautolisp.drawing:add-block (cador-active-drawing host) name header)
    (dolist (data members) (%host-add-entity host data 'command name))
    name))

;;; --- the DIMENSION entity ---------------------------------------------------

(defun %dimension-layer-name (host)
  "The layer a NEW dimension is placed on: the DIMLAYER sysvar when it names an actual
layer (AutoCAD / BricsCAD DIMLAYER), otherwise the current layer (CLAYER). DIMLAYER's
default \"use current\" and the reset spellings \".\" / \"\" all mean the current layer.
A named layer that does not yet exist is created, as the vendors do. DIM's Layer option
and (setvar \"DIMLAYER\" ...) set it; every dimension builder reads it, so a dimension
goes to DIMLAYER whichever command created it."
  (let* ((cell (ignore-errors (cador-sysvar host "DIMLAYER")))
         (v (and cell (sysvar-cell-value cell)))
         (name (and (stringp v) v)))
    (if (and name
             (not (string= name ""))
             (not (string-equal name "."))
             (not (string-equal name "use current")))
        (%ensure-layer host name)
        (%current-layer-name host))))

(defun %make-dimension-entity (host block-name defpoint textpos type subclass
                               measurement user-text &optional (extra '()))
  "Create the DIMENSION entity referencing BLOCK-NAME. DEFPOINT is group 10 (its
meaning is per-subtype: the dimension-line location for linear / aligned, the
centre for a radius, the point opposite the first for a diameter, the dimension-
arc location for a 3-point angular, the UCS origin for an ordinate -- the
Autodesk DXF DIMENSION contract). TEXTPOS is group 11, the text midpoint. TYPE is
the group-70 base type (0 linear/rotated, 1 aligned, 2 angular-2-line, 3 diameter,
4 radius, 5 angular-3-point/arc, 6 ordinate) -- the +32 block-reference bit is
added here. SUBCLASS is the AcDb*Dimension subclass marker string. MEASUREMENT
goes to group 42, USER-TEXT (or \"\") to group 1.

EXTRA is a list of (CODE . VALUE) additional definition groups. A VALUE that is a
2D point is appended as a WCS definition point (CODE x y 0.0); a VALUE that is a
real number is appended as a scalar group (CODE . double) -- the rotated-dimension
angle groups 50 (rotation) and 52 (oblique), whose entget units are RADIANS
(measured on AutoCAD 2022 and BricsCAD V26, probe-dimdefpoints: a horizontal
DIMLINEAR gives 50=0, a vertical one 50=1.5708=pi/2; 52=0 with no oblique). The
point groups are the per-subtype definition points the DXF form carries besides 10
and 11 -- 13/14 the extension-line / ray origins (linear, aligned, angular,
ordinate) or the arc endpoints (AcDbArcDimension), 15 the point on the curve
(radius / diameter), the angle vertex (3-point angular), the arc centre
(AcDbArcDimension) or the chord point (AcDbRadialDimensionLarge jogged), 13 also
the centre override of a jogged dimension. 13/14 on a linear/aligned dimension are
what DIMCONTINUE / DIMBASELINE read to extend a chain (the chain base is selected
by group-70 type, not merely by carrying 13/14, so angular / ordinate dimensions
that also carry 13/14 are not mistaken for a linear base)."
  (let ((entity
          (%command-entity
           host
           (append
            (list (cons 0 "DIMENSION") (cons 100 "AcDbEntity")
                  (cons 8 (%dimension-layer-name host))
                  (cons 2 block-name)
                  (cons 10 (list (first defpoint) (second defpoint) 0.0d0))
                  (cons 11 (list (first textpos) (second textpos) 0.0d0))
                  (cons 70 (logior type 32))
                  (cons 1 (or user-text ""))
                  (cons 3 (let ((s (%sysvar-value host "DIMSTYLE" "Standard")))
                            (if (stringp s) s "Standard")))
                  (cons 42 (coerce measurement 'double-float))
                  (cons 100 "AcDbDimension")
                  (cons 100 subclass))
            (loop for (code . val) in extra
                  when val
                    collect (if (realp val)
                                ;; a scalar group (e.g. 50 rotation / 52 oblique, radians)
                                (cons code (coerce val 'double-float))
                                ;; a 2D definition point
                                (cons code (list (first val) (second val) 0.0d0))))))))
    ;; automatic draw-time override capture (deferred-dimstyle-command): record on
    ;; the new dimension the scalar DIM* vars that differ from its named style's
    ;; STORED values, as AutoCAD does. A style with no stored values (the default
    ;; unsaved Standard) captures nothing.
    (%capture-dimension-overrides host entity)
    entity))

;;; --- linear / aligned dimension geometry ------------------------------------

(defun %linear-dimension-members (host a1 a2 dl1 dl2 text)
  "Assemble the block members of a linear / aligned dimension whose extension-line
origins are A1 / A2 and whose dimension line runs DL1 -> DL2 (all 2D), with the
measurement string TEXT. Returns (values MEMBERS MID TPOS): the member DXF-alist
list in draw order, the dimension-line midpoint (group 10 for linear) and the text
midpoint DIMGAP above it (group 11). Shared by %build-linear-dimension and
%reposition-linear-dimension (DIMSPACE) so both draw identical geometry."
  (let ((layer (%dimension-layer-name host))
        (exo (%dim-ext-offset host))
        (exe (%dim-ext-beyond host))
        (gap (%dim-text-gap host))
        (members '())
        (ddx (- (first dl2) (first dl1)))
        (ddy (- (second dl2) (second dl1))))
    (let* ((dlen (max 1d-9 (sqrt (+ (* ddx ddx) (* ddy ddy)))))
           (ux (/ ddx dlen)) (uy (/ ddy dlen)))
      ;; extension lines: offset DIMEXO from the origin, extended DIMEXE beyond the
      ;; dimension line, unless DIMSE1 / DIMSE2 suppress them.
      (flet ((ext-line (origin dl suppressed)
               (unless suppressed
                 (let* ((ex (- (first dl) (first origin)))
                        (ey (- (second dl) (second origin)))
                        (elen (max 1d-9 (sqrt (+ (* ex ex) (* ey ey)))))
                        (vx (/ ex elen)) (vy (/ ey elen)))
                   (push (%dim-line-member
                          (list (+ (first origin) (* exo vx)) (+ (second origin) (* exo vy)))
                          (list (+ (first dl) (* exe vx)) (+ (second dl) (* exe vy)))
                          layer)
                         members)))))
        (ext-line a1 dl1 (%dim-suppressed-p host "DIMSE1"))
        (ext-line a2 dl2 (%dim-suppressed-p host "DIMSE2")))
      (push (%dim-line-member dl1 dl2 layer) members)     ; the dimension line
      (push (%dim-arrowhead-member host dl1 (list ux uy) layer) members)
      (push (%dim-arrowhead-member host dl2 (list (- ux) (- uy)) layer) members)
      (let* ((mid (list (/ (+ (first dl1) (first dl2)) 2.0d0)
                        (/ (+ (second dl1) (second dl2)) 2.0d0)))
             (nx (- uy)) (ny ux)                           ; normal to the line
             (tpos (list (+ (first mid) (* gap nx)) (+ (second mid) (* gap ny)))))
        (push (%dim-text-member host tpos text layer) members)
        (values (nreverse members) mid tpos)))))

(defun %linear-dimension-geometry (p1 p2 p3 aligned-p rotation)
  "The geometry half of a linear / aligned / rotated dimension between extension-line
origins P1 and P2 with the dimension line through P3 (all 2D):
(values A1 A2 DL1 DL2 MEASUREMENT) -- the two extension origins, the two dimension-line
endpoints, and the measured distance. ALIGNED-P makes the line parallel to P1-P2;
otherwise ROTATION (radians) forces the line angle (0 horizontal, pi/2 vertical, NIL =
the automatic horizontal/vertical choice by placement). Shared by %build-linear-
dimension (creation) and %regen-linear-dimension (regeneration)."
  (cond
    (aligned-p
     ;; parallel to P1-P2, offset to pass through P3
     (let* ((dx (- (first p2) (first p1))) (dy (- (second p2) (second p1)))
            (len (max 1d-9 (sqrt (+ (* dx dx) (* dy dy)))))
            (ux (/ dx len)) (uy (/ dy len))     ; unit along P1-P2
            (nx (- uy)) (ny ux)                 ; unit normal
            ;; signed offset of P3 from the P1-P2 line, along the normal
            (off (+ (* (- (first p3) (first p1)) nx)
                    (* (- (second p3) (second p1)) ny))))
       (values p1 p2
               (list (+ (first p1) (* off nx)) (+ (second p1) (* off ny)))
               (list (+ (first p2) (* off nx)) (+ (second p2) (* off ny)))
               len)))
    (rotation
     ;; rotated: dimension line at angle ROTATION through P3; the measurement is the
     ;; projection of P1->P2 onto that direction (horizontal = 0, vertical = pi/2 are
     ;; special cases). Each extension origin drops onto the line.
     (let ((ux (cos rotation)) (uy (sin rotation)))
       (flet ((foot (p)
                (let ((s (+ (* (- (first p) (first p3)) ux)
                            (* (- (second p) (second p3)) uy))))
                  (list (+ (first p3) (* s ux)) (+ (second p3) (* s uy))))))
         (values p1 p2 (foot p1) (foot p2)
                 (abs (+ (* (- (first p2) (first p1)) ux)
                         (* (- (second p2) (second p1)) uy)))))))
    (t
     ;; linear: horizontal or vertical, chosen by the placement point
     (let ((mx (/ (+ (first p1) (first p2)) 2.0d0))
           (my (/ (+ (second p1) (second p2)) 2.0d0)))
       (if (>= (abs (- (second p3) my)) (abs (- (first p3) mx)))
           ;; horizontal: dimension line at y = P3.y, measures the X extent
           (let ((dly (second p3)))
             (values p1 p2
                     (list (first p1) dly) (list (first p2) dly)
                     (abs (- (first p2) (first p1)))))
           ;; vertical: dimension line at x = P3.x, measures the Y extent
           (let ((dlx (first p3)))
             (values p1 p2
                     (list dlx (second p1)) (list dlx (second p2))
                     (abs (- (second p2) (second p1))))))))))

(defun %build-linear-dimension (host p1 p2 p3 aligned-p &optional rotation)
  "Build a linear (ALIGNED-P nil) or aligned (ALIGNED-P t) dimension between
extension-line origins P1 and P2 with the dimension line through P3 (all 2D).
A linear dimension is horizontal or vertical, chosen by whether P3 is offset from
the P1-P2 midpoint more vertically (horizontal dim) or horizontally (vertical
dim). An aligned dimension's line is parallel to P1-P2 through P3.

ROTATION (radians, linear case only, ignored when ALIGNED-P) forces the dimension
line to that angle through P3 and measures the projection of P1->P2 onto it -- the
DIMLINEAR Rotated case; horizontal is ROTATION 0 and vertical pi/2, both special
cases of it. NIL keeps the automatic horizontal/vertical choice by placement."
  (multiple-value-bind (a1 a2 dl1 dl2 measurement)
      (%linear-dimension-geometry p1 p2 p3 aligned-p rotation)
    (multiple-value-bind (members mid tpos)
        (%linear-dimension-members host a1 a2 dl1 dl2 (%dim-linear-text host measurement))
      (let ((block (%make-dimension-block host members))
            (ddx (- (first dl2) (first dl1)))
            (ddy (- (second dl2) (second dl1))))
        (let* ((dlen (max 1d-9 (sqrt (+ (* ddx ddx) (* ddy ddy)))))
               (ux (/ ddx dlen)) (uy (/ ddy dlen)))
          ;; Vendor: a rotated dimension (AcDbRotatedDimension, not the aligned
          ;; AcDbAlignedDimension) also carries group 50 the dimension-line
          ;; rotation and group 52 the oblique angle, both in RADIANS in the
          ;; entget form -- horizontal DIMLINEAR 50=0, vertical 50=pi/2, 52=0
          ;; with no oblique (measured identically on AutoCAD 2022 and BricsCAD
          ;; V26, probe-dimdefpoints). An aligned dimension carries no rotation.
          ;; (Group 10 stays the dimension-line midpoint: both vendors instead
          ;; put it at the second extension point, but %dim-chain-params recovers
          ;; a chain base's orientation from group 10 vs the extension-origin
          ;; midpoint, so the midpoint spelling is kept -- a representational
          ;; difference, not a geometry or measurement one.)
          (let ((dim (%make-dimension-entity host block mid tpos (if aligned-p 1 0)
                                             (if aligned-p "AcDbAlignedDimension"
                                                 "AcDbRotatedDimension")
                                             measurement ""
                                             (if aligned-p
                                                 (list (cons 13 a1) (cons 14 a2))
                                                 (list (cons 13 a1) (cons 14 a2)
                                                       (cons 50 (mod (atan uy ux) pi))
                                                       (cons 52 0.0d0))))))
            ;; associate the two extension origins with whatever objects they were
            ;; snapped to, so DIMREGEN re-derives them from the live geometry
            (%dim-associate-points host dim (list (cons 13 a1) (cons 14 a2))
                                   (if aligned-p :aligned :linear))
            dim))))))

(defun %cmd-dimlinear (host tokens)
  "DIMLINEAR: first extension-line origin, second extension-line origin, then the
dimension-line location -> a horizontal or vertical linear DIMENSION."
  (let ((p1 (%command-token-point (first tokens))))
    (unless p1 (return-from %cmd-dimlinear tokens))
    (pop tokens)
    (let ((p2 (%command-token-point (first tokens))))
      (unless p2 (return-from %cmd-dimlinear tokens))
      (pop tokens)
      (let ((p3 (%command-token-point (first tokens))))
        (unless p3 (return-from %cmd-dimlinear tokens))
        (pop tokens)
        (%build-linear-dimension host (%xy p1) (%xy p2) (%xy p3) nil))))
  tokens)

(defun %cmd-dimaligned (host tokens)
  "DIMALIGNED: first extension-line origin, second extension-line origin, then the
dimension-line location -> a DIMENSION parallel to the two origins."
  (let ((p1 (%command-token-point (first tokens))))
    (unless p1 (return-from %cmd-dimaligned tokens))
    (pop tokens)
    (let ((p2 (%command-token-point (first tokens))))
      (unless p2 (return-from %cmd-dimaligned tokens))
      (pop tokens)
      (let ((p3 (%command-token-point (first tokens))))
        (unless p3 (return-from %cmd-dimaligned tokens))
        (pop tokens)
        (%build-linear-dimension host (%xy p1) (%xy p2) (%xy p3) t))))
  tokens)

;;; --- radial dimensions: DIMRADIUS / DIMDIAMETER -----------------------------

(defun %dim-circle-center-radius (entity)
  "(values CENTER-2D RADIUS) for a CIRCLE or ARC ENTITY, or NIL for anything else."
  (when (member (entity-handle-kind entity) '(:circle :arc))
    (let ((c (%entity-group-value entity 10)) (r (%entity-group-value entity 40)))
      (when (and c (realp r)) (values (%xy c) (%num r))))))

;;; --- dimension associativity (deferred-cadgui-dimension-associativity) --------
;;; A dimension created from a picked object records that object's handle, so DIMREGEN
;;; recomputes the dimension from the object's LIVE geometry (true associativity) rather
;;; than only from the dimension's own stored defpoints. Session-scoped for now; the
;;; AcDbDimAssoc DXF object and automatic recompute-on-move are later slices.

(defun %dim-entity-handle (entity)
  "The stable handle of a cador ENTITY object, or NIL."
  (and entity (clautolisp.drawing:entity-handle-id entity)))

;;; Persistence. The association map (cador-dimension-associations) is session-scoped, so an
;;; association would be lost on save / reopen. To persist it, each associative dimension
;;; mirrors its own record onto its entity as XData under +dim-assoc-appid+, which rides the
;;; existing entity serialisation through DXF and (via libredwg) DWG unchanged. On open,
;;; %dim-restore-associations rebuilds the map from that XData. It is a clautolisp extension,
;;; NOT a vendor AcDbDimAssoc object -- hence the CLAL_ namespace.

(defparameter +dim-assoc-appid+ "CLAL_DIMASSOC"
  "XData application id under which an associative dimension persists its association record.")

(defun %dim-association->xdata-pairs (assoc)
  "Serialise an association plist (:kind K [:defining (H...)] [:point-refs ((GROUP H ROLE)...)])
to the flat XData pair list persisted under +dim-assoc-appid+: the kind and role keywords and
the handles (already hex strings) as 1000 strings, defpoint groups as 1070 ints, with DEF /
PTS markers separating the two association shapes."
  (let ((out (list (cons 1000 (string (getf assoc :kind))))))
    (let ((defs (getf assoc :defining)))
      (when defs
        (push (cons 1000 "DEF") out)
        (dolist (h defs) (push (cons 1000 (princ-to-string h)) out))))
    (let ((refs (getf assoc :point-refs)))
      (when refs
        (push (cons 1000 "PTS") out)
        (dolist (r refs)
          (destructuring-bind (group handle role) r
            (push (cons 1070 group) out)
            (push (cons 1000 (princ-to-string handle)) out)
            (push (cons 1000 (string role)) out)))))
    (nreverse out)))

(defun %dim-xdata-pairs->association (pairs)
  "Inverse of %dim-association->xdata-pairs: parse persisted XData PAIRS back to an association
plist, or NIL when they are not a well-formed record."
  (when (and (consp pairs) (consp (first pairs))
             (eql 1000 (%group-code-integer (car (first pairs)))) (stringp (cdr (first pairs))))
    (let ((kind (intern (string-upcase (cdr (first pairs))) :keyword))
          (defining '()) (pts '()) (mode nil))
      (dolist (p (rest pairs))
        (let ((code (%group-code-integer (car p))) (val (cdr p)))
          (cond ((and (eql code 1000) (equal val "DEF")) (setf mode :def))
                ((and (eql code 1000) (equal val "PTS")) (setf mode :pts))
                ((eq mode :def) (when (eql code 1000) (push val defining)))
                ((eq mode :pts) (push p pts)))))
      (let ((point-refs '()))
        (loop for (gp hp rp) on (nreverse pts) by #'cdddr
              when (and gp hp rp
                        (eql 1070 (%group-code-integer (car gp)))
                        (stringp (cdr hp)) (stringp (cdr rp)))
                do (push (list (round (cdr gp)) (cdr hp)
                               (intern (string-upcase (cdr rp)) :keyword))
                         point-refs))
        (let ((result (list :kind kind)))
          (when defining (setf result (append result (list :defining (nreverse defining)))))
          (when point-refs (setf result (append result (list :point-refs (nreverse point-refs)))))
          result)))))

(defun %dim-persist-association (host dim-entity assoc)
  "Mirror ASSOC onto DIM-ENTITY's +dim-assoc-appid+ XData so it survives save / load (the
runtime map is session-scoped). Registers the appid first. Returns DIM-ENTITY."
  (ignore-errors (host-regapp host +dim-assoc-appid+))
  (%entity-set-xdata-app dim-entity +dim-assoc-appid+ (%dim-association->xdata-pairs assoc))
  dim-entity)

(defun %dim-restore-associations (host key drawing)
  "After DRAWING is opened as document KEY, rebuild KEY's dimension-association map from the
+dim-assoc-appid+ XData persisted on each dimension (the session map is otherwise empty on
open). Returns the number of associations restored."
  (let ((session (cador-document-session host key)) (n 0))
    (maphash (lambda (dh entity)
               (declare (ignore dh))
               (when (and entity (eq (entity-handle-kind entity) :dimension))
                 (let ((pairs (%entity-xdata-app-pairs entity +dim-assoc-appid+)))
                   (when pairs
                     (let ((assoc (%dim-xdata-pairs->association pairs)))
                       (when assoc
                         (setf (gethash (%dim-entity-handle entity)
                                        (doc-session-dimension-associations session))
                               assoc)
                         (incf n)))))))
             (clautolisp.drawing:drawing-entities drawing))
    n))

(defun %dim-associate (host dim-entity defining-entities kind)
  "Record that DIM-ENTITY is an associative dimension of association KIND defined by
DEFINING-ENTITIES (a list of entity objects), so DIMREGEN recomputes it from their live
geometry. Recorded only when DIMASSOC = 2 (the associative level); DIMASSOC 0 / 1 record
nothing. Returns DIM-ENTITY."
  (let ((assoc (let ((v (%sysvar-value host "DIMASSOC" 2))) (if (realp v) v 2))))
    (when (and dim-entity (>= assoc 2))
      (let ((dh (%dim-entity-handle dim-entity))
            (defs (remove nil (mapcar #'%dim-entity-handle defining-entities))))
        (when (and dh defs)
          (let ((record (list :kind kind :defining defs)))
            (setf (gethash dh (cador-dimension-associations host)) record)
            (%dim-persist-association host dim-entity record))))))
  dim-entity)

(defun %dim-associated-defining-entity (host dim-entity)
  "The first live defining entity recorded for DIM-ENTITY, or NIL when there is no
association or the entity is gone / deleted. The hook true associativity uses to recompute
a dimension from its live defining geometry (the radius / diameter / arc families, which
associate a whole object rather than per-defpoint)."
  (let* ((dh (%dim-entity-handle dim-entity))
         (assoc (and dh (gethash dh (cador-dimension-associations host)))))
    (when assoc
      (let* ((h (first (getf assoc :defining)))
             (e (and h (cador-find-entity-by-handle host h))))
        (and e (not (entity-handle-deleted-p e)) e)))))

;;; Osnap back-resolution for the point-picking families (linear / aligned / ordinate /
;;; angular). cador's point commands carry no osnap provenance, so a dimension's defining
;;; point is associated by COINCIDENCE: at creation each picked point that lands on a model
;;; object's definition point (a line end, a circle / arc centre, an arc end) records that
;;; object + role; DIMREGEN re-derives the defpoint from the live object. A role is a
;;; geometry cue re-evaluated the same way at creation and regen, so it tracks the object.

(defun %dim-definition-points (entity)
  "The (ROLE . 2D-POINT) definition points ENTITY offers for osnap back-resolution -- the
geometry a dimension's extension origin is typically snapped to. LINE ends, CIRCLE / ARC
centre, ARC ends, a POINT; NIL for anything else."
  (case (entity-handle-kind entity)
    (:line (let ((a (%entity-group-value entity 10)) (b (%entity-group-value entity 11)))
             (append (and (consp a) (list (cons :line-start (%xy a))))
                     (and (consp b) (list (cons :line-end (%xy b)))))))
    (:circle (let ((c (%entity-group-value entity 10)))
               (and (consp c) (list (cons :center (%xy c))))))
    (:arc (multiple-value-bind (center radius) (%dim-circle-center-radius entity)
            (multiple-value-bind (a0 a1) (%entity-arc-angles entity)
              (when center
                (append (list (cons :center center))
                        (and a0 (list (cons :arc-start
                                            (%v+ center (list (* radius (cos a0))
                                                              (* radius (sin a0)))))
                                      (cons :arc-end
                                            (%v+ center (list (* radius (cos a1))
                                                              (* radius (sin a1))))))))))) )
    (:point (let ((p (%entity-group-value entity 10)))
              (and (consp p) (list (cons :point (%xy p))))))
    (t nil)))

(defun %dim-eval-point-role (host handle role)
  "The current 2D point of definition ROLE on the live object HANDLE, or NIL when the object
is gone / deleted / no longer offers that role. Inverse of %dim-definition-points."
  (let ((e (and handle (cador-find-entity-by-handle host handle))))
    (when (and e (not (entity-handle-deleted-p e)))
      (cdr (assoc role (%dim-definition-points e))))))

(defun %dim-resolve-point (host point &optional (tol 1.0d-6))
  "Resolve 2D POINT to (values HANDLE ROLE): a model object offering a definition point
coincident with POINT within TOL, nearest wins. NIL when none -- the point was free, so the
dimension is not associated at that defpoint."
  (let ((best nil) (best-d nil) (best-role nil))
    (dolist (e (%selectable-entities host))
      (dolist (rp (%dim-definition-points e))
        (let ((d (%vlen (%v- point (cdr rp)))))
          (when (and (< d tol) (or (null best-d) (< d best-d)))
            (setf best (%dim-entity-handle e) best-d d best-role (car rp))))))
    (when best (values best best-role))))

(defun %dim-associate-points (host dim-entity group-points kind)
  "Record per-defpoint osnap associations for a point-picking dimension DIM-ENTITY:
GROUP-POINTS is ((DEFPOINT-GROUP . 2D-POINT) ...); each point that resolves to a coincident
model object (%dim-resolve-point) is stored as (GROUP HANDLE ROLE). Recorded only when
DIMASSOC = 2 and at least one point resolved. Returns DIM-ENTITY."
  (let ((assoc (let ((v (%sysvar-value host "DIMASSOC" 2))) (if (realp v) v 2))))
    (when (and dim-entity (>= assoc 2))
      (let ((dh (%dim-entity-handle dim-entity)) (refs '()))
        (dolist (gp group-points)
          (multiple-value-bind (handle role) (%dim-resolve-point host (cdr gp))
            (when handle (push (list (car gp) handle role) refs))))
        (when (and dh refs)
          (let ((record (list :kind kind :point-refs (nreverse refs))))
            (setf (gethash dh (cador-dimension-associations host)) record)
            (%dim-persist-association host dim-entity record))))))
  dim-entity)

(defun %dim-apply-point-associativity (host entity)
  "Pre-regen step for a point-picking dimension: override each associated stored defpoint
with the point re-derived from its live defining object (osnap back-resolution), so the
measurement follows the moved geometry. A ref whose object is gone / deleted leaves the
stored defpoint untouched (the non-associative fallback). No-op when ENTITY carries no
:point-refs (the radius / diameter / arc families associate differently). Returns ENTITY."
  (let ((assoc (gethash (%dim-entity-handle entity) (cador-dimension-associations host))))
    (dolist (ref (getf assoc :point-refs))
      (destructuring-bind (group handle role) ref
        (let ((p (%dim-eval-point-role host handle role)))
          (when p (%entity-set-group entity group (list (first p) (second p) 0.0d0))))))
    entity))

;;; Automatic recompute: when a defining object is modified in place (MOVE / ROTATE /
;;; SCALE / STRETCH / ALIGN, or an entmod / property / grip edit), the dimensions that
;;; depend on it recompute without an explicit DIMREGEN. The mutation sites call
;;; cador-notify-objects-modified (model.lisp), which runs the hook below.

(defvar *dim-regen-in-progress* nil
  "Guards %dim-regen-dependents against re-entering through the dimension's own block /
defpoint mutations while it is regenerating.")

(defun %dim-dependents-of-handles (host handles)
  "The live DIMENSION entities associated with any handle in HANDLES, across BOTH
association shapes: the point-picking families (linear / aligned / ordinate / angular),
referenced per-defpoint via :point-refs, and the radius / diameter / arc families,
referenced whole-object via :defining. Both are returned because the object-modified hook
now runs from a POST-COMMIT flush (with-deferred-object-modifications), where the :defining
families' destructive *D block rebuild is a standalone operation and no longer corrupts the
dimension mid-transform. See deferred-cadgui-dimension-associativity-followups item 1."
  (let ((wanted handles) (result '()))
    (maphash (lambda (dh assoc)
               (let ((refs (append (mapcar #'second (getf assoc :point-refs))
                                   (getf assoc :defining))))
                 (when (intersection wanted refs :test #'equal)
                   (let ((e (cador-find-entity-by-handle host dh)))
                     (when (and e (not (entity-handle-deleted-p e)))
                       (push e result))))))
             (cador-dimension-associations host))
    result))

(defun %dim-regen-dependents (host handles)
  "Regenerate every dimension associated with any object in HANDLES (a list of handle-ids),
so a moved / modified object updates its dimensions without an explicit DIMREGEN. Honours
DIMASSOC (>= 2) and is guarded against re-entrancy from the regen's own entity mutations."
  (unless *dim-regen-in-progress*
    (let ((assoc (let ((v (%sysvar-value host "DIMASSOC" 2))) (if (realp v) v 2))))
      (when (>= assoc 2)
        (let ((*dim-regen-in-progress* t))
          (dolist (dim (%dim-dependents-of-handles host handles))
            (ignore-errors (%regen-dimension host dim)))))))
  (values))

;; Wire the mutation sites to this module's recompute without a forward reference.
(setf *cador-object-modified-hook* '%dim-regen-dependents)

(defun %radial-dimension-members (host center radius leader diameter-p text)
  "The block members + entity defining data of a radius (DIAMETER-P nil) / diameter (t)
dimension on a circle of 2D CENTER and RADIUS, text at 2D LEADER, measurement string
TEXT. Returns (values MEMBERS DEFPOINT TPOS P1 EXTRA): the member DXF-alist list, the
group-10 definition point (the centre for radius, the opposite arc point for diameter),
the group-11 text position, the arc point P1 (group 15), and the EXTRA group list for
%make-dimension-entity. Shared by %build-radial-dimension (creation) and
%regen-radial-dimension (regeneration)."
  (let* ((layer (%dimension-layer-name host))
         (u (let ((d (%v- leader center)))
              (if (< (%vlen d) 1d-9) (list 1.0d0 0.0d0) (%vunit d))))
         (p1 (%v+ center (%v* radius u)))               ; arc point toward the leader
         (gap (%dim-text-gap host))
         (nrm (list (- (second u)) (first u)))
         (tpos (%v+ leader (%v* gap nrm)))
         (members '()))
    (if diameter-p
        (let ((p2 (%v- center (%v* radius u))))
          (push (%dim-line-member p2 p1 layer) members)            ; the diameter line
          (push (%dim-arrowhead-member host p1 u layer) members)   ; arrow out to p1
          (push (%dim-arrowhead-member host p2 (%v* -1.0d0 u) layer) members)
          (push (%dim-line-member p1 leader layer) members)        ; short leader to text
          (push (%dim-text-member host tpos text layer) members)
          ;; DXF diametric: group 10 the point opposite the first (p2), group 15 p1.
          (values (nreverse members) p2 tpos p1 (list (cons 15 p1))))
        (progn
          (push (%dim-line-member p1 leader layer) members)        ; the radial leader
          (push (%dim-arrowhead-member host p1 (%vunit (%v- p1 leader)) layer) members)
          (push (%dim-text-member host tpos text layer) members)
          ;; DXF radial: group 10 the centre, group 15 the point on the arc.
          (values (nreverse members) center tpos p1 (list (cons 15 p1)))))))

(defun %build-radial-dimension (host entity leader diameter-p)
  "Build a DIMRADIUS (DIAMETER-P nil) or DIMDIAMETER (DIAMETER-P t) on the CIRCLE/
ARC ENTITY, with the text at 2D point LEADER. The leader runs toward LEADER from
the arc; radius marks one arc point, diameter spans both ends of the diameter
through LEADER. Measurement is R (radius) or 2R (diameter). Returns the DIMENSION
ename, or NIL when ENTITY is not a circle/arc."
  (multiple-value-bind (center radius) (%dim-circle-center-radius entity)
    (when center
      (let ((text (%dim-radial-text host (if diameter-p (* 2.0d0 radius) radius)
                                    (if diameter-p "%%c" "R"))))
        (multiple-value-bind (members defpoint tpos p1 extra)
            (%radial-dimension-members host center radius leader diameter-p text)
          (declare (ignore p1))
          (let* ((block (%make-dimension-block host members))
                 (dim (%make-dimension-entity host block defpoint tpos (if diameter-p 3 4)
                                              (if diameter-p "AcDbDiametricDimension"
                                                  "AcDbRadialDimension")
                                              (if diameter-p (* 2.0d0 radius) radius) ""
                                              extra)))
            ;; associate the dimension with the circle / arc it measures, so DIMREGEN
            ;; recomputes from the live object (true associativity, DIMASSOC = 2)
            (%dim-associate host dim (list entity) :radial)
            dim))))))

(defun %cmd-dimradius (host tokens)
  "DIMRADIUS: pick a CIRCLE / ARC, then the text location -> a radius DIMENSION."
  (multiple-value-bind (entity pick rest) (%take-pick host tokens)
    (declare (ignore pick))
    (unless entity (return-from %cmd-dimradius tokens))
    (setf tokens rest)
    (let ((leader (%command-token-point (first tokens))))
      (unless leader (return-from %cmd-dimradius tokens))
      (pop tokens)
      (%build-radial-dimension host entity (%xy leader) nil)))
  tokens)

(defun %cmd-dimdiameter (host tokens)
  "DIMDIAMETER: pick a CIRCLE / ARC, then the text location -> a diameter DIMENSION."
  (multiple-value-bind (entity pick rest) (%take-pick host tokens)
    (declare (ignore pick))
    (unless entity (return-from %cmd-dimdiameter tokens))
    (setf tokens rest)
    (let ((leader (%command-token-point (first tokens))))
      (unless leader (return-from %cmd-dimdiameter tokens))
      (pop tokens)
      (%build-radial-dimension host entity (%xy leader) t)))
  tokens)

;;; --- DIMCENTER: a center mark cross (plain model-space lines) ----------------

(defun %cmd-dimcenter (host tokens)
  "DIMCENTER: pick a CIRCLE / ARC -> a center-mark cross of size DIMCEN (scaled by
DIMSCALE) drawn as two model-space LINEs through the centre. Not an associative
DIMENSION, as the vendors' simple center mark is not."
  (multiple-value-bind (entity pick rest) (%take-pick host tokens)
    (declare (ignore pick))
    (unless entity (return-from %cmd-dimcenter tokens))
    (setf tokens rest)
    (multiple-value-bind (center radius) (%dim-circle-center-radius entity)
      (declare (ignore radius))
      (when center
        (let* ((layer (%current-layer-name host))
               (d (let ((v (abs (* (%dim-var host "DIMCEN" 0.09d0) (%dim-scale host)))))
                    (if (< v 1d-9) (* 0.09d0 (%dim-scale host)) v)))
               (cx (first center)) (cy (second center)))
          (%command-entity host (%dim-line-member (list (- cx d) cy) (list (+ cx d) cy) layer))
          (%command-entity host (%dim-line-member (list cx (- cy d)) (list cx (+ cy d)) layer))))))
  tokens)

;;; --- DIMARC: arc-length dimension -------------------------------------------

(defun %entity-arc-angles (entity)
  "(values A0 A1) start/end angles (radians) of an ARC ENTITY, or NIL for a
non-arc (a full CIRCLE has no endpoints to dimension an arc length between)."
  (when (eq (entity-handle-kind entity) :arc)
    (let ((a0 (%entity-group-value entity 50)) (a1 (%entity-group-value entity 51)))
      (when (and (realp a0) (realp a1)) (values (%num a0) (%num a1))))))

(defun %arc-dimension-members (host center radius a0 a1 dr text)
  "Assemble the block members of an arc-length (DIMARC) dimension: the measured arc runs
CCW from angle A0 to A1 (radians) at radius RADIUS about 2D CENTER; the dimension arc is
drawn at radius DR with the measurement string TEXT at its midpoint, arrowheads tangent at
its ends and extension lines from the measured-arc endpoints out to it. Returns (values
MEMBERS DEFPOINT TPOS P0 P1): the member DXF-alist list in draw order, the group-10 point
on the dimension arc, the group-11 text midpoint, and the two measured-arc endpoints
(groups 13 / 14). Shared by %build-arc-dimension and %regen-arc-dimension so both draw
identical geometry."
  (let* ((layer (%dimension-layer-name host))
         (sweep (mod (- a1 a0) (* 2 pi)))
         (gap (%dim-text-gap host))
         (amid (+ a0 (/ sweep 2.0d0)))
         (umid (list (cos amid) (sin amid)))
         (p0 (%v+ center (%v* radius (list (cos a0) (sin a0)))))
         (p1 (%v+ center (%v* radius (list (cos a1) (sin a1)))))
         (q0 (%v+ center (%v* dr (list (cos a0) (sin a0)))))
         (q1 (%v+ center (%v* dr (list (cos a1) (sin a1)))))
         (tpos (%v+ center (%v* (+ dr gap) umid)))
         (defpoint (%v+ center (%v* dr umid)))
         (members '()))
    (push (%dim-line-member p0 q0 layer) members)             ; extension lines
    (push (%dim-line-member p1 q1 layer) members)
    (push (%dim-arc-member center dr a0 a1 layer) members)     ; the dimension arc
    (push (%dim-arrowhead-member host q0 (list (- (sin a0)) (cos a0)) layer) members)
    (push (%dim-arrowhead-member host q1 (list (sin a1) (- (cos a1))) layer) members)
    (push (%dim-text-member host tpos text layer) members)
    (values (nreverse members) defpoint tpos p0 p1)))

(defun %build-arc-dimension (host entity loc)
  "Build a DIMARC (arc-length) DIMENSION on the ARC ENTITY, the dimension arc
through 2D point LOC. The measurement is the arc LENGTH (radius * sweep); the
dimension arc is drawn at LOC's distance from the centre, with arrowheads tangent
at its ends, extension lines from the arc's own endpoints out to it, and the text
at the dimension-arc midpoint. The text is composed like a LINEAR dimension --
DIMLUNIT / DIMDEC / DIMZIN then DIMPOST, via %dim-linear-text -- because the
DIMARCSYM arc-length symbol is a separate glyph the vendor does NOT embed in the
dimension text (measured on AutoCAD 2022, probe-dimarc: DIMARCSYM 0/1/2 all gave
the bare number, DIMPOST \"mm\" -> \"15.7mm\", \"[<>]\" -> \"[15.7]\"). Returns
the DIMENSION ename, or NIL when ENTITY is not an arc."
  (multiple-value-bind (center radius) (%dim-circle-center-radius entity)
    (multiple-value-bind (a0 a1) (%entity-arc-angles entity)
      (when (and center a0)
        (let* ((sweep (mod (- a1 a0) (* 2 pi)))
               (arclen (* radius sweep))
               (dr (max 1d-9 (%vlen (%v- loc center)))))   ; dimension-arc radius
          ;; Vendor: AcDbArcDimension carries group 13 the arc start point, 14 the
          ;; arc end point, 15 the arc centre, and group 10 a point on the dimension
          ;; arc (at the dimension-arc radius) -- measured on AutoCAD 2022 and
          ;; BricsCAD V26 (probe-dimdefpoints: 13=(10,0) 14=(0,10) 15=(0,0) for a
          ;; quarter arc r10 at the origin; both put 10 on the dimension arc at
          ;; radius |LOC-centre|). The two vendors disagree only on group 16 (an
          ;; OCS arc-symbol point) -- AutoCAD the arc start, BricsCAD the origin --
          ;; so it is omitted rather than pick a side.
          (multiple-value-bind (members defpoint tpos p0 p1)
              (%arc-dimension-members host center radius a0 a1 dr
                                      (%dim-linear-text host arclen))
            (let* ((block (%make-dimension-block host members))
                   (dim (%make-dimension-entity host block defpoint tpos 5
                                                "AcDbArcDimension" arclen ""
                                                (list (cons 13 p0) (cons 14 p1)
                                                      (cons 15 center)))))
              ;; associate with the measured arc, so DIMREGEN recomputes from it
              (%dim-associate host dim (list entity) :arc)
              dim)))))))

(defun %cmd-dimarc (host tokens)
  "DIMARC: pick an ARC, then the arc-length dimension location -> an arc-length
DIMENSION measuring the selected arc's length."
  (multiple-value-bind (entity pick rest) (%take-pick host tokens)
    (declare (ignore pick))
    (unless entity (return-from %cmd-dimarc tokens))
    (setf tokens rest)
    (let ((loc (%command-token-point (first tokens))))
      (unless loc (return-from %cmd-dimarc tokens))
      (pop tokens)
      (%build-arc-dimension host entity (%xy loc))))
  tokens)

;;; --- DIMJOGGED: jogged (foreshortened) radius dimension ---------------------

(defun %jogged-dimension-geometry (host center radius center-override dimline jog layer)
  "The block members of a jogged radius dimension and its derived points. The leader runs
from CENTER-OVERRIDE (the foreshortened origin, 2D) through the kink at JOG to the
dimension-line location DIMLINE, with the arrowhead on the arc toward DIMLINE. Returns
(values MEMBERS ARCPT TPOS JOG-VERTEX): ARCPT is the dimensioned point on the curve
(centre + radius toward the dimension line, the group-15 chord point), TPOS the text
midpoint (group 11), JOG-VERTEX the group-14 jog vertex = midpoint of CENTER-OVERRIDE and
ARCPT (the vendor rule -- see %build-jogged-dimension). Shared by creation and regen."
  (let* ((u (let ((d (%v- dimline center)))
              (if (< (%vlen d) 1d-9) (list 1.0d0 0.0d0) (%vunit d))))
         (arcpt (%v+ center (%v* radius u)))        ; the dimensioned arc point (group 15)
         (gap (%dim-text-gap host))
         (nrm (list (- (second u)) (first u)))
         (tpos (%v+ dimline (%v* gap nrm)))
         (jogv (list (* 0.5d0 (+ (first center-override) (first arcpt)))
                     (* 0.5d0 (+ (second center-override) (second arcpt)))))
         (members '()))
    (push (%dim-line-member center-override jog layer) members)  ; leader, with a jog
    (push (%dim-line-member jog dimline layer) members)
    (push (%dim-line-member dimline arcpt layer) members)
    (push (%dim-arrowhead-member host arcpt u layer) members)
    (push (%dim-text-member host tpos (%dim-radial-text host radius "R") layer) members)
    (values (nreverse members) arcpt tpos jogv)))

(defun %build-jogged-dimension (host entity center-override dimline jog)
  "Build a DIMJOGGED (jogged / foreshortened radius) DIMENSION on the CIRCLE/ARC
ENTITY. The leader runs from CENTER-OVERRIDE (the foreshortened origin, 2D)
through the jog at JOG to the dimension-line location DIMLINE, with the arrowhead
on the arc toward DIMLINE. Measures the true RADIUS; the text is the radius value
with the R prefix (DIMLUNIT / DIMDEC / DIMZIN / DIMPOST via %dim-radial-text) --
identical to a plain DIMRADIUS, the vendor contract. Returns the DIMENSION ename,
or NIL when ENTITY is not a circle / arc."
  (multiple-value-bind (center radius) (%dim-circle-center-radius entity)
    (when center
      (let ((layer (%dimension-layer-name host)))
        (multiple-value-bind (members arcpt tpos jogv)
            (%jogged-dimension-geometry host center radius center-override dimline jog layer)
          ;; Vendor: AcDbRadialDimensionLarge keeps group 10 the circle/arc centre, adds
          ;; group 13 the centre override (the foreshortened origin), group 15 the chord
          ;; point on the curve toward the dimension line, and group 14 the jog vertex --
          ;; measured on AutoCAD 2022 and BricsCAD V26 (probe-dimdefpoints): for a circle r5
          ;; at the origin, centre override (5,5), dimension line (15,0), both vendors report
          ;; 14 = midpoint(13,15) exactly (BricsCAD 13=(5,5) 15=(5,0) 14=(5,2.5); AutoCAD
          ;; 13=(5,5) 15=(4.851,1.213) 14=(4.925,3.106)). The vendors differ only on where 15
          ;; sits on the curve: BricsCAD puts it at centre + radius*unit(dimline - centre) --
          ;; the toward-dimension-line point, which cador computes here (arcpt) -- while
          ;; AutoCAD computes a different chord point (confirmed on two further BricsCAD V26
          ;; configs 2026-12-25). 14 is the common derived jog vertex, so cador stores it.
          (let* ((block (%make-dimension-block host members))
                 (dim (%make-dimension-entity host block center tpos 4
                                              "AcDbRadialDimensionLarge" radius ""
                                              (list (cons 13 center-override)
                                                    (cons 14 jogv)
                                                    (cons 15 arcpt)))))
            ;; associate with the circle / arc it measures, so a transform / entmod of that
            ;; object recomputes the dimension (true associativity, DIMASSOC = 2) and DIMREGEN
            ;; regenerates it -- the same whole-object :defining association DIMRADIUS records.
            (%dim-associate host dim (list entity) :radial)
            dim))))))

(defun %cmd-dimjogged (host tokens)
  "DIMJOGGED: pick a CIRCLE / ARC, then the centre location override, the
dimension-line location, and the jog location -> a jogged radius DIMENSION."
  (multiple-value-bind (entity pick rest) (%take-pick host tokens)
    (declare (ignore pick))
    (unless entity (return-from %cmd-dimjogged tokens))
    (setf tokens rest)
    (let ((co (%command-token-point (first tokens))))
      (unless co (return-from %cmd-dimjogged tokens))
      (pop tokens)
      (let ((dl (%command-token-point (first tokens))))
        (unless dl (return-from %cmd-dimjogged tokens))
        (pop tokens)
        (let ((jg (%command-token-point (first tokens))))
          (unless jg (return-from %cmd-dimjogged tokens))
          (pop tokens)
          (%build-jogged-dimension host entity (%xy co) (%xy dl) (%xy jg))))))
  tokens)

;;; --- angular dimension: DIMANGULAR (3-point) --------------------------------

(defun %angular-dimension-members (host v p1 p2 loc)
  "The member entities, text position and measured angle (degrees) of a 3-point angular
DIMENSION: vertex V, rays toward P1 and P2, dimension arc through LOC (all 2D). Draws
extension lines from the rays out to the arc, the dimension arc on the side LOC lies on,
arrowheads tangent at the arc ends, and the angle text at the arc midpoint. Shared by
%build-angular-dimension (creation) and %regen-angular-dimension. Returns (values MEMBERS
TPOS DEG), MEMBERS already in draw order."
  (let* ((layer (%dimension-layer-name host))
         (u1 (let ((d (%v- p1 v))) (if (< (%vlen d) 1d-9) (list 1.0d0 0.0d0) (%vunit d))))
         (u2 (let ((d (%v- p2 v))) (if (< (%vlen d) 1d-9) (list 0.0d0 1.0d0) (%vunit d))))
         (a1 (atan (second u1) (first u1)))
         (a2 (atan (second u2) (first u2)))
         (sweep-ccw (mod (- a2 a1) (* 2 pi)))
         (rad (max 1d-9 (%vlen (%v- loc v))))
         (ul (let ((d (%v- loc v))) (if (< (%vlen d) 1d-9) u1 (%vunit d)))))
    ;; pick the arc side (CCW from a1, else CCW from a2) whose midpoint faces LOC
    (multiple-value-bind (astart sweep)
        (let* ((mid-a (+ a1 (/ sweep-ccw 2.0d0)))
               (sweep-b (- (* 2 pi) sweep-ccw))
               (mid-b (+ a2 (/ sweep-b 2.0d0)))
               (dot-a (+ (* (cos mid-a) (first ul)) (* (sin mid-a) (second ul))))
               (dot-b (+ (* (cos mid-b) (first ul)) (* (sin mid-b) (second ul)))))
          (if (>= dot-a dot-b) (values a1 sweep-ccw) (values a2 sweep-b)))
      (let* ((aend (+ astart sweep))
             (amid (+ astart (/ sweep 2.0d0)))
             (gap (%dim-text-gap host))
             (deg (* sweep (/ 180.0d0 pi)))
             (astart-pt (%v+ v (%v* rad (list (cos astart) (sin astart)))))
             (aend-pt (%v+ v (%v* rad (list (cos aend) (sin aend)))))
             (members '()))
        ;; extension lines from the rays out to the arc radius
        (push (%dim-line-member p1 (%v+ v (%v* rad u1)) layer) members)
        (push (%dim-line-member p2 (%v+ v (%v* rad u2)) layer) members)
        ;; the dimension arc
        (push (%dim-arc-member v rad astart aend layer) members)
        ;; arrowheads tangent at the arc ends (CCW at the start, CW at the end)
        (push (%dim-arrowhead-member host astart-pt
                                     (list (- (sin astart)) (cos astart)) layer)
              members)
        (push (%dim-arrowhead-member host aend-pt
                                     (list (sin aend) (- (cos aend))) layer)
              members)
        ;; angle text, DIMGAP beyond the arc at its midpoint
        (let* ((tpos (%v+ v (%v* (+ rad gap) (list (cos amid) (sin amid)))))
               (text (%dim-angular-text host sweep)))
          (push (%dim-text-member host tpos text layer) members)
          (values (nreverse members) tpos deg))))))

(defun %build-angular-dimension (host v p1 p2 loc)
  "3-point angular DIMENSION: vertex V, rays toward P1 and P2, dimension arc
through LOC (all 2D). Returns the DIMENSION ename."
  (multiple-value-bind (members tpos deg) (%angular-dimension-members host v p1 p2 loc)
    (let ((block (%make-dimension-block host members)))
      ;; DXF 3-point angular: group 10 the dimension-arc location (LOC), 13/14
      ;; the ray endpoints, 15 the angle vertex.
      (let ((dim (%make-dimension-entity host block loc tpos 5
                                         "AcDb3PointAngularDimension" deg ""
                                         (list (cons 13 p1) (cons 14 p2) (cons 15 v)))))
        ;; associate the vertex and the two ray endpoints with the objects they were
        ;; snapped to (an endpoint / centre; an intersection vertex has no definition-point
        ;; role, so it stays on the stored defpoint)
        (%dim-associate-points host dim (list (cons 13 p1) (cons 14 p2) (cons 15 v))
                               :angular)
        dim))))

(defun %cmd-dimangular (host tokens)
  "DIMANGULAR (3-point): vertex, first ray endpoint, second ray endpoint, then the
arc location -> an angular DIMENSION measuring the angle between the two rays."
  (let ((v (%command-token-point (first tokens))))
    (unless v (return-from %cmd-dimangular tokens))
    (pop tokens)
    (let ((p1 (%command-token-point (first tokens))))
      (unless p1 (return-from %cmd-dimangular tokens))
      (pop tokens)
      (let ((p2 (%command-token-point (first tokens))))
        (unless p2 (return-from %cmd-dimangular tokens))
        (pop tokens)
        (let ((loc (%command-token-point (first tokens))))
          (unless loc (return-from %cmd-dimangular tokens))
          (pop tokens)
          (%build-angular-dimension host (%xy v) (%xy p1) (%xy p2) (%xy loc))))))
  tokens)

;;; --- ordinate dimension: DIMORDINATE ----------------------------------------

(defun %build-ordinate-dimension (host feature leader &optional datum)
  "Ordinate DIMENSION: FEATURE point, LEADER endpoint (both 2D). A near-vertical
leader makes an X-datum (measures FEATURE.x, group-70 bit 64 set); a near-
horizontal leader a Y-datum (measures FEATURE.y). A single leader line plus the
coordinate text, no arrowhead -- as the vendors' ordinate dimension has none.
DATUM (2D, default the world origin) is the ordinate origin: the measurement is the
feature coordinate RELATIVE to it, and group 10 records it. Returns the DIMENSION
ename."
  (let* ((layer (%dimension-layer-name host))
         (origin (if datum datum (list 0.0d0 0.0d0)))
         (dx (abs (- (first leader) (first feature))))
         (dy (abs (- (second leader) (second feature))))
         (gap (%dim-text-gap host)))
    (multiple-value-bind (measurement type)
        (if (> dx dy)
            (values (- (second feature) (second origin)) 6)              ; Y-datum
            (values (- (first feature) (first origin)) (logior 6 64)))   ; X-datum
      (let ((members (list (%dim-line-member feature leader layer)
                           (%dim-text-member host
                                             (list (+ (first leader) gap) (second leader))
                                             (%dim-linear-text host measurement) layer))))
        (let ((block (%make-dimension-block host members)))
          ;; DXF ordinate: group 10 is the ordinate origin (the current UCS origin,
          ;; or the QDIM datumPoint when one was set -- the world origin by default,
          ;; as cador has no separate UCS), group 13 the feature location, group 14
          ;; the leader endpoint.
          (let ((dim (%make-dimension-entity host block origin leader type
                                             "AcDbOrdinateDimension" measurement ""
                                             (list (cons 13 feature) (cons 14 leader)))))
            ;; associate the feature point with the object it was snapped to
            (%dim-associate-points host dim (list (cons 13 feature)) :ordinate)
            dim))))))

(defun %cmd-dimordinate (host tokens)
  "DIMORDINATE: feature point, then leader endpoint -> an ordinate DIMENSION of the
feature point's X (vertical leader) or Y (horizontal leader) coordinate."
  (let ((feature (%command-token-point (first tokens))))
    (unless feature (return-from %cmd-dimordinate tokens))
    (pop tokens)
    (let ((leader (%command-token-point (first tokens))))
      (unless leader (return-from %cmd-dimordinate tokens))
      (pop tokens)
      (%build-ordinate-dimension host (%xy feature) (%xy leader))))
  tokens)

;;; --- leaders: LEADER / QLEADER ----------------------------------------------

(defun %build-leader (host verts text)
  "Create a LEADER entity through VERTS (>=2 2D points) and, when TEXT is non-empty,
an MTEXT annotation at the last vertex. The LEADER carries its vertices as repeated
group-10 points, the current DIMSTYLE (group 3), arrowhead-on (71), straight path
(72) and MTEXT-annotation (73) flags, and the vertex count (76); the renderer draws
the vertex polyline plus an arrowhead at the first vertex. Returns the LEADER ename."
  (let* ((layer (%current-layer-name host))
         (style (let ((s (%sysvar-value host "DIMSTYLE" "Standard")))
                  (if (stringp s) s "Standard")))
         (end (car (last verts))))
    (when (and text (plusp (length text)))
      (%command-entity host
                       (list (cons 0 "MTEXT") (cons 100 "AcDbEntity") (cons 100 "AcDbMText")
                             (cons 8 layer)
                             (cons 10 (list (first end) (second end) 0.0d0))
                             (cons 40 (%dim-text-height host))
                             (cons 1 text))))
    (%command-entity host
                     (append
                      (list (cons 0 "LEADER") (cons 100 "AcDbEntity")
                            (cons 8 layer) (cons 100 "AcDbLeader")
                            (cons 3 style) (cons 71 1) (cons 72 0) (cons 73 3)
                            (cons 76 (length verts)))
                      (loop for v in verts
                            collect (cons 10 (list (first v) (second v) 0.0d0)))))))

(defun %collect-leader-points (tokens)
  "(values VERTS REST): pop leading point tokens off TOKENS as 2D vertices until a
non-point token, returning the vertices (in order) and the remaining tokens."
  (let ((verts '()))
    (loop for tok = (first tokens)
          for p = (and tok (%command-token-point tok))
          while p do (push (%xy p) verts) (pop tokens))
    (values (nreverse verts) tokens)))

(defun %cmd-leader (host tokens)
  "LEADER: a run of vertex points, an empty token ending the run, then the
annotation text -> a LEADER with an MTEXT annotation at the last vertex."
  (multiple-value-bind (verts rest) (%collect-leader-points tokens)
    (setf tokens rest)
    (when (and tokens (string= (first tokens) "")) (pop tokens))  ; vertex-run terminator
    (when (>= (length verts) 2)
      (let ((text (if tokens (prog1 (first tokens) (pop tokens)) "")))
        (%build-leader host verts text))))
  tokens)

(defun %cmd-qleader (host tokens)
  "QLEADER: a run of vertex points (arrow, optional bends, landing), then the
annotation text -> a LEADER with an MTEXT annotation. A pragmatic subset of the
vendor QLEADER (no settings dialog)."
  (multiple-value-bind (verts rest) (%collect-leader-points tokens)
    (setf tokens rest)
    (when (and tokens (string= (first tokens) "")) (pop tokens))
    (when (>= (length verts) 2)
      (let ((text (if tokens (prog1 (first tokens) (pop tokens)) "")))
        (%build-leader host verts text))))
  tokens)

;;; --- DIMCONTINUE / DIMBASELINE: chain from a previous linear/aligned dim ------

(defun %dimension-defpoint (entity code)
  "The (X Y) of DIMENSION ENTITY's group-CODE definition point, or NIL."
  (let ((p (%entity-group-value entity code)))
    (and (consp p) (%xy p))))

(defun %dimension-linear-base-p (entity)
  "True iff ENTITY is a linear or aligned DIMENSION (group-70 base type 0 or 1)
carrying both extension-line definition points (13 and 14) -- a base DIMCONTINUE /
DIMBASELINE can extend. The group-70 TYPE is the discriminator, not merely the
presence of 13/14: angular (type 5) and ordinate (type 6) dimensions now also
carry 13/14, and must not be mistaken for a linear base."
  (and entity
       (eq (entity-handle-kind entity) :dimension)
       (member (logand (or (%entity-group-value entity 70) 0) 7) '(0 1))
       (%dimension-defpoint entity 13) (%dimension-defpoint entity 14)))

(defun %dimension-ordinate-base-p (entity)
  "True iff ENTITY is an ordinate DIMENSION (group-70 base type 6) carrying its
feature (13) and leader (14) definition points -- a base DIMCONTINUE / DIMBASELINE
can extend by measuring further feature points from the same datum and axis."
  (and entity
       (eq (entity-handle-kind entity) :dimension)
       (= 6 (logand (or (%entity-group-value entity 70) 0) 7))
       (%dimension-defpoint entity 13) (%dimension-defpoint entity 14)))

(defun %dimension-has-subclass-p (entity name)
  "True iff DIMENSION ENTITY carries a group-100 subclass marker equal to NAME.
Used to tell AcDb3PointAngularDimension from AcDbArcDimension, which share the
group-70 base type 5, so the chain extends the angular one only."
  (and entity
       (loop for (code . val) in (entity-handle-data entity)
             thereis (and (eql code 100) (stringp val) (string= val name)))))

(defun %dimension-angular-base-p (entity)
  "True iff ENTITY is a 3-point angular DIMENSION -- group-70 base type 5 AND the
AcDb3PointAngularDimension subclass, NOT the AcDbArcDimension that shares type 5 --
carrying its ray endpoints (13/14) and vertex (15). DIMCONTINUE extends it with a
new ray sharing the second ray; DIMBASELINE with a new ray sharing the first, the
arc stepped out by DIMDLI (both verified on AutoCAD 2022 and BricsCAD V26)."
  (and entity
       (eq (entity-handle-kind entity) :dimension)
       (= 5 (logand (or (%entity-group-value entity 70) 0) 7))
       (%dimension-has-subclass-p entity "AcDb3PointAngularDimension")
       (%dimension-defpoint entity 13) (%dimension-defpoint entity 14)
       (%dimension-defpoint entity 15)))

(defun %dimension-chainable-base-p (entity)
  "True iff ENTITY is a dimension DIMCONTINUE / DIMBASELINE can extend: a
linear/aligned base, an ordinate base, or a 3-point angular base."
  (or (%dimension-linear-base-p entity) (%dimension-ordinate-base-p entity)
      (%dimension-angular-base-p entity)))

(defun %last-linear-dimension (host)
  "The most recently created linear/aligned DIMENSION (see
%DIMENSION-LINEAR-BASE-P), or NIL. The base that DIMCONTINUE and DIMBASELINE
extend when the user does not pick one."
  (dolist (handle (cador-creation-order host))
    (let ((e (gethash handle (cador-entities host))))
      (when (and e (not (entity-handle-deleted-p e))
                 (%dimension-linear-base-p e))
        (return e)))))

(defun %last-chainable-dimension (host)
  "The most recently created DIMENSION that DIMCONTINUE / DIMBASELINE can extend --
linear/aligned or ordinate (see %DIMENSION-CHAINABLE-BASE-P) -- or NIL."
  (dolist (handle (cador-creation-order host))
    (let ((e (gethash handle (cador-entities host))))
      (when (and e (not (entity-handle-deleted-p e))
                 (%dimension-chainable-base-p e))
        (return e)))))

(defun %dim-chain-build-segment (host base new-pt baseline-p)
  "Build the next chained dimension extending BASE through the 2D point NEW-PT,
dispatching on BASE's group-70 type, and return the new DIMENSION ename (or NIL).

  - linear / aligned: a linear/aligned segment -- for a continue NEW-PT is the
    next extension origin beyond BASE's second; for a baseline it stacks from
    BASE's first origin, the dimension line stepped DIMDLI*DIMSCALE away
    (%DIM-CHAIN-PARAMS).
  - ordinate: another ordinate dimension measuring NEW-PT on BASE's datum axis
    (X or Y, recovered from BASE's feature->leader offset, which also keeps the
    new leader parallel and the axis the same). Ordinate continue and baseline
    both measure from the shared datum, so BASELINE-P does not change them.
  - 3-point angular: a new angular dimension sharing BASE's vertex (15), with
    NEW-PT as its second ray. For a CONTINUE the shared first ray is BASE's SECOND
    ray (14) and the dimension arc keeps BASE's radius; for a BASELINE it is BASE's
    FIRST ray (13) and the arc steps out by DIMDLI*DIMSCALE (verified identical on
    AutoCAD 2022 and BricsCAD V26, probe-dimdefpoints: continue NEW 13 = base 14 at
    the same radius, baseline NEW 13 = base 13 at radius + DIMDLI)."
  (cond
    ((%dimension-linear-base-p base)
     (multiple-value-bind (o1 o2 p3 aligned)
         (%dim-chain-params host base new-pt baseline-p)
       (%build-linear-dimension host o1 o2 p3 aligned)))
    ((%dimension-ordinate-base-p base)
     (let* ((feature (%dimension-defpoint base 13))
            (leader (%dimension-defpoint base 14))
            (offset (%v- leader feature)))        ; keep leader direction -> same axis
       (%build-ordinate-dimension host new-pt (%v+ new-pt offset))))
    ((%dimension-angular-base-p base)
     (let* ((v (%dimension-defpoint base 15))                 ; shared vertex
            ;; continue shares the base's SECOND ray (14); baseline its FIRST (13)
            (shared-ray (%dimension-defpoint base (if baseline-p 13 14)))
            (base-r (max 1d-9 (%vlen (%v- (%dimension-defpoint base 10) v))))  ; base arc radius
            ;; baseline steps the arc out by DIMDLI*DIMSCALE; continue keeps it
            (step (if baseline-p (* (%dim-var host "DIMDLI" 0.38d0) (%dim-scale host)) 0.0d0))
            (r (+ base-r step))
            (bis (let ((s (%v+ (%vunit (%v- shared-ray v)) (%vunit (%v- new-pt v)))))
                   (if (< (%vlen s) 1d-9) (%vunit (%v- new-pt v)) (%vunit s))))
            (loc (%v+ v (%v* r bis))))            ; a point on the new arc at radius R
       (%build-angular-dimension host v shared-ray new-pt loc)))))

(defun %dim-chain-params (host base new2 baseline-p)
  "For the linear/aligned BASE dimension, the (values O1 O2 P3 ALIGNED-P) that
build the next chained dimension to extension origin NEW2 (2D). O1 is the shared
origin: BASE's second extension origin (14) for a continue, its first (13) for a
baseline. P3 places the new dimension line collinear with BASE's (continue) or
offset DIMDLI*DIMSCALE beyond it (baseline). The base orientation is recovered
from where the dimension-line point (10) sits relative to the origins so the new
dimension keeps it, rather than re-running the interactive heuristic."
  (let* ((e13 (%dimension-defpoint base 13))
         (e14 (%dimension-defpoint base 14))
         (p10 (%dimension-defpoint base 10))
         (aligned (= 1 (logand (or (%entity-group-value base 70) 0) 7)))
         (o1 (if baseline-p e13 e14))
         (o2 new2)
         (step (if baseline-p (* (%dim-var host "DIMDLI" 0.38d0) (%dim-scale host)) 0.0d0)))
    (if aligned
        (let* ((d (%vunit (%v- e14 e13)))                    ; dimension-line direction
               (nrm (list (- (second d)) (first d)))
               (side (let ((s (+ (* (- (first p10) (first e13)) (first nrm))
                                 (* (- (second p10) (second e13)) (second nrm)))))
                       (if (minusp s) -1.0d0 1.0d0)))
               (p3 (%v+ p10 (%v* (* side step) nrm))))
          (values o1 o2 p3 t))
        ;; linear: horizontal or vertical, recovered from p10 vs the origins' midpoint
        (let* ((mx (/ (+ (first e13) (first e14)) 2.0d0))
               (my (/ (+ (second e13) (second e14)) 2.0d0))
               (dx (- (first p10) mx)) (dy (- (second p10) my))
               (nmx (/ (+ (first o1) (first o2)) 2.0d0))
               (nmy (/ (+ (second o1) (second o2)) 2.0d0)))
          (if (>= (abs dy) (abs dx))                          ; horizontal dimension line
              (values o1 o2 (list nmx (+ (second p10) (* (if (minusp dy) -1.0d0 1.0d0) step))) nil)
              (values o1 o2 (list (+ (first p10) (* (if (minusp dx) -1.0d0 1.0d0) step)) nmy) nil))))))

(defun %dim-chain (host tokens baseline-p cmd)
  "Shared driver for DIMCONTINUE (BASELINE-P nil) and DIMBASELINE (BASELINE-P t):
extend a chainable base dimension (linear/aligned, ordinate, or 3-point angular)
through each supplied point, the chain advancing to each new dimension. The base
starts as the most recent chainable dimension; the vendors' two in-command options
are honoured:

  - Select (S) <point>: make the linear/aligned DIMENSION under the point (one
    carrying extension-origin groups 13 and 14) the new base, so the chain
    continues from a dimension other than the last -- and can START a chain when
    there was no previous dimension;
  - Undo (U): erase the segment this chain last added and step the cursor back
    to the base it extended.

An empty token ends the run. CMD is the command name (unused). No base and no
Select -> a no-op."
  (declare (ignore cmd))
  (let ((base (%last-chainable-dimension host))
        (created '()))                 ; stack of (NEW-DIMENSION . PRIOR-BASE), newest first
    (loop
      (let ((tok (first tokens)))
        (cond
          ((null tokens) (return))
          ((string= tok "") (pop tokens) (return))
          ((%command-option-p tok "s" "select")
           (pop tokens)
           (let ((pt (%command-token-point (first tokens))))
             (when pt
               (pop tokens)
               (let ((picked (%pick-entity host (%xy pt))))
                 (when (%dimension-chainable-base-p picked)
                   (setf base picked))))))
          ((%command-option-p tok "u" "undo")
           (pop tokens)
           (when created
             (let ((top (pop created)))
               (%erase-entity-and-run host (car top))
               (setf base (cdr top)))))
          ((%command-token-point tok)
           (let ((pt (%command-token-point tok)))
             (pop tokens)
             (when base
               (let ((new (%dim-chain-build-segment host base (%xy pt) baseline-p)))
                 (when new
                   (push (cons new base) created)
                   (setf base new))))))                       ; advance to the new dimension
          (t (return))))))
  tokens)

(defun %cmd-dimcontinue (host tokens)
  "DIMCONTINUE: continue a chain from the most recent linear/aligned, ordinate or
3-point angular dimension. For a linear/aligned base each supplied point adds a
dimension whose first extension origin is the previous dimension's second origin,
the dimension line staying collinear. For an ordinate base each point adds an
ordinate dimension measuring that point on the base's datum axis. For an angular
base each point is a new ray: the new angular dimension shares the vertex and takes
the base's second ray as its first. No base dimension -> a no-op."
  (%dim-chain host tokens nil "DIMCONTINUE"))

(defun %cmd-dimbaseline (host tokens)
  "DIMBASELINE: stack dimensions from the most recent linear/aligned or ordinate
dimension. For a linear/aligned base each supplied point adds a dimension sharing
the base's first extension origin, its dimension line offset DIMDLI*DIMSCALE beyond
the previous one. For an ordinate base each point adds an ordinate dimension from
the shared datum (ordinate continue and baseline measure from the same datum). For
an angular base each point is a new ray sharing the base's FIRST ray, the dimension
arc stepped out by DIMDLI*DIMSCALE. No base dimension -> a no-op."
  (%dim-chain host tokens t "DIMBASELINE"))

;;; --- DIMSTYLE command: Save / Restore a named dimension style ----------------

(defparameter *dimstyle-var-codes*
  '(("DIMPOST" . 3)   ("DIMAPOST" . 4)   ("DIMSCALE" . 40)  ("DIMASZ" . 41)
    ("DIMEXO" . 42)   ("DIMDLI" . 43)    ("DIMEXE" . 44)    ("DIMRND" . 45)
    ("DIMDLE" . 46)   ("DIMTP" . 47)     ("DIMTM" . 48)     ("DIMFXL" . 49)
    ("DIMJOGANG" . 50) ("DIMTFILL" . 69) ("DIMTOL" . 71)    ("DIMLIM" . 72)
    ("DIMTIH" . 73)   ("DIMTOH" . 74)    ("DIMSE1" . 75)    ("DIMSE2" . 76)
    ("DIMTAD" . 77)   ("DIMZIN" . 78)    ("DIMAZIN" . 79)   ("DIMARCSYM" . 90)
    ("DIMTXT" . 140)  ("DIMCEN" . 141)   ("DIMTSZ" . 142)   ("DIMALTF" . 143)
    ("DIMLFAC" . 144) ("DIMTVP" . 145)   ("DIMTFAC" . 146)  ("DIMGAP" . 147)
    ("DIMALTRND" . 148) ("DIMALT" . 170) ("DIMALTD" . 171)  ("DIMTOFL" . 172)
    ("DIMSAH" . 173)  ("DIMTIX" . 174)   ("DIMSOXD" . 175)  ("DIMCLRD" . 176)
    ("DIMCLRE" . 177) ("DIMCLRT" . 178)  ("DIMADEC" . 179)  ("DIMUNIT" . 270)
    ("DIMDEC" . 271)  ("DIMTDEC" . 272)  ("DIMALTU" . 273)  ("DIMALTTD" . 274)
    ("DIMAUNIT" . 275) ("DIMFRAC" . 276) ("DIMLUNIT" . 277) ("DIMDSEP" . 278)
    ("DIMTMOVE" . 279) ("DIMJUST" . 280) ("DIMSD1" . 281)   ("DIMSD2" . 282)
    ("DIMTOLJ" . 283) ("DIMTZIN" . 284)  ("DIMALTZ" . 285)  ("DIMALTTZ" . 286)
    ("DIMFIT" . 287)  ("DIMUPT" . 288)   ("DIMATFIT" . 289) ("DIMFXLON" . 290)
    ("DIMTXTDIRECTION" . 294) ("DIMLWD" . 371) ("DIMLWE" . 372))
  "The DIM* system variable -> DXF group-code map for a DIMSTYLE table record,
derived mechanically from LibreDWG's src/dwg.spec DWG_TABLE (DIMSTYLE) section
(the authoritative DXF form; every var maps to exactly one non-zero code).
Only the SCALAR vars (doubles, integers, strings) are listed. Excluded on
purpose, so a stored pair never collides with a structural code nor puts a name
string where entget expects a handle: the record's own structural codes (2
name, 5 handle, 70 flags, 330 owner), the DIMBLK / DIMBLK1 / DIMBLK2 block-name
strings (codes 5 / 6 / 7) and the handle-reference vars (DIMTXSTY 340, DIMLDRBLK
341, DIMBLK* 342-344, DIMLTYPE 345, DIMLTEX1/2 346/347). Storing each var under
its real DXF code keeps (entget <dimstyle-ename>) and (tblsearch \"DIMSTYLE\"
name) faithful. The handle-reference vars are handled separately as resolved
handles -- see *dimstyle-handle-ref-vars*.")

(defparameter *dimstyle-handle-ref-vars*
  '(("DIMTXSTY"  340 :style)   ; text style of the dimension text
    ("DIMLDRBLK" 341 :block)   ; leader arrowhead block
    ("DIMBLK"    342 :block)   ; both arrowheads
    ("DIMBLK1"   343 :block)   ; first arrowhead
    ("DIMBLK2"   344 :block)   ; second arrowhead
    ("DIMLTYPE"  345 :ltype)   ; dimension-line linetype
    ("DIMLTEX1"  346 :ltype)   ; first extension-line linetype
    ("DIMLTEX2"  347 :ltype))  ; second extension-line linetype
  "The DIMSTYLE handle-reference variables: (VAR DXF-CODE RECORD-KIND). Each
sysvar holds a NAME string naming another symbol-table record -- a text style, an
arrow block, or a linetype. In a DIMSTYLE table record the DXF codes 340-347
carry that record's HANDLE, not the name (dxf-pointer-group-code-p: 330-369), so
%table-record-entget-view shows them as enames, the vendor contract. Kept apart
from *dimstyle-var-codes* because Save resolves the name to a handle and Restore
resolves the handle back to a name; a raw name string under a pointer code would
be the entget corruption *dimstyle-var-codes* warns of.")

(defun %dimstyle-ref-handle (host kind name)
  "The hex handle of the KIND record named NAME, or NIL when NAME is empty or no
such record exists -- resolving a DIMSTYLE handle-reference variable (a name) to
the handle a DIMSTYLE record stores under codes 340-347."
  (when (and (stringp name) (plusp (length name)))
    (let ((record (cador-find-table-record host kind name)))
      (when record
        (clautolisp.drawing:ensure-record-handle (cador-active-drawing host) record)
        (symbol-table-record-id record)))))

(defun %cador-record-name-by-handle (host handle)
  "The NAME of the cador symbol-table record (any kind) whose handle is HANDLE,
or NIL -- the reverse of %dimstyle-ref-handle. cador keeps its records in its own
per-kind tables (cador-tables), not the drawing's, so this searches those."
  (when (stringp handle)
    (block found
      (maphash (lambda (kind table)
                 (declare (ignore kind))
                 (maphash (lambda (nm record)
                            (when (equalp (symbol-table-record-id record) handle)
                              (return-from found nm)))
                          table))
               (cador-tables host))
      nil)))

(defun %set-current-dimstyle (host name)
  "Set the current dimension style (the DIMSTYLE sysvar) to NAME. DIMSTYLE is
read-only to the user (SETVAR refuses it); the DIMSTYLE command is the legitimate
way to change it, so this writes the cell directly, bypassing the read-only
guard. A no-op when DIMSTYLE is not registered."
  (let ((cell (cador-sysvar host "DIMSTYLE")))
    (when cell (setf (sysvar-cell-value cell) name))))

(defun %dimstyle-save (host name)
  "Write the current DIM* sysvars into the :dimstyle table record NAME (creating
or replacing it) and set the DIMSTYLE sysvar to NAME. The scalar vars go under
their DXF group codes (*dimstyle-var-codes*); each handle-reference var
(*dimstyle-handle-ref-vars*) whose current name resolves to a record is stored
as that record's HANDLE under codes 340-347, so the saved style remembers its
text style / arrowheads / linetypes and entget shows them as enames. Returns NAME.

The record opens with the structural DXF groups (0 . \"DIMSTYLE\") (2 . NAME)
(70 . 0) a table record must carry, so the saved style round-trips through a DXF /
DWG write and read (without them the writer emitted the record with no (0 . TYPE)
start and the reader could not parse it back -- a named dimstyle was lost on save)."
  (let ((data (list* (cons 0 "DIMSTYLE")
                     (cons 2 name)
                     (cons 70 0)
               (append
               (loop for (var . code) in *dimstyle-var-codes*
                     for cell = (cador-sysvar host var)
                     when cell collect (cons code (sysvar-cell-value cell)))
               (loop for (var code kind) in *dimstyle-handle-ref-vars*
                     for cell = (cador-sysvar host var)
                     for handle = (and cell (%dimstyle-ref-handle
                                             host kind (sysvar-cell-value cell)))
                     when handle collect (cons code handle))))))
    (cador-add-table-record
     host (make-symbol-table-record :kind :dimstyle :name name :data data))
    (%set-current-dimstyle host name)
    name))

(defun %dimstyle-restore (host name)
  "If a :dimstyle record NAME exists, copy its stored values back into the
matching DIM* sysvars and set the DIMSTYLE sysvar to NAME. A scalar pair is
reverse-mapped through *dimstyle-var-codes* and set as-is; a handle-reference
pair (codes 340-347, *dimstyle-handle-ref-vars*) has its handle reverse-mapped to
the record NAME (so a saved text style / arrowhead / linetype comes back by
name). Structural / unknown pairs are skipped. A missing record is a no-op
returning NIL."
  (let ((record (cador-find-table-record host :dimstyle name)))
    (when record
      (loop for pair in (symbol-table-record-data record)
            when (consp pair)
              do (let* ((code (car pair))
                        (scalar-var (car (rassoc code *dimstyle-var-codes*)))
                        (ref (find code *dimstyle-handle-ref-vars* :key #'second)))
                   (cond
                     (scalar-var
                      (ignore-errors (cador-set-sysvar host scalar-var (cdr pair))))
                     (ref
                      (let ((nm (%cador-record-name-by-handle host (cdr pair))))
                        (when nm
                          (ignore-errors (cador-set-sysvar host (first ref) nm))))))))
      (%set-current-dimstyle host name)
      name)))

(defun %current-dimstyle-name (host)
  "The current dimension style name (the DIMSTYLE sysvar), or NIL."
  (let ((cell (cador-sysvar host "DIMSTYLE")))
    (and cell (let ((v (sysvar-cell-value cell))) (and (stringp v) v)))))

(defun %dimstyle-saved-names (host)
  "The names of the saved :dimstyle table records, sorted."
  (let ((names '()))
    (maphash (lambda (name record) (declare (ignore record)) (push name names))
             (cador-table host :dimstyle))
    (sort names #'string-lessp)))

(defun %dimstyle-emit-list (host)
  "DIMSTYLE ? : list the saved dimension style names on the prompt output."
  (let ((names (%dimstyle-saved-names host)))
    (host-prompt host (if names
                          (format nil "Dimension styles:~{ ~A~}~%" names)
                          (format nil "No saved dimension styles.~%")))))

(defun %dimstyle-emit-status (host)
  "DIMSTYLE STatus : list the current style name and every scalar DIM* variable's
current value (one VAR VALUE per line) on the prompt output."
  (host-prompt host (format nil "Current dimension style: ~A~%"
                            (or (%current-dimstyle-name host) "")))
  (loop for (var . code) in *dimstyle-var-codes*
        for cell = (cador-sysvar host var)
        when cell
          do (host-prompt host (format nil "~A ~A~%" var (sysvar-cell-value cell)))))

(defun %dimstyle-emit-variables (host name)
  "DIMSTYLE Variables [NAME] : list the scalar DIM* values STORED in style NAME
(reverse-mapped from their DXF codes), one VAR VALUE per line, on the prompt
output. NAME defaults to the current style; an unknown style reports so."
  (let* ((nm (or name (%current-dimstyle-name host)))
         (record (and nm (cador-find-table-record host :dimstyle nm))))
    (cond
      ((null nm) (host-prompt host (format nil "No current dimension style.~%")))
      ((null record) (host-prompt host (format nil "No dimension style ~A.~%" nm)))
      (t (host-prompt host (format nil "Dimension style ~A:~%" nm))
         (loop for pair in (symbol-table-record-data record)
               when (consp pair)
                 do (let ((var (car (rassoc (car pair) *dimstyle-var-codes*))))
                      (when var
                        (host-prompt host (format nil "~A ~A~%" var (cdr pair))))))))))

(defun %cmd-dimstyle (host tokens)
  "DIMSTYLE Save NAME / Restore NAME / ? / STatus / Variables [NAME]. Save writes
the current DIM* system variables into the :dimstyle table record NAME (creating
or replacing it), each under its DXF group code, and sets the DIMSTYLE sysvar to
NAME. Restore copies a saved record's values back into the DIM* sysvars and sets
DIMSTYLE to NAME. ? lists the saved style names; STatus lists the current style's
scalar DIM* values; Variables [NAME] lists the values stored in a named (or the
current) style -- each written to the prompt output (host-prompt). An unknown
option, or a Save/Restore with no name, is a no-op."
  (let ((opt (first tokens)))
    (cond
      ((%command-option-p opt "s" "save")
       (pop tokens)
       (let ((name (and (stringp (first tokens)) (pop tokens))))
         (when (and name (plusp (length name))) (%dimstyle-save host name))))
      ((%command-option-p opt "r" "restore")
       (pop tokens)
       (let ((name (and (stringp (first tokens)) (pop tokens))))
         (when (and name (plusp (length name))) (%dimstyle-restore host name))))
      ((%command-option-p opt "?")
       (pop tokens) (%dimstyle-emit-list host))
      ((%command-option-p opt "st" "status")
       (pop tokens) (%dimstyle-emit-status host))
      ((%command-option-p opt "v" "variables")
       (pop tokens)
       (let ((name (and (stringp (first tokens))
                        (plusp (length (first tokens)))
                        (pop tokens))))
         (%dimstyle-emit-variables host name)))))
  tokens)

;;; --- Per-style overrides: DIMOVERRIDE --------------------------------------
;;;
;;; deferred-dimstyle-command item 3. A dimension can carry per-entity overrides
;;; of its named style's DIM* values. AutoCAD / BricsCAD store them as the ACAD
;;; application's "DSTYLE" XData group on the dimension:
;;;   (-3 ("ACAD" (1000 . "DSTYLE") (1002 . "{")
;;;               (1070 . var-code) (1040|1070|1000 . value) ... (1002 . "}")))
;;; -- each override is the var's DXF group code (1070) followed by its value.
;;; DIMOVERRIDE applies them to selected dimensions; DIMOVERRIDE Clear removes
;;; them. The value channel round-trips through (entget <dim>) as real XData.
;;;
;;; The automatic draw-time capture (recording, at creation, the vars that differed
;;; from the named style) is implemented too, at the single dimension-create choke
;;; point (%capture-dimension-overrides, called from %make-dimension-entity); only
;;; the GUI remains deferred. The storage structure and the automatic capture were
;;; measured byte-for-byte identical on AutoCAD 2022, BricsCAD V26 and clautolisp
;;; (Case 0, Common) -- probes/sources/probe-dimoverride-capture.lsp; documented in
;;; autolisp-spec under "** Command Entry: DIMOVERRIDE". The cador dimension's ACAD
;;; XData holds exactly the DSTYLE override group.

(defun %dimvar-code-real-p (code)
  "True iff the DIMSTYLE DXF group CODE carries a real (double) value, per the DXF
code-range convention (40-59 and 140-149 are doubles)."
  (or (<= 40 code 59) (<= 140 code 149)))

(defun %dimvar-xdata-value-pair (code value)
  "The XData value pair for a DIM* override of VALUE under DXF group CODE: a string
pair (1000) for the text vars (3/4), a real pair (1040) for a double-typed code, else
an integer pair (1070)."
  (cond ((member code '(3 4))
         (cons 1000 (if (stringp value) value (princ-to-string value))))
        ((%dimvar-code-real-p code)
         (cons 1040 (coerce value 'double-float)))
        (t (cons 1070 (round value)))))

(defun %dimension-override-xdata (overrides)
  "Build the ACAD DSTYLE XData pairs for OVERRIDES, an alist (var-name . value).
Unknown var names are skipped. NIL when no known override remains."
  (let ((body (loop for (var . value) in overrides
                    for code = (cdr (assoc var *dimstyle-var-codes* :test #'string-equal))
                    when code
                      append (list (cons 1070 code) (%dimvar-xdata-value-pair code value)))))
    (when body
      (append (list (cons 1000 "DSTYLE") (cons 1002 "{")) body (list (cons 1002 "}"))))))

(defun %entity-xdata-app-pairs (entity app)
  "The XData pairs ENTITY carries under application APP, or NIL."
  (let ((cell (find-if #'xdata-cell-p (entity-handle-data entity))))
    (and cell (cdr (assoc app (cdr cell) :test #'string-equal)))))

(defun %entity-set-xdata-app (entity app pairs)
  "Set ENTITY's XData under application APP to PAIRS, replacing any existing APP entry
(removing it when PAIRS is NIL). Other applications' XData is left untouched."
  (let* ((data (entity-handle-data entity))
         (ordinary (remove-if #'xdata-cell-p data))
         (cell (find-if #'xdata-cell-p data))
         (groups (remove app (and cell (copy-alist (cdr cell)))
                         :key #'car :test #'string-equal))
         (groups (if pairs (cons (cons app pairs) groups) groups)))
    (setf (entity-handle-data entity)
          (if groups (append ordinary (list (cons -3 groups))) ordinary))))

(defun %set-dimension-overrides (host entity overrides)
  "Write the ACAD DSTYLE override group for OVERRIDES (an alist (var . value)) onto
DIMENSION ENTITY, replacing any existing one. OVERRIDES NIL clears it. Returns ENTITY."
  (declare (ignore host))
  (%entity-set-xdata-app entity "ACAD" (%dimension-override-xdata overrides))
  entity)

(defun %clear-dimension-overrides (host entity)
  "Remove DIMENSION ENTITY's ACAD DSTYLE override group. Returns ENTITY."
  (declare (ignore host))
  (%entity-set-xdata-app entity "ACAD" nil)
  entity)

;;; --- automatic draw-time override capture (deferred-dimstyle-command) --------
;;;
;;; When a dimension is created, AutoCAD records (in its DSTYLE XData) the DIM*
;;; vars whose current value differs from the value stored in its named style --
;;; so the dimension remembers that it was drawn with modified settings. We do the
;;; same at the single dimension-create choke point (%make-dimension-entity), but
;;; ONLY for scalar vars actually STORED in the style's :dimstyle record: a style
;;; that was never Saved (notably the default Standard, whose bare record carries
;;; no DIM* values) has nothing to compare against, so nothing is captured and
;;; existing dimensions are unaffected. Handle-reference vars (text style /
;;; arrowheads / linetypes) are not captured here.

(defun %dimstyle-record-stored-pairs (host name)
  "The (code . value) pairs stored in the :dimstyle record NAME, or NIL when the
record is absent or carries no stored values."
  (let ((record (cador-find-table-record host :dimstyle name)))
    (and record (remove-if-not #'consp (symbol-table-record-data record)))))

(defun %dimvar-values-equal-p (code a b)
  "True iff two values of the DIM* var at DXF CODE are equal: string-compared for
the text vars (3/4), within a tolerance for a real-typed code, else integer-equal."
  (cond ((member code '(3 4))
         (string= (if (stringp a) a (princ-to-string a))
                  (if (stringp b) b (princ-to-string b))))
        ((%dimvar-code-real-p code)
         (< (abs (- (coerce a 'double-float) (coerce b 'double-float))) 1d-9))
        (t (ignore-errors (= (round a) (round b))))))

(defun %capture-dimension-overrides (host entity)
  "Record on the freshly-created DIMENSION ENTITY the scalar DIM* vars whose current
value differs from the value stored in its named style (the automatic draw-time
override capture). Only vars actually stored in the style record are compared;
returns ENTITY (overrides written via %set-dimension-overrides when any differ)."
  (let* ((name (let ((s (%sysvar-value host "DIMSTYLE" "Standard")))
                 (if (stringp s) s "Standard")))
         (stored (%dimstyle-record-stored-pairs host name))
         (overrides
           (and stored
                (loop for (var . code) in *dimstyle-var-codes*
                      for cell = (cador-sysvar host var)
                      for pair = (and cell (assoc code stored :test #'eql))
                      when (and cell pair
                                (not (%dimvar-values-equal-p
                                      code (sysvar-cell-value cell) (cdr pair))))
                        collect (cons var (sysvar-cell-value cell))))))
    (when overrides
      (%set-dimension-overrides host entity overrides))
    entity))

(defun %dimension-overrides (host entity)
  "Read DIMENSION ENTITY's per-style overrides back as an alist (var-name . value)
from its ACAD DSTYLE XData, or NIL. Reverse-maps each DXF code through
*dimstyle-var-codes*."
  (declare (ignore host))
  (let ((pairs (%entity-xdata-app-pairs entity "ACAD"))
        (result '())
        (state nil))
    (loop with rest = pairs
          while rest
          for p = (pop rest)
          do (cond
               ((and (eql (car p) 1000) (stringp (cdr p)) (string-equal (cdr p) "DSTYLE"))
                (setf state :await-open))
               ((and (eq state :await-open) (eql (car p) 1002)) (setf state :in))
               ((and (eq state :in) (eql (car p) 1002)) (setf state :done))
               ((and (eq state :in) (eql (car p) 1070))
                (let ((var (car (rassoc (cdr p) *dimstyle-var-codes*)))
                      (vp (pop rest)))
                  (when (and var vp)
                    (push (cons var (cdr vp)) result))))))
    (nreverse result)))

(defun %parse-override-value (code token)
  "Parse the DIMOVERRIDE value TOKEN for a var whose DXF group code is CODE: a string
for a text var (3/4), a double for a real-typed code, else a rounded integer."
  (cond ((member code '(3 4)) (%plain-string-token token))
        ((%dimvar-code-real-p code) (%command-token-number token))
        (t (let ((n (%command-token-number token)))
             (and n (round n))))))

(defun %cmd-dimoverride (host tokens)
  "DIMOVERRIDE dimvar value [dimvar value ...] <Enter> <select dims>, or
DIMOVERRIDE Clear <select dims>. Applies / clears per-dimension style overrides,
stored as ACAD DSTYLE XData (see the section header)."
  (cond
    ((%command-option-p (first tokens) "c" "clear")
     (pop tokens)
     (multiple-value-bind (dims rest) (%take-dimensions host tokens)
       (setf tokens rest)
       (dolist (e dims) (%clear-dimension-overrides host e))))
    (t
     (let ((overrides '()))
       (loop for var = (first tokens)
             while (and (stringp var) (plusp (length var)))
             do (pop tokens)
                (let ((valtok (first tokens))
                      (code (cdr (assoc var *dimstyle-var-codes* :test #'string-equal))))
                  (when valtok (pop tokens))
                  (when (and code valtok)
                    (let ((value (%parse-override-value code valtok)))
                      (when value (push (cons var value) overrides))))))
       (when (and (stringp (first tokens)) (string= (first tokens) "")) (pop tokens))
       (multiple-value-bind (dims rest) (%take-dimensions host tokens)
         (setf tokens rest)
         (when overrides
           (dolist (e dims) (%set-dimension-overrides host e (nreverse overrides))))))))
  tokens)

(define-cador-command '("DIMOVERRIDE" "-DIMOVERRIDE") '%cmd-dimoverride)

;;; === DIM* text mutation commands ===========================================
;;;
;;; These edit an EXISTING dimension in place: select it (%take-pick), mutate the
;;; DIMENSION entity's defining groups, and move the matching block member so the
;;; drawn text follows. cador has no dimension associativity / regen yet
;;; (deferred-cadgui-dimension-associativity), so a block rewrite is stable --
;;; nothing re-generates the dimension from its defining geometry and undoes the
;;; edit; when associativity lands these hook into the regen path instead. Spun
;;; out of deferred-cadgui-dimensioning-depth item 6 -- see
;;; deferred-dim-star-mutation-commands.

(defun %dimension-mtext-member (host entity)
  "The MTEXT member of DIMENSION ENTITY's anonymous *D block -- the measurement
text, the one member DIMTEDIT / DIMEDIT move -- or NIL. The block is named by the
entity's group 2; its text member is the sole MTEXT (see %dim-text-member)."
  (let ((block (%entity-group-value entity 2)))
    (when (stringp block)
      (dolist (m (clautolisp.drawing:block-entities (cador-active-drawing host) block))
        (let ((g0 (%entity-group-value m 0)))
          (when (and (stringp g0) (string-equal g0 "MTEXT"))
            (return m)))))))

(defun %move-dimension-text (host entity newpos &key (manual t) (angle nil angle-p))
  "Move DIMENSION ENTITY's measurement text so its midpoint (group 11) is the 2D
point NEWPOS, translating the MTEXT block member by the same delta so the drawn
text follows. MANUAL sets the group-70 'text at a user-defined location' flag
(bit 128) -- a picked point sets it; Left / Right / Center / Home clear it. ANGLE,
when supplied, is the text rotation in RADIANS -- group 53 on the dimension, group
50 on the MTEXT member; 0 restores the default orientation.

;; Vendor: AutoCAD 2022 (probe-dimtedit,
;; probe-results/autocad/ms-windows/20261221T235844Z): a picked point gives group
;; 70 = 160 (32 + bit 128) and group 11 = the point; DIMTEDIT Angle sets group 53 to
;; the rotation in RADIANS (45 deg -> 0.7854). Left / Right / Center keep group 11 at
;; the dimension centre (x unchanged) and clear bit 128 -- see %cmd-dimtedit."
  (let* ((old (or (%dimension-defpoint entity 11) newpos))
         (delta (%v- newpos old))
         (member (%dimension-mtext-member host entity)))
    (%entity-set-group entity 11 (list (first newpos) (second newpos) 0.0d0))
    (let ((g70 (or (%entity-group-value entity 70) 0)))
      (%entity-set-group entity 70 (if manual (logior g70 128) (logandc2 g70 128))))
    (when angle-p
      (%entity-set-group entity 53 (coerce angle 'double-float)))
    (when member
      (let ((mp (%xy (%entity-group-value member 10))))
        (when mp
          (let ((np (%v+ mp delta)))
            (%entity-set-group member 10 (list (first np) (second np) 0.0d0)))))
      (when angle-p
        (%entity-set-group member 50 (coerce angle 'double-float))))
    entity))

(defun %linear-dim-line-geometry (entity)
  "For a linear / aligned / rotated DIMENSION ENTITY, (values DL1 DL2 MID U NRM):
the dimension-line endpoints, its midpoint, the unit direction along it and the
unit normal; NIL for any other dimension type. DL1 / DL2 are the extension origins
(13 / 14) projected onto the dimension line, which passes through group 10 (cador
stores the midpoint there) along the dimension-line direction -- unit(14-13) for an
aligned dimension, (cos g50, sin g50) for a rotated one (group 50 radians)."
  (when (%dimension-linear-base-p entity)
    (let* ((a1 (%dimension-defpoint entity 13))
           (a2 (%dimension-defpoint entity 14))
           (mid (%dimension-defpoint entity 10))
           (aligned (= 1 (logand (or (%entity-group-value entity 70) 0) 7)))
           (g50 (let ((v (%entity-group-value entity 50))) (if (realp v) v 0.0d0)))
           (u (if aligned
                  (let ((d (%v- a2 a1)))
                    (if (< (%vlen d) 1d-9) (list 1.0d0 0.0d0) (%vunit d)))
                  (list (cos g50) (sin g50))))
           (nrm (list (- (second u)) (first u))))
      (flet ((proj (p)
               (%v+ mid (%v* (+ (* (- (first p) (first mid)) (first u))
                                (* (- (second p) (second mid)) (second u)))
                             u))))
        (values (proj a1) (proj a2) mid u nrm)))))

(defun %dim-text-side-normal (entity nrm mid)
  "NRM oriented toward the side the text currently sits on (so a reposition keeps
the text on its side of the dimension line), defaulting to NRM."
  (let ((cur (%dimension-defpoint entity 11)))
    (if (and cur (minusp (+ (* (- (first cur) (first mid)) (first nrm))
                            (* (- (second cur) (second mid)) (second nrm)))))
        (%v* -1.0d0 nrm)
        nrm)))

(defun %set-dimension-text-member-pos (host entity pos)
  "Set DIMENSION ENTITY's MTEXT block member group 10 to the 2D point POS (absolute),
leaving the entity's own groups (incl. the group-11 text midpoint) unchanged. Used to
justify the DRAWN text to a dimension-line end while group 11 stays at the centre, as
the vendor keeps it (AutoCAD 2022: DIMTEDIT Left / Right leave group 11 centred)."
  (let ((m (%dimension-mtext-member host entity)))
    (when m
      (%entity-set-group m 10 (list (first pos) (second pos) 0.0d0)))))

(defun %cmd-dimtedit (host tokens)
  "DIMTEDIT: select a dimension, then reposition / justify its measurement text --
a new location point, or Left / Right / Center / Home / Angle. A picked point places
the text anywhere (any dimension type) and marks it user-placed (group-70 bit 128).
Left / Right / Center / Home reset the text to the centred default along the
dimension line and clear the user-placed flag (linear / aligned / rotated); this
matches the vendor entget, which keeps group 11 at the dimension centre for all four
(AutoCAD 2022, probe-dimtedit). Left / Right additionally justify the DRAWN text (the
MTEXT member) to the dimension-line end -- cador block fidelity; the vendor stores
that horizontal justification outside the probed groups (a DIMJUST / group-280
override: SPEC-UNCERTAIN, deferred). Angle <degrees> rotates the text (group 53,
radians). The text keeps the side of the dimension line it is on."
  (multiple-value-bind (entity pick rest) (%take-pick host tokens)
    (declare (ignore pick))
    (unless (and entity (eq (entity-handle-kind entity) :dimension))
      (return-from %cmd-dimtedit tokens))
    (setf tokens rest)
    (let ((tok (first tokens)))
      (unless tok (return-from %cmd-dimtedit tokens))
      (setf tokens (rest tokens))
      (let ((gap (%dim-text-gap host)))
        (cond
          ((%command-option-p tok "a" "angle")
           (let ((a (%command-token-number (first tokens))))
             (when a
               (setf tokens (rest tokens))
               (%move-dimension-text
                host entity (or (%dimension-defpoint entity 11) (list 0.0d0 0.0d0))
                :manual (logtest (or (%entity-group-value entity 70) 0) 128)
                :angle (* a (/ pi 180))))))
          ((or (%command-option-p tok "l" "left") (%command-option-p tok "r" "right")
               (%command-option-p tok "c" "center") (%command-option-p tok "h" "home"))
           ;; Left / Right / Center / Home: group 11 -> centred default, user-placed
           ;; bit cleared (matches the vendor, which keeps group 11 centred for all
           ;; four). Left / Right then justify the DRAWN MTEXT member to the end.
           (multiple-value-bind (dl1 dl2 mid u nrm) (%linear-dim-line-geometry entity)
             (declare (ignore u))
             (when mid
               (let* ((snorm (%dim-text-side-normal entity nrm mid))
                      (centre (%v+ mid (%v* gap snorm))))
                 (%move-dimension-text host entity centre :manual nil)
                 ;; place the DRAWN member absolutely: ends for Left / Right, centre
                 ;; for Center / Home (group 11 stays at CENTRE for all four).
                 (%set-dimension-text-member-pos
                  host entity
                  (cond ((%command-option-p tok "l" "left") (%v+ dl1 (%v* gap snorm)))
                        ((%command-option-p tok "r" "right") (%v+ dl2 (%v* gap snorm)))
                        (t centre)))))))
          (t
           (let ((p (%command-token-point tok)))
             (when p (%move-dimension-text host entity (%xy p)))))))))
  tokens)

(defun %substitute-substring (needle replacement string)
  "STRING with every occurrence of the non-empty NEEDLE replaced by REPLACEMENT."
  (if (or (null needle) (zerop (length needle)))
      string
      (with-output-to-string (o)
        (loop with n = (length needle) with i = 0
              for p = (search needle string :start2 i)
              do (cond (p (write-string string o :start i :end p)
                          (write-string replacement o)
                          (setf i (+ p n)))
                       (t (write-string string o :start i)
                          (return)))))))

(defun %dim-measurement-text (host entity)
  "The measurement text DIMENSION ENTITY currently shows -- its MTEXT block member's
string -- or \"\" when none. The fallback source of the measured value for a type
%dimension-measurement-text does not recompute."
  (let ((m (%dimension-mtext-member host entity)))
    (or (and m (let ((s (%entity-group-value m 1))) (and (stringp s) s))) "")))

(defun %dimension-measurement-text (host entity)
  "Recompute DIMENSION ENTITY's measurement text from its stored measurement (group
42) and type (group 70) -- the text to show for <> and to restore when a DIMEDIT New
override is cleared, independent of any override currently on the MTEXT member.
Linear / aligned / radius / diameter are recomputed; other types fall back to the
member's current string."
  (let* ((g42 (let ((v (%entity-group-value entity 42))) (if (realp v) v 0.0d0)))
         (type (logand (or (%entity-group-value entity 70) 0) 7)))
    (case type
      ((0 1) (%dim-linear-text host g42))      ; linear / aligned
      (4 (%dim-radial-text host g42 "R"))      ; radius
      (3 (%dim-radial-text host g42 "%%c"))    ; diameter
      (t (%dim-measurement-text host entity))))) ; angular / ordinate / arc: the member

(defun %set-dimension-user-text (host entity text)
  "DIMEDIT New: override DIMENSION ENTITY's measurement text with TEXT, where <>
stands for the measured value and \"\" restores the measurement. Sets group 1 (the
override) on the dimension and the MTEXT member's string (group 1)."
  (let* ((meas (%dimension-measurement-text host entity))
         (shown (if (or (null text) (string= text ""))
                    meas
                    (%substitute-substring "<>" meas text)))
         (member (%dimension-mtext-member host entity)))
    (%entity-set-group entity 1 (or text ""))
    (when member (%entity-set-group member 1 shown))
    entity))

(defun %dimedit-home (host entity)
  "DIMEDIT Home: return ENTITY's text to its default centred position (clearing the
user-placed flag). Linear / aligned / rotated dimensions; others are left as-is."
  (multiple-value-bind (dl1 dl2 mid u nrm) (%linear-dim-line-geometry entity)
    (declare (ignore dl1 dl2 u))
    (when mid
      (%move-dimension-text
       host entity
       (%v+ mid (%v* (%dim-text-gap host) (%dim-text-side-normal entity nrm mid)))
       :manual nil))))

(defun %dimedit-rotate (host entity radians)
  "DIMEDIT Rotate: set ENTITY's text rotation to RADIANS (0 restores horizontal),
keeping the text position."
  (%move-dimension-text
   host entity (or (%dimension-defpoint entity 11) (list 0.0d0 0.0d0))
   :manual (logtest (or (%entity-group-value entity 70) 0) 128)
   :angle radians))

(defun %take-dimensions (host tokens)
  "Collect a selection of DIMENSION entities from the front of TOKENS (repeated
picks), stopping at the first token that is not a dimension pick (an empty token is
consumed as the end of the selection). (values LIST-OF-DIMENSIONS REMAINING)."
  (let ((dims '()))
    (loop
      (when (null tokens) (return))
      (when (and (stringp (first tokens)) (string= (first tokens) ""))
        (setf tokens (rest tokens))              ; the terminating empty response
        (return))
      (multiple-value-bind (e pick rest) (%take-pick host tokens)
        (declare (ignore pick))
        (if (and e (eq (entity-handle-kind e) :dimension))
            (progn (push e dims) (setf tokens rest))
            (return))))
    (values (nreverse dims) tokens)))

(defun %oblique-linear-dimension (host entity theta)
  "Slant linear / aligned DIMENSION ENTITY's extension lines to the obliquing angle
THETA (radians, measured from the dimension-line direction; the perpendicular
default is pi/2), rebuilding the block in place. Each extension line becomes the ray
from its measured origin (group 13 / 14) in the direction U rotated by THETA,
spanning the same perpendicular (normal) extent as before -- DIMEXO above the origin
to DIMEXE beyond the dimension line -- and the dimension line reconnects at the ray
crossings. Matches AutoCAD 2022 (probe-dimoblique): the drawn extension lines tilt to
THETA from the dimension line, and group 52 is NOT changed (it stays at its creation
value -- the vendor stores the obliquing angle outside the base entget). A THETA too
near the dimension-line direction (ray nearly parallel to the line) is a no-op.

;;; Vendor: AutoCAD 2022 (probe-dimoblique,
;;; probe-results/autocad/ms-windows/20261222T011843Z): DIMEDIT Oblique 30 on a
;;; horizontal dimension leaves group 52 = 0 and tilts the extension lines to
;;; (cos 30, sin 30) = U rotated 30 degrees, each the ray from its origin spanning
;;; the same y-extent. The non-horizontal convention (angle from U vs from the UCS X
;;; axis) is unprobed; cador uses from-U, which matches the horizontal evidence."
  (multiple-value-bind (dl1 dl2 mid u nrm) (%linear-dim-line-geometry entity)
    (declare (ignore dl2 mid))
    (when (and dl1 u nrm)
      (let* ((a1 (%dimension-defpoint entity 13))
             (a2 (%dimension-defpoint entity 14))
             (block (%entity-group-value entity 2))
             (layer (%current-layer-name host))
             (exo (%dim-ext-offset host)) (exe (%dim-ext-beyond host))
             (gap (%dim-text-gap host))
             (member (%dimension-mtext-member host entity))
             (text (let ((s (and member (%entity-group-value member 1))))
                     (if (stringp s) s "")))
             ;; dimension-line offset along NRM from A1, and the slanted direction D
             (dloff (+ (* (- (first dl1) (first a1)) (first nrm))
                       (* (- (second dl1) (second a1)) (second nrm))))
             (d (list (- (* (cos theta) (first u)) (* (sin theta) (second u)))
                      (+ (* (sin theta) (first u)) (* (cos theta) (second u)))))
             (dn (+ (* (first d) (first nrm)) (* (second d) (second nrm)))))
        (when (and a1 a2 (stringp block) (> (abs dn) 1d-6))
          (flet ((ray-pt (a off) (%v+ a (%v* (/ off dn) d))))  ; point OFF above A along NRM, on A's ray
            (let* ((ndl1 (ray-pt a1 dloff))
                   (ndl2 (ray-pt a2 dloff))
                   (du (%vunit (%v- ndl2 ndl1)))
                   (nmid (%v* 0.5d0 (%v+ ndl1 ndl2)))
                   (tpos (%v+ nmid (%v* gap nrm)))
                   (members (list
                             (%dim-line-member (ray-pt a1 exo) (ray-pt a1 (+ dloff exe)) layer)
                             (%dim-line-member (ray-pt a2 exo) (ray-pt a2 (+ dloff exe)) layer)
                             (%dim-line-member ndl1 ndl2 layer)
                             (%dim-arrowhead-member host ndl1 du layer)
                             (%dim-arrowhead-member host ndl2 (%v* -1.0d0 du) layer)
                             (%dim-text-member host tpos text layer))))
              (dolist (m (clautolisp.drawing:block-entities (cador-active-drawing host) block))
                (%erase-entity-and-run host m))
              (dolist (data members) (%host-add-entity host data 'command block))
              (%entity-set-group entity 10 (list (first nmid) (second nmid) 0.0d0))
              (unless (logtest (or (%entity-group-value entity 70) 0) 128)
                (%entity-set-group entity 11 (list (first tpos) (second tpos) 0.0d0)))
              entity)))))))

(defun %cmd-dimedit (host tokens)
  "DIMEDIT: edit existing dimensions. Home resets the text to its default position;
New <text> overrides the measurement text (<> = the measured value, \"\" restores
it); Rotate <angle-degrees> rotates the text; Oblique <angle-degrees> slants the
extension lines by an obliquing angle. New / Rotate read their argument before the
selection, Oblique after it (the vendor order); the selection is one or more
dimension picks ended by an empty token.

Home / New / Rotate reuse DIMTEDIT's text-mutation base. Oblique slants the drawn
extension lines to the obliquing angle via %oblique-linear-dimension and, matching
AutoCAD 2022 (probe-dimoblique), does NOT change group 52."
  (let ((opt (first tokens)))
    (unless opt (return-from %cmd-dimedit tokens))
    (setf tokens (rest tokens))
    (cond
      ((%command-option-p opt "h" "home")
       (multiple-value-bind (dims rest) (%take-dimensions host tokens)
         (setf tokens rest)
         (dolist (e dims) (%dimedit-home host e))))
      ((%command-option-p opt "n" "new")
       (let ((text (if (stringp (first tokens)) (pop tokens) "")))
         (multiple-value-bind (dims rest) (%take-dimensions host tokens)
           (setf tokens rest)
           (dolist (e dims) (%set-dimension-user-text host e text)))))
      ((%command-option-p opt "r" "rotate")
       (let ((a (%command-token-number (first tokens))))
         (when a (pop tokens))
         (multiple-value-bind (dims rest) (%take-dimensions host tokens)
           (setf tokens rest)
           (when a (dolist (e dims) (%dimedit-rotate host e (* a (/ pi 180))))))))
      ((%command-option-p opt "o" "oblique")
       (multiple-value-bind (dims rest) (%take-dimensions host tokens)
         (setf tokens rest)
         ;; Vendor (probe-dimoblique, AutoCAD 2022): Oblique slants the drawn
         ;; extension lines to the obliquing angle and does NOT change group 52.
         (let ((a (%command-token-number (first tokens))))
           (when a (pop tokens))
           (when a
             (dolist (e dims)
               (when (%dimension-linear-base-p e)
                 (%oblique-linear-dimension host e (* a (/ pi 180)))))))))))
  tokens)

(defun %linear-dimension-offset (entity nrm)
  "The signed perpendicular offset of linear / aligned DIMENSION ENTITY's dimension
line from its first extension-line origin (group 13), measured along unit normal
NRM: (dimension-line-midpoint - group-13) . NRM. This is the quantity DIMSPACE
equalises."
  (let ((a1 (%dimension-defpoint entity 13))
        (mid (%dimension-defpoint entity 10)))
    (if (and a1 mid)
        (+ (* (- (first mid) (first a1)) (first nrm))
           (* (- (second mid) (second a1)) (second nrm)))
        0.0d0)))

(defun %reposition-linear-dimension (host entity new-off)
  "Move the dimension line of a linear / aligned DIMENSION ENTITY to the signed
perpendicular offset NEW-OFF (along the dimension-line normal) from its extension-
line origins (groups 13 / 14), rebuilding the block geometry (extension lines grow
or shrink, the dimension line / arrowheads / text move) and updating group 10 (the
dimension-line midpoint) and group 11 (text midpoint, unless the text is user-placed
-- group-70 bit 128). The existing measurement string is preserved. The block is
rebuilt in place (its old members are erased and the new ones added under the same
block name), so the entity handle, block reference and DIMSTYLE are unchanged. Used
by DIMSPACE."
  (multiple-value-bind (dl1 dl2 mid u nrm) (%linear-dim-line-geometry entity)
    (declare (ignore dl1 dl2 mid u))
    (when nrm
      (let* ((a1 (%dimension-defpoint entity 13))
             (a2 (%dimension-defpoint entity 14))
             (block (%entity-group-value entity 2))
             (member (%dimension-mtext-member host entity))
             (text (let ((s (and member (%entity-group-value member 1))))
                     (if (stringp s) s "")))
             (user-placed (logtest (or (%entity-group-value entity 70) 0) 128)))
        (when (and a1 a2 (stringp block))
          (let ((ndl1 (%v+ a1 (%v* new-off nrm)))
                (ndl2 (%v+ a2 (%v* new-off nrm))))
            (multiple-value-bind (members nmid ntpos)
                (%linear-dimension-members host a1 a2 ndl1 ndl2 text)
              ;; rebuild in place: erase the old block members, add the new ones
              ;; under the same block name (group 2 unchanged).
              (dolist (m (clautolisp.drawing:block-entities
                          (cador-active-drawing host) block))
                (%erase-entity-and-run host m))
              (dolist (data members) (%host-add-entity host data 'command block))
              (%entity-set-group entity 10 (list (first nmid) (second nmid) 0.0d0))
              (unless user-placed
                (%entity-set-group entity 11 (list (first ntpos) (second ntpos) 0.0d0)))
              entity)))))))

(defun %dimspace-select (host tokens)
  "Read a DIMSPACE-style selection from TOKENS: a base dimension (a linear / aligned /
rotated dimension, the one whose line stays put), then the dimensions to re-space
(DIMENSION picks ended by an empty / absent token; non-linear picks are dropped).
(values BASE OTHERS REST), or (values NIL NIL TOKENS) when the first pick is not a
linear-base dimension."
  (multiple-value-bind (base pick rest) (%take-pick host tokens)
    (declare (ignore pick))
    (if (and base (eq (entity-handle-kind base) :dimension)
             (%dimension-linear-base-p base))
        (let ((others '()) (tokens rest))
          (loop
            (let ((tok (first tokens)))
              (when (or (null tok) (and (stringp tok) (string= tok "")))
                (when tok (setf tokens (rest tokens)))
                (return)))
            (multiple-value-bind (e p r) (%take-pick host tokens)
              (declare (ignore p))
              (if (and e (not (eq r tokens)))
                  (progn
                    (setf tokens r)
                    (when (and (eq (entity-handle-kind e) :dimension)
                               (%dimension-linear-base-p e))
                      (push e others)))
                  (return))))
          (values base (nreverse others) tokens))
        (values nil nil tokens))))

(defun %dimspace-apply (host base others value)
  "Re-space the OTHERS dimensions relative to BASE by VALUE: 0 aligns them all onto
BASE's dimension line (DIM aliGn / DIMSPACE 0); a positive VALUE stacks them outward
from BASE in equal steps (DIM Distribute / DIMSPACE Auto), each side kept on its side,
nearest first. Only linear / aligned / rotated dimensions take part; BASE's own line
stays put."
  (when (and value others)
    (multiple-value-bind (bdl1 bdl2 bmid bu bnrm) (%linear-dim-line-geometry base)
      (declare (ignore bdl1 bdl2 bmid bu))
      (when bnrm
        (let* ((base-off (%linear-dimension-offset base bnrm))
               ;; each other dim's signed offset relative to the base, nearest first,
               ;; each side ranked on its own side.
               (ranked (stable-sort
                        (mapcar (lambda (e)
                                  (cons e (- (%linear-dimension-offset e bnrm)
                                             base-off)))
                                others)
                        (lambda (a b) (< (abs (cdr a)) (abs (cdr b))))))
               (up 0) (down 0))
          (dolist (pair ranked)
            (let* ((d (cdr pair))
                   (rank (if (minusp d) (incf down) (incf up)))
                   (sign (if (minusp d) -1.0d0 1.0d0))
                   (new-off (+ base-off (* sign rank value))))
              (%reposition-linear-dimension host (car pair) new-off))))))))

(defun %cmd-dimspace (host tokens)
  "DIMSPACE: equalise the spacing between the dimension lines of parallel linear /
aligned dimensions. Select a base dimension (its dimension line stays put), then the
dimensions to space (DIMENSION picks, ended by an empty token), then a spacing value
-- a distance, 0 to align them all onto the base's dimension line, or Auto / empty
for the automatic gap (twice the text height, 2*DIMTXT*DIMSCALE). The spaced
dimensions are stacked outward from the base in order of their current perpendicular
distance from it, each side kept on its side. Only linear / aligned / rotated
dimensions (the ones that carry a dimension line) take part.

Vendor: AutoCAD 2022 (probe-dimspace,
probe-results/autocad/ms-windows/20261222T001015Z) -- base at offset 3, others at
3+V, 3+2V for a value V (0 aligns all onto the base; Auto = 2*text height)."
  (multiple-value-bind (base others rest) (%dimspace-select host tokens)
    (if (null base)
        tokens
        (let* ((tok (first rest))
               (auto (or (null tok) (%command-option-p tok "a" "auto")))
               (value (if auto
                          (* 2.0d0 (%dim-text-height host))
                          (%command-token-number tok))))
          (when tok (setf rest (rest rest)))
          (%dimspace-apply host base others value)
          rest))))

(defun %dimension-add-jog (host entity jogpt)
  "Add a jog glyph -- the 'value not to scale' zigzag -- to linear / aligned
DIMENSION ENTITY's block, centred at JOGPT projected onto the dimension line (or the
dimension-line midpoint when JOGPT is NIL). The dimension's own entget is left
unchanged: the jog is block geometry only (AutoCAD 2022, probe-dimjogline). Returns
ENTITY.

Vendor: AutoCAD 2022 (probe-dimjogline, probe-results/autocad/ms-windows/
20261222T095915Z) -- the jog is a 3-segment zigzag (a Z) crossing the dimension line
twice, each diagonal advancing 0.5*DIMTXT along the line, the peak and trough at
+/-0.75*DIMTXT off it: with DIMTXT 2.5 the probe gave (c-1.875,0) -> (c-0.625,+1.875)
-> (c+0.625,-1.875) -> (c+1.875,0), reproduced here with H = the text height. The jog
block edit also materialises the definition points and splits the dimension line in
place; cador leaves the dimension's own entget unchanged and only adds the zigzag as
block geometry. AutoCAD's jog centre headless did not track the supplied point (a
no-viewport artefact), so cador centres the zigzag on the jog projection, the sensible
interactive behaviour."
  (multiple-value-bind (dl1 dl2 mid u nrm) (%linear-dim-line-geometry entity)
    (declare (ignore dl1 dl2))
    (when (and mid u nrm)
      (let* ((block (%entity-group-value entity 2))
             (layer (%current-layer-name host))
             (h (%dim-text-height host))
             (pp (or jogpt mid))
             ;; project the jog point onto the dimension line (through MID along U)
             (s (+ (* (- (first pp) (first mid)) (first u))
                   (* (- (second pp) (second mid)) (second u))))
             (c (%v+ mid (%v* s u)))
             ;; a 3-segment zigzag "Z" across the dimension line, centred at C, to the
             ;; vendor proportions above: on-line ends at +/-0.75*H, peak/trough at
             ;; +/-0.75*H with the crossing legs stepping 0.5*H along the line.
             (pa (%v- c (%v* (* 0.75d0 h) u)))
             (pb (%v+ (%v- c (%v* (* 0.25d0 h) u)) (%v* (* 0.75d0 h) nrm)))
             (pd (%v- (%v+ c (%v* (* 0.25d0 h) u)) (%v* (* 0.75d0 h) nrm)))
             (pe (%v+ c (%v* (* 0.75d0 h) u))))
        (when (stringp block)
          (%host-add-entity host (%dim-line-member pa pb layer) 'command block)
          (%host-add-entity host (%dim-line-member pb pd layer) 'command block)
          (%host-add-entity host (%dim-line-member pd pe layer) 'command block))
        entity))))

(defun %cmd-dimjogline (host tokens)
  "DIMJOGLINE: add the 'value not to scale' jog zigzag to a linear / aligned
dimension's dimension line. Select the dimension, then a jog point (projected onto
the dimension line) or an empty token for the default (the dimension-line midpoint).
The dimension's entget is unchanged -- the jog is block geometry only (AutoCAD 2022,
probe-dimjogline). The [Remove] keyword is accepted but deferred (cador does not tag
jog members, so it cannot reliably remove one yet); it consumes its selection and
leaves the drawing unchanged."
  (let ((tok (first tokens)))
    (when (and tok (%command-option-p tok "r" "remove"))
      (setf tokens (rest tokens))
      (multiple-value-bind (e p r) (%take-pick host tokens)
        (declare (ignore e p))
        (return-from %cmd-dimjogline r))))
  (multiple-value-bind (entity pick rest) (%take-pick host tokens)
    (declare (ignore pick))
    (unless (and entity (eq (entity-handle-kind entity) :dimension)
                 (%dimension-linear-base-p entity))
      (return-from %cmd-dimjogline tokens))
    (setf tokens rest)
    (let* ((tok (first tokens))
           (p (and tok (not (and (stringp tok) (string= tok "")))
                   (%command-token-point tok))))
      (when (and tok (or p (and (stringp tok) (string= tok ""))))
        (setf tokens (rest tokens)))
      (%dimension-add-jog host entity (and p (%xy p)))))
  tokens)

(defun %segment-intersection-point (a b c d)
  "The intersection point of 2D segments A->B and C->D, or NIL if they do not meet
(or are parallel). Points are 2-element lists."
  (let* ((r (list (- (first b) (first a)) (- (second b) (second a))))
         (s (list (- (first d) (first c)) (- (second d) (second c))))
         (rxs (- (* (first r) (second s)) (* (second r) (first s)))))
    (when (> (abs rxs) 1d-12)
      (let* ((qp (list (- (first c) (first a)) (- (second c) (second a))))
             (tt (/ (- (* (first qp) (second s)) (* (second qp) (first s))) rxs))
             (uu (/ (- (* (first qp) (second r)) (* (second qp) (first r))) rxs)))
        (when (and (<= -1d-9 tt (+ 1.0d0 1d-9)) (<= -1d-9 uu (+ 1.0d0 1d-9)))
          (list (+ (first a) (* tt (first r))) (+ (second a) (* tt (second r)))))))))

(defun %dim-block-line-members (host block)
  "The LINE member entities of anonymous dimension block BLOCK (its drawn dimension
and extension lines)."
  (when (stringp block)
    (remove-if-not (lambda (m) (eq (entity-handle-kind m) :line))
                   (clautolisp.drawing:block-entities (cador-active-drawing host) block))))

(defun %break-line-member (host member block p q tol)
  "Cut LINE-member entity MEMBER of BLOCK, removing the portion of its segment
between the projections of points P and Q onto it -- but only when both P and Q lie
within TOL of the member's infinite line. The near piece is kept by trimming MEMBER
in place; an interior gap adds a second LINE member for the far piece (so one line
becomes two, as AutoCAD 2022 does -- probe-dimbreak Manual); a gap spanning the whole
segment erases MEMBER. Returns T when a cut was made."
  (let ((a (%entity-group-value member 10))
        (b (%entity-group-value member 11)))
    (when (and (consp a) (consp b))
      (let* ((ax (first a)) (ay (second a)) (bx (first b)) (by (second b))
             (dx (- bx ax)) (dy (- by ay))
             (len2 (+ (* dx dx) (* dy dy))))
        (when (> len2 1d-12)
          (let ((l (sqrt len2)))
            (flet ((proj (pt) (/ (+ (* (- (first pt) ax) dx) (* (- (second pt) ay) dy)) len2))
                   (perp (pt) (abs (/ (- (* (- (first pt) ax) dy) (* (- (second pt) ay) dx)) l))))
              (when (and (<= (perp p) tol) (<= (perp q) tol))
                (let* ((tp (proj p)) (tq (proj q))
                       (t0 (max 0.0d0 (min tp tq)))
                       (t1 (min 1.0d0 (max tp tq))))
                  (when (and (< t0 t1) (< t0 0.999d0) (> t1 0.001d0))
                    (let ((layer (%entity-group-value member 8))
                          (pt0 (list (+ ax (* t0 dx)) (+ ay (* t0 dy)) 0.0d0))
                          (pt1 (list (+ ax (* t1 dx)) (+ ay (* t1 dy)) 0.0d0)))
                      (cond
                        ((and (<= t0 0.001d0) (>= t1 0.999d0))
                         (%erase-entity-and-run host member))
                        ((<= t0 0.001d0)
                         (%entity-set-group member 10 pt1))
                        ((>= t1 0.999d0)
                         (%entity-set-group member 11 pt0))
                        (t
                         (%entity-set-group member 11 pt0)
                         (%host-add-entity host (%dim-line-member pt1 (list bx by) layer)
                                           'command block)))
                      t)))))))))))

(defun %dimbreak-at-object (host entity block obj)
  "Break DIMENSION ENTITY's drawn lines where crossing object OBJ meets them: at each
intersection, cut a gap of the DIMBREAK break size (centred on the crossing) out of
the member. ENTITY itself and OBJ are left intact.

;;; SPEC-UNCERTAIN: the break-gap size. AutoCAD 2022's DIMBREAK Auto / object mode did
;;; not run under headless accoreconsole (no display/spatial context -- probe-dimbreak
;;; only confirmed Manual two-point breaks), so the exact gap width and whether it
;;; scales by DIMSCALE are unconfirmed. cador uses the DIMBREAK system variable
;;; (default 3.75) times DIMSCALE. See deferred-dim-star-mutation-commands."
  (declare (ignore entity))
  (let ((hg (* 0.5d0 (%dim-var host "DIMBREAK" 3.75d0) (%dim-scale host)))
        (outline (ignore-errors (%entity-outline host obj))))
    (when outline
      (dolist (m (%dim-block-line-members host block))
        (let ((a (%entity-group-value m 10)) (b (%entity-group-value m 11)))
          (when (and (consp a) (consp b))
            (let ((dir (%vunit (list (- (first b) (first a)) (- (second b) (second a)))))
                  (xa (%xy a)) (xb (%xy b)))
              (block done
                (dolist (seg outline)
                  (let ((x (%segment-intersection-point xa xb (first seg) (second seg))))
                    (when x
                      (%break-line-member host m block
                                          (%v- x (%v* hg dir)) (%v+ x (%v* hg dir)) 1d-6)
                      (return-from done))))))))))))

(defun %cmd-dimbreak (host tokens)
  "DIMBREAK: break a linear / aligned dimension's drawn lines where they cross other
objects. Select the dimension, then one of: an object to break at (its crossings),
Auto (break at every crossing object, the default), Manual (two points marking the
gap directly), or Remove (clear the breaks). The crossing objects are left intact.

Vendor: AutoCAD 2022 (probe-dimbreak) -- Manual two-point break splits the crossed
dimension-line member into two pieces with the gap between the points (members
9->10), and stores the break associatively in an ACAD_XDICTIONARY. cador reproduces
the geometry (the gap in the block); it does not model the associative break record,
so Remove rebuilds the dimension's lines clean rather than undoing one break. The
object / Auto gap size is SPEC-UNCERTAIN (see %dimbreak-at-object)."
  (multiple-value-bind (entity pick rest) (%take-pick host tokens)
    (declare (ignore pick))
    (unless (and entity (eq (entity-handle-kind entity) :dimension)
                 (%dimension-linear-base-p entity))
      (return-from %cmd-dimbreak tokens))
    (setf tokens rest)
    (let ((block (%entity-group-value entity 2))
          (tok (first tokens)))
      (cond
        ;; Remove: cador keeps no break record, so rebuild the lines clean.
        ((and tok (%command-option-p tok "r" "remove"))
         (setf tokens (rest tokens))
         (multiple-value-bind (dl1 dl2 mid u nrm) (%linear-dim-line-geometry entity)
           (declare (ignore dl1 dl2 mid u))
           (when nrm
             (%reposition-linear-dimension host entity
                                           (%linear-dimension-offset entity nrm)))))
        ;; Manual: two points marking the gap directly.
        ((and tok (%command-option-p tok "m" "manual"))
         (setf tokens (rest tokens))
         (let ((p (%command-token-point (first tokens))))
           (when p (setf tokens (rest tokens)))
           (let ((q (%command-token-point (first tokens))))
             (when q (setf tokens (rest tokens)))
             (when (and p q (stringp block))
               (let ((tol (max 1d-6 (%dim-text-height host))))
                 (dolist (m (%dim-block-line-members host block))
                   (%break-line-member host m block (%xy p) (%xy q) tol)))))))
        ;; Auto keyword or no token: break at every crossing main-space object.
        ((or (null tok) (%command-option-p tok "a" "auto"))
         (when tok (setf tokens (rest tokens)))
         (when (stringp block)
           (dolist (obj (%selectable-entities host))
             (unless (eq obj entity)
               (%dimbreak-at-object host entity block obj)))))
        ;; otherwise: an explicit crossing object pick.
        (t
         (multiple-value-bind (obj p r) (%take-pick host tokens)
           (declare (ignore p))
           (if (and obj (not (eq r tokens)))
               (progn (setf tokens r)
                      (when (stringp block) (%dimbreak-at-object host entity block obj)))
               (setf tokens (rest tokens)))))))
    tokens))

(defun %add-inspection-frame (host entity shape label rate)
  "Add an inspection-dimension frame to DIMENSION ENTITY's block: a frame around the
measurement text split into three cells -- an inspection LABEL (left), the measurement
(centre), and the inspection RATE (right, a percentage) -- drawn as block geometry.
SHAPE is :round (stadium ends), :angular (pointed ends) or :none (no frame outline,
just the label and rate beside the value). The dimension's own entget is left
unchanged. Returns ENTITY.

;;; STUB: DIMINSPECT is a DIALOG command in AutoCAD / BricsCAD; even the -DIMINSPECT
;;; command-line form opens the Inspection dialog at its Add branch, so it does NOT
;;; run under headless accoreconsole (probe-diminspect: the Add prompt is reached but
;;; cannot be advanced) and its exact frame geometry, cell proportions, text placement
;;; and DXF / xdata storage are UNVERIFIABLE from a vendor. cador draws a reasonable
;;; frame as block geometry with its own CLI order; the precise vendor appearance is
;;; SPEC-UNCERTAIN. See deferred-dim-star-mutation-commands and the cadgui DCL layer,
;;; where the real dialog belongs."
  (multiple-value-bind (dl1 dl2 mid u nrm) (%linear-dim-line-geometry entity)
    (declare (ignore dl1 dl2))
    (when (and mid u nrm)
      (let* ((block (%entity-group-value entity 2))
             (layer (%current-layer-name host))
             (member (%dimension-mtext-member host entity))
             (tp (or (and member (%entity-group-value member 10)) mid))
             (h (%dim-text-height host))
             (hh (* 0.9d0 h)) (cell (* 2.6d0 h)) (hw (* 1.5d0 cell))
             (phi (atan (second nrm) (first nrm)))
             (members '()))
        (when (stringp block)
          (flet ((pt (a b) (%v+ (%xy tp) (%v+ (%v* a u) (%v* b nrm)))))
            (let ((tl (pt (- hw) hh)) (tr (pt hw hh))
                  (bl (pt (- hw) (- hh))) (br (pt hw (- hh))))
              (unless (eq shape :none)
                ;; top and bottom edges
                (push (%dim-line-member tl tr layer) members)
                (push (%dim-line-member bl br layer) members)
                ;; two cell dividers
                (push (%dim-line-member (pt (- (* 0.5d0 cell)) hh)
                                        (pt (- (* 0.5d0 cell)) (- hh)) layer) members)
                (push (%dim-line-member (pt (* 0.5d0 cell) hh)
                                        (pt (* 0.5d0 cell) (- hh)) layer) members)
                (ecase shape
                  (:round
                   ;; semicircular stadium caps, radius HH, centred on the edges
                   (push (%dim-arc-member (pt (- hw) 0.0d0) hh phi (+ phi pi) layer) members)
                   (push (%dim-arc-member (pt hw 0.0d0) hh (+ phi pi) (+ phi (* 2 pi)) layer) members))
                  (:angular
                   ;; pointed ends: a vertex beyond each edge
                   (let ((lv (pt (- (+ hw (* 0.7d0 hh))) 0.0d0))
                         (rv (pt (+ hw (* 0.7d0 hh)) 0.0d0)))
                     (push (%dim-line-member tl lv layer) members)
                     (push (%dim-line-member lv bl layer) members)
                     (push (%dim-line-member tr rv layer) members)
                     (push (%dim-line-member rv br layer) members)))))
              ;; label (left cell) and rate (right cell) text
              (when (and (stringp label) (plusp (length label)))
                (push (%dim-text-member host (pt (- cell) (- (* 0.4d0 h))) label layer) members))
              (when (and (stringp rate) (plusp (length rate)))
                (push (%dim-text-member host (pt cell (- (* 0.4d0 h)))
                                        (concatenate 'string rate "%") layer) members))))
          (dolist (data (nreverse members))
            (%host-add-entity host data 'command block)))
        entity))))

(defun %cmd-diminspect (host tokens)
  "DIMINSPECT: add (or remove) inspection data on a linear / aligned dimension -- a
frame around the measurement text holding an inspection label and an inspection rate
(percentage). Select the dimension, then Add (the default) or Remove; for Add, a
shape [Round/Angular/None], a label (empty for none) and a rate (default 100).

cador's CLI order is [dimension] [Add|Remove] [Round|Angular|None] [label] [rate].
AutoCAD / BricsCAD drive this through a dialog (even -DIMINSPECT opens it at the Add
branch and will not run headless -- probe-diminspect), so the exact vendor frame and
storage are SPEC-UNCERTAIN; cador draws a reasonable frame as block geometry and
leaves the dimension's entget unchanged. Remove rebuilds the dimension's lines clean
(cador keeps no inspection record). See %add-inspection-frame."
  (multiple-value-bind (entity pick rest) (%take-pick host tokens)
    (declare (ignore pick))
    (unless (and entity (eq (entity-handle-kind entity) :dimension)
                 (%dimension-linear-base-p entity))
      (return-from %cmd-diminspect tokens))
    (setf tokens rest)
    (let ((tok (first tokens)))
      (cond
        ((and tok (%command-option-p tok "r" "remove"))
         (setf tokens (rest tokens))
         (multiple-value-bind (dl1 dl2 mid u nrm) (%linear-dim-line-geometry entity)
           (declare (ignore dl1 dl2 mid u))
           (when nrm
             (%reposition-linear-dimension host entity
                                           (%linear-dimension-offset entity nrm)))))
        (t
         ;; optional leading Add keyword
         (when (and tok (%command-option-p tok "a" "add"))
           (setf tokens (rest tokens)))
         (let ((shape (let ((s (first tokens)))
                        (cond ((and s (%command-option-p s "a" "angular"))
                               (setf tokens (rest tokens)) :angular)
                              ((and s (%command-option-p s "n" "none"))
                               (setf tokens (rest tokens)) :none)
                              ((and s (%command-option-p s "r" "round"))
                               (setf tokens (rest tokens)) :round)
                              (t :round))))
               (label (if (stringp (first tokens)) (pop tokens) ""))
               (rate (if (stringp (first tokens)) (pop tokens) "100")))
           (%add-inspection-frame host entity shape label rate)))))
    tokens))

(defun %qdim-stations (pts key)
  "PTS (2D points) sorted ascending by KEY (#'first or #'second) and de-duplicated by
KEY within tolerance -- the distinct dimension stations along the chosen axis."
  (let ((sorted (sort (copy-list pts) #'< :key key))
        (out '()))
    (dolist (p sorted (nreverse out))
      (when (or (null out) (> (abs (- (funcall key p) (funcall key (first out)))) 1d-6))
        (push p out)))))

(defun %qdim-entity-points (host entity)
  "The endpoints of ENTITY's outline, as 2D points -- the candidate dimension
stations QDIM extracts from a selected object."
  (let ((pts '()))
    (dolist (seg (ignore-errors (%entity-outline host entity)) pts)
      (push (first seg) pts)
      (push (second seg) pts))))

(defun %qdim-mode (tok)
  "Fold a QDIM mode-keyword token to a keyword (the vendors' option letters C S B O R D
P E T), defaulting to :continuous for NIL and NIL for an unrecognised token."
  (cond ((null tok)                                  :continuous)
        ((%command-option-p tok "c" "continuous")    :continuous)
        ((%command-option-p tok "s" "staggered")     :staggered)
        ((%command-option-p tok "b" "baseline")      :baseline)
        ((%command-option-p tok "o" "ordinate")      :ordinate)
        ((%command-option-p tok "r" "radius")        :radius)
        ((%command-option-p tok "d" "diameter")      :diameter)
        ((%command-option-p tok "p" "datumpoint")    :datumpoint)
        ((%command-option-p tok "e" "edit")          :edit)
        ((%command-option-p tok "t" "settings")      :settings)
        (t                                           nil)))

(defun %qdim-axis-stations (host ents)
  "(values HORIZ-P STATIONS): the endpoints of ENTS' outlines sorted and de-duplicated
along their dominant axis (HORIZ-P = the X extent dominates, so the stations run along
X and the dimensions are horizontal)."
  (let ((pts '()))
    (dolist (e ents) (setf pts (append pts (%qdim-entity-points host e))))
    (if (rest pts)
        (let* ((xs (mapcar #'first pts)) (ys (mapcar #'second pts))
               (xr (- (reduce #'max xs) (reduce #'min xs)))
               (yr (- (reduce #'max ys) (reduce #'min ys)))
               (horiz (>= xr yr)))
          (values horiz (%qdim-stations pts (if horiz #'first #'second))))
        (values t nil))))

(defun %qdim-continuous (host horiz stations pos)
  "Continuous: a linear dimension between each consecutive station pair, the dimension
line through POS. Vendor-confirmed on AutoCAD 2022 (probe-qdim)."
  (loop for (a b) on stations while b
        do (let ((p3 (if horiz
                         (list (/ (+ (first a) (first b)) 2.0d0) (second pos))
                         (list (first pos) (/ (+ (second a) (second b)) 2.0d0)))))
             (%build-linear-dimension host a b p3 nil))))

(defun %qdim-baseline (host horiz stations pos)
  "Baseline: from the first station, a linear dimension to each later station, the
dimension lines stacked DIMDLI*DIMSCALE apart starting at POS and marching away from
the geometry. Vendor: AutoCAD 2022 (probe-qdim, probe-results/autocad/ms-windows/
20261222T085431Z) -- over stations 0/10/25 QDIM Baseline makes two dimensions sharing
the first extension origin (13=0,0) measuring 10 and 25, the dimension lines at y=5
then y=8.75 (step 3.75 = DIMDLI*DIMSCALE), exactly this geometry."
  (when stations
    (let* ((s0 (first stations))
           (step (* (%dim-var host "DIMDLI" 3.75d0) (%dim-scale host)))
           (dir (if horiz
                    (if (>= (second pos) (second s0)) 1.0d0 -1.0d0)
                    (if (>= (first pos) (first s0)) 1.0d0 -1.0d0)))
           (i 0))
      (dolist (s (rest stations))
        (let ((p3 (if horiz
                      (list (/ (+ (first s0) (first s)) 2.0d0)
                            (+ (second pos) (* dir i step)))
                      (list (+ (first pos) (* dir i step))
                            (/ (+ (second s0) (second s)) 2.0d0)))))
          (%build-linear-dimension host s0 s p3 nil)
          (incf i))))))

(defun %qdim-ordinate (host horiz stations pos &optional datum)
  "Ordinate: an ordinate dimension at each station, the leader reaching POS's level, so
a horizontal-axis set reads each station's X (vertical leaders) and a vertical-axis set
each station's Y. DATUM (2D, optional) is the QDIM datumPoint ordinate origin, offsetting
every measurement. Vendor: AutoCAD 2022 (probe-qdim, 20261222T085431Z) -- over stations
0/10/25 QDIM Ordinate makes three ordinate dimensions (type &7=6, X-datum) measuring
0/10/25, each with feature 13=(station) and leader 14=(station.x, POS.y), exactly this
geometry; _datumPoint (0,0) then _Ordinate reproduced the same (20261222T103418Z), so the
datum offsets the measured value and (0,0) is the default."
  (dolist (s stations)
    (let ((leader (if horiz
                      (list (first s) (second pos))     ; vertical leader   -> X-datum
                      (list (first pos) (second s)))))   ; horizontal leader -> Y-datum
      (%build-ordinate-dimension host s leader datum))))

(defun %qdim-staggered (host horiz stations pos)
  "Staggered: nested linear dimensions, the stations paired SYMMETRICALLY FROM THE CENTRE
OUTWARD -- the central pair innermost, out to (first, last) -- each dimension line stepped
one DIMDLI*DIMSCALE further from the geometry. For N stations it makes floor(N/2) linear
dimensions: pair j (j counted from the outside) spans STATIONS[j]..STATIONS[N-1-j] and sits
at offset (m-1-j)*step from POS's level (so the central pair is at POS, the outermost
furthest out); the middle station of an odd set is left unpaired.

Vendor: AutoCAD 2022 (probe-results/autocad/ms-windows, QDIM _Staggered over 2/4/6 stations,
2026-12-25; DIMDLI=3.75, position (0,5)). N=4 (0,10,25,40) -> (10,25) at y=5 and (0,40) at
y=8.75; N=6 (0,10,25,40,60,85) -> (25,40)@y5, (10,60)@y8.75, (0,85)@y12.5 -- exactly this
pairing and DIMDLI step. (accoreconsole drops the trailing station of an odd set -- a
headless display artifact; the normative rule, applied here, pairs centre-out and leaves the
true middle station unpaired. See deferred-dim-star-mutation-commands.issue.) BricsCAD V26
cannot drive QDIM chaining modes non-interactively at all, so AutoCAD is the normative
reference for this mode."
  (when (rest stations)
    (let* ((v (coerce stations 'vector))
           (n (length v))
           (m (floor n 2))
           (step (* (%dim-var host "DIMDLI" 3.75d0) (%dim-scale host)))
           (dir (if horiz
                    (if (>= (second pos) (second (aref v 0))) 1.0d0 -1.0d0)
                    (if (>= (first pos) (first (aref v 0))) 1.0d0 -1.0d0))))
      (dotimes (j m)
        (let* ((a (aref v j))                 ; left station of pair j
               (b (aref v (- n 1 j)))          ; right station of pair j
               (off (* dir (- m 1 j) step))    ; innermost pair (j=m-1) at POS, outward steps
               (p3 (if horiz
                       (list (/ (+ (first a) (first b)) 2.0d0) (+ (second pos) off))
                       (list (+ (first pos) off) (/ (+ (second a) (second b)) 2.0d0)))))
          (%build-linear-dimension host a b p3 nil))))))

(defun %qdim-radial (host ents leader diameter-p)
  "Radius (DIAMETER-P nil) or diameter (DIAMETER-P t): one radial dimension per circle/
arc in ENTS, the text toward LEADER (non-circular entities are skipped). Vendor: AutoCAD
2022 (probe-qdim, 20261222T085431Z) -- over two circles (r 5 and r 3) QDIM Radius makes
two radius dimensions measuring 5 and 3, and QDIM Diameter two diameter dimensions
measuring 10 and 6: one radial dimension per round object. Cross-confirmed on BricsCAD
V26 (probe-results/bricscad/macos/20261222T095416Z), the one QDIM mode-family BricsCAD's
command-line QDIM reproduces non-interactively."
  (dolist (e ents)
    (ignore-errors (%build-radial-dimension host e leader diameter-p))))

(defun %qdim-nearest-station (stations axis-key coord)
  "The station in STATIONS whose AXIS-KEY coordinate is nearest COORD (NIL if none)."
  (let ((best nil) (bestd nil))
    (dolist (s stations best)
      (let ((d (abs (- (funcall axis-key s) coord))))
        (when (or (null bestd) (< d bestd))
          (setf best s bestd d))))))

(defun %qdim-edit-stations (horiz stations tokens)
  "Run the QDIM Edit sub-loop over TOKENS, returning (values EDITED-STATIONS REMAINING-TOKENS).
Mirrors AutoCAD / BricsCAD QDIM Edit, which shows the candidate dimension points as X marks
and lets you prune or extend them before dimensioning. Starting in Remove mode, a point token
removes the station nearest it along the dominant axis (clicking an X mark); Add switches to
add mode, where a point token inserts that point as a new station; Remove switches back; eXit
(or an empty / absent token) ends the sub-loop. The edited set is re-sorted and de-duplicated
along the axis, so the series mode read next dimensions exactly the surviving points."
  (let ((axis-key (if horiz #'first #'second))
        (edited (copy-list stations))
        (submode :remove))
    (loop
      (let ((tok (first tokens)))
        (cond
          ((or (null tok) (and (stringp tok) (string= tok "")))
           (when tok (setf tokens (rest tokens)))
           (return))
          ((%command-token-point tok)
           (let* ((pt (%xy (%command-token-point tok)))
                  (coord (funcall axis-key pt)))
             (ecase submode
               (:remove (let ((victim (%qdim-nearest-station edited axis-key coord)))
                          (when victim
                            (setf edited (remove victim edited :test #'equal :count 1)))))
               (:add (push pt edited)))
             (setf tokens (rest tokens))))
          ((%command-option-p tok "a" "add")    (setf submode :add    tokens (rest tokens)))
          ((%command-option-p tok "r" "remove") (setf submode :remove tokens (rest tokens)))
          ((%command-option-p tok "x" "exit")   (setf tokens (rest tokens)) (return))
          ;; an unrecognised keyword (the series mode) leaves Edit WITHOUT consuming it
          (t (return)))))
    (values (%qdim-stations edited axis-key) tokens)))

(defun %qdim-build-series (host mode horiz stations pos datum)
  "Build the linear QDIM series MODE over STATIONS with the dimension line through POS.
Shared by the plain series path and the Edit path (which passes the edited station set)."
  (when (and stations (member mode '(:continuous :baseline :ordinate :staggered)))
    (let ((p (%xy pos)))
      (ecase mode
        (:continuous (%qdim-continuous host horiz stations p))
        (:baseline   (%qdim-baseline host horiz stations p))
        (:staggered  (%qdim-staggered host horiz stations p))
        (:ordinate   (%qdim-ordinate host horiz stations p datum))))))

(defun %cmd-qdim (host tokens)
  "QDIM: quick dimension a selection set. Select geometry (one or more picks ended by an
empty token), an optional mode keyword (Continuous the default), then a dimension-line
position point. cador implements the non-interactive series modes:

  Continuous  a linear dimension between each consecutive station (vendor-confirmed,
              probe-qdim on AutoCAD 2022: stations 0/10/25 -> dims 10 and 15);
  Baseline    a linear dimension from the first station to each later one, stacked;
  Staggered   nested linear dimensions, the stations paired centre-outward and the
              dimension lines stepped DIMDLI apart (see %qdim-staggered);
  Ordinate    an ordinate dimension at each station reading its coordinate;
  Radius      a radius dimension for each circle/arc in the selection;
  Diameter    a diameter dimension for each circle/arc in the selection.

cador extracts the geometry's endpoints as stations, picks the axis from their dominant
extent (X -> horizontal, Y -> vertical), and sorts/de-duplicates them. All five modes
are vendor-confirmed on AutoCAD 2022 (probe-qdim, probe-results/autocad/ms-windows/
20261222T085431Z): stations 0/10/25 give Continuous 10+15, Baseline 10+25 (stacked
DIMDLI apart), Ordinate 0/10/25, and two circles r5/r3 give Radius 5+3, Diameter 10+6.
Staggered is now implemented too (%qdim-staggered), its centre-outward pairing + DIMDLI
step characterised on AutoCAD 2022 (QDIM _Staggered over 2/4/6 stations, 2026-12-25):
BricsCAD V26 cannot drive any chaining mode non-interactively, so AutoCAD is the normative
reference.

  Edit        prune / extend the candidate stations before dimensioning (see
              %qdim-edit-stations), then a fresh series mode + position dimension the
              surviving points.

Two modifier keywords are consumed before the series mode (probed on both vendors,
20261222T103418Z / 20261222T103610Z): datumPoint <pt> sets the ordinate datum (the
origin an Ordinate series measures from -- AutoCAD-drivable, _datumPoint then _Ordinate);
seTtings <priority> is the associative snap priority (Endpoint / Intersection) -- cador
snaps to endpoints, so the keyword is accepted and consumed, Intersection not yet
modelled. Only axis-aligned runs are exercised -- a diagonal run would need aligned
dimensions (SPEC-UNCERTAIN)."
  (let ((ents '()))
    ;; selection set: picks until an empty / absent token
    (loop
      (let ((tok (first tokens)))
        (when (or (null tok) (and (stringp tok) (string= tok "")))
          (when tok (setf tokens (rest tokens)))
          (return)))
      (multiple-value-bind (e p r) (%take-pick host tokens)
        (declare (ignore p))
        (if (and e (not (eq r tokens)))
            (progn (setf tokens r) (push e ents))
            (progn (setf tokens (rest tokens)) (return)))))
    (unless ents (return-from %cmd-qdim tokens))
    ;; modifier keywords consumed before the series mode: datumPoint <pt> sets the
    ;; ordinate datum; seTtings <priority> sets the associative snap priority.
    (let ((datum nil))
      (loop
        (let ((ktok (first tokens)))
          (cond
            ((and ktok (not (%command-token-point ktok)) (eq (%qdim-mode ktok) :datumpoint))
             (setf tokens (rest tokens))
             (let ((d (%command-token-point (first tokens))))
               (when d (setf datum (%xy d) tokens (rest tokens)))))
            ((and ktok (not (%command-token-point ktok)) (eq (%qdim-mode ktok) :settings))
             (setf tokens (rest tokens))
             ;; associative priority Endpoint / Intersection -- cador snaps to
             ;; endpoints, so the keyword is accepted and consumed (Intersection is
             ;; not yet modelled).
             (when (and (first tokens) (not (%command-token-point (first tokens))))
               (setf tokens (rest tokens))))
            (t (return)))))
      ;; the series mode keyword (a point here is the position, Continuous the default)
      (let* ((ktok (first tokens))
             (keyword-p (and ktok (not (%command-token-point ktok))))
             (mode (if keyword-p (%qdim-mode ktok) :continuous)))
        (when keyword-p (setf tokens (rest tokens)))
        (if (eq mode :edit)
            ;; Edit: prune / extend the candidate stations, then read a FRESH series mode
            ;; (Continuous the default) and the dimension-line position, dimensioning the
            ;; surviving points. The station set is the one QDIM would use for a linear series.
            (multiple-value-bind (horiz stations) (%qdim-axis-stations host ents)
              (multiple-value-bind (edited rest-tokens)
                  (%qdim-edit-stations horiz stations tokens)
                (setf tokens rest-tokens)
                (let* ((k2 (first tokens))
                       (kw2-p (and k2 (not (%command-token-point k2))))
                       (mode2 (if kw2-p (%qdim-mode k2) :continuous)))
                  (when kw2-p (setf tokens (rest tokens)))
                  (let ((pos (%command-token-point (first tokens))))
                    (when pos (setf tokens (rest tokens)))
                    (when pos
                      (%qdim-build-series host mode2 horiz edited pos datum))))))
            (let ((pos (%command-token-point (first tokens))))
              (when pos (setf tokens (rest tokens)))
              (when pos
                (case mode
                  ((:radius :diameter)
                   (%qdim-radial host (reverse ents) (%xy pos) (eq mode :diameter)))
                  ((:continuous :baseline :ordinate :staggered)
                   (multiple-value-bind (horiz stations) (%qdim-axis-stations host ents)
                     (%qdim-build-series host mode horiz stations pos datum)))
                  ;; NIL / unrecognised -> no-op
                  (t nil))))))))
  tokens)

;;; --- dimension regeneration: DIMREGEN / DIMASSOC / DIM Update ---------------
;;;
;;; A dimension stores its defining geometry (the group-13/14 extension origins, the
;;; group-10 dimension-line point, the group-50 rotation) separately from its drawn
;;; *D block. Regeneration recomputes the measurement (group 42) and rebuilds the
;;; block from that stored geometry using the CURRENT dimension style -- the same
;;; in-place block rewrite DIMEDIT Oblique uses (erase the old members, add fresh ones
;;; to the same block). This is what DIM Update and DIMREGEN need, and the foundation
;;; the associative-dimension work (deferred-cadgui-dimension-associativity) builds on:
;;; once a dimension tracks its defining OBJECTS, a geometry change updates 13/14 and a
;;; regen recomputes. Every dimension family now regenerates: linear / aligned / rotated,
;;; ordinate, radius / diameter, 3-point angular, arc-length, and jogged (foreshortened
;;; radius) -- each recovers its defining geometry from the entget defpoints, and follows a
;;; live defining object when one is associated (true associativity, DIMASSOC = 2).

(defun %all-dimensions (host)
  "All top-level DIMENSION entities in the active space (block members excluded)."
  (remove-if-not (lambda (e) (eq (entity-handle-kind e) :dimension))
                 (%selectable-entities host)))

(defun %regen-linear-dimension (host entity)
  "Regenerate a linear / aligned / rotated DIMENSION ENTITY in place: recompute its
measurement and rebuild its *D block from the stored extension origins (13 / 14), the
dimension-line point (group 10) and the rotation (group 50), using the CURRENT
dimension style. A user text override (group 1) is re-applied; manually placed text
(group-70 bit 128) keeps its position. Returns ENTITY, or NIL when a defining point is
missing."
  (let* ((g70 (or (%entity-group-value entity 70) 0))
         (type (logand g70 7))
         (a1 (%dimension-defpoint entity 13))
         (a2 (%dimension-defpoint entity 14))
         (p3 (let ((p (%entity-group-value entity 10))) (and (consp p) (%xy p))))
         (block (%entity-group-value entity 2))
         (override (let ((s (%entity-group-value entity 1)))
                     (and (stringp s) (plusp (length s)) s))))
    (when (and (member type '(0 1)) a1 a2 p3 (stringp block))
      (let ((aligned-p (= type 1))
            (rotation (and (= type 0)
                           (let ((r (%entity-group-value entity 50)))
                             (and (realp r) (%num r))))))
        (multiple-value-bind (b1 b2 dl1 dl2 measurement)
            (%linear-dimension-geometry a1 a2 p3 aligned-p rotation)
          (declare (ignore b1 b2))
          (let ((shown (let ((meas (%dim-linear-text host measurement)))
                         (if override (%substitute-substring "<>" meas override) meas))))
            (multiple-value-bind (members mid tpos)
                (%linear-dimension-members host a1 a2 dl1 dl2 shown)
              (dolist (m (clautolisp.drawing:block-entities
                          (cador-active-drawing host) block))
                (%erase-entity-and-run host m))
              (dolist (data members) (%host-add-entity host data 'command block))
              (%entity-set-group entity 42 (coerce measurement 'double-float))
              (%entity-set-group entity 10 (list (first mid) (second mid) 0.0d0))
              (unless (logtest g70 128)
                (%entity-set-group entity 11 (list (first tpos) (second tpos) 0.0d0)))
              entity)))))))

(defun %regen-ordinate-dimension (host entity)
  "Regenerate an ordinate DIMENSION in place from its stored origin (group 10), feature
(group 13) and leader endpoint (group 14), recomputing the coordinate measurement with
the current dimension style. X-datum (measures FEATURE.x) vs Y-datum (FEATURE.y) is
group-70 bit 64. A user text override (group 1) is re-applied. Returns ENTITY or NIL."
  (let* ((g70 (or (%entity-group-value entity 70) 0))
         (origin (%dimension-defpoint entity 10))
         (feature (%dimension-defpoint entity 13))
         (leader (%dimension-defpoint entity 14))
         (block (%entity-group-value entity 2)))
    (when (and (= (logand g70 7) 6) origin feature leader (stringp block))
      (let* ((x-datum (logtest g70 64))
             (measurement (if x-datum
                              (- (first feature) (first origin))
                              (- (second feature) (second origin))))
             (override (let ((s (%entity-group-value entity 1)))
                         (and (stringp s) (plusp (length s)) s)))
             (shown (let ((m (%dim-linear-text host measurement)))
                      (if override (%substitute-substring "<>" m override) m)))
             (layer (%dimension-layer-name host))
             (gap (%dim-text-gap host))
             (members (list (%dim-line-member feature leader layer)
                            (%dim-text-member
                             host (list (+ (first leader) gap) (second leader)) shown layer))))
        (dolist (m (clautolisp.drawing:block-entities (cador-active-drawing host) block))
          (%erase-entity-and-run host m))
        (dolist (data members) (%host-add-entity host data 'command block))
        (%entity-set-group entity 42 (coerce measurement 'double-float))
        entity))))

(defun %regen-radial-dimension (host entity)
  "Regenerate a radius (group-70 type 4) or diameter (type 3) DIMENSION in place,
recomputing the measurement with the current dimension style. When the dimension is
associated with a live circle / arc (DIMASSOC = 2, recorded at creation), the centre and
radius are taken from that LIVE object -- true associativity: a moved circle drags the
dimension with it, a resized circle moves the arc point to the new radius. Otherwise they
are recovered from the dimension's own stored defpoints (centre + arc point in groups 10 /
15). A user text override (group 1) is re-applied. Returns ENTITY or NIL."
  (let* ((g70 (or (%entity-group-value entity 70) 0))
         (type (logand g70 7))
         (diameter-p (= type 3))
         (p15 (%dimension-defpoint entity 15))
         (g10 (%dimension-defpoint entity 10))
         (tpos (%dimension-defpoint entity 11))
         (block (%entity-group-value entity 2)))
    (when (and (member type '(3 4)) p15 g10 tpos (stringp block))
      ;; Recover centre + radius from the stored defpoints. Radius: group 10 is the
      ;; centre. Diameter: group 10 is the point opposite group 15, so the centre is their
      ;; midpoint.
      (multiple-value-bind (center radius)
          (if diameter-p
              (values (list (* 0.5d0 (+ (first g10) (first p15)))
                            (* 0.5d0 (+ (second g10) (second p15))))
                      (* 0.5d0 (%vlen (%v- p15 g10))))
              (values g10 (%vlen (%v- p15 g10))))
        (when (> radius 1d-9)
          (let* ((u (%vunit (%v- p15 center)))
                 (nrm (list (- (second u)) (first u)))
                 (gap (%dim-text-gap host))
                 ;; text position = leader + gap*nrm (see %build-radial-dimension), so
                 ;; recover the leader (text/dim-line location) by inverting that.
                 (leader (%v- tpos (%v* gap nrm))))
            ;; true associativity: recompute centre + radius from the live defining object
            (let ((live (%dim-associated-defining-entity host entity)))
              (when live
                (multiple-value-bind (lc lr) (%dim-circle-center-radius live)
                  (when (and lc (> lr 1d-9))
                    (setf leader (%v+ leader (%v- lc center)))  ; follow a moved circle
                    (setf center lc radius lr)))))
            (let* ((override (let ((s (%entity-group-value entity 1)))
                               (and (stringp s) (plusp (length s)) s)))
                   (measurement (if diameter-p (* 2.0d0 radius) radius))
                   (text (let ((m (%dim-radial-text host measurement
                                                    (if diameter-p "%%c" "R"))))
                           (if override (%substitute-substring "<>" m override) m))))
              (multiple-value-bind (members defpoint newtpos p1 extra)
                  (%radial-dimension-members host center radius leader diameter-p text)
                (declare (ignore extra))
                (dolist (m (clautolisp.drawing:block-entities (cador-active-drawing host) block))
                  (%erase-entity-and-run host m))
                (dolist (data members) (%host-add-entity host data 'command block))
                (%entity-set-group entity 42 (coerce measurement 'double-float))
                (%entity-set-group entity 10 (list (first defpoint) (second defpoint) 0.0d0))
                (%entity-set-group entity 11 (list (first newtpos) (second newtpos) 0.0d0))
                ;; keep the stored arc point (group 15) in step with the recomputed
                ;; geometry, so the non-associative fallback stays consistent
                (%entity-set-group entity 15 (list (first p1) (second p1) 0.0d0))
                entity))))))))

(defun %regen-jogged-dimension (host entity)
  "Regenerate a jogged (foreshortened) radius DIMENSION (group-70 type 4,
AcDbRadialDimensionLarge) in place. Recovers the centre (group 10), the chord point
(group 15) and the centre override (group 13) from the stored defpoints and the dimension-
line location from the text position (group 11); when the dimension is associated with a
live circle / arc (DIMASSOC = 2), the centre and radius are taken from that LIVE object and
the placement (override, dimension line) is translated by the centre delta -- true
associativity. The chord direction is preserved from the stored group 15 and rescaled to the
new radius (so the AutoCAD-vs-BricsCAD divergence on WHERE 15 sits is irrelevant to regen);
the jog vertex (group 14) is re-derived as midpoint(13,15), the vendor rule. The visible jog
kink is re-rendered from DIMASZ, since the vendors do not store the user's jog location.
Returns ENTITY or NIL."
  (let* ((center (%dimension-defpoint entity 10))
         (arcpt (%dimension-defpoint entity 15))
         (override (%dimension-defpoint entity 13))
         (tpos (%dimension-defpoint entity 11))
         (block (%entity-group-value entity 2)))
    (when (and center arcpt override tpos (stringp block))
      (let* ((radius (%vlen (%v- arcpt center)))
             (u (if (> radius 1d-9) (%vunit (%v- arcpt center)) (list 1.0d0 0.0d0)))
             (gap (%dim-text-gap host))
             (nrm (list (- (second u)) (first u)))
             ;; invert tpos = dimline + gap*nrm (see %jogged-dimension-geometry)
             (dimline (%v- tpos (%v* gap nrm))))
        (when (> radius 1d-9)
          ;; true associativity: recompute centre + radius from the live defining object,
          ;; dragging the leader placement with a moved circle.
          (let ((live (%dim-associated-defining-entity host entity)))
            (when live
              (multiple-value-bind (lc lr) (%dim-circle-center-radius live)
                (when (and lc (> lr 1d-9))
                  (let ((delta (%v- lc center)))
                    (setf override (%v+ override delta))
                    (setf dimline (%v+ dimline delta)))
                  (setf center lc radius lr)))))
          ;; re-render the visible jog kink: midpoint of the override -> dimension-line
          ;; segment, pushed perpendicular by a jog size (DIMASZ). The vendors do not store
          ;; the user's jog location, so it is derived identically at every regen.
          (let* ((mid (list (* 0.5d0 (+ (first override) (first dimline)))
                            (* 0.5d0 (+ (second override) (second dimline)))))
                 (seg (%v- dimline override))
                 (perp (if (> (%vlen seg) 1d-9)
                           (let ((su (%vunit seg))) (list (- (second su)) (first su)))
                           (list 0.0d0 1.0d0)))
                 (jog (%v+ mid (%v* (%dim-arrow-size host) perp)))
                 (layer (%dimension-layer-name host)))
            (multiple-value-bind (members newarcpt newtpos jogv)
                (%jogged-dimension-geometry host center radius override dimline jog layer)
              (dolist (m (clautolisp.drawing:block-entities (cador-active-drawing host) block))
                (%erase-entity-and-run host m))
              (dolist (data members) (%host-add-entity host data 'command block))
              (%entity-set-group entity 42 (coerce radius 'double-float))
              (%entity-set-group entity 10 (list (first center) (second center) 0.0d0))
              (%entity-set-group entity 11 (list (first newtpos) (second newtpos) 0.0d0))
              (%entity-set-group entity 13 (list (first override) (second override) 0.0d0))
              (%entity-set-group entity 14 (list (first jogv) (second jogv) 0.0d0))
              (%entity-set-group entity 15 (list (first newarcpt) (second newarcpt) 0.0d0))
              entity)))))))

(defun %regen-angular-dimension (host entity)
  "Regenerate a 3-point angular DIMENSION (group-70 type 5) in place from its stored
geometry: group 15 = angle vertex, 13 / 14 = the ray endpoints, 10 = the dimension-arc
location. Recomputes the members, the measured angle (group 42) and the text position
(group 11) with the current dimension style. Returns ENTITY or NIL."
  (let* ((v (%dimension-defpoint entity 15))
         (p1 (%dimension-defpoint entity 13))
         (p2 (%dimension-defpoint entity 14))
         (loc (%dimension-defpoint entity 10))
         (block (%entity-group-value entity 2)))
    (when (and v p1 p2 loc (stringp block))
      (multiple-value-bind (members tpos deg)
          (%angular-dimension-members host (%xy v) (%xy p1) (%xy p2) (%xy loc))
        (dolist (m (clautolisp.drawing:block-entities (cador-active-drawing host) block))
          (%erase-entity-and-run host m))
        (dolist (data members) (%host-add-entity host data 'command block))
        (%entity-set-group entity 42 (coerce deg 'double-float))
        (%entity-set-group entity 11 (list (first tpos) (second tpos) 0.0d0))
        entity))))

(defun %regen-arc-dimension (host entity)
  "Regenerate an arc-length DIMENSION (group-70 type 5, AcDbArcDimension subclass) in
place. When the dimension is associated with a live arc (DIMASSOC = 2), the centre and the
measured-arc endpoints are taken from that LIVE arc -- true associativity. Otherwise they
are recovered from the stored geometry: group 15 = arc centre, 13 / 14 = the measured-arc
endpoints, 10 = a point on the dimension arc (giving its radius). Recomputes the members,
the measured length (group 42), the defpoints and the text position with the current
dimension style. A user text override (group 1) is re-applied. Returns ENTITY or NIL."
  (let* ((center (%dimension-defpoint entity 15))
         (p0 (%dimension-defpoint entity 13))
         (p1 (%dimension-defpoint entity 14))
         (g10 (%dimension-defpoint entity 10))
         (block (%entity-group-value entity 2)))
    (when (and center p0 p1 g10 (stringp block))
      ;; true associativity: recompute centre + measured-arc endpoints from the live arc
      (let ((live (%dim-associated-defining-entity host entity)))
        (when live
          (multiple-value-bind (lc lr) (%dim-circle-center-radius live)
            (multiple-value-bind (la0 la1) (%entity-arc-angles live)
              (when (and lc (> lr 1d-9) la0)
                (setf g10 (%v+ g10 (%v- lc center))   ; dimension arc follows the centre
                      center lc
                      p0 (%v+ lc (list (* lr (cos la0)) (* lr (sin la0))))
                      p1 (%v+ lc (list (* lr (cos la1)) (* lr (sin la1))))))))))
      (let ((radius (%vlen (%v- p0 center)))
            (dr (max 1d-9 (%vlen (%v- g10 center)))))
        (when (> radius 1d-9)
          (let* ((a0 (atan (- (second p0) (second center)) (- (first p0) (first center))))
                 (a1 (atan (- (second p1) (second center)) (- (first p1) (first center))))
                 (sweep (mod (- a1 a0) (* 2 pi)))
                 (arclen (* radius sweep))
                 (override (let ((s (%entity-group-value entity 1)))
                             (and (stringp s) (plusp (length s)) s)))
                 (text (let ((m (%dim-linear-text host arclen)))
                         (if override (%substitute-substring "<>" m override) m))))
            (multiple-value-bind (members defpoint tpos q0 q1)
                (%arc-dimension-members host center radius a0 a1 dr text)
              (declare (ignore q0 q1))
              (dolist (m (clautolisp.drawing:block-entities (cador-active-drawing host) block))
                (%erase-entity-and-run host m))
              (dolist (data members) (%host-add-entity host data 'command block))
              (%entity-set-group entity 42 (coerce arclen 'double-float))
              (%entity-set-group entity 10 (list (first defpoint) (second defpoint) 0.0d0))
              (%entity-set-group entity 11 (list (first tpos) (second tpos) 0.0d0))
              ;; keep the stored defpoints in step for the non-associative fallback
              (%entity-set-group entity 13 (list (first p0) (second p0) 0.0d0))
              (%entity-set-group entity 14 (list (first p1) (second p1) 0.0d0))
              (%entity-set-group entity 15 (list (first center) (second center) 0.0d0))
              entity)))))))

(defun %regen-dimension (host entity)
  "Regenerate DIMENSION ENTITY from its stored defining geometry with the current
dimension style, in place. Linear / aligned / rotated (type 0 / 1), ordinate (6),
radius / diameter (4 / 3), 3-point angular (5, AcDbAngular subclass), arc-length
(5, AcDbArcDimension) and jogged radius (4, AcDbRadialDimensionLarge) dimensions are all
regenerated. Type 5 and type 4 each cover two subclasses, told apart by the group-100
marker (%dimension-has-subclass-p): type 5 is arc-length vs angular, and type 4 is jogged
(AcDbRadialDimensionLarge) vs plain radius. Returns ENTITY when regenerated, else NIL."
  (when (eq (entity-handle-kind entity) :dimension)
    ;; point-picking families (linear / aligned / ordinate / angular): re-derive the
    ;; associated stored defpoints from their live objects before recomputing. No-op for
    ;; the radius / diameter / arc families (they override inside their own regen).
    (%dim-apply-point-associativity host entity)
    (let ((type (logand (or (%entity-group-value entity 70) 0) 7)))
      (case type
        ((0 1) (%regen-linear-dimension host entity))
        (6 (%regen-ordinate-dimension host entity))
        ((3 4) (if (%dimension-has-subclass-p entity "AcDbRadialDimensionLarge")
                   (%regen-jogged-dimension host entity)
                   (%regen-radial-dimension host entity)))
        (5 (if (%dimension-has-subclass-p entity "AcDbArcDimension")
               (%regen-arc-dimension host entity)
               (%regen-angular-dimension host entity)))
        (t nil)))))

(defun %cmd-dimregen (host tokens)
  "DIMREGEN: regenerate every dimension -- rebuild its block and recompute its
measurement from its stored defining geometry, using the current dimension style.
Honours DIMASSOC: with DIMASSOC 0 (dimensions non-associative / exploded) it does
nothing. Every dimension type regenerates: linear / aligned / rotated, ordinate, radius /
diameter, 3-point angular, arc-length and jogged radius. Takes no arguments."
  (let ((assoc (let ((v (%sysvar-value host "DIMASSOC" 2))) (if (realp v) v 2))))
    (when (> assoc 0)
      (dolist (e (%all-dimensions host)) (%regen-dimension host e))))
  tokens)

(define-cador-command "DIMREGEN" '%cmd-dimregen)

;;; --- DIM: the general interactive dimensioning command ----------------------

(defun %dim-read-point (tokens)
  "Pop one point token from TOKENS: (values 2D-POINT REST) when the first token is
a point, else (values NIL TOKENS) leaving TOKENS untouched."
  (let ((p (%command-token-point (first tokens))))
    (if p (values (%xy p) (rest tokens)) (values nil tokens))))

(defun %dim-build-for-kind (host entity kind type-override p3 &optional rotation)
  "Build the DIM dimension for ENTITY of KIND at placement P3, honouring the per-object
TYPE-OVERRIDE keyword (NIL = the kind's inferred default). Each override routes to the
GEOMETRY of the vendor-confirmed standalone builder: :aligned -> DIMALIGNED, :radius /
:diameter -> DIMRADIUS / DIMDIAMETER, :arclength -> DIMARC. ROTATION (radians, line
only) forces a horizontal / vertical / rotated linear dimension. Returns the DIMENSION
entity (for a following Text / Angle override), or NIL for an unsupported kind."
  (case kind
    (:line (multiple-value-bind (a b) (%line-ends entity)
             (%build-linear-dimension host a b p3 (eq type-override :aligned) rotation)))
    (:circle (%build-radial-dimension host entity p3 (not (eq type-override :radius))))
    (:arc (case type-override
            (:diameter  (%build-radial-dimension host entity p3 t))
            (:arclength (%build-arc-dimension host entity p3))
            (t          (%build-radial-dimension host entity p3 nil))))
    (otherwise nil)))

(defun %cmd-dim (host tokens)
  "DIM: the general interactive dimensioning command (AutoCAD 2016+ / BricsCAD). It
reads an object pick or a point and INFERS the dimension type, looping until an
empty token (Enter / Escape) ends it:
  - a LINE   -> a linear dimension (horizontal / vertical chosen by the placement
    point, as DIMLINEAR), its two endpoints the extension-line origins; an Aligned
    keyword before the placement makes it an aligned dimension instead;
  - a CIRCLE -> a diameter dimension by default; a Radius keyword before the
    placement makes it a radius dimension;
  - an ARC   -> a radius dimension by default; Diameter or arc Length before the
    placement make it a diameter or an arc-length dimension;
  - a bare point in empty space -> the first extension-line origin of a linear
    dimension, the second origin then the dimension-line location following.
After each one the loop prompts again, so one DIM invocation dimensions many
objects. A leading option keyword delegates to the matching standalone command,
which reads its own input from the stream and returns here so the loop continues:
  Angular (A) -> DIMANGULAR, Baseline (B) -> DIMBASELINE,
  Continue (C) -> DIMCONTINUE, Ordinate (O) -> DIMORDINATE.

clautolisp deviation (not part of the normative specification): AutoCAD and
BricsCAD drive DIM by live on-screen hover and preview -- you see the pending
dimension follow the cursor and the object highlight before you click. cador reads
exactly those picks from the command stream (the cadgui pick loop feeds them), so
the command behaves identically headless and interactive.

;;; SPEC-UNCERTAIN: the DIM per-object sub-keyword FLOW cannot be confirmed headless
;;; and diverges between vendors (probe-dim + probe-qdim, 2026-12-22,
;;; probe-results/autocad/ms-windows/20261222T103418Z +
;;; probe-results/bricscad/macos/20261222T103610Z): AutoCAD's DIM does not drive from
;;; scripted accoreconsole tokens at all (LASTPROMPT stays \"Cot:\", 0 dims), and
;;; BricsCAD's DIM infers the type and offers only [Angle/Text] at the placement
;;; prompt -- it has no per-object Radius/Diameter/Aligned keywords. So this is a
;;; case-3 (symmetric) divergence in the FLOW; cador adopts a documented superset,
;;; routing each override to the GEOMETRY of the standalone DIMRADIUS / DIMDIAMETER /
;;; DIMARC / DIMALIGNED builder, which IS vendor-confirmed. The Text <string> and
;;; Angle <deg> overrides BricsCAD offers at its placement prompt are read (in any
;;; order) before the placement point and applied to the built dimension through the
;;; DIMEDIT New / Rotate machinery. A picked line also takes a forced-orientation
;;; keyword before the placement: Horizontal, Vertical, or Rotated <degrees> -- the
;;; dimension line is forced to that angle and the measurement is the projection onto
;;; it (0 and 90 are the Horizontal / Vertical special cases). A picked arc / circle
;;; takes a Jogged keyword before the placement: then P3 is the centre override and two
;;; further points (the dimension-line location and the jog) make a jogged radius
;;; dimension (DIMJOGGED). Not yet modelled: the Update housekeeping option, which needs
;;; the deferred dimension regen -- deferred-cadgui-dimension-associativity. Layer, Undo,
;;; aliGn and Distribute ARE modelled: Layer <name> sets the DIMLAYER sysvar (a \".\" or
;;; empty name resets to the
;;; current layer) which every dimension builder now reads; Undo erases the last
;;; dimension this DIM invocation created; aliGn and Distribute share the DIMSPACE
;;; geometry (base dimension + dimensions to re-space), aliGn putting them all onto the
;;; base's line (spacing 0) and Distribute stacking them outward by an Offset value or
;;; an Equal / automatic gap. A non line/arc/circle object, or an unrecognised token,
;;; ends the command."
  (let ((created '()))                           ; dimensions DIM built, newest first (Undo)
   (loop
    (let ((token (first tokens)))
      (when (null token) (return))              ; Enter / Escape / exhausted
      (cond
        ((%command-option-p token "l" "lay" "layer")
         ;; Layer: set DIMLAYER (a "." or empty name resets to the current layer). Every
         ;; dimension builder reads DIMLAYER, so this redirects the dimensions to follow.
         (pop tokens)
         (let ((name (first tokens)))
           (when (stringp name)
             (pop tokens)
             (if (or (string= name "") (string= name "."))
                 (cador-set-sysvar host "DIMLAYER" "use current")
                 (progn (%ensure-layer host name)
                        (cador-set-sysvar host "DIMLAYER" name))))))
        ((%command-option-p token "u" "undo")
         ;; Undo: erase the last dimension this DIM invocation created.
         (pop tokens)
         (when created (%erase-entity-and-run host (pop created))))
        ((%command-option-p token "update")
         ;; Update: reapply the current dimension style to the selected dimensions by
         ;; regenerating them (DIMASSOC-independent -- an explicit restyle). Only the
         ;; regenerable types change today.
         (pop tokens)
         (multiple-value-bind (dims rest) (%take-dimensions host tokens)
           (setf tokens rest)
           (dolist (e dims) (%regen-dimension host e))))
        ((%command-option-p token "g" "align")
         ;; aliGn: select a base dimension and the dimensions to align, then put them
         ;; all onto the base's dimension line (DIMSPACE with spacing 0).
         (pop tokens)
         (multiple-value-bind (base others rest) (%dimspace-select host tokens)
           (setf tokens rest)
           (when base (%dimspace-apply host base others 0.0d0))))
        ((%command-option-p token "d" "dist" "distribute")
         ;; Distribute: select a base and the dimensions to distribute, then read the
         ;; method -- a number is the Offset spacing, Equal / Auto / empty the automatic
         ;; equal gap (2*text height); the lines stack outward from the base.
         (pop tokens)
         (multiple-value-bind (base others rest) (%dimspace-select host tokens)
           (setf tokens rest)
           (when base
             (let* ((tok (first tokens))
                    (auto (or (null tok)
                              (%command-option-p tok "e" "equal" "a" "auto")))
                    (value (if auto
                               (* 2.0d0 (%dim-text-height host))
                               (%command-token-number tok))))
               (when tok (setf tokens (rest tokens)))
               (%dimspace-apply host base others value)))))
        ((%command-option-p token "a" "ang" "angular")
         (setf tokens (%cmd-dimangular  host (rest tokens))))
        ((%command-option-p token "b" "base" "baseline")
         (setf tokens (%cmd-dimbaseline host (rest tokens))))
        ((%command-option-p token "c" "cont" "continue")
         (setf tokens (%cmd-dimcontinue host (rest tokens))))
        ((%command-option-p token "o" "ord" "ordinate")
         (setf tokens (%cmd-dimordinate host (rest tokens))))
        (t
         (multiple-value-bind (entity pick rest) (%take-pick host tokens)
           (cond
             (entity
              (setf tokens rest)
              (let ((kind (entity-handle-kind entity))
                    (type-override nil) (rotation nil) (text nil) (angle nil) (stop nil))
                ;; options between the pick and the placement, in any order: the
                ;; per-object type keyword plus the Text / Angle overrides BricsCAD
                ;; offers at its placement prompt ([Angle/Text]).
                (loop
                  (let ((tok (first tokens)))
                    (cond
                      ((null tok) (setf stop t) (return))         ; Enter -> end command
                      ((%command-token-point tok) (return))        ; placement reached
                      ((%command-option-p tok "t" "text")
                       (pop tokens)
                       (setf text (if (stringp (first tokens)) (pop tokens) "")))
                      ((%command-option-p tok "an" "angle")
                       (pop tokens)
                       (let ((n (%command-token-number (first tokens))))
                         (when n (pop tokens) (setf angle n))))
                      ((and (member kind '(:circle :arc))
                            (%command-option-p tok "r" "radius"))
                       (pop tokens) (setf type-override :radius))
                      ((and (member kind '(:circle :arc))
                            (%command-option-p tok "d" "diameter"))
                       (pop tokens) (setf type-override :diameter))
                      ((and (eq kind :arc)
                            (%command-option-p tok "l" "length" "arclength"))
                       (pop tokens) (setf type-override :arclength))
                      ((and (member kind '(:circle :arc))
                            (%command-option-p tok "j" "jog" "jogged"))
                       (pop tokens) (setf type-override :jogged))
                      ((and (eq kind :line) (%command-option-p tok "al" "aligned"))
                       (pop tokens) (setf type-override :aligned))
                      ((and (eq kind :line)
                            (%command-option-p tok "h" "hor" "horizontal"))
                       (pop tokens) (setf rotation 0.0d0))
                      ((and (eq kind :line)
                            (%command-option-p tok "v" "ver" "vertical"))
                       (pop tokens) (setf rotation (/ pi 2.0d0)))
                      ((and (eq kind :line)
                            (%command-option-p tok "r" "ro" "rot" "rotated"))
                       ;; Rotated <degrees>: dimension line forced to that angle.
                       (pop tokens)
                       (let ((n (%command-token-number (first tokens))))
                         (when n (pop tokens) (setf rotation (* n (/ pi 180.0d0))))))
                      (t (setf stop t) (return)))))        ; unknown token -> end command
                (when stop (return))
                (multiple-value-bind (p3 rest2) (%dim-read-point tokens)
                  (if (null p3)
                      (return)
                      (progn
                        (setf tokens rest2)
                        (let ((dim (if (eq type-override :jogged)
                                       ;; Jogged (DIMJOGGED): P3 is the centre override;
                                       ;; then the dimension-line location and the jog.
                                       (multiple-value-bind (dl ra) (%dim-read-point tokens)
                                         (when dl
                                           (multiple-value-bind (jg rb) (%dim-read-point ra)
                                             (when jg
                                               (setf tokens rb)
                                               (%build-jogged-dimension host entity p3 dl jg)))))
                                       (%dim-build-for-kind host entity kind type-override
                                                            p3 rotation))))
                          (unless dim (return))     ; unsupported object / no points -> end
                          (push dim created)
                          (when text  (%set-dimension-user-text host dim text))
                          (when angle (%dimedit-rotate host dim
                                                       (* angle (/ pi 180.0d0))))))))))
             (pick
              ;; a bare point (no object there) -> first extension-line origin
              (setf tokens rest)
              (multiple-value-bind (p2 rest2) (%dim-read-point tokens)
                (if (null p2)
                    (return)
                    (multiple-value-bind (p3 rest3) (%dim-read-point rest2)
                      (if (null p3)
                          (return)
                          (progn (setf tokens rest3)
                                 (push (%build-linear-dimension host pick p2 p3 nil)
                                       created)))))))
             (t (return)))))))))               ; unrecognised token -> end
  tokens)

(define-cador-command "DIMLINEAR"   '%cmd-dimlinear)
(define-cador-command "DIMALIGNED"  '%cmd-dimaligned)
(define-cador-command "DIMRADIUS"   '%cmd-dimradius)
(define-cador-command "DIMDIAMETER" '%cmd-dimdiameter)
(define-cador-command "DIMARC"      '%cmd-dimarc)
(define-cador-command "DIMJOGGED"   '%cmd-dimjogged)
(define-cador-command "DIMCENTER"   '%cmd-dimcenter)
(define-cador-command "DIMANGULAR"  '%cmd-dimangular)
(define-cador-command "DIMORDINATE" '%cmd-dimordinate)
(define-cador-command "DIMCONTINUE" '%cmd-dimcontinue)
(define-cador-command "DIMBASELINE" '%cmd-dimbaseline)
(define-cador-command "DIMTEDIT"    '%cmd-dimtedit)
(define-cador-command "DIMEDIT"     '%cmd-dimedit)
(define-cador-command "DIMSPACE"    '%cmd-dimspace)
(define-cador-command "DIMJOGLINE"  '%cmd-dimjogline)
(define-cador-command "DIMBREAK"    '%cmd-dimbreak)
(define-cador-command '("DIMINSPECT" "-DIMINSPECT") '%cmd-diminspect)
(define-cador-command "QDIM"        '%cmd-qdim)
(define-cador-command '("DIM" "DIMENSION") '%cmd-dim)
(define-cador-command '("DIMSTYLE" "-DIMSTYLE") '%cmd-dimstyle)
(define-cador-command "LEADER"      '%cmd-leader)
(define-cador-command "QLEADER"     '%cmd-qleader)
