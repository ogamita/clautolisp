(in-package #:clautolisp.autolisp-builtins-core.tests)

(in-suite autolisp-builtins-core-suite)

;;;; deferred-clautolisp-out-of-dialect-warnings: a VENDOR-ONLY operator (per
;;;; the spec's Availability, operator-availability.lisp) called out of its
;;;; owner's dialect emits ONE `[vendor-operator]' notice per session, at its
;;;; first call. Spec ch.25 case 1: every dialect warns except the owner's and
;;;; lax. The register entry "vendor-operator" is the specification.

(defun %vendor-run (dialect-name source)
  "Run SOURCE with the core builtins under DIALECT-NAME; (values RESULT
STDERR)."
  (reset-autolisp-symbol-table)
  (let ((*error-output* (make-string-output-stream)))
    (values (run-autolisp-string
             source
             :setup-fn #'install-core-into
             :dialect (clautolisp.autolisp-reader:find-autolisp-dialect dialect-name))
            (get-output-stream-string *error-output*))))

(defun %occurrences (needle haystack)
  (loop with start = 0
        for pos = (search needle haystack :start2 start)
        while pos
        count t
        do (setf start (1+ pos))))

(defparameter +bricscad-call+ "(vle-nth0 '(1 2 3))"
  "A call of a BricsCAD-only operator (spec ch.24) clautolisp implements.")

(test vendor-operator-table-marks-the-builtins
  (is (eq :bricscad (clautolisp.autolisp-runtime:vendor-only-operator-owner "VLE-NTH0")))
  (is (eq :bricscad (clautolisp.autolisp-runtime:vendor-only-operator-owner "vle-nth0"))
      "case-insensitive")
  (is (eq :autocad (clautolisp.autolisp-runtime:vendor-only-operator-owner "ACAD_HELPDLG")))
  (is (null (clautolisp.autolisp-runtime:vendor-only-operator-owner "CAR")) "portable"))

(test vendor-operator-table-keeps-the-mislabelled-core-operators-out
  ;; The spec build's first parser read only the vendor a line STARTED with, so
  ;; `- AutoCAD 2022, BricsCAD V25 and V26: verified' made these AutoCAD-only
  ;; -- and LOAD would have warned under --bricscad. Fixed in
  ;; build-paged-spec.el; this pins it.
  (dolist (name '("LOAD" "FINDFILE" "READ-CHAR" "WRITE-CHAR" "VL-DIRECTORY-FILES"
                  "DEFUN-Q" "CLAL-FILE-ENCODING"))
    (is (null (clautolisp.autolisp-runtime:vendor-only-operator-owner name)) "~A" name)))

(test vendor-operator-warns-exactly-once-under-strict-warn-mode
  ;; The ticket's acceptance test: under --strict a BricsCAD-only operator
  ;; warns once; the second call is silent. Since the section-7 rework
  ;; (clautolisp 2.5.324) --strict DEFAULTS its portability-warning mode to
  ;; :error -- a vendor operator then SIGNALS :non-portable-construct (see
  ;; vendor-operator-error-mode-signals). With the mode overridden back to warn
  ;; the dedup-once behaviour (and the "not portable to strict" wording) is still
  ;; exercised under --strict.
  (multiple-value-bind (result stderr)
      (%vendor-run :strict (format nil "(setq *AUTOLISP-PORTABILITY-WARNING-MODE* \"warn\") ~A ~A ~A"
                                   +bricscad-call+ +bricscad-call+ +bricscad-call+))
    (is (eql 1 result))
    (is (eql 1 (%occurrences "[vendor-operator]" stderr)) "~S" stderr)
    (is (search "VLE-NTH0 is a BricsCAD-only operator, not portable to strict" stderr))))

(test vendor-operator-is-silent-under-its-owner-and-lax
  (dolist (dialect '(:bricscad :bricscad-v25 :bricscad-mac :lax))
    (multiple-value-bind (result stderr) (%vendor-run dialect +bricscad-call+)
      (is (eql 1 result))
      (is (not (search "[vendor-operator]" stderr)) "~A: ~S" dialect stderr))))

(test vendor-operator-warns-under-the-other-vendor-and-clautolisp
  (dolist (dialect '(:autocad :autocad-2022 :clautolisp))
    (multiple-value-bind (result stderr) (%vendor-run dialect +bricscad-call+)
      (declare (ignore result))
      (is (eql 1 (%occurrences "[vendor-operator]" stderr)) "~A: ~S" dialect stderr))))

(test acad-strlsort-is-shared-and-does-not-warn
  (is (null (clautolisp.autolisp-runtime:vendor-only-operator-owner "ACAD_STRLSORT")))
  (dolist (dialect '(:strict :autocad-2022 :bricscad-v25 :bricscad-v26 :clautolisp :lax))
    (multiple-value-bind (result stderr)
        (%vendor-run dialect "(acad_strlsort '(\"b\" \"a\"))")
      (is (equal '("a" "b") (mapcar #'autolisp-string-value result)))
      (is (not (search "[vendor-operator]" stderr)) "~A: ~S" dialect stderr))))

(test vendor-operator-silenced-by-the-mode
  ;; Run under --autocad, a :warn dialect: the :disable portability-warning mode
  ;; governs whether the advisory is EMITTED. Section-7 slice 3b retired
  ;; *AUTOLISP-WARN-OUT-OF-DIALECT*; its silencing is now
  ;; (setq *AUTOLISP-PORTABILITY-WARNING-MODE* 'disable) -- and a bound nil value
  ;; means disable too. Under --strict (now :error by default) warn mode would
  ;; SIGNAL, a separate axis tested by vendor-operator-error-mode-signals.
  (multiple-value-bind (result stderr)
      (%vendor-run :autocad (format nil "(setq *AUTOLISP-PORTABILITY-WARNING-MODE* 'disable) ~A" +bricscad-call+))
    (is (eql 1 result))
    (is (not (search "[vendor-operator]" stderr)) "~S" stderr))
  ;; a bound nil value is disable as well
  (multiple-value-bind (result stderr)
      (%vendor-run :autocad (format nil "(setq *AUTOLISP-PORTABILITY-WARNING-MODE* nil) ~A" +bricscad-call+))
    (is (eql 1 result))
    (is (not (search "[vendor-operator]" stderr)) "~S" stderr))
  ;; left at its default (warn under --autocad) the advisory is on
  (multiple-value-bind (result stderr)
      (%vendor-run :autocad +bricscad-call+)
    (declare (ignore result))
    (is (search "[vendor-operator]" stderr))))

(test vendor-operator-portable-calls-say-nothing
  (multiple-value-bind (result stderr) (%vendor-run :strict "(car (list 1 2)) (+ 1 2)")
    (is (eql 3 result))
    (is (not (search "[vendor-operator]" stderr)))))

(test vendor-operator-error-mode-signals
  (reset-autolisp-symbol-table)
  (let ((strict-error (clautolisp.autolisp-reader:make-autolisp-dialect
                       :name :strict :portability-warning-mode :error)))
    (is (eq :non-portable-construct
            (handler-case
                (let ((*error-output* (make-string-output-stream)))
                  (run-autolisp-string +bricscad-call+
                                       :setup-fn #'install-core-into
                                       :dialect strict-error)
                  :no-error)
              (clautolisp.autolisp-runtime:autolisp-runtime-error (c)
                (clautolisp.autolisp-runtime:autolisp-runtime-error-code c)))))))

;;;; clautolisp-error-silent-under-autocad (revised 2026-10-15; re-revised
;;;; 2026-12-27, deferred-section7-adopted-divergence-silence):
;;;; ERROR is undocumented by both vendors, but BricsCAD has it (pjb, V26
;;;; macOS, 2026-10-15: the message of (error "How do you do") is "How do you
;;;; do"), and AutoCAD 2022 has none. So the spec credits BricsCAD. ERROR is a
;;;; BricsCAD extension, FOREIGN to clautolisp (clautolisp owns only its CLAL-
;;;; operators). Section 7: a foreign extension is silent only under its OWNER
;;;; and --lax, so the [vendor-operator] notice fires everywhere ERROR is
;;;; missing or foreign -- AutoCAD, strict, AND --clautolisp -- and is silent
;;;; only under the BricsCAD dialects and --lax. clautolisp is NOT a privileged
;;;; `adopted vendor'.

(defparameter +error-call+
  "(if (vl-catch-all-error-p (vl-catch-all-apply 'error (list \"x\"))) 1 0)"
  "A trapped call of ERROR: the call happens, the error does not escape.")

(test vendor-operator-error-is-bricscad
  (is (eq :bricscad (clautolisp.autolisp-runtime:vendor-only-operator-owner "ERROR"))
      "the spec credits BricsCAD"))

(test vendor-operator-error-warns-outside-bricscad
  ;; ERROR is a BricsCAD-only extension; it is foreign to AutoCAD and to
  ;; clautolisp, so it warns under --autocad AND --clautolisp. --strict is
  ;; dropped from this WARN-text check: since the section-7 rework --strict
  ;; defaults to :error and SIGNALS (no stderr line) -- structurally identical
  ;; to vendor-operator-error-mode-signals.
  (dolist (dialect '(:autocad :autocad-2022 :clautolisp))
    (multiple-value-bind (result stderr) (%vendor-run dialect +error-call+)
      (is (eql 1 result) "~A: ~S" dialect result)
      (is (eql 1 (%occurrences "ERROR is a BricsCAD-only operator" stderr))
          "~A: ~S" dialect stderr))))

(test vendor-operator-error-is-silent-only-under-bricscad-and-lax
  (dolist (dialect '(:bricscad :bricscad-mac :bricscad-v25 :lax))
    (multiple-value-bind (result stderr) (%vendor-run dialect +error-call+)
      (is (eql 1 result) "~A: ~S" dialect result)
      (is (not (search "[vendor-operator]" stderr)) "~A: ~S" dialect stderr))))

;;;; deferred-bricscad-predefined-operators-missing: the BricsCAD operators
;;;; clautolisp lacked, each against BricsCAD V27.1.07 Windows
;;;; (probes/sources/probe-vle-more.lsp, 2026-12-10).

(defun %v27-print (source)
  "(vl-prin1-to-string SOURCE's value) under bricscad-v27 on a fresh cador,
as a CL string."
  (reset-autolisp-symbol-table)
  (let ((*error-output* (make-string-output-stream)))
    (autolisp-string-value
     (run-autolisp-string
      (format nil "(vl-prin1-to-string ~A)" source)
      :setup-fn #'%install-cador-and-core
      :dialect (clautolisp.autolisp-reader:find-autolisp-dialect :bricscad-v27)))))

(test bricscad-assoc-aliases-as-measured
  (let ((al "'((1 . \"a\") (2 . \"b\") (11 (1 2 3)) (2 . \"dup\"))"))
    (flet ((call (fn key) (%v27-print (format nil "(~A ~A ~A)" fn key al))))
      (is (string= "\"b\"" (call "vle-cassoc" 2)))
      (is (string= "\"b\"" (call "vle-get-cassoc" 2)))
      (is (string= "((1 2 3))" (call "vle-get-cdrassoc" 11)))
      (is (string= "(1 2 3)" (call "vle-get-cadrassoc" 11)))
      (is (string= "nil" (call "vle-cassoc" 9))))
    ;; vle-set-cassoc: a copy, every matching pair set, the original kept.
    (is (string= "(((1 . \"a\") (2 . \"z\") (11 (1 2 3)) (2 . \"z\")) ((1 . \"a\") (2 . \"b\") (11 (1 2 3)) (2 . \"dup\")))"
                 (%v27-print (format nil "(progn (setq al ~A) (list (vle-set-cassoc 2 al \"z\") al))" al))))
    (is (string= "((1 . \"a\") (2 . \"b\") (11 4 5 6) (2 . \"dup\"))"
                 (%v27-print (format nil "(vle-set-cassoc 11 ~A '(4 5 6))" al))))))

(test bricscad-list-aliases-as-measured
  (is (string= "T" (%v27-print "(vle-find 2 '(1 2 3 2))")))
  (is (string= "nil" (%v27-print "(vle-find 9 '(1 2 3))")))
  (is (string= "(A C D)" (%v27-print "(vle-remove-idx 1 '(a b c d))")))
  (is (string= "(1 9 3)" (%v27-print "(vle-replace '(1 2 3) 1 9)")))
  (is (search "ERROR" (%v27-print "(vl-catch-all-apply 'vle-find (list '(1 2) 2))")
              :key #'char-upcase)))

(test vl-sysvar-family-as-measured
  (is (string= "T" (%v27-print "(vl-sysvar-p \"osmode\")")))
  (is (string= "T" (%v27-print "(vl-sysvar-p 'osmode)")))
  (is (string= "nil" (%v27-print "(vl-sysvar-p \"NOSUCHVAR\")")))
  (is (string= "T" (%v27-print "(vl-catch-all-error-p (vl-catch-all-apply 'vl-sysvar-p '(42)))")))
  (is (string= "T" (%v27-print "(vl-sysvar-read-only-p \"ACADVER\")")))
  (is (string= "T" (%v27-print "(vl-sysvar-read-only-p 'dwgname)")))
  (is (string= "nil" (%v27-print "(vl-sysvar-read-only-p \"OSMODE\")")))
  (is (string= "nil" (%v27-print "(vl-sysvar-read-only-p \"NOSUCHVAR\")")))
  (is (string= "T" (%v27-print "(if (member \"OSMODE\" (vl-sysvar-list)) T)")))
  ;; `_' sorts between the digits and the letters, as in BricsCAD's list.
  (let ((name< 'clautolisp.autolisp-builtins-core::%bricscad-sysvar-name<))
    (is (funcall name< "3DOSMODE" "_LINFO"))
    (is (funcall name< "_LINFO" "ACADLSPASDOC"))
    (is (funcall name< "RASTERPREVIEW" "RE_INIT"))
    (is (funcall name< "RE_INIT" "REALWORLDSCALE")))
  (is (string= "T" (%v27-print "(progn (setq l (vl-sysvar-list)) (if (< (vl-position \"HIGHLIGHT_ALPHA\" l) (vl-position \"HIGHLIGHTCOLOR\" l)) T))"))))

(test vle-getboundingbox-as-measured
  (is (string= "((1.0 2.0 0.0) (11.0 7.0 0.0))"
               (%v27-print "(vle-getboundingbox (entmakex '((0 . \"LINE\") (10 1.0 2.0 0.0) (11 11.0 7.0 0.0))))")))
  (is (string= "((3.0 3.0 0.0) (7.0 7.0 0.0))"
               (%v27-print "(vle-getboundingbox (entmakex '((0 . \"CIRCLE\") (10 5.0 5.0 0.0) (40 . 2.0))))")))
  (is (string= "((1e+80 1e+80 1e+80) (-1e+80 -1e+80 -1e+80))"
               (%v27-print "(vle-getboundingbox nil)"))))

(test vl-ucs-family-as-measured
  (flet ((ucs (form) (%v27-print (format nil "(list ~A (getvar \"UCSORG\") (getvar \"UCSXDIR\") (getvar \"UCSYDIR\") (getvar \"WORLDUCS\"))" form))))
    (is (string= "(T (0.0 0.0 0.0) (1.0 0.0 0.0) (0.0 1.0 0.0) 1)" (ucs "(vl-ucs-world)")))
    (is (string= "(T (1.0 2.0 0.0) (0.894427190999916 0.447213595499958 0.0) (-0.447213595499958 0.894427190999916 0.0) 0)"
                 (ucs "(vl-ucs-entity (entmakex '((0 . \"LINE\") (10 1.0 2.0 0.0) (11 11.0 7.0 0.0))))")))
    (is (string= "(T (0.0 0.0 0.0) (-1.0 0.0 0.0) (0.0 0.0 1.0) 0)"
                 (ucs "(vl-ucs-entity (entmakex '((0 . \"CIRCLE\") (10 0.0 0.0 0.0) (40 . 1.0) (210 0.0 1.0 0.0))))")))
    (is (string= "(T (5.0 5.0 0.0) (1.0 0.0 0.0) (0.0 1.0 0.0) 0)"
                 (ucs "(vl-ucs-entity (vlax-ename->vla-object (entmakex '((0 . \"CIRCLE\") (10 5.0 5.0 0.0) (40 . 2.0)))))")))
    ;; NIL: no change, NIL; VL-UCS-PREVIOUS returns NIL and restores.
    (is (string= "(NIL (0.0 0.0 0.0) (1.0 0.0 0.0) (0.0 1.0 0.0) 1)" (ucs "(vl-ucs-entity nil)")))
    (is (string= "(NIL (0.0 0.0 0.0) (1.0 0.0 0.0) (0.0 1.0 0.0) 1)"
                 (ucs "(progn (vl-ucs-entity (entmakex '((0 . \"CIRCLE\") (10 5.0 5.0 0.0) (40 . 2.0)))) (vl-ucs-previous))")))
    (is (string= "(T (0.0 0.0 0.0) (1.0 0.0 0.0) (0.0 1.0 0.0) 1)" (ucs "(vl-ucs-view)")))))

(test vle-binary-io-round-trip-as-measured
  (let ((path (namestring (uiop:tmpize-pathname
                           (merge-pathnames "clal-vle-binary.bin" (uiop:temporary-directory))))))
    (unwind-protect
         (progn
           (is (string=
                "(-1 255 -2 258 65535 -3 16909060 4294967295 -4 1 1.5 -2.25 0.1 \"abc\" \"hel\" \",ÿ\" 224 64 NIL NIL \"\")"
                (%v27-print
                 (format nil "(progn
  (setq f (open ~S \"wb\"))
  (vle-write-int8 f -1) (vle-write-uint8 f 255) (vle-write-int16 f -2)
  (vle-write-int16-be f 258) (vle-write-uint16 f 65535) (vle-write-int32 f -3)
  (vle-write-int32-be f 16909060) (vle-write-uint32 f 4294967295) (vle-write-int64 f -4)
  (vle-write-uint64-be f 1) (vle-write-float f 1.5) (vle-write-double f -2.25)
  (vle-write-double-be f 0.1) (vle-write-string f \"abc\" 0) (vle-write-string f \"hello\" 3)
  (vle-write-int8 f 300) (vle-write-uint8 f -1)
  (vle-write-float f 7)
  (close f)
  (setq f (open ~S \"rb\"))
  (setq r (list (vle-read-int8 f) (vle-read-uint8 f) (vle-read-int16 f) (vle-read-int16-be f)
    (vle-read-uint16 f) (vle-read-int32 f) (vle-read-int32-be f) (vle-read-uint32 f)
    (vle-read-int64 f) (vle-read-uint64-be f) (vle-read-float f) (vle-read-double f)
    (vle-read-double-be f) (vle-read-string f 0) (vle-read-string f 3) (vle-read-string f 4)
    (vle-read-uint8 f) (vle-read-uint8 f) (vle-read-uint8 f) (vle-read-int32 f)
    (vle-read-string f 0)))
  (close f)
  r)" path path))))
           ;; A write returns its argument; a longer count, a real to an
           ;; integer writer and a closed descriptor are errors.
           (is (string= "(300 T T T)"
                        (%v27-print
                         (format nil "(progn (setq f (open ~S \"wb\"))
  (setq r (list (vle-write-int8 f 300)
                (vl-catch-all-error-p (vl-catch-all-apply 'vle-write-string (list f \"x\" 4)))
                (vl-catch-all-error-p (vl-catch-all-apply 'vle-write-int8 (list f 1.0)))))
  (close f)
  (append r (list (vl-catch-all-error-p (vl-catch-all-apply 'vle-write-int8 (list f 1))))))" path))))
           ;; Bivalent descriptors: READ-LINE on "rb" ends at CR LF.
           (is (string= "(\"AB\" 67)"
                        (%v27-print
                         (format nil "(progn (setq f (open ~S \"wb\"))
  (vle-write-string f \"AB\" 2) (vle-write-uint8 f 13) (vle-write-uint8 f 10) (vle-write-uint8 f 67)
  (close f) (setq f (open ~S \"rb\")) (setq r (list (read-line f) (vle-read-uint8 f))) (close f) r)"
                                 path path)))))
      (ignore-errors (delete-file path)))))

;;;; deferred-vle-entget-and-getgeomextents-stubs: vle-entget (code ename) and
;;;; vle-getgeomextents, against BricsCAD V27.1.07 Windows
;;;; (probes/sources/probe-vle-entget.lsp, 2026-12-10).

(test vle-entget-takes-a-code-and-an-ename-as-measured
  (flet ((on-line (form)
           (%v27-print (format nil "(progn (setq e (entmakex '((0 . \"LINE\") (8 . \"0\") (10 1.0 2.0 0.0) (11 11.0 7.0 0.0)))) ~A)" form))))
    (is (string= "\"0\"" (on-line "(vle-entget 8 e)")))
    (is (string= "\"LINE\"" (on-line "(vle-entget 0 e)")))
    (is (string= "(11.0 7.0 0.0)" (on-line "(vle-entget 11 e)")))
    (is (string= "\"0\"" (on-line "(vle-entget 8.0 e)")))
    (is (string= "256" (on-line "(vle-entget 62 e)")))
    (is (string= "nil" (on-line "(vle-entget 999 e)")))
    (is (string= "\"0\"" (on-line "(vle-entgetold 8 e)")))
    (is (string= "nil" (on-line "(progn (entdel e) (vle-entget 8 e))")))
    (dolist (bad '("(vle-entget 8 nil)" "(vle-entget \"8\" e)" "(vle-entget e 8)"
                   "(vle-entget 8 (vlax-ename->vla-object e))"))
      (is (string= "T" (on-line (format nil "(vl-catch-all-error-p (vl-catch-all-apply '(lambda () ~A)))" bad)))
          "~A should be an error" bad)))
  ;; The first occurrence of a repeated code.
  (is (string= "(0.0 0.0)"
               (%v27-print "(vle-entget 10 (entmakex '((0 . \"LWPOLYLINE\") (100 . \"AcDbEntity\") (8 . \"0\") (100 . \"AcDbPolyline\") (90 . 2) (70 . 0) (10 0.0 0.0) (10 4.0 0.0))))"))))

(test vle-getgeomextents-boxes-as-measured
  (flet ((box (dxf) (%v27-print (format nil "(vle-getgeomextents (entmakex '~A))" dxf))))
    (is (string= "((-1.0 0.0 -1.0) (1.0 0.0 1.0))"
                 (box "((0 . \"CIRCLE\") (10 0.0 0.0 0.0) (40 . 1.0) (210 0.0 1.0 0.0))")))
    (is (string= "((0.0 0.0 0.0) (1.0 1.0 0.0))"
                 (box "((0 . \"ARC\") (10 0.0 0.0 0.0) (40 . 1.0) (50 . 0.0) (51 . 1.5707963267949))")))
    (is (string= "((0.0 0.0 0.0) (5.5 3.0 0.0))"
                 (box "((0 . \"LWPOLYLINE\") (100 . \"AcDbEntity\") (8 . \"0\") (100 . \"AcDbPolyline\") (90 . 3) (70 . 0) (10 0.0 0.0) (10 4.0 0.0) (42 . 1.0) (10 4.0 3.0))")))
    (is (string= "((-4.0 -2.0 0.0) (4.0 2.0 0.0))"
                 (box "((0 . \"ELLIPSE\") (100 . \"AcDbEntity\") (8 . \"0\") (100 . \"AcDbEllipse\") (10 0.0 0.0 0.0) (11 4.0 0.0 0.0) (210 0.0 0.0 1.0) (40 . 0.5) (41 . 0.0) (42 . 6.28318530717959))"))))
  (is (string= "((1e+80 1e+80 1e+80) (-1e+80 -1e+80 -1e+80))" (%v27-print "(vle-getgeomextents nil)"))))
