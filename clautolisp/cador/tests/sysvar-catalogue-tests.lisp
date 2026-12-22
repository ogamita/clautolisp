(in-package #:clautolisp.cador.tests)

(in-suite cador-suite)

;;;; Phase-3 tests: data-driven sysvar catalogue, read-only / unknown-
;;;; name enforcement, ERRNO bridge.
;;;;
;;;; The catalogue under test is *full-sysvar-catalogue* generated
;;;; from autolisp-spec/documentation/system-variables-inventory.sexp;
;;;; it has 1836 entries as of inventory v0.9.0.

;;; --- Catalogue population shape ----------------------------------

(test full-sysvar-catalogue-populates-cador
  (let ((mock (make-cador)))
    ;; Spot-check well-known canonical sysvars from the issue's
    ;; coupling list (one per category): file/encoding, error,
    ;; angle, units, viewport, command, snap, user-scratch,
    ;; security.
    (dolist (name '("LISPSYS" "EXTNAMES" "ERRNO"
                    "ANGBASE" "ANGDIR" "AUNITS" "AUPREC"
                    "LUNITS" "LUPREC" "DIMZIN" "UNITMODE"
                    "TILEMODE" "CVPORT"
                    "CMDECHO" "OSMODE"
                    "DWGNAME" "DWGPREFIX"
                    "DATE" "CDATE" "TDCREATE" "TDUPDATE"
                    "MAXSORT"
                    "TRUSTEDPATHS" "SECURELOAD"
                    "USERI1" "USERR1" "USERS1"))
      (let ((cell (cador-sysvar mock name)))
        (is (typep cell 'sysvar-cell)
            "expected cador to carry a sysvar cell for ~A" name)))))

(test full-sysvar-catalogue-count-matches-source
  ;; Sanity: every entry in *full-sysvar-catalogue* shows up in the
  ;; mock's sysvar table after population, plus the clautolisp extension
  ;; sysvars (no vendor counterpart) installed on top of it.
  (let ((mock (make-cador)))
    (is (= (+ (length clautolisp.cador:*full-sysvar-catalogue*)
              (length clautolisp.cador:*clautolisp-extension-sysvar-names*))
           (hash-table-count (cador-sysvars mock))))))

;;; --- Host-derived flag and non-literal defaults -------------------

(test acadprefix-is-host-derived-and-readonly
  ;; ACADPREFIX is read-only and its initial value varies by host;
  ;; the inventory marks the default (:host-specific) which the
  ;; catalogue installs as the empty string but flags as host-derived.
  (let* ((mock (make-cador))
         (cell (cador-sysvar mock "ACADPREFIX")))
    (is (sysvar-cell-read-only-p cell))
    (is (sysvar-cell-host-derived-p cell))
    (is (string= "" (sysvar-cell-value cell)))))

(test cmdecho-has-literal-default-and-not-host-derived
  (let* ((mock (make-cador))
         (cell (cador-sysvar mock "CMDECHO")))
    (is (not (sysvar-cell-host-derived-p cell)))
    (is (not (sysvar-cell-read-only-p cell)))
    (is (eql 1 (sysvar-cell-value cell)))))

(test osmode-is-bitcoded-integer-with-vendor-divergence
  ;; The catalogue installs AutoCAD's literal (4133); BricsCAD ships
  ;; 4135 but the catalogue is the AutoCAD-preferring merge.
  (let* ((mock (make-cador))
         (cell (cador-sysvar mock "OSMODE")))
    (is (eq :integer (sysvar-cell-kind cell)))
    (is (eql 4133 (sysvar-cell-value cell)))
    (is (not (sysvar-cell-read-only-p cell)))))

;;; --- Read-only enforcement (HOST-SETVAR, the protocol entry point) -

(test host-setvar-rejects-read-only-with-sysvar-read-only-code
  (let ((mock (make-cador)))
    (handler-case
        (progn
          (host-setvar mock "ACADPREFIX" "/tmp/anywhere")
          (is nil "expected setvar on read-only ACADPREFIX to signal"))
      (autolisp-runtime-error (c)
        (is (eq :sysvar-read-only (autolisp-runtime-error-code c)))))))

(test host-setvar-on-unknown-name-signals-unknown-sysvar
  (let ((mock (make-cador)))
    (handler-case
        (progn
          (host-setvar mock "DEFINITELYNOTASYSVAR" 1)
          (is nil "expected setvar on unknown name to signal"))
      (autolisp-runtime-error (c)
        (is (eq :unknown-sysvar (autolisp-runtime-error-code c)))))))

(test host-getvar-on-unknown-name-returns-nil
  (let ((mock (make-cador)))
    (is (null (host-getvar mock "DEFINITELYNOTASYSVAR")))))

;;; --- BricsCAD-dialect sysvar overlay -----------------------------
;;;
;;; APPLY-BRICSCAD-DIALECT-SYSVARS drops the catalogue entries BricsCAD
;;; does not define, so under --bricscad a GETVAR on them returns nil and
;;; a SETVAR signals unknown-sysvar, as on a real BricsCAD. The overlay
;;; must leave the variables BricsCAD *does* share with AutoCAD intact.

(test bricscad-overlay-drops-absent-sysvars
  (let ((mock (make-cador)))
    ;; Present before the overlay (AutoCAD-derived catalogue ships them):
    (is (typep (cador-sysvar mock "DYNPROMPT") 'sysvar-cell))
    (is (typep (cador-sysvar mock "POINTCLOUDDENSITY") 'sysvar-cell))
    (clautolisp.cador:apply-bricscad-dialect-sysvars mock)
    ;; Gone after the overlay: GETVAR -> nil (unknown name rule).
    (is (null (cador-sysvar mock "DYNPROMPT")))
    (is (null (host-getvar mock "DYNPROMPT")))
    (is (null (host-getvar mock "POINTCLOUDDENSITY")))))

(test bricscad-overlay-keeps-shared-sysvars
  (let ((mock (make-cador)))
    (clautolisp.cador:apply-bricscad-dialect-sysvars mock)
    ;; Variables BricsCAD shares with AutoCAD survive the overlay.
    (dolist (name '("OSMODE" "CMDECHO" "CLAYER" "DIMSTYLE"
                    "LISPSYS" "ERRNO" "SECURELOAD"))
      (is (typep (cador-sysvar mock name) 'sysvar-cell)
          "bricscad overlay must keep shared sysvar ~A" name))))

(test bricscad-overlay-setvar-on-dropped-signals-unknown
  (let ((mock (make-cador)))
    (clautolisp.cador:apply-bricscad-dialect-sysvars mock)
    (handler-case
        (progn
          (host-setvar mock "DYNPROMPT" 1)
          (is nil "expected setvar on a dropped sysvar to signal"))
      (autolisp-runtime-error (c)
        (is (eq :unknown-sysvar (autolisp-runtime-error-code c)))))))

(test bricscad-overlay-removes-the-expected-count
  ;; All 374 absent names (382 until the 8 V26 additions moved to *bricscad-v25-absent-sysvars*, 2026-10-05) are present in the AutoCAD-derived catalogue,
  ;; and exactly that many cells disappear after the overlay.
  (let* ((mock (make-cador))
         (before (hash-table-count (cador-sysvars mock))))
    (is (= 374 (length clautolisp.cador:*bricscad-absent-sysvars*)))
    (dolist (name clautolisp.cador:*bricscad-absent-sysvars*)
      (is (typep (cador-sysvar mock name) 'sysvar-cell)
          "absent-list name ~A must exist in the base catalogue" name))
    (clautolisp.cador:apply-bricscad-dialect-sysvars mock)
    (is (= (- before 374) (hash-table-count (cador-sysvars mock))))))

;;; --- BricsCAD-dialect factory-default value overlay (Phase 2) ----
;;;
;;; Beyond dropping absent sysvars, APPLY-BRICSCAD-DIALECT-SYSVARS applies
;;; each row of *BRICSCAD-FACTORY-DEFAULTS* — (NAME . VALUE) overrides of
;;; the AutoCAD-derived catalogue default — under the bricscad dialect
;;; only. The shipped table is empty (inert) until the clean-profile
;;; harvest is classified; these tests bind a SYNTHETIC row to exercise
;;; the mechanism without adopting any unvetted value.

(test bricscad-factory-default-overrides-shared-sysvar-under-bricscad
  ;; OSMODE is shared with AutoCAD; the catalogue ships AutoCAD's 4133
  ;; (see osmode-is-bitcoded-integer-with-vendor-divergence). A synthetic
  ;; factory-default row overrides it under --bricscad only.
  (let ((clautolisp.cador:*bricscad-factory-defaults* '(("OSMODE" . 4135))))
    ;; A plain (autocad / no-overlay) host keeps the catalogue default.
    (let ((plain (make-cador)))
      (is (eql 4133 (host-getvar plain "OSMODE")))
      (is (eql 4133 (sysvar-cell-value (cador-sysvar plain "OSMODE")))))
    ;; The bricscad overlay adopts the override.
    (let ((mock (make-cador)))
      (clautolisp.cador:apply-bricscad-dialect-sysvars mock)
      (is (eql 4135 (host-getvar mock "OSMODE")))
      (is (eql 4135 (sysvar-cell-value (cador-sysvar mock "OSMODE")))))))

(test bricscad-factory-default-coerces-to-cell-kind
  ;; The override goes through HOST-SET-DERIVED-SYSVAR, which coerces to
  ;; the target cell's kind — a string literal lands as an integer for an
  ;; :integer cell (CMDECHO), exactly like a catalogue default.
  (let ((clautolisp.cador:*bricscad-factory-defaults* '(("CMDECHO" . 0))))
    (let ((mock (make-cador)))
      (clautolisp.cador:apply-bricscad-dialect-sysvars mock)
      (is (eql 0 (host-getvar mock "CMDECHO"))))))

(test bricscad-factory-default-skips-unknown-and-dropped-names
  ;; A row naming a sysvar the catalogue does not carry — or one Phase 1
  ;; has just dropped — must be skipped with no error.
  (let ((clautolisp.cador:*bricscad-factory-defaults*
          '(("DEFINITELYNOTASYSVAR" . 1)
            ("DYNPROMPT" . 1))))          ; DYNPROMPT is bricscad-absent
    (let ((mock (make-cador)))
      ;; Must not signal; an error here would fail the test outright.
      (is (eq mock (clautolisp.cador:apply-bricscad-dialect-sysvars mock)))
      (is (null (cador-sysvar mock "DEFINITELYNOTASYSVAR")))
      (is (null (cador-sysvar mock "DYNPROMPT"))))))

(test bricscad-shipped-factory-defaults-all-land-under-bricscad-only
  ;; The ADOPTED table (2026-10-03 harvest, doc-corroborated rows): every
  ;; row names a sysvar the overlay keeps, and lands with its value; a
  ;; plain host keeps AutoCAD's catalogue default for the same names.
  (is (<= 40 (length clautolisp.cador:*bricscad-factory-defaults*)))
  (let ((mock (make-cador))
        (plain (make-cador)))
    (clautolisp.cador:apply-bricscad-dialect-sysvars mock)
    (loop for (name . value) in clautolisp.cador:*bricscad-factory-defaults*
          for got = (host-getvar mock name)
          do (is (not (null (cador-sysvar mock name))) "~A dropped by the overlay" name)
             (is (equal (if (typep got 'autolisp-string) (autolisp-string-value got) got)
                        (if (stringp value) value value))
                 "~A: expected ~S, got ~S" name value got))
    ;; Spot values a BricsCAD user would notice, and AutoCAD's on a plain host.
    (is (eql 4 (host-getvar mock "PICKBOX")))
    (is (eql 3 (host-getvar plain "PICKBOX")))
    (is (eql 200 (host-getvar mock "MAXSORT")))
    (is (eql 1000 (host-getvar plain "MAXSORT")))))

(test bricscad-overlay-applies-the-colour-default-on-a-seeded-host
  ;; Regression + resolution. The --dialect bricscad hosted engine once hung
  ;; at "never reached READY" (the alfe protocol-* tests). On a SEEDED product
  ;; host (:seed-drawing-p t, as cador / cadtui / cadgui open), the startup
  ;; template header carried INTERFERECOLOR through DXF group 62 as an
  ;; :INTEGER cell, while the catalogue types it :STRING, so the shipped
  ;; BricsCAD factory default INTERFERECOLOR = "BYLAYER" could not coerce and
  ;; the overlay (made per-row resilient) SKIPPED it. Since the colour-sysvar
  ;; string surface landed (deferred-cador-colour-sysvar-string-surface), the
  ;; seeded cell now carries the :COLOUR surface (integer ACI storage, colour
  ;; string surface), so "BYLAYER" coerces and the default APPLIES.
  (let ((seeded (make-cador :seed-drawing-p t)))
    ;; The seeded cell now carries the colour surface kind, not the mistyped
    ;; :integer one.
    (is (eq :colour (sysvar-cell-kind (cador-sysvar seeded "INTERFERECOLOR"))))
    ;; The overlay completes and returns the host; no error escapes.
    (is (eq seeded (clautolisp.cador:apply-bricscad-dialect-sysvars seeded)))
    ;; The colour default is now applied: stored as the BYLAYER ACI (256),
    ;; presented as the "BYLAYER" string surface.
    (is (eql 256 (sysvar-cell-value (cador-sysvar seeded "INTERFERECOLOR"))))
    (is (cl:equal "BYLAYER"
                  (clautolisp.autolisp-runtime:autolisp-string-value
                   (host-getvar seeded "INTERFERECOLOR"))))
    ;; The overlay still applied its other (coercible) defaults on the
    ;; seeded host: PICKBOX is BricsCAD's 4, not AutoCAD's 3.
    (is (eql 4 (host-getvar seeded "PICKBOX")))))

;;; --- ERRNO bridge -------------------------------------------------
;;;
;;; (getvar "ERRNO") must reflect the live runtime errno, not the
;;; cell's stale snapshot. (setvar "ERRNO" v) must push to the
;;; runtime.

(test host-getvar-errno-reads-runtime-session
  (clautolisp.autolisp-runtime:reset-default-evaluation-context)
  (clautolisp.autolisp-runtime:set-autolisp-errno 0)
  (let ((mock (make-cador)))
    (is (eql 0 (host-getvar mock "ERRNO")))
    (clautolisp.autolisp-runtime:set-autolisp-errno 42)
    (is (eql 42 (host-getvar mock "ERRNO")))))

(defun %setvar-errno-under (dialect-name value)
  "(host-setvar cador \"ERRNO\" VALUE) under the dialect DIALECT-NAME, from a
fresh session. Returns (RESULT ERRNO-AFTER WARNING-TEXT)."
  (clautolisp.autolisp-runtime:reset-default-evaluation-context)
  (let* ((mock (make-cador))
         (session (clautolisp.autolisp-runtime:evaluation-context-session
                   (clautolisp.autolisp-runtime:current-evaluation-context)))
         (clautolisp.autolisp-runtime::*errno-setvar-warned* nil))
    (unwind-protect
         (progn
           (clautolisp.autolisp-runtime:set-runtime-session-dialect
            session (clautolisp.autolisp-reader:find-autolisp-dialect dialect-name))
           (clautolisp.autolisp-runtime:set-autolisp-errno 7)
           (let* (result
                  (warning (with-output-to-string (*error-output*)
                             (setf result (host-setvar mock "ERRNO" value)))))
             (list result (clautolisp.autolisp-runtime:autolisp-errno) warning)))
      (clautolisp.autolisp-runtime:set-runtime-session-dialect
       session (clautolisp.autolisp-reader:autolisp-dialect-strict)))))

(test host-setvar-on-errno-writes-the-session-errno
  ;; ERRNO is documented read-only on both vendors, yet AutoCAD 2022,
  ;; BricsCAD V25 and V26 all ACCEPT (setvar "ERRNO" 0) -- the
  ;; error-processing catalogue resets it that way before each of its ~505
  ;; cases (errno-setvar-accepted-by-vendors). So every dialect writes the
  ;; session errno and returns the value; getvar reads it back.
  (dolist (dialect '(:autocad :autocad-2022 :bricscad :bricscad-v25 :strict
                     :clautolisp :lax))
    (destructuring-bind (result errno warning) (%setvar-errno-under dialect 0)
      (declare (ignore warning))
      (is (eql 0 result) "~S: setvar ERRNO returned ~S" dialect result)
      (is (eql 0 errno) "~S: errno after setvar is ~S" dialect errno))))

(test host-setvar-on-errno-warns-once-except-clautolisp-and-lax
  ;; The tolerance is undocumented by both vendors: warn ([errno-setvar])
  ;; under the vendor dialects and --strict (pjb, 2026-11-03: "with
  ;; warning"), once per run; --clautolisp and --lax stay silent.
  (dolist (dialect '(:autocad :bricscad-v26 :strict))
    (let ((warning (third (%setvar-errno-under dialect 0))))
      (is (search "[errno-setvar]" warning)
          "~S: expected an [errno-setvar] warning, got ~S" dialect warning)))
  (dolist (dialect '(:clautolisp :lax))
    (let ((warning (third (%setvar-errno-under dialect 0))))
      (is (string= "" warning) "~S: expected silence, got ~S" dialect warning)))
  ;; Once per run: a second setvar in the same run says nothing more.
  (clautolisp.autolisp-runtime:reset-default-evaluation-context)
  (let ((mock (make-cador))
        (clautolisp.autolisp-runtime::*errno-setvar-warned* nil))
    (let ((first (with-output-to-string (*error-output*)
                   (host-setvar mock "ERRNO" 0)))
          (second (with-output-to-string (*error-output*)
                    (host-setvar mock "ERRNO" 0))))
      (is (search "[errno-setvar]" first))
      (is (string= "" second)))))

(test host-getvar-errno-tracks-internal-helper
  ;; Internal failing-builtin helpers set ERRNO via SET-AUTOLISP-ERRNO;
  ;; (getvar "ERRNO") from user code reads the same session slot.
  (clautolisp.autolisp-runtime:reset-default-evaluation-context)
  (clautolisp.autolisp-runtime:set-autolisp-errno 0)
  (let ((mock (make-cador)))
    (is (eql 0 (host-getvar mock "ERRNO")))
    (clautolisp.autolisp-runtime:set-autolisp-errno 2)
    (is (eql 2 (host-getvar mock "ERRNO")))
    (clautolisp.autolisp-runtime:set-autolisp-errno 0)
    (is (eql 0 (host-getvar mock "ERRNO")))))

;;; --- Catalogue selector ------------------------------------------

(test populate-default-sysvars-seed-keeps-small-list
  (let ((mock (make-instance 'cador)))
    (populate-default-sysvars mock :catalogue :seed)
    ;; The legacy seed list ships ~30 entries; nothing close to the
    ;; full catalogue.
    (is (< (hash-table-count (cador-sysvars mock)) 50))
    ;; But CMDECHO, USERI1 and DWGNAME -- the conservative
    ;; pre-Phase-3 fixture set -- still show up.
    (is (typep (cador-sysvar mock "CMDECHO") 'sysvar-cell))
    (is (typep (cador-sysvar mock "USERI1") 'sysvar-cell))
    (is (typep (cador-sysvar mock "DWGNAME") 'sysvar-cell))))

(test populate-default-sysvars-full-installs-1836
  (let ((mock (make-instance 'cador)))
    (populate-default-sysvars mock :catalogue :full)
    (is (= (+ (length clautolisp.cador:*full-sysvar-catalogue*)
              (length clautolisp.cador:*clautolisp-extension-sysvar-names*))
           (hash-table-count (cador-sysvars mock))))))

;;; --- Snapshot/restore round-trips the new flag ------------------

(test snapshot-restore-preserves-host-derived-flag
  (let* ((mock (make-cador))
         (snap (cador-snapshot mock)))
    (cador-restore mock snap)
    (let ((cell (cador-sysvar mock "ACADPREFIX")))
      (is (sysvar-cell-host-derived-p cell)))))

;;; --- host-set-derived-sysvar bypasses read-only -------------------
;;;
;;; SYSCODEPAGE and DWGCODEPAGE are documented read-only sysvars, so
;;; HOST-SETVAR refuses to mutate them — correct for user code. The
;;; launch-time wiring (transmit.lisp:apply-launch-codepage-to-sysvars)
;;; needs to push the locale-resolved encoding past that gate; that's
;;; what HOST-SET-DERIVED-SYSVAR is for. These tests cover the contract
;;; in isolation.

(test host-set-derived-sysvar-mutates-read-only-cell
  (let ((mock (make-cador)))
    ;; baseline: SYSCODEPAGE installs from the catalogue at "" and the
    ;; cell is read-only
    (let ((cell (cador-sysvar mock "SYSCODEPAGE")))
      (is (string= "" (sysvar-cell-value cell)))
      (is (sysvar-cell-read-only-p cell)))
    ;; bypass succeeds — inspect the underlying cell rather than
    ;; host-getvar (which wraps the value in autolisp-string and is
    ;; not a string-designator).
    (host-set-derived-sysvar mock "SYSCODEPAGE" "UTF-8")
    (is (string= "UTF-8" (sysvar-cell-value (cador-sysvar mock "SYSCODEPAGE"))))
    ;; the cell remains read-only — only host-side init can mutate
    (let ((cell (cador-sysvar mock "SYSCODEPAGE")))
      (is (sysvar-cell-read-only-p cell)))))

(test host-set-derived-sysvar-respects-host-setvar-readonly
  ;; The bypass must not weaken the user-facing host-setvar gate.
  (let ((mock (make-cador)))
    (host-set-derived-sysvar mock "SYSCODEPAGE" "UTF-8")
    (handler-case
        (progn
          (host-setvar mock "SYSCODEPAGE" "ISO-8859-1")
          (is nil "host-setvar on read-only SYSCODEPAGE should have signalled"))
      (autolisp-runtime-error (c)
        (is (eq :sysvar-read-only (autolisp-runtime-error-code c)))))))

(test host-set-derived-sysvar-no-ops-on-unknown-name
  ;; Launch wiring fires unconditionally; absent SYSCODEPAGE in a
  ;; stripped catalogue we want a silent no-op, not a signal.
  (let ((mock (make-instance 'cador)))
    (populate-default-sysvars mock :catalogue :seed)
    (is (null (cador-sysvar mock "SYSCODEPAGE")))
    (is (null (host-set-derived-sysvar mock "SYSCODEPAGE" "UTF-8")))))

;;; --- Live clock sysvars: DATE / CDATE / MILLISECS -----------------

(test host-getvar-date-is-live-julian
  ;; DATE = Julian day number + fraction of the day. Assert structure,
  ;; not an exact value (it tracks the wall clock).
  (let* ((mock (make-cador))
         (d (host-getvar mock "DATE")))
    (is (typep d 'double-float))
    ;; Modern dates sit around JDN 2.46e6; bracket generously.
    (is (< 2400000 (floor d) 2500000))
    ;; Fraction of day is in [0,1).
    (let ((frac (- d (floor d))))
      (is (<= 0 frac))
      (is (< frac 1)))))

(test host-getvar-cdate-is-todays-decimal-date
  ;; CDATE integer part is YYYYMMDD for the current local date.
  (multiple-value-bind (sec min hour day month year)
      (decode-universal-time (get-universal-time))
    (declare (ignore sec min hour))
    (let* ((mock (make-cador))
           (c (host-getvar mock "CDATE"))
           (expected (+ (* year 10000) (* month 100) day)))
      (is (typep c 'double-float))
      (is (eql expected (floor c))))))

(test host-getvar-millisecs-is-monotonic-integer
  (let* ((mock (make-cador))
         (a (host-getvar mock "MILLISECS"))
         (b (host-getvar mock "MILLISECS")))
    (is (integerp a))
    (is (>= a 0))
    (is (>= b a))))

(test host-setvar-on-date-signals-read-only
  ;; DATE / CDATE / MILLISECS are read-only on both vendors.
  (let ((mock (make-cador)))
    (dolist (name '("DATE" "CDATE" "MILLISECS"))
      (handler-case
          (progn
            (host-setvar mock name 1)
            (is nil "expected setvar on read-only clock sysvar to signal"))
        (autolisp-runtime-error (c)
          (is (eq :sysvar-read-only (autolisp-runtime-error-code c))))))))

(test clock-sysvars-are-cached-within-a-millisecond
  ;; Deterministic (injected clock): two reads for the SAME millisecond
  ;; return the identical cached value with no recompute; a different
  ;; millisecond refreshes the cache.
  (let ((at #'clautolisp.cador::%clock-sysvar-at))
    (let ((d1 (funcall at "DATE" 5000))
          (d2 (funcall at "DATE" 5000)))
      (is (eql d1 d2)))                  ; same ms -> cache hit
    (funcall at "MILLISECS" 6000)        ; different ms -> refresh
    (is (eql 6000 (clautolisp.cador::clock-cache-millis
                   clautolisp.cador::*clock-cache*)))
    ;; MILLISECS reflects the injected millisecond.
    (is (eql 6000 (funcall at "MILLISECS" 6000)))))

(test clock-cache-throughput-benchmark
  ;; Instructive: how many cached GETVARs fit in one millisecond. Spin
  ;; reading MILLISECS, counting reads until the value ticks, over
  ;; several consecutive windows. The first window is a partial ms, so
  ;; the later windows are the representative ones.
  (let ((mock (make-cador))
        (windows '()))
    (dotimes (r 6)
      (let ((start (host-getvar mock "MILLISECS"))
            (n 0))
        (loop for v = (host-getvar mock "MILLISECS")
              while (and (eql v start) (< n 100000000))
              do (incf n))
        (push n windows)))
    (setq windows (nreverse windows))
    (format t "~&[clock-cache] cached MILLISECS reads per ms across ~D windows ~
(first is a partial ms): ~S~%"
            (length windows) windows)
    ;; The later (full-ms) windows should fit many cached reads.
    (is (> (apply #'max windows) 100))))

;;; --- Colour / char sysvar string surface -------------------------
;;; deferred-cador-colour-sysvar-string-surface: on a seeded product host
;;; the colour sysvars (CECOLOR, INTERFERECOLOR) and the char sysvar
;;; DIMDSEP present / parse the vendor STRING surface while keeping the
;;; integer STORAGE the DXF header / writer use (groups 62 / 70).

(defun %sv-str (v)
  (if (typep v 'clautolisp.autolisp-runtime:autolisp-string)
      (clautolisp.autolisp-runtime:autolisp-string-value v)
      v))

(defun %al (s) (clautolisp.autolisp-runtime:make-autolisp-string s))

(test colour-sysvars-have-the-colour-surface-on-a-seeded-host
  (let ((seeded (make-cador :seed-drawing-p t)))
    (is (eq :colour (sysvar-cell-kind (cador-sysvar seeded "CECOLOR"))))
    (is (eq :colour (sysvar-cell-kind (cador-sysvar seeded "INTERFERECOLOR"))))
    ;; getvar returns the colour string surface: 256 -> "BYLAYER", 1 -> "1"
    (is (cl:equal "BYLAYER" (%sv-str (host-getvar seeded "CECOLOR"))))
    (is (cl:equal "1" (%sv-str (host-getvar seeded "INTERFERECOLOR"))))
    ;; storage stays the integer ACI the DXF writer needs (group 62)
    (is (cl:integerp (sysvar-cell-value (cador-sysvar seeded "CECOLOR"))))
    (is (eql 256 (sysvar-cell-value (cador-sysvar seeded "CECOLOR"))))))

(test setvar-colour-sysvar-accepts-name-and-number-strings
  (let ((mock (make-cador :seed-drawing-p t)))
    ;; (setvar "CECOLOR" "BYLAYER") -- valid on both vendors, used to fail
    (host-setvar mock "CECOLOR" (%al "BYLAYER"))
    (is (cl:equal "BYLAYER" (%sv-str (host-getvar mock "CECOLOR"))))
    (is (eql 256 (sysvar-cell-value (cador-sysvar mock "CECOLOR"))))
    (host-setvar mock "CECOLOR" (%al "BYBLOCK"))
    (is (cl:equal "BYBLOCK" (%sv-str (host-getvar mock "CECOLOR"))))
    (is (eql 0 (sysvar-cell-value (cador-sysvar mock "CECOLOR"))))
    (host-setvar mock "CECOLOR" (%al "3"))
    (is (cl:equal "3" (%sv-str (host-getvar mock "CECOLOR"))))
    (is (eql 3 (sysvar-cell-value (cador-sysvar mock "CECOLOR"))))
    ;; an out-of-range / unparseable colour is refused
    (is (cl:null
         (nth-value 0
           (ignore-errors (host-setvar mock "CECOLOR" (%al "999"))))))))

(test dimdsep-has-the-char-code-surface-on-a-seeded-host
  (let ((mock (make-cador :seed-drawing-p t)))
    (is (eq :char-code (sysvar-cell-kind (cador-sysvar mock "DIMDSEP"))))
    ;; getvar is the one-character string; storage is its ASCII code
    (is (eql 1 (cl:length (%sv-str (host-getvar mock "DIMDSEP")))))
    (is (cl:integerp (sysvar-cell-value (cador-sysvar mock "DIMDSEP"))))
    ;; setvar takes a one-character string and stores its code
    (host-setvar mock "DIMDSEP" (%al ","))
    (is (cl:equal "," (%sv-str (host-getvar mock "DIMDSEP"))))
    (is (eql (cl:char-code #\,) (sysvar-cell-value (cador-sysvar mock "DIMDSEP"))))))

(test numeric-sysvar-mismatches-adopt-the-catalogue-kind
  (let ((seeded (make-cador :seed-drawing-p t)))
    ;; the harmless :SHORT / :REAL vs :INTEGER mismatches are reconciled so
    ;; the surface no longer lies about their type
    (is (eq :short (sysvar-cell-kind (cador-sysvar seeded "SPLINETYPE"))))
    (is (eq :short (sysvar-cell-kind (cador-sysvar seeded "SURFTAB2"))))
    (is (eq :short (sysvar-cell-kind (cador-sysvar seeded "CMLJUST"))))
    (is (eq :short (sysvar-cell-kind (cador-sysvar seeded "USERI1"))))
    (is (eq :integer (sysvar-cell-kind (cador-sysvar seeded "3DDWFPREC"))))))

(test colour-surface-is-consistent-on-a-bare-host
  ;; a non-seeded host sources CECOLOR from the catalogue; it still gets the
  ;; colour surface, so getvar is "BYLAYER" and storage is the ACI integer
  (let ((bare (make-cador :seed-drawing-p nil)))
    (is (eq :colour (sysvar-cell-kind (cador-sysvar bare "CECOLOR"))))
    (is (cl:equal "BYLAYER" (%sv-str (host-getvar bare "CECOLOR"))))
    (is (eql 256 (sysvar-cell-value (cador-sysvar bare "CECOLOR"))))))
