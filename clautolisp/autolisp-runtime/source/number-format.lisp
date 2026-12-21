(in-package #:clautolisp.autolisp-runtime)

;;;; Pure number-formatting primitives shared by RTOS / ANGTOS (in
;;;; autolisp-builtins-core) and the dimension-text builder (in cador).
;;;; Extracted here so both layers call ONE implementation of the mode /
;;;; precision / DIMZIN formatting instead of duplicating it. The functions
;;;; are pure -- every dialect / unit-mode / zero-suppression choice is passed
;;;; in as an argument -- so they carry no RTOS sysvar or dialect lookups;
;;;; those stay with the callers in autolisp-builtins-core.

(defun %round-half-away (x)
  "X rounded to the nearest integer, halves AWAY from zero -- what AutoCAD
and BricsCAD do in RTOS: (rtos 2.5 4 0) is \"3\\\"\" and (rtos -0.5 2 0) is
\"-1\" on both (probe-results 20260831T130043Z / 20260906T190558Z). CL's
ROUND goes to even, which printed 2.5 as 2 and 0.5 as 0."
  (if (minusp x)
      (- (floor (+ (- x) 1/2)))
      (floor (+ x 1/2))))

(defun %apply-dimzin-decimal (s dimzin)
  "Apply DIMZIN decimal zero-suppression to a fixed-point RTOS string S.
For decimal output only two DIMZIN bits are meaningful (the feet/inch
bits 0-3 are architectural):

  - bit 3 (value 8): suppress trailing zeros — \"12.5000\" -> \"12.5\",
    \"12.0000\" -> \"12\" (a now-empty fraction drops its point);
  - bit 2 (value 4): suppress a leading zero in the integer part —
    \"0.5000\" -> \".5000\", \"-0.5000\" -> \"-.5000\".

DIMZIN 0 (the default) leaves S untouched. autolisp-spec rtos Notes;
system-variables.issue 'Coupling'."
  (let ((suppress-trailing (logbitp 3 dimzin))
        (suppress-leading   (logbitp 2 dimzin))
        (result s))
    ;; Trailing zeros only matter when there is a fractional part.
    (when (and suppress-trailing (find #\. result))
      (setf result (string-right-trim "0" result))
      (when (and (plusp (length result))
                 (char= (char result (1- (length result))) #\.))
        (setf result (subseq result 0 (1- (length result))))))
    (when suppress-leading
      (cond
        ((and (>= (length result) 2)
              (char= (char result 0) #\0)
              (char= (char result 1) #\.))
         (setf result (subseq result 1)))
        ((and (>= (length result) 3)
              (char= (char result 0) #\-)
              (char= (char result 1) #\0)
              (char= (char result 2) #\.))
         (setf result (concatenate 'string "-" (subseq result 2))))))
    result))

(defun %inches->whole-fraction (inches p)
  "Split the non-negative real INCHES into whole units and a reduced
fraction NUMER/DENOM whose denominator is 2^max(0,P) — the AutoCAD
LUPREC-as-power-of-two convention for architectural (mode 4) and
fractional (mode 5) RTOS output (LUPREC 4 => 1/16, LUPREC 8 => 1/256).
Rounds to the nearest 1/DENOM, halves away from zero; rounding that lands
on a full unit carries into WHOLE. Returns (values WHOLE NUMER DENOM);
NUMER is 0 when there is no fractional part."
  (let* ((pp (max 0 p))
         (denom (expt 2 pp))
         (ticks (%round-half-away (* (rational inches) denom)))
         (whole (floor ticks denom))
         (numer (- ticks (* whole denom))))
    (if (zerop numer)
        (values whole 0 denom)
        (let ((g (gcd numer denom)))
          (values whole (/ numer g) (/ denom g))))))

(defun %feet-and-inches (neg feet inches-text inches-zero-p dimzin)
  "Assemble RTOS feet-and-inches output (modes 3 and 4) per DIMZIN's
feet/inch code, (LOGAND DIMZIN 3), as Autodesk documents it:

  0  suppress zero feet and precisely zero inches
  1  include zero feet and precisely zero inches
  2  include zero feet, suppress zero inches
  3  include zero inches, suppress zero feet

Code 0 is MEASURED on AutoCAD and BricsCAD (both run with DIMZIN 8, whose
feet/inch code is 0): (rtos 0.5 4 2) => 1/2\", (rtos 100 3 2) => 8'-4\",
(rtos 0.0 4 2) => 0\" -- when both would go, the inches stay. Codes 1-3
and exactly-zero inches are the documented behaviour, pending the probe
cases added to probes/sources/probe-rtos.lsp. NEG adds a leading `-',
which a value that rounds to zero does not get."
  (let* ((code (logand dimzin 3))
         (feet-zero (zerop feet))
         (show-feet (not (and feet-zero (member code '(0 3)))))
         (show-inches (not (and inches-zero-p (member code '(0 2))))))
    (when (and (not show-feet) (not show-inches))
      (setf show-inches t))              ; never an empty string: 0"
    (with-output-to-string (s)
      (when (and neg (not (and feet-zero inches-zero-p)))
        (write-char #\- s))
      (when show-feet
        (format s "~D'" feet)
        (when show-inches (write-char #\- s)))
      (when show-inches
        (format s "~A\"" inches-text)))))

(defun %format-decimal-real (n p)
  "Fixed-point (decimal) formatting for RTOS / ANGTOS: P places after
the point, but with NO trailing decimal point when P is 0 — AutoCAD's
`(rtos 1.6 2 0)` is \"2\", not CL's `~,0F` \"2.\". P is clamped to
non-negative. system-variables.issue, 'rtos/distance float-format'."
  (let ((s (format nil "~,vF" (max 0 p) n)))
    (if (and (plusp (length s))
             (char= (char s (1- (length s))) #\.))
        (subseq s 0 (1- (length s)))
        s)))

(defun %format-scientific-real (n p &optional half-even keep-negative-zero)
  "Scientific (mode 1) formatting for RTOS in AutoCAD style: uppercase
E, an always-signed exponent zero-padded to at least two digits, e.g.
`(rtos 100.0 1 2)' => \"1.00E+02\". CL's bare `~E' would emit the
double-float exponent marker (\"1.00d+2\") with an unpadded exponent;
the ~E exponent-digits (2) and exponent-char ('E) parameters fix both.
Exponents wider than two digits expand as needed (e.g. \"1.00E+100\").
system-variables.issue, 'rtos/distance float-format'.

Computed on the exact rational, not with CL's ~E: ~E printed precision 0
as \"3.E+00\" and chose the exponent of a zero mantissa differently on CCL
and SBCL (ccl-suite-failures.issue). Measured (probes/sources/probe-rtos.lsp,
AutoCAD 2022 + BricsCAD, 2026-10-03): precision 0 has NO decimal point --
(rtos 2.5 1 0) is \"3E+00\", (rtos 0.0 1 0) \"0E+00\"; a tie rounds AWAY
from zero on AutoCAD (\"3E+00\") but to EVEN on BricsCAD (\"2E+00\"), so
HALF-EVEN selects the BricsCAD rule."
  (let* ((p (max 0 p))
         (x (abs (rational n)))
         (e 0)
         (ticks 0))
    (unless (zerop x)
      ;; 10^e <= x < 10^(e+1), found exactly.
      (setf e (floor (log (coerce x 'double-float) 10)))
      (loop while (< x (expt 10 e)) do (decf e))
      (loop while (>= x (expt 10 (1+ e))) do (incf e))
      (let ((scaled (* (/ x (expt 10 e)) (expt 10 p))))
        (setf ticks (if half-even (round scaled) (%round-half-away scaled))))
      ;; 9.99 at precision 1 rounds to 10.0: renormalise to 1.0E+(e+1).
      (when (>= ticks (expt 10 (1+ p)))
        (setf ticks (/ ticks 10) e (1+ e))))
    (let ((digits (format nil "~v,'0D" (1+ p) ticks)))
      ;; KEEP-NEGATIVE-ZERO: BricsCAD keeps the sign of a negative zero,
      ;; (rtos (- 0.0) 1 2) is \"-0.00E+00\" on V26 macOS (on Windows
      ;; (- 0.0) is +0.0: \"0.00E+00\"); probe-print-nil-zero.lsp, 2026-12-10.
      (format nil "~:[~;-~]~A~:[~*~;.~A~]E~:[+~;-~]~2,'0D"
              (or (and (minusp n) (plusp ticks))
                  (and keep-negative-zero (zerop n)
                       (minusp (float-sign (float n 1d0)))))
              (subseq digits 0 1)
              (plusp p) (subseq digits 1)
              (minusp e) (abs e)))))

(defun %format-engineering-real (n p unitmode &optional (dimzin 0))
  "RTOS mode 3 (engineering): feet and decimal inches. N is a length in
inches; P (LUPREC) is the number of decimal places on the inches part.
The inches are rounded (halves away from zero) BEFORE the feet are split
off, so 11.999 at P 2 carries into 1'-0\". DIMZIN's decimal bits (8:
trailing zeros, 4: a leading zero) apply to the inches, its feet/inch code
to the assembly (%FEET-AND-INCHES). UNITMODE has no visible effect.
Measured: (rtos 17.5 3 2) => 1'-5.5\" under DIMZIN 8, 1'-5.50\" under 0."
  (declare (ignore unitmode))
  (let* ((pp (max 0 p))
         (scale (expt 10 pp))
         (ticks (%round-half-away (* (rational (abs n)) scale)))
         (feet (floor ticks (* 12 scale)))
         (inch-ticks (- ticks (* feet 12 scale)))
         (inches-text (%apply-dimzin-decimal
                       (%format-decimal-real (/ inch-ticks scale) pp)
                       dimzin)))
    (%feet-and-inches (minusp n) feet inches-text (zerop inch-ticks) dimzin)))

(defun %format-architectural-real (n p unitmode &optional (dimzin 0))
  "RTOS mode 4 (architectural): feet and fractional inches, the fraction
denominator being 2^P (LUPREC). The inches are `W N/D' with a fraction,
`W' without; a zero W before a fraction is dropped when the feet are
(measured: (rtos 0.5 4 2) => 1/2\", (rtos 123456.789 4 2) =>
10288'-0 3/4\"). UNITMODE 0 separates W from the fraction with a space,
1 with a hyphen (the re-readable input form). DIMZIN's feet/inch code
decides the zero feet / zero inches (%FEET-AND-INCHES). Canonical
AutoCAD example: (rtos 17.5 4 2) => \"1'-5 1/2\\\"\"."
  (multiple-value-bind (total numer denom) (%inches->whole-fraction (abs n) p)
    (multiple-value-bind (feet whole) (floor total 12)
      (let* ((sep (if (and unitmode (plusp unitmode)) "-" " "))
             (show-feet (not (and (zerop feet) (member (logand dimzin 3) '(0 3)))))
             (inches-text
               (cond ((zerop numer) (format nil "~D" whole))
                     ((and (zerop whole) (not show-feet)) (format nil "~D/~D" numer denom))
                     (t (format nil "~D~A~D/~D" whole sep numer denom)))))
        (%feet-and-inches (minusp n) feet inches-text
                          (and (zerop whole) (zerop numer)) dimzin)))))

(defun %format-fractional-real (n p unitmode)
  "RTOS mode 5 (fractional): whole units and a reduced fraction with
denominator 2^P (LUPREC); no feet. Rounds halves away from zero (measured:
(rtos 2.5 5 0) => 3, (rtos -0.5 5 0) => -1). UNITMODE 0 uses a space
between the whole part and the fraction; UNITMODE 1 uses a hyphen (input
form). A zero whole part with a fraction prints as just the fraction.
Canonical AutoCAD example: (rtos 17.5 5 2) => \"17 1/2\"."
  (multiple-value-bind (whole numer denom) (%inches->whole-fraction (abs n) p)
    (let ((sep (if (and unitmode (plusp unitmode)) "-" " ")))
      (with-output-to-string (s)
        (when (and (minusp n) (not (and (zerop whole) (zerop numer))))
          (write-char #\- s))
        (cond
          ((zerop numer) (format s "~D" whole))
          ((zerop whole) (format s "~D/~D" numer denom))
          (t (format s "~D~A~D/~D" whole sep numer denom)))))))

(defun %fixed-ticks (x places)
  "X rounded to PLACES decimals, halves away from zero, as an integer count
of 10^-PLACES units -- exact, so neither host's ~F rounding decides."
  (%round-half-away (* (rational x) (expt 10 places))))

(defun %ticks-text (ticks places)
  "Fixed-point text of TICKS units of 10^-PLACES: (%ticks-text 785 3) => \"0.785\"."
  (if (<= places 0)
      (format nil "~D" ticks)
      (multiple-value-bind (int frac) (floor (abs ticks) (expt 10 places))
        (format nil "~:[~;-~]~D.~v,'0D" (minusp ticks) int places frac))))

(defun %angtos-dms-ticks (degrees p)
  "DEGREES (non-negative) rounded at ANGTOS mode-1 precision P: (values
TICKS UNIT-PER-DEGREE SECOND-DECIMALS), the rounding unit being the degree
(P 0), the minute (P 1-2), the second (P 3-4) or a 10^-(P-4) second (P 5+).
Pure -- the DMS core shared by the ANGTOS builtin and the cador angular
dimension-text builder."
  (cond ((<= p 0) (values (%round-half-away (rational degrees)) 1 0))
        ((<= p 2) (values (%round-half-away (* (rational degrees) 60)) 60 0))
        ((<= p 4) (values (%round-half-away (* (rational degrees) 3600)) 3600 0))
        (t (let ((k (- p 4)))
             (values (%round-half-away (* (rational degrees) 3600 (expt 10 k)))
                     (* 3600 (expt 10 k)) k)))))

(defun %angtos-dms-text (ticks unit k)
  "Degrees/minutes/seconds text of TICKS units (see %ANGTOS-DMS-TICKS).
Zero minutes and seconds are kept -- 45d0'0\" -- as measured; the seconds
carry K decimals (45d0'0.00\" at precision 6)."
  (multiple-value-bind (d rest) (floor ticks unit)
    (case unit
      (1 (format nil "~Dd" d))
      (60 (format nil "~Dd~D'" d rest))
      (t (multiple-value-bind (m s-ticks) (floor rest (/ unit 60))
           (format nil "~Dd~D'~A\"" d m (%ticks-text s-ticks k)))))))

;;; --- ANGTOS mode 4 (surveyor bearing) core -------------------------------
;;;
;;; The pure surveyor-bearing formatter, hoisted here from
;;; autolisp-builtins-core (like the %angtos-dms-* core above) so the cador
;;; angular dimension-text builder can share it: cador depends on
;;; autolisp-runtime but not on autolisp-builtins-core, where the west-letter
;;; (EDTIME locale) and BricsCAD-dialect helpers live. The two product-specific
;;; inputs -- the West letter and whether the BricsCAD zero-east rounding rule
;;; applies -- are passed in, so the core itself stays pure. The ANGTOS builtin
;;; passes its locale-aware (%angtos-west-letter) and (%bricscad-product-dialect-p);
;;; cador passes (%locale-west-letter) and (%current-dialect-bricscad-p) below.

(defun %current-dialect-bricscad-p ()
  "True under a dialect of the BricsCAD product (any bricscad-... spelling),
read from the current evaluation dialect. The runtime companion of
autolisp-builtins-core's %bricscad-product-dialect-p, for callers (cador) that
cannot reach builtins-core."
  (let ((dialect (ignore-errors (current-evaluation-dialect))))
    (and dialect
         (eq :bricscad (clautolisp.autolisp-reader:autolisp-dialect-product dialect)))))

(defun %locale-west-letter ()
  "W, or O for a French locale (Ouest) -- the surveyor West cardinal, from the
POSIX locale (LC_ALL / LC_TIME / LANG). The env-default half of
autolisp-builtins-core's %angtos-west-letter, which additionally honours an
explicit *EDTIME-LANGUAGE* override; both map a French product language to O
(measured, probe-results/autocad/ms-windows/20261003T091920Z)."
  (let ((locale (or (uiop:getenv "LC_ALL") (uiop:getenv "LC_TIME")
                    (uiop:getenv "LANG") "")))
    (if (and (>= (length locale) 2) (string-equal "fr" locale :end2 2)) "O" "W")))

(defun %angtos-surveyor-core (radians p unitmode west-letter bricscad-p)
  "ANGTOS mode 4: a bearing, N/S then the angle off that axis then E/W.
A direction that is EXACTLY a cardinal at precision P > 0 is its letter alone --
E, N, W -- but at precision 0 the full form stays (N 90d E for 0): both measured,
on AutoCAD and BricsCAD. UNITMODE 1 drops the spaces. WEST-LETTER is the W
cardinal (or the locale's O) and BRICSCAD-P selects the BricsCAD zero-east
rounding rule -- both supplied by the caller so this core stays pure. Verified on
AutoCAD 2022 and BricsCAD V25/V26/V27 (probe-rtos.lsp angtos, 2026-10-03)."
  (let* ((deg (* (rational radians) (/ 180 (rational pi))))
         (north (<= 0 deg 180))
         (off (abs (- (if north 90 270) deg)))
         (east (if north (< deg 90) (> deg 270)))
         (ns (if north "N" "S"))
         (ew (if east "E" west-letter)))
    (multiple-value-bind (ticks unit k) (%angtos-dms-ticks off p)
      ;; A hair past north, 1.5707963268 at precision 0: AutoCAD keeps the
      ;; unrounded side, "N 0d W"; BricsCAD names a deviation that ROUNDS to
      ;; zero east, "N 0d E" (probe-rtos.lsp angtos, 2026-10-03).
      (when (and (zerop ticks) bricscad-p)
        (setf ew "E"))
      (cond
        ((and (plusp p) (zerop ticks)) ns)
        ((and (plusp p) (= ticks (* 90 unit))) ew)
        (t (let ((text (%angtos-dms-text ticks unit k)))
             (if (and unitmode (plusp unitmode))
                 (format nil "~A~A~A" ns text ew)
                 (format nil "~A ~A ~A" ns text ew))))))))

