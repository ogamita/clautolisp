(in-package #:clautolisp.cador)

;;;; Sysvar HAL methods on cador (Phase 11).
;;;;
;;;; Implements: host-getvar, host-setvar.
;;;;
;;;; getvar returns the cell's current value, wrapping CL strings in
;;;; AutoLISP-strings. setvar coerces the supplied value against the
;;;; cell's :kind: integers / shorts truncate reals, reals coerce
;;;; from any number, strings come from AutoLISP-strings, points
;;;; come from coordinate lists.

(defun ensure-sysvar-name (name operator-name)
  (cond
    ((typep name 'clautolisp.autolisp-runtime:autolisp-string)
     (clautolisp.autolisp-runtime:autolisp-string-value name))
    ((stringp name) name)
    ;; (setvar 'OSMODE 1) works on AutoCAD and BricsCAD alike
    ;; (setvar-validation-as-measured, point 4).
    ((typep name 'clautolisp.autolisp-runtime:autolisp-symbol)
     (clautolisp.autolisp-runtime:autolisp-symbol-name name))
    (t
     (clautolisp.autolisp-runtime:signal-autolisp-runtime-error
      :invalid-sysvar-name
      "~A expects a sysvar name string, got ~S."
      operator-name name))))

(defun cador-string-of (value)
  (cond
    ((typep value 'clautolisp.autolisp-runtime:autolisp-string)
     (clautolisp.autolisp-runtime:autolisp-string-value value))
    ((stringp value) value)
    (t nil)))

(defun coerce-sysvar-value (kind value cell-name)
  "Coerce VALUE against the documented sysvar KIND. Signals
:invalid-sysvar-value on type mismatch."
  (case kind
    ((:integer)
     (cond
       ((typep value '(signed-byte 32)) value)
       ((integerp value) value)
       ((numberp value) (truncate value))
       (t
        (clautolisp.autolisp-runtime:signal-autolisp-runtime-error
         :invalid-sysvar-value
         "Sysvar ~A expects an integer, got ~S."
         cell-name value))))
    ((:short)
     (cond
       ((numberp value) (max -32768 (min 32767 (truncate value))))
       (t
        (clautolisp.autolisp-runtime:signal-autolisp-runtime-error
         :invalid-sysvar-value
         "Sysvar ~A expects a short integer, got ~S."
         cell-name value))))
    ((:real)
     (cond
       ((numberp value) (coerce value 'double-float))
       (t
        (clautolisp.autolisp-runtime:signal-autolisp-runtime-error
         :invalid-sysvar-value
         "Sysvar ~A expects a real number, got ~S."
         cell-name value))))
    ((:string)
     (let ((string (cador-string-of value)))
       (or string
           (clautolisp.autolisp-runtime:signal-autolisp-runtime-error
            :invalid-sysvar-value
            "Sysvar ~A expects a string, got ~S."
            cell-name value))))
    ((:point)
     (cond
       ((and (listp value) (every #'numberp value)
             (or (= (length value) 2) (= (length value) 3)))
        (mapcar (lambda (n) (coerce n 'double-float)) value))
       (t
        (clautolisp.autolisp-runtime:signal-autolisp-runtime-error
         :invalid-sysvar-value
         "Sysvar ~A expects a 2-D or 3-D point list, got ~S."
         cell-name value))))
    (t value)))

;;; --- SETVAR validation, as the products measure it ------------------
;;;
;;; setvar-validation-as-measured, from the sunset campaign's B4
;;; (probe-setvar-edges.lsp) and B5 (probe-sysvar-flags.lsp) captures on
;;; AutoCAD 2022 and BricsCAD V25 / V26. Both REFUSE (an error) a value
;;; outside the variable's range and a value of the wrong type, and return the
;;; value GIVEN when they accept one; they differ in the ERRNO and in what
;;; they do with an integer outside 16 bits or a fraction:
;;;
;;;                              AutoCAD            BricsCAD
;;;   outside the range          error, ERRNO 22    error, ERRNO 0
;;;   outside 16 bits            error, ERRNO 22    wrapped to 16 bits, then
;;;                                                 the range applies
;;;   a fraction into an integer error, ERRNO 87    truncated
;;;   a non-number into a number error, ERRNO 87    error, ERRNO 0
;;;   a non-string into a string error, ERRNO 0     error, ERRNO 0
;;;   a 3D point into a 2D one   error, ERRNO 0     the 2D part kept
;;;
;;; The dialect's product decides; a dialect without one (clautolisp, strict,
;;; lax) follows AutoCAD. The ranges are *SYSVAR-INTEGER-RANGES*, widened per
;;; product by *SYSVAR-RANGE-OVERRIDES* (sysvar-validation-data.lisp, generated
;;; by scripts/generate-sysvar-validation-data.py). The 16-bit rule applies to
;;; :SHORT variables and to :INTEGER ones whose range fits in 16 bits; an
;;; :INTEGER without a range takes any integer, as it did (HPMAXLINES is
;;; 32-bit).
;;;
;;; BricsCAD stores what the variable can hold, and SETVAR still returns the
;;; value given (bricscad-setvar-integer-readback, probe-useri.lsp, V25 and
;;; V27 Windows, V26 macOS, 2026-12-10). A 16-bit variable keeps the low 16 bits, then the range
;;; applies; a 32-bit one the low 32 bits -- after the range check on macOS,
;;; before it on Windows; a real goes through a 32-bit conversion first, an
;;; out-of-range one becoming -2147483648 (low 16 bits: 0), and is refused by
;;; a 32-bit variable. The width: the range when there is one (MAXHATCH,
;;; typed :SHORT, is 100..10000000 and keeps 70000), else :SHORT, else the
;;; measured *SYSVAR-16-BIT-INTEGERS*, else 32; WARNINGMESSAGES is 64-bit
;;; on macOS. Every stored value that differs from the one given draws
;;; [setvar-readback-differs].
;;; Every integer variable that is saved in the drawing takes at most 16 bits on
;;; both products, and most have a range that is not documented
;;; (probe-integer-variables.lsp, 2026-12-25). A few take any 16-bit integer and
;;; keep 0 or 1 of it: *SYSVAR-SWITCHES*. SETVAR returns the value given.
;;; SPEC-UNCERTAIN: another unranged :INTEGER variable is taken as 32-bit.
;;;   HPMAXLINES ignores every SETVAR on V25, V26 and V27 (not modelled).

(defvar *sysvar-range-table* nil
  "NAME -> (LO HI DOCUMENTED-ONLY-P) for the AutoCAD rules and the BricsCAD
ones, built once from the generated data: a cons (AUTOCAD . BRICSCAD) of
hash tables.")

(defun %sysvar-range-tables ()
  (or *sysvar-range-table*
      (let ((autocad (make-hash-table :test #'equalp))
            (bricscad (make-hash-table :test #'equalp)))
        (dolist (entry *sysvar-integer-ranges*)
          (destructuring-bind (name lo hi) entry
            (setf (gethash name autocad) (list lo hi)
                  (gethash name bricscad) (list lo hi))))
        (dolist (entry *sysvar-range-overrides*)
          (destructuring-bind (name product lo hi) entry
            (setf (gethash name (if (eq product :bricscad) bricscad autocad)) (list lo hi))))
        (setf *sysvar-range-table* (cons autocad bricscad)))))

(defun %sysvar-range (name bricscad-p)
  "NAME's (LO HI) under the product's rules, or NIL."
  (let ((tables (%sysvar-range-tables)))
    (values (gethash name (if bricscad-p (cdr tables) (car tables))))))

(defun %sysvar-switch-value (name bricscad-p n)
  "What NAME keeps of the integer N: 0 or 1 for a switch of the product, else N."
  (let ((entry (find-if (lambda (entry)
                          (and (string-equal name (first entry))
                               (eq (second entry) (if bricscad-p :bricscad :autocad))))
                        *sysvar-switches*)))
    (case (third entry)
      (:any (if (eql n 0) 0 1))
      (:one (if (eql n 1) 1 0))
      (t n))))

(defun %wrap-16 (n)
  "N as a signed 16-bit integer (BricsCAD's SETVAR: 70000 -> 4464)."
  (let ((u (mod n 65536)))
    (if (>= u 32768) (- u 65536) u)))

(defun %wrap-signed (n bits)
  "N as a signed BITS-bit integer, two's complement."
  (let ((u (mod n (ash 1 bits))))
    (if (>= u (ash 1 (1- bits))) (- u (ash 1 bits)) u)))

(defparameter *sysvar-16-bit-integers* '("MAXSORT")
  "Integer system variables with no documented range that BricsCAD measures
16-bit: (setvar \"MAXSORT\" 70000) reads back 4464 (probe-useri.lsp).")

(defun %sysvar-integer-width (name kind range bricscad)
  "The width in bits of the integer system variable NAME."
  (cond
    ((and bricscad (string-equal name "WARNINGMESSAGES"))
     (if (%current-dialect-feature :warningmessages-64-bit) 64 32))
    (range
     (if (and (or (null (first range)) (>= (first range) -32768))
              (or (null (second range)) (<= (second range) 32767)))
         16 32))
    ((or (eq kind :short)
         (member name *sysvar-16-bit-integers* :test #'string-equal))
     16)
    (t 32)))

;;; The real variables (probe-real-variables.lsp and -2, 2026-12-27; *SYSVAR-REAL-RANGES* is generated). BricsCAD takes 1e-10 more on both
;;; sides of a limit and leaves ERRNO alone. On AutoCAD ERRNO is 22, but for *SYSVAR-SILENT-REFUSALS*.
(defparameter *sysvar-silent-refusals-of-words* '("CENTERLTSCALE" "SKTOLERANCE" "VSADRAFTANGLEHIGH")
  "The real variables that leave ERRNO alone on AutoCAD when they are given what is no number.")

(defun %real-taken-p (entry value)
  "Whether the product of ENTRY, one of *SYSVAR-REAL-RANGES*, takes VALUE."
  (destructuring-bind (name product lo hi &optional way) entry
    (let ((more (if (eq :bricscad product) 1d-10 0)))
      (cond ((eq :read-only way) nil)
            ((eq :not-0 way) (/= 0 value))
            ;; V25 has no limits for it
            ((and (string= "CVANGLESAMPLINGINTERVAL" name) (eql 25 (%current-dialect-version))))
            (t (and (or (null lo) (if (eq :above way) (< lo value) (<= (- lo more) value)))
                    (or (null hi) (<= value (+ hi more)))))))))

(defun %real-kept (name bricscad value)
  "What the real variable NAME keeps of VALUE."
  (cond ((string-equal "SNAPANG" name)
         (cond (bricscad (rem value (* 2 pi))) ((<= 1d20 (abs value)) 0.0d0) (t (mod value (* 2 pi)))))
        (bricscad value)
        ((string-equal "TEXTSIZE" name) (abs value))
        ((string-equal "EXPVALUE" name) (/ (floor (+ (* 10 value) 1/2)) 10.0d0))
        (t value)))

(defun %checked-real (name bricscad value)
  (let* ((entries (remove-if-not (lambda (entry) (string-equal name (first entry))) *sysvar-real-ranges*))
         (own (find (if bricscad :bricscad :autocad) entries :key #'second)))
    (flet ((way (product)
             (let ((entry (find product entries :key #'second)))
               (and entry (if (%real-taken-p entry value) "it is taken" "an error")))))
      (let ((autocad (way :autocad)) (other (way :bricscad)))
        (when (and autocad other (string/= autocad other))
          (clautolisp.autolisp-runtime:report-vendor-divergence
           "sysvar-range" "SETVAR" (let ((*read-default-float-format* 'double-float)) (format nil "~A for ~A" value name)) autocad other))))
    (when (and own (not (%real-taken-p own value)))
      (%setvar-refuse (cond ((eq :read-only (fifth own)) 20)
                            ((or bricscad (member name *sysvar-silent-refusals* :test #'string-equal)) 0)
                            (t 22))
                      name value))
    (%real-kept name bricscad value)))

(defun %setvar-refuse (errno name value)
  (clautolisp.autolisp-runtime:signal-autolisp-runtime-error-errno
   errno :invalid-sysvar-value
   "SETVAR: value not valid for system variable ~A: ~S." name value))

(defun validate-setvar-value (kind value name)
  "VALUE as SETVAR stores it in the system variable NAME of KIND, or an error
leaving the product's ERRNO (see the table above)."
  (let ((bricscad (eq (ignore-errors (%current-product)) :bricscad)))
    (case kind
      ((:integer :short)
       (let* ((range (%sysvar-range name bricscad))
              (width (%sysvar-integer-width name kind range bricscad))
              (given (cond ((integerp value) value)
                           ((realp value)
                            (multiple-value-bind (whole fraction) (truncate value)
                              (cond ((zerop fraction) whole)
                                    (bricscad whole)
                                    (t (%setvar-refuse 87 name value)))))
                           (t (%setvar-refuse (if bricscad 0 87) name value))))
              (n given))
         (flet ((check-range ()
                  (when (and range
                             (or (and (first range) (< n (first range)))
                                 (and (second range) (> n (second range)))))
                    (%setvar-refuse (if bricscad 0 22) name value))))
           (cond
             ((not bricscad)
              (when (and (= width 16) (not (<= -32768 n 32767)))
                (%setvar-refuse 22 name value))
              (check-range))
             (t
              ;; A real outside 32 bits: the x86 conversion's -2147483648,
              ;; which a 32-bit variable refuses (WARNINGMESSAGES on V25
              ;; excepted: it stores it).
              (when (and (floatp value) (/= width 64)
                         (not (typep n '(signed-byte 32))))
                (if (or (= width 16) (string-equal name "WARNINGMESSAGES"))
                    (setf n (- (ash 1 31)))
                    (%setvar-refuse 0 name value)))
              (case width
                (16 (setf n (%wrap-16 n)) (check-range))
                (32 (cond ((%current-dialect-feature :sysvar-long-wraps-before-range)
                           (setf n (%wrap-signed n 32)) (check-range))
                          (t (check-range) (setf n (%wrap-signed n 32)))))
                (t (setf n (%wrap-signed n 64)) (check-range)))
              (unless (= n given)
                (clautolisp.autolisp-runtime:emit-setvar-readback-warning
                 name value n width)))))
         (%sysvar-switch-value name bricscad n)))
      ((:real)
       (unless (realp value)
         (%setvar-refuse (cond ((and bricscad (find-if (lambda (entry) (and (string-equal name (first entry)) (eq :read-only (fifth entry))))
                                                       *sysvar-real-ranges*))
                                20)
                               ((or bricscad (member name *sysvar-silent-refusals-of-words* :test #'string-equal)) 0)
                               (t 87))
                         name value))
       (%checked-real name bricscad (coerce value 'double-float)))
      ((:string)
       (or (cador-string-of value) (%setvar-refuse 0 name value)))
      ((:point)
       (unless (and (listp value) (every #'realp value)
                    (<= 2 (length value) 3))
         (%setvar-refuse 0 name value))
       (let ((point (mapcar (lambda (x) (coerce x 'double-float)) value)))
         (if (and (= (length point) 3)
                  (member name *sysvar-2d-point-names* :test #'string-equal))
             (if bricscad
                 (subseq point 0 2)
                 (%setvar-refuse 0 name value))
             ;; a point of two numbers is at the height 0
             (if (string-equal name "LASTPOINT") (list (first point) (second point) (or (third point) 0.0d0)) point))))
      (t value))))

(defun present-sysvar-value (kind raw)
  "Wrap RAW for AutoLISP consumption; strings get an
autolisp-string wrapper, others are returned as-is."
  (case kind
    ((:string)
     (clautolisp.autolisp-runtime:make-autolisp-string raw))
    (t raw)))

;;; --- ERRNO bridge -------------------------------------------------
;;;
;;; ERRNO is a documented AutoLISP sysvar (autolisp-spec §16:9354)
;;; that file/IO/entity/selection builtins set when they return
;;; nil-on-failure. The authoritative value lives on the runtime
;;; session (slot AUTOLISP-RUNTIME:RUNTIME-SESSION-ERRNO, accessed
;;; via AUTOLISP-ERRNO / SET-AUTOLISP-ERRNO). The cador catalogue
;;; carries an ERRNO cell only so that snapshot/restore round-trips
;;; cleanly; the cell value is not the truth.
;;;
;;; (getvar "ERRNO") therefore reads the session value, and
;;; (setvar "ERRNO" v) writes it. The host cell's value is updated
;;; on every read/write so it stays in sync for the next snapshot.

(defun errno-name-p (string)
  (and (stringp string)
       (string-equal string "ERRNO")))

;;; --- Live clock sysvars (DATE / CDATE / MILLISECS) ----------------
;;;
;;; These are host-derived, read-only, and *dynamic*: each GETVAR
;;; reports the current clock, so the stored cell value (a 0.0 / 0
;;; placeholder from the catalogue) is never the truth. Computed here
;;; from the CL time functions, mirroring the ERRNO live-source path.
;;;
;;; DATE  — local date+time as a Julian day number plus the fraction of
;;;         the day elapsed since local midnight.
;;; CDATE — the same instant as the decimal YYYYMMDD.HHMMSS, followed by
;;;         the milliseconds. On AutoCAD 2022 both change once in a second
;;;         (probe-sleep-functions.lsp).
;;; MILLISECS — milliseconds since the engine process started (a
;;;         monotonic tick; the headless analogue of the host uptime).
;;;
;;; Note: the exact Julian-day offset convention (whether AutoCAD's DATE
;;; integer is the noon-based JDN, as assumed here via the standard
;;; AutoLISP reverse-conversion formulas) should be confirmed against a
;;; *cad probe; see probes/ and make probe.

(defun clock-sysvar-name-p (string)
  (and (stringp string)
       (or (string-equal string "DATE")
           (string-equal string "CDATE")
           (string-equal string "MILLISECS"))))

(defun %gregorian-julian-day-number (year month day)
  "The Julian Day Number for a Gregorian calendar date (integer)."
  (let* ((a (floor (- 14 month) 12))
         (y (+ year 4800 (- a)))
         (m (+ month (* 12 a) -3)))
    (+ day
       (floor (+ (* 153 m) 2) 5)
       (* 365 y)
       (floor y 4)
       (- (floor y 100))
       (floor y 400)
       -32045)))

;; The three clock sysvars share a 1 ms cache. Their required
;; resolution is one millisecond, so within a given millisecond every
;; GETVAR returns the value computed for that millisecond: a tight loop
;; polling the clock pays the get-universal-time + decode + Julian-day
;; cost at most once per ms (the per-call cost drops to a single
;; monotonic tick read). The cache is global because the wall clock is
;; global; a concurrent reader might at worst trigger a redundant
;; refresh for the same ms, never observe a wrong value.

(defstruct (clock-cache (:constructor %make-clock-cache))
  (millis -1 :type integer)            ; the ms tick the cache was filled for
  (product nil)                        ; the product it was filled for
  (date 0.0d0 :type double-float)
  (cdate 0.0d0 :type double-float)
  (millisecs 0 :type integer))

(defparameter *clock-cache* (%make-clock-cache)
  "1 ms cache shared by the DATE / CDATE / MILLISECS sysvars.")

(defun %clock-now-millis ()
  "Milliseconds since the engine process started (monotonic)."
  (floor (* 1000 (get-internal-real-time)) internal-time-units-per-second))

(defun %wall-clock ()
  "The time by the clock: the universal time and the milliseconds of its
second. The milliseconds are 0 where the Lisp does not give them."
  (flet ((since-1970 (seconds microseconds)
           (values (+ seconds (encode-universal-time 0 0 0 1 1 1970 0))
                   (min 999 (floor microseconds 1000)))))
    #+sbcl (multiple-value-call #'since-1970 (sb-ext:get-time-of-day))
    #+(and ccl (not windows-target))
    (ccl:rlet ((now :timeval))
      (ccl::gettimeofday now)
      (since-1970 (ccl:pref now :timeval.tv_sec) (ccl:pref now :timeval.tv_usec)))
    #-(or sbcl (and ccl (not windows-target)))
    (progn #'since-1970 (values (get-universal-time) 0))))

(defun %clock-values (universal-time milliseconds)
  "DATE and CDATE of an instant."
  (multiple-value-bind (sec min hour day month year)
      (decode-universal-time universal-time)
    (values (coerce (+ (%gregorian-julian-day-number year month day)
                       (/ (+ (* 1000 (+ (* hour 3600) (* min 60) sec)) milliseconds)
                          86400000))
                    'double-float)
            (coerce (+ (* year 10000) (* month 100) day
                       (/ (+ (* 1000 (+ (* hour 10000) (* min 100) sec)) milliseconds)
                          1000000000))
                    'double-float))))

(defun %refresh-clock-cache (now-millis)
  "Recompute all three clock values for NOW-MILLIS from a single
read of the clock, so DATE and CDATE always describe the same instant."
  (multiple-value-bind (date cdate)
      (multiple-value-bind (time milliseconds) (%wall-clock)
        (%clock-values time (if (eq :autocad (%current-product)) 0 milliseconds)))
    (let ((c *clock-cache*))
      (setf (clock-cache-product c) (%current-product))
      (setf (clock-cache-date c) date
            (clock-cache-cdate c) cdate
            (clock-cache-millisecs c) now-millis
            (clock-cache-millis c) now-millis))))

(defun %clock-sysvar-at (string now-millis)
  "Return STRING's clock value for the millisecond NOW-MILLIS, refreshing
the cache only when NOW-MILLIS differs from the cached tick. Split out
from COMPUTE-CLOCK-SYSVAR so the cache can be exercised with an injected
clock."
  (let ((c *clock-cache*))
    (unless (and (eql now-millis (clock-cache-millis c)) (eq (%current-product) (clock-cache-product c)))
      (%refresh-clock-cache now-millis))
    (cond
      ((string-equal string "DATE")      (clock-cache-date c))
      ((string-equal string "CDATE")     (clock-cache-cdate c))
      ((string-equal string "MILLISECS") (clock-cache-millisecs c)))))

(defun compute-clock-sysvar (string)
  (%clock-sysvar-at string (%clock-now-millis)))

;;; --- Host-derived sysvars computed live (Phase 3) -----------------
;;;
;;; bricscad-dialect-sysvar-parity, Phase 3: values the vendors fill from
;;; the session rather than store. Measured on a fresh, untitled BricsCAD
;;; drawing (harvest job 16913315157): EXTMIN (1e20 1e20 1e20) / EXTMAX
;;; (-1e20 -1e20 -1e20) with no entities; TDCREATE = TDUPDATE = the
;;; creation instant as a Julian date (set when the fresh drawing is
;;; populated, see sysvars.lisp); TDINDWG = TDUSRTIMER = days elapsed since;
;;; LOGINNAME the OS user; DWGPREFIX the working directory with a trailing
;;; separator; LOCALE "fr_FR" (BricsCAD only -- AutoCAD's form is not
;;; measured). CMDACTIVE: 1 while a LISP command runs from COMMAND (the
;;; documented bit 1), 0 otherwise.

(defparameter *live-sysvar-names*
  '("DIMANNO" "EXTMIN" "EXTMAX" "TDINDWG" "TDUSRTIMER" "LOGINNAME" "DWGPREFIX"
    "DWGNAME" "DWGTITLED" "DBMOD"
    "CMDACTIVE" "CMDNAMES" "LOCALE" "CVPORT" "CTAB" "LOGFILENAME" "UNDOCTL" "UNDOMARKS" "VPLAYEROVERRIDES"
    "LIMMIN" "LIMMAX" "VIEWCTR" "VIEWSIZE"
    "VIEWDIR" "TARGET" "VIEWTWIST" "LENSLENGTH" "FRONTZ" "BACKZ" "VIEWMODE"
    "UCSORG" "UCSXDIR" "UCSYDIR" "UCSNAME" "WORLDUCS" "ELEVATION" "UCSVP"))

(defvar *drawing-open-julian*
  (or (clautolisp.autolisp-runtime:make-weak-key-eq-hash-table)
      (make-hash-table :test 'eq))
  "Drawing -> the Julian date its session began (for TDINDWG / TDUSRTIMER).")

(defun live-sysvar-name-p (string)
  (and (stringp string) (member string *live-sysvar-names* :test #'string-equal)))

(defun %locale-language-territory ()
  "\"fr_FR\" from the locale (LC_ALL, LC_MESSAGES, LANG), or NIL."
  (let ((locale (loop for var in '("LC_ALL" "LC_MESSAGES" "LANG")
                      for value = (uiop:getenv var)
                      when (and value (string/= value "")) return value)))
    (and locale
         (let ((end (position-if (lambda (c) (member c '(#\. #\@))) locale)))
           (subseq locale 0 end)))))

(defparameter *windows-language-abbreviations*
  ;; Windows' LOCALE_SABBREVLANGNAME, the form AutoCAD's LOCALE took before
  ;; 2019: "ll_TT" -> code, then "ll" -> the language's main locale's code.
  '(("en_US" . "ENU") ("en_GB" . "ENG") ("en_AU" . "ENA") ("en_CA" . "ENC")
    ("en_NZ" . "ENZ") ("en_IE" . "ENI") ("en_ZA" . "ENS")
    ("fr_FR" . "FRA") ("fr_BE" . "FRB") ("fr_CA" . "FRC") ("fr_CH" . "FRS")
    ("fr_LU" . "FRL") ("de_DE" . "DEU") ("de_AT" . "DEA") ("de_CH" . "DES")
    ("de_LU" . "DEL") ("de_LI" . "DEC") ("it_IT" . "ITA") ("it_CH" . "ITS")
    ("es_ES" . "ESN") ("es_MX" . "ESM") ("es_AR" . "ESS") ("pt_BR" . "PTB")
    ("pt_PT" . "PTG") ("nl_NL" . "NLD") ("nl_BE" . "NLB") ("ja_JP" . "JPN")
    ("ko_KR" . "KOR") ("zh_CN" . "CHS") ("zh_TW" . "CHT") ("zh_HK" . "ZHH")
    ("zh_SG" . "ZHI") ("ru_RU" . "RUS") ("pl_PL" . "PLK") ("cs_CZ" . "CSY")
    ("hu_HU" . "HUN") ("sv_SE" . "SVE") ("da_DK" . "DAN") ("nb_NO" . "NOR")
    ("fi_FI" . "FIN") ("tr_TR" . "TRK") ("el_GR" . "ELL") ("he_IL" . "HEB")
    ("ar_SA" . "ARA") ("uk_UA" . "UKR") ("sk_SK" . "SKY") ("sl_SI" . "SLV")
    ("ro_RO" . "ROM") ("bg_BG" . "BGR") ("hr_HR" . "HRV")
    ("en" . "ENU") ("fr" . "FRA") ("de" . "DEU") ("it" . "ITA") ("es" . "ESN")
    ("pt" . "PTB") ("nl" . "NLD") ("ja" . "JPN") ("ko" . "KOR") ("zh" . "CHS")
    ("ru" . "RUS") ("pl" . "PLK") ("cs" . "CSY") ("hu" . "HUN") ("sv" . "SVE")
    ("da" . "DAN") ("nb" . "NOR") ("no" . "NOR") ("fi" . "FIN") ("tr" . "TRK")
    ("el" . "ELL") ("he" . "HEB") ("ar" . "ARA") ("uk" . "UKR") ("sk" . "SKY")
    ("sl" . "SLV") ("ro" . "ROM") ("bg" . "BGR") ("hr" . "HRV")))

(defun %windows-language-abbreviation (code)
  "The LOCALE_SABBREVLANGNAME of the locale CODE (\"fr_FR\"), or NIL."
  (let ((language (subseq code 0 (or (position #\_ code) (length code)))))
    (cdr (or (assoc code *windows-language-abbreviations* :test #'string-equal)
             (assoc language *windows-language-abbreviations* :test #'string-equal)))))

(defun %current-dialect-feature (feature)
  "FEATURE's value in the active dialect's feature/version matrix cell
\(dialect-platform-version-axis), and whether a row matched."
  (let ((dialect (ignore-errors (clautolisp.autolisp-runtime:current-evaluation-dialect))))
    (if dialect
        (clautolisp.autolisp-reader:dialect-feature-for dialect feature)
        (values nil nil))))

(defun %sysvar-absent-in-dialect-version-p (string)
  "True when the active dialect's product VERSION predates sysvar STRING
\(LISPSYS: AutoCAD 2021, BricsCAD V23) -- GETVAR answers nil there."
  (and (string-equal string "LISPSYS")
       (multiple-value-bind (value foundp) (%current-dialect-feature :lispsys)
         (and foundp (null value)))))

(defun compute-live-sysvar (host string cell)
  "The live value of the host-derived sysvar STRING, or the stored CELL value
where the session cannot say."
  (let ((now (compute-clock-sysvar "DATE"))
        (drawing (cador-active-drawing host)))
    (flet ((stored () (sysvar-cell-value cell)))
      (cond
        ((string-equal string "DIMANNO")
         (if (funcall '%annotative-record-p host :dimstyle (%current-dimstyle-name host)) 1 0))
        ((string-equal string "EXTMIN") (nth-value 0 (funcall '%drawing-extents host)))
        ((string-equal string "EXTMAX") (nth-value 1 (funcall '%drawing-extents host)))
        ((member string '("TDINDWG" "TDUSRTIMER") :test #'string-equal)
         (let ((open (or (gethash drawing *drawing-open-julian*)
                         (setf (gethash drawing *drawing-open-julian*) now))))
           (+ (%num (or (stored) 0)) (max 0d0 (- now open)))))
        ((string-equal string "LOGINNAME")
         (or (loop for var in '("USER" "USERNAME" "LOGNAME")
                   for value = (uiop:getenv var)
                   when (and value (string/= value "")) return value)
             (stored)))
        ((string-equal string "DWGPREFIX")
         (let ((path (ignore-errors (clautolisp.drawing:drawing-path drawing))))
           (namestring (if path
                           (uiop:pathname-directory-pathname path)
                           (uiop:getcwd)))))
        ((string-equal string "CMDNAMES")
         (let ((run (cador-open-command host))) (if run (run-name run) (stored))))
        ((string-equal string "CMDACTIVE")
         (logior (if (or *cador-in-lisp-command* (cador-open-command host)) 1 0)
                 (if (cador-script-running-p host) 4 0)))
        ;; command-log.lisp: the current document's log file name.
        ((string-equal string "LOGFILENAME") (funcall 'command-log-name host))
        ;; The current document's own (multi-document slice 3).
        ((string-equal string "DWGNAME") (clautolisp.drawing:drawing-name drawing))
        ((string-equal string "DWGTITLED")
         (if (ignore-errors (clautolisp.drawing:drawing-path drawing)) 1 0))
        ((string-equal string "DBMOD") (clautolisp.drawing:drawing-dbmod drawing))
        ;; undo.lisp: bit 8 while an undo group is open; the mark count.
        ((string-equal string "UNDOCTL") (funcall 'cador-undoctl host))
        ((string-equal string "UNDOMARKS") (funcall 'cador-undo-marks host))
        ;; viewports.lisp: 1 in paper space, else the current tiled viewport.
        ((string-equal string "CVPORT") (funcall 'cador-current-viewport-id host))
        ;; command-viewport-layers.lisp: whether a layer has properties of its own in the current viewport.
        ((string-equal string "VPLAYEROVERRIDES") (if (funcall '%viewport-overrides-p host) 1 0))
        ;; layout-viewports.lisp: a paper layout has its own.
        ((member string '("LIMMIN" "LIMMAX" "VIEWCTR" "VIEWSIZE" "VIEWDIR" "TARGET" "VIEWTWIST" "LENSLENGTH" "FRONTZ" "BACKZ"
                          "VIEWMODE")
                 :test #'string-equal)
         (or (funcall '%paper-sysvar host string) (stored)))
        ;; layout-ucs.lisp: that of the model, of the sheet or of the viewport that is current.
        ((member string '("UCSORG" "UCSXDIR" "UCSYDIR" "UCSNAME" "WORLDUCS" "ELEVATION" "UCSVP") :test #'string-equal)
         (or (funcall '%ucs-variable host string) (stored)))
        ;; layouts.lisp: that of the block *Paper_Space, or Model.
        ((string-equal string "CTAB") (%current-layout-name host))
        ((string-equal string "LOCALE")
         ;; The dialect's documented / measured form (feature :locale-form):
         ;; BricsCAD "fr_FR"; AutoCAD 2019+ the upper-case language, "FR";
         ;; AutoCAD before 2019 the Windows abbreviation, "FRA".
         (let ((form (%current-dialect-feature :locale-form))
               (code (%locale-language-territory)))
           (or (and code
                    (case form
                      (:language-territory code)
                      (:abbreviation (%windows-language-abbreviation code))
                      (:language (string-upcase (subseq code 0 (or (position #\_ code)
                                                                   (length code)))))))
               (stored))))
        (t (stored))))))

;;; --- Method definitions ------------------------------------------

(defun %note-clautolisp-sysvar-access (string)
  "GETVAR / SETVAR of a clautolisp-only system variable out of dialect gets the
`[clautolisp-sysvar]' notice (clal-drawing-sysvars-silent-out-of-dialect): it
does not exist on the vendor's product, where GETVAR answers nil."
  (when (member string *clautolisp-extension-sysvar-names* :test #'string=)
    (warn-clautolisp-sysvar-use string)))

(defmethod host-getvar ((host cador) name)
  (let* ((string (ensure-sysvar-name name 'getvar))
         (cell (cador-sysvar host string)))
    (%note-clautolisp-sysvar-access string)
    (when (member string '("LASTPOINT" "LASTANGLE") :test #'string-equal)
      (funcall '%sync-last-point host)
      (when (string-equal string "LASTPOINT") (funcall '%report-last-point host "GETVAR")))
    (cond
      ;; Unknown name -> nil (§16 normative rule on unknown names).
      ((null cell) nil)
      ;; A sysvar the dialect's product version predates (LISPSYS).
      ((%sysvar-absent-in-dialect-version-p string) nil)
      ;; ERRNO is sourced from the live runtime session.
      ((errno-name-p string)
       (let ((v (clautolisp.autolisp-runtime:autolisp-errno)))
         (setf (sysvar-cell-value cell) v)
         v))
      ;; DATE / CDATE / MILLISECS are computed live from the clock.
      ((clock-sysvar-name-p string)
       (let ((v (compute-clock-sysvar string)))
         (setf (sysvar-cell-value cell) v)
         v))
      ;; Host-derived state computed from the session (Phase 3).
      ((live-sysvar-name-p string)
       (present-sysvar-value (sysvar-cell-kind cell)
                             (compute-live-sysvar host string cell)))
      (t
       (present-sysvar-value (sysvar-cell-kind cell)
                             (sysvar-cell-value cell))))))

(defmethod host-sysvar-names ((host cador))
  "Return the upper-cased names of every sysvar known to HOST,
sorted lexicographically. Used by the CLAL-SYSVAR-LIST and
CLAL-SYSVAR-APROPOS clautolisp extensions."
  (let ((names '()))
    (maphash (lambda (k v)
               (declare (ignore v))
               (push k names))
             (cador-sysvars host))
    (sort names #'string<)))

(defmethod host-sysvar-access ((host cador) name)
  "NIL, :READ-ONLY or :READ-WRITE for NAME, the way GETVAR / SETVAR see it: a
variable the dialect's product version predates (LISPSYS) is unknown."
  (let* ((string (string-upcase name))
         (cell (cador-sysvar host string)))
    (cond ((null cell) nil)
          ((%sysvar-absent-in-dialect-version-p string) nil)
          ((sysvar-cell-read-only-p cell) :read-only)
          (t :read-write))))

(defun %cecolor-value (string)
  "STRING as CECOLOR stores it: \"BYLAYER\" for 256, \"BYBLOCK\" for 0, the number of
a colour name; NIL when it is no colour. A French AutoCAD refuses \"red\",
which BricsCAD takes in French too; taken here under every dialect."
  (let ((number (ignore-errors (parse-integer string))))
    (cond
      (number (cond ((= number 256) "BYLAYER") ((= number 0) "BYBLOCK")
                    ((< 0 number 256) string)))
      ((member string '("BYLAYER" "BYBLOCK") :test #'string-equal) string)
      ((%layer-color-number string) (princ-to-string (%layer-color-number string)))
      ((and (< 4 (length string)) (string-equal "RGB:" string :end2 4))
       (let ((parts (mapcar (lambda (part) (ignore-errors (parse-integer part)))
                            (uiop:split-string (subseq string 4) :separator ","))))
         (and (= 3 (length parts))
              (every (lambda (n) (and n (<= 0 n 255))) parts)
              string)))
      ;; a colour of a book, "BOOK$NAME"
      ((find #\$ string) string))))

(defun %checked-current-property (host name value)
  "VALUE as the current-property variable NAME stores it, or an error when both
products refuse it: a CLAYER, CELTYPE, TEXTSTYLE or CMLSTYLE the drawing lacks, a CECOLOR
that is no colour (catalogue cases 341 and 343, probe-catalogue-gaps-7.lsp).
ERRNO 22 on AutoCAD, unchanged on BricsCAD."
  (let ((stored
          (cond
            ((not (stringp value)) value)
            ((string-equal name "CLAYER") (and (cador-find-table-record host :layer value) (not (funcall '%unlisted-layer-p value)) value))
            ((string-equal name "CELTYPE")
             (cond ((find value '("ByLayer" "ByBlock") :test #'string-equal))
                   ((or (string-equal value "CONTINUOUS") (cador-find-table-record host :ltype value))
                    value)))
            ((string-equal name "TEXTSTYLE")
             (and (or (string-equal value "STANDARD")
                      (cador-find-table-record host :style value))
                  value))
            ((string-equal name "CECOLOR") (%cecolor-value value))
            ;; stored under the name of the style
            ((string-equal name "UCSBASE")
             (and (or (cador-find-table-record host :ucs value) (equal value (%getvar-string host "UCSBASE" ""))) value))
            ((string-equal name "CMLSTYLE") (nth-value 1 (%mline-style host value)))
            (t value))))
    (when (stringp stored) (setf stored (%recorded-current-name host name stored)))
    (or stored
        (not (stringp value))
        (%setvar-refuse (if (eq (ignore-errors (%current-product)) :bricscad) 0 22)
                        name value))
    stored))

(defmethod host-setvar ((host cador) name value)
  (let* ((string (ensure-sysvar-name name 'setvar))
         (cell (cador-sysvar host string)))
    ;; the words that BricsCAD V26 takes, -1 and -2 for GETVAR (probe-current-properties.lsp)
    (when (string-equal string "CETRANSPARENCY")
      (let ((given (position (%com-string value) '("ByLayer" "ByBlock") :test #'equalp)))
        (when given
          (clautolisp.autolisp-runtime:report-vendor-divergence
           "sysvar-word" "SETVAR" "the word ByLayer or ByBlock for CETRANSPARENCY"
           "an error, the variable refuses it" "-1 or -2")
          (when (eq (ignore-errors (%current-product)) :autocad)
            (%setvar-refuse 0 string value))
          (setf value (- -1 given)))))
    (%note-clautolisp-sysvar-access string)
    (cond
      ;; Unknown and read-only names: an error on both products, leaving
      ;; ERRNO 0 and 20 respectively (setvar-validation-as-measured, point 2).
      ((null cell)
       (clautolisp.autolisp-runtime:signal-autolisp-runtime-error-errno
        0 :unknown-sysvar
        "cador has no system variable named ~A."
        string))
      ;; ERRNO is documented read-only by both vendors, and both ACCEPT
      ;; (setvar "ERRNO" n) (AutoCAD 2022, BricsCAD V25, V26 -- the
      ;; error-processing catalogue resets it that way before each case):
      ;; write the session errno, return the value, and flag the
      ;; undocumented tolerance (errno-setvar-accepted-by-vendors).
      ((errno-name-p string)
       (let ((coerced (coerce-sysvar-value (sysvar-cell-kind cell) value string)))
         (clautolisp.autolisp-runtime:emit-errno-setvar-warning coerced)
         (clautolisp.autolisp-runtime:set-autolisp-errno coerced)
         (setf (sysvar-cell-value cell) coerced)
         coerced))
      ((sysvar-cell-read-only-p cell)
       (clautolisp.autolisp-runtime:signal-autolisp-runtime-error-errno
        20 :sysvar-read-only
        "Sysvar ~A is read-only."
        string))
      (t
       (when (and (> (length string) 6) (string-equal "CENTER" string :end2 6)
                  (funcall '%center-variable-refused-p host string value))
         (%setvar-refuse (if (or (%bricscad-p) (string-equal "CENTERLTSCALE" string)) 0 87) string value))
       (let* ((coerced (funcall 'command-log-before-setvar host string
                                (validate-setvar-value (sysvar-cell-kind cell) value string)))
              (document
               (clautolisp.autolisp-runtime:evaluation-context-current-document
                (clautolisp.autolisp-runtime:current-evaluation-context)))
              (rendered-name (clautolisp.autolisp-runtime:make-autolisp-string string))
              (scale nil))
         (setf coerced (%checked-current-property host string coerced))
         (when (string-equal string "CANNOSCALE")
           (setf scale (funcall '%current-annotation-scale host)))
         (when (string-equal string "LASTPOINT")
           (funcall '%sync-last-point host)
           (setf (getf (cador-last-points host) :differs) nil))
         (when (and (string-equal string "CVPORT") (integerp coerced) (eql 0 (cador-tilemode host)))
           (funcall '%set-paper-viewport host coerced string value))
         (when (string-equal string "CTAB")
           (let ((layout (%find-layout host coerced)))
             (unless layout (%setvar-refuse 0 string value))
             (setf coerced (layout-name layout))))
         (clautolisp.autolisp-runtime:signal-document-event
          document :sysvar :vlr-sysvarwillchange (list rendered-name))
         ;; SNAPANG ... and the VPORT *Active record (viewports.lisp)
         (funcall 'cador-vport-before-setvar host string coerced)
         (when (and (string-equal string "CLAYER") (zerop *cador-command-nesting*)
                    (not (equalp coerced (sysvar-cell-value cell))))
           (push (funcall '%layer-state host) (cador-layer-states host)))
         ;; no viewport stays maximized in a sheet that is left
         (when (string-equal string "TILEMODE") (funcall '%restore-maximized-viewport host))
         (unless (or (funcall '%put-paper-limit host string coerced) (funcall '%put-ucs-variable host string coerced))
           (setf (sysvar-cell-value cell) coerced))
         (cond ((string-equal string "CTAB") (%make-layout-current host coerced))
               ((and (string-equal string "TILEMODE") (eql 0 coerced)) (funcall '%show-layout host)))
         ;; CVPORT is derived (viewports.lisp): setting it makes that tiled
         ;; viewport current, as on AutoCAD and BricsCAD (probe-viewports).
         (when (and (string-equal string "CVPORT") (integerp coerced))
           (funcall 'cador-set-current-viewport host coerced))
         (when (string-equal string "CANNOSCALE") (funcall '%note-current-scale host scale))
         ;; LOGFILEMODE / LOGFILEPATH open, close or move the logs.
         (funcall 'command-log-after-setvar host string coerced)
         (clautolisp.autolisp-runtime:signal-document-event
          document :sysvar :vlr-sysvarchanged (list rendered-name))
         ;; The value GIVEN, as both products return it -- (setvar "CMDECHO"
         ;; 1.0) is 1.0 though 1 is stored (setvar-validation-as-measured,
         ;; point 3).
         value)))))

(defmethod host-undefine-sysvar ((host cador) name)
  "Drop NAME from HOST's sysvar table (bricscad dialect overlay). NAME may
be an autolisp-string or a CL string. Silently no-ops on unknown names so
the launch-time overlay does not need to know which catalogue is installed."
  (let ((string (ensure-sysvar-name name 'undefine-sysvar)))
    (cador-remove-sysvar host string)))

(defmethod host-snapshot-sysvars ((host cador))
  "An independent copy of HOST's whole sysvar table. Taken once, before
any dialect overlay is applied, it is the dialect-INDEPENDENT base that
a later dialect switch rebuilds from — see
sysvar-table-ignores-runtime-dialect-change.issue."
  (cador-copy-sysvar-table (cador-sysvars host)))

(defmethod host-restore-sysvars ((host cador) snapshot)
  "Replace HOST's sysvar table with a fresh copy of SNAPSHOT. Copied
rather than installed, so the same snapshot can be replayed at every
dialect change and still mean the same thing."
  (when snapshot
    ;; IN PLACE (clrhash + refill), not by installing a new hash-table:
    ;; the table belongs to the active drawing and other code holds it
    ;; directly (see cador-reset in api.lisp, which clrhashes it too).
    ;; Swapping the object would leave those references pointing at the
    ;; old table.
    (let ((table (cador-sysvars host)))
      (clrhash table)
      (maphash (lambda (name cell)
                 (setf (gethash name table) (copy-sysvar-cell cell)))
               snapshot))
    t))

(defmethod host-set-derived-sysvar ((host cador) name value)
  "Launch-time bypass of the cell's read-only flag for host-derived
sysvars (SYSCODEPAGE, DWGCODEPAGE, …). The catalogue marks these as
read-only because user code must not setvar them at runtime, but the
HAL itself populates them once at session start. NAME must already
exist; the function silently no-ops on unknown sysvars so transmit-
side callers don't need to know which catalogue is installed."
  (let* ((string (ensure-sysvar-name name 'set-derived-sysvar))
         (cell (cador-sysvar host string)))
    (when cell
      (let ((coerced (coerce-sysvar-value
                      (sysvar-cell-kind cell) value string)))
        (unless (funcall '%put-ucs-variable host string coerced)
          (setf (sysvar-cell-value cell) (%recorded-current-name host string coerced)))
        coerced))))

(defmethod host-define-sysvar ((host cador) name kind value read-only-p)
  "Upsert a sysvar cell. When NAME exists, set its value (coerced to
the cell's kind, or to KIND when supplied) and its read-only flag;
otherwise create the cell with KIND (defaulting to :string), VALUE and
READ-ONLY-P. Used at launch to apply dialect-dependent trust defaults
and to register the clautolisp-only trust sysvars. Returns the stored
value."
  (let* ((string (ensure-sysvar-name name 'define-sysvar))
         (cell (cador-sysvar host string)))
    (if cell
        (let* ((effective-kind (or kind (sysvar-cell-kind cell)))
               (coerced (coerce-sysvar-value effective-kind value string)))
          (setf (sysvar-cell-kind cell) effective-kind
                (sysvar-cell-value cell) coerced
                (sysvar-cell-read-only-p cell) (and read-only-p t))
          coerced)
        (let* ((effective-kind (or kind :string))
               (coerced (coerce-sysvar-value effective-kind value string))
               (new (make-sysvar-cell :name string
                                      :kind effective-kind
                                      :value coerced
                                      :read-only-p (and read-only-p t)
                                      :host-derived-p nil
                                      ;; Defined at run time: the session's.
                                      :scope :not-saved)))
          (setf (gethash string (cador-sysvars host)) new)
          coerced))))
